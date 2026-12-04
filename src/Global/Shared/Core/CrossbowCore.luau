-- The Hand Crossbow's stuck bolts as every side keeps them (TGun.Stick, PlanWeapons.md's tier 1 Legendary): a bolt
-- flies straight at the gun's ProjectileSpeed and sticks where it stops; Fuse seconds after a shooter's FIRST bolt went
-- into a body, every bolt of theirs in it blows as one, wider for each. The server deals on these numbers
-- (WeaponService's stuck bolts, RangeService), the clients draw them (Client/Utils/boltFx) and the balance tools score
-- them (tools/lune/crowd.luau), so a change here moves all three. No engine object at load: the headless tools read it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local CrossbowCore = {}

-- The radius of a blow of `bolts` bolts: one bolt's, and a step more for each after it up to the gun's most.
function CrossbowCore.Radius(stick: TData.TGunStick, bolts: number): number
	return stick.Radius + stick.RadiusPerBolt * (math.clamp(bolts, 1, stick.MaxBolts) - 1)
end

-- When a stack whose first bolt went in at `firstAt` blows.
function CrossbowCore.BlowAt(stick: TData.TGunStick, firstAt: number): number
	return firstAt + stick.Fuse
end

return CrossbowCore
