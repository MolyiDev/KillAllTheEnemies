-- Headless check of a weapon that reaches a client a piece at a time (GlobalClient/Utils/wholeTool): its Handle first, then
-- its model's parts. Measured too soon (gunGrips) its grips are NaN or another gun's size, and the arms and the gun stand
-- nowhere for as long as it is held.
-- Run from the repo root after changing wholeTool, gunGrips, wornLooks or what buildGunTool puts in a Tool:
--   lune run tools/lune/wholetool.luau "$PWD"
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local ROOT = process.args[1]
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local H = require("./harness")(ROOT)
local clock = 0
H.Os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
H.Env = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame }

local PARTS = 5
local GUN = {
	Name = "Double Barrel",
	Barrel = 0.8,
	Hands = { Right = roblox.Vector2.new(0.25, 0.418), Left = roblox.Vector2.new(0.535, 0.702) },
}

local function newPart(index: number): any
	local part = Instance.new("Part")
	part.Name = `Part{index}`
	part.Size = Vector3.new(0.4, 0.5, 1)
	part.CFrame = CFrame.new(0, 0, -index)
	return part
end

local source = Instance.new("Model")
for index = 1, PARTS do
	newPart(index).Parent = source
end
local isSourceHere = true
H.Stub("ReplicatedStorage/GlobalShared/Core/GunsCore", {
	FromToolName = function(name: string)
		return if name == GUN.Name then GUN else nil
	end,
	GetModel = function()
		return if isSourceHere then source else nil
	end,
})

local UTILS = "StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/"
local gunGrips = H.require(UTILS .. "gunGrips")
local wholeTool = H.require(UTILS .. "wholeTool")

local failed = 0
local function check(isRight: any, what: string)
	if not isRight then
		failed += 1
	end
	print(`  {if isRight then "ok  " else "FAIL"} {what}`)
end

local function isNumber(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

local function newTool(name: string): (any, any)
	local tool = Instance.new("Tool")
	tool.Name = name
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Parent = tool
	return tool, handle
end

local tool, handle = newTool(GUN.Name)
check(
	not isNumber(gunGrips(GUN, handle, tool).Right.Y),
	"measured with its Handle alone, the grips are no number (the fault)"
)
check(wholeTool(tool) == nil, "with its Handle alone it is not taken")
local model = Instance.new("Model")
model.Name = "Model"
model.Parent = tool
check(wholeTool(tool) == nil, "nor with an empty model")
for index = 1, PARTS - 1 do
	newPart(index).Parent = model
	check(wholeTool(tool) == nil, `nor with {index} of its {PARTS} parts`)
end
local early = gunGrips(GUN, handle, tool).Right.Z
newPart(PARTS).Parent = model
check(wholeTool(tool) == handle, "taken with the last of them")
local grips = gunGrips(GUN, handle, tool)
check(isNumber(grips.Right.Y) and isNumber(grips.Left.Z) and isNumber(grips.Barrel.Y), "and its grips are numbers")
check(math.abs(grips.Right.Z - early) > 0.1, "a part short, the hand was somewhere else")

local short, shortHandle = newTool(GUN.Name)
local shortModel = Instance.new("Model")
shortModel.Name = "Model"
shortModel.Parent = short
newPart(1).Parent = shortModel
check(wholeTool(short) == nil, "one that never gets all its parts waits")
clock += 2.9
check(wholeTool(short) == nil, "still at 2.9 s")
clock += 0.2
check(wholeTool(short) == shortHandle, "and is taken as it is past 3 s")

isSourceHere = false
local other, otherHandle = newTool("Unknown Gun")
check(wholeTool(other) == nil, "one the game has no model of: not with its Handle alone")
local otherModel = Instance.new("Model")
otherModel.Name = "Model"
otherModel.Parent = other
newPart(1).Parent = otherModel
check(wholeTool(other) == otherHandle, "taken with any part")

print(`{failed} failed`)
if failed > 0 then process.exit(1) end
