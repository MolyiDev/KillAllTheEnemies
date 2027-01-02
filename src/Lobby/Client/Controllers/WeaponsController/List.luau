--!nonstrict
-- The weapon list (his left panel): the tier on show, its guns owned and not, each as his card with the gun's own model
-- on it. A tier's cards are dealt in when the screen opens and when the tier is picked, and swept away as another is.
-- Within a tier the cards glide to their places, so a gun bought crosses from NOT OWNED into OWNED; the picked card's
-- brackets close round it and the green tick glides to the card its tier holds. A tier longer than the panel scrolls
-- (Scrollbar.Window), and the window follows a gun bought into OWNED.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Notice = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Notice)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local spring = vide.spring
local Palette = Theme.Palette
local Progress = Motion.Progress
local GUNS = DataCore.Weapons.ById

-- His drawn rects in px at 1080, from the panel's top left; 80 px wider than his 440, as every side panel, for three
-- cards a row.
local Layout = table.freeze({
	PANEL = Vector2.new(40, 190),
	SIZE = Vector2.new(520, 850),
	-- The room round the panel inside the group that fades it, for its shadow and brackets.
	MARGIN = 48,
	-- The header (Heading's panel title): its row's left and middle, the count's right edge, the rule.
	TITLE = Vector2.new(24, 39),
	COUNT_RIGHT = 496,
	RULE = Vector2.new(24, 64),
	RULE_WIDTH = 472,
	-- The guns scroll in a window under the rule (Scrollbar.Window); everything below is in its canvas's y.
	WINDOW_Y = 70,
	-- A section (Heading's section title): its row's left, its top (84 in the panel) and its rule under it, as wide as
	-- the cards' span.
	SECTION_X = 24,
	OWNED_Y = 14,
	SECTION_RULE_WIDTH = 454,
	-- From a section's title to its first row, and from a section's last row to the next title: the title's rule
	-- (SECTION_RULE_GAP under its top) and 19 px under it, as a card's brackets under the hand reach 17 px up.
	ROWS_DROP = Heading.Look.SECTION_RULE_GAP + 19,
	SECTION_GAP = 30,
	-- Three cards a row, 134 x 176 (his 120 x 150 drew names and prices at 5 pt on a phone; the card's words are 21
	-- now). 26 apart across and 25 down: a card grows its brackets 18 px out across and 17 down under a press. They end
	-- Scrollbar.Room.CONTENT_FROM_RIGHT in from the panel's right, room for the bar.
	CARD_XS = { 24, 184, 344 },
	CARD = Vector2.new(134, 176),
	ROW_STEP = 201,
	-- The gun's box inside a card.
	GUN_BOX = 116,
})
-- The corner badges' middles on a card: the upgrade Notice top left; the lock and the equipped tick (which glides
-- between cards) top right.
local NOTICE = ItemCard.TopLeft()
-- The first and last columns' middles, which Scrollbar.Spread moves the cards between, and a section's rule at its
-- widest, with no bar.
local FIRST_MIDDLE = Layout.CARD_XS[1] + Layout.CARD.X / 2
local LAST_MIDDLE = Layout.CARD_XS[#Layout.CARD_XS] + Layout.CARD.X / 2
local WIDE_RULE = Layout.SECTION_RULE_WIDTH + Scrollbar.Widen(0)
local TICK = ItemCard.TopRight(Layout.CARD.X)
-- The Notice's on a gun not owned: its price takes the whole top row.
local BUY_NOTICE = ItemCard.OverBand(Layout.CARD)

local Timing = table.freeze({
	-- The panel arrives first: picking a gun is what the screen is for.
	PANEL_DELAY = ScreenMotion.PanelDelay(1),
	-- Its cards grow onto their places as it settles, and as a tier is picked, in one diagonal wave from the top left
	-- (ScreenMotion.Deal).
	DEAL_DELAY = ScreenMotion.PanelDelay(1) + ScreenMotion.Timing.DEAL_DELAY,
	DEAL_STAGGER = ScreenMotion.Timing.DEAL_STAGGER,
	DEAL = ScreenMotion.Timing.DEAL,
	-- A tier picked: the old cards shrink away first.
	SWEEP = 0.12,
	-- The header is a title (ScreenMotion.Title): it slides in from the left as the panel opens, and the tier and its
	-- count again as a tier is picked, which changes them.
	HEADER_DELAY = ScreenMotion.PanelDelay(1) + ScreenMotion.Timing.TITLE_DELAY,
	-- A card or a badge gliding to a new place.
	GLIDE_PERIOD = 0.32,
	GLIDE_DAMPING = 0.82,
	-- A purchase landing on its card: the colour floods in, the lock is thrown off, the card flashes and throws one
	-- ring, and pops on the purchase's overshoot (UI.md 5c: the one flourish the screen keeps).
	UNLOCK = 0.4,
	-- It stays in its place this long after the Gems land, then glides into OWNED.
	HOLD = 0.5,
	LOCK_THROW = 0.35,
	LOCK_RISE = 18,
	FLASH = 0.45,
	RING = 0.5,
	POP_PERIOD = 0.26,
	POP_DAMPING = 0.58,
	POP = 0.16,
	-- An EQUIP refused on the picked gun not owned: its lock shakes this many px for this long (the equipment page's).
	SHAKE = 6,
	SHAKE_SECONDS = 0.3,
})

local List = {}

-- Where each of a tier's guns stands in the window's canvas, its centre, owned first and then the rest, each in its
-- tier's order; where each section's word starts, and the last row's bottom. `held` (a gun Id, 0 for none) is kept
-- where it was: a gun just bought unlocks in its place before it moves.
local function arrange(guns, levels: { [number]: number }, held: number)
	local owned, locked = {}, {}
	for _, gun in guns do
		table.insert(if levels[gun.Id] and gun.Id ~= held then owned else locked, gun)
	end

	local places = {}
	local function place(list, top: number): number
		for index, gun in list do
			local column = (index - 1) % #Layout.CARD_XS + 1
			local row = (index - 1) // #Layout.CARD_XS
			places[gun.Id] =
				Vector2.new(Layout.CARD_XS[column] + Layout.CARD.X / 2, top + row * Layout.ROW_STEP + Layout.CARD.Y / 2)
		end
		local rows = math.max(1, math.ceil(#list / #Layout.CARD_XS))
		return top + (rows - 1) * Layout.ROW_STEP + Layout.CARD.Y
	end

	local ownedBottom = place(owned, Layout.OWNED_Y + Layout.ROWS_DROP)
	local lockedY = ownedBottom + Layout.SECTION_GAP
	local bottom = if #locked > 0 then place(locked, lockedY + Layout.ROWS_DROP) else ownedBottom

	return { Places = places, Locked = #locked, LockedY = lockedY, Bottom = bottom }
end

-- One gun's card, and how much the hand and the purchase's pop grow it, which the tick on it takes too.
local function card(
	state: Types.TWeaponsState,
	actions: Types.TWeaponsActions,
	gun,
	place: () -> Vector2,
	dealt: () -> number
): (TextButton, () -> number)
	local rarity = Parts.RARITIES[gun.Rarity]
	local accent = rarity.Accent
	local hand = Hand.React("Take")
	-- A double press equips the gun, as the EQUIP slab does.
	local isDoubled = Hand.Doubled()
	local level = derive(function(): number?
		return state.Levels()[gun.Id]
	end)
	local isSelected = derive(function(): boolean
		return state.Selected() == gun.Id
	end)
	-- 0 to 1 as a purchase lands on this card; 1 once it is owned, 0 while it is not.
	local unlocked = derive(function(): number
		if state.BoughtGun() == gun.Id then
			local t = Progress(state.Now(), state.BoughtAt(), Timing.UNLOCK)
			if t < 1 then return t end
		end
		return if level() then 1 else 0
	end)
	local isBadgeShown = derive(function(): boolean
		if state.BoughtGun() == gun.Id and state.Now() < state.BoughtAt() + Timing.LOCK_THROW then return true end
		return level() == nil
	end)
	local thrown = derive(function(): number
		if state.BoughtGun() ~= gun.Id then return 0 end
		return Progress(state.Now(), state.BoughtAt(), Timing.LOCK_THROW)
	end)
	local shake = derive(function(): number
		if not isSelected() or level() then return 0 end
		local at = state.LockedAt()
		return math.round(Timing.SHAKE * Motion.Shake(Progress(state.Now(), at, Timing.SHAKE_SECONDS), at))
	end)
	-- A gun not owned wears its price, or the lock if Gems do not buy it: three cards a row leave no room for both. The
	-- price is pinned by its left middle in the top left corner, the lock by its middle in the top right. A daily
	-- reward's prize wears the day that gives it where the price would be, a gun Roblox Plus members get free PLUS, the
	-- free rewards' prize FREE, an achievement's WIN.
	local way = Parts.WayOf(gun)
	local giftDay = if way == "Daily" then DailyRewardsCore.DayOf(gun.Name) else nil
	local isPriced = gun.Price > 0 and way ~= "Bundle"
	local badgeAnchor = if isPriced then Vector2.new(0, 0.5) else Vector2.new(0.5, 0.5)
	local badgeX = if isPriced then NOTICE.X - ItemCard.BADGE / 2 else TICK.X
	local flash = derive(function(): number
		if state.BoughtGun() ~= gun.Id then return 0 end
		return Motion.Fade(state.Now(), state.BoughtAt(), Timing.FLASH)
			* (if state.Now() >= state.BoughtAt() then 1 else 0)
	end)
	local ring = derive(function(): number
		if state.BoughtGun() ~= gun.Id then return 1 end
		return Progress(state.Now(), state.BoughtAt(), Timing.RING)
	end)
	local canUpgrade = derive(function(): boolean
		return level() ~= nil and Parts.IsOffered(state, gun)
	end)
	local canBuy = derive(function(): boolean
		return level() == nil and Parts.IsOffered(state, gun)
	end)

	-- The purchase's pop, struck the frame the Gems land.
	local pop, strikePop = Hand.Kick(Timing.POP_PERIOD, Timing.POP_DAMPING)
	local grown = function(): number
		return hand.Scale() + pop()
	end
	local hasLanded = derive(function(): boolean
		return state.BoughtGun() == gun.Id and state.Now() >= state.BoughtAt()
	end)
	vide.effect(function()
		if not hasLanded() then return end
		vide.untrack(function()
			if Progress(state.Now(), state.BoughtAt(), Timing.UNLOCK) < 0.5 then strikePop(Timing.POP) end
		end)
	end)

	local tint = derive(function(): Color3
		return Parts.LOCKED_TINT:Lerp(Palette.White, Motion.Out(unlocked()))
	end)

	return ItemCard.Build({
		Name = gun.Name,
		Size = Layout.CARD,
		Position = function()
			local at = place()
			return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
		end,
		Hand = hand,
		Accent = accent,
		Title = string.upper(gun.Name),
		Lit = unlocked,
		IsSelected = isSelected,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		-- The light crosses it as it is dealt.
		Sheen = dealt,
		Pop = pop,
		Flash = flash,
		Ring = ring,
		Picture = Parts.Gun(function()
			return gun.Id
		end, {
			Tint = tint,
			Transparency = function()
				return Parts.LOCKED_TRANSPARENCY * (1 - unlocked())
			end,
		}, {
			Name = "Gun",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.GUN_BOX, Layout.GUN_BOX),
		}),
		Children = {
			-- Where his gold badge stood: placed by its middle.
			Notice.Build({ Kind = "Upgrade", Size = ItemCard.BADGE, IsShown = canUpgrade }, {
				Name = "CanUpgrade",
				Position = UDim2.fromOffset(NOTICE.X, NOTICE.Y),
				ZIndex = 5,
			}),
			-- Only the ones it can ever show on: a tier lists many that Gems never buy.
			if way == "Gems" or way == "Plus"
				then Notice.Build({ Kind = "Upgrade", Size = ItemCard.BADGE, IsShown = canBuy }, {
					Name = "CanBuy",
					Position = UDim2.fromOffset(BUY_NOTICE.X, BUY_NOTICE.Y),
					ZIndex = 5,
				})
				else nil,
			-- Thrown off as the purchase lands: up, turning, growing and fading as one picture.
			create("CanvasGroup")({
				Name = if isPriced then "Price" else "Lock",
				AnchorPoint = badgeAnchor,
				AutomaticSize = if isPriced then Enum.AutomaticSize.X else Enum.AutomaticSize.None,
				Position = function()
					return UDim2.fromOffset(
						badgeX + shake(),
						TICK.Y - math.round(Timing.LOCK_RISE * Motion.Out(thrown()))
					)
				end,
				Size = UDim2.fromOffset(if isPriced then 0 else ItemCard.BADGE, ItemCard.BADGE),
				Rotation = function()
					return 25 * Motion.Out(thrown())
				end,
				BackgroundTransparency = 1,
				GroupTransparency = thrown,
				Visible = isBadgeShown,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 1 + 0.5 * Motion.Out(thrown())
					end,
				}),
				if giftDay
					then ItemCard.Chip(
						Translate.F("DAY {day}", { day = giftDay }),
						Palette.Pink,
						false,
						EIcons.GiftBox,
						{
							Position = UDim2.fromOffset(0, 0),
							AutoLocalize = false,
						}
					)
					elseif way == "Plus" then ItemCard.Chip("PLUS", Palette.Violet, false, "Plus", {
						Position = UDim2.fromOffset(0, 0),
					})
					elseif way == "Free" then ItemCard.Chip("FREE", Palette.Green, false, EIcons.GiftBox, {
						Position = UDim2.fromOffset(0, 0),
					})
					elseif way == "Market" then ItemCard.Chip("WEB", Palette.Violet, false, EIcons.WebOfFortune, {
						Position = UDim2.fromOffset(0, 0),
					})
					elseif way == "Achievement" then ItemCard.Chip("WIN", Palette.Steel, false, EIcons.Trophy, {
						Position = UDim2.fromOffset(0, 0),
					})
					elseif isPriced then ItemCard.Chip(
						Components.Commas(gun.Price),
						Palette.Gold,
						false,
						EIcons.Gem,
						{
							Position = UDim2.fromOffset(0, 0),
							AutoLocalize = false,
						}
					)
					else Parts.Badge("Lock", ItemCard.BADGE, {}),
			}),
		},
		Activated = function()
			actions.Select(gun.Id)
			if isDoubled() then actions.Equip() end
		end,
		OnSelected = function()
			actions.Select(gun.Id)
		end,
	}),
		grown
end

-- One tier's cards, its two sections' words and counts, the ring and the tick in their window, for vide.switch: grown
-- in when the tier comes up and shrunk away when another does. `shown` is the panel's fade, which the scrollbar
-- follows, and `windowHeight` the window's.
local function tierPage(
	state: Types.TWeaponsState,
	actions: Types.TWeaponsActions,
	tier: number,
	present: () -> boolean,
	shown: () -> number,
	windowHeight: () -> number
)
	local guns = vide.untrack(function()
		return Parts.Listed(state, tier)
	end)
	-- Only a page whose tier has the purchase reads the clock for it.
	local held = derive(function(): number
		local bought = GUNS[state.BoughtGun()]
		if not bought or bought.Tier ~= tier then return 0 end
		return if state.Now() < state.BoughtAt() + Timing.HOLD then bought.Id else 0
	end)
	local arranged = derive(function()
		return arrange(guns, state.Levels(), held())
	end)
	-- When this page's cards start growing in: the later of the open and the pick of the tier.
	local builtAt = UiClock.Now()
	actions.Stir(Timing.DEAL_DELAY + Timing.DEAL * 3)
	local window: ScrollingFrame? = nil
	local isSeen = Scrollbar.Seen(function()
		return window
	end, windowHeight, state.ToggledAt)
	-- `row` and `column` (1 the first) are where the card stands as the page comes up: its step in the wave. Given its
	-- middle in the canvas, one out of the window as it comes in stands at 1 and reads no clock.
	local function dealt(row: number, column: number, middle: number?): () -> number
		local wave = (row - 1) + (column - 1)
		-- A card built after its place in the wave has gone by grows in from there.
		local madeAt = UiClock.Now()
		return derive(function(): number
			if middle and not isSeen(middle - Layout.CARD.Y / 2, middle + Layout.CARD.Y / 2) then return 1 end
			if not present() then return 1 - Motion.Accelerate(Progress(state.Now(), state.TierAt(), Timing.SWEEP)) end
			-- They leave with the panel, under the cards' own fade (List.Build).
			if not state.IsOpen() then return 1 end
			local opened = state.ToggledAt() + ScreenMotion.Deal(Timing.PANEL_DELAY, row, column)
			local picked = builtAt + Timing.SWEEP + Timing.DEAL_STAGGER * wave
			return Progress(state.Now(), math.max(opened, picked, madeAt), Timing.DEAL)
		end)
	end

	-- Each card's row (counted down the panel through both sections) and column as the page comes up.
	local firstPlaces = vide.untrack(arranged).Places
	local tops = {}
	for _, gun in guns do
		local y = firstPlaces[gun.Id].Y
		if not table.find(tops, y) then table.insert(tops, y) end
	end
	table.sort(tops)

	-- The bar's room (Scrollbar.Window): the columns spread into it while the tier fits the window.
	local room = source(1)
	local function spread(glide: () -> Vector2): () -> Vector2
		return function(): Vector2
			local at = glide()
			return Vector2.new(Scrollbar.Spread(at.X, FIRST_MIDDLE, LAST_MIDDLE, room()), at.Y)
		end
	end

	local children = {}
	-- How grown each card is, once it is built.
	local scales: { [number]: vide.Source<(() -> number)?> } = {}
	for order, gun in guns do
		local target = derive(function(): Vector2
			return arranged().Places[gun.Id]
		end)
		local glide = spring(target, Timing.GLIDE_PERIOD, Timing.GLIDE_DAMPING)
		local at = firstPlaces[gun.Id]
		local column = if at.X > Layout.CARD_XS[2] then 2 else 1
		local scale = source(nil :: (() -> number)?)
		scales[gun.Id] = scale
		children[order] = vide.show(Kept.InTurn(present), function(): TextButton
			actions.Stir(Timing.DEAL_DELAY + Timing.DEAL * 3)
			local button, grown =
				card(state, actions, gun, spread(glide), dealt(table.find(tops, at.Y) :: number, column, at.Y))
			scale(grown)
			return button
		end)
	end

	local whole = dealt(1, 1)
	-- OWNED and NOT OWNED are titles on the rows they head (ScreenMotion.Title): they slide in from the left and fade
	-- with their row's start in the wave, again as the tier is picked, and sweep away with the cards.
	local ownedRows = 0
	for _, y in tops do
		if y < vide.untrack(arranged).LockedY then
			ownedRows += 1
		end
	end
	local function sectionAt(row: number): () -> number
		return derive(function(): number
			local opened = state.ToggledAt() + ScreenMotion.Deal(Timing.PANEL_DELAY, row)
			local picked = builtAt + Timing.SWEEP + Timing.DEAL_STAGGER * (row - 1)
			return math.max(opened, picked)
		end)
	end
	local function sectionSlide(at: () -> number): () -> number
		return function(): number
			return ScreenMotion.Title(state.IsOpen(), state.Now(), at())
		end
	end
	local function sectionShown(at: () -> number): () -> number
		return function(): number
			if not present() then return whole() end
			if not state.IsOpen() then return 1 end
			return ScreenMotion.Shown(true, state.Now(), at())
		end
	end
	-- The title's rule draws out behind it, and draws back in as the section sweeps away.
	local function sectionRuled(at: () -> number): () -> number
		return function(): number
			if not present() then return whole() end
			return ScreenMotion.Rule(state.IsOpen(), state.Now(), at())
		end
	end
	local function section(name: string, text: string, at: () -> number, top: () -> number, isShown: () -> boolean)
		local ruled = sectionRuled(at)
		return create("Frame")({
			Name = name,
			Position = function()
				return UDim2.fromOffset(Layout.SECTION_X, top())
			end,
			Size = function()
				return UDim2.fromOffset(
					Layout.SECTION_RULE_WIDTH + Scrollbar.Widen(room()),
					Heading.Look.SECTION_RULE_GAP + 1
				)
			end,
			BackgroundTransparency = 1,
			Visible = isShown,
			ZIndex = 4,
			Heading.Title("Section", {
				Text = text,
				Slide = sectionSlide(at),
				Shown = sectionShown(at),
			}, {
				Position = UDim2.fromOffset(0, Heading.Look.SECTION_TITLE / 2),
			}),
			Heading.Rule({
				Width = WIDE_RULE,
				Drawn = function(): number
					return ruled() * (Layout.SECTION_RULE_WIDTH + Scrollbar.Widen(room())) / WIDE_RULE
				end,
			}, {
				Position = UDim2.fromOffset(0, Heading.Look.SECTION_RULE_GAP),
				ZIndex = 4,
			}),
		})
	end
	local ownedAt = sectionAt(1)
	local lockedAt = sectionAt(ownedRows + 1)

	-- The tick on the card the tier holds, one piece gliding between cards.
	local equippedGun = derive(function(): number
		return state.Equipped()[tier] or LoadoutCore.Starters[tier].Id
	end)
	local tickTarget = derive(function(): Vector2
		return arranged().Places[equippedGun()] or Vector2.zero
	end)
	local tick = spread(spring(tickTarget, Timing.GLIDE_PERIOD, Timing.GLIDE_DAMPING))
	local equippedScale = function(): number
		local scale = scales[equippedGun()]
		local grown = if scale then scale() else nil
		return if grown then grown() else 1
	end
	local tickPop, strikeTick = Hand.Kick(0.3, 0.5)
	vide.effect(function()
		state.EquippedAt()
		vide.untrack(function()
			if state.Now() - state.EquippedAt() < 1 then strikeTick(0.35) end
		end)
	end)

	local page, scroller = Scrollbar.Window({
		Name = `Tier{tier}Guns`,
		Width = Layout.SIZE.X,
		Top = Layout.WINDOW_Y,
		Height = windowHeight,
		Canvas = function(): number
			return arranged().Bottom + Scrollbar.Room.UNDER
		end,
		-- Drawn out once the page's first card has landed, and gone with the cards as another page is picked.
		Shown = function(): number
			return shown() * whole()
		end,
		Room = room,
	}, {
		section("Owned", "OWNED", ownedAt, function(): number
			return Layout.OWNED_Y
		end, function(): boolean
			return true
		end),
		section("NotOwned", "NOT OWNED", lockedAt, function(): number
			return arranged().LockedY
		end, function(): boolean
			return arranged().Locked > 0
		end),
		children,
		Parts.Badge("Check", ItemCard.BADGE, {
			Name = "Equipped",
			AnchorPoint = Vector2.new(0.5, 0.5),
			-- On the corner of the card it lies on as that card grows and presses under the hand.
			Position = function()
				local at = tick()
				local grown = equippedScale()
				return UDim2.fromOffset(
					math.round(at.X + grown * (TICK.X - Layout.CARD.X / 2)),
					math.round(at.Y + grown * (TICK.Y - Layout.CARD.Y / 2))
				)
			end,
			Visible = function()
				return whole() > 0.6
			end,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return Motion.Decelerate(whole()) * (1 + tickPop()) * equippedScale()
				end,
			}),
		}),
	})
	window = scroller
	-- A gun bought leaves its place for OWNED once it is held no longer: the window glides along to where it lands,
	-- with the section's word over it, and its margin, when it is the first row.
	local wasHeld = vide.untrack(held)
	vide.effect(function()
		local gunId = held()
		local bought = wasHeld
		wasHeld = gunId
		if gunId ~= 0 or bought == 0 then return end
		vide.untrack(function()
			-- Worked out here: this effect can run before `arranged` has taken the change in.
			local at = arrange(guns, state.Levels(), 0).Places[bought]
			if not at then return end
			local top = at.Y - Layout.CARD.Y / 2 - Layout.ROWS_DROP - Layout.OWNED_Y
			Scrollbar.Follow(scroller, top, at.Y + Layout.CARD.Y / 2 + Scrollbar.Room.UNDER)
		end)
	end)
	-- Destroyed after vide has unparented it: vide unparents a branch's instances after its cleanup, and a destroyed
	-- instance's Parent is locked.
	vide.cleanup(function()
		task.defer(page.Destroy, page)
	end)

	return page, Timing.SWEEP + 0.02
end

function List.Build(state: Types.TWeaponsState, actions: Types.TWeaponsActions, elapsed: () -> number): Frame
	local drop = Parts.Drop(state, elapsed, Timing.PANEL_DELAY)
	local faded = Parts.Faded(state, elapsed, Timing.PANEL_DELAY)
	local landed = Parts.Landed(state, elapsed, Timing.PANEL_DELAY)
	local since = derive(function(): number
		return state.Now() - state.ToggledAt()
	end)
	local tierAt = derive(function(): number
		return math.max(Timing.HEADER_DELAY, state.TierAt() - state.ToggledAt())
	end)
	local function slide(at: () -> number): () -> number
		return derive(function(): number
			return math.round(ScreenMotion.Title(state.IsOpen(), since(), at()))
		end)
	end
	-- Shut, the panel's group fades it.
	local function fade(at: () -> number): () -> number
		return derive(function(): number
			if not state.IsOpen() then return 0 end
			return 1 - ScreenMotion.Shown(true, since(), at())
		end)
	end
	local tierSlide, tierFade = slide(tierAt), fade(tierAt)
	local tierShown = function(): number
		return 1 - tierFade()
	end
	local ruled = derive(function(): number
		return ScreenMotion.Rule(state.IsOpen(), since(), Timing.HEADER_DELAY)
	end)
	local total = derive(function(): number
		return #Parts.Listed(state, state.Tier())
	end)
	local owned = derive(function(): number
		local count = 0
		local levels = state.Levels()
		for _, gun in Parts.Listed(state, state.Tier()) do
			if levels[gun.Id] then
				count += 1
			end
		end
		return count
	end)

	-- Raised to just under the top bar, its bottom staying put: the window of guns grows with it.
	local lift = panelTop.Lift(Layout.PANEL.Y)
	local size = function(): UDim2
		return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + lift())
	end
	local windowHeight = function(): number
		return Layout.SIZE.Y + lift() - Layout.WINDOW_Y - Scrollbar.Room.BOTTOM
	end
	local shown = function(): number
		return 1 - faded()
	end

	local pages = {}
	for tier = 1, LoadoutCore.TIERS do
		pages[tier] = function(present)
			return tierPage(state, actions, tier, present, shown, windowHeight)
		end
	end
	local margin = Layout.MARGIN

	-- The panel and its header fade as one picture in a group with room for its shadow. The cards are not in it:
	-- they carry the guns' own pictures and move under the hand, and a group redraws its whole canvas whenever
	-- anything in it changes; they grow in on their own, and go through a group only while the screen shuts.
	return create("Frame")({
		Name = "List",
		Position = function()
			return UDim2.fromOffset(Layout.PANEL.X - pageSpread.Spread(), Layout.PANEL.Y - lift() + math.round(drop()))
		end,
		Size = size,
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("CanvasGroup")({
			Name = "Chrome",
			Position = UDim2.fromOffset(-margin, -margin),
			Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
			BackgroundTransparency = 1,
			GroupTransparency = faded,
			Components.Panel({ Brackets = true, Tall = true }, {
				Name = "Panel",
				Position = UDim2.fromOffset(margin, margin),
				Size = size,
				Components.Sheen(landed, 3, Layout.SIZE.X / Layout.SIZE.Y),
				Heading.Title("Panel", {
					Glyph = EIcons.Rifle,
					Text = function()
						return Translate.F("TIER {tier}", { tier = state.Tier() })
					end,
					Slide = tierSlide,
					Shown = tierShown,
				}, {
					Name = "Tier",
					Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y),
				}),
				Heading.Info({
					Text = function()
						return Translate.F("{owned} / {total} OWNED", { owned = owned(), total = total() })
					end,
					Slide = tierSlide,
					Shown = tierShown,
				}, {
					Name = "Count",
					Position = UDim2.fromOffset(Layout.COUNT_RIGHT, Layout.TITLE.Y),
				}),
				Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = ruled }, {
					Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
					ZIndex = 4,
				}),
			}),
		}),
		Components.FadeGroup("Cards", Parts.Leaving(state, elapsed), {
			Position = UDim2.fromOffset(-margin, -margin),
			Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
			ZIndex = 2,
		}, {
			create("Frame")({
				Name = "Cards",
				Position = UDim2.fromOffset(margin, margin),
				Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
				BackgroundTransparency = 1,
				vide.switch(state.Tier)(pages),
			}),
		}),
	})
end

return List
