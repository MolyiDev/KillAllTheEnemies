-- Repaints what a player wears (the COLORS pass): a look's texture drawn again from its paint map (paintMaps/<Model>,
-- generated with its upload, every pixel a colour slot's tone) in the ramps its swatches make (ColorsCore.Ramp), as a
-- SurfaceAppearance (the only thing that glows: a model's emissive mask goes with it). Engine facts, measured in a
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
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local UiClock = require(script.Parent.Parent.UI.UiClock)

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

-- A map read into buffers once: each pixel's palette entry and height, a byte each.
type TDecoded = {
	Map: TMap,
	Width: number,
	Height: number,
	Entries: buffer,
	Heights: buffer,
	Pixels: number,
	-- The highest height in the map (0-63), what a wave runs to.
	Top: number,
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
	local entries = buffer.create(width * height)
	local heights = buffer.create(width * height)
	local top = 0
	for y, row in map.Rows do
		local heightRow = map.Heights[y]
		for x = 1, width do
			local at = (y - 1) * width + x - 1
			buffer.writeu8(entries, at, index[string.byte(row, x)])
			local level = index[string.byte(heightRow, x)]
			buffer.writeu8(heights, at, level)
			if level > top then top = level end
		end
	end

	local result: TDecoded = {
		Map = map,
		Width = width,
		Height = height,
		Entries = entries,
		Heights = heights,
		Pixels = width * height,
		Top = top,
	}
	decoded[modelName] = result
	return result
end

-- Whether the look of model `modelName` can be repainted (it has a paint map).
function lookPaint.CanPaint(modelName: string): boolean
	return decode(modelName) ~= nil
end

-- Each colour slot's ramp under `picks` (a swatch id a slot), lightest first: its own where a pick is ORIGINAL.
function lookPaint.Ramps(modelName: string, picks: { number }): { { Color3 } }
	local data = decode(modelName)
	if not data then return {} end
	local ramps = {}
	for slot, info in data.Map.Slots do
		local swatch = ColorsCore.SWATCHES[picks[slot] or ColorsCore.ORIGINAL]
		ramps[slot] = if swatch then ColorsCore.Ramp(info.Tones, info.Key, swatch.Color) else info.Tones
	end

	return ramps
end

-- The colour a slot reads as under `picks`: its key tone.
function lookPaint.SlotColor(modelName: string, slot: number, picks: { number }): Color3
	local data = decode(modelName)
	local info = if data then data.Map.Slots[slot] else nil
	if not info then return Color3.new(1, 1, 1) end
	local swatch = ColorsCore.SWATCHES[picks[slot] or ColorsCore.ORIGINAL]

	return if swatch then swatch.Color else info.Tones[info.Key]
end

local function packed(color: Color3, alpha: number): number
	local r = math.clamp(math.round(color.R * 255), 0, 255)
	local g = math.clamp(math.round(color.G * 255), 0, 255)
	local b = math.clamp(math.round(color.B * 255), 0, 255)
	-- Little-endian: the bytes R, G, B, A in order, as WritePixelsBuffer reads them.
	return r + g * 256 + b * 65536 + alpha * 16777216
end

-- Every palette entry's colour as a packed pixel under `ramps`.
local function entryPixels(data: TDecoded, ramps: { { Color3 } }): { number }
	local result = table.create(#data.Map.Palette)
	for at, entry in data.Map.Palette do
		local ramp = ramps[entry.Slot]
		local color = if ramp then ramp[entry.Tone] or entry.Color else entry.Color
		result[at] = packed(color, entry.Alpha)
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

-- An image at `scale` holding `colors` (entryPixels) laid out as the map, nil when the client refuses one.
local function paintedImage(data: TDecoded, scale: number, colors: { number }): (EditableImage?, buffer)
	local pixels = buffer.create(data.Pixels * scale * scale * 4)
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = data.Map.Size * scale })
	end)
	if not ok or not image then
		warnOnce(`no EditableImage ({image})`)
		return nil, pixels
	end

	local entries = data.Entries
	blit(data.Width, data.Height, pixels, scale, function(at: number): number
		return colors[buffer.readu8(entries, at) + 1]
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

local function keyOf(modelName: string, picks: { number }, scale: number): string
	return `{modelName}:{table.concat(picks, ",")}@{scale}`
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

local function acquire(modelName: string, picks: { number }, data: TDecoded, scale: number): (string, TShared?)
	local key = keyOf(modelName, picks, scale)
	local entry = shared[key]
	if entry then
		entry.Users += 1
		return key, entry
	end
	local image = paintedImage(data, scale, entryPixels(data, lookPaint.Ramps(modelName, picks)))
	if not image then return key, nil end

	entry = { Image = image, Users = 1 }
	shared[key] = entry
	return key, entry
end

-- Paints the handles of a look of model `modelName` (an accessory's Handle each) in `picks`, a swatch a colour slot,
-- at `scale` (NEAR_SCALE by default, or FAR_SCALE); all ORIGINAL puts their own colours back. Returns at once: a new
-- painting is put on from a thread of its own when it is built, or dropped if the handle was asked again or has gone.
function lookPaint.Paint(parts: { BasePart }, modelName: string, picks: { number }, scale: number?)
	local data = decode(modelName)
	if not data then return end
	local drawn = scale or NEAR_SCALE
	local key = keyOf(modelName, picks, drawn)
	local isPlain = ColorsCore.IsPlain(picks)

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

		local entryKey, entry = acquire(modelName, picks, data, drawn)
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
	-- Paints the look `picks` at once, or with the paint wave rising through it (`isWaved`).
	Set: (self: TLive, picks: { number }, isWaved: boolean) -> (),
	-- When the last wave started (UiClock time), for a caller timing its own beat on it.
	WavedAt: number,
	Destroy: (self: TLive) -> (),
}

-- A painting of its own on `parts` at NEAR_SCALE (the classes screen's avatar and preview), which a pick repaints in
-- place with the paint wave. Nil for a model with no paint map, or when painting fails.
function lookPaint.Live(parts: { BasePart }, modelName: string, picks: { number }): TLive?
	local data = decode(modelName)
	if not data then return nil end
	local shown = entryPixels(data, lookPaint.Ramps(modelName, picks))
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
		local entries, heights = data.Entries, data.Heights
		local behind = front - Wave.BAND
		blit(data.Width, data.Height, pixels, NEAR_SCALE, function(at: number): number
			local entry = buffer.readu8(entries, at) + 1
			local level = buffer.readu8(heights, at)
			return if level < behind then to[entry] elseif level <= front then shine[entry] else from[entry]
		end)
		painted:WritePixelsBuffer(Vector2.zero, data.Map.Size * NEAR_SCALE, pixels)
	end

	local live = {} :: TLive
	live.WavedAt = -math.huge

	function live.Set(_self: TLive, newPicks: { number }, isWaved: boolean)
		if isGone then return end
		local ramps = lookPaint.Ramps(modelName, newPicks)
		local colors = entryPixels(data, ramps)
		if not isWaved then
			stop()
			from, to = colors, colors
			draw(math.huge)
			return
		end

		-- A wave over a wave rises from the last one's colours: what was still above its front turns at once.
		from, to = to, colors
		local wet = {}
		for slot, ramp in ramps do
			local lit = table.create(#ramp)
			for tone, color in ramp do
				lit[tone] = color:Lerp(Color3.new(1, 1, 1), Wave.SHINE)
			end
			wet[slot] = lit
		end
		shine = entryPixels(data, wet)
		startedAt = UiClock.Now()
		live.WavedAt = startedAt
		if stepper then return end
		stepper = RunService.PreRender:Connect(function()
			local progress = math.min(1, (UiClock.Now() - startedAt) / Wave.SECONDS)
			-- Out of the floor fast, easing as it reaches the top.
			local eased = 1 - (1 - progress) ^ 2.2
			draw(-1 + eased * (data.Top + Wave.BAND + 2))
			if progress >= 1 then stop() end
		end)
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
