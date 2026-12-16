-- Writing a console command's gift into players' saves, for every command that gives something to keep.
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local commandContext = require(script.Parent.commandContext)
local commandTargets = require(script.Parent.commandTargets)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local commandSaves = {}

-- One write to `player`'s save, named as the console's. False when it is not open, or `mutate` said so.
function commandSaves.WriteTo(player: Player, mutate: (profile: TProfile.TProfile) -> boolean): boolean
	return DatabaseService.Update(player, function(profile)
		AnalyticsEventsService.SetSource(profile, EEconomySources.Console)
		return mutate(profile)
	end)
end

-- One write to the save of each player `who` names (the runner, left out), then `sync`. `mutate` answers how much it
-- gave (nothing: no count is kept). Returns who was written and what they got in all; nobody, the console told why, when
-- none of them has a profile loaded. What is kept is worth nothing to a score, so nobody is taken off the leaderboards.
function commandSaves.Write(
	who: string?,
	mutate: (profile: TProfile.TProfile, player: Player) -> number?,
	sync: ((player: Player) -> ())?
): ({ Player }, number)
	local written: { Player } = {}
	local given = 0
	local targets = commandTargets.Of(who, true)
	if #targets == 0 then return written, given end

	for _, player in targets do
		local isDone = DatabaseService.Update(player, function(profile)
			AnalyticsEventsService.SetSource(profile, EEconomySources.Console)
			given += mutate(profile, player) or 0
			return true
		end)
		if not isDone then continue end
		table.insert(written, player)
		if sync then sync(player) end
	end
	if #written == 0 then commandContext.Log("error", "Still loading: try again in a moment.") end

	return written, given
end

return commandSaves
