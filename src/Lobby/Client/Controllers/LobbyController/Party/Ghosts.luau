-- The places still open in the party, as the players on its pad see them: a black R6 body sat in each free place's
-- drop pod, in one of the pods' poses (podClips.POSES, its root held in the seat as a member's is), with a white
-- outline and a plus on its chest, which lights under the pointer and opens the invite list. Each fades in as the
-- party opens; a player taking its place lifts it off in a white flash, as if they sat down into it.
-- Built on this client only, out of the server's sight, and drawn over its pod so the whole body is a target.
--
-- A plain module: LobbyController keeps each ghost and steps it every frame while it is on show. The outline is a
-- Highlight: the lobby has no enemies, so it takes nothing from the match's 255 (CLAUDE.md, "The cap is 255 alive").
-- On a pad each open body is also a button over it on the screen, the one place the pad's selection can stand on it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)

local Palette = Theme.Palette
local Progress = Motion.Progress

local Tune = table.freeze({
	-- The box a press or the pointer must cross, round its torso wherever its pose has carried it: half its size.
	HIT_HALF = Vector3.new(2, 2.9, 1.6),
	-- Coming in: settling this far down into its seat over ARRIVE, each spot STAGGER after the one before.
	ARRIVE = 0.5,
	ARRIVE_STAGGER = 0.09,
	ARRIVE_DROP = 0.3,
	LEAVE = 0.22,
	-- A player taking its place: a white flash that lifts off and fades.
	FILL = 0.42,
	FILL_RISE = 0.7,
	-- Under the pointer: lifted a little, its outline gold, its plus bigger. The light lands on the frame,
	-- the lift a little behind it (UI.md 5f, "The rise and the light are two different speeds").
	HOVER_LIFT = 0.12,
	HOVER_PLUS = 0.18,
	LIGHT_RATE = 30,
	LIFT_RATE = 14,
	-- A press: it sinks a little and comes back, the plus punches and the fill flashes.
	PRESS = 0.32,
	PRESS_DIP = 0.1,
	PRESS_PUNCH = 0.3,
	PRESS_FLASH = 0.5,
	-- The one ring the plus throws as it lands.
	RING = 0.55,
	-- The plus, in studs across the billboard on the chest, and its ring's reach as a share of it.
	BOARD_STUDS = 3.4,
	PLUS_SHARE = 0.42,
	BAR_SHARE = 0.2,
	RING_REACH = 0.9,
	RING_THICKNESS = 2.5,
	-- The fill's dark: his ink, a hint of violet in the black. Under the pointer it warms a little toward his violet.
	INK = Color3.fromRGB(10, 7, 21),
	INK_LIT = Color3.fromRGB(46, 28, 84),
})

-- Each way along an axis, for the hit box's eight corners.
local SIGNS = table.freeze({ -1, 1 })
-- Each place's pose: two sat back, two out at the door, so a row of open places reads as four different bodies.
local POSES = table.freeze({ "PoseLean", "PoseDoor", "PoseBoss", "PoseEdge" })
-- An R6's joints as Roblox builds them: the part, the part it hangs from, and the joint's two ends.
local SIDE_RIGHT = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local SIDE_LEFT = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
local UPRIGHT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local JOINTS = table.freeze({
	{ Name = "RootJoint", Part = "Torso", From = "HumanoidRootPart", C0 = UPRIGHT, C1 = UPRIGHT },
	{
		Name = "Neck",
		Part = "Head",
		From = "Torso",
		C0 = CFrame.new(0, 1, 0) * UPRIGHT,
		C1 = CFrame.new(0, -0.5, 0) * UPRIGHT,
	},
	{
		Name = "Right Shoulder",
		Part = "Right Arm",
		From = "Torso",
		C0 = CFrame.new(1, 0.5, 0) * SIDE_RIGHT,
		C1 = CFrame.new(-0.5, 0.5, 0) * SIDE_RIGHT,
	},
	{
		Name = "Left Shoulder",
		Part = "Left Arm",
		From = "Torso",
		C0 = CFrame.new(-1, 0.5, 0) * SIDE_LEFT,
		C1 = CFrame.new(0.5, 0.5, 0) * SIDE_LEFT,
	},
	{
		Name = "Right Hip",
		Part = "Right Leg",
		From = "Torso",
		C0 = CFrame.new(1, -1, 0) * SIDE_RIGHT,
		C1 = CFrame.new(0.5, 1, 0) * SIDE_RIGHT,
	},
	{
		Name = "Left Hip",
		Part = "Left Leg",
		From = "Torso",
		C0 = CFrame.new(-1, -1, 0) * SIDE_LEFT,
		C1 = CFrame.new(-0.5, 1, 0) * SIDE_LEFT,
	},
})

