--!nonstrict
-- The pad's marker: the game's own corner brackets (Components.Brackets: white, its bend and its legs) with only the
-- line made thick, one set that travels to whatever the pad has selected (GuiService.SelectedObject). It replaces the
-- target's own thin set, hidden while the marker is on it, standing exactly where it stood; a target with none is
-- framed where its brackets would stand under the hand, and a top bar icon on the panel it draws, not its hit box.
-- It is the only mark on the selection: the engine's own box is turned off (GamepadController).
--
-- The juice (UI.md 5m): the corners on the side it heads for move on a quicker spring than the trailing ones, so it
-- stretches toward where it goes and snaps shut there; it arrives from outside, closing in as it lights; it breathes at
-- rest; A pinches it and letting go throws it back out past its place with a ring off the target; leaving, it lingers
-- across a gap, then drifts out as its light goes. In its own ScreenGui, so its every-frame writes lay out nothing else.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer

local BRACKET = Components.BRACKET
-- In design px at 1080 unless said otherwise. The brackets' own look, bend and legs, with only the line made thick:
-- while the marker is on a target, the target's own thin set is hidden and these stand where it stood.
local Look = table.freeze({
	THICKNESS = 3.5,
	MIN_THICKNESS = 2,
	CORE_TRANSPARENCY = 0.02,
	RADIUS = BRACKET.RADIUS,
	-- The window a leg is seen through reaches this far past the line's end, so a stroke ending on a fraction of a
	-- pixel is not shaved off (Components.Brackets' slack).
	SLACK = 2,
	-- A leg is the target's own (its brackets' corner window, less the slack), or the brackets' rest length where it
	-- has none or they have closed into an outline (a picked thing), at most this share of the shorter side then.
	LEG = BRACKET.LENGTH,
	LEG_SHARE = 0.34,
	CLOSED_SHARE = 0.45,
	-- Off a target with no brackets of its own: where its brackets would stand under the hand. A top bar icon's are
	-- unscaled px, off the panel it draws.
	GAP = BRACKET.OUTSET + BRACKET.OPEN,
	TOPBAR_GAP = BRACKET.OUTSET,
	-- Inside a list's edge, a side the list cuts is framed this far in, so no corner hangs out of the list.
	LIST_CLEARANCE = 6,
	ECHO_THICKNESS = 2.5,
})
local Motion = table.freeze({
	-- The corners' spring (s, damping): it overshoots a little and settles. A leading corner's period is shortened by
	-- STRETCH of its lead, never under a quarter.
	PERIOD = 0.2,
	DAMPING = 0.68,
	STRETCH = 0.55,
	-- Substeps keep the spring stable however long a frame is.
	SUBSTEP = 1 / 240,
	MAX_DT = 1 / 20,
	-- It arrives this far out and closes in while it lights (a time constant, 95% after 3 of it).
	ARRIVE_OUT = 14,
	LIGHT_TAU = 0.05,
	-- Off a target, it waits this long in case the hand lands on the next, then drifts out this far as its light goes.
	LINGER = 0.14,
	LEAVE = 0.2,
	DRIFT = 10,
	-- At rest it breathes this far out and back over this long.
	BREATH = 1.5,
	BREATH_SECONDS = 1.4,
	-- A held A pinches it this far in; let go, the pinch springs back past nothing, throwing the corners out.
	PINCH = 4,
	PINCH_PERIOD = 0.16,
	PINCH_DAMPING = 0.42,
	PINCH_RELEASE_SPEED = -60,
	-- The ring thrown off the target as A is let go: how far it grows and how long it takes.
	ECHO_REACH = 18,
	ECHO_SECONDS = 0.36,
	-- Values this close to home are home: a still marker writes nothing.
	SNAP = 0.02,
})

type TCorner = {
	Window: Frame,
	Core: Frame,
	CoreStroke: UIStroke,
	Bend: UICorner,
	Position: Vector2,
	Velocity: Vector2,
	-- What was last written, so a still corner writes nothing.
	Shown: Vector2,
	ShownLeg: number,
}

