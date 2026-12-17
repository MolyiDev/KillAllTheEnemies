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
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local Types = require(script.Parent.Types)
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
	SIZE = 56,
	GAP = 5,
	LINES = 2,
	PAD_Y = 12,
	-- A row whose strip scrolls is this much taller, for its scrollbar under the cards.
	BAR_ROOM = 16,
	COUNT_TEXT = 18,
	COUNT_INSET = 3,
	RING_GROW = 22,
	-- The tip: its width, its padding, its words' places and sizes, DROP's height; how far it stands off the card or
	-- over the world prompt's plate.
	TIP_WIDTH = 440,
	TIP_PAD = 18,
	TIP_NAME_Y = 16,
	TIP_NAME = 28,
	TIP_TAG = 26,
	TIP_LINE_Y = 58,
	TIP_LINE = 21,
	-- The line's room until it is measured, the most it may take, and the air under it.
	TIP_LINE_HEIGHT = 26,
	TIP_LINE_MOST = 104,
	TIP_LINE_AIR = 10,
	TIP_FOOT = 18,
	TIP_DROP = 58,
	TIP_DROP_TEXT = 26,
	TIP_GAP = 10,
	-- Over a relic on the floor: the tip's foot this far over its drawn top, and never nearer the screen's edge than
	-- NEAR_EDGE.
	NEAR_GAP = 10,
	NEAR_EDGE = 12,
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
	DEAL_DELAY = 0.16,
	DEAL_STEP = 0.025,
	DEAL = 0.3,
	TIP = 0.12,
	GHOST = 0.6,
	-- The boost's glow breathes this often.
	BOOST_BREATH = 0.9,
})

-- How much bigger a copy's punch and a deed's bump make a card at their height; how far a copy thrown out sinks it.
local ADDED_PUNCH = 0.28
local FIRED_PUNCH = 0.14
local DROPPED_SINK = 0.18
-- A Blood Moon's red, on every card's glow and count while it lasts.
local BOOST_RED = Color3.fromRGB(255, 52, 64)
-- The recharge's shade over a card.
local SHADE = Color3.fromRGB(8, 6, 18)
local NO_RELIC: TData.TRelic? = nil

-- A tip's line's height by its words, measured once each.
local lineHeights: { [string]: number } = {}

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

local function rarityOf(relic: TData.TRelic)
	return Theme.RaritiesByNumber[relic.Rarity] or Theme.Rarities.Common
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
		return Motion.OutBack(spec.Dealt()) * arrive * (hand.Scale() + added + fired + picked - sunk)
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
		label({
			Name = "Copies",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -Layout.COUNT_INSET, 0, Layout.COUNT_INSET - 1),
			Size = UDim2.new(1, 0, 0, Layout.COUNT_TEXT),
			TextSize = Layout.COUNT_TEXT,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextStrokeTransparency = 0.2,
			TextColor3 = function(): Color3
				return if isBoosted() then BOOST_RED else Palette.White
			end,
			Text = function()
				local copies = slot.Copies()
				return if copies > 1 then `x{copies}` else ""
			end,
			ZIndex = 3,
		}),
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
	-- "DROPPED BY MOLYI"), whether it has DROP.
	Relic: () -> TData.TRelic?,
	Copies: () -> number,
	Foot: () -> string,
	CanDrop: () -> boolean,
	-- 0 to 1: how much of it there is.
	Shown: () -> number,
	-- DROP pressed; the hand coming onto the tip and leaving it.
	OnDrop: (() -> ())?,
	OnHover: ((isHovered: boolean) -> ())?,
}

-- How tall a tip is, with DROP or without, its line `lineTall` px.
function Relics.TipHeight(canDrop: boolean, lineTall: number): number
	local words = Layout.TIP_LINE_Y + lineTall + Layout.TIP_LINE_AIR + Layout.TIP_FOOT
	if canDrop then return words + Layout.TIP_GAP + Layout.TIP_DROP + Layout.TIP_PAD end
	return words + Layout.TIP_PAD
