-- The Flare Gun working on a shot (Models.md section 56): the barrel is thrown open about its hinge's pin, the spent
-- shell is gone from the chamber (flareFx throws a copy of it out over the shoulder at EJECT_AT), the next shell slides
-- in from behind the chamber and seats, the barrel snaps shut, and the lanyard ring under the butt swings from each
-- jolt. Its pieces (GunsCore.PIECES `Tube`, `Shell`, `Lanyard`) are posed together, not each on a travel of its own as
-- gunAction's are: the shell is in the barrel, so it rides the barrel's drop while it slides along the bore. Where each
-- goes is read off its own `Pivot` and `Peak` (the barrel's turn about the pin, the shell's slide back to where the
-- next one starts, the ring's axis), so a scaled copy is posed by its own. The hammer is gunAction's. A picture only,
-- written on this client for every flare gun it sees fire (gunAction calls Kick and Step); the first-person copy
-- places its own pieces from `Shift`. It reads a piece's travel as gunAction does (Travel, Moved), never requiring it:
-- gunAction hands a shot and the frame's step here.
local jointWrites = require(script.Parent.jointWrites)

local flareAction = {}

local Tune = table.freeze({
	-- Seconds after the shot. The whole cycle is shut by CLOSE_AT + CLOSE_TIME (0.42 s), inside the gun's 0.55 s
	-- between shots; the ring swings on a little past it.
	-- The barrel is thrown open (over OPEN_TIME, a hit that eases out), past its stop by OVERSHOOT of its drop, and
	-- settles back on it as a spring (SETTLE_TIME a swing, fading over SETTLE_FADE).
	OPEN_AT = 0.05,
	OPEN_TIME = 0.08,
	OVERSHOOT = 0.12,
	SETTLE_TIME = 0.07,
	SETTLE_FADE = 0.04,
	-- The spent shell flies out of the open chamber (flareFx throws it) as the barrel reaches its stop.
	EJECT_AT = 0.12,
	-- The next shell, hidden from the shot (it flew) until LOAD_AT, fades in over FADE_TIME a whole shell behind the
	-- chamber and slides home by SEAT_AT, faster as it goes (a thumb pushing it in), then knocks back BUMP of its slide
	-- and home over BUMP_TIME.
	LOAD_AT = 0.17,
	FADE_TIME = 0.04,
	SEAT_AT = 0.3,
	BUMP = 0.06,
	BUMP_TIME = 0.05,
	-- The barrel is snapped shut (over CLOSE_TIME, speeding up into the frame), then bounces off it by BOUNCE of its drop
	-- (a swing BOUNCE_TIME long, fading over BOUNCE_FADE).
	CLOSE_AT = 0.36,
	CLOSE_TIME = 0.06,
	BOUNCE = 0.06,
	BOUNCE_TIME = 0.05,
	BOUNCE_FADE = 0.03,
	-- The ring swings as a pendulum kicked by the shot, the barrel's opening (OPEN_AT) and its snap shut (CLOSE_AT +
	-- CLOSE_TIME): each kick this many degrees, the swing SWING_TIME long, fading over SWING_FADE.
	KICKS = table.freeze({ { At = 0, Degrees = 28 }, { At = 0.05, Degrees = -14 }, { At = 0.42, Degrees = 18 } }),
	SWING_TIME = 0.32,
	SWING_FADE = 0.16,
})
flareAction.Tune = Tune

-- A swing, a bump or a bounce this many of its fades after it began is under a hundredth of its size: it is still.
local STILL_FADES = 5
-- The rig is let go once the snap shut's swing is still.
local CYCLE = Tune.CLOSE_AT + Tune.CLOSE_TIME + Tune.SWING_FADE * STILL_FADES

type TPiece = { Weld: Weld, Body: BasePart, Rest: CFrame, Frame: CFrame, Unframe: CFrame, Slide: Vector3, Turn: number }

-- One flare gun's pieces and its state: the ring's turn at its Peak in degrees (it names only the axis), the shot's
-- time, the barrel's drop it began from (a shot while it is still open throws it open from there), the barrel's drop,
-- the shell's slide and fade as last written, and each piece's place off its rest in the Handle's space.
type TRig = {
	Tube: TPiece,
	Shell: TPiece,
	Lanyard: TPiece,
	LanyardDegrees: number,
	At: number,
	From: number,
	Drop: number,
	Slide: number,
	Fade: number,
	IsMoving: boolean,
	Shifts: { [string]: CFrame },
}

