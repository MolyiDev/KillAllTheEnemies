-- The walls round a hole open in the map's floor (the drills', boreHoles; the Mythic Chest's, StallController/Pieces). What
-- shuts such a hole stays solid, only hidden, so a body over it would stand on air: nobody walks onto an open one, and this
-- player's body, if over it all the same (it opened under them, or they flew in), is slid out before the walls go up.
-- This client's only, as its body's physics is.
local Workspace = game:GetService("Workspace")
local bodyFit = require(script.Parent.Parent.Parent.GlobalClient.Utils.bodyFit)

local holeWalls = {}

local Tune = table.freeze({
	-- Higher than a jump.
	HIGH = 9,
	THICK = 0.4,
	-- A body with its feet within FEET of the floor is slid out at SLIDE studs a second, until its middle is CLEAR past the
	-- walls. CLEAR and ROOT_HEIGHT (a root's middle over its feet) are at an avatar's own size (bodyFit).
	FEET = 1,
	SLIDE = 40,
	CLEAR = 1.1,
	ROOT_HEIGHT = 3,
})

local SIDES = table.freeze({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis })

export type TWalls = {
	-- The hole's middle on the floor, and how far from it the walls stand.
	Frame: CFrame,
	Half: number,
	-- The walls while they are up.
	Parts: { BasePart },
}

local selfRoot: BasePart? = nil
-- The holes nobody may stand on now.
local kept: { [TWalls]: true } = {}

local function setUp(walls: TWalls, isUp: boolean)
	if isUp == (#walls.Parts > 0) then return end
	for _, part in walls.Parts do
		part:Destroy()
	end
	table.clear(walls.Parts)
	if not isUp then return end
	for side = 0, 3 do
		local part = Instance.new("Part")
		part.Name = "HoleWall"
		part.Size = Vector3.new(walls.Half * 2, Tune.HIGH, Tune.THICK)
		part.Transparency = 1
		part.Anchored = true
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = walls.Frame * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(0, Tune.HIGH / 2, walls.Half)
		part.Parent = Workspace
		walls.Parts[side + 1] = part
	end
end

-- Whether `at` is over a hole kept besides `walls`, or within `clear` of its walls.
local function isOverAnother(walls: TWalls, at: Vector3, clear: number): boolean
	for other in kept do
		if other == walls then continue end
		local from = other.Frame:PointToObjectSpace(at)
		if math.max(math.abs(from.X), math.abs(from.Z)) < other.Half + clear then return true end
	end
	return false
end

-- The way out for a body at `from` (in the hole's space) to `reach` from its middle: to the nearest side that is not over
-- another open hole, which would only send it back (nowhere, with every side over one).
local function wayOut(walls: TWalls, from: Vector3, reach: number, clear: number): Vector3
	local best, bestFar = Vector3.zero, math.huge
	for _, side in SIDES do
		local far = reach - from:Dot(side)
		if far < bestFar and not isOverAnother(walls, walls.Frame * (from + side * far), clear) then
			best, bestFar = side * far, far
		end
	end
	return best
end

-- Slides this player's body on out of the hole if it stands on it. Whether it is over it still, standing or in the air; never a
-- body something holds (a pod's seat, down).
local function slideOut(walls: TWalls, dt: number): boolean
	local root = selfRoot
	if not root or root.Anchored then return false end
	local scale = bodyFit.Of(root)
	local clear = Tune.CLEAR * scale
	-- Walls that are up keep out whoever leans on them; walls about to go up need the whole body out of their way.
	local reach = if #walls.Parts > 0 then walls.Half else walls.Half + clear
	local from = walls.Frame:PointToObjectSpace(root.Position)
	if math.max(math.abs(from.X), math.abs(from.Z)) >= reach then return false end
	local feet = from.Y - Tune.ROOT_HEIGHT * scale
	if from.Y < 0 or feet > Tune.HIGH then return false end
	if feet > Tune.FEET then return true end

	local way = wayOut(walls, from, walls.Half + clear, clear)
	if way == Vector3.zero then return true end
	local far = way.Magnitude
	local step = math.min(Tune.SLIDE * dt, far)
	root.CFrame += walls.Frame:VectorToWorldSpace(way / far * step)

	-- Out: the walls go up in this frame. A frame later, whoever keeps walking at the hole is over it again.
	return step < far
end

-- This player's own body, nil while they have none.
function holeWalls.SetBody(root: BasePart?)
	selfRoot = root
end

-- The walls, down, of a hole whose middle on the floor is `frame`, `half` studs from it.
function holeWalls.New(frame: CFrame, half: number): TWalls
	return { Frame = frame, Half = half, Parts = {} }
end

-- Once a frame: up while the hole `isOpen` with nothing standing in it, but never round this player, who is let out first.
function holeWalls.Step(walls: TWalls, isOpen: boolean, dt: number)
	if isOpen then
		kept[walls] = true
	else
		kept[walls] = nil
	end
	setUp(walls, isOpen and not slideOut(walls, dt))
end

-- Its hole is gone.
function holeWalls.Drop(walls: TWalls)
	kept[walls] = nil
	setUp(walls, false)
end

return holeWalls
