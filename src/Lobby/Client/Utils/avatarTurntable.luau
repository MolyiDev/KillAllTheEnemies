--!nonstrict
-- A copy of the player's avatar standing on a stage's floor in a ViewportFrame, facing the lens, and the art behind it
-- (his rings and floor, or a Showcase look): the classes screen's and the equipment page's. It stands still until the
-- player turns it, as the weapons screen's gun does (turntable: a drag or the pad's right stick turns it, a quick drag
-- throws it spinning, and let go it comes home to face the lens); a click makes it cheer (a hop, a whole turn, Roblox's
-- cheer clip and a ring across the floor).
--
-- The avatar is turned on RenderStepped, connected only while its stage is up. Its ViewportFrame spans the whole page
-- round the square it is framed in, so a tall hat or spread wings are never cut off: the UI beside it draws over it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local InertialBlend = require(game:GetService("Players").LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local avatarClips = require(script.Parent.avatarClips)
local pageSpread = require(script.Parent.pageSpread)
local Turntable = require(script.Parent.turntable)

local create = vide.create
local source = vide.source
local derive = vide.derive
local spring = vide.spring
local Palette = Theme.Palette

-- The avatar: the lens. A cheer hops it (px), turns it a whole turn (the turntable's flick) and sends a ring across
-- the floor.
local Turn = table.freeze({
	FOV = 20,
	HOP = -26,
	HOP_PERIOD = 0.42,
	HOP_DAMPING = 0.4,
	-- The cheer is blended in from the idle and out of its last frame back into it over this long (inertialBlend).
	CHEER_BLEND = 0.3,
	RING_PERIOD = 0.7,
	RING_GROW = 0.45,
	FLOOR_SEGMENTS = 96,
	AMBIENT = Color3.fromRGB(150, 140, 172),
	LIGHT = Color3.fromRGB(255, 244, 250),
	-- Down and away from the lens, over its left shoulder.
	LIGHT_DIRECTION = Vector3.new(-0.45, -0.6, 0.66),
	-- The area that takes the hand: a share of the frame's width, and the body's height with this much spare.
	GRAB_WIDTH = 0.6,
	GRAB_SPARE = 20,
})

-- The page the stages stand on: his 1920 x 1080, wider by pageSpread on each side.
local PAGE = Vector2.new(1920, 1080)

-- His rings and floor, sampled off his art: the outer ring's lavender, and how faint each fill and edge is.
local Colors = table.freeze({
	OUTER_RING = Color3.fromRGB(139, 111, 211),
	OUTER_RING_TRANSPARENCY = 0.74,
	INNER_FILL_TRANSPARENCY = 0.96,
	INNER_EDGE_TRANSPARENCY = 0.72,
	FLOOR_FILL_TRANSPARENCY = 0.9,
	FLOOR_EDGE_TRANSPARENCY = 0.55,
})
local FLOOR_IMAGE = "rbxasset://textures/whiteCircle.png"
-- The folder a copied body's worn pieces and class marks hang in (EquipmentWearController's).
local WORN_FOLDER = "Equipment"
-- Where both stages (the CLASSES page's, the EQUIPMENT and COSMETICS pages') stand the avatar, in px of the page from
-- its top: the square it is framed in (its top and side), where the feet stand in it, how tall the body is, and the
-- floor's middle under the feet. One for every tab, so changing tabs never moves the avatar.
local STAND = table.freeze({
	VIEW_TOP = 330,
	VIEW = 520,
	FEET = 500,
	BODY = 380,
	FLOOR_Y = 830,
})

-- A stage's floor under its avatar (STAND), in px of its page: its size and its outline's width; and how far above its
-- place the avatar starts as it drops in (every screen's pieces come in from above, ScreenMotion).
export type TFrame = {
	FloorSize: Vector2,
	Edge: number,
	DropFrom: number,
}

-- The art behind a stage's avatar, in px of its screen from the stage's top, x from its middle: the look
-- (Showcase.LOOKS), his rings' middle and radii, the Showcase look's size, the floor's size (its middle is STAND's),
-- and the edges' width; how far in it is (0 to 1), its size as it grows in, the picked thing's colour, when it was last cheered and
-- whether its stage is up.
export type TArt = {
	Look: string,
	RingsY: number,
	OuterRadius: number,
	InnerRadius: number,
	Diameter: number,
	FloorSize: Vector2,
	Edge: number,
	Shown: () -> number,
	Grown: () -> number,
	Accent: () -> Color3,
	CheeredAt: () -> number,
	IsActive: () -> boolean,
}

export type TSpec = {
	-- The copy to stand (taken by the owner each time its stage comes up), nil for none.
	Avatar: () -> Model?,
	-- Whether its stage is up: it turns only then, and whirls in each time it comes up.
	IsActive: () -> boolean,
	-- 0 to 1 as the avatar comes in.
	Shown: () -> number,
	Frame: TFrame,
	-- Whether a cheer's ring runs across the floor (his rings' floor; every other look ripples its own).
	HasFloorRing: boolean,
	-- How high a copy's pose holds it over the floor at rest at the lowest of its bob (studs: a glide, a broom), taken
	-- off where it stands, so a flyer never sinks under where a standing body stands and only its motion says it flies.
	-- Nil for none.
	Hover: ((copy: Model) -> number)?,
}

