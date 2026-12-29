--!nonstrict
-- The right of the results (UIMatt.md, Lobby Entering › Match Stats Container and Lobby Button), on his drawn rects at
-- 1080 with x from the screen's right edge: MATCH STATS over four cards (the Gems earned, the squad's kills, the wave
-- reached, the time survived, the first two with the player's best on the map at the right of their line), and LOBBY
-- under them. The tutorial's run has three of its own (the kills, the Gold, the time), with no best to beat.
--
-- The cards slide in from the right one after another, each number counting up and landing with a swell as a light
-- crosses its card; a new best is stamped on after its number lands. LOBBY drops in last and catches the light now and
-- then until it is pressed. With a gift waiting (Gift) the three stand in the first rows, the gift in the last, and the
-- button says GET IT.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Gift = require(script.Parent.Gift)
local Scrim = require(script.Parent.Scrim)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp

local Layout = table.freeze({
	-- The column's left, from the screen's right edge, and its width.
	LEFT = 439,
	WIDTH = 399,
	HEADER_Y = 216,
	-- MATCH STATS, a panel's title (Heading's Panel): its row's middle, and its rule as far under its top as every
	-- panel title's.
	TITLE_MIDDLE = 18,
	RULE_Y = 18 - Heading.Look.PANEL_TITLE / 2 + Heading.Look.PANEL_RULE_GAP,
	CARD_TOPS = { 278, 428, 578, 728 },
	CARD_HEIGHT = 132,
	-- The gift's card, under the three.
	GIFT_Y = 748,
	LABEL = Vector2.new(21, 22),
	LABEL_TEXT = 21,
	VALUE = Vector2.new(21, 44),
	VALUE_TEXT = 46,
	-- A card with no line under its number: how much lower its word and number stand, to sit in its middle.
	BARE_DROP = 10,
	SUB = Vector2.new(21, 100),
	SUB_TEXT = 20,
	-- A second figure on the line under the number, ending where the line's start is in from the left.
	SUB_RIGHT = 21,
	GLYPH = Vector2.new(345, 66),
	GLYPH_SIZE = 62,
	-- NEW BEST on the top edge, as wide as its word, its right end this far in from the card's: 14 px clear of the
	-- top-right bracket's leg (which reaches 14 in).
	BEST_RIGHT = 28,
	BEST_HEIGHT = 30,
	BEST_TEXT = 20,
	LOBBY_Y = 905,
	LOBBY_HEIGHT = 113,
	LOBBY_TEXT = 62,
	ARROW = 46,
	-- Room round a piece in its fading group for its glow, the LOBBY slab's (about 40 px) grown under the hand.
	MARGIN = 52,
	-- The soft shadow under the whole column, the stage showing through it: how far past the column it reaches on
	-- each side, its fade and how dark its middle is.
	SCRIM_REACH = Vector2.new(70, 60),
	SCRIM_FEATHER = 80,
	SCRIM_STRENGTH = 0.5,
})

local Timing = table.freeze({
	HEADER_DELAY = 0.36,
	CARDS_DELAY = 0.46,
	CARD_STAGGER = 0.1,
	GLYPH_DELAY = 0.12,
	GLYPH = 0.4,
	COUNT_DELAY = 0.18,
	COUNT = 0.9,
	PUNCH = 0.32,
	PUNCH_SCALE = 0.14,
	SHEEN = 0.7,
	BEST_DELAY = 0.1,
	BEST = 0.26,
	BEST_SCALE = 0.6,
	BEST_FLASH = 0.45,
	LOBBY_DELAY = 1.05,
	-- When it reads as settled, after its delay.
	LOBBY_LANDS = 0.22,
	ASK_EVERY = 3.4,
	ASK_SHEEN = 0.8,
})

-- His cards' accents (the orange is his "SQUAD KILLS").
local Colors = table.freeze({
	KILLS = Color3.fromRGB(255, 128, 38),
	WAVE = Color3.fromRGB(89, 191, 255),
})

