-- The shop's purchases (ShopCore), in both places: every Gem pack, bundle and pass bought for oneself or as a gift,
-- which passes each player holds (bought here, on the game's page, or given), who is VIP, and who is a Roblox Plus
-- member (the guns members claim for free, TGun.IsPlus, are LoadoutService's).
--
-- A GIFT GOES THROUGH THE RECEIVER'S INBOX, a DataStore key of their own that any server may write: the receipt moves
-- the buyer's pick (PendingGift) into their GiftsOut in the write that claims it, the inbox is written from there, and
-- the receiver takes it into their profile with a receipt of its own. Each step is in the DataStore before the next one
-- starts (SaveAsync) and can be retried, so a gift is never lost or granted twice, and one to a player who has left
-- reaches them the next time they load.
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(script.Parent.AnalyticsEventsService)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local PurchasesService = require(script.Parent.PurchasesService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local prizes = require(script.Parent.Parent.Utils.prizes)
local userKey = require(script.Parent.Parent.Utils.userKey)
local getStoreName = require(ReplicatedStorage.GlobalShared.Utils.Functions.getStoreName)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkShop = NetworkMeta.Server.Shop
local ClientNetworkShop = NetworkMeta.Client.Shop

-- A gift entry waiting in an inbox.
type TInboxEntry = { Id: string, Offer: string, From: string }

local Tune = table.freeze({
	-- An inbox holds at most this many gifts; past it the oldest wait in the givers' GiftsOut.
	MAX_INBOX = 50,
})

local GIFT_SENT = 0
local GIFT_REFUSED = 1

local ShopService = {}

local inbox = DataStoreService:GetDataStore(`{getStoreName()}_Gifts`)
local offerIndex: { [string]: number } = {}
for index, offer in ShopCore.OFFERS do
	offerIndex[offer.Name] = index
end

-- PolicyService's word per player: true until it has answered, so nothing random is sold before it does.
local restricted: { [Player]: boolean } = {}
-- The last State each player was sent, so a profile change that does not touch it sends nothing.
local lastState: { [Player]: string } = {}
local vips: { [Player]: boolean } = {}
local isClaiming: { [Player]: boolean } = {}
-- A gift that came in while its receiver's inbox was being taken: it is read again.
local isClaimDue: { [Player]: boolean } = {}
local isDelivering: { [Player]: boolean } = {}
-- The console's stand-ins for what Roblox says of a player (`plus`, `premium`, `policy`); none keeps Roblox's word.
local plusOverrides: { [Player]: boolean? } = {}
local premiumOverrides: { [Player]: boolean? } = {}
local restrictedOverrides: { [Player]: boolean? } = {}

-- Whether paid random items (the spins' extras and luck) are off for this player.
function ShopService.IsRandomRestricted(player: Player): boolean
	local override = restrictedOverrides[player]
	if override ~= nil then return override end
	return restricted[player] ~= false
end

-- Whether `player` is a Roblox Plus member. HasRobloxSubscription is the property Roblox gives for Plus; MembershipType
-- still says Premium for a Plus member, for old code, and is deprecated. Read through pcall: an engine without the
-- property counts nobody.
function ShopService.IsPlusMember(player: Player): boolean
	local override = plusOverrides[player]
	if override ~= nil then return override end
	local ok, isMember = pcall(function()
		return (player :: any).HasRobloxSubscription
	end)
	return ok and isMember == true
end

-- Whether `player` has Roblox Premium (the AFK world's doubled Gems).
function ShopService.IsPremium(player: Player): boolean
	local override = premiumOverrides[player]
	if override ~= nil then return override end
	return player.MembershipType == Enum.MembershipType.Premium
end

-- Puts what `offer` gives into the profile. A pass or bundle gives its contents once; a gun or a class already
-- owned is paid as its price in Gems, and an outfit slot past the last as its Robux. `isGift`: a pass the receiver got meanwhile
-- is paid as its Robux in Gems, so a gift is never wasted. `isRandomRestricted`: spins and brews are paid as
-- ShopCore.RANDOM_ITEM_GEMS each (the receipt words them so, not as a refund). Returns the Gems paid in place of what
-- was held already, for the receipt to say.
local function grant(
	profile: TProfile.TProfile,
	offer: ShopCore.TOffer,
	isGift: boolean,
	isRandomRestricted: boolean
): number
	AnalyticsEventsService.SetSource(
		profile,
		if isGift then EEconomySources.Gift else EEconomySources.Robux,
		offer.Name
	)
	local refund = 0
	if offer.GamePassId ~= 0 then
		if ShopCore.HasPass(profile, offer.Name) then
			if isGift then
				refund = ShopCore.RobuxToGems(offer.Robux)
				profile.Gems += refund
			end
			return refund
		end
		profile.Entitlements[offer.Name] = true
	end

	return prizes.Grant(profile, offer.Contents, { IsRandomRestricted = isRandomRestricted }).Refund
end

-- The locker hears of an outfit slot an offer opened (EquipmentService sends its slots with the looks).
local function syncSlots(player: Player, offer: ShopCore.TOffer)
	for _, content in offer.Contents do
		if content.Kind ~= "OutfitSlots" then continue end
		EquipmentService.SyncLooks(player)
		return
	end
end

local function stateOf(player: Player, profile: TProfile.TProfile): ({ number }, boolean)
	local owned = {}
	for index, offer in ShopCore.OFFERS do
		if offer.GamePassId ~= 0 and ShopCore.HasPass(profile, offer.Name) then table.insert(owned, index) end
	end

	return owned, ShopService.IsRandomRestricted(player)
end

local function vipIds(): { number }
	local userIds = {}
	for player in vips do
		table.insert(userIds, player.UserId)
	end

	return userIds
end

local function sendVips()
	ServerNetworkShop.Vips.FireAll(vipIds())
end

-- Sends the shop's State when it changed (or always, `isForced`), and the VIP list when this player's VIP did.
local function send(player: Player, profile: TProfile.TProfile, isForced: boolean?)
	local owned, isRestricted = stateOf(player, profile)
	local key = `{table.concat(owned, ",")}|{isRestricted}`
	if isForced or lastState[player] ~= key then
		lastState[player] = key
		ServerNetworkShop.State.Fire(player, owned, isRestricted)
	end

	local isVip = ShopCore.HasPass(profile, "Vip")
	if (vips[player] == true) == isVip then return end
	vips[player] = if isVip then true else nil
	sendVips()
end

-- A pass bought, on the game's page or here: its contents once.
local function grantPass(player: Player, offer: ShopCore.TOffer)
	local refund = 0
	local isNew = DatabaseService.Update(player, function(profile)
		if ShopCore.HasPass(profile, offer.Name) then return false end
		refund = grant(profile, offer, false, ShopService.IsRandomRestricted(player))
		return true
	end)
	if not isNew then return end
	syncSlots(player, offer)

	ServerNetworkShop.Granted.Fire(player, offerIndex[offer.Name], "", refund)
end

-- Gives `player` `offer` for nothing (the console's `gift offer`), their screen showing it as a gift from `from`. False
-- for a pass or bundle they hold, or a profile not open.
function ShopService.GiveOffer(player: Player, offer: ShopCore.TOffer, from: string): boolean
	local refund = 0
	local isGiven = DatabaseService.Update(player, function(profile)
		if ShopCore.IsOwned(profile, offer) then return false end
		refund = grant(profile, offer, true, ShopService.IsRandomRestricted(player))
		AnalyticsEventsService.SetSource(profile, EEconomySources.Console, offer.Name)
		return true
	end)
	if not isGiven then return false end
	syncSlots(player, offer)

	ServerNetworkShop.Granted.Fire(player, offerIndex[offer.Name], from, refund)
	return true
end

-- Takes a pass or bundle back from `player` (the console's `take offer`). What came in it is the caller's to take. One
-- they own on Roblox comes back, contents and all, the next time they join (syncPasses).
function ShopService.TakeOffer(player: Player, offer: ShopCore.TOffer): boolean
	return DatabaseService.Update(player, function(profile)
		if not ShopCore.IsOwned(profile, offer) then return false end
		-- Gone from the list rather than kept as false.
		local entitlements: { [string]: boolean? } = profile.Entitlements
		entitlements[offer.Name] = nil
		return true
	end)
end

-- The cosmetics of the bundles `player` holds that their profile lacks: one added to a bundle after they got it (the
-- Lich Aura, 2026-12-07) reaches them as they load. A bundle's cosmetic is never taken back, so one missing was never
-- given.
local function keepBundles(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local owned = EquipmentCore.SaveOf(profile.Equipment).CosmeticsOwned or {}
	local missing = {}
	for _, offer in ShopCore.OFFERS do
		if offer.GamePassId == 0 or not ShopCore.HasPass(profile, offer.Name) then continue end
		for _, content in offer.Contents do
			if content.Kind == "Cosmetic" and not owned[content.Name :: string] then
				table.insert(missing, content.Name :: string)
			end
		end
	end
	if #missing == 0 then return end

	DatabaseService.Update(player, function(draft)
		for _, name in missing do
			EquipmentService.GiveCosmetic(draft, name)
		end
		return true
	end)
end

-- Passes bought where this server could not see: on the website, or in another server.
local function syncPasses(player: Player)
	for _, offer in ShopCore.OFFERS do
		if offer.GamePassId == 0 then continue end
		local profile = DatabaseService.Get(player)
		if not profile or ShopCore.HasPass(profile, offer.Name) then continue end
		local ok, isOwned =
			pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, offer.GamePassId)
		if ok and isOwned and player.Parent then grantPass(player, offer) end
	end
end

-- Takes every gift waiting in `player`'s inbox into their profile, then empties it of them once they are saved. A gift
-- whose receipt is already in the profile was taken before a crash: it is only cleared. One this server does not know
-- (an offer newer than it) stays for one that does.
local function takeInbox(player: Player)
	local key = userKey.Of(player.UserId)
	local ok, entries = pcall(inbox.GetAsync, inbox, key)
	if not ok or type(entries) ~= "table" or #entries == 0 then return end

	local ids: { [string]: boolean } = {}
	local taken: { TInboxEntry } = {}
	local refunds: { number } = {}
	local isWritten = DatabaseService.Update(player, function(profile)
		for _, entry: TInboxEntry in entries do
			local offer = ShopCore.ByName[entry.Offer]
			if not offer then continue end
			ids[entry.Id] = true
			if not DatabaseService.ClaimReceipt(profile, `gift:{entry.Id}`) then continue end
			table.insert(refunds, grant(profile, offer, true, ShopService.IsRandomRestricted(player)))
			table.insert(taken, entry)
		end
		return true
	end)

	if not isWritten then return end

	for index, entry in taken do
		if not player.Parent then continue end
		syncSlots(player, ShopCore.ByName[entry.Offer])
		ServerNetworkShop.Granted.Fire(player, offerIndex[entry.Offer], entry.From, refunds[index])
	end

	-- Left in the inbox, they are found in the profile or taken again the next time they load.
	if not next(ids) or not DatabaseService.SaveAsync(player) then return end
	pcall(inbox.UpdateAsync, inbox, key, function(current: { TInboxEntry }?)
		local kept = {}
		for _, entry in current or {} do
			if not ids[entry.Id] then table.insert(kept, entry) end
		end
		return kept, { player.UserId }
	end)
end

local function claim(player: Player)
	isClaimDue[player] = true
	if isClaiming[player] then return end
	isClaiming[player] = true

	while isClaimDue[player] do
		isClaimDue[player] = nil
		takeInbox(player)
	end

	isClaiming[player] = nil
end

-- The next gift `giver` paid for that is not in `tried` yet.
local function nextGift(giver: Player, tried: { [string]: boolean }): { Id: string, Offer: string, UserId: number }?
	local profile = DatabaseService.Get(giver)
	local outgoing = if profile then profile.GiftsOut else nil
	for _, gift in outgoing or {} do
		if not tried[gift.Id] then return gift end
	end

	return nil
end

-- Writes the gifts `giver` paid for into their receivers' inboxes, then out of the giver's profile. Run once a gift
-- receipt is saved and as the giver loads, so one a crash left behind still goes.
local function deliver(giver: Player)
	if isDelivering[giver] then return end
	isDelivering[giver] = true

	local tried: { [string]: boolean } = {}
	while true do
		-- Read again each time: a gift paid for meanwhile goes too.
		local gift = nextGift(giver, tried)
		if not gift then break end
		tried[gift.Id] = true

		local isIn = false
		local ok = pcall(inbox.UpdateAsync, inbox, userKey.Of(gift.UserId), function(current: { TInboxEntry }?)
			local entries = current or {}
			for _, entry in entries do
				if entry.Id ~= gift.Id then continue end
				isIn = true
				return nil
			end
			if #entries >= Tune.MAX_INBOX then return nil end
			table.insert(entries, { Id = gift.Id, Offer = gift.Offer, From = giver.DisplayName })
			isIn = true
			return entries, { gift.UserId }
		end)
		if not ok or not isIn then continue end

		DatabaseService.Update(giver, function(draft)
			local list = draft.GiftsOut or {}
			for index, entry in list do
				if entry.Id == gift.Id then table.remove(list, index) end
			end
			draft.GiftsOut = if #list > 0 then list else nil
			return true
		end)

		local receiver = Players:GetPlayerByUserId(gift.UserId)
		ServerNetworkShop.GiftResult.Fire(
			giver,
			offerIndex[gift.Offer],
			if receiver then receiver.DisplayName else "",
			GIFT_SENT
		)
		if receiver then task.spawn(claim, receiver) end
	end

	isDelivering[giver] = nil
end

local function registerProducts()
	for productId, entry in ShopCore.ByProduct do
		local offer = entry.Offer
		if not entry.IsGift then
			PurchasesService.Register(productId, function(player, profile)
				local refund = grant(profile, offer, false, ShopService.IsRandomRestricted(player))
				return true,
					function()
						syncSlots(player, offer)
						ServerNetworkShop.Granted.Fire(player, offerIndex[offer.Name], "", refund)
					end
			end)
			continue
		end

		-- With no pick for this offer to go to (it was overwritten by another), the giver gets it themselves.
		PurchasesService.Register(productId, function(player, profile, receiptId)
			local pending = profile.PendingGift
			if not pending or pending.Offer ~= offer.Name or pending.UserId == player.UserId then
				local refund = grant(profile, offer, true, ShopService.IsRandomRestricted(player))
				return true,
					function()
						syncSlots(player, offer)
						ServerNetworkShop.Granted.Fire(player, offerIndex[offer.Name], "", refund)
					end
			end

			local outgoing = profile.GiftsOut or {}
			table.insert(outgoing, { Id = receiptId, Offer = offer.Name, UserId = pending.UserId })
			profile.GiftsOut = outgoing
			profile.PendingGift = nil
			return true,
				function()
					-- Unsaved, it would be in the inbox with the giver's pick still to be granted again.
					if DatabaseService.SaveAsync(player) then deliver(player) end
				end
		end)
	end
end

-- Tells `player` whether they are a Plus member: the weapons screen's Plus gun and its card read it.
local function sendPlus(player: Player)
	ServerNetworkShop.Plus.Fire(player, ShopService.IsPlusMember(player))
end

-- The console's `plus`: `player` counts as a Plus member (true), not (false), or as Roblox says (nil).
function ShopService.SetPlusOverride(player: Player, isMember: boolean?)
	plusOverrides[player] = isMember
	sendPlus(player)
end

-- The console's `premium`, as SetPlusOverride.
function ShopService.SetPremiumOverride(player: Player, isPremium: boolean?)
	premiumOverrides[player] = isPremium
end

-- The console's `policy`: paid random items off for `player` (true), on (false), or as PolicyService says (nil). What
-- depends on it is sent again, as when PolicyService answers.
function ShopService.SetRestrictedOverride(player: Player, isRestricted: boolean?)
	restrictedOverrides[player] = isRestricted
	local profile = DatabaseService.Get(player)
	if profile then DatabaseService.OnProfileChanged:Fire(player, profile) end
end

ShopService.OnStart = function()
	registerProducts()
end

ShopService.OnPlayerConnected = function(player: Player)
	-- A member mid-session (subscribed from the Plus card, or on the website) hears at once.
	pcall(function()
		player:GetPropertyChangedSignal("HasRobloxSubscription"):Connect(function()
			sendPlus(player)
		end)
	end)

	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	if not player.Parent then return end
	restricted[player] = not ok or policy.ArePaidRandomItemsRestricted == true

	-- What depends on it (the shop, the spins' count) is sent again. An answer after the profile loaded is the case
	-- this covers: every mirror of the profile resends on this signal.
	local profile = DatabaseService.Get(player)
	if profile then DatabaseService.OnProfileChanged:Fire(player, profile) end
end :: TPlayerEvents.OnPlayerConnected

ShopService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	send(player, profile, true)
	ServerNetworkShop.Vips.Fire(player, vipIds())
	sendPlus(player)

	keepBundles(player)
	syncPasses(player)
	deliver(player)
	claim(player)
end :: TPlayerEvents.OnDataLoaded

ShopService.OnPlayerDisconnected = function(player: Player)
	restricted[player] = nil
	plusOverrides[player] = nil
	premiumOverrides[player] = nil
	restrictedOverrides[player] = nil
	lastState[player] = nil
	isClaiming[player] = nil
	isClaimDue[player] = nil
	isDelivering[player] = nil
	if vips[player] then
		vips[player] = nil
		sendVips()
	end
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	send(player, profile)
end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, isPurchased: boolean)
	local offer = ShopCore.ByPass[passId]
	if isPurchased and offer then grantPass(player, offer) end
end)

-- The Plus prompt closed: answered whatever happened, so the card that asked lifts its dim. A subscription that went
-- through is told again by the property's change when Roblox sets it.
pcall(function()
	(MarketplaceService :: any).PromptRobloxSubscriptionPurchaseFinished:Connect(function(player: Player)
		sendPlus(player)
	end)
end)

-- Roblox's Plus prompt, asked from the card of a gun members claim for free (TGun.IsPlus): only such a gun asks, and a
-- member is only told so. Prompted from the server, as Roblox's own examples do.
ClientNetworkShop.GetPlus.On(function(player: Player, gunId: number)
	local gun = DataCore.Weapons.ById[gunId]
	if not gun or not gun.IsPlus or not SwitchesCore.IsOn("Weapons", gun.Name) then return end
	if ShopService.IsPlusMember(player) then
		sendPlus(player)
		return
	end

	local ok = pcall(function()
		(MarketplaceService :: any):PromptRobloxSubscriptionPurchase(player)
	end)
	if not ok then sendPlus(player) end
end)

-- A gift pick: the giver's and the receiver's profiles loaded, the receiver here and not the giver, able to hold it
-- (not held already, nothing random where it is restricted for either). The pick is saved in the giver's profile, so
-- the receipt finds it on any server, and only then is the gift product prompted: with the pick lost to a crash, the
-- giver would get the gift themselves.
ClientNetworkShop.Gift.On(function(player: Player, index: number, userId: number)
	local offer = ShopCore.OFFERS[index]
	if not offer or offer.GiftProductId == 0 then return end
	local receiver = Players:GetPlayerByUserId(userId)
	local receiverProfile = if receiver then DatabaseService.Get(receiver) else nil
	local name = if receiver then receiver.DisplayName else ""
	-- A paid random item is refused if either side may not have one. A bundle holding spins or brews is refused only if
	-- the giver may not: they would be buying random items for somebody else, and a restricted receiver is paid Gems
	-- in their place (grant).
	local isGiverRestricted = ShopService.IsRandomRestricted(player)
	local isRandomRefused = if offer.IsRandomItem
		then isGiverRestricted or (receiver ~= nil and ShopService.IsRandomRestricted(receiver))
		else ShopCore.HasRandomContent(offer) and isGiverRestricted
	local isOff = not SwitchesCore.IsSystemOn(ESystems.Gifts)
		or not ShopCore.IsOnSale(offer)
		or not SwitchesCore.IsProductOn(offer.GiftProductId)
	if
		not receiver
		or isOff
		or receiver == player
		or not receiverProfile
		or ShopCore.IsOwned(receiverProfile, offer)
		or isRandomRefused
	then
		ServerNetworkShop.GiftResult.Fire(player, index, name, GIFT_REFUSED)
		return
	end

	local isKept = DatabaseService.Update(player, function(profile)
		profile.PendingGift = { Offer = offer.Name, UserId = userId }
		return true
	end)
	if not isKept then return end
	if not DatabaseService.SaveAsync(player) then
		ServerNetworkShop.GiftResult.Fire(player, index, name, GIFT_REFUSED)
		return
	end
	MarketplaceService:PromptProductPurchase(player, offer.GiftProductId)
end)

return Ignis.Register(ShopService)
