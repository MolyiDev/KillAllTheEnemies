-- A shop show's running, every frame (the scene's beats, its zombies, the hero, the lens): the same in the shop's live
-- scene (Stage/Show: a ViewportFrame, the effects' parts only) and in the offline film (Assets/ui/shop/show: ror, the
-- game's effects). What happens is the scene's (a bundle's scene module: its hero, zombies, beats and lens); how each
-- move plays is Moves; the hero Hero, the zombies Zombies. The lens goes as a boss scene's camera goes: through the
-- scene's keys on the game's own path (GlobalClient/Utils/cameraPath: a spline in time followed on a spring, never
-- stopping on a key), shaken, kicked and drifting as CameraController and the executions do it. Whoever runs it hands
-- in where it is drawn and with what (TSpec): nothing here reaches for a place's own modules.
local Hero = require(script.Parent:WaitForChild("Hero"))
local Moves = require(script.Parent:WaitForChild("Moves"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local Director = {}

local UP = Vector3.yAxis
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

-- What a show is run with: its scene; the world it is drawn in (Workspace, or a ViewportFrame's WorldModel) and the
-- camera moved; the frame's width over its height; the floor's picture; the clock (seconds, real time); the hero's
-- model (a copy is made), its weapon's data and the modules posing it (axeMotion, gunGrips, buildGunTool); the
-- zombies' kit (Zombies.TKit) and their enemy data by file name; the effects modules the moves draw through
-- (bullRushFx, ghostAxeFx, frenzyFx, axeFx, minotaurFx, roarPose: the game's, or Silent's) and the impacts
-- (enemyImpacts, or nil: an overkill falls as any kill); the Cores; cameraPath; the scene's blasts (blasts.List's).
export type TSpec = {
	Scene: any,
	World: Instance,
	Camera: Camera,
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
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = Vector3.new(scene.Floor.Size.X, 1, scene.Floor.Size.Y)
	floor.CFrame = CFrame.new(scene.Floor.Middle - UP * 0.5)
	floor.Color = scene.Floor.Color
	-- Not quite 1: the effects find the floor with sightCast, which looks through any part drawn as nothing (the ghost
	-- axe's rectangle stood at the caster's hips until it fell). Drawn, 0.999 is nothing either.
	floor.Transparency = 0.999
	floor.Parent = arena
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = spec.FloorPicture
	decal.Color3 = scene.Floor.Tint
	decal.Parent = floor
	local cast = Instance.new("Folder")
	cast.Name = "Cast"
	cast.Parent = spec.World

	local modules = spec.HeroModules
	local gun = spec.Gun
	local hero = Hero.New(cast, spec.HeroModel, gun, modules)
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
	}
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

	local beats = {}
	for _, beat in scene.Beats do
		table.insert(beats, Moves[beat.Move](show, beat))
	end
	local entered = {}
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
		if impacts then impacts.BeginFrame() end

		-- What the fight's effects left is let go at the scene's Clear (its header says why).
		if not isCleared and scene.Clear and t >= scene.Clear then
			isCleared = true
			for _, item in spec.World:GetDescendants() do
				if item:IsA("ParticleEmitter") then item:Clear() end
			end
		end

		-- The zombies enter when their time comes.
		for index, entry in scene.Zombies do
			if entered[index] or t < (entry.Delay or 0) then continue end
			entered[index] = true
			local data = spec.EnemyData(entry.Data or "Basic")
			local facing = entry.Face or ((entry.Goal or show.Feet) - entry.At)
			show.Zombies[index] = Zombies.New(
				spec.Kit,
				cast,
				entry.Kind or "Walker",
				data,
				entry.At,
				facing,
				entry.Goal,
				entry.Speed,
				(entry.Delay or 0) > 0
			)
		end

		-- The hero: at rest where it stands, unless a beat has the body; the weapon's motion always runs.
		local pose = Hero.Rest(show.Feet, show.Way, show.Size)
		pose.Chest = math.sin(t * 2.1) * 0.015
		show.MotionRate = 1
		for _, step in beats do
			step(t, dt, pose)
		end
		modules.axeMotion.Step(hero.Motion, dt * show.MotionRate)
		Hero.Pose(hero, pose, dt)
		for index, zombie in show.Zombies do
			local entry = scene.Zombies[index]
			if entry.Chase ~= false then Zombies.Chase(zombie, show.Feet, entry.Near or 3.5 * show.Size) end
			Zombies.Step(zombie, dt, t)
		end

		-- The weapon's own light, as AxeController draws it.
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

		local scale = if frame > 0 then dt / frame else 1
		show.Fx.bullRushFx.Step(dt, scale)
		show.Fx.ghostAxeFx.Step(dt, scale)
		show.Fx.frenzyFx.Step(dt, scale)
		axeFx.Step(scale)

		-- The lens on its path by the scene's clock; its layers on the wall's (a stopped blow still rattles).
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

return Director
