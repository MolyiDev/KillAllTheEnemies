--!nonstrict
-- The daily screen's SPIN page on his 1920 x 1080 (UIMatt.md, Daily Spins): the reels (Reel, one a spin SPIN turns at
-- once, stacked down the page as Shape lays them), how many spins are left, SPIN, how many it turns (countPicker) and
-- the time to the next free ones, on the panel DailyController draws under his DAILY | SPIN tabs, riding its top as it
-- changes shape; each prize flies out of its reel into the HUD as it lands (Payout). The page drops in as it fades in,
-- the cards fall into the wells from the middle out and the pointers drop onto them; it lifts and fades on the way
-- out.
--
-- His token balance (bottom right) is left out: the prizes are Gems and XP, and the HUD's pill already shows the Gems.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local OddsPanel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OddsPanel)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local SpinsCore = require(ReplicatedStorage.Shared.Core.SpinsCore)
local formatCountdown = require(ReplicatedStorage.GlobalShared.Utils.Functions.formatCountdown)
local countPicker = require(script.Parent.Parent.Parent.Utils.countPicker)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Payout = require(script.Parent.Payout)
local Parts = require(script.Parent.Parts)
local Reel = require(script.Parent.Reel)
local ReelMotion = require(script.Parent.ReelMotion)
local Shape = require(script.Parent.Shape)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local spring = vide.spring
local Palette = Theme.Palette
local Progress = Motion.Progress

