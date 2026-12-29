-- What a giant is to run into while he is up (his body, GiantCore.BODY_RADIUS), and what of his stands in the floor (a prism, a
-- slab): the crowd's paths go round it (navFoot, nothing is baked) and players meet a wall nobody sees and no ray finds.
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local navFoot = require(ServerScriptService.Server.Utils.navFoot)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)

local Wall = {}

-- How far under his hands' height it reaches: the lava lies lower, and nobody goes in under it.
local DEEP = 10

export type TWall = { Nodes: { number }, Body: BasePart }

-- `radius` round `root` and `tall` over it; his body's when nil. `isPlayers`: the crowd walks through it.
function Wall.Stand(root: vector, radius: number?, tall: number?, isPlayers: boolean?): TWall
	local wide = radius or GiantCore.BODY_RADIUS
	local height = (tall or GiantCore.BODY_HEIGHT) + DEEP
	local body = Instance.new("Part")
	body.Name = "GiantBody"
	body.Shape = Enum.PartType.Cylinder
	body.Size = Vector3.new(height, wide * 2, wide * 2)
	-- A cylinder lies along its X.
	body.CFrame = CFrame.new(root.x, root.y + height / 2 - DEEP, root.z) * CFrame.Angles(0, 0, math.pi / 2)
	body.Anchored = true
	body.CanQuery = false
	body.CanTouch = false
	body.CastShadow = false
	body.Transparency = 1
	body.Parent = Workspace

	return { Nodes = if isPlayers then {} else navFoot.Wall(root, wide), Body = body }
end

function Wall.Free(wall: TWall)
	navFoot.Free(wall.Nodes)
	wall.Body:Destroy()
end

return Wall
