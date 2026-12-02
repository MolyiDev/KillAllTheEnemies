-- The lobby's shooting range on the server (RangeCore). Whoever stands in it is offered guns (Range.Offer) and holds
-- the one they picked of those, and loses both on the way out. Walked in, the offer is their loadout, one gun a tier;
-- brought by the weapons screen's TRY, only the gun they are trying, owned or not, since trying costs nothing. Every shot is run as the match's WeaponService runs one: re-cast from
-- the character's own head with this side's seed and spread, against the hall and the standing dummies' aim shapes,
-- and a shot that flies (TGun.ProjectileSpeed) is dealt where it stops when it gets there, as the match deals it.
-- A dummy's health, its fall and its standing back up are decided here; every client draws them (RangeController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local buildGunTool = require(ServerScriptService.GlobalServer.Utils.buildGunTool)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkWeapons = Network.Server.Weapons
local ClientNetworkWeapons = Network.Client.Weapons
local ServerNetworkRange = Network.Server.Range
local ClientNetworkRange = Network.Client.Range

local GUNS = DataCore.Guns.ById
local GunsTune = GunsCore.Tune
local SpatulaTune = SpatulaCore.Tune
-- A flight is swept in steps of at most this many studs (the match's Smack's), so no dummy is jumped.
local SWEEP_STEP = 1.5
local FLAT_XZ = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- Who is in the range is looked at this often.
	CHECK_SECONDS = 0.25,
	-- WeaponService's: a shot accepted this much early against the gun's interval.
	RATE_TOLERANCE = 0.8,
	-- Picks closer together than this are let go: each one builds a gun.
	PICK_SECONDS = 0.1,
	-- A booth with a character this close to it is taken.
	BOOTH_TAKEN_STUDS = 6,
	-- A player TRY stood in a booth is not taken for gone for this long: the move may not have reached their body yet.
	TRY_GRACE_SECONDS = 1.5,
	-- Others see a shooter's arms on their last shot's line for this long, then on where the body faces.
	AIM_HOLD_SECONDS = 1.5,
	AIMS_PER_SECOND = 10,
	ANGLE_SCALE = 32767 / math.pi,
})

local EOutcome = table.freeze({ Hit = 0, Kill = 1, Overkill = 2 })

type TArmed = {
	Gun: TData.TGun,
	Tool: Tool,
	CharacterEntity: jecs.Entity<any>,
	NextShotAt: number,
	ShotCount: number,
	Look: Vector3,
	LookedAt: number,
}

type TProjectile = {
	InstanceId: number,
	Gun: TData.TGun,
	At: Vector3,
	Body: number,
	Damage: number,
	LandAt: number,
	IsCrit: boolean,
}

-- A dummy the Spatula batted, flying (SpatulaCore.TFlight): the shooter's id, when it left, how far its line is swept, the swing's damage figure, its chain's generation, whether a flip's, and the dummies it has bowled.
type TRangeFlight = {
	InstanceId: number,
	Flight: SpatulaCore.TFlight,
	LeftAt: number,
	SweptTo: number,
	Figure: number,
	Generation: number,
	IsFlip: boolean,
	Struck: { [number]: true },
}

-- What bats a dummy (batDummies): the shooter's id, the swing's damage figure, the chain's generation of what it bats,
-- whether a flip's, and its way: away (IsAway) from From (along Way when on top of it), or bent off Way by a body
-- flying at From.
type TBatCause = {
	InstanceId: number,
	Figure: number,
	Generation: number,
	IsFlip: boolean,
	IsAway: boolean,
	From: Vector3,
	Way: Vector3,
}

-- A Spatula swing (smack): from the head along the aim, its damage figure at the gun's level before a crit, whether
-- it is one, and the shooter's id.
type TSwing = { Origin: Vector3, Direction: Vector3, Figure: number, IsCrit: boolean, InstanceId: number }

local RangeService = {}

