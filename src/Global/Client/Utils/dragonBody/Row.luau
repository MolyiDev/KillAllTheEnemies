--!native
-- What the controller knows made a row of the dragon's pose (Rest.NAMES): its body on its own feet or a clip's, its wings, its
-- breath, its legs; then what is let go of from the state before, and the body let down so that no leg is ever straight.
local Clip = require(script.Parent.Clip)
local Feet = require(script.Parent.Feet)
local Fire = require(script.Parent.Fire)
local Maths = require(script.Parent.Maths)
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)
local State = require(script.Parent.State)
local Tune = require(script.Parent.Tune)

type TState = State.TState

local Row = {}

local along, between, smooth, softly, wrap = Maths.Along, Maths.Between, Maths.Smooth, Maths.Softly, Maths.Wrap
local pull, blow = Fire.Pull, Fire.Blow
local IX, BONE, HEADS, BASE, FLY, STILL = Pose.IX, Pose.BONE, Rest.HEADS, Rest.BASE, Rest.FLY, Rest.STILL
local TAU = 2 * math.pi
local CHANNELS = #Rest.NAMES
local X, Y, Z, HIPS, BANK, SPINE, CHEST = IX.x, IX.y, IX.z, IX.hips, IX.bank, IX.spine, IX.chest
local N1, N2, N3, N4, AIM, JAW, TONGUE = IX.n1, IX.n2, IX.n3, IX.n4, IX.aim, IX.jaw, IX.tongue
local T1, S1, L1, FIRE, CROLL, CYAW, HYAW = IX.t1, IX.s1, IX.l1, IX.fire, IX.croll, IX.cyaw, IX.hyaw
local WING_AT = { IX.Lup, IX.Rup }
-- From a wing's first channel: up, fwd, elbow, over, off, fan, bend, roll (furl is the ninth).
local BRACED = { 34, -10, 60, -6, 46, 0.74, -10, 0 }
local TUCKS = { 7, 8, 9, 10, 11 }
local OPEN = Maths.Curve({ { -0.5, 0 }, { 0.05, 0 }, { 1, 36 }, { 1.12, 40 }, { 2, 40 } })
local TAIL_TURN = { 3, 2, 1, 0, 0, 0 }
local TAIL_RUN = { 7, 6, 4, 0, -4, -6 }
local TAIL_BOUND = { 3, 4, 5, 6, 7, 8 }
local TAIL_WALK = { 1.2, 1.2, 1.6, 2, 2.4, 3 }
local TAIL_BLOW = { 9, 7, 2, -6, -9, -12 }
local TAIL_PULL = { 4, 3, 0, 0, 3, 5 }
local TAIL_BANK = { 0.4, 0.8, 1.2, 1.6, 2, 2 }
local HAND_ON = Tune.WALK_ON[1]
local HAND_Z, TOES_Z = Feet.HAND_Z, Feet.TOES_Z

-- The channels of its body, of its wings, of how its legs hang: what a new state is eased into.
local BODY: { number }, ALL: { number }, ALL_AND_TUCK: { number } = {}, {}, {}
for index, name in Rest.NAMES do
	local isLeg = index >= IX.HLx
	local isWing = index >= IX.Lup and not isLeg
	if name == "travel" or name == "fire" then continue end
	if isLeg then
		if table.find(TUCKS, (index - IX.HLx) % 14) then table.insert(ALL_AND_TUCK, index) end
		continue
	end
	if not isWing then table.insert(BODY, index) end
	table.insert(ALL, index)
	table.insert(ALL_AND_TUCK, index)
end
Row.BODY, Row.ALL, Row.ALL_AND_TUCK = BODY, ALL, ALL_AND_TUCK

local flyFirst: { number }? = nil

-- From hips to skull: each joint's place from the last, ahead and up.
local LINKS_Y, LINKS_Z = table.create(7, 0), table.create(7, 0)
do
	local chain = { "Hips", "Spine", "Chest", "Neck1", "Neck2", "Neck3", "Neck4", "Head" }
	for index = 1, 7 do
		local a, b = (BONE[chain[index]] - 1) * 3, (BONE[chain[index + 1]] - 1) * 3
		LINKS_Y[index], LINKS_Z[index] = HEADS[b + 2] - HEADS[a + 2], HEADS[b + 3] - HEADS[a + 3]
	end
