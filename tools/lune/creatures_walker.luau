-- The Nest Walker's life on the real crowd (creatures_stage.luau): the eggs it throws, what comes out of them, and that they
-- are let go however it ends; its two blows on who stands, who runs out and who runs under.
--   lune run tools/lune/creatures_walker.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)
H.Seed = 7
-- The kind with its own tables readable, to see that nothing is left in them.
local PATH = "ServerScriptService/Server/Services/CreaturesService/Kinds/NestWalker"
local TEMP = (process.env.TMPDIR or "/tmp") .. "/creatures_walker_kind.luau"
local source = fs.readFile(ROOT .. "/src/Game/Server/Services/CreaturesService/Kinds/NestWalker.luau")
fs.writeFile(
	TEMP,
	(
		string.gsub(
			source,
			"return NestWalker%s*$",
			"(NestWalker :: any).Kept = { walkers = walkers, flights = flights }\nreturn NestWalker\n"
		)
	)
)
H.Replace(PATH, TEMP)
local stage = require("./creatures_stage")(H, { "NestWalker" })
local function isOn()
	return true
end
H.Stub("ReplicatedStorage/GlobalShared/Core/SwitchesCore", { IsOn = isOn, IsHeldOn = isOn, IsEnemyOn = isOn })
local Ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local Acts = H.require("ReplicatedStorage/Types/Enums/ECreatureActs")
local TelegraphCore = H.require("ReplicatedStorage/Shared/Core/TelegraphCore")
local kept = H.require(PATH).Kept
fs.removeFile(TEMP)
local check, get, v = stage.Check, stage.Get, vector.create
local paid, counted = 0, 0
stage.Enemies.OnEnemyDied:Connect(function()
	paid += 1
end)
stage.Enemies.OnEnemyKilled:Connect(function(_, count)
	counted += count
end)

local function hits(player): number
	local count = 0
	for _, hit in stage.Struck do
		if hit.Character == player.Entity then
			count += 1
		end
	end
	return count
end
local function acts(act: number): number
	local count = 0
	for _, sent in stage.Sent do
		if sent.Name == "Acted" and sent.Args[3] == act then
			count += 1
		end
	end
	return count
end
local function checkEmpty(what: string)
	for name, list in kept do
		check(next(list) == nil, `{what}: {name} is empty`)
	end
end
local function bodies(id: number): { any }
	local out = {}
	for entity, dataId in stage.EnemyWorld:query(stage.Components.DataId) do
		if dataId == id then table.insert(out, entity) end
	end
	return out
end
-- A walker on its feet, `far` from a player who stands still.
local function standing(far: number, scale: number?)
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	local walker = stage.Spawn(Ids.NestWalker, v(far, 0, 0), scale)
	stage.Run(3.3)
	return player, walker
end

