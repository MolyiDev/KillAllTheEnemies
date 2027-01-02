--[[
	The Slime's two abilities on the server (the real Kinds/SlimeBall, Kinds/BouncePad and Falls) over a field of bodies that
	fly and land as the match's do: how many balls there are and who each goes for, what a crowd and one monster take, a
	body gone under a ball, nobody there; who the pad throws, how often, who a landing hurts, a boss, no floor, more bodies
	than one throw takes, one refused for a moment, and that nothing is left behind by a caster who died, left or walked off
	the range, or by a new run. And that what a Giant Slime (the real kind) holds is nobody else's.

		lune run tools/lune/slime.luau "$PWD" [seed]
]]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local Vector3 = (roblox :: any).Vector3
H.Seed = tonumber(process.args[2]) or 7

local failed = 0
local function check(isRight: boolean, words: string)
	print((if isRight then "ok    " else "WRONG ") .. words)
	if not isRight then
		failed += 1
	end
end

local now = 0
local owner = { Name = "Owner" }
local told: { { Name: string, At: number, Args: { any } } } = {}
local function event(name: string)
	return {
		FireAll = function(...)
			table.insert(told, { Name = name, At = now, Args = { ... } })
		end,
	}
end
H.Stub("ServerScriptService/GlobalServer/NetworkClasses", {
	Server = {
		SlimeBall = { Thrown = event("Thrown"), Landed = event("Landed"), Turned = event("Turned"), Sat = event("Sat") },
		GiantSlime = setmetatable({}, {
			__index = function(_, name)
				return event("Giant" .. name)
			end,
		}),
		BouncePad = {
			Thrown = event("PadThrown"),
			Given = event("Given"),
			Flung = event("Flung"),
			Gone = event("Gone"),
		},
	},
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterFeet", function(root)
	return vector.create(root.Position.X, 0, root.Position.Z)
end)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function()
	return 1
end)
H.Stub("ReplicatedStorage/GlobalShared/Core/AbilitiesCore", {
	ClampAim = function(_, aim)
		return aim
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/ECS/Worlds/World", {
	get = function()
		return {}
	end,
})

local Field = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Field")
local Empower = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Empower")
local SlimeBall = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Kinds/SlimeBall")
local BouncePad = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Kinds/BouncePad")
local GiantSlime = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Kinds/GiantSlime")
local Falls = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Falls")
local ball = H.require("ReplicatedStorage/Data/Abilities/SlimeBall")
local pad = H.require("ReplicatedStorage/Data/Abilities/BouncePad")
local giant = H.require("ReplicatedStorage/Data/Abilities/GiantSlime")

-- ============================== The field ==============================

type TBody = {
	At: Vector3,
	Health: number,
	IsBoss: boolean,
	Half: number,
	Fly: any?,
	Walk: Vector3?,
	Took: number,
	Falls: number,
	BusyUntil: number,
}
local bodies: { [number]: TBody } = {}
local blows = 0
local slowed = 0
local edge = math.huge
local function add(id: number, at: Vector3, health: number, isBoss: boolean?)
	bodies[id] = {
		At = at,
		Health = health,
		IsBoss = isBoss == true,
		Half = if isBoss then 6 else 1,
		Took = 0,
		Falls = 0,
		BusyUntil = 0,
	}
end
local function kill(id: number)
	SlimeBall.BodyRemoving(id)
	BouncePad.BodyRemoving(id)
	GiantSlime.BodyRemoving(id)
	bodies[id] = nil
end
local function vec(v: any): vector
	return vector.create(v.X, v.Y, v.Z)
