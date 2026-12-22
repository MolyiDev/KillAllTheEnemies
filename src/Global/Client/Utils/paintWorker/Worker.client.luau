-- One of lookPaint's workers: works out bands of a painting's pixels in parallel and writes each into the painting's
-- image itself, once serial, so the pixels are never copied to another VM; the Actor's Done event only says a band is
-- in. Off in the tree: lookPaint clones the Actor and turns each copy on. The frame waits for whatever runs in parallel,
-- so a worker takes one SLICE of it at most, however many bands wait (performance/19-actors.md).
local RunService = game:GetService("RunService")
local paintPixels = require(script.Parent.Parent.paintPixels)

local actor = script:GetActor() :: Actor
local done = actor:WaitForChild("Done") :: BindableEvent

local SLICE = 0.002

type TBand = {
	Job: number,
	Image: EditableImage,
	-- Its first row in the texture.
	Top: number,
	Cells: buffer,
	Colors: buffer,
	Width: number,
	Rows: number,
	Scale: number,
	Seams: buffer?,
	-- How far it is: the rows done and their pixels, made as it is begun (in parallel: a megabyte or more for each
	-- painting that waits, all at once, would hold the frame).
	Done: number,
	Pixels: buffer?,
}

local waiting: { TBand } = {}
-- Bands painted since the last serial moment, when they are written (an image takes no pixels in parallel).
local painted: { TBand } = {}
local isWorking = false

local function handOver()
	for _, band in painted do
		-- A band is told of even when its image will not take it: its painting, and all after it, would wait for good.
		local isIn, problem = pcall(function()
			band.Image:WritePixelsBuffer(
				Vector2.new(0, band.Top * band.Scale),
				Vector2.new(band.Width, band.Rows) * band.Scale,
				band.Pixels :: buffer
			)
		end)
		if not isIn then warn(`[paintWorker] {problem}`) end
		done:Fire(band.Job)
	end
	table.clear(painted)
end

-- Paints what waits for one slice.
local function paint()
	local from = os.clock()
	while #waiting > 0 do
		local band = waiting[1]
		local pixels = band.Pixels or buffer.create(band.Width * band.Rows * band.Scale * band.Scale * 4)
		band.Pixels = pixels
		while band.Done < band.Rows do
			if os.clock() - from >= SLICE then return end
			paintPixels.Cells(band.Cells, band.Colors, band.Width, band.Done, band.Done, pixels, band.Scale)
			band.Done += 1
		end
		if band.Seams then paintPixels.Seams(band.Seams, band.Colors, band.Width, pixels, band.Scale) end
		table.remove(waiting, 1)
		table.insert(painted, band)
	end
end

actor:BindToMessage(
	"Paint",
	function(
		job: number,
		image: EditableImage,
		top: number,
		cells: buffer,
		colors: buffer,
		width: number,
		rows: number,
		scale: number,
		seams: buffer?
	)
		table.insert(waiting, {
			Job = job,
			Image = image,
			Top = top,
			Cells = cells,
			Colors = colors,
			Width = width,
			Rows = rows,
			Scale = scale,
			Seams = seams,
			Done = 0,
			Pixels = nil,
		})
		if isWorking then return end
		isWorking = true
		repeat
			task.desynchronize()
			paint()
			task.synchronize()
			handOver()
			RunService.Heartbeat:Wait()
		until #waiting == 0
		isWorking = false
	end
)

-- Listening: lookPaint may send.
done:Fire(0)
