-- The Crusher (PlanEvents.md section 6, item 22): a press falls from space near the party, its plate warned on the
-- floor, and lands plate first (a crush of its own, paying nothing). Then it hovers, its plate raised over a square the
-- crowd walks under, and makes SLAMS slams: each time its gauge fills it is armed, its button on top lit, and the first
-- blow on the button slams the plate (left unshot it slams on its own). Every monster under it is crushed, its kills
-- the shooter's, and the more there were at once, the more Gold and Gems it squeezes out to every player
-- (Utils/crusherTune's curve). A player under it loses about half their health and is pancaked, never killed. One event
-- at a time: EventsService (init) schedules it and steps it, and it never runs with a boss (a boss due waits for it).
-- Its button is one body out of the cap (RoundService.MakeRoom), a prop that pays nothing (Tags.Cursed).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.Parent.Parent.CharacterService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local FeatsService = require(script.Parent.Parent.Parent.FeatsService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local crusherTune = require(ReplicatedStorage.Shared.Utils.crusherTune)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local mapRoom = require(script.Parent.Parent.Parent.Parent.Utils.mapRoom)
local Shares = require(script.Parent.Parent.Shares)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)

local ServerNetworkEvents = Network.Server.Events

local BUTTON = DataCore.Enemies.ById[EEnemiesIds.CrusherButton]
-- Its slams pay, all told at FULL bodies a slam, the Gold Zombie's jackpot and GEMS_SHARE of a Gem Zombie's for the
-- same wave and party (RoundCore.GetTreasurePot), as the other events do (Balance.md section 9).
local GOLD_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local GEM_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()
local Size = crusherTune.Size
local Timing = crusherTune.Timing
-- Its spot's distances below are its file's, drawn this many times bigger (crusherTune).
local SCALE = crusherTune.SCALE

local Tune = table.freeze({
	-- The first wave it can come on.
	FIRST_ROUND = 5,
	-- Where it lands: SPOT_MIN to SPOT_MAX studs from a random standing player, its whole square and CLEAR more clear of
	-- every one, on floor some player reaches that runs level (within LEVEL) under all of its plate, sampled every
	-- SAMPLE studs; tried SPOT_TRIES times.
	SPOT_MIN = 18 * SCALE,
	SPOT_MAX = 38 * SCALE,
	CLEAR = 3 * SCALE,
	LEVEL = 1.6,
	SAMPLE = 2.5,
	SPOT_TRIES = 30,
	-- A floor is looked for on the nav grid from FLOOR_LOOK over the height asked, and kept within FLOOR_DROP of it.
	FLOOR_LOOK = 3,
	FLOOR_DROP = 8,
	-- Its room must be clear of the map's parts (mapRoom) from ROOM_LIFT over its floor.
	ROOM_LIFT = 1.5,
	-- A player under a crush loses HURT_SHARE of their max health, never the last of it.
	HURT_SHARE = 0.5,
	-- Its kills are an overkill (each body bursts): this many times the toughest one's health.
	CRUSH_OVERKILL = 5,
	-- Its Gems are GEMS_SHARE of a Gem Zombie's.
	GEMS_SHARE = 0.6,
	-- The bodies under it are counted for the clients at most this often while it hovers.
	COUNT_SECONDS = 0.2,
})

local Crusher = {}

-- Its place among the run's events (Types.TEventKind): the four picked on 2026-12-11 share a group, so none follows
-- another.
Crusher.Name = "Crusher"
Crusher.Group = "Picked"
Crusher.FirstRound = Tune.FIRST_ROUND
Crusher.Events = table.freeze({ EEventsIds.Crusher })

-- How it ended (Events.CrusherEnded).
local EOutcome = table.freeze({
	Done = 0,
	Recalled = 1,
	Gone = 2,
})

-- Game seconds its end's show plays once it is over, for Settles (its plate pulled in and the press lifted most of the
-- way off). Gone: none.
local SETTLE_SECONDS: { [number]: number } = table.freeze({
	[EOutcome.Done] = 3,
	[EOutcome.Recalled] = 3,
})

