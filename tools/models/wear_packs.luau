--[[
	Writes each surface's TEXTURE PACK (texture_packs.py says what it is) into built model files, by its pair of maps, so put.py takes them: for a set whose
	build script does not read one. From the repo's root:

		lune run tools/models/wear_packs.luau <packs.json from make_packs.py> <file.rbxm> ...

	A surface whose maps the list does not hold is printed and left as it was.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local packs = serde.decode("json", fs.readFile(process.args[1]))
for index = 2, #process.args do
	local file = process.args[index]
	local roots = roblox.deserializeModel(fs.readFile(file))
	local worn, missing = 0, {}
	for _, root in roots do
		for _, surface in root:GetDescendants() do
			if not surface:IsA("SurfaceAppearance") then continue end
			local color = string.match((surface :: any).ColorMapContent.Uri or "", "%d+") or ""
			local glow = string.match((surface :: any).EmissiveMaskContent.Uri or "", "%d+")
			local pack = packs[if glow then `{color},{glow}` else color]
			if pack then
				(surface :: any).TexturePack = pack
				worn += 1
			else
				missing[`{color},{glow or ""}`] = true
			end
		end
	end
	fs.writeFile(file, roblox.serializeModel(roots))
	local left = {}
	for pair in missing do table.insert(left, pair) end
	print(`{file}: {worn} surfaces wear their pack{if #left > 0 then `, NONE for {table.concat(left, " ")}` else ""}`)
end
