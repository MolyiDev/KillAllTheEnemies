#!/usr/bin/env python3
"""The whole game's benchmark: every screen, ability, gun, enemy, boss move, event, look and place, one after another,
each measured by the game itself (src/*/Client/Bench) and, in Studio, by its MicroProfiler (LibMP).

    python3 tools/bench/bench.py studio game|lobby|afk <label> [--only=word,word] [--map=FossilDig] [--keep] [--fast] [--hidden]
        Starts a playtest (one already running is somebody else's: it stops there), runs every case, or those whose
        names hold a word, and stops it (--keep leaves it up). About 45 minutes for a whole place, 25 with --fast, which
        leaves the MicroProfiler out: frame lengths and the labelled hooks only. The window must be on show the whole time;
        --map plays a map other than the one saved in the place (ServerStorage.StudioMap, put back after).
        --hidden runs without: what the scripts and the UI cost is right, what the world costs to draw is missing.
    python3 tools/bench/bench.py sober game|lobby|afk <label> --only=<words> [--level=10] [--gpu=radeon|nvidia]
        The TEST place in the user's Sober at a graphics level: opens it on their screen and account, so only on their yes.
        --gpu=radeon: this PC's weak chip, the nearest it has to a player's laptop.
    python3 tools/bench/bench.py phone <label> [--dumps] [--catch]
        Reads a bench running on the phone (adb logcat) until it is done: start it there with the console's `bench`
        or the admin panel. --dumps fetches a MicroProfiler dump as every phase begins (tools/phone/mp.py), --dumps=9 that
        many seconds into it (the middle of a long one); the dump
        hitches the phone, so read a phase's max and p99 from a run without it. --catch records every
        phase through, CATCH_FRAMES at a time, and keeps only the dump a frame of 200 ms or more fell in (the phone's
        profiler records the frames after it is asked, never those before). Each dump handed over is a hitch of its own.
        Cut short (the game closed, the cable out), it prints the word that starts the rest: `>` and the case it was in.
    python3 tools/bench/bench.py report <run.json> [top]       the worst cases, hitches and leaks
    python3 tools/bench/bench.py case <run.json> <name>        one case whole, with its timers
    python3 tools/bench/bench.py compare <before.json> <after.json> [over ms]
    python3 tools/bench/bench.py unheard <run.json> ...        what the server can tell a client and did in none of these
        Studio runs: what no case brings about (give it both maps' runs and the lobby's)

Runs are saved in performance/bench/runs/. Studio must be on screen and the machine quiet (the run notes the load)."""
import datetime
import json
import math
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import threading
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
RUNS = ROOT / "performance" / "bench" / "runs"
# --catch: frames a recording, one after another through a phase (each frame is about 45 KB of dump).
CATCH_FRAMES = 100
# Two things end a bench nobody touches, and adb's touches count as a finger's: Samsung's Game Booster locks the touch
# screen after 3 minutes and holds the game to 15 fps, then 5; Roblox drops the player after 20. One goes out between two
# cases once TOUCH_SECONDS have gone by, or in the middle of a case that lasts past TOUCH_LATEST. A plain tap, which our
# buttons do not take (they need a held press), high in the middle of the view.
TOUCH_SECONDS = 60
# Android's own words as it runs out of memory (it closes apps, and its system process hangs meanwhile): a freeze with
# one of them in it, or in the second before, is the phone's and not the game's.
PHONE_TROUBLE = re.compile(r"Slow dispatch took|Slow delivery took|Long monitor contention|memory pressure events were "
                           r"skipped after a kill|triggerSource: TRIGGER_SOURCE_LMKD|No processes to kill with adj")
TOUCH_LATEST = 150
TOUCH_AT = "1200 300"
# Touches the game may get beyond ours, a script's presses among them, before a run is stopped: past it something is on the
# glass (the phone on its face, 2026-12-28), pressing buttons on the user's account and turning the camera.
STRAY_TOUCHES = 12
# GB free for a playtest to begin with (it adds up to 4 to Studio's own), and under which one is stopped: at 5% free
# `earlyoom` closes the biggest program, which is a Studio, unsaved work and all. One left open for hours of playtests grows
# (19.9 GB on 2026-12-24, 7.7 just opened): past OLD_GB it is to be saved and opened again.
START_GB = 6
LEAST_GB = 2.5
OLD_GB = 13
sys.path.insert(0, str(ROOT / "tools"))

