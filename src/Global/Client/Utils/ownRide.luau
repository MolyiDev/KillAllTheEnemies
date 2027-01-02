-- What of their own body a player sees in first person while a ride carries it: the ride and the rider's legs (with what is
-- worn on them), never the torso, the head or the arms. The ride's own code, the worn pieces and the legs' pose all ask here,
-- and here alone is each ride's own view of itself tuned (OWN). Nobody else's screen, and no third person, is touched by it.
--
-- A new ride: its seat's pose says its name (TSeatPose.Ride), it draws itself by Fade and Shift, and it has a line in OWN.
-- Required by the PlayerScripts path alone: each path is a copy of its own, and this one has state.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)

-- One ride in its rider's own first person. Studs (x right, y up, z back, by the way the view goes) and degrees (x tips the
-- front up, y turns it left, z tips the right side up), at an avatar's own size, all about the hips and all none by default.
export type TOwn = {
	-- The ride moved and turned, its rider's legs with it.
	Move: Vector3,
	Turn: Vector3,
	-- The ride rises and tips, the eye does not: how much of its back's rise over its rest, and of its pitch and roll, is
	-- taken out of this view (0 to 1). The legs go with it, so nobody comes off the seat.
	Steady: number?,
	-- How much of its back's going ahead and falling behind under its rider is taken out (0 to 1).
	SteadyAlong: number?,
	-- The least `Crown`, a point its back carries (studs off the back's joint, the ride's own way: -z its front; nil: the
	-- joint itself), is under the eye: eased into, and the whole ride is lowered by it.
	Ceiling: number?,
	Crown: Vector3?,
	-- The legs, on top of that, and each swung out about its own hip.
	Legs: Vector3,
	LegsTurn: Vector3,
	Spread: number,
	-- The legs are not drawn (the snake stands in for them).
	IsLegless: boolean?,
	-- A joint or a bone of the ride's moved and turned about itself, by its name: what ducks out of the eye's way. The toad's
	-- bones: Body, Jaw, Eyes, Garden, Lure, Bud, Toadlet, ArmL and so on; an Animal Box ride's parts (Told/<Name>: "Neck",
	-- "GhostTail") and their bones by number ("Neck.2", "Fox.5"). What hangs on it goes with it. The broom has none.
	Ducks: { [string]: { Move: Vector3?, Turn: Vector3? } },
	-- Parts of an Animal Box ride that are not drawn at all (the toad is one mesh, the broom is drawn whole).
	Out: { [string]: true },
}

local NONE = Vector3.zero
local STEP = "OwnRide"