end

-- The skull's height over the hips' joint with these pitches, `more` on the neck's first two.
local function headHeight(
	hips: number,
	spine: number,
	chest: number,
	n1: number,
	n2: number,
	n3: number,
	n4: number
): number
	local a = math.rad(hips)
	local z = LINKS_Y[1] * math.sin(a) + LINKS_Z[1] * math.cos(a)
	a += math.rad(spine)
	z += LINKS_Y[2] * math.sin(a) + LINKS_Z[2] * math.cos(a)
	a += math.rad(chest)
	z += LINKS_Y[3] * math.sin(a) + LINKS_Z[3] * math.cos(a)
	a += math.rad(n1)
	z += LINKS_Y[4] * math.sin(a) + LINKS_Z[4] * math.cos(a)
	a += math.rad(n2)
	z += LINKS_Y[5] * math.sin(a) + LINKS_Z[5] * math.cos(a)
	a += math.rad(n3)
	z += LINKS_Y[6] * math.sin(a) + LINKS_Z[6] * math.cos(a)
	a += math.rad(n4)
	return z + LINKS_Y[7] * math.sin(a) + LINKS_Z[7] * math.cos(a)
end

-- A state begins from the row the last one left, with its speed: what is between them is let go of over some seconds.
function Row.Begin(s: TState, seconds: number, which: { number })
	for _, index in which do
		s.LeftFor[index] = 0
	end
	s.FreshFor, s.FreshWhich = seconds, which
end

function Row.Settle(s: TState, dt: number)
	local r, last, prev = s.Row, s.Last, s.Prev
	local from, speed, at, long = s.LeftFrom, s.LeftSpeed, s.LeftAt, s.LeftFor
	local which = s.FreshWhich
	if which and s.HasLast then
		for _, index in which do
			local v = (last[index] - prev[index]) / dt
			from[index] = last[index] + v * dt - r[index]
			speed[index] = math.clamp(v, -400, 400)
			at[index] = 0
			long[index] = s.FreshFor
		end
		s.FreshWhich = nil
		s.LeftCount = 1
	end
	if s.LeftCount > 0 then
		local count = 0
		for index = 1, CHANNELS do
			local seconds = long[index]
			if seconds == 0 then continue end
			local u = at[index] / seconds
			if u >= 1 then
				long[index] = 0
				continue
			end
			count += 1
			local x, v = from[index], speed[index]
			-- Out of x at speed v to rest, never the other way first.
			if x * v >= 0 and math.abs(x) >= 1e-6 then v = 0 end
			local most = 4.5 * math.abs(x) / seconds
			local c = math.clamp(v, -most, most) * seconds
			local u3 = u * u * u
			r[index] += x + c * u + ((-10 * x - 6 * c) + ((15 * x + 8 * c) + (-6 * x - 3 * c) * u) * u) * u3
			at[index] += dt
		end
		s.LeftCount = count
	end

	-- The two rows change places: nothing is made.
	s.Last, s.Prev = prev, last
	table.move(r, 1, CHANNELS, 1, prev)
	if not s.HasLast then table.move(r, 1, CHANNELS, 1, last) end
	s.HasLast = true
end

local function over(phase: number, at: number, times: number): number
	return math.cos(TAU * times * (phase - at))
end

