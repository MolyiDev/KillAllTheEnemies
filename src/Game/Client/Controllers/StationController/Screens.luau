-- What the station's screens show: Bravo's four lines of vitals on the big one, the squads and the dig on the two beside
-- it, a name over each empty hatch, and the word over the last one. Each is built on its part of the set's model
-- (tools/tutorial/station.luau); Room says what state each is in.
local Screens = {}

local CYAN = Color3.fromRGB(90, 230, 255)
local RED = Color3.fromRGB(255, 50, 44)
local GREEN = Color3.fromRGB(110, 255, 150)
local AMBER = Color3.fromRGB(255, 190, 60)
local PALE = Color3.fromRGB(130, 156, 178)
local INK = Color3.fromRGB(6, 12, 20)
local WHITE = Color3.new(1, 1, 1)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local DISPLAY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
Screens.Colors = table.freeze({ Cyan = CYAN, Red = RED, Green = GREEN, Amber = AMBER, Pale = PALE })

local COLUMNS = 64
-- Samples a second across the trace.
local SWEEP = 30
-- One heartbeat: a small wave, the spike, a slow wave. Keys are (share of the beat, height).
local BEAT = {
	{ 0, 0 },
	{ 0.1, 0 },
	{ 0.16, 0.14 },
	{ 0.22, 0 },
	{ 0.27, -0.16 },
	{ 0.31, 1 },
	{ 0.35, -0.34 },
	{ 0.4, 0 },
	{ 0.52, 0 },
	{ 0.62, 0.26 },
	{ 0.72, 0 },
	{ 1, 0 },
}

local function beat(phase: number): number
	for i = 2, #BEAT do
		local to = BEAT[i]
		if phase <= to[1] then
			local from = BEAT[i - 1]
			return from[2] + (to[2] - from[2]) * (phase - from[1]) / (to[1] - from[1])
		end
	end
	return 0
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local made = Instance.new("TextLabel")
	made.BackgroundTransparency = 1
	made.TextColor3 = WHITE
	made.FontFace = MONO
	made.TextScaled = true
	made.TextXAlignment = Enum.TextXAlignment.Left
	for name, value in props do
		(made :: any)[name] = value
	end
	made.Parent = parent
	return made
end

local function box(parent: Instance, props: { [string]: any }): Frame
	local made = Instance.new("Frame")
	made.BorderSizePixel = 0
	for name, value in props do
		(made :: any)[name] = value
	end
	made.Parent = parent
	return made
end

