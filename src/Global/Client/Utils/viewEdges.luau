-- Whether something thin can be on the screen at all, for what is worth skipping where nobody sees it (a thread's lengths, a
-- ridge breaking out of the floor). The view's edges are read about once a frame, whoever asks. They stand SIDE wider than
-- the screen each way: what comes in on a turn is drawn again before it shows.
local Workspace = game:GetService("Workspace")

local viewEdges = {}

local Tune = table.freeze({
	-- Radians added to each half of the view, never past SIDE_MOST from its middle.
	SIDE = 0.2,
	SIDE_MOST = 1.5,
	-- Asked again within this, the last reading stands (a frame is longer).
	KEPT_SECONDS = 0.002,
})

local eye = Vector3.zero
-- Behind, left, right, under, over: each a way in from that edge.
local edges: { Vector3 } = table.create(5, Vector3.zero)
local readAt = -1

local function read(now: number)
	readAt = now
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local cframe, size = camera.CFrame, camera.ViewportSize
	local ahead, right, up = cframe.LookVector, cframe.RightVector, cframe.UpVector
	local tall = math.tan(math.rad(camera.FieldOfView) / 2)
	local over = math.min(math.atan(tall) + Tune.SIDE, Tune.SIDE_MOST)
	local across = math.min(math.atan(tall * size.X / math.max(size.Y, 1)) + Tune.SIDE, Tune.SIDE_MOST)
	eye = cframe.Position
	edges[1] = ahead
	edges[2] = ahead * math.sin(across) + right * math.cos(across)
	edges[3] = ahead * math.sin(across) - right * math.cos(across)
	edges[4] = ahead * math.sin(over) + up * math.cos(over)
	edges[5] = ahead * math.sin(over) - up * math.cos(over)
end

-- Whether the straight line between two points is off the screen: both past the same edge of the view by `reach` studs (how
-- far what is drawn along it strays from it).
function viewEdges.IsLineOff(from: Vector3, to: Vector3, reach: number): boolean
	local now = os.clock()
	if now - readAt > Tune.KEPT_SECONDS then read(now) end
	local a, b = from - eye, to - eye
	for _, edge in edges do
		if a:Dot(edge) < -reach and b:Dot(edge) < -reach then return true end
	end
	return false
end

-- Whether what stands `reach` studs round `at` is off the screen.
function viewEdges.IsOff(at: Vector3, reach: number): boolean
	return viewEdges.IsLineOff(at, at, reach)
end

return viewEdges
