--!nonstrict
-- The free rewards screen, in the lobby panels' look: the prize across the top (the SCAR on its rays, plus its Gems,
-- the steps' count and the claim slab) and a card a step under it, numbered, each with what it pays and its button.
-- The world dims, the panel drops in, the title slides in, the rule draws out and the prize and the step cards are
-- dealt in one wave. A step claimed flashes its card, throws a ring, slaps a tick on it and lights its notch on the
-- prize's count; the last one lights the prize, which bursts its rays and turns the gun round once as it is claimed.
-- Closed by EXIT or a click on the dim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local DetailParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DetailParts)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local FreeRewardsCore = require(ReplicatedStorage.Shared.Core.FreeRewardsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local Backdrop = require(script.Parent.Parent.ShopController.Backdrop)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local STEPS = FreeRewardsCore.STEPS
local GRAND = FreeRewardsCore.GRAND

-- Px at 1080, from the panel's top left unless said otherwise. The panel is laid out at the level rewards' place and
-- moved up into the middle of the room it has (PANELS_BOTTOM).
local Layout = table.freeze({
	PANEL = Vector2.new(301, 169),
	-- Where every lobby screen's panel ends, 23 over EXIT (ExitButton).
	PANELS_BOTTOM = 940,
	WIDTH = 1318,
	-- Taller than the level rewards' (772): the step cards' brackets stay clear of the panel's inset line.
	HEIGHT = 790,
	TITLE_ROW = Vector2.new(32, 48),
	RULE = Vector2.new(31, 96),
	RULE_WIDTH = 1256,
	-- The prize's card, and inside it (from its own top left): the gun's box and middle, its name, the plus, the Gems
	-- pile and its words, and the claim column's middle line with its title, notches and slab.
	PRIZE = Vector2.new(31, 122),
	PRIZE_SIZE = Vector2.new(1256, 284),
	GUN_MIDDLE = Vector2.new(270, 118),
	GUN_BOX = Vector2.new(470, 210),
	GUN_LEAN = 8,
	-- The card's edge, inside which its backdrop is drawn (the shop cards').
	PRIZE_EDGE = 3,
	GUN_NAME_Y = 240,
	NAME_TEXT = 44,
	PLUS = Vector2.new(540, 130),
	PLUS_TEXT = 72,
	GEMS_MIDDLE = Vector2.new(690, 112),
	GEMS_PICTURE = 170,
	GEMS_TEXT_Y = 240,
	COLUMN_X = 1035,
	COLUMN_TITLE_Y = 52,
	NOTCHES_Y = 108,
	NOTCH = Vector2.new(82, 40),
	NOTCH_GAP = 10,
	NOTCH_PICTURE = 26,
	COUNT_Y = 150,
	COUNT_TEXT = 26,
	CLAIM_Y = 218,
	CLAIM_SIZE = Vector2.new(360, 78),
	-- The line between the prize and the steps.
	MESSAGE_Y = 426,
	MESSAGE_TEXT = 22,
	-- The step cards: the first's top left, their size and the gap between them; inside one, its number, picture,
	-- title, how-to, Gems tag and button middles. The gap and the button's room inside its card are UI.md's bracket
	-- check ("Brackets, picked and side by side"): a card's pop (POP_BY) and an Operate button's press reach 13 and 15
	-- px, so 26 between the cards, 36 from the button to its card's sides and 24 under it.
	STEP = Vector2.new(32, 448),
	STEP_SIZE = Vector2.new(294, 308),
	STEP_GAP = 26,
	NUMBER = Vector2.new(30, 30),
	NUMBER_SIZE = 40,
	NUMBER_TEXT = 26,
	PICTURE_Y = 62,
	PICTURE = 92,
	STEP_TITLE_Y = 128,
	STEP_TITLE_TEXT = 28,
	HOW_Y = 158,
	HOW_TEXT = 20,
	TAG_Y = 194,
	TAG_HEIGHT = 34,
	TAG_TEXT = 24,
	TAG_GEM = 26,
	BUTTON_Y = 258,
	BUTTON_SIZE = Vector2.new(222, 52),
	-- The tick slapped onto a claimed card, over its picture.
	STAMP = 52,
	STAMP_AT = Vector2.new(262, 34),
	-- The room round a piece inside the group that fades it, for glows, brackets and the ring (a CanvasGroup clips).
	MARGIN = 48,
	-- How far a claimed card's ring reaches past its edge.
	RING_REACH = 26,
})

