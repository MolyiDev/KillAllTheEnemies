-- What stands in a scene camera's way (a boss's intro, an execution), taken out of this client's view and nobody
-- else's: enemies, other players' avatars, the arena's smaller pieces, the floor a blow broke up and what stands
-- outside the arena (Utils/sceneProps: a chest and its stream of light) are faded out of the shot, and the eye is
-- brought in front of what cannot be faded (a wall, BossesCore.IsViewWall, and the floor the scene is played on).
--
-- Only LocalTransparencyModifier is written: it never replicates, and whoever owns a piece's Transparency (an
-- arrival's fade, a scene's own hiding) is untouched. The player's own body is left alone: the PlayerModule writes
-- its modifier for first person.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.Controllers.EnemiesController)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local wornLooks = require(script.Parent.Parent.Parent.GlobalClient.Utils.wornLooks)
local sceneProps = require(script.Parent.sceneProps)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)

local LocalPlayer = Players.LocalPlayer
-- Bodies with a rig; a parked one sits far away (past PARKED_X) and is in nobody's way.
local BodiesQuery =
	EnemyWorld:query(Components.CFrame, Components.AimShape, Components.InstanceId, Components.Data, Components.Model)
		:with(Tags.Enemy)
		:cached()
local AvatarsQuery = World:query(Components.Model, Components.HumanoidRootPart):with(Tags.Character):cached()
local PARKED_X = 1e6

local clearView = {}

local Tune = table.freeze({
	-- A piece goes out of a shot, and comes back, over this long; at once across a cut.
	FADE = 0.2,
	-- An enemy fades in this many steps: every write of a skinned mesh's LocalTransparencyModifier rebuilds its
	-- cluster, as Transparency's does (measured 2026-12-17, performance/17).
	ENEMY_FADE_STEPS = 4,
	-- A body is in a sight line's way within this of it, past its own size. An avatar is a ball this big round its
	-- root.
	BODY_GAP = 1,
	AVATAR_RADIUS = 2.5,
	-- A slab of broken floor is in a sight line's way up to this short of what the line looks at: one standing beside
	-- the subject is the scene's, not something between it and the eye. One within RUBBLE_NEAR of the eye fills the
	-- frame from wherever it stands.
	RUBBLE_SHORT = 3,
	RUBBLE_NEAR = 4,
	-- A body this far above or below a subject is on another floor, out of its reach.
	REACH_LEVEL = 16,
	-- A sight line through the arena: this wide and this high each way, stopping this short of what it looks at,
	-- which may stand against something. Thin, so what the line passes over or under stays.
	LINE_HALF_WIDTH = 1.5,
	LINE_HALF_HEIGHT = 0.75,
	LINE_SHORT = 2,
	-- A subject further than this is no subject yet: a body still parked (PARKED_X), whose line would ask the engine for half the
	-- world every frame and fade whatever stands that way.
	FAR = 3000,
	-- A piece whose top is no higher than this over the scene's floor is ground: never faded, or a low shot along the
	-- floor would open holes in it.
	GROUND = 0.6,
	-- The eye stays this far before what it cannot see through, and at least EYE_MIN from what it looks at. Its ray
	-- goes on through up to PEELS faded pieces, restarted PEEL_STEP inside each.
	WALL_GAP = 1,
	EYE_MIN = 1,
	PEELS = 6,
	PEEL_STEP = 0.05,
})

