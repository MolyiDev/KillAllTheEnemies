-- A held weapon's Handle once all of the weapon is here, nil until then. The server's Tool comes to a client a few
-- instances at a time, its Handle first: a gun measured with none of its model yet has a box of no size, its grips are
-- NaN, and both arms and the gun stood nowhere for as long as it was held (seen live, 2026-12-28).
-- Whatever measures a held Tool, or lists its parts, once and keeps it, asks here for its Handle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local wornLooks = require(script.Parent.wornLooks)

-- One still short of parts after this long is taken as it is: a weapon held wrong is better than none.
local PATIENCE = 3

-- How many parts the model of each Tool's name has, read once.
local needed: { [string]: number } = {}
local whole: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
local firstSeen: { [Tool]: number } = setmetatable({}, { __mode = "k" }) :: any

local function partsNeeded(name: string): number?
	local known = needed[name]
	if known then return known end
	local gun = GunsCore.FromToolName(name)
	local source = if gun then GunsCore.GetModel(gun) else nil
	if not source then return nil end
	local count = 0
	for _, item in source:GetDescendants() do
		if item:IsA("BasePart") then
			count += 1
		end
	end
	needed[name] = count
	return count
end

return function(tool: Tool): BasePart?
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil end
	if whole[tool] then return handle end

	local count = 0
	for _, item in wornLooks.ToolDescendants(tool) do
		if item:IsA("BasePart") and item ~= handle then
			count += 1
		end
	end
	if count == 0 then return nil end

	local wanted = partsNeeded(tool.Name)
	if wanted and count < wanted then
		local now = os.clock()
		local since = firstSeen[tool] or now
		firstSeen[tool] = since
		if now - since < PATIENCE then return nil end
	end
	whole[tool] = true
	return handle
end
