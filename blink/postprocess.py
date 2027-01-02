"""Keep oversized generated server serializers out of the native-code budget, and limit what a client can send.

Blink 0.18.8 always emits --!native and has no setting to suppress that header, puts no limit on how many events a
client sends, and goes on filling the queue of an event no one listens to after warning about it (48 of the events have
no listener in the Game place): one client could stop any server, or fill its memory. So each server file gets a budget
of events a player a second for each of its two remotes, and a queue that stops growing. Run after generation; the
protocol and the serializers are untouched. Every edit is asserted, so a Blink that writes its file another way fails
here instead of shipping without the limits.

Each client file gets a timer an event: what reading it and its listener cost, as the label `Net.<Event>` of a benchmark
(GlobalShared.Utils.frameCosts), and nothing while none runs.

A player who leaves as an event names them reaches a client as nil, and Blink raised an error on it: every event after it
in the packet was lost, a joining player's own profile among them (2026-12-26). So an event about one player who is not
there is passed over, and one with a list of them comes with that place empty (`for i, player in list` skips it, and the
lists beside it keep their places).
"""
import re
from pathlib import Path

# Events a player may send each remote: a second, and at once after sending none. The busiest honest client (its shots,
# casts and menus; the camera and a turret's aim) stays under 40.
PER_SECOND = 120
BURST = 240
# Events kept for a listener still to come. All of them connect as the server loads, so only a wrong place has none.
QUEUED = 32

SPEND = f"""-- Added by blink/postprocess.py: what each player may still send, by UserId (see there).
local Budgets = {{ Reliable = {{}}, Unreliable = {{}} }} :: {{ [string]: {{ [number]: {{ Left: number, At: number, IsTold: boolean }} }} }}

Players.PlayerRemoving:Connect(function(Player)
	Budgets.Reliable[Player.UserId] = nil
	Budgets.Unreliable[Player.UserId] = nil
end)

local function Spend(Remote: string, Player: Player): boolean
	local Now = os.clock()
	local Budget = Budgets[Remote][Player.UserId]
	if not Budget then
		Budget = {{ Left = {BURST}, At = Now, IsTold = false }}
		Budgets[Remote][Player.UserId] = Budget
	end
	Budget.Left = math.min(Budget.Left + (Now - Budget.At) * {PER_SECOND}, {BURST})
	Budget.At = Now
	if Budget.Left < 1 then
		if not Budget.IsTold then
			Budget.IsTold = true
			warn(`[Blink]: {{Player.Name}} is over the {{Remote}} event budget: the rest is dropped`)
		end
		return false
	end
	Budget.Left -= 1
	return true
end

"""


def once(source, old, new, count=1):
    assert source.count(old) == count, f"{source.count(old)} of {old!r}, not {count}"
    return source.replace(old, new)


def limit(source):
    first = "Reliable.OnServerEvent:Connect("
    at = source.index("\n" + first) + 1
    source = source[:at] + SPEND + source[at:]
    for remote, most in (("Reliable", 4096), ("Unreliable", 1024)):
        head = f"\n{remote}.OnServerEvent:Connect("
        assert source.count(head) == 1, f"{source.count(head)} {remote} handlers"
        before, body = source.split(head)
        # Up to the next handler, or the end of the file.
        cut = body.find(".OnServerEvent:Connect(")
        mine, rest = (body, "") if cut < 0 else (body[:cut], body[cut:])
        spend = f'if not Spend("{remote}", Player) then return end'
        mine = once(mine, f"\tif Size > {most} then warn(", f"\tif Size > {most} then {spend} warn(")
        mine = once(
            mine,
            "\twhile (RecieveCursor < Size) do\n",
            f"\twhile (RecieveCursor < Size) do\n\t\t{spend}\n",
        )
        source = before + head + mine + rest

    # A full queue drops what comes, without a word: the warning was one more line for every event.
    queue = re.compile(
        r"if #(Queue\.\w+\[\d+\]) > 256 then\n\s*warn\([^\n]*\)\n\s*end\n\s*(table\.insert\(\1, [^\n]*\))\n"
    )
    source, changed = queue.subn(rf"if #\1 < {QUEUED} then \2 end\n", source)
    assert changed > 0 and "exceeded 256" not in source, f"a queue was left without its limit ({changed} changed)"
    return source


