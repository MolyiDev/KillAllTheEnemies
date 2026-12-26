--!nonstrict
-- The categories (his left panel): a card for each page with his glyph for it, its name and how many of it are
-- found, the brackets closed round the page on show, and COMPLETION with its bar under them. A count goes up as each
-- reveal lands, punched, and the bar slides on. A card says what its whole page gives until it is given (its
-- achievement's Gems), and wears "!" while something on it waits to be paid, as it is when the page comes up. Under the
-- bar stands what the whole index gives (IndexCore.WHOLE: its look, Gems and title), until it is given. While
-- anything waits on a page not on show, CLAIM ALL stands in COMPLETION's place: one press pays all of them, each struck
-- on its page's card.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Notice = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Notice)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local IndexCore = require(ReplicatedStorage.GlobalShared.Core.IndexCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

-- His drawn rects in px at 1080, from the panel's top left.
local Layout = table.freeze({
	PANEL = Vector2.new(40, 190),
	SIZE = Vector2.new(440, 850),
	MARGIN = 48,
	-- The panel's title and COMPLETION, a section of it (Heading): the title's top left, the count's right edge, the
	-- rule; COMPLETION's sits COMPLETION_Y lower, 23 under the last page card (CARD + 5 CARD_STEPs + CARD_SIZE), its bar
	-- 14 under its rule and the whole index's prize 10 under that: a phone's panel has nothing under SIZE to spare.
	TITLE = Vector2.new(24, 24),
	COUNT_RIGHT = 416,
	RULE = Vector2.new(24, 64),
	RULE_WIDTH = 392,
	COMPLETION_Y = 676,
	BAR = Vector2.new(24, 751),
	BAR_SIZE = Vector2.new(392, 14),
	-- The whole index's prize, laid out as a page card is: its look's picture, and beside it PRIZES and the look's name
	-- over the Gems and the title, each line by its middle.
	WHOLE = Vector2.new(24, 775),
	WHOLE_PICTURE = 54,
	WHOLE_WORDS = 70,
	WHOLE_NAME_Y = 14,
	WHOLE_NAME_TEXT = 24,
	WHOLE_ROW_Y = 41,
	WHOLE_ROW_TEXT = 20,
	WHOLE_GEM = 24,
	WHOLE_GAP = 14,
	WHOLE_WORD_GAP = 10,
	WHOLE_TITLE_GAP = 8,
	-- The page cards: the first one's top left, the step down, their size; inside one the glyph's tile, the name, the
	-- count and the NEW ribbon over the top right corner. Six pages fit over COMPLETION at 86 tall, 14 apart and 28 in
	-- from the panel's sides: a card's brackets reach 25 px out across and 13 down at a press.
	CARD = Vector2.new(28, 91),
	CARD_STEP = 100,
	CARD_SIZE = Vector2.new(384, 86),
	TILE = Vector2.new(14, 11),
	TILE_SIZE = 64,
	-- The picture's longer side, centred in the tile.
	TILE_PICTURE = 56,
	NAME = Vector2.new(97, 14),
	NAME_TEXT = 32,
	FOUND = Vector2.new(97, 52),
	FOUND_TEXT = 20,
	NEW_ALONG = 64,
	NEW_THICKNESS = 20,
	NEW_TEXT = 20,
	-- The whole page's Gems on FOUND's line at the card's right end, PRIZE over them on the name's: a bare number there
	-- read as a price.
	PRIZE_RIGHT = 368,
	PRIZE_WORD_GAP = 12,
	PRIZE_GEM = 24,
	PRIZE_TEXT = 20,
	-- "!" on the card's top left corner, a little inside it: clear of the panel's inner line (UI.md, "Notices").
	NOTICE = 30,
	NOTICE_AT = Vector2.new(5, 5),
	-- CLAIM ALL, in COMPLETION's place: as wide as the cards, 39 under the last.
	CLAIM = Vector2.new(28, 716),
	CLAIM_SIZE = Vector2.new(384, 88),
	CLAIM_TEXT = 34,
	CLAIM_GEM = 40,
	CLAIM_GAP = 12,
	CLAIM_WORDS = 210,
})

-- The categories' panel drops in second, after the grid (ScreenMotion).
local PANEL_ORDER = 2

local Timing = table.freeze({
	-- The page cards grow in down their column once their panel is coming (ScreenMotion.Deal: a column's wave).
	PANEL_DELAY = ScreenMotion.PanelDelay(PANEL_ORDER),
	-- A card's NEW slaps in this long after it starts growing in, as it lands.
	NEW_DELAY = 0.34,
	-- A count going up is punched this much; the bar slides to its new share and its fill flares.
	COUNT_PUNCH = 0.35,
	BAR_PERIOD = 0.6,
	BAR_DAMPING = 0.75,
	BAR_FLARE_GAP = 0.08,
	GLYPH_GROW = 0.12,
	-- CLAIM ALL comes and goes on this spring, COMPLETION fading under it; asked, it draws in; its light crosses it
	-- every CALL_EVERY seconds.
	CLAIM_PERIOD = 0.32,
	CLAIM_DAMPING = 0.72,
	CLAIM_WIND = 0.05,
	-- Each card a claim strikes knocks it this much.
	CLAIM_KICK = 0.05,
	-- A press moves it by its width, so it takes this share of a button's reach.
	CLAIM_REACH = 0.5,
	CALL_EVERY = 2.6,
	CROSS = 0.7,
	-- A page's card struck by a claim: its pop, its spring, and its flash and ring.
	STRIKE_POP = 0.1,
	STRIKE_PERIOD = 0.3,
	STRIKE_DAMPING = 0.5,
	STRIKE_FLASH = 0.45,
	STRIKE_RING = 0.6,
	STRIKE_REACH = 20,
})

-- The bar's track.
local TRACK = Color3.fromRGB(46, 38, 72)

-- What the whole index gives: its achievement's (AchievementsCore), the XP left to the achievements' own screen as it is
-- on the cards.
local WHOLE = AchievementsCore.ByName[IndexCore.WHOLE]
local WHOLE_GEMS = table.freeze({ PrizesCore.Gems(PrizesCore.AmountOf(WHOLE.Prizes, "Gems")) })
local WHOLE_LOOK = (function(): PrizesCore.TPrize
	for _, prize in WHOLE.Prizes do
		if prize.Kind == "Cosmetic" then return prize end
	end
	error(`Categories: {WHOLE.Name} gives no look`)
end)()
local WHOLE_TITLE = TitlesCore.ByName[WHOLE.GivesTitle or ""]

local Categories = {}

local function pageCard(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	category,
	elapsed: () -> number
): TextButton
	local key = category.Key
	local accent = category.Accent
	local hand = Hand.React("Take")
	local delay = ScreenMotion.Deal(Timing.PANEL_DELAY, key)
	local away = derive(function(): number
		return 1 - ScreenMotion.Arrived(state.IsOpen(), elapsed(), delay, ScreenMotion.Timing.DEAL)
	end)
	local found = derive(function(): number
		return Parts.FoundCount(state, category)
	end)
	local punch = Parts.Punched(found, Timing.COUNT_PUNCH)
	local hasNew = derive(function(): boolean
		local hidden, unread = state.Hidden(), state.Unread()
		for _, enemy in category.Enemies do
			if hidden[enemy.Id] or unread[enemy.Id] then return true end
		end
		local eventsHidden, eventsUnread = state.EventsHidden(), state.EventsUnread()
		for _, event in category.Events or {} do
			if eventsHidden[event.Id] or eventsUnread[event.Id] then return true end
		end
		for _, recipe in category.Potions or {} do
			if Parts.IsPotionNew(state, recipe.Id) then return true end
		end
		local relicsHidden, relicsUnread = state.RelicsHidden(), state.RelicsUnread()
		for _, relic in category.Relics or {} do
			if relicsHidden[relic.Id] or relicsUnread[relic.Id] then return true end
		end
		return false
	end)
	local top = Layout.CARD.Y + Layout.CARD_STEP * (key - 1)
	local function nameRoom(): number
		local word = TextFit.Width(Translate.T("PRIZE"), Layout.PRIZE_TEXT)
		return Layout.PRIZE_RIGHT - Layout.NAME.X - word - Layout.PRIZE_WORD_GAP
	end
	local isWaiting = derive(function(): boolean
		return state.Category() ~= key and (Parts.ReadyOf(state, key)) > 0
	end)
	local pageGems = derive(function(): number
		return if state.IsPaying() then Parts.PageGems(state, key) else 0
	end)
	local since = Parts.SinceStrike(state, key)
	local struck = Parts.Popped(since, Timing.STRIKE_POP, Timing.STRIKE_PERIOD, Timing.STRIKE_DAMPING)
	local flash = Parts.Fading(since, Timing.STRIKE_FLASH)

	return Components.Button({
		Name = category.Word,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.CARD.X + Layout.CARD_SIZE.X / 2, top + Layout.CARD_SIZE.Y / 2),
		Size = UDim2.fromOffset(Layout.CARD_SIZE.X, Layout.CARD_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Activated = function()
			hand.Commit()
			actions.PickCategory(key)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return (1 - away()) * (hand.Scale() + struck())
			end,
		}),
		vide.action(function(instance: Instance)
			actions.MarkGlyph(key, instance :: GuiObject)
		end),
		Parts.Burst(Parts.Over(since, Timing.STRIKE_RING, 1), Timing.STRIKE_REACH, Palette.Green, UDim.new(0, 6), {
			ZIndex = 7,
		}),
		Notice.Build({
			Kind = "New",
			Size = Layout.NOTICE,
			IsShown = function(): boolean
				return state.IsOpen() and isWaiting() and away() <= 0
			end,
		}, {
			Position = UDim2.fromOffset(Layout.NOTICE_AT.X, Layout.NOTICE_AT.Y),
			ZIndex = 8,
		}),
		Components.Card({
			Accent = Parts.EdgeOf(accent),
			Glow = function()
				return (if isWaiting() then Palette.Green else accent):Lerp(Palette.White, flash())
			end,
			GlowTransparency = function()
				local lift = if isWaiting() then 0.2 else 0
				return math.max(0.7 - 0.35 * math.max(hand.Light(), flash()) - lift, 0)
			end,
			Tint = 0.35,
			Brackets = hand.Rise,
			BracketLength = 20,
			BracketTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
			BracketsClosed = function()
				return state.Category() == key
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(hand.Glint, 3),
			create("Frame")({
				Name = "Tile",
				Position = UDim2.fromOffset(Layout.TILE.X, Layout.TILE.Y),
				Size = UDim2.fromOffset(Layout.TILE_SIZE, Layout.TILE_SIZE),
				BackgroundColor3 = Parts.STAT_FACE,
				BorderSizePixel = 0,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				Components.Border(2, { { Name = "Edge", Px = 1, Color = Parts.EdgeOf(accent) } }),
				-- Clips the picture inside the edge.
				create("Frame")({
					Name = "Face",
					Position = UDim2.fromOffset(1, 1),
					Size = UDim2.new(1, -2, 1, -2),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ClipsDescendants = true,
					create("UICorner")({ CornerRadius = UDim.new(0, 1) }),
					Lettered.Picture({
						Name = "Glyph",
						Picture = category.Picture,
						Longest = Layout.TILE_PICTURE,
						LetterSize = Layout.NAME_TEXT,
						Weight = Lettered.GLYPH_WEIGHT,
						Color = accent,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						create("UIScale")({
							Scale = function()
								return 1 + Timing.GLYPH_GROW * hand.Rise()
							end,
						}),
					}),
				}),
			}),
			Lettered.Words({
				Name = "Word",
				Position = UDim2.fromOffset(Layout.NAME.X, Layout.NAME.Y),
				Text = category.Word,
				Size = Layout.NAME_TEXT,
				MaxWidth = nameRoom,
				Color = accent,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
			Lettered.Words({
				Name = "Found",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.FOUND.X, Layout.FOUND.Y + Layout.FOUND_TEXT / 2),
				Text = function()
					return Translate.F("{found} / {total}  FOUND", { found = found(), total = Parts.Size(category) })
				end,
				Size = Layout.FOUND_TEXT,
				Color = accent,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + punch()
					end,
				}),
			}),
			Lettered.Words({
				Name = "PrizeWord",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromOffset(Layout.PRIZE_RIGHT, Layout.NAME.Y + Layout.NAME_TEXT / 2),
				Text = "PRIZE",
				Size = Layout.PRIZE_TEXT,
				Color = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 4,
				Visible = function()
					return pageGems() > 0
				end,
			}),
			create("Frame")({
				Name = "PagePrize",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromOffset(Layout.PRIZE_RIGHT, Layout.FOUND.Y + Layout.FOUND_TEXT / 2),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.PRIZE_GEM),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Visible = function()
					return pageGems() > 0
				end,
				PrizeParts.Row({
					Prizes = function()
						return { PrizesCore.Gems(pageGems()) }
					end,
					Size = Layout.PRIZE_GEM,
					TextSize = Layout.PRIZE_TEXT,
					IsGain = true,
					ZIndex = 4,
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
				ZIndex = 7,
				Visible = function()
					return flash() > 0.01
				end,
				BackgroundTransparency = function()
					return 1 - 0.7 * flash()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			}),
			Ribbon.Build({
				Corner = "TopRight",
				Text = "NEW",
				Color = Palette.Pink,
				-- What waits to be paid calls with its "!" instead, and the band would lie over the page's Gems.
				IsShown = function(): boolean
					return hasNew() and not isWaiting() and pageGems() == 0
				end,
				Along = Layout.NEW_ALONG,
				Thickness = Layout.NEW_THICKNESS,
				TextSize = Layout.NEW_TEXT,
				Delay = delay + Timing.NEW_DELAY,
				CallOrder = key - 1,
				ZIndex = 6,
			}),
		}),
	}) :: TextButton