local function groundRow(s: TState, r: { number }, walk: number, run: number, stride: number)
	local p, pace, turn = s.Phase, s.Pace, s.Turn
	local turned = math.abs(turn)
	local midHand = HAND_ON + between(pace, Tune.GAITS.PACE, Tune.GAITS.HAND) / 2
	local midHind = between(pace, Tune.GAITS.PACE, Tune.GAITS.HIND) / 2
	local quick = 1 + 0.25 * smooth((pace - 4) / 4)
	-- Two weights that bounce: twice a round walking, each a moment after its own feet; once a round in the bound, the chest
	-- low as the hands take it, high as the hind legs have thrown it. Fold: its back rounded, the hind feet under it.
	local hips = -0.17 * over(p, 0.07, 2) * stride * quick + (0.42 * over(p, 0.53, 1) + 0.22 * over(p, 0.72, 1)) * run
	local chest = -0.27 * over(p, HAND_ON + 0.08, 2) * stride * quick
		+ (0.8 * over(p, 0.98, 1) + 0.22 * over(p, 0.72, 1)) * run
	local fold = over(p, 0.75, 1) * run
	local bobHips = math.deg((chest - hips) / 5.2) * 0.8 + 8 * fold
	local bobSpine = -7.5 * fold
	local bobChest = -1.6 * over(p, HAND_ON + 0.1, 2) * stride - 9 * fold
	local aside = math.min(1, turned)
	local surge = s.Surge
	local low = -0.4 * stride
		- 0.62 * run
		- 0.62 * math.min(1, turned * 1.3) * stride
		- aside * (0.38 + 0.5 * s.Bigness) * (1 - walk) * (1 - 0.65 * blow(s.Fire, 0))
	local keepHips = -0.8 * walk + (if surge > 0 then 0.2 else 0.28) * surge
	local keepSpine = 0.1 * surge
	local keepChest = -1.5 * stride - 0.5 * run + 0.14 * surge

	-- The neck gives as the body heaves, so the skull rides nearly level.
	local h, sp, ch = r[HIPS] + keepHips, r[SPINE] + keepSpine, r[CHEST] + keepChest
	local back = -6 * stride - 13 * run
	local n1, n2 = r[N1] + back, r[N2] + back
	local n3, n4 = r[N3] + stride + 4 * run, r[N4] + 5 * stride + 14 * run
	local level = headHeight(h, sp, ch, n1, n2, n3, n4)
	h += bobHips
	sp += bobSpine
	ch += bobChest
	local want = level + 0.22 * (hips + headHeight(h, sp, ch, n1, n2, n3, n4) - level) - hips
	local give = 0
	for _ = 1, 3 do
		local now = headHeight(h, sp, ch, n1 + give, n2 + give, n3, n4)
		local more = headHeight(h, sp, ch, n1 + give + 0.5, n2 + give + 0.5, n3, n4)
		give += math.clamp((want - now) * 0.5 / (more - now), -8, 8)
	end
	if low < 0 then low = -math.tanh(-low) end
	r[Z] += low + s.Dip + hips
	r[HIPS], r[SPINE], r[CHEST] = h, sp, ch
	r[N1], r[N2], r[N3], r[N4] = n1 + give, n2 + give, n3, n4
	r[AIM] = -4 - 3 * walk - 2 * math.min(1, math.abs(s.NeckSpeed[5]) / 60) - 2 * run

	r[Y] += 0.16 * over(p, HAND_ON + 0.3, 2) * stride + s.ShiftY - 0.035 * surge * (1 - run) + 0.4 * over(p, 0.1, 1) * run
	r[X] += (-0.3 * over(p, midHand, 1) - 0.14 * over(p, midHind, 1)) * stride + s.ShiftX - 0.3 * turn * run
	-- Down off a flight its wings are still out: its back rolls less until they lie.
	local free = (if s.State == "ground" then 1 else 0.25) * (1 - 0.75 * smooth(s.Brace / 0.25))
	local bank = 4.5 * over(p, midHind + 0.02, 1) * stride * free
	local lead = s.Lead * run
	r[BANK] = bank + s.Bank + 2.2 * s.ShiftX + 1.5 * lead * over(p, 0.45, 1)
	r[CROLL] = 8.5 * over(p, midHand + 0.01, 1) * stride * free
		- bank
		- turn * 3 * walk
		+ 2 * s.ShiftX
		+ 4.5 * lead * over(p, 0.46, 1)
	r[HYAW] = -6 * over(p, 0.03, 1) * stride + s.Aft + 3 * lead * over(p, 0.02, 1)
	r[CYAW] = 15 * over(p, 0.03, 1) * stride * free + s.Fore - s.Aft - 6 * lead * over(p, 0.45, 1)
	for index = 1, 6 do
		local i = index - 1
		r[T1 + i] += TAIL_TURN[index] * turned + (TAIL_RUN[index] + TAIL_BOUND[index] * math.cos(
			TAU * (p - 0.53 - 0.1 * i)
		)) * run + TAIL_WALK[index] * over(p, 0.12 + 0.06 * i, 2) * stride
	end

	-- It breathes as it stands.
	local breath = 1 - smooth(pace / 2)
	if breath == 0 then return end
	local w = TAU * s.Time / 3.5
	r[Z] += 0.08 * breath * math.sin(w)
	r[CHEST] += 0.95 * breath * math.sin(w - 0.09)
	r[N1] += 0.7 * breath * math.sin(w - 0.4)
	r[N2] -= 0.9 * breath * math.sin(w - 0.6)
	r[N3] -= 0.8 * breath * math.sin(w - 0.8)
