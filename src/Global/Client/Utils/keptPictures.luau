-- Pictures kept ready to draw. Until its picture is on the graphics card a Beam is a plain pane of its colour as wide as it
-- is, a second long the first time, and one only fetched is dropped again before it is wanted (domeFx met the same). So a
-- hair of a Beam wears each, parked under the world for good. For what the first shot of a ray is made of; not for a
-- picture that may come late.
local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")

local keptPictures = {}

local PARKED = CFrame.new(0, -4400, 0)
local kept: { [string]: boolean } = {}
local holder: Part? = nil

-- Yields until they are fetched: call it in a thread of its own.
function keptPictures.Keep(pictures: { string })
	local new: { string } = {}
	for _, picture in pictures do
		if kept[picture] then continue end
		kept[picture] = true
		table.insert(new, picture)
	end
	if #new == 0 then return end
	local part = holder
	if not part then
		part = Instance.new("Part")
		part.Name = "KeptPictures"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Transparency = 1
		part.Size = Vector3.one * 0.2
		part.CFrame = PARKED
		part.Parent = Workspace
		holder = part
	end
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	b.Position = Vector3.yAxis
	a.Parent, b.Parent = part, part
	local beams: { Instance } = {}
	for _, picture in new do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Texture = picture
		beam.Width0, beam.Width1 = 0.1, 0.1
		beam.Parent = part
		table.insert(beams, beam)
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, beams)
end

return keptPictures
