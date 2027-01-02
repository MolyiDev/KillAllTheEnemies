-- Fire Breath: a cone of fire out of the caster's chest (or their dragon's mouth: Fires.SetSource) for the ability's
-- Duration, swept after the camera while they go on shooting. What it reaches burns, and the floor it passes burns on
-- (Fires). This kind steps the dragons' fires for every ability that lays one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local Field = require(script.Parent.Parent.Field)
local Fires = require(script.Parent.Parent.Fires)
local DragonFireCore = require(ReplicatedStorage.GlobalShared.Core.DragonFireCore)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkFire = NetworkClasses.Server.DragonFire
local ClientNetworkFire = NetworkClasses.Client.DragonFire
local Breath = DragonFireCore.Breath

-- `Way` is where it goes now and `Wanted` where its caster looks, both flat units; the times are the field's clock.
type TBreath = {
	Caster: Types.TCaster,
	Ability: TData.TAbility,
	Way: Vector3,
	Wanted: Vector3,
	EndsAt: number,
	NextTickAt: number,
}

local FireBreath = {}

local breaths: { [Player]: TBreath } = {}
local syncAccumulator = 0

-- `toward` across the floor as a unit, or `otherwise` when it has no way.
local function flatWay(toward: Vector3, otherwise: Vector3): Vector3
	local flat = Vector3.new(toward.X, 0, toward.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else otherwise
end

-- How far and how wide `player` breathes: their dragon's, or the ability's own.
local function shapeOf(player: Player, ability: TData.TAbility): (number, number)
	local source = Fires.SourceOf(player)
	if source then return source.Reach, source.Width end
	return ability.Range, 2 * ability.Range * math.tan(math.rad((ability.AngleDeg or 0) / 2))
end

local function finish(breath: TBreath)
	breaths[breath.Caster.Player] = nil
	ServerNetworkFire.BreathEnded.FireAll(breath.Caster.InstanceId)
end

function FireBreath.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local now = Field.Get().Clock()
	local look = caster.Root.CFrame.LookVector
	local way = flatWay(aimPoint - caster.Root.Position, flatWay(look, Vector3.zAxis))
	breaths[caster.Player] = {
		Caster = caster,
		Ability = ability,
		Way = way,
		Wanted = way,
		EndsAt = now + ability.Duration,
		-- The word of the press has taken half the draw-in to come.
		NextTickAt = now + Breath.DRAW_IN / 2,
	}
	local reach, width = shapeOf(caster.Player, ability)
	ServerNetworkFire.BreathBegan.FireAll(caster.InstanceId, way, ability.Duration, reach, width)
end

local function stepBreath(breath: TBreath, now: number, dt: number)
	local caster, ability = breath.Caster, breath.Ability
	local root = Field.Get().Root(caster.CharacterEntity)
	if not root or now >= breath.EndsAt then
		finish(breath)
		return
	end

	breath.Way = DragonFireCore.Turned(breath.Way, breath.Wanted, Breath.TURN_DEG * dt)
	if now < breath.NextTickAt then return end
	breath.NextTickAt += Breath.TICK
	local source = Fires.SourceOf(caster.Player)
	local from, way = DragonFireCore.SourceOf(root.Position, breath.Way), breath.Way
	if source then
		from, way = source.From()
	end
	local reach, width = shapeOf(caster.Player, ability)
	Fires.Breathe(caster, from, way, reach, width, ability.Damage or 0, ability.Radius)
end

function FireBreath.Step(now: number, dt: number, realDt: number)
	Fires.Step(now, dt)
	if next(breaths) == nil then return end
	for _, breath in breaths do
		stepBreath(breath, now, dt)
	end

	syncAccumulator += realDt
	if syncAccumulator < 1 / Breath.STEERS_PER_SECOND then return end
	syncAccumulator = 0
	for player, breath in breaths do
		ServerNetworkFire.BreathSteered.FireExcept(player, breath.Caster.InstanceId, breath.Way)
	end
end

function FireBreath.IsOut(player: Player): boolean
	return breaths[player] ~= nil
end

function FireBreath.Clear()
	for _, breath in breaths do
		finish(breath)
	end
	Fires.Clear()
end

function FireBreath.PlayerLeft(player: Player)
	local breath = breaths[player]
	if breath then finish(breath) end
	Fires.PlayerLeft(player)
end

function FireBreath.BodyRemoving(body: Types.TBody)
	Fires.BodyRemoving(body)
end

-- Only while they breathe; the turn after it has a limit of its own.
ClientNetworkFire.BreathSteer.On(function(player: Player, way: Vector3)
	local breath = breaths[player]
	if not breath or not isRealPoint(way) then return end
	breath.Wanted = flatWay(way, breath.Wanted)
end)

return FireBreath :: Types.TKind