-- false: a tool looked at that is no flare gun
local rigs: { [Tool]: TRig | false } = {}
local moving: { TRig } = {}

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- A piece's travel off its body's Pivot and Peak, as gunAction.Travel reads it: the Pivot, the slide in its space and
-- the turn about its X.
local function travel(body: BasePart): (CFrame, Vector3, number)
	local pivot = body:FindFirstChild("Pivot")
	local peak = body:FindFirstChild("Peak")
	if not (pivot and pivot:IsA("Attachment") and peak and peak:IsA("Attachment")) then
		return CFrame.identity, Vector3.zero, 0
	end
	local moved = pivot.CFrame:ToObjectSpace(peak.CFrame)
	local up = moved.YVector
	return pivot.CFrame, moved.Position, math.atan2(up.Z, up.Y)
end

local function pieceOf(handle: Instance, name: string): TPiece?
	local weld = handle:FindFirstChild(name)
	local body = if weld and weld:IsA("Weld") then weld.Part1 else nil
	if not body then return nil end
	local rest = (weld :: Weld).C0
	local pivot, slide, turn = travel(body)
	local frame = rest * pivot
	return {
		Weld = weld :: Weld,
		Body = body,
		Rest = rest,
		Frame = frame,
		Unframe = frame:Inverse(),
		Slide = slide,
		Turn = turn,
	}
end

local function find(tool: Tool): TRig | false
	local handle = tool:FindFirstChild("Handle")
	if not handle then return false end
	local tube, shell, lanyard = pieceOf(handle, "Tube"), pieceOf(handle, "Shell"), pieceOf(handle, "Lanyard")
	if not (tube and shell and lanyard) then return false end
	return {
		Tube = tube,
		Shell = shell,
		Lanyard = lanyard,
		LanyardDegrees = math.deg(lanyard.Turn),
		At = 0,
		From = 0,
		Drop = 0,
		Slide = 0,
		Fade = 0,
		IsMoving = false,
		Shifts = {},
	}
end

local function rigOf(tool: Tool): TRig?
	local rig = rigs[tool]
	if rig == nil then
		rig = find(tool)
		rigs[tool] = rig
		tool.Destroying:Once(function()
			rigs[tool] = nil
		end)
	end
	return rig or nil
end

-- A piece moved `amount` of its travel, as a shift in the Handle's space (about its own Pivot): gunAction.Moved.
local function shiftOf(piece: TPiece, amount: number): CFrame
	return piece.Frame * CFrame.new(piece.Slide * amount) * CFrame.Angles(piece.Turn * amount, 0, 0) * piece.Unframe
end

-- The barrel's drop (1 is open on its stop) `age` seconds after a shot that came with it at `from`.
local function dropAt(age: number, from: number): number
	if age < Tune.OPEN_AT then return from end
	local opening = age - Tune.OPEN_AT
	if opening < Tune.OPEN_TIME then
		local left = 1 - opening / Tune.OPEN_TIME
		return from + (1 + Tune.OVERSHOOT - from) * (1 - left * left)
	end
	if age < Tune.CLOSE_AT then
		local since = age - Tune.OPEN_AT - Tune.OPEN_TIME
		return 1 + Tune.OVERSHOOT * math.exp(-since / Tune.SETTLE_FADE) * math.cos(math.pi * since / Tune.SETTLE_TIME)
	end
	local closing = age - Tune.CLOSE_AT
	if closing < Tune.CLOSE_TIME then
		local share = closing / Tune.CLOSE_TIME
		return 1 - share * share
	end
	local since = closing - Tune.CLOSE_TIME
	if since >= Tune.BOUNCE_FADE * STILL_FADES then return 0 end
	return Tune.BOUNCE * math.exp(-since / Tune.BOUNCE_FADE) * math.abs(math.sin(math.pi * since / Tune.BOUNCE_TIME))
end

-- The next shell `age` seconds after the shot: how far back along its slide it is (1 is where it starts), and its
-- Transparency (gone from the shot until it fades in).
local function shellAt(age: number): (number, number)
	if age < Tune.LOAD_AT then return 1, 1 end
	local fade = 1 - ease((age - Tune.LOAD_AT) / Tune.FADE_TIME)
	if age < Tune.SEAT_AT then
		local left = 1 - (age - Tune.LOAD_AT) / (Tune.SEAT_AT - Tune.LOAD_AT)
		return left * left * (2 - left), fade
	end
	local since = age - Tune.SEAT_AT
	if since >= Tune.BUMP_TIME * STILL_FADES then return 0, fade end
	return Tune.BUMP * math.max(math.sin(math.pi * since / Tune.BUMP_TIME), 0) * math.exp(-since / Tune.BUMP_TIME), fade
end

