-- Reads MainConfig.json's Disabled into what SwitchesCore keeps: which names each kind has, taken from the game's own
-- data, and which can never be turned off. SwitchesService runs it on the live value and warns what it left out, every
-- client runs it on the same value, and tools/configs/upload.py runs it (tools/lune/switches.luau) before anything is
-- sent, so the three never disagree about a name.
--
-- The value: { [kind]: { Name } }, every kind optional. "all" in a kind's list is every name it has but those it keeps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EGamePasses = require(ReplicatedStorage.Types.Enums.EGamePasses)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)

type TKind = SwitchesCore.TKind

local SwitchesCatalog = {}

SwitchesCatalog.ALL = "all"

local names: { [string]: { string } } = {}
-- Name -> true, and why a name can never be turned off.
local isName: { [string]: { [string]: boolean } } = {}
local kept: { [string]: { [string]: string } } = {}
for _, kind in SwitchesCore.KINDS do
	names[kind] = {}
	isName[kind] = {}
	kept[kind] = {}
end

local function add(kind: string, name: string)
	if isName[kind][name] then return end
	isName[kind][name] = true
	table.insert(names[kind], name)
end

-- Records that ship off (Enabled false) are names too: a switch on one does nothing, and it is ready for the day the
-- record is turned on.
for kind, collection in
	{
		Weapons = DataCore.Weapons,
		Classes = DataCore.Classes,
		Events = DataCore.Events,
		Relics = DataCore.Relics,
		Upgrades = DataCore.Upgrades,
		Potions = DataCore.Potions,
		Equipment = DataCore.Equipment,
		Cosmetics = DataCore.Cosmetics,
		Boxes = DataCore.Boxes,
	} :: { [string]: any }
do
	for _, data in collection.Every do
		add(kind, data.Name)
	end
end
-- An event's own bodies (a treasure, the totem, the press's button) are turned off with their event.
local eventBodies: { [string]: boolean } = {}
for _, enemy in DataCore.Enemies.Every do
	if enemy.IsBoss then
		add("Bosses", enemy.Name)
	elseif enemy.IsProp or enemy.Treasure then
		eventBodies[enemy.Name] = true
	else
		add("Enemies", enemy.Name)
	end
end
for _, map in MapsCore.LIST do
	add("Maps", map.Name)
end
for _, mission in MissionsCore.STORY do
	add("Missions", mission.Name)
end
for _, difficulty in MapsCore.DIFFICULTIES do
	add("Difficulties", difficulty)
end
for _, offer in ShopCore.OFFERS do
	add("Products", offer.Name)
end
for _, ids in { EProducts :: any, EGamePasses :: any } do
	local sorted = {}
	for name in ids do
		table.insert(sorted, name)
	end
	table.sort(sorted)
	for _, name in sorted do
		add("Products", name)
	end
end
for name in ESystems :: any do
	add("Systems", name)
end
table.sort(names.Systems)

local defaultClass = DataCore.Classes.ById[AbilitiesCore.DEFAULT_CLASS].Name
kept.Classes[defaultClass] = "it is what a player of a class turned off plays"
kept.Missions[MissionsCore.STORY[1].Name] = "it is the only one a new player can play"
for _, gun in LoadoutCore.Starters do
	kept.Weapons[gun.Name] = "it is what its tier holds when another weapon is turned off"
end

-- Every name of `kind`, in the order the game lists them.
function SwitchesCatalog.Names(kind: TKind): { string }
	return names[kind]
end

-- Why `name` can never be turned off, nil when it can.
function SwitchesCatalog.KeptWhy(kind: TKind, name: string): string?
	return kept[kind][name]
end

-- What to write instead of a `name` that `kind` has not got: the same one in other capitals, or the kind it is in.
local function hint(kind: string, name: string): string
	local wanted = string.lower(name)
	for _, known in names[kind] do
		if string.lower(known) == wanted then return `, write "{known}"` end
	end
	if kind == "Enemies" and eventBodies[name] then return ": it is part of an event, turn that off in Events" end
	for _, other in SwitchesCore.KINDS do
		if other ~= kind and isName[other][name] then return `: it is in {other}` end
	end
	return ""
end

-- The last of a kind that must have one on (the maps, the difficulties): the first in its list that would be, when
-- `off` holds them all.
local function keepOne(kind: string, off: { [string]: boolean }): string?
	local first: string? = nil
	for _, name in names[kind] do
		if not off[name] then return nil end
		first = first or name
	end
	if first then off[first] = nil end
	return first
end

-- What `raw` turns off, and every part of it that was left out, in words. Nothing that is wrong in it stops the rest.
function SwitchesCatalog.Resolve(raw: any): (SwitchesCore.TOff, { string })
	local off: { [string]: { [string]: boolean } } = {}
	local problems: { string } = {}
	if raw == nil then return off :: any, problems end
	if type(raw) ~= "table" then return off :: any, { "Disabled is not a table of lists" } end

	for kind in raw do
		if not isName[kind] then table.insert(problems, `there is no kind "{kind}"`) end
	end
	for _, kind in SwitchesCore.KINDS :: any do
		local list = raw[kind]
		if list == nil then continue end
		if type(list) ~= "table" then
			table.insert(problems, `{kind} is not a list`)
			continue
		end
		local set: { [string]: boolean } = {}
		for key, name in list do
			if type(key) ~= "number" or type(name) ~= "string" then
				table.insert(problems, `{kind} is a list of names in quotes: {tostring(key)} is not one`)
			elseif name == SwitchesCatalog.ALL then
				for _, each in names[kind] do
					if not kept[kind][each] then set[each] = true end
				end
			elseif not isName[kind][name] then
				table.insert(problems, `{kind} has no "{name}"{hint(kind, name)}`)
			elseif kept[kind][name] then
				table.insert(problems, `{kind}: {name} can never be turned off ({kept[kind][name]})`)
			else
				set[name] = true
			end
		end
		-- "all" keeps one without a word: it is what it says it does.
		local isAll = table.find(list, SwitchesCatalog.ALL) ~= nil
		local last = if kind == "Maps" or kind == "Difficulties" then keepOne(kind, set) else nil
		if last and not isAll then table.insert(problems, `{kind}: {last} stays on, one must be left to play`) end
		off[kind] = table.freeze(set)
	end

	return off :: any, problems
end

return table.freeze(SwitchesCatalog)
