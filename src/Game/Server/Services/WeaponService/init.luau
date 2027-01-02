-- Guns on the server: the one each player holds (a Tool, so the gun in the hand replicates on its own) and every shot.
-- A shot is re-cast here from the character's own head with this side's seed and spread, against the arena and the
-- enemies' aim shapes (EnemiesCore), and pays out as one DamageMultiple per damage figure. The client only says where
-- it aimed. Each player climbs their own ladder through the run (GunsCore.Ladder, from their lobby loadout), one bought
-- step at a time. One on loan (Lend: GOOBER's, LoanerService) is in hand over the ladder, which goes on underneath and is
-- what comes back. A spell (TGun.Spell: the Eye Book's eyes, the Spatula's swing) is no bullet: its module in Spells/
-- deals its shots. A gun
-- whose shot flies (TGun.ProjectileSpeed, a rocket, or a grenade on its arc: TGun.Lob) is dealt where it stops when it
-- gets there, so its blast lands on the beat every client draws it. A bolt that jumps (TGun.Chain) goes on from the
-- body it stops in to the bodies GunsCore.ChainOrder picks as it is fired, each struck on its own beat, and every
-- client is told the order (Weapons.Chained) to draw its arcs on the same beats. Every few shots of a gun with a
-- thunder strike (TGun.Strike) also calls one down on the floor where the shot stopped, dealt after its delay; every
-- client knows which shots from their count and draws it on the same beat. A bolt that sticks (TGun.Stick, the Hand
-- Crossbow's) hurts the body it stops in when it gets there and blows with the shooter's other bolts in that body on
-- CrossbowCore's fuse; every client counts the same bolts from the same shots and draws the blow on the same beat.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local AOIService = require(script.Parent.AOIService)
local CharacterService = require(script.Parent.CharacterService)
local Form = require(ServerScriptService.GlobalServer.Services.AbilityService.Form)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local bodySize = require(ServerScriptService.GlobalServer.Utils.bodySize)
local buildGunTool = require(ServerScriptService.GlobalServer.Utils.buildGunTool)
local bodyWatch = require(ServerScriptService.Server.Utils.bodyWatch)
local passives = require(script.Parent.Parent.Utils.passives)
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
local CrossbowCore = require(ReplicatedStorage.GlobalShared.Core.CrossbowCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)
local FlaskCore = require(ReplicatedStorage.GlobalShared.Core.FlaskCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local LoanerCore = require(ReplicatedStorage.Shared.Core.LoanerCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local lentGuns = require(ReplicatedStorage.GlobalShared.Utils.lentGuns)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)
local Beat = require(script.Spells.Beat)
local Blob = require(script.Spells.Blob)
local Boulder = require(script.Spells.Boulder)
local Chop = require(script.Spells.Chop)
local Crack = require(script.Spells.Crack)
local Dice = require(script.Spells.Dice)
local Drum = require(script.Spells.Drum)
local Eye = require(script.Spells.Eye)
local Fireball = require(script.Spells.Fireball)
local Flask = require(script.Spells.Flask)
local Frog = require(script.Spells.Frog)
local Hands = require(script.Spells.Hands)
local Harpoon = require(script.Spells.Harpoon)
local Shark = require(script.Spells.Shark)
local Skulls = require(script.Spells.Skulls)
local Smack = require(script.Spells.Smack)
local Special = require(script.Spells.Special)
local Strum = require(script.Spells.Strum)
local Swing = require(script.Spells.Swing)
local Hit = require(script.Hit)
local Types = require(script.Types)

local ServerNetworkWeapons = Network.Server.Weapons
local ClientNetworkWeapons = Network.Client.Weapons

local GUNS = DataCore.Weapons.ById
local GunsTune = GunsCore.Tune
-- The code behind each TGunSpell: a new spell is a module in Spells/ and its line here.
local SPELLS: { [TData.TGunSpell]: Types.TSpell } = table.freeze({
	Beat = Beat,
	Blob = Blob,
	Boulder = Boulder,
	Chop = Chop,
	Crack = Crack,
	Dice = Dice,
	Drum = Drum,
	Eye = Eye,
	Fireball = Fireball,
	Flask = Flask,
	Frog = Frog,
	Hands = Hands,
	Harpoon = Harpoon,
	Shark = Shark,
	Skulls = Skulls,
	Smack = Smack,
	Special = Special,
	Strum = Strum,
	Swing = Swing,
})
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- Called per body in gatherBodies' walk, so hoisted out of their modules.
local aimShapeOf = EnemiesCore.AimShape
local addBody = GunsCore.AddBody
-- A long body's pieces reach far past its feet, where the spatial hash keeps it, so these are tested on every shot.
-- Not while under the floor: nothing can hit it there.
local PiecedQuery =
	EnemyWorld:query(Components.Position, Components.Yaw, Components.AimPieces):without(Tags.Submerged):cached()
-- The aim magnets open to a blow (TEnemy.IsAimMagnet): empty but while the Crusher's button is lit.
local MagnetQuery = EnemyWorld:query(Components.Position, Components.Yaw, Components.AimPieces)
	:with(Tags.AimMagnet)
	:without(Components.Immunity, Tags.Submerged)
	:cached()
-- A boss hanging shielded on its line (a Brood) is out of the spatial hash but its shield still takes shots.
local HangingQuery =
	EnemyWorld:query(Components.Position, Components.Yaw, Components.Data):with(Tags.Submerged, Tags.Shielded):cached()

local Tune = table.freeze({
	-- A shot is accepted this much early against the gun's interval, for the jitter between two of the client's.
	RATE_TOLERANCE = 0.8,
	-- The widest body's half width, so a body whose centre is just off the ray's box is still tested.
	MAX_BODY_RADIUS = 4,
	-- A body that took less than this share of a shoving shot is not shoved: any shove at all costs a body about a
	-- second getting back up to speed, which a one-pellet graze has not earned.
	KNOCKBACK_MIN_SHARE = 0.25,
	-- A blast (TGun.ProjectileSpeed) shoves a survivor at its edge this share of one at its middle.
	BLAST_SHOVE_EDGE = 0.5,
	-- A lob (TGun.Lob) gathers the bodies this many degrees either side of its line: a bounce off a wall at an angle
	-- leaves the line.
	LOB_GATHER_DEG = 8,
	AIMS_PER_SECOND = 10,
	ANGLE_SCALE = 32767 / math.pi,
	-- A chain's jump is tested for a wall between this high over the two bodies' feet: about their chests.
	CHAIN_SIGHT_HEIGHT = 2.5,
	-- A thunder strike lands on the floor under where its shot stopped: looked for from this far over it to this far
	-- under.
	STRIKE_LOOK_UP = 6,
	STRIKE_SEARCH = 40,
})

-- A shot in flight (TGun.ProjectileSpeed): where it stops, the body it stopped in (if any), and when it gets there on
-- TimeCore.GameClock.
type TProjectile = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	At: Vector3,
	Body: jecs.Entity<any>?,
	Damage: number,
	LandAt: number,
	IsCrit: boolean,
	-- It stopped on the arena, not in a body or at the end of its range: a bolt that sticks sticks there.
	IsOnArena: boolean,
	-- It went into an aim magnet (TEnemy.IsAimMagnet): that body takes it whole, with no blast round it.
	IsMagnet: boolean?,
}

-- A shooter's bolts stuck in one body (TGun.Stick), or one bolt in the arena: where they are (the body's feet,
-- followed while it stands, then where it fell), how many, their blow (each bolt's Stick.Damage, a crit's doubled), and
-- when it comes on TimeCore.GameClock.
type TStuck = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Body: jecs.Entity<any>?,
	At: Vector3,
	Bolts: number,
	Blow: number,
	IsCrit: boolean,
	BlowAt: number,
}

