-- The tricks of the bosses' other versions' pieces (EquipmentTricksService/Tricks: CrystalPull, the Crystal Heart's,
-- and Hatch, the Egg Sac's), run whole on a stand-in field of bodies: when each goes off, who it strikes and how often,
-- that neither runs over its limits however many die at once, and what each is worth a kill beside the pieces it is
-- worn instead of. Run after changing either or TricksCore's:
--     lune run tools/lune/versiontricks.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])

local ROOT = process.args[1]
local Vector3 = roblox.Vector3
local TricksCore = H.require("ReplicatedStorage/GlobalShared/Core/TricksCore")
local FIRED = TricksCore.FIRED

local failed = 0
local function check(what: string, isTrue: boolean)
	if isTrue then return end
	failed += 1
	print(`FAILED: {what}`)
end

local fired, strikes, struckBy = {}, {}, {}
-- Bodies by name: { At, Health (in seconds of the gun) }.
local bodies = {}
local now = 0
local wearer = { Player = { Name = "Wearer" }, Root = { Position = Vector3.new(0, 3, 0) } }
local trick
local isStanding = true

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
local function hurt(name, damage, kind)
	local body = bodies[name]
	body.Health -= damage
	struckBy[name] = (struckBy[name] or 0) + 1
	table.insert(strikes, { Name = name, Damage = damage, Kind = kind, At = now })
	if body.Health <= 0 then trick.Killed(wearer, body.At, true, now) end
end
local field = {
	Standing = function()
		if isStanding then return 1, {}, 1 end
		return nil
	end,
	CanAct = function()
		return true
	end,
	GunDamage = function()
		return 1
	end,
	Sight = function(origin)
		return { Position = Vector3.new(origin.X, 0, origin.Z) }
	end,
	Nearest = function(center, radius, except)
		local best, found = radius, nil
		for name, body in bodies do
			if body.Health <= 0 or (except and except[name]) then continue end
			local away = flat(body.At - center).Magnitude - 1
			if away <= best then
				best, found = away, name
			end
		end
		if not found then return nil end
		return found, bodies[found].At, vector.create(2.6, 5, 1)
	end,
	FeetOf = function(name)
		local body = bodies[name]
		return if body and body.Health > 0 then body.At else nil
	end,
	IdOf = function(name)
		return name
	end,
	StrikeOne = function(_, name, damage)
		if bodies[name].Health > 0 then hurt(name, damage, "One") end
	end,
	StrikeAlong = function(_, from, to, reach, damage, struck)
		local way = flat(to - from)
		local long = way:Dot(way)
		for name, body in bodies do
			if body.Health <= 0 or struck[name] then continue end
			local share = if long > 0 then math.clamp(flat(body.At - from):Dot(way) / long, 0, 1) else 0
			if (flat(body.At - from) - way * share).Magnitude > reach + 1 then continue end
			struck[name] = true
			hurt(name, damage, "Along")
		end
	end,
}
local Shared = {
	Field = field,
	Fire = function(_, what, at, _, body)
		table.insert(fired, { What = what, At = at, Body = body, When = now })
	end,
	Strike = function(_, center, radius, seconds)
		for name, body in bodies do
			if body.Health > 0 and flat(body.At - center).Magnitude <= radius + 1.5 then
				hurt(name, seconds, "Burst")
			end
		end
	end,
}

local function load(name: string)
	local source = fs.readFile(`{ROOT}/src/Global/Server/Services/EquipmentTricksService/Tricks/{name}.luau`)
	source = string.gsub(source, 'local ReplicatedStorage = game:GetService%("ReplicatedStorage"%)\n', "")
	source = string.gsub(source, "local TricksCore = require%b()", "local TricksCore = TRICKS_CORE")
	source = string.gsub(source, "local Shared = require%b()", "local Shared = SHARED")
	source = string.gsub(source, "local Types = require%b()\n", "")
	source = string.gsub(source, "Types%.%w+", "any")
	return luau.load(luau.compile(source), {
		debugName = name,
		environment = { TRICKS_CORE = TricksCore, SHARED = Shared, Vector3 = Vector3 },
		injectGlobals = true,
	})()
