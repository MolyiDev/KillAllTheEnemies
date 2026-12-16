-- The moves a show's hero plays, each one of a scene's beats: Moves[beat.Move](show, beat) makes a step, called every
-- frame with the scene's clock and the hero's pose to set while the move has the body. Each draws through the game's
-- own effects modules on the game's own numbers (the Cores), as the caster's client would, and deals with the
-- zombies as the server would (who is caught, thrown, burst).
--
-- A new move: one function here taking (show, beat) and returning step(t, dt, pose): boolean (true while it has the
-- body). The Director calls every step every frame in the scene's beat order and reads no return: a later beat's
-- pose wins, and a step that returns early skips the rest of itself only (a Doomsday that returned once its body was
-- done never told its last guard to die). `show` carries Hero, Zombies, Impacts, Fx (the effects modules), Cores, the Shake / Stop of the lens and
-- the clock, and Feet / Way, where the hero stands and faces between moves (a move that moves it leaves them there).
-- An effects module's callback (its OnLanded) is set through show.On, keyed by the beat's caster id: in the lobby the
-- game's own kinds hold the same module's callback for the players' casts. A sound is show.Cue (a world show's: the
-- card plays none).
local Keys = require(script.Parent:WaitForChild("Keys"))

local Moves = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- The game's own numbers where they live in a client kind no show can require: BullRush's heap (a body is brought
-- onto it over CATCH_SECONDS and flies to the clump THROW_RISE up, tumbling THROW_TURNS), the blasts GhostAxe and
-- Frenzy lay where they land (what they kill is thrown out of them: EnemiesController's ragdoll).
local Game = table.freeze({
	CATCH_SECONDS = 0.14,
	THROW_RISE = 4.5,
	THROW_TURNS = 1,
	GHOST_BLASTS = 3,
	GHOST_BLAST_UNDER = 3,
	FRENZY_BLAST_UNDER = 2,
	-- The ghost axe's rise burst, thrown where the flourish's axe bites into the floor.
	BITE = {
		Pool = NumberRange.new(1, 1),
		Slit = NumberRange.new(2, 3),
		Bars = NumberRange.new(5, 7),
		Embers = NumberRange.new(10, 14),
		Shade = NumberRange.new(4, 6),
	},
	-- The flourish's plant on the floor (minotaurFx.Blow, the Lich's staff's numbers): its reach at an avatar's size
	-- and the bricks it throws.
	PLANT_RADIUS = 3.5,
	PLANT_BRICKS = 8,
	-- Seconds after the slam's press its crack still deals (it runs its fissure's length after the head lands).
	SLAM_DEALS = 0.7,
	-- Seconds into axeMotion's slam keys where the axe towers highest, tipping back (its key at 0.265): Frenzy's leap
	-- plays the raise up to here slowed across the flight, then the blow at the game's own speed.
	SLAM_RAISED = 0.265,
})

