-- Headless check of the Lich's glide (BodyPoseController/Glide): a root moved as a Humanoid moves it (a start, a stop,
-- a strafe, a jump standing and running, a flight of stairs, a turn on the spot, a drop off a ledge) at 60 fps, and
-- what the glide draws: the body's tilt, the legs' swing off it, the height it is drawn at against the root's, the
-- feet's clearance over the floor (never under 0), and its cues. Each beat prints its peaks and how long it took to
-- settle. Run from the repo root:
--   lune run tools/lune/glide.luau "$PWD"
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Glide = H.require("StarterPlayer/StarterPlayerScripts/GlobalClient/Controllers/BodyPoseController/Glide")

local DT = 1 / 60
local WALK = 22
local JUMP = 50
local GRAVITY = 196.2
-- R6: the root's middle 3 studs over the floor; the hips 1 under it, the legs 2 long and 1 deep.
local ROOT_HEIGHT = 3

local glide = Glide.New(0)
glide.Want = 1
glide.Share = 1
local root = { CFrame = CFrame.new(0, ROOT_HEIGHT, 0), AssemblyLinearVelocity = Vector3.zero }
local position = Vector3.new(0, ROOT_HEIGHT, 0)
local velocity = Vector3.zero
local yaw = 0
local floor = 0
local clock = 0

-- The lowest corner of a leg's foot under the root's middle, the body tilted by the glide's frame and the leg swung
-- by `pitch` off it (both back +).
local function footDrop(frame, pitch: number): number
	local hip = frame * CFrame.new(0.5, -1, 0) * CFrame.Angles(-pitch, 0, 0)
	local lowest = math.huge
	for _, z in { -0.5, 0.5 } do
		lowest = math.min(lowest, (hip * Vector3.new(0, -2, z)).Y)
	end
	return lowest
end

local TRACE = process.args[2]
local function frame_lift(): number
	return glide.Frame.Position.Y - 0.4 + 0.4 * math.cos(glide.DrawnPitch)
end

local function beat(label: string, seconds: number, drive: (t: number) -> ())
	local peaks = {
		Pitch = 0,
		Roll = 0,
		LegLeast = math.huge,
		LegMost = -math.huge,
		Lift = -math.huge,
		LiftLeast = math.huge,
		Clear = math.huge,
	}
	local cues = {}
	local settledAt = nil
	local t = 0
	while t < seconds do
		drive(t)
		position += velocity * DT
		if position.Y - ROOT_HEIGHT < floor then
			position = Vector3.new(position.X, floor + ROOT_HEIGHT, position.Z)
			velocity = Vector3.new(velocity.X, 0, velocity.Z)
		end
		root.CFrame = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
		root.AssemblyLinearVelocity = velocity
		clock += DT
		local cue, strength = Glide.Step(glide, root :: any, position.Y - ROOT_HEIGHT > floor + 1e-3, 1, DT, clock)
		if TRACE == label and math.floor(t / 0.05 + 0.5) ~= math.floor((t - DT) / 0.05 + 0.5) then
			print(
				string.format(
					"    %.2fs h %+.2f hv %+.2f rise %+.1f gr %.2f root %+.2f lift %.2f pitch %+5.1f legs %+5.1f %+5.1f",
					t,
					glide.Height,
					glide.HeightVelocity,
					glide.Rise,
					clock - glide.GroundedAt,
					position.Y - ROOT_HEIGHT - floor,
					frame_lift(),
					math.deg(glide.DrawnPitch),
					math.deg(glide.LegPitch[1]),
					math.deg(glide.LegPitch[2])
				)
			)
		end
		if cue then table.insert(cues, string.format("%s %.2f at %.2fs", cue, strength, t)) end
		local frame = glide.Frame
		local lift = frame.Position.Y - 0.4 + 0.4 * math.cos(glide.DrawnPitch)
		peaks.Pitch = if math.abs(glide.DrawnPitch) > math.abs(peaks.Pitch) then glide.DrawnPitch else peaks.Pitch
		peaks.Roll = if math.abs(glide.DrawnRoll) > math.abs(peaks.Roll) then glide.DrawnRoll else peaks.Roll
		for index = 1, 2 do
			peaks.LegLeast = math.min(peaks.LegLeast, glide.LegPitch[index])
			peaks.LegMost = math.max(peaks.LegMost, glide.LegPitch[index])
			local clear = position.Y + footDrop(frame, glide.LegPitch[index]) - floor
			peaks.Clear = math.min(peaks.Clear, clear)
		end
		peaks.Lift = math.max(peaks.Lift, lift)
		peaks.LiftLeast = math.min(peaks.LiftLeast, lift)
		-- Settled: the springs' own swing (past the sways, which never stop) under a degree a second.
		local moving = math.abs(glide.PitchVelocity)
			+ math.abs(glide.RollVelocity)
			+ math.abs(glide.Legs[1].PitchVelocity)
		if moving > 0.3 then
			settledAt = nil
		elseif not settledAt then
			settledAt = t
		end
		t += DT
	end
	print(
		string.format(
			"%-22s tilt %+5.1f fwd %+5.1f right | legs off body %+5.1f..%+5.1f deg | lift %.2f..%.2f | feet clear %.2f | still from %s",
			label,
			math.deg(peaks.Pitch),
			math.deg(peaks.Roll),
			math.deg(peaks.LegLeast),
			math.deg(peaks.LegMost),
			peaks.LiftLeast,
			peaks.Lift,
			peaks.Clear,
			if settledAt then string.format("%.2fs", settledAt) else "never"
		)
	)
	if #cues > 0 then print("    cues: " .. table.concat(cues, ", ")) end
