-- This player's Roblox friends online, read for the invite list: where each one is and the order they are shown in.
-- Roblox hides a friend in another experience whose privacy keeps their status to themselves (since mid 2025), so the
-- read is never the whole list; a friend in this game is always in it. Reading yields.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local Types = require(script.Parent.Types)

local LocalPlayer = Players.LocalPlayer

-- The most Roblox hands back in one read (its own cap). Its answer is cached for 30 s, so a read sooner costs nothing.
local MOST_READ = 200
-- The ones most likely to join first: a friend in this lobby, then one free elsewhere, then one in a run.
local RANKS: { [Types.TFriendWhere]: number } = table.freeze({ Lobby = 1, Online = 2, Match = 3 })

local Friends = {}

-- The friends online now, best first, each { UserId, Name, DisplayName, Where }; nil when Roblox would not answer.
function Friends.Read(): { Types.TOnlineFriend }?
	-- GetFriendsOnlineAsync took over from GetFriendsOnline, which is deprecated; an engine without it reads the old one.
	-- A member an Instance lacks throws when indexed rather than reading nil.
	local player = LocalPlayer :: any
	local hasAsync, read = pcall(function()
		return player.GetFriendsOnlineAsync
	end)
	if not hasAsync then read = player.GetFriendsOnline end
	local ok, entries = pcall(read, player, MOST_READ)
	if not ok or type(entries) ~= "table" then return nil end

	local list: { Types.TOnlineFriend } = {}
	local count = 0
	for _, entry in entries do
		local userId = entry.VisitorId
		if type(userId) ~= "number" or type(entry.UserName) ~= "string" then continue end
		local placeId = entry.PlaceId
		local where: Types.TFriendWhere = if placeId == EPlaceIds.Lobby
			then "Lobby"
			elseif placeId == EPlaceIds.Game then "Match"
			else "Online"
		count += 1
		list[count] = {
			UserId = userId,
			Name = entry.UserName,
			DisplayName = if type(entry.DisplayName) == "string" then entry.DisplayName else entry.UserName,
			Where = where,
		}
	end
	table.sort(list, function(a, b)
		if a.Where ~= b.Where then return RANKS[a.Where] < RANKS[b.Where] end
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)

	return list
end

return Friends
