-- The lobby's shooting range on the server (RangeCore). Whoever stands in it is offered guns (Range.Offer) and holds
-- the one they picked of those, and loses both on the way out. Walked in, the offer is their loadout, one gun a tier;
-- brought by the weapons screen's TRY, only the gun they are trying, owned or not, since trying costs nothing. Every shot is run as the match's WeaponService runs one: re-cast from
-- the character's own head with this side's seed and spread, against the hall and the standing dummies' aim shapes,
-- and a shot that flies (TGun.ProjectileSpeed) is dealt where it stops when it gets there, as the match deals it. A
-- bolt that jumps (TGun.Chain) goes on through the dummies as the match's goes through its bodies, and a thunder strike
-- (TGun.Strike) comes down on them as the match's does, and a bolt that sticks (TGun.Stick) blows with the shooter's
-- other bolts in the same dummy on the match's fuse.
-- A dummy's health, its fall and its standing back up are decided here; every client draws them (RangeController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local Empower = require(ServerScriptService.GlobalServer.Services.AbilityService.Empower)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local bodySize = require(ServerScriptService.GlobalServer.Utils.bodySize)
local buildGunTool = require(ServerScriptService.GlobalServer.Utils.buildGunTool)
local strikeStand = require(ServerScriptService.GlobalServer.Utils.strikeStand)
local rangeBlaster = require(ServerScriptService.Server.Utils.rangeBlaster)
local rangeDrums = require(ServerScriptService.Server.Utils.rangeDrums)
local rangeHands = require(ServerScriptService.Server.Utils.rangeHands)
local rangeSpecials = require(ServerScriptService.Server.Utils.rangeSpecials)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local FlaskCore = require(ReplicatedStorage.GlobalShared.Core.FlaskCore)
local FireballCore = require(ReplicatedStorage.GlobalShared.Core.FireballCore)
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
local CrossbowCore = require(ReplicatedStorage.GlobalShared.Core.CrossbowCore)
local DiceCore = require(ReplicatedStorage.GlobalShared.Core.DiceCore)
local BoomboxCore = require(ReplicatedStorage.GlobalShared.Core.BoomboxCore)
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)
local GuitarCore = require(ReplicatedStorage.GlobalShared.Core.GuitarCore)
local WhipCore = require(ReplicatedStorage.GlobalShared.Core.WhipCore)
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)
local MeleeCore = require(ReplicatedStorage.GlobalShared.Core.MeleeCore)
local HarpoonCore = require(ReplicatedStorage.GlobalShared.Core.HarpoonCore)
local FrogCore = require(ReplicatedStorage.GlobalShared.Core.FrogCore)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local SkullStaffCore = require(ReplicatedStorage.GlobalShared.Core.SkullStaffCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkWeapons = Network.Server.Weapons
local ClientNetworkWeapons = Network.Client.Weapons
local ServerNetworkRange = Network.Server.Range
local ClientNetworkRange = Network.Client.Range

local GUNS = DataCore.Weapons.ById
local GunsTune = GunsCore.Tune
local DebuffTune = DebuffsCore.Tune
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

local EOutcome = table.freeze({ Hit = 0, Kill = 1, Overkill = 2, Knock = 3 })

-- `ShotAt`, `Interval` and `IsPressSpent` judge a timed press (the Boulder's), as the match's WeaponService does.
type TArmed = {
	Gun: TData.TGun,
	Tool: Tool,
	CharacterEntity: jecs.Entity<any>,
	NextShotAt: number,
	ShotCount: number,
	Look: Vector3,
	LookedAt: number,
	ShotAt: number,
	Interval: number,
	IsPressSpent: boolean,
	SkullDueAt: number,
}

type TProjectile = {
	InstanceId: number,
	Gun: TData.TGun,
	At: Vector3,
	Body: number,
	Damage: number,
	LandAt: number,
	IsCrit: boolean,
	-- A Potion Flask's (TGun.Spell "Flask"): the floor its puddle lies on, nil over nothing, and its potion's numbers.
	Floor: Vector3?,
	Throw: FlaskCore.TThrow?,
	-- A bolt that sticks (TGun.Stick): its blow at the gun's level (a crit's doubled), and whether it stopped on the
	-- hall rather than in a dummy or at the end of its range.
	Blow: number?,
	IsOnArena: boolean?,
	-- A Boulder's rock (TGun.Spell "Boulder"): its burst's reach (its throw's), or none for a dummy it goes through on
	-- its way (`IsPlough`), which takes the blow alone.
	Radius: number?,
	IsPlough: boolean?,
}

-- A shooter's bolts stuck in one dummy, or one in the hall (TGun.Stick): where they are (the dummy's feet while it
-- stands), how many, their blow, and when it comes on os.clock.
type TRangeStuck = {
	InstanceId: number,
	Gun: TData.TGun,
	Dummy: number,
	At: Vector3,
	Bolts: number,
	Blow: number,
	IsCrit: boolean,
	BlowAt: number,
}

-- A Potion Flask's puddle lying on the range: the thrower's id, its floor's middle, its numbers (FlaskCore.Throw's
-- Puddle), until when, the record its mark ticks lay through, the blow they lay them as and how many ticks it has dealt.
type TRangePuddle = {
	InstanceId: number,
	Center: Vector3,
	Stats: TData.TGunPuddle,
	EndAt: number,
	Marked: TData.TGun,
	Blow: number,
	Ticks: number,
}

-- A dummy the Spatula batted, flying (SpatulaCore.TFlight): the shooter's id, when it left, how far its line is swept, the swing's damage figure and gun (whose reaches the chain keeps), its chain's generation, whether a flip's, and the dummies it has bowled.
type TRangeFlight = {
	InstanceId: number,
	Swing: TData.TGun,
	Flight: SpatulaCore.TFlight,
	LeftAt: number,
	SweptTo: number,
	Figure: number,
	Generation: number,
	IsFlip: boolean,
	Struck: { [number]: true },
}

-- What bats a dummy (batDummies): the shooter's id, the swing's damage figure and gun, the chain's generation of what
-- it bats, whether a flip's, and its way: away (IsAway) from From (along Way when on top of it), or bent off Way by a
-- body flying at From.
type TBatCause = {
	InstanceId: number,
	Swing: TData.TGun,
	Figure: number,
	Generation: number,
	IsFlip: boolean,
	IsAway: boolean,
	From: Vector3,
	Way: Vector3,
}

-- A Spatula swing (smack): its gun as the shooter holds it, from the head along the aim, its damage figure at the gun's
-- level before a crit, whether it is one, and the shooter's id.
type TSwing = {
	Gun: TData.TGun,
	Origin: Vector3,
	Direction: Vector3,
	Figure: number,
	IsCrit: boolean,
	InstanceId: number,
}

local RangeService = {}

-- (feet, instanceId) a dummy went down to a blow from the character of that id: the equipment's tricks count it
-- (RangeTricksService). Fired from inside the blow.
RangeService.OnDummyKilled = Signal.new()

local dummies: { [number]: RangeCore.TDummy } = {}
local healths: { number } = {}
-- os.clock until which each dummy is down (0 standing).
local downUntil: { number } = {}
-- Dummies set in foam (SetBrittle): every blow on one lands times its share.
local brittle: { [number]: number } = {}
-- Dummies held cursed (Curse: the Lich's Doom): their stacks, and the os.clock they last until.
local curses: { [number]: number } = {}
local curseUntil: { [number]: number } = {}
-- The rest of the debuffs on each dummy (TData.TDebuff, DebuffsCore), as the match's DebuffsService keeps them on a
-- body, on os.clock, each credited to the character (by id) who laid it last. A dummy stands on its stand, so a chill
-- slows nothing: it only builds to brittle.
type TDummyDebuffs = {
	BurnDps: number,
	BurnUntil: number,
	BurnCaster: number,
	-- The burning fire's reach (TDebuffMark.Catch, Spread), 0 for a fire that stays on its dummy.
	BurnCatch: number,
	BurnSpread: number,
	PoisonStacks: number,
	PoisonShare: number,
	PoisonUntil: number,
	PoisonCaster: number,
	Chill: number,
	ChillUntil: number,
	BrittleUntil: number,
	RespiteUntil: number,
	ChillCaster: number,
	Shock: number,
	ShockStored: number,
	ShockUntil: number,
}
local DEBUFFS_STUB: TDummyDebuffs = table.freeze({
	BurnDps = 0,
	BurnUntil = 0,
	BurnCaster = 0,
	BurnCatch = 0,
	BurnSpread = 0,
	PoisonStacks = 0,
	PoisonShare = 0,
	PoisonUntil = 0,
	PoisonCaster = 0,
	Chill = 0,
	ChillUntil = 0,
	BrittleUntil = 0,
	RespiteUntil = 0,
	ChillCaster = 0,
	Shock = 0,
	ShockStored = 0,
	ShockUntil = 0,
}) :: any
local debuffsOf: { [number]: TDummyDebuffs } = {}
-- A full shock, a shatter or a fire passed on, dealt on the next step (never inside the blow or the kill that set it
-- off), as the match's: who laid it, the dummy it went from and where, its blow, reach and how many it reaches. A fire
-- passed on carries the debuffs of the dummy that died burning (its fire, caster, reach and time left).
type TDummyBurst = {
	Debuff: TData.TDebuff,
	Caster: number,
	From: number,
	At: Vector3,
	Damage: number,
	Radius: number,
	Most: number,
	Fire: TDummyDebuffs?,
}
local dummyBursts: { TDummyBurst } = {}
-- The list bursts are dealt from while new ones queue on the other (swapped each step that has any).
local burstsDealing: { TDummyBurst } = {}
local nextDebuffTickAt = 0
-- Scratch: the blow each dummy of a volley took before its marks are laid, the dummies a mark was laid on, those an
-- Execute left (paid by the payOut that laid it), a tick's blows by caster then dummy, a tick's catches (from, then the
-- caught: laid after the look, since laying adds to `debuffsOf`), and a burst's dummies nearest first with their
-- distances.
local markedBlows: { [number]: number } = {}
local laidDummies: { number } = {}
local oneDummy: { number } = table.create(1)
local executes: { [number]: true } = {}
local tickBlows: { [number]: { [number]: number } } = {}
local catchFrom: { number } = {}
local catchTo: { number } = {}
local burstDummies: { number } = {}
local burstDistances: { [number]: number } = {}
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
-- The players whose shot is charging (Weapons.Charge), as last told.
local charging: { [Player]: true } = {}

-- Scratch, reused so a shot allocates nothing: the standing dummies (their index by body), each pellet's direction,
-- and the damage per dummy.
local bodies = GunsCore.NewBodies()
local bodyDummies: { number } = {}
-- Each standing dummy's feet for this shot, by index (nil while down).
local standingFeet: { [number]: Vector3 } = {}
local pelletDirections: { Vector3 } = {}
local hitDamage: { [number]: number } = {}
-- A harpoon's line: the bodies it meets and how far out, nearest first (GunsCore.CastBodiesAll).
local castIndices: { number } = {}
local castDistances: { number } = {}
-- Shots in flight: where each stops, the dummy it stopped in (0 for none), and the os.clock it gets there.
local projectiles: { TProjectile } = {}
local rangeStuck: { TRangeStuck } = {}
-- Each shooter's stacks (by their character's id) by the dummy their bolts are in.
local stacksOf: { [number]: { [number]: TRangeStuck } } = {}
-- The Potion Flask's puddles, all dealing on one beat (FlaskCore TICK), as the match's.
local rangePuddles: { TRangePuddle } = {}
local nextPuddleTickAt = 0
-- Scratch: the dummies a beat has dealt.
local puddleDealt: { [number]: true } = {}
-- A bolt's jumps (TGun.Chain) still to strike: the dummy, its blow, the shooter's id, the os.clock it lands and the
-- gun as they held it.
local chainHops: { { Dummy: number, Damage: number, InstanceId: number, At: number, IsCrit: boolean, Gun: TData.TGun } } =
	{}
-- Scratch for picking a chain: the standing dummies' feet and their indices by the same index, and the order.
local chainPositions: { Vector3 } = {}
local chainDummies: { number } = {}
local chainOrder: { number } = {}
-- Thunder strikes called down (TGun.Strike): where each lands on the floor, its blow, the shooter's id, the os.clock it
-- lands and the gun as they held it.
local strikes: {
	{
		At: Vector3,
		Radius: number,
		Damage: number,
		InstanceId: number,
		LandAt: number,
		IsCrit: boolean,
		Gun: TData.TGun,
	}
} =
	{}
