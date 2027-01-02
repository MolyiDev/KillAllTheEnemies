--!nonstrict
-- Every screen's tab bar, one look and one gesture wherever tabs pick what a screen shows (the daily screen's DAILY |
-- SPIN, the orders' DAILY | WEEKLY, the Mutation Lab's BREW | POTIONS, the shop's sections, the classes page's
-- CLASSES | EQUIPMENT): his dark plates with a glyph and a word, his pink slab gliding under the one on show, and on a
-- panel's header the page's words at the right and the rule under it all. The daily screen's header is the model
-- (the user, 2026-11-30: the screens' bars differed in size, padding and gesture, and the daily one's was the better).
--
-- In: the tabs drop onto the top edge and grow, one after another; the words are the header's title (ScreenMotion.Title)
-- and the rule draws out behind them. A pick: the slab glides to the tab, the tab's glyph hops or turns, the light
-- crosses the slab, the words change places (the going ones on out to the right, the coming ones in from the left),
-- and a light runs down the rule. A tab off show whose page has something waiting calls as the button that opened the
-- screen does (Notice): the "!" on its corner, its glow lit, the light crossing it.
--
-- Placed in a parent laid out on his 1920 x 1080, from `Origin`, the header's top left (a panel's top left), over
-- `Width`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Heading = require(script.Parent.Heading)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Notice = require(script.Parent.Notice)
local ScreenMotion = require(script.Parent.ScreenMotion)
local Theme = require(script.Parent.Theme)
local TextSizeBoost = require(script.Parent.TextSizeBoost)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Shared = ScreenMotion.Timing

local TabBar = {}

-- From the header's top left, in px at 1080 (the daily screen's, off his Daily Spins). Tabs stand TAB_SPACE apart: a
-- tab's brackets stand up to 17 px out at a press and the picked one's outline 8; at 25 the two all but touched, and
-- 40 read as too far apart (the user, 2026-11-30). 56 tall, so the bottom ones stay 2 px over the rule (RULE_Y) at a press. A bar whose longest
-- word leaves less than TAB_PAD each side widens all its tabs alike (the shop's GAMEPASSES ran into its stroke).
local Layout = table.freeze({
	TAB_SIZE = Vector2.new(186, 56),
	TAB_SPACE = 32,
	TAB_PAD = 22,
	TAB_X = 45,
	TAB_Y = 26,
	TAB_BRACKET_LENGTH = 14,
	TAB_TEXT = 22,
	TAB_GLYPH = 26,
	TAB_GAP = 12,
	-- The Notice's side (a card's, ItemCard.BADGE) and its middle off the tab's top right corner: under it, as a panel's
	-- inner line runs 10 px in from its edge and a chip on the corner itself stood across it (6 px clear at rest, 3
	-- under the hand), and a little out, clear of the longest word.
	NOTICE = 30,
	NOTICE_AT = Vector2.new(2, 5),
	-- The page's words end where the rule does.
	INFO_INSET = 31,
	INFO_Y = 38,
	INFO_TEXT = Heading.Look.INFO,
	RULE_X = 31,
	RULE_Y = 96,
})
TabBar.Layout = Layout
-- Where what the tabs pick starts under a panel's header, from the panel's top.
TabBar.CONTENT_TOP = 110

local Timing = table.freeze({
	-- The slab glides on a spring that carries a little past the tab (a movement, never an appearance).
	PICK_PERIOD = 0.3,
	PICK_DAMPING = 0.72,
	-- The words going slide out over this, and the ones coming start once they are gone: both stand in one place.
	INFO_OUT = 0.18,
	SWEEP = 0.55,
	GLINT = 0.5,
	-- The picked tab's glyph: a hop, or one turn.
	HOP = 8,
	HOP_PERIOD = 0.32,
	HOP_DAMPING = 0.45,
	TURN_PERIOD = 0.9,
	TURN_DAMPING = 0.85,
	-- A tab whose page has something waiting, off show: its glow lit this much, and every CALL_EVERY (the first
	-- CALL_FIRST after it comes to wait) the light crosses it over CALL, each tab CALL_STAGGER after the one before.
	CALL = 0.7,
	CALL_GLOW = 0.3,
	CALL_EVERY = 2.6,
	CALL_FIRST = 1.2,
	CALL_STAGGER = 0.12,
	REFUSE = 0.42,
	REFUSE_SHAKE = 8,
	-- Something landing in a tab punches its glyph this much, easing back over LANDED.
	LANDED = 0.35,
	LANDED_PUNCH = 0.45,
})
-- A pick's gesture, for a row of picks that is not a tab bar but must answer a pick alike (the weapons screen's tiers):
-- the light crossing the picked one over GLINT, its picture hopping HOP px.
TabBar.Gesture = table.freeze({
	GLINT = Timing.GLINT,
	HOP = Timing.HOP,
	HOP_PERIOD = Timing.HOP_PERIOD,
	HOP_DAMPING = Timing.HOP_DAMPING,
})
-- How long a pick moves, for the owner's clock.
TabBar.PICK_SECONDS = math.max(Timing.SWEEP, Timing.TURN_PERIOD)

