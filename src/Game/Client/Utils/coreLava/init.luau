-- A map after wave 20, on this client: the eruption that turns it (about nine seconds: the quiet as the crystals go out,
-- the blows from under, the floor cracking open, the lava breaking out and running along the cracks, the light going over),
-- what stays of it, calm and nearly free, and the stages it comes to after that. All of it is told by the map's field (coreField) and one clock, so a player
-- who comes in late is stood in it as it is by then. Drawn only: the floor under it stays the server's.
--   Each stage is an Engine of its own; the next is built a few pieces a frame while the last stands, and takes its place in one. Shared by them: Images,
--   Rims (how each map's lava ends, written by rim/layout.py), Light the map's light, MapParts what they take of the map, Pieces what is thrown.
--   Films: Assets/effects/core/lava/film.sh.
local Images = require(script.Images)
local Light = require(script.Light)
local MapParts = require(script.MapParts)
local pieces = require(script.Pieces)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)

local coreLava = {}

-- Told of its coming this soon, a stage is built a few pieces a frame.
local SPREAD = 0.3
-- The last stage: everything dead.
local LAST = 5

type TFeel = (at: Vector3, shake: number, seconds: number, punch: number?) -> ()
type TEngine = { Module: ModuleScript, Made: any, Stage: number, Map: string }

local standing: TEngine? = nil
local isInScene = false
-- The one being built behind it.
local coming: TEngine? = nil
local feel: TFeel = function() end
local blues: { any } = {}
-- The stage before, being cleared a share a frame; and what it drew, being thrown away: so many parts a frame, for so many seconds of it at most (a phone's
-- take some twenty times a PC's).
local going: { thread } = {}
local SWEPT, SWEEPS = 90, 0.0015
local swept: { Folder } = {}
local outAt: { [string]: true } = {}
local darkAt: { [string]: true } = {}

-- Its pictures, to be set to local files by the films.
coreLava.Tune = { IMAGES = Images }

-- The next stage's Engine, its modules loaded one a frame before it is asked for (Prepare), and those still to load.
local spare: ModuleScript? = nil
local unread: { Instance } = {}

local function newModule(): ModuleScript
	local module = script.Engine:Clone()
	module.Name = "Stage"
	module.Parent = script
	return module
end

-- One step toward the next stage's Engine standing ready: false once it does. Loaded as it was needed, its modules were most of
-- the longest frame of a stage's coming.
function coreLava.Prepare(): boolean
	local module = spare
	if not module then
		module = newModule()
		spare, unread = module, module:GetChildren()
		return true
	end
	local part = table.remove(unread)
	if not part then return false end
	(require :: any)(part)
	return true
end

local function newEngine(mapName: string, stage: number): TEngine
	local module = spare or newModule()
	spare = nil
	local made = (require :: any)(module)
	made.Hook(feel, blues)
	return { Module = module, Made = made, Stage = stage, Map = mapName }
end

-- One share more of the first that is going: false once none is.
local function goOn(): boolean
	local thread = going[1]
	if not thread then return false end
	local isFine, problem = coroutine.resume(thread)
	if coroutine.status(thread) == "dead" then table.remove(going, 1) end
	if not isFine then error(debug.traceback(thread, tostring(problem))) end
	return true
end

-- isLater: a share of it a frame, and what it drew a few parts a frame (sweep).
local function drop(engine: TEngine?, isLater: boolean?)
	if not engine then return end
	if not isLater then
		engine.Made.Clear()
		engine.Module:Destroy()
		return
	end
	local function go()
		local made = engine.Made.Clear(true)
		if made then table.insert(swept, made) end
		engine.Module:Destroy()
	end
	table.insert(going, coroutine.create(go))
end

local function sweep()
	if goOn() then return end
	local made = swept[1]
	if not made then return end
	local parts = made:GetChildren()
	local from, count = os.clock(), 0
	for _, part in parts do
		if count >= SWEPT or os.clock() - from > SWEEPS then break end
		part:Destroy()
		count += 1
	end
	if #parts > count then return end
	made:Destroy()
	table.remove(swept, 1)
end

local function clear()
	drop(coming)
	drop(standing)
	coming, standing = nil, nil
	MapParts.Forget()
	Light.Clear()
	local isGoing = goOn()
	while isGoing do
		isGoing = goOn()
	end
	for _, made in swept do
		made:Destroy()
	end
	table.clear(swept)
end

-- What the view does at a blow (where, shake, seconds, lens punch), and the map's own crystals to put out (Engine.Roots's TBlue): its owner's.
function coreLava.Hook(onFeel: TFeel, blue: { any })
	-- Handed over anew for each stage: one a stage before put out is not put out twice.
	for _, row in blues do
		if row.IsOut then outAt[tostring(row.At)] = true end
		if row.IsDark then darkAt[tostring(row.At)] = true end
	end
	for _, row in blue do
		row.IsOut = row.IsOut or outAt[tostring(row.At)]
		row.IsDark = row.IsDark or darkAt[tostring(row.At)]
	end
	feel, blues = onFeel, blue
	if standing then standing.Made.Hook(feel, blues) end
