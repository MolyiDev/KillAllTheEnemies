-- The tutorial's intro, shots 1 and 2 (PlanTutorial.md section 2; the films' Assets/cinematics/intro/src/Shots/Fall.luau
-- and Bravo.luau, ported shot for shot onto the map the run is played on): a quiet evening at the dig, squad Bravo
-- standing easy at their posts (Commander's poses on bravoSquad's bodies: one on the radio, guns low, one watching
-- their backs), knowing nothing. A meteor comes down into the pit by the T-Rex's heap: its rock and shards are thrown
-- out, a wave tears the floor and the field's violet crystals burst up out of the sand as it passes (Grow); a green
-- shard thrown high out of the crater comes down into his skull, beats twice and sinks in, and his eyes light. A hand
-- comes up out of the sand by Mira's boot, then the dead are climbing out all round them (the server's own crowd, which
-- closes on them, and which their guns drop: TutorialService's dig), the four firing back to back. The ground shakes,
-- the T-Rex bursts out from under his heap, runs through the dead at them and roars over them: hard cut, to the
-- station. Bravo's own four crystals grow under the cut (they are taken off screen).
-- A plain module: StationController plays it on the intro's clock before the station's scene, and steps it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Commander = require(script.Parent.Commander)
local bravoSquad = require(script.Parent.Parent.Parent.Utils.bravoSquad)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
local greenShard = require(script.Parent.Parent.Parent.Utils.greenShard)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.Utils.meteorPieces)
local siegeFx = require(script.Parent.Parent.Parent.Utils.siegeFx)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local Dig = {}

local Bodies = EnemyWorld:query(Components.CFrame):with(Tags.Enemy):cached()

