--!native
-- What the young dragon's body does about its feet, made a row of the pose (Rest.NAMES): hips and shoulders each heave over
-- their own legs, the back folds and stretches between them, the neck gives so the head rides nearly level and nods a moment
-- late, the tail answers last, the wings lift on every bound. Then its legs, and the body let down where one would be straight.
local Clip = require(script.Parent.Clip)
local Feet = require(script.Parent.YoungFeet)
local Fire = require(script.Parent.Fire)
local Maths = require(script.Parent.Maths)
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)
local Row = require(script.Parent.Row)
local BigTune = require(script.Parent.Tune)

local smooth, wrap = Maths.Smooth, Maths.Wrap
local IX, BONE, HEADS, BASE = Pose.IX, Pose.BONE, Rest.HEADS, Rest.BASE
local CHANNELS = #Rest.NAMES
local TAU = 2 * math.pi
local X, Y, Z, HIPS, BANK, SPINE, CHEST = IX.x, IX.y, IX.z, IX.hips, IX.bank, IX.spine, IX.chest
local N1, N2, N3, N4, AIM = IX.n1, IX.n2, IX.n3, IX.n4, IX.aim
local T1, S1, L1, CROLL, CYAW, HYAW = IX.t1, IX.s1, IX.l1, IX.croll, IX.cyaw, IX.hyaw
local WINGS = { IX.Lup, IX.Rup }
local HAND_Z, TOES_Z, PALM = Feet.HAND_Z, Feet.TOES_Z, Feet.PALM
local LEG_ROOTS = { BONE.UpperArm_L, BONE.UpperArm_R, BONE.Thigh_L, BONE.Thigh_R }
local BACK_Y = HEADS[(BONE.Toes_L - 1) * 3 + 2] - HEADS[(BONE.Foot_L - 1) * 3 + 2]
local BACK_Z = HEADS[(BONE.Toes_L - 1) * 3 + 3] - HEADS[(BONE.Foot_L - 1) * 3 + 3]
local BACK_X = HEADS[(BONE.Toes_L - 1) * 3 + 1] - HEADS[(BONE.Foot_L - 1) * 3 + 1]
-- The trunk's lengths, hips to spine to chest to shoulders.
local TO_SPINE, TO_CHEST, TO_ARM = 2.2, 1.7, 1.6
local TRUNK = TO_SPINE + TO_CHEST + TO_ARM

-- The gaits' own heaves. Studs (the big one's) and degrees; where in the round each is at its most.
local Tune = table.freeze({
	-- Galloping: hips lowest as the hind legs take it, chest as the hands do; both up in the clear air (HEAVE).
	GALLOP_HIPS = 0.5,
	GALLOP_CHEST = 0.3,
	GALLOP_AIR = 0.8,
	-- The back rounds with the hind feet under it and hollows as they leave: half of it each way.
	FOLD = 15,
	TROT_HEAVE = 0.56,
	WALK_HIPS = 0.17,
	WALK_CHEST = 0.27,
	-- A paw's claws past its joint.
	CLAWS = 2.9,
	-- The lowest its hips go (half a stud more, eased).
	CROUCH = 0.95,
	-- How it carries itself at each: lower by (studs), its chest's pitch.
	LOW = table.freeze({ 0, -0.1, -0.52 }),
	-- The neck laid forward (degrees at its four joints), by gait.
	NECK_WALK = table.freeze({ -4, -2, 0, 3 }),
	NECK_TROT = table.freeze({ -2, 0, 1, 2 }),
	NECK_GALLOP = table.freeze({ -17, -15, 0, 15 }),
	-- How much of its shoulders' heave the head goes with.
	HEAD_GOES = 0.42,
	NOD = 6,
	-- Turning: it leans in, looks ahead of the turn (degrees a radian a second), bends.
	LEAN = 15,
	LEAD = 8,
	LEAD_MOST = 34,
	NECK_MOST = 72,
	NECK_RATE = table.freeze({ 8, 9.5, 11, 13, 17 }),
	NECK_SHARE = table.freeze({ 0.15, 0.18, 0.21, 0.23, 0.23 }),
	-- The tail, root to tip: carried, and thrown by each bound; how late each length is (of a round).
	TAIL_CARRY = table.freeze({ 9, 7, 3, -2, -7, -10 }),
	TAIL_BOUND = table.freeze({ 14, 13, 14, 17, 20, 22 }),
	TAIL_LATE = 0.1,
	TAIL_RATE = 4.6,
	-- The wings: how far they come off its sides (0 to 1) at a gallop, and more on each bound.
	WING = 0.3,
	WING_BOUND = 0.27,
	WING_RATE = 26,
	WING_DAMP = 0.62,
	-- In the air: gathered in, its nose by its climb (degrees a stud a second, most).
	NOSE = 0.42,
	NOSE_MOST = 19,
	STROKE_FROM = 0.1,
	STROKE_TO = 0.6,
	-- Held lower than this share of its leg's length, a leg that stands lets the body down.
	REACH = 0.955,
	REACH_SWING = 0.93,
	-- In its rider's own eyes: neck and head laid down and ahead, standing more, and its heaves this much smaller.
	DUCK = table.freeze({ -45, -32, 6, 30 }),
	DUCK_STANDING = 1.3,
	CALM = 0.68,
})
-- A fall ridden: up, fwd, elbow, over, off, fan, bend, roll (dragon_rig.py GLIDE, a little higher and wider), the cup of a
-- landing or a hard stop, and half off its sides, as they are on a bound.
local GLIDING = { 24, 6, 26, 6, 30, 1, 12, 0 }
local CUPPED = { 34, 26, 40, 24, 30, 1, 22, 0 }