-- Where it is in its loop: falling to its landing; holding its plate down after a crush, then rising and charging
-- (Cycle: armed at ArmedAt, slamming on its own at AutoAt); winding up to a slam (at ImpactAt).
type TPhase = "Falling" | "Holding" | "Cycle" | "Winding"

type TCrusher = {
	At: vector,
	Phase: TPhase,
	LandsAt: number,
	-- Game clock: when its plate lets go of the floor, when it is armed, when it slams on its own, when a slam lands.
	HoldEndsAt: number,
	ArmedAt: number,
	AutoAt: number,
	ImpactAt: number,
	-- Slams made (its landing not counted).
	Slams: number,
	-- Its button (nil when there was no room for it: it only slams on its own) and whether it is lit (open to a blow),
	-- and the character that shot it for the slam winding up (its kills are theirs; nil: on its own).
	Button: jecs.Entity<any>?,
	IsLit: boolean,
	Shooter: jecs.Entity<any>?,
	-- What a slam pays at FULL bodies.
	SlamGold: number,
	SlamGems: number,
	PartySize: number,
	Complete: (player: Player) -> (),
	PaidGold: { [Player]: number },
	PaidGems: { [Player]: number },
	-- The count last sent, and the seconds since.
	SentCount: number,
	CountAccumulator: number,
}

local active: TCrusher? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
local random = Random.new()
local reusableBodies: { jecs.Entity<any> } = {}
local reusableCrushed: { jecs.Entity<any> } = {}
local reusablePancaked: { Player } = {}
local reusableTakers: { Player } = {}
local reusableGold: { number } = {}
local reusableGems: { number } = {}
local reusableShooter: { Player } = {}

function Crusher.Running(): number?
	return if active then EEventsIds.Crusher else nil
end

function Crusher.Settles(): number
	return settlesAt
end

-- A random standing player's feet, or nil with nobody standing.
local function anyFeet(): vector?
	local count = 0
	local picked: Vector3? = nil
	for _, root in CharactersQuery do
		count += 1
		if random:NextInteger(1, count) == 1 then picked = root.Position end
	end
	if not picked then return nil end
	return vector.create(picked.X, picked.Y, picked.Z)
end

-- The floor at `x`, `z` near height `y` on the nav grid, or nil off it (or with no grid).
local function floorNear(x: number, y: number, z: number): vector?
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return nil end
	local node = ArenaCore.NodeAt(nav, x, y + Tune.FLOOR_LOOK, z, 0)
	if node == ArenaCore.NO_NODE then return nil end
	local height = ArenaCore.NodeHeight(nav, node)
	if math.abs(height - y) > Tune.FLOOR_DROP then return nil end
	return vector.create(x, height, z)
end

-- Whether some player's field reaches `node`.
local function isNodeReached(node: number): boolean
	for _, field in NavService.CharacterFields do
		if field.IsReady and buffer.readu32(field.Dist, node * 4) ~= NavService.INF then return true end
	end

	return false
end

-- Whether its plate's whole square over `at` is floor some player reaches, level within LEVEL: the crowd walks under
-- all of it, and nothing stands on a ledge out of its reach.
local function isGoodFloor(at: vector): boolean
	local nav = ArenaCore.Nav
	if not nav then return true end
	local half = Size.PLATE_HALF
	local steps = math.floor(half / Tune.SAMPLE)
	for ix = -steps, steps do
		for iz = -steps, steps do
			local x, z = at.x + ix * Tune.SAMPLE, at.z + iz * Tune.SAMPLE
			local node = ArenaCore.NodeAt(nav, x, at.y + Tune.LEVEL, z, 0)
			if node == ArenaCore.NO_NODE then return false end
			if math.abs(ArenaCore.NodeHeight(nav, node) - at.y) > Tune.LEVEL then return false end
			if not isNodeReached(node) then return false end
		end
	end

	return true
