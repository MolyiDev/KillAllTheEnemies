-- The equipment's tricks in the shooting range: the range is their field (EquipmentTricksService.SetField: its
-- dummies, real time, the hall's floor), and its biters (RangeCore.BITERS: dummies past the counter) strike at whoever
-- comes up to them, so a shield can take a blow and a roar can be earned. Their blows take a range health of their own
-- (never saved, never downing anybody), which is all a lobby body has; it regrows once the blows stop. A biter is a
-- dummy like the rest (RangeService shoots it, kills it, knocks it flat); this times its blows, and every client draws
-- them on Range.Swing (RangeController/Biters).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local EquipmentTricksService = require(ServerScriptService.GlobalServer.Services.EquipmentTricksService)
local RangeService = require(script.Parent.RangeService)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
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

type TBiter = {
	Index: number,
	Feet: Vector3,
	Chest: Vector3,
	-- os.clock: its wind-up started (0: none), and it may wind up again.
	SwingAt: number,
	ReadyAt: number,
	Target: Player?,
}

local RangeTricksService = {}

local healths: { [Player]: THealth } = {}
local biters: { TBiter } = {}
local nextGatherAt = 0

-- The character of `player` while it stands in the range: its entity, root and id.
local function standing(player: Player): (jecs.Entity<any>?, BasePart?, number?)
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity then return nil, nil, nil end
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	if not humanoid or humanoid.Health <= 0 or not root or root.Anchored then return nil, nil, nil end
	if not RangeCore.IsInside(root.Position) then return nil, nil, nil end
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

-- Whether `root` is within `reach` of `biter`'s feet across the floor, and not over or under it.
local function isInReach(biter: TBiter, root: BasePart, reach: number): boolean
	local offset = root.Position - biter.Feet
	return (offset * FLAT_XZ).Magnitude <= reach and math.abs(offset.Y) <= BITE.HEIGHT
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
		})
	end
end

-- A biter's blow lands on `player`: their tricks take it first (EquipmentTricksService.Guard, from its chest), then
-- their armour, and what is left comes off their range health; a body left low lets the tricks know (Hurt).
local function land(biter: TBiter, player: Player, characterEntity: jecs.Entity<any>, now: number)
	local amount = EquipmentTricksService.Guard(player, characterEntity, Tune.BLOW, biter.Chest)
	local health = healthOf(player)
	if amount > 0 then
		amount *= 1 - EquipmentService.StatOf(player, "Armor")
		health.Current = math.max(health.Current - amount, Tune.FLOOR)
		health.HurtAt = now
	end
	ServerNetworkRange.Struck.Fire(player, math.round(amount), math.round(health.Current), math.round(health.Max))
	if amount > 0 then EquipmentTricksService.Hurt(player, characterEntity, health.Current / health.Max) end
end

-- One frame of a biter: its blow lands once wound up (on its target if still in reach), and a standing biter that is
-- ready winds up at the nearest body in reach. Knocked flat or killed, its blow is lost.
local function stepBiter(biter: TBiter, now: number)
	if not RangeService.IsDummyStanding(biter.Index) then
		biter.SwingAt = 0
		return
	end

	if biter.SwingAt > 0 then
		if now - biter.SwingAt < BITE.WINDUP then return end
		biter.SwingAt = 0
		biter.ReadyAt = now + BITE.COOLDOWN
		local target = biter.Target
		if not target then return end
		local characterEntity, root = standing(target)
		if characterEntity and root and isInReach(biter, root, BITE.HIT_REACH) then
			land(biter, target, characterEntity, now)
		end
		return
	end
	if now < biter.ReadyAt then return end

	local nearest, nearestId, best = nil, 0, math.huge
	for _, player in Players:GetPlayers() do
		local characterEntity, root, instanceId = standing(player)
		if not characterEntity or not root or not instanceId or not isInReach(biter, root, BITE.REACH) then continue end
		local distance = ((root.Position - biter.Feet) * FLAT_XZ).Magnitude
		if distance < best then
			nearest, nearestId, best = player, instanceId, distance
		end
	end
	if not nearest then return end

	biter.SwingAt = now
	biter.Target = nearest
	ServerNetworkRange.Swing.FireAll(biter.Index, nearestId)
end

-- Range health comes back once the blows stop.
local function regenerate(dt: number, now: number)
	for _, health in healths do
		if health.Current >= health.Max or now - health.HurtAt < Tune.REGEN_DELAY then continue end
		health.Current = math.min(health.Current + Tune.REGEN_PER_SECOND * dt, health.Max)
	end
end

RangeTricksService.OnStart = function()
	EquipmentTricksService.SetField({
		Clock = os.clock,
		IsPaused = function(): boolean
			return false
		end,
		Standing = standing,
		CanAct = function(): boolean
			return true
		end,
		ShotDamage = RangeService.ShotDamage,
		Strike = function(wearer, center: Vector3, radius: number, damage: number, shove: number)
			RangeService.StrikeDummies(wearer.InstanceId, center, radius, damage, shove)
		end,
		Sight = function(origin: Vector3, direction: Vector3): RaycastResult?
			local params = RangeCore.SightParams()
			if not params then return nil end
			return (sightCast(origin, direction, params))
		end,
	})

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
