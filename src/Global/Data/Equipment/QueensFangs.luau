local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Brood set (EquipmentCore.SETS): the Spider Queen's jawbone under the wearer's mouth, hinged on the sides of the
-- head, her chelicerae and steel fangs under it. Every hit of every weapon poisons (TricksCore.TRICKS.Bite.POISON).
local POISON: TData.TDebuffMark = { Debuff = "Poison", Strength = 0.002 }
local KINDS: { TData.TDamageKind } =
	{ "Bullet", "Blast", "Fire", "Poison", "Lightning", "Sound", "Melee", "Beam", "Arcane", "Ice" }
local marks: { TData.TEquipmentMark } = {}
for _, kind in KINDS do
	table.insert(marks, { Kind = kind, Debuff = POISON })
end

local data: TData.TEquipment = {
	Id = EEquipmentIds.QueensFangs,
	Name = "Queen's Fangs",
	Enabled = true,
	Slot = "Head",
	Rarity = "Legendary",
	Description = "Her jaw still bites. Everything you hit is poisoned, and her legs bring you the fallen to eat.",
	Stats = { { Stat = "PoisonDamage", Value = 0.15 } },
	Marks = marks,
	Trick = "Bite",
	ModelName = "QueensFangs",
	Material = "Bone",
	Icon = EIcons.LookQueensFangs,
	Colors = { "Bone", "Strap", "Fangs" },
	Glow = "Fangs",
	Drop = { Enemy = EEnemiesIds.SpiderQueen, Chance = 0.03 },
	Set = "Brood",
}

return table.freeze(data)
