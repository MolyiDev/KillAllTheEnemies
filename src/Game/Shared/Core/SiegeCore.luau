-- The Crystal Siege's layout, both sides (PlanEvents.md section 6, item 21): where each turret stands round the
-- crystal, the slice of ground its rush rises in (measured round the crystal), where a shot of it may go, and its gun.
-- Every turret stands still and turns all the way round its pivot (the user, 2026-12-12: held to a slice, the bodies
-- that got behind a turret could never be shot; there are always at least four: EventsService/Kinds/Siege). Everything
-- is about twice an
-- avatar's size (the user's, 2026-12-11: "I want the player to feel tiny at the side of them"); a gunner rides the
-- turret's handlebar behind its gun, swung round its pivot as it turns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local SiegeCore = {}

SiegeCore.Tune = table.freeze({
	-- The turret's gun pivots GUN_RADIUS studs out from the crystal's middle, GUN_HEIGHT over its floor; its gunner's
	-- root stands SEAT_BACK studs behind the pivot along the gun's way (on its handlebar, swung round with it),
	-- ROOT_HEIGHT over the floor (an avatar's), facing the way the gun does. Far enough out (the user, 2026-12-12: "I
	-- should see my character") for the gunner's third-person view behind the body to stay out of the crystal
	-- (EventsController/Kinds/Siege's VIEW_ numbers; 14 left it no room).
	GUN_RADIUS = 24,
	GUN_HEIGHT = 4.8,
	SEAT_BACK = 3.6,
	ROOT_HEIGHT = 3,
	-- Its muzzles: MUZZLE studs along the barrel from the pivot.
	MUZZLE = 9.2,
	-- The dome over it from its landing (DOME_RADIUS, the turrets and room round them inside) for DOME_SECONDS: no
	-- monster walks in and nothing is hurt either way, so the squad has time to man the turrets before the crowd the
	-- shockwave drew is on them (the user's, 2026-12-11). Its siege then runs SIEGE_SECONDS. Round 3 (the user's: at 23
	-- "the gun is going out of it") made it 46, 23 studs past the muzzles (GUN_RADIUS + MUZZLE); it moved out with the
	-- turrets. The waves wait out all of it, about 39 s from its warning to its end (56 before the user's 2026-12-17
	-- "takes too much to finish": the dome 8 s, the siege 45).
	DOME_RADIUS = 56,
	DOME_SECONDS = 6,
	SIEGE_SECONDS = 30,
	-- A slice: 360 / n + SHARED_DEG for n turrets, SHARED_DEG / 2 shared past each border.
	SHARED_DEG = 45,
	-- A shot is aimed at least this far from its turret's pivot (flat), any way round: past its muzzles (MUZZLE), where
	-- it starts.
	AIM_NEAR = 10.2,
	-- A turret is mounted within MOUNT_REACH studs (flat) of its seat, and a gunner farther off its pivot than
	-- LEAVE_STUDS is taken off it (a knock, a lag).
	MOUNT_REACH = 10,
	LEAVE_STUDS = 7,
	-- The prize steps by souls (Gold, then the Wooden, Rare, Epic and Legendary chests: PlanEvents.md section 12), each
	-- STEPS[i] souls or more, each step's chest CHESTS[i] (ReplicatedStorage.Models.Events; none for Gold) with a relic
	-- of its odds (RelicsCore.CHEST_ODDS[i - 1]). Set from counts made in play: provisional.
	STEPS = table.freeze({ 0, 12, 28, 50, 80 }),
	STEP_NAMES = table.freeze({ "GOLD", "WOODEN", "RARE", "EPIC", "LEGENDARY" }),
	CHESTS = table.freeze({ "", "WoodenChest", "RareChest", "EpicChest", "LegendaryChest" }),
	-- Over: it shudders SHUDDER game seconds before it bursts (none when broken); each player's prize stands up
	-- PRIZE_FROM after, PRIZE_EVERY apart (PrizeOrder), beside their turret (PRIZE_SIDE to the right of its gunner
	-- facing out, PRIZE_IN nearer the crystal than its pivot: in front of it, its barrels stood over it; the user,
	-- 2026-12-12, "the chest appears almost inside the turret"), facing its seat, and a chest in it rattles
	-- CHEST_OPENS[step] before it pops open with its relic, a rarer chest longer (its rattle builds longer: chestFx's
	-- Build, which each must be over). Both sides time it alike: the server grants the relic as it opens.
	SHUDDER = 0.85,
	PRIZE_FROM = 0.35,
	PRIZE_EVERY = 0.3,
	PRIZE_SIDE = 9.5,
	PRIZE_IN = 1.5,
	CHEST_OPENS = table.freeze({ 0, 1.3, 1.6, 2.1, 2.7 }),
})

local Tune = SiegeCore.Tune

-- The crystal's colour (its glow, the world's tint, its souls): a sea-glass teal, apart from the Gems' blue and the
-- shower's violet.
SiegeCore.COLOR = Color3.fromRGB(60, 255, 205)
SiegeCore.DEEP = Color3.fromRGB(10, 120, 120)
-- Each prize step's colour (Theme.Rarities' look): Gold, Common grey, Rare violet, Epic pink, Legendary gold-white.
SiegeCore.STEP_COLORS = table.freeze({
	Color3.fromRGB(255, 205, 60),
	Color3.fromRGB(200, 205, 215),
	Color3.fromRGB(165, 95, 255),
	Color3.fromRGB(255, 80, 200),
	Color3.fromRGB(255, 240, 150),
})

