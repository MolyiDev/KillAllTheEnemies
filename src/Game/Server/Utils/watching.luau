-- Whose client watches the match: loaded, and told of the run it is in (MatchService). A scene goes to them alone and only
-- they are asked to skip it: sent to one still loading, it would wait in their queue and play after everybody's was over.
local Players = game:GetService("Players")

local watching = {}

local isOn: { [Player]: boolean } = {}

function watching.Set(player: Player, isWatching: boolean)
	isOn[player] = isWatching or nil
end

function watching.All(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if isOn[player] then table.insert(list, player) end
	end
	return list
end

return watching
