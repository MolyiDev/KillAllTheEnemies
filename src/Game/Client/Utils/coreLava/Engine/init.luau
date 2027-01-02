-- One stage of a map after wave 20 as it is drawn: its lava, its ground, what it takes of the map and what it lets loose, on one clock. Engine makes a new one of
-- these for each stage out of this very module (a copy of it is a module of its own, with its own state), so the next can be built while the last stands.
--   Pour the lava and the falls, Ground the floor it breaks, Swell the ground it heaves up round the great pool, Rim what that ends as, Gush what bursts out of it, Topple what it takes of the map, Landmark what comes down, Lift what
--   goes up, Plates the floor in pieces, Roots and Arch the crystals, Flow the rivers, Air what is thrown and what breathes, Sky what hangs in the air, Glow and Bolts its light, Flood the Core's flood and the torn strip, Dead the end, Heard what is heard of it,
--   Tide the great lava of a giant's fight and Platforms what is left to stand on,
--   Bin how a stage is thrown away, Shade the lava shut under a warning, Tune the beats, Pace how much of it is built a frame.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Air = require(script.Air)
local Arch = require(script.Arch)
local Bin = require(script.Bin)
local Bolts = require(script.Bolts)
local Burst = require(script.Burst)
local Dead = require(script.Dead)
local Dim = require(script.Dim)
local Flood = require(script.Flood)
local Flow = require(script.Flow)
local Glow = require(script.Glow)
local Ground = require(script.Ground)
local Gush = require(script.Gush)
local Heard = require(script.Heard)
local Landmark = require(script.Landmark)
local MapParts = require(script.Parent.MapParts)
local Lift = require(script.Lift)
local Pace = require(script.Pace)
local Plates = require(script.Plates)
local Platforms = require(script.Platforms)
local Pour = require(script.Pour)
local Rim = require(script.Rim)
local Roof = require(script.Roof)
local Roots = require(script.Roots)
local Sea = require(script.Sea)
local Shade = require(script.Shade)
local Sight = require(script.Sight)
local Sky = require(script.Sky)
local Swell = require(script.Swell)
local Tide = require(script.Tide)
local Topple = require(script.Topple)
local Tune = require(script.Tune)

local Engine = {}

-- Lava kept from the stage before goes this long after what comes over it has: while that still stands a little proud, coming to rest.
local COVERED = 0.75

-- By map and, past the first, by stage: only what of the first is another there.
local RIMS: { [string]: coreField.TRim } = {}
for _, module in script.Parent.Rims:GetChildren() do
	RIMS[module.Name] = (require :: any)(module)
end

local function rimOf(mapName: string, stage: number): coreField.TRim?
	local rim = RIMS[mapName]
	-- A stage with none of its own stands on the ground of the one before (the last).
	local later: any = nil
	for of = stage, 2, -1 do
		later = later or RIMS[`{mapName}_{of}`]
	end
	if not rim or not later then return rim end
	local laid = table.clone(rim) :: any
	for key, value in later do
		laid[key] = value
	end
	return laid
end

-- What of the stage before's lava is not in this one's as it was: wider lava comes over it.
local function leftOf(before: coreField.TField, now: coreField.TField, pictures: any): { coreField.TBox }
	local stays: { [string]: boolean } = {}
	for _, box in now.Lava do
		if box.At <= 0 then stays[`{box.X0} {box.Z0} {box.X1} {box.Z1}`] = true end
	end
	local left = {}
	for _, box in before.Lava do
		Pace.Wait()
		if box.IsFirst or stays[`{box.X0} {box.Z0} {box.X1} {box.Z1}`] then continue end
		local kept = table.clone(box)
		kept.At, kept.Gone = 0, 0
		for _, other in now.Lava do
			if other.X0 >= box.X1 or other.X1 <= box.X0 or other.Z0 >= box.Z1 or other.Z1 <= box.Z0 then continue end
			kept.Gone = math.max(kept.Gone :: number, other.At + other.Fill + COVERED)
		end
		kept.Image = if box.Picture then pictures[box.Picture] else nil
		table.insert(left, kept)
	end
	return left
