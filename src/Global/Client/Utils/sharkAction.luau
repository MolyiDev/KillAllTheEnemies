-- The Shark Launcher's own pieces (Models.md section 66, Animations.md section 47): the ram, the shark lying in the
-- water and its jaw and tail, alive in the hands and worked by each shot, and the cylinder's five charge windows; the
-- shark black while the giant is the next shot. A picture only, written on this client for every launcher it sees held
-- (BodyPoseController's Hold, every frame) or fire (WeaponController's Fire, with the server's shot count); the
-- first-person copy places its own pieces from `Shift`. Each piece's travel is read off its body's Pivot and Peak, so a
-- grown launcher moves by its own. Welds and Transparency are written only when they change.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local chargeCells = require(script.Parent.chargeCells)
local gunAction = require(script.Parent.gunAction)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local TData = require(ReplicatedStorage.Types.TData)

local sharkAction = {}

local SharkTune = SharkCore.Tune
local TAU = 2 * math.pi

local Tune = table.freeze({
	-- The ram: out to its Peak over PUNCH_SECONDS from the shot, held RAM_HOLD_SECONDS, home over HOME_SECONDS (eased: a
	-- heavy plate), knocking KNOCK of its travel past its seat over KNOCK_SECONDS. The shark rides its punch until
	-- SharkCore's RELEASE and is gone (sharkFx flies a copy of it from there).
	PUNCH_SECONDS = SharkTune.RELEASE + 0.02,
	RAM_HOLD_SECONDS = 0.05,
	HOME_SECONDS = 0.2,
	KNOCK = 0.06,
	KNOCK_SECONDS = 0.1,
	-- The next shark comes up over RISE_SECONDS, ending at SharkCore's RELOAD: from SINK of the ram's travel under its
	-- rest and tipped TILT radians nose up, it bobs past its rest by BOB of that sink and settles over SETTLE_SECONDS.
	RISE_SECONDS = 0.2,
	SINK = 0.625,
	TILT = math.rad(16),
	BOB = 0.12,
	SETTLE_SECONDS = 0.18,
	-- Its jaw as it comes up: thrown open to GAPE (shares of its Peak's travel past the file's open: -1 is twice the
	-- file's gape), snapped to SNAP (shut) from SNAP_AT of the rise, SNAP_RATE times as fast as the rest of the rise,
	-- then back open over the settle. Its tail keeps WAG_RISING of its wag while it comes up.
	GAPE = -0.9,
	SNAP = 1,
	SNAP_AT = 0.7,
	SNAP_RATE = 1.6,
	WAG_RISING = 0.35,
	-- At rest: the tail swings WAG of its Peak either way every WAG_SECONDS, a second wave on top so it never repeats;
	-- the jaw works between JAW_REST and JAW_REST + JAW_WORK of the way shut every JAW_SECONDS; the body breathes BREATH
	-- of the ram's travel up and down every BREATH_SECONDS. Past IDLE_STUDS (times the graphics scale) from the camera a
	-- launcher at rest is still: only its shots move it.
	WAG = 0.85,
	WAG_SECONDS = 1.05,
	WAG_SECOND = 0.25,
	WAG_SECOND_SECONDS = 0.37,
	JAW_REST = 0.12,
	JAW_WORK = 0.28,
	JAW_SECONDS = 2.3,
	BREATH = 0.015,
	BREATH_SECONDS = 1.7,
	IDLE_STUDS = 70,
	-- Not held for this long (put away, or its holder gone from every frame): it is let go of at rest.
	HELD_SECONDS = 0.25,
	-- The windows: lit 0, unlit 1 (Transparency of Neon). With the giant due, all of them breathe between DUE_LOW and
	-- DUE_HIGH DUE_RATE times a second (never through 0: a Transparency crossing 0 rebuilds what draws it); as it goes,
	-- all flare and go out over SPENT_SECONDS. A breath's step smaller than CELL_STEP is not written.
	DUE_LOW = 0.08,
	DUE_HIGH = 0.5,
	DUE_RATE = 3,
	SPENT_SECONDS = 0.4,
	CELL_STEP = 0.06,
})
sharkAction.Tune = Tune

-- How long after a shot its own beats move the launcher: the ram home and knocked, the next shark up and settled.
local ACTIVE_SECONDS = math.max(
	SharkTune.RELOAD + Tune.SETTLE_SECONDS,
	Tune.PUNCH_SECONDS + Tune.RAM_HOLD_SECONDS + Tune.HOME_SECONDS + Tune.KNOCK_SECONDS
)
-- The pieces this module poses, and each black twin's blue piece (BlockyPack's `variants`).
local BLUE_OF: { [string]: string } = table.freeze({
	SharkBlack = "Shark",
	SharkJawBlack = "SharkJaw",
	SharkTailBlack = "SharkTail",
})
local PIECE_NAMES: { [string]: boolean } = table.freeze({
	Ram = true,
	Shark = true,
	SharkJaw = true,
	SharkTail = true,
	SharkBlack = true,
	SharkJawBlack = true,
	SharkTailBlack = true,
})

-- Called as the next shark starts to come up out of the water, with the held tool and where the shark's middle is:
-- a splash and its sound (SharkController).
sharkAction.OnRise = nil :: ((tool: Tool, at: Vector3) -> ())?

-- A shark piece's black twin: the same mesh, travel and rest (its Weld's C0 at rest is its blue piece's, so the blue
-- one's place is written on it), shown in its place while the giant is in the channel.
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

-- One launcher: its pieces (by name too, the blue ones and the ram), its windows, the Handle's size it was measured
-- at, the last shot (os.clock) and what its count makes of the windows and the shark's colour, when it was last held,
-- and what was last written.
type TRig = {
	Tool: Tool,
	Handle: BasePart,
	HandleSize: Vector3,
	Ram: TPiece,
	Shark: TPiece,
	Jaw: TPiece,
	Tail: TPiece,
	SharkPieces: { TPiece },
	ByName: { [string]: TPiece },
	Cells: { BasePart }?,
	CellFades: { number },
	ShotAt: number,
	-- The shot's share of the way to the giant (0 to 1), whether it leaves the giant next (the shark coming up after
	-- it is black), and whether it was the giant (the shark riding out of it is black, the windows flare).
	Charged: number,
	IsDueAfter: boolean,
	IsGiantShot: boolean,
	HeldAt: number,
	HasRisen: boolean,
	IsAwake: boolean,
	IsStill: boolean,
	IsBlack: boolean,
	-- The blue set's and the black twins' Transparency as last written (-1: not yet).
	Fade: number,
	TwinFade: number,
}