COST = """-- Added by blink/postprocess.py: what each event costs while a benchmark runs (see there).
local Costs = {{
	Frame = require(ReplicatedStorage.GlobalShared.Utils.frameCosts),
	Reliable = {{ {Reliable} }} :: {{ [number]: string }},
	Unreliable = {{ {Unreliable} }} :: {{ [number]: string }},
	Name = nil :: string?,
	At = 0,
}}

-- `Name` is about to be read: the time since the last one is that one's. Nil once a packet is through.
function Costs.Next(Name: string?)
	local Now = os.clock()
	local Last = Costs.Name
	if Last then
		local Seconds = Costs.Frame.Seconds
		Seconds[Last] = (Seconds[Last] or 0) + Now - Costs.At
	end
	Costs.Name, Costs.At = Name, Now
end

"""


def time(source):
    names = {}
    for remote in ("Reliable", "Unreliable"):
        head = f"\n{remote}.OnClientEvent:Connect("
        assert source.count(head) == 1, f"{source.count(head)} {remote} handlers"
        before, body = source.split(head)
        cut = body.find(".OnClientEvent:Connect(")
        end = body.find("\nend)\n") if cut < 0 else body.rfind("\nend)\n", 0, cut)
        mine, rest = body[:end], body[end:]
        events = re.findall(r"(?:if|elseif) Index == (\d+) then\n[^\n]*?_ReadEVENT_(\w+)\(", mine)
        assert len(events) == len(re.findall(r"if Index == \d+ then", mine)), f"an event of {remote} has no name"
        names[remote] = ", ".join(f'[{index}] = "Net.{event}"' for index, event in events)
        index = "\t\tlocal Index = buffer.readu8(RecieveBuffer, BLOCK_START + 0)\n"
        mine = once(mine, index, index + f"\t\tif Costs.Frame.IsOn then Costs.Next(Costs.{remote}[Index]) end\n")
        source = before + head + mine + "\n\tif Costs.Name then Costs.Next(nil) end" + rest
    first = "\nReliable.OnClientEvent:Connect("
    at = source.index(first) + 1
    return source[:at] + COST.format(**names) + source[at:]


ABSENT = """-- Added by blink/postprocess.py: the event just read names a player who is not here (see there).
local IsAbsent = false

"""


def tolerate(source):
    check = re.compile(
        r'^(\t+)if typeof\((\w+)\) ~= "Instance" then error\([^\n]*\) end\n'
        r'\t+if not \2:IsA\("Player"\) then (error\([^\n]*\)) end\n(\t+table\.insert\((\w+), \2\)\n)?', re.M)
    total = source.count("Expected an Instance, got")
    reads = re.split(r"(?m)^(?=function SerdesFunctions\.)", source)
    absent, done = set(), 0

    def loose(found):
        nonlocal done, is_one
        done += 1
        indent, value, wrong, insert, items = found.groups()
        kind = f'{indent}if {value} and not {value}:IsA("Player") then {wrong} end\n'
        if insert:
            return kind + f"{indent}{items}[Index] = {value}\n"
        # Inside its `if`, an optional one: nil is one of its answers.
        if len(indent) > 1:
            return kind
        is_one = True
        return kind + f"{indent}if not {value} then IsAbsent = true end\n"

    for i, read in enumerate(reads):
        is_one = False
        reads[i] = check.sub(loose, read)
        if is_one:
            absent.add(re.match(r"function (SerdesFunctions\.\w+)", read).group(1))
    source = "".join(reads)
    assert done == total and "Expected an Instance, got" not in source, f"{done} of {total} players let be absent"
    for name in absent:
        call = re.compile(rf"^(\t+)(local [^\n]* = {re.escape(name)}\(\))\n", re.M)
        source, count = call.subn(r"\1\2\n\1if IsAbsent then\n\1\tIsAbsent = false\n\1\tcontinue\n\1end\n", source)
        assert count == 1, f"{count} readers of {name}"
    at = source.index("\nfunction SerdesFunctions.") + 1
    return source[:at] + ABSENT + source[at:]


root = Path(__file__).resolve().parent.parent / "src/Global"
for name in ("Network", "NetworkMeta", "NetworkClasses"):
    path = root / "Server" / f"{name}.luau"
    source = path.read_text()
    assert "File generated by Blink" in source[:400], f"unexpected generated file {path}"
    source = limit(source.replace("--!native\n", "", 1))
    path.write_text(tolerate(source) if "Expected an Instance, got" in source else source)
    path = root / "Client" / f"{name}.luau"
    source = path.read_text()
    assert "File generated by Blink" in source[:400], f"unexpected generated file {path}"
    path.write_text(tolerate(time(source)))
