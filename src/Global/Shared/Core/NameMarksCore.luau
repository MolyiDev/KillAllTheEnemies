--!strict
-- The marks some players wear beside their name, as VIP's: the owners' and the YouTubers'. Who wears one is their role in
-- the game's group, so giving somebody the role on Roblox is all it takes. Only looks: nothing is given or allowed by it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local NameMarksCore = {}

export type TMark = {
	Icon: string,
	-- Before their name in chat, which draws no pictures, and its colour there (rich text).
	Word: string,
	Color: string,
}

-- One of GroupService:GetRolesInGroupAsync's Roles.
export type TRole = { Id: number, Name: string, Rank: number }

NameMarksCore.GROUP_ID = 34796361
-- The Admin role's rank: it and everything over it is an owner here.
local OWNER_RANK = 254

NameMarksCore.OWNER = table.freeze({ Icon = EIcons.MarkOwner, Word = "OWNER", Color = "#FF4D55" }) :: TMark
NameMarksCore.YOUTUBER = table.freeze({ Icon = EIcons.MarkYouTuber, Word = "YOUTUBER", Color = "#FF7A6E" }) :: TMark

-- The mark of somebody with these roles in the group, nil for none; an owner who is a YouTuber too wears the owner's. The
-- YouTubers' role is known by its name, however it is written (YouTuber, Youtubers, YOU TUBER).
function NameMarksCore.OfRoles(roles: { TRole }): TMark?
	local isYouTuber = false
	for _, role in roles do
		if role.Rank >= OWNER_RANK then return NameMarksCore.OWNER end
		local name = string.gsub(string.lower(role.Name), "%A", "")
		if name == "youtuber" or name == "youtubers" then isYouTuber = true end
	end

	return if isYouTuber then NameMarksCore.YOUTUBER else nil
end

return NameMarksCore
