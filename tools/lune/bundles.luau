-- Headless check of the class bundles (ShopCore's offers with a Class): each description lists exactly what its offer
-- gives, its title among it; everything in it exists, is enabled and is sold nowhere else; and what a buyer, a friend
-- given it, and a player who holds part or all of it already are paid, as a pass and as a gift, through the real
-- ShopService, prizes and EquipmentService: a gun and a class already owned pay their price back, the receipt is told,
-- and each write names its analytics source. A bundle not created on Roblox yet (its ids 0) is played with stand-in ids (as it
-- is: tools/lune/unmade.luau). Run after changing a bundle's contents or words.
--   lune run tools/lune/bundles.luau "$PWD"
local process = require("@lune/process")

local H = require("./harness")(process.args[1])
local Signal = H.require("ReplicatedStorage/Packages/Signal")
local GLOBAL_SERVER = "ServerScriptService/GlobalServer/"

local failures = 0
local function check(ok: any, what: string)
	if ok then return end
	failures += 1
	print(`  FAIL: {what}`)
end

local function clone(value: any): any
	if type(value) ~= "table" then return value end
	local out = {}
	for key, inner in value do
		out[key] = clone(inner)
	end
	return out
end

-- Anything asked of a network answers with more of itself.
local nothing
nothing = setmetatable({}, {
	__index = function()
		return nothing
	end,
	__call = function()
		return nothing
	end,
})
for _, name in { "EGamePasses", "EProducts" } do
	local path = `ReplicatedStorage/Types/Enums/{name}`
	local ids = clone(H.require(path))
	local standIn = 1
	for key, id in ids do
		if id ~= 0 then continue end
		ids[key] = standIn
		standIn += 1
		print(`{name}.{key} is 0: not created yet, played with a stand-in`)
	end
	H.Stub(path, ids)
end
H.StubService("Players", {
	PlayerRemoving = Signal.new(),
	PlayerAdded = Signal.new(),
	GetPlayers = function()
		return {}
	end,
})
-- The one player's profile, the last receipt told (Shop.Granted), the sources named and the products' handlers.
local current: any = nil
local told: { Refund: number, From: string }? = nil
local sources: { string } = {}
local handlers: { [number]: any } = {}
H.Stub(`{GLOBAL_SERVER}Services/DatabaseService`, {
	DeepClone = clone,
	OnProfileChanged = Signal.new(),
	Get = function()
		return current
	end,
	Update = function(_, mutate)
		return mutate(current) ~= false
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/VisitsService`, { Note = function() end })
H.Stub(`{GLOBAL_SERVER}Services/PurchasesService`, {
	Register = function(productId, handler)
		handlers[productId] = handler
	end,
	WaitBeforeGrant = function() end,
})
H.Stub(`{GLOBAL_SERVER}Services/AnalyticsEventsService`, {
	SetSource = function(_, source, item)
		table.insert(sources, `{source} {item}`)
	end,
})
local passBought = Signal.new()
-- Every pass asked of is bought, not on a trial.
H.StubService("MarketplaceService", {
	PromptGamePassPurchaseFinished = passBought,
	GetPassOwnershipAsync = function()
		return { Owned = true, Active = true }
	end,
})
H.StubService("DataStoreService", {
	GetDataStore = function()
		return {}
	end,
})
H.Stub(`{GLOBAL_SERVER}NetworkMeta`, {
	Server = setmetatable({
		Shop = setmetatable({
			Granted = {
				Fire = function(_, _, from, refund)
					told = { Refund = refund, From = from }
				end,
			},
		}, getmetatable(nothing)),
	}, getmetatable(nothing)),
	Client = nothing,
})
H.Stub(`{GLOBAL_SERVER}Network`, { Server = nothing, Client = nothing })

local ShopCore = H.require("ReplicatedStorage/GlobalShared/Core/ShopCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local EquipmentCore = H.require("ReplicatedStorage/GlobalShared/Core/EquipmentCore")
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local TitlesCore = H.require("ReplicatedStorage/GlobalShared/Core/TitlesCore")
local ShopService = H.require(`{GLOBAL_SERVER}Services/ShopService`)
ShopService.OnStart()
local PLAYER = { UserId = 1, Parent = true }
-- Restricted, as an unanswered PolicyService left it, and without waiting for it.
ShopService.SetRestrictedOverride(PLAYER, true)

local function commas(value: number): string
	return (string.gsub(tostring(value), "(%d)(%d%d%d)$", "%1,%2"))
end

-- A profile holding what `fields` says, as prizes and EquipmentService read one.
local function profileOf(fields: { [string]: any }?): any
	local profile = {
		Gems = 0,
		Xp = 0,
		Level = 1,
		Loadout = { Owned = {}, Equipped = {} },
		OwnedClasses = {},
		Entitlements = {},
	}
	for key, value in fields or {} do
		(profile :: any)[key] = value
	end
	return profile
end

-- `offer` granted to a player holding `profile`, bought as its pass or (`isGift`) given: the Gems paid back for what was
-- held, as the receipt is told.
local function grant(profile: any, offer: any, isGift: boolean): number
	current, told = profile, nil
	table.clear(sources)
	if isGift then
		-- With nobody picked to send it to, the gift product gives the buyer the gift itself.
		local _, after = handlers[offer.GiftProductId](PLAYER, profile, "receipt")
		after()
	else
		passBought:Fire(PLAYER, offer.GamePassId, true)
	end
	local way = if isGift then "Gift" else "Robux"
	if not told then return -1 end
	check(#sources == 1 and sources[1] == `{way} {offer.Name}`, `its source is {table.concat(sources, ", ")}`)
	return told.Refund
end

-- Whether `profile` holds everything `offer` lists but its Gems.
local function holdsAll(profile: any, offer: any): (boolean, string)
	for _, content in offer.Contents do
		local name = content.Name
		local save = profile.Equipment or {}
		local has = if content.Kind == "Class"
			then table.find(profile.OwnedClasses, content.ClassId) ~= nil
			elseif content.Kind == "Gun" then profile.Loadout.Owned[name] == 1
			elseif content.Kind == "Equipment" then (save.Owned or {})[name] == true
			elseif content.Kind == "Cosmetic" then (save.CosmeticsOwned or {})[name] == true
			else true
		if not has then return false, `{content.Kind} {name or content.ClassId}` end
	end
	return true, ""
end

for _, offer in ShopCore.OFFERS do
	if not offer.Class then continue end
	print(
		`{ShopCore.FullTitle(offer)}: {offer.Robux} Robux, worth {commas(ShopCore.GemsWorth(offer))} Gems (`
			.. `{math.round(ShopCore.WorthRobux(offer))} Robux of the smallest pack, saving {math.floor(
				ShopCore.Saving(offer) * 100
			)}%)`
	)

	local lines = {}
	local gems, gunPrice = 0, 0
	for _, content in offer.Contents do
		if content.Kind == "Class" then
			local class = DataCore.Classes.ById[content.ClassId]
			check(class.Enabled and class.Icon and class.Price, `{class.Name} is off, has no picture or no price`)
			table.insert(lines, `{class.Name} class`)
		elseif content.Kind == "Gun" then
			local gun = LoadoutCore.ByName[content.Name]
			check(gun.Enabled and gun.Icon, `{gun.Name} is off or has no picture`)
			check(gun.Bundle and not gun.IsBlackMarket and not gun.IsDailyPrize, `{gun.Name} can be got elsewhere`)
			gunPrice += gun.Price
			table.insert(lines, gun.Name)
		elseif content.Kind == "Cosmetic" then
			local look = EquipmentCore.LookByName[content.Name]
			local cosmetic = look.Cosmetic
			check(cosmetic.Enabled, `{look.Name} is off`)
			check(not cosmetic.Class and not cosmetic.Leaderboard, `{look.Name} can be got elsewhere`)
			check(
				look.Icon or cosmetic.Picture or cosmetic.Brings,
				`{look.Name} has no picture of its own or of what it brings`
			)
			table.insert(lines, look.Name)
		elseif content.Kind == "Equipment" then
			local piece = EquipmentCore.ByName[content.Name]
			check(piece.Enabled and not piece.Drop, `{piece.Name} is off or a boss drops it`)
			table.insert(lines, piece.Name)
		elseif content.Kind == "Gems" then
			gems += content.Amount
		end
	end
	local title = TitlesCore.OfBundle(offer.Name)
	check(title, "no title")
	if title then table.insert(lines, `{title.Name} title`) end
	table.insert(lines, `{commas(gems)} Gems`)
	local words = `Grants the following:\n- {table.concat(lines, "\n- ")}`
	check(offer.Description == words, `its description is not what it gives:\n{offer.Description}\n  wanted:\n{words}`)

	local gunName, classId, classPrice = "", 0, 0
	for _, content in offer.Contents do
		if content.Kind == "Gun" then gunName = content.Name end
		if content.Kind == "Class" then
			classId, classPrice = content.ClassId, DataCore.Classes.ById[content.ClassId].Price
		end
	end
	local function holding(hasGun: boolean, hasClass: boolean): any
		return profileOf({
			Loadout = { Owned = if hasGun then { [gunName] = 3 } else {}, Equipped = {} },
			OwnedClasses = if hasClass then { classId } else {},
		})
	end

	for _, isGift in { false, true } do
		local way = if isGift then "given" else "bought"
		for _, held in
			{
				{ Name = "nothing", Gun = false, Class = false },
				{ Name = "its gun", Gun = true, Class = false },
				{ Name = "its class", Gun = false, Class = true },
				{ Name = "both", Gun = true, Class = true },
			}
		do
			local profile = holding(held.Gun, held.Class)
			local back = (if held.Gun then gunPrice else 0) + (if held.Class then classPrice else 0)
			local refund = grant(profile, offer, isGift)
			check(refund == back, `{way}, holding {held.Name}: {refund} Gems back, not {back}`)
			check(profile.Gems == gems + back, `{way}, holding {held.Name}: {profile.Gems} Gems in all`)
			check(profile.Entitlements[offer.Name], `{way}, holding {held.Name}: the bundle is not kept`)
			check(#profile.OwnedClasses == 1, `{way}, holding {held.Name}: {#profile.OwnedClasses} classes`)
			if held.Gun then
				check(profile.Loadout.Owned[gunName] == 3, `{way}: the {gunName}'s level is lost`)
			else
				local hasAll, missing = holdsAll(profile, offer)
				check(hasAll, `{way}, holding {held.Name}: lacks {missing}`)
			end
			-- The receipt reads a pass held already off this very sum (Receipts' contentRows).
			check(back ~= ShopCore.RobuxToGems(offer.Robux), `holding {held.Name} reads as the whole pass held`)

			-- The same bundle again: bought it gives nothing more, given it is paid whole as its Robux, its class not twice.
			local before = profile.Gems
			grant(profile, offer, false)
			check(told == nil and profile.Gems == before, `bought again: {profile.Gems - before} Gems`)
			refund = grant(profile, offer, true)
			local whole = ShopCore.RobuxToGems(offer.Robux)
			check(refund == whole and profile.Gems == before + whole, `given again: {refund} Gems, not {whole}`)
		end
	end
	print(`  held already: the {gunName} pays {commas(gunPrice)} Gems back, the class {commas(classPrice)}`)
end

-- The Human has no price: one given to whoever has it pays nothing, and does not fail.
local prizes = H.require(`{GLOBAL_SERVER}Utils/prizes`)
for _, class in DataCore.Classes.All do
	local profile = profileOf({ OwnedClasses = { class.Id } })
	local paid = prizes.Grant(profile, { { Kind = "Class", ClassId = class.Id } }, {})
	check(paid.Refund == (class.Price or 0) and profile.Gems == paid.Refund, `{class.Name} held pays {paid.Refund}`)
end

print(if failures == 0 then "ok" else `{failures} failed`)
process.exit(if failures == 0 then 0 else 1)
