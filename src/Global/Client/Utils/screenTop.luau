-- How far down the match's HUD reaches in the middle of the screen's top (the wave plate, the boss's bar, an event's
-- panel, a banner, the last enemies' count), for what stands there in a ScreenGui of its own in both places (the admin
-- banner) or in the world under it (clearWords): HudController says it, and in the lobby its notice (TopNotice: the Gems
-- counter's row, the AFK world's panel, the notice).
-- Required by the StarterPlayer path everywhere: each path is a copy of its own.
local screenTop = {}

local follow: (() -> number)? = nil
local followReach: (() -> number)? = nil

-- `bottom` answers the lowest edge now, in screen px from the top, and `reach` how far it goes either side of the
-- screen's middle (only the match's words in the world ask it), off vide sources.
function screenTop.Follow(bottom: () -> number, reach: (() -> number)?)
	follow, followReach = bottom, reach
end

-- That edge now, 0 with nothing there. Reactive: read in a vide derive, it runs again as the HUD's pieces move.
function screenTop.Bottom(): number
	return if follow then follow() else 0
end

-- How far what stands there goes either side of the screen's middle, in screen px.
function screenTop.Reach(): number
	return if followReach then followReach() else 0
end

return screenTop
