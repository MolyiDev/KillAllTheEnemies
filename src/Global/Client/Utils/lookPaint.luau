-- Repaints what a player wears (the COLORS pass): a look's texture drawn again from its paint map (paintMaps/<Model>,
-- generated with its upload, every pixel a colour slot's tone and height) in the ramps its paints make (ColorsCore.Ramp;
-- a fade mixes its two ramps by the texel's height over its slot's own heights), as a SurfaceAppearance (the only thing that glows: a model's emissive mask goes with it). Engine facts, measured in a
-- Lobby playtest on 2026-12-07:
--   - CreateSurfaceAppearanceAsync takes only an EditableImage's content, for every map (an asset id or a read-only
--     DataModel copy is refused), and an appearance built on one is redrawn whenever its pixels change;
--   - Pixelated sampling on such an appearance draws a tiny copy of the image (the whole hat one flat colour), so a
--     painting is drawn NEAR_SCALE or FAR_SCALE times its texture's size, a texel a block, and sampled smoothly;
--   - a client's editable images share about 78 MiB, so a painting is shared by every handle drawn in it, let go with
--     the last, and EquipmentWearController paints only the nearest looks.
-- The experience needs "Allow Mesh / Image APIs" on; when painting fails a look keeps its own colours (warned once).
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
-- The UI's own copy (the path every UI module requires it by): its stamps are compared with theirs.
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local frameLabel = require(script.Parent.frameLabel)

local paintMaps = script.Parent.paintMaps

type TMap = {
	Size: Vector2,
	EmissiveMask: string?,
	Slots: { { Name: string, Key: number, Tones: { Color3 } } },
	Alphabet: string,
	Palette: { { Slot: number, Tone: number, Color: Color3, Alpha: number } },
	Rows: { string },
	Heights: { string },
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
}

type TShared = {
	Image: EditableImage,
	Users: number,
}

-- A handle painted from a shared image: its painting's key, its own appearance (kept to put back) and how many times it
-- has been asked, so a painting that yielded behind a newer ask is dropped.
type THandle = {
	Key: string?,
	Own: SurfaceAppearance?,
	Asked: number,
}

-- How many image pixels a texel is drawn as, across and down: up close (and every glow mask, made once a model), and
-- far off, where a hat is a few dozen px tall and a quarter of the memory does.
local NEAR_SCALE = 4
local FAR_SCALE = 2
-- A picture of a look (an outfit's thumbnail), a texel a pixel.
local THUMB_SCALE = 1
-- The paint map's heights, 0 to 63.
local LEVELS = 64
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

local decoded: { [string]: TDecoded | false } = {}
local shared: { [string]: TShared } = {}
local handles: { [BasePart]: THandle } = {}
-- Each glowing model's emissive mask at NEAR_SCALE, loaded once and kept; false once it failed, so it is not asked
-- again; "Loading" while the first ask yields, so a second waits for it instead of loading its own.
local masks: { [string]: EditableImage | false | "Loading" } = {}
local hasWarned = false

local function warnOnce(message: string)
	if hasWarned then return end
	hasWarned = true
	warn(`[lookPaint] {message}: looks keep their own colours`)
end

local function decode(modelName: string): TDecoded?
	local known = decoded[modelName]
	if known ~= nil then return known or nil end
	local module = paintMaps:FindFirstChild(modelName)
	if not module or not module:IsA("ModuleScript") then
		decoded[modelName] = false
		return nil
	end

	local map = (require :: any)(module) :: TMap
	local width, height = map.Size.X, map.Size.Y
	local index = {}
	for at = 1, #map.Alphabet do
		index[string.byte(map.Alphabet, at)] = at - 1
	end
	local palette = map.Palette
	local cells = buffer.create(width * height * 2)
	local top = 0
	local slotLow, slotHigh = {}, {}
	for y, row in map.Rows do
		local heightRow = map.Heights[y]
		for x = 1, width do
			local at = (y - 1) * width + x - 1
			local entry = index[string.byte(row, x)]
			local level = math.min(index[string.byte(heightRow, x)], LEVELS - 1)
			buffer.writeu16(cells, at * 2, entry * LEVELS + level + 1)
			if level > top then top = level end
			local slot = palette[entry + 1].Slot
			if slot > 0 then
				slotLow[slot] = math.min(slotLow[slot] or level, level)
				slotHigh[slot] = math.max(slotHigh[slot] or level, level)
			end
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
	}
	decoded[modelName] = result
	return result
