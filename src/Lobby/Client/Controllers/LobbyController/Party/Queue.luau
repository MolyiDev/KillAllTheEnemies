--!nonstrict
-- The queue on a 1920 x 1080, for everyone on a pad once its party is picked, in the lobby screens' look: the rest of
-- the HUD gone, the party's mission at the top (Card) and a slot a player (lit as each one steps on), and at the bottom
-- what the pad is doing and the countdown, over the pad's EXIT (Exit). Either side of the countdown its host has two
-- buttons: +15s, once a party, and START NOW while more than 3 s are left. The server runs the countdown (15 s, 3 once
-- the pad is full); this counts down what it was told.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Card = require(script.Parent.Card)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label
local EPhase = PadsCore.EPhase

-- Px at 1080 from the screen's top left; each piece by its middle.
local Layout = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- The mission's card, by its middle.
	CARD = Vector2.new(960, 196),
	-- The slots under it.
	SLOTS_Y = 386,
	SLOT = 84,
	SLOT_GAP = 14,
	SLOT_GLYPH = 42,
	PLUS_TEXT = 38,
	COUNT_Y = 450,
	COUNT_TEXT = 20,
	-- The bottom: what the pad is doing, the clock and its bar.
	-- On a plaque: its middle, height and room either side of the word. Up enough to clear the clock's top (818).
	STATUS_Y = 790,
	STATUS_TEXT = 22,
	STATUS_HEIGHT = 30,
	STATUS_PAD = 16,
	CLOCK = Vector2.new(960, 874),
	CLOCK_SIZE = Vector2.new(240, 112),
	CLOCK_TEXT = 64,
	BAR = Vector2.new(176, 6),
	BAR_BOTTOM = 18,
	-- The host's two buttons, either side of the clock on its middle line.
	ADD = Vector2.new(690, 874),
	ADD_SIZE = Vector2.new(200, 100),
	ADD_TEXT = 32,
	START = Vector2.new(1250, 874),
	START_SIZE = Vector2.new(242, 100),
	START_TEXT = 23,
	HOST_GLYPH = 48,
	-- FRIEND BOOST's panel: its left, level with EXIT's middle (Components.Exit) and as tall, and what is on it from
	-- its left: the friends' picture, then the title over the Gem and the boost.
	BOOST = Vector2.new(48, 1005),
	BOOST_SIZE = Vector2.new(332, 84),
	BOOST_PICTURE = 52,
	BOOST_PICTURE_X = 46,
	BOOST_TEXT_LEFT = 86,
	BOOST_TITLE_Y = 13,
	BOOST_TITLE_TEXT = 20,
	BOOST_VALUE_Y = 52,
	BOOST_VALUE_TEXT = 32,
	BOOST_GEM = 28,
	BOOST_GEM_GAP = 6,
	-- Room round a group for its glows, brackets and rings (a CanvasGroup clips).
	MARGIN = 90,
})

-- It comes up as every screen does (ScreenMotion): the top half dropping in first (the card and the slots), the bottom
-- (the status and the clock) after it, and both lift away as one.
local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	-- The host's two buttons: how they come and go, and the flash, dip and ring of a press.
	HOST_PERIOD = 0.28,
	PRESS = 0.22,
	PRESS_DIP = 0.1,
	PRESS_FLASH = 0.35,
	PRESS_RING_GROW = 34,
	BOTTOM_DELAY = ScreenMotion.PanelDelay(2),
	-- The slots are a row of the top half's wave, under the card (ScreenMotion.Deal).
	SLOTS_ROW = 2,
	CLOCK_DELAY = ScreenMotion.PanelDelay(2) + Shared.DEAL_DELAY,
	DEAL = Shared.DEAL,
	SETTLED = Shared.SETTLED,
	-- A player stepping on: his slot pops, flashes and throws one ring.
	JOIN = 0.32,
	JOIN_FLASH = 0.35,
	JOIN_RING = 0.45,
	JOIN_RING_GROW = 22,
	-- Each second the number punches; in the last few it punches harder, ticks, and the clock throws a ring.
	TICK_PERIOD = 0.3,
	TICK_DAMPING = 0.5,
	TICK = 0.16,
	TICK_LATE = 0.32,
	LATE_SECONDS = 3,
	TICK_SOUND_SECONDS = 5,
	RING = 0.5,
	RING_GROW = 40,
	-- The clock flashes as the pad fills or the party goes.
	FLASH = 0.4,
	FLASH_PEAK = 0.5,
	-- The punch as the pad fills or the party goes.
	MOMENT_PUNCH = 0.4,
	-- The boost panel's punch as a friend steps on, critically damped: no wobble on a readout.
	BOOST_PERIOD = 0.3,
	BOOST_PUNCH = 0.12,
})

