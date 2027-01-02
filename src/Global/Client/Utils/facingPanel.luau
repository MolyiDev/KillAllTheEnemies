-- A sign in the world that always faces the camera, as a BillboardGui does, drawn on an unseen panel turned to it: a
-- SurfaceGui, which the engine carries as it is. A billboard is laid out anew at every size it takes on the screen, each of
-- its letters fitted and drawn again in every frame the camera moves: the lobby's four STEP IN TO PLAY were 23 of a phone's
-- 52 ms (performance/bench/LOOP.md, 2026-12-31). Here the size it is laid out at is held while the view moves, and made
-- exactly what it is drawn at once the view rests.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local frameLabel = require(script.Parent.frameLabel)

local Tune = table.freeze({
	-- After the camera's own steps, or a panel is a frame behind the view.
	PRIORITY = Enum.RenderPriority.Last.Value,
	-- The px a stud is laid out at, and how far from the drawn it may stray while the view moves, and at rest.
	LEAST_PX = 4,
	MOST_PX = 60,
	MOVING_OFF = 0.25,
	REST_OFF = 0.01,
	-- The view rests once it has moved less than this, in studs and in its look's change, for REST_SECONDS.
	STILL_STUDS = 0.02,
	STILL_LOOK = 0.001,
	REST_SECONDS = 0.25,
	THICKNESS = 0.05,
	-- A panel's front (its -Z) looks back at the camera.
	TURN = CFrame.Angles(0, math.pi, 0),
})

-- What it stands over: a place, or a part it follows (a head).
type TFoot = Vector3 | BasePart
type TPanel = { Part: Part, Foot: TFoot, Rise: number }

local facingPanel = {}

local panels: { [SurfaceGui]: TPanel } = {}
local isStepping = false
local lastView = CFrame.identity
local movedAt = -math.huge

local function placeOf(foot: TFoot): Vector3
	return if typeof(foot) == "Instance" then foot.Position else foot :: Vector3
end

local function hasMoved(view: CFrame): boolean
	return (view.Position - lastView.Position).Magnitude > Tune.STILL_STUDS
		or (view.LookVector - lastView.LookVector).Magnitude > Tune.STILL_LOOK
end

local function step()
	local camera = Workspace.CurrentCamera
	local view = camera.CFrame
	local now = os.clock()
	if hasMoved(view) then
		lastView = view
		movedAt = now
	end
	local mostOff = if now - movedAt > Tune.REST_SECONDS then Tune.REST_OFF else Tune.MOVING_OFF
	local eye, look, up = view.Position, view.LookVector, view.UpVector
	local turned = view.Rotation * Tune.TURN
	-- The screen's px a stud covers, one stud away.
	local pxAtOne = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))

	for gui, panel in panels do
		if not gui.Enabled then continue end
		local at = placeOf(panel.Foot) + up * panel.Rise
		local depth = (at - eye):Dot(look)
		if depth <= 0 or depth > gui.MaxDistance then continue end
		panel.Part.CFrame = turned + at
		local drawn = math.clamp(pxAtOne / depth, Tune.LEAST_PX, Tune.MOST_PX)
		if math.abs(gui.PixelsPerStud / drawn - 1) > mostOff then gui.PixelsPerStud = drawn end
	end
end

-- Has `gui` drawn `size` studs across and tall, its middle `rise` studs over `foot` along the camera's up. Destroyed, it
-- takes its panel with it.
function facingPanel.Carry(gui: SurfaceGui, foot: TFoot, size: Vector2, rise: number)
	local part = Instance.new("Part")
	part.Name = gui.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(size.X, size.Y, Tune.THICKNESS)
	part.CFrame = CFrame.new(placeOf(foot) + Vector3.yAxis * rise)
	part.Parent = Workspace.Terrain
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	-- As a billboard, whose own default it is.
	gui.ClipsDescendants = false
	gui.Adornee = part
	panels[gui] = { Part = part, Foot = foot, Rise = rise }
	gui.Destroying:Connect(function()
		panels[gui] = nil
		part:Destroy()
	end)
	if isStepping then return end
	isStepping = true
	RunService:BindToRenderStep("FacingPanels", Tune.PRIORITY, frameLabel("FacingPanels", step))
end

return facingPanel
