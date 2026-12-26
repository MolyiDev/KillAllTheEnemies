-- Whether this run keeps nothing in anybody's profile but its kills in the index (the tutorial: TutorialService.SetOn
-- writes `IsOn`). Its run Gold is paid as in any run, but no Gems, XP, shards, equipment, records, orders, feats or
-- leaderboard kills come of it: every system that saves something a run earned asks here first, and gathers nothing
-- while it is on. The index's kills are IndexService's, written once the tutorial is behind the player, as is the word of
-- the run the lobby shows them (MatchService's saveTutorial).
local unsavedRun = {}

unsavedRun.IsOn = false

return unsavedRun
