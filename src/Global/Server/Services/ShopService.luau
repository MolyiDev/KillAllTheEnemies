-- The shop's purchases (ShopCore), in both places: every Gem pack, bundle and pass bought for oneself or as a gift,
-- which passes each player holds (bought here, on the game's page, or given), who is VIP, and who is a Roblox Plus
-- member (the guns members claim for free, TGun.IsPlus, are LoadoutService's). What another service sells (a slot, a
-- black market weapon: TOffer.HasOwnGrant) is given to somebody else here too.
--
-- A GIFT GOES THROUGH THE RECEIVER'S INBOX, a DataStore key of their own that any server may write: the receipt moves
-- the buyer's pick (PendingGift) into their GiftsOut in the write that claims it, the inbox is written from there, and
-- the receiver takes it into their profile with a receipt of its own. Each step is in the DataStore before the next one
-- starts (SaveAsync) and can be retried, so a gift is never lost or granted twice. It goes to anybody in the server or
-- any friend who has played: nothing of an absent friend's save is written, their own server takes the gift, told over
-- MessagingService if they are in a lobby now, else as they next load into one. Never in a match, which has no receipt
-- to tell them with.
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local UserService = game:GetService("UserService")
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
local passTrials = require(script.Parent.Parent.Utils.passTrials)
local freeTrials = require(script.Parent.Parent.Utils.freeTrials)
local prizes = require(script.Parent.Parent.Utils.prizes)
local userKey = require(script.Parent.Parent.Utils.userKey)
local getStoreName = require(ReplicatedStorage.GlobalShared.Utils.Functions.getStoreName)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EGiftResult = require(ReplicatedStorage.Types.Enums.EGiftResult)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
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
	-- PolicyService asked again this long after each failure, then every POLICY_POLL_SECONDS until it answers.
	POLICY_RETRY_SECONDS = { 1, 2, 4 },
	POLICY_POLL_SECONDS = 30,
	-- What is paid as a player joins (a gift, a receipt from another server, a pass) waits this long from the join for
	-- PolicyService's first answer, then goes on as restricted.
	POLICY_WAIT_SECONDS = 10,
	-- A pass's ownership asked again this long after Roblox did not answer; past the last, the next join asks.
	PASS_RETRY_SECONDS = { 2, 5, 15 },
	-- A client's ask to look for a free trial (Shop.CheckTrials) is answered at most this often a player.
	TRIAL_CHECK_SECONDS = 5,
})

-- What GivePasses leaves out of a bundle: its caller gives all of these itself, and a gun already owned would be paid in
-- Gems.
local KEPT_KINDS =
	table.freeze({ Gun = true, Class = true, Equipment = true, Cosmetic = true }) :: { [string]: boolean }

-- What keepPolicy writes, the only root its write clones.
local POLICY_ROOTS = table.freeze({ "IsRandomRestricted" })

local IS_MATCH = game.PlaceId == EPlaceIds.Game
-- Told between servers: the user id a gift was just written for.
local TOPIC = "Gifts"

local ShopService = {}

local inbox = DataStoreService:GetDataStore(`{getStoreName()}_Gifts`)
-- The inbox as it is now: the default read answers from up to 4 s ago, before a gift another server just wrote.
local fresh = Instance.new("DataStoreGetOptions")
fresh.UseCache = false
local offerIndex = ShopCore.IndexOf

