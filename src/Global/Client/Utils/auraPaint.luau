-- A repainted aura (an aura cosmetic's TCosmetic.Colors, the COLORS pass): it has no texture, so each colour slot is
-- one colour family of its kit, keyed on the family's own colour, and the colour painted on it moves that family
-- (fxPaint, ColorsCore.Shift: the key lands on the colour, its lighter and darker tones round it). A fade moves the
-- family to its top and runs its particles to its bottom over their life. An aura with no keys here cannot be
-- repainted.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local fxPaint = require(script.Parent.fxPaint)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local TData = require(ReplicatedStorage.Types.TData)

local auraPaint = {}

-- Each paintable aura's families, in its TCosmetic.Colors order, from its kit's generator; each colour of the kit goes
-- with the family whose hue is nearest (OKLab). The Lich's (Assets/effects/lich): VIOLET, the fire, wisps, smoke, mist
-- and light, and SOUL, the soul fire's tips and the motes, 45 degrees apart. The champions' (Assets/effects/leaderboards):
-- MOST KILLS' R_RED glow and ring, and its embers, between their E_PALE and E_DEEP; HIGHEST WAVE's B_CYAN
-- spray and B_DEEP sea, 39 degrees apart (past Shift's 30: one key left the sea and its smoke blue); #1 ON BOTH's
-- P_VIOLET light and P_PINK stars and runes.
local KEYS: { [TData.TAuraKind]: { Color3 } } = table.freeze({
	Lich = table.freeze({ Color3.fromRGB(160, 106, 255), Color3.fromRGB(132, 190, 255) }),
	Kills = table.freeze({ Color3.fromRGB(255, 56, 72), Color3.fromRGB(255, 150, 44) }),
	Wave = table.freeze({ Color3.fromRGB(56, 216, 255), Color3.fromRGB(20, 104, 210) }),
	Both = table.freeze({ Color3.fromRGB(164, 84, 255), Color3.fromRGB(255, 72, 196) }),
	Donations = table.freeze({ Color3.fromRGB(255, 196, 40), Color3.fromRGB(84, 214, 96) }),
} :: any)

-- Whether aura `kind` can be repainted.
function auraPaint.CanPaint(kind: TData.TAuraKind?): boolean
	return kind ~= nil and KEYS[kind] ~= nil
end

-- The paint aura `kind` is drawn in under `paints` (a TPaint a colour slot), nil for its own colours.
function auraPaint.Of(kind: TData.TAuraKind, paints: { ColorsCore.TPaint }?): fxPaint.TPaint?
	local keys = KEYS[kind]
	if not keys or not paints or ColorsCore.IsAllOwn(paints) then return nil end

	local families = table.create(#keys)
	for slot, key in keys do
		local paint = paints[slot] or ColorsCore.OWN
		families[slot] = { From = key, To = paint.Top, To2 = if paint.Top then paint.Bottom else nil }
	end

	return fxPaint.OfMany(families)
end

-- The colours slot `slot` of aura `kind` reads as under `paints`, for a chip: its top (the family's own colour when
-- unpainted) and, for a fade, its bottom.
function auraPaint.SlotColors(kind: TData.TAuraKind, slot: number, paints: { ColorsCore.TPaint }): (Color3, Color3?)
	local keys = KEYS[kind]
	local key = if keys then keys[slot] else nil
	if not key then return Color3.new(1, 1, 1), nil end
	local paint = paints[slot] or ColorsCore.OWN
	local top = paint.Top
	if not top then return key, nil end

	return top, paint.Bottom
end

-- The colour slot `slot` of aura `kind` reads as under `paints`: its top (SlotColors).
function auraPaint.SlotColor(kind: TData.TAuraKind, slot: number, paints: { ColorsCore.TPaint }): Color3
	return (auraPaint.SlotColors(kind, slot, paints))
end

return table.freeze(auraPaint)
