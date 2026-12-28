--!nonstrict
-- The shop's sign, top left: WEB OF FORTUNE beside its wheel (her web and the roll), a cobweb in the panel's corner,
-- the time to the next cocoons counting down over a thread of silk that burns away with it, and by when a Mythic and a
-- Legendary are sure to hang. A glass panel as wide and as tall as RESTOCK and its odds across from it, so words never
-- lie on her bright web. The wheel ticks with the clock, a notch a second, and is spun whenever new cocoons come.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

local Sign = {}

-- From the panel's top left, in px at 1080.
local Layout = table.freeze({
	PAD = 20,
	-- The Queen and her wheel, and in shares of that box where the wheel's middle is and how big its picture
	-- (Assets/ui/rendered/badge_pictures/spin.py prints both).
	WHEEL = 126,
	WHEEL_AT = Vector2.new(68, 66),
	TURNING_AT = UDim2.fromScale(0.5, 0.6958),
	TURNING = UDim2.fromScale(0.6005, 0.6005),
	WORDS_X = 130,
	KICKER_Y = 32,
	KICKER_TEXT = 26,
	NAME_Y = 76,
	NAME_TEXT = 53,
	RULE_Y = 126,
	TIMER_Y = 155,
	CAPTION_TEXT = 20,
	CAPTION_CLEAR = 120,
	TIMER_TEXT = 40,
	THREAD_Y = 185,
	THREAD = 8,
	SURE_Y = 220,
	ROWS_Y = 242,
	ROW = 34,
	TAG_WIDTH = 150,
	TAG_HEIGHT = 28,
	TAG_TEXT = 20,
	TIME_TEXT = 22,
	-- The match's own web picture, its hub on the panel's top right corner.
	COBWEB = 250,
	COBWEB_IMAGE = "rbxassetid://125570642499933",
})
Sign.HEIGHT = 338

local Timing = table.freeze({
	-- The wheel: one turn as the screen opens, three as new cocoons come, and a notch a second.
	OPEN_SPIN = 1.2,
	ROLL_SPIN = 2.1,
	ROLL_TURNS = 3,
	NOTCH = 6,
	TICK = 0.28,
	TICK_DAMPING = 0.42,
})
local SILK = Color3.fromRGB(238, 241, 247)
local TRACK = Color3.fromRGB(8, 6, 18)
local TRACK_EDGE = Color3.fromRGB(70, 58, 110)
local MYTHIC = Theme.Rarities.Mythic.Accent

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
		props,
	})
end

