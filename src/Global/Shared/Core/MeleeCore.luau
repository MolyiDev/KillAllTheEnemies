-- The plain melee weapons' swings as both sides keep them (TGun.Swing; PlanWeapons.md, "The melee round"): the Knight
-- Sword's cut across the front, the Mace's blow on a circle ahead, the Spear's stab down a line. One plain swing in three
-- shapes, as the plain guns share bullets: each blow lands HitAfter the press where first and third person draw it
-- (Client/Utils/meleeKinds), then its wind goes on out past the weapon at WIND_SPEED, so a body further off is hit as it
-- gets there. Swings take turns (Kind): a cut to the left and one back to the right, a blow from over each shoulder, a
-- stab from each side; only the cut's sweep is dealt by which.
-- A swing goes with its holder until its blow lands (Stand): somebody walking or turning through the Mace's 0.42 s lands it
-- where they are by then, not where they pressed. A press reaches the server as late as the steps after it do, so its own
-- copy of the holder stands where the player saw themselves strike, whatever their ping.
-- The server deals on these numbers (WeaponService/Spells/Swing, the lobby's RangeService), the clients draw them and the
-- balance tools score them (tools/lune/crowd.luau). No engine object at load: the headless tools read it. Reaches and
-- shoves follow the holder's passives (Area, Shove), so each function takes the gun as its holder has it shaped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local MeleeCore = {}

MeleeCore.Tune = table.freeze({
	-- Dealt this far past what is drawn: a player's area blow never falls short of its picture.
	GRACE = 1.5,
	-- The holder's feet under their HumanoidRootPart.
	FEET_UNDER_ROOT = 3,
	-- A body this far above or below the holder's feet is on another floor.
	HEIGHT = 7,
	-- A cut's edge crosses the arc in this long, its middle at HitAfter.
	SWEEP_SECONDS = 0.09,
	-- What reaches further than the weapon itself is its wind, on its way out at this many studs a second.
	WEAPON_REACH = 8,
	WIND_SPEED = 120,
	-- A blow on the floor runs out from its middle this fast.
	SHOCK_SPEED = 60,
})
local Tune = MeleeCore.Tune

-- Which of its two swings: "First" (the cut to the left, the blow from over the right shoulder, the stab from the right),
-- then "Second", back from the other side.
export type TKind = "First" | "Second"

-- Swing number `count` (1 the first since the weapon was handed over, as WeaponService counts).
function MeleeCore.Kind(count: number): TKind
	return if count % 2 == 1 then "First" else "Second"
end

-- The flat way a swing from `from` (the head) toward `to` (the aim) goes; along `fallback` when they are on top of each
-- other.
function MeleeCore.Way(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 0.2 then flat = Vector3.new(fallback.X, 0, fallback.Z) end
	if flat.Magnitude < 1e-3 then flat = Vector3.new(0, 0, -1) end
	return flat.Unit
end

-- Where a holder whose HumanoidRootPart is at `root` strikes from, and the flat way they face (`way` kept when they face
-- straight up or down): the body is turned to the aim for as long as the trigger is held.
function MeleeCore.Stand(root: CFrame, way: Vector3): (Vector3, Vector3)
	local look = root.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return root.Position - Vector3.yAxis * Tune.FEET_UNDER_ROOT, if flat.Magnitude < 1e-3 then way else flat.Unit
end

-- How far out from the holder's feet `gun` reaches as drawn: the cut's and the stab's end, the circle's far edge.
function MeleeCore.Reach(gun: TData.TGun): number
	local swing = gun.Swing :: TData.TGunSwing
	local area = PassivesCore.Area(gun)
	return if swing.Shape == "Circle" then swing.Reach + swing.Width * area else swing.Reach * area
end

-- How far a body standing at the holder's feet can be for a swing to be worth throwing (auto-fire, the tools).
function MeleeCore.QueryRadius(gun: TData.TGun): number
	return MeleeCore.Reach(gun) + Tune.GRACE
end

-- Seconds after the press swing `kind` of `gun` along (wayX, wayZ) lands on a body `bodyRadius` wide whose feet are
-- (dx, dz) flat studs from the holder's; nil when it is out of it.
function MeleeCore.At(
	gun: TData.TGun,
	kind: TKind,
	dx: number,
	dz: number,
	bodyRadius: number,
	wayX: number,
	wayZ: number
): number?
	local swing = gun.Swing :: TData.TGunSwing
	local area = PassivesCore.Area(gun)
	local ahead = dx * wayX + dz * wayZ
	-- + to the left of the way (the way turned a quarter counter-clockwise seen from above is (wayZ, -wayX)).
	local across = dx * wayZ - dz * wayX

	if swing.Shape == "Circle" then
		local fromMiddle = ahead - swing.Reach
		local distance = math.sqrt(fromMiddle * fromMiddle + across * across)
		if distance > swing.Width * area + Tune.GRACE + bodyRadius then return nil end
		return swing.HitAfter + math.max(distance - bodyRadius, 0) / Tune.SHOCK_SPEED
	end

	local reach = swing.Reach * area + Tune.GRACE
	if swing.Shape == "Line" then
		if ahead < -bodyRadius or ahead > reach + bodyRadius then return nil end
		if math.abs(across) > swing.Width * area + bodyRadius then return nil end
		return swing.HitAfter + math.max(ahead - Tune.WEAPON_REACH, 0) / Tune.WIND_SPEED
	end

	local distance = math.sqrt(dx * dx + dz * dz)
	if distance > reach + bodyRadius then return nil end
	local wind = math.max(distance - Tune.WEAPON_REACH, 0) / Tune.WIND_SPEED
	-- A body over the holder's own feet is in every cut, at its middle.
	if distance <= bodyRadius then return swing.HitAfter end
	local half = math.rad(swing.Width)
	local bearing = math.atan2(across, ahead)
	if math.abs(bearing) > half + math.asin(math.min(bodyRadius / distance, 1)) then return nil end
	local share = math.clamp(bearing / half, -1, 1)
	if kind == "Second" then share = -share end
	return swing.HitAfter + share * Tune.SWEEP_SECONDS / 2 + wind
end

-- Seconds after the press the last of a swing of `gun` is dealt.
function MeleeCore.Ends(gun: TData.TGun): number
	local swing = gun.Swing :: TData.TGunSwing
	local reach = MeleeCore.QueryRadius(gun)
	if swing.Shape == "Circle" then
		return swing.HitAfter + (swing.Width * PassivesCore.Area(gun) + Tune.GRACE) / Tune.SHOCK_SPEED
	end
	return swing.HitAfter + Tune.SWEEP_SECONDS / 2 + math.max(reach - Tune.WEAPON_REACH, 0) / Tune.WIND_SPEED
end

-- Where a swing's survivors are shoved from: the holder, or the middle of the circle a blow falls on.
function MeleeCore.ShoveFrom(gun: TData.TGun, feet: Vector3, way: Vector3): Vector3
	local swing = gun.Swing :: TData.TGunSwing
	return if swing.Shape == "Circle" then feet + way * swing.Reach * 0.5 else feet
end

return table.freeze(MeleeCore)
