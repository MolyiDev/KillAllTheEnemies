-- The T-Rex's dead skull moving by itself, the tutorial's last picture (scene 13): it lies still, twitches, rattles
-- awake on the sand and settles, turns its eye to the lens and at the end heaves at it. His remains are one still mesh
-- (Utils/fossilHeap), so his own rig (the wreck's, as they are) stands in for them, held on the first frame of his
-- Rebuild: the pose the heap lies in (Dig.SKULL). The skull rocks as what it is, a block lying on its crown: tipped over the edge of its foot it falls
-- back, knocks and tips the other way, quicker each time, so it never leaves the floor nor goes into it.
-- A plain module: Escape makes it, steps it and lets it go.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Curve = require(script.Parent.Curve)
local Dig = require(script.Parent.Dig)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
local trexSounds = require(script.Parent.Parent.Parent.Utils.trexSounds)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local Skull = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- Its beats, in seconds from his eye catching (Escape's T.EYE): the twitch, the knocks of the shudder, and the turn of its
-- eye to the lens after it. Nothing moves or falls before the twitch: grains running off a still skull came out of
-- nothing (the user's, 2026-12-21).
local BEATS = table.freeze({
	TWITCH = -1.25,
	SHUDDER = -0.8,
	TURN = 0.14,
})
-- What is heard of it that no knock makes, and when: the tremor under the shudder, and the crack his eyes light on in the
-- boss's own rebuild, whose swell runs up to its beat (0.44 s in) as the eye snaps open.
local HEARD: { { any } } = table.freeze({
	{ BEATS.SHUDDER, "RebuildStir" },
	{ -0.31, "RebuildCrack" },
})
-- What knocks it: when, the speeds it is given (radians a second) over its side and over its snout, and how far it is
-- wrenched round (degrees). The shudder's come quicker and harder, the last the hardest.
type TKnock = { At: number, Roll: number, Nod: number, Yaw: number, Dust: number }
local KNOCKS: { TKnock } = table.freeze({
	{ At = BEATS.TWITCH, Roll = 1.1, Nod = 0, Yaw = -1.2, Dust = 0.12 },
	{ At = BEATS.SHUDDER, Roll = -1.8, Nod = 0.5, Yaw = 1.5, Dust = 0.2 },
	{ At = BEATS.SHUDDER + 0.16, Roll = 2.5, Nod = -0.6, Yaw = -2.2, Dust = 0.25 },
	{ At = BEATS.SHUDDER + 0.3, Roll = -3.3, Nod = 0.9, Yaw = 2.6, Dust = 0.4 },
})

local Tune = table.freeze({
	-- The skull's foot (the Head bone's frame): its middle on the floor, half its width, half its length along the snout.
	FOOT = Vector3.new(-0.4, 1.3, 2.3),
	HALF_WIDE = 2.1,
	HALF_LONG = 1.2,
	-- How hard it falls back off an edge (radians a second a second, over its side and its snout), the share of its speed
	-- a knock on the floor leaves it, and the speed it lies still under.
	FALL = 26,
	NOD_FALL = 34,
	BOUNCE = 0.72,
	STILL = 0.1,
	-- A knock on the floor harder than this (radians a second) is heard and lifts dust; no two are heard nearer than
	-- this.
	HARD = 1,
	CLACKS = 0.13,
	-- Its wrench round is a spring: beats a second, damping.
	YAW_HZ = 3.4,
	YAW_DAMP = 0.3,
	-- Its turn to the lens: degrees round, over its side (the eye tipped up at it), its spring, over so long.
	TURN = 13,
	TIP = 5,
	TURN_HZ = 1.5,
	TURN_DAMP = 0.42,
	-- The tremble it is held in once awake (degrees, beats a second).
	TREMBLE = 0.35,
	TREMBLE_HZ = 13,
	-- The heave at the lens over the last seconds: studs toward it, up, degrees its side lifts.
	HEAVE_SECONDS = 0.34,
	HEAVE = 1,
	HEAVE_UP = 0.35,
	HEAVE_TIP = 11,
	-- The jaw lies apart from him: it rattles where it lies on its own time (after the skull's knocks, degrees, beats a
	-- second, how fast it dies).
	JAW_LATE = 0.07,
	JAW = 2.6,
	JAW_HZ = 9,
	JAW_FADE = 7,
	-- His crystals: their light awake (under the boss's own 1.5: the socket's green walls stay
	-- dark behind the eye), risen in this many writes: each builds his mesh anew.
	GLOW = 0.5,
	GLOW_STEPS = 6,
	-- The rig stands in once its skull lies this near the heap's (studs): its clip has come.
	POSED = 0.4,
	-- Where it waits for it, unseen before the lens.
	WARM_AT = Vector3.new(0, 0, -70),
	STEP = 1 / 240,
	-- Puffs of dust a knock blows out from under it.
	PUFFS = 4,
	DUST = Color3.fromRGB(214, 172, 134),
})

-- One way it rocks: how far over its foot's edge it is and how fast it is going.
type TRock = { Angle: number, Speed: number }
export type TSkull = {
	Heap: Model,
	Rig: Model,
	Head: Bone,
	Jaw: Bone?,
	Track: AnimationTrack,
	Skin: SurfaceAppearance?,
	-- The skull's frame and the jaw's as they lie.
	Rest: CFrame,
	JawRest: CFrame,
	-- The way its snout points and across it, flat.
	Along: Vector3,
	Across: Vector3,
	Foot: Vector3,
	-- Where the rig's feet go; whether its clip has laid it, and whether it stands in for the heap.
	Stage: CFrame,
	IsReady: boolean,
	IsPosed: boolean,
	Roll: TRock,
	Nod: TRock,
	Yaw: TRock,
	Turn: TRock,
	Knocked: number,
	Heard: number,
	ClackAt: number,
	JawAt: number,
	JawSize: number,
	Floor: Vector3?,
	Dust: ParticleEmitter,
	DustPart: Part,
	Glow: number,
	IsTurning: boolean,
	IsHeaving: boolean,
}

local function setHidden(model: Model, isHidden: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then part.LocalTransparencyModifier = if isHidden then 1 else 0 end
	end
end

local function newBox(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency = 1
	part.Size = size
	return part
end

-- Dust blown out along the floor from under an edge of it.
local function newDust(): (Part, ParticleEmitter)
	local part = newBox("SkullDust", Vector3.new(4, 0.2, 0.4))
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false
	dust.Rate = 0
	dust.Texture = houseFire.Sprites.PUFF
	houseFire.Sheet(dust)
	dust.Color = ColorSequence.new(Tune.DUST)
	dust.LightEmission = 0
	dust.LightInfluence = 0.7
	dust.Lifetime = NumberRange.new(0.5, 1)
	dust.Speed = NumberRange.new(1.5, 4)
	dust.SpreadAngle = Vector2.new(75, 75)
	dust.Drag = 3.5
	dust.Acceleration = Vector3.new(0, 1.4, 0)
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25, 0.1),
		NumberSequenceKeypoint.new(0.4, 0.8, 0.2),
		NumberSequenceKeypoint.new(1, 1.15, 0.2),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.5, 0.68),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Parent = part
	part.Parent = Workspace
	return part, dust
end

-- His rig made ready where `heap` lies, unseen until its clip has it lying as the heap does; nil with no rig in the place.
function Skull.New(heap: Model): TSkull?
	-- The wreck's skull is his own round the eyes and the crown, corner for corner: everything here is measured on both.
	local data = fossilHeap.WreckBody() or DataCore.Enemies.ById[EEnemiesIds.TRex]
	if not data or not EnemiesCore.HasModel(data) then return nil end
	local clip = EnemiesCore.GetClips(data).Named.Rebuild
	local rig = EnemiesCore.GetModel(data):Clone() :: any
	local body, root = rig:FindFirstChildWhichIsA("MeshPart", true), rig:FindFirstChild("Root", true)
	local head, jaw = rig:FindFirstChild("Head", true), rig:FindFirstChild("Jaw", true)
	if not clip or not body or not root or not head or not head:IsA("Bone") then
		rig:Destroy()
		return nil
	end
	for _, part in rig:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.CastShadow = false
		end
	end
	local skin = rig:FindFirstChildWhichIsA("SurfaceAppearance", true)
	if skin then skin.EmissiveStrength = 0 end
	setHidden(rig, true)
	-- As the dig stands him (Dig's newRex): his feet the pivot, looking where he does.
	local stage = BossesCore.HeapStage(heap)
	rig.PrimaryPart = nil
	rig.WorldPivot = CFrame.new(root.WorldPosition) * body.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	local feet = stage * CFrame.Angles(0, math.pi, 0)
	rig:PivotTo(feet)
	local controller = rig:FindFirstChildWhichIsA("AnimationController", true)
		or rig:FindFirstChildWhichIsA("Humanoid", true)
		or Instance.new("AnimationController")
	controller.Parent = controller.Parent or rig
	local animator = controller:FindFirstChildWhichIsA("Animator") or Instance.new("Animator")
	animator.Parent = controller
	rig.Name = "SkullRig"
	rig.Parent = Workspace
	local track = animator:LoadAnimation(clip)
	track.Looped = true
	track:Play(0, 1, 0)

	local rest = stage * BossesCore.HEAP_ROOT:Inverse() * Dig.SKULL.Head
	local along = rest.ZVector * FLAT
	along = if along.Magnitude > 1e-3 then along.Unit else Vector3.zAxis
	local floor = trexFx.FloorUnder(rest.Position + UP * 4)
	local dustPart, dust = newDust()
	return {
		Heap = heap,
		Rig = rig,
		Head = head,
		Jaw = if jaw and jaw:IsA("Bone") then jaw else nil,
		Track = track,
		Skin = skin,
		Rest = rest,
		JawRest = CFrame.identity,
		Along = along,
		Across = along:Cross(UP),
		Foot = rest * Tune.FOOT,
		Stage = feet,
		IsReady = false,
		IsPosed = false,
		Roll = { Angle = 0, Speed = 0 },
		Nod = { Angle = 0, Speed = 0 },
		Yaw = { Angle = 0, Speed = 0 },
		Turn = { Angle = 0, Speed = 0 },
		Knocked = 0,
		Heard = 0,
		ClackAt = -math.huge,
		JawAt = -math.huge,
		JawSize = 0,
		Floor = floor,
		Dust = dust,
		DustPart = dustPart,
		Glow = 0,
		IsTurning = false,
		IsHeaving = false,
	}
end

-- Whether the rig, its feet at `at`, lies as the heap does: its clip has come.
local function isLying(skull: TSkull, at: CFrame): boolean
	local wanted = at * skull.Stage:ToObjectSpace(skull.Rest)
	local now = skull.Head.TransformedWorldCFrame
	return (now.Position - wanted.Position).Magnitude < Tune.POSED and now.YVector:Dot(wanted.YVector) > 0.99
end

-- Before its scene, once a frame: the rig held unseen before `lens` until its clip has laid it (the engine leaves a rig
-- out of view in its bind pose, and it came in as the heap and turned into itself after the cut).
function Skull.Warm(skull: TSkull, lens: CFrame)
	if skull.IsReady then return end
	local at = CFrame.new(lens * Tune.WARM_AT)
	-- Read before it is moved: how it lay in the last frame drawn.
	skull.IsReady = isLying(skull, skull.Rig:GetPivot())
	skull.Rig:PivotTo(at)
end

-- The rig shown in the heap's place in one frame, once it lies as the heap does.
local function pose(skull: TSkull)
	skull.Rig:PivotTo(skull.Stage)
	if not skull.IsReady and not isLying(skull, skull.Stage) then return end
	skull.IsPosed = true
	skull.Rest = skull.Head.TransformedWorldCFrame
	if skull.Jaw then skull.JawRest = skull.Jaw.TransformedWorldCFrame end
	setHidden(skull.Rig, false)
	setHidden(skull.Heap, true)
end

-- What a knock on the floor on the side `out` of its foot does: dust under it, a clack of bone.
local function knock(skull: TSkull, t: number, out: Vector3, hard: number)
	if t - skull.ClackAt >= Tune.CLACKS then
		skull.ClackAt = t
		SoundsCore.PlayWorldNamed("Bosses.TRex", "RebuildClack", skull.Foot, math.clamp(hard / 2.5, 0.35, 1))
	end
	local floor = skull.Floor
	if floor then
		local at = skull.Foot + out
		-- Low along the floor, out from under that edge.
		skull.DustPart.CFrame = CFrame.fromMatrix(Vector3.new(at.X, floor.Y + 0.25, at.Z), skull.Along, UP)
		fxBudget.Emit(skull.Dust, math.round(Tune.PUFFS * math.min(hard / 2.5, 1.4)), at)
	end
end

-- `rock` a step on: pulled back off whichever edge it is over, losing speed as it knocks through flat. Gives back how
-- hard it knocked (0: it did not).
local function fall(rock: TRock, pull: number, dt: number): number
	if rock.Angle == 0 and rock.Speed == 0 then return 0 end
	local was = rock.Angle
	local side = if was ~= 0 then math.sign(was) else math.sign(rock.Speed)
	rock.Speed -= side * pull * dt
	rock.Angle += rock.Speed * dt
	if was == 0 or rock.Angle * was > 0 then return 0 end
	local hard = math.abs(rock.Speed)
	rock.Speed *= Tune.BOUNCE
	if math.abs(rock.Speed) < Tune.STILL then
		rock.Angle, rock.Speed = 0, 0
	end
	return hard
end

local function spring(rock: TRock, target: number, hz: number, damp: number, dt: number)
	local omega = 2 * math.pi * hz
	rock.Speed += (omega * omega * (target - rock.Angle) - 2 * damp * omega * rock.Speed) * dt
	rock.Angle += rock.Speed * dt
end

-- `frame` turned by `angle` about `axis` through `at`.
local function about(at: Vector3, axis: Vector3, angle: number, frame: CFrame): CFrame
	return CFrame.new(at) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-at) * frame
end

-- `bone` drawn at `frame` in the world, its parent where it is.
local function put(bone: Bone, frame: CFrame, parent: CFrame)
	bone.Transform = (parent * bone.CFrame):Inverse() * frame
end

-- How far into its heave at the lens it is with `left` seconds to the black (0 to 1).
function Skull.Heave(left: number): number
	return Curve.Span(left, Tune.HEAVE_SECONDS, 0) ^ 2
end

-- A frame of it, `t` seconds from his eye catching, `left` seconds before the black, seen from `lens`. Gives back the
-- skull's frame, and how hard the lens is jolted.
function Skull.Step(skull: TSkull, t: number, left: number, dt: number, lens: Vector3): (CFrame, number)
	if not skull.IsPosed then
		pose(skull)
		-- No clip: the heap lies as it lay, and his eye lights all the same.
		if not skull.IsPosed then return skull.Rest, 0 end
	end
	local roll, nod, yaw, turn = skull.Roll, skull.Nod, skull.Yaw, skull.Turn
	local across, along = skull.Across, skull.Along
	-- Which side the lens is on: what turns to it, and tips.
	local side = if (lens - skull.Foot):Dot(across) >= 0 then 1 else -1

	local jolt = 0
	while skull.Heard < #HEARD and t >= HEARD[skull.Heard + 1][1] do
		skull.Heard += 1
		trexSounds.Play(HEARD[skull.Heard][2], skull.Foot)
	end
	while skull.Knocked < #KNOCKS and t >= KNOCKS[skull.Knocked + 1].At do
		skull.Knocked += 1
		local hit = KNOCKS[skull.Knocked]
		roll.Speed = hit.Roll
		nod.Speed = hit.Nod
		yaw.Speed += math.rad(hit.Yaw) * 2 * math.pi * Tune.YAW_HZ
		jolt = math.max(jolt, hit.Dust)
		skull.JawAt, skull.JawSize = t + Tune.JAW_LATE, hit.Dust / KNOCKS[#KNOCKS].Dust
		knock(skull, t, across * (math.sign(hit.Roll) * Tune.HALF_WIDE), hit.Dust * 6)
	end

	if t >= BEATS.TURN and not skull.IsTurning then
		skull.IsTurning = true
		trexSounds.Play("RebuildDrag", skull.Foot)
	end
	local turned = if skull.IsTurning then side * math.rad(Tune.TURN) else 0
	local gone = math.min(dt, 0.1)
	while gone > 0 do
		local step = math.min(gone, Tune.STEP)
		gone -= step
		local over = math.sign(roll.Angle)
		local hard = fall(roll, Tune.FALL, step)
		if hard >= Tune.HARD then knock(skull, t, across * (-over * Tune.HALF_WIDE), hard) end
		fall(nod, Tune.NOD_FALL, step)
		spring(yaw, 0, Tune.YAW_HZ, Tune.YAW_DAMP, step)
		spring(turn, turned, Tune.TURN_HZ, Tune.TURN_DAMP, step)
	end

	-- Awake: trembling, its eye tipped up at the lens; then the heave.
	local awake = Curve.Ease(t / 0.5)
	local tremble = math.rad(Tune.TREMBLE) * awake * math.sin(t * 2 * math.pi * Tune.TREMBLE_HZ)
	local heave = Skull.Heave(left)
	if heave > 0 and not skull.IsHeaving then
		skull.IsHeaving = true
		jolt = 0.4
		knock(skull, t, along * -Tune.HALF_LONG, 3)
		trexSounds.Play("RebuildShake", skull.Foot)
	end
	local tip = side
		* (math.rad(Tune.TIP) * (turn.Angle / math.rad(Tune.TURN)) * side + math.rad(Tune.HEAVE_TIP) * heave)

	local frame = skull.Rest
	local foot = skull.Foot
	-- Over its side: about the edge of its foot it is tipped over (its turn about its length lifts the other side).
	local over = roll.Angle + tremble - tip
	frame = about(foot + across * (math.sign(over) * Tune.HALF_WIDE), along, over, frame)
	frame = about(foot - along * (math.sign(nod.Angle) * Tune.HALF_LONG), across, nod.Angle, frame)
	frame = about(foot, UP, yaw.Angle + turn.Angle, frame)
	if heave > 0 then
		local to = (lens - foot) * FLAT
		frame += to.Unit * (Tune.HEAVE * heave) + UP * (Tune.HEAVE_UP * heave)
	end
	local parent = skull.Head.Parent :: Bone
	put(skull.Head, frame, parent.TransformedWorldCFrame)
	local jaw = skull.Jaw
	if jaw then
		-- It hangs off the skull in the rig, and lies apart from it here.
		local since = math.max(t - skull.JawAt, 0)
		local shaken = math.rad(Tune.JAW) * skull.JawSize * math.exp(-Tune.JAW_FADE * since)
		local rattle = CFrame.Angles(shaken * math.sin(since * 2 * math.pi * Tune.JAW_HZ), 0, 0)
		put(jaw, skull.JawRest * rattle, frame)
	end

	return frame, jolt
end

-- His crystals lit `level` of the way (0 to 1), in a few steps.
function Skull.Light(skull: TSkull, level: number)
	local stepped = math.round(math.clamp(level, 0, 1) * Tune.GLOW_STEPS) / Tune.GLOW_STEPS
	if stepped == skull.Glow or not skull.Skin then return end
	skull.Glow = stepped
	skull.Skin.EmissiveStrength = Tune.GLOW * stepped
end

function Skull.Destroy(skull: TSkull)
	setHidden(skull.Heap, false)
	skull.Track:Destroy()
	skull.Rig:Destroy()
	skull.DustPart:Destroy()
end

return Skull