end

-- Whether the look of model `modelName` can be repainted (it has a paint map).
function lookPaint.CanPaint(modelName: string): boolean
	return decode(modelName) ~= nil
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

-- Writes a `width` x `height` texture into `pixels` (that texture at `scale`), each texel a block of `colorAt(texel)`:
-- a texel row's blocks once, then that row copied down the block.
local function blit(width: number, height: number, pixels: buffer, scale: number, colorAt: (at: number) -> number)
	local rowBytes = width * scale * 4
	for y = 0, height - 1 do
		local rowStart = y * scale * rowBytes
		for x = 0, width - 1 do
			local color = colorAt(y * width + x)
			local at = rowStart + x * scale * 4
			for step = 0, scale - 1 do
				buffer.writeu32(pixels, at + step * 4, color)
			end
		end
		for copy = 1, scale - 1 do
			buffer.copy(pixels, rowStart + copy * rowBytes, pixels, rowStart, rowBytes)
		end
	end
end

-- An image at `scale` holding `colors` (cellPixels) laid out as the map, nil when the client refuses one.
local function paintedImage(data: TDecoded, scale: number, colors: { number }): (EditableImage?, buffer)
	local pixels = buffer.create(data.Pixels * scale * scale * 4)
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = data.Map.Size * scale })
	end)
	if not ok or not image then
		warnOnce(`no EditableImage ({image})`)
		return nil, pixels
	end

	local cells = data.Cells
	blit(data.Width, data.Height, pixels, scale, function(at: number): number
		return colors[buffer.readu16(cells, at * 2)]
	end)
	image:WritePixelsBuffer(Vector2.zero, data.Map.Size * scale, pixels)
	return image, pixels
end

-- The emissive mask of model `modelName` at NEAR_SCALE (yields the first time), nil for a model with none or one that
-- could not load.
local function maskOf(modelName: string, data: TDecoded): EditableImage?
	local id = data.Map.EmissiveMask
	if not id then return nil end
	while masks[modelName] == "Loading" do
		task.wait()
	end
	local known = masks[modelName]
	if known ~= nil then return if known then known :: EditableImage else nil end

	masks[modelName] = "Loading"
	local ok, mask = pcall(function()
		local source = AssetService:CreateEditableImageAsync(Content.fromUri(id))
		local size = source.Size
		local texels = source:ReadPixelsBuffer(Vector2.zero, size)
		source:Destroy()
		local pixels = buffer.create(size.X * size.Y * NEAR_SCALE * NEAR_SCALE * 4)
		blit(size.X, size.Y, pixels, NEAR_SCALE, function(at: number): number
			return buffer.readu32(texels, at * 4)
		end)
		local scaled = AssetService:CreateEditableImage({ Size = size * NEAR_SCALE })
		scaled:WritePixelsBuffer(Vector2.zero, size * NEAR_SCALE, pixels)
		return scaled
	end)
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

local function release(key: string?)
	if not key then return end
	local entry = shared[key]
	if not entry then return end
	entry.Users -= 1
	if entry.Users > 0 then return end
	shared[key] = nil
	entry.Image:Destroy()
end

local function acquire(
	modelName: string,
	paints: { ColorsCore.TPaint },
	data: TDecoded,
	scale: number
): (string, TShared?)
	local key = keyOf(modelName, paints, scale)
	local entry = shared[key]
	if entry then
		entry.Users += 1
		return key, entry
	end
	local image = paintedImage(data, scale, cellPixels(data, paints))
	if not image then return key, nil end

	entry = { Image = image, Users = 1 }
	shared[key] = entry
	return key, entry
end

