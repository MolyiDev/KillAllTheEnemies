-- Giant Slime: a giant slime falls onto its caster, who rides in it unhurt; their own client runs the body
-- (AbilityController's GiantSlime) and this side follows the root. It swallows every monster it covers (carried along
-- inside and digested), grows with each, bounces off what is too big, squeezes between walls and under roofs, and at its
-- end, or pressed again, swells and bursts into slimelings that each hunt a monster down. Slime Ball is free and throws
-- two meanwhile (Empower, the SlimeBall kind alone). Its numbers are GiantSlimeCore's. One a caster, out until its last
-- slimeling has popped, so what it kills never fills its own meter.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local Empower = require(script.Parent.Parent.Empower)
local Falls = require(script.Parent.Parent.Falls)
local Field = require(script.Parent.Parent.Field)
local Swallowed = require(script.Parent.Parent.Swallowed)
local GiantSlimeCore = require(ReplicatedStorage.GlobalShared.Core.GiantSlimeCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkSlime = NetworkClasses.Server.GiantSlime

local SlimeTune = GiantSlimeCore.Tune
local UP = Vector3.yAxis
local GOLDEN = math.pi * (3 - math.sqrt(5))
local EMPOWERED_KINDS: { [TData.TAbilityKind]: true } = table.freeze({ SlimeBall = true })

local Tune = table.freeze({
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
	-- The room round it is felt with a ray a step, WALL_LOOKS round and one up, from LOOK_UP over its floor, out to LOOK_FAR
	-- and up to ROOF_FAR.
	WALL_LOOKS = 8,
	LOOK_UP = 2.5,
	LOOK_FAR = 24,
	ROOF_FAR = 60,
	-- Its size is told once it has moved SIZE_STEP, and every SIZE_EVERY seconds whatever it is.
	SIZE_STEP = 0.2,
	SIZE_EVERY = 1,
	-- A swallowed body is carried within this share of the reach; one LOST studs outside it LOST_AFTER seconds after its
	-- gulp got away (a ledge it would not step off, a body nothing carries).
	CARRY_IN = 0.5,
	LOST = 6,
	LOST_AFTER = 0.8,
	-- One that got away starts nothing for this long; one let out as the slime goes, however soon that is, for OUT_CALM.
	CALM_SECONDS = 1,
	OUT_CALM = 2.42,
	-- The caster's shield is renewed this far ahead.
	SHIELD_AHEAD = 0.6,
	-- A slimeling with nobody left to hunt pops where it is after this long.
	ALONE_SECONDS = 0.5,
})

type TBelly = { At: number, NextAt: number }
type TPhase = "Falling" | "Loose" | "Swelling" | "Bursting" | "Hunting"

type TSlime = {
	Caster: Types.TCaster,
	Ability: TData.TAbility,
	Phase: TPhase,
	-- The field's clock its phase ends, it came down and it swells by itself.
	Until: number,
	LandedAt: number,
	EndsAt: number,
	-- Its middle on its floor, its reach as it is and as last told, when it is told again.
	Feet: Vector3,
	Reach: number,
	Told: number,
	ToldAt: number,
	-- What its size starts from here (the range's is smaller).
	Share: number,
	-- The room as last felt: the studs to a wall each way, to the roof, and which way is felt next.
	Walls: { number },
	Roof: number,
	Look: number,
	-- Everything it swallowed so far, and what is in it now, in the order it went in.
	Swallowed: number,
	Belly: { Types.TBody },
	Held: { [Types.TBody]: TBelly },
	Bumped: { [Types.TBody]: number },
	-- Its slimelings by number: what each hunts, when it is on its head and when it pops.
	Littles: { [number]: { Target: Types.TBody?, SitsAt: number, At: Vector3 } },
}

local GiantSlime = {}

local slimes: { [Player]: TSlime } = {}

-- Scratch, reused so a step allocates nothing.
local candidates: { Types.TBody } = {}
local fresh: { Types.TBody } = {}
local freshIds: { number } = {}
local due: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local thrown: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)
-- Whom the slimelings of one hunt can go for: each body, where it is, how many studs each slimeling already after it
-- counts for, and how many are.
local preys: { Types.TBody } = {}
local preyAt: { vector } = {}
local preyCrowded: { number } = {}
local preyTaken: { [Types.TBody]: number } = {}

-- Lets `body` out, harming nothing.
local function release(slime: TSlime, body: Types.TBody)
	slime.Held[body] = nil
	Swallowed.Set(body, false)
	Field.Get().Carry(body, nil)
end

local function releaseAll(slime: TSlime)
	local field = Field.Get()
	for _, body in slime.Belly do
		release(slime, body)
		if field.IsLiving(body) then field.Calm(body, Tune.OUT_CALM) end
	end
	table.clear(slime.Belly)
end

-- Gone with no burst.
local function abort(slime: TSlime)
	slimes[slime.Caster.Player] = nil
	releaseAll(slime)
	Empower.Set(slime.Caster.Player, nil)
	ServerNetworkSlime.Ended.FireAll(slime.Caster.InstanceId)
end

-- The slime kept on its caster: its middle on the floor under them.
local function follow(slime: TSlime, root: BasePart)
	local position = root.Position
	local floorY = Field.Get().FloorY(position.X, position.Z, position.Y)
	slime.Feet = Vector3.new(position.X, floorY or slime.Feet.Y, position.Z)
end

-- One more look at the room round it.
local function feel(slime: TSlime)
	local field = Field.Get()
	local from = slime.Feet + UP * Tune.LOOK_UP
	local look = slime.Look
	slime.Look = look % (Tune.WALL_LOOKS + 1) + 1
	if look > Tune.WALL_LOOKS then
		local hit, far = field.Sight(from, UP * Tune.ROOF_FAR)
		slime.Roof = if hit then far + Tune.LOOK_UP else math.huge
		return
	end
	local angle = (look - 1) / Tune.WALL_LOOKS * 2 * math.pi
	local hit, far = field.Sight(from, Vector3.new(math.cos(angle), 0, math.sin(angle)) * Tune.LOOK_FAR)
	slime.Walls[look] = if hit then far else math.huge
end

-- Toward the size it wants in the room it has, and told.
local function grow(slime: TSlime, now: number, dt: number)
	local walls, half = slime.Walls, Tune.WALL_LOOKS / 2
	local room = math.huge
	for index = 1, half do
		room = math.min(room, walls[index] + walls[index + half])
	end
	local wanted = GiantSlimeCore.Reach(slime.Ability.Radius * slime.Share, slime.Swallowed)
	local fit = GiantSlimeCore.Fit(wanted, room, slime.Roof)
	local step = SlimeTune.SIZE_SPEED * dt
	slime.Reach += math.clamp(fit - slime.Reach, -step, step)
	Empower.SetReach(slime.Caster.Player, slime.Reach)
	if math.abs(slime.Reach - slime.Told) < Tune.SIZE_STEP and now < slime.ToldAt then return end
	slime.Told = slime.Reach
	slime.ToldAt = now + Tune.SIZE_EVERY
	ServerNetworkSlime.Sized.FireAll(
		slime.Caster.InstanceId,
		slime.Reach,
		math.min(slime.Swallowed, 65535),
		math.max(slime.EndsAt - now, 0)
	)
end

-- Whether `body` is too big to swallow. What does not walk (a crystal, a nest, a mound) is no meal either.
local function isTooBig(body: Types.TBody, aim: vector): boolean
	local field = Field.Get()
	if field.IsBoss(body) or aim.y > SlimeTune.BIG_TALL or aim.z > SlimeTune.BIG_WIDE then return true end
	return field.IsFixed(body)
end

-- A body is in front of a wall the slime is pressed against, or behind it.
local function isWalled(slime: TSlime, where: vector): boolean
	local from = slime.Feet + UP * Tune.LOOK_UP
	local to = Vector3.new(where.x, math.max(where.y, slime.Feet.Y) + Tune.LOOK_UP, where.z)
	return Field.Get().Sight(from, to - from) ~= nil
end

local function isPressed(slime: TSlime): boolean
	for _, far in slime.Walls do
		if far < slime.Reach then return true end
	end
	return false
end

-- Every body it covers goes in, but one in the air or in a belly already; one too big is struck and shoved, and it
-- bounces.
local function swallow(slime: TSlime, now: number)
	local field = Field.Get()
	local feet, reach = slime.Feet, slime.Reach
	local caster, damage = slime.Caster, slime.Ability.Damage or 0
	local isTight = isPressed(slime)

	table.clear(fresh)
	table.clear(freshIds)
	field.Bodies(feet, reach + Tune.MAX_BODY_RADIUS, candidates)
	for _, body in candidates do
		if Swallowed.Is(body) or Falls.IsUp(body) or not field.IsLiving(body) then continue end
		local where, aim = field.Feet(body), field.Shape(body)
		if not where or not aim or math.abs(where.y - feet.Y) > SlimeTune.FLOOR then continue end
		local dx, dz = where.x - feet.X, where.z - feet.Z
		local away = dx * dx + dz * dz
		if isTooBig(body, aim) then
			local near = reach + aim.z
			if away > near * near or now < (slime.Bumped[body] or 0) then continue end
			slime.Bumped[body] = now + SlimeTune.BUMP_SECONDS
			one[1] = body
			field.Damage(caster.CharacterEntity, one, damage * SlimeTune.BUMP_SHARE)
			if not field.IsBoss(body) and field.IsLiving(body) then
				field.Push(one, if away > 0.01 then Vector3.new(dx, 0, dz) else Vector3.xAxis, SlimeTune.BUMP_SHOVE)
			end
			ServerNetworkSlime.Bumped.FireAll(caster.InstanceId, Vector3.new(where.x, feet.Y, where.z))
			continue
		end
		local near = reach * SlimeTune.REACH_IN
		if away > near * near or #slime.Belly + #fresh >= SlimeTune.BELLY_MOST then continue end
		if isTight and isWalled(slime, where) then continue end
		local id = field.Id(body)
		if not id then continue end
		fresh[#fresh + 1] = body
		freshIds[#freshIds + 1] = id
	end

	if #fresh == 0 then return end
	for _, body in fresh do
		table.insert(slime.Belly, body)
		slime.Held[body] = { At = now, NextAt = now + SlimeTune.DIGEST_FROM }
		Swallowed.Set(body, true)
		-- Kept calm from one bite to the next (digest), never for its whole time: the slime can go long before it.
		field.Calm(body, SlimeTune.DIGEST_FROM + Tune.OUT_CALM)
	end
	slime.Swallowed += #fresh
	ServerNetworkSlime.Swallowed.FireAll(caster.InstanceId, freshIds)
end

-- What is in it is carried along and digested; what died is out of it, and what got away is told.
local function digest(slime: TSlime, now: number)
	local field = Field.Get()
	local belly, feet = slime.Belly, slime.Feet
	local lost = slime.Reach + Tune.LOST

	table.clear(due)
	table.clear(freshIds)
	local kept = 0
	for index = 1, #belly do
		local body = belly[index]
		local held = slime.Held[body]
		local where = if held and field.IsLiving(body) then field.Feet(body) else nil
		if not held or not where then
			release(slime, body)
			continue
		end
		local dx, dz = where.x - feet.X, where.z - feet.Z
		-- (The range's dummies are held to their stands: nothing carries one, and none gets away.)
		if not field.QuickSeconds and now - held.At > Tune.LOST_AFTER and dx * dx + dz * dz > lost * lost then
			release(slime, body)
			field.Calm(body, Tune.CALM_SECONDS)
			local id = field.Id(body)
			if id then freshIds[#freshIds + 1] = id end
			continue
		end

		kept += 1
		belly[kept] = body
		local out = slime.Reach * Tune.CARRY_IN * math.sqrt((index - 0.5) / math.max(#belly, 6))
		local angle = index * GOLDEN
		field.Carry(body, vector.create(feet.X + math.cos(angle) * out, feet.Y, feet.Z + math.sin(angle) * out))
		if now < held.NextAt then continue end
		held.NextAt += SlimeTune.DIGEST_EVERY
		field.Calm(body, SlimeTune.DIGEST_EVERY + Tune.OUT_CALM)
		due[#due + 1] = body
	end
	for index = kept + 1, #belly do
		belly[index] = nil
	end

	if #freshIds > 0 then ServerNetworkSlime.Loosed.FireAll(slime.Caster.InstanceId, freshIds) end
	if #due == 0 then return end
	field.Damage(slime.Caster.CharacterEntity, due, (slime.Ability.Damage or 0) * SlimeTune.DIGEST_SHARE, true)
end

-- Every living body within `reach` of `center` on its floor, but what is in `apart`, into `into` (cleared).
local function gather(center: Vector3, reach: number, apart: { [Types.TBody]: any }?, into: { Types.TBody })
	local field = Field.Get()
	table.clear(into)
	field.Bodies(center, reach + Tune.MAX_BODY_RADIUS, candidates, true)
	for _, body in candidates do
		local where, aim = field.Feet(body), field.Shape(body)
		if not where or not aim or not field.IsLiving(body) or (apart and apart[body]) then continue end
		if math.abs(where.y - center.Y) > SlimeTune.FLOOR * 1.5 then continue end
		local dx, dz = where.x - center.X, where.z - center.Z
		local near = reach + aim.z
		if dx * dx + dz * dz <= near * near then into[#into + 1] = body end
	end
end

-- The living of `bodies` thrown up at `up` and `studs` out from `center`, but what a slime holds.
local function throw(bodies: { Types.TBody }, center: Vector3, up: number, studs: number)
	local field = Field.Get()
	table.clear(thrown)
	for _, body in bodies do
		if not field.IsLiving(body) or field.IsBoss(body) or Swallowed.Is(body) then continue end
		thrown[#thrown + 1] = body
	end
	if #thrown == 0 then return end
	field.Toss(thrown, up)
	for _, body in thrown do
		local where = field.Feet(body)
		if not where then continue end
		local away = Vector3.new(where.x - center.X, 0, where.z - center.Z)
		one[1] = body
		field.Push(one, if away.Magnitude > 0.1 then away else Vector3.xAxis, studs)
	end
end

local function land(slime: TSlime, now: number)
	slime.Phase = "Loose"
	slime.LandedAt = now
	slime.EndsAt = now + slime.Ability.Duration
	for _ = 0, Tune.WALL_LOOKS do
		feel(slime)
	end
	local reach = slime.Reach + SlimeTune.LAND_PAST
	ServerNetworkSlime.Landed.FireAll(slime.Caster.InstanceId, slime.Feet, reach)
	swallow(slime, now)
	gather(slime.Feet, reach, slime.Held, struck)
	if #struck == 0 then return end
	Field.Get().Damage(slime.Caster.CharacterEntity, struck, (slime.Ability.Damage or 0) * SlimeTune.LAND_SHARE)
	throw(struck, slime.Feet, SlimeTune.LAND_TOSS, SlimeTune.LAND_SHOVE)
end

local function swell(slime: TSlime, now: number)
	slime.Phase = "Swelling"
	slime.EndsAt = math.min(slime.EndsAt, now)
	slime.Until = now + SlimeTune.SWELL_SECONDS
	ServerNetworkSlime.Swelling.FireAll(slime.Caster.InstanceId, SlimeTune.SWELL_SECONDS)
end

local function burst(slime: TSlime, now: number)
	slime.Phase = "Bursting"
	slime.Until = now + SlimeTune.BURST_LEAD
	Empower.Set(slime.Caster.Player, nil)
	Field.Get().Shield(slime.Caster.CharacterEntity, SlimeTune.AFTER_SHIELD)
	ServerNetworkSlime.Burst.FireAll(
		slime.Caster.InstanceId,
		slime.Feet,
		GiantSlimeCore.BurstReach(slime.Ability, slime.Reach),
		math.min(slime.Swallowed, 65535),
		GiantSlimeCore.Littles(slime.Swallowed)
	)
end

-- The living bodies any of the slimelings `numbers` can reach, gathered once for all of them: a burst sends up to
-- LITTLE_MOST in one frame.
local function gatherPreys(slime: TSlime, numbers: { number })
	local field = Field.Get()
	local center, spread = slime.Littles[numbers[1]].At, 0
	for _, number in numbers do
		local offset = slime.Littles[number].At - center
		spread = math.max(spread, math.sqrt(offset.X * offset.X + offset.Z * offset.Z))
	end

	table.clear(preys)
	field.Bodies(center, SlimeTune.HUNT_REACH + spread, candidates)
	local count = 0
	for _, body in candidates do
		local where = field.Feet(body)
		if not where or not field.IsLiving(body) or Swallowed.Is(body) then continue end
		count += 1
		preys[count] = body
		preyAt[count] = where
		-- A boss takes any number of them; anything else one, while there is another left.
		preyCrowded[count] = if field.IsBoss(body) then 8 else SlimeTune.HUNT_REACH
	end

	table.clear(preyTaken)
	for _, little in slime.Littles do
		local target = little.Target
		if target then preyTaken[target] = (preyTaken[target] or 0) + 1 end
	end
end

-- The one of `preys` for a slimeling at `from`, its own from here on: the nearest one the fewest others are after.
local function prey(from: Vector3): Types.TBody?
	local best: Types.TBody?, score = nil, math.huge
	for index, body in preys do
		local where = preyAt[index]
		if math.abs(where.y - from.Y) > SlimeTune.FLOOR * 2 then continue end
		local dx, dz = where.x - from.X, where.z - from.Z
		local far = math.sqrt(dx * dx + dz * dz)
		if far > SlimeTune.HUNT_REACH then continue end
		local value = far + (preyTaken[body] or 0) * preyCrowded[index]
		if value < score then
			best, score = body, value
		end
	end

	if best then preyTaken[best] = (preyTaken[best] or 0) + 1 end
	return best
end

-- Sends slimelings `numbers` after a body each, all told together.
local function hunt(slime: TSlime, numbers: { number }, now: number, isFirst: boolean)
	local field = Field.Get()
	local targets, seconds = table.create(#numbers), table.create(#numbers)
	gatherPreys(slime, numbers)
	for index, number in numbers do
		local little = slime.Littles[number]
		local target = prey(little.At)
		local where = if target then field.Feet(target) else nil
		local takes = Tune.ALONE_SECONDS
		if where then
			local far = Vector3.new(where.x - little.At.X, 0, where.z - little.At.Z).Magnitude
			takes = math.clamp(far / SlimeTune.HUNT_SPEED, SlimeTune.HUNT_LEAST, SlimeTune.HUNT_MOST)
		end
		if isFirst then
			takes += index * SlimeTune.LITTLE_STAGGER
		end
		little.Target = target
		little.SitsAt = now + takes
		targets[index] = if target then field.Id(target) or 0 else 0
		seconds[index] = takes
	end
	ServerNetworkSlime.Hunting.FireAll(slime.Caster.InstanceId, numbers, targets, seconds)
end

-- The blow of the burst, on what was in it and round it, and the slimelings on their way.
local function deal(slime: TSlime, now: number)
	local at = slime.Feet
	slime.Phase = "Hunting"
	releaseAll(slime)
	gather(at, GiantSlimeCore.BurstReach(slime.Ability, slime.Reach), nil, struck)
	if #struck > 0 then
		local damage = (slime.Ability.Damage or 0) * GiantSlimeCore.BurstScale(slime.Swallowed)
		Field.Get().Damage(slime.Caster.CharacterEntity, struck, damage)
		throw(struck, at, SlimeTune.BURST_TOSS, SlimeTune.BURST_SHOVE)
	end

	local numbers = {}
	for number = 1, GiantSlimeCore.Littles(slime.Swallowed) do
		slime.Littles[number] = { Target = nil, SitsAt = 0, At = at }
		numbers[number] = number
	end
	hunt(slime, numbers, now, true)
end

-- The slimelings: one whose prey fell turns to another, one on a head pops there. Over once none is left.
local function stepLittles(slime: TSlime, now: number)
	local field = Field.Get()
	local lost: { number }? = nil
	for number, little in slime.Littles do
		local target = little.Target
		local where = if target and field.IsLiving(target) then field.Feet(target) else nil
		if where then
			little.At = Vector3.new(where.x, where.y, where.z)
		elseif target and now < little.SitsAt then
			little.Target = nil
			lost = lost or {}
			table.insert(lost :: { number }, number)
			continue
		end
		if now < little.SitsAt + SlimeTune.SIT_SECONDS then continue end
		slime.Littles[number] = nil
		if not target then continue end
		gather(little.At, SlimeTune.LITTLE_REACH, nil, struck)
		if #struck == 0 then continue end
		local damage = (slime.Ability.Damage or 0) * SlimeTune.LITTLE_SHARE
		field.Damage(slime.Caster.CharacterEntity, struck, damage)
	end
	if lost then hunt(slime, lost, now, false) end
	if next(slime.Littles) == nil then slimes[slime.Caster.Player] = nil end
end

local function stepSlime(slime: TSlime, now: number, dt: number)
	-- The slimelings go on without their caster.
	if slime.Phase == "Hunting" then
		stepLittles(slime, now)
		return
	end

	local field = Field.Get()
	local root = field.Root(slime.Caster.CharacterEntity)
	if not root then
		abort(slime)
		return
	end
	follow(slime, root)
	if slime.Phase == "Falling" then
		if now >= slime.Until then land(slime, now) end
		return
	end
	if slime.Phase == "Bursting" then
		if now >= slime.Until then deal(slime, now) end
		return
	end

	field.Shield(slime.Caster.CharacterEntity, Tune.SHIELD_AHEAD)
	feel(slime)
	grow(slime, now, dt)
	if slime.Phase == "Swelling" then
		digest(slime, now)
		if now >= slime.Until then burst(slime, now) end
		return
	end
	swallow(slime, now)
	digest(slime, now)
	-- Its caster is taken somewhere (sat in a pod): it is over.
	if now >= slime.EndsAt or root.Anchored then swell(slime, now) end
end

function GiantSlime.Cast(caster: Types.TCaster, ability: TData.TAbility, _: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local share = if field.QuickSeconds then SlimeTune.RANGE_SHARE else 1
	local reach = ability.Radius * share
	local slime: TSlime = {
		Caster = caster,
		Ability = ability,
		Phase = "Falling",
		Until = now + SlimeTune.FALL_SECONDS,
		LandedAt = 0,
		EndsAt = now + SlimeTune.FALL_SECONDS + ability.Duration,
		Feet = caster.Root.Position,
		Reach = reach,
		Told = reach,
		ToldAt = 0,
		Share = share,
		Walls = table.create(Tune.WALL_LOOKS, math.huge),
		Roof = math.huge,
		Look = 1,
		Swallowed = 0,
		Belly = {},
		Held = {},
		Bumped = {},
		Littles = {},
	}
	slimes[caster.Player] = slime
	follow(slime, caster.Root)
	field.Shield(caster.CharacterEntity, SlimeTune.FALL_SECONDS + Tune.SHIELD_AHEAD)
	Empower.Set(caster.Player, {
		Since = now,
		Until = slime.EndsAt + SlimeTune.SWELL_SECONDS,
		Size = SlimeTune.EMPOWERED_SIZE,
		Cooldown = ability.EmpoweredCooldown or 0,
		Passives = nil,
		Reach = reach,
		Kinds = EMPOWERED_KINDS,
	})
	ServerNetworkSlime.Dropped.FireAll(caster.InstanceId, slime.Feet, SlimeTune.FALL_SECONDS, reach, ability.Duration)
end

-- Pressed again: full or not, it bursts now.
function GiantSlime.Recast(caster: Types.TCaster, _: TData.TAbility, _: Vector3)
	local slime = slimes[caster.Player]
	if not slime or slime.Phase ~= "Loose" then return end
	local now = Field.Get().Clock()
	if now - slime.LandedAt < SlimeTune.RECAST_AFTER then return end
	swell(slime, now)
end

function GiantSlime.Step(now: number, dt: number, _: number)
	for _, slime in slimes do
		stepSlime(slime, now, dt)
	end
end

function GiantSlime.IsOut(player: Player): boolean
	return slimes[player] ~= nil
end

function GiantSlime.Clear()
	for _, slime in slimes do
		abort(slime)
	end
end

function GiantSlime.PlayerLeft(player: Player)
	local slime = slimes[player]
	if slime then abort(slime) end
end

-- Walked off the range, or another class now: the slime goes, harming nothing.
GiantSlime.Withdraw = GiantSlime.PlayerLeft

-- Nothing hurts whoever is inside.
function GiantSlime.Guard(player: Player, amount: number): number
	local slime = slimes[player]
	return if slime and slime.Phase ~= "Hunting" then 0 else amount
end

function GiantSlime.BodyRemoving(body: Types.TBody)
	Swallowed.Set(body, false)
	for _, slime in slimes do
		slime.Bumped[body] = nil
		slime.Held[body] = nil
	end
end

return GiantSlime :: Types.TKind