export type TTab = {
	Word: string,
	Glyph: number,
	-- What the glyph does as its tab is picked: "Hop" (the default) or "Turn".
	Gesture: string?,
}

export type TSpec = {
	Tabs: { TTab },
	-- Which tab is on show, and the UI clock stamp it was picked at (-math.huge for none since the screen opened).
	Picked: () -> number,
	PickedAt: () -> number,
	Pick: (index: number) -> (),
	IsOpen: () -> boolean,
	OpenedAt: () -> number,
	Now: () -> number,
	-- Seconds since the screen opened or shut.
	Elapsed: () -> number,
	-- The header's top left on the parent, and its width: the panel's.
	Origin: () -> Vector2,
	Width: number,
	-- Centre the tabs over Width (the shop, the classes page) rather than start them at the left.
	Centered: boolean?,
	-- Widen the tabs alike to span Width, TAB_X in from each end (a leaderboard's bar, which has no words at its right).
	Fill: boolean?,
	-- The tabs' size against every other bar's (the classes page's stand alone over the page, bigger); the brackets
	-- keep their one distance.
	Scale: number?,
	-- The page's words at the right for each tab (nil for none), and the rule under the header.
	Info: ((index: number) -> string)?,
	HasRule: boolean?,
	-- Seconds after the screen opens that the bar starts coming in (its panel's delay).
	Delay: number?,
	Shift: (() -> number)?,
	-- Optional: a tab refusing a press (shaken).
	Refused: (() -> number?)?,
	RefusedAt: (() -> number)?,
	-- Optional: whether something waits on tab `index`'s page (to claim, to use, or not seen yet). It calls while it is
	-- not the one on show; whatever lights the button that opens the screen must light a tab here too.
	IsWaiting: ((index: number) -> boolean)?,
	-- What a calling tab wears, as its screen's button does: "New" (the default) the "!", "Upgrade" the up arrow, its
	-- glow in the arrow's gold. By tab where they differ.
	WaitingKind: (Notice.TKind | (index: number) -> Notice.TKind)?,
	IsLive: (() -> boolean)?,
	-- Optional: the UI clock stamp something last flew into tab `index` (the lab's potions and souls): its glyph punches.
	LandedAt: ((index: number) -> number)?,
	-- Optional: where a pad's keys that turn these tabs stand, off the first tab and the last (Components.PadSlot,
	-- named PadSlot{PadKeys}Prev / Next): a bar whose turn is not LB / RB (GamepadController.Screen's Tabs).
	PadKeys: string?,
}

-- 0 to 1 over a pick's gesture of `seconds`, from the last pick; 1 when nothing was picked since the screen opened.
local function sincePick(spec: TSpec, seconds: number): () -> number
	return derive(function(): number
		local at = spec.PickedAt()
		if at < spec.OpenedAt() then return 1 end
		return Progress(spec.Now(), at, seconds)
	end)
end

export type TMetrics = {
	Size: Vector2,
	Step: number,
	Text: number,
	Glyph: number,
	Gap: number,
}

-- A bar's tab size and step: TAB_SIZE scaled by `scale`, widened alike for every tab until the longest word keeps
-- TAB_PAD off each side. Measured synchronously in GothamBlack (drawn as Montserrat Black now), a little wider than
-- the Heavy drawn, so the room is never short; a measure that fails leaves the plain size.
function TabBar.Metrics(tabs: { TTab }, scale: number?): TMetrics
	local by = scale or 1
	local text = math.round(Layout.TAB_TEXT * by)
	local glyph = math.round(Layout.TAB_GLYPH * by)
	local gap = math.round(Layout.TAB_GAP * by)
	local measureSize = math.max(1, text - TextSizeBoost())

	local widest = 0
	for _, info in tabs do
		local isMeasured, bounds = pcall(
			TextService.GetTextSize,
			TextService,
			-- The word as Lettered draws it, in the player's language.
			Translate.T(info.Word),
			measureSize,
			Enum.Font.GothamBlack,
			Vector2.new(1e4, 1e4)
		)
		if isMeasured then widest = math.max(widest, bounds.X) end
	end

	local width = math.max(math.round(Layout.TAB_SIZE.X * by), math.ceil(widest) + glyph + gap + 2 * Layout.TAB_PAD)
	return {
		Size = Vector2.new(width, math.round(Layout.TAB_SIZE.Y * by)),
		Step = width + Layout.TAB_SPACE,
		Text = text,
		Glyph = glyph,
		Gap = gap,
	}
end

-- Where tab `index`'s left edge stands from the header's left. Filled tabs are centred too: a bar too narrow for its
-- tabs at their least width (the locker panel's three in 700 px) keeps that width and stays even, never left-heavy.
local function tabLeft(spec: TSpec, metrics: TMetrics, index: number): number
	if not spec.Centered and not spec.Fill then return Layout.TAB_X + metrics.Step * (index - 1) end
	local span = metrics.Step * (#spec.Tabs - 1) + metrics.Size.X
	return math.round((spec.Width - span) / 2) + metrics.Step * (index - 1)
end

-- How far a tab still has to come, 1 to 0: dropping in after `delay`; 0 while the screen shuts (it leaves with its
-- panel).
local function away(spec: TSpec, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Arrived(spec.IsOpen(), spec.Elapsed(), delay)
	end)
end

type TCall = {
	-- By tab: whether something waits on its page while another's is on show.
	IsCalling: { () -> boolean },
	Now: () -> number,
	At: () -> number,
}

-- The bar's call: which tabs do, a clock of its own, written only while a light crosses, and the stamp of the last one.
-- It runs only while the screen is up and a tab calls.
local function caller(spec: TSpec): TCall
	local now, at = source(UiClock.Now()), source(-math.huge)
	local isWaiting = spec.IsWaiting
	local calling = table.create(#spec.Tabs)
	for index in spec.Tabs do
		calling[index] = derive(function(): boolean
			return isWaiting ~= nil and spec.Picked() ~= index and isWaiting(index)
		end)
	end
	local call = { IsCalling = calling, Now = now, At = at }
	if not isWaiting then return call end

	local isAnyCalling = derive(function(): boolean
		if not spec.IsOpen() then return false end
		for _, isCalling in calling do
			if isCalling() then return true end
		end
		return false
	end)
	local crossing = math.max(Timing.CALL, Notice.CALL_SECONDS) + Timing.CALL_STAGGER * (#spec.Tabs - 1)
	local nextAt, endsAt = math.huge, -math.huge
	local isCrossing = false
	local isGone = false

	local function step(clock: number): boolean
		if isGone then return false end
		local isOn = isAnyCalling()
		if isOn and clock >= nextAt then
			nextAt = clock + Timing.CALL_EVERY
			endsAt = clock + crossing
			isCrossing = true
			at(clock)
		end
		-- Written once past its end too, so no light is left part way across.
		if isCrossing then
			now(clock)
			isCrossing = clock < endsAt
		end

		return isOn or isCrossing
	end
	vide.effect(function()
		if not isAnyCalling() then return end
		nextAt = UiClock.Now() + Timing.CALL_FIRST
		UiClock.Wake(step)
	end)
	vide.cleanup(function()
		isGone = true
	end)

	return call
end

local function tab(
	spec: TSpec,
	metrics: TMetrics,
	index: number,
	shift: () -> number,
	call: TCall
): ({ Instance }, () -> number)
	local info = spec.Tabs[index]
	local drop = away(spec, (spec.Delay or 0) + Shared.TABS_DELAY + Shared.TABS_STAGGER * (index - 1))
	local isPicked = derive(function(): boolean
		return spec.Picked() == index
	end)
	local hand = Hand.React("Take", function(): boolean
		if spec.IsLive and not spec.IsLive() then return false end
		return not isPicked()
	end)
	-- 1 on the tab on show, gliding to 0 as another is picked: the word and glyph go from lavender to pink with it.
	local picked = Hand.Spring(function(): number
		return if spec.Picked() == index then 1 else 0
	end, Timing.PICK_PERIOD)
	local isTurn = info.Gesture == "Turn"
	local hop, strikeHop = Hand.Kick(Timing.HOP_PERIOD, Timing.HOP_DAMPING)
	local turn, strikeTurn = Hand.Kick(Timing.TURN_PERIOD, Timing.TURN_DAMPING)
	-- On each pick of this tab, never as the screen opens.
	vide.effect(function()
		local at = spec.PickedAt()
		vide.untrack(function()
			if spec.Picked() ~= index or at < spec.OpenedAt() then return end
			if isTurn then
				strikeTurn(-360)
			else
				strikeHop(-Timing.HOP)
			end
		end)
	end)
	local isCalling = call.IsCalling[index]
	local callDelay = Timing.CALL_STAGGER * (index - 1)
	local called = derive(function(): number
		if not isCalling() then return 1 end
		return Progress(call.Now(), call.At(), Timing.CALL, callDelay)
	end)
	local hasLanded = derive(function(): boolean
		return drop() <= 0
	end)
	local left = tabLeft(spec, metrics, index)
	local size = metrics.Size
	local position = derive(function(): UDim2
		local shake = 0
		if spec.Refused and spec.Refused() == index then
			local refusedAt = spec.RefusedAt()
			shake = Timing.REFUSE_SHAKE * Motion.Shake(Progress(spec.Now(), refusedAt, Timing.REFUSE), refusedAt)
		end
		local origin = spec.Origin()
		return UDim2.fromOffset(
			origin.X + left + size.X / 2 + math.round(shake + shift()),
			origin.Y + Layout.TAB_Y + size.Y / 2 - math.round(Shared.TABS_DROP * drop())
		)
	end)
	local scale = derive(function(): number
		return (1 - drop()) * hand.Scale()
	end)
	-- Lettered in the plate's lavender, warming to the pink slab's colour as it glides under.
	local color = function(): Color3
		return Palette.Lavender:Lerp(Palette.Pink, math.clamp(picked(), 0, 1))
	end
	local given = spec.WaitingKind
	local waitingKind: Notice.TKind = if type(given) == "function" then given(index) else given or "New"
	local callColor = if waitingKind == "Upgrade" then Palette.Gold else Palette.Pink
	local calling = Hand.Spring(function(): number
		return if isCalling() then 1 else 0
	end, Timing.PICK_PERIOD)
	local lit = function(): number
		return math.max(hand.Light(), calling())
	end

	local word = create("Frame")({
		Name = `Tab{index}Word`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		create("UIScale")({ Scale = scale }),
		create("Frame")({
			Name = "Row",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, metrics.Gap),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			-- The glyph turns and hops inside a box the row lays out, so the row never shifts under it.
			create("Frame")({
				Name = "GlyphBox",
				LayoutOrder = 1,
				Size = UDim2.fromOffset(metrics.Glyph, metrics.Glyph),
				BackgroundTransparency = 1,
				Lettered.Picture({
					Picture = info.Glyph,
					Longest = metrics.Glyph,
					LetterSize = metrics.Text,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = color,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						return UDim2.new(0.5, 0, 0.5, math.round(hop()))
					end,
					Rotation = turn,
					ZIndex = 4,
					create("UIScale")({
						Scale = function()
							local punch = 0
							if spec.LandedAt then
								local t = Progress(spec.Now(), spec.LandedAt(index), Timing.LANDED)
								punch = if t < 1 then Timing.LANDED_PUNCH * (1 - Motion.Decelerate(t)) else 0
							end
							return 1 + 0.12 * hand.Rise() + punch
						end,
					}),
				}),
			}),
			Lettered.Words({
				LayoutOrder = 2,
				Text = info.Word,
				Size = metrics.Text,
				Color = color,
				ZIndex = 4,
			}),
		}),
		-- Here rather than on the button: it rides the hand's scale over the glider too.
		if spec.IsWaiting
			then Notice.Build({
				Kind = waitingKind,
				Size = Layout.NOTICE,
				IsShown = function(): boolean
					return spec.IsOpen() and hasLanded() and isCalling()
				end,
				Now = call.Now,
				CallAt = call.At,
				CallDelay = callDelay,
			}, {
				Position = UDim2.new(1, Layout.NOTICE_AT.X, 0, Layout.NOTICE_AT.Y),
			})
			else nil,
	})

	local button = Components.Button({
		Name = `Tab{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Interactable = spec.IsLive,
		Activated = function()
			if spec.Picked() == index then return end
			spec.Pick(index)
			-- Refused: the owner shakes it instead.
			if spec.Picked() ~= index then return end
			hand.Commit()
		end,
		hand.Events,
		create("UIScale")({ Scale = scale }),
		-- His dark shade at rest, warming to a pink glow under the hand or while it calls.
		Components.DarkPlate({
			Glow = function()
				return Color3.new():Lerp(callColor:Lerp(Palette.Pink, math.clamp(hand.Light(), 0, 1)), lit())
			end,
			GlowTransparency = function()
				return 0.6 - Timing.CALL_GLOW * lit()
			end,
		}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(Hand.Sheen(hand, called), 3),
			create("Frame")({
				Name = "BracketsHolder",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Components.Brackets(hand.Rise, function()
					return 0.6 - 0.3 * hand.Light()
				end, Layout.TAB_BRACKET_LENGTH, isPicked),
			}),
		}),
	}) :: TextButton

	return { button, word }, hand.Scale
end

-- His pink slab under the tab on show, gliding from one to the other, the light crossing it as it is picked. It grows
-- and presses with the tab it lies on (`scales`), or the plate under it shows round its edge. No brackets of its own:
-- the plate's, under it, answer the hand, and two sets read as a double corner (UI.md).
local function glider(spec: TSpec, metrics: TMetrics, scales: { () -> number }, shift: () -> number): Frame
	local drop = away(spec, (spec.Delay or 0) + Shared.TABS_DELAY)
	local x = Hand.Spring(function(): number
		return tabLeft(spec, metrics, spec.Picked())
	end, Timing.PICK_PERIOD, Timing.PICK_DAMPING)
	local glint = sincePick(spec, Timing.GLINT)
	local size = metrics.Size

	return Components.Slab({
		Kind = "Pink",
	}, {
		Name = "Glider",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local origin = spec.Origin()
			return UDim2.fromOffset(
				origin.X + math.round(x() + shift()) + size.X / 2,
				origin.Y + Layout.TAB_Y + size.Y / 2 - math.round(Shared.TABS_DROP * drop())
			)
		end,
		-- A px bigger all round than the plate it lies on.
		Size = UDim2.fromOffset(size.X + 2, size.Y + 2),
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				return (1 - drop()) * scales[spec.Picked()]()
			end,
		}),
		Components.Sheen(glint, 3, size.X / size.Y),
	})
end

-- The tab that was on show before the one picked now: nil until another is picked.
local function leftTab(spec: TSpec): () -> number?
	local shown: number? = nil
	local left: number? = nil
	return derive(function(): number?
		local picked = spec.Picked()
		if picked ~= shown then
			left = shown
			shown = picked
		end

		return left
	end)
end

-- One tab's words at the header's right, the header's title. The ones coming slide in from the left as every title
-- does (ScreenMotion.Title) once the ones going have slid on out to the right, both fading. Only the tab just left
-- (`left`) goes out: the others are out already, and would come back over it at every pick.
local function words(spec: TSpec, index: number, left: () -> number?): Frame
	-- 0 to 1: how far out they are.
	local gone = derive(function(): number
		if spec.Picked() == index then return 0 end
		if left() ~= index or spec.PickedAt() < spec.OpenedAt() then return 1 end
		return Progress(spec.Now(), spec.PickedAt(), Timing.INFO_OUT)
	end)
	-- Seconds since they started coming in, held once they have landed, and where it was as they were left: words left
	-- before they had arrived go from there, never from full.
	local cameAt = 0
	local since = derive(function(): number
		if spec.Picked() ~= index then
			return if gone() < 1 then math.min(spec.PickedAt() - cameAt, Shared.SETTLED) else 0
		end
		cameAt = math.max(spec.PickedAt() + Timing.INFO_OUT, spec.OpenedAt() + (spec.Delay or 0) + Shared.TITLE_DELAY)
		-- As the screen shuts they leave with its panel.
		return if spec.IsOpen() then math.min(spec.Now() - cameAt, Shared.SETTLED) else Shared.SETTLED
	end)
	local slide = derive(function(): number
		return Motion.Lerp(ScreenMotion.Title(true, since(), 0), Shared.TITLE_SLIDE, Motion.Accelerate(gone()))
	end)
	local faded = derive(function(): number
		return 1 - ScreenMotion.Shown(true, since(), 0) * (1 - gone())
	end)

	-- Every screen's gold words, lettered as Heading.Info's are.
	return Lettered.Words({
		Name = `Info{index}`,
		AnchorPoint = Vector2.new(1, 0),
		Position = function()
			local origin = spec.Origin()
			return UDim2.fromOffset(
				origin.X + spec.Width - Layout.INFO_INSET + math.round(slide()),
				origin.Y + Layout.INFO_Y
			)
		end,
		Size = Layout.INFO_TEXT,
		Color = Palette.Gold,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTransparency = faded,
		ZIndex = 4,
		Visible = function()
			return faded() < 1
		end,
		Text = function()
			return spec.Info(index)
		end,
	})
end

-- 0 to 1 over the light's run down a rule from the last pick, for a rule of the owner's that a pick lights (a section
-- title's).
function TabBar.Swept(spec: { PickedAt: () -> number, OpenedAt: () -> number, Now: () -> number }): () -> number
	return sincePick(spec :: any, Timing.SWEEP)
end

-- The bar's pieces, to be placed in a parent laid out on his 1920 x 1080 (in the header's fade group).
function TabBar.Build(spec: TSpec): { Instance }
	local shift = spec.Shift or function(): number
		return 0
	end
	local metrics = TabBar.Metrics(spec.Tabs, spec.Scale)
	if spec.Fill then
		local count = #spec.Tabs
		local width = math.floor((spec.Width - 2 * Layout.TAB_X - (count - 1) * Layout.TAB_SPACE) / count)
		metrics.Size = Vector2.new(math.max(width, metrics.Size.X), metrics.Size.Y)
		metrics.Step = metrics.Size.X + Layout.TAB_SPACE
	end
	local pieces = {}
	local scales = {}
	local call = caller(spec)
	for index in spec.Tabs do
		local tabPieces, scale = tab(spec, metrics, index, shift, call)
		for _, piece in tabPieces do
			table.insert(pieces, piece)
		end
		scales[index] = scale
	end
	table.insert(pieces, glider(spec, metrics, scales, shift))

	if spec.Info then
		local left = leftTab(spec)
		for index in spec.Tabs do
			table.insert(pieces, words(spec, index, left))
		end
	end

	if spec.HasRule then
		local width = spec.Width - 2 * Layout.RULE_X
		local drawn = derive(function(): number
			return ScreenMotion.Rule(spec.IsOpen(), spec.Elapsed(), (spec.Delay or 0) + Shared.TITLE_DELAY)
		end)
		table.insert(
			pieces,
			Heading.Rule({ Width = width, Drawn = drawn, Swept = sincePick(spec, Timing.SWEEP) }, {
				Position = function()
					local origin = spec.Origin()
					return UDim2.fromOffset(origin.X + Layout.RULE_X, origin.Y + Layout.RULE_Y)
				end,
			})
		)
	end

	local padKeys = spec.PadKeys
	if padKeys then
		local left = tabLeft(spec, metrics, 1)
		local half = (metrics.Step * (#spec.Tabs - 1) + metrics.Size.X) / 2
		local function slot(side: number): Frame
			return Components.PadSlot({
				Name = padKeys .. (if side < 0 then "Prev" else "Next"),
				Middle = left + half,
				Half = half,
				Y = Layout.TAB_Y + metrics.Size.Y / 2,
				Side = side,
				Squeeze = function(): number
					return 0
				end,
			})
		end
		table.insert(
			pieces,
			create("Frame")({
				Name = "PadKeys",
				BackgroundTransparency = 1,
				Size = UDim2.new(),
				Position = function()
					local origin = spec.Origin()
					return UDim2.fromOffset(origin.X + shift(), origin.Y)
				end,
				slot(-1),
				slot(1),
			})
		)
	end

	return pieces
end

return TabBar
