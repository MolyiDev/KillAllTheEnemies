-- The players' emotes as this client sees them, in both places: what the server says is played (EmotesService), each on its
-- clock, handed to what draws it: the bodies (Bodies), what the hands throw (Show), the wheel (Wheel) and the plate over a
-- hand held out (Answers). What the local player owns and the wheel holds is here too, for the wheel and the locker.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local BodyPoseController = require(script.Parent.BodyPoseController)
local CameraController = require(script.Parent.CameraController)
local WeaponController = require(script.Parent.WeaponController)
local Answers = require(script.Answers)
local Bodies = require(script.Bodies)
local Show = require(script.Show)
local Types = require(script.Types)
local Wheel = require(script.Wheel)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkEmotes = NetworkMeta.Server.Emotes
local ClientNetworkEmotes = NetworkMeta.Client.Emotes
local LocalPlayer = Players.LocalPlayer
local source = vide.source

-- A long frame is played as this much of one.
local MAX_DT = 0.1
-- In a run whoever walks off is done with any emote; elsewhere some are played on the move (TEmote.CanWalk).
local IS_MATCH = game.PlaceId == EPlaceIds.Game
-- Walked for this long, one that cannot walk is let go.
local WALK_SECONDS = 0.12
-- How far from the local player the copies of ShowDancers stand (studs).
local DANCERS_AWAY = 7
-- When the hands would meet on a screen's stage (Preview): long enough for the hand held out to be seen first.
local PREVIEW_MEETS = table.freeze({ Dap = 1.5, Game = 0.7 })
-- How long after a mega dap's hands meet a boss's death is still its doing: from there, not from the blast, as the kill
-- may come before a slow client has seen the drawn frames through.
local LAUNCH_SECONDS = 2.7

local EmotesController = {}

-- The local player's, as vide sources: the emotes owned (Id -> true), the Id in each open slot of the wheel (0: empty) and
-- the owned ones the locker has not shown yet, and those the lobby's toast has not told of.
EmotesController.Owned = source({} :: { [number]: boolean })
EmotesController.Layout = source({} :: { number })
EmotesController.New = source({} :: { [number]: boolean })
EmotesController.Untold = source({} :: { [number]: boolean })
EmotesController.IsLoaded = source(false)
-- The local player's last emote, which a tap plays again (0 before the first).
EmotesController.Last = source(0)
-- The wheel's hand: whoever else has its key asks Wheel.Acts, and code opens and shuts it (Open, Shut).
EmotesController.Wheel = Wheel

-- (playing) a solo emote or a hand held out began; (pair) a hand was answered; (player) one ended before its time or as it
-- should, a pair's told once for each of the two.
EmotesController.OnStarted = Signal.new() :: Signal.Signal<Types.TPlaying>
EmotesController.OnPaired = Signal.new() :: Signal.Signal<Types.TPair>
EmotesController.OnEnded = Signal.new() :: Signal.Signal<Player>
-- (id) an emote came to be owned while the client ran.
EmotesController.OnUnlocked = Signal.new() :: Signal.Signal<number>

local playing: { [Player]: Types.TPlaying } = {}
local pairsPlaying: { Types.TPair } = {}
local selfHumanoid: Humanoid? = nil
local walkedFor = 0
-- The copies of players that dap them, each while its pair plays (joinCopy), and where each runs from and to.
type TCopy = { Model: Model, From: Vector3, To: Vector3 }
local copies: { [Types.TPair]: TCopy } = {}
-- The copies that dance round the local player (ShowDancers), by what stands in for each one's Player.
local dancers: { [Player]: Model } = {}
-- When (os.clock) the last mega dap's hands met.
local megaAt = -math.huge

-- A party's bots by number (BotsController): what each is where a Player is read here (standIn's fields and Bot, its number).
local bots: { [number]: any } = {}

local function listed(ids: { number }): { [number]: boolean }
	local set = {}
	for _, id in ids do
		set[id] = true
	end

	return set
end

function EmotesController.Of(player: Player): Types.TPlaying?
	return playing[player]
end

-- Every emote being played, by its player. Read, never written.
function EmotesController.All(): { [Player]: Types.TPlaying }
	return playing
end

