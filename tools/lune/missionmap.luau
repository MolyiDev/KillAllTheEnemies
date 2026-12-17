-- The mission map's maths (MissionMapController/Turn) on the missions' own places: run after changing Turn or a mission's
-- At (TMission). lune run tools/lune/missionmap.luau "$PWD"
--   - picked, each place comes to rest facing the lens, near the globe's middle, within 2.5 s and with no snap
--   - no two badges ever stand closer than ROOM, less what a push still easing leaves
--   - a globe thrown any way comes to rest on a place, and a frame with no time in it leaves no NaN
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ROOT = process.args[1] or process.cwd
local PATH = `{ROOT}/src/Lobby/Client/Controllers/MissionMapController/Turn.luau`
local Turn = luau.load(fs.readFile(PATH), {
	debugName = "Turn",
	environment = { CFrame = roblox.CFrame, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3 },
})()

local checks, failed = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print("  FAIL", what)
end

local names, places = {}, {}
for _, file in fs.readDir(`{ROOT}/src/Global/Data/Missions`) do
	local text = fs.readFile(`{ROOT}/src/Global/Data/Missions/{file}`)
	local yaw, pitch = string.match(text, "At = { Yaw = ([%-%d%.]+), Pitch = ([%-%d%.]+) }")
	table.insert(names, (string.gsub(file, "%.luau$", "")))
	table.insert(places, Turn.Place(tonumber(yaw) :: number, tonumber(pitch) :: number))
end

local DT = 1 / 60
local Tune = Turn.Tune
local function isReal(view): boolean
	for _, pin in view.Pins do
		if pin.Badge.X ~= pin.Badge.X or pin.Badge.Y ~= pin.Badge.Y then return false end
	end
	return view.Offset.X == view.Offset.X
end
-- How near two badges stand.
local function nearest(view): number
	local near = math.huge
	for i, a in view.Pins do
		for j = 1, i - 1 do
			near = math.min(near, (a.Badge - view.Pins[j].Badge).Magnitude)
		end
	end
	return near
end

for from = 1, #places do
	for to = 1, #places do
		if from == to then continue end
		local state = Turn.New(places, from)
		local view = Turn.View(state, places, 1, 0, 1080, 0)
		Turn.Pick(state, to)
		local still, jump = nil, 0
		for frame = 1, 240 do
			Turn.Step(state, places, DT)
			local last = view
			view = Turn.View(state, places, 1, 0, 1080, DT)
			for index, pin in view.Pins do
				jump = math.max(jump, (pin.Badge - last.Pins[index].Badge).Magnitude)
			end
			if not still and Turn.IsStill(state, places) then still = frame * DT end
		end
		local place = view.Pins[to].Place
		local off = (place - Tune.MIDDLE).Magnitude
		check(still ~= nil and still <= 2.5, `{names[from]} to {names[to]}: not at rest in 2.5 s`)
		check(
			view.Pins[to].Hidden < 0.01 and off < Tune.DISC * 0.4,
			`{names[to]} rests {math.round(off)} px off the middle`
		)
		check(nearest(view) > Tune.ROOM * 0.9, `{names[to]} at rest: two badges {math.round(nearest(view))} px apart`)
		check(jump < 70, `{names[from]} to {names[to]}: a badge moved {math.round(jump)} px in a frame`)
		print(
			`{names[from]} -> {names[to]}: still at {still and string.format("%.2f", still) or "-"} s, {math.round(off)} px off the middle, badges {math.round(
				nearest(view)
			)} px apart, biggest step {math.round(jump)} px`
		)
	end
end

for _, throw in { -2400, -900, 900, 2400 } do
	local state = Turn.New(places, 1)
	Turn.Grab(state)
	for _ = 1, 12 do
		Turn.Drag(state, throw * DT, 40 * DT, DT)
	end
	Turn.Drag(state, 0, 0, 0)
	Turn.Release(state)
	state.Goal = Turn.Nearest(state, places)
	for _ = 1, 420 do
		Turn.Step(state, places, DT)
	end
	check(Turn.IsStill(state, places), `thrown at {throw} px a second: still moving after 7 s`)
end

local state = Turn.New(places, 1)
Turn.Step(state, places, 0)
check(isReal(Turn.View(state, places, 1, 0, 1080, 0)), "a frame with no time in it")
check(isReal(Turn.View(state, places, 0, 1.5, 1900, DT)), "all the way in, on a tall window")
print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
