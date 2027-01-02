-- Turns a gun's model (GunsCore.GetModel) into the Tool a character holds: scaled to the gun's Length, a Handle at the
-- grip facing out of the barrel (GunsCore.FindAxes), a Muzzle attachment at its tip and a Port where its casing
-- leaves, when the model names one. Each child Model named in GunsCore.PIECES (its PrimaryPart the piece's body) is
-- one piece on a Weld of that name, which the clients move (Client/Utils/gunAction, gunSpin). A book (Hold "Book") is
-- built apart (buildBook). A melee weapon (Hold "Melee") or a thrown one ("Throw", "Cast", "Rock") fires nothing, and a staff
-- ("Staff", "Skull"), a box on the shoulder ("Shoulder"), a guitar ("Guitar"), a whip ("Whip") or an axe ("Axe") poses itself:
-- its tip is a `Tip`, not a Muzzle, so no gun hold takes it (its own code poses it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)

-- Where the hand closes on the gun, as fractions of its length from the back and its height from the bottom.
local GRIP_ALONG = 0.32
local GRIP_UP = 0.3
local CORNERS = table.freeze({
	Vector3.new(-1, -1, -1),
	Vector3.new(-1, -1, 1),
	Vector3.new(-1, 1, -1),
	Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1),
	Vector3.new(1, -1, 1),
	Vector3.new(1, 1, -1),
	Vector3.new(1, 1, 1),
})

local function getParts(model: Model): { BasePart }
	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then parts[#parts + 1] = descendant end
	end

	return parts
end

local function measure(model: Model, frame: CFrame): (Vector3, Vector3)
	local low = Vector3.one * math.huge
	local high = -low
	for _, part in getParts(model) do
		local half = part.Size / 2
		for _, corner in CORNERS do
			local point = frame:PointToObjectSpace(part.CFrame * (half * corner))
			low = low:Min(point)
			high = high:Max(point)
		end
	end

	return low, high
end

local function newTool(gun: TData.TGun, handleCFrame: CFrame): (Tool, Part)
	local tool = Instance.new("Tool")
	tool.Name = GunsCore.ToolName(gun)
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.RequiresHandle = true

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.2
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.CFrame = handleCFrame
	handle.Parent = tool
	return tool, handle
end

-- A book's model is at its own size in its own space, the spine's hinge at its pivot (Assets/models/GunSources/EyeBook):
-- the Handle sits on the hinge, `Spine` is welded to it and each child Model (a cover, half a leaf) hangs on a Weld of
-- its name, which EyeBookController turns about the hinge. No Muzzle: a spell leaves from the pages.
local function buildBook(gun: TData.TGun, source: Model): Tool
	local model = source:Clone()
	local tool, handle = newTool(gun, model:GetPivot())
	for _, part in getParts(model) do
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
	end

	for _, child in model:GetChildren() do
		local body = if child:IsA("Model") then child.PrimaryPart else if child:IsA("BasePart") then child else nil
		if not body then continue end
		local weld = Instance.new("Weld")
		weld.Name = child.Name
		weld.Part0 = handle
		weld.Part1 = body
		weld.C0 = handle.CFrame:ToObjectSpace(body.CFrame)
		weld.Parent = handle
	end

	model.Name = "Model"
	model.Parent = tool
	return tool
end

return function(gun: TData.TGun): Tool?
	local source = GunsCore.GetModel(gun)
	if not source then
		warn(`[buildGunTool] no ReplicatedStorage.Models.Guns model for {gun.Name} ({gun.ModelName})`)
		return nil
	end
	if gun.Hold == "Book" then return buildBook(gun, source) end

	local model = source:Clone()
	local frame = GunsCore.FindAxes(model, gun)
	local low, high = measure(model, frame)
	model:ScaleTo(model:GetScale() * gun.Length / math.max(high.X - low.X, 1e-3))
	frame = GunsCore.FindAxes(model, gun)
	low, high = measure(model, frame)

	local grip = frame * Vector3.new(low.X + (high.X - low.X) * GRIP_ALONG, low.Y + (high.Y - low.Y) * GRIP_UP, 0)
	local forward = frame.XVector
	local up = frame.YVector
	local tool, handle = newTool(gun, CFrame.fromMatrix(grip, forward:Cross(up), up, -forward))

	local muzzle = Instance.new("Attachment")
	muzzle.Name = if gun.Hold == "Melee"
			or gun.Hold == "Throw"
			or gun.Hold == "Cast"
			or gun.Hold == "Rock"
			or gun.Hold == "Staff"
			or gun.Hold == "Cup"
			or gun.Hold == "Shoulder"
			or gun.Hold == "Guitar"
			or gun.Hold == "Whip"
			or gun.Hold == "Axe"
			or gun.Hold == "Skull"
			or gun.Hold == "Swing"
			or gun.Hold == "Special"
			or gun.Hold == "Pair"
			or gun.Hold == "Puppet"
		then "Tip"
		else "Muzzle"
	muzzle.Parent = handle
	-- A model says where its barrel ends with a `Muzzle` attachment; without one it is the middle of the front, which
	-- on a gun with a long grip is under the barrel.
	local barrelEnd = model:FindFirstChild("Muzzle", true)
	muzzle.WorldPosition = if barrelEnd and barrelEnd:IsA("Attachment")
		then barrelEnd.WorldPosition
		else frame * Vector3.new(high.X, (low.Y + high.Y) / 2, 0)

	local casingPort = model:FindFirstChild("Port", true)
	if casingPort and casingPort:IsA("Attachment") then
		local port = Instance.new("Attachment")
		port.Name = "Port"
		port.Parent = handle
		port.WorldPosition = casingPort.WorldPosition
	end

	local pieces: { [string]: Model } = {}
	local bodies: { [BasePart]: string } = {}
	for _, name in GunsCore.PIECES do
		local piece = model:FindFirstChild(name)
		local body = if piece and piece:IsA("Model") then piece.PrimaryPart else nil
		if not body then continue end
		pieces[name] = piece :: Model
		bodies[body] = name
	end

	for _, part in getParts(model) do
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		if bodies[part] then continue end

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		for _, piece in pieces do
			if part:IsDescendantOf(piece) then weld.Part0 = piece.PrimaryPart end
		end
		weld.Part1 = part
		weld.Parent = handle
	end

	for body, name in bodies do
		local weld = Instance.new("Weld")
		weld.Name = name
		weld.Part0 = handle
		weld.Part1 = body
		weld.C0 = handle.CFrame:ToObjectSpace(body.CFrame)
		weld.Parent = handle
	end

	model.Name = "Model"
	model.Parent = tool
	return tool
end
