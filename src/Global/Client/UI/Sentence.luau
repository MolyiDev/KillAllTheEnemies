--!nonstrict
-- The sentence that tells what a thing does (a relic's, a stall's good's, an announcement's, an upgrade card's), one
-- look wherever one is read: near white and bold on the dark face, its numbers in gold. His lavender at a medium weight
-- was 9:1 on a panel and thin, and the user could not read it over a bright map (2026-12-23); a sentence is what the
-- player decides on, so it is never dimmer than the name over it. Lavender stays for captions nobody has to read.
--
-- A label takes Sentence.Props and its words through Sentence.Rich (rich text: names in it are escaped); a measure takes
-- the same Rich words with RichText on.
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local Sentence = {}

Sentence.Color = Color3.fromRGB(246, 243, 255)
Sentence.NumberColor = Theme.Palette.Gold
Sentence.Font = Theme.Font.Bold
-- Px at 1080: a tip's and an announcement's. A card with less room asks for its own.
Sentence.SIZE = 25

local ESCAPES = table.freeze({ ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" })
-- A number with its sign or times before it and its percent, times or "th" after it.
local NUMBER = "[%+%-x]?%d[%d%.,]*[%%x]?t?h?"

-- The font tag's opening, by its colour: a sentence is written again only as its words or its numbers' light change.
local function opening(color: Color3): string
	return `<font color="#{color:ToHex()}">`
end

-- `words` (already in the player's language) as rich text, every number in it in `color` (gold unless given).
function Sentence.Rich(words: string, color: Color3?): string
	local open = opening(color or Sentence.NumberColor)
	local escaped = string.gsub(words, "[&<>]", ESCAPES)
	return (
		string.gsub(escaped, NUMBER, function(number: string): string
			-- A full stop or a comma after a number is the sentence's.
			local stem, tail = string.match(number, "^(.-)([%.,]*)$")
			return `{open}{stem}</font>{tail}`
		end)
	)
end

-- A sentence up to this wide (px at Sentence.SIZE) stands on one line; a longer one takes two even ones rather than
-- stretching its card.
local ONE_LINE = 350
-- And so does one this much wider than what stands with it, which would leave a word alone on its second line.
local ONE_LINE_OVER = 1.25
-- Px kept past a measured line, so the engine never wraps it sooner.
local SPARE = 6

-- `words` at `size` px in `room` px under a UIScale of `scale`: how wide they come out (px at 1080) and on how many
-- lines. Measured at the px the engine draws them at, floor(size x scale), in the room that leaves: letters do not
-- shrink evenly, and a sentence measured at 1080's px is drawn up to 7% wider in a smaller window or on a phone, on a
-- line more than its box had (UI.md, "Announcements: one family").
local function boundsOf(words: string, room: number, scale: number, size: number?): (number, number)
	-- On a whole px the engine may land on either side: the bigger one keeps a line to spare, never one too few.
	local px = math.max(1, math.floor((size or Sentence.SIZE) * scale + 1e-3))
	local isMeasured, bounds = pcall(
		TextService.GetTextSize,
		TextService,
		words,
		math.max(1, px - TextSizeBoost()),
		Enum.Font.BuilderSansBold,
		Vector2.new(room * scale, 1e4)
	)
	if isMeasured then return bounds.X / scale, math.max(1, math.round(bounds.Y / px)) end
	return (utf8.len(words) or #words) * Sentence.SIZE * 0.55, 1
end

-- The narrowest that holds `words`, `one` px wide on one line, in two, `most` at the most.
local function evened(words: string, one: number, most: number, scale: number): number
	local width = one / 2
	while width < most and select(2, boundsOf(words, width, scale)) > 2 do
		width += 8
	end
	return width
end

local widths: { [string]: number } = {}
local widthCount = 0

-- The width that `words` (plain, already in the player's language) want at Sentence.SIZE under a UIScale of `scale` (its
-- screen's), `most` at the most: one line's, or the narrowest that holds them in two. `beside` is the width its card has
-- already (its name's, its header's). A card is made as wide as this, never a fixed width round a short sentence.
function Sentence.Width(words: string, most: number, scale: number, beside: number?): number
	if words == "" then return 0 end
	local alone = math.max(ONE_LINE, ONE_LINE_OVER * (beside or 0))
	local key = `{most}|{math.floor(alone)}|{scale}|{words}`
	local known = widths[key]
	if known then return known end

	local one = boundsOf(words, 1e4, scale)
	local width = if one > alone then evened(words, one, most, scale) else one
	width = math.min(math.ceil(width) + SPARE, most)
	-- Kept up to a bound: a sentence with a name or a count in it is one of its own each time.
	if widthCount >= 512 then
		table.clear(widths)
		widthCount = 0
	end
	widthCount += 1
	widths[key] = width
	return width
end

-- The width a label of `words` is given in `room` px: all of it where one line fits, else two even lines', so a card made
-- wide by something else never leaves a word alone on the second.
function Sentence.Wrap(words: string, room: number, scale: number): number
	if words == "" then return room end
	local one = boundsOf(words, 1e4, scale)
	if one + SPARE <= room then return room end
	return math.min(math.ceil(evened(words, one, room, scale)) + SPARE, room)
end

-- How many lines `words` stand on in `room` px, `most` at the most: a card at its widest grows by a line instead
-- (HudController/Toast), and a tip is as tall as them.
function Sentence.Lines(words: string, room: number, most: number, scale: number): number
	if words == "" then return 1 end
	local _, lines = boundsOf(words, room, scale)
	return math.min(lines, most)
end

-- The size that keeps `words` on `most` lines in `room` px: SIZE, or smaller for a longer one, `least` at the least.
-- Measured in the sentence's own face: TextFit measures in the titles' wider one, which drew a long sentence smaller than
-- it had to be.
function Sentence.Size(words: string, room: number, most: number, least: number, scale: number): number
	if words == "" then return Sentence.SIZE end
	for size = Sentence.SIZE, least + 1, -1 do
		local _, lines = boundsOf(words, room, scale, size)
		if lines <= most then return size end
	end
	return least
end

-- What every sentence's label has. Its size, its place, how it stands in its box and its Text are its owner's (a table
-- nested in a piece's props wins over the piece's own, so none of them is here).
Sentence.Props = table.freeze({
	BackgroundTransparency = 1,
	FontFace = Sentence.Font,
	TextColor3 = Sentence.Color,
	TextWrapped = true,
	RichText = true,
	AutoLocalize = false,
	TextXAlignment = Enum.TextXAlignment.Left,
})

return Sentence
