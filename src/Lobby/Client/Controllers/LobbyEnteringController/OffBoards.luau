--!nonstrict
-- The results' word that the run counted on no leaderboard, at the bottom left across from LOBBY: only for a run
-- something was bought in with Robux (TMatchRecord.WasBought; LeaderboardService posts nothing of a run from then on).
-- Said here, after the run, and never as something is bought. A notice in the house look with no line inset round it:
-- the warning, OFF THE LEADERBOARDS in gold and why under it. It drops in a beat after LOBBY.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font

-- Px at 1080: from the screen's left, its bottom on LOBBY's (Stats' LOBBY_Y + LOBBY_HEIGHT), as far in from the left
-- as the stats column is from the right. On a touch screen it stands over Roblox's thumbstick (its top about 818,
-- UI.md "Phones, round 2").
local Layout = table.freeze({
	LEFT = 40,
	BOTTOM = 1018,
	TOUCH_BOTTOM = 800,
	-- Its width is the words' (measured) and the room either side of them: SIZE.X until they are measured.
	SIZE = Vector2.new(610, 84),
	RIGHT = 28,
	PICTURE = 52,
	PICTURE_X = 22,
	WORDS_X = 92,
	WORD_Y = 22,
	WORD_TEXT = 21,
	LINE_Y = 52,
	LINE_TEXT = 23,
	-- The widest it may grow, for the group that fades it.
	MOST = 900,
	-- Room round the panel in its fading group, for its glow (a CanvasGroup clips).
	MARGIN = 40,
})

-- After LOBBY's (Stats' LOBBY_DELAY).
local DELAY = 1.2

local WORD = Translate.Mark("OFF THE LEADERBOARDS")
local LINE = Translate.Mark("Something was bought with Robux in this run.")

local OffBoards = {}

-- How wide `text` is drawn at `size` in `font`; an estimate when TextService cannot say (it throws on a failed font
-- load), so the card is never left unsized. Yields.
local function measure(params: GetTextBoundsParams, text: string, size: number, font: Font): number
	params.Text = text
	params.Font = font
	params.Size = math.max(1, size - TextSizeBoost())
	local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
	return if ok then bounds.X else (utf8.len(text) or #text) * size * 0.6
end

function OffBoards.Build(state: Types.TState, clock: Types.TClock): CanvasGroup
	local width = source(Layout.SIZE.X)
	-- Measured as the engine draws the labels, in the player's language, again as it changes (deferred: no source is
	-- set inside the effect).
	vide.effect(function()
		local word, line = Translate.T(WORD), Translate.T(LINE)
		task.defer(function()
			local params = Instance.new("GetTextBoundsParams")
			params.Width = 100000
			local words = math.max(
				measure(params, word, Layout.WORD_TEXT, Font.Display),
				measure(params, line, Layout.LINE_TEXT, Font.DisplayBold)
			)
			params:Destroy()
			width(math.min(math.ceil(Layout.WORDS_X + words + Layout.RIGHT), Layout.MOST))
		end)
	end)
	local isShown = function(): boolean
		local record = state.Record()
		return record ~= nil and record.WasBought == true
	end

	return create("CanvasGroup")({
		Name = "OffBoards",
		Visible = isShown,
		Position = function()
			local drop = ScreenMotion.Timing.PIECE_DROP
				* (1 - Motion.Decelerate(clock.Since(DELAY, ScreenMotion.Timing.IN)))
			local bottom = if Pad.IsTouch() then Layout.TOUCH_BOTTOM else Layout.BOTTOM
			return UDim2.fromOffset(
				Layout.LEFT - Layout.MARGIN,
				bottom - Layout.SIZE.Y - Layout.MARGIN - math.round(drop)
			)
		end,
		Size = UDim2.fromOffset(Layout.MOST + 2 * Layout.MARGIN, Layout.SIZE.Y + 2 * Layout.MARGIN),
		BackgroundTransparency = 1,
		ZIndex = 3,
		GroupTransparency = function()
			if not state.IsOpen() then return 1 - clock.Shown() end
			return 1 - ScreenMotion.Shown(true, clock.Elapsed(), DELAY)
		end,
		Components.Panel({ HasInsetLine = false }, {
			Name = "Panel",
			Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
			Size = function()
				return UDim2.fromOffset(width(), Layout.SIZE.Y)
			end,
			Components.Picture(EIcons.Warning, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Layout.PICTURE_X, 0.5, 0),
				Size = Components.PictureBox(Layout.PICTURE),
				ZIndex = 3,
			}),
			create("TextLabel")({
				Name = "Word",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.WORD_Y),
				Size = UDim2.fromOffset(Layout.MOST, Layout.WORD_TEXT),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Layout.WORD_TEXT,
				TextColor3 = Palette.Gold,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = WORD,
				ZIndex = 3,
			}),
			create("TextLabel")({
				Name = "Line",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.LINE_Y),
				Size = UDim2.fromOffset(Layout.MOST, Layout.LINE_TEXT),
				BackgroundTransparency = 1,
				FontFace = Font.DisplayBold,
				TextSize = Layout.LINE_TEXT,
				TextColor3 = Palette.White,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = LINE,
				ZIndex = 3,
			}),
		}),
	}) :: CanvasGroup
end

return OffBoards
