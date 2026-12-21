--!strict
-- GOOBER's face drawn (PlanTutorial.md section 1, PlanMonetization.md section 8): the face sheet's cells on four
-- ImageLabels over one another (brows, eyes, mouth, an extra), each with the soft light it throws drawn behind it. The
-- robot's screen (a SurfaceGui) and every portrait (the radio's, the guide card's) draw it this one way: Clock says
-- what shows, this writes only what changed. A layer moves by whole pixels of the face, never less. A portrait draws
-- the sign beside it too (Signs: its cubes as squares); the robot's are parts, drawn by whoever owns the robot.
local Cells = require(script.Cells)
local Clock = require(script.Clock)
local Signs = require(script.Signs)

export type TMood = Clock.TMood

export type TFace = {
	-- What the face is drawn in: fill a 26 x 18 box with it (32 x 24 for a portrait, its bezel round it).
	Frame: Frame,
	SetMood: (mood: TMood) -> (),
	-- Says a line (rich text: a `<font>` word is lit and lifts the brows): the mouth moves at the voice's pace.
	Say: (text: string) -> (),
	PowerOn: () -> (),
	PowerOff: () -> (),
	Glitch: () -> (),
	-- Raises a sign beside the face for `hold` seconds ("" puts it away); a mood raises its own.
	Sign: (sign: string, hold: number?) -> (),
	-- Holds the face still (a stunned beat), or lets it live again.
	SetStill: (isStill: boolean) -> (),
	-- A portrait's sign beside its head (in a letterbox's bar, which nothing may leave) or over its corner (the rest).
	SetSignBeside: (isBeside: boolean) -> (),
	-- The sign beside it now, for whoever draws it as parts (the robot's cubes): its cubes born at `from` (the
	-- screen's middle in the sign's studs), nil while none is up. The pose is the face's own, reused every call.
	SignPose: (from: { number }) -> Signs.TPose?,
	-- One frame at `now` (the clock the face was made with).
	Step: (now: number) -> (),
}

export type TOptions = {
	-- The sheets' images (until they are uploaded, a story's local files).
	Sheet: string?,
	Glow: string?,
	Bezel: string?,
	Voxel: string?,
	-- Off the robot: the glass and GOOBER's head round it are drawn too.
	IsPortrait: boolean?,
	Seed: number?,
	Clock: () -> number,
}

type TSquare = {
	Image: ImageLabel,
	X: number,
	Y: number,
	Size: number,
	Color: number,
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
	-- Assets/models/TraderRobot/face/echo_face.png, echo_face_glow.png, echo_bezel.png, echo_voxel.png (upload_face.py,
	-- images.json).
	SHEET = "rbxassetid://93200068272782",
	GLOW = "rbxassetid://121558661339530",
	BEZEL = "rbxassetid://117599711844337",
	VOXEL = "rbxassetid://88392749229381",
	-- A portrait's head round its screen, in face pixels.
	BEZEL_SIZE = Vector2.new(32, 24),
	BEZEL_INSET = 3,
	-- The robot's screen: lit by nothing but itself, brighter than white so the bloom takes it, a flash on a change.
	BRIGHTNESS = 1.6,
	FLASH_BRIGHTNESS = 1.4,
	-- A portrait's sign: its middle in face pixels from the bezel's top left (over its top right corner), its cubes
	-- SIGN_PIXELS face pixels apart, each CUBE of that wide.
	SIGN_AT = Vector2.new(33, -8),
	-- The same where nothing may stand over the head: beside it, on the side its name is not.
	SIGN_BESIDE = Vector2.new(-10, 12),
	SIGN_PIXELS = 2.5,
	CUBE = 0.88,
})

local LAYERS = table.freeze({ "Brows", "Eyes", "Mouth", "Extra" })
local INK = Color3.fromRGB(13, 10, 28)

local GooberFace = {}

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

-- The pictures it draws (content ids), for whoever fetches them before it is shown (warmAssets).
function GooberFace.Pictures(): { string }
	return { Tune.SHEET, Tune.GLOW, Tune.BEZEL, Tune.VOXEL }
end

