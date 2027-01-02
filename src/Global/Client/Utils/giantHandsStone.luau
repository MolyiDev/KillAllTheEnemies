-- What a Giant Hands holder has for arms (giantHandsFx): their own blocky ones in The Core's stone, each cut in two. Nothing
-- holds the lower block to the upper but his lightning, and there is no hand on it: the hands are the two giant ones.
-- The lower block is free of the arm: it is thrown ahead at a blow and comes back to it, both leave for the Clap and meet before
-- the heart, and one turns about itself as its giant hand shuts (giantHandsMotion.Throws). The upper is drawn after it on a spring.
-- Taken up, they fly in one after another and lock; put away, they drop where they are. The player's own arms are not drawn
-- while it is held, nor what they wear.
-- Every piece is on a joint of the body's own arm, so it is never a frame behind it; drawn outside the character's model
-- (wornLooks says why). A pair is kept and used again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ViewmodelController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ViewmodelController)
local springStep = require(script.Parent.springStep)

local giantHandsStone = {}

-- How far its holder throws a lower block: ahead of the arm and under it (arm's thicknesses), how far it is turned about itself
-- (degrees), and how much of it is where the two meet (0 to 1).
export type TThrow = { Reach: number, Push: number, Turn: number, Meet: number }
-- `Base`: what the body stands on (the torso's frame, or the eye's in first person); `Meet`: where the two meet (world);
-- `Ground`: how high the floor under them is (nil in first person); `IsFresh`: come to hand just now.
export type THolding = {
	IsClose: boolean,
	IsFresh: boolean,
	Heart: Vector3,
	Beat: number,
	Base: CFrame,
	Ground: number?,
	Meet: Vector3,
	-- In the donors' gold (GunsCore.GetModel): its stones are Models.GoldGuns'.
	IsGold: boolean,
	RightThrow: TThrow,
	LeftThrow: TThrow,
}
type TPiece = {
	Paint: SurfaceAppearance?,
	Part: BasePart,
	Joint: Motor6D,
	Name: string,
	Pivot: Vector3,
	Size: Vector3,
	Points: { { At: Attachment, Position: Vector3 } },
}
type TBolt = { A: Attachment, B: Attachment, Core: Beam, Edge: Beam, NextAt: number }
type THand = {
	Side: number,
	Pieces: { TPiece },
	Bolts: { TBolt },
	Model: Model,
	Arm: BasePart?,
	IsClose: boolean,
	IsGold: boolean,
	-- The arm's thickness it was last sized to.
	Thick: number,
	-- How clear it was last written, by stone.
	Clear: { [string]: number },
	Glow: number,
	Lit: number,
	Phase: number,
	-- The blocks on their springs, in Base's space.
	Springs: { [string]: { At: Vector3, Speed: Vector3 } },
	IsSprung: boolean,
	-- Each block's place this frame (world), and where the lower one ends.
	Frames: { [string]: CFrame },
	Tip: Vector3,
	-- Away from the body, to its own side (world).
	Out: Vector3,
	Locked: { [string]: boolean },
}
type THolder = {
	Hands: { THand },
	IsClose: boolean,
	TakenAt: number,
	Floor: number,
	-- The body's parts that are not drawn: its arms and what is on them.
	Hidden: { [Instance]: true },
	LookAt: number,
}
type TFalling = {
	Hand: THand,
	Since: number,
	Floor: number,
	Stones: { { Name: string, Frame: CFrame, Speed: Vector3, Spin: Vector3 } },
	On: { [TPiece]: CFrame },
}

local UP = Vector3.yAxis
local V = Vector3.new
local Tune = table.freeze({
	-- The model is this much bigger than an arm one stud thick.
	SIZE = 0.4,
	-- The middle of the lower block and of the upper, up from the arm's end, in its thicknesses; half a block's length.
	LOWER = 0.37,
	UPPER = 1.53,
	HALF = 0.46,
	-- First person's blocks go on by this at their far ends (GiantArmClose): an arm there is three thicknesses long.
	LONGER = 0.472,
	-- How much of a throw the upper block goes along with, and their springs.
	UPPER_GOES = 0.16,
	UPPER_RATE = 60,
	LOWER_RATE = 90,
	SPRUNG = 0.72,
	-- No block is further off its place than this (thicknesses), and it leans by so much for each (radians).
	STRAY = 0.22,
	LEANS = 0.5,
	-- Each floats about its place by this (thicknesses, radians).
	FLOATS = 0.03,
	ROCKS = 0.04,
	-- Thrown to the floor it lies down flat on it, from this high (thicknesses).
	LIES = 1.3,
	-- How the two stand as they meet: up, and ahead.
	MEETS = V(0, 0.8, -0.6),
	-- The glow at rest, and while the other hand works; how fast it follows; written in steps of this.
	GLOW = 0.9,
	IDLE = 0.5,
	GLOWS_UP = 30,
	GLOWS_DOWN = 9,
	GLOW_STEP = 0.2,
	FAR = 90,
	SPARE = 6,

	-- The lightning in the cut: how wide (thicknesses), how long a bolt stands, how far it bends of its length.
	BOLT = 0.5,
	BOLT_EDGE = 1.35,
	BOLT_WORKS = 0.8,
	BOLT_LIVES = { 0.045, 0.11 },
	BOLT_BENDS = 0.3,
	-- So much of it is seen at rest.
	BOLT_ON = 0.72,

	-- Taken up: when each stone sets off and when it is home (seconds), from how far (thicknesses: out to its side, down, ahead)
	-- and turned how far. The player's own arms are gone as the upper one locks.
	COMES = {
		Upper = { 0, 0.24 },
		Lower = { 0.1, 0.38 },
	} :: { [string]: { number } },
	COMES_FROM = V(1.5, -1.9, -0.5),
	-- In first person from the sides of the view, where they are seen; there is no arm of the player's to see there.
	COMES_CLOSE = V(3.4, 1.9, -1.6),
	COMES_TURNS = 2.4,
	-- Put away: they drop, hop once, and are small and gone at the end.
	FALLS = 0.8,
	FALLS_SHRINK = 0.22,
	GRAVITY = 95,
	HOPS = 0.32,
	-- What an arm wears is looked for this often.
	LOOKS = 0.5,
})

-- The Lightning Staff's short bolts (the heart's arcs too: giantHandsHeld).
local BOLTS = { "rbxassetid://87744984816405", "rbxassetid://84919060183935", "rbxassetid://78405731211182" }
giantHandsStone.BOLTS = BOLTS
local BOLT_EDGES = { "rbxassetid://112658383779169", "rbxassetid://100421903966161", "rbxassetid://89819670596072" }
local LILAC = ColorSequence.new(Color3.fromRGB(226, 201, 255))
local EDGE = ColorSequence.new(Color3.fromRGB(112, 24, 222))

