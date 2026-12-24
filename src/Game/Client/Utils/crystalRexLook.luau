-- What the Crystal T-Rex wears, by his model: his three pieces of armor (whole, cracked or a stump), how bright his
-- crystal shines, and his heart, a loose part that rides his Chest bone and beats. BossController/Crystal drives it in
-- the fight, a story scene while it plays on his own body (Client/Utils/storyScene): one of them at a time.
-- Every write on his body rebuilds its cluster (performance/17), so each is made once, when it changes.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)

local crystalRexLook = {}

-- A piece's three meshes, by BossesCore's ARMOR_WHOLE, _CRACKED and _STUMP.
local LOOKS = table.freeze({
	[BossesCore.ARMOR_WHOLE] = "",
	[BossesCore.ARMOR_CRACKED] = "Cracked",
	[BossesCore.ARMOR_STUMP] = "Stump",
})
-- Where his heart beats about, in his Chest bone's frame at the size he is played; both hearts' pivots are that point.
local HEART_AT = CFrame.new(-0.525, -1.891, 2.519)
-- A beat's size is one of the copies standing by, this far apart: a MeshPart's Size write rebuilds the scene
-- (performance/07), a move does not.
local HEART_STEP = 0.025
local HEART_LEAST, HEART_MOST = 0.9, 1.15
-- Glows are rounded to these.
local GLOW_STEP = 0.1
local SHINE_STEP = 0.1
local PARK = CFrame.new(0, -400, 0)

type THeart = {
	-- Each size's copy, by how many HEART_STEPs over 1 it is.
	Copies: { [number]: MeshPart },
	Dark: MeshPart?,
	Shown: MeshPart?,
	-- What each copy's light was last written to, and what it is at rest, as its model has it.
	Glows: { [MeshPart]: number },
	Rest: number?,
	IsDark: boolean,
	Chest: Bone?,
}
type TWorn = { State: number, Shine: number, Strengths: { [SurfaceAppearance]: number }? }

local hearts: { [Model]: THeart } = {}
local worn: { [Model]: TWorn } = setmetatable({}, { __mode = "k" }) :: any
local folder: Folder? = nil
local isWarm = false

-- The loose models of his (heart, crystals, pieces of armor), nil while they are not in the place.
function crystalRexLook.Models(): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	return if models then models:FindFirstChild("TRexStory") else nil
end

-- Where his loose parts live: outside his model, whose cluster a moving glow would rebuild.
function crystalRexLook.Folder(): Folder
	local found = folder
	if found then return found end
	local made = Instance.new("Folder")
	made.Name = "CrystalRex"
	made.Parent = Workspace
	folder = made
	return made
end

-- Fetches what he changes into, once: a mesh first shown at the blow that cracks it is still coming down.
function crystalRexLook.Warm(model: Model)
	if isWarm then return end
	isWarm = true
	local assets: { Instance } = { model }
	local models = crystalRexLook.Models()
	if models then
		for _, name in { "Heart", "HeartDark", "Spear", "Row1", "Shards" } do
			local found = models:FindFirstChild(name)
			if found then table.insert(assets, found) end
		end
	end
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, assets)
end

local function wornOf(model: Model): TWorn
	local entry = worn[model]
	if not entry then
		entry = { State = -1, Shine = 1, Strengths = nil }
		worn[model] = entry
	end
	return entry
end

-- ============================== Armor ==============================

