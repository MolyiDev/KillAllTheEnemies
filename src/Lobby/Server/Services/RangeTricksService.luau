-- The equipment's tricks in the shooting range: the range is their field (EquipmentTricksService.SetField: its
-- dummies, real time, the hall's floor), and its biters (RangeCore.BITERS: dummies past the counter) strike at whoever
-- comes up to them, so a shield can take a blow and a roar can be earned. Their blows take a range health of their own
-- (never saved, never downing anybody), which is all a lobby body has; it regrows once the blows stop. They bite the
-- range's walls too (a Gargoyle's statues: PlaceWard), whichever is nearest, as a match's monsters bite a barricade. A
-- biter is a dummy like the rest (RangeService shoots it, kills it, knocks it flat); this times its blows, and every
-- client draws them on Range.Swing (RangeController/Biters).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local EquipmentTricksService = require(ServerScriptService.GlobalServer.Services.EquipmentTricksService)
local RangeService = require(script.Parent.RangeService)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local outline = require(ServerScriptService.GlobalServer.Utils.outline)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkRange = Network.Server.Range
local BITE = RangeCore.BITE
local FLAT_XZ = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- A body's range health with no piece adding to it (the match's base), and how it comes back: this long after the
	-- last blow, this much a second. It never goes under FLOOR: the range downs nobody.
	HEALTH = 100,
	REGEN_DELAY = 3,
	REGEN_PER_SECOND = 20,
	FLOOR = 1,
	-- A biter's blow takes this of the range health: four take a body to under a third, where a roar is earned.
	BLOW = 26,
	-- Looked for again this often until the range is in the place.
	GATHER_RETRY_SECONDS = 1,
})

type THealth = { Current: number, Max: number, HurtAt: number }

-- A wall an ability stands in the hall (PlaceWard): its foot on the floor, its half width and height, and what its
-- ability is told of a bite and of its health running out.
type TWard = {
	Id: number,
	At: Vector3,
	Half: number,
	-- Its outline turned its way, and the farthest its corners reach (TField.WardSpot).
	Shape: { Vector3 },
	Radius: number,
	Height: number,
	Health: number,
	MaxHealth: number,
	OnBitten: (biter: any, damage: number) -> number,
	OnBroken: () -> (),
}

type TBiter = {
	Index: number,
	Feet: Vector3,
	Chest: Vector3,
	-- os.clock: its wind-up started (0: none), and it may wind up again.
	SwingAt: number,
	ReadyAt: number,
	-- What it winds up at: a body, or a wall.
	Target: Player?,
	Ward: TWard?,
}

local RangeTricksService = {}

local healths: { [Player]: THealth } = {}
local biters: { TBiter } = {}
local nextGatherAt = 0
local wards: { [number]: TWard } = {}
-- Spots held for a wall still to come (HoldWard), by an id the wall keeps once it stands: its foot, half width and
-- outline as TWard's.
type THold = { At: Vector3, Half: number, Shape: { Vector3 }, Radius: number }
local holds: { [number]: THold } = {}
local lastWardId = 0

-- The biter the dummy of `index` is, if it is one, starts no blow for `seconds` and drops one it is winding up (an
-- ability holding it: foam).
function RangeTricksService.Calm(index: number, seconds: number)
	local now = os.clock()
	for _, biter in biters do
		if biter.Index ~= index then continue end
		biter.SwingAt = 0
		biter.ReadyAt = math.max(biter.ReadyAt, now + seconds)
	end
end

-- A wall and a held spot are on one floor when their feet are no farther apart up or down than this; outlines that
-- reach into one another by no more than SLACK only touch.
local WARD_FLOOR_APART = 4
local WARD_SLACK = 0.05

local function takeWardId(): number
	repeat
		lastWardId = lastWardId % 65535 + 1
	until not wards[lastWardId] and not holds[lastWardId]
	return lastWardId
end

-- Whether `spot` (a wall or a hold) stands in a wall at `at` with the turned outline `shape` reaching `radius`.
local function isIn(spot: THold | TWard, at: Vector3, shape: { Vector3 }, radius: number): boolean
	local offset = spot.At - at
	if math.abs(offset.Y) >= WARD_FLOOR_APART then return false end
	local reach = spot.Radius + radius
	if offset.X * offset.X + offset.Z * offset.Z >= reach * reach then return false end
	return outline.Overlaps(spot.Shape, spot.At, shape, at, WARD_SLACK)
end

