-- The great lava of a giant's fight (coreTide's phases, PlanDeep.md 8). Told: the floor stays what it is, for it burns nobody yet: light comes up in the joints between its bricks and
-- they tremble, while the platforms (Platforms) come up. Rise: a wave
-- runs out from his pool; the floor jumps apart ahead of it, is thrown over and goes under. Up: few great slabs lie in place of the hundreds of pieces that ran,
-- the skin under them creeping one way and old crust drifting over it another. Fall: it draws back from him outward, and the floor comes up through it again, lava running off it.
--   Where it lies is Lakes (lava/tide/lakes.py): `Slabs` as it lies, `Cells` the pieces it breaks in, the nearest first, `Flights` the flights of steps it runs down. What the stage has under it is taken out of the world
--   while it lies, and pays for it. All of it stands by the phase and its seconds alone, so who comes in late has it as it is.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Air = require(script.Parent.Air)
local Flow = require(script.Parent.Flow)
local Heard = require(script.Parent.Heard)
local Light = require(script.Parent.Parent.Light)
local Platforms = require(script.Parent.Platforms)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Tide = {}

local UP = Vector3.yAxis
local EPhases = coreTide.EPhases
-- A frame's share of building it (Ready).
local SHARE = 0.002
-- Parts put in or taken out a frame where nobody can see it happen.
local MOVED = 90
-- A piece of it: how deep, and how far over the floor while it is only told of.
local DEEP, TOLD = 2.6, 0.05
-- Told: the joints light within this of the pool alone (past it the platforms' own light says all), out from it at so many studs a second, each over so long, on so many
-- steps; thinner and thinner over the last of it, so it ends nowhere. All of it at TOLD_MOST, and the rest of the way in the seconds before the front.
local TOLD_REACH, TOLD_PACE, TOLD_SECONDS, TOLD_STEPS, TOLD_FADES = 90, 26, 1.6, 10, 50
local TOLD_MOST, TOLD_LONG = 0.5, 6
-- Their picture's studs, and how bright it is drawn: a picture is lit by the map's light, which is little.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local JOINTS, JOINTS_LIT = 64, Color3.new(2.1, 1.6, 1.3)
local WHITE = Color3.new(1, 1, 1)
local DIMMED = 0.86
-- And bricks of it stand loose, light under them, and tremble: so many near the eye, up by so much, more and more over so long.
local LOOSE, LOOSE_NEAR, LOOSE_HIGH, LOOSE_SECONDS = 26, 62, 0.5, 5
-- As the joints' picture is: amber, never the lava's red.
local LOOSE_LOW, LOOSE_LIT = Color3.fromRGB(150, 52, 12), Color3.fromRGB(255, 138, 46)
local LOOSE_SIZES =
	{ Vector3.new(4, 1, 4), Vector3.new(8, 1, 4), Vector3.new(4, 1, 8), Vector3.new(4, 1, 2), Vector3.new(6, 1, 4) }
-- What runs down a flight of steps: its picture's studs, so many studs of it a second, how thick, and how it cools.
local RUN, RUN_PACE, RUN_THICK, RUN_COOL, RUN_SEEN = 32, 3, 0.5, 0.35, 230
local DARK = Color3.fromRGB(14, 9, 11)
local GOES_GOLD = Color3.fromRGB(255, 150, 46)
-- The wave: how high it stands over the lava near him and far off, how long it takes to come up, and to lie down.
local CREST, CREST_FAR, COMES, LIES = 1.5, 2.6, 0.2, 1.05
local HEATS = 6
local HEAVES_CLEAR, HEAVES_LEAST = 7, 0.18
-- Its front is not a drawn circle: each piece is so many studs sooner or later.
local RAGGED = 8
-- Falling: how long a piece takes to go, on so many steps of heat.
local GOES = 1.15
-- And heaps up so high for so long before it does.
local SWELL, SWELLS = 1.6, 0.5
-- The map lights up as it lets go: so much brighter, gone over so long.
local FLASH, FLASH_SECONDS = 0.3, 0.9
-- The floor as it breaks: so many pieces at once, how near the eye, how long before the wave, how long till it is under, how thick.
local WRECKS, WRECK_NEAR, WRECK_AHEAD, WRECK_SECONDS, WRECK_THICK = 130, 135, 0.32, 1.15, 1.3
local SURFACES = 1.5
-- No piece of it breaks this near a platform, by its middle; and the floor near him is scorched: so much darker there, out to so far.
local CLEAR_OF, SCORCHED, SCORCHED_TO = 2.5, 0.8, 75
-- The crust that drifts over the skin: this wide till it comes round again, so many studs a second, each way.
local RAFT, RAFT_X, RAFT_Z = 128, 0.55, 0.3
-- Only on what is so many square studs or more: a step of it has room for none.
local RAFTED = 500
local TERRACES_COOL = 0.9
local SIDED_TO = 180
local PIXELS = 8
-- What stands a little over it (crust, rubble, the great plates: this far at most) goes under by so much in so long: nothing that burns may look dry.
local LOW, SINKS_BY, SINKS_IN = 2.2, 2.6, 0.7
-- Crust that comes up, drifts, breaks in two and goes under: so many at once, over so long, how wide, how far off, and no nearer to what is stood on than this.
local FLOES, FLOE_SECONDS, FLOE_WIDE, FLOE_REACH, FLOE_CLEAR = 4, 7.5, NumberRange.new(3.5, 7), 62, 4.5

type TCell = {
	X: number,
	Z: number,
	Wide: number,
	Long: number,
	Top: number,
	Floor: number,
	Color: Color3,
	-- The lava's as it lies.
	Lain: Color3,
	Far: number,
	-- How much of its wave it takes: next to what is stood on, only so much that nothing washes over that.
	Heave: number,
	Part: Part,
	Skin: Texture,
	Step: number,
	Picture: string,
	IsIn: boolean,
	HasBroken: boolean,
	-- It wears the joints' picture; and it is on ground that lies tipped, which that cannot lie on.
	IsTold: boolean,
	IsTipped: boolean,
}
type TSlab = {
	X: number,
	Z: number,
	Wide: number,
	Long: number,
	Top: number,
	-- How deep it is as it lies, and as last written (climbTo).
	Deep: number,
	Tall: number,
	-- Its sides that are cooled or never seen, a bit each.
	Bare: number,
	Part: Part,
	Skin: Texture,
	Raft: Texture?,
}
type TWreck = {
	Part: Part,
	From: number,
	-- Level with the floor and square with it; where it goes from there.
	Rest: CFrame,
	Turn: Vector3,
	High: number,
	Deep: number,
	Color: Color3,
	IsUp: boolean,
	Clear: number,
	Step: number,
}
type TFloe = {
	Halves: { Part },
	-- From when it has drifted, and its beats' own start and length.
	Born: number,
	From: number,
	Seconds: number,
	At: Vector3,
	Turn: CFrame,
	Wide: number,
	Long: number,
	Cut: number,
	Lean: number,
	HasBroken: boolean,
}
-- From its low end up: `From` and `To` are the ends of what there is of it, in shares of its length.
type TFlight = {
	Low: Vector3,
	Way: CFrame,
	Long: number,
	Wide: number,
	Near: number,
	Far: number,
	Part: Part,
	Skin: Texture,
	From: number,
	To: number,
	OffV: number,
}
type TLoose = {
	Part: Part,
	Glow: Part,
	Rest: Vector3,
	Far: number,
	From: number,
	Phase: number,
	High: number,
	-- The step its glow was last lit to.
	Heat: number?,
}
type TUnder = { Part: BasePart, Far: number, Sinks: boolean, Rest: CFrame, IsOut: boolean }

local folder: Instance? = nil
local mapName, stage = "", 1
local origin = Vector3.zero
local rows: { any } = {}
local scorched = DARK
local cells: { TCell } = {}
local slabs: { TSlab } = {}
local wrecks: { TWreck } = {}
local freeWrecks: { Part } = {}
local unders: { TUnder } = {}
local floes: { TFloe } = {}
local flights: { TFlight } = {}
local loose: { TLoose } = {}
local freeGlows: { Part } = {}
local nextLooseAt = 0
local nextFloeAt = 0
local isBuilt = false
local trash: { Instance } = {}
-- Seconds of a frame that throwing it away takes at most.
local SWEEPS = 0.0015
local building: thread? = nil
local builtFrom = 0
-- Only what is left once it has fallen: who comes in after that needs no more of it.
local isShort = false
local field: coreField.TField? = nil
-- The stones between two giants have come to stand.
local haveStood = false
-- From when all of it rises over everything (Drown), so far in so long.
local climbs: number? = nil
local climbed = 0
-- How far it had risen as he fell: down again before it runs back.
local climbedAtFall = 0
-- Its slabs are made taller this many studs at a time, and their sides cooled so many slabs a frame while it is told; how many are.
local GROWS, COOLS, LEVEL = 0.34, 6, 0.3
local cooled = 0
local STONES_TAKE = 1.9

local phase, boss, seconds = 0, 0, 0
local clock = 0
-- When the front is so far from the pool's middle, by its phase and boss: samples of coreTide's curve.
local SAMPLES = 60
local arrivals: { number } = {}
local arrivalsOf = -1
local reachFrom, reachTo = 0, 1
-- What lies: the pieces, or the slabs in their place.
local hasSlabs = false
local shownCells = 0
-- The first of the cells the front has not finished with.
local first = 1
local dimmed = 1
local nextFlameAt = 0
local hasBlown = false
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

local function pixel(studs: number): number
	return math.floor(studs * PIXELS + 0.5) / PIXELS
end

-- As it heaps up to go. The Core's lava at its freshest is nearly white: with its crust still on, a piece of that was a pale pink square in the gold.
local function goesColor(): Color3
	return if stage >= 4 then GOES_GOLD else Tune.FRESH
end

local function lainColor(): Color3
	return Tune.WARM:Lerp(Tune.HOT, 0.12)
end

-- ============================== Building

local function rest()
	if building and coroutine.running() == building and os.clock() - builtFrom > SHARE then coroutine.yield() end
end

local function newLava(name: string, wide: number, long: number): (Part, Texture)
	local part = Pour.NewPart(name, Vector3.new(wide, DEEP, long))
	part.Material, part.Color = Enum.Material.Neon, lainColor()
	local skin = Instance.new("Texture")
	skin.Face, skin.Texture = Enum.NormalId.Top, Tune.IMAGES.Mid
	skin.StudsPerTileU, skin.StudsPerTileV = Pour.SKIN, Pour.SKIN
	skin.Parent = part
	return part, skin
end

-- By the ground's own cells of 2 studs, whose edges every slab's are on: asked for by the thousand (a warning), and it never changes.
local tops: { [number]: number } = {}
local function lavaAt(x: number, z: number): number
	local key = (x + 1) // 2 * 8192 + (z + 1) // 2
	local known = tops[key]
	if known then return known end
	local best = -math.huge
	for _, slab in slabs do
		if math.abs(x - slab.X) <= slab.Wide / 2 and math.abs(z - slab.Z) <= slab.Long / 2 then
			best = math.max(best, slab.Top)
		end
	end
	for _, flight in flights do
		local off = flight.Way:PointToObjectSpace(Vector3.new(x, flight.Low.Y, z))
		if math.abs(off.X) > flight.Wide / 2 then continue end
		local up = Vector3.new(x - flight.Low.X, 0, z - flight.Low.Z):Dot(flight.Way.LookVector * Vector3.new(1, 0, 1))
		local flat = 1 - flight.Way.LookVector.Y ^ 2
		if up < 0 or up > flight.Long * flat then continue end
		best = math.max(best, flight.Low.Y + up / flat * flight.Way.LookVector.Y)
	end
	tops[key] = best
	return best
end

-- Cooled rock on those of a terrace's sides that stand over lower ground (`bare`, a bit each): in its own light they were bars of red round the whole map.
local SIDES = { Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back }
local function coolSides(part: Part, x: number, z: number, bare: number)
	if bare == 0 or (x - origin.X) ^ 2 + (z - origin.Z) ^ 2 > SIDED_TO * SIDED_TO then return end
	for index, face in SIDES do
		if not bit32.btest(bare, 2 ^ (index - 1)) then continue end
		local side = Instance.new("Texture")
		side.Name, side.Face, side.Texture = "Side", face, Tune.IMAGES.Side[mapName] or ""
		side.StudsPerTileU, side.StudsPerTileV = 8, 8
		side.Parent = part
	end
end

local function sheetAt(x: number, z: number): number
	local top = lavaAt(x, z)
	return if top > -math.huge then top else origin.Y
end

-- The stage's own lava at a place, once it lies.
local function ownAt(x: number, z: number): number?
	return if field then coreField.LavaAt(field, x, z, math.huge) else nil
end

-- The floor's colour there: near him the scorched ground's, which the platforms broke from (the map's own shows nothing of the scorch over it).
local function groundOf(row: { number }, far: number): Color3
	local own, burnt = Color3.fromRGB(row[7], row[8], row[9]), scorched
	if row[7] + row[8] + row[9] == 0 then return burnt end
	return own:Lerp(burnt, SCORCHED * math.clamp((SCORCHED_TO - far) / 20, 0, 1))
end

local function build()
	local home = folder :: Instance
	local lakes = script.Parent.Parent.Lakes:FindFirstChild(`{mapName}_{math.min(stage, 4)}`)
	local lake = if lakes then (require :: any)(lakes) else { Slabs = {}, Cells = {} }
	local sheet = if lake.Slabs[1] then lake.Slabs[1][5] else 0
	for _, row in lake.Slabs do
		local x, z, wide, long, top = row[1], row[2], row[3], row[4], row[5]
		local part, skin = newLava("TideLake", wide, long)
		-- The great one is him and the fight; what lies on the terraces is cooler, and seen from under is only its edge.
		local isGreat = math.abs(top - sheet) < 0.01
		if not isGreat then
			part.Color = lainColor():Lerp(Tune.EMBER, TERRACES_COOL)
			coolSides(part, x, z, row[7] or 0)
		end
		-- No deeper than its floor is under it: its side over a terrace's edge is bare light.
		local deep = row[6] or DEEP
		part.Size = Vector3.new(wide, deep, long)
		part.CFrame = CFrame.new(x, top - deep / 2, z)
		local raft: Texture? = nil
		if wide * long >= RAFTED then
			local made = Instance.new("Texture")
			made.Name, made.Face, made.Texture, made.ZIndex = "Raft", Enum.NormalId.Top, Tune.IMAGES.Raft, 2
			made.StudsPerTileU, made.StudsPerTileV, made.Transparency = RAFT, RAFT, 1
			made.Parent = part
			raft = made
		end
		table.insert(slabs, {
			X = x,
			Z = z,
			Wide = wide,
			Long = long,
			Top = top,
			Deep = deep,
			Tall = deep,
			Bare = if isGreat then 15 else row[7] or 0,
			Part = part,
			Skin = skin,
			Raft = raft,
		})
		rest()
	end
	for _, row in lake.Flights or {} do
		local low, high = Vector3.new(row[1], row[2], row[3]), Vector3.new(row[4], row[5], row[6])
		local part, skin = newLava("TideRun", row[7], 1)
		-- No picture of its own yet: the falls'.
		local own = Tune.IMAGES.Run
		skin.Texture = if own ~= "" then own else Tune.IMAGES.Fall
		skin.StudsPerTileU, skin.StudsPerTileV = if own ~= "" then RUN else 6, if own ~= "" then RUN else 16
		part.Color = lainColor():Lerp(Tune.EMBER, RUN_COOL)
		coolSides(part, low.X, low.Z, 3)
		table.insert(flights, {
			Low = low,
			Way = CFrame.lookAt(low, high),
			Long = (high - low).Magnitude,
			Wide = row[7],
			Near = (low - origin).Magnitude,
			Far = (high - origin).Magnitude,
			Part = part,
			Skin = skin,
			From = 0,
			To = 0,
			OffV = -1,
		})
		rest()
	end
	table.clear(tops)
	Platforms.Start(home, coreTide.Course(mapName, stage), rows, sheetAt, ownAt, rest)
	if isShort then return end
	local red, green, blue, count = 0, 0, 0, 0
	for _, row in rows do
		if not row.color then continue end
		red, green, blue, count = red + row.color[1], green + row.color[2], blue + row.color[3], count + 1
	end
	if count > 0 then scorched = Color3.fromRGB(red / count * 0.8, green / count * 0.8, blue / count * 0.8) end
	local plates: { BasePart } = {}
	for _, thing in home:GetChildren() do
		if thing.Name == "Plate" and thing:IsA("BasePart") then table.insert(plates, thing) end
	end
	local ragged, course = Random.new(3), coreTide.Course(mapName, stage)
	for _, row in lake.Cells do
		local x, z, wide, long, top, floor = row[1], row[2], row[3], row[4], row[5], row[6]
		local far = math.sqrt((x - origin.X) ^ 2 + (z - origin.Z) ^ 2)
		local part, skin = newLava("Tide", wide, long)
		Pour.LaySkin(skin, x + wide / 2, z + long / 2, clock)
		part.CFrame = CFrame.new(x, floor - DEEP, z)
		coolSides(part, x, z, row[10] or 0)
		local isTipped = false
		for _, plate in plates do
			local off = plate.Position - Vector3.new(x, plate.Position.Y, z)
			local reach = math.max(plate.Size.X, plate.Size.Z) / 2
			if math.abs(off.X) > reach + wide / 2 or math.abs(off.Z) > reach + long / 2 then continue end
			isTipped = true
			break
		end
		table.insert(cells, {
			X = x,
			Z = z,
			Wide = wide,
			Long = long,
			Top = top,
			Floor = floor,
			Color = groundOf(row, far),
			Lain = if math.abs(top - sheet) < 0.01 then lainColor() else lainColor():Lerp(Tune.EMBER, TERRACES_COOL),
			Far = math.max(far + ragged:NextNumber(-RAGGED, RAGGED), 0),
			Heave = if far < 30
				then 0.4
				elseif far < 70 and coreTide.SlabAt(course, x, z, HEAVES_CLEAR) then HEAVES_LEAST
				else 1,
			Part = part,
			Skin = skin,
			Step = -1,
			Picture = Tune.IMAGES.Mid,
			IsIn = false,
			HasBroken = false,
			IsTold = false,
			IsTipped = isTipped,
		})
		rest()
	end
	table.sort(cells, function(a, b)
		return a.Far < b.Far
	end)
	for _ = 1, math.round(WRECKS * math.max(fxBudget.Share(), 0.35)) do
		local part = Pour.NewPart("TideWreck", Vector3.one)
		part.Material, part.MaterialVariant = Enum.Material.Plastic, "Studs"
		table.insert(freeWrecks, part)
	end
	rest()
	-- What of the stage lies under it, and what of it only just stands over it (the great plates): that goes under with the front.
	local mine: { [Instance]: true } = {}
	for _, slab in slabs do
		mine[slab.Part] = true
	end
	for _, thing in home:GetChildren() do
		if not thing:IsA("BasePart") or mine[thing] or string.sub(thing.Name, 1, 8) == "Platform" then continue end
		local at, frame = thing.Position, thing.CFrame
		local half = thing.Size / 2
		local high = math.abs(frame.RightVector.Y) * half.X
			+ frame.UpVector.Y * half.Y
			+ math.abs(frame.LookVector.Y) * half.Z
		local lava = lavaAt(at.X, at.Z)
		if at.Y + high > lava + LOW or lava == -math.huge then continue end
		table.insert(unders, {
			Part = thing,
			Far = math.sqrt((at.X - origin.X) ^ 2 + (at.Z - origin.Z) ^ 2) + math.max(half.X, half.Z),
			Sinks = at.Y + high > lava - 0.02,
			Rest = frame,
			IsOut = false,
		})
		rest()
	end
	table.sort(unders, function(a, b)
		return a.Far < b.Far
	end)
	isBuilt = true
end

function Tide.Start(home: Instance, map: string, of: number, own: coreField.TField, course: { any }?, wait: () -> ())
	folder, mapName, stage, field, origin = home, map, of, own, own.Origin
	rows = course or {}
	haveStood = false
	if #rows > 0 then Platforms.StandStones(home, coreTide.Course(map, of), rows, ownAt, wait) end
end

-- One frame of building it ahead: false once it stands ready, or where the map has none.
function Tide.Ready(): boolean
	if isBuilt or not folder or #rows == 0 then return false end
	local thread = building or coroutine.create(build)
	building, builtFrom = thread, os.clock()
	local isFine, problem = coroutine.resume(thread)
	if not isFine then
		building = nil
		error(debug.traceback(thread, tostring(problem)))
	end
	if coroutine.status(thread) == "dead" then building = nil end
	return building ~= nil
end

-- All that is left of it, in this frame: it was not told ahead.
local function finish()
	local thread = building or coroutine.create(build)
	building = thread
	while coroutine.status(thread) ~= "dead" do
		builtFrom = math.huge
		assert(coroutine.resume(thread))
	end
	building = nil
end

-- ============================== The front

local function readArrivals()
	local of = phase * 10 + boss
	if arrivalsOf == of then return end
	arrivalsOf = of
	table.clear(arrivals)
	local long = coreTide.Length(phase, boss)
	reachFrom, reachTo = coreTide.Front(mapName, phase, 0, boss), coreTide.Front(mapName, phase, long, boss)
	-- When it is each SAMPLES-th of the way there: the curve is coreTide's, whatever it is.
	local low = 0
	for index = 0, SAMPLES do
		local goal = reachFrom + (reachTo - reachFrom) * math.max(index / SAMPLES, 1e-4)
		local from, to = low, long
		for _ = 1, 24 do
			local middle = (from + to) / 2
			if coreTide.Front(mapName, phase, middle, boss) >= goal then
				to = middle
			else
				from = middle
			end
		end
		arrivals[index + 1], low = to, from
	end
end

local function arrivesAt(far: number): number
	local u = math.clamp((far - reachFrom) / math.max(reachTo - reachFrom, 1), 0, 1) * SAMPLES
	local index = math.min(math.floor(u), SAMPLES - 1)
	return arrivals[index + 1] + (arrivals[index + 2] - arrivals[index + 1]) * (u - index)
end

local function arrives(at: Vector3): number
	return arrivesAt(math.sqrt((at.X - origin.X) ^ 2 + (at.Z - origin.Z) ^ 2))
end

-- ============================== Its pieces

local function put(cell: TCell, y: number)
	table.insert(reusableParts, cell.Part)
	table.insert(reusableFrames, CFrame.new(cell.X, y - DEEP / 2, cell.Z))
end

local function take(cell: TCell, isIn: boolean)
	if cell.IsIn == isIn then return end
	cell.IsIn = isIn
	shownCells += if isIn then 1 else -1
	cell.Part.Parent = if isIn then folder else nil
end

local function wear(cell: TCell, picture: string)
	if cell.Picture == picture then return end
	cell.Picture = picture
	cell.Skin.Texture = picture
	Pour.Writes += 1
end

local function clearTo(cell: TCell, clear: number)
	if cell.Part.Transparency == clear then return end
	cell.Part.Transparency, cell.Skin.Transparency = clear, clear
	Pour.Writes += 2
end

-- The joints between its bricks alight, `u` of the way: nothing else of it, for nothing of it burns yet.
local function tell(cell: TCell, u: number)
	if cell.IsTipped or Tune.IMAGES.Joints == "" then return end
	local fades = math.clamp((TOLD_REACH - cell.Far) / TOLD_FADES, 0, 1)
	local step = math.floor(math.clamp(u, 0, 1) * fades * TOLD_STEPS)
	if step == cell.Step then return end
	cell.Step = step
	if step == 0 then return end
	local skin = cell.Skin
	if not cell.IsTold then
		cell.IsTold = true
		put(cell, cell.Floor + TOLD)
		cell.Part.Transparency = 1
		skin.StudsPerTileU, skin.StudsPerTileV, skin.Color3 = JOINTS, JOINTS, JOINTS_LIT
		-- On the map's own grid.
		skin.OffsetStudsU = (-cell.X - cell.Wide / 2) % JOINTS
		skin.OffsetStudsV = (-cell.Z - cell.Long / 2) % JOINTS
		Pour.Writes += 6
	end
	wear(cell, Tune.IMAGES.Joints)
	skin.Transparency = 1 - step / TOLD_STEPS
	Pour.Writes += 1
	take(cell, true)
end

-- Lava's own skin on it again.
local function untell(cell: TCell)
	if not cell.IsTold then return end
	cell.IsTold = false
	cell.Skin.StudsPerTileU, cell.Skin.StudsPerTileV, cell.Skin.Color3 = Pour.SKIN, Pour.SKIN, WHITE
	Pour.LaySkin(cell.Skin, cell.X + cell.Wide / 2, cell.Z + cell.Long / 2, clock)
	Pour.Writes += 3
end

local function wreckAt(cell: TCell, from: number, isUp: boolean)
	-- The cell in two, cut anywhere but the middle, sometimes in one.
	local isX = random:NextNumber() < 0.5
	local long = if isX then cell.Wide else cell.Long
	local cut = if random:NextNumber() < 0.25 or long < 6 then long else math.floor(long * random:NextNumber(0.3, 0.7))
	local start = -long / 2
	for index = 1, if cut < long then 2 else 1 do
		local off = start + (if index == 1 then cut else long - cut) / 2
		-- Not through what is stood on.
		local x, z = cell.X + (if isX then off else 0), cell.Z + (if isX then 0 else off)
		if coreTide.SlabAt(coreTide.Course(mapName, stage), x, z, CLEAR_OF) then
			start += if index == 1 then cut else long - cut
			continue
		end
		local part = table.remove(freeWrecks)
		if not part then return end
		local size = if index == 1 then cut else long - cut
		local middle = start + size / 2
		start += size
		part.Size = if isX
			then Vector3.new(size - 0.1, WRECK_THICK, cell.Long - 0.1)
			else Vector3.new(cell.Wide - 0.1, WRECK_THICK, size - 0.1)
		part.Color, part.Transparency = cell.Color, 0
		local at = CFrame.new(
			cell.X + if isX then middle else 0,
			cell.Floor + 0.03 - WRECK_THICK / 2,
			cell.Z + if isX then 0 else middle
		)
		part.CFrame = at - UP * if isUp then 3 else 0
		part.Parent = folder
		-- Thrown over away from him.
		local way = Vector3.new(cell.X - origin.X, 0, cell.Z - origin.Z).Unit
		local lean = math.rad(random:NextNumber(14, 38))
		table.insert(wrecks, {
			Part = part,
			From = from + random:NextNumber(0, 0.12),
			Rest = at,
			Turn = Vector3.new(way.Z * lean, math.rad(random:NextNumber(-24, 24)), -way.X * lean)
				+ Vector3.new(random:NextNumber(-0.15, 0.15), 0, random:NextNumber(-0.15, 0.15)),
			High = random:NextNumber(0.9, 2.3),
			Deep = cell.Top - cell.Floor + 1.5,
			Color = cell.Color,
			IsUp = isUp,
			Clear = 0,
			Step = -1,
		})
	end
end

local function isNear(cell: TCell, eye: Vector3): boolean
	return (cell.X - eye.X) ^ 2 + (cell.Z - eye.Z) ^ 2 < WRECK_NEAR * WRECK_NEAR
end

-- The wave at `age` seconds since it got to a piece. True once it lies.
local function rise(cell: TCell, age: number, eye: Vector3): boolean
	if age < -WRECK_AHEAD then return false end
	if not cell.HasBroken then
		cell.HasBroken = true
		if age < 0.3 and isNear(cell, eye) then wreckAt(cell, seconds, false) end
	end
	if age < 0 then return false end
	local crest = CREST + (CREST_FAR - CREST) * math.clamp((cell.Far - 40) / 90, 0, 1)
	local up = math.min(age / COMES, 1)
	local over = math.clamp(age / LIES, 0, 1)
	-- Up all at once, over itself, down past where it will lie and up to it.
	local wave = if over < 1 then math.cos(over * math.pi * 1.5) * (1 - over) ^ 1.6 else 0
	local y = cell.Floor - 0.3 + (cell.Top - cell.Floor + 0.3) * (1 - (1 - up) ^ 2) + crest * cell.Heave * wave * up
	local step = 100 + math.floor(math.clamp(age / (LIES * 1.3), 0, 1) * HEATS)
	if step ~= cell.Step then
		cell.Step = step
		untell(cell)
		clearTo(cell, 0)
		local share = (step - 100) / HEATS
		cell.Part.Color = Tune.FRESH:Lerp(cell.Lain, share)
		Pour.Writes += 1
		wear(cell, if share < 0.35 then Tune.IMAGES.Grow1 elseif share < 1 then Tune.IMAGES.Grow3 else Tune.IMAGES.Mid)
	end
	put(cell, y)
	take(cell, true)
	return age >= LIES * 1.3
end

local function lie(cell: TCell)
	cell.Step, cell.HasBroken = 200, true
	untell(cell)
	clearTo(cell, 0)
	wear(cell, Tune.IMAGES.Mid)
	cell.Part.Color = cell.Lain
	put(cell, cell.Top)
	take(cell, true)
end

-- It draws back from a piece, `age` seconds since the front got there. True once there is floor.
local function fall(cell: TCell, age: number, eye: Vector3): boolean
	if age < -SWELLS then return false end
	if age < 0 then
		-- It heaps up before it goes: a wave of it is seen to run out from him.
		local u = 1 + age / SWELLS
		local step = 290 + math.floor(u * 4)
		if step ~= cell.Step then
			cell.Step = step
			cell.Part.Color = cell.Lain:Lerp(goesColor(), u)
			wear(cell, if u < 0.5 then Tune.IMAGES.Mid else Tune.IMAGES.Grow3)
			Pour.Writes += 1
		end
		put(cell, cell.Top + SWELL * cell.Heave * math.sin(u * math.pi / 2) ^ 2)
	end
	if age < -0.15 then return false end
	if cell.HasBroken then
		cell.HasBroken = false
		if age < 0.4 and isNear(cell, eye) then wreckAt(cell, seconds, true) end
	end
	if age < 0 then return false end
	local u = math.min(age / GOES, 1)
	local step = 300 + math.floor(u * HEATS)
	if step ~= cell.Step then
		cell.Step = step
		local share = (step - 300) / HEATS
		cell.Part.Color =
			goesColor():Lerp(Tune.EMBER, math.min(share * 2, 1)):Lerp(DARK, math.max(share - 0.5, 0) * 1.6)
		clearTo(cell, math.max(share - 0.75, 0) * 4)
		Pour.Writes += 1
	end
	if u >= 1 then
		take(cell, false)
		return true
	end
	put(cell, cell.Top + SWELL * cell.Heave * (1 - u) ^ 3 + (cell.Floor + 0.06 - cell.Top) * u * u)
	return false
end

-- ============================== The floor in pieces

local function stepWrecks()
	for index = #wrecks, 1, -1 do
		local wreck = wrecks[index]
		local age = seconds - wreck.From
		local frame = wreck.Rest
		local isOver = false
		if wreck.IsUp then
			-- Up through the lava on its side, over the floor and down to where it lay.
			local u = math.clamp(age / SURFACES, 0, 1)
			local up = 1 - (1 - math.min(u / 0.45, 1)) ^ 2
			local settle = math.clamp((u - 0.45) / 0.55, 0, 1)
			settle = settle * settle * (3 - 2 * settle)
			local y = (wreck.High * 0.55 + wreck.Deep) * up - wreck.Deep - wreck.High * 0.55 * settle
			local turn = wreck.Turn * (1 - settle) * (0.4 + 0.6 * up)
			frame = CFrame.new(wreck.Rest.Position + UP * y) * CFrame.fromOrientation(turn.X, turn.Y, turn.Z)
			local step = math.floor(u * 8)
			if step ~= wreck.Step then
				wreck.Step = step
				-- The lava runs off it: it glows, and its own colour comes through.
				wreck.Part.Color = Tune.WARM:Lerp(wreck.Color, math.clamp(step / 8 * 1.5 - 0.1, 0, 1))
			end
			-- It lies in the floor's own place: it goes into it.
			local clear = math.clamp(math.floor((age - SURFACES) / 0.4 * 5) / 5, 0, 1)
			if clear ~= wreck.Clear then
				wreck.Clear = clear
				wreck.Part.Transparency = clear
			end
			isOver = clear >= 1
		elseif age < WRECK_AHEAD then
			-- It jars and gapes as the wave comes under it.
			local u = age / WRECK_AHEAD
			local turn = wreck.Turn * 0.22 * u * u
			frame = CFrame.new(wreck.Rest.Position + UP * (0.55 * u * u + random:NextNumber(-0.05, 0.05)))
				* CFrame.fromOrientation(turn.X, turn.Y, turn.Z)
		else
			local since = age - WRECK_AHEAD
			local u = math.clamp(since / WRECK_SECONDS, 0, 1)
			-- Thrown up on the wave, over, and under.
			local y = 0.55 + wreck.High * 4 * u * (1 - u) - (wreck.Deep + 1.2) * u ^ 2.2
			local turn = wreck.Turn * (0.22 + 1.1 * (1 - (1 - u) ^ 2))
			frame = CFrame.new(wreck.Rest.Position + UP * y) * CFrame.fromOrientation(turn.X, turn.Y, turn.Z)
			local step = math.floor(u * 6)
			if step ~= wreck.Step then
				wreck.Step = step
				wreck.Part.Color = wreck.Color:Lerp(Tune.EMBER, math.max(u - 0.45, 0) * 1.3)
			end
			isOver = u >= 1
		end
		if isOver or age < -1 then
			wreck.Part.Parent = nil
			table.insert(freeWrecks, wreck.Part)
			wrecks[index] = wrecks[#wrecks]
			wrecks[#wrecks] = nil
			continue
		end
		table.insert(reusableParts, wreck.Part)
		table.insert(reusableFrames, frame)
	end
end

-- The bricks that stand loose while it is told of, till the front takes the floor they are of. `most`: how many.
local function dropLoose(index: number)
	local brick = loose[index]
	brick.Part.Parent, brick.Glow.Parent = nil, nil
	table.insert(freeWrecks, brick.Part)
	table.insert(freeGlows, brick.Glow)
	loose[index] = loose[#loose]
	loose[#loose] = nil
end

local function loosen(eye: Vector3, look: Vector3)
	local cell = cells[random:NextInteger(1, #cells)]
	if cell.Far > TOLD_REACH or cell.IsTipped or cell.HasBroken then return end
	local off = Vector3.new(cell.X - eye.X, 0, cell.Z - eye.Z)
	if off.Magnitude > LOOSE_NEAR or off:Dot(look) < 0 then return end
	local size = LOOSE_SIZES[random:NextInteger(1, #LOOSE_SIZES)]
	if size.X > cell.Wide or size.Z > cell.Long then return end
	-- On the floor's own grid.
	local x = cell.X - cell.Wide / 2 + size.X / 2 + 2 * random:NextInteger(0, (cell.Wide - size.X) // 2)
	local z = cell.Z - cell.Long / 2 + size.Z / 2 + 2 * random:NextInteger(0, (cell.Long - size.Z) // 2)
	if (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 < 25 or ownAt(x, z) then return end
	if coreTide.SlabAt(coreTide.Course(mapName, stage), x, z, CLEAR_OF + 2) then return end
	for _, other in loose do
		if math.abs(other.Rest.X - x) < 7 and math.abs(other.Rest.Z - z) < 7 then return end
	end
	local part = table.remove(freeWrecks)
	if not part then return end
	local glow: Part = table.remove(freeGlows) or Pour.NewPart("TideGlow", Vector3.one)
	glow.Material = Enum.Material.Neon
	part.Size, part.Color, part.Transparency = size - Vector3.new(0.12, 0, 0.12), cell.Color, 0
	glow.Size, glow.Color = size + Vector3.new(0.22, -0.9, 0.22), LOOSE_LOW
	glow.CFrame = CFrame.new(x, cell.Floor - 0.02, z)
	local rests = Vector3.new(x, cell.Floor - size.Y / 2, z)
	part.CFrame = CFrame.new(rests)
	part.Parent, glow.Parent = folder, folder
	table.insert(loose, {
		Part = part,
		Glow = glow,
		Rest = rests,
		Far = math.sqrt((x - origin.X) ^ 2 + (z - origin.Z) ^ 2),
		From = clock,
		Phase = random:NextNumber(0, 6),
		High = random:NextNumber(0.35, 1) * LOOSE_HIGH,
	})
end

local function stepLoose(eye: Vector3, isRising: boolean)
	if #loose < LOOSE * math.max(fxBudget.Share(), 0.35) and clock >= nextLooseAt and seconds > 0.5 then
		nextLooseAt = clock + 0.05
		local camera = Workspace.CurrentCamera
		local look = if camera then camera.CFrame.LookVector else Vector3.zAxis
		for _ = 1, 6 do
			loosen(eye, look)
		end
	end
	for index = #loose, 1, -1 do
		local brick = loose[index]
		if isRising and seconds > arrivesAt(brick.Far) - WRECK_AHEAD then
			dropLoose(index)
			continue
		end
		local u = math.clamp((clock - brick.From) / LOOSE_SECONDS, 0, 1)
		-- In fits: it jars, rests, and jars again, more each time.
		local fit = math.max(math.sin(clock * 2.6 + brick.Phase), 0) ^ 2
		local jar = (0.25 + 0.75 * u) * fit
		local y = brick.High * (0.25 * u + 0.75 * jar) + 0.12
		table.insert(reusableParts, brick.Part)
		table.insert(
			reusableFrames,
			CFrame.new(brick.Rest + UP * (y + jar * random:NextNumber(-0.03, 0.03)))
				* CFrame.Angles(math.sin(clock * 47 + brick.Phase) * 0.022 * jar, 0, math.sin(clock * 53) * 0.022 * jar)
		)
		local heat = math.round((0.25 + 0.5 * u + 0.25 * fit) * 6)
		if brick.Heat ~= heat then
			brick.Heat = heat
			brick.Glow.Color = LOOSE_LOW:Lerp(LOOSE_LIT, heat / 6)
		end
	end
end

-- ============================== What lies under it

-- Under the front, what stands a little over the lava goes down with it; all of it is out of the world once it is covered, and back before the lava draws off.
local areUndersOut = false
local function stepUnders(isDry: boolean)
	if areUndersOut then return end
	local left = MOVED
	for _, under in unders do
		if isDry then
			if not under.IsOut then continue end
			if phase == EPhases.Fall and under.Sinks then
				-- Up out of the lava as it draws off it, as it went under.
				local u = (seconds - arrivesAt(under.Far)) / SINKS_IN
				if u < 0 then continue end
				if not under.Part.Parent then under.Part.Parent = folder end
				if u < 1 then
					table.insert(reusableParts, under.Part)
					table.insert(reusableFrames, under.Rest - UP * SINKS_BY * (1 - u) ^ 2)
					continue
				end
			end
			under.IsOut = false
			under.Part.CFrame = under.Rest
			under.Part.Parent = folder
		else
			if under.IsOut then continue end
			if phase == EPhases.Rise then
				local since = seconds - arrivesAt(under.Far)
				if since < 0 then break end
				if under.Sinks and since < SINKS_IN then
					table.insert(reusableParts, under.Part)
					table.insert(reusableFrames, under.Rest - UP * SINKS_BY * (since / SINKS_IN) ^ 2)
					continue
				end
				if since < LIES then continue end
			end
			under.IsOut = true
			under.Part.Parent = nil
		end
		left -= 1
		if left <= 0 then return end
	end
	-- It lies over all of them: none is asked again till it moves.
	areUndersOut = phase == EPhases.Up
end

-- ============================== As it lies

local function layRaft(slab: TSlab, x: number, z: number)
	local raft = slab.Raft
	if not raft then return end
	raft.OffsetStudsU = pixel(x - (slab.X + slab.Wide / 2)) % RAFT
	raft.OffsetStudsV = pixel(z - (slab.Z + slab.Long / 2)) % RAFT
	Pour.Writes += 2
end

local rafts = 0
-- How much of its old crust has come over it: a share more a frame, from when it lies.
local crusted = 0
-- A slab of it a frame, round and round: a picture's step is an eighth of a stud, so none is seen to be behind.
local nextRaft = 1
local function drift(isAll: boolean)
	if #slabs == 0 then return end
	local x, z = clock * RAFT_X, clock * RAFT_Z
	for _ = 1, if isAll then #slabs else math.min(3, #slabs) do
		nextRaft = nextRaft % #slabs + 1
		local slab = slabs[nextRaft]
		layRaft(slab, x, z)
		Pour.LaySkin(slab.Skin, slab.X + slab.Wide / 2, slab.Z + slab.Long / 2, clock)
	end
end

-- Nothing to stand on near (x, z), and lava there: how high.
local function openAt(x: number, z: number): number?
	if coreTide.SlabAt(coreTide.Course(mapName, stage), x, z, FLOE_CLEAR) then return nil end
	if (x - origin.X) ^ 2 + (z - origin.Z) ^ 2 < 18 * 18 then return nil end
	return Tide.LavaAt(x, z)
end

local function newFloe(eye: Vector3, look: Vector3): TFloe?
	local far, turn =
		random:NextNumber(14, FLOE_REACH), math.atan2(look.X, look.Z) + math.rad(random:NextNumber(-40, 40))
	local x, z = eye.X + math.sin(turn) * far, eye.Z + math.cos(turn) * far
	local top = openAt(x, z)
	if not top then return nil end
	local wide, long = random:NextNumber(FLOE_WIDE.Min, FLOE_WIDE.Max), random:NextNumber(FLOE_WIDE.Min, FLOE_WIDE.Max)
	local cut = wide * random:NextNumber(0.35, 0.65)
	local floe: TFloe = {
		Halves = {},
		Born = clock,
		From = clock,
		Seconds = FLOE_SECONDS * random:NextNumber(0.8, 1.3),
		At = Vector3.new(x, top, z),
		Turn = CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0),
		Wide = wide,
		Long = long,
		Cut = cut,
		Lean = math.rad(random:NextNumber(12, 26)),
		HasBroken = false,
	}
	for index, size in { cut, wide - cut } do
		local half = Pour.NewPart("TideFloe", Vector3.new(size - 0.06, 0.7, long * if index == 1 then 1 else 0.86))
		half.Material, half.MaterialVariant = Enum.Material.Plastic, "Studs"
		half.Color = Tune.CRUST:Lerp(DARK, random:NextNumber(0.25, 0.6))
		half.CFrame = CFrame.new(x, top - 3, z)
		half.Parent = folder
		floe.Halves[index] = half
	end
	return floe
end

local function dropFloes()
	for _, floe in floes do
		for _, half in floe.Halves do
			half:Destroy()
		end
	end
	table.clear(floes)
end

-- Slow: up out of it flat, along with the crust, then it gives across the middle, both halves tip into the gap and are gone.
local function stepFloes()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	if clock >= nextFloeAt and #floes < math.floor(FLOES * fxBudget.Share()) then
		nextFloeAt = clock + random:NextNumber(0.4, 1.6)
		local floe = newFloe(camera.CFrame.Position, camera.CFrame.LookVector)
		if floe then table.insert(floes, floe) end
	end
	for index = #floes, 1, -1 do
		local floe = floes[index]
		local age = clock - floe.Born
		local u = (clock - floe.From) / floe.Seconds
		if u >= 1 or u < 0 then
			for _, half in floe.Halves do
				half:Destroy()
			end
			table.remove(floes, index)
			continue
		end
		local comes = math.clamp(u / 0.22, 0, 1)
		local breaks = math.clamp((u - 0.55) / 0.2, 0, 1)
		local goes = math.clamp((u - 0.66) / 0.34, 0, 1)
		if breaks > 0 and not floe.HasBroken then
			floe.HasBroken = true
			Air.Flame(floe.At + Vector3.new(RAFT_X, 0, RAFT_Z) * age + UP * 0.3, 6)
		end
		comes, breaks = comes * comes * (3 - 2 * comes), breaks * breaks * (3 - 2 * breaks)
		local y = -0.95 + 0.72 * comes + 0.05 * math.sin(age * 1.7) - 1.5 * goes * goes
		local frame = CFrame.new(floe.At + Vector3.new(RAFT_X * age, y, RAFT_Z * age)) * floe.Turn
		for side, half in floe.Halves do
			local way = if side == 1 then -1 else 1
			local size = if side == 1 then floe.Cut else floe.Wide - floe.Cut
			local middle = (if side == 1 then floe.Cut / 2 else floe.Cut + size / 2) - floe.Wide / 2
			table.insert(reusableParts, half)
			-- It tips about its outer edge: the broken one goes down first.
			table.insert(
				reusableFrames,
				frame
					* CFrame.new(middle + way * (size / 2 + 0.5 * breaks), 0, 0)
					* CFrame.Angles(0, 0, way * floe.Lean * (breaks * 0.5 + goes))
					* CFrame.new(-way * size / 2, 0, 0)
			)
		end
	end
end

-- Where `long` studs of a flight's lava lie, from the share `low` of it up.
local function runFrame(flight: TFlight, low: number, long: number): CFrame
	return flight.Way * CFrame.new(0, -RUN_THICK / 2, -flight.Long * low - long / 2) + UP * climbed
end

-- Risen, a terrace's side stands over the rocks and low walls round it too: cooled as its others are, before it is seen.
local function coolRisen(slab: TSlab)
	local bare = 0
	for index = 1, 4 do
		if bit32.btest(slab.Bare, 2 ^ (index - 1)) then continue end
		local isX = index <= 2
		local way = if index % 2 == 1 then -1 else 1
		local half = if isX then slab.Long / 2 else slab.Wide / 2
		local out = way * ((if isX then slab.Wide else slab.Long) / 2 + 1)
		for along = 1 - half, half - 1, 2 do
			local x, z = slab.X + (if isX then out else along), slab.Z + (if isX then along else out)
			if lavaAt(x, z) > slab.Top - LEVEL then continue end
			bare += 2 ^ (index - 1)
			break
		end
	end
	slab.Bare += bare
	coolSides(slab.Part, slab.X, slab.Z, bare)
end

-- All of it `height` over where it lay, its foot where it was: it is made taller a step ahead of its top.
local function climbTo(height: number)
	climbed = height
	local grown = math.ceil(height / GROWS) * GROWS
	for _, slab in slabs do
		local tall = slab.Deep + grown
		if slab.Tall ~= tall then
			slab.Tall = tall
			slab.Part.Size = Vector3.new(slab.Wide, tall, slab.Long)
		end
		table.insert(reusableParts, slab.Part)
		table.insert(reusableFrames, CFrame.new(slab.X, slab.Top + climbed - tall / 2, slab.Z))
	end
	-- What runs down a flight of steps joins two of them.
	for _, flight in flights do
		table.insert(reusableParts, flight.Part)
		table.insert(reusableFrames, runFrame(flight, flight.From, flight.Long * (flight.To - flight.From)))
	end
end

local function climb()
	local from = climbs
	if not from then return end
	for _ = 1, COOLS do
		local slab = slabs[cooled + 1]
		if not slab then break end
		cooled += 1
		coolRisen(slab)
	end
	-- By coreTide's own curve: the server burns as high.
	local height = coreTide.FloodClimb(mapName, clock - from)
	if height > climbed then climbTo(height) end
end

-- Down again as he dies, before the pieces lie under it in its place.
local function climbDown(goes: number)
	if climbed <= 0 then return end
	local u = math.clamp(seconds / math.min(coreTide.Tune.FLOOD_CLIMB_SECONDS, goes - SWELLS - 1), 0, 1)
	climbTo(climbedAtFall * (1 - u * u * (3 - 2 * u)))
end

-- What there is of a flight's lava: from the share `low` of it up to `high`.
local function setFlight(flight: TFlight, low: number, high: number)
	if flight.From == low and flight.To == high then return end
	flight.From, flight.To = low, high
	local part = flight.Part
	if high - low < 0.01 then
		part.Parent = nil
		return
	end
	local long = flight.Long * (high - low)
	part.Size = Vector3.new(flight.Wide, RUN_THICK, long)
	part.CFrame = runFrame(flight, low, long)
	flight.OffV = -1
	if not part.Parent then part.Parent = folder end
end

-- Their middles, for what is heard of them (Heard).
local covered: { Vector3 } = {}

-- It runs up them behind the front, down them while it lies, and off them as it goes back.
local function stepFlights(eye: Vector3)
	table.clear(covered)
	for _, flight in flights do
		local low, high = 0, 1
		if phase == EPhases.Told then
			high = 0
		elseif phase ~= EPhases.Up then
			local from, to = arrivesAt(flight.Near), arrivesAt(flight.Far)
			local share = math.clamp((seconds - from) / math.max(to - from, 0.4), 0, 1)
			if phase == EPhases.Rise then
				high = share
			else
				low = share
			end
		end
		setFlight(flight, low, high)
		if low == 0 and high == 1 then
			table.insert(covered, (flight.Way * CFrame.new(0, 0, -flight.Long / 2)).Position)
		end
		if not flight.Part.Parent or (flight.Low - eye).Magnitude > RUN_SEEN then continue end
		local skin = flight.Skin
		local v = pixel(flight.Long * low + clock * RUN_PACE) % skin.StudsPerTileV
		if v == flight.OffV then continue end
		flight.OffV = v
		skin.OffsetStudsV = v
		Pour.Writes += 1
	end
	Heard.Steps(covered, eye)
end

local function setSlabs(isOn: boolean)
	if hasSlabs == isOn then return end
	hasSlabs = isOn
	if isOn then drift(true) end
	for _, slab in slabs do
		slab.Part.Parent = if isOn then folder else nil
	end
end

local function setRafts(share: number)
	local step = math.round(math.clamp(share, 0, 1) * 12)
	if step == rafts then return end
	rafts = step
	for _, slab in slabs do
		if slab.Raft then slab.Raft.Transparency = 1 - step / 12 end
	end
	Pour.Writes += #slabs
end

local function dimTo(share: number)
	local step = math.round(share * 25) / 25
	if step == dimmed then return end
	dimmed = step
	Light.Dim(step)
end

local flashed = 0
local function flashTo(by: number)
	local step = math.round(by * 40) / 40
	if step == flashed then return end
	flashed = step
	Light.Blink(step)
end

local function flush()
	if #reusableParts == 0 then return end
	Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	Pour.Writes += #reusableParts
	table.clear(reusableParts)
	table.clear(reusableFrames)
end

-- A scene is up: its lens lies low where the front goes by, and nothing is thrown this near it (studs), which would fill the picture.
local LENS_CLEAR = 14
local isInScene = false
function Tide.InScene(isOn: boolean)
	isInScene = isOn
end

-- What the front throws, where the eye is.
local function throwAt(cell: TCell, isFall: boolean, eye: Vector3)
	if seconds < nextFlameAt then return end
	local at = Vector3.new(
		cell.X + random:NextNumber(-0.5, 0.5) * cell.Wide,
		cell.Top + 0.6,
		cell.Z + random:NextNumber(-0.5, 0.5) * cell.Long
	)
	if isInScene and (at - eye).Magnitude < LENS_CLEAR then return end
	nextFlameAt = seconds + 0.035 / math.max(fxBudget.Share(), 0.3)
	if isFall then
		Air.Splash(at, 3, 4)
	else
		Air.Flame(at, 8)
		if random:NextNumber() < 0.5 then Air.Hot(at, cell.Top) end
	end
end

-- Once a frame while there is one: `of` is coreTide's phase, `at` its seconds, `who` the giant's number.
function Tide.Set(of: number, at: number, who: number, now: number)
	if not folder or #rows == 0 then return end
	if of == EPhases.Gone then
		Tide.End()
		return
	end
	if not isBuilt and phase == 0 then
		isShort = building == nil and of == EPhases.Fall and at >= coreTide.Length(of, who)
		finish()
	end
	Platforms.DropKept()
	local isNew = of ~= phase
	phase, seconds, boss, clock = of, at, who, now
	readArrivals()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else origin
	if isNew then
		areUndersOut = false
		Air.Lake = if phase == EPhases.Up then openAt else nil
		Flow.IsCovered = phase == EPhases.Up
		climbedAtFall = climbed
		if phase == EPhases.Fall then
			climbs = nil
			-- None is seen to be taken out: what floats is under before the lava goes.
			nextFloeAt = math.huge
			for _, floe in floes do
				local u = math.clamp((clock - floe.From) / floe.Seconds, 0, 0.98)
				floe.Seconds = math.min(floe.Seconds, 3 / (1 - u))
				floe.From = clock - u * floe.Seconds
			end
		else
			nextFloeAt = 0
			dropFloes()
		end
		first, hasBlown, nextFlameAt = 1, false, 0
		-- What flew of the last one is timed by it.
		for _, wreck in wrecks do
			wreck.From = -math.huge
		end
		stepWrecks()
		for index = #loose, 1, -1 do
			if phase ~= EPhases.Rise then dropLoose(index) end
		end
		flush()
	end
	Platforms.Step(phase, seconds, boss, clock, arrives)
	Platforms.StepStones(phase, seconds, arrives, 0)
	haveStood = false
	stepFlights(eye)
	if phase == EPhases.Told then
		dimTo(1 - (1 - DIMMED) * math.clamp(seconds / 1.5, 0, 1))
		for _, cell in cells do
			if cell.Far > TOLD_REACH then break end
			tell(cell, math.min((seconds - 0.3 - cell.Far / TOLD_PACE) / TOLD_SECONDS, 1) * TOLD_MOST)
		end
		stepLoose(eye, false)
	elseif phase == EPhases.Rise then
		local goes = arrivesAt(0)
		stepLoose(eye, true)
		dimTo(DIMMED + (1 - DIMMED) * math.clamp((seconds - goes) / 1.2, 0, 1))
		if not hasBlown and seconds >= goes then
			hasBlown = true
			if seconds < goes + 0.5 then Air.OnFeel(origin, 3, 1.2) end
		end
		local isWhole = true
		for index = first, #cells do
			local cell = cells[index]
			-- It lies; one before it does not yet.
			if cell.Step == 200 then
				if index == first then
					first += 1
				end
				continue
			end
			local age = seconds - arrivesAt(cell.Far)
			if age < -WRECK_AHEAD then
				-- Still told of, as it was.
				if cell.Far <= TOLD_REACH then
					tell(cell, TOLD_MOST + (1 - TOLD_MOST) * math.clamp(1 + (seconds - goes) / TOLD_LONG, 0, 1))
				end
				isWhole = false
				if cell.Far > TOLD_REACH then break end
				continue
			end
			if rise(cell, age, eye) then
				if index == first then
					first += 1
				end
				if cell.Step ~= 200 then lie(cell) end
			else
				isWhole = false
				if age >= 0 and age < 0.12 and isNear(cell, eye) then throwAt(cell, false, eye) end
			end
		end
		if isWhole then setSlabs(true) end
		stepUnders(false)
	elseif phase == EPhases.Up then
		dimTo(1)
		setSlabs(true)
		-- The slabs lie in the same place in the same colours: the pieces go without being seen to.
		if shownCells > 0 then
			local left = MOVED
			for _, cell in cells do
				if not cell.IsIn then continue end
				take(cell, false)
				left -= 1
				if left <= 0 then break end
			end
		end
		stepUnders(false)
		crusted = math.min(crusted + 0.007, 1)
		setRafts(crusted)
		drift(false)
		stepFloes()
		climb()
	else
		local goes = arrivesAt(0)
		dimTo(1)
		climbDown(goes)
		if #floes > 0 then stepFloes() end
		if seconds < goes - 0.8 then
			setRafts(math.min(rafts / 12, (goes - 0.8 - seconds) / 1.5))
		else
			setRafts(0)
		end
		if seconds < goes - SWELLS then
			-- The pieces again under the slabs, a few a frame, and those out of the world once all are there.
			local left, isAll = MOVED, true
			for _, cell in cells do
				if cell.IsIn and cell.Step == 200 then continue end
				isAll = false
				lie(cell)
				left -= 1
				if left <= 0 then break end
			end
			if isAll and climbed <= 0 then
				for _, cell in cells do
					Pour.LaySkin(cell.Skin, cell.X + cell.Wide / 2, cell.Z + cell.Long / 2, clock)
				end
				setSlabs(false)
			end
			stepUnders(true)
		else
			setSlabs(false)
			if not hasBlown and seconds >= goes then
				hasBlown = true
				if seconds < goes + 0.5 then Air.OnFeel(origin, 3.2, 1) end
			end
			if hasBlown then flashTo(FLASH * math.clamp(1 - (seconds - goes) / FLASH_SECONDS, 0, 1) ^ 2) end
			for index = first, #cells do
				local cell = cells[index]
				local age = seconds - arrivesAt(cell.Far)
				if age < -SWELLS then
					if cell.IsIn then break end
					-- Come in while it falls: what it has not got to still lies.
					lie(cell)
					continue
				end
				if fall(cell, age, eye) then
					if index == first then
						first += 1
					end
				elseif age >= 0 and age < 0.2 and isNear(cell, eye) then
					throwAt(cell, true, eye)
				end
			end
			stepUnders(true)
		end
	end
	stepWrecks()
	flush()
end

-- Whether it takes the map, or is about to.
function Tide.IsUp(): boolean
	return phase == EPhases.Rise or phase == EPhases.Up
end

-- Level `level` of the Core's flood over it: that level's platforms go under once it has been `told`. isAll: every one, and the lava goes on rising.
function Tide.Drown(level: number, told: number, isAll: boolean)
	Platforms.Drown(level, told, isAll)
	if isAll then climbs = clock + told end
end

-- The flood runs back (Platforms.Ebb).
function Tide.Ebb()
	climbs = nil
	Platforms.Ebb()
end

-- What the last one was drawn with, out of the world: so many thrown away a frame.
local function sweep(count: number)
	local from = os.clock()
	for _ = 1, math.min(count, #trash) do
		if count < math.huge and os.clock() - from > SWEEPS then break end
		(table.remove(trash) :: Instance):Destroy()
	end
end

-- What of it stands between two giants, `now` the stage's clock: the stones, up by the time its ground lies still.
function Tide.Step(now: number)
	if #trash > 0 then sweep(MOVED) end
	Platforms.StepLeaving(now)
	if phase ~= 0 or haveStood then return end
	local from = (if stage > 1 then Tune.LATER else 0) + DeepCore.Coming.SETTLES - STONES_TAKE
	haveStood = not Platforms.StepStones(0, 0, arrives, now - from)
end

function Tide.IsOn(): boolean
	return phase ~= 0 or Platforms.HasKept()
end

function Tide.Rattle(size: number)
	Platforms.Rattle(size)
end

function Tide.Break(number: number, at: Vector3, late: number)
	Platforms.Break(number, at, late)
end

function Tide.Sink(number: number, since: number)
	Platforms.Sink(number, since)
end

-- How high the great lava alone stands there now, nil where it does not lie.
function Tide.LavaAt(x: number, z: number): number?
	if phase == 0 or phase == EPhases.Told or not coreTide.IsWet(mapName, phase, seconds, boss, x, z) then
		return nil
	end
	local top = lavaAt(x, z)
	return if top > -math.huge then top + climbed else nil
end

-- How high it, or a platform over it, stands at (x, z); nil where there is neither.
function Tide.TopAt(x: number, z: number): number?
	local top = Platforms.TopAt(x, z)
	if top then return top end
	return Tide.LavaAt(x, z)
end

-- TopAt as it is now, for thousands of places asked in one go: how far the front is, asked once and not for each.
function Tide.Tops(): (x: number, z: number) -> number?
	local isDry = phase ~= EPhases.Rise and phase ~= EPhases.Up and phase ~= EPhases.Fall
	local isAll, isBehind = phase == EPhases.Up, phase == EPhases.Rise
	local pool = DeepCore.PoolOf(mapName)
	if not isAll and not pool then isDry = true end
	local middleX, middleZ = if pool then pool.Center.X else 0, if pool then pool.Center.Z else 0
	local front = if isAll or isDry then 0 else coreTide.Front(mapName, phase, seconds, boss) ^ 2
	local up = climbed
	local platformAt = Platforms.TopAt
	return function(x: number, z: number): number?
		local stood = platformAt(x, z)
		if stood or isDry then return stood end
		if not isAll and ((x - middleX) ^ 2 + (z - middleZ) ^ 2 <= front) ~= isBehind then return nil end
		local top = lavaAt(x, z)
		return if top > -math.huge then top + up else nil
	end
end

-- Nothing of it is left, at once. isFallen: it ran back to its end, and the platforms that came with that stay.
function Tide.End(isFallen: boolean?)
	if not isFallen then Platforms.DropKept() end
	if phase == 0 then return end
	phase, first, crusted, isShort = 0, 1, 0, false
	setSlabs(false)
	setRafts(0)
	dimTo(1)
	flashTo(0)
	dropFloes()
	Air.Lake, nextFloeAt = nil, 0
	Flow.IsCovered = false
	for _, cell in cells do
		take(cell, false)
		cell.Step, cell.HasBroken = -1, false
	end
	for _, wreck in wrecks do
		wreck.Part.Parent = nil
		table.insert(freeWrecks, wreck.Part)
	end
	table.clear(wrecks)
	for index = #loose, 1, -1 do
		dropLoose(index)
	end
	for _, flight in flights do
		setFlight(flight, 0, 0)
		table.insert(trash, flight.Part)
	end
	for _, glow in freeGlows do
		table.insert(trash, glow)
	end
	table.clear(flights)
	table.clear(freeGlows)
	for _, under in unders do
		if not under.IsOut then continue end
		under.IsOut = false
		under.Part.CFrame, under.Part.Parent = under.Rest, folder
	end
	Platforms.Clear(isFallen, trash)
	-- Another giant's fight on this stage builds it anew.
	for _, cell in cells do
		table.insert(trash, cell.Part)
	end
	for _, slab in slabs do
		table.insert(trash, slab.Part)
	end
	for _, part in freeWrecks do
		table.insert(trash, part)
	end
	table.clear(cells)
	table.clear(tops)
	table.clear(slabs)
	table.clear(freeWrecks)
	table.clear(unders)
	climbs, climbed, climbedAtFall, cooled = nil, 0, 0, 0
	isBuilt, building, arrivalsOf = false, nil, -1
end

function Tide.Clear()
	if phase == 0 and (isBuilt or building) then phase = EPhases.Told end
	Tide.End()
	sweep(math.huge)
	Platforms.DropStones()
	folder, field, rows = nil, nil, {}
end

return Tide