local function flat(v: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 1e-3 then f.Unit else -Vector3.zAxis
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- A crouch on rigid R6 legs: each leg's angle off upright that sinks the hips `drop` with the feet on the floor.
local function crouch(drop: number): number
	return math.acos(math.clamp((2 - drop) / 2, -1, 1))
end

local function lerpWay(from: Vector3, to: Vector3, share: number): Vector3
	return flat(from:Lerp(to, smooth(share)))
end

-- ============================== The way in ==============================

-- In from over the stage (the theatre's case: down through a hatch in its ceiling), held up there until beat.At, then
-- falling beat.Height onto the hero's feet under beat.Gravity, landing in a deep crouch (the jolt, show.Landed's dust
-- and thud) and rising out of it over beat.Hold seconds.
function Moves.Drop(show, beat)
	local height = beat.Height or 16
	local seconds = math.sqrt(2 * height / (beat.Gravity or 120))
	local landAt = beat.At + seconds
	local isLanded = false

	return function(t: number, _, pose)
		if t > landAt + (beat.Hold or 0.8) then return false end
		pose.At = show.Feet
		pose.Way = show.Way
		if t < landAt then
			local share = math.max(t - beat.At, 0) / seconds
			pose.Lift = height * (1 - share * share)
			-- Arms out for the fall, the legs a little apart, the tail up.
			pose.Right = Vector2.new(0.3, 0.22)
			pose.Left = Vector2.new(-0.2, 0.22)
			pose.Lean = -0.08
			pose.HeadPitch = -0.2
			pose.Tail = 1
			return true
		end
		if not isLanded then
			isLanded = true
			show.Landed(show.Feet, show.Size * 1.6)
			show.Shake(0.9)
			show.Stop(0.07)
			show.HeroModule.Kick(show.Hero, 1.1)
		end
		local since = t - landAt
		local rise = smooth((since - 0.12) / 0.5)
		local drop = 0.9 * (1 - rise) + 0.05
		local a = crouch(drop)
		pose.Drop = drop
		pose.Right = Vector2.new(a * (1 - rise) + 0.1 * rise, 0.14)
		pose.Left = Vector2.new(-a * 0.7 * (1 - rise) - 0.1 * rise, 0.14)
		pose.Lean = 0.32 * (1 - rise)
		pose.HeadPitch = -0.25 * (1 - rise)
		pose.Chest = -0.08 * rise
		return true
	end
end

-- ============================== Bull Rush ==============================

-- Head down from beat.From toward beat.To for beat.Seconds on BullRushCore's pace, braking into its end; every standing
-- zombie the heap's box meets rides the horns where the game piles it (bullRushFx.HeapFrame); at the end the heap is
-- thrown into its clump ahead and the charger roars, its shockwave tossing what stands round it.
function Moves.Rush(show, beat)
	local fx, core = show.Fx.bullRushFx, show.Cores.BullRushCore
	local tune = core.Tune
	local hero, zombies = show.Hero, show.Zombies
	local roarPose = show.Fx.roarPose
	local id = beat.Id or 1
	local size = show.Size
	local halfWidth = 4 * size
	local way = flat(beat.To - beat.From)
	local length = ((beat.To - beat.From) * FLAT).Magnitude
	local seconds = beat.Seconds or 1.2
	-- The game charges at 40 studs a second for 2 s; a show runs the way it is given, at the pace's shape.
	local speed = length / (seconds * 0.82)
	local start = beat.At
	local heap, thrownAt, clump, lefts = {}, nil, nil, {}
	local roarSeconds = beat.Roar or 1.2
	local isStarted, isBraking, isDone = false, false, false
	local ran, feet = 0, beat.From
	-- The hoof's scrapes in the wind-up and the run's footfalls counted so far (each one heard once).
	local pawed, strides = 0, 0

	show.On(fx, "OnLanded", id, function(_, landedAt: Vector3, radius: number, isSlam: boolean)
		show.Cue("Ability", if isSlam then "BullRushCrash" else "BullRushDump", landedAt)
		for _, zombie in zombies do
			if not show.ZombiesModule.IsUp(zombie) then continue end
			local off = (zombie.Feet - landedAt) * FLAT
			if off.Magnitude > radius + 1 then continue end
			local out = if off.Magnitude > 1e-3 then off.Unit else way
			local toss = if isSlam then tune.SLAM_TOSS else tune.ROAR_TOSS
			show.ZombiesModule.Kill(zombie, landedAt, out * 9 + UP * toss * 0.6)
		end
		show.Shake(0.7)
	end)

	return function(t: number, dt: number, pose)
		if t < start - 0.6 then return false end
		local age = t - start
		local roarAt = start + seconds
		if thrownAt and t > roarAt + roarSeconds then return false end
		pose.At = feet
		pose.Way = way
		if t < start then
			-- The wind-up: head lowered, a hoof pawing the floor.
			local u = smooth((t - (start - 0.6)) / 0.6)
			pose.Lean = 0.2 * u
			pose.HeadPitch = -0.35 * u
			pose.Drop = 0.25 * u
			pose.Right = Vector2.new(-0.45 * u * math.abs(math.sin(t * 9)), 0.08)
			pose.Left = Vector2.new(0.25 * u, 0.08)
			-- The hoof drawn back along the floor each time it comes down.
			local paws = math.floor(t * 9 / math.pi)
			if paws > pawed then
				if pawed > 0 and u > 0.2 then show.Step(pose, 1, "Skid") end
				pawed = paws
			end
			return true
		end

		local isCharging = not thrownAt
		if isCharging then
			ran += speed * core.Pace(age, seconds, tune.BRAKE_SECONDS) * dt
			feet = beat.From + way * math.min(ran, length)
			pose.At = feet
		end
		if not isStarted then
			isStarted = true
			fx.Start(id, hero.Root, hero.Head, hero.Torso, way, halfWidth, size)
			show.Cue("Ability", "BullRushCharge", hero.Root.Position)
		end
		if isCharging and not isBraking and core.IsBraking(age, seconds, tune.BRAKE_SECONDS) then
			isBraking = true
			fx.Brake(id)
			show.Cue("Ability", "BullRushBrake", hero.Root.Position)
		end
		if isCharging then
			-- The server's catch: what the box ahead meets rides the heap.
			for _, zombie in zombies do
				if not show.ZombiesModule.IsUp(zombie) or #heap >= (beat.HeapMost or 8) then continue end
				local off = zombie.Feet - feet
				local along, across = off:Dot(way), math.abs(off:Dot(Vector3.new(-way.Z, 0, way.X)))
				if along < -0.5 or along > tune.CATCH_AHEAD * size + speed * tune.LEAD_SECONDS then continue end
				if across > halfWidth + 1 then continue end
				table.insert(heap, zombie)
				zombie.Slot = #heap
				zombie.CaughtFrom = show.ZombiesModule.GroundFrame(zombie.Feet, zombie.Facing)
				zombie.CaughtAt = t
				if #heap % 2 == 1 then
					fx.Gore(zombie.Feet + UP * 2.5, way)
					show.Cue("Ability", "BullRushGore", zombie.Feet)
				end
				-- No hit-stop a body: a heap of them stuttered the charge.
				show.Shake(0.25)
				show.HeroModule.Kick(hero, 0.5)
			end
		end
		if not thrownAt and age >= seconds then
			thrownAt = t
			clump = feet + way * core.DumpAhead(#heap, halfWidth, size)
			fx.End(id, clump, #heap, tune.DUMP_SECONDS, false, feet, core.ShockRadius(core.END_TIME, size), way)
			show.Cue("Ability", "BullRushRoar", hero.Root.Position)
		end

		for index, zombie in heap do
			if zombie.State ~= "Carried" and not show.ZombiesModule.IsUp(zombie) then continue end
			local riding = fx.HeapFrame(index, feet, way, halfWidth, size, show.Clock)
			local ground = riding
			if thrownAt then
				lefts[index] = lefts[index] or riding
				local share = math.clamp((t - thrownAt) / tune.DUMP_SECONDS, 0, 1)
				local x, z = core.ClumpSpot(index)
				local to = clump + Vector3.new(x, 0, z)
				-- Off the horns to its place in the clump on an arc, head over heels about its middle (BullRush's).
				ground = CFrame.new(
					lefts[index].Position:Lerp(to, share) + UP * (4 * Game.THROW_RISE * share * (1 - share))
				) * lefts[index].Rotation
				show.ZombiesModule.Carry(
					zombie,
					ground,
					show.Clock,
					CFrame.Angles(-share * Game.THROW_TURNS * 2 * math.pi, 0, 0)
				)
			else
				ground = zombie.CaughtFrom:Lerp(riding, smooth((t - zombie.CaughtAt) / Game.CATCH_SECONDS))
				show.ZombiesModule.Carry(zombie, ground, show.Clock)
			end
		end
		if thrownAt and not isDone and t >= thrownAt + tune.DUMP_SECONDS then
			isDone = true
			-- The heap's blow kills it where it lands: some burst, the rest fall off the clump, coming down as they
			-- flew.
			for index, zombie in heap do
				if index % 2 == 0 then
					local x, z = core.ClumpSpot(index)
					local landing = (clump + Vector3.new(x, 0, z) - lefts[index].Position) / tune.DUMP_SECONDS
					show.ZombiesModule.Kill(zombie, feet, landing * FLAT - UP * 4 * Game.THROW_RISE / tune.DUMP_SECONDS)
				else
					show.ZombiesModule.Burst(zombie, show.Impacts, clump - UP * 2)
				end
			end
			show.Shake(0.6)
			show.Stop(0.06)
			show.HeroModule.Kick(hero, 0.9)
		end

		-- The body: running head down, braking back on its heels, then the roar.
		if isCharging then
			local braking = smooth((age - (seconds - tune.BRAKE_SECONDS)) / tune.BRAKE_SECONDS)
			local stride = age * 13
			pose.Run = 1 - braking
			pose.Tail = 1
			pose.Lean = 0.42 * (1 - braking) - 0.22 * braking
			pose.HeadPitch = -0.5 * (1 - braking)
			pose.Drop = 0.12 + 0.18 * math.abs(math.sin(stride)) * (1 - braking) + 0.45 * braking
			local swing = 1.15 * math.sin(stride) * (1 - braking)
			pose.Right = Vector2.new(swing + 0.75 * braking, 0.04)
			pose.Left = Vector2.new(-swing - 0.35 * braking, 0.04)
			pose.Lift = 0.25 * math.abs(math.sin(stride)) * (1 - braking)
			-- A footfall each time the bound comes down (its lift at nothing), the feet taking turns, until it brakes.
			local fall = math.floor(stride / math.pi)
			if fall > strides then
				strides = fall
				if braking < 0.5 then show.Step(pose, if fall % 2 == 0 then -1 else 1, "Run") end
			end
		else
			local roar = t - thrownAt
			local chest, rear, turn, roll = roarPose.Body(roar, 0.8)
			local settle = 1 - smooth(roar / 0.9)
			pose.Chest += chest * 3.5
			pose.HeadPitch += rear * 5
			pose.HeadTurn += turn * 1.6
			pose.HeadRoll += roll * 2
			pose.Drop = 0.45 * settle
			pose.Right = Vector2.new(0.6 * settle, 0.1)
			pose.Left = Vector2.new(-0.3 * settle, 0.1)
		end
		show.Feet, show.Way = feet, way
		return true
	end
end

-- ============================== The Ghost Axe ==============================

-- The ghost of the weapon rising before the hero, growing in its jumps (GhostAxeCore) and brought down at full size
-- along beat.Way (or the hero's facing): what it covers is burst or thrown up, as the server deals it.
function Moves.GhostAxe(show, beat)
	local fx, core = show.Fx.ghostAxeFx, show.Cores.GhostAxeCore
	local hero, zombies = show.Hero, show.Zombies
	local id = beat.Id or 1
	local size = show.Size
	-- Under a ceiling (the theatre's case) the axe is given shorter: it stands as tall as it is long.
	local length, half = (beat.Length or 24) * size, (beat.Half or 6) * size
	local grow, from = 1.5 / (beat.Speed or 1), core.Tune.FROM * size
	local raisedAt, slamAt = nil, nil
	local isSlammed, landedAt = false, nil
	local way = nil

	show.On(fx, "OnLanded", id, function(_, middle: Vector3, _, long: number, wide: number)
		landedAt = show.Clock
		show.Cue("Ability", "GhostAxeSlam", middle)
		for index = 1, Game.GHOST_BLASTS do
			local along = (index - 0.5) / Game.GHOST_BLASTS - 0.5
			show.Blasts.Add(
				middle + way * (long * along) - UP * Game.GHOST_BLAST_UNDER,
				wide * 1.6 + Game.GHOST_BLAST_UNDER
			)
		end
		local across = Vector3.new(-way.Z, 0, way.X)
		for index, zombie in zombies do
			if not show.ZombiesModule.IsUp(zombie) then continue end
			local off = (zombie.Feet - middle) * FLAT
			if math.abs(off:Dot(way)) > long / 2 + 1.5 or math.abs(off:Dot(across)) > wide + 1.5 then continue end
			if index % 3 ~= 0 then
				show.ZombiesModule.Burst(zombie, show.Impacts, middle - UP * 3)
			else
				show.ZombiesModule.Kill(zombie, middle)
			end
		end
		show.Shake(1)
		show.Stop(0.08)
		show.HeroModule.Kick(hero, 1)
	end)
	-- Each size it jumps, a bag deeper and louder (GhostAxe's GhostAxeGrow1 to 3).
	show.On(fx, "OnJumped", id, function(_, jump: number)
		show.Cue("Ability", "GhostAxeGrow" .. jump, hero.Root.Position)
	end)

	return function(t: number, _, pose)
		if t < beat.At then return false end
		if landedAt and t > landedAt + (beat.After or 0.9) then return false end
		if not way then way = flat(beat.Way or show.Way) end
		local u = smooth((t - beat.At) / 0.25)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, way, u)
		if not raisedAt and u >= 1 then
			-- Timed from here, as the game's own axe is: brought down FullSeconds after it rose, at the size it has.
			raisedAt = t
			slamAt = t + (beat.Slam or core.FullSeconds(grow))
			fx.Raise(id, hero.Root, grow, length, half, from, size)
			show.Cue("Ability", "GhostAxeRise", hero.Root.Position)
		end
		if raisedAt and not isSlammed and t >= slamAt then
			isSlammed = true
			show.Cue("Ability", "GhostAxeFall", hero.Root.Position)
			local share = core.Share(core.Growth(t - raisedAt, grow))
			fx.Slam(id, show.Feet, way, from, length * share, half * share, core.Tune.SLAM_SECONDS)
		end
		-- The caster leans further back under each size, looking up at it.
		local jumps = if raisedAt then core.Jumps(t - raisedAt, grow) else 0
		pose.Chest += 0.06 + 0.05 * jumps
		pose.HeadPitch += 0.25 + 0.06 * jumps
		pose.Drop = 0.1 + 0.05 * jumps
		pose.Right = Vector2.new(-0.15, 0.1)
		pose.Left = Vector2.new(0.2, 0.1)
		if t >= beat.At + 0.25 then show.Way = way end
		return true
	end
end

-- ============================== Frenzy ==============================

-- The leap from where the hero stands to beat.To on FrenzyCore's arc, growing to beat.Grown times its size, the axe
-- raised from the crouch on (axeMotion's slam pressed there, its raise slowed to tower over the head at the top of the
-- arc) and brought down at the game's speed with the landing: the crater, what is near burst and the rest thrown out;
-- then the giant rises with the frenzy round it.
function Moves.Frenzy(show, beat)
	local fx, core = show.Fx.frenzyFx, show.Cores.FrenzyCore
	local hero, zombies = show.Hero, show.Zombies
	local id = beat.Id or 1
	local flight = beat.Flight or 0.9
	local grown = beat.Grown or 2
	local radius = beat.Radius or 16
	local offAt = beat.At + 0.22
	local landAt = offAt + flight
	-- Turned across the whole leap, from the crouch's push to just before the feet come down, eased at both ends:
	-- done in the crouch's first fifth of a second, a quarter turn read as a robot's (round three).
	local turnFrom, turnTo = beat.At + 0.1, landAt - 0.08
	local from, apex = nil, nil
	local isLeapt, isLanded, isPressed = false, false, false
	local impactHold = nil
	local base = show.Size
	-- The slam's raise from the press to its peak takes the crouch and the flight but the blow's own seconds.
	local down = hero.axeMotion.ImpactAfter("Slam") - Game.SLAM_RAISED
	local raiseRate = Game.SLAM_RAISED / math.max(landAt - down - beat.At, 0.1)
	-- The giant's every footfall (Frenzy's own sound for them).
	show.On(fx, "OnFootfall", id, function(_, at: Vector3)
		show.Cue("Ability", "FrenzyStep", at)
	end)

	return function(t: number, _, pose)
		if t < beat.At then return false end
		if not from then
			from = show.Feet
			-- Under a ceiling (the theatre's case) the arc is given lower than the game's.
			apex = beat.Apex or core.Apex(((beat.To - from) * FLAT).Magnitude)
		end
		if not isPressed then
			isPressed = true
			show.HeroModule.Swing(hero, "Slam")
		end
		if t < landAt - down then show.MotionRate = raiseRate end
		local way = flat(beat.Face or (beat.To - from))
		pose.Way = lerpWay(show.Way, way, (t - turnFrom) / (turnTo - turnFrom))
		if t < offAt then
			local u = smooth((t - beat.At) / 0.22)
			local drop = 0.9 * u
			local a = crouch(drop)
			pose.At = from
			pose.Drop = drop
			pose.Right = Vector2.new(a, 0.1)
			pose.Left = Vector2.new(-a * 0.6, 0.1)
			pose.Lean = 0.25 * u
			pose.HeadPitch = 0.2 * u
			return true
		end
		if not isLeapt then
			isLeapt = true
			fx.Leap(id, hero.Root, hero.Head, hero.Torso)
			show.Cue("Ability", "FrenzyLeap", hero.Root.Position)
			show.Shake(0.3)
		end
		local share = math.clamp((t - offAt) / flight, 0, 1)
		-- Pushed off out of the crouch over its first moments, never at full speed in a frame (it ends on the same beat).
		share -= 0.7 * share * (1 - share) ^ 4
		show.Size = base * (1 + (grown - 1) * core.Growth(share))
		-- beat.Shrink seconds after the landing the frenzy is over: the giant goes back to its own size over
		-- beat.ShrinkSeconds (the game grows and shrinks a body by its scale, bodyScale) and the frenzy's effects end.
		local shrinkAt = if beat.Shrink then landAt + beat.Shrink else math.huge
		if t >= shrinkAt then
			show.Size = base * (grown + (1 - grown) * smooth((t - shrinkAt) / (beat.ShrinkSeconds or 0.5)))
			if not show.FrenzyEnded then
				show.FrenzyEnded = true
				fx.End(id)
				show.Cue("Ability", "FrenzyEnd", hero.Root.Position)
			end
		end
		pose.Scale = show.Size
		if share < 1 then
			pose.At = from:Lerp(beat.To, share)
			pose.Lift = core.Rise(share, apex)
			pose.Lean = -0.15 + 0.3 * share
			pose.Right = Vector2.new(0.6 * math.sin(share * math.pi), 0.15)
			pose.Left = Vector2.new(-0.5 * math.sin(share * math.pi) + 0.4 * share, 0.15)
			pose.Tail = 1
			return true
		end
		if not isLanded then
			isLanded = true
			fx.Land(id, beat.To, radius, false)
			show.Cue("Ability", "FrenzyLand", beat.To)
			show.Blasts.Add(beat.To - UP * Game.FRENZY_BLAST_UNDER, radius * 1.3)
			for index, zombie in zombies do
				if not show.ZombiesModule.IsUp(zombie) then continue end
				local d = ((zombie.Feet - beat.To) * FLAT).Magnitude
				if d > radius + 1.5 then continue end
				if d < radius * 0.35 or index % 4 == 0 then
					show.ZombiesModule.Burst(zombie, show.Impacts, beat.To - UP * 2)
				else
					show.ZombiesModule.Kill(zombie, beat.To)
				end
			end
			show.Shake(1)
			show.Stop(0.1)
			show.Slow(beat.SlowSeconds or 0, beat.SlowRate or 1)
			show.HeroModule.Kick(hero, 1.2)
		end
		-- Landed: a deep crouch rising into the giant's stance. The axe is held where its blow left it, its head in
		-- the crater, lifted with the body as it rises: the slam's own way home was only ever checked after the
		-- combo's sweeps, and from the carry it ran through the chest.
		local since = t - landAt
		if since >= 0.03 then
			impactHold = impactHold or table.clone(hero.Holding)
			pose.Hold = impactHold
		end
		local rise = smooth((since - 0.12) / 0.55)
		local drop = 0.95 * (1 - rise) + 0.1
		local a = crouch(drop)
		pose.At = beat.To
		pose.Drop = drop
		pose.Right = Vector2.new(a * (1 - rise) + 0.12 * rise, 0.12 + 0.1 * rise)
		pose.Left = Vector2.new(-a * 0.7 * (1 - rise) - 0.1 * rise, 0.12 + 0.1 * rise)
		pose.Lean = 0.3 * (1 - rise)
		pose.Chest = -0.05 * rise + math.sin(since * 5) * 0.03 * rise
		pose.HeadPitch = -0.1 * (1 - rise) + 0.05 * rise
		show.Feet, show.Way = beat.To, way
		if beat.End and since >= beat.End and not show.FrenzyEnded then
			show.FrenzyEnded = true
			fx.End(id)
		end
		return since < (beat.Hold or 1.2)
	end
end

-- ============================== The weapon's combo ==============================

-- Each of beat.Swings ({ Kind = "Left" | "Right" | "Slam", At = s }) swung at the hero's facing as the game swings it
-- (axeMotion) and drawn as AxeController strikes (axeFx: the sweep's slash and blow, the slam's raise, crater and
-- crack); each zombie is dealt when the slash or the crack reaches it (AxeCore), its hit gashed, thrown off when the
-- blow kills it (beat.Kills: every one, or the share of them) with a soul sent home.
function Moves.Combo(show, beat)
	local axeFx, core = show.Fx.axeFx, show.Cores.AxeCore
	local axeTune = core.Tune
	local hero, zombies = show.Hero, show.Zombies
	local gun = show.Gun
	local swings = {}
	local done = 0
	local last = 0
	for _, swing in beat.Swings do
		last = math.max(last, swing.At)
	end
	local function hurt(zombie, way: Vector3, isSlam: boolean, index: number)
		local chest = show.ZombiesModule.Chest(zombie)
		axeFx.Gash(chest, way, false)
		-- A sweep kills beat.Kills of what it reaches; the slam, the combo's finisher, all of it.
		local kills = if isSlam then 1 else beat.Kills or 1
		if (index % 10) / 10 >= kills then
			show.ZombiesModule.Hit(zombie, show.Clock)
			return
		end
		if isSlam and index % 2 == 0 then
			show.ZombiesModule.Burst(zombie, show.Impacts, chest - UP)
		else
			show.ZombiesModule.Kill(zombie, show.Feet)
		end
		axeFx.Soul(chest, hero.Model, hero.Torso, false)
	end

	return function(t: number, _, pose)
		-- On the body a little before the first swing, so it has turned to face its way; over (dealing nothing more)
		-- once the last swing has had its time.
		if t < beat.At - 0.35 or t > last + (beat.Hold or 1) then return false end
		local feet, way = show.Feet, flat(beat.Way or show.Way)
		pose.At = feet
		pose.Way = way
		-- Where it faces now, for the move after it to turn from (Moves' header).
		show.Way = way
		for index, swing in beat.Swings do
			if done < index and t >= swing.At then
				done = index
				show.HeroModule.Swing(hero, swing.Kind)
				show.Cue("Axe", if swing.Kind == "Slam" then "Raise" else "Swing" .. (index % 4 + 1), feet)
				if swing.Kind == "Slam" then
					axeFx.Raise(hero.Host, CFrame.new(hero.Palm + Vector3.new(0, 0, -hero.axeMotion.Tune.HEAD)), false)
				else
					axeFx.Sweep({
						Feet = feet,
						Way = way,
						Kind = swing.Kind,
						Reach = core.Reach(gun),
						Fury = beat.Fury or 0,
						Heat = (index % 3) / 2,
						IsClose = false,
					})
				end
				table.insert(
					swings,
					{ At = swing.At, Kind = swing.Kind, Way = way, Feet = feet, Struck = {}, IsLanded = false }
				)
			end
		end
		local reach = core.Reach(gun) + axeTune.GRACE
		for _, swing in swings do
			local age = t - swing.At
			-- A swing deals only while its blow is out (a sweep until its slash has crossed its reach, AxeCore's): what
			-- walks in later is not hit by it.
			if age > (if swing.Kind == "Slam" then Game.SLAM_DEALS else core.SweepEnd(gun)) then continue end
			local isSlam = swing.Kind == "Slam"
			local w = swing.Way
			if not swing.IsLanded and age >= hero.axeMotion.ImpactAfter(swing.Kind) then
				swing.IsLanded = true
				hero.axeMotion.Struck(hero.Motion, isSlam)
				if isSlam then
					local _, crack = core.SlamReach(gun)
					local side = Vector3.new(-w.Z, 0, w.X)
					-- On the floor in the world, from the feet (AxeController's): the floor's height, not the feet's.
					local ground = swing.Feet * FLAT + UP * show.FloorY
					local points = { ground + w * axeTune.SLAM_AHEAD }
					local steps = math.ceil((crack - axeTune.SLAM_AHEAD) / 3.2)
					for step = 1, steps do
						local jitter = if step == steps then 0 else (if step % 2 == 0 then 0.6 else -0.6)
						points[step + 1] = ground
							+ w * (axeTune.SLAM_AHEAD + (crack - axeTune.SLAM_AHEAD) * step / steps)
							+ side * jitter
					end
					local radius, _, halfWidth = core.SlamReach(gun)
					axeFx.Slam({
						Points = points,
						Radius = radius,
						Length = crack,
						HalfWidth = halfWidth,
						Feet = swing.Feet,
						Way = w,
						Fury = beat.Fury or 0,
						Color = show.FloorColor,
						Params = show.FloorParams,
						IsClose = false,
						-- Never the player's own: theirs dims the whole view, and the theatre's plays out in the lobby.
						IsOwn = false,
					})
					show.Blasts.Add(points[1], radius)
					show.Cue("Axe", "Slam", points[1])
					show.Cue("Axe", "Crack", points[1])
					show.Stop(0.12)
					show.Shake(0.8)
					show.HeroModule.Kick(hero, 1)
				else
					local headAt = -hero.axeMotion.Tune.HEAD
					axeFx.Blow(hero.Drawn * (hero.Palm + Vector3.new(0, 0, headAt)), w, false)
					axeFx.Rage(swing.Feet, beat.Fury or 0)
					show.Blasts.Add(hero.Root.Position, reach)
					show.Shake(0.35)
					show.HeroModule.Kick(hero, 0.5)
				end
			end
			for index, zombie in zombies do
				if not show.ZombiesModule.IsUp(zombie) or swing.Struck[zombie] then continue end
				local off = zombie.Feet - swing.Feet
				local due = nil
				if isSlam then
					due = core.SlamAt(off.X, off.Z, 1, w.X, w.Z)
				else
					local bearing = core.Bearing(off.X, off.Z, 1, w.X, w.Z, reach)
					due = if bearing
						then core.SweepAt(swing.Kind, bearing, math.sqrt(off.X * off.X + off.Z * off.Z))
						else nil
				end
				if not due or due > age then continue end
				swing.Struck[zombie] = true
				-- The swing's own hit-stop is its blow's (one a swing): one a body struck stuttered the sweep.
				if not isSlam then show.Cue("Axe", "Chop", show.ZombiesModule.Chest(zombie)) end
				hurt(zombie, w, isSlam, index)
			end
		end
		-- Planted wide while it swings.
		pose.Right = Vector2.new(0.25, 0.14)
		pose.Left = Vector2.new(-0.3, 0.14)
		return true
	end
end

-- ============================== The flourish: the axe tossed and planted, leant on ==============================

-- The axe's held frame from where its palm is, where its head points and where a face of it looks (axeMotion.Held's).
local function heldFrame(palm: Vector3, tip: Vector3, face: Vector3): CFrame
	local z = -tip.Unit
	local x = face - z * face:Dot(z)
	x = if x.Magnitude > 1e-3 then x.Unit else z:Cross(UP).Unit
	return CFrame.fromMatrix(palm, x, z:Cross(x), z)
end

-- The flourish's numbers. Torso space (axeMotion's) for what the body carries, the ground (Hero.THold's: the feet at
-- the origin, facing -Z, +X the hero's right) for what stays put. The axe's spike is SPIKE studs from the palm along
-- its head's way, its weight CENTRE studs; it is planted head down by the hero's right foot, PLANTED its spike's point
-- (sunk under the floor), its pommel leaning in toward him, a face to the lens; the right fist takes it GRIP high.
local Flourish = table.freeze({
	SPIKE = 4.78,
	CENTRE = 2.4,
	-- Far enough out and upright enough that the right horn clears its haft as he leans to it (2.5 out, it took 0.42).
	PLANTED = Vector3.new(2.85, -0.55, -0.5),
	PLANTED_TIP = Vector3.new(0.45, -7.75, -0.4).Unit,
	PLANTED_FACE = Vector3.new(0, 0, 1),
	GRIP = 4.35,
	-- How hard it falls (studs a second a second, an avatar's) and how many whole turns it makes on the way.
	FALL = 60,
	TURNS = 1,
	-- The toss, in the torso: a whip of the right arm from low by the hip to straight up past the head, the axe turning
	-- backward with it (its head from ahead, through up, to behind) and on end over end the same way once let go. Off
	-- the shoulder the head is brought forward over it; at the bottom of the wind-up it lies out ahead, a face down;
	-- the fist goes round the shoulder at arm's length (straight from the hip to over the head it cut through it); let
	-- go, it stands up and back, its spin carrying it on. Leant out to the right all the way, so the haft never runs up
	-- the arm (upright at the release it went 0.54 into it).
	LIFT_FIST = Vector3.new(1.85, 0.55, -1.1),
	LIFT_TIP = Vector3.new(0.2, 0.75, -0.63).Unit,
	LIFT_FACE = Vector3.new(0, -0.63, -0.75),
	DOWN_FIST = Vector3.new(1.8, -0.55, -0.85),
	DOWN_TIP = Vector3.new(0.32, 0.45, -0.83).Unit,
	DOWN_FACE = Vector3.new(0, -0.88, -0.48),
	DIP_FIST = Vector3.new(1.6, -0.85, 0.2),
	DIP_TIP = Vector3.new(0.38, 0.22, -0.9).Unit,
	DIP_FACE = Vector3.new(0, -1, 0),
	SCOOP_FIST = Vector3.new(1.75, -0.75, -0.95),
	SCOOP_TIP = Vector3.new(0.38, 0.35, -0.86).Unit,
	SCOOP_FACE = Vector3.new(0, -0.93, -0.37),
	WHIP_FIST = Vector3.new(1.85, 0.45, -1.4),
	WHIP_TIP = Vector3.new(0.4, 0.6, -0.69).Unit,
	WHIP_FACE = Vector3.new(0, -0.64, -0.77),
	RELEASE_FIST = Vector3.new(2.25, 2.1, -0.65),
	RELEASE_TIP = Vector3.new(0.4, 0.74, 0.54).Unit,
	RELEASE_FACE = Vector3.new(0, 0.59, -0.81),
})

-- Where the planted axe's haft is GRIP over the floor, on the ground.
local function plantedGrip(): Vector3
	local tip = Flourish.PLANTED_TIP
	local along = (Flourish.GRIP - Flourish.PLANTED.Y) / -tip.Y
	return Flourish.PLANTED - tip * along
end

-- The body's keys through a round (Hero's TPose terms; the fists in the torso until the axe is planted): from the
-- shoulder, a dip and the toss, the head following the axe up and down, the jolt as it bites the floor, the reach,
-- and the lean on it, chin up, a snort. Posed as the R6 reference clips move (Animations.md 20): the torso leads, each
-- beat taken in order (the drop, then the lean, then the limbs, then the head, a tenth of a second apart), the sides
-- never mirror, the arms out from the body, the head working against the torso.
local function flourishKeys(round, shoulder)
	local slide = shoulder.Slide
	local throwAt, landAt = round.Throw, round.Throw + round.Flight
	local restPalm = shoulder.Hand - shoulder.Tip * slide
	local release = Flourish.RELEASE_FIST - Flourish.RELEASE_TIP * slide
	local list = {
		{
			At = 0,
			Palm = restPalm,
			Tip = shoulder.Tip,
			Face = shoulder.Face,
			Right = shoulder.Hand,
			OnHaft = 1,
			Left = shoulder.Left,
			Drop = 0.04,
			Chest = 0.07,
			Lean = 0,
			Twist = 0,
			Roll = 0,
			HeadPitch = 0.1,
			HeadTurn = 0,
			HeadRoll = 0,
			LegR = Vector2.new(0.04, 0.17),
			LegL = Vector2.new(-0.04, 0.17),
		},
		-- Off the shoulder: the fist brings the head forward over it and down, the body starting to sink.
		{
			At = throwAt - 0.5,
			Palm = Flourish.LIFT_FIST - Flourish.LIFT_TIP * slide,
			Tip = Flourish.LIFT_TIP,
			Face = Flourish.LIFT_FACE,
			Right = Flourish.LIFT_FIST,
			Left = Vector3.new(-1.5, -0.7, 0.2),
			Drop = 0.14,
			Chest = 0,
			Lean = 0.06,
			Twist = -0.1,
			HeadPitch = 0,
			LegR = Vector2.new(0.2, 0.17),
			LegL = Vector2.new(-0.1, 0.19),
		},
		-- Down in front at arm's length (the fist goes round the shoulder, never across it).
		{
			At = throwAt - 0.4,
			Palm = Flourish.DOWN_FIST - Flourish.DOWN_TIP * slide,
			Tip = Flourish.DOWN_TIP,
			Face = Flourish.DOWN_FACE,
			Right = Flourish.DOWN_FIST,
		},
		-- The wind-up: deep on bent knees, turned to its right, the fist low by the hip and the axe lying out ahead
		-- under it, the free arm back.
		{
			At = throwAt - 0.3,
			Palm = Flourish.DIP_FIST - Flourish.DIP_TIP * slide,
			Tip = Flourish.DIP_TIP,
			Face = Flourish.DIP_FACE,
			Right = Flourish.DIP_FIST,
			Left = Vector3.new(-1.65, -0.45, 0.55),
			Drop = 0.42,
			Chest = -0.1,
			Lean = 0.14,
			Twist = -0.26,
			HeadPitch = -0.12,
			LegR = Vector2.new(0.5, 0.18),
			LegL = Vector2.new(-0.3, 0.22),
		},
		-- The whip: forward under the shoulder, then up in front at shoulder height, the head rising.
		{
			At = throwAt - 0.23,
			Palm = Flourish.SCOOP_FIST - Flourish.SCOOP_TIP * slide,
			Tip = Flourish.SCOOP_TIP,
			Face = Flourish.SCOOP_FACE,
			Right = Flourish.SCOOP_FIST,
		},
		{
			At = throwAt - 0.15,
			Palm = Flourish.WHIP_FIST - Flourish.WHIP_TIP * slide,
			Tip = Flourish.WHIP_TIP,
			Face = Flourish.WHIP_FACE,
			Right = Flourish.WHIP_FIST,
		},
		-- Let go at the top of the whip: the arm straight up past the head, the body risen through it and arched,
		-- turned back round, the free arm thrown down and out.
		{
			At = throwAt,
			Palm = release,
			Tip = Flourish.RELEASE_TIP,
			Face = Flourish.RELEASE_FACE,
			Right = Flourish.RELEASE_FIST,
			Left = Vector3.new(-2.05, -0.35, -0.3),
			Drop = -0.03,
			Chest = 0.22,
			Lean = -0.05,
			Twist = 0.12,
			HeadPitch = 0.28,
			LegR = Vector2.new(0.02, 0.15),
			LegL = Vector2.new(-0.06, 0.2),
		},
		-- Its arm follows through up and back, the head after the axe.
		{
			At = throwAt + 0.12,
			Right = Flourish.RELEASE_FIST + Vector3.new(-0.1, 0.15, 0.35),
			HeadPitch = 0.45,
			Chest = 0.2,
			Twist = 0.06,
			Left = Vector3.new(-2.0, -0.2, -0.2),
		},
		{ At = throwAt + 0.3, HeadPitch = 0.5, HeadTurn = -0.15, Roll = 0.02 },
		-- And down after it, the fist dropping, the body ready.
		{
			At = landAt - 0.12,
			Right = Vector3.new(1.65, 0.7, -0.6),
			HeadPitch = -0.05,
			HeadTurn = -0.35,
			Chest = 0.05,
			Drop = 0.06,
			Roll = 0,
			Left = Vector3.new(-1.75, -0.5, -0.1),
		},
		-- The bite into the floor: the drop first, the head last.
		{ At = landAt + 0.04, Drop = 0.14, Chest = -0.02, HeadPitch = -0.12, HeadTurn = -0.4 },
		{
			At = landAt + 0.12,
			Drop = 0.1,
			HeadPitch = -0.2,
			LegR = Vector2.new(0.15, 0.18),
			LegL = Vector2.new(-0.08, 0.22),
		},
		-- The reach, the body leaning over to the axe as the fist closes on it.
		{
			At = landAt + 0.32,
			Drop = 0.08,
			Roll = -0.07,
			Twist = -0.14,
			Lean = 0.03,
			Chest = 0.02,
			HeadPitch = -0.05,
			HeadTurn = -0.25,
		},
		-- Leant on it, weight on the planted leg, chin up, looking out.
		{
			At = landAt + 0.65,
			Drop = 0.03,
			Roll = -0.06,
			Twist = -0.08,
			Lean = 0,
			Chest = 0.08,
			HeadPitch = 0.08,
			HeadTurn = 0.12,
			Left = Vector3.new(-1.5, -0.75, 0.35),
			LegR = Vector2.new(0.06, 0.12),
			LegL = Vector2.new(-0.05, 0.3),
		},
		-- The snort: chest out, the head tossed up and over.
		{ At = landAt + 1.05, Chest = 0.15, HeadPitch = 0.24, HeadRoll = 0.1, HeadTurn = 0.05 },
		{ At = landAt + 1.35, Chest = 0.08, HeadPitch = 0.07, HeadRoll = -0.03, HeadTurn = 0.14 },
		{ At = round.Seconds, HeadRoll = 0, HeadTurn = 0.1 },
	}

	return Keys.Build(list)
end

-- From beat.At to the end: the weapon swung up off its carry (wherever the moves before left it) onto the right
-- shoulder in beat.Settle seconds; then the round (beat.Round: Throw, Flight, Seconds): tossed, turning end over end
-- (Flourish.TURNS and more, the way the arm spun it) beside the right shoulder, it comes down head first and bites into
-- the floor by the hero's right foot (the ghost axe's rise burst, a short shake), and the hero takes its haft and leans
-- on it to the end, breathing, its weight shifting.
function Moves.Flourish(show, beat)
	local shoulder = show.HeroModule.SHOULDER
	local slide = shoulder.Slide
	local round = beat.Round
	local keys = flourishKeys(round, shoulder)
	local settle = beat.Settle or 0.9
	local landAt = round.Throw + round.Flight
	local grip = plantedGrip()
	local plantedPalm = Flourish.PLANTED - Flourish.PLANTED_TIP * Flourish.SPIKE
	local planted = heldFrame(plantedPalm, Flourish.PLANTED_TIP, Flourish.PLANTED_FACE)
	local entry, released, isPlanted = nil, nil, false
	local scratch = {}
	-- The axe's whooshes (seconds from beat.At, a bag of the weapon's swings each): swung up onto the shoulder, let go
	-- in the toss, and its head coming over the top as it spins; how many are heard so far.
	local whooshes = {
		{ At = settle * 0.22, Name = "Swing2" },
		{ At = settle + round.Throw - 0.05, Name = "Swing3" },
		{ At = settle + round.Throw + round.Flight * 0.5, Name = "Swing1" },
	}
	local whooshed = 0

	return function(t: number, _, pose)
		if t < beat.At then return false end
		local since = t - beat.At
		local into = since - settle
		local coming = whooshes[whooshed + 1]
		if coming and since >= coming.At then
			whooshed += 1
			show.Cue("Axe", coming.Name, show.Hero.Root.Position)
		end
		local sample
		if into < 0 then
			-- Onto the shoulder from where it is: the head swung out to the right and up on that side, so the pommel
			-- passes in front of the body (turned through straight ahead, it went into the chest), and down onto it
			-- with a thud.
			if not entry then
				local holding = show.Hero.Holding
				local held = holding.Held
				local first = keys[1]
				entry = Keys.Build({
					{
						At = 0,
						Palm = held.Position,
						Tip = held.LookVector,
						Face = held.RightVector,
						Right = holding.Right,
						OnHaft = 0,
						Left = holding.Left,
						Drop = 0,
						Chest = 0,
						Lean = 0,
						Twist = 0,
						Roll = 0,
						HeadPitch = 0,
						HeadTurn = 0,
						HeadRoll = 0,
						LegR = Vector2.new(0.05, 0.14),
						LegL = Vector2.new(-0.05, 0.14),
					},
					{
						At = settle * 0.22,
						Palm = Vector3.new(1.5, 0.3, -1.4) - Vector3.new(0.75, -0.35, -0.55).Unit * slide,
						Tip = Vector3.new(0.75, -0.35, -0.55).Unit,
						Face = shoulder.Face,
						Right = Vector3.new(1.5, 0.3, -1.4),
						OnHaft = 1,
						Left = Vector3.new(-1.55, -0.6, -0.5),
						Drop = 0.05,
						Chest = 0.02,
						Twist = -0.12,
						HeadPitch = 0.02,
					},
					{
						At = settle * 0.42,
						Palm = Vector3.new(1.45, 1.0, -1.4) - Vector3.new(0.55, 0.8, -0.2).Unit * slide,
						Tip = Vector3.new(0.55, 0.8, -0.2).Unit,
						Right = Vector3.new(1.45, 1.0, -1.4),
						Left = Vector3.new(-1.55, -0.4, -0.4),
						Drop = -0.03,
						Chest = 0.1,
						Twist = -0.06,
						HeadPitch = 0.12,
					},
					{
						At = settle * 0.62,
						Palm = first.Palm,
						Tip = first.Tip,
						Right = first.Right,
						Left = Vector3.new(-1.5, -0.8, -0.1),
						Drop = 0.22,
						Chest = 0,
						Twist = 0.03,
						HeadPitch = 0.04,
						LegR = Vector2.new(0.18, 0.18),
						LegL = Vector2.new(-0.1, 0.19),
					},
					{ At = settle * 0.8, Drop = 0.12, Chest = -0.05, Lean = 0.04, HeadPitch = -0.1 },
					table.clone(first),
				})
				entry[#entry].At = settle
			end
			sample = Keys.Sample(entry, since, scratch)
		else
			sample = Keys.Sample(keys, into, scratch)
		end

		local tip = sample.Tip.Unit
		local hold
		if into < round.Throw then
			-- In the fist (the torso's).
			hold = {
				Held = heldFrame(sample.Palm, tip, sample.Face),
				Right = sample.Right:Lerp(sample.Palm + tip * slide, math.clamp(sample.OnHaft, 0, 1)),
				Left = sample.Left,
			}
		else
			-- Let go: on the ground from here, its middle on an arc to where it is planted, turning as it goes.
			local torsoOnGround = show.Hero.TorsoOnGround
			if not released then
				local from = torsoOnGround * heldFrame(sample.Palm, tip, sample.Face)
				local turn = (planted.Rotation * from.Rotation:Inverse())
				local axis, angle = turn:ToAxisAngle()
				-- On the way the arm spun it (backward, about the hero's right), whichever way is shorter.
				if axis:Dot(torsoOnGround.RightVector) < 0 then
					axis, angle = -axis, 2 * math.pi - angle
				end
				local middleFrom = from * Vector3.new(0, 0, -Flourish.CENTRE)
				local middleTo = planted * Vector3.new(0, 0, -Flourish.CENTRE)
				released = {
					From = from.Rotation,
					Axis = axis,
					Angle = angle + 2 * math.pi * Flourish.TURNS,
					MiddleFrom = middleFrom,
					MiddleTo = middleTo,
					Rise = (middleTo.Y - middleFrom.Y + Flourish.FALL * round.Flight ^ 2 / 2) / round.Flight,
				}
			end
			local flown = math.min(into - round.Throw, round.Flight)
			local share = flown / round.Flight
			local held = planted
			if share < 1 then
				local middle = released.MiddleFrom:Lerp(released.MiddleTo, share) * Vector3.new(1, 0, 1)
					+ UP * (released.MiddleFrom.Y + released.Rise * flown - Flourish.FALL * flown * flown / 2)
				local rotation = CFrame.fromAxisAngle(released.Axis, released.Angle * share) * released.From
				held = CFrame.new(middle) * rotation * CFrame.new(0, 0, Flourish.CENTRE)
			elseif not isPlanted then
				isPlanted = true
				-- The bite: the floor bursts where the spike goes in.
				local ground = CFrame.lookAt(show.Feet, show.Feet + show.Way)
				local at = ground * (Vector3.new(Flourish.PLANTED.X, 0, Flourish.PLANTED.Z) * show.Size)
				show.Fx.minotaurFx.Burst("GhostRise", Game.BITE, at, UP, show.Fx.minotaurFx.Sized(show.Size * 0.5))
				-- A blow on the floor round it as the Lich's staff lands its plant (lichFx.Blow there): the class's own
				-- slam, ring, flash and bricks, as big for the body as the staff's.
				show.Fx.minotaurFx.Blow({ At = at, Radius = Game.PLANT_RADIUS * show.Size, Bricks = Game.PLANT_BRICKS })
				show.Cue("Axe", "Slam", at)
				show.Cue("Axe", "Chop", at)
				show.Shake(0.35)
				show.Stop(0.04)
				show.HeroModule.Kick(show.Hero, 0.5)
				-- Nothing is left standing for the ending: a straggler the fight missed is thrown off by the bite.
				for _, zombie in show.Zombies do
					if not show.ZombiesModule.IsUp(zombie) then continue end
					local away = (zombie.Feet - at) * FLAT
					away = if away.Magnitude > 1e-3 then away.Unit else -show.Way
					show.ZombiesModule.Kill(zombie, at, away * 18 + UP * 22)
				end
			end
			-- The free fist after it, then onto its haft.
			local closing = smooth((into - landAt - 0.12) / 0.2)
			hold = {
				Held = held,
				HeldOnGround = true,
				Right = (torsoOnGround * sample.Right):Lerp(grip, closing),
				RightOnGround = true,
				Left = sample.Left,
			}
		end
		pose.Hold = hold

		-- Three breaths and one shift of the weight to beat.Loop's seconds, so the film's closing loop joins up.
		local rate = 2 * math.pi / (beat.Loop or 5.712)
		local breath = math.sin(since * 3 * rate)
		local sway = if into > landAt + 0.65 then math.sin((into - landAt - 0.65) * rate) else 0
		pose.At = show.Feet
		pose.Way = show.Way
		pose.Drop = sample.Drop - 0.02 * breath
		pose.Chest = sample.Chest + 0.02 * breath
		pose.Lean = sample.Lean
		pose.Twist = sample.Twist + 0.03 * sway
		pose.Roll = sample.Roll - 0.015 * sway
		pose.HeadPitch = sample.HeadPitch + 0.015 * breath
		pose.HeadTurn = sample.HeadTurn
		pose.HeadRoll = sample.HeadRoll
		pose.Right = sample.LegR
		pose.Left = sample.LegL
		return true
	end
end

-- ============================== Walking ==============================

-- The hero walks from where it stands to beat.To over beat.Seconds; a giant's every footfall is a blow on the floor.
function Moves.Walk(show, beat)
	local from = nil
	local steps = beat.Steps or 2
	local stomped = 0
	local isDone = false
	return function(t: number, _, pose)
		if t < beat.At then return false end
		local u = (t - beat.At) / beat.Seconds
		if u > 1 then
			-- Its last frame fell short of the end: the next move starts from where it stops.
			if from and not isDone then
				isDone = true
				show.Feet = beat.To
			end
			return false
		end
		from = from or show.Feet
		local way = flat(beat.To - from)
		pose.At = from:Lerp(beat.To, u)
		pose.Way = way
		local stride = u * steps * math.pi
		local swing = math.sin(stride) * 0.45
		pose.Right = Vector2.new(swing, 0.1)
		pose.Left = Vector2.new(-swing, 0.1)
		pose.Drop = 0.12 + 0.12 * math.abs(math.cos(stride))
		pose.Roll = math.sin(stride) * 0.04
		local step = math.floor(stride / math.pi + 0.5)
		if step > stomped and step >= 1 then
			stomped = step
			-- The leg swung forward plants: the right on odd steps (its swing is the stride's sine).
			show.Step(pose, if step % 2 == 1 then 1 else -1, "Walk")
			-- A giant's footfall shakes the lens.
			if show.Size > show.BaseSize * 1.5 then show.Shake(0.3) end
		end
		show.Feet, show.Way = pose.At, way
		return true
	end
end

return Moves