local rigs: { [Tool]: TRig } = {}
-- Tools whose model is in and is no shark launcher.
local others: { [Tool]: true } = {}
local awake: { TRig } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- `piece`'s rest and travel, read off its Weld as it stands and its body's attachments.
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

	local ram, shark = pieceOf(handle, "Ram"), pieceOf(handle, "Shark")
	local jaw, tail = pieceOf(handle, "SharkJaw"), pieceOf(handle, "SharkTail")
	if not (ram and shark and jaw and tail) then
		-- Welds with no body yet: the tool's model is still on its way (EquipmentWearController draws it once it
		-- arrives). No Weld at all: no launcher, for good.
		if not handle:FindFirstChild("Ram") then
			others[tool] = true
			tool.Destroying:Once(function()
				others[tool] = nil
			end)
		end
		return nil
	end

	shark.Twin = twinOf(handle, "SharkBlack")
	jaw.Twin = twinOf(handle, "SharkJawBlack")
	tail.Twin = twinOf(handle, "SharkTailBlack")
	local rig: TRig = {
		Tool = tool,
		Handle = handle,
		HandleSize = handle.Size,
		Ram = ram,
		Shark = shark,
		Jaw = jaw,
		Tail = tail,
		SharkPieces = { shark, jaw, tail },
		ByName = { Ram = ram, Shark = shark, SharkJaw = jaw, SharkTail = tail },
		Cells = chargeCells.All(tool, SharkTune.GIANT_EVERY - 1),
		CellFades = table.create(SharkTune.GIANT_EVERY - 1, 1),
		ShotAt = -math.huge,
		Charged = 0,
		IsDueAfter = false,
		IsGiantShot = false,
		HeldAt = 0,
		HasRisen = true,
		IsAwake = false,
		IsStill = false,
		IsBlack = false,
		Fade = -1,
		TwinFade = -1,
	}
	rigs[tool] = rig
	tool.Destroying:Once(function()
		rigs[tool] = nil
	end)
	return rig