-- One jump of a bolt (TGun.Chain): the body it strikes, for how much, and when on TimeCore.GameClock.
type TChainHop = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Body: jecs.Entity<any>,
	Damage: number,
	At: number,
	IsCrit: boolean,
}

-- A thunder strike called down (TGun.Strike): where it lands (on the floor), for how much, and when.
type TStrike = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	At: Vector3,
	Damage: number,
	LandAt: number,
	IsCrit: boolean,
}

-- `ShotAt` and `Interval` are the last shot's and the wait it set (a timed press is judged from them), and
-- `IsPressSpent` whether a press came early for the shot being readied (only the first counts).
type TArmed = {
	Gun: TData.TGun,
	Tool: Tool,
	CharacterEntity: jecs.Entity<any>,
	NextShotAt: number,
	ShotCount: number,
	ShotAt: number,
	Interval: number,
	IsPressSpent: boolean,
	-- When the Drum Sticks' next skull may be dealt at the soonest (DrumCore.Settle).
	SkullDueAt: number,
	-- A loan run dry: still in the hands, firing nothing (Empty).
	IsEmpty: boolean?,
}

type TLoadout = typeof((({} :: any) :: TProfile.TProfile).Loadout)

local WeaponService = {}

local armed: { [Player]: TArmed } = {}
-- The gun each player chose, kept across deaths: a revive hands back the same one.
local chosen: { [Player]: number } = {}
-- The step of their ladder each player is on this run (1 when absent; 0 holding nothing: Disarm).
local steps: { [Player]: number } = {}
-- The run weapon levels each player has bought past their ladder's top this run (GunsCore.RunLevelPrice; 0 when absent).
local runLevels: { [Player]: number } = {}
-- Each player's ladder, built once their profile loads (ladderOf gives the starters' until then).
local ladders: { [Player]: { GunsCore.TLadderStep } } = {}
local templates: { [string]: Tool | false } = {}
-- Each player's lobby loadout as their profile loaded with it (frozen, and no match changes it): the look each of
-- their guns is held in.
local loadouts: { [Player]: TLoadout } = {}
-- The weapon each player (by UserId, so it waits for one who left) bought for this run alone (GiveForRun).
local runGuns: { [number]: TData.TGun } = {}
-- The gun each player has on loan (Lend), in their hands over the one their ladder has them on.
local lent: { [Player]: TData.TGun } = {}
-- Players holding the aim button (Weapons.Focus), as last relayed. Every client forgets it with the character.
local focused: { [Player]: true } = {}
-- The players whose shot is charging (Weapons.Charge), as last told.
local charging: { [Player]: true } = {}

-- Scratch, reused so a shot allocates nothing: the bodies near it (and their entities, by the same index), each
-- pellet's direction, the damage per body, and the bodies grouped by damage figure (lists out of a pool).
local bodies = GunsCore.NewBodies()
local bodyEntities: { jecs.Entity<any> } = {}
local pelletDirections: { Vector3 } = {}
-- One pellet's hits, nearest first (GunsCore.CastBodiesAll).
local castIndices: { number } = {}
local castDistances: { number } = {}
local reusableCandidates: { jecs.Entity<any> } = {}
local hitDamage: { [jecs.Entity<any>]: number } = {}
-- Rolls each shot's crit (GunsCore.CritChance).
local critRandom = Random.new()
local byFigure: { [number]: { jecs.Entity<any> } } = {}
local figureLists: { { jecs.Entity<any> } } = {}
local aims: { { Character: number, Pitch: number, Yaw: number } } = {}
local projectiles: { TProjectile } = {}
-- Landed shots' records, cleared and taken again by the next (a flying or lobbed gun makes one a pellet).
local spareProjectiles: { TProjectile } = {}
local chainHops: { TChainHop } = {}
local strikes: { TStrike } = {}
local stuck: { TStuck } = {}
-- Each shooter's stacks by the body their bolts are in, so the next bolt joins its stack.
local stacksOf: { [jecs.Entity<any>]: { [jecs.Entity<any>]: TStuck } } = {}
-- Scratch for picking a chain: the bodies round the one the bolt stopped in (their feet, and their entities by the
-- same index), the order ChainOrder strikes them in, and the ids sent.
local chainPositions: { Vector3 } = {}
local chainEntities: { jecs.Entity<any> } = {}
local chainOrder: { number } = {}
-- A blast's bodies, kept past payOut for their shove, and one body to shove.
local blastBodies: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = table.create(1)
local aimsAccumulator = 0
-- The pad a lob's bodies are widened by, for lobCast.
local lobPad = 0

local function collect(enemyEntity: any)
	reusableCandidates[#reusableCandidates + 1] = enemyEntity
end

-- The look `player` holds `gun` in (GunsCore.Look): their own until their profile has loaded.
local function lookOf(player: Player, gun: TData.TGun): number
	local loadout = loadouts[player]
	return if loadout then LoadoutCore.LookOf(loadout, gun) else 0
end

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

local function equip(player: Player, characterEntity: jecs.Entity<any>, gun: TData.TGun): boolean
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local template = getTemplate(GunsCore.Look(gun, lookOf(player, gun)))
	if not humanoid or not template then return false end

	local previous = armed[player]
	if previous then previous.Tool:Destroy() end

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
		ShotAt = 0,
		Interval = 0,
		IsPressSpent = false,
		SkullDueAt = 0,
	}
	ServerNetworkWeapons.Equipped.Fire(player, gun.Id, steps[player] or 1)
	return true
end

-- What `player`'s loadout level makes of every blow of `gun`, times their run weapon levels; a weapon bought for this
-- run comes at the top loadout level.
local function levelScaleOf(player: Player, gun: TData.TGun): number
	-- A loan's strength is its lender's, whole (lentGuns).
	if lent[player] == gun then return 1 end
	local run = GunsCore.RunLevelScale(runLevels[player] or 0)
	if runGuns[player.UserId] == gun then return LoadoutCore.DamageScale(LoadoutCore.MAX_LEVEL) * run end
	local loadout = loadouts[player]
	local level = if loadout then LoadoutCore.LevelOf(loadout.Owned, gun) else nil
	return LoadoutCore.DamageScale(level or 1) * run
end

local function ladderOf(player: Player): { GunsCore.TLadderStep }
	return ladders[player] or GunsCore.STARTER_LADDER
end

-- The gun `player` is on by their own climb, whatever is in their hands: nil before their first (Disarm).
local function ownGun(player: Player): TData.TGun?
	if steps[player] == 0 and not chosen[player] then return nil end
	return GUNS[chosen[player] or ladderOf(player)[steps[player] or 1].Gun]
end

-- The gun of `player`'s own as they hold it (its level, their passives and marks laid on: PassivesCore.Shape), nil with
-- none: what a piece's trick deals a share of. Never a loan, whose damage is set for its own way of firing.
function WeaponService.HeldGun(player: Player): TData.TGun?
	local entry = armed[player]
	local gun = if entry and lent[player] then ownGun(player) elseif entry then entry.Gun else nil
	return if gun then passives.Shape(player, gun, levelScaleOf(player, gun)) else nil
