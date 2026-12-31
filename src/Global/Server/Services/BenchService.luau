-- The server's part of the benchmark (GlobalClient/Bench): the console's `bench`, which starts it on its runner's client,
-- and what that client may ask of it meanwhile: a class to play and looks to wear, put on their save for the bench and
-- taken back as it ends or they leave, what the lobby's part of the tutorial changes in it held the same way, and the
-- cards and reveals only the server sends (SHOWS). Everything else a case does is the console's own commands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AbilityService = require(script.Parent.AbilityService)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local SaveCommandsService = require(script.Parent.SaveCommandsService)
local commandContext = require(script.Parent.Parent.Utils.commandContext)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local plainWords = require(ReplicatedStorage.GlobalShared.Utils.plainWords)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TJoinData = require(ReplicatedStorage.Types.TJoinData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkConsole = NetworkMeta.Server.Console
local ClientNetworkConsole = NetworkMeta.Client.Console
local args = Conch.args

local BenchService = {}

local PERMISSION_DEV = "command.dev"
local MAX_FILTER = 200
-- The private test experience, and what a link that joins it to run a bench starts with (tools/phone/run_bench.sh): nobody
-- has to press anything on the phone. Nowhere else is a link's word taken.
local TEST_UNIVERSE = 10793605229
local LINK_PREFIX = "bench:"
-- A link with this joins a run as a new player joins the tutorial's (MatchService).
local LINK_TUTORIAL = "tutorial"

-- The match's way to another map (MatchService): a server only ever places one, so `player` goes on to a fresh run on
-- `mapName` (in any case) and their bench starts there with `filter`. Returns why not. nil in a place with no maps.
BenchService.GoToMap = nil :: ((player: Player, mapName: string, filter: string) -> string?)?

-- What each runner's save held before their bench changed it.
type THeld = {
	SelectedClass: number,
	Equipment: TProfile.TEquipmentSave?,
	Emotes: TProfile.TEmotesSave?,
	-- What the lobby's part of the tutorial takes back, and whether it has. Kept as the bench starts, never as that case
	-- does: its word comes a frame after the console's `tutorial on`, which goes by a remote of its own.
	Gifts: { Tutorial: any, Loadout: any, AbilityLevels: any, Daily: any },
	AreGiftsOut: boolean,
}
local held: { [Player]: THeld } = {}

-- What the runner's client is shown as the game would send it, and to them alone: nothing is given and no save changes.
local Server = NetworkMeta.Server
local SHARDS_SHOWN = 12
-- A party's pad as the lobby tells it (PadsCore.EPhase, a module of the lobby's own): open, and with nobody on it.
local PAD_OPEN, PAD_EMPTY = 2, 0
local INVITE_SECONDS = 8
-- A pod seen off: how far before the runner it stands, its door on them, and how high a body's root is off its feet.
local POD_AWAY, ROOT_HEIGHT = 10, 3

local function showPad(player: Player, phase: number, count: number)
	local host = if phase == PAD_OPEN then player.UserId else 0
	Server.Lobby.PadState.Fire(player, 1, phase, count, 4, 1, 1, false, host, INVITE_SECONDS, INVITE_SECONDS, false)
