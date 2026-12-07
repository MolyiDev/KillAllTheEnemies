-- The Foam Cannon: a cone of foam whose bodies are held where they stand, with no attack started, and take more damage
-- (TField.SetBrittle) until it lets go. A boss is only slowed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Field = require(script.Parent.Parent.Field)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- Foam catches a body this close whatever the angle (it is pressed against the nozzle), and none whose feet are
	-- further than this above or below the caster's.
	NEAR = 5,
	HEIGHT = 10,
	-- A wall this close past a body's chest is the body's own width, not cover.
	SIGHT_SLACK = 1.5,
	-- A boss is slowed for this share of the foam's hold (TField.SlowBoss), never held; it takes the extra damage
	-- for all of it.
	BOSS_SLOW_SHARE = 0.5,
})

-- A foamed body: when it is let go (the field's clock), and the speed to give it back (nil for a boss, which is never
-- held, and for a body with no walk of its own).
type TFoamed = { Until: number, Speed: number?, Brittle: number }

local FoamCannon = {}

local foamed: { [Types.TBody]: TFoamed } = {}
-- When each caster's last spray lets go (the field's clock): until then it is at work.
local holdingUntil: { [Player]: number } = {}

-- Scratch, reused so a spray allocates nothing.
local candidates: { Types.TBody } = {}
local struckIds: { number } = {}

-- Sets one body: held where it stands with no attack to start until it is let go, and brittle meanwhile. A boss is
-- never held (as it is never shoved or staggered): slowed for part of the hold and brittle for all of it, or nothing
-- when it shrugs foam off (TField.SlowBoss). Returns whether it set.
local function foam(body: Types.TBody, ability: TData.TAbility, now: number): boolean
	local field = Field.Get()
	local isBoss = field.IsBoss(body)
	if isBoss and not field.SlowBoss(body, ability.Duration * Tune.BOSS_SLOW_SHARE) then return false end
	local state = foamed[body]
	if not state then
		state = { Until = 0, Speed = if isBoss then nil else field.Speed(body), Brittle = 0 }
		foamed[body] = state
		if state.Speed then field.SetSpeed(body, 0) end
	end
	-- A spray of a higher level over another's foam makes it as brittle as its own.
	local brittle = ability.DamageTaken or 1
	if brittle > state.Brittle then
		state.Brittle = brittle
		field.SetBrittle(body, brittle)
	end

	state.Until = now + ability.Duration
	if not isBoss then field.Calm(body, ability.Duration) end
	return true
end

local function thaw(body: Types.TBody, state: TFoamed)
	foamed[body] = nil
	local field = Field.Get()
	if not field.Feet(body) then return end
	if state.Speed then field.SetSpeed(body, state.Speed) end
	field.SetBrittle(body, nil)
end

function FoamCannon.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local root = caster.Root
	local origin = root.Position
	local feetY = getCharacterFeet(root, humanoid, 0).y
	local toAim = Vector3.new(aimPoint.X - origin.X, 0, aimPoint.Z - origin.Z)
	local look = root.CFrame.LookVector
	local direction = if toAim.Magnitude > 0.5 then toAim.Unit else Vector3.new(look.X, 0, look.Z).Unit
	local cosHalf = math.cos(math.rad((ability.AngleDeg or 0) / 2))
	local field = Field.Get()
	local now = field.Clock()

	table.clear(struckIds)
	field.Bodies(origin, ability.Range, candidates)
	for _, body in candidates do
		local position = field.Feet(body)
		local aim = field.Shape(body)
		local bodyId = field.Id(body)
		if not position or not aim or not bodyId then continue end
		if math.abs(position.y - feetY) > Tune.HEIGHT then continue end
		local flat = Vector3.new(position.x - origin.X, 0, position.z - origin.Z)
		local distance = flat.Magnitude
		if distance > Tune.NEAR and flat:Dot(direction) < cosHalf * distance then continue end

		-- Foam does not go through a wall.
		local toChest = Vector3.new(position.x, position.y + aim.x, position.z) - origin
		local wall, wallDistance = field.Sight(origin, toChest)
		if wall and wallDistance < toChest.Magnitude - Tune.SIGHT_SLACK then continue end

		if not foam(body, ability, now) then continue end
		struckIds[#struckIds + 1] = bodyId
	end

	holdingUntil[caster.Player] = now + ability.Duration
	ServerNetworkAbilities.FoamSprayed.FireExcept(caster.Player, caster.InstanceId, aimPoint)
	if #struckIds > 0 then ServerNetworkAbilities.Foamed.FireAll(struckIds, ability.Duration) end
end

function FoamCannon.Step(now: number, _: number, _: number)
	local field = Field.Get()
	for body, state in foamed do
		if now >= state.Until or not field.Feet(body) then thaw(body, state) end
	end
	for player, untilAt in holdingUntil do
		if now >= untilAt then holdingUntil[player] = nil end
	end
end

-- Their last spray still holds what it set.
function FoamCannon.IsBusy(player: Player): boolean
	return holdingUntil[player] ~= nil
end

function FoamCannon.Clear()
	for body, state in foamed do
		thaw(body, state)
	end
	table.clear(holdingUntil)
end

function FoamCannon.PlayerLeft(player: Player)
	holdingUntil[player] = nil
end

function FoamCannon.BodyRemoving(body: Types.TBody)
	foamed[body] = nil
end

return FoamCannon :: Types.TKind
