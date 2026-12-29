-- What makes a river of the lava run (the field's Rivers, stage 2 on): rafts of dark crust and bright threads carried down its middle line, a picture on Beams laid flat on the
-- lava, which the engine moves by itself: nothing of it is written a frame. Its edges stay as the lava's own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Pace = require(script.Parent.Pace)
local Tune = require(script.Parent.Tune)

local Flow = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- Over the lava, under what shuts it beneath a warning (Shade).
local LIFT = 0.02
-- The picture's own length, and how fast it runs (studs a second).
local LONG, PACE = 16, 5.5
-- One piece is about this long; how round a bend is.
local PIECE, ROUND = 16, 0.36
-- As wide as the river less its cooled edge.
local WIDE = 0.86
-- It shows over FADES once the lava has got there, in so many steps.
local FADES, FADE_STEPS, AFTER = 1.6, 5, 1.1

type TPiece = { Beam: Beam, At: number, Shown: number }

local pieces: { TPiece } = {}
-- How far it is dead, in so many steps, and its colour then.
local DIMS, DEAD = 6, Color3.fromRGB(74, 40, 36)
local dimmed = 0
local coming: { TPiece } = {}
-- A giant's lava lies over them all (Tide): each is a draw call, seen or not, so they are out of it meanwhile, the first `hid` of them, a few more or fewer a frame.
Flow.IsCovered = false
local hid, HIDES = 0, 8
local held: { Attachment } = {}

local function newAttachment(at: Vector3, way: Vector3): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = "CoreFlow"
	-- A Beam's width runs along its attachments' Y, and it leaves them along their X.
	attachment.CFrame = CFrame.fromMatrix(at + UP * LIFT, way, way:Cross(UP).Unit)
	attachment.Parent = Workspace.Terrain
	table.insert(held, attachment)
	return attachment
end

-- A line through its points (a Catmull-Rom's), and how wide it is there.
local function walk(points: { { number } }, wide: { number }): ({ Vector3 }, { number })
	local line, widths = {}, {}
	local function pointAt(i: number): Vector3
		local row = points[math.clamp(i, 1, #points)]
		return Vector3.new(row[1], row[2], row[3])
	end
	for i = 1, #points - 1 do
		local a, b, c, d = pointAt(i - 1), pointAt(i), pointAt(i + 1), pointAt(i + 2)
		for step = 0, 15 do
			local t = step / 16
			local t2, t3 = t * t, t * t * t
			table.insert(
				line,
				0.5 * (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t2 + (b * 3 - a - c * 3 + d) * t3)
			)
			table.insert(widths, wide[i] + (wide[i + 1] - wide[i]) * t)
		end
	end
	table.insert(line, pointAt(#points))
	table.insert(widths, wide[#points])
	return line, widths
end

local function show(piece: TPiece, share: number)
	local step = math.floor(math.clamp(share, 0, 1) * FADE_STEPS)
	if step == piece.Shown then return end
	piece.Shown = step
	piece.Beam.Transparency = NumberSequence.new(1 - step / FADE_STEPS)
	piece.Beam.Enabled = step > 0 and hid == 0
end

local function lay(field: coreField.TField, row: coreField.TRow)
	local line, widths = walk(row.points, row.wide)
	local lengths = { 0 }
	for i = 2, #line do
		lengths[i] = lengths[i - 1] + (line[i] - line[i - 1]).Magnitude
	end
	local long = lengths[#lengths]
	-- Pieces of one length, the picture a whole number of times in each: they join, and all run at one pace.
	local count = math.max(math.round(long / PIECE), 1)
	local each = long / count
	local tile = each / math.max(math.round(each / LONG), 1)
	local index = 1
	local function at(s: number): (Vector3, Vector3, number)
		while index < #line - 1 and lengths[index + 1] < s do
			index += 1
		end
		local u = math.clamp((s - lengths[index]) / math.max(lengths[index + 1] - lengths[index], 1e-3), 0, 1)
		local before, after = line[math.max(index - 1, 1)], line[math.min(index + 2, #line)]
		return line[index]:Lerp(line[index + 1], u),
			((after - before) * FLAT).Unit,
			widths[index] + (widths[index + 1] - widths[index]) * u
	end
	local from, way, wide = at(0)
	for i = 1, count do
		local to, on, broad = at(each * i)
		local beam = Instance.new("Beam")
		beam.Name = "CoreFlow"
		beam.Texture, beam.TextureMode = Tune.IMAGES.Flow, Enum.TextureMode.Wrap
		beam.TextureLength, beam.TextureSpeed = tile, PACE / tile
		beam.FaceCamera, beam.Segments = false, 8
		beam.LightInfluence, beam.LightEmission = 0, 0
		beam.Width0, beam.Width1 = wide * WIDE, broad * WIDE
		beam.CurveSize0, beam.CurveSize1 = each * ROUND, each * ROUND
		beam.Attachment0, beam.Attachment1 = newAttachment(from, way), newAttachment(to, on)
		beam.Transparency, beam.Enabled = NumberSequence.new(1), false
		local middle = (from + to) / 2
		local front = math.huge
		for _, box in field.Lava do
			if middle.X < box.X0 - 1 or middle.X > box.X1 + 1 or middle.Z < box.Z0 - 1 or middle.Z > box.Z1 + 1 then
				continue
			end
			front = math.min(front, coreField.FrontAt(box, middle.X, middle.Z))
		end
		local piece = { Beam = beam, At = (if front < math.huge then front else row.at or 0) + AFTER, Shown = -1 }
		table.insert(pieces, piece)
		table.insert(coming, piece)
		from, way, wide = to, on, broad
	end
end

function Flow.Start(field: coreField.TField, clock: number)
	for _, row in field.Rivers do
		Pace.Wait()
		if #row.points > 1 then lay(field, row) end
	end
	Flow.Step(clock)
end

function Flow.Step(clock: number)
	local wanted = if Flow.IsCovered then #pieces else 0
	while hid < wanted do
		hid += 1
		pieces[hid].Beam.Enabled = false
		if hid % HIDES == 0 then break end
	end
	while hid > wanted do
		pieces[hid].Beam.Enabled = pieces[hid].Shown > 0
		hid -= 1
		if hid % HIDES == 0 then break end
	end
	for index = #coming, 1, -1 do
		local piece = coming[index]
		show(piece, (clock - piece.At) / FADES)
		if piece.Shown < FADE_STEPS then continue end
		coming[index] = coming[#coming]
		coming[#coming] = nil
	end
end

-- `share` of the way to dead: what a river carries goes dark, and hardly moves.
function Flow.Dim(share: number)
	local step = math.floor(share * DIMS)
	if step == dimmed then return end
	dimmed = step
	for _, piece in pieces do
		piece.Beam.Color = ColorSequence.new(Color3.new(1, 1, 1):Lerp(DEAD, step / DIMS))
		piece.Beam.TextureSpeed = PACE / piece.Beam.TextureLength * (1 - 0.8 * step / DIMS)
	end
end

-- As bright as `share` of its own (Dim).
function Flow.Shine(share: number)
	for _, piece in pieces do
		piece.Beam.Brightness = share
	end
end

-- Seen from here on: till then the stage before stands, with its own.
function Flow.Show()
	for _, piece in pieces do
		piece.Beam.Parent = Workspace.Terrain
	end
end

function Flow.Clear()
	dimmed, hid, Flow.IsCovered = 0, 0, false
	for _, piece in pieces do
		piece.Beam:Destroy()
	end
	for _, attachment in held do
		attachment:Destroy()
	end
	table.clear(pieces)
	table.clear(coming)
	table.clear(held)
end

return Flow