end

-- Whether `gun` is `player`'s in this run, climbed to yet or not: a step of their ladder (a pad's weapon is its last), or one
-- the console gave.
function WeaponService.IsOwn(player: Player, gun: TData.TGun): boolean
	if chosen[player] == gun.Id then return true end
	for _, step in ladderOf(player) do
		if step.Gun == gun.Id then return true end
	end
	return false
end

-- What a loan stands in for: `player`'s own gun and what its level and the run's make of its every blow. nil with none.
function WeaponService.OwnGun(player: Player): (TData.TGun?, number)
	local gun = ownGun(player)
	return gun, if gun then levelScaleOf(player, gun) else 1
end

-- `gun` is the one on loan to `player` with every blow `damage` times its own, from their next shot.
local function strengthen(player: Player, gun: TData.TGun, damage: number)
	lentGuns.Set(player, gun.Id, { Damage = damage, Passives = LoanerCore.PassivesOf(gun) })
	passives.Reshape(player)
end

-- `gun` is in `player`'s hands on loan (LoanerService), every blow `damage` times its own, until TakeBack: their ladder,
-- a pad's weapon and the run's levels go on being bought underneath. False with no standing body, or no model.
function WeaponService.Lend(player: Player, gun: TData.TGun, damage: number): boolean
	local entry = armed[player]
	local characterEntity = if entry then entry.CharacterEntity else getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:contains(characterEntity) then return false end
	if not World:has(characterEntity, Tags.Alive) or not getTemplate(gun) then return false end

	lent[player] = gun
	strengthen(player, gun, damage)
	return equip(player, characterEntity, gun)
end

-- The loan in `player`'s hands deals `damage` times its own from here: what it is measured against moved.
function WeaponService.Relend(player: Player, damage: number)
	local gun = lent[player]
	if gun then strengthen(player, gun, damage) end
end

-- Whether `player` has one on loan.
function WeaponService.IsLent(player: Player): boolean
	return lent[player] ~= nil
end

-- `player`'s loan has run dry: it stays in their hands and fires nothing until TakeBack.
function WeaponService.Empty(player: Player)
	local entry = armed[player]
	if entry and lent[player] then entry.IsEmpty = true end
end

-- `player`'s loan is over: their own is in their hands again, wherever their climb has it by now. What it fired lands all
-- the same (a shot keeps the record it was fired with).
function WeaponService.TakeBack(player: Player)
	if not lent[player] then return end
	lent[player] = nil
	lentGuns.Clear(player)
	passives.Reshape(player)

	local entry = armed[player]
	local gun = ownGun(player)
	if not entry or not gun or not World:contains(entry.CharacterEntity) then return end
	if World:has(entry.CharacterEntity, Tags.Alive) then equip(player, entry.CharacterEntity, gun) end
end

-- Hands `player` gun `gunId`, replacing what they held (a loan too, which is over). False when they have no character or
-- the gun has no model.
function WeaponService.Equip(player: Player, gunId: number): boolean
	local gun = GUNS[gunId]
	if not gun then return false end
	chosen[player] = gunId
	if lent[player] then
		lent[player] = nil
		lentGuns.Clear(player)
		passives.Reshape(player)
	end
	local characterEntity = getCharacterEntityFromPlayer(player)
	return characterEntity ~= nil and equip(player, characterEntity, gun)
end

-- `gun`, just reached by `player`, is in their hands: at once, or under a loan as it is taken back. Their client is told
-- of the step either way, and celebrates it.
local function handOver(player: Player, characterEntity: jecs.Entity<any>, gun: TData.TGun)
	local loan = lent[player]
	if not loan then
		equip(player, characterEntity, gun)
		return
	end
	ServerNetworkWeapons.Equipped.Fire(player, loan.Id, steps[player] or 1)
end

