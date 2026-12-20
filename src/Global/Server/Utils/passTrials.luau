-- The passes each player is trying for this session (Roblox's free trials, ShopCore.TRIALS), as ShopService last heard
-- from Roblox: never saved, so a trial's end is a server that never heard it. A leaf so EquipmentService can read it
-- without requiring ShopService, which requires it.
local passTrials = {}

local trying: { [Player]: { [string]: boolean } } = {}

function passTrials.Has(player: Player, name: string): boolean
	local names = trying[player]
	return names ~= nil and names[name] == true
end

-- Sets whether `player` is trying pass `name`; true when that changed it.
function passTrials.Set(player: Player, name: string, isTrying: boolean): boolean
	if passTrials.Has(player, name) == isTrying then return false end
	local names = trying[player]
	if not names then
		names = {}
		trying[player] = names
	end
	names[name] = isTrying
	return true
end

function passTrials.Forget(player: Player)
	trying[player] = nil
end

return passTrials