-- A part's Front as a page of `perStud` pixels a stud.
local function page(face: BasePart, perStud: number, brightness: number): (SurfaceGui, Frame)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(math.round(face.Size.X * perStud), math.round(face.Size.Y * perStud))
	gui.LightInfluence = 0
	gui.Brightness = brightness
	gui.ClipsDescendants = true
	gui.Parent = face
	face.Color = INK
	return gui, box(gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
end

----------------------------------------------------------------------------------------------------------------------
-- The vitals.
----------------------------------------------------------------------------------------------------------------------
function Screens.Vitals(face: BasePart, squad)
	local gui, root = page(face, 50, 1.7)
	text(root, {
		Position = UDim2.fromScale(0.025, 0.035),
		Size = UDim2.fromScale(0.5, 0.085),
		Text = "SQUAD BRAVO  /  VITALS",
		TextColor3 = CYAN,
	})
	local live = text(root, {
		Position = UDim2.fromScale(0.62, 0.035),
		Size = UDim2.fromScale(0.355, 0.085),
		Text = "FOSSIL DIG  -  LIVE",
		TextColor3 = GREEN,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local rule = box(root, {
		Position = UDim2.fromScale(0.025, 0.14),
		Size = UDim2.new(0.95, 0, 0, 3),
		BackgroundColor3 = CYAN,
		BackgroundTransparency = 0.5,
	})
	local rows = {}
	for i, who in squad do
		local row = box(root, {
			Position = UDim2.fromScale(0.025, 0.165 + (i - 1) * 0.183),
			Size = UDim2.fromScale(0.95, 0.166),
			BackgroundColor3 = Color3.fromRGB(16, 30, 44),
			BackgroundTransparency = 0.35,
		})
		local bar = box(row, { Size = UDim2.fromScale(0.012, 1), BackgroundColor3 = who.Mark })
		local name = text(row, {
			Position = UDim2.fromScale(0.03, 0.1),
			Size = UDim2.fromScale(0.17, 0.5),
			Text = who.Name,
			AutoLocalize = false,
			FontFace = DISPLAY,
		})
		text(row, {
			Position = UDim2.fromScale(0.03, 0.62),
			Size = UDim2.fromScale(0.17, 0.26),
			Text = who.Role,
			TextColor3 = PALE,
		})
		local trace = box(
			row,
			{ Position = UDim2.fromScale(0.21, 0.06), Size = UDim2.fromScale(0.61, 0.88), BackgroundTransparency = 1 }
		)
		local columns = {}
		for c = 1, COLUMNS do
			columns[c] = box(trace, {
				BackgroundColor3 = GREEN,
				Position = UDim2.fromScale((c - 1) / COLUMNS, 0.5),
				Size = UDim2.new(1 / COLUMNS, 1, 0, 5),
			})
		end
		local rate = text(row, {
			Position = UDim2.fromScale(0.835, 0.08),
			Size = UDim2.fromScale(0.1, 0.62),
			Text = "118",
			-- Rewritten every frame.
			AutoLocalize = false,
			FontFace = DISPLAY,
			TextColor3 = GREEN,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		text(row, {
			Position = UDim2.fromScale(0.94, 0.36),
			Size = UDim2.fromScale(0.05, 0.3),
			Text = "BPM",
			TextColor3 = PALE,
		})
		-- SIGNAL LOST, stamped over the dead trace.
		local stamp = box(trace, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.62, 0.72),
			BackgroundColor3 = Color3.fromRGB(60, 8, 8),
			BackgroundTransparency = 0.25,
			Visible = false,
		})
		local rim = Instance.new("UIStroke")
		rim.Color = RED
		rim.Thickness = 4
		rim.Parent = stamp
		local scale = Instance.new("UIScale")
		scale.Parent = stamp
		text(stamp, {
			Size = UDim2.fromScale(1, 1),
			Text = "SIGNAL LOST",
			FontFace = DISPLAY,
			TextColor3 = RED,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0.16, 0), UDim.new(0.16, 0)
		pad.Parent = stamp
		rows[i] = {
			Row = row,
			Bar = bar,
			Name = name,
			Columns = columns,
			Rate = rate,
			Stamp = stamp,
			StampScale = scale,
			Samples = table.create(COLUMNS, 0),
			Phase = i * 0.23,
			Owed = 0,
			Bpm = 112 + i * 7,
			Mode = "Live",
			Age = 0,
			Mark = who.Mark,
		}
	end
	local foot = text(root, {
		Position = UDim2.fromScale(0.025, 0.91),
		Size = UDim2.fromScale(0.6, 0.065),
		Text = "COMMS  OPEN",
		TextColor3 = PALE,
	})
	-- Tearing bars for when the picture jumps.
	local tears = {}
	for i = 1, 5 do
		tears[i] = box(
			gui,
			{ Size = UDim2.new(1, 0, 0, 10 + i * 6), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 5 }
		)
	end
	local vitals =
		{ Root = root, Live = live, Rule = rule, Foot = foot, Rows = rows, Tears = tears, Lost = 0, Jolt = -1 }
	-- The traces are already running as it is first seen.
	for _, row in rows do
		for c = 1, COLUMNS do
			row.Phase = (row.Phase + row.Bpm / 60 / SWEEP) % 1
			row.Samples[c] = beat(row.Phase)
		end
	end
	return vitals
end

-- "Live", "Race" (the heart running away), "Flat" (one tone), "Dark" (the connection gone).
function Screens.Mode(vitals, index: number, mode: string)
	local row = vitals.Rows[index]
	row.Mode, row.Age = mode, 0
	if mode == "Dark" then
		vitals.Lost += 1
	end
end

-- `onBeat(index, isRacing)` at each spike.
function Screens.StepVitals(vitals, clock: number, dt: number, onBeat: (number, boolean) -> ())
	for i, row in vitals.Rows do
		row.Age += dt
		local mode = row.Mode
		if mode == "Race" then row.Bpm = math.min(196, row.Bpm + dt * 70) end
		if mode ~= "Dark" then
			row.Owed += dt * SWEEP
			while row.Owed >= 1 do
				row.Owed -= 1
				local value = 0
				if mode ~= "Flat" then
					local before = row.Phase
					row.Phase = (row.Phase + row.Bpm / 60 / SWEEP) % 1
					value = beat(row.Phase) * (if mode == "Race" then 1 + 0.3 * math.sin(clock * 40 + i) else 1)
					if before < 0.31 and row.Phase >= 0.31 then onBeat(i, mode == "Race") end
				end
				table.remove(row.Samples, 1)
				table.insert(row.Samples, value)
			end
		end
		local color = if mode == "Live" then GREEN elseif mode == "Race" then AMBER else RED
		local samples = row.Samples
		for c, column in row.Columns do
			if mode == "Dark" then
				column.Visible = false
				continue
			end
			local a, b = samples[c], samples[math.min(COLUMNS, c + 1)]
			local high, low = math.max(a, b), math.min(a, b)
			-- 0.62 down the box is the rest line; a spike of 1 reaches near the top.
			column.Position = UDim2.fromScale((c - 1) / COLUMNS, 0.62 - high * 0.5)
			column.Size = UDim2.new(1 / COLUMNS, 1, (high - low) * 0.5, 5)
			column.BackgroundColor3 = color
			column.BackgroundTransparency = 0.75 - 0.75 * (c / COLUMNS) ^ 0.6
		end
		row.Rate.Text = if mode == "Dark"
			then "---"
			elseif mode == "Flat" then "0"
			else tostring(math.floor(row.Bpm + math.sin(clock * 9 + i) * 2))
		row.Rate.TextColor3 = if mode == "Dark" then Color3.fromRGB(90, 96, 110) else color
		row.Rate.TextTransparency = if mode == "Flat" and math.sin(row.Age * 40) <= 0 then 0.6 else 0
		if mode == "Dark" then
			row.Stamp.Visible = true
			row.StampScale.Scale = 1 + 0.7 * math.exp(-row.Age * 16)
			row.Name.TextColor3 = Color3.fromRGB(96, 100, 116)
			row.Bar.BackgroundColor3 = Color3.fromRGB(70, 40, 40)
			row.Row.BackgroundColor3 = Color3.fromRGB(34, 12, 14)
		end
	end

	if vitals.Lost >= 4 then
		vitals.Live.Text = "NO SIGNAL"
		vitals.Live.TextColor3 = RED
		vitals.Live.TextTransparency = if math.sin(clock * 9) > 0 then 0 else 0.7
		vitals.Foot.Text = "COMMS  LOST"
		vitals.Foot.TextColor3 = RED
		vitals.Rule.BackgroundColor3 = RED
	end

	-- The picture's jump.
	if vitals.Jolt < 0 then return end
	vitals.Jolt += dt
	local strength = math.exp(-vitals.Jolt * 7)
	local isGone = vitals.Jolt > 0.7
	vitals.Root.Position = if isGone
		then UDim2.new()
		else UDim2.fromOffset(math.sin(clock * 90) * 46 * strength, math.sin(clock * 67 + 1) * 22 * strength)
	for i, tear in vitals.Tears do
		tear.BackgroundTransparency = if isGone or math.sin(clock * (50 + i * 17) + i) < 0.2
			then 1
			else 0.35 + 0.5 * (1 - strength)
		tear.Position = UDim2.fromScale(0, (math.sin(clock * (7 + i * 3) + i * 2) * 0.5 + 0.5) * 0.92)
	end
	if isGone then vitals.Jolt = -1 end
end

----------------------------------------------------------------------------------------------------------------------
-- The two beside it: every squad there is (why nobody is left to send), and where Bravo is.
----------------------------------------------------------------------------------------------------------------------
function Screens.Squads(face: BasePart)
	local _, root = page(face, 50, 1.1)
	text(root, {
		Position = UDim2.fromScale(0.06, 0.06),
		Size = UDim2.fromScale(0.88, 0.12),
		Text = "SQUADS",
		TextColor3 = CYAN,
	})
	local list = {}
	for i, name in { "ALPHA", "BRAVO", "CHARLIE", "DELTA" } do
		local isBravo = name == "BRAVO"
		local row = box(root, {
			Position = UDim2.fromScale(0.06, 0.23 + (i - 1) * 0.185),
			Size = UDim2.fromScale(0.88, 0.155),
			BackgroundColor3 = if isBravo then Color3.fromRGB(16, 40, 44) else Color3.fromRGB(34, 12, 14),
			BackgroundTransparency = 0.3,
		})
		text(row, {
			Position = UDim2.fromScale(0.05, 0.2),
			Size = UDim2.fromScale(0.5, 0.6),
			Text = name,
			AutoLocalize = false,
			FontFace = DISPLAY,
			TextColor3 = if isBravo then WHITE else Color3.fromRGB(110, 100, 112),
		})
		list[name] = {
			Row = row,
			Word = text(row, {
				Position = UDim2.fromScale(0.55, 0.24),
				Size = UDim2.fromScale(0.4, 0.52),
				Text = if isBravo then "LIVE" else "LOST",
				TextColor3 = if isBravo then GREEN else RED,
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
		}
	end
	return { Rows = list, Root = root }
end

-- Fossil Dig from above (Assets/ui/station/digmap: the island's heights as a holo map, the T-Rex's mark beside it on one
-- sheet), in map pixels: the four where they stood, the dead closing on them, the T-Rex up before them and his crack
-- back to the pit. Each line lost on the big screen goes out here too.
local DIG_MAP = "rbxassetid://92027557993562"
Screens.DIG_MAP = DIG_MAP
local MAP = 48
local PIT = Vector2.new(26, 23)
local BRAVO = Vector2.new(14.5, 32.5)
-- Back to back: each trooper a pixel off their middle.
local BLIPS = { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) }
-- His skull (16 sheet pixels a side, jaws to the left: at them), its middle and its width in map pixels.
local REX = Vector2.new(20, 29)
local REX_WIDE = 8
-- The dead on the map: how many dots there can be, how many stand there at first and at the end, how far out they come
-- from, how near they close (map pixels), and how fast (map pixels a second).
local HOSTILES =
	{ Most = 44, From = 16, To = 44, Over = 6.5, Out = { 9, 20 }, Ring = { 2.4, 4.2 }, Speed = { 1.6, 3.4 } }

local function onMap(point: Vector2): UDim2
	return UDim2.fromScale(point.X / MAP, point.Y / MAP)
end

local function dot(parent: Instance, color: Color3, size: number, z: number): Frame
	return box(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(size / MAP, size / MAP),
		BackgroundColor3 = color,
		ZIndex = z,
	})
end

local function ring(parent: Instance, color: Color3, z: number): (Frame, UIStroke)
	local frame = box(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z,
	})
	local line = Instance.new("UIStroke")
	line.Color = color
	line.Thickness = 3
	line.LineJoinMode = Enum.LineJoinMode.Miter
	line.Parent = frame
	return frame, line
end

function Screens.Dig(face: BasePart, squad)
	local _, root = page(face, 50, 1.1)
	text(root, {
		Position = UDim2.fromScale(0.05, 0.055),
		Size = UDim2.fromScale(0.55, 0.12),
		Text = "FOSSIL DIG",
		TextColor3 = CYAN,
	})
	local live = text(root, {
		Position = UDim2.fromScale(0.6, 0.075),
		Size = UDim2.fromScale(0.35, 0.085),
		Text = "LIVE",
		TextColor3 = GREEN,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	box(root, {
		Position = UDim2.fromScale(0.05, 0.2),
		Size = UDim2.new(0.9, 0, 0, 3),
		BackgroundColor3 = CYAN,
		BackgroundTransparency = 0.6,
	})

	-- The map: square, the left of the screen.
	local frame = box(root, {
		Position = UDim2.fromScale(0.05, 0.25),
		Size = UDim2.fromScale(0.68 * face.Size.Y / face.Size.X, 0.68),
		BackgroundColor3 = Color3.fromRGB(10, 24, 34),
		ClipsDescendants = true,
	})
	local picture = Instance.new("ImageLabel")
	picture.BackgroundTransparency = 1
	picture.Size = UDim2.fromScale(1, 1)
	picture.Image = DIG_MAP
	picture.ImageRectOffset = Vector2.zero
	picture.ImageRectSize = Vector2.new(MAP, MAP)
	picture.ImageColor3 = CYAN
	picture.ResampleMode = Enum.ResamplerMode.Pixelated
	picture.Parent = frame
	-- A sweep across it, its leading edge bright.
	local sweep = box(frame, { Size = UDim2.fromScale(0.3, 1), BackgroundColor3 = CYAN, ZIndex = 2 })
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.92, 0.82),
		NumberSequenceKeypoint.new(0.96, 0.3),
		NumberSequenceKeypoint.new(1, 0.3),
	})
	fade.Parent = sweep

	-- The crack, from the pit to where he came up: a pixel at every step along it.
	local crack = {}
	local bend = PIT:Lerp(REX, 0.5) + Vector2.new(-2.5, -1.5)
	for i = 1, 9 do
		local u = i / 10
		local at = PIT * ((1 - u) * (1 - u)) + bend * (2 * (1 - u) * u) + REX * (u * u)
		local made = dot(frame, RED, 1, 3)
		made.Position = onMap(Vector2.new(math.floor(at.X) + 0.5, math.floor(at.Y) + 0.5))
		crack[i] = { Frame = made, IsLit = true }
	end
	-- The pit, ringed.
	local pit = ring(frame, RED, 3)
	pit.Position, pit.Size = onMap(PIT), UDim2.fromScale(5 / MAP, 5 / MAP)

	local hostiles = {}
	for i = 1, HOSTILES.Most do
		local made = dot(frame, RED, 1, 4)
		made.Visible = false
		hostiles[i] = { Frame = made, At = BRAVO, Stop = 3, Speed = 2, Phase = 0, Pixel = -1, IsDim = false }
	end

	local rex = Instance.new("ImageLabel")
	rex.AnchorPoint = Vector2.new(0.5, 0.5)
	rex.BackgroundTransparency = 1
	rex.Position = onMap(REX)
	rex.Size = UDim2.fromScale(REX_WIDE / MAP, REX_WIDE / MAP)
	rex.Image = DIG_MAP
	rex.ImageRectOffset = Vector2.new(MAP, 0)
	rex.ImageRectSize = Vector2.new(16, 16)
	rex.ImageColor3 = RED
	rex.ResampleMode = Enum.ResamplerMode.Pixelated
	rex.ZIndex = 6
	rex.Parent = frame
	local rexScale = Instance.new("UIScale")
	rexScale.Parent = rex
	local rexPing, rexLine = ring(frame, RED, 5)
	rexPing.Position = onMap(REX)

	local blips = {}
	for i, who in squad do
		local at = BRAVO + BLIPS[i]
		local made = dot(frame, who.Mark, 1, 8)
		made.Position = onMap(at)
		local ping, line = ring(frame, who.Mark, 7)
		ping.Position = onMap(at)
		ping.Visible = false
		blips[i] = {
			Dot = made,
			Ping = ping,
			Line = line,
			Mark = who.Mark,
			Mode = "Live",
			Age = 0,
			Beat = -1,
			Shown = who.Mark,
		}
	end

	-- The column beside the map: the dead counted, and the squad's four.
	local side = box(root, {
		Position = UDim2.fromScale(0.05 + 0.68 * face.Size.Y / face.Size.X + 0.04, 0.25),
		Size = UDim2.fromScale(0.86 - 0.68 * face.Size.Y / face.Size.X - 0.04, 0.68),
		BackgroundTransparency = 1,
	})
	text(side, { Size = UDim2.fromScale(1, 0.15), Text = "HOSTILES", TextColor3 = PALE })
	local count = text(side, {
		Position = UDim2.fromScale(0, 0.16),
		Size = UDim2.fromScale(1, 0.3),
		Text = "0",
		-- Rewritten as it counts.
		AutoLocalize = false,
		FontFace = DISPLAY,
		TextColor3 = RED,
	})
	text(
		side,
		{ Position = UDim2.fromScale(0, 0.55), Size = UDim2.fromScale(1, 0.15), Text = "SQUAD", TextColor3 = PALE }
	)
	local marks = {}
	for i, who in squad do
		marks[i] = box(side, {
			Position = UDim2.fromScale((i - 1) * 0.25, 0.75),
			Size = UDim2.fromScale(0.2, 0.2),
			BackgroundColor3 = who.Mark,
		})
	end

	return {
		Root = root,
		Live = live,
		Picture = picture,
		Sweep = sweep,
		Crack = crack,
		Hostiles = hostiles,
		Rex = rex,
		RexScale = rexScale,
		RexPing = rexPing,
		RexLine = rexLine,
		Blips = blips,
		Count = count,
		Marks = marks,
		Shown = 0,
		Counted = -1,
		Age = 0,
		Lost = 0,
		WasLost = false,
		WasBlinked = false,
		WasFlicker = false,
		Random = Random.new(7),
	}
end

-- A trooper's line, as the big screen has it (Screens.Mode).
function Screens.DigMode(dig, index: number, mode: string)
	local blip = dig.Blips[index]
	blip.Mode, blip.Age = mode, 0
	if mode ~= "Dark" then return end
	dig.Lost += 1
	blip.Beat = 0
end

-- A spike of trooper `index`'s heart: their pixel pings.
function Screens.DigBeat(dig, index: number)
	dig.Blips[index].Beat = 0
end

local function spawnHostile(dig, hostile)
	local r = dig.Random
	local angle = r:NextNumber(0, math.pi * 2)
	local out = r:NextNumber(HOSTILES.Out[1], HOSTILES.Out[2])
	local at = BRAVO + Vector2.new(math.cos(angle), math.sin(angle)) * out
	hostile.At = Vector2.new(math.clamp(at.X, 1, MAP - 1), math.clamp(at.Y, 1, MAP - 1))
	hostile.Stop = r:NextNumber(HOSTILES.Ring[1], HOSTILES.Ring[2])
	hostile.Speed = r:NextNumber(HOSTILES.Speed[1], HOSTILES.Speed[2])
	hostile.Phase = r:NextNumber(0, 10)
	hostile.Frame.Visible = true
end

-- Every piece is written only when what it shows changes (a pixel, a blink, a colour): a write lays the page out again.
function Screens.StepDig(dig, clock: number, dt: number)
	dig.Age += dt
	local isLost = dig.Lost >= 4
	dig.Sweep.Position = UDim2.fromScale((clock * 0.55) % 1.3 - 0.3, 0)
	if isLost ~= dig.WasLost then
		dig.WasLost = isLost
		dig.Live.Text = if isLost then "NO SIGNAL" else "LIVE"
		dig.Live.TextColor3 = if isLost then RED else GREEN
		-- With nobody left on the line the picture is the dead's.
		dig.Picture.ImageColor3 = if isLost then CYAN:Lerp(RED, 0.55) else CYAN
	end
	if isLost then
		local isBlinked = math.sin(clock * 9) <= 0
		if isBlinked ~= dig.WasBlinked then
			dig.WasBlinked = isBlinked
			dig.Live.TextTransparency = if isBlinked then 0.7 else 0
		end
		local isFlicker = math.sin(clock * 31) > 0.85
		if isFlicker ~= dig.WasFlicker then
			dig.WasFlicker = isFlicker
			dig.Picture.ImageTransparency = if isFlicker then 0.5 else 0
		end
	end

	-- The dead: more of them as it goes, each coming in on the four and milling at the ring round them; once all four
	-- are gone they close over the middle.
	local wanted = math.floor(HOSTILES.From + (HOSTILES.To - HOSTILES.From) * math.min(dig.Age / HOSTILES.Over, 1))
	local hostiles = dig.Hostiles
	while dig.Shown < math.min(wanted, HOSTILES.Most) do
		dig.Shown += 1
		spawnHostile(dig, hostiles[dig.Shown])
	end
	for i = 1, dig.Shown do
		local hostile = hostiles[i]
		local to = BRAVO - hostile.At
		local stop = if isLost then hostile.Stop * 0.55 else hostile.Stop
		if to.Magnitude > stop then
			hostile.At += to.Unit * math.min(hostile.Speed * dt, to.Magnitude - stop)
		end
		-- Whole map pixels, wandering a little round where they are.
		local phase = hostile.Phase
		local x = math.floor(hostile.At.X + math.sin(clock * 3 + phase) * 0.5)
		local y = math.floor(hostile.At.Y + math.cos(clock * 2.3 + phase) * 0.5)
		local pixel = y * MAP + x
		if pixel ~= hostile.Pixel then
			hostile.Pixel = pixel
			hostile.Frame.Position = onMap(Vector2.new(x + 0.5, y + 0.5))
		end
		local isDim = math.sin(clock * 7 + phase) > 0.8
		if isDim ~= hostile.IsDim then
			hostile.IsDim = isDim
			hostile.Frame.BackgroundTransparency = if isDim then 0.5 else 0
		end
	end
	local count = dig.Shown * 9 + math.floor(dig.Age * 13)
	if count ~= dig.Counted then
		dig.Counted = count
		dig.Count.Text = tostring(count)
	end

	-- Him: beating as his crystal does, a ping going out from him.
	local thump = (clock * 1.6) % 1
	dig.RexScale.Scale = 1 + 0.16 * math.exp(-thump * 9)
	local wave = (clock * 0.9) % 1
	dig.RexPing.Size = UDim2.fromScale((REX_WIDE + 6 * wave) / MAP, (REX_WIDE + 6 * wave) / MAP)
	dig.RexLine.Transparency = wave
	for i, crack in dig.Crack do
		local isLit = math.sin(clock * 6 - i * 0.8) > 0.3
		if isLit == crack.IsLit then continue end
		crack.IsLit = isLit
		crack.Frame.BackgroundTransparency = if isLit then 0 else 0.6
	end

	for i, blip in dig.Blips do
		blip.Age += dt
		local mode = blip.Mode
		local isDark = mode == "Dark"
		-- A loss: out in a flash and a big ring, then a dull red pixel where they were.
		local isFlash = isDark and blip.Age < 0.07
		local color = if isDark
			then (if isFlash then WHITE else Color3.fromRGB(110, 24, 24))
			elseif mode == "Race" then (if math.sin(blip.Age * 30) > 0 then WHITE else RED)
			elseif mode == "Flat" then RED
			else blip.Mark
		if color ~= blip.Shown then
			blip.Shown = color
			blip.Dot.BackgroundColor3 = color
			blip.Line.Color = if isDark then (if isFlash then WHITE else RED) else color
			dig.Marks[i].BackgroundColor3 = if isDark then Color3.fromRGB(70, 30, 32) else color
		end
		-- A ring going out: a beat's small one (DigBeat), a loss's big one (DigMode).
		local since = blip.Beat
		if since < 0 then continue end
		local u = math.min(since / (if isDark then 0.6 else 0.45), 1)
		local wide = 1 + (if isDark then 9 else 4) * u
		blip.Ping.Visible = u < 1
		blip.Ping.Size = UDim2.fromScale(wide / MAP, wide / MAP)
		blip.Line.Transparency = u
		blip.Beat = if u >= 1 then -1 else since + dt
	end
end

-- A picture knocked sideways, `strength` of the way, dying out.
function Screens.Knock(root: Frame, clock: number, strength: number)
	root.Position = if strength < 0.01
		then UDim2.new()
		else UDim2.fromOffset(math.sin(clock * 83) * 30 * strength, math.sin(clock * 61 + 2) * 16 * strength)
end

----------------------------------------------------------------------------------------------------------------------
-- The small ones.
----------------------------------------------------------------------------------------------------------------------
-- Whose hatch this is.
function Screens.Sign(face: BasePart, who)
	local _, root = page(face, 60, 1.25)
	local bar = box(
		root,
		{ Position = UDim2.fromScale(0.07, 0.14), Size = UDim2.fromScale(0.035, 0.46), BackgroundColor3 = who.Mark }
	)
	local name = text(root, {
		Position = UDim2.fromScale(0.15, 0.1),
		Size = UDim2.fromScale(0.8, 0.34),
		Text = who.Name,
		AutoLocalize = false,
		FontFace = DISPLAY,
	})
	local role = text(root, {
		Position = UDim2.fromScale(0.15, 0.45),
		Size = UDim2.fromScale(0.8, 0.15),
		Text = who.Role,
		TextColor3 = PALE,
	})
	local rule = box(root, {
		Position = UDim2.fromScale(0.07, 0.67),
		Size = UDim2.new(0.86, 0, 0, 3),
		BackgroundColor3 = GREEN,
		BackgroundTransparency = 0.4,
	})
	local word = text(root, {
		Position = UDim2.fromScale(0.07, 0.73),
		Size = UDim2.fromScale(0.86, 0.17),
		Text = "DEPLOYED",
		TextColor3 = GREEN,
	})
	return { Bar = bar, Name = name, Role = role, Rule = rule, Word = word, Mark = who.Mark }
end

function Screens.SetSign(sign, mode: string)
	local isLost = mode == "Lost"
	local tint = if isLost then RED else GREEN
	sign.Word.Text = if isLost then "SIGNAL LOST" else "DEPLOYED"
	sign.Word.TextColor3, sign.Rule.BackgroundColor3 = tint, tint
	sign.Name.TextColor3 = if isLost then Color3.fromRGB(104, 92, 100) else WHITE
	sign.Role.TextColor3 = if isLost then Color3.fromRGB(80, 74, 84) else PALE
	sign.Bar.BackgroundColor3 = if isLost then Color3.fromRGB(74, 34, 36) else sign.Mark
end

function Screens.Header(face: BasePart)
	local _, root = page(face, 40, 1.4)
	return text(root, {
		Position = UDim2.fromScale(0.04, 0.16),
		Size = UDim2.fromScale(0.92, 0.68),
		Text = "COMMAND",
		FontFace = DISPLAY,
		TextColor3 = CYAN,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
end

-- The desk's small screens: bars that never sit still.
function Screens.Wing(face: BasePart, seed: number)
	local _, root = page(face, 60, 1)
	local bars = {}
	for i = 1, 14 do
		bars[i] = box(root, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0.05 + (i - 1) * 0.065, 0.9),
			Size = UDim2.fromScale(0.048, 0.4),
			BackgroundColor3 = CYAN,
			BackgroundTransparency = 0.25,
		})
	end
	return { Bars = bars, Seed = seed }
end

function Screens.StepWing(wing, clock: number, tint: Color3, strength: number)
	for i, bar in wing.Bars do
		local wave = math.sin(clock * 2.1 + i * 0.7 + wing.Seed) * 0.5
			+ math.sin(clock * 5.3 + i * 1.9 + wing.Seed) * 0.3
		bar.Size = UDim2.fromScale(0.048, math.clamp(0.08 + (0.34 + wave * 0.3) * strength, 0.05, 0.85))
		bar.BackgroundColor3 = tint
	end
end

return Screens
