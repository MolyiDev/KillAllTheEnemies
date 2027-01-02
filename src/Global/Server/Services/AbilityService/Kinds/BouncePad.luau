-- Bounce Pad: a pad of slime slapped down under the crowd aimed at. It slaps what it lands on and flings everybody on it
-- high; each body splats where it comes down, hurting itself and those under it (Falls), and one that comes down on the pad
-- goes up again, higher and to a harder landing, BOUNCES times at most. It stays its Duration and flings whatever steps
-- onto it. Where they come down is chosen: on others, and on a boss near enough. What is too heavy to fly (a boss)
-- takes the slap and the bodies that land on it. Players bounce on it on their own client (AbilityController's kind):
-- nothing here moves them, and their landing hurts nobody. One pad a player. Its numbers are BouncePadCore's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local Falls = require(script.Parent.Parent.Falls)
local Field = require(script.Parent.Parent.Field)
local Swallowed = require(script.Parent.Parent.Swallowed)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local BouncePadCore = require(ReplicatedStorage.GlobalShared.Core.BouncePadCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkBouncePad = NetworkClasses.Server.BouncePad

local Tune = BouncePadCore.Tune
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
-- A pad is on a u8 on the wire.
local IDS = 255

type TPad = {
	Id: number,
	Owner: Player,
	Ability: TData.TAbility,
	At: Vector3,
	-- The way its face looks (flat): at whoever threw it.
	Face: Vector3,
	-- The field's clock it lands, goes, and throws next (math.huge until somebody steps on it), and last threw.
	LandsAt: number,
	EndsAt: number,
	ThrowsAt: number,
	ThrewAt: number,
	IsDown: boolean,
	-- How high a body can go over it before the roof.
	Headroom: number,
	-- What can never fly: slapped once, then left to what lands on it.
	Heavy: { [any]: true },
}
-- A body the pad caught as it came down, waiting for the frame's one throw of its kind: which bounce it goes up on.
type TCaught = { Pad: TPad, Body: Types.TBody, Bounce: number }
type TFlung = { Id: number, To: Vector3, Seconds: number, IsBack: boolean }

local BouncePad = {}

local pads: { [number]: TPad } = {}
local nextId = 0
local random = Random.new()
local caught: { TCaught } = {}

-- Scratch, reused.
local candidates: { Types.TBody } = {}
local on: { Types.TBody } = {}
local around: { Types.TBody } = {}
local bosses: { Types.TBody } = {}

local function feetOf(body: Types.TBody): Vector3?
	local feet = Field.Get().Feet(body)
	return if feet then Vector3.new(feet.x, feet.y, feet.z) else nil
end

local function halfOf(body: Types.TBody): number
	local shape = Field.Get().Shape(body)
	return if shape then shape.z else 1
end

local function remove(pad: TPad)
	if pads[pad.Id] ~= pad then return end
	pads[pad.Id] = nil
	ServerNetworkBouncePad.Gone.FireAll(pad.Id)
end

-- Whether `at` is on `pad`, `slack` studs past its rim.
local function isOn(pad: TPad, at: Vector3, slack: number): boolean
	local offset = at - pad.At
	return math.abs(offset.Y) <= Tune.HEIGHT and (offset * FLAT).Magnitude <= pad.Ability.Radius + slack
end

-- The living bodies standing on `pad` into `on` (cleared), none in the air, in a belly nor known to be too heavy: a boss
-- counts by its near side.
local function gatherOn(pad: TPad): number
	local field = Field.Get()
	local count = 0
	table.clear(on)
	for _, body in field.Bodies(pad.At, pad.Ability.Radius + Tune.GRACE, candidates, true) do
		local feet = feetOf(body)
		if not feet or not field.IsLiving(body) or pad.Heavy[body] then continue end
		if Falls.IsUp(body) or Swallowed.Is(body) then continue end
		if not isOn(pad, feet, Tune.GRACE) then continue end
		count += 1
		on[count] = body
	end
	for _, boss in field.Bosses(bosses) do
		local feet = feetOf(boss)
		if not feet or not field.IsLiving(boss) or pad.Heavy[boss] or table.find(on, boss) then continue end
		if not isOn(pad, feet, halfOf(boss)) then continue end
		count += 1
		on[count] = boss
	end
	return count
end

-- How many bodies one coming down at `at` lands on, a boss worth Tune.BOSS of them.
local function worthOf(pad: TPad, at: Vector3, body: Types.TBody): number
	local field = Field.Get()
	local worth = 0
	for _, other in field.Bodies(at, (pad.Ability.BlastRadius or 0) + 1, around) do
		if other == body or Falls.IsUp(other) or not field.IsLiving(other) then continue end
		worth += if field.IsBoss(other) then Tune.BOSS else 1
	end
	return worth
end

-- As far from `feet` toward `to` as there is floor to come down on, at that floor.
local function reach(feet: Vector3, to: Vector3): Vector3
	local field = Field.Get()
	local across = (to - feet) * FLAT
	local distance = across.Magnitude
	if distance < 0.5 then return feet end
	local way = across / distance
	local from = vector.create(feet.X, feet.Y, feet.Z)
	local at = feet + way * field.Reach(from, way, distance)
	local y = field.FloorY(at.X, at.Z, feet.Y + Tune.HEIGHT)
	return Vector3.new(at.X, y or feet.Y, at.Z)
end

-- The boss whose near side is nearest `pad`, within BOSS_WITHIN of its rim, or nil.
local function bossNear(pad: TPad): Vector3?
	local best, found = pad.Ability.Radius + Tune.BOSS_WITHIN, nil
	for _, boss in Field.Get().Bosses(bosses) do
		local feet = feetOf(boss)
		if not feet or not Field.Get().IsLiving(boss) then continue end
		local gap = ((feet - pad.At) * FLAT).Magnitude - halfOf(boss)
		if gap < best and math.abs(feet.Y - pad.At.Y) < Tune.BOSS_WITHIN then
			best, found = gap, feet
		end
	end
	return found
end

-- How far round from its face `offset` (flat, off its middle) is: 0 straight before it, above 0 to its left.
local function turnOf(pad: TPad, offset: Vector3): number
	return math.atan2(pad.Face:Cross(offset).Y, pad.Face:Dot(offset))
end

-- Whether one standing at `feet` is on its near edge, before its face.
local function isNear(pad: TPad, feet: Vector3): boolean
	local offset = (feet - pad.At) * FLAT
	return offset.Magnitude > pad.Ability.Radius * Tune.NEAR_OUT and math.abs(turnOf(pad, offset)) < Tune.NEAR_WIDE
end

-- Where `body` comes down on its bounce number `bounce`: some straight back on the pad while it has bounces left, some on
-- a boss near by, the rest out past the rim, where they land on the most others.
local function landingOf(pad: TPad, body: Types.TBody, feet: Vector3, bounce: number, boss: Vector3?): Vector3
	local radius = pad.Ability.Radius
	local hidesFace = isNear(pad, feet)
	if not hidesFace and bounce < Tune.BOUNCES and random:NextNumber() < Tune.RETURN[bounce] then
		local angle, out = random:NextNumber(0, 2 * math.pi), radius * Tune.RETURN_WITHIN * random:NextNumber()
		return reach(feet, pad.At + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out)
	end
	if boss and random:NextNumber() < Tune.AT_BOSS then
		return reach(feet, boss + Vector3.new(random:NextNumber(-3, 3), 0, random:NextNumber(-3, 3)))
	end

	local offset = (feet - pad.At) * FLAT
	local straight = if offset.Magnitude > 0.3 then turnOf(pad, offset) else random:NextNumber(-math.pi, math.pi)
	local best, bestWorth = feet, -1
	for _ = 1, Tune.TRIES do
		local angle = straight + random:NextNumber(-Tune.SIDEWAYS, Tune.SIDEWAYS)
		local side = if straight < 0 then -1 else 1
		if hidesFace then
			angle = side * random:NextNumber(Tune.NEAR_ASIDE.Min, Tune.NEAR_ASIDE.Max)
		elseif math.abs(angle) < Tune.NEAR_CLEAR then
			angle = side * (Tune.NEAR_CLEAR + math.abs(angle))
		end
		local out = radius + random:NextNumber(Tune.OUT.Min, Tune.OUT.Max)
		local to = reach(feet, pad.At + CFrame.Angles(0, angle, 0):VectorToWorldSpace(pad.Face) * out)
		local worth = worthOf(pad, to, body)
		if worth > bestWorth then
			best, bestWorth = to, worth
		end
	end
	return best
end

-- Whether a boss stands where a body came down at `at`: it lands on the boss then, pad or no pad.
local function isOnBoss(pad: TPad, at: Vector3): boolean
	for _, boss in Field.Get().Bosses(bosses) do
		local feet = feetOf(boss)
		if feet and ((feet - at) * FLAT).Magnitude - halfOf(boss) <= (pad.Ability.BlastRadius or 0) then return true end
	end
	return false
end

-- A body of `pad`'s is down on it after its bounce number `bounce`: the pad takes it if it still lies there, to throw it
-- up again on the next step.
local function catch(pad: TPad, body: Types.TBody, bounce: number): boolean
	if pads[pad.Id] ~= pad then return false end
	table.insert(caught, { Pad = pad, Body = body, Bounce = bounce + 1 })
	return true
end

-- Throws `bodies` up off `pad` on their bounce number `bounce`, slapped as they go; what will not fly only takes the
-- slap, and is thrown at again next time unless it never can be (one past MOST or still climbing out of the floor can).
local function throw(pad: TPad, bodies: { Types.TBody }, bounce: number)
	local field = Field.Get()
	local ability = pad.Ability
	local damage = ability.Damage or 0
	field.Damage(getCharacterEntityFromPlayer(pad.Owner), bodies, damage * Tune.SLAP)

	local boss = bossNear(pad)
	local flung: { TFlung } = {}
	for _, body in bodies do
		local id, feet = field.Id(body), feetOf(body)
		if not id or not feet or not field.IsLiving(body) then continue end
		local spread = random:NextNumber(-Tune.SECONDS_SPREAD, Tune.SECONDS_SPREAD)
		local seconds = math.min(Tune.SECONDS[bounce] * (1 + spread), BouncePadCore.SecondsTo(pad.Headroom))
		local to = landingOf(pad, body, feet, bounce, boss)
		local isBack = bounce < Tune.BOUNCES and isOn(pad, to, 0) and not isOnBoss(pad, to)
		local isUp = #flung < Tune.MOST
			and Falls.Fling({
				Player = pad.Owner,
				Body = body,
				To = vector.create(to.X, to.Y, to.Z),
				Height = BouncePadCore.Height(seconds),
				Seconds = seconds,
				Damage = damage * Tune.LAND[bounce],
				UnderShare = Tune.UNDER,
				Radius = ability.BlastRadius or 0,
				Reach = Tune.LAND_HEIGHT,
				LieSeconds = Tune.LIE,
				LieWalk = Tune.LIE_WALK,
				Catch = if isBack
					then function(landed: Types.TBody): boolean
						return catch(pad, landed, bounce)
					end
					else nil,
			})
		if isUp then
			table.insert(flung, { Id = id, To = to, Seconds = seconds, IsBack = isBack })
		elseif field.IsGrounded(body) then
			pad.Heavy[body] = true
		end
	end
	ServerNetworkBouncePad.Flung.FireAll(pad.Id, bounce, flung)
end

-- Whether any of those just gathered (`on`) stands before its face.
local function isFaceHidden(pad: TPad): boolean
	for _, body in on do
		local feet = feetOf(body)
		if feet and isNear(pad, feet) then return true end
	end
	return false
end

local function throwOn(pad: TPad, now: number)
	pad.ThrowsAt = math.huge
	pad.ThrewAt = now
	if gatherOn(pad) > 0 then throw(pad, table.clone(on), 1) end
end

-- The bodies caught since the last step go up again, each pad's of one bounce in one throw.
local function throwCaught()
	while #caught > 0 do
		local first = caught[#caught]
		local bodies = {}
		for index = #caught, 1, -1 do
			local each = caught[index]
			if each.Pad ~= first.Pad or each.Bounce ~= first.Bounce then continue end
			table.insert(bodies, each.Body)
			table.remove(caught, index)
		end
		throw(first.Pad, bodies, first.Bounce)
	end
end

function BouncePad.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local player = caster.Player
	for _, pad in pads do
		if pad.Owner == player then remove(pad) end
	end

	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local field = Field.Get()
	local root = caster.Root
	-- Over no floor it comes down on the nearest toward its thrower, at worst their own.
	local floor = field.Landing(
		getCharacterFeet(root, humanoid, 0),
		AbilitiesCore.ClampAim(root.Position, aimPoint, ability.Range)
	)
	local at = Vector3.new(floor.x, floor.y, floor.z)
	repeat
		nextId = nextId % IDS + 1
	until not pads[nextId]

	local toward = (root.Position - at) * FLAT
	local face = if toward.Magnitude > 0.5 then toward else -root.CFrame.LookVector * FLAT
	local flight = BouncePadCore.FlightSeconds((at - root.Position).Magnitude)
	local _, room = field.Sight(at + UP * 2, UP * 60)
	local now = field.Clock()
	pads[nextId] = {
		Id = nextId,
		Owner = player,
		Ability = ability,
		At = at,
		Face = face.Unit,
		LandsAt = now + flight,
		EndsAt = now + flight + ability.Duration,
		ThrowsAt = math.huge,
		ThrewAt = now,
		IsDown = false,
		Headroom = room - Tune.ROOF_ROOM,
		Heavy = {},
	}
	ServerNetworkBouncePad.Thrown.FireAll(
		nextId,
		caster.InstanceId,
		at,
		math.atan2(face.X, face.Z),
		ability.Radius,
		ability.Duration,
		flight,
		ability.BlastRadius or 0
	)
end

function BouncePad.Step(now: number, _: number, _: number)
	throwCaught()
	for _, pad in pads do
		if now < pad.LandsAt then continue end
		if not pad.IsDown then
			pad.IsDown = true
			throwOn(pad, now)
			continue
		end
		if now >= pad.EndsAt then
			remove(pad)
			continue
		end
		if now >= pad.ThrowsAt then
			throwOn(pad, now)
		elseif pad.ThrowsAt == math.huge and now - pad.ThrewAt >= Tune.GAP - Tune.GIVE and gatherOn(pad) > 0 then
			pad.ThrowsAt = now + (if isFaceHidden(pad) then Tune.GIVE_NEAR else Tune.GIVE)
			ServerNetworkBouncePad.Given.FireAll(pad.Id)
		end
	end
end

-- A pad of theirs still lies there.
function BouncePad.IsBusy(player: Player): boolean
	for _, pad in pads do
		if pad.Owner == player then return true end
	end

	return false
end

function BouncePad.BodyRemoving(body: Types.TBody)
	Falls.Forget(body)
	for index = #caught, 1, -1 do
		if caught[index].Body == body then table.remove(caught, index) end
	end
	for _, pad in pads do
		pad.Heavy[body] = nil
	end
end

function BouncePad.Clear()
	Falls.Clear()
	table.clear(caught)
	for _, pad in pads do
		remove(pad)
	end
end

function BouncePad.PlayerLeft(player: Player)
	Falls.PlayerLeft(player)
	for index = #caught, 1, -1 do
		if caught[index].Pad.Owner == player then table.remove(caught, index) end
	end
	for _, pad in pads do
		if pad.Owner == player then remove(pad) end
	end
end

-- Walked off the range, or another class now: their pad goes, and what it threw comes down harming nobody.
BouncePad.Withdraw = BouncePad.PlayerLeft

return BouncePad :: Types.TKind
