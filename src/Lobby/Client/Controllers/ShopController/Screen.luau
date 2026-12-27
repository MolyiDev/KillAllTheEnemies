--!nonstrict
-- The shop on his 1920 x 1080 (UIMatt.md, Robux Shop): the lobby dimmed, his panel with the section tabs
-- (every screen's tab bar) over one scroll of sections (FEATURED, BUNDLES, GEMS, SNACKS, GAMEPASSES, each
-- under his header), EXIT, and the gift list over it all. A tab glides the scroll to its section; scrolling lights the
-- tab of the section in view. The HUD's Gems pill stays up over it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local Cards = require(script.Parent.Cards)
local Gift = require(script.Parent.Gift)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local source = vide.source
local CardLayout = Cards.Layout

-- His drawn rects in px at 1080, from the screen's top left, 30 px lower at the top than his: on a phone Roblox's top
-- bar reaches 159 of 1080 and his panel touched it (panelTop still lifts it on a taller screen).
local Layout = table.freeze({
	PANEL = Vector2.new(40, 190),
	PANEL_SIZE = Vector2.new(1840, 750),
	-- The scroll, under the tabs, and the content's left inside it (room for a card's brackets).
	WINDOW = Vector2.new(48, 294),
	WINDOW_SIZE = Vector2.new(1824, 634),
	LEFT = 16,
	-- The scroll's clip reaches this far past WINDOW at the sides, so the cards' glow (about 30 px) is not cut off flat
	-- along them; the content stands as far in from its edge.
	GLOW_ROOM = 24,
	-- 16 px under the window's room, for the scrollbar right of the cards.
	WIDTH = 1776,
	-- A header, then 24 px to its cards; 24 px between cards; 40 under a section.
	HEADER = 48,
	UNDER_HEADER = 24,
	GAP = 24,
	SECTION_GAP = 40,
	-- The scrollbar right of the cards, on the screen (6 px clear of a lit card's brackets), and its length.
	SCROLLBAR = Vector2.new(1860, 302),
	SCROLLBAR_LENGTH = 618,
	-- A tab's glide puts its header this far under the window's top.
	SCROLL_MARGIN = 6,
	-- A card scrolled to is first seen once this far into the window (or half in, for a short one).
	SEEN_INTO = 120,
	MESSAGE = Vector2.new(470, 1005),
	MESSAGE_TEXT = 20,
})

-- The open and shut are every screen's (ScreenMotion).
local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = Shared.DIM,
	-- The cards in view deal as one diagonal wave from the top left (ScreenMotion.Deal), a row of the scroll and a
	-- card along it a step each; past CARDS_MAX the rest start together, so the last lands with the rest of the screen.
	CARDS_MAX = 0.5,
	-- A card first seen by scrolling punches its chips and strikes its worth for this long.
	SEEN_STIR = 1.4,
	MESSAGE_IN = 0.25,
	MESSAGE_HOLD = 3.2,
})

-- The panel is raised to just under the top bar, its bottom staying put: the tabs ride up with its top, and the scroll
-- grows into the room.
local lift = panelTop.Lift(Layout.PANEL.Y)
local function windowHeight(): number
	return Layout.WINDOW_SIZE.Y + lift()
end

local Screen = {}

-- How one open of the screen comes in: when it opened, where its scroll starts, and when each header and card in the
-- window then starts its deal (seconds after it opened).
type TEntrance = { At: number, StartY: number, Enters: { [any]: number } }

