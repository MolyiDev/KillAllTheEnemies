--!strict
-- ECHO's face drawn (PlanTutorial.md section 1, PlanMonetization.md section 8): the face sheet's cells on four
-- ImageLabels over one another (brows, eyes, mouth, an extra), each with the soft light it throws drawn behind it. The
-- robot's screen (a SurfaceGui) and every portrait (the radio's, the guide card's) draw it this one way: Clock says
-- what shows, this writes only what changed. A layer moves by whole pixels of the face, never less.
local Cells = require(script.Cells)
local Clock = require(script.Clock)

export type TMood = Clock.TMood

export type TFace = {
	-- What the face is drawn in: fill a 26 x 18 box with it (32 x 24 for a portrait, its bezel round it).
	Frame: Frame,
	SetMood: (mood: TMood) -> (),
	-- Says a line (rich text: a `<font>` word is lit and lifts the brows): the mouth moves at the voice's pace.
	Say: (text: string) -> (),
	-- Seconds the last line takes to say.
	LineSeconds: () -> number,
	PowerOn: () -> (),
	PowerOff: () -> (),
	Glitch: () -> (),
	-- One frame at `now` (the clock the face was made with).
	Step: (now: number) -> (),
	Look: () -> Clock.TLook,
}

export type TOptions = {
	-- The sheets' images (until they are uploaded, a story's local files).
	Sheet: string?,
	Glow: string?,
	Bezel: string?,
	-- Off the robot: the glass and ECHO's head round it are drawn too.
	IsPortrait: boolean?,
	Seed: number?,
	Clock: () -> number,
}

type TLayer = {
	Pixels: ImageLabel,
	Halo: ImageLabel,
	Cell: string,
	Page: number,
	X: number,
	Y: number,
	Glow: number,
}

local Tune = table.freeze({
	-- Not uploaded yet: Assets/models/TraderRobot/face/echo_face.png, echo_face_glow.png, echo_bezel.png.
	SHEET = "",
	GLOW = "",
	BEZEL = "",
	-- A portrait's head round its screen, in face pixels.
	BEZEL_SIZE = Vector2.new(32, 24),
	BEZEL_INSET = 3,
	-- The robot's screen: lit by nothing but itself, brighter than white so the bloom takes it, a flash on a change.
	BRIGHTNESS = 1.6,
	FLASH_BRIGHTNESS = 1.4,
})

local LAYERS = table.freeze({ "Brows", "Eyes", "Mouth", "Extra" })

local EchoFace = {}

EchoFace.Clock = Clock

local function label(name: string, image: string, zIndex: number, isPixels: boolean): ImageLabel
	local made = Instance.new("ImageLabel")
	made.Name = name
	made.BackgroundTransparency = 1
	made.BorderSizePixel = 0
	made.Image = image
	made.Size = UDim2.fromScale(1, 1)
	made.ZIndex = zIndex
	made.Visible = false
	if isPixels then made.ResampleMode = Enum.ResamplerMode.Pixelated end
	return made
end