-- PolicyService's word per player: nil (restricted) until it has answered, so nothing random is sold before it does.
local restricted: { [Player]: boolean } = {}
local connectedAt: { [Player]: number } = {}
-- Whether the engine tells a pass bought from one on a free trial (GetPassOwnershipAsync's Owned). Without it only
-- UserOwnsGamePassAsync is left, which a trial makes true as well.
local canTellTrials = false
pcall(function()
	canTellTrials = type((MarketplaceService :: any).GetPassOwnershipAsync) == "function"
end)
-- The last State each player was sent, so a profile change that does not touch it sends nothing.
local lastState: { [Player]: string } = {}
local vips: { [Player]: boolean } = {}
local isClaiming: { [Player]: boolean } = {}
-- A gift that came in while its receiver's inbox was being taken: it is read again.
local isClaimDue: { [Player]: boolean } = {}
local isDelivering: { [Player]: boolean } = {}
-- Whose gift pick is being checked: one at a time a giver, as each may read a save and a friendship off the web.
local isPicking: { [Player]: boolean } = {}
-- The console's stand-ins for what Roblox says of a player (`plus`, `premium`, `policy`); none keeps Roblox's word.
local plusOverrides: { [Player]: boolean? } = {}
local premiumOverrides: { [Player]: boolean? } = {}
local restrictedOverrides: { [Player]: boolean? } = {}
-- The console's `trial`: trying every pass a trial unlocks (true), none (false), or as Roblox says (nil).
local trialOverrides: { [Player]: boolean? } = {}
local trialCheckedAt: { [Player]: number } = {}
-- The passes Roblox is being asked about for each player (by offer), and whether as one just bought (confirmPass).
local confirming: { [Player]: { [string]: { IsJustBought: boolean } } } = {}

-- Whether paid random items (the spins' extras and luck) are off for this player.
function ShopService.IsRandomRestricted(player: Player): boolean
	local override = restrictedOverrides[player]
	if override ~= nil then return override end
	return restricted[player] ~= false
end

-- Yields until PolicyService has first answered for `player`, at most Tune.POLICY_WAIT_SECONDS from their join, so
-- what is paid as they load is not paid as restricted only for coming first. Past it, restricted it is.
function ShopService.AwaitPolicy(player: Player)
	if restrictedOverrides[player] ~= nil then return end
	local giveUpAt = (connectedAt[player] or os.clock()) + Tune.POLICY_WAIT_SECONDS
	while restricted[player] == nil and player.Parent and os.clock() < giveUpAt do
		task.wait(0.25)
	end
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
-- owned is paid as its price in Gems, and an outfit slot past the last as its Robux. A pass held already is paid as its
-- Robux in Gems: a gift the receiver got meanwhile, or the Starter Pack's product bought twice before the first reached
-- them, so nothing paid for is lost. `isGift` says who paid. `isRandomRestricted`: spins and brews are paid as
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
	-- Bought during its free trial: the trial is settled, with no question at its end.
	freeTrials.End(profile, offer.Name, true)
	if ShopCore.IsKept(offer) then
		if ShopCore.HasPass(profile, offer.Name) then
			refund = ShopCore.RobuxToGems(offer.Robux)
			profile.Gems += refund
			return refund
		end
		profile.Entitlements[offer.Name] = true
	end

	return prizes.Grant(profile, offer.Contents, { IsRandomRestricted = isRandomRestricted, IsPaid = true }).Refund
end

-- The locker hears of an outfit slot an offer opened (EquipmentService sends its slots with the looks).
local function syncSlots(player: Player, offer: ShopCore.TOffer)
	for _, content in offer.Contents do
		if content.Kind ~= "OutfitSlots" then continue end
		EquipmentService.SyncLooks(player)
		return
	end
end

local function stateOf(player: Player, profile: TProfile.TProfile): ({ number }, boolean, { number })
	local owned, trying = {}, {}
	for index, offer in ShopCore.OFFERS do
		if ShopCore.IsOwned(profile, offer) then
			table.insert(owned, index)
		elseif passTrials.Has(player, offer.Name) then
			table.insert(trying, index)
		end
	end

	return owned, ShopService.IsRandomRestricted(player), trying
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
	local owned, isRestricted, trying = stateOf(player, profile)
	local starterEndsAt = profile.StarterEndsAt or 0
	local key = `{table.concat(owned, ",")}|{isRestricted}|{table.concat(trying, ",")}|{starterEndsAt}`
	if isForced or lastState[player] ~= key then
		lastState[player] = key
		ServerNetworkShop.State.Fire(player, owned, isRestricted, trying, starterEndsAt)
	end

	local isVip = ShopCore.HasPass(profile, "Vip")
	if (vips[player] == true) == isVip then return end
	vips[player] = if isVip then true else nil
	sendVips()
end

-- Puts the end of `player`'s Starter Pack `seconds` from now, or forgets it (nil: its clock starts again in the next
-- lobby they load into). The console's `starterpack`.
function ShopService.SetStarterLeft(player: Player, seconds: number?): boolean
	return DatabaseService.Update(player, function(profile)
		profile.StarterEndsAt = if seconds then os.time() + seconds else nil
		return true
	end)
end

-- Starts the clock of `player`'s Starter Pack in the first lobby they load into with a match behind them (the
-- tutorial's is none), held already or not, so its card goes from every shop in the end.
local function startStarterClock(player: Player)
	local profile = DatabaseService.Get(player)
	if IS_MATCH or not profile or profile.StarterEndsAt then return end
	local last = profile.LastMatch
	if not last or last.TutorialGold then return end
	ShopService.SetStarterLeft(player, ShopCore.STARTER_SECONDS)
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

-- Gives `player` every pass and bundle they lack in one write, with no receipt on their screen (the console's `gift
-- everything`): each one's Gems, spins, brews and outfit slots, but not its guns, classes, pieces or cosmetics (KEPT_KINDS).
-- Returns how many were new.
function ShopService.GivePasses(player: Player): number
	local given = 0
	DatabaseService.Update(player, function(profile)
		local contents = {}
		for _, offer in ShopCore.OFFERS do
			if not ShopCore.IsKept(offer) or ShopCore.HasPass(profile, offer.Name) then continue end
			freeTrials.End(profile, offer.Name, true)
			profile.Entitlements[offer.Name] = true
			given += 1
			for _, content in offer.Contents do
				if not KEPT_KINDS[content.Kind] then table.insert(contents, content) end
			end
		end
		if given == 0 then return false end
		AnalyticsEventsService.SetSource(profile, EEconomySources.Console)
		prizes.Grant(profile, contents, { IsRandomRestricted = ShopService.IsRandomRestricted(player) })
		return true
	end)
	-- An outfit slot opened goes with the looks.
	if given > 0 then EquipmentService.SyncLooks(player) end

	return given
end

-- Takes a pass or bundle back from `player` (the console's `take offer`). What came in it is the caller's to take. One
-- they own on Roblox comes back, contents and all, the next time they join (syncPasses).
function ShopService.TakeOffer(player: Player, offer: ShopCore.TOffer): boolean
	return DatabaseService.Update(player, function(profile)
		if not ShopCore.HasPass(profile, offer.Name) then return false end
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
		if not ShopCore.IsKept(offer) or not ShopCore.HasPass(profile, offer.Name) then continue end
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

-- Whether `player` bought the pass `passId`, nil when Roblox did not answer. A free trial is not bought: it gives
-- nothing for good, and for the session only what a pass of ShopCore.TRIALS unlocks (followTrial); every other pass's
-- trial stays off on Roblox. Only an engine without GetPassOwnershipAsync asks UserOwnsGamePassAsync,
-- which counts a trial as bought; an error of GetPassOwnershipAsync never falls back to it.
local function isPassBought(player: Player, passId: number): boolean?
	if not canTellTrials then
		local ok, isOwned = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
		return if ok then isOwned == true else nil
	end
	local ok, ownership = pcall(function()
		return (MarketplaceService :: any):GetPassOwnershipAsync(player, passId)
	end)
	if not ok or type(ownership) ~= "table" or type(ownership.Owned) ~= "boolean" then return nil end
	return ownership.Owned
end

-- Whether `player`, who has not bought `offer`'s pass, is trying it: a free trial, which UserOwnsGamePassAsync counts
-- and GetPassOwnershipAsync's Owned does not. Only for a pass a trial unlocks (ShopCore.TRIALS), and asked each time it
-- matters (the join, a prompt closing, the locker opening, Shop.CheckTrials): Roblox fires nothing as a trial ends, and
-- for now nothing as one starts from its Shop either (a Roblox bug, 2026-12-18).
local function followTrial(player: Player, offer: ShopCore.TOffer)
	if not canTellTrials or not ShopCore.TRIALS[offer.Name] then return end
	local isTrying = trialOverrides[player]
	if isTrying == nil then
		local ok, isActive =
			pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, offer.GamePassId)
		if not ok or not player.Parent then return end
		isTrying = isActive == true
	end
	if not passTrials.Set(player, offer.Name, isTrying == true) then return end

	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
	EquipmentService.Redraw(player)
end

-- Asks Roblox about `offer`'s pass until confirmPass has its answer.
local function askPass(player: Player, offer: ShopCore.TOffer, asking: { IsJustBought: boolean })
	ShopService.AwaitPolicy(player)
	local tries = 0
	while player.Parent do
		local profile = DatabaseService.Get(player)
		if not profile or ShopCore.HasPass(profile, offer.Name) then return end
		local isBought = isPassBought(player, offer.GamePassId)
		if not player.Parent then return end
		if isBought then
			grantPass(player, offer)
			return
		end
		if isBought == false then followTrial(player, offer) end
		if isBought == false and not asking.IsJustBought then return end
		tries += 1
		local delay = Tune.PASS_RETRY_SECONDS[tries]
		if not delay then return end
		task.wait(delay)
	end
end

-- Grants `offer`'s pass once Roblox says it was bought, asking again (Tune.PASS_RETRY_SECONDS) while it does not
-- answer, and after a purchase's dialog (`isJustBought`) also while it says not bought: a trial's start closes that
-- dialog as a purchase too. One asking at a time a pass: a client can say its dialog closed on a purchase as often as it
-- likes, and each asking is several web calls.
local function confirmPass(player: Player, offer: ShopCore.TOffer, isJustBought: boolean)
	local mine = confirming[player] or {}
	confirming[player] = mine
	local current = mine[offer.Name]
	if current then
		current.IsJustBought = current.IsJustBought or isJustBought
		return
	end

	local asking = { IsJustBought = isJustBought }
	mine[offer.Name] = asking
	local ok, err = pcall(askPass :: any, player, offer, asking)
	mine[offer.Name] = nil
	if not ok then warn(`[ShopService] asking about {offer.Name} for {player.Name} failed: {err}`) end
end

-- Passes bought where this server could not see: on the website, or in another server.
local function syncPasses(player: Player)
	for _, offer in ShopCore.OFFERS do
		if offer.GamePassId ~= 0 then confirmPass(player, offer, false) end
	end
end

-- Takes every gift waiting in `player`'s inbox into their profile, then empties it of them once they are saved. A gift
-- whose receipt is already in the profile was taken before a crash: it is only cleared. One this server does not know
-- (an offer newer than it) stays for one that does.
local function takeInbox(player: Player)
	ShopService.AwaitPolicy(player)
	local key = userKey.Of(player.UserId)
	local ok, entries = pcall(inbox.GetAsync, inbox, key, fresh)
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
local function nextGift(giver: Player, tried: { [string]: boolean }): TProfile.TGiftOut?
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
			if receiver then receiver.DisplayName else gift.Name or "",
			EGiftResult.Sent
		)
		if receiver then
			task.spawn(claim, receiver)
		else
			pcall(MessagingService.PublishAsync, MessagingService, TOPIC, gift.UserId)
		end
	end

	isDelivering[giver] = nil
end

local function registerProducts()
	for productId, entry in ShopCore.ByProduct do
		local offer = entry.Offer
		if not entry.IsGift then
			if offer.HasOwnGrant then continue end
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

		-- With no pick for this offer to go to (it was overwritten by another), the giver gets it themselves. So does a
		-- purchase made outside the game (its page's store): a pick left from an old dialog must not send it away.
		PurchasesService.Register(productId, function(player, profile, receiptId, _, isInExperience)
			local pending = profile.PendingGift
			if not isInExperience or not pending or pending.Offer ~= offer.Name or pending.UserId == player.UserId then
				local refund = grant(profile, offer, true, ShopService.IsRandomRestricted(player))
				return true,
					function()
						syncSlots(player, offer)
						ServerNetworkShop.Granted.Fire(player, offerIndex[offer.Name], "", refund)
					end
			end

			local outgoing = profile.GiftsOut or {}
			table.insert(outgoing, { Id = receiptId, Offer = offer.Name, UserId = pending.UserId, Name = pending.Name })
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

-- The console's `trial`: `player` tries every pass a trial unlocks (true), none (false), or as Roblox says (nil).
function ShopService.SetTrialOverride(player: Player, isTrying: boolean?)
	trialOverrides[player] = isTrying
	for name in ShopCore.TRIALS do
		local offer = ShopCore.ByName[name]
		if offer then task.spawn(followTrial, player, offer) end
	end
end

-- PolicyService's word on paid random items for `player`, nil when it did not answer.
local function readPolicy(player: Player): boolean?
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	if not ok or type(policy) ~= "table" then return nil end
	return policy.ArePaidRandomItemsRestricted == true
end

-- Keeps Roblox's word on paid random items for `player` in their save, so a gift of one can be checked while they are away
-- (checkPick). Called by whichever comes last, the answer or the profile; what the console says instead is never kept.
local function keepPolicy(player: Player)
	local isRestricted = restricted[player]
	local profile = DatabaseService.Get(player)
	if isRestricted == nil or not profile or profile.IsRandomRestricted == isRestricted then return end
	DatabaseService.Update(player, function(draft)
		draft.IsRandomRestricted = isRestricted
		return true
	end, POLICY_ROOTS)
end

-- Asks PolicyService until it answers, for as long as `player` is here: restricted until then, never for the whole
-- session because one call failed.
local function learnPolicy(player: Player)
	local tries = 0
	while player.Parent do
		local isRestricted = readPolicy(player)
		if not player.Parent then return end
		if isRestricted ~= nil then
			restricted[player] = isRestricted
			keepPolicy(player)
			-- What depends on it (the shop, the level rewards, the spins, the lab, the market) is sent again. An answer
			-- after the profile loaded is the case this covers: every mirror of the profile resends on this signal.
			local profile = DatabaseService.Get(player)
			if profile then DatabaseService.OnProfileChanged:Fire(player, profile) end
			return
		end
		tries += 1
		local delay = Tune.POLICY_RETRY_SECONDS[tries]
		if not delay then
			delay = Tune.POLICY_POLL_SECONDS
			if tries == #Tune.POLICY_RETRY_SECONDS + 1 then
				warn(`PolicyService has not answered for {player.UserId}: paid random items stay off until it does`)
			end
		end
		task.wait(delay)
	end
end

ShopService.OnStart = function()
	registerProducts()
	-- A receipt left by another server comes as its buyer joins, maybe before PolicyService's answer.
	PurchasesService.WaitBeforeGrant(ShopService.AwaitPolicy)

	-- A gift written on another server for somebody here.
	if IS_MATCH then return end
	task.spawn(function()
		local ok, err = pcall(MessagingService.SubscribeAsync, MessagingService, TOPIC, function(message)
			if type(message.Data) ~= "number" then return end
			local receiver = Players:GetPlayerByUserId(message.Data)
			-- One still loading reads the inbox as their profile opens.
			if receiver and DatabaseService.Get(receiver) then claim(receiver) end
		end)
		if not ok then warn("[ShopService] SubscribeAsync failed:", err) end
	end)
end

ShopService.OnPlayerConnected = function(player: Player)
	connectedAt[player] = os.clock()
	task.spawn(learnPolicy, player)

	-- A member mid-session (subscribed from the Plus card, or on the website) hears at once.
	pcall(function()
		player:GetPropertyChangedSignal("HasRobloxSubscription"):Connect(function()
			sendPlus(player)
		end)
	end)
end :: TPlayerEvents.OnPlayerConnected

ShopService.OnDataLoaded = function(player: Player)
	startStarterClock(player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	send(player, profile, true)
	ServerNetworkShop.Vips.Fire(player, vipIds())
	sendPlus(player)

	keepPolicy(player)
	keepBundles(player)
	-- Apart: it waits on PolicyService and on Roblox's retries, which the gifts going out need not.
	task.spawn(syncPasses, player)
	deliver(player)
	if not IS_MATCH then claim(player) end
end :: TPlayerEvents.OnDataLoaded

ShopService.OnPlayerDisconnected = function(player: Player)
	restricted[player] = nil
	connectedAt[player] = nil
	plusOverrides[player] = nil
	premiumOverrides[player] = nil
	restrictedOverrides[player] = nil
	trialOverrides[player] = nil
	trialCheckedAt[player] = nil
	confirming[player] = nil
	passTrials.Forget(player)
	lastState[player] = nil
	isClaiming[player] = nil
	isClaimDue[player] = nil
	isDelivering[player] = nil
	isPicking[player] = nil
	if vips[player] then
		vips[player] = nil
		sendVips()
	end
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	send(player, profile)
end)

-- The dialog closing on a purchase is no proof of one (a free trial's start closes it so too): Roblox is asked.
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, isPurchased: boolean)
	local offer = ShopCore.ByPass[passId]
	if isPurchased and offer then confirmPass(player, offer, true) end
end)

-- The locker opened or Roblox's menu closed, where a free trial may have started (Roblox's Shop): every pass a trial
-- unlocks is asked of Roblox again, a purchase on the game's page found as well. Only the intent, at most once every
-- Tune.TRIAL_CHECK_SECONDS a player, so a client cannot make the server spam Roblox.
ClientNetworkShop.CheckTrials.On(function(player: Player)
	local now = os.clock()
	local checkedAt = trialCheckedAt[player]
	if checkedAt and now - checkedAt < Tune.TRIAL_CHECK_SECONDS then return end
	trialCheckedAt[player] = now
	for name in ShopCore.TRIALS do
		local offer = ShopCore.ByName[name]
		if offer and offer.GamePassId ~= 0 then confirmPass(player, offer, false) end
	end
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

-- The save of a friend of `giver`'s who is not in this server, read and never written; nil and why (EGiftResult). Yields.
local function absentProfile(giver: Player, userId: number): (TProfile.TProfile?, number)
	if userId % 1 ~= 0 or userId <= 0 then return nil, EGiftResult.Left end
	local isKnown, isFriend = pcall(giver.IsFriendsWithAsync, giver, userId)
	if not isKnown then return nil, EGiftResult.Failed end
	if not isFriend then return nil, EGiftResult.Left end
	local profile, why = DatabaseService.ReadUser(userId)
	if profile then return profile, EGiftResult.Sent end
	return nil, if why == DatabaseService.NO_SAVE then EGiftResult.NeverPlayed else EGiftResult.Failed
end

-- The display name of somebody not in this server, nil when Roblox will not say. Yields.
local function absentName(userId: number): string?
	local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, { userId })
	local info = if ok and type(infos) == "table" then infos[1] else nil
	return if info then info.DisplayName else nil
end

-- Whether `offer` may be bought for somebody by `giver` now, whoever it is for.
local function isGiftable(giver: Player, offer: ShopCore.TOffer): boolean
	if not SwitchesCore.IsSystemOn(ESystems.Gifts) or not ShopCore.IsOnSale(offer) then return false end
	if not SwitchesCore.IsProductOn(offer.GiftProductId) then return false end
	local profile = DatabaseService.Get(giver)
	if ShopCore.IsOver(offer.Name, if profile then profile.StarterEndsAt or 0 else 0, os.time()) then return false end
	-- They would be buying random items for somebody else.
	local isRandom = offer.IsRandomItem == true or ShopCore.HasRandomContent(offer)
	return not (isRandom and ShopService.IsRandomRestricted(giver))
end

-- Whether `offer` could give the player `userId` nothing more once every gift paid for has reached them: those in their
-- inbox, and those of `giver`'s still to be written there. `saved` is the save of somebody not here. Nil when it cannot
-- be told now. Yields.
local function isFilled(
	giver: Player,
	receiver: Player?,
	userId: number,
	saved: TProfile.TProfile,
	offer: ShopCore.TOffer
): boolean?
	local ok, entries = pcall(inbox.GetAsync, inbox, userKey.Of(userId), fresh)
	-- Read after the inbox, or a gift they took meanwhile would count twice.
	local held = if receiver then DatabaseService.Get(receiver) else saved
	if not ok or not held then return nil end

	local seen: { [string]: boolean } = {}
	local waiting: { ShopCore.TOffer } = {}
	local function count(id: string, name: string)
		local gift = ShopCore.ByName[name]
		-- One already taken stays in the inbox until their save is written.
		if not gift or seen[id] or DatabaseService.HasReceipt(held, `gift:{id}`) then return end
		seen[id] = true
		table.insert(waiting, gift)
	end
	for _, entry: TInboxEntry in if type(entries) == "table" then entries else {} do
		count(entry.Id, entry.Offer)
	end
	local profile = DatabaseService.Get(giver)
	for _, gift in if profile then profile.GiftsOut or {} else {} do
		if gift.UserId == userId then count(gift.Id, gift.Offer) end
	end

	return ShopCore.IsOwned(held, offer, waiting)
end

-- How `giver`'s pick of the player `userId` for `offer` stands (EGiftResult.Sent: it may be paid for), and the
-- receiver's display name. Somebody absent is a friend who has played (absentProfile). A pass that is a paid random item is
-- never sold for somebody who may not have it, nor turned into Gems on them: PolicyService answers only for players here,
-- so for a friend away it is what it last said, kept in their save (keepPolicy), and no word yet is a no. A bundle
-- holding spins or brews may always be given, as those are paid to a restricted receiver as Gems (grant). What waits
-- for them counts as held (isFilled), so no more slots are paid for than they have left. Yields.
local function checkPick(giver: Player, offer: ShopCore.TOffer, userId: number): (number, string?)
	local receiver = Players:GetPlayerByUserId(userId)
	if receiver == giver or not isGiftable(giver, offer) then return EGiftResult.NotAllowed, nil end

	local profile: TProfile.TProfile?
	if receiver then
		profile = DatabaseService.Get(receiver)
		if not profile then return EGiftResult.Failed, nil end
	else
		local result
		profile, result = absentProfile(giver, userId)
		if not profile then return result, nil end
	end
	local held = profile :: TProfile.TProfile
	if ShopCore.IsOwned(held, offer) then return EGiftResult.HasIt, nil end
	if ShopCore.IsLimited(offer) then
		local isFull = isFilled(giver, receiver, userId, held, offer)
		if isFull == nil then return EGiftResult.Failed, nil end
		if isFull then return EGiftResult.HasIt, nil end
	end
	if offer.IsRandomItem then
		local isRestricted = if receiver
			then ShopService.IsRandomRestricted(receiver)
			else held.IsRandomRestricted ~= false
		if isRestricted then return EGiftResult.NotAllowed, nil end
	end

	return EGiftResult.Sent, if receiver then receiver.DisplayName else absentName(userId)
end

-- A gift pick, checked (checkPick). It is saved in the giver's profile, so the receipt finds it on any server, and only
-- then is the gift product prompted: with the pick lost to a crash, the giver would get the gift themselves.
ClientNetworkShop.Gift.On(function(player: Player, index: number, userId: number)
	local offer = ShopCore.GIFTS[index]
	if not offer or offer.GiftProductId == 0 then return end
	if isPicking[player] then
		ServerNetworkShop.GiftResult.Fire(player, index, "", EGiftResult.Failed)
		return
	end

	isPicking[player] = true
	local ok, result, name = pcall(checkPick, player, offer, userId)
	if not ok then
		warn(`[ShopService] checking {player.Name}'s gift of {offer.Name} failed: {result}`)
		result = EGiftResult.Failed
	end
	if result == EGiftResult.Sent then
		local isKept = DatabaseService.Update(player, function(profile)
			profile.PendingGift = { Offer = offer.Name, UserId = userId, Name = name }
			return true
		end)
		if not isKept or not DatabaseService.SaveAsync(player) then result = EGiftResult.Failed end
	end
	isPicking[player] = nil
	if not player.Parent then return end

	if result ~= EGiftResult.Sent then
		ServerNetworkShop.GiftResult.Fire(player, index, "", result)
		return
	end
	MarketplaceService:PromptProductPurchase(player, offer.GiftProductId)
end)

return Ignis.Register(ShopService)
