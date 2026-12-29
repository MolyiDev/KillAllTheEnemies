--!nonstrict
-- The run's relics on the HUD (PlanRelics.md), drawn only on the squad screen (Survive a Million Monkeys' contraband):
-- Card, one relic's card on its holder's row; Tip, the card that tells what a relic does, with DROP on one of the local
-- player's own, under a card on the squad screen and over a relic lying on the floor (NearTip); Ghost, a copy thrown
-- out of its card. The newest find or drop is told by Toast. Each relic is drawn as its model rendered (TRelic.Icon).
-- A card's gestures run off state.Relics.Clock (UiClock, written only while one moves) from the stamps init writes.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local RestPanel = require(script.Parent.Parent.RestController.Panel)
local itemKinds = require(script.Parent.Parent.Parent.Utils.itemKinds)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- In px at 1080. A row's relics: a card's side and the gap between two, the most lines a row grows to (past them
-- the strip scrolls sideways, as Survive a Million Monkeys' contraband does), the room over and under them. Its
-- count's size and inset, and its landing ring's growth.
local Layout = table.freeze({
	SIZE = 76,
	GAP = 6,
	LINES = 2,
	PAD_Y = 12,
	-- A row whose strip scrolls is this much taller, for its scrollbar under the cards.
	BAR_ROOM = 16,
	-- The count, lettered as the kind's mark is (and the game's billboard words): its size, its ink's width and its
	-- block's drop under it, its ink's right edge COUNT_EDGE px in from the card's and its middle COUNT_Y down.
	COUNT_TEXT = 27,
	COUNT_INK = 1,
	COUNT_DEEP = 2,
	COUNT_EDGE = 4,
	COUNT_Y = 20,
	-- The count's lean, in degrees, the mark's too (the billboards' is -4).
	LEAN = -4,
	RING_GROW = 22,
	-- The kind's mark (itemKinds) in the card's top left: KIND_BOX px (its picture that over Icons.PICTURE_SHARE, for the
	-- clear air round it in its cell), placed so its drawn ink starts
	-- KIND_EDGE px in from the card's left and top edges, as the count's does from the right.
	KIND_BOX = 27,
	KIND_EDGE = 4,
	-- The tip: its width, its padding, its words' places and sizes, DROP's height; how far it stands off the card or
	-- over the world prompt's plate.
	-- Its header is a plate in the rarity's colour across its top, TIP_HEAD px of the card.
	TIP_WIDTH = 500,
	TIP_PAD = 20,
	TIP_HEAD = 54,
	TIP_NAME = 31,
	TIP_TAG = 30,
	TIP_TAG_TEXT = 20,
	TIP_TAG_ROOM = 170,
	TIP_LINE_Y = 70,
	TIP_LINE = Sentence.SIZE,
	-- The most lines it may take, and the air under it.
	TIP_LINES_MOST = 10,
	TIP_LINE_AIR = 12,
	-- A warning under the line (TTipInfo.Warning): its row's height, its letters, its picture's longer side and the gap
	-- after it, the air under the row.
	TIP_WARN = 30,
	TIP_WARN_TEXT = 22,
	TIP_WARN_ICON = 28,
	TIP_WARN_GAP = 10,
	TIP_WARN_AIR = 8,
	TIP_FOOT = 21,
	TIP_DROP = 58,
	TIP_DROP_TEXT = 26,
	TIP_GAP = 10,
	-- How far a tip rises as it comes in.
	TIP_LIFT = 8,
	-- Over a relic on the floor: the tip's foot this far over its drawn top, and never nearer the screen's edge than
	-- NEAR_EDGE.
	NEAR_GAP = 10,
	NEAR_EDGE = 12,
	-- Its top never over this (px at 1080 from the screen's top): the wave plate, its countdown and PAUSE under it.
	NEAR_TOP = RestPanel.BOTTOM + 12,
})

-- Seconds. A card's arrival, its flash and ring, a copy's punch, a deed's bump, a copy thrown out; the deal of the
-- cards as the screen opens; the tip's coming and going; the ghost's fall.
local Timing = table.freeze({
	ARRIVE = 0.42,
	FLASH = 0.5,
	RING = 0.6,
	ADDED = 0.36,
	FIRED = 0.26,
	FIRED_FLASH = 0.3,
	DROPPED = 0.32,
	-- The tip over a thing in the world (NearTip): in over NEAR_IN, grown from NEAR_FROM of its size, out over NEAR_OUT.
	NEAR_IN = 0.3,
	NEAR_FROM = 0.6,
	NEAR_OUT = 0.2,
	-- Gliding from one thing to the next: a share 1 - exp(-NEAR_GLIDE dt) of the way a frame (the stall's BUY plate's).
	NEAR_GLIDE = 16,
	GHOST = 0.6,
	-- The kind's mark's stamp: it waits KIND_DELAY after its card lands, slams down over KIND_SLAM and settles over the
	-- rest of KIND_STAMP; its white flash after the slam; the card's own jolt from it; a copy joining hops it.
	KIND_DELAY = 0.3,
	KIND_STAMP = 0.42,
	KIND_SLAM = 0.13,
	KIND_FLASH = 0.28,
	KIND_JOLT = 0.18,
	KIND_HOP = 0.4,
	-- The count slams down from COUNT_POP of its size over COUNT_SLAM (WorldWords' letters) as the mark lands or a copy
	-- joins, white cooling to its colours over COUNT_COOL.
	COUNT_POP = 1.6,
	COUNT_SLAM = 0.2,
	COUNT_COOL = 0.35,
	-- The boost's glow breathes this often.
	BOOST_BREATH = 0.9,
})

-- How much bigger a copy's punch and a deed's bump make a card at their height; how far a copy thrown out sinks it.
local ADDED_PUNCH = 0.28
local FIRED_PUNCH = 0.14
local DROPPED_SINK = 0.18
-- A Red Moon's red, on every card's glow and count while it lasts.
local BOOST_RED = Color3.fromRGB(255, 52, 64)
-- The recharge's shade over a card.
local SHADE = Color3.fromRGB(8, 6, 18)
local NO_RELIC: TData.TRelic? = nil

local Relics = {}

Relics.GHOST_SECONDS = Timing.GHOST
Relics.TIP_WIDTH = Layout.TIP_WIDTH
Relics.TIP_GAP = Layout.TIP_GAP
-- The room round a tip, inside its group, for its glow.
Relics.TIP_PAD = Layout.TIP_PAD

-- A card's side: one size whatever the count (a strip of more scrolls).
Relics.SIZE = Layout.SIZE

local PITCH = Layout.SIZE + Layout.GAP

-- How many of `count` cards a line holds in a row `width` px wide. Past LINES lines a line runs on past the width,
-- and the strip scrolls (Span).
local function perLineOf(count: number, width: number): number
	local perLine = math.max(math.floor((width + Layout.GAP) / PITCH), 1)
	return if count > perLine * Layout.LINES then math.ceil(count / Layout.LINES) else perLine
end

-- How wide the strip of `count` cards is in a room `width` px wide: the room, or more where it scrolls.
function Relics.Span(count: number, width: number): number
	return math.max(width, perLineOf(count, width) * PITCH - Layout.GAP)
end

-- How tall a row holding `count` cards `width` px wide is, at least `least`: room for its scrollbar under them where
-- the strip scrolls.
function Relics.Height(count: number, width: number, least: number): number
	local lines = math.max(math.ceil(count / perLineOf(count, width)), 1)
	local bar = if Relics.Span(count, width) > width then Layout.BAR_ROOM else 0
	return math.max(least, Layout.PAD_Y * 2 + lines * PITCH - Layout.GAP + bar)
end

-- Card `index` of `count`'s top left corner in the relics' room (`width` px wide), from its top left.
function Relics.At(index: number, count: number, width: number): Vector2
	local perLine = perLineOf(count, width)
	local column = (index - 1) % perLine
	local line = (index - 1) // perLine
	return Vector2.new(column * PITCH, Layout.PAD_Y + line * PITCH)
end

-- 1 at `at`, gone `length` later with no overshoot.
local function punch(now: number, at: number, length: number): number
	local t = (now - at) / length
	if t < 0 or t > 1 then return 0 end
	return (1 - t) * (1 - t)
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		AutoLocalize = false,
		props,
	})
end

-- When a card's kind's mark slams onto it after landing: the card's jolt and the count's slam are timed off it.
local function kindSlamAt(slot: Types.TRelicSlot): number
	return slot.LandedAt() + Timing.KIND_DELAY + Timing.KIND_SLAM
end

local INK = Color3.fromRGB(14, 12, 18)
local WHITE = Color3.new(1, 1, 1)

-- Lettered as WorldWords' faces: white over the middle, the colour's pale under it, `hot` of the way to all white. Deeper
-- than the billboards' (0.62 and 0.45 to white), which read as white at a card's size (Assets/ui/item_kinds/corner.py).
local function faceColors(color: Color3, hot: number): ColorSequence
	local pale = color:Lerp(WHITE, 0.3):Lerp(WHITE, hot)
	local paler = color:Lerp(WHITE, 0.1):Lerp(WHITE, hot)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.51, pale),
		ColorSequenceKeypoint.new(1, paler),
	})
