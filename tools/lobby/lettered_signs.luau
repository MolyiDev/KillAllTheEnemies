-- The map's signs (a BillboardGui's TextLabel saved with the place: AFK WORLD, FREE GEMS!, FREE REWARDS, the AFK
-- place's LOBBY and BACK TO PLAY) lettered as UI/Lettered draws words, built into the place so they stand in Edit too:
-- the label becomes a frame holding the block (the words in the colour's deep tone, dropped a share of their height,
-- inked) under the face (white, its lower half the colour's pale, inked). Both scale with the billboard as the label
-- did (TextScaled), and so does the ink: a share of the letters' size (a stroke in px stayed as thick while the words
-- shrank far off). Run in Edit through Studio's MCP (execute_luau) on the Lobby place and the AFK place; it letters
-- only signs not yet lettered and brings every lettered sign's ink to the share, so it can be run again. Each place's
-- ServerStorage.AfkWorldSource (the AFK map's source) is dressed too.

-- Lettered's numbers (UI/Lettered: Tune.PALE, PALER, DEEP, DEEP_SHARE) and its ink.
local PALE, PALER, DEEP = 0.62, 0.45, 0.45
local DEEP_SHARE = 7 / 84
local INK = Color3.fromRGB(14, 12, 18)
local WHITE = Color3.new(1, 1, 1)
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
-- The ink as a share of the letters' size (Lettered's is 0.07 up to 4 px, about this at a sign's size).
local INK_SHARE = 0.06

local COLORS = {
	["AFK WORLD"] = Color3.fromRGB(255, 46, 139),
	["FREE GEMS!"] = Color3.fromRGB(255, 193, 59),
	["FREE REWARDS"] = Color3.fromRGB(51, 217, 128),
	-- The AFK place's way back.
	["LOBBY"] = Color3.fromRGB(255, 46, 139),
	["BACK TO PLAY"] = Color3.fromRGB(255, 193, 59),
}

local function inkOf(stroke: UIStroke)
	stroke.Color = INK
	stroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	stroke.Thickness = INK_SHARE
	stroke.LineJoinMode = Enum.LineJoinMode.Round
end

local function letters(name: string, from: TextLabel, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = FONT
	label.TextScaled = true
	label.Text = from.Text
	label.TextXAlignment = from.TextXAlignment
	label.TextYAlignment = from.TextYAlignment
	label.TextColor3 = color
	local ink = Instance.new("UIStroke")
	inkOf(ink)
	ink.Parent = label
	return label
end

local function dress(old: TextLabel): string?
	local color = COLORS[old.Text]
	local gui = old.Parent
	if not color or not gui or not gui:IsA("BillboardGui") or gui:FindFirstChild("Lettered") then return nil end

	local holder = Instance.new("Frame")
	holder.Name = "Lettered"
	holder.BackgroundTransparency = 1
	holder.Position = old.Position
	holder.Size = old.Size
	holder.AnchorPoint = old.AnchorPoint
	holder.ZIndex = old.ZIndex

	local block = letters("Block", old, color:Lerp(INK, DEEP))
	block.Position = UDim2.fromScale(0, DEEP_SHARE)
	block.ZIndex = 1
	block.Parent = holder

	local face = letters("Face", old, WHITE)
	face.ZIndex = 2
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.51, color:Lerp(WHITE, PALE)),
		ColorSequenceKeypoint.new(1, color:Lerp(WHITE, PALER)),
	})
	gradient.Parent = face
	face.Parent = holder

	holder.Parent = gui
	old:Destroy()
	return gui:GetFullName() .. ": " .. face.Text
end

local done = {}
local roots = { workspace }
local source = game:GetService("ServerStorage"):FindFirstChild("AfkWorldSource")
if source then table.insert(roots, source) end
for _, root in roots do
	for _, label in root:GetDescendants() do
		if label:IsA("TextLabel") then
			local line = dress(label)
			if line then table.insert(done, line) end
		end
	end
	-- Signs lettered before the ink was a share: their strokes brought to it.
	for _, stroke in root:GetDescendants() do
		local holder = stroke.Parent and stroke.Parent.Parent
		if stroke:IsA("UIStroke") and holder and holder.Name == "Lettered" then inkOf(stroke) end
	end
end
return if #done > 0 then table.concat(done, "\n") else "nothing to letter"
