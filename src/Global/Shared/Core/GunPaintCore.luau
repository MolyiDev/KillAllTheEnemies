-- Painting a gun (the STYLE PASS, ColorsCore.PASS): which guns can be, a gun's paints as saved (TProfile.Loadout.Paints) and as sent
-- (Loadout.Paint, Painted). Only a gun's own look is painted: a skin, the donors' gold among them, keeps its colours.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local GunSlots = require(ReplicatedStorage.GlobalShared.Core.GunSlots)
local TData = require(ReplicatedStorage.Types.TData)

type TPaints = { ColorsCore.TPaint }

local GunPaintCore = {}

local NONE = table.freeze({}) :: { string }

-- `gun`'s colour slots by name, none for a gun (or a skin of one) that keeps its colours.
function GunPaintCore.SlotsOf(gun: TData.TGun): { string }
	local entry = if gun.Skin then nil else (GunSlots :: any)[gun.ModelName]
	return if entry then entry.Slots else NONE
end

-- The names of `gun`'s parts its paint map is of: one in another texture (a shot in the barrel) is never painted.
function GunPaintCore.PartsOf(gun: TData.TGun): { string }
	local entry = (GunSlots :: any)[gun.ModelName]
	return if entry then entry.Parts else NONE
end

-- `gun`'s paint map (GlobalClient/Utils/paintMaps), lookPaint's model name.
function GunPaintCore.MapOf(gun: TData.TGun): string
	return `Gun{gun.ModelName}`
end

-- `gun` in its own colours.
function GunPaintCore.Own(gun: TData.TGun): TPaints
	return table.create(#GunPaintCore.SlotsOf(gun), ColorsCore.OWN)
end

-- `gun`'s paints as `saved` (TProfile.Loadout.Paints) has them, a paint a slot.
function GunPaintCore.Of(saved: { [string]: { string } }?, gun: TData.TGun): TPaints
	local codes = if saved then saved[gun.Name] else nil
	local paints = GunPaintCore.Own(gun)
	for slot in paints do
		paints[slot] = ColorsCore.Decode(if codes then codes[slot] else nil)
	end

	return paints
end

-- `paints` as saved, nil for a gun in its own colours.
function GunPaintCore.Encode(paints: TPaints): { string }?
	if ColorsCore.IsAllOwn(paints) then return nil end
	local codes = table.create(#paints)
	for slot, paint in paints do
		codes[slot] = ColorsCore.Encode(paint)
	end

	return codes
end

return table.freeze(GunPaintCore)
