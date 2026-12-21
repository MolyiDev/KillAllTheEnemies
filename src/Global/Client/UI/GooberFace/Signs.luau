--!strict
-- The sign that floats beside GOOBER's face (a "!", a "?", the thinking dots, a coin, a star, a check): sixteen pixel
-- cubes that burst out of the screen into a shape, fly from one shape into the next, live in it, and scatter when it
-- goes. A pure function of the sign's change and the time, with no engine in it: the robot draws the cubes as parts,
-- a portrait as squares, a film from lune, all from this. Units are studs on the robot (PITCH between cubes).
local Signs = {}

export type TCube = {
	X: number,
	Y: number,
	Z: number,
	Scale: number,
	-- A tumble about its own axis in flight (radians; 0 at rest: a quarter turn is the same cube).
	Turn: number,
	Axis: number,
	R: number,
	G: number,
	B: number,
}

-- The whole sign: its sway and spin (radians), its bob and size, and its cubes in its own space (the first Count).
export type TPose = {
	Y: number,
	Yaw: number,
	Roll: number,
	Scale: number,
	Count: number,
	Cubes: { TCube },
}

type TShape = { Rows: { string }, Color: { number } }

local CUBES = 16
local PITCH = 0.34

local CYAN = { 70, 226, 255 }
local RED = { 255, 84, 70 }
local GOLD = { 255, 203, 46 }
local GREEN = { 64, 226, 140 }
local WHITE = { 255, 255, 255 }

local SHAPES: { [string]: TShape } = table.freeze({
	Bang = { Rows = { "##", "##", "##", "##", "..", "##" }, Color = CYAN },
	Alarm = { Rows = { "##", "##", "##", "##", "..", "##" }, Color = RED },
	Question = { Rows = { ".###.", "#...#", "....#", "..##.", "..#..", ".....", "..#.." }, Color = CYAN },
	Dots = { Rows = { "##.##.##", "##.##.##" }, Color = CYAN },
	Coin = { Rows = { ".###.", "#.#.#", "#.#.#", "#.#.#", ".###." }, Color = GOLD },
	Star = { Rows = { "..#..", ".###.", "#####", ".###.", ".#.#." }, Color = GOLD },
	Check = { Rows = { "....#", "...##", "#.##.", "###..", ".#..." }, Color = GREEN },
} :: any)

local Tune = table.freeze({
	-- A cube's flight between shapes, each one STAGGER after the last, overshooting its place by BACK.
	FLIGHT = 0.3,
	STAGGER = 0.016,
	BACK = 1.9,
	-- Its arc: out toward the viewer and up, a share of the way it goes.
	ARC_OUT = 0.55,
	ARC_UP = 0.3,
	-- Landing: it punches PUNCH bigger and cools from white over LAND seconds.
	LAND = 0.16,
	PUNCH = 0.35,
	COOL = 0.28,
	-- Bursting from the screen: born this small.
	BORN = 0.15,
	-- Leaving: thrown out at SCATTER studs a second, falling, shrinking to nothing over GONE seconds.
	SCATTER = 2.6,
	FALL = 6,
	GONE = 0.38,
	-- Living in its shape: a bob and the shapes' own moves.
	BOB = 0.07,
	BOB_SECONDS = 1.5,
})