local Queue = {}

local function currentPad(state: Types.TLobbyState): Types.TPadView?
	return state.Pads[state.CurrentPad()]
end

-- One player's place on the party: lit while the party holds him, popping in with a flash and a ring as he steps on,
-- a dim plus while it waits, which opens the invite list (as the place's body on the pad does).
local function slot(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	view: () -> { [string]: any },
	index: number,
	count: () -> number,
	dealt: () -> number
): { Instance }
	local filled = derive(function(): boolean
		return index <= view().Count
	end)
	local isInviting = derive(function(): boolean
		return view().Phase == EPhase.Open and not filled()
	end)
	local hand = Hand.React("Operate", isInviting)
	local filledAt = source(-math.huge)
	Parts.OnChange(filled, function(isFilled: boolean)
		if not isFilled then return end
		filledAt(UiClock.Now())
		uiSounds.Play("Deal", 1)
	end)
	local popped = Parts.Since(state, filledAt, Timing.JOIN)
	local flashed = Parts.Since(state, filledAt, Timing.JOIN_FLASH)
	local ringed = Parts.Since(state, filledAt, Timing.JOIN_RING)
	local center = function(): UDim2
		local total = count() * Layout.SLOT + (count() - 1) * Layout.SLOT_GAP
		local x = Layout.CARD.X - total / 2 + (index - 1) * (Layout.SLOT + Layout.SLOT_GAP) + Layout.SLOT / 2
		return UDim2.fromOffset(math.round(x), Layout.SLOTS_Y)
	end

	local tile = create("Frame")({
		Name = `Slot{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(Layout.SLOT, Layout.SLOT),
		BackgroundTransparency = 1,
		Visible = function()
			return index <= count()
		end,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				local pop = if filled() then 0.7 + 0.3 * Motion.OutBack(popped()) else 1
				return dealt() * pop
			end,
		}),
		-- Waiting: his dark plaque with a dim plus, which lights and opens its brackets under the hand.
		Components.Button({
			Name = "Empty",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return not filled()
			end,
			Interactable = isInviting,
			ZIndex = 4,
			Activated = function()
				hand.Commit()
				actions.OpenInvite()
			end,
			hand.Events,
			create("UIScale")({ Scale = hand.Scale }),
			Parts.Plaque({
				Name = "Plaque",
				Size = UDim2.fromScale(1, 1),
				ZIndex = 4,
				Hand.WashLayer(hand, 5, 1),
				Components.Brackets(hand.Rise, function()
					return 1 - 0.55 * hand.Light()
				end, 12),
				Label({
					Size = UDim2.fromScale(1, 1),
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
					TextSize = Layout.PLUS_TEXT,
					TextColor3 = function()
						return Palette.Lavender:Lerp(Palette.White, hand.Light())
					end,
					TextTransparency = function()
						return 0.45 * (1 - hand.Light())
					end,
					Text = "+",
					ZIndex = 6,
				}),
			}),
		}),
		Components.Slab({ Kind = "Pink" }, {
			Name = "Filled",
			Size = UDim2.fromScale(1, 1),
			Visible = filled,
			ZIndex = 4,
			Components.Picture(EIcons.Player, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.SLOT_GLYPH),
				ZIndex = 6,
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = function()
					return flashed() < 1
				end,
				BackgroundTransparency = function()
					return 1 - 0.7 * (1 - Motion.Out(flashed()))
				end,
				ZIndex = 7,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	})

	local ring = create("Frame")({
		Name = `SlotRing{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = function()
			local grow = math.round(Timing.JOIN_RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(Layout.SLOT + 2 * grow, Layout.SLOT + 2 * grow)
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({ Color = Palette.Pink, Thickness = 2, Transparency = ringed }),
	})

	return { tile, ring }
end

-- One of the host's buttons by the clock, up while `IsUp`. A press dips it, flashes it and throws one ring.
local function hostButton(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	dealt: () -> number,
	spec: {
		Name: string,
		Kind: string,
		Color: Color3,
		Picture: string,
		Text: string,
		TextSize: number,
		At: Vector2,
		Size: Vector2,
		IsUp: () -> boolean,
		Press: () -> (),
	}
): { Instance }
	local hand = Hand.React("Operate", spec.IsUp)
	local pressedAt = source(-math.huge)
	local pressed = Parts.Since(state, pressedAt, Timing.PRESS)
	local flashed = Parts.Since(state, pressedAt, Timing.PRESS_FLASH)
	local ringed = Parts.Since(state, pressedAt, Timing.RING)
	local up = Hand.Spring(function(): number
		return if spec.IsUp() then 1 else 0
	end, Timing.HOST_PERIOD)
	local size = spec.Size

	local ring = create("Frame")({
		Name = `{spec.Name}Ring`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(spec.At.X, spec.At.Y),
		Size = function()
			local grow = 2 * math.round(Timing.PRESS_RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(size.X + grow, size.Y + grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return ringed() < 1
		end,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		create("UIStroke")({ Color = spec.Color, Thickness = 3, Transparency = ringed }),
	})
	local button = Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(spec.At.X, spec.At.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return up() > 0.02
		end,
		Interactable = spec.IsUp,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			pressedAt(UiClock.Now())
			actions.Stir(Timing.RING)
			spec.Press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local dip = 1 - Timing.PRESS_DIP * Motion.Bump(pressed())
				return math.max(up(), 0) * dealt() * hand.Scale() * dip
			end,
		}),
		Components.Slab({ Kind = spec.Kind, Brackets = true }, {
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Hand.WashLayer(hand, 3, 3),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = function()
					return flashed() < 1
				end,
				BackgroundTransparency = function()
					return 0.4 + 0.6 * Motion.Out(flashed())
				end,
				ZIndex = 6,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			Components.Picture(spec.Picture, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 42, 0.5, 0),
				Size = Components.PictureBox(Layout.HOST_GLYPH),
				ZIndex = 5,
			}),
			Label({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 72, 0.5, 0),
				Size = UDim2.fromOffset(size.X - 80, 34),
				TextYAlignment = Enum.TextYAlignment.Center,
				TextSize = spec.TextSize,
				Text = spec.Text,
				ZIndex = 5,
			}),
		}),
	})

	return { ring, button }
