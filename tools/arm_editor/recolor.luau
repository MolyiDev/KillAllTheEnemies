-- Gives named parts of a model a colour map of their own: lune run recolor.luau <model.rbxm> <Part>=<picture> ...
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local model = roblox.deserializeModel(fs.readFile(process.args[1]))[1] :: any
for index = 2, #process.args do
	local name, picture = process.args[index]:match("^(.-)=(.+)$")
	local surface = model:FindFirstChild(name, true):FindFirstChildOfClass("SurfaceAppearance")
	surface.ColorMap = `file://{picture}`
	surface.ColorMapContent = (roblox :: any).Content.fromUri(`file://{picture}`)
end
fs.writeFile(process.args[1], roblox.serializeModel({ model }))
