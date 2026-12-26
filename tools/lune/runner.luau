-- How often a whole crowd's blows land on a player who only runs, and what they heal back: the real EnemiesService,
-- EnemyMovementService, EnemyAttacksService and CreaturesService (creatures_stage.luau) on a flat 160-stud arena, every
-- type of a map's family by its SpawnWeight, so a creature's own move counts (swarm.luau reads the melee alone). Run from
-- the repo root:
--   lune run tools/lune/runner.luau "$PWD" [cave|tomb] [wave] [bodies] [dodge|weave|look|circle|stand] [Normal|Hard|Nightmare|Hell]
-- `dodge`: every 0.3 s they turn to the way with the fewest bodies ahead, going by the crowd as it stood 0.3 s before (a
-- person's reaction), and never look at a warning; `weave`: through the crowd, to its far side and back, going round
-- only the bodies within 7 studs of their way (the tester's clip of 2026-12-25); `look`: the same, but out of
-- every warning they have had LOOK (0.4) seconds to see; `circle`: round 30 studs, whatever is there. SPEED (22), SEED (7),
-- KILLS a second (6, the nearest in front within 40 studs, each back on the spawn ring), BURST=25 more every 20 s (an
-- ultimate), HP (180), HEAL a kill (2), HEAL_KILLS: the kills a second that heal (UpgradesCore.LIFESTEAL_KILLS), SECONDS read (30)
-- after 12, ONLY="<Name>": that type alone (no more bodies than its MostAlive). CharacterService's hurt window, regeneration and two blows to a death; no armour, no director. Lune numbers,
-- not Roblox ones.
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local FAMILY = string.upper(process.args[2] or "cave")
local WAVE = tonumber(process.args[3]) or 29
local COUNT = tonumber(process.args[4]) or 150
local MODE = process.args[5] or "dodge"
local DIFFICULTY = process.args[6] or "Normal"
local function env(name: string, default: number): number
	return tonumber(process.env[name]) or default
end
local SPEED, KILLS, BURST = env("SPEED", 22), env("KILLS", 6), env("BURST", 25)
local MAX_HP, HEAL, HEAL_KILLS =
	env("HP", 180),
	env("HEAL", 2),
	env("HEAL_KILLS", H.require("ReplicatedStorage/GlobalShared/Core/UpgradesCore").LIFESTEAL_KILLS)
local SECONDS, WARM = env("SECONDS", 30), 12
local LOOK = env("LOOK", 0.4)
local WALL, KILL_REACH, CIRCLE = 70, 40, 30

-- VARIANT=<file>: a copy of enemiesUpdate run in place of the real one (a before / after).
if process.env.VARIANT then H.Replace("ServerScriptService/Server/Utils/enemiesUpdate", process.env.VARIANT) end
-- REPLACE=<module path under ServerScriptService/Server>=<file>[,...]: the same for any server module.
for path, file in string.gmatch(process.env.REPLACE or "", "([%w/]+)=([^,]+)") do
	H.Replace(`ServerScriptService/Server/{path}`, file)
end
-- DATA=<Enemy file name>=<file>[,...]: a copy of an enemy's data in place of its own.
for name, file in string.gmatch(process.env.DATA or "", "([%w]+)=([^,]+)") do
	H.Replace(`ReplicatedStorage/Data/Enemies/{name}`, file)
end
local stage = require("./creatures_stage")(
	H,
	{ "BentMiner", "BurstTick", "CartCrab", "CrystalEye", "NestWalker", "RockWorm", "WebSpinner" }
)
-- Every warning by who casts it (shown, and the share that lands), and which blows are a swing's: the ones OnSwingLanded
-- deals, the rest a warned attack's (a Guard's charge comes from EnemyMovementService too).
local warned: { [string]: { Shown: number, Near: number, Landed: number } } = {}
local shown = {}
local swings, warnedBlows = 0, 0
local isRead = false
local function rowOf(name: string)
	warned[name] = warned[name] or { Shown = 0, Near = 0, Landed = 0 }
	return warned[name]
end
local CharacterService = H.require("ServerScriptService/Server/Services/CharacterService")
local damage = CharacterService.Damage
CharacterService.Damage = function(character, amount, source)
	local isSwing = debug.info(2, "n") == "OnSwingLanded"
	if isRead and isSwing then
		swings += 1
	end
	if isRead and not isSwing then
		warnedBlows += 1
		local data = source and stage.Get(source, "Data")
		rowOf(if data then data.Name else "gone").Landed += 1
	end
	return damage(character, amount, source)
end
local TelegraphCore = H.require("ReplicatedStorage/Shared/Core/TelegraphCore")
local telegraph = stage.Attacks.Telegraph
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local families = H.require("ReplicatedStorage/Types/Enums/MapFamilies")
local crowdTactics = H.require("ServerScriptService/Server/Utils/crowdTactics")
local rng = H.Random.new(env("SEED", 7))
local healthScale, damageScale, speedScale = RoundCore.GetScales(WAVE)
stage.Movement.SetDifficulty(DIFFICULTY)

local roster, weight = {}, 0
for _, e in DataCore.Enemies.All do
	if e.IsBoss or e.Boss or e.Treasure or e.Maps ~= families[FAMILY] or (e.SpawnWeight or 0) <= 0 then continue end
	if (e.IntroRound or 1) > WAVE then continue end
	if process.env.ONLY and e.Name ~= process.env.ONLY then continue end
	table.insert(roster, e)
	weight += e.SpawnWeight
end
table.sort(roster, function(a, b)
	return a.Id < b.Id
end)

local player = stage.Player(vector.create(if MODE == "circle" then CIRCLE else 0, 0, 0))
local alive, aliveOf = {}, {}
stage.Attacks.Telegraph = function(entity, attack, center, yaw, delay, size, ...)
	local kind, shapeSize, width = TelegraphCore.ShapeOf(attack)
	local now = stage.Clock
	table.insert(shown, {
		Kind = kind,
		Center = center,
		Yaw = yaw,
		Size = size or shapeSize,
		Width = width,
		At = now,
		-- When it may hurt from: a charge's lane is run down from its wind-up's end to its warning's.
		From = now + (if attack.Kind == "Charge" then math.min(attack.Delay, delay) else delay),
		-- A Crystal Eye's beam burns on down its line after it (CrystalEye's BURN).
		OverAt = now + delay + (if stage.Get(entity, "Data").Name == "Crystal Eye" then 0.8 else 0),
	})
	if isRead then
		local row = rowOf(stage.Get(entity, "Data").Name)
		row.Shown += 1
		local away = vector.magnitude(vector.create(center.x - player.Feet.x, 0, center.z - player.Feet.z))
		if away <= SPEED * delay + (size or shapeSize) then
			row.Near += 1
		end
	end
	return telegraph(entity, attack, center, yaw, delay, size, ...)
