--!nonstrict
-- TITLES, the locker's section of its own (as OUTFITS): the titles worn over the name on the head tags (TitlesCore,
-- TitlesController). ALL | OWNED | LOCKED, then a row a title, owned ones first, each part by rarity: its title in its
-- own look, what it takes and the orders' bar toward it (UI/SegmentBar), WORN, a padlock or the bundle that gives
-- it, NEW on one never shown. A row pressed wears its title (pressed again, takes it off); a locked one shakes, a
-- bundle's shows the bundle's offer card. The title worn stands over the avatar's head on the stage, alone; one not
-- owned never does.
--
-- The titles move on a clock of their own that runs only while the section is on show (never on the Low graphics
-- tier), and only the rows in the window read it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local SegmentBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SegmentBar)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local TitlesController = require(script.Parent.Parent.Parent.TitlesController)
local dressingRoom = require(script.Parent.Parent.Parent.Parent.Utils.dressingRoom)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Bits = require(script.Parent.Bits)
local Parts = require(script.Parent.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Layout = Bits.Layout
local Progress = Motion.Progress
local TITLES = TitlesCore.TITLES
local LocalPlayer = Players.LocalPlayer

-- Px in the panel: the tabs and the window from the panel's top, a row from its own top left.
local Look = table.freeze({
	-- The tabs as far under the header's rule as OUTFITS' cards stand; the window as far under the tabs' rule.
	TABS_TOP = 88,
	ROWS_TOP = 88 - TabBar.Layout.TAB_Y + TabBar.Layout.RULE_Y + 24,
	BOTTOM_ROOM = 24,
	-- The rows: as wide as the grid's cards reach, 22 apart (a press's brackets), the first CARD_TOP under the window's
	-- top.
	ROW = Vector2.new(632, 110),
	STEP = 132,
	CARD_TOP = 18,
	ROW_TITLE = Vector2.new(24, 29),
	ROW_TEXT = 30,
	ROW_TITLE_WIDTH = 394,
	-- The line's room, clear of the state's column. A longer language's line or rarity is drawn down to LEAST to fit.
	LEAST = 16,
	LINE_Y = 62,
	LINE_TEXT = 20,
	LINE_WIDTH = 430,
	-- The bar, and its figure after it, all clear of the state's column (the widest figure, 999,999 / 1,000,000).
	BAR = Vector2.new(24, 78),
	BAR_WIDTH = 220,
	FIGURE_X = 256,
	FIGURE_WIDTH = 184,
	FIGURE_TEXT = 20,
	-- On the right, clear of NEW's band across the corner: the rarity's word along the top, under it the state: its
	-- middle, the padlock's or tick's size, the word under it.
	RARITY_Y = 23,
	RARITY_TEXT = 20,
	RARITY_WIDTH = 124,
	STATE = Vector2.new(490, 56),
	STATE_GLYPH = 30,
	STATE_TEXT = 20,
	NEW_ALONG = 72,
	NEW_THICKNESS = 22,
	NEW_TEXT = 20,
	-- Over the avatar's head: the title alone in px (room round it for its particles, TitleText.REACH), drawn at
	-- PX_STUDS (the dressing room's lens draws a stud about 80 px at 1080), its bottom HEAD_GAP studs over the head's
	-- top.
	HEAD_BOX = Vector2.new(600, 110),
	HEAD_TITLE_Y = 55,
	HEAD_TEXT = 56,
	HEAD_TITLE_WIDTH = 520,
	PX_STUDS = 1 / 80,
	HEAD_GAP = 0.3,
})

local Timing = table.freeze({
	-- The rows grow in one after another down the window, as every list does (ScreenMotion.Deal), from the first row on
	-- show; the wave stops growing past the rows a window shows.
	WAVE_ROWS = 7,
	-- Under the hand a row rises this share of a card's (a row is four cards wide: a card's rise took it out of the
	-- window).
	RISE_SHARE = 0.25,
	-- The title over the head stamps on from STAMP_FROM as it changes, in by STAMP_FADE of it; worn, it is lit white
	-- and punched.
	HEAD_DELAY = 0.2,
	STAMP = 0.18,
	STAMP_FROM = 1.25,
	STAMP_FADE = 0.5,
	LIT = 0.6,
	PUNCH = 0.1,
	PUNCH_SECONDS = 0.32,
	-- What a gesture keeps the page's clock running for.
	GESTURE = 0.9,
})

