-- GOOBER's lesson on the first piece from a boss (EquipmentCore.GuideOf, EquipmentService), on the real service with the store and
-- the network faked: who is owed it, what EQUIP and leaving half way make of it, its prize
-- (once, only when taught) and that it is over for good.
-- Run after changing it, what a boss gives, or what EQUIP writes:
--   lune run tools/lune/gearguide.luau "$PWD"
local process = require("@lune/process")

local H = require("./harness")(process.args[1])
local Signal = H.require("ReplicatedStorage/Packages/Signal")
local GLOBAL_SERVER = "ServerScriptService/GlobalServer/"

local failures = 0
local function check(ok: any, what: string)
	print(`  {if ok then "ok" else "FAIL"}: {what}`)
	if not ok then
		failures += 1
	end
end

local function clone(value: any): any
	if type(value) ~= "table" then return value end
	local out = {}
	for key, inner in value do
		out[key] = clone(inner)
	end
	return out
end

local nothing
nothing = setmetatable({}, {
	__index = function()
		return nothing
	end,
	__call = function()
		return nothing
	end,
})

local current: any = nil
local changed = Signal.new()
local told: number? = nil
local notes: { string } = {}
local asks: { [string]: any } = {}
H.StubService("Players", {
	GetPlayers = function()
		return {}
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/DatabaseService`, {
	DeepClone = clone,
	OnProfileChanged = changed,
	Get = function()
		return current
	end,
	Update = function(player, mutate)
		local draft = clone(current)
		if mutate(draft) == false then return false end
		current = draft
		changed:Fire(player, current)
		return true
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/PurchasesService`, nothing)
H.Stub(`{GLOBAL_SERVER}Services/AnalyticsEventsService`, nothing)
H.Stub(`{GLOBAL_SERVER}Services/VisitsService`, {
	Note = function(_, text)
		table.insert(notes, text)
	end,
})
local heard = setmetatable({}, {
	__index = function(_, name)
		return {
			Fire = function(_, ...)
				if name == "Sync" then told = select(4, ...) end
			end,
			FireAll = function() end,
		}
	end,
})
local listened = setmetatable({}, {
	__index = function(_, name)
		return {
			On = function(run)
				asks[name] = run
			end,
		}
	end,
})
H.Stub(`{GLOBAL_SERVER}NetworkMeta`, {
	Server = setmetatable({ Equipment = heard }, getmetatable(nothing)),
	Client = setmetatable({ Equipment = listened }, getmetatable(nothing)),
})
H.Stub(`{GLOBAL_SERVER}Network`, { Server = nothing, Client = nothing })

local EquipmentCore = H.require("ReplicatedStorage/GlobalShared/Core/EquipmentCore")
local EquipmentService = H.require(`{GLOBAL_SERVER}Services/EquipmentService`)
local PLAYER = { UserId = 1, Parent = true, Name = "Player" }
local EGuide = EquipmentCore.EGuide
local EGuideTold = EquipmentCore.EGuideTold
local PRIZE = EquipmentCore.LESSON_PRIZE

local function hasPrize(): boolean
	local owned = current.Equipment.CosmeticsOwned
	return owned ~= nil and owned[PRIZE] == true
end

local function id(name: string): number
	return EquipmentCore.ByName[name].Id
end

-- What the client is told as a player with `equipment` loads.
local function start(equipment: any?): number?
	EquipmentService.OnPlayerDisconnected(PLAYER)
	table.clear(notes)
	told = nil
	current = {
		Gems = 0,
		OwnedClasses = {},
		SelectedClass = 0,
		Entitlements = {},
		Loadout = { Owned = {}, Equipped = {} },
		Equipment = equipment,
	}
	EquipmentService.OnDataLoaded(PLAYER)
	return told
end

local function owning(...: string): any
	local owned = {}
	for _, name in { ... } do
		owned[name] = true
	end
	return { Owned = owned, Equipped = {} }
end

print("Who is owed it")
check(start() == EGuide.None, "not a new player")
check(start(owning("Bravo Vest")) == EGuide.None, "not for a mission's piece")
check(start(owning("Trophy Belt")) == EGuide.None, "not for a bundle's piece")
check(start(owning("Spider Legs")) == EGuide.Owed, "whoever holds a boss's piece and wears none")
local dressed = owning("Spider Legs", "Rex Skull")
dressed.Equipped.Head = "Rex Skull"
check(start(dressed) == EGuide.Look, "who wears one already, from its look")
check(start() == EGuide.None and EquipmentService.Grant(PLAYER, EquipmentCore.ByName["Rex Skull"]), "a first piece won")
check(told == EGuide.Owed, "is told at once")

print("Taught")
start(owning("Spider Legs"))
asks.Equip(PLAYER, id("Spider Legs"))
check(current.Equipment.Equipped.Torso == "Spider Legs" and told == EGuide.Look, "EQUIP: on, its look is next")
check(start(clone(current.Equipment)) == EGuide.Look, "left there, it goes on from the look")
asks.Unequip(PLAYER, id("Spider Legs"))
check(told == EGuide.Owed, "taken out again meanwhile, it starts over")
asks.Guide(PLAYER, EGuideTold.Taught)
check(told == EGuide.Owed and not hasPrize(), "no prize with the piece not on")
asks.Equip(PLAYER, id("Spider Legs"))
asks.Guide(PLAYER, EGuideTold.Over)
check(told == EGuide.Look, "not over before its prize")
asks.Guide(PLAYER, EGuideTold.Taught)
check(told == EGuide.Prize and hasPrize(), "taught: the prize is theirs")
check(current.Equipment.New ~= nil and current.Equipment.New[PRIZE] == true, "marked new")
check(
	not EquipmentCore.SlotWith(EquipmentCore.DressOf(current.Equipment).Slots, EquipmentCore.LookByName[PRIZE].Id),
	"and not put on"
)
check(notes[1] == "First boss piece: lesson done" and #notes == 1, "in the visit's log")
asks.Guide(PLAYER, EGuideTold.Taught)
check(told == EGuide.Prize and #notes == 1, "given once")
check(start(clone(current.Equipment)) == EGuide.Prize, "left there, it goes on from the prize")
asks.Guide(PLAYER, EGuideTold.Over)
check(told == EGuide.None and current.Equipment.Guide == "Done" and #notes == 0, "over")
asks.Unequip(PLAYER, id("Spider Legs"))
EquipmentService.Grant(PLAYER, EquipmentCore.ByName["Rex Skull"])
check(told == EGuide.None, "never again, whatever is won after")

print("Skipped")
start(owning("Spider Legs"))
asks.Guide(PLAYER, EGuideTold.Skipped)
asks.Guide(PLAYER, EGuideTold.Skipped)
check(told == EGuide.None and #notes == 1, "over at once, and told of once")
check(not hasPrize() and next(current.Equipment.Equipped) == nil, "nothing given, nothing put on")
asks.Equip(PLAYER, id("Spider Legs"))
asks.Guide(PLAYER, EGuideTold.Taught)
check(told == EGuide.None and not hasPrize(), "and no prize asked for after")
start(owning("Spider Legs"))
asks.Equip(PLAYER, id("Spider Legs"))
asks.Guide(PLAYER, EGuideTold.Taught)
asks.Guide(PLAYER, EGuideTold.Skipped)
check(told == EGuide.None and hasPrize(), "skipped with the prize given: it is kept")

print("A client that asks for what it is not owed")
start(owning("Bravo Vest"))
for _, step in { EGuideTold.Taught, EGuideTold.Over, EGuideTold.Skipped, 0, 9 } do
	asks.Guide(PLAYER, step)
end
check(current.Equipment.Guide == nil and #notes == 0 and not hasPrize(), "changes nothing")
asks.Equip(PLAYER, id("Bravo Vest"))
check(current.Equipment.Guide == nil and told == EGuide.None, "a mission's piece put on is no part of it")
EquipmentService.Grant(PLAYER, EquipmentCore.ByName["Spider Legs"])
check(told == EGuide.Owed, "and the first boss's piece is still taught after it")

print("A closed head")
local head, headset = EquipmentCore.LookByName[PRIZE], EquipmentCore.LookOfPiece[id("Commander Headset")]
local legs = EquipmentCore.LookOfPiece[id("Spider Legs")]
local seen = EquipmentCore.SeenOf({ headset, head, legs })
check(#seen == 2 and seen[1] == head and seen[2] == legs, "hides the head's other looks, and only those")
check(#EquipmentCore.SeenOf({ headset, legs }) == 2, "without it all are drawn")

print(if failures == 0 then "\nall passed" else `\n{failures} failed`)
process.exit(if failures == 0 then 0 else 1)