end

-- A body of the roster on the spawn ring round the player.
local function spawnOne()
	-- What died of itself (a Burst Tick) is no longer among them.
	for entity, data in alive do
		if stage.Get(entity, "Position") then continue end
		alive[entity] = nil
		aliveOf[data.Id] -= 1
	end

	local data
	repeat
		local at = rng:NextNumber() * weight
		for _, e in roster do
			data = e
			at -= e.SpawnWeight
			if at < 0 then break end
		end
	until (aliveOf[data.Id] or 0) < (data.MostAlive or math.huge)
	for _ = 1, 40 do
		local angle, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(60, 85)
		local at = player.Feet + vector.create(math.cos(angle) * r, 0, math.sin(angle) * r)
		if math.abs(at.x) > 76 or math.abs(at.z) > 76 then continue end
		local _, entity = stage.Enemies.Spawn(data.Id, at, healthScale, damageScale, speedScale)
		alive[entity] = data
		aliveOf[data.Id] = (aliveOf[data.Id] or 0) + 1
		return
	end
end

local clock = 0
local hp, hurtUntil, hurtBlow, lastHurt, downUntil = MAX_HP, 0, 0, -math.huge, 0
-- UpgradesService's limit on the kills that heal; one at full health spends none of it.
local healLeft = HEAL_KILLS
local blows, lost, healed, rested, downs, edge, calm = 0, 0, 0, 0, 0, 0, 0
local byName = {}