end

-- The panel's title ("Panel") or COMPLETION ("Section"), its top `y` px below the first's, with its right-hand count
-- when it has one (`count`: its words, `punch` its pop). A title (ScreenMotion.Title): from `at` (seconds into the
-- open) it slides in from the left and fades, its rule drawing out. `share` (1 unless given) is how much of it is on
-- show.
local function header(
	state: Types.TIndexState,
	elapsed: () -> number,
	at: number,
	kind: string,
	glyph: number,
	word: string,
	count: (() -> string)?,
	punch: (() -> number)?,
	y: number,
	share: (() -> number)?
): { any }
	local function own(): number
		return if share then share() else 1
	end
	local shown = derive(function(): number
		if not state.IsOpen() then return own() end
		return ScreenMotion.Shown(true, elapsed(), at) * own()
	end)
	local ruled = derive(function(): number
		return ScreenMotion.Rule(state.IsOpen(), elapsed(), at) * own()
	end)
	local look = Heading.Look
	local size = if kind == "Panel" then look.PANEL_TITLE else look.SECTION_TITLE
	local middle = Layout.TITLE.Y + y + size / 2
	local ruleGap = if kind == "Panel" then look.PANEL_RULE_GAP else look.SECTION_RULE_GAP

	return {
		Components.FadeGroup(`{word}Title`, shown, {
			Position = function()
				return UDim2.fromOffset(math.round(ScreenMotion.Title(state.IsOpen(), elapsed(), at)), 0)
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		}, {
			Heading.Title(kind, { Glyph = glyph, Text = word }, {
				Position = UDim2.fromOffset(Layout.TITLE.X, middle),
			}),
			if count
				then Heading.Info({ Text = count }, {
					Name = "Count",
					Position = UDim2.fromOffset(Layout.COUNT_RIGHT, middle),
					-- A count going up punches it, from its right end.
					if punch
						then create("UIScale")({
							Scale = function()
								return 1 + punch()
							end,
						})
						else nil,
				})
				else nil,
		}),
		Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = ruled }, {
			Position = UDim2.fromOffset(Layout.RULE.X, Layout.TITLE.Y + y + ruleGap),
			ZIndex = 4,
		}),
	}
