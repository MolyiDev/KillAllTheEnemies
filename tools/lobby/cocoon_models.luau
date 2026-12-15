-- Writes the cocoon's three MeshParts as the files Rojo maps into ReplicatedStorage.Models (Cocoon: its silk;
-- CocoonShell: its see-through body; CocoonBead: the drop at its tip), from the Models tools/lobby/web_upload.py
-- brought back: each the uploaded mesh at its built size, touching nothing, its pivot on the cocoon's own middle
-- (the bead's on its own), so BlackMarketController/Cocoon places each with PivotTo.
--     lune run tools/lobby/cocoon_models.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local Color3 = roblox.Color3
local Enum = roblox.Enum
local CFrame = (roblox :: any).CFrame

local SOURCE = "Assets/models/Lobby/BlackMarket/webs/cocoon"
local OUT = "Assets/models/Lobby/BlackMarket/cocoon"
local SILK = Color3.fromRGB(206, 210, 220)
local spec = serde.decode("json", fs.readFile(`{SOURCE}/spec.json`))

for _, piece in
	{
		{ key = "net", name = "Cocoon", material = Enum.Material.SmoothPlastic, fade = 0, isOnMiddle = true },
		{ key = "shell", name = "CocoonShell", material = Enum.Material.SmoothPlastic, fade = 0.88, isOnMiddle = true },
		{ key = "bead", name = "CocoonBead", material = Enum.Material.Neon, fade = 0, isOnMiddle = false },
	}
do
	local uploaded: any = nil
	for _, root in roblox.deserializeModel(fs.readFile(`{SOURCE}/{piece.key}_upload.rbxm`)) do
		uploaded = if root:IsA("MeshPart") then root else root:FindFirstChildWhichIsA("MeshPart", true)
		if uploaded then break end
	end
	assert(uploaded, `{piece.key}: the upload holds no MeshPart`)

	local built = spec[piece.key]
	local part: any = Instance.new("MeshPart")
	part.Name = piece.name
	part.MeshId = uploaded.MeshId
	part.InitialSize = uploaded.InitialSize
	part.Size = Vector3.new(built.size[1], built.size[2], built.size[3])
	-- Its box's middle is `built.middle` from the cocoon's own: the pivot is put back on the cocoon's.
	if piece.isOnMiddle then part.PivotOffset = CFrame.new(-built.middle[1], -built.middle[2], -built.middle[3]) end
	part.Color = SILK
	part.Material = piece.material
	part.Transparency = piece.fade
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	fs.writeFile(`{OUT}/{piece.name}.rbxm`, roblox.serializeModel({ part }))
	print(`{piece.name}: {uploaded.MeshId}, {uploaded.InitialSize} as uploaded, {part.Size} as drawn`)
end
