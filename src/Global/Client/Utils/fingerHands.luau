-- Fingers for SIGNS on an R6 arm: rock, paper, scissors, a point, a V. The user's rule (2026-12-21): only for what
-- cannot be said without hands. Worn for the sign, one or two on screen, and removed after it; never a body's everyday
-- hands, never to hold a gun or a prop.
-- There is no hand (Assets/models/Hands/round3, Models.md 130): THE PALM IS THE SQUARE END OF THE ARM. Four square bars go
-- on from the arm's back edge, flush with its faces and wearing its own bevel, and the thumb from the opposite corner, in
-- the arm's own colour and material, so nothing parts them from it. Each joint turns about the edge that keeps it shut: the
-- crease on the back as a finger folds, the inner one as it tips back.
-- ONE SKINNED MESH a side (hand.py): a bend is one crease that both bones share, so nothing opens or pokes out of it.
-- The caller steps it on its own clock; a hand at rest costs a check. What an arm wears or holds is not touched.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local fingerHands = {}

export type TLook = {
	Skin: Color3,
	-- A fingerless glove: the arm's end in this colour; nil is a bare hand, all of it in `Skin`.
	Glove: Color3?,
}

-- A sign is acted as a list of these, given to Act as each comes due: { second, shape, rate, twist, bend, damping }. The
-- twist is the whole arm's to make (RollOf: there is no wrist), the bend tips the raised fingers alone.
export type TBeat = { any }

export type THand = {
	Arm: BasePart,
	-- What it is parented to the character in; empty until the meshes have come (Warm).
	Model: Model,
	-- 1 the right hand, -1 the left.
	Side: number,
	Look: TLook,
	Joints: { Bone },
	-- Each channel now, its speed and where it goes; where it goes next, and in how long.
	Value: { number },
	Speed: { number },
	Goal: { number },
	Next: { number },
	Wait: { number },
	Rate: number,
	Damp: number,
	IsMoving: boolean,
	IsWorn: boolean,
}

local Tune = table.freeze({
	-- A shape's spring: radians a second and damping (a little past, then home).
	RATE = 24,
	DAMP = 0.62,
	-- Each finger's own rate, and how much later than the first it starts at RATE (seconds): closing runs from the
	-- little finger to the thumb, opening from the thumb to the little finger.
	RATES = { 1.08, 1, 0.94, 0.9, 0.96 },
	LATE = 0.022,
	STEP = 1 / 90,
	STEPS = 6,
	STILL = 0.002,
	STILL_SPEED = 0.02,
})

-- Studs, on an arm 2 tall. Measured off the reference (fit2.py: its camera and its bends from the corners it shows).
local WIDE = 0.24
local FINGER_BONES = table.freeze({ "Index", "Middle", "Ring", "Pinky" })

-- Each finger's folds at its root, middle and end (toward the palm; under 0 tips back) and its lean to the thumb's side;
-- the thumb's: out to the side and over toward the fingers, at its root, then at its middle. Degrees.
local FINGERS, THUMB, SHAPE_CHANNELS = 4, 17, 20
local TWIST, BEND, CHANNELS = 21, 22, 22
local function shape(...: number): { number }
	local values = { ... }
	for i, value in values do
		values[i] = math.rad(value)
	end
	return table.freeze(values)
