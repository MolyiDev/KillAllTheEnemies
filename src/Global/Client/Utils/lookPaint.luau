-- Repaints what a player wears (the STYLE PASS): a look's texture drawn again from its paint map (paintMaps/<Model>,
-- generated with its upload, every pixel a colour slot's tone and height) in the ramps its paints make (ColorsCore.Ramp;
-- a fade mixes its two ramps by the texel's height over its slot's own heights), as a SurfaceAppearance (the only thing
-- that glows: a model's emissive mask goes with it). Engine facts, measured in a Lobby playtest on 2026-12-07:
--   - CreateSurfaceAppearanceAsync takes only an EditableImage's content, for every map (an asset id or a read-only
--     DataModel copy is refused), and an appearance built on one is redrawn whenever its pixels change;
--   - Pixelated sampling on such an appearance draws a tiny copy of the image (the whole hat one flat colour), so a
--     painting is drawn NEAR_SCALE or FAR_SCALE times its texture's size, a texel a block, and sampled smoothly;
--   - a client's editable images share 80 MiB (a PC and a phone alike), so a painting is shared by every handle drawn in
--     it, let go with the last, and EquipmentWearController paints only the nearest looks.
-- A painting for a body in the world is worked out by the workers (paintWorker: Actors, each writing a band of it into
-- the image), this thread making the images in one slice of each frame however many wait (performance/19-actors.md).
-- What a handle wears stays on until its painting is ready. A picture's is built at once: a ViewportFrame goes on
-- showing what it drew before a late change.
-- The experience needs "Allow Mesh / Image APIs" on; when painting fails a look keeps its own colours (warned once).
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
-- The UI's own copy (the path every UI module requires it by): its stamps are compared with theirs.
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local frameLabel = require(script.Parent.frameLabel)
local paintPixels = require(script.Parent.paintPixels)

local paintMaps = script.Parent.paintMaps

type TMap = {
	Size: Vector2,
	EmissiveMask: string?,
	Slots: { { Name: string, Key: number, Tones: { Color3 } } },
	Alphabet: string,
	Palette: { { Slot: number, Tone: number, Color: Color3, Alpha: number } },
	Rows: { string },
	Heights: { string },
	-- The sides of the texels two faces share (paintPixels.ReadSeams): the guns' maps have them. Live leaves them out.
	Seams: string?,
}

-- A map read into buffers once: each pixel's cell (its palette entry and height: `(entry - 1) * LEVELS + height + 1`,
-- where a painting's colours are looked up), two bytes each.
type TDecoded = {
	Map: TMap,
	Width: number,
	Height: number,
	Cells: buffer,
	Pixels: number,
	-- The highest height in the map (0-63), what a wave runs to.
	Top: number,
	-- Each colour slot's lowest and highest height: a fade runs over its own slot's, so a small slot gets all of it.
	SlotLow: { number },
	SlotHigh: { number },
	-- The map's Seams as paintPixels reads them, each with its face's cell.
	Seams: buffer?,
	-- The texels by height and where each height's begin (paintPixels.ByLevel): made by the first wave over the model.
	Order: buffer?,
	Starts: buffer?,
}

-- A painting and how many handles hold it. IsBuilt with no Image: it failed, or was let go of before its turn.
type TShared = {
	Key: string,
	Image: EditableImage?,
	IsBuilt: boolean,
	Users: number,
	-- The threads waiting for it.
	Waiting: { thread },
}

-- A handle painted from a shared image: the painting last asked for (its key, nil for its own colours or after a
-- failure), held as Next while it is built and as Worn once it is on; its own appearance (kept to put back) and how
-- many times it has been asked, so a painting that yielded behind a newer ask is dropped.
type THandle = {
	Key: string?,
	Next: TShared?,
	Worn: TShared?,
	Own: SurfaceAppearance?,
	Asked: number,
}

-- A painting the workers are at: its image, and how many bands are still to come.
type TJob = {
	Entry: TShared,
	Image: EditableImage,
	Left: number,
	Began: number,
}

-- Work being spread over frames: when its slice of this one began.
type TPace = { From: number }