-- Paints the handles of a look of model `modelName` (an accessory's Handle each) in `paints`, a TPaint a colour slot,
-- at `scale` (NEAR_SCALE by default, FAR_SCALE, or THUMB_SCALE for a picture); every slot its own colour puts their
-- own colours back. Returns at once: a new painting is put on from a thread of its own when it is built, or dropped if
-- the handle was asked again or has gone.
function lookPaint.Paint(parts: { BasePart }, modelName: string, paints: { ColorsCore.TPaint }, scale: number?)
	local data = decode(modelName)
	if not data then return end
	local drawn = scale or NEAR_SCALE
	local key = keyOf(modelName, paints, drawn)
	local isPlain = ColorsCore.IsAllOwn(paints)

	for _, handle in parts do
		local record = handles[handle]
		if not record and isPlain then continue end
		if record and record.Key == key then continue end
		if not record then
			record = { Key = nil, Own = ownOf(handle), Asked = 0 }
			handles[handle] = record
			handle.Destroying:Once(function()
				local gone = handles[handle]
				handles[handle] = nil
				if gone then release(gone.Key) end
			end)
		end
		local current = record :: THandle
		current.Asked += 1
		local asked = current.Asked
		release(current.Key)
		current.Key = nil
		if isPlain then
			restore(handle, current.Own)
			continue
		end

		local entryKey, entry = acquire(modelName, paints, data, drawn)
		if not entry then continue end
		current.Key = entryKey
		task.spawn(function()
			local surface = surfaceOn(entry.Image, current.Own, maskOf(modelName, data))
			if not surface then return end
			if handles[handle] ~= current or current.Asked ~= asked or not handle.Parent then
				surface:Destroy()
				return
			end
			wear(handle, surface, current.Own)
		end)
	end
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

-- A painting of its own on `parts` at NEAR_SCALE (the classes screen's avatar and preview), which a pick repaints in
-- place with the paint wave. Nil for a model with no paint map, or when painting fails.
function lookPaint.Live(parts: { BasePart }, modelName: string, paints: { ColorsCore.TPaint }): TLive?
	local data = decode(modelName)
	if not data then return nil end
	local shown = cellPixels(data, paints)
	local image, pixels = paintedImage(data, NEAR_SCALE, shown)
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

	local from: { number } = shown
	local to: { number } = shown
	local shine: { number } = shown
	local startedAt = 0
	local stepper: RBXScriptConnection? = nil

	local function stop()
		if not stepper then return end
		stepper:Disconnect()
		stepper = nil
	end

	-- Every texel under the wave's front `front` (in the map's heights) in its new colour, those in the band lit, the
	-- rest still in the old.
	local function draw(front: number)
		local cells = data.Cells
		local behind = front - Wave.BAND
		blit(data.Width, data.Height, pixels, NEAR_SCALE, function(at: number): number
			local cell = buffer.readu16(cells, at * 2)
			local level = (cell - 1) % LEVELS
			return if level < behind then to[cell] elseif level <= front then shine[cell] else from[cell]
		end)
		painted:WritePixelsBuffer(Vector2.zero, data.Map.Size * NEAR_SCALE, pixels)
	end

	local live = {} :: TLive
	live.WavedAt = -math.huge

	function live.Set(_self: TLive, newPaints: { ColorsCore.TPaint }, isWaved: boolean)
		if isGone then return end
		local colors = cellPixels(data, newPaints)
		if not isWaved then
			stop()
			from, to = colors, colors
			draw(math.huge)
			return
		end

		-- A wave over a wave rises from the last one's colours: what was still above its front turns at once.
		from, to = to, colors
		shine = litPixels(data, colors)
		startedAt = UiClock.Now()
		live.WavedAt = startedAt
		if stepper then return end
		stepper = RunService.PreRender:Connect(frameLabel("LookPaintWave", function()
			local progress = math.min(1, (UiClock.Now() - startedAt) / Wave.SECONDS)
			-- Out of the floor fast, easing as it reaches the top.
			local eased = 1 - (1 - progress) ^ 2.2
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
