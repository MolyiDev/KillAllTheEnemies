-- The mesh Roblox made of an uploaded Model (tools/lobby/web_upload.py brings the Model back): its id and the size it
-- came in at, as one line of JSON.
--     lune run tools/lobby/web_ids.luau <upload.rbxm>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local found: any = nil
for _, root in roblox.deserializeModel(fs.readFile(process.args[1])) do
	found = if root:IsA("MeshPart") then root else root:FindFirstChildWhichIsA("MeshPart", true)
	if found then break end
end
assert(found, "the upload holds no MeshPart")
print(serde.encode("json", { mesh = found.MeshId, size = { found.InitialSize.X, found.InitialSize.Y, found.InitialSize.Z } }))
