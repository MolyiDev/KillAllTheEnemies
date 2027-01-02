--!nonstrict
-- A copy of the player's avatar standing on a stage's floor in a ViewportFrame, facing the lens, and the art behind it
-- (his rings and floor, or a Showcase look): the classes screen's and the equipment page's. It stands still until the
-- player turns it, as the weapons screen's gun does (turntable: a drag or the pad's right stick turns it, a quick drag
-- throws it spinning, and let go it comes home to face the lens); a click makes it cheer (a hop, a whole turn, the lobby's
-- cheer clip, avatarClips.CHEER, and a ring across the floor).
--
-- In a place with the dressing room (dressingRoom) the copy stands on its disc in the world, where its aura and its
-- glide or broom are seen and the room is the art; elsewhere (a story) it stands in a ViewportFrame spanning the whole
-- page round the square it is framed in, so a tall hat or spread wings are never cut off. Either way it is turned on
-- RenderStepped, connected only while its stage is up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local EquipmentWearController =
	require(game:GetService("Players").LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local InertialBlend = require(game:GetService("Players").LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local avatarClips = require(script.Parent.avatarClips)
local dressingRoom = require(script.Parent.dressingRoom)
local pageSpread = require(script.Parent.pageSpread)
local Turntable = require(script.Parent.turntable)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local TData = require(ReplicatedStorage.Types.TData)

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
	-- Air left under a flyer on the dressing room's disc at the lowest of its bob (studs).
	FLY_CLEAR = 0.35,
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
-- The name of the folder a stage copy's worn pieces and class marks hang in, beside it (classAvatar.WornFolder).
local WORN_FOLDER = "Equipment"
-- Where both stages (the CLASSES page's, the EQUIPMENT and COSMETICS pages') stand the avatar, in px of the page from
-- its top: the square it is framed in (its top and side), where the feet stand in it, how tall the body is, and the
-- floor's middle under the feet. One for every tab, so changing tabs never moves the avatar.
local STAND = table.freeze({
	-- The page's middle across, where every stage stands its avatar unless the dressing room moves it.
	MIDDLE_X = 960,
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
	-- Nil for none. On the dressing room's disc a flyer keeps Turn.FLY_CLEAR of it, so it is seen to fly.
	Hover: ((copy: Model) -> number)?,
	-- How the dressing room looks at the copy (a mount is seen whole, from further off and a little from its side). Nil,
	-- or nil from it: as at an avatar on foot.
	View: ((copy: Model) -> dressingRoom.TView?)?,
	-- The colour the dressing room is lit in while its stage is up (the shown thing's rarity). Nil: as it is.
	Accent: (() -> Color3)?,
	-- The aura the copy wears in the dressing room, and the swatches it is painted in; nil for none (a viewport draws
	-- no particles).
	Aura: (() -> (TData.TAuraKind?, { ColorsCore.TPaint }?))?,
	-- What the copy is drawn as (its class): a copy drawn otherwise than the one on the dressing room's disc steps on in
	-- a puff (dressingRoom.Stand). Nil: always otherwise.
	Key: (() -> string)?,
	-- How wide (px of the page) the area that takes the hand over the body is, in the dressing room; nil: the stage's own.
	GrabWidth: (() -> number)?,
	-- The cheer never spins the body back round: the player's turn is theirs.
	IsTurnKept: boolean?,
	-- While it says so, let go the body stays turned as the hand left it (turntable's KeepsTurn), until sent home.
	KeepsTurn: (() -> boolean)?,
}

-- A copy in the dressing room: where its pivot stands over the disc's top (its root over its feet, as it stands on foot)
-- and its clips. Made once a copy, which every tab standing it shares.
type TRoomCopy = {
	Over: number,
	Cheer: AnimationTrack?,
	Blend: InertialBlend.TInertialBlend?,
	Idle: AnimationTrack?,
}

local avatarTurntable = {}

avatarTurntable.FLOOR_SEGMENTS = Turn.FLOOR_SEGMENTS
avatarTurntable.STAND = STAND
avatarTurntable.WORN_FOLDER = WORN_FOLDER

local roomCopies: { [Model]: TRoomCopy } = setmetatable({}, { __mode = "k" }) :: any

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
	-- The dressing room is the art: its disc, its lights, its rings in the accent.
	if dressingRoom.IsAvailable() then return {}, nil end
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

-- `copy` idling: its cheer, the blend it plays through and its idle (nil without an Animator).
local function play(copy: Model): (AnimationTrack?, InertialBlend.TInertialBlend?, AnimationTrack?)
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if not animator then return nil, nil, nil end

	local idle = load(animator, avatarClips.IDLE, true)
	idle:Play(0)
	local cheerTrack = load(animator, avatarClips.CHEER, false)
	cheerTrack.Priority = Enum.AnimationPriority.Action

	return cheerTrack, InertialBlend.new(InertialBlend.JointsOf(copy), false), idle
end

-- `copy`'s root anchored and made its pivot.
local function anchor(copy: Model)
	local root = copy:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	root.Anchored = true
	-- An R6 avatar's PrimaryPart is its Head, so turning it by its pivot every frame would pin the head and swing the
	-- body round it as the idle clip moves the head.
	copy.PrimaryPart = root
end

-- The area that takes the hand over the body, in the avatar's square.
local function grabProps(): { [string]: any }
	return {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(STAND.VIEW / 2, STAND.FEET + Turn.GRAB_SPARE),
		Size = UDim2.fromOffset(STAND.VIEW * Turn.GRAB_WIDTH, STAND.BODY + 2 * Turn.GRAB_SPARE),
		ZIndex = 3,
	}
end

-- The avatar on the floor, turned by the hand. Returns the frame, the cheer and the turntable (its turn, and Home).
function avatarTurntable.Build(spec: TSpec): (Frame, () -> (), Turntable.TTurntable)
	-- In a place with the dressing room the copy stands in it, in the world (dressingRoom); a story has none and draws
	-- it in a viewport.
	if dressingRoom.IsAvailable() then return avatarTurntable.BuildInRoom(spec) end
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
	-- with the feet STAND.FEET px down the frame. Measured without what it wears (beside the copy, classAvatar's
	-- WornFolder): a tail, a spider's legs or a tall hat would shrink the body to fit them in, and one body stands at
	-- one size on every stage. A body a class grows (TClass.BodySize, Model:ScaleTo) is framed at an avatar's own size,
	-- so it stands that much taller. A hovering one (spec.Hover) stands that much lower.
	local function stand(copy: Model)
		copy:PivotTo(CFrame.identity)
		local box, size = copy:GetBoundingBox()
		local height = math.max(size.Y / copy:GetScale(), 1)
		local hover = if spec.Hover then spec.Hover(copy) else 0
		base = CFrame.new(0, size.Y / 2 - box.Position.Y - hover, 0)
		place()

		local distance = height * STAND.VIEW / (2 * STAND.BODY * math.tan(math.rad(Turn.FOV / 2)))
		local middle = (STAND.FEET - STAND.VIEW / 2) / STAND.BODY * height
		camera.CFrame = CFrame.lookAt(Vector3.new(0, middle, -distance), Vector3.new(0, middle, 0))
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
		KeepsTurn = spec.KeepsTurn,
	}, grabProps())

	-- A page that keeps the turn the player left (the equipment pages: the wings turned to be painted) cheers in place.
	local function celebrate()
		cheerOn()
		if not spec.IsTurnKept then turntable.Flick() end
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
			anchor(copy)
			stand(copy)
			copy.Parent = world
			cheer, blend = play(copy)
		end)
	end)

	-- The turntable's clock runs while its stage is up.
	vide.effect(function()
		local isActive = spec.IsActive()
		vide.untrack(function()
			if isActive and not stepper then
				stepper = RunService.RenderStepped:Connect(frameLabel("AvatarTurntable", function()
					clock(UiClock.Now())
				end))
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

	return frame, celebrate, turntable
end

-- `copy`'s room entry, made the first time it is seen: measured at the origin, where copyCharacter stands it, before
-- it is anywhere else.
local function roomCopy(copy: Model): TRoomCopy
	local entry = roomCopies[copy]
	if entry then return entry end
	anchor(copy)
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- In the world a Humanoid draws its name and health over the head.
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	copy:PivotTo(CFrame.identity)
	local over = 0
	for _, part in copy:GetChildren() do
		if part:IsA("BasePart") then over = math.max(over, -(part.Position.Y - part.Size.Y / 2)) end
	end
	local cheer, blend, idle = play(copy)
	entry = { Over = over, Cheer = cheer, Blend = blend, Idle = idle }
	roomCopies[copy] = entry

	return entry
end

-- The avatar on the dressing room's disc, in the world. The tab on show stands its copy there (dressingRoom.Stand) and
-- moves it; the CLASSES page on the class worn and the equipment pages stand one and the same, so changing tabs moves
-- nothing, and a copy of another class steps on in a puff. What it rides may move the camera (spec.View). A copy not on
-- the disc waits on it hidden (dressingRoom.Wait). It drops in as the room comes up. The disc turns with it, the room is
-- lit in spec.Accent and the copy wears spec.Aura. Returns the frame that takes the hand over the body, the cheer and
-- the turntable.
function avatarTurntable.BuildInRoom(spec: TSpec): (Frame, () -> (), Turntable.TTurntable)
	local hop, strikeHop = Hand.Kick(Turn.HOP_PERIOD, Turn.HOP_DAMPING)
	local model: Model? = nil
	local entry: TRoomCopy? = nil
	local yawDeg = 0
	local stepper: RBXScriptConnection? = nil
	local clock = source(UiClock.Now())
	-- How the copy is looked at now (spec.View).
	local seenAs = source(nil :: dressingRoom.TView?)
	local frame: Frame

	local function key(): string
		return if spec.Key then spec.Key() else ""
	end

	-- `copy` on the disc at rest, raised by `lift` and turned by the hand. A flyer is let down to just over the disc:
	-- framed as a standing body is, its crown or hat clears the class's name, and the gap under its bob still shows it
	-- flies. Its hover is read as it is put, never kept with the copy: one copy gains or loses its wings or broom as the
	-- look changes (RESET), and a let-down kept from its wings stood it sunk in the disc.
	local function put(copy: Model, over: number, lift: number)
		local folder = dressingRoom.Folder()
		if not folder then return end
		if copy.Parent ~= folder then copy.Parent = folder end
		local hover = if spec.Hover then spec.Hover(copy) else 0
		over -= math.max(hover - Turn.FLY_CLEAR, 0)
		local turn = yawDeg + dressingRoom.FaceYaw()
		copy:PivotTo(dressingRoom.Spot() * CFrame.new(0, over + lift, 0) * CFrame.Angles(0, math.rad(turn), 0))
	end

	-- Every frame while its tab is up: the drop, the hop, the turn.
	local function place()
		if not model or not entry then return end
		-- Read as it is placed, as its hover is: a movement put on or taken off changes it on the same copy.
		local view = if spec.View then spec.View(model) else nil
		seenAs(view)
		dressingRoom.SetView(view)
		put(model, entry.Over, dressingRoom.Lift() - hop() * dressingRoom.BODY_STUDS / STAND.BODY)
		dressingRoom.Turn(yawDeg + dressingRoom.FaceYaw())
	end

	local function stand()
		if model and entry then dressingRoom.Stand(model, entry.Idle, key()) end
	end

	local function cheerOn()
		strikeHop(Turn.HOP)
		if entry and entry.Cheer and entry.Blend then entry.Blend:PlayOneShot(entry.Cheer, Turn.CHEER_BLEND) end
		dressingRoom.Cheer()
	end

	local grab = grabProps()
	-- A page with room beside the body (the locker's) takes the hand over all of it, and a mount wherever it is touched.
	local bodyWidth = spec.GrabWidth or function(): number
		return STAND.VIEW * Turn.GRAB_WIDTH
	end
	grab.Size = function()
		local view = seenAs()
		local least = if view then view.Grab else Vector2.zero
		return UDim2.fromOffset(math.max(bodyWidth(), least.X), math.max(STAND.BODY + 2 * Turn.GRAB_SPARE, least.Y))
	end
	local turntable = Turntable.Build({
		Clock = clock,
		Scale = function(): number
			local width = if frame then frame.AbsoluteSize.X else 0
			return if width > 0 then width / STAND.VIEW else 1
		end,
		IsActive = spec.IsActive,
		Reset = spec.Avatar,
		CanTip = false,
		OnClick = cheerOn,
		KeepsTurn = spec.KeepsTurn,
	}, grab)

	-- A page that keeps the turn the player left (the equipment pages: the wings turned to be painted) cheers in place.
	local function celebrate()
		cheerOn()
		if not spec.IsTurnKept then turntable.Flick() end
	end

	vide.effect(function()
		yawDeg = turntable.Turn()
	end)

	vide.effect(function()
		local copy = spec.Avatar()
		vide.untrack(function()
			model = copy
			entry = if copy then roomCopy(copy) else nil
			if not copy or not entry then return end
			if spec.IsActive() then
				stand()
			elseif not dressingRoom.IsStanding(copy) then
				put(copy, entry.Over, 0)
				-- Once its page has dressed it (its pieces go on after this), so they are hidden with it.
				task.defer(function()
					if model == copy and not spec.IsActive() then dressingRoom.Wait(copy) end
				end)
			end
		end)
	end)

	-- Lit in the shown thing's colour, wearing its aura, while its tab is up: the copy is the other tab's too.
	vide.effect(function()
		local isActive = spec.IsActive()
		local color = if spec.Accent then spec.Accent() else nil
		vide.untrack(function()
			if isActive and color then dressingRoom.SetAccent(color) end
		end)
	end)
	vide.effect(function()
		local isActive = spec.IsActive()
		local copy = spec.Avatar()
		local kind, picks = nil, nil
		if spec.Aura then
			kind, picks = spec.Aura()
		end
		vide.untrack(function()
			if isActive and copy then EquipmentWearController.StageAura(copy, kind, picks) end
		end)
	end)

	-- The tab coming up takes the disc and moves the copy every frame while it is up.
	vide.effect(function()
		local isActive = spec.IsActive()
		vide.untrack(function()
			if isActive then stand() end
			if isActive and not stepper then
				stepper = RunService.RenderStepped:Connect(frameLabel("AvatarTurntableCopy", function()
					clock(UiClock.Now())
					place()
				end))
			elseif not isActive and stepper then
				stepper:Disconnect()
				stepper = nil
			end
		end)
	end)

	vide.cleanup(function()
		if stepper then stepper:Disconnect() end
	end)

	-- Over the body wherever the room stands it across the page (dressingRoom.Center, eased as the camera is).
	frame = create("Frame")({
		Name = "Avatar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = function()
			clock()
			return UDim2.new(0.5, math.round(dressingRoom.Center() - STAND.MIDDLE_X), 0, STAND.VIEW_TOP)
		end,
		Size = UDim2.fromOffset(STAND.VIEW, STAND.VIEW),
		BackgroundTransparency = 1,
		ZIndex = 3,
		turntable.Grab,
	})

	return frame, celebrate, turntable
end

return avatarTurntable