-- The section tabs, every screen's tab bar (TabBar) centred over the panel: a press glides the scroll to its section.
local function tabs(state: Types.TShopState, actions: Types.TShopActions, elapsed: () -> number): { Instance }
	local sections = Parts.SectionsOn(state)
	local list = table.create(#sections)
	for index, section in sections do
		list[index] = { Word = section.Word, Glyph = section.Glyph }
	end

	return TabBar.Build({
		Tabs = list,
		Picked = function(): number
			for index, section in sections do
				if section.Key == state.Section() then return index end
			end
			return 1
		end,
		PickedAt = state.SectionAt,
		Pick = function(index: number)
			actions.PickSection(sections[index].Key)
		end,
		IsOpen = state.IsOpen,
		OpenedAt = state.ToggledAt,
		Now = state.Now,
		Elapsed = elapsed,
		Origin = function(): Vector2
			return Vector2.new(Layout.PANEL.X, Layout.PANEL.Y - lift())
		end,
		Width = Layout.PANEL_SIZE.X,
		Centered = true,
	})
end

-- The offers on show, by section, in the catalog's order.
local function offersOf(state: Types.TShopState, section: ShopCore.TSection): { ShopCore.TOffer }
	local list = {}
	for _, offer in ShopCore.OFFERS do
		if offer.Section ~= section then continue end
		if not Parts.IsOffered(state, offer) then continue end
		table.insert(list, offer)
	end

	return list
end

-- Where everything in the scroll goes, top to bottom: each section's header and its cards (what builds each, and
-- where). Returns them, each section's top and the content's height.
local function layout(state: Types.TShopState, actions: Types.TShopActions)
	local headers, placed = {}, {}
	local tops = {}
	local y = 8
	local half = (Layout.WIDTH - Layout.GAP) / 2
	local sections = Parts.SectionsOn(state)
	local function header(key: ShopCore.TSection, info: (() -> string)?)
		local section
		for _, one in sections do
			if one.Key == key then section = one end
		end
		tops[section.Key] = y
		table.insert(headers, { Section = section, Top = y, Info = info })
		y += Layout.HEADER + Layout.UNDER_HEADER
	end
	local function place(
		build: (Cards.TCardSpec) -> Frame,
		x: number,
		top: number,
		size: Vector2,
		extra: { [string]: any }?
	)
		table.insert(placed, { Build = build, X = x, Top = top, Size = size, Extra = extra })
	end

	-- FEATURED: the store's exclusive weapon on a card of its own, then one card across the row turning through the
	-- class bundles.
	header("Featured")
	if Parts.IsShown(ShopCore.ByName.SharkLauncher) then
		place(function(spec)
			return Cards.Shark(state, actions, spec)
		end, 0, y, CardLayout.FEATURED)
		y += CardLayout.FEATURED.Y + Layout.GAP
	end
	if #Parts.HERO > 0 then
		local hero = Cards.HeroSize()
		place(function(spec)
			return Cards.Hero(state, actions, spec)
		end, 0, y, hero)
		y += hero.Y + Layout.GAP
	end
	y += Layout.SECTION_GAP - Layout.GAP

	-- BUNDLES.
	local bestSaving = 0
	for _, offer in offersOf(state, "Bundles") do
		bestSaving = math.max(bestSaving, ShopCore.Saving(offer))
	end
	header("Bundles", function(): string
		return Translate.F("SAVE UP TO {percent}%", { percent = math.floor(bestSaving * 100) })
	end)
	local bundleX = 0
	for _, entry in
		{
			{ Name = "StarterPack", Build = Cards.StarterPack },
			{ Name = "ArsenalBundle", Build = Cards.Arsenal },
		}
	do
		if not Parts.IsOffered(state, ShopCore.ByName[entry.Name]) then continue end
		place(function(spec)
			return entry.Build(state, actions, spec)
		end, bundleX, y, CardLayout.BUNDLE)
		bundleX += half + Layout.GAP
	end
	if bundleX > 0 then
		y += CardLayout.BUNDLE.Y
	end
	y += Layout.SECTION_GAP

	-- GEMS: two packs to a row, the biggest across the row under them.
	local packs = offersOf(state, "Gems")
	local bestBonus = 0
	for _, offer in packs do
		bestBonus = math.max(bestBonus, ShopCore.GemsBonus(offer))
	end
	header("Gems", function(): string
		return Translate.F("UP TO +{percent}% MORE GEMS", { percent = math.floor(bestBonus * 100) })
	end)
	for index, offer in packs do
		if index == #packs and index > 4 then
			place(function(spec)
				return Cards.MegaPack(state, actions, offer, spec)
			end, 0, y, CardLayout.MEGA)
			y += CardLayout.MEGA.Y + Layout.GAP
			continue
		end
		local column = (index - 1) % 2
		place(function(spec)
			return Cards.GemPack(state, actions, offer, spec)
		end, column * (half + Layout.GAP), y, CardLayout.PACK)
		if column == 1 or index == #packs then
			y += CardLayout.PACK.Y + Layout.GAP
		end
	end
	y += Layout.SECTION_GAP - Layout.GAP

	-- SNACKS: their packs two to a row, as the Gems'.
	local snackPacks = offersOf(state, "Snacks")
	if #snackPacks > 0 then
		header("Snacks", function(): string
			return "ONE FEEDS ANY BOX"
		end)
		for index, offer in snackPacks do
			local side = (index - 1) % 2
			place(function(spec)
				return Cards.GemPack(state, actions, offer, spec)
			end, side * (half + Layout.GAP), y, CardLayout.PACK)
			if side == 1 or index == #snackPacks then
				y += CardLayout.PACK.Y + Layout.GAP
			end
		end
		y += Layout.SECTION_GAP - Layout.GAP
	end

	-- GAMEPASSES: VIP across the row (and PREMIUM REWARDS under it while the rest are odd), then the rest two by two.
	header("Passes", function(): string
		return "YOURS FOREVER"
	end)
	local column = 0
	local vip, widePass = ShopCore.ByName.Vip, Parts.WidePass(state)
	local function wide(offer: ShopCore.TOffer)
		place(function(spec)
			return Cards.Pass(state, actions, offer, spec)
		end, 0, y, CardLayout.PASS_WIDE, { IsWide = true })
		y += CardLayout.PASS_WIDE.Y + Layout.GAP
	end
	if Parts.IsOffered(state, vip) then wide(vip) end
	if widePass then wide(widePass) end
	for _, offer in offersOf(state, "Passes") do
		if offer == vip or offer == widePass then continue end
		place(function(spec)
			return Cards.Pass(state, actions, offer, spec)
		end, column * (half + Layout.GAP), y, CardLayout.PASS)
		column += 1
		if column == 2 then
			column = 0
			y += CardLayout.PASS.Y + Layout.GAP
		end
	end
	if column > 0 then
		y += CardLayout.PASS.Y + Layout.GAP
	end

	return headers, placed, tops, y + 16