end

-- Whether every standing player stands outside its square, CLEAR more (it lands plate first).
local function isClear(at: vector): boolean
	local reach = Size.PLATE_HALF + Tune.CLEAR
	for _, root in CharactersQuery do
		local position = root.Position
		if math.abs(position.X - at.x) < reach and math.abs(position.Z - at.z) < reach then return false end
	end

	return true
end

-- Where it lands: round a random standing player, clear of every one, on level floor with room for all of it. nil when
-- none is found.
local function pickSpot(): vector?
	local room = Vector3.new(Size.PLATE_HALF * 2, Size.ROOM_TALL, Size.PLATE_HALF * 2)
	for _ = 1, Tune.SPOT_TRIES do
		local feet = anyFeet()
		if not feet then return nil end
		local angle = random:NextNumber(0, 2 * math.pi)
		local reach = random:NextNumber(Tune.SPOT_MIN, Tune.SPOT_MAX)
		local at = floorNear(feet.x + math.cos(angle) * reach, feet.y, feet.z + math.sin(angle) * reach)
		if not at or not isClear(at) or not isGoodFloor(at) then continue end
		if mapRoom.IsClear(at, room, Tune.ROOM_LIFT) then return at end
	end

	return nil
end

-- Drops it now, to land near the party. Returns whether it did: not with one running, with nobody standing, or with no
-- open floor found. `complete` is told of each player it paid as it ends, unless the run ended with it.
function Crusher.Start(complete: (player: Player) -> ()): boolean
	if active then return false end
	local at = pickSpot()
	if not at then return false end

	local now = TimeCore.GameClock
	active = {
		At = at,
		Phase = "Falling",
		LandsAt = now + Timing.FALL,
		HoldEndsAt = math.huge,
		ArmedAt = math.huge,
		AutoAt = math.huge,
		ImpactAt = math.huge,
		Slams = 0,
		Button = nil,
		IsLit = false,
		Shooter = nil,
		SlamGold = 0,
		SlamGems = 0,
		PartySize = 1,
		Complete = complete,
		PaidGold = {},
		PaidGems = {},
		SentCount = -1,
		CountAccumulator = 0,
	}
	mapRoom.Hold(Crusher.Name, at, Size.PLATE_HALF * math.sqrt(2))
	ServerNetworkEvents.CrusherFalling.FireAll(at :: any, Timing.FALL)
	return true
end

-- Its button immune (unlit) or open to the next blow (lit).
local function light(crusher: TCrusher, isLit: boolean)
	crusher.IsLit = isLit
	local button = crusher.Button
	if not button or not EnemyWorld:contains(button) then return end
	if isLit then
		EnemyWorld:remove(button, Components.Immunity)
		return
	end
	EnemyWorld:set(button, Components.Immunity, math.huge)
	local maxHealth = EnemyWorld:get(button, Components.MaxHealth)
	if maxHealth then EnemyWorld:set(button, Components.CurrentHealth, maxHealth) end
end

-- Sends a cycle's start (or where it stands, to one player who came in on it): the slams made, game seconds until it
-- is armed and until it slams on its own.
local function sendCycle(crusher: TCrusher, player: Player?, isShown: boolean)
	local now = TimeCore.GameClock
	local armedIn = math.max(crusher.ArmedAt - now, 0)
	local autoIn = math.max(crusher.AutoAt - now, 0)
	-- Holding its plate down (a player came in on it): the next cycle as it will come.
	if crusher.Phase == "Holding" then
		armedIn = math.max(crusher.HoldEndsAt - now, 0) + Timing.RISE + Timing.CHARGE
		autoIn = armedIn + Timing.ARMED
	elseif crusher.Phase == "Winding" then
		armedIn, autoIn = 0, math.max(crusher.ImpactAt - now, 0)
	end
	if player then
		ServerNetworkEvents.CrusherCycle.Fire(
			player,
			crusher.At :: any,
			crusher.Slams,
			Timing.SLAMS,
			armedIn,
			autoIn,
			isShown
		)
		return
	end
	ServerNetworkEvents.CrusherCycle.FireAll(crusher.At :: any, crusher.Slams, Timing.SLAMS, armedIn, autoIn, isShown)
