-- Repainting what a player wears (the COLORS pass): what a colour slot is painted (a TPaint: its own colour, any colour,
-- or a fade between two), and how a colour becomes a whole shaded ramp in place of the slot's own. A painted thing's
-- texture is drawn from its paint map (GlobalClient/Utils/paintMaps, generated with its upload), every pixel a tone of
-- one slot's ramp, so a ramp worked out here repaints it pixel for pixel and the slot's own ramp gives back exactly
-- what was uploaded.
-- No requires: lune loads it as it is to repaint a model offline (Assets/models/Equipment/paint_preview.py).
export type TSwatch = {
	-- An old save's key (a swatch Name a slot, before colours were free): Decode still reads it.
	Name: string,
	Color: Color3,
}

-- One colour slot's paint. Its colours are whole bytes (Flat, Decode and Unpack make them so): the save and the wire
-- carry 8 bits a channel.
export type TPaint = {
	-- Nil: the slot's own colour (Bottom then ignored).
	Top: Color3?,
	-- Nil: Top all over; set: a fade from Top (the top of the slot's height on the model) to Bottom.
	Bottom: Color3?,
	-- Where the fade's middle sits down the slot's height, 0 to 100.
	Middle: number,
	-- How wide the fade is, 0 to 100: 0 a hard line at Middle, 100 over the slot's whole height.
	Blend: number,
}

local ColorsCore = {}

-- The pass that unlocks every swatch (ShopCore.OFFERS, TProfile.Entitlements). A slot's own colour is free.
ColorsCore.PASS = "Colors"
-- The swatch-id API (ORIGINAL, IsValid, IsPlain, SaveName, IdOf), kept for RANDOM's Harmony, which still draws swatch
-- ids (FromSwatch turns one into a paint). A slot left in its own colour: id 0.
ColorsCore.ORIGINAL = 0

local DEFAULT_MIDDLE = 50
local DEFAULT_BLEND = 100
-- A gradient's fade as it comes: half way, over the slot's whole height (COLORS' resets go back to them).
ColorsCore.DEFAULT_MIDDLE = DEFAULT_MIDDLE
ColorsCore.DEFAULT_BLEND = DEFAULT_BLEND

-- A slot in its own colour.
ColorsCore.OWN = table.freeze({ Top = nil, Bottom = nil, Middle = DEFAULT_MIDDLE, Blend = DEFAULT_BLEND }) :: TPaint
-- The bytes one paint takes on the wire (Pack): flags, Top's r, g, b, Bottom's r, g, b, Middle, Blend.
ColorsCore.PAINT_BYTES = 9

-- The wire's swatch is its place here: append only (SHOWN is the grid's order). Bright, kid-plain names, the UI's own pink, gold, green, blue and
-- violet among them.
ColorsCore.SWATCHES = table.freeze({
	table.freeze({ Name = "Red", Color = Color3.fromRGB(232, 50, 60) }),
	table.freeze({ Name = "Crimson", Color = Color3.fromRGB(150, 22, 44) }),
	table.freeze({ Name = "Orange", Color = Color3.fromRGB(255, 122, 26) }),
	table.freeze({ Name = "Gold", Color = Color3.fromRGB(255, 193, 59) }),
	table.freeze({ Name = "Yellow", Color = Color3.fromRGB(255, 228, 92) }),
	table.freeze({ Name = "Lime", Color = Color3.fromRGB(166, 226, 46) }),
	table.freeze({ Name = "Green", Color = Color3.fromRGB(51, 217, 128) }),
	table.freeze({ Name = "Forest", Color = Color3.fromRGB(31, 122, 61) }),
	table.freeze({ Name = "Mint", Color = Color3.fromRGB(125, 242, 199) }),
	table.freeze({ Name = "Teal", Color = Color3.fromRGB(26, 166, 160) }),
	table.freeze({ Name = "Cyan", Color = Color3.fromRGB(63, 224, 240) }),
	table.freeze({ Name = "Sky", Color = Color3.fromRGB(89, 191, 255) }),
	table.freeze({ Name = "Blue", Color = Color3.fromRGB(47, 91, 234) }),
	table.freeze({ Name = "Navy", Color = Color3.fromRGB(26, 36, 102) }),
	table.freeze({ Name = "Violet", Color = Color3.fromRGB(140, 90, 255) }),
	table.freeze({ Name = "Purple", Color = Color3.fromRGB(106, 31, 176) }),
	table.freeze({ Name = "Lavender", Color = Color3.fromRGB(185, 162, 255) }),
	table.freeze({ Name = "Magenta", Color = Color3.fromRGB(224, 43, 214) }),
	table.freeze({ Name = "Pink", Color = Color3.fromRGB(255, 46, 139) }),
	table.freeze({ Name = "Rose", Color = Color3.fromRGB(255, 143, 184) }),
	table.freeze({ Name = "Peach", Color = Color3.fromRGB(255, 176, 138) }),
	table.freeze({ Name = "Brown", Color = Color3.fromRGB(122, 74, 42) }),
	table.freeze({ Name = "Tan", Color = Color3.fromRGB(200, 154, 100) }),
	table.freeze({ Name = "White", Color = Color3.fromRGB(242, 240, 245) }),
	table.freeze({ Name = "Silver", Color = Color3.fromRGB(169, 175, 191) }),
	table.freeze({ Name = "Grey", Color = Color3.fromRGB(107, 110, 122) }),
	table.freeze({ Name = "Black", Color = Color3.fromRGB(28, 27, 34) }),
	table.freeze({ Name = "Coral", Color = Color3.fromRGB(250, 100, 110) }),
	table.freeze({ Name = "Olive", Color = Color3.fromRGB(128, 140, 38) }),
	table.freeze({ Name = "Indigo", Color = Color3.fromRGB(58, 62, 170) }),
	table.freeze({ Name = "Plum", Color = Color3.fromRGB(122, 26, 94) }),
	table.freeze({ Name = "Charcoal", Color = Color3.fromRGB(58, 58, 68) }),
} :: { TSwatch })

-- How a ramp is laid round a swatch, in OKLab (a lightness step looks the same at any hue): its lightness held inside
-- these, each tone's chroma eased off away from the swatch's (more toward the light), and its hue turned toward warm in
-- the light and toward the game's violet in the shade, as the hand-painted ramps do (DEG_A_STEP degrees for a
-- lightness step of 1, at most MAX_TURN_DEG). A grey swatch gets the faint violet cast the black felt has.
local Tune = table.freeze({
	LIGHTEST = 0.97,
	DARKEST = 0.07,
	LIGHT_CHROMA_LOSS = 0.55,
	SHADE_CHROMA_LOSS = 0.3,
	WARM_HUE_DEG = 95,
	COOL_HUE_DEG = 295,
	DEG_A_STEP = 70,
	MAX_TURN_DEG = 16,
	GREY_CHROMA = 0.03,
	GREY_CAST = 0.012,
	GREY_SHADE_CAST = 0.03,
})

