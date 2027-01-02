-- Headless check that The Core's flood is drawn as the server has it: his ground (stage 4) with his tide up, the levels of the
-- flood one after another to the last (DeepCore.FLOODS + 1: all of the map), by the real files: the server's DeepService/Tide,
-- whose platforms are solid or not; the client's DeepController/Tide; and what draws them, coreLava's Engine with its Tide,
-- Platforms and Flood, whose parts are looked for in the world. Asks at every look that a platform the server lets through is
-- drawn gone and one it stands is drawn standing, over the lava; that who comes in late, told of the flood before the tide, sees
-- the same at once; and the same as he dies, with the last flood on its way or over all of it, down to the end of the fall.
-- Run after changing any of them, a stage 4 field file or DeepCore.FLOODS (LAVA=<folder that holds a coreLava> tries that one
-- in place of src's, for a before and after):
--
--   lune run tools/lune/deepdrawn.luau "$PWD" <map.rbxm>
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
H.Seed = 7
local floorsOf = require("../maps/floors")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local map = floorsOf.Read(process.args[2])
local STAGE, NUMBER = 4, 5
local DT = 1 / 30
local WARNING = 3
-- A platform is this long on its way up or down after the server's word, and its solid is gone from the start of that.
local MOVES = 1.6
local SERVICES = "ServerScriptService/Server/Services/"
local CONTROLLERS = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"
local LAVA = "StarterPlayer/StarterPlayerScripts/Client/Utils/coreLava"

local failed = 0
local said: { [string]: true } = {}
local function check(isOk: any, what: string)
	if isOk or said[what] then return end
	said[what] = true
	failed += 1
	if failed <= 40 then print("  FAIL", what) end
end

-- ============================== The engine

local place = roblox.Instance.new("DataModel")
local world = (place :: any):GetService("Workspace")
local terrain = roblox.Instance.new("Terrain")
terrain.Parent = world
world.CurrentCamera = roblox.Instance.new("Camera")
roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, frames)
	for index, part in parts do
		part.CFrame = frames[index]
	end
end)
-- lune's parts know their CFrame and not their Position.
local function placed(source: string): string
	source = string.gsub(source, "(%f[%w]thing)%.Position", "%1.CFrame.Position")
	source = string.gsub(source, "([%.%s]%a*[pP]art)%.Position", "%1.CFrame.Position")
	return (string.gsub(source, "(%f[%w]plate)%.Position", "%1.CFrame.Position"))
end
for _, name in { "Tide", "Platforms", "Flood", "Pour" } do
	H.Rewrite[`{LAVA}/Engine/{name}`] = placed
end
H.StubService("Workspace", world)
for _, name in
	{
		"Instance",
		"ColorSequence",
		"ColorSequenceKeypoint",
		"NumberSequence",
		"NumberSequenceKeypoint",
		"Region3",
		"Rect",
		"UDim",
		"BrickColor",
		"Faces",
		"PhysicalProperties",
	}
do
	H.Env[name] = (roblox :: any)[name]
end
H.Env.CFrame = setmetatable({
	lookAlong = function(at, way, up)
		return CFrame.lookAt(at, at + way, up or Vector3.yAxis)
	end,
}, { __index = CFrame })

-- What only decorates or belongs to the ground: any call of it does nothing.
local function nothing(more: { [string]: any }?): any
	return setmetatable(more or {}, {
		__index = function()
			return function()
				return nil
			end
		end,
	})
end
for _, name in
	{
		"Air",
		"Arch",
		"Bolts",
		"Burst",
		"Dead",
		"Dim",
		"Flow",
		"Glow",
		"Ground",
		"Gush",
		"Heard",
		"Landmark",
		"Lift",
		"Plates",
		"Rim",
		"Roof",
		"Roots",
		"Sea",
		"Shade",
		"Sight",
		"Sky",
		"Swell",
		"Topple",
	}
do
	H.Stub(
		`{LAVA}/Engine/{name}`,
		nothing(if name == "Air"
			then {
				IsOver = false,
				FloorColor = function()
					return roblox.Color3.fromRGB(90, 70, 60)
				end,
			}
			else nil)
	)
end
H.Stub(`{LAVA}/MapParts`, nothing())
H.Stub(`{LAVA}/Light`, nothing())
H.Stub(
	"StarterPlayer/StarterPlayerScripts/Client/Utils/meteorPieces",
	nothing({
		NewCrystal = function()
			return { Prisms = { { Part = roblox.Instance.new("Part"), Middle = Vector3.zero } } }
		end,
	})
)
H.Stub(
	"StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/fxBudget",
	nothing({
		Share = function()
			return 1
		end,
		Scale = function()
			return 1
		end,
	})
)
local other = process.env.LAVA
if other then
	for _, file in { "Engine/init", "Engine/Flood", "Engine/Tide", "Engine/Platforms" } do
		H.Replace(`{LAVA}/{(string.gsub(file, "/init$", ""))}`, `{other}/coreLava/{file}.luau`)
	end
