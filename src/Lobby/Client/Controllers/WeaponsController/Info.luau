--!nonstrict
-- The info panel (his right panel): the picked gun's rarity, name, level as stars and three numbers, and what the next
-- step costs. Its big slab buys the gun or raises it; the bottom one equips it. TRY takes the gun to the shooting
-- range; SHOW wears it on the back, and reads HIDE on the gun worn.
--
-- One set of pieces for every state: a gun not owned prices its purchase where an owned one prices its next level,
-- and the slabs change colour and word rather than being swapped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local DetailParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DetailParts)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Types = require(script.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label
local COUNT = ScreenMotion.Timing.COUNT
local GUNS = DataCore.Guns.ById
local STARS = LevelStars.Count(LoadoutCore.MAX_LEVEL)
-- The next level in the upgrade's header, as rich text.
local NEXT_LEVEL = Palette.Green:ToHex()

-- His drawn rects in px at 1080, from the panel's top left.
local Layout = table.freeze({
	PANEL_RIGHT = 40,
	PANEL_Y = 190,
	-- 40 px wider than his 440: three stats a row whose number and next level's bonus read on a phone side by side.
	SIZE = Vector2.new(480, 850),
	MARGIN = 48,
	TAG = Vector2.new(24, 24),
	TAG_HEIGHT = 31,
	TAG_PAD = 22,
	TAG_GAP = 17,
	TAG_TEXT = 21,
	NAME = Vector2.new(24, 66),
	NAME_SIZE = Vector2.new(432, 56),
	STAR_X = 35,
	STAR_STEP = 32,
	STAR_Y = 144,
	STAR = 23,
	STAT_XS = { 24, 172, 320 },
	STAT_Y = 176,
	STAT_SIZE = Vector2.new(136, 87),
	STAT_LABEL = Vector2.new(12, 14),
	STAT_LABEL_TEXT = 20,
	-- The number and the next level's bonus beside it, both bottom-aligned; the row shrinks to fit the box ("54.5 +5.5"
	-- at words that read on a phone ran out of it), from its left.
	STAT_VALUE = Vector2.new(12, 38),
	STAT_VALUE_TEXT = 32,
	STAT_BONUS_DROP = 6,
	STAT_BONUS_TEXT = 24,
	STAT_ROW_GAP = 4,
	-- The upgrade's header (Heading's panel title): its row's left and middle, the level's right, the rule.
	HEADER_ROW = Vector2.new(24, 303),
	HEADER_RIGHT = 456,
	HEADER_RULE = Vector2.new(24, 328),
	RULE_WIDTH = 432,
	-- The cost block (every details panel's: DetailParts.Cost), its width.
	COST = Vector2.new(24, 346),
	COST_WIDTH = 432,
	ACTION = Vector2.new(23, 463),
	SLAB_SIZE = Vector2.new(434, 78),
	TRY = Vector2.new(24, 666),
	-- 3 px narrower each than his, 22 apart (his 16): under a press one's brackets reach 14 px out, and his crossed.
	SHOW = Vector2.new(251, 666),
	SMALL_SIZE = Vector2.new(205, 64),
	EQUIP = Vector2.new(23, 749),
	-- The trait tags: their side padding (narrower than the rarity's, so three fit a row) and gap, both ways.
	TRAIT_PAD = 14,
	TRAIT_GAP = 10,
})

local Timing = table.freeze({
	-- The third panel in: the list, the stage, then this.
	PANEL_DELAY = ScreenMotion.PanelDelay(3),
	-- What is on the panel is one wave of rows down it (ScreenMotion's details panel), each row's place in it here:
	-- each drops in and fades, a button grows. A pick replays the rows that change.
	ROWS = table.freeze({
		TAGS = 1,
		NAME = 2,
		STARS = 3,
		STATS = 4,
		HEADER = 5,
		COST = 6,
		ACTION = 7,
		TRAITS = 8,
		SMALL = 9,
		EQUIP = 10,
	}),
	-- A star lighting.
	STAR = 0.22,
	-- A press refused: the cost block shakes (Motion.Shake) and its numbers flash pink.
	JOLT = 7,
	JOLT_SECONDS = 0.16,
	REFUSED = 0.5,
	-- The equip slab turning green: its tick grows in.
	TICK_POP = 0.5,
})

-- His colours that are not in the Palette: the stat boxes. TRY's edge is every small button's (DetailParts).
local STAT_FACE = Color3.fromRGB(29, 25, 47)
local STAT_EDGE = Color3.fromRGB(54, 47, 73)
local STAR_OFF = Color3.fromRGB(61, 57, 76)
-- The panel is raised to just under the top bar, its bottom staying put: what is written on it rides up with the top,
-- and so does the button under the cost; TRY, SHOW and EQUIP keep their place.
local lift = panelTop.Lift(Layout.PANEL_Y)

-- What a gun's bullets do that its three numbers do not show, each an outlined tag as the index's attack tags are:
-- its word, and whether this gun has it.
local TRAITS = table.freeze({
	{
		Word = function(gun: TData.TGun): string
			return `{gun.Pellets} PELLETS`
		end,
		Has = function(gun: TData.TGun): boolean
			return gun.Pellets > 1
		end,
	},
	{
		Word = function(): string
			return "FANS OUT"
		end,
		Has = function(gun: TData.TGun): boolean
			return (gun.FanDeg or 0) > 0
		end,
	},
	{
		Word = function(gun: TData.TGun): string
			return `PIERCES {gun.Pierce}`
		end,
		Has = function(gun: TData.TGun): boolean
			return (gun.Pierce or 0) > 0
		end,
	},
	{
		Word = function(): string
			return "KNOCKBACK"
		end,
		Has = function(gun: TData.TGun): boolean
			return (gun.Knockback or 0) > 0
		end,
	},
	{
		Word = function(): string
			return "EXPLODES"
		end,
		Has = function(gun: TData.TGun): boolean
			return (gun.SplashRadius or 0) > 0
		end,
	},
})

local Info = {}

-- The panel's middle across the page's 1920.
Info.CENTER_X = 1920 - Layout.PANEL_RIGHT - Layout.SIZE.X / 2

-- The middle of star `star`, in his 1920 x 1080: Flight pours a level's Gems into it. The panel stands out past it by
-- the page's spread on a screen wider than 16:9, and so does the star.
function Info.StarAt(star: number): Vector2
	return Vector2.new(
		1920 + pageSpread.Spread() - Layout.PANEL_RIGHT - Layout.SIZE.X + Layout.STAR_X + Layout.STAR_STEP * (star - 1),
		Layout.PANEL_Y - lift() + Layout.STAR_Y
	)
end

-- A number as he prints a stat: whole past 100, else to one place, with no trailing ".0".
local function stat(value: number): string
	if value >= 100 then return tostring(math.round(value)) end
	local tenths = math.round(value * 10) / 10
	return if tenths == math.floor(tenths) then tostring(math.floor(tenths)) else string.format("%.1f", tenths)
end

-- A number that rolls to `target` whenever it changes, and up from 0 each time the screen opens, from `delay` into the
-- open (its row's start).
local function rolled(
	state: Types.TWeaponsState,
	actions: Types.TWeaponsActions,
	target: () -> number,
	delay: number
): () -> number
	local from, to, at = source(0), source(0), source(-math.huge)
	local lastOpen = -math.huge
	vide.effect(function()
		local value = target()
		local opened = state.ToggledAt()
		local isOpen = state.IsOpen()
		vide.untrack(function()
			local now = UiClock.Now()
			local current = Motion.Lerp(from(), to(), Motion.Out(Progress(now, at(), COUNT)))
			if isOpen and opened ~= lastOpen then
				lastOpen = opened
				from(0)
				at(opened + delay)
			else
				from(current)
				at(now)
			end
			to(value)
			actions.Stir(delay + COUNT)
		end)
	end)

	return derive(function(): number
		return Motion.Lerp(from(), to(), Motion.Out(Progress(state.Now(), at(), COUNT)))
	end)
end

-- One of his three stat boxes: its caption, its number and what the next level adds.
local function statBox(
	state: Types.TWeaponsState,
	actions: Types.TWeaponsActions,
	index: number,
	caption: string,
	value: () -> number,
	bonus: (() -> number?)?
): Frame
	local shown = rolled(state, actions, value, ScreenMotion.Deal(Timing.PANEL_DELAY, Timing.ROWS.STATS, index))
	local text = derive(function(): string
		return stat(shown())
	end)
	local bonusText = if bonus
		then derive(function(): string
			local amount = bonus()
			return if amount then `+{stat(amount)}` else ""
		end)
		else nil
	-- The row's room, and how far it is shrunk to fit it. Its natural width is read off an unshrunk copy drawn
	-- invisible beside it, never off the shrunk row: that one's width is not quite in proportion to the shrink
	-- (TextSizeController rounds its text to whole pixels) and reads stale while the shrink is written, so a fit
	-- measured from it asks for another without end ("Maximum event re-entrancy depth exceeded").
	local rowWidth = Layout.STAT_SIZE.X - 2 * Layout.STAT_VALUE.X
	local fit = source(1)
	local row: Frame? = nil
	local measure: Frame? = nil
	local function fitRow()
		local room, natural = row, measure
		if not room or not natural or natural.AbsoluteSize.X <= 0 then return end
		local wanted = math.min(1, room.AbsoluteSize.X / natural.AbsoluteSize.X)
		if math.abs(wanted - fit()) > 0.001 then fit(wanted) end
	end

	-- The number and the bonus beside it, bottom-aligned; `isMeasure` draws them invisible.
	local function rowContents(isMeasure: boolean): { any }
		local transparency = if isMeasure then 1 else 0
		return {
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Layout.STAT_ROW_GAP),
			}),
			Label({
				LayoutOrder = 1,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STAT_VALUE_TEXT),
				TextSize = Layout.STAT_VALUE_TEXT,
				TextTransparency = transparency,
				Text = text,
				ZIndex = 5,
			}),
			if bonusText
				then Label({
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.STAT_BONUS_TEXT + Layout.STAT_BONUS_DROP / 2),
					TextSize = Layout.STAT_BONUS_TEXT,
					TextColor3 = Palette.Green,
					TextTransparency = transparency,
					Text = bonusText,
					ZIndex = 5,
				})
				else nil,
		}
	end

	return create("Frame")({
		Name = caption,
		Position = UDim2.fromOffset(Layout.STAT_XS[index], Layout.STAT_Y),
		Size = UDim2.fromOffset(Layout.STAT_SIZE.X, Layout.STAT_SIZE.Y),
		BackgroundColor3 = STAT_FACE,
		BorderSizePixel = 0,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		Components.Border(2, { { Name = "Edge", Px = 1, Color = STAT_EDGE } }),
		Label({
			Position = UDim2.fromOffset(Layout.STAT_LABEL.X, Layout.STAT_LABEL.Y),
			Size = UDim2.fromOffset(Layout.STAT_SIZE.X - 20, Layout.STAT_LABEL_TEXT),
			FontFace = Font.DisplayBold,
			TextSize = Layout.STAT_LABEL_TEXT,
			TextColor3 = Palette.Lavender,
			Text = caption,
			ZIndex = 5,
		}),
		create("Frame")({
			Name = "Row",
			Position = UDim2.fromOffset(Layout.STAT_VALUE.X, Layout.STAT_VALUE.Y),
			Size = UDim2.fromOffset(rowWidth, Layout.STAT_VALUE_TEXT),
			BackgroundTransparency = 1,
			ZIndex = 5,
			vide.action(function(instance: Instance)
				row = instance :: Frame
				instance:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRow)
			end),
			create("Frame")({
				Name = "Measure",
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STAT_VALUE_TEXT),
				BackgroundTransparency = 1,
				ZIndex = 5,
				vide.action(function(instance: Instance)
					measure = instance :: Frame
					instance:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRow)
				end),
				rowContents(true),
			}),
			create("Frame")({
				Name = "Fit",
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STAT_VALUE_TEXT),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIScale")({ Scale = fit }),
				rowContents(false),
			}),
		}),
	})
