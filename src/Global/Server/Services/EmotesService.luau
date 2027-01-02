-- The players' emotes, in both places: who owns which, what the wheel's slots hold, who plays or holds a hand out, and the
-- pairs a hand and its answer make (EmotesCore has the rules). What is seen is every client's (EmotesController). A dap
-- rolls its luck as it is answered; what a lucky one does to the match is the match's (SetField: Game's Utils/emotesArena),
-- the lobby's is only the show.
-- A party's bots play them too (BotsService), each as its stand-in (standIns): what a Player keys here may be one, told to
-- the clients by its number.
-- Timed on a clock of its own that stands while the match does: a pair's beats are real seconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(script.Parent.AnalyticsEventsService)
local DatabaseService = require(script.Parent.DatabaseService)
local PurchasesService = require(script.Parent.PurchasesService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkEmotes = NetworkMeta.Server.Emotes
local ClientNetworkEmotes = NetworkMeta.Client.Emotes
local ServerNetworkShop = NetworkMeta.Server.Shop

-- A hand or a pose is let go by the server this long after every client has seen it through.
local ON_EVERY_CLIENT_SECONDS = 0.35
-- A press sooner than this after the last one is not heard.
local GAP_SECONDS = 0.3
-- A lobby has no waves: a pair rolls once in this long there.
local LOBBY_ROLL_SECONDS = 60

type TPair = {
	One: Player,
	-- One again for their own copy, which every client draws for itself (DapAlone).
	Two: Player,
	Emote: TData.TEmote,
	Middle: Vector3,
	Luck: number,
	MeetsAt: number,
	-- The drawn frames are over and the blast goes.
	BlastsAt: number,
	EndsAt: number,
	HasMet: boolean,
	HasBlasted: boolean,
}
-- With: whose emote it joined (TEmote.Joins), and is over with.
type TPlaying = { Emote: TData.TEmote, EndsAt: number, Pair: TPair?, With: Player? }
-- Where emotes are played: the root of a player whose body stands and may play one now, what a pair rolls once in (a
-- wave), and a lucky dap's two beats, the hands meeting and its blast.
export type TField = {
	Standing: (player: Player) -> BasePart?,
	Turn: () -> number,
	Met: (luck: number) -> (),
	Blast: (one: Player, two: Player, middle: Vector3, luck: number) -> (),
}

-- A bot as the emotes know it: a stand-in (standIns), its number on the wire and its root (never in the world: read for its
-- place alone).
export type TBotActor = { Name: string, DisplayName: string, UserId: number, Bot: number, Root: BasePart }

local EmotesService = {}

-- (player, emote) A player plays an emote on their own, or holds a hand out for a pair's: who else is about may answer.
EmotesService.OnPlayed = Signal.new()
-- (actor, player, mark, seconds) A bot and a player are a pair: where it brings the bot across the floor, and how long it
-- lasts.
EmotesService.OnBotPaired = Signal.new()

local random = Random.new()
local clock = 0
local playing: { [Player]: TPlaying } = {}
local pairsPlaying: { TPair } = {}
local askedAt: { [Player]: number } = {}
-- What each pair last rolled in, by both their ids.
local rolled: { [string]: number } = {}
-- What the console asked the next dap of a player to be.
local forced: { [Player]: number } = {}
-- The closed slot each player last pressed to buy: the next one bought opens it.
local wanted: { [Player]: number } = {}
-- What each player was last told, so a profile's change of anything else tells nothing.
local told: { [Player]: string } = {}

-- The bots by their numbers, while a run has them.
local bots: { [number]: TBotActor } = {}
local actors: { [any]: TBotActor } = {}

local function none() end

local function botOf(actor: any): TBotActor?
	return actors[actor]
end

local function tellStarted(actor: Player, emoteId: number)
	local bot = botOf(actor)
	if bot then
		ServerNetworkEmotes.BotStarted.FireAll(bot.Bot, emoteId)
	else
		ServerNetworkEmotes.Started.FireAll(actor, emoteId)
	end
end

local function tellEnded(actor: Player)
	local bot = botOf(actor)
	if bot then
		ServerNetworkEmotes.BotEnded.FireAll(bot.Bot)
	else
		ServerNetworkEmotes.Ended.FireAll(actor)
	end
end

local field: TField = {
	Standing = function(player: Player): BasePart?
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if not humanoid or humanoid.Health <= 0 then return nil end
		return humanoid.RootPart
	end,
	Turn = function(): number
		return clock // LOBBY_ROLL_SECONDS
	end,
	Met = none,
	Blast = none,
}

function EmotesService.SetField(made: TField)
	field = made
end

-- What a player owns and what their wheel holds, and both as one string: a profile's change of anything else leaves it.
local function heldBy(profile: TProfile.TProfile): ({ number }, { number }, string)
	local owned = {}
	for _, emote in DataCore.Emotes.All do
		if EmotesCore.Owns(profile, emote) then table.insert(owned, emote.Id) end
	end
	local layout = EmotesCore.LayoutOf(profile)

	return owned, layout, `{table.concat(owned, ",")}|{table.concat(layout, ",")}`
end

local function sync(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local owned, layout, key = heldBy(profile)
	told[player] = key
	local seen = if profile.Emotes then profile.Emotes.Seen else nil
	local toldOf = if profile.Emotes then profile.Emotes.Told else nil
	local new, untold = {}, {}
	for _, id in owned do
		local emote = DataCore.Emotes.ById[id]
		if emote.From.Kind == "Everybody" then continue end
		local isSeen = seen ~= nil and seen[emote.Name] ~= nil
		if not isSeen then table.insert(new, id) end
		if not isSeen and not (toldOf and toldOf[emote.Name]) then table.insert(untold, id) end
	end
	ServerNetworkEmotes.Sync.Fire(player, owned, layout, new, untold)
end

-- `mutate` a copy of the player's emotes; false from it writes nothing.
local function change(player: Player, mutate: (save: TProfile.TEmotesSave) -> boolean)
	if not DatabaseService.Get(player) then return end
	DatabaseService.Update(player, function(profile)
		local save = profile.Emotes or {}
		if not mutate(save) then return false end
		profile.Emotes = save
		return true
	end)
end

-- One more slot sold of the wheel in `profile` (a draft being written): `asked`, or the first closed one. False with
-- every one open already.
function EmotesService.OpenSlot(profile: TProfile.TProfile, asked: number?): boolean
	local save = profile.Emotes or {}
	if not EmotesCore.Open(save, asked) then return false end
	profile.Emotes = save

	return true
end

-- One bought past the last pays its worth in Gems: Roblox never refunds a receipt that is declined.
local function grantSlot(player: Player, profile: TProfile.TProfile): (boolean, (() -> ())?)
	if EmotesService.OpenSlot(profile, wanted[player]) then
		return true,
			function()
				sync(player)
				-- One bought on the shop's card has its receipt there; the shop drops one bought here.
				ServerNetworkShop.Granted.Fire(player, ShopCore.IndexOf.EmoteSlot, "", 0)
			end
	end
	local gems = ShopCore.RobuxToGems(EmotesCore.SLOT_ROBUX)
	profile.Gems += gems
	AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, "EmoteSlot")

	return true, function()
		ServerNetworkShop.Undelivered.Fire(player, EProducts.EmoteSlot, gems)
	end
end

local function isOn(): boolean
	return SwitchesCore.IsSystemOn(ESystems.Emotes)
end

local function flat(offset: Vector3): Vector3
	return Vector3.new(offset.X, 0, offset.Z)
end

local function dropPair(pair: TPair)
	local at = table.find(pairsPlaying, pair)
	if at then table.remove(pairsPlaying, at) end
	for _, player in { pair.One, pair.Two } do
		local held = playing[player]
		if held and held.Pair == pair then playing[player] = nil end
	end
end

-- Whoever joined what `player` plays is over with it.
local function dropJoined(player: Player)
	for other, joined in playing do
		if joined.With == player then EmotesService.End(other) end
	end
end

-- Ends what `player` plays before its time, a pair for both of them. One whose blast is due still goes off.
function EmotesService.End(player: Player)
	local held = playing[player]
	if not held then return end
	local pair = held.Pair
	if pair then
		if pair.HasMet then return end
		dropPair(pair)
	end
	playing[player] = nil
	tellEnded(player)
	dropJoined(player)
end

local function rollFor(one: Player, two: Player): number
	local asked = forced[one] or forced[two]
	forced[one], forced[two] = nil, nil
	if asked then return asked end
	if not SwitchesCore.IsSystemOn(ESystems.LuckyDaps) then return EDapLuck.Plain end
	local key = `{math.min(one.UserId, two.UserId)}:{math.max(one.UserId, two.UserId)}`
	local turn = field.Turn()
	if rolled[key] == turn then return EDapLuck.Plain end
	rolled[key] = turn

	return EmotesCore.Roll(random)
end

-- Where `actor`'s root is while they may play one: a bot may at any time.
local function standingOf(actor: Player): BasePart?
	local bot = botOf(actor)
	return if bot then bot.Root else field.Standing(actor)
end

-- Both are the pair's from here, on every client: `distance` apart now, their hands meeting at `middle`.
local function begin(
	one: Player,
	two: Player,
	emote: TData.TEmote,
	middle: Vector3,
	distance: number,
	luck: number,
	throws: { number }
)
	local seconds = EmotesCore.MeetSeconds(distance)
	local ink = if emote.Id == EEmotesIds.Dap then EmotesCore.INK / EmotesCore.INK_SPEED[luck] else 0
	local pair: TPair = {
		One = one,
		Two = two,
		Emote = emote,
		Middle = middle,
		Luck = luck,
		MeetsAt = clock + seconds,
		BlastsAt = clock + seconds + ink,
		EndsAt = clock + seconds + ink + EmotesCore.PairSeconds(emote, throws),
		HasMet = false,
		HasBlasted = false,
	}
	dropJoined(two)
	playing[one] = { Emote = emote, EndsAt = pair.EndsAt, Pair = pair }
	playing[two] = { Emote = emote, EndsAt = pair.EndsAt, Pair = pair }
	table.insert(pairsPlaying, pair)
	local bot = botOf(one) or botOf(two)
	if bot then
		local isFirst = bot == one
		local player = if isFirst then two else one
		ServerNetworkEmotes.BotPaired.FireAll(bot.Bot, player, isFirst, emote.Id, middle :: any, seconds, luck, throws)
		local root = standingOf(player)
		local away = if root then flat(root.Position - middle) else Vector3.zero
		local way = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		EmotesService.OnBotPaired:Fire(bot, player, middle - way * EmotesCore.APART / 2, pair.EndsAt - clock)
		return
	end
	ServerNetworkEmotes.Paired.FireAll(one, two, emote.Id, middle :: any, seconds, luck, throws)
end

-- `two` takes the hand `one` holds out.
local function meet(one: Player, two: Player): boolean
	local held = playing[one]
	if one == two or not held or held.Pair or held.Emote.Kind ~= "Pair" then return false end
	local rootOne, rootTwo = standingOf(one), standingOf(two)
	if not rootOne or not rootTwo then return false end
	local offset = rootTwo.Position - rootOne.Position
	local distance = flat(offset).Magnitude
	if distance > EmotesCore.REACH or math.abs(offset.Y) > EmotesCore.REACH / 2 then return false end
	local theirs = playing[two]
	if theirs and theirs.Pair then return false end

	local emote = held.Emote
	local isDap = emote.Id == EEmotesIds.Dap
	local luck = if isDap then rollFor(one, two) else EDapLuck.Plain
	local throws = if emote.Id == EEmotesIds.RockPaperScissors then EmotesCore.Throws(random) else {}
	-- Who held the hand out hardly moves: they meet a third of the way from them.
	local share = math.max(distance / 3, EmotesCore.APART / 2) / math.max(distance, EmotesCore.APART)
	begin(one, two, emote, rootOne.Position + offset * share, distance, luck, throws)

	return true
end

-- `player` joins what `other` plays, from where they are in it to its end.
local function join(player: Player, other: Player, held: TPlaying)
	local joined = DataCore.Emotes.ById[held.Emote.Joins :: number]
	local mine = playing[player]
	if not joined or player == other or held.EndsAt - clock < EmotesCore.JOIN_LEAST then return end
	if mine and (mine.Pair or mine.With) then return end
	local root, theirs = standingOf(player), standingOf(other)
	if not root or not theirs or (theirs.Position - root.Position).Magnitude > EmotesCore.REACH then return end
	dropJoined(player)
	playing[player] = { Emote = joined, EndsAt = held.EndsAt, With = other }
	tellStarted(player, joined.Id)
end

-- The nearest player holding a hand out for `emote` within reach of `player`.
local function offerNear(player: Player, root: BasePart, emote: TData.TEmote): Player?
	local best, bestAt = nil, EmotesCore.REACH
	for other, held in playing do
		if other == player or held.Pair or held.Emote ~= emote then continue end
		local theirs = standingOf(other)
		if not theirs then continue end
		local distance = (theirs.Position - root.Position).Magnitude
		if distance <= bestAt then
			best, bestAt = other, distance
		end
	end

	return best
end

-- Bot `actor` of a run plays emotes from here on, until it is let go of.
function EmotesService.AddBot(actor: TBotActor)
	bots[actor.Bot] = actor
	actors[actor] = actor
end

function EmotesService.RemoveBot(actor: TBotActor)
	local held = playing[actor :: any]
	if held and held.Pair then held.Pair.HasMet = false end
	EmotesService.End(actor :: any)
	if bots[actor.Bot] == actor then bots[actor.Bot] = nil end
	actors[actor] = nil
end

-- Whether `actor` is at an emote now, a hand still held out too.
function EmotesService.IsPlaying(actor: Player | TBotActor): boolean
	return playing[actor :: any] ~= nil
end

-- Bot `actor` plays `emote`, or holds a hand out for as long as a player's. False while it is at another.
function EmotesService.PlayAs(actor: TBotActor, emote: TData.TEmote): boolean
	if not isOn() or not emote.Enabled or playing[actor :: any] then return false end
	local lasts = if emote.Kind == "Pair" then EmotesCore.OFFER_SECONDS else emote.Seconds
	playing[actor :: any] = { Emote = emote, EndsAt = clock + lasts + ON_EVERY_CLIENT_SECONDS }
	tellStarted(actor :: any, emote.Id)
	return true
end

-- Bot `actor` answers what `player` holds out, or joins what they play. False when there is nothing to, any more.
function EmotesService.AnswerAs(actor: TBotActor, player: Player): boolean
	local held = playing[player]
	if not isOn() or not held or held.Pair then return false end
	if held.Emote.Joins then
		join(actor :: any, player, held)
		return playing[actor :: any] ~= nil
	end
	return meet(player, actor :: any)
end

-- The console's: the next dap `player` is in comes out as `luck`.
function EmotesService.Force(player: Player, luck: number)
	forced[player] = luck
end

-- The console's: `player` daps a copy of themselves now, as `luck`, with everything a real one does to a match. False with
-- why when they can't.
function EmotesService.DapAlone(player: Player, luck: number): (boolean, string?)
	local held = playing[player]
	if held and held.Pair then return false, "You are in one already." end
	local root = standingOf(player)
	if not root then return false, "You have to be standing." end
	local dap = DataCore.Emotes.ById[EEmotesIds.Dap]
	begin(player, player, dap, EmotesCore.CopyMiddle(root), EmotesCore.COPY_FROM, luck, {})

	return true
end

local function step(dt: number)
	if TimeCore.IsPaused then return end
	clock += dt
	for index = #pairsPlaying, 1, -1 do
		local pair = pairsPlaying[index]
		if not pair.HasMet then
			-- One of them went down on the way to it.
			if not standingOf(pair.One) or not standingOf(pair.Two) then
				EmotesService.End(pair.One)
				continue
			end
			if clock >= pair.MeetsAt then
				pair.HasMet = true
				if pair.Luck ~= EDapLuck.Plain then field.Met(pair.Luck) end
			end
		end
		if pair.HasMet and not pair.HasBlasted and clock >= pair.BlastsAt then
			pair.HasBlasted = true
			if pair.Luck ~= EDapLuck.Plain then field.Blast(pair.One, pair.Two, pair.Middle, pair.Luck) end
		end
		if clock >= pair.EndsAt then dropPair(pair) end
	end
	for player, held in playing do
		if held.Pair then continue end
		if clock >= held.EndsAt or not standingOf(player) then EmotesService.End(player) end
	end
end

EmotesService.OnStart = function()
	if EProducts.EmoteSlot ~= 0 then PurchasesService.Register(EProducts.EmoteSlot, grantSlot, true) end
	RunService.Heartbeat:Connect(step)
end

EmotesService.OnDataLoaded = function(player: Player)
	DatabaseService.Update(player, EmotesCore.DropLocked)
	sync(player)
	-- Hands already out as they came in, and dances under way.
	for other, held in playing do
		-- (One told from its start to its end is not begun in the middle.)
		local isTold = held.With ~= nil or held.Emote.Joins ~= nil
		local isGoing = held.Emote.Kind == "Pair" or (held.Emote.Dance ~= nil and not isTold)
		if other == player or held.Pair or not isGoing then continue end
		local bot = botOf(other)
		if bot then
			ServerNetworkEmotes.BotStarted.Fire(player, bot.Bot, held.Emote.Id)
		else
			ServerNetworkEmotes.Started.Fire(player, other, held.Emote.Id)
		end
	end
end :: TPlayerEvents.OnDataLoaded

EmotesService.OnPlayerDisconnected = function(player: Player)
	EmotesService.End(player)
	local held = playing[player]
	if held and held.Pair then dropPair(held.Pair) end
	playing[player], askedAt[player], forced[player], told[player], wanted[player] = nil, nil, nil, nil, nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	local last = told[player]
	if not last then return end
	local _, _, key = heldBy(profile)
	if key ~= last then sync(player) end
end)