local function killOne()
	if hp <= 0 then return end
	local face = if vector.magnitude(player.Velocity) > 0.1 then player.Velocity else vector.create(1, 0, 0)
	local best, bestDistance = nil, KILL_REACH
	for entity in alive do
		local at = stage.Get(entity, "Position")
		if not at then continue end
		local way = vector.create(at.x - player.Feet.x, 0, at.z - player.Feet.z)
		local distance = vector.magnitude(way)
		if distance < bestDistance and vector.dot(way, face) > 0 then
			best, bestDistance = entity, distance
		end
	end
	if not best then return end
	aliveOf[alive[best].Id] -= 1
	alive[best] = nil
	stage.Enemies.Remove(best, true)
	local bite = if healLeft >= 1 then math.min(HEAL, MAX_HP - hp) else 0
	if bite <= 0 then return end
	healLeft -= 1
	hp += bite
	if clock > WARM then
		healed += bite
	end
end

-- `weave`: the spot past the thick of the crowd they are crossing to.
local goal = vector.zero
local function pickGoal()
	local sum, count = vector.zero, 0
	for entity in alive do
		local at = stage.Get(entity, "Position")
		if not at or vector.magnitude(at - player.Feet) > 60 then continue end
		sum += at
		count += 1
	end
	local thick = if count > 0 then sum / count else vector.zero
	local through = thick - player.Feet
	local length = vector.magnitude(through)
	local on = if length > 1 then through / length else vector.create(1, 0, 0)
	goal = thick + on * 30
	goal = vector.create(math.clamp(goal.x, -WALL + 5, WALL - 5), 0, math.clamp(goal.z, -WALL + 5, WALL - 5))
end

local way, seenNow, seenBefore = 0, {}, {}
local function pickWay()
	seenBefore, seenNow = seenNow, {}
	for entity in alive do
		local at = stage.Get(entity, "Position")
		if at then table.insert(seenNow, at) end
	end
	local seenWarnings = {}
	for i = #shown, 1, -1 do
		local one = shown[i]
		if stage.Clock > one.OverAt then
			table.remove(shown, i)
		elseif MODE == "look" and stage.Clock >= one.At + LOOK then
			table.insert(seenWarnings, one)
		end
	end
	local isWeaving = MODE ~= "dodge"
	if isWeaving and vector.magnitude(goal - player.Feet) < 8 then pickGoal() end
	local reachSq = if isWeaving then 49 else 400
	local best, bestCost = way, math.huge
	for k = 0, 23 do
		local angle = way + k * math.pi / 12
		local dir = vector.create(math.cos(angle), 0, math.sin(angle))
		local cost = 0.15 * (1 - math.cos(angle - way))
		for _, ahead in { 0.4, 0.9 } do
			local at = player.Feet + dir * SPEED * ahead
			if math.abs(at.x) > WALL or math.abs(at.z) > WALL then
				cost += 100
			end
			if isWeaving then
				cost += vector.magnitude(goal - at) * 0.03
			end
			for _, one in seenWarnings do
				for _, at in { one.From, one.OverAt } do
					local there = player.Feet + dir * SPEED * math.max(at - stage.Clock, 0.15)
					local x, z = TelegraphCore.ToLocal(one.Center, one.Yaw, there)
					if TelegraphCore.Distance(one.Kind, one.Size, one.Width, x, z) < 1 then
						cost += 5
					end
				end
			end
			for _, body in seenBefore do
				local dx, dz = body.x - at.x, body.z - at.z
				local dd = dx * dx + dz * dz
				if dd < reachSq then
					cost += 4 / (dd + 4)
				end
			end
		end
		if cost < bestCost then
			best, bestCost = angle, cost
		end
	end
	way = best
end

