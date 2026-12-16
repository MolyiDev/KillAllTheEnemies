-- Whether a player can see the game yet. A mobile join may be covered by one of Roblox's pre-roll ads: the Player is
-- here and the client runs behind it, so neither PlayerAdded nor a loaded client means anybody is watching.
-- Player.Presence does: the server sets it, it replicates, and it goes from Loading to Connected once a join, as the
-- game has loaded and any ad is over.

-- Past this a player counts as here whatever Presence says: a device that never reports holds it at Loading for
-- minutes, and a squad waits on this. LoadingScreen.client's READY_CAP_SECONDS outlasts it, as the squad's screens wait
-- for the last of them.
local CAP_SECONDS = 45

local playerPresence = {}

function playerPresence.IsHere(player: Player): boolean
	return player.Presence ~= Enum.PlayerPresence.Loading
end

-- Yields until `player` can see the game, CAP_SECONDS at most. They may have left meanwhile: check their Parent.
function playerPresence.WaitAsync(player: Player)
	local waited = 0
	while player.Parent and not playerPresence.IsHere(player) and waited < CAP_SECONDS do
		waited += task.wait()
	end
end

return playerPresence