-- One card: its accent, word, picture, the number it counts to and how that is written, its line under it, if any (and
-- a second figure at that line's right), and whether a new best is stamped on.
type TCard = {
	Name: string,
	Accent: Color3,
	Word: string,
	Picture: string,
	Value: (state: Types.TState) -> number,
	Format: (value: number) -> string,
	Sub: ((state: Types.TState) -> string)?,
	SubRight: ((state: Types.TState) -> string)?,
	IsNewBest: ((state: Types.TState) -> boolean)?,
}

local function clockText(seconds: number): string
	local whole = math.max(math.floor(seconds), 0)
	return `{whole // 60}:{string.format("%02d", whole % 60)}`
end

-- The best on the map with this run counted. A run saved before the profile kept this best (`before` nil) is its own
-- best, and no new one.
local function bestOf(value: number, before: number?): number
	return math.max(value, before or 0)
end

local function isNewBest(value: number, before: number?): boolean
	return before ~= nil and value > before
end

local CARDS: { TCard } = {
	{
		Name = "Gems",
		Accent = Palette.Pink,
		Word = "GEMS EARNED",
		Picture = EIcons.Gem,
		Value = function(state)
			local record = state.Record()
			return if record then record.Gems else 0
		end,
		Format = function(value)
			return `+{Components.Commas(value)}`
		end,
		Sub = function(state)
			return Translate.F("TOTAL: {gems}", { gems = Components.Commas(state.TotalGems()) })
		end,
		SubRight = function(state)
			local record = state.Record()
			return Translate.F("BEST: {best}", {
				best = Components.Commas(if record then bestOf(record.Gems, record.BestGemsBefore) else 0),
			})
		end,
		IsNewBest = function(state)
			local record = state.Record()
			return record ~= nil and isNewBest(record.Gems, record.BestGemsBefore)
		end,
	},
	{
		Name = "Kills",
		Accent = Colors.KILLS,
		Word = "SQUAD KILLS",
		Picture = EIcons.Skull,
		Value = function(state)
			local record = state.Record()
			return if record then record.SquadKills else 0
		end,
		Format = Components.Commas,
		Sub = function(state)
			local record = state.Record()
			return Translate.F("YOU: {kills}", { kills = Components.Commas(if record then record.Kills else 0) })
		end,
		SubRight = function(state)
			local record = state.Record()
			return Translate.F("BEST: {best}", {
				best = Components.Commas(if record then bestOf(record.Kills, record.BestKillsBefore) else 0),
			})
		end,
		-- Measured on the player's own kills, which the line under it shows beside the best.
		IsNewBest = function(state)
			local record = state.Record()
			return record ~= nil and isNewBest(record.Kills, record.BestKillsBefore)
		end,
	},
	{
		Name = "Wave",
		Accent = Colors.WAVE,
		Word = "WAVE REACHED",
		Picture = EIcons.WaveFlag,
		Value = function(state)
			local record = state.Record()
			return if record then record.Wave else 0
		end,
		Format = tostring,
		Sub = function(state)
			local record = state.Record()
			return Translate.F(
				"BEST: {best}",
				{ best = if record then math.max(record.Wave, record.BestWaveBefore) else 0 }
			)
		end,
		IsNewBest = function(state)
			local record = state.Record()
			return record ~= nil and record.Wave > record.BestWaveBefore
		end,
	},
	{
		Name = "Time",
		Accent = Palette.Gold,
		Word = "TIME SURVIVED",
		Picture = EIcons.Stopwatch,
		Value = function(state)
			local record = state.Record()
			return if record then record.Seconds else 0
		end,
		Format = clockText,
		Sub = function(state)
			local record = state.Record()
			return Translate.F("BEST: {best}", {
				best = clockText(if record then math.max(record.Seconds, record.BestSecondsBefore) else 0),
			})
		end,
		IsNewBest = function(state)
			local record = state.Record()
			return record ~= nil and record.Seconds > record.BestSecondsBefore
		end,
	},
}

-- The tutorial's (TMatchRecord.TutorialGold): what they did in it. It pays no Gems.
local TUTORIAL_CARDS: { TCard } = {
	{
		Name = "Kills",
		Accent = Colors.KILLS,
		Word = "KILLS",
		Picture = EIcons.Skull,
		Value = function(state)
			local record = state.Record()
			return if record then record.Kills else 0
		end,
		Format = Components.Commas,
	},
	{
		Name = "Gold",
		Accent = Palette.Gold,
		Word = "GOLD EARNED",
		Picture = EIcons.GoldCoin,
		Value = function(state)
			local record = state.Record()
			return if record then record.TutorialGold or 0 else 0
		end,
		Format = function(value)
			return `${Components.Commas(value)}`
		end,
	},
	{
		Name = "Time",
		Accent = Colors.WAVE,
		Word = "TIME",
		Picture = EIcons.Stopwatch,
		Value = function(state)
			local record = state.Record()
			return if record then record.Seconds else 0
		end,
		Format = clockText,
	},
}

-- With its waves counted (a record with one: TutorialCore.COUNTS_WAVES), the wave they got out after first.
local COUNTED_CARDS: { TCard } = {
	{
		Name = "Wave",
		Accent = Palette.Violet,
		Word = "WAVE REACHED",
		Picture = EIcons.WaveFlag,
		Value = function(state)
			local record = state.Record()
			return if record then record.Wave else 0
		end,
		Format = tostring,
	},
}
table.move(TUTORIAL_CARDS, 1, #TUTORIAL_CARDS, 2, COUNTED_CARDS)

local function isTutorial(state: Types.TState): boolean
	local record = state.Record()
	return record ~= nil and record.TutorialGold ~= nil
end

local Stats = {}

-- A piece of the column at `y`, `height` tall: it drops in and fades up from `delay`, as every screen's pieces do
-- (ScreenMotion), and leaves with the screen. A title (`isTitle`) only fades here: it slides in on its own.
local function dealt(
	state: Types.TState,
	clock: Types.TClock,
	name: string,
	y: number,
	height: number,
	delay: number,
	child: Instance,
	isTitle: boolean?
): CanvasGroup
	local margin = Layout.MARGIN
	return create("CanvasGroup")({
		Name = name,
		Position = function()
			local travel = if isTitle then 0 else ScreenMotion.Timing.PIECE_DROP
			local drop = travel * (1 - Motion.Decelerate(clock.Since(delay, ScreenMotion.Timing.IN)))
			return UDim2.new(1, -Layout.LEFT - margin, 0, y - margin - math.round(drop))
		end,
		Size = UDim2.fromOffset(Layout.WIDTH + 2 * margin, height + 2 * margin),
		BackgroundTransparency = 1,
		GroupTransparency = function()
			if not state.IsOpen() then return 1 - clock.Shown() end
			return 1 - ScreenMotion.Shown(true, clock.Elapsed(), delay)
		end,
		create("Frame")({
			Name = "Holder",
			Position = UDim2.fromOffset(margin, margin),
			Size = UDim2.fromOffset(Layout.WIDTH, height),
			BackgroundTransparency = 1,
			child,
		}),
	})
end

-- The column's title, as every title comes in (ScreenMotion.Title): it slides in from the left as its group fades it
-- up, and its rule draws out under it.
local function header(state: Types.TState, clock: Types.TClock): Frame
	local slide = function(): number
		return math.round(ScreenMotion.Title(state.IsOpen(), clock.Elapsed(), Timing.HEADER_DELAY))
	end

	return create("Frame")({
		Name = "Header",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Heading.Title("Panel", { Text = "MATCH STATS", Glyph = EIcons.Chart, Slide = slide }, {
			Position = UDim2.fromOffset(0, Layout.TITLE_MIDDLE),
		}),
		Heading.Rule({
			Width = Layout.WIDTH,
			Drawn = function()
				return ScreenMotion.Rule(state.IsOpen(), clock.Elapsed(), Timing.HEADER_DELAY)
			end,
		}, {
			Position = UDim2.fromOffset(0, Layout.RULE_Y),
		}),
	})
end

-- NEW BEST in the card's accent on its top edge, stamped on once its number has landed.
local function newBest(state: Types.TState, clock: Types.TClock, accent: Color3, at: number): Frame
	local stamped = function(): number
		return Motion.Decelerate(clock.Since(at, Timing.BEST))
	end
	local flash = function(): number
		if not state.IsOpen() then return 0 end
		local left = 1 - Progress(clock.Elapsed(), at + Timing.BEST * 0.5, Timing.BEST_FLASH)
		return left * left
	end

	return Components.Tag({
		Accent = accent,
		-- Ink on a light accent (the Gems' gold), white on the rest, as every strong tag.
		IsInk = accent.R * 0.3 + accent.G * 0.59 + accent.B * 0.11 > 0.6,
		Text = "NEW BEST",
		Height = Layout.BEST_HEIGHT,
		TextSize = Layout.BEST_TEXT,
		Flash = vide.derive(flash),
		Transparency = vide.derive(function(): number
			return 1 - Motion.Out(clock.Since(at, Timing.BEST * 0.6))
		end),
	}, {
		Name = "NewBest",
		-- By its right end, where it is placed: a word's width is the tag's.
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromOffset(Layout.WIDTH - Layout.BEST_RIGHT, 0),
		ZIndex = 6,
		create("UIScale")({
			Scale = function()
				return 1 + Timing.BEST_SCALE * (1 - stamped())
			end,
		}),
	})
end

local function card(state: Types.TState, clock: Types.TClock, spec: TCard, delay: number): Frame
	local countAt = delay + Timing.COUNT_DELAY
	local landsAt = countAt + Timing.COUNT
	local sub, subRight, isBest = spec.Sub, spec.SubRight, spec.IsNewBest
	local bare = if sub then 0 else Layout.BARE_DROP
	local counted = function(): number
		return Motion.Out(clock.Since(countAt, Timing.COUNT))
	end
	-- 1 as the number lands, falling to 0.
	local punch = function(): number
		if not state.IsOpen() then return 0 end
		local since = clock.Elapsed() - landsAt
		if since < 0 then return 0 end
		return math.clamp(1 - since / Timing.PUNCH, 0, 1)
	end

	return Components.Card({
		Accent = spec.Accent,
		Tint = 0.5,
		Edge = 2,
		Brackets = true,
		GlowTransparency = function()
			local lit = punch()
			return Lerp(0.7, 0.35, lit * lit)
		end,
	}, {
		Name = spec.Name,
		Size = UDim2.fromScale(1, 1),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.LABEL.X, Layout.LABEL.Y + bare + Layout.LABEL_TEXT / 2),
			Size = Layout.LABEL_TEXT,
			Color = spec.Accent,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = spec.Word,
			ZIndex = 4,
		}),
		Lettered.Words({
			Name = "Value",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.VALUE.X, Layout.VALUE.Y + bare + Layout.VALUE_TEXT / 2),
			Size = Layout.VALUE_TEXT,
			Color = spec.Accent,
			TextXAlignment = Enum.TextXAlignment.Left,
			IsVerbatim = true,
			ZIndex = 4,
			Text = function()
				return spec.Format(math.round(spec.Value(state) * counted()))
			end,
			create("UIScale")({
				Scale = function()
					local swell = punch()
					return 1 + Timing.PUNCH_SCALE * swell * swell
				end,
			}),
		}),
		-- Through F: a count in a sentence.
		if sub
			then Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.SUB.X, Layout.SUB.Y + Layout.SUB_TEXT / 2),
				Size = Layout.SUB_TEXT,
				Color = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Left,
				IsVerbatim = true,
				ZIndex = 4,
				Text = function()
					return sub(state)
				end,
			})
			else nil,
		if subRight
			then Lettered.Words({
				Name = "SubRight",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -Layout.SUB_RIGHT, 0, Layout.SUB.Y + Layout.SUB_TEXT / 2),
				Size = Layout.SUB_TEXT,
				Color = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Right,
				IsVerbatim = true,
				ZIndex = 4,
				Text = function()
					return subRight(state)
				end,
			})
			else nil,
		-- Lettered with the card's words, whole: a faded one let its outline through its face.
		Lettered.Picture({
			Picture = spec.Picture,
			Longest = Layout.GLYPH_SIZE,
			LetterSize = Layout.VALUE_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = spec.Accent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.GLYPH.X, Layout.GLYPH.Y),
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					return 0.5 + 0.5 * Motion.OutBack(clock.Since(delay + Timing.GLYPH_DELAY, Timing.GLYPH))
				end,
			}),
		}),
		create("Frame")({
			Name = "SheenWindow",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 5,
			Components.Sheen(function()
				return clock.Since(landsAt, Timing.SHEEN)
			end, 5),
		}),
		if isBest
			then vide.show(function()
				return isBest(state)
			end, function()
				return newBest(state, clock, spec.Accent, landsAt + Timing.BEST_DELAY)
			end)
			else nil,
	})