end

-- ============================== The server

local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end
local arriving, removing = signal(), signal()
local isScene = false
local Round = {
	MapName = map.Name,
	State = "Fighting",
	ERoundState = { Fighting = "Fighting", Resting = "Resting" },
	Due = nil :: number?,
	HoldBossArrival = function() end,
	CapPour = function() end,
}
Round.BossDue = function()
	return Round.Due, false
end
H.StubService("Players", {
	GetPlayers = function()
		return {}
	end,
})
H.Stub(SERVICES .. "BossIntroService", { OnArriving = arriving, OnScene = signal() })
H.Stub(SERVICES .. "CharacterService", nothing())
H.Stub(SERVICES .. "CutsceneService", {
	IsPlaying = function()
		return isScene
	end,
})
H.Stub(SERVICES .. "EnemiesService", { OnEnemyRemoving = removing })
H.Stub(SERVICES .. "RoundService", Round)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", nothing())
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", nothing())

local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local DeepCore = H.require("ReplicatedStorage/Shared/Core/DeepCore")
local MapsCore = H.require("ReplicatedStorage/GlobalShared/Core/MapsCore")
local EDeepActs = H.require("ReplicatedStorage/Types/Enums/EDeepActs")
local coreTide = H.require("ReplicatedStorage/Shared/Utils/coreTide")
DeepCore.Forced = true
local EPhases = coreTide.EPhases
local LAST = DeepCore.FLOODS + 1
local CLIMBS = coreTide.Tune.FLOOD_CLIMBS[map.Name]
ArenaCore.Nav = floorsOf.Of(H, map).Nav

local Server = H.require(SERVICES .. "DeepService/Tide")
local Client = H.require(CONTROLLERS .. "DeepController/Tide")
local Engine = H.require(`{LAVA}/Engine`)
local raw = DeepCore.Raw(map.Name, STAGE)
local course = coreTide.Course(map.Name, STAGE)
local platforms = {}
for _, slab in course do
	if not slab.IsAfter then table.insert(platforms, slab) end
end

-- As DeepService keeps them: the stage's clock and the levels of the flood by it.
local clock = 60
local levels: { [number]: number } = {}
local words: { { Act: number, Number: number, At: any, Seconds: number } } = {}
local function tell(act: number, number: number, at: any, seconds: number)
	table.insert(words, { Act = act, Number = number, At = at, Seconds = seconds })
end
-- What is solid now, and when each platform last changed.
local solid: { [any]: boolean } = {}
local changedAt: { [any]: number } = {}
local now = 0
local function set(slabs: { any }, isSolid: boolean)
	for _, slab in slabs do
		if (solid[slab] == true) == isSolid then continue end
		solid[slab], changedAt[slab] = isSolid, now
	end
end
Server.Bind({
	Tell = tell,
	TellOne = function(_, act, number, at, seconds)
		tell(act, number, at, seconds)
	end,
	Stand = function(slabs)
		set(slabs, true)
	end,
	Drop = function(slabs)
		set(slabs, false)
	end,
	Clock = function()
		return clock
	end,
	LevelAt = function(level)
		return levels[level]
	end,
	Stage = function()
		return STAGE
	end,
	ThrowDry = function() end,
	DryAt = function()
		return nil
	end,
	MovePlates = function() end,
	IsPlateDown = function()
		return false
	end,
	Burst = function() end,
})
local function flood(level: number)
	levels[level] = clock + WARNING
	tell(EDeepActs.Flood, level, Vector3.zero, WARNING)
end
-- DeepService.EndFlood.
local function endFlood()
	Server.Ebb()
	table.clear(levels)
	tell(EDeepActs.Ebb, 0, Vector3.zero, 0)
end

-- ============================== The client: DeepController's own order

local function join(since: number)
	Engine.Clear()
	Client.Set(map.Name, STAGE, NUMBER, EPhases.Gone, 0)
	Engine.Build(map.Name, raw, since, STAGE, nil, false)
	Engine.Show()
end
local function hear()
	for _, word in words do
		if word.Act == EDeepActs.Tide then
			local _, isFallen = Client.Set(map.Name, STAGE, word.Number, word.At.X, word.Seconds)
			if word.At.X == EPhases.Gone then Engine.TideEnd(isFallen) end
		elseif word.Act == EDeepActs.Flood then
			Client.Flood(word.Number, word.Seconds)
			Engine.Flood(word.Number, word.Seconds)
		elseif word.Act == EDeepActs.Ebb then
			Engine.Ebb()
		end
	end
	table.clear(words)
