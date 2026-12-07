--!nonstrict
-- A board's title, on the studded band over it (the Sign.Face plate between its two neon lines), as the house writes
-- a title: the board's mark either side of its name, white rimmed in the board's colour, lit past the bloom's
-- threshold, a light crossing it now and then. It has a SurfaceGui of its own: its light moves while a player is near,
-- and a write lays out the whole gui.
--
-- Waking, the band comes on as a neon tube does: its lines and words flicker on in a few stutters (FLICKER), the
-- board's edge with them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source

local Sign = {}

-- The plate is 15.8 x 1.88 studs.
Sign.CANVAS = Vector2.new(1400, 167)

local Tune = table.freeze({
	TEXT = 112,
	MARK = 128,
	GAP = 34,
	-- The light across the words: SWEEP seconds across, every SWEEP_EVERY.
	SWEEP = 0.9,
	SWEEP_EVERY = 5.5,
	BRIGHTNESS = 2.2,
	-- The stutter of a tube coming on: seconds from waking, each lit (true) or dark until the next.
	FLICKER = {
		{ 0, false },
		{ 0.05, true },
		{ 0.1, false },
		{ 0.22, true },
		{ 0.27, false },
		{ 0.33, true },
		{ 0.36, false },
		{ 0.5, true },
	},
})
Sign.FLICKER_SECONDS = 0.5

local MARKS = table.freeze({
	Kills = EIcons.Skull,
	Wave = EIcons.WaveFlag,
})

export type TSign = {
	-- The light's place across the words, -1 (off the left) to 1 (off the right).
	Sweep: vide.Source<number>,
	IsLit: vide.Source<boolean>,
}

function Sign.New(): TSign
	return { Sweep = source(-1), IsLit = source(true) }
end

-- Whether a tube is lit `since` seconds after waking.
function Sign.IsLitAt(since: number): boolean
	local lit = true
	for _, step in Tune.FLICKER do
		if since >= step[1] then lit = step[2] end
	end
	return lit
end

-- The light across the words at `now` (seconds on any clock that runs): written only while it crosses.
function Sign.Step(sign: TSign, now: number)
	local into = now % Tune.SWEEP_EVERY
	local sweep = if into < Tune.SWEEP then -1 + 2 * into / Tune.SWEEP else -1
	if sweep ~= sign.Sweep() then sign.Sweep(sweep) end
end

-- The title's SurfaceGui, on `face`.
function Sign.Build(board: Types.TBoard, sign: TSign, face: BasePart): SurfaceGui
	local function mark(order: number): ImageLabel
		return Components.Picture(MARKS[board.Stat], {
			LayoutOrder = order,
			Size = UDim2.fromOffset(Tune.MARK, Tune.MARK),
		})
	end

	return create("SurfaceGui")({
		Name = `LeaderboardSign{board.Stat}`,
		Adornee = face,
		Face = Enum.NormalId.Front,
		ResetOnSpawn = false,
		LightInfluence = 0,
		Brightness = Tune.BRIGHTNESS,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Sign.CANVAS,
		Enabled = sign.IsLit,
		create("Frame")({
			Name = "Row",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Tune.GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			mark(1),
			create("TextLabel")({
				Name = "Title",
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				BackgroundTransparency = 1,
				FontFace = Theme.Font.Display,
				Text = LeaderboardsCore.TITLES[board.Stat],
				TextSize = Tune.TEXT,
				TextColor3 = Color3.new(1, 1, 1),
				AutoLocalize = false,
				create("UIStroke")({ Color = board.Accent, Thickness = 5 }),
				-- The light crossing it: a bright band of the board's colour carried over the white.
				create("UIGradient")({
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(0.42, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(0.5, board.Accent:Lerp(Color3.new(1, 1, 1), 0.55)),
						ColorSequenceKeypoint.new(0.58, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
					}),
					Offset = function()
						return Vector2.new(sign.Sweep(), 0)
					end,
				}),
			}),
			mark(3),
		}),
	}) :: SurfaceGui
end

return Sign
