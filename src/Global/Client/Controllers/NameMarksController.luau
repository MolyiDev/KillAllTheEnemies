-- Who wears an owner's or a YouTuber's mark (NameMarksCore): each client asks Roblox for the group's roles of everybody in
-- the server, once, as they come in. The lobby's player list and head tags draw its icon, and VipController, which owns
-- the chat's one callback, its word.
local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NameMarksCore = require(ReplicatedStorage.GlobalShared.Core.NameMarksCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local NameMarksController = {}

-- Asked again this many times, this long after each time Roblox does not answer (longer each time).
local TRIES = 4
local RETRY_SECONDS = 5

local worn = vide.source({} :: { [number]: NameMarksCore.TMark })

-- The mark the player with `userId` wears, nil for none. Reads a vide source, so a view that calls it follows it.
function NameMarksController.Of(userId: number): NameMarksCore.TMark?
	return worn()[userId]
end

local function set(userId: number, mark: NameMarksCore.TMark?)
	local current = vide.untrack(worn)
	if current[userId] == mark then return end
	local changed = table.clone(current)
	changed[userId] = mark
	worn(changed)
end

NameMarksController.OnPlayerConnected = function(player: Player)
	local userId = player.UserId
	-- A Studio test's made-up players have no groups.
	if userId <= 0 then return end
	task.spawn(function()
		for try = 1, TRIES do
			local isAnswered, found =
				pcall((GroupService :: any).GetRolesInGroupAsync, GroupService, userId, NameMarksCore.GROUP_ID)
			-- They may have left while Roblox was asked.
			if not player.Parent then return end
			if isAnswered then
				set(userId, NameMarksCore.OfRoles(found.Roles))
				return
			end
			task.wait(RETRY_SECONDS * try)
		end
	end)
end :: TPlayerEvents.OnPlayerConnected

NameMarksController.OnPlayerDisconnected = function(player: Player)
	set(player.UserId, nil)
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(NameMarksController)
