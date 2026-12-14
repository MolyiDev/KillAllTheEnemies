-- A shop show's running, every frame (the scene's beats, its zombies, the hero, the lens): the same in the shop's live
-- scene (Stage/Show: a ViewportFrame, the effects' parts only) and in the offline film (Assets/ui/shop/show: ror, the
-- game's effects). What happens is the scene's (a bundle's scene module: its hero, zombies, beats and lens); how each
-- move plays is Moves; the hero Hero, the zombies Zombies. The lens goes as a boss scene's camera goes: through the
-- scene's keys on the game's own path (GlobalClient/Utils/cameraPath: a spline in time followed on a spring, never
-- stopping on a key), shaken, kicked and drifting as CameraController and the executions do it. Whoever runs it hands
-- in where it is drawn and with what (TSpec): nothing here reaches for a place's own modules.
local BogMoves = require(script.Parent:WaitForChild("BogMoves"))
local GargoyleMoves = require(script.Parent:WaitForChild("GargoyleMoves"))
local Hero = require(script.Parent:WaitForChild("Hero"))
local LichMoves = require(script.Parent:WaitForChild("LichMoves"))
local Moves = require(script.Parent:WaitForChild("Moves"))
local Routes = require(script.Parent:WaitForChild("Routes"))
local WitchMoves = require(script.Parent:WaitForChild("WitchMoves"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local Director = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- The crowd as the match keeps it (enemiesUpdate): two standing bodies keep apart by the one's width (its
-- CollisionSize's widest), the other's half width and GAP, each pushed out at PUSH a second of what overlaps, never
-- faster than MOST studs a second (a body come down through a hatch onto another shuffles off it, never jolts); one
-- whose feet are over ABOVE of the shorter's height past the other's is not in its way yet; a body keeps HERO studs
-- past its own half depth off the hero (scaled with it) unless the hero is LIFTED that far up.
local Crowd = table.freeze({
	GAP = 1,
	PUSH = 10,
	MOST = 8,
	ABOVE = 0.8,
	HERO = 2,
	LIFTED = 2,
	-- A body with no CollisionSize (the stand-in's data has one) is taken as a Mummy's.
	WIDTH = 2,
	DEPTH = 1.4,
})
-- A step's foot stands this far to its side of the middle of the feet (an avatar's).
local FOOT_SIDE = 0.5
-- keepApart's lists, refilled each frame: the bodies it moves, their widths and half depths, and their pushes.
local standing: { any } = {}
local widths: { number } = {}
local halfDepths: { number } = {}
local pushes: { Vector3 } = {}
-- The layers laid on the view, on real time (Assets/models/Bosses/execution_variants.py's, from CameraController and
-- BossController): a shake's wobble SHAKE_POS studs a unit of it (SHAKE_ROLL radians of roll), SHAKE_SWINGS swings
-- over its seconds, the sum held to SHAKE_MOST; a kick's spring (KICK_HZ radians a second, KICK_DAMPING), pushed by
-- KICK_SIDE of it sideways and rolled KICK_ROLL; the drift's DRIFT_DEGREES of slow wander.
local Lens = table.freeze({
	SHAKE_POS = 0.5,
	SHAKE_ROLL = math.rad(0.05),
	SHAKE_SWINGS = 3,
	SHAKE_MOST = 4,
	KICK_HZ = 14,
	KICK_DAMPING = 0.5,
	KICK_SIDE = 0.6,
	KICK_ROLL = 0.35,
	DRIFT_DEGREES = 0.35,
	-- A move's Shake(amount) as a scene beat's preset: its size, seconds and kick (studs at the peak), at amount 1.
	SHAKE = 2.4,
	SHAKE_SECONDS = 0.25,
	SHAKE_SECONDS_LEAST = 0.18,
	KICK = 0.3,
})

-- A scene's lens key ({ At, Look, Distance, Height, Turn, Fov? }: what it looks at, from how far, how high over that,
-- turned how far round it from straight on) as the path's key.
local function shotKey(key)
	local eye = key.Look + Vector3.new(math.sin(key.Turn) * key.Distance, key.Height, math.cos(key.Turn) * key.Distance)
	return { Time = key.At, Eye = eye, Look = key.Look, Fov = key.Fov or 30, Roll = key.Roll or 0 }
end

-- The standing bodies pushed out of each other and off the hero (`feet`, its size `scale`, `lift` over the floor), as
-- the match's crowd collides: never one inside another. One carried or held by an effect is left where it is; a body
-- pushed near the end of its walk takes the push into its goal, or it would walk back into the one it was pushed off
-- forever.
local function keepApart(zombies: { any }, feet: Vector3, scale: number, lift: number, dt: number)
	if dt <= 0 then return end
	local isUp = Zombies.IsUp
	local count = 0
	for _, zombie in zombies do
		-- One coming down a hatch is taken in once its feet are lower than it is tall: the one under it starts off
		-- before it lands, as no two bodies of the match ever share a spot.
		local isNear = zombie.IsLanded or zombie.Over < zombie.Height
		-- One still climbing out of the floor is not up yet (Zombies.LANDED_AFTER).
		if not isNear or zombie.Driver or not isUp(zombie) then continue end
		count += 1
		standing[count] = zombie
		-- Its footprint as the match's spawn reads it (its data's CollisionSize).
		local size = if zombie.Data then zombie.Data.CollisionSize else nil
		widths[count] = if size then math.max(size.X, size.Z) else Crowd.WIDTH
		halfDepths[count] = (if size then size.Z else Crowd.DEPTH) / 2
		pushes[count] = Vector3.zero
	end

	local share = 1 - math.exp(-Crowd.PUSH * dt)
	local isHeroDown = lift < Crowd.LIFTED * scale
	local heroGap = Crowd.HERO * scale
	for i = 1, count do
		local a = standing[i]
		local feetA, overA, heightA, widthA = a.Feet, a.Over, a.Height, widths[i]
		for j = i + 1, count do
			local b = standing[j]
			if math.abs(overA - b.Over) > math.min(heightA, b.Height) * Crowd.ABOVE then continue end
			local off = (feetA - b.Feet) * FLAT
			-- Each side's reach is its width and the other's half (enemiesUpdate's contact): the pair's is their mean.
			local apart = (widthA + widths[j]) * 0.75 + Crowd.GAP
			local distance = off.Magnitude
			if distance >= apart then continue end
			-- Two on one spot go apart along any way that is theirs alone.
			local way = if distance > 1e-3 then off / distance else Vector3.new(math.cos(i + j), 0, math.sin(i + j))
			local push = way * ((apart - distance) * share * 0.5)
			pushes[i] += push
			pushes[j] -= push
		end
		if not isHeroDown then continue end
		local off = (feetA - feet) * FLAT
		local apart = halfDepths[i] + heroGap
		local distance = off.Magnitude
		if distance < apart and distance > 1e-3 then
			pushes[i] += off / distance * ((apart - distance) * share)
		end
	end

	local most = Crowd.MOST * dt
	for i = 1, count do
		local push = pushes[i]
		local size = push.Magnitude
		if size < 1e-4 then continue end
		if size > most then
			push *= most / size
		end
		local zombie = standing[i]
		zombie.Feet += push
		local goal = zombie.Goal
		if goal and ((goal - zombie.Feet) * FLAT).Magnitude < widths[i] * 1.5 + Crowd.GAP then
			zombie.Goal = goal + push
		end
	end
	-- Let go of: the show's bodies are never held past the frame.
	table.clear(standing)
end

-- What a show is run with: its scene; the world it is drawn in (Workspace, or a ViewportFrame's WorldModel) and the
-- camera moved; the frame's width over its height; the floor's picture; the clock (seconds, real time); the hero's
-- model (a copy is made), its weapon's data and the modules posing it (axeMotion, gunGrips, buildGunTool); the
-- zombies' kit (Zombies.TKit) and their enemy data by file name; the effects modules the moves draw through
-- (bullRushFx, ghostAxeFx, frenzyFx, axeFx, minotaurFx, roarPose; the Lich's lichFx, doomFx, skullFx, graspFx,
-- corpseLanceFx, bonePileFx, doomsdayFx, doomRayFx: the game's, or Silent's) and the impacts
-- (enemyImpacts, or nil: an overkill falls as any kill); the Cores; cameraPath; the scene's blasts (blasts.List's).
-- A show played in the world (the lobby's theatre) stands on the place's own floor (IsStaged false: no stage of its
-- own), its effects stepped by the place (IsFxStepped: the lobby's controllers step the same modules every frame),
-- the floor found with FloorParams; it moves no camera unless it is handed one, voices its beats through Cue (kind
-- "Ability": Sounds.Abilities' name; "Flask": Sounds.Guns.PoisonFlask's; "Axe": a bag of Sounds.Guns.DoubleAxe) and
-- draws a landing through Landed.
export type TSpec = {
	Scene: any,
	World: Instance,
	Camera: Camera?,
	Aspect: number,
	FloorPicture: string,
	Now: () -> number,
	HeroModel: Model,
	Gun: any,
	HeroModules: { [string]: any },
	Kit: Zombies.TKit,
	EnemyData: (name: string) -> any,
	Fx: { [string]: any },
	Impacts: any?,
	Cores: { [string]: any },
	CameraPath: any,
	Blasts: any,
	IsStaged: boolean?,
	IsFxStepped: boolean?,
	FloorParams: RaycastParams?,
	Cue: ((kind: string, name: string, at: Vector3, volume: number?) -> ())?,
	Landed: ((at: Vector3, size: number) -> ())?,
	-- A foot of the hero's put down on the floor at `at` going `way` ("Walk", "Run", or "Skid" for a hoof pawing it), and
	-- a loop of Sounds.Abilities' `name` started on `part` (the caller's to fade and destroy): a world show's.
	Stepped: ((at: Vector3, gait: string, way: Vector3) -> ())?,
	Loop: ((name: string, part: BasePart) -> Sound?)?,
	-- The abilities' data the moves deal by (the Lich's GraveGrasp, CorpseLance, Doomsday), and whether the show is
	-- heard now (a world show's toggle: a hook the effects voice themselves is let through only then).
	Abilities: { [string]: any }?,
	IsHeard: (() -> boolean)?,
}

-- The show set up in `spec.World`: the stage, the hero, the beats, the lens on its first key. Returns the show the
-- moves are handed (Moves' header), the arena (the floor the effects look for), and the step to call once a frame.
function Director.New(spec: TSpec): (any, Model, () -> ())
	local scene = spec.Scene
	local now = spec.Now
	local cameraPath = spec.CameraPath
	local camera = spec.Camera

	-- The stage: a stud floor fading out at its rim (a Decal on a part drawn as nothing, so it has no edge) in the
	-- Arena, where the effects find the floor.
	local arena = Instance.new("Model")
	arena.Name = "Arena"
	arena.Parent = spec.World
	if spec.IsStaged ~= false then
		local floor = Instance.new("Part")
		floor.Name = "Floor"
		floor.Anchored = true
		floor.Size = Vector3.new(scene.Floor.Size.X, 1, scene.Floor.Size.Y)
		floor.CFrame = CFrame.new(scene.Floor.Middle - UP * 0.5)
		floor.Color = scene.Floor.Color
		-- Not quite 1: the effects find the floor with sightCast, which looks through any part drawn as nothing (the
		-- ghost axe's rectangle stood at the caster's hips until it fell). Drawn, 0.999 is nothing either.
		floor.Transparency = 0.999
		floor.Parent = arena
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Top
		decal.Texture = spec.FloorPicture
		decal.Color3 = scene.Floor.Tint
		decal.Parent = floor
	end
	local cast = Instance.new("Folder")
	cast.Name = "Cast"
	cast.Parent = spec.World

	local modules = spec.HeroModules
	local gun = spec.Gun
	local hero = Hero.New(cast, spec.HeroModel, gun, modules)
	hero.ArmsIn = scene.Hero.ArmsIn == true
	local impacts = spec.Impacts
	local axeFx = spec.Fx.axeFx

	-- The show every move is handed (Moves' header).
	local show = {
		Hero = hero,
		HeroModule = Hero,
		Zombies = {},
		ZombiesModule = Zombies,
		Impacts = impacts,
		Gun = gun,
		Fx = spec.Fx,
		Cores = spec.Cores,
		Blasts = spec.Blasts,
		Feet = scene.Hero.At,
		Way = scene.Hero.Way.Unit,
		Size = scene.Hero.Scale,
		BaseSize = scene.Hero.Scale,
		FloorColor = scene.Floor.Color,
		Clock = 0,
		-- How fast the weapon's swing plays this frame (a move slows it: Frenzy's raise through its leap).
		MotionRate = 1,
		-- The floor's height and how the effects find it (Moves' slam).
		FloorY = scene.Floor.Middle.Y,
		FloorParams = spec.FloorParams,
		-- The caster ids its beats drew under and each answer it gave (Routes; Director.Clear lets them go).
		Ids = {},
		Routed = {},
		Scene = scene,
		-- The id the scene's caster draws under (a world show's negative, Routes), each zombie's body id (negative,
		-- by its place in the scene) and the zombie of each, and a pile of bones' id (LichMoves).
		CasterId = scene.CasterId or 1,
		ZombieOf = {},
		BodyId = function(index: number): number
			return -1000 - index
		end,
		PileId = function(index: number): number
			return -5000 - index
		end,
		Abilities = spec.Abilities or {},
		IsHeard = spec.IsHeard or function()
			return true
		end,
	}
	local cue, landed = spec.Cue, spec.Landed
	-- `volume` scales the take's own (a smaller blow of a sound made for a bigger one).
	function show.Cue(kind: string, name: string, at: Vector3, volume: number?)
		if cue then cue(kind, name, at, volume) end
	end
	-- Something came down on the floor at `at` (the hero's drop): the world show's dust and thud.
	function show.Landed(at: Vector3, size: number)
		if landed then landed(at, size) end
	end
	-- The hero's foot `side` (1 its right, -1 its left) put down on the floor where the pose stands it.
	local stepped, loop = spec.Stepped, spec.Loop
	function show.Step(pose: Hero.TPose, side: number, gait: string)
		if not stepped then return end
		local way = pose.Way * FLAT
		way = if way.Magnitude > 1e-3 then way.Unit else -Vector3.zAxis
		stepped(pose.At + way:Cross(UP) * (side * FOOT_SIDE * pose.Scale), gait, way)
	end
	-- A loop of Sounds.Abilities' `name` on `part`, or nil where the show plays no sound (the card, the film).
	function show.Loop(name: string, part: BasePart): Sound?
		return if loop then loop(name, part) else nil
	end
	function show.On(module: any, field: string, id: number, answer: (...any) -> ...any)
		show.Ids[id] = true
		table.insert(show.Routed, { Module = module, Field = field, Id = id, Answer = answer })
		Routes.On(module, field, id, answer)
	end
	function show.Hook(module: any, field: string, handler: (own: any, ...any) -> boolean)
		Routes.Hook(module, field, show, handler)
	end
	local shakes, kick, kickSpeed, kicks = {}, Vector2.zero, Vector2.zero, 0
	local stopFor, slowFor, slowRate = 0, 0, 1
	local started = now()
	-- The kick's spring asked for in peak studs (CameraController.RecoilPeakPerImpulse).
	local root = math.sqrt(1 - Lens.KICK_DAMPING ^ 2)
	local kickPeak = math.exp(-Lens.KICK_DAMPING / root * math.atan2(root, Lens.KICK_DAMPING)) / (Lens.KICK_HZ * root)
	function show.Shake(amount: number)
		local seconds = Lens.SHAKE_SECONDS_LEAST + Lens.SHAKE_SECONDS * amount
		table.insert(shakes, {
			At = now() - started,
			Size = Lens.SHAKE * amount,
			Rate = Lens.SHAKE_SWINGS / seconds,
			Seconds = seconds,
			Seed = 97.3 * (#shakes + 1),
		})
		kicks += 1
		local impulse = Lens.KICK * amount / kickPeak
		local side = if kicks % 2 == 0 then -1 else 1
		kickSpeed += Vector2.new(impulse * Lens.KICK_SIDE * side, -impulse)
	end
	function show.Stop(seconds: number)
		stopFor = math.max(stopFor, seconds)
	end
	function show.Slow(seconds: number, rate: number)
		slowFor, slowRate = seconds, rate
	end

	-- Each class's moves; a move named in more than one is the class's own.
	local classMoves = if scene.Class == "Lich"
		then LichMoves
		elseif scene.Class == "Gargoyle" then GargoyleMoves
		elseif scene.Class == "BogMonster" then BogMoves
		elseif scene.Class == "Witch" then WitchMoves
		else Moves
	if classMoves.Begin then classMoves.Begin(show) end
	local beats = {}
	for _, beat in scene.Beats do
		local move = classMoves[beat.Move] or Moves[beat.Move]
		table.insert(beats, move(show, beat))
	end
	local entered = {}
	-- When each body comes in and its data: one climbing out of the floor starts its climb early by all but
	-- Zombies.LANDED_AFTER of it, so it is on its feet when the scene's moves were timed for (the 0.5 s drop it came
	-- in by).
	local enterAt, enemyData = {}, {}
	for index, entry in scene.Zombies do
		local data = spec.EnemyData(entry.Data or "Basic")
		local delay = entry.Delay or 0
		local rise = if delay > 0 and not spec.Kit.Fall then data.RiseSeconds else nil
		local lead = if rise then math.max(rise - Zombies.LANDED_AFTER, 0) else 0
		enemyData[index] = data
		enterAt[index] = delay - lead
	end
	local isCleared = false

	local keys = {}
	for index, key in scene.Lens do
		keys[index] = shotKey(key)
	end
	local path = cameraPath.new({ keys })
	local view = cameraPath.From(keys[1].Eye, keys[1].Look, keys[1].Fov, keys[1].Time)
	local last = 0
	local function frameStep()
		local wall = now() - started
		local frame = math.min(wall - last, 1 / 15)
		last = wall
		local dt = frame
		if stopFor > 0 then
			local stopped = math.min(stopFor, dt)
			stopFor -= stopped
			dt -= stopped
		end
		if slowFor > 0 then
			slowFor -= dt
			dt *= slowRate
		end
		show.Clock += dt
		local t = show.Clock
		if impacts and not spec.IsFxStepped then impacts.BeginFrame() end

		-- What the fight's effects left is let go at the scene's Clear (its header says why).
		if not isCleared and scene.Clear and t >= scene.Clear then
			isCleared = true
			for _, item in spec.World:GetDescendants() do
				if item:IsA("ParticleEmitter") then item:Clear() end
			end
		end

		-- The zombies enter when their time comes.
		for index, entry in scene.Zombies do
			if entered[index] or t < enterAt[index] then continue end
			entered[index] = true
			local facing = entry.Face or ((entry.Goal or show.Feet) - entry.At)
			local zombie = Zombies.New(
				spec.Kit,
				cast,
				entry.Kind or "Mummy",
				enemyData[index],
				entry.At,
				facing,
				entry.Goal,
				entry.Speed,
				(entry.Delay or 0) > 0
			)
			-- One whose climb began before the scene did comes in that far through it.
			Zombies.Risen(zombie, t - enterAt[index])
			zombie.Id = show.BodyId(index)
			show.Zombies[index] = zombie
			show.ZombieOf[zombie.Id] = zombie
		end

		-- The hero: at rest where it stands, unless a beat has the body; the weapon's motion always runs.
		local pose = Hero.Rest(show.Feet, show.Way, show.Size)
		pose.Chest = math.sin(t * 2.1) * 0.015
		pose.Glide = if scene.Hero.Glide then 1 else 0
		show.MotionRate = 1
		for _, step in beats do
			step(t, dt, pose)
		end
		Hero.StepWeapon(hero, dt * show.MotionRate)
		Hero.Pose(hero, pose, dt)
		if classMoves == GargoyleMoves then GargoyleMoves.StepWings(show) end
		keepApart(show.Zombies, show.Feet, show.Size, pose.Lift, dt)
		for index, zombie in show.Zombies do
			local entry = scene.Zombies[index]
			-- One that keeps off the hero (Chase false) turns on it from ChaseAt, never left standing at its goal.
			local isChasing = entry.Chase ~= false or (entry.ChaseAt ~= nil and t >= entry.ChaseAt)
			-- A move can send it at something else (a Gargoyle's statue it bites: Prey, PreyNear).
			local prey = zombie.Prey
			if prey then
				Zombies.Chase(zombie, prey, zombie.PreyNear or 4)
			elseif isChasing then
				Zombies.Chase(zombie, show.Feet, entry.Near or 3.5 * show.Size)
			end
			Zombies.Step(zombie, dt, t)
		end

		-- The weapon's own light, as AxeController draws it.
		if axeFx and gun.Hold == "Axe" then
			local headAt = -modules.axeMotion.Tune.HEAD
			local palm = hero.Palm
			axeFx.Edges(hero.Model, hero.Host, {
				palm + Vector3.new(0, 0.9, headAt),
				palm + Vector3.new(0, 1.9, headAt),
				palm + Vector3.new(0, -0.9, headAt),
				palm + Vector3.new(0, -1.9, headAt),
			}, modules.axeMotion.IsCutting(hero.Motion))
			axeFx.Head(
				hero.Model,
				hero.Host,
				CFrame.new(palm + Vector3.new(0, 0, headAt)),
				Vector3.new(0.5, 3.6, 3.2),
				false
			)
		end

		if not spec.IsFxStepped then
			local scale = if frame > 0 then dt / frame else 1
			if show.Fx.bullRushFx then
				show.Fx.bullRushFx.Step(dt, scale)
				show.Fx.ghostAxeFx.Step(dt, scale)
				show.Fx.frenzyFx.Step(dt, scale)
				axeFx.Step(scale)
			end
			if show.Fx.lichFx then LichMoves.StepFx(show, dt, scale) end
			if show.Fx.statueFx then GargoyleMoves.StepFx(show, dt, scale) end
			if show.Fx.podFx then BogMoves.StepFx(show, dt, scale) end
			if show.Fx.rideFx then WitchMoves.StepFx(show, dt, scale) end
		end

		-- The lens on its path by the scene's clock; its layers on the wall's (a stopped blow still rattles).
		if not camera then return end
		cameraPath.Step(path, view, math.max(t, keys[1].Time))
		kickSpeed += (-kick * Lens.KICK_HZ ^ 2 - kickSpeed * (2 * Lens.KICK_DAMPING * Lens.KICK_HZ)) * frame
		kick += kickSpeed * frame
		local wobble, roll, total = Vector3.zero, 0, 0
		for _, shake in shakes do
			local since = wall - shake.At
			if since < 0 or since >= shake.Seconds then continue end
			local size = shake.Size * (1 - since / shake.Seconds)
			local x = wall * shake.Rate
			total += size
			wobble += Vector3.new(
				math.noise(x, shake.Seed, 4),
				math.noise(x, shake.Seed, 5),
				math.noise(x, shake.Seed, 6)
			) * (2 * Lens.SHAKE_POS * size)
			roll += math.noise(x, shake.Seed, 3) * 2 * Lens.SHAKE_ROLL * size
		end
		if total > Lens.SHAKE_MOST then
			wobble *= Lens.SHAKE_MOST / total
			roll *= Lens.SHAKE_MOST / total
		end
		camera.FieldOfView = view.Fov
		-- Turned so what it looks at stands where the card keeps its picture (scene.FocusX across the film).
		local tanHalf = math.tan(math.rad(view.Fov / 2))
		local aside = math.atan(((scene.FocusX or 0.5) - 0.5) * 2 * tanHalf * spec.Aspect)
		-- The drift wanders on no period: it is let go before the film's closing loop (scene.Loop), which must join up.
		local loopFrom = if scene.Loop then scene.Loop.From else math.huge
		local drift = math.rad(Lens.DRIFT_DEGREES) * math.clamp(loopFrom - 0.6 - t, 0, 1)
		local seen = CFrame.lookAt(view.Eye, view.Look)
			* CFrame.Angles(0, 0, view.Roll)
			* CFrame.Angles(0, aside, 0)
			* CFrame.Angles(math.noise(wall * 0.7, 1.3) * drift, math.noise(wall * 0.6, 7.1) * drift, 0)
		seen = seen * CFrame.new(kick.X, kick.Y, 0) * CFrame.Angles(0, 0, kick.X * Lens.KICK_ROLL)
		camera.CFrame = seen * CFrame.new(wobble) * CFrame.Angles(0, 0, roll)
	end

	-- The first frame is drawn before the first step: everything is placed once now.
	frameStep()

	return show, arena, frameStep
end

-- A show's beats let go: each caster id's routes, and whatever of theirs its effects modules still draw (a show cut
-- short mid-move). The show's world is its runner's to destroy.
function Director.Clear(show)
	-- What the moves let go of first, while their hooks still hold: a broom put away sounds its going through them, and
	-- let go after them it went to the place's own handler, heard with the theatre's sound off.
	if show.Fx.lichFx then LichMoves.Clear(show) end
	if show.Fx.statueFx then GargoyleMoves.Clear(show) end
	if show.Fx.podFx then BogMoves.Clear(show) end
	if show.Fx.rideFx then WitchMoves.Clear(show) end
	for _, route in show.Routed do
		Routes.Off(route.Module, route.Field, route.Id, route.Answer)
	end
	table.clear(show.Routed)
	Routes.Unhook(show)
	for _, name in { "bullRushFx", "ghostAxeFx", "frenzyFx" } do
		local module = show.Fx[name]
		local drop = if module then module.Drop else nil
		if not drop then continue end
		for id in show.Ids do
			drop(id)
		end
	end
end

return Director
