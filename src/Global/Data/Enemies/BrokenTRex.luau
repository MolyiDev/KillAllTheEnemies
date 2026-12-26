local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)
local TRex = require(script.Parent.TRex)

-- The wreck the Cannon left of him (PlanMissions.md, "The T-Rex's story"): Rescue Bravo's boss, today's T-Rex in every
-- number, move and clip, in a broken body, with an entrance and an ending of his own. He gets away: he may come again.
local kit = table.clone(TRex.Boss :: TData.TEnemyBoss)
kit.Title = "BROKEN T-REX"
kit.Subtitle = "THE FALLEN TYRANT"
kit.Icon = EIcons.BrokenTRex
kit.EntranceScene = EStoryScenes.BrokenEntrance
kit.EndingScene = EStoryScenes.BrokenEnding
kit.Rebuild = nil

local data: TData.TEnemy = table.clone(TRex)
data.Id = EEnemiesIds.BrokenTRex
data.VersionOf = EEnemiesIds.TRex
data.Name = "Broken T-Rex"
data.Description = "What the Cannon left of the ancient king. It still bites, charges and dives underground."
data.ModelName = "BrokenTRex"
data.IndexIcon = EIcons.EnemyBrokenTRex
data.IndexSilhouette = EIcons.EnemyBrokenTRexSilhouette
data.Boss = table.freeze(kit)

return table.freeze(data)
