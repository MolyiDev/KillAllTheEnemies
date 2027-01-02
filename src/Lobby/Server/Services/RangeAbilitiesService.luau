-- The class abilities in the shooting range: the range is their field (AbilityService.SetField: its dummies, real time,
-- the hall's floor), so every kind plays there as it does in a match. A cast there is free and counts toward no
-- order, and every slot, the ultimate's too, comes back a moment after its cast is done. A dummy is held to its stand:
-- what a match's body is tossed or shoved by knocks a dummy flat (RangeService.StrikeSome), one flung high comes down on
-- the stand it left (Fling), foam keeps a biter from
-- striking (RangeTricksService.Calm), and nothing carries, slows or lures one. A wall (a Gargoyle's statue) is
-- RangeTricksService's, which its biters bite. Whoever walks in is told their class
-- as it stands (AbilityService.Sync), and whoever walks out loses what they placed (AbilityService.Withdraw).
-- **Only admins and developers cast here**: free ultimates from a lobby full of players froze everybody's phone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local GlobalCommandsService = require(ServerScriptService.GlobalServer.Services.GlobalCommandsService)
local RangeService = require(script.Parent.RangeService)
local RangeTricksService = require(script.Parent.RangeTricksService)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local nearestSpot = require(ServerScriptService.GlobalServer.Utils.nearestSpot)
local outline = require(ServerScriptService.GlobalServer.Utils.outline)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local Tune = table.freeze({
	-- Who stands in the range is looked at this often.
	CHECK_SECONDS = 0.25,
	-- The floor is looked for this far down.
	FLOOR_DOWN = 60,
	-- A thrown thing lands on the floor looked for from this far over the aim.
	LANDING_UP = 3,
	-- A wall aimed where another stands goes to the free spot nearest the aim, on a lattice this fine, within this many
	-- of its outline's radius, on a floor no more than STEP from the aim's and in sight of it from SIGHT_UP over it.
	WARD_LATTICE = 1,
	WARD_SEARCH_RADII = 2,
	WARD_STEP = 2.5,
	WARD_SIGHT_UP = 1.5,
})

local RangeAbilitiesService = {}

-- Who stood in the range at the last look.
local inside: { [Player]: true } = {}
local checkAccumulator = 0
-- Scratch for a blow on one dummy.
local one: { any } = table.create(1)
-- The hall's sight (RangeCore.SightParams), found once: each look for it rewrites its filter.
local sightParams: RaycastParams? = nil
-- The dummies in the air (Fling), by index: when each is down on its stand again (os.clock), and who is told.
local flung: { [number]: { DownAt: number, OnDown: () -> () } } = {}
-- A wall's outline turned its way, reused through a search for its spot.
local wardTurned: { Vector3 } = {}

local function sight(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	local params = sightParams or RangeCore.SightParams()
	sightParams = params
	return sightCast(origin, direction, params)
end

local function floorY(x: number, z: number, fromY: number): number?
	local result = sight(Vector3.new(x, fromY, z), -Vector3.yAxis * Tune.FLOOR_DOWN)
	return if result then result.Position.Y else nil
end

-- Every standing dummy whose feet are within `radius` of `center` across the floor (its index).
local function bodies(center: Vector3, radius: number, out: { any }): { any }
	local count = 0

	table.clear(out)
	for index, feet in RangeService.StandingDummies() do
		local dx, dz = feet.X - center.X, feet.Z - center.Z
		if dx * dx + dz * dz > radius * radius then continue end
		count += 1
		out[count] = index
	end

	return out
end

local function instanceIdOf(characterEntity: jecs.Entity<any>?): number
	local instanceId = if characterEntity and World:contains(characterEntity)
		then World:get(characterEntity, Components.InstanceId)
		else nil
	return instanceId or 0
end

-- Thrown up or shoved: held to its stand, a dummy is knocked flat instead.
local function knock(indices: { any })
	RangeService.StrikeSome(0, indices, 0, true)
end

-- Thrown up off its stand, and down onto it again.
local function fling(index: any, _: vector, _: number, seconds: number, onDown: () -> ()): boolean
	if flung[index] or not RangeService.IsDummyStanding(index) then return false end
	flung[index] = { DownAt = os.clock() + seconds, OnDown = onDown }
	return true
end

-- The flung dummies down by now; one killed in the air never lands. Told after the walk over them: what is told may
-- fling the same one again.
local function landFlung(now: number)
	local down: { () -> () } = {}
	for index, each in flung do
		if now < each.DownAt then continue end
		flung[index] = nil
		if RangeService.IsDummyStanding(index) then table.insert(down, each.OnDown) end
	end
	for _, onDown in down do
		onDown()
	end
end

local function casterOf(player: Player): (jecs.Entity<any>?, BasePart?, number?)
	if not GlobalCommandsService.IsDeveloper(player) then return nil, nil, nil end
	return RangeTricksService.Standing(player)
end

local function nothing() end

RangeAbilitiesService.OnStart = function()
	AbilityService.SetField({
		Clock = os.clock,
		IsPaused = function(): boolean
			return false
		end,
		Caster = casterOf,
		Root = RangeTricksService.RootOf,
		Pay = function(): boolean
			return true
		end,
		Stat = EquipmentService.StatOf,
		-- Free here: no order counts a cast.
		Count = nothing,
		QuickSeconds = RangeCore.ABILITY_QUICK_SECONDS,
		BossScale = function(): number
			return 1
		end,
		WaveScale = function(): number
			return 1
		end,
		Power = function(): number
			return 1
		end,
		OverkillRatio = RangeCore.OVERKILL_RATIO,

		FloorY = floorY,
		Landing = function(feet: vector, target: Vector3): vector
			local y = floorY(target.X, target.Z, math.max(target.Y, feet.y) + Tune.LANDING_UP)
			return if y then vector.create(target.X, y, target.Z) else feet
		end,
		Sight = sight,

		Bodies = bodies,
		Bosses = function(out: { any }): { any }
			table.clear(out)
			return out
		end,
		Feet = function(index: any): vector?
			local feet = RangeService.DummyFeet(index)
			return if feet then vector.create(feet.X, feet.Y, feet.Z) else nil
		end,
		Shape = RangeService.DummyAim,
		Id = function(index: any): number?
			return index
		end,
		IsLiving = RangeService.IsDummyStanding,
		IsBoss = function(): boolean
			return false
		end,
		-- (Every dummy is held to its stand, and swallowed and flung as a walker is.)
		IsFixed = function(): boolean
			return false
		end,
		IsGrounded = function(): boolean
			return false
		end,
		MaxHealth = RangeService.DummyMaxHealth,
		-- A dummy's health is the range's own: an ability reckons with a whole one.
		Health = RangeService.DummyMaxHealth,
		Velocity = function(): vector?
			return nil
		end,

		Damage = function(characterEntity: jecs.Entity<any>?, indices: { any }, damage: number)
			RangeService.StrikeSome(instanceIdOf(characterEntity), indices, damage, false)
		end,
		DamageOne = function(characterEntity: jecs.Entity<any>?, index: any, damage: number)
			one[1] = index
			RangeService.StrikeSome(instanceIdOf(characterEntity), one, damage, false)
		end,
		Toss = knock,
		Push = knock,
		Fling = fling,
		Reach = function(): number
			return 0
		end,
		Slow = nothing,
		Carry = nothing,
		Speed = function(): number?
			return nil
		end,
		SetSpeed = nothing,
		SetBrittle = RangeService.SetBrittle,
		Curse = RangeService.HoldCurse,
		Calm = RangeTricksService.Calm,
		SlowBoss = function(): boolean
			return false
		end,
		SetLure = nothing,
		ClearLure = nothing,
		Unfooled = function(_: vector, _: number, _: number, out: { any }): { any }
			return out
		end,
		-- A wall stands anywhere in the hall and blocks nothing (the dummies keep to their stands); the biters near it
		-- bite it.
		PlaceWard = RangeTricksService.PlaceWard,
		RemoveWard = RangeTricksService.RemoveWard,
		RestoreWard = RangeTricksService.RestoreWard,
		HealWard = RangeTricksService.HealWard,
		WardSpot = function(at: Vector3, _: number, shape: { Vector3 }, yaw: number): Vector3?
			local fromY = at.Y + Tune.LANDING_UP
			local aimFloor = floorY(at.X, at.Z, fromY) or at.Y
			local eye = Vector3.new(at.X, aimFloor + Tune.WARD_SIGHT_UP, at.Z)
			local turned = outline.Turn(shape, yaw, wardTurned)
			local radius = outline.Radius(shape)
			return nearestSpot(at, at, Tune.WARD_LATTICE, radius * Tune.WARD_SEARCH_RADII, function(x, z)
				local y = floorY(x, z, fromY)
				if not y or math.abs(y - aimFloor) > Tune.WARD_STEP then return nil end
				local foot = Vector3.new(x, y, z)
				if not RangeCore.IsInside(foot) or not RangeTricksService.IsOpen(foot, turned, radius) then
					return nil
				end
				local offset = foot + Vector3.yAxis * Tune.WARD_SIGHT_UP - eye
				if offset.Magnitude > 0.01 and sight(eye, offset) then return nil end
				return y
			end)
		end,
		HoldWard = RangeTricksService.HoldWard,
		FreeHold = RangeTricksService.FreeHold,

		-- The range has a health of its own (RangeTricksService), which no ability raises.
		AddMaxHealth = nothing,
		-- The range downs nobody: nothing to shield a moment from.
		Shield = nothing,
		Standing = function(out: { any }): { any }
			table.clear(out)
			for _, player in Players:GetPlayers() do
				local characterEntity, root, instanceId = RangeTricksService.Standing(player)
				if not characterEntity or not root or not instanceId then continue end
				out[#out + 1] =
					{ Player = player, CharacterEntity = characterEntity, InstanceId = instanceId, Root = root }
			end

			return out
		end,
		HealthOf = RangeTricksService.HealthOf,
		Heal = RangeTricksService.Heal,
	})

	RunService.Heartbeat:Connect(function(dt: number)
		if next(flung) ~= nil then landFlung(os.clock()) end
		checkAccumulator += dt
		if checkAccumulator < Tune.CHECK_SECONDS then return end
		checkAccumulator = 0
		for _, player in Players:GetPlayers() do
			local isIn = RangeTricksService.Standing(player) ~= nil
			if isIn == (inside[player] ~= nil) then continue end
			inside[player] = if isIn then true else nil
			if isIn then
				AbilityService.Sync(player)
			else
				AbilityService.Withdraw(player)
			end
		end
	end)
end

RangeAbilitiesService.OnPlayerDisconnected = function(player: Player)
	inside[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(RangeAbilitiesService)
