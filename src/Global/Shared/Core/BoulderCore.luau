-- The Boulder as every side keeps it (PlanWeapons.md, tier 3's Mythic, the Gargoyle bundle's): a rock formed over the
-- open palm out of pieces torn from the floor, thrown straight down the aim. Every throw's rock is bigger than the last
-- up to the 8th, the boulder, then the next starts again from the smallest (Stage, from the shot's count, which every
-- side has). A rock leaves the palm RELEASE after the throw and flies from the head along the aim at its stage's
-- speed; it goes through the first Plough bodies on its line (each takes the throw's blow as the rock reaches it and is
-- shoved off the line) and bursts in the next, on the arena or at its Range, into little rocks: the body it burst in
-- takes the blow, everything else within its stage's reach GunsCore's SPLASH_SHARE of it. A boss stops it.
-- A timed press (Judge): the first press of a rock inside its window finishes it in SNAP_SECONDS and throws it then,
-- bigger (TIMED_*); one before the window cracks it, and it waits for the plain rhythm. The server judges the throw
-- the client says was timed from when it took the last throw, so the player's ping falls out (the throw and the one
-- before it crossed the same way); a held trigger never says so.
-- The server deals on these numbers (WeaponService/Spells/Boulder, RangeService), the clients draw them
-- (BoulderController, boulderFx) and the balance tools score them (tools/lune/crowd.luau), so a change here moves all
-- three. No engine object at load: the headless tools read it.
local BoulderCore = {}

-- One throw of the eight: what its blow, its burst's reach and the width it hits with are, times the gun's Damage,
-- SplashRadius and HitRadius; how many bodies it goes through before it bursts; its speed, times the gun's
-- ProjectileSpeed. Its look is make_boulder.py's STAGES (Assets/models/GunSources/Boulder): its model, its size
-- against the model's file, how far its stones stand off their places (studs at that size), how much of its crystals
-- have grown, how many of its debris hang under it, and how bright its amber burns (a share of the full glow).
export type TStage = {
	Damage: number,
	Radius: number,
	Width: number,
	Plough: number,
	Speed: number,
	Model: string,
	Size: number,
	Spread: number,
	Grown: number,
	Debris: number,
	Glow: number,
}

-- A press as it is judged (Judge).
export type TVerdict = "Early" | "Timed" | "Plain"