end

-- LOBBY: his big green slab with its arrow. It catches the light every ASK_EVERY once it is up.
local function lobbyButton(state: Types.TState, clock: Types.TClock, actions: Types.TActions): TextButton
	local isLive = function(): boolean
		return state.IsOpen()
	end
	local hand = Hand.React("Operate", isLive)
	local landsAt = Timing.LOBBY_DELAY + ScreenMotion.Timing.IN
	-- Pressed by the hand or by itself, it answers the same.
	vide.effect(function()
		if state.TakenAt() < math.huge then vide.untrack(hand.Commit) end
	end)

	return Components.Button({
		Name = "Lobby",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = isLive,
		Activated = function()
			if not isLive() then return end
			if Gift.IsLed(state) then
				actions.Take()
				return
			end
			hand.Commit()
			actions.Close()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Slab({
			Kind = "Go",
			Brackets = hand.Rise,
			GlowTransparency = function()
				return Lerp(0.5, 0.3, hand.Light())
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "Caption",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 22),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Lettered.Words({
					LayoutOrder = 1,
					Size = Layout.LOBBY_TEXT,
					Color = Components.SlabColor("Go"),
					Text = function(): string
						return if Gift.IsLed(state) then "GET IT" else "LOBBY"
					end,
					ZIndex = 4,
				}),
				Lettered.Picture({
					Picture = EIcons.Arrow,
					Longest = Layout.ARROW,
					LetterSize = Layout.LOBBY_TEXT,
					Color = Components.SlabColor("Go"),
					IsLetter = true,
					LayoutOrder = 2,
					ZIndex = 4,
				}),
			}),
			Hand.WashLayer(hand, 3, 4),
			Gift.Charge(state, 3),
			create("Frame")({
				Name = "SheenWindow",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 5,
				Components.Sheen(
					Hand.Sheen(hand, function(): number
						if not state.IsOpen() then return 1 end
						local since = clock.Elapsed() - landsAt
						if since < 0 then return 1 end
						return math.clamp((since % Timing.ASK_EVERY) / Timing.ASK_SHEEN, 0, 1)
					end),
					5
				),
			}),
		}),
	}) :: TextButton