end

-- What a relic does, in its rarity's colours: its name and rarity, its line at its copies, a line under it and, on
-- one of the local player's own, DROP. It grows in from 0.94 and fades on `spec.Shown`; changing relic, its name
-- pops; each DROP pressed flashes and throws one ring. `props` place it.
function Relics.Tip(spec: TTipSpec, props: { [any]: any }): CanvasGroup
	local relic = derive(function(): TData.TRelic?
		return spec.Relic()
	end)
	local accent = derive(function(): Color3
		local current = relic()
		return if current then rarityOf(current).Accent else Palette.Grey
	end)
	local namePop, popName = Hand.Kick(0.16, 0.5)
	vide.effect(function()
		relic()
		vide.untrack(function()
			popName(1)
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
	-- The line's height (one line to four), so the tip is as tall as its words: measured at 1080's px by its words, as
	-- the tip may be switched off (TextBounds is not laid out then) and drawn under a UIScale.
	local text = derive(function(): string
		local current = relic()
		return if current then RelicsCore.Describe(current, spec.Copies()) else ""
	end)
	local lineTall = source(Layout.TIP_LINE_HEIGHT)
	vide.effect(function()
		local words = text()
		vide.untrack(function()
			local known = lineHeights[words]
			if known then
				lineTall(known)
				return
			end
			if words == "" then return end
			task.spawn(function()
				local params = Instance.new("GetTextBoundsParams")
				params.Text = words
				params.Font = Font.Medium
				params.Size = math.max(1, Layout.TIP_LINE - TextSizeBoost())
				params.Width = Layout.TIP_WIDTH - 2 * Layout.TIP_PAD
				local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
				params:Destroy()
				if not isMeasured then return end
				local tall = math.clamp(math.ceil(bounds.Y), Layout.TIP_LINE, Layout.TIP_LINE_MOST)
				lineHeights[words] = tall
				if vide.untrack(text) == words then lineTall(tall) end
			end)
		end)
	end)
	local line = label({
		Name = "Line",
		Position = UDim2.fromOffset(Layout.TIP_PAD, Layout.TIP_LINE_Y),
		Size = UDim2.new(1, -2 * Layout.TIP_PAD, 0, Layout.TIP_LINE_MOST),
		TextSize = Layout.TIP_LINE,
		TextWrapped = true,
		FontFace = Font.Medium,
		TextColor3 = Palette.Lavender,
		Text = text,
		ZIndex = 3,
	})

	return create("CanvasGroup")({
		Name = "RelicTip",
		BackgroundTransparency = 1,
		Size = function()
			return UDim2.fromOffset(
				Layout.TIP_WIDTH + 2 * Layout.TIP_PAD,
				Relics.TipHeight(hasDrop(), lineTall()) + 2 * Layout.TIP_PAD
			)
		end,
		GroupTransparency = function()
			return 1 - spec.Shown()
		end,
		Visible = function()
			return spec.Shown() > 0.01 and relic() ~= nil
		end,
		props,
		-- Over the tip the hand stays on it, and a press stops here rather than shutting the screen.
		create("TextButton")({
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
		}),
		create("Frame")({
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, -math.round(8 * (1 - spec.Shown())))
			end,
			Size = UDim2.new(1, -2 * Layout.TIP_PAD, 1, -2 * Layout.TIP_PAD),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					return 0.94 + 0.06 * Motion.Decelerate(spec.Shown())
				end,
			}),
			-- No line inset round its face (the user): a tip is a card of words, not a window.
			Components.Panel({ Stroke = accent, Glow = accent, GlowTransparency = 0.55, HasInsetLine = false }, {
				Name = "Panel",
				Size = UDim2.fromScale(1, 1),
				label({
					Name = "Name",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(Layout.TIP_PAD, Layout.TIP_NAME_Y + Layout.TIP_NAME / 2),
					Size = UDim2.new(1, -2 * Layout.TIP_PAD - 130, 0, Layout.TIP_NAME),
					TextSize = Layout.TIP_NAME,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = function()
						local current = relic()
						return if current then string.upper(current.Name) else ""
					end,
					ZIndex = 3,
					create("UIScale")({
						Scale = function()
							return 1 + 0.08 * namePop()
						end,
					}),
				}),
				Components.Tag({
					Accent = accent,
					Text = function()
						local current = relic()
						return if current then rarityOf(current).Text else ""
					end,
					IsInk = function()
						local current = relic()
						return if current then rarityOf(current).IsInk else true
					end,
					Height = Layout.TIP_TAG,
					TextSize = 18,
					Pad = 10,
				}, {
					Name = "Rarity",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -Layout.TIP_PAD, 0, Layout.TIP_NAME_Y + 1),
					ZIndex = 3,
				}),
				line,
				label({
					Name = "Foot",
					Position = function()
						return UDim2.fromOffset(Layout.TIP_PAD, Layout.TIP_LINE_Y + lineTall() + Layout.TIP_LINE_AIR)
					end,
					Size = UDim2.new(1, -2 * Layout.TIP_PAD, 0, Layout.TIP_FOOT),
					TextSize = Layout.TIP_FOOT,
					FontFace = Font.DisplayBold,
					TextColor3 = accent,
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
						if spec.OnDrop then spec.OnDrop() end
					end,
					hand.Events,
					create("UIScale")({ Scale = hand.Scale }),
					Components.Slab({
						Kind = "Pink",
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
						Components.Tracked("DROP", Layout.TIP_DROP_TEXT, 2, Font.Display, {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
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
	local near = state.Relics.Near
	local shown = Hand.Spring(function(): number
		return if near() then 1 else 0
	end, Timing.TIP, 1)
	local last = source(NO_RELIC)
	local by = source("")
	local at = source(UDim2.fromScale(0.5, 0.5))
	local isOnScreen = source(false)
	local camera = Workspace.CurrentCamera
	local scale = source(Theme.HudScale(camera.ViewportSize.Y))
	local isBound = false
	local stepName = "RelicNearTip"
	local tip: CanvasGroup? = nil

	vide.effect(function()
		local drop = near()
		vide.untrack(function()
			if drop then
				last(drop.Relic)
				by(drop.By)
			end
			if drop and not isBound then
				isBound = true
				RunService:BindToRenderStep(
					stepName,
					Enum.RenderPriority.Camera.Value + 2,
					frameLabel(stepName, function()
						local current = near()
						local view = Workspace.CurrentCamera
						if not current or not view then
							isOnScreen(false)
							return
						end
						local size = Theme.HudScale(view.ViewportSize.Y)
						scale(size)
						local top = view:WorldToViewportPoint(current.At + Vector3.yAxis * current.Around)
						isOnScreen(top.Z > 0)
						if top.Z <= 0 then return end
						-- Its drawn size (its group's room round it included) keeps it inside the screen, under Roblox's
						-- top bar.
						local box = if tip then tip.AbsoluteSize else Vector2.zero
						local edge = Layout.NEAR_EDGE * size
						local screen = view.ViewportSize
						local x = math.clamp(top.X, box.X / 2, math.max(screen.X - box.X / 2, box.X / 2))
						local y = math.max(top.Y - Layout.NEAR_GAP * size, box.Y + GuiService.TopbarInset.Height + edge)
						y = math.min(y, screen.Y - edge)
						at(UDim2.fromOffset(math.round(x), math.round(y)))
					end)
				)
			elseif not drop and isBound then
				isBound = false
				RunService:UnbindFromRenderStep(stepName)
			end
		end)
	end)

	tip = Relics.Tip({
		Relic = last,
		Copies = function()
			return 1
		end,
		Foot = function()
			local name = by()
			return if name == "" then "" else `DROPPED BY {string.upper(name)}`
		end,
		CanDrop = function()
			return false
		end,
		Shown = shown,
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
