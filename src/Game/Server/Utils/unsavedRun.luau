-- Whether this run keeps nothing in anybody's profile (the tutorial: TutorialService.SetOn writes `IsOn`). Its run Gold
-- is paid as in any run, but no Gems, XP, shards, equipment, records, index entries, orders, feats or leaderboard kills
-- come of it: every system that saves something a run earned asks here first, and gathers nothing while it is on.
local unsavedRun = {}

unsavedRun.IsOn = false

return unsavedRun
