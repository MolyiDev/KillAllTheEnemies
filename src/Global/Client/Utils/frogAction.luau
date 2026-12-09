-- The Frog Launcher's own pieces (Models.md section 74): the toadstool ram, the toad sitting in the log's dish and its
-- jaw, alive in the hands and worked by each shot, and the five little toadstools along the log, the bullfrog's charge;
-- the toad purple while the bullfrog is the next shot. A picture only, written on this client for every launcher it
-- sees held (BodyPoseController's Hold, every frame) or fire (WeaponController's Fire, with the server's shot count);
-- the first-person copy places its own pieces from `Shift`. Each piece's travel is read off its body's Pivot and Peak,
-- so a grown launcher moves by its own. Welds and Transparency are written only when they change.
--
-- The motion (Animations.md section 51): the toad sits fat and breathing, its throat working and a croak every few
-- seconds (two quick drops of the jaw, the body lifting on each); a shot is a crouch onto its haunches, the toadstool's
-- punch under its rump and the toad riding it out mouth open; the next toad climbs up out of the dish nose first, pops
-- up past its seat, settles and croaks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local chargeCells = require(script.Parent.chargeCells)
local gunAction = require(script.Parent.gunAction)
local FrogCore = require(ReplicatedStorage.GlobalShared.Core.FrogCore)
local TData = require(ReplicatedStorage.Types.TData)

local frogAction = {}

local FrogTune = FrogCore.Tune
local TAU = 2 * math.pi

local Tune = table.freeze({
	-- The crouch before the leap: the toad squats CROUCH of the ram's travel down and its nose tips up CROUCH_TILT
	-- radians over the RELEASE, the jaw thrown open to GAPE (shares of its Peak: 1 is the file's gape).
	CROUCH = 0.1,
	CROUCH_TILT = math.rad(10),
	GAPE = 1,
	-- The ram: out to its Peak over PUNCH_SECONDS from the shot, held RAM_HOLD_SECONDS, home over HOME_SECONDS (eased),
	-- knocking KNOCK of its travel past its seat over KNOCK_SECONDS: a fat mushroom cap's wobble.
	PUNCH_SECONDS = FrogTune.RELEASE + 0.03,
	RAM_HOLD_SECONDS = 0.04,
	HOME_SECONDS = 0.22,
	KNOCK = 0.09,
	KNOCK_SECONDS = 0.14,
	-- The next toad climbs up over RISE_SECONDS, ending at FrogCore's RELOAD: from SINK of the ram's travel under its
	-- seat, nose up TILT radians, it pops past its seat by POP of that sink and settles over SETTLE_SECONDS, its jaw
	-- gaping as it comes up and snapped shut at SNAP_AT of the rise. Then it croaks once (CROAK_AFTER).
	RISE_SECONDS = 0.18,
	SINK = 0.7,
	TILT = math.rad(24),
	POP = 0.22,
	SETTLE_SECONDS = 0.22,
	RISE_GAPE = 0.8,
	SNAP_AT = 0.75,
	CROAK_AFTER = 0.08,
	-- At rest: the body breathes BREATH of the ram's travel every BREATH_SECONDS (its throat with it, THROAT of the jaw's
	-- Peak); every CROAK_SECONDS (a second wave so no two are alike) it croaks: the jaw drops CROAK_OPEN twice over
	-- CROAK_LENGTH, the body lifting CROAK_LIFT of the ram's travel on each. Past IDLE_STUDS (times the graphics scale)
	-- from the camera a launcher at rest is still: only its shots move it.
	BREATH = 0.03,
	BREATH_SECONDS = 1.3,
	THROAT = 0.06,
	CROAK_SECONDS = 2.9,
	CROAK_JITTER = 0.7,
	CROAK_LENGTH = 0.42,
	CROAK_OPEN = 0.32,
	CROAK_LIFT = 0.05,
	IDLE_STUDS = 70,
	-- Not held for this long (put away, or its holder gone from every frame): it is let go of at rest.
	HELD_SECONDS = 0.25,
	-- The toadstools' lights: lit 0, unlit 1 (Transparency of Neon). With the bullfrog due, all of them breathe between
	-- DUE_LOW and DUE_HIGH DUE_RATE times a second, each a little after the one behind it (never through 0: a
	-- Transparency crossing 0 rebuilds what draws it); as it goes, all flare and go out over SPENT_SECONDS. A breath's
	-- step smaller than CELL_STEP is not written.
	DUE_LOW = 0.08,
	DUE_HIGH = 0.5,
	DUE_RATE = 2.5,
	SPENT_SECONDS = 0.45,
	CELL_STEP = 0.06,
})
frogAction.Tune = Tune

-- How long after a shot its own beats move the launcher: the ram home and knocked, the next toad up, settled and
-- croaked.
local ACTIVE_SECONDS = math.max(
	FrogTune.RELOAD + Tune.SETTLE_SECONDS + Tune.CROAK_AFTER + Tune.CROAK_LENGTH,
	Tune.PUNCH_SECONDS + Tune.RAM_HOLD_SECONDS + Tune.HOME_SECONDS + Tune.KNOCK_SECONDS
)
-- The pieces this module poses, and each purple twin's green piece (BlockyPack's `variants`).
local GREEN_OF: { [string]: string } = table.freeze({
	FrogBull = "Frog",
	FrogJawBull = "FrogJaw",
})
local PIECE_NAMES: { [string]: boolean } = table.freeze({
	Ram = true,
	Frog = true,
	FrogJaw = true,
	FrogBull = true,
	FrogJawBull = true,
})