local STONES = table.freeze({ "Upper", "Lower" })
-- A block in the arm's own frame: its +Z runs down it, its +Y is the front.
local DOWN = CFrame.fromMatrix(Vector3.zero, -Vector3.xAxis, -Vector3.zAxis, -Vector3.yAxis)
local STONE_JOINT = "StoneJoint"

local holders: { [Model]: THolder } = {}
local spare: { THand } = {}
local falling: { TFalling } = {}
local clock = 0
local home: Folder? = nil
local random = Random.new()
-- A block of `shooter`'s has just locked (giantHandsFx sets it).
giantHandsStone.OnLock = function(_shooter: Model, _stone: string, _at: Vector3, _isClose: boolean) end

local function modelOf(name: string, side: number, isGold: boolean): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local golds = if isGold and models then models:FindFirstChild("GoldGuns") else nil
	local guns = if models then models:FindFirstChild("Guns") else nil
	local plain = if guns then guns:FindFirstChild("Mythic") else nil
	local model = (if golds then golds:FindFirstChild(name) else nil)
		or (if plain then plain:FindFirstChild(name) else nil)
	return if model then model:FindFirstChild(if side == 1 then "Right" else "Left") else nil
end

-- The giant hand's model of `side`.
function giantHandsStone.Source(side: number, isGold: boolean): Instance?
	return modelOf("GiantHand", side, isGold)
end

local function folder(): Folder
	local found = home
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "GiantHandsStone"
	made.Parent = Workspace
	home = made
	return made
end

-- ================================================================ Building

