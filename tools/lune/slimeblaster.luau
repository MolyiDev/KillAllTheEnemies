-- Headless check of the Slime Blaster on the server (WeaponService's Spells/Blob, SlimeBlasterCore's rule, and the range's
-- rangeBlaster): the real spell on real enemy rows walking in, with what surrounds it stood in (the blow's payment, the
-- shove, the walls). Who sticks, when a body pops, how a chain runs and is held in, a boss, a caster gone, a wall, a new run.
--   lune run tools/lune/slimeblaster.luau "$PWD" [seed]
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local roblox = require("@lune/roblox")
local V3 = roblox.Vector3
local random = H.Random.new(tonumber(process.args[2]) or 5)

local failed, checked = 0, 0
local function check(isTrue: any, what: string)
	checked += 1
	if isTrue then return end
	failed += 1
	print("  FAIL " .. what)
end

local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local Core = H.require("ReplicatedStorage/GlobalShared/Core/SlimeBlasterCore")
local Tune = Core.Tune

local clock = 0
local spats, sticks, pops, dried = {}, {}, {}, {}
local function told(list, make)
	return {
		FireAll = function(...)
			table.insert(list, make(...))
		end,
	}
end
H.Stub("ServerScriptService/GlobalServer/NetworkClasses", {
	Server = {
		SlimeBlaster = {
			Spat = told(spats, function(shooter, count, body, at, after)
				assert(shooter == 7 and body % 1 == 0 and body <= 65535 and after % 1 == 0 and after <= 65535, "Spat")
				assert(at.X == at.X, "a spot that is no number")
				return { At = clock, Count = count, Body = body, After = after }
			end),
			Stuck = told(sticks, function(body, load)
				assert(body > 0 and load >= 1 and load <= 255, "Stuck")
				return { At = clock, Body = body, Load = load }
			end),
			Popped = told(pops, function(shooter, body, at, radius, load, link, fed)
				assert(shooter == 7 and body > 0, `Popped: {shooter} {body}`)
				assert(radius == radius and at.X == at.X and load <= 255 and link <= 255, "Popped")
				for _, each in fed do
					assert(each.Body > 0 and each.After % 1 == 0 and each.After >= 0, "a fed body with no name")
				end
				return { At = clock, Body = body, Load = load, Link = link, Fed = #fed, Radius = radius }
			end),
			Dried = told(dried, function(body)
				return { At = clock, Body = body }
			end),
		},
	},
})
local isWalled = false
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function(origin, offset)
	if not isWalled then return nil, offset.Magnitude end
	return { Position = origin + offset.Unit * 2 }, 2
end)
H.Stub("ServerScriptService/Server/Services/EnemyMovementService", {
	Push = function(list, way, studs)
		assert(way.X == way.X and studs == studs, "a push that is no number")
		if not EnemyWorld:contains(list[1]) then return end
		local at = EnemyWorld:get(list[1], Components.Position)
		EnemyWorld:set(list[1], Components.Position, vector.create(at.x + way.X * studs, at.y, at.z + way.Z * studs))
	end,
})
local kills, dealt, plain = 0, 0, 0
local function deal(list, damage)
	for _, enemy in list do
		if not EnemyWorld:contains(enemy) then continue end
		dealt += damage
		local left = EnemyWorld:get(enemy, Components.CurrentHealth) - damage
		EnemyWorld:set(enemy, Components.CurrentHealth, left)
		if left > 0 then continue end
		kills += 1
		EnemyWorld:delete(enemy)
	end
end
H.Stub("ServerScriptService/Server/Services/EnemiesService", {
	DamageMultiple = function(_, list, damage)
		plain += 1
		deal(list, damage)
		return 0
	end,
})
H.Stub("ServerScriptService/Server/Services/WeaponService/Hit", {
	Multiple = function(_, _, list, damage)
		deal(list, damage)
		return 0
	end,
})
local Blob = H.require("ServerScriptService/Server/Services/WeaponService/Spells/Blob")

local gun = nil
for _, data in DataCore.Weapons.Every do
	if data.Name == "Slime Blaster" then gun = data end
end
assert(gun, "no Slime Blaster in Data/Weapons")

local function newCaster()
	local caster = World:entity()
	World:set(caster, Components.HumanoidRootPart, { Position = V3.new(0, 3, 0) })
	World:set(caster, Components.InstanceId, 7)
	return caster
