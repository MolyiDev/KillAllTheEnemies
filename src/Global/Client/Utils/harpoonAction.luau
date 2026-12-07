-- The Harpoon Gun's own pieces working with a shot (Models.md section 55): the harpoon in the muzzle is gone from the
-- shot (harpoonFx flies a copy of it) until it is reeled home, when it slides in from HARPOON_SLIDE ahead, knocks home
-- and rocks; the reel turns as the line pays out, the further the faster the harpoon goes, holds while it sticks, and
-- winds back as it comes home. Its timing is each shot's own (how far the harpoon flies, when it slams, when it is
-- reeled in), so harpoonFx hands it each shot's beats (Fire, Retime) rather than it running on a fixed cycle as
-- gunAction's pieces do. A picture only, written on this client for every harpoon gun it sees fire; the first-person
-- copy places its own pieces from `Shift`. Each piece's travel is read off its body's Pivot and Peak attachments, so a
-- scaled copy is moved by its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local gunAction = require(script.Parent.gunAction)
local HarpoonCore = require(ReplicatedStorage.GlobalShared.Core.HarpoonCore)

local harpoonAction = {}

local Tune = table.freeze({
	-- Radians the reel turns for each stud of line paid out or wound in: a frame of the fastest flight (150 studs a
	-- second) turns it about 25 degrees, so its eight sides are seen to turn rather than strobe.
	PER_STUD = 0.17,
	-- The harpoon slides home over SEAT_TIME (HarpoonCore's SEAT: the server takes the next shot once it is seated) from
	-- its travel's far end, knocks past its seat by OVERSHOOT of its travel and rocks back, over SETTLE_TIME.
	SEAT_TIME = HarpoonCore.Tune.SEAT,
	OVERSHOOT = 0.12,
	SETTLE_TIME = 0.14,
})
harpoonAction.Tune = Tune

-- Called with the tool whose harpoon has just knocked home (harpoonFx's Seat, the clunk's sound).
harpoonAction.OnSeated = nil :: ((tool: Tool) -> ())?

type TPiece =
	{ Weld: Weld, Body: BasePart, Rest: CFrame, Unrest: CFrame, Frame: CFrame, Unpivot: CFrame, Slide: Vector3 }

-- One harpoon gun: its two pieces, and its shot's beats on os.clock: how many studs of line are out at each moment
-- (`Out(now)`: paying out as the harpoon flies, back to nothing as it comes home) and when the harpoon is seated. The
-- reel's turn, the harpoon's place along its travel and its Transparency, and both pieces' shifts, as last written.
type TRig = {
	Harpoon: TPiece,
	Reel: TPiece,
	-- Which shot it is following: a second shot before the first is home takes the pieces over.
	Shot: number,
	Out: (now: number) -> number,
	HomeAt: number,
	IsMoving: boolean,
	HasSeated: boolean,
	Turn: number,
	Amount: number,
	Fade: number,
	Shifts: { [string]: CFrame },
}

-- false: a tool looked at that is no harpoon gun
local rigs: { [Tool]: TRig | false } = {}
local moving: { TRig } = {}

local function pieceOf(handle: Instance, name: string): TPiece?
	local weld = handle:FindFirstChild(name)
	local body = if weld and weld:IsA("Weld") then weld.Part1 else nil
	if not body then return nil end
	local pivot, slide = gunAction.Travel(body)
	local rest = (weld :: Weld).C0
	return {
		Weld = weld :: Weld,
		Body = body,
		Rest = rest,
		Unrest = rest:Inverse(),
		Frame = rest * pivot,
		Unpivot = pivot:Inverse(),
		Slide = slide,
	}
end

local function rigOf(tool: Tool): TRig?
	local found = rigs[tool]
	if found == nil then
		local handle = tool:FindFirstChild("Handle")
		local harpoon = if handle then pieceOf(handle, "Harpoon") else nil
		local reel = if handle then pieceOf(handle, "Reel") else nil
		found = if harpoon and reel
			then {
				Harpoon = harpoon,
				Reel = reel,
				Shot = 0,
				Out = function()
					return 0
				end,
				HomeAt = 0,
				IsMoving = false,
				HasSeated = true,
				Turn = 0,
				Amount = 0,
				Fade = 0,
				Shifts = {},
			}
			else false
		rigs[tool] = found
		tool.Destroying:Once(function()
			rigs[tool] = nil
		end)
	end
	return if found then found else nil
end

-- How far out along its travel the harpoon is `since` seconds into its seat: in from its far end, past its seat and
-- back (1 is the far end, a little under 0 its overshoot).
local function seatAt(since: number): number
	if since < Tune.SEAT_TIME then
		local left = 1 - since / Tune.SEAT_TIME
		return left * left
	end
	local t = math.clamp((since - Tune.SEAT_TIME) / Tune.SETTLE_TIME, 0, 1)
	return -Tune.OVERSHOOT * math.sin(t * math.pi) * (1 - t)
end

-- The reel turned `turn` and the harpoon `amount` along its travel, each written only when it changes.
local function place(rig: TRig, turn: number, amount: number)
	if turn ~= rig.Turn then
		rig.Turn = turn
		local reel = rig.Reel
		local placed = if turn == 0 then reel.Rest else reel.Frame * CFrame.Angles(turn, 0, 0) * reel.Unpivot
		reel.Weld.C0 = placed
		rig.Shifts.Reel = if turn == 0 then nil else placed * reel.Unrest
	end
	if amount ~= rig.Amount then
		rig.Amount = amount
		local harpoon = rig.Harpoon
		local placed = if amount == 0
			then harpoon.Rest
			else harpoon.Frame * CFrame.new(harpoon.Slide * amount) * harpoon.Unpivot
		harpoon.Weld.C0 = placed
		rig.Shifts.Harpoon = if amount == 0 then nil else placed * harpoon.Unrest
	end
end

-- A shot of `tool` fired now: `out(now)` says how many studs of line are out at os.clock `now`, and the harpoon is
-- seated at `homeAt` (os.clock). Returns the shot's number, for Retime; a shot before the last one was home takes the
-- pieces over.
function harpoonAction.Fire(tool: Tool, out: (now: number) -> number, homeAt: number): number
	local rig = rigOf(tool)
	if not rig then return 0 end
	rig.Shot += 1
	rig.Out = out
	rig.HomeAt = homeAt
	rig.HasSeated = false
	if not rig.IsMoving then
		rig.IsMoving = true
		moving[#moving + 1] = rig
	end
	return rig.Shot
end

-- Shot number `shot` of `tool` seats its harpoon at `homeAt` (os.clock), once it knows when it comes home; a shot
-- another has taken the pieces from is not heard.
function harpoonAction.Retime(tool: Tool, shot: number, homeAt: number)
	local rig = rigs[tool]
	if rig and rig.Shot == shot then rig.HomeAt = homeAt end
end

function harpoonAction.Step(now: number)
	for index = #moving, 1, -1 do
		local rig = moving[index]
		local seatFrom = rig.HomeAt - Tune.SEAT_TIME
		local isOut = now < seatFrom
		local fade = if isOut then 1 else 0
		if fade ~= rig.Fade then
			rig.Fade = fade
			-- Transparency, not LocalTransparencyModifier: first person and the scene cameras own that one.
			rig.Harpoon.Body.Transparency = fade
		end
		-- The reel follows the line: out as it pays out, back as it winds in, at rest once the harpoon is home.
		local turn = if isOut then rig.Out(now) * Tune.PER_STUD else 0
		if isOut then
			place(rig, turn, 0)
			continue
		end

		local since = now - seatFrom
		if not rig.HasSeated and since >= Tune.SEAT_TIME then
			rig.HasSeated = true
			local seated = harpoonAction.OnSeated
			local handle = rig.Harpoon.Weld.Parent
			local tool = if handle then handle.Parent else nil
			if seated and tool and tool:IsA("Tool") then seated(tool) end
		end
		if since < Tune.SEAT_TIME + Tune.SETTLE_TIME then
			place(rig, 0, seatAt(since))
			continue
		end

		place(rig, 0, 0)
		rig.IsMoving = false
		moving[index] = moving[#moving]
		moving[#moving] = nil
	end
end

-- Whether `name` is one of the harpoon gun's pieces this module poses.
function harpoonAction.IsPiece(name: string): boolean
	return name == "Harpoon" or name == "Reel"
end

-- Where the piece `name` of `tool` has gone from its rest, in the Handle's space at the held tool's size, and its
-- Transparency (the harpoon out). Identity and 0 at rest and for a tool that is no harpoon gun.
function harpoonAction.Shift(tool: Tool, name: string): (CFrame, number)
	local rig = rigs[tool]
	if not rig then return CFrame.identity, 0 end
	return rig.Shifts[name] or CFrame.identity, if name == "Harpoon" then rig.Fade else 0
end

-- The harpoon in `tool`'s muzzle, for a harpoon drawn flying off it (harpoonFx): its piece's body. Nil for a tool that
-- is no harpoon gun.
function harpoonAction.Harpoon(tool: Tool): BasePart?
	local rig = rigOf(tool)
	return if rig then rig.Harpoon.Body else nil
end

return harpoonAction
