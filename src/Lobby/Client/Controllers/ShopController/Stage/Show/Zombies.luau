-- The match's zombies in a show (Director's): the match's rigs placed as EnemiesController places them (on their
-- feet, the rig facing its own +Z), on the match's clips (Idle, Walk, Attack), each with the Highlight a body flashes in
-- when hit. A kill falls as a match corpse does: the game's own ragdoll thrown by the nearest blast a move laid or
-- knocked off its killer, on EnemiesController's numbers (Corpse below), flashing white, going to ash, lying a moment
-- and sinking. A move hits them through Hit, Kill, Burst and Carry; everything else they do is stepped here. What
-- they are made of comes in a kit (TKit): the shop's live scene and the offline film each give their own.
local Zombies = {}

-- Where the bodies come from: a kind's rig (a template, cloned), the clips every kind plays, the ragdoll module
-- (GlobalClient/Utils/ragdoll), the scene's blasts (blasts.List's), the gravity they fall under; Rigs is filled here.
export type TKit = {
	Template: (kind: string) -> Model,
	Clips: () -> { [string]: Animation },
	Ragdoll: any,
	Blasts: { Near: (Vector3) -> (Vector3?, number, any) },
	Gravity: number,
	Rigs: { [string]: any },
	-- False: the flash's Highlight is left out of the world (the shop's: Highlights are the match's bodies').
	IsFlashed: boolean?,
}

local UP = Vector3.yAxis
-- The hit flash: white at once, fading in FLASH seconds; a body coming in drops ARRIVAL_HEIGHT onto its feet and fades
-- in over ARRIVAL_TIME (EnemiesController.Tune's).
local FLASH = 0.12
local ARRIVAL_HEIGHT = 6
local ARRIVAL_TIME = 0.5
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
	-- A sinking body is gone from sight by this share of the way under (the stage's floor does not hide it).
	FADE_BY = 0.4,
})

export type TZombie = {
	Kit: TKit,
	Model: Model,
	Kind: string,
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
}

local function play(zombie: TZombie, name: string, fade: number?)
	if zombie.Playing == name then return end
	if zombie.Playing then zombie.Tracks[zombie.Playing]:Stop(fade or 0.2) end
	zombie.Playing = name
	zombie.Tracks[name]:Play(fade or 0.2)
end

-- Each kind's rest shape for the ragdoll, measured off its template once.
local function rigOf(kit: TKit, kind: string)
	local rig = kit.Rigs[kind]
	if rig then return rig end
	local template = kit.Template(kind)
	local body = template:FindFirstChildWhichIsA("MeshPart") :: MeshPart
	template.PrimaryPart = body
	rig = kit.Ragdoll.MeasureRig(template)
	-- The rig's top over its torso's middle, from the upright MeshPart's height: ree swaps the extents MeasureRig reads.
	rig.shape.HeadTop = body.Size.Y - 3 * rig.scale
	kit.Rigs[kind] = rig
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
	local rig = rigOf(zombie.Kit, zombie.Kind)
	zombie.Placed = placed
	zombie.Root.Transform = rig.rootRestInverse * placed * rig.rootRest
end

