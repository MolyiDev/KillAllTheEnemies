local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.HarpoonGun,
	Name = "Harpoon Gun",
	Enabled = true,
	ModelName = "HarpoonGun",
	Icon = EIcons.WeaponHarpoonGun,
	Rarity = "Epic",
	Tier = 4,
	-- Between the Rocket Launcher's 16,000 and the Laser Cannon's 21,000, as its score is between theirs. Also in the
	-- Arsenal Bundle, and on Gems as the bundle's other guns are.
	Price = 18500,
	IsBlackMarket = true,
	-- The harpoon is a bolt; its slam a blast.
	Kinds = { "Bullet", "Blast" },
	-- Balance.md section 3 (2026-12-06): 6.44 between the Rocket Launcher's 6.42 and the Laser Cannon's 6.48, 579 a
	-- second into a boss. Every body on the line takes Damage as the harpoon reaches it; its worth is the slam's reach and
	-- how soon the harpoon is home (one is out at a time: HarpoonCore.HomeAfter, about half a second at 25 studs), so the
	-- slam is small on its own and grows with the pile (PerBody), which the tool's crowds rarely carry far but a tier 4
	-- crowd does. FireInterval is only the least between two shots: the harpoon coming home is what holds the next.
	Damage = 130,
	FireInterval = 0.35,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the harpoon flies when nothing stops it.
	Range = 60,
	Pierce = 0,
	-- How far off its line it takes a body.
	HitRadius = 1.6,
	-- The slam's shove at its middle (HarpoonCore.Shove).
	Knockback = 7,
	Spell = "Harpoon",
	Harpoon = {
		Speed = 220,
		Most = 8,
		Slam = 1,
		PerBody = 0.5,
		Radius = 11,
		RadiusPerBody = 1,
	},
	Length = 6,
	IsPixelArt = true,
	Hold = "Rifle",
	-- The right on the trigger grip, the left under the tank (BlockyPack/bake.py, make_harpoongun.py's `hands`).
	Hands = { Right = Vector2.new(0.225, 0.371), Left = Vector2.new(0.443, 0.33) },
	Barrel = 0.721,
	-- The harpoon is what leaves, on its line: nothing is thrown out.
	HasCasing = false,
	RecoilDeg = 3,
	PoseKick = 2.4,
	Shake = 1.4,
}

return table.freeze(data)