end

local function breathe(s: TState, r: { number }, walk: number)
	local fire, air = s.Fire, s.Thrust
	local isAir = air > 0.5
	local g, b, p, t = pull(fire, 0, isAir), blow(fire, 0), Fire.Push(fire), fire.Age
	local lit = Fire.Burning(fire)
	local ground = 1 - air
	local still = (1 - 0.45 * walk) * (1 - 0.55 * math.min(1, math.abs(s.Turn)))
	local set = ground * still
	local nine = math.sin(TAU * 9 * t)
	r[Z] += (-0.6 * g - 0.95 * b) * set + 0.5 * b * air
	r[Y] += (-0.35 * g - 0.75 * p) * set
	r[HIPS] += (3 * g - 5 * b) * set + (1.5 * g + 2 * b) * air
	r[SPINE] += (4 * pull(fire, 0.02, false) - 2 * b) * set
	r[CHEST] += (7 * pull(fire, 0.03, false) - b) * set + (5 * g - 2 * b) * air
	r[N1] += (14 * g - 25 * b * still + 3 * p) * ground + (15 * g + 3 * b) * air
	r[N2] += (16 * pull(fire, 0.03, false) - 24 * blow(fire, 0.02) * still + 3 * p) * ground + (16 * g - 4 * blow(
		fire,
		0.03
	)) * air
	r[N3] += (-10 * pull(fire, 0.05, false) + blow(fire, 0.035)) * ground + (-6 * g - 14 * blow(fire, 0.03)) * air
	r[N4] += (-18 * pull(fire, 0.06, false) + 12 * blow(fire, 0.05) * still) * ground + (-14 * g - 12 * blow(fire, 0.05)) * air
	local off = fire.Off
	local raised = Tune.LIFTED * smooth((t - Fire.ON) / 0.55)
	if off then
		raised *= 1 - smooth((t - off - 0.05) / 0.4)
	end
	r[AIM] += (8 * pull(fire, 0.05, false) - 3 * blow(fire, 0.05)) * ground + (10 * g - 30 * blow(fire, 0.045) + raised) * air + 0.25 * lit * nine
	r[JAW] += along(OPEN, b) + lit * (1.2 * nine + 0.8 * math.sin(TAU * 14.3 * t + 0.7))
	r[TONGUE] += 10 * along(OPEN, blow(fire, 0.05)) / 34 + lit * (1.5 * math.sin(TAU * 9 * t + 2) + 3 * math.sin(
		TAU * 2.3 * t
	))
	for i = 0, 3 do
		r[N1 + i] += lit * (0.55 + 0.2 * i) * math.sin(TAU * 2.9 * t - 1.15 * i) * (if i % 2 == 1 then -1 else 1)
	end
	for index = 1, 6 do
		local i = index - 1
		r[T1 + i] += (TAIL_BLOW[index] * blow(fire, 0.05 + 0.03 * i) + TAIL_PULL[index] * pull(fire, 0.03 * i, false)) * set
	end
end

