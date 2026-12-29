-- A first run's one line of GOOBER's (HudController/Lessons) played against scripted runs: the real module on stand-ins of the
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
		Match = { Round = 1 },
		Gun = 0,
		GoldDeniedAt = -math.huge,
		IsBusy = false,
		IsHidden = false,
		-- Another's line said over his.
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
		DialogueController = dialogue,
		MatchController = world.Match,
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
		GoldDeniedAt = function()
			return world.GoldDeniedAt
		end,
	}, {
		IsBusy = function()
			return world.IsBusy
		end,
		IsHidden = function()
			return world.IsHidden
		end,
		GunToBuy = function()
			return world.Gun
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

-- Never the Gold for it: he says nothing, and only the Gold packs come in, at their wave.
local poor = play(140, function(t, world)
	world.Match.Round = 1 + t // 20
end)
check(#poor == 1 and (at(poor, "open GoldPacks") :: number) >= 100, "no Gold for a gun: only the packs, in wave 6")

-- The Gold covers it at 20 s and it is never bought: said 10 s later, once more 40 s after that, then no more.
local slow = play(200, function(t, world)
	world.Gun = if t >= 20 then 7 else 0
end)
print("    " .. table.concat(slow, "\n    "))
check(math.abs((at(slow, "say") :: number) - 30) < 0.3, "10 s after the Gold covers it")
check(count(slow, "say") == 2, "twice a gun, no more")
check(count(slow, "leave") == 2 and count(slow, "hush") == 2, "the arrow and the line leave each time")

-- Bought before he speaks: nothing. The next one covered is a gun of its own, its id lower or not.
local quick = play(100, function(t, world)
	world.Gun = if t < 10 then 0 elseif t < 18 then 7 elseif t < 60 then 0 else 3
end)
check(count(quick, "say") == 1 and math.abs((at(quick, "say") :: number) - 70) < 0.3, "bought in time: only the next")
local both = play(200, function(t, world)
	world.Gun = if t < 80 then 7 else 3
end)
check(count(both, "say") == 4, "two guns let be: twice each")

-- Bought while he says it, or the Gold gone on something else and back: the line goes at once, and he waits again.
local bought = play(40, function(t, world)
	world.Gun = if t < 11 then 7 else 0
end)
check((at(bought, "taken") :: number) < 11.3 and count(bought, "hush") == 1, "bought while he says it: it goes")
local spent = play(200, function(t, world)
	world.Gun = if t >= 5 and t < 9 then 0 else 7
end)
check(math.abs((at(spent, "say") :: number) - 19) < 0.3 and count(spent, "say") == 2, "Gold spent and back: 10 s anew")

-- Something else told of, a scene over his line, another's line over it.
local busy = play(60, function(t, world)
	world.Gun = 7
	world.IsBusy = t < 40
end)
check((at(busy, "say") :: number) > 41.3, "busy: he waits for a quiet moment")
local scene = play(80, function(t, world)
	world.Gun = 7
	world.IsHidden = t >= 11 and t < 20
end)
check((at(scene, "leave") :: number) < 11.3 and count(scene, "say") == 3, "a scene over it, unread: it does not count")
local isSaid = false
local over = play(16, function(t, world)
	world.Gun = 7
	if t >= 12.5 and not isSaid then
		isSaid = true
		world.Say(3)
	end
end)
check(
	(at(over, "leave") :: number) < 12.8 and count(over, "hush") == 0,
	"another's line: the arrow goes, the line stays"
)

-- A buy refused brings the Gold packs in at once.
local refused = play(10, function(t, world)
	if t >= 3 then world.GoldDeniedAt = 103 end
end)
check((at(refused, "open GoldPacks") :: number) < 3.3, "a buy refused: the packs are there")

print(if failed == 0 then "All right." else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