end
local caster = newCaster()
local basic, boss = nil, nil
for _, data in DataCore.Enemies.All do
	if data.Name == "Basic" or not basic then basic = data end
	if data.Boss and not boss then boss = data end
end

local rows = {}
local nextId = 0
local function stand(x: number, z: number, health: number, data: any?)
	local row = EnemyWorld:entity()
	nextId = nextId % 60000 + 1
	EnemyWorld:set(row, Components.Position, vector.create(x, 0, z))
	EnemyWorld:set(row, Components.Data, data or basic)
	EnemyWorld:set(row, Components.InstanceId, nextId)
	EnemyWorld:set(row, Components.CurrentHealth, health)
	EnemyWorld:set(row, Components.MaxHealth, health)
	EnemyWorld:add(row, Tags.Enemy)
	if data and data.Boss then EnemyWorld:add(row, Tags.Boss) end
	table.insert(rows, row)
	return row, nextId
end
local function clear()
	for _, row in rows do
		if EnemyWorld:contains(row) then EnemyWorld:delete(row) end
	end
	for _, list in { rows, spats, sticks, pops, dried } do
		table.clear(list)
	end
	kills, dealt, plain = 0, 0, 0
	Blob.Clear()
end
local function step(seconds: number, walk: number?, each: (() -> ())?)
	local ends = clock + seconds
	while clock < ends do
		clock += 1 / 60
		TimeCore.GameClock = clock
		EnemiesCore.EnemiesSpatialHash:Reset()
		for _, row in rows do
			if not EnemyWorld:contains(row) then continue end
			local at = EnemyWorld:get(row, Components.Position)
			local away = math.sqrt(at.x * at.x + at.z * at.z)
			if walk and away > 4 then
				local by = math.min(walk / 60, away - 4) / away
				at = vector.create(at.x * (1 - by), 0, at.z * (1 - by))
				EnemyWorld:set(row, Components.Position, at)
			end
			EnemiesCore.EnemiesSpatialHash:AddPoint(row, at)
		end
		if each then each() end
		Blob.Step(clock, 1 / 60)
	end
end
local shots = 0
local function shoot(x: number, z: number)
	shots += 1
	Blob.Cast(caster, gun, V3.new(0, 4.5, 0), V3.new(x, 2.5, z), shots)
end

