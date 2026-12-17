-- Headless check of the Stampede movement (BodyPoseController/Stampede): a root moved as a Humanoid moves it (a run, a
-- stop, a backpedal, a jump standing and running, a paw at the floor) at 60 fps. Prints the run at the Game place's
-- speed on the columns Assets/animations/R6Reference/legs.py reads the reference clips in, then for each beat the
-- sharpest change of speed a frame of any part (a snap is a spike there), how far a planted foot slides, how far a
-- leg's top goes up into the torso, the lowest corner of a foot, and the cues. Run from the repo root:
--   lune run tools/lune/stampede.luau "$PWD" [scale]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Stampede = H.require("StarterPlayer/StarterPlayerScripts/GlobalClient/Controllers/BodyPoseController/Stampede")

local DT = 1 / 60
local RUN = 22
local JUMP = 50
local GRAVITY = 196.2
local SCALE = tonumber(process.args[2]) or 1.12

-- A slope's climb (studs a second) under a run on the floor: a stair's or a slope's is as fast as a jump's.
local slope = 0
local body = Stampede.New(3)
body.Want, body.Share = 1, 1
local position = Vector3.new(0, 3 * SCALE, 0)
local velocity = Vector3.zero

-- Every part's middle in the root's frame.
local function parts(): { [string]: any }
	local s = SCALE
	local torso = body.Torso
	local out = {
		Torso = torso,
		Head = torso * CFrame.new(0, 1.5 * s, 0),
	}
	for index, name in { "Right", "Left" } do
		local side = if index == 1 then 1 else -1
		out[name .. "Leg"] = CFrame.new(side * s, -s, 0) * body.Legs[index] * CFrame.new(-side * 0.5 * s, -s, 0)
		local shoulder = torso * (Vector3.new(side * s, 0.5 * s, 0) + body.ArmSlides[index])
		out[name .. "Arm"] = CFrame.new(shoulder) * body.Arms[index] * CFrame.new(side * 0.5 * s, -0.5 * s, 0)
	end
	return out
end

local function lowest(leg): number
	local s = SCALE
	local low = math.huge
	for _, z in { -0.5, 0.5 } do
		low = math.min(low, (leg * Vector3.new(0, -s, z * s)).Y)
	end
	return low + 3 * s
end

local function step(isBack: boolean, isArmed: boolean): { string }
	position += velocity * DT
	if position.Y < 3 * SCALE then
		position = Vector3.new(position.X, 3 * SCALE, position.Z)
		velocity = Vector3.new(velocity.X, 0, velocity.Z)
	end
	local isOffFloor = position.Y > 3 * SCALE
	Stampede.Step(body, velocity + Vector3.new(0, slope, 0), isOffFloor, SCALE, isBack, isArmed, DT)
	local cues = {}
	for index, cue in body.Cues do
		table.insert(
			cues,
			string.format("%s%s %.1f", cue, if body.CueFeet[index] == 1 then "R" else "L", body.Strengths[index])
		)
	end
	return cues
end