-- Whether a wall at `at` (its foot) with the outline `turned` (turned its way, outline.Turn) reaching `radius` would
-- stand in no other wall or held spot.
function RangeTricksService.IsOpen(at: Vector3, turned: { Vector3 }, radius: number): boolean
	for _, ward in wards do
		if isIn(ward, at, turned, radius) then return false end
	end
	for _, hold in holds do
		if isIn(hold, at, turned, radius) then return false end
	end

	return true
end

-- The spot a wall will stand on at `at`, its plinth `half` studs each way and its outline `shape` turned by `yaw`,
-- held for it (TField.HoldWard): its id, or nil where another stands.
function RangeTricksService.HoldWard(at: Vector3, half: number, shape: { Vector3 }, yaw: number): number?
	local turned = outline.Turn(shape, yaw, {})
	local radius = outline.Radius(shape)
	if not RangeTricksService.IsOpen(at, turned, radius) then return nil end
	local id = takeWardId()
	holds[id] = { At = at, Half = half, Shape = turned, Radius = radius }
	return id
end

-- A held spot let go.
function RangeTricksService.FreeHold(id: number)
	holds[id] = nil
end

-- A wall of an ability's (TField.PlaceWard: a Gargoyle's statue) standing on the spot held as `holdId`, `height`
-- tall, with `health`: the biters bite it as they bite a body, each bite told to `onBitten` (which answers what of it
-- lands), and `onBroken` once its health is gone. It keeps the hold's id. It blocks nothing: the dummies keep to their
-- stands.
function RangeTricksService.PlaceWard(
	holdId: number,
	height: number,
	health: number,
	onBitten: (biter: any, damage: number) -> number,
	onBroken: () -> ()
): number?
	local hold = holds[holdId]
	if not hold then return nil end
	holds[holdId] = nil
	wards[holdId] = {
		Id = holdId,
		At = hold.At,
		Half = hold.Half,
		Shape = hold.Shape,
		Radius = hold.Radius,
		Height = height,
		Health = health,
		MaxHealth = health,
		OnBitten = onBitten,
		OnBroken = onBroken,
	}
	return holdId
end

-- A wall taken down by its ability (nothing is told).
function RangeTricksService.RemoveWard(id: number)
	wards[id] = nil
end

-- A wall's health back to what it stood with.
function RangeTricksService.RestoreWard(id: number)
	local ward = wards[id]
	if ward then ward.Health = ward.MaxHealth end
end

-- `amount` of a wall's health given back, never past what it stood with.
function RangeTricksService.HealWard(id: number, amount: number)
	local ward = wards[id]
	if ward then ward.Health = math.min(ward.Health + amount, ward.MaxHealth) end
end

-- The root of the character while it stands in the range (alive, not held on a pad), or nil: where the range's
-- tricks and abilities play (RangeAbilitiesService).
function RangeTricksService.RootOf(characterEntity: jecs.Entity<any>): BasePart?
	if not World:contains(characterEntity) then return nil end
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	if not humanoid or humanoid.Health <= 0 or not root or root.Anchored then return nil end
	return if RangeCore.IsInside(root.Position) then root else nil
end

-- The character of `player` while it stands in the range: its entity, root and id.
function RangeTricksService.Standing(player: Player): (jecs.Entity<any>?, BasePart?, number?)
	local characterEntity = getCharacterEntityFromPlayer(player)
	local root = if characterEntity then RangeTricksService.RootOf(characterEntity) else nil
	if not characterEntity or not root then return nil, nil, nil end
	return characterEntity, root, World:get(characterEntity, Components.InstanceId)
end

local function healthOf(player: Player): THealth
	local max = Tune.HEALTH + EquipmentService.StatOf(player, "MaxHealth")
	local health = healths[player]
	if not health then
		health = { Current = max, Max = max, HurtAt = -math.huge }
		healths[player] = health
	end
	if health.Max ~= max then
		health.Current = math.min(health.Current + math.max(max - health.Max, 0), max)
		health.Max = max
	end

	return health
end

-- `player`'s range health and its most.
function RangeTricksService.HealthOf(player: Player): (number, number)
	local health = healthOf(player)
	return health.Current, health.Max
end

-- `amount` of `player`'s range health given back (a Witch's heal), their client told as a blow of 0 tells it.
function RangeTricksService.Heal(player: Player, amount: number)
	local health = healthOf(player)
	if health.Current >= health.Max then return end
	health.Current = math.min(health.Current + amount, health.Max)
	ServerNetworkRange.Struck.Fire(player, 0, math.round(health.Current), math.round(health.Max))
end

-- Whether `root` is within `reach` of `biter`'s feet across the floor, and not over or under it.
local function isInReach(biter: TBiter, root: BasePart, reach: number): boolean
	local offset = root.Position - biter.Feet
	return (offset * FLAT_XZ).Magnitude <= reach and math.abs(offset.Y) <= BITE.HEIGHT
