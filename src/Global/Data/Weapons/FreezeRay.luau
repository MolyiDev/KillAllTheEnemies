local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.FreezeRay,
	Name = "Freeze Ray",
	-- Out until Christmas (the user's, 2026-12-09): the console's `gun` still hands it out.
	Enabled = false,
	ModelName = "FreezeRay",
	Icon = EIcons.WeaponFreezeRay,
	Rarity = "Epic",
	Tier = 3,
	-- The Poison Flask's place on Gems since the flask went to the Witch: tier 3's Epic, its price.
	Price = 10000,
	IsBlackMarket = true,
	Kinds = { "Ice" },
	-- Balance.md section 3 (2026-12-07): 4.62 between the Grenade Launcher's 4.52 and the Lightning Staff's 4.65, in the
	-- Poison Flask's band (4.60), 253 a second into a boss. A charged ray a second: its worth is the crowd on its line,
	-- the chill a little more (4.45 with no mark). A ray every 0.25 s through one body scored the same (4.62) and read
	-- as a stream of bolts, not a ray (the user, 2026-12-07).
	Damage = 230,
	FireInterval = 1,
	-- Each shot charges this long before it fires (WeaponController, freezeFx): held, a ray a second.
	Charge = 0.7,
	Pellets = 1,
	SpreadDeg = 0.3,
	Range = 200,
	-- A thick ray: everything on its line, as far as eight bodies deep, chilled.
	Pierce = 8,
	HitRadius = 2,
	-- Each ray chills the bodies it goes through half the way (DebuffsCore: slower the more); the second freezes them
	-- through, brittle for a moment, and one killed then shatters into the bodies round it.
	Marks = { { Debuff = "Chill", Strength = 0.5 } },
	Length = 4,
	IsPixelArt = true,
	Hold = "Rifle",
	-- The right on the trigger grip, the left under the rail ahead of the glass (BlockyPack/bake.py, make_freezeray.py's
	-- `grips`).
	Hands = { Right = Vector2.new(0.309, 0.393), Left = Vector2.new(0.608, 0.527) },
	Barrel = 0.764,
	-- A ray leaves, nothing is thrown out.
	HasCasing = false,
	-- Sounds.Guns (Assets/sounds/Review/FreezeRay): the boom. The charge, the fizzle and the ray's freeze, thaw,
	-- shatter and shards are freezeSounds', on freezeFx's hooks.
	Sound = "FreezeRay",
	RecoilDeg = 4,
	PoseKick = 2.8,
	Shake = 1.8,
}

return table.freeze(data)
