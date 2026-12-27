--!nonstrict
-- The enemy grid (his middle panel): the page on show, each of its enemies as his card with the enemy's own rig on it,
-- a dark silhouette under a padlock until it is discovered. A page's cards are dealt in when the screen opens and when
-- the page is picked, and swept away as another is; the picked card's brackets close round it. The EVENTS page deals
-- the same cards with each event's own models (or its mark), a silhouette under the padlock until it is met; the
-- POTIONS page the recipe's bottle in its colour, or its silhouette under the padlock until it is brewed; the RELICS
-- page each relic's own model, a silhouette under the padlock until it is found.
--
-- A discovery not shown yet is drawn unknown until its page comes up, then revealed on its card (Parts.Known): the
-- padlock rattles, springs open and blows away, the silhouette burns white, the card pops, flashes and throws a ring,
-- and the enemy comes through in its colours. Its prize is paid as the page settles, struck on the card (Prize,
-- Claims), and it wears NEW until it has been looked at (Claims) or is picked.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EventPicture = require(script.Parent.EventPicture)
local Parts = require(script.Parent.Parts)
local Picture = require(script.Parent.Picture)
local Prize = require(script.Parent.Prize)
local Revealed = require(script.Parent.Revealed)
local padlock = require(script.Parent.Parent.Parent.Utils.padlock)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress

-- His drawn rects in px at 1080, from the panel's top left.
local Layout = table.freeze({
	PANEL = Vector2.new(504, 190),
	SIZE = Vector2.new(912, 750),
	-- The room round the panel inside the group that fades it, for its shadow and brackets.
	MARGIN = 48,
	-- The header (Heading's panel title): its row's left and middle, the count's right edge, the rule.
	TITLE = Vector2.new(24, 39),
	COUNT_RIGHT = 888,
	RULE = Vector2.new(24, 64),
	RULE_WIDTH = 864,
	-- The cards scroll in a window under the rule once a page has more than three rows (Scrollbar.Window); the first
	-- row's top in it, the steps between cards and their size.
	WINDOW_Y = 70,
	COLUMNS = 4,
	-- Every grid's margin and gap (24 from the panel's edge, 25 apart across and down), 11 px narrower than his: a card
	-- grows its brackets 17 px out under a press, and they must stay clear of the next card's and of the scrollbar.
	FIRST = Vector2.new(24, 19),
	STEP = Vector2.new(218, 219),
	CARD = Vector2.new(193, 194),
	-- Inside a card: the picture's box, the padlock's longer side over a silhouette and the NEW ribbon (its middle line
	-- meets the edges NEW_ALONG from the corner).
	-- What is drawn in the box (a body fills 86% of it, a bottle about as much) stays inside the room over the name plate
	-- at the peak of a press (ItemCard's Gesture: 1.1x under the hand, a 0.16 pop on top, 4 px up): at 158 the bodies
	-- stood on the names, and at 136 a press still threw them past the card's top (the user, 2026-11-30).
	PICTURE_BOX = 128,
	-- A recipe's bottle, its longer side, an event's mark, an event's models' box (as wide as the card's picture room,
	-- so a wide body is not shrunk to a square) and a relic's model's box (each picture of models keeps its own air).
	BOTTLE = 108,
	EVENT = 118,
	EVENT_MODELS = Vector2.new(184, 150),
	RELIC = 150,
	LOCK = 80,
	NEW_ALONG = 72,
	NEW_THICKNESS = 22,
	NEW_TEXT = 20,
})

-- The grid is what the screen is for: its panel drops in first (ScreenMotion).
local PANEL_ORDER = 1
-- The first and last columns' middles, which Scrollbar.Spread moves the cards between.
local FIRST_MIDDLE = Layout.FIRST.X + Layout.CARD.X / 2
local LAST_MIDDLE = Layout.FIRST.X + Layout.STEP.X * (Layout.COLUMNS - 1) + Layout.CARD.X / 2

local Timing = table.freeze({
	-- Its cards grow onto their places in a diagonal wave as it settles, and as a page is picked.
	DEAL_DELAY = ScreenMotion.Timing.DEAL_DELAY,
	DEAL_STAGGER = ScreenMotion.Timing.DEAL_STAGGER,
	DEAL = ScreenMotion.Timing.DEAL,
	-- A page picked: the old cards shrink away first.
	SWEEP = 0.12,
	-- The header is a title (ScreenMotion.Title): it slides in from the left as the panel opens, and again as a page is
	-- picked, which changes it.
	HEADER_DELAY = ScreenMotion.PanelDelay(PANEL_ORDER) + ScreenMotion.Timing.TITLE_DELAY,
	-- A reveal, from the moment the enemy starts coming through: the card pops, flashes and throws a ring.
	POP_PERIOD = 0.28,
	POP_DAMPING = 0.5,
	POP = 0.18,
	FLASH = 0.45,
	BURST = 0.55,
	-- Under the hand a locked card's padlock grows; pressed, it rattles on its spring (degrees).
	LOCK_GROW = 0.1,
	RATTLE_PERIOD = 0.11,
	RATTLE_DAMPING = 0.22,
	RATTLE = 14,
	-- The count going up punches it this much.
	COUNT_PUNCH = 0.3,
	-- An event's mark leans this far (degrees) under the hand.
	EVENT_LEAN = -6,
})

-- The panel is raised to just under the top bar, its bottom staying put: the window of cards grows with it.
local panelLift = panelTop.Lift(Layout.PANEL.Y)
local function panelSize(): UDim2
	return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + panelLift())