print("1. It throws its eggs, four in all, three crawlers in each")
do
	local player, walker = standing(70)
	check(stage.Enemies.GetCount() == 1, "it is one body, its eggs none")
	check(get(walker, "HitShare") == nil, "it takes the whole of a blow")
	local thrownAt, opened, last, lastYoung = {}, {}, 0, 0
	stage.Run(36, function()
		local now, young = acts(Acts.EggThrown), acts(Acts.EggFlung)
		if now > last then
			local kept_ = kept.walkers[walker]
			local egg = kept_ and kept_.Egg
			table.insert(thrownAt, stage.Clock)
			if egg then
				local off = vector.magnitude(egg.At - get(walker, "Position"))
				check(off >= 8 and off <= 31, string.format("it lands %.0f studs off, on the floor", off))
			end
		end
		if young > lastYoung and young % 3 == 1 then table.insert(opened, stage.Clock - thrownAt[#thrownAt]) end
		last, lastYoung = now, young
	end)
	local crawlers = bodies(Ids.SkullCrawler)
	print(
		string.format("  %d eggs, open %.2f s after the first is thrown, %d crawlers", #thrownAt, opened[1], #crawlers)
	)
	check(#thrownAt == 4, "four eggs, never more")
	check(#crawlers == 12, "three an egg")
	check(opened[1] > 1.8 and opened[1] < 2, "each opens on time")
	for _, crawler in crawlers do
		check(stage.EnemyWorld:has(crawler, stage.Tags.Cursed), "worth nothing")
		check(math.abs(get(crawler, "Position").y) < 7, "down on the floor, or in a leap of its own")
	end
	stage.Enemies.Kill(player.Entity, walker, 1e6)
	check(paid == 1 and counted == 1, `it pays and counts once ({paid}, {counted})`)
	stage.Clean()
	stage.Run(0.1)
	checkEmpty("cleared")
end

print("2. Nobody near: it keeps them")
do
	stage.Player(v(-90, 0, 0))
	stage.Run(0.3)
	local walker = stage.Spawn(Ids.NestWalker, v(60, 0, 0))
	stage.Run(3.3)
	stage.Movement.Lock(walker, 0)
	stage.Run(6)
	check(acts(Acts.EggThrown) == 0, "none thrown at one 150 studs off")
	stage.Clean()
end

print("3. Killed with an egg out, nothing comes of it")
do
	local player, walker = standing(70)
	local waited = 0
	while not kept.walkers[walker].Egg and waited < 10 do
		stage.Run(0.05)
		waited += 0.05
	end
	stage.Run(1.2)
	stage.Enemies.Kill(player.Entity, walker, 1e6)
	stage.Run(3)
	check(acts(Acts.EggThrown) == 1 and acts(Acts.EggFlung) == 0, "nothing comes out of it")
	stage.Clean()
end

print("4. Killed at every moment")
for _, at in { 0.1, 1.5, 2.8, 4, 6.6, 7.7, 9 } do
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	local walker = stage.Spawn(Ids.NestWalker, v(14, 0, 0))
	stage.Run(at)
	stage.Enemies.Kill(player.Entity, walker, 1e6)
	stage.Run(1.5)
	checkEmpty(`killed at {at}`)
	stage.Clean()
end

print("5. Its blows, in 40 s")
for _, kind in { "still", "dodge", "under" } do
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	local walker = stage.Spawn(Ids.NestWalker, v(16, 0, 0))
	local seen = {}
	stage.Run(40, function(clock)
		-- Its young are another's check.
		for _, crawler in bodies(Ids.SkullCrawler) do
			stage.Enemies.Remove(crawler, true)
		end
		local feet, go = player.Feet, vector.zero
		if kind ~= "still" then
			local best, bestStep = nil, math.huge
			for _, warning in stage.Attacks.GetWarnings() do
				local x, z = TelegraphCore.ToLocal(warning.Center, warning.Yaw, feet)
				if TelegraphCore.Distance(warning.Kind, warning.Size, warning.Width, x, z) > 1 then continue end
				seen[warning] = seen[warning] or clock
				if clock - seen[warning] < 0.35 then continue end
				for i = 0, 15 do
					local way = v(math.sin(i * math.pi / 8), 0, math.cos(i * math.pi / 8))
					for step = 1, 18 do
						local ax, az = TelegraphCore.ToLocal(warning.Center, warning.Yaw, feet + way * step)
						if TelegraphCore.Distance(warning.Kind, warning.Size, warning.Width, ax, az) > 1.5 then
							if step < bestStep then
								best, bestStep = way, step
							end
							break
						end
					end
				end
			end
			if best then
				go = best * 22
			elseif kind == "under" then
				local to = get(walker, "Position") - feet
				if vector.magnitude(to) > 1 then go = vector.normalize(to) * 22 end
			end
		end
		player.Velocity = go
	end)
	local warned = stage.Count("Telegraph")
	print(string.format("  %-6s %d warnings, %d hits", kind, warned, hits(player)))
	if kind == "still" then
		check(hits(player) >= warned - 2 and warned >= 5, "who stands is hit by every one")
	else
		check(hits(player) == 0, kind .. " is never hit")
	end
	stage.Clean()
end

print("6. The crowd walks under it")
do
	local player = stage.Player(v(-30, 0, 0))
	stage.Run(0.3)
	local walker = stage.Spawn(Ids.NestWalker, v(0, 0, 0), 100)
	stage.Run(3)
	stage.Movement.Lock(walker, 0)
	local miners = {}
	for i = 1, 20 do
		table.insert(miners, stage.Spawn(Ids.InfestedMiner, v(18 + i % 4 * 3, 0, i % 5 * 2 - 4)))
	end
	local under = 0
	stage.Run(9, function()
		local n = 0
		for _, miner in miners do
			local at = get(miner, "Position")
			if at and vector.magnitude(at) < 4 then
				n += 1
			end
		end
		under = math.max(under, n)
	end)
	local through = 0
	for _, miner in miners do
		if get(miner, "Position").x < -10 then
			through += 1
		end
	end
	print(string.format("  up to %d under it at once, %d of 20 past it in 9 s", under, through))
	check(through >= 18, "it holds nobody up")
	stage.Clean()
end
print("7. Taken round the crowd: under the floor and up elsewhere, it goes on throwing")
do
	local _, walker = standing(70)
	stage.Run(5)
	local before = acts(Acts.EggThrown)
	check(before == 1, "one is thrown")
	stage.Enemies.Burrow(walker, 1)
	stage.Run(1)
	stage.Enemies.Resurface(walker, v(-40, 0, 0))
	stage.Run(14)
	check(acts(Acts.EggThrown) > before, "and more from where it came up")
	stage.Clean()
	stage.Run(0.1)
	checkEmpty("cleared")
end
print(`{stage.Checked - stage.Failed} of {stage.Checked} checks hold`)
if stage.Failed > 0 then process.exit(1) end