-- Whether a mega dap has just gone off: a boss that dies now was thrown out of the map by it.
function EmotesController.IsLaunching(): boolean
	return os.clock() - megaAt < LAUNCH_SECONDS
end

-- Whether the local player may play one now, for the wheel and the plates; the server asks its own.
function EmotesController.CanPlay(): boolean
	local held = playing[LocalPlayer]
	return selfHumanoid ~= nil and selfHumanoid.Health > 0 and not TimeCore.IsPaused and not (held and held.Pair)
end

function EmotesController.Play(id: number)
	if not EmotesController.CanPlay() then return end
	if EmotesController.Owned()[id] then EmotesController.Last(id) end
	ClientNetworkEmotes.Play.Fire(id)
end

function EmotesController.Answer(player: Player)
	if not EmotesController.CanPlay() then return end
	if type(player) == "table" then
		ClientNetworkEmotes.AnswerBot.Fire((player :: any).Bot)
	else
		ClientNetworkEmotes.Answer.Fire(player)
	end
end

-- The local player's solo emote or hand held out is let go (a shot fired, a step taken). Nothing for a pair.
function EmotesController.Stop()
	local held = playing[LocalPlayer]
	if held and not held.Pair then ClientNetworkEmotes.Stop.Fire() end
end

function EmotesController.Place(slot: number, id: number)
	ClientNetworkEmotes.Place.Fire(slot, id)
end

-- The closed slot the purchase about to be asked for opens.
function EmotesController.WantSlot(slot: number)
	ClientNetworkEmotes.Want.Fire(slot)
end

function EmotesController.MarkSeen(id: number)
	if EmotesController.New()[id] then ClientNetworkEmotes.Seen.Fire(id) end
end

function EmotesController.MarkTold(id: number)
	if EmotesController.Untold()[id] then ClientNetworkEmotes.Told.Fire(id) end
end

local function finish(player: Player)
	local held = playing[player]
	if not held then return end
	playing[player] = nil
	Bodies.End(held)
	Show.End(held)
	EmotesController.OnEnded:Fire(player)
	local dancer = dancers[player]
	if not dancer then return end
	dancers[player] = nil
	dancer:Destroy()
end

local function dropPair(pair: Types.TPair)
	local at = table.find(pairsPlaying, pair)
	if at then table.remove(pairsPlaying, at) end
	for _, player in { pair.One, pair.Two } do
		local held = playing[player]
		if held and held.Pair == pair then finish(player) end
	end
	local copy = copies[pair]
	if copy then
		copies[pair] = nil
		copy.Model:Destroy()
	end
end

local function begin(player: Player, emote: TData.TEmote, seconds: number): Types.TPlaying
	local held: Types.TPlaying = { Player = player, Emote = emote, Clock = 0, EndsAt = seconds, Pair = nil }
	playing[player] = held
	Bodies.Start(held)
	Show.Start(held)

	return held
end

local function start(player: Player, emote: TData.TEmote)
	finish(player)
	local seconds = if emote.Kind == "Pair" then EmotesCore.OFFER_SECONDS else emote.Seconds
	EmotesController.OnStarted:Fire(begin(player, emote, seconds))
end

local function wayBetween(one: Player, two: Player): Vector3
	local first = one.Character and one.Character.PrimaryPart
	local second = two.Character and two.Character.PrimaryPart
	local way = if first and second then (second.Position - first.Position) * Vector3.new(1, 0, 1) else Vector3.zero

	return if way.Magnitude > 0.1 then way.Unit else Vector3.xAxis
end

local function pairOf(
	one: Player,
	two: Player,
	emote: TData.TEmote,
	middle: Vector3,
	way: Vector3,
	seconds: number,
	luck: number,
	throws: { number }
): Types.TPair
	local ink = if #throws == 0 then EmotesCore.INK else 0
	return {
		One = one,
		Two = two,
		Emote = emote,
		Middle = middle,
		Way = way,
		Clock = 0,
		MeetsAt = seconds,
		EndsAt = seconds + ink + EmotesCore.PairSeconds(emote, throws),
		Luck = luck,
		Throws = throws,
		IsMine = one == LocalPlayer or two == LocalPlayer,
	}
end

