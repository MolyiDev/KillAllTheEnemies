-- The usernames of a board's players, kept for the server's life: one web call for the ones not seen yet (UserService
-- takes 200 at a time), the username rather than the display name, as the squad's are shown. Yields.
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")

local Names = {}

local known: { [number]: string } = {}

-- The usernames of `userIds`, in their order. One the web did not answer for is "Player" this time and asked again.
function Names.Of(userIds: { number }): { string }
	local unknown = {}
	for _, userId in userIds do
		if not known[userId] and userId > 0 then table.insert(unknown, userId) end
	end

	if #unknown > 0 then
		local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, unknown)
		if ok then
			for _, info in infos do
				known[info.Id] = info.Username
			end
		end
	end

	local names = table.create(#userIds)
	for index, userId in userIds do
		local player = if known[userId] then nil else Players:GetPlayerByUserId(userId)
		names[index] = known[userId] or (if player then player.Name else "Player")
	end

	return names
end

return Names
