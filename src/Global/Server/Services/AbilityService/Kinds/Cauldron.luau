-- The Cauldron: called down where its Witch aims, it crashes onto the floor (hurting and throwing out what it lands
-- among), then boils for its Duration: teammates and structures (a defense, a statue) in its ring heal, and monsters that wander into it are boiled and
-- spat back out past it (a boss is boiled where it stands). One cauldron a Witch: the last one goes as the next is
-- called. Its numbers are WitchCore.Cauldron's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Field = require(script.Parent.Parent.Field)
local Structures = require(script.Parent.Parent.Structures)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local CauldronTune = WitchCore.Cauldron
local FLAT = Vector3.new(1, 0, 1)
-- A cauldron is on a u8 on the wire.
local IDS = 255

type TCauldron = {
	Id: number,
	Owner: Player,
	Ability: TData.TAbility,
	At: Vector3,
	-- The field's clock it lands, its next heal and boil, and when it is boiled dry.
	LandsAt: number,
	HealAt: number,
	BoilAt: number,
	EndsAt: number,
	IsDown: boolean,
}

local Cauldron = {}

local cauldrons: { [number]: TCauldron } = {}
local nextId = 0

-- Scratch, reused so a pulse allocates little.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = {}
local standing: { Types.TCaster } = {}
local structures: { Structures.TStructure } = {}

local function remove(cauldron: TCauldron)
	if cauldrons[cauldron.Id] ~= cauldron then return end
	cauldrons[cauldron.Id] = nil
	ServerNetworkAbilities.CauldronGone.FireAll(cauldron.Id)
end

-- The living bodies whose feet are within `radius` of the cauldron across the floor and not far over or under it,
-- into `struck` (cleared), and how many.
local function bodiesIn(cauldron: TCauldron, radius: number): number
	local field = Field.Get()
	local at = cauldron.At
	local count = 0
	table.clear(struck)
	field.Bodies(at, radius, candidates)
	for _, body in candidates do
		local feet = field.Feet(body)
		if not feet or math.abs(feet.y - at.Y) > CauldronTune.HEIGHT or not field.IsLiving(body) then continue end
		count += 1
		struck[count] = body
	end

	return count
end

-- Each of `struck` thrown out of the cauldron till it is `past` studs beyond `radius`, and up at `up`.
local function spit(cauldron: TCauldron, radius: number, past: number, up: number)
	local field = Field.Get()
	local at = cauldron.At
	for _, body in struck do
		local feet = field.Feet(body)
		if not feet then continue end
		local out = (Vector3.new(feet.x, at.Y, feet.z) - at) * FLAT
		local distance = out.Magnitude
		local way = if distance > 0.1 then out / distance else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
		one[1] = body
		field.Push(one, way, math.max(radius + past - distance, past))
	end
	field.Toss(struck, up)
end

-- It crashes down: everything within its BlastRadius is hurt and thrown out.
local function land(cauldron: TCauldron)
	local field = Field.Get()
	local ability = cauldron.Ability
	cauldron.IsDown = true
	local radius = ability.BlastRadius or 0
	if bodiesIn(cauldron, radius) == 0 then return end
	field.Damage(getCharacterEntityFromPlayer(cauldron.Owner), struck, (ability.Damage or 0) * CauldronTune.LAND_HIT)
	spit(cauldron, radius, CauldronTune.LAND_SHOVE, CauldronTune.SPIT_UP)
end

