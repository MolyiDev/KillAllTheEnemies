--!native
-- lookPaint's pixel loops: a texture's texels written into an RGBA8 buffer as blocks of `scale` x `scale`, texel rows
-- `from` to `to` (from 0) at a time, so a painting can be spread over frames. Only buffers and numbers in here: native
-- code makes them faster (Roblox compiles it on Android clients too) and engine calls slower.
local paintPixels = {}

-- The row of blocks at `rowStart` copied down to the blocks' full height.
local function copyDown(pixels: buffer, rowStart: number, rowBytes: number, scale: number)
	for copy = 1, scale - 1 do
		buffer.copy(pixels, rowStart + copy * rowBytes, pixels, rowStart, rowBytes)
	end
end

-- `colors` (packed pixels) as a buffer, four bytes each: what Cells reads, and cheap to send to a worker.
function paintPixels.Pack(colors: { number }): buffer
	local result = buffer.create(#colors * 4)
	for index, color in colors do
		buffer.writeu32(result, (index - 1) * 4, color)
	end

	return result
end

-- Each texel's colour looked up in `colors` (Pack) by its cell (`cells`, two bytes a texel, counted from 1).
function paintPixels.Cells(
	cells: buffer,
	colors: buffer,
	width: number,
	from: number,
	to: number,
	pixels: buffer,
	scale: number
)
	local rowBytes = width * scale * 4
	for y = from, to do
		local rowStart = y * scale * rowBytes
		local at = rowStart
		for texel = y * width, (y + 1) * width - 1 do
			local color = buffer.readu32(colors, (buffer.readu16(cells, texel * 2) - 1) * 4)
			for _ = 1, scale do
				buffer.writeu32(pixels, at, color)
				at += 4
			end
		end
		copyDown(pixels, rowStart, rowBytes, scale)
	end
end

-- A paint map's Seams (four letters each: texel * 4 + side, in the texels' order) read as Seams takes them, eight bytes each: the texel
-- (four), the cell of the face its side touches (two) and the side (one: 0 left, 1 right, 2 up, 3 down). `index`: ReadRow's.
function paintPixels.ReadSeams(text: string, index: buffer, cells: buffer, width: number): buffer
	local seams = buffer.create(#text * 2)
	for at = 0, #text - 1, 4 do
		local code = 0
		for letter = 1, 4 do
			code = code * 64 + buffer.readu8(index, string.byte(text, at + letter))
		end
		local side = code % 4
		local texel = code // 4
		local past = if side == 0 then -1 elseif side == 1 then 1 elseif side == 2 then -width else width
		buffer.writeu32(seams, at * 2, texel)
		buffer.writeu16(seams, at * 2 + 4, buffer.readu16(cells, (texel + past) * 2))
		buffer.writeu8(seams, at * 2 + 6, side)
	end

	return seams
end

-- The `seams` of the `count` texels from `first`, counted from it, for a band painted on its own; nil with none there.
function paintPixels.SeamsIn(seams: buffer, first: number, count: number): buffer?
	local from, past = 0, buffer.len(seams)
	while from < past and buffer.readu32(seams, from) < first do
		from += 8
	end
	while past > from and buffer.readu32(seams, past - 8) >= first + count do
		past -= 8
	end
	if from == past then return nil end

	local band = buffer.create(past - from)
	buffer.copy(band, 0, seams, from, past - from)
	for at = 0, past - from - 1, 8 do
		buffer.writeu32(band, at, buffer.readu32(band, at) - first)
	end

	return band
end

-- One side of a texel, a pixel deep, in the colour of the face it touches, for each of `seams`: over Cells, at a `scale` of 2 or more.
-- A texel two faces share would show one's colour along the other's edge, the painting being sampled smoothly.
function paintPixels.Seams(seams: buffer, colors: buffer, width: number, pixels: buffer, scale: number)
	local rowBytes = width * scale * 4
	for at = 0, buffer.len(seams) - 1, 8 do
		local texel = buffer.readu32(seams, at)
		local color = buffer.readu32(colors, (buffer.readu16(seams, at + 4) - 1) * 4)
		local side = buffer.readu8(seams, at + 6)
		local x = texel % width
		local start = (texel - x) / width * scale * rowBytes + x * scale * 4
		if side == 1 then
			start += (scale - 1) * 4
		elseif side == 3 then
			start += (scale - 1) * rowBytes
		end
		local step = if side < 2 then rowBytes else 4
		for pixel = 0, scale - 1 do
			buffer.writeu32(pixels, start + pixel * step, color)
		end
	end
end

-- Texels that are colours already (`texels`, RGBA8), only made bigger.
function paintPixels.Enlarge(texels: buffer, width: number, from: number, to: number, pixels: buffer, scale: number)
	local rowBytes = width * scale * 4
	for y = from, to do
		local rowStart = y * scale * rowBytes
		local at = rowStart
		for texel = y * width, (y + 1) * width - 1 do
			local color = buffer.readu32(texels, texel * 4)
			for _ = 1, scale do
				buffer.writeu32(pixels, at, color)
				at += 4
			end
		end
		copyDown(pixels, rowStart, rowBytes, scale)
	end
end

-- One row of a paint map read into `cells` (Cells), from its two strings: `index` gives each letter's number (a byte a
-- letter), `slots` each palette entry's colour slot, from its first (0 for none), and `lows` and `highs` (a byte a slot)
-- take each slot's lowest and highest level. Returns the row's highest level.
function paintPixels.ReadRow(
	row: string,
	levelRow: string,
	index: buffer,
	slots: buffer,
	levels: number,
	cells: buffer,
	start: number,
	lows: buffer,
	highs: buffer
): number
	local top = 0
	for x = 1, #row do
		local entry = buffer.readu8(index, string.byte(row, x))
		local level = math.min(buffer.readu8(index, string.byte(levelRow, x)), levels - 1)
		buffer.writeu16(cells, (start + x - 1) * 2, entry * levels + level + 1)
		if level > top then top = level end
		local slot = buffer.readu8(slots, entry)
		if slot > 0 then
			if level < buffer.readu8(lows, slot) then buffer.writeu8(lows, slot, level) end
			if level > buffer.readu8(highs, slot) then buffer.writeu8(highs, slot, level) end
		end
	end

	return top