end
local SHOWS: { [string]: (player: Player) -> () } = {
	Order = function(player)
		Server.Orders.Completed.Fire(player, 1, 1)
	end,
	Achievement = function(player)
		Server.Achievements.Completed.Fire(player, AchievementsCore.LIST[1].Id)
	end,
	Difficulty = function(player)
		Server.Achievements.DifficultyOpened.Fire(player, 2)
	end,
	MarketStocked = function(player)
		Server.BlackMarket.Stocked.Fire(player, EWeaponsIds.Ak47)
	end,
	EquipmentDrop = function(player)
		Server.Equipment.Dropped.Fire(player, DataCore.Equipment.All[1].Id)
	end,
	PotionsDrunk = function(player)
		local ids, rarities = {}, {}
		for index = 1, math.min(3, #DataCore.Potions.All) do
			ids[index], rarities[index] = DataCore.Potions.All[index].Id, index + 1
		end
		Server.Mutation.Drunk.Fire(player, ids, rarities)
	end,
	Shards = function(player)
		local characterEntity = getCharacterEntityFromPlayer(player)
		local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
		if not root then return end
		local shards = DataCore.Shards.All
		for index = 1, SHARDS_SHOWN do
			local angle = index / SHARDS_SHOWN * math.pi * 2
			local at = root.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 14
			Server.Mutation.EnergyDropped.Fire(player, shards[(index - 1) % #shards + 1].Id, at)
		end
	end,
	-- WELCOME BACK, owed as after a week away: its THANKS is answered by ComebackGoodbye, since the real one owes nothing.
	Comeback = function(player)
		Server.Comeback.State.Fire(player, 2500, 3, 3, 12, 9, EWeaponsIds.Ak47)
	end,
	ComebackGoodbye = function(player)
		Server.Comeback.Taken.Fire(player, 2500, 3, 3)
	end,
	-- The surprise gift's toast, at once; then taken away.
	GiftToast = function(player)
		Server.Invites.Gift.Fire(player, 1000, 0)
	end,
	GiftToastGone = function(player)
		Server.Invites.Gift.Fire(player, 0, 0)
	end,
	-- A party's invite, from the runner themselves (nobody else is here), to a party that is there for them alone; it
	-- lapses by itself.
	PartyInvite = function(player)
		showPad(player, PAD_OPEN, 1)
		Server.Lobby.Invited.Fire(player, 1, player.UserId, INVITE_SECONDS)
	end,
	PartyInviteGone = function(player)
		showPad(player, PAD_EMPTY, 0)
	end,
	-- The receipts nobody buys: a free trial begun, a friend's first join.
	Trial = function(player)
		for index, offer in ShopCore.OFFERS do
			if TrialsCore.SECONDS[offer.Name] then Server.Shop.TrialStarted.Fire(player, index) end
		end
	end,
	FriendJoined = function(player)
		Server.Invites.Rewarded.Fire(player, "Benchmark", 100, 1, 10, false)
	end,
	-- What a brew, a cocoon and a claim of level rewards show as they are answered.
	Brewed = function(player)
		local ids = {}
		for index = 1, math.min(3, #DataCore.Potions.All) do
			ids[index] = DataCore.Potions.All[index].Id
		end
		Server.Mutation.Brewed.Fire(player, ids)
	end,
	MarketBought = function(player)
		local window = BlackMarketCore.WindowAt(Workspace:GetServerTimeNow())
		Server.BlackMarket.Bought.Fire(player, BlackMarketCore.Stock(window)[1].Id)
	end,
	LevelsClaimed = function(player)
		Server.LevelRewards.Claimed.Fire(player, 1, 3, 1, 3, 500)
	end,
	-- What the match sells: the show alone.
	HealedAll = function(player)
		Network.Server.Game.HealedAll.Fire(player, player)
	end,
	UltimateBought = function(player)
		Network.Server.Abilities.UltimateBought.Fire(player, 0)
	end,
	GemsDoubled = function(player)
		Network.Server.Game.GemsDoubled.Fire(player, 100)
	end,
	-- Rescue Bravo's four seeing the runner off in a pod down before them, as if a teammate played on: the scene alone, the
	-- run knows of no lift-off (PodService.Extract).
	SeenOff = function(player)
		local characterEntity = getCharacterEntityFromPlayer(player)
		local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
		if not root then return end
		local look = root.CFrame.LookVector
		local at = root.Position + look * POD_AWAY - Vector3.yAxis * ROOT_HEIGHT
		local pod = { At = at, Yaw = math.atan2(look.X, look.Z) }
		Network.Server.Cutscenes.Extraction.Fire(player, { player }, { pod }, {}, true)
	end,
	-- The match held by its host's Roblox menu, as its card says it; then let go. The match itself goes on.
	Paused = function(player)
		Network.Server.Game.MenuPaused.Fire(player, player.UserId)
	end,
	PausedOver = function(player)
		Network.Server.Game.MenuPaused.Fire(player, 0)
	end,
	-- Somebody else's, so no total of the runner's is touched: the room's money and the toast.
	Donation = function(player)
		Server.Leaderboards.Donated.Fire(player, 1, "Benchmark", 10000, 10000)
	end,
	DailyGun = function(player)
		Server.DailyRewards.Claimed.Fire(player, 7, 1000, EWeaponsIds.Ak47)
	end,
	AfkPaid = function(player)
		Server.Afk.Paid.Fire(player, 100, 50, true)
	end,
}

local function showChanged(player: Player)
	AbilityService.Reload(player)
	EquipmentService.Reload(player)
end

local function setClass(player: Player, name: string)
	for _, class in DataCore.Classes.All do
		if class.Name ~= name then continue end
		DatabaseService.Update(player, function(profile)
			profile.SelectedClass = class.Id
			return true
		end)
		AbilityService.Reload(player)
		return
	end
end

-- Wears the looks named and nothing else; a piece is worn for its trick too, not only drawn.
local function setLooks(player: Player, names: string)
	DatabaseService.Update(player, function(profile)
		local save = profile.Equipment or DatabaseService.DeepClone(EquipmentCore.EMPTY)
		local dress = EquipmentCore.EmptyDress()
		for _, slot in EquipmentCore.SLOTS do
			save.Equipped[slot] = ""
		end
		local cosmetics = save.CosmeticsOwned or {}
		for _, name in string.split(names, ",") do
			local look = EquipmentCore.LookByName[name]
			if not look then continue end
			local piece = look.Piece
			if piece then
				save.Owned[name] = true
				save.Equipped[piece.Slot] = name
			else
				cosmetics[name] = true
			end
			EquipmentCore.PutOn(dress, look, nil, function(): boolean
				return false
			end)
		end
		save.CosmeticsOwned = cosmetics
		EquipmentCore.Wear(save, dress)
		profile.Equipment = save
		return true
	end)
	EquipmentService.Reload(player)
end

-- Puts the first gun and the first ability level back as they were, if the lobby's part of the tutorial took them.
local function restoreGifts(player: Player)
	local before = held[player]
	if not before or not before.AreGiftsOut then return end
	before.AreGiftsOut = false
	local gifts = before.Gifts
	DatabaseService.Update(player, function(profile)
		profile.Tutorial = DatabaseService.DeepClone(gifts.Tutorial)
		profile.Loadout = DatabaseService.DeepClone(gifts.Loadout)
		profile.AbilityLevels = DatabaseService.DeepClone(gifts.AbilityLevels)
		profile.Daily = DatabaseService.DeepClone(gifts.Daily)
		return true
	end)
end

-- Puts back what `player`'s save held before the bench.
local function restore(player: Player)
	restoreGifts(player)
	local before = held[player]
	if not before then return end
	held[player] = nil
	DatabaseService.Update(player, function(profile)
		profile.SelectedClass = before.SelectedClass
		profile.Equipment = before.Equipment
		profile.Emotes = before.Emotes
		return true
	end)
end

-- Starts `player`'s bench with the words `filter`; false while their save is not open yet.
function BenchService.Start(player: Player, filter: string): boolean
	local profile = DatabaseService.Get(player)
	if not profile then return false end
	if not held[player] then
		held[player] = {
			SelectedClass = profile.SelectedClass,
			Equipment = DatabaseService.DeepClone(profile.Equipment),
			Emotes = DatabaseService.DeepClone(profile.Emotes),
			Gifts = {
				Tutorial = DatabaseService.DeepClone(profile.Tutorial),
				Loadout = DatabaseService.DeepClone(profile.Loadout),
				AbilityLevels = DatabaseService.DeepClone(profile.AbilityLevels),
				Daily = DatabaseService.DeepClone(profile.Daily),
			},
			AreGiftsOut = false,
		}
	end
	ServerNetworkConsole.Bench.Fire(player, { IsOn = true, Filter = string.sub(filter, 1, MAX_FILTER) })
	return true
end

-- `player`'s bench begun with `words`, on the map they name first (`@map`). Returns why not, or nil and what to say of it.
local function begin(player: Player, words: string): (string?, string)
	local mapName = string.match(words, "@([^,]+)")
	if mapName then
		local go = BenchService.GoToMap
		local rest = string.gsub(words, "@[^,]*,?", "")
		local refused = if go then go(player, mapName, rest) else "This place has no maps."
		return refused, "On to that map: the benchmark starts there by itself."
	end
	if not BenchService.Start(player, words) then return "Your save is not open yet.", "" end
	return nil, "Benchmark started. Leave the game alone until it says it is done."
end

Conch.register("bench", {
	permissions = { PERMISSION_DEV },
	description = "Measure everything this place has (every screen, ability, gun, enemy, boss move, event ...) on your device, one after another; with words, only the cases whose names hold one of them. `bench stop` ends it.",
	arguments = function()
		return args.optional(
			args.string(
				"filter",
				'Words parted by commas ("ability,screen"); a word after - leaves out what holds it ("screen,-admin"); one after > starts from there (">boss"); ofmap for what differs from map to map; @ and a map to go there first ("@fossildig,ofmap"); or stop.'
			)
		)
	end,
	callback = function(filter: string?)
		local player = commandContext.Player()
		if not player then return end
		local words = plainWords(filter or "", "/,>@%-")
		if words == "stop" then
			ServerNetworkConsole.Bench.Fire(player, { IsOn = false, Filter = "" })
			commandContext.Log("normal", "Benchmark stopped.")
			return
		end
		local refused, said = begin(player, words)
		commandContext.Log(if refused then "error" else "normal", refused or said)
	end,
})

-- Whether `player` came by a link to the tutorial's run, as the lobby sends a new player to it: in the test experience alone.
function BenchService.IsTutorialAsked(player: Player): boolean
	if game.GameId ~= TEST_UNIVERSE then return false end
	return (player:GetJoinData() :: TJoinData.TJoin).LaunchData == LINK_TUTORIAL
end

BenchService.OnDataLoaded = function(player: Player)
	if game.GameId ~= TEST_UNIVERSE then return end
	local joinData = player:GetJoinData() :: TJoinData.TJoin
	-- Come on from another server of ours (`@map`): Roblox hands the link's words on with them, and each server sent them
	-- to the next.
	if joinData.TeleportData ~= nil or joinData.SourcePlaceId ~= nil then return end
	local link = joinData.LaunchData
	if type(link) ~= "string" or string.sub(link, 1, #LINK_PREFIX) ~= LINK_PREFIX then return end
	local refused = begin(player, plainWords(string.sub(link, #LINK_PREFIX + 1), "/,>@%-"))
	if refused then warn("[BenchService] the link's bench did not start:", refused) end
end

BenchService.OnPlayerDisconnected = function(player: Player)
	restore(player)
end :: TPlayerEvents.OnPlayerDisconnected

-- Only a player the console started a bench for has anything held, so nobody else's is answered.
ClientNetworkConsole.BenchStep.On(function(player: Player, step)
	local before = held[player]
	if not before then return end
	if step.Kind == "Class" then
		setClass(player, step.Names)
	elseif step.Kind == "Looks" then
		setLooks(player, step.Names)
	elseif step.Kind == "Tutorial" then
		before.AreGiftsOut = true
	elseif step.Kind == "Undo" then
		if not before.AreGiftsOut then return end
		restoreGifts(player)
		-- The lobby's screens and what they carry follow (CommandsService).
		SaveCommandsService.OnChanged:Fire(player)
	elseif step.Kind == "Show" then
		local show = SHOWS[step.Names]
		if show then show(player) end
	else
		restore(player)
		showChanged(player)
	end
end)

return Ignis.Register(BenchService)
