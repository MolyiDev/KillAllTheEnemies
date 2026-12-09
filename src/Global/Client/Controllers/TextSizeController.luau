-- Holds every fixed-size label in PlayerGui at the TextSize its code asked for.
-- Roblox's Text Size setting (GuiService.PreferredTextSize; on a phone it follows the phone's own font size, so it is
-- on for players whose Roblox menu still reads Medium) adds a fixed amount to every label that is not TextScaled, so a
-- small label under a phone's UIScale grew by half and spilled out of the box sized for it. A UITextSizeConstraint is
-- the engine's only opt-out, and its MaxTextSize bounds the size AFTER every UIScale above the label (rur's
-- docs/layout.md, measured against Studio): the cap is the TextSize times those scales, and follows them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ignis = require(ReplicatedStorage.Packages.Ignis)

local PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local TextSizeController = {}

-- Each held label's constraint, and the UIScales on it and its ancestors up to its LayerCollector.
local constraints: { [Instance]: UITextSizeConstraint } = setmetatable({}, { __mode = "k" }) :: any
local scalesOf: { [Instance]: { UIScale } } = setmetatable({}, { __mode = "k" }) :: any
-- The held labels under each UIScale, so a scale that springs re-caps only its own.
local labelsUnder: { [UIScale]: { [Instance]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
-- Each watched UIScale's Scale, each held label's TextSize and the cap last written to it: a scale that springs
-- re-caps every label under it every frame, and a property read or write is an engine call (performance/18).
local scaleValues: { [UIScale]: number } = setmetatable({}, { __mode = "k" }) :: any
local textSizes: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local capped: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

-- MaxTextSize stops at 100: a label drawn bigger goes uncapped (the setting's few px are nothing on it) rather than
-- held down to 100 (the party map's initials).
local MAX_CAP = 100

-- Rounded, not ceiled: a cap a pixel over the drawn size lets the setting add that pixel, and on a phone a label is
-- 6 px tall.
local function cap(label: TextLabel)
	local constraint = constraints[label]
	if not constraint then return end

	local scale = 1
	for _, uiScale in scalesOf[label] do
		scale *= scaleValues[uiScale] or uiScale.Scale
	end

	local size = math.max(1, math.round((textSizes[label] or label.TextSize) * scale))
	if capped[label] == size then return end
	-- Destroyed with its screen (every descendant's Parent is then nil and locked), or out of the tree until it comes
	-- back through DescendantAdded.
	if not label.Parent then return end
	capped[label] = size
	if size > MAX_CAP then
		if constraint.Parent then constraint.Parent = nil end
		return
	end

	constraint.MaxTextSize = size
	if constraint.Parent ~= label then constraint.Parent = label end
end

local function capAll(uiScale: UIScale)
	local labels = labelsUnder[uiScale]
	if not labels then return end
	for label in labels do
		cap(label :: TextLabel)
	end
end

-- A UIScale scales its parent and everything under it, the label's own included. The first label under a scale
-- connects it: moved or removed, it scales other labels or none, so each label it held looks its chain up again.
local function chain(label: Instance)
	local scales = {}
	local count = 0
	local node: Instance? = label
	while node and node ~= PlayerGui do
		local uiScale = node:FindFirstChildOfClass("UIScale")
		if uiScale then
			count += 1
			scales[count] = uiScale
			if not labelsUnder[uiScale] then
				labelsUnder[uiScale] = setmetatable({}, { __mode = "k" }) :: any
				scaleValues[uiScale] = uiScale.Scale
				uiScale:GetPropertyChangedSignal("Scale"):Connect(function()
					scaleValues[uiScale] = uiScale.Scale
					capAll(uiScale)
				end)
				uiScale.AncestryChanged:Connect(function()
					local labels = labelsUnder[uiScale]
					labelsUnder[uiScale] = setmetatable({}, { __mode = "k" }) :: any
					for held in labels do
						if held.Parent then chain(held) end
					end
				end)
			end
			labelsUnder[uiScale][label] = true
		end
		if node:IsA("LayerCollector") then break end
		node = node.Parent
	end

	scalesOf[label] = scales
	cap(label :: TextLabel)
end

-- A TextScaled label ignores the setting, and one with its own constraint already sets its bounds. Both are decided
-- when the label arrives: vide parents a label's children and sets TextScaled before the label reaches PlayerGui.
local function track(instance: Instance)
	if not (instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox")) then return end
	-- Moved within PlayerGui (DescendantAdded fires again): it may sit under other scales now.
	if constraints[instance] then return chain(instance) end
	if instance:FindFirstChildOfClass("UITextSizeConstraint") then return end

	local label = instance :: TextLabel
	if label.TextScaled then return end

	local constraint = Instance.new("UITextSizeConstraint")
	constraints[label] = constraint
	textSizes[label] = label.TextSize
	capped[label] = nil
	-- Cleared out of a live label (its Parent is then locked): the label is let go.
	constraint.Destroying:Connect(function()
		if constraints[label] ~= constraint then return end
		constraints[label] = nil
		capped[label] = nil
	end)
	chain(label)

	label:GetPropertyChangedSignal("TextSize"):Connect(function()
		textSizes[label] = label.TextSize
		cap(label)
	end)
end

TextSizeController.OnStart = function()
	PlayerGui.DescendantAdded:Connect(track)
	for _, descendant in PlayerGui:GetDescendants() do
		track(descendant)
	end
end

return Ignis.Register(TextSizeController)
