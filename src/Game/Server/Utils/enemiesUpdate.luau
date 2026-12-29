--!native
--!optimize 2
-- One fixed step of every enemy, on the main thread. Called by EnemyMovementService at TimeCore.FIXED_DT.
--
-- SERIAL ON PURPOSE: each body reads what the ones before it wrote in the same step (the hash, who aims at whom, the
-- crowd's heat), and at this cap a parallel pipeline (Actors, snapshots, a decoder per worker) costs more in
-- serialisation than the math it carries (performance/19-actors.md, performance/audit-2026-10-21/REPORT.md). So this
-- reads the live spatial hash, ECS and flowfields directly and writes straight back.
--
-- Everything that reaches outside EnemyWorld's columns is deferred to after the loop. Writes inside the loop are
-- column stores on components the entity already has, which jecs allows mid-query.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local NavService = require(ServerScriptService.Server.Services.NavService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local SpatialHash = require(ReplicatedStorage.GlobalShared.Utils.SpatialHash)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local crowdTactics = require(ServerScriptService.Server.Utils.crowdTactics)
local runAhead = require(ServerScriptService.Server.Utils.runAhead)
local TData = require(ReplicatedStorage.Types.TData)

local clamp = math.clamp
local abs = math.abs
local sqrt = math.sqrt
local max = math.max
local min = math.min
local floor = math.floor
local atan2 = math.atan2
local cos = math.cos
local vectorCreate = vector.create
local readu8 = buffer.readu8
local readu32 = buffer.readu32
local readi32 = buffer.readi32
local readf32 = buffer.readf32
local writeu8 = buffer.writeu8

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local HashRecords = EnemiesSpatialHash.Records

local K_FORCE = 100
local SPEED_CAP = 50
-- A body carried (EnemyMovementService.Carry: a charge's heap, a harpoon's shaft) is taken where it is put, as fast as
-- what carries it goes.
local CARRIED_SPEED_CAP = 150
local VEL_ALPHA = 0.165
local MAX_FALL_SPEED = -75
local GRAVITY = Workspace.Gravity
-- A body pressed against a player stops at this radius around him. Melee reach is measured from it (sweepSwing).
local PLAYER_COLLISION_RADIUS = 2
local WALL_RADIUS_SCALE = 0.5
-- A neighbour floor this much lower is a ledge (walls below). Under the shortest stair riser, 0.6.
local LEDGE_DROP = 0.5
-- The two straight ways beside each diagonal one as bits of the wall step's open mask (bit d - 1 for way d;
-- ArenaCore.DX / DZ: 5 is +X +Z, between 1 and 3).
local DIAGONAL_SIDES = table.freeze({ 0, 0, 0, 0, 0b0101, 0b1001, 0b0110, 0b1010 })
-- How far, in cells, a body left on a walled cell looks for open floor to walk out to: well past the widest walled
-- footprint (a statue's plinth, a treasure mound's 4.5 studs).
local ESCAPE_CELLS = 8
-- Bodies that fall this far under the lowest floor are gone (thrown off the map).
local FALL_OUT_DEPTH = 40
-- A boss turning (TEnemyBoss.TurnRate) walks at least this share of its speed while it faces away from its way.
local BOSS_TURN_CRAWL = 0.25
-- A boss walking in darts (TTick.Veers) takes this share of the way to its new speed a tick, where VEL_ALPHA would
-- have a dart over before it got going.
local DART_ALPHA = 0.5
local TAU = 2 * math.pi

-- Separation steering (Fieldrunners-style): a soft push from neighbours in a ring past hard contact,
-- plus a sidestep from the ones ahead, so a column slides apart instead of stacking. Budgeted to a fraction of the
-- walk so it shapes the crowd without overpowering the chase.
local SEP_RANGE = 1.6
local SEP_STRENGTH = 0.5
local SEP_MAX_FRAC = 0.8
local SEP_PERP_FRAC = 0.5
-- Air kept between two bodies before they push, past the one's width and the other's half width: a Mummy is drawn 4
-- studs wide (R6's arms) on a CollisionSize of 2, so 3 leaves 2 studs of floor between two of them, as the reference
-- crowd stands (tools/lune/swarm.luau: at 1 the crowd's bodies showed a median 19% of themselves past the others).
-- Only toward the QUEUE: the bodies round their target (FRONT_REACH) and every body that had to ease off for one of
-- them. A stream on its way keeps FRONT_GAP and pushes as it always has, or a gap or a stair passed a third as many
-- (sim.luau).
local CROWD_GAP = 3
-- A body this near its target past touching them (studs) keeps only FRONT_GAP: the ring round a player stands
-- shoulder to shoulder, as many swinging as before. At CROWD_GAP all round, 4 bodies fit round a player and a crowd
-- standing round one landed 1.5 blows a second; with the ring, 2.7, under the 2.9 a player's hurt window lets land.
local FRONT_REACH = 6
local FRONT_GAP = 1
-- A body stuck behind the queue (a queued body between it and its target, within the separation ring and this close to
-- dead ahead, as a cosine) turns its way round the crowd by up to GO_ROUND of a right angle, toward the side of its
-- target the crowd leaves open, within SURROUND_RANGE studs of it: kept straight at the player, the back of a crowd
-- that came from one side waited behind it for good (swarm.luau side: the crowd 0.25 one-sided, 0.03 going round).
local BLOCKED_AHEAD = 0.7
local GO_ROUND = 0.85
local SURROUND_RANGE = 45
-- Congestion (NavService's, which every character's field prices): each tick a stalled body of the queue (stepping
-- under STALLED_SHARE of its speed) heats its floor by CONGESTION_HEAT, half that on the four floors beside it, and all
-- heat fades to CONGESTION_FADE of itself a tick, so a crowd standing still costs about 3x a step to cross and floor it
-- has left is free again within a second.
local CONGESTION_HEAT = 12
local CONGESTION_FADE = 0.6
local STALLED_SHARE = 0.4
-- Crowd mass (TEnemy.Mass): of each push between two bodies, a body takes (2 mOther / (mSelf + mOther))^3 when that
-- is under 1, and it stops walking into a neighbour only one at least this share of its own mass: a Colossus walks
-- through the crowd at 5 of its 6 studs a second, where every push counted the same held it to 1.2 (swarm.luau heavy).
local YIELD_MASS_SHARE = 1 / 3
-- A body on an errand weighs this many times its mass to the crowd.
local ERRAND_WEIGHT = 4
-- A neighbour at least SHOVE_MASS times its mass walking into it shoves it aside at the speed it comes on (by the
-- ring's strength, all of it touching), up to its own speed, past the walk's smoothing and its never-back rule, as a
-- knock does: through a full ring, separation alone moved nobody out of a Colossus's or an errand's way. A heavy body
-- standing still shoves nobody, and a Guard (3 Mummies) nobody at all: shoving, Guards cleared the ring round a player.
local SHOVE_MASS = 4

-- Targeting. Path cost is inflated by how many enemies already claimed a player this tick (the tally fills as the
-- loop hands targets out), which spreads a crowd across a party. Point-blank on the same level is self-defense: it
-- ignores the tally and steers straight.
local POINT_BLANK = 8
local POINT_BLANK_SQ = POINT_BLANK * POINT_BLANK
local AGGRO_SPREAD = 0.15
-- A body walks at where its target will be this many seconds on, so the field's crowd meets a runner ahead.
local FEET_LEAD = 1 / 6
-- How near (studs) a body cuts a runner off (TTactics.Lookahead) when the line to where they will be is clear: a cut
-- that looked further ahead than a second went past them (tools/lune/passby.luau cross, 2 s: Fast 73% -> 58%).
local INTERCEPT_RANGE = 30
-- A run under this (studs a second) is standing: nothing is predicted off it.
local RUN_STILL = 2
-- The reaction a warning's partners allow for: a player who sees the first warning turns or stops this long after it.
local COVER_REACTION = 0.3
-- How many times a charge works out where it meets a runner: its own run there grows as the spot moves off.
local CHARGE_MEETS = 3
-- Salts of a body's id for its tactics' shares, so the swing and the aim pick bodies of their own.
local SWING_SALT, AIM_SALT = 0.618034, 0.754878
-- A lure's path cost is cut to this share, so a body in its reach goes for it ahead of any player in sight.
local LURE_PULL = 0.05
-- A fleeing body (TTick.Flees) with a player nearer than this, on its level, turns away from them on top of its way,
-- the harder the nearer: at their feet its way counts for 1 against FLEE_PANIC_WEIGHT straight away.
local FLEE_PANIC = 16
local FLEE_PANIC_SQ = FLEE_PANIC * FLEE_PANIC
local FLEE_PANIC_WEIGHT = 2.5
local SAME_LEVEL = ArenaCore.MAX_STEP + 1
-- A body keeping its distance (TEnemy.StandOff) holds only when the way to its target is about the straight line (its
-- path cost at most this many times its Hold), so it never stands still behind a wall; it walks back at BACK_PACE.
local STAND_OFF_CLEAR = 1.6
local BACK_PACE = 0.6
-- A crowd thinner than this about its target (crowdWay's length: a share of 8 bodies all on one side) has no side to
-- come round (TEnemy.Flank); one going round while it stands off looks this many studs ahead for floor.
local FLANK_CROWD = 0.2
local FLANK_LOOK = 3
-- Backing off with no floor behind it, a body keeping its distance goes this far (radians) off straight away instead,
-- the side it is going already first: along the wall and out of the corner, where it only pressed itself in.
local BACK_TURNS = { math.rad(45), math.rad(90) }
local BACK_LOOK = 3
-- A body that wants to walk, has nobody in its way and has gone no farther than HELD_WITHIN studs is held by walls it
-- is too wide for: from HELD_FROM ticks of it on, the walls keep it off by less and less, down to HELD_WIDTH of its own
-- over HELD_OVER more, and it squeezes through (any way the grid has open can be walked). Each HELD_WITHIN it goes
-- takes HELD_BACK ticks off.
local HELD_WITHIN = 1
local HELD_FROM = 5
local HELD_OVER = 10
local HELD_BACK = 3
local HELD_WIDTH = 0.25
-- A body that keeps its distance (TEnemy.StandOff) and stands where that does nothing (no sight of its target, or
-- nearer than it backs to) has stayed within IDLE_WITHIN studs with no attack for IDLE_FROM ticks: it lets its distance
-- go and walks at its target for CLOSING ticks, to bite if it can. Whatever held it (a corner it backs behind, sees
-- round and backs behind again, a back to the wall), that is a way out it can be seen to take.
local IDLE_WITHIN = 2.5
local IDLE_FROM = 25
local CLOSING = 40
-- Round a corner: a body that had something solid before its target goes straight on at them for UNSEEN_TICKS once it
-- sees them (it neither stops to keep its distance nor bends round the crowd: it stopped half out, was pressed back in
-- and stood there going to and fro on one spot), and for CORNER_TICKS it backs off from nobody (it backed in behind the
-- same corner).
local UNSEEN_TICKS = 12
local CORNER_TICKS = 50
-- A body walking to its own spot (TTick.Goals) stops this near it.
local GOAL_REACHED = 1.5
-- Enemy seconds stepped so far, for the zigzags (TEnemy.Weave).
local weaveClock = 0
-- A flier's own height (TEnemyFlight.Spread) from its id, by the golden angle so neighbours differ.
local GOLDEN_ANGLE = 2.39996

local SWING_UNDERREACH = 2
-- Grid slack past a dome's circle: navFoot walls whole cells touching it, so a body pressed on its outer cell edge
-- stands up to a cell's diagonal past dome.Radius.
local DOME_WALL_SLACK = 2
local NO_NODE = ArenaCore.NO_NODE
local NAV_INF = NavService.INF
local MAX_STEP = ArenaCore.MAX_STEP
local CLEARANCE = ArenaCore.CLEARANCE
local DIR_DX = ArenaCore.DX
local DIR_DZ = ArenaCore.DZ
local COST_TO_STUDS = ArenaCore.CELL_SIZE / ArenaCore.COST_ORTHOGONAL
local INV_SQRT2 = 1 / sqrt(2)
-- A way of length 1 whose x or z is under this goes along the other axis: half way to the diagonal.
local EIGHTH = math.sin(math.pi / 8)
-- Which of the 8 ways (from 0, as NodeLinks keeps them) goes (x, z) cells on, by x * 3 + z + 5.
local DIR_OF = table.create(9, 0)
for d = 1, 8 do
	DIR_OF[DIR_DX[d] * 3 + DIR_DZ[d] + 5] = d - 1
end

export type TTick = {
	Dt: number,
	-- Living characters' feet where they stand (never led), keyed by character id. A lure's feet are in here too, under
	-- its own id.
	CharacterFeet: { [number]: vector },
	-- Each character's run, flat and smoothed (studs a second), by character id: what bodies predict them by, every
	-- prediction in seconds of it, so it holds at any speed. Optional: a harness's tick leaves it out (all stand still).
	CharacterRuns: { [number]: vector }?,
	-- How fast each character's run turns (radians a second, toward +X from +Z positive), smoothed as the run is: a
	-- prediction follows the arc they run, so a player circling the crowd is met on their circle. Optional.
	CharacterTurns: { [number]: number }?,
	-- How cleverly the crowd hunts this run (crowdTactics, by difficulty). Optional: none hunts.
	Tactics: crowdTactics.TTactics?,
	-- How cleverly it hunts each character instead, by their pace (RoundService's director: eased while they rest).
	-- Optional.
	TargetTactics: { [number]: crowdTactics.TTactics }?,
	-- Which of those are lures (EnemyMovementService.SetLure), by the square of how far each draws bodies from.
	Lures: { [number]: number },
	-- For each lure just stood whose taker is told who goes for it: the bodies that do, filled this tick. nil on every
	-- other tick.
	Watched: { [number]: { any } }?,
	-- Which characters stand in a dome (domes): bodies still path to them and punch their dome's wall, never hurting
	-- them or dropping area warnings on them. Optional: a harness's tick leaves it out.
	Sheltered: { [number]: domes.TDome }?,
	-- Bodies sent after one character whatever the others cost (EnemyMovementService.SetFocus), by that character's
	-- id: while they are a target at all.
	Focuses: { [any]: number },
	-- Bosses walking in darts (EnemyMovementService.SetVeer): each picks its speed up at once rather than easing into
	-- it, and with an angle other than 0 (radians) walks that far off its way while it faces its target.
	Veers: { [any]: number },
	-- Each walking boss's way this tick (the yaw it wants to face), for BossService to step round onto on its turn clips
	-- when it is far off it. Optional: a harness's tick leaves it out.
	Ways: { [any]: number }?,
	-- Bodies walking slowed (EnemyMovementService.Slow): the share of their speed each walks at. Optional: a harness's
	-- tick leaves it out.
	Slows: { [any]: number }?,
	-- Bodies walking hasted (near a Banner Bearer, BannerCore): their speed is this many times their own, every cap with
	-- it. Optional: a harness's tick leaves it out.
	Hastes: { [any]: number }?,
	-- Bodies being carried (EnemyMovementService.Carry), each to where: they move at CARRIED_SPEED_CAP, not SPEED_CAP.
	-- Optional: a harness's tick leaves it out.
	Carries: { [any]: vector }?,
	-- Bodies running from the players (EnemyMovementService.SetFlee): each walks down the field of the spot it was sent
	-- to (Focuses) and turns away from a player who comes near, and goes for no barricade. With no spot, straight away
	-- from the nearest player. Optional: a harness's tick leaves it out.
	Flees: { [any]: boolean }?,
	-- Bodies held where they stand facing a yaw of their own (a charge's run and the stand after its skid: its moves
	-- carry it, never its walk), and starting nothing meanwhile. Optional: a harness's tick leaves it out.
	Locks: { [any]: number }?,
	-- Bodies walking to a spot of their own ahead of any target (an Embalmer to a grave), straight at it. Optional.
	Goals: { [any]: vector }?,
	-- Each flier's floor height at its last tick (TEnemy.Flight): its body is in the air, so its floor is looked up
	-- from here, never from its height. Optional.
	Floors: { [any]: number }?,
	-- Barricades, parallel arrays: id, centre (feet level), half-size (x, height, z).
	BarricadeIds: { number },
	BarricadeCenters: { vector },
	BarricadeHalves: { vector },
	-- Each barricade's pull (DefenseService.SetPull): its path cost is weighed by it. Missing: 1 each.
	BarricadePulls: { number }?,
	BarricadeCount: number,
	-- Ground warnings still winding up (EnemyAttacksService.GetWarnings). Read only.
	Warnings: { TelegraphCore.TWarning },
	-- Out: what moved, for the position stream.
	OutIds: { number },
	OutPositions: { vector },
	OutYaws: { number },
	OutViews: { vector },
	-- Sent every tick wherever they are, in a camera's view or not (bosses, treasure bodies: EnemyPacker.PackFiltered).
	OutEveryTick: { boolean },
	-- Whether a creature may start its own move (an attack of Kind "Own") on this target now, asked once its range allows
	-- it. Optional: a harness's tick leaves it out (it always may).
	MayStart: ((enemy: any, attackIndex: number, attack: TData.TEnemyAttack, targetId: number) -> boolean)?,
	-- Whether something solid stands between a creature that keeps its distance and its target, from its feet to
	-- theirs: it would hold there and never get to use its move. Optional: a harness's tick leaves it out (it always
	-- sees).
	IsBlind: ((enemy: any, from: vector, to: vector) -> boolean)?,
	-- Deferred effects. A target id > 0 is a character, < 0 is -barricadeId.
	OnAttackStarted: (
		enemy: any,
		attackIndex: number,
		attack: TData.TEnemyAttack,
		center: vector,
		targetId: number
	) -> (),
	OnSwingLanded: (enemy: any, targetId: number, damageScale: number) -> (),
	OnFellOut: (enemy: any) -> (),
}

-- Nav, bound once per tick.
local nav: ArenaCore.TNavGrid? = nil
local navLinks = buffer.create(1)
local navHeights = buffer.create(1)
local navCellFirst = buffer.create(1)
local navCellLayers = buffer.create(1)
local navBlocked = buffer.create(1)
local navWidth, navDepth = 0, 0
local navOriginX, navOriginZ, navCell, navHalfCell = 0, 0, 1, 0.5

-- Neighbour-collision callback state. Module-level so the callback is one function, not a closure per enemy.
local cbEntity: any = nil
local cbPos = vector.zero
local cbRadius = 0
local cbMass = 1
-- Whether it is round its target (FRONT_REACH), whether it yields at all (not on an errand), and whether it eased off
-- for a body of the queue this tick, which puts it in the queue too.
local cbIsFront = false
local cbYields = true
local cbIsQueued = false
-- Its unit way to its target, and how far a queued body stands in it this tick (0 to 1, 1 touching).
local cbToTargetX, cbToTargetZ = 0, 0
local cbBlocked = 0
-- Each target's crowd within SURROUND_RANGE: this tick's sum of the unit ways from the target to each body, and last
-- tick's, normalised and weighed by how many there were (crowdWay), the side a body going round leaves.
local crowdSum: { [number]: vector } = {}
local crowdWay: { [number]: vector } = {}
-- Each heated node's heat, mirrored into NavService.Congestion as a whole number, capped; and the buffer it was
-- written to (a new map bakes a new one, whose nodes these are not).
local congestionHeat: { [number]: number } = {}
local heatedBuffer: buffer? = nil
local cbKForce = 0
local cbWalkDirX, cbWalkDirZ = 0, 0
local cbWalkVelX, cbWalkVelZ = 0, 0
local cbSepX, cbSepZ = 0, 0
-- The shove of much heavier neighbours walking into it (SHOVE_MASS), studs a second.
local cbShoveX, cbShoveZ = 0, 0
local cbStandOn = 0
-- A flier ignores bodies wholly below it: it neither stands on their heads nor shoves them.
local cbIsFlier = false
-- It hangs over the crowd's heads (TEnemy.IsOverhead).
local cbIsOverhead = false
-- The ways off every body it stands on (flat, from each one's middle, summed as units): the way it walks off them.
local cbStandX, cbStandZ = 0, 0

-- Deferred effects, parallel arrays reused across ticks.
local startEntity: { any } = {}
local startIndex: { number } = {}
local startAttack: { TData.TEnemyAttack } = {}
local startCenter: { vector } = {}
local startTarget: { number } = {}
-- The warnings started this tick, which the ones after them must keep off too.
local startWarnings: { TelegraphCore.TWarning } = {}
local startCount = 0
local startWarningCount = 0
local landedEntity: { any } = {}
local landedTarget: { number } = {}
local landedScale: { number } = {}
local landedCount = 0
local fellEntity: { any } = {}
local fellCount = 0

-- Characters and barricades in a body's swing at `at` facing (dirX, dirZ). Fills swingHits, returns the count.
local swingHits: { number } = {}

local function enemyCollisionCallback(neighbor: any)
	if neighbor == cbEntity then return end
	local info = HashRecords[neighbor] :: SpatialHash.RecordAABB
	if not info or info.isPassable then return end
	if (info.isOverhead == true) ~= cbIsOverhead then return end
	if info.y > cbPos.y + cbRadius * 2 then return end
	if cbIsFlier and info.y + info.halfy * 2 < cbPos.y + 0.5 then return end
	local dx = cbPos.x - info.x
	local dz = cbPos.z - info.z
	local dist2 = dx * dx + dz * dz
	-- The queue's gap is kept from a body of the queue, by a body not yet round the target. A body that never walks (a
	-- prop, an Egg Sac) is pushed against as ever: yielded to, a crowd walked into it and stood there (sim.luau's props).
	local isQueue = info.isQueued == true
	local isStill = info.isStill == true
	local minDist = cbRadius
		+ max(info.halfx, info.halfz)
		+ (if isQueue and not cbIsFront and not isStill then CROWD_GAP else FRONT_GAP)
	local sepReach = minDist * SEP_RANGE
	if dist2 >= sepReach * sepReach or dist2 <= 1e-6 then return end
	local dist = sqrt(dist2)
	local nx = dx / dist
	local nz = dz / dist
	local isTouching = dist < minDist
	if isTouching then
		local top = info.y + info.halfy * 2
		if cbPos.y >= top - 0.5 then
			if top > cbStandOn then cbStandOn = top end
			cbStandX += nx
			cbStandZ += nz
			return
		end
	end

	-- The neighbour's mass and last step, written on its hash record as the loop met it (a record made since: a mass
	-- of 1, standing, for a tick).
	local otherMass = info.mass or 1
	local otherVx, otherVz = info.vx or 0, info.vz or 0
	local share = 2 * otherMass / (cbMass + otherMass)
	if share < 1 then
		share *= share * share
	end
	local strength = if isTouching then 1 else (sepReach - dist) / (sepReach - minDist)
	local yields = cbYields and isQueue and otherMass >= cbMass * YIELD_MASS_SHARE
	if yields and strength > cbBlocked and -(nx * cbToTargetX + nz * cbToTargetZ) > BLOCKED_AHEAD then
		cbBlocked = strength
	end
	-- A much heavier walker coming on at it (a prop never does: a wall the crowd pushes against as ever).
	if otherMass >= cbMass * SHOVE_MASS and not isStill then
		local comingOn = otherVx * nx + otherVz * nz
		if comingOn > 0 then
			cbShoveX += nx * strength * comingOn
			cbShoveZ += nz * strength * comingOn
		end
	end
	-- Easing off the walk into a body of the queue, more the nearer, all of it touching: a body that keeps walking into a
	-- stopped one passes its push on to the one in front, and a crowd of them packs the front past any gap (swarm.luau:
	-- 1.9 studs apart at 255). Only how fast it closes on it: a column walking one way keeps its gap, not the
	-- separation ring's reach (sim.luau: 4x fewer through a gap when it gave up all of it).
	if yields then
		local into = -((cbWalkVelX - otherVx) * nx + (cbWalkVelZ - otherVz) * nz) * strength
		if into > 0 then
			cbWalkVelX += into * nx
			cbWalkVelZ += into * nz
			cbIsQueued = true
		end
	end

	if isTouching then
		local scale = cbKForce * share * (minDist - dist)
		cbWalkVelX += scale * nx
		cbWalkVelZ += scale * nz
		return
	end

	cbSepX += nx * strength * share
	cbSepZ += nz * strength * share
	local ahead = -(nx * cbWalkDirX + nz * cbWalkDirZ)
	if ahead > 0 then
		local cross = cbWalkDirZ * nx - cbWalkDirX * nz
		local sign = if cross >= 0 then 1 else -1
		local perp = strength * ahead * SEP_PERP_FRAC
		cbSepX += -cbWalkDirZ * sign * perp
		cbSepZ += cbWalkDirX * sign * perp
	end
end

-- Circle (cx, cz, r) against the square at (wx, wz) with half-size h: outward normal and penetration, 0 when apart.
local function resolveCircleSquare(cx: number, cz: number, r: number, wx: number, wz: number, h: number)
	local dx = cx - wx
	local dz = cz - wz
	local qx = clamp(dx, -h, h)
	local qz = clamp(dz, -h, h)
	local vx = dx - qx
	local vz = dz - qz
	local d2 = vx * vx + vz * vz
	if d2 > 0 then
		local dist = sqrt(d2)
		if dist >= r then return 0, 0, 0 end
		return vx / dist, vz / dist, r - dist
	end

	local px = h - abs(dx)
	local pz = h - abs(dz)
	if px < pz then return if dx >= 0 then 1 else -1, 0, r + px end
	return 0, if dz >= 0 then 1 else -1, r + pz
end

-- The floor node under a body: the highest floor of its cell it can step onto. A floor too high to step onto below
-- head height is in the way (ArenaCore.StepTarget), so nothing under it counts.
local function floorNode(x: number, feetY: number, z: number): number
	local cx = floor((x - navOriginX) / navCell + 0.5)
	local cz = floor((z - navOriginZ) / navCell + 0.5)
	if cx < 0 or cx >= navWidth or cz < 0 or cz >= navDepth then return NO_NODE end
	local cell = cz * navWidth + cx
	local first = readu32(navCellFirst, cell * 4)
	local maxY = feetY + MAX_STEP
	local headY = feetY + CLEARANCE

	for i = 0, readu8(navCellLayers, cell) - 1 do
		local h = readf32(navHeights, (first + i) * 4)
		if h <= maxY then return first + i end
		if h < headY then return NO_NODE end
	end

	return NO_NODE
end

-- Whether a body standing at `standY` can go in a line from one point to another: floor it can step onto all the way,
-- none of it walled. Checked every cell's length: a knock or a carry crosses several cells in a step and would
-- otherwise land past a wall's edge, inside it. A walk's step is one check. `feetY` for a step taken in one tick: where its
-- feet will be, which must reach the floor it ends on (shoved over two treads at once, a body fell through the stair).
local function canWalk(fromX: number, fromZ: number, toX: number, toZ: number, standY: number, feetY: number?): boolean
	local dx, dz = toX - fromX, toZ - fromZ
	local lengthSq = dx * dx + dz * dz
	local steps = if lengthSq <= navCell * navCell then 1 else math.ceil(sqrt(lengthSq) / navCell)
	local y = standY
	for i = 1, steps do
		local t = i / steps
		local at = floorNode(fromX + dx * t, y, fromZ + dz * t)
		if at == NO_NODE or readu8(navBlocked, at) ~= 0 then return false end
		y = readf32(navHeights, at * 4)
	end

	return feetY == nil or y <= feetY + MAX_STEP
end

-- The way a body standing on others' heads (the collision query's cbStand*) walks off them, away from the middles of
-- those under it; 0, 0 on its own floor. Nothing else took it down, and from up there it hits nobody: dropped off a
-- stair's side onto the crowd round a player, it stood on their heads for good (tools/lune/stairs.luau).
local function wayOffHeads(
	pos: vector,
	radius: number,
	node: number,
	walkDirX: number,
	walkDirZ: number
): (number, number)
	local floorY = if node ~= NO_NODE then readf32(navHeights, node * 4) else ArenaCore.FlatY
	if cbStandOn <= floorY + 0.5 then return 0, 0 end

	local awayX, awayZ = cbStandX, cbStandZ
	local away = sqrt(awayX * awayX + awayZ * awayZ)
	if away < 1e-3 then
		awayX, awayZ, away = -walkDirZ, walkDirX, 1
	end
	awayX, awayZ = awayX / away, awayZ / away
	if node == NO_NODE then return awayX, awayZ end

	-- Walled that way (pressed to a stair's side), a quarter turn one side, the other, then straight back: each tried as
	-- far as the walls hold a body off them, and a cell on.
	local reach = radius * WALL_RADIUS_SCALE + navCell
	for turn = 1, 3 do
		if canWalk(pos.x, pos.z, pos.x + awayX * reach, pos.z + awayZ * reach, floorY) then break end
		if turn == 1 then
			awayX, awayZ = -awayZ, awayX
		elseif turn == 2 then
			awayX, awayZ = -awayX, -awayZ
		else
			awayX, awayZ = awayZ, -awayX
		end
	end

	return awayX, awayZ
end

-- The way out of a walled cell a body stands on (a footprint walled under it): toward the nearest open floor on its
-- level, in growing rings of cells. 0, 0 when there is none within ESCAPE_CELLS.
local function wayOut(x: number, standY: number, z: number): (number, number)
	local cx = floor((x - navOriginX) / navCell + 0.5)
	local cz = floor((z - navOriginZ) / navCell + 0.5)
	for ring = 1, ESCAPE_CELLS do
		local bestSq, bestX, bestZ = math.huge, 0, 0
		for dz = -ring, ring do
			-- The ring's top and bottom rows whole, its sides only at their two ends.
			local stride = if dz == -ring or dz == ring then 1 else 2 * ring
			for dx = -ring, ring, stride do
				local wx = navOriginX + (cx + dx) * navCell
				local wz = navOriginZ + (cz + dz) * navCell
				local open = floorNode(wx, standY, wz)
				if open == NO_NODE or readu8(navBlocked, open) ~= 0 then continue end
				if abs(readf32(navHeights, open * 4) - standY) > MAX_STEP then continue end
				local ox, oz = wx - x, wz - z
				local sq = ox * ox + oz * oz
				if sq < bestSq then
					bestSq, bestX, bestZ = sq, ox, oz
				end
			end
		end

		-- A ring's cells are at least half a cell from the body, so the length is never 0.
		if bestSq < math.huge then
			local len = sqrt(bestSq)
			return bestX / len, bestZ / len
		end
	end

	return 0, 0
end

-- The field's downhill direction at `node`: every lower neighbour pulls, weighted by how much lower per stud. A
-- weighted sum rather than the single best neighbour, so the walk rotates smoothly between cells instead of
-- snapping to the eight grid directions, which funnels a crowd into lanes.
local function fieldDirection(dist: buffer, node: number): (number, number, number)
	local here = readu32(dist, node * 4)
	if here == NAV_INF then return 0, 0, here end

	local sumX, sumZ = 0, 0
	for d = 1, 8 do
		local neighbor = readi32(navLinks, node * 32 + (d - 1) * 4)
		if neighbor == NO_NODE or readu8(navBlocked, neighbor) ~= 0 then continue end
		local there = readu32(dist, neighbor * 4)
		if there >= here then continue end
		local drop = here - there
		if d > 4 then
			drop *= INV_SQRT2
			sumX += DIR_DX[d] * INV_SQRT2 * drop
			sumZ += DIR_DZ[d] * INV_SQRT2 * drop
		else
			sumX += DIR_DX[d] * drop
			sumZ += DIR_DZ[d] * drop
		end
	end

	local len = sqrt(sumX * sumX + sumZ * sumZ)
	-- Two ways round a wall as long as each other pull it both ways at once, and what is left of the sum points into
	-- the wall between them, where a body stood for good: it takes the steepest way instead. Told by the cell it points
	-- at.
	local aheadX = if sumX > len * EIGHTH then 1 elseif sumX < -len * EIGHTH then -1 else 0
	local aheadZ = if sumZ > len * EIGHTH then 1 elseif sumZ < -len * EIGHTH then -1 else 0
	local ahead = if len < 1e-6 then NO_NODE else readi32(navLinks, node * 32 + DIR_OF[aheadX * 3 + aheadZ + 5] * 4)
	if ahead ~= NO_NODE and readu8(navBlocked, ahead) == 0 and readu32(dist, ahead * 4) < here then
		return sumX / len, sumZ / len, here
	end

	local steepest, best = 0, 0
	for d = 1, 8 do
		local neighbor = readi32(navLinks, node * 32 + (d - 1) * 4)
		if neighbor == NO_NODE or readu8(navBlocked, neighbor) ~= 0 then continue end
		local there = readu32(dist, neighbor * 4)
		if there >= here then continue end
		local drop = (here - there) * (if d > 4 then INV_SQRT2 else 1)
		if drop > best then
			steepest, best = d, drop
		end
	end
	if steepest == 0 then return 0, 0, here end
	local size = if steepest > 4 then INV_SQRT2 else 1
	return DIR_DX[steepest] * size, DIR_DZ[steepest] * size, here
end

-- The way a body at (x, z) on its floor `y` backs off from who stands the way (toX, toZ, of length 1): straight away,
-- or round the first of BACK_TURNS with floor that way, `side` first. 0, 0 with none.
local function wayBack(x: number, z: number, y: number, toX: number, toZ: number, side: number): (number, number)
	if canWalk(x, z, x - toX * BACK_LOOK, z - toZ * BACK_LOOK, y) then return -toX, -toZ end
	for _, turn in BACK_TURNS do
		for way = 1, -1, -2 do
			local c, s = cos(turn), math.sin(turn) * side * way
			local backX, backZ = -toX * c - toZ * s, -toZ * c + toX * s
			if canWalk(x, z, x + backX * BACK_LOOK, z + backZ * BACK_LOOK, y) then return backX, backZ end
		end
	end

	return 0, 0
end

local function sweepSwing(
	tick: TTick,
	at: vector,
	dirX: number,
	dirZ: number,
	halfExtents: vector,
	reach: number
): number
	local count = 0
	-- Reach is measured to the player's SURFACE: contact holds a body exactly halfExtents.z + PLAYER_COLLISION_RADIUS
	-- from him, so a reach from his centre put every swing on the edge of whiffing.
	local frontReach = halfExtents.z + PLAYER_COLLISION_RADIUS + reach
	local sideReach = halfExtents.x + PLAYER_COLLISION_RADIUS + reach
	local topReach = halfExtents.y * 2 + reach

	local sheltered = tick.Sheltered
	for id, feet in tick.CharacterFeet do
		if sheltered and sheltered[id] then continue end
		local dx = feet.x - at.x
		local dz = feet.z - at.z
		local fwd = dx * dirX + dz * dirZ
		local side = dz * dirX - dx * dirZ
		if abs(fwd) > frontReach or abs(side) > sideReach then continue end
		local dy = feet.y - at.y
		if dy < -SWING_UNDERREACH or dy > topReach then continue end
		count += 1
		swingHits[count] = id
	end

	-- Barricades are boxes on a spot: their whole face is reachable by the row stood along it.
	local bodyReach = max(halfExtents.x, halfExtents.z) + reach
	for i = 1, tick.BarricadeCount do
		local center = tick.BarricadeCenters[i]
		local half = tick.BarricadeHalves[i]
		if abs(center.x - at.x) > half.x + bodyReach or abs(center.z - at.z) > half.z + bodyReach then continue end
		local dy = center.y - at.y
		if dy < -half.y * 2 - SWING_UNDERREACH or dy > topReach then continue end
		count += 1
		swingHits[count] = -tick.BarricadeIds[i]
	end

	return count
end

-- Whether a melee body at `pos` stands right outside `dome` with no map wall between it and the dome's walled floor.
local function canReachDome(
	dome: domes.TDome,
	pos: vector,
	halfExtents: vector,
	range: number,
	hasGrid: boolean
): boolean
	if abs(pos.y - dome.Center.y) > SAME_LEVEL then return false end
	local dx, dz = dome.Center.x - pos.x, dome.Center.z - pos.z
	local distSq = dx * dx + dz * dz
	local outer = dome.Radius + halfExtents.z + range + DOME_WALL_SLACK
	if distSq > outer * outer or distSq < 1e-6 then return false end
	if not hasGrid then return true end
	local dist = sqrt(distSq)
	local ux, uz = dx / dist, dz / dist
	local span = max(dist - dome.Radius + navHalfCell, navCell)
	local steps = max(1, math.ceil(span / navCell))
	local y = pos.y
	for i = 1, steps do
		local step = span * (i / steps)
		local at = floorNode(pos.x + ux * step, y, pos.z + uz * step)
		if at == NO_NODE then return false end
		if readu8(navBlocked, at) ~= 0 then return true end
		y = readf32(navHeights, at * 4)
	end

	return false
end

-- Whether a warning started here would land on one of its own class still winding up (TelegraphCore.IsOnTopOf). Two
-- on one spot read as one, so the second waits until its target steps out of the first. A boss's and an ordinary
-- enemy's are told apart by colour, so neither keeps the other off.
local function isAreaTaken(
	tick: TTick,
	isBoss: boolean,
	kind: number,
	center: vector,
	yaw: number,
	size: number,
	width: number,
	aim: vector
): boolean
	for _, warning in tick.Warnings do
		if warning.IsBoss ~= isBoss then continue end
		if TelegraphCore.IsOnTopOf(kind, center, yaw, size, width, aim, warning) then return true end
	end

	for i = 1, startWarningCount do
		local warning = startWarnings[i]
		if warning.IsBoss ~= isBoss then continue end
		if TelegraphCore.IsOnTopOf(kind, center, yaw, size, width, aim, warning) then return true end
	end

	return false
end

-- Whether a body's id falls in a tactics share (TTactics): the same bodies every tick.
local function isPicked(instanceId: number, salt: number, share: number): boolean
	return (instanceId * salt) % 1 < share
end

-- Where a target at `feet` running `run` (studs a second) and turning `turn` (radians a second) is `seconds` on: along
-- the arc they run, at most half a turn of it (a tighter circle than that is no way to read anybody's next step).
local function aheadOf(feet: vector, run: vector, turn: number, seconds: number): vector
	local angle = clamp(turn * seconds, -math.pi, math.pi)
	if abs(angle) < 1e-3 then return feet + run * seconds end
	local radius = sqrt(run.x * run.x + run.z * run.z) * seconds / angle
	local yawNow = atan2(run.x, run.z)

	return feet
		+ vectorCreate(
			radius * (cos(yawNow) - cos(yawNow + angle)),
			0,
			radius * (math.sin(yawNow + angle) - math.sin(yawNow))
		)
end

-- The spots a warning cast at a target goes to, in turn, the first one free and in reach taken: where a runner who
-- keeps on will be as it lands (`landIn` seconds), then the escapes its partners leave open (TTactics.Cover): where
-- they stop on seeing it, then where they get to turning square off their run to `side` (1 or -1), then the other way.
-- Filled into `spots`; returns how many. A target standing still has the one spot, their feet.
local spots: { vector } = table.create(4)

local function fillSpots(feet: vector, run: vector?, turn: number, landIn: number, cover: number, side: number): number
	if not run or run.x * run.x + run.z * run.z < RUN_STILL * RUN_STILL then
		spots[1] = feet
		return 1
	end

	run = runAhead.CaughtUp(run, turn)
	spots[1] = aheadOf(feet, run, turn, landIn)
	if cover < 1 then return 1 end
	local seen = feet + run * min(COVER_REACTION, landIn)
	spots[2] = seen
	local turnFor = landIn - COVER_REACTION
	if cover < 2 or turnFor <= 0 then return 2 end
	local across = vectorCreate(-run.z * turnFor * side, 0, run.x * turnFor * side)
	spots[3] = seen + across
	if cover < 3 then return 3 end
	spots[4] = seen - across

	return 4
end

-- The way a Charge faces as it starts: at where its target's run meets it, its wind-up and its own run there counted,
-- turned at most `maxDeg` off the straight line to them.
local function chargeYaw(
	pos: vector,
	feet: vector,
	run: vector?,
	turn: number,
	attack: TData.TEnemyAttack,
	maxDeg: number
): number
	local toX, toZ = feet.x - pos.x, feet.z - pos.z
	local straight = atan2(toX, toZ)
	if not run or maxDeg <= 0 then return straight end
	local headed = runAhead.CaughtUp(run, turn)
	local speed = attack.Speed or 30
	for _ = 1, CHARGE_MEETS do
		local there = aheadOf(feet, headed, turn, attack.Delay + sqrt(toX * toX + toZ * toZ) / speed)
		toX, toZ = there.x - pos.x, there.z - pos.z
	end
	local diff = (atan2(toX, toZ) - straight + math.pi) % TAU - math.pi
	local limit = math.rad(maxDeg)

	return straight + clamp(diff, -limit, limit)
end

-- Keeps a warning started this tick for the ones after it to keep off.
local function addStartWarning(isBoss: boolean, kind: number, center: vector, yaw: number, size: number, width: number)
	startWarningCount += 1
	local warning = startWarnings[startWarningCount]
	if not warning then
		warning = { IsBoss = isBoss, Kind = kind, Center = center, Yaw = yaw, Size = size, Width = width }
		startWarnings[startWarningCount] = warning
		return
	end

	warning.IsBoss = isBoss
	warning.Kind = kind
	warning.Center = center
	warning.Yaw = yaw
	warning.Size = size
	warning.Width = width
end

-- A flier's feet's height over its floor this tick (TEnemy.Flight), and whether it lies stunned: its cruise height,
-- higher through its Pounce's wind-up until it leaves (LeaveShare), then diving faster and faster onto the floor as the
-- wind-up ends; on the floor for its StunSeconds after; on the floor while it climbs out of it on arrival.
local function flightLift(
	flight: TData.TEnemyFlight,
	instanceId: number,
	entity: any,
	data: TData.TEnemy,
	windingUp: TData.TEnemyAttack?,
	attackWindup: number
): (number, boolean)
	local cruise = flight.Height + flight.Spread * math.sin(instanceId * GOLDEN_ANGLE)
	if windingUp and windingUp.Kind == "Pounce" then
		local delay = windingUp.Delay
		local into = delay - attackWindup
		local leave = delay * (windingUp.LeaveShare or 0.3)
		if into < leave then
			local t = into / leave
			return cruise + flight.Rear * t * t * (3 - 2 * t), false
		end
		local s = clamp((into - leave) / max(delay - leave, 1e-3), 0, 1)
		return (cruise + flight.Rear) * (1 - s * s), false
	end

	if attackWindup < 0 then
		local last = data.Attacks[EnemyWorld:get(entity, Components.AttackIndex) or 0]
		local stun = if last and last.Kind == "Pounce" then last.StunSeconds else nil
		if stun and last.Cooldown + attackWindup < stun then return 0, true end
	elseif attackWindup > 0 and not windingUp then
		return 0, false
	end

	return cruise, false
end

-- Last tick's crowds round each target into crowdWay, normalised and weighed by their count (8 or more bodies: all of
-- it); this tick's are summed afresh.
local function settleCrowdWays()
	table.clear(crowdWay)
	for id, sum in crowdSum do
		local length = vector.magnitude(sum)
		crowdWay[id] = if length > 1e-6 then sum / length * min(length / 8, 1) else vector.zero
	end
	table.clear(crowdSum)
end

-- Every heated floor's heat fades a tick (CONGESTION_FADE), mirrored into `congestion`; false with no buffer the size
-- of the grid. A new buffer is a new map: the heat of the last one is dropped.
local function fadeCongestion(congestion: buffer, congestionMax: number): boolean
	if congestion ~= heatedBuffer then
		heatedBuffer = congestion
		table.clear(congestionHeat)
	end
	if not nav or buffer.len(congestion) < nav.NodeCount then
		table.clear(congestionHeat)
		return false
	end

	for heated, heat in congestionHeat do
		heat *= CONGESTION_FADE
		if heat < 1 then
			congestionHeat[heated] = nil
			writeu8(congestion, heated, 0)
		else
			congestionHeat[heated] = heat
			writeu8(congestion, heated, min(floor(heat), congestionMax))
		end
	end

	return true
end

local function bindNav()
	nav = ArenaCore.Nav
	local grid = nav
	if not grid then return end

	navLinks = grid.NodeLinks
	navHeights = grid.NodeHeight
	navCellFirst = grid.CellFirstNode
	navCellLayers = grid.CellLayerCount
	navBlocked = NavService.Blocked
	navWidth = grid.Width
	navDepth = grid.Depth
	navOriginX = grid.OriginX
	navOriginZ = grid.OriginZ
	navCell = grid.CellSize
	navHalfCell = grid.CellSize * 0.5
end

-- Moves every enemy in `query` one step. Returns how many it wrote to tick.Out*.
return function(query: any, tick: TTick, aggroCounts: { [number]: number }): number
	debug.profilebegin("EnemiesUpdate")
	startCount = 0
	startWarningCount = 0
	landedCount = 0
	fellCount = 0
	bindNav()
	settleCrowdWays()
	local grid = nav
	local congestion = NavService.Congestion
	local congestionMax = NavService.CONGESTION_MAX
	local hasCongestion = fadeCongestion(congestion, congestionMax)
	local characterFields = NavService.CharacterFields
	local barricadeField = NavService.BarricadeField
	local hasBarricadeField = barricadeField ~= nil and barricadeField.IsReady
	local charFeet = tick.CharacterFeet
	local lures = tick.Lures
	local watched = tick.Watched
	local sheltered = tick.Sheltered
	local hasSheltered = sheltered ~= nil and next(sheltered) ~= nil
	local focuses = tick.Focuses
	local hasFocuses = next(focuses) ~= nil
	local veers = tick.Veers
	local ways = tick.Ways
	local slows = tick.Slows
	local hastes = tick.Hastes
	local carries = tick.Carries
	local flees = tick.Flees
	local locks = tick.Locks
	local goals = tick.Goals
	local floors = tick.Floors
	local hasFlees = flees ~= nil and next(flees) ~= nil
	local barricadeCount = tick.BarricadeCount
	local barricadeCenters = tick.BarricadeCenters
	local barricadePulls = tick.BarricadePulls
	local dt = tick.Dt
	weaveClock += dt
	local mayStart = tick.MayStart
	local gravityStep = GRAVITY * dt
	local kForce = K_FORCE * dt
	local fallOutY = (if grid then grid.MinY else ArenaCore.FlatY) - FALL_OUT_DEPTH
	local outIds, outPositions, outYaws, outViews = tick.OutIds, tick.OutPositions, tick.OutYaws, tick.OutViews
	local outEveryTick = tick.OutEveryTick
	local viewSphereOf = EnemiesCore.ViewSphere
	local written = 0
	local hasTargets = next(charFeet) ~= nil or barricadeCount > 0
	local runs = tick.CharacterRuns
	local turns = tick.CharacterTurns
	local runTactics = tick.Tactics
	local targetTactics = tick.TargetTactics

	for
		entity,
		pos,
		velocity,
		force,
		radius,
		halfExtents,
		mass,
		attackWindup,
		attackCount,
		speed,
		yaw,
		instanceId,
		enemyData
	in query do
		local data = enemyData :: TData.TEnemy
		-- Part of the map (a crystal on the floor, or hung from the roof): it stands where it was put, whatever is under
		-- it, and is only told to who sees it. The crowd is pushed off it as off any prop. So does a giant in his pool
		-- (TEnemy.IsFixed), whose moves are all his own.
		if data.IsScenery or data.IsFixed then
			local kept: SpatialHash.RecordAABB? = HashRecords[entity] :: any
			if kept then
				kept.mass = mass
				kept.isStill = true
			end
			written += 1
			outIds[written] = instanceId
			outPositions[written] = pos
			outYaws[written] = yaw
			outViews[written] = viewSphereOf(data)
			-- (A giant's hand goes about, and is drawn where it is told.)
			outEveryTick[written] = data.IsFixed == true
			continue
		end
		local flight = data.Flight
		if hastes then
			speed *= hastes[entity] or 1
		end
		-- Its hash record: what its neighbours read of it (written at step 3), and what it left there last tick.
		local record: SpatialHash.RecordAABB? = HashRecords[entity] :: any
		-- A flier's feet are on its floor, its body in the air over them: every question of level asks its feet.
		local levelY = if flight and floors then floors[entity] or pos.y else pos.y
		local node = if grid then floorNode(pos.x, levelY, pos.z) else NO_NODE
		-- On a walled cell (a footprint walled under it): it walks out before anything else, and no wall holds it in.
		local isInside = node ~= NO_NODE and readu8(navBlocked, node) ~= 0
		-- Stalled in the queue last tick: its floor and the floor beside it cost the fields more (congestionHeat).
		if
			hasCongestion
			and node ~= NO_NODE
			and speed > 0
			and record
			and record.isQueued
			and not flight
			and not data.Boss
			and velocity.x * velocity.x + velocity.z * velocity.z < speed * speed * STALLED_SHARE * STALLED_SHARE
		then
			for d = 0, 4 do
				local heated = if d == 0 then node else readi32(navLinks, node * 32 + (d - 1) * 4)
				if heated == NO_NODE then continue end
				local heat = (congestionHeat[heated] or 0) + (if d == 0 then CONGESTION_HEAT else CONGESTION_HEAT * 0.5)
				congestionHeat[heated] = heat
				writeu8(congestion, heated, min(floor(heat), congestionMax))
			end
		end

		-- 1. Target. Path cost where the field can answer, flat distance where it cannot.
		local targetId = 0
		local targetX, targetY, targetZ = pos.x, pos.y, pos.z
		local bestScore = math.huge
		-- The chosen target's path cost itself, without the tally that spreads the crowd (AGGRO_SPREAD).
		local targetCost = math.huge
		local fallbackId = 0
		local fallbackSq = math.huge
		local fbX, fbY, fbZ = 0, 0, 0
		for id, feet in charFeet do
			local dx, dz = feet.x - pos.x, feet.z - pos.z
			local flatSq = dx * dx + dz * dz
			-- A lure is nothing to a body out of its reach, nor to a boss BossService has not baited with it: its moves
			-- go for a decoy once in a while, and its walk with them.
			local lureSq = lures[id]
			if lureSq and (flatSq > lureSq or data.Boss and not EnemyWorld:has(entity, Tags.Baited)) then continue end
			if flatSq < fallbackSq then
				fallbackSq = flatSq
				fallbackId = id
				fbX, fbY, fbZ = feet.x, feet.y, feet.z
			end

			local cost: number
			if flatSq <= POINT_BLANK_SQ and abs(feet.y - levelY) <= SAME_LEVEL then
				cost = sqrt(flatSq)
			else
				local field = characterFields[id]
				if field and field.IsReady and node ~= NO_NODE then
					local d = readu32(field.Dist, node * 4)
					if d == NAV_INF then continue end
					cost = d * COST_TO_STUDS
				else
					cost = sqrt(flatSq)
				end
			end

			local score = if lureSq then cost * LURE_PULL else cost * (1 + AGGRO_SPREAD * (aggroCounts[id] or 0))
			if score < bestScore then
				bestScore = score
				targetCost = cost
				targetId = id
				targetX, targetY, targetZ = feet.x, feet.y, feet.z
			end
		end

		-- Sent after one character: them, ahead of anyone nearer and of any barricade.
		local focusId = if hasFocuses then focuses[entity] else nil
		local focusFeet = if focusId then charFeet[focusId] else nil
		if focusId and focusFeet then
			bestScore = 0
			targetCost = 0
			targetId = focusId
			targetX, targetY, targetZ = focusFeet.x, focusFeet.y, focusFeet.z
		end

		local isFleeing = hasFlees and (flees :: { [any]: boolean })[entity] == true
		-- On an errand (sent after one character, running away, going to a grave): it makes its way through the crowd.
		local isOnErrand = if focusId or isFleeing or (goals and goals[entity]) then true else false
		if barricadeCount > 0 and not isFleeing then
			-- The field says how far the nearest barricade is by path; the nearest by line is the one to face.
			local nearestI, nearestSq = 0, math.huge
			for i = 1, barricadeCount do
				local center = barricadeCenters[i]
				local dx, dz = center.x - pos.x, center.z - pos.z
				local sq = dx * dx + dz * dz
				if sq < nearestSq then
					nearestSq = sq
					nearestI = i
				end
			end

			local cost = sqrt(nearestSq)
			if hasBarricadeField and node ~= NO_NODE then
				local d = readu32((barricadeField :: NavService.TNavField).Dist, node * 4)
				cost = if d == NAV_INF then math.huge else d * COST_TO_STUDS
			end
			if barricadePulls then
				cost *= barricadePulls[nearestI] or 1
			end

			if cost < bestScore then
				bestScore = cost
				targetId = -tick.BarricadeIds[nearestI]
				local center = barricadeCenters[nearestI]
				targetX, targetY, targetZ = center.x, center.y, center.z
			end
		end

		-- Nothing reachable: walk at the nearest player in a straight line and press against whatever is between.
		if targetId == 0 and fallbackId ~= 0 then
			targetId = fallbackId
			targetX, targetY, targetZ = fbX, fbY, fbZ
		end

		if targetId > 0 and not isFleeing then aggroCounts[targetId] = (aggroCounts[targetId] or 0) + 1 end
		if watched and speed > 0 and not isFleeing then
			local takers = watched[targetId]
			if takers then takers[#takers + 1] = entity end
		end
		local targetDome = if hasSheltered and targetId > 0
			then (sheltered :: { [number]: domes.TDome })[targetId]
			else nil

		-- 2. Steer: at where the target will be. FEET_LEAD ahead of them; a body cutting a runner off (Tactics.Lookahead)
		-- looks as far ahead as it takes it to get there (Reynolds' pursuit), none when it is already ahead of them on
		-- their way (it meets them as it is), and walks straight there when the line is clear.
		local run = if runs and targetId > 0 then runs[targetId] else nil
		local turn = if turns and targetId > 0 then turns[targetId] or 0 else 0
		-- How cleverly this body hunts its target: their pace's (TargetTactics), or the run's.
		local tactics = if targetTactics and targetId > 0 then targetTactics[targetId] or runTactics else runTactics
		local lookahead = if tactics then tactics.Lookahead else 0
		local trueX, trueZ = targetX - pos.x, targetZ - pos.z
		local trueLen = sqrt(trueX * trueX + trueZ * trueZ)
		local aimX, aimZ = targetX, targetZ
		local isCutting = false
		if run then
			aimX += run.x * FEET_LEAD
			aimZ += run.z * FEET_LEAD
			local runLen = sqrt(run.x * run.x + run.z * run.z)
			if
				lookahead > 0
				and attackWindup <= 0
				and runLen >= RUN_STILL
				and trueLen <= INTERCEPT_RANGE
				and trueLen > 1e-6
				and speed > 0
				and not flight
				and not data.Boss
				and not data.IsBoss
				and not data.StandOff
				and not isFleeing
				and abs(targetY - levelY) <= SAME_LEVEL
			then
				local ahead = max(0, -(trueX * run.x + trueZ * run.z) / (trueLen * runLen))
				local seconds = max((1 - ahead) * min(trueLen / speed, lookahead), FEET_LEAD)
				local cut = aheadOf(vectorCreate(targetX, targetY, targetZ), run, turn, seconds)
				local standY = if node ~= NO_NODE then readf32(navHeights, node * 4) else levelY
				if not grid or canWalk(pos.x, pos.z, cut.x, cut.z, standY) then
					aimX, aimZ = cut.x, cut.z
					isCutting = true
				end
			end
		end
		local toX, toZ = aimX - pos.x, aimZ - pos.z
		local toLen = sqrt(toX * toX + toZ * toZ)
		local walkDirX, walkDirZ
		if toLen > 1e-6 then
			walkDirX, walkDirZ = toX / toLen, toZ / toLen
		else
			walkDirX, walkDirZ = math.sin(yaw), math.cos(yaw)
		end

		local isPointBlank = isCutting or toLen <= POINT_BLANK and abs(targetY - levelY) <= SAME_LEVEL
		-- The route's field and this node's cost on it, kept for the walls below even when walking straight.
		local routeDist: buffer? = nil
		local routeHere = NAV_INF
		if grid and node ~= NO_NODE and targetId ~= 0 then
			local field = if targetId > 0 then characterFields[targetId] else barricadeField
			-- The crowd walks the cost that goes round the crowd (NavService's CrowdDist); a boss or an unstoppable body
			-- ploughs through it and a body on an errand makes its way, down the floor's own.
			local isCrowdRouted = not data.Boss and not data.IsBoss and not data.IsUnstoppable and not isOnErrand
			local dist = if field
					and isCrowdRouted
					and field.IsCrowdReady
				then field.CrowdDist
				elseif field and field.IsReady then field.Dist
				else nil
			local here = if dist then readu32(dist, node * 4) else NAV_INF
			if dist and here ~= NAV_INF then
				routeDist = dist
				routeHere = here
				-- Next to them with a wall between is not next to them: it goes round, by the field.
				if isPointBlank and not isCutting and targetId > 0 then
					isPointBlank = canWalk(pos.x, pos.z, targetX, targetZ, readf32(navHeights, node * 4))
				end
				-- Winding up a punch against a dome keeps facing straight into the dome at the player.
				if not isPointBlank and not (attackWindup > 0 and targetDome ~= nil) then
					local fx, fz = fieldDirection(dist, node)
					if fx ~= 0 or fz ~= 0 then
						walkDirX, walkDirZ = fx, fz
					end
				end
			end
		end

		-- Running away: from the nearest player, harder the nearer, on top of the way to its spot; with no spot, only away.
		if isFleeing and fallbackId ~= 0 then
			local awayX, awayZ = pos.x - fbX, pos.z - fbZ
			local awaySq = awayX * awayX + awayZ * awayZ
			local hasSpot = focusFeet ~= nil
			if awaySq > 1e-6 and (not hasSpot or awaySq < FLEE_PANIC_SQ and abs(fbY - levelY) <= SAME_LEVEL) then
				local away = sqrt(awaySq)
				local weight = if hasSpot then (FLEE_PANIC - away) / FLEE_PANIC * FLEE_PANIC_WEIGHT else 1
				local keep = if hasSpot then 1 else 0
				local bendX = walkDirX * keep + awayX / away * weight
				local bendZ = walkDirZ * keep + awayZ / away * weight
				local bend = sqrt(bendX * bendX + bendZ * bendZ)
				if bend > 1e-6 then
					walkDirX, walkDirZ = bendX / bend, bendZ / bend
				end
			end
		end

		local isWindingUp = attackWindup > 0
		local windingUp = if isWindingUp
			then data.Attacks[EnemyWorld:get(entity, Components.AttackIndex) :: number]
			else nil
		-- A ground warning stays where it was shown, so a body winding one up holds still on it: no momentum, crowd,
		-- wall or shove moves it, and it keeps the facing it aimed with.
		local isHeld = windingUp ~= nil and windingUp.Kind ~= "Melee"
		-- Climbing out of the floor or going back under (attack 0, EnemiesService.Spawn and Burrow): it keeps the facing it
		-- came with. Its walk's way swings between the field's links from tick to tick while it stands, and a face that
		-- followed it snapped round on its way out.
		local isInFloor = isWindingUp and windingUp == nil
		local lockedYaw = if locks then locks[entity] else nil
		local lift, isStunned = 0, false
		if flight then
			lift, isStunned = flightLift(flight, instanceId, entity, data, windingUp, attackWindup)
		end

		-- Its own spot first (an Embalmer's grave), straight at it.
		local goal = if goals and not isWindingUp then goals[entity] else nil
		local isAtGoal = false
		if goal then
			local gx, gz = goal.x - pos.x, goal.z - pos.z
			local goalLen = sqrt(gx * gx + gz * gz)
			if goalLen > GOAL_REACHED then
				walkDirX, walkDirZ = gx / goalLen, gz / goalLen
			else
				isAtGoal = true
			end
		end

		-- Keeping its distance: still where the way is clear and near enough, walking back from one too near, its face on
		-- its target throughout.
		local standOff = data.StandOff
		-- Whether the way is clear is the path's own cost. The tally on top of it reads as a wall in any real crowd, so a
		-- mummy that stands off comes on through one (as it was tuned); a creature holds its distance.
		local wayCost = if data.IsCreature then targetCost else bestScore
		local pace = 1
		local facesTarget = false
		local closing = if standOff and record then record.closing or 0 else 0
		if closing > 0 and record then record.closing = closing - 1 end
		local flank = data.Flank
		-- What keeps its distance or comes round the crowd needs the way clear to the eye as well.
		local sightReach = if flank then flank.From elseif standOff and data.IsCreature then standOff.Hold else 0
		local isBlind, corner = false, 0
		if record and sightReach > 0 then
			if targetId > 0 and trueLen <= sightReach and tick.IsBlind then
				isBlind = tick.IsBlind(entity, pos, vectorCreate(targetX, targetY, targetZ))
				corner = if isBlind then CORNER_TICKS else max((record.corner or 0) - 1, 0)
			end
			record.corner = corner
		end
		local isJustSeen = corner > CORNER_TICKS - UNSEEN_TICKS
		if
			standOff
			and closing == 0
			and not goal
			and targetId > 0
			and toLen > 1e-6
			and toLen <= standOff.Hold
			and abs(targetY - levelY) <= SAME_LEVEL
			and wayCost <= standOff.Hold * STAND_OFF_CLEAR
			-- A creature comes on until it sees them, and out of the corner it saw them from; too near, it stands
			-- instead.
			and not (data.IsCreature and (isBlind or isJustSeen and toLen >= standOff.Back))
		then
			facesTarget = true
			if toLen < standOff.Back and corner == 0 then
				local side = if toX * velocity.z - toZ * velocity.x >= 0 then 1 else -1
				if grid and node ~= NO_NODE then
					local standY = readf32(navHeights, node * 4)
					walkDirX, walkDirZ = wayBack(pos.x, pos.z, standY, toX / toLen, toZ / toLen, side)
				else
					walkDirX, walkDirZ = -toX / toLen, -toZ / toLen
				end
				pace = if walkDirX == 0 and walkDirZ == 0 then 0 else BACK_PACE
			else
				pace = 0
			end
		end

		-- Coming round the crowd (TEnemy.Flank): while it is near the line from its target to the middle of their crowd, its
		-- way is bent round them, away from that line, and standing off it goes on round. Off the last tick's crowd.
		if
			flank
			and closing == 0
			and not isJustSeen
			and targetId > 0
			and not goal
			and not isWindingUp
			and trueLen > 1e-6
			and trueLen <= flank.From
			and abs(targetY - levelY) <= SAME_LEVEL
			and wayCost <= trueLen * STAND_OFF_CLEAR
		then
			local ux, uz = -trueX / trueLen, -trueZ / trueLen
			local way = crowdWay[targetId] or vector.zero
			local crowd = vector.magnitude(way)
			if crowd > FLANK_CROWD and (way.x * ux + way.z * uz) / crowd > cos(math.rad(flank.Degrees)) then
				local across = way.x * uz - way.z * ux
				local side = if abs(across) > 0.05
					then (if across > 0 then 1 else -1)
					elseif instanceId % 2 == 0 then 1
					else -1
				local roundX, roundZ = -uz * side, ux * side
				if pace > 0 then
					local bendX = walkDirX * (1 - flank.Bend) + roundX * flank.Bend
					local bendZ = walkDirZ * (1 - flank.Bend) + roundZ * flank.Bend
					local bend = sqrt(bendX * bendX + bendZ * bendZ)
					-- Never into a wall: its way is the field's there, or it stood pressed to it while the crowd stood
					-- where it did.
					local lookX, lookZ = bendX / max(bend, 1e-6) * FLANK_LOOK, bendZ / max(bend, 1e-6) * FLANK_LOOK
					if bend > 1e-6 and (not grid or canWalk(pos.x, pos.z, pos.x + lookX, pos.z + lookZ, levelY)) then
						walkDirX, walkDirZ = bendX / bend, bendZ / bend
					end
				elseif
					not grid
					or canWalk(pos.x, pos.z, pos.x + roundX * FLANK_LOOK, pos.z + roundZ * FLANK_LOOK, levelY)
				then
					walkDirX, walkDirZ = roundX, roundZ
					pace = flank.Pace
				end
			end
		end

		-- A flier near its target circles it, drifting out to its Orbit, so it is seen flying and stays in reach to dive.
		if flight and not isWindingUp and not isStunned and targetId ~= 0 and toLen > 1e-6 and toLen < flight.Orbit then
			local sign = if instanceId % 2 == 0 then 1 else -1
			local inX, inZ = toX / toLen, toZ / toLen
			local out = (flight.Orbit - toLen) / flight.Orbit
			local cx, cz = -inZ * sign - inX * out, inX * sign - inZ * out
			local circle = sqrt(cx * cx + cz * cz)
			if circle > 1e-6 then
				walkDirX, walkDirZ = cx / circle, cz / circle
			end
		end

		if isInside then
			local outX, outZ = wayOut(pos.x, readf32(navHeights, node * 4), pos.z)
			if outX ~= 0 or outZ ~= 0 then
				walkDirX, walkDirZ = outX, outZ
			end
		end
		-- A zigzag either side of its way, each body on its own beat (TEnemy.Weave), straight in for the bite.
		local weave = data.Weave
		if weave and trueLen > weave.Straight and not isWindingUp and not goal and not isInside then
			local swing = math.sin((weaveClock / weave.Seconds + instanceId * SWING_SALT) * TAU)
			local bend = math.rad(weave.Degrees) * swing
			local c, s = cos(bend), math.sin(bend)
			walkDirX, walkDirZ = walkDirX * c + walkDirZ * s, walkDirZ * c - walkDirX * s
		end
		local isStill = isWindingUp or lockedYaw ~= nil or isStunned or isAtGoal
		local walkSpeed = if (hasTargets or isInside) and not isStill then speed * pace else 0
		local slow = if slows then slows[entity] else nil
		if slow then
			walkSpeed *= slow
		end

		-- Stuck behind the queue last tick: its way turns round the crowd, by as much as it was blocked, to the side of its
		-- target away from where the crowd round them stands (by id when it stands in the middle of it).
		if targetId > 0 and trueLen > 1e-6 and trueLen <= SURROUND_RANGE and abs(targetY - levelY) <= SAME_LEVEL then
			local ux, uz = -trueX / trueLen, -trueZ / trueLen
			crowdSum[targetId] = (crowdSum[targetId] or vector.zero) + vectorCreate(ux, 0, uz)
			local blocked = if record then record.blocked or 0 else 0
			if
				blocked > 0
				and walkSpeed > 0
				and not flight
				and not data.Boss
				and not data.IsBoss
				and not isWindingUp
				and not isOnErrand
				and trueLen > halfExtents.z + PLAYER_COLLISION_RADIUS + FRONT_REACH
			then
				local way = crowdWay[targetId] or vector.zero
				local across = way.x * uz - way.z * ux
				local side = if abs(across) > 0.05
					then (if across > 0 then 1 else -1)
					elseif instanceId % 2 == 0 then 1
					else -1
				local bend = blocked * GO_ROUND
				local roundX = walkDirX * (1 - bend) - uz * side * bend
				local roundZ = walkDirZ * (1 - bend) + ux * side * bend
				local roundLen = sqrt(roundX * roundX + roundZ * roundZ)
				if roundLen > 1e-6 then
					walkDirX, walkDirZ = roundX / roundLen, roundZ / roundLen
				end
			end
		end

		-- A boss turns at its TurnRate, slowing until it faces its way: a body this long cannot spin on the spot, so a
		-- player can get round to its tail.
		local bossKit = data.Boss
		local turnedYaw = yaw
		-- In a dart off its way it goes sideways or backwards on its legs, its face kept on its target.
		local veer = if bossKit then veers[entity] else nil
		local isSideways = veer ~= nil and veer ~= 0 and toLen > 1e-6
		if veer and isSideways then
			local c, s = cos(veer), math.sin(veer)
			walkDirX, walkDirZ = walkDirX * c + walkDirZ * s, walkDirZ * c - walkDirX * s
		end
		if bossKit and not isHeld then
			local wanted = if isSideways then atan2(toX, toZ) else atan2(walkDirX, walkDirZ)
			if ways and hasTargets then ways[entity] = wanted end
			local diff = (wanted - yaw + math.pi) % TAU - math.pi
			local maxTurn = math.rad(bossKit.TurnRate) * dt
			turnedYaw = yaw + clamp(diff, -maxTurn, maxTurn)
			if not isSideways then
				walkSpeed *= max(cos(wanted - turnedYaw), BOSS_TURN_CRAWL)
				-- It goes the way it faces: down the field's way while its face lags it reads as a slide off its walk
				-- (the field's gradient swings between its 8 links from cell to cell).
				walkDirX, walkDirZ = math.sin(turnedYaw), cos(turnedYaw)
			end
		end
		local walkVelX = walkDirX * walkSpeed
		local walkVelZ = walkDirZ * walkSpeed

		-- 3. Collide: other enemies, in one hash query that feeds both contact and separation.
		cbEntity = entity
		cbPos = pos
		cbRadius = radius
		-- On an errand it never yields and weighs ERRAND_WEIGHT times its mass to the crowd, which steps aside for it: in a
		-- player's full ring, giving way alone left it pinned there.
		cbMass = if isOnErrand then mass * ERRAND_WEIGHT else mass
		cbYields = not isOnErrand
		cbIsFront = targetId ~= 0 and trueLen <= halfExtents.z + PLAYER_COLLISION_RADIUS + FRONT_REACH
		if record then
			record.mass = cbMass
			record.isStill = speed <= 0
			record.isOverhead = data.IsOverhead
			record.vx = velocity.x
			record.vz = velocity.z
		end
		cbIsQueued = false
		cbBlocked = 0
		if trueLen > 1e-6 then
			cbToTargetX, cbToTargetZ = trueX / trueLen, trueZ / trueLen
		else
			cbToTargetX, cbToTargetZ = 0, 0
		end
		cbKForce = kForce
		cbWalkDirX, cbWalkDirZ = walkDirX, walkDirZ
		cbWalkVelX, cbWalkVelZ = walkVelX, walkVelZ
		cbSepX, cbSepZ = 0, 0
		cbShoveX, cbShoveZ = 0, 0
		cbStandOn = -math.huge
		cbIsFlier = flight ~= nil
		cbIsOverhead = data.IsOverhead == true
		cbStandX, cbStandZ = 0, 0
		-- Short of the separation ring's outer edge, where its push is weakest: reaching all of it cost 10% of the update
		-- and moved the crowd's spacing by nothing measurable (tools/lune/sim.luau, 2026-10-24).
		EnemiesSpatialHash:QueryRadius(pos.x, pos.z, (radius + CROWD_GAP) * SEP_RANGE, enemyCollisionCallback)
		-- A body on an errand counts as the queue to the rest, so they give way to it where it pushes on.
		if record then
			record.isQueued = speed > 0 and not cbIsOverhead and (not cbYields or cbIsFront or cbIsQueued)
			record.blocked = cbBlocked
		end
		walkVelX, walkVelZ = cbWalkVelX, cbWalkVelZ
		if cbStandOn ~= -math.huge and not bossKit and not isHeld and not flight then
			local offX, offZ = wayOffHeads(pos, radius, node, walkDirX, walkDirZ)
			if offX ~= 0 or offZ ~= 0 then
				walkDirX, walkDirZ = offX, offZ
				walkVelX, walkVelZ = offX * speed, offZ * speed
			end
		end
		-- Never back against its way while it walks one: a queue waits for room, where the push of those in front sent
		-- its tail walking back from a gap to the map's edge and held it there (sim.luau).
		local back = cbSepX * walkDirX + cbSepZ * walkDirZ
		if back < 0 and walkSpeed > 0 then
			cbSepX -= back * walkDirX
			cbSepZ -= back * walkDirZ
		end
		local sepMag2 = cbSepX * cbSepX + cbSepZ * cbSepZ
		if sepMag2 > 1e-8 then
			local sepMag = sqrt(sepMag2)
			local s = min(sepMag * SEP_STRENGTH, speed * SEP_MAX_FRAC) / sepMag
			walkVelX += cbSepX * s
			walkVelZ += cbSepZ * s
		end

		-- Smooth against last tick's velocity along the walk, before external forces, so a knockback is not damped
		-- against the chase; persisted forward momentum is capped to the body's own speed when no force acts.
		local hasForce = force.x ~= 0 or force.y ~= 0 or force.z ~= 0
		local forward = max(0, velocity.x * walkDirX + velocity.z * walkDirZ)
		if not hasForce then forward = min(forward, speed) end
		local alpha = if veer then DART_ALPHA else VEL_ALPHA
		walkVelX = walkDirX * forward * (1 - alpha) + walkVelX * alpha
		walkVelZ = walkDirZ * forward * (1 - alpha) + walkVelZ * alpha
		local preCap = speed * 1.5
		local preMag = sqrt(walkVelX * walkVelX + walkVelZ * walkVelZ)
		if preMag > preCap then
			walkVelX *= preCap / preMag
			walkVelZ *= preCap / preMag
		end
		local shoveMag = sqrt(cbShoveX * cbShoveX + cbShoveZ * cbShoveZ)
		if shoveMag > 1e-6 then
			local shove = min(shoveMag, speed) / shoveMag
			walkVelX += cbShoveX * shove
			walkVelZ += cbShoveZ * shove
		end

		local invMass = if mass > 0 then 1 / mass else 1
		if hasForce then
			walkVelX += force.x * invMass
			walkVelZ += force.z * invMass
		end

		-- Players' bodies: stack against them instead of walking inside.
		local pMin = halfExtents.z + PLAYER_COLLISION_RADIUS
		for _, feet in charFeet do
			local pdx = pos.x - feet.x
			local pdz = pos.z - feet.z
			local pdist2 = pdx * pdx + pdz * pdz
			if pdist2 >= pMin * pMin or pdist2 <= 1e-6 or cbIsOverhead then continue end
			if abs(feet.y - pos.y) > SAME_LEVEL then continue end
			local pdist = sqrt(pdist2)
			local pen = pMin - pdist
			local pScale = kForce * pen * pen / pdist
			walkVelX += pScale * pdx
			walkVelZ += pScale * pdz
		end

		-- Walls: a neighbour cell this floor has no open link into (a cliff, a post, a ledge too high to drop, a
		-- barricade) is a square to slide along. The into-wall part of the velocity is projected out.
		-- A ledge the route does not drop off is one too, unless a force is shoving the body: an open-sided stair
		-- otherwise sheds its climbers into the pit beside it, pushed off by the crowd or walking straight off its side
		-- at a player on the rim, and they climb and fall in a loop.
		if grid and node ~= NO_NODE and not isInside then
			local wallRadius = radius * WALL_RADIUS_SCALE
			local held = if record then record.held or 0 else 0
			if held > HELD_FROM then
				wallRadius *= 1 - (1 - HELD_WIDTH) * min((held - HELD_FROM) / HELD_OVER, 1)
			end
			local cell = readu32(grid.NodeCell, node * 4)
			local cellX = cell % navWidth
			local cellZ = cell // navWidth
			local ledgeY = readf32(navHeights, node * 4) - LEDGE_DROP
			local holdsLedges = routeDist ~= nil and not hasForce
			-- The four straight ways come first (ArenaCore.DX), so each diagonal knows the two cells beside it.
			local openMask = 0
			for d = 1, 8 do
				local link = readi32(navLinks, node * 32 + (d - 1) * 4)
				local isLink = link ~= NO_NODE and readu8(navBlocked, link) == 0
				local isOpen = isLink
					and (
						not holdsLedges
						or readf32(navHeights, link * 4) >= ledgeY
						or readu32(routeDist :: buffer, link * 4) < routeHere
					)
				if isOpen then
					if d <= 4 then
						openMask += bit32.lshift(1, d - 1)
					end
					continue
				end
				-- A step down with open floor on both sides of it is inside the floor, no edge to fall off: walled, its
				-- corner and the side of a stair caught a wide body walking down beside the stair's open side and held
				-- it there, and the crowd behind it (the Baseplate's tower stairs, tools/lune/stairs.luau).
				local sides = DIAGONAL_SIDES[d]
				if sides ~= 0 then
					local isOutside = bit32.band(openMask, sides) == sides
					if isLink and isOutside then continue end
					-- Past a wall beside it, the next cell of that same wall: its corner is no corner, and taken for
					-- one it held a wide body from going on along a way one cell wide, both walls' at once, for good.
					if not isOutside then continue end
				end
				local wx = navOriginX + (cellX + DIR_DX[d]) * navCell
				local wz = navOriginZ + (cellZ + DIR_DZ[d]) * navCell
				local wnx, wnz, pen = resolveCircleSquare(pos.x, pos.z, wallRadius, wx, wz, navHalfCell)
				if pen <= 0 then continue end
				local into = walkVelX * wnx + walkVelZ * wnz
				if into < 0 then
					walkVelX -= into * wnx
					walkVelZ -= into * wnz
				end

				walkVelX += kForce * wnx * pen * 0.5
				walkVelZ += kForce * wnz * pen * 0.5
			end
		end

		local mag = sqrt(walkVelX * walkVelX + walkVelZ * walkVelZ)
		local cap = if carries and carries[entity] then CARRIED_SPEED_CAP else SPEED_CAP
		if mag > cap then
			walkVelX *= cap / mag
			walkVelZ *= cap / mag
		end

		-- A body carried through its wind-up (a crowd body's Pounce in the air) goes where it is taken.
		if isHeld and not (carries and carries[entity]) then
			walkVelX, walkVelZ = 0, 0
		end

		-- 4. Gravity onto whichever is higher: the floor it can step onto here, or a body it stands on.
		local groundY = cbStandOn
		if grid then
			if node ~= NO_NODE then groundY = max(groundY, readf32(navHeights, node * 4)) end
		else
			groundY = max(groundY, ArenaCore.FlatY)
		end

		local vy = max(velocity.y - gravityStep, MAX_FALL_SPEED)
		if force.y ~= 0 then
			vy += force.y * invMass
		end

		local newY = pos.y + vy * dt
		if newY <= groundY then
			newY = groundY
			vy = 0
		end
		-- A flier rides its lift over its own floor, climbing at its Climb and dropping as fast as its dive goes; no
		-- gravity, no heads.
		if flight then
			local floorY = if node ~= NO_NODE
				then readf32(navHeights, node * 4)
				elseif grid then levelY
				else ArenaCore.FlatY
			if floors then floors[entity] = floorY end
			local wantY = floorY + lift
			newY = if wantY > pos.y then min(wantY, pos.y + flight.Climb * dt) else wantY
			vy = 0
		end

		local newX, newZ = pos.x + walkVelX * dt, pos.z + walkVelZ * dt
		-- The walls above are a spring, and a crowd or a knock can carry a body through one: into the side of a stair, a
		-- post, off the map's edge into water, into a walled footprint (a statue, the totem, a mound, a crystal). So a
		-- step that crosses floor this body cannot stand on, or a walled cell, is refused, one axis at a time so it
		-- slides along the edge instead of stopping dead. Measured from the floor it stands on, not its feet, so a jump
		-- or a knock-up cannot carry it in.
		if grid and node ~= NO_NODE and not isInside then
			-- Asked of the position as it is stored, rounded to a float: squeezed to the edge of a cell, a body passed just
			-- short of it, was stored on it, over no floor, and fell through the map.
			local stored = vectorCreate(newX, 0, newZ)
			newX, newZ = stored.x, stored.z
			local standY = readf32(navHeights, node * 4)
			local px, pz = pos.x, pos.z
			if not canWalk(px, pz, newX, newZ, standY, newY) then
				-- One axis kept at most, the longer when both are open, so it keeps the most of its step.
				local canX = canWalk(px, pz, newX, pz, standY, newY)
				local canZ = canWalk(px, pz, px, newZ, standY, newY)
				local keepsX = canX and (not canZ or abs(newX - px) >= abs(newZ - pz))
				if not keepsX then
					newX = px
					walkVelX = 0
				end
				if keepsX or not canZ then
					newZ = pz
					walkVelZ = 0
				end
			end
		end

		local newPos = vectorCreate(newX, newY, newZ)
		if record and grid and not bossKit then
			local held, heldX, heldZ = record.held or 0, record.heldX, record.heldZ
			local isHeldUp = walkSpeed > 0 and not cbIsQueued and not cbIsFront and not hasForce
			local isThere = heldX
				and heldZ
				and (newX - heldX) * (newX - heldX) + (newZ - heldZ) * (newZ - heldZ) < HELD_WITHIN * HELD_WITHIN
			if isHeldUp and isThere then
				record.held = min(held + 1, HELD_FROM + HELD_OVER)
			else
				record.heldX, record.heldZ = newX, newZ
				if held > 0 then record.held = max(held - HELD_BACK, 0) end
			end
		end
		if standOff and record then
			local idleX, idleZ = record.idleX, record.idleZ
			local isThere = idleX
				and idleZ
				and (newX - idleX) * (newX - idleX) + (newZ - idleZ) * (newZ - idleZ) < IDLE_WITHIN * IDLE_WITHIN
			if not isThere or attackWindup > 0 then
				record.idle, record.idleX, record.idleZ = 0, newX, newZ
			elseif
				targetId > 0
				and not goal
				and not isStunned
				and not cbIsQueued
				and not cbIsFront
				and not hasForce
			then
				-- (A tick it could have attacked from takes nothing off: at a corner it sees them every other one.)
				local isUseless = isBlind
					or toLen < standOff.Back
					or sightReach == 0
						and tick.IsBlind ~= nil
						and tick.IsBlind(entity, pos, vectorCreate(targetX, targetY, targetZ))
				local idle = (record.idle or 0) + if isUseless then 1 else 0
				record.idle = idle
				if isUseless and idle >= IDLE_FROM and closing == 0 then record.closing = CLOSING end
			end
		end
		if newY < fallOutY then
			fellCount += 1
			fellEntity[fellCount] = entity
		end

		-- 5. Attacks.
		local isTimed = tactics ~= nil and isPicked(instanceId, SWING_SALT, tactics.SwingTimed)
		local swingReach = if tactics and isTimed then tactics.SwingReach else 0
		local attacks = data.Attacks
		local newWindup = attackWindup
		local newCount = attackCount
		-- A boss's attacks are BossService's: its AttackWindup is only whether it is busy (held) or free to walk.
		if data.IsBoss then
			newWindup = attackWindup
		elseif attackWindup > 0 then
			newWindup = attackWindup - dt
			if newWindup <= 0 then
				if windingUp and windingUp.Kind == "Melee" then
					local hits = sweepSwing(tick, newPos, walkDirX, walkDirZ, halfExtents, windingUp.Range + swingReach)
					for i = 1, hits do
						landedCount += 1
						landedEntity[landedCount] = entity
						landedTarget[landedCount] = swingHits[i]
						landedScale[landedCount] = windingUp.DamageScale
					end
				end

				-- Nothing winding up was a body climbing out of the floor (TEnemy.RiseSeconds): it goes at once.
				newWindup = if windingUp then -windingUp.Cooldown else 0
			end
		elseif attackWindup < 0 then
			newWindup = min(attackWindup + dt, 0)
		elseif targetId ~= 0 and not lockedYaw then
			-- The next attack in the pattern whose condition holds now. Against a player inside a dome, only melee
			-- swings fire (punching the dome's wall); area warnings stay off it.
			local count = #attacks
			local isSameLevel = abs(targetY - levelY) <= SAME_LEVEL
			for offset = 0, count - 1 do
				local index = (attackCount + offset) % count + 1
				local attack = attacks[index]
				local isReady: boolean
				if targetDome then
					isReady = attack.Kind == "Melee"
						and (
							(not isInside and canReachDome(targetDome, newPos, halfExtents, attack.Range, grid ~= nil))
							or sweepSwing(tick, newPos, walkDirX, walkDirZ, halfExtents, attack.Range) > 0
						)
				elseif attack.Kind == "Melee" then
					isReady = sweepSwing(tick, newPos, walkDirX, walkDirZ, halfExtents, attack.Range + swingReach) > 0
					-- A clever body (Tactics.SwingTimed) swings at a runner its blow will have in reach as it lands.
					if not isReady and isTimed and run and targetId > 0 and isSameLevel then
						local there = aheadOf(vectorCreate(targetX, targetY, targetZ), run, turn, attack.Delay)
						local ax, az = there.x - newPos.x, there.z - newPos.z
						local reach = halfExtents.z + PLAYER_COLLISION_RADIUS + attack.Range + swingReach
						isReady = ax * ax + az * az <= reach * reach
					end
				elseif attack.Kind == "Wrap" then
					-- Started by the graves it stands near, never by its target (EnemyAttacksService).
					isReady = false
				elseif attack.AtTarget then
					-- Its spot, and whether it has one in reach, are picked below.
					isReady = isSameLevel
				else
					isReady = isSameLevel and trueLen <= attack.Range and trueLen >= (attack.MinRange or 0)
					-- A long wind-up round the body starts as a runner comes on (Tactics.EarlyWindupFrom): where their
					-- run carries them as it lands is in its reach.
					if
						not isReady
						and isSameLevel
						and run
						and tactics
						and attack.Delay >= tactics.EarlyWindupFrom
						and run.x * (newPos.x - targetX) + run.z * (newPos.z - targetZ) > 0
					then
						local there = aheadOf(vectorCreate(targetX, targetY, targetZ), run, turn, attack.Delay)
						local ax, az = there.x - newPos.x, there.z - newPos.z
						isReady = ax * ax + az * az <= attack.Range * attack.Range
					end
				end
				if not isReady then continue end
				if attack.Kind == "Own" and mayStart and not mayStart(entity, index, attack, targetId) then continue end
				local center = newPos
				-- It faces its target from the first frame of the wind-up.
				local faceYaw = if trueLen > 1e-6 then atan2(trueX, trueZ) else atan2(walkDirX, walkDirZ)
				-- A creature's own move with no area of its own keeps off nobody's warning: its kind warns as it goes.
				if attack.Kind ~= "Melee" and (attack.Kind ~= "Own" or attack.Radius) then
					local isBoss = data.IsBoss == true
					local kind, size, width = TelegraphCore.ShapeOf(attack)
					local feet = vectorCreate(targetX, targetY, targetZ)
					if attack.Kind == "Charge" and tactics and targetId > 0 then
						faceYaw = chargeYaw(newPos, feet, run, turn, attack, tactics.ChargeLeadDeg)
					end
					if attack.AtTarget then
						-- The first spot free, on standable floor and in its reach (Range, MinRange); none: not yet. It
						-- waits too while the first spot, where their run takes them, is out of reach: the others only
						-- cut off ways out of that one, and alone they land where the runner has been.
						local spotCount = if tactics and isPicked(instanceId, AIM_SALT, tactics.AimAhead)
							then fillSpots(
								feet,
								run,
								turn,
								attack.Delay,
								tactics.Cover,
								if instanceId % 2 == 0 then 1 else -1
							)
							else fillSpots(if run then feet + run * FEET_LEAD else feet, nil, 0, 0, 0, 1)
						local minRange = attack.MinRange or 0
						local found: vector? = nil
						for i = 1, spotCount do
							local spot = spots[i]
							local sx, sz = spot.x - newPos.x, spot.z - newPos.z
							local reach = sqrt(sx * sx + sz * sz)
							if reach > attack.Range or reach < minRange then
								if i == 1 then break end
								continue
							end
							local spotY = spot.y
							if grid then
								local spotNode = floorNode(spot.x, targetY, spot.z)
								if spotNode == NO_NODE or readu8(navBlocked, spotNode) ~= 0 then continue end
								spotY = readf32(navHeights, spotNode * 4)
							end
							local at = vectorCreate(spot.x, spotY, spot.z)
							local spotYaw = if reach > 1e-6 then atan2(sx, sz) else faceYaw
							if isAreaTaken(tick, isBoss, kind, at, spotYaw, size, width, at) then continue end
							found = at
							faceYaw = spotYaw
							break
						end
						if not found then continue end
						center = found
					elseif isAreaTaken(tick, isBoss, kind, center, faceYaw, size, width, feet) then
						continue
					end
					addStartWarning(isBoss, kind, center, faceYaw, size, width)
				end

				newWindup = attack.Delay
				newCount = attackCount + offset + 1
				EnemyWorld:set(entity, Components.AttackIndex, index)
				startCount += 1
				startEntity[startCount] = entity
				startIndex[startCount] = index
				startAttack[startCount] = attack
				startCenter[startCount] = center
				startTarget[startCount] = targetId

				walkDirX, walkDirZ = math.sin(faceYaw), cos(faceYaw)

				break
			end
		end

		-- Facing is where it WANTS to go, not its position delta: a knocked-back body keeps facing its target.
		local newYaw = if lockedYaw
			then lockedYaw
			elseif isHeld or isInFloor or bossKit or isStunned then turnedYaw
			elseif facesTarget then atan2(toX, toZ)
			else atan2(walkDirX, walkDirZ)

		EnemyWorld:set(entity, Components.Position, newPos)
		EnemyWorld:set(entity, Components.Velocity, vectorCreate(walkVelX, vy, walkVelZ))
		EnemyWorld:set(entity, Components.AttackWindup, newWindup)
		if newCount ~= attackCount then EnemyWorld:set(entity, Components.AttackCount, newCount) end
		EnemyWorld:set(entity, Components.Yaw, newYaw)
		EnemiesSpatialHash:Update(entity, newPos)

		written += 1
		outIds[written] = instanceId
		outPositions[written] = newPos
		outYaws[written] = newYaw
		outViews[written] = viewSphereOf(data)
		outEveryTick[written] = data.IsBoss == true or data.Boss ~= nil or data.Treasure ~= nil
	end

	for i = 1, startCount do
		tick.OnAttackStarted(startEntity[i], startIndex[i], startAttack[i], startCenter[i], startTarget[i])
		startEntity[i] = nil
	end

	for i = 1, landedCount do
		tick.OnSwingLanded(landedEntity[i], landedTarget[i], landedScale[i])
		landedEntity[i] = nil
	end

	for i = 1, fellCount do
		tick.OnFellOut(fellEntity[i])
		fellEntity[i] = nil
	end

	debug.profileend()
	return written
end
