-- How often Roblox's Reset button may stand a body again (Characters.Restart), on both sides: the client sends no press
-- for COOLDOWN_SECONDS after one it sent, each place's CharacterService refuses one sooner. Real time
-- (os.clock): a wait on a button, as an input's repeat is, and the lobby has no match clock.
local characterRestart = {}

characterRestart.COOLDOWN_SECONDS = 10
-- The server's stamp is when a press arrived, later than the client's by the ping: a press the client lets through as
-- its cooldown ends is let through this much early.
local SLACK_SECONDS = 1

-- Whether a restart made at `restartedAt` (os.clock, nil for none yet) still holds the next one back, on the server.
function characterRestart.IsCooling(restartedAt: number?): boolean
	if not restartedAt then return false end
	return os.clock() - restartedAt < characterRestart.COOLDOWN_SECONDS - SLACK_SECONDS
end

return characterRestart
