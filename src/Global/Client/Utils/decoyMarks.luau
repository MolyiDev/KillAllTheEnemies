-- The "!" over each monster a Decoy has fooled, one after another from the doll outward, never two at once. Drawn by the
-- damage numbers (DamageNumbersController.ShowMark): no object of its own, and at most MOST a throw.
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)

local decoyMarks = {}

local Tune = table.freeze({
	-- Marks a throw at the most (fewer on lower graphics, never under LEAST), and seconds from one to the next.
	MOST = 10,
	LEAST = 4,
	GAP = 0.09,
})

-- The last throw's bodies in turn and what draws one's mark, the next one's place among them, the marks left to draw and
-- the seconds until the next.
local waiting: { number } = {}
local show: (id: number) -> boolean
local nextIndex = 1
local marksLeft = 0
local untilNext = 0

-- Marks `ids`, in their order (nearest the doll first), in place of any still waiting from the last throw. `showMark` draws
-- one and answers whether it did: a body gone or out of view is passed over.
function decoyMarks.Start(ids: { number }, showMark: (id: number) -> boolean)
	waiting, show = ids, showMark
	nextIndex, untilNext = 1, 0
	marksLeft = math.clamp(math.round(Tune.MOST * GraphicsQualityController.Scale()), Tune.LEAST, Tune.MOST)
end

function decoyMarks.Step(dt: number)
	if marksLeft == 0 or nextIndex > #waiting then return end
	untilNext -= dt
	if untilNext > 0 then return end
	-- One a frame at the most, so a long frame never lets several go together.
	while nextIndex <= #waiting do
		local id = waiting[nextIndex]
		nextIndex += 1
		if show(id) then
			marksLeft -= 1
			untilNext = Tune.GAP
			return
		end
	end
end

return decoyMarks
