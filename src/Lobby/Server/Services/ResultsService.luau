-- The last run, back in the lobby (UIMatt.md, Lobby Entering): the Game place leaves it in the profile
-- (TProfile.LastMatch) as the run ends or as the player walks out of it, and it is shown on every load until they
-- press LOBBY, so a player who left the game before seeing it sees it the next time they come in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local ResultsService = {}

-- Not in the AFK world, whose map has no elevator: the run waits in the profile for the lobby.
local function show(player: Player)
	if AfkCore.IsAfkWorld() then return end
	local profile = DatabaseService.Get(player)
	local record = if profile then profile.LastMatch else nil
	if record then ServerNetworkResults.Show.Fire(player, record) end
end

-- A run that never happened, written as the Game place would write it: a squad of `size` with `player` in it.
local function sample(player: Player, profile: TProfile.TProfile, size: number): TProfile.TMatchRecord
	local random = Random.new()
	local dress = {}
	EquipmentCore.PackDress(EquipmentCore.DressOf(EquipmentCore.SaveOf(profile.Equipment)), dress)
	local squad: { TProfile.TMatchMember } = {
		{
			UserId = player.UserId,
			Name = player.Name,
			ClassId = EClassesIds.Human,
			Kills = random:NextInteger(150, 1200),
			Dress = dress,
		},
	}
	local squadKills = squad[1].Kills
	for index = 1, math.min(size, #SAMPLE_SQUAD + 1) - 1 do
		local mate = SAMPLE_SQUAD[index]
		local kills = random:NextInteger(150, 1200)
		squad[#squad + 1] = { UserId = mate.UserId, Name = mate.Name, ClassId = EClassesIds.Human, Kills = kills }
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
		MapName = MapsCore.LIST[1].Name,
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

local function registerResults()
	Conch.register("results", {
		permissions = { PERMISSION_DEV },
		description = "Show the lobby's results of a made-up run, with a squad of this many (1 to 4).",
		arguments = function()
			return CommandTypes.squadSize("size", "How many in the squad, you included.")
		end,
		callback = function(size: number)
			local player = commandContext.Player()
			local profile = if player then DatabaseService.Get(player) else nil
			if not player or not profile then return end
			local record = sample(player, profile, math.clamp(math.floor(size), 1, 4))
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
