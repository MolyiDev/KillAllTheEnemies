-- An achievement's word a story scene has just landed on screen itself (StoryScenesController writes it), so that its
-- notice does not say it again (HudController/AchievementToast). A leaf of its own: the HUD's stories mount the toast
-- without any controller.
local saidWords = {}

-- How long after the scene a notice still counts as about it.
local SECONDS = 25

local saidName: string? = nil
local saidAt = -math.huge

-- The word of the achievement `name` has been seen; nil takes back the last.
function saidWords.Say(name: string?)
	saidName, saidAt = name, os.clock()
end

function saidWords.IsLately(name: string): boolean
	return saidName == name and os.clock() - saidAt < SECONDS
end

return saidWords