-- 18:16, or 3:18:16 past the hour.
local function clockWord(seconds: number): string
	if seconds < 3600 then return string.format("%d:%02d", seconds // 60, seconds % 60) end
	return string.format("%d:%02d:%02d", seconds // 3600, seconds // 60 % 60, seconds % 60)
end

local function wheel(state: Types.TState, elapsed: () -> number): Frame
	-- Derived, so the turns are written only while they run.
	local spun = derive(function(): number
		local opened = if state.IsOpen()
			then 1 - Motion.Decelerate(Motion.Progress(elapsed(), 0, Timing.OPEN_SPIN))
			else 0
		local rolled = 1 - Motion.Decelerate(Motion.Progress(state.Now(), state.DealtAt(), Timing.ROLL_SPIN))
		return -360 * (opened + (if rolled < 1 then Timing.ROLL_TURNS * rolled else 0))
	end)
	-- It turns on with every second, a little past its notch and back, as a wheel against its stop. The seconds are
	-- counted here: off the time left, a new half hour would spring it back all 30 of its turns at once.
	local ticks = vide.source(0)
	vide.effect(function()
		state.SecondsLeft()
		vide.untrack(function()
			ticks(ticks() + 1)
		end)
	end)
	local notch = Hand.Spring(function(): number
		return ticks() * Timing.NOTCH
	end, Timing.TICK, Timing.TICK_DAMPING)

	return create("Frame")({
		Name = "Wheel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.WHEEL_AT.X, Layout.WHEEL_AT.Y),
		Size = UDim2.fromOffset(Layout.WHEEL, Layout.WHEEL),
		BackgroundTransparency = 1,
		ZIndex = 6,
		create("UIScale")({
			Scale = function()
				if not state.IsOpen() then return 1 end
				return math.max(Motion.OutBack(Motion.Progress(elapsed(), 0.05, 0.42)), 0.001)
			end,
		}),
		-- The Queen holds it still: only the wheel turns, under her.
		Components.Picture(EIcons.WebWheel, {
			Name = "Turning",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = Layout.TURNING_AT,
			Size = Layout.TURNING,
			Rotation = function()
				return (spun() + notch()) % 360
			end,
			ZIndex = 6,
		}),
		Components.Picture(EIcons.WebQueen, {
			Name = "Queen",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 7,
		}),
	})
end

-- A rarity's row: its tag as the cards wear it, and the longest it can be away.
local function sureRow(state: Types.TState, name: string, index: number, windows: () -> number): Frame
	local look = Theme.Rarities[name]
	return create("Frame")({
		Name = name,
		-- Nothing is promised of a rarity whose every weapon is switched off (BlackMarketCore.GuaranteedIn).
		Visible = function()
			return windows() > 0
		end,
		Position = UDim2.fromOffset(Layout.PAD, Layout.ROWS_Y + (index - 1) * Layout.ROW),
		Size = UDim2.new(1, -2 * Layout.PAD, 0, Layout.ROW),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Components.Tag({
			Accent = look.Accent,
			Text = look.Text,
			IsInk = look.IsInk,
			Width = Layout.TAG_WIDTH,
			Height = Layout.TAG_HEIGHT,
			TextSize = TextFit.Fit(look.Text, Layout.TAG_TEXT, Layout.TAG_WIDTH - 12),
		}, {
			Name = "Rarity",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			ZIndex = 5,
		}),
		Lettered.Words({
			Name = "Time",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = Layout.TIME_TEXT,
			Color = look.Accent,
			TextXAlignment = Enum.TextXAlignment.Right,
			IsVerbatim = true,
			ZIndex = 5,
			Text = function()
				return clockWord(state.SecondsLeft() + (windows() - 1) * BlackMarketCore.WINDOW_SECONDS)
			end,
		}),
	})
end

-- The sign, `width` wide, `props` placing it. `shown` (0 to 1) fades it aside while a sale's show plays.
function Sign.Build(
	state: Types.TState,
	width: number,
	elapsed: () -> number,
	shown: () -> number,
	props: { [any]: any }
): Frame
	local isLast = derive(function(): boolean
		return state.SecondsLeft() <= 60
	end)
	-- The last minute beats, a punch a second.
	local beat, strike = Hand.Kick(0.3, 0.5)
	vide.effect(function()
		state.SecondsLeft()
		vide.untrack(function()
			if isLast() and state.IsOpen() then strike(0.14) end
		end)
	end)
	local left = Hand.Spring(function(): number
		return math.clamp(state.SecondsLeft() / BlackMarketCore.WINDOW_SECONDS, 0, 1)
	end, 0.5)
	local threadColor = function(): Color3
		return if isLast() then MYTHIC elseif state.IsOwnStock() then Palette.Violet else SILK
	end

	return create("Frame")({
		Name = "Sign",
		Size = UDim2.fromOffset(width, Sign.HEIGHT),
		BackgroundTransparency = 1,
		Visible = function()
			return shown() > 0.01
		end,
		props,
		Components.FadeGroup("Fade", shown, { Size = UDim2.fromScale(1, 1) }, {
			Components.Panel({ GlowTransparency = 0.6, HasInsetLine = false, Tall = true, Brackets = true }, {
				Name = "Panel",
				Size = UDim2.fromScale(1, 1),
				create("Frame")({
					Name = "Corner",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.new(1, -6, 1, -6),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 3,
					create("ImageLabel")({
						Name = "Cobweb",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(1, -6, 0, 6),
						Size = UDim2.fromOffset(Layout.COBWEB, Layout.COBWEB),
						BackgroundTransparency = 1,
						Image = Layout.COBWEB_IMAGE,
						ImageTransparency = 0.72,
						ZIndex = 3,
					}),
				}),
				wheel(state, elapsed),
				-- Lettered: her silk's steel over the fortune's gold.
				Lettered.Words({
					Name = "Kicker",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function()
						return UDim2.fromOffset(
							Layout.WORDS_X + math.round(ScreenMotion.Title(state.IsOpen(), elapsed(), 0.04)),
							Layout.KICKER_Y
						)
					end,
					Size = Layout.KICKER_TEXT,
					MaxWidth = width - Layout.WORDS_X - Layout.PAD,
					Color = Palette.Steel,
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = "WEB OF",
					ZIndex = 5,
				}),
				Lettered.Words({
					Name = "Name",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function()
						return UDim2.fromOffset(
							Layout.WORDS_X + math.round(ScreenMotion.Title(state.IsOpen(), elapsed(), 0.1)),
							Layout.NAME_Y
						)
					end,
					Size = Layout.NAME_TEXT,
					MaxWidth = width - Layout.WORDS_X - Layout.PAD,
					Color = Palette.Gold,
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = "FORTUNE",
					ZIndex = 5,
				}),
				Components.Hairline(1, Heading.RULE, Heading.RULE_TRANSPARENCY, {
					Position = UDim2.fromOffset(Layout.PAD, Layout.RULE_Y),
					Size = UDim2.new(1, -2 * Layout.PAD, 0, 1),
					ZIndex = 5,
				}),
				label({
					Name = "Caption",
					Position = UDim2.fromOffset(Layout.PAD, Layout.TIMER_Y),
					-- As far as the timer's widest clock (an hour's) leaves.
					Size = UDim2.fromOffset(width - 2 * Layout.PAD - Layout.CAPTION_CLEAR, Layout.CAPTION_TEXT + 6),
					TextSize = TextFit.Fit(function()
						return if state.IsOwnStock() then "YOUR ROLL ENDS IN" else "NEW COCOONS IN"
					end, Layout.CAPTION_TEXT, width - 2 * Layout.PAD - Layout.CAPTION_CLEAR),
					TextColor3 = Palette.Lavender,
					Text = function()
						return if state.IsOwnStock() then "YOUR ROLL ENDS IN" else "NEW COCOONS IN"
					end,
				}),
				Lettered.Words({
					Name = "Timer",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -Layout.PAD, 0, Layout.TIMER_Y - 1),
					Size = Layout.TIMER_TEXT,
					TextXAlignment = Enum.TextXAlignment.Right,
					IsVerbatim = true,
					ZIndex = 5,
					Color = function(): Color3
						return if isLast() then MYTHIC else Palette.Gold
					end,
					Text = function()
						return clockWord(state.SecondsLeft())
					end,
					create("UIScale")({
						Scale = function()
							return 1 + beat()
						end,
					}),
				}),
				create("Frame")({
					Name = "Thread",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(Layout.PAD, Layout.THREAD_Y),
					Size = UDim2.new(1, -2 * Layout.PAD, 0, Layout.THREAD),
					BackgroundColor3 = TRACK,
					BorderSizePixel = 0,
					ZIndex = 5,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
					create("UIStroke")({
						Color = TRACK_EDGE,
						Thickness = 1,
						BorderStrokePosition = Enum.BorderStrokePosition.Inner,
					}),
					create("Frame")({
						Name = "Fill",
						Size = function()
							return UDim2.fromScale(left(), 1)
						end,
						BackgroundColor3 = threadColor,
						BorderSizePixel = 0,
						ZIndex = 6,
						create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
					}),
				}),
				Heading.Title("Section", { Text = "GUARANTEED IN" }, {
					Position = UDim2.fromOffset(Layout.PAD, Layout.SURE_Y),
				}),
				sureRow(state, "Mythic", 1, state.MythicIn),
				sureRow(state, "Legendary", 2, state.LegendaryIn),
				Components.Sheen(function(): number
					return ScreenMotion.Landed(state.IsOpen(), elapsed(), 0)
				end, 7, width / Sign.HEIGHT),
			}),
		}),
	}) :: Frame
end

return Sign