-- Dresses him by `state` (EnemiesService.SetState's number): one look of each piece seen, the others not. True when it
-- changed anything.
function crystalRexLook.SetArmor(model: Model, state: number): boolean
	local entry = wornOf(model)
	local armor = state % BossesCore.HEART_OPEN
	if entry.State == armor then return false end
	entry.State = armor

	for piece, name in BossesCore.ARMOR do
		local look = BossesCore.ArmorOf(armor, piece)
		for number, suffix in LOOKS do
			local part = model:FindFirstChild(`Armor{name}{suffix}`)
			if not part or not part:IsA("BasePart") then continue end
			local transparency = if number == look then 0 else 1
			if part.Transparency ~= transparency then part.Transparency = transparency end
		end
	end

	return true
end

-- How bright all his crystal is, 1 as his model has it. Rounded: a write for every mesh of him.
function crystalRexLook.SetShine(model: Model, share: number)
	local entry = wornOf(model)
	local shine = math.round(share / SHINE_STEP) * SHINE_STEP
	if entry.Shine == shine then return end
	entry.Shine = shine

	local strengths = entry.Strengths
	if not strengths then
		strengths = {}
		for _, child in model:GetDescendants() do
			if child:IsA("SurfaceAppearance") then strengths[child] = child.EmissiveStrength end
		end
		entry.Strengths = strengths
	end
	for surface, strength in strengths do
		surface.EmissiveStrength = strength * shine
	end
end

-- ============================== Heart ==============================

local function newHeartPart(name: string, size: number): MeshPart?
	local models = crystalRexLook.Models()
	local template = if models then models:FindFirstChild(name) else nil
	if not template or not template:IsA("MeshPart") then return nil end
	local part = template:Clone()
	if size ~= 1 then
		local pivot = part.PivotOffset
		part.Size *= size
		part.PivotOffset = pivot.Rotation + pivot.Position * size
	end
	part.Anchored = true
	part.CastShadow = false
	part:PivotTo(PARK)
	part.Parent = crystalRexLook.Folder()
	return part
end

-- His heart put away: his rig is gone, or somebody else's body stands in for him.
function crystalRexLook.HideHeart(model: Model)
	local heart = hearts[model]
	if not heart then return end
	hearts[model] = nil
	for _, part in heart.Copies do
		part:Destroy()
	end
	if heart.Dark then heart.Dark:Destroy() end
end

local function heartOf(model: Model): THeart
	local heart = hearts[model]
	if heart then return heart end
	-- One whose rig was destroyed has nobody left to put it away.
	for other in hearts do
		if not other.Parent then crystalRexLook.HideHeart(other) end
	end
	local made: THeart = { Copies = {}, Dark = nil, Shown = nil, Glows = {}, Rest = nil, IsDark = false, Chest = nil }
	hearts[model] = made
	return made
end

local function chestOf(model: Model, heart: THeart): Bone?
	local chest = heart.Chest
	if chest and chest.Parent then return chest end
	local found = model:FindFirstChild("Chest", true)
	if not found or not found:IsA("Bone") then return nil end
	heart.Chest = found
	return found
end

-- The part his heart is at `size`: the copy of the nearest step, made the first time it is asked for.
local function partOf(heart: THeart, size: number): MeshPart?
	if heart.IsDark then
		local dark = heart.Dark or newHeartPart("HeartDark", 1)
		heart.Dark = dark
		return dark
	end
	local step = math.round((math.clamp(size, HEART_LEAST, HEART_MOST) - 1) / HEART_STEP)
	local found = heart.Copies[step]
	if found then return found end
	local made = newHeartPart("Heart", 1 + step * HEART_STEP)
	if made then heart.Copies[step] = made end
	return made
end

-- His heart where his chest is now, at `size` and `glow` (each 1 at rest): called once a frame, after his bones are
-- posed. Answers where it is, nil with no body to be in.
function crystalRexLook.SetHeart(model: Model, size: number, glow: number): Vector3?
	local heart = heartOf(model)
	local chest = chestOf(model, heart)
	if not chest then return nil end
	local at = chest.TransformedWorldCFrame * HEART_AT
	local part = partOf(heart, size)
	if not part then return at.Position end

	local shown = heart.Shown
	if shown and shown ~= part then shown:PivotTo(PARK) end
	heart.Shown = part
	part:PivotTo(at)

	local lit = math.round(glow / GLOW_STEP) * GLOW_STEP
	if heart.IsDark or heart.Glows[part] == lit then return at.Position end
	heart.Glows[part] = lit
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	if not surface then return at.Position end
	local rest = heart.Rest or surface.EmissiveStrength
	heart.Rest = rest
	surface.EmissiveStrength = rest * lit
	return at.Position
end

-- Gone out for good, or alight again.
function crystalRexLook.SetHeartDark(model: Model, isDark: boolean)
	heartOf(model).IsDark = isDark
end

return crystalRexLook
