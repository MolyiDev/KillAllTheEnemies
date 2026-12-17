-- The range's dummies drawn as a match draws its monsters: the stand-in monster's own skinned rig, one of its looks
-- (ReplicatedStorage.Models.Enemies; RangeCore.TDummy.Enemy) placed by its Root bone, playing its set's Idle and
-- Attack clips, and killed into a ragdoll (GlobalClient.Utils.ragdoll) that falls, lies and sinks with a match corpse's
-- numbers (EnemiesController's Tune: copy a change made there). A corpse's head can be taken to be eaten (the Queen's
-- Fangs), as EnemiesController.TakeHead takes a match's.
--
-- Skinned meshes anchored near each other are one FastCluster, and parenting, destroying or changing the Transparency
-- of one rebuilds all of it (performance/17). So a rig is anchored at a home of the range's own, far from every other
-- skinned mesh, every Root.Transform written adds its Shift, and a rig done with its body is parked for the next,
-- never destroyed; nothing here writes a body's Transparency.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local InertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local Ragdoll = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ragdoll)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local launches = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.launches)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local TData = require(ReplicatedStorage.Types.TData)

local Tune = table.freeze({
	-- Where every enemy attack clip lands its blow (EnemiesCore.ATTACK_CLIP_IMPACT), and how long a clip switch blends.
	CLIP_IMPACT = 0.6,
	BLEND = 0.2,
	-- Each rig plays its idle this share faster or slower than its speed, its own, so the dummies drift apart.
	IDLE_SPEED_SPREAD = 0.1,
	-- A ragdoll falls under this share of the place's gravity.
	GRAVITY_SCALE = 0.6,
	-- Knocked away from the killer at this speed (a share of it at the hips, the rest at the shoulders), turned off
	-- the line by up to this much.
	KNOCK_SPEED = 12,
	KNOCK_BASE_SHARE = 0.2,
	KNOCK_SPREAD_DEG = 25,
	-- A blast's throw (blasts.Near): out, up, and more at the shoulders, as hard as BLAST_LEAST of that at its edge.
	BLAST_OUT = 26,
	BLAST_UP = 38,
	BLAST_TIP = 16,
	BLAST_LEAST = 0.45,
	-- A body the Spatula batted tumbles head over heels by this share of its flight's speed at the shoulders.
	BAT_TIP = 0.3,
	-- Landed, it lies this long, then sinks this fast until this far past its top.
	SINK_DELAY = 0.4,
	SINK_SPEED = 3,
	SINK_MARGIN = 0.3,
	-- The floor under it is looked for again once it has slid this far, from this far over it to this far under.
	FLOOR_REPROBE_DISTANCE = 1.5,
	FLOOR_PROBE_UP = 4,
	FLOOR_PROBE_DOWN = 80,
	-- The killing blow's white flash, then the ash coming over it.
	FLASH_TIME = 0.12,
	ASH_COLOR = Color3.fromRGB(38, 36, 42),
	ASH_TRANSPARENCY = 0.35,
	ASH_SECONDS = 0.3,
	-- A body taken to be eaten when its type gives no skin.
	SKIN = Color3.fromRGB(120, 150, 95),
	-- Homes (New): the first this far off the origin, the next each this much further along, this many rigs a home
	-- (EnemiesController's: under 256 studs apart rigs still shared a cluster, 1024 apart never did).
	HOME_START = Vector3.new(4096, 0, 4096),
	HOME_STEP = Vector3.new(1024, 0, 0),
	RIGS_PER_HOME = 16,
})

-- What every rig of one look is made from: the monster, the template, its ragdoll measure, its clips, and where the
-- rigs go.
export type TKit = {
	Enemy: TData.TEnemy,
	Template: Model,
	Skin: Ragdoll.TSkinRig,
	-- Where its head is at rest, in the rest space the ragdoll's frames map from.
	HeadRest: Vector3,
	Idle: Animation?,
	Attack: Animation?,
	Folder: Folder,
	-- Its whole height, feet to the top of its head: how far under its stand it starts an arrival.
	Height: number,
	-- Its rigs done with their bodies, in the place but far away (Park), for the next to take (Take).
	Parked: { TRig },
}

export type TRig = {
	Model: Model,
	Body: BasePart,
	Root: Bone,
	-- Added to every Root.Transform written: what puts the rig back where it would draw anchored where its template is.
	Shift: Vector3,
	-- Every bone, put back at rest as it is parked.
	Bones: { Bone },
	-- Where its feet were last put (Place): its Idle clip keys Root, so Root's Transform read between frames is the
	-- clip's, not this.
	Placed: CFrame,
	Flash: Highlight,
	-- Loaded once it is shown (an Animator loads nothing outside the place).
	Idle: AnimationTrack?,
	Attack: AnimationTrack?,
	Blend: InertialBlend.TInertialBlend?,
	IsShown: boolean,
	-- Where in its idle it starts (a share of the clip) and the speed it plays it at, its own; and whether the start is
	-- still owed (a clip still loading reports a length of 0, so it is set once known: Rigs.Settle).
	IdleShare: number,
	IdlePace: number,
	IsIdleOwed: boolean,
}

export type TCorpse = {
	Rig: TRig,
	-- What its rig was made from (its ragdoll measure, its monster's skin).
	Kit: TKit,
	Limbs: { Bone },
	Body: Ragdoll.TBody,
	Gravity: number?,
	ProbedAt: Vector3,
	-- Set when it lands: the torso frame it lies in, how long it lies still, how far it has sunk and must sink.
	RestingFrame: CFrame,
	SinkDelay: number,
	Sunk: number,
	SinkDepth: number,
	FlashLeft: number,
	-- How far the ash has come over it; -1 until its flash is spent.
	AshShare: number,
	AshColor: Color3?,
	-- Its head taken to be eaten (Behead).
	IsBeheaded: boolean,
}

local Rigs = {}

-- The rigs face their own +Z (EnemiesController's buildTarget turns a body's frame round for it): a frame facing its
-- -Z, as the range's are, is turned half round to put the rig's face that way.
local FACE_TURN = CFrame.Angles(0, math.pi, 0)

local FAR_AWAY_CFRAME = CFrame.new(2 ^ 24, 2 ^ 24, 2 ^ 24)

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
-- Rigs made so far: which home the next one goes to.
local rigsMade = 0

-- The kit of `enemy`'s look `look` (its ModelName when nil), or nil until that rig is in the place. Each call builds
-- one: the caller keeps it.
function Rigs.Kit(enemy: TData.TEnemy, look: string?): TKit?
	local stand = enemy
	local models = ReplicatedStorage:FindFirstChild("Models")
	local enemies = if models then models:FindFirstChild("Enemies") else nil
	local template = if enemies then enemies:FindFirstChild(look or stand.ModelName) else nil
	if not template or not template:IsA("Model") then return nil end
	local skin = Ragdoll.MeasureRig(template)
	if not skin then return nil end
	local head = (template.PrimaryPart :: any).Root.Torso:FindFirstChild("Head")
	local headRest = if head and head:IsA("Bone")
		then head.WorldPosition
		else skin.shape.TorsoCenter + Vector3.yAxis * skin.shape.HeadTop

	local animations = ReplicatedStorage:FindFirstChild("Animations")
	local sets = if animations then animations:FindFirstChild("Enemies") else nil
	local set = if sets then sets:FindFirstChild(stand.AnimationSet) else nil
	local function find(name: string): Animation?
		local clip = if set then set:FindFirstChild(name) else nil
		return if clip and clip:IsA("Animation") then clip else nil
	end

	-- One folder for every look's rigs.
	local folder = Workspace:FindFirstChild("RangeBodies") :: Folder?
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "RangeBodies"
		folder.Parent = Workspace
	end
	return {
		Enemy = stand,
		Template = template,
		Skin = skin,
		HeadRest = headRest,
		Idle = find("Idle"),
		Attack = find("Attack"),
		Folder = folder :: Folder,
		Height = template:GetExtentsSize().Y,
		Parked = {},
	}
end

-- A fresh rig, not in the place yet (Show puts it there), anchored at its home.
function Rigs.New(kit: TKit): TRig
	local model = kit.Template:Clone()
	local body = model.PrimaryPart :: BasePart
	local root = (body :: any).Root :: Bone
	local home = Tune.HOME_START + Tune.HOME_STEP * (rigsMade // Tune.RIGS_PER_HOME)
	rigsMade += 1
	local shift = (body.CFrame * root.CFrame):VectorToObjectSpace(-home)
	local bones = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			-- No shadow: a skinned body casting one is skinned and drawn again into the shadow map.
			part.CastShadow = false
			-- Every part, not the mesh alone: unparented, its welds carry nothing along.
			part.CFrame += home
		elseif part:IsA("Bone") then
			table.insert(bones, part)
		end
	end
	local flash = Instance.new("Highlight")
	flash.Name = "Flash"
	flash.FillColor = Color3.new(1, 1, 1)
	-- Resting: invisible, and an invisible highlight renders for free.
	flash.FillTransparency = 1
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Parent = model

	return {
		Model = model,
		Body = body,
		Root = root,
		Shift = shift,
		Bones = bones,
		Placed = CFrame.identity,
		Flash = flash,
		Idle = nil,
		Attack = nil,
		Blend = nil,
		IsShown = false,
		IdleShare = math.random(),
		IdlePace = 1 + Tune.IDLE_SPEED_SPREAD * (math.random() * 2 - 1),
		IsIdleOwed = false,
	}
end

-- Puts its feet at `feet`, facing its -Z.
function Rigs.Place(kit: TKit, rig: TRig, feet: CFrame)
	local turned = feet * FACE_TURN
	rig.Placed = turned
	rig.Root.Transform = kit.Skin.rootRestInverse * turned + rig.Shift
end

-- Its Root written again where Place last put it, after the Animator has run (PreSimulation): a clip that keys Root
-- (the mummies' sets do, at weight 0) puts it back at rest after PreRender, where Place runs.
function Rigs.Hold(kit: TKit, rig: TRig)
	rig.Root.Transform = kit.Skin.rootRestInverse * rig.Placed + rig.Shift
end

-- A rig for a body: a parked one, or a fresh one.
function Rigs.Take(kit: TKit): TRig
	return table.remove(kit.Parked) or Rigs.New(kit)
end

-- Into the place (a parked rig is already there), its idle playing while `isAnimated`.
function Rigs.Show(kit: TKit, rig: TRig, isAnimated: boolean)
	if rig.IsShown then return end
	rig.IsShown = true
	if rig.Model.Parent ~= kit.Folder then rig.Model.Parent = kit.Folder end
	local animator = rig.Model:FindFirstChildWhichIsA("AnimationController")
	animator = if animator then animator:FindFirstChildWhichIsA("Animator") else nil
	if not animator then return end
	if kit.Idle and not rig.Idle then
		local idle = (animator :: Animator):LoadAnimation(kit.Idle)
		idle.Priority = Enum.AnimationPriority.Idle
		idle.Looped = true
		rig.Idle = idle
	end
	if kit.Attack and not rig.Attack then
		local attack = (animator :: Animator):LoadAnimation(kit.Attack)
		attack.Priority = Enum.AnimationPriority.Action
		attack.Looped = false
		rig.Attack = attack
	end
	Rigs.Animate(rig, isAnimated)
end

-- Its idle on or off: a playing track is Animator work every frame, so only while the range is drawn.
function Rigs.Animate(rig: TRig, isAnimated: boolean)
	local idle = rig.Idle
	if not idle or idle.IsPlaying == isAnimated then return end
	if not isAnimated then
		idle:Stop(0)
		return
	end
	-- Out of step with the others: its own point and pace.
	idle:Play(0, nil, rig.IdlePace)
	rig.IsIdleOwed = idle.Length <= 0
	if not rig.IsIdleOwed then idle.TimePosition = rig.IdleShare * idle.Length end
end

-- Its idle's start point, once the clip has loaded (Animate).
function Rigs.Settle(rig: TRig)
	local idle = rig.Idle
	if not rig.IsIdleOwed or not idle or idle.Length <= 0 then return end
	rig.IsIdleOwed = false
	if idle.IsPlaying then idle.TimePosition = rig.IdleShare * idle.Length end
end

-- Its attack clip, its blow landing `toBlow` seconds from now, blended in from the pose on screen and out of its end.
function Rigs.Attack(rig: TRig, toBlow: number)
	local attack = rig.Attack
	if not attack or not rig.IsShown then return end
	local blend = rig.Blend or InertialBlend.new(InertialBlend.JointsOf(rig.Model), false)
	rig.Blend = blend
	blend:PlayOneShot(attack, Tune.BLEND)
	attack:AdjustSpeed(Tune.CLIP_IMPACT / math.max(toBlow, 0.05))
end

-- A rig done with its body (a corpse sunk, a body burst) kept in the place for the next body of its look
-- (EnemiesController's parkRig): its clips stopped at once (a stopped track writes no bone), its bones at rest for a
-- body drawn still, Root far away. A fall took its Animator away: a new one is free to add (performance/17).
function Rigs.Park(kit: TKit, rig: TRig)
	local blend = rig.Blend
	if blend then blend:Cancel() end
	rig.Blend = nil
	if rig.Idle then rig.Idle:Stop(0) end
	if rig.Attack then rig.Attack:Stop(0) end
	if not rig.Model:FindFirstChildWhichIsA("AnimationController") then
		rig.Idle, rig.Attack = nil, nil
		local controller = Instance.new("AnimationController")
		Instance.new("Animator").Parent = controller
		controller.Parent = rig.Model
	end

	for _, bone in rig.Bones do
		bone.Transform = CFrame.identity
	end
	rig.Root.Transform = FAR_AWAY_CFRAME
	rig.Flash.FillColor = Color3.new(1, 1, 1)
	rig.Flash.FillTransparency = 1
	rig.IsShown = false
	rig.IsIdleOwed = false
	table.insert(kit.Parked, rig)
end

local function probeFloor(at: Vector3, fallback: number): number
	local params = RangeCore.SightParams()
	if not params then return fallback end
	floorParams.FilterDescendantsInstances = params.FilterDescendantsInstances
	local hit = Workspace:Raycast(
		at + Vector3.new(0, Tune.FLOOR_PROBE_UP, 0),
		Vector3.new(0, -Tune.FLOOR_PROBE_DOWN, 0),
		floorParams
	)
	return if hit then hit.Position.Y else fallback
end

local function knockDirection(from: Vector3?, at: Vector3, facing: CFrame): Vector3
	local away = if from then at - from else -facing.LookVector
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.1 then away = Vector3.new(-facing.LookVector.X, 0, -facing.LookVector.Z) end
	local spread = math.rad(Tune.KNOCK_SPREAD_DEG) * (math.random() * 2 - 1)
	return CFrame.Angles(0, spread, 0):VectorToWorldSpace(away.Unit)
end

-- A killed rig turned into a falling one (EnemiesController's startRagdoll): its pose read off its bones as its clips
-- left it, its Animator gone so nothing writes them again, thrown away from `from` (or by a blast, or on the
-- Spatula's flight `launch`). Its Flash lit white for the kill.
function Rigs.Fall(kit: TKit, rig: TRig, from: Vector3?, feet: CFrame, launch: launches.TLaunch?): TCorpse
	local skin = kit.Skin
	local root = rig.Root
	local torso = root:FindFirstChild("Torso") :: Bone
	local limbs = table.create(4)
	for i, name in Ragdoll.LIMB_NAMES do
		limbs[i] = torso:FindFirstChild(name) :: Bone
	end

	-- Root where it was last put (its Idle clip keys Root), the rest as the clips left them.
	local rootFrame = rig.Placed * skin.rootRestInverse
	local torsoFrame = rootFrame * skin.torsoRest * torso.Transform * skin.torsoRestInverse
	local blend = rig.Blend
	if blend then blend:Cancel() end
	local controller = rig.Model:FindFirstChildWhichIsA("AnimationController")
	if controller then controller:Destroy() end
	rig.Idle, rig.Attack = nil, nil

	local center = torsoFrame * skin.shape.TorsoCenter
	local blastAt, closeness, burn, lift = blasts.Near(center)
	local direction = knockDirection(blastAt or from, center, feet)
	local speed = Tune.KNOCK_SPEED * skin.scale * (0.85 + math.random() * 0.3)
	local velocity, topVelocity = direction * (speed * Tune.KNOCK_BASE_SHARE), direction * speed
	if blastAt then
		local force = (Tune.BLAST_LEAST + (1 - Tune.BLAST_LEAST) * closeness) * (0.85 + math.random() * 0.3)
		velocity = (direction * Tune.BLAST_OUT + Vector3.yAxis * (Tune.BLAST_UP * lift)) * force
		topVelocity = direction * (Tune.BLAST_TIP * force)
	end
	if launch then
		local flight = launch.Flight
		velocity = flight.Way * flight.Speed + Vector3.yAxis * flight.Up
		topVelocity = flight.Way * (flight.Speed * Tune.BAT_TIP)
	end

	local body =
		Ragdoll.StartPosed(skin, rootFrame, torso, limbs, velocity, topVelocity, probeFloor(center, feet.Position.Y))
	-- The torso's pose is folded into Root's from here on, posed as it falls from this frame (Root still holds what the
	-- Idle clip last wrote).
	torso.Transform = CFrame.identity
	Ragdoll.PoseBones(skin, root, limbs, body, rig.Shift)
	rig.Flash.FillColor = Color3.new(1, 1, 1)
	rig.Flash.FillTransparency = 0
	local corpse: TCorpse = {
		Rig = rig,
		Kit = kit,
		Limbs = limbs,
		Body = body,
		Gravity = if launch then launch.Flight.Gravity else nil,
		ProbedAt = center,
		RestingFrame = CFrame.identity,
		SinkDelay = 0,
		Sunk = 0,
		SinkDepth = -1,
		FlashLeft = Tune.FLASH_TIME,
		AshShare = -1,
		AshColor = nil,
		IsBeheaded = false,
	}
	if launch then launches.Fly(launch, body) end
	-- A blast of fire (a fireball's) throws it burning, and it chars to embers instead of ash.
	if burn and not launch then
		corpse.AshColor = burn.AshColor
		burn.OnThrown(body)
	end
	return corpse
end

local function stepFlash(corpse: TCorpse, dt: number)
	local flash = corpse.Rig.Flash
	if not flash.Parent then return end
	corpse.FlashLeft -= dt
	local left = corpse.FlashLeft
	if left > 0 then
		flash.FillTransparency = 1 - left / Tune.FLASH_TIME
		return
	end
	if corpse.AshShare >= 1 then return end
	if corpse.AshShare < 0 then flash.FillColor = corpse.AshColor or Tune.ASH_COLOR end
	local share = math.min(-left / Tune.ASH_SECONDS, 1)
	corpse.AshShare = share
	flash.FillTransparency = 1 - (1 - Tune.ASH_TRANSPARENCY) * share
end

-- One frame of a corpse: falling, lying, sinking. True once it has sunk away (and is parked).
function Rigs.StepCorpse(kit: TKit, corpse: TCorpse, dt: number): boolean
	stepFlash(corpse, dt)
	local skin = kit.Skin
	local body = corpse.Body
	local rig = corpse.Rig
	local root = rig.Root
	local isGone = false
	if corpse.SinkDepth < 0 then
		Ragdoll.Step(body, dt, corpse.Gravity or Workspace.Gravity * Tune.GRAVITY_SCALE)
		local center = Ragdoll.Center(body)
		local moved = center - corpse.ProbedAt
		if moved.X * moved.X + moved.Z * moved.Z > Tune.FLOOR_REPROBE_DISTANCE * Tune.FLOOR_REPROBE_DISTANCE then
			corpse.ProbedAt = center
			-- From under its lowest point: the counter runs the hall's length, and a body flying along beside it would be
			-- lifted onto its top in one step, which flings it (a lift is a speed).
			local lowest = math.huge
			for _, point in body.points do
				lowest = math.min(lowest, point.Y)
			end
			local under = Vector3.new(center.X, lowest - Tune.FLOOR_PROBE_UP + 0.05, center.Z)
			Ragdoll.SetFloor(body, probeFloor(under, body.floorY))
		end
		local torsoFrame = Ragdoll.PoseBones(skin, root, corpse.Limbs, body, rig.Shift)
		if body.isSettled then
			-- Fell into nothing: gone now rather than sinking under no floor.
			isGone = not body.hasLanded
			corpse.RestingFrame = torsoFrame
			corpse.SinkDelay = Tune.SINK_DELAY
			corpse.SinkDepth = Ragdoll.TopY(body) - body.floorY + Tune.SINK_MARGIN * skin.scale
		end
	elseif corpse.SinkDelay > 0 then
		corpse.SinkDelay -= dt
	else
		-- Limbs are posed relative to the torso, so sinking the whole body is Root's write alone.
		corpse.Sunk = math.min(corpse.SinkDepth, corpse.Sunk + Tune.SINK_SPEED * dt)
		root.Transform = skin.rootRestInverse * (CFrame.new(0, -corpse.Sunk, 0) * corpse.RestingFrame) * skin.rootRest
			+ rig.Shift
		isGone = corpse.Sunk >= corpse.SinkDepth
	end

	if isGone then Rigs.Park(kit, rig) end
	return isGone
end

-- The corpse's torso centre, for finding the one nearest a body's feet.
function Rigs.CenterOf(corpse: TCorpse): Vector3
	return Ragdoll.Center(corpse.Body)
end

-- The corpse's head taken off to be eaten (EquipmentTricksController's Local.THead), as EnemiesController.TakeHead
-- takes a match's: where it was and the body's skin, the corpse falling on headless.
function Rigs.Behead(kit: TKit, corpse: TCorpse): { At: Vector3, Color: Color3 }
	local skin = kit.Skin
	corpse.IsBeheaded = true
	local torso = corpse.Rig.Root:FindFirstChild("Torso")
	local head = if torso then torso:FindFirstChild("Head") else nil
	if head and head:IsA("Bone") then head.Transform = CFrame.new(0, -skin.shape.HeadTop * 0.75, 0) end
	-- The template's head, never posed, mapped by the ragdoll's own frame: the rig's bones may not be written yet.
	return {
		At = Ragdoll.TorsoFrame(corpse.Body) * kit.HeadRest,
		Color = if kit.Enemy.Colors then kit.Enemy.Colors.Skin else Tune.SKIN,
	}
end

return Rigs
