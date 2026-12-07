-- Stone Ward: a gargoyle statue dropped out of the sky where its Gargoyle aims (Statues). It lands as a blow, hurting
-- what it lands among and throwing it out past its reach, then stands as a wall monsters bite (the field's ward) until
-- it is bitten through or its Gargoyle's ninth replaces it. With nowhere to stand it still lands as a blow, and breaks.
-- While Awakening empowers it, it drops at once (EmpoweredDrop) and is free and quick (AbilityService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Statues = require(script.Parent.Parent.Statues)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local WardTune = GargoyleCore.Ward
local FLAT = Vector3.new(1, 0, 1)
-- A body is struck when its feet are no farther over or under the floor it lands on than this.
local HEIGHT = 8

local StoneWard = {}

-- Scratch, reused so a landing allocates little.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)

-- Its landing: every living body within its BlastRadius is hurt, thrown up and shoved out past it; every client is
-- told who, then it stands.
local function land(statue: Statues.TStatue)
	local field = Field.Get()
	local ability = statue.Ability
	local at = statue.At
	local radius = ability.BlastRadius or 0
	local count = 0

	table.clear(struck)
	for _, body in field.Bodies(at, radius + GargoyleCore.HALF, candidates) do
		local feet = field.Feet(body)
		if not feet or math.abs(feet.y - at.Y) > HEIGHT or not field.IsLiving(body) then continue end
		count += 1
		struck[count] = body
	end

	if count > 0 then
		field.Damage(getCharacterEntityFromPlayer(statue.Owner), struck, ability.Damage or 0)
		for _, body in struck do
			local feet = if field.IsLiving(body) then field.Feet(body) else nil
			if not feet then continue end
			local out = (Vector3.new(feet.x, at.Y, feet.z) - at) * FLAT
			local distance = out.Magnitude
			local way = if distance > 0.1
				then out / distance
				else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
			one[1] = body
			field.Push(one, way, math.max(radius + WardTune.SHOVE_PAST - distance, WardTune.SHOVE_PAST))
		end
		field.Toss(struck, WardTune.TOSS)
	end

	Statues.Stand(statue)
end

function StoneWard.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local field = Field.Get()
	local root = caster.Root
	local now = field.Clock()
	local feet = getCharacterFeet(root, humanoid, 0)
	local landing = field.Landing(feet, AbilitiesCore.ClampAim(root.Position, aimPoint, ability.Range))
	local at = field.WardSpot(Vector3.new(landing.x, landing.y, landing.z))

	-- It faces away from its Gargoyle, the way the crowd comes from; dropped at their feet, the way they look.
	local away = (at - Vector3.new(feet.x, feet.y, feet.z)) * FLAT
	local way = if away.Magnitude > 2 then away.Unit else (root.CFrame.LookVector * FLAT).Unit
	local empower = Empower.Of(caster.Player, now)
	local isQuick = empower ~= nil and (empower.Kinds == nil or empower.Kinds.StoneWard == true)
	local drop = if isQuick then ability.EmpoweredDrop or ability.FlightSeconds or 0.2 else ability.FlightSeconds or 0.5
	Statues.Drop(caster.Player, caster.InstanceId, ability, at, GargoyleCore.Yaw(way), now, drop)
end

function StoneWard.Step(now: number, _: number, _: number)
	for _, statue in Statues.All() do
		if statue.IsDown or now < statue.LandsAt then continue end
		land(statue)
	end
end

function StoneWard.Clear()
	Statues.Clear()
end

function StoneWard.PlayerLeft(player: Player)
	Statues.PlayerLeft(player)
end

return StoneWard :: Types.TKind
