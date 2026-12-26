-- What a mission's thing digs up round itself (Kinds/Crystals, Drill and Bravo): the wave's own monsters, tougher by
-- what it says, on open floor at its own level. They pay nothing (Tags.Cursed), so nobody farms them. A leaf: each kind
-- decides when and how many, and keeps the ones it has standing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemiesService = require(script.Parent.Parent.EnemiesService)
local NavService = require(script.Parent.Parent.NavService)
local RoundService = require(script.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TData = require(ReplicatedStorage.Types.TData)

local ALL_ENEMIES = DataCore.Enemies.All
-- Floors drawn for each one, and how far over or under the thing's own one may be.
local TRIES = 8
local STEP = 3

-- How far off the thing they come up, in studs, and this many times the wave's health and damage.
export type TSpec = {
	Least: number,
	Most: number,
	Health: number,
	Damage: number,
}

local Raises = {}

local random = Random.new()
local reusablePool: { TData.TEnemy } = {}

-- A floor round `at` to raise one on. nil when none is found.
local function pickFloor(at: vector, spec: TSpec): vector?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	for _ = 1, TRIES do
		local angle = random:NextNumber(0, 2 * math.pi)
		local radius = random:NextNumber(spec.Least, spec.Most)
		local x, z = at.x + math.cos(angle) * radius, at.z + math.sin(angle) * radius
		local node = ArenaCore.NodeAt(nav, x, at.y + STEP, z, 0)
		-- Walled: an event's body, or the upgrade pod's dome.
		if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then continue end
		local y = ArenaCore.NodeHeight(nav, node)
		if math.abs(y - at.y) <= STEP then return vector.create(x, y, z) end
	end

	return nil
end

-- Raises up to `wanted` round `at`, while there is room, added to `brood` (its kind takes each off as it goes). Returns
-- where they came up.
function Raises.Round(at: vector, wanted: number, spec: TSpec, brood: { [jecs.Entity<any>]: boolean }): { vector }
	local spots: { vector } = {}
	if wanted <= 0 then return spots end

	local round = math.max(RoundService.Round, 1)
	local weight = RoundCore.GetPool(round, RoundService.MapName, ALL_ENEMIES, reusablePool)
	local healthScale, damageScale, speedScale = RoundCore.GetScales(round)
	RoundService.MakeRoom(wanted)
	for _ = 1, wanted do
		if not EnemiesService.HasRoom() then break end
		local enemyData = EnemiesService.Room(RoundCore.Draw(reusablePool, weight, random:NextNumber()), reusablePool)
		local floor = pickFloor(at, spec)
		if not enemyData or not floor then continue end
		local _, entity =
			EnemiesService.Spawn(enemyData.Id, floor, healthScale * spec.Health, damageScale * spec.Damage, speedScale)
		if not entity then break end
		EnemyWorld:add(entity, Tags.Cursed)
		brood[entity] = true
		table.insert(spots, floor)
	end

	return spots
end

return Raises
