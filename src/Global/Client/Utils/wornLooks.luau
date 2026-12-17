-- What a body wears or holds, drawn outside its model: each character's worn pieces, class marks and back gun in a
-- Folder under Workspace.WornLooks (EquipmentWearController, BackGunController), and a held Tool's model under
-- Workspace.HeldLooks (`Hold`), each still welded to the body or the Tool's Handle. Every part of a model holding a
-- Humanoid is drawn as one FastCluster, and a glow write on any of them rebuilds the whole avatar (VFX.md 76,
-- performance/17), so whatever glows lives out here. Anything that hides, fades or copies a body covers `Parts`;
-- anything that looks into a held Tool asks `ModelOf`, `ToolDescendants` or `CloneTool`.
local Workspace = game:GetService("Workspace")

local wornLooks = {}

local folders: { [Model]: Folder } = {}
local root: Folder? = nil
-- Each held Tool's model drawn out here, and the body holding it.
type THeld = { Model: Model, Character: Model }
local helds: { [Tool]: THeld } = {}
local heldRoot: Folder? = nil
-- Bodies whose held tools' models stay in their Tools while they grow (KeepToolsIn), with the tools owed a Hold.
local keptIn: { [Model]: { Tool } } = {}

-- The folder every character's own folder is kept in.
function wornLooks.Root(): Folder
	local found = root
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "WornLooks"
	made.Parent = Workspace
	root = made
	return made
end

-- Where held tools' models are drawn: apart from the worn pieces' folders, which a copy of a body clones whole.
local function heldFolder(): Folder
	local found = heldRoot
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "HeldLooks"
	made.Parent = Workspace
	heldRoot = made
	return made
end

-- `character`'s folder (`nil` takes it off the list).
function wornLooks.Set(character: Model, folder: Folder?)
	folders[character] = folder
end

-- `character`'s folder, or nil while nothing is drawn for it.
function wornLooks.Of(character: Model): Folder?
	return folders[character]
end

-- Every BasePart and Decal under `holder`, added to `list`.
local function addDrawn(holder: Instance, list: { Instance })
	for _, piece in holder:GetDescendants() do
		if piece:IsA("BasePart") or piece:IsA("Decal") then table.insert(list, piece) end
	end
end

-- Every BasePart and Decal drawn for `character` outside its body (worn and held), added to `into` (a new list when
-- nil).
function wornLooks.Parts(character: Model, into: { Instance }?): { Instance }
	local list = into or {}
	local folder = folders[character]
	if folder then addDrawn(folder, list) end
	for _, held in helds do
		if held.Character == character then addDrawn(held.Model, list) end
	end
	return list
end

-- `tool`'s model, in it or drawn out here.
function wornLooks.ModelOf(tool: Tool): Model?
	local held = helds[tool]
	if held then return held.Model end
	local model = tool:FindFirstChild("Model")
	return if model and model:IsA("Model") then model else nil
end