local dummies: { RangeCore.TDummy } = {}
local healths: { number } = {}
-- os.clock until which each dummy is down (0 standing).
local downUntil: { number } = {}
local sightParams: RaycastParams? = nil
local armed: { [Player]: TArmed } = {}
-- The guns each player in the range is offered, and the one of them they hold.
local offers: { [Player]: { number } } = {}
local chosen: { [Player]: number } = {}
local pickedAt: { [Player]: number } = {}
local triedAt: { [Player]: number } = {}
local templates: { [string]: Tool | false } = {}
-- The look a TRY asked for its gun in (the weapons screen's: one not owned can be tried), until the player's offer
-- changes or goes.
local triedLooks: { [Player]: number } = {}
-- Players holding the aim button (Weapons.Focus), as last relayed. Every client forgets it with the character.
local focused: { [Player]: true } = {}

-- Scratch, reused so a shot allocates nothing: the standing dummies (their index by body), each pellet's direction,
-- and the damage per dummy.
local bodies = GunsCore.NewBodies()
local bodyDummies: { number } = {}
-- Each standing dummy's feet for this shot, by index (nil while down).
local standingFeet: { [number]: Vector3 } = {}
local pelletDirections: { Vector3 } = {}
local hitDamage: { [number]: number } = {}
-- Shots in flight: where each stops, the dummy it stopped in (0 for none), and the os.clock it gets there.
local projectiles: { TProjectile } = {}
-- The Spatula's dummies in flight (SpatulaCore): batted by a swing, a flying dummy or a flip's landing, each bowling the
-- standing dummies near its line, on os.clock.
local rangeFlights: { TRangeFlight } = {}
-- Scratch: the feet of each dummy a blow is about to empty, to bat it from there.
local battedFeet: { [number]: Vector3 } = {}
-- Rolls each shot's crit (GunsCore.Tune.CRIT_CHANCE), as the match's WeaponService does.
local critRandom = Random.new()
local aims: { { Character: number, Pitch: number, Yaw: number } } = {}
local checkAccumulator = 0
local aimsAccumulator = 0

-- `gun` is the record held (GunsCore.Look): each look of a gun is a Tool of its own.
local function getTemplate(gun: TData.TGun): Tool?
	local name = GunsCore.ToolName(gun)
	local template = templates[name]
	if template == nil then
		template = buildGunTool(gun) or false
		templates[name] = template
	end

	return template or nil
end

-- The character's root while it stands, or nil.
local function getStandingRoot(characterEntity: jecs.Entity<any>): BasePart?
	if not World:contains(characterEntity) or not World:has(characterEntity, Tags.Alive) then return nil end
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if not humanoid or humanoid.Health <= 0 then return nil end
	return World:get(characterEntity, Components.HumanoidRootPart)
end

local function disarm(player: Player)
	local entry = armed[player]
	if not entry then return end
	armed[player] = nil
	entry.Tool:Destroy()
end

local function arm(player: Player, characterEntity: jecs.Entity<any>, gun: TData.TGun)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local profile = DatabaseService.Get(player)
	local look = triedLooks[player] or (if profile then LoadoutCore.LookOf(profile.Loadout, gun) else 0)
	local template = getTemplate(GunsCore.Look(gun, look))
	if not humanoid or not template then return end

	disarm(player)
	local tool = template:Clone()
	humanoid:EquipTool(tool)
	armed[player] = {
		Gun = gun,
		Tool = tool,
		CharacterEntity = characterEntity,
		NextShotAt = 0,
		ShotCount = 0,
		Look = Vector3.xAxis,
		LookedAt = -math.huge,
	}
	ServerNetworkWeapons.Equipped.Fire(player, gun.Id, 0)
end

-- Offers `gunIds` to `player`, holding the first of them unless the one they hold is among them.
local function offer(player: Player, gunIds: { number })
	offers[player] = gunIds
	triedLooks[player] = nil
	if not table.find(gunIds, chosen[player]) then chosen[player] = gunIds[1] end
	ServerNetworkRange.Offer.Fire(player, gunIds)
end

local function withdraw(player: Player)
	if not offers[player] then return end
	offers[player] = nil
	chosen[player] = nil
	triedLooks[player] = nil
	ServerNetworkRange.Offer.Fire(player, {})
end

-- The gun each tier of the player's loadout holds, first tier first.
local function loadoutOf(player: Player): { number }
	local profile = DatabaseService.Get(player)
	local equipped = if profile then profile.Loadout.Equipped else {}
	local gunIds = table.create(LoadoutCore.TIERS)
	for tier = 1, LoadoutCore.TIERS do
		gunIds[tier] = LoadoutCore.EquippedOf(equipped, tier).Id
	end

	return gunIds
end

-- Inside, offered their loadout as they walk in and the gun they picked in hand (again if it went missing); outside,
-- empty hands and no offer.
local function check(player: Player)
	local characterEntity = getCharacterEntityFromPlayer(player)
	local root = if characterEntity then getStandingRoot(characterEntity) else nil
	if not characterEntity or not root or not RangeCore.IsInside(root.Position) then
		if os.clock() - (triedAt[player] or -math.huge) < Tune.TRY_GRACE_SECONDS then return end
		disarm(player)
		withdraw(player)
		return
	end

	if not offers[player] then offer(player, loadoutOf(player)) end
	local gun = GUNS[chosen[player]]
	if not gun then return end
	local entry = armed[player]
	if entry and entry.Gun == gun and entry.Tool.Parent == root.Parent then return end
	arm(player, characterEntity, gun)
end

-- After the weapons screen changed the player's loadout: in the range, the strip shows it at once (a TRY's gun gives
-- way to it too), and a gun taken out of its tier is swapped in hand for the one put in.
function RangeService.LoadoutChanged(player: Player)
	if not offers[player] then return end
	local held = GUNS[chosen[player]]
	local gunIds = loadoutOf(player)
	if held and not table.find(gunIds, held.Id) then chosen[player] = gunIds[held.Tier] end
	offer(player, gunIds)
	check(player)