end

-- CLAIM ALL, over COMPLETION's place while anything waits on another page: the Gems it pays in all beside its words.
-- `shown` is how far it is in, `isLive` whether anything is left to claim.
local function claimAll(
	state: Types.TIndexState,
	actions: Types.TIndexActions,
	gems: () -> number,
	shown: () -> number,
	isLive: () -> boolean
): TextButton
	local hand = Hand.React("Operate", isLive)
	local size = Layout.CLAIM_SIZE
	local color = Components.SlabColor("Go")
	local wind = Hand.Spring(function(): number
		return if state.IsAskingAll() then 1 else 0
	end, 0.14)
	-- What is left to pay, down as each card of a claim strikes; the last number stays while the slab leaves.
	local last = 0
	local sum = derive(function(): number
		local now = gems()
		if now > 0 then last = now end
		return last
	end)
	local before = 0
	local kicked, kick = Hand.Kick(Timing.STRIKE_PERIOD, Timing.STRIKE_DAMPING)
	vide.effect(function()
		local left = state.Unstruck()
		vide.untrack(function()
			-- Not at the last: it leaves on that one.
			if left > 0 and left < before then kick(Timing.CLAIM_KICK) end
			before = left
		end)
	end)

	return Components.Button({
		Name = "ClaimAll",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.CLAIM.X + size.X / 2, Layout.CLAIM.Y + size.Y / 2),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Visible = function()
			return shown() > 0.02
		end,
		Interactable = isLive,
		Activated = function()
			hand.Commit()
			actions.ClaimAll()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local reach = 1 + (hand.Scale() - 1) * Timing.CLAIM_REACH
				return math.max(shown(), 0) * (reach + kicked()) * (1 - Timing.CLAIM_WIND * wind())
			end,
		}),
		Components.Slab({
			Kind = "Go",
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
			Brackets = hand.Rise,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(function(): number
				local glint = hand.Glint()
				if glint < 1 or not isLive() then return glint end
				return math.min((state.Pulse() % Timing.CALL_EVERY) / Timing.CROSS, 1)
			end, 3),
			create("Frame")({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.CLAIM_GEM),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, Layout.CLAIM_GAP),
				}),
				Lettered.Words({
					Text = "CLAIM ALL",
					Size = Layout.CLAIM_TEXT,
					MaxWidth = Layout.CLAIM_WORDS,
					Color = color,
					LayoutOrder = 1,
					ZIndex = 4,
				}),
				PrizeParts.Row({
					Prizes = function()
						return { PrizesCore.Gems(sum()) }
					end,
					Size = Layout.CLAIM_GEM,
					TextSize = Layout.CLAIM_TEXT,
					ZIndex = 4,
				}, {
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromScale(0, 1),
				}),
			}),
		}),
	}) :: TextButton
