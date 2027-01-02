-- Dragon's Hoard's trick (EquipmentTricksService/Tricks/Hoard), run whole on a stand-in field of bodies: what fills it and what does not,
-- when it bursts and shuts, that every coin it throws is dealt once and never as a volley, that nobody takes two before everybody has had
-- one, that its coins go with its wearer, and what it is worth a kill beside the Phylactery (whose rays are played by its rule: the nearest
-- body, one every RAY_EVERY). In seconds of the held gun. Run after changing it or TricksCore's:
--     lune run tools/lune/hoard.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])

local ROOT = process.args[1]
local Vector3 = (roblox :: any).Vector3
local TricksCore = H.require("ReplicatedStorage/GlobalShared/Core/TricksCore")
local FIRED, HOARD, JAR = TricksCore.FIRED, TricksCore.TRICKS.Hoard, TricksCore.TRICKS.SoulJar
local SPREAD = 18

local failed = 0
local function check(what: string, isTrue: boolean)
	if isTrue then return end
	failed += 1
	print(`FAILED: {what}`)
end

type TBody = { At: any, Health: number, BurnDps: number, BurnUntil: number, Hits: number, Jolts: number }
local bodies: { TBody } = {}
local fired: { { What: number, At: any, When: number } } = {}
local hits, burnt, strikes, now = 0, 0, 0, 0
local canAct = true

local function crowd(count: number, health: number)
	table.clear(bodies)
	for _ = 1, count do
		local turn, out = math.random() * 2 * math.pi, 4 + (SPREAD - 4) * math.sqrt(math.random())
		table.insert(bodies, {
			At = Vector3.new(math.cos(turn) * out, 0, math.sin(turn) * out),
			Health = health * (0.2 + 0.8 * math.random()),
			BurnDps = 0,
			BurnUntil = -1,
			Hits = 0,
			Jolts = 0,
		})
	end
end

local function take(body: TBody, damage: number): number
	local real = math.min(damage, math.max(body.Health, 0))
	body.Health -= damage
	return real
end

local field: any = {
	CanAct = function()
		return canAct
	end,
	Standing = function()
		return true
	end,
	GunDamage = function()
		return 1
	end,
	Nearest = function(center, radius, except)
		local best, found = radius, nil
		for _, body in bodies do
			if body.Health <= 0 or (except and except[body]) then continue end
			local way = body.At - center
			local away = math.sqrt(way.X * way.X + way.Z * way.Z) - 1
			if away <= best then
				best, found = away, body
			end
		end
		if not found then return nil end
		return found, found.At
	end,
	FeetOf = function(body)
		return if body.Health > 0 then body.At else nil
	end,
	IdOf = function()
		return 1
	end,
	Jolt = function(body)
		body.Jolts += 1
	end,
	StrikeOne = function(_, body, damage, mark)
		hits += take(body, damage)
		strikes += 1
		body.Hits += 1
		if body.Health <= 0 then return end
		-- DebuffsService's Burn: the stronger rate stands and its time begins again; it never adds up.
		local rate = damage * mark.Strength
		if now >= body.BurnUntil or rate >= body.BurnDps then body.BurnDps = rate end
		body.BurnUntil = math.max(body.BurnUntil, now + mark.Seconds)
	end,
}
local Shared = {
	Field = field,
	Fire = function(_, what, at)
		table.insert(fired, { What = what, At = at, When = now })
	end,
}

local source = fs.readFile(`{ROOT}/src/Global/Server/Services/EquipmentTricksService/Tricks/Hoard.luau`)
source = string.gsub(source, 'local ReplicatedStorage = game:GetService%("ReplicatedStorage"%)\n', "")
source = string.gsub(source, "local TricksCore = require%b()", "local TricksCore = TRICKS_CORE")
source = string.gsub(source, "local Shared = require%b()", "local Shared = SHARED")
source = string.gsub(source, "local Types = require%b()\n", "")
source = string.gsub(source, "Types%.%w+", "any")
local Hoard = luau.load(luau.compile(source), {
	debugName = "Hoard",
	environment = {
		TRICKS_CORE = TricksCore,
		SHARED = Shared,
		Vector3 = Vector3,
		Random = {
			new = function()
				return {
					NextNumber = function(_, low: number?, high: number?)
						local from, to = low or 0, high or 1
						return from + (to - from) * math.random()
					end,
				}
			end,
		},
	},
	injectGlobals = true,
})()

local wearer =
	{ Player = {}, Root = { Position = Vector3.new(0, 3, 0), CFrame = { LookVector = Vector3.new(0, 0, -1) } } }
local FEET = Vector3.new(0, 0, -8)

local function count(what: number): number
	local found = 0
	for _, each in fired do
		if each.What == what then
			found += 1
		end
	end
	return found
end
local function whenFirst(what: number): number?
	for _, each in fired do
		if each.What == what then return each.When end
	end
	return nil
end
local function begin()
	table.clear(fired)
	hits, burnt, strikes, now = 0, 0, 0, 0
	Hoard.Begin(wearer, now)
