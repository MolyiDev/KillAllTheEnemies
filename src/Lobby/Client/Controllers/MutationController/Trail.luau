--!nonstrict
-- A picture on its way with a tail of squares in its colour behind it: a picked shard into its slot, GOOBER's shards into
-- their cards, the first potion into the slot it is equipped in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local CENTRE = Vector2.new(0.5, 0.5)
local AWAY = UDim2.fromOffset(-400, -400)
local TAIL = 5
-- Seconds each square of the tail is behind the one before.
local TAIL_STEP = 0.021

local Trail = {}

-- How long after the picture the last square of its tail is home.
Trail.TAIL_SECONDS = TAIL * TAIL_STEP

local function placed(point: Vector2?): UDim2
	return if point then UDim2.fromOffset(math.round(point.X), math.round(point.Y)) else AWAY
end

-- `At` (seconds on `Since`) is where it is, nil while it is not in the air; `Size` its longest side in px, `Turn` its
-- turn in degrees.
function Trail.Build(spec: {
	Since: () -> number,
	Picture: string | () -> string,
	Color: Color3 | () -> Color3,
	At: (number) -> Vector2?,
	Size: (number) -> number,
	Turn: ((number) -> number)?,
	ZIndex: number,
}): { Instance }
	local since = spec.Since
	local turn = spec.Turn
	local function colorOf(): Color3
		local color = spec.Color
		return if type(color) == "function" then color() else color
	end
	local side = vide.derive(function(): number
		return math.max(math.round(spec.Size(since())), 0)
	end)

	local pieces: { Instance } = table.create(TAIL + 1)
	for index = 1, TAIL do
		pieces[index] = create("Frame")({
			Name = "Tail",
			AnchorPoint = CENTRE,
			BackgroundColor3 = function()
				return colorOf():Lerp(Theme.Palette.White, 0.5 - 0.1 * index)
			end,
			BackgroundTransparency = 0.15 + 0.14 * index,
			BorderSizePixel = 0,
			Position = function()
				return placed(spec.At(since() - TAIL_STEP * index))
			end,
			Size = function()
				local px = math.round(side() * (0.36 - 0.055 * index))
				return UDim2.fromOffset(px, px)
			end,
			ZIndex = spec.ZIndex,
		})
	end
	pieces[TAIL + 1] = Components.Picture(spec.Picture, {
		Name = "Flyer",
		AnchorPoint = CENTRE,
		Position = function()
			return placed(spec.At(since()))
		end,
		Size = function()
			return Components.PictureBox(side())
		end,
		Rotation = function()
			return if turn then turn(since()) else 0
		end,
		Visible = function()
			return spec.At(since()) ~= nil
		end,
		ZIndex = spec.ZIndex + 1,
	})
	return pieces
end

return Trail
