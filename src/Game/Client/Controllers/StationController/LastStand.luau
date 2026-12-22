-- How each of squad Bravo's four fights and takes the T-Rex's roar in scene 2 (PlanTutorial.md), on their own tells
-- (Bravo.md is the rule), over the game's own hold (BodyPoseController's Stance and Act): Reyes firing with one arm while
-- the other goes out to hold them in, looking round at them between bursts; Kane a step out before the rest, wide, his
-- arm across them at the roar; Mira upright and still on her rifle's sight, the last to see him; Doc tight beside Kane,
-- low and steady on his gun, his eyes over to Kane between shots, braced behind it at the roar. Special forces (the
-- user's, 2026-12-21): nobody bobs up and down or cowers while they fire.
-- A plain module: Dig stands them, turns them and fires; this answers what the body does over it.
local Curve = require(script.Parent.Curve)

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
	-- The seconds between a shot of the sniper's and the shotgun's (one a body, Doc's slower: he looks to Kane between), and how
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
	BREATH = table.freeze({ 0.4, 0.02, 0.012 }),
	-- Reyes: every COUNT[1] seconds, for COUNT[2], his arm out behind him to the next of the others and his eyes with it.
	COUNT = table.freeze({ 1.75, 0.85 }),
	COUNT_ARM = CFrame.Angles(-1.6, 0, -0.8),
	COUNTED = table.freeze({ 4, 3, 2 }),
	-- Every arm that comes off its gun leaves it from about here (the hold's left arm) and is back there before the hold
	-- has it again, swung out over ARM_OUT and home over ARM_HOME, the eyes a little ahead of it and never past LOOK_MOST
	-- of a turn; and each takes the roar a moment after the one before (ROAR_LATE).
	ARM_HELD = CFrame.Angles(1.35, 0, 0.6),
	ARM_OUT = 0.34,
	ARM_HOME = 0.28,
	LOOK_OUT = 0.26,
	LOOK_MOST = 1.2,
	ROAR_LATE = table.freeze({ 0.06, 0, 0.3, 0.03 }),
	-- Doc: every CHECK[1] seconds, for CHECK[2], his eyes over to Kane, both hands on his gun.
	CHECK = table.freeze({ 2.6, 0.8 }),
	-- Through the roar (Reyes's arm thrown back to them, Kane's across them, Doc braced behind his gun; Mira still coming
	-- round to him): the stance, the head, the arm.
	ROARS = table.freeze({
		table.freeze({ Stance = table.freeze({ 0.18, 0.2, 0.25 }), Arm = CFrame.Angles(-1.6, 0, -0.8) }),
		table.freeze({ Stance = table.freeze({ -0.16, 0.3, 0.25 }), Arm = CFrame.Angles(1.7, 0, -0.95) }),
		table.freeze({ Stance = table.freeze({ 0.16, 0.1, 0.2 }), Arm = nil :: CFrame? }),
		table.freeze({ Stance = table.freeze({ -0.24, 0.42, 0.1 }), Arm = nil :: CFrame? }),
	} :: { { Stance: { number }, Arm: CFrame? } }),
	-- How much of what throws them each takes: Kane the least, Doc the most.
	THROWN = table.freeze({ 0.9, 0.5, 1.1, 1.2 }),
})
LastStand.Tune = Tune
local KANE = 2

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

-- The point 12 studs off `from` the eyes are on, turned `share` of the way from `ahead` (flat, a unit) to `to`.
local function lookPast(from: Vector3, ahead: Vector3, to: Vector3, share: number): Vector3
	local off = to - from
	local yaw = math.atan2(-ahead.X, -ahead.Z)
	local turn = (math.atan2(-off.X, -off.Z) - yaw + math.pi) % (2 * math.pi) - math.pi
	yaw += math.clamp(turn, -Tune.LOOK_MOST, Tune.LOOK_MOST) * share
	return from + Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) * 12
end

-- Trooper `i`, `age` seconds after they took their place in the fight, `roared` seconds into the T-Rex's roar (nil: none), the four's heads at `heads`, facing `ahead`. The same table each
-- call: read it at once.
function LastStand.Act(i: number, age: number, roared: number?, heads: { Vector3 }, ahead: Vector3): TActing
	acting.Arm, acting.Look, acting.CanFire = nil, nil, true
	if roared and roared >= Tune.ROAR_LATE[i] then
		local roar = Tune.ROARS[i]
		acting.Chest, acting.Drop, acting.Nod = roar.Stance[1], roar.Stance[2], roar.Stance[3]
		local arm = roar.Arm
		if arm then acting.Arm = Tune.ARM_HELD:Lerp(arm, Curve.Ease((roared - Tune.ROAR_LATE[i]) / Tune.ARM_OUT)) end
		return acting
	end
	local stance = Tune.STANCES[i]
	local breath = math.sin(age * 2 * math.pi * Tune.BREATH[1] + i * 1.9)
	acting.Chest = stance[1] + Tune.BREATH[2] * breath
	acting.Drop = stance[2] + Tune.BREATH[3] * breath
	acting.Nod = stance[3]
	if i == 1 then
		local round = age / Tune.COUNT[1]
		local into = (round % 1) * Tune.COUNT[1] - (Tune.COUNT[1] - Tune.COUNT[2])
		if into >= 0 then
			local left = Tune.COUNT[2] - into
			local out = Curve.Ease(into / Tune.ARM_OUT) * Curve.Ease(left / Tune.ARM_HOME)
			local eyes = Curve.Ease(into / Tune.LOOK_OUT) * Curve.Ease(left / Tune.ARM_HOME)
			acting.Arm = Tune.ARM_HELD:Lerp(Tune.COUNT_ARM, out)
			acting.Look = lookPast(heads[i], ahead, heads[Tune.COUNTED[math.floor(round) % #Tune.COUNTED + 1]], eyes)
			acting.CanFire = false
		end
	elseif i == 4 then
		local into = age % Tune.CHECK[1] - (Tune.CHECK[1] - Tune.CHECK[2])
		if into >= 0 then
			local eyes = Curve.Ease(into / Tune.LOOK_OUT) * Curve.Ease((Tune.CHECK[2] - into) / Tune.ARM_HOME)
			acting.Look = lookPast(heads[i], ahead, heads[KANE], eyes)
			acting.CanFire = false
		end
	end
	return acting
end

return LastStand
