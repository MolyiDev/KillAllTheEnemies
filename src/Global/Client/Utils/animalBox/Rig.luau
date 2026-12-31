-- An Animal Box look's joints on a body (Told/<Name>: Assets/models/CosmeticBoxes/AnimalBox/game/build.luau writes them): each takes a
-- local CFrame (Set), and Place works out where every MeshPart and Bone goes from the limbs. A part hangs on a Motor6D of the limb its
-- chain begins on and only its Transform is written, so it goes with the limb wherever the body's pose moves that later in the frame. All
-- of it is worked out on a body of an avatar's own size (Scale takes it to the body's): what a motion puts in the world goes by Real.
local Rig = {}

export type TJoint = {
	On: string,
	At: { number },
	Turn: { number },
	Mid: { number },
	Src: { number },
	Bones: { { number } },
	Parents: { number },
}
export type TTold = {
	Name: string,
	Joints: { [string]: TJoint },
	Poses: { [string]: { [string]: { number } } },
}

type TLink = {
	Name: string,
	On: string,
	Limb: string,
	Part: MeshPart,
	Motor: Motor6D,
	Rest: CFrame,
	Source: CFrame,
	Mid: Vector3,
	Size: Vector3,
	Stretch: Vector3,
	-- Where it stands off its limb at rest, on a body of an avatar's own size, and that undone: its motor's C0, so a copy of the body
	-- (which leaves every Transform out) stands with its looks where they belong.
	Stands: CFrame,
	Unstands: CFrame,
	Bones: { { Key: string, Bone: Bone, Parent: string?, Offset: CFrame, Undo: CFrame } },
}

