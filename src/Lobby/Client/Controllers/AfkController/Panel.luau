--!nonstrict
-- The AFK world's panel, in a gui of its own under the lobby HUD's top row: his glass panel with AFK WORLD and the
-- session's clock over what it has paid (the Gems and the XP, counting up as each payout lands in the HUD), what the
-- next one pays and when, a bar filling toward it, and LOBBY. A payout flashes the bar, sweeps the panel, rings the
-- gem once and lifts its +Gems and +XP off the chips while its pieces fly into the HUD (AfkController). Under it, a
-- line says when an idle player is about to be moved, or that a move failed. It slides in and out with the HUD.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Panel = {}

-- Design px at 1080, on the HUD's scale. The panel's size and its gap under the top row; inside it the content's
-- left and right, the title row's middle, the chips' row's middle, the bar's top, width and height; LOBBY's plate
-- on the right; the line under the panel.
local Layout = table.freeze({
	SIZE = Vector2.new(740, 140),
	GAP = 26,
	LEFT = 28,
	RIGHT = 560,
	-- The snacks found, between the title and the session's clock.
	SNACKS_X = 316,
	SNACKS_TEXT = 26,
	TITLE_Y = 34,
	CHIPS_Y = 82,
	CHIP_PICTURE = 46,
	CHIP_TEXT = 34,
	CHIP_WORD = 21,
	CHIP_GAP = 56,
	NEXT_TEXT = 21,
	BAR_Y = 114,
	BAR_HEIGHT = 10,
	LOBBY = Vector2.new(144, 104),
	LOBBY_RIGHT = 18,
	LOBBY_PICTURE = 46,
	LOBBY_TEXT = 24,
	STATUS_GAP = 14,
	STATUS_TEXT = 22,
	-- The +Gems and +XP lifted off the chips on a payout.
	POP_TEXT = 28,
	POP_RISE = 18,
})
Panel.Layout = Layout

-- The bar's length in design px, the countdown beside it: the fill is written in whole ones (AfkController).
local NEXT_WIDTH = 132
Panel.BAR_WIDTH = Layout.RIGHT - Layout.LEFT - NEXT_WIDTH

local Timing = table.freeze({
	-- Its slide in with the HUD, after the top row's.
	ARRIVE_DELAY = 0.35,
	-- A payout: the bar's flash, the sweep, the ring, the lifted figures, the chip's pulse on each landing.
	FLASH = 0.4,
	SWEEP = 0.7,
	RING = 0.5,
	POP = 1.3,
	POP_STAGGER = 0.12,
	PULSE = 0.22,
	-- The line under the panel comes in and goes.
	STATUS_IN = 0.25,
})
Panel.MOTION_SECONDS = Timing.POP + Timing.POP_STAGGER