local function beat(label: string, seconds: number, wanted: any, isBack: boolean?, isArmed: boolean?, isJump: boolean?)
	if isJump then
		velocity += Vector3.new(0, JUMP, 0)
	end
	local told, sharpest, sharpAt, sharpPart = {}, 0, 0, ""
	local into, low, slide, planted, air = 0, math.huge, 0, 0, 0
	local before, speeds = parts(), {}
	for frame = 1, math.round(seconds / DT) do
		local flat = Vector3.new(velocity.X, 0, velocity.Z)
		flat += (wanted - flat) * math.min(1, DT / 0.1)
		velocity = Vector3.new(
			flat.X,
			velocity.Y - (if position.Y > 3 * SCALE or velocity.Y > 0 then GRAVITY * DT else 0),
			flat.Z
		)
		for _, cue in step(isBack == true, isArmed == true) do
			table.insert(told, string.format("%.2f %s", frame * DT, cue))
		end
		local now = parts()
		for name, frameNow in now do
			-- A hand's or a foot's end, where a snap shows.
			local tip = if string.find(name, "Leg") or string.find(name, "Arm")
				then Vector3.new(0, -SCALE, 0)
				else Vector3.zero
			local speed = frameNow * tip - before[name] * tip
			local was = speeds[name]
			if was and (speed - was).Magnitude > sharpest then
				sharpest, sharpAt, sharpPart = (speed - was).Magnitude, frame * DT, name
			end
			speeds[name] = speed
		end
		for index, name in { "RightLeg", "LeftLeg" } do
			local foot = body.Feet[index]
			low = math.min(low, lowest(now[name]))
			-- The leg's top up past the torso's bottom, along the leg.
			local side = if index == 1 then 1 else -1
			local hip = now.Torso * Vector3.new(side * 0.5 * SCALE, -SCALE, 0)
			local top = now[name] * Vector3.new(0, SCALE, 0)
			into = math.max(into, (top - hip):Dot(now[name].UpVector) / SCALE)
			if foot.Height == 0 and wanted.Magnitude > 0 and frame > 30 and velocity.Y == 0 then
				local moved = (now[name] * Vector3.new(0, -SCALE, 0)).Z - (before[name] * Vector3.new(0, -SCALE, 0)).Z
				slide += math.abs(moved + velocity.Z * DT)
				planted += 1
			end
		end
		air = math.max(air, body.Air)
		before = now
	end
	print(
		string.format(
			"%-16s sharpest %.2f (%s at %.2f) | foot slides %.2f a frame | leg into torso %.2f | lowest foot %.2f | air %.2f",
			label,
			sharpest,
			sharpPart,
			sharpAt,
			slide / math.max(planted, 1),
			into,
			low,
			air
		)
	)
	print("    " .. table.concat(told, ", "))
end

beat("stand", 1, Vector3.zero)
beat("run", 3, Vector3.new(0, 0, -RUN))
-- One cycle of it, read as legs.py reads one.
print(
	"   phase | drop ahead lean roll twist nod | R swing along ahead sole low | L swing along ahead sole low | arms R L"
)
for index = 0, 15 do
	while math.abs((body.Phase - index / 16 + 0.5) % 1 - 0.5) > 0.013 do
		step(false, false)
	end
	local now = parts()
	local torso = now.Torso
	local words = {}
	for side = 1, 2 do
		local leg = now[if side == 1 then "RightLeg" else "LeftLeg"]
		local foot = body.Feet[side]
		local sign = if side == 1 then 1 else -1
		local off = leg * Vector3.new(0, SCALE, 0) - torso * Vector3.new(sign * 0.5 * SCALE, -SCALE, 0)
		table.insert(
			words,
			string.format(
				"%5.0f %5.2f %5.2f %5.2f %5.2f",
				math.deg(foot.Swing),
				off:Dot(leg.UpVector) / SCALE,
				off:Dot(torso.LookVector) / SCALE,
				-(leg * Vector3.new(0, -SCALE, 0)).Z / SCALE,
				lowest(leg) / SCALE
			)
		)
	end
	local up, look = torso.UpVector, torso.LookVector
	print(
		string.format(
			"    %.2f | %.2f %5.2f %4.0f %4.0f %4.0f %4.0f | %s | %s | %4.0f %4.0f",
			body.Phase,
			torso.Position.Y / SCALE,
			-torso.Position.Z / SCALE,
			math.deg(math.atan2(-up.Z, up.Y)),
			math.deg(math.asin(up.X)),
			math.deg(math.atan2(-look.X, -look.Z)),
			math.deg(body.HeadNod),
			words[1],
			words[2],
			math.deg(math.asin(body.Arms[1].UpVector.Z * -1)),
			math.deg(math.asin(body.Arms[2].UpVector.Z * -1))
		)
	)
end
beat("stop", 1.5, Vector3.zero)
beat("backpedal", 2, Vector3.new(0, 0, RUN), true)
beat("stop", 1, Vector3.zero)
beat("lobby run", 2, Vector3.new(0, 0, -33))
-- Up and down a stair or a slope at the lobby's speed: on the floor all the way, climbing as fast as a jump.
slope = 22
beat("stairs up", 1.5, Vector3.new(0, 0, -33))
slope = -22
beat("stairs down", 1.5, Vector3.new(0, 0, -33))
slope = 0
beat("running jump", 1.4, Vector3.new(0, 0, -RUN), false, false, true)
beat("stop", 1, Vector3.zero)
beat("jump", 1.6, Vector3.zero, false, false, true)
body.PawDue = 0
beat("paw", 2.6, Vector3.zero)
beat("armed run", 2, Vector3.new(0, 0, -RUN), false, true)
