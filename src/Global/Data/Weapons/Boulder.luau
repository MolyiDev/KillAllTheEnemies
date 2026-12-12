local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Boulder,
	Name = "Boulder",
	Enabled = true,
	ModelName = "Boulder",
	Icon = EIcons.WeaponBoulder,
	Rarity = "Mythic",
	Tier = 3,
	-- Its worth in the tier's order, beside the Electric Guitar's: the Gargoyle bundle is the only way to get it
	-- (PlanEquipment.md section 6).
	Price = 14500,
	Bundle = "Gargoyle",
	Kinds = { "Blast" },
	-- A rock formed over the palm and thrown down the aim, every throw's bigger up to the 8th (BoulderCore.STAGES:
	-- its blow, reach, width and speed times these): it goes through its first few bodies and bursts in the next into
	-- little rocks, the body it burst in taking its blow, the rest within its reach GunsCore's SPLASH_SHARE of it.
	-- Balance.md section 3 (2026-12-07): every press timed 4.72, between the Electric Guitar's 4.71 and the Minigun's
	-- 4.75; on the plain rhythm (a held trigger) 4.27. A slow rock that hits hard (the user's: its forming slower and
	-- smoother, its blow bigger to pay for it; a timed rock finishes before it flies): at a throw a second it was 220 and
	-- 12 studs.
	Damage = 430,
	Spell = "Boulder",
	FireInterval = 1.6,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 140,
	Pierce = 0,
	HitRadius = 1.1,
	SplashRadius = 17.6,
	Knockback = 4,
	ProjectileSpeed = 100,
	-- The 8th throw's rock at its file's size, with its crystals and debris (make_boulder.py's bake_spec): the model
	-- keeps its own size.
	Length = 4.15887,
	IsPixelArt = true,
	Hold = "Rock",
	-- Its pictures stand it up, its top up (its model lies with its top at -X), its skull to the front.
	PictureView = { YawDeg = -25, PitchDeg = 12, RollDeg = 90 },
	-- Its Muzzle is the rock's heart, under the middle of its box (its crystals and debris hang below it), so
	-- GunsCore.FindAxes alone takes the rock's bottom for its front.
	IsFlipped = true,
	-- The heart, on both (BlockyPack/bake.py): BoulderController puts the rock over the open palm itself.
	Hands = { Right = Vector2.new(0.645, 0.499), Left = Vector2.new(0.645, 0.499) },
	Barrel = 0.5,
	HasCasing = false,
	-- A heave nudges the view; its burst shakes it by how near it is (BoulderController).
	RecoilDeg = 0.8,
	Shake = 0,
}

return table.freeze(data)