STARTER = """local GlobalCommandsService = require(game:GetService("ServerScriptService").GlobalServer.Services.GlobalCommandsService)
local player = game:GetService("Players"):GetPlayers()[1]
-- Refused until the runner's save is open.
local from = os.clock()
repeat
	local reply = GlobalCommandsService.Run(player, "bench", { n = 1, %s })
	print("[bench] asked: " .. reply.Text)
	local isRefused = string.find(reply.Text, "not open yet", 1, true) ~= nil
	if isRefused then task.wait(3) end
until not isRefused or os.clock() - from > 60"""


# Counts every word the server sends to a client, by its event's name, so what no case brings about is found
# (`unheard`). The networks' own tables, wrapped where a service calls them.
EVENTS = """local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GlobalServer = game:GetService("ServerScriptService").GlobalServer
local counts = {}
for _, module in { GlobalServer.Network, GlobalServer.NetworkMeta } do
	for scope, events in (require(module) :: any).Server do
		if type(events) ~= "table" then continue end
		for name, event in events do
			if type(event) ~= "table" or not event.FireAll then continue end
			local key = `{scope}.{name}`
			counts[key] = 0
			if table.isfrozen(event) then continue end
			for way, fire in table.clone(event) do
				if type(fire) ~= "function" then continue end
				event[way] = function(...)
					counts[key] += 1
					return fire(...)
				end
			end
		end
	end
end
local value = Instance.new("StringValue")
value.Name = "BenchEvents"
value.Parent = ReplicatedStorage
while true do
	value.Value = game:GetService("HttpService"):JSONEncode(counts)
	task.wait(2)
end"""


def free_gb():
    with open("/proc/meminfo") as info:
        return next(int(line.split()[1]) for line in info if line.startswith("MemAvailable")) / 1024 / 1024


def biggest_studio_gb():
    """What the biggest Studio open takes, 0 with none."""
    listed = subprocess.run(["ps", "-eo", "rss=,args="], capture_output=True, text=True).stdout.splitlines()
    return max((int(line.split()[0]) for line in listed if "RobloxStudioBeta" in line), default=0) / 1024 / 1024


def flag(name, default=None):
    for arg in sys.argv:
        if arg == f"--{name}":
            return True
        if arg.startswith(f"--{name}="):
            return arg.split("=", 1)[1]
    return default


dumping = threading.Lock()
DUMP_FRAMES = 18


def dump(label):
    """One dump at a time; one lost is no reason to lose the run."""
    import mp

    if not dumping.acquire(blocking=False):
        print(f"no dump of {label}: the one before it was still coming", flush=True)
        return
    try:
        mp.fetch(label, DUMP_FRAMES)
    except SystemExit as lost:
        print(lost, flush=True)
    finally:
        dumping.release()


TITLES = {"game": "Game - Roblox Studio", "lobby": "KILL ALL MONSTERS - Roblox Studio", "afk": "AFK - Roblox Studio"}
STARTED = datetime.datetime.now()


def save(label, where, records, start, events=None):
    RUNS.mkdir(parents=True, exist_ok=True)
    path = RUNS / f"{STARTED:%Y-%m-%d_%H%M}-{where}-{label}.json"
    path.write_text(json.dumps({
        "Label": label, "Where": where, "At": STARTED.isoformat(timespec="seconds"),
        "Start": start, "Load": os.getloadavg(), "Cases": records, "Events": events,
    }))
    return path


def one_line(record):
    if record.get("Skipped"):
        return f"  skipped: {record['Skipped']}"
    parts = [f"{p['Phase']} {p['Mean']:.1f}/{p['P99']:.1f}/{p['Max']:.0f}" for p in record["Phases"]]
    if record.get("Note"):
        parts.append(json.dumps(record["Note"]))
    return "  " + "  ".join(parts) + (f"  ERROR {record['Error'][:160]}" if record.get("Error") else "") + "".join(
        f"\n  SCRIPT ERROR x{count:.0f}: {fault}" for fault, count in (record.get("Faults") or {}).items())


# ============================== Studio ==============================