-- His drawn rects in px at 1080, from the panel's top left unless said otherwise. What stands under the reels moves
-- down as they grow (Shape's Below).
local Layout = table.freeze({
	-- The panel, from the screen's top left, and its width.
	PANEL = Vector2.new(310, 251),
	WIDTH = 1300,
	-- Under the reels: the spins left (centred), SPIN, the clock.
	LEFT_Y = 388,
	LEFT_TEXT = 22,
	BUTTON = Vector2.new(459, 430),
	-- Every primary slab's 72 px face (78 with its rim), its word letter spaced and its glyph.
	BUTTON_SIZE = Vector2.new(382, 78),
	DIE = 30,
	BUTTON_TEXT = 30,
	BUTTON_TRACKING = 3,
	BUTTON_GAP = 14,
	ROBUX = 26,
	WATCH = Vector2.new(52, 470),
	WATCH_SIZE = 21,
	CLOCK = Vector2.new(74, 461),
	CLOCK_TEXT = 20,
	-- How many SPIN turns: right of it as the clock is left of it, 40 px off (past either one's reach at its press).
	COUNT = Rect.new(881, 435, 1081, 507),
	BUTTON_COUNT_TEXT = 26,
	-- The room round the panel inside the group that fades it, for the glow, the brackets and the rays (a CanvasGroup
	-- clips).
	MARGIN = 160,
	-- Each prize's odds beside the daily screen's panel (its right edge, DailyController's Shell), level with its
	-- middle and as tall as it is with one reel. On 16:9 its brackets end 60 px off the screen's edge (40 px on a 720
	-- px tall screen); a wider one widens it, then stands it further off.
	ODDS_X = 1619 + 21,
	ODDS_WIDTH = 214,
	ODDS_HEIGHT = 560,
	ODDS_WIDEN = 100,
	ODDS_OFF = 25,
})

-- The page's open and shut is every screen's (ScreenMotion).
local Timing = table.freeze({
	-- Every gesture of an open is over by now.
	SETTLED = 1.6,
	-- What stands under the reels (the spins left, SPIN, the clock) is the page's second row in every screen's wave
	-- (ScreenMotion), after the reels' own deal starts: it drops in as one piece, and SPIN catches the light as it lands,
	-- and again every INVITE seconds while a spin waits for it.
	UNDER_DELAY = ScreenMotion.Deal(0, 2),
	SHEEN_DELAY = ScreenMotion.Deal(0, 2) + ScreenMotion.Timing.DEAL - ScreenMotion.Timing.SHEEN_LEAD,
	SHEEN = ScreenMotion.Timing.SHEEN,
	INVITE = 3,
	-- The spins left sting white when their number changes.
	STING_PERIOD = 0.35,
	-- With a spin waiting, SPIN wobbles once to be pressed (BeckonAt): it pops and hops, its width and height
	-- trade places a few times as it dies out (a jelly: nothing turns, or the brackets' windows stop clipping), the die
	-- rolls round once, the light crosses it, its glow comes up and one ring leaves it.
	BECKON = 0.95,
	BECKON_POP = 0.12,
	BECKON_POP_SECONDS = 0.32,
	BECKON_HOP = 12,
	BECKON_HOP_SECONDS = 0.36,
	BECKON_JELLY = 0.09,
	BECKON_WOBBLES = 2.6,
	BECKON_ROLL = 0.7,
	BECKON_SHEEN_DELAY = 0.08,
	BECKON_SHEEN = 0.55,
	BECKON_RING = 0.6,
	BECKON_REACH = 36,
	BECKON_GLOW = 0.35,
	-- SPIN's count and price punch this much as they change.
	COUNT_PUNCH = 0.3,
	COUNT_PUNCH_SIZE = 0.35,
	-- A refused press shakes SPIN.
	REFUSED = 0.35,
	REFUSED_SHAKE = 7,
	-- The jackpot shakes the panel.
	SHAKE = 5,
	SHAKE_SECONDS = 0.5,
	SHAKE_RATE = 55,
})

local Screen = {}

Screen.LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS

-- SPIN: his green slab with the die, and how many it turns past one (SPIN x3). Selling spins it turns his violet Robux
-- slab with the price of that many; with nothing to spin and nothing for sale, or while the reels turn, it is the grey
-- one. The die rolls a quarter turn for every card that passes the first reel's pointer.
local function spinButton(
	state: Types.TSpinsState,
	actions: Types.TSpinsActions,
	reading: () -> Vector2,
	elapsed: () -> number,
	isUncovered: () -> boolean
): TextButton
	local isLive = derive(function(): boolean
		local mode = state.Mode()
		return mode == "Spin" or mode == "Buy"
	end)
	local kind = derive(function(): string
		local mode = state.Mode()
		if mode == "Spin" then return "Go" end
		return if mode == "Buy" then "Violet" else "Off"
	end)
	local color = function(): Color3
		return Components.SlabColor(kind())
	end
	local hand = Hand.React("Operate", isLive)
	local roll = derive(function(): number
		return -90 * reading().X
	end)
	local kick, strikeKick = Hand.Kick(0.5, 0.8)

	-- The light crossing it as the open lands, and every few seconds while a spin waits on it.
	local invite, throwInvite = spring(function()
		return 1.6
	end, 1, 1)
	vide.effect(function()
		local seconds = state.SecondsLeft()
		vide.untrack(function()
			if seconds % Timing.INVITE == 0 and isLive() and state.IsOpen() then
				throwInvite({ position = 0, velocity = 2.2 })
			end
		end)
	end)
	local landed = derive(function(): number
		if not state.IsOpen() then return 1 end
		return Progress(elapsed(), Timing.SHEEN_DELAY, Timing.SHEEN)
	end)
	-- The wobble, 0 to 1 from BeckonAt, and 1 at rest; and its light's travel.
	local beckoned = derive(function(): number
		return Progress(state.Now(), state.BeckonAt(), Timing.BECKON)
	end)
	local beckonSheen = derive(function(): number
		return Progress(state.Now(), state.BeckonAt(), Timing.BECKON_SHEEN, Timing.BECKON_SHEEN_DELAY)
	end)
	local light = function(): number
		local travel = math.min(invite(), 1)
		if travel < 1 then return travel end
		local beckon = beckonSheen()
		return if beckon > 0 and beckon < 1 then beckon else landed()
	end
	-- Its jelly: + wider and shorter, - narrower and taller; first up, as it hops.
	local jelly = derive(function(): number
		local t = beckoned()
		if t <= 0 or t >= 1 then return 0 end
		return -Timing.BECKON_JELLY * math.sin(2 * math.pi * Timing.BECKON_WOBBLES * t) * (1 - t) * (1 - t)
	end)
	local hop = derive(function(): number
		return Timing.BECKON_HOP * Motion.Bump(Progress(state.Now(), state.BeckonAt(), Timing.BECKON_HOP_SECONDS))
	end)
	local beckonPop = derive(function(): number
		return Timing.BECKON_POP * Motion.Bump(Progress(state.Now(), state.BeckonAt(), Timing.BECKON_POP_SECONDS))
	end)
	-- One turn of the die, back to 0 once round rather than resting at -360.
	local beckonRoll = derive(function(): number
		local t = Progress(state.Now(), state.BeckonAt(), Timing.BECKON_ROLL)
		if t >= 1 then return 0 end
		return -360 * Motion.Decelerate(t)
	end)
	local ring = derive(function(): number
		return Progress(state.Now(), state.BeckonAt(), Timing.BECKON_RING)
	end)

	local shake = derive(function(): number
		local at = state.RefusedAt()
		return Timing.REFUSED_SHAKE * Motion.Shake(Progress(state.Now(), at, Timing.REFUSED), at)
	end)
	local isBuy = derive(function(): boolean
		return state.Mode() == "Buy"
	end)
	-- The count and the price punch as they change.
	local countPunch, strikeCount = Hand.Kick(Timing.COUNT_PUNCH, 0.6)
	local lastBatch = vide.untrack(state.Batch)
	vide.effect(function()
		local batch = state.Batch()
		vide.untrack(function()
			if batch ~= lastBatch then strikeCount(Timing.COUNT_PUNCH_SIZE) end
			lastBatch = batch
		end)
	end)

	return Components.Button({
		Name = "SpinButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				Layout.BUTTON.X + Layout.BUTTON_SIZE.X / 2 + math.round(shake()),
				Layout.BUTTON.Y + Layout.BUTTON_SIZE.Y / 2 - math.round(hop())
			)
		end,
		Size = function()
			local j = jelly()
			return UDim2.fromOffset(
				math.round(Layout.BUTTON_SIZE.X * (1 + j)),
				math.round(Layout.BUTTON_SIZE.Y * (1 - 1.4 * j))
			)
		end,
		BackgroundTransparency = 1,
		ZIndex = 4,
		-- Off while the count's menu is open over it: its catcher has every press.
		Interactable = isUncovered,
		Activated = function()
			hand.Commit()
			if isLive() then strikeKick(-360) end
			actions.Spin()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return hand.Scale() + beckonPop()
			end,
		}),
		-- The wobble's one ring, the slab's own outline grown off it.
		create("Frame")({
			Name = "Beckon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = math.round(Timing.BECKON_REACH * Motion.Out(ring()))
				return UDim2.new(1, 2 * grow, 1, 2 * grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				local t = ring()
				return t > 0 and t < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = Palette.Green,
				Thickness = function()
					return 3 * (1 - ring()) + 1
				end,
				Transparency = ring,
			}),
		}),
		Components.Slab({
			Kind = kind,
			Brackets = true,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light() - Timing.BECKON_GLOW * Motion.Bump(beckoned())
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 4, 3),
			Components.Sheen(Hand.Sheen(hand, light), 4),
			create("Frame")({
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, Layout.BUTTON_GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Lettered.Picture({
					Picture = EIcons.Dice,
					Longest = Layout.DIE,
					LetterSize = Layout.BUTTON_TEXT,
					Color = color,
					Name = "Die",
					LayoutOrder = 1,
					Rotation = function()
						return roll() + kick() + beckonRoll()
					end,
					ZIndex = 5,
				}),
				Lettered.Tracked({
					Name = "Word",
					Text = "SPIN",
					Size = Layout.BUTTON_TEXT,
					Tracking = Layout.BUTTON_TRACKING,
					Color = color,
					LayoutOrder = 2,
					ZIndex = 5,
				}),
				Lettered.Words({
					Name = "Count",
					LayoutOrder = 3,
					Size = Layout.BUTTON_COUNT_TEXT,
					Color = color,
					Visible = function()
						return state.Batch() > 1
					end,
					ZIndex = 5,
					Text = function()
						return countPicker.Word(state.Batch())
					end,
					create("UIScale")({
						Scale = function()
							return 1 + countPunch()
						end,
					}),
				}),
				Components.Icon("Robux", {
					Name = "Robux",
					LayoutOrder = 4,
					Size = Components.GlyphBox(Layout.ROBUX),
					ImageColor3 = Palette.White,
					Visible = isBuy,
					ZIndex = 5,
				}),
				Parts.Label({
					Name = "Price",
					LayoutOrder = 5,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.BUTTON_TEXT),
					TextSize = Layout.BUTTON_TEXT,
					Visible = isBuy,
					ZIndex = 5,
					Text = function()
						return tostring(state.Price())
					end,
					create("UIScale")({
						Scale = function()
							return 1 + countPunch()
						end,
					}),
				}),
			}),
		}),
	}) :: TextButton
