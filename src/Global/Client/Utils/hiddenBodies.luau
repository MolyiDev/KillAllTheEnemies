-- Bodies a scene keeps out of this client's view while a copy stands in for each (the aircraft's squad), with all that
-- is drawn on them. A body's worn pieces, held model, mount and effect boxes are welded to it, so they are all its
-- root's assembly, whichever folder they sit in: its parts are hidden by LocalTransparencyModifier, the emitters,
-- lights, beams and trails that run by themselves are switched off, and what effects feed it (fxBudget.Emit) is not
-- thrown. Its sounds are heard no more either (a held weapon's idle loop, a worn piece's twitch): each is moved onto a
-- silent SoundGroup, which the loops that write their own Volume every frame cannot undo, and back as it is shown. More
-- than one may hide a body at once (a scene, and the dragon its player is), each by a name of its own (`by`; the scenes'
-- alike): it is seen again once nobody does.
local SoundService = game:GetService("SoundService")
local wornLooks = require(script.Parent.wornLooks)

local hiddenBodies = {}

-- Who hides a body when they give no name.
local SCENE = "Scene"
-- A body asked for every frame has its assembly walked for new parts this often, and every frame for this long after
-- anything was added to it or to what is worn on it: a part is welded on a little after it is there.
local LOOK_SECONDS = 0.1
local FRESH_SECONDS = 0.25

type THidden = {
	Root: BasePart,
	By: { [string]: true },
	-- os.clock of the next look at its assembly, and until when it is looked at every frame.
	LookAt: number,
	FreshUntil: number,
	-- Every part of its assembly met so far, with each part's watch for effects put on it later.
	Parts: { [BasePart]: RBXScriptConnection },
	-- What was hidden (parts and decals), and the effects switched off with whether each was on.
	Faded: { [Instance]: true },
	Effects: { [Instance]: boolean },
	-- Each sound silenced and the group it was on (false: none), and the watches on its model and on what is worn on it.
	Groups: { [Sound]: SoundGroup | false },
	Watches: { RBXScriptConnection },
}

-- Read by fxBudget on every burst (next() of it), so it is the table itself.
hiddenBodies.Bodies = {} :: { [Model]: THidden }
local bodies = hiddenBodies.Bodies
local silent: SoundGroup? = nil

-- Whether `character` is hidden, by anybody but `but`.
function hiddenBodies.Is(character: Model, but: string?): boolean
	local body = bodies[character]
	if not body then return false end
	if not but then return true end
	for by in body.By do
		if by ~= but then return true end
	end
	return false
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

local function silentGroup(): SoundGroup
	local found = silent
	if found and found.Parent then return found end
	local made = Instance.new("SoundGroup")
	made.Name = "HiddenBodies"
	made.Volume = 0
	made.Parent = SoundService
	silent = made
	return made
end

-- A sound inside the character is met twice, by the model's watch and the assembly's.
local function silence(body: THidden, sound: Sound)
	if body.Groups[sound] ~= nil then return end
	body.Groups[sound] = sound.SoundGroup or false
	sound.SoundGroup = silentGroup()
end

-- Every sound in `character` now and as one is added (a Tool equipped while hidden is in the model before its Handle is
-- welded into the assembly), and whatever is added to it or to what it wears looked for in its assembly at once.
local function watch(body: THidden, character: Model)
	for _, instance in character:GetDescendants() do
		if instance:IsA("Sound") then silence(body, instance) end
	end

	table.insert(
		body.Watches,
		character.DescendantAdded:Connect(function(instance: Instance)
			body.FreshUntil = os.clock() + FRESH_SECONDS
			if instance:IsA("Sound") then silence(body, instance) end
		end)
	)
	local worn = wornLooks.Of(character)
	if not worn then return end
	table.insert(
		body.Watches,
		worn.DescendantAdded:Connect(function()
			body.FreshUntil = os.clock() + FRESH_SECONDS
		end)
	)
end

local function switchOff(body: THidden, instance: Instance)
	if instance:IsA("Sound") then
		silence(body, instance)
	elseif instance:IsA("BasePart") or instance:IsA("Decal") then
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

-- What was put back of `character`, hidden again (what writes a body's LocalTransparencyModifier, first person's
-- TransparencyController, does), and the parts welded to it since (a piece or a mount worn late) taken in. Nothing for
-- one that is not hidden.
function hiddenBodies.Keep(character: Model)
	local body = bodies[character]
	if not body then return end
	for instance in body.Faded do
		if (instance :: any).LocalTransparencyModifier ~= 1 then (instance :: any).LocalTransparencyModifier = 1 end
	end

	local now = os.clock()
	if now < body.LookAt and now >= body.FreshUntil then return end
	body.LookAt = now + LOOK_SECONDS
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

-- Hides `character` and all that is drawn on it, for `by`. Called again while it is hidden, it keeps it so (Keep).
function hiddenBodies.Hide(character: Model, by: string?)
	local body = bodies[character]
	if not body then
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then return end
		local made: THidden = {
			Root = root,
			By = {},
			LookAt = 0,
			FreshUntil = 0,
			Parts = {},
			Faded = {},
			Effects = {},
			Groups = {},
			Watches = {},
		}
		watch(made, character)
		bodies[character] = made
		body = made
	end

	body.By[by or SCENE] = true
	hiddenBodies.Keep(character)
end

-- `by` hides `character` no longer: with nobody else hiding it, it is seen again with its effects as they were.
function hiddenBodies.Show(character: Model, by: string?)
	local body = bodies[character]
	if not body then return end
	body.By[by or SCENE] = nil
	if next(body.By) ~= nil then return end
	bodies[character] = nil

	for _, connection in body.Parts do
		connection:Disconnect()
	end
	for _, connection in body.Watches do
		connection:Disconnect()
	end
	for instance in body.Faded do
		if instance.Parent then (instance :: any).LocalTransparencyModifier = 0 end
	end
	for effect, wasOn in body.Effects do
		if effect.Parent then (effect :: any).Enabled = wasOn end
	end
	for sound, group in body.Groups do
		if sound.Parent and sound.SoundGroup == silent then sound.SoundGroup = (group or nil) :: SoundGroup? end
	end
end

return hiddenBodies
