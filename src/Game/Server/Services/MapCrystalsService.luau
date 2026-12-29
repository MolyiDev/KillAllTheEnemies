-- The crystals a map is built with (its Crystals folder: MapCrystalsCore), each a body with no rig every gun, blast and
-- ability hits (TEnemy.IsProp), in no count of the monsters and picked by nothing that picks for itself
-- (TEnemy.IsScenery). One on the floor bursts where it stands, on the monsters round it; one hung from the rock comes
-- loose and falls, and bursts where it lands. A burst breaks the crystals it reaches, so they go one after another.
-- Nothing of it hurts a player. Its kill pays nothing (Tags.Cursed); what its burst kills is its breaker's.
-- Broken, it is gone until the next rest (or a new run), when all of them grow back: until then a floor one's floor is
-- open to walk, for the players and the crowd.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local NavService = require(script.Parent.NavService)
local RoundService = require(script.Parent.RoundService)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local MapCrystalsCore = require(ReplicatedStorage.Shared.Core.MapCrystalsCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local Foot = require(script.Parent.Parent.Utils.navFoot)
local mapRoom = require(script.Parent.Parent.Utils.mapRoom)

local ServerNetworkMapCrystals = NetworkMeta.Server.MapCrystals

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()
local CoreTune = MapCrystalsCore.Tune

local Tune = table.freeze({
	-- A burst's damage, times the wave's health scale: a Basic's whole health and more by one shot down onto it, most of
	-- it by one on the floor. It reaches HEIGHT studs over and under its floor, and throws what is left out and up.
	FLOOR_DAMAGE = 60,
	HUNG_DAMAGE = 120,
	HEIGHT = 8,
	THROW_PUSH = 9,
	THROW_UP = 24,
	HUNG_PUSH = 14,
	HUNG_UP = 34,
	-- A crystal a burst reaches goes this long after it.
	CHAIN_SECONDS = 0.14,
	-- What one on the floor takes of it, for each time its own size it is drawn: the nav grid's walls round its foot, the
	-- floor it holds off whatever else lands, and its body players walk round.
	FOOT_RADIUS = 2.6,
	HOLD_STUDS = 7,
	BODY = Vector3.new(4, 9, 4),
	-- Growing back: the first this long after the rest opens, the rest of them out from the squad at WAVE_SPEED studs a
	-- second. One whose floor somebody stands on (within CLEAR_STUDS) waits for them, asked again every RETRY_SECONDS.
	GROW_AFTER = 1.2,
	WAVE_SPEED = 55,
	CLEAR_STUDS = 5,
	RETRY_SECONDS = 0.5,
	-- Where a hung one lands: the nearest floor the crowd walks to, looked for this far round under it.
	LAND_SEARCH = 40,
	LAND_STEP = 2,
})

type TCrystal = {
	Spot: MapCrystalsCore.TSpot,
	-- Where its burst is: its own floor, or the floor under it.
	Landing: Vector3,
	-- Its body, nil while it is broken, its health's top, and its stages gone.
	Entity: jecs.Entity<any>?,
	InstanceId: number,
	MaxHealth: number,
	Stage: number,
	-- What it walls while it stands (one on the floor alone).
	Nodes: { number },
	Body: Part?,
	-- The game clock it stands again at (nil: not before the next rest), and whether it is seen to grow.
	DueAt: number?,
	IsGrowing: boolean,
}

-- A burst still to come: where, how, when, and whose it is.
type TBurst = {
	At: Vector3,
	IsHung: boolean,
	LandsAt: number,
	By: jecs.Entity<any>?,
}

local MapCrystalsService = {}

local crystals: { [number]: TCrystal } = {}
local slotByEntity: { [jecs.Entity<any>]: number } = {}
local bursts: { TBurst } = {}
-- Who dealt the last blow each crystal took, for what its burst kills.
local lastHitter: { [number]: jecs.Entity<any>? } = {}
-- Crystals a burst reached, each let go at its own game clock.
local chained: { [number]: { At: number, By: jecs.Entity<any>? } } = {}
-- The slots that never grow back this run: the living crystal has drunk them (Drain).
local drained: { [number]: true } = {}
local reusableBodies: { jecs.Entity<any> } = {}
local reusableOne: { jecs.Entity<any> } = table.create(1)

local function holdKey(slot: number): string
	return `MapCrystal{slot}`
end

-- The nearest floor to `middle`, under it, that the crowd walks to (`walk`: NavService.DistTo), or straight down.
local function landingUnder(nav: ArenaCore.TNavGrid, walk: buffer, middle: Vector3): Vector3
	for reach = 0, Tune.LAND_SEARCH, Tune.LAND_STEP do
		local samples = math.max(math.ceil(2 * math.pi * reach / Tune.LAND_STEP), 1)
		for sample = 1, samples do
			local angle = sample * 2 * math.pi / samples
			local x, z = middle.X + math.cos(angle) * reach, middle.Z + math.sin(angle) * reach
			local node = ArenaCore.NodeAt(nav, x, middle.Y, z, 0)
			if node == ArenaCore.NO_NODE or buffer.readu32(walk, node * 4) == NavService.INF then continue end
			return Vector3.new(x, ArenaCore.NodeHeight(nav, node), z)
		end
	end
	return Vector3.new(middle.X, ArenaCore.GetFloorY(middle.X, middle.Z, middle.Y) or middle.Y, middle.Z)
end

-- What stops a player at one on the floor: its drawing is the clients'.
local function newBody(spot: MapCrystalsCore.TSpot, arena: Instance): Part
	local size = Tune.BODY * spot.Scale
	local body = Instance.new("Part")
	body.Name = `{spot.Slot}`
	body.Size = size
	body.CFrame = spot.Anchor * CFrame.new(0, size.Y / 2, 0)
	body.Anchored = true
	body.Transparency = 1
	body.CanCollide = false
	body.CanTouch = false
	body.CastShadow = false
	local folder = arena:FindFirstChild("CrystalBodies")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CrystalBodies"
		folder.Parent = arena
	end
	body.Parent = folder
	return body
end

-- Whether somebody stands where one on the floor would come up.
local function isStoodOn(crystal: TCrystal): boolean
	if crystal.Spot.IsHung then return false end
	local at = crystal.Landing
	for _, root in CharactersQuery do
		local offset = root.Position - at
		if math.abs(offset.Y) > Tune.HEIGHT then continue end
		if offset.X * offset.X + offset.Z * offset.Z < Tune.CLEAR_STUDS * Tune.CLEAR_STUDS then return true end
	end
	return Foot.IsStoodOn(at :: any, Tune.FOOT_RADIUS * crystal.Spot.Scale)
end

-- Up again: its body, its foot and its floor.
local function stand(crystal: TCrystal, now: number)
	if isStoodOn(crystal) then
		crystal.DueAt = now + Tune.RETRY_SECONDS
		return
	end
	crystal.DueAt = nil
	local spot = crystal.Spot
	local healthScale = RoundCore.GetSummonHealthScale(math.max(RoundService.Round, 1), #Players:GetPlayers())
	local instanceId, entity = EnemiesService.Spawn(spot.Data.Id, spot.Feet :: any, healthScale, 1, 1)
	if not instanceId or not entity then
		crystal.DueAt = now + Tune.RETRY_SECONDS
		return
	end

	EnemyWorld:add(entity, Tags.Cursed)
	EnemyWorld:add(entity, Tags.Rooted)
	EnemiesService.ShowBodyToEveryone(instanceId)
	crystal.Entity = entity
	crystal.InstanceId = instanceId
	crystal.MaxHealth = EnemyWorld:get(entity, Components.MaxHealth) or 1
	crystal.Stage = 0
	slotByEntity[entity] = spot.Slot
	lastHitter[spot.Slot] = nil
	if not spot.IsHung then
		crystal.Nodes = Foot.Wall(crystal.Landing :: any, Tune.FOOT_RADIUS * spot.Scale)
		mapRoom.Hold(holdKey(spot.Slot), crystal.Landing :: any, Tune.HOLD_STUDS)
		if crystal.Body then crystal.Body.CanCollide = true end
	end
	ServerNetworkMapCrystals.Stood.FireAll(spot.Slot, instanceId, crystal.MaxHealth, 0, not crystal.IsGrowing)
end

-- Its body gone: nothing of it is in the way any more.
local function clear(crystal: TCrystal)
	local entity = crystal.Entity
	if entity then slotByEntity[entity] = nil end
	crystal.Entity = nil
	chained[crystal.Spot.Slot] = nil
	if crystal.Spot.IsHung then return end
	Foot.Free(crystal.Nodes)
	mapRoom.Free(holdKey(crystal.Spot.Slot))
	if crystal.Body then crystal.Body.CanCollide = false end
end

local function breakOne(crystal: TCrystal, now: number)
	local spot = crystal.Spot
	clear(crystal)
	crystal.DueAt = nil
	local delay = 0
	if spot.IsHung then
		delay = CoreTune.CRACK_SECONDS + MapCrystalsCore.FallSeconds(spot.Middle.Y - crystal.Landing.Y)
	end
	table.insert(bursts, {
		At = crystal.Landing,
		IsHung = spot.IsHung,
		LandsAt = now + delay,
		By = lastHitter[spot.Slot],
	})
	ServerNetworkMapCrystals.Broken.FireAll(spot.Slot, crystal.Landing)
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- A burst: every monster in it hurt, a boss too, and what is left standing thrown out and up; every crystal in it set
-- to go after it.
local function burst(blast: TBurst, now: number)
	local at = blast.At
	local radius = MapCrystalsCore.Radius(blast.IsHung)
	local by = blast.By
	if by and not World:contains(by) then by = nil end

	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(at.X, at.Z, radius, collectBody)
	for index = #reusableBodies, 1, -1 do
		local enemyEntity = reusableBodies[index]
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		local isIn = position ~= nil and enemyData ~= nil and math.abs(position.y - at.Y) <= Tune.HEIGHT
		local slot = slotByEntity[enemyEntity]
		if isIn and slot and not chained[slot] then chained[slot] = { At = now + Tune.CHAIN_SECONDS, By = by } end
		-- An event's body is its event's: no burst takes a hand in it.
		if not isIn or slot or (enemyData :: any).IsProp or (enemyData :: any).Treasure then
			table.remove(reusableBodies, index)
		end
	end
	if #reusableBodies == 0 then return end
	local healthScale = RoundCore.GetScales(math.max(RoundService.Round, 1))
	local damage = if blast.IsHung then Tune.HUNG_DAMAGE else Tune.FLOOR_DAMAGE
	EnemiesService.DamageMultiple(by, reusableBodies, damage * healthScale)

	for index = #reusableBodies, 1, -1 do
		if not EnemyWorld:contains(reusableBodies[index]) then table.remove(reusableBodies, index) end
	end
	if #reusableBodies == 0 then return end
	EnemyMovementService.Throw(reusableBodies, if blast.IsHung then Tune.HUNG_UP else Tune.THROW_UP)
	for _, enemyEntity in reusableBodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		reusableOne[1] = enemyEntity
		EnemyMovementService.Push(
			reusableOne,
			Vector3.new(position.x - at.X, 0, position.z - at.Z),
			if blast.IsHung then Tune.HUNG_PUSH else Tune.THROW_PUSH,
			true
		)
	end
	table.clear(reusableBodies)
end

-- Every broken one grows back, in a wave out from the squad.
function MapCrystalsService.GrowAll()
	local now = TimeCore.GameClock
	local sum, count = Vector3.zero, 0
	for _, root in CharactersQuery do
		sum += root.Position
		count += 1
	end
	local from = if count > 0 then sum / count else Vector3.zero
	for slot, crystal in crystals do
		if crystal.Entity or crystal.DueAt or drained[slot] then continue end
		local away = (crystal.Spot.Middle - from).Magnitude
		crystal.DueAt = now + Tune.GROW_AFTER + away / Tune.WAVE_SPEED
		crystal.IsGrowing = true
	end
end

-- The crystals of these slots are gone for the run (DeepService: every client breaks them as the ground comes up), with no
-- burst and no word: nothing of them stands or grows back. All others may again.
function MapCrystalsService.Drain(slots: { [number]: true })
	drained = slots
	for slot in slots do
		local crystal = crystals[slot]
		if not crystal then continue end
		crystal.DueAt = nil
		local entity = crystal.Entity
		if not entity then continue end
		clear(crystal)
		EnemiesService.Remove(entity, true)
	end
end

-- Every one standing broken, one after another (the console's).
function MapCrystalsService.BreakAll()
	local at = TimeCore.GameClock
	for _, crystal in crystals do
		if not crystal.Entity then continue end
		chained[crystal.Spot.Slot] = { At = at, By = nil }
		at += Tune.CHAIN_SECONDS / 2
	end
end

-- Whether the map played has any.
function MapCrystalsService.HasAny(): boolean
	return next(crystals) ~= nil
end

-- The map's crystals read off it once its floor is baked, and stood.
local function setUp(nav: ArenaCore.TNavGrid)
	local arena = Workspace:FindFirstChild("Arena")
	if not arena or next(crystals) ~= nil then return end
	local spots = MapCrystalsCore.Read(arena)
	if next(spots) == nil then return end

	local spawn = arena:FindFirstChildWhichIsA("SpawnLocation", true)
	local home = if spawn
		then ArenaCore.NodeAt(nav, spawn.Position.X, spawn.Position.Y, spawn.Position.Z, 0)
		else ArenaCore.NO_NODE
	if home == ArenaCore.NO_NODE then
		warn("[MapCrystalsService] no floor at the map's SpawnLocation: its crystals are left out")
		return
	end
	local walk = NavService.DistTo(nav, home)
	for slot, spot in spots do
		crystals[slot] = {
			Spot = spot,
			Landing = if spot.IsHung then landingUnder(nav, walk, spot.Middle) else spot.Anchor.Position,
			Entity = nil,
			InstanceId = 0,
			MaxHealth = 1,
			Stage = 0,
			Nodes = {},
			Body = if spot.IsHung then nil else newBody(spot, arena),
			DueAt = 0,
			IsGrowing = false,
		}
	end
end

function MapCrystalsService.OnPlayerConnected(player: Player)
	for slot, crystal in crystals do
		if not crystal.Entity then continue end
		EnemiesService.ShowBodyToEveryone(crystal.InstanceId)
		ServerNetworkMapCrystals.Stood.Fire(player, slot, crystal.InstanceId, crystal.MaxHealth, crystal.Stage, true)
	end
end

-- After everybody who listens for the bake: the fields it floods over are remade on it too (NavService).
ArenaCore.OnBaked:Connect(function(nav: ArenaCore.TNavGrid)
	task.defer(setUp, nav)
end)
RoundService.OnRestStarted:Connect(MapCrystalsService.GrowAll)
RoundService.OnRoundStarted:Connect(function(round: number)
	-- A run over again on the same map starts with all of them, on a clock that has started over.
	if round == 1 then
		table.clear(bursts)
		for _, crystal in crystals do
			if not crystal.Entity then crystal.DueAt = nil end
		end
		MapCrystalsService.GrowAll()
	end
	-- The guns grow with the waves: one nobody has touched is as tough as the wave it is hit in.
	local healthScale = RoundCore.GetSummonHealthScale(round, #Players:GetPlayers())
	for _, crystal in crystals do
		local entity = crystal.Entity
		if not entity or EnemyWorld:get(entity, Components.CurrentHealth) ~= crystal.MaxHealth then continue end
		crystal.MaxHealth = crystal.Spot.Data.BaseMaxHealth * healthScale
		EnemyWorld:set(entity, Components.MaxHealth, crystal.MaxHealth)
		EnemyWorld:set(entity, Components.CurrentHealth, crystal.MaxHealth)
	end
end)

-- A blow on one: whose it was, and the prisms it has cost it.
EnemiesService.OnEventHit:Connect(
	function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?, isKilled: boolean)
		local slot = slotByEntity[enemyEntity]
		local crystal = if slot then crystals[slot] else nil
		if not slot or not crystal then return end
		if inflictorEntity then lastHitter[slot] = inflictorEntity end
		if isKilled then return end
		local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0
		local stage = math.floor((1 - health / crystal.MaxHealth) * CoreTune.STAGES)
		if stage <= crystal.Stage then return end
		crystal.Stage = math.min(stage, CoreTune.STAGES - 1)
		ServerNetworkMapCrystals.Cracked.FireAll(slot, crystal.Stage)
	end
)

EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	local slot = slotByEntity[enemyEntity]
	local crystal = if slot then crystals[slot] else nil
	if not crystal then return end
	if isKilled then
		breakOne(crystal, TimeCore.GameClock)
		return
	end
	-- Swept off with the monsters (a run over, the console): it stands again as it was.
	-- Due at once: a run over sets the game clock back to nothing.
	clear(crystal)
	crystal.DueAt = if drained[slot :: number] then nil else 0
	crystal.IsGrowing = false
end)

RunService.Heartbeat:Connect(function()
	if next(crystals) == nil then return end
	local now = TimeCore.GameClock
	-- Held or not: the first of them stand before anybody is let in, and a held clock brings no other due.
	for _, crystal in crystals do
		local dueAt = crystal.DueAt
		if dueAt and now >= dueAt then stand(crystal, now) end
	end
	if TimeCore.IsPaused then return end
	for slot, link in chained do
		if now < link.At then continue end
		chained[slot] = nil
		local crystal = crystals[slot]
		local entity = crystal.Entity
		if not entity or not EnemyWorld:contains(entity) then continue end
		lastHitter[slot] = link.By
		EnemiesService.Kill(nil, entity, crystal.MaxHealth)
	end
	for index = #bursts, 1, -1 do
		local blast = bursts[index]
		if now < blast.LandsAt then continue end
		table.remove(bursts, index)
		burst(blast, now)
	end
end)

return Ignis.Register(MapCrystalsService)
