-- Characters in a match: their health, their network id, and when they come back.
--
-- HEALTH IS THE ECS'S. CurrentHealth / MaxHealth are the truth; the Humanoid only mirrors them, and is set to 0 only to
-- kill the rig, which is what removes Tags.Alive. Nothing else writes Humanoid.Health.
--
-- The network id is CharacterIdsService's: a character counts once it has one on every side (OnCharacterReady).
--
-- CharacterAutoLoads is off (game.project.json): this loads every rig, and a death lasts until MatchService revives.
-- A downed body stays where it fell, frozen and passed through (every client draws it as a pile of bricks); a revive
-- stands the new body there, held still and unhurt while the clients build it back (REVIVE_HOLD_SECONDS), then lets it go
-- unhurt a moment more (REVIVE_SHIELD_SECONDS, the shield bosses and committed abilities give too). Roblox's Reset
-- button kills nobody: a standing body is stood again where its player last stepped out of a pod (Characters.Restart).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local AdminService = require(ServerScriptService.GlobalServer.Services.AdminService)
local CharacterIdsService = require(ServerScriptService.GlobalServer.Services.CharacterIdsService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local bareHumanoid = require(ServerScriptService.GlobalServer.Utils.bareHumanoid)
local loadCharacter = require(ServerScriptService.GlobalServer.Utils.loadCharacter)
local EconomyService = require(script.Parent.EconomyService)
local NavService = require(script.Parent.NavService)
local PodService = require(script.Parent.PodService)
local arenaMap = require(ServerScriptService.Server.Utils.arenaMap)
local bodyWatch = require(ServerScriptService.Server.Utils.bodyWatch)
local passives = require(ServerScriptService.Server.Utils.passives)
local relicsHeld = require(ServerScriptService.Server.Utils.relicsHeld)
local unsavedRun = require(ServerScriptService.Server.Utils.unsavedRun)
local upgradeStats = require(ServerScriptService.Server.Utils.upgradeStats)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local healthUpgrades = require(ReplicatedStorage.Shared.Utils.healthUpgrades)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local characterRestart = require(ReplicatedStorage.GlobalShared.Utils.characterRestart)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local playerPresence = require(ReplicatedStorage.GlobalShared.Utils.playerPresence)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkCharacters = Network.Server.Characters
local ClientNetworkCharacters = Network.Client.Characters

local CharactersFolder = Workspace:WaitForChild("Characters")

local Tune = table.freeze({
	MAX_HEALTH = healthUpgrades.BASE,
	-- After a hit lands, the window in which further hits are ignored unless harder (Damage). A crowd pressed
	-- against a player then costs its hardest blow per window rather than one per body, which is what makes
	-- standing in a horde survivable for a moment and lethal for a few.
	HURT_WINDOW_SECONDS = 0.35,
	-- Regeneration (GDD 18): this long after the last hit, this much a second, mirrored to clients this often.
	REGEN_DELAY_SECONDS = 4,
	REGEN_PER_SECOND = 5,
	HEALTH_SYNC_SECONDS = 0.25,
	-- How long a revived body is held still and unhurt while every client builds it out of the old body's bricks:
	-- Client/Utils/reviveFx's MORPH_AT + MORPH (1.78 s) and a margin for the body reaching a client late. Change both.
	REVIVE_HOLD_SECONDS = 2.1,
	-- How long a revived body, let go, stays unhurt in the fight (Shield): time to get away from the crowd it fell in.
	REVIVE_SHIELD_SECONDS = 3,
	-- How long the revived notice goes ahead of the body: a few frames, past Blink's once-a-frame send.
	REVIVED_LEAD_SECONDS = 0.05,
	-- An R6 root's centre over its feet, and how far under where a body fell its floor is looked for.
	ROOT_HEIGHT = 3,
	FLOOR_PROBE = 60,
	-- How often where each body is gets looked at (bodyWatch).
	WATCH_SECONDS = 0.2,
})

local CharacterService = {}

-- (characterEntity, player) once the id is registered on every side: a character a match can count. Its health is
-- sent on it here, and every service of the match hangs its own setup on it.
CharacterService.OnCharacterReady = CharacterIdsService.OnCharacterReady
-- (characterEntity, player, source) `source`: the enemy whose blow it was, nil for any other death. Fired before the
-- clients are told the body is down, so a listener can tell them first what becomes of it (a boss's execution).
CharacterService.OnCharacterDied = Signal.new()
-- A body somebody had claimed is let go: the downed count as down again.
CharacterService.OnUnclaimed = Signal.new()
-- (player) A revived body let go: in the fight again.
CharacterService.OnStood = Signal.new()
-- (characterEntity, player, current, max, source) A blow landed and the body is still standing: its health after it.
CharacterService.OnHurt = Signal.new()
-- (characterEntity, player, source) A blow aimed at a standing body, every one, the hurt window's too, before anything
-- softens it: what answers the blow itself rather than the harm (a Gargoyle's stone). `source` as Damage's.
CharacterService.OnStruck = Signal.new()

local RegenQuery = World
	:query(Components.CurrentHealth, Components.MaxHealth, Components.LastHurtAt, Components.Humanoid)
	:with(Tags.Character, Tags.Alive)
	:cached()
local healthSyncAccumulator = 0
local regenerated: { jecs.Entity<any> } = {}
-- The HEALTH levels each player bought this run (absent is none), kept across deaths: a revive stands up with them.
local healthLevels: { [Player]: number } = {}
-- The players the `god` command made unhurtable, kept across deaths and runs until it is toggled off.
local godPlayers: { [Player]: true } = {}
-- The game clock until which each player's body is unhurt (Shield): a pause holds it, a new run forgets it.
local shieldedUntil: { [Player]: number } = {}
-- What may soften a blow that lands on a player before their armour (a piece's trick: AddGuard), in the order added.
local guards: { (characterEntity: jecs.Entity<any>, player: Player, amount: number, source: any) -> number } = {}
-- Where each downed player's body fell (its root), for the revive to stand them there.
local fellAt: { [Player]: CFrame } = {}
-- The os.clock until which a revived player's new body is held still and unhurt; math.huge while it loads. Real
-- seconds, as the clients' rebuild runs: the game clock is reset by a new run and stops under a pause.
local heldUntil: { [Player]: number } = {}
-- The downed players whose body somebody has taken for a scene (a boss's execution), by what a revive of them does
-- meanwhile instead of reviving.
local claims: { [Player]: () -> () } = {}
-- A run has begun on this server: who joins now joins a fight.
local hasRunBegun = false
-- Late joiners still behind a pre-roll ad, with no body until it is over.
local arriving: { [Player]: true } = {}
-- Where each player's first body of the run stood as it spawned: where Reset stands them when no pod brought them.
local startedAt: { [Player]: CFrame } = {}
-- When each player's Reset last stood their body again (os.clock).
local restartedAt: { [Player]: number } = {}
-- Players a pod took home while the run goes on without them (SetGone): no body of theirs comes back into it.
local gone: { [Player]: true } = {}
local watchAccumulator = 0

-- A character's max health with no HEALTH level bought: the base and what the equipment it wears adds.
local function baseMaxHealth(player: Player?): number
	return Tune.MAX_HEALTH + (if player then passives.Get(player, "MaxHealth") else 0)
end

local function sendHealth(characterEntity: jecs.Entity<any>)
	local instanceId = World:get(characterEntity, Components.InstanceId)
	if not instanceId then return end
	local current = World:get(characterEntity, Components.CurrentHealth) or 0
	local max = World:get(characterEntity, Components.MaxHealth) or 0
	ServerNetworkCharacters.Health.FireAll(instanceId, current, max)
end

-- Yields until the map is placed.
function CharacterService.Spawn(player: Player)
	arenaMap.WaitAsync()
	local ok, err = pcall(loadCharacter, player)
	if not ok then warn(`[CharacterService] could not load {player.Name}: {err}`) end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not startedAt[player] and root and root:IsA("BasePart") then startedAt[player] = root.CFrame end
end

function CharacterService.IsAlive(player: Player): boolean
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return false end
	return (World:get(characterEntity, Components.CurrentHealth) or 0) > 0
end

-- Alive and in the fight: not down, and not a revived body still being built.
function CharacterService.IsStanding(player: Player): boolean
	return heldUntil[player] == nil and CharacterService.IsAlive(player)
end

-- Whether a revive of `player` would do anything: down, and not already on the way back up (a body still loading is
-- not alive yet) or behind a pre-roll ad.
function CharacterService.CanRevive(player: Player): boolean
	return not (heldUntil[player] or arriving[player] or gone[player] or CharacterService.IsAlive(player))
end

-- A pod has taken `player` home and the run goes on without them: nothing revives them in it while they wait to leave
-- the server.
function CharacterService.SetGone(player: Player)
	gone[player] = true
end

function CharacterService.IsGone(player: Player): boolean
	return gone[player] == true
end

-- Where a body that fell at `fell` stands up: on the floor under it, facing the way it faced.
local function standingOver(fell: CFrame): CFrame
	local position = fell.Position
	local arena = Workspace:FindFirstChild("Arena")
	if arena then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { arena }
		local hit = Workspace:Raycast(position + Vector3.yAxis * 2, Vector3.yAxis * -Tune.FLOOR_PROBE, params)
		if hit then position = hit.Position + Vector3.yAxis * Tune.ROOT_HEIGHT end
	end

	local look = fell.LookVector * Vector3.new(1, 0, 1)
	return CFrame.lookAlong(position, if look.Magnitude > 1e-3 then look else -Vector3.zAxis)
end

-- Takes a downed `player`'s body for a scene: until Unclaim, a revive of them (bought, a wave's end, Heal All, the
-- console) calls `onRevive` instead, and the match does not count them as down for good.
function CharacterService.Claim(player: Player, onRevive: () -> ())
	claims[player] = onRevive
end

-- `isComingBack`: the scene brought them back, or a revive follows at once, so nobody is told they are down for good.
function CharacterService.Unclaim(player: Player, isComingBack: boolean?)
	if not claims[player] then return end
	claims[player] = nil
	if not isComingBack then CharacterService.OnUnclaimed:Fire(player) end
end

function CharacterService.HasClaims(): boolean
	return next(claims) ~= nil
end

-- Whether a scene has `player`'s body (Claim).
function CharacterService.IsClaimed(player: Player): boolean
	return claims[player] ~= nil
end

-- Where `player`'s body fell and will be stood up again, nil for one who is not down.
function CharacterService.FellAt(player: Player): CFrame?
	return if CharacterService.IsAlive(player) then nil else fellAt[player]
end

-- Where a downed `player`'s body lies now, for the revive to stand them there: a scene moved it.
function CharacterService.SetFell(player: Player, at: CFrame)
	if fellAt[player] then fellAt[player] = at end
end

-- Stands a downed `player` up at `at` as they are, with no pile to build from, held still and unhurt until LetGo: a
-- scene's own way back (an execution escaped), which shows the body itself. Yields.
function CharacterService.StandAt(player: Player, at: CFrame)
	if heldUntil[player] or CharacterService.IsAlive(player) then return end
	fellAt[player] = nil
	heldUntil[player] = math.huge
	CharacterService.Spawn(player)

	local character = player.Character
	if not character or not player.Parent then
		heldUntil[player] = nil
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		heldUntil[player] = nil
		return
	end
	root.CFrame = at
	-- Let go while it loaded (the scene was cut short): it stands free.
	if heldUntil[player] then root.Anchored = true end
end

-- Holds `player`'s body still and unhurt where it stands until LetGo, the one they have or the one that comes: they are
-- still loading, and nobody moves it.
function CharacterService.HoldStill(player: Player)
	heldUntil[player] = math.huge
	local characterEntity = getCharacterEntityFromPlayer(player)
	local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
	if root then root.Anchored = true end
end

-- Lets a body StandAt holds go, into the fight.
function CharacterService.LetGo(player: Player)
	if heldUntil[player] == math.huge then heldUntil[player] = os.clock() end
end

-- Brings `player` back if down: the new body stands where the old one fell, held still and unhurt while the clients
-- build it. One whose body was never seen to fall (never spawned) spawns as at the start. Yields. Returns where the
-- new body's root stands when it was built where the old one fell, nil otherwise.
function CharacterService.Revive(player: Player): Vector3?
	if not CharacterService.CanRevive(player) then return nil end
	local claimed = claims[player]
	if claimed then
		claimed()
		return nil
	end
	local fell = fellAt[player]
	fellAt[player] = nil
	if fell then
		heldUntil[player] = math.huge
		-- Before the body loads, so every client knows the body that comes is built from the pile. Blink sends its queue
		-- once a frame, and the body replicates the moment it loads: the wait lets the notice go out first.
		ServerNetworkCharacters.Revived.FireAll(player)
		task.wait(Tune.REVIVED_LEAD_SECONDS)
		if not player.Parent then
			heldUntil[player] = nil
			return nil
		end
	end
	CharacterService.Spawn(player)
	if not fell then return nil end

	local character = player.Character
	if not character or not player.Parent then
		heldUntil[player] = nil
		return nil
	end
	-- By the root, not PivotTo: a body loaded from a description has its Head as PrimaryPart.
	local root = character:FindFirstChild("HumanoidRootPart")
	local standing = standingOver(fell)
	if root and root:IsA("BasePart") then
		root.CFrame = standing
		root.Anchored = true
	end
	heldUntil[player] = os.clock() + Tune.REVIVE_HOLD_SECONDS

	return standing.Position
end

-- A run started over: every player spawns afresh where the map spawns them, standing or down, and nothing is left of
-- where anybody fell. Yields per player in their own thread.
function CharacterService.RespawnAll()
	table.clear(fellAt)
	table.clear(startedAt)
	table.clear(heldUntil)
	table.clear(shieldedUntil)
	table.clear(claims)
	table.clear(arriving)
	table.clear(gone)
	for _, player in Players:GetPlayers() do
		task.spawn(CharacterService.Spawn, player)
	end
end

-- Brings back every player without a living character. MatchService decides when.
function CharacterService.ReviveDead()
	for _, player in Players:GetPlayers() do
		if CharacterService.IsAlive(player) then continue end
		task.spawn(CharacterService.Revive, player)
	end
end

-- Characters still standing. Reads CurrentHealth as well as Tags.Alive: the tag leaves on Humanoid.Died, which
-- under deferred signals lands after the blow that killed him, and a match-end check made in between would
-- still count him.
function CharacterService.CountAlive(): number
	local count = 0
	for _, health in World:query(Components.CurrentHealth):with(Tags.Character, Tags.Alive) do
		if health > 0 then
			count += 1
		end
	end

	return count
end

-- Catches `player`'s client up on every body's health and every bought HEALTH level, which go out only as they
-- change: a friend coming into a run would otherwise see a squadmate who is down standing, with an empty bar. Sent once
-- their client is listening and knows the bodies (Characters.Added goes out first, on the same network).
function CharacterService.SendAll(player: Player)
	for _, instanceId, current, max in
		World:query(Components.InstanceId, Components.CurrentHealth, Components.MaxHealth):with(Tags.Character)
	do
		ServerNetworkCharacters.Health.Fire(player, instanceId, current, max)
	end

	for owner, level in healthLevels do
		ServerNetworkCharacters.HealthLevel.Fire(player, owner, level)
	end
end

-- The `god` command's immunity to every blow, on or off.
function CharacterService.SetGod(player: Player, isGod: boolean)
	godPlayers[player] = if isGod then true else nil
end

function CharacterService.IsGod(player: Player): boolean
	return godPlayers[player] == true
end

-- No blow lands on the standing body of `characterEntity` for `seconds` of game time: a boss just come on, a revive, a
-- class's committed moment (an ultimate's charge or leap). One still to run longer is kept, never shortened.
function CharacterService.Shield(characterEntity: jecs.Entity<any>, seconds: number)
	if not World:has(characterEntity, Tags.Alive) then return end
	local player = getPlayerFromCharacterEntity(characterEntity)
	if not player then return end
	local untilAt = TimeCore.GameClock + seconds
	if untilAt > (shieldedUntil[player] or 0) then shieldedUntil[player] = untilAt end
end

-- Every standing body unhurt for `seconds` (Shield).
function CharacterService.ShieldAll(seconds: number)
	for characterEntity in World:query(Components.CurrentHealth):with(Tags.Character, Tags.Alive) do
		CharacterService.Shield(characterEntity, seconds)
	end
end

-- Health just reached 0: the body is frozen where it fell and passed through (every client hides it under its pile of
-- bricks), and kept for the revive. `source`: the enemy whose blow it was.
local function fall(characterEntity: jecs.Entity<any>, player: Player?, source: any)
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	if root then
		-- One that fell out of the map, or that its client put nowhere, comes back where the map spawns bodies.
		local isOnMap = root:IsDescendantOf(Workspace) and isRealPoint(root.Position)
		if player and isOnMap then fellAt[player] = root.CFrame end
		local model = root.Parent
		if model then
			for _, part in model:GetDescendants() do
				if not part:IsA("BasePart") then continue end
				part.Anchored = true
				part.CanCollide = false
			end
		end
	end

	CharacterService.OnCharacterDied:Fire(characterEntity, player, source)
end

-- One blow on a character. The amount is the server's own (an enemy's Damage), never a client's. `source`: the enemy
-- whose blow it is, any enemy's: a death by one is a boss's to finish (BossService), a death with none never is. A blow
-- on a character at full health never downs them: it leaves them at 1, so a death always takes two blows (the user,
-- 2026-12-11). What must down at once (the Hot Potato) calls Kill.
function CharacterService.Damage(characterEntity: jecs.Entity<any>, amount: number, source: any)
	if amount <= 0 then return end
	if not World:has(characterEntity, Tags.Alive) then return end
	-- A boss's intro: everybody is watching, nobody can dodge.
	if TimeCore.IsCutscene then return end
	-- Inside a dome or a chest's ward nothing reaches a player (domes): no blow, no blast's edge.
	local root = if domes.IsAny() then World:get(characterEntity, Components.HumanoidRootPart) else nil
	if root and domes.Shelter(root.Position) then return end
	local player = getPlayerFromCharacterEntity(characterEntity)
	if player and source ~= nil then CharacterService.OnStruck:Fire(characterEntity, player, source) end
	local now = TimeCore.GameClock
	local isInWindow = now < (World:get(characterEntity, Components.HurtUntil) or 0)
	-- Inside the window only a harder blow lands, for what it is over the hardest so far: a crowd still costs one
	-- blow a window, but a scratch never shields its body from a boss's bite.
	local taken = if isInWindow then World:get(characterEntity, Components.HurtBlow) or 0 else 0
	if amount <= taken then return end
	if player and (godPlayers[player] or heldUntil[player] or now < (shieldedUntil[player] or 0)) then return end
	-- An admin with the panel up cannot see or move for it.
	if player and AdminService.IsPanelOpen(player) then return end
	-- The window runs from its first blow: a harder one in it does not hold it open.
	if not isInWindow then World:set(characterEntity, Components.HurtUntil, now + Tune.HURT_WINDOW_SECONDS) end
	World:set(characterEntity, Components.HurtBlow, amount)
	World:set(characterEntity, Components.LastHurtAt, now)
	amount -= taken

	local current = World:get(characterEntity, Components.CurrentHealth)
	if not current then return end
	if player then
		for _, guard in guards do
			amount = guard(characterEntity, player, amount, source)
			if amount <= 0 then return end
		end
		-- The cards', the relics' and the console's armour share one cap; the equipment's is on top.
		local armor = upgradeStats.Get(player, EUpgradesIds.Armor)
			+ relicsHeld.Stat(player, "Armor")
			+ passives.Console(player, "Armor")
		amount *= 1 - math.min(armor, UpgradesCore.MAX_ARMOR)
		amount *= 1 - EquipmentService.StatOf(player, "Armor")
	end
	local isFull = current >= (World:get(characterEntity, Components.MaxHealth) or math.huge)
	current = math.max(current - amount, if isFull then 1 else 0)
	World:set(characterEntity, Components.CurrentHealth, current)

	local humanoid = World:get(characterEntity, Components.Humanoid)
	if humanoid then humanoid.Health = if current > 0 then current else 0 end
	-- The fall first: what its listeners send (OnCharacterDied) reaches the clients ahead of the health that downs it.
	if current <= 0 then fall(characterEntity, player, source) end
	sendHealth(characterEntity)
	if current > 0 and player then
		CharacterService.OnHurt:Fire(
			characterEntity,
			player,
			current,
			World:get(characterEntity, Components.MaxHealth) or current,
			source
		)
	end
end

-- `guard` hears every blow that lands on a player, past the hurt window and before their armour, and answers what is
-- left of it (0: taken whole). A blow it takes whole still opens the window, so the crowd behind it waits.
function CharacterService.AddGuard(guard: (
	characterEntity: jecs.Entity<any>,
	player: Player,
	amount: number,
	source: any
) -> number)
	table.insert(guards, guard)
end

-- Down at once, a body that has lost Tags.Alive already too.
local function bringDown(characterEntity: jecs.Entity<any>, source: any)
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return end
	World:set(characterEntity, Components.CurrentHealth, 0)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if humanoid then humanoid.Health = 0 end
	fall(characterEntity, getPlayerFromCharacterEntity(characterEntity), source)
	sendHealth(characterEntity)
end

-- The `kill` command: down at once, whatever the hurt window, the god command, a hold or a shield. `source` as Damage's.
function CharacterService.Kill(characterEntity: jecs.Entity<any>, source: any)
	if not World:has(characterEntity, Tags.Alive) then return end
	bringDown(characterEntity, source)
end

-- Returns the health it gave back (0: down, or none missing).
function CharacterService.Heal(characterEntity: jecs.Entity<any>, amount: number): number
	if not World:has(characterEntity, Tags.Alive) then return 0 end
	local current = World:get(characterEntity, Components.CurrentHealth)
	local max = World:get(characterEntity, Components.MaxHealth)
	if not current or not max then return 0 end
	local healed = math.min(current + amount, max)
	World:set(characterEntity, Components.CurrentHealth, healed)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if humanoid then humanoid.Health = healed end
	sendHealth(characterEntity)

	local player = getPlayerFromCharacterEntity(characterEntity)
	if player and healed > current then ServerNetworkCharacters.Healed.Fire(player, healed - current) end

	return math.max(healed - current, 0)
end

-- Raises a standing body's max health by `amount` and its health by as much, as a bought HEALTH level does, or with a
-- negative `amount` takes both back down, the health never under 1: what lasts a while (an ultimate's extra health).
function CharacterService.AddMaxHealth(characterEntity: jecs.Entity<any>, amount: number)
	if not World:has(characterEntity, Tags.Alive) then return end
	local current = World:get(characterEntity, Components.CurrentHealth)
	local max = World:get(characterEntity, Components.MaxHealth)
	if not current or not max or current <= 0 then return end
	max = math.max(max + amount, 1)
	current = math.clamp(current + amount, 1, max)
	World:set(characterEntity, Components.MaxHealth, max)
	World:set(characterEntity, Components.CurrentHealth, current)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if humanoid then
		-- The maximum first when it grows: Health is clamped to it.
		if amount > 0 then humanoid.MaxHealth = max end
		humanoid.Health = current
		humanoid.MaxHealth = max
	end
	sendHealth(characterEntity)
end

-- The Heal All product: everyone standing back to full, everyone down back up (a fresh character is full).
function CharacterService.HealAll()
	for characterEntity, max in World:query(Components.MaxHealth):with(Tags.Character, Tags.Alive) do
		CharacterService.Heal(characterEntity, max)
	end

	CharacterService.ReviveDead()
end

-- A new run: everyone's bought HEALTH levels are gone, and a body still standing is back to the base maximum.
function CharacterService.ResetRun()
	hasRunBegun = true
	-- Stamped on the clock the run before ran on.
	table.clear(shieldedUntil)
	for player in healthLevels do
		ServerNetworkCharacters.HealthLevel.FireAll(player, 0)
	end
	table.clear(healthLevels)

	for characterEntity, max in World:query(Components.MaxHealth):with(Tags.Character) do
		local base = baseMaxHealth(getPlayerFromCharacterEntity(characterEntity))
		if max == base then continue end
		-- A body that spawned before its profile opened was given no equipment: its max rises now, and it is healed by
		-- as much, as a bought HEALTH level heals.
		local current = World:get(characterEntity, Components.CurrentHealth) or 0
		current = math.min(current + math.max(base - max, 0), base)
		World:set(characterEntity, Components.MaxHealth, base)
		World:set(characterEntity, Components.CurrentHealth, current)
		local humanoid = World:get(characterEntity, Components.Humanoid)
		if humanoid and current > 0 then
			humanoid.MaxHealth = base
			humanoid.Health = current
		end
		sendHealth(characterEntity)
	end
end

-- Before the run the body loads behind whatever covers the join, and the run waits for the player (MatchService). Into
-- a run it waits for them instead: a body nobody is watching would be killed behind their ad.
-- Players.CharacterAutoLoads is false in game.project.json, so it holds before the first player arrives.
CharacterService.OnPlayerConnected = function(player: Player)
	if not hasRunBegun or playerPresence.IsHere(player) then
		task.spawn(CharacterService.Spawn, player)
		return
	end

	arriving[player] = true
	task.spawn(function()
		playerPresence.WaitAsync(player)
		-- They left, or a run started over gave them a body.
		if not arriving[player] then return end
		arriving[player] = nil
		CharacterService.Spawn(player)
	end)
end :: TPlayerEvents.OnPlayerConnected

-- A profile that opens after its body spawned (a late joiner) brings its equipment's health now: the max rises and the
-- body is healed by as much.
CharacterService.OnDataLoaded = function(player: Player)
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return end
	local max = World:get(characterEntity, Components.MaxHealth)
	local current = World:get(characterEntity, Components.CurrentHealth)
	if not max or not current then return end
	local wanted = baseMaxHealth(player) + healthUpgrades.GAIN * (healthLevels[player] or 0)
	if wanted <= max then return end

	current += wanted - max
	World:set(characterEntity, Components.MaxHealth, wanted)
	World:set(characterEntity, Components.CurrentHealth, current)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if humanoid then
		-- The maximum first: Health is clamped to it.
		humanoid.MaxHealth = wanted
		humanoid.Health = current
	end
	sendHealth(characterEntity)
end :: TPlayerEvents.OnDataLoaded

CharacterService.OnPlayerDisconnected = function(player: Player)
	arriving[player] = nil
	healthLevels[player] = nil
	godPlayers[player] = nil
	shieldedUntil[player] = nil
	fellAt[player] = nil
	heldUntil[player] = nil
	claims[player] = nil
	startedAt[player] = nil
	restartedAt[player] = nil
	gone[player] = nil
	bodyWatch.Forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

CharacterService.OnCharacterAdded = function(character, characterEntity)
	character.Parent = CharactersFolder

	local owner = Players:GetPlayerFromCharacter(character)
	local level = if owner then healthLevels[owner] or 0 else 0
	local maxHealth = baseMaxHealth(owner) + healthUpgrades.GAIN * level
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if humanoid then
		-- The Humanoid never heals itself: its bar is a mirror of CurrentHealth.
		local regen = character:FindFirstChild("Health")
		if regen then regen:Destroy() end
		bareHumanoid(humanoid)
		humanoid.MaxHealth = maxHealth
		humanoid.Health = maxHealth
		-- A Humanoid's death is its client's to say, and can come with its health here still full (its client set it to 0,
		-- the body fell out of the map): down as by a blow, or the squad's wipe would never be seen. A death dealt here has
		-- taken the health already.
		humanoid.Died:Once(function()
			if not World:contains(characterEntity) or not character:IsDescendantOf(Workspace) then return end
			bringDown(characterEntity, nil)
		end)
	end

	World:set(characterEntity, Components.MaxHealth, maxHealth)
	World:set(characterEntity, Components.CurrentHealth, maxHealth)
	World:set(characterEntity, Components.HurtUntil, 0)
	World:set(characterEntity, Components.LastHurtAt, 0)
end :: TCharacterEvents.OnCharacterAdded

-- The id is everybody's now, so the health can name it.
CharacterIdsService.OnCharacterReady:Connect(sendHealth)

CharacterService.OnCharacterRemoving = function(_, characterEntity)
	local instanceId = World:get(characterEntity, Components.InstanceId)
	if not instanceId then return end
	NavService.RemoveCharacter(instanceId)
end :: TCharacterEvents.OnCharacterRemoving

-- A revived body built: let go, into the fight.
local function releaseHeld(now: number)
	for player, untilAt in heldUntil do
		if now < untilAt then continue end
		heldUntil[player] = nil
		local characterEntity = getCharacterEntityFromPlayer(player)
		local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
		if root then root.Anchored = false end
		if characterEntity then CharacterService.Shield(characterEntity, Tune.REVIVE_SHIELD_SECONDS) end
		CharacterService.OnStood:Fire(player)
	end
end

-- Where `player`'s body of root `root` is stood again: where they last stepped out of a pod, or first spawned this run.
local function homeOf(player: Player, root: BasePart): CFrame?
	local at = PodService.ExitOf(player) or startedAt[player]
	-- Both are an avatar's own size's root (2 tall): a bigger body's root stands higher by as much.
	return if at then at + Vector3.yAxis * Tune.ROOT_HEIGHT * (root.Size.Y / 2 - 1) else nil
end

-- Where every body is (bodyWatch): not one held, down, seated or a scene's, nor the tutorial's, which moves its own.
local function watchBodies(seconds: number)
	for _, player in Players:GetPlayers() do
		local isFree = CharacterService.IsStanding(player) and not claims[player]
		local characterEntity = if isFree then getCharacterEntityFromPlayer(player) else nil
		local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
		local humanoid = if characterEntity then World:get(characterEntity, Components.Humanoid) else nil
		if root and humanoid and not root.Anchored and not humanoid.SeatPart then
			bodyWatch.Look(player, root, humanoid, seconds, homeOf(player, root))
		else
			bodyWatch.Rest(player)
		end
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	if next(heldUntil) then releaseHeld(os.clock()) end
	if TimeCore.IsPaused then return end
	watchAccumulator += dt
	if watchAccumulator >= Tune.WATCH_SECONDS then
		if hasRunBegun and not unsavedRun.IsOn then watchBodies(watchAccumulator) end
		watchAccumulator = 0
	end
	local now = TimeCore.GameClock
	local scaledDt = TimeCore.GetDeltaTime(dt)

	for characterEntity, current, max, lastHurtAt, humanoid in RegenQuery do
		if current <= 0 or current >= max or now - lastHurtAt < Tune.REGEN_DELAY_SECONDS then continue end
		local player = getPlayerFromCharacterEntity(characterEntity)
		local bonus = if player then passives.Get(player, "Regeneration") else 0
		current = math.min(current + (Tune.REGEN_PER_SECOND + bonus) * scaledDt, max)
		World:set(characterEntity, Components.CurrentHealth, current)
		humanoid.Health = current
		if not table.find(regenerated, characterEntity) then table.insert(regenerated, characterEntity) end
	end

	healthSyncAccumulator += dt
	if healthSyncAccumulator < Tune.HEALTH_SYNC_SECONDS or #regenerated == 0 then return end
	healthSyncAccumulator = 0
	for _, characterEntity in regenerated do
		if World:contains(characterEntity) then sendHealth(characterEntity) end
	end

	table.clear(regenerated)
end)

-- Roblox's Reset button: a standing body is stood where its player last stepped out of a pod (or first spawned this run),
-- as big as it is now, at most once a cooldown (characterRestart). One down, held (a pod's seat, a revive) or in a scene
-- stays where it is.
ClientNetworkCharacters.Restart.On(function(player: Player)
	if characterRestart.IsCooling(restartedAt[player]) then return end
	if not CharacterService.IsStanding(player) or TimeCore.IsCutscene then return end
	local characterEntity = getCharacterEntityFromPlayer(player)
	local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
	if not root or root.Anchored then return end
	local home = homeOf(player, root)
	if not home then return end

	restartedAt[player] = os.clock()
	root.CFrame = home
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end)

-- Buys the next HEALTH level: the maximum goes up and the body is healed by as much (90 of 100 becomes 110 of 120).
-- The guards are the body's and the purse's: a standing character, a level left to buy, and its Gold, taken in the
-- same step.
ClientNetworkCharacters.UpgradeHealth.On(function(player: Player)
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return end
	local current = World:get(characterEntity, Components.CurrentHealth)
	local max = World:get(characterEntity, Components.MaxHealth)
	if not current or not max or current <= 0 then return end
	local level = (healthLevels[player] or 0) + 1
	local price = healthUpgrades.PRICES[level]
	if not price or not EconomyService.TrySpendGold(player, price, EEconomySources.Health) then return end

	healthLevels[player] = level
	max += healthUpgrades.GAIN
	current += healthUpgrades.GAIN
	World:set(characterEntity, Components.MaxHealth, max)
	World:set(characterEntity, Components.CurrentHealth, current)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if humanoid then
		-- The maximum first: Health is clamped to it.
		humanoid.MaxHealth = max
		humanoid.Health = current
	end

	ServerNetworkCharacters.HealthLevel.FireAll(player, level)
	sendHealth(characterEntity)
end)

return Ignis.Register(CharacterService)