-- The turret's gun (a TGun, so the server deals it as any gun and gunFx draws it from its data): a twin heavy gun, a
-- body a shot and a shove (pierce and a burst made one shot clear a line of the rush, so a held side could not be
-- lost once every turret turned all the way round: Balance.md, the Crystal Siege). Its Damage is the least it deals: where it is fired (EventsService/Kinds/Siege) it
-- deals what kills the toughest body of the wave in one shot. Never a player's: not in Data, not Enabled.
SiegeCore.GUN = table.freeze({
	Id = 0,
	Name = "Siege Turret",
	Enabled = false,
	ModelName = "M249",
	Rarity = "Common",
	Tier = 1,
	Price = 0,
	Kinds = { "Bullet" },
	Damage = 40,
	FireInterval = 0.085,
	Pellets = 1,
	SpreadDeg = 1.2,
	Range = 160,
	Pierce = 1,
	HitRadius = 0.9,
	Knockback = 4,
	Length = 4,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.3, 0.3), Left = Vector2.new(0.6, 0.5) },
	Barrel = 0.5,
	Sound = "SiegeShot",
	ReleaseSound = "SiegeRelease",
	RecoilDeg = 0.6,
} :: TData.TGun)

-- The way (radians, about +Y: CFrame.Angles(0, a, 0) turns +Z toward (sin a, cos a)) turret `index` (1 up) of `count`
-- faces out from the crystal, the first at `yaw`.
function SiegeCore.TurretAngle(yaw: number, index: number, count: number): number
	return yaw + (index - 1) * 2 * math.pi / math.max(count, 1)
end

-- Half a slice of `count` turrets, radians.
function SiegeCore.HalfArc(count: number): number
	return math.rad(360 / count + Tune.SHARED_DEG) / 2
end

-- The flat way out at angle `angle`.
function SiegeCore.Out(angle: number): Vector3
	return Vector3.new(math.sin(angle), 0, math.cos(angle))
end

-- The gun's pivot of a turret facing out at `angle` round a crystal standing at `at` (its floor).
function SiegeCore.Pivot(at: Vector3, angle: number): Vector3
	return at + SiegeCore.Out(angle) * Tune.GUN_RADIUS + Vector3.yAxis * Tune.GUN_HEIGHT
end

-- Where its gunner's root stands, behind the pivot along the gun's flat way `facing` (out from the crystal when nil),
-- facing it.
function SiegeCore.Seat(at: Vector3, angle: number, facing: Vector3?): CFrame
	local way = facing or SiegeCore.Out(angle)
	local pivot = at + SiegeCore.Out(angle) * Tune.GUN_RADIUS
	local root = pivot - way * Tune.SEAT_BACK + Vector3.yAxis * Tune.ROOT_HEIGHT
	return CFrame.lookAt(root, root + way)
end

-- The angle round the crystal of a point (flat).
function SiegeCore.AngleOf(at: Vector3, point: Vector3): number
	return math.atan2(point.X - at.X, point.Z - at.Z)
end

-- Where a shot aimed at `aim` from the turret facing out at `angle` round the crystal at `at` goes: any way round its
-- pivot, at least AIM_NEAR from it (flat). Both sides hold it the same way.
function SiegeCore.Clamp(at: Vector3, angle: number, aim: Vector3): Vector3
	local pivot = SiegeCore.Pivot(at, angle)
	local flat = Vector3.new(aim.X - pivot.X, 0, aim.Z - pivot.Z)
	if flat.Magnitude >= Tune.AIM_NEAR then return aim end
	local way = if flat.Magnitude > 1e-3 then flat.Unit else SiegeCore.Out(angle)
	return Vector3.new(pivot.X + way.X * Tune.AIM_NEAR, aim.Y, pivot.Z + way.Z * Tune.AIM_NEAR)
end

-- Where the prize of the turret facing out at `angle` round the crystal at `at` stands (on its floor): beside it, to
-- its gunner's right.
function SiegeCore.PrizeAt(at: Vector3, angle: number): Vector3
	local right = Vector3.new(-math.cos(angle), 0, math.sin(angle))
	return at + SiegeCore.Out(angle) * (Tune.GUN_RADIUS - Tune.PRIZE_IN) + right * Tune.PRIZE_SIDE
end

-- The place (1 first) each of `steps` (a player's step each, in the list's order) stands up at: lowest step first, the
-- list's order within a step. Both sides order the prizes by it.
function SiegeCore.PrizeOrder(steps: { number }): { number }
	local order = table.create(#steps)
	for index in steps do
		order[index] = index
	end
	table.sort(order, function(a, b)
		if steps[a] ~= steps[b] then return steps[a] < steps[b] end
		return a < b
	end)
	local places = table.create(#steps)
	for place, index in order do
		places[index] = place
	end
	return places
end

-- The prize step (1 Gold up to #STEPS) `souls` reach.
function SiegeCore.StepOf(souls: number): number
	local step = 1
	for index, needed in Tune.STEPS do
		if souls >= needed then step = index end
	end
	return step
end

return table.freeze(SiegeCore)