local YoungRow = { STROKE_SECONDS = 0.3 }

local LINKS_Y, LINKS_Z = table.create(7, 0), table.create(7, 0)
do
	local chain = { "Hips", "Spine", "Chest", "Neck1", "Neck2", "Neck3", "Neck4", "Head" }
	for index = 1, 7 do
		local a, b = (BONE[chain[index]] - 1) * 3, (BONE[chain[index + 1]] - 1) * 3
		LINKS_Y[index], LINKS_Z[index] = HEADS[b + 2] - HEADS[a + 2], HEADS[b + 3] - HEADS[a + 3]
	end
end

-- The skull's height over the chest's joint with these pitches (the chest's in the world), and how fast it goes up as the
-- neck's first two do (studs a degree).
local function headHeight(chest: number, n1: number, n2: number, n3: number, n4: number): (number, number)
	local a = math.rad(chest)
	local z = LINKS_Y[3] * math.sin(a) + LINKS_Z[3] * math.cos(a)
	a += math.rad(n1)
	local s, c = math.sin(a), math.cos(a)
	z += LINKS_Y[4] * s + LINKS_Z[4] * c
	local goes = LINKS_Y[4] * c - LINKS_Z[4] * s
	a += math.rad(n2)
	s, c = math.sin(a), math.cos(a)
	z += LINKS_Y[5] * s + LINKS_Z[5] * c
	goes += 2 * (LINKS_Y[5] * c - LINKS_Z[5] * s)
	a += math.rad(n3)
	s, c = math.sin(a), math.cos(a)
	z += LINKS_Y[6] * s + LINKS_Z[6] * c
	goes += 2 * (LINKS_Y[6] * c - LINKS_Z[6] * s)
	a += math.rad(n4)
	s, c = math.sin(a), math.cos(a)
	z += LINKS_Y[7] * s + LINKS_Z[7] * c
	goes += 2 * (LINKS_Y[7] * c - LINKS_Z[7] * s)
	return z, goes * math.pi / 180
end

-- A loop through keys { share of the round, value }, never past one, as a table read straight.
local FINE = 128
local function loop(keys: { { number } }): { number }
	local round = {}
	for turn = -1, 1 do
		for _, key in keys do
			table.insert(round, { key[1] + turn, key[2] })
		end
	end
	local curve, values = Maths.Curve(round), table.create(FINE + 1)
	for index = 0, FINE do
		values[index + 1] = Maths.Along(curve, index / FINE)
	end
	return values
end

local function read(from: { number }, phase: number): number
	local x = (phase % 1) * FINE
	local index = math.floor(x)
	local a = from[index + 1]
	return a + ((from[index + 2] or a) - a) * (x - index)
end

-- What a gallop does to the body round one stride. It is let down fast onto each pair of feet and comes up slower; the hind
-- legs' drive opens the back in a third of the round and it is gathered again in the rest, the ribs a moment after the loins.
local HEAVE =
	loop({ { 0.13, -1 }, { 0.21, -0.55 }, { 0.37, 1 }, { 0.49, 0.05 }, { 0.59, -1 }, { 0.68, -0.6 }, { 0.88, 0.9 } })
-- The shoulders' own: down sooner, for a hand is set down well ahead and its arm is short.
local BREAST = loop({
	{ 0.12, -0.7 },
	{ 0.2, -0.1 },
	{ 0.32, 1 },
	{ 0.45, -0.4 },
	{ 0.54, -0.72 },
	{ 0.64, -0.55 },
	{ 0.86, 0.75 },
})
local LOINS =
	loop({ { 0.06, 0.9 }, { 0.18, 0.1 }, { 0.32, -1 }, { 0.45, -0.82 }, { 0.61, -0.1 }, { 0.79, 0.7 }, { 0.93, 1 } })
local RIBS = loop({ { 0.03, 1 }, { 0.2, 0.35 }, { 0.38, -1 }, { 0.5, -0.45 }, { 0.65, 0.2 }, { 0.87, 0.92 } })

local function over(phase: number, at: number, times: number): number
	return math.cos(TAU * times * (phase - at))
end

-- (Utils/springStep's own steps, here for the many of them a frame.)
local function spring(x: number, v: number, to: number, rate: number, damp: number, dt: number): (number, number)
	local steps = math.max(1, math.ceil(dt * rate * 2))
	local h = dt / steps
	for _ = 1, steps do
		v += (rate * rate * (to - x) - 2 * damp * rate * v) * h
		x += v * h
	end
	return x, v
end

-- What it does about where it goes, a moment late each: its springs.
function YoungRow.Body(s: any, dt: number)
	s.Dip, s.DipSpeed = spring(s.Dip, s.DipSpeed, 0, 14, 0.5, dt)
	s.Bank, s.BankSpeed = spring(
		s.Bank,
		s.BankSpeed,
		-math.clamp(s.Turning / 2.2, -1.2, 1.2) * Tune.LEAN * (0.25 * s.Walk + 0.55 * s.Trot + s.Gallop),
		10,
		0.8,
		dt
	)
	-- Setting off it sits back on its hind legs and throws its chest up; stopping, its hips go down and its hands take it.
	s.Surge, s.SurgeSpeed = spring(
		s.Surge,
		s.SurgeSpeed,
		math.clamp(s.Along, -1.2, 1) * 0.6,
		if s.Surge < 0 then 10 else 13,
		if s.Going > 0.5 then 0.55 else 0.42,
		dt
	)
	s.Side, s.SideSpeed = spring(s.Side, s.SideSpeed, math.clamp(s.Across, -1, 1), 11, 0.6, dt)
	s.Fore, s.ForeSpeed = spring(s.Fore, s.ForeSpeed, math.clamp(s.Turning * 5, -13, 13), 12, 0.9, dt)
	s.Aft, s.AftSpeed = spring(s.Aft, s.AftSpeed, math.clamp(-s.Turning * 4, -11, 11), 7, 0.8, dt)

	-- Its weight goes over the feet that stand.
	local x, y, count = 0, 0, 0
	for _, foot in s.Feet do
		if foot.IsUp then continue end
		x += foot.BX - foot.RestX
		y += foot.BY - foot.RestY
		count += 1
	end
	local still = 1 - s.Going
	if count > 0 then
		x, y = math.clamp(x / count * 0.5, -0.8, 0.8) * still, math.clamp(y / count * 0.35, -0.8, 0.8) * still
	end
	s.ShiftX, s.ShiftXSpeed = spring(s.ShiftX, s.ShiftXSpeed, x + s.LeanX * still, 7.5, 0.9, dt)
	s.ShiftY, s.ShiftYSpeed = spring(s.ShiftY, s.ShiftYSpeed, y, 8, 0.9, dt)

	-- The head first: on its rider's look, and ahead of every turn.
	local look = math.deg(s.Off) * (1 - 0.35 * s.Gallop)
		+ s.LookX * still * (1 - 0.6 * s.Duck)
		+ math.clamp(s.Turning * Tune.LEAD, -Tune.LEAD_MOST, Tune.LEAD_MOST)
	look = math.clamp(look, -Tune.NECK_MOST, Tune.NECK_MOST)
	for index = 1, 5 do
		s.Neck[index], s.NeckSpeed[index] =
			spring(s.Neck[index], s.NeckSpeed[index], look * Tune.NECK_SHARE[index], Tune.NECK_RATE[index], 0.9, dt)
	end
	s.LookUp, s.LookUpSpeed = spring(s.LookUp, s.LookUpSpeed, s.LookY * still, 8, 0.9, dt)
	s.Tilt, s.TiltSpeed = spring(s.Tilt, s.TiltSpeed, s.TiltTo * still - math.clamp(s.Turning * 2.5, -9, 9), 9, 0.8, dt)

	-- The tail in the world, each length after the one before it.
	local before = s.Face + math.rad(s.Aft)
	local rate = Tune.TAIL_RATE + 1.4 * s.Going
	local wave = 1.5 - 0.7 * s.Going
	for index = 1, 6 do
		local way = before + math.rad(2.4 + index) * math.sin(TAU * s.Time / 4.6 - 0.62 * (index - 1)) * wave
		local d = wrap(way - s.TailWay[index])
		s.TailSpeed[index] += (rate * rate * d - 1.5 * rate * s.TailSpeed[index]) * dt
		s.TailWay[index] += s.TailSpeed[index] * dt
		local bent = 24 * math.tanh(math.deg(wrap(s.TailWay[index] - before)) / 24)
		before += math.rad(bent)
		s.TailWay[index] = before
		s.Tail[index] = bent
	end

	-- The wings are thrown up by each bound and fall after it; a turn, a stop and backing off open them.
	local bound = Tune.WING * s.Gallop
		+ Tune.WING_BOUND * s.Gallop * over(s.Phase, 0.36, 1)
		+ (0.09 + 0.05 * over(s.Phase, 0.2, 2)) * s.Trot
		+ 0.05 * s.Walk
		+ 0.3 * s.Back * s.Going
		+ 0.85 * s.Brake
		+ s.Shrug
	bound *= 1 - 0.6 * s.Duck
	local outer = math.clamp(s.Turning / 3, -1, 1) * s.Going * 0.16
	for wing = 1, 2 do
		local way = if wing == 1 then -1 else 1
		local to = math.max(0, bound + outer * way * -1)
		s.Wing[wing], s.WingSpeed[wing] =
			spring(s.Wing[wing], s.WingSpeed[wing], to, Tune.WING_RATE - 3 * wing, Tune.WING_DAMP, dt)
	end
end

local function trunk(s: any, r: { number })
	-- Off the floor there is no stride: its body is the jump's.
	local floor = 1 - s.Flying
	local p, walk, trot, gallop = s.Phase, s.Walk * floor, s.Trot * floor, s.Gallop * floor
	local calm = 1 - Tune.CALM * s.Duck
	local big = s.Bound * calm
	local still = (1 - s.Going) * floor

	local air = Tune.GALLOP_AIR * read(HEAVE, p)
	local hips = (-Tune.GALLOP_HIPS * over(p, 0.13, 1) + air) * gallop * big
		- Tune.TROT_HEAVE * over(p, 0.19, 2) * trot * calm
		- Tune.WALK_HIPS * over(p, 0.07, 2) * walk
	local chest = (-Tune.GALLOP_CHEST * over(p, 0.61, 1) + Tune.GALLOP_AIR * read(BREAST, p)) * gallop * big
		- 1.1 * Tune.TROT_HEAVE * over(p, 0.22, 2) * trot * calm
		- Tune.WALK_CHEST * over(p, 0.3, 2) * walk
	local fold = 2.5 * over(p, 0.45, 2) * trot * calm
	local driven = Tune.FOLD * gallop * big

	-- Setting off, stopping, landing.
	local surge = s.Surge
	local pushed, braked = math.max(0, surge), 1.5 * math.tanh(math.max(0, -surge) / 1.5)
	hips += -0.8 * pushed - 1.4 * braked
	chest += 0.6 * pushed + 0.05 * braked
	-- Stretched going up, gathered to come down.
	fold += -7 * pushed + 9 * braked + (3 - 13 * s.Rise) * s.Flying
	local low = Tune.LOW[1] * walk + Tune.LOW[2] * trot + Tune.LOW[3] * gallop + 0.35 * s.Back * s.Going
	low += 0.22 * math.min(1, math.abs(s.Turning) / 2.5)
	local dip = s.Dip
	if dip < -0.9 then dip = -0.9 - 0.5 * math.tanh((-dip - 0.9) / 0.5) end

	-- It breathes as it stands.
	local breath = math.sin(TAU * s.Time / 2.9)
	hips += 0.05 * still * breath
	chest += 0.13 * still * math.sin(TAU * s.Time / 2.9 - 0.35)

	-- Pitches that put hips and shoulders at those heights, the back folded by `fold`.
	local spine, up = -0.85 * (fold + driven * read(LOINS, p)), -1.05 * (fold + driven * read(RIBS, p))
	local pitch = math.deg((chest - hips) / TRUNK)
	local tilt = pitch - (spine * (TO_CHEST + TO_ARM) + up * TO_ARM) / TRUNK
	-- However much comes at once, it is never so low that its legs fold to nothing.
	local down = hips - low + dip
	if down < -Tune.CROUCH then down = -Tune.CROUCH - 0.5 * math.tanh((-Tune.CROUCH - down) / 0.5) end
	r[Z] += down
	r[HIPS], r[SPINE], r[CHEST] = r[HIPS] + tilt, r[SPINE] + spine, r[CHEST] + up
	r[Y] += s.ShiftY + 0.25 * over(p, 0.95, 1) * gallop * big - 0.35 * pushed + 0.6 * braked

	-- Side to side: over the feet that stand, the chest turned with the hand that reaches.
	local lead = s.Lead * gallop * calm
	r[X] += s.ShiftX - 0.3 * over(p, 0.52, 1) * walk - 0.35 * s.Side
	local roll = 3.5 * over(p, 0.33, 1) * walk
	r[BANK] = roll + s.Bank + 2.5 * s.ShiftX - 6 * s.Side + 2.2 * lead * over(p, 0.12, 1)
	r[CROLL] = 7.5 * over(p, 0.54, 1) * walk
		- roll
		+ 2 * s.ShiftX
		+ 3 * over(p, 0.75, 1) * trot
		+ 4.5 * lead * over(p, 0.5, 1)
	r[HYAW] = -5 * over(p, 0.03, 1) * walk - 4 * over(p, 0.03, 1) * trot + s.Aft + 4 * lead * over(p, 0, 1)
	r[CYAW] = 13 * over(p, 0.06, 1) * walk + 10 * over(p, 0.06, 1) * trot + s.Fore - s.Aft - 8 * lead * over(p, 0.47, 1)

	-- The neck laid forward by its pace, giving as the chest heaves so that the skull goes with a part of it, late.
	local a, b, c = Tune.NECK_WALK, Tune.NECK_TROT, Tune.NECK_GALLOP
	local reach = 5 * over(p, 0.42, 1) * gallop * big
	local n1 = r[N1]
		+ a[1] * walk
		+ b[1] * trot
		+ c[1] * (gallop + 0.7 * s.Flying)
		+ 0.7 * still * breath
		+ 0.45 * s.LookUp
	local n2 = r[N2] + a[2] * walk + b[2] * trot + c[2] * (gallop + 0.7 * s.Flying) + 0.25 * s.LookUp
	local n3 = r[N3] + a[3] * walk + b[3] * trot + c[3] * (gallop + 0.7 * s.Flying) - reach
	local n4 = r[N4] + a[4] * walk + b[4] * trot + c[4] * (gallop + 0.7 * s.Flying) + reach
	local rest = headHeight(0, n1, n2, n3 + reach, n4 - reach)
	-- The chest's joint heaves with the shoulders, near enough.
	local heave = chest + dip
	local want = rest + s.HeadHeave - heave
	local turned = r[HIPS] + r[SPINE] + r[CHEST]
	local give = 0
	for _ = 1, 2 do
		local now, goes = headHeight(turned, n1 + give, n2 + give, n3, n4)
		give += math.clamp((want - now) / math.max(goes, 0.03), -14, 14)
	end
	-- (Its rider's own view holds its back still: there the head stays with the back.)
	give = 32 * math.tanh(give / 32) * (1 - 0.9 * s.Duck)
	s.HeadTo = heave * Tune.HEAD_GOES
	r[N1], r[N2], r[N3], r[N4] = n1 + give, n2 + give, n3, n4
	r[AIM] = -4
		- 2 * walk
		- 3 * trot
		- 5 * gallop
		+ (Tune.NOD * over(p, 0.3, 1) * gallop * big + 2 * over(p, 0.42, 2) * trot + 2.2 * over(p, 0.05, 2) * walk)
		+ s.LookUp
		+ 5 * pushed
		- 9 * braked
		- 7 * s.Flying
		+ dip * 4

	for index = 1, 6 do
		local late = Tune.TAIL_LATE * (index - 1)
		r[T1 + index - 1] += Tune.TAIL_CARRY[index] * (gallop + 0.7 * trot + 0.3 * walk) + Tune.TAIL_BOUND[index] * over(
			p,
			0.44 + late,
			1
		) * gallop * big + (1.5 + 0.5 * index) * over(p, 0.3 + late, 2) * trot + (0.8 + 0.4 * index) * over(
			p,
			0.12 + late,
			2
		) * walk + (3 + index) * (1.2 * braked - pushed)
	end
end

local function wings(s: any, r: { number })
	for wing, o in WINGS do
		local share = math.clamp(s.Wing[wing], -0.04, 0.95)
		-- Off its sides and up, the fan opening after the arm.
		r[o + 8] = 1 - share
		r[o] += 26 * share
		r[o + 1] -= 18 * share
		r[o + 5] += 0.3 * share
		r[o + 6] = -10 - math.clamp(s.WingSpeed[wing] * 2.5, -14, 14)
	end

	local open = s.Open
	if open <= 0.004 then return end
	local stroke, own = s.WingRow, s.AirFor
	local through = math.clamp(own / YoungRow.STROKE_SECONDS, 0, 1)
	Clip.Read(
		Clip.Get("Fly"),
		(Tune.STROKE_FROM + (Tune.STROKE_TO - Tune.STROKE_FROM) * through) * BigTune.BEAT,
		true,
		stroke
	)
	local onto = if s.IsAir then smooth((own - YoungRow.STROKE_SECONDS * 0.85) / 0.2) else 1
	local flutter = onto * 2.4 * math.sin(s.Time * 34)
	for side, o in WINGS do
		for channel = 0, 7 do
			local value = stroke[o + channel]
			value += (GLIDING[channel + 1] - value) * onto
			value += (CUPPED[channel + 1] - value) * s.Cup
			r[o + channel] += (value - r[o + channel]) * math.min(1, open * 1.35)
		end
		r[o] += flutter * (if side == 1 then 1 else 0.7)
		r[o + 6] += flutter * 2
		r[o + 8] *= 1 - smooth(open * 1.15)
	end
end

local function legs(s: any, r: { number })
	local slope = math.deg(s.Slope)
	for _, foot in s.Feet do
		local o, isHand = foot.At, foot.IsHand
		local pitch, toes = foot.Pitch, if isHand then foot.Pitch else foot.Toes
		-- As high as its claws need, hanging as they do, or as it is carried: whichever is more, with no corner.
		local claws = Tune.CLAWS * math.max(0, -math.sin(math.rad(toes)))
		local lift = math.max(foot.Lift, 0)
		r[o] = -foot.BX * foot.Side
		r[o + 1] = foot.BY
		r[o + 2] = (if isHand then HAND_Z else TOES_Z)
			+ (lift * lift * lift + claws * claws * claws) ^ (1 / 3)
			+ (foot.Floor - s.Ground)
		-- A hand that stands rolls off over its fingers: the wrist goes up and on.
		if isHand and not foot.IsUp then
			r[o + 1] += (1 - math.cos(math.rad(math.min(0, pitch)))) * PALM
		end
		r[o + 3], r[o + 5] = pitch + slope, toes + slope
		r[o + 4] = -math.deg(foot.BYaw) * foot.Side
		r[o + 12], r[o + 6], r[o + 13] = 0, 0, 1
	end
end

-- From a hind foot's heel to its ball as it is turned (none for a hand: its wrist is what is placed).
local function heel(r: { number }, o: number, isHand: boolean): (number, number, number)
	if isHand then return 0, 0, 0 end
	local yaw, pitch = math.rad(r[o + 4]), math.rad(r[o + 3])
	local y = math.cos(pitch) * BACK_Y - math.sin(pitch) * BACK_Z
	return math.cos(yaw) * BACK_X - math.sin(yaw) * y,
		math.sin(yaw) * BACK_X + math.cos(yaw) * y,
		math.sin(pitch) * BACK_Y + math.cos(pitch) * BACK_Z
end

-- No leg is ever straight: one that stands lets the body down to it, one that swings is drawn in.
local function reach(s: any, r: { number }, dt: number)
	local pose, poles = s.Pose, s.Poles
	Pose.Trunk(pose, r)
	local g, place = pose.Turn, pose.Place
	local need = 0
	local soon = 1 - math.exp(-55 * dt)
	for index, foot in s.Feet do
		local o, isHand, mirror = foot.At, foot.IsHand, -foot.Side
		local p = (LEG_ROOTS[index] - 1) * 3
		local parent = if isHand then BONE.Chest else BONE.Hips
		local i, q = (parent - 1) * 9, (parent - 1) * 3
		local ox, oy, oz = Pose.OFFSETS[p + 1], Pose.OFFSETS[p + 2], Pose.OFFSETS[p + 3]
		local rootX = (place[q + 1] + g[i + 1] * ox + g[i + 2] * oy + g[i + 3] * oz) * mirror
		local rootY = place[q + 2] + g[i + 4] * ox + g[i + 5] * oy + g[i + 6] * oz
		local rootZ = place[q + 3] + g[i + 7] * ox + g[i + 8] * oy + g[i + 9] * oz
		local backX, backY, backZ = heel(r, o, isHand)
		local long = if isHand then Pose.ARM else Pose.LEG
		local dx, dy, dz = r[o] - backX - rootX, r[o + 1] - backY - rootY, r[o + 2] - backZ - rootZ
		local far = math.sqrt(dx * dx + dy * dy + dz * dz)
		-- (With the body let down as it is by now.)
		local let = dz + math.max(0, s.Sink)
		foot.Taut = math.sqrt(dx * dx + dy * dy + let * let) / long
		if foot.IsUp then
			-- Never folded to nothing: with no room under it, it is lifted less and its paw folds less.
			local least = 0.44 * long
			local flat = dx * dx + dy * dy
			local near = math.clamp((far - least) / (0.25 * least), -1, 1)
			local to = math.max(far, least) + 0.0625 * least * (1 - math.abs(near)) ^ 2
			local fall = dz + math.sqrt(math.max(to * to - flat, 0))
			local rest = (if isHand then HAND_Z else TOES_Z) + foot.Floor - s.Ground
			local raised = r[o + 2] - rest
			if fall > 1e-3 and raised > 1e-3 then
				local lifts = raised * math.max(0, 1 - 0.5 * fall / raised) ^ 2
				-- (Its claws hang no lower than that leaves room for.)
				local hangs = math.deg(math.asin(math.min(1, lifts / Tune.CLAWS)))
				local share = if -r[o + 5] > hangs then hangs / -r[o + 5] else 1
				share += (1 - share) * s.Flying
				r[o + 3] *= share
				r[o + 5] *= share
				r[o + 2] = rest + lifts
				backX, backY, backZ = heel(r, o, isHand)
				dx, dy, dz = r[o] - backX - rootX, r[o + 1] - backY - rootY, r[o + 2] - backZ - rootZ
				far = math.sqrt(dx * dx + dy * dy + dz * dz)
			end
		end
		-- Its middle joint a quarter round from the way the leg lies, elbows back and knees ahead: with a leg flung out behind it
		-- a fixed way would lie along it, and the elbow flipped over.
		local k3 = index * 3 - 3
		-- (Drawn up by its own hip it is taken to hang: which way it lies there turns right round in a frame.)
		local hung = dz - math.max(0, 2.2 - math.sqrt(dy * dy + dz * dz))
		local tall = math.sqrt(dy * dy + hung * hung)
		local ly, lz = dy / tall, hung / tall
		if isHand then
			ly, lz = lz, -ly
		else
			ly, lz = -lz, ly
		end
		-- And out to its side, the less the more the leg itself goes that way (along it, it says nothing and the knee flips). Where a
		-- knee goes by an elbow, the knee is let out and the elbow drawn in.
		local close = Feet.Close(s, foot, foot.BY)
		local out = if isHand then -0.3 + 0.72 * close else -0.38 - 0.6 * close
		local lies = out * dx / (far * far)
		poles[k3 + 1] += (out - lies * dx - poles[k3 + 1]) * soon
		poles[k3 + 2] += (ly - lies * dy - poles[k3 + 2]) * soon
		poles[k3 + 3] += (lz - lies * dz - poles[k3 + 3]) * soon
		-- (For one about to land it goes down ahead of it: met late, the paw would hang short of its place for a frame or two.)
		local due = if foot.IsUp then smooth((foot.Way - 0.82) / 0.18) else 1
		if due > 0 then
			local flat = dx * dx + dy * dy
			local fall = if foot.IsUp
				then backZ + rootZ - (if isHand then HAND_Z else TOES_Z) - foot.Floor + s.Ground
				else -dz
			need = math.max(need, due * (fall - math.sqrt(math.max(0.05, (Tune.REACH * long) ^ 2 - flat))))
		end
		if not foot.IsUp then continue end
		local most = Tune.REACH_SWING * long
		if far > most * 0.92 then
			local from = most * 0.92
			local to = from + (most * 1.05 - from) * math.tanh((far - from) / (most * 1.05 - from))
			-- (As it lands it is where it will stand.)
			local k = (to / far - 1) * smooth((1 - foot.Way) * 6) * smooth(foot.Way * 9)
			r[o] += dx * k
			r[o + 1] += dy * k
			r[o + 2] += dz * k
		end
	end
	if s.IsAir then need = 0 end
	s.Sink, s.SinkSpeed = spring(s.Sink, s.SinkSpeed, math.min(need, 1.2), if need > s.Sink then 34 else 12, 1, dt)
	r[Z] -= math.max(0, s.Sink)
end

function YoungRow.Make(s: any, dt: number)
	local r = s.Row
	table.move(BASE, 1, CHANNELS, 1, r)
	trunk(s, r)
	s.HeadHeave, s.HeadSpeed = spring(s.HeadHeave, s.HeadSpeed, s.HeadTo, 20, 0.8, dt)
	wings(s, r)
	if s.Fire.Age < 90 then
		-- Half of the big one's breath.
		local before = s.Before
		table.move(r, 1, CHANNELS, 1, before)
		Row.Breathe(s, r, s.Walk)
		for index, was in before do
			r[index] = was + (r[index] - was) * 0.5
		end
	end
	r[IX.fire] = Fire.Burning(s.Fire)

	r[HIPS] += s.Nose
	r[AIM] += s.Nose * 0.35
	-- Uphill it pitches up about its hips, which stand behind its middle.
	if s.Slope ~= 0 then
		r[HIPS] += math.deg(s.Slope)
		r[Z] += HEADS[(BONE.Hips - 1) * 3 + 2] * math.tan(s.Slope)
		r[AIM] += math.deg(s.Slope) * 0.5
	end
	for index = 1, 5 do
		r[L1 + index - 1] = s.Neck[index]
	end
	for index = 1, 6 do
		r[S1 + index - 1] = s.Tail[index]
	end
	legs(s, r)
	reach(s, r, dt)

	local duck = s.Duck
	if duck <= 0.002 then return end
	local lower = duck * (Tune.DUCK_STANDING + (1 - Tune.DUCK_STANDING) * s.Going)
	for index, value in Tune.DUCK do
		r[N1 + index - 1] += value * lower
	end
end

YoungRow.NOSE, YoungRow.NOSE_MOST = Tune.NOSE, Tune.NOSE_MOST

return YoungRow
