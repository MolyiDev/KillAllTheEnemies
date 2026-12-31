-- Headless check that nothing given is put on by itself, through the real EquipmentService: a crown, a bundle's cosmetic
-- and a piece are only marked New and told of (Equipment.Unseen, before the Sync and Looks that hold them); a receipt's
-- EQUIP puts them on, one leaderboard's prize in the place of another's, and nothing not owned; a crown lost and won back
-- stays off; the daily rewards' piece and ride go on by EQUIP too; what the classes screen has shown is new no more; a
-- piece taken out, or replaced, takes its look off with it. Run after changing what a grant, EQUIP, UNEQUIP or Seen does.
--   lune run tools/lune/newlooks.luau "$PWD"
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
local events: { string } = {}
local unseen: { number } = {}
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
H.Stub(`{GLOBAL_SERVER}Services/VisitsService`, { Note = function() end })
H.Stub(`{GLOBAL_SERVER}Services/PurchasesService`, nothing)
H.Stub(`{GLOBAL_SERVER}Services/AnalyticsEventsService`, nothing)
local heard = setmetatable({}, {
	__index = function(_, name)
		return {
			Fire = function(_, ids)
				table.insert(events, name)
				if name == "Unseen" then unseen = ids end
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
local prizes = H.require(`{GLOBAL_SERVER}Utils/prizes`)
H.Replace(
	"ReplicatedStorage/Shared/Core/DailyRewardsCore",
	`{process.args[1]}/src/Lobby/Shared/Core/DailyRewardsCore.luau`
)
local DailyRewardsCore = H.require("ReplicatedStorage/Shared/Core/DailyRewardsCore")
local PLAYER = { UserId = 1, Parent = true, Name = "Player" }
local HOLD = 24 * 60 * 60

local function look(name: string): any
	return EquipmentCore.LookByName[name] or error(`no look {name}`)
end

local function start(equipment: any?)
	EquipmentService.OnPlayerDisconnected(PLAYER)
	current = {
		Gems = 0,
		OwnedClasses = {},
		SelectedClass = 0,
		Entitlements = {},
		Loadout = { Owned = {}, Equipped = {} },
		Equipment = equipment,
	}
	EquipmentService.OnDataLoaded(PLAYER)
	table.clear(events)
end

local function isDrawn(name: string): boolean
	return EquipmentCore.SlotWith(EquipmentCore.DressOf(EquipmentCore.SaveOf(current.Equipment)).Slots, look(name).Id)
		~= nil
end

local function isUnseen(name: string): boolean
	return table.find(unseen, look(name).Id) ~= nil
end

local function hold(name: string, now: number): boolean
	return EquipmentService.HoldCosmetic(PLAYER, look(name).Cosmetic, now + HOLD, 900)
end

print("A crown won")
start()
check(hold("Kills Crown", 0) and hold("Kills Aura", 0), "given")
check(not isDrawn("Kills Crown") and not isDrawn("Kills Aura"), "neither is put on")
check(isUnseen("Kills Crown") and isUnseen("Kills Aura"), "both told as unseen")
check((table.find(events, "Unseen") or 99) < (table.find(events, "Looks") or 0), "Unseen comes before Looks")

print("EQUIP")
asks.PutOn(PLAYER, { look("Kills Crown").Id, look("Kills Aura").Id, look("Lich Aura").Id })
check(isDrawn("Kills Crown") and isDrawn("Kills Aura"), "the crown and its aura are on")
check(not isDrawn("Lich Aura"), "a look not owned is not")
check(#unseen == 0 and current.Equipment.New == nil, "neither is new any more")

print("#1 on both boards")
hold("Grand Crown", 0)
hold("Grand Aura", 0)
check(isDrawn("Kills Crown") and not isDrawn("Grand Crown"), "the crown worn stays")
asks.PutOn(PLAYER, { look("Grand Crown").Id, look("Grand Aura").Id })
check(isDrawn("Grand Crown") and isDrawn("Grand Aura"), "EQUIP puts the grand ones on")
check(not isDrawn("Kills Crown") and not isDrawn("Kills Aura"), "in the place of the kills ones")

print("Lost and won back")
EquipmentService.ReleaseCosmetic(PLAYER, look("Grand Crown").Cosmetic, 2 * HOLD)
check(not isDrawn("Grand Crown"), "taken off with it")
hold("Grand Crown", 2 * HOLD)
check(not isDrawn("Grand Crown") and isUnseen("Grand Crown"), "won back: off, and new")

print("Seen")
asks.Seen(PLAYER, { look("Grand Crown").Id, 255, 0 })
check(not isUnseen("Grand Crown") and not isDrawn("Grand Crown"), "new no more, and still off")

print("Every head slot full")
start()
for _, name in { "Horns", "Witch Hat", "Donor Shades", "Kills Crown" } do
	EquipmentService.GiveCosmetic(current, name)
end
asks.PutOn(PLAYER, { look("Horns").Id, look("Witch Hat").Id, look("Donor Shades").Id })
check(isDrawn("Horns") and isDrawn("Witch Hat") and isDrawn("Donor Shades"), "three worn")
asks.PutOn(PLAYER, { look("Kills Crown").Id })
check(isDrawn("Kills Crown"), "EQUIP still puts the crown on")

print("A bundle's and a boss's")
start()
EquipmentService.GivePiece(current, "Mini GOOBER")
EquipmentService.GiveCosmetic(current, "Glide")
changed:Fire(PLAYER, current)
check(isUnseen("Mini GOOBER") and isUnseen("Glide") and not isDrawn("Glide"), "both new, the movement not on")
check(current.Equipment.Equipped.Accessory == nil, "the piece is in no slot")
asks.PutOn(PLAYER, { look("Mini GOOBER").Id, look("Glide").Id })
check(
	current.Equipment.Equipped.Accessory == "Mini GOOBER" and isDrawn("Mini GOOBER") and isDrawn("Glide"),
	"EQUIP: both on"
)
check(EquipmentService.Grant(PLAYER, look("Rex Skull").Piece) and isUnseen("Rex Skull"), "a boss's piece is new")
asks.Equip(PLAYER, look("Rex Skull").Id)
check(not isUnseen("Rex Skull"), "put on by hand: new no more")
EquipmentService.GiveCosmetic(current, "Glide")
check(current.Equipment.New == nil, "given again: not new")

print("UNEQUIP")
local function gear(looks: any?): any
	return {
		Owned = { ["Rex Skull"] = true, ["Queen's Fangs"] = true },
		Equipped = { Head = "Rex Skull" },
		CosmeticsOwned = { ["Kills Crown"] = true },
		Looks = looks,
	}
end
start(gear())
asks.Unequip(PLAYER, look("Rex Skull").Id)
check(current.Equipment.Equipped.Head == "" and not isDrawn("Rex Skull"), "never dressed: its look goes with it")
check(current.Equipment.Looks == nil, "and the save still follows its pieces")
start(gear({ Head1 = "Kills Crown", Head2 = "Rex Skull" }))
asks.Unequip(PLAYER, look("Rex Skull").Id)
check(not isDrawn("Rex Skull") and isDrawn("Kills Crown"), "dressed by hand: its look goes, the crown stays")
start(gear({ Head1 = "Rex Skull", Head2 = "Queen's Fangs" }))
asks.Equip(PLAYER, look("Queen's Fangs").Id)
check(isDrawn("Queen's Fangs") and not isDrawn("Rex Skull"), "replaced by one drawn already: the old look goes")
start(gear({ Head1 = "Rex Skull", Head2 = "Queen's Fangs" }))
asks.Unequip(PLAYER, look("Rex Skull").Id)
check(isDrawn("Queen's Fangs") and not isDrawn("Rex Skull"), "a look worn alone, never equipped, stays")
start(gear({ Head1 = "Rex Skull", Head2 = "Kills Crown" }))
asks.Equip(PLAYER, look("Queen's Fangs").Id)
check(
	current.Equipment.Looks.Head1 == "Queen's Fangs" and isDrawn("Kills Crown"),
	"replaced: the new look where the old was"
)
start(gear())
EquipmentService.Take(PLAYER, look("Rex Skull").Piece)
check(not isDrawn("Rex Skull") and current.Equipment.Looks == nil, "taken back: off, and still follows its pieces")
start(gear({ Head1 = "Queen's Fangs" }))
EquipmentService.Take(PLAYER, look("Queen's Fangs").Piece)
check(
	not isDrawn("Queen's Fangs") and current.Equipment.Equipped.Head == "Rex Skull",
	"taken back undrawn: the slot stays"
)

print("A day's prize")
for day = 1, DailyRewardsCore.DAYS do
	local top = DailyRewardsCore.TopOf(day)
	if not top or top.Kind == "Gun" then continue end
	start()
	prizes.Grant(current, DailyRewardsCore.REWARDS[day])
	check(
		DailyRewardsCore.HasTop(current, day) and not isDrawn(top.Name),
		`day {day}'s {top.Name} is given, not put on`
	)
	asks.PutOn(PLAYER, { look(top.Name).Id })
	check(isDrawn(top.Name) and current.Equipment.New == nil, "EQUIP puts it on, new no more")
end

print("A save from before")
start({
	Owned = { ["Rex Skull"] = true },
	Equipped = {},
	CosmeticsOwned = { ["Kills Crown"] = true },
	Looks = { Head1 = "Kills Crown" },
})
unseen = {}
changed:Fire(PLAYER, current)
check(#unseen == 0 and isDrawn("Kills Crown"), "nothing is new, and the crown worn stays on")

print(if failures == 0 then "\nall passed" else `\n{failures} failed`)
process.exit(if failures == 0 then 0 else 1)