end

-- Catches a player who came into the run up on it: falling, or hovering (shown at once).
function Crusher.SendState(player: Player)
	local crusher = active
	if not crusher then return end
	if crusher.Phase == "Falling" then
		ServerNetworkEvents.CrusherFalling.Fire(
			player,
			crusher.At :: any,
			math.max(crusher.LandsAt - TimeCore.GameClock, 0)
		)
		return
	end
	sendCycle(crusher, player, true)
	ServerNetworkEvents.CrusherCount.Fire(player, math.max(crusher.SentCount, 0))
end

-- Ends it now, as `outcome` says, telling each player what it paid them: its button taken away.
local function finish(crusher: TCrusher, outcome: number)
	active = nil
	mapRoom.Free(Crusher.Name)
	settlesAt = TimeCore.GameClock + (SETTLE_SECONDS[outcome] or 0)
	local button = crusher.Button
	crusher.Button = nil
	if button and EnemyWorld:contains(button) then EnemiesService.Remove(button, true) end
	for _, player in Players:GetPlayers() do
		local gold, gems = crusher.PaidGold[player] or 0, crusher.PaidGems[player] or 0
		ServerNetworkEvents.CrusherEnded.Fire(player, outcome, math.min(gold, 65535), math.min(gems, 65535))
		if outcome ~= EOutcome.Gone and gold + gems > 0 then crusher.Complete(player) end
	end
end

-- Nothing left to crush: a slam on nobody pays nothing, so it is over as its plate next lets go of the floor.
function Crusher.Hurry()
	local crusher = active
	if crusher and crusher.Phase == "Cycle" then finish(crusher, EOutcome.Done) end
end

-- Recalled now, what it paid kept (the console's `event clear`).
function Crusher.Sink()
	local crusher = active
	if crusher then finish(crusher, EOutcome.Recalled) end
end

-- The run ended: it is gone at once.
function Crusher.Stop()
	local crusher = active
	if crusher then finish(crusher, EOutcome.Gone) end
	settlesAt = 0
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- Whether `position` is under its plate: inside its square (PLATE_PAD wider) and between CRUSH_BELOW under its floor
-- and the plate's raised bottom over it.
local function isUnder(crusher: TCrusher, x: number, y: number, z: number): boolean
	local reach = Size.PLATE_HALF + Size.PLATE_PAD
	local at = crusher.At
	if math.abs(x - at.x) > reach or math.abs(z - at.z) > reach then return false end
	local over = y - at.y
	return over >= -Size.CRUSH_BELOW and over <= Size.PLATE_UP
end

-- The wave's bodies under its plate now into `out` (never an event's body or a boss): how many.
local function bodiesUnder(crusher: TCrusher, out: { jecs.Entity<any> }): number
	table.clear(reusableBodies)
	table.clear(out)
	local at = crusher.At
	-- The circle round its square's corners, then the square itself.
	EnemiesSpatialHash:QueryRadius(at.x, at.z, (Size.PLATE_HALF + Size.PLATE_PAD) * 1.42, collectBody)
	local count = 0
	for _, enemyEntity in reusableBodies do
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not enemyData or not position or enemyData.IsProp or enemyData.Treasure ~= nil then continue end
		if EnemyWorld:has(enemyEntity, Tags.Boss) or not isUnder(crusher, position.x, position.y, position.z) then
			continue
		end
		count += 1
		out[count] = enemyEntity
	end
	table.clear(reusableBodies)

	return count
end