-- The ring's swing, in degrees, `age` seconds after the shot: each kick's damped swing added.
local function swingAt(age: number): number
	local degrees = 0
	for _, kick in Tune.KICKS do
		local since = age - kick.At
		if since < 0 then continue end
		degrees += kick.Degrees * math.exp(-since / Tune.SWING_FADE) * math.sin(2 * math.pi * since / Tune.SWING_TIME)
	end
	return degrees
end

-- The barrel dropped `drop` and the shell in it `slide` back along the bore, written only when either moved: through the
-- ring's long swing they are still.
local function placeBarrel(rig: TRig, drop: number, slide: number)
	if drop == rig.Drop and slide == rig.Slide then return end
	rig.Drop, rig.Slide = drop, slide
	local shifts = rig.Shifts
	local tube = shiftOf(rig.Tube, drop)
	jointWrites.C0(rig.Tube.Weld, tube * rig.Tube.Rest)
	shifts.Tube = tube
	-- In the barrel: its slide along the bore at rest, then the barrel's drop.
	local shell = tube * shiftOf(rig.Shell, slide)
	jointWrites.C0(rig.Shell.Weld, shell * rig.Shell.Rest)
	shifts.Shell = shell
end

local function placeRing(rig: TRig, swing: number)
	local lanyard = if rig.LanyardDegrees ~= 0
		then shiftOf(rig.Lanyard, swing / rig.LanyardDegrees)
		else CFrame.identity
	-- Still between jolts: written only when it swung (jointWrites holds every write of these Welds).
	jointWrites.C0(rig.Lanyard.Weld, lanyard * rig.Lanyard.Rest)
	rig.Shifts.Lanyard = lanyard
end

local function settle(rig: TRig)
	rig.Drop, rig.Slide = 0, 0
	for _, piece in { rig.Tube, rig.Shell, rig.Lanyard } do
		jointWrites.C0(piece.Weld, piece.Rest)
	end
	if rig.Fade ~= 0 then
		rig.Fade = 0
		rig.Shell.Body.Transparency = 0
	end
	table.clear(rig.Shifts)
end

-- A shot of `tool`: nothing for a tool that is no flare gun.
function flareAction.Kick(tool: Tool)
	local rig = rigOf(tool)
	if not rig then return end
	rig.At = os.clock()
	rig.From = math.clamp(rig.Drop, 0, 1)
	if rig.IsMoving then return end
	rig.IsMoving = true
	moving[#moving + 1] = rig
end

function flareAction.Step(now: number)
	for index = #moving, 1, -1 do
		local rig = moving[index]
		local age = now - rig.At
		if age < CYCLE then
			local slide, fade = shellAt(age)
			if fade ~= rig.Fade then
				rig.Fade = fade
				-- Transparency, not LocalTransparencyModifier: first person and the scene cameras own that one.
				rig.Shell.Body.Transparency = fade
			end
			placeBarrel(rig, dropAt(age, rig.From), slide)
			placeRing(rig, swingAt(age))
			continue
		end

		settle(rig)
		rig.IsMoving = false
		moving[index] = moving[#moving]
		moving[#moving] = nil
	end
end

-- Whether `name` is one of the flare gun's pieces this module poses.
function flareAction.IsPiece(name: string): boolean
	return name == "Tube" or name == "Shell" or name == "Lanyard"
end

-- Where the piece `name` of `tool` has gone from its rest, in the Handle's space at the held tool's size, and its
-- Transparency (the shell flown, then fading in). Identity and 0 at rest and for a tool that is no flare gun.
function flareAction.Shift(tool: Tool, name: string): (CFrame, number)
	local rig = rigs[tool]
	if not rig then return CFrame.identity, 0 end
	return rig.Shifts[name] or CFrame.identity, if name == "Shell" then rig.Fade else 0
end

-- The shell in the barrel of `tool`, for a flare drawn flying off it and a spent case thrown out of it (flareFx): its
-- piece's body and where it lies at rest (its Weld's C0, in the Handle's space). Nil for a tool that is no flare gun.
function flareAction.Shell(tool: Tool): (BasePart?, CFrame)
	local rig = rigOf(tool)
	if not rig then return nil, CFrame.identity end
	return rig.Shell.Body, rig.Shell.Rest
end

-- Where a shell seated in `tool`'s barrel lies in its Handle's space now (at rest, or in the barrel as it is dropped):
-- the spent case leaves from it and the next one seats there.
function flareAction.Seated(tool: Tool): CFrame
	local rig = rigOf(tool)
	if not rig then return CFrame.identity end
	return (rig.Shifts.Tube or CFrame.identity) * rig.Shell.Rest
end

return flareAction
