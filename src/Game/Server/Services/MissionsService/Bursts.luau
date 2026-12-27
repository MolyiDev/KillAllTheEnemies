-- A mission's burst taking the crowd (the kinds' leaf, Kinds/*): the bodies given to it die as its edge reaches where
-- they stand, the nearest first and a few a step, each killed whole, so it falls thrown by the burst instead of coming
-- apart where nobody can see it. While one rolls the boss waits (Hold): its kills fill his way, and his entrance would
-- stop the clock and hide the crowd half way through. Each kind owns its table of doomed bodies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemiesService = require(script.Parent.Parent.EnemiesService)
local RoundService = require(script.Parent.Parent.RoundService)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)

-- The most that die in one step, whatever has piled up behind a long frame: a kill is a body falling, its Gold, its
-- coins and its sound on every client. A crowd of 600 in one burst goes in about its own 3 s.
local MOST_A_STEP = 10
-- Whose hold on the boss it is (RoundService.HoldBossArrival).
local HOLD_KEY = "MissionBurst"

-- One burst: its middle, the game clock it went off at, its edge's speed (studs a second), and whose kills they are.
export type TBurst = { At: vector, Since: number, Speed: number, By: jecs.Entity<any>? }
export type TDoomed = { [jecs.Entity<any>]: TBurst }
type TDue = { Entity: jecs.Entity<any>, Burst: TBurst, Distance: number }

local Bursts = {}

local due: { TDue } = {}
local reusableBodies: { jecs.Entity<any> } = {}

local function isNearer(a: TDue, b: TDue): boolean
	return a.Distance < b.Distance
end

-- The boss kept waiting while a burst of `doomed` rolls and until `settlesAt`. Before the kills it is about, each step.
function Bursts.Hold(doomed: TDoomed, now: number, settlesAt: number)
	RoundService.HoldBossArrival(next(doomed) ~= nil or now < settlesAt, HOLD_KEY)
end

-- Its mission taken away: nobody waits for it.
function Bursts.LetGo()
	RoundService.HoldBossArrival(false, HOLD_KEY)
end

-- The bodies of `doomed` whose burst has reached them die.
function Bursts.Step(doomed: TDoomed, now: number)
	if next(doomed) == nil then return end
	table.clear(due)
	for entity, burst in doomed do
		local position = if EnemyWorld:contains(entity) then EnemyWorld:get(entity, Components.Position) else nil
		if not position then
			doomed[entity] = nil
			continue
		end
		local dx, dz = position.x - burst.At.x, position.z - burst.At.z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance > (now - burst.Since) * burst.Speed then continue end
		table.insert(due, { Entity = entity, Burst = burst, Distance = distance })
	end
	if #due > MOST_A_STEP then table.sort(due, isNearer) end

	-- One volley a burst: the first due names it, and whoever is another's waits for the next step.
	local first = due[1]
	if not first then return end
	local toughest = 1
	table.clear(reusableBodies)
	for _, one in due do
		if one.Burst ~= first.Burst then continue end
		if #reusableBodies >= MOST_A_STEP then break end
		table.insert(reusableBodies, one.Entity)
		toughest = math.max(toughest, EnemyWorld:get(one.Entity, Components.MaxHealth) or 1)
	end
	-- Off the list first: a kill tells its listeners, who read it.
	for _, entity in reusableBodies do
		doomed[entity] = nil
	end
	local by = first.Burst.By
	if by and not World:contains(by) then by = nil end
	-- Whole (under EnemiesService.OVERKILL_DAMAGE_RATIO): thrown, not blown apart.
	EnemiesService.KillMultiple(by, reusableBodies, toughest)
	table.clear(reusableBodies)
	table.clear(due)
end

return Bursts
