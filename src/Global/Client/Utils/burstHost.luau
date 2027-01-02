-- Where a burst's emitters hang, loose in the world: an Attachment at rest on an unseen speck of a Part of its own, and it
-- is the Part that is moved to each place it throws at. Never the Attachment: the engine builds every emitter on one again
-- each time the Attachment's own CFrame is written, on or off, some 0.1 ms each on a phone and the whole frame waits; one
-- carried by its Part is left alone (performance/20-phone-findings.md).
local Workspace = game:GetService("Workspace")

local burstHost = {}

local SPECK = Vector3.one * 0.05

-- `attachment` (a kit's copy, its emitters on it) onto a Part of its own, where it stands now.
function burstHost.Adopt(attachment: Attachment): Attachment
	local part = Instance.new("Part")
	part.Name = attachment.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = SPECK
	part.CFrame = attachment.CFrame
	attachment.CFrame = CFrame.identity
	attachment.Parent = part
	part.Parent = Workspace.Terrain
	return attachment
end

function burstHost.New(name: string): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	return burstHost.Adopt(attachment)
end

function burstHost.Place(attachment: Attachment, frame: CFrame)
	(attachment.Parent :: BasePart).CFrame = frame
end

-- To `at`, turned as it is.
function burstHost.PlaceAt(attachment: Attachment, at: Vector3)
	(attachment.Parent :: BasePart).Position = at
end

return burstHost
