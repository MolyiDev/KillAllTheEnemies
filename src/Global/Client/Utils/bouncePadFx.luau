-- The Bounce Pad as every client draws it (over slimeFx): a ball of slime thrown from the hands that opens as it comes
-- down and slaps onto the floor, its face to whoever threw it; it gives under who steps on it, springs them up and rings
-- on, delighted, its rim rolling; the bodies it throws tumble through the air and splat where they land (flungBodies), and
-- it melts away. Its bones are posed between slimePoses' on springs, never by a clip, so a slap on a slap adds up. Said
-- when by the BouncePad kind.
local Workspace = game:GetService("Workspace")
local flungBodies = require(script.Parent.flungBodies)
local fxBudget = require(script.Parent.fxBudget)
local slimeFx = require(script.Parent.slimeFx)
local slimeModels = require(script.Parent.slimeModels)
local slimePoses = require(script.Parent.slimePoses)
local springStep = require(script.Parent.springStep)

local bouncePadFx = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi
local PARK = CFrame.new(0, -420, 0)
local POSES = slimePoses.Pad
local MODEL = "BouncePad"

local Tune = table.freeze({
	-- The model's half width at its own size, and the most it is off the asked size before it is made another (a write a
	-- throw, never a frame).
	HALF = 6.85,
	-- The burst templates' own radius, and a landing's own reach.
	DRAWN_RADIUS = 8,
	DRAWN_REACH = 5,
	-- In the air it is a ball till OPENS of its flight, then opens into its slap; it spins flat on its way, as a hat is
	-- thrown (its face flashes by; turned over, its hollow underside was what its thrower saw), leaning back LEANS.
	ARC = 7,
	ARC_PER_STUD = 0.1,
	OPENS = 0.72,
	-- Out of the hand it is a Slime Ball, which grows from HELD studs tall to the pad's own ball by SWAPS of the way.
	SWAPS = 0.5,
	HELD = 3.3,
	BALL = 4.8,
	TURNS = math.rad(720),
	LEANS = math.rad(28),
	-- Its press (above 0 pushed in, under 0 thrown up), sprung to rest: some four swings before it is still.
	PRESS_OMEGA = 17,
	PRESS_DAMP = 0.13,
	PRESS_MOST = 1.35,
	THROWN_MOST = 1.25,
	-- What kicks it: slapped down, given under a step, a throw, a body come down on it, a player's jump.
	SLAP_KICK = 24,
	GIVE_KICK = 9,
	THROW_KICK = -30,
	CATCH_KICK = 13,
	-- The rim rolls after a kick: how high (studs at the model's size), how fast round, how soon it lies still.
	ROLL_HIGH = 0.7,
	ROLL_SPEED = 19,
	ROLL_DIES = 3.4,
	ROLL_MOST = 1.3,
	-- The slap: the crown of jelly it throws up round its rim (CROWN_OUT of its radius, so tall), and who stands within HOPS
	-- of the rim hops as the ring passes under them (RING_SPEED studs a second).
	CROWN_OUT = 0.94,
	CROWN_TALL = 11.5,
	HOPS = 9,
	RING_SPEED = 75,
	-- A body come down: its crown (of the landing's reach), its star (of the body's height), and who it lands on is bowled
	-- over. Another within NEAR studs and SAME seconds is the same splat.
	CRASH_CROWN = 0.66,
	CRASH_TALL = 6,
	CRASH_PUDDLE = 0.2,
	NEAR = 3,
	SAME = 0.14,
	-- Alone it breathes: so deep, so often a second; its rim stirs each STIRS seconds. It looks at whoever is nearest within
	-- SEES studs of its rim: its eyes go this far (studs at the model's size), this soon; one this near makes it grin.
	BREATHES = 0.13,
	BREATH = 0.8,
	STIRS = 1.7,
	SEES = 26,
	EYES_GO = 0.3,
	EYES_LIFT = 0.12,
	LOOK_OMEGA = 14,
	GRINS_AT = 7,
	GRIN = 0.4,
	LOOK_EVERY = 0.12,
	-- Its face: how soon it changes, how long it gapes after a throw and is shut with joy after that, and its own blinks.
	FACE_OMEGA = 40,
	FACE_DAMP = 0.7,
	GAPE = 0.34,
	JOY = 0.5,
	BLINK_EVERY = NumberRange.new(1.1, 2.4),
	BLINK = 0.13,
	-- It melts over this long, sinking this far.
	MELTS = 0.55,
	SINKS = 1.2,
	-- The crown its rim throws as it slaps down: this many places round it.
	RIM_PLACES = 10,
	-- A drop off a body in the air each this many seconds, of the nearest so many.
	TRAIL_EVERY = 0.07,
	TRAILS = 12,
	-- Counts, by what is thrown.
	THROW = { Bars = NumberRange.new(5, 7), Drops = NumberRange.new(10, 13), Deep = NumberRange.new(4, 6) },
	THROW_NEAR = { Drops = NumberRange.new(4, 6), Deep = NumberRange.new(2, 3) },
	DRIP = { Drops = NumberRange.new(1, 2), Deep = NumberRange.new(1, 1) },
	SLAP_STAGES = {
		{
			At = 0,
			Layers = {
				Core = NumberRange.new(1, 1),
				Bars = NumberRange.new(10, 13),
				DeepBars = NumberRange.new(4, 6),
			},
		},
		{
			At = 0.03,
			Layers = {
				Drops = NumberRange.new(16, 21),
				Deep = NumberRange.new(8, 11),
				Mist = NumberRange.new(4, 6),
				Bubbles = NumberRange.new(5, 8),
			},
		},
	},
	RIM = { Bars = NumberRange.new(1, 2), Drops = NumberRange.new(3, 4), Deep = NumberRange.new(1, 2) },
	RING = { Lip = NumberRange.new(1, 1) },
	FLING = {
		Bars = NumberRange.new(6, 8),
		DeepBars = NumberRange.new(3, 4),
		Drops = NumberRange.new(12, 16),
		Deep = NumberRange.new(6, 8),
	},
	CATCH = { Drops = NumberRange.new(5, 7), Deep = NumberRange.new(2, 4) },
	CRASH = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(7, 9),
		DeepBars = NumberRange.new(3, 4),
		Crown = NumberRange.new(6, 8),
		Deep = NumberRange.new(4, 6),
		Fat = NumberRange.new(2, 3),
		Lip = NumberRange.new(1, 1),
	},
	TRAIL = { Drops = NumberRange.new(1, 1) },
	MELT = { Bubbles = NumberRange.new(9, 13), Drops = NumberRange.new(6, 9) },
	-- Fat drops: off the slap, a throw and a landing.
	SLAP_GLOBS = 12,
	FLING_GLOBS = 4,
	CRASH_GLOBS = 3,
})

