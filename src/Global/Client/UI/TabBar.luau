--!nonstrict
-- Every screen's tab bar, one look and one gesture wherever tabs pick what a screen shows (the daily screen's DAILY |
-- SPIN, the quests' DAILY | WEEKLY, the Mutation Lab's MUTATE | POTIONS, the shop's sections, the classes page's
-- CLASSES | EQUIPMENT): his dark plates with a glyph and a word, his pink slab gliding under the one on show, and on a
-- panel's header the page's words at the right and the rule under it all. The daily screen's header is the model
-- (the user, 2026-11-30: the screens' bars differed in size, padding and gesture, and the daily one's was the better).
--
-- In: the tabs drop onto the top edge and grow, one after another; the words are the header's title (ScreenMotion.Title)
-- and the rule draws out behind them. A pick: the slab glides to the tab, the tab's glyph hops or turns, the light
-- crosses the slab, the words change places (the going ones on out to the right, the coming ones in from the left),
-- and a light runs down the rule. Placed in a parent laid out on his 1920 x 1080, from `Origin`, the header's top left
-- (a panel's top left), over `Width`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Heading = require(script.Parent.Heading)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Notice = require(script.Parent.Notice)
local ScreenMotion = require(script.Parent.ScreenMotion)
local Theme = require(script.Parent.Theme)
local TextSizeBoost = require(script.Parent.TextSizeBoost)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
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
	BADGE = 30,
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
	-- The words coming wait INFO_GAP for the ones going to slide most of the way out, or the two lines cross in one
	-- place.
	INFO_OUT = 0.18,
	INFO_GAP = 0.12,
	SWEEP = 0.55,
	GLINT = 0.5,
	-- The picked tab's glyph: a hop, or one turn.
	HOP = 8,
	HOP_PERIOD = 0.32,
	HOP_DAMPING = 0.45,
	TURN_PERIOD = 0.9,
	TURN_DAMPING = 0.85,
	-- A tab whose page has something waiting, off show: its glow lit this much, the light crossing it CALL long each
	-- time the owner calls.
	CALL = 0.7,
	CALL_GLOW = 0.3,
	REFUSE = 0.42,
	REFUSE_SHAKE = 8,
	-- Something landing in a tab punches its glyph this much, easing back over LANDED.
	LANDED = 0.35,
	LANDED_PUNCH = 0.45,
})
TabBar.CALL_SECONDS = Timing.CALL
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
	-- Optional: a tab refusing a press (shaken), a tab calling for the hand, a tab's count of new things.
	Refused: (() -> number?)?,
	RefusedAt: (() -> number)?,
	IsCalling: ((index: number) -> boolean)?,
	CallAt: (() -> number)?,
	Badge: ((index: number) -> number)?,
	IsLive: (() -> boolean)?,
	-- Optional: the UI clock stamp something last flew into tab `index` (the lab's potions and souls): its glyph punches.
	LandedAt: ((index: number) -> number)?,
	-- Optional: where a pad's keys that turn these tabs stand, off the first tab and the last (Components.PadSlot,
	-- named PadSlot{PadKeys}Prev / Next): a bar whose turn is not LB / RB (GamepadController.Screen's Tabs).
	PadKeys: string?,
}

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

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
			info.Word,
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

