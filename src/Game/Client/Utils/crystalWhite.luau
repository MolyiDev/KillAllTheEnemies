-- A crystal going white: a white copy of each of its prisms, welded on it a little bigger, unseen until shown.
local meteorPieces = require(script.Parent.meteorPieces)

local crystalWhite = {}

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

return crystalWhite