end
local SHAPES: { [string]: { number } } = table.freeze({
	-- stylua: ignore start
	Relaxed = shape(
		3, 12, 10, 4,
		5, 15, 12, 1,
		7, 18, 14, -2,
		9, 21, 16, -6,
		8, 2, -6, 2
	),
	Open = shape(
		-42, 4, 5, 9,
		-42, 3, 4, 4,
		-38, 5, 4, -5,
		-28, 8, 5, -18,
		80, -6, 0, -4
	),
	-- The reference's own fist (round3/match.py), its thumb down the front: the game's is Rock, its thumb folded over.
	Fist = shape(
		7, 56, 49, 4,
		5, 57, 52, 2,
		8, 56, 50, -1,
		8, 53, 46, -4,
		-26, 28, -6, 4
	),
	Rock = shape(
		7, 56, 49, 4,
		5, 57, 52, 2,
		8, 56, 50, -1,
		8, 53, 46, -4,
		-20, 2, -62, 0
	),
	Scissors = shape(
		-16, 3, 3, 14,
		-16, 3, 3, -8,
		8, 56, 50, -1,
		8, 53, 46, -4,
		-20, 2, -62, 0
	),
	Point = shape(
		0, 2, 2, 3,
		5, 57, 52, 2,
		8, 56, 50, -1,
		8, 53, 46, -4,
		-20, 2, -62, 0
	),
	-- A fist let loose a little between two blows; the scissors shut; an open hand cupped.
	Loose = shape(
		2, 46, 42, 4,
		1, 47, 42, 2,
		4, 46, 41, -1,
		5, 44, 38, -4,
		-10, 4, -40, 0
	),
	Snip = shape(
		-16, 3, 3, 0,
		-16, 3, 3, 1,
		8, 56, 50, -1,
		8, 53, 46, -4,
		-20, 2, -62, 0
	),
	Cup = shape(
		-12, 26, 24, 5,
		-10, 28, 26, 2,
		-8, 30, 26, -3,
		-4, 30, 26, -9,
		46, -4, -8, -4
	),
	-- The V held up for a photo: the scissors wider open.
	Vee = shape(
		-16, 3, 3, 20,
		-16, 3, 3, -13,
		8, 56, 50, -1,
		8, 53, 46, -4,
		-20, 2, -62, 0
	),
	-- stylua: ignore end
})

