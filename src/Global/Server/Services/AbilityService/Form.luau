-- Who is no longer in their own body for now (a Dragon Form), a leaf: the ultimate's kind writes it, whoever deals with the
-- body it stands in for reads it (the gun they do not hold meanwhile: WeaponService; the watch on where bodies can be, which
-- lets one through that its ability flies: bodyWatch).
local Form = {}

type TForm = { IsAloft: boolean }

local forms: { [Player]: TForm } = {}
local ALOFT: TForm = table.freeze({ IsAloft = true })
local STANDING: TForm = table.freeze({ IsAloft = false })

-- `player` is in another body, flown by its ability (`isAloft`) or on its feet.
function Form.Set(player: Player, isAloft: boolean)
	forms[player] = if isAloft then ALOFT else STANDING
end

-- `player` is in their own body again.
function Form.Clear(player: Player)
	forms[player] = nil
end

function Form.Is(player: Player): boolean
	return forms[player] ~= nil
end

function Form.IsAloft(player: Player): boolean
	local form = forms[player]
	return form ~= nil and form.IsAloft
end

return Form