end

-- The tutorial's as they stand over a gift, three at most: lists of their own, so the column is built again if one comes
-- late.
local LED_TUTORIAL_CARDS = table.clone(TUTORIAL_CARDS)
local LED_COUNTED_CARDS = table.move(COUNTED_CARDS, 1, 3, 1, {})

local function cardsOf(state: Types.TState): { TCard }
	if not isTutorial(state) then return CARDS end
	local record = state.Record()
	local isCounted = record ~= nil and record.Wave > 0
	if Gift.IsLed(state) then return if isCounted then LED_COUNTED_CARDS else LED_TUTORIAL_CARDS end
	return if isCounted then COUNTED_CARDS else TUTORIAL_CARDS
end

-- The column's sounds: each card coming in and its number landing, NEW BEST stamped on, LOBBY settling.
function Stats.Score(state: Types.TState, score: uiSounds.TScore)
	for index, spec in cardsOf(state) do
		local dealAt = Timing.CARDS_DELAY + (index - 1) * Timing.CARD_STAGGER
		local landsAt = dealAt + Timing.COUNT_DELAY + Timing.COUNT
		score.Add(dealAt, function()
			uiSounds.Play("Deal", -2)
		end)
		score.Add(landsAt, function()
			uiSounds.Play("CountLand", -2)
		end)
		if not spec.IsNewBest or not spec.IsNewBest(state) then continue end
		score.Add(landsAt + Timing.BEST_DELAY + Timing.BEST * 0.5, function()
			uiSounds.Play("Stamp")
		end)
	end
	if Gift.IsLed(state) then
		score.Add(function(): number
			return state.GiftAt() + Gift.FALL
		end, function()
			uiSounds.Play("Stamp")
		end)
		return
	end
	score.Add(Timing.LOBBY_DELAY + Timing.LOBBY_LANDS, function()
		uiSounds.Play("Deal")
	end)
