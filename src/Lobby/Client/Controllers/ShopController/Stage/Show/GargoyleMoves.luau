-- The Gargoyle's moves in a show (Moves' contract: GargoyleMoves[beat.Move](show, beat) makes a step, true while it
-- has the body), each drawn through the game's own Gargoyle effects (statueFx over gargoyleFx, boulderFx, wingsFx) on
-- GargoyleCore's and BoulderCore's numbers as the caster's client draws them, with the server's part played here as
-- its kinds play it (AbilityService's StoneWard, Shatter and Awakening, WeaponService's Spells/Boulder) and the
-- Gargoyle's previews show it (Assets/effects/gargoyle/preview_gargoyle.luau, Assets/effects/boulder/
-- preview_boulder.luau): where a statue lands and what its landing throws, whom each shard goes for, what each awake
-- statue hunts and when its swoop lands, what a rock goes through and where it bursts. The Gargoyle flies on its worn
-- wings (Hero's wingbeat) and holds the Boulder in its right hand (Hero's rock hold), the left free for its calls.
--
-- The effects find the show's bodies through their own callbacks (statueFx.BodyChest by each zombie's negative id,
-- CharacterChest by the scene's caster id: Routes). statueFx's and boulderFx's sound and shake hooks carry no caster:
-- one fired near the show's hero is the show's, and is voiced only while the show is heard (show.IsHeard). Zombies
-- that pass a standing statue go for it and bite it (the Stone Heart breaking their teeth), as a match's do.
local Flight = require(script.Parent:WaitForChild("Flight"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local GargoyleMoves = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- The game's numbers where they live in a client kind or a server one no show can require: the casters' stances
-- (AbilityController's Kinds/StoneWard, Shatter, Awakening), the Gargoyle's own shatter (its grit and burst), the
-- Awakening's top up (the server kind's TOP_UP, RING, DROP, DROP_GAP, FLY_LEAST, HEIGHT), what a landing kills is
-- thrown out of (StoneWard's BLAST_UNDER, BLAST_REACH), the Stone Heart's bite (a biter's swing lands BITE_AT into it
-- and chips it).
local Game = table.freeze({
	CALL_CHEST = -0.22,
	CALL_NOD = -0.2,
	CALL_SECONDS = 0.4,
	GATHER_CHEST = -0.18,
	GATHER_DROP = 0.35,
	OPEN_CHEST = 0.3,
	OPEN_NOD = 0.25,
	OPEN_SECONDS = 0.45,
	ROAR_CHEST = 0.34,
	ROAR_NOD = 0.5,
	ROAR_SECONDS = 0.9,
	GATHER = { Inward = NumberRange.new(9, 12), Grit = NumberRange.new(3, 5), Glow = NumberRange.new(1, 1) },
	GATHER_WAVES = 3,
	SELF_BURST = {
		Core = NumberRange.new(1, 1),
		Chips = NumberRange.new(12, 16),
		Pixels = NumberRange.new(9, 12),
		Shade = NumberRange.new(2, 4),
		Dust = NumberRange.new(2, 3),
	},
	SELF_SHOCK = 6,
	TOP_UP = 4,
	RING = 9,
	DROP = 0.35,
	DROP_GAP = 0.14,
	FLY_LEAST = 0.35,
	HEIGHT = 9,
	BLAST_UNDER = 1.5,
	BLAST_REACH = 11,
	BITE_AT = 0.3,
	-- A body after the hero within BITE_REACH of a standing statue goes for it instead, BITERS at most a statue.
	BITE_REACH = 9,
	BITERS = 3,
	-- What the shakes the effects ask for (CameraController's units) are worth on the show's lens.
	SHAKE_SHARE = 0.3,
	-- A body thrown up falls at this (the ragdoll's: Workspace's gravity at its GRAVITY_SCALE), for a toss's flight.
	GRAVITY = 118,
	-- A hook fired within this of the hero is the show's.
	NEAR = 90,
})

-- The wings' cues as Passives/StoneHeart voices them (a Gust has none: the Flap before it is the stroke's), and which
-- of them are a beat's, unvoiced while a cast holds the wings.
local WING_SOUNDS =
	table.freeze({ Flap = "StatueFlap", Surge = "StatueLeap", Land = "StatueBrake", Brake = "StatueBrake" })
local WING_BEATS = table.freeze({ Flap = true, Surge = true, Gust = true })

-- The free left hand's keys (torso space): hung out (Hero's rest), thrust down at the floor (a statue's call), thrown
-- up to the sky (the roar), flung wide (Shatter's fire) and held out a little ahead (the ending).
local HAND = table.freeze({
	Floor = Vector3.new(-1.45, -1.55, -1.05),
	Sky = Vector3.new(-1.35, 2.35, -0.35),
	Wide = Vector3.new(-2.1, 0.6, -0.4),
	Gather = Vector3.new(-0.7, 0.1, -1.2),
	Out = Vector3.new(-1.5, -0.55, -0.85),
	-- Thrust out at shoulder height after a statue it sends (the Awakening's orders).
	Point = Vector3.new(-1.15, 0.55, -1.95),
})

-- A flight's lean into where it goes (Fly, Flight's terms); the wings' own lean into the speed is Hero's.
local FLIGHT: Flight.TTilt = table.freeze({
	AccelLean = 0.014,
	SideBank = 0.022,
	Most = 0.26,
})
-- The Awakening's orders (Awaken): one at most every ORDER_GAP seconds, the body turned at most ORDER_TURN radians
-- off its way toward the statue's target; the body drifting DRIFT studs out into the field and DRIFT_SIDE across, back
-- home as the statues' time ends.
local COMMAND = table.freeze({
	ORDER_GAP = 0.85,
	ORDER_TURN = math.rad(55),
	DRIFT = 3,
	DRIFT_SIDE = 1.6,
})

local function flat(v: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 1e-3 then f.Unit else -Vector3.zAxis
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- `way` turned toward `toward` (flat), at most `most` radians.
local function turnedToward(way: Vector3, toward: Vector3, most: number): Vector3
	local angle = math.atan2(way:Cross(toward).Y, way:Dot(toward))
	local turn = math.clamp(angle, -most, most)
	return CFrame.fromAxisAngle(UP, turn):VectorToWorldSpace(way)
end

local function lerpWay(from: Vector3, to: Vector3, share: number): Vector3
	return flat(from:Lerp(to, smooth(share)))
end

-- A pose that comes in over `rise` and goes back over `fall` from `seconds` on: 0 to 1 to 0 (a stance held).
local function held(since: number, rise: number, seconds: number, fall: number): number
	if since < 0 then return 0 end
	return smooth(since / rise) * (1 - smooth((since - seconds) / fall))
end

-- ============================== The Gargoyle's own state on a show ==============================

local function bodyOf(show, id: number)
	return show.ZombieOf[id]
end

-- How much health a body has left in the show (the scene's for its kind, else its enemy data's).
local function healthOf(show, zombie): number
	if not zombie.Health then
		local given = show.Scene.Health
		zombie.Health = (given and given[zombie.Kind]) or (zombie.Data and zombie.Data.BaseMaxHealth) or 60
	end
	return zombie.Health
end

-- A blow of `damage` on `zombie`: killed (thrown as a match corpse, out of the nearest blast) if it has no health
-- left, else hit.
local function deal(show, zombie, damage: number, from: Vector3, launch: Vector3?)
	if not Zombies.IsAlive(zombie) then return end
	zombie.Health = healthOf(show, zombie) - damage
	if zombie.Health > 0 then
		Zombies.Hit(zombie, show.Clock)
		return
	end
	Zombies.Kill(zombie, from, launch)
end

-- A blow on the floor at `at` (a statue's landing, a swoop's): every body standing within `reach` (and `height` up or
-- down) dealt `damage`, thrown up at `toss` and out to `shove` past the reach, as the server's Push and Toss throw it.
local function tossOut(show, at: Vector3, reach: number, shove: number, toss: number, damage: number, height: number)
	show.Blasts.Add(at - UP * Game.BLAST_UNDER, Game.BLAST_REACH)
	local seconds = 2 * toss / Game.GRAVITY
	for _, zombie in show.Zombies do
		if not Zombies.IsUp(zombie) or math.abs(zombie.Feet.Y - at.Y) > height then continue end
		local out = (zombie.Feet - at) * FLAT
		local distance = out.Magnitude
		if distance > reach then continue end
		local way = if distance > 0.1 then out / distance else Vector3.xAxis
		local past = math.max(reach + shove - distance, shove)
		deal(show, zombie, damage, at, way * (past / seconds) + UP * toss)
	end
	show.Stop(0.05)
end

-- A rock's trace counts no body a boss (a show has none).
local function isNeverBoss(): boolean
	return false
end

-- The Gargoyle's state on `show`, made by the first Gargoyle move: the routes from the effects' callbacks to the
-- show's bodies, its hooks, its statues by id, and the rock in its hand.
local function gargoyleOf(show)
	local gargoyle = show.Gargoyle
	if gargoyle then return gargoyle end
	local fx = show.Fx
	gargoyle = {
		Id = show.CasterId,
		-- Its statues, oldest first.
		Order = {},
		NextStatue = 0,
		-- The rock: how many it has thrown, when the last left (the next forms from then; before any, from FormFrom),
		-- the throw waiting to leave the palm, the bodies and bursts its flights still owe, and whether the timed
		-- press's ring is drawn on it.
		Count = 0,
		ThrownAt = -math.huge,
		FormFrom = 0,
		Pending = nil,
		Owed = {},
		IsRing = false,
	}
	show.Gargoyle = gargoyle

	-- The bodies, as statueFx asks for them; the hero's chest for its own shards.
	local function chestOf(id: number): Vector3?
		local zombie = bodyOf(show, id)
		if not zombie or not Zombies.IsAlive(zombie) then return nil end
		return Zombies.Chest(zombie)
	end
	for index in show.Scene.Zombies do
		show.On(fx.statueFx, "BodyChest", show.BodyId(index), chestOf)
	end
	show.On(fx.statueFx, "CharacterChest", gargoyle.Id, function(): Vector3
		return show.Hero.Torso.Position + UP * 0.6
	end)

	-- Their sound and shake hooks carry no caster: one fired near the hero is the show's.
	local function near(at: Vector3?): boolean
		if typeof(at) ~= "Vector3" then return true end
		return (at - show.Hero.Root.Position).Magnitude < Game.NEAR * show.Size
	end
	show.Hook(fx.statueFx, "OnCue", function(own, name: string, at: Vector3)
		if not near(at) then return false end
		if own and show.IsHeard() then own(name, at) end
		return true
	end)
	show.Hook(fx.statueFx, "OnShake", function(_, at: Vector3, strength: number)
		if not near(at) then return false end
		show.Shake(strength * Game.SHAKE_SHARE)
		return true
	end)
	show.Hook(fx.boulderFx, "OnCue", function(own, name: string, at: Vector3, ...)
		if not near(at) then return false end
		if own and show.IsHeard() then own(name, at, ...) end
		return true
	end)
	show.Hook(fx.boulderFx, "OnBurst", function(_, at: Vector3, _, stage: number)
		if not near(at) then return false end
		show.Shake(0.45 + 0.08 * stage)
		show.Stop(0.04 + 0.006 * stage)
		return true
	end)
	show.Hook(fx.boulderFx, "OnPlough", function(_, at: Vector3)
		if not near(at) then return false end
		show.Shake(0.12)
		return true
	end)
	return gargoyle
end

-- The id statue `n` of a show is drawn under (statueFx's ids: a player's are positive).
local function statueId(n: number): number
	return -7000 - n
end

-- A statue dropped onto `at` facing `way` in perched pose `poseIndex`, landing `seconds` from `t`: its landing a blow
-- (StoneWard's) dealt by the Statues step.
local function dropStatue(show, gargoyle, at: Vector3, way: Vector3, poseIndex: number, seconds: number, t: number)
	gargoyle.NextStatue += 1
	local id = statueId(gargoyle.NextStatue)
	local floor = at * FLAT + UP * show.FloorY
	local yaw = show.Cores.GargoyleCore.Yaw(flat(way))
	local ward = show.Abilities.StoneWard
	show.Fx.statueFx.Drop(id, floor, yaw, poseIndex, seconds, ward.BlastRadius)
	local statue = {
		Id = id,
		At = floor,
		Phase = "Falling",
		LandAt = t + seconds,
		Air = floor,
		Target = nil,
		Move = nil,
		MoveAt = 0,
		MoveUntil = 0,
		AwakeUntil = 0,
		HasStruck = false,
		WakeOnLand = false,
		WakeAt = nil,
		Biters = {},
		BiterCount = 0,
	}
	table.insert(gargoyle.Order, statue)
	return statue
end

-- Its landing: every body within its reach and a plinth's half struck (Stone Ward's damage), thrown out past its
-- reach and up (GargoyleCore.Ward), as the server's StoneWard lands it.
local function land(show, statue)
	local core = show.Cores.GargoyleCore
	local ward = show.Abilities.StoneWard
	local reach = ward.BlastRadius + core.HALF
	tossOut(show, statue.At, reach, core.Ward.SHOVE_PAST, core.Ward.TOSS, ward.Damage, Game.HEIGHT)
	show.HeroModule.Kick(show.Hero, 0.3)
end

-- The most bodies standing within `radius` of a living body's feet within `range` of `from`, unclaimed by another
-- awake statue (Awakening's thickest): that body's feet, or nil.
local function thickest(show, gargoyle, statue, from: Vector3, range: number, radius: number): Vector3?
	local apart = radius * show.Cores.GargoyleCore.Awake.APART
	local best, bestCount = nil, 0
	for _, zombie in show.Zombies do
		if not Zombies.IsUp(zombie) then continue end
		local spot = zombie.Feet
		if ((spot - from) * FLAT).Magnitude > range then continue end
		local isClaimed = false
		for _, other in gargoyle.Order do
			local target = other.Target
			if other == statue or not target or not other.Move then continue end
			if ((target - spot) * FLAT).Magnitude < apart then isClaimed = true end
		end
		if isClaimed then continue end
		local count = 0
		for _, near in show.Zombies do
			if Zombies.IsUp(near) and ((near.Feet - spot) * FLAT).Magnitude <= radius then
				count += 1
			end
		end
		if count > bestCount then
			best, bestCount = spot, count
		end
	end
	return best
end

-- Set up as the show starts (Director's, for a Gargoyle scene): the routes and hooks.
function GargoyleMoves.Begin(show)
	gargoyleOf(show)
end

-- ============================== Flight ==============================

-- Down through a hatch (the theatre's case): held up there until beat.At, then flown down beat.Height over
-- beat.Seconds on hard strokes, eased in and out onto its hover, flared as it settles.
function GargoyleMoves.Descend(show, beat)
	local height = beat.Height or 16
	local seconds = beat.Seconds or 1.1
	local isLanded, isKicked = false, false
	return function(t: number, _, pose)
		if t > beat.At + seconds + (beat.Hold or 0.4) then return false end
		pose.At = show.Feet
		pose.Way = show.Way
		local share = math.clamp((t - beat.At) / seconds, 0, 1)
		local left = 1 - share * share * share * (share * (share * 6 - 15) + 10)
		pose.Lift = height * left
		pose.Lean = -0.08 * left
		pose.HeadPitch = -0.2 * left
		if t >= beat.At and not isKicked then
			isKicked = true
			show.HeroModule.WingsKick(show.Hero, 1)
		end
		if share >= 1 and not isLanded then
			isLanded = true
			show.Landed(show.Feet, 1)
			show.Shake(0.3)
		end
		return true
	end
end

-- From where it stands to beat.To over beat.Seconds, flown as a body on wings flies, never slid: pushed off with a hard
-- stroke, over an arc beat.Rise high and bowed out by beat.Bow (studs, at the middle of the way), leant and banked
-- into it (Flight, FLIGHT), a second stroke braking it. It faces its way and turns onto beat.Face from beat.TurnFrom
-- of the flight on (0.5 when nil: a short hop turns from the start, TurnFrom 0).
function GargoyleMoves.Fly(show, beat)
	local hero = show.Hero
	local seconds = beat.Seconds
	local rise = beat.Rise or 0
	local bow = beat.Bow or Vector3.zero
	local turnFrom = beat.TurnFrom or 0.5
	local from = nil
	local isBraked, isDone = false, false

	return function(t: number, _, pose)
		if t < beat.At then return false end
		local u = (t - beat.At) / seconds
		if u > 1 then
			-- Its last frame fell short of the end: where it stops and faces are the next move's to start from (left at
			-- the way it had, the ending turned back to it and round again).
			if from and not isDone then
				isDone = true
				show.Feet = beat.To
				show.Way = if beat.Face then flat(beat.Face) else flat(beat.To - from)
			end
			return false
		end
		if not from then
			from = show.Feet
			show.HeroModule.WingsKick(hero, 0.9)
		end
		if u >= 0.62 and not isBraked then
			isBraked = true
			show.HeroModule.WingsKick(hero, 0.6)
		end
		local way = flat(beat.To - from)
		local face = if beat.Face then flat(beat.Face) else way
		local facing = if turnFrom <= 0
			then lerpWay(show.Way, face, u / 0.85)
			else lerpWay(lerpWay(show.Way, way, u / 0.25), face, (u - turnFrom) / (1 - turnFrom))
		pose.At = Flight.At(from, beat.To, bow, u)
		pose.Way = facing
		pose.Lift += Flight.Rise(rise, u)
		local lean, roll = Flight.Tilt(from, beat.To, bow, u, seconds, facing, FLIGHT)
		pose.Lean += lean
		pose.Roll += roll
		show.Feet = pose.At
		if u >= 1 - 1e-3 then
			show.Feet = beat.To
			show.Way = face
		end
		return true
	end
end

-- ============================== The statues ==============================

-- From beat.At on, every frame: each falling statue's landing dealt as it lands, and the bodies walking past a standing
-- one sent at it to bite it (Zombies' prey: Director chases it instead of the hero), each swing a bite that knocks it
-- and chips the biter (the Stone Heart). A statue that wakes lets its biters go.
function GargoyleMoves.Statues(show, beat)
	local gargoyle = gargoyleOf(show)
	local core = show.Cores.GargoyleCore
	local heart = core.Heart
	local one = table.create(1)
	return function(t: number)
		if t < beat.At then return false end
		for _, statue in gargoyle.Order do
			if statue.Phase == "Falling" and t >= statue.LandAt then
				statue.Phase = "Stone"
				land(show, statue)
				if statue.WakeOnLand then statue.WakeAt = t + 0.25 end
			end
			local isStone = statue.Phase == "Stone"
			-- Its biters: let go once it is not stone, or once dead.
			for zombie in statue.Biters do
				if isStone and Zombies.IsUp(zombie) then continue end
				statue.Biters[zombie] = nil
				statue.BiterCount -= 1
				if zombie.Prey == statue.At then
					zombie.Prey = nil
					zombie.PreyNear = nil
				end
			end
			if not isStone then continue end
			for _, zombie in show.Zombies do
				if statue.BiterCount >= Game.BITERS then break end
				if zombie.Prey or not zombie.IsChasing or not Zombies.IsUp(zombie) then continue end
				if ((zombie.Feet - statue.At) * FLAT).Magnitude > Game.BITE_REACH then continue end
				statue.Biters[zombie] = true
				statue.BiterCount += 1
				zombie.Prey = statue.At
				zombie.PreyNear = core.HALF + 2.2
			end
			-- Each biter's swing: a bite on the stone as it lands, the stone knocked, the biter's teeth chipped.
			for zombie in statue.Biters do
				if zombie.State ~= "Attack" then
					zombie.BiteTold = false
					continue
				end
				if zombie.BiteTold or zombie.Since < Game.BITE_AT then continue end
				zombie.BiteTold = true
				one[1] = zombie.Id
				show.Fx.statueFx.Bitten(statue.Id, one)
				deal(show, zombie, heart.DAMAGE, statue.At)
			end
		end
		return false
	end
end

-- Stone Ward (beat: At, Spot, Pose, Seconds): the free arm thrown down at the floor and the chest after it, the wings
-- cued, and the statue falling out of the sky onto beat.Spot facing away from the Gargoyle, landing Seconds later
-- (the ability's FlightSeconds when nil) as a blow.
function GargoyleMoves.Ward(show, beat)
	local gargoyle = gargoyleOf(show)
	local hero = show.Hero
	local seconds = beat.Seconds or show.Abilities.StoneWard.FlightSeconds
	local isCalled = false
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < -0.3 or since > Game.CALL_SECONDS + 0.35 then return false end
		local way = flat(beat.Spot - show.Feet)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, way, (since + 0.3) / 0.3)
		if since >= 0 and not isCalled then
			isCalled = true
			show.Way = way
			dropStatue(show, gargoyle, beat.Spot, beat.Spot - show.Feet, beat.Pose or 1, seconds, t)
			show.HeroModule.WingsCue(hero, "Ward")
			show.HeroModule.Kick(hero, 0.35)
			show.Cue("Ability", "StoneWardCall", show.Feet)
		end
		local call = held(since, 0.12, Game.CALL_SECONDS, 0.3)
		pose.Chest += Game.CALL_CHEST * call
		pose.HeadPitch += Game.CALL_NOD * call
		pose.Hand = HAND.Out:Lerp(HAND.Floor, call)
		return true
	end
end

-- ============================== The Boulder ==============================

-- The rock in the right hand from beat.At to beat.Until (nil: to the end), drawn by boulderFx every frame as
-- BoulderController draws it: formed out of the floor from beat.At, the next one forming as each leaves the palm, its
-- size the next throw's (beat.Count: the throws before the first). Each throw (GargoyleMoves.Throw) asks it to go.
function GargoyleMoves.Rock(show, beat)
	local gargoyle = gargoyleOf(show)
	local hero = show.Hero
	local fx = show.Fx
	gargoyle.Count = beat.Count or 0
	gargoyle.FormFrom = beat.At
	-- What boulderFx is told of the rock each frame, written over in place (BoulderController's TView).
	local view = {
		Host = hero.Host,
		Rock = CFrame.identity,
		Feet = nil,
		Count = 1,
		Form = 0,
		IsTimed = false,
		IsCracked = false,
		Scale = show.Size,
		IsRing = false,
		IsClose = false,
	}
	local key = hero.Model
	local isDropped = false
	return function(t: number)
		if t < beat.At then return false end
		if beat.Until and t >= beat.Until then
			if not isDropped then
				isDropped = true
				fx.boulderFx.Drop(key)
			end
			return false
		end
		local pending = gargoyle.Pending
		local count = if pending then pending.Count else gargoyle.Count + 1
		local isTimed = pending ~= nil and pending.IsTimed
		hero.rockMotion.SetRadius(hero.Motion, fx.boulderFx.Radius(count, isTimed) or hero.Motion.Radius)
		local formedFrom = math.max(gargoyle.ThrownAt, gargoyle.FormFrom)
		view.Rock = show.HeroModule.RockFrame(hero)
		view.Feet = show.Feet
		view.Count = count
		view.Form = if pending then 1 else (t - formedFrom) / show.Gun.FireInterval
		view.IsTimed = isTimed
		view.IsRing = gargoyle.IsRing and not pending
		fx.boulderFx.Held(key, view)

		-- It leaves the palm on the motion's release key: drawn flying to where the throw was traced to stop.
		if pending and hero.Released then
			gargoyle.Pending = nil
			local ploughs = table.create(#pending.Alongs)
			for k, along in pending.Alongs do
				ploughs[k] = { At = along / pending.Speed, Point = pending.Eye + pending.Way * along }
			end
			fx.boulderFx.Throw(key, {
				From = Vector3.zero,
				Stop = pending.Stop,
				Seconds = pending.Distance / pending.Speed,
				Ploughs = ploughs,
				Surface = nil,
				Radius = pending.Radius,
				Count = pending.Count,
				IsTimed = pending.IsTimed,
				Scale = show.Size,
			})
		end

		-- The server's part on its beats: each body it goes through hit and shoved off the line, the burst dealt where it
		-- stops (the body it burst in its blow, the rest round it GunsCore's SPLASH_SHARE of it).
		local owed = gargoyle.Owed
		for index = #owed, 1, -1 do
			local blow = owed[index]
			if t < blow.At then continue end
			table.remove(owed, index)
			if blow.Zombie then
				deal(show, blow.Zombie, blow.Damage, blow.From, blow.Launch)
				continue
			end
			show.Blasts.Add(blow.Stop, blow.Radius)
			for _, zombie in show.Zombies do
				if not Zombies.IsUp(zombie) then continue end
				local off = (zombie.Feet - blow.Stop) * FLAT
				if off.Magnitude > blow.Radius then continue end
				deal(show, zombie, if zombie == blow.Struck then blow.Damage else blow.Splash, blow.Stop)
			end
		end
		return false
	end
end

-- A throw of the Boulder at beat.Aim (beat.At; beat.Timed: pressed in its window, so its rock bursts out, rushes whole
-- and is thrown SNAP_SECONDS later, bigger), traced from the head as the server traces it (GunsCore's cast through the
-- bodies, BoulderCore.Stops): the body turned to it, the arm drawn back and pushed out down the aim (boulderMotion).
function GargoyleMoves.Throw(show, beat)
	local gargoyle = gargoyleOf(show)
	local hero = show.Hero
	local fx = show.Fx
	local cores = show.Cores
	local core, guns = cores.BoulderCore, cores.GunsCore
	local gun = show.Gun
	local snap = if beat.Timed then core.Tune.SNAP_SECONDS else 0
	local isPressed, isThrown = false, false
	local bodies = guns.NewBodies()
	local indices, alongs, alive = {}, {}, {}
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < -0.35 or since > snap + 0.7 then return false end
		local way = flat(beat.Aim - show.Feet)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, way, (since + 0.35) / 0.3)
		if since >= -0.05 then show.Way = way end
		if beat.Timed and not isPressed and since >= 0 then
			isPressed = true
			fx.boulderFx.Perfect(hero.Model)
			gargoyle.IsRing = false
			show.Shake(0.25)
		end
		if isThrown or since < snap then
			pose.Hand = HAND.Out
			return true
		end
		isThrown = true
		if beat.Timed then fx.boulderFx.Snap(hero.Model) end

		-- Traced now, from the head along the aim, through the bodies standing.
		local count = gargoyle.Count + 1
		local isTimed = beat.Timed == true
		local eye = hero.Root.Position + UP * guns.Tune.EYE_HEIGHT * show.Size
		local damage, radius, width = core.Blow(count, isTimed, gun.Damage, gun.SplashRadius or 0, gun.HitRadius)
		local toAim = beat.Aim - eye
		local unit = toAim.Unit
		bodies.Count = 0
		table.clear(alive)
		for _, zombie in show.Zombies do
			if not Zombies.IsUp(zombie) then continue end
			guns.AddBody(bodies, zombie.Feet, 1, zombie.Height)
			alive[bodies.Count] = zombie
		end
		local met = guns.CastBodiesAll(bodies, eye, unit, gun.Range, width + guns.Tune.LAG_PAD, indices, alongs)
		local ploughed, burstIn = core.Stops(count, met, isNeverBoss)
		local speed = core.Speed(count, gun.ProjectileSpeed or 1)
		-- With nothing to burst in it bursts on the floor at its aim.
		local distance = if burstIn > 0 then alongs[burstIn] else toAim.Magnitude
		local stop = if burstIn > 0 then eye + unit * distance else beat.Aim
		-- Each body it goes through is shoved off the line to its own side.
		local through = table.create(ploughed)
		local across = Vector3.new(-unit.Z, 0, unit.X)
		for k = 1, ploughed do
			through[k] = alongs[k]
			local zombie = alive[indices[k]]
			local side = if (zombie.Feet - eye):Dot(across) < 0 then -across else across
			table.insert(gargoyle.Owed, {
				At = t + core.Seconds(speed, alongs[k]),
				Zombie = zombie,
				Damage = damage,
				From = eye,
				Launch = (side * 0.6 + unit) * 30 + UP * 28,
			})
		end
		table.insert(gargoyle.Owed, {
			At = t + core.Seconds(speed, distance),
			Stop = stop,
			Radius = radius,
			Damage = damage,
			Splash = damage * guns.Tune.SPLASH_SHARE,
			Struck = if burstIn > 0 then alive[indices[burstIn]] else nil,
		})
		gargoyle.Pending = {
			Count = count,
			IsTimed = isTimed,
			Stop = stop,
			Distance = distance,
			Speed = speed,
			Alongs = through,
			Eye = eye,
			Way = unit,
			Radius = radius,
		}
		gargoyle.Count = count
		gargoyle.ThrownAt = t
		hero.rockMotion.Throw(hero.Motion)
		show.HeroModule.Kick(hero, 0.3)
		show.HeroModule.WingsKick(hero, 0.5 + 0.06 * core.Stage(count))
		pose.Hand = HAND.Out
		return true
	end
end

-- The timed press's ring drawn on the forming rock from beat.At (its holder's own screen shows it: the show is that
-- screen), until the throw that presses it.
function GargoyleMoves.Ring(show, beat)
	local gargoyle = gargoyleOf(show)
	local isSet = false
	return function(t: number)
		if t < beat.At or isSet then return false end
		isSet = true
		gargoyle.IsRing = true
		return false
	end
end

-- ============================== Shatter ==============================

-- Shatter (beat.At): the Gargoyle hunched over grit drawn into its chest, thrown open as it bursts on the Fire beat with
-- its own shards, then every statue (nearest it first) gathering and firing its volley: the nearest living bodies in
-- the ability's Range one shard each, the rest into the floor round it, each dealt as it arrives.
function GargoyleMoves.Shatter(show, beat)
	local gargoyle = gargoyleOf(show)
	local hero = show.Hero
	local fx = show.Fx
	local tune = show.Cores.GargoyleCore.Shatter
	local ability = show.Abilities.Shatter
	local shards = beat.Shards or ability.Shards
	local isCast, waves, fired, volleys = false, 0, false, {}
	local owed = {}
	local order = {}
	local random = Random.new(11)

	-- One volley from `from` (its statue's id, 0 the Gargoyle's own), `count` shards.
	local function volley(t: number, id: number, from: Vector3, count: number)
		local found = {}
		for _, zombie in show.Zombies do
			if not Zombies.IsUp(zombie) or zombie.Shard then continue end
			local distance = ((zombie.Feet - from) * FLAT).Magnitude
			if distance <= ability.Range then table.insert(found, { Zombie = zombie, Distance = distance }) end
		end
		table.sort(found, function(a, b)
			return a.Distance < b.Distance
		end)
		local ids = {}
		for k = 1, math.min(count, #found) do
			local zombie = found[k].Zombie
			ids[k] = zombie.Id
			-- Not aimed at again by a later volley once this one will kill it.
			if healthOf(show, zombie) <= ability.Damage then zombie.Shard = true end
			table.insert(owed, { At = t + tune.FLIGHT + (k - 1) * tune.SHARD_GAP, Zombie = zombie, From = from })
		end
		local spares = {}
		for k = 1, count - #ids do
			local turn = (k / math.max(count - #ids, 1) + random:NextNumber() * 0.3) * 2 * math.pi
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
				* (tune.SPARE_REACH * (0.5 + random:NextNumber() * 0.5))
			spares[k] = from * FLAT + UP * show.FloorY + out
		end
		fx.statueFx.Shards(id, gargoyle.Id, ids, spares)
	end

	return function(t: number, _, pose)
		local since = t - beat.At
		if since < 0 then return false end
		if not isCast then
			isCast = true
			-- Every statue that stands or flies, nearest the Gargoyle first (the server's ripple).
			for _, statue in gargoyle.Order do
				if statue.Phase ~= "Falling" then table.insert(order, statue) end
			end
			table.sort(order, function(a, b)
				return ((a.Air - show.Feet) * FLAT).Magnitude < ((b.Air - show.Feet) * FLAT).Magnitude
			end)
			local ids = {}
			for index, statue in order do
				ids[index] = statue.Id
			end
			fx.statueFx.Shatter(ids)
			show.HeroModule.WingsCue(hero, "Shatter", tune.FIRE)
			show.Cue("Ability", "ShatterCall", show.Feet)
		end
		-- The grit drawn into its chest in waves through the gathering.
		while waves < Game.GATHER_WAVES and since >= waves / Game.GATHER_WAVES * tune.FIRE do
			waves += 1
			fx.gargoyleFx.Burst("Gather", Game.GATHER, hero.Torso.Position + UP * 0.6, UP)
		end
		if not fired and since >= tune.FIRE then
			fired = true
			local chest = hero.Torso.Position + UP * 0.6
			fx.gargoyleFx.Burst("Burst", Game.SELF_BURST, chest, UP, 0.65)
			fx.gargoyleFx.Flash(chest, 0.8)
			fx.gargoyleFx.Shock(fx.gargoyleFx.Floor(chest), Game.SELF_SHOCK)
			show.Shake(0.55)
			show.Stop(0.05)
			show.HeroModule.Kick(hero, 0.6)
			volley(t, 0, show.Feet, tune.SELF_SHARDS)
		end
		for rank, statue in order do
			if volleys[rank] or since < tune.FIRE + rank * tune.STATUE_GAP then continue end
			volleys[rank] = true
			volley(t, statue.Id, statue.Air, shards)
		end
		for index = #owed, 1, -1 do
			local shard = owed[index]
			if t < shard.At then continue end
			table.remove(owed, index)
			deal(show, shard.Zombie, ability.Damage, shard.From)
		end

		-- Hunched over the gathering, thrown open on the fire and given back.
		local gather = smooth(since / 0.15) * (1 - smooth((since - tune.FIRE) / 0.08))
		local open = held(since - tune.FIRE, 0.08, Game.OPEN_SECONDS, 0.35)
		pose.At = show.Feet
		pose.Way = show.Way
		pose.Chest += Game.GATHER_CHEST * gather + Game.OPEN_CHEST * open
		pose.Drop += Game.GATHER_DROP * gather * 0.5
		pose.HeadPitch += Game.OPEN_NOD * open
		pose.Hand = HAND.Out:Lerp(HAND.Gather, gather):Lerp(HAND.Wide, open)
		return #owed > 0 or since < tune.FIRE + Game.OPEN_SECONDS + 0.35
	end
end

-- ============================== Awakening ==============================

-- Awakening (beat: At, Seconds: how long they are awake; Spots: where the missing ones land, else round the Gargoyle;
-- TopUp: how many it brings them up to, TOP_UP when nil): the roar to the sky, every standing statue woken (one after
-- another), the missing ones crashing down and waking as they land; each awake statue
-- hunts as the server's kind does (the thickest crowd in the ability's Range of its plinth that no other has claimed:
-- flown to when past SWOOP_REACH, swooped onto, its landing the ability's Damage within Radius, thrown up and out), and
-- once its time is up flies home and settles on its plinth as stone. The Gargoyle commands them meanwhile, never left
-- hovering while they work: drifting out over the field and back (COMMAND), turned toward each crowd a statue is sent
-- at, its free arm thrust out at it (beat.Drift scales the drift: a small case's). No stroke of the wings on an order:
-- a kicked beat starts over and dropped the body a tenth of a stud in a frame.
function GargoyleMoves.Awaken(show, beat)
	local gargoyle = gargoyleOf(show)
	local hero = show.Hero
	local fx = show.Fx
	local core = show.Cores.GargoyleCore
	local awake = core.Awake
	local beats = core.BEATS
	local ability = show.Abilities.Awakening
	local untilAt = beat.At + (beat.Seconds or ability.Duration)
	local isCast = false
	local random = Random.new(5)
	-- The newest crowd a statue was sent at, not yet pointed at (Awaken's orders), and the one the Gargoyle points at
	-- now.
	local ordered: Vector3? = nil
	local orderAt, orderTarget = -math.huge, nil
	local home, facing = nil, nil
	local drift = beat.Drift or 1

	local function wake(statue, t: number, delay: number)
		statue.Phase = "Awake"
		statue.Move = "Wake"
		statue.MoveAt = t + delay
		statue.MoveUntil = t + delay + beats.WakeChain
		statue.AwakeUntil = untilAt
		statue.Air = statue.At
		statue.Target = nil
	end
	local function fly(statue, to: Vector3, t: number)
		local seconds = math.max(((to - statue.Air) * FLAT).Magnitude / awake.FLY_SPEED, Game.FLY_LEAST)
		fx.statueFx.Fly(statue.Id, statue.Air, to, seconds)
		statue.Move = "Fly"
		statue.MoveAt = t
		statue.MoveUntil = t + seconds
		statue.Air = to
	end
	local function hunt(statue, t: number)
		if t >= statue.AwakeUntil then
			statue.Target = nil
			if ((statue.Air - statue.At) * FLAT).Magnitude > 1 then
				fly(statue, statue.At, t)
			else
				fx.statueFx.Settle(statue.Id)
				statue.Move = "Settle"
				statue.MoveAt = t
				statue.MoveUntil = t + core.LENGTHS.Settle
			end
			return
		end
		-- Never left circling with nothing to do (the user's, 2026-12-09): with no crowd of its own it goes home and sits
		-- back down. Never onto another statue's crowd either: two coming down on one spot read as a mistake (a scene
		-- gives each statue its own crowd).
		local target = thickest(show, gargoyle, statue, statue.At, ability.Range, ability.Radius)
		if not target then
			statue.Target = nil
			statue.AwakeUntil = t
			if ((statue.Air - statue.At) * FLAT).Magnitude > 1 then
				fly(statue, statue.At, t)
			else
				fx.statueFx.Settle(statue.Id)
				statue.Move = "Settle"
				statue.MoveAt = t
				statue.MoveUntil = t + core.LENGTHS.Settle
			end
			return
		end
		if statue.Target ~= target then ordered = target end
		statue.Target = target
		local toward = (target - statue.Air) * FLAT
		local distance = toward.Magnitude
		if distance > awake.SWOOP_REACH then
			fly(statue, target - toward / distance * awake.SWOOP_LEAD, t)
			return
		end
		fx.statueFx.Swoop(statue.Id, statue.Air, target, random:NextNumber() < 0.5, ability.Radius)
		statue.Move = "Swoop"
		statue.MoveAt = t
		statue.MoveUntil = t + beats.SwoopChain
		statue.HasStruck = false
	end
	local function strike(statue)
		statue.HasStruck = true
		local at = statue.Target :: Vector3
		statue.Air = at
		tossOut(show, at, ability.Radius, awake.SHOVE, awake.TOSS, ability.Damage, Game.HEIGHT)
	end

	return function(t: number, _, pose)
		local since = t - beat.At
		if since < 0 then return false end
		if not isCast then
			isCast = true
			-- Every standing statue wakes, oldest first; the missing ones crash down round the Gargoyle and wake as they
			-- land.
			local ids = {}
			for _, statue in gargoyle.Order do
				if statue.Phase ~= "Stone" then continue end
				wake(statue, t, #ids * awake.STAGGER)
				table.insert(ids, statue.Id)
			end
			fx.statueFx.Wake(ids)
			local missing = (beat.TopUp or Game.TOP_UP) - #gargoyle.Order
			local ahead = show.Way
			for index = 1, math.max(missing, 0) do
				local turn = if missing == 1 then math.pi / 2 else (index - 0.5) / missing * 2 * math.pi
				local way = CFrame.fromAxisAngle(UP, -turn):VectorToWorldSpace(ahead)
				local spot = (beat.Spots and beat.Spots[index]) or (show.Feet + way * Game.RING)
				local drop = Game.DROP + (index - 1) * Game.DROP_GAP
				local statue = dropStatue(show, gargoyle, spot, spot - show.Feet, (index % 4) + 1, drop, t)
				statue.WakeOnLand = true
			end
			show.HeroModule.WingsCue(hero, "Awaken", Game.ROAR_SECONDS)
			show.HeroModule.WingsKick(hero, 1)
			show.HeroModule.Kick(hero, 0.8)
			show.Cue("Ability", "AwakeningCall", show.Feet)
			show.Shake(0.5)
		end

		for _, statue in gargoyle.Order do
			-- One dropped by the Awakening wakes once it has landed and stands.
			if statue.WakeAt and t >= statue.WakeAt and statue.Phase == "Stone" then
				statue.WakeAt = nil
				wake(statue, t, 0)
				fx.statueFx.Wake({ statue.Id })
			end
			local move = statue.Move
			if not move or statue.Phase ~= "Awake" then continue end
			if move == "Swoop" and not statue.HasStruck and t >= statue.MoveAt + beats.SwoopImpact then
				strike(statue)
			end
			if t < statue.MoveUntil then continue end
			if move == "Settle" then
				statue.Move = nil
				statue.Phase = "Stone"
			elseif move == "Fly" and t >= statue.AwakeUntil and ((statue.Air - statue.At) * FLAT).Magnitude <= 1 then
				fx.statueFx.Settle(statue.Id)
				statue.Move = "Settle"
				statue.MoveAt = t
				statue.MoveUntil = t + core.LENGTHS.Settle
			else
				hunt(statue, t)
			end
		end

		-- The orders: the newest crowd a statue was sent at, one at most every ORDER_GAP, once the roar is given.
		if since < Game.ROAR_SECONDS then
			ordered = nil
		elseif ordered and t < untilAt and t - orderAt >= COMMAND.ORDER_GAP then
			orderTarget, orderAt, ordered = ordered, t, nil
		end

		-- The roar: chest thrown back and head up to the sky, the free arm after it. Then out over the field and back
		-- home by the time the statues' is up, turned toward the last crowd it sent one at, the arm thrust at each.
		home = home or show.Feet
		facing = facing or show.Way
		local roar = held(since, 0.15, Game.ROAR_SECONDS, 0.4)
		local out = math.clamp((since - Game.ROAR_SECONDS) / (untilAt - beat.At - Game.ROAR_SECONDS), 0, 1)
		local swing = Flight.Ease(out)
		local side = facing:Cross(UP)
		pose.At = home
			+ facing * (COMMAND.DRIFT * drift * math.sin(math.pi * swing))
			+ side * (COMMAND.DRIFT_SIDE * drift * math.sin(2 * math.pi * swing))
		local commanding = smooth((since - Game.ROAR_SECONDS) / 0.5) * (1 - smooth((t - untilAt + 0.6) / 0.6))
		local way = facing
		if orderTarget then
			way = lerpWay(facing, turnedToward(facing, flat(orderTarget - pose.At), COMMAND.ORDER_TURN), commanding)
		end
		pose.Way = way
		local point = held(t - orderAt, 0.12, 0.45, 0.4) * commanding
		pose.Chest += Game.ROAR_CHEST * roar - 0.12 * point
		pose.HeadPitch += Game.ROAR_NOD * roar - 0.06 * point
		pose.Hand = HAND.Out:Lerp(HAND.Sky, roar):Lerp(HAND.Point, point)
		return t < untilAt
	end
end

-- ============================== The ending ==============================

-- The ending (beat: At, Face, Lift: studs it climbs over its hover): turned to the lens, hovering on its wings, a rock formed over the open palm out of the
-- floor's stones and snapped whole with a burst of light (the timed press's), whatever still stands shot down by shards
-- out of its chest, then held there floating as the wings beat on, the hand breathing under it.
function GargoyleMoves.Reign(show, beat)
	local gargoyle = gargoyleOf(show)
	local hero = show.Hero
	local fx = show.Fx
	local snapAt = beat.Snap or 1.3
	local lens = nil
	local isSnapped = false
	local owed = {}
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < 0 then return false end
		lens = lens or flat(beat.Face or show.Way)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, lens, since / 0.6)
		if since >= 0.6 then show.Way = lens end
		pose.Lift += (beat.Lift or 0) * smooth(since / 1.2)
		if since >= snapAt and not isSnapped then
			isSnapped = true
			fx.boulderFx.Perfect(hero.Model)
			show.Shake(0.35)
			show.HeroModule.WingsKick(hero, 0.8)
			-- Nothing is left standing for the ending: a shard out of its chest into each.
			local ids = {}
			for _, zombie in show.Zombies do
				if not Zombies.IsUp(zombie) then continue end
				table.insert(ids, zombie.Id)
				table.insert(owed, { At = t + show.Cores.GargoyleCore.Shatter.FLIGHT + #ids * 0.03, Zombie = zombie })
			end
			if #ids > 0 then fx.statueFx.Shards(0, gargoyle.Id, ids, {}) end
		end
		for index = #owed, 1, -1 do
			local shard = owed[index]
			if t < shard.At then continue end
			table.remove(owed, index)
			deal(show, shard.Zombie, math.huge, show.Feet)
		end
		local breathe = math.sin(since * 1.3)
		pose.Hand = HAND.Out + Vector3.new(0, 0.06 * breathe, 0.05 * math.sin(since * 0.7))
		pose.HeadTurn += 0.08 * math.sin(since * 0.45) - 0.1
		pose.HeadPitch += 0.05 + 0.03 * math.sin(since * 0.8)
		pose.Chest += 0.04 + 0.02 * breathe
		return true
	end
end

-- ============================== Stepping ==============================

-- The wings' beat cues this frame (Hero's wingbeat), as Passives/StoneHeart draws and voices them: each stroke's dust
-- and its sound, none of a beat's while a cast holds the wings. Run every frame the hero is posed, in the world show
-- too (the lobby steps the effects but not the show's wings).
function GargoyleMoves.StepWings(show)
	local hero = show.Hero
	local beat = hero.Beat
	if not beat then return end
	local isHeld = show.HeroModule.IsWingsHeld(hero)
	for index, cue in beat.Cues do
		if isHeld and WING_BEATS[cue] then continue end
		show.Fx.wingsFx.Cue(hero.Root, cue, beat.Strengths[index])
		local sound = WING_SOUNDS[cue]
		if sound then show.Cue("Ability", sound, show.Feet) end
	end
end

-- The Gargoyle's effects stepped one frame (a show that steps its own: the card's and the film's).
function GargoyleMoves.StepFx(show, dt: number, scale: number)
	local fx = show.Fx
	fx.statueFx.Step(dt)
	fx.gargoyleFx.Step(scale)
	fx.boulderFx.Step(dt, scale)
end

-- Whatever of the show's the Gargoyle's effects still draw let go (a show cut short): its statues and its rock.
function GargoyleMoves.Clear(show)
	local gargoyle = show.Gargoyle
	if not gargoyle then return end
	local fx = show.Fx
	fx.boulderFx.Drop(show.Hero.Model)
	for _, statue in gargoyle.Order do
		fx.statueFx.Remove(statue.Id)
	end
end

return GargoyleMoves