end

local folder: Folder? = nil
local clock = 0
-- The warnings that are up, by their ids.
local warned: { [any]: true } = {}
-- The eruption is over and what only it needed is gone.
local isResting = false
-- Its parts still to be put in the world, so many a frame, for so many seconds of it at most.
local SEEN, SHOWS = 90, 0.002
local unseen: { Instance }? = nil
local field: coreField.TField? = nil
-- The Core's flood, by level: the stage's clock it goes under at; and those the giant's tide has been told of.
local levels: { [number]: number } = {}
local drowned: { [number]: true } = {}

Engine.Tune = Tune

-- What the view does at a blow (where, shake, seconds, lens punch), and the map's own crystals to put out: its owner's.
function Engine.Hook(onFeel: (Vector3, number, number, number?) -> (), blue: { Roots.TBlue })
	Air.OnFeel = onFeel
	Roots.Blue = blue
end

-- What the next stage takes over from this one: its lava, that stage's own pictures of it, and how far its skins have drifted.
export type TLeft = { Field: coreField.TField?, Pictures: any, Phase: number }
function Engine.Leave(mapName: string): TLeft
	return { Field = field, Pictures = Tune.PicturesOf("Arms", mapName), Phase = Pour.DriftAt(clock) }
end

-- `mapName` as it comes to `stage`, `since` seconds after that began; `raw` is that stage's field. isSpread: built a few pieces a frame (Go) and not seen till it is
-- whole, or, the first, where there is nothing to see yet.
function Engine.Build(
	mapName: string,
	raw: coreField.TRow,
	since: number,
	stage: number,
	left: TLeft?,
	isSpread: boolean
)
	Tune.Play(stage)
	clock = since + if stage > 1 then Tune.LATER else 0
	-- The skins drift on from where they were.
	if left then Pour.SetDrift(left.Phase, clock) end
	isResting = false
	local made = Instance.new("Folder")
	made.Name = "CoreLava"
	folder = made
	if isSpread and not left then made.Parent = Workspace end
	local function build()
		local rim = rimOf(mapName, stage)
		local read = coreField.Read(raw, rim, stage, Pace.Wait)
		Pace.Wait()
		MapParts.Read(Pace.Wait)
		local before = if left then left.Field else nil
		local kept = if before and left then leftOf(before, read, left.Pictures) else {}
		Pour.Start(mapName, read, made, clock, kept)
		Ground.Start(read, made, clock, kept)
		Swell.Start(read, made, clock)
		Gush.Start(read, made, clock)
		Topple.Start(read, made, clock)
		Landmark.Start(read, made, clock)
		Lift.Start(read, made, clock, before)
		Plates.Start(read, made, clock, mapName, rim)
		Rim.Start(mapName, rim, read, made, clock)
		Sea.Start(read, made, clock)
		if stage == 5 then Roof.Open(read, made, clock, 0) end
		Roots.Start(read, made, clock)
		Flow.Start(read, clock)
		Air.Start(read, made, clock)
		Arch.Start(read, made, clock)
		Shade.Start(made)
		Sky.Start(made)
		Burst.Start(made)
		Flood.Start(read, made, mapName)
		Bolts.Start(read, clock)
		Glow.Start(read, made, clock)
		Dead.Start(read, made)
		Heard.Start(read, clock)
		Tide.Start(made, mapName, stage, read, raw.Course, Pace.Wait)
		field = read
	end
	if isSpread then
		Pace.Start(build)
	else
		build()
	end
end

-- One frame more of its building, `dt` on: true while there is more of it.
function Engine.Go(dt: number): boolean
	if not Pace.Go() then return false end
	clock += dt
	return true
end