-- ALL | OWNED | LOCKED.
local FILTERS = table.freeze({
	{ Word = "ALL", Glyph = EIcons.Grid },
	{ Word = "OWNED", Glyph = EIcons.Check },
	{ Word = "LOCKED", Glyph = EIcons.Lock },
})

-- TITLES by rarity, each rarity in TITLES' order: a bundle's title stands among its rarity's.
local BY_RARITY = table.clone(TITLES)
do
	local placeOf = {}
	for index, entry in TITLES do
		placeOf[entry] = index
	end
	table.sort(BY_RARITY, function(first, second): boolean
		if first.Rarity ~= second.Rarity then return ERarities[first.Rarity] < ERarities[second.Rarity] end
		return placeOf[first] < placeOf[second]
	end)
end

local Titles = {}

local function isBundleTitle(entry: TitlesCore.TTitle): boolean
	return entry.Goal.Kind == "Bundle"
end

-- The figure after a bar: how far, or COMPLETE.
local function figureText(have: number, target: number): string
	if have >= target then return Translate.T("COMPLETE") end
	return `{Components.Commas(have)} / {Components.Commas(target)}`
end

-- A title in a box `width` px wide, shrunk to fit it; `spec` is TitleText's.
local function fitted(entry: TitlesCore.TTitle, width: number, spec: { [string]: any }, props: { [any]: any }): Frame
	local measured = TitleText.Width(entry, spec.TextSize)
	spec.Title = entry
	return create("Frame")({
		Name = "Fit",
		BackgroundTransparency = 1,
		props,
		create("UIScale")({
			Scale = function()
				return math.min(1, width / math.max(measured(), 1))
			end,
		}),
		TitleText.Build(spec, {
			AnchorPoint = props.AnchorPoint,
			Position = UDim2.fromScale(props.AnchorPoint.X, 0.5),
		}),
	})
end

