--!nonstrict
-- A board's title, on the studded band over it (the Sign.Face plate between its two neon lines), as the house writes
-- a title: the board's mark either side of its name, both lettered in the board's colour (Lettered), lit past the
-- bloom's threshold, a light crossing the words now and then. It has a SurfaceGui of its own: its light moves while a player is near,
-- and a write lays out the whole gui.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source

local Sign = {}

-- A plate's canvas is its front face at PX_PER_STUD px a stud; the words and marks are shares of its height, and the
-- whole row shrinks to fit a narrow plate (the donations board's).
local PX_PER_STUD = 1400 / 15.8

local Tune = table.freeze({
	TEXT = 0.67,
	MARK = 0.77,
	GAP = 34,
	-- The row keeps this much of the plate's width clear at each end.
	MARGIN = 40,
	-- The light across the words: SWEEP seconds across, every SWEEP_EVERY.
	SWEEP = 0.9,
	SWEEP_EVERY = 5.5,
	BRIGHTNESS = 2.2,
})

local MARKS = table.freeze({
	Kills = EIcons.Skull,
	Wave = EIcons.WaveFlag,
	Donations = EIcons.DonateBill,
})

export type TSign = {
	-- The light's place across the words, -1 (off the left) to 1 (off the right).
	Sweep: vide.Source<number>,
}

function Sign.New(): TSign
	return { Sweep = source(-1) }
end

-- The light across the words at `now` (seconds on any clock that runs): written only while it crosses.
function Sign.Step(sign: TSign, now: number)
	local into = now % Tune.SWEEP_EVERY
	local sweep = if into < Tune.SWEEP then -1 + 2 * into / Tune.SWEEP else -1
	if sweep ~= sign.Sweep() then sign.Sweep(sweep) end
end

-- The title's SurfaceGui, on `face`.
function Sign.Build(board: Types.TBoard, sign: TSign, face: BasePart): SurfaceGui
	local canvas = Vector2.new(math.round(face.Size.X * PX_PER_STUD), math.round(face.Size.Y * PX_PER_STUD))
	local markSize = math.round(canvas.Y * Tune.MARK)
	-- Shrunk once, if the words and the marks run past the plate. The words are measured by TextService, never off the
	-- label: its TextBounds follow the UIScale this sets, and each fit moved them again (the title jittered for good).
	local fit = source(1)
	local textSize = math.round(canvas.Y * Tune.TEXT)
	local function mark(order: number): Frame
		return Lettered.Picture({
			LayoutOrder = order,
			Picture = MARKS[board.Stat],
			Longest = markSize,
			LetterSize = textSize,
			Color = board.Accent,
		})
	end
	-- Measured as lettered, in the player's language, again as it changes (deferred: no source set inside the effect).
	vide.effect(function()
		local title = Translate.T(LeaderboardsCore.TITLES[board.Stat])
		task.defer(function()
			local params = Instance.new("GetTextBoundsParams")
			params.Text = title
			params.Font = Theme.Font.Display
			params.Size = textSize
			params.Width = math.huge
			local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
			if not ok then return end
			local width = bounds.X + 2 * (markSize + Tune.GAP)
			local room = canvas.X - 2 * Tune.MARGIN
			fit(if width > room then room / width else 1)
		end)
	end)

	return create("SurfaceGui")({
		Name = `LeaderboardSign{board.Stat}`,
		Adornee = face,
		Face = Enum.NormalId.Front,
		ResetOnSpawn = false,
		LightInfluence = 0,
		Brightness = Tune.BRIGHTNESS,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = canvas,
		create("Frame")({
			Name = "Row",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = fit }),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Tune.GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			mark(1),
			Lettered.Words({
				Name = "Title",
				LayoutOrder = 2,
				Text = LeaderboardsCore.TITLES[board.Stat],
				Size = textSize,
				Color = board.Accent,
				Shine = sign.Sweep,
			}),
			mark(3),
		}),
	}) :: SurfaceGui
end

return Sign
