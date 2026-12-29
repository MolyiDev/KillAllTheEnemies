-- What the plaza costs at the highest graphics, made lighter: run in Edit on the Lobby and the AFK place, and again after new pieces
-- come in (a piece done already has no pictures left, so it is passed by):
--     python3 tools/studio_mcp.py run lobby tools/lobby/lighter.luau --save        (and afk)
--
-- 1. A wall with the stud picture laid over all six sides is drawn and lit twice. The same pattern in the wall's own material is one
--    drawing: 24.4 -> 20.5 ms a frame on a weak PC, 181 -> 142 on the A13 (Maps.md 9, "Studs in one layer").
-- 2. The three signs' lights cast no shadows (the user's yes, 2026-12-29): 12 to 15 ms on the A13, half of one on a PC. PLAY's lamp
--    is a panel over the whole hall, and with no shadow it lit the plaza's walls blue through the hall's front: it ends short of it.
local MaterialService = game:GetService("MaterialService")
local PICTURE = "7447638591"
local NAME = "LobbyStud"
-- Assets/models/Lobby/studs/make.py: the map, and how much lighter a wall under it is made to look as before.
local MAP = "rbxassetid://108324726557563"
local LIGHTER = 1.1318
local TILE = 2
local SIGNS = { "PLAY", "SHOP", "LEADERBOARDS" }
-- How long PLAY's lamp was as built, and how far short of the front it ends now.
local LONG, SHORT = 203, 36

local material = MaterialService:FindFirstChild(NAME) or Instance.new("MaterialVariant")
material.Name = NAME
material.BaseMaterial = Enum.Material.SmoothPlastic
material.ColorMap = MAP
material.StudsPerTile = TILE
material.MaterialPattern = Enum.MaterialPattern.Regular
material.Parent = MaterialService
-- Studio makes the map's texture pack as it is set, some seconds later. Saved without it (2026-12-29) a phone said "Failed to load
-- MaterialService.LobbyStud" at every join. tools/models/texture_packs.py has the story; set again, a map asks for its pack again.
material.ColorMap = ""
task.wait(1)
material.ColorMap = MAP
task.wait(14)

local lobby = workspace.Lobby
local walls, pictures, left = 0, 0, 0
for _, piece in lobby:GetDescendants() do
	if not (piece:IsA("Part") or piece:IsA("MeshPart")) then continue end
	local studs, isPlain = {}, piece.Material == Enum.Material.SmoothPlastic or piece.Material == Enum.Material.Plastic
	for _, child in piece:GetChildren() do
		if not child:IsA("Texture") or not string.find(child.Texture, PICTURE, 1, true) then continue end
		table.insert(studs, child)
		if child.StudsPerTileU ~= TILE or child.StudsPerTileV ~= TILE then isPlain = false end
		if child.OffsetStudsU ~= 0 or child.OffsetStudsV ~= 0 then isPlain = false end
	end
	if #studs == 0 then continue end
	-- The market's cave is closed: its studs cost the plaza nothing.
	if #studs ~= 6 or not isPlain or piece:FindFirstAncestor("BlackMarket") then
		left += 1
		continue
	end
	local color = piece.Color
	piece.MaterialVariant = NAME
	piece.Color =
		Color3.new(math.min(color.R * LIGHTER, 1), math.min(color.G * LIGHTER, 1), math.min(color.B * LIGHTER, 1))
	for _, stud in studs do
		stud:Destroy()
	end
	walls += 1
	pictures += 6
	if walls % 100 == 0 then task.wait() end
end

local lights = 0
local buildings = lobby.Map:FindFirstChild("Buildings")
for _, name in SIGNS do
	local sign = if buildings then buildings:FindFirstChild(name) else nil
	local lamp = if sign then sign:FindFirstChild("light") else nil
	if lamp and name == "PLAY" and lamp.Size.X >= LONG then
		lamp.Size -= Vector3.new(SHORT, 0, 0)
		lamp.CFrame *= CFrame.new(-SHORT / 2, 0, 0)
	end
	for _, light in if lamp then lamp:GetChildren() else {} do
		if light:IsA("Light") and light.Shadows then
			light.Shadows = false
			lights += 1
		end
	end
end
return `{walls} walls in one layer, {pictures} pictures gone, {left} pieces left as they are, {lights} lights without shadows`
