-- The breaker as drawn (ReplicatedStorage.Models.Missions.Breaker, Assets/models/Missions/Breaker): its parts moved by its
-- joints (breaker.py's rig: export_breaker.py checks each move against it), its lights lit and its key's pieces shown.
-- Written only when it changes: standing still it costs nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local breakerPieces = {}

local HIDDEN = CFrame.new(0, -900, 0)
local WHITE = Color3.new(1, 1, 1)
-- A light that is off: its appearance's Color (build_breaker.luau's OFF).
local OFF = Color3.new(0.3, 0.33, 0.42)
-- Each bone's parent; a part that glows by itself rides the bone named here.
local PARENTS: { [string]: string } = table.freeze({
	Yaw = "Body",
	Head = "Yaw",
	Hammer = "Head",
	ProngL = "Head",
	ProngR = "Head",
	Key1 = "Head",
	Key2 = "Head",
	Key3 = "Head",
	Leg1 = "Body",
	Leg2 = "Body",
	Leg3 = "Body",
	Leg4 = "Body",
})
local RIDES: { [string]: string } = table.freeze({
	Sample1 = "Body",
	Sample2 = "Body",
	Sample3 = "Body",
	Sample4 = "Body",
	Pip1 = "Yaw",
	Pip2 = "Yaw",
	Pip3 = "Yaw",
	Eyes = "Head",
	L1 = "ProngL",
	L2 = "ProngL",
	L3 = "ProngL",
	R1 = "ProngR",
	R2 = "ProngR",
	R3 = "ProngR",
})
-- In the order they are worked out: a parent before its own.
local BONES = { "Yaw", "Head", "Hammer", "ProngL", "ProngR", "Key1", "Key2", "Key3", "Leg1", "Leg2", "Leg3", "Leg4" }
local STEPS = 24

-- How it stands: the fork tipped `Pitch` and turned `Yaw` (radians), its hammer drawn `Hammer` studs, its prongs `Splay`
-- out (radians), its legs folded up `Legs` (radians), and each piece of its key off its place (nil: not shown).
export type TPose = {
	Pitch: number,
	Yaw: number,
	Hammer: number,
	Splay: number,
	Legs: number,
	Keys: { CFrame? },
}

type TPart = { Part: BasePart, Rest: CFrame, Bone: string, Surface: SurfaceAppearance?, Lit: number, Glow: number }

export type TBreaker = {
	Model: Model,
	Parts: { TPart },
	ByName: { [string]: TPart },
	-- Each bone's joint in the model's frame at rest.
	Joints: { [string]: CFrame },
	Bones: { [string]: CFrame },
	At: CFrame,
	Collider: Part,
	List: { BasePart },
	Frames: { CFrame },
}

function breakerPieces.NewPose(): TPose
	return { Pitch = 0, Yaw = 0, Hammer = 0, Splay = 0, Legs = 0, Keys = {} }
end

-- One out of sight, or nil with no model in this place.
function breakerPieces.New(parent: Instance): TBreaker?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild("Missions") else nil
	local template = if folder then folder:FindFirstChild("Breaker") else nil
	if not template then return nil end

	local model = template:Clone() :: Model
	local breaker: TBreaker = {
		Model = model,
		Parts = {},
		ByName = {},
		Joints = {},
		Bones = {},
		At = HIDDEN,
		Collider = Instance.new("Part"),
		List = {},
		Frames = {},
	}
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then continue end
		local joint = part:FindFirstChild("Joint")
		local bone = RIDES[part.Name] or part.Name
		if joint and joint:IsA("Attachment") and PARENTS[part.Name] then
			breaker.Joints[part.Name] = part.CFrame * joint.CFrame
		end
		local one: TPart = {
			Part = part,
			Rest = part.CFrame,
			Bone = bone,
			Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
			Lit = -1,
			Glow = -1,
		}
		breaker.ByName[part.Name] = one
		table.insert(breaker.Parts, one)
	end

	-- Players go round its base, never through it; shots fly over.
	local collider = breaker.Collider
	collider.Name = "Collider"
	collider.Shape = Enum.PartType.Cylinder
	collider.Size = Vector3.new(14, 11.4, 11.4)
	collider.Transparency = 1
	collider.Anchored = true
	collider.CanCollide, collider.CanQuery, collider.CanTouch = false, false, false
	collider.CFrame = HIDDEN
	collider.Parent = model
	model.Parent = parent
	return breaker
