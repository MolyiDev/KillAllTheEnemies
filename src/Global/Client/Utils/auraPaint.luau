-- A repainted aura (an aura cosmetic's TCosmetic.Colors, the COLORS pass): it has no texture, so each colour slot is
-- one colour family of its kit, keyed on the family's own colour, and a swatch picked for it moves that family
-- (fxPaint, ColorsCore.Shift: the key lands on the swatch, its lighter and darker tones round it). An aura with no keys
-- here cannot be repainted.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local fxPaint = require(script.Parent.fxPaint)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local TData = require(ReplicatedStorage.Types.TData)

local auraPaint = {}

-- Each paintable aura's families, in its TCosmetic.Colors order, from its kit's generator; each colour of the kit goes
-- with the family whose hue is nearest (OKLab). The Lich's (Assets/effects/lich): VIOLET, the fire, wisps, smoke, mist
-- and light, and SOUL, the soul fire's tips and the motes, 45 degrees apart. The champions' (Assets/effects/leaderboards):
-- MOST KILLS' R_RED fire and its embers' orange; HIGHEST WAVE's B_CYAN spray and B_DEEP sea, 39 degrees apart (past
-- Shift's 30: one key left the sea and its smoke blue); #1 ON BOTH's P_VIOLET fire and P_PINK runes and motes.
local KEYS: { [TData.TAuraKind]: { Color3 } } = table.freeze({
	Lich = table.freeze({ Color3.fromRGB(160, 106, 255), Color3.fromRGB(132, 190, 255) }),
	Kills = table.freeze({ Color3.fromRGB(255, 56, 72), Color3.fromRGB(255, 190, 90) }),
	Wave = table.freeze({ Color3.fromRGB(56, 216, 255), Color3.fromRGB(20, 104, 210) }),
	Both = table.freeze({ Color3.fromRGB(164, 84, 255), Color3.fromRGB(255, 72, 196) }),
} :: any)

-- Whether aura `kind` can be repainted.
function auraPaint.CanPaint(kind: TData.TAuraKind?): boolean
	return kind ~= nil and KEYS[kind] ~= nil
end

-- The paint aura `kind` is drawn in under `picks` (a swatch id a colour slot), nil for its own colours.
function auraPaint.Of(kind: TData.TAuraKind, picks: { number }?): fxPaint.TPaint?
	local keys = KEYS[kind]
	if not keys or not picks or ColorsCore.IsPlain(picks) then return nil end

	local families = table.create(#keys)
	for slot, key in keys do
		local swatch = ColorsCore.SWATCHES[picks[slot] or ColorsCore.ORIGINAL]
		families[slot] = { From = key, To = if swatch then swatch.Color else nil }
	end

	return fxPaint.OfMany(families)
end

-- The colour slot `slot` of aura `kind` reads as under `picks`: the swatch's colour, or the family's own.
function auraPaint.SlotColor(kind: TData.TAuraKind, slot: number, picks: { number }): Color3
	local keys = KEYS[kind]
	local key = if keys then keys[slot] else nil
	if not key then return Color3.new(1, 1, 1) end
	local swatch = ColorsCore.SWATCHES[picks[slot] or ColorsCore.ORIGINAL]

	return if swatch then swatch.Color else key
end

return table.freeze(auraPaint)