end

local function window(state: Types.TShopState, actions: Types.TShopActions, elapsed: () -> number): { Instance }
	local headers, placed, tops, height = layout(state, actions)
	local sections = Parts.SectionsOn(state)
	local function most(): number
		return math.max(height - windowHeight(), 0)
	end
	-- How this open comes in (the content is kept from one to the next, Kept): where the scroll opens, on the section the
	-- screen was opened on, and when each piece in the window then starts its deal. Only those deal, from the window's top
	-- left corner down; the rest are in already, and nothing deals where it is not seen. A piece's row is how many rows
	-- of seen cards stand above it, its column how many cards of its row stand left of it.
	local function entranceNow(): TEntrance
		local startY = math.clamp((tops[state.Section()] or 0) - Layout.SCROLL_MARGIN, 0, most())
		local openHeight = windowHeight()
		local function isInView(top: number, tall: number): boolean
			return top + tall > startY and top < startY + openHeight
		end
		local cap = Timing.CARDS_MAX - Shared.DEAL_DELAY
		local function waveOf(top: number, x: number): number
			local rowsAbove, row, column = {}, 1, 1
			for _, other in placed do
				if not isInView(other.Top, other.Size.Y) then continue end
				if other.Top < top and not rowsAbove[other.Top] then
					rowsAbove[other.Top] = true
					row += 1
				end
				if other.Top == top and other.X < x then
					column += 1
				end
			end
			return ScreenMotion.Deal(0, row, column, nil, cap)
		end

		local enters = {}
		for _, entry in placed do
			if isInView(entry.Top, entry.Size.Y) then enters[entry] = waveOf(entry.Top, entry.X) end
		end
		-- A header comes in as every title does, on the row of the cards under it.
		for _, header in headers do
			if isInView(header.Top, Layout.HEADER) then enters[header] = waveOf(header.Top, 0) end
		end
		return { At = state.ToggledAt(), StartY = startY, Enters = enters }
	end
	local entrance = source(vide.untrack(entranceNow))
	local canvasY = source(vide.untrack(entrance).StartY)

	local pieces: { any } = {}
	for _, header in headers do
		table.insert(
			pieces,
			Parts.Header(
				state,
				elapsed,
				function(): number?
					return entrance().Enters[header]
				end,
				header.Section,
				Layout.WIDTH,
				header.Info,
				{
					Position = UDim2.fromOffset(Layout.GLOW_ROOM + Layout.LEFT, header.Top),
					ZIndex = 3,
				}
			)
		)
	end

	for _, entry in placed do
		local top, bottom = entry.Top, entry.Top + entry.Size.Y
		local deal = derive(function(): number
			local delay = entrance().Enters[entry]
			if not delay then return 1 end
			return Cards.Dealt(state, elapsed, delay)
		end)
		-- When it is first seen this visit: as its deal starts, or once it is well into the window.
		local seenAt = source(math.huge)
		vide.effect(function()
			local coming = entrance()
			local delay = coming.Enters[entry]
			vide.untrack(function()
				seenAt(if delay then coming.At + delay else math.huge)
			end)
		end)
		-- The entrance it was last marked seen in.
		local markedIn: TEntrance? = nil
		vide.effect(function()
			local coming = entrance()
			local y = canvasY()
			if coming.Enters[entry] or markedIn == coming or not state.IsOpen() then return end
			local into = math.min(Layout.SEEN_INTO, entry.Size.Y / 2)
			if bottom > y + into and top < y + windowHeight() - into then
				markedIn = coming
				vide.untrack(function()
					seenAt(UiClock.Now())
					actions.Stir(Timing.SEEN_STIR)
				end)
			end
		end)
		local spec = {
			Position = Vector2.new(Layout.GLOW_ROOM + Layout.LEFT + entry.X, top),
			Deal = deal,
			Seen = seenAt,
			-- Its art moves only while the screen is up and the card is in the window, give or take a little.
			IsActive = vide.derive(function(): boolean
				if not state.IsOpen() then return false end
				local y = canvasY()
				return bottom > y - 40 and top < y + windowHeight() + 40
			end),
		}
		for key, value in entry.Extra or {} do
			spec[key] = value
		end
		table.insert(
			pieces,
			Kept.LaterInTurn(function(): Frame
				return entry.Build(spec)
			end, function(): boolean
				if not state.IsOpen() then return false end
				local y = canvasY()
				return bottom > y and top < y + windowHeight()
			end)
		)
	end

	-- The lit tab follows the scroll: the last section whose header is above a third of the window. Not through a tab's
	-- glide, which lit its section as it was pressed: passing over the ones between would relight them on the way.
	vide.effect(function()
		local y = canvasY() + windowHeight() / 3
		if UiClock.Now() - vide.untrack(state.SectionAt) < Parts.GLIDE_SECONDS then return end
		local lit = "Featured"
		for _, section in sections do
			local top = tops[section.Key]
			if top and top <= y then lit = section.Key end
		end
		-- At the bottom the last section is lit, however short it is.
		if canvasY() >= most() - 4 then lit = sections[#sections].Key end
		vide.untrack(function()
			if state.Section() ~= lit then state.Section(lit) end
		end)
	end)

	-- CanvasPosition is in screen px, the tops in design px (Scrollbar.Units).
	local frame: ScrollingFrame
	frame = create("ScrollingFrame")({
		Name = "Sections",
		Position = function()
			return UDim2.fromOffset(Layout.WINDOW.X - Layout.GLOW_ROOM, Layout.WINDOW.Y - lift())
		end,
		Size = function()
			return UDim2.fromOffset(Layout.WINDOW_SIZE.X + 2 * Layout.GLOW_ROOM, windowHeight())
		end,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, height),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Scrollbar.EngineBarHidden,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ZIndex = 3,
		vide.changed("CanvasPosition", function(position: Vector2)
			-- Also heard once as the list is made, before it is `frame`, at 0: taken, it lit FEATURED's tab, and the open
			-- after it went there whatever section was asked for.
			if frame then canvasY(position.Y / Scrollbar.Units(frame)) end
		end),
		pieces,
	}) :: ScrollingFrame

	local scrollTops = {}
	for key, top in tops do
		scrollTops[key] = math.max(top - Layout.SCROLL_MARGIN, 0)
	end
	-- Each open from its own place: after the canvas has its size, or the position is clamped to an empty one, and in the
	-- pass that opens the screen, so it never draws a frame where it was left. The controller holds it there through the
	-- open, as the panel's own scale grows (MarkScroll).
	local lastOpen = -math.huge
	vide.effect(function()
		if not state.IsOpen() then return end
		local at = state.ToggledAt()
		if at == lastOpen then return end
		lastOpen = at
		vide.untrack(function()
			local coming = entranceNow()
			entrance(coming)
			canvasY(coming.StartY)
			frame.CanvasPosition = Vector2.new(0, coming.StartY * state.Scale())
			actions.MarkScroll(frame, scrollTops, coming.StartY)
		end)
	end)

	return {
		frame,
		Scrollbar.Build(frame, {
			Length = function(): number
				return Layout.SCROLLBAR_LENGTH + lift()
			end,
		}, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				return UDim2.fromOffset(Layout.SCROLLBAR.X, Layout.SCROLLBAR.Y - lift())
			end,
			ZIndex = 4,
		}),
	}