end

-- Every piece and twin back at its rest.
local function rest(rig: TRig)
	for _, piece in rig.ByName do
		piece.Weld.C0 = piece.Rest
		piece.Shift = nil
		local twin = piece.Twin
		if twin then twin.Weld.C0 = piece.Rest end
	end
end

-- The launcher was grown (a body scaled with its tools in it: Model:ScaleTo grew every Weld from wherever its piece
-- was): each piece and twin put back at its rest grown as much, then measured again.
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

-- How far along its travel the ram is `age` seconds after a shot: out, held, home with a knock past its seat.
local function ramAt(age: number): number
	if age < Tune.PUNCH_SECONDS then
		local share = age / Tune.PUNCH_SECONDS
		return 1 - (1 - share) * (1 - share)
	end
	age -= Tune.PUNCH_SECONDS + Tune.RAM_HOLD_SECONDS
	if age <= 0 then return 1 end
	if age < Tune.HOME_SECONDS then return 1 - smooth(age / Tune.HOME_SECONDS) end
	age -= Tune.HOME_SECONDS
	if age >= Tune.KNOCK_SECONDS then return 0 end
	local share = age / Tune.KNOCK_SECONDS
	return -Tune.KNOCK * math.sin(share * math.pi) * (1 - share)
end

-- The shark's move in its Pivot's space `age` seconds after a shot (nil while it is gone), `sink` studs its deepest,
-- the jaw's share of its travel (nil: its rest's own), and how much of the rest's own life (wag, jaw work, breath)
-- is let through (0 to 1).
local function sharkAt(age: number, sink: number): (CFrame?, number?, number)
	if age < SharkTune.RELEASE then return CFrame.identity, nil, 1 end
	local riseFrom = SharkTune.RELOAD - Tune.RISE_SECONDS
	if age < riseFrom then return nil, nil, 0 end
	if age < SharkTune.RELOAD then
		local share = (age - riseFrom) / Tune.RISE_SECONDS
		local down = (1 - share) * (1 - share)
		local jaw = if share < Tune.SNAP_AT
			then Tune.GAPE * smooth(share / Tune.SNAP_AT)
			else Tune.GAPE + (Tune.SNAP - Tune.GAPE) * smooth(
				(share - Tune.SNAP_AT) / (1 - Tune.SNAP_AT) * Tune.SNAP_RATE
			)
		-- Nose up: the muzzle is -X, so the nose rises turning about -Z.
		return CFrame.new(0, -sink * down, 0) * CFrame.Angles(0, 0, -Tune.TILT * down), jaw, 0
	end
	local since = age - SharkTune.RELOAD
	if since < Tune.SETTLE_SECONDS then
		local share = since / Tune.SETTLE_SECONDS
		local bob = Tune.BOB * sink * math.sin(share * math.pi) * (1 - share)
		return CFrame.new(0, bob, 0), Tune.SNAP * (1 - smooth(share)), share
	end
	return CFrame.identity, nil, 1
end

-- `piece` placed `delta` (a move in its Pivot's space) after `by` (a shift in the Handle's space), written when it
-- changes, on the Weld of the set shown.
local function place(rig: TRig, piece: TPiece, by: CFrame, delta: CFrame)
	local placed = by * piece.Frame * delta * piece.Unpivot
	local shift = placed * piece.Unrest
	if piece.Shift == shift then return end
	piece.Shift = shift
	local twin = piece.Twin
	if rig.IsBlack and twin then
		twin.Weld.C0 = placed
	else
		piece.Weld.C0 = placed
	end
end

-- The shark shown or gone (`isGone`), blue or black (rig.IsBlack); each set's Transparency written when it changes.
-- Transparency, not LocalTransparencyModifier: first person and the scene cameras own that one.
local function setFade(rig: TRig, isGone: boolean)
	local hasTwins = rig.Shark.Twin ~= nil
	local fade = if isGone or (rig.IsBlack and hasTwins) then 1 else 0
	local twinFade = if isGone or not rig.IsBlack then 1 else 0
	if fade ~= rig.Fade then
		rig.Fade = fade
		for _, piece in rig.SharkPieces do
			piece.Body.Transparency = fade
		end
	end
	if not hasTwins or twinFade == rig.TwinFade then return end
	rig.TwinFade = twinFade
	for _, piece in rig.SharkPieces do
		local twin = piece.Twin
		if twin then twin.Body.Transparency = twinFade end
	end