-- Built out of the world, its parts are put in a few a frame: what of it lay there before lies in the very place of the last stage's, which still stands.
-- True while there are more, `dt` on.
function Engine.Reveal(dt: number): boolean
	local made = folder
	if not made then return false end
	if not unseen then
		if made.Parent then return false end
		local all = made:GetChildren()
		for _, part in all do
			part.Parent = nil
		end
		unseen = all
		made.Parent = Workspace
	end
	local parts = unseen :: { Instance }
	local from = os.clock()
	for _ = 1, SEEN do
		if os.clock() - from > SHOWS then break end
		local part = table.remove(parts)
		if not part then
			unseen = nil
			return false
		end
		part.Parent = made
	end
	clock += dt
	return true
end

-- Seen from here on.
function Engine.Show()
	local made = folder
	if made and not made.Parent then made.Parent = Workspace end
	Rim.Show()
	Flow.Show()
	Glow.Show()
end

function Engine.Clock(): number
	return clock
end

function Engine.IsOn(): boolean
	return folder ~= nil
end

-- A frame after it is told, with the tide's own word in: who comes in late is told of the flood before the tide it lies under.
local function stepLevels()
	local isUnder = Tide.IsUp()
	for level, at in levels do
		Flood.Rise(clock, level, at - clock, isUnder)
		if not isUnder or drowned[level] then continue end
		drowned[level] = true
		Tide.Drown(level, at - clock, level > DeepCore.FLOODS)
	end
end

-- Once a frame, `dt` seconds of the match on at `scale` of real time. Whoever else draws with meteorFx steps it.
function Engine.Step(dt: number, scale: number)
	if not folder then return end
	clock += dt
	Sight.Step(dt)
	Heard.Step(clock)
	if Dim.Step(clock) then return end
	if next(levels) ~= nil then stepLevels() end
	Pour.Step(clock, dt)
	Ground.Step(clock)
	Swell.Step(clock)
	Sea.Step(clock)
	Rim.Step(clock)
	Gush.Step(clock)
	Topple.Step(clock)
	Landmark.Step(clock)
	Lift.Step(clock)
	Plates.Step(clock)
	Roots.Step(clock, dt)
	Flow.Step(clock)
	Arch.Step(clock)
	Air.Step(clock, dt, scale)
	Sky.Step(clock)
	Shade.Step(clock, dt)
	Burst.Step(clock)
	Flood.Step(clock)
	Tide.Step(clock)
	Bolts.Step(clock)
	Glow.Step(clock)
	Dead.Step(clock, dt)
	Roof.Step(clock)
	if isResting or clock < Tune.Beats.Over then return end
	isResting = true
	Pour.Rest()
	Air.Rest()
end

-- The platform stood on at (x, z), nil where there is none.
function Engine.PlatformAt(x: number, z: number): BasePart?
	return Platforms.PartAt(x, z)
end

-- What stands at (x, z), and whether it is lava (its crust with it).
function Engine.Under(x: number, z: number): (number?, boolean)
	local laid = field
	if not laid or not folder then return nil, false end
	local stood = Platforms.TopAt(x, z)
	if stood then return stood, false end
	local lava = Tide.LavaAt(x, z) or coreField.LavaAt(laid, x, z, clock) or Flood.TopAt(x, z, clock)
	if lava then return lava, true end
	return coreField.TopAt(laid, x, z, clock), false
end

-- How high the lava, its crust or its broken steps stand at (x, z) now, nil where there is none.
function Engine.TopAt(x: number, z: number): number?
	local laid = field
	if not laid or not folder then return nil end
	return Tide.TopAt(x, z) or coreField.TopAt(laid, x, z, clock) or Flood.TopAt(x, z, clock)
end

-- What an enemy's warning lies on there, nil for the floor itself: TopAt, but level with the ground over the great pool, which lies deep under its edge.
function Engine.MarkAt(x: number, z: number): number?
	local laid = field
	if not laid or not folder then return nil end
	return Tide.TopAt(x, z) or coreField.MarkAt(laid, x, z, clock) or Flood.TopAt(x, z, clock)
