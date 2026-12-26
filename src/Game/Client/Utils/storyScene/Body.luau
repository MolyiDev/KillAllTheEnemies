-- A body of a story scene, for as long as it is in it: one clip on the match's own body (an entrance) or on the scene's
-- rigs (Models.<Story>: its meshes in pieces, seen and changed by the scene's clock), and the T-Rex's heart, which beats
-- by its size and so is a loose part on his chest. A write on a skinned mesh rebuilds its cluster (performance/17): a glow
-- is written in steps, a few times a second. The Spider Queen's web and shell are bodies too; her entrances play on rigs
-- of their own, the match's body waiting under the map until it is handed back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local isPosed = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.isPosed)
local EnemiesController = require(script.Parent.Parent.Parent.Controllers.EnemiesController)
local crystalRexLook = require(script.Parent.Parent.crystalRexLook)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Body = {}

-- Where his heart beats about, in his Chest bone's frame (crystalRexLook's).
local HEART_AT = CFrame.new(-0.525, -1.891, 2.519)
local PARK = Piece.PARK
-- Where the match's body waits while a scene shows her on a rig of its own.
local UNDER = CFrame.new(0, -400, 0)

local Tune = table.freeze({
	-- His clip is put back on the scene's clock when it is this far off it.
	DRIFT = 0.05,
	-- His glow is rounded to this, and written at most this often.
	SHINE_STEP = 0.1,
	SHINE_EVERY = 0.08,
	-- Below High in bigger steps, seldom: each write builds his whole body again (4.5 ms on a PC, many times that on a
	-- phone), and his entrance has eighty of them.
	FEW_SHINE_STEP = 0.4,
	FEW_SHINE_EVERY = 0.4,
	-- The sizes of a scene's heart, a copy each: a Size write rebuilds what it is drawn with.
	HEART_STEP = 0.05,
	-- A small mesh of its own (an eye, an egg) costs little to write; its paint's tone nothing.
	SMALL_SHINE_STEP = 0.05,
	SMALL_SHINE_EVERY = 0.03,
	TONE_STEP = 0.02,
	-- Below High the green runs through him in one of so many of the pictures.
	FEWER_PICTURES = 2,
	-- One of the Queen's that stays longer than this is never left out.
	LONG_LOOK = 0.5,
	-- The server's word on where he stands is waited for this many frames under the last black.
	SETTLE_FRAMES = 4,
	-- One that comes in part way is held unseen in its clip's first pose from this long before (isPosed): the red Queen
	-- stood on the floor in her rest pose for the frame her clip was started in.
	POSE_LEAD = 0.5,
	-- And shown this long after it was to come in, whatever its bones say (a clip that never loads).
	POSE_WAIT = 0.2,
})

type TLooks = { { At: number, Look: boolean | string } }
type TMesh = {
	Part: MeshPart,
	Own: SurfaceAppearance?,
	Pictures: { [string]: SurfaceAppearance },
	Looks: TLooks,
	Look: boolean | string,
	Next: number,
	-- Its own glow and tone, as last written.
	Shine: Track.TTrack?,
	Tone: Track.TTrack?,
	Shone: number,
	ShoneAt: number,
	Toned: number,
	IsSmall: boolean,
}
type TRig = { Model: Model, Track: AnimationTrack?, Head: Bone?, Chest: Bone?, Meshes: { TMesh } }
type THeart = {
	Looks: TLooks,
	DarkLooks: TLooks,
	-- By picture, or by size step.
	Copies: { [string]: MeshPart },
	Shown: MeshPart?,
	Glows: { [MeshPart]: number },
	Rest: { [MeshPart]: number },
}
export type TBody = {
	Data: Types.TBody,
	-- The folder its rigs and clips are under.
	Story: string,
	-- The scene's second its clip begins at.
	At: number,
	Rigs: { TRig },
	Boss: Model?,
	InstanceId: number?,
	Stage: CFrame,
	Heart: THeart?,
	HeartTrack: Track.TTrack?,
	ShineTrack: Track.TTrack?,
	Shine: number,
	ShineAt: number,
	ShineStep: number,
	ShineEvery: number,
	-- Each surface's own glow, at a shine of 1.
	Strengths: { [SurfaceAppearance]: number },
	Holder: Folder,
	IsOn: boolean,
	-- Whether its clip is on its bones: none of it is seen before.
	IsPosed: boolean,
}