-- The meshes Roblox made of the uploaded Models (ids.json), their sizes, and where their middles are from the arm's end.
local HAND_SIZE, HAND_MIDDLE = Vector3.new(1.008, 0.904, 1.008), Vector3.new(0, -0.352, 0)
local MESHES: { [string]: { Id: string, Size: Vector3, Middle: Vector3 } } = table.freeze({
	HandR = { Id = "rbxassetid://111855107781998", Size = HAND_SIZE, Middle = HAND_MIDDLE },
	HandL = { Id = "rbxassetid://127944891843549", Size = HAND_SIZE, Middle = HAND_MIDDLE },
	Glove = {
		Id = "rbxassetid://119210830596581",
		Size = Vector3.new(1.016, 0.178, 1.016),
		Middle = Vector3.new(0, 0.081, 0),
	},
})
-- hand.py's bones: Roblox hands a mesh made by its id over without them, so they are made here by the names its skin asks
-- for (name, the bone it hangs on, where it is from the arm's end; the right hand's, the left's mirrored).
local BONES = table.freeze({
	{ "Palm", nil, Vector3.zero },
	{ "Index1", "Palm", Vector3.new(0.384, -0.004, -0.384) },
	{ "Index2", "Index1", Vector3.new(0.384, -0.224, -0.384) },
	{ "Index3", "Index2", Vector3.new(0.384, -0.474, -0.384) },
	{ "Middle1", "Palm", Vector3.new(0.384, -0.004, -0.128) },
	{ "Middle2", "Middle1", Vector3.new(0.384, -0.224, -0.128) },
	{ "Middle3", "Middle2", Vector3.new(0.384, -0.484, -0.128) },
	{ "Ring1", "Palm", Vector3.new(0.384, -0.004, 0.128) },
	{ "Ring2", "Ring1", Vector3.new(0.384, -0.224, 0.128) },
	{ "Ring3", "Ring2", Vector3.new(0.384, -0.474, 0.128) },
	{ "Pinky1", "Palm", Vector3.new(0.384, -0.004, 0.384) },
	{ "Pinky2", "Pinky1", Vector3.new(0.384, -0.204, 0.384) },
	{ "Pinky3", "Pinky2", Vector3.new(0.384, -0.434, 0.384) },
	{ "Thumb1", "Palm", Vector3.new(-0.384, -0.004, -0.384) },
	{ "Thumb2", "Thumb1", Vector3.new(-0.384, -0.294, -0.384) },
} :: { { any } })

local templates: { [string]: MeshPart }? = nil
local isAsked = false
-- Its meshes have all come, or been given up on.
local isDone = false
local waiting: { THand } = {}

-- A turn `r` about `x, z` on the plane a bone starts from.
local function about(r: CFrame, x: number, z: number): CFrame
	local pivot = Vector3.new(x, 0, z)
	return CFrame.new(pivot) * r * CFrame.new(-pivot)
end

-- Folded toward the palm by `angle` on the back's crease. `isRoot`: where it leaves the arm it tips back on its inner edge.
local function fold(angle: number, side: number, half: number, isRoot: boolean?): CFrame
	return about(CFrame.Angles(0, 0, -angle * side), (if isRoot and angle < 0 then -half else half) * side, 0)
end

-- Leaned to the thumb's side by `angle`, shut on the side it leaves.
local function lean(angle: number, half: number): CFrame
	return about(CFrame.Angles(angle, 0, 0), 0, if angle > 0 then half else -half)
end

-- Every joint where its channels have it.
local function write(hand: THand)
	local joints, value, side = hand.Joints, hand.Value, hand.Side
	if #joints == 0 then return end
	local half = WIDE / 2 * hand.Arm.Size.Y / 2
	local bend = value[BEND]
	for finger = 1, FINGERS do
		local c, j = finger * 4 - 3, finger * 3 - 2
		local root, middle = value[c], value[c + 1]
		-- the bend tips the raised fingers alone: a folded one stays shut
		root += bend * math.clamp(1 - middle / 0.6, 0, 1)
		joints[j].Transform = lean(value[c + 3], half) * fold(root, side, half, true)
		joints[j + 1].Transform = fold(middle, side, half)
		joints[j + 2].Transform = fold(value[c + 2], side, half)
	end
	-- swung in and over at once, its root's sunk corner would come out of the arm's front: held in by as much
	local out, over = value[THUMB], value[THUMB + 1]
	local proud = 2 * half * math.max(-math.sin(out), 0) * math.max(math.sin(over), 0)
	joints[13].Transform = CFrame.new(0, 0, proud) * lean(out, half) * fold(-over, side, half, true)
	joints[14].Transform = lean(value[THUMB + 2], half) * fold(-value[THUMB + 3], side, half)
end

-- The hand in what its body wears. Roblox lays a Shirt over a body part's skin only on a Humanoid's own parts, so its holder is
-- a body of one part, as the first person's arms are (ViewmodelController): an R15 hand, the one kind that may be a skinned mesh.
local function dress(hand: THand, fingers: MeshPart)
	local shirt = (hand.Arm.Parent :: Instance):FindFirstChildOfClass("Shirt")
	if not shirt then return end
	fingers.Name = if hand.Side > 0 then "RightHand" else "LeftHand"
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.EvaluateStateMachine = false
	humanoid.Parent = hand.Model
	shirt:Clone().Parent = hand.Model
end

local function build(hand: THand)
	local made = templates
	if not made then return end
	local arm, side, look, model = hand.Arm, hand.Side, hand.Look, hand.Model
	local scale = arm.Size.Y / 2

	local function wear(name: string, color: Color3): MeshPart
		local part = made[name]:Clone()
		if scale ~= 1 then
			part.Size *= scale
			for _, bone in part:GetDescendants() do
				if bone:IsA("Bone") then
					bone.Position *= scale
				end
			end
		end
		part.Color = color
		-- a bare hand is the arm carried on; a gloved one is among painted armour, which has no plastic's grain
		part.Material = if look.Glove then Enum.Material.SmoothPlastic else arm.Material
		part.Reflectance = arm.Reflectance
		part.Anchored = false
		part.Massless = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = arm, part
		weld.C0 = CFrame.new(0, -arm.Size.Y / 2, 0) * CFrame.new(MESHES[name].Middle * scale)
		weld.Parent = part
		part.Parent = model
		return part
	end

	local fingers = wear(if side > 0 then "HandR" else "HandL", look.Skin)
	if look.Glove then
		wear("Glove", look.Glove)
	else
		dress(hand, fingers)
	end
	local joints = hand.Joints
	for finger, name in FINGER_BONES do
		for i = 1, 3 do
			joints[finger * 3 - 3 + i] = fingers:FindFirstChild(`{name}{i}`, true) :: Bone
		end
	end
	joints[13] = fingers:FindFirstChild("Thumb1", true) :: Bone
	joints[14] = fingers:FindFirstChild("Thumb2", true) :: Bone
	write(hand)
end

local function shapeOf(name: string): { number }
	local found = SHAPES[name]
	if found then return found end
	if RunService:IsStudio() then error(`fingerHands: no shape "{name}"`, 3) end
	return SHAPES.Relaxed
end

-- The skin's bones on a hand's mesh, as BONES has them.
local function addBones(mesh: MeshPart, name: string)
	local side = if name == "HandR" then 1 else -1
	local made: { [string]: Bone } = {}
	local places: { [string]: Vector3 } = {}
	for _, spec in BONES do
		local at = spec[3] * Vector3.new(side, 1, 1)
		local holder = if spec[2] then made[spec[2]] else nil
		local bone = Instance.new("Bone")
		bone.Name = spec[1]
		bone.Position = at - (if holder then places[spec[2]] else MESHES[name].Middle)
		bone.Parent = holder or mesh
		made[spec[1]], places[spec[1]] = bone, at
	end
end

-- Every mesh has come, or been given up on: the hands worn meanwhile are drawn, or, with one missing, none ever is.
local function arrive(made: { [string]: MeshPart })
	isDone = true
	if made.HandR and made.HandL and made.Glove then
		templates = made
		for _, hand in waiting do
			if hand.IsWorn then build(hand) end
		end
	end
	table.clear(waiting)
end

-- Fetches the meshes in the background, once. A hand worn before they have come is drawn as soon as they do.
function fingerHands.Warm()
	if isAsked then return end
	isAsked = true
	-- a place that holds them (an offline run with Assets' copy mounted) is used as it is
	local models = ReplicatedStorage:FindFirstChild("Models")
	local held: any = if models then models:FindFirstChild("Hands") else nil
	if held then
		templates = { HandR = held.HandR, HandL = held.HandL, Glove = held.Glove }
		isDone = true
		return
	end

	local made: { [string]: MeshPart } = {}
	local coming = 0
	for _ in MESHES do
		coming += 1
	end
	for name, spec in MESHES do
		task.spawn(function()
			local ok, part = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(spec.Id), {
					RenderFidelity = Enum.RenderFidelity.Precise,
					CollisionFidelity = Enum.CollisionFidelity.Box,
				})
			end)
			coming -= 1
			if ok and part then
				local mesh = part :: MeshPart
				mesh.Name = name
				mesh.Size = spec.Size
				if name ~= "Glove" then addBones(mesh, name) end
				made[name] = mesh
			else
				warn(`fingerHands: no {name} ({part})`)
			end
			if coming == 0 then arrive(made) end
		end)
	end