-- Every standing player under its plate hurt HURT_SHARE of their max health, never past their last point, into
-- `reusablePancaked`.
local function pancake(crusher: TCrusher)
	table.clear(reusablePancaked)
	for characterEntity, root in CharactersQuery do
		local feet = root.Position
		if not isUnder(crusher, feet.X, feet.Y - 3, feet.Z) then continue end
		local player = Shares.PlayerOf(characterEntity)
		if not player then continue end
		reusablePancaked[#reusablePancaked + 1] = player
		local health = World:get(characterEntity, Components.CurrentHealth) or 0
		local maxHealth = World:get(characterEntity, Components.MaxHealth) or health
		local hurt = math.min(maxHealth * Tune.HURT_SHARE, health - 1)
		if hurt > 0 then CharacterService.Damage(characterEntity, hurt, nil) end
	end
end

-- A slam's pay for `count` bodies, to every player alike, into the reusable lists; each credited.
local function pay(crusher: TCrusher, count: number)
	table.clear(reusableTakers)
	table.clear(reusableGold)
	table.clear(reusableGems)
	local share = crusherTune.Share(count)
	if share <= 0 then return end
	local party = math.max(crusher.PartySize, 1)
	local gold = math.max(math.floor(crusher.SlamGold * share / party), 1)
	local gems = math.floor(crusher.SlamGems * share / party)

	local taken = 0
	for _, player in Players:GetPlayers() do
		EconomyService.AddGold(player, gold, EEconomySources.Event)
		local paidGems = if gems > 0 then EconomyService.AddGameplayGems(player, gems, EEconomySources.Event) else 0
		crusher.PaidGold[player] = (crusher.PaidGold[player] or 0) + gold
		crusher.PaidGems[player] = (crusher.PaidGems[player] or 0) + paidGems
		taken += 1
		reusableTakers[taken] = player
		reusableGold[taken] = math.min(gold, 65535)
		reusableGems[taken] = math.min(paidGems, 65535)
	end
end

-- Its plate hits the floor (slam `slam`, 0 its landing): the bodies under it crushed (the shooter's kills), the players
-- under it pancaked, and a slam's pay squeezed out by how many it caught.
local function crush(crusher: TCrusher, slam: number, now: number)
	local count = bodiesUnder(crusher, reusableCrushed)
	if count > 0 then
		local toughest = 0
		for _, enemyEntity in reusableCrushed do
			toughest = math.max(toughest, EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0)
		end
		local shooter = crusher.Shooter
		local inflictor = if shooter and World:contains(shooter) then shooter else nil
		EnemiesService.KillMultiple(inflictor, reusableCrushed, toughest * Tune.CRUSH_OVERKILL)
		local shotBy = if inflictor and slam > 0 then getPlayerFromCharacterEntity(inflictor) else nil
		if shotBy then FeatsService.Reach(shotBy, EFeats.Crushed, count) end
	end
	table.clear(reusableCrushed)
	pancake(crusher)
	if slam > 0 then
		pay(crusher, count)
	else
		table.clear(reusableTakers)
		table.clear(reusableGold)
		table.clear(reusableGems)
	end
	ServerNetworkEvents.CrusherImpact.FireAll(
		slam,
		math.min(count, 65535),
		reusablePancaked,
		reusableTakers,
		reusableGold,
		reusableGems
	)
	table.clear(reusablePancaked)

	crusher.Shooter = nil
	crusher.Phase = "Holding"
	crusher.HoldEndsAt = now + Timing.HOLD
	crusher.SentCount = -1
end

-- Down: its pay set for the wave and party, its button on its top (if there is room for it), its landing's crush.
local function land(crusher: TCrusher, now: number)
	local round = math.max(RoundService.Round, 1)
	local players = math.max(#Players:GetPlayers(), 1)
	crusher.PartySize = players
	local goldPot = if GOLD_PRIZE and GOLD_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GOLD_PRIZE.Treasure, round, players)
		else 0
	local gemPot = if GEM_PRIZE and GEM_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GEM_PRIZE.Treasure, round, players) * Tune.GEMS_SHARE
		else 0
	crusher.SlamGold = goldPot / Timing.SLAMS
	crusher.SlamGems = gemPot / Timing.SLAMS

	if BUTTON and RoundService.MakeRoom(1) then
		local instanceId, entity = EnemiesService.Spawn(BUTTON.Id, crusher.At, 1, 1, 1)
		if instanceId and entity then
			EnemyWorld:add(entity, Tags.Cursed)
			EnemyWorld:add(entity, Tags.Rooted)
			EnemiesService.ShowBodyToEveryone(instanceId)
			crusher.Button = entity
			light(crusher, false)
		end
	end
	crush(crusher, 0, now)
end

-- A new cycle from its plate's letting go: rising, charging, armed, slamming on its own.
local function beginCycle(crusher: TCrusher, now: number)
	crusher.Phase = "Cycle"
	crusher.ArmedAt = now + Timing.RISE + Timing.CHARGE
	crusher.AutoAt = crusher.ArmedAt + Timing.ARMED
	crusher.CountAccumulator = 0
	sendCycle(crusher, nil, false)
end

-- It slams: the button is struck (by `shooter`'s character, nil on its own), and the plate lands WINDUP later.
local function trigger(crusher: TCrusher, shooter: jecs.Entity<any>?, now: number)
	light(crusher, false)
	crusher.Phase = "Winding"
	crusher.ImpactAt = now + Timing.WINDUP
	crusher.Shooter = shooter
	crusher.Slams += 1
	table.clear(reusableShooter)
	local player = Shares.PlayerOf(shooter)
	if player then reusableShooter[1] = player end
	ServerNetworkEvents.CrusherTrigger.FireAll(crusher.Slams, reusableShooter, Timing.WINDUP)
	table.clear(reusableShooter)
end

-- The bodies under it, counted for the clients while it hovers, sent when it changes.
local function sendCount(crusher: TCrusher, dt: number)
	crusher.CountAccumulator += dt
	if crusher.CountAccumulator < Tune.COUNT_SECONDS then return end
	crusher.CountAccumulator = 0
	local count = math.min(bodiesUnder(crusher, reusableCrushed), 255)
	table.clear(reusableCrushed)
	if count == crusher.SentCount then return end
	crusher.SentCount = count
	ServerNetworkEvents.CrusherCount.FireAll(count)
end

-- Once a frame from EventsService's step, with the match's game clock and the real `dt`.
function Crusher.Step(now: number, dt: number)
	local crusher = active
	if not crusher then return end
	local phase = crusher.Phase
	if phase == "Falling" then
		if now >= crusher.LandsAt then land(crusher, now) end
		return
	end
	if phase == "Holding" then
		if now < crusher.HoldEndsAt then return end
		if crusher.Slams >= Timing.SLAMS then
			finish(crusher, EOutcome.Done)
			return
		end
		beginCycle(crusher, now)
		return
	end
	if phase == "Winding" then
		if now >= crusher.ImpactAt then crush(crusher, crusher.Slams, now) end
		return
	end

	-- Its button lit as it is armed; left unshot, it slams on its own.
	if now >= crusher.AutoAt then
		trigger(crusher, nil, now)
		return
	end
	if not crusher.IsLit and now >= crusher.ArmedAt then light(crusher, true) end
	sendCount(crusher, dt)
end

-- A blow on its lit button slams it, the kills going to whoever struck it.
EnemiesService.OnEventHit:Connect(function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?)
	local crusher = active
	if not crusher or crusher.Button ~= enemyEntity or crusher.Phase ~= "Cycle" then return end
	if TimeCore.GameClock < crusher.ArmedAt then return end
	trigger(crusher, inflictorEntity, TimeCore.GameClock)
end)

-- Its button taken out from under it (the run cleared every body): it slams on its own from now.
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>)
	local crusher = active
	if crusher and crusher.Button == enemyEntity then crusher.Button = nil end
end)

return Crusher