def studio_run(place, label, only, keep, fast, allow_hidden, map_name=None):
    from studio_mcp import PLACES, Studio, lua_string

    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        sys.exit("a playtest is running there already: it is somebody else's")
    title = TITLES[place]
    if not allow_hidden and not is_on_show(title):
        sys.exit(f'"{title}" must be on a desktop on show (--hidden: the scripts\' cost alone)')
    print(f"load {os.getloadavg()[0]:.1f}, {free_gb():.1f} GB free, the biggest Studio {biggest_studio_gb():.1f} GB")
    if biggest_studio_gb() > OLD_GB:
        print("that Studio has grown: save it and open it again soon, or the PC closes it when the RAM is full")
    if free_gb() < START_GB:
        sys.exit(f"under {START_GB} GB of RAM free: Studio could die in the playtest. Close a Studio or wait for the renders")
    events = None
    saved_map = pick_map(studio, map_name) if map_name else None
    try:
        studio.play()
    except SystemExit as error:
        if map_name:
            pick_map(studio, saved_map)
        sys.exit(f"Studio would not start: {error}. Look at its window for a dialog, or restart it")
    for _ in range(60):
        time.sleep(2)
        try:
            if studio.luau("""local p = game:GetService("Players").LocalPlayer
return p ~= nil and p.Character ~= nil and p:FindFirstChild("PlayerScripts") ~= nil""", "Client"):
                break
        except (SystemExit, Exception):
            continue
    time.sleep(12)
    try:
        if not fast:
            studio.call("execute_luau", {"code": (HERE / "agent.client.luau").read_text(), "datamodel_type": "Client"})
        studio.luau(f"""local script = Instance.new("Script")
script.Name = "BenchStarter"
script.Source = {lua_string(STARTER % json.dumps(only or ""))}
local events = Instance.new("Script")
events.Name = "BenchEventsProbe"
events.Source = {lua_string(EVENTS)}
events.Parent = game:GetService("ServerScriptService")
script.Parent = game:GetService("ServerScriptService")
return 1""", "Server")
        records = collect(studio, title, allow_hidden, lambda done: save(label, place, done, {"Only": only}))
        try:
            events = json.loads(studio.luau('return game:GetService("ReplicatedStorage").BenchEvents.Value', "Server"))
        except (SystemExit, Exception) as error:
            print(f"the server's words were not counted: {error}")
        try:
            print(studio.luau(SERVER_FAULTS, "Server"))
        except (SystemExit, Exception) as error:
            print(f"the server's script errors were not read: {error}")
    finally:
        if not keep:
            try:
                studio.stop()
            except SystemExit:
                pass
        if map_name and not keep:
            for _ in range(20):
                try:
                    pick_map(studio, saved_map)
                    break
                except (SystemExit, Exception):
                    time.sleep(1)
            else:
                print(f"ServerStorage.StudioMap is still {map_name}: put it back to {saved_map}")
        elif map_name:
            print(f"ServerStorage.StudioMap is {map_name} until you put it back to {saved_map}")
    path = save(label, place, records, {"Only": only}, events)
    studio.close()
    report(path)


# The server's own (each case's are the client's: Runner).
SERVER_FAULTS = """local seen, lines = {}, {}
for _, entry in game:GetService("LogService"):GetLogHistory() do
	if entry.messageType ~= Enum.MessageType.MessageError or seen[entry.message] then continue end
	seen[entry.message] = true
	if #lines < 20 then table.insert(lines, "SERVER SCRIPT ERROR: " .. string.sub(entry.message, 1, 200)) end
end
return if #lines == 0 then "no script error on the server" else table.concat(lines, "\\n")"""


def pick_map(studio, name):
    """Sets the map a playtest places, in Edit; returns the one it was."""
    return studio.luau(f"""local value = game:GetService("ServerStorage"):FindFirstChild("StudioMap")
assert(value, "no ServerStorage.StudioMap in this place")
local was = value.Value
value.Value = {json.dumps(name)}
return was""", "Edit")


def is_on_show(title):
    """Whether Studio's window is on a desktop on show: on a hidden one it draws the UI and no world."""
    found = subprocess.run(["xdotool", "search", "--onlyvisible", "--name", title], capture_output=True, text=True)
    return found.stdout.strip() != ""