-- (The young one's lick of fire is laid over a row of its own: YoungRow.)
Row.Breathe = breathe

-- Laid, stirred by its going, half up to brace a breath; in the air the clip's, the outer one working harder in a turn.
local function wings(s: TState, r: { number }, run: number, stride: number)
	local isGround, isAir = s.State == "ground", s.State == "air"
	local clip = s.Clip
	local soft = 1 - 0.3 * blow(s.Fire, 0)
	for wing, o in WING_AT do
		local way = if wing == 1 then -1 else 1
		if not isGround then
			for channel = 0, 8 do
				r[o + channel] = clip[o + channel]
			end
			if not isAir then continue end
			-- Turning left the right wing is the outer.
			local outer = -s.Bank / Tune.BANK * way
			local size = soft * (1 + 0.13 * outer)
			r[o] = STILL[o] + (r[o] - STILL[o]) * size + 3 * math.abs(outer)
			r[o + 3] = STILL[o + 3] + (r[o + 3] - STILL[o + 3]) * size
			r[o + 5] = STILL[o + 5] + (r[o + 5] - STILL[o + 5]) * size
			r[o + 6] = STILL[o + 6] + (r[o + 6] - STILL[o + 6]) * size
			r[o + 2] -= 7 * math.abs(outer)
			r[o + 4] -= 8 * math.max(0, -outer)
			r[o + 1] += 4 * outer
			continue
		end
		local a = math.cos(TAU * (s.Phase - (if wing == 1 then 0.47 else 0.97) + 0.16)) * stride
		local b = math.cos(TAU * (s.Phase - 0.7)) * run
		r[o + 8] = 1 - (0.14 + 0.12 * a) * stride - (0.24 + 0.08 * b) * run
		r[o] += 5 * a + (6 + 5 * b) * run + 5 * s.Turn * way * run
		r[o + 6] = -10 - 7 * a - 6 * b
		local brace = math.clamp(s.Brace, 0, 1.1)
		if brace <= 1e-3 then continue end
		for channel = 0, 7 do
			r[o + channel] += (BRACED[channel + 1] - BASE[o + channel]) * brace
		end
		r[o + 8] *= 1 - smooth(brace / 0.3)
	end
end

local function legs(s: TState, r: { number })
	local state, at, clip = s.State, s.At, s.Clip
	local c, n = math.cos(s.Face), math.sin(s.Face)
	local slope = math.deg(s.Slope)
	-- Its legs go out as it loads to leap.
	local loaded = if state == "off" then 0.7 * smooth(at / 0.4) * (1 - smooth((at - 0.5) / 0.3)) else 0
	for _, foot in s.Feet do
		local o, isHand = foot.At, foot.IsHand
		if state == "ground" or state == "land" and at >= Tune.DROP or state == "off" and not foot.Gone then
			local dx, dy = foot.X - s.X, foot.Y - s.Y
			r[o] = -(c * dx + n * dy) * foot.Side
			r[o + 1] = -n * dx + c * dy
			r[o + 2] = (if isHand then HAND_Z else TOES_Z) + foot.Lift + (foot.Floor - s.Ground)
			if foot.IsUp then
				r[o + 2] += 1.7 * math.max(0, -math.sin(math.rad(foot.Toes)))
			end
			r[o + 3], r[o + 5] = foot.Pitch + slope, foot.Toes + slope
			r[o + 4] = -math.deg(wrap(foot.Yaw - s.Face)) * foot.Side
			r[o + 12] = (if isHand then 0.8 * s.Wide else 0)
				+ (if state == "off" then loaded elseif state == "land" then clip[o + 12] else 0)
			r[o + 6], r[o + 13] = 0, 1
			continue
		end
		if state ~= "off" then
			for channel = o, o + 13 do
				r[channel] = clip[channel]
			end
			if state == "land" then continue end
			r[o + 12], r[o + 6], r[o + 13] = 0, 1, 0
			continue
		end

		for channel = o, o + 13 do
			r[channel] = FLY[channel]
		end
		r[o + 12], r[o + 6] = loaded, 1
		local t = at - (foot.Gone :: number) + 1 / 60
		if t < 0.5 then
			local share, going = 1 - Maths.Smoother(t / 0.48), t * math.max(0, 1 - t / 0.2) ^ 2
			for index = 1, 5 do
				local z = FLY[o + 6 + index]
				r[o + 6 + index] = z + (foot.Hang[index] - z) * share + foot.HangSpeed[index] * going
			end
		end
		r[o + 13] = 1 - smooth(t / 0.42)
		if at <= 2.1 then continue end
		if not flyFirst then
			local first = table.clone(BASE) :: { number }
			Clip.Read(Clip.Get("Fly"), 0, true, first)
			flyFirst = first
		end
		local share = smooth((at - 2.1) / 0.2)
		for index = o + 7, o + 11 do
			r[index] += ((flyFirst :: { number })[index] - r[index]) * share
		end
	end
end

local LIMB_ROOTS = { BONE.UpperArm_L, BONE.UpperArm_R, BONE.Thigh_L, BONE.Thigh_R }
local BACK_Y = HEADS[(BONE.Toes_L - 1) * 3 + 2] - HEADS[(BONE.Foot_L - 1) * 3 + 2]
local BACK_Z = HEADS[(BONE.Toes_L - 1) * 3 + 3] - HEADS[(BONE.Foot_L - 1) * 3 + 3]
local BACK_X = HEADS[(BONE.Toes_L - 1) * 3 + 1] - HEADS[(BONE.Foot_L - 1) * 3 + 1]

-- No leg is ever straight. One that stands and is asked for more lets the body down to it; one that swings is drawn in.
local function reach(s: TState, r: { number }, dt: number)
	local pose = s.Pose
	Pose.Trunk(pose, r)
	local g, place = pose.Turn, pose.Place
	local need, must = 0, 0
	local rootRate, goesRate = 1 - 0.7 ^ (dt * 60), 1 - 0.78 ^ (dt * 60)
	for index, foot in s.Feet do
		local o, isHand, mirror = foot.At, foot.IsHand, -foot.Side
		local ground = foot.Floor - s.Ground
		if r[o + 6] > 0 then
			-- Let go of the floor, but never through it while the body is still low; its claws leave the floor last and never
			-- point into it.
			local carrier = if isHand then BONE.Chest else BONE.Hips
			local i, p = (carrier - 1) * 9, (carrier - 1) * 3
			local z = place[p + 3]
				+ g[i + 7] * (r[o + 7] * mirror - HEADS[p + 1])
				+ g[i + 8] * (r[o + 8] - HEADS[p + 2])
				+ g[i + 9] * (r[o + 9] - HEADS[p + 3])
			local low = (if isHand then HAND_Z + 0.25 else TOES_Z + 0.15) + ground - z
			local pitch = if isHand then o + 10 else o + 11
			local bent = r[HIPS] + (if isHand then r[SPINE] + r[CHEST] else 0)
			local room = math.max(0, (0.45 - low) / 4.2)
			local most = -math.deg(math.asin(math.min(1, room))) - 60 * math.max(0, room - 1)
			local now = r[pitch] + bent
			r[pitch] = now + softly((most - now) / 4) * 4 - bent
			if low > -0.5 then
				r[o + 9] += 0.12 * softly(low / 0.12)
			end
			continue
		end
		local p = (LIMB_ROOTS[index] - 1) * 3
		local parent = if isHand then BONE.Chest else BONE.Hips
		local i, q = (parent - 1) * 9, (parent - 1) * 3
		local ox, oy, oz = Pose.OFFSETS[p + 1], Pose.OFFSETS[p + 2], Pose.OFFSETS[p + 3]
		local rootX = (place[q + 1] + g[i + 1] * ox + g[i + 2] * oy + g[i + 3] * oz) * mirror
		local rootY = place[q + 2] + g[i + 4] * ox + g[i + 5] * oy + g[i + 6] * oz
		local rootZ = place[q + 3] + g[i + 7] * ox + g[i + 8] * oy + g[i + 9] * oz
		if foot.HasRoot then
			foot.RootX += (rootX - foot.RootX) * rootRate
			foot.RootY += (rootY - foot.RootY) * rootRate
			foot.RootZ += (rootZ - foot.RootZ) * rootRate
		else
			foot.HasRoot = true
			foot.RootX, foot.RootY, foot.RootZ = rootX, rootY, rootZ
		end
		local backX, backY, backZ = 0, 0, 0
		if not isHand then
			local yaw, pitch = math.rad(r[o + 4]), math.rad(r[o + 3])
			local y = math.cos(pitch) * BACK_Y - math.sin(pitch) * BACK_Z
			backX = math.cos(yaw) * BACK_X - math.sin(yaw) * y
			backY = math.sin(yaw) * BACK_X + math.cos(yaw) * y
			backZ = math.sin(pitch) * BACK_Y + math.cos(pitch) * BACK_Z
		end
		local long = if isHand then Pose.ARM else Pose.LEG
		local dx, dy, dz = r[o] - backX - rootX, r[o + 1] - backY - rootY, r[o + 2] - backZ - rootZ
		local far = math.sqrt(dx * dx + dy * dy + dz * dz)
		if foot.IsUp then
			foot.Goes = 0
		else
			foot.Goes += (math.clamp((far / long - foot.Taut) / dt, -2, 2) - foot.Goes) * goesRate
		end
		-- Where it will be .15 s on.
		foot.Taut = far / long
		foot.Soon = foot.Taut + math.max(0, foot.Goes) * 0.15
		local flat = dx * dx + dy * dy
		if not foot.IsUp then
			need = math.max(need, -dz - math.sqrt(math.max(0.05, (0.93 * long) ^ 2 - flat)))
			must = math.max(must, -dz - math.sqrt(math.max(0.05, (0.992 * long) ^ 2 - flat)))
			continue
		end
		local w = smooth(5 * foot.Way) * smooth(4.5 * (1 - foot.Way))
		if far > 0.9 * long then
			local to = 0.9 * long + 0.075 * long * math.tanh((far - 0.9 * long) / (0.075 * long))
			local k = (to / far - 1) * w
			r[o] += dx * k
			r[o + 1] += dy * k
			r[o + 2] += dz * k
			continue
		end
		-- Nor folded to nothing: it is let down instead.
		local least = 0.4 * long
		local to = (far ^ 4 + least ^ 4) ^ 0.25
		local fall = math.min(0, -math.sqrt(math.max(to * to - flat, 0)) - dz)
		local room = 0.3 * math.max(0, r[o + 2] - ground - (if isHand then HAND_Z else TOES_Z))
		if room > 1e-3 then
			r[o + 2] -= w * room * math.tanh(-fall / room)
		end
	end
	local rate = if need > s.Sink then 16 else 9
	s.SinkSpeed += (rate * rate * (math.min(need, 0.9) - s.Sink) - 2 * rate * s.SinkSpeed) * dt
	s.Sink = math.min(1.3, math.max(s.Sink + s.SinkSpeed * dt, must))
	r[Z] -= s.Sink
end

function Row.Make(s: TState, dt: number)
	local r, clip, state = s.Row, s.Clip, s.State
	table.move(BASE, 1, CHANNELS, 1, r)
	local walk, run = s.Walk, s.Run
	local stride = walk * (1 - run)
	local isAir = state == "air"
	if isAir then
		Clip.Read(Clip.Get("Fly"), s.Beat, true, clip)
	elseif state ~= "ground" then
		Clip.Read(Clip.Get(if state == "off" then "TakeOff" else "Crash"), s.At, false, clip)
	end
	-- Its own: the body is the planner's.
	local isOwn = state == "ground" or state == "land" and s.IsFreed
	if isOwn then
		groundRow(s, r, walk, run, stride)
	else
		for _, index in BODY do
			r[index] = clip[index]
		end
		-- Off a run it does not stop to load: the stride is its load.
		if state == "off" and clip[Z] < 0 then
			r[Z] *= 1 - 0.65 * math.min(1, s.PaceFrom / 5)
		end
		if isAir then
			local size = 1 - 0.3 * blow(s.Fire, 0)
			for _, index in BODY do
				r[index] = STILL[index] + (r[index] - STILL[index]) * size
			end
		end
	end
	wings(s, r, run, stride)
	if s.Fire.Age < 90 then breathe(s, r, walk) end
	r[FIRE] = Fire.Burning(s.Fire)
	if isAir or state == "off" then
		r[BANK] += s.Bank
	end
	-- Uphill it pitches up about its hips, which stand behind its middle.
	if s.Slope ~= 0 then
		r[HIPS] += math.deg(s.Slope)
		r[Z] += HEADS[(BONE.Hips - 1) * 3 + 2] * math.tan(s.Slope)
		r[AIM] += math.deg(s.Slope) * 0.5
	end
	if math.abs(r[CROLL]) < 1e-6 then
		r[CROLL] += 1e-6
	end
	for index = 1, 5 do
		local i = L1 + index - 1
		r[i] = (if isOwn then 0 else clip[i] * (if isAir then 0.4 else 1)) + s.Neck[index]
	end
	for index = 1, 6 do
		local i = S1 + index - 1
		r[i] = s.Tail[index] * (if isOwn or isAir then 1 else 0.6) + (if isOwn then 0 else clip[i] * 0.5)
		if isAir then
			r[i] -= TAIL_BANK[index] * s.Bank / Tune.BANK * 2.2
		end
	end
	legs(s, r)
	if state == "ground" or state == "off" or state == "land" and s.At >= Tune.DROP then reach(s, r, dt) end
end

return Row
