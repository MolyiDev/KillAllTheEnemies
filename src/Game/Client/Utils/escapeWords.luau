-- What going home by the pod is called where a run goes on past wave 20 (DeepCore): an ESCAPE, every twentieth wave counted down
-- to on the HUD's plate. Everywhere else it is EXTRACT, as before. Set once a run's map is known (DeepController), so the
-- screens that say it, and their stories, ask no controller. The choice's own names (RestCore.EChoices, analytics, saves) stay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)

local escapeWords = { IsOn = false }

-- The wave the next pods come after, for `round`: nil where none is counted to.
function escapeWords.GoalOf(round: number): number?
	if not escapeWords.IsOn or round <= 0 then return nil end
	return math.ceil(round / DeepCore.STAGE_WAVES) * DeepCore.STAGE_WAVES
end

-- The HUD plate's words in wave `round`, in the player's language.
function escapeWords.Wave(round: number): string
	local goal = escapeWords.GoalOf(round)
	if not goal then return Translate.F("WAVE {wave}", { wave = round }) end
	return Translate.F("WAVE {wave}/{total}", { wave = round, total = goal })
end

-- The choice, and what it was once done: source words.
function escapeWords.Leave(): string
	return if escapeWords.IsOn then Translate.Mark("ESCAPE") else Translate.Mark("EXTRACT")
end

function escapeWords.Left(): string
	return if escapeWords.IsOn then Translate.Mark("ESCAPED") else Translate.Mark("EXTRACTED")
end

-- What it adds to the run's Gems (`percent`), in the player's language.
function escapeWords.Bonus(percent: number): string
	if escapeWords.IsOn then return Translate.F("ESCAPE BONUS  +{bonus}%", { bonus = percent }) end
	return Translate.F("EXTRACTION BONUS  +{bonus}%", { bonus = percent })
end

return escapeWords
