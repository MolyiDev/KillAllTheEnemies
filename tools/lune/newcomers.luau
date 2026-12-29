-- A new player's first runs (NewcomerCore, Server/Utils/newcomers): how soft each wave is, that such a wave pays the same
-- Gold, whose runs count, and that the free revive comes once a run whoever leaves and comes back.
--   lune run tools/lune/newcomers.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local root = process.args[1] or process.cwd
local failed = 0
local function check(isOk: boolean, what: string)
	if not isOk then
		failed += 1
	end
	print(if isOk then "ok  " else "FAIL", what)
end

local modules: { [string]: any } = {}
local function path(name: string): any
	return setmetatable({ Name = name }, {
		__index = function(_, key)
			return path(key)
		end,
	})
end
local players: { any } = {}
local env = {
	game = {
		GetService = function(_, name: string)
			if name ~= "Players" then return path(name) end
			return {
				GetPlayers = function()
					return players
				end,
			}
		end,
	},
	require = function(at: any)
		return modules[rawget(at, "Name")] or {}
	end,
}
local function load(file: string): any
	local source = fs.readFile(`{root}/src/Game/{file}`)
	return luau.load(luau.compile(source), { debugName = file, environment = env, injectGlobals = true })()
end
local Core = load("Shared/Core/NewcomerCore.luau")
modules.NewcomerCore = Core

-- RoundCore's OPENING_COUNTS, read off its source.
local counts: { number } = {}
local line =
	string.match(fs.readFile(`{root}/src/Game/Shared/Core/RoundCore.luau`), "OPENING_COUNTS = table.freeze%({(.-)}%)")
for number in string.gmatch(line :: string, "%d+") do
	table.insert(counts, tonumber(number) :: number)
end
local shown, last, isRising, paysSame = {}, 0, true, true
for round, count in counts do
	local bodies = Core.Bodies(round, count)
	table.insert(shown, `{round}: {count} -> {bodies}, blows {string.format("%.2f", Core.BlowShare(round))}`)
	isRising = isRising and bodies >= last
	last = bodies
	-- RoundService's pay, a body of 3 Gold: whole coins, the rest owed to the next.
	local owed, paid = 0, 0
	for _ = 1, bodies do
		local exact = 3 * count / bodies + owed
		paid += math.floor(exact)
		owed = exact - math.floor(exact)
	end
	paysSame = paysSame and math.abs(paid - 3 * count) <= 1
end
print("    " .. table.concat(shown, "\n    "))
check(isRising, "no wave smaller than the one before")
check(paysSame, "a softened wave pays the same Gold")
check(Core.Bodies(2, 7) == 7 and Core.Bodies(10, 36) == 36 and Core.BlowShare(10) == 1, "waves 1, 2 and from 10: whole")
check(Core.Bodies(40, 162) == 162, "and every one after")

local function save(fields: { [string]: any }): any
	fields.Records = fields.Records or {}
	return fields
end
local played = { Records = { Cave = {} } }
check(Core.Begun(save({})) == 0, "a new save: none begun")
check(Core.Begun(save({ Records = played.Records })) == 3, "an old save with waves reached: all of them")
check(
	Core.Begun(save({ Records = played.Records, Onboarding = { Done = { RunStarted = true } } })) == 1,
	"one run by the funnel: one"
)
check(
	Core.Begun(save({ Records = played.Records, Onboarding = { Done = { RunStarted = true, SecondRun = true } } })) == 3,
	"two or more by it: all of them"
)

local profiles: { [any]: any } = {}
modules.DatabaseService = {
	Get = function(player)
		return profiles[player]
	end,
	Update = function(player, mutate)
		mutate(profiles[player])
	end,
}
local gone: { [any]: true } = {}
local standing = 0
modules.CharacterService = {
	IsGone = function(player)
		return gone[player] == true
	end,
	CountAlive = function()
		return standing
	end,
}
local newcomers = load("Server/Utils/newcomers.luau")
local new, old = { UserId = 1 }, { UserId = 2 }
profiles[new], profiles[old] = save({}), save({ Records = played.Records })
players = { new }
for run = 1, 4 do
	newcomers.Begin(new, false)
	local isHelped = newcomers.Is(new) and newcomers.AreAll()
	local hasChance = newcomers.HasChance()
	local first = newcomers.TakeChance()
	-- Left and came back: the same run.
	newcomers.Begin(new, true)
	newcomers.Begin(new, false)
	local again = newcomers.HasChance() or newcomers.TakeChance()
	check(
		isHelped == (run <= 3) and first == (run <= 3) and hasChance == first and not again,
		`run {run}: {if run <= 3 then "helped, one revive" else "as any"}`
	)
	check(profiles[new].EarlyRuns == math.min(run, 3), `run {run}: {profiles[new].EarlyRuns} kept`)
	newcomers.Clear()
end
profiles[new].EarlyRuns = nil
players = { new, old }
newcomers.Begin(new, false)
newcomers.Begin(old, false)
check(
	newcomers.Is(new) and not newcomers.Is(old) and not newcomers.AreAll(),
	"with an old player: their waves are whole"
)
standing = 1
check(not newcomers.TakeChance(), "somebody still stands: no free revive, and it is kept")
standing = 0
gone[new] = true
check(not newcomers.HasChance(), "the new one gone home in a pod: none for who stays")
gone[new] = nil
check(
	newcomers.TakeChance() and not newcomers.TakeChance(),
	"nobody stands, a new player among them: the squad's, once"
)
newcomers.Clear()
profiles[new].EarlyRuns = nil
newcomers.Begin(new, true)
check(newcomers.Is(new) and profiles[new].EarlyRuns == nil, "came in late: helped, not counted")

print(if failed == 0 then "All right." else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
