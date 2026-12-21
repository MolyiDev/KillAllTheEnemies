-- The Mini GOOBER's trick (EquipmentTricksService/Tricks/Service), run whole on a stand-in field: what he throws for which
-- need, when it lands, that he rests between two, keeps his wearer's kills through a downing and lets them go with the
-- run, and what each throw is worth against the pieces it sits beside. Run after changing it or TricksCore's Service:
--     lune run tools/lune/goober.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])

local ROOT = process.args[1]
local Vector3 = roblox.Vector3
local TricksCore = H.require("ReplicatedStorage/GlobalShared/Core/TricksCore")
local SERVICE, FIRED = TricksCore.TRICKS.Service, TricksCore.FIRED

local fired, strikes, heals, pays = {}, {}, {}, {}
local health, crowd, middle = 100, 0, nil
local player = { Name = "Wearer" }
local field = {
	Standing = function()
		return 1, {}, 1
	end,
	CanAct = function()
		return true
	end,
	HealthOf = function()
		return health, 100
	end,
	Crowd = function()
		return crowd, middle
	end,
	Heal = function(_, amount)
		table.insert(heals, amount)
	end,
	Pay = function(_, kills)
		table.insert(pays, kills)
	end,
}
local Shared = {
	Field = field,
	Fire = function(_, what, at)
		table.insert(fired, { What = what, At = at })
	end,
	Strike = function(_, center, radius, seconds, shove)
		table.insert(strikes, { At = center, Radius = radius, Seconds = seconds, Shove = shove })
	end,
}

-- The trick itself, its requires answered here.
local source = fs.readFile(`{ROOT}/src/Global/Server/Services/EquipmentTricksService/Tricks/Service.luau`)
source = string.gsub(source, 'local ReplicatedStorage = game:GetService%("ReplicatedStorage"%)\n', "")
source = string.gsub(source, "local TricksCore = require%b()", "local TricksCore = TRICKS_CORE")
source = string.gsub(source, "local Shared = require%b()", "local Shared = SHARED")
source = string.gsub(source, "local Types = require%b()\n", "")
source = string.gsub(source, "Types%.%w+", "any")
source = string.gsub(source, "TricksCore%.TGood", "string")
local Service = luau.load(luau.compile(source), {
	debugName = "Service",
	environment = { TRICKS_CORE = TricksCore, SHARED = Shared, Vector3 = Vector3 },
	injectGlobals = true,
})()

local wearer = {
	Player = player,
	Root = { Position = Vector3.new(0, 3, 0), CFrame = { LookVector = Vector3.new(0, 0, -1) } },
}
local now, failed = 0, 0

local function check(what: string, isTrue: boolean)
	if isTrue then return end
	failed += 1
	print(`FAILED: {what}`)
end

local function clear()
	for _, list in { fired, strikes, heals, pays } do
		table.clear(list)
	end
end

local function run(seconds: number)
	for _ = 1, seconds * 60 do
		now += 1 / 60
		Service.Step(wearer, now)
	end
end

local function kill(count: number, isOwn: boolean?)
	for _ = 1, count do
		Service.Killed(wearer, Vector3.zero, isOwn ~= false, now)
	end
end

local function served(what: number): number
	local count = 0
	for _, each in fired do
		if each.What == what then
			count += 1
		end
	end
	return count
end

Service.Begin(wearer, now)
kill(SERVICE.KILLS - 1)
kill(20, false)
run(2)
check("no throw a kill short, a teammate's kills not counted", #pays == 0 and served(FIRED.ServeGoldBag) == 0)
kill(1)
run(SERVICE.THROW)
check("a bag for a healthy wearer alone", served(FIRED.ServeGoldBag) == 1)
check("nothing paid before it lands", #pays == 0)
run(SERVICE.FLIGHT.GoldBag + 0.1)
check("paid once as it lands", #pays == 1 and pays[1] == SERVICE.GOLD_KILLS)

clear()
crowd, middle = SERVICE.CROWD, Vector3.new(6, 0, 0)
kill(SERVICE.KILLS * 3)
run(SERVICE.REST - SERVICE.THROW - SERVICE.FLIGHT.GoldBag - 0.5)
check("he rests between two throws", served(FIRED.ServeBomb) == 0)
run(1.5 + SERVICE.THROW)
check("one bomb for a crowd, the kills past a full count not kept", served(FIRED.ServeBomb) == 1)
check(
	"the bomb deals once, and the shove is from the wearer",
	#strikes == 2
		and strikes[1].Seconds == SERVICE.GUN_SECONDS
		and strikes[1].Shove == 0
		and strikes[2].Shove == SERVICE.SHOVE
		and strikes[2].Seconds == 0
)
check("it lands toward the crowd, on its floor", strikes[1].At.X > 3.9 and math.abs(strikes[1].At.Y) < 0.01)
check("what is shoved is shoved off the wearer", strikes[2].At.X == 0)

clear()
health = 100 * SERVICE.HURT - 1
kill(SERVICE.KILLS)
run(SERVICE.REST + 2)
check(
	"a kit for a hurt wearer, crowd or not",
	served(FIRED.ServeMedKit) == 1 and #heals == 1 and heals[1] == 100 * SERVICE.HEAL
)

clear()
health, crowd, middle = 100, 0, nil
kill(SERVICE.KILLS - 5)
run(1)
Service.End(wearer)
Service.Begin(wearer, now)
kill(5)
run(SERVICE.REST + 2)
check("the kills are kept through a downing", served(FIRED.ServeGoldBag) == 1)

clear()
kill(SERVICE.KILLS)
run(SERVICE.REST + 0.1)
Service.End(wearer)
Service.Begin(wearer, now)
run(3)
check("what was in the air is lost with its wearer", #pays <= 1)

Service.Forget(player)
Service.Begin(wearer, now)
clear()
kill(SERVICE.KILLS - 1)
run(3)
check("a new run starts from none", #pays == 0)
clear()
kill(1)
Service.Begin(wearer, now)
for _ = 1, 40 do
	Service.Step(wearer, now)
end
check("the lights are told in steps, never each frame", served(FIRED.ServiceFill) <= 2)

local impale = TricksCore.TRICKS.Impale
print(
	string.format(
		"a bomb: %.3f s of the gun a kill (the Spider Legs' impale %.3f); a kit: %.0f health a throw; bags alone +%.0f%% Gold over the stat",
		SERVICE.GUN_SECONDS / SERVICE.KILLS,
		impale.GUN_SECONDS / impale.KILLS,
		100 * SERVICE.HEAL,
		100 * SERVICE.GOLD_KILLS / SERVICE.KILLS
	)
)
print(if failed == 0 then "ok" else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
