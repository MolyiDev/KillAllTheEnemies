-- A customer's body in the market's show (PlanBlackMarket.md section 12): a copy of it stands in for the real one, which
-- every client hides meanwhile. Its limbs are the held clips (Animations.MarketHeld) and its torso is put where the
-- show has it: on her rig's `Victim` bone while she has it. A plain module: Visit makes one and places it, Lair plays
-- her clips on both together.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local InertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
-- By the PlayerScripts path: fxBudget reads the same hidden bodies.
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local shownBooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.shownBooks)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local backGunModel = require(script.Parent.Parent.Parent.Utils.backGunModel)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TData = require(ReplicatedStorage.Types.TData)

local Body = {}

local Tune = table.freeze({
	-- A clip this far off the one it keeps time with (seconds) is put back on it.
	DRIFT = 0.04,
	-- A clip that does not loop is held from this long before its end: run out, it would drop its pose.
	HOLD_BEFORE_END = 0.03,
	-- The thread wound round its chest: each band's height on the torso, its tilt, its size.
	BANDS = { 0.55, 0.2, -0.15 },
	BAND_TILT = math.rad(7),
	BAND = Vector3.new(2.08, 0.16, 1.08),
	SILK = Color3.fromRGB(206, 210, 220),
	-- A weapon held up in its left hand: no longer than this, where it lies on the arm.
	GUN_LENGTH = 4,
	GUN_HOLD = CFrame.new(0, -1.1, 0) * CFrame.Angles(0, math.pi / 2, 0),
	-- Torn off: each band flies this far off the body over SHED seconds, falling, turning this far (radians), loosening
	-- and thinning as it goes.
	SHED = 0.45,
	SHED_FLY = 2.4,
	SHED_FALL = 1.8,
	SHED_TURN = 2.2,
	-- Put away: it lifts this far off the hand as it turns once, and shrinks into the chest by steps of this many (a
	-- size from a moving number would make a copy of every size), bursting there in this many of its rarity's sparks.
	STOW_LIFT = 1.6,
	STOW_STEPS = 10,
	STOW_SPARKS = 26,
})

export type TBody = {
	Character: Model,
	Puppet: Model,
	Root: BasePart,
	Torso: BasePart,
	Animator: Animator,
	Tracks: { [string]: AnimationTrack },
	-- The clip played over its Hold, or on its own on the plaza.
	Shown: AnimationTrack?,
	Blend: InertialBlend.TInertialBlend,
	Bands: { BasePart },
	-- Bands torn off and flying, and since when.
	Shed: { { Part: BasePart, From: CFrame, Away: Vector3, Turn: number } },
	ShedAt: number,
	Gun: Model?,
	GunData: TData.TGun?,
	-- Each joint's pose as its clips let it go, brought to rest by Body.Rise.
	StandFrom: { CFrame }?,
	-- Its weapon being put away: from where it was let go, at what size, and the size last written.
	StowFrom: CFrame?,
	StowScale: number,
	StowSize: number,
}
-- The sparks a weapon put away bursts into, lent to every body (one burst at a time).
local stowSparks: ParticleEmitter? = nil

-- A copy of `character` with its root at `at`, or nil when it cannot be copied or is no R6 body. Only its root is
-- anchored, so its joints carry its limbs; nothing of it collides.
function Body.New(character: Model, at: CFrame): TBody?
	local puppet = copyCharacter(character)
	if not puppet then return nil end
	local root = puppet:FindFirstChild("HumanoidRootPart")
	local torso = puppet:FindFirstChild("Torso")
	local humanoid = puppet:FindFirstChildOfClass("Humanoid")
	local rootJoint = if root then root:FindFirstChild("RootJoint") else nil
	if
		not root
		or not root:IsA("BasePart")
		or not torso
		or not torso:IsA("BasePart")
		or not rootJoint
		or not rootJoint:IsA("Motor6D")
		or not humanoid
	then
		puppet:Destroy()
		return nil
	end

	for _, part in puppet:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = part == root
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
	end
	humanoid.EvaluateStateMachine = false
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	root.CFrame = at
	puppet.Name = "MarketCustomer"
	puppet.Parent = Workspace
	-- Only once parented: the Humanoid turns its Torso's collision on as it enters the Workspace.
	for _, part in puppet:GetDescendants() do
		if part:IsA("BasePart") then part.CanCollide = false end
	end

	-- Its torso is never blended (nor brought to rest by Body.Rise): the show says where it is, and a clip keying it
	-- would carry it off its place.
	local joints = InertialBlend.JointsOf(puppet)
	local found = table.find(joints, rootJoint)
	if found then table.remove(joints, found) end

	return {
		Character = character,
		Puppet = puppet,
		Root = root,
		Torso = torso,
		Animator = animator :: Animator,
		Tracks = {},
		Shown = nil,
		Blend = InertialBlend.new(joints, true),
		Bands = {},
		Shed = {},
		ShedAt = 0,
		Gun = nil,
		GunData = nil,
		StandFrom = nil,
		StowFrom = nil,
		StowScale = 1,
		StowSize = 1,
	}
