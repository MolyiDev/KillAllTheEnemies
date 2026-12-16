-- The mission boards (QuestsCore) in the lobby: each player's daily and weekly board told to their screen
-- (Quests.State), and what the screen has shown recorded as seen (Quests.Seen), so its next look replays only what
-- happens after. Progress is counted and paid in the Game place (QuestProgressService); a board saved before missions
-- paid there is paid here as the profile loads.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkQuests = NetworkMeta.Server.Quests
local ClientNetworkQuests = NetworkMeta.Client.Quests

-- A second past the reset, so a clock a hair behind the server's still reads the new period.
local ROLLOVER_MARGIN = 1

local QuestsService = {}

local function wire(board: TProfile.TQuestBoard, kind: QuestsCore.TBoardKind, now: number)
	local ids = table.create(#board.Names)
	for index, name in board.Names do
		local quest = QuestsCore.ByName[name]
		ids[index] = if quest then quest.Id else 0
	end

	return {
		Ids = ids,
		Progress = board.Progress,
		Claimed = board.Claimed,
		Seen = board.Seen,
		SecondsLeft = QuestsCore.SecondsLeft(kind, now),
	}
end

local function send(player: Player, profile: TProfile.TProfile)
	local now = os.time()
	local daily = QuestsCore.Current(profile.Quests, "Daily", player.UserId, now)
	local weekly = QuestsCore.Current(profile.Quests, "Weekly", player.UserId, now)
	ServerNetworkQuests.State.Fire(player, wire(daily, "Daily", now), wire(weekly, "Weekly", now))
end

-- At every daily reset (a weekly one is always one too) a new board comes up, so everybody is told.
local function rollOver()
	for _, player in Players:GetPlayers() do
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile) end
	end

	task.delay(QuestsCore.SecondsLeft("Daily", os.time()) + ROLLOVER_MARGIN, rollOver)
end

-- Pays every mission on `player`'s current boards that reached its goal and was never paid: boards saved while a
-- mission waited to be claimed. Returns whether it wrote (the write sends the State).
local function payWaiting(player: Player): boolean
	if not SwitchesCore.IsSystemOn(ESystems.Missions) then return false end
	local now = os.time()

	return DatabaseService.Update(player, function(profile)
		local paying = {}
		for _, kind in QuestsCore.BOARDS do
			local saved = profile.Quests[kind]
			if not saved or saved.Period ~= QuestsCore.Period(kind, now) then continue end
			for _, quest in QuestsCore.TakeReady(saved) do
				table.insert(paying, quest.Prizes)
			end
		end
		if #paying == 0 then return false end
		prizes.Grant(profile, PrizesCore.Merge(paying))
		AnalyticsEventsService.SetSource(profile, EEconomySources.Mission)

		return true
	end)
end

QuestsService.OnStart = function()
	task.delay(QuestsCore.SecondsLeft("Daily", os.time()) + ROLLOVER_MARGIN, rollOver)
end

QuestsService.OnDataLoaded = function(player: Player)
	if payWaiting(player) then return end
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

-- Gems spent anywhere, or a board seen, changes what the screen is told.
DatabaseService.OnProfileChanged:Connect(send)

-- A cosmetic record, so it checks only that the board exists: whatever the client says, Seen only ever becomes the
-- board's own progress, which pays and unlocks nothing.
ClientNetworkQuests.Seen.On(function(player: Player, board: number)
	local kind = QuestsCore.BOARDS[board]
	if not kind then return end
	local now = os.time()
	DatabaseService.Update(player, function(profile)
		local current = QuestsCore.Current(profile.Quests, kind, player.UserId, now)
		local seen = current.Seen
		if seen then
			local isSame = true
			for slot, progress in current.Progress do
				if seen[slot] ~= progress then
					isSame = false
					break
				end
			end
			if isSame then return false end
		end
		current.Seen = table.clone(current.Progress)
		profile.Quests[kind] = current

		return true
	end)
end)

return Ignis.Register(QuestsService)
