-- The drop pods on the server (PodCore, PodController): everybody comes down in a pod of their own as a run starts,
-- and at the rest after a boss a pod falls by each player and takes home whoever sits in it. The arrival and the
-- lift-off are scenes that hold the match while they play (CutsceneService), drawn on every client with copies of the
-- bodies in them, so the bodies themselves only have to stand where a scene leaves them. Between them a rest's pods
-- stand in the world: a player's own is theirs to get into and out of (RestService asks), and a body in its seat is
-- held there by its root.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local AOIService = require(script.Parent.AOIService)
local CutsceneService = require(script.Parent.CutsceneService)
local Spots = require(script.Spots)
local arenaMap = require(script.Parent.Parent.Utils.arenaMap)
local mapRoom = require(script.Parent.Parent.Utils.mapRoom)
local watching = require(script.Parent.Parent.Utils.watching)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ServerNetworkRest = Network.Server.Rest

type TPod = {
	Owner: Player,
	Frame: CFrame,
	-- TimeCore.GameClock it is down and open at.
	LandsAt: number,
	-- The root of the body in it or on its way in; nil with nobody.
	Seated: BasePart?,
	-- TimeCore.GameClock it asked to get in at, while its client still walks it to the ramp; nil once it is held.
	WalksFrom: number?,
	-- TimeCore.GameClock the body that last got in is sat at: one who asks out before it sits down first.
	SitsAt: number,
	IsInSeat: boolean,
	-- TimeCore.GameClock the body getting out stands free at; nil with nobody getting out.
	FreeAt: number?,
	IsSentBack: boolean,
}

-- Rescue Bravo's four, all out (MissionsService/Troopers, which this cannot require: it needs the bodies this stands).
export type TBravo = {
	Stand: (index: number, at: vector?, yaw: number, freeAt: number) -> (),
	Clear: () -> (),
}

-- A body walking in is held within this of where the clip takes it from (flat studs): nearer than its own client asks
-- of it, so the clip has it there first.
local HOLD_NEAR = 0.4
-- How many places are looked at for a bot's pod, for one that is not behind its player.
local BESIDE_TRIES = 10

local PodService = {}

-- (players), as the lift-off's scene lets the match go, run out or skipped: those of them still here.
PodService.OnExtractionDone = Signal.new()

-- A rest's pods, by their player.
local pods: { [Player]: TPod } = {}
-- The players the lift-off playing is for, and the pods they sit in; nil with none playing.
local extracting: { Player }? = nil
local liftingPods: { TPod } = {}
local random = Random.new()
-- How many of a rest's pods hold their floor (mapRoom: "RestPod1" on).
local heldPods = 0
-- Where each player last stepped out of a pod (the arrival's or a rest's): their root's CFrame at its ramp's foot.
local exits: { [Player]: CFrame } = {}