end

function Body.Destroy(body: TBody)
	body.Blend:Cancel()
	body.Puppet:Destroy()
end

-- The real body kept out of this client's view with all that is drawn on it (asked every frame: first person writes
-- its parts back), or shown again.
function Body.Hide(character: Model, isHidden: boolean)
	if isHidden then
		hiddenBodies.Hide(character)
	else
		hiddenBodies.Show(character)
	end
end

-- The body's track of the held clip `name`, loaded on first asking; nil in a place without the clips.
local function trackOf(body: TBody, name: string): AnimationTrack?
	local held = body.Tracks[name]
	if held then return held end
	local animations = ReplicatedStorage:FindFirstChild("Animations")
	local set = if animations then animations:FindFirstChild("MarketHeld") else nil
	local clip = if set then set:FindFirstChild(name) else nil
	if not clip or not clip:IsA("Animation") then return nil end

	local track = body.Animator:LoadAnimation(clip)
	track.Looped = name == "Hold"
	track.Priority = if name == "Hold" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
	body.Tracks[name] = track
	return track
end

-- Loads the clips in `names` ahead of their beats, so each starts on its frame.
function Body.Warm(body: TBody, names: { string })
	for _, name in names do
		trackOf(body, name)
	end
end

-- Plays `name` from its start, blended over `seconds` from the pose on screen (0: cut to it). `isLast`: held on its last
-- pose; otherwise it goes back into its Hold as it runs out.
function Body.Play(body: TBody, name: string, seconds: number, isLast: boolean?)
	local track = trackOf(body, name)
	if not track then return end
	local shown = body.Shown
	if shown and shown ~= track then shown:Stop(0) end
	if name == "Hold" then
		body.Shown = nil
		if seconds > 0 then body.Blend:Start(seconds) end
		if not track.IsPlaying then track:Play(0) end
		body.Blend:Run()
		return
	end

	body.Shown = track
	if isLast then
		if seconds > 0 then body.Blend:Start(seconds) end
		track:Play(0)
		body.Blend:Run()
		return
	end
	body.Blend:PlayOneShot(track, seconds)
end

-- Out of the clip it is on into what is under it (its Hold, or its own rest), over `seconds`.
function Body.Settle(body: TBody, seconds: number)
	body.Blend:Start(seconds)
	if body.Shown then body.Shown:Stop(0) end
	body.Shown = nil
	body.Blend:Run()
end