-- One tough body: three blobs, then a pop after its tremble, and it starts again.
do
	local _, id = stand(0, -20, 1e6)
	step(0.05)
	for index = 1, 3 do
		shoot(0, -20)
		step(gun.FireInterval)
		check(
			#sticks == index and sticks[index].Load == index,
			`blob {index} makes {if sticks[index] then sticks[index].Load else "none"}`
		)
	end
	step(0.6)
	check(#pops == 1 and pops[1].Body == id and pops[1].Load == 3, "the third does not pop it")
	local after = pops[1].At - sticks[3].At
	check(math.abs(after - Tune.TREMBLE) < 0.04, `it trembles {after} s`)
	shoot(0, -20)
	step(0.6)
	check(sticks[4].Load == 1, "it does not start again")
	step(Tune.STAYS + 0.5)
	check(#dried == 1 and #pops == 1, "a lone blob does not dry")
	clear()
end

-- One that dies with a blob on it goes where it fell, and the one beside it is fed.
do
	stand(0, -20, 1)
	local _, beside = stand(3.5, -20, 1e6)
	step(0.05)
	shoot(0, -20)
	step(0.8)
	check(#pops == 1 and pops[1].Load == 1 and pops[1].Fed == 1, "a killed body does not pop onto its neighbour")
	shoot(3.5, -20)
	step(0.6)
	check(sticks[#sticks].Body == beside and sticks[#sticks].Load == 2, "the neighbour was not fed")
	clear()
end

-- A thick crowd that falls to a pop or two: one fed in the middle sets the rest off, each in its own moment, and it ends.
do
	for x = -4, 4 do
		for z = 0, 6 do
			stand(x * 3 + random:NextNumber(-0.6, 0.6), -14 - z * 3 + random:NextNumber(-0.6, 0.6), gun.Damage * 1.2)
		end
	end
	step(0.05)
	for _ = 1, 3 do
		shoot(0, -23)
		step(gun.FireInterval)
	end
	step(6)
	local least, last, links = math.huge, -math.huge, 0
	for _, pop in pops do
		least = math.min(least, pop.At - last)
		last = pop.At
		links = math.max(links, pop.Link)
	end
	print(
		string.format(
			"a crowd of 63, three blobs: %d pops over %.2f s (%.3f s apart at the least), %d links deep, %d killed",
			#pops,
			last - pops[1].At,
			least,
			links,
			kills
		)
	)
	check(#pops >= 6, `a chain of {#pops}`)
	check(least >= Tune.GAP - 0.018, `two pops {least} s apart`)
	check(links <= Tune.LINKS and #pops <= Tune.CHAIN_MOST * 3 + 3, "the chain is not held in")
	check(kills < 63, "three blobs clear the whole crowd")
	check(plain > 0, "the chain's own pops are dealt as shots")
	clear()
end

-- Held into a crowd that walks in: how long the chains are, and nothing out at the end.
do
	for _ = 1, 60 do
		local angle, out = random:NextNumber(-0.9, 0.9), random:NextNumber(18, 48)
		stand(math.sin(angle) * out, -math.cos(angle) * out, gun.Damage * 3.2)
	end
	local nextAt, most, second = clock + 0.1, 0, {}
	step(14, 9, function()
		if clock < nextAt then return end
		nextAt = clock + gun.FireInterval
		local best, bestAway = nil, math.huge
		for _, row in rows do
			if not EnemyWorld:contains(row) then continue end
			local at = EnemyWorld:get(row, Components.Position)
			local away = at.x * at.x + at.z * at.z
			if away < bestAway then
				best, bestAway = at, away
			end
		end
		if best then shoot(best.x, best.z) end
	end)
	for _, pop in pops do
		local key = math.floor(pop.At * 2)
		second[key] = (second[key] or 0) + 1
		most = math.max(most, second[key])
	end
	print(
		string.format(
			"60 walking in, 14 s: %d shots, %d pops, %d killed, %d pops in the busiest half second",
			#spats,
			#pops,
			kills,
			most
		)
	)
	check(kills >= 40, `only {kills} killed`)
	check(most <= math.ceil(0.5 / Tune.GAP) + 1, `{most} pops in half a second`)
	clear()
end

-- A boss takes BOSS_FULL.
do
	local _, id = stand(0, -24, 1e7, boss)
	step(0.05)
	for _ = 1, Tune.BOSS_FULL do
		shoot(0, -24)
		step(gun.FireInterval)
	end
	step(1)
	check(#pops == 1 and pops[1].Body == id and pops[1].Load == Tune.BOSS_FULL, `the boss popped {#pops} times`)
	clear()
end

-- A caster gone deals nothing, a wall takes the blob, a new run leaves nothing.
do
	local row = stand(0, -20, 100)
	step(0.05)
	shoot(0, -20)
	World:delete(caster)
	step(1)
	check(EnemyWorld:get(row, Components.CurrentHealth) == 100, "a caster gone still hurts")
	caster = newCaster()
	clear()

	stand(0, -20, 100)
	step(0.05)
	isWalled = true
	shoot(0, -20)
	step(1)
	check(dealt == 0 and spats[1].Body == 0, "it goes through a wall")
	isWalled = false
	shoot(0, -20)
	Blob.Clear()
	step(1)
	check(dealt == 0, "a new run is hit by the last one's blob")
	clear()
end

-- Pick: the one aimed at, the fed one before it, never a full one.
do
	local function target(x: number, load: number)
		return { At = V3.new(x, 0, -20), Radius = 1, IsBoss = false, Load = load }
	end
	local aim = V3.new(0, 2, -20)
	check(Core.Pick({ target(0, 0), target(4, 0) }, aim) == 1, "it leaves the one aimed at")
	check(Core.Pick({ target(0, 0), target(3.5, 2) }, aim) == 2, "it leaves the one it is feeding")
	check(Core.Pick({ target(0, 3), target(6, 0) }, aim) == 2, "it feeds a full one")
	check(Core.Pick({ target(0, 0), target(9, 2) }, aim) == 1, "it goes for one far off")
	check(Core.Pick({ target(0, 3) }, aim) == nil, "it picks a full one with no other")
end

print(`slimeblaster: {checked - failed} of {checked} right`)
if failed > 0 then process.exit(1) end
