-- Puts an avatar's description on the body equipment is cut to: R6's own torso and limbs, and a round head. The head
-- stays the player's own, since their face is part of it, on its own shape (most are the round one). One wider or
-- taller than the round head is R6's default instead: its face is lost, but a helmet cut to the round head would have
-- it through its walls. Yields on the web the first time a head is seen.
local Players = game:GetService("Players")

-- The round head with a little to spare: R6's default is drawn 1.19 across and 1.24 tall, an avatar's head on the
-- classic shape 1.16 by 1.18; Roundy is 1.39 across (measured 2026-12-04, Models.md section 41).
local MAX_ACROSS_STUDS = 1.2
local MAX_TALL_STUDS = 1.24

local headFits: { [number]: boolean } = {}

-- Nothing reports the size of an R6 head's mesh; the same head on R15 is a MeshPart as big as its mesh.
local function isHeadFittingAsync(assetId: number): boolean
	local known = headFits[assetId]
	if known ~= nil then return known end

	local alone = Instance.new("HumanoidDescription")
	alone.Head = assetId
	local built, model =
		pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, alone, Enum.HumanoidRigType.R15)
	alone:Destroy()
	-- Not measured: kept, as nearly every head is the round one. Asked again next time.
	if not built or not model then return true end

	local head = model:FindFirstChild("Head")
	local size = if head and head:IsA("BasePart") then head.Size else Vector3.zero
	model:Destroy()

	local isFitting = size.X <= MAX_ACROSS_STUDS and size.Z <= MAX_ACROSS_STUDS and size.Y <= MAX_TALL_STUDS
	headFits[assetId] = isFitting
	return isFitting
end

return function(description: HumanoidDescription)
	description.Torso = 0
	description.LeftArm = 0
	description.RightArm = 0
	description.LeftLeg = 0
	description.RightLeg = 0

	-- A head shape the player picked (Blockhead, Roundy) is worn over their head: without it the head is its own shape.
	for _, child in description:GetChildren() do
		if child:IsA("BodyPartDescription") and child.BodyPart == Enum.BodyPart.Head then child.HeadShape = "" end
	end

	if description.Head ~= 0 and not isHeadFittingAsync(description.Head) then description.Head = 0 end
end