-- The Spatula's dummies in flight (SpatulaCore): batted by a swing, a flying dummy or a flip's landing, each bowling the
-- standing dummies near its line, on os.clock.
local rangeFlights: { TRangeFlight } = {}
-- The Dice Cup's throws out (DiceCore), as the match's Dice deals them: the thrower's id, the throw, the os.clock it
-- was asked, its blow (a crit's included), the dummies each die has rolled through, and which dice have blown.
type TRangeThrow = {
	InstanceId: number,
	Throw: DiceCore.TThrow,
	ThrownAt: number,
	Damage: number,
	IsCrit: boolean,
	Struck: { { [number]: true } },
	Blown: { boolean },
	IsGiantDone: boolean,
}
local rangeThrows: { TRangeThrow } = {}
-- The Frog Launcher's toads out (FrogCore), as the match's Frog deals them: the shooter's id, the launcher as they hold
-- it, its squash and splash (the shooter's level and the crit on them), whether it is the bullfrog, and its landings to
-- come (the dummy it lands on, 0 for the floor; where it was planned; its os.clock). Nothing on a stand is shoved; a
-- survivor of a bullfrog's landing is knocked down.
local rangeFrogs: {
	{
		InstanceId: number,
		Gun: TData.TGun,
		Squash: number,
		Splash: number,
		Radius: number,
		IsCrit: boolean,
		IsBull: boolean,
		Landings: { { Dummy: number, At: Vector3, DueAt: number } },
		Next: number,
	}
} =
	{}
local frogPrey: { FrogCore.TPrey } = {}
-- The range's floor under (x, z) near `nearY` (FrogCore.TFloorAt).
local function frogFloorAt(x: number, z: number, nearY: number): number?
	local hit = sightCast(Vector3.new(x, nearY + 15, z), Vector3.new(0, -45, 0), sightParams)
	return if hit then hit.Position.Y else nil
end
local frogPlan: FrogCore.TPlan =
	{ Start = Vector3.zero, Landings = {}, PlopAt = Vector3.zero, PlopBeat = 0, IsBull = false }

-- The Shark Launcher's sharks out (SharkCore), as the match's Shark deals them: the shooter's id, the launcher as they
-- hold it, its flight, the os.clock it was fired, how far along its flight it is, the dummies it has bitten on its way,
-- and its bite (the shooter's level and the crit on it). Nothing on a stand is shoved; a survivor of the bite is knocked down.
local rangeSharks: {
	{
		InstanceId: number,
		Gun: TData.TGun,
		Run: SharkCore.TRun,
		CastAt: number,
		Flown: number,
		Passed: { [number]: true },
		Damage: number,
		IsCrit: boolean,
	}
} =
	{}
-- The Boombox's beats running out over the floor (BoomboxCore), as the match's Beat deals them: the shooter's id, the
-- box as they hold it, the feet it left from, its reach and blow, the os.clock it was asked and the dummies it has passed. Nothing on a stand is
-- slowed or shoved.
local rangeRings: {
	{
		InstanceId: number,
		Gun: TData.TGun,
		At: Vector3,
		Radius: number,
		Damage: number,
		BeatAt: number,
		IsCrit: boolean,
		Struck: { [number]: true },
	}
} =
	{}
-- The Electric Guitar's strums running out in their cones, and their pyro's arcs of fire (GuitarCore), as the match's
-- Strum deals them: the shooter's id, the guitar as they hold it, the feet and way it left from, its blow, the os.clock
-- it was asked, the dummies its wave has passed and those its fire has (IsPyro false: no fire). Nothing on a stand is
-- shoved.
local rangeWaves: {
	{
		InstanceId: number,
		Gun: TData.TGun,
		At: Vector3,
		Way: Vector3,
		Damage: number,
		StrumAt: number,
		IsCrit: boolean,
		Struck: { [number]: true },
		IsPyro: boolean,
		Burnt: { [number]: true },
	}
} =
	{}
-- The Whip's cracks on their way out (WhipCore), as the match's Crack deals them: the shooter's id, the whip as they
-- hold it, the feet, way and reach it was thrown with, its blow, and the os.clock it breaks. Nothing on a stand is
-- shoved.
local rangeCracks: {
	{
		InstanceId: number,
		Gun: TData.TGun,
		Feet: Vector3,
		Way: Vector3,
		Reach: number,
		Damage: number,
		CrackAt: number,
		IsCrit: boolean,
	}
} =
	{}
-- The Double Axe's swings on their way (AxeCore), as the match's Chop deals them: the shooter's id, the axe as they
-- hold it, the swing's kind, the feet and way it was thrown with, its blow, the os.clock it was thrown, and the dummies
-- it has dealt. A range shot is the gun's alone (GunDamage): no rage, no heal. Nothing on a stand is shoved.
local rangeChops: {
	{
		InstanceId: number,
		Caster: jecs.Entity<any>,
		IsLanded: boolean,
		Gun: TData.TGun,
		Kind: AxeCore.TSwingKind,
		Feet: Vector3,
		Way: Vector3,
		Damage: number,
		CastAt: number,
		IsCrit: boolean,
		Struck: { [number]: true },
	}
} =
	{}
-- The plain melee weapons' swings on their way (MeleeCore), as the match's Swing deals them.
local rangeSwings: {
	{
		InstanceId: number,
		Caster: jecs.Entity<any>,
		IsLanded: boolean,
		Gun: TData.TGun,
		Kind: MeleeCore.TKind,
		Feet: Vector3,
		Way: Vector3,
		Damage: number,
		CastAt: number,
		IsCrit: boolean,
		Struck: { [number]: true },
	}
} =
	{}
-- The Harpoon Gun's harpoons out (HarpoonCore), as the match's Harpoon deals them: the shooter's id, the gun as they
-- hold it, the line it was fired on (the head, its way, how far out it stops), the os.clock it was fired, the dummies on
-- its line and how far out each is met (the next yet to be reached), the first one's distance (it drags from there), its
-- blow and how many it would carry. A dummy is held to its stand, so none rides the shaft: the ones it would carry count
-- toward the slam, and the slam knocks flat every one it leaves standing.
-- When each shooter's last harpoon is home (os.clock), by their character's id.
local harpoonHomeAt: { [number]: number } = {}
local rangeHarpoons: {
	{
		InstanceId: number,
		Gun: TData.TGun,
		Origin: Vector3,
		Way: Vector3,
		Stop: number,
		CastAt: number,
		Dummies: { number },
		Alongs: { number },
		Next: number,
		First: number?,
		Damage: number,
		IsCrit: boolean,
		Carried: number,
	}
} =
	{}
-- The Skull Staff's bites to come (SkullStaffCore), as the match's Skulls deals them: the shooter's id, the staff as they
-- hold it, the dummy, its blow, whether a crit, and the os.clock it lands.
local rangeSkullBites: { { InstanceId: number, Gun: TData.TGun, Dummy: number, Damage: number, IsCrit: boolean, At: number } } =
	{}
-- Its Death's Heads out: the shooter's id, the staff as they hold it, its cast count, its line, the os.clock it was
-- cast, its blow, and every dummy it has chomped.
local rangeHeads: {
	{
		InstanceId: number,
		Gun: TData.TGun,
		Count: number,
		Start: Vector3,
		Way: Vector3,
		Reach: number,
		CastAt: number,
		Damage: number,
		IsCrit: boolean,
		Chomped: { [number]: true },
	}
} =
	{}
-- Scratch for a hunt: the standing dummies as prey, and the hunts as planned and as sent.
local skullPrey: { SkullStaffCore.TPrey } = {}
local skullHunts: { SkullStaffCore.THunt } = {}
local skullChomped: { number } = {}
-- Scratch: the feet of each dummy a blow is about to empty, to bat it from there.
local battedFeet: { [number]: Vector3 } = {}
-- Rolls each shot's crit (GunsCore.CritChance), as the match's WeaponService does.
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
	local character = humanoid.Parent
	if character and character:IsA("Model") then bodySize.Fit(character, tool) end
	humanoid:EquipTool(tool)
	armed[player] = {
		Gun = gun,
		Tool = tool,
		CharacterEntity = characterEntity,
		NextShotAt = 0,
		ShotCount = 0,
		Look = Vector3.xAxis,
		LookedAt = -math.huge,
		ShotAt = 0,
		Interval = 0,
		IsPressSpent = false,
		SkullDueAt = 0,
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
	healths[index] = dummies[index].MaxHealth
	return true
end

-- Whether a shove knocks the dummy of `index` flat now: one already down cannot be, nor a tough one, which a knock
-- would make whole again as it got up.
local function isKnockable(index: number): boolean
	return downUntil[index] == 0 and not dummies[index].IsTough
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

-- ============================== Debuffs ==============================

local function debuffsFor(index: number): TDummyDebuffs
	local state = debuffsOf[index]
	if not state then
		state = table.clone(DEBUFFS_STUB)
		debuffsOf[index] = state
	end
	return state
end

-- The curse's stacks on the dummy of `index` now, 0 once it has run out.
local function curseOf(index: number, now: number): number
	local stacks = curses[index]
	return if stacks and now < curseUntil[index] then stacks else 0
end

local function isBurning(index: number, now: number): boolean
	local state = debuffsOf[index]
	return state ~= nil and now < state.BurnUntil
end

-- Where the dummy of `index` has its feet now (standing or not).
local function feetNow(index: number): Vector3
	return RangeCore.Feet(dummies[index], Workspace:GetServerTimeNow()).Position
end

-- Lays `mark` from the character of id `caster` on the dummy of `index` hit for `blow`, as the match's DebuffsService
-- lays it on a body. Returns whether it was laid.
local function lay(
	caster: number,
	mark: TData.TDebuffMark,
	index: number,
	blow: number,
	seconds: number,
	now: number
): boolean
	local debuff = mark.Debuff
	if debuff == "Execute" then
		if healths[index] > dummies[index].MaxHealth * mark.Strength then return false end
		executes[index] = true
		return true
	end
	if debuff == "Curse" then
		local added = math.max(math.floor(mark.Strength + 0.5), 1)
		curses[index] = math.min(curseOf(index, now) + added, DebuffTune.CURSE_MAX_STACKS)
		curseUntil[index] = now + seconds
		return true
	end

	local state = debuffsFor(index)
	if debuff == "Burn" then
		local dps = blow * mark.Strength
		local isOut = now >= state.BurnUntil
		if isOut or dps >= state.BurnDps then
			state.BurnDps = dps
			state.BurnCaster = caster
		end
		state.BurnCatch = math.max(if isOut then 0 else state.BurnCatch, mark.Catch or 0)
		state.BurnSpread = math.max(if isOut then 0 else state.BurnSpread, mark.Spread or 0)
		state.BurnUntil = math.max(state.BurnUntil, now + seconds)
	elseif debuff == "Poison" then
		if now >= state.PoisonUntil then state.PoisonStacks = 0 end
		state.PoisonStacks = math.min(state.PoisonStacks + 1, DebuffTune.POISON_MAX_STACKS)
		state.PoisonShare = math.max(if now >= state.PoisonUntil then 0 else state.PoisonShare, mark.Strength)
		state.PoisonUntil = now + seconds
		state.PoisonCaster = caster
	elseif debuff == "Chill" then
		if now < state.RespiteUntil then return false end
		state.Chill = (if now >= state.ChillUntil then 0 else state.Chill) + mark.Strength
		state.ChillUntil = now + seconds
		state.ChillCaster = caster
		if state.Chill < 1 then return true end
		state.Chill = 0
		state.ChillUntil = 0
		state.BrittleUntil = now + DebuffTune.BRITTLE_SECONDS
		state.RespiteUntil = state.BrittleUntil + DebuffTune.CHILL_RESPITE
	elseif debuff == "Shock" then
		if now >= state.ShockUntil then
			state.Shock = 0
			state.ShockStored = 0
		end
		state.Shock += mark.Strength
		state.ShockStored += blow
		state.ShockUntil = now + seconds
		if state.Shock >= 1 then
			table.insert(dummyBursts, {
				Debuff = "Shock",
				Caster = caster,
				From = index,
				At = feetNow(index),
				Damage = state.ShockStored * DebuffTune.SHOCK_SHARE,
				Radius = DebuffTune.SHOCK_RADIUS,
				Most = DebuffTune.SHOCK_MOST,
				Fire = nil,
			})
			state.Shock = 0
			state.ShockStored = 0
		end
	end

	return true
end

-- Lays `marks` from the character of id `caster` on the dummies of `markedBlows`, each hit for its blow and lasting
-- `duration` times their time, and tells every client; what an Execute left under its share is left in `executes`.
local function layMarks(caster: number, marks: { TData.TDebuffMark }, duration: number, now: number)
	for _, mark in marks do
		local seconds = DebuffsCore.Seconds(mark) * duration
		table.clear(laidDummies)
		for index, blow in markedBlows do
			if lay(caster, mark, index, blow, seconds, now) then laidDummies[#laidDummies + 1] = index end
		end
		if #laidDummies == 0 or mark.Debuff == "Execute" then continue end
		if mark.Debuff ~= "Chill" then
			ServerNetworkRange.Debuffed.FireAll(laidDummies, DebuffsCore.IDS[mark.Debuff], 0, seconds)
			continue
		end
		-- A chill a dummy at a time, at the level it reached (the match's tellChill): chilled through, for as long
		-- as it is brittle.
		for _, index in laidDummies do
			local state = debuffsOf[index]
			if not state then continue end
			local isThrough = now < state.BrittleUntil
			oneDummy[1] = index
			ServerNetworkRange.Debuffed.FireAll(
				oneDummy,
				DebuffsCore.IDS.Chill,
				if isThrough then DebuffsCore.THROUGH else DebuffsCore.ChillLevel(state.Chill),
				if isThrough then DebuffTune.BRITTLE_SECONDS else seconds
			)
		end
	end

	table.clear(markedBlows)
end

-- A dummy killed: its debuffs go with it, and, as the match's body, one dying burning with a Spread passes its fire on
-- and one chilled through shatters, on the next step.
local function dummyKilled(index: number, now: number)
	local state = debuffsOf[index]
	if not state then return end
	debuffsOf[index] = nil
	local at = feetNow(index)
	if state.BurnSpread > 0 and now < state.BurnUntil then
		table.insert(dummyBursts, {
			Debuff = "Burn",
			Caster = state.BurnCaster,
			From = index,
			At = at,
			Damage = state.BurnDps,
			Radius = state.BurnSpread,
			Most = 1,
			Fire = state,
		})
	end
	if now >= state.BrittleUntil then return end
	table.insert(dummyBursts, {
		Debuff = "Chill",
		Caster = state.ChillCaster,
		From = index,
		At = at,
		Damage = dummies[index].MaxHealth * DebuffTune.SHATTER_SHARE,
		Radius = DebuffTune.SHATTER_RADIUS,
		Most = DebuffTune.SHATTER_MOST,
		Fire = nil,
	})
end

-- Each dummy's share of the volley as one blow (only standing ones were hit), foam's share (SetBrittle), a curse
-- (HoldCurse, a Curse mark) and a chill's brittle laid on: down it goes when that empties it. `gun`, as its holder holds
-- it (PassivesCore.Shape), lays its marks as the match's Hit does: a fire that travels lit unseen before the blow, so
-- a dummy it kills dies burning and passes it on, then every mark on the dummies left standing, each told to every
-- client. What a blow sets off (a tick, a burst, a bowl, a puddle's beat) is paid with no gun: no debuff lays another,
-- save a Potion Flask's puddle on its mark ticks, its potion's own marks laid as blows of `markBlow` (TThrow.PuddleBlow).
local function payOut(instanceId: number, now: number, isCrit: boolean, gun: TData.TGun?, markBlow: number?)
	local marks = if gun then gun.Marks else nil
	local duration = PassivesCore.Duration(gun)
	for index, damage in hitDamage do
		local blow = markBlow or damage
		if marks then
			for _, mark in marks do
				if mark.Debuff ~= "Burn" or not mark.Spread then continue end
				lay(instanceId, mark, index, blow, DebuffsCore.Seconds(mark) * duration, now)
			end
		end
		local share = brittle[index]
		if share then
			damage *= share
		end
		local stacks = curseOf(index, now)
		local debuffs = debuffsOf[index]
		local isBrittle = debuffs ~= nil and now < debuffs.BrittleUntil
		if stacks > 0 or isBrittle then
			damage *= DebuffsCore.Vulnerable(stacks, isBrittle)
		end
		local left = healths[index] - damage
		local outcome = EOutcome.Hit
		local isKilled = left <= 0
		if isKilled then
			left = 0
			downUntil[index] = now + RangeCore.DOWN_SECONDS
			curses[index] = nil
			curseUntil[index] = nil
			dummyKilled(index, now)
			local overkill = dummies[index].MaxHealth * RangeCore.OVERKILL_RATIO
			outcome = if damage >= overkill then EOutcome.Overkill else EOutcome.Kill
		elseif marks then
			markedBlows[index] = blow
		end
		healths[index] = left
		ServerNetworkRange.Hit.FireAll(index, instanceId, damage, outcome, isCrit)
		local feet = standingFeet[index]
		if isKilled and feet then RangeService.OnDummyKilled:Fire(feet, instanceId) end
	end

	table.clear(hitDamage)
	if marks and next(markedBlows) then layMarks(instanceId, marks, duration, now) end
	if not next(executes) then return end

	-- What an Execute left under its share (this volley's, or a trick's laid since: StrikeDummy) dies to it.
	for index in executes do
		hitDamage[index] = healths[index]
	end
	table.clear(executes)
	payOut(instanceId, now, false, nil)
end

-- Every standing dummy within `radius` of `at` across the floor takes `damage` from the character of id `instanceId`,
-- as one blow each (a piece's trick: EquipmentTricksService through RangeTricksService). A dummy is held to its stand,
-- so a blow that shoves (`shove` over 0) knocks every one it leaves standing flat instead, to get up whole.
function RangeService.StrikeDummies(instanceId: number, at: Vector3, radius: number, damage: number, shove: number)
	if damage <= 0 and shove <= 0 then return end
	local now = os.clock()
	gatherBodies(Workspace:GetServerTimeNow(), now)
	if damage > 0 then
		addSplash(at, radius, damage)
		payOut(instanceId, now, false, nil)
	end
	if shove <= 0 then return end

	-- payOut gave every dummy it killed a time down: one still at 0 was left standing.
	for index, feet in standingFeet do
		if not isKnockable(index) or ((at - feet) * FLAT_XZ).Magnitude > radius then continue end
		downUntil[index] = now + RangeCore.DOWN_SECONDS
		ServerNetworkRange.Hit.FireAll(index, instanceId, 0, EOutcome.Knock, false)
	end
end

-- The standing dummy whose near side is nearest `at` within `radius` across the floor (its index), where its feet
-- are, and its shape (RangeCore.TDummy.Aim); the ones in `except` passed over.
function RangeService.NearestDummy(at: Vector3, radius: number, except: { [any]: any }?): (number?, Vector3?, vector?)
	gatherBodies(Workspace:GetServerTimeNow(), os.clock())
	local best, found, foundFeet = radius, nil, nil
	for index, feet in standingFeet do
		if except and except[index] then continue end
		local distance = ((at - feet) * FLAT_XZ).Magnitude - dummies[index].Aim.z
		if distance > best then continue end
		best, found, foundFeet = distance, index, feet
	end
	return found, foundFeet, if found then dummies[found].Aim else nil
end

-- How many dummies stand within `radius` of `at` across the floor, and the middle of them (nil for none).
function RangeService.CrowdOf(at: Vector3, radius: number): (number, Vector3?)
	local count, sum = 0, Vector3.zero
	for _, feet in RangeService.StandingDummies() do
		if ((at - feet) * FLAT_XZ).Magnitude > radius then continue end
		count += 1
		sum += feet
	end

	return count, if count > 0 then sum / count else nil
end

-- The dummy of `index` takes `damage` from the character of id `instanceId` as one blow, if it stands, and `mark` on it
-- when given and it is left standing (a piece's trick, as the match's DebuffsService.Lay).
function RangeService.StrikeDummy(instanceId: number, index: number, damage: number, mark: TData.TDebuffMark?)
	local now = os.clock()
	gatherBodies(Workspace:GetServerTimeNow(), now)
	if damage <= 0 or not standingFeet[index] then return end
	hitDamage[index] = damage
	payOut(instanceId, now, false, nil)
	if not mark or downUntil[index] ~= 0 then return end

	markedBlows[index] = damage
	layMarks(instanceId, { mark }, 1, now)
	if next(executes) then payOut(instanceId, now, false, nil) end
end

-- The standing dummies' feet by index, as shots find them now: the range's own table, read before the next call.
-- Each one's shape is RangeCore.TDummy.Aim (DummyAim).
function RangeService.StandingDummies(): { [number]: Vector3 }
	gatherBodies(Workspace:GetServerTimeNow(), os.clock())
	return standingFeet
end

-- Where the dummy of `index` has its feet now, nil while it is down.
function RangeService.DummyFeet(index: number): Vector3?
	local dummy = dummies[index]
	if not dummy or not isStanding(index, os.clock()) then return nil end
	return RangeCore.Feet(dummy, Workspace:GetServerTimeNow()).Position
end

-- The dummy of `index`'s whole health, 0 for no such dummy.
function RangeService.DummyMaxHealth(index: number): number
	local dummy = dummies[index]
	return if dummy then dummy.MaxHealth else 0
end

-- The dummy of `index`'s shape (chest height, height, half width over its feet), nil for no such dummy.
function RangeService.DummyAim(index: number): vector?
	local dummy = dummies[index]
	return if dummy then dummy.Aim else nil
end

-- Every standing dummy of `indices` takes `damage` from the character of id `instanceId`, as one blow each (an
-- ability's), and with `isKnock` every one left standing is knocked flat, to get up whole: a dummy is held to its
-- stand, so that is what a shove or a toss does to it.
function RangeService.StrikeSome(instanceId: number, indices: { number }, damage: number, isKnock: boolean)
	local now = os.clock()
	gatherBodies(Workspace:GetServerTimeNow(), now)
	if damage > 0 then
		for _, index in indices do
			if standingFeet[index] then hitDamage[index] = damage end
		end
		payOut(instanceId, now, false, nil)
	end
	if not isKnock then return end

	-- payOut gave every dummy it killed a time down: one still at 0 was left standing.
	for _, index in indices do
		if not standingFeet[index] or not isKnockable(index) then continue end
		downUntil[index] = now + RangeCore.DOWN_SECONDS
		ServerNetworkRange.Hit.FireAll(index, instanceId, 0, EOutcome.Knock, false)
	end
end

-- Every blow on the dummy of `index` lands `share` times as hard (foam on it), or as it is with nil.
function RangeService.SetBrittle(index: number, share: number?)
	brittle[index] = share
end

-- Keeps a curse of at least `stacks` on the dummies of `indices` for `seconds` more, as the match's DebuffsService
-- holds one: set, never added to.
function RangeService.HoldCurse(indices: { number }, stacks: number, seconds: number)
	local now = os.clock()
	local most = DebuffsCore.Tune.CURSE_MAX_STACKS
	table.clear(laidDummies)
	for _, index in indices do
		if not dummies[index] then continue end
		curses[index] = math.max(curseOf(index, now), math.min(stacks, most))
		curseUntil[index] = math.max(curseUntil[index] or 0, now + seconds)
		laidDummies[#laidDummies + 1] = index
	end

	if #laidDummies > 0 then ServerNetworkRange.Debuffed.FireAll(laidDummies, DebuffsCore.IDS.Curse, 0, seconds) end
end

-- Whether the dummy of `index` stands (not down from a kill or a knock), as shots find it.
function RangeService.IsDummyStanding(index: number): boolean
	return dummies[index] ~= nil and isStanding(index, os.clock())
end

-- What the gun `player` holds in the range deals a second (its level's, their passives laid on, as a shot deals it); 0
-- with none.
function RangeService.GunDamage(player: Player): number
	local entry = armed[player]
	if not entry then return 0 end
	local gun = PassivesCore.Shape(entry.Gun, function(name)
		return EquipmentService.StatOf(player, name) + Empower.Stat(player, name)
	end)
	local profile = DatabaseService.Get(player)
	local level = (if profile then LoadoutCore.LevelOf(profile.Loadout.Owned, entry.Gun) else nil) or 1
	return LoadoutCore.DamagePerSecond(gun, level)
end

-- `hitDamage`'s blows, from `cause`, paid out (payOut), and each dummy they empty batted on while its chain may still
-- bowl (SpatulaCore's BOWL_GENERATIONS): it flies as the match's bodies do.
local function batDummies(cause: TBatCause, now: number, isCrit: boolean)
	table.clear(battedFeet)
	for index, damage in hitDamage do
		if healths[index] - damage <= 0 then battedFeet[index] = standingFeet[index] end
	end
	-- The swing's own blow lays its gun's marks; what a batted dummy deals after it lays none.
	payOut(cause.InstanceId, now, isCrit, if cause.Generation == 1 then cause.Swing else nil)
	if cause.Generation > SpatulaTune.BOWL_GENERATIONS then return end

	local from, way = cause.From, cause.Way
	for _, feet in battedFeet do
		local away = if cause.IsAway then SpatulaCore.Away(from, feet, way) else SpatulaCore.Deflect(way, from, feet)
		rangeFlights[#rangeFlights + 1] = {
			InstanceId = cause.InstanceId,
			Swing = cause.Swing,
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
		Swing = flight.Swing,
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
	local reach, cosHalf, most = SpatulaCore.Sector(count, swing.Gun)
	local isFlip = SpatulaCore.IsFlip(count, swing.Gun)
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
		Swing = swing.Gun,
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
	local bowlRadius = SpatulaCore.Bowl(flight.Swing)
	for step = 1, steps do
		local at = from + (t - from) * step / steps
		if SpatulaCore.Height(path, at) > SpatulaTune.BOWL_HEIGHT then continue end
		local point = SpatulaCore.At(path, at)
		for index, feet in standingFeet do
			if flight.Struck[index] or ((feet - point) * FLAT_XZ).Magnitude > bowlRadius then continue end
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
	local landRadius = SpatulaCore.LandRadius(flight.Swing)
	for index, feet in standingFeet do
		if ((feet - landing) * FLAT_XZ).Magnitude > landRadius then continue end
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

local function floorCast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction, sightParams)
end

-- The pad a lob's dummies are widened by, for lobCast.
local lobPad = 0

-- What a die's throw meets (DiceCore.TCast): the range's walls and floor.
local function diceCast(origin: Vector3, direction: Vector3): RaycastResult?
	local hit = sightCast(origin, direction, sightParams)
	return hit
end

-- What a cast meets (GuitarCore.TCast): the range's walls and floor, and how far.
local function guitarCast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction, sightParams)
end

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

-- The bolt of `gun` (as its holder holds it) that stopped in dummy `struck` jumps on through the standing dummies
-- (TGun.Chain), as the match's WeaponService picks and times it; every client is told the order (Weapons.Chained, the
-- dummies' indices as ids).
local function startChain(gun: TData.TGun, struck: number, damage: number, instanceId: number, isCrit: boolean)
	local start = standingFeet[struck]
	local chain = gun.Chain
	if not start or not chain then return end

	table.clear(chainPositions)
	table.clear(chainDummies)
	local count = 0
	for index, feet in standingFeet do
		if index == struck then continue end
		count += 1
		chainPositions[count] = feet
		chainDummies[count] = index
	end

	local jumps = GunsCore.ChainOrder(start, chainPositions, chain.Jumps, chain.Radius, chainOrder)
	if jumps == 0 then return end

	local ids = table.create(jumps + 1)
	ids[1] = struck
	local now = os.clock()
	for hop = 1, jumps do
		local dummy = chainDummies[chainOrder[hop]]
		ids[hop + 1] = dummy
		chainHops[#chainHops + 1] = {
			Dummy = dummy,
			Damage = damage,
			InstanceId = instanceId,
			At = now + hop * GunsTune.CHAIN_HOP_SECONDS,
			IsCrit = isCrit,
			Gun = gun,
		}
	end
	ServerNetworkWeapons.Chained.FireAll(instanceId, ids)
end

-- Thunder strikes come down: every standing dummy within the radius across the floor takes its blow.
local function stepStrikes(now: number)
	for index = #strikes, 1, -1 do
		local struck = strikes[index]
		if now < struck.LandAt then continue end
		strikes[index] = strikes[#strikes]
		strikes[#strikes] = nil
		gatherBodies(Workspace:GetServerTimeNow(), now)
		addSplash(struck.At, struck.Radius, struck.Damage, nil)
		payOut(struck.InstanceId, now, struck.IsCrit, struck.Gun)
	end
end

-- A chain's jumps come due: each dummy still standing takes its blow.
local function stepChains(now: number)
	for index = #chainHops, 1, -1 do
		local hop = chainHops[index]
		if now < hop.At then continue end
		chainHops[index] = chainHops[#chainHops]
		chainHops[#chainHops] = nil
		if not isStanding(hop.Dummy, now) then continue end
		hitDamage[hop.Dummy] = hop.Damage
		payOut(hop.InstanceId, now, hop.IsCrit, hop.Gun)
	end
end

-- Plans `skulls` from `from` round `aim` over the standing dummies (gatherBodies first), lays their bites from `now`,
-- and tells every client, as the match's Skulls does.
local function huntDummies(
	instanceId: number,
	gun: TData.TGun,
	count: number,
	from: Vector3,
	aim: Vector3,
	skulls: number,
	lead: number,
	now: number,
	damage: number,
	isCrit: boolean,
	isSwarm: boolean
)
	table.clear(skullPrey)
	local coming: { [number]: number } = {}
	for _, bite in rangeSkullBites do
		coming[bite.Dummy] = (coming[bite.Dummy] or 0) + bite.Damage
	end
	for index, feet in standingFeet do
		skullPrey[#skullPrey + 1] = {
			Id = index,
			At = feet + Vector3.yAxis * dummies[index].Aim.x,
			IsBoss = false,
			Left = healths[index] - (coming[index] or 0),
		}
	end
	SkullStaffCore.Plan(skullPrey, from, aim, skulls, lead, damage, gun, skullHunts)
	for _, hunt in skullHunts do
		for bite, dummy in hunt.Ids do
			local beat = hunt.Beats[bite]
			rangeSkullBites[#rangeSkullBites + 1] =
				{ InstanceId = instanceId, Gun = gun, Dummy = dummy, Damage = damage, IsCrit = isCrit, At = now + beat }
			-- Sent as the match sends it: thousandths of a second (Weapons.Skulled).
			hunt.Beats[bite] = math.clamp(math.round(beat * 1000), 0, 65535)
		end
	end
	ServerNetworkWeapons.Skulled.FireAll(instanceId, count, from, isSwarm, skullHunts)
end

-- The Skull Staff's bites that are due, each on its dummy if it stands, and each Death's Head's frame: the dummies it
-- closes its jaws on are chomped, and where it stops it bursts into its swarm.
local function stepSkulls(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeHeads, 1, -1 do
		local head = rangeHeads[index]
		local age = now - head.CastAt
		local at, along = SkullStaffCore.HeadAt(head.Start, head.Way, head.Reach, age)
		if age >= SkullStaffCore.Tune.HEAD_RELEASE then
			table.clear(skullChomped)
			for dummy, feet in standingFeet do
				if head.Chomped[dummy] then continue end
				if not SkullStaffCore.InJaws(at, feet, dummies[dummy].Aim.z, head.Gun) then continue end
				head.Chomped[dummy] = true
				skullChomped[#skullChomped + 1] = dummy
				hitDamage[dummy] = head.Damage * SkullStaffCore.Tune.HEAD_SHARE
			end
			if #skullChomped > 0 then
				ServerNetworkWeapons.Chomped.FireAll(head.InstanceId, head.Count, skullChomped)
				payOut(head.InstanceId, now, head.IsCrit, head.Gun)
			end
		end
		if along < head.Reach then continue end
		rangeHeads[index] = rangeHeads[#rangeHeads]
		rangeHeads[#rangeHeads] = nil
		gatherBodies(Workspace:GetServerTimeNow(), now)
		huntDummies(
			head.InstanceId,
			head.Gun,
			head.Count,
			at,
			at,
			SkullStaffCore.Tune.SWARM,
			SkullStaffCore.Tune.FAN_SECONDS,
			now,
			head.Damage,
			head.IsCrit,
			true
		)
	end

	for index = #rangeSkullBites, 1, -1 do
		local bite = rangeSkullBites[index]
		if now < bite.At then continue end
		rangeSkullBites[index] = rangeSkullBites[#rangeSkullBites]
		rangeSkullBites[#rangeSkullBites] = nil
		-- Asked now, not off the step's gathered list: a bite before it this frame may have downed it.
		if not isStanding(bite.Dummy, now) then continue end
		hitDamage[bite.Dummy] = bite.Damage
		payOut(bite.InstanceId, now, bite.IsCrit, bite.Gun)
	end
end

local function shoot(
	player: Player,
	entry: TArmed,
	origin: Vector3,
	direction: Vector3,
	aimDistance: number,
	instanceId: number,
	isFocused: boolean,
	isTimed: boolean
)
	-- As the shooter holds it, their worn pieces' passives on it, as every client draws it (PassivesCore.Shape), from the
	-- shot's own record (a Potion Flask's throw is its potion's kind: FlaskCore.ShotRecord).
	local gun = PassivesCore.Shape(FlaskCore.ShotRecord(entry.Gun, entry.ShotCount, instanceId), function(name)
		return EquipmentService.StatOf(player, name) + Empower.Stat(player, name)
	end)
	local profile = DatabaseService.Get(player)
	local level = (if profile then LoadoutCore.LevelOf(profile.Loadout.Owned, entry.Gun) else nil) or 1
	local pellets = math.min(gun.Pellets, GunsTune.MAX_PELLETS)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local pelletDamage = LoadoutCore.Damage(gun, level)
		/ gun.Pellets
		* (if isCrit then GunsCore.CritMultiplier(gun) else 1)
	local pad = gun.HitRadius + GunsTune.LAG_PAD
	local splashRadius = gun.SplashRadius
	local pierce = gun.Pierce or 0
	local pierceKeep = gun.PierceKeep or 1
	local now = os.clock()
	local serverTime = Workspace:GetServerTimeNow() - player:GetNetworkPing()
	gatherBodies(serverTime, now)
	if gun.Spell == "Beat" then
		local radius, damage =
			BoomboxCore.Ring(entry.ShotCount, gun.SplashRadius or 0, LoadoutCore.Damage(gun, level), gun)
		local humanoid = World:get(entry.CharacterEntity, Components.Humanoid)
		local root = World:get(entry.CharacterEntity, Components.HumanoidRootPart)
		if not humanoid or not root then return end
		rangeRings[#rangeRings + 1] = {
			InstanceId = instanceId,
			Gun = gun,
			At = root.Position - Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight),
			Radius = radius,
			Damage = damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			BeatAt = now,
			IsCrit = isCrit,
			Struck = {},
		}
		return
	end
	if gun.Spell == "Drum" then
		local root = World:get(entry.CharacterEntity, Components.HumanoidRootPart)
		local shaped = table.clone(gun)
		shaped.Damage = LoadoutCore.Damage(gun, level)
		local look = if root then root.CFrame.LookVector else -Vector3.zAxis
		local aimPoint = origin + direction * aimDistance
		-- They rest a beat after the skull.
		local waits = DrumCore.Take(entry, gun, isFocused, now, gun.FireInterval, Tune.RATE_TOLERANCE)
		entry.NextShotAt = now + waits * Tune.RATE_TOLERANCE
		rangeDrums.Cast(instanceId, shaped, origin, aimPoint, look, entry.ShotCount, isCrit)
		return
	end
	if gun.Spell == "Strum" then
		local root = World:get(entry.CharacterEntity, Components.HumanoidRootPart)
		local feet = origin - Vector3.yAxis * (3 + GunsTune.EYE_HEIGHT)
		local way = GuitarCore.Way(
			origin,
			origin + direction * aimDistance,
			if root then root.CFrame.LookVector else -Vector3.zAxis
		)
		rangeWaves[#rangeWaves + 1] = {
			InstanceId = instanceId,
			Gun = gun,
			At = feet,
			Way = way,
			Damage = LoadoutCore.Damage(gun, level) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			StrumAt = now,
			IsCrit = isCrit,
			Struck = {},
			IsPyro = GuitarCore.IsPyro(entry.ShotCount, gun),
			Burnt = {},
		}
		return
	end
	if gun.Spell == "Frog" then
		local aimPoint = origin + direction * aimDistance
		-- The shooter's level and the crit on every blow.
		local damageScale = LoadoutCore.Damage(gun, level)
			/ gun.Damage
			* (if isCrit then GunsCore.CritMultiplier(gun) else 1)
		gatherBodies(Workspace:GetServerTimeNow(), now)
		local coming: { [number]: number } = {}
		for _, frog in rangeFrogs do
			for landingIndex = frog.Next, #frog.Landings do
				local dummy = frog.Landings[landingIndex].Dummy
				if dummy > 0 then coming[dummy] = (coming[dummy] or 0) + frog.Squash end
			end
		end
		table.clear(frogPrey)
		for index, feet in standingFeet do
			local aim = dummies[index].Aim
			frogPrey[#frogPrey + 1] = {
				Id = index,
				At = feet,
				Height = aim.y,
				Radius = aim.z,
				IsBoss = false,
				Left = healths[index] - (coming[index] or 0),
			}
		end
		FrogCore.Plan(frogPrey, origin, aimPoint, entry.ShotCount, gun, frogFloorAt, frogPlan, damageScale)
		local radius, squash, splash = FrogCore.Splash(gun, frogPlan.IsBull)
		squash *= damageScale
		splash *= damageScale
		local landings = {}
		local sent = {}
		for index, landing in frogPlan.Landings do
			landings[index] = { Dummy = landing.Id, At = landing.At, DueAt = now + landing.Beat }
			-- Sent as the match sends it: thousandths of a second (Weapons.Frogged).
			sent[index] =
				{ Id = landing.Id, At = landing.At, Beat = math.clamp(math.round(landing.Beat * 1000), 0, 65535) }
		end
		rangeFrogs[#rangeFrogs + 1] = {
			InstanceId = instanceId,
			Gun = gun,
			Squash = squash,
			Splash = splash,
			Radius = radius,
			IsCrit = isCrit,
			IsBull = frogPlan.IsBull,
			Landings = landings,
			Next = 1,
		}
		ServerNetworkWeapons.Frogged.FireAll(
			instanceId,
			entry.ShotCount,
			frogPlan.Start,
			sent,
			frogPlan.PlopAt,
			math.clamp(math.round(frogPlan.PlopBeat * 1000), 0, 65535)
		)
		return
	end
	if gun.Spell == "Shark" then
		local aimPoint = origin + direction * aimDistance
		rangeSharks[#rangeSharks + 1] = {
			InstanceId = instanceId,
			Gun = gun,
			Run = SharkCore.Run(gun, origin, aimPoint, entry.ShotCount, diceCast),
			CastAt = now,
			Flown = 0,
			Passed = {},
			Damage = LoadoutCore.Damage(gun, level) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			IsCrit = isCrit,
		}
		ServerNetworkWeapons.Sharked.FireAll(instanceId, entry.ShotCount, origin, aimPoint)
		return
	end
	if gun.Spell == "Boulder" then
		-- As the match's Spells/Boulder: through the first few dummies on its line, bursting in the next or on the hall.
		local damage, radius, width = BoulderCore.Blow(
			entry.ShotCount,
			isTimed,
			LoadoutCore.Damage(gun, level) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			gun.SplashRadius or 0,
			gun.HitRadius
		)
		local wall, wallDistance = sightCast(origin, direction * gun.Range, sightParams)
		local met = GunsCore.CastBodiesAll(
			bodies,
			origin,
			direction,
			wallDistance,
			width + GunsTune.LAG_PAD,
			castIndices,
			castDistances
		)
		local ploughed, burstIn = BoulderCore.Stops(entry.ShotCount, met, function()
			return false
		end)
		local speed = BoulderCore.Speed(entry.ShotCount, gun.ProjectileSpeed or 1)
		local through: { number } = {}
		for k = 1, ploughed do
			local dummy = bodyDummies[castIndices[k]]
			if table.find(through, dummy) then continue end
			through[#through + 1] = dummy
			projectiles[#projectiles + 1] = {
				InstanceId = instanceId,
				Gun = gun,
				At = origin + direction * castDistances[k],
				Body = dummy,
				Damage = damage,
				LandAt = now + BoulderCore.Seconds(speed, castDistances[k]),
				IsCrit = isCrit,
				IsPlough = true,
			}
		end
		local reach = if burstIn > 0 then castDistances[burstIn] else wallDistance
		projectiles[#projectiles + 1] = {
			InstanceId = instanceId,
			Gun = gun,
			At = origin + direction * reach,
			Body = if burstIn > 0 then bodyDummies[castIndices[burstIn]] else 0,
			Damage = damage,
			IsOnArena = burstIn == 0 and wall ~= nil,
			LandAt = now + BoulderCore.Seconds(speed, reach),
			IsCrit = isCrit,
			Radius = radius,
		}
		return
	end
	if gun.Spell == "Harpoon" then
		-- One out at a time, as the match's (HarpoonCore.HomeAfter).
		if now < (harpoonHomeAt[instanceId] or 0) - HarpoonCore.Tune.EARLY then return end
		local way, stop = HarpoonCore.Line(origin, origin + direction * aimDistance, gun.Range, guitarCast)
		local hitCount = GunsCore.CastBodiesAll(
			bodies,
			origin,
			way,
			stop,
			gun.HitRadius + HarpoonCore.Tune.PAD,
			castIndices,
			castDistances
		)
		local onLine, alongs = table.create(hitCount), table.create(hitCount)
		for hit = 1, hitCount do
			local dummy = bodyDummies[castIndices[hit]]
			if table.find(onLine, dummy) then continue end
			onLine[#onLine + 1] = dummy
			alongs[#alongs + 1] = castDistances[hit]
		end
		rangeHarpoons[#rangeHarpoons + 1] = {
			InstanceId = instanceId,
			Gun = gun,
			Origin = origin,
			Way = way,
			Stop = stop,
			CastAt = now,
			Dummies = onLine,
			Alongs = alongs,
			Next = 1,
			First = alongs[1],
			Damage = LoadoutCore.Damage(gun, level) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			IsCrit = isCrit,
			Carried = 0,
		}
		harpoonHomeAt[instanceId] = now + HarpoonCore.HomeAfter(stop, alongs[1], HarpoonCore.Speed(gun))
		ServerNetworkWeapons.Harpooned.FireAll(instanceId, entry.ShotCount, origin, way, stop, onLine, alongs)
		return
	end
	if gun.Spell == "Skulls" then
		local damage = LoadoutCore.Damage(gun, level) * (if isCrit then GunsCore.CritMultiplier(gun) else 1)
		local aimPoint = origin + direction * aimDistance
		local tune = SkullStaffCore.Tune
		if not SkullStaffCore.IsHead(entry.ShotCount, gun) then
			huntDummies(
				instanceId,
				gun,
				entry.ShotCount,
				origin,
				aimPoint,
				tune.SKULLS,
				tune.RELEASE + tune.FAN_SECONDS,
				now,
				damage,
				isCrit,
				false
			)
			return
		end
		local root = World:get(entry.CharacterEntity, Components.HumanoidRootPart)
		local start, way, reach = SkullStaffCore.HeadLine(
			origin,
			aimPoint,
			if root then root.CFrame.LookVector else -Vector3.zAxis,
			function(from: Vector3, toward: Vector3): number
				local _, distance = guitarCast(from, toward)
				return distance
			end
		)
		rangeHeads[#rangeHeads + 1] = {
			InstanceId = instanceId,
			Gun = gun,
			Count = entry.ShotCount,
			Start = start,
			Way = way,
			Reach = reach,
			CastAt = now,
			Damage = damage,
			IsCrit = isCrit,
			Chomped = {},
		}
		ServerNetworkWeapons.DeathsHead.FireAll(instanceId, entry.ShotCount, start, way, reach)
		return
	end
	if gun.Spell == "Crack" then
		local root = World:get(entry.CharacterEntity, Components.HumanoidRootPart)
		local feet = origin - Vector3.yAxis * (3 + GunsTune.EYE_HEIGHT)
		local way = WhipCore.Way(
			origin,
			origin + direction * aimDistance,
			if root then root.CFrame.LookVector else -Vector3.zAxis
		)
		rangeCracks[#rangeCracks + 1] = {
			InstanceId = instanceId,
			Gun = gun,
			Feet = feet,
			Way = way,
			Reach = WhipCore.Reach(feet, way, origin + direction * aimDistance, guitarCast),
			Damage = LoadoutCore.Damage(gun, level) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			CrackAt = now + WhipCore.Tune.CRACK_AFTER,
			IsCrit = isCrit,
		}
		return
	end
	if gun.Spell == "Chop" then
		local root = World:get(entry.CharacterEntity, Components.HumanoidRootPart)
		local kind = AxeCore.Kind(entry.ShotCount, gun)
		rangeChops[#rangeChops + 1] = {
			InstanceId = instanceId,
			Caster = entry.CharacterEntity,
			IsLanded = kind ~= "Slam",
			Gun = gun,
			Kind = kind,
			Feet = origin - Vector3.yAxis * (3 + GunsTune.EYE_HEIGHT),
			Way = AxeCore.Way(
				origin,
				origin + direction * aimDistance,
				if root then root.CFrame.LookVector else -Vector3.zAxis
			),
			Damage = LoadoutCore.Damage(gun, level)
				* (if kind == "Slam" then AxeCore.Tune.SLAM_SCALE else 1)
				* (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			CastAt = now,
			IsCrit = isCrit,
			Struck = {},
		}
		return
	end
	if gun.Spell == "Special" then
		local shaped = table.clone(gun)
		shaped.Damage = LoadoutCore.Damage(gun, level)
		local aimPoint = origin + direction * aimDistance
		rangeSpecials.Cast(entry.CharacterEntity, instanceId, shaped, aimPoint, entry.ShotCount, isFocused, now)
		return
	end
	if gun.Spell == "Blob" then
		local shaped = table.clone(gun)
		shaped.Damage = LoadoutCore.Damage(gun, level)
		rangeBlaster.Cast(instanceId, shaped, origin, origin + direction * aimDistance, entry.ShotCount)
		return
	end
	if gun.Spell == "Hands" then
		local shaped = table.clone(gun)
		shaped.Damage = LoadoutCore.Damage(gun, level)
		local aimPoint = origin + direction * aimDistance
		rangeHands.Cast(instanceId, shaped, origin, aimPoint, entry.ShotCount, isCrit, guitarCast)
		return
	end
	if gun.Spell == "Swing" then
		local root = World:get(entry.CharacterEntity, Components.HumanoidRootPart)
		rangeSwings[#rangeSwings + 1] = {
			InstanceId = instanceId,
			Caster = entry.CharacterEntity,
			IsLanded = false,
			Gun = gun,
			Kind = MeleeCore.Kind(entry.ShotCount),
			Feet = origin - Vector3.yAxis * (GunsTune.EYE_HEIGHT + MeleeCore.Tune.FEET_UNDER_ROOT),
			Way = MeleeCore.Way(
				origin,
				origin + direction * aimDistance,
				if root then root.CFrame.LookVector else -Vector3.zAxis
			),
			Damage = LoadoutCore.Damage(gun, level) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			CastAt = now,
			IsCrit = isCrit,
			Struck = {},
		}
		return
	end
	if gun.Spell == "Dice" then
		local aimPoint = origin + direction * aimDistance
		local seed = DiceCore.Seed(entry.ShotCount, instanceId)
		local throw = DiceCore.Throw(gun.Range, origin, aimPoint, seed, entry.ShotCount, diceCast, gun)
		local rolledThrough = table.create(#throw.Dice)
		for dieIndex = 1, #throw.Dice do
			rolledThrough[dieIndex] = {}
		end
		rangeThrows[#rangeThrows + 1] = {
			InstanceId = instanceId,
			Throw = throw,
			ThrownAt = now,
			Damage = LoadoutCore.Damage(gun, level) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
			IsCrit = isCrit,
			Struck = rolledThrough,
			Blown = table.create(#throw.Dice, false),
			IsGiantDone = false,
		}
		return
	end
	if gun.Spell == "Smack" then
		local swing = {
			Gun = gun,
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
	-- The dummy the last pellet stopped in (a chain jumps on from it), and where it stopped (a strike lands there).
	local lastStop = nil
	local lastEnd = origin + direction * math.min(aimDistance, gun.Range)
	for pellet = 1, pellets do
		local unit = pelletDirections[pellet]
		-- A lob comes down on the aim and is dealt where its way ends, when it gets there.
		if gun.Lob then
			lobPad = pad
			local path = GunsCore.Lob(gun, origin, origin + unit * aimDistance, lobCast)
			-- A flask leaves the hand a moment after the throw (FlaskCore RELEASE), as the match's.
			local isFlask = gun.Spell == "Flask"
			projectiles[#projectiles + 1] = {
				InstanceId = instanceId,
				Gun = gun,
				At = path.At,
				Body = if path.Body > 0 then bodyDummies[path.Body] else 0,
				Damage = pelletDamage,
				LandAt = now + path.Seconds + (if isFlask then FlaskCore.Tune.RELEASE else 0),
				IsCrit = isCrit,
				Floor = if isFlask then FlaskCore.Floor(path, floorCast) else nil,
				Throw = if isFlask then FlaskCore.Throw(gun, entry.ShotCount, instanceId) else nil,
			}
			continue
		end
		local wall, wallDistance = sightCast(origin, unit * gun.Range, sightParams)
		local body, distance = GunsCore.CastBodies(bodies, origin, unit, wallDistance, pad, -1)
		if projectileSpeed then
			local reach = if body > 0 then distance else wallDistance
			local stick = gun.Stick
			projectiles[#projectiles + 1] = {
				InstanceId = instanceId,
				Gun = gun,
				At = origin + unit * reach,
				Body = if body > 0 then bodyDummies[body] else 0,
				Damage = pelletDamage,
				Blow = if stick then stick.Damage * pelletDamage / gun.Damage * gun.Pellets else nil,
				IsOnArena = body == 0 and wall ~= nil,
				-- A fireball leaves the palm a moment after the cast (FireballCore RELEASE), as the match's.
				LandAt = if gun.Spell == "Fireball"
					then now + FireballCore.Seconds(projectileSpeed, reach)
					else now + reach / projectileSpeed,
				IsCrit = isCrit,
			}
			continue
		end
		local stoppedIn = nil
		local piercesLeft = pierce
		-- A beam goes on weaker past every dummy (TGun.PierceKeep), as WeaponService's shot.
		local dealt = pelletDamage
		while body > 0 do
			local index = bodyDummies[body]
			hitDamage[index] = (hitDamage[index] or 0) + dealt
			if piercesLeft == 0 then
				stoppedIn = index
				break
			end
			piercesLeft -= 1
			dealt *= pierceKeep
			body, distance = GunsCore.CastBodies(bodies, origin, unit, wallDistance, pad, distance)
		end

		if splashRadius and (stoppedIn or wall) then
			addSplash(origin + unit * distance, splashRadius, pelletDamage * GunsTune.SPLASH_SHARE, stoppedIn)
		end
		lastStop = stoppedIn
		lastEnd = origin + unit * (if stoppedIn then distance else wallDistance)
	end

	if projectileSpeed then return end
	local chain = gun.Chain
	if chain and lastStop then startChain(gun, lastStop, pelletDamage * chain.Share, instanceId, isCrit) end
	local strike = gun.Strike
	if strike and GunsCore.IsStrike(gun, entry.ShotCount) then
		local floor = sightCast(lastEnd + Vector3.yAxis * 6, -Vector3.yAxis * 46, sightParams)
		strikes[#strikes + 1] = {
			At = if floor then floor.Position else lastEnd,
			Radius = strike.Radius,
			Damage = pelletDamage * strike.Share,
			InstanceId = instanceId,
			LandAt = now + strike.Delay,
			IsCrit = isCrit,
			Gun = gun,
		}
	end
	payOut(instanceId, now, isCrit, gun)
end

-- A Potion Flask breaks (WeaponService's Spells/Flask): every dummy standing round the floor under it takes its
-- damage and its potion's marks, and its puddle lies there.
local function breakFlask(projectile: TProjectile, now: number)
	local gun = projectile.Gun
	local throw = projectile.Throw :: FlaskCore.TThrow
	local center = projectile.Floor or projectile.At
	-- The range's damage is the gun's level's; the big potion's is that many times it.
	local damage = projectile.Damage * throw.Damage / gun.Damage
	for index, feet in standingFeet do
		if FlaskCore.Stands(center, throw.Splash, feet) then hitDamage[index] = damage end
	end
	payOut(projectile.InstanceId, now, projectile.IsCrit, FlaskCore.Marked(gun, throw.Marks))

	local floor = projectile.Floor
	local puddle = throw.Puddle
	if not puddle or not floor then return end
	if #rangePuddles == 0 then nextPuddleTickAt = now + FlaskCore.Tune.TICK end
	rangePuddles[#rangePuddles + 1] = {
		InstanceId = projectile.InstanceId,
		Center = floor,
		Stats = puddle,
		EndAt = now + puddle.Seconds,
		Marked = FlaskCore.Marked(gun, throw.PuddleMarks, true),
		Blow = throw.PuddleBlow,
		Ticks = 0,
	}
end

-- A bolt that sticks gets there (WeaponService's stickBolt): the dummy it stopped in takes its hit and the bolt joins the
-- shooter's stack in it, or it sticks alone in the hall.
local function stickBolt(projectile: TProjectile, stick: TData.TGunStick, now: number)
	local dummy = projectile.Body
	local feet = standingFeet[dummy]
	if not feet then
		if not projectile.IsOnArena then return end
		rangeStuck[#rangeStuck + 1] = {
			InstanceId = projectile.InstanceId,
			Gun = projectile.Gun,
			Dummy = 0,
			At = projectile.At,
			Bolts = 1,
			Blow = projectile.Blow or 0,
			IsCrit = projectile.IsCrit,
			BlowAt = CrossbowCore.BlowAt(stick, now),
		}
		return
	end

	hitDamage[dummy] = projectile.Damage
	payOut(projectile.InstanceId, now, projectile.IsCrit, projectile.Gun)
	local stacks = stacksOf[projectile.InstanceId]
	if not stacks then
		stacks = {}
		stacksOf[projectile.InstanceId] = stacks
	end
	local stack = stacks[dummy]
	if stack then
		stack.Bolts += 1
		stack.Blow += projectile.Blow or 0
		stack.IsCrit = stack.IsCrit or projectile.IsCrit
		return
	end
	stack = {
		InstanceId = projectile.InstanceId,
		Gun = projectile.Gun,
		Dummy = dummy,
		At = feet,
		Bolts = 1,
		Blow = projectile.Blow or 0,
		IsCrit = projectile.IsCrit,
		BlowAt = CrossbowCore.BlowAt(stick, now),
	}
	stacks[dummy] = stack
	rangeStuck[#rangeStuck + 1] = stack
end

-- Each stack blows on its fuse (WeaponService's blowStack): where its dummy stands, or where its bolt went in when the
-- dummy is down (a dummy only sways, so where it stands is read at the blow alone).
local function stepStuck(now: number)
	local isDue = false
	for _, stack in rangeStuck do
		if now >= stack.BlowAt then
			isDue = true
			break
		end
	end
	if not isDue then return end

	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeStuck, 1, -1 do
		local stack = rangeStuck[index]
		if now < stack.BlowAt then continue end
		local feet = standingFeet[stack.Dummy]
		if feet then stack.At = feet end
		rangeStuck[index] = rangeStuck[#rangeStuck]
		rangeStuck[#rangeStuck] = nil
		local stacks = stacksOf[stack.InstanceId]
		if stacks then stacks[stack.Dummy] = nil end

		local radius = CrossbowCore.Radius(stack.Gun.Stick :: TData.TGunStick, stack.Bolts)
		if feet then hitDamage[stack.Dummy] = stack.Blow end
		addSplash(stack.At, radius, stack.Blow * GunsTune.SPLASH_SHARE, stack.Dummy)
		payOut(stack.InstanceId, now, stack.IsCrit, stack.Gun)
	end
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
		if projectile.Gun.Spell == "Flask" then
			breakFlask(projectile, now)
			continue
		end
		local stick = projectile.Gun.Stick
		if stick then
			stickBolt(projectile, stick, now)
			continue
		end
		local struck = projectile.Body
		local struckFeet = standingFeet[struck]
		-- No blast (the Flare Gun's, or a Boulder's rock going through a dummy): the dummy it stopped in takes it, and
		-- its burn (payOut).
		if not projectile.Gun.SplashRadius or projectile.IsPlough then
			if struckFeet then hitDamage[struck] = projectile.Damage end
			payOut(projectile.InstanceId, now, projectile.IsCrit, projectile.Gun)
			continue
		end
		local radius = projectile.Radius or projectile.Gun.SplashRadius or 0
		if struckFeet and ((projectile.At - struckFeet) * FLAT_XZ).Magnitude <= radius then
			hitDamage[struck] = projectile.Damage
		end
		addSplash(projectile.At, radius, projectile.Damage * GunsTune.SPLASH_SHARE, struck)
		payOut(projectile.InstanceId, now, projectile.IsCrit, projectile.Gun)
	end
end

-- One beat of every puddle: each standing dummy in one takes its tick once, from the first that has it.
local function stepPuddles(now: number)
	if now < nextPuddleTickAt then return end
	nextPuddleTickAt = math.max(nextPuddleTickAt + FlaskCore.Tune.TICK, now)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	table.clear(puddleDealt)
	for index = #rangePuddles, 1, -1 do
		local puddle = rangePuddles[index]
		if now >= puddle.EndAt then
			rangePuddles[index] = rangePuddles[#rangePuddles]
			rangePuddles[#rangePuddles] = nil
			continue
		end
		local stats = puddle.Stats
		for dummy, feet in standingFeet do
			if not puddleDealt[dummy] and FlaskCore.Stands(puddle.Center, stats.Radius, feet) then
				puddleDealt[dummy] = true
				hitDamage[dummy] = stats.Damage
			end
		end
		puddle.Ticks += 1
		if (puddle.Ticks - 1) % FlaskCore.Tune.MARK_EVERY == 0 then
			payOut(puddle.InstanceId, now, false, puddle.Marked, puddle.Blow)
		else
			payOut(puddle.InstanceId, now, false)
		end
	end
end

-- Dummy blows of `share` of `thrown`'s damage in the square drawn `reach` round `at` (DiceCore.InBlow).
local function addDiceBlow(thrown: TRangeThrow, at: Vector3, reach: number, share: number)
	local way = thrown.Throw.Way
	for dummy, feet in standingFeet do
		if not DiceCore.InBlow(at, reach, way, feet) then continue end
		hitDamage[dummy] = (hitDamage[dummy] or 0) + thrown.Damage * share
	end
end

-- Each throw's dice rolling through the standing dummies and blowing on their beats, as the match's Dice deals them.
local function stepThrows(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	local tune = DiceCore.Tune
	for index = #rangeThrows, 1, -1 do
		local thrown = rangeThrows[index]
		local t = now - thrown.ThrownAt
		local throw = thrown.Throw
		for dieIndex, die in throw.Dice do
			local struck = thrown.Struck[dieIndex]
			if t >= die.LandAt and t <= die.StopAt + 0.05 then
				local at = DiceCore.Along(die, DiceCore.Rolled(die, t))
				local contact = DiceCore.Contact(throw.Gun)
				for dummy, feet in standingFeet do
					if struck[dummy] or not DiceCore.Within(at, contact, feet) then continue end
					struck[dummy] = true
					hitDamage[dummy] = (hitDamage[dummy] or 0) + thrown.Damage * tune.ROLL_SHARE
				end
			end
			if throw.IsFused[dieIndex] or thrown.Blown[dieIndex] or t < die.BlowAt then continue end
			thrown.Blown[dieIndex] = true
			local radius, share = DiceCore.Blow(die.Face, throw.Gun)
			addDiceBlow(thrown, die.Stop, radius, share)
		end
		if throw.IsDouble and not thrown.IsGiantDone and t >= throw.GiantAt then
			thrown.IsGiantDone = true
			local radius, share = DiceCore.Giant(throw.GiantFace, #throw.Fused, throw.Gun)
			addDiceBlow(thrown, throw.Giant, radius, share)
		end
		local isDone = thrown.IsGiantDone or not throw.IsDouble
		for dieIndex in throw.Dice do
			if not throw.IsFused[dieIndex] and not thrown.Blown[dieIndex] then isDone = false end
		end
		if next(hitDamage) then payOut(thrown.InstanceId, now, thrown.IsCrit, thrown.Throw.Gun) end
		if not isDone then continue end
		rangeThrows[index] = rangeThrows[#rangeThrows]
		rangeThrows[#rangeThrows] = nil
	end
end

-- Each beat's front a step further out: every standing dummy it reaches takes the blow once.
local function stepRings(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeRings, 1, -1 do
		local ring = rangeRings[index]
		local front = BoomboxCore.HitFront(now - ring.BeatAt, ring.Radius)
		for dummy, feet in standingFeet do
			if ring.Struck[dummy] or math.abs(feet.Y - ring.At.Y) > BoomboxCore.Tune.HEIGHT then continue end
			if ((feet - ring.At) * FLAT_XZ).Magnitude > front then continue end
			ring.Struck[dummy] = true
			hitDamage[dummy] = ring.Damage
		end
		if next(hitDamage) then payOut(ring.InstanceId, now, ring.IsCrit, ring.Gun) end
		if front < ring.Radius + BoomboxCore.Tune.GRACE then continue end
		rangeRings[index] = rangeRings[#rangeRings]
		rangeRings[#rangeRings] = nil
	end
end

-- Each strum's wave a step further out (every standing dummy in its cone it reaches takes the strum once), and its
-- pyro's arc of fire behind it (FIRE_SCALE of the strum, once).
local function stepWaves(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeWaves, 1, -1 do
		local wave = rangeWaves[index]
		local reach = GuitarCore.Reach(wave.Gun) + GuitarCore.Tune.GRACE
		local age = now - wave.StrumAt
		local front = GuitarCore.HitFront(age, wave.Gun)
		local fire = if wave.IsPyro then GuitarCore.FireHitFront(age, wave.Gun) else 0
		for dummy, feet in standingFeet do
			if math.abs(feet.Y - wave.At.Y) > GuitarCore.Tune.HEIGHT then continue end
			local offset = feet - wave.At
			local radius = dummies[dummy].Aim.z
			if
				not wave.Struck[dummy] and GuitarCore.InCone(offset.X, offset.Z, radius, wave.Way.X, wave.Way.Z, front)
			then
				wave.Struck[dummy] = true
				hitDamage[dummy] = wave.Damage
			end
			if
				fire > 0
				and not wave.Burnt[dummy]
				and GuitarCore.InCone(offset.X, offset.Z, radius, wave.Way.X, wave.Way.Z, fire)
			then
				wave.Burnt[dummy] = true
				hitDamage[dummy] = (hitDamage[dummy] or 0) + wave.Damage * GuitarCore.Tune.FIRE_SCALE
			end
		end
		if next(hitDamage) then payOut(wave.InstanceId, now, wave.IsCrit, wave.Gun) end
		if front < reach or (wave.IsPyro and fire < reach) then continue end
		rangeWaves[index] = rangeWaves[#rangeWaves]
		rangeWaves[#rangeWaves] = nil
	end
end

-- Each crack breaking: the dummies at its sweet spot take its blow, those its lash crossed LINE_SHARE of it.
local function stepCracks(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeCracks, 1, -1 do
		local crack = rangeCracks[index]
		if now < crack.CrackAt then continue end
		rangeCracks[index] = rangeCracks[#rangeCracks]
		rangeCracks[#rangeCracks] = nil
		local feet, way = crack.Feet, crack.Way
		for dummy, at in standingFeet do
			if math.abs(at.Y - feet.Y) > WhipCore.Tune.HEIGHT then continue end
			local offset = at - feet
			local place = WhipCore.Place(offset.X, offset.Z, dummies[dummy].Aim.z, way.X, way.Z, crack.Reach, crack.Gun)
			if place ~= "None" then hitDamage[dummy] = crack.Damage * WhipCore.Share(place, crack.Reach) end
		end
		if next(hitDamage) then payOut(crack.InstanceId, now, crack.IsCrit, crack.Gun) end
	end
end

-- Each harpoon's flight: the standing dummies its tip has reached take its blow (the first Most of them it would carry,
-- were they not on stands, counted), and at its stop the slam lands on every standing dummy round the floor under it,
-- knocking flat the ones it leaves standing.
local function stepHarpoons(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeHarpoons, 1, -1 do
		local harpoon = rangeHarpoons[index]
		local gun = harpoon.Gun
		local tip = HarpoonCore.TipAt(now - harpoon.CastAt, harpoon.First, HarpoonCore.Speed(gun), harpoon.Stop)
		local most = HarpoonCore.Most(gun)
		while harpoon.Next <= #harpoon.Dummies and harpoon.Alongs[harpoon.Next] <= tip do
			local dummy = harpoon.Dummies[harpoon.Next]
			harpoon.Next += 1
			if not standingFeet[dummy] then continue end
			hitDamage[dummy] = harpoon.Damage
			if healths[dummy] > harpoon.Damage and harpoon.Carried < most then
				harpoon.Carried += 1
			end
		end
		if next(hitDamage) then payOut(harpoon.InstanceId, now, harpoon.IsCrit, harpoon.Gun) end
		if tip < harpoon.Stop then continue end

		rangeHarpoons[index] = rangeHarpoons[#rangeHarpoons]
		rangeHarpoons[#rangeHarpoons] = nil
		local at = harpoon.Origin + harpoon.Way * harpoon.Stop
		local floorHit, floorDistance = guitarCast(at + Vector3.yAxis, Vector3.new(0, -(HarpoonCore.Tune.DROP + 1), 0))
		local floor = if floorHit then Vector3.new(at.X, at.Y + 1 - floorDistance, at.Z) else at
		local radius, slamDamage = HarpoonCore.Slam(gun, harpoon.Carried)
		local level = harpoon.Damage / gun.Damage
		local reachOut = radius + HarpoonCore.Tune.GRACE
		for dummy, feet in standingFeet do
			if math.abs(feet.Y - floor.Y) > HarpoonCore.Tune.HEIGHT then continue end
			if ((feet - floor) * FLAT_XZ).Magnitude > reachOut + dummies[dummy].Aim.z then continue end
			hitDamage[dummy] = slamDamage * level
		end
		if not next(hitDamage) then continue end
		local struck = {}
		for dummy in hitDamage do
			struck[#struck + 1] = dummy
		end
		payOut(harpoon.InstanceId, now, harpoon.IsCrit, harpoon.Gun)
		-- payOut gave every dummy it killed a time down: one still at 0 was left standing.
		for _, dummy in struck do
			if not isKnockable(dummy) then continue end
			downUntil[dummy] = now + RangeCore.DOWN_SECONDS
			ServerNetworkRange.Hit.FireAll(dummy, harpoon.InstanceId, 0, EOutcome.Knock, false)
		end
	end
end

-- Each shark through the standing dummies it flew through since the last step (each once), and on its beat the bite on
-- every dummy round where it lands, a survivor knocked down; as the match's Shark deals them.
-- Each toad's landings that are due: its dummy squashed (where it stands now, or where it was planned once it is
-- down), every standing dummy round it splashed.
local function stepFrogs(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeFrogs, 1, -1 do
		local frog = rangeFrogs[index]
		while frog.Next <= #frog.Landings and now >= frog.Landings[frog.Next].DueAt do
			local landing = frog.Landings[frog.Next]
			frog.Next += 1
			local target = landing.Dummy
			local targetFeet = if target > 0 then standingFeet[target] else nil
			local at = if targetFeet then targetFeet + Vector3.yAxis * dummies[target].Aim.y else landing.At
			for dummy, feet in standingFeet do
				if dummy == target then
					hitDamage[dummy] = frog.Squash
					continue
				end
				if not FrogCore.Within(at, frog.Radius, feet, dummies[dummy].Aim.z) then continue end
				hitDamage[dummy] = frog.Splash
			end
			if not next(hitDamage) then continue end
			local struck = {}
			for dummy in hitDamage do
				struck[#struck + 1] = dummy
			end
			payOut(frog.InstanceId, now, frog.IsCrit, frog.Gun)
			if not frog.IsBull then continue end
			-- payOut gave every dummy it killed a time down: one still at 0 was left standing.
			for _, dummy in struck do
				if not isKnockable(dummy) then continue end
				downUntil[dummy] = now + RangeCore.DOWN_SECONDS
				ServerNetworkRange.Hit.FireAll(dummy, frog.InstanceId, 0, EOutcome.Knock, false)
			end
			gatherBodies(Workspace:GetServerTimeNow(), now)
		end
		if frog.Next <= #frog.Landings then continue end
		rangeFrogs[index] = rangeFrogs[#rangeFrogs]
		rangeFrogs[#rangeFrogs] = nil
	end
end

local function stepSharks(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	local tune = SharkCore.Tune
	for index = #rangeSharks, 1, -1 do
		local shark = rangeSharks[index]
		local run, gun = shark.Run, shark.Gun
		local level = shark.Damage / gun.Damage
		local age = now - shark.CastAt
		local flown = SharkCore.Flown(run, age, gun)
		if flown > shark.Flown then
			local from, to = SharkCore.At(run, shark.Flown), SharkCore.At(run, flown)
			shark.Flown = flown
			local radius = SharkCore.PassRadius(gun, run.IsGiant, flown)
			for dummy, feet in standingFeet do
				if shark.Passed[dummy] then continue end
				local aim = dummies[dummy].Aim
				if not SharkCore.Passes(from, to, radius, feet, aim.z, aim.y) then continue end
				shark.Passed[dummy] = true
				hitDamage[dummy] = SharkCore.PassDamage(gun, run.IsGiant, flown) * level
			end
			if next(hitDamage) then payOut(shark.InstanceId, now, shark.IsCrit, gun) end
		end
		if age < run.BiteAt then continue end

		rangeSharks[index] = rangeSharks[#rangeSharks]
		rangeSharks[#rangeSharks] = nil
		local radius, damage = SharkCore.Bite(gun, run.IsGiant, run.Length)
		for dummy, feet in standingFeet do
			if not SharkCore.Within(run.Bite, radius + tune.GRACE, feet, dummies[dummy].Aim.z) then continue end
			hitDamage[dummy] = damage * level
		end
		if not next(hitDamage) then continue end
		local struck = {}
		for dummy in hitDamage do
			struck[#struck + 1] = dummy
		end
		payOut(shark.InstanceId, now, shark.IsCrit, gun)
		-- payOut gave every dummy it killed a time down: one still at 0 was left standing.
		for _, dummy in struck do
			if not isKnockable(dummy) then continue end
			downUntil[dummy] = now + RangeCore.DOWN_SECONDS
			ServerNetworkRange.Hit.FireAll(dummy, shark.InstanceId, 0, EOutcome.Knock, false)
		end
	end
end

-- Each plain swing's blows that are due, on every standing dummy it has reached.
local function stepSwings(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeSwings, 1, -1 do
		local swing = rangeSwings[index]
		local age = now - swing.CastAt
		local hitAfter = (swing.Gun.Swing :: TData.TGunSwing).HitAfter
		-- It goes with its holder until its blow lands, and reaches nobody before it is about to.
		if age < hitAfter - MeleeCore.Tune.SWEEP_SECONDS then continue end
		if not swing.IsLanded and World:contains(swing.Caster) then
			local root = World:get(swing.Caster, Components.HumanoidRootPart)
			if root then
				swing.Feet, swing.Way = strikeStand(root, swing.Way)
			end
			swing.IsLanded = age >= hitAfter
		end
		local feet, way = swing.Feet, swing.Way
		for dummy, at in standingFeet do
			if swing.Struck[dummy] or math.abs(at.Y - feet.Y) > MeleeCore.Tune.HEIGHT then continue end
			local radius = dummies[dummy].Aim.z
			local dueAt = MeleeCore.At(swing.Gun, swing.Kind, at.X - feet.X, at.Z - feet.Z, radius, way.X, way.Z)
			if not dueAt or dueAt > age then continue end
			swing.Struck[dummy] = true
			hitDamage[dummy] = swing.Damage
		end
		if next(hitDamage) then payOut(swing.InstanceId, now, swing.IsCrit, swing.Gun) end
		if age < MeleeCore.Ends(swing.Gun) then continue end
		rangeSwings[index] = rangeSwings[#rangeSwings]
		rangeSwings[#rangeSwings] = nil
	end
end

-- Each swing's blows that are due: a sweep's on every standing dummy its slash has reached, the slam's on those its
-- burst and its crack have reached.
local function stepChops(now: number)
	gatherBodies(Workspace:GetServerTimeNow(), now)
	for index = #rangeChops, 1, -1 do
		local chop = rangeChops[index]
		local age = now - chop.CastAt
		local isSlam = chop.Kind == "Slam"
		-- The slam goes with its holder until its head hits the floor.
		if not chop.IsLanded and age >= AxeCore.Tune.SLAM_AFTER and World:contains(chop.Caster) then
			local root = World:get(chop.Caster, Components.HumanoidRootPart)
			if root then
				chop.Feet, chop.Way = strikeStand(root, chop.Way)
			end
			chop.IsLanded = true
		end
		local feet, way = chop.Feet, chop.Way
		local reach = AxeCore.Reach(chop.Gun) + AxeCore.Tune.GRACE
		for dummy, at in standingFeet do
			if chop.Struck[dummy] or math.abs(at.Y - feet.Y) > AxeCore.Tune.HEIGHT then continue end
			local offset = at - feet
			local radius = dummies[dummy].Aim.z
			local dueAt = nil
			if isSlam then
				dueAt = AxeCore.SlamAt(offset.X, offset.Z, radius, way.X, way.Z, chop.Gun)
			else
				local bearing = AxeCore.Bearing(offset.X, offset.Z, radius, way.X, way.Z, reach)
				dueAt = if bearing
					then AxeCore.SweepAt(chop.Kind, bearing, math.sqrt(offset.X * offset.X + offset.Z * offset.Z))
					else nil
			end
			if not dueAt or dueAt > age then continue end
			chop.Struck[dummy] = true
			hitDamage[dummy] = chop.Damage
		end
		if next(hitDamage) then payOut(chop.InstanceId, now, chop.IsCrit, chop.Gun) end
		local ends = if isSlam then AxeCore.SlamEnd(chop.Gun) else AxeCore.SweepEnd(chop.Gun)
		if age < ends then continue end
		rangeChops[index] = rangeChops[#rangeChops]
		rangeChops[#rangeChops] = nil
	end
end

-- The dummy of `index` catches the fire burning in `fire` (a burning dummy's debuffs, or a dead one's its burst kept):
-- the same fire, its damage, caster, reach and the time it has left.
local function catchFire(index: number, fire: TDummyDebuffs)
	local state = debuffsFor(index)
	state.BurnDps = fire.BurnDps
	state.BurnCaster = fire.BurnCaster
	state.BurnUntil = fire.BurnUntil
	state.BurnCatch = fire.BurnCatch
	state.BurnSpread = fire.BurnSpread
end

-- Tells every client the fire of the dummy `from` caught or passed on to `caught`: the leap drawn, and their tint.
local function tellFire(from: number, caught: { number }, untilAt: number, now: number)
	local burnId = DebuffsCore.IDS.Burn
	ServerNetworkRange.DebuffBurst.FireAll(burnId, from, caught)
	ServerNetworkRange.Debuffed.FireAll(caught, burnId, 0, untilAt - now)
end

-- Each burning dummy with a Catch sets alight the standing dummies that close to it that are not burning (gathered
-- first, laid a burning dummy at a time).
local function catchFires(now: number)
	table.clear(catchFrom)
	table.clear(catchTo)
	for index, state in debuffsOf do
		local feet = standingFeet[index]
		if state.BurnCatch <= 0 or now >= state.BurnUntil or not feet then continue end
		local reach = state.BurnCatch
		for other, otherFeet in standingFeet do
			if other == index or isBurning(other, now) or ((otherFeet - feet) * FLAT_XZ).Magnitude > reach then
				continue
			end
			catchFrom[#catchFrom + 1] = index
			catchTo[#catchTo + 1] = other
		end
	end
	if #catchTo == 0 then return end

	-- Each burning dummy's catches are side by side in the lists.
	local at = 1
	while at <= #catchTo do
		local from = catchFrom[at]
		local fire = debuffsOf[from]
		table.clear(laidDummies)
		while at <= #catchTo and catchFrom[at] == from do
			local other = catchTo[at]
			-- Caught by an earlier dummy this tick: one fire a dummy.
			if not isBurning(other, now) then
				catchFire(other, fire)
				laidDummies[#laidDummies + 1] = other
			end
			at += 1
		end
		if #laidDummies > 0 then tellFire(from, laidDummies, fire.BurnUntil, now) end
	end
end

-- A fire passed on, a full shock or a shatter, as the match's: a fire goes to the nearest standing dummy within its
-- Spread that is not burning; a shock or a shatter strikes the nearest Most standing dummies round where it went off
-- (never the one it went from), told before the damage.
local function dealBurst(burst: TDummyBurst, now: number)
	local at = burst.At
	local radius = burst.Radius
	if burst.Debuff == "Burn" then
		local fire = burst.Fire
		if not fire or now >= fire.BurnUntil then return end
		local nearest, best = nil, radius
		for index, feet in standingFeet do
			if index == burst.From or isBurning(index, now) then continue end
			local distance = ((feet - at) * FLAT_XZ).Magnitude
			if distance > best then continue end
			nearest, best = index, distance
		end
		if not nearest then return end
		catchFire(nearest, fire)
		table.clear(laidDummies)
		laidDummies[1] = nearest
		tellFire(burst.From, laidDummies, fire.BurnUntil, now)
		return
	end

	table.clear(burstDummies)
	for index, feet in standingFeet do
		if index == burst.From then continue end
		local distance = ((feet - at) * FLAT_XZ).Magnitude
		if distance > radius then continue end
		burstDistances[index] = distance
		burstDummies[#burstDummies + 1] = index
	end
	table.sort(burstDummies, function(a: number, b: number): boolean
		return burstDistances[a] < burstDistances[b]
	end)
	for index = #burstDummies, burst.Most + 1, -1 do
		burstDummies[index] = nil
	end
	table.clear(burstDistances)
	if #burstDummies == 0 then return end

	ServerNetworkRange.DebuffBurst.FireAll(DebuffsCore.IDS[burst.Debuff], burst.From, burstDummies)
	for _, index in burstDummies do
		hitDamage[index] = burst.Damage
	end
	payOut(burst.Caster, now, false, nil)
end

-- The bursts queued since the last step, then on DebuffsCore's beat each burning and poisoned standing dummy's damage
-- (one blow a caster, plain: a tick lays nothing) and every debuff run out let go. A dummy knocked flat takes no tick:
-- it gets up whole.
local function stepDebuffs(now: number)
	if #dummyBursts > 0 then
		gatherBodies(Workspace:GetServerTimeNow(), now)
		-- Taken off the list first: a burst's kills can queue a shatter of their own for the next step.
		dummyBursts, burstsDealing = burstsDealing, dummyBursts
		for _, burst in burstsDealing do
			dealBurst(burst, now)
		end
		table.clear(burstsDealing)
	end
	if now < nextDebuffTickAt or not next(debuffsOf) then return end

	nextDebuffTickAt = now + DebuffTune.TICK
	gatherBodies(Workspace:GetServerTimeNow(), now)
	catchFires(now)
	for index, state in debuffsOf do
		-- A brittle chill runs out before its respite.
		local isOver = now >= state.BurnUntil
			and now >= state.PoisonUntil
			and now >= state.ChillUntil
			and now >= state.RespiteUntil
			and now >= state.ShockUntil
		if isOver then
			debuffsOf[index] = nil
			continue
		end
		if not standingFeet[index] then continue end
		if now < state.BurnUntil then
			local blows = tickBlows[state.BurnCaster] or {}
			tickBlows[state.BurnCaster] = blows
			blows[index] = (blows[index] or 0) + state.BurnDps * DebuffTune.TICK
		end
		if now < state.PoisonUntil then
			local blows = tickBlows[state.PoisonCaster] or {}
			tickBlows[state.PoisonCaster] = blows
			local dummy = dummies[index]
			local share = if dummy.IsTough then DebuffTune.POISON_BOSS_SHARE else 1
			local figure = state.PoisonShare * state.PoisonStacks * dummy.MaxHealth * share * DebuffTune.TICK
			blows[index] = (blows[index] or 0) + figure
		end
	end

	for caster, blows in tickBlows do
		for index, figure in blows do
			if figure > 0 then hitDamage[index] = figure end
		end
		tickBlows[caster] = nil
		if next(hitDamage) then payOut(caster, now, false, nil) end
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
	if not isRealPoint(aimPoint) then return end
	local characterEntity = entry.CharacterEntity
	local root = getStandingRoot(characterEntity)
	if not root or entry.Tool.Parent ~= root.Parent or not RangeCore.IsInside(root.Position) then return end
	local instanceId = World:get(characterEntity, Components.InstanceId)
	if not instanceId then return end
	local now = os.clock()
	-- A timed press (the Boulder's), judged as the match's WeaponService judges one.
	local isBoulder = entry.Gun.Spell == "Boulder"
	-- A Boulder's flag is the client's word that the throw was a timed press (the aim's focus means nothing to it).
	local tune = BoulderCore.Tune
	local isTimed = isBoulder
		and isFocused
		and entry.ShotCount > 0
		and not entry.IsPressSpent
		and BoulderCore.Judge(now - entry.ShotAt, entry.Interval, tune.SNAP_SECONDS, tune.JUDGE_PAD) == "Timed"
	if not isTimed and now < entry.NextShotAt and not DrumCore.IsSkullDue(entry, entry.Gun, isFocused, now) then
		if isBoulder then entry.IsPressSpent = true end
		return
	end

	local origin = root.Position + Vector3.yAxis * GunsTune.EYE_HEIGHT
	local toAim = aimPoint - origin
	if toAim.Magnitude < 0.5 then return end
	entry.Interval = entry.Gun.FireInterval
	entry.ShotAt = now
	entry.IsPressSpent = false
	entry.NextShotAt = now + entry.Gun.FireInterval * Tune.RATE_TOLERANCE
	entry.ShotCount = (entry.ShotCount + 1) % 65536
	entry.Look = toAim.Unit
	entry.LookedAt = now

	shoot(player, entry, origin, toAim.Unit, toAim.Magnitude, instanceId, isFocused, isTimed)
	-- A charged shot ends its charge: everybody else draws the shot instead (Weapons.Charging).
	charging[player] = nil
	-- A spell's shot has no focus to draw: a Boulder's flag says whether it was timed (drawn bigger).
	ServerNetworkWeapons.Shot.FireExcept(
		player,
		instanceId,
		aimPoint,
		entry.ShotCount,
		if isBoulder then isTimed else isFocused
	)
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

-- A cosmetic relay (others' picture of a gun charging its shot: freezeFx), so the claim is taken as said. Only a change
-- is passed on; the shot itself is checked on its own (Weapons.Fire), its rate whole however the charge is drawn.
ClientNetworkWeapons.Charge.On(function(player: Player, isCharging: boolean)
	if (charging[player] or false) == isCharging then return end
	local characterEntity = getCharacterEntityFromPlayer(player)
	local instanceId = if characterEntity then World:get(characterEntity, Components.InstanceId) else nil
	if not instanceId then return end

	charging[player] = if isCharging then true else nil
	ServerNetworkWeapons.Charging.FireExcept(player, instanceId, isCharging)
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
	if not gun or not gun.Enabled or not characterEntity or not root or root.Anchored then return end
	if not SwitchesCore.IsOn("Weapons", gun.Name) then return end
	local profile = DatabaseService.Get(player)
	local isOwned = profile ~= nil and LoadoutCore.LevelOf(profile.Loadout.Owned, gun) ~= nil
	if ShopCore.IsGunHeldBack(gun.Name) and not isOwned then return end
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
	if not next(dummies) then warn("[RangeService] no dummies under Workspace.Lobby.Map.Range.Targets") end
	for index, dummy in dummies do
		healths[index] = dummy.MaxHealth
		downUntil[index] = 0
	end
	sightParams = RangeCore.SightParams()
	local host: rangeSpecials.THost = {
		Gather = function(now: number): { [number]: Vector3 }
			gatherBodies(Workspace:GetServerTimeNow(), now)
			return standingFeet
		end,
		Aim = function(index: number): vector
			return dummies[index].Aim
		end,
		Health = function(index: number): (number, number)
			return healths[index], dummies[index].MaxHealth
		end,
		Pay = function(instanceId, now, isCrit, gun, damage)
			for index, blow in damage do
				hitDamage[index] = blow
			end
			payOut(instanceId, now, isCrit, gun)
		end,
	}
	rangeSpecials.Bind(host)
	rangeBlaster.Bind(host)
	rangeDrums.Bind(host)
	rangeHands.Bind(host)

	RunService.Heartbeat:Connect(function(dt: number)
		if #projectiles > 0 then stepProjectiles(os.clock()) end
		if #rangeStuck > 0 then stepStuck(os.clock()) end
		if #rangePuddles > 0 then stepPuddles(os.clock()) end
		if #chainHops > 0 then stepChains(os.clock()) end
		if #strikes > 0 then stepStrikes(os.clock()) end
		if #rangeFlights > 0 then stepFlights(os.clock()) end
		if #rangeRings > 0 then stepRings(os.clock()) end
		if #rangeThrows > 0 then stepThrows(os.clock()) end
		if #rangeWaves > 0 then stepWaves(os.clock()) end
		if #rangeCracks > 0 then stepCracks(os.clock()) end
		if #rangeChops > 0 then stepChops(os.clock()) end
		if #rangeSwings > 0 then stepSwings(os.clock()) end
		rangeSpecials.Step(os.clock(), dt)
		rangeBlaster.Step(os.clock())
		rangeDrums.Step(os.clock())
		rangeHands.Step(os.clock())
		if #rangeHarpoons > 0 then stepHarpoons(os.clock()) end
		if #rangeSharks > 0 then stepSharks(os.clock()) end
		if #rangeFrogs > 0 then stepFrogs(os.clock()) end
		if #rangeSkullBites > 0 or #rangeHeads > 0 then stepSkulls(os.clock()) end
		if #dummyBursts > 0 or next(debuffsOf) then stepDebuffs(os.clock()) end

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
	charging[player] = nil
end :: TCharacterEvents.OnCharacterRemoving

RangeService.OnPlayerDisconnected = function(player: Player)
	armed[player] = nil
	focused[player] = nil
	charging[player] = nil
	offers[player] = nil
	chosen[player] = nil
	pickedAt[player] = nil
	triedAt[player] = nil
	triedLooks[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(RangeService)