export type TBodies = flungBodies.TBodies
bouncePadFx.Bodies = nil :: TBodies?

-- What is seen as it happens, for the kind's sounds and the view: the pad down; a throw (which bounce, how many); a body
-- come down (on which bounce, on the pad again or splat); melting.
bouncePadFx.OnSlap = nil :: ((at: Vector3, isOwn: boolean) -> ())?
bouncePadFx.OnCrash = nil :: ((at: Vector3, bounce: number, isOwn: boolean) -> ())?
bouncePadFx.OnCatch = nil :: ((at: Vector3, bounce: number) -> ())?

type TWorn = { Model: Model, Bones: slimeModels.TBones, Scale: number }
export type TPad = {
	Id: number,
	At: Vector3,
	Radius: number,
	Reach: number,
	IsOwn: boolean,
	-- How it stands on its floor, its face to its thrower.
	Frame: CFrame,
	-- From the hand, down at LandsAt (slimeFx.Now), gone from GoneAt.
	From: Vector3,
	BornAt: number,
	LandsAt: number,
	GoneAt: number,
	IsDown: boolean,
	Jelly: slimeFx.TJelly?,
	Worn: TWorn?,
	Press: number,
	PressSpeed: number,
	-- The rim's roll: how high, and since when.
	Roll: number,
	RolledAt: number,
	-- Its face: how far its eyes are shut and its mouth open, each on a spring; what they are held at until.
	Shut: number,
	ShutSpeed: number,
	Aah: number,
	AahSpeed: number,
	GapesUntil: number,
	JoyUntil: number,
	BlinksAt: number,
	DripsAt: number,
	-- Where its eyes are turned (across and up, -1 to 1), toward what, and how near that is; when it looks again.
	Eyes: Vector2,
	EyesTo: Vector2,
	Nearest: number,
	LooksAt: number,
	StirsAt: number,
}