end

-- After the look a player holds a gun in changed (LoadoutService): one held in the range is handed over again, in it.
function RangeService.LookChanged(player: Player)
	if not armed[player] then return end
	disarm(player)
	check(player)
end

-- Whether a dummy stands now; one whose time down is over is whole again.
local function isStanding(index: number, now: number): boolean
	local standsAt = downUntil[index]
	if standsAt == 0 then return true end
	if now < standsAt then return false end
	downUntil[index] = 0
	healths[index] = RangeCore.HEALTH
	return true
end

-- Every standing dummy, where the shooter saw it: the sway taken back by their ping, since they aimed at the dummy as
-- it was drawn when they fired. A dozen bodies, so no box is worth testing first.
local function gatherBodies(serverTime: number, now: number)
	bodies.Count = 0
	for index, dummy in dummies do
		if not isStanding(index, now) then
			standingFeet[index] = nil
			continue
		end
		local feet = RangeCore.Feet(dummy, serverTime).Position
		standingFeet[index] = feet
		GunsCore.AddBody(bodies, feet, dummy.Aim.z, dummy.Aim.y)
		bodyDummies[bodies.Count] = index
	end
end

-- The standing dummies (gatherBodies) whose feet are within `radius` of `at` across the floor.
local function addSplash(at: Vector3, radius: number, damage: number, directHit: number?)
	for index, feet in standingFeet do
		if index == directHit or ((at - feet) * FLAT_XZ).Magnitude > radius then continue end
		hitDamage[index] = (hitDamage[index] or 0) + damage
	end
end

-- Each dummy's share of the volley as one blow (only standing ones were hit): down it goes when that empties it.
local function payOut(instanceId: number, now: number, isCrit: boolean)
	for index, damage in hitDamage do
		local left = healths[index] - damage
		local outcome = EOutcome.Hit
		if left <= 0 then
			left = 0
			downUntil[index] = now + RangeCore.DOWN_SECONDS
			outcome = if damage >= RangeCore.HEALTH * RangeCore.OVERKILL_RATIO then EOutcome.Overkill else EOutcome.Kill
		end
		healths[index] = left
		ServerNetworkRange.Hit.FireAll(index, instanceId, damage, outcome, isCrit)
	end

	table.clear(hitDamage)
end

