-- Headless check of the dragon's lens (Client/Utils/bodyView) in a cave of boxes, flown, walked and stood in while its player looks on, sweeps
-- round and flicks, at 60, 30 and 20 fps: never in the rock, and casting fewer rays than one whole look a frame (12). After changing how it feels
-- for rock. A second path is another bodyView.luau to be set beside it (an older one: how far the two lenses part).
--   lune run tools/lune/bodyview.luau "$PWD" [other bodyView.luau]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local V3, CF = roblox.Vector3, roblox.CFrame
local AXES = { "x", "y", "z" }
-- A part this narrow is seen through, not kept clear of (bodyView's VEIL_WIDE).
local SEEN_THROUGH = 13

local boxes: { any } = {}
local function box(x: number, y: number, z: number, wide: number, tall: number, deep: number)
	table.insert(boxes, {
		Size = V3.new(wide, tall, deep),
		CFrame = CF.new(x, y, z),
		LocalTransparencyModifier = 0,
		Low = vector.create(x - wide / 2, y - tall / 2, z - deep / 2),
		High = vector.create(x + wide / 2, y + tall / 2, z + deep / 2),
	})
end
box(0, -5, 0, 400, 10, 400)
box(0, 45, 0, 400, 10, 400)
box(-50, 20, 0, 10, 40, 400)
box(50, 20, 0, 10, 40, 400)
box(0, 20, -110, 120, 40, 10)
box(0, 20, 110, 120, 40, 10)
for z = -90, 90, 36 do
	box(-40, 20, z, 14, 40, 14)
	box(40, 20, z + 18, 16, 40, 14)
end
box(8, 20, -30, 15, 40, 15)
box(-12, 8, 30, 4, 16, 4)

local rays = 0
local function cast(origin: any, way: any): (any, number)
	rays += 1
	local from: any, along: any = vector.create(origin.X, origin.Y, origin.Z), vector.create(way.X, way.Y, way.Z)
	local best, found = 1, nil
	for _, one in boxes do
		local near, far = 0, best
		for _, axis in AXES do
			local at, by = from[axis], along[axis]
			if math.abs(by) < 1e-9 then
				if at < one.Low[axis] or at > one.High[axis] then far = -1 end
				continue
			end
			local first, last = (one.Low[axis] - at) / by, (one.High[axis] - at) / by
			near, far = math.max(near, math.min(first, last)), math.min(far, math.max(first, last))
		end
		if near > 0 and near <= far and near < best then
			best, found = near, one
		end
	end
	return if found then { Instance = found } else nil, best * way.Magnitude
end
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", cast)

local PATH = "StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/bodyView"
local views = { H.require(PATH) }
if process.args[2] then
	H.Forget()
	H.Replace(PATH, process.args[2])
	views[2] = H.require(PATH)
end

local function chase(value: any, velocity: any, goal: any, frequency: number, dt: number): (any, any)
	local offset, decay = value - goal, math.exp(-frequency * dt)
	local lead = (velocity + offset * frequency) * dt
	return goal + (offset + lead) * decay, (velocity - lead * frequency) * decay
end
local SPRINGS = { Chase = chase, ChaseNumber = chase }

-- How deep `at` is in what the lens may not be in.
local function depthOf(at: any): number
	local deepest = 0
	for _, one in boxes do
		if math.max(one.Size.X, one.Size.Z) <= SEEN_THROUGH then continue end
		local across = math.min(at.X - one.Low.x, one.High.x - at.X, at.Z - one.Low.z, one.High.z - at.Z)
		deepest = math.max(deepest, math.min(across, at.Y - one.Low.y, one.High.y - at.Y))
	end
	return deepest
end

local LOOKS: { [string]: (t: number) -> number } = {
	calm = function(t)
		return math.sin(t * 0.5) * 0.8
	end,
	sweep = function(t)
		return t * 3
	end,
	flick = function(t)
		return (t // 0.8 + math.min((t % 0.8) / 0.12, 1)) * 2.4
	end,
}
local checked, failed = 0, 0
local function play(look: string, fps: number, speed: number)
	local at, dt = V3.new(0, 14, 80), 1 / fps
	local lenses, spent, deepest, apart = {}, { 0, 0 }, 0, 0
	for which, view in views do
		lenses[which] = view.New(at, V3.zero, 12.5, 2.4)
	end
	for frame = 1, fps * 12 do
		local t = frame * dt
		local to = at + V3.new(math.sin(t * 0.7) * 0.5, 0, -math.cos(t * 0.35)) * (speed * dt)
		to = V3.new(math.clamp(to.X, -26, 26), 14, math.clamp(to.Z, -95, 95))
		-- Round the rock in its middle.
		if math.abs(to.X - 8) < 14 and math.abs(to.Z + 30) < 14 then
			to = V3.new(if at.X < 8 then -6 else 22, 14, to.Z)
		end
		local yaw = LOOKS[look](t)
		local body = { At = to, Grown = 1, Velocity = (to - at) / dt, Bank = 0, Heading = yaw * 0.5 }
		at = to
		local first
		for which, view in views do
			local before = rays
			local pitch = -0.2 + 0.25 * math.sin(t * 1.3)
			local lens = view.Step(lenses[which], SPRINGS, dt, body, yaw, pitch, 12.5, 2.4, nil).Position
			spent[which] += rays - before
			if which == 1 then
				first = lens
				deepest = math.max(deepest, depthOf(lens))
			else
				apart += (lens - first).Magnitude
			end
		end
	end
	local frames = fps * 12
	checked += 2
	if deepest > 0 then
		failed += 1
		print(`  FAIL {look}, {fps} fps, {speed} studs a second: {deepest} studs into the rock`)
	end
	if spent[1] / frames > 12 or (look == "calm" and fps == 60 and spent[1] / frames > 5) then
		failed += 1
		print(`  FAIL {look}, {fps} fps, {speed} studs a second: {spent[1] / frames} rays a frame`)
	end
	local beside = if views[2]
		then string.format(" (the other %.1f, %.2f studs apart on the whole)", spent[2] / frames, apart / frames)
		else ""
	print(
		string.format(
			"%-5s %2d fps %2d studs a second: %.1f rays a frame%s",
			look,
			fps,
			speed,
			spent[1] / frames,
			beside
		)
	)
end
for _, fps in { 60, 30, 20 } do
	for _, look in { "calm", "sweep", "flick" } do
		for _, speed in { 48, 18, 0 } do
			play(look, fps, speed)
		end
	end
end

print(`{checked} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