end

-- Where each kind's mark's ink starts in its picture, from its left and top, as a share of the picture (printed by
-- Assets/ui/item_kinds/corner.py: run it again and paste after redrawing a mark).
local MARK_EDGES: { [string]: Vector2 } = table.freeze({
	Relic = Vector2.new(0.059, 0.070),
	Upgrade = Vector2.new(0.121, 0.062),
	Ability = Vector2.new(0.215, 0.062),
})

-- The card's kind (a relic's card has none written: it is the relic's).
local function kindOf(slot: Types.TRelicSlot): itemKinds.TKind
	return (slot.Kind or "Relic") :: itemKinds.TKind
end

-- The kind's mark in a card's top left (itemKinds), small, with nothing behind it, lettered as its count is (the
-- user's, 2026-12-19: a faint mark behind the picture was lost under it; a ring round it is not this UI's). It stamps
-- onto the card a beat after the card lands (slammed down from big and turned, flashing white, a wobble), pops in after
-- its card as the screen deals, hops when a copy joins and tilts up under the hand.
local function kindMark(slot: Types.TRelicSlot, spec: TCardSpec, hand: any): { Instance }
	local kind = kindOf(slot)
	local look = itemKinds.LOOKS[kind]
	local clock = spec.Clock
	local edge = MARK_EDGES[kind]

	-- Every value below is derived, so a card at rest writes nothing while the relic clock runs for another's gesture.
	-- 0 to 1 through the stamp, 1 when it never played (a card dealt in with the screen); 0 to 1 as it pops in after its
	-- card in the screen's deal.
	local stamp = derive(function(): number
		return Progress(clock(), slot.LandedAt() + Timing.KIND_DELAY, Timing.KIND_STAMP)
	end)
	local dealIn = derive(function(): number
		return math.clamp((spec.Dealt() - 0.55) / 0.45, 0, 1)
	end)
	local hopped = derive(function(): number
		return Progress(clock(), slot.AddedAt(), Timing.KIND_HOP)
	end)
	local slam = Timing.KIND_SLAM / Timing.KIND_STAMP
	local scale = derive(function(): number
		local t = stamp()
		local landing = if t < slam
			then Motion.Lerp(1.8, 0.82, Motion.Accelerate(t / slam))
			else Motion.Lerp(0.82, 1, Motion.OutBack((t - slam) / (1 - slam)))
		local hop = 0.55 * Motion.Bump(hopped())
		return Motion.OutBack(dealIn()) * (landing + hop + 0.16 * hand.Light())
	end)
	local rotation = derive(function(): number
		local t = stamp()
		local landing = if t < slam then -40 * (1 - Motion.Accelerate(t / slam)) else 0
		local wobble = 9 * Motion.Swing(math.clamp((t - slam) / (1 - slam), 0, 1))
		local dealt = -24 * (1 - Motion.Out(dealIn()))
		local hop = 14 * Motion.Swing(hopped())
		return math.round(Layout.LEAN + landing + wobble + dealt + hop - 12 * hand.Light())
	end)
	-- Not there until its stamp starts (the card lands alone), coming in through the slam.
	local faded = derive(function(): number
		if clock() < slot.LandedAt() + Timing.KIND_DELAY then return 1 end
		local t = stamp()
		return if t < slam then 0.6 * (1 - t / slam) else 0
	end)
	local flash = derive(function(): number
		local now = clock()
		local slamAt = kindSlamAt(slot)
		local landed = if now >= slamAt then Motion.Fade(now, slamAt, Timing.KIND_FLASH) else 0
		return math.max(landed, 0.8 * punch(now, slot.AddedAt(), Timing.KIND_FLASH))
	end)
	-- Its middle, placed by where its ink starts, and lifting with the picture under the hand.
	local box = Components.PictureBox(Layout.KIND_BOX)
	local side = box.X.Offset
	local x = math.round(Layout.KIND_EDGE - edge.X * side + side / 2)
	local y = math.round(Layout.KIND_EDGE - edge.Y * side + side / 2)
	local position = derive(function(): UDim2
		return UDim2.fromOffset(x, y - math.round(3 * hand.Rise()))
	end)
	local function picture(
		name: string,
		mark: string,
		transparency: () -> number,
		zIndex: number,
		visible: any
	): ImageLabel
		return Components.Picture(mark, {
			Name = name,
			Visible = visible,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = box,
			Rotation = rotation,
			ImageTransparency = transparency,
			ZIndex = zIndex,
			create("UIScale")({ Scale = scale }),
		})
	end

	return {
		picture("Kind", look.Mark, faded, 4, true),
		-- Its white twin over it, fading out: the flash, drawn only while it lasts.
		picture(
			"KindHot",
			look.MarkHot,
			derive(function(): number
				return math.max(faded(), 1 - flash())
			end),
			5,
			derive(function(): boolean
				return flash() > 0
			end)
		),
	}
