--!nonstrict
-- The categories (his left panel): a card for each page with his glyph for it, its name and how many of it are
-- found, the brackets closed round the page on show, and COMPLETION with its bar under them. His reward card is left
-- out: discovering everything earns nothing yet. A count goes up as each reveal lands, punched, and the bar slides on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

-- His drawn rects in px at 1080, from the panel's top left.
local Layout = table.freeze({
	PANEL = Vector2.new(40, 190),
	SIZE = Vector2.new(440, 850),
	MARGIN = 48,
	-- The panel's title and COMPLETION, a section of it (Heading): the title's top left, the count's right edge, the
	-- rule; COMPLETION's sits COMPLETION_Y lower, 19 under the last page card (CARD + 5 CARD_STEPs + CARD_SIZE), and its
	-- bar 86 under that.
	TITLE = Vector2.new(24, 24),
	COUNT_RIGHT = 416,
	RULE = Vector2.new(24, 64),
	RULE_WIDTH = 392,
	COMPLETION_Y = 706,
	BAR = Vector2.new(24, 792),
	BAR_SIZE = Vector2.new(392, 14),
	-- The page cards: the first one's top left, the step down, their size; inside one the glyph's tile, the name, the
	-- count and the NEW ribbon over the top right corner. Six pages fit over COMPLETION at 86 tall, 16 apart and 28 in
	-- from the panel's sides: a card's brackets reach 25 px out across and 13 down at a press.
	CARD = Vector2.new(28, 91),
	CARD_STEP = 102,
	CARD_SIZE = Vector2.new(384, 86),
	-- 5 out, opening 2 under the hand: cards 20 apart, and his 6 + 4 crossed the next card's.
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
})

-- The bar's track.
local TRACK = Color3.fromRGB(46, 38, 72)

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
				return (1 - away()) * hand.Scale()
			end,
		}),
		Components.Card({
			Accent = Parts.EdgeOf(accent),
			Glow = accent,
			GlowTransparency = function()
				return 0.7 - 0.35 * hand.Light()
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
			Ribbon.Build({
				Corner = "TopRight",
				Text = "NEW",
				Color = Palette.Pink,
				IsShown = hasNew,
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

-- The panel's title ("Panel") or COMPLETION ("Section"), its top `y` px below the first's, with its right-hand count when
-- it has one (`count`: its words, `punch` its pop). A title (ScreenMotion.Title): from `at` (seconds into the open) it
-- slides in from the left and fades, its rule drawing out.
local function header(
	state: Types.TIndexState,
	elapsed: () -> number,
	at: number,
	kind: string,
	glyph: number,
	word: string,
	count: (() -> string)?,
	punch: (() -> number)?,
	y: number
): { any }
	local shown = derive(function(): number
		if not state.IsOpen() then return 1 end
		return ScreenMotion.Shown(true, elapsed(), at)
	end)
	local ruled = derive(function(): number
		return ScreenMotion.Rule(state.IsOpen(), elapsed(), at)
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

	local cards = {}
	for key, category in Parts.CATEGORIES do
		cards[key] = pageCard(state, actions, category, elapsed)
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
					Layout.COMPLETION_Y
				),
				create("Frame")({
					Name = "Bar",
					Position = UDim2.fromOffset(Layout.BAR.X, Layout.BAR.Y),
					-- It unrolls from its left on the row under COMPLETION, as every bar does on its row.
					Size = function()
						return UDim2.fromOffset(math.round(Layout.BAR_SIZE.X * barIn()), Layout.BAR_SIZE.Y)
					end,
					BackgroundColor3 = TRACK,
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
						BorderSizePixel = 0,
						Visible = function()
							return share() > 0.001
						end,
						ZIndex = 5,
						create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
					}),
				}),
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
			}),
		}),
	})
end

return Categories
