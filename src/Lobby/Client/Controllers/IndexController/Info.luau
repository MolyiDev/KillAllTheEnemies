--!nonstrict
-- The enemy info panel (his right panel): the picked enemy standing mid stride on a stage, then its page and
-- attacks as tags, its name, what it does, the maps it comes on and three numbers. His TRACK ENEMY is left out, and the
-- stage takes its room. On the EVENTS page it is the picked event: its models floating on the stage (or its mark), its
-- tags, its name and words, how many times it came and was completed, what it pays and how
-- rare it is; a click pops it in its own sound. On the POTIONS page it is the picked recipe: its bottle on the stage, its two energies as the tags, its name
-- and words, how often it was brewed, and what it adds. On the RELICS page it is the picked relic: its model floating
-- on the stage, its rarity as the tags, its name and line, how many times it was found
-- and how rare it is; a click pops it in its rarity's sound. On the PASSIVES page it is the picked passive, drawn as a
-- relic is: its picture, PASSIVE, its Common card's line, how many of its cards were taken and the most a run takes.
--
-- Every picture on the stage is its render (no ViewportFrame). A press on the stage hops it, pops an event's or a
-- relic's (an unknown one rattles), and cheers the stage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local StatParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.StatParts)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local IndexCore = require(ReplicatedStorage.GlobalShared.Core.IndexCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
-- The lab's words for an energy and an effect; its pure Parts, never its init, which waits on the network.
local LabParts = require(script.Parent.Parent.MutationController.Parts)
local EventPicture = require(script.Parent.EventPicture)
local Parts = require(script.Parent.Parts)
local Picture = require(script.Parent.Picture)
local Revealed = require(script.Parent.Revealed)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label
local ENEMIES = DataCore.Enemies.ById
local POTIONS = DataCore.Potions.ById
local EVENTS = DataCore.Events.ById
-- Every relic and passive record (a passive's Id is past Parts.PASSIVE_IDS).
local RELICS = Parts.RELICS_BY_ID

-- His drawn rects in px at 1080, from the panel's top left. Everything under the stage is his, moved down the 96 px
-- TRACK ENEMY left, which the stage grew into.
local Layout = table.freeze({
	PANEL_RIGHT = 40,
	PANEL_Y = 190,
	SIZE = Vector2.new(440, 850),
	MARGIN = 48,
	STAGE = Vector2.new(24, 24),
	STAGE_SIZE = Vector2.new(392, 396),
	-- Inside the stage: the rings' middle and radii, the floor's middle and size, the enemy's box and middle, the "?".
	RINGS = Vector2.new(196, 176),
	OUTER_RADIUS = 122,
	INNER_RADIUS = 86,
	-- The art behind the enemy when it is not his rings, and the stage card's edge it is clipped inside.
	SHOWCASE = 340,
	EDGE = 3,
	FLOOR = Vector2.new(196, 352),
	FLOOR_SIZE = Vector2.new(250, 45),
	ENEMY = Vector2.new(196, 205),
	ENEMY_BOX = 340,
	-- A recipe's bottle in place of the enemy: its middle and longer side.
	BOTTLE = Vector2.new(196, 220),
	BOTTLE_SIZE = 230,
	-- How far below its middle the bottle's round belly is, where an unknown one's "?" stands.
	BOTTLE_BELLY = 40,
	-- An event's mark in place of the enemy: its middle and longer side, its foot clear of the floor at the low of its
	-- float.
	EVENT = Vector2.new(196, 206),
	EVENT_SIZE = 236,
	-- An event's models in place of its mark: their box (framed for any turn, as a relic's).
	EVENT_MODELS_SIZE = 330,
	-- A relic's model in place of the enemy: its box (its picture is framed for any turn, so it fills less of it).
	RELIC_SIZE = 330,
	MYSTERY_TEXT = 120,
	-- What discovering it pays, in the stage's top left corner until it is paid.
	PRIZE = Vector2.new(18, 16),
	PRIZE_SIZE = 28,
	PRIZE_TEXT = 24,
	-- The tags: their row, height, side padding, gap and letters (every details panel's chips: the weapons screen's).
	TAGS = Vector2.new(24, 444),
	TAG_HEIGHT = 31,
	TAG_PAD = 10,
	TAG_GAP = 10,
	TAG_TEXT = 21,
	-- Tags too wide for a line take a second over it, the stage that much shorter; past TAG_LINES they shrink to fit: a
	-- phone's stage has one line to give.
	TAG_LINES = 2,
	TAG_LINE_GAP = 8,
	-- The least they shrink to, in percent.
	TAG_LEAST = 40,
	NAME = Vector2.new(24, 486),
	NAME_SIZE = Vector2.new(392, 56),
	DESCRIPTION = Vector2.new(24, 552),
	DESCRIPTION_SIZE = Vector2.new(392, 66),
	DESCRIPTION_TEXT = 21,
	-- The stats under the description (StatParts): their top, width and the gap between rows. An enemy's are rows; a
	-- recipe's are its BREWED row, then EFFECTS and its effects as chips two to a row: four rows of effects would not
	-- fit under the description on a phone, where the panel is not raised. An enemy's four rows (three line rows and
	-- the threat's bar) end 24 over the panel's foot (826).
	STATS_TOP = 626,
	STATS_WIDTH = 392,
	-- PAYS's words when an event pays three things: GOLD + GEMS + RELICS at the rows' 32 ran over the caption.
	ROW_GAP = 4,
	CHIP_GAP = 12,
	EFFECTS_GAP = 10,
	EFFECTS_TITLE = 24,
	EFFECT_GAP = 8,
})

-- The info's panel drops in third, after the grid and the categories (ScreenMotion); its stage grows in with it and the
-- enemy drops onto the stage after it.
local PANEL_ORDER = 3

