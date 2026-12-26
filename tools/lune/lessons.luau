-- A first run's button lessons (HudController/Lessons) played against scripted runs: the real module on stand-ins of the
-- Controllers it reads, a HUD step every 0.1 s.
--   lune run tools/lune/lessons.luau "$PWD"
-- Run after changing Lessons, what it waits for (init's watch) or hudLocks.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local root = process.args[1] or process.cwd
local source = fs.readFile(root .. "/src/Game/Client/Controllers/HudController/Lessons.luau")

local failed = 0
local function check(isOk: boolean, what: string)
	if not isOk then
		failed += 1
	end
	print(if isOk then "ok  " else "FAIL", what)
end

-- One run: `script(t, world)` sets the world at each step. Returns what happened, in order.
local function play(seconds: number, script: (t: number, world: any) -> ())
	local clock = 100
	local log: { string } = {}
	local shownAt: { [string]: number } = {}
	local isLocked = false
	local world = {
		Health = { HurtAt = -math.huge, UpgradeAskedAt = -math.huge, UpgradeDeniedAt = -math.huge },
		-- Alone, a vote skips at once and Votes never says so (seen in a playtest): only the press does.
		Match = { Round = 1, Votes = 0, VotedAt = -math.huge, VotedRound = 0 },
		Slots = {
			{ UsedAt = -math.huge, DeniedAt = -math.huge },
			{ UsedAt = -math.huge, DeniedAt = -math.huge },
			{ UsedAt = -math.huge, DeniedAt = -math.huge },
		},
		Profile = { IsAutoSkip = false },
		CanSkip = true,
		IsReady = false,
		AskedItem = "",
		GoldDeniedAt = -math.huge,
		IsBusy = false,
		IsHidden = false,
		-- Another's line said over the lesson's.
		Say = nil :: any,
	}
	local function note(what: string)
		table.insert(log, string.format("%.1f %s", clock - 100, what))
	end
	local dialogue = { LineId = 0 }
	local spokenUntil = -math.huge
	function dialogue.Begin() end
	function dialogue.Goober(text: string)
		dialogue.LineId += 1
		spokenUntil = math.huge
		note("say " .. string.gsub(text, "<[^>]*>", ""))
	end
	function dialogue.End()
		spokenUntil = -math.huge
		note("hush")
	end
	function dialogue.IsSpeaking()
		return clock < spokenUntil
	end
	function dialogue.GooberFrame() end
	world.Say = function(seconds: number)
		dialogue.LineId += 1
		spokenUntil = clock + seconds
	end
	local hudLocks = {
		Shown = function(name: string)
			return not isLocked or shownAt[name] ~= nil
		end,
		Open = function(name: string, at: number)
			shownAt[name] = at
			note("open " .. name)
		end,
		LockAll = function(kept: { string })
			isLocked = true
			for _, name in kept do
				shownAt[name] = 0
			end
		end,
		Release = function()
			isLocked = false
		end,
	}
	local light = {
		Point = function(_, _, side: string)
			note("point " .. side)
		end,
		SetLineFrom = function() end,
		Clear = function()
			note("taken")
		end,
		Leave = function()
			note("leave")
		end,
		Destroy = function() end,
	}
	local modules: { [string]: any } = {
		AbilityController = { Slots = world.Slots },
		ProfileController = world.Profile,
		DialogueController = dialogue,
		HealthController = world.Health,
		MatchController = world.Match,
		AbilityColumn = { CHARGE_LEFT = 300, RIGHT = 212 },
		Spotlight = {
			New = function()
				return light
			end,
		},
		Theme = { Palette = { Gold = 1 } },
		Translate = {
			Mark = function(text: string)
				return text
			end,
		},
		hudLocks = hudLocks,
		uiSounds = { Unlock = function() end, Play = function() end },
		tutorialPrompt = {
			HudCard = function(name: string)
				return name
			end,
		},
		Types = {},
	}
	-- Anything indexed names itself; required, it is the stand-in of its last name.
	local function path(name: string): any
		return setmetatable({ Name = name }, {
			__index = function(_, key)
				return path(key)
			end,
		})
	end
	local env = {
		game = {
			GetService = function()
				return path("service")
			end,
		},
		script = path("script"),
		require = function(at: any)
			local found = modules[rawget(at, "Name")]
			assert(found, `no stand-in for {rawget(at, "Name")}`)
			return found
		end,
		os = {
			clock = function()
				return clock
			end,
		},
	}
	local chunk = luau.load(luau.compile(source), { debugName = "Lessons", environment = env, injectGlobals = true })
	local Lessons = chunk()
	local lessons = Lessons.New({
		CanSkip = function()
			return world.CanSkip
		end,
		AskedItem = function()
			return world.AskedItem
		end,
		GoldDeniedAt = function()
			return world.GoldDeniedAt
		end,
		Abilities = { { Slot = 1 }, { Slot = 2 } },
		Ultimate = {
			Slot = 3,
			IsReady = function()
				return world.IsReady
			end,
		},
	}, {
		IsBusy = function()
			return world.IsBusy
		end,
		IsHidden = function()
			return world.IsHidden
		end,
	})
	lessons.Begin(clock)
	local ups = 0
	for _ = 1, seconds * 10 do
		clock += 0.1
		script(clock - 100, world)
		if lessons.Step(clock) then
			ups += 1
		end
	end
	lessons.End()
	world.Clock = clock
	return log, ups
end

local function at(log: { string }, what: string): number?
	for _, line in log do
		local time, rest = string.match(line, "^(%S+) (.*)$")
		if rest and string.find(rest, what, 1, true) == 1 then return tonumber(time) end
	end
	return nil
end
local function count(log: { string }, what: string): number
	local total = 0
	for _, line in log do
		if string.find(line, " " .. what, 1, true) then
			total += 1
		end
	end
	return total
end

-- A run as a new player plays it: a wave every 20 s, hurt at 6 s, a skip in wave 5.
local plain = play(160, function(t, world)
	world.Match.Round = 1 + t // 20
	if t >= 6 and world.Health.HurtAt < 0 then world.Health.HurtAt = 106 end
	if t >= 95 and world.Match.VotedRound == 0 then
		world.Match.VotedAt, world.Match.VotedRound = 195, 5
	end
end)
print("    " .. table.concat(plain, "\n    "))
check(count(plain, "say") == 5, "each of the five said once")
check(at(plain, "open Health") :: number >= 6, "HEALTH waits for the first blow")
check(math.floor((at(plain, "open Ability2") :: number) / 20) == 1, "the second ability in wave 2")
check(math.floor((at(plain, "open Skip") :: number) / 20) == 3, "SKIP WAVE in wave 4")
check(math.floor((at(plain, "open Ultimate") :: number) / 20) == 4, "the ultimate in wave 5")
check(at(plain, "open AutoSkip") :: number > 98, "AUTO-SKIP after a skip")
check(math.floor((at(plain, "open GoldPacks") :: number) / 20) == 5, "the Gold packs in wave 6")
check(count(plain, "say") == count(plain, "leave") + count(plain, "taken"), "every arrow leaves")
check(count(plain, "say") == count(plain, "hush"), "every line ends")

-- All due at once (somebody who comes in late): one at a time, never two within the gap.
local late = play(90, function(_, world)
	world.Match.Round = 12
	world.Health.HurtAt = 101
end)
local says: { number } = {}
for _, line in late do
	local time = string.match(line, "^(%S+) say")
	if time then table.insert(says, tonumber(time) :: number) end
end
local least = math.huge
for index = 2, #says do
	least = math.min(least, says[index] - says[index - 1])
end
check(#says == 4 and least > 11, `late: one after another, {least} s apart at the least`)

-- Pressed before its turn: in at once and unsaid.
local eager = play(60, function(t, world)
	world.Match.Round = 1 + t // 20
	if t >= 3 then world.Slots[2].UsedAt = 103 end
end)
check((at(eager, "open Ability2") :: number) < 3.3 and at(eager, "say A second") == nil, "used by its key: in, unsaid")

-- Pressed while it is explained: taken at once.
local pressed = play(30, function(t, world)
	if t >= 2 then world.Health.HurtAt = 102 end
	if t >= 4 then world.Health.UpgradeAskedAt = 104 end
end)
check((at(pressed, "taken") :: number) < 4.3, "pressed while explained: it goes")

-- A squadmate votes in wave 1 of a squad: the button is there at once, its line in its turn.
local squad = play(30, function(t, world)
	world.Match.Votes = if t >= 1 then 1 else 0
	world.IsBusy = t < 10
end)
check(
	(at(squad, "open Skip") :: number) < 1.3 and (at(squad, "say Too easy") :: number) > 11,
	"a squadmate's vote: in at once, said later"
)

-- Something else told of all along: nothing is said (HEALTH, never needed by wave 5, comes in by itself). Then a scene over a lesson, and another's line over one.
local busy = play(60, function(_, world)
	world.Match.Round = 6
	world.IsBusy = true
end)
check(#busy == 1 and at(busy, "open Health") ~= nil, "busy: nothing is said")
local scene = play(20, function(t, world)
	world.Match.Round = 2
	world.IsHidden = t >= 3
end)
check((at(scene, "leave") :: number) < 3.3 and count(scene, "hush") == 1, "a scene: the arrow and the line go")
local isSaid = false
local over = play(8, function(t, world)
	world.Match.Round = 2
	if t >= 3 and not isSaid then
		isSaid = true
		world.Say(3)
	end
end)
check(
	(at(over, "leave") :: number) < 3.3 and count(over, "hush") == 0,
	"another's line: the arrow goes, the line stays"
)

-- HEAL ALL stands where the arrow would: a lesson waits for it to go, one it comes over goes and is said again, and
-- HEALTH, on the other side, minds neither.
local heal = play(40, function(t, world)
	world.Match.Round = 2
	world.Health.HurtAt = 101
	world.AskedItem = if t < 18 or (t >= 19 and t < 22) then "Heal" else ""
end)
check((at(heal, "say That hurt") :: number) < 3, "HEAL ALL up: HEALTH is said")
check(
	(at(heal, "say A second") :: number) > 18 and count(heal, "say A second") == 2,
	"HEAL ALL up: the rest wait, and one cut short is said again"
)
check(count(heal, "say") == count(heal, "leave"), "and every arrow leaves")

print(if failed == 0 then "All right." else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