end

-- The windows `age` seconds after the last shot, at `now`: lit to the shot's charge, breathing with the giant due,
-- flaring out after it.
local function stepCells(rig: TRig, now: number, age: number)
	local cells = rig.Cells
	if not cells then return end
	local isSpent = rig.IsGiantShot and age < Tune.SPENT_SECONDS
	local isDue = rig.IsDueAfter
	local lit = math.round(rig.Charged * #cells)
	local breath = Tune.DUE_LOW + (Tune.DUE_HIGH - Tune.DUE_LOW) * (0.5 + 0.5 * math.sin(TAU * Tune.DUE_RATE * now))
	local fades = rig.CellFades
	for index, cell in cells do
		local fade = if isSpent then age / Tune.SPENT_SECONDS elseif isDue then breath elseif index <= lit then 0 else 1
		local last = fades[index]
		if fade == last then continue end
		-- A breath's small step is skipped, never a step onto lit or out.
		if fade ~= 0 and fade ~= 1 and math.abs(fade - last) < Tune.CELL_STEP then continue end
		fades[index] = fade
		cell.Transparency = fade
	end
end

-- How a launcher's pieces stand `age` seconds after its last shot at `now` (seconds on any one clock), its ram's
-- travel `ramTravel` studs and its shark's slide `sharkSlide` (in its Pivot's space): the ram's share of its slide,
-- the shark's move in its Pivot's space (nil while it is gone), and the jaw's and the tail's shares of their turns.
-- What a held launcher is posed with, and a copy posed by hand (the shop's card, ShopController/Stage/Shark).
function sharkAction.PoseAt(
	age: number,
	now: number,
	ramTravel: number,
	sharkSlide: Vector3
): (number, CFrame?, number, number)
	local ramShare = ramAt(age)
	local sharkDelta, jawShare, life = sharkAt(age, Tune.SINK * ramTravel)
	if not sharkDelta then return ramShare, nil, 0, 0 end

	local ride = if age < SharkTune.RELEASE then CFrame.new(sharkSlide * ramShare) else CFrame.identity
	local breath = Tune.BREATH * ramTravel * life * math.sin(TAU * now / Tune.BREATH_SECONDS)
	local work = Tune.JAW_REST + Tune.JAW_WORK * (0.5 + 0.5 * math.sin(TAU * now / Tune.JAW_SECONDS))
	local jaw = if jawShare then jawShare + (work - jawShare) * life else work
	local wag = Tune.WAG * math.sin(TAU * now / Tune.WAG_SECONDS)
		+ Tune.WAG_SECOND * math.sin(TAU * now / Tune.WAG_SECOND_SECONDS)
	local wagShare = Tune.WAG_RISING + (1 - Tune.WAG_RISING) * life
	return ramShare, ride * CFrame.new(0, breath, 0) * sharkDelta, jaw, wag * wagShare
end

-- One awake launcher a frame on, `age` seconds after its last shot.
local function stepRig(rig: TRig, now: number, age: number)
	local ram = rig.Ram
	local travel = ram.Slide.Magnitude
	local ramShare, sharkDelta, jaw, wag = sharkAction.PoseAt(age, now, travel, rig.Shark.Slide)
	place(rig, ram, CFrame.identity, CFrame.new(ram.Slide * ramShare))

	-- The giant in the channel is black: the shark riding out of a shot is the shot's own (the giant's black), the one
	-- coming up after it the next shot's.
	local isBlack = if age < SharkTune.RELEASE then rig.IsGiantShot else rig.IsDueAfter
	if isBlack ~= rig.IsBlack then
		rig.IsBlack = isBlack
		-- The other set takes the Welds over: all written again this frame.
		for _, piece in rig.SharkPieces do
			piece.Shift = nil
		end
	end

	if not rig.HasRisen and age >= SharkTune.RELOAD - Tune.RISE_SECONDS then
		rig.HasRisen = true
		local rise = sharkAction.OnRise
		if rise then rise(rig.Tool, rig.Shark.Body.Position) end
	end
	setFade(rig, sharkDelta == nil)
	if sharkDelta then
		local shark = rig.Shark
		place(rig, shark, CFrame.identity, sharkDelta)
		local by = shark.Shift or CFrame.identity
		place(rig, rig.Jaw, by, gunAction.Moved(Vector3.zero, rig.Jaw.Turn, jaw))
		place(rig, rig.Tail, by, gunAction.Moved(Vector3.zero, rig.Tail.Turn, wag))
	end

	stepCells(rig, now, age)
