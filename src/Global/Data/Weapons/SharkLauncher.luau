local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.SharkLauncher,
	Name = "Shark Launcher",
	Enabled = true,
	ModelName = "SharkLauncher",
	Icon = EIcons.WeaponSharkLauncher,
	Rarity = "Mythic",
	Tier = 4,
	-- Its worth in the tier's order, the top of it: the store's exclusive (PlanWeapons.md section 5), its bundle the only
	-- way to get it.
	Price = 30000,
	Bundle = "Shark",
	-- The dive bursts on the floor; what it bites on its way is a blade's (its part takes Melee damage: PartScale).
	Kinds = { "Blast", "Melee" },
	-- Every shot a shark flies out level, biting every body it flies through, and dives into the ground where the
	-- crosshair's bite does most (AreaAimCore), biting everything round it (SharkCore); every 6th shot the giant shark.
	-- Balance.md section 3 (2026-12-07): the top of tier 4 over the Skull Staff's 6.69. Its worth is the dive's reach
	-- (11 studs where 9 scored 6.0) and how soon it dives in; what it bites on its way is about a twentieth of its score.
	Damage = 260,
	Spell = "Shark",
	FireInterval = 0.5,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far out it dives in at most (flat from its holder), and how far the aim assist looks for a body.
	Range = 90,
	Pierce = 0,
	HitRadius = 0.5,
	-- The bite's reach (SharkCore.Bite): also what the smart aim weighs a spot by.
	SplashRadius = 11,
	-- A survivor of the bite is tossed out of it this far at its middle (SharkCore.Shove).
	Knockback = 8,
	Shark = {
		Speed = 115,
		PassShare = 0.3,
	},
	-- Bigger than the pack's pixel: 0.27 studs a unit (make_sharklauncher.py's LENGTH_STUDS), a showpiece.
	Length = 8.4,
	IsPixelArt = true,
	Hold = "Shark",
	-- The right on the rear grip with the trigger, the left on the front one (BlockyPack/bake.py, make_sharklauncher.py's
	-- `grips`). The barrel is the line through the open mouth.
	Hands = { Right = Vector2.new(0.358, 0.202), Left = Vector2.new(0.565, 0.203) },
	Barrel = 0.62,
	-- The shark is what leaves: nothing is thrown out.
	HasCasing = false,
	RecoilDeg = 4,
	PoseKick = 3,
	Shake = 1.8,
}

return table.freeze(data)