-- The beats (seconds from the dig's first frame). Shot 1: the evening, the meteor seen, they look up, it hits; in the
-- pit, the green shard coming down into the skull, its two beats and his eyes on the second; the hand by the boot; all
-- of them, "...Command?". Shot 2 (from SHOT2): round the four firing, the quake, behind them over the dead onto the
-- pit, the T-Rex out, his run at them, the skid and the roar.
local SHOT2 = 12.2
local T = table.freeze({
	SAY = 0.7,
	SEEN = 2.5,
	LOOK_UP = 2.85,
	HIT = 4.1,
	CUT_PIT = 5.1,
	STAB = 5.7,
	PULSE = 6.2,
	WAKE = 6.75,
	CUT_HAND = 7.9,
	CUT_ALL = 9.5,
	FIRE = 10.1,
	SHOT2 = SHOT2,
	CONTACT = SHOT2 + 0.5,
	QUAKE = SHOT2 + 3.9,
	CUT_PIT2 = SHOT2 + 4.8,
	RISE = SHOT2 + 5.7,
	RUN = SHOT2 + 6.9,
	SKID = SHOT2 + 8.6,
	ROAR = SHOT2 + 9.05,
})
Dig.T = T
Dig.LENGTH = SHOT2 + 10.7

local Tune = table.freeze({
	-- The meteor: this many times the meteor shower's rock, coming down this far along its way.
	METEOR = 4.4,
	METEOR_FROM = 430,
	-- Its crater, and the wave it throws out over the floor (studs, studs a second: the crystals burst up as it passes,
	-- TutorialController/Field's GROW_SPEED).
	CRATER = 24,
	WAVE = 90,
	WAVE_SPEED = 80,
	-- The green shard: its size, how high over the pit its arc goes, how fast it spins, how far it stands out of the
	-- skull once in it, and the light it leaves in his eyes (a flash, then held).
	GREEN_SIZE = 1.3,
	GREEN_ARC = 46,
	GREEN_SPIN = 11,
	GREEN_OUT = 1.5,
	EYE_FLASH = 0.8,
	EYE_HELD = 0.35,
	-- The T-Rex: rising out from under his heap from this deep over RISE_SECONDS, then running at Bravo, up out of the
	-- pit onto its rim (his feet follow the floor at most CLIMB studs a second), until they are this far from their
	-- middle (his jaws over them).
	RISE_DEEP = 34,
	RISE_SECONDS = 1.1,
	REX_NEAR = 15,
	CLIMB = 22,
	-- Each trooper: how far it looks for one of the dead to drop, how wide either side of facing out, how fast it turns
	-- to it (radians a second), and how close its aim must be to fire.
	SIGHT = 60,
	SIGHT_HALF = math.rad(80),
	TURN = 6,
	ON_TARGET = math.rad(14),
	-- A sniper's and a shotgun's shots are slower than their guns allow: one a body.
	SINGLE_EVERY = 0.75,
	-- Who turns to him as he comes up (seconds after RISE): Reyes and Doc. Kane and Mira stay on the dead.
	TURN_TO_REX = table.freeze({ [1] = 0.5, [4] = 0.15 }),
	-- The rock's colour his effects throw up.
	ROCK = Color3.fromRGB(190, 152, 116),
	-- A camera's eye is lifted in steps of this, up to this many, until nothing of the map stands close before it.
	EYE_LIFT = 3,
	EYE_TRIES = 4,
	EYE_CLEAR = 16,
})
-- Where each of the four stands at ease before anything happens, off Bravo's middle (studs toward the pit, and to
-- their right as they face it), which way they face (Pit, Out from the middle, or at Kane), their pose, and whether
-- the gun is in their hand (Reyes's is slung: the hand is on the radio). Spread over the first shot's frame, seen from
-- behind; Mira is the one by where the first hand comes up (TutorialCore.DigHand), watching their backs.
type TPost = { X: number, Z: number, Faces: string, Pose: string, HasGun: boolean }
local POSTS: { TPost } = table.freeze({
	{ X = 4, Z = -5.5, Faces = "Pit", Pose = "Radio", HasGun = false },
	{ X = 7, Z = 3.5, Faces = "Pit", Pose = "GuardLow", HasGun = true },
	{ X = -7.2, Z = 1.8, Faces = "Out", Pose = "GuardSide", HasGun = true },
	{ X = -1, Z = -8, Faces = "Kane", Pose = "GuardLow", HasGun = true },
})
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- What StationController hands it: where Bravo's four make their ring (their crystals' places, on the floor, facing
-- out from their middle), the middle, the first hand's spot (TutorialCore.DigHand), and the hooks for its sounds,
-- lines, picture and beats.
export type TStage = {
	Stands: { CFrame },
	Bravo: Vector3,
	Hand: Vector3,
	Folder: Folder,
	Radio: (text: string, hold: number, who: number) -> (),
	Hush: () -> (),
	Flash: (strength: number, rate: number?, color: Color3?) -> (),
	Black: (target: number, rate: number?) -> (),
	Beat: (number: number) -> (),
	Grow: (from: Vector3?, isBravo: boolean) -> (),
}

type TRex = { Model: Model, Animator: Animator, Tracks: { [string]: AnimationTrack }, Playing: string?, StepAt: number }

-- One of the four at ease: the body Commander poses, its post and its pose there.
type TGuard = { Body: Commander.TBody, Model: Model, Post: CFrame, Pose: { number } }

export type TDig = {
	Stage: TStage,
	Done: { [string]: boolean },
	Clock: number,
	Shake: number,
	-- The impact frame's grade (grey and hard) and how long it has left.
	Grade: ColorCorrectionEffect,
	Impact: number,
	-- The pit's middle on its floor (the heap's, or ahead of Bravo with none), the heap's frame, and toward the pit.
	Pit: Vector3,
	Heap: CFrame?,
	Skull: Vector3,
	Ahead: Vector3,
	Side: Vector3,
	-- How far the pit is from Bravo's middle on the floor.
	Reach: number,
	-- The four at ease (until the dead are up), then the four in the ring with their guns up.
	Guards: { TGuard },
	Troopers: { bravoSquad.TTrooper },
	Facing: { Vector3 },
	Random: Random,
	Meteor: { Model: Model, Pieces: { { Part: BasePart, Offset: CFrame } }, Carrier: any }?,
	Way: Vector3,
	Green: Model?,
	GreenLight: PointLight?,
	GreenTrailAt: number,
	EyeLight: PointLight?,
	Rex: TRex?,
	RexAt: Vector3,
	-- The height his feet are at (the floor's under him, followed at CLIMB).
	RexY: number,
	Enemies: { Vector3 },
	-- What the effects are thinned by distance from (the shot's subject, not a point before the lens).
	Focus: Vector3,
	-- The map alone, for the floor and the cameras: the field's crystals, the scene's own pieces and every body seen
	-- through.
	Params: RaycastParams,
	-- When Doc next nods as he talks and Kane next shifts his weight (the dig's clock).
	NodAt: number,
	ShiftAt: number,
}

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function outEase(share: number, power: number): number
	return 1 - (1 - math.clamp(share, 0, 1)) ^ power
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3 + math.sin(clock * 17.1 + 4) * 0.2
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3 + math.sin(clock * 21.3 + 5) * 0.2
	return CFrame.new(x * 0.4 * magnitude, y * 0.4 * magnitude, 0)
		* CFrame.Angles(y * 0.015 * magnitude, x * 0.015 * magnitude, 0)
end

local function once(dig: TDig, name: string, at: number, t: number): boolean
	if t < at or dig.Done[name] then return false end
	dig.Done[name] = true
	return true
end

local function sound(group: string, name: string)
	SoundsCore.PlayFlatNamed(group, name)
end

-- A point off Bravo's middle: `x` toward the pit, `y` up, `z` to their right as they face it.
local function place(dig: TDig, x: number, y: number, z: number): Vector3
	return dig.Stage.Bravo + dig.Ahead * x + UP * y + dig.Side * z
end

-- ============================== The meteor (the shower's own rock and fire, many times its size)

local function grown(sequence: NumberSequence, scale: number): NumberSequence
	local keys = {}
	for i, key in sequence.Keypoints do
		keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
	end
	return NumberSequence.new(keys)
end

local function newMeteor(parent: Instance)
	local rock = meteorPieces.TakeRock(0, true, parent)
	local model = Instance.new("Model")
	model.Name = "DigMeteor"
	local pieces = {}
	for _, part in rock.Model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local joint = part:FindFirstChildWhichIsA("JointInstance")
		local offset = if joint then (joint :: any).C0 else CFrame.identity
		local copy = part:Clone()
		for _, item in copy:GetChildren() do
			if not item:IsA("SurfaceAppearance") then item:Destroy() end
		end
		copy.Anchored = true
		copy.CanCollide, copy.CanQuery, copy.CanTouch = false, false, false
		copy.Size = part.Size * Tune.METEOR
		copy.Parent = model
		table.insert(pieces, { Part = copy, Offset = CFrame.new(offset.Position * Tune.METEOR) * offset.Rotation })
	end
	meteorPieces.FreeRock(rock)
	model.Parent = parent
	local carrier = meteorFx.NewCarrier(meteorFx.CRYSTAL.Hue)
	for _, item in carrier.Part:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Size = grown(item.Size, Tune.METEOR)
			item.Speed = NumberRange.new(item.Speed.Min * Tune.METEOR, item.Speed.Max * Tune.METEOR)
		elseif item:IsA("Attachment") then
			item.Position *= Tune.METEOR
		elseif item:IsA("PointLight") then
			item.Range = 60
			item.Brightness = 0.8
		end
	end
	return { Model = model, Pieces = pieces, Carrier = carrier, IsLit = false }
end

local function placeMeteor(meteor: any, where: Vector3, clock: number)
	if not meteor.IsLit then
		meteor.IsLit = true
		meteorFx.Light(meteor.Carrier, true, where)
	end
	meteor.Carrier.Part.CFrame = CFrame.new(where)
	local turn = CFrame.new(where) * CFrame.Angles(clock * 3.1, clock * 2.2, clock * 1.3)
	for _, piece in meteor.Pieces do
		piece.Part.CFrame = turn * piece.Offset
	end
end

-- ============================== The T-Rex (the boss's own rig and clips, a copy of this client's)

local function newRex(parent: Instance): TRex?
	local data = DataCore.Enemies.ById[EEnemiesIds.TRex]
	local source = EnemiesCore.GetModel(data)
	if not source then return nil end
	local model = source:Clone()
	local body = model:FindFirstChildWhichIsA("MeshPart", true)
	if not body then
		model:Destroy()
		return nil
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.CastShadow = false
		elseif part:IsA("SurfaceAppearance") then
			part.EmissiveStrength = 2.2
		end
	end
	-- His feet are the pivot (the server's position is the feet: his Root bone), turned so the pivot looks where he does:
	-- the mesh's front is its +Z (measured: the Head bone is 12 studs toward +Z of the body).
	local made = model :: Model
	local rootBone = made:FindFirstChild("Root", true)
	local feetAt = if rootBone and rootBone:IsA("Bone")
		then rootBone.WorldPosition
		else (body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)).Position
	made.PrimaryPart = nil
	made.WorldPivot = CFrame.new(feetAt) * body.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	local found = made:FindFirstChildWhichIsA("AnimationController", true)
		or made:FindFirstChildWhichIsA("Humanoid", true)
	local controller: Instance = if found then found else Instance.new("AnimationController")
	controller.Parent = controller.Parent or made
	local animator = controller:FindFirstChildWhichIsA("Animator") or Instance.new("Animator")
	animator.Parent = controller
	made.Parent = parent
	return { Model = made, Animator = animator, Tracks = {}, Playing = nil, StepAt = 0 }
end

local function playRex(rex: TRex, name: string, fade: number, speed: number, isLooped: boolean)
	local track = rex.Tracks[name]
	if not track then
		local clip = EnemiesCore.GetClips(DataCore.Enemies.ById[EEnemiesIds.TRex]).Named[name]
		if not clip then return end
		track = rex.Animator:LoadAnimation(clip)
		rex.Tracks[name] = track
	end
	local playing = rex.Playing
	if playing and playing ~= name and rex.Tracks[playing] then rex.Tracks[playing]:Stop(fade) end
	local shown = track :: AnimationTrack
	shown.Looped = isLooped
	shown:Play(fade, 1, speed)
	rex.Playing = name
	rex.StepAt = 0
end

local function bone(rex: TRex, name: string): CFrame?
	local found = rex.Model:FindFirstChild(name, true)
	return if found and found:IsA("Bone") then found.TransformedWorldCFrame else nil
end

-- A foot down in his walk or his run: the boss's footfall under it, and the shake. True when one landed.
local function feet(dig: TDig, rex: TRex, strength: number): boolean
	local playing = rex.Playing
	local track = if playing == "Walk" or playing == "Charge" then rex.Tracks[playing] else nil
	if not track or track.Length <= 0 then return false end
	local now = track.TimePosition / track.Length
	local was = rex.StepAt
	rex.StepAt = now
	for i, when in { 0, 0.5 } do
		local isPast = if now >= was then was < when and now >= when else when < now or when > was
		if not isPast then continue end
		local toe = bone(rex, if i == 1 then "ToeR" else "ToeL")
		local floor, normal, color = trexFx.FloorUnder((if toe then toe.Position else dig.RexAt) + UP * 4)
		if floor then trexFx.Footfall(floor, normal, color, strength) end
		sound("Bosses.TRex", "Step")
		dig.Shake = math.max(dig.Shake, 0.8 * strength)
		return true
	end
	return false
end

-- ============================== The squad

-- Every one of the dead this client draws, where it is (refilled each frame).
local function gatherEnemies(dig: TDig)
	local list = dig.Enemies
	table.clear(list)
	for _, frame in Bodies do
		if frame.Position.X < 1e5 then table.insert(list, frame.Position) end
	end
end

-- Trooper `i`'s mark: the nearest of the dead in sight either side of facing out (nil: none).
local function markOf(dig: TDig, i: number): Vector3?
	local trooper = dig.Troopers[i]
	local from = trooper.Root.Position
	local outWay = dig.Facing[i]
	local best, bestAt = nil, Tune.SIGHT
	for _, enemy in dig.Enemies do
		local away = (enemy - from) * FLAT
		local distance = away.Magnitude
		if distance < 1 or distance > bestAt then continue end
		if math.acos(math.clamp(away.Unit:Dot(outWay), -1, 1)) > Tune.SIGHT_HALF then continue end
		best, bestAt = enemy, distance
	end
	return best
end

-- A frame of trooper `i`: turned toward `mark` (or out), and firing on it once its aim is near.
local function stepTrooper(dig: TDig, i: number, mark: Vector3?, isFiring: boolean, dt: number)
	local trooper = dig.Troopers[i]
	local root = trooper.Root
	local from = root.Position
	local wanted = dig.Facing[i]
	if mark then
		local away = (mark - from) * FLAT
		if away.Magnitude > 1e-3 then wanted = away.Unit end
	end
	local facing = root.CFrame.LookVector * FLAT
	facing = if facing.Magnitude > 1e-3 then facing.Unit else wanted
	local angle = math.acos(math.clamp(facing:Dot(wanted), -1, 1))
	local turned = facing
	if angle > 1e-3 then
		local share = math.min(Tune.TURN * dt / angle, 1)
		local sign = if facing:Cross(wanted).Y >= 0 then 1 else -1
		turned = CFrame.Angles(0, sign * angle * share, 0):VectorToWorldSpace(facing)
	end
	root.CFrame = CFrame.lookAt(from, from + turned)
	if not isFiring or not mark or angle > Tune.ON_TARGET or dig.Clock < trooper.NextShot then return end
	local data = trooper.Data
	local single = data and (data.Pellets > 1 or data.FireInterval >= 0.5)
	trooper.NextShot = dig.Clock + (if single then Tune.SINGLE_EVERY else bravoSquad.Every(trooper))
	bravoSquad.Fire(trooper, mark + UP * 2.4, true, dig.Random)
end

-- ============================== The four at ease

-- The floor under `at` (the map's: Params sees through the field and the bodies), or `at`'s own height over nothing.
local function floorAt(dig: TDig, at: Vector3): Vector3
	local hit = Workspace:Raycast(at + UP * 12, -UP * 40, dig.Params)
	return if hit then hit.Position else at
end

-- Trooper `i`'s place in the ring: its root stood on the floor there, facing out.
local function ringFrame(dig: TDig, i: number): CFrame
	local stand = dig.Stage.Stands[i]
	local floor = floorAt(dig, stand.Position)
	local root = floor + UP * 3
	return CFrame.lookAt(root, root + stand.LookVector * FLAT)
end

-- The four at their posts, once their bodies are made (bravoSquad.Warm fetches them as the tutorial starts): each a
-- body of Commander's, standing easy, its gun low in its hand or slung.
local function standGuards(dig: TDig)
	if next(dig.Guards) or dig.Done.ring or not bravoSquad.IsReady() then return end
	local stage = dig.Stage
	local posts: { Vector3 } = {}
	for i, post in POSTS do
		posts[i] = floorAt(dig, place(dig, post.X, 0, post.Z)) + UP * 3
	end
	for i, post in POSTS do
		local at = posts[i]
		local faces = post.Faces
		local toward = if faces == "Pit"
			then dig.Ahead
			elseif faces == "Out" then (at - stage.Bravo) * FLAT
			else (posts[2] - at) * FLAT
		local frame = CFrame.lookAt(at, at + toward.Unit)
		local trooper = bravoSquad.New(i, stage.Folder, frame, true)
		if not trooper then continue end
		local model = trooper.Model
		for _, item in model:GetDescendants() do
			if item:IsA("Animator") then item:Destroy() end
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then humanoid.PlatformStand = true end
		if not post.HasGun and trooper.Gun then
			for _, part in trooper.Gun:GetDescendants() do
				if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
			end
		end
		local body = Commander.New(model, nil)
		local pose = (Commander.POSES :: any)[post.Pose]
		Commander.Snap(body, pose)
		Commander.Place(body, frame)
		dig.Guards[i] = { Body = body, Model = model, Post = frame, Pose = pose }
	end
end

-- What guard `i` looks at while nothing is happening: Reyes over the pit as he talks, Kane from him to the pit, Mira
-- along the dark behind them, Doc at Kane.
local function glance(dig: TDig, i: number, guard: TGuard): Vector3
	local clock = dig.Clock
	local head = guard.Post.Position + UP * 1.5
	if i == 1 then return dig.Pit + UP * 6 + dig.Side * (math.sin(clock * 0.5) * 14) end
	if i == 2 then
		local other = dig.Guards[1]
		local isOnHim = math.sin(clock * 0.9 + 1) > 0.3 and other ~= nil
		return if isOnHim and other then other.Post.Position + UP * 1.5 else dig.Pit + UP * 4
	end
	if i == 3 then
		local out = guard.Post.LookVector
		return head + out * 30 + out:Cross(UP) * (math.sin(clock * 0.45 + 2) * 22)
	end
	local kane = dig.Guards[2]
	return if kane then kane.Post.Position + UP * 1.5 else dig.Pit
end

-- The four at ease, a frame: easy until the sky lights, looking up at it each in their own time, thrown back on their
-- heels by the hit, then staring at what stands in the pit; Mira down at the sand by her boot as it stirs.
local function stepGuards(dig: TDig, t: number, dt: number)
	local poses = Commander.POSES
	local meteor = dig.Meteor
	for i, guard in dig.Guards do
		local body = guard.Body
		local key = `guard{i}`
		if t < T.LOOK_UP + i * 0.09 then
			body.LookPoint = glance(dig, i, guard)
			-- Doc is talking: a nod now and then. Kane shifts his weight.
			if i == 4 and dig.Clock >= dig.NodAt then
				dig.NodAt = dig.Clock + 1.1
				Commander.Kick(body, Commander.CHANNELS.HEAD, 1.6)
			elseif i == 2 and dig.Clock >= dig.ShiftAt then
				dig.ShiftAt = dig.Clock + 1.9
				Commander.Kick(body, Commander.CHANNELS.TORSO + 5, 0.5)
			end
		elseif t < T.HIT then
			if once(dig, key .. "up", 0, t) then
				Commander.Pose(body, poses.Awe, 2.6 + i * 0.35, 1)
				if i == 3 then Commander.Face(body, (dig.Pit - guard.Post.Position) * FLAT) end
			end
			body.LookPoint = if meteor then meteor.Carrier.Part.Position else dig.Pit + dig.Way * 200
		elseif t < T.HIT + 1.2 then
			if once(dig, key .. "brace", 0, t) then
				Commander.Pose(body, poses.Brace, 6.5 + i * 0.4, 0.85)
				Commander.Kick(body, Commander.CHANNELS.TORSO + 3, 2.4)
				body.LookPoint = nil
			end
		elseif t < T.CUT_HAND then
			if once(dig, key .. "stare", 0, t) then Commander.Pose(body, poses.Awe, 3, 1) end
			body.LookPoint = dig.Skull + UP * 6
		else
			if once(dig, key .. "hand", 0, t) then
				-- Under the cut: every gun in hand, and Mira turned to the sand that stirs.
				Commander.Snap(body, poses.Awe)
				body.LookPoint = dig.Pit + UP * 4
				if i == 3 then
					local at = guard.Post.Position
					Commander.Place(body, CFrame.lookAt(at, at + ((dig.Stage.Hand - at) * FLAT).Unit))
				end
			end
			if i == 3 and t >= T.CUT_HAND + 0.55 then
				if once(dig, "miraDown", 0, t) then Commander.Pose(body, poses.LookDown, 3.4, 1) end
				body.LookPoint = dig.Stage.Hand + UP
			end
		end
		Commander.Step(body, dt)
	end
end

-- The dead are up: the four in their ring, back to back, guns up (the game's own hold), under the cut.
local function formRing(dig: TDig)
	if next(dig.Troopers) or not bravoSquad.IsReady() then return end
	dig.Done.ring = true
	for _, guard in dig.Guards do
		guard.Model:Destroy()
	end
	table.clear(dig.Guards)
	local stage = dig.Stage
	for i in stage.Stands do
		local frame = ringFrame(dig, i)
		local trooper = bravoSquad.New(i, stage.Folder, frame)
		if not trooper then continue end
		dig.Troopers[i] = trooper
		dig.Facing[i] = frame.LookVector * FLAT
	end
end

-- ============================== The dig

local function mapParams(stage: TStage): RaycastParams
	local params = RaycastParams.new()
	local arena = Workspace:FindFirstChild("Arena")
	local field = if arena then arena:FindFirstChild("TutorialField") else nil
	local skipped: { Instance } = { stage.Folder }
	if field then table.insert(skipped, field) end
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(skipped, player.Character) end
	end
	params.FilterDescendantsInstances = skipped
	params.FilterType = Enum.RaycastFilterType.Exclude
	return params
end

-- The dig played on `stage`: the four at ease, the field under the sand (Field.Bury), the heap's skull found.
function Dig.New(stage: TStage): TDig
	local bravo = stage.Bravo
	local heap = BossesCore.FindHeap()
	local heapFrame = if heap then (heap.PrimaryPart :: BasePart).CFrame else nil
	local pit = if heapFrame then heapFrame.Position else bravo + Vector3.new(0, 0, -50)
	local ahead = (pit - bravo) * FLAT
	local reach = ahead.Magnitude
	ahead = if reach > 1e-3 then ahead.Unit else -Vector3.zAxis
	local skull = if heapFrame
		then (heapFrame * CFrame.new(0, 2.2, BossesCore.HEAP_SIZE.Z * 0.42)).Position
		else pit + UP * 3
	local side = ahead:Cross(UP).Unit
	local dig: TDig = {
		Stage = stage,
		Done = {},
		Clock = 0,
		Shake = 0,
		Grade = Instance.new("ColorCorrectionEffect"),
		Impact = 0,
		Pit = pit,
		Heap = heapFrame,
		Skull = skull,
		Ahead = ahead,
		Side = side,
		Reach = reach,
		Guards = {},
		Troopers = {},
		Facing = {},
		Random = Random.new(19),
		Meteor = nil,
		-- Back up the meteor's path: over the far side of the pit, into the lens's left.
		Way = (-ahead * 0.12 + UP * 0.62 - side * 0.62).Unit,
		Green = nil,
		GreenLight = nil,
		GreenTrailAt = 0,
		EyeLight = nil,
		Rex = nil,
		RexAt = pit,
		RexY = pit.Y,
		Enemies = {},
		Focus = bravo,
		Params = mapParams(stage),
		NodAt = 0,
		ShiftAt = 0,
	}
	dig.Grade.Name = "DigImpact"
	dig.Grade.Saturation, dig.Grade.Contrast, dig.Grade.Brightness = -1, 0.9, 0.2
	dig.Grade.Enabled = false
	dig.Grade.Parent = Lighting
	stage.Black(1)
	stage.Black(0, 1.3)
	standGuards(dig)
	return dig
end

-- The meteor's hit: its own blast, the pit's rock thrown up, the floor torn in a wave out from it with the field's
-- crystals bursting up as it passes, its violet shards flung far, a pillar of its light over the crater.
local function hit(dig: TDig)
	local stage = dig.Stage
	local pit = dig.Pit
	meteorFx.Land(pit, Tune.CRATER, true, 30)
	meteorFx.Burst(pit, pit + UP * 5, Tune.CRATER * 1.4)
	trexFx.Rise(pit, UP, Tune.ROCK)
	trexFx.Wave(pit, Tune.WAVE, Tune.WAVE_SPEED, 1.4)
	siegeFx.Wave(pit, Tune.WAVE * 1.3, Tune.WAVE * 1.3 / Tune.WAVE_SPEED, TutorialCore.VIOLET, 7, true)
	siegeFx.Wave(pit, Tune.WAVE * 0.7, Tune.WAVE * 0.5 / Tune.WAVE_SPEED, Color3.new(1, 1, 1), 3, true)
	siegeFx.Pillar(pit, TutorialCore.VIOLET, 1)
	siegeFx.Chips(pit + UP * 3, 26, TutorialCore.VIOLET)
	stage.Flash(1, 2.6, Color3.fromRGB(246, 232, 255))
	dig.Grade.Enabled = true
	dig.Impact = 0.08
	dig.Shake = 4.4
	sound("Events", "MeteorLand")
	sound("Items", "Nuke")
	sound("Enemies.Attacks", "ExplodeBig")
	stage.Grow(pit, false)
	sound("Events", "CrystalGrow")
end

-- The green shard thrown out of the crater: up on a high arc, spinning, a trail of its light behind it, and down point
-- first into his skull (STAB); it stands in the bone and beats twice, and on the second it sinks in and his eyes light.
local function stepGreen(dig: TDig, t: number)
	local stage = dig.Stage
	local skull = dig.Skull
	local standing = skull + UP * Tune.GREEN_OUT
	if once(dig, "green", T.HIT, t) then
		local green = greenShard.New(Tune.GREEN_SIZE)
		local part = green.PrimaryPart :: BasePart
		part.Anchored = true
		local light = Instance.new("PointLight")
		light.Color = TutorialCore.GREEN
		light.Range = 18
		light.Brightness = 0.35
		light.Shadows = false
		light.Parent = part
		green.Parent = stage.Folder
		dig.Green, dig.GreenLight = green, light
	end
	local green = dig.Green
	local light = dig.GreenLight
	if not green or not light then return end
	local part = green.PrimaryPart :: BasePart
	if t < T.STAB then
		local u = span(t, T.HIT, T.STAB)
		local where = dig.Pit:Lerp(standing, u) + UP * (Tune.GREEN_ARC * 4 * u * (1 - u))
		local spin = dig.Clock * Tune.GREEN_SPIN
		-- Point first over its last stretch.
		local turned = CFrame.Angles(spin, spin * 0.7, 0):Lerp(CFrame.Angles(math.pi, 0, 0.2), ease(span(u, 0.8, 1)))
		part.CFrame = CFrame.new(where) * turned
		if dig.Clock >= dig.GreenTrailAt then
			dig.GreenTrailAt = dig.Clock + 0.04
			siegeFx.Glints(where, 2, TutorialCore.GREEN)
		end
		return
	end
	if once(dig, "stab", T.STAB, t) then
		siegeFx.Chips(skull + UP, 18, TutorialCore.GREEN)
		siegeFx.Glints(standing, 22, TutorialCore.GREEN)
		siegeFx.Wave(skull - UP * 2, 18, 0.4, TutorialCore.GREEN, 2.5)
		meteorFx.Hit(skull, standing)
		trexFx.Rattle(skull, 0.8)
		stage.Flash(0.3, 6, TutorialCore.GREEN)
		sound("Events", "CrystalHit")
		sound("Events", "BoulderCrack")
		dig.Shake = math.max(dig.Shake, 1.3)
		light.Brightness = 0.8
	end
	-- In the bone: each beat swells it and throws its light; on the second it goes in.
	for i, at in { T.PULSE, T.WAKE } do
		if once(dig, `beat{i}`, at, t) then
			sound("Events", "CrystalTick")
			siegeFx.Glints(standing, 10 + i * 6, TutorialCore.GREEN)
			siegeFx.Wave(skull - UP * 2, 12 + i * 10, 0.5, TutorialCore.GREEN, 2)
			light.Brightness = 0.8
			dig.Shake = math.max(dig.Shake, 0.3 * i)
		end
	end
	local beat = math.max(
		if t >= T.PULSE then math.exp(-(t - T.PULSE) * 6) else 0,
		if t >= T.WAKE then math.exp(-(t - T.WAKE) * 6) else 0
	)
	local into = ease(span(t, T.WAKE, T.WAKE + 0.4))
	local settle = math.exp(-(t - T.STAB) * 9) * math.sin((t - T.STAB) * 40) * 0.12
	part.CFrame = CFrame.new(standing - UP * (Tune.GREEN_OUT * 1.6 * into)) * CFrame.Angles(math.pi + settle, 0, 0.2)
	light.Brightness = 0.35 + (light.Brightness - 0.35) * 0.9
	local size = (1 + 0.22 * beat) * (1 - into)
	if size <= 0.05 then
		green:Destroy()
		dig.Green, dig.GreenLight = nil, nil
	else
		green:ScaleTo(size)
	end
end

-- Shot 1's events, on its clock.
local function stepFall(dig: TDig, t: number)
	local stage = dig.Stage
	if once(dig, "say", T.SAY, t) then stage.Radio("Command, Bravo. All quiet down here.", 2.2, 1) end
	if once(dig, "seen", T.SEEN, t) then
		dig.Meteor = newMeteor(stage.Folder)
		sound("Events", "MeteorFall")
	end
	local meteor = dig.Meteor
	if meteor and t < T.HIT then
		local left = (T.HIT - t) / (T.HIT - T.SEEN)
		placeMeteor(meteor, dig.Pit + dig.Way * Tune.METEOR_FROM * left, dig.Clock)
		dig.Shake = math.max(dig.Shake, 0.5 * (1 - left) ^ 2)
	end
	if once(dig, "lookUp", T.LOOK_UP, t) then stage.Hush() end
	if once(dig, "hit", T.HIT, t) then
		if meteor then
			meteorFx.Light(meteor.Carrier, false, dig.Pit)
			meteor.Model:Destroy()
			dig.Meteor = nil
		end
		hit(dig)
	end
	if once(dig, "grow2", T.HIT + 0.45, t) then sound("Events", "CrystalGrow") end
	if once(dig, "grow3", T.HIT + 0.9, t) then sound("Events", "CrystalGrow") end
	if t >= T.HIT then stepGreen(dig, t) end
	if once(dig, "wake", T.WAKE, t) then
		sound("Events", "BoulderCrack")
		sound("Bosses.TRex", "Rise")
		local right = dig.Skull + dig.Side * 1.7 + UP * 0.6
		local left = dig.Skull - dig.Side * 1.7 + UP * 0.6
		trexFx.Glint(left, right)
		siegeFx.Pillar(dig.Skull - UP * 2, TutorialCore.GREEN, 0.5)
		stage.Flash(0.35, 5, TutorialCore.GREEN)
		local holder = Instance.new("Part")
		holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
		holder.Transparency = 1
		holder.Size = Vector3.one * 0.2
		holder.CFrame = CFrame.new(dig.Skull + UP * 0.6)
		local light = Instance.new("PointLight")
		light.Color = TutorialCore.GREEN
		light.Range = 14
		light.Brightness = Tune.EYE_FLASH
		light.Shadows = false
		light.Parent = holder
		holder.Parent = stage.Folder
		dig.EyeLight = light
		dig.Shake = math.max(dig.Shake, 0.7)
	end
	if once(dig, "handBeat", T.CUT_HAND - 0.5, t) then stage.Beat(TutorialCore.EBeats.DigHand) end
	if once(dig, "hand", T.CUT_HAND + 0.4, t) then sound("Horde", "Rise") end
	if once(dig, "riseBeat", T.CUT_ALL - 0.8, t) then stage.Beat(TutorialCore.EBeats.DigRise) end
	if once(dig, "all", T.CUT_ALL, t) then
		stage.Radio("...Command?", 1.6, 1)
		formRing(dig)
	end
end

-- Shot 2's events, on its clock: the quake, the T-Rex out from under his heap, his run at them and his roar.
local function stepStand(dig: TDig, t: number, dt: number)
	local stage = dig.Stage
	formRing(dig)
	if once(dig, "contact", T.CONTACT, t) then stage.Radio("Command, Bravo! Contact, all sides!", 2.2, 1) end
	local floor = dig.Pit
	if once(dig, "quake", T.QUAKE, t) then
		sound("Events", "BoulderRumble")
		sound("Bosses.TRex", "QuakeWave")
		dig.Shake = 0.5
		trexFx.Crack(floor, UP, Tune.ROCK, dig.Ahead)
	end
	if t >= T.QUAKE + 0.6 and t < T.RISE and once(dig, `burrow{math.floor(t * 4)}`, 0, t) then
		local r = dig.Random
		trexFx.Burrow(floor + Vector3.new(r:NextNumber(-12, 12), 0, r:NextNumber(-9, 9)), UP, Tune.ROCK, dig.Ahead)
		dig.Shake = math.max(dig.Shake, 0.6)
	end
	if t < T.RISE then return end
	if once(dig, "rise", T.RISE, t) then
		fossilHeap.Gone()
		dig.Rex = newRex(stage.Folder)
		local rex = dig.Rex
		if rex then playRex(rex, "DiveRise", 0.05, 1.1, false) end
		trexFx.Rise(floor, UP, Tune.ROCK)
		trexFx.Wave(floor, 50, 70, 1.2)
		sound("Events", "TotemLand")
		sound("Enemies.Attacks", "ExplodeBig")
		sound("Bosses.TRex", "Rise")
		dig.Shake = 2.6
		stage.Flash(0.3, 5, TutorialCore.GREEN)
		stage.Beat(TutorialCore.EBeats.DigRex)
	end
	local rex = dig.Rex
	if not rex then return end
	-- Up out of the ground under his heap, then at them through the dead: his feet REX_NEAR from their middle as he
	-- skids, and the roar over them.
	local toward = -dig.Ahead
	local up = outEase(span(t, T.RISE, T.RISE + Tune.RISE_SECONDS), 2.4)
	local run = span(t, T.RUN, T.ROAR - 0.15)
	local gone = run * run * 0.4 + run * 0.6
	gone = gone - 0.12 * ease(span(t, T.SKID, T.ROAR - 0.15)) * (1 - run)
	local way = math.max(dig.Reach - Tune.REX_NEAR, 6)
	local under = floorAt(dig, floor + toward * (way * gone) + UP * (dig.RexY - floor.Y))
	dig.RexY += math.clamp(under.Y - dig.RexY, -Tune.CLIMB * dt, Tune.CLIMB * dt)
	local feetAt = Vector3.new(under.X, dig.RexY - Tune.RISE_DEEP * (1 - up), under.Z)
	dig.RexAt = feetAt
	rex.Model:PivotTo(CFrame.lookAt(feetAt, feetAt + toward))
	if once(dig, "run", T.RUN, t) then
		playRex(rex, "Charge", 0.25, 1.15, true)
		sound("Bosses.TRex", "Roar")
		stage.Beat(TutorialCore.EBeats.DigCharge)
	end
	if t >= T.RUN and t < T.SKID then feet(dig, rex, 1.5) end
	if once(dig, "skid", T.SKID, t) then
		playRex(rex, "Summon", 0.3, 1, false)
		local ground, normal, color = trexFx.FloorUnder(feetAt + UP * 6)
		if ground then
			trexFx.Scrape(ground, normal, color, toward)
			trexFx.Stomp(ground, normal, color, 1)
		end
		dig.Shake = math.max(dig.Shake, 1.4)
	end
	if once(dig, "roar", T.ROAR, t) then
		sound("Bosses.TRex", "Roar")
		local ground, _, color = trexFx.FloorUnder(feetAt + UP * 6)
		trexFx.Roar(function()
			if not rex.Model.Parent then return nil, nil end
			local head, jaw = bone(rex, "Head"), bone(rex, "Jaw")
			if not head or not jaw then return nil, nil end
			return jaw.Position + toward * 5, (toward * 2 + (jaw.Position - head.Position).Unit).Unit
		end, 2, ground, color, 60)
		dig.Shake = 2.2
	end
end

-- The ring's frame: firing out back to back, two of them on him once he is up.
local function stepSquad(dig: TDig, t: number, dt: number)
	if not next(dig.Troopers) then return end
	gatherEnemies(dig)
	local isFiring = t >= T.FIRE
	for i in dig.Troopers do
		local mark: Vector3? = nil
		if isFiring then
			local turnAt = Tune.TURN_TO_REX[i]
			local rex = dig.Rex
			if turnAt and rex and t >= T.RISE + turnAt then
				local head = bone(rex, "Head")
				mark = if head
					then Vector3.new(head.Position.X, math.max(head.Position.Y - 6, 2), head.Position.Z)
					else nil
			else
				mark = markOf(dig, i)
			end
		end
		stepTrooper(dig, i, mark, isFiring, dt)
	end
end

-- `eye` lifted until nothing of the map stands close before it on its way to `look` (the dig is the real map, dressed:
-- a shot laid out from Bravo's place may start in a rock or behind a crate), through what Params sees through.
local function clearEye(dig: TDig, eye: Vector3, look: Vector3): Vector3
	for lift = 0, Tune.EYE_TRIES do
		local from = eye + UP * (lift * Tune.EYE_LIFT)
		local way = look - from
		local reach = math.min(way.Magnitude, Tune.EYE_CLEAR)
		-- Both ways: a ray that starts inside a part does not hit it.
		local isBlocked = Workspace:Raycast(from, way.Unit * reach, dig.Params) ~= nil
			or Workspace:Raycast(from + way.Unit * reach, -way.Unit * reach, dig.Params) ~= nil
		if not isBlocked then return from end
	end
	return eye
end

-- The camera: (eye, look, field of view, shake), and what the shot is of (the effects' focus).
local function camera(dig: TDig, t: number): (Vector3, Vector3, number, number)
	local shook = dig.Shake
	local reach = dig.Reach
	if t < T.CUT_PIT then
		-- Behind the four of them, the pit and the evening beyond; the lens lifts to what they see.
		local u = ease(span(t, 0, T.LOOK_UP + 0.6))
		local up = ease(span(t, T.SEEN, T.SEEN + 0.9)) * (1 - ease(span(t, T.HIT - 0.9, T.HIT)))
		local eye = place(dig, -23 + u * 3.5, 5.2 - u * 0.5, -6)
		local look = place(dig, reach * 0.8, 6 + up * 24, -up * 22)
		dig.Focus = if t < T.HIT then dig.Stage.Bravo else dig.Pit
		return eye, look, 56 + up * 6 + shook * 2, 0.05 + shook
	elseif t < T.CUT_HAND then
		-- In the pit, before the skull: the shard coming down into it, the crystals standing up behind, its light
		-- going into the bone; one slow push in.
		local u = ease(span(t, T.CUT_PIT, T.CUT_HAND + 0.3))
		local beat = math.exp(-math.max(0, t - T.PULSE) * 3.2) * (if t >= T.PULSE then 1 else 0)
		local skull = dig.Skull
		local eye = skull + dig.Side * (15 - u * 5) - dig.Ahead * (13 - u * 4) + UP * (8 - u * 3.2)
		local look = skull + UP * (4.5 - u * 2.6)
		dig.Focus = skull
		return eye, look, 66 - u * 16, 0.05 + shook * 0.5 + beat * 0.2
	elseif t < T.CUT_ALL then
		-- On the sand by a boot: the first hand comes up.
		local u = ease(span(t, T.CUT_HAND, T.CUT_ALL))
		local hand = dig.Stage.Hand
		local outWay = (hand - dig.Stage.Bravo) * FLAT
		outWay = if outWay.Magnitude > 1e-3 then outWay.Unit else dig.Ahead
		local across = outWay:Cross(UP)
		local eye = hand - outWay * (6.5 + u * 0.5) + across * 2.2 + UP * (1.3 + u * 0.4)
		dig.Focus = hand
		return eye, hand + UP * (1.3 + u * 0.7), 50, 0.04 + shook * 0.3
	elseif t < T.SHOT2 then
		-- Up over the four of them: they are coming out of the ground on every side.
		local u = ease(span(t, T.CUT_ALL - 0.5, T.SHOT2 + 0.4))
		local eye = place(dig, -(14 + u * 7), 6 + u * 10.5, -(10 + u * 8))
		dig.Focus = dig.Stage.Bravo
		return eye, place(dig, 5, 1.6, 2), 58, 0.08 + shook
	elseif t < T.CUT_PIT2 then
		-- One slow turn round the four of them, from over the ring closing on them down to their shoulders.
		local u = ease(span(t, T.SHOT2, T.CUT_PIT2))
		local angle = 2.35 - u * 1.25
		local out = 24 - u * 8.5
		local eye = place(dig, -math.cos(angle) * out, 14 - u * 4.4, -math.sin(angle) * out)
		dig.Focus = dig.Stage.Bravo
		return eye, place(dig, 0, 3.2 + u * 0.3, 0), 62 - u * 4, 0.08 + shook * 0.7
	end
	-- Behind them and over their heads, the pit beyond: up with what climbs out of it; then round to their side and
	-- down as he comes, so he stands over the four of them, jaws open, the whole of him in the frame.
	local u = ease(span(t, T.CUT_PIT2, Dig.LENGTH))
	local up = ease(span(t, T.RISE, T.RUN))
	local came = ease(span(t, T.RUN - 0.2, T.ROAR - 0.1))
	local roar = if t >= T.ROAR then ease(span(t, T.ROAR, T.ROAR + 0.3)) else 0
	local behind = place(dig, -(21 - u * 3), 11 - u * 1.5, -(7 - u * 2))
	local beside = place(dig, -7.5, 3.4, -16)
	local far = place(dig, reach * 0.7, 1 + up * 15, 0)
	local near = dig.RexAt + UP * (9.5 + roar * 2)
	dig.Focus = if t < T.RUN then dig.Pit else dig.RexAt
	return behind:Lerp(beside, came), far:Lerp(near, came), 54 + up * 6 + came * 4 + roar * 5, 0.08 + shook + roar * 1.1
end

-- A frame of the dig `t` seconds in; gives back the camera.
function Dig.Step(dig: TDig, t: number, dt: number): (CFrame, number)
	dig.Clock += dt
	standGuards(dig)
	if t < T.SHOT2 then
		stepFall(dig, t)
	else
		stepStand(dig, t, dt)
	end
	if dig.Impact > 0 then
		dig.Impact -= dt
		if dig.Impact <= 0 then dig.Grade.Enabled = false end
	end
	stepGuards(dig, t, dt)
	stepSquad(dig, t, dt)
	local eyeLight = dig.EyeLight
	if eyeLight then eyeLight.Brightness = Tune.EYE_HELD + (eyeLight.Brightness - Tune.EYE_HELD) * math.exp(-dt * 3) end
	meteorFx.Step(1)
	local eye, look, fov, shaken = camera(dig, t)
	eye = clearEye(dig, eye, look)
	dig.Shake = math.max(0, dig.Shake - dt * (if t < T.HIT then 0.5 else 2.6))
	return CFrame.lookAt(eye, look) * shake(dig.Clock, shaken), fov
end

-- The cut to the station: the dead and the T-Rex gone (the server clears its crowd), Bravo's own crystals grown round
-- where they stood, everything of the dig taken away.
function Dig.Destroy(dig: TDig)
	local stage = dig.Stage
	if not dig.Done.over then
		dig.Done.over = true
		stage.Beat(TutorialCore.EBeats.DigOver)
		stage.Grow(nil, true)
	end
	if dig.Meteor then
		meteorFx.Light(dig.Meteor.Carrier, false, dig.Pit)
		dig.Meteor.Model:Destroy()
	end
	for _, guard in dig.Guards do
		guard.Model:Destroy()
	end
	for _, trooper in dig.Troopers do
		trooper.Model:Destroy()
	end
	if dig.Green then dig.Green:Destroy() end
	if dig.Rex then dig.Rex.Model:Destroy() end
	trexFx.LetGo()
	dig.Grade:Destroy()
end

return Dig