end

-- The count, lettered as the mark is: a white face whose lower half turns to the kind's colour (a boost's red while it
-- lasts), an ink outline and a block of the colour's deep tone under it, leaning. It slams down as the mark lands and
-- as a copy joins, white cooling to its colours.
local function countMark(slot: Types.TRelicSlot, spec: TCardSpec, isBoosted: () -> boolean): { Instance }
	local clock = spec.Clock
	-- Derived, as the mark's are: a card at rest writes nothing while the clock runs for another's.
	local kindColor = itemKinds.LOOKS[kindOf(slot)].Color
	local color = derive(function(): Color3
		return if isBoosted() then BOOST_RED else kindColor
	end)
	local slamAt = derive(function(): number
		return math.max(kindSlamAt(slot), slot.AddedAt())
	end)
	-- Not there until the mark slams onto the card that brought it.
	local hidden = derive(function(): number
		return if clock() < kindSlamAt(slot) then 1 else 0
	end)
	local scale = derive(function(): number
		local t = Progress(clock(), slamAt(), Timing.COUNT_SLAM)
		return Motion.Lerp(Timing.COUNT_POP, 1, Motion.Decelerate(t))
	end)
	-- In tenths, so the cooling writes its gradient ten times, not every frame.
	local hot = derive(function(): number
		return math.ceil(Motion.Fade(clock(), slamAt(), Timing.COUNT_COOL) * 10) / 10
	end)
	local text = derive(function(): string
		local copies = slot.Copies()
		return if copies > 1 then `x{copies}` else ""
	end)
	local function lettering(name: string, drop: number, zIndex: number, ink: any, face: Instance?): TextLabel
		return label({
			Name = name,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(Layout.COUNT_EDGE + Layout.COUNT_INK), 0, Layout.COUNT_Y + drop),
			Size = UDim2.fromOffset(0, Layout.COUNT_TEXT),
			AutomaticSize = Enum.AutomaticSize.X,
			TextSize = Layout.COUNT_TEXT,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextYAlignment = Enum.TextYAlignment.Center,
			Rotation = Layout.LEAN,
			Text = text,
			TextColor3 = ink,
			TextTransparency = hidden,
			ZIndex = zIndex,
			create("UIScale")({ Scale = scale }),
			create("UIStroke")({
				Color = INK,
				Thickness = Layout.COUNT_INK,
				LineJoinMode = Enum.LineJoinMode.Round,
				Transparency = hidden,
			}),
			face,
		})
	end

	return {
		-- One colour: a gradient on text is worked out letter by letter (Lettered.Words).
		lettering("CopiesBlock", Layout.COUNT_DEEP, 3, function(): Color3
			return color():Lerp(INK, 0.45)
		end),
		lettering(
			"Copies",
			0,
			4,
			Color3.new(1, 1, 1),
			create("UIGradient")({
				Rotation = 90,
				Color = function(): ColorSequence
					return faceColors(color(), hot())
				end,
			})
		),
	}
end

local function rarityOf(relic: TData.TRelic)
	return Theme.RaritiesByNumber[relic.Rarity] or Theme.Rarities.Common
end