local avatarTurntable = {}

avatarTurntable.FLOOR_SEGMENTS = Turn.FLOOR_SEGMENTS
avatarTurntable.STAND = STAND
avatarTurntable.WORN_FOLDER = WORN_FOLDER

-- A straight stroke from `from` to `to`, `width` px thick.
local function stroke(from: Vector2, to: Vector2, width: number): Frame
	local along = to - from
	local middle = (from + to) / 2
	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(middle.X, middle.Y),
		Size = UDim2.fromOffset(along.Magnitude + width / 2, width),
		Rotation = math.deg(math.atan2(along.Y, along.X)),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
	})
end

-- A floor's outline: an ellipse of short strokes `edge` px wide (a UICorner rounds a box into a pill, not an ellipse),
-- drawn opaque in a group that fades as one, so the joins do not double up where two strokes meet.
function avatarTurntable.Ellipse(
	size: Vector2,
	edge: number,
	transparency: () -> number,
	props: { [any]: any }
): CanvasGroup
	local strokes = table.create(Turn.FLOOR_SEGMENTS)
	local radius = (size - Vector2.new(edge, edge)) / 2
	local center = size / 2
	local step = 2 * math.pi / Turn.FLOOR_SEGMENTS
	for index = 1, Turn.FLOOR_SEGMENTS do
		local from = center
			+ Vector2.new(math.cos((index - 1) * step) * radius.X, math.sin((index - 1) * step) * radius.Y)
		local to = center + Vector2.new(math.cos(index * step) * radius.X, math.sin(index * step) * radius.Y)
		strokes[index] = stroke(from, to, edge)
	end

	return create("CanvasGroup")({
		Name = "Outline",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		GroupColor3 = Palette.Pink,
		GroupTransparency = transparency,
		strokes,
		props,
	})
end

-- A circle of `radius` round the rings' middle: a faint pink fill and an edge.
local function circle(radius: number, edgeWidth: number, fill: number, edge: Color3, edgeTransparency: number): Frame
	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(2 * radius, 2 * radius),
		BackgroundColor3 = Palette.Pink,
		BackgroundTransparency = fill,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke")({
			Color = edge,
			Thickness = edgeWidth,
			Transparency = edgeTransparency,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})
end

-- The art behind the avatar: his two rings and his floor, or a Showcase look, which lays its own floor. Returns what
-- goes behind the avatar and what goes over it (a look's particles; nil for his rings and for a look whose particles
-- stay behind).
function avatarTurntable.Art(spec: TArt): ({ Instance }, Frame?)
	if spec.Look ~= "Rings" then
		local back, front = Showcase.Build({
			Look = spec.Look,
			Diameter = spec.Diameter,
			Floor = STAND.FLOOR_Y - spec.RingsY,
			FloorSize = spec.FloorSize,
			Accent = spec.Accent,
			Shown = spec.Shown,
			CheeredAt = spec.CheeredAt,
			IsActive = spec.IsActive,
		}, {
			Position = UDim2.new(0.5, 0, 0, spec.RingsY),
		}, {
			Position = UDim2.new(0.5, 0, 0, spec.RingsY),
			-- Over the avatar.
			ZIndex = 4,
		})
		return { back }, front
	end

	local shown = spec.Shown
	return {
		create("Frame")({
			Name = "Rings",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, spec.RingsY),
			Size = UDim2.fromOffset(2 * spec.OuterRadius, 2 * spec.OuterRadius),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = spec.Grown }),
			create("CanvasGroup")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				GroupTransparency = function()
					return 1 - shown()
				end,
				circle(spec.OuterRadius - 1, spec.Edge, 1, Colors.OUTER_RING, Colors.OUTER_RING_TRANSPARENCY),
				circle(
					spec.InnerRadius - 1,
					spec.Edge,
					Colors.INNER_FILL_TRANSPARENCY,
					Palette.Pink,
					Colors.INNER_EDGE_TRANSPARENCY
				),
			}),
		}),
		create("Frame")({
			Name = "Floor",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, STAND.FLOOR_Y),
			Size = UDim2.fromOffset(spec.FloorSize.X, spec.FloorSize.Y),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = spec.Grown }),
			create("ImageLabel")({
				Name = "Fill",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = FLOOR_IMAGE,
				ImageColor3 = Palette.Pink,
				ImageTransparency = function()
					return 1 - (1 - Colors.FLOOR_FILL_TRANSPARENCY) * shown()
				end,
			}),
			avatarTurntable.Ellipse(spec.FloorSize, spec.Edge, function()
				return 1 - (1 - Colors.FLOOR_EDGE_TRANSPARENCY) * shown()
			end, {}),
		}),
	},
		nil