export type TGhost = {
	Spot: number,
	Model: Model,
	-- Its root in its pod's seat, facing out of the door.
	Base: CFrame,
	Torso: BasePart,
	-- Its pose, loaded the first time it is in the world (a track loaded on a rig outside it never moves it) and
	-- played while it is there.
	Animator: Animator,
	Pose: Animation,
	Track: AnimationTrack?,
	Highlight: Highlight,
	PlusScale: UIScale,
	Ring: Frame,
	RingStroke: UIStroke,
	-- Offered to the hand now, and when that last changed; whether it closed because a player landed on it.
	IsOpen: boolean,
	ChangedAt: number,
	IsFilled: boolean,
	-- The hand's light and lift, 0 to 1, eased toward whether it is under the pointer.
	Light: number,
	Lift: number,
	PressedAt: number,
	-- What was last written to the Highlight (how much is shown, lit and whitened), the plus's scale and its ring's
	-- Visible, so a body standing still writes none of it again.
	Shown: number,
	Height: number,
	Lit: number,
	Whiten: number,
	Scale: number,
	IsRinging: boolean,
	-- Out of the renderer: closed and done fading. Put back under Folder as it opens again.
	IsGone: boolean,
	Folder: Instance,
	-- The pad's button over the body (Ghost{spot}), and the box last written to it (nil: hidden).
	Button: TextButton,
	ButtonBox: Rect?,
}

local Ghosts = {}

local function part(model: Model, name: string, size: Vector3, offset: CFrame, base: CFrame): BasePart
	local piece = Instance.new("Part")
	piece.Name = name
	-- Only the root is held: the rest hangs off it by the body's joints, so the pose's clip moves it.
	piece.Anchored = name == "HumanoidRootPart"
	piece.Massless = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Material = Enum.Material.SmoothPlastic
	piece.Color = Tune.INK
	piece.Size = size
	piece.CFrame = base * offset
	piece.Parent = model
	return piece
end

-- One bar of the plus, a share of the billboard each way.
local function bar(width: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(width, height)
	frame.BackgroundColor3 = Palette.White
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = frame
	return frame
end

-- The plus on the chest and its ring: one billboard over everything, sized in studs so it grows and shrinks with the
-- body.
local function board(ghost: TGhost, torso: BasePart)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Plus"
	gui.Adornee = torso
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromScale(Tune.BOARD_STUDS, Tune.BOARD_STUDS)
	gui.StudsOffset = Vector3.new(0, -0.35, 0)
	gui.ResetOnSpawn = false

	local plus = Instance.new("Frame")
	plus.Name = "Mark"
	plus.AnchorPoint = Vector2.new(0.5, 0.5)
	plus.Position = UDim2.fromScale(0.5, 0.4)
	plus.Size = UDim2.fromScale(Tune.PLUS_SHARE, Tune.PLUS_SHARE)
	plus.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = plus
	bar(Tune.BAR_SHARE, 1).Parent = plus
	bar(1, Tune.BAR_SHARE).Parent = plus
	plus.Parent = gui

	-- One ring, growing off the plus by pixels at one weight.
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.4)
	ring.Size = UDim2.fromScale(Tune.PLUS_SHARE, Tune.PLUS_SHARE)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.White
	stroke.Thickness = Tune.RING_THICKNESS
	stroke.Parent = ring
	ring.Parent = gui

	gui.Parent = ghost.Model
	ghost.PlusScale = scale
	ghost.Ring = ring
	ghost.RingStroke = stroke
