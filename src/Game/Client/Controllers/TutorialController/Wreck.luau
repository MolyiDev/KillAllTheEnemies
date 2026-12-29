-- The Orbital Cannon breaking the T-Rex (PlanMissions.md section 2, "The T-Rex's story"): on the frame its flash is
-- whole on the screen his body is swapped for the wreck's in the very pose he was in, his bones and his green thrown
-- off him, and it is the wreck that falls. His Death clip starts there held almost still, as long as the blow has him,
-- and runs from his kill (the server's word, a moment later), so his fall keeps the boss's own thud and sounds. It lies
-- there, its light gone out, until his remains take its place (Remains.Lay).
-- A plain module: TutorialController makes one ahead of the beam (its rig and clip are in by then) and steps it. With
-- the wreck not in the place there is none, and he falls whole.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
local InertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local Wreck = {}

local Tune = table.freeze({
	-- Where the rig waits for the beam.
	PARKED = CFrame.new(0, -4400, 0),
	-- His clip's speed while the blow holds him, from the flash to his kill; the blend out of the pose he was hit in.
	HELD = 0.12,
	BLEND = 0.3,
	-- The clip is held this many frames before its end: one that runs out drops its pose.
	END_FRAMES = 1.5,
	-- His body in its Death clip is taken away this near where he was hit.
	REACH = 30,
	-- What light is left in him, against the boss's own, going out over these game seconds of his fall in so many writes
	-- (each builds his mesh anew).
	GLOW = table.freeze({ 0.7, 2.3 }),
	GLOW_STEPS = 6,
	-- The hollow the shard flies out of (his Chest bone's frame, studs).
	HOLLOW = Vector3.new(-0.5, -1.9, 2.5),
	-- The pieces thrown at once, how many of them bone and green, how fast they go out and up, and how long they lie.
	PIECES = 26,
	BONES = 11,
	GREENS = 11,
	-- High enough to hang against the sky as the white lets go of the picture.
	OUT = NumberRange.new(14, 36),
	LIFT = NumberRange.new(28, 58),
	-- His right forearm, claw and all: there is one, off its own stump.
	ARM = "Bone4",
	ARM_FROM = "ArmR",
	-- None within this of the way to the lens (the cosine, flat): one that near is a wall of a few pixels.
	LENS = 0.8,
	LIE = table.freeze({ Bounce = 0.38, Bounces = 3, ReboundMax = 15, Rest = 3.2 }),
})
-- Where on him they come off: the bones the beam took the most from, the chest first.
local FROM = table.freeze({ "Chest", "ArmR", "Chest", "Neck2", "Belly", "Chest", "Head", "Tail3" })

type TRex = { Id: number, Model: Model, Frame: CFrame }

export type TWreck = {
	Rig: Model,
	Root: Bone,
	Bones: { Bone },
	Chest: Bone?,
	Track: AnimationTrack,
	Skin: SurfaceAppearance?,
	Glow: number,
	GlowShown: number,
	-- The T-Rex as he was last drawn, while he is up.
	Rex: TRex?,
	-- The ground frame he was hit on, and what his Root draws; nil until the beam.
	Frame: CFrame?,
	Pose: CFrame,
	-- Whether the server has killed him, and the game seconds since.
	IsDown: boolean,
	Fallen: number,
	Rate: number,
	IsLying: boolean,
}

local Bodies = EnemyWorld:query(Components.Data, Components.CFrame, Components.InstanceId, Components.Model)
	:with(Tags.Enemy)
	:cached()
local random = Random.new()
local pool: thrownPieces.TPool? = nil

local function between(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

-- The pieces that fly off, by what they are made of: his bones and his green (TRexStory.Shards, by their names; the
-- others there are his later armor's).
local function pieces(): ({ BasePart }, { BasePart })
	local bones: { BasePart }, greens: { BasePart } = {}, {}
	local models = ReplicatedStorage:FindFirstChild("Models")
	local story = if models then models:FindFirstChild("TRexStory") else nil
	local shards = if story then story:FindFirstChild("Shards") else nil
	if not shards then return bones, greens end
	for _, piece in shards:GetChildren() do
		if not piece:IsA("BasePart") then continue end
		if piece.Name == Tune.ARM then
			-- Last: thrown once (throw), the others over and over.
			table.insert(bones, piece)
		elseif string.sub(piece.Name, 1, 4) == "Bone" then
			table.insert(bones, 1, piece)
		elseif string.sub(piece.Name, 1, 5) == "Green" then
			table.insert(greens, piece)
		end
	end

	return bones, greens
end

-- What the beam's moment draws of him, for a warm ahead of it (warmAssets.Set); empty with no wreck in the place.
function Wreck.Drawn(): { Instance }
	local data = fossilHeap.WreckBody()
	if not data then return {} end
	local drawn: { Instance } = fossilHeap.WreckHeaps()
	table.insert(drawn, EnemiesCore.GetModel(data) :: any)
	local bones, greens = pieces()
	for _, from in { bones, greens } do
		for _, piece in from do
			table.insert(drawn, piece)
		end
	end

	return drawn
end

-- Made ready for the beam, out of sight; nil with no wreck in the place, or no heap for it to lie as.
function Wreck.New(): TWreck?
	local data = fossilHeap.WreckBody()
	if not data or not fossilHeap.IsHere() then return nil end
	local clip = EnemiesCore.GetClips(data).Death
	if not clip then return nil end
	local rig = (EnemiesCore.GetModel(data) :: any):Clone() :: Model
	local mesh = rig.PrimaryPart
	local root = if mesh then mesh:FindFirstChild("Root") else nil
	if not root or not root:IsA("Bone") then
		rig:Destroy()
		return nil
	end

	local bones: { Bone } = {}
	for _, item in rig:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = false, false, false, false
		elseif item:IsA("Bone") and item ~= root then
			table.insert(bones, item)
		end
	end
	local controller = rig:FindFirstChildWhichIsA("AnimationController") or Instance.new("AnimationController")
	controller.Parent = rig
	local animator = controller:FindFirstChildWhichIsA("Animator") or Instance.new("Animator")
	animator.Parent = controller
	rig.Name = "WreckRig"
	root.Transform = Tune.PARKED
	rig.Parent = Workspace
	local track = animator:LoadAnimation(clip)
	track.Priority = Enum.AnimationPriority.Action4
	track.Looped = false
	local chest = rig:FindFirstChild("Chest", true)
	local skin = rig:FindFirstChildWhichIsA("SurfaceAppearance", true)
	pool = pool or thrownPieces.NewPool("WreckPieces", Tune.PIECES)

	return {
		Rig = rig,
		Root = root,
		Bones = bones,
		Chest = if chest and chest:IsA("Bone") then chest else nil,
		Track = track,
		Skin = skin,
		Glow = if skin then skin.EmissiveStrength else 0,
		GlowShown = Tune.GLOW_STEPS,
		Rex = nil,
		Frame = nil,
		Pose = Tune.PARKED,
		IsDown = false,
		Fallen = 0,
		Rate = -1,
		IsLying = false,
	}
end

-- The hollow in his chest where he is now, nil until he is broken.
function Wreck.Hollow(wreck: TWreck): Vector3?
	local chest = wreck.Chest
	if not wreck.Frame or not chest then return nil end
	return chest.TransformedWorldCFrame * Tune.HOLLOW
end

-- His bones and his green off him, out of what the beam broke: away from the chest, never one ring of them.
local function throw(wreck: TWreck)
	local made = pool
	local camera = Workspace.CurrentCamera
	local middle = Wreck.Hollow(wreck)
	if not made or not middle then return end
	local floor = thrownPieces.FloorUnder(middle)
	local toLens = (camera.CFrame.Position - middle) * Vector3.new(1, 0, 1)
	toLens = if toLens.Magnitude > 1e-3 then toLens.Unit else Vector3.zero
	local bones, greens = pieces()
	for from, wanted in { [bones] = Tune.BONES, [greens] = Tune.GREENS } do
		if #from == 0 then continue end
		local count = thrownPieces.Allowed(made, wanted, (middle - camera.CFrame.Position).Magnitude)
		local last = from[#from]
		local many = if last.Name == Tune.ARM and #from > 1 then #from - 1 else #from
		for i = 1, count do
			local isArm = i == 1 and many < #from
			local piece = if isArm then last else from[(i - 1) % many + 1]
			local source = if isArm then Tune.ARM_FROM else FROM[(i - 1) % #FROM + 1]
			local bone = wreck.Rig:FindFirstChild(source, true)
			local at = if bone and bone:IsA("Bone") then bone.TransformedWorldCFrame.Position else middle
			local turn = random:NextNumber(0, math.pi * 2)
			local away = Vector3.new(math.cos(turn), 0, math.sin(turn))
			if away:Dot(toLens) > Tune.LENS then away = -away end
			thrownPieces.ThrowHero(
				made,
				piece,
				nil,
				at + away * random:NextNumber(0.5, 2),
				away * between(Tune.OUT) + Vector3.yAxis * between(Tune.LIFT),
				floor,
				Tune.LIE
			)
		end
	end
end

-- Broken where he stands, whatever he was doing: the wreck in his pose, and he out of sight in the same frame. Nothing
-- with him not drawn here, or broken already.
function Wreck.Break(wreck: TWreck)
	local rex = wreck.Rex
	if wreck.Frame or not rex then return end
	-- None once his body was taken away before the word of his death came.
	local was = rex.Model.PrimaryPart
	local wasRoot = if was then was:FindFirstChild("Root") else nil
	if not was or not wasRoot or not wasRoot:IsA("Bone") then return end
	wreck.Frame = rex.Frame
	-- His Root as EnemiesController draws it (its ground lift, half his box), through each rig's own rest: the wreck's
	-- box is another size.
	local lift = CFrame.new(0, rex.Model:GetExtentsSize().Y / 2, 0)
	local rest = (wreck.Rig.PrimaryPart :: BasePart).CFrame * wreck.Root.CFrame
	wreck.Pose = rest:Inverse() * was.CFrame * wasRoot.CFrame * lift * rex.Frame
	wreck.Root.Transform = wreck.Pose
	for _, bone in wreck.Bones do
		local twin = rex.Model:FindFirstChild(bone.Name, true)
		if twin and twin:IsA("Bone") then bone.Transform = twin.Transform end
	end
	local blend = InertialBlend.new(InertialBlend.JointsOf(wreck.Rig), false)
	blend:Start(Tune.BLEND)
	wreck.Track:Play(0, 1, 0)
	blend:Run()

	wasRoot.Transform = Tune.PARKED
	-- Killed already, he is a corpse: taken away with it (Down).
	if (EnemiesController.GetModel(rex.Id) :: any) == rex.Model then EnemiesController.Hide(rex.Id, true) end
	throw(wreck)
end

-- The server has killed enemy `instanceId`: if it is he, the wreck falls, broken now if the beam's flash never came, and
-- the body lying in its Death clip goes before it is ever drawn.
function Wreck.Down(wreck: TWreck, instanceId: number)
	local rex = wreck.Rex
	if not rex or rex.Id ~= instanceId or wreck.IsDown then return end
	Wreck.Break(wreck)
	local frame = wreck.Frame
	if not frame then return end
	wreck.IsDown = true
	EnemiesController.TakeCorpse(frame.Position, Tune.REACH)
end

-- Kept on him while he is up, so his last pose is at hand whichever comes first, the flash or his kill.
local function follow(wreck: TWreck)
	for _, data, frame, instanceId, model in Bodies do
		if data.Id ~= EEnemiesIds.TRex or frame.Position.X > 1e5 then continue end
		wreck.Rex = { Id = instanceId, Model = model, Frame = frame }
		return
	end
end

-- The pieces thrown, once a frame for as long as the story runs: they lie on after his remains are laid.
function Wreck.StepPieces()
	if pool then thrownPieces.Step(pool, TimeCore.TimeScale) end
end

-- A frame of it (PreRender, `dt` real seconds).
function Wreck.Step(wreck: TWreck, dt: number)
	if not wreck.Frame then
		follow(wreck)
		return
	end
	-- Every frame: the clip keys Root too (at rest), and its write lands before this one.
	wreck.Root.Transform = wreck.Pose
	local track = wreck.Track
	local nearly = track.TimePosition + math.max(dt, 1 / 30) * Tune.END_FRAMES
	if not wreck.IsLying and track.Length > 0 and nearly >= track.Length then wreck.IsLying = true end
	local rate = if wreck.IsLying then 0 elseif wreck.IsDown then TimeCore.TimeScale else Tune.HELD
	if rate ~= wreck.Rate then
		wreck.Rate = rate
		track:AdjustSpeed(rate)
	end

	if not wreck.IsDown then return end
	wreck.Fallen += TimeCore.GetDeltaTime(dt)
	local skin = wreck.Skin
	if not skin then return end
	local left = 1 - math.clamp((wreck.Fallen - Tune.GLOW[1]) / (Tune.GLOW[2] - Tune.GLOW[1]), 0, 1)
	local stepped = math.round(left * Tune.GLOW_STEPS)
	if stepped == wreck.GlowShown then return end
	wreck.GlowShown = stepped
	skin.EmissiveStrength = wreck.Glow * stepped / Tune.GLOW_STEPS
end

-- Gone: his remains are laid in its place, or the story is over.
function Wreck.Destroy(wreck: TWreck)
	wreck.Track:Destroy()
	wreck.Rig:Destroy()
end

return Wreck