def collect(studio, title, allow_hidden, keep_so_far):
    """Each result as it lands under ReplicatedStorage.BenchResults, paged: execute_luau cuts an answer at about 100 KB."""
    records, quiet = [], 0
    while True:
        time.sleep(3)
        if free_gb() < LEAST_GB:
            print(f"only {free_gb():.1f} GB of RAM left: stopping before Studio dies")
            return records
        try:
            size = studio.luau(f"""local folder = game:GetService("ReplicatedStorage"):FindFirstChild("BenchResults")
local value = folder and folder:FindFirstChild("{len(records) + 1}")
if value then return #value.Value end
return if folder and not game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Bench") then -1 else 0""", "Client")
        except SystemExit:
            size = 0
        if size == -1:
            return records
        if not size:
            quiet += 1
            if quiet % 4 == 0 and studio.mode() == "Edit":
                print("the playtest was stopped from outside")
                return records
            if not records and quiet == 40 and not studio.luau(
                'return game:GetService("ReplicatedStorage"):FindFirstChild("BenchResults") ~= nil', "Client"):
                sys.exit("the bench never began: read the playtest's output (a module that failed to load stops it all)")
            # The tutorial is one case of about five minutes, more on a slow machine.
            if quiet > 200:
                print("nothing for ten minutes: stopping")
                return records
            continue
        quiet = 0
        text = ""
        while len(text.encode()) < size:
            text += studio.luau(f"""local value = game:GetService("ReplicatedStorage").BenchResults["{len(records) + 1}"]
return string.sub(value.Value, {len(text.encode()) + 1}, {len(text.encode()) + 60000})""", "Client")
        record = json.loads(text)
        records.append(record)
        record["IsHidden"] = not is_on_show(title)
        if record["IsHidden"] and not allow_hidden:
            sys.exit("Studio went off the screen: it draws no world there (--hidden takes the scripts' cost alone)")
        keep_so_far(records)
        print(f"{len(records):3d} {record['Case']} #{record['Pass']}\n{one_line(record)}", flush=True)


# ============================== Sober (Roblox's own player, on this PC) ==============================

SOBER = pathlib.Path.home() / ".var/app/org.vinegarhq.Sober/data/sober"
SOBER_ID = "org.vinegarhq.Sober"
TEST_PLACES = {"game": 131663110055306, "lobby": 98738088429658, "afk": 122709818965099}


def sober_is_open():
    return SOBER_ID in subprocess.run(["flatpak", "ps", "--columns=application"], capture_output=True, text=True,
                                      check=False).stdout


def on_main_screen(is_on):
    """While it is on, bspwm opens Sober's window on the main screen: the user works on the other (2026-12-30)."""
    if not shutil.which("bspc"):
        return
    subprocess.run(["bspc", "rule", "-r", f"{SOBER_ID}:*:*"], check=False, capture_output=True)
    if not is_on:
        return
    main = subprocess.run(["bspc", "query", "-M", "-m", "primary", "--names"], capture_output=True, text=True,
                          check=False).stdout.strip()
    if main:
        subprocess.run(["bspc", "rule", "-a", SOBER_ID, f"monitor={main}"], check=False, capture_output=True)


def set_quality(level):
    """The player's saved graphics level, written while it is closed. Returns the one it had."""
    path = max(SOBER.glob("appData/GlobalBasicSettings_*.xml"), key=lambda p: p.stat().st_mtime)
    text = path.read_text()
    found = re.search(r'(<token name="SavedQualityLevel">)(\d+)(</token>)', text)
    if not found:
        sys.exit("no graphics level in Sober's settings")
    path.write_text(text[:found.start()] + found[1] + str(level) + found[3] + text[found.end():])
    return int(found[2])


