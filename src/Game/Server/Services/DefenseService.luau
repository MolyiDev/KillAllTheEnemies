-- Placed defenses (GDD 15): turrets that shoot on their own, and barricades enemies route around and attack. A
-- barricade blocks its nodes for every flowfield and its ring of neighbours is the barricade field's sources
-- (NavService). A turret hits in its owner's name, so its kills pay its owner (GDD 13). A ward is a barricade an
-- ability stands (the Gargoyle's statues: PlaceWard): no model of its own (its kind draws it), each bite told to it.
-- Every defense, ward and held spot claims its nav nodes in one grid (`claimed`), so none stands inside another: a
-- ward the nodes under its whole outline (a statue's wings), though it blocks only its plinth's. Two wards' outlines
-- are also kept out of each other exactly, where no node is (wings over a wall).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local NavService = require(script.Parent.NavService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local nearestSpot = require(ServerScriptService.GlobalServer.Utils.nearestSpot)
local outline = require(ServerScriptService.GlobalServer.Utils.outline)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkDefenses = Network.Server.Defenses
local ClientNetworkDefenses = Network.Client.Defenses

local DEFENSES = DataCore.Defenses.ById
local DefensesFolder = Workspace:WaitForChild("Defenses")
local ModelsFolder = ReplicatedStorage:WaitForChild("Models")

-- How far from his character a player may place (flat studs).
local PLACE_REACH = 30
-- A footprint's floor may vary this much before it is not "flat".
local FLAT_TOLERANCE = 0.6
local NO_NODE = ArenaCore.NO_NODE

type TPlaced = {
	Id: number,
	Data: TData.TDefense,
	Owner: Player,
	Position: vector,
	-- Half the footprint after its turn, and half the height: what swings and blasts are measured against.
	Half: vector,
	Health: number,
	MaxHealth: number,
	Level: number,
	Model: Model,
	Nodes: { number },
	Ring: { number },
	NextFireAt: number,
}

-- A ward's footprint is gathered this much inside its half width, so a plinth on the cells' corners covers whole cells.
local WARD_INSET = 0.1
-- A ward aimed where another stands goes to the free spot nearest the aim within this many of its outline's radius,
-- on a floor no more than a step from the aim's and in sight of it from this high (never past a wall).
local WARD_SEARCH_RADII = 2
local WARD_SIGHT_UP = 1.5
-- A cell or another ward a ward's outline reaches into by no more than this is not under it; wards on floors this far
-- apart up or down do not meet.
local WARD_SLACK = 0.05
local WARD_FLOOR_APART = 4

-- A spot held for a ward still to stand (HoldWard): its foot on the floor, its plinth's half width and nodes, every
-- node its outline covers (the plinth's too), and its outline turned its way with the farthest its corners reach.
type THold = {
	At: Vector3,
	Half: number,
	Nodes: { number },
	Claims: { number },
	Shape: { Vector3 },
	Radius: number,
}

-- A barricade an ability stands (PlaceWard): bitten as one, routed round as one, drawn by its kind.
type TWard = {
	Id: number,
	Owner: Player,
	Position: vector,
	Half: vector,
	Health: number,
	MaxHealth: number,
	Nodes: { number },
	Claims: { number },
	-- Its foot as its hold had it, its outline turned its way and the farthest its corners reach.
	At: Vector3,
	Shape: { Vector3 },
	Radius: number,
	Ring: { number },
	OnBitten: (biter: any, damage: number) -> number,
	OnBroken: () -> (),
}

local DefenseService = {}

local placed: { [number]: TPlaced } = {}
local wards: { [number]: TWard } = {}
-- Spots held for a ward still to stand (a statue falling onto it), by id: a ward stands on its hold, keeping its id.
local holds: { [number]: THold } = {}
-- WardSpot's outline turned its way, and a spot's sides (outline.Sides), reused through a search.
local turned: { Vector3 } = {}
local sides: { number } = {}
-- Every node something stands on or is held for, and whose (a defense's, a ward's or a hold's id).
local claimed: { [number]: number } = {}
local nextId = 0
local reusableCaught: { any } = {}

local function countOwned(player: Player, dataId: number): number
	local count = 0
	for _, defense in placed do
		if defense.Owner == player and defense.Data.Id == dataId then
			count += 1
		end
	end

	return count
end

local function claim(nodes: { number }, id: number?)
	for _, node in nodes do
		claimed[node] = id
	end
end

-- The nodes under a footprint centred at (x, z) on the floor at `floorY`, or nil when it is not flat open floor.
local function footprintNodes(nav: ArenaCore.TNavGrid, x: number, z: number, floorY: number, half: vector): { number }?
	local cellSize = nav.CellSize
	local minCX = math.floor((x - half.x - nav.OriginX) / cellSize + 0.5)
	local maxCX = math.floor((x + half.x - nav.OriginX) / cellSize + 0.5)
	local minCZ = math.floor((z - half.z - nav.OriginZ) / cellSize + 0.5)
	local maxCZ = math.floor((z + half.z - nav.OriginZ) / cellSize + 0.5)
	local nodes = {}

	for cz = minCZ, maxCZ do
		for cx = minCX, maxCX do
			local node = ArenaCore.StepTarget(nav, cx, cz, floorY)
			if node == NO_NODE or math.abs(ArenaCore.NodeHeight(nav, node) - floorY) > FLAT_TOLERANCE then
				return nil
			end
			if buffer.readu8(NavService.Blocked, node) ~= 0 or claimed[node] then return nil end
			table.insert(nodes, node)
		end
	end

	return nodes
end

-- The open nodes around a footprint, which is where a body stands to hit it.
local function ringNodes(nav: ArenaCore.TNavGrid, nodes: { number }): { number }
	local ring = {}
	local seen = {}

	for _, node in nodes do
		seen[node] = true
	end

	for _, node in nodes do
		for d = 1, 8 do
			local link = ArenaCore.Link(nav, node, d)
			if link == NO_NODE or seen[link] then continue end
			seen[link] = true
			table.insert(ring, link)
		end
	end

	return ring
end

local function refreshBarricadeField()
	local sources = {}
	for _, defense in placed do
		if defense.Data.Kind ~= "Barricade" then continue end
		for _, node in defense.Ring do
			if buffer.readu8(NavService.Blocked, node) == 0 then table.insert(sources, node) end
		end
	end
	for _, ward in wards do
		for _, node in ward.Ring do
			if buffer.readu8(NavService.Blocked, node) == 0 then table.insert(sources, node) end
		end
	end

	NavService.SetBarricadeSources(sources)
end

local function buildModel(data: TData.TDefense, half: vector): Model
	local defensesModels = ModelsFolder:FindFirstChild("Defenses")
	local template = if defensesModels then defensesModels:FindFirstChild(data.ModelName) else nil
	if template and template:IsA("Model") then return template:Clone() end

	-- TODO: the real model. A block the size of the footprint until it exists.
	local model = Instance.new("Model")
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = Vector3.new(half.x * 2, half.y * 2, half.z * 2)
	part.Color = if data.Kind == "Barricade" then Color3.fromRGB(90, 170, 255) else Color3.fromRGB(255, 200, 80)
	part.Material = Enum.Material.Neon
	part.Transparency = 0.2
	part.Parent = model
	model.PrimaryPart = part
	return model
end

local function remove(defense: TPlaced)
	placed[defense.Id] = nil
	claim(defense.Nodes, nil)
	defense.Model:Destroy()
	if defense.Data.Kind == "Barricade" then
		NavService.SetBlocked(defense.Nodes, false)
		refreshBarricadeField()
	end

	ServerNetworkDefenses.Removed.FireAll(defense.Id)
end

-- A fresh id, shared by defenses and wards (a barricade target is -id on the movement tick).
local function takeId(): number
	nextId = nextId % 65535 + 1
	while placed[nextId] or wards[nextId] or holds[nextId] do
		nextId = nextId % 65535 + 1
	end
	return nextId
end

-- Places `dataId` for `player` at `position` (its foot centre), turned `quarterTurns` * 90 degrees. Returns the id.
function DefenseService.Place(player: Player, dataId: number, position: vector, quarterTurns: number): number?
	local data = DEFENSES[dataId]
	local nav = ArenaCore.Nav
	if not data or not nav then return nil end
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return nil end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	if not root then return nil end
	local dx, dz = position.x - root.Position.X, position.z - root.Position.Z
	if dx * dx + dz * dz > PLACE_REACH * PLACE_REACH then return nil end
	if countOwned(player, dataId) >= data.MaxPerPlayer then return nil end

	local isTurned = quarterTurns % 2 == 1
	local fx = if isTurned then data.Footprint.Y else data.Footprint.X
	local fz = if isTurned then data.Footprint.X else data.Footprint.Y
	local floorY = ArenaCore.GetFloorY(position.x, position.z, position.y + ArenaCore.MAX_STEP)
	if not floorY then return nil end
	local height = if data.Kind == "Barricade" then 5 else 4
	local half = vector.create(fx / 2, height / 2, fz / 2)
	local nodes = footprintNodes(nav, position.x, position.z, floorY, half)
	if not nodes then return nil end
	if not EconomyService.TrySpendGold(player, data.Cost) then return nil end

	local at = vector.create(position.x, floorY, position.z)
	local id = takeId()
	local model = buildModel(data, half)
	model.Name = `{data.Name}_{id}`
	model:PivotTo(CFrame.new(at.x, at.y + half.y, at.z) * CFrame.Angles(0, quarterTurns * math.pi / 2, 0))
	model.Parent = DefensesFolder

	local defense: TPlaced = {
		Id = id,
		Data = data,
		Owner = player,
		Position = at,
		Half = half,
		Health = data.MaxHealth,
		MaxHealth = data.MaxHealth,
		Level = 0,
		Model = model,
		Nodes = nodes,
		Ring = ringNodes(nav, nodes),
		NextFireAt = 0,
	}
	placed[id] = defense
	claim(nodes, id)
	if data.Kind == "Barricade" then
		NavService.SetBlocked(nodes, true)
		refreshBarricadeField()
	end

	ServerNetworkDefenses.Placed.FireAll(id, dataId, player, at :: any)
	ServerNetworkDefenses.Health.FireAll(id, defense.Health, defense.MaxHealth)
	return id
end

-- Whether any of `spots` (wards or holds) reaches into the outline `shape` standing at `at`, which reaches `radius`.
local function isUnderWard(spots: { [number]: THold | TWard }, at: Vector3, shape: { Vector3 }, radius: number): boolean
	for _, spot in spots do
		local spotAt = spot.At
		if math.abs(spotAt.Y - at.Y) >= WARD_FLOOR_APART then continue end
		local reach = spot.Radius + radius
		local dx, dz = spotAt.X - at.X, spotAt.Z - at.Z
		if dx * dx + dz * dz >= reach * reach then continue end
		if outline.Overlaps(spot.Shape, spotAt, shape, at, WARD_SLACK) then return true end
	end

	return false
end

-- The nodes a ward stands on at (x, z) on the floor at `floorY`: its plinth's, `half` studs each way (flat open floor),
-- and every node on that floor its outline (`shape`, turned, reaching `radius`) reaches over; nil, nil where any is
-- taken.
local function wardNodes(
	nav: ArenaCore.TNavGrid,
	x: number,
	z: number,
	floorY: number,
	half: number,
	shape: { Vector3 },
	radius: number
): ({ number }?, { number }?)
	local inset = half - WARD_INSET
	local nodes = footprintNodes(nav, x, z, floorY, vector.create(inset, inset, inset))
	if not nodes then return nil, nil end
	local at = Vector3.new(x, floorY, z)
	if isUnderWard(wards, at, shape, radius) or isUnderWard(holds, at, shape, radius) then return nil, nil end
	-- Sides' first two axes are X and Z, so its first shadows are the outline's bounds.
	outline.Sides(shape, at, sides)
	local cellSize = nav.CellSize
	local halfCell = cellSize / 2
	local claims = table.clone(nodes)

	for cz = math.floor((sides[7] - nav.OriginZ) / cellSize + 0.5), math.floor((sides[8] - nav.OriginZ) / cellSize + 0.5) do
		local centreZ = nav.OriginZ + cz * cellSize
		for cx = math.floor((sides[3] - nav.OriginX) / cellSize + 0.5), math.floor((sides[4] - nav.OriginX) / cellSize + 0.5) do
			local centreX = nav.OriginX + cx * cellSize
			local minCellX, maxCellX = centreX - halfCell, centreX + halfCell
			local minCellZ, maxCellZ = centreZ - halfCell, centreZ + halfCell
			if not outline.TouchesBox(sides, minCellX, minCellZ, maxCellX, maxCellZ, WARD_SLACK) then continue end
			-- A cell with no floor of its own at this height (a wall, a drop) has nothing to claim.
			local node = ArenaCore.StepTarget(nav, cx, cz, floorY)
			if node == NO_NODE or math.abs(ArenaCore.NodeHeight(nav, node) - floorY) > ArenaCore.MAX_STEP then
				continue
			end
			if claimed[node] then return nil, nil end
			if not table.find(nodes, node) then table.insert(claims, node) end
		end
	end

	return nodes, claims
end

-- Where a ward aimed at `at` (on the floor) stands, its plinth `half` studs each way and `shape` its outline (TField's,
-- in its own space) turned by `yaw`: on the corner between four nav cells, so its plinth is whole cells, at the spot
-- nearest the aim where nothing else stands or is held under its outline; nil when there is none near.
function DefenseService.WardSpot(at: Vector3, half: number, shape: { Vector3 }, yaw: number): Vector3?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local cellSize = nav.CellSize
	local x = nav.OriginX + (math.floor((at.X - nav.OriginX) / cellSize) + 0.5) * cellSize
	local z = nav.OriginZ + (math.floor((at.Z - nav.OriginZ) / cellSize) + 0.5) * cellSize
	local fromY = at.Y + ArenaCore.MAX_STEP
	local aimFloor = ArenaCore.GetFloorY(at.X, at.Z, fromY) or at.Y
	local eye = Vector3.new(at.X, aimFloor + WARD_SIGHT_UP, at.Z)
	outline.Turn(shape, yaw, turned)
	local radius = outline.Radius(shape)

	return nearestSpot(at, Vector3.new(x, at.Y, z), cellSize, radius * WARD_SEARCH_RADII, function(spotX, spotZ)
		local floorY = ArenaCore.GetFloorY(spotX, spotZ, fromY)
		if not floorY or math.abs(floorY - aimFloor) > ArenaCore.MAX_STEP then return nil end
		if not wardNodes(nav, spotX, spotZ, floorY, half, turned, radius) then return nil end
		local offset = Vector3.new(spotX, floorY + WARD_SIGHT_UP, spotZ) - eye
		if offset.Magnitude > 0.01 and sightCast(eye, offset) then return nil end
		return floorY
	end)
end

-- The spot a ward will stand on at `at` (WardSpot's, with the same plinth, outline and turn) held for it: nothing
-- else stands under its outline until it stands there (PlaceWard) or the hold is let go (FreeHold). Its id, or nil
-- where it could not stand.
function DefenseService.HoldWard(at: Vector3, half: number, shape: { Vector3 }, yaw: number): number?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local floorY = ArenaCore.GetFloorY(at.X, at.Z, at.Y + ArenaCore.MAX_STEP)
	if not floorY then return nil end
	local shapeTurned = outline.Turn(shape, yaw, {})
	local radius = outline.Radius(shape)
	local nodes, claims = wardNodes(nav, at.X, at.Z, floorY, half, shapeTurned, radius)
	if not nodes or not claims then return nil end

	local id = takeId()
	holds[id] = {
		At = Vector3.new(at.X, floorY, at.Z),
		Half = half,
		Nodes = nodes,
		Claims = claims,
		Shape = shapeTurned,
		Radius = radius,
	}
	claim(claims, id)
	return id
end

-- A held spot let go (its ward will not stand on it).
function DefenseService.FreeHold(id: number)
	local hold = holds[id]
	if not hold then return end
	holds[id] = nil
	claim(hold.Claims, nil)
end

-- A wall of `owner`'s standing on the spot held as `holdId` (HoldWard), `height` tall, with `health`: enemies route
-- round its plinth and bite it as a barricade, each bite told to `onBitten` (which answers what of it lands), and
-- `onBroken` once it is gone. It keeps the hold's id and what the hold claimed. Free and unlimited here: its ability
-- counts them. nil when the hold is gone.
function DefenseService.PlaceWard(
	owner: Player,
	holdId: number,
	height: number,
	health: number,
	onBitten: (biter: any, damage: number) -> number,
	onBroken: () -> ()
): number?
	local nav = ArenaCore.Nav
	local hold = holds[holdId]
	if not nav or not hold then return nil end

	holds[holdId] = nil
	local at = hold.At
	wards[holdId] = {
		Id = holdId,
		Owner = owner,
		Position = vector.create(at.X, at.Y, at.Z),
		Half = vector.create(hold.Half, height / 2, hold.Half),
		Health = health,
		MaxHealth = health,
		Nodes = hold.Nodes,
		Claims = hold.Claims,
		At = at,
		Shape = hold.Shape,
		Radius = hold.Radius,
		Ring = ringNodes(nav, hold.Nodes),
		OnBitten = onBitten,
		OnBroken = onBroken,
	}
	NavService.SetBlocked(hold.Nodes, true)
	refreshBarricadeField()
	return holdId
end

-- A ward's health back to what it stood with.
function DefenseService.RestoreWard(id: number)
	local ward = wards[id]
	if ward then ward.Health = ward.MaxHealth end
end

-- A ward taken down by its ability (nothing is told).
function DefenseService.RemoveWard(id: number)
	local ward = wards[id]
	if not ward then return end
	wards[id] = nil
	claim(ward.Claims, nil)
	NavService.SetBlocked(ward.Nodes, false)
	refreshBarricadeField()
end

function DefenseService.Upgrade(player: Player, id: number): boolean
	local defense = placed[id]
	if not defense or defense.Owner ~= player then return false end
	local cost = defense.Data.UpgradeCosts[defense.Level + 1]
	if not cost or not EconomyService.TrySpendGold(player, cost) then return false end
	defense.Level += 1
	-- A level is also a full repair, so upgrading a worn barricade is worth its price.
	defense.MaxHealth = defense.Data.MaxHealth * (1 + 0.5 * defense.Level)
	defense.Health = defense.MaxHealth
	ServerNetworkDefenses.Health.FireAll(id, defense.Health, defense.MaxHealth)
	return true
end

-- An enemy (`attacker`, when it was a bite) or a blast hit a defense. A ward is told first and says what lands.
function DefenseService.Damage(id: number, amount: number, attacker: any?)
	local ward = wards[id]
	if ward then
		ward.Health -= ward.OnBitten(attacker, amount)
		if ward.Health > 0 or wards[id] ~= ward then return end
		DefenseService.RemoveWard(id)
		ward.OnBroken()
		return
	end

	local defense = placed[id]
	if not defense or amount <= 0 then return end
	defense.Health -= amount
	if defense.Health <= 0 then
		remove(defense)
		return
	end

	ServerNetworkDefenses.Health.FireAll(id, defense.Health, defense.MaxHealth)
end

-- Barricades into the movement tick's parallel arrays. Returns how many.
function DefenseService.GetBarricades(ids: { number }, centers: { vector }, halves: { vector }): number
	local count = 0
	for id, defense in placed do
		if defense.Data.Kind ~= "Barricade" then continue end
		count += 1
		ids[count] = id
		centers[count] = defense.Position
		halves[count] = defense.Half
	end
	for id, ward in wards do
		count += 1
		ids[count] = id
		centers[count] = ward.Position
		halves[count] = ward.Half
	end

	return count
end

-- Every defense within `radius` of `center` (flat), into `out`. For blasts.
function DefenseService.GetInRadius(center: vector, radius: number, out: { number }): { number }
	for id, defense in placed do
		local dx, dz = defense.Position.x - center.x, defense.Position.z - center.z
		local reach = radius + math.max(defense.Half.x, defense.Half.z)
		if dx * dx + dz * dz <= reach * reach then table.insert(out, id) end
	end
	for id, ward in wards do
		local dx, dz = ward.Position.x - center.x, ward.Position.z - center.z
		local reach = radius + ward.Half.x
		if dx * dx + dz * dz <= reach * reach then table.insert(out, id) end
	end

	return out
end

function DefenseService.GetPosition(id: number): vector?
	local defense = placed[id] or wards[id]
	return if defense then defense.Position else nil
end

function DefenseService.ClearAll()
	for _, defense in placed do
		remove(defense)
	end
	for id in wards do
		DefenseService.RemoveWard(id)
	end
	for id in holds do
		DefenseService.FreeHold(id)
	end
end

local function collect(enemyEntity: any)
	reusableCaught[#reusableCaught + 1] = enemyEntity
end

DefenseService.OnPlayerDisconnected = function(player: Player)
	-- A leaver's defenses go with him: nobody can upgrade them, and their kills would pay no one.
	for _, defense in placed do
		if defense.Owner == player then remove(defense) end
	end
end :: TPlayerEvents.OnPlayerDisconnected

RunService.Heartbeat:Connect(function()
	if TimeCore.IsPaused then return end
	local now = TimeCore.GameClock
	for id, defense in placed do
		local data = defense.Data
		if data.Kind ~= "Turret" or now < defense.NextFireAt then continue end
		table.clear(reusableCaught)
		local at = defense.Position
		EnemiesCore.EnemiesSpatialHash:QueryRadiusAsPoints(at.x, at.z, data.Range :: number, collect)

		-- Nearest first, ties by instance id, so two turrets on one crowd agree on who goes first.
		local best, bestSq, bestId = nil, math.huge, math.huge
		for _, enemyEntity in reusableCaught do
			local position = EnemyWorld:get(enemyEntity, Components.Position)
			local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
			if not position or not instanceId then continue end
			local dx, dy, dz = position.x - at.x, position.y - at.y, position.z - at.z
			local sq = dx * dx + dy * dy + dz * dz
			if sq < bestSq or (sq == bestSq and instanceId < bestId) then
				best, bestSq, bestId = enemyEntity, sq, instanceId
			end
		end

		if not best then continue end
		defense.NextFireAt = now + (data.FireInterval :: number)
		local damage = (data.Damage :: number) + (data.DamagePerLevel or 0) * defense.Level
		local ownerCharacter = if defense.Owner.Parent then getCharacterEntityFromPlayer(defense.Owner) else nil
		EnemiesService.Damage(ownerCharacter, best, damage)
		ServerNetworkDefenses.Shot.FireAll(id, bestId)
	end
end)

-- The intent only: what, where, which way. Reach, cost, footprint and limits are all checked in Place.
ClientNetworkDefenses.Place.On(function(player: Player, dataId: number, position: vector, quarterTurns: number)
	DefenseService.Place(player, dataId, position, quarterTurns % 4)
end)

ClientNetworkDefenses.Upgrade.On(function(player: Player, id: number)
	DefenseService.Upgrade(player, id)
end)

return Ignis.Register(DefenseService)