end

-- `mapName` as it comes to `stage` (1, the eruption, when left out), `since` seconds after that began; `raw` is that stage's field. Called again for the
-- next stage while this one stands.
function coreLava.Start(mapName: string, raw: { [string]: any }, since: number, stage: number?)
	local of = stage or 1
	drop(coming)
	coming = nil
	local last = standing
	-- It died before this client's eyes (Die).
	if last and of == LAST and last.Stage == LAST and last.Map == mapName then return end
	local isSoon = since < SPREAD
	if last and (of <= last.Stage or last.Map ~= mapName) then
		clear()
		last = nil
	end
	local engine = newEngine(mapName, of)
	if last and isSoon then
		coming = engine
		engine.Made.Build(mapName, raw, since, of, last.Made.Leave(mapName), true)
		return
	end
	engine.Made.Build(mapName, raw, since, of, nil, isSoon)
	drop(last)
	standing = engine
	engine.Made.InScene(isInScene)
	if not isSoon then engine.Made.Show() end
	Light.Start(mapName, engine.Made.Clock(), of, engine.Made.Tune)
end

function coreLava.IsOn(): boolean
	return standing ~= nil
end

-- Once a frame, `dt` seconds of the match on at `scale` of real time. Whoever else draws with meteorFx steps it.
function coreLava.Step(dt: number, scale: number)
	thrownPieces.Step(pieces, scale)
	local next = coming
	sweep()
	if next and not next.Made.Go(dt) and not next.Made.Reveal(dt) then
		-- It is whole: it takes the last one's place, in this frame.
		local last = standing
		coming, standing = nil, next
		next.Made.InScene(isInScene)
		next.Made.Show()
		if last then next.Made.TakeStones(last.Made.LeaveStones()) end
		drop(last, true)
		Light.Start(next.Map, next.Made.Clock(), next.Stage, next.Made.Tune)
	end
	local now = standing
	if not now then return end
	local engine = now.Made
	-- The first is built where there is nothing yet: only the light moves till it is whole.
	if not engine.Go(dt) then
		engine.Show()
		engine.Step(dt, scale)
	end
	Light.Step(engine.Clock())
end

-- The platform stood on at (x, z), nil where there is none.
function coreLava.PlatformAt(x: number, z: number): BasePart?
	return if standing then standing.Made.PlatformAt(x, z) else nil
end

-- How high what a body comes down on stands at (x, z), and whether that is the lava itself; nil with nothing laid there.
function coreLava.Under(x: number, z: number): (number?, boolean)
	if not standing then return nil, false end
	return standing.Made.Under(x, z)
end

-- How high the lava, its crust or its broken steps stand at (x, z) now, nil where there is none.
function coreLava.TopAt(x: number, z: number): number?
	return if standing then standing.Made.TopAt(x, z) else nil
end

-- What an enemy's warning lies on there, nil for the floor itself: TopAt, but level with the ground over the great pool, which lies deep under its edge.
function coreLava.MarkAt(x: number, z: number): number?
	return if standing then standing.Made.MarkAt(x, z) else nil
end

-- MarkAt as it is now, for thousands of places asked in one go; nil with no lava on the map.
function coreLava.Marks(): ((x: number, z: number) -> number?)?
	return if standing then standing.Made.Marks() else nil
end

