-- The registry of every data table in ReplicatedStorage.Data, built once at require time. One folder a kind;
-- each kind answers ById, All and Every, so a system that needs "every enemy" never walks the Instance tree.
-- All is what players get: anything they are listed, sold, dealt, dropped or given goes through it, so a record with
-- Enabled false (TData) is out of the game for them. Every and ById hold the disabled too: the console, and lookups of
-- what something already holds (a saved name, an id on the wire, a Tool's name).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

export type TCollection<T> = {
	ById: { [number]: T },
	All: { T },
	Every: { T },
}

local DataCore = {}

-- `isSwitched`: the kind's records carry Enabled. Abilities do not: one is switched with its class.
local function collect<T>(folder: Instance, isSwitched: boolean): TCollection<T>
	local byId: { [number]: T } = {}
	local every: { T } = {}

	for _, module in folder:GetChildren() do
		if not module:IsA("ModuleScript") then continue end
		local data = (require :: any)(module)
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
DataCore.Weapons = collect(ReplicatedStorage.Data.Weapons, true) :: TCollection<TData.TGun>
DataCore.Abilities = collect(ReplicatedStorage.Data.Abilities, false) :: TCollection<TData.TAbility>
DataCore.Classes = collect(ReplicatedStorage.Data.Classes, true) :: TCollection<TData.TClass>
DataCore.Upgrades = collect(ReplicatedStorage.Data.Upgrades, true) :: TCollection<TData.TUpgrade>
DataCore.Equipment = collect(ReplicatedStorage.Data.Equipment, true) :: TCollection<TData.TEquipment>
DataCore.Cosmetics = collect(ReplicatedStorage.Data.Cosmetics, true) :: TCollection<TData.TCosmetic>
DataCore.Shards = collect(ReplicatedStorage.Data.Shards, true) :: TCollection<TData.TShard>
DataCore.Potions = collect(ReplicatedStorage.Data.Potions, true) :: TCollection<TData.TPotion>
DataCore.Events = collect(ReplicatedStorage.Data.Events, true) :: TCollection<TData.TEvent>
DataCore.Missions = collect(ReplicatedStorage.Data.Missions, true) :: TCollection<TData.TMission>
DataCore.Relics = collect(ReplicatedStorage.Data.Relics, true) :: TCollection<TData.TRelic>

return table.freeze(DataCore)
