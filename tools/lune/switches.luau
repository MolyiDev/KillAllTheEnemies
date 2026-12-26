-- The live switches (MainConfig.json's Disabled: SwitchesCore, SwitchesCatalog), outside the game.
--   lune run tools/lune/switches.luau "$PWD" check '<Disabled as JSON>'   what is wrong in it, a line each, and exit 1;
--                                                                         tools/configs/upload.py asks this first
--   lune run tools/lune/switches.luau "$PWD" names [Kind]                 every name that can be written in it
--   lune run tools/lune/switches.luau "$PWD"                              the test: for every kind, one name off, then
--                                                                         everything that may be, then all back on, and
--                                                                         no draw, stock, pool, boss or loadout may
--                                                                         return what is off, come empty or fail
-- Run the test after adding a kind, a draw or a place that gives something out.
local process = require("@lune/process")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])

local GLOBAL = "ReplicatedStorage/GlobalShared/Core/"
local SwitchesCatalog = H.require(GLOBAL .. "SwitchesCatalog")
local SwitchesCore = H.require(GLOBAL .. "SwitchesCore")

local mode = process.args[2]
if mode == "check" then
	local _, problems = SwitchesCatalog.Resolve(serde.decode("json", process.args[3]))
	for _, problem in problems do
		print(problem)
	end
	process.exit(if #problems > 0 then 1 else 0)
elseif mode == "names" then
	for _, kind in SwitchesCore.KINDS do
		if process.args[3] and string.lower(process.args[3]) ~= string.lower(kind) then continue end
		print(`{kind}: {table.concat(SwitchesCatalog.Names(kind), ", ")}`)
	end
	process.exit(0)
end

local AbilitiesCore = H.require(GLOBAL .. "AbilitiesCore")
local BlackMarketCore = H.require(GLOBAL .. "BlackMarketCore")
local DataCore = H.require(GLOBAL .. "DataCore")
local GunsCore = H.require(GLOBAL .. "GunsCore")
local LoadoutCore = H.require(GLOBAL .. "LoadoutCore")
local MapsCore = H.require(GLOBAL .. "MapsCore")
local MissionsCore = H.require(GLOBAL .. "MissionsCore")
local RelicsCore = H.require(GLOBAL .. "RelicsCore")
local ShopCore = H.require(GLOBAL .. "ShopCore")
local TitlesCore = H.require(GLOBAL .. "TitlesCore")
local UpgradesCore = H.require(GLOBAL .. "UpgradesCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local WeaponPadCore = H.require("ReplicatedStorage/Shared/Core/WeaponPadCore")
local ERarities = H.require("ReplicatedStorage/Types/Enums/ERarities")

local ALL = SwitchesCatalog.ALL
local MAP = MapsCore.LIST[1].Name
local WINDOWS = 400
local checks, failures = 0, 0

local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failures += 1
	if failures <= 40 then print(`FAIL {what}`) end
end

local function set(raw: any): { string }
	local off, problems = SwitchesCatalog.Resolve(raw)
	SwitchesCore.Set(off)
	return problems
end

local function isOn(kind: string, name: string): boolean
	return SwitchesCore.IsOn(kind, name)
end

-- Everything a server or a client works out from the switches, asked for as they ask for it: nothing off may come back,
-- and nothing a run needs may come empty. `what` names the switches in a failure.
local function checkAll(what: string)
	local random = H.Random.new(7)
	local profile: any = { Loadout = { Owned = {}, Equipped = {} }, Level = 1, BossKills = {} }

	-- Waves: every round's pool has something, all of it on (or, with every type off, the one that stands in).
	local ordinary, ordinaryOn = 0, 0
	for _, enemy in DataCore.Enemies.All do
		if enemy.IsBoss or enemy.SpawnWeight <= 0 then continue end
		ordinary += 1
		ordinaryOn += if SwitchesCore.IsEnemyOn(enemy) then 1 else 0
	end
	local pool = {}
	for round = 1, 60 do
		local weight = RoundCore.GetPool(round, MAP, DataCore.Enemies.All, pool)
		check(#pool > 0 and weight > 0, `{what}: wave {round} comes empty`)
		for _ = 1, 20 do
			local enemy = RoundCore.Draw(pool, weight, random:NextNumber())
			check(enemy ~= nil, `{what}: wave {round} drew nothing`)
			if not enemy then continue end
			check(enemy.Enabled, `{what}: wave {round} drew {enemy.Name}, which ships off`)
			check(ordinaryOn == 0 or SwitchesCore.IsEnemyOn(enemy), `{what}: wave {round} drew {enemy.Name}`)
		end
		-- A run's bosses take turns by their number: the one a run killing fast meets on this wave.
		if round % RoundCore.BOSS_EVERY ~= 0 then continue end
		local boss = RoundCore.GetBoss(round // RoundCore.BOSS_EVERY, MAP, DataCore.Enemies.ById)
		check(boss == nil or isOn("Bosses", boss.Name), `{what}: wave {round} brought {if boss then boss.Name else ""}`)
		local isAnyOn = false
		for _, id in MapsCore.LIST[1].Bosses do
			if SwitchesCore.IsEnemyOn(DataCore.Enemies.ById[id]) then isAnyOn = true end
		end
		check((boss ~= nil) == isAnyOn, `{what}: wave {round} has no boss though one is on`)
	end
	check(ordinary > 0, "the map has ordinary types")

	-- Relics and upgrade cards.
	for _, odds in RelicsCore.CHEST_ODDS do
		for _ = 1, 200 do
			local relic = RelicsCore.Roll(odds, random)
			check((relic ~= nil) == RelicsCore.HasAny(), `{what}: a chest held no relic`)
			check(relic == nil or isOn("Relics", relic.Name), `{what}: a chest held {if relic then relic.Name else ""}`)
		end
	end
	local upgradesOn = 0
	for _, data in DataCore.Upgrades.All do
		if isOn("Upgrades", data.Name) then
			upgradesOn += 1
		end
	end
	for _ = 1, 200 do
		local hand = UpgradesCore.Deal(DataCore.Upgrades.All, {}, nil, random)
		check(#hand == math.min(UpgradesCore.HAND_SIZE, upgradesOn), `{what}: a hand of {#hand}`)
		local again = UpgradesCore.Deal(DataCore.Upgrades.All, {}, hand, random)
		for _, card in hand do
			check(isOn("Upgrades", DataCore.Upgrades.ById[card.Id].Name), `{what}: dealt an upgrade that is off`)
		end
		for _, card in again do
			check(isOn("Upgrades", DataCore.Upgrades.ById[card.Id].Name), `{what}: redealt an upgrade that is off`)
		end
	end

	-- The black market: every window's stock on this side, a restock of one's own, its odds.
	for window = 900000, 900000 + WINDOWS do
		local stock = BlackMarketCore.Stock(window)
		for _, gun in stock do
			check(gun.Enabled and isOn("Weapons", gun.Name), `{what}: window {window} hangs {gun.Name}`)
		end
		for index, gun in stock do
			check(table.find(stock, gun) == index, `{what}: window {window} hangs {gun.Name} twice`)
		end
	end
	for seed = 1, 200 do
		for _, name in BlackMarketCore.RestockNames(seed, {}) do
			check(isOn("Weapons", name), `{what}: a restock rolled {name}`)
		end
	end
	profile.BlackMarket = { Window = 1, Stock = {} }
	for _, gun in BlackMarketCore.Pool do
		table.insert(profile.BlackMarket.Stock, gun.Name)
	end
	for _, gun in BlackMarketCore.StockOf(profile, 1) do
		check(isOn("Weapons", gun.Name), `{what}: a restock bought before still hangs {gun.Name}`)
	end
	local odds = BlackMarketCore.Odds()
	local sum = 0
	for _, chance in odds.Each do
		sum += chance
	end
	check(sum < 1e-9 or math.abs(sum - 1) < 1e-6, `{what}: the market's odds add up to {sum}`)
	for _, rarity in { ERarities.Mythic, ERarities.Legendary } do
		check(BlackMarketCore.GuaranteedIn(900000, rarity) >= 0, `{what}: no guarantee worked out`)
	end

	-- What is worn and carried: a tier is never empty, and plays its starter in place of what is off.
	for _, gun in DataCore.Weapons.All do
		local equipped = { [tostring(gun.Tier)] = gun.Name }
		local holds = LoadoutCore.EquippedOf(equipped, gun.Tier)
		local wanted = if isOn("Weapons", gun.Name) then gun else LoadoutCore.Starters[gun.Tier]
		check(holds == wanted, `{what}: a tier picked with {gun.Name} holds {holds.Name}`)
		check(LoadoutCore.PickedOf(equipped, gun.Tier) == gun, `{what}: the save lost its {gun.Name}`)
		check(
			GunsCore.Ladder(equipped)[gun.Tier].Gun == wanted.Id,
			`{what}: the run's ladder does not follow {gun.Name}`
		)
	end
	for tier = 1, LoadoutCore.TIERS do
		check(LoadoutCore.EquippedOf({}, tier) == LoadoutCore.Starters[tier], `{what}: an empty tier {tier}`)
	end
	for _, class in DataCore.Classes.Every do
		local played = AbilitiesCore.PlayedClass(class.Id)
		local wanted = if isOn("Classes", class.Name) then class else DataCore.Classes.ById[AbilitiesCore.DEFAULT_CLASS]
		check(played == wanted, `{what}: {class.Name} is played as {played.Name}`)
	end
	for _, gun in WeaponPadCore.Offers(LoadoutCore.Starters[LoadoutCore.TIERS], {}) do
		check(isOn("Weapons", gun.Name), `{what}: a pad offers {gun.Name}`)
	end

	-- Maps and difficulties: there is always one to play, and a new player can.
	local first = MapsCore.FirstOn()
	check(isOn("Maps", first.Name), `{what}: no map is left`)
	check(MapsCore.IsUnlocked(profile, first.Name), `{what}: a new player cannot play {first.Name}`)
	local isAnyOpen = false
	for _, difficulty in MapsCore.DIFFICULTIES do
		local isOpen = MapsCore.IsDifficultyOpen(profile, first.Name, difficulty)
		if isOpen then isAnyOpen = true end
		check(not isOpen or isOn("Difficulties", difficulty), `{what}: {difficulty} is open`)
		check(isOn("Difficulties", MapsCore.DifficultyOn(difficulty)), `{what}: {difficulty} is played as one off`)
	end
	check(isAnyOpen, `{what}: a new player has no difficulty to play`)

	-- The missions: one off is shut to everybody, and a new player has the first one while its map is on.
	local standing = MissionsCore.StandingOf(profile)
	for _, mission in MissionsCore.STORY do
		local canBePlayed = isOn("Missions", mission.Name) and MapsCore.IsOn(MissionsCore.MapOf(mission))
		local isShut = MissionsCore.LockOf(mission, standing) == "Soon"
		check(isShut == not (mission.Enabled and canBePlayed), `{what}: the mission {mission.Name}`)
	end
	local start = MissionsCore.FirstFor(standing)
	if MapsCore.IsOn(MissionsCore.MapOf(start)) then
		check(MissionsCore.IsOpenBy(start, standing), `{what}: a new player has no mission`)
	end

	-- The shop: nothing on sale that is off or gives something off.
	for _, offer in ShopCore.OFFERS do
		if not ShopCore.IsOnSale(offer) then continue end
		check(isOn("Products", offer.Name), `{what}: {offer.Name} is on sale`)
		for _, content in offer.Contents do
			if content.Kind == "Gun" then
				check(isOn("Weapons", content.Name), `{what}: {offer.Name} sells {content.Name}`)
			end
		end
	end
end

-- What must never move with a switch: what the titles count.
local function goals(): string
	local list = {}
	for _, entry in TitlesCore.TITLES do
		table.insert(list, if entry.Goal then tostring(TitlesCore.TargetOf(entry)) else "")
	end
	return table.concat(list, ",")
end
local goalsBefore = goals()

-- Nothing off: what everything was.
checkAll("nothing off")
local stockBefore = {}
for window = 900000, 900000 + WINDOWS do
	stockBefore[window] = BlackMarketCore.Stock(window)
end

local told = {}
for _, kind in SwitchesCore.KINDS do
	local names = SwitchesCatalog.Names(kind)
	local offCount = 0
	for _, name in names do
		local problems = set({ [kind] = { name } })
		if SwitchesCatalog.KeptWhy(kind, name) or (#names == 1 and kind == "Maps") then
			check(#problems == 1 and isOn(kind, name), `{kind}: {name} must be refused`)
			continue
		end
		check(#problems == 0, `{kind}: {name} was refused: {table.concat(problems, "; ")}`)
		check(not isOn(kind, name), `{kind}: {name} did not go off`)
		offCount += 1
		-- The three every draw reads are checked name by name; a name of the others only as itself.
		if kind == "Products" or kind == "Systems" or kind == "Cosmetics" or kind == "Potions" then continue end
		checkAll(`{kind}/{name}`)
	end
	check(#set({ [kind] = { ALL } }) == 0, `{kind}: all was refused`)
	checkAll(`every one of {kind}`)
	set({})
	table.insert(told, `{kind} {offCount}/{#names}`)
end

-- One weapon off: only its cocoon changes, in its rarity where another is left, and it is back where it hung.
local moved, kept = 0, 0
for _, gun in BlackMarketCore.Pool do
	set({ Weapons = { gun.Name } })
	for window = 900000, 900000 + WINDOWS do
		local before, now = stockBefore[window], BlackMarketCore.Stock(window)
		check(#before == #now, `{gun.Name} off leaves window {window} with {#now} cocoons`)
		for cocoon, was in before do
			if was == gun then
				moved += 1
				kept += if now[cocoon].Rarity == gun.Rarity then 1 else 0
			else
				check(now[cocoon] == was, `{gun.Name} off changes another cocoon of window {window}`)
			end
		end
	end
end
set({})
for window = 900000, 900000 + WINDOWS do
	check(BlackMarketCore.Stock(window) == stockBefore[window], `window {window} is not back as it was`)
end

-- Everything at once, then all of it back on.
local everything = {}
for _, kind in SwitchesCore.KINDS do
	everything[kind] = { ALL }
end
check(#set(everything) == 0, "everything off was refused")
checkAll("everything off")
check(goals() == goalsBefore, "a switch moved what a title asks for")
set({})
checkAll("all back on")

-- What a match's players carry changes only as a run starts.
local gun = DataCore.Weapons.ById[BlackMarketCore.Pool[1].Id]
local equipped = { [tostring(gun.Tier)] = gun.Name }
SwitchesCore.HoldChanges()
set({ Weapons = { gun.Name } })
check(not isOn("Weapons", gun.Name), "mid-run, a weapon off is not sold")
check(LoadoutCore.EquippedOf(equipped, gun.Tier) == gun, "mid-run, a weapon held stays held")
SwitchesCore.Settle()
check(LoadoutCore.EquippedOf(equipped, gun.Tier) ~= gun, "the next run plays the starter")
set({})
SwitchesCore.Settle()
check(LoadoutCore.EquippedOf(equipped, gun.Tier) == gun, "and the run after it is back on plays the weapon")

-- The run's events, through the real EventsService with its nine kinds faked to their names and Data/Events ids: over a
-- long run none that is off comes, whatever is left on keeps coming (one kind alone too), none with all of them off and
-- no wave waits on it, and one switched off as it runs ends at once.
local fs = require("@lune/fs")
local KINDS_DIR = process.args[1] .. "/src/Game/Server/Services/EventsService/Kinds/"
local SERVICES = "ServerScriptService/Server/Services/"
local EEventsIds = H.require("ReplicatedStorage/Types/Enums/Data/EEventsIds")
local TimeCore = { GameClock = 0, IsPaused = false }
local running: any = nil
local come: { [string]: number } = {}
local sunk = 0
for _, file in fs.readDir(KINDS_DIR) do
	local text = fs.readFile(KINDS_DIR .. file)
	local name = string.match(text, '%.Name = "(%w+)"') :: string
	local kind: any = {
		Name = name,
		Group = string.match(text, '%.Group = "(%w+)"'),
		FirstRound = if name == "Treasure" then 1 else 5,
		Events = {},
	}
	for id in string.gmatch(string.match(text, "%.Events = table%.freeze%((%b{})%)") :: string, "EEventsIds%.(%w+)") do
		table.insert(kind.Events, EEventsIds[id])
	end
	check(#kind.Events > 0, `kind {name} names no event`)
	local endsAt = 0
	function kind.Start()
		-- As the treasure picks its body: one of its events that is on.
		for _, id in kind.Events do
			local event = DataCore.Events.ById[id]
			if not isOn("Events", event.Name) then continue end
			running = { Kind = kind, Id = id }
			endsAt = TimeCore.GameClock + 30
			come[event.Name] = (come[event.Name] or 0) + 1
			return true
		end
		return true
	end
	function kind.Running()
		return if running and running.Kind == kind then running.Id else nil
	end
	function kind.Settles()
		return 0
	end
	function kind.Sink()
		if kind.Running() then
			running = nil
			sunk += 1
		end
	end
	kind.Stop = function()
		if kind.Running() then running = nil end
	end
	kind.SendState = function() end
	function kind.Step(now: number)
		if kind.Running() and now >= endsAt then running = nil end
	end
	H.Stub(SERVICES .. "EventsService/Kinds/" .. name, kind)
end
local started: { (round: number) -> () } = {}
local rounds = {
	State = 2,
	Round = 1,
	ERoundState = { Idle = 0, Preparing = 1, Fighting = 2 },
	OnRoundStarted = {
		Connect = function(_, callback)
			table.insert(started, callback)
		end,
	},
	IsBossTime = function()
		return false
	end,
	-- A boss every 20 waves, as a run killing fast meets them.
	IsBossRound = function(round: number)
		return round % 20 == 0
	end,
	HoldBossArrival = function() end,
	HoldRestArrival = function() end,
	IsRestTime = function()
		return false
	end,
}
H.StubService("Players", {
	GetPlayers = function()
		return {}
	end,
})
H.Stub(
	"ServerScriptService/GlobalServer/Network",
	{ Server = { Events = { InPlay = { FireAll = function() end, Fire = function() end } } } }
)
H.Stub(SERVICES .. "RoundService", rounds)
H.Stub("ServerScriptService/Server/Utils/roofSites", {
	HasRoof = function()
		return false
	end,
})
H.Stub(SERVICES .. "UpgradesService", {
	IsPodDue = function()
		return false
	end,
	IsPodOut = function()
		return false
	end,
	HoldForEvent = function() end,
})
H.Stub(GLOBAL .. "TimeCore", TimeCore)
local beats = #H.Heartbeats
H.require(SERVICES .. "EventsService")
local beat = H.Heartbeats[beats + 1]

local function playRun(waves: number): number
	table.clear(come)
	running = nil
	for round = 1, waves do
		rounds.Round = round
		for _, callback in started do
			callback(round)
		end
		for _ = 1, 240 do
			TimeCore.GameClock += 0.25
			beat(0.25)
		end
	end
	local count = 0
	for _, each in come do
		count += each
	end
	return count
end
local usual = playRun(400)
check(usual > 100, `a run of 400 waves has {usual} events`)
for _, event in DataCore.Events.All do
	set({ Events = { event.Name } })
	local count = playRun(400)
	check(come[event.Name] == nil, `{event.Name} came while off`)
	check(count > usual * 0.8, `with {event.Name} off only {count} events come`)
	-- Alone on.
	local others = {}
	for _, other in DataCore.Events.All do
		if other ~= event then table.insert(others, other.Name) end
	end
	set({ Events = others })
	count = playRun(200)
	check(count == (come[event.Name] or 0) and count > 20, `{event.Name} alone came {come[event.Name] or 0} of {count}`)
end
set({ Events = { ALL } })
check(playRun(200) == 0, "an event came with all of them off")
set({})
check(playRun(400) > 100, "events are back")
playRun(30)
for _ = 1, 4000 do
	if running then break end
	TimeCore.GameClock += 0.25
	beat(0.25)
	rounds.Round += 1
	for _, callback in started do
		callback(rounds.Round)
	end
end
check(running ~= nil, "an event runs to be switched off")
if running then
	sunk = 0
	set({ Events = { DataCore.Events.ById[running.Id].Name } })
	check(running == nil and sunk == 1, "an event switched off as it runs ends")
end
set({})

-- What is refused, and what it says.
print("refused:")
for _, raw in
	{
		{ Weapons = { "eye book" } },
		{ Weapons = { "Lich" } },
		{ Weapons = { "Minigun" } },
		{ Classes = { "Human" } },
		{ Enemies = { "Gold Enemy" } },
		{ Enemies = { "Spider Queen" } },
		{ Maps = SwitchesCatalog.Names("Maps") },
		{ Difficulties = { "Normal", "Hard", "Nightmare", "Hell" } },
		{ Guns = { "Eye Book" } },
		{ Weapons = "Eye Book" },
	} :: { any }
do
	local problems = set(raw)
	check(#problems == 1, "one problem each")
	print("  " .. table.concat(problems, "; "))
end
check(#set({ Weapons = { "Nope", "Eye Book" } }) == 1, "a wrong name is told")
check(not isOn("Weapons", "Eye Book"), "and the right one beside it still goes off")
set(nil)
check(isOn("Weapons", "Eye Book"), "no config: everything on")

print(`kinds (may go off / names): {table.concat(told, ", ")}`)
print(`market: {moved} cocoons stood in for over {WINDOWS + 1} windows, {kept} of them in the same rarity`)
print(`events: {usual} in a run of 400 waves with nothing off`)
print(`{checks} checks, {failures} failed`)
process.exit(if failures > 0 then 1 else 0)
