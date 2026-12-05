-- The bodies that are Doomed now: the one a Lich's Doom passive hangs its skull over, and the line a Doomsday's ray
-- crossed. A leaf: the passive and the ray write it, and whatever hunts the Doomed first reads it (Corpse Lance, the
-- Doomsday guards), so no kind reads another. What being Doomed does to a body is the field's (TField.Curse).
local Types = require(script.Parent.Types)

local Doomed = {}

-- The field's clock until which each body is Doomed, and the bodies a Doom passive's skull hangs over now.
local untils: { [Types.TBody]: number } = {}
local marked: { [Types.TBody]: true } = {}

-- `bodies` are Doomed until `untilAt` (never sooner than they already were).
function Doomed.Add(bodies: { Types.TBody }, untilAt: number)
	for _, body in bodies do
		untils[body] = math.max(untils[body] or 0, untilAt)
	end
end

function Doomed.Is(body: Types.TBody, now: number): boolean
	local untilAt = untils[body]
	return untilAt ~= nil and now < untilAt
end

-- Body `body` is (or is no longer) the one a Doom passive's skull hangs over: its death leaves bones (the passive's).
function Doomed.SetMarked(body: Types.TBody, isMarked: boolean)
	if isMarked then
		marked[body] = true
	else
		marked[body] = nil
	end
end

function Doomed.IsMarked(body: Types.TBody): boolean
	return marked[body] == true
end

function Doomed.Forget(body: Types.TBody)
	untils[body] = nil
	marked[body] = nil
end

function Doomed.Clear()
	table.clear(untils)
	table.clear(marked)
end

return Doomed
