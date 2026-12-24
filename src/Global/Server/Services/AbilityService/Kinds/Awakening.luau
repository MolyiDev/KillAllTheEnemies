-- Awakening: every statue of its Gargoyle's standing as stone comes alive (one after another, oldest first), tears free
-- of its plinth and hunts: it goes for the thickest crowd within the ultimate's Range of its own plinth that no other
-- awake statue has claimed, flies there when it is far, and swoops onto it feet first, its landing hurting, throwing
-- up and shoving out every body within Radius. When the Duration is over each flies home and sits back down on its
-- plinth as stone. Casting it makes every statue of its Gargoyle's whole again and brings them up to TOP_UP, the
-- missing ones dropped round them, so it is worth as much with none out. Meanwhile Stone Ward is free and drops at
-- once (Empower). A statue's moves are the server's; every client draws them from Abilities.Statue* on its own clock
-- (GargoyleCore's beats).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Statues = require(script.Parent.Parent.Statues)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local StoneWard = require(ReplicatedStorage.Data.Abilities.StoneWard)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local AwakeTune = GargoyleCore.Awake
local BEATS = GargoyleCore.BEATS
local LENGTHS = GargoyleCore.LENGTHS
local FLAT = Vector3.new(1, 0, 1)
local Tune = table.freeze({
	-- A crowd is looked for round at most CANDIDATES bodies in reach (the nearest of them to the statue are no better
	-- than any other: every one is a possible middle).
	CANDIDATES = 24,
	-- A body is struck when its feet are no farther over or under the spot than this.
	HEIGHT = 9,
	-- It brings its Gargoyle's statues up to this many: each one missing lands RING studs from them, facing out, DROP
	-- seconds after the cast and DROP_GAP after the one before; a lone one on their right, more spread evenly round.
	TOP_UP = 4,
	RING = 9,
	DROP = 0.35,
	DROP_GAP = 0.14,
	-- A flight takes at least this long.
	FLY_LEAST = 0.35,
})

local Awakening = {}

-- Scratch, reused so a look allocates little.
local candidates: { Types.TBody } = {}
local around: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)
local mine: { Statues.TStatue } = {}
-- Who this kind empowers, until when on the field's clock.
local empowered: { [Player]: number } = {}

-- Whether `spot` is near enough to where another awake statue is going to count as its crowd.
local function isClaimed(statue: Statues.TStatue, spot: Vector3, radius: number): boolean
	for _, other in Statues.All() do
		local target = other.Target
		if other == statue or not other.Move or not target then continue end
		if ((target - spot) * FLAT).Magnitude < radius * AwakeTune.APART then return true end
	end

	return false
end

-- The feet of the living body within the ultimate's Range of the statue's plinth that has the most bodies within its
-- Radius, unclaimed; nil with none.
local function thickest(statue: Statues.TStatue, ability: TData.TAbility): Vector3?
	local field = Field.Get()
	local best: Vector3? = nil
	local bestCount = 0
	local looked = 0
	for _, body in field.Bodies(statue.At, ability.Range, candidates) do
		if looked >= Tune.CANDIDATES then break end
		local feet = field.Feet(body)
		if not feet or not field.IsLiving(body) then continue end
		looked += 1
		local spot = Vector3.new(feet.x, feet.y, feet.z)
		if isClaimed(statue, spot, ability.Radius) then continue end
		local count = #field.Bodies(spot, ability.Radius, around) + (if field.IsBoss(body) then 6 else 0)
		if count <= bestCount then continue end
		best, bestCount = spot, count
	end

	return best
end

local function fly(statue: Statues.TStatue, to: Vector3, now: number)
	local seconds = math.max(((to - statue.Air) * FLAT).Magnitude / AwakeTune.FLY_SPEED, Tune.FLY_LEAST)
	ServerNetworkAbilities.StatueFlew.FireAll(statue.Id, statue.Air, to, seconds)
	statue.Move = "Fly"
	statue.MoveAt = now
	statue.MoveUntil = now + seconds
	statue.AirFrom = statue.Air
	statue.Air = to
end

local function settle(statue: Statues.TStatue, now: number)
	ServerNetworkAbilities.StatueSettled.FireAll(statue.Id)
	statue.Move = "Settle"
	statue.MoveAt = now
	statue.MoveUntil = now + LENGTHS.Settle
	statue.Target = nil
end

-- Its next move once the last is done: home when its Awakening is over, a flight toward a crowd out of reach, a swoop
-- onto one in reach, or a moment's hover with none.
local function hunt(statue: Statues.TStatue, now: number)
	local ability = statue.Awakening :: TData.TAbility
	if now >= statue.AwakeUntil then
		statue.Target = nil
		if ((statue.Air - statue.At) * FLAT).Magnitude > 1 then
			fly(statue, statue.At, now)
		else
			settle(statue, now)
		end
		return
	end

	local target = thickest(statue, ability)
	if not target then
		statue.Move = "Hover"
		statue.MoveAt = now
		statue.MoveUntil = now + AwakeTune.IDLE
		statue.Target = nil
		return
	end

	statue.Target = target
	local toward = (target - statue.Air) * FLAT
	local distance = toward.Magnitude
	if distance > AwakeTune.SWOOP_REACH then
		fly(statue, target - toward / distance * AwakeTune.SWOOP_LEAD, now)
		return
	end

	ServerNetworkAbilities.StatueSwooped.FireAll(statue.Id, statue.Air, target, math.random() < 0.5, ability.Radius)
	statue.Move = "Swoop"
	statue.MoveAt = now
	statue.MoveUntil = now + BEATS.SwoopChain
	statue.HasStruck = false
