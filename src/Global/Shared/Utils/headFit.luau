-- Whether an avatar's own head is no bigger than the round head the worn pieces are cut to, measured once a head. Here,
-- under one require path, so every client copy of what asks (equipmentPieces is required by two) shares the answers.
local Players = game:GetService("Players")

-- The round head with a little to spare: R6's default is drawn 1.19 across and 1.24 tall, an avatar's head on the
-- classic shape 1.16 by 1.18; Roundy is 1.39 across (measured 2026-12-04, Models.md section 41). Studs, as the head is
-- built alone on R15.
local MAX_ACROSS_STUDS = 1.2
local MAX_TALL_STUDS = 1.24

local headFit = {}

-- By head asset (a description's Head), and by the mesh it draws on R6 (its SpecialMesh's MeshId), which a copy of a
-- body carries and its Humanoid's description does not.
local byAsset: { [number]: boolean } = {}
local byMesh: { [string]: boolean } = {}

-- What is known of the head drawing `meshId`: nil while not measured. R6's own round head draws no file.
function headFit.Of(meshId: string): boolean?
	if meshId == "" then return true end
	return byMesh[meshId]
end

-- Nothing reports an R6 head's mesh size; the same head on R15 is a MeshPart as big as its mesh.
local function measureAsync(assetId: number): boolean?
	local alone = Instance.new("HumanoidDescription")
	alone.Head = assetId
	local built, model =
		pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, alone, Enum.HumanoidRigType.R15)
	alone:Destroy()
	if not built or not model then return nil end

	local head = model:FindFirstChild("Head")
	local size = if head and head:IsA("BasePart") then head.Size else Vector3.zero
	model:Destroy()

	return size.X <= MAX_ACROSS_STUDS and size.Z <= MAX_ACROSS_STUDS and size.Y <= MAX_TALL_STUDS
end

-- Measures the head `humanoid`'s description wears, drawn as `meshId`; nil when it cannot tell (no head asset, the web
-- failed), and such a head is kept. Yields on the web the first time a head is seen.
function headFit.MeasureAsync(humanoid: Humanoid, meshId: string): boolean?
	local known = headFit.Of(meshId)
	if known ~= nil then return known end

	local read, description = pcall(humanoid.GetAppliedDescription, humanoid)
	if not read or description.Head == 0 then return nil end
	local assetId = description.Head
	local isFitting = byAsset[assetId]
	if isFitting == nil then
		local measured = measureAsync(assetId)
		if measured == nil then return nil end
		byAsset[assetId] = measured
		isFitting = measured
	end
	byMesh[meshId] = isFitting

	return isFitting
end

return headFit
