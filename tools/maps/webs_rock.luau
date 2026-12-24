-- Every part of a built map as numbers, for tools/maps/webs.py: name, folder, class, seen, solid, colour, size, frame.
--     lune run tools/maps/webs_rock.luau <map.rbxm> <out.json>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local out = {}
for _, root in roblox.deserializeModel(fs.readFile(process.args[1])) do
	for _, part in root:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local top = part
		while top.Parent and top.Parent ~= root do
			top = top.Parent
		end
		local at, right, up, look = part.CFrame.Position, part.CFrame.RightVector, part.CFrame.UpVector, part.CFrame.LookVector
		table.insert(out, {
			name = part.Name,
			folder = top.Name,
			class = part.ClassName,
			clear = part.Transparency,
			ink = part.Color:ToHex():lower(),
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			at = { at.X, at.Y, at.Z },
			turn = { right.X, up.X, -look.X, right.Y, up.Y, -look.Y, right.Z, up.Z, -look.Z },
		})
	end
end
fs.writeFile(process.args[2], serde.encode("json", out))
