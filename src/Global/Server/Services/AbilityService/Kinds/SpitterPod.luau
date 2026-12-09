-- Spitter Pod: a seed tossed where its Mandrake aims that sprouts into a pod (Pods): a plant that stands as a wall
-- monsters bite and spits thorns at the bodies in its reach. It never stands in another pod, a statue or a defense:
-- aimed at one, or too close, it goes to the free spot nearest the aim (TField.WardSpot). Aimed at one of its own that
-- can still grow, the cast feeds it instead: a level up for that level's Gold (Price), whole again. While Overgrowth
-- empowers it the seed is free, quick (AbilityService) and sprouts at once (EmpoweredDrop).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Pods = require(script.Parent.Parent.Pods)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local FLAT = Vector3.new(1, 0, 1)

local SpitterPod = {}

-- `player`'s own pod `aimPoint` is on, if it can still grow.
local function fedPod(player: Player, aimPoint: Vector3): Pods.TPod?
	local pod = Pods.At(aimPoint)
	if not pod or pod.Owner ~= player or not pod.WardId or not BogCore.UpgradeCost(pod.Level) then return nil end
	return pod
end

-- Feeding a pod costs its level's Gold, paid even while Overgrowth makes the seeds free.
function SpitterPod.Price(player: Player, _: TData.TAbility, aimPoint: Vector3): number?
	local pod = fedPod(player, aimPoint)
	return if pod then BogCore.UpgradeCost(pod.Level) else nil
end

function SpitterPod.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local fed = fedPod(caster.Player, aimPoint)
	if fed then
		Pods.Grow(fed)
		return
	end

	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local field = Field.Get()
	local root = caster.Root
	local now = field.Clock()
	local feet = getCharacterFeet(root, humanoid, 0)
	local aim = AbilitiesCore.ClampAim(root.Position, aimPoint, ability.Range)
	local found = field.Landing(feet, aim)
	local landing = Vector3.new(found.x, found.y, found.z)
	-- It faces away from its Mandrake, the way the crowd comes from; dropped at their feet, the way they look.
	local away = (landing - Vector3.new(feet.x, feet.y, feet.z)) * FLAT
	local way = if away.Magnitude > 2 then away.Unit else (root.CFrame.LookVector * FLAT).Unit
	local yaw = BogCore.Yaw(way)
	local at = field.WardSpot(landing, BogCore.Pod.HALF, BogCore.OUTLINE, yaw) or landing
	local empower = Empower.Of(caster.Player, now)
	local isQuick = empower ~= nil
		and (empower.Kinds == nil or empower.Kinds["SpitterPod" :: TData.TAbilityKind] == true)
	local flight = if isQuick then ability.EmpoweredDrop or 0.15 else ability.FlightSeconds or 0.5
	Pods.Sprout(caster.Player, caster.InstanceId, ability, at, yaw, now, flight)
end

function SpitterPod.Step(now: number, _: number, _: number)
	Pods.Step(now)
end

function SpitterPod.BodyRemoving(body: Types.TBody)
	Pods.BodyRemoving(body)
end

function SpitterPod.Clear()
	Pods.Clear()
end

function SpitterPod.PlayerLeft(player: Player)
	Pods.PlayerLeft(player)
end

function SpitterPod.Withdraw(player: Player)
	Pods.RemoveOf(player, false)
end

return SpitterPod :: Types.TKind