end
local function step()
	now += DT
	clock += DT
	TimeCore.GameClock = now
	Server.Step(DT)
	hear()
	Client.Step(DT)
	local phase, seconds, number = Client.Phase()
	if phase ~= EPhases.Gone then Engine.Tide(phase, seconds, number) end
	Engine.Step(DT, 1)
end

-- ============================== What is drawn

-- The highest of `parts` whose top is over (x, z).
local function topOver(parts: { any }, x: number, z: number): number?
	local best: number? = nil
	for _, part in parts do
		local size, off = part.Size, part.CFrame:PointToObjectSpace(Vector3.new(x, part.CFrame.Y, z))
		if math.abs(off.X) > size.X / 2 or math.abs(off.Z) > size.Z / 2 then continue end
		local top = part.CFrame.Y + size.Y / 2
		if not best or top > best then best = top end
	end
	return best
end
-- Whether a drawn top over (x, z) leans: it shakes and tips as it is told to go under.
local function isLeaning(parts: { any }, x: number, z: number): boolean
	for _, part in parts do
		local size, off = part.Size, part.CFrame:PointToObjectSpace(Vector3.new(x, part.CFrame.Y, z))
		if math.abs(off.X) > size.X / 2 or math.abs(off.Z) > size.Z / 2 then continue end
		if part.CFrame.UpVector.Y < 0.99999 then return true end
	end
	return false
end
local function drawn(): ({ any }, { any })
	local tops, lava = {}, {}
	for _, part in (world:FindFirstChild("CoreLava") :: any):GetChildren() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
		if part.Name == "PlatformTop" then
			table.insert(tops, part)
		elseif string.sub(part.Name, 1, 4) == "Tide" and part.Material.Name == "Neon" then
			table.insert(lava, part)
		end
	end
	return tops, lava
end

local looks = 0
-- isLying: his lava lies, so what is gone is under it.
local function look(when: string): (number, number)
	looks += 1
	local tops, lava = drawn()
	local standing, gone = 0, 0
	for _, slab in platforms do
		if now - (changedAt[slab] or -math.huge) < MOVES then continue end
		local at = slab.Frame.Position
		local rest = at.Y + slab.Size.Y / 2
		local top = topOver(tops, at.X, at.Z)
		local over = topOver(lava, at.X, at.Z)
		-- (One that leans, 4 degrees at most and a little over, has its middle off by as much: only that one is let be further.)
		local most = if isLeaning(tops, at.X, at.Z) then 0.9 else 0.3
		local isDrawn = top ~= nil and math.abs(top - rest) < most and (not over or over < top)
		if solid[slab] then
			standing += 1
			check(
				isDrawn,
				`{when}: platform {slab.Number} (level {slab.Level}) stands and is not drawn: its top {top}, at rest {rest}, the lava {over}`
			)
		else
			gone += 1
			check(
				top == nil or top < rest - 2,
				`{when}: platform {slab.Number} (level {slab.Level}) is gone and still drawn at {top}, at rest {rest}`
			)
		end
	end
	return standing, gone
end
local function run(seconds: number, when: string?)
	local steps = math.ceil(seconds / DT)
	for index = 1, steps do
		step()
		if when and index % 15 == 0 then look(when) end
	end
end
-- How far over the lava's own height at rest it is drawn, the least and the most, by the platforms' places.
local function lavaOver(rests: { [any]: number }): (number, number)
	local _, lava = drawn()
	local least, most = math.huge, -math.huge
	for slab, rest in rests do
		local at = slab.Frame.Position
		local over = (topOver(lava, at.X, at.Z) or -math.huge) - rest
		least, most = math.min(least, over), math.max(most, over)
	end
	return least, most
end

-- ============================== The fight

local giant = { Id = MapsCore.DEEP.Giants[NUMBER] }
local rests: { [any]: number } = {}
-- To his lava lying, from nothing.
local function begin()
	table.clear(levels)
	table.clear(words)
	join(60)
	clock = 60
	Round.Due = NUMBER
	run(coreTide.Tune.TOLD)
	Round.Due = nil
	isScene = true
	arriving:Fire(giant, giant)
	run(coreTide.Length(EPhases.Rise, NUMBER) + 0.2)
	isScene = false
	run(2)
	table.clear(rests)
	local _, lava = drawn()
	for _, slab in platforms do
		rests[slab] = topOver(lava, slab.Frame.Position.X, slab.Frame.Position.Z)
	end