local Timing = table.freeze({
	-- The stage grows in from this share of its size.
	STAGE_DELAY = ScreenMotion.PanelDelay(PANEL_ORDER),
	STAGE_FROM = 0.9,
	SUBJECT_DELAY = ScreenMotion.PanelDelay(PANEL_ORDER) + ScreenMotion.Timing.SUBJECT_DELAY,
	-- What is written under the stage is one wave of rows down the panel (ScreenMotion's details panel), each row's
	-- place in it here (the stage is the first): each drops in and fades, and a pick replays them all. Its numbers run
	-- up from nothing from their row's start, on the open and on each pick.
	ROWS = table.freeze({
		TAGS = 2,
		NAME = 3,
		DESCRIPTION = 4,
		STATS = 5,
		STATS_LOW = 6,
	}),
	-- A new pick: the enemy drops onto the floor from a little smaller as it swings in.
	ARRIVE = ScreenMotion.Timing.IN,
	DROP_FROM = ScreenMotion.Timing.SUBJECT_DROP,
	GROW_FROM = 0.86,
	-- A reveal on the stage: it flashes and throws a ring, once the enemy starts coming through.
	FLASH = 0.5,
	BURST = 0.7,
	BURST_REACH = 40,
	-- A claim flashes the stage this much as strongly.
	STRIKE_FLASH = 0.4,
	-- A click: the body hops (px) and a ring runs out across the floor.
	HOP = -18,
	HOP_PERIOD = 0.4,
	HOP_DAMPING = 0.4,
	-- The stage giving a line up to the tags, and taking it back.
	TAGS_PERIOD = 0.3,
	FLOOR_RING = 0.6,
	FLOOR_RING_GROW = 0.5,
	-- An event's mark floats (px) and leans (degrees) on two slow clocks, so it never repeats a beat.
	FLOAT = 7,
	FLOAT_PERIOD = 2.6,
	TILT = 2.5,
	TILT_PERIOD = 3.7,
	-- A click or its reveal pops it this much on its spring; an unknown one rattles (degrees) instead.
	MARK_PERIOD = 0.32,
	MARK_DAMPING = 0.38,
	MARK_POP = 0.14,
	MARK_JACKPOT = 0.24,
	RATTLE_PERIOD = 0.11,
	RATTLE_DAMPING = 0.22,
	RATTLE = 14,
})

-- What an unknown enemy's panel says, and an unknown recipe's.
local UNKNOWN_DESCRIPTION = Translate.Mark("Kill one in a run to discover it.")
local UNKNOWN_RECIPE = Translate.Mark("Brew it in the Mutation Lab to discover it.")
local UNKNOWN_EVENT = Translate.Mark("Meet it in a run to discover it.")
local UNKNOWN_RELIC = Translate.Mark("Find it in a run to discover it.")
local UNKNOWN_PASSIVE = Translate.Mark("Pick it in a run to discover it.")
-- What a rarer brew adds and how long the rarest lasts, worded off the lab's rules.

-- The panel is raised to just under the top bar, its bottom staying put: the stage grows into the room, its picture
-- kept in its middle, and what is written under it keeps its place.
local lift = panelTop.Lift(Layout.PANEL_Y)

local Info = {}

-- A number that rolls up from 0 for each pick and each open, to `target`, from its box's place in the wave: `row` and
-- `column`.
local function rolled(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	target: () -> number,
	row: number,
	column: number
): () -> number
	local opened = ScreenMotion.Deal(ScreenMotion.PanelDelay(PANEL_ORDER), row, column)
	local step = ScreenMotion.Timing.DEAL_STAGGER * (row + column - 2)
	local at = derive(function(): number
		return math.max(state.ToggledAt() + opened, state.SelectedAt() + step)
	end)
	vide.effect(function()
		at()
		vide.untrack(function()
			actions.Stir(opened + ScreenMotion.Timing.COUNT)
		end)
	end)

	return derive(function(): number
		return target() * Motion.Out(Progress(state.Now(), at(), ScreenMotion.Timing.COUNT))
	end)
end

-- A recipe's effect at Common for its chip: the upgrade's picture, how much it adds and its name, as the run's upgrade
-- cards name it.
type TEffectChip = { Icon: string, Amount: string, Words: string, IsUnknown: boolean? }
local function effectChips(recipe: TData.TPotion): { TEffectChip }
	local chips = {}
	for index, effect in PotionsCore.Effects(recipe, ERarities.Common) do
		local upgrade = DataCore.Upgrades.ById[effect.Upgrade]
		local amount = math.floor(effect.Amount * upgrade.PercentScale + 0.5)
		chips[index] = {
			Icon = upgrade.Icon,
			Amount = `+{amount}{if upgrade.PercentScale == 100 then "%" else ""}`,
			Words = string.upper(upgrade.Name),
		}
	end
	return chips
end

-- A recipe not brewed yet: two locked chips in the unknown's lavender, no amount.
local UNKNOWN_CHIP = table.freeze({ Icon = EIcons.Lock, Amount = "", Words = "???", IsUnknown = true })
local UNKNOWN_CHIPS = table.freeze({ UNKNOWN_CHIP, UNKNOWN_CHIP })

-- The most effects a recipe has: a chip each, two to a row.
local MOST_EFFECTS = 4

-- A word of the tags' row before it is built: a tag (Word, Color, IsFilled), or the "+" between a recipe's shards.
type TTagWord = { Word: string, Color: Color3, IsFilled: boolean? } | { IsPlus: true }
local PLUS: TTagWord = table.freeze({ IsPlus = true })

-- The tags as they are laid: each one's width (none until all are measured) and line (from 1), how many lines, and how
-- far all of them shrink.
type TTagRow = { Words: { TTagWord }, Widths: { number }, Lines: { number }, Count: number, Scale: number }

-- A tag (Components.Tag): the category strong in its colour (lettered white on pink and violet as the rarities are, ink
-- on the brighter ones), or a quiet one in it.
-- `width` fixes its width (its word centred in it); nil sizes it to its word.
-- `word` is measured (its width), so drawn as T answers it.
local function tag(word: string, color: Color3, isFilled: boolean, order: number, width: number?): Frame
	return Components.Tag({
		Accent = color,
		Text = Translate.T(word),
		AutoLocalize = false,
		IsInk = color ~= Palette.Pink and color ~= Palette.Violet,
		IsQuiet = not isFilled,
		Height = Layout.TAG_HEIGHT,
		TextSize = Layout.TAG_TEXT,
		Pad = Layout.TAG_PAD,
		Width = width,
	}, { Name = word, LayoutOrder = order })
end

-- Which line each tag of `widths` (design px) stands on, how many lines that is, and how far all of them shrink: 1 unless
-- they need more than TAG_LINES at full size.
local function wrapTags(widths: { number }): ({ number }, number, number)
	local lines, count, scale = table.create(#widths, 1), 1, 1
	for percent = 100, Layout.TAG_LEAST, -2 do
		scale = percent / 100
		local room, x = Layout.NAME_SIZE.X / scale, 0
		count = 1
		for index, width in widths do
			if x > 0 and x + Layout.TAG_GAP + width > room then
				count += 1
				x = 0
			end
			x += width + if x > 0 then Layout.TAG_GAP else 0
			lines[index] = count
		end
		if count <= Layout.TAG_LINES then break end
	end
	return lines, count, scale
end

-- A source of the Icon of `record()`: an event, a recipe, a relic or a passive, or nil for none.
local function iconOf(record: () -> { Icon: string }?): () -> string?
	return function()
		local current = record()
		return if current then current.Icon else nil
	end
end

-- The stage: the picked enemy on its floor between his rings; on the EVENTS page the picked event's models or mark
-- (`subject.Event`, nil on the other pages) floating there instead, a silhouette under the "?" until met; on the
-- POTIONS page the picked recipe's bottle (`subject.Potion`), its silhouette under the "?" until brewed; on the RELICS
-- page the picked relic's model (`subject.Relic`) floating as a mark does, a silhouette under the "?" until found.
-- `subject` holds them and how known each is (Enemy, Known, Event, EventKnown, Potion, IsBrewed, Relic, RelicKnown), and
-- how much of the stage's foot the tags take (Shortened).
local function stage(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	elapsed: () -> number,
	subject: { [string]: any }
): Frame
	local enemy, known = subject.Enemy, subject.Known
	local event, eventKnown = subject.Event, subject.EventKnown
	local potion, isBrewed = subject.Potion, subject.IsBrewed
	local relic, relicKnown = subject.Relic, subject.RelicKnown
	local shortened = subject.Shortened
	local function lowered(): number
		return math.round((lift() - shortened()) / 2)
	end
	-- It grows in from nearly its size, fading through a group of its own (Info.Build), and leaves with its panel.
	local stageScale = derive(function(): number
		local grown = ScreenMotion.Arrived(state.IsOpen(), elapsed(), Timing.STAGE_DELAY)
		return Motion.Lerp(Timing.STAGE_FROM, 1, grown)
	end)
	local stageFade = Parts.Faded(state, elapsed, Timing.STAGE_DELAY)
	local lit = Parts.Lit(known)
	local burned = Parts.Burned(known)
	local eventLit = Parts.Lit(eventKnown)
	local eventBurned = Parts.Burned(eventKnown)
	local relicLit = Parts.Lit(relicKnown)
	local relicBurned = Parts.Burned(relicKnown)
	local accent = derive(function(): Color3
		local recipe = potion()
		if recipe then return if isBrewed() then Parts.PotionColor(recipe) else Parts.LOCKED end
		local found = relic()
		if found then return Parts.LOCKED:Lerp(Parts.RelicRarity(found).Accent, relicLit()) end
		local current = event()
		if current then return Parts.LOCKED:Lerp(current.Accent, eventLit()) end
		return Parts.LOCKED:Lerp(Parts.Threat(enemy()).Accent, lit())
	end)
	-- The rig on show: none on the EVENTS, POTIONS and RELICS pages.
	local shownEnemy = derive(function()
		return if potion() or event() or relic() then nil else enemy()
	end)
	-- What the reveal's flash and ring follow: an enemy's, an event's or a relic's; no recipe has a reveal here.
	local revealedId = function(): number
		return if potion() or event() or relic() then 0 else state.Selected()
	end
	local revealedEventId = function(): number
		return if event() then state.SelectedEvent() else 0
	end
	local revealedRelicId = function(): number
		return if relic() then state.SelectedRelic() else 0
	end
	-- The moment the enemy on the stage last came on: the open, or the pick of another.
	local cameAt = derive(function(): number
		return math.max(state.ToggledAt() + Timing.SUBJECT_DELAY, state.SelectedAt())
	end)
	local risen = derive(function(): number
		if not state.IsOpen() then return 1 end
		return Progress(state.Now(), cameAt(), Timing.ARRIVE)
	end)
	-- How far gone the picture on the stage is: with the stage, and as it arrives.
	local pictureFade = derive(function(): number
		return math.max(stageFade(), 1 - Motion.Out(risen()))
	end)
	local enemySinceLit = Parts.SinceLit(state, revealedId)
	local eventSinceLit = Parts.EventSinceLit(state, revealedEventId)
	local relicSinceLit = Parts.RelicSinceLit(state, revealedRelicId)
	local sinceLit = derive(function(): number?
		if relic() then return relicSinceLit() end
		return if event() then eventSinceLit() else enemySinceLit()
	end)
	-- Its prize: shown until it is paid, dim until it is found, and struck on the stage as on its card.
	local sinceStrike = Parts.SinceStrike(state, function(): number
		return Parts.PrizeKey(state.Category(), Parts.SelectedId(state))
	end)
	local isPrizeShown = derive(function(): boolean
		local at = sinceStrike()
		return (at ~= nil and at < 0) or Parts.IsOwed(state, state.Category(), Parts.SelectedId(state))
	end)
	local prizeLit = derive(function(): number
		return if Parts.IsReady(state, state.Category(), Parts.SelectedId(state)) or sinceStrike() then 1 else 0
	end)
	-- Kept while a page and its pick change one after the other: a record's Id is its own page's alone.
	local prizeList = {}
	local prizes = derive(function()
		local entry = IndexCore.PAGES[state.Category()].ById[Parts.DataId(state.Category(), Parts.SelectedId(state))]
		if entry then prizeList = entry.Prizes end
		return prizeList
	end)
	local litFlash, strikeFlash = Parts.Fading(sinceLit, Timing.FLASH), Parts.Fading(sinceStrike, Timing.FLASH)
	local litBurst, strikeBurst = Parts.Over(sinceLit, Timing.BURST, 1), Parts.Over(sinceStrike, Timing.BURST, 1)
	local flash = derive(function(): number
		return math.max(litFlash(), Timing.STRIKE_FLASH * strikeFlash())
	end)
	local burst = derive(function(): number
		return if litBurst() < 1 then litBurst() else strikeBurst()
	end)
	local hop, strikeHop = Hand.Kick(Timing.HOP_PERIOD, Timing.HOP_DAMPING)
	local floorRing = derive(function(): number
		return Progress(state.Now(), state.PokedAt(), Timing.FLOOR_RING)
	end)
	-- An event's mark: its float's clock (written every frame only while one is on the stage), its pop and its rattle.
	local floatClock = source(0)
	local markPop, strikeMarkPop = Hand.Kick(Timing.MARK_PERIOD, Timing.MARK_DAMPING)
	local markRattle, strikeMarkRattle = Hand.Kick(Timing.RATTLE_PERIOD, Timing.RATTLE_DAMPING)
	-- Where an event's mark or a relic's model is, in the stage's clipped face's px: dropping in, hopping to a click and
	-- floating; and its scale, growing in and popping.
	local function markAt(): UDim2
		local drop = -Timing.DROP_FROM * (1 - Motion.Decelerate(risen()))
		local float = Timing.FLOAT * math.sin(2 * math.pi * floatClock() / Timing.FLOAT_PERIOD)
		local middleY = Layout.EVENT.Y - Layout.EDGE + lowered()
		return UDim2.fromOffset(Layout.EVENT.X - Layout.EDGE, middleY + math.round(drop + hop() + float))
	end
	local function markScale(): number
		return Motion.Lerp(Timing.GROW_FROM, 1, Motion.Decelerate(risen())) * (1 + markPop())
	end

	-- The float's clock, stepped on UiClock's steps while the screen is up (it writes the screen's ScreenGui).
	local clock = 0
	local lastAt = 0
	local isFloating = false
	local function step(now: number): boolean
		if not isFloating then return false end
		clock += now - lastAt
		lastAt = now
		if event() or relic() then floatClock(clock) end
		return true
	end

	local function poke()
		strikeHop(Timing.HOP)
		local current = event()
		local found = relic()
		if (current and eventLit() < 1) or (found and relicLit() < 1) then
			strikeMarkRattle(Timing.RATTLE)
		elseif current or found then
			strikeMarkPop(Timing.MARK_POP)
		end
		actions.Poke()
	end

	-- A press on the stage pokes what is on it.
	local function grab(input: InputObject)
		local isPointer = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		-- Begin: a finger sliding in from elsewhere fires InputBegan too, and presses nothing.
		if isPointer and input.UserInputState == Enum.UserInputState.Begin then poke() end
	end

	-- An event or a relic pops as its reveal comes through (each one's since is nil off its page).
	local isMarkComingThrough = derive(function(): boolean
		return eventSinceLit() ~= nil or relicSinceLit() ~= nil
	end)
	vide.effect(function()
		if not isMarkComingThrough() then return end
		vide.untrack(function()
			strikeMarkPop(Timing.MARK_JACKPOT)
		end)
	end)

	vide.effect(function()
		local isOpen = state.IsOpen()
		vide.untrack(function()
			if isOpen == isFloating then return end
			isFloating = isOpen
			if not isOpen then return end
			lastAt = UiClock.Now()
			UiClock.Wake(step)
		end)
	end)
	vide.cleanup(function()
		isFloating = false
	end)

	-- The art behind the enemy when it is not his rings, and its particles over the enemy: each inside the stage's
	-- face, so it is clipped to it.
	local look = Showcase.Looks.Index
	local at = function(): UDim2
		return UDim2.fromOffset(Layout.RINGS.X - Layout.EDGE, Layout.RINGS.Y - Layout.EDGE + lowered())
	end
	local showcase, showcaseFront = Showcase.Build({
		Look = look,
		Diameter = Layout.SHOWCASE,
		Floor = Layout.FLOOR.Y - Layout.RINGS.Y,
		FloorSize = Layout.FLOOR_SIZE,
		Accent = accent,
		Shown = function(): number
			return 1 - stageFade()
		end,
		-- A reveal, as the enemy starts coming through its silhouette, and a click.
		CheeredAt = function(): number
			local current = event()
			local found = relic()
			local revealed = if current
				then state.EventsRevealAt()[current.Id]
				elseif found then state.RelicsRevealAt()[found.Id]
				else state.RevealAt()[revealedId()]
			local litAt = if revealed then revealed + Parts.REVEAL_LIT else -math.huge
			return math.max(litAt, state.PokedAt())
		end,
		IsActive = state.IsOpen,
	}, { Position = at }, { Position = at })
	local function clipped(name: string, child: GuiObject?, zIndex: number): Frame?
		if not child then return nil end
		return create("Frame")({
			Name = name,
			Position = UDim2.fromOffset(Layout.EDGE, Layout.EDGE),
			Size = UDim2.new(1, -2 * Layout.EDGE, 1, -2 * Layout.EDGE),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = zIndex,
			child,
		})
	end

	local function circle(radius: number, edgeFade: number, fill: number): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(Layout.RINGS.X, Layout.RINGS.Y + lowered())
			end,
			Size = UDim2.fromOffset(2 * radius, 2 * radius),
			BackgroundColor3 = accent,
			BackgroundTransparency = fill,
			BorderSizePixel = 0,
			ZIndex = 2,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({ Color = accent, Thickness = 1.5, Transparency = edgeFade }),
			create("UIScale")({
				Scale = function()
					return Motion.Lerp(Timing.STAGE_FROM, 1, Motion.Decelerate(risen()))
				end,
			}),
		})
	end

	return Components.Card({
		Accent = function()
			return Parts.EdgeOf(accent())
		end,
		Glow = function()
			return accent():Lerp(Palette.White, flash())
		end,
		GlowTransparency = function()
			return 0.65 - 0.35 * flash()
		end,
		Tint = 0.4,
		Tall = true,
		Brackets = true,
		BracketLength = 22,
	}, {
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				Layout.STAGE.X + Layout.STAGE_SIZE.X / 2,
				Layout.STAGE.Y + (Layout.STAGE_SIZE.Y + lift() - shortened()) / 2
			)
		end,
		Size = function()
			return UDim2.fromOffset(Layout.STAGE_SIZE.X, Layout.STAGE_SIZE.Y + lift() - shortened())
		end,
		ZIndex = 3,
		create("UIScale")({ Scale = stageScale }),
		if look == "Rings" then circle(Layout.OUTER_RADIUS, 0.72, 1) else nil,
		if look == "Rings" then circle(Layout.INNER_RADIUS, 0.78, 0.94) else nil,
		clipped("Art", showcase, 2),
		-- Over the enemy (3), under the reveal's flash.
		clipped("ArtFront", showcaseFront, 4),
		create("ImageLabel")({
			Name = "Floor",
			-- His floor goes with his rings: every other look draws its own.
			Visible = look == "Rings",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(Layout.FLOOR.X, Layout.FLOOR.Y + lowered())
			end,
			Size = UDim2.fromOffset(Layout.FLOOR_SIZE.X, Layout.FLOOR_SIZE.Y),
			BackgroundTransparency = 1,
			Image = Icons.IMAGE,
			ImageRectOffset = Icons.FLOOR_OFFSET,
			ImageRectSize = Icons.FLOOR_SIZE,
			ImageColor3 = accent,
			ImageTransparency = Icons.FLOOR_TRANSPARENCY,
			ZIndex = 2,
		}),
		-- The ring a click sends across the floor.
		create("ImageLabel")({
			Name = "FloorRing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(Layout.FLOOR.X, Layout.FLOOR.Y + lowered())
			end,
			Size = UDim2.fromOffset(Layout.FLOOR_SIZE.X, Layout.FLOOR_SIZE.Y),
			BackgroundTransparency = 1,
			Image = Icons.IMAGE,
			ImageRectOffset = Icons.FLOOR_OFFSET,
			ImageRectSize = Icons.FLOOR_SIZE,
			ImageColor3 = accent,
			ImageTransparency = function()
				return Icons.FLOOR_TRANSPARENCY + (1 - Icons.FLOOR_TRANSPARENCY) * floorRing()
			end,
			Visible = function()
				return look == "Rings" and floorRing() < 1
			end,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					return 1 + Timing.FLOOR_RING_GROW * Motion.Out(floorRing())
				end,
			}),
		}),
		-- Its picture rendered (no ViewportFrame), clipped to the card's face.
		clipped(
			"EnemyRoom",
			Picture.Still(shownEnemy, {
				Burned = burned,
				Lit = lit,
				Transparency = pictureFade,
			}, {
				Name = "Enemy",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local drop = -Timing.DROP_FROM * (1 - Motion.Decelerate(risen()))
					return UDim2.fromOffset(
						Layout.ENEMY.X - Layout.EDGE,
						Layout.ENEMY.Y - Layout.EDGE + lowered() + math.round(drop + hop())
					)
				end,
				Size = UDim2.fromOffset(Layout.ENEMY_BOX, Layout.ENEMY_BOX),
				ZIndex = 3,
				create("UIScale")({
					Scale = function()
						return Motion.Lerp(Timing.GROW_FROM, 1, Motion.Decelerate(risen()))
					end,
				}),
			}),
			3
		),
		Revealed.Of(iconOf(potion), {
			Lit = function(): number
				return if isBrewed() then 1 else 0
			end,
			Transparency = pictureFade,
		}, {
			Name = "Bottle",
			Visible = function()
				return potion() ~= nil
			end,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local drop = -Timing.DROP_FROM * (1 - Motion.Decelerate(risen()))
				return UDim2.fromOffset(Layout.BOTTLE.X, Layout.BOTTLE.Y + lowered() + math.round(drop + hop()))
			end,
			Size = Components.PictureBox(Layout.BOTTLE_SIZE),
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					return Motion.Lerp(Timing.GROW_FROM, 1, Motion.Decelerate(risen()))
				end,
			}),
		}),
		-- The event's picture, clipped to the face: its models rendered (no ViewportFrame) filling the models' room, or its
		-- mark for one without them.
		clipped(
			"EventRoom",
			create("Frame")({
				Name = "EventRoom",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = function()
					return event() ~= nil
				end,
				Revealed.Of(iconOf(event), { Burned = eventBurned, Lit = eventLit, Transparency = pictureFade }, {
					Name = "Mark",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = markAt,
					Rotation = function()
						return Timing.TILT * math.sin(2 * math.pi * floatClock() / Timing.TILT_PERIOD) + markRattle()
					end,
					Size = function()
						local current = event()
						return if current and EventPicture.Has(current)
							then UDim2.fromOffset(Layout.EVENT_MODELS_SIZE, Layout.EVENT_MODELS_SIZE)
							else Components.PictureBox(Layout.EVENT_SIZE)
					end,
					ZIndex = 2,
					create("UIScale")({ Scale = markScale }),
				}),
			}),
			3
		),
		-- The relic's model rendered (TRelic.Icon), clipped to the face: it floats as a mark does.
		clipped(
			"RelicRoom",
			Revealed.Of(iconOf(relic), { Burned = relicBurned, Lit = relicLit, Transparency = pictureFade }, {
				Rotation = markRattle,
				Name = "Relic",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = markAt,
				Size = UDim2.fromOffset(Layout.RELIC_SIZE, Layout.RELIC_SIZE),
				ZIndex = 2,
				create("UIScale")({ Scale = markScale }),
			}),
			3
		),
		Label({
			Name = "Mystery",
			AnchorPoint = Vector2.new(0.5, 0.5),
			-- On a bottle's belly, which sits lower than a body's middle.
			Position = function()
				if potion() then
					return UDim2.fromOffset(Layout.BOTTLE.X, Layout.BOTTLE.Y + Layout.BOTTLE_BELLY + lowered())
				end
				if event() or relic() then return UDim2.fromOffset(Layout.EVENT.X, Layout.EVENT.Y + lowered()) end
				return UDim2.fromOffset(Layout.RINGS.X, Layout.RINGS.Y + lowered())
			end,
			Size = UDim2.fromOffset(Layout.MYSTERY_TEXT, Layout.MYSTERY_TEXT),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextSize = Layout.MYSTERY_TEXT,
			TextColor3 = Palette.Lavender,
			TextTransparency = function()
				if potion() then return 0.4 end
				if relic() then return 0.4 + 0.6 * relicBurned() end
				return 0.4 + 0.6 * (if event() then eventBurned() else burned())
			end,
			Visible = function()
				if potion() then return not isBrewed() end
				if event() then return eventBurned() < 1 end
				if relic() then return relicBurned() < 1 end
				return burned() < 1
			end,
			Text = "?",
			ZIndex = 4,
		}),
		create("Frame")({
			Name = "Prize",
			Position = UDim2.fromOffset(Layout.PRIZE.X, Layout.PRIZE.Y),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.PRIZE_SIZE),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Visible = isPrizeShown,
			PrizeParts.Row({
				Prizes = prizes,
				Size = Layout.PRIZE_SIZE,
				TextSize = Layout.PRIZE_TEXT,
				IsGain = true,
				Lit = prizeLit,
				ZIndex = 5,
			}, {
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
			}),
		}),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 6,
			Visible = function()
				return flash() > 0.01
			end,
			BackgroundTransparency = function()
				return 1 - 0.6 * flash()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		}),
		Parts.Burst(burst, Timing.BURST_REACH, accent, UDim.new(0, 4), {
			Size = UDim2.fromScale(1, 1),
			ZIndex = 6,
		}),
		-- Takes the hand over the whole stage: the press is a click or the start of a drag.
		create("TextButton")({
			Name = "Grab",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 7,
			InputBegan = grab,
		}),
	})
