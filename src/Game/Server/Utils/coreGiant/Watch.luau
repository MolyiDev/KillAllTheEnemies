-- Whom a giant fights: where each standing player is and will be, how long it is since a blow of his landed where they stood, and
-- since one was laid at them. The rule that picks his moves weighs those waits (pick.py, FIGHT.md "Whom he strikes, and with what").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local Types = require(script.Parent.Types)

local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()

local Watch = {}

local Tune = table.freeze({
	-- Where they were is kept this often, this many times (2 s).
	EVERY = 0.1,
	KEPT = 20,
	-- Whoever has turned back twice in this long goes to and fro: they are taken to be in the middle of where they have been.
	FRO_SECONDS = 4,
	-- Slower than this (studs a second) they turn back from nothing.
	FRO_SPEED = 4,
	-- One new to him is as if a blow had just landed, or up to this long before.
	NEW_WAIT = 3,
	-- A run is read no further ahead than this.
	READ_MOST = 2.5,
	-- A floor this far over or under his hands' height is not one his blows are on.
	LEVEL = 6,
	-- Whoever keeps dry off the platforms is owed one as if they had waited this much longer (Pick's DUE and more).
	OUT = 30,
})

export type TWatched = Types.TWatched

function Watch.New(): Types.TWatch
	return { By = {}, List = {}, KeptAt = 0 }
end

-- Every standing player read again: `list` is in no order that matters, and holds nobody who fell or left.
function Watch.Step(watch: Types.TWatch, tools: Types.TTools, now: number)
	local list = watch.List
	table.clear(list)
	local isKeeping = now - watch.KeptAt >= Tune.EVERY
	if isKeeping then watch.KeptAt = now end
	for entity, rootPart, humanoid, id in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local watched = watch.By[entity]
		if not watched then
			local at = now - math.random() * Tune.NEW_WAIT
			watched = {
				Entity = entity,
				Id = id,
				Feet = feet,
				High = feet.y,
				LandedAt = at,
				LaidAt = at,
				Been = {},
				Way = vector.zero,
				Turned = {},
				SeenAt = now,
			}
			watch.By[entity] = watched
		end
		watched.SeenAt = now
		watched.High = feet.y
		watched.Feet = vector.create(feet.x, tools.FloorAt(feet.x, feet.z, feet.y), feet.z)
		table.insert(list, watched)
		if not isKeeping then continue end

		local been = watched.Been
		local last = been[#been]
		table.insert(been, watched.Feet)
		if #been > Tune.KEPT then table.remove(been, 1) end
		if not last then continue end
		local step = (watched.Feet - last) * vector.create(1, 0, 1)
		if vector.magnitude(step) < Tune.FRO_SPEED * Tune.EVERY then continue end
		if vector.dot(step, watched.Way) < 0 then
			table.insert(watched.Turned, now)
			if #watched.Turned > 2 then table.remove(watched.Turned, 1) end
		end
		watched.Way = vector.normalize(step)
	end

	for entity, watched in watch.By do
		if watched.SeenAt ~= now then watch.By[entity] = nil end
	end
end

local function goesToAndFro(watched: TWatched, now: number): boolean
	local turned = watched.Turned
	return #turned > 1 and now - turned[1] < Tune.FRO_SECONDS
end

-- Who has kept dry off the platforms for `seconds`, by `outFor`, on a floor his blows reach.
function Watch.Outs(watch: Types.TWatch, root: vector, outFor: (characterEntity: any) -> number, seconds: number)
	for _, watched in watch.List do
		watched.IsOut = outFor(watched.Entity) >= seconds and Watch.IsLevel(root, watched.Feet)
	end
end

-- Where `watched` will be in `seconds`, on as far as their floor goes. `isBack`: if they turn back now.
function Watch.Ahead(tools: Types.TTools, watched: TWatched, now: number, seconds: number, isBack: boolean?): vector
	local feet = watched.Feet
	local offset: vector
	if goesToAndFro(watched, now) then
		local low, high = feet, feet
		for _, at in watched.Been do
			low, high = vector.min(low, at), vector.max(high, at)
		end
		offset = (low + high) / 2 - feet
	else
		offset = tools.AheadOf(watched.Id, vector.zero, math.min(seconds, Tune.READ_MOST))
	end
	offset *= vector.create(1, 0, 1)
	if isBack then offset = -offset end
	local distance = vector.magnitude(offset)
	if distance < 1 then return feet end
	local length, y = tools.TraceLine(feet, offset / distance, distance)
	local flat = feet + offset * (length / distance)
	return vector.create(flat.x, y, flat.z)
end

-- `point` round `root`: degrees on the map (0 = +Z, 90 = +X) and studs out.
function Watch.Round(root: vector, point: vector): (number, number)
	local dx, dz = point.x - root.x, point.z - root.z
	return math.deg(math.atan2(dx, dz)), math.sqrt(dx * dx + dz * dz)
end

-- `from` to `to` in degrees the short way, + to the left.
function Watch.Off(to: number, from: number): number
	return (to - from + 180) % 360 - 180
end

-- Whether `feet` stand on a floor his blows are on.
function Watch.IsLevel(root: vector, feet: vector): boolean
	return math.abs(feet.y - root.y) <= Tune.LEVEL
end

-- How long it is since a blow landed where `watched` stood.
function Watch.Wait(watched: TWatched, now: number): number
	return now - watched.LandedAt
end

-- How long it is since one was laid at them or landed where they stood, got out of or not: what he picks his moves by. By the
-- blows that landed alone, whoever gets out of every one would be owed without end, and he would do one move over and over.
function Watch.Owed(watched: TWatched, now: number): number
	return now - math.max(watched.LandedAt, watched.LaidAt) + if watched.IsOut then Tune.OUT else 0
end

-- A blow lands: `isHit` answers whom it finds there, `laidAt` whom it was laid at (whether or not they got out).
function Watch.Lands(watch: Types.TWatch, now: number, isHit: (TWatched) -> boolean, laidAt: { [any]: boolean })
	for _, watched in watch.List do
		local hit = isHit(watched)
		if hit then watched.LandedAt = now end
		if hit or laidAt[watched.Entity] then watched.LaidAt = now end
	end
end

-- The pool's edge, out along `degrees` from `root`.
function Watch.Edge(root: vector, degrees: number): vector
	local yaw = math.rad(degrees)
	return root + vector.create(math.sin(yaw), 0, math.cos(yaw)) * GiantCore.POOL_RADIUS
end

return Watch
