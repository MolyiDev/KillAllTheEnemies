-- An effect kit's own colour moved to a painted glow's (the COLORS pass: the Rex crystals', the Brood neon's, the
-- Phylactery's soul fire), so a piece's trick throws its effects in the colour its glow is painted, and a painted
-- aura's families to their swatches (auraPaint). A paint is a kit's key colour and the swatch's (ColorsCore.Shift says
-- what moves); colours, sequences and paints are made once and kept.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)

export type TPair = { From: Color3, To: Color3 }

export type TPaint = {
	-- Unique to its pairs: a kit keeps its painted copies apart by it (kitLayers).
	Key: string,
	From: Color3,
	To: Color3,
	-- More families moved at once (a painted aura's: auraPaint), each keyed on its own colour as From is.
	Also: { TPair }?,
	Colors: { [number]: Color3 },
	Sequences: { [ColorSequence]: ColorSequence },
}

local fxPaint = {}

local paints: { [string]: TPaint } = {}
-- Each instance recoloured: its Color as authored. Weak: an effect's copies come and go.
local authored: { [Instance]: ColorSequence | Color3 } = setmetatable({}, { __mode = "k" }) :: any
-- Each root Apply was given and the paint it wears now ("" for none).
local applied: { [Instance]: string } = setmetatable({}, { __mode = "k" }) :: any

local function packed(color: Color3): number
	return math.round(color.R * 255) * 65536 + math.round(color.G * 255) * 256 + math.round(color.B * 255)
end

-- The paint moving `from` (a kit's key colour) to `to`; nil for no `to` (the glow's own colour: nothing moves).
function fxPaint.Of(from: Color3, to: Color3?): TPaint?
	if not to then return nil end
	local key = `{packed(from)}>{packed(to)}`
	local found = paints[key]
	if found then return found end
	found = { Key = key, From = from, To = to, Also = nil, Colors = {}, Sequences = {} }
	paints[key] = found
	return found
end

-- The paint moving each pair's `From` to its `To`, for a kit of several colour families (a colour is moved by the one
-- whose key's hue is nearest, as far as ColorsCore.Shift moves it); a pair with no `To` keeps its own. Nil when none
-- moves.
function fxPaint.OfMany(families: { { From: Color3, To: Color3? } }): TPaint?
	if #families == 1 then return fxPaint.Of(families[1].From, families[1].To) end
	-- A family left its own colour stays in, moving nothing, so it still claims its own colours.
	local all: { TPair } = table.create(#families)
	local keys = table.create(#families)
	local isMoved = false
	for index, pair in families do
		local to = pair.To or pair.From
		isMoved = isMoved or pair.To ~= nil
		all[index] = { From = pair.From, To = to }
		keys[index] = `{packed(pair.From)}>{packed(to)}`
	end
	if not isMoved then return nil end

	local key = table.concat(keys, "+")
	local found = paints[key]
	if found then return found end
	found = {
		Key = key,
		From = all[1].From,
		To = all[1].To,
		Also = table.move(all, 2, #all, 1, {}),
		Colors = {},
		Sequences = {},
	}
	paints[key] = found
	return found
end

-- `color` under `paint` (itself with none).
function fxPaint.Color(color: Color3, paint: TPaint?): Color3
	if not paint then return color end
	local key = packed(color)
	local found = paint.Colors[key]
	if found then return found end
	-- Of several families, moved only by the one whose key's hue is nearest: a colour at the edge of another's reach
	-- would take a sliver of that one's move instead of its own.
	local from, to = paint.From, paint.To
	local also = paint.Also
	if also then
		local nearest = ColorsCore.HueGap(color, from)
		for _, pair in also do
			local gap = ColorsCore.HueGap(color, pair.From)
			if gap < nearest then
				nearest, from, to = gap, pair.From, pair.To
			end
		end
	end
	found = if to == from then color else ColorsCore.Shift(color, from, to)
	paint.Colors[key] = found
	return found
end

-- `sequence` under `paint` (itself with none).
function fxPaint.Sequence(sequence: ColorSequence, paint: TPaint?): ColorSequence
	if not paint then return sequence end
	local found = paint.Sequences[sequence]
	if found then return found end
	local keys = table.create(#sequence.Keypoints)
	for index, key in sequence.Keypoints do
		keys[index] = ColorSequenceKeypoint.new(key.Time, fxPaint.Color(key.Value, paint))
	end
	found = ColorSequence.new(keys)
	paint.Sequences[sequence] = found
	return found
end

-- `item` in `paint` from its authored Color, if it is a kind that draws one.
local function paintOne(item: Instance, paint: TPaint?)
	local isColored = item:IsA("ParticleEmitter")
		or item:IsA("Beam")
		or item:IsA("Trail")
		or item:IsA("Light")
		or item:IsA("BasePart")
	if not isColored then return end
	local own = authored[item]
	if own == nil then
		own = (item :: any).Color
		authored[item] = own
	end
	(item :: any).Color = if typeof(own) == "ColorSequence"
		then fxPaint.Sequence(own, paint)
		else fxPaint.Color(own :: Color3, paint)
end

-- Recolours `root` and everything in it from their authored colours to `paint` (back to them with none). Written only
-- when the root's paint changes, so a pooled piece is given it every time it is taken.
function fxPaint.Apply(root: Instance, paint: TPaint?)
	local key = if paint then paint.Key else ""
	if (applied[root] or "") == key then return end
	applied[root] = key
	paintOne(root, paint)
	for _, item in root:GetDescendants() do
		paintOne(item, paint)
	end
end

return fxPaint
