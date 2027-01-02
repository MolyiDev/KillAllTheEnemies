-- Headless check of the Drum Sticks (DrumCore, WeaponService's Spells/Drum, the lobby's rangeDrums) on the real modules, with what
-- surrounds them stood in (the blow's payment, the walk, the walls). Which drum each shot strikes and which bar it is, with and
-- without the passive that brings the skull sooner; the rest after it; that a wave hits every body ahead once and nobody behind, the
-- skull everybody all round, SKULL times as hard, a boss BOSS_SCALE times; nothing through a wall, on another floor or after its
-- caster left; and that the range deals what the match does. After changing any of them:
--   lune run tools/lune/drums.luau "$PWD"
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
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local DrumCore = H.require("ReplicatedStorage/GlobalShared/Core/DrumCore")
local Tune = DrumCore.Tune

local gun = nil
for _, data in DataCore.Weapons.Every do
	if data.Name == "Drum Sticks" then gun = table.clone(data) end
end
assert(gun, "the Drum Sticks are not in Data/Weapons")
gun.CritBonus = nil

-- The beats.
local bars = ""
for count = 1, 21 do
	local beat, _, bar = DrumCore.BeatOf(count, gun)
	bars ..= `{bar}{beat} `
	check(DrumCore.Waits(count, gun) == (if beat == 7 then 2 else 1), `shot {count} waits wrong`)
end
check(bars == "11 12 13 14 15 16 17 21 22 23 24 25 26 27 11 12 13 14 15 16 17 ", `the bars run {bars}`)
local sooner = table.clone(gun)
sooner.ChargeShots = 2
local seen = {}
for count = 1, 10 do
	seen[count] = (DrumCore.BeatOf(count, sooner))
end
check(table.concat(seen) == "3456734567", `two sooner: {table.concat(seen)}`)

-- A minute's playing with its shots bunched by the network (each up to `jitter` late, never out of order), as WeaponService takes
-- them: a shot too soon after the last is passed over. Every skull struck has to be dealt as one or lost, never as another drum
-- for long, and a client that says every shot is the skull gets no more of them.
local SLACK = 0.8
local random = H.Random.new(7)
local function overNetwork(jitter: number, isLiar: boolean?, own, isSettled: boolean): (number, number, number)
	local interval = own.FireInterval / 1.45
	local at, last, count, arrived = 0, 0, 0, 0
	local nextAt, server, dueAt = 0, 0, 0
	local wrong, struck, dealt = 0, 0, 0
	while at < 60 do
		count += 1
		local isSkull = DrumCore.Waits(count, own) > 1
		if isSkull then
			struck += 1
		end
		arrived = math.max(at + 0.05 + random:NextNumber() * jitter, last)
		last = arrived
		local says = isLiar or isSkull
		if arrived >= nextAt or (isSettled and says and arrived >= dueAt) then
			server += 1
			if isSettled then server = DrumCore.Settle(server, says, arrived >= dueAt, own) end
			local isDealt = DrumCore.Waits(server, own) > 1
			if isDealt then
				dueAt = arrived + DrumCore.BarSeconds(interval, own) * SLACK
				dealt += 1
			end
			if isDealt ~= isSkull then
				wrong += 1
			end
			nextAt = arrived + interval * DrumCore.Waits(server, own) * SLACK
		end
		at += interval * DrumCore.Waits(count, own)
	end
	return wrong, struck, dealt
end
for _, jitter in { 0, 0.05, 0.1, 0.2, 0.35 } do
	local wrong, struck, dealt = overNetwork(jitter, false, gun, true)
	local before = overNetwork(jitter, false, gun, false)
	print(
		`  up to {jitter} s late: {struck} skulls struck, {dealt} dealt, {wrong} shots that were another drum (unsettled: {before})`
	)
	check(wrong == 0, `{jitter} s late: {wrong} shots dealt as another drum than the skull struck`)
	check(dealt >= struck * (if jitter <= 0.2 then 0.95 else 0.75), `{jitter} s late: {dealt} of {struck} skulls dealt`)
end
local _, struck, lied = overNetwork(0, true, gun, true)
check(lied <= struck / SLACK + 1, `a client that lies gets {lied} skulls for {struck}`)

local damage: { [any]: number }, blows: { [any]: number }, pushed = {}, {}, {}
local isWalled = false
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function()
	if not isWalled then return nil, 0 end
	return {}, 1
end)
H.Stub("ServerScriptService/Server/Services/EnemyMovementService", {
	Push = function(list, way, studs)
		assert(way.X == way.X and studs == studs, "a push that is no number")
		pushed[list[1]] = studs
	end,
})
H.Stub("ServerScriptService/Server/Services/WeaponService/Hit", {
	Multiple = function(_, _, list, each, isCrit)
		for _, enemy in list do
			damage[enemy] = (damage[enemy] or 0) + each / (if isCrit then GunsCore.CritMultiplier(gun) else 1)
			blows[enemy] = (blows[enemy] or 0) + 1
		end
	end,
})
local Drum = H.require("ServerScriptService/Server/Services/WeaponService/Spells/Drum")