export type TRig = {
	Name: string,
	Model: Model,
	-- The torso as it is drawn, where that is not the one its motion worked from; what hangs on the torso is held by this one.
	Torso: CFrame?,
	Joints: { [string]: TJoint },
	Parts: { [string]: MeshPart },
	-- A link hangs on one before it in this list.
	Links: { TLink },
	-- The one that hangs on a limb and carries the rest (a ride's trunk), and where that joint stands off the root at rest.
	Trunk: TLink?,
	TrunkRest: CFrame,
	Local: { [string]: CFrame },
	World: { [string]: CFrame },
	Moved: { [string]: CFrame },
	Poses: { [string]: { [string]: CFrame } },
	Scale: number,
	-- What a joint or a bone is moved by after its own move (its rider's own first person: ownRide.Ducks), nil for none.
	Ducks: { [string]: CFrame }?,
}

-- Where each limb is on a body that stands with its feet at y = 0: what the looks were built on.
local LIMBS: { [string]: CFrame } = table.freeze({
	HumanoidRootPart = CFrame.new(0, 3, 0),
	Torso = CFrame.new(0, 3, 0),
	Head = CFrame.new(0, 4.5, 0),
	["Right Arm"] = CFrame.new(1.5, 3, 0),
	["Left Arm"] = CFrame.new(-1.5, 3, 0),
	["Right Leg"] = CFrame.new(0.5, 1, 0),
	["Left Leg"] = CFrame.new(-0.5, 1, 0),
})
-- The generator's word for the root.
local ROOT_WORD = "Root"

Rig.LIMBS = LIMBS

local function vector(told: { number }): Vector3
	return Vector3.new(told[1], told[2], told[3])
end

local function turned(told: { number }): CFrame
	return CFrame.Angles(math.rad(told[1]), math.rad(told[2]), math.rad(told[3]))
end

local function limbName(word: string): string
	return if word == ROOT_WORD then "HumanoidRootPart" else word
end

-- `model` (a fresh copy, unparented) hung on `body`'s limbs. Nil when the body lacks a limb it needs or the model a part.
function Rig.New(model: Model, told: TTold, body: { [string]: BasePart }, scale: number): TRig?
	local rig: TRig = {
		Name = told.Name,
		Model = model,
		Joints = told.Joints,
		Parts = {},
		Links = {},
		Trunk = nil,
		TrunkRest = CFrame.identity,
		Local = {},
		World = {},
		Moved = {},
		Poses = {},
		Scale = scale,
	}
	local limbOf: { [string]: string } = {}
	for name in LIMBS do
		limbOf[name] = name
	end
	local rests: { [string]: CFrame } = {}
	local isLeft = true
	while isLeft do
		isLeft = false
		for name, joint in told.Joints do
			local on = limbName(joint.On)
			local limb = limbOf[string.split(on, ".")[1]]
			if limbOf[name] or not limb then continue end
			isLeft = true
			limbOf[name] = limb
			local part, holder = model:FindFirstChild(name), body[limb]
			if not part or not part:IsA("MeshPart") or not holder then return nil end

			local motor = Instance.new("Motor6D")
			motor.Name = "AnimalJoint"
			motor.Part0, motor.Part1 = holder, part
			motor.Parent = part
			local link: TLink = {
				Name = name,
				On = on,
				Limb = limb,
				Part = part,
				Motor = motor,
				Rest = CFrame.new(vector(joint.At)) * turned(joint.Turn),
				Source = CFrame.new(-vector(joint.Src)),
				Mid = vector(joint.Mid),
				Size = part.Size,
				Stretch = Vector3.one,
				Stands = CFrame.identity,
				Unstands = CFrame.identity,
				Bones = {},
			}
			local bones: { Instance } = {}
			for index, at in joint.Bones do
				local parent = joint.Parents[index]
				local holderBone: Instance = if parent == 0 then part else bones[parent]
				local bone = holderBone:FindFirstChildWhichIsA("Bone")
				-- Bones side by side on one parent are told apart by their number.
				for _, child in holderBone:GetChildren() do
					if child:IsA("Bone") and string.match(child.Name, "B(%d+)$") == tostring(index) then
						bone = child
					end
				end
				if not bone then return nil end
				bones[index] = bone
				local before = if parent == 0 then Vector3.zero else vector(joint.Bones[parent])
				table.insert(link.Bones, {
					Key = `{name}.{index}`,
					Bone = bone,
					Parent = if parent == 0 then nil else `{name}.{parent}`,
					Offset = CFrame.new(vector(at) - before),
					Undo = CFrame.new(-vector(joint.Src) - vector(at)),
				})
			end
			rig.Parts[name] = part
			table.insert(rig.Links, link)
			if on == limb and not rig.Trunk then
				rig.Trunk = link
				rig.TrunkRest = LIMBS.HumanoidRootPart:ToObjectSpace(link.Rest)
			end
			-- Built at rest on the standing body, a joint hung on another's bone starts from where that stands.
			local hung = (rests[on] or CFrame.identity) * link.Rest
			rests[name] = hung * link.Source
			link.Stands = LIMBS[limb]:ToObjectSpace(hung * CFrame.new(link.Mid))
			link.Unstands = link.Stands:Inverse()
			for _, held in link.Bones do
				rests[held.Key] = rests[name]
			end
		end
	end
	for name, pose in told.Poses do
		local made = {}
		for joint, at in pose do
			made[joint] = CFrame.new(at[4] / 8, at[5] / 8, at[6] / 8) * turned(at)
		end
		rig.Poses[name] = made
	end
	Rig.Resize(rig, scale)
	return rig
end

-- The body is `scale` times an avatar's own size now.
function Rig.Resize(rig: TRig, scale: number)
	rig.Scale = scale
	for _, link in rig.Links do
		link.Part.Size = link.Size * link.Stretch * scale
		local stands = link.Stands
		link.Motor.C0 = stands.Rotation + stands.Position * scale
		for _, held in link.Bones do
			-- A bone's own place in its part grows with the part.
			local offset = held.Offset
			local at = if held.Parent then offset.Position else offset.Position - link.Mid
			held.Bone.CFrame = CFrame.new(at * scale)
		end
	end
end

-- A joint's own move, on top of rest: a part's name, or "Tail.3" for a bone.
function Rig.Set(rig: TRig, name: string, transform: CFrame)
	rig.Local[name] = transform
end

-- `name` drawn `stretch` times its size about its joint (a tail bristling, a bubble): written only as it changes, since a skinned part's
-- Size rebuilds its cluster (performance/17).
function Rig.Stretch(rig: TRig, name: string, stretch: Vector3)
	for _, link in rig.Links do
		if link.Name ~= name then continue end
		if link.Stretch == stretch then return end
		link.Stretch = stretch
		link.Part.Size = link.Size * stretch * rig.Scale
		return
	end
end

-- Where a joint is, as last placed: its frame stands at the joint itself, turned as the part is.
function Rig.At(rig: TRig, name: string): CFrame
	return rig.World[name]
end

-- `frame`, worked out on a body of an avatar's own size, where it is in the world.
function Rig.Real(rig: TRig, frame: CFrame): CFrame
	local scale = rig.Scale
	return if scale == 1 then frame else frame.Rotation + frame.Position * scale
end

-- `frame`, a body's own, `scale` times as far.
function Rig.Sized(frame: CFrame, scale: number): CFrame
	return if scale == 1 then frame else frame.Rotation + frame.Position * scale
end

-- A frame of the world as a body `scale` times an avatar's own size is worked out in.
function Rig.Unreal(frame: CFrame, scale: number): CFrame
	return if scale == 1 then frame else frame.Rotation + frame.Position / scale
end

-- What a limb does to a thing built at rest on the standing body.
function Rig.Moved(limbs: { [string]: CFrame }, name: string): CFrame
	return limbs[name] * LIMBS[name]:Inverse()
end

local UNREST: { [string]: CFrame } = {}
for name, rest in LIMBS do
	UNREST[name] = rest:Inverse()
end

-- `limbs`: each limb's CFrame by its name on a body of an avatar's own size: what the joints are worked out on; `holders` where the limbs
-- themselves are, when that is not the same (a ride goes where the legs do, and hangs on a root that faces the aim).
function Rig.Place(rig: TRig, limbs: { [string]: CFrame }, holders: { [string]: CFrame }?)
	local byLimb = holders or limbs
	local world, moved, own, scale, ducks = rig.World, rig.Moved, rig.Local, rig.Scale, rig.Ducks
	for name, undo in UNREST do
		moved[name] = limbs[name] * undo
	end
	for _, link in rig.Links do
		local name = link.Name
		local at = moved[link.On] * link.Rest * (own[name] or CFrame.identity)
		if ducks and ducks[name] then
			at *= ducks[name]
		end
		world[name] = at
		moved[name] = at * link.Source
		-- (There its motor stands still and its first bone takes the difference: a motor's Transform can be drawn a frame after the
		-- bones', and the body jumped as the legs turned about.)
		local drawn = if rig.Torso and link.Limb == "Torso" then rig.Torso else nil
		local hung = if drawn and #link.Bones > 0 then drawn * UNREST.Torso * link.Rest else at
		local held = link.Unstands
			* (drawn or byLimb[link.Limb]):ToObjectSpace(hung * CFrame.new(link.Mid * link.Stretch))
		link.Motor.Transform = if scale == 1 then held else held.Rotation + held.Position * scale
		for _, bone in link.Bones do
			local key = bone.Key
			local turn = own[key] or CFrame.identity
			if ducks and ducks[key] then
				turn *= ducks[key]
			end
			local last = (if bone.Parent then world[bone.Parent] else at) * bone.Offset * turn
			world[key] = last
			moved[key] = last * bone.Undo
			local shown = if drawn and not bone.Parent then (hung * bone.Offset):ToObjectSpace(last) else turn
			bone.Bone.Transform = if scale == 1 then shown else shown.Rotation + shown.Position * scale
		end
	end
end

-- Where the rig's trunk will be placed by `limbs`, against `home`.
function Rig.Back(rig: TRig, limbs: { [string]: CFrame }, home: CFrame): CFrame?
	local trunk = rig.Trunk
	if not trunk then return nil end
	return home:ToObjectSpace(
		limbs[trunk.Limb] * UNREST[trunk.Limb] * trunk.Rest * (rig.Local[trunk.Name] or CFrame.identity)
	)
end

-- Part `name`'s own middle at `frame`, whatever its joint says, until the next Place.
function Rig.Put(rig: TRig, name: string, frame: CFrame, holders: { [string]: CFrame })
	for _, link in rig.Links do
		if link.Name ~= name then continue end
		local held = link.Unstands * holders[link.Limb]:ToObjectSpace(frame)
		link.Motor.Transform = held.Rotation + held.Position * rig.Scale
		return
	end
end

return Rig
