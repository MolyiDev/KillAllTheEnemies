-- A crystal going white: a white copy of each of its prisms, welded on it a little bigger, unseen until shown.
local meteorPieces = require(script.Parent.meteorPieces)

local crystalWhite = {}

-- A white settles back at RATE (a second's share), written in STEPS steps.
local RATE = 3.2
local STEPS = 12

-- The white copies of `crystal`'s prisms, `grow` times their size.
function crystalWhite.Make(crystal: meteorPieces.TCrystal, grow: number): { BasePart }
	local whites = {}
	for _, item in crystal.Prisms do
		local white = item.Part:Clone()
		white:ClearAllChildren()
		white.Name = "White"
		white.Material = Enum.Material.Neon
		white.Color = Color3.new(1, 1, 1)
		white.Transparency = 1
		white.Size *= grow
		white.Anchored = false
		white.CanCollide, white.CanQuery, white.CanTouch, white.Massless = false, false, false, true
		white.CastShadow = false
		white.CFrame = item.Part.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = item.Part, white
		weld.Parent = white
		white.Parent = item.Part
		table.insert(whites, white)
	end
	return whites
end

-- They are `share` (0 to 1) white: its caller writes it on a change only.
function crystalWhite.Show(whites: { BasePart }, share: number)
	for _, white in whites do
		white.Transparency = 1 - share
	end
end

-- A crystal's white as it settles by itself: its copies, how white it is and as last written.
export type TGlow = { Whites: { BasePart }, Level: number, Shown: number }

function crystalWhite.Glow(crystal: meteorPieces.TCrystal, grow: number): TGlow
	return { Whites = crystalWhite.Make(crystal, grow), Level = 0, Shown = 0 }
end

-- At least `level` white now.
function crystalWhite.Flash(glow: TGlow, level: number)
	glow.Level = math.max(glow.Level, level)
end

-- Settling back, once a frame: written only on a new step.
function crystalWhite.Settle(glow: TGlow, dt: number)
	if glow.Level == 0 and glow.Shown == 0 then return end
	glow.Level *= math.exp(-RATE * dt)
	if glow.Level < 0.02 then glow.Level = 0 end
	local shown = math.round(glow.Level * STEPS) / STEPS
	if shown == glow.Shown then return end
	glow.Shown = shown
	crystalWhite.Show(glow.Whites, shown)
end

return crystalWhite
