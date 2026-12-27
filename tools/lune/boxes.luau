-- The cosmetic boxes, through the real BoxesCore and BoxesService (the store, the network and the policy faked): the
-- odds shown are the odds drawn, in every state a promise puts them in; whole players, from the first opening to the
-- box complete, for both promises, what a box gives back and how long it takes; and every way an opening is paid for,
-- refused or cut short. Run from the repo root, after changing either, a box's data or what a snack does: lune run
-- tools/lune/boxes.luau "$PWD" [draws a state, 1000000 in all] [players, 4000]
local process = require("@lune/process")
local ROOT = process.args[1]
local DRAWS = tonumber(process.args[2]) or 1_000_000
local PLAYERS = tonumber(process.args[3]) or 4000
local H = require("./harness")(ROOT)
local boxTimes = require("../../src/Lobby/Client/Utils/cosmeticBox/boxTimes")

local failures, checks = 0, 0
local function check(isTrue: any, what: string)
	checks += 1
	if isTrue then return end
	failures += 1
	if failures <= 30 then print(`FAILED: {what}`) end
end
local function deepClone(value: any): any
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value do
		copy[key] = deepClone(inner)
	end
	return copy
end

-- ============================== The data, as it is once the box is out

local real = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local shipped = #real.Boxes.All
local function out(collection: any): any
	local every, byId = {}, {}
	for index, data in collection.Every do
		local copy = table.clone(data)
		copy.Enabled = true
		every[index] = copy
		byId[copy.Id] = copy
	end
	return { ById = byId, All = every, Every = every }
end
local DataCore = table.clone(real)
DataCore.Boxes = out(real.Boxes)
DataCore.Cosmetics = out(real.Cosmetics)
H.Forget()
H.Stub("ReplicatedStorage/GlobalShared/Core/DataCore", DataCore)
local BoxesCore = H.require("ReplicatedStorage/GlobalShared/Core/BoxesCore")
local SwitchesCore = H.require("ReplicatedStorage/GlobalShared/Core/SwitchesCore")
local PrizesCore = H.require("ReplicatedStorage/GlobalShared/Core/PrizesCore")
local random = H.Random.new(20261225)

local box = DataCore.Boxes.Every[1]
local looks = BoxesCore.LooksOf(box)
local function ownAll(but: { [string]: boolean }?): { [string]: boolean }
	local owned = {}
	for _, list in looks do
		for _, name in list do
			if not but or not but[name] then owned[name] = true end
		end
	end
	return owned
end
local MYTHIC = { ["Fox Ears"] = true, ["Nine Tails"] = true, ["Ghost Fox"] = true }

-- ============================== The odds shown are the odds drawn

