-- The place's lighting with a map's own laid over it (src/Game/Server/Utils/mapLight.luau), as a place file for ror's
-- --lighting-from:
--
--   lune run tools/maps/light.luau <the project built as a place> <Map> <out.rbxl>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local place = roblox.deserializePlace(fs.readFile(process.args[1]))
local lighting = place:GetService("Lighting")
local chunk = luau.load(fs.readFile("src/Game/Server/Utils/mapLight.luau"), {
	debugName = "mapLight",
	environment = {
		Color3 = roblox.Color3,
		warn = print,
		game = {
			GetService = function()
				return lighting
			end,
		},
	},
})
chunk().Apply(process.args[2])
fs.writeFile(process.args[3], roblox.serializePlace(place))
