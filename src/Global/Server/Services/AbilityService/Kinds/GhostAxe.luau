-- The Ghost Axe: an axe that rises over its caster and grows in jumps (GhostAxeCore), and comes down along the
-- caster's aim on their second press, or by itself a beat after its last jump: every body under its rectangle takes
-- the blow and is thrown up. One axe a caster. The rectangle starts at the caster's feet as the axe comes down and
-- stays there: a caster walking on does not drag it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local GhostAxeCore = require(ReplicatedStorage.GlobalShared.Core.GhostAxeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local AxeTune = GhostAxeCore.Tune

local Tune = table.freeze({
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
	FLOOR_LOOK_UP = 1,
})

type TAxe = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	InstanceId: number,
	Ability: TData.TAbility,
	-- How many times their own body the caster is (an ultimate's), and how long it grows at that.
	Size: number,
	GrowSeconds: number,
	RaisedAt: number,
	-- Once it is coming down: when it lands, how grown it was, the feet it falls from and its flat way.
	LandsAt: number?,
	Growth: number,
	Feet: Vector3,
	Way: Vector3,
}

local GhostAxe = {}

local axes: { [Player]: TAxe } = {}

-- Scratch, reused so a blow allocates nothing.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)

local function feetOf(characterEntity: jecs.Entity<any>, root: BasePart): Vector3
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local position = root.Position
	local hipsY = if humanoid then getCharacterFeet(root, humanoid, 0).y else position.Y
	local floorY = Field.Get().FloorY(position.X, position.Z, hipsY + Tune.FLOOR_LOOK_UP)
	return Vector3.new(position.X, floorY or hipsY, position.Z)
end

-- Starts the axe down along `toward` (a point; nil for the way the body faces), from where its caster stands now.
local function bringDown(axe: TAxe, root: BasePart, toward: Vector3?, now: number)
	local feet = feetOf(axe.CharacterEntity, root)
	local look = root.CFrame.LookVector
	local way = Vector3.new(look.X, 0, look.Z)
	if toward then
		local toAim = Vector3.new(toward.X - feet.X, 0, toward.Z - feet.Z)
		if toAim.Magnitude > 0.5 then way = toAim end
	end
	way = if way.Magnitude > 1e-3 then way.Unit else Vector3.zAxis

	axe.Growth = GhostAxeCore.Growth(now - axe.RaisedAt, axe.GrowSeconds)
	axe.Feet = feet
	axe.Way = way
	axe.LandsAt = now + AxeTune.SLAM_SECONDS
	local from, length, halfWidth = GhostAxeCore.Rect(axe.Ability, axe.Size, axe.Growth)
	ServerNetworkAbilities.GhostAxeSlammed.FireAll(
		axe.InstanceId,
		feet,
		way,
		from,
		length,
		halfWidth,
		AxeTune.SLAM_SECONDS
	)
end

-- The axe lands: one blow on everything under its rectangle, the survivors thrown up and shoved along it.
local function land(axe: TAxe)
	axes[axe.Player] = nil
	local feet, way = axe.Feet, axe.Way
	local from, length, halfWidth = GhostAxeCore.Rect(axe.Ability, axe.Size, axe.Growth)
	local middle = feet + way * (from + length / 2)
	local reach = math.sqrt((length / 2) ^ 2 + halfWidth ^ 2) + AxeTune.GRACE
	local field = Field.Get()

	table.clear(struck)
	field.Bodies(middle, reach + Tune.MAX_BODY_RADIUS, candidates, true)
	for _, body in candidates do
		local position = field.Feet(body)
		local aim = field.Shape(body)
		if not position or not aim then continue end
		if math.abs(position.y - feet.Y) > AxeTune.HEIGHT then continue end
		local dx, dz = position.x - feet.X, position.z - feet.Z
		if not GhostAxeCore.IsUnder(dx, dz, aim.z, way.X, way.Z, from, length, halfWidth, AxeTune.GRACE) then
			continue
		end
		struck[#struck + 1] = body
	end
	if #struck == 0 then return end

	field.Damage(axe.CharacterEntity, struck, GhostAxeCore.Damage(axe.Ability, axe.Growth))
	field.Toss(struck, GhostAxeCore.Toss(axe.Growth))
	-- Each survivor out from the rectangle's middle line, so the clump opens under the blade.
	for _, body in struck do
		local position = field.Feet(body)
		if not position then continue end
		local dx, dz = position.x - feet.X, position.z - feet.Z
		local across = dz * way.X - dx * way.Z
		local out = Vector3.new(-way.Z, 0, way.X) * (if across >= 0 then 1 else -1) + way * 0.5
		one[1] = body
		field.Push(one, out, AxeTune.SHOVE)
	end
end

function GhostAxe.Cast(caster: Types.TCaster, ability: TData.TAbility, _: Vector3)
	local now = Field.Get().Clock()
	local size = Empower.SizeOf(caster.Player, now)
	local growSeconds = GhostAxeCore.GrowSeconds(ability, size)
	axes[caster.Player] = {
		Player = caster.Player,
		CharacterEntity = caster.CharacterEntity,
		InstanceId = caster.InstanceId,
		Ability = ability,
		Size = size,
		GrowSeconds = growSeconds,
		RaisedAt = now,
		LandsAt = nil,
		Growth = 0,
		Feet = caster.Root.Position,
		Way = Vector3.zAxis,
	}
	local from, length, halfWidth = GhostAxeCore.Rect(ability, size, 1)
	ServerNetworkAbilities.GhostAxeRaised.FireAll(caster.InstanceId, growSeconds, length, halfWidth, from)
end

-- The second press, or the caster's client saying it is full: down along their aim.
function GhostAxe.Recast(caster: Types.TCaster, _: TData.TAbility, aimPoint: Vector3)
	local axe = axes[caster.Player]
	if not axe or axe.LandsAt then return end
	local now = Field.Get().Clock()
	if now - axe.RaisedAt < AxeTune.MIN_SECONDS then return end
	bringDown(axe, caster.Root, aimPoint, now)
end

function GhostAxe.Step(now: number, _: number, _: number)
	local field = Field.Get()
	for player, axe in axes do
		local root = field.Root(axe.CharacterEntity)
		if not root then
			axes[player] = nil
			ServerNetworkAbilities.GhostAxeDropped.FireAll(axe.InstanceId)
			continue
		end

		local landsAt = axe.LandsAt
		if landsAt then
			if now >= landsAt then land(axe) end
		elseif now - axe.RaisedAt >= GhostAxeCore.FullSeconds(axe.GrowSeconds) + AxeTune.LATE then
			bringDown(axe, root, nil, now)
		end
	end
end

function GhostAxe.IsOut(player: Player): boolean
	return axes[player] ~= nil
end

function GhostAxe.Clear()
	for player, axe in axes do
		axes[player] = nil
		ServerNetworkAbilities.GhostAxeDropped.FireAll(axe.InstanceId)
	end
end

function GhostAxe.PlayerLeft(player: Player)
	local axe = axes[player]
	if not axe then return end
	axes[player] = nil
	ServerNetworkAbilities.GhostAxeDropped.FireAll(axe.InstanceId)
end

return GhostAxe :: Types.TKind
