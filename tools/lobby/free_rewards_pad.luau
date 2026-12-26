-- Turns the plaza's old like pad (Workspace.Lobby.Map.Extra.LikeModel) into the free rewards' pad, or rebuilds the
-- gift on it: the gift is the uploaded model of Assets/models/Lobby/FreeRewards (Gift.bbmodel; its asset_ids.json),
-- a MeshPart a piece (Body, Lid, LoopL, LoopR, Gems, Gem) each with its maps and a `Pivot` attachment at its piece's
-- pivot, standing on its base over the pad where the thumb stood. The line over it says FREE REWARDS and its prompt
-- opens the free rewards screen on a press (FreeRewardsCore.PROMPT, no hold). Run in the Edit DataModel of the lobby
-- and of the AFK place (its Workspace.Lobby and ServerStorage.AfkWorldSource) through Studio's MCP (execute_luau),
-- then save. Safe to run again.
local InsertService = game:GetService("InsertService")

local MODEL = 129072312377345
local COLOR = "rbxassetid://113589901372835"
local EMISSIVE = "rbxassetid://140270283171299"
-- make_gift.py's SHINE_TINT: the Gems' light.
local GLOW_TINT = Color3.fromRGB(96, 196, 255)
-- Each piece's middle and pivot in the model's space, studs (export/manifest.json). A part is set at its middle,
-- unturned, as the Witch's builder does: the uploaded Model's own pivot carries the FBX importer's turn, and moving the
-- parts through it laid the gift on its side.
local MIDDLES = {
	Body = Vector3.new(0, 1.375, 0),
	Lid = Vector3.new(0, 2.875, 0),
	LoopL = Vector3.new(-0.68482, 3.83058, -0.68482),
	LoopR = Vector3.new(0.68482, 3.83058, 0.68482),
	Gems = Vector3.new(-0.00077, 2.45307, 0.0015),
	Gem = Vector3.new(0, 2.40625, 0),
}
local PIVOTS = {
	Body = Vector3.new(0, 0, 0),
	Lid = Vector3.new(0, 2.125, 0),
	LoopL = Vector3.new(-0.30936, 3.375, -0.30936),
	LoopR = Vector3.new(0.30936, 3.375, 0.30936),
	Gems = Vector3.new(0, 2.375, 0),
	Gem = Vector3.new(0, 2.6875, 0),
}

local function build(extra: Instance): string
	local pad = extra:FindFirstChild("FreeRewards") or extra:FindFirstChild("LikeModel")
	assert(pad, "no LikeModel or FreeRewards under " .. extra:GetFullName())
	pad.Name = "FreeRewards"

	-- Where the gift's base stands: the old gift's (its pivot, the old box's middle, 1.2 over its base), or the thumb's.
	local old = pad:FindFirstChild("Animate")
	local oldGift = pad:FindFirstChild("Gift")
	local base: Vector3
	if oldGift and oldGift:FindFirstChild("Body") and oldGift.Body:IsA("MeshPart") then
		-- This gift built before: under its Body's middle, level with its lowest part's bottom (its pivot is not
		-- trusted).
		local bottom = math.huge
		for _, part in oldGift:GetChildren() do
			if part:IsA("BasePart") then bottom = math.min(bottom, part.Position.Y - part.Size.Y / 2) end
		end
		base = Vector3.new(oldGift.Body.Position.X, bottom, oldGift.Body.Position.Z)
	elseif oldGift then
		base = oldGift:GetPivot().Position - Vector3.new(0, 1.2, 0)
	elseif old then
		base = old.Position - Vector3.new(0, 1.75, 0)
	else
		error("no Animate union or Gift to place the gift by")
	end
	if oldGift then oldGift:Destroy() end
	if old then old:Destroy() end

	local loaded = InsertService:LoadAsset(MODEL)
	local gift = loaded:FindFirstChildWhichIsA("Model")
	assert(gift, "the uploaded asset holds no Model")
	gift.Name = "Gift"
	for _, part in gift:GetChildren() do
		if not part:IsA("MeshPart") then continue end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.new(1, 1, 1)
		for _, child in part:GetChildren() do
			if child:IsA("SurfaceAppearance") or child:IsA("Attachment") then child:Destroy() end
		end
		local look = Instance.new("SurfaceAppearance")
		look.ColorMapContent = Content.fromUri(COLOR)
		look.EmissiveMaskContent = Content.fromUri(EMISSIVE)
		look.EmissiveTint = GLOW_TINT
		look.EmissiveStrength = 1
		-- The maps are pixel art: saved crisp in the place, as the guns' models are.
		look.ResampleMode = Enum.ResamplerMode.Pixelated
		look.Parent = part
		local middle = MIDDLES[part.Name]
		assert(middle, `the upload has a part {part.Name} the gift does not`)
		part.CFrame = CFrame.new(base + middle)
		local pivot = Instance.new("Attachment")
		pivot.Name = "Pivot"
		pivot.Position = (PIVOTS[part.Name] or Vector3.zero) - middle
		pivot.Parent = part
	end
	-- The uploaded Body's PivotOffset carries the FBX importer's turn: cleared, so the model's pivot is its base, upright.
	local body = gift:FindFirstChild("Body") :: BasePart
	gift.PrimaryPart = nil
	for _, part in gift:GetChildren() do
		if part:IsA("BasePart") then part.PivotOffset = CFrame.new() end
	end
	gift.PrimaryPart = body
	body.PivotOffset = body.CFrame:ToObjectSpace(CFrame.new(base))
	local rx, ry, rz = gift:GetPivot():ToOrientation()
	assert(math.abs(rx) + math.abs(ry) + math.abs(rz) < 1e-4, "the gift's pivot is still turned")
	assert((gift:GetPivot().Position - base).Magnitude < 1e-3, "the gift's pivot is not its base")
	gift.Parent = pad
	loaded:Destroy()

	for _, label in pad:GetDescendants() do
		if label:IsA("TextLabel") then label.Text = "FREE REWARDS" end
	end
	local prompt: ProximityPrompt? = nil
	for _, found in pad:GetDescendants() do
		if found:IsA("ProximityPrompt") then prompt = found end
	end
	assert(prompt, "no ProximityPrompt on the pad")
	prompt.Name = "FreeRewards"
	prompt.HoldDuration = 0
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.ActionText = "Free Rewards"
	prompt.ObjectText = "SCAR + Gems"

	return `{pad:GetFullName()}: gift standing at {base}`
end

local built = { build(workspace.Lobby.Map.Extra) }
local source = game:GetService("ServerStorage"):FindFirstChild("AfkWorldSource")
if source then table.insert(built, build(source.Map.Extra)) end
return table.concat(built, "\n")