end

function Info.Build(state: Types.TIndexState, actions: Types.TIndexActions, elapsed: () -> number): Frame
	local drop = Parts.Drop(state, elapsed, PANEL_ORDER)
	local faded = Parts.Faded(state, elapsed, ScreenMotion.PanelDelay(PANEL_ORDER))
	local landed = Parts.Landed(state, elapsed, PANEL_ORDER)
	local stageShown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed(), Timing.STAGE_DELAY)
	end)
	local enemy = derive(function()
		return ENEMIES[state.Selected()]
	end)
	local known = Parts.Known(state, state.Selected)
	local lit = Parts.Lit(known)
	-- The words show the enemy once it starts coming through its silhouette.
	local isKnown = derive(function(): boolean
		return lit() > 0
	end)
	local threat = derive(function()
		return Parts.Threat(enemy())
	end)
	local kills = rolled(state, actions, function(): number
		return state.Kills()[state.Selected()] or 0
	end, Timing.ROWS.STATS, 1)
	local health = rolled(state, actions, function(): number
		return Parts.HealthOf(enemy())
	end, Timing.ROWS.STATS_LOW, 1)
	local isPotions = derive(function(): boolean
		return state.Category() == Parts.POTIONS
	end)
	local potion = derive(function()
		return if isPotions() then POTIONS[state.SelectedPotion()] else nil
	end)
	local potionLit = Parts.Lit(Parts.PotionKnown(state, state.SelectedPotion))
	-- As isKnown: shown once its card's reveal starts coming through.
	local isBrewed = derive(function(): boolean
		return potion() ~= nil and potionLit() > 0
	end)
	local isEvents = derive(function(): boolean
		return state.Category() == Parts.EVENTS
	end)
	local event = derive(function()
		return if isEvents() then EVENTS[state.SelectedEvent()] else nil
	end)
	local eventKnown = Parts.EventKnown(state, state.SelectedEvent)
	local eventLit = Parts.Lit(eventKnown)
	-- As isKnown: shown once its card's reveal starts coming through.
	local isMet = derive(function(): boolean
		return event() ~= nil and eventLit() > 0
	end)
	local met = rolled(state, actions, function(): number
		return state.EventsMet()[state.SelectedEvent()] or 0
	end, Timing.ROWS.STATS, 1)
	local completed = rolled(state, actions, function(): number
		return state.EventsCompleted()[state.SelectedEvent()] or 0
	end, Timing.ROWS.STATS, 1)
	local rarity = derive(function()
		local current = event()
		return if current then Parts.Rarity(current) else nil
	end)
	-- PAYS in Gems' look for one that pays chiefly Gems, and in Gold's until it is met: a gem would give it away.
	local paysGems = derive(function(): boolean
		local current = event()
		return current ~= nil and isMet() and current.Pays[1] == "Gems"
	end)
	local rarityShown = rolled(state, actions, function(): number
		local current = rarity()
		return if current and isMet() then current.Step else 0
	end, Timing.ROWS.STATS_LOW, 1)
	local isRelics = derive(function(): boolean
		return Parts.IsRelicPage(state.Category())
	end)
	local relic = derive(function()
		return if isRelics() then RELICS[state.SelectedRelic()] else nil
	end)
	local relicKnown = Parts.RelicKnown(state, state.SelectedRelic)
	local relicLit = Parts.Lit(relicKnown)
	-- As isKnown: shown once its card's reveal starts coming through.
	local isFound = derive(function(): boolean
		return relic() ~= nil and relicLit() > 0
	end)
	local relicFound = rolled(state, actions, function(): number
		return state.RelicsFound()[state.SelectedRelic()] or 0
	end, Timing.ROWS.STATS, 1)
	local relicRarity = derive(function()
		local current = relic()
		return if current then Parts.RelicRarity(current) else nil
	end)
	local nameColor = derive(function(): Color3
		local recipe = potion()
		if recipe then return if isBrewed() then Parts.PotionColor(recipe) else Parts.LOCKED end
		local current = event()
		if current then return if isMet() then current.Accent else Parts.LOCKED end
		local found = relicRarity()
		if found then return if isFound() then found.Accent else Parts.LOCKED end
		return if isKnown() then Parts.Threat(enemy()).Accent else Parts.LOCKED
	end)
	-- The passive the picked record stands for, on the PASSIVES page.
	local passive = derive(function(): TData.TUpgrade?
		local current = relic()
		return if current then (current :: any).Passive else nil
	end)
	local passiveMost = rolled(state, actions, function(): number
		local current = passive()
		return if current then current.MaxLevel else 0
	end, Timing.ROWS.STATS_LOW, 1)
	local relicRarityShown = rolled(state, actions, function(): number
		local current = relicRarity()
		return if current and isFound() then current.Step else 0
	end, Timing.ROWS.STATS_LOW, 1)
	local brewed = rolled(state, actions, function(): number
		local recipe = potion()
		local found = if recipe then state.Potions()[recipe.Id] else nil
		return if found then found.Brewed else 0
	end, Timing.ROWS.STATS, 1)

	-- The threat's step, run up from nothing as the enemy's numbers are.
	local threatShown = rolled(state, actions, function(): number
		return if isKnown() then threat().Step else 0
	end, Timing.ROWS.STATS_LOW, 1)
	local recipeChips = derive(function(): { TEffectChip }
		local recipe = potion()
		if not recipe then return {} end
		if not isBrewed() then return UNKNOWN_CHIPS end
		return effectChips(recipe)
	end)

	-- One of an enemy's stats as a row (StatParts.Meter), `index` down from the description.
	local function statRow(index: number, spec: { [string]: any }): Frame
		-- Every row above the threat's is a line row.
		local top = Layout.STATS_TOP + (index - 1) * (StatParts.Look.LINE_ROW_HEIGHT + Layout.ROW_GAP)
		return StatParts.Meter(spec, {
			Position = UDim2.fromOffset(Layout.STAGE.X, top),
			Size = UDim2.fromOffset(
				Layout.STATS_WIDTH,
				if spec.Cells then StatParts.Look.ROW_HEIGHT else StatParts.Look.LINE_ROW_HEIGHT
			),
		})
	end

	-- A recipe's BREWED row, then its effects as chips two to a row under EFFECTS.
	local chipWidth = (Layout.STATS_WIDTH - Layout.CHIP_GAP) / 2
	local effectsTop = Layout.STATS_TOP + StatParts.Look.LINE_ROW_HEIGHT + Layout.EFFECTS_GAP
	local chipsTop = effectsTop + Layout.EFFECTS_TITLE + Layout.EFFECT_GAP
	local function buildChips(): { Frame }
		local chips = table.create(MOST_EFFECTS)
		for index = 1, MOST_EFFECTS do
			local column = (index - 1) % 2
			local line = (index - 1) // 2
			local chip = function(): TEffectChip?
				return recipeChips()[index]
			end
			chips[index] = StatParts.Bonus({
				IsStacked = true,
				Icon = function()
					local current = chip()
					return if current then current.Icon else EIcons.Potion
				end,
				Amount = function()
					local current = chip()
					return if current then current.Amount else ""
				end,
				Words = function()
					local current = chip()
					return if current then current.Words else ""
				end,
				Accent = function()
					local current = chip()
					return if current and current.IsUnknown then Palette.Lavender else Palette.Green
				end,
			}, {
				Name = `Effect{index}`,
				Position = UDim2.fromOffset(
					Layout.STAGE.X + column * (chipWidth + Layout.CHIP_GAP),
					chipsTop + line * (StatParts.Look.STACKED_HEIGHT + Layout.EFFECT_GAP)
				),
				Size = UDim2.fromOffset(chipWidth, StatParts.Look.STACKED_HEIGHT),
				Visible = function()
					return chip() ~= nil
				end,
			})
		end

		return chips
	end

	-- Each tag word's width in design px (its plate's pads included; the "+" bare), measured by TextService off the
	-- thread, never off the drawn row: a tag is given its width, so its word stays in its middle, and the row's shrink
	-- is worked out from these. Read back off the row, the shrink moved what it read (every label's text size is
	-- rounded again under a new scale) and the tags grew and shrank for good.
	local tagWidths = source({} :: { [string]: number })
	local measuring: { [string]: boolean } = {}
	local function widthKey(entry: any): string
		return if entry.IsPlus then "+" else Translate.T(entry.Word)
	end
	-- The row's words not measured yet, in one task and one write: each write builds the row again.
	local function measureTags(words: { TTagWord })
		local asked: { [string]: number } = {}
		for _, entry: any in words do
			local word = widthKey(entry)
			if measuring[word] then continue end
			measuring[word] = true
			asked[word] = if entry.IsPlus then 0 else Layout.TAG_PAD
		end
		if next(asked) == nil then return end

		-- Deferred: asked from inside the tags' derive, a measure answered at once would write its source while vide
		-- is still running that derive.
		task.defer(function()
			local params = Instance.new("GetTextBoundsParams")
			params.Font = Font.Display
			params.Size = Layout.TAG_TEXT - TextSizeBoost()
			local measured = {}
			for word, pad in asked do
				params.Text = word
				local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
				if isMeasured then measured[word] = math.ceil(bounds.X) + 2 * pad end
			end
			-- Cloned after the measures, which yield: another row's may have been written meanwhile.
			local widths = table.clone(tagWidths())
			for word, width in measured do
				widths[word] = width
			end
			tagWidths(widths)
		end)
	end

	-- What the tags' row says.
	local tagWords = derive(function(): { TTagWord }
		local currentRelic = relic()
		if currentRelic then
			local isPassive = (currentRelic :: any).Passive ~= nil
			local words = if isPassive
				then { { Word = "PASSIVE", Color = Parts.CATEGORIES[Parts.PASSIVES].Accent, IsFilled = true } }
				else { { Word = "RELIC", Color = Parts.CATEGORIES[Parts.RELICS].Accent, IsFilled = true } }
			if isFound() and not isPassive then
				local look = Parts.RelicRarity(currentRelic)
				table.insert(words, { Word = look.Word, Color = look.Accent })
				if currentRelic.Slot == "Ammo" then table.insert(words, { Word = "AMMO", Color = look.Accent }) end
			end
			return words
		end
		local currentEvent = event()
		if currentEvent then
			local words = { { Word = "EVENT", Color = Parts.CATEGORIES[Parts.EVENTS].Accent, IsFilled = true } }
			if isMet() then
				for _, word in currentEvent.IndexTags do
					table.insert(words, { Word = word, Color = currentEvent.Accent })
				end
			end
			return words
		end
		local recipe = potion()
		if recipe then
			-- Its shards, one plus the other; hidden until it is brewed.
			local isShown = isBrewed()
			local words: { TTagWord } = {}
			for index, shardId in recipe.Shards do
				local shard = DataCore.Shards.ById[shardId]
				if index > 1 then table.insert(words, PLUS) end
				table.insert(words, {
					Word = if isShown then LabParts.ShardsWord(shard) else Parts.UNKNOWN,
					Color = if isShown then shard.Color else Palette.Lavender,
				})
			end
			return words
		end
		local current = enemy()
		local category = Parts.CATEGORIES[Parts.CategoryOf(current)]
		local words =
			{ { Word = if current.IsBoss then "BOSS" else "MONSTER", Color = category.Accent, IsFilled = true } }
		if isKnown() then
			for _, word in Parts.AttackWords(current) do
				table.insert(words, { Word = word, Color = Parts.Threat(current).Accent })
			end
			-- What its kills drop for the lab and the black market.
			local shard = PotionsCore.ShardOf(current)
			if shard then table.insert(words, { Word = LabParts.ShardsWord(shard), Color = shard.Color }) end
		end
		return words
	end)

	-- The tags, their widths and how they are laid (wrapTags): one answer, so the row is built once for each change and
	-- never from the words of one pick and the lines of another. One line until every word is measured.
	local tagRow = derive(function(): TTagRow
		local words, widths = tagWords(), tagWidths()
		local each = table.create(#words)
		for index, entry in words do
			-- Its key is the word in the player's language: read again in another.
			local width = widths[widthKey(entry)]
			if not width then
				return { Words = words, Widths = {}, Lines = table.create(#words, 1), Count = 1, Scale = 1 }
			end
			each[index] = width
		end
		local lines, count, scale = wrapTags(each)
		return { Words = words, Widths = each, Lines = lines, Count = count, Scale = scale }
	end)
	local tagsScale = derive(function(): number
		return tagRow().Scale
	end)
	-- What the tags' lines past the first take off the stage's foot.
	local shortened = Hand.Spring(function(): number
		return (tagRow().Count - 1) * (Layout.TAG_HEIGHT + Layout.TAG_LINE_GAP) * tagsScale()
	end, Timing.TAGS_PERIOD)

	-- A frame a line, rebuilt for each pick, as the subject becomes known and as its words are measured. The old lines
	-- are destroyed after vide has unparented them: it unparents a branch's instances after its cleanup, and a destroyed
	-- instance's Parent is locked.
	local tags = derive(function()
		local laid = tagRow()
		return vide.untrack(function()
			measureTags(laid.Words)
			local lines = table.create(laid.Count)
			for line = 1, laid.Count do
				lines[line] = create("Frame")({
					Name = `Line{line}`,
					LayoutOrder = line,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT),
					BackgroundTransparency = 1,
					ZIndex = 4,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, Layout.TAG_GAP),
					}),
				})
			end
			for index, entry: any in laid.Words do
				local line = lines[laid.Lines[index]]
				if entry.IsPlus then
					Label({
						Name = "Plus",
						LayoutOrder = index,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT),
						TextYAlignment = Enum.TextYAlignment.Center,
						TextSize = Layout.TAG_TEXT,
						TextColor3 = Palette.Lavender,
						Text = "+",
					}).Parent =
						line
					continue
				end
				tag(entry.Word, entry.Color, entry.IsFilled == true, index, laid.Widths[index]).Parent = line
			end
			vide.cleanup(function()
				for _, item in lines do
					task.defer(item.Destroy, item)
				end
			end)
			return lines
		end)
	end)

	-- A row's pieces (the one at `column` across it), laid on the panel as they stand, in a layer that drops in and
	-- fades (on the clock, UI.md 5o) from its place in the open's wave, and again from each pick without the open's lead.
	-- A title's row (`isTitle`: the tags and the name) slides in from the left instead (ScreenMotion.Title): titles
	-- never drop.
	local panelDelay = ScreenMotion.PanelDelay(PANEL_ORDER)
	local function row(name: string, order: number, content: { any }, column: number?, isTitle: boolean?): { Instance }
		local at = ScreenMotion.Deal(panelDelay, order, column)
		local step = ScreenMotion.Timing.DEAL_STAGGER * (order - 1 + (column or 1) - 1)
		local arrived = derive(function(): number
			local opened = ScreenMotion.Piece(state.IsOpen(), elapsed(), at)
			return math.min(opened, ScreenMotion.Piece(true, state.Now() - state.SelectedAt(), step))
		end)
		local shown = derive(function(): number
			if not state.IsOpen() then return 1 end
			local fade = ScreenMotion.Timing.FADE
			local opened = Motion.Out(Progress(elapsed(), at, fade))
			return math.min(opened, Motion.Out(Progress(state.Now() - state.SelectedAt(), step, fade)))
		end)

		local slide = derive(function(): number
			if not isTitle then return 0 end
			local opened = ScreenMotion.Title(state.IsOpen(), elapsed(), at)
			if not state.IsOpen() then return opened end
			return math.min(opened, ScreenMotion.Title(true, state.Now() - state.SelectedAt(), step))
		end)

		return Components.FadeGroup(name, shown, {
			Position = function()
				if isTitle then return UDim2.fromOffset(math.round(slide()), 0) end
				return UDim2.fromOffset(0, -math.round(ScreenMotion.Timing.PIECE_DROP * (1 - arrived())))
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		}, content)
	end

	local margin = Layout.MARGIN
	local size = function(): UDim2
		return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + lift())
	end

	-- The panel and what is written on it fade as one picture in a group with room for its shadow. The stage is not in
	-- it: it holds the enemy's picture and turns every frame, and a group redraws its whole canvas for every frame of
	-- that. It grows in on its own, through a group of its own only while the screen comes and goes.
	return create("Frame")({
		Name = "Info",
		AnchorPoint = Vector2.new(1, 0),
		Position = function()
			return UDim2.new(1, -Layout.PANEL_RIGHT, 0, Layout.PANEL_Y - lift() + math.round(drop()))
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
				Components.Sheen(landed, 6, Layout.SIZE.X / Layout.SIZE.Y),
				row("TagsRow", Timing.ROWS.TAGS, {
					create("Frame")({
						Name = "Tags",
						Position = function()
							return UDim2.fromOffset(Layout.TAGS.X, Layout.TAGS.Y + lift())
						end,
						Size = UDim2.fromOffset(Layout.NAME_SIZE.X, Layout.TAG_HEIGHT),
						BackgroundTransparency = 1,
						ZIndex = 4,
						-- From the foot up, so the last line keeps the one line's place.
						create("Frame")({
							Name = "Lines",
							AnchorPoint = Vector2.new(0, 1),
							Position = UDim2.fromScale(0, 1),
							AutomaticSize = Enum.AutomaticSize.XY,
							BackgroundTransparency = 1,
							ZIndex = 4,
							create("UIScale")({ Scale = tagsScale }),
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Vertical,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, Layout.TAG_LINE_GAP),
							}),
							tags,
						}),
					}),
				}, nil, true),
				row("NameRow", Timing.ROWS.NAME, {
					-- Lettered in what it is's colour (its threat, rarity or own), the locked grey while unknown; a long
					-- name shrinks to fit about its left middle.
					Lettered.Words({
						Name = "Name",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							return UDim2.fromOffset(Layout.NAME.X, Layout.NAME.Y + Layout.NAME_SIZE.Y / 2 + lift())
						end,
						Size = Layout.NAME_SIZE.Y,
						MaxWidth = Layout.NAME_SIZE.X,
						Color = nameColor,
						TextXAlignment = Enum.TextXAlignment.Left,
						ZIndex = 4,
						Text = function()
							local recipe = potion()
							if recipe then return if isBrewed() then string.upper(recipe.Name) else Parts.UNKNOWN end
							local current = event()
							if current then return if isMet() then string.upper(current.Name) else Parts.UNKNOWN end
							local found = relic()
							if found then return if isFound() then string.upper(found.Name) else Parts.UNKNOWN end
							return if isKnown() then string.upper(enemy().Name) else Parts.UNKNOWN
						end,
					}),
				}, nil, true),
				row("DescriptionRow", Timing.ROWS.DESCRIPTION, {
					Label({
						Name = "Description",
						Position = function()
							return UDim2.fromOffset(Layout.DESCRIPTION.X, Layout.DESCRIPTION.Y + lift())
						end,
						Size = UDim2.fromOffset(Layout.DESCRIPTION_SIZE.X, Layout.DESCRIPTION_SIZE.Y),
						FontFace = Font.DisplayBold,
						TextSize = Layout.DESCRIPTION_TEXT,
						TextWrapped = true,
						TextColor3 = Sentence.Color,
						-- A passive's and a relic's lines hold numbers: every line is translated here.
						AutoLocalize = false,
						Text = function()
							local recipe = potion()
							if recipe then
								return Translate.T(if isBrewed() then recipe.Description else UNKNOWN_RECIPE)
							end
							local current = event()
							if current then
								return Translate.T(if isMet() then current.Description else UNKNOWN_EVENT)
							end
							-- Its passive read off this record, never passive(): inside a page switch's batch that derive
							-- can still hold the last page's answer, and a passive's record handed to RelicsCore throws.
							local found = relic()
							local upgrade = if found then (found :: any).Passive :: TData.TUpgrade? else nil
							-- A passive's line as its Common card words it ("+25% damage").
							if upgrade then
								return if isFound()
									then UpgradesCore.Describe(upgrade, ERarities.Common, Translate.T)
									else Translate.T(UNKNOWN_PASSIVE)
							end
							-- A relic's line as one copy makes it.
							if found then
								return if isFound()
									then RelicsCore.Describe(found, 1, Translate.T)
									else Translate.T(UNKNOWN_RELIC)
							end
							return Translate.T(if isKnown() then enemy().Description else UNKNOWN_DESCRIPTION)
						end,
					}),
				}),
				-- An enemy's numbers, and in their place a recipe's: never both, never one page's left empty, and each built
				-- the first time its page is up. They keep
				-- their place as the panel grows over them, as the description does, and are laid from under it down.
				vide.show(
					Kept.InTurn(function()
						return not isPotions() and not isEvents() and not isRelics()
					end),
					function(): Frame
						return create("Frame")({
							Name = "EnemyStats",
							Position = function()
								return UDim2.fromOffset(0, lift())
							end,
							Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
							BackgroundTransparency = 1,
							Visible = function()
								return not isPotions() and not isEvents() and not isRelics()
							end,
							ZIndex = 4,
							row("Defeated", Timing.ROWS.STATS, {
								statRow(1, {
									Icon = EIcons.Skull,
									Caption = "DEFEATED",
									Value = function()
										return Components.Commas(if isKnown() then math.round(kills()) else 0)
									end,
								}),
							}),
							row("FoundIn", Timing.ROWS.STATS, {
								statRow(2, {
									Icon = EIcons.WaveFlag,
									Caption = "FOUND IN",
									Value = function()
										return Parts.MapsText(enemy())
									end,
								}),
							}),
							row("Health", Timing.ROWS.STATS_LOW, {
								statRow(3, {
									Icon = EIcons.Revive,
									Caption = "HEALTH",
									Value = function()
										return if isKnown()
											then Components.Commas(math.round(health()))
											else Parts.UNKNOWN
									end,
									Color = Palette.Pink,
								}),
							}),
							row("Threat", Timing.ROWS.STATS_LOW, {
								statRow(4, {
									Icon = EIcons.Warning,
									Caption = "THREAT",
									Value = function()
										return if isKnown() then threat().Word else Parts.UNKNOWN
									end,
									Color = function()
										return if isKnown() then threat().Accent else Palette.Lavender
									end,
									Accent = function()
										return threat().Accent
									end,
									Cells = Parts.THREAT_STEPS,
									Fill = function()
										return if isKnown() then threatShown() / Parts.THREAT_STEPS else 0
									end,
									Head = function()
										return math.clamp(
											math.abs((if isKnown() then threat().Step else 0) - threatShown()),
											0,
											1
										)
									end,
								}),
							}),
						})
					end
				),
				-- An event's: how many times it came and was completed, what it pays, and how rare it is on the rarities'
				-- bar, laid as an enemy's four rows.
				vide.show(Kept.InTurn(isEvents), function(): Frame
					return create("Frame")({
						Name = "EventStats",
						Position = function()
							return UDim2.fromOffset(0, lift())
						end,
						Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
						BackgroundTransparency = 1,
						Visible = isEvents,
						ZIndex = 4,
						row("Seen", Timing.ROWS.STATS, {
							statRow(1, {
								Icon = EIcons.Magnifier,
								Caption = "SEEN",
								Value = function()
									return `x{Components.Commas(if isMet() then math.round(met()) else 0)}`
								end,
							}),
						}),
						row("Completed", Timing.ROWS.STATS, {
							statRow(2, {
								Icon = EIcons.Trophy,
								Caption = "COMPLETED",
								Value = function()
									return `x{Components.Commas(if isMet() then math.round(completed()) else 0)}`
								end,
							}),
						}),
						row("Pays", Timing.ROWS.STATS_LOW, {
							statRow(3, {
								Icon = function()
									return if paysGems() then EIcons.Gem else EIcons.GoldCoin
								end,
								Caption = "PAYS",
								Value = function()
									local current = event()
									return if current and isMet() then Parts.PaysText(current) else Parts.UNKNOWN
								end,
								ValueWidth = Layout.STATS_WIDTH * StatParts.Look.NUMBERS_SHARE,
								Color = function()
									if not isMet() then return Palette.Lavender end
									return if paysGems() then Theme.Color.Gem else Palette.Gold
								end,
							}),
						}),
						row("Rarity", Timing.ROWS.STATS_LOW, {
							statRow(4, {
								Icon = EIcons.Star,
								Caption = "RARITY",
								Value = function()
									local current = rarity()
									return if current and isMet() then current.Word else Parts.UNKNOWN
								end,
								Color = function()
									local current = rarity()
									return if current and isMet() then current.Accent else Palette.Lavender
								end,
								Accent = function()
									local current = rarity()
									return if current then current.Accent else Palette.Lavender
								end,
								Cells = Parts.RARITY_STEPS,
								Fill = function()
									return if isMet() then rarityShown() / Parts.RARITY_STEPS else 0
								end,
								Head = function()
									local current = rarity()
									local goal = if current and isMet() then current.Step else 0
									return math.clamp(math.abs(goal - rarityShown()), 0, 1)
								end,
							}),
						}),
					})
				end),
				-- A relic's: how many times it was found, and how rare it is on the rarities' bar.
				vide.show(
					Kept.InTurn(function()
						return isRelics() and passive() == nil
					end),
					function(): Frame
						return create("Frame")({
							Name = "RelicStats",
							Position = function()
								return UDim2.fromOffset(0, lift())
							end,
							Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
							BackgroundTransparency = 1,
							Visible = function()
								return isRelics() and passive() == nil
							end,
							ZIndex = 4,
							row("Found", Timing.ROWS.STATS, {
								statRow(1, {
									Icon = EIcons.Magnifier,
									Caption = "FOUND",
									Value = function()
										return `x{Components.Commas(if isFound() then math.round(relicFound()) else 0)}`
									end,
								}),
							}),
							row("RelicRarity", Timing.ROWS.STATS_LOW, {
								statRow(2, {
									Icon = EIcons.Star,
									Caption = "RARITY",
									Value = function()
										local current = relicRarity()
										return if current and isFound() then current.Word else Parts.UNKNOWN
									end,
									Color = function()
										local current = relicRarity()
										return if current and isFound() then current.Accent else Palette.Lavender
									end,
									Accent = function()
										local current = relicRarity()
										return if current then current.Accent else Palette.Lavender
									end,
									Cells = Parts.RELIC_RARITY_STEPS,
									Fill = function()
										return if isFound() then relicRarityShown() / Parts.RELIC_RARITY_STEPS else 0
									end,
									Head = function()
										local current = relicRarity()
										local goal = if current and isFound() then current.Step else 0
										return math.clamp(math.abs(goal - relicRarityShown()), 0, 1)
									end,
								}),
							}),
						})
					end
				),
				-- A passive's: how many of its cards were taken, and the most a run takes.
				vide.show(
					Kept.InTurn(function()
						return passive() ~= nil
					end),
					function(): Frame
						return create("Frame")({
							Name = "PassiveStats",
							Position = function()
								return UDim2.fromOffset(0, lift())
							end,
							Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
							BackgroundTransparency = 1,
							Visible = function()
								return passive() ~= nil
							end,
							ZIndex = 4,
							row("Picked", Timing.ROWS.STATS, {
								statRow(1, {
									Icon = EIcons.Check,
									Caption = "PICKED",
									Value = function()
										return `x{Components.Commas(if isFound() then math.round(relicFound()) else 0)}`
									end,
								}),
							}),
							row("MostARun", Timing.ROWS.STATS_LOW, {
								statRow(2, {
									Icon = EIcons.UpArrow,
									Caption = "MOST A RUN",
									Value = function()
										return if isFound() then `x{math.round(passiveMost())}` else Parts.UNKNOWN
									end,
								}),
							}),
						})
					end
				),
				vide.show(Kept.InTurn(isPotions), function(): Frame
					return create("Frame")({
						Name = "PotionStats",
						Position = function()
							return UDim2.fromOffset(0, lift())
						end,
						Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
						BackgroundTransparency = 1,
						Visible = isPotions,
						ZIndex = 4,
						row("Brewed", Timing.ROWS.STATS, {
							statRow(1, {
								Icon = EIcons.Flask,
								Caption = "BREWED",
								Value = function()
									return `x{Components.Commas(if isBrewed() then math.round(brewed()) else 0)}`
								end,
							}),
						}),
						row("Effects", Timing.ROWS.STATS_LOW, {
							Label({
								Name = "EffectsTitle",
								Position = UDim2.fromOffset(Layout.STAGE.X, effectsTop),
								Size = UDim2.fromOffset(Layout.STATS_WIDTH, Layout.EFFECTS_TITLE),
								FontFace = Font.DisplayBold,
								TextSize = 20,
								TextYAlignment = Enum.TextYAlignment.Center,
								TextColor3 = Palette.Lavender,
								Text = "EFFECTS",
							}),
							buildChips(),
						}),
					})
				end),
			}),
		}),
		-- With the Chrome's margin, so the group does not clip the stage's glow and brackets as it fades.
		Components.FadeGroup("Stage", stageShown, {
			Position = UDim2.fromOffset(-margin, -margin),
			Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
			ZIndex = 3,
		}, {
			create("Frame")({
				Name = "Stage",
				Position = UDim2.fromOffset(margin, margin),
				Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
				BackgroundTransparency = 1,
				stage(state, actions, elapsed, {
					Enemy = enemy,
					Known = known,
					Event = event,
					EventKnown = eventKnown,
					Potion = potion,
					IsBrewed = isBrewed,
					Relic = relic,
					RelicKnown = relicKnown,
					Shortened = shortened,
				}),
			}),
		}),
	})
end

return Info
