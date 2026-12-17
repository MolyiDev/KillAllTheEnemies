local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Whip,
	Name = "Whip",
	Enabled = true,
	ModelName = "Whip",
	Icon = EIcons.WeaponWhip,
	Rarity = "Epic",
	Tier = 2,
	Price = 3800,
	IsBlackMarket = true,
	Kinds = { "Melee" },
	-- Every shot is one crack down the aim (WhipCore): what its cracker breaks on takes Damage and is shoved on along
	-- the lash by Knockback, what the lash only crosses on its way out takes WhipCore's LINE_SHARE of it.
	Damage = 116,
	Spell = "Crack",
	FireInterval = 0.45,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the blow's reach and its grace (WhipCore: REACH times
	-- STRIKE, plus GRACE).
	Range = 28.1,
	Pierce = 0,
	HitRadius = 0.5,
	Knockback = 3,
	Length = 3.4,
	IsPixelArt = true,
	Hold = "Whip",
	-- Diagonal in its pictures, the coil hanging under the handle.
	PictureTiltDeg = 25,
	-- Both on the handle against the collar (BlockyPack/bake.py): held in one hand, posed by whipMotion.
	Hands = { Right = Vector2.new(0.489, 0.807), Left = Vector2.new(0.489, 0.807) },
	Barrel = 0.807,
	HasCasing = false,
	-- A crack jolts the view a little; its sweet spot shakes it by what it catches (WhipController).
	RecoilDeg = 0.4,
	Shake = 0,
}

return table.freeze(data)