end

-- How many spins are left, stinging white as the number changes.
local function spinsLeft(state: Types.TSpinsState): TextLabel
	local text = derive(function(): string
		local free = state.FreeLeft()
		if free == 1 then return Translate.T("1 FREE SPIN LEFT TODAY") end
		if free > 0 then return Translate.F("{count} FREE SPINS LEFT TODAY", { count = free }) end
		local bought = state.Bought()
		if bought == 1 then return Translate.T("1 EXTRA SPIN LEFT") end
		if bought > 0 then return Translate.F("{count} EXTRA SPINS LEFT", { count = bought }) end
		return Translate.T("NO FREE SPINS LEFT TODAY")
	end)
	local sting, strikeSting = Hand.Kick(Timing.STING_PERIOD, 1)
	local last = nil
	vide.effect(function()
		local current = text()
		vide.untrack(function()
			if last and current ~= last then strikeSting(1) end
			last = current
		end)
	end)

	return Parts.Label({
		Name = "SpinsLeft",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(Layout.WIDTH / 2, Layout.LEFT_Y),
		Size = UDim2.fromOffset(600, Layout.LEFT_TEXT),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Layout.LEFT_TEXT,
		TextColor3 = function()
			return Palette.Lavender:Lerp(Palette.White, math.clamp(sting(), 0, 1))
		end,
		-- Translated here, with its count in it.
		AutoLocalize = false,
		Text = text,
	})