local function find(path: { string }): Instance?
	local at: Instance? = ReplicatedStorage
	for _, name in path do
		at = if at then at:FindFirstChild(name) else nil
	end
	return at
end

-- Whether this mesh is a small one of its own: her eyes, her eggs and what is left of them.
local function isSmall(name: string): boolean
	return string.find(name, "^Eye") ~= nil or string.find(name, "^Egg%d") ~= nil or string.find(name, "^Cup") ~= nil
end

-- A scene's clip by its name, nil (and said) while it is not in the place.
function Body.ClipOf(story: string, name: string): Animation?
	local clip = find({ "Animations", "Enemies", story, name })
	if clip and clip:IsA("Animation") then return clip end
	warn(`[storyScene] no clip ReplicatedStorage.Animations.Enemies.{story}.{name}`)
	return nil
end

-- The clip loaded on `model`'s animator, ready to be played from any second.
local function trackOn(model: Model, story: string, name: string): AnimationTrack?
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	local clip = Body.ClipOf(story, name)
	if not animator or not clip then return nil end
	local track = (animator :: Animator):LoadAnimation(clip)
	track.Looped = false
	track.Priority = Enum.AnimationPriority.Action4
	return track
end

local function boneOf(model: Model, name: string): Bone?
	local bone = model:FindFirstChild(name, true)
	return if bone and bone:IsA("Bone") then bone else nil
end

-- The pictures `mesh` goes through (the green running through him, her light going out of her): the ones its looks ask
-- for, below High only every other.
local function picturesOf(mesh: TMesh, story: string, isFew: boolean, holder: Folder)
	local floods = find({ "Models", story, "Floods", mesh.Part.Name })
	local kept, seen = {}, 0
	for i, entry in mesh.Looks do
		if type(entry.Look) == "string" then
			seen += 1
			-- The first is the violet he is; past it each is a step of the way.
			local after = mesh.Looks[i + 1]
			local isLong = story ~= Types.HIS and (not after or after.At - entry.At > Tune.LONG_LOOK)
			if isFew and seen > 1 and seen % Tune.FEWER_PICTURES == 0 and not isLong then continue end
			local source = if floods then floods:FindFirstChild(entry.Look) else nil
			if mesh.Pictures[entry.Look] then
				table.insert(kept, entry)
				continue
			end
			if source and source:IsA("SurfaceAppearance") then
				local picture = source:Clone()
				picture.Parent = holder
				mesh.Pictures[entry.Look] = picture
			end
		end
		table.insert(kept, entry)
	end
	mesh.Looks = kept
end

local function newRig(
	name: string,
	story: string,
	data: Types.TBody,
	holder: Folder,
	isFew: boolean,
	pace: () -> ()
): TRig?
	local source = find({ "Models", story, name })
	if not source or not source:IsA("Model") then
		warn(`[storyScene] no rig ReplicatedStorage.Models.{story}.{name}`)
		return nil
	end
	local model = source:Clone()
	local rig: TRig = { Model = model, Track = nil, Head = nil, Chest = nil, Meshes = {} }
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		-- Seen from its first look on; one with none in this scene never.
		part.Transparency = 1
		local looks = if data.Shown then data.Shown[part.Name] else nil
		if not looks or not part:IsA("MeshPart") then
			-- Hers are twenty and more, and a skinned mesh is moved whether it is seen or not.
			if story ~= Types.HIS and part:IsA("MeshPart") then part:Destroy() end
			continue
		end
		local mesh: TMesh = {
			Part = part,
			Own = part:FindFirstChildOfClass("SurfaceAppearance"),
			Pictures = {},
			Looks = looks,
			Look = false,
			Next = 1,
			Shine = if data.Shines and data.Shines[part.Name] then Track.Read(data.Shines[part.Name]) else nil,
			Tone = if data.Tones and data.Tones[part.Name] then Track.Read(data.Tones[part.Name]) else nil,
			Shone = -1,
			ShoneAt = -math.huge,
			Toned = -1,
			IsSmall = isSmall(part.Name),
		}
		picturesOf(mesh, story, isFew, holder)
		table.insert(rig.Meshes, mesh)
	end
	pace()

	model:PivotTo(PARK)
	model.Parent = holder
	rig.Head = boneOf(model, "Head")
	rig.Chest = boneOf(model, "Chest")
	rig.Track = trackOn(model, story, data.Clip)
	pace()
	return rig
