local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The whole index's prize, given with the achievement Curator (AchievementsCore) and never sold. Not in the STYLE PASS: its
-- toys are the game's own things in their own colours.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.CollectorAura,
	Name = "Collector Aura",
	Enabled = true,
	Place = "Aura",
	Rarity = "Mythic",
	Description = "A toy from every page of the index hops along with you, a tiny T-Rex in the lead. In a fight they all climb on and ride. Only a player who has found everything in the index wears it.",
	Aura = "Collector",
	Picture = EIcons.AuraCollector,
	ForDoing = "FIND EVERYTHING IN THE INDEX",
}

return table.freeze(data)