-- Both players' emote from here on is the pair of them.
local function join(
	one: Player,
	two: Player,
	emote: TData.TEmote,
	middle: Vector3,
	seconds: number,
	luck: number,
	throws: { number }
): Types.TPair
	finish(one)
	finish(two)
	local pair = pairOf(one, two, emote, middle, wayBetween(one, two), seconds, luck, throws)
	playing[one] = { Player = one, Emote = emote, Clock = 0, EndsAt = math.huge, Pair = pair }
	playing[two] = { Player = two, Emote = emote, Clock = 0, EndsAt = math.huge, Pair = pair }
	table.insert(pairsPlaying, pair)
	Bodies.Meet(pair)
	Show.Meet(pair)
	EmotesController.OnPaired:Fire(pair)

	return pair
end

-- Bot `index` of the party stands here as `body` under `name`, and plays what the server says it does; nil takes it away.
function EmotesController.SetBot(index: number, body: Model?, name: string?)
	local old = bots[index]
	if old then
		local held = playing[old]
		if held and held.Pair then dropPair(held.Pair) end
		finish(old)
	end
	bots[index] = if body
		then { Name = name, DisplayName = name, UserId = -1, Character = body, Parent = Players, Bot = index }
		else nil
end

-- What bot `index` plays now.
function EmotesController.OfBot(index: number): Types.TPlaying?
	local bot = bots[index]
	return if bot then playing[bot] else nil
end

-- What stands in for the Player of `body`, a copy of `one`'s: a table with what the emotes' pieces read of one.
local function standIn(one: Player, body: Model?): any
	return { Name = one.Name, DisplayName = one.DisplayName, UserId = -1, Character = body, Parent = Players }
end

-- A copy of `one`'s body, its root anchored and it not in the world yet, and what stands in for its Player. Nil for a body that cannot be copied now.
local function copyOf(one: Player): (any?, Model?)
	local character = one.Character
	local copy = if character then copyCharacter(character) else nil
	local copyRoot = if copy then copy:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not copy or not copyRoot then return nil, nil end
	copy.PrimaryPart = copyRoot
	copyRoot.Anchored = true

	return standIn(one, copy), copy
end

-- `one` and a copy of their own body, running at them from beyond `middle`. False for a body that cannot be copied now.
local function joinCopy(
	one: Player,
	emote: TData.TEmote,
	middle: Vector3,
	seconds: number,
	luck: number,
	throws: { number }
): boolean
	local character = one.Character
	local root = if character then character.PrimaryPart else nil
	if not root then return false end
	local other, copy = copyOf(one)
	if not other or not copy then return false end
	local ahead = (middle - root.Position) * Vector3.new(1, 0, 1)
	local way = if ahead.Magnitude > 0.1 then ahead.Unit else Vector3.zAxis
	local to = Vector3.new(middle.X, root.Position.Y, middle.Z) + way * EmotesCore.APART / 2
	local from = to + way * (EmotesCore.COPY_FROM - EmotesCore.APART)
	copy:PivotTo(CFrame.lookAt(from, from - way))
	copy.Parent = Workspace
	BodyPoseController.Adopt(copy, true)

	local pair = join(one, other, emote, middle, seconds, luck, throws)
	copies[pair] = { Model = copy, From = from, To = to }

	return true
end

-- Shows this client alone a whole pair of emote `id`, as `luck` (EDapLuck): the local player and a copy of their own body
-- running at them. Nothing is sent and nobody is hurt: for the benchmark and the probes (EmotesService.DapAlone is the one
-- that counts). False when it cannot be shown now.
function EmotesController.ShowPair(id: number, luck: number?): boolean
	local emote = DataCore.Emotes.ById[id]
	local character = LocalPlayer.Character
	local root = if character then character.PrimaryPart else nil
	if not emote or emote.Kind ~= "Pair" or not root or not EmotesController.CanPlay() then return false end
	local seconds = EmotesCore.MeetSeconds(EmotesCore.COPY_FROM)
	local throws = if emote.Id == EEmotesIds.RockPaperScissors then EmotesCore.Throws(Random.new()) else {}

	return joinCopy(LocalPlayer, emote, EmotesCore.CopyMiddle(root), seconds, luck or EDapLuck.Plain, throws)
end

