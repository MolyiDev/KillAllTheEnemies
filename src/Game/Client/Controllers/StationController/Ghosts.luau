-- What the station shows, drawn unseen under the scene before it: a texture streams in at full size only once it is drawn,
-- and the tutorial cuts straight from its dig to the room (its studs, the sky in its windows, the map on its screen), and
-- from the photo in the commander's hand to its moment (GOOBER in it). A few at a time before the lens, too faint to be
-- seen, as the planet is (Planet.WarmUnder).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tune = table.freeze({
	-- This see-through, this wide at most (studs), this far ahead of the lens.
	CLEAR = 0.995,
	WIDE = 2,
	AHEAD = 3.2,
	-- So many at once, for this long each lot.
	LOT = 4,
	SECONDS = 3,
	-- The pictures' gui, under the scene's bars (Overlay's, 50), and how big each is drawn there (pixels).
	ORDER = 40,
	PICTURE = 6,
})

export type TGhosts = {
	Folder: Folder,
	Parts: { BasePart },
	Pictures: ScreenGui,
	-- A piece of each model kept, before the lens from start to end.
	Kept: { BasePart },
	-- The first of the lot drawn now (past the last once all have been), and os.clock the next takes over.
	First: number,
	NextAt: number,
}

local Ghosts = {}

local function faint(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Size *= Tune.WIDE / math.max(part.Size.X, part.Size.Y, part.Size.Z)
	if part.Transparency < 1 then part.Transparency = Tune.CLEAR end
	for _, item in part:GetDescendants() do
		if item:IsA("Decal") then item.Transparency = Tune.CLEAR end
	end
end

-- A plate wearing the room's studs, nil when it has none.
local function studsOf(room: Instance): BasePart?
	local worn = room:FindFirstChildWhichIsA("Texture", true)
	if not worn then return nil end
	local plate = Instance.new("Part")
	plate.Size = Vector3.new(Tune.WIDE, Tune.WIDE, 0.1)
	plate.Transparency = 1
	local studs = worn:Clone()
	-- Toward the lens.
	studs.Face = Enum.NormalId.Back
	studs.Parent = plate

	return plate
end

-- The largest part of `model`, whose one paint covers all of it.
local function largestOf(model: Instance): BasePart?
	local largest: BasePart? = nil
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
		if not largest or part.Size.Magnitude > largest.Size.Magnitude then largest = part end
	end
	return largest
end

-- The room's studs and the sky's pieces, in `parent`, and the images `pictures`, drawn from the start; nil where the place
-- has no station. `kept`: models painted from one picture each, held drawn to the end.
function Ghosts.New(pictures: { string }, parent: Instance, kept: { Instance }?): TGhosts?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local room = if models then models:FindFirstChild("Station") else nil
	local pieces = if models then models:FindFirstChild("SkyPieces") else nil
	if not room or not pieces then return nil end

	local parts: { BasePart } = {}
	local studs = studsOf(room)
	if studs then table.insert(parts, studs) end
	for _, piece in pieces:GetChildren() do
		if piece:IsA("BasePart") then table.insert(parts, piece:Clone()) end
	end
	for _, part in parts do
		faint(part)
	end
	local folder = Instance.new("Folder")
	folder.Name = "StationGhosts"
	folder.Parent = parent
	local held: { BasePart } = {}
	for _, model in kept or {} do
		local part = largestOf(model)
		if not part then continue end
		local ghost = part:Clone()
		-- Its paint alone: a joint among its children still holds the model's own part.
		for _, item in ghost:GetChildren() do
			if not item:IsA("SurfaceAppearance") then item:Destroy() end
		end
		faint(ghost)
		ghost.Parent = folder
		table.insert(held, ghost)
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "StationGhosts"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = Tune.ORDER
	for _, picture in pictures do
		local label = Instance.new("ImageLabel")
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.fromScale(0.5, 0)
		label.Size = UDim2.fromOffset(Tune.PICTURE, Tune.PICTURE)
		label.BackgroundTransparency = 1
		label.Image = picture
		label.Parent = gui
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return { Folder = folder, Parts = parts, Kept = held, Pictures = gui, First = 1 - Tune.LOT, NextAt = 0 }
end

-- Once a frame of the scene over them, seen from `view`.
function Ghosts.Step(ghosts: TGhosts, view: CFrame)
	local parts = ghosts.Parts
	local frame = view * CFrame.new(0, 0, -Tune.AHEAD)
	for _, part in ghosts.Kept do
		part.CFrame = frame
	end
	if ghosts.First > #parts then return end
	local now = os.clock()
	if now >= ghosts.NextAt then
		ghosts.First += Tune.LOT
		ghosts.NextAt = now + Tune.SECONDS
		for index, part in parts do
			local isInLot = index >= ghosts.First and index < ghosts.First + Tune.LOT
			part.Parent = if isInLot then ghosts.Folder else nil
		end
	end

	for index = ghosts.First, math.min(ghosts.First + Tune.LOT - 1, #parts) do
		parts[index].CFrame = frame
	end
end

function Ghosts.Destroy(ghosts: TGhosts)
	ghosts.Folder:Destroy()
	for _, part in ghosts.Parts do
		part:Destroy()
	end
	ghosts.Pictures:Destroy()
end

return Ghosts
