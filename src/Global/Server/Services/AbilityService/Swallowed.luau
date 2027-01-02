-- The bodies inside something that carries them now (a Giant Slime's belly, a Fire Tornado). A leaf: its kind writes it, and
-- whatever picks a body to fly at, throw or take asks it, so one in a belly is nobody else's until it is out. A blow
-- still reaches it.
local Types = require(script.Parent.Types)

local Swallowed = {}

local swallowed: { [Types.TBody]: true } = {}

function Swallowed.Set(body: Types.TBody, isIn: boolean)
	swallowed[body] = if isIn then true else nil
end

function Swallowed.Is(body: Types.TBody): boolean
	return swallowed[body] ~= nil
end

return Swallowed
