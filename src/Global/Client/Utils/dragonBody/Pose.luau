--!native
-- A row (Rest.NAMES) made the dragon's bones: every bone's turn and place in the body's own space. Plain numbers, nothing made a
-- frame; the generator's own way (Assets/models/Abilities/Dragon/anim/clip_kit.py `pose`), proven against it joint by joint.
local Rest = require(script.Parent.Rest)

export type TPose = {
	-- Nine numbers a bone (rows), three a bone, in Rest.BONES' order.
	Turn: { number },
	Place: { number },
}

local Pose = {}

local BONES, PARENTS, HEADS = Rest.BONES, Rest.PARENTS, Rest.HEADS
local COUNT = #BONES
local bone: { [string]: number } = {}
for index, name in BONES do
	bone[name] = index
end
Pose.BONE = bone

local channel: { [string]: number } = {}
for index, name in Rest.NAMES do
	channel[name] = index
end
Pose.IX = channel

-- Each bone's place from its parent's, at rest.
local OFFSETS = table.create(COUNT * 3, 0)
for index = 1, COUNT do
	local parent = PARENTS[index]
	for axis = 1, 3 do
		local own = HEADS[(index - 1) * 3 + axis]
		OFFSETS[(index - 1) * 3 + axis] = if parent == 0 then own else own - HEADS[(parent - 1) * 3 + axis]
	end
end
Pose.OFFSETS = OFFSETS

local ROOT, HIPS, SPINE, CHEST = bone.Root, bone.Hips, bone.Spine, bone.Chest
local NECK1, HEAD, JAW, TONGUE, TAIL1 = bone.Neck1, bone.Head, bone.Jaw, bone.Tongue, bone.Tail1
local X, Y, Z, HIPS_AT, BANK_AT, SPINE_AT, CHEST_AT =
	channel.x, channel.y, channel.z, channel.hips, channel.bank, channel.spine, channel.chest
local N1, AIM, JAW_AT, TONGUE_AT, T1, S1, L1 =
	channel.n1, channel.aim, channel.jaw, channel.tongue, channel.t1, channel.s1, channel.l1
local CROLL, CYAW, HYAW = channel.croll, channel.cyaw, channel.hyaw
-- A leg's channels from its first: x, y, z, foot, out, toes, air, ax, ay, az, afoot, atoes, wide, set.
local LEG_AT = { channel.HLx, channel.HRx, channel.FLx, channel.FRx }
-- A wing's from its first: up, fwd, elbow, over, off, fan, bend, roll, furl.
local WING_AT = { channel.Lup, channel.Rup }

local LIMBS = {
	{ bone.UpperArm_L, bone.Forearm_L, bone.Hand_L, 0 },
	{ bone.UpperArm_R, bone.Forearm_R, bone.Hand_R, 0 },
	{ bone.Thigh_L, bone.Shin_L, bone.Foot_L, bone.Toes_L },
	{ bone.Thigh_R, bone.Shin_R, bone.Foot_R, bone.Toes_R },
}
local WINGS = {
	{
		bone.WingArm_L,
		bone.WingFore_L,
		bone.WingHand_L,
		bone.Finger2_L,
		bone.Finger3_L,
		bone.Finger4_L,
		bone.Finger1Tip_L,
		bone.Finger2Tip_L,
	},
	{
		bone.WingArm_R,
		bone.WingFore_R,
		bone.WingHand_R,
		bone.Finger2_R,
		bone.Finger3_R,
		bone.Finger4_R,
		bone.Finger1Tip_R,
		bone.Finger2Tip_R,
	},
}

local function lengthOf(index: number): number
	local o = (index - 1) * 3
	return math.sqrt(OFFSETS[o + 1] ^ 2 + OFFSETS[o + 2] ^ 2 + OFFSETS[o + 3] ^ 2)
