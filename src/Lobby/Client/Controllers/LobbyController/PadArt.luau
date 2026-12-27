-- What a pad looks like round its Part: a neon rim on the pad's edge and a glow rising from it, both in one colour
-- that says whether this player can step on (green) or not (red). Built on the client, so each player sees his own
-- answer; the pad Part itself is the server's zone and is never changed.
--
-- No two faces share a plane (Models.md, "No two faces on one plane"): the rim's bars sink 0.1 into the pad and
-- stand 0.06 / 0.04 out from its sides, the X bars run inside the Z bars' ends and sit inside their height (0.02 up
-- from the bottom, 0.03 down from the top, so the corners where they cross share no face), and the glow starts
-- above the rim on Parts that draw nothing but their SurfaceGuis.
--
-- While a pad is empty and this player could take it, arrows on the floor lead up to its open side and stop short of it,
-- a light running along them: the run's own way-to-the-pod arrow (Game's podGuide, VFX.md 100), one Texture on one flat
-- part each. Only the lobby has them: in the AFK world the gift's and the AFK zone's rings stand where they would lie.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)

local RIM_WIDTH = 0.62
local RIM_SINK = 0.1
local RIM_RISE = 0.2
-- The bars along X stand out this far past the pad's sides, those along Z a little less, so their ends sit inside.
local Z_BAR_OUT = 0.06
local X_BAR_OUT = 0.04
local X_BAR_LIFT = 0.02
local X_BAR_DROP = 0.03
local GLOW_HEIGHT = 5
local GLOW_GAP = 0.05
-- The glow's alpha at its foot; it fades to nothing at its top.
local GLOW_FOOT_TRANSPARENCY = 0.35
local GLOW_PIXELS_PER_STUD = 16
local TINT_INFO = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- A body put on the pad lights it white, fading back to its colour over this.
local FLASH_INFO = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FLASH_COLOR = Color3.new(1, 1, 1)

-- A Texture's colour glows past 1.
local function glowing(color: Color3, glow: number): Color3
	return Color3.new(color.R * glow, color.G * glow, color.B * glow)
end

local Arrow = table.freeze({
	-- guide_arrow.py's picture and shape (Assets/effects/podguide), as big as reads from the hall's mouth.
	IMAGE = "rbxassetid://97160171812538",
	SIZE = Vector3.new(5.9, 0.1, 5.25),
	-- How far off the pad's middle each lies, the furthest first (the light's way), and how see-through it is. The pad's
	-- edge is 4.1 off: the nearest one's tip stops over a stud short of it.
	PLACES = {
		{ Off = 13, Transparency = 0.35 },
		{ Off = 8, Transparency = 0.1 },
	},
	-- Its top over the hall's floor, which the pad's foot stands on.
	LIFT = 0.07,
	-- The pad's own green washes out to white on the pale floor once it glows: a deeper one.
	COLOR = glowing(Color3.fromRGB(22, 255, 111), 1.15),
	LIT = glowing(Color3.fromRGB(140, 255, 185), 2),
	-- The light: a pass every WAVE seconds, each arrow LAG of a pass after the one before it, lit for SHARE of one.
	-- Written in STEPS, and only on pads within NEAR studs of the camera.
	WAVE = 1.8,
	LAG = 0.14,
	SHARE = 0.36,
	STEPS = 12,
	NEAR = 130,
})

export type TPadArt = {
	Rims: { BasePart },
	Glows: { Frame },
	Color: Color3?,
	-- Its arrows, the furthest first, whether they are out, and where the pad is.
	Arrows: { TArrow },
	IsInviting: boolean,
	At: Vector3,
}

-- `Lit`: the step of the light it was last written with.
type TArrow = { Texture: Texture, Transparency: number, Lit: number }

local PadArt = {}

-- Seconds a pass of the light along the arrows takes, and how near the camera a pad's are lit: the words over the pad
-- (Party/Board) keep the same beat as near.
PadArt.WAVE = Arrow.WAVE
PadArt.NEAR = Arrow.NEAR

local function bar(parent: Instance, size: Vector3, cframe: CFrame): BasePart
	local part = Instance.new("Part")
	part.Name = "Rim"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

