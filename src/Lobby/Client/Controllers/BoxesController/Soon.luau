-- Pieces of an opening built one a frame after the press, in the order they are asked for: all in the press's own
-- frame, ten prizes froze a phone for 0.3 s (performance/bench, show/box), and none is seen before the box has been
-- fed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

-- `build`'s pieces, on their turn; `isNow`: at once, for what is on the screen already.
export type TSoon = (build: () -> any, isNow: boolean?) -> any

local Soon = {}

local function flatten(piece: any, into: { Instance }): { Instance }
	if type(piece) ~= "table" then
		table.insert(into, piece)
		return into
	end
	for _, one in piece do
		flatten(one, into)
	end

	return into
end

-- `now`: the screen's clock, which moves once a frame.
function Soon.New(now: () -> number): TSoon
	local turn = vide.source(0)
	local asked = 0
	vide.effect(function()
		now()
		vide.untrack(function()
			if turn() < asked then turn(turn() + 1) end
		end)
	end)

	return function(build: () -> any, isNow: boolean?): any
		if isNow then return build() end
		asked += 1
		local order = asked
		return vide.show(function(): boolean
			return turn() >= order
		end, function(): any
			return flatten(build(), {})
		end)
	end
end

return table.freeze(Soon)