-- His gem blue (GemPayout's), the bar's fill lit along its top.
local GEM_BLUE = Color3.fromRGB(89, 191, 255)
local GEM_LIGHT = Color3.fromRGB(190, 236, 255)

-- 3725 -> "1:02:05", 65 -> "1:05".
local function clock(seconds: number): string
	seconds = math.max(math.floor(seconds), 0)
	local hours = seconds // 3600
	local minutes = seconds // 60 % 60
	if hours > 0 then return string.format("%d:%02d:%02d", hours, minutes, seconds % 60) end
	return string.format("%d:%02d", minutes, seconds % 60)
end
Panel.Clock = clock

-- An XP figure: whole, or to a tenth under ten.
local function xpFigure(value: number): string
	if value >= 10 or value % 1 == 0 then return tostring(math.floor(value)) end
	return string.format("%.1f", math.floor(value * 10) / 10)
end

-- A chip: its picture (pulsing by `pulse`, 0 to 1) and its figure lettered in `color`, the figure slamming in on each
-- change (on `now`), then its word, laid left to right from the frame's left on its middle line, and what a payout
-- lifts off it (`popped`) just past the word. Returns the row and the picture, which the payout's pieces leave from.
local function chip(
	picture: string,
	figure: () -> string,
	word: string,
	color: Color3,
	now: () -> number,
	pulse: () -> number,
	order: number,
	popped: Frame
): (Frame, Frame)
	local pictureBox = Components.PictureBox(Layout.CHIP_PICTURE)
	local glyph = Lettered.Picture({
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Picture = picture,
		Longest = Layout.CHIP_PICTURE,
		LetterSize = Layout.CHIP_TEXT,
		Color = color,
		ZIndex = 5,
		create("UIScale")({
			Scale = function()
				return 1 + 0.22 * pulse()
			end,
		}),
	})
	-- Stamped as the figure changes; its first value is no change, so nothing slams on load.
	local changedAt = source(-math.huge)
	local last: string? = nil
	vide.effect(function()
		local text = figure()
		vide.untrack(function()
			if last ~= nil and text ~= last then changedAt(now()) end
			last = text
		end)
	end)

	local row = create("Frame")({
		Name = word,
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, Layout.CHIP_PICTURE),
		BackgroundTransparency = 1,
		ZIndex = 5,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		-- The list places the slot; the pulse is on the picture inside it, so it never shoves the figure.
		create("Frame")({
			Name = "PictureSlot",
			LayoutOrder = 1,
			Size = pictureBox,
			BackgroundTransparency = 1,
			ZIndex = 5,
			glyph,
		}),
		Lettered.Words({
			Name = "Figure",
			LayoutOrder = 2,
			Text = figure,
			IsVerbatim = true,
			Size = Layout.CHIP_TEXT,
			Color = color,
			Clock = now,
			SlamAt = changedAt,
			ZIndex = 5,
		}),
		create("TextLabel")({
			Name = "Word",
			LayoutOrder = 3,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.CHIP_TEXT),
			BackgroundTransparency = 1,
			FontFace = Font.DisplayBold,
			TextSize = Layout.CHIP_WORD,
			TextColor3 = Palette.Lavender,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			Text = word,
			ZIndex = 5,
		}),
		-- No width of its own, so the row is laid out the same with or without it.
		create("Frame")({
			Name = "PopSlot",
			LayoutOrder = 4,
			Size = UDim2.fromOffset(0, Layout.CHIP_PICTURE),
			BackgroundTransparency = 1,
			ZIndex = 8,
			popped,
		}),
	})
	return row, glyph
end

-- A figure lifted off a chip on a payout, just past its word: it slams in (Lettered), rises a little and fades, `delay`
-- after the payout.
local function pop(state: Types.TAfkState, text: () -> string, color: Color3, delay: number): Frame
	local landsAt = function(): number
		return state.PaidAt() + delay
	end
	local t = function(): number
		return Progress(state.Now(), landsAt(), Timing.POP)
	end
	local isShown = derive(function(): boolean
		local at = state.Now() - landsAt()
		return at >= 0 and at < Timing.POP
	end)

	return Lettered.Words({
		Name = "Pop",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			local rise = Motion.Decelerate(t())
			return UDim2.fromOffset(4, Layout.CHIP_PICTURE / 2 - math.round(Layout.POP_RISE * rise))
		end,
		Visible = isShown,
		Text = text,
		IsVerbatim = true,
		Size = Layout.POP_TEXT,
		Color = color,
		Clock = state.Now,
		SlamAt = landsAt,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = function()
			local at = t()
			return if at < 0.6 then 0 else (at - 0.6) / 0.4
		end,
		ZIndex = 8,
	})
end

-- LOBBY: his dark plate, the home picture over the word.
local function lobbyButton(actions: Types.TAfkActions, isLive: () -> boolean): TextButton
	local hand = Hand.React("Operate", isLive)

	return Components.Button({
		Name = "Lobby",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromOffset(Layout.SIZE.X - Layout.LOBBY_RIGHT, Layout.SIZE.Y / 2),
		Size = UDim2.fromOffset(Layout.LOBBY.X, Layout.LOBBY.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Activated = function()
			hand.Commit()
			actions.Leave()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		-- No brackets of its own: inside the panel they would stand on the panel's.
		Components.DarkPlate({ Glow = Palette.Violet }, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
			Hand.WashLayer(hand, 7, 3),
			Components.Sheen(hand.Glint, 7, Layout.LOBBY.X / Layout.LOBBY.Y),
			Components.Picture(EIcons.Home, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.LOBBY.X / 2, 38),
				Size = Components.PictureBox(Layout.LOBBY_PICTURE),
				ZIndex = 6,
			}),
			create("TextLabel")({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.LOBBY.X / 2, 80),
				Size = UDim2.fromOffset(Layout.LOBBY.X - 20, Layout.LOBBY_TEXT),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Layout.LOBBY_TEXT,
				TextColor3 = Palette.White,
				Text = "LOBBY",
				ZIndex = 6,
			}),
		}),
	}) :: TextButton