-- How many image pixels a texel is drawn as, across and down: up close (and every glow mask, made once a model), and
-- far off, where a hat is a few dozen px tall and a quarter of the memory does.
local NEAR_SCALE = 4
local FAR_SCALE = 2
-- A picture of a look (an outfit's thumbnail), a texel a pixel.
local THUMB_SCALE = 1
-- The longest side of an editable image, px: a texture too tall for its scale is drawn at the most that fits (fitScale).
-- Only a running client refuses a longer one: Studio's edit mode makes it.
local MAX_SIDE = 1024
-- The paint map's heights, 0 to 63.
local LEVELS = 64
-- The most of a frame that this thread's part of the paintings takes, in seconds (the engine's own calls cannot be cut).
local SLICE = 0.002
-- How many workers share a painting, a band of its rows each, and how many paintings are with them at once.
local WORKERS = 6
local MAX_JOBS = 4
-- An appearance of ours, told from the handle's own.
local PAINTED = "Painted"

-- The paint wave (Live's Set): the new colours rise up the model from its lowest point, a band of wet light riding
-- the front: seconds, the band's height in the map's 64 steps and how far toward white its middle goes.
local Wave = table.freeze({
	SECONDS = 0.55,
	BAND = 9,
	SHINE = 0.75,
})

local lookPaint = {}

lookPaint.NEAR_SCALE = NEAR_SCALE
lookPaint.FAR_SCALE = FAR_SCALE
lookPaint.THUMB_SCALE = THUMB_SCALE
-- What a painting's appearance is called.
lookPaint.PAINTED = PAINTED
-- The appearance a handle wears under another one put on it for a moment (the Slime Hat's shut eyes: SlimeHat.luau),
-- while it is: what counts as its own is this one.
lookPaint.Behind = (setmetatable({}, { __mode = "k" }) :: any) :: { [BasePart]: SurfaceAppearance }

local decoded: { [string]: TDecoded | false } = {}
local shared: { [string]: TShared } = {}
local handles: { [BasePart]: THandle } = {}
-- This thread's work for the world's paintings, done in slices by one thread while there is any: the bands that came
-- back, then the paintings to begin, first asked first. One that returns true finished a painting.
local arrived: { () -> boolean } = {}
local queue: { () -> boolean } = {}
local isBuilding = false
-- The workers listening, and the paintings with them by number.
local workers: { Actor } = {}
local hasWorkers = false
local jobs: { [number]: TJob } = {}
local jobCount = 0
local lastJob = 0
-- Each glowing model's emissive mask (maskOf), loaded once and kept; false once it failed, so it is not asked
-- again; "Loading" while the first ask yields, so a second waits for it instead of loading its own.
local masks: { [string]: EditableImage | false | "Loading" } = {}
-- One mask is made at a time, so all of them together take one slice of a frame.
local isMasking = false
local hasWarned = false

-- How long the last painting was in the building, in ms, for the bench.
lookPaint.LastBuildMs = 0

local function warnOnce(message: string)
	if hasWarned then return end
	hasWarned = true
	warn(`[lookPaint] {message}: looks keep their own colours`)
end

-- Rests until the next frame once `pace`'s slice of this one is spent; with no pace, never.
local function rest(pace: TPace?)
	if not pace or os.clock() - pace.From < SLICE then return end
	RunService.Heartbeat:Wait()
	pace.From = os.clock()
end

-- The paint map of model `modelName`, nil for one with none.
local function mapOf(modelName: string): ModuleScript?
	local module = paintMaps:FindFirstChild(modelName)
	return if module and module:IsA("ModuleScript") then module else nil
end

-- The paint map of `modelName` read, once a model: at once, or spread over frames with a `pace`.
local function decode(modelName: string, pace: TPace?): TDecoded?
	local known = decoded[modelName]
	if known ~= nil then return known or nil end
	local module = mapOf(modelName)
	if not module then
		decoded[modelName] = false
		return nil
	end

	local map = (require :: any)(module) :: TMap
	rest(pace)
	local width, height = map.Size.X, map.Size.Y
	local index = buffer.create(256)
	for at = 1, #map.Alphabet do
		buffer.writeu8(index, string.byte(map.Alphabet, at), at - 1)
	end
	local slots = buffer.create(#map.Palette)
	for at, entry in map.Palette do
		buffer.writeu8(slots, at - 1, entry.Slot)
	end
	local lows, highs = buffer.create(#map.Slots + 1), buffer.create(#map.Slots + 1)
	buffer.fill(lows, 0, LEVELS)

	local cells = buffer.create(width * height * 2)
	local top = 0
	for y, row in map.Rows do
		local rowTop =
			paintPixels.ReadRow(row, map.Heights[y], index, slots, LEVELS, cells, (y - 1) * width, lows, highs)
		top = math.max(top, rowTop)
		rest(pace)
	end

	-- A slot no texel is in keeps none.
	local slotLow, slotHigh = {}, {}
	for slot in map.Slots do
		local low = buffer.readu8(lows, slot)
		if low < LEVELS then
			slotLow[slot], slotHigh[slot] = low, buffer.readu8(highs, slot)
		end
	end
	local result: TDecoded = {
		Map = map,
		Width = width,
		Height = height,
		Cells = cells,
		Pixels = width * height,
		Top = top,
		SlotLow = slotLow,
		SlotHigh = slotHigh,
		Seams = if map.Seams then paintPixels.ReadSeams(map.Seams, index, cells, width) else nil,
	}
	decoded[modelName] = result
	return result
end

-- Whether the look of model `modelName` can be repainted (it has a paint map).
function lookPaint.CanPaint(modelName: string): boolean
	return mapOf(modelName) ~= nil
end

-- The colours slot `slot` reads as under `paints` (a TPaint a colour slot, in the paint map's order), for a chip: its
-- top and, for a fade, its bottom; its own key tone where the slot is its own colour.
function lookPaint.SlotColors(modelName: string, slot: number, paints: { ColorsCore.TPaint }): (Color3, Color3?)
	local data = decode(modelName)
	local info = if data then data.Map.Slots[slot] else nil
	if not info then return Color3.new(1, 1, 1), nil end
	local paint = paints[slot] or ColorsCore.OWN
	local top = paint.Top
	if not top then return info.Tones[info.Key], nil end

	return top, paint.Bottom
end

-- The colour slot `slot` reads as under `paints`: its top (SlotColors).
function lookPaint.SlotColor(modelName: string, slot: number, paints: { ColorsCore.TPaint }): Color3
	return (lookPaint.SlotColors(modelName, slot, paints))
end

local function packed(color: Color3, alpha: number): number
	local r = math.clamp(math.round(color.R * 255), 0, 255)
	local g = math.clamp(math.round(color.G * 255), 0, 255)
	local b = math.clamp(math.round(color.B * 255), 0, 255)
	-- Little-endian: the bytes R, G, B, A in order, as WritePixelsBuffer reads them.
	return r + g * 256 + b * 65536 + alpha * 16777216
end

-- Each colour slot's tones at each height under `paints` (`[slot][height + 1][tone]`), worked out once a painting so
-- a texel costs a lookup: a flat or own slot's one ramp at every height, a fade's two ramps mixed in OKLab by how far
-- down its slot's own heights a height is. Heights its slot never reaches stay nil.
local function slotTones(data: TDecoded, paints: { ColorsCore.TPaint }): { { { Color3 } } }
	local result = {}
	for slot, info in data.Map.Slots do
		local paint = paints[slot] or ColorsCore.OWN
		local topRamp, bottomRamp = ColorsCore.Ramps(info.Tones, info.Key, paint)
		local low, high = data.SlotLow[slot] or 0, data.SlotHigh[slot] or 0
		local byLevel = table.create(LEVELS)
		for level = low, high do
			if not bottomRamp then
				byLevel[level + 1] = topRamp
				continue
			end
			local share = if high > low then (high - level) / (high - low) else 0
			local t = ColorsCore.FadeAt(paint, share)
			local mixed = table.create(#topRamp)
			for tone, color in topRamp do
				mixed[tone] = ColorsCore.MixLab(color, bottomRamp[tone] or color, t)
			end
			byLevel[level + 1] = mixed
		end
		result[slot] = byLevel
	end

	return result
end

-- Every cell's colour as a packed pixel under `paints`, indexed as TDecoded's Cells. A fixed entry (slot 0) keeps its
-- own colour.
local function cellPixels(data: TDecoded, paints: { ColorsCore.TPaint }): { number }
	local tones = slotTones(data, paints)
	local palette = data.Map.Palette
	local result = table.create(#palette * LEVELS)
	for at, entry in palette do
		local base = (at - 1) * LEVELS
		local own = packed(entry.Color, entry.Alpha)
		local byLevel = tones[entry.Slot]
		-- A flat or own slot holds one ramp at every height: packed once.
		local lastRamp, lastPixel = nil, own
		for level = 1, LEVELS do
			local ramp = if byLevel then byLevel[level] else nil
			if ramp ~= lastRamp then
				local color = if ramp then ramp[entry.Tone] else nil
				lastRamp, lastPixel = ramp, if color then packed(color, entry.Alpha) else own
			end
			result[base + level] = lastPixel
		end
	end

	return result
end

-- `scale`, or the most a texture of `size` can be drawn at within MAX_SIDE.
local function fitScale(size: Vector2, scale: number): number
	return math.clamp(MAX_SIDE // math.max(size.X, size.Y), 1, scale)
end

-- An empty image for the map at `scale`, nil when the client refuses one.
local function newImage(data: TDecoded, scale: number): EditableImage?
	local isOk, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = data.Map.Size * scale })
	end)
	if isOk and image then return image end
	warnOnce(`no EditableImage ({image})`)
	return nil
end

-- An image of the map at `scale` (or the most that fits) in `paints` and its pixels, nil when the client refuses one;
-- built at once, or spread over frames with a `pace`. `known`: its cellPixels, already worked out.
local function paintedImage(
	data: TDecoded,
	scale: number,
	paints: { ColorsCore.TPaint },
	pace: TPace?,
	known: { number }?
): (EditableImage?, buffer)
	local began = os.clock()
	scale = fitScale(data.Map.Size, scale)
	local colors = paintPixels.Pack(known or cellPixels(data, paints))
	rest(pace)

	local pixels = buffer.create(data.Pixels * scale * scale * 4)
	for y = 0, data.Height - 1 do
		paintPixels.Cells(data.Cells, colors, data.Width, y, y, pixels, scale)
		rest(pace)
	end
	if data.Seams and scale > 1 then paintPixels.Seams(data.Seams, colors, data.Width, pixels, scale) end

	local image = newImage(data, scale)
	if not image then return nil, pixels end
	rest(pace)
	image:WritePixelsBuffer(Vector2.zero, data.Map.Size * scale, pixels)
	lookPaint.LastBuildMs = (os.clock() - began) * 1000

	return image, pixels
end

-- The emissive mask of model `modelName` at NEAR_SCALE, or the most that fits (yields the first time), nil for a model
-- with none or one that could not load.
local function maskOf(modelName: string, data: TDecoded): EditableImage?
	local id = data.Map.EmissiveMask
	if not id then return nil end
	while masks[modelName] == "Loading" do
		task.wait()
	end
	local known = masks[modelName]
	if known ~= nil then return if known then known :: EditableImage else nil end

	masks[modelName] = "Loading"
	local hasTurn = false
	local ok, mask = pcall(function()
		local source = AssetService:CreateEditableImageAsync(Content.fromUri(id))
		while isMasking do
			RunService.Heartbeat:Wait()
		end
		isMasking, hasTurn = true, true
		local size = source.Size
		local texels = source:ReadPixelsBuffer(Vector2.zero, size)
		source:Destroy()
		local scale = fitScale(size, NEAR_SCALE)
		local pixels = buffer.create(size.X * size.Y * scale * scale * 4)
		local pace: TPace = { From = os.clock() }
		for y = 0, size.Y - 1 do
			paintPixels.Enlarge(texels, size.X, y, y, pixels, scale)
			rest(pace)
		end
		local scaled = AssetService:CreateEditableImage({ Size = size * scale })
		scaled:WritePixelsBuffer(Vector2.zero, size * scale, pixels)
		return scaled
	end)
	if hasTurn then isMasking = false end
	if not ok then warnOnce(`no emissive mask for {modelName} ({mask})`) end
	masks[modelName] = if ok then mask else false

	return if ok then mask else nil
end

-- A new appearance on `image` with `own`'s settings: the colour map is the only thing a painting changes.
local function surfaceOn(image: EditableImage, own: SurfaceAppearance?, mask: EditableImage?): SurfaceAppearance?
	local ok, surface = pcall(function()
		return AssetService:CreateSurfaceAppearanceAsync({
			ColorMap = Content.fromObject(image),
			EmissiveMask = if mask then Content.fromObject(mask) else nil,
		})
	end)
	if not ok or not surface then
		warnOnce(`no SurfaceAppearance ({surface})`)
		return nil
	end
	if own then
		surface.AlphaMode = own.AlphaMode
		surface.Color = own.Color
		surface.EmissiveStrength = own.EmissiveStrength
		surface.EmissiveTint = own.EmissiveTint
	end
	surface.Name = PAINTED

	return surface
end

-- The appearance a handle wears now that is not a painting of ours: its own.
local function ownOf(handle: BasePart): SurfaceAppearance?
	local behind = lookPaint.Behind[handle]
	if behind then return if behind.Name ~= PAINTED then behind else nil end
	for _, child in handle:GetChildren() do
		if child:IsA("SurfaceAppearance") and child.Name ~= PAINTED then return child end
	end

	return nil
end

-- Takes any painting of ours off `handle`.
local function strip(handle: BasePart)
	for _, child in handle:GetChildren() do
		if child:IsA("SurfaceAppearance") and child.Name == PAINTED then child:Destroy() end
	end
end

-- Puts `surface` on `handle` in place of whatever it wears, its own appearance kept unparented to put back. A trick's
-- glow is written on whatever appearance the handle wears now (EquipmentTricksController/Local, which looks it up each
-- frame), so the new one takes the glow the old one has at this moment: a flare or a held pulse goes on through it.
local function wear(handle: BasePart, surface: SurfaceAppearance, own: SurfaceAppearance?)
	local worn = handle:FindFirstChildOfClass("SurfaceAppearance")
	if worn then surface.EmissiveStrength = worn.EmissiveStrength end
	strip(handle)
	if own then own.Parent = nil end
	surface.Parent = handle
end

-- Puts `own` back on `handle`, taking any painting off, with the painting's glow as it is now (wear).
local function restore(handle: BasePart, own: SurfaceAppearance?)
	local worn = handle:FindFirstChildOfClass("SurfaceAppearance")
	if own and worn and worn ~= own then own.EmissiveStrength = worn.EmissiveStrength end
	strip(handle)
	if own and own.Parent ~= handle then own.Parent = handle end
end

local function keyOf(modelName: string, paints: { ColorsCore.TPaint }, scale: number): string
	return `{modelName}:{ColorsCore.KeyOf(paints)}@{scale}`
end

-- `entry` is built, or never will be (`image` nil): forgotten then, so the next to ask tries again.
local function settle(entry: TShared, image: EditableImage?)
	entry.IsBuilt = true
	entry.Image = image
	if not image and shared[entry.Key] == entry then shared[entry.Key] = nil end
	local waiting = entry.Waiting
	entry.Waiting = {}
	for _, waiter in waiting do
		task.spawn(waiter)
	end
end

-- The image of `entry` once it is built (yields until then), nil when it never will be.
local function imageOf(entry: TShared): EditableImage?
	if not entry.IsBuilt then
		table.insert(entry.Waiting, coroutine.running())
		coroutine.yield()
	end

	return entry.Image
end

local function release(entry: TShared?)
	if not entry then return end
	entry.Users -= 1
	if entry.Users > 0 then return end
	if shared[entry.Key] == entry then shared[entry.Key] = nil end
	local image = entry.Image
	if image then
		image:Destroy()
	elseif not entry.IsBuilt then
		settle(entry, nil)
	end
end

-- The next thing to do for the world's paintings, nil when there is nothing or the workers have enough.
local function nextStep(): (() -> boolean)?
	local step = table.remove(arrived, 1)
	if step or jobCount >= MAX_JOBS then return step end

	return table.remove(queue, 1)
end

-- Does what there is to do, one slice a frame however many paintings there are: what comes back within a frame waits
-- for the next, or each batch would take a slice of its own. One painting is finished a frame: the engine takes up each
-- new one as it is drawn (twelve in one frame cost it 6 ms on a PC).
local function build()
	if isBuilding then return end
	isBuilding = true
	task.defer(function()
		repeat
			local from = os.clock()
			local step = nextStep()
			while step do
				local isOk, result = pcall(step)
				if not isOk then warn(`[lookPaint] {result}`) end
				if (isOk and result) or os.clock() - from >= SLICE then break end
				step = nextStep()
			end
			RunService.Heartbeat:Wait()
		until #arrived == 0 and #queue == 0 and jobCount == 0
		isBuilding = false
	end)
end

-- A band of job `id` is in its image: the painting is built with the last (true then).
local function take(id: number): boolean
	local job = jobs[id]
	if not job then return false end
	local entry = job.Entry
	job.Left -= 1
	if job.Left > 0 then return false end

	jobs[id] = nil
	jobCount -= 1
	-- Let go of, or built at once for a picture, meanwhile.
	if entry.IsBuilt then
		job.Image:Destroy()
		return false
	end
	lookPaint.LastBuildMs = (os.clock() - job.Began) * 1000
	settle(entry, job.Image)

	return true
end

-- The workers' copies, made once, by the first painting for the world.
local function hire()
	hasWorkers = true
	for _ = 1, WORKERS do
		local worker = script.Parent.paintWorker:Clone()
		local done = Instance.new("BindableEvent")
		done.Name = "Done"
		done.Parent = worker
		done.Event:Connect(function(id: number)
			if id == 0 then
				table.insert(workers, worker)
				return
			end
			table.insert(arrived, function()
				return take(id)
			end)
			build()
		end)
		worker.Worker.Enabled = true
		worker.Parent = script.Parent
	end
end

-- Begins `entry`'s painting: its image, and a band of it to each worker.
local function send(entry: TShared, data: TDecoded, scale: number, paints: { ColorsCore.TPaint })
	local began = os.clock()
	scale = fitScale(data.Map.Size, scale)
	local colors = paintPixels.Pack(cellPixels(data, paints))
	local image = newImage(data, scale)
	if not image then
		settle(entry, nil)
		return
	end

	lastJob += 1
	jobCount += 1
	jobs[lastJob] = { Entry = entry, Image = image, Left = WORKERS, Began = began }

	local rowBytes = data.Width * 2
	for band, worker in workers do
		local top = (band - 1) * data.Height // WORKERS
		local rows = band * data.Height // WORKERS - top
		local cells = buffer.create(rows * rowBytes)
		buffer.copy(cells, 0, data.Cells, top * rowBytes, rows * rowBytes)
		local seams = if data.Seams and scale > 1
			then paintPixels.SeamsIn(data.Seams, top * data.Width, rows * data.Width)
			else nil
		worker:SendMessage("Paint", lastJob, image, top, cells, colors, data.Width, rows, scale, seams)
	end
end

-- `entry`'s turn: read its model's paint map if it is the first, and send it to the workers, or build it here until they
-- all listen (true when that finished it). It may be let go of, or built at once for a picture, at each rest.
local function start(entry: TShared, modelName: string, paints: { ColorsCore.TPaint }, scale: number): boolean
	if entry.IsBuilt then return false end
	local pace: TPace = { From = os.clock() }
	local data = decode(modelName, pace)
	if entry.IsBuilt then return false end
	if data and #workers == WORKERS then
		send(entry, data, scale, paints)
		return false
	end

	local image = if data then (paintedImage(data, scale, paints, pace)) else nil
	if entry.IsBuilt then
		if image then image:Destroy() end
		return false
	end
	settle(entry, image)

	return image ~= nil
end

-- The painting of `paints` at `scale`, held once more: `isSpread` builds it over the frames to come, by the workers
-- (by this thread until they all listen), else it is built when this returns.
local function acquire(modelName: string, paints: { ColorsCore.TPaint }, scale: number, isSpread: boolean): TShared
	local key = keyOf(modelName, paints, scale)
	local entry = shared[key]
	local isNew = entry == nil
	if not entry then
		entry = { Key = key, Image = nil, IsBuilt = false, Users = 0, Waiting = {} }
		shared[key] = entry
	end
	entry.Users += 1
	if entry.IsBuilt then return entry end
	if not isSpread then
		local data = decode(modelName)
		settle(entry, if data then (paintedImage(data, scale, paints)) else nil)
		return entry
	end
	if not isNew then return entry end

	if not hasWorkers then hire() end
	table.insert(queue, function()
		local isOk, result = pcall(start, entry, modelName, paints, scale)
		if isOk then return result end
		-- Whoever waits for it is told.
		if not entry.IsBuilt then settle(entry, nil) end
		error(result, 0)
	end)
	build()

	return entry
end

-- Paints the handles of a look of model `modelName` (an accessory's Handle each) in `paints`, a TPaint a colour slot,
-- at `scale` (NEAR_SCALE by default, FAR_SCALE, or THUMB_SCALE for a picture); every slot its own colour puts their
-- own colours back. Returns at once: a new painting is put on from a thread of its own when it is built (what the handle
-- wears stays on until then, and for good if it fails), or dropped if the handle was asked again or has gone.
function lookPaint.Paint(parts: { BasePart }, modelName: string, paints: { ColorsCore.TPaint }, scale: number?)
	if not mapOf(modelName) then return end
	local drawn = scale or NEAR_SCALE
	local key = keyOf(modelName, paints, drawn)
	local isPlain = ColorsCore.IsAllOwn(paints)

	for _, handle in parts do
		local record = handles[handle]
		if not record and isPlain then continue end
		-- A screen wears its faces, never the model's map (equipmentPieces' TPiece.Faces).
		local accessory = handle.Parent
		if accessory and accessory:FindFirstChild("Faces") then continue end
		if record and record.Key == key then continue end
		if not record then
			record = { Key = nil, Next = nil, Worn = nil, Own = ownOf(handle), Asked = 0 }
			handles[handle] = record
			handle.Destroying:Once(function()
				local gone = handles[handle]
				handles[handle] = nil
				if not gone then return end
				release(gone.Next)
				release(gone.Worn)
			end)
		end
		local current = record :: THandle
		current.Asked += 1
		local asked = current.Asked
		release(current.Next)
		current.Key, current.Next = nil, nil
		if isPlain then
			restore(handle, current.Own)
			release(current.Worn)
			current.Worn = nil
			continue
		end

		local entry = acquire(modelName, paints, drawn, handle:IsDescendantOf(Workspace))
		current.Key, current.Next = key, entry
		task.spawn(function()
			local image = imageOf(entry)
			-- Read by now: the painting was made from it.
			local data = decode(modelName)
			local surface = if image and data then surfaceOn(image, current.Own, maskOf(modelName, data)) else nil
			if handles[handle] ~= current or current.Asked ~= asked or not handle.Parent then
				if surface then surface:Destroy() end
				return
			end
			current.Next = nil
			if not surface then
				current.Key = nil
				release(entry)
				return
			end

			local last = current.Worn
			current.Worn = entry
			wear(handle, surface, current.Own)
			release(last)
		end)
	end
end

-- The bytes of the client's editable images held by the shared paintings and the glow masks (a Live painting left out).
function lookPaint.HeldBytes(): number
	local bytes = 0
	for _, entry in shared do
		local image = entry.Image
		if image then
			bytes += image.Size.X * image.Size.Y * 4
		end
	end
	for _, mask in masks do
		if type(mask) ~= "userdata" then continue end
		local size = (mask :: EditableImage).Size
		bytes += size.X * size.Y * 4
	end

	return bytes
end

-- The handles of `accessories` (equipmentPieces' copies), for Paint.
function lookPaint.HandlesOf(accessories: { Instance }): { BasePart }
	local parts = {}
	for _, accessory in accessories do
		local handle = accessory:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then table.insert(parts, handle) end
	end

	return parts
end

export type TLive = {
	-- Paints the look `paints` at once, or with the paint wave rising through it (`isWaved`).
	Set: (self: TLive, paints: { ColorsCore.TPaint }, isWaved: boolean) -> (),
	-- When the last wave started (UiClock time), for a caller timing its own beat on it.
	WavedAt: number,
	Destroy: (self: TLive) -> (),
}

-- `colors` (cellPixels) with every slot's texels lit toward white, the wave's band: a fixed entry stays as it is.
local function litPixels(data: TDecoded, colors: { number }): { number }
	local result = table.create(#colors)
	for at, entry in data.Map.Palette do
		local base = (at - 1) * LEVELS
		local isFixed = entry.Slot == 0
		for level = 1, LEVELS do
			local color = colors[base + level]
			if isFixed then
				result[base + level] = color
				continue
			end
			-- Each channel a byte (packed's order), each moved toward 255; alpha kept.
			local r, g, b = color % 256, color // 256 % 256, color // 65536 % 256
			local alpha = color // 16777216
			r = math.round(r + (255 - r) * Wave.SHINE)
			g = math.round(g + (255 - g) * Wave.SHINE)
			b = math.round(b + (255 - b) * Wave.SHINE)
			result[base + level] = r + g * 256 + b * 65536 + alpha * 16777216
		end
	end

	return result
end

-- A painting of its own on `parts`, as up close (the classes screen's avatar and preview), which a pick repaints in
-- place with the paint wave. Nil for a model with no paint map, or when painting fails.
function lookPaint.Live(parts: { BasePart }, modelName: string, paints: { ColorsCore.TPaint }): TLive?
	local data = decode(modelName)
	if not data then return nil end
	local shown = cellPixels(data, paints)
	local scale = fitScale(data.Map.Size, NEAR_SCALE)
	local image, pixels = paintedImage(data, scale, paints, nil, shown)
	if not image then return nil end
	local painted = image :: EditableImage
	local owns: { [BasePart]: SurfaceAppearance? } = {}
	local isGone = false

	for _, handle in parts do
		local own = ownOf(handle)
		owns[handle] = own
		task.spawn(function()
			local surface = surfaceOn(painted, own, maskOf(modelName, data))
			if not surface then return end
			if isGone or not handle.Parent then
				surface:Destroy()
				return
			end
			wear(handle, surface, own)
		end)
	end

	-- What the image is of (packed colours a cell), and the wave's: its new colours and those lit.
	local to = paintPixels.Pack(shown)
	local shine = to
	local startedAt = 0
	-- How many of the lowest heights the wave has drawn in their new colour, and how many at least lit.
	local doneLevels, litLevels = 0, 0
	local stepper: RBXScriptConnection? = nil

	local function stop()
		if not stepper then return end
		stepper:Disconnect()
		stepper = nil
	end

	local function show()
		painted:WritePixelsBuffer(Vector2.zero, data.Map.Size * scale, pixels)
	end

	-- Every texel in `to`.
	local function drawWhole()
		paintPixels.Cells(data.Cells, to, data.Width, 0, data.Height - 1, pixels, scale)
	end

	-- The texels of heights `first` to `last` in `colors`.
	local function drawLevels(first: number, last: number, colors: buffer)
		if last < first then return end
		local order, starts = data.Order :: buffer, data.Starts :: buffer
		local from, past = buffer.readu32(starts, first * 4), buffer.readu32(starts, (last + 1) * 4)
		paintPixels.Some(order, from, past - 1, data.Cells, colors, data.Width, pixels, scale)
	end

	-- Every texel under the wave's front `front` (in the map's heights) in its new colour, those in the band lit, the
	-- rest still in the old: only the heights the front or the band's end passed since the last are drawn.
	local function draw(front: number)
		local done = math.clamp(math.ceil(front - Wave.BAND), 0, LEVELS)
		local lit = math.clamp(math.floor(front) + 1, 0, LEVELS)
		if done <= doneLevels and lit <= litLevels then return end
		drawLevels(doneLevels, done - 1, to)
		drawLevels(math.max(litLevels, done), lit - 1, shine)
		doneLevels, litLevels = math.max(done, doneLevels), math.max(lit, litLevels)
		show()
	end

	local live = {} :: TLive
	live.WavedAt = -math.huge

	function live.Set(_self: TLive, newPaints: { ColorsCore.TPaint }, isWaved: boolean)
		if isGone then return end
		local colors = cellPixels(data, newPaints)
		if not isWaved then
			stop()
			to = paintPixels.Pack(colors)
			drawWhole()
			show()
			return
		end

		-- A wave over a wave rises from the last one's colours: what was still above its front turns at once.
		if stepper then drawWhole() end
		if not data.Order then
			data.Order, data.Starts = paintPixels.ByLevel(data.Cells, data.Pixels, LEVELS)
		end
		to, shine = paintPixels.Pack(colors), paintPixels.Pack(litPixels(data, colors))
		doneLevels, litLevels = 0, 0
		startedAt = UiClock.Now()
		live.WavedAt = startedAt
		if stepper then return end
		stepper = RunService.PreRender:Connect(frameLabel("LookPaintWave", function()
			local progress = math.min(1, (UiClock.Now() - startedAt) / Wave.SECONDS)
			-- Out of the floor fast, easing as it reaches the top.
			local eased = 1 - (1 - progress) ^ 2.2
			-- Its end is past the highest texel and the band: all of it in its new colour.
			draw(-1 + eased * (data.Top + Wave.BAND + 2))
			if progress >= 1 then stop() end
		end))
	end

	function live.Destroy(_self: TLive)
		if isGone then return end
		isGone = true
		stop()
		for handle, own in owns do
			if handle.Parent then restore(handle, own) end
		end
		painted:Destroy()
	end

	return live
end

return lookPaint
