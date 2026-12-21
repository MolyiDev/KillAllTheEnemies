-- How each of squad Bravo's four fights and takes the T-Rex's roar in scene 2 (PlanTutorial.md), on their own tells
-- (Bravo.md is the rule), over the game's own hold (BodyPoseController's Stance and Act): Reyes firing with one arm while
-- the other goes out to hold them in, looking round at them between bursts; Kane a step out before the rest, wide, his
-- arm across them at the roar; Mira upright and still on her rifle's sight, the last to see him; Doc tight beside Kane,
-- his head down after every shot, down under his own arm at the roar.
-- A plain module: Dig stands them, turns them and fires; this answers what the body does over it.
local LastStand = {}

local Tune = table.freeze({
	-- Where each stands off their place in the ring (studs toward the pit, and to the right as they face it): Kane a
	-- step out, Doc drawn in tight to him.
	RING = table.freeze({
		table.freeze({ Ahead = 0, Right = 0 }),
		table.freeze({ Ahead = 0.9, Right = -2 }),
		table.freeze({ Ahead = 0, Right = 0 }),
		table.freeze({ Ahead = 0.6, Right = -1.6 }),
	}),
	-- The seconds between a shot of the sniper's and the shotgun's (one a body, Doc's slower: he ducks between), and how
	-- stiff the spring each swings onto a mark on: Kane's gun is heavy, Mira's hand is small and exact.
	EVERY = table.freeze({ [3] = 0.8, [4] = 1 } :: { [number]: number }),
	AIM = table.freeze({ 10, 7, 8, 9 }),
	-- Who turns to the T-Rex as he comes up (seconds after he starts to), and after he bursts up before them.
	TURN_RISE = table.freeze({ [1] = 0.5, [4] = 0.15 } :: { [number]: number }),
	TURN_SURFACE = table.freeze({ 0, 0, 0.6, 0 }),
	-- How each stands: the chest (back; under 0 forward), sunk (studs), the head (up), heaving BREATH[1] breaths a second.
	STANCES = table.freeze({
		table.freeze({ -0.06, 0.1, 0 }),
		table.freeze({ -0.2, 0.36, 0.05 }),
		table.freeze({ 0.03, 0, -0.12 }),
		table.freeze({ -0.14, 0.16, 0 }),
	}),
	BREATH = table.freeze({ 0.55, 0.03, 0.03 }),
	-- Reyes: every COUNT[1] seconds, for COUNT[2], his arm out behind him to the next of the others and his eyes with it.
	COUNT = table.freeze({ 1.75, 0.85 }),
	COUNT_ARM = CFrame.Angles(-0.9, 0, -1),
	COUNTED = table.freeze({ 4, 3, 2 }),
	-- Doc: down after each shot until this long before the next.
	DUCK = table.freeze({ -0.36, 0.55, -0.5 }),
	DUCK_UP = 0.34,
	-- Through the roar (Reyes's arm thrown back to them, Kane's across them, Doc's over his helmet; Mira still coming
	-- round to him): the stance, the head, the arm.
	ROARS = table.freeze({
		table.freeze({ Stance = table.freeze({ 0.18, 0.2, 0.25 }), Arm = CFrame.Angles(-0.2, 0, -1.4) }),
		table.freeze({ Stance = table.freeze({ -0.16, 0.3, 0.45 }), Arm = CFrame.Angles(1.35, 0, -1.05) }),
		table.freeze({ Stance = table.freeze({ 0.34, 0.1, 0.35 }), Arm = nil :: CFrame? }),
		table.freeze({ Stance = table.freeze({ -0.42, 0.85, -0.25 }), Arm = CFrame.Angles(2.95, 0, 0.5) }),
	} :: { { Stance: { number }, Arm: CFrame? } }),
	-- How much of what throws them each takes: Kane the least, Doc the most.
	THROWN = table.freeze({ 0.9, 0.5, 1.1, 1.2 }),
})
LastStand.Tune = Tune

-- Whose hands are on the gun and what the body does this frame: the chest, the drop and the head's nod, the left arm
-- (nil: on the gun), what they look at (nil: their aim) and whether they may fire.
export type TActing = {
	Chest: number,
	Drop: number,
	Nod: number,
	Arm: CFrame?,
	Look: Vector3?,
	CanFire: boolean,
}
local acting: TActing = { Chest = 0, Drop = 0, Nod = 0, Arm = nil, Look = nil, CanFire = true }

-- Trooper `i` at `clock`, `next` seconds from their next shot (under 0: due), the four's heads at `heads`. The same
-- table each call: read it at once.
function LastStand.Act(i: number, clock: number, next: number, isRoaring: boolean, heads: { Vector3 }): TActing
	acting.Arm, acting.Look, acting.CanFire = nil, nil, true
	if isRoaring then
		local roar = Tune.ROARS[i]
		acting.Chest, acting.Drop, acting.Nod = roar.Stance[1], roar.Stance[2], roar.Stance[3]
		acting.Arm = roar.Arm
		return acting
	end
	local stance = Tune.STANCES[i]
	local breath = math.sin(clock * 2 * math.pi * Tune.BREATH[1] + i * 1.9)
	acting.Chest = stance[1] + Tune.BREATH[2] * breath
	acting.Drop = stance[2] + Tune.BREATH[3] * breath
	acting.Nod = stance[3]
	if i == 1 then
		local round = clock / Tune.COUNT[1]
		if (round % 1) * Tune.COUNT[1] >= Tune.COUNT[1] - Tune.COUNT[2] then
			acting.Arm = Tune.COUNT_ARM
			acting.Look = heads[Tune.COUNTED[math.floor(round) % #Tune.COUNTED + 1]]
			acting.CanFire = false
		end
	elseif i == 4 and next > Tune.DUCK_UP then
		acting.Chest, acting.Drop, acting.Nod = Tune.DUCK[1], Tune.DUCK[2], Tune.DUCK[3]
	end
	return acting
end

return LastStand
