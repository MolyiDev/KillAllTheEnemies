-- The server's part of the benchmark (GlobalClient/Bench): the console's `bench`, which starts it on its runner's client,
-- and what that client may ask of it meanwhile: a class to play and looks to wear, put on their save for the bench and
-- taken back as it ends or they leave. Everything else a case does is the console's own commands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AbilityService = require(script.Parent.AbilityService)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local commandContext = require(script.Parent.Parent.Utils.commandContext)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local plainWords = require(ReplicatedStorage.GlobalShared.Utils.plainWords)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkConsole = NetworkMeta.Server.Console
local ClientNetworkConsole = NetworkMeta.Client.Console
local args = Conch.args

local BenchService = {}

local PERMISSION_DEV = "command.dev"
local MAX_FILTER = 200

-- What each runner's save held before their bench changed it.
local held: { [Player]: { SelectedClass: number, Equipment: TProfile.TEquipmentSave? } } = {}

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

-- Puts back what `player`'s save held before the bench.
local function restore(player: Player)
	local before = held[player]
	if not before then return end
	held[player] = nil
	DatabaseService.Update(player, function(profile)
		profile.SelectedClass = before.SelectedClass
		profile.Equipment = before.Equipment
		return true
	end)
end

local function start(player: Player, filter: string): boolean
	local profile = DatabaseService.Get(player)
	if not profile then return false end
	if not held[player] then
		held[player] = {
			SelectedClass = profile.SelectedClass,
			Equipment = DatabaseService.DeepClone(profile.Equipment),
		}
	end
	ServerNetworkConsole.Bench.Fire(player, { IsOn = true, Filter = string.sub(filter, 1, MAX_FILTER) })
	return true
end

Conch.register("bench", {
	permissions = { PERMISSION_DEV },
	description = "Measure everything this place has (every screen, ability, gun, enemy, boss move, event ...) on your device, one after another; with words, only the cases whose names hold one of them. `bench stop` ends it.",
	arguments = function()
		return args.optional(
			args.string(
				"filter",
				'Words parted by commas ("ability,screen"); a word after - leaves out what holds it ("screen,-admin"); or stop.'
			)
		)
	end,
	callback = function(filter: string?)
		local player = commandContext.Player()
		if not player then return end
		local words = plainWords(filter or "", "/,%-")
		if words == "stop" then
			ServerNetworkConsole.Bench.Fire(player, { IsOn = false, Filter = "" })
			commandContext.Log("normal", "Benchmark stopped.")
			return
		end
		if not start(player, words) then
			commandContext.Log("error", "Your save is not open yet.")
			return
		end
		commandContext.Log("normal", "Benchmark started. Leave the game alone until it says it is done.")
	end,
})

BenchService.OnPlayerDisconnected = function(player: Player)
	restore(player)
end :: TPlayerEvents.OnPlayerDisconnected

-- Only a player the console started a bench for has anything held, so nobody else's is answered.
ClientNetworkConsole.BenchStep.On(function(player: Player, step)
	if not held[player] then return end
	if step.Kind == "Class" then
		setClass(player, step.Names)
	elseif step.Kind == "Looks" then
		setLooks(player, step.Names)
	else
		restore(player)
		showChanged(player)
	end
end)

return Ignis.Register(BenchService)