local STATES = {
	{ Name = "a new player", Save = { Openings = 0, Fill = 0, Stars = 0 }, Owned = {} },
	{ Name = "all but the Mythic owned", Save = { Openings = 90, Fill = 40, Stars = 2 }, Owned = ownAll(MYTHIC) },
	{ Name = "the bar full", Save = { Openings = 70, Fill = 99, Stars = 1 }, Owned = {} },
	{ Name = "four stars", Save = { Openings = 200, Fill = 10, Stars = 4 }, Owned = {} },
	{ Name = "four stars, the bar full", Save = { Openings = 260, Fill = 100, Stars = 4 }, Owned = {} },
	{
		Name = "four stars, the Mythic owned",
		Save = { Openings = 300, Fill = 5, Stars = 4 },
		Owned = table.clone(MYTHIC),
	},
}
local each = math.ceil(DRAWS / #STATES)
print(`The odds, {each} draws a state (the percent shown, then drawn):`)
for _, state in STATES do
	local chances = BoxesCore.Chances(box, looks, state.Save, state.Owned)
	local counts, total = table.create(#box.Prizes, 0), 0
	for _, chance in chances do
		total += chance
	end
	check(math.abs(total - 1) < 1e-9, `{state.Name}: the chances add up to {total}`)
	for _ = 1, each do
		counts[BoxesCore.Open(box, looks, table.clone(state.Save), state.Owned, random).Prize] += 1
	end

	local shown, drawn, order = {}, {}, {}
	for index, prize in box.Prizes do
		local expected = chances[index] * each
		-- Five deviations: one prize in two million strays past it by chance.
		check(
			math.abs(counts[index] - expected) <= 5 * math.sqrt(expected * (1 - chances[index])) + 1e-9,
			`{state.Name}: {prize.Name} drawn {counts[index]} times for {expected}`
		)
		if not shown[prize.Rarity] then table.insert(order, prize.Rarity) end
		shown[prize.Rarity] = (shown[prize.Rarity] or 0) + 100 * chances[index]
		drawn[prize.Rarity] = (drawn[prize.Rarity] or 0) + 100 * counts[index] / each
	end
	local words = {}
	for index, rarity in order do
		words[index] = string.format("%s %.3g %.3f", rarity, shown[rarity], drawn[rarity])
	end
	print(string.format("  %-30s %s", state.Name, table.concat(words, " | ")))
end

-- ============================== Whole players, to the box complete

local firstLegendary, firstMythic, whole = {}, {}, {}
local back, opened, byLuck = 0, 0, 0
local longestLegendary, mostLegendaries = 0, 0
for _ = 1, PLAYERS do
	local save, owned = BoxesCore.Empty(), {}
	local since, legendaries, hasMythic, legendaryAt = 0, 0, false, nil
	while not BoxesCore.IsComplete(looks, owned) do
		local left, stars = BoxesCore.LeftToLegendary(save), save.Stars
		local result = BoxesCore.Open(box, looks, save, owned, random)
		local prize = box.Prizes[result.Prize]
		opened += 1
		since += 1
		back += result.Back
		check(
			(#result.Looks == 0) == (result.Back > 0),
			"an opening gives something new or Gems, never both or neither"
		)
		check(not prize.IsOneLook or #result.Looks <= 1, `{prize.Name} gave more than one look`)
		for _, name in result.Looks do
			check(not owned[name], `{name} given twice`)
			owned[name] = true
		end
		if prize.Rarity == "Legendary" or (prize.Rarity == "Mythic" and stars == 4 and not hasMythic) then
			longestLegendary = math.max(longestLegendary, since)
			since = 0
			legendaries += 1
			check(save.Fill == 0, "a Legendary did not empty the bar")
			legendaryAt = legendaryAt or save.Openings
		else
			check(left > 1, "the bar was full and no Legendary came")
			check(save.Fill > 0, "the bar was emptied by something else")
		end
		if prize.Rarity == "Mythic" and not hasMythic then
			hasMythic = true
			table.insert(firstMythic, save.Openings)
			mostLegendaries = math.max(mostLegendaries, legendaries)
			if stars < 4 then
				byLuck += 1
				check(save.Stars == stars, "a Mythic by luck took a star")
			end
		end
		if save.Openings > 5000 then break end
	end
	check(BoxesCore.IsComplete(looks, owned), "a box was never complete")
	table.insert(firstLegendary, legendaryAt or 0)
	table.insert(whole, save.Openings)
end
local function at(list: { number }, share: number): number
	table.sort(list)
	return list[math.max(1, math.ceil(#list * share))]
end
print(`\n{PLAYERS} players to the box complete:`)
print(`  a Legendary: half by opening {at(firstLegendary, 0.5)}, never more than {longestLegendary} apart`)
print(
	`  the Mythic: half by {at(firstMythic, 0.5)}, all by {at(firstMythic, 1)}; {string.format(
		"%.0f",
		100 * byLuck / PLAYERS
	)}% by luck, the rest as the {mostLegendaries}th Legendary at the latest`
)
print(`  everything: half by {at(whole, 0.5)}, 9 in 10 by {at(whole, 0.9)}, all by {at(whole, 1)}`)
print(string.format("  Gems back: %.0f of %d an opening", back / opened, box.Price))
check(longestLegendary <= BoxesCore.BAR, `{longestLegendary} openings between two Legendaries`)
check(mostLegendaries <= BoxesCore.MYTHIC_EVERY, `the Mythic came after {mostLegendaries} Legendaries`)
check(back / opened < 0.5 * box.Price, "the box pays back half of its price")
local worst = 0
for rarity, share in BoxesCore.ODDS do
	worst += share / 100 * BoxesCore.BACK[rarity]
end
check(worst < box.Price / 2, `with everything owned an opening would pay {worst} back`)

-- ============================== The service

local profiles, changed, listeners, told, sources = {}, {}, {}, {}, {}
local DatabaseService = { OnProfileChanged = {
	Connect = function(_, fn)
		table.insert(changed, fn)
	end,
} }
function DatabaseService.Get(player)
	return profiles[player]
end
function DatabaseService.Update(player, mutate)
	local old = profiles[player]
	if not old then return false end
	local draft = deepClone(old)
	if mutate(draft) == false then return false end
	profiles[player] = draft
	for _, fn in changed do
		fn(player, draft, old)
	end
	return true
end
local boxesNet = setmetatable({}, {
	__index = function(_, name: string)
		return {
			On = function(fn)
				listeners[name] = fn
			end,
			Fire = function(_, ...)
				told[name] = { ... }
			end,
			FireExcept = function(...)
				told[name] = { ... }
			end,
			FireAll = function(...)
				told[name] = { ... }
			end,
		}
	end,
})
-- What the chat is told waits for the show: kept here, run by hand. What goes to the other lobbies, and who hears them.
local later, published, hear = {}, {}, nil
local laterIn = 0
H.StubService("MessagingService", {
	PublishAsync = function(_, _, message)
		table.insert(published, message)
	end,
	SubscribeAsync = function(_, _, fn)
		hear = fn
	end,
})
local isRestricted = false
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", { Server = { Boxes = boxesNet }, Client = { Boxes = boxesNet } })
H.Stub("ServerScriptService/GlobalServer/Services/DatabaseService", DatabaseService)
H.Stub("ServerScriptService/GlobalServer/Services/EquipmentService", {
	GiveCosmetic = function(profile, name)
		profile.Equipment = profile.Equipment or { Owned = {} }
		profile.Equipment.CosmeticsOwned = profile.Equipment.CosmeticsOwned or {}
		profile.Equipment.CosmeticsOwned[name] = true
	end,
})
H.Stub("ServerScriptService/GlobalServer/Services/ShopService", {
	IsRandomRestricted = function()
		return isRestricted
	end,
})
H.Stub("ServerScriptService/GlobalServer/Services/AnalyticsEventsService", {
	SetSource = function(_, source, item)
		table.insert(sources, `{source}:{item}`)
	end,
})
H.Task = setmetatable({
	delay = function(seconds, fn)
		table.insert(later, fn)
		laterIn = seconds
	end,
}, { __index = H.Task })
H.Rewrite["ServerScriptService/Server/Services/BoxesService"] = function(source: string): string
	return (string.gsub(source, "game%.JobId", '"this lobby"'))
end
H.Replace("ServerScriptService/Server/Services/BoxesService", `{ROOT}/src/Lobby/Server/Services/BoxesService.luau`)
local BoxesService = H.require("ServerScriptService/Server/Services/BoxesService")
local prizes = H.require("ServerScriptService/GlobalServer/Utils/prizes")

local player = { UserId = 77, DisplayName = "Opener" }
-- A profile holding this, loaded into the lobby.
local function join(gems: number, free: number?, bought: number?): any
	profiles[player] = { Gems = gems, Level = 1, Xp = 0, Entitlements = {}, Loadout = { Owned = {}, Equipped = {} } }
	if free then
		profiles[player].Boxes = {}
		profiles[player].Snacks = { Free = free, Bought = bought or 0 }
	end
	table.clear(told)
	table.clear(sources)
	BoxesService.OnDataLoaded(player)
	return profiles[player]
end
-- Presses for `count`, and what was answered: how many opened, snacks, Gems.
local function press(count: number, id: number?): (number, number, number)
	told.Opened = nil
	listeners.Open(player, id or box.Id, count)
	local answer = told.Opened
	check(answer ~= nil, `a press for {count} was never answered`)
	return #answer[4], answer[2], answer[3]
end
local function paidBack(): number
	local sum = 0
	for _, result in told.Opened[4] do
		sum += result.Back
	end
	return sum
end
local function counted(): number
	local save = profiles[player].Boxes[box.Name]
	return if save then save.Openings else 0
end

-- The first is free, once.
join(500)
check(profiles[player].Snacks.Free == 1, "a new player got no free snack")
check(told.State and told.State[1] == 1 and told.State[2] == 0, "the free snack was not told")
BoxesService.OnDataLoaded(player)
check(profiles[player].Snacks.Free == 1, "the free snack was given twice")
local count, snacks, gems = press(1)
check(count == 1 and snacks == 1 and gems == 0, "the free opening was not a snack's")
check(profiles[player].Gems == 500 + paidBack() and profiles[player].Snacks.Free == 0, "the free opening took Gems")
check(told.State[1] == 0 and told.State[3][1].Openings == 1, "the counts were not told after it")
check(sources[#sources] == "Box:Animal Box", `the source was {sources[#sources]}`)
BoxesService.OnDataLoaded(player)
check(profiles[player].Snacks.Free == 0, "a free snack came again to somebody who used it")
count = press(1)
check(count == 0 and profiles[player].Gems < 1000, "a box opened with too few Gems")

-- Snacks first, up to those held; Gems for the whole number once there are none.
join(20000, 2, 1)
count, snacks, gems = press(5)
check(
	count == 3 and snacks == 3 and gems == 0,
	`three snacks and x5 opened {count} for {snacks} snacks and {gems} Gems`
)
check(profiles[player].Gems == 20000 + paidBack(), "snacks and Gems were taken in one press")
local before = profiles[player].Gems
count, snacks, gems = press(5)
check(count == 5 and snacks == 0 and gems == 5000, `x5 with no snack opened {count} for {gems} Gems`)
check(profiles[player].Gems == before - 5000 + paidBack(), "the Gems of x5 are wrong")
check(counted() == 8, `eight openings counted as {counted()}`)
join(9999, 0)
check(press(10) == 0 and profiles[player].Gems == 9999 and counted() == 0, "x10 opened with the Gems of nine")

-- What a client may send.
for _, wrong in { 0, 255 } do
	join(1000000, 0)
	count = press(wrong)
	check(count == (if wrong == 0 then 0 else 10), `asked for {wrong}, {count} opened`)
end
join(1000000, 5)
check(press(1, 200) == 0 and profiles[player].Snacks.Free == 5, "a box that is not there opened")
profiles[player] = nil
check(press(1) == 0, "a player with no profile opened one")

-- Restricted: only snacks nobody paid for, and never Gems.
isRestricted = true
join(1000000, 2, 30)
count, snacks = press(10)
check(count == 2 and snacks == 2, `restricted, with 2 free of 32 snacks, opened {count}`)
check(profiles[player].Snacks.Bought == 30, "a restricted player's bought snacks were eaten")
before = profiles[player].Gems
check(press(1) == 0 and profiles[player].Gems == before, "restricted, a box opened with bought snacks or Gems")
isRestricted = false
count, snacks = press(10)
check(count == 10 and profiles[player].Snacks.Bought == 20, "bought snacks do not open a box elsewhere")

-- Complete before the last of a press: only what opened is paid for, then it never opens again.
join(1000000, 0)
profiles[player].Equipment = { Owned = {}, CosmeticsOwned = ownAll({ ["Toad Hat"] = true }) }
local spent, rounds = 0, 0
repeat
	before = profiles[player].Gems
	count, _, gems = press(10)
	spent += gems
	rounds += 1
	check(gems == count * box.Price, `{count} openings cost {gems}`)
	check(profiles[player].Gems == before - gems + paidBack(), "the Gems of a press cut short are wrong")
until count < 10 or rounds > 200
check(BoxesCore.IsComplete(looks, profiles[player].Equipment.CosmeticsOwned), "it stopped before the box was complete")
before = deepClone(profiles[player])
check(press(10) == 0 and press(1) == 0, "a complete box opened")
check(
	profiles[player].Gems == before.Gems and counted() == before.Boxes[box.Name].Openings,
	"a complete box took something"
)

-- The live switches.
join(1000000, 3)
SwitchesCore.Set({ Boxes = { [box.Name] = true } })
check(press(1) == 0 and profiles[player].Snacks.Free == 3, "a box switched off opened")
SwitchesCore.Set({ Cosmetics = { ["Snake Body"] = true, ["Ghost Fox"] = true, ["Snow Cat Ears"] = true } })
local limited = BoxesCore.LooksOf(box)
local chances, sum = BoxesCore.Chances(box, limited, BoxesCore.Empty(), {}), 0
for index, prize in box.Prizes do
	sum += chances[index]
	if prize.Name == "Snake Body" or prize.Name == "Nine Tails" then
		check(chances[index] == 0, `{prize.Name} can be drawn with a part of it switched off`)
	end
end
check(math.abs(sum - 1) < 1e-9, `with pieces off the chances add up to {sum}`)
for _ = 1, 30 do
	press(10)
end
local got = profiles[player].Equipment.CosmeticsOwned
check(
	not got["Snake Body"] and not got["Ghost Fox"] and not got["Fox Ears"] and not got["Snow Cat Ears"],
	"a piece switched off was given"
)
SwitchesCore.Set({})

-- What everybody else is shown of an opening, and what the chats hear: the best new prize of a press, an Epic in this
-- lobby alone, a Legendary or a Mythic in every one, and only once its show is over.
BoxesService.OnStart()
check(hear ~= nil, "the other lobbies are not listened to")
join(1000000000, 0)
press(3)
check(
	told.Shown and told.Shown[1] == player and told.Shown[2] == 77 and told.Shown[3] == box.Id,
	"the others were not told whose opening it is"
)
check(told.Shown[4] == told.Opened[4] and #told.Shown[4] == 3, "the others were told of other prizes")
check(told.Shown[5] == 0 and told.Shown[6] == false, "an opening with Gems was told as snacks', or as hurried")
profiles[player].Entitlements.BoxSkip = true
profiles[player].Snacks = { Free = 2, Bought = 0 }
press(2)
check(told.Shown[5] == 2 and told.Shown[6] == true, "two snacks with AUTO SKIP were told as something else")
told.Shown = nil
press(0)
check(told.Shown == nil, "a press refused was shown to the others")

local RANKS = { Epic = 1, Legendary = 2, Mythic = 3 }
local heard = { 0, 0, 0 }
for _ = 1, 40 do
	join(1000000000, 0)
	for _ = 1, 30 do
		table.clear(later)
		table.clear(published)
		told.Announced = nil
		if press(10) == 0 then break end
		local rank, place = 0, 0
		for _, result in told.Opened[4] do
			local its = RANKS[box.Prizes[result.Prize].Rarity] or 0
			if #result.Looks > 0 and its > rank then
				rank, place = its, result.Prize
			end
		end
		check(told.Announced == nil and #published == 0, "a prize was told of before its show was over")
		check(#later == (if rank > 0 then 1 else 0), `{#later} lines for a best new rank of {rank}`)
		for _, fn in later do
			fn()
		end
		if rank == 0 then continue end
		heard[rank] += 1
		local line = told.Announced
		check(
			line and line[1] == "Opener" and line[2] == box.Id and line[3] == place,
			"the chat was told of another prize"
		)
		check(#published == (if rank >= 2 then 1 else 0), `rank {rank} went to the other lobbies {#published} times`)
	end
end
check(heard[1] > 0 and heard[2] > 0 and heard[3] > 0, `told of {table.concat(heard, ", ")}: one kind never came`)
-- Its line waits for the show: the prize out (boxTimes), the little one's way out of the big box before it, and the
-- others gathered in before it is held up (BoxesController/Crowd).
local function shownBy(rarity: string, count: number, snacks: number, isHurried: boolean): number
	local rarities = table.create(count, "Common")
	rarities[count] = rarity
	local isQuick = isHurried and rarity == "Epic"
	local beats = if count > 1 or isQuick then boxTimes.OfMany(rarities, isQuick) else boxTimes.Of(rarity)
	return boxTimes.Fed(beats, snacks, isQuick).OutAt + 0.87 + (if count > 1 then 0.9 else 0.4)
end
for _, isHurried in { false, true } do
	for _, count in { 1, 5, 10 } do
		local seen = {}
		for _ = 1, 4000 do
			if seen.Epic and seen.Legendary and seen.Mythic then break end
			if (seen.Presses or 0) % 25 == 0 then
				join(1000000000, 0)
				if isHurried then profiles[player].Entitlements.BoxSkip = true end
			end
			seen.Presses = (seen.Presses or 0) + 1
			table.clear(later)
			if press(count) ~= count or #later == 0 then continue end
			later[1]()
			local rarity = box.Prizes[told.Announced[3]].Rarity
			seen[rarity] = true
			for _, snacks in { 0, count } do
				local by = shownBy(rarity, count, snacks, isHurried)
				check(
					laterIn >= by and laterIn < by + 5,
					`{rarity} of {count}{if isHurried then " with AUTO SKIP" else ""}: held up at {by}, told of at {laterIn}`
				)
			end
		end
		check(seen.Epic and seen.Legendary, `x{count}: no Epic or no Legendary to time`)
	end
end
local great = published[1] or { Name = "Opener", Box = box.Id, Prize = 1, From = "this lobby" }
for what, data in
	{
		["this lobby's own"] = { Name = "Opener", Box = box.Id, Prize = 1, From = "this lobby" },
		["a box that is not there"] = { Name = "Else", Box = 200, Prize = 1, From = "another" },
		["a prize that is not there"] = { Name = "Else", Box = box.Id, Prize = 99, From = "another" },
		["no name"] = { Box = box.Id, Prize = 1, From = "another" },
		["no table"] = "junk",
	} :: { [string]: any }
do
	told.Announced = nil
	hear({ Data = data })
	check(told.Announced == nil, `the chat repeated a message with {what}`)
end
told.Announced = nil
hear({ Data = { Name = "Else", Box = great.Box, Prize = great.Prize, From = "another" } })
check(told.Announced and told.Announced[1] == "Else", "another lobby's great prize was not told of")
print(`\nTold of in the chat: {heard[1]} Epic, {heard[2]} Legendary, {heard[3]} Mythic`)

-- Snacks as a prize: the limit, what is over it, and one paid for.
local function given(free: number, bought: number, amount: number, context: any?): any
	local profile = join(0, free, bought)
	local paid = prizes.Grant(profile, { PrizesCore.Snacks(amount) }, context)
	return { Free = profile.Snacks.Free, Bought = profile.Snacks.Bought, Gems = profile.Gems, Paid = paid }
end
local one = given(3, 0, 2)
check(one.Free == 5 and one.Gems == 0, "two free snacks were not two snacks")
one = given(40, 9, 2)
check(one.Free == 41 and one.Gems == 1000, `at 49 of 50, two free snacks came as {one.Free - 40} and {one.Gems} Gems`)
check(one.Paid.Gems == 1000 and PrizesCore.AmountOf(one.Paid.Prizes, "Snacks") == 1, "the receipt tells another count")
one = given(50, 0, 1)
check(one.Free == 50 and one.Gems == 1000, "a snack past the limit was lost or kept")
one = given(50, 0, 38, { IsPaid = true })
check(one.Bought == 38 and one.Gems == 0, "snacks paid for were turned away")
one = given(0, 0, 3, { IsPaid = true, IsRandomRestricted = true })
check(one.Bought == 0 and one.Free == 0 and one.Gems == 3000, "restricted, snacks paid for were not their Gems")

-- As it ships now, in a place players are in: with no box out, nobody is given or told anything.
if shipped == 0 then
	H.StubService("RunService", {
		IsStudio = function()
			return false
		end,
	})
	H.Forget()
	H.Stub("ReplicatedStorage/GlobalShared/Core/DataCore", real)
	table.clear(changed)
	local Off = H.require("ServerScriptService/Server/Services/BoxesService")
	profiles[player] = { Gems = 1000000 }
	table.clear(told)
	Off.OnDataLoaded(player)
	check(profiles[player].Snacks == nil and profiles[player].Boxes == nil, "a snack was given with no box out")
	DatabaseService.Update(player, function(profile)
		profile.Snacks = { Free = 1, Bought = 0 }
		return true
	end)
	check(told.State == nil, "a client with no box was told of its snacks")
	check(press(1) == 0 and profiles[player].Gems == 1000000, "a box kept from players opened for one")
	-- The console opens it all the same, and names itself.
	table.clear(sources)
	local result = Off.Open(player, real.Boxes.Every[1], 10, true)
	check(result and #result.Results == 1, "the console did not open a box kept from players")
	check(sources[1] == "Console:Animal Box", `the console's source was {sources[1]}`)
end

print(`\n{checks} checks, {failures} failed`)
if failures > 0 then process.exit(1) end