def sober_run(place, label, only, level, gpu):
    """The TEST place played by the user's own Sober, on their yes: their screen and their account. The PC is watched all
    along (pc_load), and a phase something else was busy in is marked."""
    import pc_load

    if sober_is_open():
        sys.exit("Sober is open: the user may be playing")
    # Its shell's keys are nobody's business in there.
    unset = [f"--unset-env={name}" for name in os.environ if re.search(r"KEY|TOKEN|SECRET|PASS", name)]
    chosen = {"radeon": ["--env=VK_LOADER_DRIVERS_SELECT=*radeon*"], "nvidia": ["--env=VK_LOADER_DRIVERS_SELECT=*nvidia*"]}
    link = f"roblox://placeId={TEST_PLACES[place]}&launchData=" + (f"bench:{only}" if only else "bench:")
    watch = pc_load.Watch(r"(?i)sober")
    watch.start()
    time.sleep(6)
    print("before it:", pc_load.line(watch.samples[-1]), flush=True)
    was = set_quality(level)
    records, start, pieces, spans, case, opened = [], {}, {}, {}, "", None
    log = SOBER / "sober_logs" / "latest.log"
    old = log.resolve()
    on_main_screen(True)
    game = subprocess.Popen(["flatpak", "run", *unset, *chosen.get(gpu, []), SOBER_ID, link], stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, start_new_session=True)
    try:
        until = time.monotonic() + 60
        while log.resolve() == old and time.monotonic() < until:
            time.sleep(0.5)
        if log.resolve() == old:
            sys.exit("Sober wrote no log: it did not start")
        until, heard = time.monotonic() + 150, open(log.resolve(), errors="replace")
        rest = ""
        while True:
            read = heard.readline()
            if not read.endswith("\n"):
                rest += read
                if time.monotonic() > until:
                    print("NOTHING HEARD for too long: stopped here", flush=True)
                    break
                time.sleep(0.05)
                continue
            line, rest = rest + read, ""
            chip = re.search(r"(?i)vulkan.*(radv|radeon|nvidia|llvmpipe)[^\"]*", line)
            if chip and not opened:
                opened = chip[0][:140]
                print(f"drawn by: {opened}", flush=True)
            if start and re.search(r"replicator disconnect reason to \d+|Client has been disconnected", line):
                print(f"DISCONNECTED in {case}: stopped here", flush=True)
                break
            found = re.search(r"\[bench\] (START|CASE|PHASE|FREEZE|RESULT|DONE)(\+?) (.*)$", line.rstrip())
            if not found:
                continue
            until = time.monotonic() + 150
            kind, more, body = found.groups()
            if more:
                pieces[kind] = pieces.get(kind, "") + body
                continue
            try:
                data = json.loads(pieces.pop(kind, "") + body)
            except json.JSONDecodeError:
                continue
            if kind == "START":
                start = data
                print(f"{data['Cases']} cases, tier {data['Tier']}, place version {data.get('PlaceVersion')}", flush=True)
            elif kind == "CASE":
                case, spans = data["Case"], {}
            elif kind == "PHASE":
                for span in spans.values():
                    span.setdefault("End", time.time())
                spans[data["Phase"]] = {"Start": time.time()}
            elif kind == "FREEZE":
                print(f"  FREEZE {case} {data['Phase']} {data['Ms']} ms", flush=True)
            elif kind == "RESULT":
                time.sleep(1.1)
                for phase in data["Phases"]:
                    span = spans.get(phase["Phase"])
                    phase["Pc"] = watch.between(span["Start"], span.get("End", time.time())) if span else None
                records.append(data)
                save(label, "sober", records, start)
                print(f"{len(records):3d} {data['Case']} #{data['Pass']}\n{one_line(data)}", flush=True)
                for phase in data["Phases"]:
                    for busy in (phase["Pc"] or {}).get("Busy", []):
                        print(f"    THE PC WAS BUSY in {phase['Phase']}: {busy}", flush=True)
            elif kind == "DONE":
                break
    finally:
        on_main_screen(False)
        subprocess.run(["flatpak", "kill", SOBER_ID], check=False)
        game.wait(20)
        time.sleep(1)
        set_quality(was)
        watch.stop()
        print(f"Sober closed, its graphics level back at {was}", flush=True)
    if records:
        report(save(label, "sober", records, start))


# ============================== The phone ==============================

