-- Each kill of his own heals the killer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TUpgrade = {
	Id = EUpgradesIds.Lifesteal,
	Name = "Lifesteal",
	Enabled = true,
	Icon = EIcons.UpgradeLifesteal,
	-- A Common card heals 1 a kill: at 5 (Value 2) one card kept a player who never moves from going down at all over 45
	-- waves (Balance.md section 9). The potions were measured at 2 (section 19).
	Value = 0.4,
	PotionValue = 2,
	MaxLevel = 2,
	Description = "Every kill heals {n} health",
	PercentScale = 1,
}

return table.freeze(data)
