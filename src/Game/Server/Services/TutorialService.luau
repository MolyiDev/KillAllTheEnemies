-- The tutorial run (PlanTutorial.md), on while `IsOn` (the console's `tutorial on`): a run that opens on the intro in
-- place of the pods' arrival. Each player's body waits parked off the map, in god mode, while their client plays the
-- station, the fall and the landing (StationController); the client says when the pod is coming down, when it hits and
-- when its door is open, and the server does what is real in it: the dead raised round the landing, the ring the hit
-- kills (paid to the commander, so the first coins are real), the body sat in the pod and stood out of it. The run begins
-- at the hit (a kill pays only in a run) with its first wave held until the door is open: the waves stand in for the
-- tutorial's own beats until they are built.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.CharacterService)
local EnemiesService = require(script.Parent.EnemiesService)
local PodService = require(script.Parent.PodService)
local RoundService = require(script.Parent.RoundService)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes

local TutorialService = {}

-- Whether the next run's start plays the intro.
TutorialService.IsOn = false

-- The intro's beats as the client says them (blink: TutorialBeat), in order.
local EBeats = table.freeze({ Coming = 1, Hit = 2, Open = 3 })

local Tune = table.freeze({
	-- Far off any map and under nothing: the body waits here while the station plays on its client.
	PARK = CFrame.new(0, 2600, 14000),
	-- The dead raised round the landing as the pod comes down: they climb out and close on where it will hit.
	RING = 24,
	RING_NEAR = 15,
	RING_FAR = 32,
	-- Every body this near the pod as it hits dies in its blast, paid to its rider.
	BLAST = 16,
	BLAST_DAMAGE = 1e6,
	-- More climb out further off as it lands, and walk in on it with the ring's last.
	MORE = 18,
	MORE_NEAR = 34,
	MORE_FAR = 58,
	-- Of every 10 raised: how many of each.
	MIX = table.freeze({
		{ Id = EEnemiesIds.Basic, Share = 7 },
		{ Id = EEnemiesIds.Fast, Share = 2 },
		{ Id = EEnemiesIds.Heavy, Share = 1 },
	}),
	-- The intro is over by now, whatever its client says (a client that never sends a beat leaves nobody parked).
	INTRO_SECONDS = 150,
	-- From the hit, the first wave waits this long at most for the door to open (StationController's Landing: about 14 s).
	HOLD_SECONDS = 25,
})

-- Who is playing the intro, and the last beat each has reached.
local beats: { [Player]: number } = {}
local landing: CFrame? = nil
local ring: { any } = {}
local hasRing = false
local hasHit = false
local endThread: thread? = nil
-- Whom the intro made unhurtable, for `tutorial off` to give back.
local madeGod: { [Player]: boolean } = {}
local random = Random.new()

-- Whether `player`'s intro is playing.
function TutorialService.IsPlaying(player: Player): boolean
	return beats[player] ~= nil
end

local function rootOf(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

-- Holds `player`'s root at `at`, still, or lets it go there.
local function hold(player: Player, at: CFrame, isHeld: boolean)
	local root = rootOf(player)
	if not root then return end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = at
	root.Anchored = isHeld
end

-- `count` of the run's first dead climbing out between `near` and `far` studs from the landing, each shown to every
-- client at once (their camera is in the sky over it as they come up).
local function raise(count: number, near: number, far: number)
	local at = (landing :: CFrame).Position
	local mixed = 0
	for _, part in Tune.MIX do
		mixed += part.Share
	end
	for i = 1, count do
		local pick = (i - 1) % mixed
		local id = EEnemiesIds.Basic
		for _, part in Tune.MIX do
			if pick < part.Share then
				id = part.Id
				break
			end
			pick -= part.Share
		end
		local angle = (i / count + random:NextNumber(-0.3, 0.3) / count) * math.pi * 2
		local reach = random:NextNumber(near, far)
		local x, z = at.X + math.cos(angle) * reach, at.Z + math.sin(angle) * reach
		local floorY = ArenaCore.GetFloorY(x, z, at.Y + 4)
		if not floorY then continue end
		local instanceId, entity = EnemiesService.Spawn(id, vector.create(x, floorY, z))
		if not instanceId or not entity then continue end
		EnemiesService.ShowBodyToEveryone(instanceId)
		table.insert(ring, entity)
	end
end

-- The pod is coming down: its rider is sat in it where it will land, and the dead climb out round it.
local function coming(player: Player)
	hold(player, PodCore.SeatRoot(landing :: CFrame), true)
	if hasRing then return end
	hasRing = true
	raise(Tune.RING, Tune.RING_NEAR, Tune.RING_FAR)
end

-- It hits: every body near enough dies, paid to `player`, and more climb out further off.
local function hit(player: Player)
	if hasHit then return end
	hasHit = true
	local spot = (landing :: CFrame).Position
	local at = vector.create(spot.X, spot.Y, spot.Z)
	local killed = {}
	for _, entity in ring do
		if not EnemyWorld:contains(entity) then continue end
		local position = EnemyWorld:get(entity, Components.Position)
		if position and vector.magnitude(position - at) <= Tune.BLAST then table.insert(killed, entity) end
	end
	-- The run is on before the kills: they pay, and their coins fly, only in one.
	RoundService.Begin()
	RoundService.HoldWaves(TimeCore.GameClock + Tune.HOLD_SECONDS)
	if #killed > 0 then EnemiesService.KillMultiple(getCharacterEntityFromPlayer(player), killed, Tune.BLAST_DAMAGE) end
	table.clear(ring)
	raise(Tune.MORE, Tune.MORE_NEAR, Tune.MORE_FAR)
end

-- The first wave is let go once nobody is left in the intro.
local function tryLetGo()
	if next(beats) then return end
	if endThread and coroutine.running() ~= endThread then task.cancel(endThread) end
	endThread = nil
	RoundService.HoldWaves(0)
end

-- Its door is open: `player` stands at its ramp's foot and is let go.
local function open(player: Player)
	hold(player, PodCore.FootRoot(landing :: CFrame), false)
	beats[player] = nil
	tryLetGo()
end

local function reach(player: Player, beat: number)
	local was = beats[player]
	if not was or beat <= was or not landing then return end
	beats[player] = beat
	if was < EBeats.Coming and beat >= EBeats.Coming then coming(player) end
	if was < EBeats.Hit and beat >= EBeats.Hit then hit(player) end
	if beat >= EBeats.Open then open(player) end
end

-- The intro starts for `players` in place of the arrival (MatchService): their bodies parked off the map in god mode,
-- one landing for them all. False with no landing on this map: the arrival plays instead.
function TutorialService.Begin(players: { Player }): boolean
	local roots: { BasePart } = {}
	for _, player in players do
		local root = rootOf(player)
		if root then table.insert(roots, root) end
	end
	local frame = PodService.LandingFor(roots)
	if not frame then return false end
	landing = frame
	table.clear(ring)
	hasRing, hasHit = false, false
	for _, player in players do
		if not CharacterService.IsGod(player) then madeGod[player] = true end
		CharacterService.SetGod(player, true)
		hold(player, Tune.PARK, true)
		beats[player] = 0
		ServerNetworkCutscenes.TutorialIntro.Fire(player, { At = frame.Position, Yaw = PodCore.YawOf(frame) })
	end
	if endThread then task.cancel(endThread) end
	endThread = task.delay(Tune.INTRO_SECONDS, function()
		endThread = nil
		for _, player in table.clone(players) do
			if beats[player] then reach(player, EBeats.Open) end
		end
	end)
	return true
end

-- The intro stops where it is (the console's `tutorial off`, a run restarted): nobody is held any more.
function TutorialService.Stop()
	if endThread then task.cancel(endThread) end
	endThread = nil
	for player in beats do
		local root = rootOf(player)
		if root then root.Anchored = false end
	end
	for player in madeGod do
		CharacterService.SetGod(player, false)
	end
	table.clear(madeGod)
	table.clear(beats)
	table.clear(ring)
	landing = nil
end

ClientNetworkCutscenes.TutorialBeat.On(function(player: Player, beat: number)
	-- Only the intro playing for this player moves, and only forward: a beat repeated or out of order does nothing.
	reach(player, beat)
end)

TutorialService.OnPlayerDisconnected = function(player: Player)
	madeGod[player] = nil
	if not beats[player] then return end
	beats[player] = nil
	tryLetGo()
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(TutorialService)
