-- Midnight Ride: the Witch mounts her broom and flies over the team (her own client flies the body: AbilityController's
-- MidnightRide; the server follows the root). Its first pass is a wave of light from where she takes off, healing each
-- teammate to full as it reaches them; then her trail rains sparks that heal every teammate under her, and Potion Toss
-- is free, quick and throws two bottles (Empower, the PotionToss kind alone). Its numbers are WitchCore.Ride's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local RideTune = WitchCore.Ride
local FLAT = Vector3.new(1, 0, 1)
local EMPOWERED_KINDS: { [TData.TAbilityKind]: true } = table.freeze({ PotionToss = true })

type TRide = {
	Caster: Types.TCaster,
	Ability: TData.TAbility,
	-- The field's clock the mount ends (the wave leaves) and the ride does, and the next sparks.
	FlyAt: number,
	EndsAt: number,
	SparkAt: number,
	-- The teammates the wave has still to reach, and the clock it reaches each.
	Waiting: { [Player]: number },
}

local MidnightRide = {}

local rides: { [Player]: TRide } = {}
-- Scratch, reused.
local standing: { Types.TCaster } = {}

local function finish(ride: TRide)
	local player = ride.Caster.Player
	if rides[player] ~= ride then return end
	rides[player] = nil
	Empower.Set(player, nil)
	ServerNetworkAbilities.RideEnded.FireAll(ride.Caster.InstanceId)
end

-- The wave reaches whoever it is due at: healed to full.
local function sweep(ride: TRide, now: number)
	local field = Field.Get()
	local reached: { number }? = nil
	for _, ally in field.Standing(standing) do
		local dueAt = ride.Waiting[ally.Player]
		if not dueAt or now < dueAt then continue end
		ride.Waiting[ally.Player] = nil
		local _, max = field.HealthOf(ally.Player)
		field.Heal(ally.Player, max)
		reached = reached or {}
		table.insert(reached :: { number }, ally.InstanceId)
	end
	if reached then ServerNetworkAbilities.RideHealed.FireAll(ride.Caster.InstanceId, reached, true) end
end

-- Its sparks: every hurt teammate but her whose feet are within Radius of the ground under her, and not far under her.
local function rain(ride: TRide, root: BasePart)
	local field = Field.Get()
	local ability = ride.Ability
	local amount = (ability.Heal or 0) * RideTune.SPARK_TICK
	local over = root.Position
	local healed: { number }? = nil
	for _, ally in field.Standing(standing) do
		if ally.Player == ride.Caster.Player then continue end
		local offset = ally.Root.Position - over
		if (offset * FLAT).Magnitude > ability.Radius or offset.Y < -RideTune.SPARK_DOWN then continue end
		local health, max = field.HealthOf(ally.Player)
		if health >= max then continue end
		field.Heal(ally.Player, amount)
		healed = healed or {}
		table.insert(healed :: { number }, ally.InstanceId)
	end
	if healed then ServerNetworkAbilities.RideHealed.FireAll(ride.Caster.InstanceId, healed, false) end
end

function MidnightRide.Cast(caster: Types.TCaster, ability: TData.TAbility, _: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local flyAt = now + RideTune.MOUNT
	local endsAt = flyAt + ability.Duration
	local from = caster.Root.Position
	local waiting = {}
	for _, ally in field.Standing(standing) do
		local distance = ((ally.Root.Position - from) * FLAT).Magnitude
		waiting[ally.Player] = flyAt + distance / RideTune.WAVE_SPEED
	end

	rides[caster.Player] = {
		Caster = caster,
		Ability = ability,
		FlyAt = flyAt,
		EndsAt = endsAt,
		SparkAt = flyAt,
		Waiting = waiting,
	}
	Empower.Set(caster.Player, {
		Since = now,
		Until = endsAt,
		Size = 1,
		Cooldown = ability.EmpoweredCooldown or 0,
		Passives = nil,
		Kinds = EMPOWERED_KINDS,
	})
	ServerNetworkAbilities.RideStarted.FireAll(caster.InstanceId, ability.Duration)
end

function MidnightRide.Step(now: number, _: number, _: number)
	local field = Field.Get()
	for _, ride in rides do
		local root = field.Root(ride.Caster.CharacterEntity)
		if not root or now >= ride.EndsAt then
			finish(ride)
			continue
		end
		if next(ride.Waiting) then sweep(ride, now) end
		if now < ride.SparkAt then continue end
		ride.SparkAt += RideTune.SPARK_TICK
		rain(ride, root)
	end
end

function MidnightRide.IsOut(player: Player): boolean
	return rides[player] ~= nil
end

function MidnightRide.Clear()
	for _, ride in rides do
		finish(ride)
	end
end

function MidnightRide.PlayerLeft(player: Player)
	local ride = rides[player]
	if ride then finish(ride) end
end

return MidnightRide :: Types.TKind