def phone_run(label, with_dumps, catch=False):
    sys.path.insert(0, str(ROOT / "tools" / "phone"))
    import mp
    import phone

    def heat():
        # The skin's and the chip's, and Android's thermal status: the A13 throttles from ~36 C skin.
        try:
            read = phone.temperatures()
        except Exception:
            return None
        return {"Skin": read["temps"].get("SKIN"), "Chip": read["temps"].get("AP"), "Status": read["status"]}

    phone.adb("logcat", "-c")
    awake = phone.keep_awake()
    records, start, pieces, case, seen = [], {}, {}, "", set()
    caught = None
    phase_at = time.monotonic()
    path = None
    is_done = is_cut = False
    trouble_at, stalled = -math.inf, set()
    touched_at = time.monotonic()
    stray = 0

    def touch(after):
        nonlocal touched_at, stray
        if time.monotonic() - touched_at < after:
            return
        touched_at = time.monotonic()
        stray -= 1
        phone.adb("shell", f"input tap {TOUCH_AT}", check=False)

    def touch_long_cases():
        while not is_done and not is_cut:
            time.sleep(5)
            try:
                touch(TOUCH_LATEST)
            except Exception as err:
                print(f"no touch: {err}", flush=True)

    print("waiting for the phone's bench (the console's `bench`, or the admin panel) ...", flush=True)
    print(f"heat {heat()}", flush=True)
    try:
        threading.Thread(target=touch_long_cases, daemon=True).start()
        while not is_done and not is_cut:
            # A long run's stream can end (the phone's log restarting, the cable): take it up again from its last line.
            follow = ["-T", "1"] if start else []
            log = subprocess.Popen(["adb", "logcat", "-v", "raw", *follow], stdout=subprocess.PIPE, text=True,
                                   errors="replace")
            for line in log.stdout:
                if PHONE_TROUBLE.search(line):
                    trouble_at = time.monotonic()
                # The client goes on with its cases without a server: none of them would mean anything.
                cut = re.search(r"replicator disconnect reason to (\d+)", line)
                if cut and start:
                    print(f"DISCONNECTED (code {cut[1]}) in {case}: stopped here", flush=True)
                    is_cut = True
                    break
                # Said with no code when the account joins from somewhere else: most likely the user, playing.
                gone = re.search(r"Client has been disconnected with reason: (.+)", line)
                if gone and start:
                    print(f"DISCONNECTED ({gone[1].strip()}) in {case}: stopped here", flush=True)
                    is_cut = True
                    break
                # Samsung's word for a finger put down on the game.
                if start and "ViewPostIme pointer 0" in line:
                    stray += 1
                    if stray > STRAY_TOUCHES:
                        print(f"TOUCHED {stray} times by something else in {case}: stopped here", flush=True)
                        is_cut = True
                        break
                # The phone's own cap on the game's frames (SurfaceFlinger's word for it): 60 with none.
                cap = re.match(r"DFS = (\d+)", line)
                if cap and start and int(cap[1]) < 60:
                    print(f"THE PHONE CAPPED THE GAME at {cap[1]} fps in {case}: stopped here", flush=True)
                    is_cut = True
                    break
                found = re.search(r"\[bench\] (START|CASE|PHASE|FREEZE|RESULT|DONE)(\+?) (.*)$", line)
                if not found:
                    continue
                # Roblox on Android cuts a printed line at about 1,000 bytes: the runner sends a long one in pieces.
                kind, more, body = found.groups()
                if more:
                    pieces[kind] = pieces.get(kind, "") + body
                    continue
                body = pieces.pop(kind, "") + body
                try:
                    data = json.loads(body)
                except json.JSONDecodeError:
                    print(f"cut short: {body[:100]}")
                    continue
                if kind == "START":
                    start = data
                    # The version its server runs, the published one: a place's date and its newest version move on a save too.
                    print(f"{data['Cases']} cases, tier {data['Tier']}, place version {data.get('PlaceVersion')}", flush=True)
                elif kind == "CASE":
                    case = data["Case"]
                    data["Heat"] = heat()
                    start.setdefault("Heat", {})[f"{case} #{data['Pass']}"] = data["Heat"]
                if kind == "PHASE":
                    phase_at = time.monotonic()
                if kind == "PHASE" and catch:
                    if caught:
                        caught.stop()
                    caught = mp.follow(re.sub(r"[^\w]+", "-", f"freeze {case} {data['Phase']}"), CATCH_FRAMES)
                elif kind == "PHASE" and with_dumps:
                    # A dump is the frames after it is asked for: DUMP_FRAMES are 2.5 s of a phone's crowd, inside a phase of 4.
                    # By a thread, or the words of the phases after it are read late and theirs show the next one.
                    name = re.sub(r"[^\w]+", "-", f"{case} {data['Phase']}")
                    timer = threading.Timer(0.3 if with_dumps is True else float(with_dumps), dump, (name,))
                    timer.daemon = True
                    timer.start()
                elif kind == "FREEZE":
                    is_phone = time.monotonic() - trouble_at < data["Ms"] / 1000 + 1.2
                    if is_phone:
                        stalled.add((case, data["Phase"]))
                    print(f"  FREEZE {case} {data['Phase']} {data['Ms']} ms, {time.monotonic() - phase_at:.1f} s in{'  (the phone, short of memory)' if is_phone else ''}",
                          flush=True)
                    if caught:
                        caught.keep()
                elif kind == "RESULT":
                    key = (data["Case"], data["Pass"])
                    if key in seen:
                        continue
                    seen.add(key)
                    data["Heat"] = start.get("Heat", {}).get(f"{data['Case']} #{data['Pass']}")
                    for phase in data["Phases"]:
                        phase["IsPhone"] = (data["Case"], phase["Phase"]) in stalled
                    stalled.clear()
                    records.append(data)
                    path = save(label, "phone", records, start)
                    skin = (data["Heat"] or {}).get("Skin")
                    print(f"{len(records):3d} {data['Case']} #{data['Pass']}  skin {skin}\n{one_line(data)}", flush=True)
                    touch(TOUCH_SECONDS)
                elif kind == "DONE":
                    is_done = True
                    break
            log.terminate()
            if not is_done and not is_cut:
                print("the phone's log stream ended: taking it up again", flush=True)
                time.sleep(2)
    except KeyboardInterrupt:
        print("stopped here: what was read is kept", flush=True)
    finally:
        if caught:
            caught.stop()
        phone.restore_awake(awake)
    print(f"heat {heat()}", flush=True)
    if not is_done and case:
        print(f'to go on from here, on the phone: bench ">{case}"   (it was in {case}; name the next one if that closed it)')
    if records:
        report(save(label, "phone", records, start))