-- `hitDamage`'s blows, from `cause`, paid out (payOut), and each dummy they empty batted on while its chain may still
-- bowl (SpatulaCore's BOWL_GENERATIONS): it flies as the match's bodies do.
local function batDummies(cause: TBatCause, now: number, isCrit: boolean)
	table.clear(battedFeet)
	for index, damage in hitDamage do
		if healths[index] - damage <= 0 then battedFeet[index] = standingFeet[index] end
	end
	payOut(cause.InstanceId, now, isCrit)
	if cause.Generation > SpatulaTune.BOWL_GENERATIONS then return end

	local from, way = cause.From, cause.Way
	for _, feet in battedFeet do
		local away = if cause.IsAway then SpatulaCore.Away(from, feet, way) else SpatulaCore.Deflect(way, from, feet)
		rangeFlights[#rangeFlights + 1] = {
			InstanceId = cause.InstanceId,
			Flight = SpatulaCore.Bat(feet, away, cause.IsFlip),
			LeftAt = now,
			SweptTo = 0,
			Figure = cause.Figure,
			Generation = cause.Generation,
			IsFlip = cause.IsFlip,
			Struck = {},
		}
	end
end

-- What a flying dummy deals (a bowl or a landing), `isAway` from `from` or bent off its way by a body flying there.
local function chainCause(flight: TRangeFlight, isAway: boolean, from: Vector3): TBatCause
	return {
		InstanceId = flight.InstanceId,
		Figure = flight.Figure,
		Generation = flight.Generation + 1,
		IsFlip = false,
		IsAway = isAway,
		From = from,
		Way = flight.Flight.Way,
	}
end

-- The Spatula's swing (SpatulaCore), as the match's Smack deals it: the nearest standing dummies in its sector take
-- the blow, and each it kills is batted away to bowl over the dummies it flies through (stepFlights).
local function smack(entry: TArmed, swing: TSwing, now: number)
	local count = entry.ShotCount
	local reach, cosHalf, most = SpatulaCore.Sector(count)
	local isFlip = SpatulaCore.IsFlip(count)
	local origin = swing.Origin
	local way = SpatulaCore.Away(origin, origin + swing.Direction, swing.Direction)
	local swung = swing.Figure * (if isFlip then SpatulaTune.FLIP_SCALE else 1)
	local met: { { Index: number, DistanceSq: number } } = {}
	for index, feet in standingFeet do
		local dx, dz = feet.X - origin.X, feet.Z - origin.Z
		if not SpatulaCore.InSector(dx, dz, dummies[index].Aim.z, way.X, way.Z, reach, cosHalf) then continue end
		met[#met + 1] = { Index = index, DistanceSq = dx * dx + dz * dz }
	end
	table.sort(met, function(a, b)
		return a.DistanceSq < b.DistanceSq
	end)
	for rank = 1, math.min(most, #met) do
		hitDamage[met[rank].Index] = swung * (if swing.IsCrit then GunsTune.CRIT_MULTIPLIER else 1)
	end
	batDummies({
		InstanceId = swing.InstanceId,
		Figure = swung,
		Generation = 1,
		IsFlip = isFlip,
		IsAway = true,
		From = origin,
		Way = way,
	}, now, swing.IsCrit)
end

-- A low flight swept on to `t` seconds in: every standing dummy near its line, under it, not yet struck by it, takes
-- the bowl's share and is batted on when it dies.
local function sweepFlight(flight: TRangeFlight, t: number, now: number)
	local path = flight.Flight
	local from = flight.SweptTo
	flight.SweptTo = t
	local steps = math.max(1, math.ceil((t - from) * path.Speed / SWEEP_STEP))
	for step = 1, steps do
		local at = from + (t - from) * step / steps
		if SpatulaCore.Height(path, at) > SpatulaTune.BOWL_HEIGHT then continue end
		local point = SpatulaCore.At(path, at)
		for index, feet in standingFeet do
			if flight.Struck[index] or ((feet - point) * FLAT_XZ).Magnitude > SpatulaTune.BOWL_RADIUS then continue end
			flight.Struck[index] = true
			hitDamage[index] = flight.Figure * SpatulaTune.BOWL_SHARE
		end
	end
	if not next(hitDamage) then return end

	batDummies(chainCause(flight, false, SpatulaCore.At(path, t)), now, false)
end

-- A flip's dummy coming down: every standing dummy within its burst takes its share, and what dies is batted away.
local function landFlight(flight: TRangeFlight, now: number)
	local path = flight.Flight
	local landing = SpatulaCore.At(path, path.Seconds)
	for index, feet in standingFeet do
		if ((feet - landing) * FLAT_XZ).Magnitude > SpatulaTune.LAND_RADIUS then continue end
		hitDamage[index] = flight.Figure * SpatulaTune.LAND_SHARE
	end
	if not next(hitDamage) then return end
	batDummies(chainCause(flight, true, landing), now, false)
end

-- Every batted dummy's frame, against the dummies standing now.
local function stepFlights(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeFlights, 1, -1 do
		local flight = rangeFlights[index]
		local seconds = flight.Flight.Seconds
		local t = math.min(now - flight.LeftAt, seconds)
		if not flight.IsFlip then
			if flight.Generation <= SpatulaTune.BOWL_GENERATIONS then sweepFlight(flight, t, now) end
		elseif t >= seconds then
			landFlight(flight, now)
		end
		if t < seconds then continue end
		rangeFlights[index] = rangeFlights[#rangeFlights]
		rangeFlights[#rangeFlights] = nil
	end
end

-- The pad a lob's dummies are widened by, for lobCast.
local lobPad = 0

-- What a lob meets between two points (GunsCore.TLobCast): the standing dummies, then the range's walls and floor.
local function lobCast(from: Vector3, offset: Vector3): (number?, RaycastResult?, number)
	local length = offset.Magnitude
	if length < 1e-6 then return nil, nil, 0 end
	local wall, wallDistance = sightCast(from, offset, sightParams)
	local body, bodyDistance = GunsCore.CastBodies(bodies, from, offset / length, wallDistance, lobPad, -1)
	if body > 0 then return bodyDistance, nil, body end
	if wall then return wallDistance, wall, 0 end
	return nil, nil, 0
end

local function shoot(
	player: Player,
	entry: TArmed,
	origin: Vector3,
	direction: Vector3,
	aimDistance: number,
	instanceId: number,
	isFocused: boolean
)
	local gun = entry.Gun
	local profile = DatabaseService.Get(player)
	local level = (if profile then LoadoutCore.LevelOf(profile.Loadout.Owned, gun) else nil) or 1
	local pellets = math.min(gun.Pellets, GunsTune.MAX_PELLETS)
	local isCrit = critRandom:NextNumber() < GunsTune.CRIT_CHANCE
	local pelletDamage = LoadoutCore.Damage(gun, level) / gun.Pellets * (if isCrit then GunsTune.CRIT_MULTIPLIER else 1)
	local pad = gun.HitRadius + GunsTune.LAG_PAD
	local splashRadius = gun.SplashRadius
	local pierce = gun.Pierce or 0
	local now = os.clock()
	local serverTime = Workspace:GetServerTimeNow() - player:GetNetworkPing()
	gatherBodies(serverTime, now)
	if gun.Spell == "Smack" then
		local swing = {
			Origin = origin,
			Direction = direction,
			Figure = LoadoutCore.Damage(gun, level),
			IsCrit = isCrit,
			InstanceId = instanceId,
		}
		smack(entry, swing, now)
		return
	end
	local spreadDeg = GunsCore.SpreadDeg(gun, isFocused)
	GunsCore.PelletDirections(
		direction,
		entry.ShotCount,
		spreadDeg,
		pellets,
		pelletDirections,
		GunsCore.FanDeg(gun, isFocused)
	)

	local projectileSpeed = gun.ProjectileSpeed
	for pellet = 1, pellets do
		local unit = pelletDirections[pellet]
		-- A lob comes down on the aim and is dealt where its way ends, when it gets there.
		if gun.Lob then
			lobPad = pad
			local path = GunsCore.Lob(gun, origin, origin + unit * aimDistance, lobCast)
			projectiles[#projectiles + 1] = {
				InstanceId = instanceId,
				Gun = gun,
				At = path.At,
				Body = if path.Body > 0 then bodyDummies[path.Body] else 0,
				Damage = pelletDamage,
				LandAt = now + path.Seconds,
				IsCrit = isCrit,
			}
			continue
		end
		local wall, wallDistance = sightCast(origin, unit * gun.Range, sightParams)
		local body, distance = GunsCore.CastBodies(bodies, origin, unit, wallDistance, pad, -1)
		if projectileSpeed then
			local reach = if body > 0 then distance else wallDistance
			projectiles[#projectiles + 1] = {
				InstanceId = instanceId,
				Gun = gun,
				At = origin + unit * reach,
				Body = if body > 0 then bodyDummies[body] else 0,
				Damage = pelletDamage,
				LandAt = now + reach / projectileSpeed,
				IsCrit = isCrit,
			}
			continue
		end
		local stoppedIn = nil
		local piercesLeft = pierce
		while body > 0 do
			local index = bodyDummies[body]
			hitDamage[index] = (hitDamage[index] or 0) + pelletDamage
			if piercesLeft == 0 then
				stoppedIn = index
				break
			end
			piercesLeft -= 1
			body, distance = GunsCore.CastBodies(bodies, origin, unit, wallDistance, pad, distance)
		end

		if splashRadius and (stoppedIn or wall) then
			addSplash(origin + unit * distance, splashRadius, pelletDamage * GunsTune.SPLASH_SHARE, stoppedIn)
		end
	end

	if projectileSpeed then return end
	payOut(instanceId, now, isCrit)
end

-- A shot in flight gets there: the dummy it stopped in takes its damage if still in the blast, the rest in it
-- GunsCore's share.
local function stepProjectiles(now: number)
	for index = #projectiles, 1, -1 do
		local projectile = projectiles[index]
		if now < projectile.LandAt then continue end
		projectiles[index] = projectiles[#projectiles]
		projectiles[#projectiles] = nil

		gatherBodies(Workspace:GetServerTimeNow(), now)
		local radius = projectile.Gun.SplashRadius or 0
		local struck = projectile.Body
		local struckFeet = standingFeet[struck]
		if struckFeet and ((projectile.At - struckFeet) * FLAT_XZ).Magnitude <= radius then
			hitDamage[struck] = projectile.Damage
		end
		addSplash(projectile.At, radius, projectile.Damage * GunsTune.SPLASH_SHARE, struck)
		payOut(projectile.InstanceId, now, projectile.IsCrit)
	end
end

-- The booth nobody stands in, the nearest the middle first; all taken, the least crowded.
local function freeBooth(player: Player): CFrame
	local best, bestCount = RangeCore.BOOTHS[1], math.huge
	for _, booth in RangeCore.BOOTHS do
		local count = 0
		for _, other in Players:GetPlayers() do
			local character = other.Character
			if other == player or not character then continue end
			local distance = (character:GetPivot().Position - booth.Position).Magnitude
			if distance < Tune.BOOTH_TAKEN_STUDS then
				count += 1
			end
		end
		if count < bestCount then
			best, bestCount = booth, count
		end
	end

	return best
end

-- Every armed character's look: down their last shot's line for a moment, else where the body faces. The records
-- are reused: Blink writes them out on the call.
local function sendAims()
	local now = os.clock()
	local count = 0
	for _, entry in armed do
		local instanceId = World:get(entry.CharacterEntity, Components.InstanceId)
		local root = World:get(entry.CharacterEntity, Components.HumanoidRootPart)
		if not instanceId or not root then continue end
		local look = if now - entry.LookedAt < Tune.AIM_HOLD_SECONDS then entry.Look else root.CFrame.LookVector
		count += 1
		local aim = aims[count]
		if not aim then
			aim = { Character = 0, Pitch = 0, Yaw = 0 }
			aims[count] = aim
		end
		aim.Character = instanceId
		aim.Pitch = math.round(math.asin(math.clamp(look.Y, -1, 1)) * Tune.ANGLE_SCALE)
		aim.Yaw = math.round(math.atan2(-look.X, -look.Z) * Tune.ANGLE_SCALE)
	end

	for index = count + 1, #aims do
		aims[index] = nil
	end

	if count > 0 then ServerNetworkWeapons.Aims.FireAll(aims) end
end

-- The intent only: where the crosshair was, and whether the aim button was held (taken as said: all it does is
-- narrow the cone). The guards are this side's: a standing character in the range holding this gun, and its rate.
-- The shot leaves from the server's head, never a point the client names.
ClientNetworkWeapons.Fire.On(function(player: Player, aimPoint: Vector3, isFocused: boolean)
	local entry = armed[player]
	if not entry then return end
	if aimPoint.X ~= aimPoint.X or aimPoint.Y ~= aimPoint.Y or aimPoint.Z ~= aimPoint.Z then return end
	local characterEntity = entry.CharacterEntity
	local root = getStandingRoot(characterEntity)
	if not root or entry.Tool.Parent ~= root.Parent or not RangeCore.IsInside(root.Position) then return end
	local instanceId = World:get(characterEntity, Components.InstanceId)
	if not instanceId then return end
	local now = os.clock()
	if now < entry.NextShotAt then return end

	local origin = root.Position + Vector3.yAxis * GunsTune.EYE_HEIGHT
	local toAim = aimPoint - origin
	if toAim.Magnitude < 0.5 then return end
	entry.NextShotAt = now + entry.Gun.FireInterval * Tune.RATE_TOLERANCE
	entry.ShotCount = (entry.ShotCount + 1) % 65536
	entry.Look = toAim.Unit
	entry.LookedAt = now

	shoot(player, entry, origin, toAim.Unit, toAim.Magnitude, instanceId, isFocused)
	ServerNetworkWeapons.Shot.FireExcept(player, instanceId, aimPoint, entry.ShotCount, isFocused)
end)

-- A cosmetic relay (others' picture of the gun: gunSpin), so the claim is taken as said. Only a change is passed on;
-- the state is the player's, not the gun's, so a gun handed over while the aim is held still hears it let go.
ClientNetworkWeapons.Focus.On(function(player: Player, isFocused: boolean)
	if (focused[player] or false) == isFocused then return end
	local characterEntity = getCharacterEntityFromPlayer(player)
	local instanceId = if characterEntity then World:get(characterEntity, Components.InstanceId) else nil
	if not instanceId then return end

	focused[player] = if isFocused then true else nil
	ServerNetworkWeapons.Focused.FireExcept(player, instanceId, isFocused)
end)

-- One of the guns the range offers them, held at once.
ClientNetworkRange.Pick.On(function(player: Player, gunId: number)
	local offered = offers[player]
	local now = os.clock()
	if not offered or not table.find(offered, gunId) then return end
	if now - (pickedAt[player] or -math.huge) < Tune.PICK_SECONDS then return end
	pickedAt[player] = now
	chosen[player] = gunId
	check(player)
end)

-- The weapons screen's TRY, any gun there is in any of its looks: a standing character not held on a queue pad (the
-- pad anchors it) is stood in a free booth with that gun in hand, and offered only it.
ClientNetworkRange.Try.On(function(player: Player, gunId: number, look: number)
	local gun = GUNS[gunId]
	local characterEntity = getCharacterEntityFromPlayer(player)
	local root = if characterEntity then getStandingRoot(characterEntity) else nil
	if not gun or not characterEntity or not root or root.Anchored then return end
	local character = World:get(characterEntity, Components.Model)
	if not character then return end

	offer(player, { gunId })
	triedLooks[player] = look
	triedAt[player] = os.clock()
	character:PivotTo(freeBooth(player))
	root.AssemblyLinearVelocity = Vector3.zero
	arm(player, characterEntity, gun)
end)

RangeService.OnStart = function()
	dummies = RangeCore.GatherDummies()
	if #dummies == 0 then warn("[RangeService] no dummies under Workspace.Lobby.Map.Range.Targets") end
	for index in dummies do
		healths[index] = RangeCore.HEALTH
		downUntil[index] = 0
	end
	sightParams = RangeCore.SightParams()

	RunService.Heartbeat:Connect(function(dt: number)
		if #projectiles > 0 then stepProjectiles(os.clock()) end
		if #rangeFlights > 0 then stepFlights(os.clock()) end

		checkAccumulator += dt
		if checkAccumulator >= Tune.CHECK_SECONDS then
			checkAccumulator = 0
			for _, player in Players:GetPlayers() do
				check(player)
			end
		end

		aimsAccumulator += dt
		if aimsAccumulator < 1 / Tune.AIMS_PER_SECOND then return end
		aimsAccumulator = 0
		sendAims()
	end)
end

RangeService.OnCharacterRemoving = function(character)
	local player = Players:GetPlayerFromCharacter(character)
	if not player then return end
	armed[player] = nil
	focused[player] = nil
end :: TCharacterEvents.OnCharacterRemoving

RangeService.OnPlayerDisconnected = function(player: Player)
	armed[player] = nil
	focused[player] = nil
	offers[player] = nil
	chosen[player] = nil
	pickedAt[player] = nil
	triedAt[player] = nil
	triedLooks[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(RangeService)
