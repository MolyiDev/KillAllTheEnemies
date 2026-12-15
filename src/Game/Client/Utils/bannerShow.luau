-- The Banner Bearer's standard (BannerCore) on every bearer this client holds: the one MeshPart placed on its bearer's
-- Torso bone each frame, outside the rig (a plain part: no hit flash, no Highlight slot, no skinned cluster to
-- rebuild), so it sways, sinks and climbs out with the body. When its bearer is killed it topples on its own, its pole
-- clattering on the floor, and fades a while later.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local BannerCore = require(ReplicatedStorage.Shared.Core.BannerCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local bannerShow = {}

local Tune = table.freeze({
	-- A toppled standard: pushed PUSH studs a second away from its killer and tipped TIP radians a second, it clatters
	-- CLATTER_AFTER seconds on, fades from LIE seconds over FADE and is gone.
	PUSH = 7,
	TIP = 2.5,
	CLATTER_AFTER = 0.6,
	LIE = 3.5,
	FADE = 0.8,
})
-- Where a standard waits with no body to ride (its rig not taken yet): far under the map, as parked rigs are.
local HIDDEN = CFrame.new(0, -5000, 0)

type TStandard = { Part: BasePart, Look: string, Mount: CFrame?, Torso: Bone?, Drawn: CFrame? }
type TFallen = { Part: BasePart, At: number, HasClattered: boolean }

local standards: { [number]: TStandard } = {}
local fallen: { TFallen } = {}
local folder: Folder? = nil

local function folderOf(): Folder
	if folder and folder.Parent then return folder end
	local made = Instance.new("Folder")
	made.Name = "BannerStandards"
	made.Parent = Workspace
	folder = made

	return made
end

-- A body `instanceId` of `enemyData` shown with `form` (Enemies.Added's): a bearer's standard, waiting for its rig.
function bannerShow.Add(instanceId: number, enemyData: any, form: number)
	if form ~= BannerCore.FORM or standards[instanceId] then return end
	local look = BannerCore.LookOf(enemyData, instanceId)
	if not BannerCore.MOUNTS[look] then return end
	local enemies = ReplicatedStorage:FindFirstChild("Models")
	local template = enemies and enemies:FindFirstChild("Enemies")
	template = template and template:FindFirstChild(BannerCore.MODEL)
	if not template or not template:IsA("BasePart") then return end
	local part = template:Clone()
	part.CFrame = HIDDEN
	part.Parent = folderOf()
	standards[instanceId] = { Part = part, Look = look }
end

-- A bearer gone: its standard with it, or, `killedFrom` a killer's place (nil for a body gone with no death), toppled
-- away from them where it stood.
function bannerShow.Remove(instanceId: number, killedFrom: Vector3?, now: number)
	local standard = standards[instanceId]
	if not standard then return end
	standards[instanceId] = nil
	local part = standard.Part
	local drawn = standard.Drawn
	if not killedFrom or not drawn or drawn == HIDDEN then
		part:Destroy()
		return
	end

	local away = drawn.Position - killedFrom
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 0.01 then away.Unit else drawn.LookVector
	part.Anchored = false
	part.CanCollide = true
	part.AssemblyLinearVelocity = away * Tune.PUSH + Vector3.yAxis * 2
	part.AssemblyAngularVelocity = away:Cross(Vector3.yAxis) * -Tune.TIP
	table.insert(fallen, { Part = part, At = now, HasClattered = false })
end

-- Every standard on its bearer's Torso this frame (`modelOf` a bearer's rig, nil while it has none), and every
-- toppled one on its way out, at `now` on the enemy clock.
function bannerShow.Step(now: number, modelOf: (number) -> Model?)
	for instanceId, standard in standards do
		local model = modelOf(instanceId)
		local torso = standard.Torso
		if model and (not torso or not torso:IsDescendantOf(model)) then
			local found = model:FindFirstChild("Torso", true)
			torso = if found and found:IsA("Bone") then found else nil
			standard.Torso = torso
			standard.Mount = if torso then BannerCore.FromTorso(standard.Look, torso.Position) else nil
		end
		local mount = standard.Mount
		local drawn = if model and torso and mount then torso.TransformedWorldCFrame * mount else HIDDEN
		if drawn == standard.Drawn then continue end
		standard.Drawn = drawn
		standard.Part.CFrame = drawn
	end

	for index = #fallen, 1, -1 do
		local down = fallen[index]
		local age = now - down.At
		if not down.HasClattered and age >= Tune.CLATTER_AFTER then
			down.HasClattered = true
			SoundsCore.PlayWorldRandom("Abilities", "BroomClatter", down.Part.Position)
		end
		if age < Tune.LIE then continue end
		if age < Tune.LIE + Tune.FADE then
			down.Part.Transparency = (age - Tune.LIE) / Tune.FADE
			continue
		end
		down.Part:Destroy()
		fallen[index] = fallen[#fallen]
		fallen[#fallen] = nil
	end
end

-- Every standard gone at once (the run cleared).
function bannerShow.Clear()
	for _, standard in standards do
		standard.Part:Destroy()
	end
	table.clear(standards)
	for _, down in fallen do
		down.Part:Destroy()
	end
	table.clear(fallen)
end

return table.freeze(bannerShow)