end

-- How far `ward`'s footprint is from `biter`'s feet across the floor, or nil when its foot is over or under them.
local function wardDistance(biter: TBiter, ward: TWard): number?
	local feet, at = biter.Feet, ward.At
	if feet.Y < at.Y - BITE.HEIGHT or feet.Y > at.Y + ward.Height + BITE.HEIGHT then return nil end
	local dx = math.max(math.abs(feet.X - at.X) - ward.Half, 0)
	local dz = math.max(math.abs(feet.Z - at.Z) - ward.Half, 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function gatherBiters()
	for index, dummy in RangeCore.GatherDummies() do
		if not dummy.IsBiter then continue end
		local feet = dummy.Home.Position
		table.insert(biters, {
			Index = index,
			Feet = feet,
			Chest = feet + Vector3.yAxis * dummy.Aim.x,
			SwingAt = 0,
			ReadyAt = 0,
			Target = nil,
			Ward = nil,
		})
	end
end

-- A biter's blow lands on `player`: their passive answers the bite (AbilityService.Struck, a Gargoyle's stone), what
-- their casts do to blows first (AbilityService.Guard, a Frenzy's), their tricks next (EquipmentTricksService.Guard,
-- from its chest), then their armour, and what is left comes off their range health; a body left low lets the tricks
-- know (Hurt).
local function land(biter: TBiter, player: Player, characterEntity: jecs.Entity<any>, now: number)
	AbilityService.Struck(player, biter.Index)
	local blow = AbilityService.Guard(player, Tune.BLOW)
	local amount = EquipmentTricksService.Guard(player, characterEntity, blow, biter.Chest)
	local health = healthOf(player)
	if amount > 0 then
		amount *= 1 - EquipmentService.StatOf(player, "Armor")
		health.Current = math.max(health.Current - amount, Tune.FLOOR)
		health.HurtAt = now
	end
	ServerNetworkRange.Struck.Fire(player, math.round(amount), math.round(health.Current), math.round(health.Max))
	if amount > 0 then EquipmentTricksService.Hurt(player, characterEntity, health.Current / health.Max) end
end

-- A biter's blow lands on `ward`: what its ability lets land comes off its health, and it breaks once that is gone.
local function bite(biter: TBiter, ward: TWard)
	ward.Health -= ward.OnBitten(biter.Index, Tune.BLOW)
	if ward.Health > 0 or wards[ward.Id] ~= ward then return end
	wards[ward.Id] = nil
	ward.OnBroken()
end

-- One frame of a biter: its blow lands once wound up (on its target if still in reach), and a standing biter that is
-- ready winds up at the nearest body or wall in reach. Knocked flat or killed, its blow is lost.
local function stepBiter(biter: TBiter, now: number)
	if not RangeService.IsDummyStanding(biter.Index) then
		biter.SwingAt = 0
		return
	end

	if biter.SwingAt > 0 then
		if now - biter.SwingAt < BITE.WINDUP then return end
		biter.SwingAt = 0
		biter.ReadyAt = now + BITE.COOLDOWN
		-- A wall stays in reach: neither it nor a biter moves.
		local ward = biter.Ward
		if ward then
			if wards[ward.Id] == ward then bite(biter, ward) end
			return
		end
		local target = biter.Target
		if not target then return end
		local characterEntity, root = RangeTricksService.Standing(target)
		if characterEntity and root and isInReach(biter, root, BITE.HIT_REACH) then
			land(biter, target, characterEntity, now)
		end
		return
	end
	if now < biter.ReadyAt then return end

	local nearest, nearestId, best = nil, 0, math.huge
	for _, player in Players:GetPlayers() do
		local characterEntity, root, instanceId = RangeTricksService.Standing(player)
		if not characterEntity or not root or not instanceId or not isInReach(biter, root, BITE.REACH) then continue end
		local distance = ((root.Position - biter.Feet) * FLAT_XZ).Magnitude
		if distance < best then
			nearest, nearestId, best = player, instanceId, distance
		end
	end

	local nearestWard: TWard? = nil
	for _, ward in wards do
		local distance = wardDistance(biter, ward)
		if not distance or distance > BITE.REACH or distance >= best then continue end
		nearestWard, best = ward, distance
	end

	if not nearest and not nearestWard then return end
	biter.SwingAt = now
	biter.Target = if nearestWard then nil else nearest
	biter.Ward = nearestWard
	-- A body is told by its id (0 for a wall), a wall by its foot.
	if nearestWard then
		ServerNetworkRange.Swing.FireAll(biter.Index, 0, nearestWard.At)
	else
		ServerNetworkRange.Swing.FireAll(biter.Index, nearestId, Vector3.zero)
	end
