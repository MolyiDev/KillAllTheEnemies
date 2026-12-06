--!nonstrict
-- What the hero's 3D scenes are built from: a blocky R6 stand-in for a body, the equipment's accessories put on a body
-- by their attachments, and a weapon's model as loose parts. Every part is anchored: a scene places each one itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)

local Rig = {}

-- A stand-in's colours: a default avatar's.
Rig.AVATAR = table.freeze({
	Skin = Color3.fromRGB(234, 184, 146),
	Shirt = Color3.fromRGB(52, 58, 78),
	Pants = Color3.fromRGB(34, 38, 52),
})

-- The R6 attachments an avatar carries, for a stand-in (Roblox's own places on each part).
local ATTACHMENTS = {
	Head = {
		HatAttachment = Vector3.new(0, 0.6, 0),
		HairAttachment = Vector3.new(0, 0.6, 0),
		FaceFrontAttachment = Vector3.new(0, 0, -0.6),
	},
	Torso = {
		NeckAttachment = Vector3.new(0, 1, 0),
		BodyFrontAttachment = Vector3.new(0, 0, -0.5),
		BodyBackAttachment = Vector3.new(0, 0, 0.5),
		WaistCenterAttachment = Vector3.new(0, -1, 0),
		WaistFrontAttachment = Vector3.new(0, -1, -0.5),
		WaistBackAttachment = Vector3.new(0, -1, 0.5),
		LeftCollarAttachment = Vector3.new(-1, 1, 0),
		RightCollarAttachment = Vector3.new(1, 1, 0),
	},
	["Left Arm"] = { LeftShoulderAttachment = Vector3.new(0, 1, 0), LeftGripAttachment = Vector3.new(0, -1, 0) },
	["Right Arm"] = { RightShoulderAttachment = Vector3.new(0, 1, 0), RightGripAttachment = Vector3.new(0, -1, 0) },
	["Left Leg"] = { LeftFootAttachment = Vector3.new(0, -1, 0) },
	["Right Leg"] = { RightFootAttachment = Vector3.new(0, -1, 0) },
}

-- A blocky R6 body in `colors` (Skin, Shirt, Pants; Rig.AVATAR's by default), standing with its feet at y -3 and
-- facing -Z. `isBlockHead`: a plain block for a head, with no face.
function Rig.StandIn(colors: { [string]: Color3 }?, isBlockHead: boolean?): Model
	local palette = colors or Rig.AVATAR
	local model = Instance.new("Model")
	model.Name = "Avatar"
	local parts = {
		{ "Torso", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0), palette.Shirt },
		{ "Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), palette.Skin },
		{ "Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), palette.Skin },
		{ "Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), palette.Skin },
		{ "Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), palette.Pants },
		{ "Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), palette.Pants },
	}
	for _, spec in parts do
		local part = Instance.new("Part")
		part.Name = spec[1]
		part.Size = spec[2]
		part.CFrame = CFrame.new(spec[3])
		part.Color = spec[4]
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if spec[1] == "Head" then
			if isBlockHead then
				part.Size = Vector3.new(1.2, 1.2, 1.2)
			else
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Head
				mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
				mesh.Parent = part
				local face = Instance.new("Decal")
				face.Texture = "rbxasset://textures/face.png"
				face.Face = Enum.NormalId.Front
				face.Parent = part
			end
		end
		for name, at in ATTACHMENTS[spec[1]] do
			local attachment = Instance.new("Attachment")
			attachment.Name = name
			attachment.Position = at
			attachment.Parent = part
		end
		part.Parent = model
	end
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Parent = model

	return model
end

-- The body's attachment named `name`, on whichever part carries it.
function Rig.BodyAttachment(body: Model, name: string): Attachment?
	for _, part in body:GetChildren() do
		if not part:IsA("BasePart") then continue end
		local found = part:FindFirstChild(name)
		if found and found:IsA("Attachment") then return found end
	end

	return nil
end

-- What rides a body: a part, the body part it hangs on, its rest place on it, the accessory's name and, for a piece
-- that moves, its Pivot attachment's place in the part.
export type TRider = { Part: BasePart, On: BasePart, Rest: CFrame, Name: string, Pivot: CFrame? }

-- Every accessory of an equipment model put on `body` by its handle's attachment, added to `riders`.
function Rig.Wear(body: Model, modelName: string, parent: Instance, riders: { TRider })
	local folder = ReplicatedStorage.Models.Equipment:FindFirstChild(modelName)
	if not folder then return end

	for _, accessory in folder:GetChildren() do
		local handle = accessory:FindFirstChild("Handle")
		if not handle then continue end
		local own, pivot
		for _, child in handle:GetChildren() do
			if not child:IsA("Attachment") then continue end
			if child.Name == "Pivot" then
				pivot = child.CFrame
			elseif not own then
				own = child
			end
		end
		local on = if own then Rig.BodyAttachment(body, own.Name) else nil
		if not on then continue end
		local copy = handle:Clone()
		copy.Anchored = true
		copy.CFrame = on.WorldCFrame * own.CFrame:Inverse()
		copy.Parent = parent
		local part = on.Parent :: BasePart
		table.insert(riders, {
			Part = copy,
			On = part,
			Rest = part.CFrame:ToObjectSpace(copy.CFrame),
			Name = accessory.Name,
			Pivot = pivot,
		})
	end
end

-- A weapon's model as loose parts, each with its place in the weapon's own frame (the gun's axes where `useAxes`, its
-- pivot's otherwise), parented to `parent`.
function Rig.WeaponParts(model: Model, data, useAxes: boolean, parent: Instance): { [BasePart]: CFrame }
	local copy = model:Clone()
	local frame = if useAxes then GunsCore.FindAxes(copy, data) else copy:GetPivot()
	local rests = {}
	for _, part in copy:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = true
		rests[part] = frame:ToObjectSpace(part.CFrame)
	end
	copy.Parent = parent

	return rests
end

return Rig
