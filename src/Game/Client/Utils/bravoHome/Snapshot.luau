-- GOOBER's photo as it is taken (Hug): the flash's white over the picture, worn paper round it while it is held, and
-- the paper dropping away off the same picture alive again. As the station's old photo is (StationController/Print),
-- "THE TEAM" in the same hand. Drawn in a screen of its caller's, over its letterbox.
local StarterPlayer = game:GetService("StarterPlayer")
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local Snapshot = {}

local rgb = Color3.fromRGB
local Tune = table.freeze({
	PAPER = rgb(240, 231, 208),
	WORN = rgb(224, 211, 182),
	LIGHT = rgb(250, 244, 229),
	FOLD = rgb(188, 168, 134),
	INK = rgb(38, 52, 112),
	-- Its sides, a share of the screen's width; its top just past the letterbox's bar, its foot this much taller than
	-- it.
	SIDE = 0.04,
	TOP = 1.01,
	FOOT = 1.15,
	-- The words' height and how far up from the screen's foot their middle is, in bars.
	WORDS = 0.78,
	WORDS_UP = 0.57,
	-- The white is gone after this long. The paper falls this fast (screens a second squared), aside and turning, and
	-- is gone.
	WHITE_SECONDS = 0.42,
	FALL = 3.4,
	ASIDE = 0.05,
	TURN = -26,
	FALL_SECONDS = 0.7,
	-- The wear's own pixels, shares of the screen.
	PIXEL = Vector2.new(0.02, 0.0356),
})
-- Its wear in those pixels: { column, row, columns, rows, colour }.
local WEAR: { { any } } = table.freeze({
	{ 3, 0, 2, 1, Tune.WORN },
	{ 14, 0, 4, 1, Tune.LIGHT },
	{ 27, 0, 1, 1, Tune.WORN },
	{ 40, 0, 5, 1, Tune.WORN },
	{ 0, 4, 1, 3, Tune.WORN },
	{ 1, 14, 1, 2, Tune.LIGHT },
	{ 49, 3, 1, 2, Tune.WORN },
	{ 48, 11, 1, 4, Tune.LIGHT },
	{ 6, 27, 4, 1, Tune.WORN },
	{ 36, 27, 3, 1, Tune.WORN },
	{ 49, 24, 1, 2, Tune.WORN },
	{ 44, 26, 2, 1, Tune.LIGHT },
	-- The corner folded once and pressed flat again.
	{ 0, 24, 1, 1, Tune.FOLD },
	{ 1, 25, 1, 1, Tune.FOLD },
	{ 2, 26, 1, 1, Tune.FOLD },
	{ 3, 27, 1, 1, Tune.FOLD },
} :: { { any } })
local WORDS = Translate.Mark("THE TEAM")

export type TSnapshot = {
	-- The picture is held in its paper now; and it has been taken.
	IsHeld: boolean,
	IsTaken: boolean,
	Take: () -> (),
	-- One frame, in real seconds: the scene behind it stands still meanwhile.
	Step: (dt: number) -> (),
	Destroy: () -> (),
}

local function frame(parent: Instance, name: string, color: Color3, z: number, at: UDim2, size: UDim2): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.BorderSizePixel = 0
	made.BackgroundColor3 = color
	made.ZIndex = z
	made.Position = at
	made.Size = size
	made.Parent = parent
	return made
end

-- The paper round the picture under bars `bar` tall, unseen until it is taken. Past the screen's edges it goes on, or
-- its fall would show where it ends.
local function newPaper(screen: Instance, bar: number): Frame
	local whole = UDim2.fromScale(1, 1)
	local paper = frame(screen, "Print", Tune.PAPER, 10, UDim2.fromScale(0.5, 0.5), whole)
	paper.AnchorPoint = Vector2.new(0.5, 0.5)
	paper.BackgroundTransparency = 1
	paper.Visible = false
	local function strip(x: number, y: number, width: number, height: number)
		frame(paper, "Paper", Tune.PAPER, 1, UDim2.fromScale(x, y), UDim2.fromScale(width, height))
	end
	strip(-0.1, -0.1, 1.2, 0.1 + Tune.TOP * bar)
	strip(-0.1, 1 - Tune.FOOT * bar, 1.2, 0.2 + Tune.FOOT * bar)
	strip(-0.1, 0, 0.1 + Tune.SIDE, 1)
	strip(1 - Tune.SIDE, 0, 0.1 + Tune.SIDE, 1)
	local pixel = Tune.PIXEL
	for _, one in WEAR do
		local at = UDim2.fromScale(one[1] * pixel.X, one[2] * pixel.Y)
		frame(paper, "Wear", one[5], 2, at, UDim2.fromScale(one[3] * pixel.X, one[4] * pixel.Y))
	end

	local words = Instance.new("TextLabel")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.Font = Enum.Font.PermanentMarker
	words.TextScaled = true
	words.TextColor3 = Tune.INK
	words.Text = WORDS
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Position = UDim2.fromScale(0.5, 1 - Tune.WORDS_UP * bar)
	words.Size = UDim2.fromScale(0.3, Tune.WORDS * bar)
	words.Rotation = -1.5
	words.ZIndex = 3
	words.Parent = paper
	return paper
end

-- In `screen` (a ScreenGui whose ZIndexBehavior is Sibling, its bars under 10), whose bars are `bar` of its height,
-- held `holds` seconds once taken.
function Snapshot.New(screen: Instance, bar: number, holds: number): TSnapshot
	local white = frame(screen, "White", Color3.new(1, 1, 1), 5, UDim2.new(), UDim2.fromScale(1, 1))
	white.BackgroundTransparency = 1
	local paper = newPaper(screen, bar)
	local heldFor, fallen = 0, 0
	local snapshot: TSnapshot
	snapshot = {
		IsHeld = false,
		IsTaken = false,
		Take = function()
			snapshot.IsHeld, snapshot.IsTaken = true, true
			paper.Visible = true
			white.BackgroundTransparency = 0
		end,
		Step = function(dt: number)
			if snapshot.IsHeld then
				heldFor += dt
				white.BackgroundTransparency = math.clamp(heldFor / Tune.WHITE_SECONDS, 0, 1) ^ 0.6
				snapshot.IsHeld = heldFor < holds
			elseif paper.Visible then
				fallen += dt
				local drop = fallen * fallen
				paper.Position = UDim2.fromScale(0.5 + Tune.ASIDE * fallen, 0.5 + Tune.FALL * drop)
				paper.Rotation = Tune.TURN * drop
				if fallen > Tune.FALL_SECONDS then paper.Visible = false end
			end
		end,
		Destroy = function()
			white:Destroy()
			paper:Destroy()
		end,
	}
	return snapshot
end

return Snapshot