-- Shows this client alone emote `id` played by the local player with `count` copies of their own body round them at the
-- same, or at what it lets others join it with (TEmote.Joins). Nothing is sent: for the benchmark. False when it cannot
-- be shown now.
function EmotesController.ShowDancers(id: number, count: number): boolean
	local emote = DataCore.Emotes.ById[id]
	local character = LocalPlayer.Character
	local root = if character then character.PrimaryPart else nil
	if not emote or emote.Kind == "Pair" or not root or not EmotesController.CanPlay() then return false end
	local theirs = if emote.Joins then DataCore.Emotes.ById[emote.Joins] else emote
	start(LocalPlayer, emote)
	for index = 1, count do
		local other, copy = copyOf(LocalPlayer)
		if not other or not copy then return false end
		local turn = CFrame.Angles(0, index / count * 2 * math.pi, 0)
		copy:PivotTo(CFrame.new(root.Position) * turn * CFrame.new(0, 0, DANCERS_AWAY) * CFrame.Angles(0, math.pi, 0))
		copy.Parent = Workspace
		BodyPoseController.Adopt(copy, true)
		dancers[other] = copy
		start(other, theirs)
	end

	return true
end

-- The copies of ShowDancers go, and the local player's own emote with them.
function EmotesController.DropDancers()
	for other in table.clone(dancers) do
		finish(other)
	end
	finish(LocalPlayer)
end

-- Plays emote `id` once on `body`, a screen's copy of the local player's avatar, as the world has it: its moves, what it
-- throws and how it sounds. Of a pair it is one's own half, met by nobody. Nothing is sent. The function handed back ends
-- it before its time.
function EmotesController.Preview(body: Model, id: number): () -> ()
	local emote = DataCore.Emotes.ById[id]
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local player = standIn(LocalPlayer, body)
	if not emote or not root then
		return function() end
	end
	if emote.Kind ~= "Pair" then
		begin(player, emote, Bodies.OnceSeconds(emote))
		return function()
			finish(player)
		end
	end

	local way = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local middle = root.Position + way * EmotesCore.APART / 2
	local isGame = id == EEmotesIds.RockPaperScissors
	local throws = if isGame then { EmotesCore.SCISSORS, EmotesCore.PAPER } else {}
	local seconds = if isGame then PREVIEW_MEETS.Game else PREVIEW_MEETS.Dap
	local pair = pairOf(player, standIn(LocalPlayer, nil), emote, middle, way, seconds, EDapLuck.Plain, throws)
	playing[player] = { Player = player, Emote = emote, Clock = 0, EndsAt = math.huge, Pair = pair }
	table.insert(pairsPlaying, pair)
	Bodies.MeetAlone(pair)
	Show.Meet(pair)

	return function()
		dropPair(pair)
	end
end

-- Carries a pair's copy to its mark as the other player's own client would.
local function stepCopy(pair: Types.TPair)
	local copy = copies[pair]
	if not copy then return end
	local share = math.clamp(pair.Clock / (pair.MeetsAt * 0.92), 0, 1)
	local at = copy.From:Lerp(copy.To, share * share * (3 - 2 * share))
	copy.Model:PivotTo(CFrame.lookAt(at, at - pair.Way))
end

-- How fast a pair's clock runs: slow while a lucky dap's drawn frames are up.
local function speedOf(pair: Types.TPair): number
	local since = pair.Clock - pair.MeetsAt
	return if since >= 0 and since < EmotesCore.INK then EmotesCore.INK_SPEED[pair.Luck] else 1
end