export type TCardSpec = {
	Slot: Types.TRelicSlot,
	-- The relic clock (state.Relics.Clock) and the holder's boost's end on it.
	Clock: () -> number,
	BoostUntil: () -> number,
	-- Its top left corner in the relics' room, sprung by the caller as the row grows.
	Position: () -> Vector2,
	-- 0 to 1 as it is dealt in with its row; whether its tip is pinned on it.
	Dealt: () -> number,
	IsPicked: () -> boolean,
	-- The hand coming onto it (true) and leaving (false), and a press on it.
	OnHover: (isHovered: boolean) -> (),
	OnPress: () -> (),
}

-- One relic's card on its holder's row, a button for the row's group, its picture and count on it. It lands with an overshoot, a flash and a ring in its rarity's accent; a copy joining punches it; each deed of its
-- relic bumps and lights it, so the squad sees which relic carries whom; a copy thrown out sinks it and flashes pink;
-- a recharge shades it from the top; a boost reddens its glow and count. Under the hand it rises and lights.
function Relics.Card(spec: TCardSpec): TextButton
	local slot = spec.Slot
	local clock = spec.Clock
	local accent = rarityOf(slot.Relic).Accent
	local hand = Hand.React("Operate")

	vide.effect(function()
		local isHovered = hand.IsHovered()
		vide.untrack(function()
			spec.OnHover(isHovered)
		end)
	end)

	local isLanded = derive(function(): boolean
		return clock() >= slot.LandedAt()
	end)
	local isBoosted = derive(function(): boolean
		return clock() < spec.BoostUntil()
	end)
	local scale = function(): number
		local now = clock()
		if now < slot.LandedAt() then return 0 end
		local arrive = Motion.OutBack(Progress(now, slot.LandedAt(), Timing.ARRIVE))
		local added = ADDED_PUNCH * Motion.Bump(Progress(now, slot.AddedAt(), Timing.ADDED))
		local fired = FIRED_PUNCH * Motion.Bump(Progress(now, slot.FiredAt(), Timing.FIRED))
		local sunk = DROPPED_SINK * Motion.Bump(Progress(now, slot.DroppedAt(), Timing.DROPPED))
		local picked = if spec.IsPicked() then 0.06 else 0
		-- Its corner icon slamming onto it jolts it.
		local jolt = 0.07 * Motion.Bump(Progress(now, kindSlamAt(slot), Timing.KIND_JOLT))
		return Motion.OutBack(spec.Dealt()) * arrive * (hand.Scale() + added + fired + picked + jolt - sunk)
	end
	local flash = derive(function(): number
		local now = clock()
		return math.max(
			punch(now, slot.LandedAt(), Timing.FLASH),
			0.7 * punch(now, slot.AddedAt(), Timing.FLASH),
			0.45 * punch(now, slot.FiredAt(), Timing.FIRED_FLASH)
		)
	end)
	local dropped = derive(function(): number
		return punch(clock(), slot.DroppedAt(), Timing.DROPPED)
	end)
	local ringed = derive(function(): number
		return Progress(clock(), slot.LandedAt(), Timing.RING)
	end)
	-- The share of a recharge still to run, 0 with none; in twentieths, so a long one writes only as it steps.
	local shaded = derive(function(): number
		local seconds = slot.Recharge()
		if seconds <= 0 then return 0 end
		local left = 1 - Progress(clock(), slot.RechargeAt(), seconds)
		return math.ceil(left * 20) / 20
	end)
	local position = function(): UDim2
		local at = spec.Position()
		return UDim2.fromOffset(math.round(at.X) + Layout.SIZE / 2, math.round(at.Y) + Layout.SIZE / 2)
	end
	local size = UDim2.fromOffset(Layout.SIZE, Layout.SIZE)
	local marks = kindMark(slot, spec, hand)

	local face = Components.Button({
		Name = slot.Relic.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		Visible = isLanded,
		ZIndex = 3,
		Activated = function()
			hand.Commit()
			spec.OnPress()
		end,
		hand.Events,
		create("UIScale")({ Scale = scale }),
		Components.Card({
			Accent = accent,
			Glow = function(): Color3
				if dropped() > 0 then return Palette.Pink end
				return if isBoosted() then BOOST_RED else accent
			end,
			GlowTransparency = function(): number
				local now = clock()
				local breath = if isBoosted() then 0.15 * (1 + math.sin(now * math.pi * 2 / Timing.BOOST_BREATH)) else 0
				-- None at rest: the strip's clip would cut the glow of a whole row of cards off in one straight line at
				-- its end. It comes up only for what happens to the card.
				local lit = math.max(flash(), dropped(), hand.Light(), if spec.IsPicked() then 0.6 else 0)
				return math.clamp(1 - 0.88 * lit - breath, 0, 1)
			end,
			Tint = 0.35,
			Edge = 2,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 4, 6),
			-- The recharge's shade, from the top down to what is still to run.
			create("Frame")({
				Name = "Shade",
				Size = function()
					return UDim2.fromScale(1, shaded())
				end,
				Visible = function()
					return shaded() > 0
				end,
				BackgroundColor3 = SHADE,
				BackgroundTransparency = 0.35,
				BorderSizePixel = 0,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = function(): Color3
					return if dropped() > flash() then Palette.Pink else Palette.White
				end,
				BackgroundTransparency = function()
					return 1 - 0.85 * math.max(flash(), dropped())
				end,
				Visible = function()
					return math.max(flash(), dropped()) > 0
				end,
				BorderSizePixel = 0,
				ZIndex = 6,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
		}),
		Components.Picture(slot.Relic.Icon, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, -math.round(2 * hand.Rise()))
			end,
			Size = UDim2.fromScale(0.92, 0.92),
			ZIndex = 2,
		}),
		marks,
		countMark(slot, spec, isBoosted),
		-- The ring its landing throws off, in its accent.
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = math.round(Layout.RING_GROW * Motion.Out(ringed()))
				return UDim2.new(1, 2 * grow, 1, 2 * grow)
			end,
			Visible = function()
				local t = ringed()
				return t > 0 and t < 1
			end,
			BackgroundTransparency = 1,
			ZIndex = 8,
			create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			create("UIStroke")({
				Color = accent,
				Thickness = 3,
				Transparency = ringed,
			}),
		}),
	}) :: TextButton

	return face