end

local function windowHeight(): number
	return Layout.SIZE.Y + panelLift() - Layout.WINDOW_Y - Scrollbar.Room.BOTTOM
end

local Grid = {}

-- Where card `order` stands in the window, its middle.
local function placeOf(order: number): Vector2
	local column = (order - 1) % Layout.COLUMNS
	local row = (order - 1) // Layout.COLUMNS
	return Vector2.new(
		Layout.FIRST.X + Layout.STEP.X * column + Layout.CARD.X / 2,
		Layout.FIRST.Y + Layout.STEP.Y * row + Layout.CARD.Y / 2
	)
end

-- When card `order` starts growing in, from its page's start: one diagonal wave from the grid's top left corner
-- (ScreenMotion.Deal).
local function dealDelay(order: number): number
	return ScreenMotion.Deal(0, (order - 1) // Layout.COLUMNS + 1, (order - 1) % Layout.COLUMNS + 1)
end

-- The padlock over an unknown enemy's silhouette: `unlocking` is seconds into its reveal (0 shut), `rattle` and `rise`
-- the hand's.
local function lock(unlocking: () -> number, rattle: () -> number, rise: () -> number): Frame
	return padlock.Build({
		Unlocking = unlocking,
		Turn = rattle,
		Grow = function(): number
			return Timing.LOCK_GROW * rise()
		end,
		At = ItemCard.PictureAt(Layout.CARD),
		Longest = Layout.LOCK,
		ZIndex = 5,
	})
end

-- One card, an enemy's or a recipe's. `spec`: Key (its page's), Id (its record's), Name, Accent, Known (Parts.Known's 0
-- to 1), SinceLit (Parts.SinceLit), IsSelected, IsNew (whether it wears NEW once known), Select (the press) and Picture
-- (burned, lit, hand) -> the thing drawn over its silhouette. `room` is the page's room for its bar (Scrollbar.Window):
-- the columns spread into it while the page fits.
local function card(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	spec,
	order: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local accent = spec.Accent
	local hand = Hand.React("Take")
	local known = spec.Known
	local burned = Parts.Burned(known)
	local lit = Parts.Lit(known)
	local isSelected = spec.IsSelected
	local sinceLit = spec.SinceLit
	local flash = Parts.Fading(sinceLit, Timing.FLASH)
	local burst = Parts.Over(sinceLit, Timing.BURST, 1)
	-- Seconds into the reveal, for the padlock: 0 while unknown, past its leaving once known.
	local unlocking = function(): number
		return known() * Parts.REVEAL_SECONDS
	end
	local rattle, strikeRattle = Hand.Kick(Timing.RATTLE_PERIOD, Timing.RATTLE_DAMPING)
	local pop = Parts.Popped(sinceLit, Timing.POP, Timing.POP_PERIOD, Timing.POP_DAMPING)
	local prize = Prize.React(state, spec.Key, spec.Id, lit)

	local accentNow = function(): Color3
		return Parts.LOCKED:Lerp(accent, lit())
	end
	local glow = function(): Color3
		local color = if prize.IsWaiting() then Palette.Green else accentNow()
		return color:Lerp(Palette.White, math.max(flash(), prize.Flash()))
	end
	local at = placeOf(order)

	return ItemCard.Build({
		Name = spec.Name,
		Size = Layout.CARD,
		Position = function()
			return UDim2.fromOffset(Scrollbar.Spread(at.X, FIRST_MIDDLE, LAST_MIDDLE, room()), at.Y)
		end,
		Hand = hand,
		Accent = accentNow,
		Glow = glow,
		Title = function()
			if lit() > 0 then return string.upper(spec.Name) end
			-- What it pays stands in its name's place (Prize.Band).
			return if prize.IsOwed() then "" else Parts.UNKNOWN
		end,
		Lit = lit,
		IsSelected = isSelected,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		-- The light crosses it as it is dealt.
		Sheen = dealt,
		GlowLift = prize.Lift,
		Pop = function()
			return pop() + prize.Pop()
		end,
		Flash = function()
			return math.max(flash(), prize.Flash())
		end,
		Ring = function()
			return if burst() < 1 then burst() else prize.Ring()
		end,
		Picture = spec.Picture(burned, lit, hand),
		Children = {
			lock(unlocking, rattle, hand.Rise),
			-- The card itself is what its Gems fly out of, and what tells whether it is in view.
			vide.action(function(face: Instance)
				local key = Parts.PrizeKey(spec.Key, spec.Id)
				actions.MarkGlyph(key, face :: GuiObject)
				vide.cleanup(function()
					actions.MarkGlyph(key, face :: GuiObject, true)
				end)
			end),
			Prize.Check(prize),
			Prize.Band(spec.Key, spec.Id, prize.IsOwed, lit, Layout.CARD),
			Ribbon.Build({
				Corner = "TopRight",
				Text = "NEW",
				Color = Palette.Pink,
				IsShown = function()
					return spec.IsNew() and lit() >= 1 and not prize.IsWaiting()
				end,
				Along = Layout.NEW_ALONG,
				Thickness = Layout.NEW_THICKNESS,
				TextSize = Layout.NEW_TEXT,
				Delay = dealDelay(order) + Timing.DEAL,
				CallOrder = order,
				ZIndex = 6,
			}),
		},
		Activated = function()
			if unlocking() == 0 then strikeRattle(Timing.RATTLE) end
			spec.Select()
		end,
	})
end

local function enemyCard(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	key: number,
	enemy,
	order: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local id = enemy.Id
	local function idOf(): number
		return id
	end

	return card(state, actions, {
		Key = key,
		Id = id,
		Name = enemy.Name,
		Accent = Parts.Threat(enemy).Accent,
		Known = Parts.Known(state, idOf),
		SinceLit = Parts.SinceLit(state, idOf),
		IsSelected = derive(function(): boolean
			return state.Selected() == id
		end),
		IsNew = function(): boolean
			return state.Unread()[id] == true
		end,
		Select = function()
			actions.Select(id)
		end,
		Picture = function(burned: () -> number, lit: () -> number, _)
			-- Its picture rendered (no ViewportFrame): under the hand the card lifts it.
			return Picture.Still(function()
				return enemy
			end, {
				Burned = burned,
				Lit = lit,
			}, {
				Name = "Enemy",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(Layout.PICTURE_BOX, Layout.PICTURE_BOX),
			})
		end,
	}, order, dealt, room)
end

-- An event's card: its models rendered, or its mark for one without them, once met, its silhouette under the padlock
-- before; under the hand it lifts and leans like a thing picked up.
local function eventCard(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	event,
	order: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local id = event.Id
	local function idOf(): number
		return id
	end

	return card(state, actions, {
		Key = Parts.EVENTS,
		Id = id,
		Name = event.Name,
		Accent = event.Accent,
		Known = Parts.EventKnown(state, idOf),
		SinceLit = Parts.EventSinceLit(state, idOf),
		IsSelected = derive(function(): boolean
			return state.SelectedEvent() == id
		end),
		IsNew = function(): boolean
			return state.EventsUnread()[id] == true
		end,
		Select = function()
			actions.SelectEvent(id)
		end,
		Picture = function(burned: () -> number, lit: () -> number, hand)
			-- Its models rendered (no ViewportFrame) as tall as the models' room, or its mark for one without them.
			return Revealed.Of(event.Icon, { Burned = burned, Lit = lit }, {
				Name = "Mark",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = if EventPicture.Has(event)
					then UDim2.fromOffset(Layout.EVENT_MODELS.Y, Layout.EVENT_MODELS.Y)
					else Components.PictureBox(Layout.EVENT),
				Rotation = function()
					return Timing.EVENT_LEAN * hand.Rise()
				end,
			})
		end,
	}, order, dealt, room)
end

-- A relic's card: its model rendered once found, its silhouette under the padlock before, the card in its rarity's
-- accent; under the hand it lifts and leans like a thing picked up, as an event's mark does.
local function relicCard(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	key: number,
	relic,
	order: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local id = relic.Id
	local function idOf(): number
		return id
	end

	return card(state, actions, {
		Key = key,
		Id = id,
		Name = relic.Name,
		Accent = Parts.RelicRarity(relic).Accent,
		Known = Parts.RelicKnown(state, idOf),
		SinceLit = Parts.RelicSinceLit(state, idOf),
		IsSelected = derive(function(): boolean
			return state.SelectedRelic() == id
		end),
		IsNew = function(): boolean
			return state.RelicsUnread()[id] == true
		end,
		Select = function()
			actions.SelectRelic(id)
		end,
		Picture = function(burned: () -> number, lit: () -> number, hand)
			-- Its model rendered (TRelic.Icon: no ViewportFrame).
			return Revealed.Of(relic.Icon, { Burned = burned, Lit = lit }, {
				Rotation = function()
					return Timing.EVENT_LEAN * hand.Rise()
				end,
				Name = "Relic",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(Layout.RELIC, Layout.RELIC),
			})
		end,
	}, order, dealt, room)
end

-- A recipe's card: its own picture once brewed, its silhouette under the padlock before. A recipe new from the lab is
-- revealed on it as an enemy is.
local function potionCard(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	recipe,
	order: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local id = recipe.Id
	local color = Parts.PotionColor(recipe)
	local function idOf(): number
		return id
	end

	return card(state, actions, {
		Key = Parts.POTIONS,
		Id = id,
		Name = recipe.Name,
		Accent = color,
		Known = Parts.PotionKnown(state, idOf),
		SinceLit = Parts.PotionSinceLit(state, idOf),
		IsSelected = derive(function(): boolean
			return state.SelectedPotion() == id
		end),
		IsNew = function(): boolean
			return Parts.IsPotionNew(state, id)
		end,
		Select = function()
			actions.SelectPotion(id)
		end,
		Picture = function(burned: () -> number, lit: () -> number, _)
			return Revealed.Of(recipe.Icon, { Burned = burned, Lit = lit }, {
				Name = "Bottle",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.BOTTLE),
			})
		end,
	}, order, dealt, room)
end

-- One page's cards, for vide.switch: grown in when the page comes up and shrunk away when another does. They leave the
-- screen with the panel. `shown` is the panel's fade, which the scrollbar follows.
local function page(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	category,
	present: () -> boolean,
	shown: () -> number
)
	-- When this page's cards start growing in: the later of the open and the pick of the page.
	local builtAt = UiClock.Now()
	local size = Parts.Size(category)
	actions.Stir(Timing.DEAL_DELAY + Timing.DEAL + Timing.DEAL_STAGGER * size)
	local window: ScrollingFrame? = nil
	local isSeen = Scrollbar.Seen(function()
		return window
	end, windowHeight, state.ToggledAt)
	-- `isGated`: a card out of the window as it comes in stands at 1 and reads no clock (not the scrollbar's).
	local function dealt(order: number, isGated: boolean): () -> number
		local middle = placeOf(order).Y
		-- A card built after its place in the wave has gone by grows in from there.
		local madeAt = UiClock.Now() - dealDelay(order)
		return derive(function(): number
			if isGated and not isSeen(middle - Layout.CARD.Y / 2, middle + Layout.CARD.Y / 2) then return 1 end
			if not present() then
				return 1 - Motion.Accelerate(Progress(state.Now(), state.CategoryAt(), Timing.SWEEP))
			end
			if not state.IsOpen() then return 1 end
			-- A page picked deals as soon as the old cards are swept, with the same wave.
			local from = math.max(state.ToggledAt(), builtAt + Timing.SWEEP - Timing.DEAL_DELAY, madeAt)
			return Progress(state.Now(), from, Timing.DEAL, dealDelay(order))
		end)
	end

	local room = source(1)
	local children = table.create(size)
	local function place(order: number, build: (dealt: () -> number) -> TextButton)
		children[order] = vide.show(Kept.InTurn(present), function(): TextButton
			actions.Stir(Timing.DEAL_DELAY + Timing.DEAL)
			return build(dealt(order, true))
		end)
	end
	for order, enemy in category.Enemies do
		place(order, function(grown)
			return enemyCard(state, actions, category.Key, enemy, order, grown, room)
		end)
	end
	for order, event in category.Events or {} do
		place(order, function(grown)
			return eventCard(state, actions, event, order, grown, room)
		end)
	end
	for order, recipe in category.Potions or {} do
		place(order, function(grown)
			return potionCard(state, actions, recipe, order, grown, room)
		end)
	end
	for order, relic in category.Relics or {} do
		place(order, function(grown)
			return relicCard(state, actions, category.Key, relic, order, grown, room)
		end)
	end

	local rows = math.max(1, math.ceil(size / Layout.COLUMNS))
	local firstDealt = dealt(1, false)
	local holder, scroller = Scrollbar.Window({
		Name = category.Word,
		Width = Layout.SIZE.X,
		Top = Layout.WINDOW_Y,
		Height = windowHeight,
		Canvas = Layout.FIRST.Y + (rows - 1) * Layout.STEP.Y + Layout.CARD.Y + Scrollbar.Room.UNDER,
		-- Drawn out once the page's first card has landed, and gone with the cards as another page is picked.
		Shown = function(): number
			return shown() * firstDealt()
		end,
		Room = room,
	}, children)
	window = scroller
	actions.MarkWindow(scroller)
	-- Destroyed after vide has unparented it: vide unparents a branch's instances after its cleanup, and a destroyed
	-- instance's Parent is locked.
	vide.cleanup(function()
		task.defer(holder.Destroy, holder)
	end)

	return holder, Timing.SWEEP + 0.02
end

function Grid.Build(state: Types.TIndexState, actions: Types.TIndexActions, elapsed: () -> number): Frame
	local drop = Parts.Drop(state, elapsed, PANEL_ORDER)
	local faded = Parts.Faded(state, elapsed, ScreenMotion.PanelDelay(PANEL_ORDER))
	local shown = derive(function(): number
		return 1 - faded()
	end)
	local landed = Parts.Landed(state, elapsed, PANEL_ORDER)
	local category = derive(function()
		return Parts.CATEGORIES[state.Category()]
	end)
	local since = derive(function(): number
		return state.Now() - state.ToggledAt()
	end)
	local headerAt = derive(function(): number
		return math.max(Timing.HEADER_DELAY, state.CategoryAt() - state.ToggledAt())
	end)
	local headerSlide = derive(function(): number
		return math.round(ScreenMotion.Title(state.IsOpen(), since(), headerAt()))
	end)
	-- Shut, the panel's group fades it.
	local headerShown = derive(function(): number
		if not state.IsOpen() then return 1 end
		return ScreenMotion.Shown(true, since(), headerAt())
	end)
	local ruled = derive(function(): number
		return ScreenMotion.Rule(state.IsOpen(), since(), Timing.HEADER_DELAY)
	end)
	local found = derive(function(): number
		return Parts.FoundCount(state, category())
	end)
	local punch = Parts.Punched(found, Timing.COUNT_PUNCH, state.Category)

	local pages = {}
	for key, each in Parts.CATEGORIES do
		pages[key] = function(present)
			return page(state, actions, each, present, shown)
		end
	end
	local margin = Layout.MARGIN

	-- The panel and its header fade as one picture in a group with room for its shadow. The cards are not in it:
	-- they carry the enemies' own pictures and move under the hand, and a group redraws its whole canvas whenever
	-- anything in it changes; they fade through a group of their own only while the screen comes and goes.
	return create("Frame")({
		Name = "Grid",
		Position = function()
			return UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y - panelLift() + math.round(drop()))
		end,
		Size = panelSize,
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
				Size = panelSize,
				Components.Sheen(landed, 5, Layout.SIZE.X / Layout.SIZE.Y),
				Heading.Title("Panel", {
					Glyph = function()
						return category().Picture
					end,
					Text = function()
						return category().Word
					end,
					Slide = headerSlide,
					Shown = headerShown,
				}, {
					Name = "Page",
					Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y),
				}),
				Heading.Info({
					Text = function()
						return Translate.F(
							"DISCOVERED {found} / {total}",
							{ found = found(), total = Parts.Size(category()) }
						)
					end,
					Slide = headerSlide,
					Shown = headerShown,
				}, {
					Name = "Count",
					Position = UDim2.fromOffset(Layout.COUNT_RIGHT, Layout.TITLE.Y),
					-- A count going up punches it, from its right end.
					create("UIScale")({
						Scale = function()
							return 1 + punch()
						end,
					}),
				}),
				Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = ruled }, {
					Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
					ZIndex = 4,
				}),
			}),
		}),
		-- With the Chrome's margin, so a group does not clip the cards' glow and brackets as they fade.
		Components.FadeGroup("Cards", shown, {
			Position = UDim2.fromOffset(-margin, -margin),
			Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
			ZIndex = 2,
		}, {
			create("Frame")({
				Name = "Cards",
				Position = UDim2.fromOffset(margin, margin),
				Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
				BackgroundTransparency = 1,
				vide.switch(state.Category)(pages),
			}),
		}),
	})
end

return Grid
