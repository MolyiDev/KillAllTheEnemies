-- Headless check of the Giant Slime's server kind (AbilityService/Kinds/GiantSlime) on a field of its own: it falls,
-- swallows, digests, grows, bounces off what is too big, squeezes, bursts on time and when pressed again, its slimelings
-- find new prey, and every way it can be cut short lets everything out, calm for as long as after a whole ride. What is held
-- still by foam is a meal and what never walks is none, two slimes never hold one body, and a burst looks round once.
--   lune run tools/lune/giantslime.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local V3 = require("@lune/roblox").Vector3

local failed, checked = 0, 0
local function check(isTrue: any, what: string)
	checked += 1
	if isTrue then return end
	failed += 1
	print("  FAIL " .. what)
end

local told: { [string]: { any } } = {}
local events = {}
for _, name in
	{ "Dropped", "Landed", "Sized", "Swallowed", "Loosed", "Bumped", "Swelling", "Burst", "Hunting", "Ended" }
do
	events[name] = {
		FireAll = function(...)
			told[name] = told[name] or {}
			-- (The kind sends lists it fills again.)
			local args = { ... }
			for index, value in args do
				if type(value) == "table" then args[index] = table.clone(value) end
			end
			table.insert(told[name], args)
		end,
	}
end
H.Stub("ServerScriptService/GlobalServer/NetworkClasses", { Server = { GiantSlime = events }, Client = {} })

local KINDS = "ServerScriptService/GlobalServer/Services/AbilityService"
local Field = H.require(KINDS .. "/Field")
local Empower = H.require(KINDS .. "/Empower")
local Kind = H.require(KINDS .. "/Kinds/GiantSlime")
local Core = H.require("ReplicatedStorage/GlobalShared/Core/GiantSlimeCore")
local ability = H.require("ReplicatedStorage/Data/Abilities/GiantSlime")

local clock, bodies, carried, isUp, wall, roof, shieldedTo = 0, {}, {}, true, nil, nil, 0
local root = { Position = V3.new(0, 3, 0), Anchored = false }
local function add(x, z, health, shape, isBoss, speed)
	local body =
		{ At = vector.create(x, 0, z), Health = health, Aim = shape or vector.create(3, 5, 1), IsBoss = isBoss }
	body.Speed = speed or 12
	body.CalmUntil = 0
	table.insert(bodies, body)
	body.Id = #bodies
	return body
