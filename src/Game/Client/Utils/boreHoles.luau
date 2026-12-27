-- The holes a drill leaves in a rock-roofed map, as the Mythic Chest's is left in the stall's floor (VFX.md 122): at each of
-- the places the map keeps for what drills in and out (Workspace.Arena.Places; tools/maps/places.luau), a shaft under the
-- floor and one over the roof, shut by Lids of the rock's own look (Arena.Bores and its Ceiling's; tools/maps/bores.luau). A
-- drill coming through hides the Lids over its place and shows the hole's model in the shaft (Models.Events.BoreHole<Kind>, one mesh for both,
-- turned over for the roof): the floor heaves up round the mouth (brokenRim), the cut rock hot and then cooling. The floor's
-- lets nobody onto it from its machine starting down it, stands open a while, and then the broken floor falls back in.
-- STAYS seconds after that (a roof's: after it is cold) the hole and all it threw go at once, the first time they are off
-- this player's screen, and the rock is as it was (the user, 2026-12-25). boreFx calls it and has everything it throws.
-- Under a rock roof a hole can be made anywhere else too (Make: the missions' and the events' machines and crystals, which
-- come at random spots): the rock is cut as it opens (rockCut) where a kept place hides its Lids. Four kinds are only ever
-- made for what drills or tears (VFX.md 123; Assets/models/Events/BurstHole):
--   Mega, the mission's giant drill's, roof and floor: an eight-sided mouth its body (12 studs each way) goes through and
--     its feet (14.2) stand round. Standing (BreakFloor's isLeaving false) it is only a hot seam round the skid; leaving, it bursts.
--   Gem, the event's drill's: the pods' hole, as bare as Mega's while it stands.
--   Socket, where a crystal of the rain tore out of the roof (roof alone).
--   Root, where a giant crystal burst out of the floor (floor alone), shut to everybody from the moment it opens, whose floor falls
--     back in soon after Leave.
--   Den and DenGem, the T-Rex's own in the dig's floor (floor alone, its story scenes'): plain rock, or his green crystal in it,
--     and by what must be left clear of its debris: DenShaft the way a lens goes in, DenWay the way he dragged himself in,
--     DenOut and DenGemOut the ground his feet come down on. A map with a sky has these too. They stay
--     until their scene, or what it left, is put away.
-- boreFx opens the last two with what they throw (Tear, Erupt, Swallow).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local bore = require(script.Parent.bore)
local brokenRim = require(script.Parent.brokenRim)
local rockCut = require(script.Parent.rockCut)
local holeWalls = require(script.Parent.holeWalls)
local floorGaps = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorGaps)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local viewEdges = require(script.Parent.Parent.Parent.GlobalClient.Utils.viewEdges)
local megaDrillTune = require(ReplicatedStorage.Shared.Utils.megaDrillTune)

local boreHoles = {}

local FLAT = Vector3.new(1, 0, 1)
local OVER = CFrame.Angles(math.pi, 0, 0)

local Tune = table.freeze({
	-- A place is a hole's within this of its middle.
	NEAR = 3,
	-- The colour its maps are painted in: a hole's own is this under its SurfaceAppearance's Color.
	PAINTED = Color3.fromRGB(86, 126, 148),
	-- The broken floor comes up into a floor's mouth from PLUG_DEEP down over FILL seconds.
	FILL = 0.7,
	FILL_POP = 0.16,
	PLUG_DEEP = 6,
	-- Its cut rock is hot for HOLD seconds after a drill was last at it and cold its kind's Cool later, in HEAT_STEPS steps.
	HOLD = 0.7,
	HEAT_STEPS = 14,
	GLOW = 14,
	-- The light down a hot one, over its middle (VFX.md 86).
	LIGHT = 0.35,
	LIGHT_DEEP = 2.2,
	-- A breath of dust out of one every so many seconds, for this long after a drill was last at its rock: it ends with
	-- what makes it, never on through the cooling.
	WISP_EVERY = 0.4,
	WISP_FOR = 0.6,
	-- The walls round an open one (holeWalls) stand this far past its mouth.
	WALL_OUT = 0.4,
	-- A hole's debris reaches into another's this near, middle to middle.
	BESIDE = 26,
	-- A hole that is over is there this much longer, and then until nobody here sees it: all it threw lies within SPREAD
	-- times its mouth's reach.
	STAYS = 10,
	SPREAD = 3,
	-- The oldest made is shut again past this many.
	MOST_MADE = 36,
	-- One stood there open (Stand) was broken this long ago: all it threw lies still.
	LONG_AGO = 60,
	-- One made is got ready this many boxes of rock a frame (rockCut.Prepare), after a frame for each of its models.
	READY_BOXES = 3,
})

-- What rubbed or tore the rock, by how cold it is: a drill's white-hot to a last red, and the crystal's violet.
local AMBER = table.freeze({
	Color3.fromRGB(255, 146, 34),
	Color3.fromRGB(255, 108, 20),
	Color3.fromRGB(255, 78, 16),
	Color3.fromRGB(206, 42, 12),
	Color3.fromRGB(130, 20, 8),
})
local VIOLET = table.freeze({
	Color3.fromRGB(226, 150, 255),
	Color3.fromRGB(196, 92, 255),
	Color3.fromRGB(158, 52, 246),
	Color3.fromRGB(106, 28, 190),
	Color3.fromRGB(56, 14, 112),
})

-- Its mouth's reach and half of its square shaft (bore_hole.py, burst_hole.py; tools/maps/bores.luau's HALF), how far down its black floor
-- is, how long it stands open once what was in it is gone (quick where the horde is about to walk over it), and its heat.
export type TKind = {
	Mouth: number,
	Shaft: number,
	Deep: number,
	Open: number,
	Heat: { Color3 },
	Cool: number,
	Light: number,
	-- How dark a roof's inside is drawn, and its plates' torn sides.
	RoofDark: number,
	RoofTorn: number,
	-- Whose model it opens with, if not its own.
	Model: string?,
	-- Whether nobody is let onto it from the moment it opens: what stands in it is no machine with a skid.
	IsKept: boolean?,
	-- Whether it throws nothing of its own as it stands and as its floor falls back: its scene throws all that is seen, and
	-- has it put away.
	IsBare: boolean?,
	-- Whether it goes on under its black floor (a scene's own shaft, which its lens goes down): that floor is not in it.
	IsThrough: boolean?,
}
local function drilled(mouth: number, shaft: number, deep: number, open: number, light: number): TKind
	return {
		Mouth = mouth,
		Shaft = shaft,
		Deep = deep,
		Open = open,
		Heat = AMBER,
		Cool = 13,
		Light = light,
		RoofDark = 0.55,
		RoofTorn = 0.55,
	}
end
local GEM = drilled(5.15, 8, 9.6, 6.5, 14)
GEM.Model = "Pod"
local KINDS: { [string]: TKind } = {
	Pod = drilled(5.15, 8, 9.6, 6.5, 14),
	Upgrade = drilled(6.35, 8, 9.6, 0.35, 14),
	Robot = drilled(3.82, 4, 9.6, 6.5, 14),
	Gem = GEM,
	Mega = drilled(12.8, 15, 18, megaDrillTune.BORE_OPEN_SECONDS - Tune.FILL, 34),
	Socket = {
		Mouth = 3.9,
		Shaft = 6,
		Deep = 5,
		Open = 0,
		Heat = VIOLET,
		Cool = 9,
		Light = 14,
		RoofDark = 0.8,
		RoofTorn = 1,
	},
	Root = {
		Mouth = 6.4,
		Shaft = 9,
		Deep = 9.6,
		Open = 1.8,
		Heat = VIOLET,
		Cool = 11,
		Light = 22,
		RoofDark = 1,
		RoofTorn = 1,
		IsKept = true,
	},
}

local function den(open: number, heat: { Color3 }, cool: number, light: number, model: string): TKind
	return {
		Mouth = 8.4,
		Shaft = 11,
		Deep = 10.8,
		Open = open,
		Heat = heat,
		Cool = cool,
		Light = light,
		RoofDark = 1,
		RoofTorn = 1,
		Model = model,
		IsKept = true,
		IsBare = true,
	}
end
-- Torn by nothing hot.
local COLD = table.freeze({ Color3.new(), Color3.new(), Color3.new(), Color3.new(), Color3.new() })
-- His crystal's green, from alight to nearly out.
local GREEN = table.freeze({
	Color3.fromRGB(22, 120, 58),
	Color3.fromRGB(16, 92, 44),
	Color3.fromRGB(12, 72, 34),
	Color3.fromRGB(8, 46, 22),
	Color3.fromRGB(3, 22, 10),
})
KINDS.Den = den(1, COLD, 0.1, 1, "Den")
KINDS.DenWay = KINDS.Den
KINDS.DenOut = KINDS.Den
KINDS.DenGem = den(1.8, GREEN, 30, 26, "DenGem")
KINDS.DenGemOut = KINDS.DenGem
KINDS.DenShaft = table.clone(KINDS.Den)
KINDS.DenShaft.IsThrough = true

-- The ground a machine standing in a hole keeps, which no debris comes up on: the pod's four legs and the way out of its door,
-- the upgrade pod's four ways up to it. And what is still kept as it goes: whoever the pod let out stands before its door.
local WAYS = table.freeze({ Vector2.new(0, 1), Vector2.new(1, 0), Vector2.new(0, -1), Vector2.new(-1, 0) })
local STANDING: { [string]: { brokenRim.TClear } } = {
	Pod = {},
	Upgrade = {},
	-- The crowd bites the two drills from all round their skids: none of the floor is up until they go.
	Gem = { { From = Vector2.zero, To = Vector2.zero, Reach = 18 } },
	Mega = { { From = Vector2.zero, To = Vector2.zero, Reach = 30 } },
}
for _, way in WAYS do
	local corner = (way + Vector2.new(way.Y, -way.X)) * 5
	table.insert(STANDING.Pod, { From = corner, To = corner, Reach = 1.3 })
	table.insert(STANDING.Upgrade, { From = way * 5, To = way * 12, Reach = 3 })
end
local LEAVING: { [string]: { brokenRim.TClear } } = {
	Pod = { { From = Vector2.new(0, 5), To = Vector2.new(0, 12), Reach = 3 } },
	DenWay = { { From = Vector2.new(0, 6), To = Vector2.new(0, 20), Reach = 3.4 } },
	DenOut = { { From = Vector2.new(0, 7), To = Vector2.new(0, 24), Reach = 7.5 } },
}
LEAVING.DenGemOut = LEAVING.DenOut
LEAVING.DenShaft = { { From = Vector2.new(0, 6), To = Vector2.new(0, 24), Reach = 5 } }
table.insert(STANDING.Pod, LEAVING.Pod[1])

type TPiece = { Part: BasePart, Offset: CFrame }

-- One mouth: the floor's or the roof's.
type TMouth = {
	-- The rock over it: every Lid of its square. The pods' places overlap, so another hole may have some of them. One made
	-- has none, and a Cut instead.
	Lids: { BasePart },
	Cut: rockCut.TCut?,
	Frame: CFrame,
	Model: Model?,
	Pit: BasePart?,
	Plug: { TPiece },
	-- The floor heaved up round it.
	Rim: brokenRim.TRim?,
	Surfaces: { SurfaceAppearance },
	Light: PointLight?,
	IsOpen: boolean,
	HotAt: number,
	Heat: number,
	WispAt: number,
}

type THole = {
	Kind: string,
	At: Vector3,
	Floor: TMouth?,
	Roof: TMouth?,
	-- The ground of the machine standing in it, or that last went down it.
	Ground: brokenRim.TGround?,
	-- When its machine was gone down it, and when the floor began to fall back; nil until then.
	LeftAt: number?,
	FilledAt: number?,
	-- Whether the plug has come to rest, and where it was last written.
	PlugUnder: number,
	-- Whether its machine is on its way down it, or gone: nobody is let onto it from then until its floor is back.
	IsLeaving: boolean,
	Walls: holeWalls.TWalls,
	-- Not one of the map's own places (Make), and whether it is ready to open at once.
	IsMade: boolean,
	IsReady: boolean,
}

local arenaOf: Instance? = nil
local holes: { THole } = {}
local clock = 0

local folder: Folder? = nil

-- Outside Workspace.Arena: nothing aims at or lands on them (their Lids are what is hit).
local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "BoreHoles"
	made.Parent = Workspace
	folder = made
	return made
end

local function newMouth(lids: { BasePart }, frame: CFrame, cut: rockCut.TCut?): TMouth?
	if #lids == 0 and not cut then return nil end
	return {
		Lids = lids,
		Cut = cut,
		Frame = frame,
		Model = nil,
		Pit = nil,
		Plug = {},
		Rim = nil,
		Surfaces = {},
		Light = nil,
		IsOpen = false,
		HotAt = -math.huge,
		Heat = -1,
		WispAt = 0,
	}
end

local function newWalls(kind: string, at: Vector3): holeWalls.TWalls
	return holeWalls.New(CFrame.new(at), KINDS[kind].Mouth + Tune.WALL_OUT)
end

-- The Lids in `rock` over the square of `half` about `at`.
local function lidsOver(rock: Instance, at: Vector3, half: number): { BasePart }
	local lids = {}
	for _, lid in rock:GetChildren() do
		if lid.Name ~= "Lid" or not lid:IsA("BasePart") then continue end
		local away = lid.Position - at
		if math.abs(away.X) < half and math.abs(away.Z) < half then table.insert(lids, lid) end
	end
	return lids
end

-- The map's holes, read once an arena.
local function holesOf(): { THole }
	local arena = Workspace:FindFirstChild("Arena")
	if arena == arenaOf then return holes end
	arenaOf = arena
	holes = {}
	local places = if arena then arena:FindFirstChild("Places") else nil
	local floors = if arena then arena:FindFirstChild("Bores") else nil
	local ceiling = if arena then arena:FindFirstChild("Ceiling") else nil
	local roofs = if ceiling then ceiling:FindFirstChild("Bores") else nil
	if not places or not floors or not roofs then return holes end
	for _, place in places:GetChildren() do
		if not place:IsA("Model") then continue end
		local at = place:GetPivot().Position
		local kind = string.match(place.Name, "^%a+") or ""
		if not KINDS[kind] then continue end
		-- Two sizes of squad share some of their pods' places: one hole.
		local isKnown = false
		for _, hole in holes do
			if (hole.At - at).Magnitude < 1 then isKnown = true end
		end
		if isKnown then continue end
		local half = KINDS[kind].Shaft
		local over = lidsOver(roofs, at, half)
		local lid = over[1]
		local under = if lid then Vector3.new(at.X, lid.Position.Y - lid.Size.Y / 2, at.Z) else at
		table.insert(holes, {
			Kind = kind,
			At = at,
			Floor = newMouth(lidsOver(floors, at, half), CFrame.new(at)),
			Roof = newMouth(over, CFrame.new(under) * OVER),
			Ground = nil,
			LeftAt = nil,
			FilledAt = nil,
			PlugUnder = -1,
			IsLeaving = false,
			Walls = newWalls(kind, at),
			IsMade = false,
			IsReady = true,
		})
	end
	return holes
end

-- The hole at `at` with a mouth in the roof, or in the floor, and that mouth; of `kind` alone where one is named.
local function holeAt(at: Vector3, isRoof: boolean, kind: string?): (THole?, TMouth?)
	local all = holesOf()
	-- The newest first: an old one is there until the new one opens.
	for index = #all, 1, -1 do
		local hole = all[index]
		if ((hole.At - at) * FLAT).Magnitude >= Tune.NEAR or (kind and hole.Kind ~= kind) then continue end
		local mouth = if isRoof then hole.Roof else hole.Floor
		if mouth then return hole, mouth end
	end
	return nil, nil
end

-- Whether there is a hole to break open in the floor at `at`, one of the map's places or one made: what drills there goes on
-- down it.
function boreHoles.IsAt(at: Vector3): boolean
	return holeAt(at, false) ~= nil
end

-- How far down the hole at `at` its black floor is; 0 with none.
function boreHoles.DeepAt(at: Vector3): number
	local hole = holeAt(at, false)
	return if hole then KINDS[hole.Kind].Deep else 0
end

local function popOut(t: number): number
	if t <= 0 then return 0 end
	if t >= 1 then return 1 end
	local u = t - 1
	local over = 1.70158 * Tune.FILL_POP / 0.1
	return 1 + (over + 1) * u * u * u + over * u * u
end

local function show(pieces: { TPiece }, parent: Instance?)
	for _, piece in pieces do
		piece.Part.Parent = parent
	end
end

local function place(pieces: { TPiece }, frame: CFrame)
	for _, piece in pieces do
		piece.Part.CFrame = frame * piece.Offset
	end
end

-- The mouth's model, made the first time it opens and kept. Nil without it in the place.
local function modelOf(hole: THole, mouth: TMouth): Model?
	local found = mouth.Model
	if found then return found end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local name = `BoreHole{KINDS[hole.Kind].Model or hole.Kind}`
	local template = if events then events:FindFirstChild(name) else nil
	if not template or not template:IsA("Model") then
		warn(`[boreHoles] no ReplicatedStorage.Models.Events.{name}`)
		return nil
	end
	local model = template:Clone()
	local cut = mouth.Cut
	local lid = if cut then cut.Like else mouth.Lids[1]
	local rock = lid.Color
	-- The map's light falls through its roof and caught the inside of a hole up there: darker, it reads as deep. Darker evenly:
	-- its Color is over the glow too, and a blue one turned the heat olive.
	local painted, kind, isRoof = Tune.PAINTED, KINDS[hole.Kind], mouth == hole.Roof
	local function tinted(dark: number): Color3
		return Color3.new(
			math.min(rock.R / painted.R, 1) * dark,
			math.min(rock.G / painted.G, 1) * dark,
			math.min(rock.B / painted.B, 1) * dark
		)
	end
	local tint = tinted(if isRoof then kind.RoofDark else 1)
	local torn = tinted(if isRoof then kind.RoofTorn else 1)
	-- Its parts stand about the world's origin, the mouth's middle (its pivot is its Pit's own).
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then continue end
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then
			surface.Color = if string.match(part.Name, "^Torn") then torn else tint
			if part.Name ~= "PlugSides" then table.insert(mouth.Surfaces, surface) end
		elseif part.Name ~= "Deep" then
			-- What was the rock's surface is in the rock's own material: its studs go on from those round it.
			part.Material, part.MaterialVariant, part.Color = lid.Material, lid.MaterialVariant, rock
		end
		local rest = part.CFrame
		if string.match(part.Name, "^Plug") then
			table.insert(mouth.Plug, { Part = part, Offset = rest })
		elseif not part:FindFirstChild("Joint") then
			-- Its Pit, and the Deep under it.
			if part.Name == "Pit" then mouth.Pit = part end
			if part.Name == "Deep" and kind.IsThrough then part.Transparency = 1 end
			part.CFrame = mouth.Frame * rest
		end
	end
	mouth.Rim = brokenRim.New(model, mouth.Frame, mouth == hole.Roof)
	show(mouth.Plug, nil)
	local pit = mouth.Pit
	if pit and mouth == hole.Floor then
		local holder = Instance.new("Attachment")
		holder.Name = "Heat"
		holder.CFrame = pit.CFrame:ToObjectSpace(mouth.Frame * CFrame.new(0, -Tune.LIGHT_DEEP, 0))
		holder.Parent = pit
		local light = Instance.new("PointLight")
		light.Color = KINDS[hole.Kind].Heat[3]
		light.Range = KINDS[hole.Kind].Light
		light.Brightness = 0
		light.Enabled = false
		light.Shadows = false
		light.Parent = holder
		mouth.Light = light
	end
	mouth.Model = model
	return model
end

local function shut(mouth: TMouth?)
	if not mouth then return end
	floorGaps.Close(mouth)
	if mouth.Model then mouth.Model:Destroy() end
	-- Kept out of the model while it was not in the mouth.
	local function drop(pieces: { TPiece })
		for _, piece in pieces do
			piece.Part:Destroy()
		end
	end
	drop(mouth.Plug)
	if mouth.Rim then brokenRim.Destroy(mouth.Rim) end
	for _, lid in mouth.Lids do
		lid.LocalTransparencyModifier = 0
	end
	if mouth.Cut then rockCut.Shut(mouth.Cut) end
end

-- The floor's side of `hole` as before anything came through it.
local function resetFloor(hole: THole)
	hole.LeftAt, hole.FilledAt, hole.PlugUnder = nil, nil, -1
	hole.IsLeaving = false
	holeWalls.Drop(hole.Walls)
end

-- `hole` is breaking open: whatever other hole reaches into its square is rock again, in the frame this one bursts. A place's
-- can open again; one made is done with.
local function shutOverlapping(hole: THole, mouth: TMouth)
	local isRoof = mouth == hole.Roof
	for _, other in holes do
		if other == hole then continue end
		local reach = KINDS[hole.Kind].Shaft + KINDS[other.Kind].Shaft - 0.1
		if math.abs(other.At.X - hole.At.X) >= reach or math.abs(other.At.Z - hole.At.Z) >= reach then continue end
		local old = if isRoof then other.Roof else other.Floor
		if not old or not old.IsOpen then continue end
		shut(old)
		local new = if other.IsMade then nil else newMouth(old.Lids, old.Frame)
		if isRoof then
			other.Roof = new
		else
			other.Floor = new
			resetFloor(other)
		end
	end
end

-- The mouth open: its Lids gone for this client and its hole in the shaft, hot.
local function open(hole: THole, mouth: TMouth): boolean
	local model = modelOf(hole, mouth)
	if not model then return false end
	mouth.HotAt = clock
	if mouth.IsOpen then return true end
	mouth.IsOpen = true
	shutOverlapping(hole, mouth)
	for _, lid in mouth.Lids do
		lid.LocalTransparencyModifier = 1
	end
	if mouth.Cut then rockCut.Open(mouth.Cut) end
	model.Parent = folderOf()
	return true
end

-- The ground of `hole`'s machine and of those standing beside it.
local function groundsNear(hole: THole): { brokenRim.TGround }
	local grounds = {}
	for _, other in holes do
		local ground = other.Ground
		if ground and (other.At - hole.At).Magnitude < Tune.BESIDE then table.insert(grounds, ground) end
	end
	return grounds
end

-- What the holes beside it threw up onto its machine's ground goes back into the floor as it comes down there.
local function giveNear(hole: THole)
	local ground = hole.Ground
	if not ground then return end
	for _, other in holes do
		local floor = other.Floor
		if other == hole or not floor or not floor.IsOpen or not floor.Rim then continue end
		if (other.At - hole.At).Magnitude < Tune.BESIDE then brokenRim.Give(floor.Rim, clock, ground) end
	end
end

-- The hole made at `index` gone, its rock whole again.
local function unmake(index: number)
	local hole = table.remove(holes, index)
	if not hole then return end
	holeWalls.Drop(hole.Walls)
	shut(hole.Floor)
	shut(hole.Roof)
end

-- An open mouth of one of the map's places shut, its model kept out of the world for the next to come there.
local function park(mouth: TMouth)
	floorGaps.Close(mouth)
	if mouth.Rim then brokenRim.Reset(mouth.Rim) end
	show(mouth.Plug, nil)
	if mouth.Model then mouth.Model.Parent = nil end
	for _, lid in mouth.Lids do
		lid.LocalTransparencyModifier = 0
	end
	mouth.IsOpen = false
	mouth.HotAt, mouth.Heat = -math.huge, -1
end

-- Whether an open mouth has been over for STAYS seconds, and nothing of it is on this screen.
local function isDone(hole: THole, mouth: TMouth): boolean
	local kind = KINDS[hole.Kind]
	local overAt
	if mouth == hole.Roof then
		overAt = mouth.HotAt + Tune.HOLD + kind.Cool
	else
		local filledAt = hole.FilledAt
		if not filledAt then return false end
		overAt = filledAt + Tune.FILL
	end
	if clock < overAt + Tune.STAYS then return false end
	return viewEdges.IsOff(mouth.Frame.Position, kind.Mouth * Tune.SPREAD)
end

-- One mouth that is done put away, the rock whole again there: laying it again is one's share of a frame.
local function clearOne()
	for index, hole in holes do
		if KINDS[hole.Kind].IsBare then continue end
		local floor, roof = hole.Floor, hole.Roof
		local mouth = if floor
				and floor.IsOpen
				and isDone(hole, floor)
			then floor
			elseif roof and roof.IsOpen and isDone(hole, roof) then roof
			else nil
		if not mouth then continue end
		if mouth == floor then resetFloor(hole) end
		if not hole.IsMade then
			park(mouth)
			return
		end
		shut(mouth)
		if mouth == floor then
			hole.Floor = nil
		else
			hole.Roof = nil
		end
		if not hole.Floor and not hole.Roof then table.remove(holes, index) end
		return
	end
end

-- Whether a square of `half` about `at`, in the roof, the floor or both, reaches into `hole`'s.
local function isOverlapping(hole: THole, at: Vector3, half: number, isRoof: boolean, isFloor: boolean): boolean
	if not (isRoof and hole.Roof or isFloor and hole.Floor) then return false end
	local reach = half + KINDS[hole.Kind].Shaft - 0.1
	return math.abs(hole.At.X - at.X) < reach and math.abs(hole.At.Z - at.Z) < reach
end

-- A hole of `kind` (a Models.Events.BoreHole<kind>) over the floor point `at`, in its roof, its floor or both, for BreakRoof and BreakFloor
-- to open as at a place the map keeps: nothing shows until then, when an old one made there no bigger than it goes. False for a roof's
-- on a map with none, or where a bigger hole or an open one of the map's own places is in the way: what comes there breaks
-- through plain rock.
function boreHoles.Make(kind: string, at: Vector3, isRoof: boolean, isFloor: boolean): boolean
	local arena = Workspace:FindFirstChild("Arena")
	local ceiling = if arena then arena:FindFirstChild("Ceiling") else nil
	local own = KINDS[kind]
	-- A machine's comes with a rock roof alone (out of a sky it breaks no hole); his own dens are the open dig's.
	local isDen = own ~= nil and (own.Model == "Den" or own.Model == "DenGem")
	if not arena or not own or not (ceiling or isDen and not isRoof) then return false end
	local half = own.Shaft
	-- A ground's cells and studs end on whole studs, and a ground of its own runs on from them only about its middle: a floor's
	-- is on the stud nearest `at` that puts its edges on the cells' own (odd ones).
	if isFloor then
		local function snapped(from: number): number
			return math.round((from - half - 1) / 2) * 2 + half + 1
		end
		at = Vector3.new(snapped(at.X), at.Y, snapped(at.Z))
	end
	local all = holesOf()
	for _, hole in all do
		if not isOverlapping(hole, at, half, isRoof, isFloor) then continue end
		-- One of the map's places opens again whatever was made over it, and is made over in its turn: the bigger alone is kept.
		if KINDS[hole.Kind].Shaft <= half then continue end
		local isOpen = isRoof and hole.Roof and hole.Roof.IsOpen or isFloor and hole.Floor and hole.Floor.IsOpen
		if hole.IsMade or isOpen then return false end
	end
	local made = 0
	for index = #all, 1, -1 do
		local hole = all[index]
		if not hole.IsMade then continue end
		made += 1
		local isSeen = hole.Roof and hole.Roof.IsOpen or hole.Floor and hole.Floor.IsOpen
		local isStale = not isSeen and isOverlapping(hole, at, half, isRoof, isFloor)
		if isStale or made >= Tune.MOST_MADE then unmake(index) end
	end

	local roof: TMouth?, floor: TMouth? = nil, nil
	if isRoof and ceiling then
		local height = bore.RoofOver(at)
		local cut = if height
			then rockCut.Plan({ ceiling }, at + Vector3.yAxis * height, half, own.Deep + 1, true)
			else nil
		if cut then roof = newMouth({}, CFrame.new(at.X, cut.Face, at.Z) * OVER, cut) end
	end
	if isFloor then
		local cut = rockCut.Plan(rockCut.GroundsOf(arena), at, half, own.Deep + 1, false)
		if cut then floor = newMouth({}, CFrame.new(at.X, cut.Face, at.Z), cut) end
	end
	if not roof and not floor then return false end
	table.insert(all, {
		Kind = kind,
		At = at,
		Floor = floor,
		Roof = roof,
		Ground = nil,
		LeftAt = nil,
		FilledAt = nil,
		PlugUnder = -1,
		IsLeaving = false,
		Walls = newWalls(kind, at),
		IsMade = true,
		IsReady = false,
	})
	return true
end

-- A mouth not open yet got ready a little a frame, the last of it well before it is needed: its model, then its rock. Whether
-- there is nothing left to do for it.
local function isMouthReady(hole: THole, mouth: TMouth?): boolean
	if not mouth or mouth.IsOpen then return true end
	-- Without its model in the place there is none to wait for.
	if not mouth.Model then return modelOf(hole, mouth) == nil end
	return not mouth.Cut or rockCut.Prepare(mouth.Cut, Tune.READY_BOXES)
end

-- A drill through the roof over `at` (or what tears out of it, naming its `kind`). False where there is no hole.
function boreHoles.BreakRoof(at: Vector3, kind: string?): boolean
	local hole, mouth = holeAt(at, true, kind)
	if not hole or not mouth or not open(hole, mouth) then return false end
	if mouth.Rim then brokenRim.Burst(mouth.Rim, clock) end
	return true
end

-- A drill into the floor at `at`, of what faces `look`: what lies on its ground stays down while it stands there, and less, or nothing,
-- once it goes down it (`isLeaving`). `kind` as BreakRoof's. False where there is no hole.
function boreHoles.BreakFloor(at: Vector3, look: Vector3?, isLeaving: boolean, kind: string?): boolean
	local hole, mouth = holeAt(at, false, kind)
	if not hole or not mouth or not open(hole, mouth) then return false end
	floorGaps.Open(mouth, hole.At, KINDS[hole.Kind].Mouth)
	hole.LeftAt = nil
	hole.IsLeaving = isLeaving or KINDS[hole.Kind].IsKept == true
	if hole.FilledAt then
		-- Broken through again: the floor that fell in is gone down it.
		hole.FilledAt = nil
		hole.PlugUnder = -1
		show(mouth.Plug, nil)
		if mouth.Rim then brokenRim.Reset(mouth.Rim) end
	end
	local rim = mouth.Rim
	if not rim then return true end
	local clear = (if isLeaving then LEAVING else STANDING)[hole.Kind]
	local front = if look and (look * FLAT).Magnitude > 0.01 then look * FLAT else -Vector3.zAxis
	hole.Ground = if clear then { Frame = CFrame.lookAt(hole.At, hole.At + front), Clear = clear } else nil
	brokenRim.Burst(rim, clock, look, groundsNear(hole))
	giveNear(hole)
	return true
end

-- A hole of `kind` (Make) in the floor at `at`, broken long ago by what faced `look`: open, or with `isFilled` the floor fallen back
-- into it. False where there can be none.
function boreHoles.Stand(kind: string, at: Vector3, look: Vector3, isFilled: boolean): boolean
	if not boreHoles.Make(kind, at, false, true) then return false end
	local now = clock
	clock = now - Tune.LONG_AGO
	local isBroken = boreHoles.BreakFloor(at, look, true, kind)
	clock = now
	local hole, mouth = holeAt(at, false, kind)
	if not isBroken or not hole or not mouth then return false end
	if not isFilled then return true end
	floorGaps.Close(mouth)
	hole.FilledAt = now - Tune.LONG_AGO / 2
	if mouth.Rim then brokenRim.Settle(mouth.Rim, now - Tune.LONG_AGO / 2) end
	return true
end

-- A drill still at the rock at `at` (the floor's, or with `isRoof` the roof's): it stays hot.
function boreHoles.Rub(at: Vector3, isRoof: boolean)
	local _, mouth = holeAt(at, isRoof)
	if mouth and mouth.IsOpen then mouth.HotAt = clock end
end

-- Its machine is gone down the hole at `at`: it stands open a while, then the floor falls back in.
function boreHoles.Leave(at: Vector3)
	local hole = holeAt(at, false)
	if not hole or hole.FilledAt then return end
	hole.LeftAt = clock
	hole.Ground = nil
end

-- The hole made at `at` gone at once, the floor whole again: its scene is over, and nothing of it is the match's.
function boreHoles.Drop(at: Vector3)
	for index = #holes, 1, -1 do
		local hole = holes[index]
		if hole.IsMade and ((hole.At - at) * FLAT).Magnitude < Tune.NEAR then unmake(index) end
	end
end

-- What it threw up; dust where a plate slams back down.
local function stepRim(mouth: TMouth, shed: (at: Vector3, way: Vector3) -> ())
	local rim = mouth.Rim
	if not rim then return end
	local landed = brokenRim.Step(rim, clock)
	if landed then shed(landed, mouth.Frame.UpVector) end
end

local function stepHeat(mouth: TMouth, kind: TKind, shed: (at: Vector3, way: Vector3) -> ())
	local cold = math.clamp((clock - mouth.HotAt - Tune.HOLD) / kind.Cool, 0, 1)
	local heat = math.round((1 - cold) ^ 1.6 * Tune.HEAT_STEPS) / Tune.HEAT_STEPS
	if clock - mouth.HotAt < Tune.WISP_FOR and clock >= mouth.WispAt then
		mouth.WispAt = clock + Tune.WISP_EVERY / math.max(fxBudget.Scale(), 0.4)
		local up = mouth.Frame.UpVector
		shed(mouth.Frame.Position - up * 1.5, up)
	end
	if heat == mouth.Heat then return end
	mouth.Heat = heat
	local tints = kind.Heat
	local cooled = (1 - heat) * (#tints - 1) + 1
	local low = math.min(math.floor(cooled), #tints - 1)
	local tint = tints[low]:Lerp(tints[low + 1], cooled - low)
	for _, surface in mouth.Surfaces do
		surface.EmissiveTint = tint
		surface.EmissiveStrength = Tune.GLOW * heat
	end
	local light = mouth.Light
	if not light then return end
	light.Brightness = Tune.LIGHT * heat
	light.Enabled = heat > 0
end

-- The floor fallen back in: up into the mouth, landing a little proud of it and sinking to rest.
local function stepPlug(hole: THole, mouth: TMouth, filledAt: number)
	local t = math.clamp((clock - filledAt) / Tune.FILL, 0, 1)
	local under = math.round(Tune.PLUG_DEEP * (1 - popOut(t)) * 50) / 50
	if under == hole.PlugUnder then return end
	if hole.PlugUnder < 0 then show(mouth.Plug, mouth.Model) end
	hole.PlugUnder = under
	place(mouth.Plug, mouth.Frame * CFrame.new(0, -under, 0))
end

local function shedNothing() end

-- Once a frame on boreFx's clock. `shed` lets dust out of a hot mouth; `fill` answers the floor falling back in at a place.
function boreHoles.Step(
	now: number,
	shed: (at: Vector3, way: Vector3) -> (),
	fill: (at: Vector3, reach: number, isCrystal: boolean) -> ()
)
	local dt = now - clock
	clock = now
	-- One hole's share of it a frame, however many wait.
	for _, hole in holes do
		if hole.IsReady then continue end
		hole.IsReady = isMouthReady(hole, hole.Roof) and isMouthReady(hole, hole.Floor)
		break
	end
	for _, hole in holes do
		local floor, roof, kind = hole.Floor, hole.Roof, KINDS[hole.Kind]
		local shedding = if kind.IsBare then shedNothing else shed
		if roof and roof.IsOpen then
			stepRim(roof, shed)
			stepHeat(roof, kind, shed)
		end
		if not floor or not floor.IsOpen then continue end
		local leftAt = hole.LeftAt
		if leftAt and clock >= leftAt + kind.Open then
			hole.LeftAt = nil
			hole.FilledAt = clock
			floorGaps.Close(floor)
			if floor.Rim then brokenRim.Settle(floor.Rim, clock) end
			if not kind.IsBare then fill(hole.At, kind.Mouth, kind.Heat == VIOLET) end
		end
		local filledAt = hole.FilledAt
		local isBack = filledAt ~= nil and clock >= filledAt + Tune.FILL
		holeWalls.Step(hole.Walls, hole.IsLeaving and not isBack, dt)
		stepRim(floor, shedding)
		stepHeat(floor, kind, shedding)
		if filledAt then stepPlug(hole, floor, filledAt) end
	end
	clearOne()
end

-- Whether any is open: it still cools, fills or waits to be put away once what made it is gone.
function boreHoles.IsAnyOpen(): boolean
	for _, hole in holes do
		if hole.Floor and hole.Floor.IsOpen or hole.Roof and hole.Roof.IsOpen then return true end
	end
	return false
end

-- Every hole shut again, as before anything drilled (a match starting over).
function boreHoles.ClearAll()
	for _, hole in holes do
		holeWalls.Drop(hole.Walls)
		shut(hole.Floor)
		shut(hole.Roof)
	end
	holes = {}
	arenaOf = nil
end

return boreHoles