end

-- His dark panel holding the tabs and the scroll, dropping in as every screen's panel does, the light crossing it as
-- it lands.
local function panel(state: Types.TShopState, elapsed: () -> number, drop: () -> number, shown: () -> number): Frame
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed())
	end)
	return create("Frame")({
		Name = "PanelHolder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				Layout.PANEL.X + Layout.PANEL_SIZE.X / 2,
				Layout.PANEL.Y - lift() + (Layout.PANEL_SIZE.Y + lift()) / 2 + math.round(drop())
			)
		end,
		Size = function()
			return UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y + lift())
		end,
		BackgroundTransparency = 1,
		ZIndex = 2,
		Components.FadeGroup("Back", shown, { Size = UDim2.fromScale(1, 1) }, {
			Components.Panel({ Brackets = true, Tall = true }, {
				Name = "Panel",
				Size = UDim2.fromScale(1, 1),
				Components.Sheen(landed, 3, Layout.PANEL_SIZE.X / Layout.PANEL_SIZE.Y),
			}),
		}),
	})
end

-- It stands over the gift list's dim and goes back one step: with the gift list up, it shuts that.
local function exit(state: Types.TShopState, actions: Types.TShopActions, elapsed: () -> number): TextButton
	local gone = derive(function(): number
		return ScreenMotion.Gone(state.IsOpen(), elapsed())
	end)

	return ExitButton.Build(gone, function()
		if state.GiftOffer() then
			actions.CloseGift()
		else
			actions.Close()
		end
	end, { ZIndex = 22 })
