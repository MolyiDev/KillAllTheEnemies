--!strict
--[[
	The Slime's models (ReplicatedStorage.Models.Slime, built by Assets/models/Abilities/Slime/build.sh): clones, their moods and their bones.

	Every one stands on the floor by its pivot and its face looks along -Z: PivotTo(CFrame.lookAt(feet, whoever it looks at)). Anchored for good, no
	part collides or answers a query. Made at the size drawn, 8 pixels a stud. Size a skinned one with ScaleTo (a write a frame rebuilds its cluster).

	  SlimeBall 2.0 x 2.2 x 2.9 (its tail behind it), SlimeSplit 3.2 x 1.4 x 1.3, Slimeling 1.7 x 1.8 x 1.6: one MeshPart, the PrimaryPart, no shadow.
	  BouncePad 13.7 across, 4.7 high at its curl: Body, Skin (its top, 0.3 clear), and Rig, an unseen Part with the bones, the PrimaryPart.
	  GiantSlime 13.8 across, 12.9 high: Body (0.62 clear), Thick (crown and foot), Solid (face, far wall, bubbles, boot, coin), and Rig.

	BONES are moved by their Transform, in studs at the model's own size, and only move and turn. Every bone rests unturned, so at rest every Transform is
	CFrame.identity; the axes are the FACE's: +X to its left, +Y up, +Z out of the face, away from it. Poses: slimePoses.

	  GiantSlime (30), each bone where its joint rests in those axes from the floor under its middle:
	    Root (0, 0, 0)                      all of it
	      Foot_F/B/L/R (6 out, y 0.8)       the foot's ring: out as it squashes, in as it stretches
	      Low (0, 1.6, 0)                   the body's lower third
	        Dregs (0, 1.6, 0)               the boot and the coin
	        Mid (0, 4.8, 0)                 its middle
	          Side_F/B/L/R (6 out, y 4.8)   the belly's ring
	          CheekL/R (+-5.1, 3.0, 4.7)    out: puffed
	          Mouth (0, 2.75, 6.8)          the whole smile, riding on the skin
	            LipU (0, 3.4, 6.8), Jaw (0, 2.2, 6.8), MouthL/R (+-0.9, 2.9, 6.8), Throat (0, 2.8, 5.6)
	                                        shut at rest; MOUTH_WIDE times 0 to 1 opens it (Wide needs its Mouth, Cheek and Eye bones too)
	          Top (0, 8.2, 0)               the crown
	            EyeL/R (+-2.55, 4.5, 6.1)   each eye; its _Up and _Low bones shut it to a happy arc (giantSlimeFace lays all of them)
	            Peak1 (0.2, 9.8, 0), Peak2 (1.5, 11.4, 0), Drip (3.2, 11.3, 0)   the curl, root to tip
	  BouncePad (18), all under Root: Skin (0, 0.85, 0) the middle of its top, Rim1 to Rim8 (5.05 out, y 0.75; 1 is the face's, then to its left),
	    EyeLeft/Right, ShutLeft/Right, Smile, Aah, CheekLeft/Right: what a pose does not show is sunk in the body.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local slimePoses = require(script.Parent.slimePoses)

export type TMood = "Awake" | "Blink"
export type TBones = { [string]: Bone }
export type TPose = { [string]: CFrame }

local slimeModels = {}

-- How far each of the giant's mouth bones goes from shut to wide open.
slimeModels.MOUTH_WIDE = table.freeze({
	LipU = Vector3.new(0, 6.4, -1.3),
	Jaw = Vector3.new(0, -3.6, 0.25),
	MouthL = Vector3.new(6.2, 0.9, -1.8),
	MouthR = Vector3.new(-6.2, 0.9, -1.8),
	Throat = Vector3.new(0, 1.2, -9.5),
}) :: { [string]: Vector3 }

-- The bones that shut a skinned one's eyes, and the pose that has them shut. The giant's lids work in any pose; the pad's are where they are at rest.
local LIDS = table.freeze({
	GiantSlime = { Bones = { "EyeL_Up", "EyeL_Low", "EyeR_Up", "EyeR_Low" }, Shut = slimePoses.Giant.Blink },
	BouncePad = { Bones = { "EyeLeft", "EyeRight", "ShutLeft", "ShutRight" }, Shut = slimePoses.Pad.Blink },
}) :: { [string]: { Bones: { string }, Shut: TPose } }

local function folder(): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	return if models then models:FindFirstChild("Slime") else nil
end

-- A copy of `name`, not in the world yet; nil while it is not served.
function slimeModels.Clone(name: string): Model?
	local source = folder()
	local model = if source then source:FindFirstChild(name) else nil
	return if model and model:IsA("Model") then model:Clone() else nil
end

-- A skinned model's bones by name; empty for the little ones. Read once a clone.
function slimeModels.Bones(model: Model): TBones
	local bones: TBones = {}
	for _, one in model:GetDescendants() do
		if one:IsA("Bone") then bones[one.Name] = one end
	end

	return bones
end

-- Its eyes open, or shut in two happy arcs. `bones`: a skinned one's; a pose laid after it opens them again.
function slimeModels.SetMood(model: Model, mood: TMood, bones: TBones?)
	local lids = LIDS[model.Name]
	if lids then
		local scale = model:GetScale()
		local of = bones or slimeModels.Bones(model)
		for _, name in lids.Bones do
			local bone = of[name]
			local at = if mood == "Blink" then lids.Shut[name] else nil
			if bone then bone.Transform = if at then at.Rotation + at.Position * scale else CFrame.identity end
		end

		return
	end

	-- A script may not write a map's id, so the whole look is changed for one built with it.
	local part = model.PrimaryPart
	local worn = if part then part:FindFirstChildOfClass("SurfaceAppearance") else nil
	if not part or (worn and worn.Name == mood) then return end
	local source = folder()
	local moods = if source then source:FindFirstChild("Moods") else nil
	local wearer = if moods then moods:FindFirstChild(mood) else nil
	local look = if wearer then wearer:FindFirstChildOfClass("SurfaceAppearance") else nil
	if not look then return end
	look:Clone().Parent = part
	if worn then worn:Destroy() end
end

-- Lays `bones` in `pose` (slimePoses.Giant.X, .Pad.X), or `share` of the way from it to `toward`. `scale`: the model's GetScale, 1 when left out.
function slimeModels.Pose(bones: TBones, pose: TPose, toward: TPose?, share: number?, scale: number?)
	local grown = scale or 1
	local far = share or 0
	for name, bone in bones do
		local at = pose[name] or CFrame.identity
		if toward then at = at:Lerp(toward[name] or CFrame.identity, far) end
		bone.Transform = if grown == 1 then at else at.Rotation + at.Position * grown
	end
end

return slimeModels
