-- A show's hero: the cast's character model (its body, clothes and everything it wears, e.g. minotaur/character.luau's)
-- posed by code every frame, holding its weapon as the game holds it. The weapon is the game's own tool
-- (buildGunTool), its two grips where gunGrips puts them, posed by axeMotion as AxeController poses it: the torso
-- twisted and leaned by the swing about the hips, both rigid arms on the haft. A move sets a Pose; Hero.Pose places
-- every part from it, scaled about the feet (Frenzy's giant), the tail swaying in a chain and the belt's skulls
-- swinging on their pivots. Its modules (axeMotion, gunGrips, buildGunTool) come from whoever runs the show.
local Hero = {}

local BODY = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local TAIL = { Tail1 = 1, Tail2 = 2, Tail3 = 3, Tail4 = 4, Tail5 = 5, Tail6 = 6, Tuft = 7, TuftTip = 8 }

-- What a move sets on the hero each frame (Hero.Rest makes one): where it stands (its feet) and faces, how high it is
-- off the floor, its size (an avatar's is 1), the lean from the feet (+ forward) and roll, the hips' drop, the chest
-- (+ back) and twist, the head, each leg's pitch (+ forward) and roll out, the tail's lift and how fast it runs.
export type TPose = {
	At: Vector3,
	Way: Vector3,
	Lift: number,
	Scale: number,
	Lean: number,
	Roll: number,
	Drop: number,
	Chest: number,
	Twist: number,
	HeadPitch: number,
	HeadTurn: number,
	HeadRoll: number,
	Left: Vector2,
	Right: Vector2,
	Tail: number,
	Run: number,
	Hold: THold?,
}

-- The weapon held by a move itself instead of its swings (axeMotion's), in axeMotion's torso space: the held frame
-- (on the right palm at rest on its grip, -Z along the haft to the head) and where each fist closes. Each `On...`
-- set says that one is given on the ground instead (the hero's feet at the origin, facing -Z, in an avatar's units,
-- unleaned): what stays put in the world while the body moves (a weapon planted in the floor, a fist on it).
export type THold = {
	Held: CFrame,
	Right: Vector3,
	Left: Vector3,
	HeldOnGround: boolean?,
	RightOnGround: boolean?,
	LeftOnGround: boolean?,
}

function Hero.Rest(at: Vector3, way: Vector3, scale: number): TPose
	return {
		At = at,
		Way = way,
		Lift = 0,
		Scale = scale,
		Lean = 0,
		Roll = 0,
		Drop = 0,
		Chest = 0,
		Twist = 0,
		HeadPitch = 0,
		HeadTurn = 0,
		HeadRoll = 0,
		Left = Vector2.zero,
		Right = Vector2.zero,
		Tail = 0,
		Run = 0,
	}
end

-- How fast each of the pose's angles follows what the moves ask (radians a second of a critically damped spring: it
-- settles in about 4 / that): a move's pose is written in steps (a wind-up, the run, the roar) and moves hand the
-- body over to each other, and followed straight that is a jump of the whole body in one frame. The legs follow
-- fastest, so a run's stride keeps most of its swing; the way it faces turns as a body does, never in a frame.
local FOLLOW = table.freeze({
	Way = 9,
	Lean = 12,
	Roll = 12,
	Drop = 14,
	Chest = 12,
	Twist = 12,
	HeadPitch = 10,
	HeadTurn = 10,
	HeadRoll = 10,
	Left = 26,
	Right = 26,
	Tail = 7,
	Run = 7,
})

-- The weapon at rest on the right shoulder, as a move holds it (Hero.SHOULDERED): the haft lying on the shoulder's
-- outer top under the horn, rising 31 degrees behind it to the head out behind the shoulder, the right fist out in
-- front of the shoulder 2.08 down the haft toward the pommel, the left arm hanging a little out. Searched by
-- lib/plan/shoulder_plan.py: nothing of the axe in the horns, the torso or the head nor across the face from the
-- front, 0.13 into the arm by the fist, the haft 0.03 over the shoulder, both arms in reach.
local SHOULDER = table.freeze({
	Hand = Vector3.new(1.76, 0.9, -0.79),
	Tip = Vector3.new(0.323, 0.524, 0.788).Unit,
	Face = Vector3.new(0, 0, -1),
	Slide = -2.08,
	Left = Vector3.new(-1.45, -0.85, -0.2),
})
Hero.SHOULDER = SHOULDER
-- How fast the tail sways at rest (radians a second): a film's closing loop lasts a whole number of its swings.
Hero.TAIL_RATE = 2.2
-- One exact step of a critically damped spring: `value` moving at `speed` toward `goal` over `dt` (no overshoot at any
-- dt), as Client/Utils/cameraPath's.
local function spring(value: any, speed: any, goal: any, omega: number, dt: number): (any, any)
	local off = value - goal
	local decay = math.exp(-omega * dt)
	local carried = speed + off * omega
	return goal + (off + carried * dt) * decay, (speed - carried * (omega * dt)) * decay
end

-- The pose the body is drawn in: `pose` with every angle followed on its spring (FOLLOW); where it stands, how high
-- and how big are the moves' own, exactly (the effects are placed from them).
local function follow(hero, pose: TPose, dt: number)
	local springs = hero.Springs
	local yaw = math.atan2(-pose.Way.X, -pose.Way.Z)
	for name, omega in FOLLOW do
		local goal = if name == "Way" then yaw else (pose :: any)[name]
		local state = springs[name]
		if not state then
			state = { Value = goal, Speed = goal * 0 }
			springs[name] = state
		end
		if name == "Way" then
			-- The shortest turn round to the goal.
			goal = state.Value + (goal - state.Value + math.pi) % (2 * math.pi) - math.pi
		end
		if dt > 0 then
			state.Value, state.Speed = spring(state.Value, state.Speed, goal, omega, dt)
		end
		if name == "Way" then
			pose.Way = Vector3.new(-math.sin(state.Value), 0, -math.cos(state.Value))
		else
			(pose :: any)[name] = state.Value
		end
	end
end

-- A place scaled about the origin of the frame it is in: `scale` times as far, its turn kept.
local function scaled(frame: CFrame, scale: number): CFrame
	return CFrame.new(frame.Position * scale) * frame.Rotation
end

-- A kick that rings down from `size`, `hz` swings a second, gone in about `seconds` (0 long after, or never kicked).
local function ring(since: number, size: number, hz: number, seconds: number): number
	if since < 0 or since > seconds * 12 then return 0 end
	return size * math.exp(-since / seconds) * math.sin(since * hz * 2 * math.pi)
end

local function sizesOf(root: Instance, into: { any })
	local list = if root:IsA("BasePart") then { root, table.unpack(root:GetDescendants()) } else root:GetDescendants()
	for _, part in list do
		if not part:IsA("BasePart") then continue end
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		table.insert(into, { Part = part, Size = part.Size, Mesh = mesh, MeshScale = if mesh then mesh.Scale else nil })
	end
end

-- The hero from `model` (a copy is made) holding `gun` (its data), parented to `parent`.
function Hero.New(parent: Instance, model: Model, gun: any, modules): any
	local axeMotion, buildGunTool, gunGrips = modules.axeMotion, modules.buildGunTool, modules.gunGrips
	local avatar = model:Clone()
	-- The character file's own weapon was only for its stills: the held tool is built as the game builds it.
	local stillAxe = avatar:FindFirstChild("DoubleAxe")
	if stillAxe then stillAxe:Destroy() end
	for _, item in avatar:GetDescendants() do
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
		end
	end
	-- Clothes are drawn only on a body with a Humanoid; ree's copy can come without one.
	if not avatar:FindFirstChildOfClass("Humanoid") then
		local humanoid = Instance.new("Humanoid")
		humanoid.RigType = Enum.HumanoidRigType.R6
		humanoid.Parent = avatar
	end
	avatar.Name = "Hero"
	avatar.Parent = parent

	local body = {}
	for _, name in BODY do
		body[name] = avatar:FindFirstChild(name)
	end
	local root = avatar:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Transparency = 1

	-- Everything worn rides its body part from where the file stands it (an avatar standing with its feet at the
	-- origin): the tail's pieces in a chain from its root, the skulls on their pivots, the rest still.
	local riders, tail, swings = {}, {}, {}
	for _, accessory in avatar:GetChildren() do
		if not accessory:IsA("Accessory") then continue end
		local handle = accessory:FindFirstChild("Handle") :: BasePart
		local own, pivot = nil, nil
		for _, child in handle:GetChildren() do
			if not child:IsA("Attachment") then continue end
			if child.Name == "Pivot" then
				pivot = child.CFrame
			elseif not own then
				own = child
			end
		end
		local on = nil
		for _, part in body do
			if own and part:FindFirstChild(own.Name) then on = part end
		end
		if not on then continue end
		local rider = {
			Part = handle,
			On = on.Name,
			Rest = on.CFrame:ToObjectSpace(handle.CFrame),
			Name = accessory.Name,
			Pivot = pivot,
		}
		if TAIL[accessory.Name] then
			table.insert(tail, rider)
		elseif pivot then
			table.insert(swings, rider)
		else
			table.insert(riders, rider)
		end
	end
	table.sort(tail, function(a, b)
		return TAIL[a.Name] < TAIL[b.Name]
	end)

	-- The weapon: the game's own tool, its parts anchored where its Handle is drawn; an unseen part the effects ride.
	local tool = buildGunTool(gun) :: Tool
	local handle = tool:FindFirstChild("Handle") :: BasePart
	local grips = gunGrips(gun, handle, tool)
	local weapon = Instance.new("Model")
	weapon.Name = "Weapon"
	local held = {}
	for _, part in tool:GetDescendants() do
		if not part:IsA("BasePart") or part == handle then continue end
		table.insert(held, { Part = part, Rest = handle.CFrame:ToObjectSpace(part.CFrame), Size = part.Size })
	end
	for _, item in tool:GetDescendants() do
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") then item:Destroy() end
	end
	for _, item in held do
		item.Part.Anchored = true
		item.Part.Parent = weapon
	end
	weapon.Parent = parent
	local host = Instance.new("Part")
	host.Name = "Host"
	host.Anchored = true
	host.Transparency = 1
	host.CanCollide = false
	host.Size = Vector3.one * 0.2
	host.Parent = parent

	local pieces = {}
	sizesOf(avatar, pieces)

	return {
		Model = avatar,
		Body = body,
		Root = root,
		Head = body.Head,
		Torso = body.Torso,
		Riders = riders,
		Tail = tail,
		Swings = swings,
		Pieces = pieces,
		Held = held,
		Host = host,
		Palm = grips.Right,
		LeftPalm = grips.Left,
		Motion = axeMotion.New(),
		Scale = 1,
		Clock = 0,
		WhipAt = -math.huge,
		Whip = 0,
		Drawn = CFrame.identity,
		Frames = {},
		Springs = {},
		Holding = { Held = CFrame.identity, Right = Vector3.zero, Left = Vector3.zero },
		TorsoOnGround = CFrame.identity,
		axeMotion = axeMotion,
	}
end

-- The hero's frame at its feet: where it stands and faces, tipped by its lean.
function Hero.Base(pose: TPose): CFrame
	local way = Vector3.new(pose.Way.X, 0, pose.Way.Z)
	way = if way.Magnitude > 1e-3 then way.Unit else -Vector3.zAxis
	local feet = pose.At + Vector3.new(0, pose.Lift, 0)
	return CFrame.lookAt(feet, feet + way) * CFrame.Angles(-pose.Lean, 0, 0) * CFrame.Angles(0, 0, pose.Roll)
end

-- A point of the hero's body (an avatar's own units, feet at the origin, -Z ahead) in the world, as posed.
function Hero.Point(pose: TPose, point: Vector3): Vector3
	return Hero.Base(pose) * (point * pose.Scale)
end

-- A swing of the weapon (axeMotion's kind: "Left", "Right", "Slam"), at the game's own pace.
function Hero.Swing(hero, kind: string)
	hero.axeMotion.Swing(hero.Motion, kind, 0.5)
end

-- The tail and the skulls kicked by a blow.
function Hero.Kick(hero, size: number)
	hero.WhipAt = hero.Clock
	hero.Whip = size
end

function Hero.Pose(hero, pose: TPose, dt: number)
	local axeMotion = hero.axeMotion
	hero.Clock += dt
	follow(hero, pose, dt)
	local s = pose.Scale
	if math.abs(s - hero.Scale) > 1e-4 then
		hero.Scale = s
		for _, piece in hero.Pieces do
			piece.Part.Size = piece.Size * s
			if piece.Mesh and piece.Mesh.MeshType == Enum.MeshType.FileMesh then
				piece.Mesh.Scale = piece.MeshScale * s
			end
		end
		for _, item in hero.Held do
			item.Part.Size = item.Size * s
		end
	end
	local base = Hero.Base(pose)
	local function world(frame: CFrame): CFrame
		return base * scaled(frame, s)
	end

	-- The body in an avatar's units: the hips over the feet, the torso twisted and leaned about them by the swing and
	-- the move, the head on the neck, the legs from the hips, both arms on the weapon (axeMotion's torso space).
	local motion = hero.Motion
	local twist, chest, drop = axeMotion.Body(motion)
	local pelvis = CFrame.new(0, 2 - drop - pose.Drop, 0)
	local torso = pelvis
		* CFrame.Angles(0, twist + pose.Twist, 0)
		* CFrame.Angles(chest + pose.Chest, 0, 0)
		* CFrame.new(0, 1, 0)
	local head = torso
		* CFrame.new(0, 1, 0)
		* CFrame.Angles(0, pose.HeadTurn - math.clamp(twist, -math.rad(55), math.rad(55)), 0)
		* CFrame.Angles(pose.HeadPitch, 0, pose.HeadRoll)
		* CFrame.new(0, 0.5, 0)
	local function leg(side: number, angles: Vector2): CFrame
		return pelvis
			* CFrame.new(side * 0.5, 0, 0)
			* CFrame.Angles(angles.X, 0, side * angles.Y)
			* CFrame.new(0, -1, 0)
	end
	local heldFrame = axeMotion.Held(motion)
	local rightFist = motion.Hand
	local leftFist = heldFrame * axeMotion.LeftFist(motion, hero.LeftPalm - hero.Palm)
	-- The torso on the ground (the frame a THold's ground values are in): leaned and rolled as Hero.Base does.
	local torsoOnGround = CFrame.Angles(-pose.Lean, 0, 0) * CFrame.Angles(0, 0, pose.Roll) * torso
	local toTorso = torsoOnGround:Inverse()
	local hold = pose.Hold
	if hold then
		heldFrame = if hold.HeldOnGround then toTorso * hold.Held else hold.Held
		rightFist = if hold.RightOnGround then toTorso * hold.Right else hold.Right
		leftFist = if hold.LeftOnGround then toTorso * hold.Left else hold.Left
	end
	-- What it holds (torso space), and where the torso stands, for a move that takes the weapon over to start from
	-- (never a jump) or puts something on the ground.
	local holding = hero.Holding
	holding.Held, holding.Right, holding.Left = heldFrame, rightFist, leftFist
	hero.TorsoOnGround = torsoOnGround
	local frames = hero.Frames
	frames.Torso = world(torso)
	frames.Head = world(head)
	frames["Right Arm"] = world(torso * axeMotion.ArmFrame(1, rightFist))
	frames["Left Arm"] = world(torso * axeMotion.ArmFrame(-1, leftFist))
	frames["Right Leg"] = world(leg(1, pose.Right))
	frames["Left Leg"] = world(leg(-1, pose.Left))
	for name, part in hero.Body do
		if part then part.CFrame = frames[name] end
	end
	hero.Root.Size = Vector3.new(2, 2, 1) * s
	hero.Root.CFrame = world(CFrame.new(0, 3, 0))

	local drawn = world(torso * heldFrame * CFrame.new(-hero.Palm))
	for _, item in hero.Held do
		item.Part.CFrame = drawn * scaled(item.Rest, s)
	end
	hero.Drawn = drawn
	hero.Host.CFrame = drawn

	-- The tail: each piece turned about its own pivot after the ones before it, swaying, lifted by the run and
	-- whipped by each blow. The skulls swing on their pivots.
	local clock = hero.Clock
	local whip = ring(clock - hero.WhipAt, hero.Whip, 2.2, 0.45)
	local chain = CFrame.identity
	for index, rider in hero.Tail do
		local on = frames[rider.On]
		local pivot = rider.Rest * (rider.Pivot or CFrame.identity)
		local sway = math.sin(clock * (Hero.TAIL_RATE + pose.Run * 4) - index * 0.55) * (0.07 + 0.05 * pose.Run)
		local lift = -(0.05 + 0.13 * pose.Tail) - whip * 0.18
		chain = chain * pivot * CFrame.Angles(lift, sway, 0) * pivot:Inverse()
		rider.Part.CFrame = on * scaled(chain * rider.Rest, s)
	end
	for index, rider in hero.Swings do
		local on = frames[rider.On]
		local pivot = rider.Rest * rider.Pivot
		local swing = whip * 0.6 * (if index % 2 == 0 then 1 else -0.8)
			+ math.sin(clock * 9 * math.max(pose.Run, 0.15) + index) * 0.25 * pose.Run
		rider.Part.CFrame = on * scaled(pivot * CFrame.Angles(swing, 0, swing * 0.3) * pivot:Inverse() * rider.Rest, s)
	end
	for _, rider in hero.Riders do
		rider.Part.CFrame = frames[rider.On] * scaled(rider.Rest, s)
	end
end

return Hero