end

-- The track playing `id` on `animator`.
local function load(animator: Animator, id: string, isLooped: boolean): AnimationTrack
	local clip = Instance.new("Animation")
	clip.AnimationId = id
	local track = animator:LoadAnimation(clip)
	track.Looped = isLooped
	return track
end

-- The avatar on the floor, turned by the hand. Returns the frame and the cheer.
function avatarTurntable.Build(spec: TSpec): (Frame, () -> ())
	local layout = spec.Frame
	local shown = spec.Shown
	-- The view is centred on the square the avatar is framed in and reaches every edge of the page from there, its lens
	-- widened to match: the square's part of it is drawn exactly as a square view with Turn.FOV would draw it.
	local middleY = STAND.VIEW_TOP + STAND.VIEW / 2
	local viewHeight = 2 * math.max(middleY, PAGE.Y - middleY)
	local fovDeg = 2 * math.deg(math.atan(math.tan(math.rad(Turn.FOV / 2)) * viewHeight / STAND.VIEW))
	local world = create("WorldModel")({})
	local camera = create("Camera")({ FieldOfView = fovDeg })
	local hop, strikeHop = Hand.Kick(Turn.HOP_PERIOD, Turn.HOP_DAMPING)
	local ring, configureRing = spring(function()
		return 1
	end, Turn.RING_PERIOD, 1)
	local isRinging = derive(function(): boolean
		return ring() < 0.995
	end)

	local model: Model? = nil
	local base = CFrame.identity
	local cheer: AnimationTrack? = nil
	local blend: InertialBlend.TInertialBlend? = nil
	local yawDeg = 0
	local stepper: RBXScriptConnection? = nil
	-- The turntable's clock, ticked only while the stage is up.
	local clock = source(UiClock.Now())
	local frame: Frame

	local function place()
		if not model then return end
		model:PivotTo(base * CFrame.Angles(0, math.rad(yawDeg), 0))
	end

	-- Stands `copy` with its feet on the floor, facing the lens, and frames it so its body is STAND.BODY px tall
	-- with the feet STAND.FEET px down the frame. Measured without what it wears: a tail, a spider's legs or a tall
	-- hat would shrink the body to fit them in, and one body stands at one size on every stage. A body a class grows
	-- (TClass.BodySize, Model:ScaleTo) is framed at an avatar's own size, so it stands that much taller. A hovering one
	-- (spec.Hover) stands that much lower.
	local function stand(copy: Model)
		copy:PivotTo(CFrame.identity)
		local worn = copy:FindFirstChild(WORN_FOLDER)
		if worn then worn.Parent = nil end
		local box, size = copy:GetBoundingBox()
		if worn then worn.Parent = copy end
		local height = math.max(size.Y / copy:GetScale(), 1)
		local hover = if spec.Hover then spec.Hover(copy) else 0
		base = CFrame.new(0, size.Y / 2 - box.Position.Y - hover, 0)
		place()

		local distance = height * STAND.VIEW / (2 * STAND.BODY * math.tan(math.rad(Turn.FOV / 2)))
		local middle = (STAND.FEET - STAND.VIEW / 2) / STAND.BODY * height
		camera.CFrame = CFrame.lookAt(Vector3.new(0, middle, -distance), Vector3.new(0, middle, 0))
	end

	local function play(copy: Model)
		local humanoid = copy:FindFirstChildOfClass("Humanoid")
		local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
		if not animator then return end

		load(animator, avatarClips.IDLE, true):Play(0)
		local cheerTrack = load(animator, avatarClips.CHEER, false)
		cheerTrack.Priority = Enum.AnimationPriority.Action
		cheer = cheerTrack
		blend = InertialBlend.new(InertialBlend.JointsOf(copy), false)
	end

	-- A click's cheer beside the turntable's flick, which turns it.
	local function cheerOn()
		strikeHop(Turn.HOP)
		configureRing({ position = 0, velocity = 0 })
		if cheer and blend then blend:PlayOneShot(cheer, Turn.CHEER_BLEND) end
	end

	local turntable = Turntable.Build({
		Clock = clock,
		-- Pointer px to the stage's design px: the frame's drawn width against its design width.
		Scale = function(): number
			local width = if frame then frame.AbsoluteSize.X else 0
			return if width > 0 then width / STAND.VIEW else 1
		end,
		IsActive = spec.IsActive,
		Reset = spec.Avatar,
		CanTip = false,
		OnClick = cheerOn,
	}, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(STAND.VIEW / 2, STAND.FEET + Turn.GRAB_SPARE),
		Size = UDim2.fromOffset(STAND.VIEW * Turn.GRAB_WIDTH, STAND.BODY + 2 * Turn.GRAB_SPARE),
		ZIndex = 3,
	})

	local function celebrate()
		cheerOn()
		turntable.Flick()
	end

	-- Placed only when the turn moves: it stands still most of the time.
	vide.effect(function()
		yawDeg = turntable.Turn()
		place()
	end)

	vide.effect(function()
		local copy = spec.Avatar()
		vide.untrack(function()
			model = copy
			cheer = nil
			blend = nil
			if not copy then return end
			local root = copy:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				root.Anchored = true
				-- An R6 avatar's PrimaryPart is its Head, so turning it by its pivot every frame would pin the head and
				-- swing the body round it as the idle clip moves the head.
				copy.PrimaryPart = root
			end
			stand(copy)
			copy.Parent = world
			play(copy)
		end)
	end)

	-- The turntable's clock runs while its stage is up.
	vide.effect(function()
		local isActive = spec.IsActive()
		vide.untrack(function()
			if isActive and not stepper then
				stepper = RunService.RenderStepped:Connect(function()
					clock(UiClock.Now())
				end)
			elseif not isActive and stepper then
				stepper:Disconnect()
				stepper = nil
			end
		end)
	end)

	vide.cleanup(function()
		if stepper then stepper:Disconnect() end
	end)

	frame = create("Frame")({
		Name = "Avatar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, STAND.VIEW_TOP),
		Size = UDim2.fromOffset(STAND.VIEW, STAND.VIEW),
		BackgroundTransparency = 1,
		ZIndex = 3,
		-- The ring a cheer sends across his floor; the other looks' floors ripple of their own.
		avatarTurntable.Ellipse(layout.FloorSize, layout.Edge, function()
			return Colors.FLOOR_EDGE_TRANSPARENCY + (1 - Colors.FLOOR_EDGE_TRANSPARENCY) * ring()
		end, {
			Name = "Ring",
			Position = UDim2.fromOffset(STAND.VIEW / 2, STAND.FLOOR_Y - STAND.VIEW_TOP),
			Visible = function()
				return spec.HasFloorRing and isRinging()
			end,
			ZIndex = 1,
			create("UIScale")({
				Scale = function()
					return 1 + Turn.RING_GROW * Motion.Out(ring())
				end,
			}),
		}),
		create("ViewportFrame")({
			Name = "View",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, math.round(-layout.DropFrom * (1 - shown()) + hop()))
			end,
			Size = function()
				return UDim2.fromOffset(PAGE.X + 2 * pageSpread.Spread(), viewHeight)
			end,
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.new(),
			Ambient = Turn.AMBIENT,
			LightColor = Turn.LIGHT,
			LightDirection = Turn.LIGHT_DIRECTION,
			ImageTransparency = function()
				return 1 - shown()
			end,
			CurrentCamera = camera,
			ZIndex = 2,
			camera,
			world,
		}),
		-- Takes the hand over the body: the press is a click or the start of a drag.
		turntable.Grab,
	})

	return frame, celebrate
end

return avatarTurntable