end
local ARM_UPPER, ARM_LOWER = lengthOf(bone.Forearm_L), lengthOf(bone.Hand_L)
local LEG_UPPER, LEG_LOWER = lengthOf(bone.Shin_L), lengthOf(bone.Foot_L)
Pose.ARM, Pose.LEG = ARM_UPPER + ARM_LOWER, LEG_UPPER + LEG_LOWER
local WING_UPPER, WING_LOWER = lengthOf(bone.WingFore_L), lengthOf(bone.WingHand_L)
local TOES_X, TOES_Y, TOES_Z =
	OFFSETS[(bone.Toes_L - 1) * 3 + 1], OFFSETS[(bone.Toes_L - 1) * 3 + 2], OFFSETS[(bone.Toes_L - 1) * 3 + 3]

-- How far the lesser fingers stand off the leading one with the fan open.
local SPREAD = { 25, 47, 70 }

function Pose.New(): TPose
	return { Turn = table.create(COUNT * 9, 0), Place = table.create(COUNT * 3, 0) }
end

-- Bone `index` turned by these nine on top of its parent's turn.
local function turnOn(
	g: { number },
	index: number,
	a: number,
	b: number,
	c: number,
	d: number,
	e: number,
	f: number,
	m: number,
	n: number,
	o: number
)
	local p = (PARENTS[index] - 1) * 9
	local i = (index - 1) * 9
	for r = 0, 6, 3 do
		local x, y, z = g[p + r + 1], g[p + r + 2], g[p + r + 3]
		g[i + r + 1] = x * a + y * d + z * m
		g[i + r + 2] = x * b + y * e + z * n
		g[i + r + 3] = x * c + y * f + z * o
	end
end

-- Yaw (its nose to its left), then roll (its left side up), then pitch (its nose up), degrees.
local function euler(
	yaw: number,
	roll: number,
	pitch: number
): (number, number, number, number, number, number, number, number, number)
	local y, r, p = math.rad(yaw), math.rad(roll), math.rad(pitch)
	local cy, sy, cr, sr, cp, sp = math.cos(y), math.sin(y), math.cos(r), math.sin(r), math.cos(p), math.sin(p)
	return cy * cr,
		cy * sr * sp - sy * cp,
		cy * sr * cp + sy * sp,
		sy * cr,
		sy * sr * sp + cy * cp,
		sy * sr * cp - cy * sp,
		-sr,
		cr * sp,
		cr * cp
end

local function turnAbout(
	x: number,
	y: number,
	z: number,
	degrees: number
): (number, number, number, number, number, number, number, number, number)
	local a = math.rad(degrees)
	local c, s = math.cos(a), math.sin(a)
	local k = 1 - c
	return c + k * x * x,
		k * x * y - s * z,
		k * x * z + s * y,
		k * x * y + s * z,
		c + k * y * y,
		k * y * z - s * x,
		k * x * z - s * y,
		k * y * z + s * x,
		c + k * z * z
end

local function lay(pose: TPose, index: number)
	local g, at = pose.Turn, pose.Place
	local parent = PARENTS[index]
	local p, q, o = (parent - 1) * 9, (parent - 1) * 3, (index - 1) * 3
	local x, y, z = OFFSETS[o + 1], OFFSETS[o + 2], OFFSETS[o + 3]
	at[o + 1] = at[q + 1] + g[p + 1] * x + g[p + 2] * y + g[p + 3] * z
	at[o + 2] = at[q + 2] + g[p + 4] * x + g[p + 5] * y + g[p + 6] * z
	at[o + 3] = at[q + 3] + g[p + 7] * x + g[p + 8] * y + g[p + 9] * z
end

