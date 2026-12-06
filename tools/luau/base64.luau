-- Base64 over a buffer, pasted into the code tools/studio_copy.py runs in Studio (no module to require there).
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local ENC = {}
local DEC = {}
for i = 1, 64 do
	ENC[i - 1] = string.sub(ALPHABET, i, i)
	DEC[string.byte(ALPHABET, i)] = i - 1
end
local function encode(buf: buffer, from: number, count: number): string
	local out = table.create(math.ceil(count / 3) * 4)
	local n = 0
	local last = from + count
	local i = from
	while i < last do
		local a = buffer.readu8(buf, i)
		local b = if i + 1 < last then buffer.readu8(buf, i + 1) else 0
		local c = if i + 2 < last then buffer.readu8(buf, i + 2) else 0
		local v = a * 65536 + b * 256 + c
		n += 1; out[n] = ENC[bit32.extract(v, 18, 6)]
		n += 1; out[n] = ENC[bit32.extract(v, 12, 6)]
		n += 1; out[n] = if i + 1 < last then ENC[bit32.extract(v, 6, 6)] else "="
		n += 1; out[n] = if i + 2 < last then ENC[bit32.extract(v, 0, 6)] else "="
		i += 3
	end
	return table.concat(out)
end
local function decodeInto(text: string, buf: buffer, at: number): number
	local len = #text
	local i = 1
	while i <= len do
		local a = DEC[string.byte(text, i)]
		local b = DEC[string.byte(text, i + 1)]
		local c3 = string.byte(text, i + 2)
		local d3 = string.byte(text, i + 3)
		local c = DEC[c3] or 0
		local d = DEC[d3] or 0
		local v = a * 262144 + b * 4096 + c * 64 + d
		buffer.writeu8(buf, at, bit32.extract(v, 16, 8)); at += 1
		if c3 ~= 61 then buffer.writeu8(buf, at, bit32.extract(v, 8, 8)); at += 1 end
		if d3 ~= 61 then buffer.writeu8(buf, at, bit32.extract(v, 0, 8)); at += 1 end
		i += 4
	end
	return at
end
