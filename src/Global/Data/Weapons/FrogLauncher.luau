local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.FrogLauncher,
	Name = "Frog Launcher",
	Enabled = true,
	ModelName = "FrogLauncher",
	Icon = EIcons.WeaponFrogLauncher,
	Rarity = "Mythic",
	Tier = 2,
	-- Its worth in the tier's order, over the Dice Cup, its Gems twin: the Mandrake bundle is the only way to it.
	Price = 5000,
	Bundle = "BogMonster",
	-- Each landing squashes and splashes: a blast's.
	Kinds = { "Blast" },
	-- Every shot its toad leaps onto the body near the crosshair whose splash reaches the most (AreaAimCore), squashes
	-- it for Damage and splashes FrogCore SPLASH_SHARE of it round it, then hops on from body to body, four landings in
	-- all; every 6th shot the giant bullfrog (FrogCore). Balance.md section 3: scored level with the Dice Cup.
	Damage = 15,
	Spell = "Frog",
	FireInterval = 0.7,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far its first leap reaches (flat from its holder), and how far the aim assist looks for a body.
	Range = 60,
	Pierce = 0,
	HitRadius = 0.6,
	-- A landing's splash (FrogCore.Splash): also what the smart aim weighs a spot by.
	SplashRadius = 5,
	-- A survivor of a splash is shoved this far out of it at its middle (FrogCore.Shove); the bullfrog's more.
	Knockback = 2.5,
	Length = 4.4,
	IsPixelArt = true,
	Hold = "Frog",
	-- The right on the rear grip with the thorn trigger, the left on the front one (BlockyPack/bake.py,
	-- make_froglauncher.py's `grips`). The barrel is the line through the toad's middle.
	Hands = { Right = Vector2.new(0.342, 0.234), Left = Vector2.new(0.64, 0.235) },
	Barrel = 0.768,
	-- The toad is what leaves: nothing is thrown out.
	HasCasing = false,
	RecoilDeg = 3,
	PoseKick = 2.5,
	Shake = 1.1,
}

return table.freeze(data)