-- The root, hips, spine and chest alone.
function Pose.Trunk(pose: TPose, row: { number })
	local g, at = pose.Turn, pose.Place
	local r = (ROOT - 1) * 9
	for index = 1, 9 do
		g[r + index] = if index % 4 == 1 then 1 else 0
	end
	local o = (ROOT - 1) * 3
	at[o + 1], at[o + 2], at[o + 3] = row[X], row[Y], row[Z]
	local roll, yaw = row[CROLL], row[CYAW]
	lay(pose, HIPS)
	turnOn(g, HIPS, euler(row[HYAW], row[BANK_AT], row[HIPS_AT]))
	lay(pose, SPINE)
	turnOn(g, SPINE, euler(yaw * 0.4, roll * 0.4, row[SPINE_AT]))
	lay(pose, CHEST)
	turnOn(g, CHEST, euler(yaw * 0.6, roll * 0.6, row[CHEST_AT]))
end

function Pose.Tail(pose: TPose, row: { number }, count: number)
	for index = 0, count - 1 do
		lay(pose, TAIL1 + index)
		turnOn(pose.Turn, TAIL1 + index, euler(row[S1 + index], 0, -row[T1 + index]))
	end
end

-- The turn that lays a limb's rest frame (transposed, nine from `o` in `rest`) along (vx, vy, vz) with its bend's normal n, set
-- on bone `index`; mirrored for the right.
local function aim(
	g: { number },
	index: number,
	rest: { number },
	o: number,
	vx: number,
	vy: number,
	vz: number,
	nx: number,
	ny: number,
	nz: number,
	side: number
)
	local l = 1 / math.sqrt(vx * vx + vy * vy + vz * vz)
	vx, vy, vz = vx * l, vy * l, vz * l
	local k = nx * vx + ny * vy + nz * vz
	nx, ny, nz = nx - k * vx, ny - k * vy, nz - k * vz
	l = 1 / math.sqrt(nx * nx + ny * ny + nz * nz)
	nx, ny, nz = nx * l, ny * l, nz * l
	local cx, cy, cz = vy * nz - vz * ny, vz * nx - vx * nz, vx * ny - vy * nx
	local a, b, c = rest[o + 1], rest[o + 2], rest[o + 3]
	local d, e, f = rest[o + 4], rest[o + 5], rest[o + 6]
	local m, n, p = rest[o + 7], rest[o + 8], rest[o + 9]
	local i = (index - 1) * 9
	g[i + 1] = vx * a + nx * d + cx * m
	g[i + 2] = (vx * b + nx * e + cx * n) * side
	g[i + 3] = (vx * c + nx * f + cx * p) * side
	g[i + 4] = (vy * a + ny * d + cy * m) * side
	g[i + 5] = vy * b + ny * e + cy * n
	g[i + 6] = vy * c + ny * f + cy * p
	g[i + 7] = (vz * a + nz * d + cz * m) * side
	g[i + 8] = vz * b + nz * e + cz * n
	g[i + 9] = vz * c + nz * f + cz * p
end

local function setFlat(
	g: { number },
	index: number,
	side: number,
	a: number,
	b: number,
	c: number,
	d: number,
	e: number,
	f: number,
	m: number,
	n: number,
	o: number
)
	local i = (index - 1) * 9
	g[i + 1], g[i + 2], g[i + 3] = a, b * side, c * side
	g[i + 4], g[i + 5], g[i + 6] = d * side, e, f
	g[i + 7], g[i + 8], g[i + 9] = m * side, n, o
end