ClientNetworkEmotes.Play.On(function(player: Player, emoteId: number)
	local emote = DataCore.Emotes.ById[emoteId]
	local profile = DatabaseService.Get(player)
	if not isOn() or not emote or not emote.Enabled or not profile then return end
	if clock - (askedAt[player] or -math.huge) < GAP_SECONDS then return end
	local held = playing[player]
	if held and held.Pair then return end
	local root = standingOf(player)
	if not root then return end
	askedAt[player] = clock

	-- A hand out near for the same is answered, owned or not.
	local other = if emote.Kind == "Pair" then offerNear(player, root, emote) else nil
	if other and meet(other, player) then return end
	if not EmotesCore.Owns(profile, emote) then return end
	local seconds = if emote.Kind == "Pair" then EmotesCore.OFFER_SECONDS else emote.Seconds
	dropJoined(player)
	playing[player] = { Emote = emote, EndsAt = clock + seconds + ON_EVERY_CLIENT_SECONDS }
	ServerNetworkEmotes.Started.FireAll(player, emote.Id)
	EmotesService.OnPlayed:Fire(player, emote)
end)

-- Never asks whether the answerer owns it: a dap is shown to whoever has not got it yet.
ClientNetworkEmotes.Answer.On(function(player: Player, other: Player)
	if not isOn() or typeof(other) ~= "Instance" or other.Parent ~= Players then return end
	local held = playing[other]
	if held and held.Emote.Joins then
		join(player, other, held)
	else
		meet(other, player)
	end
end)