end

-- SPIN's count menu: rows past the spins left are dimmed (SPIN turns only what is left), and once none are left each
-- row shows what that many would cost. Returns it and whether what lies under its menu may be pressed.
local function countMenu(state: Types.TSpinsState, actions: Types.TSpinsActions): ({ any }, () -> boolean)
	local isUncovered = function(): boolean
		return not state.IsMenuOpen()
	end

	return countPicker.Build({
		Rect = Layout.COUNT,
		Caption = "SPIN",
		Options = SpinsCore.COUNTS,
		Picked = state.Count,
		IsOpen = state.IsMenuOpen,
		MenuAt = state.MenuAt,
		Now = state.Now,
		IsLive = function(): boolean
			local mode = state.Mode()
			return mode == "Spin" or mode == "Buy"
		end,
		IsReachable = function(wanted: number): boolean
			local left = state.FreeLeft() + state.Bought()
			if left > 0 then return wanted <= left end
			local productId = SpinsCore.PRODUCTS[wanted] or 0
			return state.CanBuy() and productId ~= 0 and Switched.IsProductOn(productId)
		end,
		Price = function(wanted: number): number?
			if state.FreeLeft() + state.Bought() > 0 or not state.CanBuy() then return nil end
			local productId = SpinsCore.PRODUCTS[wanted] or 0
			if productId == 0 or not Switched.IsProductOn(productId) then return nil end
			return SpinsCore.PRICES[wanted]
		end,
		SetOpen = actions.SetMenu,
		Pick = actions.PickCount,
		Interactable = function(): boolean
			return state.IsMenuOpen() or state.Mode() ~= "Busy"
		end,
	}),
		isUncovered
end