-- Rest -> world for a body standing on `ground` (its feet at the frame's origin), turned `tumble` about its middle.
local function onGround(zombie: TZombie, ground: CFrame, tumble: CFrame): CFrame
	local rig = rigOf(zombie.Kit, zombie.Kind)
	local feet = rig.rootRest.Position
	local middle = CFrame.new(0, zombie.Height / 2, 0)
	return ground * middle * tumble * middle:Inverse() * CFrame.new(-feet)
end

-- A zombie of the kind `kind` (Walker, Runner, Brute, Bomber: its kit's rig), standing at `feet` facing `facing`,
-- walking to `goal` at `speed` if one is given. `data` is its enemy data (for its hit bursts). `isArriving`: it drops
-- in as a match's spawn does (one there from the first frame is just standing).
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
	rigOf(kit, kind)
	local model = kit.Template(kind):Clone()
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
	for name, animation in kit.Clips() do
		local track = animator:LoadAnimation(animation)
		track.Looped = name ~= "Attack"
		track.Priority = if name == "Attack" then Enum.AnimationPriority.Action else Enum.AnimationPriority.Movement
		tracks[name] = track
	end
	-- The engine reads its height off the rig's extents; ree swaps them, so the one upright MeshPart's Size stands in.
	local height = body.Size.Y
	local zombie: TZombie = {
		Kit = kit,
		Model = model,
		Kind = kind,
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
		Arrived = if isArriving then 0 else ARRIVAL_TIME,
		Sunk = 0,
		SinkDepth = -1,
		Dead = 0,
	}
	play(zombie, if goal then "Walk" else "Idle", 0)
	place(zombie, onGround(zombie, groundFrame(feet, zombie.Facing), CFrame.identity))
	return zombie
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
	return zombie.State == "Walk" or zombie.State == "Idle" or zombie.State == "Attack"
end

-- Still there to be hit: standing or carried, not yet dead.
function Zombies.IsAlive(zombie: TZombie): boolean
	return Zombies.IsUp(zombie) or zombie.State == "Carried"
end

-- A blow that leaves it standing: the flash.
function Zombies.Hit(zombie: TZombie, clock: number)
	zombie.HitAt = clock
end

-- Killed by a blow from `killer`: it falls as a match corpse does (EnemiesController's startRagdoll), from the pose
-- it is drawn in now, thrown by the nearest blast a move laid or knocked off its killer; `launch` (a velocity) throws
-- it whole instead, as a body batted away flies.
function Zombies.Kill(zombie: TZombie, killer: Vector3?, launch: Vector3?)
	if not Zombies.IsAlive(zombie) then return end
	local rig = rigOf(zombie.Kit, zombie.Kind)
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
	zombie.Model.PrimaryPart.Transparency = 0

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
	impacts.EmitOverkill(zombie.Data, Zombies.Chest(zombie), Zombies.Aim(zombie), from)
	zombie.State = "Burst"
	zombie.Model.Parent = nil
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

-- Turns it to face `point` and makes it swing at it.
function Zombies.Attack(zombie: TZombie, point: Vector3)
	if not Zombies.IsUp(zombie) then return end
	local flat = (point - zombie.Feet) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1e-3 then zombie.Facing = flat.Unit end
	zombie.State = "Attack"
	zombie.Since = 0
	zombie.Tracks.Attack:Play(0.1)
end

-- Goes after `point` as a match's zombie goes after its player: walks to `near` studs short of it, and within REACH
-- swings at it now and then (further off, it waits there). Only a body standing idle is sent off (one walking keeps to
-- its goal).
local REACH = 5
function Zombies.Chase(zombie: TZombie, point: Vector3, near: number)
	if zombie.State ~= "Idle" then return end
	local off = (point - zombie.Feet) * Vector3.new(1, 0, 1)
	if off.Magnitude > near + 0.5 then
		zombie.Goal = point - off.Unit * near
		zombie.State = "Walk"
		play(zombie, "Walk", 0.3)
	elseif off.Magnitude <= REACH and zombie.Since > 1.4 then
		Zombies.Attack(zombie, point)
	end
end

-- A corpse a frame on, as EnemiesController steps one: falling until it settles, lying SINK_DELAY, then going under;
-- its flash spent into ash.
local function stepCorpse(zombie: TZombie, dt: number)
	local rig = rigOf(zombie.Kit, zombie.Kind)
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
	-- fades: the body fades as it goes, as a match's floor hides it.
	local under = math.min(zombie.Sunk / (zombie.SinkDepth * Corpse.FADE_BY), 1)
	zombie.Model.PrimaryPart.Transparency = under
	highlight.FillTransparency = math.max(highlight.FillTransparency, under)
	if zombie.Sunk >= zombie.SinkDepth then
		zombie.State = "Gone"
		zombie.Model.Parent = nil
	end
end

function Zombies.Step(zombie: TZombie, dt: number, clock: number)
	local state = zombie.State
	if state == "Gone" or state == "Burst" then return end
	if state == "Corpse" then
		stepCorpse(zombie, dt)
		return
	end
	zombie.Since += dt

	if state == "Walk" and zombie.Goal then
		local to = (zombie.Goal - zombie.Feet) * Vector3.new(1, 0, 1)
		if to.Magnitude < 0.3 then
			zombie.State = "Idle"
			zombie.Since = 0
			play(zombie, "Idle", 0.35)
		else
			-- Turned toward its goal over a few frames, never in one.
			local want = to.Unit
			zombie.Facing = zombie.Facing:Lerp(want, math.min(dt * 8, 1)).Unit
			zombie.Feet += want * math.min(zombie.Speed * dt, to.Magnitude)
		end
	elseif state == "Attack" and zombie.Since > 0.9 then
		zombie.State = "Idle"
		zombie.Since = 0
		play(zombie, "Idle")
	end

	-- Placed as EnemiesController places it: on its ground frame, standing on its feet; coming in, dropped onto them
	-- and faded in, eased on the share left so it comes to rest instead of landing with a jolt.
	zombie.Arrived += dt
	local left = math.max(1 - zombie.Arrived / ARRIVAL_TIME, 0)
	zombie.Model.PrimaryPart.Transparency = left
	if state == "Carried" then
		place(zombie, onGround(zombie, CFrame.new(zombie.Feet) * zombie.Turn, zombie.Tumble))
	else
		local ground = groundFrame(zombie.Feet + UP * ARRIVAL_HEIGHT * left * left, zombie.Facing)
		place(zombie, onGround(zombie, ground, CFrame.identity))
	end

	-- The flash of a blow it stood.
	local since = clock - zombie.HitAt
	local flash = if since >= 0 and since < FLASH then 1 - since / FLASH else 0
	zombie.Highlight.FillTransparency = 1 - flash
end

return Zombies
