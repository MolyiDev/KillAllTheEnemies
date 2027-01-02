local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Fireball,
	Name = "Fireball",
	Enabled = true,
	ModelName = "Fireball",
	Icon = EIcons.WeaponFireball,
	Rarity = "Epic",
	Tier = 1,
	Price = 1500,
	IsBlackMarket = true,
	Kinds = { "Fire", "Blast" },
	-- Placed by Balance.md section 3. What the body it bursts in takes, the rest within SplashRadius GunsCore's
	-- SPLASH_SHARE of it. Its worth is the burst's width.
	Damage = 36,
	Spell = "Fireball",
	FireInterval = 0.8,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 200,
	Pierce = 0,
	HitRadius = 0.7,
	SplashRadius = 6.25,
	Knockback = 2.5,
	-- Slow enough to watch it go, its flames streaming back: a crowd 40 studs off in 0.33 s after its release.
	ProjectileSpeed = 120,
	Length = 2.65,
	IsPixelArt = true,
	-- Its pictures stand it up, its main flame on top (its model lies along X with the flame at -X), turned to show a
	-- skull and the licks round the corners, from a little above. A negative yaw faces it right, as every gun does.
	PictureView = { YawDeg = -30, PitchDeg = 12, RollDeg = 90 },
	Hold = "Cast",
	-- Its Muzzle is the ball's middle, under the middle of its box (the main flame and the embers stand tall over it),
	-- so GunsCore.FindAxes alone takes the ball's bottom for its front and the ball was held upside down.
	IsFlipped = true,
	-- Both on the palm under the ball (BlockyPack/bake.py): it floats over one open hand, posed by fireballMotion.
	Hands = { Right = Vector2.new(-0.038, 0.5), Left = Vector2.new(-0.038, 0.5) },
	Barrel = 0.5,
	-- A push nudges the view; its burst shakes it by how near it is (FireballController).
	RecoilDeg = 0.6,
	Shake = 0,
}

return table.freeze(data)