-- A limb (1, 2: arms; 3, 4: hind legs) laid from its root to where its hand or its ball stands: everything written as the
-- left's, the right's mirrored. `pole`: where its middle joint points.
local function limb(
	pose: TPose,
	leg: number,
	x: number,
	y: number,
	z: number,
	foot: number,
	out: number,
	toes: number,
	poleX: number,
	poleY: number,
	poleZ: number
)
	local isArm = leg <= 2
	local side = if leg % 2 == 1 then 1 else -1
	local names = LIMBS[leg]
	local upper, lower, hand = names[1], names[2], names[3]
	local g, at = pose.Turn, pose.Place
	lay(pose, upper)
	local o = (upper - 1) * 3
	local ax, ay, az = at[o + 1] * side, at[o + 2], at[o + 3]
	local r1, r2, r3, r4, r5, r6, r7, r8, r9 = euler(out, 0, foot)
	if not isArm then
		x -= r1 * TOES_X + r2 * TOES_Y + r3 * TOES_Z
		y -= r4 * TOES_X + r5 * TOES_Y + r6 * TOES_Z
		z -= r7 * TOES_X + r8 * TOES_Y + r9 * TOES_Z
	end

	local la, lb = if isArm then ARM_UPPER else LEG_UPPER, if isArm then ARM_LOWER else LEG_LOWER
	local dx, dy, dz = x - ax, y - ay, z - az
	local far = math.sqrt(dx * dx + dy * dy + dz * dz)
	local reach = math.min(math.max(far, math.abs(la - lb) + 1e-3), (la + lb) * 0.998)
	dx, dy, dz = dx / far, dy / far, dz / far
	local k = (la * la - lb * lb + reach * reach) / (2 * reach)
	local along = poleX * dx + poleY * dy + poleZ * dz
	local bx, by, bz = poleX - along * dx, poleY - along * dy, poleZ - along * dz
	local h = math.sqrt(math.max(la * la - k * k, 0)) / math.sqrt(bx * bx + by * by + bz * bz)
	local mx, my, mz = dx * k + bx * h, dy * k + by * h, dz * k + bz * h
	local ex, ey, ez = dx * reach, dy * reach, dz * reach
	local nx, ny, nz = ey * poleZ - ez * poleY, ez * poleX - ex * poleZ, ex * poleY - ey * poleX

	local frames = if isArm then Rest.ARM_FRAMES else Rest.LEG_FRAMES
	aim(g, upper, frames, 0, mx, my, mz, nx, ny, nz, side)
	lay(pose, lower)
	aim(g, lower, frames, 9, ex - mx, ey - my, ez - mz, nx, ny, nz, side)
	lay(pose, hand)
	setFlat(g, hand, side, r1, r2, r3, r4, r5, r6, r7, r8, r9)
	if isArm then return end
	lay(pose, names[4])
	setFlat(g, names[4], side, euler(out, 0, toes))
end
Pose.Limb = limb

-- `poles`: where each leg's middle joint points, three numbers a leg (nil: as the big one's).
function Pose.Leg(pose: TPose, row: { number }, leg: number, poles: { number }?)
	local o = LEG_AT[leg]
	local isArm = leg <= 2
	local side = if leg % 2 == 1 then 1 else -1
	local x, y, z, foot, toes = row[o], row[o + 1], row[o + 2], row[o + 3], row[o + 5]
	if poles then
		local i = leg * 3 - 3
		limb(pose, leg, x, y, z, foot, row[o + 4], toes, poles[i + 1], poles[i + 2], poles[i + 3])
		return
	end
	local air = row[o + 6]
	local g, at = pose.Turn, pose.Place
	if air ~= 0 then
		local carrier = if isArm then CHEST else HIPS
		local p, i, head = (carrier - 1) * 3, (carrier - 1) * 9, (carrier - 1) * 3
		local hx, hy, hz =
			row[o + 7] * side - HEADS[head + 1], row[o + 8] - HEADS[head + 2], row[o + 9] - HEADS[head + 3]
		local cx = (at[p + 1] + g[i + 1] * hx + g[i + 2] * hy + g[i + 3] * hz) * side
		local cy = at[p + 2] + g[i + 4] * hx + g[i + 5] * hy + g[i + 6] * hz
		local cz = at[p + 3] + g[i + 7] * hx + g[i + 8] * hy + g[i + 9] * hz
		local body = row[HIPS_AT] + (if isArm then row[SPINE_AT] + row[CHEST_AT] else 0)
		x = x * (1 - air) + cx * air
		y = y * (1 - air) + cy * air
		z = z * (1 - air) + cz * air
		foot = foot * (1 - air) + (row[o + 10] + body) * air
		toes = toes * (1 - air) + (row[o + 11] + body) * air
	end

	-- Where the middle joint points: as it stands, turned out by `wide`, or as the leg hangs.
	local k, u = row[o + 12], 1 - row[o + 13]
	local px, py, pz
	if isArm then
		px, py, pz = -0.25 * (1 - k) - 0.75 * k, -(1 - k) - 0.75 * k, 0.1 * (1 - k) + 0.55 * k
		px, py, pz = px * (1 - u) - 0.35 * u, py * (1 - u) - u, pz * (1 - u) + 0.1 * u
	else
		px, py, pz = -0.45 * (1 - k) - 0.75 * k, 0.85 * (1 - k) + 0.6 * k, 0.25 * (1 - k) + 0.3 * k
		if u ~= 0 then
			local i, hang = (HIPS - 1) * 9, Rest.HANG_POLE
			local a, b, c = hang[1], hang[2], hang[3]
			px = px * (1 - u) + (g[i + 1] * a + g[i + 2] * b + g[i + 3] * c) * u
			py = py * (1 - u) + (g[i + 4] * a + g[i + 5] * b + g[i + 6] * c) * u
			pz = pz * (1 - u) + (g[i + 7] * a + g[i + 8] * b + g[i + 9] * c) * u
		end
	end
	limb(pose, leg, x, y, z, foot, row[o + 4] * (1 - u), toes, px, py, pz)