local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = Shared.DIM,
	SETTLED = 1.6,
	TITLE_DELAY = Shared.TITLE_DELAY,
	PRIZE_DELAY = ScreenMotion.Deal(0, 1),
	PIECE = Shared.DEAL,
	PIECE_FADE = Shared.FADE,
	PIECE_DROP = Shared.PIECE_DROP,
	SHEEN = Shared.SHEEN,
	-- A claimed step: its card's flash, ring and pop, the tick's slap (from STAMP_FROM times its size, turned), and its
	-- notch on the prize lighting once the Gems are off.
	FLASH = 0.35,
	RING = 0.55,
	POP = 0.3,
	POP_BY = 0.03,
	STAMP = 0.42,
	STAMP_FROM = 2.2,
	STAMP_TURN = -24,
	NOTCH_DELAY = 0.25,
	NOTCH = 0.35,
	-- A press turned down shakes its piece this many px for this long.
	SHAKE = 10,
	SHAKE_SECONDS = 0.4,
	-- The idle: a step not done bobs its picture, the prize ready breathes its glow and catches the light now and then,
	-- the gun bobs on its rays.
	BOB_PERIOD = 2.4,
	BOB_PX = 4,
	CALL_PERIOD = 2.6,
	GLOW_PERIOD = 1.3,
	GUN_BOB_PX = 6,
	GUN_BOB_PERIOD = 3.2,
	-- The like asked for: its picture wiggles until it is pressed again.
	WIGGLE_RATE = 2.2,
	WIGGLE_DEG = 9,
	-- The prize claimed: the gun turns round once and swells, the card flashes and throws its ring.
	GUN_SPIN = 1.1,
	GUN_SWELL = 0.22,
	-- ONLY HERE slaps in once the prize is this far faded in (the daily rewards' day 7 ribbon's).
	RIBBON_SHOWN = 0.35,
	-- A new line under the prize lands from a little big.
	MESSAGE_POP = 0.24,
	MESSAGE_GROW = 0.22,
})

-- Each step's picture and accent.
local STEP_LOOKS = table.freeze({
	Like = { Picture = EIcons.ThumbsUp, Accent = Palette.Green },
	Favorite = { Picture = EIcons.Star, Accent = Palette.Gold },
	Notify = { Picture = EIcons.Bell, Accent = Palette.Pink },
	Group = { Picture = EIcons.Squad, Accent = Palette.Steel },
})
local RED = Color3.fromRGB(255, 72, 88)
local MESSAGE_COLORS = table.freeze({
	Hint = Palette.Lavender,
	Bad = RED,
	Good = Palette.Green,
})

local FreeRewardsUI = {}

FreeRewardsUI.LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 3,
		props,
	})
end

-- The steps claimed, the prize left out. Reads sources.
local function doneCount(state: Types.TFreeRewardsState): number
	local count = 0
	for _, step in state.Steps do
		if step.Status() == "Done" then
			count += 1
		end
	end
	return count
end

-- An outline of `accent` thrown off a piece `size` px big as `ring` runs 0 to 1: it grows by px on every side, never
-- by a scale, so a wide piece's echo stays even round it.
local function echo(size: Vector2, accent: any, ring: () -> number, zIndex: number): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local reach = math.round(2 * Layout.RING_REACH * Motion.Decelerate(ring()))
			return UDim2.fromOffset(size.X + reach, size.Y + reach)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			local t = ring()
			return t > 0 and t < 1
		end,
		ZIndex = zIndex,
		create("UICorner")({ CornerRadius = UDim.new(0, 12) }),
		create("UIStroke")({
			Color = accent,
			Thickness = function()
				return 4 * (1 - ring()) + 1
			end,
			Transparency = function()
				return Motion.Out(ring())
			end,
		}),
	})
end

-- A white wash over a piece, fading as `flash` runs 1 to 0.
local function flashLayer(flash: () -> number, zIndex: number, cornerPx: number): Frame
	return create("Frame")({
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		BackgroundTransparency = function()
			return 1 - 0.85 * flash()
		end,
		Visible = function()
			return flash() > 0.01
		end,
		ZIndex = zIndex,
		create("UICorner")({ CornerRadius = UDim.new(0, cornerPx) }),
	})
end

