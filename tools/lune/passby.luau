-- How often a crowd body lands a blow on a player who runs past it: the real enemiesUpdate on a flat arena, one body of
-- `type` standing at the middle, the player running a straight line past it at 22 studs a second, missing its middle by
-- 0 to 6 studs (a pass), started at 12 points of a tick so the tick's phase does not decide it, each pass a body of
-- its own id (a difficulty's tactics pick bodies by id). Run from the repo root:
--   lune run tools/lune/passby.luau "$PWD" [variant.luau|-] [Basic|Fast|SarcophagusGuard ...]
--     [Normal|Hard|Nightmare|Hell|none] [run|evade|cross] [run speed]
-- The difficulty's crowd tactics (crowdTactics; `none`: no tactics at all). `cross`: the body stands 8 to 24 studs to
-- the side of the player's line instead, and must cut them off. `evade`: the player sees the swing start and,
-- REACTION later, turns square away from the body and runs on. `variant` is a copy of enemiesUpdate run in place of
-- the real one. Lune numbers, not Roblox ones.
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local variant = process.args[2]
local TYPE = process.args[3] or "Basic"
local DIFFICULTY = process.args[4] or "Normal"
local EVADES = process.args[5] == "evade"
local CROSSES = process.args[5] == "cross"
local REACTION = 0.3
if variant and variant ~= "-" then H.Replace("ServerScriptService/Server/Utils/enemiesUpdate", variant) end

local jecs = H.require("ReplicatedStorage/Packages/jecs")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local enemiesUpdate = H.require("ServerScriptService/Server/Utils/enemiesUpdate")
local crowdTactics = H.require("ServerScriptService/Server/Utils/crowdTactics")

local DT = 0.1
local RUN_SPEED = tonumber(process.args[6]) or 22
local START = 45
local PHASES = 12
local OFFSETS = if CROSSES then { 8, 12, 16, 20, 24 } else { 0, 1, 2, 3, 4, 5, 6 }

local W, D, CELL = 50, 50, 2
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

-- Melee only: the pass measures the swing, and a Charge would be a different question.
local data = table.clone(DataCore.Enemies.ById[EEnemiesIds[TYPE]])
local melee = {}
for _, attack in data.Attacks do
	if attack.Kind == "Melee" then table.insert(melee, attack) end
end
data.Attacks = melee

local feet = { [1] = vector.zero }
local playerNode = -1
local landed = 0
local clock = 0
local startedAt: number? = nil
local tick = {
	Dt = DT,
	CharacterFeet = feet,
	CharacterRuns = { [1] = vector.create(0, 0, RUN_SPEED) },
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
	Warnings = {},
	OutIds = {},
	OutPositions = {},
	OutYaws = {},
	OutViews = {},
	OutEveryTick = {},
	OnAttackStarted = function()
		if not startedAt then startedAt = clock end
	end,
	OnSwingLanded = function(_, target)
		if target > 0 then
			landed += 1
		end
	end,
	OnFellOut = function() end,
}

local function pass(offset: number, phase: number, instanceId: number): boolean
	local cs = data.CollisionSize
	local half = vector.create(cs.X / 2, cs.Y / 2, cs.Z / 2)
	local e = EnemyWorld:entity()
	-- Facing the way the player comes from, as a body walking at them would.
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
		vector.zero,
		vector.zero,
		vector.zero,
		math.max(cs.X, cs.Z),
		half,
		data.Mass,
		0,
		1,
		0,
		data.BaseMovementSpeed,
		math.pi,
		instanceId,
		data,
		data.BaseDamage,
	})
	EnemiesCore.EnemiesSpatialHash:AddAABB(e, vector.zero, half)

	landed = 0
	clock = 0
	startedAt = nil
	local at = vector.create(offset, 0, -START - phase / PHASES * RUN_SPEED * DT)
	local run = vector.create(0, 0, RUN_SPEED)
	if CROSSES then at = vector.create(-offset, 0, at.z) end
	while at.z < START and math.abs(at.x) < START do
		clock += DT
		if EVADES and startedAt and clock - startedAt >= REACTION and run.x == 0 then
			local body = EnemyWorld:get(e, Components.Position)
			run = vector.create(if at.x >= body.x then RUN_SPEED else -RUN_SPEED, 0, 0)
		end
		at += run * DT
		tick.CharacterRuns[1] = run
		feet[1] = at
		local node = ArenaCore.NodeAt(nav, at.x, 0, at.z, 0.75)
		if node ~= playerNode then
			playerNode = node
			NavService.SetCharacterNode(1, node)
			NavService.Flood(nav, NavService.CharacterFields[1])
		end
		enemiesUpdate(query, tick, {})
	end

	EnemiesCore.EnemiesSpatialHash:Remove(e)
	EnemyWorld:delete(e)
	return landed > 0
end

local cells = {}
local total = 0
for _, offset in OFFSETS do
	local hits = 0
	for phase = 0, PHASES - 1 do
		if pass(offset, phase, offset * PHASES + phase + 1) then
			hits += 1
		end
	end
	total += hits
	table.insert(cells, string.format("%d:%3.0f%%", offset, hits / PHASES * 100))
end

print(
	string.format(
		"%s %s %s at %.1f studs/s | passes hit, by studs off its middle: %s | all %.0f%%",
		if variant and variant ~= "-" then string.match(variant, "[^/]+$") else "current",
		TYPE,
		DIFFICULTY,
		RUN_SPEED,
		table.concat(cells, " "),
		total / (#OFFSETS * PHASES) * 100
	)
)