# ============================== Reading ==============================

def load(path):
    return json.loads(pathlib.Path(path).read_text())


def phases(run):
    for record in run["Cases"]:
        for phase in record["Phases"]:
            yield f"{record['Case']} #{record['Pass']} {phase['Phase']}", phase


def busiest(table, count=4):
    """The top timers of a profile's table, as `timer ms`."""
    return ", ".join(f"{row[0].split('|', 1)[1]} {row[1]:.1f}" for row in (table or [])[:count])


def cpu(phase):
    return (phase["Engine"] or {}).get("RenderCPUFrameTime", 0)


def baseline(run):
    """The place with nothing going on, run again through the bench: how much slower the device got as it went."""
    turns = [(at, r) for at, r in enumerate(run["Cases"], 1) if r.get("IsBase") and r["Phases"]]
    if len(turns) < 2:
        return
    print(f"\nthe same nothing ({turns[0][1]['Case']}) through the run: a case late in it is slower by as much")
    for at, record in turns:
        phase = record["Phases"][0]
        skin = (record.get("Heat") or {}).get("Skin")
        print(f"  after {at:3d} cases  P50 {phase['P50']:5.1f}  CPU {cpu(phase):5.1f}"
              f"  memory {phase.get('MemoryMb', 0):5.0f} MB{f'  skin {skin}' if skin else ''}")
    first, last = (turns[at][1]["Phases"][0].get("MemoryTags") for at in (0, -1))
    if first and last:
        kinds = sorted(set(first) | set(last), key=lambda kind: -last.get(kind, 0))
        print("  what it is made of, MB, the first time and the last: "
              + ", ".join(f"{kind} {first.get(kind, 0)} -> {last.get(kind, 0)}" for kind in kinds))


def report(path, top=25):
    run = load(path)
    rows = list(phases(run))
    print(f"-> {path}")
    hidden = sum(1 for record in run["Cases"] if record.get("IsHidden"))
    if hidden:
        print(f"{hidden} cases ran with Studio off the screen: no world was drawn in them")
    print(f"\n{run['Label']} ({run['Where']}, load {run['Load'][0]:.0f}): {len(run['Cases'])} cases")
    for record in run["Cases"]:
        if record.get("Error") or record.get("Skipped"):
            print(f"  ! {record['Case']}: {record.get('Error') or 'skipped, ' + record['Skipped']}")
        elif record.get("WasOpen") is False:
            print(f"  ! {record['Case']}: never opened (or never reached its end), so its numbers are not of it")
        for fault, count in (record.get("Faults") or {}).items():
            print(f"  ! {record['Case']}: SCRIPT ERROR x{count:.0f}, its numbers may be too low: {fault}")
    baseline(run)
    # A frame's length is held up by the 240 fps cap (or a phone's refresh): the engine's own CPU time is not.
    print("\nheaviest (CPU ms a frame, then the frame's length)")
    for name, p in sorted(rows, key=lambda r: -cpu(r[1]))[:top]:
        labels = sorted(p["Labels"].items() if p["Labels"] else [], key=lambda i: -i[1])[:4]
        print(f"  {cpu(p):6.2f}  mean {p['Mean']:5.1f}  p99 {p['P99']:6.1f}  {name}   {', '.join(f'{k} {v:.2f}' for k, v in labels)}")
    print("\nhitches (longest frame)")
    for name, p in sorted(rows, key=lambda r: -r[1]["Max"])[:top]:
        hitch = p.get("Hitch") or p.get("Profile") or {}
        ours = ", ".join(f"{k} {v:.0f}" for k, v in sorted((p.get("MaxLabels") or {}).items(), key=lambda i: -i[1])[:4])
        whose = "(the phone, short of memory)  " if p.get("IsPhone") else ""
        print(f"  {p['Max']:6.1f}  over16 {p['Over16']:3d}  {name}   {whose}{ours or busiest(hitch.get('Worst'))}")
    print("\nleft behind (instances, Luau MB)")
    for name, p in sorted(rows, key=lambda r: -r[1]["InstancesAdded"])[:10]:
        print(f"  {p['InstancesAdded']:6.0f}  {p['LuauMbAdded']:6.1f}  {name}")
    if any("MemoryMb" in p for _, p in rows):
        print("\nmost memory (the whole game's, MB)")
        for name, p in sorted(rows, key=lambda r: -r[1].get("MemoryMb", 0))[:5]:
            print(f"  {p.get('MemoryMb', 0):6.0f}  {name}")