local PadMarker = {}

-- Called with the new target each time the marker glides onto another: the owner's tick (a sound, a rumble).
PadMarker.Moved = nil :: ((target: GuiObject) -> ())?

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PadMarker"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Enabled = false
-- What the marker's pieces stand in. AbsolutePosition is one space for every layer, but a Position is from its own
-- layer's corner, which sits higher in a layer that ignores Roblox's top bar: every piece is placed off this frame's
-- AbsolutePosition, so the marker lands on its target whatever either layer's insets are.
local root = Instance.new("Frame")
root.Name = "Root"
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Parent = screenGui

local corners: { TCorner } = table.create(4)
-- The outward direction of each corner: top left, top right, bottom left, bottom right.
local OUTWARD = table.freeze({
	Vector2.new(-1, -1),
	Vector2.new(1, -1),
	Vector2.new(-1, 1),
	Vector2.new(1, 1),
})

local function outline(parent: Instance, anchor: Vector2, name: string): (Frame, UIStroke, UICorner)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = anchor
	frame.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Look.RADIUS)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	frame.Parent = parent
	return frame, stroke, corner
end

for index, outward in OUTWARD do
	local anchor = Vector2.new(if outward.X > 0 then 1 else 0, if outward.Y > 0 then 1 else 0)
	local window = Instance.new("Frame")
	window.Name = `Corner{index}`
	window.AnchorPoint = anchor
	window.BackgroundTransparency = 1
	window.ClipsDescendants = true
	local core, coreStroke, bend = outline(window, anchor, "Core")
	window.Parent = root
	corners[index] = {
		Window = window,
		Core = core,
		CoreStroke = coreStroke,
		Bend = bend,
		Position = Vector2.zero,
		Velocity = Vector2.zero,
		Shown = Vector2.new(math.huge, math.huge),
		ShownLeg = -1,
	}
end

local echo, echoStroke = outline(root, Vector2.new(0.5, 0.5), "Echo")
echo.Visible = false
echo.ZIndex = 0

-- The target and what was found about it when it became one: the face it draws (a top bar icon's panel, not its
-- larger hit box), the brackets it wears and one of their corners (whose size is their leg), and the list that clips
-- it.
local target: GuiObject? = nil
local targetFace: GuiObject? = nil
local targetBrackets: Frame? = nil
local targetLeg: Frame? = nil
-- The target's own brackets while they are hidden under the marker.
local hiddenBrackets: Frame? = nil
local targetList: ScrollingFrame? = nil
-- The last box framed (absolute px, outer corners), kept while it leaves.
local boxMin, boxMax = Vector2.zero, Vector2.zero
local isShown = false
local light = 0
local lostAt = -math.huge
local leaveAt = -math.huge
local pinch, pinchVelocity = 0, 0
local isPinched = false
local echoAt = -math.huge
local echoMin, echoMax = Vector2.zero, Vector2.zero
local unit = 1
local thickness = Look.THICKNESS
local shownLight = -1
local shownThickness = -1

-- The first Frame named Brackets in `gui`, breadth first and a few levels down: the set it wears, not one inside a
-- child of a child of a list.
local function findBrackets(gui: GuiObject): Frame?
	local level: { Instance } = { gui }
	for _ = 1, 4 do
		local nextLevel: { Instance } = {}
		for _, node in level do
			for _, child in node:GetChildren() do
				if child.Name == "Brackets" and child:IsA("Frame") then return child end
				if child:IsA("GuiObject") then table.insert(nextLevel, child) end
			end
		end
		level = nextLevel
		if #level == 0 then break end
	end

	return nil
end

-- Whether `gui` is drawn: it and every GuiObject over it visible, up to an enabled ScreenGui in the player's gui.
local function isDrawn(gui: GuiObject): boolean
	local node: Instance? = gui
	while node and node:IsA("GuiObject") do
		if not node.Visible then return false end
		node = node.Parent
	end

	return node ~= nil and node:IsA("ScreenGui") and node.Enabled and node.Parent ~= nil
end