end

-- The shadow, MATCH STATS and `specs`' cards. Fewer than the run's four stand down by LOBBY, their title over them, or up in
-- the first rows with the gift under them.
local function column(state: Types.TState, clock: Types.TClock, specs: { TCard }): Frame
	local isLed = specs == LED_TUTORIAL_CARDS or specs == LED_COUNTED_CARDS
	local first = if isLed then 0 else #Layout.CARD_TOPS - #specs
	local top = Layout.HEADER_Y + Layout.CARD_TOPS[first + 1] - Layout.CARD_TOPS[1]
	local cards = table.create(#specs)
	for index, spec in specs do
		local delay = Timing.CARDS_DELAY + (index - 1) * Timing.CARD_STAGGER
		cards[index] = dealt(
			state,
			clock,
			`{spec.Name}Card`,
			Layout.CARD_TOPS[first + index],
			Layout.CARD_HEIGHT,
			delay,
			card(state, clock, spec, delay)
		)
	end

	return create("Frame")({
		Name = "Column",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Scrim(
			Vector2.new(
				Layout.WIDTH + 2 * Layout.SCRIM_REACH.X,
				Layout.LOBBY_Y + Layout.LOBBY_HEIGHT - top + 2 * Layout.SCRIM_REACH.Y
			),
			Layout.SCRIM_FEATHER,
			Layout.SCRIM_STRENGTH,
			{
				Position = UDim2.new(1, -Layout.LEFT - Layout.SCRIM_REACH.X, 0, top - Layout.SCRIM_REACH.Y),
				ZIndex = 0,
				GroupTransparency = function()
					if not state.IsOpen() then return 1 - clock.Shown() end
					return 1 - ScreenMotion.Shown(true, clock.Elapsed(), Timing.HEADER_DELAY)
				end,
			}
		),
		dealt(state, clock, "Header", top, Layout.RULE_Y + 1, Timing.HEADER_DELAY, header(state, clock), true),
		cards,
		if isLed
			then vide.show(function()
				return state.GiftAt() < math.huge
			end, function()
				return Gift.Build(state, Layout.WIDTH, {
					Position = UDim2.new(1, -Layout.LEFT, 0, Layout.GIFT_Y),
					ZIndex = 3,
				})
			end)
			else nil,
	})
end

function Stats.Build(state: Types.TState, clock: Types.TClock, actions: Types.TActions): Frame
	return create("Frame")({
		Name = "Stats",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
		vide.switch(function()
			return cardsOf(state)
		end)({
			[CARDS] = function()
				return column(state, clock, CARDS)
			end,
			[TUTORIAL_CARDS] = function()
				return column(state, clock, TUTORIAL_CARDS)
			end,
			[COUNTED_CARDS] = function()
				return column(state, clock, COUNTED_CARDS)
			end,
			[LED_TUTORIAL_CARDS] = function()
				return column(state, clock, LED_TUTORIAL_CARDS)
			end,
			[LED_COUNTED_CARDS] = function()
				return column(state, clock, LED_COUNTED_CARDS)
			end,
		}),
		create("CanvasGroup")({
			Name = "LobbyGroup",
			-- Over the column's shadow, whichever column is up.
			ZIndex = 2,
			Position = function()
				local drop = ScreenMotion.Timing.PIECE_DROP
					* (1 - Motion.Decelerate(clock.Since(Timing.LOBBY_DELAY, ScreenMotion.Timing.IN)))
				return UDim2.new(1, -Layout.LEFT - Layout.MARGIN, 0, Layout.LOBBY_Y - Layout.MARGIN - math.round(drop))
			end,
			Size = UDim2.fromOffset(Layout.WIDTH + 2 * Layout.MARGIN, Layout.LOBBY_HEIGHT + 2 * Layout.MARGIN),
			BackgroundTransparency = 1,
			GroupTransparency = function()
				if not state.IsOpen() then return 1 - clock.Shown() end
				return 1 - ScreenMotion.Shown(true, clock.Elapsed(), Timing.LOBBY_DELAY)
			end,
			create("Frame")({
				Name = "Holder",
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.fromOffset(Layout.WIDTH, Layout.LOBBY_HEIGHT),
				BackgroundTransparency = 1,
				lobbyButton(state, clock, actions),
			}),
		}),
	})
end

return Stats
