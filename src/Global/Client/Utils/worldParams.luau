-- What a weapon's blow, floor and bricks are looked for in (sightCast's and floorMap's `params`): nil, the arena, in a match;
-- the lobby's world in the lobby, which has no arena (its range's floor and walls).
local Workspace = game:GetService("Workspace")

local lobbyParams: RaycastParams? = nil

local function worldParams(): RaycastParams?
	if Workspace:FindFirstChild("Arena") then return nil end
	if lobbyParams then return lobbyParams end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	lobbyParams = params
	return params
end

return worldParams
