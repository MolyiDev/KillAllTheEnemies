-- The Crystal Siege's balance (Balance.md section 9): one player's side of it, the swarm their turret's slice raises
-- (packs topping it up to its most, BITE_ROOM of them biting at once) and the wave's crowd in its quarter (one wave's
-- count waiting at the dome as it drops, times CROWD; no other wave opens while it stands, RoundService.HoldWaves:
-- NEXT_WAVE=1 in the environment brings the next in from far off NEXT_WAVE_AT seconds on, as before 2026-12-12),
-- against a gunner who needs its Acquire seconds to put the crosshair on each new body (less for one next to the last:
-- a sweep). The crowd falls to one shot of Siege's gun, the rush to RUSH_SHOTS (held under the crosshair); the turret turns all the way round, so only a body under its
-- muzzles (within AIM_NEAR of its pivot) is out of its reach, as in the game. The other sides are left out: their
-- swarm bites nothing. Reads Siege's own Tune from its file, so it is never out of step; a HELD_*, HEALTH, CROWD_BITE,
-- RUSH_BITE, SIEGE_SECONDS, GUN_PIERCE or GUN_SPLASH in the environment overrides it, to try a value (RUNS=60 for a
-- quick look). Souls are the gunner's kills, which set the prize step (SiegeCore.STEPS).
--   lune run tools/lune/siege.luau "$PWD" [crowd, waves' worth: 1]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local SiegeCore = H.require("ReplicatedStorage/Shared/Core/SiegeCore")

local SIEGE_FILE = "src/Game/Server/Services/EventsService/Kinds/Siege.luau"
local CROWD = tonumber(process.args[2]) or 1
local WAVES = { 6, 12, 20, 30 }
local RUNS = tonumber(process.env.RUNS) or 300
local DT = 0.02
-- Seconds to bring the crosshair onto a new body, by how good the gunner is; nil: nobody on the turret.
local GUNNERS = {
	{ Name = "nobody", Acquire = nil },
	{ Name = "noob", Acquire = 0.55 },
	{ Name = "normal", Acquire = 0.35 },
	{ Name = "pro", Acquire = 0.22 },
}
-- A body within SWEEP studs of the last one shot takes this share of the time (the gun swept onto it).
local SWEEP = 8
local SWEEP_SHARE = 0.45
-- How many of the held side's bodies at the crystal bite at once: its rush rises in about a third of the ring round
-- the plinth (RUSH_ARC of a slice), room for two ranks of bodies two studs wide; the rest wait behind them (the game
-- keeps bodies off each other's width: enemiesUpdate).
local BITE_ROOM = 14
local BODY_HALF = 1
local NEXT_WAVE_AT = if process.env.NEXT_WAVE == "1" then 20 else math.huge
local NEXT_WAVE_FROM = { Min = 80, Max = 150 }

-- Siege's Tune, from its file.
local function readTune(): { [string]: any }
	local source = fs.readFile(SIEGE_FILE)
	local first = string.find(source, "local Tune = table.freeze({", 1, true)
	assert(first, "no Tune in " .. SIEGE_FILE)
	local last = string.find(source, "\n})", first, true)
	local block = "return " .. string.sub(source, first + #"local Tune = ", last + 2)
	local environment = {
		table = table,
		Layout = SiegeCore.Tune,
		NumberRange = {
			new = function(low, high)
				return { Min = low, Max = high or low }
			end,
		},
	}
	return luau.load(block, { debugName = "SiegeTune", environment = environment })()
end

local Tune = table.clone(readTune())
-- Trial values from the environment (HELD_EVERY_FIRST=1 ...), over the file's.
for _, name in
	{
		"HELD_EVERY_FIRST",
		"HELD_EVERY_LAST",
		"HELD_PACK",
		"HELD_MOST_FIRST",
		"HELD_MOST_LAST",
		"HEALTH",
		"CROWD_BITE",
		"RUSH_BITE",
	}
do
	local value = tonumber(process.env[name])
	if value then Tune[name] = value end
end
-- And the turret's gun's (GUN_PIERCE=1 GUN_SPLASH=1.5 ...), over SiegeCore's.
local GUN = table.clone(SiegeCore.GUN)
for field, name in { Pierce = "GUN_PIERCE", SplashRadius = "GUN_SPLASH" } do
	local value = tonumber(process.env[name])
	if value then GUN[field] = value end
end
local Shared = table.clone(SiegeCore.Tune)
Shared.SIEGE_SECONDS = tonumber(process.env.SIEGE_SECONDS) or Shared.SIEGE_SECONDS
-- Where a body stops to bite (the crystal's outline, a body's half and its reach), and where the crowd waits round
-- the dome.
local BITE_AT = Tune.OUTLINE + BODY_HALF + 0.5
local CROWD_AT = { Min = Shared.DOME_RADIUS + 1, Max = Shared.DOME_RADIUS + 16 }

-- Random's NextNumber, on math.random (lune has no Random).
local function newRandom(seed: number)
	math.randomseed(seed)
	return {
		NextNumber = function(_, low: number?, high: number?): number
			local a, b = low or 0, high or 1
			return a + (b - a) * math.random()
		end,
	}
end

local function along(range, share: number): number
	return range.Min + (range.Max - range.Min) * share
end

type TBody = {
	X: number,
	Z: number,
	Radius: number,
	Speed: number,
	Damage: number,
	Cooldown: number,
	-- Seconds from standing at the crystal to the first bite.
	Delay: number,
	IsBlast: boolean,
	IsRush: boolean,
	NextBite: number,
	IsAlive: boolean,
	-- The turret's shots it still takes.
	Hits: number,
}

local function newBody(
	enemyData,
	radius: number,
	angle: number,
	speedScale: number,
	damageScale: number,
	isRush: boolean,
	hits: number?
): TBody
	local attack = enemyData.Attacks and enemyData.Attacks[1]
	return {
		X = math.sin(angle) * radius,
		Z = math.cos(angle) * radius,
		Radius = radius,
		Speed = enemyData.BaseMovementSpeed * speedScale,
		Damage = enemyData.BaseDamage * (if attack then attack.DamageScale or 1 else 1) * damageScale,
		Cooldown = if attack and attack.Cooldown and attack.Cooldown > 0 then attack.Cooldown else 1,
		Delay = if attack then attack.Delay or 0 else 0,
		IsBlast = attack ~= nil and attack.Kind == "Explode",
		IsRush = isRush,
		NextBite = 0,
		IsAlive = true,
		Hits = hits or 1,
	}
end

-- Whether the turret (its pivot GUN_RADIUS out along the slice's middle) can aim at `body`: past its muzzles.
local function isReached(body: TBody): boolean
	local dx, dz = body.X, body.Z - Shared.GUN_RADIUS
	return dx * dx + dz * dz >= Shared.AIM_NEAR * Shared.AIM_NEAR
end

-- A shot of the turret's gun (its pivot GUN_RADIUS out along the slice's middle) killing `target`, the nearest bodies
-- along its line beyond it up to its Pierce, and whatever stands within its splash of each.
local function shot(bodies: { TBody }, target: TBody): number
	local gun = GUN
	local fromX, fromZ = 0, Shared.GUN_RADIUS
	local wayX, wayZ = target.X - fromX, target.Z - fromZ
	local length = math.sqrt(wayX * wayX + wayZ * wayZ)
	wayX, wayZ = wayX / length, wayZ / length
	local behind: { { Body: TBody, Ahead: number } } = {}
	for _, body in bodies do
		if not body.IsAlive or body == target or not isReached(body) then continue end
		local ahead = (body.X - fromX) * wayX + (body.Z - fromZ) * wayZ
		local aside = math.abs((body.X - fromX) * wayZ - (body.Z - fromZ) * wayX)
		if ahead > length and aside <= gun.HitRadius + BODY_HALF then
			table.insert(behind, { Body = body, Ahead = ahead })
		end
	end
	table.sort(behind, function(a, b)
		return a.Ahead < b.Ahead
	end)
	local struck = { target }
	for index = 1, math.min(#behind, gun.Pierce - 1) do
		struck[index + 1] = behind[index].Body
	end

	local splash = gun.SplashRadius or 0
	local kills = 0
	for _, hit in struck do
		hit.Hits -= 1
		if hit.Hits > 0 then continue end
		hit.IsAlive = false
		kills += 1
		if splash <= 0 then continue end
		for _, body in bodies do
			if body.IsAlive and (body.X - hit.X) ^ 2 + (body.Z - hit.Z) ^ 2 <= splash ^ 2 then
				body.IsAlive = false
				kills += 1
			end
		end
	end

	return kills
end

-- One siege on `wave` for a gunner taking `acquire` per body: the crystal's health left (0 to 1), when it broke, the
-- most of its rush standing at once and the gunner's souls.
local function siege(wave: number, acquire: number?, random): (number, number?, number, number)
	local pool = {}
	local weight = RoundCore.GetPool(wave, "Baseplate", DataCore.Enemies.All, pool)
	local _, _, speedScale = RoundCore.GetScales(wave)
	local seconds = Shared.SIEGE_SECONDS
	local health = Tune.HEALTH
	local spread = SiegeCore.HalfArc(Tune.LEAST_TURRETS) * Tune.RUSH_ARC
	local bodies: { TBody } = {}

	-- The crowd in this quarter: the wave the landing drew, waiting round the dome, and the next one later.
	local quarter = math.pi / Tune.LEAST_TURRETS
	local share = math.floor(RoundCore.GetCount(wave, 1) * CROWD / Tune.LEAST_TURRETS + 0.5)
	local function addCrowd(from)
		for _ = 1, share do
			local enemyData = RoundCore.Draw(pool, weight, random:NextNumber())
			local radius = random:NextNumber(from.Min, from.Max)
			table.insert(bodies, newBody(enemyData, radius, random:NextNumber(-quarter, quarter), speedScale, 1, false))
		end
	end
	addCrowd(CROWD_AT)
	local isNextIn = false

	local rushAt = 0
	local mostStanding = 0
	local busyUntil = 0
	local target: TBody? = nil
	local lastX, lastZ = math.huge, math.huge
	local souls = 0
	local now = 0
	while now < seconds do
		local progress = now / seconds
		if not isNextIn and now >= NEXT_WAVE_AT then
			isNextIn = true
			addCrowd(NEXT_WAVE_FROM)
		end
		-- The rush.
		local standing = 0
		for _, body in bodies do
			if body.IsRush and body.IsAlive then
				standing += 1
			end
		end
		mostStanding = math.max(mostStanding, standing)
		if now >= rushAt then
			local most = math.floor(Tune.HELD_MOST_FIRST + (Tune.HELD_MOST_LAST - Tune.HELD_MOST_FIRST) * progress)
			if standing >= most then
				rushAt = now + Tune.RUSH_HOLD
			else
				local radius = random:NextNumber(Tune.RUSH_RADIUS.Min, Tune.RUSH_RADIUS.Max)
				local angle = random:NextNumber(-spread, spread)
				local hits = math.floor(along(Tune.RUSH_SHOTS, progress) + 0.5)
				for _ = 1, math.min(Tune.HELD_PACK, most - standing) do
					local enemyData = RoundCore.Draw(pool, weight, random:NextNumber())
					local body = newBody(
						enemyData,
						radius + random:NextNumber(-Tune.PACK_SPREAD, Tune.PACK_SPREAD),
						angle + random:NextNumber(-Tune.PACK_SPREAD, Tune.PACK_SPREAD) / radius,
						speedScale * along(Tune.RUSH_SPEED, progress),
						along(Tune.RUSH_DAMAGE, progress),
						true,
						hits
					)
					table.insert(bodies, body)
				end
				local every = Tune.HELD_EVERY_FIRST + (Tune.HELD_EVERY_LAST - Tune.HELD_EVERY_FIRST) * progress
				rushAt = now + every * random:NextNumber(0.8, 1.2)
			end
		end

		-- The bodies walk in, and bite once there, BITE_ROOM at a time (the rest wait behind them).
		local biting = 0
		for _, body in bodies do
			if not body.IsAlive then continue end
			if body.Radius <= BITE_AT then
				biting += 1
				if biting > BITE_ROOM then
					body.NextBite = math.max(body.NextBite, now + body.Delay)
					continue
				end
			end
			if body.Radius > BITE_AT then
				local step = math.min(body.Speed * DT, body.Radius - BITE_AT)
				local scale = (body.Radius - step) / body.Radius
				body.Radius -= step
				body.X *= scale
				body.Z *= scale
				body.NextBite = now + body.Delay
			elseif now >= body.NextBite then
				health -= body.Damage * (if body.IsRush then Tune.RUSH_BITE else Tune.CROWD_BITE)
				body.NextBite = now + body.Cooldown
				if body.IsBlast then body.IsAlive = false end
			end
		end
		if health <= 0 then return 0, now, mostStanding, souls end

		-- The gunner: the nearest body still in reach, the crosshair brought onto it, one shot.
		if acquire then
			-- A body that takes more than one shot is held under the crosshair until it falls, a shot a FireInterval.
			if target and now >= busyUntil then
				if target.IsAlive and isReached(target) then
					souls += shot(bodies, target)
				end
				lastX, lastZ = target.X, target.Z
				if target.IsAlive and isReached(target) then
					busyUntil = now + GUN.FireInterval
				else
					target = nil
				end
			end
			if not target then
				local best, bestRadius = nil, math.huge
				for _, body in bodies do
					if body.IsAlive and isReached(body) and body.Radius < bestRadius then
						best, bestRadius = body, body.Radius
					end
				end
				if best then
					target = best
					local gap = math.sqrt((best.X - lastX) ^ 2 + (best.Z - lastZ) ^ 2)
					busyUntil = now + acquire * (if gap <= SWEEP then SWEEP_SHARE else 1)
				end
			end
		end
		now += DT
	end

	return health / Tune.HEALTH, nil, mostStanding, souls
end

print(
	string.format(
		"Crystal Siege, a held side: %d s, crowd x%.1f, rush packs of %d every %.2f -> %.2f s (most %d -> %d), health %d, "
			.. "bites: crowd x%.2f, rush x%.2f",
		Shared.SIEGE_SECONDS,
		CROWD,
		Tune.HELD_PACK,
		Tune.HELD_EVERY_FIRST,
		Tune.HELD_EVERY_LAST,
		Tune.HELD_MOST_FIRST,
		Tune.HELD_MOST_LAST,
		Tune.HEALTH,
		Tune.CROWD_BITE,
		Tune.RUSH_BITE
	)
)
print(
	"(health left: median, worst tenth; rush standing at most, median; souls, median; broken: share of sieges, median "
		.. "second)"
)
for _, wave in WAVES do
	local row = { string.format("wave %2d", wave) }
	for _, gunner in GUNNERS do
		local random = newRandom(wave)
		local lefts, breaks, crowds, souls = {}, {}, {}, {}
		for _ = 1, RUNS do
			local left, brokeAt, standing, killed = siege(wave, gunner.Acquire, random)
			table.insert(lefts, left)
			table.insert(crowds, standing)
			table.insert(souls, killed)
			if brokeAt then table.insert(breaks, brokeAt) end
		end
		table.sort(lefts)
		table.sort(breaks)
		table.sort(crowds)
		table.sort(souls)
		local median = lefts[RUNS // 2]
		local worst = lefts[math.max(RUNS // 10, 1)]
		local broken = #breaks / RUNS
		local cell = string.format(
			"%s %3.0f%% (%3.0f%%) x%d s%d",
			gunner.Name,
			median * 100,
			worst * 100,
			crowds[RUNS // 2],
			souls[RUNS // 2]
		)
		if broken > 0 then
			cell ..= string.format(" broken %3.0f%% at %2.0fs", broken * 100, breaks[#breaks // 2 + 1])
		end
		table.insert(row, cell)
	end
	print(table.concat(row, " | "))
end