def unheard(paths):
    """The events no run of `paths` had the server send: each is a card, a show or a state no case brings about."""
    total = {}
    for path in paths:
        for name, count in (json.loads(pathlib.Path(path).read_text()).get("Events") or {}).items():
            total[name] = total.get(name, 0) + count
    if not total:
        sys.exit("none of these runs counted them (Studio runs since 2026-12-24 do)")
    silent = sorted(name for name, count in total.items() if count == 0)
    print(f"{len(total) - len(silent)} of {len(total)} events were sent; never:")
    for name in silent:
        print(f"  {name}")


def show_case(path, wanted):
    for record in load(path)["Cases"]:
        if wanted.lower() not in record["Case"].lower():
            continue
        print(f"== {record['Case']} #{record['Pass']} {record.get('Error', '')}{record.get('Skipped', '')}")
        for p in record["Phases"]:
            print(f"-- {p['Phase']}: mean {p['Mean']} p95 {p['P95']} p99 {p['P99']} max {p['Max']}"
                  f" over16 {p['Over16']} of {p['Frames']}; instances {p['InstancesAdded']:+}, Luau {p['LuauMbAdded']:+} MB")
            print(f"   {p['Engine']}\n   {p['Labels']}")
            for key in ("Profile", "Hitch"):
                profile = p.get(key)
                if not profile or profile.get("Error"):
                    continue
                print(f"   {key}: {profile['Frames']} frames, mean {profile['MeanMs']}, worst {profile['WorstMs']}")
                for table in ("Self", "Incl", "Worst", "WorstIncl"):
                    print(f"     {table}")
                    for row in profile[table][:14]:
                        print(f"       self {row[1]:7.2f} incl {row[2]:7.2f} n {row[3]:6.1f}  {row[0]}")


def compare(before, after, over=0.5):
    a, b = dict(phases(load(before))), dict(phases(load(after)))
    for key in ("Mean", "Max"):
        print(f"{key}, moved by over {over if key == 'Mean' else over * 10} ms")
        moved = [(b[n][key] - a[n][key], n) for n in a if n in b]
        for change, name in sorted(moved):
            if abs(change) >= (over if key == "Mean" else over * 10):
                print(f"  {change:+7.2f}  {a[name][key]:7.2f} -> {b[name][key]:7.2f}  {name}")
    for name in sorted(set(b) - set(a)):
        print(f"  new: {name}")


if __name__ == "__main__":
    # Killed (a `timeout` round it), it still stops the playtest it started: one left up looked like somebody else's.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit("cut off"))
    words = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not words:
        sys.exit(__doc__)
    if words[0] == "studio" and len(words) == 3:
        studio_run(words[1], words[2], flag("only"), flag("keep"), flag("fast"), flag("hidden"),
                   flag("map"))
    elif words[0] == "phone" and len(words) == 2:
        phone_run(words[1], flag("dumps"), flag("catch"))
    elif words[0] == "sober" and len(words) == 3:
        sober_run(words[1], words[2], flag("only"), int(flag("level") or 10), flag("gpu"))
    elif words[0] == "report":
        report(words[1], int(words[2]) if len(words) > 2 else 25)
    elif words[0] == "case":
        show_case(words[1], words[2])
    elif words[0] == "unheard" and len(words) > 1:
        unheard(words[1:])
    elif words[0] == "compare":
        compare(words[1], words[2], float(words[3]) if len(words) > 3 else 0.5)
    else:
        sys.exit(__doc__)