-- CharacterService.Damage's window, and what a blow leaves.
local function takeBlows()
	for _, struck in stage.Struck do
		if hp <= 0 then break end
		local isInWindow = clock < hurtUntil
		local taken = if isInWindow then hurtBlow else 0
		if struck.Amount <= taken then continue end
		if not isInWindow then hurtUntil = clock + 0.35 end
		hurtBlow = struck.Amount
		if clock > WARM then
			calm = math.max(calm, clock - math.max(lastHurt, WARM))
			blows += if isInWindow then 0 else 1
			lost += math.min(struck.Amount - taken, hp)
			local data = struck.Source and stage.Get(struck.Source, "Data")
			local name = if data then data.Name else "?"
			byName[name] = (byName[name] or 0) + 1
		end
		lastHurt = clock
		hp = math.max(hp - (struck.Amount - taken), if hp >= MAX_HP then 1 else 0)
		if hp > 0 then continue end
		downUntil = clock + 4
		if clock > WARM then
			downs += 1
		end
	end
	table.clear(stage.Struck)
end

for _ = 1, COUNT do
	spawnOne()
end
local frame, killsOwed = 0, 0
local started = os.clock()
stage.Run(WARM + SECONDS, function()
	local dt = 1 / 60
	frame += 1
	clock = frame * dt
	isRead = clock > WARM
	takeBlows()
	table.clear(stage.Sent)
	if hp <= 0 and clock >= downUntil then hp = MAX_HP end
	if hp > 0 and clock - lastHurt >= 4 then
		local rest = math.min(MAX_HP - hp, 5 * dt)
		hp += rest
		if clock > WARM then
			rested += rest
		end
	end
	if clock > WARM and hp > 0 and hp < MAX_HP * 0.35 then
		edge += dt
	end
	healLeft = math.min(healLeft + HEAL_KILLS * dt, HEAL_KILLS)
	killsOwed += KILLS * dt
	if BURST > 0 and frame % 1200 == 0 then
		killsOwed += BURST
	end
	while killsOwed >= 1 do
		killsOwed -= 1
		killOne()
	end
	if frame % 6 == 0 then
		for _ = stage.Enemies.GetCount() + 1, COUNT do
			spawnOne()
		end
	end
	if MODE == "dodge" or MODE == "weave" or MODE == "look" then
		if frame % (if MODE == "look" then 6 else 18) == 1 then pickWay() end
		player.Velocity = vector.create(math.cos(way), 0, math.sin(way)) * SPEED
	elseif MODE == "circle" then
		local a = clock * SPEED / CIRCLE
		player.Velocity = vector.create(-math.sin(a), 0, math.cos(a)) * SPEED
	end
	-- As RoundService does round a player the crowd is not troubling: the difficulty over theirs (director).
	if frame % 30 == 1 then
		local isCalm = clock - lastHurt > 4
		local tactics = if isCalm and DIFFICULTY == "Normal" then crowdTactics.Hard else crowdTactics[DIFFICULTY]
		stage.Movement.SetTargetTactics(player.Id, tactics)
	end
end)
calm = math.max(calm, clock - math.max(lastHurt, WARM))

local names = {}
for name, count in byName do
	table.insert(names, `{name} {count}`)
end
table.sort(names)
print(
	string.format(
		"%s wave %d x%d %s %s at %g | blows %.2f/s, longest without %.1f s | a minute: lost %.0f, healed %.0f, rested %.0f | downs %.1f/min, under 35%% %.0f%% | %.0f s | %s",
		FAMILY,
		WAVE,
		COUNT,
		MODE,
		DIFFICULTY,
		SPEED,
		blows / SECONDS,
		calm,
		lost / SECONDS * 60,
		healed / SECONDS * 60,
		rested / SECONDS * 60,
		downs / SECONDS * 60,
		edge / SECONDS * 100,
		os.clock() - started,
		table.concat(names, ", ")
	)
)
print(
	string.format(
		"  a minute: %.1f swings landed, %.1f warned attacks landed",
		swings / SECONDS * 60,
		warnedBlows / SECONDS * 60
	)
)
for name, row in warned do
	print(
		string.format(
			"  warned %-18s %5.1f a minute, %5.1f where a run could meet it, %4.1f landed",
			name,
			row.Shown / SECONDS * 60,
			row.Near / SECONDS * 60,
			row.Landed / SECONDS * 60
		)
	)
end