-- A frame of a scene's camera.
export type TShot = {
	Eye: Vector3,
	-- What the shot is of: each is kept in sight from the eye, and a body or avatar within its Reach of it (flat) is
	-- in its way too (standing in a boss's legs, on the body it is finishing). Reach 0: the line only.
	Subjects: { Vector3 },
	Reaches: { number },
	-- The floor the scene is played on.
	FloorY: number,
	-- The map itself stays whole: a shot made on this very spot, with the map in it.
	KeepsArena: boolean?,
	-- Everybody is out of the picture already (EnemiesController.HideCrowd, hiddenBodies): nobody is looked for.
	HasNobody: boolean?,
}

-- Something faded: an enemy's rig, an avatar, an arena part, a slab of broken floor, a scene prop.
type TFaded = {
	-- Its parts and their decals (a prop's beams and emitters too).
	Pieces: { Instance },
	Amount: number,
	-- What its pieces were last written (an enemy's in steps of the fade), nil before the first write.
	Drawn: number?,
	IsWanted: boolean,
	-- An enemy's instance id (its Highlight goes out with it), else 0.
	EnemyId: number,
}

export type TView = {
	Faded: { [Instance]: TFaded },
	-- The enemy the scene is about: never faded.
	KeepId: number,
	-- Nothing comes back until Release: for a scene played while the match is held, where what was in the way still
	-- is.
	IsHeld: boolean,
	-- The floor a blow broke up (GlobalClient/Utils/brokenFloor) is in its way too: the crater a body was killed in.
	-- Not for a scene whose own steps break the floor, where the slabs are the show.
	ShouldClearRubble: boolean,
}

-- The arena, the ray and the box that find its pieces: set when the arena is first seen.
local arena: Instance? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local boxParams = OverlapParams.new()
boxParams.FilterType = Enum.RaycastFilterType.Include
-- The shot being stepped, laid out once a frame for the tests below: its eye, its subjects and their reaches, and
-- each subject's sight line (the way to it from the eye, how long that is, 1 over its length squared). Nothing
-- farther from the eye than `farthest` is in its way: the longest line plus its subject's reach.
local shotEye = Vector3.zero
local subjects: { Vector3 } = {}
local reaches: { number } = {}
local ways: { Vector3 } = {}
local lengths: { number } = {}
local inverses: { number } = {}
local farthest = 0
-- This frame's slabs of broken floor (brokenFloor.Standing).
local slabParts: { BasePart } = {}
local slabSpots: { Vector3 } = {}
local slabReaches: { number } = {}

function clearView.new(keepId: number, isHeld: boolean, shouldClearRubble: boolean): TView
	return { Faded = {}, KeepId = keepId, IsHeld = isHeld, ShouldClearRubble = shouldClearRubble }
end

local function findArena(): boolean
	local found = arena
	if found and found.Parent then return true end
	found = Workspace:FindFirstChild("Arena")
	if not found then return false end
	arena = found
	rayParams.FilterDescendantsInstances = { found }
	boxParams.FilterDescendantsInstances = { found }
	return true
end

-- A visible arena part a shot can do without: not a wall, and standing higher than the ground of a scene on `floorY`.
local function canFade(part: BasePart, floorY: number): boolean
	if part.Transparency >= 1 or BossesCore.IsViewWall(part) then return false end
	local cframe, size = part.CFrame, part.Size
	local halfHeight = (
		math.abs(cframe.XVector.Y) * size.X
		+ math.abs(cframe.YVector.Y) * size.Y
		+ math.abs(cframe.ZVector.Y) * size.Z
	) / 2
	return cframe.Position.Y + halfHeight > floorY + Tune.GROUND
end

-- `eye` brought in toward `look` to stand before the first thing between them that Step cannot fade, for a scene
-- played on `floorY`.
function clearView.Eye(look: Vector3, eye: Vector3, floorY: number): Vector3
	local way = eye - look
	local length = way.Magnitude
	if length < 1e-3 or not findArena() then return eye end

	local direction = way / length
	local from, left = look, length
	for _ = 1, Tune.PEELS do
		local hit = Workspace:Raycast(from, direction * left, rayParams)
		if not hit then return eye end
		local part = hit.Instance
		local gone = (hit.Position - look).Magnitude
		-- Unseen (a blocker, a cap) or faded out of the shot: on through it.
		if part.Transparency < 1 and not canFade(part, floorY) then
			return look + direction * math.max(gone - Tune.WALL_GAP, Tune.EYE_MIN)
		end
		from = hit.Position + direction * Tune.PEEL_STEP
		left = length - gone - Tune.PEEL_STEP
		if left <= 0 then return eye end
	end

	return eye
end

-- `holder`'s parts and their decals: all of a model's (with an avatar's pieces drawn outside it, wornLooks), or a
-- part's own.
local function piecesOf(holder: Instance): { Instance }
	local pieces: { Instance } = {}
	if not holder:IsA("Model") then
		pieces[1] = holder
		for _, child in holder:GetChildren() do
			if child:IsA("Decal") then table.insert(pieces, child) end
		end
		return pieces
	end

	for _, piece in holder:GetDescendants() do
		if piece:IsA("BasePart") or piece:IsA("Decal") then table.insert(pieces, piece) end
	end
	wornLooks.Parts(holder :: Model, pieces)

	return pieces
end

-- A scene prop's pieces: its holder's and every one under it, its light's beams and emitters included (each has a
-- LocalTransparencyModifier of its own).
local function propPiecesOf(holder: Instance): { Instance }
	local pieces: { Instance } = {}
	if holder:IsA("BasePart") then pieces[1] = holder end
	for _, piece in holder:GetDescendants() do
		if piece:IsA("BasePart") or piece:IsA("Decal") or piece:IsA("Beam") or piece:IsA("ParticleEmitter") then
			table.insert(pieces, piece)
		end
	end

	return pieces
end

local function want(view: TView, holder: Instance, enemyId: number, isProp: boolean?)
	local entry = view.Faded[holder]
	if entry then
		entry.IsWanted = true
		return
	end
	local pieces = if isProp then propPiecesOf(holder) else piecesOf(holder)
	view.Faded[holder] = { Pieces = pieces, Amount = 0, IsWanted = true, EnemyId = enemyId }
end

-- A ball at `centre` stands on one of the shot's sight lines, no nearer what the line looks at than `short`.
local function isOnLine(centre: Vector3, radius: number, short: number): boolean
	local fromEye = centre - shotEye
	for i in subjects do
		local most = 1 - short / lengths[i]
		if most <= 0 then continue end
		local way = ways[i]
		local off = fromEye - way * math.clamp(fromEye:Dot(way) * inverses[i], 0, most)
		if off:Dot(off) <= radius * radius then return true end
	end

	return false
end

-- A body's ball at `centre` is in the shot's way: within a subject's reach (flat, on its floor) or on a sight line.
local function isInWay(centre: Vector3, radius: number): boolean
	local fromEye = centre - shotEye
	local far = farthest + radius
	if fromEye:Dot(fromEye) > far * far then return false end

	for i, subject in subjects do
		local reach = reaches[i]
		if reach <= 0 or math.abs(centre.Y - subject.Y) > Tune.REACH_LEVEL then continue end
		local dx, dz = centre.X - subject.X, centre.Z - subject.Z
		if dx * dx + dz * dz <= reach * reach then return true end
	end

	return isOnLine(centre, radius, 0)
end

-- An upright column standing on `feet`, `radius` round and `tall` high, is in the shot's way: within a subject's
-- reach (flat, its height near the subject's) or crossed by a sight line on the way to what the line looks at.
local function isColumnInWay(feet: Vector3, radius: number, tall: number): boolean
	local bottom, top = feet.Y, feet.Y + tall
	for i, subject in subjects do
		if reaches[i] <= 0 then continue end
		local reach = reaches[i] + radius
		if bottom > subject.Y + Tune.REACH_LEVEL or top < subject.Y - Tune.REACH_LEVEL then continue end
		local dx, dz = feet.X - subject.X, feet.Z - subject.Z
		if dx * dx + dz * dz <= reach * reach then return true end
	end

	-- Along a line eye + way * t (t from 0 to 1, the subject), the flat distance to the column's axis squared is
	-- a t^2 + 2 b t + c: the stretch of t inside its radius, then whether the line's height there meets the column's.
	local hx, hz = shotEye.X - feet.X, shotEye.Z - feet.Z
	local radiusSquared = radius * radius
	-- `ways` keeps a longer shot's lines past this one's subjects: read it by theirs.
	for i in subjects do
		local way = ways[i]
		local a = way.X * way.X + way.Z * way.Z
		local b = hx * way.X + hz * way.Z
		local c = hx * hx + hz * hz - radiusSquared
		local from, to = 0, 1
		if a < 1e-6 then
			if c > 0 then continue end
		else
			local disc = b * b - a * c
			if disc < 0 then continue end
			local root = math.sqrt(disc)
			from, to = math.max((-b - root) / a, 0), math.min((-b + root) / a, 1)
			if from > to then continue end
		end
		local y0, y1 = shotEye.Y + way.Y * from, shotEye.Y + way.Y * to
		if math.max(y0, y1) >= bottom and math.min(y0, y1) <= top then return true end
	end

	return false
end

-- Every faded piece a step toward where it is wanted (`isAtOnce`: all the way), and forgotten once it is back.
local function settle(view: TView, dt: number, isAtOnce: boolean)
	local step = if isAtOnce then 1 else dt / Tune.FADE
	local faded = view.Faded
	for holder, entry in faded do
		local amount = entry.Amount
		local goal = if entry.IsWanted then 1 else 0
		if not holder.Parent then
			faded[holder] = nil
			continue
		end
		if amount == goal then continue end

		local now = if goal > amount then math.min(amount + step, 1) else math.max(amount - step, 0)
		entry.Amount = now
		local drawn = if entry.EnemyId ~= 0 then math.ceil(now * Tune.ENEMY_FADE_STEPS) / Tune.ENEMY_FADE_STEPS else now
		if drawn ~= entry.Drawn then
			entry.Drawn = drawn
			for _, piece in entry.Pieces do
				(piece :: any).LocalTransparencyModifier = drawn
			end
		end
		-- Its Highlight is drawn over everything, a mesh that is not there included.
		if entry.EnemyId ~= 0 and (now == 1 or amount == 1) then
			EnemiesController.SetBuried(entry.EnemyId, now == 1)
		end
		if now == 0 then faded[holder] = nil end
	end
end

-- The bodies and avatars in the way of the shot being stepped.
local function wantBodies(view: TView)
	local keepId = view.KeepId
	local bodyGap = Tune.BODY_GAP
	for _, cframe, shape, instanceId, enemyData, model in BodiesQuery do
		local feet = cframe.Position
		if feet.X > PARKED_X or instanceId == keepId or enemyData.Boss or enemyData.IsBoss then continue end
		-- Its aim shape is (chest, height, radius): a ball round its middle holds it.
		local half = shape.y * 0.5
		if isInWay(feet + Vector3.new(0, half, 0), math.max(half, shape.z) + bodyGap) then
			want(view, model, instanceId)
		end
	end

	local own = LocalPlayer.Character
	local avatarRadius = Tune.AVATAR_RADIUS + bodyGap
	for _, character, root in AvatarsQuery do
		if character ~= own and isInWay(root.Position, avatarRadius) then want(view, character, 0) end
	end
end

-- A frame of `view` on `shot`: what is in its way goes out and what no longer is comes back, over the fade, or at
-- once with `isCut` (the shot is a new one: nothing is seen changing).
function clearView.Step(view: TView, shot: TShot, dt: number, isCut: boolean)
	local faded = view.Faded
	if not view.IsHeld then
		for _, entry in faded do
			entry.IsWanted = false
		end
	end

	shotEye, subjects, reaches = shot.Eye, shot.Subjects, shot.Reaches
	farthest = 0
	for i, subject in subjects do
		local way = subject - shotEye
		-- `not <`: a place that is no number is as far.
		if not (way.Magnitude < Tune.FAR) then way = Vector3.zero end
		local length = math.max(way.Magnitude, 1e-3)
		ways[i] = way
		lengths[i] = length
		inverses[i] = 1 / (length * length)
		farthest = math.max(farthest, length + reaches[i])
	end

	if not shot.HasNobody then wantBodies(view) end

	if view.ShouldClearRubble then
		for i = 1, brokenFloor.Standing(slabParts, slabSpots, slabReaches) do
			local spot, reach = slabSpots[i], slabReaches[i]
			local near = reach + Tune.RUBBLE_NEAR
			local toEye = spot - shotEye
			if toEye:Dot(toEye) <= near * near or isOnLine(spot, reach + Tune.BODY_GAP, Tune.RUBBLE_SHORT) then
				want(view, slabParts[i], 0)
			end
		end
	end

	for holder, prop in sceneProps.All() do
		if isColumnInWay(prop.Feet, prop.Radius, prop.Tall) then want(view, holder, 0, true) end
	end

	if not shot.KeepsArena and findArena() then
		local floorY = shot.FloorY
		for i, subject in subjects do
			local length = lengths[i]
			local seen = length - Tune.LINE_SHORT
			if seen <= 0 then continue end
			local box = CFrame.lookAt(shotEye + ways[i] * (seen * 0.5 / length), subject)
			local size = Vector3.new(Tune.LINE_HALF_WIDTH * 2, Tune.LINE_HALF_HEIGHT * 2, seen)
			for _, part in Workspace:GetPartBoundsInBox(box, size, boxParams) do
				-- One already out was judged when it went: its four property reads are not paid again.
				local entry = faded[part]
				if entry then
					entry.IsWanted = true
				elseif canFade(part, floorY) then
					want(view, part, 0)
				end
			end
		end
	end

	-- A body killed while it was out of the shot is a corpse in the same place: it stays out until it is gone.
	for holder, entry in faded do
		if entry.IsWanted or entry.EnemyId == 0 then continue end
		if EnemiesController.GetModel(entry.EnemyId) ~= holder then entry.IsWanted = true end
	end

	settle(view, dt, isCut)
end

-- Lets everything back: at once (behind a cut or a black), or over the fade as Settle is stepped.
function clearView.Release(view: TView, isAtOnce: boolean)
	view.IsHeld = false
	for _, entry in view.Faded do
		entry.IsWanted = false
	end
	if isAtOnce then settle(view, 0, true) end
end

-- A frame of a released view's pieces coming back.
function clearView.Settle(view: TView, dt: number)
	settle(view, dt, false)
end

return clearView