end

-- The pad's button over a body, in `layer` (a ScreenGui in viewport px, the inset included), hidden until Place shows
-- it. Clear: the body under it is what is drawn.
local function padButton(spot: number, layer: ScreenGui): TextButton
	local button = Instance.new("TextButton")
	button.Name = `Ghost{spot}`
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.Text = ""
	button.Visible = false
	button.Parent = layer
	return button
end

-- The body for spot `spot` of `pad`, under `parent`, closed: it rises in once Open says so. Its pad button goes in
-- `layer`.
function Ghosts.Build(pad: BasePart, spot: number, parent: Instance, layer: ScreenGui): TGhost
	local base = PadsCore.SeatAt(pad, spot)
	local model = Instance.new("Model")
	model.Name = `Spot{spot}`

	local pieces: { [string]: BasePart } = {}
	local root = part(model, "HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.identity, base)
	root.Transparency = 1
	pieces.HumanoidRootPart = root
	pieces["Left Leg"] = part(model, "Left Leg", Vector3.new(1, 2, 1), CFrame.new(-0.5, -2, 0), base)
	pieces["Right Leg"] = part(model, "Right Leg", Vector3.new(1, 2, 1), CFrame.new(0.5, -2, 0), base)
	local torso = part(model, "Torso", Vector3.new(2, 2, 1), CFrame.identity, base)
	pieces.Torso = torso
	pieces["Left Arm"] = part(model, "Left Arm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 0, 0), base)
	pieces["Right Arm"] = part(model, "Right Arm", Vector3.new(1, 2, 1), CFrame.new(1.5, 0, 0), base)
	local head = part(model, "Head", Vector3.new(2, 1, 1), CFrame.new(0, 1.5, 0), base)
	pieces.Head = head
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	for _, joint in JOINTS do
		local motor = Instance.new("Motor6D")
		motor.Name = joint.Name
		motor.Part0 = pieces[joint.From]
		motor.Part1 = pieces[joint.Part]
		motor.C0 = joint.C0
		motor.C1 = joint.C1
		motor.Parent = pieces[joint.From]
	end
	model.PrimaryPart = root

	local controller = Instance.new("AnimationController")
	local animator = Instance.new("Animator")
	animator.Parent = controller
	controller.Parent = model
	local clip = podClips.CLIPS[POSES[(spot - 1) % #POSES + 1]]
	local animation = Instance.new("Animation")
	animation.AnimationId = clip.Id

	-- Over the pad's rails and everything else, so the whole body stands out and is a target.
	local highlight = Instance.new("Highlight")
	highlight.Adornee = model
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.FillColor = Tune.INK
	highlight.OutlineColor = Palette.White
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.Parent = model

	local ghost = {
		Spot = spot,
		Model = model,
		Base = base,
		Torso = torso,
		Animator = animator,
		Pose = animation,
		Track = nil,
		Highlight = highlight,
		IsOpen = false,
		ChangedAt = -math.huge,
		IsFilled = false,
		Light = 0,
		Lift = 0,
		PressedAt = -math.huge,
		Shown = 0,
		Height = math.huge,
		Lit = 0,
		Whiten = 0,
		Scale = 0,
		IsRinging = false,
		IsGone = true,
		Folder = parent,
		Button = padButton(spot, layer),
		ButtonBox = nil,
	} :: TGhost
	board(ghost, torso)
	return ghost
end

-- Offers the spot (it rises in) or takes it back: `isFilled` when a player landed on it, so it lifts off in a flash
-- rather than sinking away. Nothing while it already is so.
function Ghosts.Open(ghost: TGhost, isOpen: boolean, isFilled: boolean, now: number)
	if ghost.IsOpen == isOpen then return end
	ghost.IsOpen = isOpen
	ghost.IsFilled = not isOpen and isFilled
	ghost.ChangedAt = now
	if isOpen then
		ghost.IsGone = false
		ghost.PressedAt = -math.huge
		ghost.Model.Parent = ghost.Folder
		-- A track stops with its rig out of the world: started again each time it comes in, each place out of step.
		local track = ghost.Track
		if not track then
			track = ghost.Animator:LoadAnimation(ghost.Pose)
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Action
			ghost.Track = track
		end
		track:Play(0)
		if track.Length > 0 then track.TimePosition = track.Length * ((ghost.Spot * 0.31) % 1) end
	end
end

-- Pressed: it sinks and punches as the invite list opens.
function Ghosts.Press(ghost: TGhost, now: number)
	ghost.PressedAt = now
end

-- The box a body fills: round its torso, square to its pod.
local function boxOf(ghost: TGhost): CFrame
	return ghost.Base.Rotation + ghost.Torso.Position
end

-- How far along `ray` it is hit (in studs), or nil. Only an open body is a target.
function Ghosts.Hit(ghost: TGhost, ray: Ray): number?
	if not ghost.IsOpen then return nil end
	local middle = boxOf(ghost)
	local origin = middle:PointToObjectSpace(ray.Origin)
	local inverse = Vector3.one / middle:VectorToObjectSpace(ray.Direction)
	-- The slab test on all three axes at once. A direction flat along an axis divides to an infinity, which keeps an
	-- origin outside that slab out (both ends land on one side) and one inside it in.
	local a = (-Tune.HIT_HALF - origin) * inverse
	local b = (Tune.HIT_HALF - origin) * inverse
	local near, far = a:Min(b), a:Max(b)
	local enter = math.max(near.X, near.Y, near.Z)
	local leave = math.min(far.X, far.Y, far.Z)
	if enter > leave or leave < 0 then return nil end
	return math.max(enter, 0) * ray.Direction.Magnitude
end

-- Puts its pad button over the body as `camera` sees it: shown only on a pad (`isPad`) while it is open and in front of
-- the camera, written only when the box moves (the shot holds still while it stands).
function Ghosts.Place(ghost: TGhost, camera: Camera, isPad: boolean)
	local box: Rect? = nil
	if isPad and ghost.IsOpen then
		local middle = boxOf(ghost)
		local half = Tune.HIT_HALF
		local low, high = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
		local isSeen = true
		for _, x in SIGNS do
			for _, y in SIGNS do
				for _, z in SIGNS do
					local point = camera:WorldToViewportPoint(middle * (half * Vector3.new(x, y, z)))
					if point.Z <= 0 then isSeen = false end
					local flat = Vector2.new(point.X, point.Y)
					low, high = low:Min(flat), high:Max(flat)
				end
			end
		end
		-- In steps of 4 px: its pose breathes, and the button is not rewritten for that.
		if isSeen then
			box = Rect.new(
				math.round(low.X / 4) * 4,
				math.round(low.Y / 4) * 4,
				math.round(high.X / 4) * 4,
				math.round(high.Y / 4) * 4
			)
		end
	end

	local shown = ghost.ButtonBox
	if box == shown or (box and shown and box.Min == shown.Min and box.Max == shown.Max) then return end
	ghost.ButtonBox = box
	local button = ghost.Button
	if not box then
		button.Visible = false
		return
	end
	button.Position = UDim2.fromOffset(box.Min.X, box.Min.Y)
	button.Size = UDim2.fromOffset(box.Width, box.Height)
	button.Visible = true
end

-- `value` eased toward `goal` at `rate` a second, landing on it once it is within a thousandth, so a body left alone
-- stops writing.
local function ease(value: number, goal: number, rate: number, dt: number): number
	local eased = value + (goal - value) * (1 - math.exp(-rate * dt))
	return if math.abs(goal - eased) < 1e-3 then goal else eased
end

-- One frame of it: `isHovered` while the pointer is on it. Writes only while it is on show; done fading out, it is
-- taken out of the renderer.
function Ghosts.Step(ghost: TGhost, now: number, dt: number, isHovered: boolean)
	if ghost.IsGone then return end
	local since = now - ghost.ChangedAt
	local delay = Tune.ARRIVE_STAGGER * (ghost.Spot - 1)
	-- How much of it is there, and how far its open has come.
	local shown, risen, flash, lifted
	if ghost.IsOpen then
		risen = Motion.Decelerate(Progress(since, 0, Tune.ARRIVE, delay))
		shown = Motion.Out(Progress(since, 0, Tune.ARRIVE * 0.6, delay))
		flash = 0
		lifted = 0
	elseif ghost.IsFilled then
		local t = Progress(since, 0, Tune.FILL)
		risen = 1
		shown = 1 - Motion.Accelerate(t)
		flash = 1 - Motion.Out(t)
		lifted = Tune.FILL_RISE * Motion.Decelerate(t)
	else
		local t = Progress(since, 0, Tune.LEAVE)
		risen = 1 - Motion.Accelerate(t)
		shown = 1 - t
		flash = 0
		lifted = 0
	end
	if shown <= 0 and not ghost.IsOpen then
		ghost.IsGone = true
		ghost.Model.Parent = nil
		return
	end

	local goal = if isHovered and ghost.IsOpen then 1 else 0
	local light = ease(ghost.Light, goal, Tune.LIGHT_RATE, dt)
	local lift = ease(ghost.Lift, goal, Tune.LIFT_RATE, dt)
	ghost.Light, ghost.Lift = light, lift
	local pressed = Motion.Bump(Progress(now, ghost.PressedAt, Tune.PRESS))

	-- Its one ring is thrown as it lands, its plus popping in with it.
	local landed = Tune.ARRIVE + delay
	local ring = if ghost.IsOpen then Progress(since, 0, Tune.RING, landed * 0.7) else 1

	-- Its pose is the clip's: the root is written only while something lifts or dips it.
	local height = Tune.ARRIVE_DROP * (1 - risen) + Tune.HOVER_LIFT * lift - Tune.PRESS_DIP * pressed + lifted
	if height ~= ghost.Height then
		ghost.Height = height
		ghost.Model:PivotTo(ghost.Base * CFrame.new(0, height, 0))
	end

	-- Every property write is an engine call, and a standing body changes nothing but its height: the rest is written
	-- only while it moves.
	local whiten = math.max(flash, Tune.PRESS_FLASH * pressed)
	if shown ~= ghost.Shown or light ~= ghost.Lit or whiten ~= ghost.Whiten then
		ghost.Shown, ghost.Lit, ghost.Whiten = shown, light, whiten
		local highlight = ghost.Highlight
		highlight.FillTransparency = 1 - shown
		highlight.OutlineTransparency = 1 - shown
		highlight.FillColor = Tune.INK:Lerp(Tune.INK_LIT, light):Lerp(Palette.White, whiten)
		highlight.OutlineColor = Palette.White:Lerp(Palette.Gold, light)
	end

	local pop = if ghost.IsOpen then Motion.Decelerate(Progress(since, 0, Tune.ARRIVE * 0.8, landed * 0.6)) else 1
	local scale = shown * pop * (1 + Tune.HOVER_PLUS * light + Tune.PRESS_PUNCH * pressed)
	if scale ~= ghost.Scale then
		ghost.Scale = scale
		ghost.PlusScale.Scale = scale
	end
	local isRinging = ring < 1 and shown > 0
	if isRinging ~= ghost.IsRinging then
		ghost.IsRinging = isRinging
		ghost.Ring.Visible = isRinging
	end
	if isRinging then
		local reach = 1 + Tune.RING_REACH * Motion.Decelerate(ring)
		ghost.Ring.Size = UDim2.fromScale(Tune.PLUS_SHARE * reach, Tune.PLUS_SHARE * reach)
		ghost.RingStroke.Transparency = ring
		ghost.RingStroke.Color = Palette.White:Lerp(Palette.Gold, light)
	end
end

return Ghosts
