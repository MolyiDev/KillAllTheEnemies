-- The physical lobby (GDD 3, start-game area): queue pads that fill up, count down and teleport their party into a
-- match together. The first player on an empty pad is its host and picks the party (mission, difficulty, size,
-- access), seen as they pick by the friends they invite meanwhile, who vote for a mission (Choosing: nobody else may
-- join yet, so a run meant for friends or for one gets no stranger); the Play button puts a player on a free pad as
-- host, or into an open party. The host's own story opens a mission (MissionsCore), or their Robux before its level, and
-- whoever is invited comes along to anything.
-- The party made, its countdown runs: the host may add to it once or start it now. Joining sits the body in a drop pod of the
-- pad's bay at once (PadsCore.PODS: the host's in the middle, the rest outside), its root held in the seat (anchored)
-- and its body in the pose of its place (PadsCore.POSES) until Exit, so a step aside cannot drop
-- anyone out of a party that is about to leave. As the countdown ends the pods fall (PadsCore.LAUNCH_SECONDS,
-- DropBayController draws it), the teleport going out as they drop so the run's server boots under the fall (a reserved
-- server starts only on its first teleport). A party with room can invite anyone in the server, and
-- JOIN on the invite puts them on its pad from wherever they stand.
-- The host of a party that is made may fill its free places with bots (BotsCore), one a press: a friend of theirs, or a
-- recruit. A bot is no member: it takes no player's place (Join sends one away for whoever comes) and goes with the host
-- who asked for it.
--
-- The client only carries a one-time token (GlobalServer.Utils.JoinData), so nothing it can edit reaches the match.
-- A body's own client says when it stepped onto a pad (StepOnPad), and is joined as soon as the server's copy of it is
-- there too; zones are also polled, not Touched: a poll cannot miss a player who teleported or respawned onto a pad.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local VisitsService = require(ServerScriptService.GlobalServer.Services.VisitsService)
local LobbyTutorialService = require(script.Parent.LobbyTutorialService)
local botFriends = require(ServerScriptService.GlobalServer.Utils.botFriends)
local JoinData = require(ServerScriptService.GlobalServer.Utils.JoinData)
local InvitesCore = require(ReplicatedStorage.GlobalShared.Core.InvitesCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TJoinData = require(ReplicatedStorage.Types.TJoinData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkLobby = NetworkMeta.Server.Lobby
local ClientNetworkLobby = NetworkMeta.Client.Lobby

local EPhase = PadsCore.EPhase
local ERefusal = PadsCore.ERefusal
local EInvite = PadsCore.EInvite

local Tune = table.freeze({
	ZONE_POLL_SECONDS = 0.2,
	-- How long a body put on its spot has to come to rest before it is anchored anyway. Meanwhile the poll trusts it
	-- is on the pad: its client stops it (the controls go off with PadJoined), and the old position can still arrive
	-- for a moment.
	ARRIVAL_GRACE_SECONDS = 1,
	-- A pose fades in over this long; the launch's clips change over this fast.
	POSE_FADE = 0.3,
	LAUNCH_FADE = 0.15,
	-- Into the launch the pods shut for this long before the floor goes (DropBayController's DROP_AT).
	LAUNCH_DROP_AT = 1,
	-- A standing body's root over the floor under its feet.
	STAND_HEIGHT = 3,
	-- Where Exit puts him: this far out from the pad's +Z side, so every pad is turned with its +Z to the way out.
	EXIT_STUDS = 5,
	-- How far outside a pad's zone (studs) a body that says it stepped in may still be: its client counts it on once
	-- its feet reach the edge (PadsCore.STEP_REACH) and stops it there, and the server's copy of a body running in is
	-- the replication buffer behind its client (0.27 s in Studio: 9 studs at the lobby's run). A claim it cannot believe
	-- yet is held this long for a laggier copy to come in.
	STEP_SLACK = 10,
	STEP_WAIT = 0.6,
	-- A JOIN this late on an invite still counts: it left the invitee's screen up to a round trip ago.
	INVITE_SLACK_SECONDS = 1.5,
	-- How soon the same player may invite the same player again: a press held down is one invite.
	INVITE_COOLDOWN_SECONDS = 3,
	-- How soon a host may add or send away the next bot: each change goes to the whole server, which builds the body.
	BOT_GAP_SECONDS = 0.15,
	-- A member still here this long after the party's teleport went out is released anyway: a teleport that neither
	-- completes nor fails must not hold a body anchored and the pad taken.
	TELEPORT_TIMEOUT_SECONDS = 30,
})

local NO_COUNTDOWN = -1

type TPad = {
	Index: number,
	Part: BasePart,
	Phase: number,
	-- The first member; whoever picked the party, or took it over when the host left.
	Host: Player?,
	Members: { Player },
	-- Each member's index into PadsCore.PODS, kept while they stay: a leaver's spot goes to the next to join.
	Spots: { [Player]: number },
	-- The bots its host added, by the place each sits in.
	Bots: { [number]: BotsCore.TBot },
	MaxPlayers: number,
	Mission: TData.TMission,
	-- MapsCore.DIFFICULTIES, by name.
	Difficulty: string,
	IsFriendsOnly: boolean,
	-- The mission (TMission.Id) each member but the host votes for while they choose.
	Votes: { [Player]: number },
	-- os.clock() the countdown ends at, or nil when none is running, and the seconds it runs down from.
	EndsAt: number?,
	Total: number,
	-- os.clock() this host began to choose at (PadsCore.CHOOSE_MOST), and whether the countdown's +15s is used.
	ChoosingSince: number,
	IsTimeAdded: boolean,
	-- The host picked something its friends have not been sent yet: the poll sends it.
	IsPickDirty: boolean,
	-- Destination server reserved during the countdown. Codes never expire and
	-- cost nothing until used, so a cancelled countdown keeps its code for the next one.
	ReservedCode: string?,
	IsReserving: boolean,
	-- os.clock() whoever is still on the pad is released at, set only once the party's teleport went out.
	ReleaseAt: number?,
	-- Counts the parties the pad has held: an invite names the party it came from, not a later one on the same pad.
	Run: number,
}

-- An invite a player holds from a party: who sent it, that party's Run, and the os.clock() it lapses at.
type TInvite = { From: Player, Run: number, EndsAt: number }

local LobbyService = {}

local pads: { TPad } = {}
local padOfPlayer: { [Player]: TPad } = {}
-- The root anchored while its player is on a pad, once it has come to rest there.
local heldRoot: { [Player]: BasePart } = {}
-- Each seated member's pose (a podClips.POSES name), and the clips loaded on their body by name.
type TSeated = { Pose: string, Tracks: { [string]: AnimationTrack }, Playing: AnimationTrack? }
local seated: { [Player]: TSeated } = {}
-- os.clock() until which a player who joined a pad is neither anchored while still moving nor taken off it for
-- standing elsewhere.
local arrivingUntil: { [Player]: number } = {}
-- The last refusal sent per player, so standing on a pad he cannot join tells him once rather than every poll.
local refusalSent: { [Player]: TPad } = {}
-- Bodies whose clients said they stepped onto a pad before the server's copy of them got there: the pad, and until when.
local steppedOn: { [Player]: { Pad: TPad, Until: number } } = {}
-- When each host last changed a bot (Tune.BOT_GAP_SECONDS).
local botChangedAt: { [Player]: number } = {}
-- player -> other UserId -> friends (a pad's host, the rest of its party). Filled asynchronously: IsFriendsWithAsync is
-- a web call, so each pair is fetched once, and the poll every 0.2 s waits on the one fetch in flight.
local friendsOf: { [Player]: { [number]: boolean } } = {}
local friendFetching: { [Player]: { [number]: boolean } } = {}
-- The count last sent to each player on a pad (PadFriends), cleared as they leave it so the next pad sends its own.
local friendsSent: { [Player]: number } = {}
local pollAccumulator = 0
-- The invites each player holds, by the pad they came from.
local invitesTo: { [Player]: { [TPad]: TInvite } } = {}
-- When each player last invited each other one (by user id), and until when a party a player turned down may not
-- invite them again (by pad, for its Run).
local invitedAt: { [Player]: { [number]: number } } = {}
local declinedUntil: { [Player]: { [TPad]: { Run: number, Until: number } } } = {}
-- Until when each player's invites stay turned down by whoever they last invited (by user id), whatever party they are in:
-- stepping off the pad and on again makes a new Run.
local declinedBy: { [Player]: { [number]: number } } = {}

local function secondsLeft(pad: TPad): number
	local endsAt = pad.EndsAt
	if not endsAt then return NO_COUNTDOWN end
	return math.max(endsAt - os.clock(), 0)
end

-- PadState's arguments, in its order.
local function stateOf(
	pad: TPad
): (number, number, number, number, number, number, boolean, number, number, number, boolean)
	local host = pad.Host
	local hostId = if host then host.UserId else 0
	local difficulty = table.find(MapsCore.DIFFICULTIES, pad.Difficulty) or 1
	return pad.Index,
		pad.Phase,
		#pad.Members,
		pad.MaxPlayers,
		pad.Mission.Id,
		difficulty,
		pad.IsFriendsOnly,
		hostId,
		secondsLeft(pad),
		pad.Total,
		pad.IsTimeAdded
end

-- To everybody, or to one player who just joined.
local function sendState(pad: TPad, player: Player?)
	if not player then pad.IsPickDirty = false end
	if player then
		ServerNetworkLobby.PadState.Fire(player, stateOf(pad))
		return
	end

	ServerNetworkLobby.PadState.FireAll(stateOf(pad))
end

local function countBots(pad: TPad): number
	local count = 0
	for _ in pad.Bots do
		count += 1
	end
	return count
end

-- The bots sat in `pad`'s pods, to everybody or to one player who just joined.
local function sendBots(pad: TPad, player: Player?)
	local bots = {}
	for spot, bot in pad.Bots do
		table.insert(bots, {
			Spot = spot,
			UserId = bot.UserId,
			Recruit = bot.Recruit,
			Name = bot.Name,
			Class = bot.Class,
		})
	end
	if player then
		ServerNetworkLobby.PadBots.Fire(player, pad.Index, bots)
	else
		ServerNetworkLobby.PadBots.FireAll(pad.Index, bots)
	end
end

local function clearBots(pad: TPad)
	if next(pad.Bots) == nil then return end
	table.clear(pad.Bots)
	sendBots(pad)
end

-- Who is in the party and what each votes for, to each of them.
local function sendMembers(pad: TPad)
	local members = table.create(#pad.Members)
	for index, member in pad.Members do
		members[index] = { UserId = member.UserId, Vote = pad.Votes[member] or 0 }
	end
	for _, member in pad.Members do
		ServerNetworkLobby.PadMembers.Fire(member, members)
	end
end

local function refuse(player: Player, pad: TPad, reason: number)
	if refusalSent[player] == pad then return end
	refusalSent[player] = pad
	ServerNetworkLobby.PadRefused.Fire(player, pad.Index, reason)
end

local function resetPad(pad: TPad)
	pad.Run += 1
	pad.Phase = EPhase.Empty
	pad.Host = nil
	table.clear(pad.Spots)
	clearBots(pad)
	table.clear(pad.Votes)
	pad.MaxPlayers = PadsCore.DEFAULT_PLAYERS
	pad.Mission = MissionsCore.FirstFor()
	pad.Difficulty = MapsCore.DifficultyOn(MapsCore.DIFFICULTIES[1])
	pad.IsFriendsOnly = false
	pad.EndsAt = nil
	pad.Total = 0
	pad.IsTimeAdded = false
	pad.IsPickDirty = false
	pad.ReleaseAt = nil
end

-- The pad's time runs `seconds` from now.
local function runFor(pad: TPad, seconds: number)
	pad.EndsAt = os.clock() + seconds
	pad.Total = seconds
end

-- `host` picks the party on `pad` from now: their own time to do it, and nothing left picked that is closed to them.
local function beginChoosing(pad: TPad, host: Player)
	pad.Phase = EPhase.Choosing
	pad.Host = host
	pad.Votes[host] = nil
	botFriends.Fetch(host)
	pad.ChoosingSince = os.clock()
	runFor(pad, PadsCore.CHOOSE_SECONDS)
	local profile = DatabaseService.Get(host)
	local standing = if profile then MissionsCore.StandingOf(profile) else nil
	if not standing or not MissionsCore.IsOpenBy(pad.Mission, standing) or #pad.Members == 1 then
		pad.Mission = MissionsCore.FirstFor(standing)
	end
	if not profile or not MapsCore.IsDifficultyOpen(profile, pad.Mission.Name, pad.Difficulty) then
		pad.Difficulty = MapsCore.DifficultyOn(MapsCore.DIFFICULTIES[1])
	end
end

local function prefetchReservedServer(pad: TPad)
	if pad.ReservedCode or pad.IsReserving or RunService:IsStudio() or EPlaceIds.Game == 0 then return end
	pad.IsReserving = true
	task.spawn(function()
		local ok, code = pcall(TeleportService.ReserveServer, TeleportService, EPlaceIds.Game)
		pad.IsReserving = false
		if ok then pad.ReservedCode = code end
	end)
end

-- A full pad has no reason to keep its party waiting, unless its host asked for more time.
local function shortenIfFull(pad: TPad)
	if #pad.Members + countBots(pad) < pad.MaxPlayers or pad.IsTimeAdded then return end
	if secondsLeft(pad) > PadsCore.FULL_COUNTDOWN_SECONDS or not pad.EndsAt then
		runFor(pad, PadsCore.FULL_COUNTDOWN_SECONDS)
	end
end

-- nil while the answer is still being fetched. A friendship goes both ways, so one answer serves the other player too.
local function isFriendOf(player: Player, other: Player): boolean?
	local known = friendsOf[player]
	if not known then
		known = {}
		friendsOf[player] = known
	end

	local fetching = friendFetching[player]
	if not fetching then
		fetching = {}
		friendFetching[player] = fetching
	end

	local otherId = other.UserId
	local cached = known[otherId]
	if cached ~= nil then return cached end
	if fetching[otherId] then return nil end

	fetching[otherId] = true
	task.spawn(function()
		local ok, result = pcall(player.IsFriendsWithAsync, player, otherId)
		local isFriend = ok and result == true
		fetching[otherId] = nil
		known[otherId] = isFriend
		local theirs = friendsOf[other]
		if ok and theirs then theirs[player.UserId] = isFriend end
	end)

	return nil
end

-- Whether the player could join this pad now, and the refusal to show if not (0 for one that needs no notice). A
-- player the party invited needs no friendship with its host, nor to have opened what it plays.
local function canJoin(player: Player, pad: TPad, isInvited: boolean?): (boolean, number)
	if pad.Phase == EPhase.Empty then return true, 0 end
	if pad.Phase == EPhase.Choosing and not isInvited then return false, ERefusal.Busy end
	if pad.Phase == EPhase.Teleporting or #pad.Members >= pad.MaxPlayers then return false, 0 end

	local profile = DatabaseService.Get(player)
	if not profile then return false, 0 end
	if isInvited then return true, 0 end
	local mission = pad.Mission
	if not MissionsCore.IsOpenBy(mission, MissionsCore.StandingOf(profile)) then return false, ERefusal.Locked end
	if not MapsCore.IsUnlocked(profile, mission.MapName) then return false, ERefusal.Locked end
	if not MapsCore.IsDifficultyOpen(profile, mission.Name, pad.Difficulty) then return false, ERefusal.Locked end

	local host = pad.Host
	if pad.IsFriendsOnly and host and host ~= player then
		local isFriend = isFriendOf(player, host)
		if isFriend == nil then return false, 0 end
		if not isFriend then return false, ERefusal.FriendsOnly end
	end

	return true, 0
end

-- Each member's friends among the rest of the party, sent as it changes. A friendship still being fetched counts as
-- none until its answer comes, and the poll sends it then.
local function sendFriends(pad: TPad)
	for _, member in pad.Members do
		local count = 0
		for _, other in pad.Members do
			if other == member or not isFriendOf(member, other) then continue end
			count += 1
		end
		if friendsSent[member] == count then continue end
		friendsSent[member] = count
		ServerNetworkLobby.PadFriends.Fire(member, count)
	end
end

local function getRoot(player: Player): BasePart?
	local characterEntity = getCharacterEntityFromPlayer(player)
	return if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
end

-- Why `inviter`, on `pad`, may not invite `target` now (PadsCore.EInvite), or nil when they may.
local function inviteRefusal(inviter: Player, target: Player, pad: TPad): number?
	local onPad = padOfPlayer[target]
	if onPad then return if onPad == pad then EInvite.Joined else EInvite.InParty end
	if #pad.Members >= pad.MaxPlayers then return EInvite.Full end
	local profile = DatabaseService.Get(target)
	if not profile or not getRoot(target) then return EInvite.Away end
	local turnedDown = declinedUntil[target]
	local declined = if turnedDown then turnedDown[pad] else nil
	if declined and declined.Run == pad.Run and os.clock() < declined.Until then return EInvite.Declined end
	local refusedMe = declinedBy[target]
	if refusedMe and os.clock() < (refusedMe[inviter.UserId] or 0) then return EInvite.Declined end
	return nil
end

-- The body's root standing on the pad's top over the pad-space point (x, z), facing as it does now. Written to the
-- root's CFrame, never PivotTo: an R6 character's pivot is its Head, 1.5 studs higher.
local function standingAt(pad: TPad, rootPart: BasePart, x: number, z: number): CFrame
	local part = pad.Part
	local position = part.CFrame:PointToWorldSpace(Vector3.new(x, part.Size.Y / 2 + Tune.STAND_HEIGHT, z))
	return CFrame.new(position) * rootPart.CFrame.Rotation
end

-- The root in the member's pod's seat, facing out of its door.
local function standingOnSpot(pad: TPad, spot: number): CFrame
	return PadsCore.SeatAt(pad.Part, spot)
end

-- Plays the clip `name` (podClips) on `player`'s body from the server, so every client sees it, taking over from the
-- one playing over `fade` seconds.
local function playClip(player: Player, name: string, fade: number)
	local seat = seated[player]
	local clip = podClips.CLIPS[name]
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if not seat or not clip or not animator then return end
	local track = seat.Tracks[name]
	if not track or track.Parent == nil then
		local animation = Instance.new("Animation")
		animation.AnimationId = clip.Id
		track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = clip.IsLooped
		seat.Tracks[name] = track
	end
	if seat.Playing == track and track.IsPlaying then return end
	if seat.Playing then seat.Playing:Stop(fade) end
	track:Play(fade)
	seat.Playing = track
end

-- Sits `player` in their place's pose.
local function sit(player: Player, pad: TPad)
	local seat = seated[player]
	if not seat then
		local pose = PadsCore.POSES[pad.Spots[player] or 1] or PadsCore.POSES[1]
		seat = { Pose = pose, Tracks = {}, Playing = nil }
		seated[player] = seat
	end
	playClip(player, seat.Pose, Tune.POSE_FADE)
end

local function unsit(player: Player)
	local seat = seated[player]
	seated[player] = nil
	if not seat then return end
	for _, track in seat.Tracks do
		track:Stop(Tune.LAUNCH_FADE)
	end
end

-- The lowest spot nobody sits in, bots included (Join has sent one away for a player where it was full).
local function freeSpot(pad: TPad): number
	for index in PadsCore.PODS do
		local isTaken = false
		for _, taken in pad.Spots do
			if taken == index then
				isTaken = true
				break
			end
		end
		if not isTaken and not pad.Bots[index] then return index end
	end

	return 1
end

-- Anchored in its seat, so nobody can push it out of a party that is about to leave, and posed. Put in the seat again
-- first, in case the client's old position arrived after Join put it there. The pose's clip covers every joint, so a
-- walk clip the anchoring cut short is never seen under it.
local function hold(player: Player, pad: TPad, rootPart: BasePart)
	local spot = pad.Spots[player]
	if spot then rootPart.CFrame = standingOnSpot(pad, spot) end
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.Anchored = true
	heldRoot[player] = rootPart
	sit(player, pad)
end

-- Free to walk again, and off the pad in front of it if it still sits in its bay (a respawn's new body does not).
local function release(player: Player, pad: TPad)
	local held = heldRoot[player]
	heldRoot[player] = nil
	unsit(player)
	if held then held.Anchored = false end
	local rootPart = getRoot(player)
	if not rootPart or not PadsCore.IsInParty(pad.Part, rootPart.Position) then return end
	rootPart.CFrame = standingAt(pad, rootPart, 0, pad.Part.Size.Z / 2 + Tune.EXIT_STUDS)
end

function LobbyService.Join(player: Player, pad: TPad, isInvited: boolean?)
	if padOfPlayer[player] then return end
	local isAllowed, refusal = canJoin(player, pad, isInvited)
	if not isAllowed then
		if refusal ~= 0 then refuse(player, pad, refusal) end
		return
	end

	refusalSent[player] = nil
	invitesTo[player] = nil
	-- A player before a bot: their own, or in a full party the one in the last place, gets up for them.
	local isFull = #pad.Members + countBots(pad) >= pad.MaxPlayers
	local own, last: number? = nil, nil
	for taken, bot in pad.Bots do
		if bot.UserId == player.UserId then own = taken end
		if isFull and (not last or taken > last) then last = taken end
	end
	local leaving = own or last
	if leaving then
		pad.Bots[leaving] = nil
		sendBots(pad)
	end
	local spot = freeSpot(pad)
	pad.Members[#pad.Members + 1] = player
	pad.Spots[player] = spot
	padOfPlayer[player] = pad
	AnalyticsEventsService.LogOnboarding(player, "PadEntered")
	if pad.Phase == EPhase.Open then AnalyticsEventsService.LogOnboarding(player, "PartyMade") end
	arrivingUntil[player] = os.clock() + Tune.ARRIVAL_GRACE_SECONDS

	-- Sat in its pod at once; a body still loading is held by the first poll that finds its root.
	local rootPart = getRoot(player)
	if rootPart then hold(player, pad, rootPart) end

	if pad.Phase == EPhase.Empty then
		beginChoosing(pad, player)
	elseif pad.Phase == EPhase.Choosing then
		-- Somebody to choose with: the host's time starts over, up to CHOOSE_MOST in all.
		local most = pad.ChoosingSince + PadsCore.CHOOSE_MOST - os.clock()
		runFor(pad, math.clamp(most, secondsLeft(pad), PadsCore.CHOOSE_SECONDS))
	else
		shortenIfFull(pad)
	end

	-- The state first: both go out in one buffer in call order, and a client told it is on a pad it still knows as
	-- Empty shows the queue screen (EXIT, the countdown) for a moment before the host's party screen.
	sendState(pad)
	ServerNetworkLobby.PadJoined.Fire(player, pad.Index)
	sendMembers(pad)
	sendFriends(pad)
end

function LobbyService.Leave(player: Player)
	local pad = padOfPlayer[player]
	if not pad then return end
	padOfPlayer[player] = nil
	arrivingUntil[player] = nil
	friendsSent[player] = nil
	pad.Spots[player] = nil
	pad.Votes[player] = nil
	local index = table.find(pad.Members, player)
	if index then table.remove(pad.Members, index) end

	-- The next in line holds the party: a made one as it was picked, one still being picked with time of their own.
	if #pad.Members == 0 then
		resetPad(pad)
	elseif pad.Host == player and pad.Phase == EPhase.Choosing then
		beginChoosing(pad, pad.Members[1])
	elseif pad.Host == player then
		pad.Host = pad.Members[1]
		-- They were that host's friends, and that host's to add.
		clearBots(pad)
		botFriends.Fetch(pad.Members[1])
	end

	release(player, pad)
	if player.Parent then ServerNetworkLobby.PadJoined.Fire(player, 0) end
	sendState(pad)
	sendMembers(pad)
	sendFriends(pad)
end

-- The menu's locks and requirements (GDD 8: show the exact requirement in matchmaking): each map's boss kills, and each
-- mission's best at each difficulty with the unlocks its player has been shown, and whether they finished it, bought it
-- and saw it open. Sent as the profile loads, as a mission is bought and as a console command changes them: the rest only
-- change in a match.
function LobbyService.SendMapRecords(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local bossKills = profile.BossKills or {}
	local kills = table.create(#MapsCore.LIST)
	for index, map in MapsCore.LIST do
		kills[index] = math.min(bossKills[map.Name] or 0, 65535)
	end

	local shown = profile.DifficultyShown or {}
	local missions = table.create(#MissionsCore.LIST)
	for index, mission in MissionsCore.LIST do
		local bests = MapsCore.DifficultyBestsOf(profile, mission.Name)
		for each, best in bests do
			bests[each] = math.min(best, 65535)
		end
		missions[index] = {
			DifficultyBests = bests,
			Shown = shown[mission.Name] or 1,
			IsDone = MissionsCore.Has(profile, mission.Name, "IsDone"),
			IsBought = MissionsCore.Has(profile, mission.Name, "IsBought"),
			IsShown = MissionsCore.Has(profile, mission.Name, "IsShown"),
		}
	end

	ServerNetworkLobby.MapRecords.Fire(player, { BossKills = kills, Missions = missions })
end

-- The launch's clips on every member of `pad`, from the pods shutting to the ride down, until its run ends or the
-- launch goes nowhere.
local function playLaunch(pad: TPad, run: number)
	local function isOn(): boolean
		return pad.Phase == EPhase.Teleporting and pad.Run == run
	end

	task.wait(podClips.CLIPS.PoseDoorOut.Seconds - 0.05)
	if not isOn() then return end
	for _, member in pad.Members do
		playClip(member, "Seat", Tune.LAUNCH_FADE)
	end
	task.wait(Tune.LAUNCH_DROP_AT - podClips.CLIPS.PoseDoorOut.Seconds + 0.05)
	if not isOn() then return end
	for _, member in pad.Members do
		playClip(member, "Launch", Tune.LAUNCH_FADE)
	end
	task.wait(podClips.CLIPS.Launch.Seconds - 0.05)
	if not isOn() then return end
	for _, member in pad.Members do
		playClip(member, "Ride", Tune.LAUNCH_FADE)
	end
end

local function startTeleport(pad: TPad)
	pad.Phase = EPhase.Teleporting
	pad.EndsAt = nil
	sendState(pad)

	-- The launch: every member braces as its pod shuts, the floor goes, and they ride it down.
	local run = pad.Run
	-- A pose far from the seat has a clip of its own back into it; the rest fade there.
	for _, member in pad.Members do
		-- As they go, not once they are there: a teleport that fails leaves them in an ordinary lobby.
		LobbyTutorialService.Finish(member)
		local seat = seated[member]
		local out = if seat then podClips.OUTS[seat.Pose] else nil
		playClip(member, out or "Seat", if out then Tune.LAUNCH_FADE else Tune.POSE_FADE)
	end
	task.spawn(playLaunch, pad, run)
	-- The teleport goes out as the floor goes, not once the fall is over: a reserved server only starts booting when
	-- its first teleport comes, so it boots under the fall. Each client holds its cover until its fall is over
	-- (TeleportCoverController.HoldUntil), and has had the launch's state for this long already.
	task.wait(Tune.LAUNCH_DROP_AT)
	-- Emptied or started over while its pods shut.
	if pad.Phase ~= EPhase.Teleporting or pad.Run ~= run or #pad.Members == 0 then return end

	-- Read everything before the next yield: a member leaving mid-teleport can empty the pad.
	local players = table.clone(pad.Members)
	local bots = {}
	for _, bot in pad.Bots do
		table.insert(bots, bot)
	end
	local message: TJoinData.TMessage = {
		SupposedPlayers = #players,
		Bots = if #bots > 0 then bots else nil,
		PadName = pad.Part.Name,
		MapName = pad.Mission.MapName,
		Difficulty = pad.Difficulty,
		Mission = pad.Mission.Name,
		HostUserId = if pad.Host then pad.Host.UserId else nil,
		SentAtMs = DateTime.now().UnixTimestampMillis,
	}
	local placeId = EPlaceIds.Game
	local reservedCode = pad.ReservedCode

	local ok, err = pcall(function()
		if RunService:IsStudio() then
			-- The whole fall still plays before its pods come back up.
			task.wait(PadsCore.LAUNCH_SECONDS - Tune.LAUNCH_DROP_AT)
			error("Studio cannot teleport: play the lobby in a live server", 0)
		end
		if placeId == 0 then error("no arena place id (EPlaceIds)", 0) end
		local token = HttpService:GenerateGUID(false)
		-- The match is told its own code, to list itself for friends its players invite (JoinData.OpenAsync).
		local code = reservedCode or TeleportService:ReserveServer(placeId)
		message.AccessCode = code
		JoinData.StoreAsync(token, message)

		TeleportService:TeleportToPrivateServer(placeId, code, players, nil, { SecureToken = token })
	end)

	if ok then
		for _, member in players do
			AnalyticsEventsService.LogOnboarding(member, "SentToRun")
		end
		-- The code is spent on this party; the next one reserves its own.
		if pad.ReservedCode == reservedCode then pad.ReservedCode = nil end
	else
		warn("[LobbyService] teleport failed:", err)
	end
	-- All of the party left meanwhile: the pad is empty, or another party's, and none of this is theirs.
	if pad.Run ~= run then return end

	if ok then
		-- The members stay on the pad, shown as teleporting, until they leave the server or TELEPORT_TIMEOUT_SECONDS
		-- runs out.
		pad.ReleaseAt = os.clock() + Tune.TELEPORT_TIMEOUT_SECONDS
		return
	end

	-- Whoever is still here stays queued and gets a fresh countdown.
	if #pad.Members == 0 then
		resetPad(pad)
	else
		pad.Phase = EPhase.Open
		runFor(pad, PadsCore.COUNTDOWN_SECONDS)
		-- Back in the bay: each in its pose again.
		for _, member in pad.Members do
			local seat = seated[member]
			if seat then playClip(member, seat.Pose, Tune.POSE_FADE) end
		end
	end

	sendState(pad)
end

-- A party the player could join now: an empty pad first, so Play makes him a host; else a party with room.
local function findPadForPlay(player: Player): TPad?
	for _, pad in pads do
		if pad.Phase == EPhase.Empty then return pad end
	end

	for _, pad in pads do
		if pad.Phase == EPhase.Open and canJoin(player, pad) then return pad end
	end

	return nil
end

-- Joins each body whose client said it stepped onto a pad once the server's copy of it is there, every frame until it
-- is or the claim runs out: the zone poll alone answered a quarter of a second late or, for a body its client stopped
-- on the edge, not at all.
local function checkSteps()
	local now = os.clock()
	for player, step in steppedOn do
		local rootPart = getRoot(player)
		local isOn = rootPart ~= nil and PadsCore.IsOnPad(step.Pad.Part, rootPart.Position, Tune.STEP_SLACK)
		if not isOn and now < step.Until and not padOfPlayer[player] then continue end
		steppedOn[player] = nil
		if isOn and not padOfPlayer[player] then LobbyService.Join(player, step.Pad) end
	end
end

local function poll()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local rootPart = getRoot(player)
		local position = if rootPart then rootPart.Position else nil

		local current = padOfPlayer[player]
		local isArriving = (arrivingUntil[player] or 0) > now
		if current and rootPart and heldRoot[player] ~= rootPart then hold(player, current, rootPart) end

		-- Held, he cannot walk off; out of his bay all the same means he died or respawned.
		if current and not isArriving and (not position or not PadsCore.IsInParty(current.Part, position)) then
			if current.Phase ~= EPhase.Teleporting then LobbyService.Leave(player) end
			continue
		end

		if current or not position then continue end

		local isOnAny = false
		for _, pad in pads do
			if not PadsCore.IsOnPad(pad.Part, position, PadsCore.STEP_REACH) then continue end
			isOnAny = true
			LobbyService.Join(player, pad)
			break
		end

		-- Off every pad: the next pad he steps on may tell him why it refuses, even the same one again.
		if not isOnAny then refusalSent[player] = nil end
	end

	for _, pad in pads do
		if pad.IsPickDirty then sendState(pad) end
		sendFriends(pad)
		local releaseAt = pad.ReleaseAt
		if releaseAt and now >= releaseAt then
			-- Leave takes each off the members list, and the last one resets the pad.
			for _, member in table.clone(pad.Members) do
				LobbyService.Leave(member)
			end
			continue
		end

		local endsAt = pad.EndsAt
		if not endsAt or now < endsAt then continue end
		if pad.Phase == EPhase.Open then
			task.spawn(startTeleport, pad)
		elseif pad.Phase == EPhase.Choosing and pad.Host then
			-- Picked nothing in time: the pad goes back to whoever comes next.
			local host = pad.Host
			ServerNetworkLobby.PadRefused.Fire(host, pad.Index, ERefusal.Idle)
			LobbyService.Leave(host)
		end
	end
end

-- What paying for `mission` does to `profile`: open whatever its owner's level. Opened some other way while the dialog was
-- up (a level gained, the same bought twice), its worth comes back as Gems: a receipt is never declined.
function LobbyService.GrantMission(profile: TProfile.TProfile, mission: TData.TMission)
	local standing = MissionsCore.StandingOf(profile)
	if standing.Bought[mission.Name] or standing.Level >= mission.Level then
		profile.Gems += ShopCore.RobuxToGems(MissionsCore.ROBUX[mission.Name].Price)
		AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, `Mission {mission.Name}`)
		return
	end
	MissionsCore.Mark(profile, mission.Name, "IsBought")
end

-- `player` has bought a mission, or a command has done as much: their map shows it open, with time on their pad to see it
-- and make a party of it.
function LobbyService.TellMissionBought(player: Player)
	local pad = padOfPlayer[player]
	if pad and pad.Host == player and pad.Phase == EPhase.Choosing and secondsLeft(pad) < PadsCore.CHOOSE_SECONDS then
		runFor(pad, PadsCore.CHOOSE_SECONDS)
		sendState(pad)
	end
	LobbyService.SendMapRecords(player)
end

LobbyService.OnStart = function()
	for _, mission in MissionsCore.LIST do
		local robux = MissionsCore.ROBUX[mission.Name]
		if not robux then continue end
		-- Once the dialog has closed, so it unlocks in front of its buyer and never under it.
		PurchasesService.Register(robux.Product, function(player: Player, profile: TProfile.TProfile)
			LobbyService.GrantMission(profile, mission)
			return true,
				function()
					AnalyticsEventsService.LogOffer(player, `Mission {mission.Name}`, "Bought")
					LobbyService.TellMissionBought(player)
				end
		end, true)
	end

	for index, part in PadsCore.GetPads() do
		local pad: TPad = {
			Index = index,
			Part = part,
			Phase = EPhase.Empty,
			Host = nil,
			Members = {},
			Spots = {},
			Bots = {},
			MaxPlayers = PadsCore.DEFAULT_PLAYERS,
			Mission = MissionsCore.FirstFor(),
			Difficulty = MapsCore.DifficultyOn(MapsCore.DIFFICULTIES[1]),
			IsFriendsOnly = false,
			Votes = {},
			EndsAt = nil,
			Total = 0,
			ChoosingSince = 0,
			IsTimeAdded = false,
			IsPickDirty = false,
			ReservedCode = nil,
			IsReserving = false,
			ReleaseAt = nil,
			Run = 0,
		}
		pads[index] = pad
	end

	if #pads == 0 then warn("[LobbyService] no pads under Workspace.Lobby.Pads") end

	RunService.Heartbeat:Connect(function(dt: number)
		if next(steppedOn) then checkSteps() end
		pollAccumulator += dt
		if pollAccumulator < Tune.ZONE_POLL_SECONDS then return end
		pollAccumulator = 0
		poll()
	end)
end

-- A friend invited from inside a match lands here (an invite cannot reach a reserved server): on to that match, with
-- a token of their own, if it still takes friends. If it does not, or the hop fails, they simply stay in the lobby.
local function sendToMatch(player: Player, jobId: string)
	if RunService:IsStudio() or EPlaceIds.Game == 0 then return end
	LobbyTutorialService.Hold(player, true)
	LobbyTutorialService.WaitReadyAsync(player)
	if not player.Parent then return end
	local match = JoinData.FindOpenAsync(jobId)
	if not player.Parent then return end
	if not match then
		LobbyTutorialService.TurnAway(player)
		return
	end

	local token = HttpService:GenerateGUID(false)
	local ok, err = pcall(function()
		JoinData.StoreAsync(token, {
			SupposedPlayers = 0,
			PadName = "",
			MapName = match.MapName,
			Difficulty = match.Difficulty,
			IsInvited = true,
		})
		if not player.Parent then return end
		TeleportService:TeleportToPrivateServer(EPlaceIds.Game, match.AccessCode, { player }, nil, {
			SecureToken = token,
		})
	end)
	if ok then
		VisitsService.MarkSent(player, "friend's match")
		LobbyTutorialService.PassOn(player)
		return
	end
	warn(`[LobbyService] sending {player.Name} on to their friend's match failed: {err}`)
	LobbyTutorialService.TurnAway(player)
end

LobbyService.OnPlayerConnected = function(player: Player)
	for _, pad in pads do
		sendState(pad, player)
		if next(pad.Bots) then sendBots(pad, player) end
	end

	local joinData = player:GetJoinData() :: TJoinData.TJoin
	local jobId = InvitesCore.MatchOf(joinData.LaunchData)
	if jobId then task.spawn(sendToMatch, player, jobId) end
end :: TPlayerEvents.OnPlayerConnected

LobbyService.OnDataLoaded = function(player: Player)
	LobbyService.SendMapRecords(player)
end :: TPlayerEvents.OnDataLoaded

LobbyService.OnPlayerDisconnected = function(player: Player)
	LobbyService.Leave(player)
	steppedOn[player] = nil
	botChangedAt[player] = nil
	arrivingUntil[player] = nil
	refusalSent[player] = nil
	friendsOf[player] = nil
	friendFetching[player] = nil
	invitesTo[player] = nil
	invitedAt[player] = nil
	declinedUntil[player] = nil
	declinedBy[player] = nil
	botFriends.Forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

-- The Exit button. Leaving is always allowed but for a party already on its way.
ClientNetworkLobby.LeavePad.On(function(player: Player)
	local pad = padOfPlayer[player]
	if not pad or pad.Phase == EPhase.Teleporting then return end
	LobbyService.Leave(player)
end)

-- The client asks the moment its body crosses into a pad's zone, so it is put on its spot then rather than at the
-- next poll. The poll still finds anyone who never asks.
-- Its client stopped it on a pad: joined as soon as the server's copy of the body is there too (checkSteps).
ClientNetworkLobby.StepOnPad.On(function(player: Player, index: number)
	local pad = pads[index]
	if not pad or padOfPlayer[player] then return end
	steppedOn[player] = { Pad = pad, Until = os.clock() + Tune.STEP_WAIT }
	checkSteps()
end)

ClientNetworkLobby.Play.On(function(player: Player)
	if padOfPlayer[player] then return end
	if not getCharacterEntityFromPlayer(player) then return end
	if not DatabaseService.Get(player) then return end
	local pad = findPadForPlay(player)
	if not pad then
		ServerNetworkLobby.PadRefused.Fire(player, 0, ERefusal.NoFreePad)
		return
	end

	LobbyService.Join(player, pad)
end)

-- Anyone in a party with room, being picked or open, may invite anyone in this server. The invitee holds it until it
-- lapses or they answer; a second press on the same player is the same invite and is not sent again.
ClientNetworkLobby.InvitePlayer.On(function(player: Player, userId: number)
	local pad = padOfPlayer[player]
	if not pad or pad.Phase == EPhase.Teleporting then return end
	local target = Players:GetPlayerByUserId(userId)
	if not target or target == player then return end
	local sent = invitedAt[player]
	if not sent then
		sent = {}
		invitedAt[player] = sent
	end
	local now = os.clock()
	if now - (sent[userId] or -math.huge) < Tune.INVITE_COOLDOWN_SECONDS then return end
	sent[userId] = now

	local refusal = inviteRefusal(player, target, pad)
	if refusal then
		ServerNetworkLobby.InviteAnswered.Fire(player, userId, refusal)
		return
	end

	local held = invitesTo[target]
	if not held then
		held = {}
		invitesTo[target] = held
	end
	local current = held[pad]
	local isNew = not current or current.Run ~= pad.Run or now >= current.EndsAt
	if isNew then
		held[pad] = { From = player, Run = pad.Run, EndsAt = now + PadsCore.INVITE_SECONDS }
		ServerNetworkLobby.Invited.Fire(target, pad.Index, player.UserId, PadsCore.INVITE_SECONDS)
	end
	ServerNetworkLobby.InviteAnswered.Fire(player, userId, EInvite.Sent)
end)

-- JOIN puts the invitee on the party's pad wherever they stand, as a step onto it would; a friends-only party lets them
-- in. Either answer is told to whoever sent the invite.
ClientNetworkLobby.AnswerInvite.On(function(player: Player, index: number, isJoining: boolean)
	local pad = pads[index]
	local held = invitesTo[player]
	local invite = if pad and held then held[pad] else nil
	if not pad or not held or not invite then return end
	held[pad] = nil
	local inviter = invite.From
	local isSameParty = invite.Run == pad.Run and pad.Phase ~= EPhase.Teleporting
	if not isJoining then
		local refused = declinedBy[player] or {}
		refused[inviter.UserId] = os.clock() + PadsCore.INVITE_DECLINED_SECONDS
		declinedBy[player] = refused
		if isSameParty then
			local declined = declinedUntil[player] or {}
			declined[pad] = { Run = pad.Run, Until = os.clock() + PadsCore.INVITE_DECLINED_SECONDS }
			declinedUntil[player] = declined
		end
		if inviter.Parent then ServerNetworkLobby.InviteAnswered.Fire(inviter, player.UserId, EInvite.Declined) end
		return
	end

	if padOfPlayer[player] or not getRoot(player) then return end
	if not isSameParty or os.clock() > invite.EndsAt + Tune.INVITE_SLACK_SECONDS then
		ServerNetworkLobby.PadRefused.Fire(player, pad.Index, ERefusal.Expired)
		return
	end

	LobbyService.Join(player, pad, true)
	if padOfPlayer[player] ~= pad or not inviter.Parent then return end
	ServerNetworkLobby.InviteAnswered.Fire(inviter, player.UserId, EInvite.Joined)
end)

-- The call to teleport returned, but this player's teleport did not start: release him so he can queue again.
TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
	warn(`[LobbyService] teleport of {player.Name} failed: {result.Name} {message}`)
	-- An invited one stays (sendToMatch).
	LobbyTutorialService.Hold(player, false)
	local pad = padOfPlayer[player]
	if not pad or pad.Phase ~= EPhase.Teleporting then return end
	LobbyService.Leave(player)
end)

-- A mission, its map or a difficulty switched off while a party waits for it: the party goes to the host's furthest
-- mission left open instead, or plays the next easier difficulty. One already on its way is put right where it lands
-- (MatchService).
SwitchesCore.Observe(function()
	for _, pad in pads do
		if pad.Phase == EPhase.Teleporting then continue end
		local difficulty = MapsCore.DifficultyOn(pad.Difficulty)
		local isOn = MissionsCore.IsInGame(pad.Mission)
		if isOn and difficulty == pad.Difficulty then continue end
		if not isOn then
			local host = pad.Host
			local profile = if host then DatabaseService.Get(host) else nil
			pad.Mission = MissionsCore.FirstFor(if profile then MissionsCore.StandingOf(profile) else nil)
			difficulty = MapsCore.DifficultyOn(MapsCore.DIFFICULTIES[1])
		end
		pad.Difficulty = difficulty
		sendState(pad)
	end
end)

ClientNetworkLobby.PickParty.On(
	function(
		player: Player,
		maxPlayers: number,
		missionId: number,
		difficultyIndex: number,
		isFriendsOnly: boolean,
		isMade: boolean
	)
		local pad = padOfPlayer[player]
		if not pad or pad.Host ~= player or pad.Phase ~= EPhase.Choosing then return end
		if maxPlayers < 1 or maxPlayers > PadsCore.MAX_PLAYERS then return end
		local mission = MissionsCore.Of(missionId)
		local difficulty = MapsCore.DIFFICULTIES[difficultyIndex]
		if not mission or not difficulty then return end
		local profile = DatabaseService.Get(player)
		if not profile or not MissionsCore.IsOpenBy(mission, MissionsCore.StandingOf(profile)) then return end
		if not MapsCore.IsUnlocked(profile, mission.MapName) then return end
		if not MapsCore.IsDifficultyOpen(profile, mission.Name, difficulty) then return end

		-- Never smaller than who is already in it.
		pad.MaxPlayers = math.max(maxPlayers, #pad.Members)
		pad.Mission = mission
		pad.Difficulty = difficulty
		pad.IsFriendsOnly = isFriendsOnly
		if not isMade then
			pad.IsPickDirty = true
			return
		end

		pad.Phase = EPhase.Open
		for _, member in pad.Members do
			AnalyticsEventsService.LogOnboarding(member, "PartyMade")
		end
		pad.IsTimeAdded = false
		runFor(pad, PadsCore.COUNTDOWN_SECONDS)
		shortenIfFull(pad)
		prefetchReservedServer(pad)
		sendState(pad)
	end
)

-- Only which unlock was seen, and never past what is open: it opens nothing.
ClientNetworkLobby.DifficultyShown.On(function(player: Player, missionId: number, difficultyIndex: number)
	local mission = MissionsCore.Of(missionId)
	local profile = DatabaseService.Get(player)
	if not mission or not profile then return end
	local shown = math.min(difficultyIndex, MapsCore.HardestOpen(profile, mission.Name))
	if shown <= ((profile.DifficultyShown or {})[mission.Name] or 1) then return end
	DatabaseService.Update(player, function(draft)
		local all = draft.DifficultyShown or {}
		all[mission.Name] = shown
		draft.DifficultyShown = all
		return true
	end)
end)

-- Sold to a host choosing at the map, and only with nothing but its level in the way.
ClientNetworkLobby.BuyMission.On(function(player: Player, missionId: number)
	local pad = padOfPlayer[player]
	if not pad or pad.Host ~= player or pad.Phase ~= EPhase.Choosing then return end
	local mission = MissionsCore.Of(missionId)
	local profile = DatabaseService.Get(player)
	if not mission or not profile then return end
	local robux = MissionsCore.PriceFor(mission, MissionsCore.StandingOf(profile))
	if not robux then return end

	-- However often it is asked for, the pad is held BUY_SECONDS past CHOOSE_MOST at most.
	if os.clock() - pad.ChoosingSince < PadsCore.CHOOSE_MOST and secondsLeft(pad) < PadsCore.BUY_SECONDS then
		runFor(pad, PadsCore.BUY_SECONDS)
		sendState(pad)
	end
	AnalyticsEventsService.LogOffer(player, `Mission {mission.Name}`, "Asked")
	PurchasesService.Prompt(player, robux.Product)
end)

-- Only which unlock was seen, and never of one still shut: it opens nothing.
ClientNetworkLobby.MissionShown.On(function(player: Player, missionId: number)
	local mission = MissionsCore.Of(missionId)
	local profile = DatabaseService.Get(player)
	if not mission or not profile or MissionsCore.Has(profile, mission.Name, "IsShown") then return end
	if not MissionsCore.IsOpenBy(mission, MissionsCore.StandingOf(profile)) then return end
	DatabaseService.Update(player, function(draft)
		MissionsCore.Mark(draft, mission.Name, "IsShown")
		return true
	end, MissionsCore.MARKS_ROOTS)
end)

-- A vote decides nothing: the host sees it and picks.
ClientNetworkLobby.VoteMission.On(function(player: Player, missionId: number)
	local pad = padOfPlayer[player]
	if not pad or pad.Phase ~= EPhase.Choosing or pad.Host == player then return end
	local mission = MissionsCore.Of(missionId)
	if not mission or not MissionsCore.IsInGame(mission) or pad.Votes[player] == missionId then return end
	pad.Votes[player] = missionId
	sendMembers(pad)
end)

-- The host's ADD BOT over a free place, or a bot sent away again. Whose bot it is (botFriends: the friend they play with the
-- most, not in this server nor in the party already, else one of ours), its class and its guns are drawn here: the client names a place and no more.
ClientNetworkLobby.ChangeBot.On(function(player: Player, spot: number, isAdding: boolean)
	local pad = padOfPlayer[player]
	if not pad or pad.Host ~= player or pad.Phase ~= EPhase.Open then return end
	local now = os.clock()
	if now - (botChangedAt[player] or -math.huge) < Tune.BOT_GAP_SECONDS then return end
	botChangedAt[player] = now
	if not isAdding then
		local sent = pad.Bots[spot]
		if not sent then return end
		botFriends.SendAway(player, sent)
		pad.Bots[spot] = nil
		sendBots(pad)
		return
	end
	if not SwitchesCore.IsSystemOn(ESystems.Bots) then return end
	if spot < 1 or spot > math.min(pad.MaxPlayers, #PadsCore.PODS) or pad.Bots[spot] then return end
	for _, taken in pad.Spots do
		if taken == spot then return end
	end
	local count = countBots(pad)
	if count >= BotsCore.MOST or #pad.Members + count >= pad.MaxPlayers then return end

	local bot = botFriends.Draw(player, pad.Bots, pad.Mission.Name)
	if not bot then return end
	pad.Bots[spot] = bot
	-- The bots first: the client that is told the clock is short knows why.
	sendBots(pad)
	shortenIfFull(pad)
	sendState(pad)
end)

ClientNetworkLobby.ChangeCountdown.On(function(player: Player, isAdding: boolean)
	local pad = padOfPlayer[player]
	if not pad or pad.Host ~= player or pad.Phase ~= EPhase.Open then return end
	if not isAdding then
		-- At once, however little is left: a clock still counting after the press read as a button that did nothing.
		task.spawn(startTeleport, pad)
		return
	end
	if pad.IsTimeAdded then return end
	pad.IsTimeAdded = true
	runFor(pad, secondsLeft(pad) + PadsCore.ADD_SECONDS)
	sendState(pad)
end)

return Ignis.Register(LobbyService)