-- One step's card: its number, picture, title, how-to, Gems and button. Returns the card's group and the glyph its
-- Gems fly from.
local function stepCard(
	state: Types.TFreeRewardsState,
	actions: Types.TFreeRewardsActions,
	index: number,
	corner: Vector2,
	arrival: (delay: number) -> (() -> number, () -> number)
): (CanvasGroup, ImageLabel)
	local step = STEPS[index]
	local look = STEP_LOOKS[step.Key]
	local stepState = state.Steps[index]
	local size = Layout.STEP_SIZE
	local now = state.Now
	local breath = state.Breath

	local isDone = derive(function(): boolean
		return stepState.Status() == "Done"
	end)
	local isLive = derive(function(): boolean
		local status = stepState.Status()
		return status == "Go" or status == "Ready"
	end)
	local hand = Hand.React("Operate", isLive)
	local away, faded = arrival(ScreenMotion.Deal(0, 2, index))
	local since = function(seconds: number, delay: number?): () -> number
		return function(): number
			return Progress(now(), stepState.DoneAt(), seconds, delay)
		end
	end
	local flash = function(): number
		return 1 - Motion.Out(since(Timing.FLASH)())
	end
	local ring = since(Timing.RING)
	local stamp = since(Timing.STAMP)
	local shake = function(): number
		local at = stepState.NudgedAt()
		return Timing.SHAKE * Motion.Shake(Progress(now(), at, Timing.SHAKE_SECONDS), at)
	end
	-- The prize's nudge calls the steps still to do.
	local call = function(): number
		if isDone() then return 0 end
		return Motion.Bump(Progress(now(), state.GrandNudgedAt(), 0.45, 0.05 * (index - 1)))
	end
	local pop = function(): number
		return Motion.Bump(since(Timing.POP)())
	end
	local bob = function(): number
		if isDone() then return 0 end
		return Timing.BOB_PX * math.sin((breath() + 0.6 * index) * 2 * math.pi / Timing.BOB_PERIOD)
	end
	-- A claim open after a rejoin (the like's, the notifications') calls for its press.
	local wiggle = function(): number
		if stepState.Status() ~= "Ready" then return 0 end
		return Timing.WIGGLE_DEG * math.sin(breath() * 2 * math.pi * Timing.WIGGLE_RATE)
	end
	local dots = function(): string
		return string.rep(".", 1 + math.floor(breath() * 3) % 3)
	end

	local buttonKind = derive(function(): string
		local status = stepState.Status()
		if status == "Done" or status == "Asked" then return "Off" end
		if status == "Ready" then return "Gold" end
		if status == "Waiting" then return "Steel" end
		return "Go"
	end)
	local buttonGlyph = function(): string?
		local status = stepState.Status()
		if status == "Done" then return EIcons.Check end
		if status == "Ready" then return EIcons.GiftBox end
		if status == "Asked" then return EIcons.Replay end
		return nil
	end
	local howWords = function(): string
		local status = stepState.Status()
		if status == "Asked" then return "COME BACK TO CLAIM" end
		if status == "Ready" then return "WELCOME BACK!" end
		return step.How
	end
	local buttonWord = function(): string
		local status = stepState.Status()
		if status == "Done" then return "CLAIMED" end
		if status == "Ready" then return "CLAIM" end
		if status == "Asked" then return "REJOIN" end
		if status == "Waiting" then return Translate.T("WAIT") .. dots() end
		return step.Go
	end

	local gemGlyph: ImageLabel = nil
	-- The step's number on its slab, lettered in the slab's colour.
	local numberKind = "Violet"
	local numberColor = Components.SlabColor(numberKind)
	-- The step's Gems lettered in gold, a gem before them.
	local gemsFade = function(): number
		return if isDone() then 0.5 else 0
	end
	local tag = create("Frame")({
		Name = "Gems",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(size.X / 2, Layout.TAG_Y),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
		Lettered.Picture({
			Picture = EIcons.Gem,
			Longest = Layout.TAG_GEM,
			LetterSize = Layout.TAG_TEXT,
			Color = Palette.Gold,
			ImageTransparency = gemsFade,
			LayoutOrder = 1,
			ZIndex = 4,
		}),
		Lettered.Words({
			Text = `+{Components.Commas(step.Gems)}`,
			IsVerbatim = true,
			Size = Layout.TAG_TEXT,
			Color = Palette.Gold,
			TextTransparency = gemsFade,
			LayoutOrder = 2,
			ZIndex = 4,
		}),
	})
	-- Where the Gems fly from: the tag's middle (its glyph is laid out inside it).
	gemGlyph = create("ImageLabel")({
		Name = "GemsFrom",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(size.X / 2, Layout.TAG_Y),
		Size = UDim2.fromOffset(Layout.TAG_HEIGHT, Layout.TAG_HEIGHT),
		BackgroundTransparency = 1,
		ImageTransparency = 1,
	})

	local button = Components.Button({
		Name = "Button",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(size.X / 2, Layout.BUTTON_Y),
		Size = UDim2.fromOffset(Layout.BUTTON_SIZE.X, Layout.BUTTON_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Activated = function()
			hand.Commit()
			actions.Press(index)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return hand.Scale() * (1 + 0.12 * call())
			end,
		}),
		Components.Slab({
			Kind = buttonKind,
			-- No inset line: on a button this small it crowded the word.
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 4, 3),
			Components.Sheen(hand.Glint, 4),
			DetailParts.SlabWords({ Glyph = buttonGlyph, Word = buttonWord, Kind = buttonKind }, { ZIndex = 5 }),
		}),
	})

	local group = create("CanvasGroup")({
		Name = `Step{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				corner.X + size.X / 2 + math.round(shake()),
				corner.Y + size.Y / 2 - math.round(Timing.PIECE_DROP * away())
			)
		end,
		Size = UDim2.fromOffset(size.X + 2 * Layout.MARGIN, size.Y + 2 * Layout.MARGIN),
		BackgroundTransparency = 1,
		GroupTransparency = faded,
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return 1 + Timing.POP_BY * pop()
			end,
		}),
		create("Frame")({
			Name = "Holder",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			echo(size, look.Accent, ring, 1),
			Components.Card({
				Accent = look.Accent,
				Tint = function()
					return if isDone() then 0.15 else 0.35
				end,
				-- Open under the hand only: a closed outline would read as picked.
				Brackets = hand.Rise,
			}, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				flashLayer(flash, 8, 10),
				-- The step's number on its own small slab in the corner.
				Components.Slab({ Kind = numberKind }, {
					Name = "Number",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.NUMBER.X, Layout.NUMBER.Y),
					Size = UDim2.fromOffset(Layout.NUMBER_SIZE, Layout.NUMBER_SIZE),
					ZIndex = 4,
					Lettered.Words({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = Layout.NUMBER_TEXT,
						Color = numberColor,
						IsVerbatim = true,
						Text = tostring(index),
						ZIndex = 5,
					}),
				}),
				Components.Picture(look.Picture, {
					Name = "Picture",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						return UDim2.fromOffset(size.X / 2, Layout.PICTURE_Y + math.round(bob()))
					end,
					Size = Components.PictureBox(Layout.PICTURE),
					Rotation = wiggle,
					ImageColor3 = look.Tint or Palette.White,
					ImageTransparency = function()
						return if isDone() then 0.35 else 0
					end,
					ZIndex = 4,
					create("UIScale")({
						Scale = function()
							return (1 + 0.25 * pop()) * (1 + 0.15 * call())
						end,
					}),
				}),
				Lettered.Words({
					Name = "Title",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(size.X / 2, Layout.STEP_TITLE_Y),
					Size = Layout.STEP_TITLE_TEXT,
					MaxWidth = size.X - 24,
					Color = look.Accent,
					Text = step.Title,
					ZIndex = 4,
				}),
				label({
					Name = "How",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(size.X / 2, Layout.HOW_Y),
					Size = UDim2.fromOffset(size.X - 24, Layout.HOW_TEXT),
					Text = howWords,
					-- Fitted to the card in the player's language.
					TextSize = TextFit.Fit(howWords, Layout.HOW_TEXT, size.X - 24),
					TextColor3 = function()
						local status = stepState.Status()
						return if status == "Asked" or status == "Ready" then Palette.Gold else Palette.Lavender
					end,
					ZIndex = 4,
				}),
				tag,
				gemGlyph,
				button,
				-- The tick slapped on as it is claimed, and left there.
				Components.Picture(EIcons.Check, {
					Name = "Stamp",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.STAMP_AT.X, Layout.STAMP_AT.Y),
					Size = Components.PictureBox(Layout.STAMP),
					ImageColor3 = Palette.Green,
					Rotation = function()
						return Timing.STAMP_TURN * (1 - Motion.OutBack(stamp()))
					end,
					ImageTransparency = function()
						if not isDone() then return 1 end
						return 1 - Motion.Out(math.min(stamp() * 3, 1))
					end,
					Visible = isDone,
					ZIndex = 7,
					create("UIScale")({
						Scale = function()
							return 1 + (Timing.STAMP_FROM - 1) * (1 - Motion.OutBack(stamp()))
						end,
					}),
				}),
			}),
		}),
	})

	return group, gemGlyph
end

-- The prize's claim slab: locked (grey, the lock) until every step is done, then gold, breathing and catching the
-- light, CLAIMED once it is.
local function claimButton(
	state: Types.TFreeRewardsState,
	actions: Types.TFreeRewardsActions,
	isReady: () -> boolean
): TextButton
	local now = state.Now
	local breath = state.Breath
	local hand = Hand.React("Operate", function()
		return isReady() and not state.IsGrandDone() and not state.IsGrandWaiting()
	end)
	local shake = function(): number
		local at = state.GrandNudgedAt()
		return Timing.SHAKE * Motion.Shake(Progress(now(), at, Timing.SHAKE_SECONDS), at)
	end
	local readyRing = function(): number
		return Progress(now(), state.ReadyAt(), Timing.RING)
	end
	-- The light crossing it every CALL_PERIOD while it waits to be claimed.
	local call = function(): number
		if not isReady() or state.IsGrandDone() then return 1 end
		return ((breath() - state.ReadyAt()) % Timing.CALL_PERIOD) / Timing.SHEEN
	end
	local pulse = function(): number
		if not isReady() or state.IsGrandDone() then return 0 end
		return 0.5 + 0.5 * math.sin(breath() * 2 * math.pi / Timing.GLOW_PERIOD)
	end
	local grandKind = derive(function(): string
		if state.IsGrandDone() then return "Go" end
		if state.IsGrandWaiting() then return "Steel" end
		return if isReady() then "Gold" else "Off"
	end)

	return Components.Button({
		Name = "Claim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.COLUMN_X + math.round(shake()), Layout.CLAIM_Y)
		end,
		Size = UDim2.fromOffset(Layout.CLAIM_SIZE.X, Layout.CLAIM_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Activated = function()
			hand.Commit()
			actions.Press(GRAND)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return hand.Scale() * (1 + 0.04 * pulse())
			end,
		}),
		echo(Layout.CLAIM_SIZE, Palette.Gold, readyRing, 4),
		Components.Slab({
			Kind = grandKind,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light() - 0.25 * pulse()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 4, 3),
			Components.Sheen(Hand.Sheen(hand, call), 4, Layout.CLAIM_SIZE.X / Layout.CLAIM_SIZE.Y),
			DetailParts.SlabWords({
				Glyph = function(): string?
					if state.IsGrandDone() then return EIcons.Check end
					if state.IsGrandWaiting() then return nil end
					return if isReady() then EIcons.GiftBox else EIcons.Lock
				end,
				Word = function(): string
					if state.IsGrandDone() then return "CLAIMED" end
					if state.IsGrandWaiting() then
						return Translate.T("WAIT") .. string.rep(".", 1 + math.floor(breath() * 3) % 3)
					end
					return if isReady() then "CLAIM" else "LOCKED"
				end,
				Kind = grandKind,
			}, { ZIndex = 5 }),
		}),
	}) :: TextButton
end

-- The prize's count: a tile a step, carrying its step's picture: a dark plate with the picture dimmed until the step
-- is done, then the green slab fills in over it with a pop, a flash and a ring as it lights. Once every one is lit
-- and the prize still waits, the light runs across them one after another.
local function notches(state: Types.TFreeRewardsState, isReady: () -> boolean): Frame
	local count = #STEPS
	local width = count * Layout.NOTCH.X + (count - 1) * Layout.NOTCH_GAP
	local children = {}
	for index, stepState in state.Steps do
		local look = STEP_LOOKS[STEPS[index].Key]
		local since = function(seconds: number): number
			return Progress(state.Now(), stepState.DoneAt(), seconds, Timing.NOTCH_DELAY)
		end
		local lit = function(): number
			if stepState.Status() ~= "Done" then return 0 end
			if stepState.DoneAt() == -math.huge then return 1 end
			return Motion.Out(since(Timing.NOTCH))
		end
		local pop = function(): number
			if stepState.DoneAt() == -math.huge then return 0 end
			return Motion.Bump(since(Timing.NOTCH))
		end
		local flash = function(): number
			if stepState.DoneAt() == -math.huge then return 0 end
			local t = since(Timing.FLASH)
			return if t <= 0 then 0 else 1 - Motion.Out(t)
		end
		local ring = function(): number
			return since(Timing.RING)
		end
		-- Every lit tile catching the light in turn while the prize waits.
		local call = function(): number
			if not isReady() or state.IsGrandDone() then return 1 end
			local into = (state.Breath() - state.ReadyAt()) % Timing.CALL_PERIOD - 0.08 * (index - 1)
			return math.clamp(into / Timing.SHEEN, 0, 1)
		end
		local size = Layout.NOTCH

		children[index] = create("Frame")({
			Name = `Notch{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset((index - 1) * (size.X + Layout.NOTCH_GAP) + size.X / 2, size.Y / 2),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					return 1 + 0.18 * pop()
				end,
			}),
			echo(size, Palette.Green, ring, 3),
			Components.DarkPlate({}, {
				Name = "Plate",
				Size = UDim2.fromScale(1, 1),
				ZIndex = 3,
			}),
			create("CanvasGroup")({
				Name = "Lit",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				GroupTransparency = function()
					return 1 - lit()
				end,
				Visible = function()
					return lit() > 0
				end,
				ZIndex = 4,
				Components.Slab({ Kind = "Go" }, {
					Name = "Slab",
					Size = UDim2.fromScale(1, 1),
					Components.Sheen(call, 4, size.X / size.Y),
				}),
			}),
			flashLayer(flash, 6, 6),
			Components.Picture(look.Picture, {
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.NOTCH_PICTURE),
				ImageColor3 = function()
					local full = look.Tint or Palette.White
					return Color3.fromRGB(130, 122, 162):Lerp(full, lit())
				end,
				ImageTransparency = function()
					return 0.3 * (1 - lit())
				end,
				ZIndex = 7,
				create("UIScale")({
					Scale = function()
						return 1 + 0.35 * pop()
					end,
				}),
			}),
		})
	end

	return create("Frame")({
		Name = "Notches",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.COLUMN_X, Layout.NOTCHES_Y),
		Size = UDim2.fromOffset(width, Layout.NOTCH.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		children,
	})