end

-- MarkAt as it is now, for thousands of places asked in one go; nil with no lava there at all.
function Engine.Marks(): ((x: number, z: number) -> number?)?
	local laid = field
	if not laid or not folder then return nil end
	local marks = coreField.Marks(laid, clock)
	local hasTide = Tide.IsOn()
	if not hasTide and not Flood.HasAny() then return marks end
	local now = clock
	local tideAt = if hasTide then Tide.Tops() else nil
	return function(x: number, z: number): number?
		return (if tideAt then tideAt(x, z) else nil) or marks(x, z) or Flood.TopAt(x, z, now)
	end
end

-- A warning is up (TelegraphController.Show's shape, `id` its own) or is over: the lava under it shuts, and opens again.
-- Free where it lies on none.
function Engine.Shade(id: any, kind: number, center: Vector3, yaw: number, size: number, width: number)
	local laid = field
	if not laid or not folder then return end
	warned[id] = true
	Air.IsWarned = true
	Shade.Close(function(x, z)
		return Tide.LavaAt(x, z) or coreField.LavaAt(laid, x, z, clock)
	end, clock, id, kind, center, yaw, size, width)
end

function Engine.Unshade(id: any)
	warned[id] = nil
	Air.IsWarned = next(warned) ~= nil
	Shade.Open(id)
end

-- A warned burst of lava out of whole floor at `at`, blowing in `seconds`: its warning is TelegraphController's own circle over it, as wide.
function Engine.Burst(at: Vector3, seconds: number, radius: number)
	if not folder then return end
	Burst.Show(clock, at, seconds, radius)
	Heard.Burst(at, seconds)
end

-- Level `level` of the Core's flood goes under in `seconds`, told meanwhile: 0 or less for one that lies there already (a late joiner).
function Engine.Flood(level: number, seconds: number)
	if not folder or levels[level] then return end
	levels[level] = clock + seconds
	Heard.Flood(level, seconds)
end

-- The living crystal as it stands, one by one: the middle of each, and what puts it out to grey stone at once, with the light it threw.
export type TLiving = { At: Vector3, Dark: () -> () }
function Engine.Living(): { TLiving }
	local living = {}
	for _, list in { Roots.Living(), Arch.Living() } do
		for _, one in list do
			table.insert(living, {
				At = one.At,
				Dark = function()
					one.Stop()
					Dead.Quench(one.Parts)
					Glow.Out(one.Feet)
				end,
			})
		end
	end
	return living
end

-- All its light to `share` of its own in `seconds`; 1 puts it back. Till then nothing of it moves.
function Engine.Dim(share: number, seconds: number, place: Vector3?)
	local made = folder
	if made and field then Dim.To(made, clock, share, seconds, place) end
end

-- Its light run in to `at`, whole within `reach` studs and `least` of itself past them, now; Dim(1, 0) puts it back.
function Engine.Drain(at: Vector3, reach: number, least: number)
	local made = folder
	if made and field then Dim.Drain(made, at, reach, least) end
end

-- All that glows on it goes out from `at` outward in `seconds`, as it stands.
function Engine.Die(at: Vector3, seconds: number)
	local made = folder
	if not made or not field then return end
	Dim.Clear()
	Bolts.Clear()
	Dead.Strike(clock, made, at, seconds)
end

-- Its last night comes: where the map has a roof, it is open over the core.
function Engine.Night(seconds: number)
	local made, laid = folder, field
	if made and laid then Roof.Open(laid, made, clock, seconds) end
end

-- A giant's tide (Tide): one frame of making it ready ahead, false once it is; then its phase, once a frame; one of its platforms told to go under; and none of it left.
function Engine.TideReady(): boolean
	return folder ~= nil and Tide.Ready()
end

function Engine.Tide(phase: number, seconds: number, boss: number)
	if not folder then return end
	Tide.Set(phase, seconds, boss, clock)
	Heard.Tide(phase, seconds, boss)
end

-- The stones that stand between two giants, handed from the stage that goes to the one that comes, and gone under there.
function Engine.LeaveStones(): any
	return Platforms.Leave()
end

function Engine.TakeStones(left: any)
	if folder then Platforms.Inherit(folder, left, clock) end
end

function Engine.InScene(isOn: boolean)
	Platforms.InScene(isOn)
	Tide.InScene(isOn)
end

function Engine.Rattle(size: number)
	Tide.Rattle(size)
end

-- The level told of now and in how many seconds it goes under: nil while none is.
function Engine.Flooding(): (number?, number)
	for level, at in levels do
		if at > clock then return level, at - clock end
	end
	return nil, 0
end

-- Those that tell that they stay as his tide comes, and in how long it is here.
function Engine.Staying(): ({ any }?, number)
	return Platforms.Staying()
end

-- A giant falls on platform `number`, his weight at `at`: it tips off him and goes under with him, for good.
function Engine.Break(number: number, at: Vector3, late: number)
	Tide.Break(number, at, late)
end

function Engine.Sink(number: number, since: number)
	Tide.Sink(number, since)
end

function Engine.Hush(share: number, seconds: number)
	Heard.Hush(share, seconds)
end

function Engine.Bricks(isOn: boolean, seconds: number)
	Heard.Bricks(isOn, seconds)
end

function Engine.TideEnd(isFallen: boolean?)
	Tide.End(isFallen)
	Heard.TideEnd()
end

-- The flood runs back to the great pool, all of it.
function Engine.Ebb()
	table.clear(levels)
	table.clear(drowned)
	if folder then
		Flood.Ebb(clock)
		Tide.Ebb()
	end
	Heard.Ebb()
end

-- A strip of floor torn out in `seconds` and lava for `lasts`: `long` and `wide` are its halves along and across `yaw` (radians, 0 along +Z).
function Engine.Tear(at: Vector3, yaw: number, long: number, wide: number, seconds: number, lasts: number)
	if folder then Flood.Tear(clock, at, yaw, long, wide, seconds, lasts) end
end

-- No bubble, ember or lamp of the lava's within `radius` of (x, z) while `isOn`: something else lies there (a pool gone
-- to dead crust). What is up there goes at once, the lamp fades. Till the map is cleared; the same circle takes it off.
function Engine.Quiet(x: number, z: number, radius: number, isOn: boolean)
	Air.Quiet(x, z, radius, isOn)