end

local function clear()
	table.clear(fired)
	table.clear(strikes)
	table.clear(struckBy)
end
local function count(what: number, upTo: number?): number
	local found = 0
	for _, each in fired do
		if each.What >= what and each.What <= (upTo or what) then
			found += 1
		end
	end
	return found
end
local function run(seconds: number, each: ((number) -> ())?)
	for _ = 1, math.round(seconds * 60) do
		now += 1 / 60
		if each then each(now) end
		trick.Step(wearer, now)
	end
end
local function kill(times: number, at, isOwn: boolean?)
	for index = 1, times do
		trick.Killed(wearer, at(index), isOwn ~= false, now)
	end
end
local function ring(out: number)
	return function(index: number)
		return Vector3.new(math.cos(index * 2.4) * out, 0, math.sin(index * 2.4) * out)
	end
end

-- ============================== The Crystal Heart ==============================
local PULL = TricksCore.TRICKS.CrystalPull
trick = load("CrystalPull")
trick.Begin(wearer, now)
kill(30, ring(10), false)
kill(1, ring(10))
run(1)
check("a teammate's kills leave none, nor one short", count(FIRED.CrystalStood) == 0)
kill(1, ring(10))
run(0.1)
check("one crystal for two kills", count(FIRED.CrystalStood) == 1)
kill(PULL.KILLS * (PULL.MOST - 2), ring(12))
run(1)
check("no pull one short", count(FIRED.CrystalStood) == PULL.MOST - 1 and count(FIRED.CrystalPull) == 0)

clear()
for index = 1, 24 do
	bodies[index] = { At = ring(3 + index % 8)(index), Health = 1.4 }
end
bodies.Boss = { At = Vector3.new(5, 0, 0), Health = 1000 }
bodies.Far = { At = Vector3.new(60, 0, 0), Health = 1 }
kill(PULL.KILLS, ring(14))
run(PULL.WINDUP - 0.05)
check(
	"pulled with the last one up, nothing struck while they shake loose",
	count(FIRED.CrystalPull) == 1 and #strikes == 0
)
run(PULL.STAGGER * PULL.MOST + PULL.FLY_MOST + 0.1)
local most = 0
for _, times in struckBy do
	most = math.max(most, times)