local function tab(spec: TSpec, metrics: TMetrics, index: number, shift: () -> number): ({ Instance }, () -> number)
	local info = spec.Tabs[index]
	local drop = away(spec, (spec.Delay or 0) + Shared.TABS_DELAY + Shared.TABS_STAGGER * (index - 1))
	local isPicked = derive(function(): boolean
		return spec.Picked() == index
	end)
	local hand = Hand.React("Take", function(): boolean
		if spec.IsLive and not spec.IsLive() then return false end
		return not isPicked()
	end)
	-- 1 on the tab on show, gliding to 0 as another is picked: the word and glyph go from lavender to white with it.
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
	local isCalling = derive(function(): boolean
		return spec.IsCalling ~= nil and spec.Picked() ~= index and spec.IsCalling(index)
	end)
	local called = derive(function(): number
		if not isCalling() or not spec.CallAt then return 1 end
		return Progress(spec.Now(), spec.CallAt(), Timing.CALL)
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
	local ink = function(): Color3
		return Palette.Lavender:Lerp(Palette.White, math.clamp(picked(), 0, 1))
	end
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
				Components.Picture(info.Glyph, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						return UDim2.new(0.5, 0, 0.5, math.round(hop()))
					end,
					Size = Components.PictureBox(metrics.Glyph),
					Rotation = turn,
					ImageColor3 = ink,
					-- Picked, it goes white with its word: a tint cannot whiten a picture in colour, so its white twin
					-- (Assets/ui/rendered/build.py's WHITE) fades in over it, turning and hopping with it.
					if Icons.Pictures[info.Glyph .. "White"]
						then Components.Picture(info.Glyph .. "White", {
							Name = "White",
							Size = UDim2.fromScale(1, 1),
							ImageTransparency = function()
								return 1 - math.clamp(picked(), 0, 1)
							end,
						})
						else nil,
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
			label({
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, metrics.Text),
				TextSize = metrics.Text,
				TextColor3 = ink,
				Text = info.Word,
			}),
		}),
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
				return Color3.new():Lerp(Palette.Pink, lit())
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

	local pieces = { button, word }
	if spec.Badge then
		table.insert(
			pieces,
			Notice.Build({
				Kind = "New",
				Size = Layout.BADGE,
				Count = function()
					return if spec.IsOpen() then spec.Badge(index) else 0
				end,
			}, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local origin = spec.Origin()
					return UDim2.fromOffset(
						origin.X + left + size.X + math.round(shift()),
						origin.Y + Layout.TAB_Y - math.round(Shared.TABS_DROP * drop())
					)
				end,
				ZIndex = 9,
			})
		)
	end

	return pieces, hand.Scale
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

-- One tab's words at the header's right, the header's title. The ones coming slide in from the left as every title
-- does (ScreenMotion.Title) as the ones going slide on out to the right, both fading.
local function words(spec: TSpec, index: number): TextLabel
	local comingAt = function(): number
		return math.max(spec.PickedAt() + Timing.INFO_GAP, spec.OpenedAt() + (spec.Delay or 0) + Shared.TITLE_DELAY)
	end
	local going = derive(function(): number?
		if spec.Picked() == index then return nil end
		if spec.PickedAt() < spec.OpenedAt() then return 1 end
		return Progress(spec.Now(), spec.PickedAt(), Timing.INFO_OUT)
	end)
	local slide = derive(function(): number
		local out = going()
		if out then return Shared.TITLE_SLIDE * Motion.Accelerate(out) end
		return ScreenMotion.Title(spec.IsOpen(), spec.Now() - comingAt(), 0)
	end)
	local faded = derive(function(): number
		local out = going()
		if out then return out end
		if not spec.IsOpen() then return 0 end
		return 1 - ScreenMotion.Shown(true, spec.Now() - comingAt(), 0)
	end)

	return label({
		Name = `Info{index}`,
		AnchorPoint = Vector2.new(1, 0),
		Position = function()
			local origin = spec.Origin()
			return UDim2.fromOffset(
				origin.X + spec.Width - Layout.INFO_INSET + math.round(slide()),
				origin.Y + Layout.INFO_Y
			)
		end,
		Size = UDim2.fromOffset(600, Layout.INFO_TEXT),
		TextXAlignment = Enum.TextXAlignment.Right,
		-- Every screen's gold words (Heading.Info).
		FontFace = Font.DisplayBold,
		TextSize = Layout.INFO_TEXT,
		TextColor3 = Palette.Gold,
		TextTransparency = faded,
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
	for index in spec.Tabs do
		local tabPieces, scale = tab(spec, metrics, index, shift)
		for _, piece in tabPieces do
			table.insert(pieces, piece)
		end
		scales[index] = scale
	end
	table.insert(pieces, glider(spec, metrics, scales, shift))

	if spec.Info then
		for index in spec.Tabs do
			table.insert(pieces, words(spec, index))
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
