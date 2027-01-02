-- Headless check of the special melee weapons on the server (WeaponService's Spells/Special and the range's rangeSpecials): the
-- real spell and every rule on real enemy rows, with what surrounds it stood in (the blow's payment, the walk, the walls).
--   lune run tools/lune/specials_server.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local roblox = require("@lune/roblox")
local V3, CF = roblox.Vector3, roblox.CFrame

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
local MeleeRules = H.require("ReplicatedStorage/GlobalShared/Core/MeleeRules")

local told, hits, damageDealt, kills = {}, 0, 0, 0
local isWalled = false
local network = {
	Server = {
		SpecialMelee = {
			Told = {
				FireAll = function(id, code, value)
					assert(id == 7 and code % 1 == 0 and code >= 0 and code <= 255, "a code no u8 holds")
					assert(value % 1 == 0 and value >= 0 and value <= 65535, `a value no u16 holds: {value}`)
					told[#told + 1] = value
				end,
			},
		},
	},
}
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", network)
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function()
	if not isWalled then return nil, 0 end
	return {}, 1
end)
H.Stub("ServerScriptService/GlobalServer/Utils/strikeStand", function(root, way)
	return root.Position - V3.new(0, 3, 0), way, root.Position + V3.new(0, 1.5, 0)
end)
H.Stub("ServerScriptService/Server/Services/EnemyMovementService", {
	Push = function(list, way, studs)
		assert(way.X == way.X and studs == studs, "a push that is no number")
		local at = EnemyWorld:get(list[1], Components.Position)
		EnemyWorld:set(list[1], Components.Position, vector.create(at.x + way.X * studs, at.y, at.z + way.Z * studs))
	end,
	Toss = function() end,
})
H.Stub("ServerScriptService/Server/Services/WeaponService/Hit", {
	Multiple = function(_, _, list, damage)
		for _, enemy in list do
			hits += 1
			damageDealt += damage
			local left = EnemyWorld:get(enemy, Components.CurrentHealth) - damage
			EnemyWorld:set(enemy, Components.CurrentHealth, left)
			if left > 0 then continue end
			kills += 1
			EnemyWorld:delete(enemy)
		end
	end,
})
local Special = H.require("ServerScriptService/Server/Services/WeaponService/Spells/Special")

local holderRoot = { Position = V3.new(0, 3, 0), AssemblyLinearVelocity = V3.new(0, 0, -12), CFrame = CF.new(0, 3, 0) }
local caster = World:entity()
World:set(caster, Components.HumanoidRootPart, holderRoot)
World:set(caster, Components.InstanceId, 7)

local basic = nil
for _, data in DataCore.Enemies.Every or DataCore.Enemies.All or {} do
	if data.Name == "Basic" or not basic then basic = data end
end
local rows = {}
local function crowd(health: number)
	for _, row in rows do
		if EnemyWorld:contains(row) then EnemyWorld:delete(row) end
	end
	table.clear(rows)
	for x = -3, 3 do
		for z = 0, 5 do
			local row = EnemyWorld:entity()
			EnemyWorld:set(row, Components.Position, vector.create(x * 2.6, 0, -3 - z * 2.8))
			EnemyWorld:set(row, Components.Data, basic)
			EnemyWorld:set(row, Components.CurrentHealth, health)
			EnemyWorld:set(row, Components.MaxHealth, health)
			EnemyWorld:add(row, Tags.Enemy)
			rows[#rows + 1] = row
		end
	end
end
local function index()
	EnemiesCore.EnemiesSpatialHash:Reset()
	for _, row in rows do
		if not EnemyWorld:contains(row) then continue end
		local at = EnemyWorld:get(row, Components.Position)
		-- They walk in, as the match's do, to an arm's length.
		local away = math.sqrt(at.x * at.x + at.z * at.z)
		if away > 3.5 then
			local step = math.min(10 / 60, away - 3.5)
			at = vector.create(at.x - at.x / away * step, at.y, at.z - at.z / away * step)
			EnemyWorld:set(row, Components.Position, at)
		end
		EnemiesCore.EnemiesSpatialHash:AddPoint(row, at)
	end
end

local clock = 0
local function fight(gun, seconds: number, isCheat: boolean?)
	table.clear(told)
	hits, damageDealt, kills = 0, 0, 0
	local rule = MeleeRules.Of(gun)
	local count, nextAt, big = 0, clock, 0
	local until_ = clock + seconds
	while clock < until_ do
		clock += 1 / 60
		TimeCore.GameClock = clock
		index()
		if clock >= nextAt then
			count += 1
			nextAt = clock + math.max(gun.FireInterval, if rule.Wait then rule.Wait(gun) else 0)
			local asks = isCheat or (rule.Asks ~= nil and rule.Asks(gun, told[#told] or 0))
			if asks then
				big += 1
			end
			Special.Cast(caster, gun, V3.new(0, 4, 0), V3.new(0, 3, -20), count, asks)
		end
		Special.Step(clock, 1 / 60)
	end
	return count, big
end

for _, name in
	{ "Yo-Yo", "Boxing Gloves", "Frying Pan", "Katana", "Vacuum", "Lawn Mower", "Jackhammer", "Scythe", "Dragon Claw" }
do
	local gun = nil
	for _, data in DataCore.Weapons.Every do
		if data.Name == name then gun = data end
	end
	check(gun, `{name} is not in Data/Weapons`)
	if not gun then continue end
	check(gun.Spell == "Special" and gun.Hold == "Special", `{name} is not a "Special"`)
	check(gun.Enabled == true, `{name} is off`)

	Special.Clear()
	crowd(gun.Damage * 2.5)
	local shots, big = fight(gun, 6)
	print(
		string.format(
			"%-14s %3d shots (%d big), %4d hits, %3d kills of 42, told %d times, %.0f damage",
			name,
			shots,
			big,
			hits,
			kills,
			#told,
			damageDealt
		)
	)
	check(hits > 0 and kills > 0, `{name} hit {hits}, killed {kills}`)

	isWalled = true
	Special.Clear()
	crowd(1e9)
	fight(gun, 1.5)
	check(hits == 0, `{name} hits {hits} through a wall`)
	isWalled = false

	-- A client that asks for the big move every time gets it no oftener than one that waits for it.
	if MeleeRules.Of(gun).Asks then
		Special.Clear()
		crowd(1e9)
		fight(gun, 8)
		local honest = damageDealt
		Special.Clear()
		crowd(1e9)
		fight(gun, 8, true)
		check(damageDealt <= honest * 1.12, `{name}: asking always deals {damageDealt} against {honest}`)
	end
end

-- The Dragon Claw: whoever its claw flies through is cut once, a boss by its three edges; what is beside, behind or past its
-- reach is not touched; on the 6th the X cuts first and then the giant's furrows take everybody in front once.
do
	local claw = MeleeRules.Of({ ModelName = "DragonClaw" } :: any)
	local gun = nil
	for _, data in DataCore.Weapons.Every do
		if data.Name == "Dragon Claw" then gun = data end
	end
	local spots = {
		Middle = { 0, -12, 1, false, 1, 2 },
		Side = { -6, -20, 1, false, 1, 2 },
		Near = { 3, -4, 1, false, 1, 2 },
		Wide = { 13, -10, 1, false, 0, 1 },
		Behind = { 0, 6, 1, false, 0, 0 },
		Far = { 0, -40, 1, false, 0, 0 },
		Boss = { -7.5, -24, 3, true, 3, 4 },
	}
	for index, kind in { "Left", "Giant" } do
		local taken: { [string]: number } = {}
		local seen = {}
		for name, spot in spots do
			local feet = V3.new(spot[1], 0, spot[2])
			seen[name] =
				{ Id = name, Feet = feet, Chest = feet, Radius = spot[3], Health = 1, MaxHealth = 1, IsBoss = spot[4] }
		end
		local field = { Now = 0, Dt = 1 / 60, Feet = V3.zero, Way = V3.new(0, 0, -1), Speed = 0 }
		function field.Near(at, radius)
			local list = {}
			for _, body in seen do
				if (body.Feet - at).Magnitude <= radius + body.Radius then table.insert(list, body) end
			end
			return list
		end
		function field.Find(id)
			return seen[id]
		end
		function field.Deal(ids)
			for _, id in ids do
				taken[id] = (taken[id] or 0) + 1
			end
		end
		function field.Push() end
		function field.Hop() end
		function field.Tell() end
		local state = claw.New(gun)
		claw.Cast(state, field, gun, { Count = 1, Kind = kind, Aim = V3.zero, IsAsked = false })
		for _ = 1, 90 do
			field.Now += 1 / 60
			claw.Step(state, field, gun)
		end
		for name, spot in spots do
			local wants = spot[4 + index]
			check(
				(taken[name] or 0) == wants,
				`Dragon Claw {kind}: {name} is cut {taken[name] or 0} times, not {wants}`
			)
		end
	end
end

-- A holder who leaves in the middle of a swing.
World:delete(caster)
Special.Step(clock + 0.1, 1 / 60)
check(true, "")
print(`specials on the server: {checked - failed} of {checked} checks`)
if failed > 0 then process.exit(1) end