-- Called as the next toad starts to climb up into the dish, with the held tool and where the toad's middle is: a
-- splash and its sound (FrogController). And as a toad croaks (`isBull` while the bullfrog is in the dish).
frogAction.OnRise = nil :: ((tool: Tool, at: Vector3) -> ())?
frogAction.OnCroak = nil :: ((tool: Tool, at: Vector3, isBull: boolean) -> ())?

type TTwin = { Weld: Weld, Body: BasePart }

-- A moving piece: its Weld and body, its rest and travel (read off the Weld and the body's Pivot and Peak), its twin,
-- and where it has gone from its rest in the Handle's space as last written (nil at rest).
type TPiece = {
	Weld: Weld,
	Body: BasePart,
	Rest: CFrame,
	Unrest: CFrame,
	Frame: CFrame,
	Unpivot: CFrame,
	Slide: Vector3,
	Turn: number,
	Twin: TTwin?,
	Shift: CFrame?,
}

type TRig = {
	Tool: Tool,
	Handle: BasePart,
	HandleSize: Vector3,
	Ram: TPiece,
	Frog: TPiece,
	Jaw: TPiece,
	FrogPieces: { TPiece },
	ByName: { [string]: TPiece },
	Cells: { BasePart }?,
	CellFades: { number },
	ShotAt: number,
	-- The shot's share of the way to the bullfrog (0 to 1), whether the bullfrog is next, and whether it was the shot.
	Charged: number,
	IsDueAfter: boolean,
	IsBullShot: boolean,
	HeldAt: number,
	HasRisen: boolean,
	-- Whether the croak greeting the shot after the rise has been told, and the idle croak last told (its index on the
	-- croak clock): each croak is told once.
	HasGreeted: boolean,
	CroakIndex: number,
	IsAwake: boolean,
	IsStill: boolean,
	IsBull: boolean,
	-- Each colour's Transparency as last written (-1: not yet).
	Fade: number,
	TwinFade: number,
	-- Its own croak clock's offset, so launchers side by side croak apart.
	Phase: number,
}

local rigs: { [Tool]: TRig } = {}
local others: { [Tool]: true } = {}
local awake: { TRig } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function measure(piece: TPiece)
	local pivot, slide, turn = gunAction.Travel(piece.Body)
	local rest = piece.Weld.C0
	piece.Rest = rest
	piece.Unrest = rest:Inverse()
	piece.Frame = rest * pivot
	piece.Unpivot = pivot:Inverse()
	piece.Slide = slide
	piece.Turn = turn
	piece.Shift = nil
end

local function pieceOf(handle: BasePart, name: string): TPiece?
	local weld = handle:FindFirstChild(name)
	local body = if weld and weld:IsA("Weld") then weld.Part1 else nil
	if not body then return nil end
	local piece = {
		Weld = weld :: Weld,
		Body = body,
		Rest = CFrame.identity,
		Unrest = CFrame.identity,
		Frame = CFrame.identity,
		Unpivot = CFrame.identity,
		Slide = Vector3.zero,
		Turn = 0,
		Twin = nil,
		Shift = nil,
	}
	measure(piece)
	return piece
end

local function twinOf(handle: BasePart, name: string): TTwin?
	local weld = handle:FindFirstChild(name)
	local body = if weld and weld:IsA("Weld") then weld.Part1 else nil
	return if body then { Weld = weld :: Weld, Body = body } else nil
end

local function rigOf(tool: Tool): TRig?
	local found = rigs[tool]
	if found or others[tool] then return found end
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil end

	local ram, frog, jaw = pieceOf(handle, "Ram"), pieceOf(handle, "Frog"), pieceOf(handle, "FrogJaw")
	if not (ram and frog and jaw) then
		-- Welds with no body yet: the tool's model is still on its way. No Weld at all: no launcher, for good.
		if not handle:FindFirstChild("Frog") then
			others[tool] = true
			tool.Destroying:Once(function()
				others[tool] = nil
			end)
		end
		return nil
	end

	frog.Twin = twinOf(handle, "FrogBull")
	jaw.Twin = twinOf(handle, "FrogJawBull")
	local cellCount = FrogTune.BULL_EVERY - 1
	local rig: TRig = {
		Tool = tool,
		Handle = handle,
		HandleSize = handle.Size,
		Ram = ram,
		Frog = frog,
		Jaw = jaw,
		FrogPieces = { frog, jaw },
		ByName = { Ram = ram, Frog = frog, FrogJaw = jaw },
		Cells = chargeCells.All(tool, cellCount),
		CellFades = table.create(cellCount, 1),
		ShotAt = -math.huge,
		Charged = 0,
		IsDueAfter = false,
		IsBullShot = false,
		HeldAt = 0,
		HasRisen = true,
		HasGreeted = true,
		CroakIndex = -1,
		IsAwake = false,
		IsStill = false,
		IsBull = false,
		Fade = -1,
		TwinFade = -1,
		Phase = math.random() * Tune.CROAK_SECONDS,
	}
	rigs[tool] = rig
	tool.Destroying:Once(function()
		rigs[tool] = nil
	end)
	return rig
end

local function rest(rig: TRig)
	for _, piece in rig.ByName do
		piece.Weld.C0 = piece.Rest
		piece.Shift = nil
		local twin = piece.Twin
		if twin then twin.Weld.C0 = piece.Rest end
	end
end

-- The launcher was grown (a body scaled with its tools in it): each piece and twin put back at its rest grown as much.
local function regrow(rig: TRig, size: Vector3)
	local grow = size.X / rig.HandleSize.X
	rig.HandleSize = size
	for _, piece in rig.ByName do
		local grown = CFrame.new(piece.Rest.Position * grow) * piece.Rest.Rotation
		piece.Weld.C0 = grown
		local twin = piece.Twin
		if twin then twin.Weld.C0 = grown end
		measure(piece)
	end
	rig.Fade, rig.TwinFade = -1, -1
end

local function wake(rig: TRig)
	if rig.IsAwake then return end
	rig.IsAwake = true
	awake[#awake + 1] = rig
end

-- How far along its travel the ram is `age` seconds after a shot.
local function ramAt(age: number): number
	if age < Tune.PUNCH_SECONDS then
		local share = age / Tune.PUNCH_SECONDS
		return 1 - (1 - share) * (1 - share) * (1 - share)
	end
	age -= Tune.PUNCH_SECONDS + Tune.RAM_HOLD_SECONDS
	if age <= 0 then return 1 end
	if age < Tune.HOME_SECONDS then return 1 - smooth(age / Tune.HOME_SECONDS) end
	age -= Tune.HOME_SECONDS
	if age >= Tune.KNOCK_SECONDS then return 0 end
	local share = age / Tune.KNOCK_SECONDS
	return -Tune.KNOCK * math.sin(share * TAU) * (1 - share)
end

-- A croak's shape at `t` seconds into it (0 to CROAK_LENGTH): two quick drops of the jaw, 0 to 1.
local function croakAt(t: number): number
	if t < 0 or t >= Tune.CROAK_LENGTH then return 0 end
	local share = t / Tune.CROAK_LENGTH
	-- Two bumps, the second a little bigger: rib-BIT.
	local first = math.max(0, math.sin(share * 2 * math.pi)) * 0.75
	local second = math.max(0, -math.sin(share * 2 * math.pi))
	return first + second
end

-- The idle croak clock at `now` for a launcher of phase `phase`: the croak's index and how far into it (seconds).
local function croakClock(now: number, phase: number): (number, number)
	local t = now + phase
	local index = math.floor(t / Tune.CROAK_SECONDS)
	-- Each croak starts a different way into its cycle, so no two follow alike.
	local jitter = (math.sin(index * 12.9898) * 43758.5453) % 1 * Tune.CROAK_JITTER
	return index, t - index * Tune.CROAK_SECONDS - jitter
end

-- The toad's move in its Pivot's space `age` seconds after a shot (nil while it is gone) on a ram of `travel` studs, the
-- jaw's share of its travel (nil: its rest's own), and how much of the rest's own life is let through (0 to 1).
local function frogAt(age: number, travel: number): (CFrame?, number?, number)
	local sink = Tune.SINK * travel
	if age < FrogTune.RELEASE then
		-- The crouch: down on its haunches, nose up, mouth thrown open.
		local share = smooth(age / FrogTune.RELEASE)
		return CFrame.new(0, -Tune.CROUCH * sink * share, 0) * CFrame.Angles(0, 0, -Tune.CROUCH_TILT * share),
			Tune.GAPE * share,
			0
	end
	local riseFrom = FrogTune.RELOAD - Tune.RISE_SECONDS
	if age < riseFrom then return nil, nil, 0 end
	if age < FrogTune.RELOAD then
		local share = (age - riseFrom) / Tune.RISE_SECONDS
		local down = (1 - share) * (1 - share)
		local jaw = if share < Tune.SNAP_AT
			then Tune.RISE_GAPE
			else Tune.RISE_GAPE * (1 - smooth((share - Tune.SNAP_AT) / (1 - Tune.SNAP_AT)))
		return CFrame.new(0, -sink * down, 0) * CFrame.Angles(0, 0, -Tune.TILT * down), jaw, 0
	end
	local since = age - FrogTune.RELOAD
	if since < Tune.SETTLE_SECONDS then
		local share = since / Tune.SETTLE_SECONDS
		local pop = Tune.POP * sink * math.sin(share * math.pi) * (1 - share * 0.6)
		-- Its nose dips as it lands back on its seat.
		local nod = -math.sin(share * math.pi) * Tune.TILT * 0.25
		return CFrame.new(0, pop, 0) * CFrame.Angles(0, 0, nod), 0, share
	end
	-- The croak that greets the shot after it.
	local croakT = since - Tune.SETTLE_SECONDS - Tune.CROAK_AFTER
	local croak = croakAt(croakT)
	if croakT >= 0 and croakT < Tune.CROAK_LENGTH then
		return CFrame.new(0, Tune.CROAK_LIFT * travel * croak, 0), Tune.CROAK_OPEN * croak, 0
	end
	return CFrame.identity, nil, 1
end

-- How a launcher's pieces stand `age` seconds after its last shot at `now` (seconds on any one clock), its ram's
-- travel `ramTravel` studs, its toad's slide `frogSlide` (in its Pivot's space) and its croak clock's `phase`: the
-- ram's share of its slide, the toad's move in its Pivot's space (nil while it is gone), the jaw's share of its turn,
-- and whether an idle croak is under way (its index, or nil). What a held launcher is posed with, and a copy posed by
-- hand (a preview, a shop's card).
function frogAction.PoseAt(
	age: number,
	now: number,
	ramTravel: number,
	frogSlide: Vector3,
	phase: number
): (number, CFrame?, number, number?)
	local ramShare = ramAt(age)
	local frogDelta, jawShare, life = frogAt(age, ramTravel)
	if not frogDelta then return ramShare, nil, 0, nil end

	local ride = if age < FrogTune.RELEASE then CFrame.new(frogSlide * ramShare) else CFrame.identity
	local breathing = math.sin(TAU * now / Tune.BREATH_SECONDS)
	local breath = Tune.BREATH * ramTravel * life * breathing
	local croakIndex, croakT = croakClock(now, phase)
	local croak = croakAt(croakT) * life
	local lift = Tune.CROAK_LIFT * ramTravel * croak
	local idleJaw = Tune.THROAT * (0.5 + 0.5 * breathing) + Tune.CROAK_OPEN * croak
	local jaw = if jawShare then jawShare + (idleJaw - jawShare) * life else idleJaw
	return ramShare, ride * CFrame.new(0, breath + lift, 0) * frogDelta, jaw, if croak > 0 then croakIndex else nil
end

local function place(rig: TRig, piece: TPiece, by: CFrame, delta: CFrame)
	local placed = by * piece.Frame * delta * piece.Unpivot
	local shift = placed * piece.Unrest
	if piece.Shift == shift then return end
	piece.Shift = shift
	local twin = piece.Twin
	if rig.IsBull and twin then
		twin.Weld.C0 = placed
	else
		piece.Weld.C0 = placed
	end
end

-- The toad shown or gone (`isGone`), green or purple (rig.IsBull); Transparency, not LocalTransparencyModifier: first
-- person and the scene cameras own that one.
local function setFade(rig: TRig, isGone: boolean)
	local hasTwins = rig.Frog.Twin ~= nil
	local fade = if isGone or (rig.IsBull and hasTwins) then 1 else 0
	local twinFade = if isGone or not rig.IsBull then 1 else 0
	if fade ~= rig.Fade then
		rig.Fade = fade
		for _, piece in rig.FrogPieces do
			piece.Body.Transparency = fade
		end
	end
	if not hasTwins or twinFade == rig.TwinFade then return end
	rig.TwinFade = twinFade
	for _, piece in rig.FrogPieces do
		local twin = piece.Twin
		if twin then twin.Body.Transparency = twinFade end
	end
end

local function stepCells(rig: TRig, now: number, age: number)
	local cells = rig.Cells
	if not cells then return end
	local isSpent = rig.IsBullShot and age < Tune.SPENT_SECONDS
	local isDue = rig.IsDueAfter
	local lit = math.round(rig.Charged * #cells)
	local fades = rig.CellFades
	for index, cell in cells do
		-- Each toadstool breathes a little after the one behind it: a wave up the log toward the toad.
		local wave = Tune.DUE_LOW
			+ (Tune.DUE_HIGH - Tune.DUE_LOW) * (0.5 + 0.5 * math.sin(TAU * Tune.DUE_RATE * now - index * 0.9))
		local fade = if isSpent then age / Tune.SPENT_SECONDS elseif isDue then wave elseif index <= lit then 0 else 1
		local last = fades[index]
		if fade == last then continue end
		if fade ~= 0 and fade ~= 1 and math.abs(fade - last) < Tune.CELL_STEP then continue end
		fades[index] = fade
		cell.Transparency = fade
	end
end

local function stepRig(rig: TRig, now: number, age: number)
	local ram = rig.Ram
	local travel = ram.Slide.Magnitude
	local ramShare, frogDelta, jaw, croakIndex = frogAction.PoseAt(age, now, travel, rig.Frog.Slide, rig.Phase)
	place(rig, ram, CFrame.identity, CFrame.new(ram.Slide * ramShare))

	-- The bullfrog in the dish is purple: the toad riding out of a shot is the shot's own, the one coming up the next's.
	local isBull = if age < FrogTune.RELEASE then rig.IsBullShot else rig.IsDueAfter
	if isBull ~= rig.IsBull then
		rig.IsBull = isBull
		for _, piece in rig.FrogPieces do
			piece.Shift = nil
		end
	end

	if not rig.HasRisen and age >= FrogTune.RELOAD - Tune.RISE_SECONDS then
		rig.HasRisen = true
		local rise = frogAction.OnRise
		if rise then rise(rig.Tool, rig.Frog.Body.Position) end
	end
	-- The croak greeting the shot after the rise, and each idle one, told once.
	local isCroak = false
	if not rig.HasGreeted and age >= FrogTune.RELOAD + Tune.SETTLE_SECONDS + Tune.CROAK_AFTER then
		rig.HasGreeted = true
		isCroak = true
	elseif croakIndex and croakIndex ~= rig.CroakIndex and age > ACTIVE_SECONDS then
		rig.CroakIndex = croakIndex
		isCroak = true
	end
	local croak = frogAction.OnCroak
	if isCroak and croak then croak(rig.Tool, rig.Frog.Body.Position, rig.IsBull) end

	setFade(rig, frogDelta == nil)
	if frogDelta then
		local frog = rig.Frog
		place(rig, frog, CFrame.identity, frogDelta)
		local by = frog.Shift or CFrame.identity
		place(rig, rig.Jaw, by, gunAction.Moved(Vector3.zero, rig.Jaw.Turn, jaw))
	end

	stepCells(rig, now, age)
end

-- A shot of `tool`, number `count` since it was handed over (the server's), `gun` as its holder has it.
function frogAction.Fire(tool: Tool, count: number, gun: TData.TGun)
	local rig = rigOf(tool)
	if not rig then return end
	local every = FrogCore.BullEvery(gun)
	local charged, isDueAfter = FrogCore.Charge(count, gun)
	rig.Charged = charged / math.max(every - 1, 1)
	rig.IsDueAfter = isDueAfter
	rig.IsBullShot = FrogCore.IsBull(count, gun)
	rig.ShotAt = os.clock()
	rig.HeldAt = rig.ShotAt
	rig.HasRisen = false
	rig.HasGreeted = false
	if not rig.Cells then rig.Cells = chargeCells.All(tool, FrogTune.BULL_EVERY - 1) end
	wake(rig)
end

-- `tool` (a launcher: BodyPoseController asks for the "Frog" hold only) is in a hand this frame: alive at rest.
function frogAction.Hold(tool: Tool)
	local rig = rigOf(tool)
	if not rig then return end
	rig.HeldAt = os.clock()
	local size = rig.Handle.Size
	if size ~= rig.HandleSize then regrow(rig, size) end
	wake(rig)
end

function frogAction.Step(now: number)
	if #awake == 0 then return end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local idleStuds = Tune.IDLE_STUDS * GraphicsQualityController.Scale()
	for index = #awake, 1, -1 do
		local rig = awake[index]
		local age = now - rig.ShotAt
		local isWorking = age < ACTIVE_SECONDS
		if not isWorking and now - rig.HeldAt >= Tune.HELD_SECONDS then
			setFade(rig, false)
			rest(rig)
			rig.IsAwake = false
			rig.IsStill = false
			awake[index] = awake[#awake]
			awake[#awake] = nil
			continue
		end

		if not isWorking and (rig.Handle.Position - eye).Magnitude > idleStuds then
			if not rig.IsStill then
				rig.IsStill = true
				rest(rig)
			end
			continue
		end
		rig.IsStill = false
		stepRig(rig, now, age)
	end
end

function frogAction.IsPiece(name: string): boolean
	return PIECE_NAMES[name] == true
end

-- Where the piece `name` of `tool` has gone from its rest, in the Handle's space at the held tool's size, and its
-- Transparency. A purple twin goes where its green piece goes.
function frogAction.Shift(tool: Tool, name: string): (CFrame, number)
	local green = GREEN_OF[name]
	local rig = rigs[tool]
	if not rig then return CFrame.identity, if green then 1 else 0 end
	local piece = rig.ByName[green or name]
	local shift = if piece then piece.Shift or CFrame.identity else CFrame.identity
	if name == "Ram" then return shift, 0 end
	if green then return shift, if rig.TwinFade < 0 then 1 else rig.TwinFade end
	return shift, math.max(rig.Fade, 0)
end

-- The toad sitting in `tool`'s dish (the body shown: the purple twin's while the bullfrog is in it), for a copy drawn
-- leaving it (frogFx). Nil for a tool that is no launcher.
function frogAction.Frog(tool: Tool): BasePart?
	local rig = rigOf(tool)
	if not rig then return nil end
	local twin = rig.Frog.Twin
	return if rig.IsBull and twin then twin.Body else rig.Frog.Body
end

return frogAction
