-- Prints each mesh of the given model files with its colour map: lune run textures.luau <model.rbxm> ...   ->  <file> <mesh> <map> <part's name> <its Transparency>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
for _, file in process.args do
	for _, root in roblox.deserializeModel(fs.readFile(file)) do
		for _, part in root:GetDescendants() do
			if part.ClassName ~= "MeshPart" then continue end
			local surface = part:FindFirstChildOfClass("SurfaceAppearance") :: any
			local map = if surface then surface.ColorMap else (part :: any).TextureID
			print(file .. "\t" .. (part :: any).MeshId .. "\t" .. (if map == "" then "none" else map) .. "\t" .. (part.Name:gsub(" ", "_")) .. "\t" .. (part :: any).Transparency)
		end
	end
end