end

-- A wing's eight local turns, 72 numbers, reused.
local loose = table.create(72, 0)
local frame = table.create(27, 0)

local function keep(
	o: number,
	side: number,
	a: number,
	b: number,
	c: number,
	d: number,
	e: number,
	f: number,
	m: number,
	n: number,
	p: number
)
	loose[o + 1], loose[o + 2], loose[o + 3] = a, b * side, c * side
	loose[o + 4], loose[o + 5], loose[o + 6] = d * side, e, f
	loose[o + 7], loose[o + 8], loose[o + 9] = m * side, n, p
end

-- Frame `b` seen from frame `a` (both in `frame`), kept at `o`.
local function between(o: number, side: number, a: number, b: number)
	local f = frame
	local a1, a2, a3, a4, a5, a6, a7, a8, a9 =
		f[a + 1], f[a + 2], f[a + 3], f[a + 4], f[a + 5], f[a + 6], f[a + 7], f[a + 8], f[a + 9]
	local b1, b2, b3, b4, b5, b6, b7, b8, b9 =
		f[b + 1], f[b + 2], f[b + 3], f[b + 4], f[b + 5], f[b + 6], f[b + 7], f[b + 8], f[b + 9]
	keep(
		o,
		side,
		a1 * b1 + a4 * b4 + a7 * b7,
		a1 * b2 + a4 * b5 + a7 * b8,
		a1 * b3 + a4 * b6 + a7 * b9,
		a2 * b1 + a5 * b4 + a8 * b7,
		a2 * b2 + a5 * b5 + a8 * b8,
		a2 * b3 + a5 * b6 + a8 * b9,
		a3 * b1 + a6 * b4 + a9 * b7,
		a3 * b2 + a6 * b5 + a9 * b8,
		a3 * b3 + a6 * b6 + a9 * b9
	)
end