end

-- What is cleared, one by one: what is lit or heard goes first.
local PARTS: { { Clear: () -> () } } = {
	Dim,
	Dead,
	Heard,
	Tide,
	Air,
	Glow,
	Bolts,
	Flow,
	Sky,
	Shade,
	Burst,
	Flood,
	Roots,
	Arch,
	Sight,
	Rim,
	Landmark,
	Lift,
	Plates,
	Topple,
	Roof,
	Sea,
	Gush,
	Swell,
	Ground,
	Pour,
} :: any
-- Seconds of a frame that clearing one for later takes.
local CLEARS = 0.0015

-- The map as it was. isLater, run as a thread: a share of it a frame, and what was drawn is handed back, for its owner to throw away.
function Engine.Clear(isLater: boolean?): Folder?
	local made = folder
	if not made then return nil end
	Bin.Leave(if isLater then made else nil)
	for _, part in unseen or {} do
		part:Destroy()
	end
	unseen = nil
	folder, field = nil, nil
	Pace.Clear()
	table.clear(warned)
	table.clear(levels)
	table.clear(drowned)
	local from = os.clock()
	for _, part in PARTS do
		part.Clear()
		if not isLater or os.clock() - from < CLEARS then continue end
		coroutine.yield()
		from = os.clock()
	end
	MapParts.Release(Tune)
	if isLater then return made end
	made:Destroy()
	return nil
end

-- What it wrote last frame at rest, for its films' numbers.
function Engine.Writes(): number
	return Pour.Writes
end

return Engine
