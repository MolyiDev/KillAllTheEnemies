-- The horde's footsteps (Client/Utils/hordeFeet) with no engine: the real module over a made-up crowd, its sounds
-- counted. `lune run tools/lune/hordefeet.luau "$PWD"` after changing it.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local root = process.args[1] or "."
local DT = 1 / 60

local tier = 3
local steps: { { At: any, Scale: number } } = {}
local loops: { [string]: any } = {}
local camera = { Focus = { Position = Vector3.new(0, 3, 0) }, CFrame = { Position = Vector3.new(0, 3, 12.5) } }

local SoundsCore = {
	FindNamed = function(_, name: string)
		return {
			Volume = 1,
			Clone = function()
				local sound = { Name = name, Volume = 1, Plays = 0, IsOn = false }
				function sound:Play()
					self.Plays += 1
					self.IsOn = true
				end
				function sound:Stop()
					self.IsOn = false
				end
				loops[name] = sound
				return sound
			end,
		}
	end,
	PlayWorldNamed = function(group: string, _, at, scale: number?)
		table.insert(steps, { Group = group, At = at, Scale = scale })
	end,
}
local any
any = setmetatable({}, {
	__index = function(_, key)
		if key == "SoundsCore" then return SoundsCore end
		if key == "GraphicsQualityController" then return {
			Tier = function()
				return tier
			end,
		} end
		return any
	end,
})
local emitter = {}

local function load()
	table.clear(loops)
	return luau.load(fs.readFile(`{root}/src/Game/Client/Utils/hordeFeet.luau`), {
		debugName = "hordeFeet",
		environment = {
			game = {
				GetService = function(_, name: string)
					return if name == "Workspace" then { CurrentCamera = camera, Terrain = {} } else any
				end,
			},
			script = any,
			require = function(module)
				return module
			end,
			Vector3 = Vector3,
			Instance = {
				new = function()
					return emitter
				end,
			},
		},
	})()
end

local failures = 0
local function check(name: string, isRight: boolean, said: string)
	if not isRight then
		failures += 1
	end
	print(`{if isRight then "ok  " else "FAIL"} {name}: {said}`)
end

-- `count` mummies walking in a ring from `from` studs out, `seconds` of them; the steps heard and the loops after.
local function run(feet, count: number, from: number, seconds: number, enemyShare: number?, strideOf: any?): number
	local positions, moving = {}, {}
	for id = 1, count do
		local angle = id * 2.399963
		local far = from + (id % 10) * 4
		positions[id] = Vector3.new(math.cos(angle) * far, 0, math.sin(angle) * far)
		moving[id] = true
		feet.Add(id, { AnimationSet = "Mummy" })
	end
	table.clear(steps)
	for _ = 1, math.round(seconds / DT) do
		feet.Step(DT, DT * (enemyShare or 1), positions, moving, strideOf or function()
			return nil
		end)
	end
	return #steps
end

local feet = load()
local heard = run(feet, 150, 6, 10)
check("150 walking", heard / 10 <= 1 / 0.09 and heard > 20, `{heard / 10} steps a second and 2 loops`)
check("dense", loops.Many.Volume > 0.99 and not loops.Few.IsOn, `Many {loops.Many.Volume}, Few on: {loops.Few.IsOn}`)
check("loops once", loops.Many.Plays == 1, `Many started {loops.Many.Plays} times`)