BoulderCore.Tune = table.freeze({
	-- The rock leaves the palm this long after the throw (boulderMotion's release key): its flight starts then on every
	-- side, from the head the server throws from. The hand draws back and pushes: a weight, slower than the Fireball's.
	RELEASE = 0.24,
	-- The timed press's window, shares of the wait between two throws after the last: the rock's last pieces closing on
	-- it. A press inside it finishes the rock in SNAP_SECONDS and throws it as it is whole; one before it cracks the
	-- rock. The server, judging the throw, takes SNAP_SECONDS more and JUDGE_PAD either side: the throw and the one
	-- before it crossed with ping that is never quite the same. The window's close and the snap end before the plain
	-- throw (1 share) at every rate a run can reach.
	WINDOW_OPEN = 0.72,
	WINDOW_CLOSE = 0.88,
	SNAP_SECONDS = 0.15,
	JUDGE_PAD = 0.06,
	-- What a timed rock is over its stage's: its blow, its burst's reach, and how big it is drawn.
	TIMED_DAMAGE = 1.1,
	TIMED_RADIUS = 1.15,
	TIMED_SIZE = 1.15,
	-- A body it goes through is shoved off its line this share of the gun's Knockback, more near the line's middle.
	PLOUGH_SHOVE = 0.8,
})

local STAGES: { TStage } = table.freeze({
	table.freeze({
		Damage = 0.6,
		Radius = 0.6,
		Width = 0.5,
		Plough = 0,
		Speed = 1.25,
		Model = "BoulderSmall",
		Size = 0.6,
		Spread = 0,
		Grown = 0.5,
		Debris = 0,
		Glow = 0.45,
	}),
	table.freeze({
		Damage = 0.7,
		Radius = 0.67,
		Width = 0.6,
		Plough = 0,
		Speed = 1.2,
		Model = "BoulderSmall",
		Size = 0.8,
		Spread = 0,
		Grown = 0.75,
		Debris = 1,
		Glow = 0.5,
	}),
	table.freeze({
		Damage = 0.8,
		Radius = 0.75,
		Width = 0.75,
		Plough = 0,
		Speed = 1.15,
		Model = "BoulderSmall",
		Size = 1,
		Spread = 0.01,
		Grown = 1,
		Debris = 2,
		Glow = 0.6,
	}),
	table.freeze({
		Damage = 0.9,
		Radius = 0.85,
		Width = 0.85,
		Plough = 1,
		Speed = 1.05,
		Model = "Boulder",
		Size = 0.6,
		Spread = 0,
		Grown = 0.55,
		Debris = 3,
		Glow = 0.65,
	}),
	table.freeze({
		Damage = 1,
		Radius = 0.95,
		Width = 1,
		Plough = 1,
		Speed = 1,
		Model = "Boulder",
		Size = 0.7,
		Spread = 0,
		Grown = 0.7,
		Debris = 5,
		Glow = 0.75,
	}),
	table.freeze({
		Damage = 1.15,
		Radius = 1.05,
		Width = 1.15,
		Plough = 2,
		Speed = 0.95,
		Model = "Boulder",
		Size = 0.8,
		Spread = 0.008,
		Grown = 0.8,
		Debris = 7,
		Glow = 0.85,
	}),
	table.freeze({
		Damage = 1.3,
		Radius = 1.15,
		Width = 1.3,
		Plough = 3,
		Speed = 0.9,
		Model = "Boulder",
		Size = 0.9,
		Spread = 0.018,
		Grown = 0.9,
		Debris = 9,
		Glow = 0.9,
	}),
	-- The boulder: it flattens a lane, through every body on its line to a wall, the floor or its Range.
	table.freeze({
		Damage = 1.55,
		Radius = 1.4,
		Width = 1.5,
		Plough = math.huge,
		Speed = 0.8,
		Model = "Boulder",
		Size = 1,
		Spread = 0.04,
		Grown = 1,
		Debris = 11,
		Glow = 1,
	}),
})
BoulderCore.STAGES = STAGES

-- Which of the eight throw number `count` is (1 for the gun's first throw).
function BoulderCore.Stage(count: number): number
	return (count - 1) % #STAGES + 1
end

function BoulderCore.StageOf(count: number): TStage
	return STAGES[BoulderCore.Stage(count)]
end

-- A press `since` seconds after the last throw, the throws `interval` apart: "Early" (it cracks the rock), "Timed"
-- (inside the window) or "Plain" (past it: the plain rhythm's). `late` moves the window's close on (the server judges
-- the throw, SNAP_SECONDS after the press) and `pad` widens it either side (the server's JUDGE_PAD); the client that
-- pressed gives 0 and 0.
function BoulderCore.Judge(since: number, interval: number, late: number, pad: number): TVerdict
	local tune = BoulderCore.Tune
	if since < interval * tune.WINDOW_OPEN - pad then return "Early" :: TVerdict end
	if since <= interval * tune.WINDOW_CLOSE + late + pad then return "Timed" :: TVerdict end
	return "Plain" :: TVerdict
end

-- Throw `count` of a gun with this base `damage`, `radius` and `width`: its blow, its burst's reach and the width it
-- hits with, bigger when it was timed.
function BoulderCore.Blow(count: number, isTimed: boolean, damage: number, radius: number, width: number)
	local stage = BoulderCore.StageOf(count)
	local tune = BoulderCore.Tune
	return damage * stage.Damage * (if isTimed then tune.TIMED_DAMAGE else 1),
		radius * stage.Radius * (if isTimed then tune.TIMED_RADIUS else 1),
		width * stage.Width
end

-- Its speed, studs a second, for a gun of this ProjectileSpeed.
function BoulderCore.Speed(count: number, speed: number): number
	return speed * BoulderCore.StageOf(count).Speed
end

-- Seconds from the throw to the rock being `distance` studs along its line.
function BoulderCore.Seconds(speed: number, distance: number): number
	return BoulderCore.Tune.RELEASE + distance / speed
end

-- Of the `met` bodies on its line, nearest first: how many it goes through (the first so many) and the one it bursts
-- in (0: none, it bursts where its line ends). `isBoss(k)` says whether the k-th is a boss, which stops it.
function BoulderCore.Stops(count: number, met: number, isBoss: (number) -> boolean): (number, number)
	local plough = BoulderCore.StageOf(count).Plough
	for k = 1, met do
		if k > plough or isBoss(k) then return k - 1, k end
	end

	return met, 0
end

return BoulderCore