end

-- His slab with a picture and a spaced-out word (every slab's: DetailParts.SlabWords), both changing with `look`
-- ({ Kind, Picture, Word }). `pop` swells the picture.
local function slab(
	look: () -> { Kind: string, Picture: string?, Word: string },
	hand: Hand.TReaction,
	pop: (() -> number)?,
	props: { [any]: any }
): TextButton
	return Components.Button({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.SLAB_SIZE.X, Layout.SLAB_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		hand.Events,
		Components.Slab({
			Kind = function()
				return look().Kind
			end,
			Marks = true,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({ Scale = hand.Scale }),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3),
			DetailParts.SlabWords(function(): string?
				return look().Picture
			end, function(): string
				return look().Word
			end, nil, pop),
		}),
		props,
	}) :: TextButton
end

-- One trait's tag, outlined in the gun's rarity colour and shown only on a gun that has it.
local function trait(order: number, gun: () -> TData.TGun, accent: () -> Color3): Frame
	local spec = TRAITS[order]
	return create("Frame")({
		Name = "Trait",
		LayoutOrder = order,
		Visible = function()
			return spec.Has(gun())
		end,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		create("UIStroke")({
			Color = accent,
			Thickness = 1.5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		create("UIPadding")({
			PaddingLeft = UDim.new(0, Layout.TRAIT_PAD),
			PaddingRight = UDim.new(0, Layout.TRAIT_PAD),
		}),
		Label({
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			TextYAlignment = Enum.TextYAlignment.Center,
			TextSize = Layout.TAG_TEXT,
			TextColor3 = accent,
			Text = function()
				return spec.Word(gun())
			end,
			ZIndex = 5,
		}),
	})
end

function Info.Build(state: Types.TWeaponsState, actions: Types.TWeaponsActions, elapsed: () -> number): Frame
	local drop = Parts.Drop(state, elapsed, Timing.PANEL_DELAY)
	local faded = Parts.Faded(state, elapsed, Timing.PANEL_DELAY)
	local panelLanded = Parts.Landed(state, elapsed, Timing.PANEL_DELAY)
	local gun = derive(function()
		return GUNS[state.Selected()]
	end)
	local rarity = derive(function()
		return Parts.RARITIES[gun().Rarity]
	end)
	-- The server's level, nil for a gun not owned. The screen shows a level once its Gems have landed, and prices the
	-- one a press buys now: past the levels still asked.
	local level = derive(function(): number?
		return state.Levels()[gun().Id]
	end)
	local paidAt = derive(function(): { [number]: number }?
		return state.UpgradeFlights()[gun().Id]
	end)
	local landed = derive(function(): number?
		local current = level()
		return if current then LevelStars.Landed(current, paidAt(), state.Now()) else nil
	end)
	local asked = derive(function(): number?
		local current = level()
		if not current then return nil end
		local id = gun().Id
		for _, ask in state.UpgradeAsks() do
			if ask.Gun == id then
				current += 1
			end
		end
		return current
	end)
	-- The Gems the levels still asked owe, which the profile has not taken yet.
	local owed = derive(function(): number
		local sum = 0
		for _, ask in state.UpgradeAsks() do
			sum += ask.Cost
		end
		return sum
	end)
	local cost = derive(function(): number?
		local current = asked()
		if not current then return gun().Price end
		return LoadoutCore.UpgradeCost(gun(), current)
	end)
	-- A purchase waits for every answer (its Sync is held while its Gems fly); a level only for a purchase's.
	local canPay = derive(function(): boolean
		local price = cost()
		if not price or state.Gems() - owed() < price then return false end
		-- BoughtAt is where a purchase's Gems land, in the future while they fly.
		if not level() then return state.Pending() == nil and owed() == 0 and state.Now() >= state.BoughtAt() end
		return state.Pending() ~= "Buy"
	end)
	-- Loadout.Sync names every tier's gun, a starter too. A gun is equipped as it is shown only in the look it is
	-- held in: with another look of it on show, EQUIP is the way to hold it in that one.
	local isEquipped = derive(function(): boolean
		local current = gun()
		return state.Equipped()[current.Tier] == current.Id and Parts.HeldLook(state, current.Id) == state.Look()
	end)
	local ownsLook = derive(function(): boolean
		return Parts.OwnsLook(state, gun().Id, state.Look())
	end)
	-- Row `order`'s way in, 0 to 1: its drop (decelerating) and its fade (on the clock, UI.md 5o), from its place in the
	-- open's wave, and again from a pick for a row that shows the gun (`isPicked`), without the open's lead.
	local function rowMotion(order: number, isPicked: boolean, column: number?): (() -> number, () -> number)
		local at = ScreenMotion.Deal(Timing.PANEL_DELAY, order, column)
		local step = ScreenMotion.Timing.DEAL_STAGGER * (order - 1 + (column or 1) - 1)
		local arrived = derive(function(): number
			local opened = ScreenMotion.Piece(state.IsOpen(), elapsed(), at)
			if not isPicked then return opened end
			return math.min(opened, ScreenMotion.Piece(true, state.Now() - state.SelectedAt(), step))
		end)
		local shown = derive(function(): number
			if not state.IsOpen() then return 1 end
			local opened = Motion.Out(Progress(elapsed(), at, ScreenMotion.Timing.FADE))
			if not isPicked then return opened end
			return math.min(
				opened,
				Motion.Out(Progress(state.Now() - state.SelectedAt(), step, ScreenMotion.Timing.FADE))
			)
		end)
		return arrived, shown
	end

	-- Row `order`'s pieces (or the one at `column` across it), laid on the panel as they stand, in a layer that drops
	-- in and fades as it arrives.
	local function row(name: string, order: number, isPicked: boolean, content: { any }, column: number?): { Instance }
		local arrived, shown = rowMotion(order, isPicked, column)
		return Components.FadeGroup(name, shown, {
			Position = function()
				return UDim2.fromOffset(0, -math.round(ScreenMotion.Timing.PIECE_DROP * (1 - arrived())))
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		}, content)
	end

	-- A title's row (the gun's tag and name, the UPGRADE header): every title slides in from the left and fades on its
	-- row's start (ScreenMotion.Title), never drops. `content` is handed how much of the row's rule is drawn.
	local function titleRow(
		name: string,
		order: number,
		isPicked: boolean,
		content: (ruled: () -> number) -> { any }
	): { Instance }
		local _, shown = rowMotion(order, isPicked)
		local at = ScreenMotion.Deal(Timing.PANEL_DELAY, order)
		local step = ScreenMotion.Timing.DEAL_STAGGER * (order - 1)
		local slide = derive(function(): number
			local opened = ScreenMotion.Title(state.IsOpen(), elapsed(), at)
			if not isPicked or not state.IsOpen() then return opened end
			return math.min(opened, ScreenMotion.Title(true, state.Now() - state.SelectedAt(), step))
		end)
		local ruled = derive(function(): number
			return ScreenMotion.Rule(state.IsOpen(), elapsed(), at)
		end)
		return Components.FadeGroup(name, shown, {
			Position = function()
				return UDim2.fromOffset(math.round(slide()), 0)
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		}, content(ruled))
	end
	local refused = derive(function(): number
		return Motion.Fade(state.Now(), state.RefusedAt(), Timing.REFUSED)
	end)
	local jolt = function(): number
		local at = state.RefusedAt()
		return Timing.JOLT * Motion.Shake(Progress(state.Now(), at, Timing.JOLT_SECONDS), at)
	end

	-- The stars: one a level bought, each lighting in turn from their row's start; the one a level's Gems land in is
	-- struck in. The first not lit is outlined.
	local starsAt = ScreenMotion.Deal(Timing.PANEL_DELAY, Timing.ROWS.STARS)
	local stars = table.create(STARS)
	for index = 1, STARS do
		local lit = derive(function(): number
			if index >= (landed() or 0) then return 0 end
			if not state.IsOpen() then return 1 end
			return Progress(elapsed(), starsAt + ScreenMotion.Timing.STAR_STEP * (index - 1), Timing.STAR)
		end)
		stars[index] = LevelStars.Star({
			Glyph = Layout.STAR,
			ZIndex = 4,
			Off = STAR_OFF,
			Now = state.Now,
			Lit = lit,
			IsOutlined = function(): boolean
				local shown = landed()
				return shown ~= nil and LevelStars.IsOutlined(index, shown, LoadoutCore.MAX_LEVEL)
			end,
			PaidAt = LevelStars.PaidAt(paidAt, index),
		}, {
			Name = `Star{index}`,
			Position = UDim2.fromOffset(Layout.STAR_X + Layout.STAR_STEP * (index - 1), Layout.STAR_Y),
			create("UIScale")({
				Scale = function()
					return 1 + 0.25 * Motion.Bump(lit())
				end,
			}),
		})
	end

	-- What the next level adds, nil when there is none to show.
	local function nextBonus(of: (gun: any, level: number) -> number): () -> number?
		return function(): number?
			local current = landed()
			if not current or current >= LoadoutCore.MAX_LEVEL then return nil end
			return of(gun(), current + 1) - of(gun(), current)
		end
	end

	local actionHand = Hand.React("Operate", canPay)
	local actionLook = derive(function()
		local current = level()
		if not current then return { Kind = if canPay() then "Gold" else "Off", Picture = EIcons.Gem, Word = "BUY" } end
		-- In the batch that makes a gun owned, `asked` can still be nil from before it was: this reruns as it updates.
		if (asked() or current) >= LoadoutCore.MAX_LEVEL then return { Kind = "Off", Word = "MAXED" } end
		return { Kind = if canPay() then "Gold" else "Off", Picture = EIcons.Rank, Word = "UPGRADE" }
	end)
	local equipHand = Hand.React("Operate", function()
		return level() ~= nil and ownsLook() and not isEquipped() and state.Pending() == nil
	end)
	local equipLook = derive(function()
		if not level() or not ownsLook() then return { Kind = "Off", Picture = EIcons.Lock, Word = "LOCKED" } end
		if isEquipped() then return { Kind = "Go", Picture = EIcons.Check, Word = "EQUIPPED" } end
		return { Kind = "Violet", Word = "EQUIP" }
	end)
	local tickPop, strikeTick = Hand.Kick(0.26, 0.58)
	vide.effect(function()
		state.EquippedAt()
		vide.untrack(function()
			if math.abs(UiClock.Now() - state.EquippedAt()) < 0.1 then strikeTick(Timing.TICK_POP) end
		end)
	end)

	local function small(word: string, at: Vector2, grow: UIScale, activate: (() -> ())?): TextButton
		local hand = Hand.React("Operate")
		return Components.Button({
			Name = word,
			grow,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(at.X + Layout.SMALL_SIZE.X / 2, at.Y + Layout.SMALL_SIZE.Y / 2),
			Size = UDim2.fromOffset(Layout.SMALL_SIZE.X, Layout.SMALL_SIZE.Y),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Activated = function()
				hand.Commit()
				if activate then activate() end
			end,
			hand.Events,
			Components.DarkPlate({
				Stroke = DetailParts.SMALL_EDGE,
				Brackets = hand.Rise,
			}, {
				Name = "Face",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				create("UIScale")({ Scale = hand.Scale }),
				Hand.WashLayer(hand, 3, 2),
				Components.Tracked(word, DetailParts.Look.SMALL_TEXT, DetailParts.Look.SLAB_TRACKING, Font.Display, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Color = Palette.Lavender,
					ZIndex = 4,
				}),
			}),
		}) :: TextButton
	end

	-- SHOW, or HIDE on the gun worn (every details panel's: DetailParts.Show). Only the gun the answer was for rolls:
	-- picking another gun just reads its word.
	local function showButton(at: Vector2, grow: UIScale): TextButton
		return DetailParts.Show({
			Size = Layout.SMALL_SIZE,
			IsWorn = function(): boolean
				return state.Shown() == gun().Id
			end,
			IsAnswered = function(): boolean
				return state.ShownFor() == state.Selected()
			end,
			AnsweredAt = state.ShownAt,
			Now = state.Now,
			IsLive = function(): boolean
				return level() ~= nil and state.Pending() == nil
			end,
			OnPress = actions.Show,
		}, {
			grow,
			Position = UDim2.fromOffset(at.X + Layout.SMALL_SIZE.X / 2, at.Y + Layout.SMALL_SIZE.Y / 2),
		})
	end

	-- A button growing onto its size on its row of the wave (`column` across a row of two).
	local function grown(order: number, column: number?): UIScale
		local at = ScreenMotion.Deal(Timing.PANEL_DELAY, order, column)
		return create("UIScale")({
			Scale = function()
				return ScreenMotion.Piece(state.IsOpen(), elapsed(), at)
			end,
		})
	end

	local accent = function(): Color3
		return rarity().Accent
	end
	local traitTags = table.create(#TRAITS)

	for order in TRAITS do
		traitTags[order] = trait(order, gun, accent)
	end

	local margin = Layout.MARGIN
	local size = function(): UDim2
		return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + lift())
	end

	-- The panel and what is written on it fade as one picture in a group with room for its shadow. The buttons are not
	-- in it: they move under the hand, and a group redraws its whole canvas for every frame of that. They grow in on
	-- their own instead, and go through a group only while the screen shuts.
	return create("Frame")({
		Name = "Info",
		AnchorPoint = Vector2.new(1, 0),
		Position = function()
			return UDim2.new(
				1,
				-Layout.PANEL_RIGHT + pageSpread.Spread(),
				0,
				Layout.PANEL_Y - lift() + math.round(drop())
			)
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
				Components.Sheen(panelLanded, 3, Layout.SIZE.X / Layout.SIZE.Y),
				titleRow("TagsRow", Timing.ROWS.TAGS, true, function()
					return {
						create("Frame")({
							Name = "Tags",
							Position = UDim2.fromOffset(Layout.TAG.X, Layout.TAG.Y),
							Size = UDim2.fromOffset(Layout.NAME_SIZE.X, Layout.TAG_HEIGHT),
							BackgroundTransparency = 1,
							ZIndex = 4,
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, Layout.TAG_GAP),
							}),
							create("Frame")({
								Name = "Rarity",
								LayoutOrder = 1,
								AutomaticSize = Enum.AutomaticSize.X,
								Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT),
								BackgroundColor3 = function()
									return rarity().Accent
								end,
								BorderSizePixel = 0,
								ZIndex = 4,
								create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
								create("UIPadding")({
									PaddingLeft = UDim.new(0, Layout.TAG_PAD),
									PaddingRight = UDim.new(0, Layout.TAG_PAD),
								}),
								Label({
									AutomaticSize = Enum.AutomaticSize.X,
									Size = UDim2.fromScale(0, 1),
									TextYAlignment = Enum.TextYAlignment.Center,
									TextSize = Layout.TAG_TEXT,
									TextColor3 = function()
										return if rarity().IsInk then Palette.Ink else Palette.White
									end,
									Text = function()
										return rarity().Text
									end,
									ZIndex = 5,
								}),
							}),
						}),
					}
				end),
				row("TraitsRow", Timing.ROWS.TRAITS, true, {
					create("Frame")({
						Name = "Traits",
						-- In the middle of the band between the big slab's bottom and TRY / SHOW, which drops away from it
						-- as the panel is raised: two rows stay clear of either's brackets under a press.
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							local top = Layout.ACTION.Y + Layout.SLAB_SIZE.Y
							return UDim2.fromOffset(Layout.TAG.X, math.round((top + Layout.TRY.Y + lift()) / 2))
						end,
						Size = UDim2.fromOffset(Layout.NAME_SIZE.X, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						ZIndex = 4,
						create("UIListLayout")({
							FillDirection = Enum.FillDirection.Horizontal,
							Wraps = true,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, Layout.TRAIT_GAP),
						}),
						traitTags,
					}),
				}),
				titleRow("NameRow", Timing.ROWS.NAME, true, function()
					return {
						Label({
							Name = "Name",
							Position = UDim2.fromOffset(Layout.NAME.X, Layout.NAME.Y),
							Size = UDim2.fromOffset(Layout.NAME_SIZE.X, Layout.NAME_SIZE.Y),
							TextScaled = true,
							TextYAlignment = Enum.TextYAlignment.Center,
							Text = function()
								return string.upper(gun().Name)
							end,
							create("UITextSizeConstraint")({ MaxTextSize = Layout.NAME_SIZE.Y }),
						}),
					}
				end),
				row("StarsRow", Timing.ROWS.STARS, true, { stars }),
				row("Stat1", Timing.ROWS.STATS, true, {
					statBox(state, actions, 1, "DMG / SEC", function()
						return LoadoutCore.DamagePerSecond(gun(), landed() or 1)
					end, nextBonus(LoadoutCore.DamagePerSecond)),
				}, 1),
				row("Stat2", Timing.ROWS.STATS, true, {
					statBox(state, actions, 2, "DAMAGE", function()
						return LoadoutCore.Damage(gun(), landed() or 1)
					end, nextBonus(LoadoutCore.Damage)),
				}, 2),
				row("Stat3", Timing.ROWS.STATS, true, {
					statBox(state, actions, 3, "FIRE RATE", function()
						return LoadoutCore.FireRate(gun())
					end),
				}, 3),
				titleRow("HeaderRow", Timing.ROWS.HEADER, false, function(ruled)
					return {
						Heading.Title("Panel", {
							Glyph = EIcons.Rank,
							Text = function()
								return if level() then "UPGRADE" else "UNLOCK"
							end,
						}, {
							Name = "Header",
							Position = UDim2.fromOffset(Layout.HEADER_ROW.X, Layout.HEADER_ROW.Y),
						}),
						Heading.Info({
							-- The level the upgrade reaches in green, the colour of what it adds above.
							RichText = true,
							Text = function()
								local current = asked()
								if not current then return "LOCKED" end
								if current >= LoadoutCore.MAX_LEVEL then return `LV {current} MAX` end
								return `LV {current} <font color="#{NEXT_LEVEL}">→ {current + 1}</font>`
							end,
						}, {
							Name = "Level",
							Position = UDim2.fromOffset(Layout.HEADER_RIGHT, Layout.HEADER_ROW.Y),
						}),
						Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = ruled }, {
							Position = UDim2.fromOffset(Layout.HEADER_RULE.X, Layout.HEADER_RULE.Y),
							ZIndex = 4,
						}),
					}
				end),
				row("CostRow", Timing.ROWS.COST, false, {
					DetailParts.Cost({
						Width = Layout.COST_WIDTH,
						Cost = cost,
						Gems = state.Gems,
						Maxed = function(): string
							return `LEVEL {LoadoutCore.MAX_LEVEL} OF {LoadoutCore.MAX_LEVEL}`
						end,
						Refused = refused,
					}, {
						Position = function()
							return UDim2.fromOffset(Layout.COST.X + math.round(jolt()), Layout.COST.Y)
						end,
					}),
				}),
			}),
		}),
		-- His rect, so the bottom buttons keep their place as the panel grows over them.
		Components.FadeGroup("Buttons", Parts.Leaving(state, elapsed), {
			Position = function()
				return UDim2.fromOffset(-margin, lift() - margin)
			end,
			Size = UDim2.fromOffset(Layout.SIZE.X + 2 * margin, Layout.SIZE.Y + 2 * margin),
			ZIndex = 2,
		}, {
			create("Frame")({
				Name = "Buttons",
				Position = UDim2.fromOffset(margin, margin),
				Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
				BackgroundTransparency = 1,
				slab(actionLook, actionHand, nil, {
					Name = "Action",
					grown(Timing.ROWS.ACTION),
					-- Under the cost it pays, so it rides up with what is written on the panel.
					Position = function()
						return UDim2.fromOffset(
							Layout.ACTION.X + Layout.SLAB_SIZE.X / 2,
							Layout.ACTION.Y + Layout.SLAB_SIZE.Y / 2 - lift()
						)
					end,
					Activated = function()
						actionHand.Commit()
						if level() then
							actions.Upgrade()
						else
							actions.Buy()
						end
					end,
				}),
				small("TRY", Layout.TRY, grown(Timing.ROWS.SMALL, 1), actions.Try),
				showButton(Layout.SHOW, grown(Timing.ROWS.SMALL, 2)),
				slab(equipLook, equipHand, tickPop, {
					Name = "Equip",
					grown(Timing.ROWS.EQUIP),
					Position = UDim2.fromOffset(
						Layout.EQUIP.X + Layout.SLAB_SIZE.X / 2,
						Layout.EQUIP.Y + Layout.SLAB_SIZE.Y / 2
					),
					Activated = function()
						equipHand.Commit()
						actions.Equip()
					end,
				}),
			}),
		}),
	})
end

return Info
