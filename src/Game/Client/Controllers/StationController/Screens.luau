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
		Text = "DIG SITE  -  LIVE",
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

-- The dig as a map: its grid, the pit, and a square ring closing on where they are.
function Screens.Dig(face: BasePart)
	local _, root = page(face, 50, 1.1)
	text(root, {
		Position = UDim2.fromScale(0.06, 0.06),
		Size = UDim2.fromScale(0.88, 0.12),
		Text = "DIG SITE",
		TextColor3 = CYAN,
	})
	local map = box(root, {
		Position = UDim2.fromScale(0.06, 0.23),
		Size = UDim2.fromScale(0.88, 0.7),
		BackgroundColor3 = Color3.fromRGB(12, 30, 42),
		BackgroundTransparency = 0.2,
		ClipsDescendants = true,
	})
	for i = 1, 7 do
		box(map, {
			Position = UDim2.fromScale(i / 8, 0),
			Size = UDim2.new(0, 2, 1, 0),
			BackgroundColor3 = CYAN,
			BackgroundTransparency = 0.85,
		})
		if i < 5 then
			box(map, {
				Position = UDim2.fromScale(0, i / 5),
				Size = UDim2.new(1, 0, 0, 2),
				BackgroundColor3 = CYAN,
				BackgroundTransparency = 0.85,
			})
		end
	end
	-- The land in the grid's own cells, the pit in it.
	for y, row in { "00111100", "01111110", "11122111", "01122110", "00111100" } do
		for x = 1, #row do
			local kind = row:sub(x, x)
			if kind == "0" then continue end
			box(map, {
				Position = UDim2.new((x - 1) / 8, 3, (y - 1) / 5, 3),
				Size = UDim2.new(1 / 8, -4, 1 / 5, -4),
				BackgroundColor3 = if kind == "2" then Color3.fromRGB(20, 56, 74) else Color3.fromRGB(44, 120, 140),
				BackgroundTransparency = 0.35,
			})
		end
	end
	local pin = box(map, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = GREEN,
	})
	local echo = box(map, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromOffset(60, 60),
		BackgroundTransparency = 1,
	})
	local line = Instance.new("UIStroke")
	line.Thickness = 5
	line.LineJoinMode = Enum.LineJoinMode.Miter
	line.Parent = echo
	return { Pin = pin, Echo = echo, Line = line, Root = root }
end

-- `tint` the signal's, nil with nobody on the line.
function Screens.StepDig(dig, clock: number, tint: Color3?)
	local share = clock * 0.8 % 1
	dig.Pin.BackgroundColor3 = tint or RED
	dig.Pin.BackgroundTransparency = if tint == nil and math.sin(clock * 9) < 0 then 0.7 else 0
	dig.Echo.Size = UDim2.fromOffset(170 - 140 * share, 170 - 140 * share)
	dig.Line.Color = tint or RED
	dig.Line.Transparency = if tint then 1 - share else 1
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
