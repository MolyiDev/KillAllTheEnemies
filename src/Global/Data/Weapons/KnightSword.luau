local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.KnightSword,
	Name = "Knight Sword",
	Enabled = true,
	ModelName = "KnightSword",
	Icon = EIcons.WeaponKnightSword,
	Rarity = "Uncommon",
	Tier = 1,
	Price = 1000,
	Achievement = "Exterminator",
	Kinds = { "Melee" },
	-- Every swing cuts the whole front (MeleeCore), left then right: a few bodies at a time as they close in, so its worth
	-- is its arc and not its damage (Balance.md section 3). Two cuts a wave 1 Basic (33). Over the Revolver, which the
	-- tutorial gives everybody: what is won is never worse than what is held.
	Damage = 26,
	Spell = "Swing",
	Swing = { Shape = "Arc", Reach = 7.5, Width = 60, HitAfter = 0.2 },
	FireInterval = 0.6,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the swing's reach and its grace (MeleeCore).
	Range = 9,
	Pierce = 0,
	Knockback = 1.5,
	HitRadius = 0.5,
	Length = 6,
	IsPixelArt = true,
	Hold = "Swing",
	-- Diagonal in its pictures, the head up.
	PictureTiltDeg = 35,
	Hands = { Right = Vector2.new(0.117, 0.5), Left = Vector2.new(0.117, 0.5) },
	Barrel = 0.5,
	HasCasing = false,
	-- A swing's own kick and what it hits jolt the view (MeleeController), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
