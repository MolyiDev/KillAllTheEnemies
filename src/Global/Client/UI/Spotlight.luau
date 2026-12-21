-- A story's spotlight on one button in its own place (the tutorial's, ported from Ballarc's, its PlanTutorial.md 4.3):
-- the screen dimmed everywhere but the target, a ring pulsing round the hole in the speaker's colour, the key to press
-- lettered under it, and squares marching from the speaker's face to it. The hole is one Frame the target's size wearing
-- a huge UIStroke in the dim's colour, so the dim covers all but the target and the target stays pressable through it.
-- It irises down from the whole screen onto the target and back out, never pops, and glides from one target to the
-- next. Drawing only: its owner says what to light. A target is a GuiObject or a world point (a square round where it
-- falls on the screen). Stepped on UiClock (UI.md, "UI time is UiClock") while it is up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

export type TTarget = GuiObject | () -> Vector3?

export type TSpotlight = {
	-- Lights `target`, ringed in `color`, `word` written under it (the key: "PRESS V").
	Focus: (target: TTarget, color: Color3, word: string?) -> (),
	-- The squares run from the middle of this GuiObject (the speaker's face) to the target while it is on screen; nil
	-- hides them.
	SetLineFrom: (from: GuiObject?) -> (),
	-- Grows the ring and the word: the press is overdue.
	SetUrgent: (isUrgent: boolean) -> (),
	-- Irises back out.
	Clear: () -> (),
	-- Gone: now, or once its iris is out if it is irising out (Clear).
	Destroy: () -> (),
}

local Tune = table.freeze({
	-- In the run, a cold night blue: the house lights down.
	DIM = Color3.fromRGB(8, 10, 26),
	DIM_TRANSPARENCY = 0.42,
	-- The iris's spring (Hz, damping): about a fifth of a second onto the target, a little overshoot; and back out once
	-- the button is taken, slower and with none (half open in 0.2 s, the dim gone by 0.7 s), so the light lets go of it
	-- rather than snapping off.
	IRIS_HZ = 3.6,
	IRIS_DAMPING = 0.72,
	LEAVE_HZ = 1.4,
	LEAVE_DAMPING = 1,
	URGENT_HZ = 4,
	URGENT_DAMPING = 0.6,
	-- Sizes in px at 1080: a world target's hole, the room round a target, the ring and its breath.
	WORLD_HOLE = 220,
	PAD = 10,
	RING = 4,
	RING_PULSE_HZ = 2.2,
	DOT = 8,
	DOT_GAP = 22,
	DOT_SPEED = 80,
	WORD = 30,
	WORD_GAP = 22,
	URGENT_SCALE = 1.3,
	STROKE = 6000,
	-- A target lost for less than this keeps its hole: a FadeGroup hides its content for a frame as it moves it out of
	-- its CanvasGroup (the HUD's kept column at the end of its fade in), and one frame of goal 0 flung the iris open
	-- most of the way to the screen's edges and back.
	MISS_GRACE = 0.2,
})

local WHITE = Color3.new(1, 1, 1)

type TSpring = { X: number, V: number, Goal: number, Hz: number, Damping: number }

local function spring(hz: number, damping: number): TSpring
	return { X = 0, V = 0, Goal = 0, Hz = hz, Damping = damping }
end

local function stepSpring(s: TSpring, dt: number)
	local w = s.Hz * 2 * math.pi
	-- Semi-implicit Euler in small steps: a 24 Hz UI clock would overshoot a stiff spring in one.
	local steps = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / steps
	for _ = 1, steps do
		s.V += (w * w * (s.Goal - s.X) - 2 * s.Damping * w * s.V) * h
		s.X += s.V * h
	end
end

local function settled(s: TSpring): boolean
	return math.abs(s.X - s.Goal) < 1e-3 and math.abs(s.V) < 1e-3
end

-- `origin` is the gui's own top left in AbsolutePosition space: every GuiObject's AbsolutePosition shares that space
-- whatever its gui's insets, so taking it off is exact.
local function rectOf(target: TTarget, unit: number, origin: Vector2): (Vector2?, Vector2?)
	if typeof(target) == "Instance" then
		if not target.Parent then return nil, nil end
		local node: Instance? = target
		while node and node:IsA("GuiObject") do
			if not node.Visible then return nil, nil end
			node = node.Parent
		end
		return target.AbsolutePosition - origin, target.AbsoluteSize
	end
	local point = (target :: () -> Vector3?)()
	if not point then return nil, nil end
	local screen, isOnScreen = Workspace.CurrentCamera:WorldToViewportPoint(point)
	if not isOnScreen then return nil, nil end
	local side = Tune.WORLD_HOLE * unit
	return Vector2.new(screen.X - side / 2, screen.Y - side / 2), Vector2.new(side, side)
end

-- How far a line from the middle of a box (half its size) runs along `direction` (a unit) before it leaves the box.
local function edgeDistance(half: Vector2, direction: Vector2): number
	local alongX = if math.abs(direction.X) > 1e-6 then half.X / math.abs(direction.X) else math.huge
	local alongY = if math.abs(direction.Y) > 1e-6 then half.Y / math.abs(direction.Y) else math.huge
	return math.min(alongX, alongY)
end

local Spotlight = {}

-- A spotlight in a ScreenGui of its own at `order` (over the HUD and a scene's letterbox, under the lines spoken).
function Spotlight.New(order: number): TSpotlight
	local screen = Instance.new("ScreenGui")
	screen.Name = "Spotlight"
	screen.DisplayOrder = order
	screen.ResetOnSpawn = false
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false

	local origin = Instance.new("Frame")
	origin.Name = "Origin"
	origin.BackgroundTransparency = 1
	origin.Size = UDim2.fromOffset(0, 0)
	origin.Parent = screen

	local hole = Instance.new("Frame")
	hole.Name = "Hole"
	hole.BackgroundTransparency = 1
	hole.Parent = screen
	local dim = Instance.new("UIStroke")
	dim.Color = Tune.DIM
	dim.Thickness = Tune.STROKE
	dim.Transparency = 1
	dim.LineJoinMode = Enum.LineJoinMode.Miter
	dim.Parent = hole

	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	ring.ZIndex = 2
	ring.Parent = screen
	local ringStroke = Instance.new("UIStroke")
	ringStroke.LineJoinMode = Enum.LineJoinMode.Miter
	ringStroke.Parent = ring

	-- The word, lettered in the ring's colour (UI/Lettered), sized by the screen and the urgency through its scale.
	local word = Instance.new("Frame")
	word.Name = "Word"
	word.AnchorPoint = Vector2.new(0.5, 0)
	word.AutomaticSize = Enum.AutomaticSize.X
	word.BackgroundTransparency = 1
	word.ZIndex = 3
	word.Parent = screen
	local wordScale = Instance.new("UIScale")
	wordScale.Parent = word
	local drawnAlpha = 1
	local unmountWord, wordText, wordColor, wordAlpha, lettered = vide.root(function()
		local text = vide.source("")
		local tint = vide.source(WHITE)
		local alpha = vide.source(drawnAlpha)
		local made = Lettered.Words({
			Text = text,
			Size = Tune.WORD,
			Color = tint,
			TextTransparency = alpha,
			ZIndex = 3,
		})
		made.Parent = word
		return text, tint, alpha, made
	end)

	local dots: { Frame } = {}
	local function dotAt(index: number): Frame
		local existing = dots[index]
		if existing then return existing end
		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BorderSizePixel = 0
		dot.ZIndex = 2
		dot.Parent = screen
		dots[index] = dot
		return dot
	end

	local target: TTarget? = nil
	local color = WHITE
	local lineFrom: GuiObject? = nil
	local iris = spring(Tune.IRIS_HZ, Tune.IRIS_DAMPING)
	local urgent = spring(Tune.URGENT_HZ, Tune.URGENT_DAMPING)
	local isLeaving = false
	local isStepping = false
	local lastPosition, lastSize = Vector2.zero, Vector2.zero
	local drawnPosition, drawnSize = Vector2.zero, Vector2.zero
	-- Moved on while lit: the iris closes from the old hole instead of the open screen, so it glides.
	local isGliding = false
	local glidePosition, glideSize = Vector2.zero, Vector2.zero
	local clock = 0
	-- The target the last rect was taken from, and since when (clock) it has not been found.
	local measured: TTarget? = nil
	local missedAt: number? = nil
	local lastAt: number? = nil
	local isDead = false
	-- Destroyed while irising out: it goes once the iris is out.
	local isDestroyWanted = false

	local function hideDots(from: number)
		for index = from, #dots do
			dots[index].Visible = false
		end
	end

	local function step(at: number): boolean
		if isDead then return false end
		local dt = if lastAt then math.clamp(at - lastAt, 0, 0.1) else 0
		lastAt = at
		clock += dt
		stepSpring(iris, dt)
		stepSpring(urgent, dt)
		local viewport = screen.AbsoluteSize
		local unit = viewport.Y / 1080
		local scale = 1 + urgent.X * (Tune.URGENT_SCALE - 1)
		local originAt = origin.AbsolutePosition

		local current = target
		if current then
			local position, size = rectOf(current, unit, originAt)
			if position and size then
				lastPosition, lastSize = position, size
				measured, missedAt = current, nil
				if not isLeaving then iris.Goal = 1 end
			elseif not isLeaving then
				-- Off the screen for now (a hidden piece): opened until it is back, past a moment's blink.
				missedAt = missedAt or clock
				if measured ~= current or clock - (missedAt :: number) >= Tune.MISS_GRACE then iris.Goal = 0 end
			end
		end

		local pad = Tune.PAD * unit * scale
		local tightPosition = lastPosition - Vector2.new(pad, pad)
		local tightSize = lastSize + Vector2.new(pad, pad) * 2
		local share = math.clamp(iris.X, 0, 1.1)
		local openPosition = if isGliding then glidePosition else -viewport * 0.1
		local openSize = if isGliding then glideSize else viewport * 1.2
		local position = openPosition:Lerp(tightPosition, share)
		local size = openSize:Lerp(tightSize, share)
		drawnPosition, drawnSize = position, size

		-- The ring breathes and the hole with it: both draw out from one box, so the dim's edge stays under the ring.
		local pulse = 0.5 + 0.5 * math.sin(clock * Tune.RING_PULSE_HZ * math.pi * 2)
		local grow = (2 + 4 * pulse) * unit * scale
		local boxPosition = UDim2.fromOffset(math.round(position.X - grow), math.round(position.Y - grow))
		local boxSize = UDim2.fromOffset(math.round(size.X + grow * 2), math.round(size.Y + grow * 2))
		hole.Position, hole.Size = boxPosition, boxSize
		ring.Position, ring.Size = boxPosition, boxSize
		local dimShare = if isGliding then 1 else math.clamp(share, 0, 1)
		dim.Transparency = 1 - (1 - Tune.DIM_TRANSPARENCY) * dimShare
		ringStroke.Color = color:Lerp(WHITE, pulse * 0.5)
		ringStroke.Thickness = math.max(2, math.round(Tune.RING * unit * scale))
		ringStroke.Transparency = 1 - math.clamp(share, 0, 1)

		-- The word under the target, or over one it would fall off the screen's foot under.
		local wordScaled = math.round(Tune.WORD * unit * scale * 20) / 20 / Tune.WORD
		local wordSize = Tune.WORD * wordScaled
		local wordGap = Tune.WORD_GAP * unit * scale
		local isAbove = tightPosition.Y + tightSize.Y + (Tune.WORD_GAP + Tune.WORD) * unit * Tune.URGENT_SCALE
			> viewport.Y
		if wordScale.Scale ~= wordScaled then wordScale.Scale = wordScaled end
		-- Held inside the screen: a button at its edge (the abilities column) has its word run off it.
		local half = lettered.AbsoluteSize.X / 2 + wordGap
		local wordX = math.clamp(position.X + size.X / 2, half, math.max(half, viewport.X - half))
		word.Position = UDim2.fromOffset(
			math.round(wordX),
			math.round(if isAbove then position.Y - wordGap - wordSize else position.Y + size.Y + wordGap)
		)
		-- In tenths: the fade writes its labels ten times, not every step.
		local alpha = math.round((1 - math.clamp(share, 0, 1)) * 10) / 10
		if alpha ~= drawnAlpha then
			drawnAlpha = alpha
			wordAlpha(alpha)
		end

		-- From the speaker's face to the hole, marching toward the target, once the iris is nearly closed.
		local count = 0
		local from = lineFrom
		if from and from.Parent and from.AbsoluteSize.X > 0 and share > 0.6 then
			local startHalf = from.AbsoluteSize / 2
			local start = from.AbsolutePosition - originAt + startHalf
			local to = position + size / 2
			local delta = to - start
			if delta.Magnitude > 1 then
				local direction = delta.Unit
				local gap = Tune.DOT_GAP * unit
				local reach = delta.Magnitude - edgeDistance(size / 2, direction) - gap
				local distance = edgeDistance(startHalf, direction) + (clock * Tune.DOT_SPEED * unit) % gap
				local side = math.max(2, math.round(Tune.DOT * unit))
				while distance < reach do
					count += 1
					local dot = dotAt(count)
					local point = start + direction * distance
					dot.Position = UDim2.fromOffset(math.round(point.X), math.round(point.Y))
					dot.Size = UDim2.fromOffset(side, side)
					dot.BackgroundColor3 = color
					dot.Visible = true
					distance += gap
				end
			end
		end
		hideDots(count + 1)

		if isLeaving and iris.X <= 0.02 and settled(iris) then
			isLeaving = false
			target = nil
			screen.Enabled = false
			isStepping = false
			lastAt = nil
			if isDestroyWanted then
				isDead = true
				unmountWord()
				screen:Destroy()
			end
			return false
		end

		return true
	end

	local function wake()
		screen.Enabled = true
		if isStepping then return end
		isStepping = true
		UiClock.Wake(step)
	end

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return {
		Focus = function(next: TTarget, nextColor: Color3, nextWord: string?)
			local wasShown = target ~= nil and not isLeaving
			if wasShown and next ~= target and iris.X > 0.5 then
				isGliding = true
				glidePosition, glideSize = drawnPosition, drawnSize
				iris.X, iris.V = 0, 0
			elseif not wasShown then
				isGliding = false
				iris.X, iris.V = 0, 0
				uiSounds.Play("Open")
			end
			target = next
			color = nextColor
			wordText(nextWord or "")
			wordColor(nextColor)
			isLeaving = false
			iris.Hz, iris.Damping = Tune.IRIS_HZ, Tune.IRIS_DAMPING
			iris.Goal = 1
			wake()
		end,
		SetLineFrom = function(from: GuiObject?)
			lineFrom = from
		end,
		SetUrgent = function(isUrgent: boolean)
			urgent.Goal = if isUrgent then 1 else 0
		end,
		Clear = function()
			if not target or isLeaving then return end
			-- The squares stay until the iris is too open for them (share 0.6), going with it.
			isGliding = false
			isLeaving = true
			iris.Hz, iris.Damping = Tune.LEAVE_HZ, Tune.LEAVE_DAMPING
			iris.Goal = 0
			urgent.Goal = 0
			wake()
		end,
		Destroy = function()
			if isDead or isDestroyWanted then return end
			if isLeaving and isStepping then
				isDestroyWanted = true
				return
			end
			isDead = true
			target = nil
			unmountWord()
			screen:Destroy()
		end,
	}
end

return Spotlight
