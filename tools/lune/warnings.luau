-- How the crowd's warned attacks fall on a moving player: the real enemiesUpdate on a flat 240-stud arena, Pterodactyls,
-- Cursed Priests and Stone Colossi round one player for 60 s, each warning kept as EnemyAttacksService keeps
-- them (on the tick's list until it lands) and judged as it lands against where the player is then. Run from the repo
-- root:
--   lune run tools/lune/warnings.luau "$PWD" [Normal|Hard|Nightmare|Hell|none] [line|circle|still|dodge] [run speed]
-- `line`: the player runs straight across the arena and back; `circle`: round a 30-stud circle; `still`: stands;
-- `dodge`: runs the line and, REACTION after a warning shows on them, turns square off their run (each time the other
-- way). Readouts: warnings started, the share that landed on the player, how far from their feet as they showed (each
-- warning's centre: ~0 at the feet, further when aimed ahead), and how many were started over another of their class
-- (enemiesUpdate must never), then the warnings and the share landed by attack. Lune numbers, not Roblox ones.
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
-- VARIANT=<file>: a copy of enemiesUpdate run in place of the real one (a before / after).
if process.env.VARIANT then H.Replace("ServerScriptService/Server/Utils/enemiesUpdate", process.env.VARIANT) end

local DIFFICULTY = process.args[2] or "Normal"
local MODE = process.args[3] or "line"
local RUN_SPEED = tonumber(process.args[4]) or 22

local jecs = H.require("ReplicatedStorage/Packages/jecs")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local TelegraphCore = H.require("ReplicatedStorage/Shared/Core/TelegraphCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local enemiesUpdate = H.require("ServerScriptService/Server/Utils/enemiesUpdate")
local crowdTactics = H.require("ServerScriptService/Server/Utils/crowdTactics")

local DT = 0.1
local SECONDS = 60
local REACTION = 0.3
local LINE_HALF = 80
local CIRCLE_RADIUS = 30
local ROSTER = { Pterodactyl = 8, CursedPriest = 8, StoneColossus = 2 }

local W, D, CELL = 120, 120, 2
local floors = table.create(W * D)
for i = 1, W * D do
	floors[i] = { 0 }
end
ArenaCore.Nav = ArenaCore.Build(W, D, CELL, -(W - 1) * CELL / 2, -(D - 1) * CELL / 2, floors)
local nav = ArenaCore.Nav
NavService.Reset()

local query = EnemyWorld:query(
	Components.Position,
	Components.Velocity,
	Components.Force,
	Components.Radius,
	Components.HalfExtents,
	Components.Mass,
	Components.AttackWindup,
	Components.AttackCount,
	Components.MovementSpeed,
	Components.Yaw,
	Components.InstanceId,
	Components.Data
)
	:with(Tags.Enemy)
	:cached()

local rng = H.Random.new(11)
local id = 0
for name, count in ROSTER do
	-- Its warned attacks only: a melee swing is passby.luau's question.
	local data = table.clone(DataCore.Enemies.ById[EEnemiesIds[name]])
	local attacks = {}
	for _, attack in data.Attacks do
		if attack.Kind ~= "Melee" and attack.Kind ~= "Shockwave" then table.insert(attacks, attack) end
	end
	data.Attacks = attacks
	for _ = 1, count do
		id += 1
		local angle = rng:NextNumber(0, 2 * math.pi)
		local r = rng:NextNumber(30, 50)
		local pos = vector.create(math.cos(angle) * r, 0, math.sin(angle) * r)
		local cs = data.CollisionSize
		local half = vector.create(cs.X / 2, cs.Y / 2, cs.Z / 2)
		local e = EnemyWorld:entity()
		jecs.bulk_insert(EnemyWorld, e, {
			Components.Position,
			Components.Velocity,
			Components.Force,
			Components.Radius,
			Components.HalfExtents,
			Components.Mass,
			Components.AttackWindup,
			Components.AttackIndex,
			Components.AttackCount,
			Components.MovementSpeed,
			Components.Yaw,
			Components.InstanceId,
			Components.Data,
			Components.Damage,
			Tags.Enemy,
		}, {
			pos,
			vector.zero,
			vector.zero,
			math.max(cs.X, cs.Z),
			half,
			data.Mass,
			-rng:NextNumber(0, 3),
			1,
			0,
			data.BaseMovementSpeed,
			0,
			id,
			data,
			data.BaseDamage,
		})
		EnemiesCore.EnemiesSpatialHash:AddAABB(e, pos, half)
	end
end

local feet = { [1] = vector.zero }
local runs = { [1] = vector.zero }
local turns = { [1] = 0 }
local warnings = {}
-- Each warning's landing, parallel to `warnings`: when, its circle's radius, whether it is round the player.
local pending = {}
local started, landedOn, stacked, offFeet = 0, 0, 0, {}
-- The same, by attack (its type's name and its clip): warnings started and landed on the player.
local byAttack: { [string]: { Started: number, Landed: number } } = {}
local clock = 0
local tick = {
	Dt = DT,
	CharacterFeet = feet,
	CharacterRuns = runs,
	CharacterTurns = turns,
	Tactics = crowdTactics[DIFFICULTY],
	Lures = {},
	Focuses = {},
	Veers = {},
	Locks = {},
	Goals = {},
	Floors = {},
	BarricadeIds = {},
	BarricadeCenters = {},
	BarricadeHalves = {},
	BarricadeCount = 0,
	Warnings = warnings,
	OutIds = {},
	OutPositions = {},
	OutYaws = {},
	OutViews = {},
	OutEveryTick = {},
	OnAttackStarted = function(enemy, _, attack, center)
		started += 1
		local data = EnemyWorld:get(enemy, Components.Data)
		local key = `{if data then data.Name else "?"} {attack.AnimationName or attack.Kind}`
		local counts = byAttack[key] or { Started = 0, Landed = 0 }
		byAttack[key] = counts
		counts.Started += 1
		local kind, size, width = TelegraphCore.ShapeOf(attack)
		local yaw = EnemyWorld:get(enemy, Components.Yaw)
		local warning = { IsBoss = false, Kind = kind, Center = center, Yaw = yaw, Size = size, Width = width }
		for _, other in warnings do
			if TelegraphCore.IsOnTopOf(kind, center, yaw, size, width, center, other) then
				stacked += 1
				break
			end
		end
		table.insert(warnings, warning)
		table.insert(
			pending,
			{ At = clock + attack.Delay, Radius = attack.Radius or size, Center = center, Counts = counts }
		)
		table.insert(offFeet, vector.magnitude(vector.create(center.x - feet[1].x, 0, center.z - feet[1].z)))
	end,
	OnSwingLanded = function() end,
	OnFellOut = function() end,
}

local playerNode = -1
local at = vector.create(-LINE_HALF, 0, 0)
local run = vector.create(RUN_SPEED, 0, 0)
local turnAt, turnSide = nil, 1
local aggro = {}
for t = 1, math.floor(SECONDS / DT + 0.5) do
	clock = t * DT
	if MODE == "circle" then
		local a = clock * RUN_SPEED / CIRCLE_RADIUS
		at = vector.create(math.cos(a) * CIRCLE_RADIUS, 0, math.sin(a) * CIRCLE_RADIUS)
		run = vector.create(-math.sin(a), 0, math.cos(a)) * RUN_SPEED
	elseif MODE ~= "still" then
		if turnAt and clock >= turnAt then
			run = vector.create(-run.z * turnSide, 0, run.x * turnSide)
			turnSide = -turnSide
			turnAt = nil
		end
		at += run * DT
		-- Kept on the arena: a run that reaches its edge comes back the way it went.
		if math.abs(at.x) > LINE_HALF or math.abs(at.z) > LINE_HALF then
			run = -run
			at += run * DT * 2
		end
	else
		run = vector.zero
	end
	feet[1] = at
	-- Smoothed as EnemyMovementService's gatherTargets does (RUN_SMOOTHING), the turn off the smoothed run.
	local last = runs[1]
	local blend = 1 - math.exp(-DT / 0.35)
	runs[1] = last + (run - last) * blend
	local turnNow = 0
	if vector.magnitude(last) >= 2 and vector.magnitude(runs[1]) >= 2 then
		local turned = math.atan2(runs[1].x, runs[1].z) - math.atan2(last.x, last.z)
		turnNow = ((turned + math.pi) % (2 * math.pi) - math.pi) / DT
	end
	turns[1] += (turnNow - turns[1]) * blend
	local node = ArenaCore.NodeAt(nav, at.x, 0, at.z, 0.75)
	if node ~= playerNode then
		playerNode = node
		NavService.SetCharacterNode(1, node)
		NavService.Flood(nav, NavService.CharacterFields[1])
	end

	table.clear(aggro)
	local before = started
	enemiesUpdate(query, tick, aggro)
	if MODE == "dodge" and started > before and not turnAt then turnAt = clock + REACTION end

	for i = #pending, 1, -1 do
		local p = pending[i]
		if clock < p.At then continue end
		local dx, dz = at.x - p.Center.x, at.z - p.Center.z
		if dx * dx + dz * dz <= p.Radius * p.Radius then
			landedOn += 1
			p.Counts.Landed += 1
		end
		table.remove(pending, i)
		table.remove(warnings, i)
	end
end

table.sort(offFeet)
print(
	string.format(
		"%s %s at %.1f studs/s | %d warnings, %.0f%% landed on the player | off their feet as shown: median %.1f, p90 %.1f studs | started over another: %d",
		DIFFICULTY,
		MODE,
		RUN_SPEED,
		started,
		if started > 0 then landedOn / started * 100 else 0,
		offFeet[math.max(1, math.floor(#offFeet * 0.5))] or 0,
		offFeet[math.max(1, math.floor(#offFeet * 0.9))] or 0,
		stacked
	)
)
for key, counts in byAttack do
	print(
		string.format("  %-28s %3d warnings, %3.0f%% landed", key, counts.Started, counts.Landed / counts.Started * 100)
	)
end