end

-- The scene's heart: a copy of it for each size it beats through, one for each picture of the green's.
local function newHeart(data: Types.TBody, track: Track.TTrack, holder: Folder, pace: () -> ()): THeart?
	local shown = data.Shown
	local looks = if shown then shown.Heart else nil
	local source = find({ "Models", Types.HIS, "Heart" })
	if not looks or not source or not source:IsA("MeshPart") then return nil end
	local heart: THeart = {
		Looks = looks,
		DarkLooks = if shown and shown.HeartDark then shown.HeartDark else {},
		Copies = {},
		Shown = nil,
		Glows = {},
		Rest = {},
	}
	local function add(key: string, from: MeshPart, size: number, picture: Instance?)
		if heart.Copies[key] then return end
		local part = from:Clone()
		if picture then
			local own = part:FindFirstChildOfClass("SurfaceAppearance")
			if own then own:Destroy() end
			picture:Clone().Parent = part
		end
		local pivot = part.PivotOffset
		part.Size *= size
		part.PivotOffset = pivot.Rotation + pivot.Position * size
		part.Anchored, part.CanCollide, part.CanQuery = true, false, false
		part:PivotTo(PARK)
		part.Parent = holder
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		heart.Copies[key] = part
		heart.Rest[part] = if surface then surface.EmissiveStrength else 0
		pace()
	end

	local low, high = math.huge, 1
	for i = 1, track.N do
		local step = math.round(track.Values[(i - 1) * track.C + 1] / Tune.HEART_STEP)
		low, high = math.min(low, math.max(step, 1)), math.max(high, step)
	end
	for step = low, high do
		add(tostring(step), source, step * Tune.HEART_STEP)
	end
	local floods = find({ "Models", Types.HIS, "Floods", "Heart" })
	for _, entry in looks do
		local look = entry.Look
		if type(look) ~= "string" then continue end
		add(look, source, 1, if floods then floods:FindFirstChild(look) else nil)
	end
	local dark = find({ "Models", Types.HIS, "HeartDark" })
	if dark and dark:IsA("MeshPart") and #heart.DarkLooks > 0 then add("Dark", dark, 1) end
	return heart
end

-- Built ahead of its scene, on nobody's stage yet; `pace` lets a frame go by between two pieces of the work.
function Body.New(data: Types.TBody, story: string, holder: Folder, isFew: boolean, pace: () -> ()): TBody
	local body: TBody = {
		Data = data,
		Story = story,
		At = data.At or 0,
		Rigs = {},
		Boss = nil,
		InstanceId = nil,
		Stage = CFrame.identity,
		Heart = nil,
		HeartTrack = if data.Heart then Track.Read(data.Heart) else nil,
		ShineTrack = if data.Shine then Track.Read(data.Shine) else nil,
		Shine = 1,
		ShineAt = -math.huge,
		ShineStep = if isFew then Tune.FEW_SHINE_STEP else Tune.SHINE_STEP,
		ShineEvery = if isFew then Tune.FEW_SHINE_EVERY else Tune.SHINE_EVERY,
		Strengths = {},
		Holder = holder,
		IsOn = false,
		IsPosed = (data.At or 0) <= 0,
	}
	for _, name in data.Rigs do
		local rig = if name == "Boss" then nil else newRig(name, story, data, holder, isFew, pace)
		if rig then table.insert(body.Rigs, rig) end
	end
	local heartTrack = body.HeartTrack
	if heartTrack and data.Rigs[1] ~= "Boss" then body.Heart = newHeart(data, heartTrack, holder, pace) end

	for _, rig in body.Rigs do
		for _, mesh in rig.Meshes do
			if mesh.Own then body.Strengths[mesh.Own] = mesh.Own.EmissiveStrength end
			for _, picture in mesh.Pictures do
				body.Strengths[picture] = picture.EmissiveStrength
			end
		end
	end
	return body
