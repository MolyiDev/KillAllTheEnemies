-- Slime Ball: a ball of jelly thrown at the body under the crosshair that splits in two on everything it hits, 1, 2, 4
-- and 8, each half flying at a monster of its own (never one another ball is on its way to while others are free), the
-- last eight popping. A ball whose monster is gone turns to another in the air. With no monster near, a ball sits on the
-- floor looking round, jumps at the first that comes and pops if none does: a throw at nobody splits on the floor. Its
-- numbers are SlimeBallCore's. Out of a Giant Slime's mouth (Empower) it is two at once, each bigger, never after one body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Swallowed = require(script.Parent.Parent.Swallowed)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local GiantSlimeCore = require(ReplicatedStorage.GlobalShared.Core.GiantSlimeCore)
local SlimeBallCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBallCore)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkSlimeBall = NetworkClasses.Server.SlimeBall

local Tune = SlimeBallCore.Tune
local GENERATIONS = SlimeBallCore.GENERATIONS
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
-- A ball is on a u16 on the wire.
local IDS = 65535
-- How near the aimed point a body is the one aimed at (studs past its own half width), and a body of no known shape.
local ON_BODY = 1.5
local CHEST, HEIGHT, HALF = 2.5, 5, 1

-- What the balls of one throw share: how often it has hit each body, and when its last ones come down (the first of
-- them, how many have their turn, how many there will be).
type TBrood = { Hits: { [any]: number }, ChainFrom: number, Chained: number, Chain: number }
type TBall = {
	Id: number,
	Owner: Player,
	Ability: TData.TAbility,
	Generation: number,
	-- What it flies at, or nil for a spot on the floor.
	Body: Types.TBody?,
	-- Its body left the field: it turns to another on the next step.
	IsLost: boolean,
	-- Where it set off, and where it comes down (its body's chest as last seen).
	From: Vector3,
	To: Vector3,
	LeftAt: number,
	LandsAt: number,
	-- On the floor looking round: when it looks next, and when it gives up.
	IsSitting: boolean,
	LooksAt: number,
	PopsAt: number,
	-- How many times its size it is (and its splat's reach): 1 but for a giant's.
	Size: number,
	Brood: TBrood,
}

local SlimeBall = {}

local balls: { [number]: TBall } = {}
local nextId = 0
local random = Random.new()
-- How many balls are on their way to each body.
local taken: { [any]: number } = {}

-- Scratch, reused.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = {}
local due: { TBall } = {}
-- The best few monsters of one look round (seek), the best first.
local bestBodies: { Types.TBody } = {}
local bestChests: { Vector3 } = {}
local bestScores: { number } = {}

local function feetOf(body: Types.TBody): Vector3?
	local feet = Field.Get().Feet(body)
	return if feet then Vector3.new(feet.x, feet.y, feet.z) else nil
end

local function chestOf(body: Types.TBody): Vector3?
	local feet = feetOf(body)
	if not feet then return nil end
	local shape = Field.Get().Shape(body)
	return feet + UP * (if shape then shape.x else CHEST)
end

local function aimAt(ball: TBall, body: Types.TBody?)
	local before = ball.Body
	if before then
		local left = (taken[before] or 1) - 1
		taken[before] = if left > 0 then left else nil
	end
	ball.Body = body
	if body then taken[body] = (taken[body] or 0) + 1 end
end

local function remove(ball: TBall)
	if balls[ball.Id] ~= ball then return end
	aimAt(ball, nil)
	balls[ball.Id] = nil
end

local function make(owner: Player, ability: TData.TAbility, generation: number, size: number, brood: TBrood): TBall
	repeat
		nextId = nextId % IDS + 1
	until not balls[nextId]
	local ball: TBall = {
		Id = nextId,
		Owner = owner,
		Ability = ability,
		Generation = generation,
		Body = nil,
		IsLost = false,
		From = Vector3.zero,
		To = Vector3.zero,
		LeftAt = 0,
		LandsAt = 0,
		IsSitting = false,
		LooksAt = 0,
		PopsAt = 0,
		Size = size,
		Brood = brood,
	}
	balls[nextId] = ball
	return ball
end

local function send(ball: TBall, body: Types.TBody?, from: Vector3, to: Vector3, seconds: number)
	local now = Field.Get().Clock()
	aimAt(ball, body)
	ball.From, ball.To = from, to
	ball.LeftAt, ball.LandsAt = now, now + seconds
	ball.IsSitting = false
	ball.IsLost = false
end

local function wireOf(ball: TBall): number
	local body = ball.Body
	return if body then Field.Get().Id(body) or 0 else 0
end

local function isSeen(from: Vector3, to: Vector3): boolean
	local offset = to - from
	local wall, length = Field.Get().Sight(from, offset)
	return wall == nil or length >= offset.Magnitude - 1
end

-- The monster a ball at `from` goes for: the nearest within SEEK that no other ball is on its way to, ahead of any that
-- one is, one its throw has not hit yet ahead of those it has, and off `apart` (the way its other half goes). Never
-- through a wall, nor one in a belly.
local function seek(from: Vector3, hits: { [any]: number }, apart: Vector3?): Types.TBody?
	local field = Field.Get()
	local most, count = Tune.CHECKS, 0
	for _, body in field.Bodies(from, Tune.SEEK, candidates) do
		if not field.IsLiving(body) or Swallowed.Is(body) then continue end
		local chest = chestOf(body)
		if not chest or math.abs(chest.Y - from.Y) > Tune.SEEK / 2 then continue end
		local across = (chest - from) * FLAT
		local distance = across.Magnitude
		local score = distance + (taken[body] or 0) * Tune.TAKEN + (hits[body] or 0) * Tune.HIT
		if apart and distance > 0.1 then
			score += math.max(across.Unit:Dot(apart), 0) * Tune.SAME_WAY
		end
		if count == most and score >= bestScores[most] then continue end
		count = math.min(count + 1, most)
		local at = count
		while at > 1 and bestScores[at - 1] > score do
			bestBodies[at], bestChests[at], bestScores[at] = bestBodies[at - 1], bestChests[at - 1], bestScores[at - 1]
			at -= 1
		end
		bestBodies[at], bestChests[at], bestScores[at] = body, chest, score
	end

	for index = 1, count do
		if isSeen(from, bestChests[index]) then return bestBodies[index] end
	end

	return nil
end

-- The floor a ball falls to round `at`, `studs` off along `way`.
local function floorAt(at: Vector3, way: Vector3, studs: number): Vector3
	local to = at + way * studs
	local spot = if isSeen(at + UP, to + UP) then to else at
	local y = Field.Get().FloorY(spot.X, spot.Z, at.Y + 2)
	return Vector3.new(spot.X, y or at.Y, spot.Z)
end

-- The splat of `ball` on what it met: every living body in it is hurt and nudged off it. True when it met any.
local function splat(ball: TBall, at: Vector3): boolean
	local field = Field.Get()
	local generation = GENERATIONS[ball.Generation]
	local count = 0
	table.clear(struck)
	field.Bodies(at, ball.Ability.Radius * ball.Size * generation.Splat, candidates, true)
	for _, body in candidates do
		local feet = feetOf(body)
		if not feet or math.abs(feet.Y - at.Y) > Tune.HEIGHT or not field.IsLiving(body) then continue end
		count += 1
		struck[count] = body
	end
	-- Its own body is always hit: a wide one's middle can be further off than the splat goes.
	local target = ball.Body
	if target and field.IsLiving(target) and not table.find(struck, target) then
		count += 1
		struck[count] = target
	end
	if count == 0 then return false end

	for _, body in struck do
		ball.Brood.Hits[body] = (ball.Brood.Hits[body] or 0) + 1
	end
	field.Damage(getCharacterEntityFromPlayer(ball.Owner), struck, (ball.Ability.Damage or 0) * generation.Damage)
	if not target or not field.IsLiving(target) then return true end
	local way = (ball.To - ball.From) * FLAT
	one[1] = target
	field.Push(one, if way.Magnitude > 0.1 then way else Vector3.xAxis, Tune.SHOVE)
	return true
end

-- How long a half of `generation` takes over `studs`: its own hop, or for one of the last its turn in the brood's chain.
local function hopSeconds(brood: TBrood, generation: number, studs: number): number
	if generation < SlimeBallCore.LAST then return SlimeBallCore.HopSeconds(generation, studs, random:NextNumber()) end
	local now = Field.Get().Clock()
	if brood.Chained == 0 then
		brood.ChainFrom = now + SlimeBallCore.HopSeconds(generation, studs, 0.5) + Tune.CHAIN_WAITS
	end
	local at = brood.ChainFrom + brood.Chained * Tune.CHAIN / math.max(brood.Chain - 1, 1)
	brood.Chained += 1
	return math.max(at - now, Tune.CHAIN_LEAST)
end

-- `ball` in two at `at`: each half to a monster of its own, or off across the floor with none near.
local function split(ball: TBall, at: Vector3, isHit: boolean)
	local generation = ball.Generation + 1
	local halves = {}
	local angle = random:NextNumber(0, 2 * math.pi)
	local apart: Vector3? = nil
	for side = 0, 1 do
		local half = make(ball.Owner, ball.Ability, generation, ball.Size, ball.Brood)
		local body = seek(at, ball.Brood.Hits, apart)
		local chest = if body then chestOf(body) else nil
		local turned = angle + side * math.pi + random:NextNumber(-0.5, 0.5)
		local to = chest or floorAt(at, Vector3.new(math.cos(turned), 0, math.sin(turned)), Tune.FLOOR_HOP)
		local across = (to - at) * FLAT
		apart = if across.Magnitude > 0.1 then across.Unit else nil
		local seconds = hopSeconds(ball.Brood, generation, across.Magnitude)
		send(half, if chest then body else nil, at, to, seconds)
		halves[side + 1] = { Id = half.Id, Body = wireOf(half), Spot = to, Seconds = seconds }
	end
	ServerNetworkSlimeBall.Landed.FireAll(ball.Id, ball.Generation, at, isHit, halves)
end

-- `ball` comes down where its body is now, or on its spot.
local function land(ball: TBall)
	local at = (if ball.Body then chestOf(ball.Body) else nil) or ball.To
	ball.To = at
	local isHit = splat(ball, at)
	-- One thrown at nobody splits on the floor it meets; a half that finds nobody waits there for somebody to come.
	if not isHit and ball.Generation > 1 then
		local now = Field.Get().Clock()
		aimAt(ball, nil)
		ball.IsSitting = true
		ball.LooksAt = now + Tune.LOOK_SECONDS
		ball.PopsAt = now + Tune.WAIT_SECONDS * random:NextNumber(0.8, 1.15)
		ServerNetworkSlimeBall.Sat.FireAll(ball.Id, at)
		return
	end

	remove(ball)
	if ball.Generation >= SlimeBallCore.LAST then
		ServerNetworkSlimeBall.Landed.FireAll(ball.Id, ball.Generation, at, isHit, {})
		return
	end
	split(ball, at, isHit)
end

-- A sitting ball looks round for a monster to jump at, and pops once it has waited long enough.
local function sit(ball: TBall, now: number)
	if now >= ball.PopsAt then
		remove(ball)
		ServerNetworkSlimeBall.Landed.FireAll(ball.Id, ball.Generation, ball.To, false, {})
		return
	end
	if now < ball.LooksAt then return end
	ball.LooksAt = now + Tune.LOOK_SECONDS
	local from = ball.To
	local body = seek(from + UP, ball.Brood.Hits)
	local chest = if body then chestOf(body) else nil
	if not chest then return end
	local seconds = SlimeBallCore.HopSeconds(ball.Generation, ((chest - from) * FLAT).Magnitude, random:NextNumber())
	send(ball, body, from, chest, seconds)
	ServerNetworkSlimeBall.Turned.FireAll(ball.Id, wireOf(ball), chest, seconds)
end

-- `ball`'s monster is gone, or in a belly: another from where it is now, or down to the floor under where that one was.
local function turn(ball: TBall, now: number)
	local share = math.clamp((now - ball.LeftAt) / math.max(ball.LandsAt - ball.LeftAt, 0.01), 0, 1)
	local at = ball.From:Lerp(ball.To, share)
	local body = seek(at, ball.Brood.Hits)
	local chest = if body then chestOf(body) else nil
	local to = chest or floorAt(ball.To, Vector3.xAxis, 0)
	local hop = SlimeBallCore.HopSeconds(math.max(ball.Generation, 2), ((to - at) * FLAT).Magnitude, 0.5)
	local seconds = math.max(ball.LandsAt - now, Tune.TURN_LEAST, hop * 0.7)
	send(ball, if chest then body else nil, at, to, seconds)
	ServerNetworkSlimeBall.Turned.FireAll(ball.Id, wireOf(ball), to, seconds)
end

-- The living body `aim` is on, or nil.
local function aimedBody(aim: Vector3): Types.TBody?
	local field = Field.Get()
	local best, bestOff = nil, math.huge
	for _, body in field.Bodies(aim, Tune.SEEK, candidates) do
		local feet = feetOf(body)
		if not feet or not field.IsLiving(body) or Swallowed.Is(body) then continue end
		local shape = field.Shape(body)
		local off = ((feet - aim) * FLAT).Magnitude - (if shape then shape.z else HALF)
		local over = aim.Y - feet.Y
		if off > ON_BODY or over < -ON_BODY or over > (if shape then shape.y else HEIGHT) + ON_BODY then continue end
		if off < bestOff then
			best, bestOff = body, off
		end
	end
	return best
end

-- Where a throw leaves from: their hands, or the mouth of the Giant Slime they ride; and how many go at what size.
local function mouthOf(caster: Types.TCaster, aim: Vector3): (Vector3, number, number)
	local field = Field.Get()
	local root = caster.Root
	local empower = Empower.Of(caster.Player, field.Clock())
	local kinds = if empower then empower.Kinds else nil
	if not empower or not kinds or not kinds.SlimeBall then return root.Position, 1, 1 end
	local y = field.FloorY(root.Position.X, root.Position.Z, root.Position.Y) or root.Position.Y
	local up, ahead = GiantSlimeCore.Mouth(empower.Reach or 0)
	local across = (aim - root.Position) * FLAT
	local way = if across.Magnitude > 0.5 then across.Unit else root.CFrame.LookVector * FLAT
	return Vector3.new(root.Position.X, y + up, root.Position.Z) + way * ahead, Tune.PAIR, empower.Size
end

-- The first throw goes to the body aimed at, else the nearest the aim that is near enough to be meant, else the aim; a
-- giant's second to the best of the others there, or beside the first with nobody else.
function SlimeBall.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local field = Field.Get()
	local feet = caster.Root.Position
	local aim = AbilitiesCore.ClampAim(feet, aimPoint, ability.Range)
	local from, count, size = mouthOf(caster, aim)
	local brood: TBrood = { Hits = {}, ChainFrom = 0, Chained = 0, Chain = count * 2 ^ (SlimeBallCore.LAST - 1) }
	local side = UP:Cross((aim - feet) * FLAT)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	local first = aimedBody(aim)
	for index = 1, count do
		local body = if index == 1 then first else nil
		if not body then
			local nearest = seek(aim + UP, brood.Hits)
			local chest = if nearest then chestOf(nearest) else nil
			local reach = if index == 1 then ability.Radius * 2 * size else Tune.SEEK
			if chest and ((chest - aim) * FLAT).Magnitude <= reach then body = nearest end
		end
		-- Its twin has the only one there: beside it.
		if index == 1 then
			first = body
		elseif body == first then
			body = nil
		end
		local spot = if body then chestOf(body) else nil
		if not spot then
			local off = if count > 1 then side * (index * 2 - 3) * Tune.PAIR_APART else Vector3.zero
			local floor = field.Landing(vector.create(feet.X, feet.Y - 3, feet.Z), aim + off)
			spot = Vector3.new(floor.x, floor.y, floor.z)
			body = nil
		end

		local to = spot :: Vector3
		local ball = make(caster.Player, ability, 1, size, brood)
		-- One after the other, or two would be drawn as one.
		local seconds = SlimeBallCore.ThrowSeconds((to - from).Magnitude) + (index - 1) * 0.09
		send(ball, body, from, to, seconds)
		ServerNetworkSlimeBall.Thrown.FireAll(
			ball.Id,
			caster.InstanceId,
			wireOf(ball),
			to,
			seconds,
			ability.Radius * size,
			size
		)
	end
end

function SlimeBall.Step(now: number, _: number, _: number)
	local field = Field.Get()
	-- Gathered first: a landing adds its halves to the balls.
	table.clear(due)
	for _, ball in balls do
		due[#due + 1] = ball
	end
	for _, ball in due do
		if balls[ball.Id] ~= ball then continue end
		if ball.IsSitting then
			sit(ball, now)
		elseif now >= ball.LandsAt then
			land(ball)
		elseif ball.IsLost or (ball.Body and (not field.IsLiving(ball.Body) or Swallowed.Is(ball.Body))) then
			turn(ball, now)
		end
	end
end

-- Any of their balls is still about.
function SlimeBall.IsBusy(player: Player): boolean
	for _, ball in balls do
		if ball.Owner == player then return true end
	end

	return false
end

function SlimeBall.BodyRemoving(body: Types.TBody)
	taken[body] = nil
	-- Its id is used again: nothing here may go on naming it.
	for _, ball in balls do
		ball.Brood.Hits[body] = nil
		if ball.Body ~= body then continue end
		ball.Body = nil
		ball.IsLost = true
	end
end

function SlimeBall.Clear()
	table.clear(balls)
	table.clear(taken)
end

function SlimeBall.PlayerLeft(player: Player)
	for _, ball in balls do
		if ball.Owner == player then remove(ball) end
	end
end

return SlimeBall :: Types.TKind