end
local function flat(a: Vector3, b: Vector3): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end
Field.Current = {
	Clock = function()
		return now
	end,
	FloorY = function()
		return 0
	end,
	Landing = function(feet, target)
		return if math.abs(target.X) > edge or math.abs(target.Z) > edge
			then feet
			else vector.create(target.X, 0, target.Z)
	end,
	Sight = function(_, offset)
		return nil, offset.Magnitude
	end,
	Bodies = function(center, radius, out)
		table.clear(out)
		for id, body in bodies do
			if flat(body.At, center) <= radius then table.insert(out, id) end
		end
		table.sort(out)
		return out
	end,
	Bosses = function(out)
		table.clear(out)
		for id, body in bodies do
			if body.IsBoss then table.insert(out, id) end
		end
		return out
	end,
	Feet = function(id)
		return if bodies[id] then vec(bodies[id].At) else nil
	end,
	Shape = function(id)
		local body = bodies[id]
		return if body then vector.create(2.5, if body.IsBoss then 18 else 5, body.Half) else nil
	end,
	Id = function(id)
		return if bodies[id] then id else nil
	end,
	IsLiving = function(id)
		return bodies[id] ~= nil and bodies[id].Health > 0
	end,
	IsBoss = function(id)
		return bodies[id] ~= nil and bodies[id].IsBoss
	end,
	Damage = function(_, list, damage)
		blows += 1
		for _, id in table.clone(list) do
			local body = bodies[id]
			if not body then continue end
			body.Took += damage
			body.Health -= damage
			if body.Health <= 0 then kill(id) end
		end
	end,
	IsFixed = function()
		return false
	end,
	IsGrounded = function(id)
		return bodies[id] ~= nil and bodies[id].IsBoss
	end,
	Speed = function()
		return 12
	end,
	Root = function()
		return { Position = Vector3.new(0, 3, 0), Anchored = false }
	end,
	Shield = function() end,
	Calm = function() end,
	Toss = function() end,
	Carry = function(id, to)
		if to and bodies[id] then
			assert(not bodies[id].Fly, "one in the air carried")
			bodies[id].At = Vector3.new(to.x, to.y, to.z)
		end
	end,
	Push = function() end,
	Slow = function()
		slowed += 1
	end,
	Reach = function(from, way, longest)
		local length = 0
		while length + 1 <= longest and math.abs(from.x + way.X * (length + 1)) <= edge do
			length += 1
		end
		return length
	end,
	Fling = function(id, to, height, seconds, onDown)
		local body = bodies[id]
		if not body or body.IsBoss or body.Fly or now < body.BusyUntil then return false end
		assert(height > 0 and height < 60, `a height of {height}`)
		body.Fly = { To = to, DownAt = now + seconds, OnDown = onDown }
		return true
	end,
}
local caster = {
	Player = owner,
	CharacterEntity = 1,
	InstanceId = 9,
	Root = { Position = Vector3.new(0, 3, 0), CFrame = { LookVector = Vector3.new(0, 0, -1) } },
}

local function step(dt: number)
	now += dt
	local down = {}
	for id, body in bodies do
		local fly = body.Fly
		if fly and now >= fly.DownAt then
			body.At = Vector3.new(fly.To.x, fly.To.y, fly.To.z)
			body.Fly = nil
			body.Falls += 1
			table.insert(down, fly.OnDown)
		elseif body.Walk and not fly then
			body.At += body.Walk * dt
		end
	end
	for _, onDown in down do
		onDown()
	end
	SlimeBall.Step(now, dt, dt)
	BouncePad.Step(now, dt, dt)
	GiantSlime.Step(now, dt, dt)
