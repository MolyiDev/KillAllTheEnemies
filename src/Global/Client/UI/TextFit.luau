-- Fits words into a fixed space: the TextSize that keeps a text inside its room, drawn smaller down to LEAST px of a
-- 1080-tall screen and never less (UI.md, "Words in every language"). It measures the words in the player's language
-- (UI/Translate's T: the same table the engine draws an AutoLocalize label from), so pass the source words whichever
-- way the label is translated. Sizes and rooms are design px, the parent's UIScale apart.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local derive = vide.derive

local TextFit = {}

-- The smallest a fitted word is drawn: past it a line wraps, or a name is cut short.
TextFit.LEAST = 18

-- Each text's width at a size, measured once (words and names repeat all session), up to a bound: a fitted count is a
-- text of its own each time it changes.
local MOST_KEPT = 4096
local widths: { [string]: number } = {}
local widthCount = 0

-- How wide `text` (already in the language drawn) is at `size` px. Measured in GothamBlack, a little wider than the
-- display face's Heavy, so a fitted text is never short of room; asked at the player's Text Size boost less
-- (TextSizeBoost). A measure that fails is guessed wide.
function TextFit.Width(text: string, size: number): number
	local key = size .. "|" .. text
	local known = widths[key]
	if known then return known end

	local isMeasured, bounds = pcall(
		TextService.GetTextSize,
		TextService,
		text,
		math.max(1, size - TextSizeBoost()),
		Enum.Font.GothamBlack,
		Vector2.new(1e4, 1e4)
	)
	local width = if isMeasured then bounds.X else (utf8.len(text) or #text) * size * 0.8
	if widthCount >= MOST_KEPT then
		table.clear(widths)
		widthCount = 0
	end
	widthCount += 1
	widths[key] = width

	return width
end

-- The size `words` are drawn at to fit `room` px: `size`, or smaller for a long one (LEAST at the least, or `least`).
function TextFit.Size(words: string, size: number, room: number, least: number?): number
	local width = TextFit.Width(Translate.T(words), size)
	if width <= room then return size end
	return math.max(math.floor(size * room / width), least or TextFit.LEAST)
end

-- A label's TextSize that keeps `words` (they may change) inside `room` px, again as the language changes.
function TextFit.Fit(words: string | () -> string, size: number, room: number, least: number?): () -> number
	return derive(function(): number
		return TextFit.Size(if type(words) == "function" then words() else words, size, room, least)
	end)
end

-- How far a punch or swell may grow `words` drawn at `size` before they leave `room` px (never under 1).
function TextFit.MostScale(words: string, size: number, room: number): number
	return math.max(room / TextFit.Width(Translate.T(words), size), 1)
end

return TextFit