end

-- A swoop's feet meet the floor: every living body within Radius is hurt, thrown up and shoved out.
local function strike(statue: Statues.TStatue)
	statue.HasStruck = true
	local field = Field.Get()
	local ability = statue.Awakening :: TData.TAbility
	local at = statue.Target :: Vector3
	statue.Air = at
	local count = 0

	table.clear(struck)
	for _, body in field.Bodies(at, ability.Radius, candidates, true) do
		local feet = field.Feet(body)
		if not feet or math.abs(feet.y - at.Y) > Tune.HEIGHT or not field.IsLiving(body) then continue end
		count += 1
		struck[count] = body
	end
	if count == 0 then return end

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
		field.Push(one, way, math.max(ability.Radius + AwakeTune.SHOVE - distance, AwakeTune.SHOVE))
	end
	field.Toss(struck, AwakeTune.TOSS)
end

-- Statue `statue` starts waking `delay` seconds from `now` for `ability`, until `untilAt`.
local function wake(statue: Statues.TStatue, ability: TData.TAbility, now: number, delay: number, untilAt: number)
	statue.Awakening = ability
	statue.AwakeUntil = untilAt
	statue.Move = "Wake"
	statue.MoveAt = now + delay
	statue.MoveUntil = now + delay + BEATS.WakeChain
	statue.Air = statue.At
	statue.Target = nil
end

function Awakening.Cast(caster: Types.TCaster, ability: TData.TAbility, _: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local player = caster.Player
	local untilAt = now + ability.Duration
	Empower.Set(player, {
		Since = now,
		Until = untilAt,
		Size = 1,
		Cooldown = ability.EmpoweredCooldown or 0.5,
		Kinds = { StoneWard = true },
	})
	empowered[player] = untilAt

	-- Every statue of theirs is whole again; those on their plinths wake, one still falling wakes as it lands (Step).
	local ids = {}
	for _, statue in Statues.Of(player, mine) do
		Statues.Restore(statue)
		if not statue.IsDown then
			statue.Awakening = ability
			statue.AwakeUntil = untilAt
			continue
		end
		if not Statues.IsStone(statue) then continue end
		wake(statue, ability, now, #ids * AwakeTune.STAGGER, untilAt)
		ids[#ids + 1] = statue.Id
	end
	ServerNetworkAbilities.StatuesWoke.FireAll(caster.InstanceId, ids, ability.Duration)

	-- The ones missing crash down round them, and wake as they land (Step).
	local missing = Tune.TOP_UP - #mine
	if missing <= 0 then return end
	local root = caster.Root
	local look = root.CFrame.LookVector * FLAT
	local ahead = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local ward = Statues.WardOf(player) or StoneWard
	for index = 1, missing do
		local turn = if missing == 1 then math.pi / 2 else (index - 0.5) / missing * 2 * math.pi
		local way = CFrame.fromAxisAngle(Vector3.yAxis, -turn):VectorToWorldSpace(ahead)
		local spot = root.Position + way * Tune.RING
		local floor = field.FloorY(spot.X, spot.Z, spot.Y + 4) or root.Position.Y - 3
		local yaw = GargoyleCore.Yaw(way)
		local aimed = Vector3.new(spot.X, floor, spot.Z)
		local at = field.WardSpot(aimed, GargoyleCore.HALF, GargoyleCore.OUTLINE, yaw) or aimed
		local drop = Tune.DROP + (index - 1) * Tune.DROP_GAP
		local statue = Statues.Drop(player, caster.InstanceId, ward, at, yaw, now, drop)
		statue.Awakening = ability
		statue.AwakeUntil = untilAt
	end
end

function Awakening.Step(now: number, _: number, _: number)
	for _, statue in Statues.All() do
		local ability = statue.Awakening
		if not ability then continue end
		local move = statue.Move
		if not move then
			-- Dropped by the Awakening itself: it wakes once it has landed and stands.
			if not statue.IsDown or not statue.WardId then continue end
			wake(statue, ability, now, 0, statue.AwakeUntil)
			ServerNetworkAbilities.StatuesWoke.FireAll(0, { statue.Id }, math.max(statue.AwakeUntil - now, 0))
			continue
		end
		if move == "Swoop" and not statue.HasStruck and now >= statue.MoveAt + BEATS.SwoopImpact then strike(statue) end
		if now < statue.MoveUntil then continue end
		if move == "Settle" then
			statue.Move = nil
			statue.Awakening = nil
		elseif move == "Fly" and now >= statue.AwakeUntil and ((statue.Air - statue.At) * FLAT).Magnitude <= 1 then
			settle(statue, now)
		else
			hunt(statue, now)
		end
	end

	for player, untilAt in empowered do
		if now < untilAt then continue end
		empowered[player] = nil
		Empower.Set(player, nil)
	end
end

-- Their statues are still awake: the meter does not fill and it cannot be cast again.
function Awakening.IsOut(player: Player): boolean
	for _, statue in Statues.All() do
		if statue.Owner == player and statue.Awakening then return true end
	end

	return false
end

-- A new run's clock starts again at 0: an empower left over would hold again.
function Awakening.Clear()
	for player in empowered do
		Empower.Set(player, nil)
	end
	table.clear(empowered)
end

function Awakening.PlayerLeft(player: Player)
	empowered[player] = nil
	Empower.Set(player, nil)
end

return Awakening :: Types.TKind