end

-- The clock: the seconds left on his dark panel, punching each second and harder in the last few, a bar draining
-- under them, a flash as the pad fills or the party goes.
local function clock(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	view: () -> { [string]: any },
	dealt: () -> number
): { Instance }
	local punch, strikePunch = Hand.Kick(Timing.TICK_PERIOD, Timing.TICK_DAMPING)
	local flashAt = source(-math.huge)
	local ringAt = source(-math.huge)
	local flashed = Parts.Since(state, flashAt, Timing.FLASH)
	local ringed = Parts.Since(state, ringAt, Timing.RING)
	local isFull = derive(function(): boolean
		return view().Count >= view().MaxPlayers
	end)
	local isGoing = derive(function(): boolean
		return view().Phase == EPhase.Teleporting
	end)
	local seconds = derive(function(): number
		return view().Seconds
	end)

	local hot = function(): Color3
		return if isFull() or isGoing() then Palette.Gold else Palette.Pink
	end

	Parts.OnChange(seconds, function(current: number)
		if current < 0 then return end
		local isLate = current <= Timing.LATE_SECONDS
		strikePunch(if isLate then Timing.TICK_LATE else Timing.TICK)
		if isLate and current > 0 then ringAt(UiClock.Now()) end
		if current > 0 and current <= Timing.TICK_SOUND_SECONDS then SoundsCore.PlayUINamed("UI", "CountdownTick") end
		actions.Stir(Timing.RING)
	end)
	-- The pad filling, or the party going: a flash, a ring and a harder punch.
	local function strikeMoment(isNow: boolean)
		if not isNow then return end
		flashAt(UiClock.Now())
		ringAt(UiClock.Now())
		strikePunch(Timing.MOMENT_PUNCH)
		actions.Stir(Timing.FLASH + 0.1)
	end
	Parts.OnChange(isFull, strikeMoment)
	Parts.OnChange(isGoing, strikeMoment)
	local share = Parts.CountdownShare(seconds, function(): number
		return view().Total
	end, isGoing)
	local size = Layout.CLOCK_SIZE

	local panel = Components.Panel({ Brackets = true, HasInsetLine = false }, {
		Name = "Clock",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.CLOCK.X, Layout.CLOCK.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 3,
		create("UIScale")({ Scale = dealt }),
		Label({
			Name = "Seconds",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, -8),
			Size = UDim2.fromOffset(size.X, Layout.CLOCK_TEXT),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextSize = Layout.CLOCK_TEXT,
			TextColor3 = function()
				return if isFull() or isGoing() then Palette.Gold else Palette.White
			end,
			ZIndex = 5,
			Text = function()
				return if isGoing() then "GO" else `{math.max(seconds(), 0)}s`
			end,
			create("UIScale")({
				Scale = function()
					return 1 + punch()
				end,
			}),
		}),
		Parts.CountdownBar(share, Layout.BAR, hot, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -Layout.BAR_BOTTOM),
		}),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			Visible = function()
				return flashed() < 1
			end,
			BackgroundTransparency = function()
				return 1 - Timing.FLASH_PEAK * (1 - Motion.Out(flashed()))
			end,
			ZIndex = 7,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
	})

	-- One ring off the clock, growing by pixels at one weight.
	local ring = create("Frame")({
		Name = "ClockRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.CLOCK.X, Layout.CLOCK.Y),
		Size = function()
			local grow = math.round(Timing.RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(size.X + 2 * grow, size.Y + 2 * grow)
		end,
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({ Color = hot, Thickness = 2, Transparency = ringed }),
	})

	return { panel, ring }
end

-- What the pad is doing, on his dark plaque: bare gold is lost on the pad's lit yellow glow behind it. The plaque is
-- sized by a hidden copy of the word, as the party screen's chips are.
local function status(state: Types.TLobbyState, view: () -> { [string]: any }): Frame
	local word = derive(function(): string
		local current = view()
		if current.Phase == EPhase.Teleporting then return "TELEPORTING" end
		if current.Count >= current.MaxPlayers then return "PARTY FULL" end
		return "WAITING FOR PLAYERS"
	end)
	local wordWidth = source(0)

	return Parts.Plaque({
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.CLOCK.X, Layout.STATUS_Y),
		Size = function()
			return UDim2.fromOffset(wordWidth() + 2 * Layout.STATUS_PAD, Layout.STATUS_HEIGHT)
		end,
		ZIndex = 4,
		Label({
			Name = "Measure",
			Size = UDim2.fromOffset(600, Layout.STATUS_TEXT),
			TextSize = Layout.STATUS_TEXT,
			TextTransparency = 1,
			Text = word,
			-- TextBounds is in screen px, under the root's UIScale; the width is in design px.
			vide.changed("TextBounds", function(bounds: Vector2)
				wordWidth(math.ceil(bounds.X / math.max(vide.untrack(state.PageScale), 0.01)))
			end),
		}),
		Label({
			Name = "Word",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 0, 0, Layout.STATUS_TEXT),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextSize = Layout.STATUS_TEXT,
			TextColor3 = Palette.Gold,
			ZIndex = 6,
			Text = word,
			create("UIPadding")({ PaddingTop = UDim.new(0, 2) }),
		}),
	})