local pads: { [number]: TPad } = {}
local spares: { TWorn } = {}
local random = Random.new()
-- Who is in the air, for what comes off them: by id.
local aloft: { [number]: number } = {}
local trailsAt = 0
-- The last landings, for what is one splat: where and when.
local crashes: { { At: Vector3, From: number } } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function between(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

-- ================================================================ The model

-- The pad's model at `scale`: a spare one of that size, else a spare made it, else a new one.
local function take(scale: number): TWorn?
	local best = nil
	for index, spare in spares do
		if math.abs(spare.Scale - scale) < 0.01 then
			table.remove(spares, index)
			return spare
		end
		best = index
	end
	local worn = if best then table.remove(spares, best) else nil
	if not worn then
		local model = slimeModels.Clone(MODEL)
		if not model then return nil end
		worn = { Model = model, Bones = slimeModels.Bones(model), Scale = 1 }
		model.Parent = slimeFx.Folder()
	end
	local made = worn :: TWorn
	made.Scale = scale
	made.Model:ScaleTo(scale)
	return made
end

local function give(worn: TWorn?)
	if not worn then return end
	worn.Model:PivotTo(PARK)
	table.insert(spares, worn)
end

-- A pad's model made ready out of sight (warmed before the first throw, which would build it in its own frame).
function bouncePadFx.Warm()
	if #spares == 0 and next(pads) == nil then give(take(1)) end
end

local RIMS = { "Rim1", "Rim2", "Rim3", "Rim4", "Rim5", "Rim6", "Rim7", "Rim8" }
-- What the face is told by apart from the press: which pose has the eyes shut, and which the mouth open.
local EYES = table.freeze({ EyeLeft = true, EyeRight = true, ShutLeft = true, ShutRight = true })
local MOUTH = table.freeze({ Smile = true, Aah = true })

local function lay(bone: Bone, at: CFrame, scale: number)
	bone.Transform = at.Rotation + at.Position * scale
end

-- Every bone from the press, the rim's roll and the face. `melted`: how far gone it is.
local function pose(pad: TPad, worn: TWorn, now: number, melted: number)
	local breath = math.sin(now * Tune.BREATH * TAU) * Tune.BREATHES
	local press = math.clamp(pad.Press + breath, -Tune.THROWN_MOST, Tune.PRESS_MOST)
	local toward = if press >= 0 then POSES.Pressed else POSES.Thrown
	local far = math.abs(press)
	local since = now - pad.RolledAt
	local roll = pad.Roll * math.exp(-since * Tune.ROLL_DIES)
	for name, bone in worn.Bones do
		local at = CFrame.identity
		if EYES[name] then
			at = CFrame.new(pad.Eyes.X * Tune.EYES_GO, pad.Eyes.Y * Tune.EYES_LIFT, 0)
				:Lerp(POSES.Blink[name] or at, pad.Shut)
		elseif MOUTH[name] then
			at = at:Lerp(POSES.Thrown[name] or at, pad.Aah)
		else
			at = at:Lerp(toward[name] or at, far)
		end
		if melted > 0 then at = at:Lerp(POSES.Gone[name] or at, melted) end
		lay(bone, at, worn.Scale)
	end
	if roll < 0.01 then return end
	for index, name in RIMS do
		local bone = worn.Bones[name]
		if not bone then continue end
		-- Two crests go round it.
		local high = math.sin(since * Tune.ROLL_SPEED - index * TAU / 4) * roll * Tune.ROLL_HIGH
		bone.Transform += UP * high * worn.Scale
	end
end

local function kick(pad: TPad, speed: number, roll: number)
	pad.PressSpeed += speed
	pad.Roll = math.min(pad.Roll * math.exp(-(slimeFx.Now() - pad.RolledAt) * Tune.ROLL_DIES) + roll, Tune.ROLL_MOST)
	pad.RolledAt = slimeFx.Now()
end

-- ================================================================ Its life

-- Pad `id` leaves the hands at `from` for its floor `at`, there in `flight` seconds, its face by `yaw`, `radius` studs from
-- its middle to its rim's edge; a body it throws hurts what is within `reach` of where it lands.
function bouncePadFx.Throw(
	id: number,
	from: Vector3,
	at: Vector3,
	yaw: number,
	radius: number,
	flight: number,
	reach: number,
	isOwn: boolean
)
	local now = slimeFx.Now()
	local before = pads[id]
	if before then
		give(before.Worn)
		slimeFx.Give(before.Jelly)
	end
	local worn = take(radius / Tune.HALF)
	pads[id] = {
		Id = id,
		At = at,
		Radius = radius,
		Reach = reach,
		IsOwn = isOwn,
		Frame = CFrame.lookAlong(at, Vector3.new(math.sin(yaw), 0, math.cos(yaw))),
		From = from,
		BornAt = now,
		LandsAt = now + flight,
		GoneAt = math.huge,
		IsDown = false,
		Jelly = slimeFx.Take("SlimeBall"),
		Worn = worn,
		Press = 0,
		PressSpeed = 0,
		Roll = 0,
		RolledAt = 0,
		Shut = 0,
		ShutSpeed = 0,
		Aah = 0,
		AahSpeed = 0,
		GapesUntil = 0,
		JoyUntil = 0,
		BlinksAt = now + between(Tune.BLINK_EVERY),
		DripsAt = 0,
		Eyes = Vector2.zero,
		EyesTo = Vector2.zero,
		Nearest = math.huge,
		LooksAt = 0,
		StirsAt = 0,
	}
	local isNear = slimeFx.Away(from) < 6
	slimeFx.Burst("Throw", if isNear then Tune.THROW_NEAR else Tune.THROW, from, at - from, if isNear then 0.5 else 1.3)
end

local function slap(pad: TPad)
	pad.IsDown = true
	slimeFx.Give(pad.Jelly)
	pad.Jelly = nil
	pad.Press, pad.PressSpeed = -0.35, 0
	kick(pad, Tune.SLAP_KICK, 1)
	pad.GapesUntil = 0
	pad.JoyUntil = slimeFx.Now() + 0.22
	local size = pad.Radius / Tune.DRAWN_RADIUS
	local at = pad.At
	slimeFx.Staged("Slap", Tune.SLAP_STAGES, at + UP * 0.8, UP, size)
	slimeFx.Burst("Ring", Tune.RING, at + UP * 0.12, UP, size)
	slimeFx.Puddle("Ring", at, size)
	local places = math.max(math.round(Tune.RIM_PLACES * math.max(fxBudget.Share(), 0.5)), 5)
	for index = 1, places do
		local angle = (index + random:NextNumber(-0.25, 0.25)) * TAU / places
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		slimeFx.Burst("Rim", Tune.RIM, at + way * pad.Radius * 0.92 + UP * 0.5, way * 0.75 + UP, size)
	end
	slimeFx.Globs(at + UP, Tune.SLAP_GLOBS, 1.15, pad.Radius * 2.6, 34, at.Y)
	slimeFx.Crown("Crown", at, pad.Radius * Tune.CROWN_OUT, Tune.CROWN_TALL * size)
	local bodies = bouncePadFx.Bodies
	if bodies then
		for _, id in bodies.IdsNear(at, pad.Radius + Tune.HOPS) do
			local frame = bodies.GetCFrame(id)
			local out = if frame then ((frame.Position - at) * FLAT).Magnitude - pad.Radius else 0
			-- (Those on it are thrown.)
			if out > 0.8 then flungBodies.Nudge(bodies, id, "Hop", at, out / Tune.RING_SPEED) end
		end
	end
	slimeFx.Flash(at, 1)
	local onSlap = bouncePadFx.OnSlap
	if onSlap then onSlap(at, pad.IsOwn) end
end

-- Pad `id` gives under who stepped on it: it is about to throw them.
function bouncePadFx.Give(id: number)
	local pad = pads[id]
	if not pad or not pad.IsDown then return end
	kick(pad, Tune.GIVE_KICK, 0.25)
	pad.GapesUntil = 0
end

export type TFlung = { Id: number, To: Vector3, Seconds: number, IsBack: boolean }

-- Whether a splat at `at` is one with another just there; noted if not.
local function isSame(at: Vector3): boolean
	local now = slimeFx.Now()
	for index = #crashes, 1, -1 do
		local crash = crashes[index]
		if now - crash.From > Tune.SAME then
			table.remove(crashes, index)
		elseif (crash.At - at).Magnitude < Tune.NEAR then
			return true
		end
	end
	table.insert(crashes, { At = at, From = now })
	return false
end

-- A body is down: on the pad again, which gives under it, or splat. True when the pad has it.
local function onDown(
	id: number,
	bounce: number,
	reach: number,
	isOwn: boolean,
	body: number,
	at: Vector3,
	isCaught: boolean
): boolean
	aloft[body] = nil
	local pad = pads[id]
	if isCaught and pad then
		kick(pad, Tune.CATCH_KICK, 0.5)
		slimeFx.Burst("Splat", Tune.CATCH, at + UP * 1.2, UP, 1)
		local onCatch = bouncePadFx.OnCatch
		if onCatch then onCatch(at, bounce) end
		return true
	end
	local bodies = bouncePadFx.Bodies
	local size = reach / Tune.DRAWN_REACH * (1 + (bounce - 1) * 0.12)
	if bodies then
		for _, under in bodies.IdsNear(at, reach) do
			if under ~= body then flungBodies.Nudge(bodies, under, "Bowl", at) end
		end
	end
	local shape = if bodies then bodies.Shape(body) else nil
	slimeFx.Puddle("Crash", at, (if shape then shape.y else 5) * Tune.CRASH_PUDDLE * (1 + (bounce - 1) * 0.12))
	if isSame(at) then return false end
	slimeFx.Crown("Splash", at, reach * Tune.CRASH_CROWN * (1 + (bounce - 1) * 0.12), Tune.CRASH_TALL * size)
	slimeFx.Burst("Crash", Tune.CRASH, at + UP * 0.25, UP, size, 1 + (bounce - 1) * 0.25)
	slimeFx.Globs(at + UP * 0.5, Tune.CRASH_GLOBS + bounce - 1, 0.9, 15, 24, at.Y)
	local onCrash = bouncePadFx.OnCrash
	if onCrash then onCrash(at, bounce, isOwn) end
	return false
end

-- Pad `id` throws `flung` up on their bounce number `bounce`. Bodies fly whether or not this client has the pad.
function bouncePadFx.Fling(id: number, bounce: number, flung: { TFlung })
	local pad = pads[id]
	local bodies = bouncePadFx.Bodies
	local reach = if pad then pad.Reach else Tune.DRAWN_REACH
	local isOwn = pad ~= nil and pad.IsOwn
	-- Told of its throw before this client had it down: it is down.
	if pad and not pad.IsDown then slap(pad) end
	if pad and #flung > 0 then
		local many = math.clamp(#flung / 6, 0.45, 1)
		kick(pad, Tune.THROW_KICK * many, 0.6 * many)
		pad.GapesUntil = slimeFx.Now() + Tune.GAPE
		pad.JoyUntil = pad.GapesUntil + Tune.JOY
		local size = pad.Radius / Tune.DRAWN_RADIUS
		slimeFx.Burst("Fling", Tune.FLING, pad.At + UP * 1.4, UP, size, 0.4 + 0.6 * many)
		slimeFx.Burst("Ring", Tune.RING, pad.At + UP * 0.12, UP, size * 0.85)
		slimeFx.Globs(pad.At + UP * 2, Tune.FLING_GLOBS * many, 0.95, 9, 48, pad.At.Y)
	end
	if not bodies then return end
	for _, each in flung do
		local body = each.Id
		aloft[body] = slimeFx.Now() + each.Seconds
		flungBodies.Fling(bodies, {
			Id = body,
			To = each.To,
			Seconds = each.Seconds,
			Bounce = bounce,
			IsCaught = each.IsBack,
			OnDown = function(at: Vector3, isCaught: boolean): boolean
				return onDown(id, bounce, reach, isOwn, body, at, isCaught)
			end,
		})
	end
end

-- A player jumps off pad `id`, or comes down on it (`isDown`).
function bouncePadFx.Bounced(id: number, at: Vector3, isDown: boolean)
	local pad = pads[id]
	if not pad then return end
	if isDown then
		kick(pad, Tune.CATCH_KICK, 0.5)
		return
	end
	kick(pad, Tune.THROW_KICK * 0.8, 0.6)
	pad.GapesUntil = slimeFx.Now() + Tune.GAPE
	pad.JoyUntil = pad.GapesUntil + Tune.JOY
	slimeFx.Burst(
		"Fling",
		Tune.FLING,
		Vector3.new(at.X, pad.At.Y + 1, at.Z),
		UP,
		pad.Radius / Tune.DRAWN_RADIUS * 0.7,
		0.45
	)
end

function bouncePadFx.Gone(id: number)
	local pad = pads[id]
	if not pad or pad.GoneAt < math.huge then return end
	pad.GoneAt = slimeFx.Now()
	slimeFx.Burst("Melt", Tune.MELT, pad.At + UP, UP, pad.Radius / Tune.DRAWN_RADIUS)
end

-- The pads lying on their floors now, by id: what a player bounces on.
function bouncePadFx.Lying(): { [number]: TPad }
	return pads
end

-- ================================================================ The frame

local function stepFlight(pad: TPad, now: number)
	local share = math.clamp((now - pad.BornAt) / math.max(pad.LandsAt - pad.BornAt, 0.05), 0, 1)
	local worn = pad.Worn
	local across = pad.At - pad.From
	local arc = Tune.ARC + across.Magnitude * Tune.ARC_PER_STUD
	local at = pad.From + across * share + UP * arc * 4 * share * (1 - share)
	local jelly = pad.Jelly
	if jelly and share < Tune.SWAPS then
		local tall = Tune.HELD + (Tune.BALL * pad.Radius / Tune.HALF - Tune.HELD) * smooth(share / Tune.SWAPS)
		local turn = CFrame.Angles(0, Tune.TURNS * share, 0)
		slimeFx.Pose(jelly, CFrame.new(at) * turn * pad.Frame.Rotation, tall, slimeFx.Along(1.12))
	elseif worn then
		slimeFx.Give(jelly)
		pad.Jelly = nil
		local open = smooth((share - Tune.OPENS) / (1 - Tune.OPENS))
		-- Level again as it opens, its face where it belongs.
		local flat = across * FLAT
		local axis = if flat.Magnitude > 0.5 then UP:Cross(flat.Unit) else pad.Frame.XVector
		local turn = Tune.TURNS * (1 - (1 - share) * (1 - share))
		slimeModels.Pose(worn.Bones, POSES.Ball, POSES.Slap, open, worn.Scale)
		-- Turned about the ball's middle, which its bones hold over its foot.
		local middle = CFrame.new(0, 2.4 * worn.Scale * (1 - open), 0)
		worn.Model:PivotTo(
			CFrame.new(at)
				* CFrame.fromAxisAngle(axis, -Tune.LEANS * (1 - open))
				* CFrame.Angles(0, turn, 0)
				* pad.Frame.Rotation
				* middle:Inverse()
		)
	end
	if now < pad.DripsAt or slimeFx.Away(at) < 7 then return end
	pad.DripsAt = now + 0.03
	slimeFx.Burst("Drip", Tune.DRIP, at, UP, 1.6)
end

-- Whoever is nearest it, on the floor or on their way down: its eyes go to them.
local function look(pad: TPad)
	local best, found = pad.Radius + Tune.SEES, nil
	local bodies = bouncePadFx.Bodies
	if bodies then
		for _, id in bodies.IdsNear(pad.At, best) do
			local frame = bodies.GetCFrame(id)
			local away = if frame then ((frame.Position - pad.At) * FLAT).Magnitude else math.huge
			if away < best then
				best, found = away, frame
			end
		end
	end
	local view = Workspace.CurrentCamera.CFrame.Position
	local at = if found then found.Position else view
	pad.Nearest = if found then best - pad.Radius else math.huge
	-- (Its face looks along its frame's -Z; the bones' X is the face's own left.)
	local offset = pad.Frame:PointToObjectSpace(at)
	local across = Vector2.new(-offset.X, -offset.Z)
	local way = if across.Magnitude > 0.5 then across.Unit else Vector2.new(0, 1)
	pad.EyesTo = Vector2.new(way.X, math.clamp((offset.Y - 2) / 12, -0.4, 1) + math.max(-way.Y, 0) * 0.6)
end

local function stepFace(pad: TPad, now: number, dt: number)
	if now >= pad.LooksAt then
		pad.LooksAt = now + Tune.LOOK_EVERY
		look(pad)
	end
	pad.Eyes = pad.Eyes:Lerp(pad.EyesTo, 1 - math.exp(-Tune.LOOK_OMEGA * dt))
	-- Its rim stirs by itself.
	if now >= pad.StirsAt then
		pad.StirsAt = now + Tune.STIRS
		kick(pad, 0, 0.22)
	end
	local grins = if pad.Nearest < Tune.GRINS_AT then Tune.GRIN else 0
	if now >= pad.BlinksAt then
		if now >= pad.BlinksAt + Tune.BLINK then pad.BlinksAt = now + between(Tune.BLINK_EVERY) end
	end
	local isGaping = now < pad.GapesUntil
	local isShut = not isGaping and (now < pad.JoyUntil or now >= pad.BlinksAt or pad.Press > 0.45)
	pad.Shut, pad.ShutSpeed =
		springStep(pad.Shut, pad.ShutSpeed, if isShut then 1 else 0, Tune.FACE_OMEGA, Tune.FACE_DAMP, dt)
	pad.Aah, pad.AahSpeed = springStep(
		pad.Aah,
		pad.AahSpeed,
		if isGaping or now < pad.JoyUntil then 1 else grins,
		Tune.FACE_OMEGA,
		Tune.FACE_DAMP,
		dt
	)
end

-- One pad a frame on; false once it is gone.
local function stepPad(pad: TPad, now: number, dt: number): boolean
	if not pad.IsDown then
		if now < pad.LandsAt then
			stepFlight(pad, now)
			return true
		end
		slap(pad)
	end
	local melted = smooth((now - pad.GoneAt) / Tune.MELTS)
	if melted >= 1 then return false end
	pad.Press, pad.PressSpeed = springStep(pad.Press, pad.PressSpeed, 0, Tune.PRESS_OMEGA, Tune.PRESS_DAMP, dt)
	stepFace(pad, now, dt)
	local worn = pad.Worn
	if not worn then return true end
	worn.Model:PivotTo(pad.Frame - UP * melted * Tune.SINKS * worn.Scale)
	pose(pad, worn, now, melted)
	return true
end

-- What comes off the bodies in the air, the nearest first come.
local function stepTrails(now: number)
	if now < trailsAt then return end
	trailsAt = now + Tune.TRAIL_EVERY
	local bodies = bouncePadFx.Bodies
	if not bodies then return end
	local left = math.floor(Tune.TRAILS * fxBudget.Share())
	for id, downAt in aloft do
		if now > downAt + 1 then
			aloft[id] = nil
			continue
		end
		if left <= 0 or now > downAt then continue end
		local frame = bodies.GetCFrame(id)
		if not frame then
			aloft[id] = nil
			continue
		end
		left -= 1
		slimeFx.Burst("Trail", Tune.TRAIL, frame.Position + UP * 2, UP)
	end
end

function bouncePadFx.Step(dt: number)
	local now = slimeFx.Now()
	for id, pad in pads do
		if stepPad(pad, now, dt) then continue end
		give(pad.Worn)
		pads[id] = nil
	end
	stepTrails(now)
end

return bouncePadFx