end

local function playFrom(rig: TRig, t: number)
	local track = rig.Track
	if not track then return end
	track:Play(0, 1, 1)
	track.TimePosition = t
end

-- On its stage from now, at the scene's second `t`. `boss` and `instanceId`: the match's own body, for a scene of his.
function Body.Begin(body: TBody, stage: CFrame, t: number, boss: Model?, instanceId: number?)
	body.IsOn = true
	body.Stage = stage
	local at = stage * body.Data.Root
	for _, rig in body.Rigs do
		local root = boneOf(rig.Model, "Root")
		-- His rig stands on its Root at rest: the floor under his feet, +Z the way he faces.
		local foot = if root then rig.Model:GetPivot():ToObjectSpace(root.WorldCFrame) else CFrame.identity
		rig.Model:PivotTo(at * foot:Inverse())
	end
	if body.Data.Rigs[1] == "Boss" and boss then
		body.Boss, body.InstanceId = boss, instanceId
		table.insert(body.Rigs, {
			Model = boss,
			Track = trackOn(boss, body.Story, body.Data.Clip),
			Head = boneOf(boss, "Head"),
			Chest = boneOf(boss, "Chest"),
			Meshes = {},
		})
		local function drive(): CFrame?
			return at
		end
		if instanceId then EnemiesController.Drive(instanceId, drive) end
	elseif boss and instanceId then
		body.Boss, body.InstanceId = boss, instanceId
		local under = stage * UNDER
		EnemiesController.Drive(instanceId, function()
			return under
		end)
	end
	if t < body.At then return end
	for _, rig in body.Rigs do
		playFrom(rig, t - body.At)
	end
end

local function lookAt(looks: TLooks, t: number): boolean | string
	local look: boolean | string = false
	for _, entry in looks do
		if t < entry.At then break end
		look = entry.Look
	end
	return look
end

-- What `mesh` wears in `look`: that picture, or its own paint.
local function surfaceOf(mesh: TMesh, look: boolean | string): SurfaceAppearance?
	return if type(look) == "string" then mesh.Pictures[look] or mesh.Own else mesh.Own
end

-- `mesh` as it looks at `t`. Whether that changed.
local function stepMesh(mesh: TMesh, t: number, isGone: boolean): boolean
	local look = mesh.Look
	while true do
		local entry = mesh.Looks[mesh.Next]
		if not entry or t < entry.At then break end
		look = entry.Look
		mesh.Next += 1
	end
	if isGone then look = false end
	if look == mesh.Look then return false end

	local wasSeen = mesh.Look ~= false
	mesh.Look = look
	if look == false then
		mesh.Part.Transparency = 1
		return true
	end
	local own = mesh.Own
	local picture = surfaceOf(mesh, look)
	for _, other in mesh.Pictures do
		if other ~= picture and other.Parent == mesh.Part then other.Parent = nil end
	end
	if own and own ~= picture and own.Parent == mesh.Part then own.Parent = nil end
	if picture and picture.Parent ~= mesh.Part then picture.Parent = mesh.Part end
	-- Another surface: what was written on the last is not on it.
	mesh.Shone, mesh.ShoneAt, mesh.Toned = -1, -math.huge, -1
	if not wasSeen then mesh.Part.Transparency = 0 end
	return true
