-- The last run, back in the lobby (UIMatt.md, Lobby Entering): the Game place leaves it in the profile
-- (TProfile.LastMatch) as the run ends or as the player walks out of it, and it is shown on every load until they
-- press LOBBY, so a player who left the game before seeing it sees it the next time they come in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkResults = NetworkMeta.Server.Results
local ClientNetworkResults = NetworkMeta.Client.Results

local PERMISSION_DEV = "command.dev"
-- The made-up squad mates of the `results` command: real accounts, so their avatars load.
local SAMPLE_SQUAD = table.freeze({
	{ UserId = 1, Name = "Roblox" },
	{ UserId = 156, Name = "builderman" },
	{ UserId = 261, Name = "Shedletsky" },
})
-- The Game place's figures (RoundCore), which the lobby does not load: Xp a cleared wave pays, and every how many
-- waves a boss comes.
local SAMPLE_XP_PER_WAVE = 4
local SAMPLE_BOSS_EVERY = 20
-- The movements the `results` command's `mix` hands out, one a member in turn (TData.TMovement).
local SAMPLE_MOVEMENTS = table.freeze({ "Stampede", "Glide", "ToadRide", "BroomRide", "WingFlight" })

local ResultsService = {}

-- Not in the AFK world, which shows no results: the run waits in the profile for the lobby.
local function show(player: Player)
	if AfkCore.IsAfkWorld() then return end
	local profile = DatabaseService.Get(player)
	local record = if profile then profile.LastMatch else nil
	if record then ServerNetworkResults.Show.Fire(player, record) end
end

-- The look id of the movement cosmetic `name` moves in (TData.TMovement), or nil.
local function movementLook(name: string): number?
	for _, look in EquipmentCore.Looks do
		if look.Cosmetic and look.Cosmetic.Movement == name then return look.Id end
	end
	return nil
end

-- `dress` (nil: bare) packed with its movement swapped for `movement` (nil: as it is, false: none).
local function packWith(dress: EquipmentCore.TDress?, movement: (string | false)?): { number }
	local worn: EquipmentCore.TDress = dress or { Slots = {}, Paints = {}, Adjusts = {} }
	if movement ~= nil then worn.Slots.Movement = if movement then movementLook(movement) or 0 else 0 end
	local packed = {}
	EquipmentCore.PackDress(worn, packed)
	return packed
end

-- What member `index` of the made-up squad moves in, by the command's `movement` word: nil keeps the player's own
-- (the mates walk), false is none.
local function movementOf(movement: string?, index: number): (string | false)?
	if not movement then return if index == 1 then nil else false end
	if movement == "none" then return false end
	if movement == "mix" then return SAMPLE_MOVEMENTS[(index - 1) % #SAMPLE_MOVEMENTS + 1] end
	for _, name in SAMPLE_MOVEMENTS do
		if string.lower(name) == movement then return name end
	end
	return false
end

-- A run that never happened, written as the Game place would write it: a squad of `size` with `player` in it, each
-- moving as `movement` says (CommandTypes.stageMovement; nil: the player's own movement, the mates none).
local function sample(
	player: Player,
	profile: TProfile.TProfile,
	size: number,
	movement: string?
): TProfile.TMatchRecord
	local random = Random.new()
	local own = EquipmentCore.DressOf(EquipmentCore.SaveOf(profile.Equipment))
	local squad: { TProfile.TMatchMember } = {
		{
			UserId = player.UserId,
			Name = player.Name,
			ClassId = EClassesIds.Human,
			Kills = random:NextInteger(150, 1200),
			Dress = packWith(own, movementOf(movement, 1)),
		},
	}
	local squadKills = squad[1].Kills
	for index = 1, math.min(size, #SAMPLE_SQUAD + 1) - 1 do
		local mate = SAMPLE_SQUAD[index]
		local kills = random:NextInteger(150, 1200)
		squad[#squad + 1] = {
			UserId = mate.UserId,
			Name = mate.Name,
			ClassId = EClassesIds.Human,
			Kills = kills,
			Dress = packWith(nil, movementOf(movement, index + 1)),
		}
		squadKills += kills
	end

	local gems = random:NextInteger(40, 400)
	local wave = random:NextInteger(12, 40)
	local seconds = wave * random:NextInteger(30, 45)
	local waves = 0
	local bosses = 0
	for round = 1, wave - 1 do
		if round % SAMPLE_BOSS_EVERY == 0 then
			bosses += SAMPLE_XP_PER_WAVE
		else
			waves += SAMPLE_XP_PER_WAVE
		end
	end

	return {
		MapName = MapsCore.DEFAULT,
		Wave = wave,
		BestWaveBefore = wave - random:NextInteger(-3, 2),
		Seconds = seconds,
		BestSecondsBefore = seconds - random:NextInteger(-120, 60),
		Gems = gems,
		BestGemsBefore = math.max(gems - random:NextInteger(-100, 50), 0),
		Kills = squad[1].Kills,
		BestKillsBefore = squad[1].Kills - random:NextInteger(-300, 150),
		SquadKills = squadKills,
		LevelBefore = profile.Level,
		XpBefore = profile.Xp,
		XpWaves = waves,
		XpBosses = bosses,
		Squad = squad,
	}
end

-- Shows `player` the results of a made-up tutorial, as its run leaves a new player (the console's `tutorial on`).
function ResultsService.ShowTutorial(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local record = sample(player, profile, 1)
	-- Counted where the tutorial counts them (TutorialCore.COUNTS_WAVES, the Game place's): Studio and the test places.
	record.Wave = if RunService:IsStudio() or EPlaceIds.IsTest then MapsCore.BOSS_EVERY else 0
	record.BestWaveBefore = 0
	record.Gems, record.XpWaves, record.XpBosses = 0, 0, 0
	record.Kills, record.SquadKills, record.Squad[1].Kills = 34, 34, 34
	record.Seconds = 262
	record.TutorialGold = 559
	ServerNetworkResults.Show.Fire(player, record)
end

local function registerResults()
	Conch.register("results", {
		permissions = { PERMISSION_DEV },
		description = "Show the lobby's results of a made-up run, with a squad of this many (1 to 4), each moving in "
			.. "a movement (or a different one each: mix) to watch it out of their pods.",
		arguments = function()
			return CommandTypes.squadSize("size", "How many in the squad, you included."),
				Conch.args.optional(
					CommandTypes.stageMovement(
						"movement",
						"glide, wingflight, broomride, stampede, toadride, mix or none. Default: yours, the rest walk."
					)
				)
		end,
		callback = function(size: number, movement: string?)
			local player = commandContext.Player()
			local profile = if player then DatabaseService.Get(player) else nil
			if not player or not profile then return end
			local record = sample(player, profile, math.clamp(math.floor(size), 1, 4), movement)
			ServerNetworkResults.Show.Fire(player, record)
			commandContext.Log("normal", `Results of wave {record.Wave} shown.`)
		end,
	})
end

ResultsService.OnStart = function()
	registerResults()
end

ResultsService.OnDataLoaded = function(player: Player)
	show(player)
end :: TPlayerEvents.OnDataLoaded

-- Nothing to check but that there is a run to drop: it is the player's own, and seeing it is all LOBBY does.
ClientNetworkResults.Dismiss.On(function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile or not profile.LastMatch then return end
	DatabaseService.Update(player, function(changed)
		changed.LastMatch = nil
		return true
	end)
end)

return Ignis.Register(ResultsService)