-- One side of the glow: a Part that is never drawn, with a gradient on both of its faces.
local function wall(parent: Instance, size: Vector3, cframe: CFrame, glows: { Frame })
	local part = Instance.new("Part")
	part.Name = "Glow"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent

	-- The wall's thin side faces outward along its local Z, so its broad faces are Front and Back.
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = GLOW_PIXELS_PER_STUD
		gui.Adornee = part
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BorderSizePixel = 0
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = -90
		gradient.Transparency = NumberSequence.new(GLOW_FOOT_TRANSPARENCY, 1)
		gradient.Parent = frame
		frame.Parent = gui
		gui.Parent = part
		glows[#glows + 1] = frame
	end
end

-- The arrows before the pad's open side (its +Z), unseen until Invite.
local function arrowsOf(pad: BasePart, parent: Instance): { TArrow }
	local arrows: { TArrow } = {}
	if AfkCore.IsAfkWorld() then return arrows end
	local y = -pad.Size.Y / 2 + Arrow.LIFT - Arrow.SIZE.Y / 2
	for index, place in Arrow.PLACES do
		local part = Instance.new("Part")
		part.Name = "Arrow"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Arrow.SIZE
		-- The picture's tip lies at the part's +Z, turned to the pad.
		part.CFrame = pad.CFrame * CFrame.new(0, y, place.Off) * CFrame.Angles(0, math.pi, 0)
		local texture = Instance.new("Texture")
		texture.Face = Enum.NormalId.Top
		texture.Texture = Arrow.IMAGE
		texture.StudsPerTileU = Arrow.SIZE.X
		texture.StudsPerTileV = Arrow.SIZE.Z
		texture.Color3 = Arrow.COLOR
		texture.Transparency = 1
		texture.Parent = part
		part.Parent = parent
		arrows[index] = { Texture = texture, Transparency = place.Transparency, Lit = 0 }
	end

	return arrows
end

function PadArt.Build(pad: BasePart, parent: Instance): TPadArt
	local model = Instance.new("Model")
	model.Name = pad.Name
	local half = pad.Size / 2
	local frame = pad.CFrame
	local rims: { BasePart } = {}
	local glows: { Frame } = {}

	local rimBottom = half.Y - RIM_SINK
	local rimHeight = RIM_SINK + RIM_RISE
	local zBarLength = pad.Size.X + 2 * Z_BAR_OUT
	local xBarLength = pad.Size.Z + 2 * X_BAR_OUT
	local xBarHeight = rimHeight - X_BAR_LIFT - X_BAR_DROP
	for _, side in { -1, 1 } do
		local zCentre = side * (half.Z + Z_BAR_OUT - RIM_WIDTH / 2)
		rims[#rims + 1] = bar(
			model,
			Vector3.new(zBarLength, rimHeight, RIM_WIDTH),
			frame * CFrame.new(0, rimBottom + rimHeight / 2, zCentre)
		)
		local xCentre = side * (half.X + X_BAR_OUT - RIM_WIDTH / 2)
		rims[#rims + 1] = bar(
			model,
			Vector3.new(RIM_WIDTH, xBarHeight, xBarLength),
			frame * CFrame.new(xCentre, rimBottom + X_BAR_LIFT + xBarHeight / 2, 0)
		)
	end

	local glowY = half.Y + RIM_RISE + GLOW_GAP + GLOW_HEIGHT / 2
	for _, side in { -1, 1 } do
		wall(model, Vector3.new(pad.Size.X, GLOW_HEIGHT, 0.05), frame * CFrame.new(0, glowY, side * half.Z), glows)
		wall(
			model,
			Vector3.new(pad.Size.Z, GLOW_HEIGHT, 0.05),
			frame * CFrame.new(side * half.X, glowY, 0) * CFrame.Angles(0, math.pi / 2, 0),
			glows
		)
	end

	local arrows = arrowsOf(pad, model)
	model.Parent = parent
	return { Rims = rims, Glows = glows, Color = nil, Arrows = arrows, IsInviting = false, At = pad.Position }
end

-- Eases to `color`; the first tint is immediate, so a pad never fades in from white.
function PadArt.Tint(art: TPadArt, color: Color3)
	if art.Color == color then return end
	local isFirst = art.Color == nil
	art.Color = color

	for _, rim in art.Rims do
		if isFirst then
			rim.Color = color
		else
			TweenService:Create(rim, TINT_INFO, { Color = color }):Play()
		end
	end

	for _, glow in art.Glows do
		if isFirst then
			glow.BackgroundColor3 = color
		else
			TweenService:Create(glow, TINT_INFO, { BackgroundColor3 = color }):Play()
		end
	end
end

-- Brings the pad's arrows in, or lets them go.
function PadArt.Invite(art: TPadArt, isInviting: boolean)
	if art.IsInviting == isInviting then return end
	art.IsInviting = isInviting
	for _, arrow in art.Arrows do
		local transparency = if isInviting then arrow.Transparency else 1
		TweenService:Create(arrow.Texture, TINT_INFO, { Transparency = transparency }):Play()
	end
end

-- The light along the arrows that are out, at `now` (UiClock).
function PadArt.Step(arts: { [number]: TPadArt }, now: number)
	local eye = Workspace.CurrentCamera.CFrame.Position
	for _, art in arts do
		if not art.IsInviting or (art.At - eye).Magnitude > Arrow.NEAR then continue end
		for index, arrow in art.Arrows do
			local pass = (now / Arrow.WAVE - (index - 1) * Arrow.LAG) % 1
			local light = if pass < Arrow.SHARE then math.sin(math.pi * pass / Arrow.SHARE) else 0
			local lit = math.round(light * Arrow.STEPS)
			if lit == arrow.Lit then continue end
			arrow.Lit = lit
			arrow.Texture.Color3 = Arrow.COLOR:Lerp(Arrow.LIT, lit / Arrow.STEPS)
		end
	end
end

-- Lights the rim and the glow white and lets them fade back to their colour.
function PadArt.Flash(art: TPadArt)
	local color = art.Color
	if not color then return end
	for _, rim in art.Rims do
		rim.Color = FLASH_COLOR
		TweenService:Create(rim, FLASH_INFO, { Color = color }):Play()
	end

	for _, glow in art.Glows do
		glow.BackgroundColor3 = FLASH_COLOR
		TweenService:Create(glow, FLASH_INFO, { BackgroundColor3 = color }):Play()
	end
end

return PadArt