ClientNetworkEmotes.AnswerBot.On(function(player: Player, index: number)
	local actor = bots[index]
	if isOn() and actor then meet(actor :: any, player) end
end)

ClientNetworkEmotes.Stop.On(function(player: Player)
	local held = playing[player]
	if held and not held.Pair then EmotesService.End(player) end
end)

ClientNetworkEmotes.Place.On(function(player: Player, slot: number, emoteId: number)
	local emote = DataCore.Emotes.ById[emoteId]
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local isOpen = EmotesCore.IsOpen(profile.Emotes, slot)
	if isOpen and (emoteId == 0 or (emote and emote.Enabled and EmotesCore.Owns(profile, emote))) then
		DatabaseService.Update(player, function(draft)
			EmotesCore.Place(draft, slot, emoteId)
			return true
		end)
	end
	sync(player)
end)

-- Only which slot opens: EmotesCore.Open takes another one for a slot open already or none at all.
ClientNetworkEmotes.Want.On(function(player: Player, slot: number)
	wanted[player] = slot
end)

-- Marks owned emote `emoteId` in the save's list `key`.
local function mark(player: Player, emoteId: number, key: "Seen" | "Told")
	local emote = DataCore.Emotes.ById[emoteId]
	local profile = DatabaseService.Get(player)
	if not emote or not profile or not EmotesCore.Owns(profile, emote) then return end
	change(player, function(save: any)
		local marked = save[key] or {}
		if marked[emote.Name] then return false end
		marked[emote.Name] = true
		save[key] = marked
		return true
	end)
	sync(player)
end

ClientNetworkEmotes.Seen.On(function(player: Player, emoteId: number)
	mark(player, emoteId, "Seen")
end)

ClientNetworkEmotes.Told.On(function(player: Player, emoteId: number)
	mark(player, emoteId, "Told")
end)

return Ignis.Register(EmotesService)