-- Each shape's sixteen places, top row first, left to right: the cubes it has no place for wait, shrunk, on its last.
local PLACES: { [string]: { { number } } } = {}
for name, shape in SHAPES do
	local rows = shape.Rows
	local points = {}
	for row, line in rows do
		for column = 1, #line do
			if string.sub(line, column, column) ~= "#" then continue end
			table.insert(points, { (column - (#line + 1) / 2) * PITCH, ((#rows + 1) / 2 - row) * PITCH, 1, column })
		end
	end
	local count = #points
	for index = count + 1, CUBES do
		local last = points[count - (index - count - 1) % count]
		table.insert(points, { last[1], last[2], 0, last[4] })
	end
	PLACES[name] = points
end

Signs.CUBES = CUBES
Signs.PITCH = PITCH

local function hash(seed: number, n: number): number
	local x = math.sin(seed * 12.9898 + n * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- Each cube's own throw, the same every time: which way it tumbles and about which axis, how hard it is thrown out
-- and how late, and how far toward the viewer.
type TThrow = { Spin: number, Axis: number, Push: number, Delay: number, Out: number }
local THROWS: { TThrow } = table.create(CUBES)
for index = 1, CUBES do
	THROWS[index] = table.freeze({
		Spin = if hash(9, index) < 0.5 then 1 else -1,
		Axis = 1 + math.floor(hash(11, index) * 3),
		Push = Tune.SCATTER * (0.6 + 0.8 * hash(3, index)),
		Delay = hash(7, index) * 0.08,
		Out = hash(5, index) - 0.3,
	})
end
-- When the last cube of a shape has landed.
local LANDED = (CUBES - 1) * Tune.STAGGER + Tune.FLIGHT

local function backOut(u: number): number
	local s = Tune.BACK
	local v = u - 1
	return 1 + v * v * ((s + 1) * v + s)
end

local function mix(r: number, g: number, b: number, to: { number }, u: number): (number, number, number)
	return r + (to[1] - r) * u, g + (to[2] - g) * u, b + (to[3] - b) * u
end

local function newPose(): TPose
	local cubes = table.create(CUBES)
	for index = 1, CUBES do
		cubes[index] = { X = 0, Y = 0, Z = 0, Scale = 0, Turn = 0, Axis = 1, R = 0, G = 0, B = 0 }
	end
	return { Y = 0, Yaw = 0, Roll = 0, Scale = 1, Count = 0, Cubes = cubes }
end

-- The sign at `now`: `was` (a shape or "") turned into `sign` at `at`, leaving at `untilAt`; a cube born at `from`
-- (where the screen is, in the sign's space). Written into `out` (the caller's, reused every frame) or a new pose;
-- its first `Count` cubes are drawn. nil: nothing to draw.
function Signs.Sample(
	was: string,
	sign: string,
	at: number,
	untilAt: number,
	now: number,
	from: { number },
	out: TPose?
): TPose?
	local shown = sign
	if not SHAPES[shown] then
		-- Put away: the old one scatters from the moment it was.
		if not SHAPES[was] then return nil end
		shown, untilAt = was, at
	end
	local shape = SHAPES[shown]
	local color = shape.Color
	local places = PLACES[shown]
	local pose = out or newPose()
	local cubes = pose.Cubes
	pose.Y = Tune.BOB * math.sin(2 * math.pi * now / Tune.BOB_SECONDS)
	pose.Yaw, pose.Roll, pose.Scale = 0, 0, 1
	local count = 0

	-- Leaving: every cube thrown out from the middle, falling, tumbling and shrinking.
	if now >= untilAt then
		local age = now - untilAt
		for index = 1, CUBES do
			local place, throw = places[index], THROWS[index]
			local t = math.max(0, age - throw.Delay)
			local size = place[3] * math.max(0, 1 - t / Tune.GONE)
			if size <= 0 then continue end
			local x, y = place[1], place[2]
			local length = math.max(0.1, math.sqrt(x * x + y * y))
			local push = throw.Push
			count += 1
			local cube = cubes[count]
			cube.X = x + x / length * push * t
			cube.Y = y + (y / length * push + 1.4) * t - Tune.FALL * t * t
			cube.Z = throw.Out * push * t
			cube.Scale, cube.Turn, cube.Axis = size, t * 9 * throw.Spin, throw.Axis
			cube.R, cube.G, cube.B = color[1], color[2], color[3]
		end
		pose.Count = count
		return if count > 0 then pose else nil
	end

	-- Arriving: from the last shape's places, or born small at the screen.
	local age = now - at
	local old = PLACES[was]
	local oldColor = if old then SHAPES[was].Color else WHITE
	for index = 1, CUBES do
		local place, throw = places[index], THROWS[index]
		local start = if old then old[index] else nil
		local ax, ay, az = from[1], from[2], from[3]
		local fromSize = Tune.BORN
		if start then
			ax, ay, az, fromSize = start[1], start[2], 0, start[3]
		end
		local delay = (index - 1) * Tune.STAGGER
		local u = math.clamp((age - delay) / Tune.FLIGHT, 0, 1)
		local landed = age - delay - Tune.FLIGHT
		local size = fromSize + (place[3] - fromSize) * math.min(1, u * 1.4)
		if landed >= 0 and landed < Tune.LAND then
			size *= 1 + Tune.PUNCH * (1 - landed / Tune.LAND)
		end
		if size <= 0.01 then continue end
		local e = backOut(u)
		local dx, dy, dz = place[1] - ax, place[2] - ay, -az
		local arc = math.sin(math.pi * u) * math.min(1.5, math.sqrt(dx * dx + dy * dy + dz * dz))
		local hot = if landed < 0 then 0.35 else math.max(0, 1 - landed / Tune.COOL)
		local r, g, b = mix(oldColor[1], oldColor[2], oldColor[3], color, u)
		count += 1
		local cube = cubes[count]
		cube.X = ax + dx * e
		cube.Y = ay + dy * e + Tune.ARC_UP * arc
		cube.Z = az + dz * e + Tune.ARC_OUT * arc
		cube.Scale, cube.Turn, cube.Axis = size, (1 - u) * math.pi / 2 * throw.Spin, throw.Axis
		cube.R, cube.G, cube.B = mix(r, g, b, WHITE, hot * 0.85)
	end
	pose.Count = count

	-- Living in its shape.
	if shown == "Bang" or shown == "Alarm" then
		if age < 0.45 then pose.Roll = 0.16 * math.sin(age * 55) * (1 - age / 0.45) end
		pose.Scale = 1 + 0.05 * math.sin(now * 7)
		-- The alarm jolts and flashes on every beat.
		local beat = now % 0.5
		if shown == "Alarm" and beat < 0.12 then
			pose.Roll += 0.07 * math.sin(beat * 120)
		end
		if shown == "Alarm" and beat < 0.16 then
			for index = 1, count do
				local cube = cubes[index]
				cube.R, cube.G, cube.B = mix(cube.R, cube.G, cube.B, WHITE, 0.45)
			end
		end
	elseif shown == "Question" then
		pose.Roll = 0.16 * math.sin(now * 3.2)
	elseif shown == "Dots" then
		-- Each dot (two cubes wide, a gap after it) bounces in its turn.
		for index = 1, count do
			local cube = cubes[index]
			local dot = (cube.X / PITCH + 3.5) // 3
			cube.Y += 0.2 * math.max(0, math.sin(now * 7 - dot * 1.1))
		end
	elseif shown == "Coin" then
		pose.Yaw = age * 5
	elseif shown == "Star" then
		pose.Scale = 1 + 0.08 * math.sin(now * 5)
		pose.Yaw = 0.35 * math.sin(now * 1.8)
		local twinkle = math.floor(now * 9)
		for index = 1, count do
			if hash(twinkle, index) > 0.82 then
				local cube = cubes[index]
				cube.R, cube.G, cube.B = 255, 255, 235
			end
		end
	elseif shown == "Check" then
		-- One bounce once the last cube is in.
		local t = age - LANDED
		if t >= 0 and t < 0.2 then pose.Scale = 1 + 0.12 * math.sin(t / 0.2 * math.pi) end
	end

	return pose
end

return Signs