end
local function run(seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		step(1 / 60)
	end
end
local function reset()
	SlimeBall.Clear()
	BouncePad.Clear()
	GiantSlime.Clear()
	table.clear(bodies)
	table.clear(told)
	blows, slowed, edge = 0, 0, math.huge
end
local function count(name: string, where: ((any) -> boolean)?): number
	local found = 0
	for _, each in told do
		if each.Name == name and (not where or where(each.Args)) then
			found += 1
		end
	end
	return found
end
local function grid(from: number, columns: number, rows: number, gap: number, health: number, ahead: number)
	for index = 0, columns * rows - 1 do
		local x = (index % columns - (columns - 1) / 2) * gap
		add(from + index, Vector3.new(x, 0, -ahead - (index // columns) * gap), health)
	end
end
local function tookOf(): (number, number)
	local total, hit = 0, 0
	for _, body in bodies do
		total += body.Took
		if body.Took > 0 then
			hit += 1
		end
	end
	return total, hit
end

-- ============================== The ball ==============================

print("== Slime Ball")
reset()
grid(1, 8, 6, 5, 1e6, 18)
SlimeBall.Cast(caster, ball, Vector3.new(0, 2, -20))
local seconds = 0
local isShared = false
while SlimeBall.IsBusy(owner) and seconds < 10 do
	step(1 / 60)
	seconds += 1 / 60
end
for _, each in told do
	if each.Name ~= "Landed" then continue end
	local halves = each.Args[5]
	if #halves == 2 and halves[1].Body == halves[2].Body then isShared = true end
end
local total, hit = tookOf()
check(count("Landed") == 15, `a crowd: 1 + 2 + 4 + 8 landings ({count("Landed")})`)
check(count("Landed", function(args)
	return args[4]
end) == 15, "every one of them on a body")
check(not isShared, "no two halves on one body with others free")
print(
	`      {hit} bodies hit, {total / ball.Damage} times its damage in all, {math.floor(seconds * 100) / 100} s from the press to the last pop`
)
do
	local most, busy = 0, {}
	for _, each in told do
		if each.Name == "Landed" then
			for _, half in each.Args[5] do
				busy[half.Id] = { From = each.At, To = each.At + half.Seconds, Body = half.Body }
			end
		end
	end
	for id, one in busy do
		for other, two in busy do
			if id < other and one.Body == two.Body and one.From < two.To and two.From < one.To then
				most += 1
			end
		end
	end
	check(most == 0, `never two on their way to one body at once ({most})`)
end

do
	local pops = {}
	for _, each in told do
		if each.Name == "Landed" and #each.Args[5] == 0 then table.insert(pops, each.At) end
	end
	table.sort(pops)
	local least = math.huge
	for index = 2, #pops do
		least = math.min(least, pops[index] - pops[index - 1])
	end
	local over = pops[#pops] - pops[1]
	check(
		#pops == 8 and over < 0.45 and least > 0.02,
		`the last eight pop one by one ({math.floor(over * 1000)} ms, {math.floor(least * 1000)} ms apart at least)`
	)
end

reset()
grid(1, 9, 7, 5, 1e6, 18)
Empower.Set(owner, { Since = now, Until = now + 60, Size = 1.4, Cooldown = 1, Reach = 9, Kinds = { SlimeBall = true } })
SlimeBall.Cast(caster, ball, Vector3.new(0, 2, -25))
local pair = {}
for _, each in told do
	if each.Name == "Thrown" then table.insert(pair, each.Args) end
end
check(
	#pair == 2 and pair[1][3] ~= pair[2][3] and pair[1][3] > 0 and pair[2][3] > 0,
	"out of a giant: two at once, each at a body of its own"
)
check(pair[1][7] == 1.4 and math.abs(pair[1][6] - ball.Radius * 1.4) < 1e-6, "bigger, and their splats wider")
seconds = 0
while SlimeBall.IsBusy(owner) and seconds < 10 do
	step(1 / 60)
	seconds += 1 / 60
end
do
	local shared, live = 0, {}
	for _, each in told do
		if each.Name == "Landed" then
			for _, half in each.Args[5] do
				for _, other in live do
					if other.Body == half.Body and other.To > each.At and other.Id ~= half.Id then
						shared += 1
					end
				end
				table.insert(live, { Id = half.Id, Body = half.Body, To = each.At + half.Seconds })
			end
		end
	end
	check(
		count("Landed") == 30 and shared == 0,
		`thirty landings, never two of the pair on their way to one body ({count("Landed")}, {shared})`
	)
end
reset()
add(1, Vector3.new(0, 0, -20), 1e6)
SlimeBall.Cast(caster, ball, Vector3.new(0, 2, -20))
run(8)
check(
	count("Thrown") == 2 and bodies[1].Took > 0 and not SlimeBall.IsBusy(owner),
	"one monster alone: the second goes beside it, and all come down on it in the end"
)
Empower.Set(owner, nil)

reset()
add(1, Vector3.new(0, 0, -20), 1e6)
SlimeBall.Cast(caster, ball, Vector3.new(0, 2, -20))
run(6)
check(
	count("Landed") == 15 and count("Sat") == 0,
	`one monster alone: they all come down on it again ({count("Landed")})`
)
print(`      it takes {bodies[1].Took / ball.Damage} times its damage`)

reset()
SlimeBall.Cast(caster, ball, Vector3.new(0, 0, -20))
run(1.2)
check(count("Landed") == 1 and count("Sat") == 2, "nobody there: it splits on the floor, and the halves sit")
add(5, Vector3.new(4, 0, -22), 1e6)
run(0.3)
check(count("Turned") >= 1, "and jump at one that comes")
run(8)
check(not SlimeBall.IsBusy(owner), "all gone in the end")

reset()
add(1, Vector3.new(0, 0, -30), 1e6)
add(2, Vector3.new(6, 0, -30), 1e6)
SlimeBall.Cast(caster, ball, Vector3.new(0, 2, -30))
run(0.2)
kill(1)
run(0.05)
check(count("Turned", function(args)
	return args[2] == 2
end) == 1, "its monster gone in the air: it turns to the other")
run(6)
check(bodies[2].Took > 0 and not SlimeBall.IsBusy(owner), "and hits it")

reset()
grid(1, 6, 5, 5, 40, 18)
SlimeBall.Cast(caster, ball, Vector3.new(0, 2, -20))
run(8)
local left = 0
for _ in bodies do
	left += 1
end
check(not SlimeBall.IsBusy(owner), `weak ones die as it goes ({30 - left} of 30), nothing left over`)

reset()
grid(1, 6, 5, 5, 1e6, 18)
SlimeBall.Cast(caster, ball, Vector3.new(0, 2, -20))
run(0.7)
SlimeBall.PlayerLeft(owner)
local before = blows
run(3)
check(blows == before and not SlimeBall.IsBusy(owner), "its thrower gone: nothing more is hit")

-- ============================== The pad ==============================

print("== Bounce Pad")
reset()
grid(1, 7, 7, 4, 1e6, 18)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(1)
local first
for _, each in told do
	if each.Name == "Flung" then first = first or each end
end
check(
	first ~= nil and #first.Args[3] > 8,
	`it throws everybody on it as it lands ({if first then #first.Args[3] else 0})`
)
run(12)
local flights, most = 0, 0
for _, body in bodies do
	flights += body.Falls
	most = math.max(most, body.Falls)
end
total, hit = tookOf()
check(count("Gone") == 1 and not BouncePad.IsBusy(owner), "gone after its time")
check(
	count("Flung", function(args)
		return args[2] == 2
	end) > 0,
	`some land back on it and go up again (a third time {count("Flung", function(args)
		return args[2] == 3
	end)}x, a fourth {count("Flung", function(args)
		return args[2] > 3
	end)}x)`
)
print(
	`      {hit} of 49 hurt, {flights} flights, {math.floor(total / pad.Damage)} times its damage in all, {slowed} got up`
)

reset()
add(1, Vector3.new(0, 0, -30), 1e6, true)
grid(10, 5, 4, 4, 1e6, 20)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(12)
check(bodies[1].Falls == 0, "a boss does not fly")
print(`      the boss takes {math.floor(bodies[1].Took / pad.Damage * 10) / 10} times its damage, with 20 round it`)

reset()
grid(1, 7, 7, 3, 1e6, 21)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(1)
do
	local before_, near = 0, 0
	for _, each in told do
		if each.Name ~= "Flung" then continue end
		for _, one in each.Args[3] do
			near += 1
			local x, z = one.To.X, one.To.Z + 30
			if z > pad.Radius and math.abs(math.atan2(x, z)) < 0.6 then
				before_ += 1
			end
		end
	end
	check(near > 8 and before_ == 0, `nobody is thrown down in front of its face ({before_} of {near})`)
end

reset()
add(1, Vector3.new(0, 0, -30), 1e6)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -20))
run(1)
check(count("Flung", function(args)
	return #args[3] > 0
end) == 0, "nobody under it: nobody thrown")
bodies[1].Walk = Vector3.new(0, 0, 10)
run(1.2)
check(bodies[1].Fly ~= nil or bodies[1].Falls > 0, "one who walks onto it is")

reset()
add(1, Vector3.new(0, 0, -30), 1e6, true)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(12)
check(
	math.abs(bodies[1].Took - pad.Damage * 0.35) < 0.1,
	`and takes the slap once ({bodies[1].Took / pad.Damage} times its damage)`
)

reset()
grid(1, 8, 7, 1.4, 1e6, 26)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(12)
do
	local flown, on = 0, 0
	for _, body in bodies do
		on += 1
		if body.Falls > 0 then
			flown += 1
		end
	end
	check(on == 56 and flown == on, `more than one throw takes: every one of them flies in the end ({flown} of {on})`)
end

reset()
add(1, Vector3.new(0, 0, -30), 1e6)
bodies[1].BusyUntil = now + 1.5
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(1.4)
check(bodies[1].Falls == 0 and not bodies[1].Fly, "one still climbing out of the floor does not fly")
run(3)
check(bodies[1].Falls > 0, "and does once it is out")

reset()
grid(1, 5, 5, 4, 1e6, 22)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(0.9)
if BouncePad.Withdraw then BouncePad.Withdraw(owner) end
before = blows
run(4)
check(count("Gone") == 1 and blows == before, "its thrower walked off the range: it goes, and nobody else is hit")

-- ============================== In a belly ==============================

print("== What a Giant Slime holds")
local rider = { Player = { Name = "Rider" }, CharacterEntity = 2, InstanceId = 10, Root = caster.Root }
local function isIn(id: number): boolean
	return flat(bodies[id].At, Vector3.zero) < 6
end
reset()
grid(1, 3, 3, 2, 1e7, -2)
GiantSlime.Cast(rider, giant, Vector3.zero)
run(1.5)
check(count("GiantSwallowed") == 1 and #told[#told].Args > 0, "nine monsters in it")
add(50, Vector3.new(14, 0, 0), 1e7)
SlimeBall.Cast(caster, ball, Vector3.new(2, 2, 0))
local wrong = 0
run(5)
for _, each in told do
	local body = if each.Name == "Thrown" then each.Args[3] elseif each.Name == "Turned" then each.Args[2] else 0
	if body > 0 and body ~= 50 then
		wrong += 1
	end
	if each.Name ~= "Landed" then continue end
	for _, half in each.Args[5] do
		if half.Body > 0 and half.Body ~= 50 then
			wrong += 1
		end
	end
end
check(count("Landed") == 15 and wrong == 0, `a Slime Ball goes for the one outside alone ({wrong} went for one inside)`)

reset()
add(1, Vector3.new(0, 0, -7), 1e7)
add(50, Vector3.new(8, 0, 25), 1e7)
GiantSlime.Cast(rider, giant, Vector3.zero)
run(0.9)
SlimeBall.Cast(
	{
		Player = owner,
		CharacterEntity = 1,
		InstanceId = 9,
		Root = { Position = Vector3.new(0, 3, 40), CFrame = caster.Root.CFrame },
	},
	ball,
	Vector3.new(0, 2, -7)
)
run(0.15)
check(count("Turned", function(args)
	return args[2] == 50
end) == 1, "a ball whose monster is swallowed under it turns to another")

reset()
grid(1, 3, 3, 2, 1e7, -2)
GiantSlime.Cast(rider, giant, Vector3.zero)
run(1.2)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, 0))
run(3)
check(count("Flung", function(args)
	return #args[3] > 0
end) == 0 and isIn(1), "a Bounce Pad throws nobody out of it")

reset()
grid(1, 4, 4, 2.5, 1e7, -4)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, 0))
run(0.8)
check(count("Flung") > 0, "a crowd in the air over it")
GiantSlime.Cast(rider, giant, Vector3.zero)
-- (The field fails the check by itself: one in the air carried.)
run(1.3)
local inAir = 0
for id, body in bodies do
	if body.Fly and isIn(id) then
		inAir += 1
	end
end
check(count("GiantLanded") == 1, `it comes down among them and takes none out of the air ({inAir} up)`)
run(12)
check(not GiantSlime.IsOut(rider.Player), "and is over in the end")

reset()
edge = 40
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -300))
check(told[1].Args[3].Z > -41, "over no floor it comes down on the nearest")
edge = math.huge

reset()
grid(1, 5, 5, 4, 1e6, 22)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(0.9)
BouncePad.Clear()
before = blows
run(4)
check(blows == before and not Falls.IsUp(1), "a new run: who is in the air lands on nothing")

reset()
grid(1, 5, 5, 4, 60, 22)
BouncePad.Cast(caster, pad, Vector3.new(0, 0, -30))
run(12)
left = 0
for _ in bodies do
	left += 1
end
check(not BouncePad.IsBusy(owner), `weak ones: {25 - left} of 25 dead, nothing left over`)

if failed > 0 then
	print(`{failed} wrong`)
	process.exit(1)
end
print("all right")