end

local function stepHeart(body: TBody, heart: THeart, track: Track.TTrack, t: number, isGone: boolean)
	local look = if isGone then false else lookAt(heart.Looks, t)
	local isDark = not isGone and lookAt(heart.DarkLooks, t) ~= false
	local part: MeshPart? = nil
	if isDark then
		part = heart.Copies.Dark
	elseif type(look) == "string" then
		part = heart.Copies[look]
	elseif look then
		part = heart.Copies[tostring(math.max(math.round(Track.At(track, t, 1) / Tune.HEART_STEP), 1))]
	end
	local was = heart.Shown
	if was and was ~= part then was:PivotTo(PARK) end
	heart.Shown = part
	local rig = body.Rigs[#body.Rigs]
	local chest = if rig then rig.Chest else nil
	if not part or not chest then return end

	part:PivotTo(chest.TransformedWorldCFrame * HEART_AT)
	local glow = math.round(Track.At(track, t, 2) / Tune.SHINE_STEP) * Tune.SHINE_STEP
	if isDark or heart.Glows[part] == glow then return end
	heart.Glows[part] = glow
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	if surface then surface.EmissiveStrength = heart.Rest[part] * glow end
end

-- Each mesh of `rig` in the glow and the tone it has of its own at `t`.
local function stepOwn(body: TBody, rig: TRig, t: number)
	for _, mesh in rig.Meshes do
		if mesh.Look == false or not mesh.Shine and not mesh.Tone then continue end
		local surface = surfaceOf(mesh, mesh.Look)
		if not surface then continue end
		local shine, tone = mesh.Shine, mesh.Tone
		if shine then
			local step = if mesh.IsSmall then Tune.SMALL_SHINE_STEP else body.ShineStep
			local every = if mesh.IsSmall then Tune.SMALL_SHINE_EVERY else body.ShineEvery
			local value = Track.At(shine, t)
			-- Out is out: never a step's worth of it left.
			value = if value < 0.01 then 0 else math.max(math.round(value / step), 1) * step
			if value ~= mesh.Shone and t - mesh.ShoneAt >= every then
				mesh.Shone, mesh.ShoneAt = value, t
				surface.EmissiveStrength = value
			end
		end
		if tone then
			local value = math.round(Track.At(tone, t) / Tune.TONE_STEP) * Tune.TONE_STEP
			if value ~= mesh.Toned then
				mesh.Toned = value
				surface.Color = Color3.new(value, value, value)
			end
		end
	end
end

local function stepShine(body: TBody, track: Track.TTrack, t: number, hasChanged: boolean)
	local shine = math.round(Track.At(track, t) / body.ShineStep) * body.ShineStep
	if not hasChanged and (shine == body.Shine or t - body.ShineAt < body.ShineEvery) then return end
	body.Shine, body.ShineAt = shine, t
	local boss = body.Boss
	if boss then
		crystalRexLook.SetShine(boss, shine)
		return
	end
	for _, rig in body.Rigs do
		for _, mesh in rig.Meshes do
			if mesh.Look == false then continue end
			local surface = surfaceOf(mesh, mesh.Look)
			if surface then surface.EmissiveStrength = body.Strengths[surface] * shine end
		end
	end
end

-- Whether every rig of it that has a clip was posed by it in the last frame.
local function isOnBones(body: TBody): boolean
	for _, rig in body.Rigs do
		if rig.Track and not isPosed(rig.Model) then return false end
	end
	return true
end

-- A body that comes in part way, before it does: its clip held at its first pose, nothing of it seen.
local function stepAhead(body: TBody, t: number)
	if t < body.At - Tune.POSE_LEAD then return end
	for _, rig in body.Rigs do
		local track = rig.Track
		if not track or track.IsPlaying then continue end
		playFrom(rig, 0)
		track:AdjustSpeed(0)
	end
end

-- A frame of him at the scene's second `t`.
function Body.Step(body: TBody, t: number)
	if not body.IsOn then return end
	if t < body.At then
		stepAhead(body, t)
		return
	end
	local till = body.Data.Till
	local isGone = till ~= nil and t >= till
	local hasChanged = false
	local own = t - body.At
	if not body.IsPosed then body.IsPosed = own >= Tune.POSE_WAIT or isOnBones(body) end
	for _, rig in body.Rigs do
		local track = rig.Track
		if track and body.At > 0 and not track.IsPlaying and not isGone then playFrom(rig, own) end
		-- Out of the picture for good: nothing of it is moved any more.
		if track and isGone and body.Story ~= Types.HIS and track.IsPlaying then track:Stop(0) end
		if track and track.Length > 0 then
			-- A clip that runs to its end lets go of the pose: held a frame before it.
			local last = track.Length - 1 / 60
			if own >= last then
				if track.Speed ~= 0 then
					track.TimePosition = last
					track:AdjustSpeed(0)
				end
			else
				if track.Speed == 0 then track:AdjustSpeed(1) end
				if math.abs(track.TimePosition - own) > Tune.DRIFT then track.TimePosition = own end
			end
		end
		if not body.IsPosed then continue end
		for _, mesh in rig.Meshes do
			if stepMesh(mesh, t, isGone) then hasChanged = true end
		end
		if not isGone then stepOwn(body, rig, t) end
	end

	local shineTrack = body.ShineTrack
	if shineTrack then stepShine(body, shineTrack, t, hasChanged) end
	local heartTrack = body.HeartTrack
	if not heartTrack then return end
	if body.Heart then
		stepHeart(body, body.Heart, heartTrack, t, isGone)
	elseif body.Boss then
		crystalRexLook.SetHeart(body.Boss, Track.At(heartTrack, t, 1), Track.At(heartTrack, t, 2))
	end
end

-- How its rig is turned and where one of its bones is as drawn this frame: a place of the model at rest goes with the
-- bone by the frame this answers.
function Body.Ride(body: TBody, bone: string): (() -> CFrame)?
	for _, rig in body.Rigs do
		local found, root = boneOf(rig.Model, bone), boneOf(rig.Model, "Root")
		if not found or not root then continue end
		local rest = found.WorldCFrame:ToObjectSpace(root.WorldCFrame)
		return function()
			return found.TransformedWorldCFrame * rest
		end
	end
	return nil
end

-- His skull as it is drawn this frame (his Head bone: +Z his snout, +Y his crown); nil with no body.
function Body.Skull(body: TBody): CFrame?
	local rig = body.Rigs[#body.Rigs]
	local head = if rig then rig.Head else nil
	return if head then head.TransformedWorldCFrame else nil
end

-- The match's body handed back, under the last black: at `endsAt` on the stage, in his Idle from second `idleAt` of it,
-- the scene's clip gone. Answers what is stepped once a frame until it says he is let go of; nil when there is nothing
-- to wait for.
function Body.HandBack(body: TBody, endsAt: CFrame?, idleAt: number?): (() -> boolean)?
	local instanceId = body.InstanceId
	local boss = body.Boss
	if not instanceId or not boss then return nil end
	local idle = EnemiesController.PlayClip(instanceId, "Idle", { Fade = 0, IsLooped = true })
	if idle and idleAt then idle.TimePosition = idleAt end
	if body.Data.Rigs[1] == "Boss" then
		local track = body.Rigs[#body.Rigs].Track
		if track then
			track:Stop(0)
			track:Destroy()
		end
		crystalRexLook.SetShine(boss, 1)
	end
	if not endsAt then
		EnemiesController.Drive(instanceId, nil)
		return nil
	end

	local at = body.Stage * endsAt
	EnemiesController.Drive(instanceId, function()
		return at
	end)
	local left = Tune.SETTLE_FRAMES
	return function(): boolean
		left -= 1
		if left > 0 then return false end
		EnemiesController.Drive(instanceId, nil)
		return true
	end
end

return Body
