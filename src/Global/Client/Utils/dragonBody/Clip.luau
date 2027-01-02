--!native
-- The three clips' rows, unpacked the first time one is asked for.
local Clips = require(script.Parent.Clips)
local Rest = require(script.Parent.Rest)

local FPS = 60

export type TClip = {
	Frames: number,
	-- Its last frame's time, seconds.
	Seconds: number,
	-- Where each moving channel goes in a row, its least and its step; the numbers, a frame after another.
	Into: { number },
	Least: { number },
	Step: { number },
	Data: buffer,
	Width: number,
	StillInto: { number },
	StillValue: { number },
	-- Which moving channel is the pace it carries its place at (0: none).
	Pace: number,
}

local Clip = {}

local indexOf: { [string]: number } = {}
for index, name in Rest.NAMES do
	indexOf[name] = index
end

local cache: { [string]: TClip } = {}

local function digit(code: number): number
	if code >= 97 then return code - 71 end
	if code >= 65 then return code - 65 end
	if code >= 48 then return code + 4 end
	return if code == 43 then 62 else 63
end

local function unpackBase64(text: string): buffer
	local length = #text
	local pad = if string.byte(text, length) ~= 61 then 0 elseif string.byte(text, length - 1) == 61 then 2 else 1
	local out = buffer.create(length // 4 * 3 - pad)
	local size = buffer.len(out)
	local at = 0
	for index = 1, length, 4 do
		local a, b, c, d = string.byte(text, index, index + 3)
		local bits = digit(a) * 262144 + digit(b) * 4096
		if c ~= 61 then
			bits += digit(c) * 64
		end
		if d ~= 61 then
			bits += digit(d)
		end
		buffer.writeu8(out, at, bits // 65536)
		if at + 1 < size then buffer.writeu8(out, at + 1, bits // 256 % 256) end
		if at + 2 < size then buffer.writeu8(out, at + 2, bits % 256) end
		at += 3
	end

	return out
end

function Clip.Get(name: string): TClip
	local made = cache[name]
	if made then return made end
	local source = (Clips :: any)[name]
	local into = table.create(#source.Names)
	local pace = 0
	for index, channel in source.Names do
		if channel == "Pace" then
			pace = index
			into[index] = 0
			continue
		end
		into[index] = indexOf[channel]
	end
	local stillInto, stillValue = {}, {}
	for channel, value in source.Still do
		table.insert(stillInto, indexOf[channel])
		table.insert(stillValue, value)
	end

	local clip: TClip = {
		Frames = source.Frames,
		Seconds = (source.Frames - 1) / FPS,
		Into = into,
		Least = source.Least,
		Step = source.Step,
		Data = unpackBase64(source.Data),
		Width = #into,
		StillInto = stillInto,
		StillValue = stillValue,
		Pace = pace,
	}
	cache[name] = clip
	return clip
end

local function frameAt(clip: TClip, at: number, isLoop: boolean): (number, number)
	local last = clip.Frames - 1
	local x = if isLoop then (at * FPS) % last else math.clamp(at * FPS, 0, last)
	local frame = math.min(math.floor(x), last - 1)
	return frame, x - frame
end

-- The row `at` seconds in, into `row`.
function Clip.Read(clip: TClip, at: number, isLoop: boolean, row: { number })
	local frame, share = frameAt(clip, at, isLoop)
	local data, width = clip.Data, clip.Width
	local least, step = clip.Least, clip.Step
	local first = frame * width * 2 - 2
	local second = first + width * 2
	for index, into in clip.Into do
		if into == 0 then continue end
		local a = buffer.readu16(data, first + index * 2)
		local b = buffer.readu16(data, second + index * 2)
		row[into] = least[index] + step[index] * (a + (b - a) * share)
	end
	local values = clip.StillValue
	for index, into in clip.StillInto do
		row[into] = values[index]
	end
end

-- Studs a second it carries its place at, `at` seconds in.
function Clip.PaceAt(clip: TClip, at: number): number
	local frame, share = frameAt(clip, at, false)
	local offset = (frame * clip.Width + clip.Pace - 1) * 2
	local a = buffer.readu16(clip.Data, offset)
	local b = buffer.readu16(clip.Data, offset + clip.Width * 2)
	return clip.Least[clip.Pace] + clip.Step[clip.Pace] * (a + (b - a) * share)
end

return Clip