local function newCaster()
	local caster = World:entity()
	World:set(caster, Components.HumanoidRootPart, { Position = V3.new(0, 3, 0), CFrame = CF.new(0, 3, 0) })
	return caster
end
local caster = newCaster()
local basic = nil
for _, data in DataCore.Enemies.Every or DataCore.Enemies.All or {} do
	if data.Name == "Basic" or not basic then basic = data end
end
local function enemy(x: number, y: number, z: number)
	local row = EnemyWorld:entity()
	EnemyWorld:set(row, Components.Position, vector.create(x, y, z))
	EnemyWorld:set(row, Components.Data, basic)
	EnemyWorld:add(row, Tags.Enemy)
	EnemiesCore.EnemiesSpatialHash:AddPoint(row, vector.create(x, y, z))
	return row
end
EnemiesCore.EnemiesSpatialHash:Reset()
-- Where each stands: ahead near and far, beside, behind, out of reach, upstairs, and a boss ahead.
local rows = {
	Near = enemy(0, 0, -5),
	Ahead = enemy(3, 0, -20),
	Beside = enemy(20, 0, -1),
	Behind = enemy(0, 0, 12),
	Out = enemy(0, 0, -48),
	Upstairs = enemy(0, 14, -10),
	Boss = enemy(-4, 0, -14),
}
EnemyWorld:add(rows.Boss, Tags.Boss)

local eye = V3.new(0, 3 + GunsCore.Tune.EYE_HEIGHT, 0)
local clock = 10
local function play(count: number, by, leave: number?)
	table.clear(damage)
	table.clear(blows)
	table.clear(pushed)
	TimeCore.GameClock = clock
	Drum.Cast(by, gun, eye, V3.new(0, 2, -30), count)
	for frame = 1, 60 do
		clock += 1 / 60
		TimeCore.GameClock = clock
		if frame == leave then World:delete(by) end
		Drum.Step(clock, 1 / 60)
	end
end
local function near(a: number?, b: number): boolean
	return a ~= nil and math.abs(a - b) < 1e-3
end

for count = 1, 7 do
	play(count, caster)
	local isSkull = count == 7
	local each = gun.Damage * (if isSkull then Tune.SKULL else 1)
	local name = `beat {count}`
	check(near(damage[rows.Near], each) and near(damage[rows.Ahead], each), `{name}: those ahead take {each}`)
	check(near(damage[rows.Boss], each * Tune.BOSS_SCALE), `{name}: the boss takes BOSS_SCALE of it`)
	check((damage[rows.Behind] ~= nil) == isSkull, `{name}: who stands behind`)
	check((damage[rows.Beside] ~= nil) == (isSkull or DrumCore.Wave(count).Half > 80), `{name}: who stands beside`)
	check(not damage[rows.Out] and not damage[rows.Upstairs], `{name}: out of reach, or another floor`)
	for _, times in blows do
		check(times == 1, `{name}: a body struck {times} times by one wave`)
	end
	check(pushed[rows.Near] and pushed[rows.Near] > 0 and not pushed[rows.Boss], `{name}: the shove`)
end
isWalled = true
play(7, caster)
check(next(damage) == nil, "through a wall")
isWalled = false
play(7, newCaster(), 2)
check(next(damage) == nil, "a caster gone still deals")

-- The range deals the same.
H.Replace("ServerScriptService/Server/Utils/rangeDrums", `{process.args[1]}/src/Lobby/Server/Utils/rangeDrums.luau`)
H.Stub("ServerScriptService/Server/Utils/rangeSpecials", {})
local rangeDrums = H.require("ServerScriptService/Server/Utils/rangeDrums")
local clockReal = os.clock
local paid = {}
local dummies = { V3.new(0, 0, -5), V3.new(3, 0, -20), V3.new(20, 0, -1), V3.new(0, 0, 12), V3.new(0, 0, -48) }
rangeDrums.Bind({
	Gather = function()
		return dummies
	end,
	Aim = function()
		return vector.create(3, 5, 1)
	end,
	Health = function()
		return 1, 1
	end,
	Pay = function(_, _, _, _, list)
		for index, each in list do
			paid[index] = (paid[index] or 0) + each
		end
	end,
})
for count = 1, 7 do
	table.clear(paid)
	local start = clockReal()
	rangeDrums.Cast(1, gun, eye, V3.new(0, 2, -30), V3.new(0, 0, -1), count, false)
	for frame = 1, 60 do
		rangeDrums.Step(start + frame / 60)
	end
	local each = gun.Damage * (if count == 7 then Tune.SKULL else 1)
	check(paid[1] == each and paid[2] == each and not paid[5], `range, beat {count}: ahead`)
	check((paid[4] ~= nil) == (count == 7), `range, beat {count}: behind`)
end

print(`drums: {checked} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