local function rootOf(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

-- The player's root while their body stands (not downed, loaded), or nil.
local function standingRoot(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	if not entity or not World:has(entity, Tags.Alive) then return nil end
	return World:get(entity, Components.HumanoidRootPart)
end

-- The body come to the ramp is held there, where every client's copy of it takes over; its root goes to the seat once
-- that has sat (Step), out of sight.
local function hold(pod: TPod)
	local root = pod.Seated
	pod.WalksFrom = nil
	pod.SitsAt = TimeCore.GameClock + podClips.CLIPS.GetIn.Seconds - PodCore.GET_IN_FROM
	if not root or not root.Parent then return end
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
end

-- The body let go of its seat and stood at its ramp's foot; one still walking there is let be where it is.
local function stand(pod: TPod)
	local root = pod.Seated
	local isWalking = pod.WalksFrom ~= nil
	pod.Seated = nil
	pod.WalksFrom = nil
	pod.FreeAt = nil
	pod.IsInSeat = false
	if isWalking or not root or not root.Parent then return end
	root.CFrame = PodCore.FootRoot(pod.Frame)
	root.Anchored = false
	exits[pod.Owner] = root.CFrame
end

-- The map's own places for `count` pods (arenaMap.PlaceOf), nil on a map that keeps none for so many.
function PodService.PlacesFor(count: number): { CFrame }?
	return Spots.Kept(count)
end

-- `frames` as the network carries them.
function PodService.Told(frames: { CFrame }): { { At: Vector3, Yaw: number } }
	local list = table.create(#frames)
	for i, frame in frames do
		list[i] = { At = frame.Position, Yaw = PodCore.YawOf(frame) }
	end
	return list
end

-- Brings `players` down (in their slots' order): each body is stood at its pod's ramp, where it steps out, and the
-- arrival plays for everybody: its last beat alone after a mission's opening (`isAfterOpening`). An opening that showed
-- their pods come down (`shown`, a frame a player) has been the arrival: they stand there, looking at `lookAt`, nothing is
-- played or held, and the pods leave beside them. False with nobody to bring: they spawn as they are.
function PodService.Arrive(players: { Player }, isAfterOpening: boolean?, shown: { CFrame }?, lookAt: Vector3?): boolean
	local roots: { BasePart } = {}
	local arriving: { Player } = {}
	local feet: { Vector3 } = {}
	local count = 0
	for _, player in players do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not root or not root:IsA("BasePart") then continue end
		count += 1
		arriving[count] = player
		roots[count] = root
		feet[count] = Spots.FeetOf(root)
	end
	if count == 0 then return false end

	table.clear(exits)
	if shown and #shown >= count and lookAt then
		for i, root in roots do
			local at = PodCore.FootRoot(shown[i]).Position
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.lookAt(at, Vector3.new(lookAt.X, at.Y, lookAt.Z))
			exits[arriving[i]] = root.CFrame
		end
		ServerNetworkCutscenes.Arrival.FireList(watching.All(), arriving, PodService.Told(shown), lookAt)
		return true
	end

	local landing = Spots.Landing(feet, roots[1].CFrame.LookVector)
	local frames, hasRoom = Spots.Arc(landing, count, feet[1])
	if not hasRoom then
		warn("[PodService] no room on this map for the arrival and its camera: landed on the best spot")
	end
	for i, root in roots do
		-- The root's CFrame, never PivotTo: a body loaded from a description pivots on its Head.
		root.CFrame = PodCore.FootRoot(frames[i])
		exits[arriving[i]] = root.CFrame
	end

	ServerNetworkCutscenes.Arrival.FireList(watching.All(), arriving, PodService.Told(frames), nil)
	CutsceneService.Play(PodCore.ARRIVAL_SECONDS, PodCore.ARRIVAL_AFTER_SKIP_SECONDS)
	if isAfterOpening then CutsceneService.Skip() end
	return true
end

-- Stands `player`, who came after the squad was down, by one of it, as if a pod of theirs had been there.
function PodService.StandBeside(player: Player)
	local own = rootOf(player)
	if not own then return end
	local mate: BasePart? = nil
	local bodies: { Vector3 } = {}
	for _, other in Players:GetPlayers() do
		local root = if other ~= player then rootOf(other) else nil
		if not root then continue end
		if not mate or exits[other] then mate = root end
		table.insert(bodies, Spots.FeetOf(root))
	end
	-- Nobody to stand by: where they are.
	if mate then own.CFrame = PodCore.FootRoot(Spots.Rest(Spots.FeetOf(mate), {}, bodies, random)) end
	exits[player] = own.CFrame
end

-- Where `count` pods come down by the squad (its bots'), clear of each other and of everybody: by each player standing in
-- turn, ahead of their camera or to a side: behind them one came down over their view.
function PodService.PlacesBeside(count: number): { CFrame }
	local bodies: { Vector3 }, looks: { Vector3 } = {}, {}
	for _, player in Players:GetPlayers() do
		local root = standingRoot(player) or rootOf(player)
		if not root then continue end
		table.insert(bodies, Spots.FeetOf(root))
		local ahead = root.CFrame.LookVector
		table.insert(looks, StallCore.FlatWay(AOIService.GetCameraLook(player) or ahead, ahead))
	end
	local frames: { CFrame } = {}
	for index = 1, count do
		local who = (index - 1) % math.max(#bodies, 1) + 1
		local feet, look = bodies[who] or Vector3.zero, looks[who] or Vector3.zAxis
		local best, bestAhead = nil, -math.huge
		for _ = 1, BESIDE_TRIES do
			local frame = Spots.Rest(feet, frames, bodies, random)
			local ahead = ((frame.Position - feet) * Vector3.new(1, 0, 1)).Unit:Dot(look)
			if ahead > bestAhead then
				best, bestAhead = frame, ahead
			end
			if ahead > 0.2 then break end
		end
		frames[index] = best :: CFrame
	end
	return frames
end

-- Where one pod lands for the bodies `roots` (the tutorial's intro): where the arrival would set its first, with room
-- round it for the camera. Nil with no bodies.
function PodService.LandingFor(roots: { BasePart }): CFrame?
	if #roots == 0 then return nil end
	local feet = table.create(#roots)
	for i, root in roots do
		feet[i] = Spots.FeetOf(root)
	end

	local frames = Spots.Arc(Spots.Landing(feet, roots[1].CFrame.LookVector), 1, feet[1])
	return frames[1]
end

-- Where `player` last stepped out of a pod: their root's CFrame at its ramp's foot (at an avatar's own size), nil
-- before any pod brought them.
function PodService.ExitOf(player: Player): CFrame?
	return exits[player]
end

-- A rest opens: a pod falls by each player standing (or at the places the map keeps for them), and everybody is told where.
function PodService.OpenRest()
	PodService.CloseRest()
	local bodies: { Vector3 } = {}
	local standing: { Player } = {}
	for _, player in Players:GetPlayers() do
		local root = standingRoot(player)
		if not root then continue end
		standing[#standing + 1] = player
		bodies[#bodies + 1] = root.Position - Vector3.yAxis * PodCore.ROOT_HEIGHT
	end

	local frames: { CFrame } = {}
	local kept = Spots.Kept(#standing)
	for i, player in standing do
		local frame = if kept then kept[i] else Spots.Rest(bodies[i], frames, bodies, random)
		frames[i] = frame
		pods[player] = {
			Owner = player,
			Frame = frame,
			LandsAt = TimeCore.GameClock + PodCore.REST_FALL_SECONDS,
			Seated = nil,
			WalksFrom = nil,
			SitsAt = 0,
			IsInSeat = false,
			FreeAt = nil,
			IsSentBack = false,
		}
	end
	-- Held once all are placed: the squad's own pods stand as near each other as POD_GAP lets them, each prompt its
	-- owner's.
	for i, frame in frames do
		local at = frame.Position
		mapRoom.Hold(`RestPod{i}`, vector.create(at.X, at.Y, at.Z), PodCore.RADIUS, PodCore.PROMPT_REACH)
	end
	heldPods = #frames
	if #standing > 0 then ServerNetworkRest.Pods.FireAll(standing, PodService.Told(frames)) end
end

-- The rest is over: whoever sits in a pod is let out of it, and the pods are forgotten.
function PodService.CloseRest()
	for _, pod in pods do
		stand(pod)
	end
	table.clear(pods)
	for i = 1, heldPods do
		mapRoom.Free(`RestPod{i}`)
	end
	heldPods = 0
end

-- Whether `player` may get into their pod now: it is down, still here, and they stand at its door.
function PodService.CanBoard(player: Player): boolean
	local pod = pods[player]
	if not pod or pod.IsSentBack or pod.Seated or TimeCore.GameClock < pod.LandsAt then return false end
	local root = standingRoot(player)
	if not root then return false end
	local away = root.Position - PodCore.FootRoot(pod.Frame).Position
	return away.Magnitude <= PodCore.BOARD_REACH
end

-- `player` gets into their pod: their own client walks them to its ramp, where they are held (Step) while the clip
-- carries the body to the seat. False when they may not (CanBoard).
function PodService.Board(player: Player): boolean
	if not PodService.CanBoard(player) then return false end
	local pod = pods[player]
	local root = standingRoot(player)
	if not pod or not root then return false end
	pod.Seated = root
	pod.WalksFrom = TimeCore.GameClock
	pod.IsInSeat = false
	pod.FreeAt = nil
	return true
end

-- `player` gets out of their pod: the root stays in the seat while the clip walks the body out, then stands free at
-- the ramp's foot (Step). One still on their way to it only stops there.
function PodService.Unboard(player: Player)
	local pod = pods[player]
	if not pod or not pod.Seated or pod.FreeAt then return end
	if pod.WalksFrom then
		stand(pod)
		return
	end
	local outAt = math.max(TimeCore.GameClock + PodCore.GET_OUT_DELAY, pod.SitsAt)
	pod.FreeAt = outAt + podClips.CLIPS.GetOut.Seconds
end

-- Whether anybody is on their way out of a pod: the rest waits for them (RestService).
function PodService.IsAnybodyGettingOut(): boolean
	for _, pod in pods do
		if pod.FreeAt then return true end
	end
	return false
end

-- Every pod of this rest, by its player.
function PodService.RestPods(): { [Player]: Vector3 }
	local at = {}
	for player, pod in pods do
		at[player] = pod.Frame.Position
	end
	return at
end

-- Whether a pod stands for `player` this rest (none fell for a body that was down).
function PodService.HasPod(player: Player): boolean
	return pods[player] ~= nil
end

function PodService.IsSeated(player: Player): boolean
	local pod = pods[player]
	return pod ~= nil and pod.Seated ~= nil and pod.FreeAt == nil
end

-- `player` sent their pod back empty: it is gone for this rest. False with none here to send.
function PodService.SendBack(player: Player): boolean
	local pod = pods[player]
	if not pod or pod.IsSentBack or pod.Seated then return false end
	pod.IsSentBack = true
	return true
end

-- The four stand where seeing off the pod at `frame` leaves them, and go with the squad again from there.
local function seeOff(bravo: TBravo, frame: CFrame)
	for who in TutorialCore.BRAVO do
		local _, spot = PodCore.SeeOffSpots(who)
		local stands = frame * spot
		local at, look = stands.Position, stands.LookVector
		bravo.Stand(who, vector.create(at.X, at.Y, at.Z), math.atan2(look.X, look.Z), TimeCore.GameClock)
	end
end

-- Lifts off with `players` (in their slots' order): the scene plays for everybody, and once it lets the match go
-- OnExtractionDone tells who went. A player with no pod here (the console's `win`) gets one beside them. `bravo`: the
-- four, when all are out. They go home with everybody, on the map that is told on (PodCore.HomePods), and are gone; or
-- they see off whoever goes and stand where that leaves them.
function PodService.Extract(players: { Player }, bravo: TBravo?)
	if #players == 0 then return end
	local isEverybody = true
	for _, player in Players:GetPlayers() do
		if not table.find(players, player) then isEverybody = false end
	end
	local homePods, bravoPods = nil, nil
	if bravo and isEverybody then
		homePods, bravoPods = PodCore.HomePods(arenaMap.Placed(), #players)
	end
	local frames: { CFrame } = {}
	local bodies: { Vector3 } = {}
	-- Every pod still down, whoever's.
	local standing: { CFrame } = {}
	for _, pod in pods do
		table.insert(standing, pod.Frame)
	end
	table.clear(liftingPods)
	for i, player in players do
		local pod = pods[player]
		if pod then
			frames[i] = pod.Frame
			if pod.WalksFrom then hold(pod) end
			liftingPods[#liftingPods + 1] = pod
			pods[player] = nil
			continue
		end
		-- Only its body is left to stand anywhere: the scene has a pod of its own for it.
		if homePods then continue end
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local feet = if root and root:IsA("BasePart")
			then root.Position - Vector3.yAxis * PodCore.ROOT_HEIGHT
			else Vector3.zero
		frames[i] = Spots.KeptBeside(standing) or Spots.Rest(feet, standing, bodies, random)
		table.insert(standing, frames[i])
	end

	local isSeenOff = bravo ~= nil and not isEverybody and not arenaMap.IsRoofed()
	if bravo and homePods and bravoPods then
		bravo.Clear()
		ServerNetworkCutscenes.Extraction.FireAll(players, PodService.Told(homePods), PodService.Told(bravoPods), false)
		CutsceneService.Play(PodCore.HOME_LEAD_SECONDS + PodCore.HOME_SECONDS)
	else
		-- Before the clients hear of it, so no word of where they stood comes after.
		if bravo and isSeenOff then seeOff(bravo, frames[1]) end
		ServerNetworkCutscenes.Extraction.FireAll(players, PodService.Told(frames), {}, isSeenOff)
		CutsceneService.Play(PodCore.EXTRACTION_SECONDS)
	end
	-- After Play: a scene it ended settles before this one is marked as playing.
	extracting = players
	-- The pods nobody sat in fly off empty on every client as the rest ends.
	PodService.CloseRest()
end

-- A body getting in is held once it is at the ramp, and one getting out stands free once its clip is over. Called each
-- frame while a rest is on (RestService).
function PodService.Step()
	local clock = TimeCore.GameClock
	for _, pod in pods do
		local root, from = pod.Seated, pod.WalksFrom
		if root and from then
			local since = clock - from
			local isThere = since >= PodCore.WALK_LEAST and PodCore.IsAtRamp(pod.Frame, root.Position, HOLD_NEAR)
			if isThere or since >= PodCore.WALK_MOST then hold(pod) end
		elseif root and not pod.IsInSeat and clock >= pod.SitsAt then
			pod.IsInSeat = true
			root.CFrame = PodCore.SeatRoot(pod.Frame)
		end
		if pod.FreeAt and clock >= pod.FreeAt then stand(pod) end
	end
end

-- A late joiner is told of the pods standing.
PodService.OnPlayerConnected = function(player: Player)
	local owners: { Player } = {}
	local frames: { CFrame } = {}
	for owner, pod in pods do
		if pod.IsSentBack then continue end
		owners[#owners + 1] = owner
		frames[#frames + 1] = pod.Frame
	end
	if #owners > 0 then ServerNetworkRest.Pods.Fire(player, owners, PodService.Told(frames)) end
end :: TPlayerEvents.OnPlayerConnected

PodService.OnPlayerDisconnected = function(player: Player)
	pods[player] = nil
	exits[player] = nil
	local list = extracting
	if not list then return end
	local index = table.find(list, player)
	if index then table.remove(list, index) end
end :: TPlayerEvents.OnPlayerDisconnected

CutsceneService.OnEnded:Connect(function()
	local list = extracting
	if not list then return end
	extracting = nil
	-- A body that stays after all (Studio cannot teleport it home) is let go of its seat.
	for _, pod in liftingPods do
		stand(pod)
	end
	table.clear(liftingPods)
	local here = table.create(#list)
	for _, player in list do
		if player.Parent == Players then here[#here + 1] = player end
	end

	PodService.OnExtractionDone:Fire(here)
end)

return Ignis.Register(PodService)
