-- Headless check of the class bundles whose pass is not made on Roblox yet (their ids 0), in a live game as they are:
-- sold by no id, on no badge, and everything only they give known as held back, so no list shows it to a player
-- (ShopCore.IsHeldBack), its weapon by no other door either: GOOBER's loaners, the run's weapon pads, the black market, the
-- gift for coming back, the daily rewards, a cosmetic box; the console gives one whole, once, with its title, and takes it back. Run after adding a bundle
-- or changing how offers are read. With every bundle made it has nothing to check and says so.
--   lune run tools/lune/unmade.luau "$PWD"
local process = require("@lune/process")

local H = require("./harness")(process.args[1])
local GLOBAL_SERVER = "ServerScriptService/GlobalServer/"
-- The live lobby: neither Studio nor a test copy.
H.PlaceId = 105859632802526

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

-- Anything asked of a network or a signal answers with more of itself.
local nothing
nothing = setmetatable({}, {
	__index = function()
		return nothing
	end,
	__call = function()
		return nothing
	end,
})
H.StubService("RunService", {
	Heartbeat = nothing,
	PreSimulation = nothing,
	PreRender = nothing,
	IsStudio = function()
		return false
	end,
	IsServer = function()
		return false
	end,
})
H.StubService("Players", {
	PlayerRemoving = nothing,
	PlayerAdded = nothing,
	GetPlayers = function()
		return {}
	end,
})
H.StubService("MarketplaceService", nothing)
H.StubService("DataStoreService", {
	GetDataStore = function()
		return {}
	end,
})
local current: any = nil
local sources: { string } = {}
H.Stub(`{GLOBAL_SERVER}Services/DatabaseService`, {
	DeepClone = clone,
	OnProfileChanged = nothing,
	Get = function()
		return current
	end,
	Update = function(_, mutate)
		return mutate(current) ~= false
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/VisitsService`, { Note = function() end })
H.Stub(`{GLOBAL_SERVER}Services/PurchasesService`, { Register = function() end, WaitBeforeGrant = function() end })
H.Stub(`{GLOBAL_SERVER}Services/AnalyticsEventsService`, {
	SetSource = function(_, source, item)
		table.insert(sources, `{source} {item}`)
	end,
})
H.Stub(`{GLOBAL_SERVER}NetworkMeta`, { Server = nothing, Client = nothing })
H.Stub(`{GLOBAL_SERVER}Network`, { Server = nothing, Client = nothing })

local ShopCore = H.require("ReplicatedStorage/GlobalShared/Core/ShopCore")
local AdminCore = H.require("ReplicatedStorage/GlobalShared/Core/AdminCore")
local TitlesCore = H.require("ReplicatedStorage/GlobalShared/Core/TitlesCore")
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local BlackMarketCore = H.require("ReplicatedStorage/GlobalShared/Core/BlackMarketCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local LoanerCore = H.require("ReplicatedStorage/Shared/Core/LoanerCore")
local WeaponPadCore = H.require("ReplicatedStorage/Shared/Core/WeaponPadCore")
local EPlaceIds = H.require("ReplicatedStorage/Types/Enums/EPlaceIds")
local ShopService = H.require(`{GLOBAL_SERVER}Services/ShopService`)
local PLAYER = { UserId = 1, Parent = true }
ShopService.SetRestrictedOverride(PLAYER, true)

local function newProfile(): any
	return {
		Gems = 0,
		Xp = 0,
		Level = 1,
		Loadout = { Owned = {}, Equipped = {} },
		OwnedClasses = {},
		Entitlements = {},
		Achievements = {},
		AbilityLevels = {},
	}
end

-- The first thing of `offer`'s but its Gems that `profile` lacks, or nil.
local function missingOf(profile: any, offer: any): string?
	local save = profile.Equipment or {}
	for _, content in offer.Contents do
		local name = content.Name
		local has = if content.Kind == "Class"
			then table.find(profile.OwnedClasses, content.ClassId) ~= nil
			elseif content.Kind == "Gun" then profile.Loadout.Owned[name] == 1
			elseif content.Kind == "Equipment" then (save.Owned or {})[name] == true
			elseif content.Kind == "Cosmetic" then (save.CosmeticsOwned or {})[name] == true
			else true
		if not has then return `{content.Kind} {name or content.ClassId}` end
	end

	return nil
end

-- What any cosmetic box can give.
local isBoxed: { [string]: boolean } = {}
local function collectNames(value: any, depth: number)
	if type(value) == "string" then isBoxed[value] = true end
	if type(value) ~= "table" or depth == 0 then return end
	for _, inner in value do
		collectNames(inner, depth - 1)
	end
end
for _, box in DataCore.Boxes.Every do
	collectNames(box, 5)
end

-- What every pad could ever offer a player who owns nothing, whichever weapon they climb to.
local function padOffers(gun: any): boolean
	for _, top in LoadoutCore.ByTier[LoadoutCore.TIERS] do
		if table.find(WeaponPadCore.Offers(top, {}), gun) then return true end
	end

	return false
end

-- The ways `gun` could reach a player who never bought it. `isShut`: it is a bundle's that is not made yet, so by none.
local function checkDoors(gun: any, isShut: boolean)
	check(ShopCore.IsGunHeldBack(gun.Name) == isShut, `{gun.Name} is held back: {not isShut}`)
	check(LoanerCore.IsDrawn(gun) == (LoanerCore.IsLent(gun) and not isShut), `GOOBER draws the {gun.Name}: {isShut}`)
	if isShut then
		check(LoanerCore.IsLent(gun), `the console cannot lend the {gun.Name}`)
		check(not padOffers(gun), `a weapon pad offers the {gun.Name}`)
		check(not table.find(BlackMarketCore.Pool, gun), `the black market sells the {gun.Name}`)
		check(not LoadoutCore.IsForGems(gun), `Gems buy the {gun.Name}`)
		check(
			not gun.IsDailyPrize and not gun.IsFreeReward and not gun.IsPlus and not gun.Achievement,
			`the {gun.Name} is a reward's`
		)
	elseif gun.Tier == LoadoutCore.TIERS and WeaponPadCore.POWER[gun.Name] then
		check(padOffers(gun), `no weapon pad offers the {gun.Name}, whose bundle is made`)
	end
end

check(not EPlaceIds.IsTest and not ShopCore.SHOWS_UNMADE, "offers not made are on show in the live game")
local count = 0
for _, offer in ShopCore.OFFERS do
	if not offer.Class or offer.GamePassId ~= 0 then
		-- One made is let through each door as before.
		for _, content in offer.Contents do
			if content.Kind == "Gun" then checkDoors(LoadoutCore.ByName[content.Name], false) end
		end
		check(not ShopCore.IsHeldBack(offer), `{offer.Name} is made and held back`)
		continue
	end
	count += 1
	print(`{ShopCore.FullTitle(offer)}: not made yet`)
	check(offer.GiftProductId == 0 and offer.ProductId == 0, "it has a product and no pass")
	check(ShopCore.IsHeldBack(offer), "it is not held back")
	check(not table.find(ShopCore.BADGE_BUNDLES, offer.Name), "it is among the lobby badge's bundles")
	check(AdminCore.ById[`Offer:{string.lower(offer.Name)}`], "the console's STORE has no card for it")
	local gems = 0
	for _, content in offer.Contents do
		local name = content.Name
		if content.Kind == "Gems" then
			gems += content.Amount
		end
		local by = if content.Kind == "Gun"
			then ShopCore.BundleOf(name)
			elseif content.Kind == "Cosmetic" then ShopCore.CosmeticBundleOf(name)
			elseif content.Kind == "Equipment" then ShopCore.PieceBundleOf(name)
			else offer
		check(by == offer, `{name} is not known as its own, so a list would show it`)
	end

	for _, content in offer.Contents do
		if content.Kind == "Gun" then checkDoors(LoadoutCore.ByName[content.Name], true) end
		if content.Kind == "Cosmetic" then check(not isBoxed[content.Name], `a box holds {content.Name}`) end
	end

	local title = TitlesCore.OfBundle(offer.Name)
	local profile = newProfile()
	check(not string.find(TitlesCore.DescriptionOf(title), "Bundle"), `{title.Name}'s line names the bundle`)
	check(not TitlesCore.Owns(profile, title), `{title.Name} is owned before the bundle`)
	current = profile
	check(ShopService.GiveOffer(PLAYER, offer, "Console"), "the console cannot give it")
	local missing = missingOf(profile, offer)
	check(not missing, `given, it lacks {missing}`)
	check(profile.Gems == gems, `given, it pays {profile.Gems} Gems, not {gems}`)
	check(profile.Entitlements[offer.Name], "given, it is not kept")
	check(TitlesCore.Owns(profile, title), `given, {title.Name} is not owned`)
	check(sources[#sources] == `Console {offer.Name}`, `the console's gift is told as {sources[#sources]}`)
	check(not ShopService.GiveOffer(PLAYER, offer, "Console") and profile.Gems == gems, "it is given twice")
	check(ShopService.TakeOffer(PLAYER, offer), "it cannot be taken back")
	check(not TitlesCore.Owns(profile, title), `taken back, {title.Name} stays`)
	current = newProfile()
	ShopService.GivePasses(PLAYER)
	check(current.Entitlements[offer.Name], "`gift everything` leaves it out")
end
if count == 0 then print("every class bundle is made: nothing to check") end

print(if failures == 0 then "ok" else `{failures} failed`)
process.exit(if failures == 0 then 0 else 1)