-- The wire's ladder of `player`: each step's gun and the look they hold it in.
local function ladderWire(player: Player, ladder: { GunsCore.TLadderStep }): ({ number }, { number })
	local gunIds = table.create(#ladder)
	local looks = table.create(#ladder)
	for index, step in ladder do
		gunIds[index] = step.Gun
		local gun = GUNS[step.Gun]
		looks[index] = if gun then lookOf(player, gun) else 0
	end

	return gunIds, looks
end

-- Works `player`'s ladder out again from `loadout`, its last step the weapon bought for this run if there is one, and
-- tells everybody, so every client fetches the guns it will draw.
local function makeLadder(player: Player, loadout: TLoadout)
	local ladder = GunsCore.Ladder(loadout.Equipped)
	local bought = runGuns[player.UserId]
	if bought then
		ladder = table.clone(ladder)
		ladder[#ladder] = GunsCore.LadderStep(bought, #ladder)
		table.freeze(ladder)
	end
	ladders[player] = ladder

	local gunIds, looks = ladderWire(player, ladder)
	ServerNetworkWeapons.Ladder.FireAll(player, gunIds, looks)
end

-- The gun `player` has had since the run began, nil once they have climbed past it.
function WeaponService.FirstGun(player: Player): TData.TGun?
	if (steps[player] or 1) > 1 then return nil end
	return GUNS[ladderOf(player)[1].Gun]
end

-- The gun `player`'s ladder ends on: their loadout's, or the one they bought for this run.
function WeaponService.TopGun(player: Player): TData.TGun
	local ladder = ladderOf(player)
	return GUNS[ladder[#ladder].Gun]
end

-- The step of their ladder `player` holds (1: the run's first gun).
function WeaponService.StepOf(player: Player): number
	return steps[player] or 1
end

-- The game clock `player` last fired at, -math.huge before they have with the gun in hand.
function WeaponService.ShotAt(player: Player): number
	local entry = armed[player]
	return if entry and entry.ShotCount > 0 then entry.ShotAt else -math.huge
end

-- The next step of `player`'s ladder and its price, nil at its top: from nothing in hand (Disarm), its first gun at
-- GunsCore.FIRST_PRICE.
local function offerOf(player: Player): (GunsCore.TLadderStep?, number)
	local step = (steps[player] or 1) + 1
	local offer = ladderOf(player)[step]
	if not offer then return nil, 0 end
	return offer, if step == 1 then GunsCore.FIRST_PRICE else offer.Price
end

-- What the next step of `player`'s ladder costs, nil at its top.
function WeaponService.NextPrice(player: Player): number?
	local offer, price = offerOf(player)
	return if offer then price else nil
end

-- `player` holds nothing until they buy their ladder's first gun (WeaponService.Upgrade): the tutorial's start.
function WeaponService.Disarm(player: Player)
	steps[player] = 0
	chosen[player] = nil
	local entry = armed[player]
	armed[player] = nil
	if entry then entry.Tool:Destroy() end
	ServerNetworkWeapons.Equipped.Fire(player, 0, 0)
end

-- `player` buys the next run weapon level, the ladder climbed: every blow of the gun in hand the stronger
-- (levelScaleOf). False when short of Gold.
local function buyLevel(player: Player): boolean
	local level = (runLevels[player] or 0) + 1
	local name = `{WeaponService.TopGun(player).Name} level`
	if not EconomyService.TrySpendGold(player, GunsCore.RunLevelPrice(level), EEconomySources.Weapon, name) then
		return false
	end

	runLevels[player] = level
	-- The shapes kept for their guns were made at the old scale.
	passives.Reshape(player)
	ServerNetworkWeapons.Leveled.Fire(player, level)
	return true
end

-- `player` buys the next step of their ladder with run Gold (the HUD's weapon card, a story's): its gun in hand, or past
-- the top, the next run weapon level. False when they cannot (down, short of Gold).
function WeaponService.Upgrade(player: Player): boolean
	local entry = armed[player]
	local characterEntity = if entry then entry.CharacterEntity else getCharacterEntityFromPlayer(player)
	-- Holding nothing is only the step before the first gun (Disarm).
	if not characterEntity or (not entry and steps[player] ~= 0) then return false end
	if not World:contains(characterEntity) or not World:has(characterEntity, Tags.Alive) then return false end
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return false end
	local step = (steps[player] or 1) + 1
	local offer, price = offerOf(player)
	if not offer then return buyLevel(player) end
	local gun = GUNS[offer.Gun]
	if not gun or not getTemplate(gun) then return false end
	if not EconomyService.TrySpendGold(player, price, EEconomySources.Weapon, gun.Name) then return false end

	steps[player] = step
	chosen[player] = gun.Id
	handOver(player, characterEntity, gun)
	return true
end

-- `player`'s weapons take the levels and looks their save has now (the console's `level`), the next shot on. The ladder
-- stays the run's.
function WeaponService.Reread(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile or not loadouts[player] then return end
	loadouts[player] = profile.Loadout
end

-- `gun` is `player`'s until the run ends (a weapon pad's): their ladder's last step, climbed to at once, in their hands
-- now or as they stand up again. It outlives their leaving and coming back to this run.
function WeaponService.GiveForRun(player: Player, gun: TData.TGun)
	local loadout = loadouts[player]
	if not loadout then return end
	runGuns[player.UserId] = gun
	makeLadder(player, loadout)
	steps[player] = #ladders[player]
	chosen[player] = gun.Id

	local characterEntity = getCharacterEntityFromPlayer(player)
	if characterEntity and World:has(characterEntity, Tags.Alive) then handOver(player, characterEntity, gun) end
end

-- A new run: everyone back on the first step, the first step's gun in hand, with no run weapon level.
function WeaponService.ResetRun()
	local wasDisarmed = {}
	for player, step in steps do
		if step == 0 then table.insert(wasDisarmed, player) end
	end
	table.clear(steps)
	table.clear(chosen)
	for player in lent do
		lentGuns.Clear(player)
		passives.Reshape(player)
	end
	table.clear(lent)
	for player in runLevels do
		passives.Reshape(player)
		ServerNetworkWeapons.Leveled.Fire(player, 0)
	end
	table.clear(runLevels)
	-- The weapons bought for the last run are over: those ladders end on their loadouts' again.
	if next(runGuns) ~= nil then
		local bought = table.clone(runGuns)
		table.clear(runGuns)
		for player, loadout in loadouts do
			if bought[player.UserId] then makeLadder(player, loadout) end
		end
	end
	table.clear(projectiles)
	table.clear(chainHops)
	table.clear(strikes)
	table.clear(stuck)
	table.clear(stacksOf)
	for _, spell in SPELLS do
		spell.Clear()
	end
	for player, entry in armed do
		local first = GUNS[ladderOf(player)[1].Gun]
		if entry.Gun ~= first then
			equip(player, entry.CharacterEntity, first)
		else
			ServerNetworkWeapons.Equipped.Fire(player, first.Id, 1)
		end
	end
	-- Whoever held nothing (Disarm) holds the first gun again.
	for _, player in wasDisarmed do
		local characterEntity = getCharacterEntityFromPlayer(player)
		if not armed[player] and characterEntity and World:has(characterEntity, Tags.Alive) then
			equip(player, characterEntity, GUNS[ladderOf(player)[1].Gun])
		end
	end
end

-- A long body's pieces as bodies, each mapped to its entity.
local function addPieces(enemyEntity: jecs.Entity<any>, position: vector, yaw: number, pieces: { TData.TEnemyAimPiece })
	local first = GunsCore.AddPieces(bodies, position :: any, Vector3.new(math.sin(yaw), 0, math.cos(yaw)), pieces)
	for index = first, bodies.Count do
		bodyEntities[index] = enemyEntity
	end
end

-- Every body a shot from `origin` along `direction` could reach: the box around its whole cone, out to `range`.
local function gatherBodies(origin: Vector3, direction: Vector3, range: number, spreadDeg: number, pad: number)
	local finish = origin + direction * range
	local reach = range * math.tan(math.rad(spreadDeg))
	local margin = reach + Tune.MAX_BODY_RADIUS
	table.clear(reusableCandidates)
	EnemiesSpatialHash:QueryAABBAsPoints(
		math.min(origin.X, finish.X) - margin,
		math.min(origin.Z, finish.Z) - margin,
		math.max(origin.X, finish.X) + margin,
		math.max(origin.Z, finish.Z) + margin,
		collect
	)

	-- The box takes in most of the arena for a diagonal shot. A body farther from the shot's line, seen from above, than
	-- the cone's reach plus the widest body and the pad cannot be hit by any pellet: dropped before its reads, its
	-- shape and every pellet's cast (-15% to -56% a shot, same hits: performance/optimization-2026-11-26).
	local originX, originZ = origin.X, origin.Z
	local lineX, lineZ = finish.X - originX, finish.Z - originZ
	local lineSq = lineX * lineX + lineZ * lineZ
	local tube = reach + Tune.MAX_BODY_RADIUS + pad
	local tubeSq = tube * tube

	bodies.Count = 0
	for _, enemyEntity in reusableCandidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local offsetX, offsetZ = position.x - originX, position.z - originZ
		local along = if lineSq > 0 then math.clamp((offsetX * lineX + offsetZ * lineZ) / lineSq, 0, 1) else 0
		local sideX, sideZ = offsetX - lineX * along, offsetZ - lineZ * along
		if sideX * sideX + sideZ * sideZ > tubeSq then continue end
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not enemyData or enemyData.AimPieces then continue end
		local aim = aimShapeOf(enemyData)
		addBody(bodies, position :: any, aim.z, aim.y)
		bodyEntities[bodies.Count] = enemyEntity
	end

	for enemyEntity, position, yaw, pieces in PiecedQuery do
		addPieces(enemyEntity, position, yaw, pieces)
	end

	for enemyEntity, position, yaw, enemyData in HangingQuery do
		local boss = enemyData.Boss
		local pieces = if boss then boss.BroodAimPieces else nil
		if pieces then addPieces(enemyEntity, position, yaw, pieces) end
	end
end

local function addSplash(at: Vector3, radius: number, damage: number, directHit: any)
	table.clear(reusableCandidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius, collect)
	for _, enemyEntity in reusableCandidates do
		if enemyEntity == directHit then continue end
		hitDamage[enemyEntity] = (hitDamage[enemyEntity] or 0) + damage
	end
end

-- What a lob meets between two points (GunsCore.TLobCast): the bodies gathered for its shot, then the arena.
local function lobCast(from: Vector3, offset: Vector3): (number?, RaycastResult?, number)
	local length = offset.Magnitude
	if length < 1e-6 then return nil, nil, 0 end
	local wall, wallDistance = sightCast(from, offset)
	local body, bodyDistance = GunsCore.CastBodies(bodies, from, offset / length, wallDistance, lobPad, -1)
	if body > 0 then return bodyDistance, nil, body end
	if wall then return wallDistance, wall, 0 end
	return nil, nil, 0
end

-- The volley's damage grouped by figure: a body three pellets hit takes one figure, a body one hit another, and each
-- figure is one DamageMultiple. A gun that shoves (TGun.Knockback) shoves each figure's bodies along the shot by the
-- share of the shot they took, after the damage: the dead are gone by then and only what still stands gives ground.
local function payOut(characterEntity: jecs.Entity<any>, gun: TData.TGun, direction: Vector3, isCrit: boolean)
	local used = 0
	for enemyEntity, damage in hitDamage do
		local list = byFigure[damage]
		if not list then
			used += 1
			list = figureLists[used]
			if not list then
				list = {}
				figureLists[used] = list
			end
			byFigure[damage] = list
		end
		list[#list + 1] = enemyEntity
	end

	table.clear(hitDamage)
	local knockback = gun.Knockback
	local shoveFrom = gun.Damage * Tune.KNOCKBACK_MIN_SHARE
	for damage, enemyEntities in byFigure do
		Hit.Multiple(characterEntity, gun, enemyEntities, damage, isCrit)
		if knockback and damage >= shoveFrom then
			EnemyMovementService.Push(enemyEntities, direction, knockback * math.min(damage / gun.Damage, 1))
		end
		table.clear(enemyEntities)
	end

	table.clear(byFigure)
end

-- A jump the bolt can make: no wall between the two bodies' chests.
local function isClearJump(from: Vector3, to: Vector3): boolean
	local up = Vector3.yAxis * Tune.CHAIN_SIGHT_HEIGHT
	return sightCast(from + up, to - from) == nil
end

-- The bolt that stopped in `struck` jumps on (TGun.Chain): the bodies are picked now, before the bolt's own damage
-- (the body it kills is still where it stood), each to take `damage` on its own beat, and every client is told the
-- order to draw it on the same beats.
local function startChain(
	characterEntity: jecs.Entity<any>,
	gun: TData.TGun,
	chain: TData.TGunChain,
	struck: jecs.Entity<any>,
	damage: number,
	isCrit: boolean
)
	local position = EnemyWorld:get(struck, Components.Position)
	if not position then return end

	local start = Vector3.new(position.x, position.y, position.z)
	table.clear(reusableCandidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(start.X, start.Z, chain.Radius * chain.Jumps, collect)
	table.clear(chainPositions)
	table.clear(chainEntities)
	local count = 0
	for _, enemyEntity in reusableCandidates do
		if enemyEntity == struck or EnemyWorld:has(enemyEntity, Tags.Scenery) then continue end
		local feet = EnemyWorld:get(enemyEntity, Components.Position)
		if not feet then continue end
		count += 1
		chainPositions[count] = Vector3.new(feet.x, feet.y, feet.z)
		chainEntities[count] = enemyEntity
	end

	local jumps = GunsCore.ChainOrder(start, chainPositions, chain.Jumps, chain.Radius, chainOrder, isClearJump)
	if jumps == 0 then return end

	local ids = table.create(jumps + 1)
	ids[1] = EnemyWorld:get(struck, Components.InstanceId) or 0
	local now = TimeCore.GameClock
	for hop = 1, jumps do
		local enemyEntity = chainEntities[chainOrder[hop]]
		ids[hop + 1] = EnemyWorld:get(enemyEntity, Components.InstanceId) or 0
		chainHops[#chainHops + 1] = {
			Caster = characterEntity,
			Gun = gun,
			Body = enemyEntity,
			Damage = damage,
			At = now + hop * GunsTune.CHAIN_HOP_SECONDS,
			IsCrit = isCrit,
		}
	end

	local shooterId = World:get(characterEntity, Components.InstanceId)
	if shooterId then ServerNetworkWeapons.Chained.FireAll(shooterId, ids) end
end

-- A shot record to fill in: a landed one's, or a new one. Nothing keeps one past its landing (stepProjectiles).
local function takeProjectile(): TProjectile
	local count = #spareProjectiles
	if count == 0 then return {} :: any end
	local spare = spareProjectiles[count]
	spareProjectiles[count] = nil

	return spare
end

local function shoot(
	characterEntity: jecs.Entity<any>,
	gun: TData.TGun,
	origin: Vector3,
	direction: Vector3,
	aimDistance: number,
	seed: number,
	isFocused: boolean
)
	local pellets = math.min(gun.Pellets, GunsTune.MAX_PELLETS)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local pelletDamage = gun.Damage / gun.Pellets * (if isCrit then GunsCore.CritMultiplier(gun) else 1)
	-- What a blow lands as (the Damage card, equipment), to know which bodies a pellet pulverizes.
	local landedScale = EnemiesService.LandedDamage(characterEntity, 1)
	local pad = gun.HitRadius + GunsTune.LAG_PAD
	local splashRadius = gun.SplashRadius
	local pierce = gun.Pierce or 0
	local pierceKeep = gun.PierceKeep or 1
	local spreadDeg = GunsCore.SpreadDeg(gun, isFocused)
	local lob = gun.Lob
	local gatherDeg = GunsCore.ReachDeg(gun, isFocused)
	gatherBodies(origin, direction, gun.Range, if lob then math.max(gatherDeg, Tune.LOB_GATHER_DEG) else gatherDeg, pad)
	GunsCore.PelletDirections(direction, seed, spreadDeg, pellets, pelletDirections, GunsCore.FanDeg(gun, isFocused))

	local projectileSpeed = gun.ProjectileSpeed
	-- The body the last pellet stopped in (a chain jumps on from it), and where it stopped (a strike lands there).
	local lastStop = nil
	local lastEnd = origin + direction * math.min(aimDistance, gun.Range)
	for pellet = 1, pellets do
		local unit = pelletDirections[pellet]
		-- A lob comes down on the aim (its cone's share of it) and is dealt where its way ends, when it gets there.
		if lob then
			lobPad = pad
			local path = GunsCore.Lob(gun, origin, origin + unit * aimDistance, lobCast)
			local projectile = takeProjectile()
			projectile.Caster = characterEntity
			projectile.Gun = gun
			projectile.At = path.At
			projectile.Body = if path.Body > 0 then bodyEntities[path.Body] else nil
			projectile.Damage = pelletDamage
			projectile.LandAt = TimeCore.GameClock + path.Seconds
			projectile.IsCrit = isCrit
			projectile.IsOnArena = path.Body == 0
			projectiles[#projectiles + 1] = projectile
			continue
		end
		local wall, wallDistance = sightCast(origin, unit * gun.Range)
		local hitCount = GunsCore.CastBodiesAll(bodies, origin, unit, wallDistance, pad, castIndices, castDistances)
		-- A shot that flies stops in the first body in its way, or on the arena, or at the end of its range, and is
		-- dealt there when it arrives.
		if projectileSpeed then
			local distance = if hitCount > 0 then castDistances[1] else wallDistance
			local projectile = takeProjectile()
			projectile.Caster = characterEntity
			projectile.Gun = gun
			projectile.At = origin + unit * distance
			projectile.Body = if hitCount > 0 then bodyEntities[castIndices[1]] else nil
			projectile.Damage = pelletDamage
			projectile.LandAt = TimeCore.GameClock + distance / projectileSpeed
			projectile.IsCrit = isCrit
			projectile.IsOnArena = hitCount == 0 and wall ~= nil
			projectiles[#projectiles + 1] = projectile
			continue
		end
		-- The pellet hurts the first body in its way and the `pierce` behind it, each in full. It stops in the last of
		-- those, or goes on to the arena when it runs out of bodies first (`distance` is then the wall's). A body it
		-- pulverizes costs it no pierce, and it goes on weaker (OVERKILL_PIERCE_KEEP); a beam goes on weaker past every
		-- body (TGun.PierceKeep).
		-- A long body's pieces come one after another along the ray: the body is hit once, and the next piece of it is
		-- no new body to pierce.
		local stoppedIn = nil
		local distance = wallDistance
		local piercesLeft = pierce
		local lastHit = nil
		local dealt = pelletDamage
		for hit = 1, hitCount do
			local enemyEntity = bodyEntities[castIndices[hit]]
			if enemyEntity == lastHit then continue end
			lastHit = enemyEntity
			local total = (hitDamage[enemyEntity] or 0) + dealt
			hitDamage[enemyEntity] = total
			local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth)
			if maxHealth and total * landedScale >= maxHealth * EnemiesService.OVERKILL_DAMAGE_RATIO then
				dealt *= GunsTune.OVERKILL_PIERCE_KEEP
				continue
			end
			if piercesLeft == 0 then
				stoppedIn = enemyEntity
				distance = castDistances[hit]
				break
			end
			piercesLeft -= 1
			dealt *= pierceKeep
		end

		if splashRadius and (stoppedIn or wall) then
			addSplash(origin + unit * distance, splashRadius, pelletDamage * GunsTune.SPLASH_SHARE, stoppedIn)
		end
		lastStop = stoppedIn
		lastEnd = origin + unit * distance
	end

	if projectileSpeed then return end
	local chain = gun.Chain
	if chain and lastStop then startChain(characterEntity, gun, chain, lastStop, pelletDamage * chain.Share, isCrit) end
	local strike = gun.Strike
	if strike and GunsCore.IsStrike(gun, seed) then
		local floor = sightCast(
			lastEnd + Vector3.yAxis * Tune.STRIKE_LOOK_UP,
			-Vector3.yAxis * (Tune.STRIKE_LOOK_UP + Tune.STRIKE_SEARCH)
		)
		strikes[#strikes + 1] = {
			Caster = characterEntity,
			Gun = gun,
			At = if floor then floor.Position else lastEnd,
			Damage = pelletDamage * strike.Share,
			LandAt = TimeCore.GameClock + strike.Delay,
			IsCrit = isCrit,
		}
	end
	payOut(characterEntity, gun, direction, isCrit)
end

-- The aim magnet (TEnemy.IsAimMagnet) `aimPoint` lands in, open to a blow and within `range` of `origin`: it and its
-- piece's middle, or nil.
local function magnetAt(origin: Vector3, aimPoint: Vector3, range: number): (jecs.Entity<any>?, Vector3?)
	local slack = GunsTune.MAGNET_SLACK
	for enemyEntity, position, yaw, pieces in MagnetQuery do
		local feet = position :: any
		local forward = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		if not GunsCore.InPiece(aimPoint, feet, forward, pieces[1], slack) then continue end
		local middle = GunsCore.PieceMiddle(feet, forward, pieces[1])
		if (middle - origin).Magnitude > range + slack then continue end
		return enemyEntity, middle
	end

	return nil, nil
end

-- A shot of `gun` into the aim magnet `magnet` (its piece's middle `at`), round anything in its way: every pellet goes
-- into it, a flying or lobbed one when it would get there. No splash or chain off it: it stands high over the crowd.
local function shootMagnet(
	characterEntity: jecs.Entity<any>,
	gun: TData.TGun,
	origin: Vector3,
	magnet: jecs.Entity<any>,
	at: Vector3
)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local damage = gun.Damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1)
	local speed = gun.ProjectileSpeed
	if gun.Lob or speed then
		local seconds = if gun.Lob
			then GunsCore.LobOnto(gun, origin, at).Seconds
			else (at - origin).Magnitude / (speed :: number)
		local projectile = takeProjectile()
		projectile.Caster = characterEntity
		projectile.Gun = gun
		projectile.At = at
		projectile.Body = magnet
		projectile.Damage = damage
		projectile.LandAt = TimeCore.GameClock + seconds
		projectile.IsCrit = isCrit
		projectile.IsOnArena = false
		projectile.IsMagnet = true
		projectiles[#projectiles + 1] = projectile
		return
	end

	hitDamage[magnet] = damage
	payOut(characterEntity, gun, (at - origin).Unit, isCrit)
end

-- One shot of `gun` (a straight one: no spell) from `origin` at `aimPoint` in `characterEntity`'s name, dealt now as a
-- held gun's is: a mounted gun's (the Crystal Siege's turrets), which fires from its own muzzle on its own clock and is
-- drawn by its event. Its passives are not laid on the record: it is the mount's gun, not the player's.
function WeaponService.ShootFrom(
	characterEntity: jecs.Entity<any>,
	gun: TData.TGun,
	origin: Vector3,
	aimPoint: Vector3,
	seed: number
)
	local toAim = aimPoint - origin
	if toAim.Magnitude < 0.5 or gun.Spell or gun.Lob or gun.ProjectileSpeed then return end
	shoot(characterEntity, gun, origin, toAim.Unit, toAim.Magnitude, seed, false)
end

-- A bolt that sticks gets there (TGun.Stick): the body it stopped in takes its hit, and the bolt joins the shooter's
-- stack in that body (the fuse runs from the stack's first bolt), or sticks alone in the arena. One that stopped in
-- nothing (its range ran out in the air) is spent.
local function stickBolt(projectile: TProjectile, stick: TData.TGunStick)
	local caster, body = projectile.Caster, projectile.Body
	local blow = stick.Damage * (if projectile.IsCrit then GunsCore.CritMultiplier(projectile.Gun) else 1)
	local now = TimeCore.GameClock
	if not body or not EnemyWorld:contains(body) then
		if not projectile.IsOnArena then return end
		stuck[#stuck + 1] = {
			Caster = caster,
			Gun = projectile.Gun,
			Body = nil,
			At = projectile.At,
			Bolts = 1,
			Blow = blow,
			IsCrit = projectile.IsCrit,
			BlowAt = CrossbowCore.BlowAt(stick, now),
		}
		return
	end

	-- Read before the hit: a body the hit kills is gone from the world after it, and its bolts blow where it fell.
	local feet = EnemyWorld:get(body, Components.Position)
	one[1] = body
	Hit.Multiple(caster, projectile.Gun, one, projectile.Damage, projectile.IsCrit)

	local stacks = stacksOf[caster]
	if not stacks then
		stacks = {}
		stacksOf[caster] = stacks
	end
	local stack = stacks[body]
	if stack then
		stack.Bolts += 1
		stack.Blow += blow
		stack.IsCrit = stack.IsCrit or projectile.IsCrit
		return
	end
	stack = {
		Caster = caster,
		Gun = projectile.Gun,
		Body = body,
		At = if feet then Vector3.new(feet.x, feet.y, feet.z) else projectile.At,
		Bolts = 1,
		Blow = blow,
		IsCrit = projectile.IsCrit,
		BlowAt = CrossbowCore.BlowAt(stick, now),
	}
	stacks[body] = stack
	stuck[#stuck + 1] = stack
end

-- The dome `caster` stands in, if any: a blast inside never shoves bodies outside it.
local function casterShelter(caster: jecs.Entity<any>): domes.TDome?
	if not domes.IsAny() or not World:contains(caster) then return nil end
	local root = World:get(caster, Components.HumanoidRootPart)
	return if root then domes.Around(root.Position) else nil
end

-- A shot in flight gets there: the body it stopped in takes its damage if it is still in the blast, everything else
-- in it GunsCore's share, and each survivor is shoved straight away from it (TGun.Knockback).
local function land(projectile: TProjectile)
	local stick = projectile.Gun.Stick
	if stick then
		stickBolt(projectile, stick)
		return
	end
	local gun, at = projectile.Gun, projectile.At
	-- No blast (the Flare Gun's): the body it stopped in takes it wherever it has walked to, stuck in it. Nor round an
	-- aim magnet, high over the crowd: the blast's flat search would reach the bodies under it.
	if not gun.SplashRadius or projectile.IsMagnet then
		local body = projectile.Body
		if not body or not EnemyWorld:contains(body) then return end
		hitDamage[body] = projectile.Damage
		payOut(projectile.Caster, gun, Vector3.zero, projectile.IsCrit)
		return
	end
	local radius = gun.SplashRadius or 0
	table.clear(reusableCandidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius, collect)
	for _, enemyEntity in reusableCandidates do
		local isStruck = enemyEntity == projectile.Body
		hitDamage[enemyEntity] = if isStruck then projectile.Damage else projectile.Damage * GunsTune.SPLASH_SHARE
	end

	local knockback = gun.Knockback
	if not knockback then
		payOut(projectile.Caster, gun, Vector3.zero, projectile.IsCrit)
		return
	end

	-- The survivors are shoved after the damage, as payOut's own shove is: the dead are gone by then.
	table.clear(blastBodies)
	table.move(reusableCandidates, 1, #reusableCandidates, 1, blastBodies)
	payOut(projectile.Caster, gun, Vector3.zero, projectile.IsCrit)
	local shelter = casterShelter(projectile.Caster)
	local falloff = (1 - Tune.BLAST_SHOVE_EDGE) / math.max(radius, 1)
	for _, enemyEntity in blastBodies do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position or (shelter and not domes.Holds(shelter, position)) then continue end
		local away = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		local distance = away.Magnitude
		if distance < 0.1 then away = Vector3.xAxis end
		one[1] = enemyEntity
		EnemyMovementService.Push(one, away, knockback * (1 - math.min(distance * falloff, 1 - Tune.BLAST_SHOVE_EDGE)))
	end
end

local function stepProjectiles(now: number)
	for index = #projectiles, 1, -1 do
		local projectile = projectiles[index]
		if now < projectile.LandAt then continue end
		projectiles[index] = projectiles[#projectiles]
		projectiles[#projectiles] = nil
		-- A caster gone (left, or its character removed) deals nothing: its Gold and kills have nobody to go to.
		if World:contains(projectile.Caster) then land(projectile) end
		-- land copies what it keeps (a stuck bolt's stack): the record is free once it returns.
		table.clear(projectile)
		spareProjectiles[#spareProjectiles + 1] = projectile
	end
end

-- A stack's bolts blow as one: the body they are in takes the whole blow if it still stands, everything else within the
-- stack's radius GunsCore's share of it, and each survivor is shoved straight out of it, harder near its middle.
local function blowStack(stack: TStuck)
	local gun, at = stack.Gun, stack.At
	local stick = gun.Stick :: TData.TGunStick
	local radius = CrossbowCore.Radius(stick, stack.Bolts)
	table.clear(reusableCandidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius, collect)
	for _, enemyEntity in reusableCandidates do
		hitDamage[enemyEntity] = if enemyEntity == stack.Body then stack.Blow else stack.Blow * GunsTune.SPLASH_SHARE
	end

	table.clear(blastBodies)
	table.move(reusableCandidates, 1, #reusableCandidates, 1, blastBodies)
	payOut(stack.Caster, gun, Vector3.zero, stack.IsCrit)
	local shelter = casterShelter(stack.Caster)
	local falloff = (1 - Tune.BLAST_SHOVE_EDGE) / math.max(radius, 1)
	for _, enemyEntity in blastBodies do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position or (shelter and not domes.Holds(shelter, position)) then continue end
		local away = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		local distance = away.Magnitude
		if distance < 0.1 then away = Vector3.xAxis end
		one[1] = enemyEntity
		EnemyMovementService.Push(
			one,
			away,
			stick.Knockback * (1 - math.min(distance * falloff, 1 - Tune.BLAST_SHOVE_EDGE))
		)
	end
end

-- Each stack follows the body it is in while that stands, and blows on its fuse. A caster gone deals nothing.
local function stepStuck(now: number)
	for index = #stuck, 1, -1 do
		local stack = stuck[index]
		local body = stack.Body
		if body and EnemyWorld:contains(body) then
			local feet = EnemyWorld:get(body, Components.Position)
			if feet then stack.At = Vector3.new(feet.x, feet.y, feet.z) end
		end
		if now < stack.BlowAt then continue end
		stuck[index] = stuck[#stuck]
		stuck[#stuck] = nil
		local stacks = stacksOf[stack.Caster]
		if stacks and body then
			stacks[body] = nil
			if next(stacks) == nil then stacksOf[stack.Caster] = nil end
		end
		if World:contains(stack.Caster) then blowStack(stack) end
	end
end

-- A thunder strike comes down: everything within its radius across the floor takes its blow, and each survivor is
-- shoved straight out of it.
local function landStrike(struck: TStrike)
	local at, settings = struck.At, struck.Gun.Strike :: TData.TGunStrike
	table.clear(reusableCandidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, settings.Radius, collect)
	for _, enemyEntity in reusableCandidates do
		hitDamage[enemyEntity] = struck.Damage
	end

	table.clear(blastBodies)
	table.move(reusableCandidates, 1, #reusableCandidates, 1, blastBodies)
	payOut(struck.Caster, struck.Gun, Vector3.zero, struck.IsCrit)
	local shelter = casterShelter(struck.Caster)
	for _, enemyEntity in blastBodies do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position or (shelter and not domes.Holds(shelter, position)) then continue end
		local away = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		if away.Magnitude < 0.1 then away = Vector3.xAxis end
		one[1] = enemyEntity
		EnemyMovementService.Push(one, away, settings.Knockback)
	end
end

local function stepStrikes(now: number)
	for index = #strikes, 1, -1 do
		local struck = strikes[index]
		if now < struck.LandAt then continue end
		strikes[index] = strikes[#strikes]
		strikes[#strikes] = nil
		if World:contains(struck.Caster) then landStrike(struck) end
	end
end

-- A chain's jumps come due: each body still there takes its blow. A caster gone deals nothing.
local function stepChains(now: number)
	for index = #chainHops, 1, -1 do
		local hop = chainHops[index]
		if now < hop.At then continue end
		chainHops[index] = chainHops[#chainHops]
		chainHops[#chainHops] = nil
		if not World:contains(hop.Caster) or not EnemyWorld:contains(hop.Body) then continue end
		one[1] = hop.Body
		Hit.Multiple(hop.Caster, hop.Gun, one, hop.Damage, hop.IsCrit)
	end
end

-- Every armed character's look, from the camera sync. The records are reused: Blink writes them out on the call.
local function sendAims()
	local count = 0
	for player, entry in armed do
		local instanceId = World:get(entry.CharacterEntity, Components.InstanceId)
		local look = AOIService.GetCameraLook(player)
		if not instanceId or not look then continue end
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

-- The intent only: where the crosshair was. The guards are this side's: a standing character holding this gun, not
-- picking an upgrade (it cannot be hurt meanwhile), its rate, the match not paused. The shot leaves from the server's
-- head, never a point the client names.
-- `isFocused` is taken as said: it is a held button, with nothing here to check it against, and all it does is
-- narrow the shot's cone.
ClientNetworkWeapons.Fire.On(function(player: Player, aimPoint: Vector3, isFocused: boolean)
	local entry = armed[player]
	if not entry or entry.IsEmpty or TimeCore.IsPaused then return end
	if not isRealPoint(aimPoint) then return end
	-- A dragon holds no gun.
	if Form.Is(player) then return end
	local characterEntity = entry.CharacterEntity
	if not World:contains(characterEntity) or not World:has(characterEntity, Tags.Alive) then return end
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	if not root or entry.Tool.Parent ~= root.Parent or bodyWatch.IsOut(player) then return end
	local now = TimeCore.GameClock
	-- A timed press (the Boulder's): the throw the first press of a rock inside its window made, judged from when this
	-- side took the last shot, so the ping falls out. Any other press before the shot is allowed spends the rock's one.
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
	-- Inside a dome, a shot's head (if poking past the curve) and aim stay inside it so every gun and spell collides
	-- with its inner wall instead of passing through.
	local shelter = if domes.IsAny() then domes.Around(root.Position) else nil
	if shelter then
		if not domes.Holds(shelter, origin) then
			local out = origin - shelter.Center
			local r = out.Magnitude
			origin = if r > 1e-4 then shelter.Center + out * (math.max(shelter.Radius - 0.15, 0) / r) else root.Position
		end
		aimPoint = domes.ClipTo(shelter, origin, aimPoint, 0.05) :: any
	end
	local toAim = aimPoint - origin
	if toAim.Magnitude < 0.5 then return end
	local boost = lentGuns.BoostOf(player, entry.Gun.Id)
	local rate = 1 + passives.Get(player, "FireRate") + (if boost then boost.Passives.FireRate or 0 else 0)
	entry.Interval = entry.Gun.FireInterval / rate
	entry.ShotAt = now
	entry.IsPressSpent = false
	entry.NextShotAt = now + entry.Interval * Tune.RATE_TOLERANCE
	entry.ShotCount = (entry.ShotCount + 1) % 65536

	-- As the shooter holds it: its level, their passives and marks on it, as every client draws it (PassivesCore.Shape),
	-- from the shot's own record (a Potion Flask's throw is its potion's kind: FlaskCore.ShotRecord).
	local instanceId = World:get(characterEntity, Components.InstanceId)
	local record = FlaskCore.ShotRecord(entry.Gun, entry.ShotCount, instanceId or 0)
	local gun = passives.Shape(player, record, levelScaleOf(player, entry.Gun))
	local spell = gun.Spell
	-- The Drum Sticks rest a beat after the skull.
	if spell == "Drum" then
		entry.Interval = DrumCore.Take(entry, gun, isFocused, now, entry.Interval, Tune.RATE_TOLERANCE)
		entry.NextShotAt = now + entry.Interval * Tune.RATE_TOLERANCE
	end
	local magnet, magnetPoint = nil, nil
	if not spell then
		magnet, magnetPoint = magnetAt(origin, aimPoint, gun.Range)
	end
	if spell then
		-- A special melee weapon's flag is its client's word that this is the big move: its rule grants it on its own count.
		local isAsked = if spell == "Special" then isFocused else isTimed
		SPELLS[spell :: TData.TGunSpell].Cast(characterEntity, gun, origin, aimPoint, entry.ShotCount, isAsked)
	elseif magnet and magnetPoint then
		shootMagnet(characterEntity, gun, origin, magnet, magnetPoint)
	else
		shoot(characterEntity, gun, origin, toAim.Unit, toAim.Magnitude, entry.ShotCount, isFocused)
	end

	if instanceId then
		-- A charged shot ends its charge: everybody else draws the shot instead (Weapons.Charging).
		charging[player] = nil
		-- A spell's shot has no focus to draw: a Boulder's flag says whether it was timed (drawn bigger).
		local flag = if spell == "Boulder" then isTimed else isFocused
		ServerNetworkWeapons.Shot.FireExcept(player, instanceId, aimPoint, entry.ShotCount, flag)
	end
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

-- Buys the next step of the ladder. The guards are the purse's and the body's: a standing character holding a gun,
-- a next step whose gun can be built, and its Gold, taken in the same step that hands the gun over.
ClientNetworkWeapons.Upgrade.On(function(player: Player)
	WeaponService.Upgrade(player)
end)

-- A character is armed once every client knows its id, so the gun's shots can name it.
CharacterService.OnCharacterReady:Connect(function(characterEntity: jecs.Entity<any>, player: Player)
	local gun = ownGun(player)
	if gun then equip(player, characterEntity, gun) end
end)

-- The ladder comes from the lobby loadout, which cannot change during the match. A character armed before the profile
-- loaded holds the starter: it takes its own ladder's gun of the same step, unless it chose one (the console).
WeaponService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end

	loadouts[player] = profile.Loadout
	makeLadder(player, profile.Loadout)
	-- The new client hears the others' too.
	for other, otherLadder in ladders do
		if other == player then continue end
		local otherIds, otherLooks = ladderWire(other, otherLadder)
		ServerNetworkWeapons.Ladder.Fire(player, other, otherIds, otherLooks)
	end

	local ladder = ladderOf(player)
	local entry = armed[player]
	-- Back in the run they bought a weapon for: it is theirs still.
	if runGuns[player.UserId] then steps[player] = #ladder end
	if not entry or lent[player] or chosen[player] or steps[player] == 0 then return end
	local gun = GUNS[ladder[steps[player] or 1].Gun]
	if entry.Gun ~= gun or lookOf(player, gun) ~= 0 then equip(player, entry.CharacterEntity, gun) end
end :: TPlayerEvents.OnDataLoaded

-- What players carry took a switch, as a run starts (SwitchesCore.Settle): a tier whose pick is switched off ends on its
-- starter, or on the pick again. ResetRun, right after, puts each ladder's first step in hand.
SwitchesCore.ObserveHeld(function()
	for player, loadout in loadouts do
		makeLadder(player, loadout)
	end
end)

WeaponService.OnCharacterRemoving = function(character)
	local player = Players:GetPlayerFromCharacter(character)
	if not player then return end
	armed[player] = nil
	focused[player] = nil
	charging[player] = nil
end

WeaponService.OnPlayerDisconnected = function(player: Player)
	armed[player] = nil
	lent[player] = nil
	lentGuns.Clear(player)
	focused[player] = nil
	charging[player] = nil
	chosen[player] = nil
	steps[player] = nil
	runLevels[player] = nil
	ladders[player] = nil
	loadouts[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

RunService.Heartbeat:Connect(function(dt: number)
	if not TimeCore.IsPaused then
		local now = TimeCore.GameClock
		local gameDt = TimeCore.GetDeltaTime(dt)
		for _, spell in SPELLS do
			spell.Step(now, gameDt)
		end
		if #projectiles > 0 then stepProjectiles(now) end
		if #stuck > 0 then stepStuck(now) end
		if #chainHops > 0 then stepChains(now) end
		if #strikes > 0 then stepStrikes(now) end
	end

	aimsAccumulator += dt
	if aimsAccumulator < 1 / Tune.AIMS_PER_SECOND then return end
	aimsAccumulator = 0
	sendAims()
end)

return Ignis.Register(WeaponService)
