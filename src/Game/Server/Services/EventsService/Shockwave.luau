-- An event's shockwave (the kinds' leaf, Kinds/*): the monsters round a point thrown out past a ring, carried there
-- over a moment (a push is spent on the crowd and walls long before it crosses so far) and tossed up, then let go
-- dazed, so whatever just came out of the ground stands clear for a while (the user, 2026-12-12: "so the player has
-- some time to appreciate their rewards"). A boss stands its ground; the unstoppable and a body winding up are thrown
-- (EnemyMovementService.Throw). The kind that throws owns the list it fills and steps it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Shockwave = {}

-- A body on its way out: where it was and where it lands.
export type TFlung = { Entity: jecs.Entity<any>, From: vector, To: vector }

-- How a shockwave throws: every body within Reach (flat) of its middle out to Past beyond Reach, on floor within Step
-- of the middle's height (Tries farther out, Step apart, where there is none), tossed up at Up; carried over Seconds and
-- let go walking at Daze of its speed for DazeSeconds.
export type TThrow = {
	Reach: number,
	Past: number,
	Step: number,
	Tries: number,
	Up: number,
	Seconds: number,
	Daze: number,
	DazeSeconds: number,
}

local reusableBodies: { jecs.Entity<any> } = {}

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- The bodies of `flung` let go where they are (dazed as `throw` says, when given) and the list emptied.
local function letGo(flung: { TFlung }, throw: TThrow?)
	table.clear(reusableBodies)
	for _, body in flung do
		EnemyMovementService.Carry(body.Entity, nil)
		if EnemyWorld:contains(body.Entity) then reusableBodies[#reusableBodies + 1] = body.Entity end
	end
	if throw and throw.DazeSeconds > 0 and #reusableBodies > 0 then
		EnemyMovementService.Slow(reusableBodies, throw.Daze, throw.DazeSeconds)
	end
	table.clear(reusableBodies)
	table.clear(flung)
end

-- The monsters within `throw.Reach` of `at` thrown: tossed up now, and each with floor past the ring added to `flung`
-- to be carried out by Step (any still on their way from the last throw let go first).
function Shockwave.Throw(at: vector, throw: TThrow, flung: { TFlung })
	letGo(flung, nil)
	local nav = ArenaCore.Nav
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(at.x, at.z, throw.Reach, collectBody)
	if #reusableBodies == 0 then return end
	EnemyMovementService.Throw(reusableBodies, throw.Up)
	if not nav then
		table.clear(reusableBodies)
		return
	end

	for _, enemyEntity in reusableBodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or EnemyWorld:has(enemyEntity, Tags.Boss) then continue end
		local offset = vector.create(position.x - at.x, 0, position.z - at.z)
		local distance = vector.magnitude(offset)
		local way = if distance > 1e-3 then offset / distance else vector.create(1, 0, 0)
		for extra = 0, throw.Tries - 1 do
			local out = at + way * (throw.Reach + throw.Past + extra * throw.Step)
			local node = ArenaCore.NodeAt(nav, out.x, at.y + throw.Step, out.z, 0)
			if node == ArenaCore.NO_NODE then continue end
			local height = ArenaCore.NodeHeight(nav, node)
			if math.abs(height - at.y) > throw.Step then continue end
			table.insert(flung, { Entity = enemyEntity, From = position, To = vector.create(out.x, height, out.z) })
			break
		end
	end
	table.clear(reusableBodies)
end

-- The bodies of `flung` carried `since` seconds into `throw` (eased out); at its end (or at once with `isDone`) let go
-- dazed and the list emptied.
function Shockwave.Step(flung: { TFlung }, throw: TThrow, since: number, isDone: boolean)
	if #flung == 0 then return end
	local t = if isDone then 1 else math.clamp(since / throw.Seconds, 0, 1)
	if t >= 1 then
		letGo(flung, throw)
		return
	end

	local eased = 1 - (1 - t) ^ 3
	for _, body in flung do
		if not EnemyWorld:contains(body.Entity) then continue end
		EnemyMovementService.Carry(body.Entity, body.From + (body.To - body.From) * eased, true)
	end
end

return Shockwave
