-- What a Robux purchase's receipt shows (the card that drops and the lines it prints), read off the catalog for an
-- offer granted, received or sent as a gift, and when each of its beats plays. Plain functions: the controller owns
-- the queue and the clock, Receipt draws.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)
local Parts = require(script.Parent.Parts)
local EquipmentParts = require(script.Parent.Parent.EquipmentController.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local TData = require(ReplicatedStorage.Types.TData)

local Palette = Theme.Palette
local GEM = Color3.fromRGB(89, 191, 255)

-- Seconds. The charge (the dim falls, the light gathers) and the drop make the landing; the tab and the name follow
-- it; the lines print a little after, the gaps closing (each SHRINK of the last, not under FLOOR) so they rattle out
-- faster toward the end; a count rolls a little longer for each digit.
local Timing = table.freeze({
	CHARGE = 0.3,
	DROP = 0.16,
	TAB = 0.1,
	NAME = 0.2,
	ROWS = 0.62,
	STAGGER = 0.4,
	STAGGER_FLOOR = 0.2,
	STAGGER_SHRINK = 0.9,
	SLIDE = 0.24,
	ROLL = 0.32,
	ROLL_PER_DIGIT = 0.06,
	RIBBON_AFTER = 0.22,
	FINALE_AFTER = 0.25,
	BUTTON_AFTER = 0.35,
	-- A press lands everything at once, the lines still to come rippling down this far apart (all in one frame, their
	-- rings and flashes stacked into one blur); CONTINUE comes in HURRIED_BUTTON after the last.
	HURRIED_RIPPLE = 0.04,
	HURRIED_BUTTON = 0.12,
})

-- How hard it lands, by the price: the reveal sound of that rarity.
local TIERS = table.freeze({
	{ Below = 300, Tier = "Epic" },
	{ Below = 800, Tier = "Legendary" },
})
local TOP_TIER = "Mythic"
-- The rarities with a reveal of their own.
local REVEAL_TIERS = table.freeze({ Epic = true, Legendary = true, Mythic = true })

-- What a pass gives, a line each.
local PERKS: { [string]: { Types.TReceiptRow } } = table.freeze({
	DoubleGems = {
		{ Count = 2, Prefix = "", Suffix = "x", Text = "GEMS FROM EVERY RUN", Accent = GEM, Picture = EIcons.Gem },
	},
	DoubleXp = {
		{
			Count = 2,
			Prefix = "",
			Suffix = "x",
			Text = "XP FROM EVERY RUN",
			Accent = Palette.Violet,
			Picture = EIcons.Rank,
		},
	},
	DoubleShards = {
		{
			Count = 2,
			Prefix = "",
			Suffix = "x",
			Text = "SHARDS FROM EVERY KILL",
			Accent = Palette.Gold,
			Picture = EIcons.ShardMagic,
		},
	},
	ExtraSpin = {
		{ Count = 1, Text = "FREE DAILY SPIN, EVERY DAY", Accent = Palette.Green, Picture = EIcons.PrizeWheel },
	},
	Luck = {
		{
			Count = 2,
			Prefix = "",
			Suffix = "x",
			Text = "LUCK ON SPINS AND BREWS",
			Accent = Palette.Green,
			Picture = EIcons.Clover,
		},
		{
			Count = 2,
			Prefix = "",
			Suffix = "x",
			Text = "EQUIPMENT CHANCE",
			Accent = Palette.Green,
			Picture = EIcons.Horseshoe,
		},
	},
	PotionSlot = {
		{ Count = 1, Text = "POTION SLOT IN THE LAB", Accent = Palette.Pink, Picture = EIcons.PotionBottle },
	},
	ExtraBrew = {
		{ Count = 1, Text = "FREE DAILY BREW, EVERY DAY", Accent = Palette.Violet, Picture = EIcons.Cauldron },
	},
	LevelPass = {
		{ Count = 1, Text = "REWARD ON EVERY LEVEL", Accent = Palette.Pink, Picture = EIcons.Rank },
	},
	BoxSkip = {
		{ Text = "BOXES OPEN AT ONCE", Accent = Palette.Pink, Picture = EIcons.Skip },
	},
	OutfitSlot = {
		{ Count = 1, Text = "MORE OUTFIT TO SAVE", Accent = Palette.Green, Picture = EIcons.Hanger },
	},
	EmoteSlot = {
		{ Count = 1, Text = "MORE EMOTE ON YOUR WHEEL", Accent = Palette.Gold, Picture = EIcons.Emotes },
	},
	Colors = {
		{
			Count = #ColorsCore.SWATCHES,
			Prefix = "",
			Text = "COLORS FOR EVERY LOOK",
			Accent = Palette.Violet,
			Picture = EIcons.PaintPalette,
		},
		{ Text = "MOVE, TURN AND SIZE YOUR LOOKS", Accent = Palette.Pink, Picture = EIcons.StyleHat },
	},
})

local Receipts = {}

Receipts.Timing = Timing

-- Who a receipt is for: Giver is who gave it to this player ("" for none), Receiver who this player gave it to (nil
-- for none). Refund is the Gems the server paid in place of what this player held already (a gun or a class owned, a pass held:
-- Shop.Granted's). IsRestricted hides what paid random items give.
export type TContext = {
	Giver: string,
	Receiver: string?,
	Refund: number,
	IsRestricted: boolean,
}

local function tierOf(robux: number): string
	for _, step in TIERS do
		if robux < step.Below then return step.Tier end
	end

	return TOP_TIER
end

local function gemsRow(amount: number, paysGems: boolean): Types.TReceiptRow
	return { Count = amount, Text = "GEMS", Accent = GEM, Picture = EIcons.Gem, PaysGems = paysGems }
end

local function gunRow(name: string): Types.TReceiptRow
	local data = LoadoutCore.ByName[name]
	local rarity = Parts.RARITIES[if data then data.Rarity else "Common"]
	return {
		Text = string.upper(name),
		Accent = rarity.Accent,
		Gun = name,
		Tag = { Text = if data then Parts.GunKind(data) else rarity.Text, Color = rarity.Accent, IsInk = rarity.IsInk },
	}
end

local function vipRows(isRestricted: boolean): { Types.TReceiptRow }
	local gold = Palette.Gold
	local rows: { Types.TReceiptRow } = {
		{ Text = "VIP TAG IN CHAT AND OVER YOUR HEAD", Accent = gold, Picture = EIcons.Crown },
		{
			Count = math.floor(ShopCore.VIP_GEMS * 100 + 0.5),
			Suffix = "%",
			Text = "MORE GEMS AND XP FROM EVERY RUN",
			Accent = GEM,
			Picture = EIcons.Gem,
		},
	}
	if isRestricted then return rows end
	table.insert(
		rows,
		{ Count = 1, Text = "MORE FREE DAILY SPIN", Accent = Palette.Green, Picture = EIcons.PrizeWheel }
	)
	table.insert(
		rows,
		{ Count = 1, Text = "MORE DAILY BREW IN THE LAB", Accent = Palette.Violet, Picture = EIcons.Cauldron }
	)
	return rows
end

-- Whether `offer` was paid whole as its Robux in Gems: a pass, a bundle, a slot or a market weapon given to a player who
-- could hold no more of it (ShopService's grant). No gun's and class's prices refunded beside a bundle's contents come to
-- that (tools/lune/bundles.luau).
local function isPaidWhole(offer: ShopCore.TOffer, context: TContext): boolean
	return (offer.GamePassId ~= 0 or offer.HasOwnGrant == true) and context.Refund == ShopCore.RobuxToGems(offer.Robux)
end

-- What `offer` gave, a line each, in its card's order. A gift's Gems go to the receiver, so none fly here.
local function contentRows(offer: ShopCore.TOffer, context: TContext): { Types.TReceiptRow }
	local paysGems = context.Receiver == nil
	if isPaidWhole(offer, context) then return { gemsRow(context.Refund, paysGems) } end
	if offer.Section == "Passes" then
		if offer.Name == "Vip" then
			local rows = vipRows(context.IsRestricted)
			table.insert(rows, 1, gemsRow(offer.Contents[1].Amount :: number, paysGems))
			return rows
		end
		return PERKS[offer.Name] or {}
	end

	local rows: { Types.TReceiptRow } = {}
	for _, content in offer.Contents do
		if content.Kind == "Gems" then
			table.insert(rows, gemsRow(content.Amount :: number, paysGems))
		elseif content.Kind == "Class" then
			local class = DataCore.Classes.ById[content.ClassId :: number]
			local rarity = Parts.RARITIES[class.Rarity]
			table.insert(rows, {
				Text = string.upper(class.Name),
				Accent = rarity.Accent,
				Picture = class.Icon,
				Tag = { Text = Parts.ClassKind(class), Color = rarity.Accent, IsInk = rarity.IsInk },
			})
		elseif content.Kind == "Gun" then
			table.insert(rows, gunRow(content.Name :: string))
		elseif content.Kind == "Equipment" then
			local item = EquipmentCore.ByName[content.Name :: string]
			local rarity = Parts.RARITIES[item.Rarity]
			table.insert(rows, {
				Text = string.upper(item.Name),
				Accent = rarity.Accent,
				-- Its slot's mark, as the equipment page draws it.
				Picture = EquipmentParts.SLOT_GLYPHS[item.Slot],
				Tag = { Text = Parts.PieceKind(item), Color = rarity.Accent, IsInk = rarity.IsInk },
			})
		elseif content.Kind == "Cosmetic" then
			local look = EquipmentCore.LookByName[content.Name :: string]
			local rarity = Parts.RARITIES[look.Rarity]
			-- An aura has no model: its picture stands in it. A look with neither picture nor render (Wing Flight, whose
			-- wings are a line of their own) is its place's mark: its render drew an empty box.
			local icon = EquipmentParts.IconOf(look.Id)
			table.insert(rows, {
				Text = string.upper(look.Name),
				Accent = rarity.Accent,
				Picture = icon or EquipmentParts.SLOT_GLYPHS[look.Place],
				Look = if icon or not look.Icon then nil else look.Id,
				Tag = { Text = Parts.LookKind(look), Color = rarity.Accent, IsInk = rarity.IsInk },
			})
		elseif content.Kind == "Spins" or content.Kind == "Brews" then
			local count = content.Amount :: number
			-- Paid as Gems where random items are restricted (ShopService's grant).
			if context.IsRestricted then
				table.insert(rows, gemsRow(count * ShopCore.RANDOM_ITEM_GEMS, paysGems))
			elseif content.Kind == "Spins" then
				table.insert(rows, {
					Count = count,
					Text = if count == 1 then "DAILY SPIN" else "DAILY SPINS",
					Accent = Palette.Green,
					Picture = EIcons.PrizeWheel,
				})
			else
				table.insert(rows, {
					Count = count,
					Text = if count == 1 then "BREW IN THE LAB" else "BREWS IN THE LAB",
					Accent = Palette.Violet,
					Picture = EIcons.Cauldron,
				})
			end
		elseif content.Kind == "Snacks" then
			local count = content.Amount :: number
			if context.IsRestricted then
				table.insert(rows, gemsRow(count * BoxesCore.SNACK_GEMS, paysGems))
			else
				table.insert(rows, {
					Count = count,
					Text = "BOX SNACKS",
					Accent = Palette.Gold,
					Picture = EIcons.BoxSnack,
				})
			end
		elseif content.Kind == "OutfitSlots" then
			local count = content.Amount :: number
			table.insert(rows, {
				Count = count,
				Text = if count == 1 then "OUTFIT SLOT" else "OUTFIT SLOTS",
				Accent = Palette.Pink,
				Picture = EIcons.Hanger,
			})
		end
	end

	if context.Refund > 0 then
		table.insert(rows, {
			Count = context.Refund,
			Text = "GEMS FOR WHAT YOU OWN",
			Accent = GEM,
			Picture = EIcons.Gem,
			PaysGems = paysGems,
		})
	end

	-- A Gem pack's bonus over the smallest one, or a pack of snacks', as its card words it.
	if offer.Section == "Gems" or offer.Section == "Snacks" then
		local bonus = if offer.Section == "Gems" then ShopCore.GemsBonus(offer) else ShopCore.SnacksBonus(offer)
		if bonus > 0.05 then
			table.insert(rows, {
				Count = math.floor(bonus * 100),
				Suffix = "%",
				Text = "MORE THAN THE SMALLEST PACK",
				Accent = Palette.Gold,
				Picture = EIcons.ArrowUp,
				IsTinted = true,
			})
		end
	end

	return rows
end

-- The looks `offer` gave this player, for EQUIP. Nil for a gift given away, or one paid whole in Gems.
local function wearsOf(offer: ShopCore.TOffer, context: TContext): { number }?
	if context.Receiver or isPaidWhole(offer, context) then return nil end
	local wears = {}
	for _, content in offer.Contents do
		if content.Kind ~= "Equipment" and content.Kind ~= "Cosmetic" then continue end
		table.insert(wears, EquipmentCore.LookByName[content.Name :: string].Id)
	end

	return if #wears > 0 then wears else nil
end

-- Where what a receipt gave is put on and taken off.
function Receipts.WhereOf(wears: { number }): string
	local hasPiece, hasCosmetic = false, false
	for _, lookId in wears do
		if EquipmentCore.LookById[lookId].Piece then
			hasPiece = true
		else
			hasCosmetic = true
		end
	end
	if hasPiece and hasCosmetic then return "WEAR THEM OR TAKE THEM OFF IN CHARACTER" end
	return if hasPiece
		then "WEAR IT OR TAKE IT OFF IN CHARACTER > EQUIPMENT"
		else "WEAR IT OR TAKE IT OFF IN CHARACTER > COSMETICS"
end

-- The receipt for `offer`.
function Receipts.Build(offer: ShopCore.TOffer, context: TContext): Types.TReceipt
	local look = Parts.LOOKS[offer.Name]
	local isPass = offer.Section == "Passes"
	-- The tab and the name are drawn as given (a player's name may be in them): in the player's language here.
	local tab = Translate.T("THANK YOU!")
	if context.Receiver then
		tab = if context.Receiver ~= ""
			then Translate.F("GIFT TO {name}", { name = string.upper(context.Receiver) })
			else Translate.T("GIFT SENT!")
	elseif context.Giver ~= "" then
		tab = Translate.F("FROM {name}", { name = string.upper(context.Giver) })
	end

	local receipt: Types.TReceipt = {
		Offer = offer.Name,
		Theme = offer.Name,
		Section = offer.Section,
		Tab = tab,
		Name = if offer.Section == "Gems"
			then Translate.T("GEM PACK")
			elseif offer.Section == "Snacks" then Translate.T("SNACK PACK")
			elseif offer.Subtitle then Translate.F("{title} {subtitle}", {
				title = Translate.T(offer.Title),
				subtitle = Translate.T(offer.Subtitle),
			})
			else Translate.T(offer.Title),
		Accent = if look then look.Accent else Palette.Pink,
		Picture = if look then look.Picture else nil,
		Art = if look then look.Art else "Orbit",
		ArtAccent = if look then look.Accent else Palette.Pink,
		Rows = contentRows(offer, context),
		Tier = tierOf(offer.Robux),
		Wears = wearsOf(offer, context),
	}

	-- A featured weapon (the Shark Launcher), or one of the black market's, is its gun's own model on the card and lands
	-- with its gun's rarity; the Shark Launcher is painted and thrown about as its shop card is, on the look picked
	-- (Parts.SHARK). A class bundle's weapon comes first too, and keeps its class's receipt.
	local first = offer.Contents[1]
	local isWeapon = offer.Section == "Market" or (offer.Section == "Featured" and not offer.Class)
	if isWeapon and first and first.Kind == "Gun" then
		local data = LoadoutCore.ByName[first.Name :: string]
		if offer.Section == "Market" and data then
			receipt.Theme = "PlusGun"
			receipt.Accent = Parts.RARITIES[data.Rarity].Accent
			receipt.ArtAccent = receipt.Accent
		end
		receipt.Gun = first.Name
		receipt.Picture = nil
		if data and REVEAL_TIERS[data.Rarity] then receipt.Tier = data.Rarity end
		if offer.Name == "SharkLauncher" then
			local shark = Parts.SharkLook()
			receipt.Theme = shark.Theme
			receipt.Accent = shark.Accent
			receipt.ArtAccent = shark.Accent
		end
	end

	-- A pass is for good; the gold one wears a pink ribbon, so the ribbon never vanishes into its card's edge.
	if isPass and context.Refund == 0 then
		local isGold = receipt.Accent == Palette.Gold
		receipt.Ribbon = "FOREVER"
		receipt.RibbonColor = if isGold then Palette.Pink else Palette.Gold
		receipt.RibbonIsInk = not isGold
	end

	return receipt
end

-- The receipt for a free trial begun (Shop.TrialStarted): its offer's card as its purchase's would land, FREE TRIAL!
-- over it, its perks, and how long it lasts on the ribbon. No card cheers as it leaves: nothing was bought.
function Receipts.Trial(offer: ShopCore.TOffer, isRestricted: boolean): Types.TReceipt
	local receipt = Receipts.Build(offer, { Giver = "", Refund = 0, IsRestricted = isRestricted })
	receipt.Offer = ""
	receipt.Tab = Translate.T("FREE TRIAL!")
	receipt.Ribbon = TrialsCore.LengthOf(offer.Name)
	receipt.RibbonColor = Palette.Gold
	receipt.RibbonIsInk = true
	receipt.Button = "LET'S GO!"

	return receipt
end

-- The receipt for a friend's first join by this player's invite (Invites.Rewarded): `name` is the friend's, and
-- `friends` of the most there can be have paid now. The surprise gift's (`isGift`) lands as hard as anything sold.
function Receipts.Invite(name: string, gems: number, friends: number, most: number, isGift: boolean): Types.TReceipt
	return {
		Offer = "",
		Theme = "Invite",
		Section = "Invite",
		Tab = if isGift then Translate.T("GIFT UNLOCKED!") else Translate.T("FRIEND JOINED!"),
		-- The friend's name, never translated.
		Name = string.upper(name),
		Accent = Palette.Green,
		Picture = if isGift then EIcons.InviteGift else EIcons.AddFriend,
		Art = "Rays",
		-- The lobby's INVITE FRIENDS card glows pink; the gift's box is tied in gold.
		ArtAccent = if isGift then Palette.Gold else Palette.Pink,
		Tier = if isGift then TOP_TIER else "Legendary",
		Rows = {
			gemsRow(gems, true),
			{
				Count = friends,
				Prefix = "",
				Suffix = ` / {most}`,
				Text = "FRIENDS INVITED",
				Accent = Palette.Green,
				Picture = EIcons.AddFriend,
			},
		},
	}
end

-- A purchase that could not be given (Shop.Undelivered), by its product: its name as the screen that sold it says it,
-- and its picture.
local UNDELIVERED: { [number]: { Name: string, Picture: string } } = table.freeze({
	[EProducts.Revive] = { Name = Translate.Mark("REVIVE"), Picture = EIcons.Revive },
	[EProducts.ReviveRun2] = { Name = Translate.Mark("REVIVE"), Picture = EIcons.Revive },
	[EProducts.ReviveRun3] = { Name = Translate.Mark("REVIVE"), Picture = EIcons.Revive },
	[EProducts.ReviveRun4] = { Name = Translate.Mark("REVIVE"), Picture = EIcons.Revive },
	[EProducts.ReviveRun5] = { Name = Translate.Mark("REVIVE"), Picture = EIcons.Revive },
	[EProducts.QuickRevive] = { Name = Translate.Mark("REVIVE"), Picture = EIcons.Revive },
	[EProducts.ChargeUltimate] = { Name = Translate.Mark("CHARGE NOW"), Picture = EIcons.UltimateBurst },
	[EProducts.DoubleGemsSmall] = { Name = Translate.Mark("DOUBLE GEMS"), Picture = EIcons.GemDouble },
	[EProducts.DoubleGemsMedium] = { Name = Translate.Mark("DOUBLE GEMS"), Picture = EIcons.GemDouble },
	[EProducts.DoubleGemsLarge] = { Name = Translate.Mark("DOUBLE GEMS"), Picture = EIcons.GemDouble },
	[EProducts.DoubleGemsHuge] = { Name = Translate.Mark("DOUBLE GEMS"), Picture = EIcons.GemDouble },
	[EProducts.DoubleGemsGiant] = { Name = Translate.Mark("DOUBLE GEMS"), Picture = EIcons.GemDouble },
	[EProducts.DoubleGemsMega] = { Name = Translate.Mark("DOUBLE GEMS"), Picture = EIcons.GemDouble },
	[EProducts.DoubleGemsUltra] = { Name = Translate.Mark("DOUBLE GEMS"), Picture = EIcons.GemDouble },
	[EProducts.RunWeapon] = { Name = Translate.Mark("OP WEAPON"), Picture = EIcons.Rifle },
	[EProducts.GoldPackSmall] = { Name = "$1,000", Picture = EIcons.GoldSack },
	[EProducts.GoldPackLarge] = { Name = "$99,999", Picture = EIcons.GoldSack },
	[EProducts.HealAll] = { Name = Translate.Mark("HEAL ALL"), Picture = EIcons.Potion },
	[EProducts.NukeAll] = { Name = Translate.Mark("NUKE ALL"), Picture = EIcons.Bomb },
	[EProducts.OutfitSlot] = { Name = Translate.Mark("OUTFIT SLOT"), Picture = EIcons.Hanger },
	[EProducts.EmoteSlot] = { Name = Translate.Mark("EMOTE SLOT"), Picture = EIcons.Emotes },
})

-- The most purchases one card tells of: five lines with the one that says why, the tallest a receipt gets.
Receipts.MAX_UNDELIVERED = 4

-- The receipt for purchases that could not be given and paid Gems in their place, all on one card: what a crash cost
-- is told once, and their Gems land together. Nil with none this client knows.
function Receipts.Undelivered(purchases: { Types.TUndelivered }): Types.TReceipt?
	local rows: { Types.TReceiptRow } = {}
	local robux = 0
	local isSlot = false
	local only: { Name: string, Picture: string }? = nil
	for _, purchase in purchases do
		local words = UNDELIVERED[purchase.ProductId]
		if not words then continue end
		local product = RunProductsCore.ById[purchase.ProductId]
		robux += if product
			then product.Robux
			elseif purchase.ProductId == EProducts.EmoteSlot then EmotesCore.SLOT_ROBUX
			else EquipmentCore.OUTFIT_SLOT_ROBUX
		isSlot = isSlot or not product
		only = words
		local row = gemsRow(purchase.Gems, true)
		row.Picture = words.Picture
		row.Text = `GEMS FOR {words.Name}`
		table.insert(rows, row)
	end
	if not only then return nil end

	local isOne = #rows == 1
	if isOne then
		rows[1].Picture = EIcons.Gem
		rows[1].Text = "GEMS INSTEAD"
	end
	local why = if isOne and isSlot
		then "YOU HAVE EVERY SLOT ALREADY"
		elseif isSlot then "YOU COULD NOT USE THESE"
		elseif isOne then "IT DID NOT WORK IN YOUR RUN"
		else "THEY DID NOT WORK IN YOUR RUN"
	table.insert(rows, 1, { Text = why, Accent = GEM, Picture = EIcons.Exclamation })

	return {
		Offer = "",
		Theme = "Gems",
		Section = "Gems",
		Tab = Translate.T("GEMS FOR YOU!"),
		Name = if isOne
			then Translate.T(only.Name)
			else Translate.F("{count} THINGS YOU BOUGHT", { count = #rows - 1 }),
		Accent = GEM,
		Picture = if isOne then only.Picture else EIcons.GemChest,
		Art = "Orbit",
		ArtAccent = GEM,
		Rows = rows,
		Tier = tierOf(robux),
	}
end

-- What a champion's crown says on its receipt, by its board's stat: where it was won and the aura cosmetic given with
-- it (LeaderboardService).
local CROWN_WORDS = table.freeze({
	Kills = { Board = "#1 IN MOST KILLS", Aura = "+ THE KILLS AURA", Picture = EIcons.SkullBurning },
	Wave = { Board = "#1 IN HIGHEST WAVE", Aura = "+ THE WAVE AURA", Picture = EIcons.WaveFlag },
	Both = { Board = "#1 IN KILLS AND WAVE", Aura = "+ THE GRAND AURA", Picture = EIcons.Trophy },
	Donations = { Board = "#1 TOP DONATOR", Aura = "THE MONEY AURA", Picture = EIcons.DonateHoard },
})
-- Each board's aura cosmetic's picture (TCosmetic.Picture).
local AURA_PICTURES: { [string]: string } = {}
for _, cosmetic in DataCore.Cosmetics.All do
	if cosmetic.Leaderboard and cosmetic.Aura and cosmetic.Picture then
		AURA_PICTURES[cosmetic.Leaderboard] = cosmetic.Picture
	end
end
table.freeze(AURA_PICTURES)

-- The receipt for a board's aura given alone, with no crown (the #1 donor's Money Aura).
local function auraReceipt(cosmetic: TData.TCosmetic, stat: string): Types.TReceipt
	local accent = LeaderboardsCore.ACCENTS[stat]
	local words = CROWN_WORDS[stat]
	local hours = math.round(LeaderboardsCore.CROWN_HOLD_SECONDS / 3600)
	local picture = cosmetic.Picture or words.Picture
	return {
		Offer = "",
		Theme = `Crown{stat}`,
		Section = "Crown",
		Tab = Translate.T("YOU ARE #1!"),
		Name = Translate.T(string.upper(cosmetic.Name)),
		Accent = accent,
		Picture = picture,
		Art = "Rays",
		ArtAccent = accent,
		Tier = TOP_TIER,
		Wears = { EquipmentCore.LookByName[cosmetic.Name].Id },
		Rows = {
			{ Text = words.Board, Accent = accent, Picture = words.Picture },
			{
				Text = words.Aura,
				Accent = accent,
				Picture = picture,
				Tag = { Text = "COSMETIC", Color = accent, IsInk = true },
			},
			{ Text = `KEPT {hours} HOURS AFTER YOU LOSE #1`, Accent = Palette.Gold, Picture = EIcons.Stopwatch },
		},
	}
end

-- The thanks for a donation of `robux` (Leaderboards.Donated), `total` given in all: its tier's name and bill on the
-- card, and how hard it lands climbing with what was given. What it unlocked is on its lines: the Donor Shades with a
-- first donation, the title and bill of a tier newly reached.
function Receipts.Donation(robux: number, total: number): Types.TReceipt
	local tier = DonationsCore.TierOf(robux)
	local accent = Theme.Rarities[tier.Rarity].Accent
	local aura = AURA_PICTURES.Donations or EIcons.DonateHoard
	local had, reached = DonationsCore.ReachedOf(total - robux), DonationsCore.ReachedOf(total)
	local wears: { number }? = nil
	local rows: { Types.TReceiptRow } = {
		{ Count = robux, Prefix = "", Text = "ROBUX DONATED", Accent = Palette.Pink, Picture = EIcons.DonateBill },
	}
	if had == 0 and reached > 0 then
		local legendary = Theme.Rarities.Legendary.Accent
		wears = { EquipmentCore.LookByName[DonationsCore.SHADES].Id }
		table.insert(rows, {
			Text = "DONOR SHADES",
			Accent = legendary,
			Picture = EIcons.LookDonorShades,
			Tag = { Text = "COSMETIC", Color = legendary, IsInk = true },
		})
	end
	if total >= DonationsCore.GOLD_ROBUX and total - robux < DonationsCore.GOLD_ROBUX then
		table.insert(rows, {
			Text = "GOLD FOR EVERY WEAPON",
			Accent = Palette.Gold,
			Picture = EIcons.WeaponAk47Gold,
			Tag = { Text = "SKIN", Color = Palette.Gold, IsInk = true },
		})
	end
	if reached > had then
		local new = DonationsCore.TIERS[reached]
		local newAccent = Theme.Rarities[new.Rarity].Accent
		table.insert(rows, {
			Text = Translate.F("{title} ON YOUR TAG", { title = Translate.T(new.Name) }),
			Accent = newAccent,
			Picture = new.Picture,
			Tag = { Text = "TITLE", Color = newAccent, IsInk = true },
		})
	end
	table.insert(rows, {
		Count = total,
		Prefix = "",
		Text = "IN ALL ON TOP DONATORS",
		Accent = Palette.Gold,
		Picture = EIcons.Trophy,
	})
	table.insert(rows, { Text = "THE #1 WEARS THE MONEY AURA", Accent = Palette.Gold, Picture = aura })
	return {
		Offer = "",
		Theme = "Donation",
		Section = "Donation",
		Wears = wears,
		Tab = Translate.T("THANK YOU!"),
		Name = Translate.T(tier.Name),
		Accent = accent,
		Picture = tier.Picture,
		Art = "Rays",
		ArtAccent = Palette.Pink,
		Tier = if robux >= 10000 then TOP_TIER elseif robux >= 1000 then "Legendary" else "Epic",
		Rows = rows,
	}
end

-- The receipt for a champion's crown (Leaderboards.Crowned): cosmetic `cosmeticId` (TCosmetic.Leaderboard), drawn as
-- its own model. Nil for a cosmetic that is no crown.
function Receipts.Crown(cosmeticId: number): Types.TReceipt?
	local cosmetic = DataCore.Cosmetics.ById[cosmeticId]
	local stat = if cosmetic then cosmetic.Leaderboard else nil
	local look = if cosmetic then EquipmentCore.LookByName[cosmetic.Name] else nil
	if not cosmetic or not stat then return nil end
	-- A board whose prize is its aura alone (the #1 donor's): the aura's picture on the card, the aura its first line.
	if cosmetic.Aura then return auraReceipt(cosmetic, stat) end
	if not look then return nil end

	local accent = LeaderboardsCore.ACCENTS[stat]
	local words = CROWN_WORDS[stat]
	-- On the crown's line and the aura's: with one tag alone, EQUIP read as putting on only the crown.
	local tag = { Text = "COSMETIC", Color = accent, IsInk = stat == "Wave" }
	local hours = math.round(LeaderboardsCore.CROWN_HOLD_SECONDS / 3600)
	local wears = { look.Id }
	local aura = EquipmentCore.AuraOf(look)
	if aura then table.insert(wears, aura.Id) end
	return {
		Offer = "",
		Theme = `Crown{stat}`,
		Section = "Crown",
		Tab = Translate.T("YOU ARE #1!"),
		Name = Translate.T(string.upper(cosmetic.Name)),
		Accent = accent,
		Look = look.Id,
		Wears = wears,
		Art = "Rays",
		ArtAccent = accent,
		Tier = "Mythic",
		Rows = {
			{ Text = words.Board, Accent = accent, Picture = words.Picture, Tag = tag },
			{ Text = words.Aura, Accent = accent, Picture = AURA_PICTURES[stat] or EIcons.Crown, Tag = tag },
			{ Text = `KEPT {hours} HOURS AFTER YOU LOSE #1`, Accent = Palette.Gold, Picture = EIcons.Stopwatch },
		},
	}
end

-- How long a count rolls up: a little longer for every digit.
function Receipts.RollSeconds(count: number): number
	return Timing.ROLL + Timing.ROLL_PER_DIGIT * math.floor(math.log10(math.max(1, count)))
end

-- The beats of `receipt` shown at `at`.
function Receipts.Plan(receipt: Types.TReceipt, at: number): Types.TReceiptPlan
	local slamAt = at + Timing.CHARGE + Timing.DROP
	local rows = table.create(#receipt.Rows)
	local printAt = slamAt + Timing.ROWS
	local stagger = Timing.STAGGER
	local lastDone = printAt
	for index, row in receipt.Rows do
		local landAt = printAt + Timing.SLIDE
		local count = row.Count or 0
		local stampAt = landAt + if count > 0 then Receipts.RollSeconds(count) else 0
		rows[index] = { PrintAt = printAt, LandAt = landAt, StampAt = stampAt }
		lastDone = math.max(lastDone, stampAt)
		printAt += stagger
		stagger = math.max(Timing.STAGGER_FLOOR, stagger * Timing.STAGGER_SHRINK)
	end

	local ribbonAt = if receipt.Ribbon then lastDone + Timing.RIBBON_AFTER else lastDone
	local finaleAt = ribbonAt + Timing.FINALE_AFTER
	return {
		At = at,
		SlamAt = slamAt,
		TabAt = slamAt + Timing.TAB,
		NameAt = slamAt + Timing.NAME,
		Rows = rows,
		RibbonAt = ribbonAt,
		FinaleAt = finaleAt,
		ButtonAt = finaleAt + Timing.BUTTON_AFTER,
		HurriedAt = math.huge,
	}
end

-- `plan` with everything still to come landed at `now`, the lines still to stamp rippling down after it, and CONTINUE
-- a beat after the last.
function Receipts.Hurry(plan: Types.TReceiptPlan, now: number): Types.TReceiptPlan
	local rows = table.create(#plan.Rows)
	local nextAt, last = now, now
	for index, row in plan.Rows do
		if row.StampAt <= now then
			rows[index] = row
			continue
		end
		local at = nextAt
		nextAt += Timing.HURRIED_RIPPLE
		last = at
		rows[index] = {
			PrintAt = math.min(row.PrintAt, at),
			LandAt = math.min(row.LandAt, at),
			StampAt = at,
		}
	end

	return {
		At = plan.At,
		SlamAt = math.min(plan.SlamAt, now),
		TabAt = math.min(plan.TabAt, now),
		NameAt = math.min(plan.NameAt, now),
		Rows = rows,
		RibbonAt = math.min(plan.RibbonAt, now),
		FinaleAt = math.min(plan.FinaleAt, now),
		ButtonAt = math.min(plan.ButtonAt, last + Timing.HURRIED_BUTTON),
		HurriedAt = math.min(plan.HurriedAt, now),
	}
end

-- The Gems a receipt flies into the pill.
function Receipts.GemsPaid(receipt: Types.TReceipt): number
	local gems = 0
	for _, row in receipt.Rows do
		if row.PaysGems then
			gems += row.Count or 0
		end
	end

	return gems
end

return table.freeze(Receipts)