end

-- The line left of EXIT: a gift sent, refused or received. It drops in, as everything on the screens does, holds, and
-- fades.
local function message(state: Types.TShopState): Frame
	local shown = derive(function(): number
		local t = state.Now() - state.MessageAt()
		if t < Timing.MESSAGE_IN then return Motion.Out(math.clamp(t / Timing.MESSAGE_IN, 0, 1)) end
		return 1 - math.clamp((t - Timing.MESSAGE_HOLD) / Timing.MESSAGE_IN, 0, 1)
	end)

	-- Lettered: it stands under the panel, on the dimmed lobby.
	return Lettered.Words({
		Name = "Message",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.MESSAGE.X, Layout.MESSAGE.Y - math.round(10 * (1 - shown())))
		end,
		Size = Layout.MESSAGE_TEXT,
		MaxWidth = 640,
		Color = state.MessageColor,
		TextTransparency = function()
			return 1 - shown()
		end,
		Visible = function()
			return shown() > 0
		end,
		-- Said in the player's language already (a name may be in it).
		IsVerbatim = true,
		Text = state.Message,
		ZIndex = 4,
	})
end

function Screen.Build(state: Types.TShopState, actions: Types.TShopActions): { any }
	local elapsed = Parts.Elapsed(state)
	local dimFaded = Parts.Faded(state, elapsed, 0)
	-- The panel and what is on it move and fade as one.
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)

	return {
		-- Past the screen's edges whatever its shape, and it takes the clicks the pieces do not: this is a page, so a
		-- click on nothing shuts nothing.
		create("TextButton")({
			Name = "Dim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * (1 - dimFaded())
			end,
		}),
		panel(state, elapsed, drop, shown),
		-- The tabs and the scroll rise and fade with the panel, in and out, as one: each card's own fade is only its
		-- deal.
		Components.FadeGroup("Content", shown, {
			Position = function()
				return UDim2.fromOffset(0, math.round(drop()))
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
		}, {
			tabs(state, actions, elapsed),
			window(state, actions, elapsed),
		}),
		exit(state, actions, elapsed),
		message(state),
		Gift.Build(state, actions, state.IsOpen),
	}
end

return Screen