end

-- The panel's gui. Returns it, the Gems chip's picture and the XP chip's (the payout's pieces leave from them), and how far
-- down the panel and the line under it reach, in the HUD's px from the screen's top (0 while it is away).
function Panel.Build(
	state: Types.TAfkState,
	host: Types.THost,
	held: Types.THeld,
	actions: Types.TAfkActions
): (ScreenGui, Frame, Frame, () -> number)
	local away = host.Away(Timing.ARRIVE_DELAY)
	local landed = host.Landing(Timing.ARRIVE_DELAY)
	local gone = function(): number
		return if state.IsLive() then away() else 1
	end

	local shownGems = derive(function(): string
		return "+" .. Components.Commas(math.max(state.Gems() - held.Gems(), 0))
	end)
	local shownXp = derive(function(): string
		return "+" .. xpFigure(math.max(state.Xp() - held.Xp(), 0))
	end)
	local pulse = function(): number
		return 1 - Motion.Decelerate(Progress(state.Now(), state.LandedAt(), Timing.PULSE))
	end
	local gemsPop = pop(state, function()
		return `+{state.PaidGems()}`
	end, GEM_BLUE, 0)
	local xpPop = pop(state, function()
		return `+{xpFigure(state.PaidXp())}`
	end, Palette.Lavender, Timing.POP_STAGGER)
	local gemsRow, gemsGlyph = chip(EIcons.Gem, shownGems, "GEMS", GEM_BLUE, state.Now, pulse, 1, gemsPop)
	local xpRow, xpGlyph = chip(EIcons.Rank, shownXp, "XP", Palette.Lavender, state.Now, function()
		return 0
	end, 2, xpPop)

	local session = derive(function(): string
		return clock(state.Seconds() + math.max(state.Clock() - state.SecondsAt(), 0))
	end)
	local nextIn = derive(function(): string
		local left = math.ceil(math.max(state.NextAt() - state.Clock(), 0))
		return Translate.F("+{gems} IN {time}", { gems = state.GemsPer(), time = clock(left) })
	end)

	local flash = function(): number
		return 1 - Progress(state.Now(), state.PaidAt(), Timing.FLASH)
	end
	local sweep = function(): number
		local at = state.Now() - state.PaidAt()
		return if at < 0 or at > Timing.SWEEP then 0 else at / Timing.SWEEP
	end
	local ring = function(): number
		return Progress(state.Now(), state.PaidAt(), Timing.RING)
	end

	local statusShown = derive(function(): number
		if state.Status() == "" then return 0 end
		return Motion.Decelerate(Progress(state.Now(), state.StatusAt(), Timing.STATUS_IN))
	end)

	local panel = Components.Panel({ Brackets = true }, {
		Name = "Panel",
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		ZIndex = 2,
		Components.Sheen(landed, 9, Layout.SIZE.X / Layout.SIZE.Y),
		Components.Sheen(sweep, 9, Layout.SIZE.X / Layout.SIZE.Y),
		Heading.Title("Panel", { Text = "AFK WORLD" }, {
			Position = UDim2.fromOffset(Layout.LEFT, Layout.TITLE_Y),
		}),
		Heading.Info({ Text = session, Glyph = EIcons.Stopwatch }, {
			Position = UDim2.fromOffset(Layout.RIGHT, Layout.TITLE_Y),
		}),
		Lettered.Amount({
			Name = "Snacks",
			Lead = EIcons.BoxSnack,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.SNACKS_X, Layout.TITLE_Y),
			Size = Layout.SNACKS_TEXT,
			Color = Palette.Gold,
			Text = function()
				return `+{state.Snacks()}`
			end,
			Clock = state.Now,
			SlamAt = state.SnackAt,
			Visible = function()
				return state.Snacks() > 0
			end,
			ZIndex = 5,
		}),
		create("Frame")({
			Name = "Chips",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.LEFT - 4, Layout.CHIPS_Y),
			Size = UDim2.fromOffset(Layout.RIGHT - Layout.LEFT, Layout.CHIP_PICTURE),
			BackgroundTransparency = 1,
			ZIndex = 5,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Layout.CHIP_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			gemsRow,
			xpRow,
		}),
		create("TextLabel")({
			Name = "Next",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromOffset(Layout.RIGHT, Layout.BAR_Y + Layout.BAR_HEIGHT / 2),
			Size = UDim2.fromOffset(NEXT_WIDTH - 8, Layout.NEXT_TEXT),
			BackgroundTransparency = 1,
			FontFace = Font.DisplayBold,
			TextSize = Layout.NEXT_TEXT,
			TextColor3 = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = nextIn,
			AutoLocalize = false,
			ZIndex = 5,
		}),
		-- The ring off the gem, once a payout: a square of the house look, growing and fading.
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				Layout.LEFT - 4 + Components.PictureBox(Layout.CHIP_PICTURE).X.Offset / 2,
				Layout.CHIPS_Y
			),
			Size = function()
				local side = math.round(Layout.CHIP_PICTURE * (0.8 + 1.1 * Motion.Decelerate(ring())))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Visible = derive(function(): boolean
				local t = ring()
				return t > 0 and t < 1
			end),
			ZIndex = 6,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({
				Color = GEM_LIGHT,
				Thickness = 3,
				Transparency = function()
					return 0.1 + 0.9 * ring()
				end,
			}),
		}),
		create("Frame")({
			Name = "Track",
			Position = UDim2.fromOffset(Layout.LEFT, Layout.BAR_Y),
			Size = UDim2.fromOffset(Panel.BAR_WIDTH, Layout.BAR_HEIGHT),
			BackgroundColor3 = Palette.Ink,
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, Layout.BAR_HEIGHT / 2) }),
			create("Frame")({
				Name = "Fill",
				Size = function()
					return UDim2.fromOffset(math.max(state.Fill(), Layout.BAR_HEIGHT), Layout.BAR_HEIGHT)
				end,
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 6,
				create("UICorner")({ CornerRadius = UDim.new(0, Layout.BAR_HEIGHT / 2) }),
				create("UIGradient")({
					Rotation = 90,
					Color = ColorSequence.new(GEM_LIGHT, GEM_BLUE),
				}),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BackgroundTransparency = function()
					return 1 - 0.9 * flash()
				end,
				Visible = derive(function(): boolean
					return flash() > 0
				end),
				BorderSizePixel = 0,
				ZIndex = 7,
				create("UICorner")({ CornerRadius = UDim.new(0, Layout.BAR_HEIGHT / 2) }),
			}),
		}),
		lobbyButton(actions, function()
			return gone() < 0.5
		end),
	})

	local status = Lettered.Words({
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(Layout.SIZE.X / 2, Layout.SIZE.Y + Layout.STATUS_GAP),
		Visible = derive(function(): boolean
			return statusShown() > 0
		end),
		-- Said in the player's language already (AfkController's say).
		Text = state.Status,
		IsVerbatim = true,
		Size = Layout.STATUS_TEXT,
		Color = function(): Color3
			return if state.StatusKind() == "Bad" then Palette.Pink else Palette.Gold
		end,
		Clock = state.Now,
		SlamAt = state.StatusAt,
		TextTransparency = function()
			return 1 - statusShown()
		end,
		ZIndex = 4,
	})

	local gui = create("ScreenGui")({
		Name = "Afk",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- With the player list, under every lobby screen (5): it steps aside for them anyway.
		DisplayOrder = 4,
		Enabled = function()
			return gone() < 1
		end,
		-- Laid from the screen's top on the HUD's scale, as the top row is, so it hangs under it at every size.
		create("Frame")({
			Name = "Root",
			Size = function()
				local scale = state.Scale()
				return UDim2.fromScale(1 / scale, 1 / scale)
			end,
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.Scale }),
			create("Frame")({
				Name = "Holder",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = function()
					local top = host.TopRowBottom + Layout.GAP
					local travel = top + Layout.SIZE.Y + 40
					return UDim2.new(0.5, 0, 0, math.round(top - travel * gone()))
				end,
				Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
				BackgroundTransparency = 1,
				Interactable = function()
					return gone() == 0 and not host.IsCovered()
				end,
				panel,
				status,
			}),
		}),
	})

	local bottom = derive(function(): number
		if gone() >= 1 then return 0 end
		local line = if statusShown() > 0 then Layout.STATUS_GAP + Layout.STATUS_TEXT else 0
		return host.TopRowBottom + Layout.GAP + Layout.SIZE.Y + line
	end)

	return gui, gemsGlyph, xpGlyph, bottom
end

return Panel
