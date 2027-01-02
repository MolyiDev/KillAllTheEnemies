-- The lobby's walk speed (Lobby/Client/Utils/bodyWalk): an ability's pace and a held body laid on it in every order, 0 among
-- them. And how fast an ability runs the body, in a match (TimeController) and in the lobby: at its own speed however the
-- body stood as it was pressed (caught in a web, wading through one, in slow motion, held by a screen).
--   lune run tools/lune/bodywalk.luau "$PWD"
local process = require("@lune/process")
local newStage = require("./ridestage")
local lobby = newStage(process.args[1])
local walk = lobby.Load("bodyWalk")
local failed, checks = 0, 0
local body = { WalkSpeed = 33 }
local function is(want: number, what: string)
	checks += 1
	if body.WalkSpeed == want then return end
	failed += 1
	print("FAIL", what, "is", body.WalkSpeed, "not", want)
end
walk.SetBody(body)
is(33, "at rest")
walk.SetPace(1)
checks += 1
if lobby.Steer.Walk ~= 33 then
	failed += 1
	print("FAIL what an ability reckons with is", lobby.Steer.Walk, "not 33")
end
walk.SetPace(0)
is(0, "a dragon before its first step")
walk.SetPace(2)
is(66, "and as it goes")
walk.SetPace(1)
is(33, "and after it")
walk.SetPace(0)
walk.SetPace(1)
is(33, "a pace of 0 let go")
walk.Hold(true)
is(0, "held")
walk.SetPace(2)
is(0, "held, an ability starting")
walk.Hold(false)
is(66, "let go in an ability")
walk.Hold(true)
walk.SetPace(1)
walk.Hold(false)
is(33, "an ability over while held")
body.WalkSpeed = 40
walk.SetPace(0)
walk.SetPace(1)
is(40, "another walk of the server's kept")
local seed = 7
local function roll(most: number): number
	seed = (seed * 48271) % 2147483647
	return seed % most
end
local pace, isHeld = 1, false
for _ = 1, 20000 do
	if roll(3) == 0 then
		isHeld = roll(2) == 0
		walk.Hold(isHeld)
	else
		pace = roll(5) / 2
		walk.SetPace(pace)
	end
	is(if isHeld then 0 else 40 * pace, "a random order")
end

-- Each ride, pressed in every state, and what the body walks at once it is let go: `most`, the fastest it ever should.
local RIDES = {
	GiantSlime = { Ability = { Duration = 8, Speed = 27, Radius = 9 }, Most = 27 * 1.2, Least = 27 * 0.55, From = 1.2 },
	MidnightRide = { Ability = { Duration = 8, Speed = 34 }, Most = 34.1, Least = 33.9, From = 1.5 },
	BullRush = { Ability = { Duration = 3, Speed = 60, Radius = 4 }, Most = 60.1, Least = 30, From = 0.6 },
	Frenzy = {
		Ability = { Duration = 8, FlightSeconds = 2.5, Radius = 8, Range = 60, Size = 1.4 },
		Most = 60,
		Least = 10,
		From = 0.6,
	},
}
local function ride(name: string, place: string, state: string)
	local stage = newStage(process.args[1])
	local kind = stage.Load(name)
	local case = RIDES[name]
	local step, held
	if place == "match" then
		step = stage.Match()
	else
		stage.Body.WalkSpeed = 33
		step, held = stage.Lobby()
	end
	local time = stage.Load("TimeCore")
	-- A body that goes where it is run, for a leap that is aimed.
	local function move()
		local way = stage.Steer.Way
		if not way or way.Magnitude < 1e-3 then return end
		stage.Root.Position += way * stage.Body.WalkSpeed / 60
		stage.Root.AssemblyLinearVelocity = way * stage.Body.WalkSpeed
	end
	stage.Run(0.2, kind, step)
	if state == "web" then stage.Tell("Webbed", 0.4) end
	stage.InWeb = state == "wading"
	if state == "slow" then time.TimeScale = 0.2 end
	if state == "held" then held.Hold(true) end
	stage.Run(0.1, kind, step)
	kind.CastAhead(case.Ability, stage.Root, stage.V3.new(0, 0, -50))
	if name == "GiantSlime" then stage.Tell("Dropped", 7, stage.V3.zero, 0.95, 9, 8) end
	stage.Run(0.3, kind, step, move)
	if held then held.Hold(false) end
	stage.InWeb, time.TimeScale = false, 1
	stage.Run(case.From - 0.3, kind, step, move)
	local least, most = math.huge, 0
	stage.Run(1, kind, step, function()
		least, most = math.min(least, stage.Body.WalkSpeed), math.max(most, stage.Body.WalkSpeed)
		move()
	end)
	checks += 1
	if most <= case.Most and least >= case.Least then return end
	failed += 1
	print(`FAIL {name} pressed {state} in the {place} runs at {least} to {most} studs a second`)
end
for name in RIDES do
	for _, state in { "free", "web", "wading", "slow" } do
		ride(name, "match", state)
	end
	ride(name, "lobby", "free")
	ride(name, "lobby", "held")
end
print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