end

print(`{map.Name}: {#platforms} solids of platforms, floods to level {LAST}`)
begin()
local standing = look("as his lava lies")
check(standing == #platforms, `{standing} of {#platforms} stand as his lava lies`)
check(next(rests) ~= nil, "no lava of his is found under the platforms")
print(`  his lava lies: {standing} stand`)
local late = {}
for level = 1, LAST do
	flood(level)
	run(WARNING - 0.5, `level {level} on its way`)
	-- Who comes in as it is told, and who once it lies.
	run(0.7 + MOVES, `level {level} as it comes`)
	local stands, gone = look(`level {level} under`)
	print(`  level {level} under: {stands} stand, {gone} gone on the server`)
	late[level] = { stands, gone }
end
run(5, "the last flood risen")
local least, most = lavaOver(rests)
check(
	math.abs(least - CLIMBS) < 0.05 and math.abs(most - CLIMBS) < 0.05,
	`the last flood: the lava has risen {least} to {most} over where it lay`
)
check(late[LAST][1] == 0, `the last flood leaves {late[LAST][1]} platforms`)
print(string.format("  the last flood is %.1f to %.1f studs over where his lava lay", least, most))

-- Who comes in late, at every level: DeepService.OnPlayerConnected's order, the floods first and the tide after.
local function comeLate(when: string)
	table.clear(words)
	join(clock)
	for level, at in levels do
		tell(EDeepActs.Flood, level, Vector3.zero, at - clock)
	end
	Server.Tell(nil :: any)
	run(DT * 3)
	return look(when)
end
local all = table.clone(levels)
begin()
for level = 1, LAST do
	flood(level)
	run(WARNING / 2)
	comeLate(`come in as level {level} is told`)
	run(WARNING / 2 + 0.2 + MOVES, `come in before level {level}`)
	local stands, gone = comeLate(`come in after level {level}`)
	check(
		stands == late[level][1] and gone == late[level][2],
		`come in after level {level}: {stands} stand, {gone} gone`
	)
	print(`  come in late, level {level} under: {stands} stand, {gone} gone`)
end
run(5)
comeLate("come in with the last flood risen")
least, most = lavaOver(rests)
check(
	math.abs(least - CLIMBS) < 0.05 and math.abs(most - CLIMBS) < 0.05,
	`come in late with the last flood risen: the lava is {least} to {most} over where it lay`
)
check(next(all) ~= nil, "no level was told")

-- ============================== His death

local ebbs = coreTide.Tune.FALLS_AT[NUMBER]
for _, after in { -1, 1, 4, 9 } do
	begin()
	for level = 1, LAST do
		flood(level)
		run(WARNING + (if level == LAST then after else 0.2))
	end
	local when = `he dies {after} s after the last flood`
	removing:Fire(giant, true)
	local was
	_, was = lavaOver(rests)
	local drop = 0
	for index = 1, math.ceil(ebbs / DT) do
		step()
		if index * DT < ebbs - 0.6 then
			local _, high = lavaOver(rests)
			drop, was = math.max(drop, was - high), high
		end
		if index % 15 == 0 then look(when) end
	end
	-- He runs back with it.
	endFlood()
	check(drop < 0.15, `{when}: his lava drops {drop} studs in one frame`)
	run(coreTide.Length(EPhases.Fall, NUMBER) - ebbs - 0.5, `{when}, run back`)
	run(1.5)
	check((Client.Phase()) == EPhases.Gone, `{when}: the tide is not over`)
	local tops = drawn()
	for _, slab in platforms do
		local at = slab.Frame.Position
		local top = topOver(tops, at.X, at.Z)
		check(
			not top or top < at.Y + slab.Size.Y / 2 - 2,
			`{when}: platform {slab.Number} is still drawn after the end`
		)
	end
end
print("  his death with the last flood on its way and over all: looked at to the end")

-- With no tide up (the console's), the last flood is all of the map and not the field's rows of it.
levels = {}
join(60)
Engine.Flood(LAST, 1)
for _ = 1, 9 / DT do
	Engine.Step(DT, 1)
end
local field = DeepCore.Field(map.Name, STAGE)
local missed = 0
for _, row in raw.Flood do
	if not Engine.TopAt(row.x, row.z) then
		missed += 1
	end
end
check(missed == 0 and field ~= nil, `with no tide the last flood leaves {missed} of {#raw.Flood} places of the floor`)

print(if failed == 0 then `{map.Name}: ok, {looks} looks` else `{map.Name}: {failed} FAILED (each once)`)
process.exit(if failed == 0 then 0 else 1)