run(feet, 150, 6, 3, 0)
check("held match", #steps == 0 and not loops.Many.IsOn, `{#steps} steps, Many on: {loops.Many.IsOn}`)

camera.CFrame = { Position = Vector3.new(0, 3, 25) }
run(feet, 150, 6, 5)
check("zoomed out twice", math.abs(loops.Many.Volume - 0.5) < 0.01, `Many {loops.Many.Volume}`)
camera.CFrame = { Position = Vector3.new(0, 3, 0.5) }
run(feet, 150, 6, 5)
check("first person", loops.Many.Volume <= 1, `Many {loops.Many.Volume}`)
camera.CFrame = { Position = Vector3.new(0, 3, 12.5) }

tier = 1
-- Seen at the next count.
run(feet, 150, 6, 0.2)
check("Low", run(feet, 150, 6, 5) == 0 and loops.Many.IsOn, `{#steps} steps, the loops on`)
tier = 3
for id = 1, 150 do
	feet.Remove(id)
end
run(feet, 0, 6, 3)
check("all gone", not loops.Many.IsOn and not loops.Few.IsOn and #steps == 0, `{#steps} steps`)

feet = load()
heard = run(feet, 3, 40, 10)
check("three far", heard == 0 and loops.Few.IsOn and loops.Few.Volume < 0.5, `Few {loops.Few.Volume}, {heard} steps`)

-- One body whose clip is read: a step as each foot lands (Mummy: 0.5 and 0.88 of a 1 s clip), none on a clip's jump.
feet = load()
local clock = 0
heard = run(feet, 1, 2, 10, 1, function()
	clock += DT
	return clock % 1
end)
check("on its feet", heard == 20, `{heard} steps in 10 s of a 1 s walk`)
feet = load()
feet.Add(1, { AnimationSet = "Spiderling" })
feet.Step(1, 1, { Vector3.zero }, { true }, function()
	return nil
end)
check("no feet", next(loops) == nil, "a spiderling makes no loop")

-- A giant among 20 mummies, 50 studs off: each of its steps (2 in a 1.7 s stride), in its own sound.
feet = load()
feet.Add(1000, { AnimationSet = "MummyColossus" })
local crowd, walking = { [1000] = Vector3.new(50, 0, 0) }, { [1000] = true }
for id = 1, 20 do
	feet.Add(id, { AnimationSet = "Mummy" })
	crowd[id], walking[id] = Vector3.new(5, 0, id), true
end
table.clear(steps)
for _ = 1, math.round(17 / DT) do
	feet.Step(DT, DT, crowd, walking, function()
		return nil
	end)
end
local own = 0
for _, step in steps do
	if step.Group == "Enemies.StoneColossus" then
		own += 1
	end
end
check("a giant", own >= 19 and own <= 20, `{own} steps of its own in 17 s, {#steps - own} of the horde's`)

-- Five fliers whose clip is seen playing: the nearest two's wings, four beats in each 2.8 s; none while none is seen.
feet = load()
local flock, flying = {}, {}
for id = 1, 5 do
	feet.Add(id, { AnimationSet = "Pterodactyl" })
	flock[id], flying[id] = Vector3.new(4 * id, 0, 0), true
end
local function fly(seconds: number, isSeen: boolean): number
	table.clear(steps)
	local at = 0
	for _ = 1, math.round(seconds / DT) do
		at += DT
		feet.Step(DT, DT, flock, flying, function()
			return if isSeen then at / 2.8 % 1 else nil
		end)
	end
	return #steps
end
heard = fly(15.2, true)
check(
	"wings",
	heard >= 42 and heard <= 45 and steps[1].Group == "Enemies.Pterodactyl",
	`{heard} beats of two in 15.2 s`
)
heard = fly(5, false)
check("wings unseen", heard == 0, `{heard} beats`)

-- A giant behind a flock close by, here before it: the fliers' few places are not its own.
feet = load()
feet.Add(1, { AnimationSet = "MummyColossus" })
flock[1] = Vector3.new(50, 0, 0)
for id = 2, 6 do
	feet.Add(id, { AnimationSet = "Pterodactyl" })
	flock[id], flying[id] = Vector3.new(4 * id, 0, 0), true
end
fly(17, true)
local giant = 0
for _, step in steps do
	if step.Group == "Enemies.StoneColossus" then
		giant += 1
	end
end
check("a giant behind a flock", giant >= 12, `{giant} steps of its own in 17 s`)

-- The cave's miners walk in the horde's loops, their near steps their own; the bent man's are heard apart from it.
feet = load()
local cave, afoot = {}, {}
for id = 1, 12 do
	feet.Add(id, { AnimationSet = if id <= 10 then "InfestedMiner" else "BentMiner" })
	cave[id], afoot[id] = Vector3.new(3 + id, 0, 0), true
end
table.clear(steps)
local walked = 0
for _ = 1, math.round(10 / DT) do
	walked += DT
	feet.Step(DT, DT, cave, afoot, function(id: number)
		return walked / (if id <= 10 then 0.8 else 0.333) % 1
	end)
end
local groups = {}
for _, step in steps do
	groups[step.Group] = (groups[step.Group] or 0) + 1
end
check(
	"miners",
	loops.Few.Plays + loops.Many.Plays > 0
		and not groups.Horde
		and (groups["Enemies.InfestedMiner"] or 0) > 10
		and (groups["Enemies.BentMiner"] or 0) > 50,
	`{groups["Enemies.InfestedMiner"]} miners' steps, {groups["Enemies.BentMiner"]} bent ones', {groups.Horde or 0} of the horde's, in 10 s`
)

-- What a crowd costs a frame here (no --!native, no engine).
feet = load()
local started = os.clock()
run(feet, 255, 6, 20)
print(string.format("255 walking: %.1f us a frame", (os.clock() - started) / (20 / DT) * 1e6))
process.exit(if failures > 0 then 1 else 0)
