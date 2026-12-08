-- Bodies a scene keeps out of this client's view while a copy stands in for each (the aircraft's squad), with all that
-- is drawn on them. A body's worn pieces, held model, mount and effect boxes are welded to it, so they are all its
-- root's assembly, whichever folder they sit in: its parts are hidden by LocalTransparencyModifier, the emitters,
-- lights, beams and trails that run by themselves are switched off, and what effects feed it (fxBudget.Emit) is not
-- thrown.
local hiddenBodies = {}

type THidden = {
	Root: BasePart,
	-- Every part of its assembly met so far, with each part's watch for effects put on it later.
	Parts: { [BasePart]: RBXScriptConnection },
	-- What was hidden (parts and decals), and the effects switched off with whether each was on.
	Faded: { [Instance]: true },
	Effects: { [Instance]: boolean },
}

-- Read by fxBudget on every burst (next() of it), so it is the table itself.
hiddenBodies.Bodies = {} :: { [Model]: THidden }
local bodies = hiddenBodies.Bodies

-- Whether `character` is hidden.
function hiddenBodies.Is(character: Model): boolean
	return bodies[character] ~= nil
end

-- Whether `emitter` rides a hidden body: a part of its assembly as Hide last met it (a frame ago at most).
function hiddenBodies.Covers(emitter: Instance): boolean
	local host = emitter.Parent
	if host and host:IsA("Attachment") then host = host.Parent end
	if not host then return false end
	for _, body in bodies do
		if body.Parts[host :: any] then return true end
	end
	return false
end

local function switchOff(body: THidden, instance: Instance)
	if instance:IsA("BasePart") or instance:IsA("Decal") then
		(instance :: any).LocalTransparencyModifier = 1
		body.Faded[instance] = true
	elseif
		instance:IsA("ParticleEmitter")
		or instance:IsA("Light")
		or instance:IsA("Beam")
		or instance:IsA("Trail")
	then
		local effect = instance :: any
		if body.Effects[instance] == nil then body.Effects[instance] = effect.Enabled end
		effect.Enabled = false
	end
end

-- Hides `character` and all that is drawn on it. Called again while it is hidden, it hides again (what writes a
-- body's LocalTransparencyModifier, first person's TransparencyController, may put it back) and takes in the parts
-- welded to it since (a piece or a mount worn late).
function hiddenBodies.Hide(character: Model)
	local body = bodies[character]
	if not body then
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then return end
		body = { Root = root, Parts = {}, Faded = {}, Effects = {} }
		bodies[character] = body
	end

	for instance in body.Faded do
		(instance :: any).LocalTransparencyModifier = 1
	end
	for _, part in body.Root:GetConnectedParts(true) do
		if body.Parts[part] then continue end
		switchOff(body, part)
		for _, instance in part:GetDescendants() do
			switchOff(body, instance)
		end
		body.Parts[part] = part.DescendantAdded:Connect(function(instance: Instance)
			switchOff(body, instance)
		end)
	end
end

-- Shows `character` again with its effects as they were.
function hiddenBodies.Show(character: Model)
	local body = bodies[character]
	if not body then return end
	bodies[character] = nil

	for _, watch in body.Parts do
		watch:Disconnect()
	end
	for instance in body.Faded do
		if instance.Parent then (instance :: any).LocalTransparencyModifier = 0 end
	end
	for effect, wasOn in body.Effects do
		if effect.Parent then (effect :: any).Enabled = wasOn end
	end
end

return hiddenBodies
