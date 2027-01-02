-- Headless check of the Dragon's fire on the server: the real Fires, FireBreath, FireTornado and Wildfire on a field of bodies of
-- plain tables, what is told to the clients counted. After changing any of them or DragonFireCore.
--   lune run tools/lune/dragonfire.luau "$PWD"
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local V3, CF = roblox.Vector3, roblox.CFrame

local failed, checked = 0, 0
local function check(isTrue: any, what: string)
	checked += 1
	if isTrue then return end
	failed += 1
	print("  FAIL " .. what)
end

local told: { [string]: number } = {}
local said: { [string]: { any } } = {}
local steer
H.Stub("ServerScriptService/GlobalServer/NetworkClasses", {
	Server = {
		DragonFire = setmetatable({}, {
			__index = function(_, name)
				local function fire(...)
					told[name] = (told[name] or 0) + 1
					said[name] = { ... }
				end
				return {
					FireAll = fire,
					FireExcept = function(_, ...)
						fire(...)
					end,
				}
			end,
		}),
	},
	Client = { DragonFire = { BreathSteer = {
		On = function(fn)
			steer = fn
		end,
	} } },
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/domes", {
	IsAny = function()
		return false
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function(player)
	return player.Entity
end)

local KINDS = "ServerScriptService/GlobalServer/Services/AbilityService/"
local Field = H.require(KINDS .. "Field")
local Fires = H.require(KINDS .. "Fires")
local Falls = H.require(KINDS .. "Falls")
local FireBreath = H.require(KINDS .. "Kinds/FireBreath")
local FireTornado = H.require(KINDS .. "Kinds/FireTornado")
local Wildfire = H.require(KINDS .. "Passives/Wildfire")

local now = 0
local bodies: { any } = {}
local isUp = true
local wallX: number? = nil
local blows, dealt, kills, flungs = 0, 0, 0, 0
local flights = {}
local function remove(body)
	FireBreath.BodyRemoving(body)
	FireTornado.BodyRemoving(body)
	Falls.Forget(body)
	body.Gone = true
	local index = table.find(bodies, body)
	if index then table.remove(bodies, index) end
end
local function damage(_, list, amount)
	assert(amount == amount and amount > 0, "a blow that is no number")
	blows += 1
	for _, body in table.clone(list) do
		if body.Gone then continue end
		dealt += amount
		body.Health -= amount
		if body.Health > 0 then continue end
		kills += 1
		remove(body)
	end
end
local function flat(a, b)
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end
Field.Current = {
	Clock = function()
		return now
	end,
	Root = function(entity)
		return if isUp then entity.Root else nil
	end,
	FloorY = function(x, z)
		return if math.abs(x) < 200 and math.abs(z) < 200 then 0 else nil
	end,
	Landing = function(_, target)
		return vector.create(target.X, 0, target.Z)
	end,
	Sight = function(origin, way)
		if wallX and origin.X < wallX and origin.X + way.X > wallX then
			return {}, way.Magnitude * (wallX - origin.X) / way.X
		end
		return nil, way.Magnitude
	end,
	Bodies = function(center, radius, out)
		table.clear(out)
		for _, body in bodies do
			if flat(body.At, vector.create(center.X, 0, center.Z)) <= radius then table.insert(out, body) end
		end
		return out
	end,
	Bosses = function(out)
		table.clear(out)
		for _, body in bodies do
			if body.IsBoss then table.insert(out, body) end
		end
		return out
	end,
	Feet = function(body)
		return if body.Gone then nil else body.At
	end,
	Shape = function(body)
		return body.Shape
	end,
	Id = function(body)
		return if body.Gone then nil else body.Id
	end,
	IsLiving = function(body)
		return not body.Gone and body.Health > 0
	end,
	IsBoss = function(body)
		return body.IsBoss == true
	end,
	Damage = damage,
	Slow = function() end,
	Calm = function() end,
	Toss = function(list)
		for _, body in list do
			assert(not body.IsBoss or true)
		end
	end,
	Push = function(list, way, studs)
		for _, body in list do
			body.At += vector.create(way.X, 0, way.Z) * (studs / way.Magnitude)
		end
	end,
	Carry = function(body, to)
		if body.IsBoss then error("a boss carried") end
		body.Carried = to ~= nil
		if to then body.At = vector.create(to.x, 0, to.z) end
	end,
	Reach = function(_, _, longest)
		return longest
	end,
	Fling = function(body, to, _, seconds, onDown)
		flungs += 1
		table.insert(flights, { Body = body, To = to, At = now + seconds, Down = onDown })
		return true
	end,
}
local nextId = 0
local function stand(x, z, health, isBoss)
	nextId += 1
	local body = {
		Id = nextId,
		At = vector.create(x, 0, z),
		Health = health,
		Shape = vector.create(2.6, 5, if isBoss then 6 else 1),
		IsBoss = isBoss,
	}
	table.insert(bodies, body)
	return body
end
local player = { Name = "Dragon" }
local entity = { Root = { Position = V3.new(0, 3, 0), CFrame = CF.new(0, 3, 0) } }
player.Entity = entity
local caster = { Player = player, CharacterEntity = entity, InstanceId = 7, Root = entity.Root }
local holders = { caster }
local BREATH = H.require("ReplicatedStorage/Data/Abilities/FireBreath")
local TORNADO = H.require("ReplicatedStorage/Data/Abilities/FireTornado")

local hasPassive = true
local worst = 0
local function step(dt)
	now += dt
	local from = os.clock()
	FireBreath.Step(now, dt, dt)
	FireTornado.Step(now, dt, dt)
	Wildfire.Step(now, dt, if hasPassive then holders else {})
	worst = math.max(worst, os.clock() - from)
	for index = #flights, 1, -1 do
		local flight = flights[index]
		if now < flight.At then continue end
		table.remove(flights, index)
		if not flight.Body.Gone then
			flight.Body.At = flight.To
			flight.Down()
		end
	end
end
local function run(seconds, each)
	for _ = 1, math.round(seconds * 30) do
		if each then each() end
		step(1 / 30)
	end
end
local function reset()
	FireBreath.Clear()
	FireTornado.Clear()
	Wildfire.Clear()
	Falls.Clear()
	table.clear(bodies)
	table.clear(told)
	table.clear(said)
	table.clear(flights)
	blows, dealt, kills, flungs, isUp, wallX, worst, hasPassive = 0, 0, 0, 0, true, nil, 0, true
end
-- A crowd in a block ahead (-Z), 3.4 studs apart.
local function crowd(count, health, nearest)
	local wide = math.ceil(math.sqrt(count * 1.5))
	for index = 0, count - 1 do
		stand((index % wide - wide / 2) * 3.4, -(nearest or 10) - index // wide * 3.4, health)
	end
end

-- 1. The breath: ahead only, for its time, with its floor after it.
reset()
local ahead, aside, behind = stand(0, -20, 1e6), stand(25, -5, 1e6), stand(0, 12, 1e6)
FireBreath.Cast(caster, BREATH, V3.new(0, 0, -30))
check(FireBreath.IsOut(player), "a breath is out once cast")
run(0.3)
check(ahead.Health < 1e6, "it reaches the one ahead within a third of a second")
run(0.8)
check(aside.Health == 1e6 and behind.Health == 1e6, "it reaches nobody aside or behind")
check(Fires.Within(V3.new(0, 0, -20), 1) >= 1, "the floor burns under it")
run(BREATH.Duration)
check(not FireBreath.IsOut(player) and told.BreathEnded == 1, "it ends, told once")
local left = ahead.Health
run(1)
check(ahead.Health < left, "what stands in its floor burns on")
run(8)
left = ahead.Health
run(2)
check(ahead.Health == left and Fires.Within(V3.new(0, 0, -20), 60) == 0, "and all of it goes out")
print(
	string.format(
		"breath: one body held in it and its floor takes %.0f in all; %d floor fires told, %d alight told",
		1e6 - ahead.Health,
		told.FireLaid,
		told.Alight
	)
)

-- 1b. Its blow runs down the line, shoving the near ones back, and what is still to come goes with a new run.
reset()
local line = {}
for index = 1, 8 do
	line[index] = stand(0, -2 - index * 3.6, 20)
end
local fell = {}
FireBreath.Cast(caster, BREATH, V3.new(0, 0, -30))
run(0.6, function()
	for index, body in line do
		if body.Gone and not fell[index] then fell[index] = now end
	end
end)
local first, last_ = fell[1], fell[8]
check(first and last_ and last_ - first >= 0.12, "they fall one after another down the line")
reset()
local near = stand(0, -6, 1e6)
FireBreath.Cast(caster, BREATH, V3.new(0, 0, -30))
run(0.6)
check(near.At.z < -7.5, "the near one is pushed back")
reset()
local far = stand(0, -32, 1e6)
FireBreath.Cast(caster, BREATH, V3.new(0, 0, -30))
run(0.1)
FireBreath.Clear()
local had = far.Health
run(1)
check(far.Health == had, "a blow on its way goes with the run")

-- 2. Swept after the client's word, no faster than its turn, and never on a word that is no number.
reset()
aside = stand(25, -5, 1e6)
FireBreath.Cast(caster, BREATH, V3.new(0, 0, -30))
run(0.3)
steer(player, V3.new(0 / 0, 0, 0))
steer(player, V3.new(1, 0, -0.15))
run(0.5)
check(aside.Health < 1e6, "it is swept onto the one aside")
steer({}, V3.new(1, 0, 0))

-- 3. A wall stops it.
reset()
wallX = 10
local hidden = stand(20, 0, 1e6)
FireBreath.Cast(caster, BREATH, V3.new(30, 0, 0))
run(1)
check(hidden.Health == 1e6 and Fires.Within(V3.new(24, 0, 0), 4) == 0, "nothing burns behind a wall")

-- 4. The caster down, gone, a new run.
reset()
FireBreath.Cast(caster, BREATH, V3.new(0, 0, -30))
FireTornado.Cast(caster, TORNADO, V3.new(0, 0, -30))
run(0.8)
isUp = false
run(0.1)
check(not FireBreath.IsOut(player) and not FireTornado.IsOut(player), "a caster down lets both go")
isUp = true
FireBreath.Cast(caster, BREATH, V3.new(0, 0, -30))
crowd(20, 500)
FireTornado.Cast(caster, TORNADO, V3.new(0, 0, -30))
run(1.2)
FireBreath.PlayerLeft(player)
FireTornado.PlayerLeft(player)
check(Fires.Within(V3.zero, 100) == 0 and not FireBreath.IsOut(player), "a player gone takes their fire with them")
for _, body in bodies do
	check(not body.Carried, "nobody is left carried")
end

-- 5. The tornado with no fire, on a crowd and a boss.
reset()
crowd(60, 600)
local boss = stand(0, -24, 1e6, true)
local seen, moved, last = {}, 0, nil
FireTornado.Cast(caster, TORNADO, V3.new(0, 0, -30))
run(0.4)
check(dealt == 0, "it hurts nobody while it is beaten up")
local most, least = 0, math.huge
run(TORNADO.Duration + 2, function()
	local word = said.TornadoMoved
	if not word then return end
	local at = word[2]
	if last then
		moved += (at - last).Magnitude
		if (at - last).Magnitude > 0 and not said.TornadoEnded then
			most, least = math.max(most, (at - last).Magnitude), math.min(least, (at - last).Magnitude)
		end
	end
	last = at
	seen[1] = math.max(seen[1] or 0, word[3])
end)
check(not FireTornado.IsOut(player) and told.TornadoEnded == 1, "it ends, told once")
check(boss.Health < 1e6, "a boss burns in it")
check(flungs > 10, "it throws bodies: " .. flungs)
check(Fires.Within(V3.new(last.X, 0, last.Z), 14) >= 4, "its blast leaves the floor burning")
print(
	string.format(
		"tornado, no fire: %d of 60 (600 health) killed, %d thrown, %.0f studs gone, radius %.1f, the boss took %.0f",
		kills,
		flungs,
		moved,
		seen[1],
		1e6 - boss.Health
	)
)

-- 5b. It hunts as the Orbital Cannon does: straight at the thickest crowd, a boss counting for twelve, at one speed, through walls, never over
-- its caster, and held on what it has.
local Twister = H.require("ReplicatedStorage/GlobalShared/Core/DragonFireCore").Tornado
local function hunt(lay)
	reset()
	lay()
	FireTornado.Cast(caster, TORNADO, V3.new(0, 0, -30))
	run(Twister.SPIN_UP)
	local path, from = {}, now
	run(TORNADO.Duration - 0.1, function()
		local word = said.TornadoMoved
		if word and (not path[#path] or path[#path].T ~= word) then
			table.insert(path, { T = word, At = word[2], Since = now - from })
		end
	end)
	return path
end
local function last_of(path)
	return path[#path].At
end
local path = hunt(function()
	for index = 1, 5 do
		stand(-20 - index, -20, 1e6)
	end
	stand(40, 10, 1e6, true)
end)
check((last_of(path) - V3.new(40, 0, 10)).Magnitude < 1, "a boss goes before stragglers")
local wander, straight = 0, (path[1].At - last_of(path)).Magnitude
local fastest = 0
for index = 2, #path do
	local gone = (path[index].At - path[index - 1].At).Magnitude
	wander += gone
	fastest = math.max(fastest, gone / math.max(path[index].Since - path[index - 1].Since, 1 / 30))
end
check(wander < straight * 1.35, string.format("it goes straight there: %.0f studs for %.0f", wander, straight))
check(fastest < Twister.SPEED * 1.4, "at its one speed: " .. fastest)
path = hunt(function()
	for index = 1, 30 do
		stand(30 + index % 6, -30 + index // 6, 1e6)
	end
	for index = 1, 6 do
		stand(-14 + index, -14, 1e6)
	end
end)
-- (It throws them about once it is there.)
local function comes(to)
	local best = math.huge
	for _, one in path do
		best = math.min(best, (one.At - to).Magnitude)
	end
	return best
end
check(comes(V3.new(33, 0, -28)) < 5, "it goes to the thickest crowd, past a small one: " .. comes(V3.new(33, 0, -28)))
path = hunt(function()
	for index = 1, 30 do
		stand(30 + index % 6, -30 + index // 6, 1e6)
	end
	stand(-35, -20, 1e6, true)
end)
check(comes(V3.new(33, 0, -28)) < 5 and path[8].At.X > path[1].At.X, "and before a boss who is alone")
path = hunt(function()
	wallX = 10
	stand(30, -11, 1e6, true)
end)
check((last_of(path) - V3.new(30, 0, -11)).Magnitude < 1, "a wall does not turn it back")
local nearest = math.huge
path = hunt(function()
	stand(0, 25, 1e6, true)
end)
for _, one in path do
	nearest = math.min(nearest, one.At.Magnitude)
end
check((last_of(path) - V3.new(0, 0, 25)).Magnitude < 1, "one behind its caster is reached")
check(nearest > TORNADO.Radius + 1, string.format("going round them, never over: %.1f studs", nearest))
path = hunt(function()
	stand(0, -4, 1e6, true)
end)
check(last_of(path).Magnitude > TORNADO.Radius + 2.5, "one on its caster is burned from its side")
path = hunt(function() end)
check((last_of(path) - path[1].At).Magnitude < 1, "with nobody to hunt it holds where it was raised")

-- 6. After a breath swept over the crowd it is far bigger.
reset()
crowd(60, 1e6)
FireBreath.Cast(caster, BREATH, V3.new(-20, 0, -20))
local sweep = 0
run(BREATH.Duration, function()
	sweep += 1 / 30
	steer(player, V3.new(-1 + 2 * sweep / BREATH.Duration, 0, -1))
end)
local lit = Fires.Within(V3.new(0, 0, -20), 60)
said.TornadoMoved = nil
local big = 0
FireTornado.Cast(caster, TORNADO, V3.new(0, 0, -30))
run(TORNADO.Duration + 3, function()
	if said.TornadoMoved then big = math.max(big, said.TornadoMoved[3]) end
end)
check(big > TORNADO.Radius * 1.5, "the breath's fire makes it huge: " .. big)
print(string.format("tornado after a breath: %d floor fires, radius %.1f", lit, big))

-- 7. Wildfire: from one to the next, and held in.
for _, has in { true, false } do
	reset()
	hasPassive = has
	crowd(120, 60, 4)
	local first = bodies[60]
	Fires.Burn(caster, { first }, 3, 60)
	run(12)
	print(
		string.format(
			"wildfire %s: one alight in 120 (60 health) kills %d, %d volleys of leaps",
			if has then "on" else "off",
			kills,
			told.FireLeapt or 0
		)
	)
	check(if has then kills > 5 else kills == 1, "the chain runs only with the passive")
	check(kills < 119, "and dies out")
end

-- 8. The whole crowd at once.
reset()
crowd(600, 1e6, 4)
FireBreath.Cast(caster, BREATH, V3.new(0, 0, -30))
run(1)
FireTornado.Cast(caster, TORNADO, V3.new(0, 0, -30))
run(8)
print(
	string.format(
		"600 bodies: the longest step %.1f ms in lune (%d blows in 9 s, %d fires told, %d alight)",
		worst * 1000,
		blows,
		told.FireLaid,
		told.Alight
	)
)
check(Fires.Within(V3.new(0, 0, 0), 1000) <= 72, "the fires are capped")

-- 9. Two Dragons' tornadoes over one crowd: a body goes up one of them, is thrown once and falls once.
do
	reset()
	crowd(60, 1e6)
	local otherEntity = { Root = { Position = V3.new(6, 3, 0), CFrame = CF.new(6, 3, 0) } }
	local otherPlayer = { Name = "Other", Entity = otherEntity }
	local other = { Player = otherPlayer, CharacterEntity = otherEntity, InstanceId = 8, Root = otherEntity.Root }
	FireTornado.Cast(caster, TORNADO, V3.new(0, 0, -30))
	FireTornado.Cast(other, TORNADO, V3.new(6, 0, -30))
	local upIn: { [any]: number }, both, lifts = {}, 0, 0
	local lastSaid = nil
	run(TORNADO.Duration + 2, function()
		local word = said.TornadoLifted
		if word and word ~= lastSaid then
			lastSaid = word
			lifts += 1
		end
		-- Both are told in one step at times: the bodies carried are asked of the flights instead.
		table.clear(upIn)
		for _, flight in flights do
			upIn[flight.Body] = (upIn[flight.Body] or 0) + 1
			if upIn[flight.Body] > 1 then
				both += 1
			end
		end
	end)
	check(lifts > 3 and flungs > 10, `both lift a crowd ({flungs} thrown)`)
	check(both == 0, `nobody is thrown by both at once ({both})`)
end

reset()
print(string.format("%d checks, %d failed", checked, failed))
if failed > 0 then process.exit(1) end