-- The face drawn under `parent`, its clock `options.Clock` (UiClock.Now, or a scene's).
function EchoFace.New(parent: Instance, options: TOptions): TFace
	local state = Clock.New(options.Seed)
	local now = options.Clock
	local sheet = options.Sheet or Tune.SHEET
	local glowSheet = options.Glow or Tune.GLOW
	local width, height, scale = Cells.WIDTH, Cells.HEIGHT, Cells.GLOW_SCALE
	local surface: SurfaceGui? = if parent:IsA("SurfaceGui") then parent else nil
	local lastLook = Clock.Sample(state, now())
	local drawnBrightness = -1

	local frame = Instance.new("Frame")
	frame.Name = "EchoFace"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)

	-- The screen's box inside the frame: the whole of it on the robot, inside the bezel on a portrait.
	local screen = frame
	if options.IsPortrait then
		local bezel = label("Bezel", options.Bezel or Tune.BEZEL, 1, true)
		bezel.Visible = true
		bezel.Parent = frame
		screen = Instance.new("Frame")
		screen.Name = "Screen"
		screen.BackgroundTransparency = 1
		screen.ClipsDescendants = true
		local inset = Tune.BEZEL_INSET
		screen.Position = UDim2.fromScale(inset / Tune.BEZEL_SIZE.X, inset / Tune.BEZEL_SIZE.Y)
		screen.Size = UDim2.fromScale(width / Tune.BEZEL_SIZE.X, height / Tune.BEZEL_SIZE.Y)
		screen.ZIndex = 2
		screen.Parent = frame
		local glass = label("Glass", sheet, 2, true)
		local at = Cells.CELLS.Glass
		glass.ImageRectOffset = Vector2.new(at[1], at[2])
		glass.ImageRectSize = Vector2.new(width, height)
		glass.Visible = true
		glass.Parent = screen
	end

	local layers: { TLayer } = table.create(#LAYERS)
	for index, name in LAYERS do
		local halo = label(`{name}Glow`, glowSheet, 2 + index, false)
		halo.ImageRectSize = Vector2.new(width * scale, height * scale)
		halo.Parent = screen
		local pixels = label(name, sheet, 7 + index, true)
		pixels.ImageRectSize = Vector2.new(width, height)
		pixels.Parent = screen
		layers[index] = { Pixels = pixels, Halo = halo, Cell = "", Page = -1, X = 0, Y = 0, Glow = -1 }
	end
	frame.Parent = parent

	local function write(layer: TLayer, cell: string, page: number, x: number, y: number, glow: number)
		if cell ~= layer.Cell or page ~= layer.Page then
			layer.Cell, layer.Page = cell, page
			local at = Cells.CELLS[cell]
			local isShown = at ~= nil
			layer.Pixels.Visible = isShown
			layer.Halo.Visible = isShown
			if at then
				local top = at[2] + page * Cells.PAGE
				layer.Pixels.ImageRectOffset = Vector2.new(at[1], top)
				layer.Halo.ImageRectOffset = Vector2.new(at[1] * scale, top * scale)
			end
		end
		if x ~= layer.X or y ~= layer.Y then
			layer.X, layer.Y = x, y
			local position = UDim2.fromScale(x / width, y / height)
			layer.Pixels.Position = position
			layer.Halo.Position = position
		end
		if glow ~= layer.Glow then
			layer.Glow = glow
			layer.Halo.ImageTransparency = 1 - glow
		end
	end

	local function step(at: number)
		local look = Clock.Sample(state, at)
		lastLook = look
		-- In quarters of a tenth: a flash's fall is a few writes, not one a frame.
		local glow = math.round(math.clamp(look.Glow, 0, 1) * 40) / 40
		local x, y = look.FaceX, look.FaceY
		write(layers[1], look.Brows, look.Page, x, y + look.BrowsY, glow)
		write(layers[2], look.Eyes, look.Page, x + look.EyesX, y + look.EyesY, glow)
		write(layers[3], look.Mouth, look.Page, x, y, glow)
		write(layers[4], look.Extra, look.Page, x, y, glow)
		if not surface then return end
		local brightness = Tune.BRIGHTNESS
			+ Tune.FLASH_BRIGHTNESS * math.max(0, glow - Clock.Tune.GLOW) / (1 - Clock.Tune.GLOW)
		if brightness == drawnBrightness then return end
		drawnBrightness = brightness
		surface.Brightness = brightness
	end

	step(now())

	return {
		Frame = frame,
		SetMood = function(mood: TMood)
			Clock.SetMood(state, mood, now())
		end,
		Say = function(text: string)
			Clock.Say(state, text, now())
		end,
		LineSeconds = function(): number
			return Clock.LineSeconds(state)
		end,
		PowerOn = function()
			Clock.PowerOn(state, now())
		end,
		PowerOff = function()
			Clock.PowerOff(state, now())
		end,
		Glitch = function()
			Clock.Glitch(state, now())
		end,
		Step = step,
		Look = function(): Clock.TLook
			return lastLook
		end,
	}
end

return EchoFace