end

-- Range health comes back once the blows stop.
local function regenerate(dt: number, now: number)
	for _, health in healths do
		if health.Current >= health.Max or now - health.HurtAt < Tune.REGEN_DELAY then continue end
		health.Current = math.min(health.Current + Tune.REGEN_PER_SECOND * dt, health.Max)
	end
end

-- Every standing dummy whose near side is within `reach` of the way from `from` to `to`, and not in `struck` yet, takes
-- `damage` once.
local function strikeAlong(
	wearer: any,
	from: Vector3,
	to: Vector3,
	reach: number,
	damage: number,
	struck: { [any]: any }
)
	local way = (to - from) * FLAT_XZ
	local lengthSq = way:Dot(way)
	-- A blow changes the table of who stands: who is hit first, then the blows.
	local hit = {}
	for index, feet in RangeService.StandingDummies() do
		if struck[index] then continue end
		local share = if lengthSq > 0 then math.clamp(((feet - from) * FLAT_XZ):Dot(way) / lengthSq, 0, 1) else 0
		local near = reach + RangeService.DummyAim(index).z
		if ((feet - from - way * share) * FLAT_XZ).Magnitude <= near then table.insert(hit, index) end
	end
	for _, index in hit do
		struck[index] = true
		RangeService.StrikeDummy(wearer.InstanceId, index, damage)
	end
end

RangeTricksService.OnStart = function()
	EquipmentTricksService.SetField({
		Clock = os.clock,
		IsPaused = function(): boolean
			return false
		end,
		Standing = RangeTricksService.Standing,
		CanAct = function(): boolean
			return true
		end,
		GunDamage = RangeService.GunDamage,
		Strike = function(wearer, center: Vector3, radius: number, damage: number, shove: number)
			RangeService.StrikeDummies(wearer.InstanceId, center, radius, damage, shove)
		end,
		Sight = function(origin: Vector3, direction: Vector3): RaycastResult?
			local params = RangeCore.SightParams()
			if not params then return nil end
			return (sightCast(origin, direction, params))
		end,
		Nearest = RangeService.NearestDummy,
		FeetOf = RangeService.DummyFeet,
		IdOf = function(target: any): number
			return target
		end,
		StrikeAlong = strikeAlong,
		StrikeOne = function(wearer, target: any, damage: number, mark: TData.TDebuffMark?)
			RangeService.StrikeDummy(wearer.InstanceId, target, damage, mark)
		end,
		-- The dummies stand on their spots: nothing to slow.
		Slow = function() end,
		Crowd = RangeService.CrowdOf,
		HealthOf = RangeTricksService.HealthOf,
		-- The range makes no Gold: its bag is only seen.
		Pay = function() end,
		Heal = RangeTricksService.Heal,
		-- A range shot's damage is the gun's alone (RangeService.GunDamage): the bite's stack is the match's.
		Boost = function() end,
		-- Nor is its rate anybody's but the gun's: the rally is seen, not dealt.
		Rate = function() end,
		-- A shove knocks a dummy flat.
		Wave = function(wearer, center: Vector3, radius: number, _shoveOf, _hop: number, struck: { [any]: any })
			local knocked = {}
			for index, feet in RangeService.StandingDummies() do
				if struck[index] or ((feet - center) * Vector3.new(1, 0, 1)).Magnitude > radius then continue end
				struck[index] = true
				table.insert(knocked, index)
			end
			if #knocked > 0 then RangeService.StrikeSome(wearer.InstanceId, knocked, 0, true) end
		end,
		-- The dummies stand on their spots, and so small a shove knocks none flat.
		Jolt = function() end,
	})

	RangeService.OnDummyKilled:Connect(function(feet: Vector3, instanceId: number)
		local entity = CharacterCore.GetCharacterByInstanceId(instanceId)
		local model = if entity then World:get(entity, Components.Model) else nil
		local killer = if model then Players:GetPlayerFromCharacter(model) else nil
		EquipmentTricksService.Killed(feet, killer)
		-- The range makes no Gold: every kill counts as one that paid, never a jackpot.
		if killer then EquipmentTricksService.Paid(killer, feet, false) end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		regenerate(dt, now)
		if #biters == 0 then
			if now < nextGatherAt then return end
			nextGatherAt = now + Tune.GATHER_RETRY_SECONDS
			gatherBiters()
		end
		for _, biter in biters do
			stepBiter(biter, now)
		end
	end)
end

RangeTricksService.OnPlayerDisconnected = function(player: Player)
	healths[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(RangeTricksService)