end

-- The screen, built once. Returns its pieces, each step's Gems glyph (where its Gems fly from) and the prize's.
function FreeRewardsUI.Build(
	state: Types.TFreeRewardsState,
	actions: Types.TFreeRewardsActions
): ({ Instance }, { ImageLabel }, ImageLabel, Frame)
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Timing.SETTLED)
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed())
	end)
	local function since(delay: number, seconds: number): () -> number
		return derive(function(): number
			if not state.IsOpen() then return 1 end
			return Progress(elapsed(), delay, seconds)
		end)
	end
	local function arrival(delay: number): (() -> number, () -> number)
		local moved = since(delay, Timing.PIECE)
		local faded = since(delay, Timing.PIECE_FADE)
		return function(): number
			return 1 - Motion.Decelerate(moved())
		end, function(): number
			if not state.IsOpen() then return 1 - shown() end
			return 1 - Motion.Out(faded())
		end
	end

	local titleSlide = derive(function(): number
		return ScreenMotion.Title(state.IsOpen(), elapsed(), Timing.TITLE_DELAY)
	end)
	local titleFaded = derive(function(): number
		if not state.IsOpen() then return 0 end
		return 1 - ScreenMotion.Shown(true, elapsed(), Timing.TITLE_DELAY)
	end)
	local ruleDrawn = derive(function(): number
		return ScreenMotion.Rule(state.IsOpen(), elapsed(), Timing.TITLE_DELAY)
	end)
	local exitGone = derive(function(): number
		return ScreenMotion.Gone(state.IsOpen(), elapsed())
	end)
	local messagePop = derive(function(): number
		return 1 - Motion.Out(Progress(state.Now(), state.MessageAt(), Timing.MESSAGE_POP))
	end)

	local done = derive(function(): number
		return doneCount(state)
	end)
	local isReady = derive(function(): boolean
		return done() >= #STEPS
	end)
	local columnWords = function(): string
		if state.IsGrandDone() then return "THE SCAR IS YOURS!" end
		return if isReady() then "EVERY STEP DONE!" else "DO EVERY STEP TO UNLOCK"
	end

	-- The panel in the middle of the room between the lobby's top row (panelTop, its gap under it counted) and the
	-- panels' bottom line over EXIT, never lower than its laid-out place: px it is moved up by.
	local raise = derive(function(): number
		local top = (panelTop.Top() + Layout.PANELS_BOTTOM - Layout.HEIGHT) / 2
		return math.max(0, Layout.PANEL.Y - math.round(top))
	end)

	local corner = Layout.PANEL
	local prizeCorner = corner + Layout.PRIZE
	local prizeAway, prizeFaded = arrival(Timing.PRIZE_DELAY)
	local grandSince = function(seconds: number, delay: number?): number
		return Progress(state.Now(), state.GrandAt(), seconds, delay)
	end
	local prizeFlash = function(): number
		local fromGrand = 1 - Motion.Out(grandSince(Timing.FLASH))
		local fromReady = 1 - Motion.Out(Progress(state.Now(), state.ReadyAt(), Timing.FLASH))
		return math.max(fromGrand, 0.6 * fromReady)
	end
	local prizeRing = function(): number
		return grandSince(Timing.RING)
	end
	-- The prize's pieces sit a step under the panel's drop, on its own drop in.
	local prizeY = function(): number
		return -math.round(Timing.PIECE_DROP * prizeAway())
	end

	local gun = LoadoutCore.ByName[FreeRewardsCore.GRAND_GUN]
	local rarity = if gun then Theme.Rarities[gun.Rarity] else nil

	-- The shop's biggest Gems pack's face (its pink, its sunburst, dot field and glints), the sunburst behind the gun.
	local backdrop = Backdrop.Build({
		Look = "Themes",
		Offer = "GemsMega",
		Section = "Gems",
		Accent = function(): Color3
			return Palette.Pink
		end,
		Size = Layout.PRIZE_SIZE,
		Edge = Layout.PRIZE_EDGE,
		Shown = function(): number
			return 1 - prizeFaded()
		end,
		IsActive = state.IsOpen,
		Center = Layout.GUN_MIDDLE,
		IsShadeRight = true,
	})

	local grandGlyph = create("ImageLabel")({
		Name = "GemsFrom",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.GEMS_MIDDLE.X, Layout.GEMS_MIDDLE.Y),
		Size = UDim2.fromOffset(Layout.GEMS_PICTURE / 2, Layout.GEMS_PICTURE / 2),
		BackgroundTransparency = 1,
		ImageTransparency = 1,
	})

	local prizeGroup = create("CanvasGroup")({
		Name = "Prize",
		Position = function()
			return UDim2.fromOffset(prizeCorner.X - Layout.MARGIN, prizeCorner.Y - Layout.MARGIN + prizeY())
		end,
		Size = UDim2.fromOffset(Layout.PRIZE_SIZE.X + 2 * Layout.MARGIN, Layout.PRIZE_SIZE.Y + 2 * Layout.MARGIN),
		BackgroundTransparency = 1,
		GroupTransparency = prizeFaded,
		ZIndex = 3,
		create("Frame")({
			Name = "Holder",
			Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
			Size = UDim2.fromOffset(Layout.PRIZE_SIZE.X, Layout.PRIZE_SIZE.Y),
			BackgroundTransparency = 1,
			echo(Layout.PRIZE_SIZE, Palette.Pink, prizeRing, 1),
			Components.Card({
				Accent = Palette.Pink,
				Tint = 0.3,
				Wide = true,
				Brackets = true,
				GlowTransparency = function()
					return if isReady() and not state.IsGrandDone() then 0.35 else 0.6
				end,
			}, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				ClipsDescendants = true,
				ZIndex = 2,
				backdrop,
				flashLayer(prizeFlash, 9, 10),
				Lettered.Words({
					Name = "GunName",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.GUN_MIDDLE.X, Layout.GUN_NAME_Y),
					Size = Layout.NAME_TEXT,
					MaxWidth = 400,
					Color = if rarity then rarity.Accent else Palette.Gold,
					Text = FreeRewardsCore.GRAND_GUN,
					ZIndex = 6,
				}),
				-- The gun's rarity, as the weapons screen tags it.
				Components.Tag({
					Accent = if rarity then rarity.Accent else Palette.Gold,
					IsInk = if rarity then rarity.IsInk else true,
					Text = if rarity then rarity.Text else "RARE",
					Height = 28,
					TextSize = 20,
					Pad = 10,
				}, {
					Name = "Kind",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.GUN_MIDDLE.X, Layout.GUN_NAME_Y - 44),
					ZIndex = 6,
				}),
				Lettered.Words({
					Name = "Plus",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.PLUS.X, Layout.PLUS.Y),
					Size = Layout.PLUS_TEXT,
					Color = Palette.Gold,
					IsVerbatim = true,
					Text = "+",
					ZIndex = 5,
				}),
				Components.Picture(EIcons.GemHeap, {
					Name = "Gems",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.GEMS_MIDDLE.X, Layout.GEMS_MIDDLE.Y),
					Size = Components.PictureBox(Layout.GEMS_PICTURE),
					ImageTransparency = function()
						return if state.IsGrandDone() then 0.4 else 0
					end,
					ZIndex = 5,
					create("UIScale")({
						Scale = function()
							return 1 + 0.2 * Motion.Bump(grandSince(Timing.POP))
						end,
					}),
				}),
				grandGlyph,
				Lettered.Words({
					Name = "GemsWords",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.GEMS_MIDDLE.X, Layout.GEMS_TEXT_Y),
					Size = Layout.NAME_TEXT,
					MaxWidth = 300,
					Color = Theme.Color.Gem,
					IsVerbatim = true,
					Text = Translate.F("{count} GEMS", { count = Components.Commas(FreeRewardsCore.GRAND_GEMS) }),
					ZIndex = 5,
				}),
				-- The claim column: what it takes, the notches, the count and the slab.
				label({
					Name = "ColumnTitle",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.COLUMN_X, Layout.COLUMN_TITLE_Y),
					Size = UDim2.fromOffset(Layout.CLAIM_SIZE.X + 60, 30),
					Text = columnWords,
					-- Fitted to the column in the player's language.
					TextSize = TextFit.Fit(columnWords, 30, Layout.CLAIM_SIZE.X + 60),
					TextColor3 = function()
						return if isReady() then Palette.Gold else Palette.White
					end,
					ZIndex = 5,
				}),
				notches(state, isReady),
				Lettered.Words({
					Name = "Count",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.COLUMN_X, Layout.COUNT_Y),
					Size = Layout.COUNT_TEXT,
					Color = Palette.Lavender,
					IsVerbatim = true,
					Text = function()
						return Translate.F("{done} / {total} DONE", { done = done(), total = #STEPS })
					end,
					ZIndex = 5,
				}),
				claimButton(state, actions, isReady),
			}),
		}),
	})

	-- The gun (its render) stands over the prize's group. It bobs on its rays, and spins round once and swells as the
	-- prize is claimed.
	local gunPicture = GunPicture.Gun(function()
		return gun
	end, {
		Lean = Layout.GUN_LEAN,
		Fit = Layout.GUN_BOX,
		-- Spun round once in its plane as the prize is claimed (a render cannot turn in depth).
		Rotation = function(): number
			if state.GrandAt() == -math.huge then return 0 end
			return 360 * Motion.Decelerate(grandSince(Timing.GUN_SPIN))
		end,
		Transparency = prizeFaded,
	}, {
		Name = "Gun",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local bob = Timing.GUN_BOB_PX * math.sin(state.Breath() * 2 * math.pi / Timing.GUN_BOB_PERIOD)
			return UDim2.fromOffset(
				prizeCorner.X + Layout.GUN_MIDDLE.X,
				prizeCorner.Y + Layout.GUN_MIDDLE.Y + prizeY() + math.round(bob)
			)
		end,
		Size = UDim2.fromOffset(Layout.GUN_BOX.X, Layout.GUN_BOX.Y),
		Visible = function()
			return not state.IsGunOut()
		end,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				return 1 + Timing.GUN_SWELL * Motion.Bump(grandSince(Timing.GUN_SPIN * 0.6))
			end,
		}),
	})
	-- How far the prize is from shown, 0 to 1, read off the sources: opening writes IsOpen before ToggledAt, and a
	-- cached `elapsed` read between the two showed the ribbon for one pass, so it stood there before slapping in. Shut,
	-- 0 until the screen is out of sight: the ribbon fades out with the prize rather than leaving on its own.
	local function prizeComing(): number
		local sinceToggled = state.Now() - state.ToggledAt()
		if not state.IsOpen() then return if sinceToggled < ScreenMotion.Timing.OUT then 0 else 1 end
		return 1 - Motion.Out(Progress(sinceToggled, Timing.PRIZE_DELAY, Timing.PIECE_FADE))
	end
	-- ONLY HERE across the card's corner, over the gun. A group, so it fades with the prize: a Ribbon has no
	-- transparency of its own.
	local front = create("CanvasGroup")({
		Name = "PrizeFront",
		Position = function()
			return UDim2.fromOffset(prizeCorner.X, prizeCorner.Y + prizeY())
		end,
		Size = UDim2.fromOffset(Layout.PRIZE_SIZE.X, Layout.PRIZE_SIZE.Y),
		BackgroundTransparency = 1,
		GroupTransparency = prizeFaded,
		ZIndex = 5,
		Ribbon.Build({
			Corner = "TopLeft",
			Text = "ONLY HERE",
			Color = Palette.Gold,
			IsShown = function()
				return prizeComing() < Timing.RIBBON_SHOWN
			end,
			Along = 190,
			Thickness = 40,
			TextSize = 22,
			CallOrder = 1,
			ZIndex = 8,
		}),
	})

	local steps = table.create(#STEPS)
	local stepGlyphs = table.create(#STEPS)
	for index in STEPS do
		local at = corner + Layout.STEP + Vector2.new((index - 1) * (Layout.STEP_SIZE.X + Layout.STEP_GAP), 0)
		-- Each on a turn of its own while the screen is shut, its glyph there from then on.
		steps[index] = Kept.Later(function(): Instance
			local step, glyph = stepCard(state, actions, index, at, arrival)
			stepGlyphs[index] = glyph
			return step
		end, state.IsOpen)
	end

	local chrome = create("CanvasGroup")({
		Name = "Chrome",
		Position = UDim2.fromOffset(corner.X - Layout.MARGIN, corner.Y - Layout.MARGIN),
		Size = UDim2.fromOffset(Layout.WIDTH + 2 * Layout.MARGIN, Layout.HEIGHT + 2 * Layout.MARGIN),
		BackgroundTransparency = 1,
		GroupTransparency = function()
			return 1 - shown()
		end,
		Components.Panel({ Brackets = true, Tall = true }, {
			Name = "Panel",
			Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
			Size = UDim2.fromOffset(Layout.WIDTH, Layout.HEIGHT),
			Components.Sheen(landed, 3, Layout.WIDTH / Layout.HEIGHT),
			create("Frame")({
				Name = "Header",
				Size = UDim2.new(1, 0, 0, Layout.RULE.Y),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 2,
				Heading.Title("Window", {
					Text = "FREE REWARDS",
					Glyph = EIcons.GiftBox,
					Slide = titleSlide,
					Shown = function()
						return 1 - titleFaded()
					end,
				}, {
					Position = UDim2.fromOffset(Layout.TITLE_ROW.X, Layout.TITLE_ROW.Y),
				}),
			}),
			Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = ruleDrawn }, {
				Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
				ZIndex = 2,
			}),
		}),
	})

	local message = label({
		Name = "Message",
		Position = UDim2.fromOffset(corner.X + Layout.WIDTH / 2, corner.Y + Layout.MESSAGE_Y),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.WIDTH - 80, Layout.MESSAGE_TEXT),
		TextSize = Layout.MESSAGE_TEXT,
		Text = state.Message,
		TextColor3 = function()
			return MESSAGE_COLORS[state.MessageKind()]
		end,
		TextTransparency = function()
			return math.max(1 - shown(), messagePop() * 0.8)
		end,
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return 1 + Timing.MESSAGE_GROW * messagePop()
			end,
		}),
	})

	return {
		create("TextButton")({
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Modal = true,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * shown()
			end,
			Activated = actions.Close,
		}),
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({ Scale = state.Scale }),
			create("Frame")({
				Name = "Window",
				Position = function()
					return UDim2.fromOffset(0, math.round(drop()) - raise())
				end,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				-- A press on the panel stops here. A Frame lets it through to the dim, which would shut the screen.
				create("TextButton")({
					Name = "Sink",
					Position = UDim2.fromOffset(corner.X, corner.Y),
					Size = UDim2.fromOffset(Layout.WIDTH, Layout.HEIGHT),
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					Text = "",
				}),
				chrome,
				prizeGroup,
				gunPicture,
				front,
				message,
				steps,
			}),
			ExitButton.Build(exitGone, actions.Close),
		}),
	},
		stepGlyphs,
		grandGlyph,
		gunPicture
end

return FreeRewardsUI