-- Its clips let go: from the pose it is in now it is brought to rest by Body.Rise. Not blended: with no clip under
-- the joints a blend has nothing to land on (the hips stayed seated, then spun 30 degrees a frame and stopped at 43).
function Body.Stand(body: TBody)
	body.Blend:Cancel()
	local from = table.create(#body.Blend.Joints)
	for index, joint in body.Blend.Joints do
		from[index] = joint.Transform
	end
	body.StandFrom = from
	local hold = body.Tracks.Hold
	if hold then hold:Stop(0) end
	if body.Shown then body.Shown:Stop(0) end
	body.Shown = nil
end

-- `share` of the way from the pose it was let go in (Body.Stand) to standing at rest, eased in and out.
function Body.Rise(body: TBody, share: number)
	local from = body.StandFrom
	if not from then return end
	local t = math.clamp(share, 0, 1)
	local eased = t * t * t * (t * (t * 6 - 15) + 10)
	for index, joint in body.Blend.Joints do
		local pose = from[index]
		if pose then joint.Transform = pose:Lerp(CFrame.identity, eased) end
	end
	if t >= 1 then body.StandFrom = nil end
end

-- Keeps `track` (one of its own) at `at` seconds: on a show's clock, or on her clip's. Held on its last pose.
function Body.KeepTime(track: AnimationTrack, at: number)
	if track.Length <= 0 then return end
	local last = track.Length - Tune.HOLD_BEFORE_END
	if not track.Looped and at >= last then
		if track.Speed ~= 0 then
			track.TimePosition = last
			track:AdjustSpeed(0)
		end
		return
	end
	local off = math.abs(track.TimePosition - at)
	if track.Looped then off = math.min(off, track.Length - off) end
	if off > Tune.DRIFT then track.TimePosition = at end
end

-- Its torso at `at` (its root: none of its clips moves the torso off it).
function Body.Place(body: TBody, at: CFrame)
	body.Root.CFrame = at
end

-- The thread wound round its chest as she takes it (torn off by Body.Shed).
function Body.Wrap(body: TBody)
	if #body.Bands > 0 then return end
	for index, height in Tune.BANDS do
		local band = Instance.new("Part")
		band.Name = "Silk"
		band.Size = Tune.BAND
		band.Color = Tune.SILK
		band.Material = Enum.Material.SmoothPlastic
		band.CanCollide = false
		band.CanQuery = false
		band.CanTouch = false
		band.CastShadow = false
		band.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0 = body.Torso
		weld.Part1 = band
		weld.C0 = CFrame.new(0, height, 0) * CFrame.Angles(0, 0, Tune.BAND_TILT * (if index == 1 then -1 else 1))
		weld.Parent = band
		band.Parent = body.Puppet
		body.Bands[index] = band
	end
end

-- The frame a weapon has in both its hands: across them, upright as its torso is (a gun's length is its handle's X).
function Body.Hands(body: TBody): CFrame?
	local left, right = body.Puppet:FindFirstChild("Left Arm"), body.Puppet:FindFirstChild("Right Arm")
	if not left or not right or not left:IsA("BasePart") or not right:IsA("BasePart") then return nil end
	local from, to = left.CFrame * Vector3.new(0, -1, 0), right.CFrame * Vector3.new(0, -1, 0)
	local across = to - from
	if across.Magnitude < 0.05 then return nil end
	local up = body.Torso.CFrame.UpVector
	local at = (from + to) / 2 + body.Torso.CFrame.LookVector * 0.3 + up * 0.2
	return CFrame.fromMatrix(at, across.Unit, (up - across.Unit * up:Dot(across.Unit)).Unit)
end

-- The thread wound round its chest torn off at `now`: each band leaves the body (Body.StepShed), never gone in a frame.
function Body.Shed(body: TBody, now: number)
	if #body.Bands == 0 then return end
	local torso = body.Torso.CFrame
	for index, band in body.Bands do
		local weld = band:FindFirstChildOfClass("Weld")
		if weld then weld:Destroy() end
		band.Anchored = true
		-- Off to either side in turn, a little forward and up.
		local side = if index % 2 == 0 then -1 else 1
		local away = torso:VectorToWorldSpace(Vector3.new(side, 0.35 + 0.15 * index, -0.5)).Unit
		table.insert(body.Shed, { Part = band, From = band.CFrame, Away = away, Turn = Tune.SHED_TURN * side })
	end
	table.clear(body.Bands)
	body.ShedAt = now
end

-- The bands torn off, flying: written only while any is.
function Body.StepShed(body: TBody, now: number)
	local shed = body.Shed
	if #shed == 0 then return end
	local u = (now - body.ShedAt) / Tune.SHED
	if u >= 1 then
		for _, piece in shed do
			piece.Part:Destroy()
		end
		table.clear(shed)
		return
	end

	local out = 1 - (1 - u) * (1 - u)
	for _, piece in shed do
		local at = piece.From.Position + piece.Away * (Tune.SHED_FLY * out) - Vector3.new(0, Tune.SHED_FALL * u * u, 0)
		piece.Part.CFrame = CFrame.new(at)
			* piece.From.Rotation
			* CFrame.Angles(piece.Turn * out, 0, 0.5 * piece.Turn * out)
		piece.Part.Size = Tune.BAND * Vector3.new(1 + 0.5 * out, 1 - 0.6 * u, 1 + 0.5 * out)
		piece.Part.Transparency = u * u
	end
end

-- `gun` held up in its left hand: what it leaves with.
function Body.Carry(body: TBody, gun: TData.TGun?)
	if body.Gun or not gun then return end
	local arm = body.Puppet:FindFirstChild("Left Arm")
	local model = backGunModel.Build(gun)
	local handle = if model then model:FindFirstChild("Handle") :: BasePart? else nil
	if not model or not handle or not arm or not arm:IsA("BasePart") then return end
	if gun.Length > Tune.GUN_LENGTH then model:ScaleTo(model:GetScale() * Tune.GUN_LENGTH / gun.Length) end
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.Massless = true
	end
	local weld = Instance.new("Weld")
	weld.Part0 = arm
	weld.Part1 = handle
	weld.C0 = Tune.GUN_HOLD
	weld.Parent = handle
	model.Parent = body.Puppet
	body.Gun, body.GunData = model, gun
	if gun.Hold == "Book" then shownBooks.Track(model) end
end

-- The sparks a weapon put away bursts into, made on first use.
local function newStowSparks(): ParticleEmitter
	local holder = Instance.new("Part")
	holder.Name = "MarketStowSparks"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Parent = Workspace
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = houseFire.Sprites.BLOCK
	voxels.Dress(sparks)
	sparks.Enabled = false
	sparks.LightInfluence = 0
	sparks.LightEmission = 0.7
	sparks.Brightness = 2
	sparks.Rotation = NumberRange.new(0)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Speed = NumberRange.new(6, 13)
	sparks.Drag = 3.5
	sparks.Acceleration = Vector3.new(0, -6, 0)
	sparks.Lifetime = NumberRange.new(0.35, 0.75)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28, 0.1),
		NumberSequenceKeypoint.new(0.6, 0.18, 0.06),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Parent = holder
	return sparks