end

-- Piece `k` of its key by itself, `scale` times its size, out of sight (a carrier's), or nil with no model.
function breakerPieces.NewPiece(parent: Instance, k: number, scale: number): BasePart?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild("Missions") else nil
	local template = if folder then folder:FindFirstChild("Breaker") else nil
	local key = if template then template:FindFirstChild(`Key{k}`) else nil
	if not key or not key:IsA("BasePart") then return nil end
	local piece = key:Clone()
	piece.Size *= scale
	piece.Anchored = true
	piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
	piece.CFrame = HIDDEN
	piece.Parent = parent
	return piece
end

local function moveOf(bone: string, pose: TPose): CFrame
	if bone == "Yaw" then return CFrame.Angles(0, pose.Yaw, 0) end
	if bone == "Head" then return CFrame.Angles(pose.Pitch, 0, 0) end
	if bone == "Hammer" then return CFrame.new(0, -pose.Hammer, 0) end
	if bone == "ProngL" then return CFrame.Angles(0, 0, -pose.Splay) end
	if bone == "ProngR" then return CFrame.Angles(0, 0, pose.Splay) end
	if string.sub(bone, 1, 3) == "Leg" then return CFrame.Angles(-pose.Legs, 0, 0) end
	return pose.Keys[tonumber(string.sub(bone, 4)) :: number] or CFrame.identity
end

-- Stands it at `at` (its foot on the floor, its front +Z) in `pose`.
function breakerPieces.Place(breaker: TBreaker, at: CFrame, pose: TPose)
	breaker.At = at
	local bones = breaker.Bones
	bones.Body = at
	for _, bone in BONES do
		local joint = breaker.Joints[bone] or CFrame.identity
		bones[bone] = bones[PARENTS[bone]] * joint * moveOf(bone, pose) * joint:Inverse()
	end
	local list, frames = breaker.List, breaker.Frames
	for i, one in breaker.Parts do
		list[i] = one.Part
		local key = if string.sub(one.Bone, 1, 3) == "Key" then tonumber(string.sub(one.Bone, 4)) else nil
		frames[i] = if key and not pose.Keys[key] then HIDDEN else bones[one.Bone] * one.Rest
	end
	Workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Part `name` lit `share` (0 off, 1 on) and glowing `glow` strong.
function breakerPieces.Light(breaker: TBreaker, name: string, share: number, glow: number)
	local one = breaker.ByName[name]
	local surface = if one then one.Surface else nil
	if not one or not surface then return end
	local lit = math.round(math.clamp(share, 0, 1) * STEPS) / STEPS
	local strength = math.round(glow * STEPS) / STEPS
	if lit ~= one.Lit then
		one.Lit = lit
		surface.Color = OFF:Lerp(WHITE, lit)
	end
	if strength ~= one.Glow then
		one.Glow = strength
		surface.EmissiveStrength = strength
	end
end

-- The world frame of bone `name`, and a point of the model's rest carried by it.
function breakerPieces.PointOf(breaker: TBreaker, bone: string, point: Vector3): Vector3
	return (breaker.Bones[bone] or breaker.At) * point
end

function breakerPieces.WayOf(breaker: TBreaker, bone: string, way: Vector3): Vector3
	return (breaker.Bones[bone] or breaker.At):VectorToWorldSpace(way)
end

-- Players walk round it from here on, or through it.
function breakerPieces.Solid(breaker: TBreaker, isSolid: boolean)
	local collider = breaker.Collider
	collider.CFrame = breaker.At * CFrame.new(0, 7, 0) * CFrame.Angles(0, 0, math.pi / 2)
	collider.CanCollide = isSolid
end

function breakerPieces.Free(breaker: TBreaker)
	breaker.Model:Destroy()
end

return breakerPieces
