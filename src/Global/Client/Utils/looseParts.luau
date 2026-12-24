-- The things a worn piece's trick puts into the world (Models.Equipment's own folders of them: the Crystal Heart's
-- crystals, the Egg Sac's young), and moving many of them in one call a frame: each is a Handle whose attachment is
-- where it is placed by.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local looseParts = {}

-- What moves this frame: its parts, where to, and how many.
export type TBatch = { Parts: { BasePart }, To: { CFrame }, Count: number }

-- Where one nobody uses waits: out of sight, near enough to come back cheaply (motorParts.PARK).
looseParts.PARK = CFrame.new(0, -400, 0)

-- A copy of the thing `name` of the folder `model`, parked in the world, and what takes the frame it is placed by to
-- its part's own; nil while the place lacks it.
function looseParts.Copy(model: string, name: string): (MeshPart?, CFrame)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local equipment = if models then models:FindFirstChild("Equipment") else nil
	local folder = if equipment then equipment:FindFirstChild(model) else nil
	local accessory = if folder then folder:FindFirstChild(name) else nil
	local handle = if accessory then accessory:FindFirstChild("Handle") else nil
	if not handle or not handle:IsA("MeshPart") then return nil, CFrame.identity end

	local part = handle:Clone()
	part.Name = `{model}{name}`
	part.Anchored = true
	part.CastShadow = false
	part.CFrame = looseParts.PARK
	part.Parent = Workspace
	local origin = part:FindFirstChildOfClass("Attachment")
	return part, if origin then origin.CFrame:Inverse() else CFrame.identity
end

function looseParts.NewBatch(): TBatch
	return { Parts = {}, To = {}, Count = 0 }
end

function looseParts.Move(batch: TBatch, part: BasePart, to: CFrame)
	local count = batch.Count + 1
	batch.Count = count
	batch.Parts[count] = part
	batch.To[count] = to
end

-- Everything moved since the last Flush put there.
function looseParts.Flush(batch: TBatch)
	if batch.Count == 0 then return end
	Workspace:BulkMoveTo(batch.Parts, batch.To, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(batch.Parts)
	table.clear(batch.To)
	batch.Count = 0
end

return looseParts