-- A top bar icon is selected by its hit box (TopbarPlus's ClickRegion, in IconButton > Menu > IconSpot), wider than
-- the panel it draws (Topbar's skin, mounted in IconButton, its Body inset in the icon): the marker frames the panel.
local function faceOf(gui: GuiObject): GuiObject
	if gui.Name ~= "ClickRegion" then return gui end
	local button = gui:FindFirstAncestor("IconButton")
	local skin = if button then button:FindFirstChild("Skin") else nil
	local body = if skin then skin:FindFirstChild("Body") else nil

	return if body and body:IsA("GuiObject") then body else gui
end

-- Shows the target's own brackets again (the marker has left them, or they are being swapped for another's).
local function showOwnBrackets()
	local brackets = hiddenBrackets
	hiddenBrackets = nil
	if brackets then brackets.Visible = true end
end

local function adopt(gui: GuiObject)
	showOwnBrackets()
	target = gui
	targetFace = faceOf(gui)
	targetBrackets = findBrackets(targetFace :: GuiObject)
	targetLeg = if targetBrackets then targetBrackets:FindFirstChildWhichIsA("Frame") else nil
	-- A top bar icon stands in TopbarPlus's Menu, a ScrollingFrame that is no list: its frame is not cut to it.
	targetList = if targetFace == gui then gui:FindFirstAncestorWhichIsA("ScrollingFrame") else nil
	-- One over the target's layer: over it, and under any window opened on top of it.
	local layer = gui:FindFirstAncestorWhichIsA("LayerCollector")
	if layer and layer:IsA("ScreenGui") then screenGui.DisplayOrder = layer.DisplayOrder + 1 end
end

-- The box the marker's outer corners stand on for the target, in absolute px; nil when none of it is to be seen.
local function frameOf(gui: GuiObject): (Vector2?, Vector2?)
	local brackets = targetBrackets
	local face = targetFace or gui
	local low, high
	-- Hidden by the marker itself, so their Visible says nothing: only whether they are still there.
	if brackets and brackets.Parent then
		low = brackets.AbsolutePosition
		high = low + brackets.AbsoluteSize
	else
		local gap = if face ~= gui then Look.TOPBAR_GAP else Look.GAP * unit
		low = face.AbsolutePosition - Vector2.new(gap, gap)
		high = face.AbsolutePosition + face.AbsoluteSize + Vector2.new(gap, gap)
	end

	local list = targetList
	if list then
		local clearance = Look.LIST_CLEARANCE * unit
		local top = list.AbsolutePosition + Vector2.new(clearance, clearance)
		local bottom = list.AbsolutePosition + list.AbsoluteSize - Vector2.new(clearance, clearance)
		low = low:Max(top)
		high = high:Min(bottom)
	end
	if high.X - low.X < 4 or high.Y - low.Y < 4 then return nil, nil end

	return low, high
end

local function cornerGoal(index: number, low: Vector2, high: Vector2): Vector2
	local outward = OUTWARD[index]
	return Vector2.new(if outward.X > 0 then high.X else low.X, if outward.Y > 0 then high.Y else low.Y)
end

-- Every corner put `out` px off the box, at rest: how it arrives.
local function place(low: Vector2, high: Vector2, out: number)
	for index, corner in corners do
		corner.Position = cornerGoal(index, low, high) + OUTWARD[index] * out
		corner.Velocity = Vector2.zero
	end
end

local function stepSpring(corner: TCorner, goal: Vector2, period: number, dt: number)
	local omega = 2 * math.pi / period
	local steps = math.max(1, math.ceil(dt / Motion.SUBSTEP))
	local h = dt / steps
	local position, velocity = corner.Position, corner.Velocity
	for _ = 1, steps do
		local accel = (goal - position) * (omega * omega) - velocity * (2 * Motion.DAMPING * omega)
		velocity += accel * h
		position += velocity * h
	end
	if (goal - position).Magnitude < Motion.SNAP and velocity.Magnitude < Motion.SNAP then
		position, velocity = goal, Vector2.zero
	end
	corner.Position, corner.Velocity = position, velocity
end

local function stepPinch(dt: number)
	local goal = if isPinched then 1 else 0
	local omega = 2 * math.pi / Motion.PINCH_PERIOD
	local steps = math.max(1, math.ceil(dt / Motion.SUBSTEP))
	local h = dt / steps
	for _ = 1, steps do
		pinchVelocity += ((goal - pinch) * omega * omega - pinchVelocity * 2 * Motion.PINCH_DAMPING * omega) * h
		pinch += pinchVelocity * h
	end
	if math.abs(goal - pinch) < 0.001 and math.abs(pinchVelocity) < 0.01 then
		pinch, pinchVelocity = goal, 0
	end
end

local function write(leg: number)
	if light ~= shownLight then
		shownLight = light
		local core = 1 - (1 - Look.CORE_TRANSPARENCY) * light
		for _, corner in corners do
			corner.CoreStroke.Transparency = core
		end
	end

	local slack = Look.SLACK
	if thickness ~= shownThickness then
		shownThickness = thickness
		local radius = UDim.new(0, math.max(2, math.round(Look.RADIUS * unit)))
		for _, corner in corners do
			corner.CoreStroke.Thickness = thickness
			corner.Bend.CornerRadius = radius
			corner.ShownLeg = -1
		end
	end

	local origin = root.AbsolutePosition
	for index, corner in corners do
		local outward = OUTWARD[index]
		local at = Vector2.new(math.round(corner.Position.X - origin.X), math.round(corner.Position.Y - origin.Y))
		if at ~= corner.Shown then
			corner.Shown = at
			corner.Window.Position = UDim2.fromOffset(at.X + outward.X * slack, at.Y + outward.Y * slack)
		end
		if leg == corner.ShownLeg then continue end
		corner.ShownLeg = leg
		corner.Window.Size = UDim2.fromOffset(leg + slack, leg + slack)
		local anchor = corner.Window.AnchorPoint
		local inset = UDim2.fromOffset(-outward.X * (thickness + slack), -outward.Y * (thickness + slack))
		corner.Core.Position = UDim2.fromScale(anchor.X, anchor.Y) + inset
		corner.Core.Size = UDim2.fromOffset(2 * leg, 2 * leg)
	end
end

local function stepEcho(now: number)
	local t = (now - echoAt) / Motion.ECHO_SECONDS
	if t >= 1 then
		if echo.Visible then echo.Visible = false end
		return
	end

	local grow = Motion.ECHO_REACH * unit * (1 - (1 - t) ^ 3)
	local low, high = echoMin - Vector2.new(grow, grow), echoMax + Vector2.new(grow, grow)
	echo.Visible = true
	local origin = root.AbsolutePosition
	echo.Position = UDim2.fromOffset((low.X + high.X) / 2 - origin.X, (low.Y + high.Y) / 2 - origin.Y)
	echo.Size = UDim2.fromOffset(high.X - low.X - 2 * thickness, high.Y - low.Y - 2 * thickness)
	echoStroke.Thickness = math.max(1, Look.ECHO_THICKNESS * unit)
	echoStroke.Transparency = 0.15 + 0.85 * t * t
end

local function hide()
	showOwnBrackets()
	target = nil
	isShown = false
	light = 0
	screenGui.Enabled = false
end

local function step(dt: number)
	local now = os.clock()
	dt = math.min(dt, Motion.MAX_DT)
	unit = math.clamp(Workspace.CurrentCamera.ViewportSize.Y / Theme.DESIGN_HEIGHT, Theme.MIN_SCALE, Theme.MAX_SCALE)
	thickness = math.max(Look.MIN_THICKNESS, math.round(Look.THICKNESS * unit))

	local selected = GuiService.SelectedObject
	-- A target not framed yet is tried again each frame: a screen's first card grows in from nothing, too small to frame
	-- in the frame the selection lands on it.
	if selected and (selected ~= target or not isShown) and selected:IsA("GuiObject") and isDrawn(selected) then
		local wasShown = isShown and target ~= nil and isDrawn(target :: GuiObject)
		adopt(selected)
		local low, high = frameOf(selected)
		if low and high then
			if not wasShown then
				-- Fresh: from outside, closing in as it lights.
				place(low, high, Motion.ARRIVE_OUT * unit)
				light = if isShown then light else 0
			elseif PadMarker.Moved then
				PadMarker.Moved(selected)
			end
			isShown = true
			lostAt = math.huge
			screenGui.Enabled = true
		end
	end

	local current = target
	if not isShown or not current then
		if screenGui.Enabled then screenGui.Enabled = false end
		return
	end
	-- What it framed went (its window shut, a page changed): it goes with it, in the same frame.
	if not current.Parent or not isDrawn(current) then
		hide()
		return
	end

	local isHeld = selected == current
	if not isHeld and lostAt == math.huge then
		lostAt = now
		leaveAt = now + Motion.LINGER
		isPinched = false
		-- Its own come back as the marker drifts off them.
		showOwnBrackets()
	end
	local own = targetBrackets
	if isHeld and own and own ~= hiddenBrackets and own.Parent then
		hiddenBrackets = own
		own.Visible = false
	end

	local low, high = frameOf(current)
	if low and high then
		boxMin, boxMax = low, high
	elseif isHeld then
		hide()
		return
	end

	stepPinch(dt)
	local out = Motion.BREATH * unit * (0.5 - 0.5 * math.cos(now * 2 * math.pi / Motion.BREATH_SECONDS))
	out -= Motion.PINCH * unit * pinch
	if isHeld then
		light += (1 - light) * (1 - math.exp(-dt / Motion.LIGHT_TAU))
		if 1 - light < 0.01 then light = 1 end
	elseif now >= leaveAt then
		local t = math.min((now - leaveAt) / Motion.LEAVE, 1)
		out += Motion.DRIFT * unit * (1 - (1 - t) ^ 2)
		local left = 1 - t
		light = left * left * left
		if t >= 1 then
			hide()
			return
		end
	end

	local min, max = boxMin, boxMax
	local shorter = math.min(max.X - min.X, max.Y - min.Y)
	local legCorner = targetLeg
	local ownLeg = if legCorner and legCorner.Parent then legCorner.AbsoluteSize.X - Look.SLACK * unit else 0
	local leg = if ownLeg > 0 and ownLeg < Look.CLOSED_SHARE * shorter
		then ownLeg
		else math.min(math.max(Look.LEG * unit, 6), Look.LEG_SHARE * shorter + thickness)
	leg = math.round(leg)

	-- Which way the box's middle is heading, for the corners that lead.
	local middle = (min + max) / 2
	local shownMiddle = Vector2.zero
	for _, corner in corners do
		shownMiddle += corner.Position
	end
	shownMiddle /= 4
	local heading = middle - shownMiddle
	local headingUnit = if heading.Magnitude > 1 then heading.Unit else Vector2.zero
	for index, corner in corners do
		local goal = cornerGoal(index, min, max) + OUTWARD[index] * out
		local lead = math.clamp(OUTWARD[index].Unit:Dot(headingUnit), 0, 1)
		local period = Motion.PERIOD * math.max(1 - Motion.STRETCH * lead, 0.25)
		stepSpring(corner, goal, period, dt)
	end

	write(leg)
	stepEcho(now)
end

-- The press as the pad's A goes down and comes up on the target: a pinch while held, and on the let go the corners
-- thrown out past their place and a ring off the target.
local function press(isDown: boolean)
	if not isShown or not target or GuiService.SelectedObject ~= target then
		isPinched = false
		return
	end
	if isDown then
		isPinched = true
		return
	end
	if not isPinched then return end

	isPinched = false
	pinchVelocity = Motion.PINCH_RELEASE_SPEED
	echoAt = os.clock()
	echoMin, echoMax = boxMin, boxMax
end

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.ButtonA then press(true) end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.ButtonA then press(false) end
end)

screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
RunService.PreRender:Connect(frameLabel("PadMarker", step))

return PadMarker