end

-- What finding everything gives, under COMPLETION's bar until it is given: `shown` is how far it is in.
local function wholePrize(
	state: Types.TIndexState,
	elapsed: () -> number,
	at: number,
	shown: () -> number
): { Instance }
	local words = Layout.BAR_SIZE.X - Layout.WHOLE_WORDS
	local wordRoom = derive(function(): number
		return TextFit.Width(Translate.T("PRIZES"), Layout.WHOLE_ROW_TEXT) + Layout.WHOLE_WORD_GAP
	end)
	return Components.FadeGroup("WholePrize", shown, {
		Position = function()
			return UDim2.fromOffset(math.round(ScreenMotion.Title(state.IsOpen(), elapsed(), at)), 0)
		end,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
	}, {
		create("Frame")({
			Name = "Prize",
			Position = UDim2.fromOffset(Layout.WHOLE.X, Layout.WHOLE.Y),
			Size = UDim2.fromOffset(Layout.BAR_SIZE.X, Layout.WHOLE_PICTURE),
			BackgroundTransparency = 1,
			ZIndex = 4,
			Visible = function()
				return not state.IsFinished(WHOLE.Name)
			end,
			Lettered.Picture({
				Name = "Look",
				Picture = PrizeParts.PictureOf(WHOLE_LOOK),
				Longest = Layout.WHOLE_PICTURE,
				LetterSize = Layout.WHOLE_NAME_TEXT,
				Weight = Lettered.GLYPH_WEIGHT,
				Color = Palette.Gold,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.WHOLE_PICTURE / 2, Layout.WHOLE_PICTURE / 2),
				ZIndex = 4,
			}),
			Lettered.Words({
				Name = "Word",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.WHOLE_WORDS, Layout.WHOLE_NAME_Y),
				Text = "PRIZES",
				Size = Layout.WHOLE_ROW_TEXT,
				Color = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
			Lettered.Words({
				Name = "LookName",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.fromOffset(Layout.WHOLE_WORDS + wordRoom(), Layout.WHOLE_NAME_Y)
				end,
				Text = PrizeParts.WordsOf(WHOLE_LOOK),
				IsVerbatim = true,
				Size = Layout.WHOLE_NAME_TEXT,
				MaxWidth = function()
					return words - wordRoom()
				end,
				Color = Palette.Gold,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
			create("Frame")({
				Name = "Rest",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.WHOLE_WORDS, Layout.WHOLE_ROW_Y),
				Size = UDim2.fromOffset(words, Layout.WHOLE_GEM),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, Layout.WHOLE_GAP),
				}),
				PrizeParts.Row({
					Prizes = function()
						return WHOLE_GEMS
					end,
					Size = Layout.WHOLE_GEM,
					TextSize = Layout.WHOLE_ROW_TEXT,
					IsGain = true,
					ZIndex = 4,
				}, {
					LayoutOrder = 1,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromScale(0, 1),
				}),
				create("Frame")({
					Name = "Title",
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromScale(0, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, Layout.WHOLE_TITLE_GAP),
					}),
					Lettered.Words({
						Name = "Word",
						LayoutOrder = 1,
						Text = "TITLE",
						Size = Layout.WHOLE_ROW_TEXT,
						Color = Palette.Lavender,
						ZIndex = 4,
					}),
					-- Still: nothing on this panel moves by itself.
					TitleText.Build({
						Title = WHOLE_TITLE,
						TextSize = Layout.WHOLE_NAME_TEXT,
						Clock = function(): number
							return 0
						end,
						IsAnimated = function(): boolean
							return false
						end,
						IsBare = true,
					}, {
						LayoutOrder = 2,
						ZIndex = 4,
					}),
				}),
			}),
		}),
	})
