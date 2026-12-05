-- The field abilities play on now (Types.TField), a leaf: AbilityService.SetField writes it as the place starts, and
-- the kinds and passives read it at each call, so a kind never requires a place's own services.
local Types = require(script.Parent.Types)

local Field = {}

Field.Current = nil :: Types.TField?

-- The field, once a place has set one (every kind is only ever called after).
function Field.Get(): Types.TField
	return Field.Current :: Types.TField
end

return Field