-- The face drawn under `parent`, its clock `options.Clock` (UiClock.Now, or a scene's).
function GooberFace.New(parent: Instance, options: TOptions): TFace
	local state = Clock.New(options.Seed)
	local now = options.Clock
	local sheet = options.Sheet or Tune.SHEET
	local glowSheet = options.Glow or Tune.GLOW
	local width, height, glowScale = Cells.WIDTH, Cells.HEIGHT, Cells.GLOW_SCALE
	local surface: SurfaceGui? = if parent:IsA("SurfaceGui") then parent else nil
	-- What a frame works out, kept and written over every frame.
	local look = Clock.Sample(state, now())
	local pose: Signs.TPose? = nil
	local isSignUp = false
	local drawnBrightness = -1

	local frame = Instance.new("Frame")
	frame.Name = "GooberFace"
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

	-- A portrait's sign: a square a cube, above everything, outside the screen's clip.
	local squares: { TSquare } = {}
	if options.IsPortrait then
		for index = 1, Signs.CUBES do
			local image = label(`Sign{index}`, options.Voxel or Tune.VOXEL, 20, true)
			image.AnchorPoint = Vector2.new(0.5, 0.5)
			-- The HUD's ink round it: it reads over a bright scene as over the bar.
			local ink = Instance.new("UIStroke")
			ink.Color = INK
			ink.LineJoinMode = Enum.LineJoinMode.Miter
			ink.Parent = image
			image.Parent = frame
			squares[index] = { Image = image, X = 0, Y = 0, Size = 0, Color = -1 }
		end
	end
	-- Where a portrait's sign bursts from: the screen's middle, in the sign's studs.
	local signK = Tune.SIGN_PIXELS / Signs.PITCH
	local screenMiddle = Vector2.new(Tune.BEZEL_INSET + width / 2, Tune.BEZEL_INSET + height / 2)
	local signAt = Tune.SIGN_AT
	local signFrom = { 0, 0, 0.5 }
	local function placeSign(at: Vector2)
		signAt = at
		signFrom[1] = (screenMiddle.X - at.X) / signK
		signFrom[2] = (at.Y - screenMiddle.Y) / signK
	end
	placeSign(signAt)

	local layers: { TLayer } = table.create(#LAYERS)
	for index, name in LAYERS do
		local halo = label(`{name}Glow`, glowSheet, 2 + index, false)
		halo.ImageRectSize = Vector2.new(width * glowScale, height * glowScale)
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
				layer.Halo.ImageRectOffset = Vector2.new(at[1] * glowScale, top * glowScale)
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

	local function hideSquare(square: TSquare)
		if square.Size == 0 then return end
		square.Size = 0
		square.Image.Visible = false
	end

	-- The portrait's sign at `at`, every square on whole screen pixels and written only when it moved. A square is
	-- flat: its cube's turn and depth are the robot's, and only the sign's spin narrows it.
	local function drawSign(at: number)
		local pixel = frame.AbsoluteSize.X / Tune.BEZEL_SIZE.X
		if pixel <= 0 then return end
		local shown = Signs.Sample(state.SignWas, state.Sign, state.SignAt, state.SignUntil, at, signFrom, pose)
		if not shown then
			if not isSignUp then return end
			isSignUp = false
			for _, square in squares do
				hideSquare(square)
			end
			return
		end
		isSignUp = true
		pose = shown

		local k = signK * pixel
		local scale = shown.Scale
		local rollCos, rollSin, yawCos = math.cos(shown.Roll), math.sin(shown.Roll), math.cos(shown.Yaw)
		for index, square in squares do
			if index > shown.Count then
				hideSquare(square)
				continue
			end
			local cube = shown.Cubes[index]
			local x, y = cube.X * scale, cube.Y * scale
			x, y = (x * rollCos - y * rollSin) * yawCos, x * rollSin + y * rollCos
			local size = math.round(Tune.CUBE * Tune.SIGN_PIXELS * cube.Scale * scale * pixel)
			if size == 0 then
				hideSquare(square)
				continue
			end
			local px = math.round(signAt.X * pixel + x * k)
			local py = math.round(signAt.Y * pixel - (y + shown.Y) * k)
			local color = math.round(cube.R / 8) * 1e6 + math.round(cube.G / 8) * 1e3 + math.round(cube.B / 8)
			local image = square.Image
			if size ~= square.Size then
				if square.Size == 0 then image.Visible = true end
				square.Size = size
				image.Size = UDim2.fromOffset(size, size)
			end
			if px ~= square.X or py ~= square.Y then
				square.X, square.Y = px, py
				image.Position = UDim2.fromOffset(px, py)
			end
			if color ~= square.Color then
				square.Color = color
				image.ImageColor3 = Color3.fromRGB(cube.R, cube.G, cube.B)
			end
		end
	end

	local function step(at: number)
		if #squares > 0 then drawSign(at) end
		Clock.Sample(state, at, look)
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
		PowerOn = function()
			Clock.PowerOn(state, now())
		end,
		PowerOff = function()
			Clock.PowerOff(state, now())
		end,
		Glitch = function()
			Clock.Glitch(state, now())
		end,
		Sign = function(sign: string, hold: number?)
			Clock.Sign(state, sign, now(), hold)
		end,
		SetStill = function(isStill: boolean)
			Clock.SetStill(state, isStill)
		end,
		SetSignBeside = function(isBeside: boolean)
			placeSign(if isBeside then Tune.SIGN_BESIDE else Tune.SIGN_AT)
		end,
		SignPose = function(from: { number }): Signs.TPose?
			local shown = Signs.Sample(state.SignWas, state.Sign, state.SignAt, state.SignUntil, now(), from, pose)
			if shown then pose = shown end
			return shown
		end,
		Step = step,
	}
end

return GooberFace
