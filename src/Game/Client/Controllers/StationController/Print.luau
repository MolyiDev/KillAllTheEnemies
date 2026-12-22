-- The squad's old photo as a thing (scene 12, PlanTutorial.md): an instant print on worn paper, held in the commander's
-- hand (New: its picture, its back with what is written on it, the light that slides over it) and the same paper drawn
-- round the lens for the first instant its moment comes alive (Paper, Photo's). Painted on one grid, a held thing's 20
-- pixels a stud: the paper is CELLS of them, a pixel round the picture and three under it.
-- The picture is the moment's last frame without the commander (Assets/cinematics/photo/photo.sh picture, uploaded by
-- picture_upload.py: after a change to the moment's end, take it again), and the commander is drawn over it from the
-- player's own avatar in a viewport on the same lens: nobody stands in front of them in it.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local Print = {}

local CELLS = Vector2.new(23, 18)
local PICTURE = Vector2.new(21, 14)
local STUDS_A_CELL = 0.05

-- The picture's width over its height, and the paper round it in shares of its height.
Print.ASPECT = PICTURE.X / PICTURE.Y
Print.SIDE = 1 / PICTURE.Y
Print.TOP = 1 / PICTURE.Y
Print.BOTTOM = (CELLS.Y - PICTURE.Y - 1) / PICTURE.Y
Print.SIZE = Vector3.new(CELLS.X * STUDS_A_CELL, CELLS.Y * STUDS_A_CELL, STUDS_A_CELL)
-- The picture's height and its middle over the print's own, in studs.
Print.TALL = PICTURE.Y * STUDS_A_CELL
Print.RISE = (CELLS.Y / 2 - 1 - PICTURE.Y / 2) * STUDS_A_CELL
Print.PICTURE = "rbxassetid://115944466799717"

local Tune = table.freeze({
	PAPER = Color3.fromRGB(240, 231, 208),
	-- Its wear, painted in whole pixels: rubbed edges, an old damp mark, where a corner was folded.
	WORN = Color3.fromRGB(224, 211, 182),
	STAIN = Color3.fromRGB(208, 190, 156),
	LIGHT = Color3.fromRGB(250, 244, 229),
	FOLD = Color3.fromRGB(188, 168, 134),
	INK = Color3.fromRGB(38, 52, 112),
	SHADE = Color3.fromRGB(70, 40, 22),
	WARM = Color3.fromRGB(255, 240, 212),
	-- Texels a cell on each side's canvas: the picture's fine, the back's few enough that its words (TextScaled stops at
	-- 100) are as tall as they are written.
	FRONT_TEXELS = 44,
	BACK_TEXELS = 14,
	-- How much of the cabin's light the print takes: enough to sit in it, its picture still readable in the dark.
	LIT = 0.3,
	SHINE = 1.12,
	-- The commander's light in it, as the station's calm air lights the others, and the old print's warm fade on it.
	FIGURE_AMBIENT = Color3.fromRGB(255, 250, 240),
	FIGURE_LIGHT = Color3.fromRGB(120, 116, 108),
	FIGURE_TINT = Color3.fromRGB(255, 236, 212),
	-- How wide the light sliding over it is (its middle's share of the print).
	GLEAM = 0.09,
	GLEAM_ROTATION = 24,
	GLEAM_MOST = 0.5,
})

-- What is written on it, back and front (the user's, 2026-12-21: BRAVO + GOOBER + ME made them a unit's name).
local WORDS = Translate.Mark("THE TEAM")

-- The wear: { column, row, columns, rows, colour } on CELLS, the picture's own cells never. The front's and the back's.
type TWear = { { any } }
local FRONT: TWear = table.freeze({
	{ 1, 0, 2, 1, Tune.WORN },
	{ 6, 0, 3, 1, Tune.LIGHT },
	{ 13, 0, 1, 1, Tune.WORN },
	{ 19, 0, 3, 1, Tune.WORN },
	{ 0, 1, 1, 2, Tune.WORN },
	{ 0, 7, 1, 3, Tune.LIGHT },
	{ 0, 12, 1, 1, Tune.WORN },
	{ 22, 1, 1, 1, Tune.WORN },
	{ 22, 5, 1, 2, Tune.WORN },
	{ 22, 11, 1, 3, Tune.LIGHT },
	{ 4, 17, 3, 1, Tune.WORN },
	{ 11, 17, 1, 1, Tune.WORN },
	{ 17, 17, 4, 1, Tune.WORN },
	{ 22, 15, 1, 2, Tune.WORN },
	{ 19, 16, 2, 1, Tune.STAIN },
	{ 20, 15, 1, 1, Tune.STAIN },
	-- The corner folded once and pressed flat again.
	{ 0, 14, 1, 1, Tune.FOLD },
	{ 1, 15, 1, 1, Tune.FOLD },
	{ 2, 16, 1, 1, Tune.FOLD },
	{ 3, 17, 1, 1, Tune.FOLD },
	{ 0, 15, 1, 2, Tune.WORN },
	{ 1, 16, 1, 2, Tune.WORN },
	{ 2, 17, 1, 1, Tune.WORN },
} :: TWear)
local BACK: TWear = table.freeze({
	{ 1, 0, 4, 1, Tune.WORN },
	{ 12, 0, 2, 1, Tune.WORN },
	{ 20, 0, 2, 1, Tune.WORN },
	{ 0, 3, 1, 3, Tune.WORN },
	{ 0, 12, 1, 2, Tune.WORN },
	{ 22, 1, 1, 2, Tune.WORN },
	{ 22, 9, 1, 2, Tune.WORN },
	{ 1, 17, 3, 1, Tune.WORN },
	{ 9, 17, 2, 1, Tune.WORN },
	{ 16, 1, 3, 1, Tune.STAIN },
	{ 18, 2, 2, 1, Tune.STAIN },
	{ 3, 14, 5, 1, Tune.LIGHT },
	-- The same folded corner from behind.
	{ 22, 14, 1, 1, Tune.FOLD },
	{ 21, 15, 1, 1, Tune.FOLD },
	{ 20, 16, 1, 1, Tune.FOLD },
	{ 19, 17, 1, 1, Tune.FOLD },
	{ 22, 15, 1, 2, Tune.WORN },
	{ 21, 16, 1, 2, Tune.WORN },
	{ 20, 17, 1, 1, Tune.WORN },
	-- A heart, drawn under the words in half pixels.
	{ 10, 11.5, 1, 0.5, Tune.INK },
	{ 11.5, 11.5, 1, 0.5, Tune.INK },
	{ 9.5, 12, 3.5, 1, Tune.INK },
	{ 10, 13, 2.5, 0.5, Tune.INK },
	{ 10.5, 13.5, 1.5, 0.5, Tune.INK },
	{ 11, 14, 0.5, 0.5, Tune.INK },
} :: TWear)

local function frame(parent: Instance, name: string, color: Color3, z: number, at: Vector2, size: Vector2): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.BackgroundColor3 = color
	made.BorderSizePixel = 0
	made.ZIndex = z
	made.Position = UDim2.fromScale(at.X, at.Y)
	made.Size = UDim2.fromScale(size.X, size.Y)
	made.Parent = parent
	return made
end

local function words(parent: Instance, at: Vector2, size: Vector2, rotation: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "Words"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(at.X, at.Y)
	label.Size = UDim2.fromScale(size.X, size.Y)
	label.Rotation = rotation
	label.Font = Enum.Font.PermanentMarker
	label.TextScaled = true
	label.TextColor3 = Tune.INK
	label.Text = WORDS
	label.ZIndex = 5
	label.Parent = parent
	return label
end

-- An old print's soft dark at its picture's sides, over it.
local function vignette(parent: Instance, z: number)
	for _, side in { { 90, 0, 0, 1, 0.16 }, { -90, 0, 0.84, 1, 0.16 }, { 0, 0, 0, 0.11, 1 }, { 180, 0.89, 0, 0.11, 1 } } do
		local shade =
			frame(parent, "Shade", Tune.SHADE, z, Vector2.new(side[2], side[3]), Vector2.new(side[4], side[5]))
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = side[1]
		gradient.Transparency = NumberSequence.new(0.6, 1)
		gradient.Parent = shade
	end
end

-- The front's paper round `root`, whose own box is the picture: its four strips, its wear and its words. Every piece of
-- it, for whoever fades it.
function Print.Paper(root: GuiObject): { GuiObject }
	local cell = Vector2.new(1 / PICTURE.X, 1 / PICTURE.Y)
	local pieces: { GuiObject } = {}
	local function put(
		name: string,
		color: Color3,
		z: number,
		column: number,
		row: number,
		columns: number,
		rows: number
	)
		local at = Vector2.new((column - 1) * cell.X, (row - 1) * cell.Y)
		table.insert(pieces, frame(root, name, color, z, at, Vector2.new(columns * cell.X, rows * cell.Y)))
	end
	-- Its four corners' pixels worn off.
	put("Top", Tune.PAPER, 3, 1, 0, 21, 1)
	put("Left", Tune.PAPER, 3, 0, 1, 1, 16)
	put("Right", Tune.PAPER, 3, 22, 1, 1, 16)
	put("Bottom", Tune.PAPER, 3, 1, 15, 21, 3)
	for _, wear in FRONT do
		put("Wear", wear[5], 4, wear[1], wear[2], wear[3], wear[4])
	end
	table.insert(pieces, words(root, Vector2.new(0.5, 1 + 1.45 * cell.Y), Vector2.new(0.62, 2.3 * cell.Y), -1.5))
	return pieces
end

-- Its picture fetched ahead. Fetched is not drawn: an image comes in only once something draws it, so Print.New draws
-- it too (a dark square in their hand for half a second, 2026-12-21).
-- And what else the moment needs ahead: the fingers of Mira's V.
function Print.Warm()
	fingerHands.Warm()
	task.spawn(function()
		ContentProvider:PreloadAsync({ Print.PICTURE })
	end)
end

export type TCard = {
	-- Moved each frame; everything else rides it.
	Part: Part,
	Folder: Model,
	-- Its picture's side, in the PlayerGui, and the picture drawn unseen under the letterbox from the start.
	Front: SurfaceGui,
	Ahead: ScreenGui,
	Figure: ViewportFrame,
	Gleam: UIGradient,
	GleamAt: number,
	Glow: Frame,
	GlowAt: number,
}

local function plate(card: Model, name: string, size: Vector3, main: Part?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.Size = size
	part.Color = Tune.PAPER
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = main == nil
	if main then
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = main, part
		weld.Parent = part
	end
	part.Parent = card
	return part
end

local function face(sheet: Part, side: Enum.NormalId, texels: number): (Frame, SurfaceGui)
	local gui = Instance.new("SurfaceGui")
	gui.Name = side.Name
	gui.Face = side
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = CELLS * texels
	gui.LightInfluence = Tune.LIT
	gui.Brightness = Tune.SHINE
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Adornee = sheet
	if side == Enum.NormalId.Front then
		-- In the PlayerGui: a ViewportFrame in a SurfaceGui that stands in the Workspace draws nothing (Studio 0.752,
		-- 2026-12-21; ror draws it), and the commander was missing from their own photo.
		gui.ResetOnSpawn = false
		gui.Enabled = false
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	else
		gui.Parent = sheet
	end
	local root = Instance.new("Frame")
	root.Name = "Sheet"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	return root, gui
end

-- The print to hold: its Part's -Z is its picture's side. Not in the world until it is shown (Show).
function Print.New(): TCard
	local card = Instance.new("Model")
	card.Name = "Photo"
	local size = Print.SIZE
	-- Two boxes, so its corners are a pixel short; the faces are drawn on a clear sheet over both.
	local main = plate(card, "Card", size - Vector3.new(2 * STUDS_A_CELL, 0, 0), nil)
	plate(card, "Wide", size - Vector3.new(0, 2 * STUDS_A_CELL, 0), main)
	local sheet = plate(card, "Sheet", size + Vector3.new(0, 0, 0.006), main)
	sheet.Transparency = 1

	local front, gui = face(sheet, Enum.NormalId.Front, Tune.FRONT_TEXELS)
	local cell = Vector2.new(1 / CELLS.X, 1 / CELLS.Y)
	local root = frame(front, "Picture", Tune.SHADE, 1, cell, PICTURE * cell)
	Print.Paper(root)
	local picture = Instance.new("ImageLabel")
	picture.Name = "Squad"
	picture.BackgroundTransparency = 1
	picture.Size = UDim2.fromScale(1, 1)
	picture.Image = Print.PICTURE
	picture.ZIndex = 1
	picture.Parent = root
	local figure = Instance.new("ViewportFrame")
	figure.Name = "Commander"
	figure.BackgroundTransparency = 1
	figure.Size = UDim2.fromScale(1, 1)
	figure.Ambient = Tune.FIGURE_AMBIENT
	figure.LightColor = Tune.FIGURE_LIGHT
	figure.ImageColor3 = Tune.FIGURE_TINT
	figure.ZIndex = 2
	figure.Parent = root
	vignette(root, 3)
	-- Where it was folded in a pocket for years: a line of light and one of shade down it, between two of them.
	frame(root, "Fold", Tune.LIGHT, 3, Vector2.new(0.7, 0), Vector2.new(0.004, 1)).BackgroundTransparency = 0.72
	frame(root, "Fold", Tune.SHADE, 3, Vector2.new(0.704, 0), Vector2.new(0.004, 1)).BackgroundTransparency = 0.78
	-- The light over the whole of it, clear until it is asked for.
	local glossed = frame(front, "Gleam", Color3.new(1, 1, 1), 6, cell, Vector2.one - 2 * cell)
	glossed.Visible = false
	local gleam = Instance.new("UIGradient")
	gleam.Rotation = Tune.GLEAM_ROTATION
	local most = 1 - Tune.GLEAM_MOST
	gleam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - Tune.GLEAM * 2, 1),
		NumberSequenceKeypoint.new(0.5 - Tune.GLEAM * 0.4, most),
		NumberSequenceKeypoint.new(0.5 + Tune.GLEAM * 0.4, most),
		NumberSequenceKeypoint.new(0.5 + Tune.GLEAM * 2, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gleam.Parent = glossed
	local glow = frame(front, "Glow", Tune.WARM, 7, cell, PICTURE * cell)
	glow.BackgroundTransparency = 1

	local ahead = Instance.new("ScreenGui")
	ahead.Name = "StationPhotoAhead"
	ahead.ResetOnSpawn = false
	ahead.ScreenInsets = Enum.ScreenInsets.None
	-- Under the scene's bars (Overlay's, 50).
	ahead.DisplayOrder = 40
	local drawn = picture:Clone()
	drawn.AnchorPoint = Vector2.new(0.5, 0)
	drawn.Position = UDim2.fromScale(0.5, 0)
	drawn.Size = UDim2.fromOffset(6, 4)
	drawn.Parent = ahead
	ahead.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local back = face(sheet, Enum.NormalId.Back, Tune.BACK_TEXELS)
	for _, wear in BACK do
		frame(back, "Wear", wear[5], 2, Vector2.new(wear[1], wear[2]) * cell, Vector2.new(wear[3], wear[4]) * cell)
	end
	words(back, Vector2.new(0.5, 0.36), Vector2.new(0.84, 0.42), -4)

	return {
		Part = main,
		Folder = card,
		Front = gui,
		Ahead = ahead,
		Figure = figure,
		Gleam = gleam,
		GleamAt = -1,
		Glow = glow,
		GlowAt = 0,
	}
end

-- In the world, or out of it (nil).
function Print.Show(card: TCard, parent: Instance?)
	if card.Folder.Parent == parent then return end
	card.Folder.Parent = parent
	card.Front.Enabled = parent ~= nil
end

function Print.Destroy(card: TCard)
	card.Front:Destroy()
	card.Ahead:Destroy()
	card.Folder:Destroy()
end

-- The commander put in its picture: `model` as it stands (Photo.Figure), seen from the photo's own lens.
function Print.Figure(card: TCard, model: Model, lens: CFrame, fov: number)
	model.Parent = card.Figure
	local camera = Instance.new("Camera")
	camera.CFrame = lens
	camera.FieldOfView = fov
	camera.Parent = card.Figure
	card.Figure.CurrentCamera = camera
end

-- The light sliding over it: `share` of its way across (0 before it, 1 past it).
function Print.SetGleam(card: TCard, share: number)
	share = math.round(math.clamp(share, 0, 1) * 200) / 200
	if share == card.GleamAt then return end
	card.GleamAt = share
	local glossed = card.Gleam.Parent :: Frame
	glossed.Visible = share > 0 and share < 1
	card.Gleam.Offset = Vector2.new(share * 2.4 - 1.2, 0)
end

-- Its picture filling with a warm light (0 to 1): what comes alive in it is behind that.
function Print.SetGlow(card: TCard, share: number)
	share = math.round(math.clamp(share, 0, 1) * 50) / 50
	if share == card.GlowAt then return end
	card.GlowAt = share
	card.Glow.BackgroundTransparency = 1 - share
end

return Print
