-- The Nest Walker's life on the real crowd (creatures_stage.luau): its eggs ride it, are shot one by one, hatch, and are
-- let go however it ends; its two blows on who stands, who runs out and who runs under.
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
			"(NestWalker :: any).Kept = { walkers = walkers, eggs = eggs, orphans = orphans, flights = flights, popped = popped }\nreturn NestWalker\n"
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
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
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
-- A walker on its feet with its eggs up, `far` from a player who stands still.
local function standing(far: number, scale: number?)
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	local walker = stage.Spawn(Ids.NestWalker, v(far, 0, 0), scale)
	stage.Run(3.3)
	return player, walker
end

print("1. Eggs of its own")
do
	local player, walker = standing(60)
	local eggs = kept.walkers[walker].Eggs
	check(#bodies(Ids.NestEgg) == 4, "four eggs are up")
	check(stage.Enemies.GetCount() == 1, `only its mother counts ({stage.Enemies.GetCount()})`)
	local worst = 0
	stage.Run(2, function()
		local at, yaw = get(walker, "Position"), get(walker, "Yaw")
		for number, egg in eggs do
			local spot = get(egg, "Position")
			if spot then
				local dx, dz = spot.x - at.x, spot.z - at.z
				local ahead = dx * math.sin(yaw) + dz * math.cos(yaw)
				worst = math.max(worst, math.abs(ahead - (if number <= 2 then 2 else -2)))
			end
		end
	end)
	print(string.format("  walking, an egg is at most %.2f studs off its place", worst))
	check(worst < 1.6, "they ride with it")

	-- A gun from the player's head, 24 studs off, at each egg: what it meets first.
	stage.Movement.Lock(walker, get(walker, "Yaw"))
	stage.Run(0.3)
	local missed = 0
	for _, off in { 12, 24, 40 } do
		for turn = 0, 7 do
			local at = get(walker, "Position")
			local head = at + v(math.sin(turn * math.pi / 4) * off, 4.5, math.cos(turn * math.pi / 4) * off)
			local list = GunsCore.NewBodies()
			local who = {}
			local data = get(walker, "Data")
			local yaw = get(walker, "Yaw")
			local forward = v(math.sin(yaw), 0, math.cos(yaw))
			for _, piece in data.AimPieces do
				local middle = at + forward * piece.Ahead
				GunsCore.AddBody(
					list,
					{ X = middle.x, Y = at.y + piece.Bottom, Z = middle.z } :: any,
					piece.Radius,
					piece.Height
				)
				table.insert(who, "walker")
			end
			for number, egg in eggs do
				local spot, shape = get(egg, "Position"), EnemiesCore.AimShape(get(egg, "Data"))
				GunsCore.AddBody(list, { X = spot.x, Y = spot.y, Z = spot.z } :: any, shape.z, shape.y)
				table.insert(who, number)
			end
			-- At the egg nearest them.
			local best, bestAt = 0, math.huge
			for number, egg in eggs do
				local d = vector.magnitude(get(egg, "Position") - head)
				if d < bestAt then
					best, bestAt = number, d
				end
			end
			local aim = get(eggs[best], "Position") + v(0, 1.8, 0)
			local unit = vector.normalize(aim - head)
			local index = 0
			local ok = pcall(function()
				index = GunsCore.CastBodies(
					list,
					{ X = head.x, Y = head.y, Z = head.z } :: any,
					{ X = unit.x, Y = unit.y, Z = unit.z } :: any,
					200,
					0.4,
					-1
				)
			end)
			if not ok or who[index] ~= best then
				missed += 1
			end
		end
	end
	print(string.format("  %d of 24 shots at the nearest egg meet something else first", missed))
	check(missed <= 2, "an egg aimed at is the egg hit")

	stage.Movement.Lock(walker, nil)
	local before = get(walker, "CurrentHealth")
	stage.Enemies.Damage(player.Entity, eggs[2], 1000)
	stage.Run(0.1)
	check(acts(Acts.EggPopped) == 1 and kept.walkers[walker].Gone == 2, "egg 2 pops")
	check(get(walker, "CurrentHealth") == before, "its mother is not hurt by it")
	check(paid == 0 and counted == 0, "an egg pays and counts nothing")
	stage.Enemies.DamageMultiple(player.Entity, { eggs[1], eggs[3], walker }, 1000 / 10)
	stage.Run(0.1)
	check(kept.walkers[walker].Gone == 7, "a blast takes two at once")
	local speed = get(walker, "MovementSpeed")
	stage.Enemies.Damage(player.Entity, eggs[4], 1000)
	stage.Run(0.1)
	check(get(walker, "MovementSpeed") > speed, "with none left it is enraged")
	local share = get(walker, "HitShare")
	check(share == 1.25, `and bared ({share})`)
	stage.Clean()
	stage.Run(0.1)
	checkEmpty("cleared")
end

print("2. Left alone it hatches")
do
	local _, walker = standing(70)
	local times = {}
	local last = 0
	stage.Run(34, function()
		local now = acts(Acts.EggFlung)
		if now > last then table.insert(times, string.format("%.1f", stage.Clock)) end
		last = now
	end)
	local crawlers = bodies(Ids.SkullCrawler)
	print(string.format("  %d crawlers, thrown at %s", #crawlers, table.concat(times, ", ")))
	check(#crawlers == 12, "three an egg")
	for _, crawler in crawlers do
		check(stage.EnemyWorld:has(crawler, stage.Tags.Cursed), "worth nothing")
		check(math.abs(get(crawler, "Position").y) < 7, "down on the floor")
	end
	check(kept.walkers[walker].Gone == 15 and #bodies(Ids.NestEgg) == 0, "every egg is spent")
	stage.Clean()
	stage.Run(0.1)
	checkEmpty("hatched and cleared")
end

print("3. An egg shot as it opens hatches nothing")
do
	local player, walker = standing(70)
	local waited = 0
	while not kept.walkers[walker].Hatching and waited < 10 do
		stage.Run(0.05)
		waited += 0.05
	end
	local number = kept.walkers[walker].Hatching
	stage.Run(0.7)
	stage.Enemies.Damage(player.Entity, kept.walkers[walker].Eggs[number], 1000)
	stage.Run(2)
	check(acts(Acts.EggFlung) == 0, "nothing comes out of it")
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
	check(#bodies(Ids.NestEgg) == 0, `killed at {at}: its eggs go with it`)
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
print("7. Taken round the crowd: under the floor and up elsewhere, its eggs with it")
do
	local player, walker = standing(70)
	stage.Run(0.6)
	stage.Enemies.Damage(player.Entity, kept.walkers[walker].Eggs[3], 1000)
	stage.Run(1.5)
	local egg = kept.walkers[walker].Eggs[1]
	stage.Enemies.Burrow(walker, 1)
	stage.Run(0.5)
	check(stage.Enemies.Damage(player.Entity, egg, 10) == nil, "an egg going under cannot be hurt")
	stage.Run(0.5)
	stage.Enemies.Resurface(walker, v(-40, 0, 0))
	stage.Run(3.5)
	local far = vector.magnitude(get(egg, "Position") - get(walker, "Position"))
	check(far < 13, string.format("they come up with it (%.1f off its feet)", far))
	check(stage.Enemies.Damage(player.Entity, egg, 10) ~= nil, "and can be hurt again")
	check(bit32.btest(kept.walkers[walker].Gone, 4), "the one gone stays gone")
	stage.Clean()
	stage.Run(0.1)
	checkEmpty("cleared")
end
print(`{stage.Checked - stage.Failed} of {stage.Checked} checks hold`)
if stage.Failed > 0 then process.exit(1) end
