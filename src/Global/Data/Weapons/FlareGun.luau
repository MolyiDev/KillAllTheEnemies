local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.FlareGun,
	Name = "Flare Gun",
	Enabled = true,
	ModelName = "FlareGun",
	Icon = EIcons.WeaponFlareGun,
	Rarity = "Epic",
	Tier = 1,
	-- Free to Roblox Plus members (PlanWeapons.md section 3): its Price is only its worth and its levels' costs, between
	-- the Fireball's and the Hand Crossbow's as its score is.
	IsPlus = true,
	Price = 1600,
	Kinds = { "Fire" },
	-- Balance.md section 3 (2026-12-06, moved to tier 1): 1.24 between the Fireball's 1.15 and the Hand Crossbow's
	-- 1.40, 55 a second into a boss. Its worth is the fire travelling: alone on each body it hits it scored 0.54. The
	-- fire catches every body pressed against a burning one (Catch) and leaps from a body that dies burning, or to the
	-- flare, to the nearest (Spread), always the same fire with the time it has left. Catch is what a crowd's spacing
	-- answers: 2.8 scored 0.94, 3 1.26.
	Damage = 20,
	FireInterval = 0.55,
	Pellets = 1,
	SpreadDeg = 0.3,
	Range = 200,
	Pierce = 0,
	HitRadius = 0.8,
	-- The flare sticks in the body it stops in and sets it burning: 0.7 of the shot a second for 2 s.
	Marks = { { Debuff = "Burn", Strength = 0.7, Seconds = 2, Catch = 3, Spread = 8 } },
	-- Fast enough to land where it is aimed, slow enough to watch the flare go.
	ProjectileSpeed = 150,
	Length = 2.6,
	IsPixelArt = true,
	Hold = "Pistol",
	-- On the bird's-head grip (BlockyPack/bake.py, make_flaregun.py's `grips`), the left a little lower: the Pistol hold.
	Hands = { Right = Vector2.new(0.165, 0.326), Left = Vector2.new(0.143, 0.276) },
	Barrel = 0.727,
	RecoilDeg = 2.6,
	PoseKick = 2,
	-- Sounds.Guns (Assets/sounds/Review/FlareGun): the shot, and the break-open cycle as one take on flareAction's own
	-- beats (open, the case out, the shell home, shut), so it plays at the shot. The flare's own are flareSounds'.
	Sound = "FlareGun",
	CycleSound = "FlareGunCycle",
	CycleDelay = 0,
}

return table.freeze(data)