end

local function sparksAt(at: Vector3, color: Color3)
	local sparks = stowSparks or newStowSparks()
	stowSparks = sparks
	sparks.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.45), color)
	fxBudget.Emit(sparks, Tune.STOW_SPARKS, at)
end

-- Its weapon let go of the hand and put away into the body, `share` of the way (0 to 1): lifted off the hand, turned
-- once, shrunk into the chest, and at the end burst there in its rarity's sparks and gone. Whether it went this step.
function Body.Stow(body: TBody, share: number): boolean
	local model, gun = body.Gun, body.GunData
	local handle = if model then model:FindFirstChild("Handle") else nil
	if not model or not handle or not handle:IsA("BasePart") then return false end
	local from = body.StowFrom
	if not from then
		local weld = handle:FindFirstChildOfClass("Weld")
		if weld then weld:Destroy() end
		handle.Anchored = true
		from = handle.CFrame
		body.StowFrom, body.StowScale, body.StowSize = from, model:GetScale(), 1
	end
	local into = body.Torso.Position
	if share >= 1 then
		local rarity = if gun then (Theme.Rarities :: any)[gun.Rarity] else nil
		sparksAt(into, if rarity then rarity.Accent else Color3.new(1, 1, 1))
		model:Destroy()
		body.Gun, body.GunData, body.StowFrom = nil, nil, nil
		return true
	end

	local u = math.max(share, 0)
	local size = math.max(math.ceil((1 - u * u * u) * Tune.STOW_STEPS) / Tune.STOW_STEPS, 1 / Tune.STOW_STEPS)
	if size ~= body.StowSize then
		body.StowSize = size
		model:ScaleTo(body.StowScale * size)
	end
	-- Away from the hand at once and into the chest picking up speed, a little hop over the way.
	local at = (from :: CFrame).Position:Lerp(into, u * u)
		+ Vector3.new(0, Tune.STOW_LIFT * math.sin(math.pi * math.min(u * 1.25, 1)), 0)
	local turn = CFrame.Angles(0, 2 * math.pi * (1 - (1 - u) * (1 - u)), 0)
	handle.CFrame = CFrame.new(at) * (from :: CFrame).Rotation * turn
	return false
end

return Body