-- Everything in `tool`, its model's too wherever it is drawn: what `tool:GetDescendants()` was before it moved out.
function wornLooks.ToolDescendants(tool: Tool): { Instance }
	local list = tool:GetDescendants()
	local held = helds[tool]
	if not held then return list end
	local inModel = held.Model:GetDescendants()
	table.insert(list, held.Model)
	table.move(inModel, 1, #inModel, #list + 1, list)
	return list
end

-- Each part under `source` against its twin under `copy`, a clone of it (a clone keeps its children's order).
local function pairParts(source: Instance, copy: Instance, into: { [BasePart]: BasePart })
	local copyChildren = copy:GetChildren()
	for index, child in source:GetChildren() do
		local twin = copyChildren[index]
		if not twin or twin.Name ~= child.Name then continue end
		if child:IsA("BasePart") and twin:IsA("BasePart") then into[child] = twin end
		pairParts(child, twin, into)
	end
end

-- A copy of `tool` with a copy of its model in it, every Weld of the copy holding the copy's parts. The model is cloned
-- apart, never put back in the Tool for it: the PlayerModule shows anything added to a held Tool (its fade set to 0,
-- a frame later), which undid first person's hiding of the held gun.
function wornLooks.CloneTool(tool: Tool): Tool
	local copy = tool:Clone()
	local held = helds[tool]
	if not held then return copy end

	local model = held.Model:Clone()
	local twins: { [BasePart]: BasePart } = {}
	pairParts(held.Model, model, twins)
	for _, joint in copy:GetDescendants() do
		if not joint:IsA("JointInstance") and not joint:IsA("WeldConstraint") then continue end
		local part0, part1 = joint.Part0, joint.Part1
		if part0 and twins[part0] then joint.Part0 = twins[part0] end
		if part1 and twins[part1] then joint.Part1 = twins[part1] end
	end
	model.Parent = copy
	return copy
end

-- `tool`, held by `character` in the world, draws its model out here: true once it is out (false while the model has
-- not arrived).
function wornLooks.Hold(tool: Tool, character: Model): boolean
	if helds[tool] then return true end
	local model = tool:FindFirstChild("Model")
	if not model or not model:IsA("Model") then return false end
	local kept = keptIn[character]
	if kept then
		if not table.find(kept, tool) then table.insert(kept, tool) end
		return true
	end
	helds[tool] = { Model = model, Character = character }
	model.Parent = heldFolder()
	return true
end

-- `tool`'s model back in it (put away, or its holder out of the world); gone with it when the tool is gone.
function wornLooks.Release(tool: Tool)
	local held = helds[tool]
	if not held then return end
	helds[tool] = nil
	local model = held.Model
	if not pcall(function()
		model.Parent = tool
	end) then model:Destroy() end
end

-- Every tool `character` holds back in its Tool.
function wornLooks.ReleaseAll(character: Model)
	for tool, held in helds do
		if held.Character == character then wornLooks.Release(tool) end
	end
end

-- Every tool `character` holds back in its Tool, each one's parts' fades kept in `fades`: the tools released.
local function releaseInto(character: Model, fades: { [Instance]: number }): { Tool }
	local released: { Tool } = {}
	for tool, held in helds do
		if held.Character ~= character then continue end
		table.insert(released, tool)
		for _, piece in held.Model:GetDescendants() do
			if piece:IsA("BasePart") or piece:IsA("Decal") then
				fades[piece] = (piece :: any).LocalTransparencyModifier
			end
		end
	end
	for _, tool in released do
		wornLooks.Release(tool)
	end
	return released
end

-- The PlayerModule shows whatever is added to a held Tool a moment later, so each part's fade (first person's hiding)
-- is put back after it.
local function restoreFades(fades: { [Instance]: number })
	if next(fades) == nil then return end
	task.defer(function()
		for piece, fade in fades do
			if piece.Parent then (piece :: any).LocalTransparencyModifier = fade end
		end
	end)
end

-- Runs `run` with every tool `character` holds back in its Tool, then draws them out again: a body or a tool scaled
-- (Model:ScaleTo) grows a tool's model only inside it.
function wornLooks.WithToolsIn(character: Model, run: () -> ())
	local fades: { [Instance]: number } = {}
	local released = releaseInto(character, fades)

	run()

	for _, tool in released do
		if tool.Parent == character then wornLooks.Hold(tool, character) end
	end
	restoreFades(fades)
end

-- Keeps `character`'s held tools' models in their Tools while `isIn`, and draws them out again after: a body grown over
-- many frames (bodyScale) moves each model into a Humanoid's model and out once, where WithToolsIn at every step
-- moved it twice a step. A tool taken in hand meanwhile is drawn out as it ends.
function wornLooks.KeepToolsIn(character: Model, isIn: boolean)
	local kept = keptIn[character]
	if isIn then
		if kept then return end
		local fades: { [Instance]: number } = {}
		keptIn[character] = releaseInto(character, fades)
		restoreFades(fades)
		return
	end

	if not kept then return end
	keptIn[character] = nil
	for _, tool in kept do
		if tool.Parent == character then wornLooks.Hold(tool, character) end
	end
end

return wornLooks