-- A wing in the study's measures (dragon_rig.py `stroke`): the arm up and forward, the elbow bent, the leading finger over the
-- arm and off its line, the fan's share open, the fingers' own bend, the whole turned about the arm.
local function stroke(row: { number }, o: number, side: number)
	local u, f = math.rad(row[o]), math.rad(row[o + 1])
	local ax, ay, az = -math.cos(u) * math.cos(f), math.cos(u) * math.sin(f), math.sin(u)
	local tx, ty, tz = ax * ay, ay * ay - 1, az * ay
	local long = math.sqrt(tx * tx + ty * ty + tz * tz)
	if long < 0.35 then
		tx, ty, tz = tx + 0.35 - ax * ax * 0.35, ty - ay * ax * 0.35, tz - az * ax * 0.35
		long = math.sqrt(tx * tx + ty * ty + tz * tz)
	end
	tx, ty, tz = tx / long, ty / long, tz / long
	local roll = math.rad(-row[o + 7])
	local cr, sr = math.cos(roll), math.sin(roll)
	local nx, ny, nz = ay * tz - az * ty, az * tx - ax * tz, ax * ty - ay * tx
	tx, ty, tz = tx * cr + nx * sr, ty * cr + ny * sr, tz * cr + nz * sr
	nx, ny, nz = ay * tz - az * ty, az * tx - ax * tz, ax * ty - ay * tx

	local b = math.rad(row[o + 2])
	local s = math.atan2(WING_LOWER * math.sin(b), WING_UPPER + WING_LOWER * math.cos(b))
	local c1, s1, c2, s2 = math.cos(s), math.sin(s), math.cos(b - s), math.sin(b - s)
	local off, over = math.rad(row[o + 4]), math.rad(row[o + 3])
	local co, so, cv, sv = math.cos(off), math.sin(off), math.cos(over), math.sin(over)
	local hx, hy, hz = ax * co + tx * so, ay * co + ty * so, az * co + tz * so
	local rest = Rest.WING_FRAMES
	aim(frame, 1, rest, 0, ax * c1 + tx * s1, ay * c1 + ty * s1, az * c1 + tz * s1, nx, ny, nz, 1)
	aim(frame, 2, rest, 9, ax * c2 - tx * s2, ay * c2 - ty * s2, az * c2 - tz * s2, nx, ny, nz, 1)
	aim(
		frame,
		3,
		rest,
		18,
		hx * cv + nx * sv,
		hy * cv + ny * sv,
		hz * cv + nz * sv,
		nx * cv - hx * sv,
		ny * cv - hy * sv,
		nz * cv - hz * sv,
		1
	)
	keep(0, side, frame[1], frame[2], frame[3], frame[4], frame[5], frame[6], frame[7], frame[8], frame[9])
	between(9, side, 0, 9)
	between(18, side, 9, 18)

	local shut = 1 - row[o + 5]
	local layer = math.max(0, shut) * 1.6
	local layers, bends = Rest.LAYER_AXES, Rest.BEND_AXES
	for finger = 1, 3 do
		local a = math.rad(-shut * SPREAD[finger])
		local c, z = math.cos(a), math.sin(a)
		local i = finger * 3 - 3
		local r1, r2, r3, r4, r5, r6, r7, r8, r9 =
			turnAbout(layers[i + 1], layers[i + 2], layers[i + 3], layer * finger)
		keep(
			18 + finger * 9,
			side,
			c * r1 - z * r4,
			c * r2 - z * r5,
			c * r3 - z * r6,
			z * r1 + c * r4,
			z * r2 + c * r5,
			z * r3 + c * r6,
			r7,
			r8,
			r9
		)
	end
	local bend = row[o + 6]
	keep(54, side, turnAbout(bends[1], bends[2], bends[3], bend))
	keep(63, side, turnAbout(bends[4], bends[5], bends[6], bend * 0.8))
end