end

-- FRIEND BOOST: the Gems each of this player's Roblox friends on the pad adds to the run (ShopCore.FRIEND_GEMS), on a
-- panel as the clock is. Lit Gem blue while a friend is on; a friend stepping on is a reward, so the panel flashes,
-- throws one ring and punches without a wobble.
local function boost(state: Types.TLobbyState, actions: Types.TLobbyActions, dealt: () -> number): { Instance }
	local punch, strikePunch = Hand.Kick(Timing.BOOST_PERIOD, 1)
	local raisedAt = source(-math.huge)
	local flashed = Parts.Since(state, raisedAt, Timing.FLASH)
	local ringed = Parts.Since(state, raisedAt, Timing.RING)
	local percent = derive(function(): number
		return math.floor(state.PadFriends() * ShopCore.FRIEND_GEMS * 100 + 0.5)
	end)
	local isLit = derive(function(): boolean
		return percent() > 0
	end)
	Parts.OnChange(percent, function(current: number, last: number)
		if current <= last then return end
		raisedAt(UiClock.Now())
		strikePunch(Timing.BOOST_PUNCH)
		actions.Stir(Timing.RING + 0.1)
	end)
	local size = Layout.BOOST_SIZE
	local textLeft = Layout.BOOST_TEXT_LEFT
	local valueLeft = textLeft + Layout.BOOST_GEM + Layout.BOOST_GEM_GAP

	local panel = Components.Panel({ Brackets = true, HasInsetLine = false }, {
		Name = "FriendBoost",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(Layout.BOOST.X, Layout.BOOST.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return dealt() * (1 + punch())
			end,
		}),
		Components.Picture(EIcons.Friends, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.BOOST_PICTURE_X, size.Y / 2),
			Size = Components.PictureBox(Layout.BOOST_PICTURE),
			ZIndex = 5,
		}),
		Label({
			Name = "Title",
			Position = UDim2.fromOffset(textLeft, Layout.BOOST_TITLE_Y),
			Size = UDim2.fromOffset(size.X - textLeft, Layout.BOOST_TITLE_TEXT),
			TextSize = Layout.BOOST_TITLE_TEXT,
			TextColor3 = Palette.Lavender,
			ZIndex = 5,
			Text = "FRIEND BOOST",
		}),
		Components.Picture(EIcons.Gem, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(textLeft + Layout.BOOST_GEM / 2, Layout.BOOST_VALUE_Y),
			Size = Components.PictureBox(Layout.BOOST_GEM),
			ImageTransparency = function()
				return if isLit() then 0 else 0.45
			end,
			ZIndex = 5,
		}),
		Label({
			Name = "Value",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(valueLeft, Layout.BOOST_VALUE_Y),
			Size = UDim2.fromOffset(size.X - valueLeft, Layout.BOOST_VALUE_TEXT),
			TextYAlignment = Enum.TextYAlignment.Center,
			TextSize = Layout.BOOST_VALUE_TEXT,
			TextColor3 = function()
				return if isLit() then Theme.Color.Gem else Palette.Lavender
			end,
			TextTransparency = function()
				return if isLit() then 0 else 0.3
			end,
			ZIndex = 5,
			Text = function()
				return `+{percent()}% GEMS`
			end,
		}),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			Visible = function()
				return flashed() < 1
			end,
			BackgroundTransparency = function()
				return 1 - Timing.FLASH_PEAK * (1 - Motion.Out(flashed()))
			end,
			ZIndex = 7,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
		}),
	})

	-- One ring off the panel in Gem blue, growing by pixels at one weight.
	local ring = create("Frame")({
		Name = "FriendBoostRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.BOOST.X + size.X / 2, Layout.BOOST.Y),
		Size = function()
			local grow = math.round(Timing.RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(size.X + 2 * grow, size.Y + 2 * grow)
		end,
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({ Color = Theme.Color.Gem, Thickness = 2, Transparency = ringed }),
	})

	return { panel, ring }
end

function Queue.Build(state: Types.TLobbyState, actions: Types.TLobbyActions, backSeconds: number): ScreenGui
	local isQueued = derive(function(): boolean
		return currentPad(state) ~= nil and not state.IsChoosing()
	end)
	-- What the pad last said while this player was on it: kept as the screen leaves, when he is on no pad.
	local view = source({
		Phase = EPhase.Open,
		Count = 0,
		MaxPlayers = PadsCore.DEFAULT_PLAYERS,
		Mission = MissionsCore.LIST[1].Id,
		Difficulty = 1,
		IsFriendsOnly = false,
		Seconds = -1,
		Total = PadsCore.COUNTDOWN_SECONDS,
		IsTimeAdded = false,
	})
	vide.effect(function()
		local pad = currentPad(state)
		if not pad then return end
		local current = {
			Phase = pad.Phase(),
			Count = pad.Count(),
			MaxPlayers = pad.MaxPlayers(),
			Mission = pad.Mission(),
			Difficulty = pad.Difficulty(),
			IsFriendsOnly = pad.IsFriendsOnly(),
			Seconds = pad.Seconds(),
			Total = pad.Total(),
			IsTimeAdded = pad.IsTimeAdded(),
		}
		vide.untrack(function()
			local last = view()
			for key, value in current do
				if last[key] ~= value then
					view(current)
					return
				end
			end
		end)
	end)

	-- When it came up or went: for whoever was on the mission map as the party was made, once the view is nearly back on
	-- the pods (`backSeconds`, Party.BACK_SECONDS).
	local toggledAt = source(-math.huge)
	local isShown = source(false)
	vide.effect(function()
		local queued = isQueued()
		vide.untrack(function()
			if queued == isShown() then return end
			local now = UiClock.Now()
			local isFromMap = queued and now - state.ChoosingAt() < 1
			isShown(queued)
			toggledAt(now + (if isFromMap then backSeconds else 0))
			actions.Stir(Timing.SETTLED + backSeconds)
		end)
	end)
	local elapsed = derive(function(): number
		return math.min(state.Now() - toggledAt(), Timing.SETTLED)
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(isShown(), elapsed())
	end)
	local landed = derive(function(): number
		return ScreenMotion.Landed(isShown(), elapsed())
	end)
	local titleSlide = derive(function(): number
		return ScreenMotion.Title(isShown(), elapsed(), Shared.TITLE_DELAY)
	end)
	local titleHidden = derive(function(): number
		if not isShown() then return 0 end
		return 1 - ScreenMotion.Shown(true, elapsed(), Shared.TITLE_DELAY)
	end)
	local function dealt(delay: number): () -> number
		return derive(function(): number
			if not isShown() then return 1 end
			return Motion.Decelerate(Progress(elapsed(), delay, Timing.DEAL))
		end)
	end
	local count = derive(function(): number
		return view().MaxPlayers
	end)

	local slots = {}
	for index = 1, PadsCore.MAX_PLAYERS do
		local delay = ScreenMotion.Deal(0, Timing.SLOTS_ROW, index)
		slots[index] = slot(state, actions, view, index, count, dealt(delay))
	end

	local margin = Layout.MARGIN
	-- Half the screen, dropping in `delay` after the screen opens and fading as one while it comes and goes.
	local function group(name: string, delay: number, children: { any }): { Instance }
		local groupShown = derive(function(): number
			return ScreenMotion.Shown(isShown(), elapsed(), delay)
		end)
		return Components.FadeGroup(name, groupShown, {
			Position = function()
				return UDim2.fromOffset(-margin, -margin + math.round(ScreenMotion.Drop(isShown(), elapsed(), delay)))
			end,
			Size = UDim2.fromOffset(Layout.DESIGN.X + 2 * margin, Layout.DESIGN.Y + 2 * margin),
		}, {
			create("Frame")({
				Name = "Design",
				Position = UDim2.fromOffset(margin, margin),
				Size = UDim2.fromOffset(Layout.DESIGN.X, Layout.DESIGN.Y),
				BackgroundTransparency = 1,
				children,
			}),
		})
	end

	return create("ScreenGui")({
		Name = "Queue",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
		Enabled = derive(function(): boolean
			return shown() > 0
		end),
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.DESIGN.X, Layout.DESIGN.Y),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.PageScale }),
			group("Top", 0, {
				Card.Build({
					Mission = derive(function()
						return MissionsCore.Of(view().Mission) or MissionsCore.LIST[1]
					end),
					Difficulty = derive(function(): number
						return view().Difficulty
					end),
					IsFriendsOnly = derive(function(): boolean
						return view().IsFriendsOnly
					end),
					Slide = titleSlide,
					Hidden = titleHidden,
					Sheen = landed,
				}, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
					ZIndex = 3,
				}),
				slots,
				Label({
					Name = "Count",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.CARD.X, Layout.COUNT_Y),
					Size = UDim2.fromOffset(400, Layout.COUNT_TEXT),
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
					TextSize = Layout.COUNT_TEXT,
					TextColor3 = Palette.Lavender,
					Text = function()
						return `{view().Count} / {view().MaxPlayers} PLAYERS`
					end,
				}),
			}),
			group("Bottom", Timing.BOTTOM_DELAY, {
				status(state, view),
				clock(state, actions, view, dealt(Timing.CLOCK_DELAY)),
				hostButton(state, actions, dealt(Timing.CLOCK_DELAY), {
					Name = "AddTime",
					Kind = "Violet",
					Color = Palette.Violet,
					Picture = EIcons.Stopwatch,
					Text = `+{PadsCore.ADD_SECONDS}s`,
					TextSize = Layout.ADD_TEXT,
					At = Layout.ADD,
					Size = Layout.ADD_SIZE,
					IsUp = derive(function(): boolean
						return isShown() and state.IsHost() and view().Phase == EPhase.Open and not view().IsTimeAdded
					end),
					Press = actions.AddTime,
				}),
				hostButton(state, actions, dealt(Timing.CLOCK_DELAY), {
					Name = "StartNow",
					Kind = "Go",
					Color = Palette.Green,
					Picture = EIcons.Arrow,
					Text = "START NOW",
					TextSize = Layout.START_TEXT,
					At = Layout.START,
					Size = Layout.START_SIZE,
					IsUp = derive(function(): boolean
						if not isShown() or not state.IsHost() or view().Phase ~= EPhase.Open then return false end
						return view().Seconds > PadsCore.FULL_COUNTDOWN_SECONDS
					end),
					Press = actions.StartNow,
				}),
				boost(state, actions, dealt(Timing.CLOCK_DELAY)),
			}),
		}),
	})
end

return Queue