end
local function run(seconds: number, step: number)
	for _ = 1, math.round(seconds / step) do
		now += step
		Hoard.Step(wearer, now)
		for _, body in bodies do
			if body.Health > 0 and now < body.BurnUntil then
				burnt += take(body, body.BurnDps * step)
			end
		end
	end
end
local function pay(times: number, isJackpot: boolean?)
	for _ = 1, times do
		Hoard.Paid(wearer, FEET, isJackpot == true)
	end
end

-- What fills it.
crowd(12, 1000)
begin()
pay(HOARD.FULL - 1)
run(1, 1 / 60)
check("one coin short it stays shut", count(FIRED.HoardGather) == 0 and count(FIRED.HoardCoin) == HOARD.FULL - 1)
pay(1)
run(HOARD.GATHER / 2, 1 / 60)
check("full, it draws its breath before it bursts", count(FIRED.HoardGather) == 1 and count(FIRED.HoardBurst) == 0)
run(HOARD.GATHER, 1 / 60)
check("then it bursts", count(FIRED.HoardBurst) == 1)
pay(HOARD.FULL)
run(6, 1 / 60)
check("what dies in its rain fills nothing", count(FIRED.HoardGather) == 1 and count(FIRED.HoardCoin) == HOARD.FULL)
check("it throws all its coins", count(FIRED.HoardThrow) == HOARD.COINS)
check(`each is dealt once ({strikes})`, strikes == HOARD.COINS)
for _, body in bodies do
	check(`nobody twice before everybody ({body.Hits})`, body.Hits == HOARD.COINS / #bodies)
	check("what stands is jolted by each", body.Jolts == body.Hits)
end
pay(HOARD.FULL)
run(1, 1 / 60)
check("shut, it fills again", count(FIRED.HoardGather) == 2)

begin()
pay(math.ceil(HOARD.FULL / HOARD.JACKPOT), true)
run(1, 1 / 60)
check("a jackpot throws several", count(FIRED.HoardGather) == 1 and count(FIRED.HoardCoin) == 0)

-- A frame of a whole second: one coin, then a beat between the rest.
begin()
pay(HOARD.FULL)
run(HOARD.GATHER + 0.1, 1 / 60)
local before = count(FIRED.HoardThrow)
now += 1
Hoard.Step(wearer, now)
check("a hitch is no volley", count(FIRED.HoardThrow) == before + 1)

-- Taken off, or its wearer down, with coins in the air.
begin()
pay(HOARD.FULL)
run(HOARD.GATHER + 0.5, 1 / 60)
Hoard.End(wearer)
local struck = strikes
run(3, 1 / 60)
check("its coins go with its wearer", strikes == struck)

-- Picking a card: seen, not dealt.
begin()
canAct = false
pay(HOARD.FULL)
run(6, 1 / 60)
check("nothing is dealt while its wearer cannot act", strikes == 0 and count(FIRED.HoardThrow) == HOARD.COINS)
canAct = true

-- What it is worth.
local function burst(bodyCount: number, health: number): (number, number)
	crowd(bodyCount, health)
	begin()
	pay(HOARD.FULL)
	run(10, 1 / 20)
	local shut = 0
	for _, each in fired do
		if each.What == FIRED.HoardFill then shut = each.When end
	end
	check("all its coins left", count(FIRED.HoardThrow) == HOARD.COINS)
	return hits + burnt, shut - (whenFirst(FIRED.HoardBurst) or 0)
end
local function phylactery(bodyCount: number, health: number): number
	crowd(bodyCount, health)
	local sum = 0
	for _ = 1, math.round(JAR.SECONDS / JAR.RAY_EVERY) do
		local body = field.Nearest(Vector3.zero, JAR.RAY_RADIUS, nil)
		if body then
			sum += take(body, JAR.RAY_GUN_SECONDS)
		end
	end
	return sum
end

local TIMES = 200
local paper = HOARD.COINS * HOARD.GUN_SECONDS * (1 + HOARD.BURN * HOARD.BURN_SECONDS) / HOARD.FULL
print(string.format("on paper %.3f s of the held gun a kill", paper))
for _, case in
	{
		{ "one boss", 1, 1000 },
		{ "5 tough (3 s each)", 5, 3 },
		{ "20 middling (0.5 s each)", 20, 0.5 },
		{ "80 middling (0.5 s each)", 80, 0.5 },
		{ "80 weak (0.15 s each)", 80, 0.15 },
		{ "nobody", 0, 1 },
	} :: { { any } }
do
	local sum, other, open = 0, 0, 0
	for _ = 1, TIMES do
		local dealt, seconds = burst(case[2], case[3])
		sum += dealt
		open = seconds
		other += phylactery(case[2], case[3])
	end
	local mine, jar = sum / TIMES / HOARD.FULL, other / TIMES / JAR.FULL
	print(string.format("  %-26s %.3f a kill, the Phylactery %.3f; open %.2f s", case[1], mine, jar, open))
	-- The bundle is no stronger than the family.
	check(`{case[1]}: worth no more than 0.085 a kill`, mine <= 0.085)
end

print(if failed == 0 then "Dragon's Hoard: all checks pass" else `Dragon's Hoard: {failed} FAILED`)
if failed > 0 then process.exit(1) end
