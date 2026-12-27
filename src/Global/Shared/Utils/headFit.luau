-- Whether an avatar's own head is no bigger than the round head the worn pieces are cut to, measured once a head. Here,
-- under one require path, so every client copy of what asks (equipmentPieces is required by two) shares the answers.
local Players = game:GetService("Players")

-- The round head with a little to spare: R6's default is drawn 1.19 across and 1.24 tall, an avatar's head on the
-- classic shape 1.16 by 1.18; Roundy is 1.39 across (measured 2026-12-04, Models.md section 41). Studs, as the head is
-- built alone on R15.
local MAX_ACROSS_STUDS = 1.2
local MAX_TALL_STUDS = 1.24

local headFit = {}

-- How much of its size each is drawn at to be no bigger than the round head, 1 for one that is not: by head asset (a
-- description's Head), and by the mesh it draws on R6 (its SpecialMesh's MeshId), which a copy of a body carries and its
-- Humanoid's description does not.
local byAsset: { [number]: number } = {}
local byMesh: { [string]: number } = {}

-- What is known of the head drawing `meshId`: nil while not measured. R6's own round head draws no file.
function headFit.Of(meshId: string): boolean?
	local share = headFit.ShareOf(meshId)
	return if share then share >= 1 else nil
end

-- The share of its size at which the head drawing `meshId` is no bigger than the round one, 1 at most; nil while not measured.
function headFit.ShareOf(meshId: string): number?
	if meshId == "" then return 1 end
	return byMesh[meshId]
end

-- Nothing reports an R6 head's mesh size; the same head on R15 is a MeshPart as big as its mesh.
local function measureAsync(assetId: number): number?
	local alone = Instance.new("HumanoidDescription")
	alone.Head = assetId
	local built, model =
		pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, alone, Enum.HumanoidRigType.R15)
	alone:Destroy()
	if not built or not model then return nil end

	local head = model:FindFirstChild("Head")
	local size = if head and head:IsA("BasePart") then head.Size else Vector3.zero
	model:Destroy()

	local across = math.max(size.X, size.Z, 1e-3)
	return math.min(MAX_ACROSS_STUDS / across, MAX_TALL_STUDS / math.max(size.Y, 1e-3), 1)
end

-- Measures the head `humanoid`'s description wears, drawn as `meshId`; nil when it cannot tell (no head asset, the web
-- failed), and such a head is kept. Yields on the web the first time a head is seen.
function headFit.MeasureAsync(humanoid: Humanoid, meshId: string): boolean?
	local known = headFit.Of(meshId)
	if known ~= nil then return known end

	local read, description = pcall(humanoid.GetAppliedDescription, humanoid)
	if not read or description.Head == 0 then return nil end
	local assetId = description.Head
	local share = byAsset[assetId]
	if not share then
		local measured = measureAsync(assetId)
		if not measured then return nil end
		byAsset[assetId] = measured
		share = measured
	end
	byMesh[meshId] = share

	return share >= 1
end

return headFit
