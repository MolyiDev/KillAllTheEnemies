-- Words standing in the world on a BillboardGui drawn over everything (AlwaysOnTop): every ScreenGui paints over them
-- and each paints over the rest, so two on one spot are two words through each other. Whoever owns some says each frame
-- where they stand on the screen (Place) and draws them only while told they are clear: of the HUD in the middle of the
-- screen's top (screenTop) and of every nearer words drawn. Kept apart by a little room and a moment each way, so a
-- step to the side never blinks them.
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local screenTop = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.screenTop)

export type TWords = {
	-- Their box on the screen in px (its middle's x, its top and foot, its half width), and how far they are.
	X: number,
	Top: number,
	Foot: number,
	Half: number,
	Distance: number,
	-- On the screen as last placed, and whether something covers them (since when).
	IsPlaced: boolean,
	IsCovered: boolean,
	ChangedAt: number,
}

local Tune = table.freeze({
	-- Covered once this many px of them are, and clear again only this many px off, HOLD seconds after the last change.
	ROOM = 4,
	CLEAR = 12,
	HOLD = 0.35,
})

local clearWords = {}

local all: { TWords } = {}

function clearWords.New(): TWords
	local words: TWords = {
		X = 0,
		Top = 0,
		Foot = 0,
		Half = 0,
		Distance = math.huge,
		IsPlaced = false,
		IsCovered = false,
		ChangedAt = -math.huge,
	}
	table.insert(all, words)
	return words
end

-- Not drawn now: they cover nothing, and come back judged afresh.
function clearWords.Lift(words: TWords)
	words.IsPlaced = false
	words.IsCovered = false
	words.ChangedAt = -math.huge
end

function clearWords.Drop(words: TWords)
	local index = table.find(all, words)
	if index then table.remove(all, index) end
end

-- Whether the box `x`, `half`, `top` and `foot` (px) lies under the HUD in the middle of the screen's top by more than
-- `room` px.
function clearWords.IsUnderHud(x: number, half: number, top: number, foot: number, room: number): boolean
	local bottom = screenTop.Bottom()
	if bottom - top <= room or foot <= 0 then return false end
	local middle = Workspace.CurrentCamera.ViewportSize.X / 2
	return screenTop.Reach() + half - math.abs(x - middle) > room
end

-- `words` wanted this frame with their foot at `at`, `rise` px over it (under it below 0), `width` by `height` px as
-- drawn. Whether they are clear to be drawn.
function clearWords.Place(words: TWords, at: Vector3, rise: number, width: number, height: number): boolean
	local camera = Workspace.CurrentCamera
	local spot = camera:WorldToViewportPoint(at)
	words.IsPlaced = spot.Z > 0
	if spot.Z <= 0 then return not words.IsCovered end
	words.X = spot.X
	words.Foot = spot.Y - rise
	words.Top = words.Foot - height
	words.Half = width / 2
	words.Distance = spot.Z

	local room = if words.IsCovered then -Tune.CLEAR else Tune.ROOM
	local isCovered = clearWords.IsUnderHud(words.X, words.Half, words.Top, words.Foot, room)
	if not isCovered then
		for _, other in all do
			if other == words or not other.IsPlaced or other.IsCovered or other.Distance >= words.Distance then
				continue
			end
			local overlapX = words.Half + other.Half - math.abs(words.X - other.X)
			local overlapY = math.min(words.Foot, other.Foot) - math.max(words.Top, other.Top)
			if overlapX > room and overlapY > room then
				isCovered = true
				break
			end
		end
	end

	local now = os.clock()
	if isCovered ~= words.IsCovered and now - words.ChangedAt >= Tune.HOLD then
		words.IsCovered, words.ChangedAt = isCovered, now
	end
	return not words.IsCovered
end

return clearWords
