-- The Snake Body: from the waist down its player is a snake. Its body lies on the way its waist came, like a train on
-- rails, with a wave across it that stands still on the FLOOR, so it grips and the body runs through it. Standing, it winds
-- itself into a coil under them. A bone is laid by its way over the floor (Yaw) and the height of its joint (Tall);
-- run, coil, rear and leap only say what those want to be, and every one of them is a share that grows and dies on a spring.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Motion = {}

local PX = 1 / 8
-- The bones that glint as it rears.
local GLINTS = { 5, 9, 12 }
local PIECE = "Snake"
-- The joints of the column, down to where the body leaves it for the floor.
local FOOT = 5

local Tune = {
	-- The slither: the wave's length on the floor (studs), how wide it is at the tail, how far behind the waist it begins.
	WAVE_LONG = 7.6,
	WAVE_WIDE = 1.45,
	WAVE_FROM = 0.4,
	-- No joint bends more than this on a run (radians): a body pulled aside comes round like a truck.
	SHARPEST = 0.72,
	-- How far the coil lifts the player, and how much body they pull out of it when they rear (studs).
	COIL_UP = 4.6 * PX,
	REAR_UP = 17 * PX,
	-- A boss's coming: how long it stands so, and how long without one before it does it again (seconds).
	REAR_LONG = 2,
	REAR_AGAIN = 25,
	-- The S of the raised body, and its sway (radians).
	REAR_BENT = 0.72,
	REAR_SWAYS = math.rad(6.5),
	-- How quickly it winds and unwinds (a spring's radians a second), and how much later its other end does: the tail
	-- curls in first as it winds, the front leads as it leaves.
	WIND = 4.8,
	UNWIND = 8.5,
	WIND_LATE = 0.16,
	-- In the air it streams out below and behind: how steep.
	LEAP_STEEP = math.rad(50),
	-- In its rider's own first person it lies away from the way they really go, seen from where they look: how fast it goes over to
	-- that and back (a second), the speed that is all of it (studs a second), a spring's radians a second after how they go, and how
	-- far round it lies as they go sideways and backward (radians off straight behind).
	OWN_RATE = 6,
	OWN_SPEED = 20,
	OWN_SWINGS = 9,
	OWN_SIDE = math.rad(104),
	OWN_BACK = math.rad(138),
	-- A turn swings it to the outside: how far, and the turn that is all of it (radians a second).
	OWN_THROWN = math.rad(104),
	OWN_TURN = 1.1,
	-- How soon each joint goes after the one before it (a second): the hips first, the rattle last.
	OWN_LATE = 58,
	-- Its S then: how long, and how much of it is left as they go sideways or backward, or turn. And how fast it unwinds.
	OWN_LONG = 17,
	OWN_STILL = 0.28,
	OWN_UNWIND = 13,
	-- An answer to a coin and to a blow comes at most this often (seconds).
	COIN_EVERY = 5,
	HIT_EVERY = 4.5,
}

-- The coil by how far down the body (pixels): how tightly it turns, how high it lies over the floor. The kit's `coiled`.
local TURN_AT = { 6, 12, 42, 54, 100 }
local TURN = { 0, 1 / 6.2, 1 / 6.4, 1 / 12.6, 1 / 13.2 }
local LIES_AT = { 17, 34, 50, 66, 113 }
local LIES = { 10.8, 9.0, 6.2, 4.8, 3.2 }

-- Places kept of the way the waist came: one a quarter of a stud, on a ring.
local GAP = 0.25
local KEPT = 72

-- The dust's: the film's floor as it is lit, a third to white. The game hands it the part stood on.
local FLOOR = Color3.fromRGB(188, 220, 176)

-- How wide its S swings in its rider's own view, by the place down the body (studs, radians): widest under them, where they see it.
local OWN_AT, OWN = { 0.7, 1.7, 3.6, 6, 10 }, { 0, 2.3, 1.9, 0.8, 0.5 }

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function read(at: { number }, value: { number }, x: number): number
	if x <= at[1] then return value[1] end
	for index = 2, #at do
		if x < at[index] then
			return mix(value[index - 1], value[index], (x - at[index - 1]) / (at[index] - at[index - 1]))
		end
	end
	return value[#value]
end

-- A spring's next speed: `rate` radians a second, `damping` 1 for no overshoot.
local function pulled(at: number, speed: number, want: number, rate: number, damping: number, dt: number): number
	return speed + ((want - at) * rate * rate - 2 * damping * rate * speed) * dt
end

local function wrapped(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- A swing from side to side, `turns` of it gone: longer at either side than on the way across.
local function swung(turns: number): number
	local side = math.sin(turns * 2 * math.pi)
	return side * (1.5 - 0.5 * side * side)
end

-- The way over the floor of an angle: 0 is straight behind a player who looks along -Z.
local function heading(yaw: number): Vector3
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

-- A stretch's frame: its length along Z, its back along Y. `down`: how far it points under the level; `aside`: leant over about
-- the way it lies.
local function lying(yaw: number, down: number, roll: number, aside: number): CFrame
	local flat = heading(yaw)
	local way = flat * math.cos(down) - Vector3.yAxis * math.sin(down)
	local back = Vector3.yAxis * math.cos(down) + flat * math.sin(down)
	local made = CFrame.fromMatrix(Vector3.zero, back:Cross(way), back, way)
	if aside ~= 0 then made = CFrame.fromAxisAngle(flat, aside) * made end
	return if roll == 0 then made else made * CFrame.Angles(0, 0, roll)
end

function Motion.New(rig: any, stage: any): any
	local joint = rig.Joints[PIECE]
	local count = #joint.Bones
	local keys, long, along, rest, tall, back = {}, {}, {}, {}, {}, {}
	local places, ways = {}, {}
	for index, at in joint.Bones do
		keys[index] = `{PIECE}.{index}`
		places[index] = Vector3.new(at[1], at[2], at[3])
		tall[index] = joint.At[2] + at[2]
	end
	local far = 0
	for index = 1, count do
		-- The last bone is the rattle's: it lies as the stretch before it.
		local way = if index < count then places[index + 1] - places[index] else places[count] - places[count - 1]
		ways[index] = way.Unit
		long[index] = if index < count then way.Magnitude else 14 * PX
		along[index] = far
		far += long[index]
		rest[index] = math.atan2(-way.Y, way.Z)
		back[index] = lying(0, rest[index], 0, 0):Inverse()
	end
	-- The coil's turn, added up down the body, one a pixel.
	local turned = { 0 }
	for pixel = 1, 130 do
		turned[pixel + 1] = turned[pixel] + read(TURN_AT, TURN, pixel - 0.5)
	end

	local random = Random.new(stage.Seed + 5)
	local state = {
		Rig = rig,
		Stage = stage,
		Random = random,
		Count = count,
		Keys = keys,
		Long = long,
		Along = along,
		Tall = tall,
		RestBack = back,
		-- Each stretch's way at rest.
		Rest = ways,
		Turned = turned,
		Waist = Vector3.new(0, joint.At[2] - 3, 0),
		-- Each joint's place, each stretch's way, each joint's height and its speed, each stretch's share of the coil.
		At = table.create(count + 1, Vector3.zero),
		Yaw = table.create(count, 0),
		-- Each stretch's way on the rails as it was last, and what is left of a leap in it: never drawn at once.
		RunYaw = table.create(count, 0),
		Slip = table.create(count, 0),
		Down = table.create(count, 0),
		High = table.clone(tall),
		HighSpeed = table.create(count, 0),
		Wound = table.create(count, 1),
		WoundSpeed = table.create(count, 0),
		Asked = 1,
		AskedAt = -10,
		-- The way the waist came: `Way[n % KEPT]` is the place n quarter studs along it.
		Way = table.create(KEPT, Vector3.zero),
		Last = 0,
		First = 0,
		Gone = 0,
		Floor = 0,
		IsNew = true,
		CoilYaw = 0,
		CoilYawSpeed = 0,
		-- Springs of the whole: the player's lift, the rear, the leap, the lean, what the body has slid on itself.
		Lift = Tune.COIL_UP,
		LiftSpeed = 0,
		Rear = 0,
		RearSpeed = 0,
		Leap = 0,
		LeapSpeed = 0,
		-- Its rider's own view of it: how far it is laid out for that; where they were; how they go to their right and ahead
		-- (1: at a run), each with its speed; the side it comes round them by (1: their left); how they turn (+ to their left); how far its S
		-- is laid down for any of these; each joint's bearing.
		Own = 0,
		OwnFrom = nil :: Vector3?,
		OwnRight = 0,
		OwnRightSpeed = 0,
		OwnAhead = 0,
		OwnAheadSpeed = 0,
		OwnSide = 1,
		OwnTurn = 0,
		OwnTurnSpeed = 0,
		OwnCalm = 0,
		OwnYaw = table.create(count, 0),
		-- How far they went: `Gone` goes back a piece at once as they turn about, and the S would leap with it.
		OwnGone = 0,
		Lean = 0,
		LeanSpeed = 0,
		Nod = 0,
		NodSpeed = 0,
		Slid = 0,
		SlidSpeed = 0,
		SlidTo = 0,
		NextSlide = 1.2,
		Run = 0,
		-- Waves sent down the body: when, how far aside, how high; each goes from the waist to the rattle and is gone.
		HitAt = -10,
		HitSide = 1,
		LandAt = -10,
		WhipAt = -10,
		Whipped = false,
		JumpAt = -10,
		NextHit = 0,
		NextCoin = 0,
		CoinAt = -10,
		NextTip = 2,
		TipAt = -10,
		TipSide = 1,
		Curl = 0,
		CurlSpeed = 0,
		-- The rattle on its own joint: how far it points down, aside; how hard it shakes.
		Down2 = -0.4,
		Down2Speed = 0,
		Aside = 0,
		AsideSpeed = 0,
		Shake = 0,
		ShakeTo = 0,
		Wag = 0,
		IsSliding = false,
		IsCoiled = true,
		WasBoss = false,
		RearAt = -100,
		BossAt = -100,
		Sway = 0,
		Bends = 0,
		Fx = nil :: any,
	}

	if stage.Fx then
		local holder = Instance.new("Part")
		holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
		holder.Transparency, holder.Size, holder.CFrame = 1, Vector3.one * 0.1, CFrame.identity
		holder.Parent = stage.Folder
		local dusts, glints = {}, {}
		for index = 1, 4 do
			local dust = stage.Fx:FindFirstChild("Dust", true):Clone()
			for _, emitter in dust:GetChildren() do
				emitter.Color = ColorSequence.new(FLOOR)
			end
			dust.Parent = holder
			dusts[index] = dust
		end
		for index = 1, 3 do
			glints[index] = stage.Fx:FindFirstChild("Glint", true):Clone()
			glints[index].Parent = holder
		end
		local left, right = Instance.new("Attachment"), Instance.new("Attachment")
		left.Parent, right.Parent = holder, holder
		local drag = stage.Fx:FindFirstChild("Drag", true):Clone()
		drag.Attachment0, drag.Attachment1 = left, right
		drag.Parent = holder
		state.Fx = {
			Dusts = dusts,
			Next = 1,
			Glints = glints,
			NextGlint = 0,
			Glint = 1,
			Left = left,
			Right = right,
			Drag = drag,
		}
	end
	return state
end

-- Where the coil has turned to, `pixels` down it.
local function turnedAt(state: any, pixels: number): number
	local at = math.clamp(pixels, 0, 128)
	local low = math.floor(at)
	return mix(state.Turned[low + 1], state.Turned[low + 2], at - low)
end

-- How high the coil's joint `far` studs down it lies: the column as it stands, then the spiral.
local function coilTall(state: any, far: number): number
	local along, tall = state.Along, state.Tall
	if far <= 0 then return tall[1] + Tune.COIL_UP - far end
	if far < along[FOOT] then
		for index = 2, FOOT do
			if far < along[index] then
				return Tune.COIL_UP
					+ mix(tall[index - 1], tall[index], (far - along[index - 1]) / (along[index] - along[index - 1]))
			end
		end
	end
	return read(LIES_AT, LIES, far / PX) * PX
end

-- The way it came, `behind` studs back from the waist, with the slither on it.
local function wayAt(state: any, waist: Vector3, behind: number, wide: number): Vector3
	local ground = state.Gone - behind
	local step = ground / GAP
	local low = math.floor(step)
	local a, b
	if low >= state.Last then
		a, b = state.Way[state.Last % KEPT], waist
		local rest = state.Gone - state.Last * GAP
		step = if rest > 1e-4 then (ground - state.Last * GAP) / rest else 0
	elseif low < state.First then
		-- Older than what is kept: straight on.
		a, b = state.Way[state.First % KEPT], state.Way[(state.First + 1) % KEPT]
		step -= state.First
	else
		a, b = state.Way[low % KEPT], state.Way[(low + 1) % KEPT]
		step -= low
	end
	local at = a + (b - a) * step
	if wide <= 0 then return at end
	local way = b - a
	if way.Magnitude < 1e-4 then return at end
	way = way.Unit
	local grown = math.clamp((behind - Tune.WAVE_FROM) / 9, 0, 1)
	local off = Tune.WAVE_WIDE * wide * grown ^ 0.75 * math.sin(ground / Tune.WAVE_LONG * 2 * math.pi)
	return at + Vector3.new(way.Z, 0, -way.X) * off
end

local function keepWay(state: any, waist: Vector3, yaw: number)
	local way = state.Way
	if state.IsNew then
		state.Last, state.First = KEPT * 4, KEPT * 3 + 2
		for step = state.First, state.Last do
			way[step % KEPT] = waist + heading(yaw) * (state.Last - step) * GAP
		end
		state.Gone = state.Last * GAP
		return
	end
	-- Walked backward or aside over its own body: it goes back along its way as a train does, its tail pushed on ahead and
	-- coming round behind them. Turned about and run, it is a new way, and the body comes round after.
	for _ = 1, 8 do
		local last, before = way[state.Last % KEPT], way[(state.Last - 1) % KEPT]
		local back = before - last
		local goes = waist - last
		if goes:Dot(back) <= back:Dot(back) * 0.5 or back.Unit:Dot(heading(yaw)) < -0.25 then break end
		state.Last -= 1
		state.First -= 1
		local near = way[(state.First + 1) % KEPT]
		local on = (near - way[(state.First + 2) % KEPT]).Unit + heading(yaw) * 0.06
		way[state.First % KEPT] = near + on.Unit * GAP
	end
	local last = way[state.Last % KEPT]
	local gone = waist - last
	local far = gone.Magnitude
	if far > 12 then
		-- Moved there at once (a teleport): the way is laid anew behind it.
		state.IsNew = true
		keepWay(state, waist, yaw)
		state.IsNew = false
		return
	end
	while far >= GAP do
		last += gone / far * GAP
		state.Last += 1
		way[state.Last % KEPT] = last
		state.First = math.max(state.First, state.Last - KEPT + 2)
		gone = waist - last
		far = gone.Magnitude
	end
	state.Gone = state.Last * GAP + far
end

local function director(state: any, now: any, dt: number)
	local clock = now.Clock
	local random = state.Random
	-- (Turned about, its rider is still for a moment too: in their own view it does not begin to coil for that.)
	local isStill = now.Run < 0.25 and not now.InAir and math.abs(state.OwnRight) + math.abs(state.OwnAhead) < 0.35
	local beat = state.Stage.Beat

	local want = if isStill then 1 else 0
	if want ~= state.Asked then
		state.Asked, state.AskedAt = want, clock
		if want == 1 then
			beat("Coil", clock)
		elseif now.Run > 0 and not now.InAir then
			beat("Uncoil", clock)
		end
	end
	local isSliding = now.Run > 0.3 and not now.InAir
	if isSliding ~= state.IsSliding then
		state.IsSliding = isSliding
		beat(if isSliding then "SlitherOn" else "SlitherOff", clock)
	end

	if now.Jumped then
		state.JumpAt, state.Whipped = clock, false
	end
	if now.InAir and not state.Whipped and now.Rise < -4 then
		state.Whipped, state.WhipAt = true, clock
		beat("Whip", clock)
	end
	if now.Landed then
		state.LandAt = clock
		state.LiftSpeed -= 3.4
		state.NodSpeed -= 1.1
	end
	if now.WasHit and clock >= state.NextHit then
		state.HitAt, state.NextHit = clock, clock + Tune.HIT_EVERY
		state.HitSide = -state.HitSide
		state.LiftSpeed += 1.6
		beat("Jerk", clock)
	end
	if now.GotCoin then
		if clock >= state.NextCoin and state.Rear < 0.2 then
			state.CoinAt, state.NextCoin = clock, clock + Tune.COIN_EVERY
			beat("Rattle", clock)
		else
			state.AsideSpeed += 2.5
		end
	end
	local isBoss = now.Boss > 0.3
	-- Once a boss: as it comes, never again in the fight.
	if isBoss and not state.WasBoss and clock - state.BossAt > Tune.REAR_AGAIN then
		state.RearAt = clock
		beat("Rear", clock)
	end
	if isBoss then state.BossAt = clock end
	state.WasBoss = isBoss

	-- The rattle's tip is never quite still: a flick now and then, oftener standing.
	if clock > state.NextTip then
		state.NextTip = clock + random:NextNumber(2.2, 5)
		state.TipAt, state.TipSide = clock, if random:NextNumber() < 0.5 then -1 else 1
		state.AsideSpeed += 5.5 * state.TipSide
	end
	-- Now and then the coil slides on itself: the body goes a little way round, and rests there.
	if clock > state.NextSlide then
		state.NextSlide = clock + random:NextNumber(3.4, 6.5)
		state.SlidTo = (if state.SlidTo > 0 then -1 else 1) * random:NextNumber(7, 12) * PX
	end
	local since = clock - state.CoinAt
	local coin = smooth(since / 0.12) * (1 - smooth((since - 0.7) / 0.35))
	state.ShakeTo = math.max(coin, state.Rear * 1.4, 0.32 * smooth(1 - math.abs(clock - state.TipAt - 0.25) / 0.2))
	state.CurlSpeed = math.clamp(
		pulled(state.Curl, state.CurlSpeed, math.max(coin, math.min(state.Rear, 1) * 0.6), 15, 0.6, dt),
		-14,
		14
	)
	state.Curl = math.clamp(state.Curl + state.CurlSpeed * dt, -0.2, 1.3)
end

-- A wave that left the waist at `from`, at a place `far` studs down: one swing out and back as it passes.
local function passing(clock: number, from: number, far: number, speed: number, wide: number): number
	local x = ((clock - from) * speed - far) / wide
	return if x <= 0 or x >= 1 then 0 else math.sin(x * 2 * math.pi) * math.sin(x * math.pi)
end

-- The player's own body: carried level by the coil, leaning into a turn. The legs' bob is taken out: nothing steps.
function Motion.Body(state: any, transforms: { CFrame }, now: any): ({ CFrame }, CFrame)
	local dt = math.min(now.Dt, 1 / 30)
	local wound = state.Wound[2]
	local crouch = smooth((now.Clock - state.JumpAt) / 0.04) * (1 - smooth((now.Clock - state.JumpAt - 0.07) / 0.09))
	if now.Jumped then crouch = 0 end
	local rear = state.Rear * Tune.REAR_UP
	local breath = math.sin(now.Clock * 1.9) * 0.03 * wound
	local want = Tune.COIL_UP * wound + rear + breath - crouch * 0.5
	for _ = 1, 2 do
		state.LiftSpeed = math.clamp(pulled(state.Lift, state.LiftSpeed, want, 19, 0.7, dt / 2), -20, 20)
		state.Lift = math.clamp(state.Lift + state.LiftSpeed * dt / 2, -0.55, 3.4)
	end
	local lean = math.clamp(now.Turn * 0.03, -0.08, 0.08)
		+ 0.028 * now.Run * math.sin(state.Gone / Tune.WAVE_LONG * 2 * math.pi)
	state.LeanSpeed = pulled(state.Lean, state.LeanSpeed, lean, 11, 0.7, dt)
	state.Lean += state.LeanSpeed * dt
	local nod = -0.05 * now.Run - 0.1 * state.Leap * math.sign(now.Rise) + 0.03 * state.Rear
	state.NodSpeed = pulled(state.Nod, state.NodSpeed, nod, 12, 0.6, dt)
	state.Nod = math.clamp(state.Nod + state.NodSpeed * dt, -0.3, 0.25)
	transforms[1] = transforms[1]:Lerp(CFrame.identity, 0.85)
	local waist = CFrame.new(0, -1, 0)
	-- Reared, the whole raised body sways about its foot, and the player with it.
	state.Sway = math.max(state.Rear, 0) * Tune.REAR_SWAYS * math.sin((now.Clock - state.RearAt) * 3.4 - 0.5)
	local foot = CFrame.new(0, -1.9, 0)
	local root = now.Root
		* foot
		* CFrame.Angles(0, 0, state.Sway)
		* foot:Inverse()
		* CFrame.new(0, state.Lift, 0)
		* waist
		* CFrame.Angles(state.Nod, 0, state.Lean)
		* waist:Inverse()
	return transforms, root
end

-- Where the body lies for its rider's own eyes: each joint's bearing into `state.OwnYaw`.
local function layOwn(state: any, now: any, dt: number)
	state.Own += ((if now.IsOwnView then 1 else 0) - state.Own) * (1 - math.exp(-dt * Tune.OWN_RATE))
	local root: CFrame = now.Holders.HumanoidRootPart
	local _, yaw = root:ToOrientation()
	local yaws = state.OwnYaw
	local from = state.OwnFrom
	state.OwnFrom = root.Position
	if state.Own < 1e-3 or not from then
		state.OwnRight, state.OwnRightSpeed, state.OwnAhead, state.OwnAheadSpeed = 0, 0, 0, 0
		state.OwnTurn, state.OwnTurnSpeed = 0, 0
		for index = 1, state.Count do
			yaws[index] = yaw
		end
		return
	end

	if dt > 0 then
		local went = root:VectorToObjectSpace(root.Position - from) / (dt * Tune.OWN_SPEED)
		local rate = Tune.OWN_SWINGS
		state.OwnRightSpeed = pulled(state.OwnRight, state.OwnRightSpeed, math.clamp(went.X, -1, 1), rate, 0.9, dt)
		state.OwnAheadSpeed = pulled(state.OwnAhead, state.OwnAheadSpeed, math.clamp(-went.Z, -1, 1), rate, 0.9, dt)
		local turns = math.clamp(wrapped(yaw - yaws[1]) / dt / Tune.OWN_TURN, -1, 1)
		state.OwnTurnSpeed = pulled(state.OwnTurn, state.OwnTurnSpeed, turns, rate, 0.9, dt)
		state.OwnTurn += state.OwnTurnSpeed * dt
		state.OwnRight += state.OwnRightSpeed * dt
		state.OwnAhead += state.OwnAheadSpeed * dt
		state.OwnGone += math.min(Vector3.new(went.X, 0, went.Z).Magnitude, 1.5) * Tune.OWN_SPEED * dt
	end
	-- (Its S comes back slowly: as they turned about it threw the body forward on its way across.)
	local calm = math.clamp(math.max(math.abs(state.OwnRight), -state.OwnAhead, math.abs(state.OwnTurn)), 0, 1)
	state.OwnCalm += (calm - state.OwnCalm) * (1 - math.exp(-dt * (if calm > state.OwnCalm then 12 else 3)))
	-- Backward it comes round them by the side it is on, their left (clear of the gun) when on none.
	local right, backward = math.clamp(state.OwnRight, -1, 1), smooth(-state.OwnAhead / 0.8)
	local side = if right < -0.3 then -1 elseif right > -0.1 then 1 else state.OwnSide
	state.OwnSide += (side - state.OwnSide) * (1 - math.exp(-dt * 8))
	local away = math.clamp(Tune.OWN_SIDE * right - Tune.OWN_THROWN * state.OwnTurn, -Tune.OWN_SIDE, Tune.OWN_SIDE)
	away += (Tune.OWN_BACK * state.OwnSide - away) * backward
	-- (The column stands as they look: a body that lies the other way from their legs would be bent past half a turn, and flip.)
	yaws[1], yaws[2] = yaw, yaw
	local before = yaw - away
	local later = 1 - math.exp(-dt * Tune.OWN_LATE)
	for index = 3, state.Count do
		before = yaws[index] + wrapped(before - yaws[index]) * later
		yaws[index] = before
	end
end

function Motion.Step(state: any, now: any)
	local dt = math.min(now.Dt, 1 / 30)
	local clock = now.Clock
	local count, long, along = state.Count, state.Long, state.Along
	local torso: CFrame = now.Limbs.Torso
	local _, yaw = now.Root:ToOrientation()
	local waistAt = torso * state.Waist
	local floor = state.Floor
	if state.IsNew then floor = now.Root.Y - state.Lift - 3 end
	if not now.InAir then
		floor += (now.Root.Y - state.Lift - 3 - floor) * (if state.IsNew then 1 else 1 - math.exp(-dt * 14))
	end
	-- The floor under a player whose own lift is on it already.
	if not now.InAir and math.abs(now.Root.Y - state.Lift - 3 - floor) < 0.6 then
		floor = math.min(floor, now.Root.Y - state.Lift - 3 + 0.05)
	end
	state.Floor = floor
	local flat = Vector3.new(waistAt.X, 0, waistAt.Z)
	keepWay(state, flat, yaw)

	director(state, now, dt)
	local run = state.Run + (math.max(now.Run, if now.InAir then 0.35 else 0) - state.Run) * (1 - math.exp(-dt * 7))
	state.Run = run
	local isRearing = clock - state.RearAt < Tune.REAR_LONG and now.Boss > 0.05 and not now.InAir
	-- Up as a striking snake comes up, down more softly, past its coil once and back.
	state.RearSpeed = pulled(
		state.Rear,
		state.RearSpeed,
		if isRearing then state.Wound[2] else 0,
		if isRearing then 9.5 else 7,
		if isRearing then 0.66 else 0.5,
		dt
	)
	state.Rear = math.clamp(state.Rear + state.RearSpeed * dt, -0.12, 1.15)
	state.LeapSpeed =
		pulled(state.Leap, state.LeapSpeed, if now.InAir then 1 else 0, if now.InAir then 15 else 20, 0.85, dt)
	state.Leap = math.clamp(state.Leap + state.LeapSpeed * dt, 0, 1.1)
	layOwn(state, now, now.Dt)
	local ownView = state.Own
	-- (No S before its end is off the coil: it would throw its rattle ahead of them.)
	local ownSwing = run
		* smooth(1 - state.Wound[count] / 0.3)
		* (1 - math.min(state.Leap, 1))
		* (1 - (1 - Tune.OWN_STILL) * state.OwnCalm)
	state.SlidSpeed = pulled(state.Slid, state.SlidSpeed, state.SlidTo, 2.6, 1, dt)
	state.Slid += state.SlidSpeed * dt
	if state.IsNew then state.CoilYaw = yaw end
	-- The coil comes round after a player who turns on it.
	local behind = wrapped(yaw - state.CoilYaw)
	state.CoilYawSpeed = math.clamp(state.CoilYawSpeed + (behind * 36 - 11 * state.CoilYawSpeed) * dt, -9, 9)
	state.CoilYaw += state.CoilYawSpeed * dt
	if math.abs(wrapped(yaw - state.CoilYaw)) > 1.1 then
		state.CoilYaw = yaw - math.sign(wrapped(yaw - state.CoilYaw)) * 1.1
	end
	behind = wrapped(yaw - state.CoilYaw)

	-- How much of the coil each stretch is in.
	local rate = if state.Asked == 1 then Tune.WIND else mix(Tune.UNWIND, Tune.OWN_UNWIND, ownView)
	for index = 1, count do
		local share = along[index] / along[count]
		local asked = if clock > state.AskedAt + Tune.WIND_LATE * (if state.Asked == 1 then 1 - share else share)
				or state.IsNew
			then state.Asked
			else 1 - state.Asked
		if index == 1 or state.AskedAt < 0 then asked = state.Asked end
		if state.IsNew then
			state.Wound[index] = state.Asked
		else
			local speed = pulled(state.Wound[index], state.WoundSpeed[index], asked, rate, 0.92, dt)
			state.WoundSpeed[index] = speed
			state.Wound[index] = math.clamp(state.Wound[index] + speed * dt, 0, 1.03)
		end
	end

	-- Reared, what is up is taken from the coil: a slide on top of that would pull it open.
	local slides = state.Slid * (1 - math.clamp(state.Rear, 0, 1))
	-- What every joint's height wants to be, and its spring after it: quick at the waist, loose at the tail.
	local pulledOut = state.Rear * Tune.REAR_UP
	local leap = state.Leap
	local wave = run * (1 - leap)
	for index = 3, count do
		local far = along[index]
		local share = far / along[count]
		local lies = state.Tall[index]
		local wound = state.Wound[index]
		local slid = slides * smooth((far - 2.4) / 2)
		local want = mix(lies, coilTall(state, far - pulledOut - slid), wound)
		-- In the air: straight out below and behind.
		local streams = waistAt.Y - floor - (far - along[2]) * math.sin(Tune.LEAP_STEEP) * (1 - 0.25 * share)
		want = mix(want, math.max(streams, lies + 0.15), math.min(leap, 1))
		-- The tail's end carried off the floor, higher for a coin; a whip and a landing run down it.
		local tail = smooth((share - 0.7) / 0.3)
		want += tail * (0.45 + 0.1 * math.sin(clock * 1.3)) * (1 - 0.7 * wound) + tail * tail * state.Curl * 0.9
		want += 3.6 * math.max(0, passing(clock, state.WhipAt, far, 27, 8)) * share
		want += 0.75 * math.max(0, passing(clock, state.LandAt, far, 26, 5)) * math.min(1, 2.2 * share)
		want += 0.35 * math.max(0, passing(clock, state.HitAt, far, 34, 5))
		want += 0.03 * math.sin(clock * 1.9 - far * 0.5) * wound
		local spring = mix(26, 13, share)
		if state.IsNew then
			state.High[index] = want
		else
			for _ = 1, 2 do
				state.HighSpeed[index] =
					math.clamp(pulled(state.High[index], state.HighSpeed[index], want, spring, 0.7, dt / 2), -45, 45)
				state.High[index] += state.HighSpeed[index] * dt / 2
			end
		end
		-- Never up over its own waist: in a fall the body came past the cuff and lay on the player's back.
		local under = waistAt.Y
			- floor
			- (state.Tall[1] - state.Tall[math.min(index, FOOT)]) * 0.92
			+ math.max(0, far - 2.6) * 0.12
			+ math.max(0, far - 6) * 0.5
		if state.High[index] > under then
			state.High[index] = under
			state.HighSpeed[index] = math.min(state.HighSpeed[index], now.Rise)
		end
		if state.High[index] < lies - 0.02 then
			state.High[index] = lies - 0.02
			state.HighSpeed[index] = math.max(0, state.HighSpeed[index])
		end
	end

	-- Laid from the waist back: the first stretch is the cuff's, the player's own.
	local at = state.At
	at[1] = waistAt
	at[2] = torso * (state.Waist + (Vector3.new(0, state.Tall[2] - state.Tall[1], 0) + Vector3.zAxis * -0.1))
	local before: CFrame = torso
	local last = yaw
	local runAt = Vector3.new(at[2].X, 0, at[2].Z)
	local runLast = yaw
	local back = 0
	local settles = math.exp(-dt * 7)
	for index = 2, count do
		local far = along[index]
		local down
		-- The raised part's own shape: an S from side to side, and one to and fro, both back where they began at its foot.
		local raised = math.max(state.Rear, 0)
		local aside = 0
		if index < count then
			local up = (far + long[index] * 0.5) / (pulledOut + 1.5)
			local bow = 0
			if raised > 0 and up < 1 then
				-- It bends more against the way it sways: the S lives.
				aside = state.Sway - raised * Tune.REAR_BENT * (1 + 2 * state.Sway) * math.sin(up * 2 * math.pi)
				bow = raised * 0.34 * math.sin(up * 2 * math.pi)
			end
			local fall = math.clamp(
				(at[index].Y - floor - state.High[index + 1]) / (long[index] * math.cos(aside)),
				-0.985,
				0.985
			)
			down = math.asin(fall) + bow
		else
			down = state.Down2
		end
		local reach = long[index] * math.cos(down)
		-- On the run: after the way the waist came. The column looks where the player does.
		local own = runLast
		if index >= FOOT then
			if index == FOOT then back = (flat - runAt).Magnitude end
			local step = reach
			local goal = runAt
			for _ = 1, 3 do
				goal = wayAt(state, flat, back + step, wave)
				local gap = (goal - runAt).Magnitude
				step = math.clamp(step * reach / math.max(gap, 0.05), reach * 0.55, reach * 1.6)
			end
			back += step
			local way = goal - runAt
			if way.Magnitude > 1e-3 then
				local bend = wrapped(math.atan2(way.X, way.Z) - runLast)
				own = runLast + math.clamp(bend, -Tune.SHARPEST, Tune.SHARPEST)
			end
		end
		runLast = own
		local leapt = wrapped(own - state.RunYaw[index])
		state.RunYaw[index] = own
		if not state.IsNew and math.abs(leapt) > 0.22 then
			state.Slip[index] = math.clamp(state.Slip[index] - leapt, -math.pi, math.pi)
		end
		state.Slip[index] *= settles
		local lies = own
		if ownView > 1e-3 then
			local swings = ownSwing * read(OWN_AT, OWN, far) * swung((state.OwnGone - far) / Tune.OWN_LONG)
			local looks = state.OwnYaw[1]
			lies += (yaw + wrapped(looks - yaw) + wrapped(state.OwnYaw[index] - looks) + swings - own) * ownView
			state.Slip[index] *= 1 - ownView
		end
		runAt += heading(own) * reach
		-- In the coil: round under the player.
		local slid = slides * smooth((far - 2.4) / 2)
		local middle = (far + long[index] / 2 - pulledOut - slid) / PX
		local coil = yaw - behind * smooth(far / 2) - turnedAt(state, middle)
		coil -= 0.05 * math.sin(clock * 0.8 - far * 0.35) * smooth((far - 3) / 4)
		local wound = state.Wound[index]
		local aimed = lies + (coil - lies) * wound + state.Slip[index] * (1 - math.min(wound, 1))
		-- What runs down it: a blow's jerk, a landing.
		local share = far / along[count]
		aimed += 0.85 * state.HitSide * passing(clock, state.HitAt, far, 34, 4.5) * (0.35 + 0.65 * share)
		aimed += 0.4 * passing(clock, state.LandAt, far, 26, 5) * share
		aimed += 0.45 * passing(clock, state.WhipAt, far, 27, 8) * share
		if index == count then aimed = last + state.Aside + state.Wag end
		-- No fold sharper than its bones can take, whatever is dying away.
		aimed = last + math.clamp(wrapped(aimed - last), -1.15, 1.15)
		local roll = math.clamp((aimed - last) * 0.28, -0.2, 0.2) * (if index == count then 0 else 1)
		last = aimed
		state.Yaw[index], state.Down[index] = aimed, down
		local turn = lying(aimed, down, roll, aside) * state.RestBack[index]
		Rig.Set(state.Rig, state.Keys[index], before:Inverse().Rotation * turn)
		if index < count then at[index + 1] = at[index] + (turn * state.Rest[index]) * long[index] end
		before = turn
	end

	-- The rattle on its spring: up in the coil, straight up at a boss, trailing on the run.
	local wantDown = mix(-0.35, -1.2, state.Wound[count]) - 0.75 * state.Curl
	state.Down2Speed =
		math.clamp(pulled(state.Down2, state.Down2Speed, math.max(wantDown, -1.45), 15, 0.5, dt), -20, 20)
	state.Down2 = math.clamp(state.Down2 + state.Down2Speed * dt, -1.6, 0.4)
	state.AsideSpeed = math.clamp(state.AsideSpeed, -14, 14)
	state.AsideSpeed = pulled(state.Aside, state.AsideSpeed, 0, 13, 0.3, dt)
	state.Aside = math.clamp(state.Aside + state.AsideSpeed * dt, -0.7, 0.7)
	state.Shake += (state.ShakeTo - state.Shake) * (1 - math.exp(-dt * 26))
	state.Wag = state.Shake * 0.42 * math.sin(clock * 2 * math.pi * 13.5) * (0.8 + 0.2 * math.sin(clock * 17))
	state.IsNew = false
end

local function put(rig: any, attachment: Attachment, at: Vector3, out: Vector3)
	-- +Y out along the way it is thrown.
	local side = out:Cross(Vector3.yAxis)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	attachment.CFrame = CFrame.fromMatrix(at * rig.Scale, side, out)
end

function Motion.After(state: any, now: any)
	local fx = state.Fx
	if not fx then return end
	local isGripping = state.Run > 0.55 and not now.InAir and state.Wound[8] < 0.3
	-- Off the outer side of each bend, once as the thick of the body comes to it and once as the tail does.
	local passed = math.floor((state.Gone / Tune.WAVE_LONG + 0.08) * 4)
	if passed ~= state.Bends then
		state.Bends = passed
		if isGripping then
			local index = if passed % 2 == 0 then 9 else 14
			local bend = wrapped(state.Yaw[index] - state.Yaw[index - 2])
			local out = heading(state.Yaw[index] - math.sign(bend) * math.pi / 2)
			local wide = if index == 9 then 0.95 else 0.6
			local spot = state.At[index] + out * wide
			local dust = fx.Dusts[fx.Next]
			fx.Next = fx.Next % #fx.Dusts + 1
			put(state.Rig, dust, Vector3.new(spot.X, state.Floor + 0.25, spot.Z), (out + Vector3.yAxis * 0.35).Unit)
			fxBudget.Emit(dust.Puffs, if index == 9 then 3 else 2)
			fxBudget.Emit(dust.Pixels, 1)
		end
	end
	local tail = state.Count - 2
	local place = state.At[tail]
	local side = heading(state.Yaw[tail] + math.pi / 2) * 0.42
	fx.Left.Position = (Vector3.new(place.X, state.Floor + 0.04, place.Z) - side) * state.Rig.Scale
	fx.Right.Position = (Vector3.new(place.X, state.Floor + 0.04, place.Z) + side) * state.Rig.Scale
	fx.Drag.Enabled = isGripping
	-- Gold glints off the diamonds, only as it rears.
	if state.Rear > 0.4 and now.Clock > fx.NextGlint then
		fx.NextGlint = now.Clock + 0.16
		fx.Glint = fx.Glint % 3 + 1
		local index = GLINTS[fx.Glint]
		local glint = fx.Glints[fx.Glint]
		put(state.Rig, glint, state.At[index] + Vector3.yAxis * 0.8, Vector3.yAxis)
		fxBudget.Emit(glint.Pixels, 1)
	end
end

return Motion