local OWN: { [string]: TOwn } = {
	-- Its lantern leans to the left and low: upright it hangs on the crosshair at every glance down.
	ToadRide = {
		Move = Vector3.new(0, -0.15, 0),
		Turn = NONE,
		Steady = 0.8,
		SteadyAlong = 0.8,
		Legs = NONE,
		LegsTurn = NONE,
		Spread = 0,
		Ducks = { Lure = { Move = Vector3.new(0, -0.7, 0), Turn = Vector3.new(-12, 0, -24) } },
		Out = {},
	},
	-- As high as a horse: its back is brought down under the eye, neck and head laid low ahead (dragonBody/Mount's DUCK).
	DragonRide = {
		Move = Vector3.new(0, -1.75, 0.1),
		Turn = NONE,
		Steady = 0.82,
		SteadyAlong = 0.8,
		Legs = NONE,
		LegsTurn = NONE,
		Spread = 0,
		Ducks = {},
		Out = {},
	},
	-- Stood facing ahead on the back half of its shell, leaning back: side on, the front leg's flat top hid the shell and the gun.
	TurtleSurf = {
		Move = Vector3.new(-0.3, -0.05, -1.35),
		Turn = NONE,
		Steady = 0.5,
		SteadyAlong = 0.3,
		Legs = Vector3.new(0, -0.1, 1.05),
		LegsTurn = Vector3.new(28, 35, 0),
		Spread = -5,
		Ducks = {},
		Out = {},
	},
	-- (Its head goes down by its own motion: GhostFox's DUCK_OWN.)
	GhostFox = {
		Move = Vector3.new(0, -0.15, 0.15),
		Turn = NONE,
		Steady = 0.9,
		SteadyAlong = 0.8,
		Legs = Vector3.new(0, 0.2, -0.45),
		LegsTurn = NONE,
		Spread = 6,
		Ducks = {},
		Out = {},
	},
	-- (Which way it lies is its own motion's: SnakeBody's layOwn. It hangs on the torso as drawn: Rig's Torso.)
	SnakeBody = {
		Move = Vector3.new(-0.1, 0.1, -1.1),
		Turn = NONE,
		Steady = 0.4,
		Legs = NONE,
		LegsTurn = NONE,
		Spread = 0,
		IsLegless = true,
		Ducks = {},
		Out = {},
	},
	-- (Measured: at level the crosshair is never covered. Its lamp leans out to the left, off the middle of a glance down.)
	MineCart = {
		Move = Vector3.new(0, -0.85, 0.1),
		Turn = NONE,
		Steady = 0.8,
		SteadyAlong = 0.6,
		Ceiling = 1.55,
		Crown = Vector3.new(0, 3.36, -2.28),
		Legs = Vector3.new(0, -0.5, 0),
		LegsTurn = NONE,
		Spread = 0,
		Ducks = { Lantern = { Move = Vector3.new(-0.2, -0.1, 0) } },
		Out = {},
	},
	BroomRide = { Move = NONE, Turn = NONE, Legs = NONE, LegsTurn = NONE, Spread = 0, Ducks = {}, Out = {} },
}

local Tune = table.freeze({
	-- Where the eye stands off the root in first person (CameraController's HEAD_OFFSET and FIRST_PERSON_OFFSET), and how far
	-- from there the camera is still taken for that eye: a scene's, a held shot's or a turret's is somebody looking on.
	EYE = Vector3.new(0, 2, 0),
	NEAR = 3,
	-- How fast a ride takes its own view's place, and gives it back (a second).
	RATE = 14,
	MAX_DT = 1 / 20,
	-- A body seen less than this much through is no body to look down on (a revive's pile).
	CLEAR = 0.5,
	-- How softly a ride goes over into its Ceiling (studs).
	SOFT = 0.12,
})
local LEGS = table.freeze({ ["Right Leg"] = true, ["Left Leg"] = true }) :: { [string]: boolean }
-- The hips under the root, which everything here turns about.
local HIPS = CFrame.new(0, -1, 0)
local UNHIPS = HIPS:Inverse()

local ownRide = {}

-- Goes up as what is shown changes: who writes many parts by Fade writes them again then.
ownRide.Version = 0

type TBody = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Torso: BasePart,
	Head: BasePart,
}

local body: TBody? = nil
local ride: string? = nil
local own: TOwn? = nil
local isShown = false
-- How far the ride has taken its own view's place (0 to 1), and what that makes of its numbers.
local share = 0
-- Its own place (Move, Turn) and its legs' on that, and the two with what the ride's back does this frame taken out.
local base = CFrame.identity
local legsBase = CFrame.identity
local shift: CFrame? = nil
local legsShift: CFrame? = nil
-- The ride's back this frame and at rest, as it told them last (Shift).
local back: CFrame? = nil
local restBack = CFrame.identity
local spread = 0
local ducks: { [string]: CFrame }? = nil
-- The legs and what the character itself has on them, gathered again once something came into it.
local legParts: { Instance } = {}
local isStale = false
local arrivals: RBXScriptConnection? = nil
local lookedAt = 0

local function turned(degrees: Vector3): CFrame
	return CFrame.Angles(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
end

local function about(move: Vector3, turn: Vector3): CFrame
	return CFrame.new(move) * HIPS * turned(turn) * UNHIPS
end

local function isDrawn(instance: Instance): boolean
	return instance:IsA("BasePart") or instance:IsA("Decal")
end

local function addDrawn(holder: Instance)
	if isDrawn(holder) then table.insert(legParts, holder) end
	for _, piece in holder:GetDescendants() do
		if isDrawn(piece) then table.insert(legParts, piece) end
	end
end

-- Whether `worn` (an Accessory) hangs on a leg.
function ownRide.IsOnLeg(worn: Instance): boolean
	local handle = worn:FindFirstChildWhichIsA("BasePart")
	if not handle then return false end
	for _, joint in handle:GetChildren() do
		if not joint:IsA("JointInstance") then continue end
		local part0, part1 = joint.Part0, joint.Part1
		if (part0 and LEGS[part0.Name]) or (part1 and LEGS[part1.Name]) then return true end
	end
	return false
end

local function gatherLegs(model: Model)
	isStale = false
	table.clear(legParts)
	for _, child in model:GetChildren() do
		if LEGS[child.Name] or (child:IsA("Accessory") and ownRide.IsOnLeg(child)) then addDrawn(child) end
	end
end

local function writeLegs(fade: number)
	for _, piece in legParts do
		(piece :: any).LocalTransparencyModifier = fade
	end
end

-- The camera is the rider's own eye, with the body fading or faded for it, and nothing else hides the body.
local function isSeen(found: TBody): boolean
	if found.Head.LocalTransparencyModifier <= 0 or found.Humanoid.Health <= 0 then return false end
	if found.Torso.Transparency > Tune.CLEAR or hiddenBodies.Is(found.Model) then return false end
	local eye = found.Root.CFrame * (Tune.EYE + found.Humanoid.CameraOffset)
	return (Workspace.CurrentCamera.CFrame.Position - eye).Magnitude < Tune.NEAR
end

-- What takes `found.Steady` of its back's rise and tilt out, about the back itself, whichever way it is turned.
local function steadied(found: TOwn, at: CFrame, rest: CFrame): CFrame
	local steady, along = (found.Steady or 0) * share, (found.SteadyAlong or 0) * share
	local position = at.Position
	local off = position - rest.Position
	local put = CFrame.new(position - Vector3.new(off.X * along, off.Y * steady, off.Z * along))
	local look = at.LookVector
	local level = CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
	local up, wanted = at.UpVector, level * rest.UpVector
	local axis = up:Cross(wanted)
	local sine = axis.Magnitude
	if sine > 1e-4 then
		put *= CFrame.fromAxisAngle(axis / sine, math.atan2(sine, up:Dot(wanted)) * steady)
	end
	return put * CFrame.new(-position)
end

-- Where all of it puts the ride and the legs this frame.
local function place()
	local found, at = own, back
	if share == 0 or not found then
		shift, legsShift = nil, nil
		return
	end

	local moved = base
	if at and (found.Steady or found.SteadyAlong) then moved = base * steadied(found, at, restBack) end
	if at and found.Ceiling then
		local over = (moved * at * (found.Crown or NONE)).Y - (Tune.EYE.Y - found.Ceiling)
		local lower = Tune.SOFT * math.log(1 + math.exp(math.min(over / Tune.SOFT, 50)))
		moved = CFrame.new(0, -lower * share, 0) * moved
	end
	local legs = moved * legsBase
	shift = if moved == CFrame.identity then nil else moved
	legsShift = if legs == CFrame.identity then nil else legs
end

local function setShare(value: number)
	share = value
	local found = own
	if value == 0 or not found then
		spread, ducks = 0, nil
		place()
		return
	end

	base = CFrame.identity:Lerp(about(found.Move, found.Turn), value)
	legsBase = CFrame.identity:Lerp(about(found.Legs, found.LegsTurn), value)
	place()
	spread = math.rad(found.Spread) * value
	if next(found.Ducks) == nil then return end
	local held = ducks or {}
	for name, duck in found.Ducks do
		held[name] = CFrame.identity:Lerp(CFrame.new(duck.Move or NONE) * turned(duck.Turn or NONE), value)
	end
	ducks = held
end

-- What is shown this frame, worked out once a frame by whoever asks first (keyed on `time()`), after the camera's own step.
local function look()
	local now = time()
	if now == lookedAt then return end
	local dt = math.min(now - lookedAt, Tune.MAX_DT)
	lookedAt = now
	local found = body
	if not found then return end

	local wasShown = isShown
	isShown = ride ~= nil and isSeen(found)
	if isShown ~= wasShown then
		ownRide.Version += 1
	end
	local goal = if isShown then found.Head.LocalTransparencyModifier else 0
	if share ~= goal then
		local eased = share + (goal - share) * (1 - math.exp(-Tune.RATE * dt))
		setShare(if math.abs(eased - goal) < 1e-3 then goal else eased)
	end

	if wasShown and not isShown and not (own and own.IsLegless) then writeLegs(found.Head.LocalTransparencyModifier) end
end

-- The PlayerModule fades the whole character as one, legs too, and in full first person writes it again every frame: they are put
-- back right after it, in the same frame (asked for anywhere else, they were gone for a frame whenever two frames shared a `time()`).
local function keepLegs()
	look()
	local found = body
	if not found or not isShown or (own and own.IsLegless) then return end
	if isStale then gatherLegs(found.Model) end
	for _, piece in legParts do
		if (piece :: any).LocalTransparencyModifier ~= 0 then (piece :: any).LocalTransparencyModifier = 0 end
	end
end

local function letGo()
	if body then RunService:UnbindFromRenderStep(STEP) end
	if arrivals then arrivals:Disconnect() end
	arrivals = nil
	local found = body
	if found and isShown then
		if not (own and own.IsLegless) then writeLegs(found.Head.LocalTransparencyModifier) end
		ownRide.Version += 1
	end
	body, ride, own, isShown, back = nil, nil, nil, false, nil
	table.clear(legParts)
	setShare(0)
end

local function bodyOf(model: Model): TBody?
	local humanoid, root = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("HumanoidRootPart")
	local torso, head = model:FindFirstChild("Torso"), model:FindFirstChild("Head")
	if not humanoid or not root or not torso or not head then return nil end
	if not root:IsA("BasePart") or not torso:IsA("BasePart") or not head:IsA("BasePart") then return nil end
	return { Model = model, Humanoid = humanoid, Root = root, Torso = torso, Head = head }
end

-- The local player's body `model` sits on ride `name` (its seat's pose says which), nil for on none: BodyPoseController's
-- word, every frame it poses the body.
function ownRide.Carry(model: Model, name: string?)
	local found = body
	if name == ride and (found == nil or found.Model == model) then return end
	letGo()
	if not name then return end
	local made = bodyOf(model)
	if not made then return end
	body, ride, own, isStale = made, name, OWN[name], true
	-- The PlayerModule's camera, and its fade, step at Camera; CameraController's layers on it one after.
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, frameLabel(STEP, keepLegs))
	arrivals = model.DescendantAdded:Connect(function()
		isStale = true
	end)
end

-- Whether `model` is the local player's own, on a ride they see in first person now.
function ownRide.IsShown(model: Model): boolean
	look()
	return isShown and body ~= nil and body.Model == model
end

-- The LocalTransparencyModifier of the ride under `model`, whose head wears `fade`.
function ownRide.Fade(model: Model, fade: number): number
	return if fade > 0 and ownRide.IsShown(model) then 0 else fade
end

-- The same of `worn`, something of the local player's own worn outside the character (wornLooks), and of its part `name`.
function ownRide.WornFade(worn: Instance, fade: number): number
	look()
	if fade <= 0 or not isShown then return fade end
	if worn.Name == ride then return 0 end
	return if own and not own.IsLegless and worn:IsA("Accessory") and ownRide.IsOnLeg(worn) then 0 else fade
end

-- Whether part `name` of a ride shown is left out of its rider's own view.
function ownRide.IsOut(worn: Instance, name: string): boolean
	return isShown and worn.Name == ride and own ~= nil and own.Out[name] == true
end

-- How far the ride under `model` is moved in its rider's own view, in the root's space at an avatar's own size; nil for not at all.
-- The ride tells what it does under its rider as it asks, before the legs are posed: its back this frame and as it stands (its
-- front -z), in the same space. Untold, it is the last told.
function ownRide.Shift(model: Model, at: CFrame?, rest: CFrame?): CFrame?
	look()
	if not body or body.Model ~= model then return nil end
	if at and rest then
		back, restBack = at, rest
		place()
	end
	return shift
end

-- The same of the rider's legs, and how far each is swung out about its hip (radians).
function ownRide.Legs(model: Model): (CFrame?, number)
	look()
	if not body or body.Model ~= model then return nil, 0 end
	return legsShift, spread
end

-- What each of the ride's joints and bones named here is moved by after its own move; nil for none.
function ownRide.Ducks(model: Model): { [string]: CFrame }?
	look()
	return if body and body.Model == model then ducks else nil
end

return ownRide
