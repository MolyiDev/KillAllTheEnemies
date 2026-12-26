-- Lays the silk of tools/maps/webs.py (its parts.json, from files) into a built map's model, to be drawn or filmed offline.
--     lune run tools/maps/webs_place.luau <map.rbxm> <parts.json> <out.rbxm> [how strong its own light is, or -] [far: as it is seen from far]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local silk = require("./silk")

local parts = serde.decode("json", fs.readFile(process.args[2]))
local folder = string.match(process.args[2], "^(.*)/") or "."
local roots = roblox.deserializeModel(fs.readFile(process.args[1]))
local map
for _, root in roots do
	if root:FindFirstChild("Island") then map = root end
end
assert(map, "no map in the file")
-- The map's own is the same silk from its uploads.
local own = map:FindFirstChild("Silk")
if own then own:Destroy() end
for _, piece in parts do
	piece.mesh = `file://{piece.mesh}`
end
local pictures = {}
for _, name in { "silk", "light", "web", "webs", "cobweb" } do
	pictures[name] = `file://{folder}/{name}.png`
end
silk.Lay(map, parts, pictures, tonumber(process.args[4]), process.args[5] == "far")
fs.writeFile(process.args[3], roblox.serializeModel(roots))