end
check("a body takes one blow a pull, the boss too", most == 1 and struckBy.Boss == 1)
check("nothing out of their way is struck", struckBy.Far == nil)
print(`a pull from 12 studs: {#strikes} bodies struck of 25 within 11`)
check("it goes through the crowd", #strikes >= 15)
check("told empty once home", fired[#fired].What == FIRED.CrystalFill and fired[#fired].At.X == 0)

clear()
kill(200, ring(8))
run(PULL.REST - 0.6)
check("a nuke in its rest leaves none", count(FIRED.CrystalStood) == 0)
run(1)
kill(200, ring(8))
run(0.5)
check(
	"a nuke past it leaves no more than a pull's",
	count(FIRED.CrystalStood) == PULL.MOST and count(FIRED.CrystalPull) == 1
)
run(PULL.REST + 2)

clear()
kill(PULL.KILLS * 4, ring(10))
run(0.2)
wearer.Root.Position = Vector3.new(80, 3, 0)
run(1)
check("those left behind sink", count(FIRED.CrystalSank) == 4)
clear()
kill(4, function(index)
	return Vector3.new(80 + index * 3, 0, 4)
end)
run(0.2)
check("and come up at a kill each", count(FIRED.CrystalStood) == 4)
trick.End(wearer)
trick.Begin(wearer, now)
clear()
kill(4, ring(3))
run(0.2)
check("a life lost keeps their count", count(FIRED.CrystalStood) == 4)
clear()
kill(PULL.KILLS * 3, function(index)
	return Vector3.new(80 + 120 * math.cos(index), 0, 120 * math.sin(index))
end)
run(1)
check(
	"a sniper's kills stand by them, none left behind",
	count(FIRED.CrystalStood) == 3 and count(FIRED.CrystalSank) == 0
)
trick.Forget(wearer.Player)
trick.Begin(wearer, now)
wearer.Root.Position = Vector3.new(0, 3, 0)
clear()
trick.Force(wearer, now)
run(PULL.WINDUP + PULL.STAGGER * PULL.MOST + PULL.FLY_MOST + 0.1)
check("the console's pulls at once", count(FIRED.CrystalPull) == 1)

-- ============================== The Egg Sac ==============================
local HATCH = TricksCore.TRICKS.Hatch
trick = load("Hatch")
table.clear(bodies)
clear()
trick.Begin(wearer, now)
kill(HATCH.KILLS, ring(5))
run(3)
check("it waits for a monster", count(FIRED.SacHatch) == 0)
for index = 1, 12 do
	bodies[index] = { At = ring(6 + index)(index), Health = 0.5 }
end
bodies.Boss = { At = Vector3.new(12, 0, 0), Health = 1000 }
-- It looks for one a few times a second.
run(0.35)
check("it hatches with one near", count(FIRED.SacHatch) == 1)
local born = now
run(HATCH.WINDUP + HATCH.EGG_EVERY * HATCH.COUNT)
local hunted, twice = {}, false
for _, each in fired do
	if each.What >= FIRED.HatchlingRuns and each.What < FIRED.HatchlingStays then
		if hunted[each.Body] then twice = true end
		hunted[each.Body] = true
	end
end
check("each at a body of its own", count(FIRED.HatchlingRuns, FIRED.HatchlingRuns + 3) >= HATCH.COUNT and not twice)
run(HATCH.LIFE - 1)
kill(500, ring(5))
check("nothing fills it while they live", count(FIRED.SacHatch) == 1)
run(3)
check("each bursts once", count(FIRED.HatchlingPops, FIRED.HatchlingPops + 3) == HATCH.COUNT)
local bitten, bursts = 0, 0
for _, each in strikes do
	if each.Kind == "One" then
		bitten += each.Damage
	else
		bursts += each.Damage
	end
end
print(
	string.format(
		"a brood: %.1f s of the gun bitten, %.1f s burst, %.1f s after it hatched",
		bitten,
		bursts,
		now - born
	)
)
run(3)
check("and none is left", count(FIRED.SacHatch) == 1 and #strikes > 0)
clear()
kill(HATCH.KILLS, ring(5))
run(1.5)
check("then it fills again", count(FIRED.SacHatch) == 1)
trick.End(wearer)
check("they go with their wearer", count(FIRED.HatchlingsGone) == 1)
clear()
trick.Begin(wearer, now)
run(5)
check("and are lost", #strikes == 0 and count(FIRED.HatchlingRuns, FIRED.HatchlingPops + 3) == 0)

local pulled = PULL.GUN_SECONDS / (PULL.KILLS * PULL.MOST)
local jar, impale, goober = TricksCore.TRICKS.SoulJar, TricksCore.TRICKS.Impale, TricksCore.TRICKS.Service
print(
	string.format(
		"seconds of the gun a kill, to a body: heart %.3f (each in its way), sac %.3f (one body a bite) + %.3f (each in a burst); jar %.3f (one), impale %.3f (each), GOOBER's bomb %.3f (each)",
		pulled,
		bitten / HATCH.KILLS,
		HATCH.GUN_SECONDS * HATCH.COUNT / HATCH.KILLS,
		jar.SECONDS / jar.RAY_EVERY * jar.RAY_GUN_SECONDS / jar.FULL,
		impale.GUN_SECONDS / impale.KILLS,
		goober.GUN_SECONDS / goober.KILLS
	)
)
print(if failed == 0 then "ok" else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