-- A warning is up (TelegraphController.Show's shape, `id` its own) or is over: the lava under it shuts, and opens again.
-- Free where it lies on none.
function coreLava.Shade(id: any, kind: number, center: Vector3, yaw: number, size: number, width: number)
	if standing then standing.Made.Shade(id, kind, center, yaw, size, width) end
end

function coreLava.Unshade(id: any)
	if standing then standing.Made.Unshade(id) end
end

-- A warned burst of lava out of whole floor at `at`, blowing in `seconds`: its warning is TelegraphController's own circle over it, as wide.
function coreLava.Burst(at: Vector3, seconds: number, radius: number)
	if standing then standing.Made.Burst(at, seconds, radius) end
end

-- Level `level` of the Core's flood goes under in `seconds`, told meanwhile: 0 or less for one that lies there already (a late joiner). Past
-- DeepCore.FLOODS, all of the map.
function coreLava.Flood(level: number, seconds: number)
	if standing then standing.Made.Flood(level, seconds) end
end

-- The level told of now and in how many seconds it goes under: nil while none is.
function coreLava.Flooding(): (number?, number)
	if not standing then return nil, 0 end
	return standing.Made.Flooding()
end

-- The living crystal as it stands: the middle of each, and what puts that one out to grey stone at once, with the light it threw (the Core's end, before Die).
function coreLava.Living(): { { At: Vector3, Dark: () -> () } }
	return if standing then standing.Made.Living() else {}
end

-- All the light of the lava and of the map to `share` of its own in `seconds`, what is nearest `place` first, 1 to put it
-- back as it was: the black before a burst. Till it is back nothing of the stage moves, so it is for a moment only.
function coreLava.Dim(share: number, seconds: number, place: Vector3?)
	if standing then standing.Made.Dim(share, seconds, place) end
end

-- The light of the lava run in to `at`: whole within `reach` studs of it, `least` of itself past them. A scene's, told each frame; Dim(1, 0) puts it back.
function coreLava.Drain(at: Vector3, reach: number, least: number)
	if standing then standing.Made.Drain(at, reach, least) end
end

-- The Core's end: the map's lava and living crystal go out from `at` outward, dark in `seconds` (no glow, lamp, ember or bubble after), and with them what they
-- lit. The stage is the last one from here on: Start for it does nothing on this client.
function coreLava.Die(at: Vector3, seconds: number)
	drop(coming)
	coming = nil
	local now = standing
	if not now or now.Stage >= LAST then return end
	now.Stage = LAST
	now.Made.Die(at, seconds)
	Light.Go(now.Map, now.Made.Clock(), seconds, true)
end

-- And the sky over it turns to its last night in `seconds`.
function coreLava.Night(seconds: number)
	local now = standing
	if not now then return end
	now.Made.Night(seconds)
	Light.Go(now.Map, now.Made.Clock(), seconds, false)
end

-- The flood runs back to the great pool, all of it.
function coreLava.Ebb()
	if standing then standing.Made.Ebb() end
end

-- A giant's tide (coreTide): one step of making its pieces ready, a wave or more ahead, false once they are; its phase and the seconds of it, once a frame while there is one; its
-- platform `number` told to go under, `since` seconds ago; and none of it left, at once (isFallen: it ran back to its end, and the platforms that came with that stay till the next).
function coreLava.TideReady(): boolean
	return standing ~= nil and standing.Made.TideReady()
end

function coreLava.Tide(phase: number, seconds: number, boss: number)
	if standing then standing.Made.Tide(phase, seconds, boss) end
end

-- The platforms that stay as his tide comes, those that touch as one ({ Slabs, At, Reach }), and in how long it is here: nil while none has to be told.
function coreLava.Staying(): ({ any }?, number)
	if not standing then return nil, 0 end
	return standing.Made.Staying()
end

-- A scene is up, or over: while it is, no platform shows that it is safe to stand on.
function coreLava.InScene(isOn: boolean)
	isInScene = isOn
	if standing then standing.Made.InScene(isOn) end
end

-- Something heavy came down near the platforms, `size` 1 a whole blow: they rock.
function coreLava.Rattle(size: number)
	if standing then standing.Made.Rattle(size) end
end

-- A giant falls on platform `number`, his weight at `at`: it gives `late` seconds from now.
function coreLava.Break(number: number, at: Vector3, late: number)
	if standing then standing.Made.Break(number, at, late) end
end

-- The sound of the lava going back at `share` of itself, there in `seconds` (a scene's).
function coreLava.Hush(share: number, seconds: number)
	if standing then standing.Made.Hush(share, seconds) end
end

-- The loose bricks' own sound stops, or starts again, over `seconds` (a scene's).
function coreLava.Bricks(isOn: boolean, seconds: number)
	if standing then standing.Made.Bricks(isOn, seconds) end
end

function coreLava.Sink(number: number, since: number?)
	if standing then standing.Made.Sink(number, since or 0) end
end

function coreLava.TideEnd(isFallen: boolean?)
	if standing then standing.Made.TideEnd(isFallen) end
end

-- A strip of floor torn out in `seconds` and lava for `lasts`: `long` and `wide` are its halves along and across `yaw` (radians, 0 along +Z).
function coreLava.Tear(at: Vector3, yaw: number, long: number, wide: number, seconds: number, lasts: number)
	if standing then standing.Made.Tear(at, yaw, long, wide, seconds, lasts) end
end

-- No bubble, ember or lamp of the lava's within `radius` of (x, z) while `isOn`: something else lies there (a pool gone
-- to dead crust). What is up there goes at once, the lamp fades. Till the map is cleared; the same circle takes it off.
function coreLava.Quiet(x: number, z: number, radius: number, isOn: boolean)
	if standing then standing.Made.Quiet(x, z, radius, isOn) end
end

-- While `isOn` a scene has the place's light, and the map's stage leaves it alone.
function coreLava.HoldLight(isOn: boolean)
	Light.Hold(isOn)
end

-- The map as it was.
function coreLava.Clear()
	clear()
	blues = {}
	table.clear(outAt)
	table.clear(darkAt)
end

-- What it wrote last frame at rest, for its films' numbers.
function coreLava.Writes(): number
	return if standing then standing.Made.Writes() else 0
end

return coreLava
