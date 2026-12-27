local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The prize of GOOBER's lesson on equipment (EquipmentCore.LESSON_PRIZE), given by nothing else.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.GooberHead,
	Name = "GOOBER's Head",
	Enabled = true,
	Place = "Head",
	Rarity = "Epic",
	Description = "GOOBER's own TV of a head, with your face on its screen. The antennas wobble as you run.",
	ModelName = "GooberHead",
	Material = "Metal",
	Icon = EIcons.LookGooberHead,
	Colors = { "Suit", "Shell", "Gold", "Light" },
	-- goober_head.py's LIFT: the middle of a face to the middle of the screen.
	HeadLift = 0.21875,
}

return table.freeze(data)
