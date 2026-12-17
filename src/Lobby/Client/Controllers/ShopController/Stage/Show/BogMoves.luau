-- The Mandrake's moves in a show (Moves' contract: BogMoves[beat.Move](show, beat) makes a step, true while it has
-- the body), each drawn through the game's own Mandrake effects (podFx and biteFx over bogFx) and the Frog
-- Launcher's (frogFx, its pieces frogAction's through Hero) on BogCore's and FrogCore's numbers as the caster's client
-- draws them, with the server's part played here as its kinds play it (AbilityService's Pods, SpitterPod, BigBite and
-- Overgrowth, WeaponService's Spells/Frog) and the previews show it (Assets/effects/bog/preview_bog.luau,
-- Assets/effects/frog/preview_frog.luau): what each pod spits at and when its thorns land, who the roots hook and the
-- jaws kill, where the giant's slam and balls of sap land, which bodies each toad lands on. The Mandrake carries the
-- Frog Launcher on its shoulder (Hero's launcher hold) and takes its left hand off it to toss, slam and call; its
-- Spitter Shoulders play its casts (Spitters' cues). It rides the bundle's toad all the while (toadRide.Drive), seated
-- as BodyPoseController seats a rider, its free hand on the toad's horns.
--
-- The effects find the show's bodies through their own callbacks (BodyChest, GetCFrame, Drive by each zombie's negative
-- id, CharacterHand by the scene's caster id: Routes); their sound and shake hooks carry no caster: one fired near the
-- show's hero is the show's, and is voiced only while the show is heard (show.IsHeard). A toad's hooks carry its frog,
-- whose Holder is the hero's model. Zombies that pass a standing pod go for it and bite it, as a match's do.
local Keys = require(script.Parent:WaitForChild("Keys"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local BogMoves = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- The game's numbers where they live in a client kind or a server one no show can require: the casters' stances
-- (AbilityController's Kinds/SpitterPod, BigBite, Overgrowth), how a body bites a pod (a ward's bite: its swing lands
-- BITE_AT into it, taking BITE_SHARE of the pod's health, never under WORN_LEAST: no pod falls in a show), how a sunk
-- body goes (Utils/sinks), how far a thrown body falls (the ragdoll's gravity), the toad's squash and the bullfrog's
-- throw (frogFx's SQUASH and BULL numbers), and FrogController's shakes.
local Game = table.freeze({
	THROW_CHEST = -0.18,
	THROW_NOD = -0.12,
	THROW_SECONDS = 0.3,
	CALL_CHEST = -0.32,
	CALL_NOD = -0.26,
	CALL_SECONDS = 0.55,
	ROAR_CHEST = 0.28,
	ROAR_NOD = 0.3,
	ROAR_SECONDS = 0.6,
	BITE_AT = 0.3,
	BITE_SHARE = 0.07,
	WORN_LEAST = 0.35,
	-- A body after the hero within BITE_REACH of a standing pod goes for it instead, BITERS at most a pod, standing
	-- BITE_NEAR past its footprint.
	BITE_REACH = 8,
	BITERS = 2,
	BITE_NEAR = 2.2,
	-- A pod with no body in reach looks again this soon (the server's LOOK_AGAIN).
	LOOK_AGAIN = 0.25,
	SINK_DELAY = 0.06,
	SINK_SPEED = 17,
	GRAVITY = 118,
	-- A body under a landing toad is slammed down this hard, the splash's thrown out and up.
	SQUASH_DOWN = 26,
	SPLASH_OUT = 14,
	SPLASH_UP = 16,
	BULL_OUT = 22,
	BULL_UP = 42,
	-- A body's reach round its feet a toad's splash counts (FrogCore's prey Radius).
	BODY_RADIUS = 0.8,
	-- The show's lens for a launch and a landing (FrogController's LAUNCH_SHAKE and LAND_SHAKE, the bullfrog's).
	LAUNCH_SHAKE = 0.12,
	LAND_SHAKE = 0.16,
	BULL_SHAKE = 0.6,
	-- What the shakes the effects ask for (CameraController's units) are worth on the show's lens.
	SHAKE_SHARE = 0.3,
	-- A hook fired within this of the hero is the show's.
	NEAR = 90,
})

-- The free left hand's keys (torso space): drawn back low for a toss, flung out up ahead (the seed leaves it), slammed
-- down at the floor (Big Bite), thrown up to the sky (Overgrowth's call), and by the side a little back (the ending's).
-- At rest it is Hero's own (Hero.FREE_HAND).
local HAND = table.freeze({
	Back = Vector3.new(-1.25, -1.05, 0.75),
	Fling = Vector3.new(-0.95, 0.75, -1.75),
	Floor = Vector3.new(-1.45, -1.55, -1.05),
	Sky = Vector3.new(-1.35, 2.35, -0.35),
	Side = Vector3.new(-1.45, -1.05, 0.15),
})

-- Raise's left hand (torso space, off HAND.Side) and the body with it, in seconds from the seed leaving the hand: wound
-- low behind, the seed lobbed underarm, the hand down over where it landed, and up with the plant in two pulls (RAISE_1
-- and RAISE_2, when it grows), the second thrown to the sky; then home to the hip. Round the shoulder, never across it
-- (a rigid arm's reach, 1.31 to 2.36 studs of it).
local RAISE_1 = 1.05
local RAISE_2 = 1.55
local RAISE = Keys.Build({
	{ At = -0.6, Hand = HAND.Side, Chest = 0, Twist = 0, Drop = 0, Head = 0, Turn = 0 },
	{
		At = -0.18,
		Hand = Vector3.new(-1.35, -1.0, 0.95),
		Chest = 0.07,
		Twist = 0.3,
		Drop = 0.2,
		Head = -0.05,
		Turn = 0.25,
	},
	{ At = 0, Hand = Vector3.new(-1.6, -0.85, -0.9), Chest = -0.06, Twist = 0, Drop = 0.08 },
	{
		At = 0.14,
		Hand = Vector3.new(-1.65, 0.75, -1.4),
		Chest = -0.02,
		Twist = -0.18,
		Drop = 0,
		Head = 0.12,
		Turn = 0.4,
	},
	{
		At = 0.62,
		Hand = Vector3.new(-1.9, -1.0, -0.95),
		Chest = -0.1,
		Twist = -0.08,
		Drop = 0.15,
		Head = -0.1,
		Turn = 0.5,
	},
	{ At = 0.92, Hand = Vector3.new(-1.85, -1.2, -0.95), Chest = -0.14, Twist = -0.05, Drop = 0.28, Head = -0.12 },
	{ At = 1.1, Hand = Vector3.new(-2.15, 0.35, -1.05), Chest = -0.02, Twist = 0, Drop = 0.08, Head = 0.02 },
	{ At = 1.36, Hand = Vector3.new(-2.1, 0.05, -1.05), Chest = -0.06, Drop = 0.16, Head = 0 },
	{ At = 1.62, Hand = Vector3.new(-1.7, 2.2, -0.75), Chest = 0.16, Twist = 0.1, Drop = 0, Head = 0.16, Turn = 0.35 },
	{ At = 1.95, Hand = Vector3.new(-1.6, 2.3, -0.45), Chest = 0.14, Twist = 0.08, Head = 0.14, Turn = 0.2 },
	{
		At = 2.45,
		Hand = Vector3.new(-2.1, 0.1, -0.5),
		Chest = 0.02,
		Twist = 0.02,
		Drop = 0.05,
		Head = 0.02,
		Turn = 0.05,
	},
	{ At = 2.85, Hand = HAND.Side, Chest = 0, Twist = 0, Drop = 0, Head = 0, Turn = 0 },
})

local function flat(v: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 1e-3 then f.Unit else -Vector3.zAxis
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function lerpWay(from: Vector3, to: Vector3, share: number): Vector3
	return flat(from:Lerp(to, smooth(share)))
end

-- A pose that comes in over `rise` and goes back over `fall` from `seconds` on: 0 to 1 to 0 (a stance held).
local function held(since: number, rise: number, seconds: number, fall: number): number
	if since < 0 then return 0 end
	return smooth(since / rise) * (1 - smooth((since - seconds) / fall))
end

-- ============================== The Mandrake's own state on a show ==============================

-- How much health a body has left in the show (the scene's for its kind, else its enemy data's).
local function healthOf(show, zombie): number
	if not zombie.Health then
		local given = show.Scene.Health
		zombie.Health = (given and given[zombie.Kind]) or (zombie.Data and zombie.Data.BaseMaxHealth) or 60
	end
	return zombie.Health
end

-- A blow of `damage` on `zombie`: killed (thrown as a match corpse, out of the nearest blast, or by `launch`) if it
-- has no health left, else hit.
local function deal(show, zombie, damage: number, from: Vector3, launch: Vector3?)
	if not Zombies.IsAlive(zombie) then return end
	zombie.Health = healthOf(show, zombie) - damage
	if zombie.Health > 0 then
		Zombies.Hit(zombie, show.Clock)
		return
	end
	Zombies.Kill(zombie, from, launch)
end

-- Whether `zombie` can be spat at, hooked or landed on: down on the floor (not still falling in through a hatch) and
-- standing on its own (not carried by a root or a toss).
local function isFree(zombie): boolean
	return Zombies.IsUp(zombie) and zombie.IsLanded and not zombie.Driver
end

-- The id pod `n` of a show is drawn under (podFx's ids: a player's are 1 to 255).
local function podId(n: number): number
	return -7100 - n
end

-- The Mandrake's state on `show`, made by the first Mandrake move: the routes from the effects' callbacks to
-- the show's bodies, its hooks, its pods, and the blows its thorns, balls and toads still owe.
local function bogOf(show)
	local bog = show.Bog
	if bog then return bog end
	local fx = show.Fx
	local hero = show.Hero
	bog = {
		Id = show.CasterId,
		-- Its pods, oldest first, and how many it has sprouted.
		Pods = {},
		NextPod = 0,
		-- The blows still owed, each due At: a thorn's (Zombie, Damage, From), a ball of sap's (Spot, Radius, Damage,
		-- From) or a toad's landing (Landing, Struck, Frog: its splash's numbers).
		Owed = {},
		-- Whether it has mounted its toad.
		IsRiding = false,
	}
	show.Bog = bog

	-- The bodies, as the effects ask for them.
	local function chestOf(id: number): Vector3?
		local zombie = show.ZombieOf[id]
		if not zombie or not Zombies.IsAlive(zombie) then return nil end
		return Zombies.Chest(zombie)
	end
	local function frameOf(id: number): CFrame?
		local zombie = show.ZombieOf[id]
		if not zombie or not Zombies.IsAlive(zombie) then return nil end
		return Zombies.GroundFrame(zombie.Feet, zombie.Facing)
	end
	local function shapeOf(id: number): (vector?, boolean)
		local zombie = show.ZombieOf[id]
		if not zombie then return nil, false end
		return Zombies.Aim(zombie), false
	end
	-- A move that carries a body draws it itself (biteFx's drag, frogFx's toss): Zombies carries it there each frame
	-- (the Pods step) until it is given back.
	local function drive(id: number, driver: (() -> CFrame?)?)
		local zombie = show.ZombieOf[id]
		-- A body the show throws itself (Big Bite's spit) is not given back by the effect that held it before.
		if not zombie or zombie.IsThrown then return end
		zombie.Driver = driver
		if not driver and zombie.State == "Carried" then Zombies.Release(zombie) end
	end
	-- frogFx's bodies live in a table of its place's (FrogController's): the card's copy has none yet.
	if not fx.frogFx.Bodies then fx.frogFx.Bodies = {} end
	local bodies = fx.frogFx.Bodies
	for index in show.Scene.Zombies do
		local id = show.BodyId(index)
		show.On(fx.podFx, "BodyChest", id, chestOf)
		show.On(fx.bogFx, "BodyChest", id, chestOf)
		show.On(fx.biteFx, "BodyChest", id, chestOf)
		show.On(fx.biteFx, "GetCFrame", id, frameOf)
		show.On(fx.biteFx, "Drive", id, drive)
		show.On(bodies, "GetCFrame", id, frameOf)
		show.On(bodies, "Shape", id, shapeOf)
		show.On(bodies, "Drive", id, drive)
	end
	-- The bullfrog throws what stands round its slam (frogFx's Near, which carries no id): the show's bodies added to
	-- whatever the place finds there.
	local ownNear = bodies.Near
	local function near(at: Vector3, radius: number, into: { number }): number
		local count = if ownNear then ownNear(at, radius, into) else 0
		for _, zombie in show.Zombies do
			if not isFree(zombie) or ((zombie.Feet - at) * FLAT).Magnitude > radius then continue end
			count += 1
			into[count] = zombie.Id
		end
		return count
	end
	bodies.Near = near
	bog.Near, bog.OwnNear, bog.Bodies = near, ownNear, bodies
	-- A seed leaves the hero's free left hand.
	show.On(fx.podFx, "CharacterHand", bog.Id, function(): Vector3
		local arm = hero.Frames["Left Arm"]
		return if arm then (arm * CFrame.new(0, -1, 0)).Position else hero.Root.Position
	end)

	-- Their sound and shake hooks carry no caster: one fired near the hero is the show's.
	local function isNear(at: Vector3?): boolean
		if typeof(at) ~= "Vector3" then return true end
		return (at - hero.Root.Position).Magnitude < Game.NEAR * show.Size
	end
	for _, name in { "podFx", "biteFx" } do
		show.Hook(fx[name], "OnCue", function(own, cue: string, at: Vector3)
			if not isNear(at) then return false end
			if own and show.IsHeard() then own(cue, at) end
			return true
		end)
		show.Hook(fx[name], "OnShake", function(_, at: Vector3, strength: number)
			if not isNear(at) then return false end
			show.Shake(strength * Game.SHAKE_SHARE)
			return true
		end)
	end
	-- A toad's: its holder is the hero. The place's own (FrogController's) shake the player's camera and play its
	-- sounds: the show shakes its own lens and voices nothing (the launcher's bank is not made yet).
	local function isOurs(frog): boolean
		return frog.Holder == hero.Model
	end
	show.Hook(fx.frogFx, "OnLaunch", function(_, frog)
		if not isOurs(frog) then return false end
		show.Shake(Game.LAUNCH_SHAKE * (if frog.IsBull then 2 else 1))
		return true
	end)
	show.Hook(fx.frogFx, "OnLand", function(_, frog)
		if not isOurs(frog) then return false end
		show.Shake(if frog.IsBull then Game.BULL_SHAKE else Game.LAND_SHAKE)
		if frog.IsBull then show.Stop(0.06) end
		return true
	end)
	for _, name in { "OnHop", "OnPlop", "OnFinish" } do
		show.Hook(fx.frogFx, name, function(_, frog)
			return isOurs(frog)
		end)
	end
	-- The launcher's next toad up out of its dish, and its croaks: a splash and croak rings out of its mouth.
	local frogAction = hero.ActionModule
	if frogAction then
		show.Hook(frogAction, "OnRise", function(_, tool: Tool, at: Vector3)
			if tool ~= hero.Action then return false end
			fx.frogFx.Rise(at, false)
			return true
		end)
		show.Hook(frogAction, "OnCroak", function(_, tool: Tool, _, isBull: boolean)
			if tool ~= hero.Action then return false end
			local muzzle = show.HeroModule.FrogMuzzle(hero)
			if muzzle then fx.frogFx.Croak(muzzle.WorldPosition, muzzle.WorldCFrame.LookVector, false, isBull) end
			return true
		end)
	end
	return bog
end

-- The Mandrake on its toad (the bundle's Toad Ride: toadRide.Drive), seated as BodyPoseController seats a rider, the
-- toad's sounds voiced only while the show is heard.
local function ride(show, bog)
	bog.IsRiding = true
	local toadRide = show.Fx.toadRide
	if not toadRide then return end
	local hero = show.Hero
	hero.SeatOf = toadRide.SeatPose
	show.Hook(toadRide, "OnSeat", function(_, character: Model, isSeated: boolean)
		if character ~= hero.Model then return false end
		show.HeroModule.Seated(hero, isSeated)
		return true
	end)
	show.Hook(toadRide, "OnCue", function(own, root: BasePart, name: string, strength: number)
		if root ~= hero.Root then return false end
		if own and show.IsHeard() then own(root, name, strength) end
		return true
	end)
	toadRide.Drive(hero.Model, hero.Model.Parent)
end

-- Set up as the show starts (Director's, for a Mandrake scene): the routes and hooks.
function BogMoves.Begin(show)
	bogOf(show)
end

-- ============================== The pods (the server's Pods) ==============================

-- What pod `pod` spits now: thorns a spit, seconds between spits, damage a thorn, how fast its stalk turns, its reach.
local function statsOf(show, pod, t: number): (number, number, number, number, number)
	local core = show.Cores.BogCore
	if pod.IsGiant then
		local giant = core.Giant
		return giant.THORNS, giant.INTERVAL, show.Abilities.Overgrowth.Damage, giant.TURN_RATE, giant.REACH
	end
	local level = core.LEVELS[pod.Level]
	local ability = show.Abilities.SpitterPod
	local isOvergrown = t < pod.OvergrownUntil
	local tune = core.Pod
	return level.Thorns,
		level.Interval / (if isOvergrown then tune.OVERGROWN_RATE else 1),
		ability.Damage * level.Damage * (if isOvergrown then tune.OVERGROWN_DAMAGE else 1),
		tune.TURN_RATE,
		ability.Radius + level.Reach
end

-- The bodies `pod` spits at (the server's pickTargets): the first the cheapest to turn to and near, the rest the
-- nearest within its cone; at most `count`, within `reach`, of the bodies standing (or of `list`'s living: Big Bite's
-- hooked, carried into its knot).
local function pickTargets(show, pod, count: number, reach: number, list: { any }?): { any }
	local core = show.Cores.BogCore
	local tune = core.Pod
	local found = {}
	local best, bestScore = nil, math.huge
	for _, zombie in list or show.Zombies do
		if not (if list then Zombies.IsAlive(zombie) else isFree(zombie)) then continue end
		local off = (zombie.Feet - pod.At) * FLAT
		local distance = off.Magnitude
		if distance > reach then continue end
		local yaw = math.atan2(off.X, off.Z)
		table.insert(found, { Zombie = zombie, Yaw = yaw, Distance = distance })
		local score = distance + math.abs(core.Wrap(yaw - pod.Yaw - pod.Aim)) * tune.TURN_COST
		if score < bestScore then
			best, bestScore = found[#found], score
		end
	end
	if not best then return {} end
	local picked = { best }
	table.sort(found, function(a, b)
		return a.Distance < b.Distance
	end)
	for _, entry in found do
		if #picked >= count then break end
		if entry == best or math.abs(core.Wrap(entry.Yaw - best.Yaw)) > tune.CONE then continue end
		table.insert(picked, entry)
	end
	return picked
end

-- `pod` spits a volley at `picked` now (the server's volley): its stalk turns first, the thorns leave on the clip's
-- Fire and each is dealt where it lands; every client is told (podFx.Spit).
local function volley(show, bog, pod, picked: { any }, t: number)
	local core = show.Cores.BogCore
	local thorns, interval, damage, turnRate = statsOf(show, pod, t)
	local first = picked[1]
	local aim = core.Wrap(first.Yaw - pod.Yaw)
	local turn = core.TurnSeconds(core.Wrap(aim - pod.Aim), turnRate)
	pod.Aim = aim
	local mouth = pod.At + UP * core.MouthOf(pod.Level).Y * pod.Size
	local fireAt = t + turn + (if pod.IsGiant then core.BEATS.GiantSpitFire else core.BEATS.SpitFire)
	local ids = table.create(thorns)
	for thorn = 1, thorns do
		local zombie = picked[(thorn - 1) % #picked + 1].Zombie
		ids[thorn] = zombie.Id
		local distance = (Zombies.Chest(zombie) - mouth).Magnitude
		table.insert(
			bog.Owed,
			{ At = fireAt + distance / core.Pod.THORN_SPEED, Zombie = zombie, Damage = damage, From = pod.At }
		)
	end
	show.Fx.podFx.Spit(pod.Id, ids)
	pod.NextSpitAt = t + turn + interval
end

-- A pod sprouted at `at` facing away from the hero, its seed flying `seconds` (Spitter Pod's), or the giant (level
-- BogCore.Giant.LEVEL) erupting after its rumble, drawn `size` times its size (a case's ceiling). `way`: where it faces
-- instead.
local function sprout(show, bog, at: Vector3, level: number, seconds: number, t: number, size: number?, way: Vector3?)
	local core = show.Cores.BogCore
	bog.NextPod += 1
	local id = podId(bog.NextPod)
	local floor = at * FLAT + UP * show.FloorY
	local yaw = core.Yaw(way or flat(floor - show.Feet))
	local isGiant = level == core.Giant.LEVEL
	show.Fx.podFx.Sprout(id, bog.Id, floor, yaw, level, seconds, size)
	local pod = {
		Id = id,
		At = floor,
		Yaw = yaw,
		Level = level,
		IsGiant = isGiant,
		LandsAt = t + seconds,
		ReadyAt = t + seconds + (if isGiant then core.Giant.READY else core.Pod.READY),
		NextSpitAt = 0,
		NextGlobAt = if isGiant then t + seconds + core.Giant.READY + core.Giant.GLOB_EVERY * 0.5 else math.huge,
		Aim = 0,
		Health = 1,
		OvergrownUntil = bog.OvergrownUntil or 0,
		Biters = {},
		BiterCount = 0,
		Size = size or 1,
	}
	table.insert(bog.Pods, pod)
	return pod
end

-- The giant's ball of sap (the server's glob): at the feet of the body in its reach with the most round it, landing
-- GLOB_FLIGHT later as a blow on every body within Overgrowth's Radius.
local function glob(show, bog, pod, t: number)
	local giant = show.Cores.BogCore.Giant
	local ability = show.Abilities.Overgrowth
	local best, bestCount = nil, 0
	for _, zombie in show.Zombies do
		if not isFree(zombie) or ((zombie.Feet - pod.At) * FLAT).Magnitude > giant.REACH then continue end
		local count = 0
		for _, other in show.Zombies do
			if isFree(other) and ((other.Feet - zombie.Feet) * FLAT).Magnitude <= ability.Radius then
				count += 1
			end
		end
		if count > bestCount then
			best, bestCount = zombie.Feet, count
		end
	end
	if not best then return end
	show.Fx.podFx.Glob(pod.Id, best, giant.GLOB_FLIGHT)
	table.insert(bog.Owed, {
		At = t + giant.GLOB_FLIGHT,
		Spot = best,
		Radius = ability.Radius,
		Damage = ability.Damage * giant.GLOB_SHARE,
		From = best,
	})
end

-- A toad's landing dealt (an owed blow with a Landing): where its body is now (or was planned, once it has died), the
-- body squashed down and slammed flat, the rest of the splash thrown out of it (the bullfrog's high).
local function landFrog(show, blow)
	local frog = blow.Frog
	local struck = blow.Struck
	local at = if struck and Zombies.IsAlive(struck) then struck.Feet else blow.Landing.At * FLAT + UP * show.FloorY
	local grace = show.Cores.FrogCore.Tune.GRACE
	if struck then deal(show, struck, frog.Squash, at, UP * -Game.SQUASH_DOWN) end
	for _, zombie in show.Zombies do
		if zombie == struck or not Zombies.IsAlive(zombie) then continue end
		local off = (zombie.Feet - at) * FLAT
		local distance = off.Magnitude
		if distance > frog.Radius + grace + Game.BODY_RADIUS then continue end
		local away = if distance > 0.2 then off / distance else Vector3.xAxis
		local launch = if frog.IsBull
			then away * Game.BULL_OUT + UP * Game.BULL_UP
			else away * Game.SPLASH_OUT + UP * Game.SPLASH_UP
		deal(show, zombie, frog.Splash, at, launch)
	end
end

-- Every blow owed by now dealt: a thorn on its body, a toad's landing, a ball of sap on every body round where it
-- lands.
local function payOwed(show, bog, t: number)
	local owed = bog.Owed
	for index = #owed, 1, -1 do
		local blow = owed[index]
		if t < blow.At then continue end
		table.remove(owed, index)
		if blow.Landing then
			landFrog(show, blow)
			continue
		end
		local zombie = blow.Zombie
		if zombie then
			deal(show, zombie, blow.Damage, blow.From, blow.Launch)
			continue
		end
		show.Blasts.Add(blow.Spot, blow.Radius)
		for _, other in show.Zombies do
			if not Zombies.IsAlive(other) or ((other.Feet - blow.Spot) * FLAT).Magnitude > blow.Radius then continue end
			deal(show, other, blow.Damage, blow.Spot)
		end
	end
end

-- From beat.At on, every frame: the bodies a move carries placed where it draws them, each standing pod spitting
-- when it may (and the giant throwing its balls), the blows owed dealt, and the bodies walking past a pod sent at it to
-- bite it (Zombies' prey: Director chases it instead of the hero), each swing a bite that knocks it and wears it.
function BogMoves.Pods(show, beat)
	local bog = bogOf(show)
	local hero = show.Hero
	return function(t: number)
		if t < beat.At then return false end
		-- Mounted once the hero has been placed (its first pose): before it, its root stands where the body it was
		-- copied from does (the player's, in the theatre).
		if not bog.IsRiding and hero.Frames.Root then ride(show, bog) end
		-- What a world show hears (the spitter shoulders play their own sounds).
		local spitters = hero.Spitters
		if spitters then spitters.IsHushed = not show.IsHeard() end

		for _, zombie in show.Zombies do
			local driver = zombie.Driver
			if not driver then continue end
			local frame = if Zombies.IsAlive(zombie) then driver() else nil
			if frame then
				Zombies.Carry(zombie, frame, show.Clock)
			else
				zombie.Driver = nil
				if zombie.State == "Carried" then Zombies.Release(zombie) end
			end
		end

		for _, pod in bog.Pods do
			if t < pod.ReadyAt then continue end
			if pod.IsGiant and t >= pod.NextGlobAt then
				pod.NextGlobAt = t + show.Cores.BogCore.Giant.GLOB_EVERY
				glob(show, bog, pod, t)
			end
			if t < pod.NextSpitAt then continue end
			local thorns, _, _, _, reach = statsOf(show, pod, t)
			local picked = pickTargets(show, pod, thorns, reach)
			if #picked == 0 then
				pod.NextSpitAt = t + Game.LOOK_AGAIN
				continue
			end
			volley(show, bog, pod, picked, t)
		end
		payOwed(show, bog, t)

		-- The biters: let go once dead; new ones taken from the bodies walking past.
		for _, pod in bog.Pods do
			if pod.IsGiant or t < pod.LandsAt then continue end
			for zombie in pod.Biters do
				if Zombies.IsUp(zombie) and not zombie.Driver then continue end
				pod.Biters[zombie] = nil
				pod.BiterCount -= 1
				if zombie.Prey == pod.At then
					zombie.Prey = nil
					zombie.PreyNear = nil
				end
			end
			for _, zombie in show.Zombies do
				if pod.BiterCount >= Game.BITERS then break end
				if zombie.Prey or not zombie.IsChasing or not isFree(zombie) then continue end
				if ((zombie.Feet - pod.At) * FLAT).Magnitude > Game.BITE_REACH then continue end
				pod.Biters[zombie] = true
				pod.BiterCount += 1
				zombie.Prey = pod.At
				zombie.PreyNear = show.Cores.BogCore.Pod.HALF + Game.BITE_NEAR
			end
			for zombie in pod.Biters do
				if zombie.State ~= "Attack" then
					zombie.BiteTold = false
					continue
				end
				if zombie.BiteTold or zombie.Since < Game.BITE_AT then continue end
				zombie.BiteTold = true
				pod.Health = math.max(pod.Health - Game.BITE_SHARE, Game.WORN_LEAST)
				show.Fx.podFx.Worn(pod.Id, pod.Health, true)
			end
		end
		return false
	end
end

-- ============================== The hands ==============================

-- The left hand off the launcher for a toss (`since` the release, a seed or a feed): drawn back low, flung out up
-- ahead through the release, and home on the grip; the chest pitched into it and the head with a flick (the client
-- kind's stance), the body turned to `way`. True while it has the body.
local function toss(show, pose, since: number, way: Vector3): boolean
	if since < -0.35 or since > 0.45 then return false end
	local hero = show.Hero
	pose.At = show.Feet
	pose.Way = lerpWay(show.Way, way, (since + 0.35) / 0.25)
	if since >= -0.1 then show.Way = way end
	show.HeroModule.FrogFree(hero)
	local wind = smooth((since + 0.35) / 0.25)
	local fling = smooth((since + 0.06) / 0.14)
	pose.Hand = show.HeroModule.FREE_HAND:Lerp(HAND.Back:Lerp(HAND.Fling, fling), wind)
	local stance = held(since, 0.08, Game.THROW_SECONDS, 0.2)
	pose.Chest += Game.THROW_CHEST * stance + 0.08 * (1 - fling) * wind
	pose.HeadPitch += Game.THROW_NOD * stance
	pose.Twist += 0.25 * wind * (1 - fling) - 0.15 * stance
	return true
end

-- ============================== Spitter Pod ==============================

-- Spitter Pod (beat: At, Spot): a seed tossed out of the left hand at the release (beat.At), flying the ability's
-- FlightSeconds onto beat.Spot, where a pod bursts out of the floor facing away from the Mandrake; the shoulders'
-- pods play the toss.
function BogMoves.Seed(show, beat)
	local bog = bogOf(show)
	local hero = show.Hero
	local isTossed = false
	return function(t: number, _, pose)
		local since = t - beat.At
		local way = flat(beat.Spot - show.Feet)
		if not toss(show, pose, since, way) then return false end
		if since >= 0 and not isTossed then
			isTossed = true
			sprout(show, bog, beat.Spot, 1, beat.Seconds or show.Abilities.SpitterPod.FlightSeconds, t)
			show.HeroModule.SpittersCue(hero, "Toss")
			show.HeroModule.Kick(hero, 0.2)
			show.Cue("Ability", "PodThrowCall", show.Feet)
		end
		return true
	end
end

-- Spitter Pod aimed at one of its pods (beat: At, Pod: its index among the show's pods): fed, it grows to its next
-- level a beat after the toss (the server's word), whole again.
function BogMoves.Feed(show, beat)
	local bog = bogOf(show)
	local hero = show.Hero
	local isTossed, isGrown = false, false
	return function(t: number, _, pose)
		local since = t - beat.At
		local pod = bog.Pods[beat.Pod]
		if not pod then return false end
		if since >= 0.12 and not isGrown then
			isGrown = true
			pod.Level = math.min(pod.Level + 1, #show.Cores.BogCore.LEVELS)
			pod.Health = 1
			show.Fx.podFx.Grow(pod.Id, pod.Level)
		end
		if not toss(show, pose, since, flat(pod.At - show.Feet)) then return false end
		if since >= 0 and not isTossed then
			isTossed = true
			show.HeroModule.SpittersCue(hero, "Toss")
			show.HeroModule.Kick(hero, 0.2)
			show.Cue("Ability", "PodThrowCall", show.Feet)
		end
		return true
	end
end

-- ============================== The Frog Launcher ==============================

-- A shot of the Frog Launcher at beat.Aim (beat.At; beat.Count: its number, FrogCore's bullfrog every BULL_EVERY-th),
-- planned as the server plans it (FrogCore.Plan over the bodies standing, from the head) and drawn as every client
-- draws it (frogFx, the launcher's pieces frogAction's): the body turned to it and the launcher swung onto it first,
-- each landing dealt on its beat (its body squashed, the rest of its splash hit).
function BogMoves.Shoot(show, beat)
	local bog = bogOf(show)
	local hero = show.Hero
	local gun = show.Gun
	local core = show.Cores.FrogCore
	local isFired = false
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < -0.45 or since > 0.5 then return false end
		local way = flat(beat.Aim - show.Feet)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, way, (since + 0.45) / 0.3)
		if since >= -0.15 then show.Way = way end
		show.HeroModule.FrogAim(hero, beat.Aim)
		if since < 0 or isFired then return true end
		isFired = true
		local count = beat.Count
		show.HeroModule.FrogFire(hero, count, gun)

		-- The server's plan, over the bodies standing where it has them.
		local prey = {}
		local byId = {}
		for _, zombie in show.Zombies do
			if not isFree(zombie) then continue end
			local body = {
				Id = zombie.Id,
				At = zombie.Feet,
				Height = zombie.Height,
				Radius = Game.BODY_RADIUS,
				IsBoss = false,
				Left = healthOf(show, zombie),
			}
			table.insert(prey, body)
			byId[zombie.Id] = zombie
		end
		local eye = show.Feet + UP * show.Cores.GunsCore.Tune.EYE_HEIGHT * show.Size
		local plan = { Landings = {}, Start = eye, PlopAt = beat.Aim, PlopBeat = 0, IsBull = false }
		core.Plan(prey, eye, beat.Aim, count, gun, function()
			return show.FloorY
		end, plan)
		local frog = show.Fx.frogFx.Fire({
			Holder = hero.Model,
			Tool = nil,
			Gun = gun,
			IsOwn = false,
			Muzzle = function()
				return show.HeroModule.FrogMuzzle(hero)
			end,
			NearScale = 1,
			Lying = function()
				return show.HeroModule.FrogLying(hero)
			end,
			Origin = eye,
			Aim = if plan.Landings[1] then plan.Landings[1].At else plan.PlopAt,
			Count = count,
		})
		show.Fx.frogFx.Plan(frog, plan.Start, plan.Landings, plan.PlopAt, plan.PlopBeat)

		-- Each landing dealt on its beat (Spells/Frog): the body under it squashed, every other within the splash hit.
		local radius, squash, splash = core.Splash(gun, plan.IsBull)
		local stats = { Radius = radius, Squash = squash, Splash = splash, IsBull = plan.IsBull }
		for _, landing in plan.Landings do
			table.insert(
				bog.Owed,
				{ At = t + landing.Beat, Landing = landing, Struck = byId[landing.Id], Frog = stats }
			)
		end
		show.HeroModule.Kick(hero, 0.25)
		return true
	end
end

-- ============================== Big Bite ==============================

-- `at` kept on the scene's floor, a body's width inside its edge (a case's walls and glass), at the floor's height.
local function onFloor(show, at: Vector3): Vector3
	local floor = show.Scene.Floor
	local half = floor.Size / 2 - Vector2.new(1.5, 1.5)
	local middle = floor.Middle
	return Vector3.new(
		math.clamp(at.X, middle.X - half.X, middle.X + half.X),
		show.FloorY,
		math.clamp(at.Z, middle.Z - half.Y, middle.Z + half.Y)
	)
end

-- Big Bite (beat: At, Spot): the left hand slammed down at the floor and the chest after it, and the server's bite:
-- every body standing within the ability's Radius of beat.Spot hooked (the nearest MAX_HOOKED), dragged into its knot
-- and bitten (BogCore.Bite's beats: the snap the ability's Damage, every pod within POD_REACH spitting a volley into
-- the knot with it, each chew CHEW_SHARE of it), what the jaws kill pulled under, what lives spat out of the knot over
-- its swamp. Drawn by biteFx, the shoulders' pods playing the jaws' beats.
function BogMoves.Bite(show, beat)
	local bog = bogOf(show)
	local hero = show.Hero
	local core = show.Cores.BogCore
	local tune = core.Bite
	local ability = show.Abilities.BigBite
	local hooked = nil
	local dealt = 0
	local beats = { tune.SNAP, tune.CHEW1, tune.CHEW2, tune.SPIT }
	local center = beat.Spot * FLAT + UP * show.FloorY
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < -0.3 then return false end
		if not hooked then
			if since < 0 then
				pose.At = show.Feet
				pose.Way = lerpWay(show.Way, flat(center - show.Feet), (since + 0.3) / 0.25)
				show.HeroModule.FrogFree(hero)
				pose.Hand = HAND.Back:Lerp(HAND.Floor, smooth((since + 0.3) / 0.3) * 0.3)
				return true
			end
			show.Way = flat(center - show.Feet)
			local found = {}
			for _, zombie in show.Zombies do
				if not isFree(zombie) then continue end
				local distance = ((zombie.Feet - center) * FLAT).Magnitude
				if distance <= ability.Radius then table.insert(found, { Zombie = zombie, Distance = distance }) end
			end
			table.sort(found, function(a, b)
				return a.Distance < b.Distance
			end)
			hooked = {}
			local ids = {}
			for index = 1, math.min(#found, tune.MAX_HOOKED) do
				hooked[index] = found[index].Zombie
				ids[index] = found[index].Zombie.Id
			end
			show.Fx.biteFx.Cast(bog.Id, center, ability.Radius, ability.Duration, ids, {}, show.Feet)
			show.HeroModule.SpittersCue(hero, "Bite")
			show.HeroModule.Kick(hero, 0.45)
			show.Cue("Ability", "BiteCall", show.Feet)
		end

		-- The server's beats.
		while dealt < #beats and since >= beats[dealt + 1] do
			dealt += 1
			local living = {}
			for _, zombie in hooked do
				if Zombies.IsAlive(zombie) then table.insert(living, zombie) end
			end
			if dealt == 1 then
				-- Every pod near the knot spits a whole volley into it as the jaws snap (Pods.VolleyAt).
				for _, pod in bog.Pods do
					if t < pod.ReadyAt or ((pod.At - center) * FLAT).Magnitude > tune.POD_REACH then continue end
					local thorns, _, _, _, reach = statsOf(show, pod, t)
					local picked = pickTargets(show, pod, thorns, reach, living)
					if #picked > 0 then volley(show, bog, pod, picked, t) end
				end
				show.Shake(0.5)
				show.Stop(0.08)
			end
			local damage = if dealt == 1
				then ability.Damage
				elseif dealt < 4 then ability.Damage * tune.CHEW_SHARE
				else 0
			for _, zombie in living do
				if dealt == 4 then
					-- Spat out of the knot: shoved out SPIT_PUSH and as far again as it was from the middle, thrown up.
					local out = (zombie.Feet - center) * FLAT
					local distance = out.Magnitude
					local way = if distance > 0.1 then out / distance else Vector3.xAxis
					local seconds = 2 * tune.SPIT_TOSS / Game.GRAVITY
					local from = Zombies.GroundFrame(zombie.Feet, zombie.Facing)
					local to = onFloor(show, zombie.Feet * FLAT + way * (tune.SPIT_PUSH + distance * 2))
					local thrownAt = t
					zombie.IsThrown = true
					zombie.Driver = function(): CFrame?
						local u = (show.Clock - thrownAt) / seconds
						if u >= 1 then
							zombie.IsThrown = false
							return nil
						end
						local lift = tune.SPIT_TOSS * seconds * u * (1 - u)
						local spin = CFrame.fromAxisAngle(flat(way):Cross(UP), -u * math.pi * 2)
						return CFrame.new(from.Position:Lerp(to, u) + UP * lift) * spin * from.Rotation
					end
					continue
				end
				zombie.Health = healthOf(show, zombie) - damage
				if zombie.Health > 0 then
					Zombies.Hit(zombie, show.Clock)
					continue
				end
				-- Killed in the jaws: pulled under where it is held.
				zombie.Driver = nil
				Zombies.Sink(zombie, Game.SINK_DELAY, Game.SINK_SPEED)
			end
		end

		if since > Game.CALL_SECONDS + 0.35 then return dealt < #beats end
		pose.At = show.Feet
		pose.Way = show.Way
		show.HeroModule.FrogFree(hero)
		local call = held(since, 0.08, Game.CALL_SECONDS, 0.3)
		pose.Hand = HAND.Back:Lerp(HAND.Floor, 0.3 + 0.7 * smooth(since / 0.08))
		pose.Chest += Game.CALL_CHEST * call
		pose.HeadPitch += Game.CALL_NOD * call
		pose.Drop += 0.25 * call
		return true
	end
end

-- ============================== Overgrowth ==============================

-- Overgrowth (beat: At, Spot, Seconds, Size: the giant drawn smaller under a case's ceiling, its slam's reach and
-- throw with it): the free arm thrown up to the sky, the chest back and the head up (the client kind's call), the
-- shoulders' pods roaring; every pod mended and overgrown for Seconds (podFx.Overgrow, spitting
-- twice as often and a quarter harder), the jungle bursting round the Mandrake, and the Giant Pod erupting at
-- beat.Spot after its rumble, its slam on the clip's beat a blow on every body within the ability's BlastRadius, thrown
-- up and out (Pods.Slam). As it ends (OvergrowthEnded) the giant collapses back into the floor and the pods wilt back.
function BogMoves.Overgrowth(show, beat)
	local bog = bogOf(show)
	local hero = show.Hero
	local core = show.Cores.BogCore
	local giant = core.Giant
	local ability = show.Abilities.Overgrowth
	local seconds = beat.Seconds or ability.Duration
	local giantPod = nil
	local isSlammed, isOver = false, false
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < -0.25 then return false end
		if giantPod and not isOver and since >= seconds then
			isOver = true
			show.Fx.podFx.Wither(giantPod.Id, false)
			table.remove(bog.Pods, table.find(bog.Pods, giantPod))
			show.HeroModule.SpittersCue(hero, "Wilt")
		end
		if since >= 0 and not giantPod then
			bog.OvergrownUntil = t + seconds
			for _, pod in bog.Pods do
				pod.Health = 1
				pod.OvergrownUntil = t + seconds
				show.Fx.podFx.Mend(pod.Id)
				show.Fx.podFx.Worn(pod.Id, 1, false)
				show.Fx.podFx.Overgrow(pod.Id, seconds)
			end
			show.Fx.podFx.OvergrowOwner(bog.Id, seconds)
			giantPod = sprout(show, bog, beat.Spot, giant.LEVEL, giant.RUMBLE, t, beat.Size)
			show.HeroModule.SpittersCue(hero, "Overgrow", seconds)
			show.HeroModule.Kick(hero, 0.5)
			show.Cue("Ability", "OvergrowthCall", show.Feet)
		end
		if giantPod and not isSlammed and since >= giant.RUMBLE + core.BEATS.EruptSlam then
			isSlammed = true
			local size = giantPod.Size
			local reach = (ability.BlastRadius + giant.HALF) * size
			local flight = 2 * giant.SLAM_TOSS / Game.GRAVITY
			show.Blasts.Add(giantPod.At, reach)
			for _, zombie in show.Zombies do
				if not isFree(zombie) then continue end
				local off = (zombie.Feet - giantPod.At) * FLAT
				local distance = off.Magnitude
				if distance > reach then continue end
				local way = if distance > 0.1 then off / distance else Vector3.xAxis
				deal(
					show,
					zombie,
					ability.Damage * giant.SLAM_SHARE,
					giantPod.At,
					way * ((reach + giant.SLAM_SHOVE * size - distance) / flight)
						+ UP * giant.SLAM_TOSS * math.sqrt(size)
				)
			end
			show.Shake(0.9)
			show.Stop(0.1)
		end
		if since > Game.ROAR_SECONDS + 0.4 then return false end
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, flat(beat.Spot - show.Feet), (since + 0.25) / 0.25)
		if since >= 0 then show.Way = flat(beat.Spot - show.Feet) end
		show.HeroModule.FrogFree(hero)
		local call = held(since + 0.1, 0.15, Game.ROAR_SECONDS, 0.35)
		pose.Hand = show.HeroModule.FREE_HAND:Lerp(HAND.Sky, call)
		pose.Chest += Game.ROAR_CHEST * call
		pose.HeadPitch += Game.ROAR_NOD * call
		show.HeroModule.FrogAim(hero, show.Feet + show.Way * 20 + UP * 14)
		return true
	end
end

-- ============================== The ending ==============================

-- The ending (beat: At, Face, Look): turned to the lens, the launcher carried on the right shoulder in the right hand
-- alone and aimed at beat.Look (the toad in its dish beside the head, looking out), the left hand on its toad's horns
-- (by its side on foot), in its garden: breathing in the chest, the head looking out over the field and back, the
-- shoulders' pods breathing and twitching on their own (Spitters), the toad croaking on its own beat (frogAction). The
-- game's two-handed carry seen from the front put the left arm across the face. Whatever still stands is the pods' to
-- finish (the giant's reach covers the field).
function BogMoves.Stand(show, beat)
	local hero = show.Hero
	local lens = nil
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < 0 then return false end
		lens = lens or flat(beat.Face or show.Way)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, lens, since / 0.7)
		if since >= 0.7 then show.Way = lens end
		show.HeroModule.FrogAim(hero, beat.Look)
		show.HeroModule.FrogFree(hero)
		local breathe = math.sin(since * 2 * math.pi / 3)
		-- Riding, the free hand stays on the toad's horns (Hero's seat).
		if not hero.SeatOf then pose.Hand = HAND.Side + Vector3.new(0, 0.04 * breathe, 0) end
		pose.Chest += 0.03 + 0.025 * breathe
		pose.Drop += 0.015 * (1 - breathe)
		pose.HeadTurn += 0.12 * math.sin(since * 2 * math.pi / 6) - 0.05
		pose.HeadPitch += 0.03 + 0.02 * breathe
		return true
	end
end

-- The ending's trick (beat: At, the seed leaving the hand; Spot; Face, where the plant looks), laid over Stand: a seed
-- lobbed underarm down beside the Mandrake, the pod it bursts into raised out of the floor by the hand in two pulls, a
-- level each, the second thrown up to the sky, and the hand home to the hip, the plant left standing by it.
function BogMoves.Raise(show, beat)
	local bog = bogOf(show)
	local hero = show.Hero
	local sample = {}
	local pod = nil
	local grown = 0
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < RAISE[1].At or since > RAISE[#RAISE].At then return false end
		Keys.Sample(RAISE, since, sample)
		pose.Hand = (pose.Hand or HAND.Side) + sample.Hand - HAND.Side
		pose.Chest += sample.Chest
		pose.Twist += sample.Twist
		pose.Drop += sample.Drop
		pose.HeadPitch += sample.Head
		pose.HeadTurn += sample.Turn
		if since >= 0 and not pod then
			local seconds = show.Abilities.SpitterPod.FlightSeconds
			pod = sprout(show, bog, beat.Spot, 1, seconds, t, nil, beat.Face and flat(beat.Face))
			show.HeroModule.SpittersCue(hero, "Toss")
			show.HeroModule.Kick(hero, 0.2)
			show.Cue("Ability", "PodThrowCall", show.Feet)
		end
		local pulls = if since >= RAISE_2 then 2 elseif since >= RAISE_1 then 1 else 0
		if pod and grown < pulls then
			grown = pulls
			pod.Level += 1
			show.Fx.podFx.Grow(pod.Id, pod.Level)
			show.Shake(0.15 * pulls)
			if pulls == 2 then show.HeroModule.SpittersCue(hero, "Bite") end
		end
		return false
	end
end

-- ============================== Stepping ==============================

-- The Mandrake's effects stepped one frame (a show that steps its own: the card's and the film's; the lobby steps
-- the same modules for a world show), the launcher's pieces with them.
function BogMoves.StepFx(show, dt: number, scale: number)
	local fx = show.Fx
	fx.podFx.Step(dt)
	fx.biteFx.Step()
	fx.frogFx.Step(scale)
	if fx.toadRide then fx.toadRide.Step(scale) end
	local frogAction = show.Hero.ActionModule
	if frogAction then frogAction.Step(os.clock()) end
end

-- Whatever of the show's the Mandrake's effects still draw let go (a show cut short): its pods, bites and toads, the
-- toad it rides, and the bodies it lent frogFx.
function BogMoves.Clear(show)
	local bog = show.Bog
	if not bog then return end
	local fx = show.Fx
	for _, pod in bog.Pods do
		fx.podFx.Remove(pod.Id)
	end
	fx.frogFx.Drop(show.Hero.Model)
	if bog.IsRiding and fx.toadRide then fx.toadRide.Unwear(show.Hero.Model) end
	if bog.Bodies.Near == bog.Near then bog.Bodies.Near = bog.OwnNear end
end

return BogMoves
