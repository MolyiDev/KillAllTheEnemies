-- The bots a party was made with (BotsCore), for whoever would not play alone: each comes down in a pod of its own as the
-- run begins and plays as a teammate would, a worse one (the user's, 2026-12-31: "just like bravo in the third mission").
-- It goes with a player and shoots (Utils/gunners: nobody has to look after one, and each deals SHARE of what the squad
-- does), buys its next gun some time after the player it follows has bought theirs, casts one ability of its class
-- (BotsCore.CLASSES), weaker and seldom, and daps, plays rock paper scissors, waves back and copies a dance (Hands).
--
-- **A run with bots is the size of its players**: no wave, boss, event or prize counts one, so they make no Gold and no
-- Gems of their own; what one kills is its player's. Only the records know: a run with a bot is a squad's (MatchService).
-- They neither keep a run going once nobody else stands nor stand anybody up: a revive is worth what it was.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EmotesService = require(ServerScriptService.GlobalServer.Services.EmotesService)
local AOIService = require(script.Parent.AOIService)
local EconomyService = require(script.Parent.EconomyService)
local PodService = require(script.Parent.PodService)
local RoundService = require(script.Parent.RoundService)
local WeaponService = require(script.Parent.WeaponService)
local Hands = require(script.Hands)
local Types = require(script.Types)
local gunners = require(script.Parent.Parent.Utils.gunners)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local standIns = require(ReplicatedStorage.GlobalShared.Utils.standIns)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkBots = NetworkMeta.Server.Bots

local Tune = table.freeze({
	-- Of what the squad deals, each bot's part. About two thirds of it lands.
	SHARE = 0.15,
	SPEED = 20,
	-- Nearer its place than Bravo's keep: a bot is always there, and further off it stood over its player.
	SLACK = 3,
	TICK = 0.1,
	-- Each one's place round the player it follows, off the way that player's camera looks (radians): at their sides and a little ahead,
	-- never behind, where the camera is. One found within BEHIND of straight behind for VIEW_SECONDS takes its place anew:
	-- it does not run round them each time they turn. And what each goes for: what comes at its player, what is nearest
	-- it, what is on whoever is hurt.
	WAYS = table.freeze({ math.rad(60), math.rad(-55), math.rad(-85) }),
	BEHIND = math.rad(72),
	VIEW_SECONDS = 1,
	EYES = table.freeze({ "Guard", "Near", "Hurt" }),
	-- A bot is out of its pod once its body has walked down the ramp (BotsController, on the arrival's own beats).
	OUT_AFTER = 1.6,
	-- Its next gun comes this long after its player has got as far up their own ladder (game seconds).
	BUY_LEAST = 5,
	BUY_MOST = 14,
	-- Its ability: CAST_TIMES the cooldown between two casts, never sooner than CAST_LEAST seconds, as strong as these shares
	-- of the class's own at level 1.
	CAST_TIMES = 3,
	CAST_LEAST = 20,
	CAST_DAMAGE = 0.4,
	CAST_HEAL = 0.6,
	-- A statue stands where it is dropped: this far from its player at the least, and well inside what they look at (the
	-- cosine), or it comes down over their view.
	STATUE_FAR = 16,
	STATUE_AHEAD = 0.6,
	-- A healer throws at whoever is under this share of their health before anything else.
	HURT_BELOW = 0.75,
	-- A gun as gunners has it: rounds in a volley of a fast one, the least and most between two, and how far it shoots.
	BURST = 3,
	EVERY_LEAST = 0.34,
	EVERY_MOST = 1.3,
	REACH_LEAST = 30,
	REACH_MOST = 62,
	FAST = 0.22,
})

local BotsService = {}

-- Who the party was made with, for this run and the ones played again.
local party: { BotsCore.TBot } = {}
local members: { Types.TMember } = {}
local crew: { gunners.TGunner } = {}
local random = Random.new()
local tickAccumulator = 0
-- The game clock their pods land at.
local landsAt = 0
local sentWho: { number } = {}
local sentAt: { vector } = {}
local sentYaw: { number } = {}
-- Each class's ability as a bot casts it (weaker), by class.
local abilities: { [number]: TData.TAbility } = {}

local function abilityOf(classId: number): TData.TAbility?
	local made = abilities[classId]
	if made then return made end
	local own = BotsCore.AbilityOf(classId)
	if not own then return nil end
	local weaker = table.clone(own) :: any
	if own.Damage then weaker.Damage = own.Damage * Tune.CAST_DAMAGE end
	if own.Heal then weaker.Heal = own.Heal * Tune.CAST_HEAL end
	abilities[classId] = table.freeze(weaker)
	return weaker
end

-- `gun` as a gunner fires it, any other bot's than the four's.
local function gunnerGun(gun: TData.TGun, index: number): gunners.TGun
	local rounds = if gun.FireInterval <= Tune.FAST then Tune.BURST else 1
	return table.freeze({
		Every = math.clamp(gun.FireInterval * rounds, Tune.EVERY_LEAST, Tune.EVERY_MOST),
		Rounds = rounds,
		Reach = math.clamp(gun.Range, Tune.REACH_LEAST, Tune.REACH_MOST),
		Eyes = Tune.EYES[index],
	}) :: gunners.TGun
end

-- How many bots play this run (0 with none).
function BotsService.Count(): number
	return #party
end

-- Who they are, for a run played again.
function BotsService.Party(): { BotsCore.TBot }
	return party
end

local function clear()
	for _, member in members do
		EmotesService.RemoveBot(member.Actor)
		standIns.Of[member.Actor] = nil
		member.Actor.Root:Destroy()
	end
	table.clear(members)
	table.clear(crew)
	Hands.Clear()
	tickAccumulator = 0
end

-- The run's bots, `bots` of them, from the next one on (the pad's token, the console's): none that is switched off, and
-- never more than BotsCore.MOST.
function BotsService.SetParty(bots: { BotsCore.TBot })
	party = {}
	if not SwitchesCore.IsSystemOn(ESystems.Bots) then return end
	for index = 1, math.min(#bots, BotsCore.MOST) do
		party[index] = bots[index]
	end
end

local function newMember(index: number, bot: BotsCore.TBot, pod: CFrame): Types.TMember
	-- Never in the world: what is written for a player's body reads its place off it.
	local root = Instance.new("Part")
	root.Name = "BotRoot"
	root.Size = Vector3.new(2, 2, 1)
	root.Anchored = true
	local actor: EmotesService.TBotActor = {
		Name = bot.Name,
		DisplayName = bot.Name,
		-- One for all of them: a player rolls one lucky dap a turn with their bots, not one with each (EmotesService).
		UserId = -1,
		Bot = index,
		Root = root,
	}
	local gun = DataCore.Weapons.ById[bot.Guns[1]]
	-- One of Bravo's four fights as they do in their own mission.
	local own = BotsCore.OURS[bot.Recruit]
	local fires = if own and own.Gun then gunners.BRAVO[own.Face] else gunnerGun(gun, index)
	local gunner = gunners.New(index, fires, Tune.SHARE, Tune.WAYS[index], Tune.SPEED)
	gunner.Slack = Tune.SLACK
	gunner.IsPlain = true
	return {
		Index = index,
		Bot = bot,
		Actor = actor,
		Gunner = gunner,
		Step = 1,
		BuyAt = nil,
		BehindAt = nil,
		Tries = 0,
		CastAt = 0,
		Pod = pod,
	}
end

-- What `player` is told of the bots: everybody with nil.
local function tell(player: Player?)
	local list = table.create(#members)
	for index, member in members do
		local bot = member.Bot
		list[index] = {
			UserId = bot.UserId,
			Recruit = bot.Recruit,
			Name = bot.Name,
			Class = bot.Class,
			Gun = bot.Guns[member.Step],
			Pod = member.Pod.Position :: any,
			Yaw = PodCore.YawOf(member.Pod),
		}
	end
	local left = math.max(landsAt - TimeCore.GameClock, 0)
	if player then
		ServerNetworkBots.Set.Fire(player, list, left)
	else
		ServerNetworkBots.Set.FireAll(list, left)
	end
end

-- The party's bots come down by the squad, a pod each.
function BotsService.Land()
	clear()
	if #party == 0 then
		-- Those of the run before go from every client.
		ServerNetworkBots.Set.FireAll({}, 0)
		return
	end
	local pods = PodService.PlacesBeside(#party)
	landsAt = TimeCore.GameClock + PodCore.REST_FALL_SECONDS
	local freeAt = landsAt + Tune.OUT_AFTER + podClips.CLIPS.GetOut.Seconds
	for index, bot in party do
		local pod = pods[index]
		local member = newMember(index, bot, pod)
		local stands = PodCore.FootRoot(pod)
		local gunner = member.Gunner
		local at = stands.Position - Vector3.yAxis * PodCore.ROOT_HEIGHT
		gunner.At = vector.create(at.X, ArenaCore.GetFloorY(at.X, at.Z, at.Y + 1) or at.Y, at.Z)
		local look = stands.LookVector
		gunner.Yaw = math.atan2(look.X, look.Z)
		gunner.FreeAt, gunner.ShootAt = freeAt, freeAt
		member.CastAt = freeAt + random:NextNumber(0.5, 1) * Tune.CAST_LEAST
		member.Actor.Root.CFrame = stands
		members[index] = member
		crew[index] = gunner
		EmotesService.AddBot(member.Actor)
	end
	tell(nil)
end

-- The run is over, or starts over: none on the map until the next begins.
function BotsService.ResetRun()
	if #members == 0 then return end
	clear()
	ServerNetworkBots.Set.FireAll({}, 0)
end

local function leaderOf(member: Types.TMember): Player?
	local entity = member.Gunner.Leader
	return if entity and World:contains(entity) then getPlayerFromCharacterEntity(entity) else nil
end

-- Its next gun, some time after the player it follows holds as good a one: never before. The four keep their own.
local function stepLadder(member: Types.TMember, leader: Player, now: number)
	if WeaponService.StepOf(leader) <= member.Step or member.Step >= #member.Bot.Guns then
		member.BuyAt = nil
		return
	end
	local at = member.BuyAt
	if not at then
		member.BuyAt = now + random:NextNumber(Tune.BUY_LEAST, Tune.BUY_MOST)
		return
	end
	if now < at then return end
	member.BuyAt = nil
	member.Step += 1
	local gun = DataCore.Weapons.ById[member.Bot.Guns[member.Step]]
	if not gun then return end
	member.Gunner.Gun = gunnerGun(gun, member.Index)
	ServerNetworkBots.Armed.FireAll(member.Index, gun.Id)
end

-- The root of whoever stands within `reach` of `at` with the least of their health, under HURT_BELOW of it.
local function mostHurt(at: Vector3, reach: number): BasePart?
	local worst, worstShare = nil, Tune.HURT_BELOW
	for _, player in Players:GetPlayers() do
		local entity = Hands.EntityOf(player)
		local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
		local health = if entity then World:get(entity, Components.CurrentHealth) or 0 else 0
		local max = if entity then World:get(entity, Components.MaxHealth) or 0 else 0
		if not root or health <= 0 or max <= 0 or health / max >= worstShare then continue end
		if (root.Position - at).Magnitude <= reach then
			worst, worstShare = root, health / max
		end
	end
	return worst
end

-- `player`'s root and the flat way they look, their camera's (a body stood still may face it); nil while they are down.
local function viewOf(player: Player): (BasePart?, Vector3)
	local entity = Hands.EntityOf(player)
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	if not root then return nil, Vector3.zAxis end
	local ahead = root.CFrame.LookVector
	return root, StallCore.FlatWay(AOIService.GetCameraLook(player) or ahead, ahead)
end

-- Out from between its player and their camera if it has stood there a while (Tune.WAYS).
local function stepView(member: Types.TMember, leader: Player, now: number)
	local root, look = viewOf(leader)
	if not root then return end
	local gunner = member.Gunner
	local facing = math.atan2(look.X, look.Z)
	local at = math.atan2(gunner.At.x - root.Position.X, gunner.At.z - root.Position.Z)
	local off = math.abs((at - facing + math.pi) % (2 * math.pi) - math.pi)
	if off < math.pi - Tune.BEHIND then
		member.BehindAt, member.Tries = nil, 0
		return
	end
	local since = member.BehindAt or now
	member.BehindAt = since
	if now - since < Tune.VIEW_SECONDS then return end
	member.BehindAt = nil
	-- Its own place may be walled: the next one's then.
	gunner.Way = facing + Tune.WAYS[(member.Index + member.Tries - 1) % #Tune.WAYS + 1]
	member.Tries += 1
end

-- Whether a statue may be dropped at `aim` in `leader`'s view (Tune.STATUE_FAR).
local function isClearOfView(leader: Player, aim: Vector3): boolean
	local root, look = viewOf(leader)
	if not root then return false end
	local away = (aim - root.Position) * Vector3.new(1, 0, 1)
	return away.Magnitude >= Tune.STATUE_FAR and away.Unit:Dot(look) >= Tune.STATUE_AHEAD
end

local function stepAbility(member: Types.TMember, leader: Player, now: number)
	if now < member.CastAt then return end
	local ability = abilityOf(member.Bot.Class)
	local entity = member.Gunner.Leader
	if not ability or not entity or not World:contains(entity) then return end
	local at = member.Actor.Root.Position
	local hurt = if ability.Heal then mostHurt(at, ability.Range) else nil
	local aim: Vector3? = if hurt then hurt.Position else nil
	if not aim then
		local target = member.Gunner.Target
		local feet = if target and EnemyWorld:contains(target) then EnemyWorld:get(target, Components.Position) else nil
		if feet then aim = Vector3.new(feet.x, feet.y, feet.z) end
	end
	if not aim or (aim - at).Magnitude > ability.Range then return end
	if ability.Kind == "StoneWard" and not isClearOfView(leader, aim) then return end
	local isCast = AbilityService.CastAs({
		Player = member.Actor :: any,
		CharacterEntity = entity,
		InstanceId = BotsCore.INSTANCE_ID + member.Index,
		Root = member.Actor.Root,
	}, ability, aim)
	if not isCast then return end
	member.CastAt = now
		+ math.max((ability.Cooldown or 0) * Tune.CAST_TIMES, Tune.CAST_LEAST) * random:NextNumber(0.9, 1.3)
end

local function onVolley(one: gunners.TGunner, instanceId: number)
	ServerNetworkBots.Shots.FireAll(one.Index, instanceId, one.Gun.Rounds)
end

-- Sends where they stand to everybody.
local function send()
	table.clear(sentWho)
	table.clear(sentAt)
	table.clear(sentYaw)
	for i, one in crew do
		sentWho[i] = one.Index
		sentAt[i] = one.At
		sentYaw[i] = gunners.PackYaw(one.Yaw)
	end
	ServerNetworkBots.Moves.FireAll(sentWho, sentAt :: any, sentYaw)
end

local function step(dt: number)
	if #members == 0 or TimeCore.IsPaused then return end
	tickAccumulator += dt * TimeCore.TimeScale
	if tickAccumulator < Tune.TICK then return end
	local elapsed = tickAccumulator
	tickAccumulator = 0

	local now = TimeCore.GameClock
	local isHeld = RoundService.IsRestTime() or RoundService.State == RoundService.ERoundState.Idle
	gunners.Step(crew, now, elapsed, isHeld, onVolley)
	for _, member in members do
		local gunner = member.Gunner
		local leader = leaderOf(member)
		-- Whose its kills, blows and heals are.
		standIns.Of[member.Actor] = leader
		member.Actor.Root.CFrame = CFrame.new(gunner.At.x, gunner.At.y + PodCore.ROOT_HEIGHT, gunner.At.z)
			* CFrame.Angles(0, gunner.Yaw + math.pi, 0)
		if not leader or now < gunner.FreeAt then continue end
		stepLadder(member, leader, now)
		stepView(member, leader, now)
		if not isHeld then stepAbility(member, leader, now) end
	end
	Hands.Step(members, now, leaderOf)
	send()
end

BotsService.OnStart = function()
	Hands.Start()
	RunService.Heartbeat:Connect(step)
end

-- One who comes in later is told who is out; where they stand comes with the next Moves.
BotsService.OnPlayerConnected = function(player: Player)
	if #members > 0 then tell(player) end
end :: TPlayerEvents.OnPlayerConnected

RoundService.OnRunBegan:Connect(BotsService.Land)

-- Who plays with whom, for whose friends come first the next time bots are added.
RoundService.OnRoundCleared:Connect(function()
	if unsavedRun.IsOn then return end
	for _, player in Players:GetPlayers() do
		local friends: { number } = {}
		for friend in EconomyService.FriendsHere(player) do
			table.insert(friends, friend.UserId)
		end
		if #friends == 0 then continue end
		DatabaseService.Update(player, function(draft)
			BotsCore.CountWave(draft, friends)
			return true
		end, BotsCore.PLAYED_ROOTS)
	end
end)
gunners.HearKills()

return Ignis.Register(BotsService)