end

-- A Humanoid's walk comes up to speed in about a tenth of a second.
local function walkTo(target: Vector3)
	return function()
		local flat = Vector3.new(velocity.X, 0, velocity.Z)
		local step = (target - flat) * math.min(1, DT / 0.1)
		velocity += step
	end
end

local function still() end

beat("stand", 2, still)
beat("start forward", 2, walkTo(Vector3.new(0, 0, -WALK)))
beat("stop", 2, walkTo(Vector3.zero))
beat("strafe right", 1.5, walkTo(Vector3.new(WALK, 0, 0)))
beat("stop strafe", 2, walkTo(Vector3.zero))
beat("jump standing", 2, function(t)
	if t == 0 then velocity = Vector3.new(0, JUMP, 0) end
	if position.Y - ROOT_HEIGHT > floor + 1e-3 or velocity.Y > 0 then
		velocity -= Vector3.new(0, GRAVITY * DT, 0)
	end
end)
beat("run then jump", 2.5, function(t)
	walkTo(Vector3.new(0, 0, -WALK))()
	if math.abs(t - 0.6) < DT / 2 then velocity = Vector3.new(velocity.X, JUMP, velocity.Z) end
	if position.Y - ROOT_HEIGHT > floor + 1e-3 or velocity.Y > 0 then
		velocity -= Vector3.new(0, GRAVITY * DT, 0)
	end
end)
beat("stop after", 2, walkTo(Vector3.zero))
-- Stairs: a 1-stud step every 0.25 s, the root climbing it over three frames once the tread is under the body.
local stairBase = 0
beat("up a stair", 2, function(t)
	walkTo(Vector3.new(0, 0, -WALK * 0.6))()
	if t == 0 then stairBase = floor end
	local step = math.min(math.floor(t / 0.25), 4)
	local inStep = math.min((t - step * 0.25) / (3 * DT), 1)
	floor = stairBase + step + (if inStep >= 1 or t >= 1.25 then 1 else 0)
	local y = stairBase + ROOT_HEIGHT + step + if t < 1.25 then inStep else 1
	velocity = Vector3.new(velocity.X, (y - position.Y) / DT, velocity.Z)
end)
beat("stop on top", 2, function()
	walkTo(Vector3.zero)()
	velocity = Vector3.new(velocity.X, 0, velocity.Z)
end)
-- Down a long flight and out onto the level at the lobby's speed: on the floor all the way down, its root falling
-- 22 studs a second, faster than a landing's (no Land, no hop).
beat("down a flight", 1.5, function(t)
	walkTo(Vector3.new(0, 0, -33))()
	local drop = if t < 1 then 22 else 0
	floor -= drop * DT
	velocity = Vector3.new(velocity.X, -drop, velocity.Z)
end)
beat("turn on the spot", 1.5, function(t)
	yaw += (if t < 0.5 then 6 else 0) * DT
end)
beat("off a 10-stud ledge", 2.5, function(t)
	walkTo(if t < 0.4 then Vector3.new(0, 0, -WALK) else Vector3.zero)()
	if t < DT / 2 then
		floor -= 10
	end
	if position.Y - ROOT_HEIGHT > floor + 1e-3 then
		velocity -= Vector3.new(0, GRAVITY * DT, 0)
	end
end)