function Pose.Wing(pose: TPose, row: { number }, wing: number)
	local o = WING_AT[wing]
	local furl = row[o + 8]
	local g = pose.Turn
	local folded = Rest.FOLDED
	local at = (wing - 1) * 72
	if furl < 1 then stroke(row, o, if wing == 1 then 1 else -1) end
	for index, name in WINGS[wing] do
		local i = (index - 1) * 9
		local j = at + i
		lay(pose, name)
		local b1, b2, b3, b4, b5, b6, b7, b8, b9 =
			folded[j + 1],
			folded[j + 2],
			folded[j + 3],
			folded[j + 4],
			folded[j + 5],
			folded[j + 6],
			folded[j + 7],
			folded[j + 8],
			folded[j + 9]
		if furl >= 1 then
			turnOn(g, name, b1, b2, b3, b4, b5, b6, b7, b8, b9)
			continue
		end
		local a1, a2, a3, a4, a5, a6, a7, a8, a9 =
			loose[i + 1],
			loose[i + 2],
			loose[i + 3],
			loose[i + 4],
			loose[i + 5],
			loose[i + 6],
			loose[i + 7],
			loose[i + 8],
			loose[i + 9]
		if furl <= 0 then
			turnOn(g, name, a1, a2, a3, a4, a5, a6, a7, a8, a9)
			continue
		end

		-- As far toward the laid wing as it is furled, about the one axis between the two.
		local trace = a1 * b1 + a4 * b4 + a7 * b7 + a2 * b2 + a5 * b5 + a8 * b8 + a3 * b3 + a6 * b6 + a9 * b9
		local angle = math.acos(math.clamp((trace - 1) / 2, -1, 1))
		if angle < 1e-5 then
			turnOn(g, name, a1, a2, a3, a4, a5, a6, a7, a8, a9)
			continue
		end
		local x = a3 * b2 + a6 * b5 + a9 * b8 - (a2 * b3 + a5 * b6 + a8 * b9)
		local y = a1 * b3 + a4 * b6 + a7 * b9 - (a3 * b1 + a6 * b4 + a9 * b7)
		local z = a2 * b1 + a5 * b4 + a8 * b7 - (a1 * b2 + a4 * b5 + a7 * b8)
		local l = math.sqrt(x * x + y * y + z * z)
		local r1, r2, r3, r4, r5, r6, r7, r8, r9 = turnAbout(x / l, y / l, z / l, math.deg(angle) * furl)
		turnOn(
			g,
			name,
			a1 * r1 + a2 * r4 + a3 * r7,
			a1 * r2 + a2 * r5 + a3 * r8,
			a1 * r3 + a2 * r6 + a3 * r9,
			a4 * r1 + a5 * r4 + a6 * r7,
			a4 * r2 + a5 * r5 + a6 * r8,
			a4 * r3 + a5 * r6 + a6 * r9,
			a7 * r1 + a8 * r4 + a9 * r7,
			a7 * r2 + a8 * r5 + a9 * r8,
			a7 * r3 + a8 * r6 + a9 * r9
		)
	end
end

-- Every bone of `row`.
function Pose.Solve(pose: TPose, row: { number }, poles: { number }?)
	Pose.Trunk(pose, row)
	local g = pose.Turn
	local roll, yaw = row[CROLL], row[CYAW] + row[HYAW]
	local tilt = roll + (if math.abs(roll) > 1e-9 then row[BANK_AT] else 0)
	local bent = row[HIPS_AT] + row[SPINE_AT] + row[CHEST_AT]
	for index = 0, 3 do
		lay(pose, NECK1 + index)
		turnOn(g, NECK1 + index, euler(row[L1 + index] - yaw * 0.25, -tilt * 0.25, row[N1 + index]))
		bent += row[N1 + index]
	end
	lay(pose, HEAD)
	turnOn(g, HEAD, euler(row[L1 + 4], 0, row[AIM] - bent))
	lay(pose, JAW)
	turnOn(g, JAW, euler(0, 0, -row[JAW_AT]))
	lay(pose, TONGUE)
	turnOn(g, TONGUE, euler(0, 0, row[TONGUE_AT]))
	Pose.Tail(pose, row, 6)
	for leg = 1, 4 do
		Pose.Leg(pose, row, leg, poles)
	end
	Pose.Wing(pose, row, 1)
	Pose.Wing(pose, row, 2)
end

return Pose
