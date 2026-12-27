-- Hands for SIGNS on an R6 arm's end: rock, paper, scissors, a point, a V. The user's rule (2026-12-21): only for what
-- cannot be said without hands. Worn for the sign, one or two on screen, and removed after it; never a body's everyday
-- hands, never to hold a gun or a prop.
-- (Assets/models/Hands, Models.md 130.) A palm, four fingers of two bones and a thumb, any skin and any glove, in named
-- shapes sprung finger by finger. The hand hangs past the arm's end as a real one does (a fist 0.7 studs, open 1.25):
-- its palm looks at the body and its thumb forward with the arm by the side. Rigid parts on Motor6Ds with no texture:
-- inside a character they are drawn in one cluster with the rest of the body. The caller steps it on its own clock; a
-- hand at rest costs a check. What an arm wears or holds is not touched.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local fingerHands = {}

export type TLook = {
	Skin: Color3,
	-- A fingerless glove's cuff and palm; nil is a bare hand from a wrist in `Skin`.
	Glove: Color3?,
}

export type THand = {
	Arm: BasePart,
	-- What it is parented to the character in; empty until the meshes have come (Warm).
	Model: Model,
	-- 1 the right hand, -1 the left.
	Side: number,
	Look: TLook,
	Joints: { Motor6D },
	-- Each channel now, its speed and where it goes; where it goes next, and in how long (it keeps on to the last meanwhile).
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

local PIXEL = 0.1425 -- studs a pixel of the model (Assets/models/Hands/poses.py write)

local Tune = table.freeze({
	-- A shape's spring: radians a second and damping (a little past, then home).
	RATE = 24,
	DAMP = 0.62,
	-- Each finger's own rate, and how much later than the first it starts at RATE (seconds): closing runs from the
	-- little finger to the thumb, opening from the thumb to the little finger.
	RATES = { 1.12, 1, 0.93, 0.88, 0.96 },
	LATE = 0.022,
	-- A knuckle folds no further than on the palm: it stops there, a little of its speed back.
	MOST_ROOT = 1.56,
	MOST_MIDDLE = 1.69,
	BOUNCE = -0.15,
	STEP = 1 / 90,
	STEPS = 6,
	STILL = 0.002,
	STILL_SPEED = 0.02,
})

-- The fingers' channels (3 each: flex at the palm, flex at the middle, splay toward the thumb), the thumb's 4 (its turn
-- at the root as a rotation vector, its middle's flex), the 4 of a shape that slides (the fingers into the palm, and
-- the thumb's root: pixels, 0 in all but Rock) and the wrist's 3 (twist, bend, tilt).
local FINGERS = 4
local THUMB = 13
local SLIDE = 17
local WRIST = 21
local CHANNELS = 23

-- pieces.json (hands.py prints them): a mesh's size and where its middle is from its joint
local function piece(x: number, y: number, z: number, cx: number, cy: number, cz: number)
	return table.freeze({ Size = Vector3.new(x, y, z), Middle = Vector3.new(cx, cy, cz) })
end
local PIECES: { [string]: { Size: Vector3, Middle: Vector3 } } = table.freeze({
	Cuff = piece(1.125, 0.35, 1.125, 0, 0.04375, 0),
	PalmR = piece(0.57712, 0.64837, 1.1343, 0.00356, -0.21019, 0),
	PalmL = piece(0.57712, 0.64837, 1.1343, -0.00356, -0.21019, 0),
	BaseShort = piece(0.3192, 0.5985, 0.27075, 0, -0.15675, 0),
	Base = piece(0.3192, 0.61987, 0.27075, 0, -0.16744, 0),
	BaseLong = piece(0.3192, 0.64125, 0.27075, 0, -0.17812, 0),
	TipShort = piece(0.2793, 0.32775, 0.2394, 0, -0.09975, 0),
	Tip = piece(0.2793, 0.37762, 0.2394, 0, -0.12469, 0),
	TipLong = piece(0.2793, 0.42037, 0.2394, 0, -0.14606, 0),
	ThumbBase = piece(0.32775, 0.64125, 0.3135, 0, -0.17812, 0),
	ThumbTip = piece(0.2565, 0.39187, 0.25935, 0, -0.12469, 0),
})
-- A bare hand's wrist (studs; Assets/models/Hands/holes.py checks both blocks). The end of Roblox's R6 arm is cut 0.065
-- all round, so the wrist stands inside that cut, from up in the arm to under the palm's top; and the palm, open at its
-- top, has a stop in it.
local WRIST_SIZE, WRIST_AT = Vector3.new(0.86, 0.26, 0.86), Vector3.new(0, -0.03, 0)
local STOP_SIZE, STOP_AT = Vector3.new(0.482, 0.2, 0.852), Vector3.new(0, 0.0215, 0)
-- Where each finger's joint is on the palm (the right hand, pixels), its two bones and where the second hinges.
local BONES = table.freeze({
	{ Name = "Index", At = Vector3.new(-0.4, -3.45, -2.95), Base = "Base", Tip = "Tip", Hinge = 2.8 },
	{ Name = "Middle", At = Vector3.new(-0.4, -3.6, -0.98), Base = "BaseLong", Tip = "TipLong", Hinge = 2.95 },
	{ Name = "Ring", At = Vector3.new(-0.4, -3.5, 0.98), Base = "Base", Tip = "Tip", Hinge = 2.8 },
	{ Name = "Pinky", At = Vector3.new(-0.4, -3.25, 2.95), Base = "BaseShort", Tip = "TipShort", Hinge = 2.65 },
	{ Name = "Thumb", At = Vector3.new(-1.2, -1, -3.9), Base = "ThumbBase", Tip = "ThumbTip", Hinge = 2.9 },
})
-- Index, middle, ring and pinky: flex at the palm, flex at the middle, splay toward the thumb (radians); the thumb's
-- turn at its root (a rotation vector) and its middle's flex; the slides. Assets/models/Hands/poses.py writes these and
-- checks that no finger goes through another or the palm (but in Rock, where the thumb is pressed into them): change
-- them there.
local SHAPES: { [string]: { number } } = table.freeze({
	Relaxed = {
		0.349,
		0.454,
		0.052,
		0.471,
		0.559,
		0.017,
		0.593,
		0.628,
		-0.017,
		0.698,
		0.698,
		-0.07,
		0.495,
		1.28,
		-0.272,
		0.105,
		0,
		0,
		0,
		0,
	},
	Open = {
		0.035,
		0.07,
		0.122,
		0,
		0.052,
		0.017,
		0.035,
		0.07,
		-0.087,
		0.087,
		0.105,
		-0.209,
		0.734,
		1.186,
		0.424,
		0,
		0,
		0,
		0,
		0,
	},
	Fist = {
		1.536,
		1.606,
		0,
		1.536,
		1.606,
		0,
		1.536,
		1.606,
		0,
		1.536,
		1.606,
		0,
		1.418,
		1.31,
		-0.586,
		1.204,
		0,
		0,
		0,
		0,
	},
	Scissors = {
		0.052,
		0.052,
		0.262,
		0.052,
		0.052,
		-0.227,
		1.466,
		1.676,
		-0.035,
		1.501,
		1.641,
		0,
		0.391,
		1.842,
		-1.417,
		-0.07,
		0,
		0,
		0,
		0,
	},
	Rock = {
		1.536,
		1.606,
		0,
		1.536,
		1.606,
		0,
		1.536,
		1.606,
		0,
		1.536,
		1.606,
		0,
		0.531,
		1.452,
		-0.241,
		1.414,
		0.6,
		0.4,
		-1.5,
		1.15,
	},
	Point = { 0, 0.035, 0.035, 1.536, 1.606, 0, 1.536, 1.606, 0, 1.536, 1.606, 0, 0.762, 1.766, -1.199, 0, 0, 0, 0, 0 },
})

local templates: { [string]: MeshPart }? = nil
local isAsked = false
-- Its meshes have all come, or been given up on.
local isDone = false
local waiting: { THand } = {}

-- ids.json: the meshes Roblox made of the uploaded Model. Their paint is in their corners' colours, which multiply the
-- part's own Color as long as it has no texture; a tone only darkens, so the Color is lifted by the flat one's share.
local FLAT = 0.92
local MESHES: { [string]: string } = table.freeze({
	Cuff = "rbxassetid://130395130622147",
	PalmR = "rbxassetid://101789955450464",
	PalmL = "rbxassetid://79579087202283",
	BaseShort = "rbxassetid://134863651490883",
	Base = "rbxassetid://100121115038410",
	BaseLong = "rbxassetid://81035566844095",
	TipShort = "rbxassetid://129758989298460",
	Tip = "rbxassetid://89349522308499",
	TipLong = "rbxassetid://102305092834485",
	ThumbBase = "rbxassetid://88800224818025",
	ThumbTip = "rbxassetid://117029511325194",
})

local function dress(part: BasePart, name: string)
	part.Name = name
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = false
	part.Massless = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	-- The palm throws the hand's shadow: a finger's is under a pixel of it.
	part.CastShadow = name == "PalmR" or name == "PalmL"
end

local function turnOf(hand: THand): CFrame
	local value, side = hand.Value, hand.Side
	return CFrame.Angles(0, -value[WRIST] * side, 0)
		* CFrame.Angles(value[WRIST + 2], 0, 0)
		* CFrame.Angles(0, 0, -value[WRIST + 1] * side)
end

-- Every joint where its channels have it.
local function write(hand: THand)
	local joints, value, side = hand.Joints, hand.Value, hand.Side
	if #joints == 0 then return end
	joints[1].Transform = turnOf(hand)
	local pixel = PIXEL * hand.Arm.Size.Y / 2
	local tuck = CFrame.new(value[SLIDE] * side * pixel, 0, 0)
	for finger = 1, FINGERS do
		local c = finger * 3 - 2
		joints[finger * 2].Transform = tuck * CFrame.Angles(value[c + 2], 0, 0) * CFrame.Angles(0, 0, -value[c] * side)
		joints[finger * 2 + 1].Transform = CFrame.Angles(0, 0, -value[c + 1] * side)
	end
	local turn = Vector3.new(value[THUMB], value[THUMB + 1] * side, value[THUMB + 2] * side)
	local angle = turn.Magnitude
	joints[10].Transform = CFrame.new(
		value[SLIDE + 1] * side * pixel,
		value[SLIDE + 2] * pixel,
		value[SLIDE + 3] * pixel
	) * (if angle > 1e-4 then CFrame.fromAxisAngle(turn / angle, angle) else CFrame.identity)
	joints[11].Transform = CFrame.Angles(0, 0, -value[THUMB + 3] * side)
end

local function build(hand: THand)
	local made = templates
	if not made then return end
	local arm = hand.Arm
	local side, scale, look = hand.Side, arm.Size.Y / 2, hand.Look
	local glove = look.Glove
	local model = hand.Model
	-- The left's pieces are the right's turned half round (but for the palm, a mirror of its own).
	local half = if side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity

	local function new(name: string, color: Color3): (MeshPart, CFrame)
		local part = made[name]:Clone()
		local spec = PIECES[name]
		if scale ~= 1 then part.Size = spec.Size * scale end
		part.Color = Color3.new(math.min(color.R / FLAT, 1), math.min(color.G / FLAT, 1), math.min(color.B / FLAT, 1))
		part.Parent = model
		local isPalm = string.sub(name, 1, 4) == "Palm"
		return part, CFrame.new(-spec.Middle * scale) * (if isPalm then CFrame.identity else half)
	end
	local function join(holder: BasePart, part: BasePart, c0: CFrame, c1: CFrame): Motor6D
		local joint = Instance.new("Motor6D")
		joint.Name = part.Name
		joint.Part0, joint.Part1 = holder, part
		joint.C0, joint.C1 = c0, c1
		joint.Parent = part
		return joint
	end

	local wrist = CFrame.new(0, -arm.Size.Y / 2, 0)
	local function weld(holder: BasePart, part: BasePart, c0: CFrame, c1: CFrame?)
		local joint = Instance.new("Weld")
		joint.Part0, joint.Part1 = holder, part
		joint.C0, joint.C1 = c0, c1 or CFrame.identity
		joint.Parent = part
	end
	local function block(name: string, size: Vector3, holder: BasePart, at: CFrame)
		local part = Instance.new("Part")
		part.Size = size * scale
		part.Color = look.Skin
		dress(part, name)
		part.Parent = model
		weld(holder, part, at)
	end
	if glove then
		local cuff, cuffAt = new("Cuff", glove)
		weld(arm, cuff, wrist, cuffAt)
	else
		block("Wrist", WRIST_SIZE, arm, wrist * CFrame.new(WRIST_AT * scale))
	end

	local pixel = PIXEL * scale
	local palm, palmAt = new(if side > 0 then "PalmR" else "PalmL", glove or look.Skin)
	local joints = hand.Joints
	joints[1] = join(arm, palm, wrist, palmAt)
	if not glove then block("PalmStop", STOP_SIZE, palm, palmAt * CFrame.new(STOP_AT * scale)) end
	for index, bone in BONES do
		local at = Vector3.new(bone.At.X * side, bone.At.Y, bone.At.Z) * pixel
		local base, baseAt = new(bone.Base, look.Skin)
		local tip, tipAt = new(bone.Tip, look.Skin)
		joints[index * 2] = join(palm, base, palmAt * CFrame.new(at), baseAt)
		joints[index * 2 + 1] = join(base, tip, baseAt * CFrame.new(0, -bone.Hinge * pixel, 0), tipAt)
		base.Name, tip.Name = `{bone.Name}Base`, `{bone.Name}Tip`
	end
	write(hand)
end

local function shapeOf(name: string): { number }
	local shape = SHAPES[name]
	if shape then return shape end
	if RunService:IsStudio() then error(`fingerHands: no shape "{name}"`, 3) end
	return SHAPES.Relaxed
end

-- Fetches the meshes in the background, once. A hand worn before they have come is drawn as soon as they do.
function fingerHands.Warm()
	if isAsked then return end
	isAsked = true
	-- a place that holds them (an offline run with Assets' copy mounted) is used as it is
	local models = ReplicatedStorage:FindFirstChild("Models")
	local held = if models then models:FindFirstChild("Hands") else nil
	if held then
		local made = {}
		for name in PIECES do
			local part = held:FindFirstChild(name) :: MeshPart
			dress(part, name)
			made[name] = part
		end
		templates = made
		isDone = true
		return
	end

	local made: { [string]: MeshPart } = {}
	local coming = 0
	for name in PIECES do
		coming += 1
		task.spawn(function()
			local ok, part = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(MESHES[name]), {
					RenderFidelity = Enum.RenderFidelity.Precise,
					CollisionFidelity = Enum.CollisionFidelity.Box,
				})
			end)
			coming -= 1
			if ok and part then
				local mesh = part :: MeshPart
				mesh.Size = PIECES[name].Size
				dress(mesh, name)
				made[name] = mesh
			else
				warn(`fingerHands: no {name} ({part})`)
			end
			if coming > 0 then return end
			isDone = true
			for each in PIECES do
				if made[each] then continue end
				table.clear(waiting)
				return
			end
			templates = made
			for _, hand in waiting do
				if hand.IsWorn then build(hand) end
			end
			table.clear(waiting)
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

-- A hand on `model`'s `side` arm, Relaxed. Never yields; sized by the arm (a body grown with ScaleTo before or after).
function fingerHands.Wear(model: Model, side: "Left" | "Right", look: TLook): THand
	local arm = model:FindFirstChild(`{side} Arm`) :: BasePart
	local holder = Instance.new("Model")
	holder.Name = `{side}FingerHand`
	holder.Parent = model
	local value = table.create(CHANNELS, 0)
	table.move(SHAPES.Relaxed, 1, WRIST - 1, 1, value)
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

-- The fingers sprung to the shape `name`, each on its own time. `rate` (radians a second, 24: there in about 0.13 s) and
-- `damp` (0.62) for this and what follows.
function fingerHands.Pose(hand: THand, name: string, rate: number?, damp: number?)
	local shape = shapeOf(name)
	local coming, value, waits = hand.Next, hand.Value, hand.Wait
	hand.Rate, hand.Damp = rate or Tune.RATE, damp or Tune.DAMP
	local closing = 0
	for finger = 1, FINGERS do
		local c = finger * 3 - 2
		closing += shape[c] + shape[c + 1] - value[c] - value[c + 1]
	end
	local late = Tune.LATE * Tune.RATE / hand.Rate
	for channel = 1, WRIST - 1 do
		if coming[channel] == shape[channel] then continue end
		-- 1 to 4 from the index, 5 the thumb
		local finger = (channel + 2) // 3
		local order = if finger >= 5 then 4 else 4 - finger
		waits[channel] = late * (if closing > 0 then order else 4 - order)
		coming[channel] = shape[channel]
		hand.IsMoving = true
	end
end

-- The shape `name` at once.
function fingerHands.Set(hand: THand, name: string)
	local shape = shapeOf(name)
	table.move(shape, 1, WRIST - 1, 1, hand.Value)
	table.move(shape, 1, WRIST - 1, 1, hand.Goal)
	table.move(shape, 1, WRIST - 1, 1, hand.Next)
	for channel = 1, WRIST - 1 do
		hand.Speed[channel], hand.Wait[channel] = 0, 0
	end
	write(hand)
end

-- The wrist, radians, sprung with the fingers: `twist` about the arm's own length (over 0 turns the palm from the body to
-- the front, on both sides), `bend` toward the palm, `tilt` toward the thumb. `isAtOnce`: no spring.
function fingerHands.Turn(hand: THand, twist: number, bend: number?, tilt: number?, isAtOnce: boolean?)
	local goal, coming = hand.Goal, hand.Next
	goal[WRIST], goal[WRIST + 1], goal[WRIST + 2] = twist, bend or 0, tilt or 0
	table.move(goal, WRIST, CHANNELS, WRIST, coming)
	if not isAtOnce then
		hand.IsMoving = true
		return
	end
	table.move(goal, WRIST, CHANNELS, WRIST, hand.Value)
	for channel = WRIST, CHANNELS do
		hand.Speed[channel] = 0
	end
	write(hand)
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
		local w = hand.Rate * (if channel >= WRIST then 0.75 else rates[math.min((channel + 2) // 3, 5)])
		local pull, drag = w * w, 2 * hand.Damp * w
		for _ = 1, steps do
			-- the drag taken at the step's end, so a fast rate at a low frame rate settles
			v = (v + (to - x) * pull * h) / (1 + drag * h)
			x += v * h
		end
		if channel < THUMB then
			local kind = channel % 3
			local most = if kind == 1 then Tune.MOST_ROOT elseif kind == 2 then Tune.MOST_MIDDLE else math.huge
			if x > most then
				x, v = most, v * Tune.BOUNCE
			end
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
