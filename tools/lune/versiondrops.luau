-- What a boss's death gives (Server/Services/EquipmentDropsService, the whole file, its services stood in for): another
-- version of a boss gives its own piece on its first kill and only then, beside the boss's set and without using up the
-- boss's promise. Run after changing the drops, EquipmentCore's or a piece's Drop:
--     lune run tools/lune/versiondrops.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)
local EquipmentCore = H.require("ReplicatedStorage/GlobalShared/Core/EquipmentCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local Ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")

local failed, profile, died, isOff = 0, nil, nil, {}
local player = { Name = "Player" }
local function check(what: string, isTrue: boolean)
	if isTrue then return end
	failed += 1
	print(`FAILED: {what}`)
end

local stands = {
	["GlobalServer.NetworkMeta"] = { Server = { Equipment = { Dropped = { Fire = function() end } } } },
	["Services.DatabaseService"] = {
		Get = function()
			return profile
		end,
		Update = function(_, mutate)
			return mutate(profile)
		end,
	},
	["Services.EquipmentService"] = {
		Grant = function(_, item)
			if profile.Equipment.Owned[item.Name] then return false end
			profile.Equipment.Owned[item.Name] = true
			return true
		end,
	},
	["Services.ShopService"] = {
		IsRandomRestricted = function()
			return false
		end,
	},
	["Parent.EnemiesService"] = {
		OnEnemyDied = {
			Connect = function(_, run)
				died = run
			end,
		},
	},
	["Utils.passives"] = {
		Get = function()
			return 0
		end,
	},
	["Utils.unsavedRun"] = { IsOn = false },
	["Core.DataCore"] = DataCore,
	["Core.EquipmentCore"] = EquipmentCore,
	["Core.ShopCore"] = {
		Luck = function()
			return 1
		end,
	},
	["Core.SwitchesCore"] = {
		IsOn = function(_, name)
			return not isOff[name]
		end,
	},
	["Packages.Ignis"] = {
		Register = function(module)
			return module
		end,
	},
	["Types.TData"] = {},
	["Events.TPlayerEvents"] = {},
}
local source = fs.readFile(`{ROOT}/src/Game/Server/Services/EquipmentDropsService.luau`)
source = string.gsub(source, "require%(([%w%.]+)%)", function(path)
	return `STAND("{string.match(path, "%w+%.%w+$")}")`
end)
source = string.gsub(source, "TData%.%w+", "any")
source = string.gsub(source, "TPlayerEvents%.%w+", "any")
luau.load(luau.compile(source), {
	debugName = "EquipmentDropsService",
	environment = {
		STAND = function(name)
			return stands[name] or error(`no stand-in for {name}`)
		end,
		game = {
			GetService = function()
				return {
					GetPlayers = function()
						return { player }
					end,
				}
			end,
		},
		Random = {
			new = function()
				return {
					NextNumber = function()
						return math.random()
					end,
				}
			end,
		},
	},
	injectGlobals = true,
})()

local function fresh()
	profile = { Equipment = { Owned = {}, Equipped = {} } }
end
local function kill(id: number)
	died(nil, DataCore.Enemies.ById[id])
end
local function owned(): number
	local count = 0
	for _ in profile.Equipment.Owned do
		count += 1
	end
	return count
end

for _, case in { { Ids.CrystalTRex, "Crystal Heart", Ids.TRex }, { Ids.RedQueen, "Egg Sac", Ids.SpiderQueen } } do
	local id, piece, kind = case[1], case[2], case[3]
	for _ = 1, 300 do
		fresh()
		kill(id)
		check(`{piece} on a first kill`, profile.Equipment.Owned[piece] == true)
		check(`and one of the boss's set with it, as any first kill`, owned() >= 2)
		-- The boss met first: his promise is used, the version's own piece still sure.
		fresh()
		kill(kind)
		check(`no {piece} from the boss himself`, not profile.Equipment.Owned[piece])
		kill(id)
		check(`{piece} after the boss was beaten`, profile.Equipment.Owned[piece] == true)
		local dry = 0
		for _, times in profile.BossDry or {} do
			dry += times
		end
		check("the version's piece ends no dry run of the boss's", dry <= 1)
	end
	fresh()
	isOff[piece] = true
	kill(id)
	check(`{piece} switched off is not given`, not profile.Equipment.Owned[piece])
	isOff[piece] = nil
	kill(id)
	check(`and is, at the next fight, switched on again`, profile.Equipment.Owned[piece] == true)
end
fresh()
for _ = 1, 40 do
	kill(Ids.BrokenTRex)
end
check("the Broken T-Rex gives none of them", not profile.Equipment.Owned["Crystal Heart"])
print(if failed == 0 then "ok" else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
