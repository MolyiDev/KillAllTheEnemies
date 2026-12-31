local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Scythe,
	Name = "Scythe",
	Enabled = true,
	ModelName = "Scythe",
	Icon = EIcons.WeaponScythe,
	Rarity = "Mythic",
	Tier = 4,
	-- Never bought: on the calendar from the first day, given on its last (the daily rewards).
	Price = 26500,
	IsDailyPrize = true,
	Kinds = { "Melee" },
	-- One sweep on every body round the front, its crescent flying on over the rows behind (MeleeRules/Scythe): what it leaves under a fifth of its health is reaped, and
	-- six sweeps that fed the blade are paid back by the Harvest, 2.2 of it all the way round.
	Damage = 540,
	Spell = "Special",
	FireInterval = 0.72,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: as the rule's (MeleeRules/Scythe, LOOK).
	Range = 22,
	Pierce = 0,
	Knockback = 2.5,
	HitRadius = 0.5,
	-- Along its shaft, spike to spike: the built gun's box.
	Length = 7.8,
	IsPixelArt = true,
	Hold = "Special",
	-- Diagonal in its pictures, the head up and the blade over the top, as day 28's picture has it (its reveal lays one over the other).
	PictureView = { YawDeg = 0, PitchDeg = 0, RollDeg = 180 },
	PictureTiltDeg = 35,
	Hands = { Right = Vector2.new(0.555, 0.949), Left = Vector2.new(0.300, 0.949) },
	Barrel = 0.949,
	HasCasing = false,
	-- A sweep's own kick and what it hits jolt the view, not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
