-- The registry of every data table in ReplicatedStorage.Data, built once at require time. One folder a kind;
-- each kind answers ById, All and Every, so a system that needs "every enemy" never walks the Instance tree.
-- All is what players get: anything they are listed, sold, dealt, dropped or given goes through it, so a record with
-- Enabled false (TData) is out of the game for them. Every and ById hold the disabled too: the console, and lookups of
-- what something already holds (a saved name, an id on the wire, a Tool's name).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

export type TCollection<T> = {
	ById: { [number]: T },
	All: { T },
	Every: { T },
}

local DataCore = {}

-- What a gun wears for a donor (DonationsCore.GOLD): its last skin, after any its data names. A gun with no gold icon has
-- none (the Fireball: all fire).
local GOLD_NAME = "Gold"

local function withGold(gun: TData.TGun): TData.TGun
	local icon = `{gun.Icon}Gold`
	if not (EIcons :: any)[icon] then return gun end
	local skins = table.clone(gun.Skins or {})
	table.insert(
		skins,
		table.freeze({
			Name = GOLD_NAME,
			ModelName = gun.ModelName,
			Icon = icon,
			IsPixelArt = gun.IsPixelArt,
			Hands = gun.Hands,
			Barrel = gun.Barrel,
			FlashOffset = gun.FlashOffset,
			CasingPort = gun.CasingPort,
			IsGold = true,
		})
	)
	local golden = table.clone(gun)
	golden.Skins = table.freeze(skins) :: any
	return table.freeze(golden)
end

-- `isSwitched`: the kind's records carry Enabled. Abilities do not: one is switched with its class.
local function collect<T>(folder: Instance, isSwitched: boolean, shape: ((data: any) -> any)?): TCollection<T>
	local byId: { [number]: T } = {}
	local every: { T } = {}

	for _, module in folder:GetChildren() do
		if not module:IsA("ModuleScript") then continue end
		local data = (require :: any)(module)
		if shape then data = shape(data) end
		assert(byId[data.Id] == nil, `[DataCore] duplicate id {data.Id} in {folder.Name}/{module.Name}`)
		-- A record that forgot it would read as off, and vanish with no word.
		assert(
			not isSwitched or type(data.Enabled) == "boolean",
			`[DataCore] {folder.Name}/{module.Name} has no Enabled`
		)
		byId[data.Id] = data
		every[#every + 1] = data
	end

	-- Id order, so anything that iterates All (a round's draw, the client's preload) is the same on every run.
	table.sort(every, function(a: any, b: any)
		return a.Id < b.Id
	end)

	local all: { T } = table.create(#every)
	local count = 0
	for _, data: any in every do
		if isSwitched and not data.Enabled then continue end
		count += 1
		all[count] = data
	end

	return table.freeze({ ById = table.freeze(byId), All = table.freeze(all), Every = table.freeze(every) })
end

DataCore.Enemies = collect(ReplicatedStorage.Data.Enemies, true) :: TCollection<TData.TEnemy>
DataCore.Weapons = collect(ReplicatedStorage.Data.Weapons, true, withGold) :: TCollection<TData.TGun>
DataCore.Abilities = collect(ReplicatedStorage.Data.Abilities, false) :: TCollection<TData.TAbility>
DataCore.Classes = collect(ReplicatedStorage.Data.Classes, true) :: TCollection<TData.TClass>
DataCore.Upgrades = collect(ReplicatedStorage.Data.Upgrades, true) :: TCollection<TData.TUpgrade>
DataCore.Equipment = collect(ReplicatedStorage.Data.Equipment, true) :: TCollection<TData.TEquipment>
DataCore.Cosmetics = collect(ReplicatedStorage.Data.Cosmetics, true) :: TCollection<TData.TCosmetic>
DataCore.Boxes = collect(ReplicatedStorage.Data.Boxes, true) :: TCollection<TData.TBox>
DataCore.Emotes = collect(ReplicatedStorage.Data.Emotes, true) :: TCollection<TData.TEmote>
DataCore.Shards = collect(ReplicatedStorage.Data.Shards, true) :: TCollection<TData.TShard>
DataCore.Potions = collect(ReplicatedStorage.Data.Potions, true) :: TCollection<TData.TPotion>
DataCore.Events = collect(ReplicatedStorage.Data.Events, true) :: TCollection<TData.TEvent>
DataCore.Missions = collect(ReplicatedStorage.Data.Missions, true) :: TCollection<TData.TMission>
DataCore.Relics = collect(ReplicatedStorage.Data.Relics, true) :: TCollection<TData.TRelic>

-- The type an enemy counts as (TEnemy.VersionOf): the Broken and the Crystal T-Rex are the T-Rex to the orders, the drops and
-- the titles. The index lists each as itself (IndexCore).
function DataCore.KindOf(enemyId: number): number
	local data = DataCore.Enemies.ById[enemyId]
	return if data and data.VersionOf then data.VersionOf else enemyId
end

return table.freeze(DataCore)