local function step(dt: number)
	Show.Update(dt)
	if TimeCore.IsPaused then return end
	dt = math.min(dt, MAX_DT)
	for index = #pairsPlaying, 1, -1 do
		local pair = pairsPlaying[index]
		local was = pair.Clock
		pair.Clock += dt * speedOf(pair)
		if pair.Luck == EDapLuck.Mega and was < pair.MeetsAt and pair.Clock >= pair.MeetsAt then megaAt = os.clock() end
		stepCopy(pair)
		Bodies.StepPair(pair, dt)
		Show.StepPair(pair, dt)
		if pair.Clock >= pair.EndsAt then dropPair(pair) end
	end
	for player, held in playing do
		if held.Pair then
			held.Clock = held.Pair.Clock
			continue
		end
		held.Clock += dt
		Bodies.Step(held, dt)
		Show.Step(held, dt)
		if held.Clock >= held.EndsAt then finish(player) end
	end

	-- Walked off, or a shot fired, from one that cannot walk. Till then its player's view goes round them.
	local mine = playing[LocalPlayer]
	local isStood = mine ~= nil and not mine.Pair and (IS_MATCH or not mine.Emote.CanWalk)
	local isLeaving = (selfHumanoid ~= nil and (selfHumanoid.MoveDirection.Magnitude > 0.1 or selfHumanoid.Jump))
		or WeaponController.IsTriggerHeld()
	CameraController.IsFacingHeld = isStood and not isLeaving
	walkedFor = if isStood and isLeaving then walkedFor + dt else 0
	if walkedFor >= WALK_SECONDS then
		walkedFor = 0
		EmotesController.Stop()
	end
end

EmotesController.OnStart = function()
	Wheel.Build(EmotesController)
	Answers.Build(EmotesController)
	Show.Build()
	RunService.PreAnimation:Connect(frameLabel("Emotes", step))
end

EmotesController.OnSelfCharacterAdded = function(character)
	selfHumanoid = character.Humanoid
end :: TCharacterEvents.OnSelfCharacterAdded

EmotesController.OnSelfCharacterRemoving = function()
	selfHumanoid = nil
	finish(LocalPlayer)
end :: TCharacterEvents.OnSelfCharacterRemoving

EmotesController.OnPlayerDisconnected = function(player: Player)
	local held = playing[player]
	if held and held.Pair then dropPair(held.Pair) end
	finish(player)
end :: TPlayerEvents.OnPlayerDisconnected

ServerNetworkEmotes.Sync.On(function(owned: { number }, layout: { number }, new: { number }, untold: { number })
	local had = EmotesController.Owned()
	local isFirst = not EmotesController.IsLoaded()
	EmotesController.Owned(listed(owned))
	EmotesController.Layout(layout)
	EmotesController.New(listed(new))
	EmotesController.Untold(listed(untold))
	EmotesController.IsLoaded(true)
	if isFirst then return end
	for _, id in owned do
		if not had[id] then EmotesController.OnUnlocked:Fire(id) end
	end
end)

ServerNetworkEmotes.Started.On(function(player: Player?, id: number)
	local emote = DataCore.Emotes.ById[id]
	if player and emote then start(player, emote) end
end)

ServerNetworkEmotes.Paired.On(
	function(one: Player?, two: Player?, id: number, middle: any, seconds: number, luck: number, throws)
		local emote = DataCore.Emotes.ById[id]
		if not one or not two or not emote then return end
		local at = Vector3.new(middle.x, middle.y, middle.z)
		if one == two then
			joinCopy(one, emote, at, seconds, luck, throws)
		else
			join(one, two, emote, at, seconds, luck, throws)
		end
	end
)

ServerNetworkEmotes.BotStarted.On(function(index: number, id: number)
	local bot, emote = bots[index], DataCore.Emotes.ById[id]
	if bot and emote then start(bot, emote) end
end)

ServerNetworkEmotes.BotPaired.On(
	function(
		index: number,
		player: Player?,
		isFirst: boolean,
		id: number,
		middle: any,
		seconds: number,
		luck: number,
		throws
	)
		local bot, emote = bots[index], DataCore.Emotes.ById[id]
		if not bot or not player or not emote then return end
		local at = Vector3.new(middle.x, middle.y, middle.z)
		if isFirst then
			join(bot, player, emote, at, seconds, luck, throws)
		else
			join(player, bot, emote, at, seconds, luck, throws)
		end
	end
)

ServerNetworkEmotes.BotEnded.On(function(index: number)
	local bot = bots[index]
	local held = if bot then playing[bot] else nil
	if not held then return end
	if held.Pair then
		dropPair(held.Pair)
	else
		finish(bot)
	end
end)

ServerNetworkEmotes.Ended.On(function(player: Player?)
	local held = if player then playing[player] else nil
	if not held then return end
	if held.Pair then
		dropPair(held.Pair)
	else
		finish(held.Player)
	end
end)

return Ignis.Register(EmotesController)