end

-- A shot of `tool`, number `count` since it was handed over (the server's), `gun` as its holder has it: its pieces set
-- going, its windows counted on and the shark's colours worked out.
function sharkAction.Fire(tool: Tool, count: number, gun: TData.TGun)
	local rig = rigOf(tool)
	if not rig then return end
	local every = SharkCore.GiantEvery(gun)
	local charged, isDueAfter = SharkCore.Charge(count, gun)
	rig.Charged = charged / math.max(every - 1, 1)
	rig.IsDueAfter = isDueAfter
	rig.IsGiantShot = SharkCore.IsGiant(count, gun)
	rig.ShotAt = os.clock()
	rig.HeldAt = rig.ShotAt
	rig.HasRisen = false
	if not rig.Cells then rig.Cells = chargeCells.All(tool, SharkTune.GIANT_EVERY - 1) end
	wake(rig)
end

-- `tool` (a launcher: BodyPoseController asks for the "Shark" hold only) is in a hand this frame: alive at rest.
function sharkAction.Hold(tool: Tool)
	local rig = rigOf(tool)
	if not rig then return end
	rig.HeldAt = os.clock()
	local size = rig.Handle.Size
	if size ~= rig.HandleSize then regrow(rig, size) end
	wake(rig)
end

function sharkAction.Step(now: number)
	if #awake == 0 then return end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local idleStuds = Tune.IDLE_STUDS * GraphicsQualityController.Scale()
	for index = #awake, 1, -1 do
		local rig = awake[index]
		local age = now - rig.ShotAt
		local isWorking = age < ACTIVE_SECONDS
		if not isWorking and now - rig.HeldAt >= Tune.HELD_SECONDS then
			-- Let go of at rest.
			setFade(rig, false)
			rest(rig)
			rig.IsAwake = false
			rig.IsStill = false
			awake[index] = awake[#awake]
			awake[#awake] = nil
			continue
		end

		-- Far off and between shots it holds still at rest, once.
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

-- Whether `name` is one of the launcher's pieces this module poses.
function sharkAction.IsPiece(name: string): boolean
	return PIECE_NAMES[name] == true
end

-- Where the piece `name` of `tool` has gone from its rest, in the Handle's space at the held tool's size, and its
-- Transparency (the shark gone, or the other colour's). A black twin goes where its blue piece goes. At rest and for a
-- tool that is no launcher: identity, the blue pieces shown and the twins not.
function sharkAction.Shift(tool: Tool, name: string): (CFrame, number)
	local blue = BLUE_OF[name]
	local rig = rigs[tool]
	if not rig then return CFrame.identity, if blue then 1 else 0 end
	local piece = rig.ByName[blue or name]
	local shift = if piece then piece.Shift or CFrame.identity else CFrame.identity
	if name == "Ram" then return shift, 0 end
	if blue then return shift, if rig.TwinFade < 0 then 1 else rig.TwinFade end
	return shift, math.max(rig.Fade, 0)
end

-- The shark lying in `tool`'s channel (the body shown: the black twin's while the giant is in it), for a copy drawn
-- leaving it (sharkFx). Only the shown set's Welds are written, so the hidden one lies wherever it was last put. Nil
-- for a tool that is no launcher.
function sharkAction.Shark(tool: Tool): BasePart?
	local rig = rigOf(tool)
	if not rig then return nil end
	local twin = rig.Shark.Twin
	return if rig.IsBlack and twin then twin.Body else rig.Shark.Body
end

return sharkAction