-- Returns the section, and the title over the head as a plain frame in a place with no dressing room (a story), to
-- place itself.
function Titles.Build(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	height: () -> number
): (Frame, Frame?)
	local titles = TitlesController.State
	local isOn = function(): boolean
		return state.Section() == "Titles"
	end
	local isOnShow = derive(function(): boolean
		return isOn() and state.IsShown() and state.Mode() == "Cosmetics"
	end)
	-- Its gestures run only while it is drawn (Parts.WhileOn).
	state = Parts.WhileOn(state, isOn)

	local filter = source(1)
	local filterAt = source(-math.huge)
	local headAt = source(-math.huge)
	-- The titles NEW on this visit: their ribbons stay up while the screen does, though the server hears at once.
	local newOnVisit = source({} :: { [number]: boolean })
	local clock = source(0)
	local scrollTop = source(0)
	-- The window's height, a guess until it is laid out.
	local windowHeight = source(600)

	local function stamp(at: vide.Source<number>)
		at(UiClock.Now())
		actions.Stir(Timing.GESTURE)
	end

	-- The clock the titles move on, while the section is on show and the tier lets the UI move.
	local function isMoving(): boolean
		return isOnShow() and GraphicsQualityController.Tier() > GraphicsQualityController.LOW
	end
	local isClockRunning = false
	vide.effect(function()
		if not isMoving() or isClockRunning then return end
		isClockRunning = true
		UiClock.Wake(function(now: number): boolean
			clock(now)
			isClockRunning = vide.untrack(isMoving)
			return isClockRunning
		end)
	end)

	-- On each opening: what is NEW is told to the server.
	vide.effect(function()
		if not isOnShow() then return end
		vide.untrack(function()
			local owned, seen = titles.Owned(), titles.Seen()
			local fresh = {}
			local visit = table.clone(newOnVisit())
			for id in owned do
				if not seen[id] then
					table.insert(fresh, id)
					visit[id] = true
				end
			end
			newOnVisit(visit)
			TitlesController.MarkSeen(fresh)
		end)
	end)
	vide.effect(function()
		if state.IsScreenUp() then return end
		vide.untrack(function()
			newOnVisit({})
		end)
	end)

	-- The rows on show, in order: the owned first, each part by rarity; the filter's.
	local shown = derive(function(): { number }
		local owned = titles.Owned()
		local which = filter()
		local first, last = {}, {}
		for _, entry in BY_RARITY do
			local isOwned = owned[entry.Id] == true
			if which == 2 and not isOwned then continue end
			if which == 3 and isOwned then continue end
			table.insert(if isOwned then first else last, entry.Id)
		end
		table.move(last, 1, #last, #first + 1, first)
		return first
	end)
	local orderOf = derive(function(): { [number]: number }
		local order = {}
		for index, id in shown() do
			order[id] = index
		end
		return order
	end)

	-- The title over the head: the one worn, never one not owned (0 for none).
	local onHead = derive(function(): number
		local id = titles.Worn()
		return if titles.Owned()[id] then id else 0
	end)
	vide.effect(function()
		onHead()
		vide.untrack(function()
			stamp(headAt)
		end)
	end)

	-- A row pressed: an owned title is worn, or taken off when it is the one worn; a bundle's title not owned shows the
	-- bundle's card, any other is refused.
	local function press(entry: TitlesCore.TTitle, refuse: () -> ())
		local id = entry.Id
		local bundle = entry.Goal.Of
		if titles.Owned()[id] then
			TitlesController.Wear(if onHead() == id then 0 else id)
		elseif isBundleTitle(entry) and bundle then
			actions.ShowOffer(bundle)
		else
			refuse()
			uiSounds.Play("Back")
		end
		actions.Stir(Timing.GESTURE)
	end

	-- A title just worn: lit white, cooling (0 to 1), and punched (0 to 1 and back), while `isWorn` says it is the one.
	local function wornGesture(isWorn: () -> boolean): (() -> number, () -> number)
		local lit = derive(function(): number
			local t = state.Now() - titles.WornAt()
			if t < 0 or not isWorn() then return 0 end
			local left = 1 - Progress(t, 0, Timing.LIT)
			return left * left
		end)
		local punch = derive(function(): number
			if not isWorn() then return 0 end
			return Motion.Bump((state.Now() - titles.WornAt()) / Timing.PUNCH_SECONDS)
		end)
		return lit, punch
	end

	local openedAt = function(): number
		return math.max(state.ShownAt(), state.ModeAt(), state.SectionAt())
	end
	local tabs = create("Frame")({
		Name = "TitleTabs",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
		TabBar.Build({
			Tabs = FILTERS,
			Picked = filter,
			PickedAt = filterAt,
			Pick = function(index: number)
				if filter() == index then return end
				filter(index)
				stamp(filterAt)
			end,
			IsOpen = state.IsShown,
			OpenedAt = openedAt,
			Now = state.Now,
			Elapsed = function(): number
				return state.Now() - openedAt()
			end,
			Origin = function()
				return Vector2.new(0, Look.TABS_TOP - TabBar.Layout.TAB_Y)
			end,
			Width = Layout.PANEL_SIZE.X,
			Fill = true,
			HasRule = true,
			IsWaiting = function(index: number): boolean
				return index == 2 and TitlesController.NewCount() > 0
			end,
		}),
	})

	-- Whether a row at `order` stands in the window now: only those read the clock.
	local function isInWindow(order: number): boolean
		local top = Look.CARD_TOP + (order - 1) * Look.STEP
		return top + Look.ROW.Y > scrollTop() and top < scrollTop() + windowHeight()
	end
	-- The same with a row's room to spare: a row is filled in (a title's look is up to 60 pieces) just before it scrolls in.
	local function isNearWindow(order: number): boolean
		local top = Look.CARD_TOP + (order - 1) * Look.STEP
		return top + Look.ROW.Y + Look.STEP > scrollTop() and top < scrollTop() + windowHeight() + Look.STEP
	end
	-- The first row in the window, where the wave starts.
	local firstInWindow = derive(function(): number
		return math.floor(math.max(scrollTop() - Look.CARD_TOP, 0) / Look.STEP) + 1
	end)

	local rows = table.create(#TITLES)
	for index, entry in TITLES do
		local id = entry.Id
		local rarity = Theme.Rarities[entry.Rarity]
		local target = TitlesCore.TargetOf(entry)
		local description = TitlesCore.DescriptionOf(entry)
		local hand = Hand.React("Take")
		local refusedAt = source(-math.huge)
		local order = derive(function(): number
			return orderOf()[id] or 0
		end)
		local isShown = derive(function(): boolean
			return order() > 0
		end)
		local isOwned = derive(function(): boolean
			return titles.Owned()[id] == true
		end)
		local isWorn = derive(function(): boolean
			return titles.Worn() == id
		end)
		local isOnHead = derive(function(): boolean
			return onHead() == id
		end)
		local have = derive(function(): number
			return titles.Progress()[index] or 0
		end)
		local isLive = derive(function(): boolean
			return isShown() and isInWindow(order()) and isMoving()
		end)
		local rowClock = derive(function(): number
			return if isLive() then clock() else 0
		end)
		-- When it starts growing in after the page, the section or a filter comes up: its place in the wave down the
		-- window, from the first row on show.
		local wave = derive(function(): number
			return math.clamp(order() - firstInWindow(), 0, Timing.WAVE_ROWS) * ScreenMotion.Timing.DEAL_STAGGER
		end)
		local landAt = derive(function(): number
			local opened = Parts.DealtAt(state) + Parts.Timing.DEAL_DELAY
			return math.max(opened, state.SectionAt(), filterAt()) + wave()
		end)
		-- Only a row on show in the window as it starts growing in does: the rest stand as they will end and read no
		-- clock (Scrollbar.Seen).
		local isComing = derive(function(): boolean
			landAt()
			return vide.untrack(function(): boolean
				return isShown() and isInWindow(order())
			end)
		end)
		local dealt = derive(function(): number
			if not state.IsShown() or not isComing() then return 1 end
			return Motion.Decelerate(Progress(state.Now(), landAt(), ScreenMotion.Timing.DEAL))
		end)
		-- The light crosses it as it lands, and the hand's glint as it comes over it.
		local landing = derive(function(): number
			if not state.IsShown() or not isComing() then return 1 end
			local shared = ScreenMotion.Timing
			return Progress(state.Now(), landAt() + shared.DEAL - shared.SHEEN_LEAD, shared.SHEEN)
		end)
		local jolt = derive(function(): number
			local at = refusedAt()
			return math.round(
				Bits.Timing.SHAKE * Motion.Shake(Progress(state.Now(), at, Bits.Timing.SHAKE_SECONDS), at)
			)
		end)
		local lit, punch = wornGesture(isWorn)
		-- Only the rows by the window are drawn: a write anywhere on the screen lays out every row that is, seen or not.
		local isNear = derive(function(): boolean
			return isOn() and isShown() and isNearWindow(order())
		end)
		local isFilled = Kept.InTurn(isNear)
		-- Fixed, so the row's face is a baked picture (a Card whose colour is a source is drawn live): a locked row says
		-- so by its padlock and its dimmed title.
		local accent = rarity.Accent

		rows[index] = Components.Button({
			Name = entry.Name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local y = Look.CARD_TOP + (math.max(order(), 1) - 1) * Look.STEP + Look.ROW.Y / 2
				return UDim2.fromOffset(Layout.HEADER.X + Look.ROW.X / 2 + jolt(), y)
			end,
			Size = UDim2.fromOffset(Look.ROW.X, Look.ROW.Y),
			BackgroundTransparency = 1,
			Visible = isNear,
			ZIndex = 4,
			Activated = function()
				hand.Commit()
				press(entry, function()
					stamp(refusedAt)
				end)
			end,
			hand.Events,
			create("UIScale")({
				Scale = function()
					local rise = 1 + Timing.RISE_SHARE * (hand.Scale() - 1)
					return math.max(dealt() * rise, 0.01)
				end,
			}),
			vide.show(isFilled, function(): { Instance }
				return {
					Components.Card({
						Accent = accent,
						Tint = 0.2,
						Wide = true,
						Brackets = hand.Rise,
						BracketsClosed = isOnHead,
						BracketTransparency = function()
							return if isOnHead() then 0 else 0.6 - 0.3 * hand.Light()
						end,
						GlowTransparency = function()
							return 0.82 - 0.2 * hand.Light() - (if isOnHead() then 0.15 else 0) - 0.3 * lit()
						end,
					}, {
						Name = "Card",
						Size = UDim2.fromScale(1, 1),
						Hand.WashLayer(hand, 3, 3),
						Components.Sheen(Hand.Sheen(hand, landing), 4, Look.ROW.X / Look.ROW.Y),
						create("Frame")({
							Name = "Title",
							AnchorPoint = Vector2.new(0, 0.5),
							Position = UDim2.fromOffset(Look.ROW_TITLE.X, Look.ROW_TITLE.Y),
							Size = UDim2.fromOffset(Look.ROW_TITLE_WIDTH, Look.ROW_TEXT),
							BackgroundTransparency = 1,
							ZIndex = 5,
							create("UIScale")({
								Scale = function()
									return 1 + Timing.PUNCH * punch()
								end,
							}),
							fitted(entry, Look.ROW_TITLE_WIDTH, {
								TextSize = Look.ROW_TEXT,
								Clock = rowClock,
								IsAnimated = isLive,
								Flash = lit,
								Transparency = function()
									return if isOwned() then 0 else 0.3
								end,
							}, {
								AnchorPoint = Vector2.new(0, 0.5),
								Position = UDim2.fromScale(0, 0.5),
								Size = UDim2.fromScale(1, 1),
							}),
						}),
						Bits.Label({
							Name = "Line",
							Position = UDim2.fromOffset(Look.ROW_TITLE.X, Look.LINE_Y - Look.LINE_TEXT / 2),
							Size = UDim2.fromOffset(Look.LINE_WIDTH, Look.LINE_TEXT),
							TextSize = TextFit.Fit(description, Look.LINE_TEXT, Look.LINE_WIDTH, Look.LEAST),
							FontFace = Font.DisplayBold,
							TextColor3 = Palette.Lavender,
							Text = description,
						}),
						SegmentBar.Build({
							Width = Look.BAR_WIDTH,
							Now = state.Now,
							Of = function(): number
								return target
							end,
							Count = have,
							Goal = have,
							TimeOf = function(): number?
								return nil
							end,
							FullAt = function(): number?
								return nil
							end,
							ZIndex = 5,
						}, {
							Position = UDim2.fromOffset(Look.BAR.X, Look.BAR.Y),
							-- A bundle's title has no way to it but the bundle: no count to show.
							Visible = not isBundleTitle(entry),
						}),
						Bits.Label({
							Name = "Figure",
							AnchorPoint = Vector2.new(0, 0.5),
							Position = UDim2.fromOffset(Look.FIGURE_X, Look.BAR.Y + SegmentBar.HEIGHT / 2),
							Size = UDim2.fromOffset(Look.FIGURE_WIDTH, Look.FIGURE_TEXT),
							TextSize = Look.FIGURE_TEXT,
							AutoLocalize = false,
							TextColor3 = function()
								return if have() >= target or isOwned() then Palette.Green else Palette.White
							end,
							Visible = not isBundleTitle(entry),
							Text = function()
								return figureText(have(), target)
							end,
						}),
						Bits.Label({
							Name = "Rarity",
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromOffset(Look.STATE.X, Look.RARITY_Y),
							Size = UDim2.fromOffset(Look.RARITY_WIDTH, Look.RARITY_TEXT),
							TextSize = TextFit.Fit(rarity.Text, Look.RARITY_TEXT, Look.RARITY_WIDTH, Look.LEAST),
							TextXAlignment = Enum.TextXAlignment.Center,
							TextColor3 = accent,
							Text = rarity.Text,
						}),
						-- Under it: worn's tick, a padlock, or the bundle.
						create("Frame")({
							Name = "State",
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromOffset(Look.STATE.X, Look.STATE.Y),
							Size = UDim2.fromOffset(Look.STATE_GLYPH, Look.STATE_GLYPH),
							BackgroundTransparency = 1,
							ZIndex = 5,
							Components.Picture(EIcons.Check, {
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromScale(0.5, 0.5),
								Size = Components.PictureBox(Look.STATE_GLYPH),
								ImageColor3 = Palette.Green,
								Visible = isWorn,
								ZIndex = 6,
							}),
							Components.Picture(EIcons.Lock, {
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromScale(0.5, 0.5),
								Size = Components.PictureBox(Look.STATE_GLYPH - 4),
								ImageTransparency = 0.25,
								Visible = function()
									return not isOwned()
								end,
								ZIndex = 6,
							}),
							Lettered.Words({
								AnchorPoint = Vector2.new(0.5, 0),
								Position = UDim2.new(0.5, 0, 1, 1),
								Size = Look.STATE_TEXT,
								ZIndex = 5,
								Color = function(): Color3
									if isWorn() then return Palette.Green end
									return if isBundleTitle(entry) then Palette.Gold else Palette.Lavender
								end,
								Visible = function()
									return isWorn() or not isOwned()
								end,
								Text = function()
									if isWorn() then return "WORN" end
									return if isBundleTitle(entry) then "BUNDLE" else "LOCKED"
								end,
							}),
						}),
					}),
					Ribbon.Build({
						Corner = "TopRight",
						Text = "NEW",
						Color = Palette.Pink,
						IsShown = function()
							return newOnVisit()[id] == true and dealt() >= 1
						end,
						Along = Look.NEW_ALONG,
						Thickness = Look.NEW_THICKNESS,
						TextSize = Look.NEW_TEXT,
						CallOrder = index,
						ZIndex = 7,
					}),
				}
			end),
		}) :: TextButton
	end

	local top = Look.ROWS_TOP - Look.CARD_TOP
	local firstDealt = Bits.Dealt(state, 0)
	local holder, window = Scrollbar.Window({
		Name = "TitleRows",
		Width = Layout.PANEL_SIZE.X,
		Top = top,
		Height = function()
			return height() - Look.BOTTOM_ROOM - top
		end,
		Canvas = function(): number
			return Look.CARD_TOP + math.max(#shown() - 1, 0) * Look.STEP + Look.ROW.Y + Scrollbar.Room.UNDER
		end,
		-- Drawn out once the first row has landed, each time the page or the section comes up.
		Shown = function(): number
			return if isOn() then firstDealt() else 0
		end,
	}, rows)
	-- Which rows stand in the window, in design px (CanvasPosition is in screen px).
	local function readWindow()
		local units = Scrollbar.Units(window)
		scrollTop(window.CanvasPosition.Y / math.max(units, 0.01))
		windowHeight(window.AbsoluteSize.Y / math.max(units, 0.01))
	end
	window:GetPropertyChangedSignal("CanvasPosition"):Connect(readWindow)
	window:GetPropertyChangedSignal("AbsoluteSize"):Connect(readWindow)

	local head = Titles.BuildHead(state, {
		Title = onHead,
		At = function(): number
			return math.max(headAt(), openedAt() + Timing.HEAD_DELAY)
		end,
		Clock = clock,
		IsAnimated = isMoving,
		Wear = wornGesture,
	})
	local looseHead = nil
	if dressingRoom.IsAvailable() then
		Titles.Mount(head, state, isOnShow)
	else
		looseHead = head
	end

	return create("Frame")({
		Name = "Titles",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOn,
		ZIndex = 3,
		tabs,
		holder,
	}),
		looseHead
end

-- The title alone, as over a head tag, in HEAD_BOX px: `spec.Title` the title (0 for none), stamped on
-- from `spec.At`, moving on `spec.Clock` while `spec.IsAnimated`; `spec.Wear` the lit and punch of one just worn.
function Titles.BuildHead(state: Types.TEquipmentState, spec: { [string]: any }): Frame
	local titles = TitlesController.State
	local entryOf = spec.Title
	local stamped = derive(function(): number
		return Progress(state.Now(), spec.At(), Timing.STAMP)
	end)
	local lit, punch = spec.Wear(function(): boolean
		local id = entryOf()
		return id ~= 0 and titles.Worn() == id
	end)
	local box = Look.HEAD_BOX

	return create("Frame")({
		Name = "Head",
		Size = UDim2.fromOffset(box.X, box.Y),
		BackgroundTransparency = 1,
		create("Frame")({
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(box.X / 2, Look.HEAD_TITLE_Y),
			Size = UDim2.fromOffset(Look.HEAD_TITLE_WIDTH, Look.HEAD_TEXT),
			BackgroundTransparency = 1,
			create("UIScale")({
				Scale = function()
					local from = Timing.STAMP_FROM - (Timing.STAMP_FROM - 1) * Motion.Decelerate(stamped())
					return from + Timing.PUNCH * punch()
				end,
			}),
			derive(function()
				local entry = TitlesCore.ById[entryOf()]
				if not entry then return nil end
				return vide.untrack(function()
					return fitted(entry, Look.HEAD_TITLE_WIDTH, {
						TextSize = Look.HEAD_TEXT,
						Clock = spec.Clock,
						IsAnimated = spec.IsAnimated,
						Flash = lit,
						Transparency = function()
							return 1 - math.min(stamped() / Timing.STAMP_FADE, 1)
						end,
					}, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
					})
				end)
			end),
		}),
	})
end

-- Stands `head` over the stage copy's head in the dressing room while the section is on show, sized as the room's
-- lens draws it.
function Titles.Mount(head: Frame, state: Types.TEquipmentState, isOnShow: () -> boolean)
	local box = Look.HEAD_BOX
	local scale = source(1)
	local headPart = derive(function(): BasePart?
		local copy = state.StageCopy()
		local part = if copy then copy:FindFirstChild("Head") else nil
		return if part and part:IsA("BasePart") then part else nil
	end)
	local billboard = create("BillboardGui")({
		Name = "LockerTitle",
		Adornee = headPart,
		Size = UDim2.fromScale(box.X * Look.PX_STUDS, box.Y * Look.PX_STUDS),
		-- On the head's top, then raised along the camera's up: raised in world space it drifts sideways off the head
		-- off the screen's middle.
		StudsOffsetWorldSpace = function()
			local part = headPart()
			return Vector3.new(0, if part then part.Size.Y / 2 else 0.6, 0)
		end,
		StudsOffset = Vector3.new(0, Look.HEAD_GAP + box.Y * Look.PX_STUDS / 2, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Enabled = function()
			return isOnShow() and headPart() ~= nil
		end,
		Parent = LocalPlayer:FindFirstChildOfClass("PlayerGui"),
		-- The head is laid out in px; this fits it to however big the billboard is drawn.
		create("Frame")({
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			vide.changed("AbsoluteSize", function(size: Vector2)
				scale(size.X / box.X)
			end),
			create("Frame")({
				Name = "Scaled",
				Size = UDim2.fromOffset(box.X, box.Y),
				BackgroundTransparency = 1,
				create("UIScale")({
					Scale = scale,
				}),
				head,
			}),
		}),
	})
	vide.cleanup(function()
		billboard:Destroy()
	end)
end

return Titles
