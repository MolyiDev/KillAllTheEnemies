-- An effect kit's own colour moved to a painted glow's (the COLORS pass: the Rex crystals', the Brood neon's, the
-- Phylactery's soul fire), so a piece's trick throws its effects in the colour its glow is painted, and a painted
-- aura's families to their colours (auraPaint). A paint is a kit's key colour and the picked one (ColorsCore.Shift says
-- what moves), and for a family painted as a fade a second (To2) its sequences run to over their time (a particle's
-- life); colours, sequences and paints are made once and kept.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)

export type TPair = { From: Color3, To: Color3, To2: Color3? }

export type TPaint = {
	-- Unique to its pairs: a kit keeps its painted copies apart by it (kitLayers).
	Key: string,
	From: Color3,
	To: Color3,
	-- A fade: what From's family runs to along a sequence's time, from To at 0 to To2 at 1. A single colour stays To.
	To2: Color3?,
	-- More families moved at once (a painted aura's: auraPaint), each keyed on its own colour as From is.
	Also: { TPair }?,
	-- A paint that moves a colour by its own rule instead (Tinted), given the time in its sequence.
	Tint: ((color: Color3, time: number) -> Color3)?,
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

local function keyOf(from: Color3, to: Color3, to2: Color3?): string
	return if to2 then `{packed(from)}>{packed(to)}~{packed(to2)}` else `{packed(from)}>{packed(to)}`
end

-- The paint moving `from` (a kit's key colour) to `to`, fading to `to2` along a sequence's time if given; nil for no
-- `to` (the glow's own colour: nothing moves).
function fxPaint.Of(from: Color3, to: Color3?, to2: Color3?): TPaint?
	if not to then return nil end
	local key = keyOf(from, to, to2)
	local found = paints[key]
	if found then return found end
	found = { Key = key, From = from, To = to, To2 = to2, Also = nil, Colors = {}, Sequences = {} }
	paints[key] = found
	return found
end

-- A paint of its caller's own rule: `tint` answers what a colour is at `time` of a sequence (0 for a single colour). `key`
-- names it, and keeps its copies apart.
function fxPaint.Tinted(key: string, tint: (color: Color3, time: number) -> Color3): TPaint
	local found = paints[key]
	if found then return found end
	found = { Key = key, From = Color3.new(), To = Color3.new(), Tint = tint, Colors = {}, Sequences = {} }
	paints[key] = found
	return found
end

-- The paint moving each pair's `From` to its `To`, for a kit of several colour families (a colour is moved by the one
-- whose key's hue is nearest, as far as ColorsCore.Shift moves it); a pair with no `To` keeps its own. Nil when none
-- moves.
function fxPaint.OfMany(families: { { From: Color3, To: Color3?, To2: Color3? } }): TPaint?
	if #families == 1 then return fxPaint.Of(families[1].From, families[1].To, families[1].To2) end
	-- A family left its own colour stays in, moving nothing, so it still claims its own colours.
	local all: { TPair } = table.create(#families)
	local keys = table.create(#families)
	local isMoved = false
	for index, pair in families do
		local to = pair.To or pair.From
		local to2 = if pair.To then pair.To2 else nil
		isMoved = isMoved or pair.To ~= nil
		all[index] = { From = pair.From, To = to, To2 = to2 }
		keys[index] = keyOf(pair.From, to, to2)
	end
	if not isMoved then return nil end

	local key = table.concat(keys, "+")
	local found = paints[key]
	if found then return found end
	found = {
		Key = key,
		From = all[1].From,
		To = all[1].To,
		To2 = all[1].To2,
		Also = table.move(all, 2, #all, 1, {}),
		Colors = {},
		Sequences = {},
	}
	paints[key] = found
	return found
end

-- The family of `paint` that moves `color`: of several, the one whose key's hue is nearest, so a colour at the edge of
-- another's reach does not take a sliver of that one's move instead of its own.
local function familyOf(color: Color3, paint: TPaint): (Color3, Color3, Color3?)
	local from, to, to2 = paint.From, paint.To, paint.To2
	local also = paint.Also
	if not also then return from, to, to2 end
	local nearest = ColorsCore.HueGap(color, from)
	for _, pair in also do
		local gap = ColorsCore.HueGap(color, pair.From)
		if gap < nearest then
			nearest, from, to, to2 = gap, pair.From, pair.To, pair.To2
		end
	end

	return from, to, to2
end

-- `color` under `paint` (itself with none). A single colour of a family painted as a fade takes its To.
function fxPaint.Color(color: Color3, paint: TPaint?): Color3
	if not paint then return color end
	local key = packed(color)
	local found = paint.Colors[key]
	if found then return found end
	if paint.Tint then
		found = paint.Tint(color, 0)
		paint.Colors[key] = found
		return found
	end
	local from, to = familyOf(color, paint)
	found = if to == from then color else ColorsCore.Shift(color, from, to)
	paint.Colors[key] = found
	return found
end

-- Times a sequence of a fading family is read at besides its own keys, so the fade runs through OKLab's middle and not
-- the straight RGB line between its ends.
local FADE_TIMES = { 0.25, 0.5, 0.75 }

-- `sequence`'s colour at `time`, as the engine draws it (straight between keys).
local function sequenceAt(keypoints: { ColorSequenceKeypoint }, time: number): Color3
	for index = 2, #keypoints do
		local after = keypoints[index]
		if time <= after.Time then
			local before = keypoints[index - 1]
			local span = after.Time - before.Time
			return if span <= 0 then after.Value else before.Value:Lerp(after.Value, (time - before.Time) / span)
		end
	end

	return keypoints[#keypoints].Value
end

-- When in a life a rule of its own (Tinted) is read besides the sequence's own keys.
local EARLY = 0.08

-- `sequence` under `paint` (itself with none). A key of a family painted as a fade is moved to that fade's colour at
-- the key's time.
function fxPaint.Sequence(sequence: ColorSequence, paint: TPaint?): ColorSequence
	if not paint then return sequence end
	local found = paint.Sequences[sequence]
	if found then return found end
	local keypoints = sequence.Keypoints
	local tint = paint.Tint
	if tint then
		local tintedKeys = table.create(#keypoints + 1)
		for index, key in keypoints do
			tintedKeys[#tintedKeys + 1] = ColorSequenceKeypoint.new(key.Time, tint(key.Value, key.Time))
			-- A long straight run from birth would hold a rule that turns early back until its next key.
			if index > 1 or keypoints[2].Time <= EARLY * 2 then continue end
			tintedKeys[2] = ColorSequenceKeypoint.new(EARLY, tint(sequenceAt(keypoints, EARLY), EARLY))
		end
		found = ColorSequence.new(tintedKeys)
		paint.Sequences[sequence] = found
		return found
	end

	local times = table.create(#keypoints + #FADE_TIMES)
	local isFading = false
	for index, key in keypoints do
		times[index] = key.Time
		local _, _, to2 = familyOf(key.Value, paint)
		isFading = isFading or to2 ~= nil
	end
	-- A sequence has at most 20 keys.
	if isFading and #times + #FADE_TIMES <= 20 then
		for _, time in FADE_TIMES do
			if not table.find(times, time) then table.insert(times, time) end
		end
		table.sort(times)
	end

	local keys = table.create(#times)
	for index, time in times do
		local color = sequenceAt(keypoints, time)
		local from, to, to2 = familyOf(color, paint)
		local moved = if to2
			then ColorsCore.Shift(color, from, ColorsCore.MixLab(to, to2, time))
			else fxPaint.Color(color, paint)
		keys[index] = ColorSequenceKeypoint.new(time, moved)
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