end

export type TTipSpec = {
	-- The relic it tells of (nil: none: it keeps the last), its copies, the line under its words ("STACK x2",
	-- "DROPPED BY MOLYI"), whether it has DROP. With `Info`, it tells of that instead (a stall's good), whatever Relic
	-- says.
	Relic: () -> TData.TRelic?,
	Info: (() -> Types.TTipInfo?)?,
	Copies: () -> number,
	Foot: () -> string,
	CanDrop: () -> boolean,
	-- 0 to 1: how much of it there is. It grows in from `From` of its size (0.94 when not given: a tip under the hand
	-- that follows it from card to card) and rises the last LIFT px.
	Shown: () -> number,
	From: number?,
	-- Every UIScale over it, its own grow apart: its words are measured as they are drawn.
	Scale: () -> number,
	-- DROP pressed; the hand coming onto the tip and leaving it.
	OnDrop: (() -> ())?,
	-- In the trader robot's sell corner, what a copy sells for (nil elsewhere): DROP reads SELL and its price, gold, and
	-- a press is OnSell.
	SellPrice: (() -> number?)?,
	OnSell: (() -> ())?,
	OnHover: ((isHovered: boolean) -> ())?,
}

-- The bottom of a tip's words above its foot, its line `lineTall` px and its warning's row `warned` of the way in (0 to
-- 1), and the air between them and the foot (less under a warning).
local function wordsBottom(lineTall: number, warned: number): number
	return Layout.TIP_LINE_Y + lineTall + warned * (Layout.TIP_LINE_AIR + Layout.TIP_WARN)
end

local function footGap(warned: number): number
	return Layout.TIP_LINE_AIR + warned * (Layout.TIP_WARN_AIR - Layout.TIP_LINE_AIR)
end

-- How tall a tip is, with DROP or without, its line `lineTall` px, its warning's row `warned` and its foot `footed` of
-- the way in (0 to 1): a tip with no foot ends under its line (or its warning), with no empty row kept for one.
function Relics.TipHeight(canDrop: boolean, lineTall: number, warned: number, footed: number): number
	local words = wordsBottom(lineTall, warned) + footed * (footGap(warned) + Layout.TIP_FOOT)
	if canDrop then return words + Layout.TIP_GAP + Layout.TIP_DROP + Layout.TIP_PAD end
	return words + Layout.TIP_PAD
end

-- What a relic does, in its rarity's colours: its name and rarity, its line at its copies, a line under it and, on
-- one of the local player's own, DROP. It grows in from 0.94 and fades on `spec.Shown`; changing relic, its name
-- pops; each DROP pressed flashes and throws one ring. `props` place it.
function Relics.Tip(spec: TTipSpec, props: { [any]: any }): CanvasGroup
	-- What it says: `spec.Info`'s, or the relic's own, both off the card in this one derive. Two off one card can run out of
	-- order: an upgrade was read as a relic, and the error left the line stuck for the rest of the run.
	local info = derive(function(): Types.TTipInfo?
		local given = if spec.Info then spec.Info() else nil
		if given then return given end
		local current = spec.Relic()
		if not current then return nil end
		local look = rarityOf(current)
		return {
			Title = string.upper(current.Name),
			Tag = look.Text,
			Accent = look.Accent,
			IsInk = look.IsInk,
			Line = RelicsCore.Describe(current, spec.Copies(), Translate.T),
			Foot = "",
		}
	end)
	local title = derive(function(): string
		local current = info()
		return if current then current.Title else ""
	end)
	local accent = derive(function(): Color3
		local current = info()
		return if current then current.Accent else Palette.Grey
	end)
	local namePop, popName = Hand.Kick(0.16, 0.5)
	-- Telling of another thing, its words dip and come back rather than swapping in a frame.
	local swap, strikeSwap = Hand.Kick(0.22, 1)
	vide.effect(function()
		title()
		vide.untrack(function()
			popName(1)
			strikeSwap(1)
		end)
	end)
	local hand = Hand.React("Operate")
	local flash, strikeFlash = Hand.Kick(0.2, 1)
	local isOver = source(false)
	vide.effect(function()
		local over = isOver() or hand.IsHovered()
		vide.untrack(function()
			if spec.OnHover then spec.OnHover(over) end
		end)
	end)
	local hasDrop = derive(function(): boolean
		return spec.CanDrop()
	end)
	local sellPrice = derive(function(): number?
		return if spec.SellPrice then spec.SellPrice() else nil
	end)
	local dropKind = function(): string
		return if sellPrice() then "Gold" else "Pink"
	end
	-- os.clock SELL last read on the button: a press just after it turns back into DROP (the rest ending under the
	-- hand) was meant as a sale, and does nothing.
	local soldUntil = 0
	vide.effect(function()
		if sellPrice() then return end
		vide.untrack(function()
			soldUntil = os.clock() + 0.8
		end)
	end)
	-- The line's height, so the tip is as tall as its words: measured, as the tip may be switched off (TextBounds is not
	-- laid out then), at the size it is drawn at.
	local text = derive(function(): string
		local current = info()
		return if current then current.Line else ""
	end)
	local lineTall = derive(function(): number
		local room = Layout.TIP_WIDTH - 2 * Layout.TIP_PAD
		return Layout.TIP_LINE * Sentence.Lines(text(), room, Layout.TIP_LINES_MOST, spec.Scale())
	end)
	-- The height the tip is drawn at, eased to its words' (a longer line grows it rather than snapping it open).
	local tallShown = Hand.Spring(function(): number
		return lineTall()
	end, 0.1, 1)
	local function dipped(): number
		return 0.85 * swap()
	end
	-- Its warning (a pod's EXTRACT with the mission not done), kept as it goes so it fades on its own words.
	local warningText = source("")
	vide.effect(function()
		local current = info()
		local words = if current then current.Warning else nil
		vide.untrack(function()
			if words then warningText(words) end
		end)
	end)
	-- How far in its warning's row and its foot are (0 to 1): each eases its room open and shut.
	local warnShown = Hand.Spring(function(): number
		local current = info()
		return if current and current.Warning then 1 else 0
	end, 0.1, 1)
	local footShown = Hand.Spring(function(): number
		return if spec.Foot() == "" then 0 else 1
	end, 0.1, 1)
	local function warned(): number
		return math.clamp(warnShown(), 0, 1)
	end
	local function footed(): number
		return math.clamp(footShown(), 0, 1)
	end
	-- Faded ahead of its row closing, so the foot rising never runs through its words.
	local function warningFaded(): number
		local shown = warned()
		return 1 - (1 - dipped()) * shown * shown * shown
	end
	local warning = create("Frame")({
		Name = "Warning",
		Position = function()
			return UDim2.fromOffset(Layout.TIP_PAD, math.round(Layout.TIP_LINE_Y + tallShown() + Layout.TIP_LINE_AIR))
		end,
		Size = UDim2.new(1, -2 * Layout.TIP_PAD, 0, Layout.TIP_WARN),
		BackgroundTransparency = 1,
		Visible = function()
			return warned() > 0.01
		end,
		ZIndex = 3,
		Lettered.Picture({
			Name = "Picture",
			Picture = EIcons.Warning,
			Longest = Layout.TIP_WARN_ICON,
			LetterSize = Layout.TIP_WARN_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Palette.Gold,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, Layout.TIP_WARN_ICON / 2, 0.5, 0),
			ImageTransparency = warningFaded,
			ZIndex = 3,
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, Layout.TIP_WARN_ICON + Layout.TIP_WARN_GAP, 0.5, 0),
			Size = Layout.TIP_WARN_TEXT,
			MaxWidth = Layout.TIP_WIDTH - 2 * Layout.TIP_PAD - Layout.TIP_WARN_ICON - Layout.TIP_WARN_GAP,
			Color = Palette.Gold,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = warningFaded,
			Text = warningText,
			ZIndex = 3,
		}),
	})
	local line = create("TextLabel")({
		Name = "Line",
		Sentence.Props,
		TextSize = Layout.TIP_LINE,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = function()
			return UDim2.fromOffset(Layout.TIP_PAD + math.round(6 * swap()), Layout.TIP_LINE_Y)
		end,
		TextTransparency = dipped,
		Size = UDim2.new(1, -2 * Layout.TIP_PAD, 0, Layout.TIP_LINES_MOST * Layout.TIP_LINE),
		Text = function(): string
			return Sentence.Rich(text())
		end,
		ZIndex = 3,
	})

	return create("CanvasGroup")({
		Name = "RelicTip",
		BackgroundTransparency = 1,
		Size = function()
			return UDim2.fromOffset(
				Layout.TIP_WIDTH + 2 * Layout.TIP_PAD,
				Relics.TipHeight(hasDrop(), tallShown(), warned(), footed()) + 2 * Layout.TIP_PAD
			)
		end,
		GroupTransparency = function()
			return 1 - spec.Shown()
		end,
		Visible = function()
			return spec.Shown() > 0.01 and info() ~= nil
		end,
		props,
		-- Over the tip the hand stays on it, and a press stops here rather than shutting the screen. A tip over the world
		-- (NearTip) has none: a button under the mouse takes its wheel, and the camera would not zoom over it.
		if spec.OnHover
			then create("TextButton")({
				Name = "Sink",
				Position = UDim2.fromOffset(Layout.TIP_PAD, Layout.TIP_PAD),
				Size = UDim2.new(1, -2 * Layout.TIP_PAD, 1, -2 * Layout.TIP_PAD),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Selectable = false,
				Text = "",
				MouseEnter = function()
					isOver(true)
				end,
				MouseLeave = function()
					isOver(false)
				end,
			})
			else nil,
		create("Frame")({
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, math.round(Layout.TIP_LIFT * (1 - spec.Shown())))
			end,
			Size = UDim2.new(1, -2 * Layout.TIP_PAD, 1, -2 * Layout.TIP_PAD),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					local from = spec.From or 0.94
					return from + (1 - from) * Motion.Decelerate(spec.Shown())
				end,
			}),
			-- Its name on a plate in its rarity's colour, what it does on the dark under it (Survive a Million Monkeys' own
			-- split: the plate says how good at a glance, the dark keeps the sentence the brightest thing on the card).
			Components.Card({
				Accent = accent,
				Tint = 0.1,
				Edge = 2,
				Tall = true,
				Header = Layout.TIP_HEAD,
				GlowTransparency = 0.5,
			}, {
				Name = "Panel",
				Size = UDim2.fromScale(1, 1),
				-- Struck white as it comes to tell of another thing, and a light crosses it as it comes in.
				create("Frame")({
					Name = "HeadFlash",
					Position = UDim2.fromOffset(3, 3),
					Size = UDim2.new(1, -6, 0, Layout.TIP_HEAD),
					BackgroundColor3 = Palette.White,
					BackgroundTransparency = function(): number
						return 1 - 0.7 * math.clamp(swap(), 0, 1)
					end,
					BorderSizePixel = 0,
					ZIndex = 3,
					create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				}),
				create("Frame")({
					Name = "HeadLight",
					Position = UDim2.fromOffset(3, 3),
					Size = UDim2.new(1, -6, 0, Layout.TIP_HEAD),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 3,
					Components.Sheen(spec.Shown, 3, Layout.TIP_WIDTH / Layout.TIP_HEAD),
				}),
				create("Frame")({
					Name = "Name",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(Layout.TIP_PAD, 2 + Layout.TIP_HEAD / 2),
					Size = UDim2.fromOffset(
						Layout.TIP_WIDTH - 2 * Layout.TIP_PAD - Layout.TIP_TAG_ROOM,
						Layout.TIP_NAME
					),
					BackgroundTransparency = 1,
					ZIndex = 4,
					create("UIScale")({
						Scale = function()
							return 1 + 0.1 * namePop()
						end,
					}),
					Lettered.Words({
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromScale(0, 0.5),
						Size = Layout.TIP_NAME,
						MaxWidth = Layout.TIP_WIDTH - 2 * Layout.TIP_PAD - Layout.TIP_TAG_ROOM,
						Color = accent,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTransparency = dipped,
						-- A relic's or an upgrade's name, in capitals as the table holds it.
						Text = title,
						ZIndex = 4,
					}),
				}),
				-- Ink on the plate: a strong tag in the plate's own colour was lost on it.
				Components.Tag({
					Accent = accent,
					IsQuiet = true,
					Text = function()
						local current = info()
						return if current then current.Tag else ""
					end,
					Height = Layout.TIP_TAG,
					TextSize = Layout.TIP_TAG_TEXT,
					Pad = 11,
				}, {
					Name = "Rarity",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -Layout.TIP_PAD + 4, 0, 3 + Layout.TIP_HEAD / 2),
					ZIndex = 4,
				}),
				line,
				warning,
				label({
					Name = "Foot",
					Position = function()
						local shown = warned()
						return UDim2.fromOffset(
							Layout.TIP_PAD,
							math.round(wordsBottom(tallShown(), shown) + footGap(shown))
						)
					end,
					Size = UDim2.new(1, -2 * Layout.TIP_PAD, 0, Layout.TIP_FOOT),
					TextSize = Layout.TIP_FOOT,
					TextColor3 = function(): Color3
						return accent():Lerp(Palette.White, 0.35)
					end,
					TextTransparency = dipped,
					Text = spec.Foot,
					ZIndex = 3,
				}),
				Components.Button({
					Name = "Drop",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 1, -Layout.TIP_PAD - Layout.TIP_DROP / 2),
					Size = UDim2.new(1, -2 * Layout.TIP_PAD, 0, Layout.TIP_DROP),
					BackgroundTransparency = 1,
					Visible = hasDrop,
					ZIndex = 3,
					Activated = function()
						hand.Commit()
						strikeFlash(1)
						if sellPrice() then
							if spec.OnSell then spec.OnSell() end
						elseif spec.OnDrop and os.clock() >= soldUntil then
							spec.OnDrop()
						end
					end,
					hand.Events,
					create("UIScale")({ Scale = hand.Scale }),
					Components.Slab({
						Kind = dropKind,
						GlowTransparency = function()
							return 0.6 - 0.3 * hand.Light()
						end,
					}, {
						Name = "Slab",
						Size = UDim2.fromScale(1, 1),
						Hand.WashLayer(hand, 3, 6),
						Components.Sheen(hand.Glint, 3, Layout.TIP_WIDTH / Layout.TIP_DROP),
						-- The word alone: a down arrow is a picture to author at its angle (UI.md, "Rotation"), not the up
						-- one turned, whose light would come from below.
						Lettered.Tracked({
							Text = Translate.Mark("DROP"),
							Size = Layout.TIP_DROP_TEXT,
							Tracking = 2,
							Color = function(): Color3
								return Components.SlabColor(dropKind())
							end,
							ZIndex = 4,
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							TextTransparency = function(): number
								return if sellPrice() then 1 else 0
							end,
						}),
						create("TextLabel")({
							Name = "Sell",
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							TextSize = Layout.TIP_DROP_TEXT,
							FontFace = Font.Display,
							TextColor3 = Palette.White,
							AutoLocalize = false,
							Visible = function(): boolean
								return sellPrice() ~= nil
							end,
							Text = function(): string
								local price = sellPrice()
								if not price then return "" end
								return Translate.F("SELL  {price}", { price = `${Components.Commas(price)}` })
							end,
							ZIndex = 4,
						}),
						create("Frame")({
							Name = "Flash",
							Size = UDim2.fromScale(1, 1),
							BackgroundColor3 = Palette.White,
							BorderSizePixel = 0,
							ZIndex = 5,
							Visible = function()
								return flash() > 0.01
							end,
							BackgroundTransparency = function()
								local left = math.clamp(flash(), 0, 1)
								return 1 - 0.8 * left * left
							end,
							create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
						}),
					}),
				}),
			}),
		}),
	}) :: CanvasGroup