-- Every hurt teammate whose feet stand in the ring, and every hurt structure whose footprint (a statue's plinth) is
-- in it, is healed a tick's worth.
local function heal(cauldron: TCauldron)
	local field = Field.Get()
	local ability = cauldron.Ability
	local at = cauldron.At
	local amount = (ability.Heal or 0) * CauldronTune.HEAL_TICK
	local healed: { number }? = nil
	for _, ally in field.Standing(standing) do
		local humanoid = World:get(ally.CharacterEntity, Components.Humanoid)
		if not humanoid then continue end
		local feet = getCharacterFeet(ally.Root, humanoid, 0)
		local offset = Vector3.new(feet.x, feet.y, feet.z) - at
		if (offset * FLAT).Magnitude > ability.Radius or math.abs(offset.Y) > CauldronTune.HEIGHT then continue end
		local health, max = field.HealthOf(ally.Player)
		if health >= max then continue end
		field.Heal(ally.Player, amount, cauldron.Owner)
		healed = healed or {}
		table.insert(healed :: { number }, ally.InstanceId)
	end

	local mended: { Vector3 }? = nil
	for _, structure in Structures.All(structures) do
		if Structures.Gap(structure, at) > ability.Radius then continue end
		if math.abs(structure.At.Y - at.Y) > CauldronTune.HEIGHT then continue end
		if not Structures.Heal(structure, amount) then continue end
		mended = mended or {}
		table.insert(mended :: { Vector3 }, Structures.Top(structure))
	end
	if healed or mended then ServerNetworkAbilities.CauldronHealed.FireAll(cauldron.Id, healed or {}, mended or {}) end
end

-- The monsters in the ring are boiled and spat back out past it.
local function boil(cauldron: TCauldron)
	local field = Field.Get()
	local ability = cauldron.Ability
	local count = bodiesIn(cauldron, ability.Radius)
	if count == 0 then return end

	local ids = table.create(count)
	for _, body in struck do
		local id = field.Id(body)
		if id then ids[#ids + 1] = id end
	end
	field.Damage(getCharacterEntityFromPlayer(cauldron.Owner), struck, ability.Damage or 0)
	-- The kill may have taken some: what still stands is thrown.
	local standingCount = 0
	for _, body in struck do
		if not field.IsLiving(body) then continue end
		standingCount += 1
		struck[standingCount] = body
	end
	for index = #struck, standingCount + 1, -1 do
		struck[index] = nil
	end
	spit(cauldron, ability.Radius, CauldronTune.SPIT_PAST, CauldronTune.SPIT_UP)
	ServerNetworkAbilities.CauldronBoiled.FireAll(cauldron.Id, ids)
end

function Cauldron.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local player = caster.Player
	for _, cauldron in cauldrons do
		if cauldron.Owner == player then remove(cauldron) end
	end

	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local field = Field.Get()
	local root = caster.Root
	local feet = field.Landing(
		getCharacterFeet(root, humanoid, 0),
		AbilitiesCore.ClampAim(root.Position, aimPoint, ability.Range)
	)
	repeat
		nextId = nextId % IDS + 1
	until not cauldrons[nextId]

	local now = field.Clock()
	local drop = ability.FlightSeconds or CauldronTune.DROP
	local landsAt = now + drop
	local at = Vector3.new(feet.x, feet.y, feet.z)
	cauldrons[nextId] = {
		Id = nextId,
		Owner = player,
		Ability = ability,
		At = at,
		LandsAt = landsAt,
		HealAt = landsAt,
		BoilAt = landsAt + CauldronTune.BOIL_TICK,
		EndsAt = landsAt + ability.Duration,
		IsDown = false,
	}
	ServerNetworkAbilities.CauldronPlanted.FireAll(
		nextId,
		caster.InstanceId,
		at,
		ability.Radius,
		ability.Duration,
		drop
	)
end

function Cauldron.Step(now: number, _: number, _: number)
	for _, cauldron in cauldrons do
		if not cauldron.IsDown then
			if now < cauldron.LandsAt then continue end
			land(cauldron)
		end
		if now >= cauldron.EndsAt then
			remove(cauldron)
			continue
		end
		if now >= cauldron.HealAt then
			cauldron.HealAt += CauldronTune.HEAL_TICK
			heal(cauldron)
		end
		if now >= cauldron.BoilAt then
			cauldron.BoilAt += CauldronTune.BOIL_TICK
			boil(cauldron)
		end
	end
end

-- A cauldron of theirs still boils.
function Cauldron.IsBusy(player: Player): boolean
	for _, cauldron in cauldrons do
		if cauldron.Owner == player then return true end
	end

	return false
end

function Cauldron.Clear()
	for _, cauldron in cauldrons do
		remove(cauldron)
	end
end

function Cauldron.PlayerLeft(player: Player)
	for _, cauldron in cauldrons do
		if cauldron.Owner == player then remove(cauldron) end
	end
end

return Cauldron :: Types.TKind
