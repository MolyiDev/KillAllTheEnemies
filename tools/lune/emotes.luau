-- The emotes (EmotesCore, EmotesService) and what a lucky dap does to the match (EnemiesService.DapBlast), on the real
-- modules with the network, the save and the rounds stood in for: who owns what, the wheel's slots, a hand held out,
-- answered, left hanging or lost on the way, how often a pair rolls and what comes out, rock paper scissors, and the two
-- blasts on a crowd and on bosses at every health. Run after changing any of them:
--   lune run tools/lune/emotes.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
H.Seed = 11

local checks, failed = 0, 0
local where = ""
local function check(isRight: any, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {where}: {what}`)
end

H.Env.Vector3 = {
	new = function(x, y, z)
		return vector.create(x or 0, y or 0, z or 0)
	end,
	zero = vector.zero,
	xAxis = vector.create(1, 0, 0),
	yAxis = vector.create(0, 1, 0),
}
H.Env.Color3 = {
	fromRGB = function(r, g, b)
		return { R = r, G = g, B = b }
	end,
}
H.Env.warn = function() end
local clock = 0
H.Os = {
	clock = function()
		return clock
	end,
	time = os.time,
	date = os.date,
}

local sent: { { Name: string, Args: { any } } } = {}
local heard: { [string]: any } = {}
local function network()
	local function side(isServer: boolean)
		return setmetatable({}, {
			__index = function(domains, domain: string)
				local events = setmetatable({}, {
					__index = function(_, name: string)
						local function out(...)
							table.insert(sent, { Name = `{domain}.{name}`, Args = { ... } })
						end
						return {
							FireAll = out,
							Fire = function(_, ...)
								out(...)
							end,
							FireList = function(_, ...)
								out(...)
							end,
							On = function(fn)
								if not isServer then heard[`{domain}.{name}`] = fn end
							end,
						}
					end,
				})
				rawset(domains, domain, events)
				return events
			end,
		})
	end
	return { Server = side(true), Client = side(false) }
end
local function count(name: string): number
	local found = 0
	for _, one in sent do
		if one.Name == name then
			found += 1
		end
	end
	return found
end
local function last(name: string): any
	for index = #sent, 1, -1 do
		if sent[index].Name == name then return sent[index].Args end
	end
	return nil
end
local function signal(): any
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end
local function quiet(fields: { [string]: any }?): any
	return setmetatable(fields or {}, {
		__index = function(self, key)
			if not string.match(key, "^On%u") then
				return function() end
			end
			local made = setmetatable(signal(), { __call = function() end })
			rawset(self, key, made)
			return made
		end,
	})
end

local GLOBAL, SERVICES = "ServerScriptService/GlobalServer/", "ServerScriptService/Server/Services/"
local CORE = "ReplicatedStorage/GlobalShared/Core/"
local PLAYERS = {}
H.StubService("Players", {
	GetPlayers = function()
		return {}
	end,
	GetPlayerFromCharacter = function()
		return nil
	end,
})
H.Stub(GLOBAL .. "Network", network())
H.Stub(GLOBAL .. "NetworkMeta", network())
local profiles: { [any]: any } = {}
local changed = signal()
H.Stub(GLOBAL .. "Services/DatabaseService", {
	OnProfileChanged = changed,
	Get = function(player)
		return profiles[player]
	end,
	Update = function(player, mutate)
		if mutate(profiles[player]) == false then return false end
		changed:Fire(player, profiles[player])
		return true
	end,
})
for _, name in { "PurchasesService", "AnalyticsEventsService" } do
	H.Stub(`{GLOBAL}Services/{name}`, quiet())
end
for _, name in { "AOIService", "CharacterService", "EnemyMovementService", "EnemyAttacksService" } do
	H.Stub(SERVICES .. name, quiet())
end
H.Stub(SERVICES .. "NavService", { CharacterFields = {}, INF = 4294967295 })
H.Stub(CORE .. "ConfigsCore", { Observe = function() end })
H.Stub("ServerScriptService/Server/Utils/passives", {
	Get = function()
		return 0
	end,
})
H.Rewrite[CORE .. "EmotesCore"] = function(source: string): string
	source = string.gsub(source, "ahead%.Magnitude", "vector.magnitude(ahead)")
	return (string.gsub(source, "ahead%.Unit", "vector.normalize(ahead)"))
end
H.Rewrite[GLOBAL .. "Services/EmotesService"] = function(source: string): string
	source = string.gsub(source, "flat%(offset%)%.Magnitude", "vector.magnitude(flat(offset))")
	source = string.gsub(
		source,
		"%(theirs%.Position %- root%.Position%)%.Magnitude",
		"vector.magnitude(theirs.Position - root.Position)"
	)
	source = string.gsub(source, 'typeof%(other%) ~= "Instance"', "false")
	source = string.gsub(source, "other%.Parent ~= Players", "false")
	source = string.gsub(
		source,
		"%(theirs%.Position %- root%.Position%)%.Magnitude",
		"vector.magnitude(theirs.Position - root.Position)"
	)
	return source
end

local DataCore = H.require(CORE .. "DataCore")
local EmotesCore = H.require(CORE .. "EmotesCore")
local SwitchesCore = H.require(CORE .. "SwitchesCore")
local EEmotesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEmotesIds")
local EDapLuck = H.require("ReplicatedStorage/Types/Enums/EDapLuck")
local EmotesService = H.require(GLOBAL .. "Services/EmotesService")
if EmotesService.OnStart then EmotesService.OnStart() end
local DAP, WAVE, RPS = EEmotesIds.Dap, EEmotesIds.Wave, EEmotesIds.RockPaperScissors
local SEVEN, GANGNAM = EEmotesIds.SixSeven, EEmotesIds.Gangnam

local function step(seconds: number)
	for _ = 1, math.round(seconds * 60) do
		clock += 1 / 60
		for _, fn in H.Heartbeats do
			fn(1 / 60)
		end
	end
end

-- ============================== Who owns what, and the wheel ==============================

where = "owning"
local function newProfile(): any
	return { Level = 1, Gems = 0, Tutorial = { Step = 0 }, Emotes = nil, Missions = nil }
end
local function owns(profile: any, id: number): boolean
	return EmotesCore.Owns(profile, DataCore.Emotes.ById[id])
end
local new = newProfile()
check(
	owns(new, WAVE) and not owns(new, RPS) and not owns(new, DAP) and not owns(new, SEVEN) and not owns(new, GANGNAM),
	"a new player has more or less than WAVE"
)
new.Level = 5
new.Missions = { Bravo = { IsDone = true } }
check(owns(new, RPS) and owns(new, DAP) and not owns(new, SEVEN), "level 5 and Rescue Bravo do not give theirs")
new.Level, new.Missions = 4, { Bravo = { IsBought = true } }
check(not owns(new, RPS) and not owns(new, DAP), "level 4, or Rescue Bravo only opened, gives one")

where = "the wheel"
local function names(profile: any): string
	local open = {}
	for _, id in EmotesCore.LayoutOf(profile) do
		if id ~= EmotesCore.CLOSED then table.insert(open, id) end
	end
	return table.concat(open, " ")
end
check(names(newProfile()) == `0 0 {WAVE} 0`, `a new player's holds {names(newProfile())}`)
local mine = newProfile()
mine.Emotes = { Granted = { Dap = true, ["67"] = true, ["Gangnam Style"] = true } }
check(names(mine) == `0 0 {WAVE} 0`, `what was got put itself on: {names(mine)}`)
EmotesCore.Place(mine, 1, WAVE)
check(names(mine) == `{WAVE} 0 0 0`, `WAVE to the top: {names(mine)}`)
EmotesCore.Place(mine, 5, DAP)
EmotesCore.Place(mine, 1, DAP)
check(names(mine) == `{DAP} 0 {WAVE} 0`, `they change places: {names(mine)}`)
EmotesCore.Place(mine, 5, 0)
check(names(mine) == `{DAP} 0 0 0`, `emptied by hand it fills again: {names(mine)}`)
EmotesCore.Place(mine, 3, GANGNAM)
check(names(mine) == `{DAP} {GANGNAM} 0 0`, `put in an empty one: {names(mine)}`)
mine.Emotes.Granted.Dap = nil
check(names(mine) == `0 {GANGNAM} 0 0`, `one no longer owned stands on it: {names(mine)}`)
mine.Emotes.Granted.Dap = true
local save = mine.Emotes

where = "the wheel in a match"
do
	local X = EmotesCore.CLOSED
	local function shown(layout: { number }): string
		return table.concat(EmotesCore.WheelOf(layout), " ")
	end
	local function is(layout: { number }, wanted: string)
		check(shown(layout) == wanted, `{table.concat(layout, " ")} shows {shown(layout)}, not {wanted}`)
	end
	is({ 0, X, 0, X, 0, X, 0, X }, "0 0 0 0")
	is({ 1, X, 0, X, 2, X, 0, X }, "1 0 2 0")
	is({ 0, 0, 0, 0, 0, 0, 0, 0 }, "0 0 0 0")
	is({ 1, 0, 0, 0, 0, 0, 0, 0 }, "1 0 0 0")
	is({ 1, 0, 2, 0, 3, 0, 4, 0 }, "1 2 3 4")
	is({ 1, 5, 2, 0, 3, 0, 4, 0 }, "1 5 2 3 4")
	is({ 0, 5, 0, 6, 0, 0, 0, 0 }, "0 5 0 6")
	is({ 1, 2, 3, 4, 5, 6, 7, 8 }, "1 2 3 4 5 6 7 8")
	is({}, "")
	-- Every way to fill the slots, with every way to have bought them: all emotes stand there, clockwise, on 4 to 8.
	for bought = 0, 15 do
		for filled = 0, 255 do
			local layout, emotes_, open = {}, {}, 0
			for slot = 1, 8 do
				local isOpen = slot % 2 == 1 or bit32.btest(bought, 2 ^ (slot / 2 - 1))
				local isFilled = isOpen and bit32.btest(filled, 2 ^ (slot - 1))
				layout[slot] = if not isOpen then X elseif isFilled then slot else 0
				if isOpen then
					open += 1
				end
				if isFilled then table.insert(emotes_, slot) end
			end
			local wheel, kept = EmotesCore.WheelOf(layout), {}
			for _, id in wheel do
				if id ~= 0 then table.insert(kept, id) end
			end
			if #wheel ~= math.max(4, #emotes_) or table.concat(kept, " ") ~= table.concat(emotes_, " ") then
				check(false, `{table.concat(layout, " ")} ({open} open) shows {table.concat(wheel, " ")}`)
			end
		end
	end
	check(true, "")
end

where = "slots bought"
check(#EmotesCore.LayoutOf(mine) == EmotesCore.SLOTS and EmotesCore.SlotsOf(save) == 4, "not four of eight")
check(EmotesCore.OpenReward(save), "no level opens the lower left")
check(names(mine) == `{DAP} {GANGNAM} 0 0 0`, `the lower left opened: {names(mine)}`)
check(EmotesCore.IsOpen(save, 6) and not EmotesCore.IsOpen(save, 2), "another one opened")
EmotesCore.Place(mine, 6, SEVEN)
check(names(mine) == `{DAP} {GANGNAM} 0 {SEVEN} 0`, `it is filled: {names(mine)}`)
check(EmotesCore.Open(save, 6) and EmotesCore.IsOpen(save, 2), "one open already opens no other")
check(EmotesCore.LeftToBuy(save) == 1, "one left is not for sale")
check(EmotesCore.Open(save, 8) and EmotesCore.IsOpen(save, 4), "a level's asked for opens no other")
check(not EmotesCore.IsOpen(save, 8) and EmotesCore.LeftToBuy(save) == 0, "Robux opened a level's")
check(not EmotesCore.Open(save) and not EmotesCore.Open(save, 90), "a third was sold")
check(EmotesCore.OpenReward(save) and EmotesCore.IsOpen(save, 8), "the second level opens none")
check(not EmotesCore.OpenReward(save), "a third level's slot")
check(not EmotesCore.Open(save, 2) and EmotesCore.SlotsOf(save) == EmotesCore.SLOTS, "a ninth slot")
check(not EmotesCore.IsOpen(save, 0) and not EmotesCore.IsOpen(save, 9), "there is a slot 0 or 9")

-- ============================== Playing, holding a hand out, answering ==============================

local function player(id: number, x: number): any
	local made = {
		UserId = id,
		Name = `P{id}`,

		Root = { Position = vector.create(x, 3, 0) },
		IsUp = true,
	}
	profiles[made] = newProfile()
	PLAYERS[id] = made
	EmotesService.OnDataLoaded(made)
	return made
end
where = "a save that names locked emotes"
local kept = player(90, 900)
profiles[kept].Emotes = { Layout = { ["1"] = "Dap", ["3"] = "67", ["5"] = "Wave", ["7"] = "Gangnam Style" } }
EmotesService.OnDataLoaded(kept)
check(names(profiles[kept]) == `0 0 {WAVE} 0`, `it holds {names(profiles[kept])}`)
profiles[kept].Missions = { Bravo = { IsDone = true } }
check(names(profiles[kept]) == `0 0 {WAVE} 0`, `the DAP got later put itself on: {names(profiles[kept])}`)
PLAYERS[90], profiles[kept] = nil, nil
where = "playing"

local turn = 1
local mets, blasts = {}, {}
EmotesService.SetField({
	Standing = function(who)
		return if who.IsUp then who.Root else nil
	end,
	Turn = function()
		return turn
	end,
	Met = function(luck)
		table.insert(mets, luck)
	end,
	Blast = function(one, two, middle, luck)
		table.insert(blasts, { One = one, Two = two, Middle = middle, Luck = luck, At = clock })
	end,
})
local ann, bob, cat = player(1, 0), player(2, 10), player(3, 200)
profiles[ann].Missions = { Bravo = { IsDone = true } }
local function play(who, id)
	step(0.35)
	heard["Emotes.Play"](who, id)
end

where = "a hand held out"
play(bob, DAP)
check(count("Emotes.Started") == 0, "one with no dap held a hand out")
play(ann, DAP)
check(count("Emotes.Started") == 1, "an owner's hand does not come up")
play(bob, DAP)
check(count("Emotes.Paired") == 1, "one with no dap cannot answer")
local paired = last("Emotes.Paired")
if paired then
	check(paired[1] == ann and paired[2] == bob, "the pair is the wrong way round")
	check(paired[4].x > 1.8 and paired[4].x < 5.1, `they meet at {paired[4].x}, of 0 and 10`)
	check(paired[5] >= EmotesCore.MEET_LEAST and paired[5] <= EmotesCore.MEET_MOST, `they meet in {paired[5]} s`)
end
play(ann, WAVE)
check(count("Emotes.Started") == 1, "a pair is broken by another emote")
heard["Emotes.Stop"](ann)
check(count("Emotes.Ended") == 0, "a pair is broken by a step")
step(6)
play(bob, WAVE)
check(count("Emotes.Started") == 2, "after a dap nobody can play again")
step(4)

where = "left hanging"
play(ann, DAP)
local ended = count("Emotes.Ended")
step(EmotesCore.OFFER_SECONDS - 1)
check(count("Emotes.Ended") == ended, "the hand comes down early")
step(2)
check(count("Emotes.Ended") == ended + 1, "the hand never comes down")
play(cat, DAP)
play(ann, DAP)
play(cat, DAP)
check(count("Emotes.Paired") == 1, "answered from 200 studs")
heard["Emotes.Stop"](ann)

where = "a dance"
do
	local started = count("Emotes.Started")
	play(cat, SEVEN)
	check(count("Emotes.Started") == started, "one not owned is danced")
	profiles[cat].Emotes = { Granted = { ["67"] = true } }
	changed:Fire(cat, profiles[cat])
	play(cat, SEVEN)
	check(count("Emotes.Started") == started + 1, "an owned one is not")
	local over = count("Emotes.Ended")
	step(60)
	check(count("Emotes.Ended") == over, "it stops by itself")
	local late = player(9, 0)
	local told = last("Emotes.Started")
	check(count("Emotes.Started") == started + 2 and told[2] == SEVEN, "one who comes in does not see it")
	profiles[late] = nil
	heard["Emotes.Stop"](cat)
	check(count("Emotes.Ended") == over + 1, "a step does not end it")
end

where = "copy me"
do
	local COPY, THEM = EEmotesIds.CopyMe, EEmotesIds.CopyThem
	step(4)
	profiles[ann].Emotes = profiles[ann].Emotes or {}
	profiles[ann].Emotes.Granted = { ["Copy Me"] = true }
	changed:Fire(ann, profiles[ann])
	local started, over = count("Emotes.Started"), count("Emotes.Ended")
	play(bob, THEM)
	check(count("Emotes.Started") == started, "what only a joiner plays was played off nobody")
	play(ann, COPY)
	check(count("Emotes.Started") == started + 1, "its owner cannot throw it")
	step(1)
	heard["Emotes.Answer"](cat, ann)
	check(count("Emotes.Started") == started + 1, "joined from 200 studs")
	heard["Emotes.Answer"](ann, ann)
	heard["Emotes.Answer"](bob, ann)
	heard["Emotes.Answer"](bob, ann)
	local told = last("Emotes.Started")
	check(count("Emotes.Started") == started + 2, `{count("Emotes.Started") - started - 1} joins for one`)
	check(told[1] == bob and told[2] == THEM, "one who owns nothing cannot join")
	heard["Emotes.Stop"](bob)
	check(count("Emotes.Ended") == over + 1, "a joiner's step ended the thrower's too")
	heard["Emotes.Answer"](bob, ann)
	heard["Emotes.Stop"](ann)
	check(count("Emotes.Ended") == over + 3, "the thrower stopped and the joiner went on")
	for name, id in { ["another emote"] = WAVE, ["a hand held out"] = DAP } do
		step(1)
		play(ann, COPY)
		heard["Emotes.Answer"](bob, ann)
		over = count("Emotes.Ended")
		play(ann, id)
		check(count("Emotes.Ended") == over + 1 and last("Emotes.Ended")[1] == bob, `{name}: the joiner goes on alone`)
	end
	heard["Emotes.Stop"](ann)
	step(1)
	play(ann, COPY)
	step(DataCore.Emotes.ById[COPY].Seconds - EmotesCore.JOIN_LEAST + 0.6)
	started = count("Emotes.Started")
	heard["Emotes.Answer"](bob, ann)
	check(count("Emotes.Started") == started, "joined as it ends")
	over = count("Emotes.Ended")
	step(3)
	check(count("Emotes.Ended") == over + 1, "it never ends")
	step(3)
end

where = "one goes down on the way"
play(ann, DAP)
play(bob, DAP)
check(count("Emotes.Paired") == 2, "no second pair")
bob.IsUp = false
local had = #blasts
step(3)
bob.IsUp = true
check(#blasts == had, "a dap with one of them down went off")
play(bob, WAVE)
step(3)

where = "forced luck"
for name, luck in { Super = EDapLuck.Super, Mega = EDapLuck.Mega } do
	EmotesService.Force(ann, luck)
	table.clear(mets)
	table.clear(blasts)
	play(ann, DAP)
	local from = clock
	play(bob, DAP)
	step(5)
	check(#mets == 1 and mets[1] == luck, `{name}: the match was not slowed once`)
	check(#blasts == 1 and blasts[1].Luck == luck, `{name}: {#blasts} blasts`)
	local meets = last("Emotes.Paired")[5]
	local ink = EmotesCore.INK / EmotesCore.INK_SPEED[luck]
	check(blasts[1] and math.abs(blasts[1].At - from - 0.35 - meets - ink) < 0.05, `{name}: the blast is off its beat`)
end

where = "a dap alone"
ann.Root.CFrame = { LookVector = vector.create(0, 0, -1) }
step(1)
for name, luck in EDapLuck do
	table.clear(mets)
	table.clear(blasts)
	check(EmotesService.DapAlone(ann, luck) == true, `{name}: refused`)
	check(EmotesService.DapAlone(ann, luck) == false, `{name}: a second one over it`)
	local told = last("Emotes.Paired")
	check(told[1] == ann and told[2] == ann, `{name}: not told as the same player twice`)
	step(5)
	local due = if luck == EDapLuck.Plain then 0 else 1
	check(#mets == due and #blasts == due, `{name}: {#mets} slowed, {#blasts} blasts`)
	check(due == 0 or (blasts[1].Luck == luck and blasts[1].Two == ann), `{name}: the wrong blast`)
end
table.clear(blasts)
EmotesService.DapAlone(ann, EDapLuck.Mega)
ann.IsUp = false
step(3)
check(#blasts == 0, "a body that went down still blasted")
check(EmotesService.DapAlone(ann, EDapLuck.Mega) == false, "one who is down daps")
ann.IsUp = true
local afterAlone = count("Emotes.Paired")
play(ann, DAP)
play(bob, DAP)
step(5)
check(count("Emotes.Paired") == afterAlone + 1, "no real dap after one alone")

where = "luck"
SwitchesCore.Set({ Systems = { LuckyDaps = true } })
SwitchesCore.Set({})
local seen = { 0, 0, 0 }
local random = H.Random.new(5)
local ROLLS = 400000
for _ = 1, ROLLS do
	seen[EmotesCore.Roll(random)] += 1
end
check(math.abs(seen[2] / ROLLS - 0.01) < 0.0012, `super 1 in {ROLLS / math.max(seen[2], 1)}`)
check(math.abs(seen[3] / ROLLS - 0.001) < 0.0003, `mega 1 in {ROLLS / math.max(seen[3], 1)}`)

where = "rock, paper, scissors"
check(
	EmotesCore.WinnerOf(1, 3) == 1 and EmotesCore.WinnerOf(2, 1) == 1 and EmotesCore.WinnerOf(3, 2) == 1,
	"rock, paper or scissors loses to what it beats"
)
check(EmotesCore.WinnerOf(3, 1) == 2 and EmotesCore.WinnerOf(2, 2) == 0, "the other way round")
local won = { [0] = 0, 0, 0 }
for _ = 1, 20000 do
	local throws = EmotesCore.Throws(random)
	won[EmotesCore.WinnerOf(throws[#throws - 1], throws[#throws])] += 1
end
check(won[0] == 0, "a game ended in a draw")
check(math.abs(won[1] / 20000 - 0.5) < 0.02, `the one who holds the hand out wins {won[1] / 200}%`)

where = "switched off"
SwitchesCore.Set({ Systems = { Emotes = true } })
local before = count("Emotes.Started")
play(ann, DAP)
check(count("Emotes.Started") == before, "it still plays")
SwitchesCore.Set({})

-- ============================== The blast ==============================

local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local EnemiesService = H.require(SERVICES .. "EnemiesService")
local IndexCore = H.require("ReplicatedStorage/GlobalShared/Core/IndexCore")
EnemiesCore.HasModel = function()
	return true
end
EnemiesCore.AimShape = function()
	return vector.create(3, 2, 6)
end
EnemiesCore.ViewSphere = EnemiesCore.AimShape
local held = 0
EnemiesService.HoldDeath = function()
	held += 1
	return true
end
local died: { string } = {}
EnemiesService.OnEnemyDied:Connect(function(_, data)
	table.insert(died, data.Name)
end)

local ordinary
for _, data in DataCore.Enemies.All do
	if not data.IsBoss and data.SpawnWeight > 0 and not data.IsProp and not data.Treasure and not data.IsCreature then
		ordinary = data
		break
	end
end
local bosses = {}
for _, data in DataCore.Enemies.Every do
	if data.IsBoss then table.insert(bosses, data) end
end

for _, boss in bosses do
	for _, share in { 1, 0.93, 0.76, 0.5, 0.26, 0.2 } do
		for _, isMega in { false, true } do
			where = `{if isMega then "mega" else "super"} on {boss.Name} at {share}`
			EnemiesService.ClearAll()
			local _, near = EnemiesService.Spawn(ordinary.Id, vector.create(10, 0, 0), 1, 1, 1)
			local _, far = EnemiesService.Spawn(ordinary.Id, vector.create(300, 0, 0), 1, 1, 1)
			local _, entity = EnemiesService.Spawn(boss.Id, vector.create(30, 0, 0), 1, 1, 1)
			if not entity then
				check(false, "it did not spawn")
				continue
			end
			local max = EnemyWorld:get(entity, Components.MaxHealth)
			EnemyWorld:set(entity, Components.CurrentHealth, max * share)
			-- Held above the next quarter, as BossService holds it.
			local line = math.ceil(share * 4 - 1.001) / 4
			if line > 0 then EnemyWorld:set(entity, Components.HealthStop, line * max * 0.999) end
			held = 0
			table.clear(died)
			EnemiesService.DapBlast(nil, nil, vector.create(0, 0, 0), isMega)
			step(0.05)
			check(EnemyWorld:contains(far), "the far body went at once")
			step(1.4)
			check(not EnemyWorld:contains(near) and not EnemyWorld:contains(far), "some of the crowd is left")
			-- A giant stands in his pool: a mega throws him nowhere, and takes up to two supers' worth, no further than the
			-- phase after his.
			local isRooted = IndexCore.IsGiant(boss.Id)
			local most = if isMega then 0.5001 else 0.2501
			if isMega and not isRooted then
				check(not EnemyWorld:contains(entity), "the boss still stands")
				check(held == 0, "its kill waits for an ending scene")
			elseif share > most - 0.0001 then
				local left = if EnemyWorld:contains(entity)
					then EnemyWorld:get(entity, Components.CurrentHealth) / max
					else 0
				local off = share - left
				check(off > 0.2 and off <= most, `it lost {math.round(off * 1000) / 10}%`)
				check(left >= line - 0.2511, `it went past two phases, to {left}`)
			else
				check(held > 0, "its last quarter does not go through its ending")
			end
		end
	end
end
where = "an ambushing boss"
EnemiesService.ClearAll()
local _, ambusher = EnemiesService.Spawn(bosses[1].Id, vector.create(20, 0, 0), 1, 1, 1)
EnemyWorld:add(ambusher, Tags.Ambush)
EnemiesService.DapBlast(nil, nil, vector.create(0, 0, 0), true)
step(1.5)
check(
	EnemyWorld:contains(ambusher) and EnemyWorld:get(ambusher, Components.CurrentHealth) == 1,
	"it is not sent off at 1 health"
)

print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