ColorsCore.ByName = {} :: { [string]: number }
for index, swatch in ColorsCore.SWATCHES do
	ColorsCore.ByName[swatch.Name] = index
end
table.freeze(ColorsCore.ByName)

-- The COLORS grid's order, by hue: SWATCHES only grows at its end. Every swatch exactly once.
local SHOWN_NAMES = {
	"Red",
	"Crimson",
	"Coral",
	"Orange",
	"Gold",
	"Yellow",
	"Lime",
	"Olive",
	"Green",
	"Forest",
	"Mint",
	"Teal",
	"Cyan",
	"Sky",
	"Blue",
	"Navy",
	"Indigo",
	"Violet",
	"Purple",
	"Lavender",
	"Magenta",
	"Plum",
	"Pink",
	"Rose",
	"Peach",
	"Brown",
	"Tan",
	"White",
	"Silver",
	"Grey",
	"Charcoal",
	"Black",
}
assert(#SHOWN_NAMES == #ColorsCore.SWATCHES, "ColorsCore: SHOWN_NAMES leaves a swatch out")
ColorsCore.SHOWN = table.create(#SHOWN_NAMES) :: { number }
local isShown = {}
for index, name in SHOWN_NAMES do
	local id = assert(ColorsCore.ByName[name], `ColorsCore: no swatch {name}`)
	assert(not isShown[id], `ColorsCore: {name} shown twice`)
	isShown[id] = true
	ColorsCore.SHOWN[index] = id
end
table.freeze(ColorsCore.SHOWN)

-- `color` rounded to whole bytes, as the save and the wire carry it.
local function whole(color: Color3): Color3
	return Color3.fromRGB(
		math.clamp(math.round(color.R * 255), 0, 255),
		math.clamp(math.round(color.G * 255), 0, 255),
		math.clamp(math.round(color.B * 255), 0, 255)
	)
end

-- A slot painted `color` all over.
function ColorsCore.Flat(color: Color3): TPaint
	return { Top = whole(color), Bottom = nil, Middle = DEFAULT_MIDDLE, Blend = DEFAULT_BLEND }
end

-- Swatch `id` as a paint (Harmony's picks): OWN for ORIGINAL or an id the list does not have.
function ColorsCore.FromSwatch(id: number): TPaint
	local swatch = ColorsCore.SWATCHES[id]
	return if swatch then ColorsCore.Flat(swatch.Color) else ColorsCore.OWN
end

-- Whether `paint` leaves its slot its own colour.
function ColorsCore.IsOwn(paint: TPaint): boolean
	return paint.Top == nil
end

-- Whether `paints` leave every slot its own colour: free without the pass, and drawn as the look is.
function ColorsCore.IsAllOwn(paints: { TPaint }): boolean
	for _, paint in paints do
		if paint.Top ~= nil then return false end
	end

	return true
end

-- Whether two colours save the same (in whole bytes, as Encode and Pack write them).
function ColorsCore.SameColor(one: Color3, other: Color3): boolean
	return math.round(one.R * 255) == math.round(other.R * 255)
		and math.round(one.G * 255) == math.round(other.G * 255)
		and math.round(one.B * 255) == math.round(other.B * 255)
end

-- Whether two paints draw the same (and save the same: a flat paint's Middle and Blend are not part of it).
function ColorsCore.SamePaint(one: TPaint, other: TPaint): boolean
	local top, otherTop = one.Top, other.Top
	if not top or not otherTop then return top == nil and otherTop == nil end
	if not ColorsCore.SameColor(top, otherTop) then return false end
	local bottom, otherBottom = one.Bottom, other.Bottom
	if not bottom or not otherBottom then return bottom == nil and otherBottom == nil end

	return ColorsCore.SameColor(bottom, otherBottom) and one.Middle == other.Middle and one.Blend == other.Blend
end

-- Whether two lists of paints draw the same, slot by slot (a missing slot is its own colour).
function ColorsCore.SamePaints(one: { TPaint }, other: { TPaint }): boolean
	for slot = 1, math.max(#one, #other) do
		if not ColorsCore.SamePaint(one[slot] or ColorsCore.OWN, other[slot] or ColorsCore.OWN) then return false end
	end

	return true
end

local function isPercent(value: any): boolean
	return type(value) == "number" and value >= 0 and value <= 100 and math.floor(value) == value
end

-- Whether `paint` is one the save and the wire can carry: Middle and Blend whole numbers from 0 to 100, its colours
-- Color3s.
function ColorsCore.IsValidPaint(paint: TPaint): boolean
	if type(paint) ~= "table" then return false end
	if paint.Top ~= nil and typeof(paint.Top) ~= "Color3" then return false end
	if paint.Bottom ~= nil and typeof(paint.Bottom) ~= "Color3" then return false end

	return isPercent(paint.Middle) and isPercent(paint.Blend)
end

local function hexOf(color: Color3): string
	return string.format(
		"%02X%02X%02X",
		math.clamp(math.round(color.R * 255), 0, 255),
		math.clamp(math.round(color.G * 255), 0, 255),
		math.clamp(math.round(color.B * 255), 0, 255)
	)
end

-- What `paint` is saved as (TEquipmentSave.Colors): "" for its own colour, "RRGGBB" flat, "RRGGBB>RRGGBB/MM/BB" a fade
-- (Top>Bottom/Middle/Blend, Middle and Blend in decimal).
function ColorsCore.Encode(paint: TPaint): string
	local top = paint.Top
	if not top then return "" end
	local bottom = paint.Bottom
	if not bottom then return hexOf(top) end

	return `{hexOf(top)}>{hexOf(bottom)}/{paint.Middle}/{paint.Blend}`
end

local function colorOfHex(hex: string): Color3?
	if not string.match(hex, "^%x%x%x%x%x%x$") then return nil end
	return Color3.fromRGB(
		tonumber(string.sub(hex, 1, 2), 16) :: number,
		tonumber(string.sub(hex, 3, 4), 16) :: number,
		tonumber(string.sub(hex, 5, 6), 16) :: number
	)
end

-- A saved paint (Encode's), OWN for nil, "" or anything it cannot read. An old save's swatch Name reads as that
-- swatch's colour, flat.
function ColorsCore.Decode(code: string?): TPaint
	if type(code) ~= "string" or code == "" then return ColorsCore.OWN end
	local swatch = ColorsCore.ByName[code]
	if swatch then return ColorsCore.Flat(ColorsCore.SWATCHES[swatch].Color) end

	local flat = colorOfHex(code)
	if flat then return ColorsCore.Flat(flat) end
	local topHex, bottomHex, middle, blend = string.match(code, "^(%x+)>(%x+)/(%d+)/(%d+)$")
	if not topHex then return ColorsCore.OWN end
	local top, bottom = colorOfHex(topHex), colorOfHex(bottomHex :: string)
	if not top or not bottom then return ColorsCore.OWN end

	return {
		Top = top,
		Bottom = bottom,
		Middle = math.clamp(tonumber(middle) :: number, 0, 100),
		Blend = math.clamp(tonumber(blend) :: number, 0, 100),
	}
end

-- Appends each of `paints` to `into` as PAINT_BYTES bytes: flags (1 has Top, 2 has Bottom), Top's r, g, b, Bottom's
-- r, g, b, Middle, Blend.
function ColorsCore.Pack(paints: { TPaint }, into: { number })
	local count = #into
	for _, paint in paints do
		local top = paint.Top
		local bottom = if top then paint.Bottom else nil
		into[count + 1] = (if top then 1 else 0) + (if bottom then 2 else 0)
		local topColor = top or Color3.new(0, 0, 0)
		into[count + 2] = math.clamp(math.round(topColor.R * 255), 0, 255)
		into[count + 3] = math.clamp(math.round(topColor.G * 255), 0, 255)
		into[count + 4] = math.clamp(math.round(topColor.B * 255), 0, 255)
		local bottomColor = bottom or Color3.new(0, 0, 0)
		into[count + 5] = math.clamp(math.round(bottomColor.R * 255), 0, 255)
		into[count + 6] = math.clamp(math.round(bottomColor.G * 255), 0, 255)
		into[count + 7] = math.clamp(math.round(bottomColor.B * 255), 0, 255)
		into[count + 8] = math.clamp(math.round(paint.Middle), 0, 100)
		into[count + 9] = math.clamp(math.round(paint.Blend), 0, 100)
		count += ColorsCore.PAINT_BYTES
	end
end

-- A byte of `bytes`, nil when it is missing or not one.
local function byteAt(bytes: { number }, at: number): number?
	local value = bytes[at]
	if type(value) ~= "number" or value ~= value then return nil end
	return math.clamp(math.floor(value), 0, 255)
end

-- `count` paints read from `bytes` (Pack's) from index `at`, and the index after them. A slot whose bytes are missing
-- is its own colour; Middle and Blend are held to 0-100.
function ColorsCore.Unpack(bytes: { number }, at: number, count: number): ({ TPaint }, number)
	local paints = table.create(count)
	for slot = 1, count do
		local start = at + (slot - 1) * ColorsCore.PAINT_BYTES
		local values = table.create(ColorsCore.PAINT_BYTES)
		local isWhole = true
		for offset = 0, ColorsCore.PAINT_BYTES - 1 do
			local value = byteAt(bytes, start + offset)
			if not value then
				isWhole = false
				break
			end
			values[offset + 1] = value
		end
		local flags = values[1]
		if not isWhole or flags % 2 == 0 then
			paints[slot] = ColorsCore.OWN
			continue
		end
		local hasBottom = flags // 2 % 2 == 1
		paints[slot] = {
			Top = Color3.fromRGB(values[2], values[3], values[4]),
			Bottom = if hasBottom then Color3.fromRGB(values[5], values[6], values[7]) else nil,
			Middle = math.min(values[8], 100),
			Blend = math.min(values[9], 100),
		}
	end

	return paints, at + count * ColorsCore.PAINT_BYTES
end

-- A short key for `paints` (a painting's cache key): their saves joined.
function ColorsCore.KeyOf(paints: { TPaint }): string
	local codes = table.create(#paints)
	for slot, paint in paints do
		codes[slot] = ColorsCore.Encode(paint)
	end

	return table.concat(codes, ",")
end

-- How far toward Bottom a texel of a slot painted `paint` is drawn (0 to 1), `share` of the way down the slot's height
-- (0 its top, 1 its bottom): half way at Middle, the fade running Blend's share of the way from Middle to each end
-- and eased at both ends. 0 for a flat paint.
function ColorsCore.FadeAt(paint: TPaint, share: number): number
	if not paint.Top or not paint.Bottom then return 0 end
	local middle = math.clamp(paint.Middle, 0, 100) / 100
	local blend = math.clamp(paint.Blend, 0, 100) / 100
	if blend <= 0 then return if share < middle then 0 else 1 end

	local t
	if share < middle then
		local span = blend * middle
		t = 0.5 * math.clamp((share - (middle - span)) / span, 0, 1)
	else
		local span = blend * (1 - middle)
		t = if span <= 0 then 1 else 0.5 + 0.5 * math.clamp((share - middle) / span, 0, 1)
	end

	return t * t * (3 - 2 * t)
end

-- Whether `id` is a swatch the wire may carry (ORIGINAL or one of SWATCHES).
function ColorsCore.IsValid(id: number): boolean
	return id == ColorsCore.ORIGINAL or ColorsCore.SWATCHES[id] ~= nil
end

-- Whether `picks` (a swatch id a colour slot) leave every slot its own colour: free, and drawn as the look is.
function ColorsCore.IsPlain(picks: { number }): boolean
	for _, swatch in picks do
		if swatch ~= ColorsCore.ORIGINAL then return false end
	end

	return true
end

-- What a slot's pick is written as in the profile: the swatch's Name, "" for its own colour.
function ColorsCore.SaveName(id: number): string
	local swatch = ColorsCore.SWATCHES[id]
	return if swatch then swatch.Name else ""
end

-- The wire's id of a saved pick: ORIGINAL for "" or a name the list no longer has.
function ColorsCore.IdOf(name: string?): number
	return if name then ColorsCore.ByName[name] or ColorsCore.ORIGINAL else ColorsCore.ORIGINAL
end

local function toLinear(c: number): number
	return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
end

local function toGamma(c: number): number
	return if c <= 0.0031308 then 12.92 * c else 1.055 * c ^ (1 / 2.4) - 0.055
end

local function cbrt(x: number): number
	return if x < 0 then -((-x) ^ (1 / 3)) else x ^ (1 / 3)
end

local function toLab(color: Color3): (number, number, number)
	local r, g, b = toLinear(color.R), toLinear(color.G), toLinear(color.B)
	local l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
	local m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
	local s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)

	return 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s
end

-- Linear RGB of an OKLab colour, which may be outside 0-1.
local function fromLab(lightness: number, a: number, b: number): (number, number, number)
	local l = (lightness + 0.3963377774 * a + 0.2158037573 * b) ^ 3
	local m = (lightness - 0.1055613458 * a - 0.0638541728 * b) ^ 3
	local s = (lightness - 0.0894841775 * a - 1.291485548 * b) ^ 3

	return 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
		-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
		-0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s
end

local function isInside(r: number, g: number, b: number): boolean
	return r >= -1e-4 and r <= 1.0001 and g >= -1e-4 and g <= 1.0001 and b >= -1e-4 and b <= 1.0001
end

-- The colour of lightness, chroma and hue (radians), its chroma cut back until it is a colour a screen can show.
local function fromLch(lightness: number, chroma: number, hue: number): Color3
	local cosine, sine = math.cos(hue), math.sin(hue)
	local r, g, b = fromLab(lightness, chroma * cosine, chroma * sine)
	if not isInside(r, g, b) then
		local low, high = 0, chroma
		for _ = 1, 16 do
			local middle = (low + high) / 2
			r, g, b = fromLab(lightness, middle * cosine, middle * sine)
			if isInside(r, g, b) then
				low = middle
			else
				high = middle
			end
		end
		r, g, b = fromLab(lightness, low * cosine, low * sine)
	end

	return Color3.new(toGamma(math.clamp(r, 0, 1)), toGamma(math.clamp(g, 0, 1)), toGamma(math.clamp(b, 0, 1)))
end

-- `from` turned toward `to` (radians) by at most `by`, the short way round.
local function turnToward(from: number, to: number, by: number): number
	local difference = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(difference, -by, by)
end

-- A slot's ramp (`tones`, lightest first) laid round `color`: its `key` tone (the one most of the thing is painted)
-- becomes `color` itself, and every other tone keeps its lightness step from the key, squeezed only where it would
-- pass LIGHTEST or DARKEST, so the thing keeps its shading in any colour.
function ColorsCore.Ramp(tones: { Color3 }, key: number, color: Color3): { Color3 }
	local keyLightness = toLab(tones[key])
	local lightness, a, b = toLab(color)
	local chroma = math.sqrt(a * a + b * b)
	local hue = math.atan2(b, a)
	local isGrey = chroma < Tune.GREY_CHROMA
	if isGrey then
		hue = math.rad(Tune.COOL_HUE_DEG)
		chroma = math.max(chroma, Tune.GREY_CAST)
	end

	local lightest, darkest = keyLightness, keyLightness
	for _, tone in tones do
		local toneLightness = toLab(tone)
		lightest = math.max(lightest, toneLightness)
		darkest = math.min(darkest, toneLightness)
	end
	local squeeze = 1
	if lightest > keyLightness then
		squeeze = math.min(squeeze, math.max(0, Tune.LIGHTEST - lightness) / (lightest - keyLightness))
	end
	if darkest < keyLightness then
		squeeze = math.min(squeeze, math.max(0, lightness - Tune.DARKEST) / (keyLightness - darkest))
	end

	local ramp = table.create(#tones)
	for index, tone in tones do
		if index == key then
			ramp[index] = color
			continue
		end
		local step = (toLab(tone) - keyLightness) * squeeze
		local toneLightness = lightness + step
		local toneChroma, toneHue
		if step > 0 then
			local share = step / math.max(1e-3, 1 - lightness)
			toneChroma = chroma * (1 - Tune.LIGHT_CHROMA_LOSS * math.min(1, share))
			toneHue = turnToward(
				hue,
				math.rad(Tune.WARM_HUE_DEG),
				math.rad(math.min(Tune.MAX_TURN_DEG, Tune.DEG_A_STEP * step))
			)
		else
			local share = -step / math.max(1e-3, lightness)
			toneChroma = if isGrey
				then chroma + Tune.GREY_SHADE_CAST * math.min(1, share)
				else chroma * (1 - Tune.SHADE_CHROMA_LOSS * math.min(1, share))
			toneHue = turnToward(
				hue,
				math.rad(Tune.COOL_HUE_DEG),
				math.rad(math.min(Tune.MAX_TURN_DEG, -Tune.DEG_A_STEP * step))
			)
		end
		ramp[index] = fromLch(toneLightness, toneChroma, toneHue)
	end

	return ramp
end

-- A slot's ramps under `paint`: Top's (Ramp) and, for a fade, Bottom's; its own `tones` and nil for its own colour.
function ColorsCore.Ramps(tones: { Color3 }, key: number, paint: TPaint): ({ Color3 }, { Color3 }?)
	local top = paint.Top
	if not top then return tones, nil end
	local bottom = paint.Bottom

	return ColorsCore.Ramp(tones, key, top), if bottom then ColorsCore.Ramp(tones, key, bottom) else nil
end

-- `one` mixed toward `other` by `t` (0 to 1) in OKLab, where a step looks the same at any hue.
function ColorsCore.MixLab(one: Color3, other: Color3, t: number): Color3
	if t <= 0 then return one end
	if t >= 1 then return other end
	local lightness, a, b = toLab(one)
	local otherLightness, otherA, otherB = toLab(other)
	local r, g, bl = fromLab(lightness + (otherLightness - lightness) * t, a + (otherA - a) * t, b + (otherB - b) * t)

	return Color3.new(toGamma(math.clamp(r, 0, 1)), toGamma(math.clamp(g, 0, 1)), toGamma(math.clamp(bl, 0, 1)))
end

-- How an effect authored in one colour family (a boss kit's toxic green, its neon red, the soul's blue) is moved to a
-- painted glow's (Shift), in OKLab: a colour within NEAR_DEG of the family's hue moves whole, fading out by FAR_DEG,
-- and only if it is bright (past LIGHT, a white-hot tint) or clearly coloured (past CHROMA): the dust, bone, hot sparks'
-- yellow heads and a lid's dull iron puff are their own colours. Measured on the three kits' templates (2026-12-07):
-- every glow, shade and tinted white of the family sits within 12 degrees, bone and dust 55 or more, the iron puff 24
-- off at 0.05 chroma.
local Shifted = table.freeze({
	NEAR_DEG = 15,
	FAR_DEG = 30,
	CHROMA_FROM = 0.05,
	CHROMA_TO = 0.08,
	LIGHT_FROM = 0.8,
	LIGHT_TO = 0.86,
})

-- `color`, part of an effect authored round `from` (the kit's key: its glow's own colour), moved to `to`'s family: its
-- hue turned as far as `from`'s is from `to`'s, its chroma scaled by theirs (a grey `to` leaves it grey), and its
-- lightness laid round `to`'s as the key's was round `from`'s: `from` itself becomes `to`, a lighter tone keeps its
-- share of the way to white (a white-hot core stays white) and a darker one its share of the way to black.
function ColorsCore.Shift(color: Color3, from: Color3, to: Color3): Color3
	local lightness, a, b = toLab(color)
	local chroma = math.sqrt(a * a + b * b)
	local hue = math.atan2(b, a)
	local fromLightness, fromA, fromB = toLab(from)
	local fromChroma = math.sqrt(fromA * fromA + fromB * fromB)
	local fromHue = math.atan2(fromB, fromA)
	local gap = math.abs(math.deg((hue - fromHue + math.pi) % (2 * math.pi) - math.pi))
	local near = math.clamp((Shifted.FAR_DEG - gap) / (Shifted.FAR_DEG - Shifted.NEAR_DEG), 0, 1)
	local colored = math.clamp((chroma - Shifted.CHROMA_FROM) / (Shifted.CHROMA_TO - Shifted.CHROMA_FROM), 0, 1)
	local bright = math.clamp((lightness - Shifted.LIGHT_FROM) / (Shifted.LIGHT_TO - Shifted.LIGHT_FROM), 0, 1)
	local share = near * math.max(colored, bright)
	if share <= 0 or fromChroma < 1e-3 then return color end

	local toLightness, toA, toB = toLab(to)
	local toChroma = math.sqrt(toA * toA + toB * toB)
	local toHue = math.atan2(toB, toA)
	local laid = if lightness >= fromLightness
		then toLightness + (lightness - fromLightness) / math.max(1 - fromLightness, 1e-3) * (1 - toLightness)
		else lightness * toLightness / math.max(fromLightness, 1e-3)
	local moved = fromLch(laid, chroma * toChroma / fromChroma, toHue + (hue - fromHue))
	if share >= 1 then return moved end
	local movedLightness, movedA, movedB = toLab(moved)
	local r, g, bl =
		fromLab(lightness + (movedLightness - lightness) * share, a + (movedA - a) * share, b + (movedB - b) * share)
	return Color3.new(toGamma(math.clamp(r, 0, 1)), toGamma(math.clamp(g, 0, 1)), toGamma(math.clamp(bl, 0, 1)))
end

-- How far apart two colours' hues are in OKLab, in degrees (0 to 180): which of a kit's families a colour is
-- (fxPaint's several at once).
function ColorsCore.HueGap(one: Color3, other: Color3): number
	local _, oneA, oneB = toLab(one)
	local _, otherA, otherB = toLab(other)
	local gap = math.abs(math.atan2(oneB, oneA) - math.atan2(otherB, otherA))
	return math.deg(math.min(gap, 2 * math.pi - gap))
end

-- What makes a set of swatches go together (Harmony), in OKLab: a swatch under GREY_CHROMA is a neutral and one under
-- SOFT_CHROMA an earth tone (brown, tan), which goes with a colour only beside it on the wheel; an accent sits across
-- the wheel from the main colour (COMPLEMENT, give or take SPREAD), a third of the way round, or beside it (ANALOGOUS_MIN
-- to ANALOGOUS_MAX) and at least STEP lighter or darker; two picks are told apart from DISTINCT apart; a trim is a metal
-- or a neutral this often, standing at least STEP off the colours before it, else a colour beside one of them.
local Harmony = table.freeze({
	GREY_CHROMA = 0.045,
	SOFT_CHROMA = 0.1,
	COMPLEMENT_DEG = 180,
	TRIAD_DEG = 120,
	SPREAD_DEG = 35,
	ANALOGOUS_MIN_DEG = 25,
	ANALOGOUS_MAX_DEG = 60,
	STEP = 0.12,
	DISTINCT = 0.12,
	TRIM_METAL = 0.65,
	-- A neutral main colour (a black or a white hat) comes up this much less often than a colour.
	NEUTRAL_MAIN_WEIGHT = 0.5,
	METALS = { "Gold", "Silver", "White", "Black" },
})

type TTone = { Lightness: number, A: number, B: number, HueDeg: number, IsNeutral: boolean, IsSoft: boolean }

local tones: { TTone } = {}
for index, swatch in ColorsCore.SWATCHES do
	local lightness, a, b = toLab(swatch.Color)
	local chroma = math.sqrt(a * a + b * b)
	tones[index] = {
		Lightness = lightness,
		A = a,
		B = b,
		HueDeg = math.deg(math.atan2(b, a)) % 360,
		IsNeutral = chroma < Harmony.GREY_CHROMA,
		IsSoft = chroma < Harmony.SOFT_CHROMA,
	}
end

local function hueGap(one: TTone, other: TTone): number
	local gap = math.abs(one.HueDeg - other.HueDeg) % 360
	return if gap > 180 then 360 - gap else gap
end

local function step(one: TTone, other: TTone): number
	return math.abs(one.Lightness - other.Lightness)
end

local function isBeside(one: TTone, other: TTone): boolean
	local gap = hueGap(one, other)
	return gap >= Harmony.ANALOGOUS_MIN_DEG and gap <= Harmony.ANALOGOUS_MAX_DEG and step(one, other) >= Harmony.STEP
end

-- Whether swatch `id` reads apart from every one of `picks` so far.
local function isDistinct(id: number, picks: { number }): boolean
	local tone = tones[id]
	for _, other in picks do
		local otherTone = tones[other]
		local l, a, b = tone.Lightness - otherTone.Lightness, tone.A - otherTone.A, tone.B - otherTone.B
		if math.sqrt(l * l + a * a + b * b) < Harmony.DISTINCT then return false end
	end

	return true
end

-- Whether `id` goes with `main` as its accent: across the wheel, a third round, or beside it a step lighter or darker;
-- with a neutral on either side, any colour a step apart in lightness; an earth tone only beside a colour.
local function isAccentOf(id: number, main: number): boolean
	local tone, base = tones[id], tones[main]
	if tone.IsNeutral or base.IsNeutral then
		return not (tone.IsNeutral and base.IsNeutral) and step(tone, base) >= Harmony.STEP
	end
	if tone.IsSoft or base.IsSoft then return isBeside(tone, base) end
	local gap = hueGap(tone, base)
	if math.abs(gap - Harmony.COMPLEMENT_DEG) <= Harmony.SPREAD_DEG then return true end
	if math.abs(gap - Harmony.TRIAD_DEG) <= Harmony.SPREAD_DEG / 2 then return true end
	return isBeside(tone, base)
end

-- Whether `id` can trim `picks`: a metal or neutral standing off each of them, or a colour that goes with the main one
-- and sits beside one of them.
local function isTrimOf(id: number, picks: { number }, isMetal: boolean): boolean
	if not isDistinct(id, picks) then return false end
	local tone = tones[id]
	if isMetal then
		for _, other in picks do
			if step(tone, tones[other]) < Harmony.STEP then return false end
		end
		return true
	end
	-- An earth tone trims only an earth-toned main colour.
	if tone.IsSoft and not tones[picks[1]].IsSoft then return false end
	if not isAccentOf(id, picks[1]) then return false end
	for _, other in picks do
		if isBeside(tone, tones[other]) then return true end
	end

	return false
end

local function pickFrom(candidates: { number }, random: Random): number?
	if #candidates == 0 then return nil end
	return candidates[random:NextInteger(1, #candidates)]
end

-- `count` swatches that go together, drawn from `random`: a main colour (a neutral now and then), an accent that goes
-- with it, then trims, often a metal or a neutral standing off the colours before it, otherwise a colour beside one of
-- them. The first slot is the thing's main colour, so a look's slots are listed main first (TCosmetic.Colors).
function ColorsCore.Harmony(count: number, random: Random): { number }
	local picks = table.create(count)
	if count <= 0 then return picks end

	local total = 0
	for _, tone in tones do
		total += if tone.IsNeutral then Harmony.NEUTRAL_MAIN_WEIGHT else 1
	end
	local roll = random:NextNumber() * total
	local main = #tones
	for index, tone in tones do
		roll -= if tone.IsNeutral then Harmony.NEUTRAL_MAIN_WEIGHT else 1
		if roll <= 0 then
			main = index
			break
		end
	end
	picks[1] = main

	for slot = 2, count do
		local candidates = {}
		if slot == 2 then
			for id in tones do
				if isAccentOf(id, main) and isDistinct(id, picks) then table.insert(candidates, id) end
			end
		else
			local isMetal = random:NextNumber() < Harmony.TRIM_METAL
			if isMetal then
				for _, name in Harmony.METALS do
					local id = ColorsCore.ByName[name]
					if isTrimOf(id, picks, true) then table.insert(candidates, id) end
				end
			end
			if #candidates == 0 then
				for id in tones do
					if isTrimOf(id, picks, false) then table.insert(candidates, id) end
				end
			end
			if #candidates == 0 then
				for _, name in Harmony.METALS do
					local id = ColorsCore.ByName[name]
					if isTrimOf(id, picks, true) then table.insert(candidates, id) end
				end
			end
		end
		if #candidates == 0 then
			for id in tones do
				if isDistinct(id, picks) then table.insert(candidates, id) end
			end
		end
		picks[slot] = pickFrom(candidates, random) or random:NextInteger(1, #tones)
	end

	return picks
end

return table.freeze(ColorsCore)