end

-- A copy thrown out of its card (`relic`, nil: none), dropping from `at` (its card's top left) and fading as it falls,
-- `elapsed` seconds in, laid over the rows.
function Relics.Ghost(relic: () -> TData.TRelic?, at: () -> Vector2, elapsed: () -> number): Frame
	local t = function(): number
		return Progress(elapsed(), 0, Timing.GHOST)
	end
	return create("Frame")({
		Name = "RelicGhost",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local fall = 90 * Motion.Accelerate(t())
			local from = at()
			return UDim2.fromOffset(math.round(from.X) + Layout.SIZE / 2, math.round(from.Y + fall) + Layout.SIZE / 2)
		end,
		Size = UDim2.fromOffset(Layout.SIZE, Layout.SIZE),
		BackgroundTransparency = 1,
		Visible = function()
			local progress = t()
			return relic() ~= nil and progress > 0 and progress < 1
		end,
		create("UIScale")({
			Scale = function()
				return 1 - 0.3 * t()
			end,
		}),
		Components.Picture(function()
			local current = relic()
			return if current then current.Icon else nil
		end, {
			Name = "Picture",
			Size = UDim2.fromScale(1, 1),
			ImageTransparency = function()
				return Motion.Accelerate(t())
			end,
		}),
	})
end

-- The tip over a relic lying on the floor, while its GRAB prompt is up: just over the relic's drawn top as the GRAB
-- plate stands just under its foot (WorldPrompt's placement), followed on the screen after the camera's step, and kept
-- inside the screen however close or tilted the camera is (looking down at one at the feet, the tip comes down to the
-- screen's top edge rather than leaving it). Its own ScreenGui, placed in viewport px as the plate's is, on the HUD's
-- scale; switched off while there is none.
function Relics.NearTip(state: Types.THudState): ScreenGui
	local nearRelic = state.Relics.Near
	local nearGood = state.Relics.NearGood
	-- Whatever's prompt is up: a stall's good, else a relic on the floor (one prompt shows at a time).
	local near = derive(function(): { At: Vector3, Around: number }?
		return nearGood() or nearRelic()
	end)
	-- Timed, never a spring: it comes in over NEAR_IN and goes over NEAR_OUT, from wherever it stood as it turned.
	local now = source(UiClock.Now())
	local stir = UiClock.Motion(now)
	local isShowing = false
	local movedAt, movedFrom = -math.huge, 0
	local function presence(t: number): number
		if isShowing then return movedFrom + (1 - movedFrom) * Progress(t, movedAt, Timing.NEAR_IN) end
		return movedFrom * (1 - Motion.Accelerate(Progress(t, movedAt, Timing.NEAR_OUT)))
	end
	vide.effect(function()
		local isUp = near() ~= nil
		vide.untrack(function()
			if isUp == isShowing then return end
			local t = UiClock.Now()
			movedFrom = presence(t)
			isShowing, movedAt = isUp, t
			stir(t + (if isUp then Timing.NEAR_IN else Timing.NEAR_OUT))
		end)
	end)
	local shown = derive(function(): number
		return presence(now())
	end)
	local last = source(NO_RELIC)
	local by = source("")
	local lastInfo = source(nil :: Types.TTipInfo?)
	local at = source(UDim2.fromScale(0.5, 0.5))
	local isOnScreen = source(false)
	local camera = Workspace.CurrentCamera
	local scale = source(Theme.HudScale(camera.ViewportSize.Y))
	local isBound = false
	local stepName = "RelicNearTip"
	-- The point it stands over, as drawn (nil while it is down: it stands over the next thing at once).
	local drawnTop: Vector3? = nil
	local tip: CanvasGroup? = nil

	vide.effect(function()
		local drop = near()
		local good = nearGood()
		local relicDrop = nearRelic()
		vide.untrack(function()
			if good then
				lastInfo(good.Info)
			elseif relicDrop then
				lastInfo(nil)
				last(relicDrop.Relic)
				by(relicDrop.By)
			end
			if drop and not isBound then
				isBound = true
				RunService:BindToRenderStep(
					stepName,
					Enum.RenderPriority.Camera.Value + 2,
					frameLabel(stepName, function(dt: number)
						local current = near()
						local view = Workspace.CurrentCamera
						if not current or not view then
							isOnScreen(false)
							return
						end
						local size = Theme.HudScale(view.ViewportSize.Y)
						scale(size)
						local box = if tip then tip.AbsoluteSize else Vector2.zero
						local edge = Layout.NEAR_EDGE * size
						local screen = view.ViewportSize
						-- From one thing to the next it glides across, as the prompt's plate under it does.
						local goal = current.At + Vector3.yAxis * current.Around
						local from = drawnTop
						drawnTop = if from then from:Lerp(goal, 1 - math.exp(-Timing.NEAR_GLIDE * dt)) else goal
						local top = view:WorldToViewportPoint(drawnTop :: Vector3)
						isOnScreen(top.Z > 0)
						if top.Z <= 0 then return end
						-- Its drawn size (its group's room round it included) keeps it inside the screen, under Roblox's
						-- top bar.
						local x = math.clamp(top.X, box.X / 2, math.max(screen.X - box.X / 2, box.X / 2))
						-- Never up under the wave plate, its countdown and the host's PAUSE (RestController/Panel).
						local least = math.max(GuiService.TopbarInset.Height + edge, Layout.NEAR_TOP * size)
						local y = math.max(top.Y - Layout.NEAR_GAP * size, box.Y + least)
						y = math.min(y, screen.Y - edge)
						at(UDim2.fromOffset(math.round(x), math.round(y)))
					end)
				)
			elseif not drop and isBound then
				isBound = false
				drawnTop = nil
				RunService:UnbindFromRenderStep(stepName)
			end
		end)
	end)

	tip = Relics.Tip({
		Relic = last,
		Info = lastInfo,
		Copies = function()
			return 1
		end,
		Foot = function()
			local info = lastInfo()
			if info then return info.Foot end
			local name = by()
			return if name == "" then "" else Translate.F("DROPPED BY {name}", { name = string.upper(name) })
		end,
		CanDrop = function()
			return false
		end,
		Shown = shown,
		From = Timing.NEAR_FROM,
		Scale = scale,
	}, {
		-- Its panel's foot on the point (its group stands TIP_PAD round it).
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(0, Layout.TIP_PAD),
	})

	return create("ScreenGui")({
		Name = "RelicNearTip",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = 1,
		Enabled = function()
			return shown() > 0.01
		end,
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = at,
			Size = UDim2.fromOffset(1, 1),
			BackgroundTransparency = 1,
			Visible = isOnScreen,
			create("UIScale")({ Scale = scale }),
			tip,
		}),
	}) :: ScreenGui
end

return Relics