end
local kills, looks = 0, 0
Field.Current = {
	Clock = function()
		return clock
	end,
	QuickSeconds = nil,
	Root = function()
		return if isUp then root else nil
	end,
	FloorY = function()
		return 0
	end,
	Sight = function(_, way)
		local far = way.Magnitude
		if way.Y > far * 0.9 then
			if roof and roof < far then return {}, roof end
			return nil, far
		end
		if wall and math.abs(way.X) > 1e-3 then
			local at = wall / (math.abs(way.X) / far)
			if at < far then return {}, at end
		end
		return nil, far
	end,
	Bodies = function(center, radius, out)
		table.clear(out)
		looks += 1
		for _, body in bodies do
			local dx, dz = body.At.x - center.X, body.At.z - center.Z
			if body.Health > 0 and dx * dx + dz * dz <= radius * radius then table.insert(out, body) end
		end
		return out
	end,
	Feet = function(body)
		return if body.Health > 0 then body.At else nil
	end,
	Shape = function(body)
		return body.Aim
	end,
	Id = function(body)
		return body.Id
	end,
	IsLiving = function(body)
		return body.Health > 0
	end,
	IsBoss = function(body)
		return body.IsBoss == true
	end,
	Speed = function(body)
		return body.Speed
	end,
	IsFixed = function(body)
		return body.IsFixed == true
	end,
	Damage = function(_, list, damage)
		for _, body in list do
			body.Hits = (body.Hits or 0) + 1
			local was = body.Health
			body.Health -= damage
			if was > 0 and body.Health <= 0 then
				kills += 1
			end
		end
	end,
	Toss = function() end,
	Push = function(list, way, studs)
		assert(way.X == way.X, "a push that is no number")
		assert(not list[1].IsBoss, "a boss shoved")
		local flat = way.Unit * studs
		list[1].At += vector.create(flat.X, 0, flat.Z)
	end,
	-- (As the match's: the last word is the one kept.)
	Calm = function(body, seconds)
		body.CalmUntil = clock + seconds
	end,
	Carry = function(body, to)
		carried[body] = to
		if to then body.At = to end
	end,
	Shield = function(_, seconds)
		shieldedTo = math.max(shieldedTo, clock + seconds)
	end,
}

local player = { Name = "One" }
local caster = { Player = player, CharacterEntity = 1, InstanceId = 7, Root = root }
local function reset()
	Kind.Clear()
	clock += 5
	bodies, carried, told, kills = {}, {}, {}, 0
	isUp, wall, roof, root.Anchored, root.Position = true, nil, nil, false, V3.new(0, 3, 0)
end
local function run(seconds: number, each: (() -> ())?)
	for _ = 1, math.round(seconds * 60) do
		clock += 1 / 60
		if each then each() end
		Kind.Step(clock, 1 / 60, 1 / 60)
	end
end
local function count(list)
	return if list then #list else 0
end

-- A whole one, driven through a crowd.
reset()
for x = -30, 30, 3 do
	for z = -4, 80, 3 do
		add(x, z, 60)
	end
end
local boss = add(0, 60, 1e6, vector.create(7, 14, 5), true)
local start = #bodies - 1
Kind.Cast(caster, ability, V3.zero)
check(count(told.Dropped) == 1 and Kind.IsOut(player), "it drops")
check(Empower.Of(player, clock).Kinds.SlimeBall, "Slime Ball is empowered")
run(Core.Tune.FALL_SECONDS + 0.05)
check(count(told.Landed) == 1, "it lands")
check(count(told.Swallowed) >= 1, "what it came down on is in it")
check(Kind.Guard(player, 50) == 0 and shieldedTo > clock, "nothing hurts its caster")
run(ability.Duration + 0.1, function()
	root.Position += V3.new(0, 0, 9 / 60)
end)
local swallowed = told.Sized[#told.Sized][3]
check(swallowed > 60, `it swallows its way ({swallowed})`)
check(told.Sized[#told.Sized][2] > ability.Radius * 1.4, `it grows ({told.Sized[#told.Sized][2]})`)
check(count(told.Swelling) == 1, "it swells at its end")
check(count(told.Bumped) >= 1 and not carried[boss], "it bounces off a boss")
local before = kills
run(Core.Tune.SWELL_SECONDS + Core.Tune.BURST_LEAD + 0.1)
check(count(told.Burst) == 1 and told.Burst[1][5] == Core.Tune.LITTLE_MOST, "it bursts, full of slimelings")
check(kills > before, "the burst kills")
check(next(carried) == nil, "the burst lets everything out")
check(Empower.Of(player, clock) == nil, "the empowering ends with it")
check(Kind.Guard(player, 50) == 50, "its caster can be hurt again")
run(4)
check(not Kind.IsOut(player), "it is over once the slimelings have popped")
print(
	`  {start} bodies, {swallowed} swallowed, {kills} killed, {count(told.Hunting)} hunts told, {count(told.Sized)} sizes told`
)

-- Prey that falls to somebody else.
reset()
for x = 1, 30 do
	add(20 + x, 20, 1e5)
end
Kind.Cast(caster, ability, V3.zero)
run(Core.Tune.FALL_SECONDS + 0.05)
Kind.Recast(caster, ability, V3.zero)
check(count(told.Swelling) == 0, "too soon to burst")
run(Core.Tune.RECAST_AFTER)
Kind.Recast(caster, ability, V3.zero)
Kind.Recast(caster, ability, V3.zero)
check(count(told.Swelling) == 1, "pressed again it swells, once")
run(Core.Tune.SWELL_SECONDS + Core.Tune.BURST_LEAD + 0.3)
for index = 1, 15 do
	bodies[index].Health = 0
end
run(0.05)
check(count(told.Hunting) == 2, "a slimeling whose prey fell hunts another")
isUp = false
run(4)
check(not Kind.IsOut(player), "the slimelings finish without their caster")
local hits = 0
for _, body in bodies do
	hits += body.Hits or 0
end
check(hits >= Core.Tune.LITTLE_LEAST, `every slimeling lands ({hits})`)

-- Nobody there at all.
reset()
Kind.Cast(caster, ability, V3.zero)
run(20)
check(not Kind.IsOut(player) and count(told.Burst) == 1, "alone it bursts and is over")

-- Between walls and under a roof.
reset()
wall = 6
Kind.Cast(caster, ability, V3.zero)
run(4)
check(told.Sized[#told.Sized][2] <= 6 * Core.Tune.SQUEEZE + 0.3, `it squeezes ({told.Sized[#told.Sized][2]})`)
wall, roof = nil, 5.5
run(3)
check(told.Sized[#told.Sized][2] < 8.5, `it lies low under a roof ({told.Sized[#told.Sized][2]})`)
wall, roof = 1, 1
run(3)
check(told.Sized[#told.Sized][2] >= Core.Tune.LEAST - 0.3, "never under its least")

-- Every way out.
for name, cut in
	{
		down = function()
			isUp = false
		end,
		left = function()
			Kind.PlayerLeft(player)
		end,
		run = function()
			Kind.Clear()
		end,
		range = function()
			Kind.Withdraw(player)
		end,
	}
do
	for _, at in { 0.3, 3, ability.Duration + Core.Tune.FALL_SECONDS + 0.4 } do
		reset()
		for x = -6, 6, 2 do
			add(x, 0, 1e5)
		end
		Kind.Cast(caster, ability, V3.zero)
		run(at)
		cut()
		run(0.05)
		check(count(told.Ended) == 1, `{name} at {at}: every client is told`)
		check(next(carried) == nil and not Kind.IsOut(player), `{name} at {at}: everything is let out`)
		check(Empower.Of(player, clock) == nil, `{name} at {at}: the empowering ends`)
	end
end

-- How long the swallowed start nothing once they are out: the same after a whole ride, an early burst and an abort.
local function calmAfter(cut: (() -> ())?): number
	reset()
	local body = add(0, 0, 1e7)
	Kind.Cast(caster, ability, V3.zero)
	run(Core.Tune.FALL_SECONDS + 2)
	if cut then cut() end
	for _ = 1, 60 * 20 do
		if count(told.Hunting) > 0 or count(told.Ended) > 0 then break end
		-- (It never wakes in the belly.)
		check(body.CalmUntil > clock, "one inside starts nothing")
		run(1 / 60)
	end
	return body.CalmUntil - clock
end
local whole = calmAfter()
local early = calmAfter(function()
	Kind.Recast(caster, ability, V3.zero)
end)
local cut = calmAfter(function()
	Kind.PlayerLeft(player)
end)
check(math.abs(whole - 2.4) < 0.1, `calm after a whole ride ({whole})`)
check(math.abs(early - whole) < 0.1, `calm after an early burst ({early})`)
check(math.abs(cut - whole) < 0.1, `calm after an abort ({cut})`)

-- Set in foam (its speed is 0 for now), and what never walks at all.
reset()
local foamed = add(3, 0, 1e5, nil, false, 0)
local crystal = add(-3, 0, 1e5, nil, false, 0)
crystal.IsFixed = true
Kind.Cast(caster, ability, V3.zero)
run(Core.Tune.FALL_SECONDS + 0.5)
check(carried[foamed] ~= nil, "one set in foam is swallowed")
check(carried[crystal] == nil and count(told.Bumped) > 0, "a crystal is not")

-- Two of them over the same bodies.
reset()
for x = -4, 4, 2 do
	add(x, 0, 1e5)
end
local other = { Player = { Name = "Two" }, CharacterEntity = 2, InstanceId = 8, Root = root }
Kind.Cast(caster, ability, V3.zero)
Kind.Cast(other, ability, V3.zero)
run(Core.Tune.FALL_SECONDS + 1)
local holders: { [number]: number } = {}
for _, each in told.Swallowed or {} do
	for _, id in each[2] do
		holders[id] = (holders[id] or 0) + 1
	end
end
local shared = 0
for _, times in holders do
	if times > 1 then
		shared += 1
	end
end
check(next(holders) ~= nil and shared == 0, `two slimes never hold one body ({shared} shared)`)

-- The burst's frame.
reset()
for x = -30, 30, 3 do
	add(x, 12, 1e5)
end
Kind.Cast(caster, ability, V3.zero)
run(Core.Tune.FALL_SECONDS + Core.Tune.RECAST_AFTER + 0.2)
Kind.Recast(caster, ability, V3.zero)
local most = 0
looks = 0
run(Core.Tune.SWELL_SECONDS + Core.Tune.BURST_LEAD + 0.2, function()
	most = math.max(most, looks)
	looks = 0
end)
check(
	count(told.Hunting) == 1 and most <= 2,
	`a burst looks round once for all its slimelings ({most} looks in a frame)`
)

reset()
add(0, 0, 1e5)
Kind.Cast(caster, ability, V3.zero)
run(2)
root.Anchored = true
run(0.05)
check(count(told.Swelling) == 1, "sat in a pod, it bursts")

-- Its rider's client (AbilityController's GiantSlime): the ride drawn as they press, kept only on the server's word, and what
-- it holds unseen put by until it swells.
local newStage = require("./ridestage")
local function press(ping: number)
	local stage = newStage(process.args[1])
	stage.Ping = ping
	local kind = stage.Load("GiantSlime")
	local step = stage.Match()
	stage.Run(0.1, kind, step)
	kind.CastAhead(ability, stage.Root, V3.zero)
	return stage, kind, step
end
do
	local stage, kind, step = press(0.05)
	stage.Run(0.5, kind, step)
	check(stage.Steer.Way ~= nil, "it has its rider from the press")
	stage.Run(1.2, kind, step)
	check(stage.Steer.Way == nil and stage.Local.UltimateUntil == 0, "refused, it lets them go within two seconds")
end
do
	local stage, kind, step = press(0.6)
	stage.Run(2.2, kind, step)
	stage.Tell("Dropped", 7, V3.zero, 0.95, 9, 8)
	stage.Run(3, kind, step)
	check(stage.Steer.Way ~= nil, "a late answer still keeps it")
end
do
	local stage, kind, step = press(0.05)
	stage.Tell("Dropped", 7, V3.zero, 0.95, 9, 8)
	stage.Run(1, kind, step)
	local ids = {}
	for id = 1, 30 do
		ids[id] = id
	end
	stage.Tell("Swallowed", 7, ids)
	stage.Run(1, kind, step)
	local away = 0
	for _, how in stage.Stowed do
		if how == "Away" then
			away += 1
		end
	end
	check(away == 30 - Core.Tune.SEEN_MOST, `all but the seen are put by ({away} of 30)`)
	stage.Tell("Swelling", 7, Core.Tune.SWELL_SECONDS)
	stage.Run(Core.Tune.SWELL_SECONDS * 0.6, kind, step)
	local ready = 0
	for _, how in stage.Stowed do
		if how == "Ready" then
			ready += 1
		end
	end
	check(ready == away, `and ready again well before it bursts ({ready})`)
	stage.Tell("Burst", 7, V3.zero, 20, 30, 14)
	check(next(stage.Stowed) == nil, "and drawn as it does")
end

print(`giantslime: {checked - failed} of {checked}`)
if failed > 0 then process.exit(1) end
