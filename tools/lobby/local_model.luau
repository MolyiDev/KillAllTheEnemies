-- A model's private content for ror, which cannot fetch the group's meshes and maps: `ids` lists every content id the
-- model names (MeshIds, textures, SurfaceAppearance maps), for tools/ree/gunmeshes.py to fetch into a folder; the
-- second form writes a copy whose ids with a file of their number in that folder are those files.
--     lune run tools/lobby/local_model.luau ids <in.rbxm>
--     lune run tools/lobby/local_model.luau <in.rbxm> <out.rbxm> <folder>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Content = (roblox :: any).Content

local function idOf(value: any): string?
	if type(value) ~= "string" then
		local ok, uri = pcall(function()
			return value.Uri
		end)
		value = if ok then uri else nil
	end
	return if type(value) == "string" then string.match(value, "^rbxassetid://(%d+)$") else nil
end

local STRINGS = { MeshPart = { "MeshId", "TextureID" }, SurfaceAppearance = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } }
local CONTENTS = { SurfaceAppearance = { "ColorMapContent", "EmissiveMaskContent" } }

local isListing = process.args[1] == "ids"
local model = roblox.deserializeModel(fs.readFile(if isListing then process.args[2] else process.args[1]))[1]
local folder = process.args[3]
local seen = {}

for _, item in model:GetDescendants() do
	local any = item :: any
	for _, key in STRINGS[item.ClassName] or {} do
		local ok, value = pcall(function()
			return any[key]
		end)
		local id = if ok then idOf(value) else nil
		if not id then continue end
		seen[id] = true
		if not isListing and fs.isFile(`{folder}/{id}`) then any[key] = `file://{folder}/{id}` end
	end
	for _, key in CONTENTS[item.ClassName] or {} do
		local ok, value = pcall(function()
			return any[key]
		end)
		local id = if ok then idOf(value) else nil
		if not id then continue end
		seen[id] = true
		if not isListing and fs.isFile(`{folder}/{id}`) then any[key] = Content.fromUri(`file://{folder}/{id}`) end
	end
end

if isListing then
	local list = {}
	for id in seen do
		table.insert(list, id)
	end
	print(table.concat(list, " "))
else
	fs.writeFile(process.args[2], roblox.serializeModel({ model }))
end
