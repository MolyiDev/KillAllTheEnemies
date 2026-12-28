-- Prints each drawn mesh of the given model files with its colour map: lune run textures.luau <model.rbxm> ...   ->  <file> <mesh> <map>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
for _, file in process.args do
	for _, root in roblox.deserializeModel(fs.readFile(file)) do
		for _, part in root:GetDescendants() do
			if part.ClassName ~= "MeshPart" or (part :: any).Transparency >= 1 then continue end
			local surface = part:FindFirstChildOfClass("SurfaceAppearance") :: any
			local map = if surface then surface.ColorMap else (part :: any).TextureID
			print(file .. "\t" .. (part :: any).MeshId .. "\t" .. (if map == "" then "none" else map))
		end
	end
end
