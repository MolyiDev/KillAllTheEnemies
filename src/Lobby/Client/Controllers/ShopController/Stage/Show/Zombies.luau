-- The match's monsters in a show (Director's): the match's rigs placed as EnemiesController places them (on their
-- feet, the rig facing its own +Z), each on its own type's clips (Idle, Walk, Attack, Spawn), each with the Highlight a
-- body flashes in when hit. One coming in climbs out of the floor on its Spawn clip, as a match's does. A kill falls as
-- a match corpse does: the game's own ragdoll thrown by the nearest blast a move laid or knocked off its killer, on
-- EnemiesController's numbers (Corpse below), flashing white, going to ash, lying a moment and sinking. A move hits
-- them through Hit, Kill, Burst and Carry; everything else they do is stepped here. What they are made of comes in a
-- kit (TKit): the shop's live scene and the offline film each give their own.
local Zombies = {}

-- Where the bodies come from: a model's rig (a template, cloned, by its data's ModelName or one of its Looks), a clip
-- set's clips by the names a show plays (its data's AnimationSet: Idle, Walk, Attack, Spawn), the ragdoll module
-- (GlobalClient/Utils/ragdoll), the scene's blasts (blasts.List's), the gravity they fall under; Rigs is filled here.
export type TKit = {
	Template: (model: string) -> Model,
	Clips: (set: string) -> { [string]: Animation },
	Ragdoll: any,
	Blasts: { Near: (Vector3) -> (Vector3?, number, any) },
	Gravity: number,
	Rigs: { [string]: any },
	-- False: the flash's Highlight is left out of the world (the shop's: Highlights are the match's bodies').
	IsFlashed: boolean?,
	-- A body coming in falls this far instead of climbing out of the floor (the lobby's theatre: out of a hatch in its
	-- case's ceiling), under gravity, and Landed is told as it lands (or once it is out of the floor).
	Fall: number?,
	Landed: ((zombie: any) -> ())?,
	-- Told of every blow a body takes, and whether it killed (a world show's hit and kill sounds).
	Struck: ((zombie: any, isKilled: boolean) -> ())?,
	-- Told as a body starts a swing (a world show's snarl).
	Swung: ((zombie: any) -> ())?,
	-- The walls round a world show (flat, X and Z): a corpse thrown at them stops on them (the theatre's glass case).
	Room: { Min: Vector2, Max: Vector2 }?,
}

local UP = Vector3.yAxis
-- The hit flash: white at once, fading in FLASH seconds (EnemiesController.Tune's).
local FLASH = 0.12
-- A body coming in climbs out of the floor over its data's RiseSeconds, or this long with none.
local RISE = 1.5
-- A body coming in stands this long after its scene's Delay (the 0.5 s drop the scenes were timed by): one climbing
-- out of the floor before then came in early only to be seen climbing, and is not in the scene yet for what a move
-- does or the crowd's spacing (a crowd's earlier blow killed one, half out, that the drop had not brought yet).
Zombies.LANDED_AFTER = 0.5
-- EnemiesController.Tune's corpse numbers.
local Corpse = table.freeze({
	KNOCK_SPEED = 12,
	KNOCK_BASE_SHARE = 0.2,
	KNOCK_SPREAD_DEG = 25,
	BLAST_OUT = 26,
	BLAST_UP = 38,
	BLAST_TIP = 16,
	BLAST_LEAST = 0.45,
	GRAVITY_SCALE = 0.6,
	SINK_DELAY = 0.4,
	SINK_SPEED = 3,
	SINK_MARGIN = 0.3,
	FLASH_TIME = 0.12,
	ASH_COLOR = Color3.fromRGB(38, 36, 42),
	ASH_TRANSPARENCY = 0.35,
	ASH_SECONDS = 0.3,
	-- The ragdoll's own step (seconds).
	STEP = 1 / 60,
	-- A wall (TKit.Room) keeps a corpse's points this far off it, sending them back at this share of their speed.
	WALL_PAD = 0.5,
	WALL_BOUNCE = 0.3,
	-- A sinking body is gone from sight by this share of the way under (the stage's floor does not hide it).
	FADE_BY = 0.4,
})
-- How a body walks: its velocity eases toward what it wants at EASE a second (so it starts and stops over a few
-- tenths), and it slows ARRIVE studs a second for each stud short of its goal; it stands once within ARRIVED of it
-- and under STOPPED studs a second. It turns toward its way at TURN a second once going faster than TURN_LEAST. Its
-- walk clip plays at its speed over its data's BaseMovementSpeed (BASE when it has none), held between CLIP_LEAST and
-- CLIP_MOST.
local Walk = table.freeze({
	EASE = 5,
	ARRIVE = 3,
	ARRIVED = 0.3,
	STOPPED = 0.8,
	TURN = 5,
	TURN_LEAST = 0.4,
	BASE = 12,
	CLIP_LEAST = 0.3,
	CLIP_MOST = 1.4,
	-- The clip's speed is written again once it has moved this far.
	RATE_STEP = 0.04,
})

export type TZombie = {
	Kit: TKit,
	Model: Model,
	-- Its kind in its scene (Mummy, Cat, Croc, Statue: what a scene's Health is keyed by) and the model it is drawn as.
	Kind: string,
	Rig: string,
	Root: Bone,
	Highlight: Highlight,
	Data: any,
	Height: number,
	Feet: Vector3,
	Facing: Vector3,
	State: string,
	Goal: Vector3?,
	Speed: number,
	Since: number,
	HitAt: number,
	Turn: CFrame,
	Tumble: CFrame,
	Placed: CFrame,
	Tracks: { [string]: AnimationTrack },
	Playing: string?,
	Body: any?,
	Limbs: { Bone }?,
	Resting: CFrame?,
	Sunk: number,
	SinkDepth: number,
	LimbsResting: { CFrame }?,
	Dead: number,
	Owed: number,
	Arrived: number,
	IsLanded: boolean,
	-- Its Spawn is not on its bones until the frame it is made in is drawn (GlobalClient/Utils/isPosed): held under.
	IsFresh: boolean,
	-- How long it takes to climb out of the floor coming in (0: it falls in, or was there from the first frame).
	RiseSeconds: number,
	-- How far over the floor its feet are as it comes in (0 once down): the crowd's spacing takes it in near the floor.
	Over: number,
	-- Its body id in the show (Director's), and the health a move has left it (LichMoves': nil until first struck).
	Id: number,
	Health: number?,
	-- How it walks: its velocity across the floor (eased toward where it is going, so it never starts or stops in a
	-- frame), the share of its speed it goes at now (a creep into reach), what it turns to while it stands, and how long
	-- it waits between swings.
	Velocity: Vector3,
	Pace: number,
	LookAt: Vector3?,
	SwingEvery: number,
	-- The walk clip's speed last written.
	WalkRate: number,
	-- Walking after the hero (Chase), its goal kept on where the hero is now; a scene's own goal is kept as given.
	IsChasing: boolean,
	-- What a move sends it at instead of the hero (a Gargoyle's statue it bites) and how near it walks first; whether
	-- its swing's bite was told, and whether a shard is already on its way to kill it (GargoyleMoves').
	Prey: Vector3?,
	PreyNear: number?,
	BiteTold: boolean?,
	Shard: boolean?,
	-- Where a Mandrake's effect draws it while it carries it (biteFx's drag, frogFx's toss: their Drive), and
	-- whether the show throws it itself (Big Bite's spit), which the effect that held it does not give back (BogMoves').
	Driver: (() -> CFrame?)?,
	IsThrown: boolean?,
}

-- The clips a show plays from a set, by `find` (a clip of the set by name, or nil): its blow is whichever its type has
-- (a Croc Brute's is its Slam, a statue's its Fuse), a walk or blow it lacks its Idle.
local BLOWS = table.freeze({ "Attack", "Slam", "Fuse", "Cast" })
function Zombies.PickClips(find: (name: string) -> Animation?): { [string]: Animation }
	local clips = {}
	clips.Idle = find("Idle")
	clips.Walk = find("Walk") or clips.Idle
	clips.Spawn = find("Spawn")
	for _, name in BLOWS do
		clips.Attack = clips.Attack or find(name)
	end
	clips.Attack = clips.Attack or clips.Idle
	return clips
end

local function play(zombie: TZombie, name: string, fade: number?)
	if zombie.Playing == name then return end
	-- Climbing out of the floor plays through: what it does next starts once it is out (Step).
	if zombie.Playing == "Spawn" and not zombie.IsLanded then return end
	if zombie.Playing then zombie.Tracks[zombie.Playing]:Stop(fade or 0.2) end
	zombie.Playing = name
	-- Played at its own speed: the walk's written speed starts again from it.
	zombie.Tracks[name]:Play(fade or 0.2)
	if name == "Walk" then zombie.WalkRate = 1 end
end

-- Each model's rest shape for the ragdoll, measured off its template once.
local function rigOf(kit: TKit, model: string)
	local rig = kit.Rigs[model]
	if rig then return rig end
	local template = kit.Template(model)
	local body = template:FindFirstChildWhichIsA("MeshPart") :: MeshPart
	template.PrimaryPart = body
	rig = kit.Ragdoll.MeasureRig(template)
	-- The rig's top over its torso's middle, from the upright MeshPart's height: ree swaps the extents MeasureRig reads.
	rig.shape.HeadTop = body.Size.Y - 3 * rig.scale
	kit.Rigs[model] = rig
	return rig
end

-- The ground frame of a body at `feet` facing `facing`: the rig faces its own +Z (EnemiesController's buildTarget).
local function groundFrame(feet: Vector3, facing: Vector3): CFrame
	return CFrame.lookAt(feet, feet - facing)
end
Zombies.GroundFrame = groundFrame

-- Draws the whole body as `placed` maps it from its rest pose (rest -> world, the ragdoll's form) on its Root bone.
-- ree (as the engine) gives an animated rig's bones back their clip's pose every frame, so every body is written
-- every frame, and what it was placed at is kept here rather than read back off the bone.
local function place(zombie: TZombie, placed: CFrame)
	local rig = rigOf(zombie.Kit, zombie.Rig)
	zombie.Placed = placed
	zombie.Root.Transform = rig.rootRestInverse * placed * rig.rootRest
end

-- Rest -> world for a body standing on `ground` (its feet at the frame's origin), turned `tumble` about its middle.
local function onGround(zombie: TZombie, ground: CFrame, tumble: CFrame): CFrame
	local rig = rigOf(zombie.Kit, zombie.Rig)
	local feet = rig.rootRest.Position
	local middle = CFrame.new(0, zombie.Height / 2, 0)
	return ground * middle * tumble * middle:Inverse() * CFrame.new(-feet)
end

-- A body of the kind `kind` (its scene's word for it), drawn as its enemy data `data` names (its model, or one of its
-- Looks picked by where it stands, so a film is the same each time; its clip set), standing at `feet` facing
-- `facing`, walking to `goal` at `speed` if one is given. `isArriving`: it climbs out of the floor as a match's spawn
-- does, or falls in from the kit's Fall (one there from the first frame is just standing).
function Zombies.New(
	kit: TKit,
	parent: Instance,
	kind: string,
	data: any,
	feet: Vector3,
	facing: Vector3,
	goal: Vector3?,
	speed: number?,
	isArriving: boolean?
): TZombie
	local looks = if data then data.Looks else nil
	local rigName = if looks
		then looks[math.floor(math.abs(feet.X * 3.1 + feet.Z * 1.7)) % #looks + 1]
		elseif data then data.ModelName
		else kind
	rigOf(kit, rigName)
	local model = kit.Template(rigName):Clone()
	local body = model:FindFirstChildWhichIsA("MeshPart") :: MeshPart
	model.PrimaryPart = body
	body.CastShadow = false
	local highlight = Instance.new("Highlight")
	highlight.Name = "Flash"
	highlight.FillColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = if kit.IsFlashed == false then nil else model
	model.Parent = parent
	local animator = model:FindFirstChildOfClass("AnimationController"):FindFirstChildOfClass("Animator")
	local tracks = {}
	for name, animation in kit.Clips(if data and data.AnimationSet then data.AnimationSet else rigName) do
		local track = animator:LoadAnimation(animation)
		local isOnce = name == "Attack" or name == "Spawn"
		track.Looped = not isOnce
		track.Priority = if isOnce then Enum.AnimationPriority.Action else Enum.AnimationPriority.Movement
		tracks[name] = track
	end
	local isRising = isArriving == true and not kit.Fall and (tracks.Spawn :: AnimationTrack?) ~= nil
	-- The engine reads its height off the rig's extents; ree swaps them, so the one upright MeshPart's Size stands in.
	local height = body.Size.Y
	local zombie: TZombie = {
		Kit = kit,
		Model = model,
		Kind = kind,
		Rig = rigName,
		Root = body:FindFirstChild("Root", true) :: Bone,
		Highlight = highlight,
		Data = data,
		Height = height,
		Feet = feet,
		Facing = if facing.Magnitude > 1e-3 then facing.Unit else Vector3.zAxis,
		State = if goal then "Walk" else "Idle",
		Goal = goal,
		Speed = speed or 4,
		Since = 0,
		HitAt = -math.huge,
		Turn = CFrame.identity,
		Tumble = CFrame.identity,
		Placed = CFrame.identity,
		Tracks = tracks,
		Playing = nil,
		Body = nil,
		Limbs = nil,
		Resting = nil,
		LimbsResting = nil,
		Owed = 0,
		Arrived = if isArriving then 0 else math.huge,
		IsLanded = not isArriving,
		IsFresh = isRising,
		RiseSeconds = if isRising then (if data and data.RiseSeconds then data.RiseSeconds else RISE) else 0,
		Over = 0,
		Sunk = 0,
		SinkDepth = -1,
		Dead = 0,
		Id = 0,
		Health = nil,
		Velocity = Vector3.zero,
		Pace = 1,
		LookAt = nil,
		IsChasing = false,
		WalkRate = 1,
		-- Each body swings on its own beat, so a crowd round the hero never swings as one.
		SwingEvery = 1.05 + (feet.X * 0.37 + feet.Z * 0.23) % 0.6,
	}
	play(zombie, if isRising then "Spawn" elseif goal then "Walk" else "Idle", 0)
	place(zombie, onGround(zombie, groundFrame(feet, zombie.Facing), CFrame.identity))
	return zombie
end

-- Already `age` seconds into climbing out of the floor (one coming in before its scene's first frame could show it).
function Zombies.Risen(zombie: TZombie, age: number)
	if zombie.RiseSeconds <= 0 or age <= 0 then return end
	zombie.Arrived = age
	local spawn = zombie.Tracks.Spawn
	if spawn and spawn.Length > 0 then spawn.TimePosition = math.min(age, spawn.Length) end
end

-- Where its chest is (a blow's burst is drawn there).
function Zombies.Chest(zombie: TZombie): Vector3
	return zombie.Feet + UP * zombie.Height * 0.62
end

-- The size its hit bursts take: its chest's height, its height and its half width (EnemiesController's aim shape).
function Zombies.Aim(zombie: TZombie): vector
	return vector.create(zombie.Height * 0.62, zombie.Height, zombie.Height * 0.2)
end

function Zombies.IsUp(zombie: TZombie): boolean
	local state = zombie.State
	if state ~= "Walk" and state ~= "Idle" and state ~= "Attack" then return false end
	return zombie.IsLanded or zombie.Arrived >= zombie.RiseSeconds - Zombies.LANDED_AFTER
end

-- Still there to be hit: standing or carried, not yet dead.
function Zombies.IsAlive(zombie: TZombie): boolean
	return Zombies.IsUp(zombie) or zombie.State == "Carried"
end

-- A blow that leaves it standing: the flash.
function Zombies.Hit(zombie: TZombie, clock: number)
	zombie.HitAt = clock
	if zombie.Kit.Struck then zombie.Kit.Struck(zombie, false) end
end

-- Killed by a blow from `killer`: it falls as a match corpse does (EnemiesController's startRagdoll), from the pose
-- it is drawn in now, thrown by the nearest blast a move laid or knocked off its killer; `launch` (a velocity) throws
-- it whole instead, as a body batted away flies.
function Zombies.Kill(zombie: TZombie, killer: Vector3?, launch: Vector3?)
	if not Zombies.IsAlive(zombie) then return end
	if zombie.Kit.Struck then zombie.Kit.Struck(zombie, true) end
	local rig = rigOf(zombie.Kit, zombie.Rig)
	local root = zombie.Root
	local torso = root:FindFirstChild("Torso") :: Bone
	local limbs = table.create(4)
	for i, name in zombie.Kit.Ragdoll.LIMB_NAMES do
		limbs[i] = torso:FindFirstChild(name) :: Bone
	end
	-- Where it was drawn (the bone's own Transform is the clip's again by now); its limbs as the clip poses them.
	local rootFrame = zombie.Placed
	local torsoFrame = rootFrame * rig.torsoRest * torso.Transform * rig.torsoRestInverse
	local limbFrames = table.create(4)
	for i, bone in limbs do
		limbFrames[i] = torsoFrame * rig.limbRest[i] * bone.Transform * rig.limbRestInverse[i]
	end
	-- Its clips stopped so nothing writes the bones again. The game removes the AnimationController too; here it stays,
	-- or the recording keeps none of the bones written after (the corpse is filmed standing in its rest pose).
	for _, track in zombie.Tracks do
		track:Stop(0)
	end
	torso.Transform = CFrame.identity

	local center = torsoFrame * rig.shape.TorsoCenter
	local blastAt, closeness = zombie.Kit.Blasts.Near(center)
	local from = blastAt or killer
	local away = if from then center - from else -zombie.Facing
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.1 then away = -zombie.Facing end
	local spread = math.rad(Corpse.KNOCK_SPREAD_DEG) * (math.random() * 2 - 1)
	local direction = CFrame.Angles(0, spread, 0):VectorToWorldSpace(away.Unit)
	local speed = Corpse.KNOCK_SPEED * rig.scale * (0.85 + math.random() * 0.3)
	local velocity, topVelocity = direction * (speed * Corpse.KNOCK_BASE_SHARE), direction * speed
	if blastAt then
		local force = (Corpse.BLAST_LEAST + (1 - Corpse.BLAST_LEAST) * closeness) * (0.85 + math.random() * 0.3)
		velocity = (direction * Corpse.BLAST_OUT + UP * Corpse.BLAST_UP) * force
		topVelocity = direction * (Corpse.BLAST_TIP * force)
	end
	if launch then
		velocity = launch
		topVelocity = launch * Vector3.new(1, 0, 1) * 0.3
	end
	zombie.Body = zombie.Kit.Ragdoll.Start(rig.shape, torsoFrame, limbFrames, velocity, topVelocity, 0)
	for _, point in zombie.Body.points do
		zombie.Body.floorY = math.min(zombie.Body.floorY, point.Y)
	end
	zombie.Limbs = limbs
	zombie.State = "Corpse"
	zombie.Dead = 0
	zombie.Playing = nil
end

-- Burst by an overkill (the match's own burst, EnemyImpacts.EmitOverkill): gone at once. With no effects to burst it
-- with (`impacts` nil: the shop's scene draws none), it falls as any kill does.
function Zombies.Burst(zombie: TZombie, impacts, from: Vector3)
	if not Zombies.IsAlive(zombie) then return end
	if not impacts then
		Zombies.Kill(zombie, from)
		return
	end
	if zombie.Kit.Struck then zombie.Kit.Struck(zombie, true) end
	impacts.EmitOverkill(zombie.Data, Zombies.Chest(zombie), Zombies.Aim(zombie), from)
	zombie.State = "Burst"
	zombie.Model.Parent = nil
end

-- Pulled under the floor where it stands (the Grasp of the Grave's palm: Utils/sinks): it stands `delay` seconds as
-- it died, flashing, then goes straight down at `speed` studs a second and is gone once under.
function Zombies.Sink(zombie: TZombie, delay: number, speed: number)
	if not Zombies.IsAlive(zombie) then return end
	if zombie.Kit.Struck then zombie.Kit.Struck(zombie, true) end
	for _, track in zombie.Tracks do
		track:Stop(0.05)
	end
	zombie.Playing = nil
	zombie.State = "Pulled"
	zombie.Dead = 0
	zombie.Sunk = 0
	zombie.SinkDepth = speed
	zombie.Owed = delay
end

-- Carried by a move that places it itself each frame (Bull Rush's heap): `frame` its ground frame (its feet at the
-- origin), `tumble` turning it about its middle (thrown).
function Zombies.Carry(zombie: TZombie, frame: CFrame, clock: number, tumble: CFrame?)
	if zombie.State ~= "Carried" then
		zombie.State = "Carried"
		zombie.HitAt = clock
		if zombie.Playing then zombie.Tracks[zombie.Playing]:Stop(0.1) end
		zombie.Playing = nil
	end
	zombie.Feet = frame.Position
	zombie.Turn = frame.Rotation
	zombie.Tumble = tumble or CFrame.identity
end

-- A carried body set down where it was last carried (a toss it lived through), standing and idle again.
function Zombies.Release(zombie: TZombie)
	if zombie.State ~= "Carried" then return end
	zombie.State = "Idle"
	zombie.Since = 0
	zombie.Goal = nil
	zombie.Tumble = CFrame.identity
	local look = zombie.Turn.LookVector * Vector3.new(1, 0, 1)
	-- The rig faces its own +Z: its ground frame's look is its back.
	if look.Magnitude > 1e-3 then zombie.Facing = -look.Unit end
	play(zombie, "Idle", 0.2)
end

-- Turns it to face `point` and makes it swing at it.
function Zombies.Attack(zombie: TZombie, point: Vector3)
	if not Zombies.IsUp(zombie) or not zombie.IsLanded then return end
	local flat = (point - zombie.Feet) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1e-3 then zombie.Facing = flat.Unit end
	zombie.State = "Attack"
	zombie.Since = 0
	zombie.Tracks.Attack:Play(0.1)
	if zombie.Kit.Swung then zombie.Kit.Swung(zombie) end
end

-- Goes after `point` as a match's zombie goes after its player, never standing to wait: walks to `near` studs short of
-- it, creeps on from there at CREEP of its pace into REACH, and within it turns to it and swings at it on its own beat
-- (SwingEvery). Only a body standing idle is sent off (one walking keeps to its goal).
local REACH = 5
local CREEP = 0.45
function Zombies.Chase(zombie: TZombie, point: Vector3, near: number)
	local off = (point - zombie.Feet) * Vector3.new(1, 0, 1)
	local distance = off.Magnitude
	-- Already walking after it: its goal kept on where it is now, at the pace it set off at.
	if zombie.State == "Walk" and zombie.IsChasing and distance > 1e-3 then
		local keep = if zombie.Pace < 1 then REACH - 1.2 else near
		-- Come as near as it goes: it stops where it is (never steps back from what it is after).
		zombie.Goal = if distance <= keep + 0.3 then zombie.Feet else point - off.Unit * keep
		return
	end
	if zombie.State ~= "Idle" then return end
	zombie.LookAt = point
	if distance > REACH then
		local isFar = distance > near + 0.5
		zombie.Pace = if isFar then 1 else CREEP
		zombie.Goal = point - off.Unit * (if isFar then near else REACH - 1.2)
		zombie.State = "Walk"
		zombie.IsChasing = true
		play(zombie, "Walk", 0.3)
	elseif zombie.Since > zombie.SwingEvery then
		Zombies.Attack(zombie, point)
	end
end

-- A corpse a frame on, as EnemiesController steps one: falling until it settles, lying SINK_DELAY, then going under;
-- its flash spent into ash.
local function stepCorpse(zombie: TZombie, dt: number)
	local rig = rigOf(zombie.Kit, zombie.Rig)
	zombie.Dead += dt
	local highlight = zombie.Highlight
	local remaining = Corpse.FLASH_TIME - zombie.Dead
	if remaining > 0 then
		highlight.FillColor = Color3.new(1, 1, 1)
		highlight.FillTransparency = 1 - remaining / Corpse.FLASH_TIME
	else
		local share = math.min(-remaining / Corpse.ASH_SECONDS, 1)
		highlight.FillColor = Corpse.ASH_COLOR
		highlight.FillTransparency = 1 - (1 - Corpse.ASH_TRANSPARENCY) * share
	end

	-- Every bone is written every frame, a stopped one (a blow's hit-stop) too. The ragdoll is stepped on its own fixed
	-- clock: its step divides by its time, and a hit-stop leaves frames of a sliver of a second (one went NaN).
	local body = zombie.Body
	if zombie.SinkDepth < 0 then
		zombie.Owed += dt
		while zombie.Owed >= Corpse.STEP do
			zombie.Owed -= Corpse.STEP
			zombie.Kit.Ragdoll.Step(body, Corpse.STEP, zombie.Kit.Gravity * Corpse.GRAVITY_SCALE)
			local room = zombie.Kit.Room
			if room then
				-- Met a wall: kept on it, knocked back off it a little.
				for index, point in body.points do
					local x = math.clamp(point.X, room.Min.X + Corpse.WALL_PAD, room.Max.X - Corpse.WALL_PAD)
					local z = math.clamp(point.Z, room.Min.Y + Corpse.WALL_PAD, room.Max.Y - Corpse.WALL_PAD)
					if x == point.X and z == point.Z then continue end
					body.points[index] = Vector3.new(x, point.Y, z)
					local v = body.velocities[index]
					body.velocities[index] = Vector3.new(
						if x ~= point.X then -v.X * Corpse.WALL_BOUNCE else v.X,
						v.Y,
						if z ~= point.Z then -v.Z * Corpse.WALL_BOUNCE else v.Z
					)
				end
			end
		end
		local torsoFrame = zombie.Kit.Ragdoll.TorsoFrame(body)
		zombie.Placed = torsoFrame
		zombie.Root.Transform = rig.rootRestInverse * torsoFrame * rig.rootRest
		local toTorso = torsoFrame:Inverse()
		for limb, bone in zombie.Limbs do
			bone.Transform = rig.limbRestInverse[limb]
				* toTorso
				* zombie.Kit.Ragdoll.LimbFrame(body, limb)
				* rig.limbRest[limb]
		end
		if body.isSettled then
			zombie.Resting = torsoFrame
			zombie.Since = 0
			zombie.SinkDepth = zombie.Kit.Ragdoll.TopY(body) - body.floorY + Corpse.SINK_MARGIN * rig.scale
			zombie.LimbsResting = {}
			for limb, bone in zombie.Limbs do
				zombie.LimbsResting[limb] = bone.Transform
			end
		end
		return
	end
	zombie.Since += dt
	if zombie.Since >= Corpse.SINK_DELAY then
		zombie.Sunk = math.min(zombie.SinkDepth, zombie.Sunk + Corpse.SINK_SPEED * dt)
	end
	place(zombie, CFrame.new(0, -zombie.Sunk, 0) * zombie.Resting)
	for limb, bone in zombie.Limbs do
		bone.Transform = zombie.LimbsResting[limb]
	end
	-- The stage's floor is a picture on an unseen part, so what goes under it would show through where the picture
	-- fades: the body fades as it goes, as a match's floor hides it. A real floor (a world show's) hides it itself.
	local under = math.min(zombie.Sunk / (zombie.SinkDepth * Corpse.FADE_BY), 1)
	if not zombie.Kit.Fall then zombie.Model.PrimaryPart.Transparency = under end
	highlight.FillTransparency = math.max(highlight.FillTransparency, under)
	if zombie.Sunk >= zombie.SinkDepth then
		zombie.State = "Gone"
		zombie.Model.Parent = nil
	end
end

-- How far under the floor a body is held while IsFresh, in studs: out of the picture, as the stage's floor lets what is
-- just under it show through.
local FRESH_UNDER = 1000

function Zombies.Step(zombie: TZombie, dt: number, clock: number)
	local state = zombie.State
	if state == "Gone" or state == "Burst" then return end
	if state == "Corpse" then
		stepCorpse(zombie, dt)
		return
	end
	if state == "Pulled" then
		-- Its delay and speed are kept in Owed and SinkDepth (Sink's).
		zombie.Dead += dt
		zombie.Highlight.FillColor = Color3.new(1, 1, 1)
		zombie.Highlight.FillTransparency = math.min(zombie.Dead / Corpse.FLASH_TIME, 1)
		if zombie.Dead >= zombie.Owed then
			zombie.Sunk += zombie.SinkDepth * dt
		end
		place(zombie, onGround(zombie, groundFrame(zombie.Feet - UP * zombie.Sunk, zombie.Facing), CFrame.identity))
		if not zombie.Kit.Fall then
			zombie.Model.PrimaryPart.Transparency = math.min(zombie.Sunk / (zombie.Height * Corpse.FADE_BY), 1)
		end
		if zombie.Sunk >= zombie.Height + 1 then
			zombie.State = "Gone"
			zombie.Model.Parent = nil
		end
		return
	end
	zombie.Since += dt

	-- One still falling in walks once it is down: its velocity eased toward its goal at its pace, slowing as it
	-- arrives (Walk's numbers), its walk played at the speed it goes (a match's body walks at its clip's own speed at
	-- its data's BaseMovementSpeed), turned the way it goes.
	if state == "Walk" and zombie.Goal and zombie.IsLanded then
		local to = (zombie.Goal - zombie.Feet) * Vector3.new(1, 0, 1)
		local distance = to.Magnitude
		local want = if distance > 1e-3
			then to.Unit * math.min(zombie.Speed * zombie.Pace, distance * Walk.ARRIVE)
			else Vector3.zero
		zombie.Velocity += (want - zombie.Velocity) * (1 - math.exp(-Walk.EASE * dt))
		zombie.Feet += zombie.Velocity * dt
		local speed = zombie.Velocity.Magnitude
		if speed > Walk.TURN_LEAST then
			zombie.Facing = zombie.Facing:Lerp(zombie.Velocity / speed, math.min(dt * Walk.TURN, 1)).Unit
		end
		-- Written only as it changes (an engine call a body a frame otherwise).
		local walk = zombie.Tracks.Walk
		local base = (zombie.Data and zombie.Data.BaseMovementSpeed) or Walk.BASE
		local rate = math.clamp(speed / base, Walk.CLIP_LEAST, Walk.CLIP_MOST)
		if walk and math.abs(rate - zombie.WalkRate) > Walk.RATE_STEP then
			zombie.WalkRate = rate
			walk:AdjustSpeed(rate)
		end
		if distance < Walk.ARRIVED and speed < Walk.STOPPED then
			zombie.State = "Idle"
			zombie.Since = 0
			zombie.Velocity = Vector3.zero
			play(zombie, "Idle", 0.35)
		end
	elseif state == "Idle" and zombie.LookAt then
		-- Standing in reach between swings: turned to what it goes after.
		local to = (zombie.LookAt - zombie.Feet) * Vector3.new(1, 0, 1)
		if to.Magnitude > 1e-3 then
			zombie.Facing = zombie.Facing:Lerp(to.Unit, math.min(dt * Walk.TURN * 0.6, 1)).Unit
		end
	elseif state == "Attack" and zombie.Since > 0.9 then
		zombie.State = "Idle"
		zombie.Since = 0
		play(zombie, "Idle")
	end

	-- Placed as EnemiesController places it: on its ground frame, standing on its feet; coming in, it climbs out of the
	-- floor on its Spawn clip (the clip carries it up), or falls in from the kit's Fall.
	zombie.Arrived += dt
	local kit = zombie.Kit
	local height = 0
	if kit.Fall and not zombie.IsLanded then
		-- Dropped from rest: the fall's whole time is how long gravity takes over it.
		local seconds = math.sqrt(2 * kit.Fall / kit.Gravity)
		local share = math.min(zombie.Arrived / seconds, 1)
		height = kit.Fall * (1 - share * share)
	end
	zombie.Over = height
	if height <= 0 and zombie.Arrived >= zombie.RiseSeconds and not zombie.IsLanded then
		zombie.IsLanded = true
		-- Out of the floor: on to what it was sent to do meanwhile.
		if zombie.Playing == "Spawn" then play(zombie, if zombie.State == "Walk" then "Walk" else "Idle", 0.25) end
		if kit.Landed then kit.Landed(zombie) end
	end
	if state == "Carried" then
		place(zombie, onGround(zombie, CFrame.new(zombie.Feet) * zombie.Turn, zombie.Tumble))
	else
		local over = if zombie.IsFresh then -FRESH_UNDER else height
		zombie.IsFresh = false
		place(zombie, onGround(zombie, groundFrame(zombie.Feet + UP * over, zombie.Facing), CFrame.identity))
	end

	-- The flash of a blow it stood.
	local since = clock - zombie.HitAt
	local flash = if since >= 0 and since < FLASH then 1 - since / FLASH else 0
	zombie.Highlight.FillTransparency = 1 - flash
end

return Zombies
