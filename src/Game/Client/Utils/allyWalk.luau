-- How a squadmate nobody plays goes about on this client, whoever has some (bravoAllies, BotsController): the server says
-- where its feet are ten times a second, and the body is sprung after that and round to its facing, its legs swung off the
-- ground it covers. The owner keeps one a body, on a clock of its own, steps it each frame, places the body where Frame
-- says and calls Swing once the Animator has run (PreSimulation).
local allyWalk = {}

local UP = Vector3.yAxis
-- An R6 root's height over its feet.
local ROOT_UP = 3

local Tune = table.freeze({
	-- Their feet drawn between the server's last two words, SPACING apart; past JUMP studs they are simply there.
	SPACING = 0.1,
	JUMP = 14,
	-- Sprung after that place and round to their facing (how stiffly, a second), so a walk starts and stops as a body
	-- does.
	FOLLOW_RATE = 16,
	TURN_RATE = 13,
	-- The legs: a stride's studs for both feet, how far each swings (radians) at WALK_SPEED, how the body dips; eased
	-- in and out at GAIT_RATE. Slower than STILL studs a second they stand.
	STRIDE = 7.2,
	SWING = 0.72,
	WALK_SPEED = 18,
	DIP = 0.13,
	GAIT_RATE = 11,
	STILL = 1.2,
	-- Off their place and still going, and off their facing, by less than this in all: at rest.
	AT_REST = 0.004,
})

export type THip = { Joint: Motor6D, Rotation: CFrame, Side: number }
export type TWalk = {
	Hips: { THip },
	-- The server's last two words of their feet, when the last came, and the way it says they face.
	From: Vector3,
	To: Vector3,
	ToldAt: number,
	Yaw: number,
	-- As drawn.
	At: Vector3,
	Going: Vector3,
	Facing: number,
	Turning: number,
	Phase: number,
	Gait: number,
	-- Placed at rest: nothing to draw again until something moves them.
	IsStill: boolean,
}

local function hipsOf(model: Model): { THip }
	local torso = model:FindFirstChild("Torso")
	local hips = {}
	for _, name in { "Right Hip", "Left Hip" } do
		local joint = if torso then torso:FindFirstChild(name) else nil
		if not joint or not joint:IsA("Motor6D") then continue end
		table.insert(hips, {
			Joint = joint,
			Rotation = joint.C0.Rotation,
			Side = if name == "Right Hip" then 1 else -1,
		})
	end
	return hips
end

-- `model` stood at `feet` facing `yaw`, at `clock`.
function allyWalk.New(model: Model, feet: Vector3, yaw: number, clock: number): TWalk
	return {
		Hips = hipsOf(model),
		From = feet,
		To = feet,
		ToldAt = clock,
		Yaw = yaw,
		At = feet,
		Going = Vector3.zero,
		Facing = yaw,
		Turning = 0,
		Phase = 0,
		Gait = 0,
		IsStill = false,
	}
end

-- The server has them at `at` facing `yaw` now.
function allyWalk.Told(walk: TWalk, at: Vector3, yaw: number, clock: number)
	-- From where they are drawn now, so a late word never throws them back.
	local isFar = (at - walk.At).Magnitude > Tune.JUMP
	walk.From = if isFar then at else walk.At
	if isFar then
		walk.At, walk.Going = at, Vector3.zero
	end
	walk.To = at
	walk.ToldAt = clock
	walk.Yaw = yaw
end

-- They stand at `feet` facing `yaw` from now on, at once.
function allyWalk.Stand(walk: TWalk, feet: Vector3, yaw: number, clock: number)
	walk.From, walk.To, walk.At, walk.ToldAt = feet, feet, feet, clock
	walk.Yaw, walk.Facing, walk.Phase, walk.Gait = yaw, yaw, 0, 0
end

local function stepLegs(walk: TWalk, covered: number, speed: number, dt: number)
	local want = if speed > Tune.STILL then math.min(speed / Tune.WALK_SPEED, 1.15) else 0
	local gait = walk.Gait + (want - walk.Gait) * (1 - math.exp(-Tune.GAIT_RATE * dt))
	if gait < 0.01 then gait = 0 end
	if gait == 0 and walk.Gait == 0 then return end
	walk.Gait = gait
	walk.Phase = (walk.Phase + covered / Tune.STRIDE * 2 * math.pi) % (2 * math.pi)
end

-- One frame at `clock`. Whether it moved: a body stood where it is to be is not placed again for nothing.
function allyWalk.Step(walk: TWalk, clock: number, dt: number): boolean
	local share = math.clamp((clock - walk.ToldAt) / Tune.SPACING, 0, 1)
	local goal = walk.From:Lerp(walk.To, share)
	local off = walk.At - goal
	local turn = (walk.Yaw - walk.Facing + math.pi) % (2 * math.pi) - math.pi
	local isStill = walk.Gait == 0
		and off.Magnitude + walk.Going.Magnitude < Tune.AT_REST
		and math.abs(turn) + math.abs(walk.Turning) < Tune.AT_REST
	if isStill and walk.IsStill then return false end
	walk.IsStill = isStill

	-- Critically damped, in its closed form: a slow frame never throws it.
	local rate = Tune.FOLLOW_RATE
	local fade = math.exp(-rate * dt)
	local push = (walk.Going + off * rate) * dt
	local at = goal + (off + push) * fade
	walk.Going = (walk.Going - push * rate) * fade
	local moved = (at - walk.At) * Vector3.new(1, 0, 1)
	walk.At = at
	rate = Tune.TURN_RATE
	fade = math.exp(-rate * dt)
	local swing = (walk.Turning - turn * rate) * dt
	walk.Facing += turn + (swing - turn) * fade
	walk.Turning = (walk.Turning - swing * rate) * fade

	-- Walking backwards or sideways off the way they face, their legs go the way they go.
	local ahead = Vector3.new(math.sin(walk.Facing), 0, math.cos(walk.Facing))
	local covered = moved.Magnitude
	-- A frame with no time in it moves nobody.
	local speed = if dt > 0 then covered / dt else 0
	stepLegs(walk, if moved:Dot(ahead) < 0 then -covered else covered, speed, dt)
	return true
end

-- Where its root is drawn, for a body `scale` times an avatar's own size.
function allyWalk.Frame(walk: TWalk, scale: number?): CFrame
	local dip = -Tune.DIP * walk.Gait * (0.5 - 0.5 * math.cos(2 * walk.Phase))
	return CFrame.new(walk.At + UP * (ROOT_UP * (scale or 1) + dip)) * CFrame.Angles(0, walk.Facing + math.pi, 0)
end

-- Its legs as it walks, straight from the hip, ahead of it and behind it by turns, in the torso's frame. Written after the
-- Animator, which puts every joint back at rest (none of its clips plays), and before the joints are solved.
function allyWalk.Swing(walk: TWalk)
	if walk.Gait == 0 then return end
	for _, hip in walk.Hips do
		local swing = math.sin(walk.Phase) * hip.Side * Tune.SWING * walk.Gait
		local rotation = hip.Rotation
		hip.Joint.Transform = rotation:Inverse() * CFrame.Angles(swing, 0, 0) * rotation
	end
end

return allyWalk
