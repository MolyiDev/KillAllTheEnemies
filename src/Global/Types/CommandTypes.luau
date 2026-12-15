-- Conch argument types for the server's console commands. Required on both sides: a type only the server registers
-- leaves the replicated command unresolvable on the client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Conch = require(ReplicatedStorage.Packages.conch)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local args = Conch.args

local enemyNames = {}
for name in EEnemiesIds :: { [string]: number } do
	enemyNames[#enemyNames + 1] = string.lower(name)
end
table.sort(enemyNames)
-- The same, with "all" first: a command that can act on every enemy.

local difficultyNames = {}
for _, name in MapsCore.DIFFICULTIES do
	difficultyNames[#difficultyNames + 1] = string.lower(name)
end

local weaponNames = {}
for name in EWeaponsIds :: { [string]: number } do
	weaponNames[#weaponNames + 1] = string.lower(name)
end
table.sort(weaponNames)
local weaponTargets = table.clone(weaponNames)
table.insert(weaponTargets, 1, "all")

local classNames = {}
for name in EClassesIds :: { [string]: number } do
	classNames[#classNames + 1] = string.lower(name)
end
table.sort(classNames)
local classTargets = table.clone(classNames)
table.insert(classTargets, 1, "all")

-- Every piece of equipment, and the same with "all" first.
local equipmentNames = {}
for name in EEquipmentIds :: { [string]: number } do
	equipmentNames[#equipmentNames + 1] = string.lower(name)
end
table.sort(equipmentNames)
local equipmentTargets = table.clone(equipmentNames)
table.insert(equipmentTargets, 1, "all")

-- Every cosmetic, with "all" first.
local cosmeticTargets = {}
for name in ECosmeticsIds :: { [string]: number } do
	cosmeticTargets[#cosmeticTargets + 1] = string.lower(name)
end
table.sort(cosmeticTargets)
table.insert(cosmeticTargets, 1, "all")

local potionNames = {}
for name in EPotionsIds :: { [string]: number } do
	potionNames[#potionNames + 1] = string.lower(name)
end
table.sort(potionNames)
local potionTargets = table.clone(potionNames)
table.insert(potionTargets, 1, "all")

local shardTargets = {}
for name in EShardsIds :: { [string]: number } do
	shardTargets[#shardTargets + 1] = string.lower(name)
end
table.sort(shardTargets)
table.insert(shardTargets, 1, "all")

local upgradeNames = {}
for name in EUpgradesIds :: { [string]: number } do
	upgradeNames[#upgradeNames + 1] = string.lower(name)
end
table.sort(upgradeNames)

-- What the index can act on: everything, a whole page, or one enemy or recipe (no name is both).
local indexTargets = { "all", "enemies", "potions", "events" }
table.move(enemyNames, 1, #enemyNames, #indexTargets + 1, indexTargets)
table.move(potionNames, 1, #potionNames, #indexTargets + 1, indexTargets)
-- An event named as an enemy (the Gold Zombie) is one target: the command reaches both.
for name in EEventsIds :: { [string]: number } do
	local target = string.lower(name)
	if not table.find(indexTargets, target) then indexTargets[#indexTargets + 1] = target end
end

-- Every map by its Name, lowercased, in the order they are played; and the same with "all" first.
local mapNames = {}
for _, map in MapsCore.LIST do
	mapNames[#mapNames + 1] = string.lower(map.Name)
end
local mapTargets = table.clone(mapNames)
table.insert(mapTargets, 1, "all")

-- The rarities in ladder order, "random" (a brew's roll) first.
local rarityTargets = { "random" }
for name, rarity in ERarities :: { [string]: number } do
	rarityTargets[rarity + 1] = string.lower(name)
end

-- Every passive (PassivesCore), lowercased, in its order.
local passiveNames = {}
for _, info in PassivesCore.PASSIVES do
	passiveNames[#passiveNames + 1] = string.lower(info.Name)
end

-- Every relic by its ERelicsIds key, lowercased; and the same with "random" first (one rolled as the hunt's chest does).
local relicNames = {}
for name in ERelicsIds :: { [string]: number } do
	relicNames[#relicNames + 1] = string.lower(name)
end
table.sort(relicNames)
local relicTargets = { "random" }
table.move(relicNames, 1, #relicNames, 2, relicTargets)
-- The index's RELICS page and each relic, as targets of `index`.
indexTargets[#indexTargets + 1] = "relics"
table.move(relicNames, 1, #relicNames, #indexTargets + 1, indexTargets)

-- Every quest board, "all" first.
local questBoardTargets = { "all" }
for _, kind in QuestsCore.BOARDS do
	questBoardTargets[#questBoardTargets + 1] = string.lower(kind)
end

return {
	enemyName = Conch.register_type("enemy_name", args.enum_new(enemyNames, "enemy_name")),
	indexTarget = Conch.register_type("index_target", args.enum_new(indexTargets, "index_target")),
	shardOrAll = Conch.register_type("shard_or_all", args.enum_new(shardTargets, "shard_or_all")),
	potionOrAll = Conch.register_type("potion_or_all", args.enum_new(potionTargets, "potion_or_all")),
	mapName = Conch.register_type("map_name", args.enum_new(mapNames, "map_name")),
	mapOrAll = Conch.register_type("map_or_all", args.enum_new(mapTargets, "map_or_all")),
	rarityOrRandom = Conch.register_type("rarity_or_random", args.enum_new(rarityTargets, "rarity_or_random")),
	upgradeName = Conch.register_type("upgrade_name", args.enum_new(upgradeNames, "upgrade_name")),
	relicName = Conch.register_type("relic_name", args.enum_new(relicNames, "relic_name")),
	relicOrRandom = Conch.register_type("relic_or_random", args.enum_new(relicTargets, "relic_or_random")),
	weaponName = Conch.register_type("weapon_name", args.enum_new(weaponNames, "weapon_name")),
	weaponOrAll = Conch.register_type("weapon_or_all", args.enum_new(weaponTargets, "weapon_or_all")),
	className = Conch.register_type("class_name", args.enum_new(classNames, "class_name")),
	classOrAll = Conch.register_type("class_or_all", args.enum_new(classTargets, "class_or_all")),
	equipmentName = Conch.register_type("equipment_name", args.enum_new(equipmentNames, "equipment_name")),
	equipmentOrAll = Conch.register_type("equipment_or_all", args.enum_new(equipmentTargets, "equipment_or_all")),
	cosmeticOrAll = Conch.register_type("cosmetic_or_all", args.enum_new(cosmeticTargets, "cosmetic_or_all")),
	passiveName = Conch.register_type("passive_name", args.enum_new(passiveNames, "passive_name")),
	debuffName = Conch.register_type(
		"debuff_name",
		args.enum_new({ "burn", "poison", "chill", "shock", "curse", "execute" }, "debuff_name")
	),
	questBoardOrAll = Conch.register_type("quest_board_or_all", args.enum_new(questBoardTargets, "quest_board_or_all")),
	difficulty = Conch.register_type("difficulty", args.enum_new(difficultyNames, "difficulty")),
	pauseTarget = Conch.register_type(
		"pause_target",
		args.enum_new({ "enemies", "spawns", "all", "reset" }, "pause_target")
	),
	eventKind = Conch.register_type(
		"event_kind",
		args.enum_new(
			{ "gold", "gem", "totem", "hunt", "meteor", "drill", "potato", "crusher", "boulder", "siege", "clear" },
			"event_kind"
		)
	),
}