end

-- What a hand is made of, for a warm of it (warmAssets.Set) once the meshes are here: nil while they are still coming,
-- empty when one never came.
function fingerHands.Pieces(): { Instance }?
	if not isDone then return nil end
	local pieces: { Instance } = {}
	for _, part in templates or {} do
		table.insert(pieces, part)
	end
	return pieces
end

-- Fingers on `model`'s `side` arm, Relaxed. Never yields; sized by the arm.
function fingerHands.Wear(model: Model, side: "Left" | "Right", look: TLook): THand
	local arm = model:FindFirstChild(`{side} Arm`) :: BasePart
	local holder = Instance.new("Model")
	holder.Name = `{side}FingerHand`
	holder.Parent = model
	local value = table.create(CHANNELS, 0)
	table.move(SHAPES.Relaxed, 1, SHAPE_CHANNELS, 1, value)
	local hand: THand = {
		Arm = arm,
		Model = holder,
		Side = if side == "Right" then 1 else -1,
		Look = look,
		Joints = {},
		Value = value,
		Speed = table.create(CHANNELS, 0),
		Goal = table.clone(value),
		Next = table.clone(value),
		Wait = table.create(CHANNELS, 0),
		Rate = Tune.RATE,
		Damp = Tune.DAMP,
		IsMoving = false,
		IsWorn = true,
	}
	fingerHands.Warm()
	if templates then
		build(hand)
	elseif not isDone then
		table.insert(waiting, hand)
	end
	return hand
end

