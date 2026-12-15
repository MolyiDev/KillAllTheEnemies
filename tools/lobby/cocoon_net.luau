-- Writes the cocoons' net as the MeshPart Rojo puts in Models.Cocoon (tools/lobby/cocoon_net.py's `model` runs it): the
-- uploaded mesh at its built size, Neon, touching nothing, its pivot on the cocoon's middle rather than its box's.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local source, out, boxJson = process.args[1], process.args[2], process.args[3]
local box = serde.decode("json", boxJson)
local low = roblox.Vector3.new(box.low[1], box.low[2], box.low[3])
local high = roblox.Vector3.new(box.high[1], box.high[2], box.high[3])

local uploaded: any = nil
for _, root in roblox.deserializeModel(fs.readFile(source)) do
	uploaded = if root:IsA("MeshPart") then root else root:FindFirstChildWhichIsA("MeshPart", true)
	if uploaded then break end
end
assert(uploaded, "the upload holds no MeshPart")

local size = high - low
local net: any = roblox.Instance.new("MeshPart")
net.Name = "Cocoon"
net.MeshId = uploaded.MeshId
net.InitialSize = uploaded.InitialSize
net.Size = size
net.PivotOffset = roblox.CFrame.new((low + high) / -2)
net.Material = roblox.Enum.Material.Neon
net.CanCollide = false
net.CanQuery = false
net.CanTouch = false
net.CastShadow = false
net.Massless = true
fs.writeFile(out, roblox.serializeModel({ net }))
print(`{uploaded.MeshId}: {uploaded.InitialSize} as uploaded, {size} as drawn -> {out}`)
