-- Frenzy: a huge leap its caster's client flies and steers, a landing that deals round where the body comes down,
-- and the frenzy after it: more health, every blow taken cut, and through Empower the caster's abilities bigger, free
-- and quick and their Damage and Area passives raised (so every weapon hits harder and wider). It ends with its time
-- or its caster, the extra health going, never under 1. One a caster.
-- The body's growth is every client's own (AbilityController/Kinds/Frenzy), never this side's: Model:ScaleTo here
-- writes every part's CFrame from this side's copy of the body, a few frames old, and the caster's client takes that
-- for a move, so each step of growth pulled the leaping body back to where it left the floor (measured in the range,
-- 2026-12-05: 0.6 studs travelled in a 0.9 s leap, 30 with no scaling; scaling about the root changed nothing). The
-- body's size here stays its class's, so the feet this side works out are the hips of a body twice the size: the
-- floor is always looked for under them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local FrenzyCore = require(ReplicatedStorage.GlobalShared.Core.FrenzyCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local FrenzyTune = FrenzyCore.Tune

local Tune = table.freeze({
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
	FLOOR_LOOK_UP = 1,
	-- The caster is unhurt through the leap and this long after it lands (Field.Shield): a body the leap carried into
	-- the crowd it came down on gets to the frenzy, never dies in the air or on its landing.
	LANDING_SHIELD = 0.75,
})

type TFrenzy = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	InstanceId: number,
	Ability: TData.TAbility,
	-- The field's clock the leap began, lands and the frenzy ends.
	CastAt: number,
	LandsAt: number,
	EndsAt: number,
	HasLanded: boolean,
	-- The max health the frenzy added, taken back as it ends.
	Health: number,
}

local Frenzy = {}

local frenzies: { [Player]: TFrenzy } = {}

-- Scratch, reused so a landing allocates nothing.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)

-- The frenzy is over: its gifts go (the abilities' boost and the passives, the extra health) and every client
-- shrinks the body back.
local function finish(frenzy: TFrenzy)
	local player = frenzy.Player
	frenzies[player] = nil
	Empower.Set(player, nil)
	if frenzy.Health > 0 and World:contains(frenzy.CharacterEntity) then
		Field.Get().AddMaxHealth(frenzy.CharacterEntity, -frenzy.Health)
	end
	ServerNetworkAbilities.FrenzyEnded.FireAll(frenzy.InstanceId)
end

-- The leap comes down where the body is: one blow on everything round it, the survivors thrown out and up, and the
-- frenzy begins.
local function land(frenzy: TFrenzy, root: BasePart, now: number)
	frenzy.HasLanded = true
	local ability = frenzy.Ability
	local characterEntity = frenzy.CharacterEntity
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local position = root.Position
	local hipsY = if humanoid then getCharacterFeet(root, humanoid, 0).y else position.Y
	local field = Field.Get()
	local floorY = field.FloorY(position.X, position.Z, hipsY + Tune.FLOOR_LOOK_UP)
	local at = Vector3.new(position.X, floorY or hipsY, position.Z)
	local reach = ability.Radius + FrenzyTune.GRACE

	table.clear(struck)
	field.Bodies(at, reach + Tune.MAX_BODY_RADIUS, candidates, true)
	for _, body in candidates do
		local where = field.Feet(body)
		local aim = field.Shape(body)
		if not where or not aim or math.abs(where.y - at.Y) > FrenzyTune.HEIGHT then continue end
		local dx, dz = where.x - at.X, where.z - at.Z
		local near = reach + aim.z
		if dx * dx + dz * dz <= near * near then struck[#struck + 1] = body end
	end

	-- The gifts first, so the landing is dealt with the frenzy's own damage.
	local player = frenzy.Player
	Empower.Set(player, {
		Since = now,
		Until = frenzy.EndsAt,
		Size = ability.Size or 1,
		Cooldown = ability.EmpoweredCooldown or 0,
		Passives = table.freeze({ Damage = ability.BonusDamage or 0, Area = ability.BonusArea or 0 }),
	})
	local max = World:get(characterEntity, Components.MaxHealth) or 0
	frenzy.Health = math.floor(max * (ability.BonusHealth or 0))
	if frenzy.Health > 0 then field.AddMaxHealth(characterEntity, frenzy.Health) end
	ServerNetworkAbilities.FrenzyLanded.FireAll(frenzy.InstanceId, at, ability.Radius, ability.BonusArea or 0)
	if #struck == 0 then return end

	field.Damage(characterEntity, struck, ability.Damage or 0)
	field.Toss(struck, FrenzyTune.TOSS)
	for _, body in struck do
		local where = field.Feet(body)
		if not where then continue end
		local away = Vector3.new(where.x - at.X, 0, where.z - at.Z)
		one[1] = body
		field.Push(one, if away.Magnitude > 0.1 then away else Vector3.xAxis, FrenzyTune.SHOVE)
	end
end

local function stepFrenzy(frenzy: TFrenzy, now: number)
	local root = Field.Get().Root(frenzy.CharacterEntity)
	if not root then
		finish(frenzy)
		return
	end

	if not frenzy.HasLanded then
		if now < frenzy.LandsAt then return end
		land(frenzy, root, now)
	end
	if now >= frenzy.EndsAt then finish(frenzy) end
end

function Frenzy.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local origin = caster.Root.Position
	local flight = ability.FlightSeconds or 0
	local target = AbilitiesCore.ClampAim(origin, aimPoint, ability.Range)
	local floorY = field.FloorY(target.X, target.Z, target.Y + Tune.FLOOR_LOOK_UP)
	local landing = Vector3.new(target.X, floorY or target.Y, target.Z)
	frenzies[caster.Player] = {
		Player = caster.Player,
		CharacterEntity = caster.CharacterEntity,
		InstanceId = caster.InstanceId,
		Ability = ability,
		CastAt = now,
		LandsAt = now + flight,
		EndsAt = now + flight + ability.Duration,
		HasLanded = false,
		Health = 0,
	}
	field.Shield(caster.CharacterEntity, flight + Tune.LANDING_SHIELD)
	ServerNetworkAbilities.FrenzyLeapt.FireAll(
		caster.InstanceId,
		origin,
		landing,
		flight,
		ability.Duration,
		ability.Size or 1
	)
end

function Frenzy.Step(now: number, _: number, _: number)
	for _, frenzy in frenzies do
		stepFrenzy(frenzy, now)
	end
end

function Frenzy.IsOut(player: Player): boolean
	return frenzies[player] ~= nil
end

function Frenzy.Clear()
	for _, frenzy in frenzies do
		finish(frenzy)
	end
end

function Frenzy.PlayerLeft(player: Player)
	local frenzy = frenzies[player]
	if frenzy then finish(frenzy) end
end

-- Every blow on a body in its frenzy (the leap too) lands as BlowsTaken of itself.
function Frenzy.Guard(player: Player, amount: number): number
	local frenzy = frenzies[player]
	if not frenzy then return amount end
	return amount * (frenzy.Ability.BlowsTaken or 1)
end

return Frenzy :: Types.TKind
