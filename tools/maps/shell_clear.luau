-- Takes out of the built Spider Cave the one stalactite the Queen's shell hangs into (Client/Utils/hungShell, on StoryScenesCore's
-- QUEEN_STAGES: -38, 26), in the Game place's Studio, as execute_luau in the Edit data model; the place is saved after.
-- tools/maps/dress/SpiderCave.luau does the same to a new build. Run again it finds nothing.
local ceiling = game:GetService("ServerStorage").Maps.SpiderCave.Ceiling
local gone = 0
for _, piece in ceiling:GetDescendants() do
	if not piece:IsA("BasePart") then continue end
	local at = piece.Position
	if math.max(math.abs(at.X + 38), math.abs(at.Z - 26)) > 6 or at.Y - piece.Size.Y / 2 > 52 then continue end
	local holder = piece.Parent
	print(`out: {piece.Name} at {at}, {piece.Size}`)
	piece:Destroy()
	gone += 1
	if holder ~= ceiling and #holder:GetChildren() == 0 then holder:Destroy() end
end
return `{gone} pieces taken out`