-- The fingers sprung to the shape `name`, each on its own time.
function fingerHands.Pose(hand: THand, name: string, rate: number?, damp: number?)
	local to = shapeOf(name)
	local coming, value, waits = hand.Next, hand.Value, hand.Wait
	hand.Rate, hand.Damp = rate or Tune.RATE, damp or Tune.DAMP
	local closing = 0
	for finger = 1, FINGERS do
		local c = finger * 4 - 3
		for channel = c, c + 2 do
			closing += to[channel] - value[channel]
		end
	end
	local late = Tune.LATE * Tune.RATE / hand.Rate
	for channel = 1, SHAPE_CHANNELS do
		if coming[channel] == to[channel] then continue end
		-- 1 to 4 from the index, 5 the thumb
		local finger = (channel + 3) // 4
		local order = if finger >= 5 then 4 else 4 - finger
		waits[channel] = late * (if closing > 0 then order else 4 - order)
		coming[channel] = to[channel]
		hand.IsMoving = true
	end
end

-- The shape `name` at once.
function fingerHands.Set(hand: THand, name: string)
	local to = shapeOf(name)
	for _, into in { hand.Value, hand.Goal, hand.Next } do
		table.move(to, 1, SHAPE_CHANNELS, 1, into)
	end
	for channel = 1, SHAPE_CHANNELS do
		hand.Speed[channel], hand.Wait[channel] = 0, 0
	end
	write(hand)
end

-- The arm's roll to come to (`twist`, RollOf), and the raised fingers tipped by `bend` toward the palm (under 0 back). Radians.
function fingerHands.Turn(hand: THand, twist: number, bend: number, isAtOnce: boolean?)
	local coming = hand.Next
	coming[TWIST], coming[BEND] = twist, bend
	if not isAtOnce then
		hand.IsMoving = true
		return
	end
	local value, speed = hand.Value, hand.Speed
	hand.Goal[TWIST], hand.Goal[BEND] = twist, bend
	value[TWIST], value[BEND] = twist, bend
	speed[TWIST], speed[BEND] = 0, 0
	write(hand)
end

-- A beat of a sign, sprung to, or at once.
function fingerHands.Act(hand: THand, beat: TBeat, isAtOnce: boolean?)
	if isAtOnce then
		fingerHands.Set(hand, beat[2])
	else
		fingerHands.Pose(hand, beat[2], beat[3], beat[6])
	end
	fingerHands.Turn(hand, beat[4], beat[5], isAtOnce)
end

-- How far the arm itself is to be rolled about its own length for the hand's twist (radians, about its own Y): there is no
-- wrist, so whoever poses the arm lays this on it.
function fingerHands.RollOf(hand: THand): number
	return -hand.Value[TWIST] * hand.Side
end

-- A frame of `dt` seconds of the caller's clock.
function fingerHands.Step(hand: THand, dt: number)
	if not hand.IsMoving or dt <= 0 then return end
	local value, speed, goal, coming, waits = hand.Value, hand.Speed, hand.Goal, hand.Next, hand.Wait
	local rates = Tune.RATES
	local steps = math.clamp(math.ceil(dt / Tune.STEP), 1, Tune.STEPS)
	local h = math.min(dt / steps, Tune.STEP * 2)
	local isMoving = false
	for channel = 1, CHANNELS do
		local wait = waits[channel]
		if wait > 0 then
			waits[channel] = wait - dt
			isMoving = true
		else
			goal[channel] = coming[channel]
		end
		local x, v, to = value[channel], speed[channel], goal[channel]
		if x == to and v == 0 then continue end
		local w = hand.Rate * (if channel >= TWIST then 0.75 else rates[(channel + 3) // 4])
		local pull, drag = w * w, 2 * hand.Damp * w
		for _ = 1, steps do
			-- the drag taken at the step's end, so a fast rate at a low frame rate settles
			v = (v + (to - x) * pull * h) / (1 + drag * h)
			x += v * h
		end
		if math.abs(to - x) < Tune.STILL and math.abs(v) < Tune.STILL_SPEED then
			x, v = to, 0
		else
			isMoving = true
		end
		value[channel], speed[channel] = x, v
	end
	hand.IsMoving = isMoving
	write(hand)
end

function fingerHands.Remove(hand: THand)
	hand.IsWorn = false
	hand.Model:Destroy()
	table.clear(hand.Joints)
end

return fingerHands
