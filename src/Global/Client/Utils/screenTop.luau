-- How far down the match's HUD reaches in the middle of the screen's top (the wave plate, the boss's bar, an event's
-- panel, a banner, the last enemies' count), for what stands there in a ScreenGui of its own in both places (the admin
-- banner): HudController says it, and in the lobby nobody does.
-- Required by the StarterPlayer path everywhere: each path is a copy of its own.
local screenTop = {}

local follow: (() -> number)? = nil

-- `bottom` answers the lowest edge now, in screen px from the top, off vide sources.
function screenTop.Follow(bottom: () -> number)
	follow = bottom
end

-- That edge now, 0 with nothing there. Reactive: read in a vide derive, it runs again as the HUD's pieces move.
function screenTop.Bottom(): number
	return if follow then follow() else 0
end

return screenTop
