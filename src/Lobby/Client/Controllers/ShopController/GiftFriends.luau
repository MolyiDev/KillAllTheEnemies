-- The friends the gift list offers besides the players here: those who have played this game, wherever they are now,
-- since only somebody with a save can be sent a gift (ShopService). Never the whole friends list, which can be 1,000 long:
-- at most MOST of them, the ones online first, and the list builds only the rows near its window. Reading yields.
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")
local Friends = require(script.Parent.Parent.LobbyController.Friends)
local Types = require(script.Parent.Types)

local LocalPlayer = Players.LocalPlayer

-- UserService answers for 250 users a minute, and the names of those offline are asked of it in one call.
local MOST = 100
-- An answer this fresh is not asked for again.
local FRESH_SECONDS = 60
-- The ones who get it soonest first.
local RANKS: { [string]: number } = table.freeze({ Lobby = 1, Match = 2, Online = 3, Offline = 4 })

local GiftFriends = {}

local last: { Types.TGiftPlayer }? = nil
local lastAt = -math.huge

-- The ids of the friends who have played, in Roblox's order; nil when it would not answer.
local function whoPlayed(): { number }?
	local ok, ids = pcall(function()
		return (LocalPlayer :: any):GetFriendsWhoPlayedAsync()
	end)
	return if ok and type(ids) == "table" then ids else nil
end

-- Adds the friends of `ids` not online to `list`, up to MOST: only those Roblox names. False when it would not answer.
local function addOffline(list: { Types.TGiftPlayer }, ids: { number }, isIn: { [number]: boolean }): boolean
	local unnamed = {}
	for _, userId in ids do
		if #list + #unnamed >= MOST then break end
		if type(userId) == "number" and not isIn[userId] then table.insert(unnamed, userId) end
	end
	if #unnamed == 0 then return true end
	local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, unnamed)
	if not ok or type(infos) ~= "table" then return false end
	for _, info in infos do
		table.insert(
			list,
			{ UserId = info.Id, Name = info.Username, DisplayName = info.DisplayName, Where = "Offline" }
		)
	end

	return true
end

-- The friends who have played, those in the game now first; nil when Roblox answered nothing. Those in this server are
-- among them.
function GiftFriends.Read(): { Types.TGiftPlayer }?
	if last and os.clock() - lastAt < FRESH_SECONDS then return last end
	local ids, online = whoPlayed(), Friends.Read()
	if not ids and not online then return nil end

	local hasPlayed: { [number]: boolean } = {}
	for _, userId in ids or {} do
		hasPlayed[userId] = true
	end
	local list: { Types.TGiftPlayer } = {}
	local isIn: { [number]: boolean } = {}
	for _, friend in online or {} do
		if #list >= MOST then break end
		-- One in the game now has played it, whatever the other list says.
		if friend.Where == "Online" and not hasPlayed[friend.UserId] then continue end
		isIn[friend.UserId] = true
		table.insert(list, {
			UserId = friend.UserId,
			Name = friend.Name,
			DisplayName = friend.DisplayName,
			Where = friend.Where,
		})
	end
	local isNamed = addOffline(list, ids or {}, isIn)
	table.sort(list, function(a, b)
		if a.Where ~= b.Where then return RANKS[a.Where] < RANKS[b.Where] end
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
	-- One with a part missing is shown, and asked for again by the next list opened.
	if ids and online and isNamed then
		last = list
		lastAt = os.clock()
	end

	return list
end

return GiftFriends