-- Each prize's chance for this player, the best first, beside the page: worked out as the server draws them
-- (SpinsCore.Chances with their luck), shown whether a spin is free or sold. A prize lights its row as a reel lands on
-- it. Laid over the shell with the flights, since the shell cuts the page to its own panel.
local function oddsPanel(
	state: Types.TSpinsState,
	elapsed: () -> number,
	lift: () -> number,
	shape: () -> Shape.TShape
): Frame
	local delay = ScreenMotion.PanelDelay(2)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
	end)
	local chances = derive(function(): { number }
		return SpinsCore.Chances(state.Luck())
	end)

	local order = table.create(#SpinsCore.PRIZES)
	for index in SpinsCore.PRIZES do
		order[index] = index
	end
	table.sort(order, function(a, b)
		local one, other = SpinsCore.PRIZES[a], SpinsCore.PRIZES[b]
		if one.Weight ~= other.Weight then return one.Weight < other.Weight end
		return one.Amount > other.Amount
	end)

	local outcomes: { OddsPanel.TOutcome } = table.create(#order)
	for place, index in order do
		local prize = SpinsCore.PRIZES[index]
		outcomes[place] = {
			Text = Components.Commas(prize.Amount),
			Word = if prize.Kind == "Xp" then "XP" else "GEMS",
			Picture = Parts.PictureOf(prize),
			-- The jackpot in the palette's own violet, which its row's face is baked in.
			Accent = if prize.IsJackpot then Palette.Violet else Parts.AccentOf(prize),
			IsTop = prize.IsJackpot,
			Share = function(): number
				return chances()[index]
			end,
			Boost = if prize.IsLucky then state.Luck else nil,
			-- The last reel landed on it.
			WonAt = derive(function(): number?
				local now = state.Now()
				local at = nil
				for _, spin in state.Spins() do
					local landAt = spin.LandAt
					if spin.Prize ~= index or not landAt or landAt > now then continue end
					at = math.max(at or landAt, landAt)
				end
				return at
			end),
		}
	end

	local spread = pageSpread.Spread
	local width = derive(function(): number
		return Layout.ODDS_WIDTH + math.min(spread(), Layout.ODDS_WIDEN)
	end)

	return create("Frame")({
		Name = "SpinOdds",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			local off = math.clamp(spread() - Layout.ODDS_WIDEN, 0, Layout.ODDS_OFF)
			local middle = Layout.PANEL.Y + lift() + shape().Height / 2
			return UDim2.fromOffset(
				Layout.ODDS_X + off,
				math.round(middle + ScreenMotion.Drop(state.IsOpen(), elapsed(), delay))
			)
		end,
		Size = function()
			return UDim2.fromOffset(width(), Layout.ODDS_HEIGHT)
		end,
		BackgroundTransparency = 1,
		-- A press on it stops here: let through to the shell's dim, it would shut the screen.
		create("TextButton")({
			Name = "Sink",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
		}),
		OddsPanel.Build({
			Title = "SPIN ODDS",
			Outcomes = outcomes,
			Width = width,
			Height = Layout.ODDS_HEIGHT,
			Shown = shown,
			Deal = { Now = state.Now, IsOpen = state.IsOpen, Elapsed = elapsed, Delay = delay },
			Boost = { Word = "DOUBLE LUCK", Times = state.Luck },
		}, { ZIndex = 2 }),
	}) :: Frame
end

-- The page, standing `lift` px under its own place as the shell's panel changes shape (its reels laid out by `shape`);
-- the odds beside it and the prizes' flights into the HUD, to be laid over the shell's header; and the jackpot's shake
-- across the page in px, for the shell to shake the panel by too. All in his 1920 x 1080, unscaled.
function Screen.Build(
	state: Types.TSpinsState,
	actions: Types.TSpinsActions,
	lift: () -> number,
	shape: () -> Shape.TShape
): ({ Instance }, { any }, () -> number)
	-- Seconds since the screen opened or shut, held once every gesture is over, so the clock ticking for a spin works
	-- none of the open out again.
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Timing.SETTLED)
	end)
	-- How much of the screen is there, 0 to 1: its fade, on the clock both ways.
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	-- Px the panel stands off its place (above it), and the jackpot's shake across it (any reel's).
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local shake = derive(function(): number
		local now = state.Now()
		local strongest = 0
		for _, spin in state.Spins() do
			local prize = if spin.LandAt and spin.Prize and spin.Prize > 0 then SpinsCore.PRIZES[spin.Prize] else nil
			if not prize or not prize.IsJackpot then continue end
			local t = now - (spin.LandAt :: number)
			if t < 0 or t > Timing.SHAKE_SECONDS then continue end
			local value = Timing.SHAKE * math.sin(t * Timing.SHAKE_RATE) * (1 - t / Timing.SHAKE_SECONDS) ^ 2
			if math.abs(value) > math.abs(strongest) then strongest = value end
		end
		return strongest
	end)
	-- The row under the reels coming in: 0 to 1, and its fade (1 while the page shuts, which the page's own fade takes).
	local under = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), Timing.UNDER_DELAY)
	end)
	local underShown = derive(function(): number
		if not state.IsOpen() then return 1 end
		return ScreenMotion.Shown(true, elapsed(), Timing.UNDER_DELAY)
	end)
	local windowAt = function(): UDim2
		return UDim2.fromOffset(Layout.PANEL.X + math.round(shake()), Layout.PANEL.Y + math.round(lift() + drop()))
	end
	local below = derive(function(): number
		return math.round(shape().Below)
	end)

	-- Each reel: where it stands and how fast it turns (ReelMotion.At, as X and Y), its pieces, its landing's light,
	-- and its prize's flight from its card into the HUD. A reel is built the first time the page draws it, and its light and
	-- flight the first time it turns: all five were 4,600 objects for a page most visits see with one reel, or never.
	local readings = table.create(SpinsCore.MAX_COUNT)
	local reels = table.create(SpinsCore.MAX_COUNT)
	local fx = table.create(SpinsCore.MAX_COUNT)
	local flights = table.create(SpinsCore.MAX_COUNT)
	for index = 1, SpinsCore.MAX_COUNT do
		local view = Reel.View(state, index, shape)
		local reading = derive(function(): Vector2
			local offset, speed = ReelMotion.At(view.Spin(), view.Rest(), state.Now())
			return Vector2.new(offset, speed)
		end)
		readings[index] = reading
		local isDrawn = Kept.Opened(function(): boolean
			return state.IsOpen() and index <= state.Reels()
		end)
		local hasTurned = Kept.Opened(function(): boolean
			return view.Spin() ~= nil
		end)
		reels[index] = vide.show(isDrawn, function(): { Instance }
			return Reel.Build(view, reading, elapsed)
		end)
		fx[index] = vide.show(hasTurned, function(): { Instance }
			return Reel.BuildFx(view)
		end)
		flights[index] = vide.show(hasTurned, function(): { Instance }
			return Payout.Build(state, index, function(): Vector2
				local at = Vector2.new(Layout.PANEL.X, Layout.PANEL.Y + lift())
				return at
					+ Vector2.new(Reel.Layout.WELL_X + 1 + Reel.Layout.CENTER_X, view.WellY() + 1 + view.Face() / 2)
			end)
		end)
	end
	local picker, isUncovered = countMenu(state, actions)

	return {
		create("Frame")({
			Name = "Window",
			Position = windowAt,
			Size = function()
				return UDim2.fromOffset(Layout.WIDTH, math.round(shape().Height))
			end,
			BackgroundTransparency = 1,
			ZIndex = 2,
			Components.FadeGroup("Content", shown, {
				Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
				Size = UDim2.new(1, 2 * Layout.MARGIN, 1, 2 * Layout.MARGIN),
			}, {
				create("Frame")({
					Name = "Page",
					Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
					Size = UDim2.new(1, -2 * Layout.MARGIN, 1, -2 * Layout.MARGIN),
					BackgroundTransparency = 1,
					Reel.BuildLine(state, shape, function(): number
						return Reel.WELL_BOTTOM + below()
					end),
					reels,
					-- What stands under the reels, moving down as they grow; over them, where the count's menu opens.
					Components.FadeGroup("Under", underShown, {
						Position = function()
							return UDim2.fromOffset(
								-Layout.MARGIN,
								below() - Layout.MARGIN - math.round(ScreenMotion.Timing.PIECE_DROP * (1 - under()))
							)
						end,
						Size = UDim2.fromOffset(Layout.WIDTH + 2 * Layout.MARGIN, 560 + 2 * Layout.MARGIN),
						ZIndex = 8,
					}, {
						create("Frame")({
							Name = "Row",
							Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
							Size = UDim2.fromOffset(Layout.WIDTH, 560),
							BackgroundTransparency = 1,
							spinsLeft(state),
							spinButton(state, actions, readings[1], elapsed, isUncovered),
							Components.Picture(EIcons.Stopwatch, {
								Name = "Watch",
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromOffset(Layout.WATCH.X, Layout.WATCH.Y),
								Size = Components.PictureBox(Layout.WATCH_SIZE),
								ZIndex = 4,
							}),
							Parts.Label({
								Name = "Clock",
								Position = UDim2.fromOffset(Layout.CLOCK.X, Layout.CLOCK.Y),
								Size = UDim2.fromOffset(320, Layout.CLOCK_TEXT),
								-- Fitted to the words alone: the clock's digits keep one width.
								TextSize = TextFit.Fit(function(): string
									return Translate.F("NEXT FREE SPIN  {time}", { time = "00:00:00" })
								end, Layout.CLOCK_TEXT, 320),
								TextColor3 = Palette.Lavender,
								-- Translated here, with its clock in it: rewritten every second.
								AutoLocalize = false,
								Text = function()
									return Translate.F(
										"NEXT FREE SPIN  {time}",
										{ time = formatCountdown(state.SecondsLeft()) }
									)
								end,
							}),
							picker,
						}),
					}),
				}),
			}),
			create("Frame")({
				Name = "Fx",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 3,
				fx,
			}),
		}),
	},
		{
			-- On a turn of its own while the screen is shut.
			Kept.Later(function(): Frame
				return oddsPanel(state, elapsed, lift, shape)
			end, state.IsOpen),
			flights,
		},
		shake
end

return Screen
