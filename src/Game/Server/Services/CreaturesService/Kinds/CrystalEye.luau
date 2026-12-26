-- The Crystal Eye's beam: a straight line from its feet the way it faced as it began, cut where a wall stops it, warned of
-- for FIRE_AT and burning for BURN after. Whoever stands in it as it fires, or walks into it while it burns, is burned once.
-- Killed, thrown or calmed before its end it stops there and hurts nobody more. Times are its Beam clip's own; the attack
-- holds the body on the line until the clip lets go. Its stab is plain data.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DefenseService = require(ServerScriptService.Server.Services.DefenseService)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyAttacksService = require(ServerScriptService.Server.Services.EnemyAttacksService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local TData = require(ReplicatedStorage.Types.TData)

local LINE = ETelegraphs.Line

local Tune = table.freeze({
	-- The clip's own: it fires this far in, and stops this long after.
	FIRE_AT = 1.2,
	BURN = 0.8,
	-- How high over the floor the beam runs (the pupil, crouched): what is lower is no cover.
	HEIGHT = 3.2,
	-- One player is aimed at no oftener than this however many eyes watch them, so there is never more than one beam
	-- burning on them and the next one's warning comes as this one dies: a line of eyes takes turns.
	TARGET_GAP = 1.7,
	-- A clear look at its target is asked for (a ray) at most this often a body.
	LOOK_EVERY = 0.35,
	-- Whoever it burns is thrown along it and up (studs a second).
	KNOCK_ALONG = 24,
	KNOCK_UP = 16,
	-- A defense is in the line when its middle is this close to it (EnemyAttacksService's own).
	DEFENSE_REACH = 1.5,
})

type TBeam = {
	From: vector,
	Yaw: number,
	Direction: vector,
	Length: number,
	Width: number,
	-- The nav nodes it covers, the warning's own (TelegraphCore); nil with no grid under it.
	Footprint: { [number]: boolean }?,
	FireAt: number,
	EndAt: number,
	DamageScale: number,
	HasFired: boolean,
	Hit: { [any]: boolean },
}

local CrystalEye: Types.TCreatureKind = {}

local beams: { [any]: TBeam } = {}
-- When each target may be aimed at again, by its id, and each eye may look for its target again.
local aimedUntil: { [number]: number } = {}
local lookAt: { [any]: number } = {}
-- Its warning as EnemyAttacksService shows it: a Charge's line only warns, and the burning here does the hitting.
local warningOf: { [TData.TEnemyAttack]: TData.TEnemyAttack } = {}
local reusableDefenses: { number } = {}

local function warningFor(attack: TData.TEnemyAttack): TData.TEnemyAttack
	local warning = warningOf[attack]
	if warning then return warning end
	local made = table.clone(attack)
	made.Kind = "Charge"
	table.freeze(made)
	warningOf[attack] = made
	return made
end

-- `entity`'s beam over before its time: its warning taken back if it is still up, and everybody told.
local function stop(entity: any, isKilled: boolean)
	beams[entity] = nil
	EnemyAttacksService.Drop(entity)
	EnemiesService.Act(entity, ECreatureActs.EyeStopped, nil, nil, 0, if isKilled then 1 else 0, true)
end

function CrystalEye.MayStart(entity: any, _: number, attack: TData.TEnemyAttack, targetId: number): boolean
	-- Never at a barricade: it walks up to one and stabs it.
	if targetId <= 0 then return false end
	local now = TimeCore.EnemyClock
	local busyUntil = aimedUntil[targetId]
	if busyUntil and now < busyUntil then return false end
	local lookedAt = lookAt[entity]
	if lookedAt and now < lookedAt then return false end

	local feet = EnemyMovementService.Feet()[targetId]
	local position = EnemyWorld:get(entity, Components.Position)
	if not feet or not position then return false end
	-- Asked of one still running into its Range too (Tactics.EarlyWindupFrom).
	local flat = vector.create(feet.x - position.x, 0, feet.z - position.z)
	local distance = vector.magnitude(flat)
	if distance > attack.Range then return false end

	lookAt[entity] = now + Tune.LOOK_EVERY
	local up = vector.create(0, Tune.HEIGHT, 0)
	return Shared.CanSee(position + up, feet + up, 0.5)
end

function CrystalEye.Started(entity: any, _: number, attack: TData.TEnemyAttack, _: vector, targetId: number)
	local from = EnemyWorld:get(entity, Components.Position)
	local feet = EnemyMovementService.Feet()[targetId]
	if not from or not feet then return end
	local now = TimeCore.EnemyClock
	aimedUntil[targetId] = now + Tune.TARGET_GAP

	-- At where their run has them as it fires: one who runs on without looking is burned, one who turns is not.
	local aim = EnemyMovementService.AheadOf(targetId, feet, Tune.FIRE_AT)
	local yaw = math.atan2(aim.x - from.x, aim.z - from.z)
	EnemyWorld:set(entity, Components.Yaw, yaw)

	local direction = Shared.WayOf(yaw)
	local up = vector.create(0, Tune.HEIGHT, 0)
	local longest = attack.Radius or 40
	local length = math.max(Shared.Sight(from + up, from + up + direction * longest), 4)
	local width = attack.Width or 4
	local footprint = {}
	local floorY = TelegraphCore.Footprint(ArenaCore.Nav, LINE, from, yaw, length, width, footprint)
	EnemyAttacksService.Telegraph(entity, warningFor(attack), from, yaw, Tune.FIRE_AT, length)

	beams[entity] = {
		From = from,
		Yaw = yaw,
		Direction = direction,
		Length = length,
		Width = width,
		Footprint = if floorY then footprint else nil,
		FireAt = now + Tune.FIRE_AT,
		EndAt = now + Tune.FIRE_AT + Tune.BURN,
		DamageScale = attack.DamageScale,
		HasFired = false,
		Hit = {},
	}
	EnemiesService.Act(entity, ECreatureActs.EyeBeam, from, from + direction * length, Tune.FIRE_AT, 0, true)
end

function CrystalEye.Removing(entity: any, isKilled: boolean)
	lookAt[entity] = nil
	if beams[entity] then stop(entity, isKilled) end
end

local function hitDefenses(entity: any, beam: TBeam)
	local damage = (EnemyWorld:get(entity, Components.Damage) or 0) * beam.DamageScale
	table.clear(reusableDefenses)
	for _, id in DefenseService.GetInRadius(beam.From, beam.Length + beam.Width, reusableDefenses) do
		local at = DefenseService.GetPosition(id)
		if not at then continue end
		local x, z = TelegraphCore.ToLocal(beam.From, beam.Yaw, at)
		if TelegraphCore.Distance(LINE, beam.Length, beam.Width, x, z) > Tune.DEFENSE_REACH then continue end
		DefenseService.Damage(id, damage, entity)
	end
end

-- The eye and beam burnCharacter is asked for: one function for all, no closure a beam a frame.
local burningEntity: any = nil
local burning: TBeam? = nil

local function burnCharacter(characterEntity: any, feet: vector)
	local beam = burning
	if not beam or beam.Hit[characterEntity] then return end
	local isInside =
		TelegraphCore.IsInside(ArenaCore.Nav, beam.Footprint, LINE, beam.From, beam.Yaw, beam.Length, beam.Width, feet)
	-- In a dome nothing reaches them, the throw neither.
	if not isInside or (domes.IsAny() and domes.Shelter(feet :: any)) then return end
	beam.Hit[characterEntity] = true
	EnemiesService.Act(burningEntity, ECreatureActs.EyeBurned, feet + vector.create(0, 3, 0))
	Shared.Knock(characterEntity, beam.Direction * Tune.KNOCK_ALONG + vector.create(0, Tune.KNOCK_UP, 0))
	Shared.Hurt(characterEntity, burningEntity, beam.DamageScale)
end

function CrystalEye.Step(now: number)
	for targetId, untilAt in aimedUntil do
		-- One from before the run started over (and the clock with it) would hold until the clock is back there.
		if now >= untilAt or untilAt > now + Tune.TARGET_GAP then aimedUntil[targetId] = nil end
	end

	for entity, beam in beams do
		-- Held on its line by the attack's own wind-up: with none left it was thrown off it or calmed
		-- (EnemyMovementService.Throw, an ability's Calm).
		local windup = EnemyWorld:get(entity, Components.AttackWindup)
		if not windup or windup <= 0 then
			stop(entity, false)
			continue
		end
		if now < beam.FireAt then continue end
		if now >= beam.EndAt then
			beams[entity] = nil
			continue
		end
		if not beam.HasFired then
			beam.HasFired = true
			hitDefenses(entity, beam)
		end
		burningEntity, burning = entity, beam
		Shared.EachCharacter(burnCharacter)
	end
	burningEntity, burning = nil, nil
end

return CrystalEye
