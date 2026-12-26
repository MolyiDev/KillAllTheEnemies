-- Spawns a player as their own avatar (fitBody), R6 as the place's avatar type says.
-- Yields on the web.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local fitBody = require(ReplicatedStorage.GlobalShared.Utils.Functions.fitBody)

-- The test universe's own avatar setting is R15, and the game is made of R6 bodies: there the rig is asked for by hand.
-- Rules on a description do not pick the rig (measured), so the body comes first and its description goes on after.
local R6_RULES = { AvatarRules = { AvatarBodyRules = { AvatarType = Enum.GameAvatarType.R6 } } }

local function loadInTest(player: Player, description: HumanoidDescription?)
	player:LoadCharacterWithAvatarRulesAsync(R6_RULES)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid and description then humanoid:ApplyDescriptionAsync(description) end
end

return function(player: Player)
	-- Loading from the description dresses the body before it appears; a plain load shows the default body first and
	-- adds the avatar's pieces a moment later. Studio's test players have no account, so nothing to fetch.
	local fetched, description = false, nil
	if player.UserId > 0 then
		fetched, description = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, player.UserId)
	end
	if fetched then fitBody(description) end
	if not player.Parent then return end

	if EPlaceIds.IsTest then return loadInTest(player, if fetched then description else nil) end
	if fetched then
		player:LoadCharacterWithHumanoidDescriptionAsync(description)
	else
		player:LoadCharacterAsync()
	end
end
