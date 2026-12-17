-- Headless check of the Toad Ride's hop (GlobalClient/Utils/toadHop): a root moved as a Humanoid moves it at 60 fps
-- through a run, a hard turn, a stop, a backpedal, a jump standing, one running and a stair. Prints, for each beat, how far the
-- toad is off its body, how high its back goes, how far a planted toe and hand slide, how far each arm is pulled out
-- of its shoulder, the sharpest change of a channel's speed and the cues. With a path, writes every frame's bones for
-- Assets/models/Abilities/RideToad/check_hop.py. Run from the repo root:
--   lune run tools/lune/toad_hop.luau "$PWD" [out.json] [sit seconds]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local toadHop = H.require("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/toadHop")

local DT = 1 / 60
local GRAVITY = 196.2
local AHEAD, NONE = Vector3.new(0, 0, -1), Vector3.zero
local BEATS = {
	{ Name = "stand", At = 0, Walk = NONE },
	{ Name = "run", At = 5, Walk = AHEAD },
	{ Name = "turn", At = 8, Walk = Vector3.new(1, 0, 0) },
	{ Name = "stop", At = 9.6, Walk = NONE },
	{ Name = "back", At = 11, Walk = Vector3.new(-1, 0, 0), Face = Vector3.new(1, 0, 0) },
	{ Name = "aside", At = 13, Walk = AHEAD, Face = Vector3.new(1, 0, 0) },
	{ Name = "stop 2", At = 15, Walk = NONE },
	{ Name = "jump", At = 16.2, Walk = NONE, Jump = true },
	{ Name = "slow", At = 18, Walk = AHEAD, Speed = 10 },
	{ Name = "lobby", At = 20, Walk = AHEAD, Speed = 33 },
	{ Name = "run jump", At = 22.5, Walk = AHEAD, Jump = true },
	{ Name = "end", At = 25, Walk = NONE },
	-- Down a stair: off the floor for a moment each step, which is no jump (no Jump and no Slam here).
	{ Name = "stairs", At = 26.5, Walk = AHEAD, Stairs = true },
}
local LAST = 28.5

local sit = tonumber(process.args[3])
local toad = toadHop.New(5, sit)
local position, velocity, yaw = Vector3.new(0, 3, 0), NONE, 0
local clock, index = 0, 0
local frames = {}
local last, lastSpeed, lastTips = nil, nil, {}
local row = nil

local function flush()
	if not row then return end
	print(
		string.format(
			"%-9s off %5.2f to %5.2f  back %5.2f to %5.2f  slip toe %.3f hand %.3f  arm out %.2f  leg short %.2f  jolt %5.1f (%d)  %s",
			row.Name,
			row.Off[1],
			row.Off[2],
			row.Back[1],
			row.Back[2],
			row.Toe,
			row.Hand,
			row.Arm,
			row.Leg,
			row.Jolt,
			row.JoltAt,
			table.concat(row.Cues, " ")
		)
	)
end

while clock < LAST do
	local beat = BEATS[index + 1]
	if beat and clock >= beat.At then
		flush()
		index += 1
		row = {
			Name = beat.Name,
			Off = { 9, -9 },
			Back = { 9, -9 },
			Toe = 0,
			Hand = 0,
			Arm = 0,
			Leg = 0,
			Jolt = 0,
			JoltAt = 0,
			Cues = {},
		}
		if beat.Jump then velocity = Vector3.new(velocity.X, 50, velocity.Z) end
	end
	local now = BEATS[index]
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	flat += (now.Walk * (now.Speed or 22) - flat) * math.min(1, DT / 0.1)
	local face = now.Face or now.Walk
	if face ~= NONE then
		local turn = (math.atan2(-face.X, -face.Z) - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw += turn * (1 - math.exp(-14 * DT))
	end
	local wasUp = position.Y > 3.001
	velocity = Vector3.new(flat.X, if wasUp or velocity.Y > 0 then velocity.Y - GRAVITY * DT else 0, flat.Z)
	position += velocity * DT
	if position.Y <= 3 then
		position = Vector3.new(position.X, 3, position.Z)
		velocity = Vector3.new(velocity.X, 0, velocity.Z)
	end
	clock += DT

	local isOnStair = now.Stairs and clock % 0.16 < 0.09
	local fall = if isOnStair then Vector3.new(0, -14, 0) else Vector3.zero
	toadHop.Step(toad, velocity + fall, yaw, position.Y > 3 or isOnStair == true, DT)
	for _, cue in toad.Cues do
		table.insert(row.Cues, string.format("%s@%.2f", cue, clock))
	end
	local world = CFrame.new(position - Vector3.new(0, 3, 0)) * CFrame.Angles(0, yaw, 0) * toad.Frame
	row.Off[1], row.Off[2] = math.min(row.Off[1], toad.Off), math.max(row.Off[2], toad.Off)
	row.Back[1], row.Back[2] = math.min(row.Back[1], toad.Pose[2]), math.max(row.Back[2], toad.Pose[2])
	for _, tag in { "R", "L" } do
		local foot, hand = toad.Frames["Foot" .. tag], toad.Frames["Hand" .. tag]
		for kind, tip in { Toe = foot * Vector3.new(0, -0.3, 1.67), Hand = hand * Vector3.new(0, -0.26, 0) } do
			local here = world * tip
			local was = lastTips[kind .. tag]
			if was and tip.Y < 0.03 and was.Y < 0.03 and position.Y <= 3 and toad.Mode == "Hop" then
				row[kind] =
					math.max(row[kind], (Vector3.new(here.X, 0, here.Z) - Vector3.new(was.X, 0, was.Z)).Magnitude)
			end
			lastTips[kind .. tag] = Vector3.new(here.X, tip.Y, here.Z)
		end
		local side = if tag == "R" then 1 else -1
		local shoulder = toad.Frames.Body * Vector3.new(1.45 * side, 1.1, 0.8)
		row.Arm = math.max(row.Arm, (hand.Position - shoulder).Magnitude - 1.15)
		local hip = toad.Frames.Body * Vector3.new(side, 1.25, -1.5)
		local slot = if tag == "R" then 10 else 14
		local want = Vector3.new(toad.Pose[slot], toad.Pose[slot + 1], toad.Pose[slot + 2])
		row.Leg = math.max(row.Leg, (want - hip).Magnitude - 3.19)
	end
	if last then
		local speeds = {}
		for k, value in toad.Pose do
			speeds[k] = (value - last[k]) / DT
			-- Degrees weigh as a stud an arm's length out.
			local weigh = if k == 4
					or k == 5
					or k == 6
					or k == 13
					or k == 17
					or k == 21
					or k == 25
					or k == 27
				then 1 / 57
				else 1
			if lastSpeed then
				local jolt = math.abs(speeds[k] - lastSpeed[k]) * weigh
				if jolt > row.Jolt then
					row.Jolt, row.JoltAt = jolt, k
				end
			end
		end
		lastSpeed = speeds
	end
	last = table.clone(toad.Pose)
	local bones = {}
	for _, name in toadHop.BONES do
		bones[name] = { toad.Frames[name]:GetComponents() }
	end
	table.insert(
		frames,
		{ t = clock, mode = toad.Mode, u = toad.Time, up = position.Y - 3, beat = now.Name, bones = bones }
	)
end
flush()
if process.args[2] and process.args[2] ~= "" then
	local rest = {}
	local restFrames = {}
	toadHop.Frames(toadHop.REST, nil, restFrames)
	for name, frame in restFrames do
		rest[name] = { frame:GetComponents() }
	end
	fs.writeFile(process.args[2], serde.encode("json", { rest = rest, frames = frames }))
end