-- A copy of `source` as a block of an arm in `model`.
local function newPiece(source: BasePart, model: Model): TPiece
	local part = source:Clone()
	local points = {}
	for _, item in part:GetChildren() do
		if item:IsA("Attachment") and item.Name ~= "Origin" then
			points[#points + 1] = { At = item, Position = item.Position }
		elseif not item:IsA("SurfaceAppearance") then
			item:Destroy()
		end
	end
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = false, false, false, false
	part.Massless = true
	part.CastShadow = false
	part.Parent = model
	local joint = Instance.new("Motor6D")
	joint.Name = STONE_JOINT
	joint.Part1 = part
	joint.Parent = part
	return {
		Paint = part:FindFirstChildOfClass("SurfaceAppearance"),
		Part = part,
		Joint = joint,
		Name = part.Name,
		Pivot = source.PivotOffset.Position,
		Size = source.Size,
		Points = points,
	}
end

local function newBeam(a: Attachment, b: Attachment, color: ColorSequence, glows: number, z: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.LightEmission = glows
	beam.Brightness = 1 + glows
	beam.Segments = 8
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.Transparency = NumberSequence.new(0)
	beam.Color = color
	beam.ZOffset = z
	beam.Enabled = false
	beam.Parent = a
	return beam
end

local function newBolt(model: Model, index: number): TBolt?
	local upper, lower = model:FindFirstChild("Upper"), model:FindFirstChild("Lower")
	local a = if upper then upper:FindFirstChild(`Foot{index}`) else nil
	local b = if lower then lower:FindFirstChild(`Top{index}`) else nil
	if not a or not b or not a:IsA("Attachment") or not b:IsA("Attachment") then return nil end
	return {
		A = a,
		B = b,
		Edge = newBeam(a, b, EDGE, 0, 0.1),
		Core = newBeam(a, b, LILAC, 1, 0.2),
		NextAt = 0,
	}
end

local function build(side: number, isClose: boolean, isGold: boolean): THand?
	local source = modelOf(if isClose then "GiantArmClose" else "GiantArm", side, isGold)
	if not source then return nil end
	local model = Instance.new("Model")
	model.Name = "StoneArm"
	local pieces = {}
	for _, child in source:GetDescendants() do
		if child:IsA("BasePart") then pieces[#pieces + 1] = newPiece(child, model) end
	end
	local bolts = {}
	for index = 1, 2 do
		local bolt = newBolt(model, index)
		if bolt then bolts[#bolts + 1] = bolt end
	end
	return {
		Side = side,
		Pieces = pieces,
		Bolts = bolts,
		Model = model,
		Arm = nil,
		IsClose = isClose,
		IsGold = isGold,
		Thick = 0,
		Clear = {},
		Glow = Tune.GLOW,
		Lit = -1,
		-- The two arms never float in step.
		Phase = 5 + side * 1.9,
		Springs = {
			Upper = { At = Vector3.zero, Speed = Vector3.zero },
			Lower = { At = Vector3.zero, Speed = Vector3.zero },
		},
		IsSprung = false,
		Frames = {},
		Tip = Vector3.zero,
		Out = Vector3.zero,
		Locked = {},
	}
end

local function take(side: number, isClose: boolean, isGold: boolean): THand?
	for index, hand in spare do
		if hand.Side ~= side or hand.IsClose ~= isClose or hand.IsGold ~= isGold then continue end
		table.remove(spare, index)
		return hand
	end
	return build(side, isClose, isGold)
end

local function put(hand: THand)
	hand.Model.Parent = nil
	for _, piece in hand.Pieces do
		piece.Joint.Part0 = nil
		piece.Part.Anchored = false
	end
	for _, bolt in hand.Bolts do
		bolt.Core.Enabled, bolt.Edge.Enabled = false, false
	end
	hand.Arm, hand.Thick, hand.IsSprung = nil, 0, false
	table.clear(hand.Locked)
	if #spare < Tune.SPARE then
		spare[#spare + 1] = hand
	else
		hand.Model:Destroy()
	end
end

local function hang(hand: THand, arm: BasePart)
	local thick = arm.Size.X
	if hand.Arm == arm and math.abs(hand.Thick - thick) < 1e-3 then return end
	hand.Arm, hand.Thick, hand.IsSprung = arm, thick, false
	local scale = Tune.SIZE * thick
	for _, piece in hand.Pieces do
		piece.Part.Size = piece.Size * scale
		piece.Joint.Part0 = arm
		piece.Joint.C0 = CFrame.identity
		piece.Joint.C1 = CFrame.new(piece.Pivot * scale)
		for _, point in piece.Points do
			point.At.Position = point.Position * scale
		end
	end
	hand.Model.Parent = folder()
end

-- ================================================================ The body's own arms

-- `part`, its decals and all that hangs on it but the tool it holds and the stones, into `into`.
local function gather(part: BasePart, into: { [Instance]: true }, torso: Instance?)
	if into[part] then return end
	into[part] = true
	for _, item in part:GetDescendants() do
		if item:IsA("Decal") then into[item] = true end
	end
	for _, joint in part:GetJoints() do
		if not joint:IsA("JointInstance") or joint.Name == STONE_JOINT or joint.Name == "RightGrip" then continue end
		local other = if joint.Part0 == part then joint.Part1 else joint.Part0
		-- The torso's own shoulder, and a piece that is on both.
		if other and other ~= torso and other.Name ~= "HumanoidRootPart" then gather(other, into, torso) end
	end
end

local function hideArms(shooter: Model, holder: THolder)
	if clock >= holder.LookAt then
		holder.LookAt = clock + Tune.LOOKS
		local torso = shooter:FindFirstChild("Torso")
		for _, name in { "Right Arm", "Left Arm" } do
			local arm = shooter:FindFirstChild(name)
			if arm and arm:IsA("BasePart") then gather(arm, holder.Hidden, torso) end
		end
	end
	-- Whatever else fades the body writes them again.
	for item in holder.Hidden do
		local drawn = item :: any
		if drawn.LocalTransparencyModifier ~= 1 then drawn.LocalTransparencyModifier = 1 end
	end
end

local function fadeOf(shooter: Model): number
	local torso = shooter:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then return 0 end
	return math.max(torso.Transparency, torso.LocalTransparencyModifier)
end

local function showArms(shooter: Model, holder: THolder)
	local torso = shooter:FindFirstChild("Torso")
	local fade = if torso and torso:IsA("BasePart") then torso.LocalTransparencyModifier else 0
	for item in holder.Hidden do
		if item.Parent then (item :: any).LocalTransparencyModifier = fade end
	end
	table.clear(holder.Hidden)
end

-- ================================================================ Posing

local function drift(t: number, rate: number, phase: number): number
	return math.sin(t * rate + phase) * 0.6 + math.sin(t * rate * 1.73 + phase * 2.3) * 0.4
end

-- Its glow after what it does: the one that works burns up to its blow and cools, the other is dim meanwhile.
local function stepGlow(hand: THand, want: number, dt: number)
	local rate = if want > hand.Glow then Tune.GLOWS_UP else Tune.GLOWS_DOWN
	hand.Glow += (want - hand.Glow) * (1 - math.exp(-rate * dt))
	local lit = math.round(hand.Glow / Tune.GLOW_STEP) * Tune.GLOW_STEP
	if lit == hand.Lit then return end
	hand.Lit = lit
	for _, piece in hand.Pieces do
		if piece.Paint then piece.Paint.EmissiveStrength = lit end
	end
end

-- A loose block's place: it is drawn after `to` on its spring (in Base's space, or a turn of the view would throw it), leans as
-- it lags and floats.
local function loose(
	hand: THand,
	name: string,
	to: CFrame,
	away: Vector3,
	base: CFrame,
	rate: number,
	dt: number
): CFrame
	local spring, thick = hand.Springs[name], hand.Thick
	local goal = base:PointToObjectSpace(to.Position)
	if not hand.IsSprung then
		spring.At, spring.Speed = goal, Vector3.zero
	end
	spring.At, spring.Speed = springStep(spring.At, spring.Speed, goal, rate, Tune.SPRUNG, dt)
	local off = spring.At - goal
	local most = Tune.STRAY * thick
	if off.Magnitude > most then
		off = off.Unit * most
		spring.At = goal + off
	end
	local phase = hand.Phase
	off = base:VectorToWorldSpace(off) + V(0, drift(clock, 0.9, phase), 0) * (Tune.FLOATS * thick)
	local axis = away:Cross(off)
	local lean = if axis.Magnitude > 1e-3
		then CFrame.fromAxisAngle(axis.Unit, math.min(off.Magnitude / thick * Tune.LEANS, 0.5))
		else CFrame.identity
	return CFrame.new(to.Position + off)
		* lean
		* to.Rotation
		* CFrame.Angles(Tune.ROCKS * drift(clock, 0.7, phase + 3), 0, Tune.ROCKS * drift(clock, 0.57, phase + 5))
end

-- How much of `stone` is home, 0 to 1, `age` seconds after it was taken up.
local function comes(stone: string, age: number): number
	local times = Tune.COMES[stone]
	return math.clamp((age - times[1]) / (times[2] - times[1]), 0, 1)
end

-- On its way in: from under and beside the arm, turning, quicker and quicker until it locks.
local function flown(hand: THand, frame: CFrame, base: CFrame, share: number): CFrame
	if share >= 1 then return frame end
	local left = 1 - share * share * share
	local from = (if hand.IsClose then Tune.COMES_CLOSE else Tune.COMES_FROM) * V(hand.Side, 1, 1) * (left * hand.Thick)
	return CFrame.new(frame.Position + base:VectorToWorldSpace(from))
		* CFrame.fromAxisAngle(V(1, hand.Side, 0.4).Unit, Tune.COMES_TURNS * left)
		* frame.Rotation
end

local function strikeBeam(beam: Beam, texture: string, wide: number, bend: number, bendBack: number)
	beam.Texture = texture
	beam.Width0, beam.Width1 = wide, wide
	beam.CurveSize0, beam.CurveSize1 = bend, bendBack
end

local function stepBolts(hand: THand, isWorking: boolean, clear: number)
	local thick = hand.Thick
	for _, bolt in hand.Bolts do
		if clock < bolt.NextAt then continue end
		bolt.NextAt = clock + random:NextNumber(Tune.BOLT_LIVES[1], Tune.BOLT_LIVES[2])
		local isOn = clear < 0.5 and hand.Locked.Lower == true and (isWorking or random:NextNumber() < Tune.BOLT_ON)
		bolt.Core.Enabled, bolt.Edge.Enabled = isOn, isOn
		if not isOn then continue end
		local shape = random:NextInteger(1, #BOLTS)
		local long = (bolt.A.WorldPosition - bolt.B.WorldPosition).Magnitude
		local wide = (if isWorking then Tune.BOLT_WORKS else Tune.BOLT) * thick * random:NextNumber(0.75, 1.2)
		local one, two = random:NextNumber(-1, 1), random:NextNumber(-1, 1)
		local bend, bendBack = one * long * Tune.BOLT_BENDS, two * long * Tune.BOLT_BENDS
		strikeBeam(bolt.Core, BOLTS[shape], wide, bend, bendBack)
		strikeBeam(bolt.Edge, BOLT_EDGES[shape], wide * Tune.BOLT_EDGE, bend, bendBack)
	end
end

local function longerOf(hand: THand): number
	return if hand.IsClose then Tune.LONGER else 0
end

-- Where the lower block goes: down the arm, thrown ahead of it, lying down as it comes to the floor, and for the Clap upright
-- against the other.
local function lowerOf(hand: THand, arm: BasePart, holding: THolding, throw: TThrow): CFrame
	local own, thick, side = arm.CFrame, hand.Thick, hand.Side
	local out = -own.YVector
	local front = -own.ZVector
	local stop = own.Position + out * (arm.Size.Y / 2)
	local at = stop + (out * (throw.Reach - Tune.LOWER - longerOf(hand)) - front * throw.Push) * thick
	local frame = own.Rotation * CFrame.Angles(0, math.rad(throw.Turn) * side, 0)
	if throw.Meet > 0 then
		local base = holding.Base
		local up = base:VectorToWorldSpace(Tune.MEETS).Unit
		local across = base.XVector
		local met = CFrame.fromMatrix(Vector3.zero, across, -up)
		at = at:Lerp(holding.Meet + across * (side * thick * 0.52), throw.Meet)
		frame = frame:Lerp(met, throw.Meet)
	end
	local ground = holding.Ground
	if ground then
		-- A throw at the floor ends on it, flat.
		local down = -frame.YVector
		local flat = down - UP * down.Y
		local near = math.clamp(1 - (at.Y - ground) / (Tune.LIES * thick), 0, 1) * math.clamp(throw.Reach, 0, 1)
		if near > 0 and flat.Magnitude > 0.05 then
			local level = CFrame.fromMatrix(Vector3.zero, UP:Cross(flat.Unit) * -1, -flat.Unit)
			frame = frame:Lerp(level, near * near * (3 - 2 * near))
		end
		local low = Tune.HALF * math.abs(frame.YVector.Y) + 0.5 * math.sqrt(math.max(1 - frame.YVector.Y ^ 2, 0))
		at += UP * math.max(ground + low * thick - at.Y, 0)
	end
	return frame + at
end

local function stepHand(hand: THand, arm: BasePart, holding: THolding, age: number, clear: number, dt: number)
	local base, thick = holding.Base, hand.Thick
	local throw = if hand.Side == 1 then holding.RightThrow else holding.LeftThrow
	local own = arm.CFrame
	local out = -own.YVector
	local stop = own.Position + out * (arm.Size.Y / 2)
	local lower = lowerOf(hand, arm, holding, throw) * DOWN
	local pull = math.clamp(throw.Reach, -0.5, 2) * Tune.UPPER_GOES
	local upper = own.Rotation * DOWN + (stop + out * ((pull - Tune.UPPER - longerOf(hand)) * thick))
	local frames = hand.Frames
	frames.Upper = flown(hand, loose(hand, "Upper", upper, out, base, Tune.UPPER_RATE, dt), base, comes("Upper", age))
	frames.Lower =
		flown(hand, loose(hand, "Lower", lower, lower.ZVector, base, Tune.LOWER_RATE, dt), base, comes("Lower", age))
	hand.IsSprung = true
	hand.Out = base.XVector * hand.Side
	hand.Tip = frames.Lower.Position + frames.Lower.ZVector * ((Tune.HALF + longerOf(hand)) * thick)
	local unarm = own:Inverse()
	for _, piece in hand.Pieces do
		local stone = piece.Name
		piece.Joint.Transform = unarm * frames[stone]
		local want = if comes(stone, age) <= 0 then 1 else clear
		if want == hand.Clear[stone] then continue end
		hand.Clear[stone] = want
		piece.Part.LocalTransparencyModifier = want
	end
end

-- ================================================================ Put away

-- The stones of `hand` let go of where they are.
local function letFall(hand: THand, floor: number)
	local stones = {}
	local on = {}
	for _, name in STONES do
		local frame = hand.Frames[name]
		if not frame then return put(hand) end
		stones[#stones + 1] = {
			Name = name,
			Frame = frame,
			-- Off to its side: the body stands up where it was.
			Speed = hand.Out * random:NextNumber(9, 13)
				+ V(random:NextNumber(-3, 3), random:NextNumber(4, 9), random:NextNumber(-3, 3)),
			Spin = random:NextUnitVector() * random:NextNumber(3, 8),
		}
	end
	for _, piece in hand.Pieces do
		piece.Joint.Part0 = nil
		piece.Part.Anchored = true
		on[piece] = hand.Frames[piece.Name]:ToObjectSpace(piece.Part.CFrame)
	end
	for _, bolt in hand.Bolts do
		bolt.Core.Enabled, bolt.Edge.Enabled = false, false
	end
	falling[#falling + 1] = { Hand = hand, Since = clock, Floor = floor, Stones = stones, On = on }
end

local function stepFalling(dt: number)
	for index = #falling, 1, -1 do
		local fall = falling[index]
		local age = clock - fall.Since
		if age >= Tune.FALLS then
			table.remove(falling, index)
			put(fall.Hand)
			continue
		end
		local small = math.clamp((Tune.FALLS - age) / Tune.FALLS_SHRINK, 0.05, 1)
		for _, stone in fall.Stones do
			stone.Speed -= UP * (Tune.GRAVITY * dt)
			local position = stone.Frame.Position + stone.Speed * dt
			local least = fall.Floor + fall.Hand.Thick * 0.45
			if position.Y < least and stone.Speed.Y < 0 then
				position = V(position.X, least, position.Z)
				stone.Speed = V(stone.Speed.X * 0.6, -stone.Speed.Y * Tune.HOPS, stone.Speed.Z * 0.6)
				stone.Spin *= 0.5
			end
			local spin = stone.Spin * dt
			stone.Frame = CFrame.new(position)
				* CFrame.fromAxisAngle(if spin.Magnitude > 1e-4 then spin.Unit else UP, spin.Magnitude)
				* stone.Frame.Rotation
			for _, piece in fall.Hand.Pieces do
				if piece.Name ~= stone.Name then continue end
				local own = fall.On[piece]
				piece.Part.CFrame = stone.Frame * CFrame.new(own.Position * small) * own.Rotation
				if small < 1 then piece.Part.Size = piece.Size * (Tune.SIZE * fall.Hand.Thick * small) end
			end
		end
	end
end

-- ================================================================ From outside

-- `shooter`'s arm of `side`, its own or first person's.
local function armOf(shooter: Model, side: number, isClose: boolean): BasePart?
	if not isClose then return shooter:FindFirstChild(if side == 1 then "Right Arm" else "Left Arm") :: BasePart? end
	if side == -1 then return ViewmodelController.GetLeftArm() end
	return ViewmodelController.GetRightArm()
end

-- Where `shooter`'s arm of `side` ends as it is drawn; nil with none.
function giantHandsStone.Tip(shooter: Model, side: number): Vector3?
	local holder = holders[shooter]
	local hand = if holder then holder.Hands[if side == 1 then 1 else 2] else nil
	return if hand and hand.Arm then hand.Tip else nil
end

-- `isSeen`: the weapon is put away rather than out of sight, so they fall.
function giantHandsStone.Drop(shooter: Model, isSeen: boolean?)
	local holder = holders[shooter]
	if not holder then return end
	holders[shooter] = nil
	showArms(shooter, holder)
	for _, hand in holder.Hands do
		if isSeen and not holder.IsClose and hand.Arm and hand.IsSprung then
			letFall(hand, holder.Floor)
		else
			put(hand)
		end
	end
end

-- Each frame for each holder: `right` and `left`, how the giant hand of that side burns now (nil: none is out).
function giantHandsStone.Hold(shooter: Model, holding: THolding, right: number?, left: number?, dt: number)
	local holder = holders[shooter]
	local isClose = holding.IsClose
	local isFar = (Workspace.CurrentCamera.CFrame.Position - holding.Heart).Magnitude > Tune.FAR
	local takenAt = if holding.IsFresh then clock else -math.huge
	if holder and (isFar or holder.IsClose ~= isClose) then
		takenAt = holder.TakenAt
		giantHandsStone.Drop(shooter)
		holder = nil
	end
	if isFar then return end
	if not holder then
		local one, two = take(1, isClose, holding.IsGold), take(-1, isClose, holding.IsGold)
		if not one or not two then
			if one then put(one) end
			return
		end
		holder = { Hands = { one, two }, IsClose = isClose, TakenAt = takenAt, Floor = 0, Hidden = {}, LookAt = 0 }
		holders[shooter] = holder
	end
	local own = holder :: THolder
	local age = clock - own.TakenAt
	local isHome = age >= Tune.COMES.Upper[2]
	own.Floor = holding.Ground or own.Floor
	local clear = if isClose then 0 else fadeOf(shooter)
	if isHome and not isClose then hideArms(shooter, own) end
	for _, hand in own.Hands do
		local arm = armOf(shooter, hand.Side, isClose)
		if not arm then
			-- Nothing to hang on: out of the place, or it falls.
			if hand.Arm then
				hand.Arm = nil
				hand.Model.Parent = nil
			end
			continue
		end
		hang(hand, arm)
		if isClose and arm.LocalTransparencyModifier ~= 1 then arm.LocalTransparencyModifier = 1 end
		local work = if hand.Side == 1 then right else left
		stepGlow(hand, if work then work elseif right or left then Tune.IDLE else Tune.GLOW, dt)
		stepHand(hand, arm, holding, age, clear, dt)
		for _, stone in STONES do
			if hand.Locked[stone] or comes(stone, age) < 1 then continue end
			hand.Locked[stone] = true
			-- One that stood up with it in hand has had them all along.
			if age < 1 then giantHandsStone.OnLock(shooter, stone, hand.Frames[stone].Position, isClose) end
		end
		stepBolts(hand, work ~= nil, clear)
	end
end

-- Whether nobody has any and none is falling.
function giantHandsStone.IsStill(): boolean
	return #falling == 0 and not next(holders)
end

function giantHandsStone.Step(dt: number)
	clock += dt
	stepFalling(dt)
end

return giantHandsStone