end

function Categories.Build(state: Types.TIndexState, actions: Types.TIndexActions, elapsed: () -> number): Frame
	local drop = Parts.Drop(state, elapsed, PANEL_ORDER)
	local faded = Parts.Faded(state, elapsed, ScreenMotion.PanelDelay(PANEL_ORDER))
	local shown = derive(function(): number
		return 1 - faded()
	end)
	local landed = Parts.Landed(state, elapsed, PANEL_ORDER)
	local barAt = ScreenMotion.Deal(Timing.PANEL_DELAY, #Parts.CATEGORIES + 2)
	local barIn = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), barAt)
	end)
	local total = derive(function(): number
		local count = 0
		for _, category in Parts.CATEGORIES do
			count += Parts.FoundCount(state, category)
		end
		return count
	end)
	local punch = Parts.Punched(total, Timing.COUNT_PUNCH)
	local share = Hand.Spring(function(): number
		return total() / math.max(Parts.TOTAL, 1)
	end, Timing.BAR_PERIOD, Timing.BAR_DAMPING)
	-- The fill flares while it is still sliding up to a new share, fully lit while it is BAR_FLARE_GAP short of it.
	local flare = derive(function(): number
		local behind = total() / math.max(Parts.TOTAL, 1) - share()
		return math.clamp(behind / Timing.BAR_FLARE_GAP, 0, 1)
	end)

	-- CLAIM ALL is up while anything waits on another page, and until the last page it pays has struck.
	local ready = derive(function(): number
		return Parts.ElsewhereGems(state) + state.Unstruck()
	end)
	local isLive = derive(function(): boolean
		return ready() > 0 and state.Unstruck() == 0 and not state.IsAskingAll()
	end)
	local claimShown = Hand.Spring(function(): number
		return if ready() > 0 and barIn() >= 1 then 1 else 0
	end, Timing.CLAIM_PERIOD, Timing.CLAIM_DAMPING)
	-- How far CLAIM ALL covers COMPLETION's place.
	local claimed = derive(function(): number
		return math.clamp(claimShown(), 0, 1)
	end)
	local completionShown = derive(function(): number
		return 1 - claimed()
	end)

	-- The prize's row in the wave, under the bar.
	local prizeAt = ScreenMotion.Deal(Timing.PANEL_DELAY, #Parts.CATEGORIES + 3)
	local prizeShown = derive(function(): number
		if not state.IsOpen() then return completionShown() end
		return ScreenMotion.Shown(true, elapsed(), prizeAt) * completionShown()
	end)

	-- Each on a turn of its own: all in the panel's frame held a phone 170 ms.
	local cards = {}
	for key, category in Parts.CATEGORIES do
		cards[key] = Kept.Part(function(): Instance
			return pageCard(state, actions, category, elapsed)
		end)
	end
	local margin = Layout.MARGIN
	-- Raised to just under the top bar, its bottom staying put: everything on it rides up with the top.
	local lift = panelTop.Lift(Layout.PANEL.Y)
	local size = function(): UDim2
		return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + lift())
	end

	-- The panel and what is written on it fade as one picture in a group with room for its shadow; the cards move
	-- under the hand and hold pictures, so they grow in on their own and fade through a group only while the screen
	-- comes and goes.
	return create("Frame")({
		Name = "Categories",
		Position = function()
			return UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y - lift() + math.round(drop()))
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
				header(
					state,
					elapsed,
					Timing.PANEL_DELAY + ScreenMotion.Timing.TITLE_DELAY,
					"Panel",
					EIcons.Skull,
					"CATEGORIES",
					nil,
					nil,
					0
				),
				header(
					state,
					elapsed,
					-- Its row in the wave, under the page cards.
					ScreenMotion.Deal(Timing.PANEL_DELAY, #Parts.CATEGORIES + 1),
					"Section",
					EIcons.Trophy,
					"COMPLETION",
					function(): string
						return `{total()} / {Parts.TOTAL}`
					end,
					punch,
					Layout.COMPLETION_Y,
					completionShown
				),
				create("Frame")({
					Name = "Bar",
					Position = UDim2.fromOffset(Layout.BAR.X, Layout.BAR.Y),
					-- It unrolls from its left on the row under COMPLETION, as every bar does on its row.
					Size = function()
						return UDim2.fromOffset(math.round(Layout.BAR_SIZE.X * barIn()), Layout.BAR_SIZE.Y)
					end,
					BackgroundColor3 = TRACK,
					BackgroundTransparency = claimed,
					BorderSizePixel = 0,
					ZIndex = 4,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
					create("Frame")({
						Name = "Fill",
						Size = function()
							return UDim2.fromScale(math.clamp(share(), 0, 1), 1)
						end,
						BackgroundColor3 = function()
							return Palette.Pink:Lerp(Palette.White, 0.6 * flare())
						end,
						BackgroundTransparency = claimed,
						BorderSizePixel = 0,
						Visible = function()
							return share() > 0.001
						end,
						ZIndex = 5,
						create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
					}),
				}),
				Kept.Part(function(): Instance
					return wholePrize(state, elapsed, prizeAt, prizeShown)
				end),
			}),
		}),
		-- With the Chrome's margin, so a group does not clip the cards' glow and brackets as they fade.
		Components.FadeGroup("Cards", shown, {
			Position = UDim2.fromOffset(-margin, -margin),
			Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
			ZIndex = 3,
		}, {
			create("Frame")({
				Name = "Cards",
				Position = UDim2.fromOffset(margin, margin),
				Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
				BackgroundTransparency = 1,
				cards,
				Kept.Part(function(): Instance
					return claimAll(state, actions, ready, claimShown, isLive)
				end),
			}),
		}),
	})
end

return Categories