end

-- `count` texels in the order of their level (four bytes each), and where each level's begin in it (four bytes a level
-- and one past the last).
function paintPixels.ByLevel(cells: buffer, count: number, levels: number): (buffer, buffer)
	local starts = buffer.create((levels + 1) * 4)
	for texel = 0, count - 1 do
		local after = ((buffer.readu16(cells, texel * 2) - 1) % levels + 1) * 4
		buffer.writeu32(starts, after, buffer.readu32(starts, after) + 1)
	end
	for level = 1, levels do
		buffer.writeu32(starts, level * 4, buffer.readu32(starts, level * 4) + buffer.readu32(starts, (level - 1) * 4))
	end

	local order = buffer.create(count * 4)
	local at = buffer.create(levels * 4)
	buffer.copy(at, 0, starts, 0, levels * 4)
	for texel = 0, count - 1 do
		local level = (buffer.readu16(cells, texel * 2) - 1) % levels
		local place = buffer.readu32(at, level * 4)
		buffer.writeu32(order, place * 4, texel)
		buffer.writeu32(at, level * 4, place + 1)
	end

	return order, starts
end

-- Cells for the texels from `first` to `last` (from 0) of `order` alone.
function paintPixels.Some(
	order: buffer,
	first: number,
	last: number,
	cells: buffer,
	colors: buffer,
	width: number,
	pixels: buffer,
	scale: number
)
	local rowBytes = width * scale * 4
	for place = first, last do
		local texel = buffer.readu32(order, place * 4)
		local color = buffer.readu32(colors, (buffer.readu16(cells, texel * 2) - 1) * 4)
		local x = texel % width
		local at = (texel - x) / width * scale * rowBytes + x * scale * 4
		for _ = 1, scale do
			for step = 0, scale - 1 do
				buffer.writeu32(pixels, at + step * 4, color)
			end
			at += rowBytes
		end
	end
end

return paintPixels
