-- The Witch's moves in a show (Moves' contract: WitchMoves[beat.Move](show, beat) makes a step, true while it has the
-- body), each drawn through the game's own Witch effects (potionFx, cauldronFx and rideFx over witchFx) and the Potion
-- Flask's (flaskFx, its throw flaskMotion's through Hero) on WitchCore's and FlaskCore's numbers as the caster's client
-- draws them, with the server's part played here as its kinds play it (AbilityService's PotionToss, Cauldron and
-- MidnightRide, WeaponService's Spells/Flask) and the previews show it (Assets/effects/witch/preview_witch.luau,
-- Assets/effects/flask/preview_flask.luau): who a bottle smashes on and what its splash burns and shoves, what the
-- cauldron's landing throws out and what each boil spits up and out of its ring, where each flask breaks, what its
-- splash and its puddle's ticks deal. The Witch sits astride her broom the whole show (rideFx's, seated as
-- BodyPoseController seats a Witch: Hero's seat), the Potion Flask in her right hand, her left on the stick but for a
-- bottle tossed or a cauldron called.
--
-- The effects' sound and shake hooks carry no caster: one fired near the show's hero is the show's, and is voiced only
-- while the show is heard (show.IsHeard). The broom's (rideFx.OnSeat) carries the body it seats.
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local WitchMoves = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- The game's numbers where they live in a client kind, a controller or a server kind no show can require: the
-- casters' stances (AbilityController's Kinds/PotionToss, Cauldron and MidnightRide), how far a thrown body falls
-- (the ragdoll's gravity), the views' shakes (FlaskController's, the kinds') and what they are worth on the show's
-- lens.
local Game = table.freeze({
	WIND_CHEST = 0.22,
	WIND_NOD = 0.12,
	WIND_SECONDS = 0.09,
	THROW_CHEST = -0.2,
	THROW_NOD = -0.06,
	THROW_SECONDS = 0.22,
	CALL_CHEST = 0.24,
	CALL_NOD = 0.32,
	CALL_SECONDS = 0.45,
	RIDE_CHEST = -0.3,
	RIDE_NOD = 0.25,
	LAND_CHEST = 0.15,
	LAND_SECONDS = 0.35,
	GRAVITY = 118,
	-- A body a splash shoves and lives is slid there in this long, hopping this high.
	SHOVE_SECONDS = 0.28,
	SHOVE_HOP = 1.2,
	-- The shakes (CameraController's units): a flask's break and the big one's, the cauldron's landing and a boil,
	-- the ride's first pass, a bottle's smash.
	BREAK_SHAKE = 0.9,
	BIG_SHAKE = 2,
	LAND_SHAKE = 2.4,
	BOIL_SHAKE = 0.5,
	WAVE_SHAKE = 1.2,
	SMASH_SHAKE = 0.4,
	SHAKE_SHARE = 0.3,
	-- A hook fired within this of the hero is the show's.
	NEAR = 90,
	-- A body's reach round its feet a splash counts.
	BODY_RADIUS = 0.8,
	-- The flask's thrower seed (a character's InstanceId in a match): which potions come in which order.
	SEED = 7,
	-- The broom heard as AbilityController's MidnightRide hears it: the ride's loop fades out over FLY_FADE as she
	-- lands; the hover on the broom at its level from HOVER_FULL studs a second (silent standing), its pitch HOVER_LOW
	-- to HOVER_HIGH with it, eased up over HOVER_RISE seconds and down over HOVER_FALL, written once it moves this much.
	FLY_FADE = 0.4,
	HOVER_FULL = 16,
	HOVER_LOW = 0.9,
	HOVER_HIGH = 1.1,
	HOVER_RISE = 0.15,
	HOVER_FALL = 0.4,
	HOVER_STEP = 0.02,
})

-- The free left hand's keys (torso space): drawn back low for a toss, flung out up ahead (the bottle leaves it), thrown
-- up to the sky (the cauldron's call). At rest it is on the stick (Hero's seat).
local HAND = table.freeze({
	Back = Vector3.new(-1.25, -1.05, 0.75),
	Fling = Vector3.new(-0.95, 0.75, -1.75),
	Sky = Vector3.new(-1.35, 2.35, -0.35),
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

-- ============================== The Witch's own state on a show ==============================

-- How much health a body has left in the show (the scene's for its kind, else its enemy data's).
local function healthOf(show, zombie): number
	if not zombie.Health then
		local given = show.Scene.Health
		zombie.Health = (given and given[zombie.Kind]) or (zombie.Data and zombie.Data.BaseMaxHealth) or 60
	end
	return zombie.Health
end

-- Whether `zombie` can be struck, thrown or aimed at: down on the floor (not still falling in through a hatch) and
-- standing on its own (not flying out of a splash or a pot).
local function isFree(zombie): boolean
	return Zombies.IsUp(zombie) and zombie.IsLanded and not zombie.Driver
end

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

-- `zombie` thrown out to `to` (on the floor) on an arc `up` high at the top, tumbling end over end, set down there
-- standing (the server's Push and Toss: a body it lives through).
local function toss(show, zombie, to: Vector3, up: number, seconds: number)
	local from = Zombies.GroundFrame(zombie.Feet, zombie.Facing)
	local target = onFloor(show, to)
	local way = flat(target - from.Position)
	local thrownAt = show.Clock
	local turns = if up > Game.SHOVE_HOP then 1 else 0
	zombie.IsThrown = true
	zombie.Driver = function(): CFrame?
		local u = (show.Clock - thrownAt) / seconds
		if u >= 1 then
			zombie.IsThrown = false
			return nil
		end
		local lift = 4 * up * u * (1 - u)
		local spin = CFrame.fromAxisAngle(way:Cross(UP), -smooth(u) * math.pi * 2 * turns)
		return CFrame.new(from.Position:Lerp(target, u) + UP * lift) * spin * from.Rotation
	end
end

-- A blow of `damage` on `zombie` from `from`: killed (thrown by `launch`, or by the nearest blast or its killer) if it
-- has no health left, else hit. Returns whether it lives.
local function deal(show, zombie, damage: number, from: Vector3, launch: Vector3?): boolean
	if not Zombies.IsAlive(zombie) then return false end
	zombie.Health = healthOf(show, zombie) - damage
	if zombie.Health > 0 then
		Zombies.Hit(zombie, show.Clock)
		return true
	end
	zombie.Driver = nil
	Zombies.Kill(zombie, from, launch)
	return false
end

-- Whether `zombie` is free and its feet stand within `radius` (plus a body's reach) of `at` across the floor.
local function isWithin(zombie, at: Vector3, radius: number): boolean
	return isFree(zombie) and ((zombie.Feet - at) * FLAT).Magnitude <= radius + Game.BODY_RADIUS
end

-- The free bodies within `radius` of `at` (isWithin), for a blow that moves them as it deals (the cauldron's spit).
local function within(show, at: Vector3, radius: number): { any }
	local found = {}
	local count = 0
	for _, zombie in show.Zombies do
		if not isWithin(zombie, at, radius) then continue end
		count += 1
		found[count] = zombie
	end
	return found
end

-- The free body within `range` of `from` whose splash of `radius` reaches the most bodies (the server's best crowd,
-- AreaAimCore's), not within `away` of `taken` (the first bottle's spot, for its twin); nil when none stands in reach.
local function bestCrowd(show, from: Vector3, range: number, radius: number, taken: Vector3?, away: number?): any
	local best, bestCount = nil, 0
	for _, zombie in show.Zombies do
		if not isFree(zombie) or ((zombie.Feet - from) * FLAT).Magnitude > range then continue end
		if taken and ((zombie.Feet - taken) * FLAT).Magnitude < (away or 0) then continue end
		-- Counted, never listed: this runs for every candidate, every frame of a throw's wind-up.
		local count = 0
		for _, other in show.Zombies do
			if isWithin(other, zombie.Feet, radius) then
				count += 1
			end
		end
		if count > bestCount then
			best, bestCount = zombie, count
		end
	end
	return best
end

-- The Witch's state on `show`, made by the first Witch move: her hooks, her broom's seat, and what her throws, bottles
-- and cauldron still owe.
local function witchOf(show)
	local witch = show.Witch
	if witch then return witch end
	local fx = show.Fx
	local hero = show.Hero
	witch = {
		-- Every blow still owed, due At: a bottle's smash (Smash: where it lands), a flask's break (Break: its throw's
		-- numbers, at Spot, its puddle on Floor).
		Owed = {},
		-- The puddles lying (At, Radius, Damage, Until, TickAt).
		Puddles = {},
		-- The flask: throws counted as the server counts them, and the one asked and not yet out of the hand.
		Count = 0,
		Throw = nil,
		-- The cauldron called (At, Radius, LandsAt, BoilAt, EndsAt, IsDown, IsGone), its id in cauldronFx.
		Cauldron = nil,
		CauldronId = -7201,
		-- Whether the broom has been worn.
		IsWorn = false,
		-- The broom heard (show.Loop's, nil where the show plays none): the ride's loop and how far it is faded out
		-- (nil while she flies), and the hover's loop, the broom part it is on, its own Volume, how far it is in (0
		-- standing, 1 at HOVER_FULL) and what was last written to it.
		Flight = nil :: Sound?,
		FlightBase = 0,
		FlightWritten = -1,
		FlightFade = nil :: number?,
		Hover = nil :: Sound?,
		HoverOn = nil :: BasePart?,
		HoverBase = 0,
		HoverShare = 0,
		HoverWritten = -1,
	}
	show.Witch = witch

	-- Her body sits on her broom as rideFx seats it (as BodyPoseController.SeatOf is rideFx.SeatPose in the game).
	hero.SeatOf = fx.rideFx.SeatPose
	show.Hook(fx.rideFx, "OnSeat", function(_, character: Model, isSeated: boolean)
		if character ~= hero.Model then return false end
		show.HeroModule.Seated(hero, isSeated)
		return true
	end)

	-- Their sound and shake hooks carry no caster: one fired near the hero is the show's.
	local function isNear(at: Vector3?): boolean
		if typeof(at) ~= "Vector3" then return true end
		return (at - hero.Root.Position).Magnitude < Game.NEAR * show.Size
	end
	show.Hook(fx.rideFx, "OnCue", function(own, name: string, at: Vector3)
		if not isNear(at) then return false end
		if own and show.IsHeard() then own(name, at) end
		return true
	end)
	show.Hook(fx.rideFx, "OnWave", function(_, at: Vector3)
		if not isNear(at) then return false end
		show.Cue("Ability", "RideWave", at)
		show.Shake(Game.WAVE_SHAKE * Game.SHAKE_SHARE)
		return true
	end)
	-- The cauldron's landing and pulses (the kind's own play its sounds and shake the player's view: never theirs).
	show.Hook(fx.cauldronFx, "OnLanded", function(_, at: Vector3)
		if not isNear(at) then return false end
		show.Cue("Ability", "CauldronSlam", at)
		show.Shake(Game.LAND_SHAKE * Game.SHAKE_SHARE)
		show.Stop(0.08)
		return true
	end)
	show.Hook(fx.cauldronFx, "OnPulse", function(_, at: Vector3)
		if not isNear(at) then return false end
		show.Cue("Ability", "CauldronBoil", at)
		show.Shake(Game.BOIL_SHAKE * Game.SHAKE_SHARE)
		return true
	end)
	show.Hook(fx.potionFx, "OnLanded", function(_, at: Vector3)
		if not isNear(at) then return false end
		show.Cue("Ability", "PotionSmash", at)
		show.Shake(Game.SMASH_SHAKE * Game.SHAKE_SHARE)
		return true
	end)
	-- The flask's: FlaskController's own shake the player's view; its sounds are played here (Cue's "Flask").
	show.Hook(fx.flaskFx, "OnBroke", function(_, at: Vector3, smog: Vector3?, _, throw)
		if not isNear(at) then return false end
		local isBig = throw.IsBig
		show.Cue("Flask", "Break", at)
		if isBig then show.Cue("Flask", `BreakBig{throw.Potion}`, at) end
		if smog then
			show.Cue("Flask", "Smog", smog)
			if isBig then show.Cue("Flask", `PuddleBig{throw.Potion}`, smog) end
		end
		show.Shake((if isBig then Game.BIG_SHAKE else Game.BREAK_SHAKE) * Game.SHAKE_SHARE)
		if isBig then show.Stop(0.07) end
		return true
	end)
	show.Hook(fx.flaskFx, "OnCorkLanded", function(_, at: Vector3)
		if not isNear(at) then return false end
		show.Cue("Flask", "Cork", at)
		return true
	end)
	return witch
end

-- The next flask in the hand: throw number Count + 1's potion, grown when it is the big one (FlaskController's
-- readyNext).
local function ready(show, witch)
	local core = show.Cores.FlaskCore
	local count = witch.Count + 1
	show.HeroModule.FlaskReady(
		show.Hero,
		core.PotionOf(count, Game.SEED),
		core.IsBig(count, show.Gun),
		core.Tune.BIG_SIZE
	)
end

-- Set up as the show starts (Director's, for a Witch scene): the hooks, the seat, the first flask in the hand.
function WitchMoves.Begin(show)
	ready(show, witchOf(show))
end

-- ============================== Every frame (the server's part) ==============================

-- A flask's break dealt: everything within its splash of where it broke hit by its damage (a kill melts, the big one's
-- thrown out of it), and its puddle laid on the floor under it.
local function breakFlask(show, witch, throw, at: Vector3, floor: Vector3?)
	local fx = show.Fx
	if throw.IsBig then show.Blasts.Add(at - UP, throw.Splash) end
	for _, zombie in show.Zombies do
		if not isWithin(zombie, at, throw.Splash) then continue end
		local lives = deal(show, zombie, throw.Damage, at, nil)
		if not lives and not throw.IsBig then fx.flaskFx.Melt(zombie.Feet) end
	end
	local puddle = throw.Puddle
	if puddle and floor then
		table.insert(witch.Puddles, {
			At = floor,
			Radius = puddle.Radius,
			Damage = puddle.Damage,
			Until = show.Clock + puddle.Seconds,
			TickAt = show.Clock + show.Cores.FlaskCore.Tune.TICK,
		})
	end
end

-- A bottle's smash dealt: every body within the splash burned by the ability's Damage and shoved SPLASH_SHOVE back from
-- it (a kill thrown out of it), each burned body's sizzle drawn.
local function smashBottle(show, at: Vector3)
	local ability = show.Abilities.PotionToss
	local tune = show.Cores.WitchCore.Potion
	local chests = {}
	show.Blasts.Add(at - UP, ability.BlastRadius)
	for _, zombie in show.Zombies do
		if not isWithin(zombie, at, ability.BlastRadius) then continue end
		table.insert(chests, Zombies.Chest(zombie))
		local way = flat(zombie.Feet - at)
		if deal(show, zombie, ability.Damage, at, nil) then
			toss(show, zombie, zombie.Feet + way * tune.SPLASH_SHOVE, Game.SHOVE_HOP, Game.SHOVE_SECONDS)
		end
	end
	if #chests > 0 then show.Fx.potionFx.Burned(chests) end
end

-- What is in the cauldron's reach thrown out: each of `bodies` (from the cauldron at `at`) dealt `damage`, a kill
-- flung up out of it, the living thrown up at SPIT_UP and out till `past` beyond `radius` (the server's spit).
local function spit(show, at: Vector3, bodies: { any }, radius: number, past: number, damage: number)
	local tune = show.Cores.WitchCore.Cauldron
	local seconds = 2 * tune.SPIT_UP / Game.GRAVITY
	local chests = {}
	for _, zombie in bodies do
		table.insert(chests, Zombies.Chest(zombie))
		local out = (zombie.Feet - at) * FLAT
		local distance = out.Magnitude
		local way = if distance > 0.1 then out / distance else Vector3.xAxis
		local reach = math.max(radius + past - distance, past)
		if deal(show, zombie, damage, at, way * (reach / seconds) + UP * tune.SPIT_UP) then
			toss(show, zombie, zombie.Feet + way * reach, tune.SPIT_UP * seconds / 4, seconds)
		end
	end
	return chests
end

-- The cauldron's beats, on the server's (its kind's Step): the landing, each boil, and its end.
local function stepCauldron(show, witch, t: number)
	local cauldron = witch.Cauldron
	if not cauldron or cauldron.IsGone then return end
	local ability = show.Abilities.Cauldron
	local tune = show.Cores.WitchCore.Cauldron
	local fx = show.Fx
	if not cauldron.IsDown then
		if t < cauldron.LandsAt then return end
		cauldron.IsDown = true
		show.Blasts.Add(cauldron.At - UP * 1.5, 9)
		spit(
			show,
			cauldron.At,
			within(show, cauldron.At, ability.BlastRadius),
			ability.BlastRadius,
			tune.LAND_SHOVE,
			ability.Damage * tune.LAND_HIT
		)
	end
	if t >= cauldron.EndsAt then
		cauldron.IsGone = true
		fx.cauldronFx.Gone(witch.CauldronId)
		return
	end
	if t < cauldron.BoilAt then return end
	cauldron.BoilAt += tune.BOIL_TICK
	local bodies = within(show, cauldron.At, cauldron.Radius)
	if #bodies == 0 then return end
	fx.cauldronFx.Boiled(spit(show, cauldron.At, bodies, cauldron.Radius, tune.SPIT_PAST, ability.Damage))
end

-- The broom heard a frame (MidnightRide's hearBroom and its ride's loop): the ride's loop fading out once she lands,
-- the hover on the broom she sits on following how fast it goes. Silent while the show is not heard, never cut.
local function hearBroom(show, witch, dt: number)
	local heard = if show.IsHeard() then 1 else 0
	local flight = witch.Flight
	if flight then
		local fade = witch.FlightFade
		if fade then
			fade = math.max(fade - dt / Game.FLY_FADE, 0)
			witch.FlightFade = fade
		end
		local volume = witch.FlightBase * (fade or 1) * heard
		if volume ~= witch.FlightWritten then
			witch.FlightWritten = volume
			flight.Volume = volume
		end
		if fade == 0 then
			flight:Destroy()
			witch.Flight, witch.FlightFade = nil, nil
		end
	end

	-- On another broom part (or none, riding): a fresh hover.
	local body, speed = show.Fx.rideFx.Motion(show)
	if body ~= witch.HoverOn then
		if witch.Hover then witch.Hover:Destroy() end
		witch.Hover = if body then show.Loop("BroomHover", body) else nil
		witch.HoverBase = if witch.Hover then witch.Hover.Volume else 0
		witch.HoverOn = body
		witch.HoverShare, witch.HoverWritten = 0, -1
	end
	local hover = witch.Hover
	if not hover then return end
	local want = math.clamp(speed / Game.HOVER_FULL, 0, 1)
	local seconds = if want > witch.HoverShare then Game.HOVER_RISE else Game.HOVER_FALL
	witch.HoverShare += (want - witch.HoverShare) * (1 - math.exp(-dt / seconds))
	local written = witch.HoverShare * heard
	if math.abs(written - witch.HoverWritten) <= Game.HOVER_STEP then return end
	witch.HoverWritten = written
	hover.Volume = witch.HoverBase * written
	hover.PlaybackSpeed = Game.HOVER_LOW + (Game.HOVER_HIGH - Game.HOVER_LOW) * witch.HoverShare
end

-- From beat.At on, every frame: the bodies a splash or the pot throws placed where they fly, the flask that left the
-- hand drawn flying, every blow owed dealt, the puddles' ticks (FlaskCore's TICK: one a body standing in any), and
-- the cauldron's beats.
function WitchMoves.Hover(show, beat)
	local witch = witchOf(show)
	local hero = show.Hero
	local fx = show.Fx
	return function(t: number, dt: number)
		if t < beat.At then return false end
		hearBroom(show, witch, dt)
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

		-- The flask out of the hand (last frame's release): drawn flying from where it was drawn, the next readied.
		local throw = witch.Throw
		if throw and hero.Released then
			witch.Throw = nil
			local body = show.HeroModule.FlaskBody(hero)
			if body then
				fx.flaskFx.Throw(
					body,
					body.CFrame,
					throw.Path,
					throw.Floor,
					throw.Normal,
					throw.Stats,
					throw.Way,
					false
				)
			end
			witch.Count = throw.Count
			table.insert(witch.Owed, {
				At = t + throw.Path.Seconds,
				Break = throw.Stats,
				Spot = throw.Path.At,
				Floor = throw.Floor,
			})
			ready(show, witch)
		end
		-- The fumes off the stopper while a flask is held (flaskFx.Held: FlaskController's).
		local top, up = show.HeroModule.FlaskTop(hero)
		fx.flaskFx.Held(
			hero.Model,
			hero.Host,
			top,
			up,
			show.HeroModule.IsFlaskHeld(hero),
			false,
			hero.Potion,
			hero.IsBig
		)

		local owed = witch.Owed
		for index = #owed, 1, -1 do
			local blow = owed[index]
			if t < blow.At then continue end
			table.remove(owed, index)
			if blow.Break then
				breakFlask(show, witch, blow.Break, blow.Spot, blow.Floor)
			else
				smashBottle(show, blow.Smash())
			end
		end

		local tick = show.Cores.FlaskCore.Tune.TICK
		local puddles = witch.Puddles
		for index = #puddles, 1, -1 do
			local puddle = puddles[index]
			if t >= puddle.Until then
				table.remove(puddles, index)
				continue
			end
			if t < puddle.TickAt then continue end
			puddle.TickAt += tick
			for _, zombie in show.Zombies do
				if zombie.TickedAt == t or not isWithin(zombie, puddle.At, puddle.Radius) then continue end
				zombie.TickedAt = t
				fx.flaskFx.Sizzle(zombie.Feet)
				if not deal(show, zombie, puddle.Damage, puddle.At, nil) then fx.flaskFx.Melt(zombie.Feet) end
			end
		end
		stepCauldron(show, witch, t)
		return false
	end
end

-- ============================== The broom ==============================

-- The broom called (beat: At, Face): summoned in a puff beside her and flying in under her (rideFx.Wear), her seat on
-- it eased in as it arrives; then, sitting, she turns on it to beat.Face (the field) over TURN seconds from TURN_AT.
local SUMMON = table.freeze({ TURN_AT = 0.75, TURN = 0.6 })
function WitchMoves.Summon(show, beat)
	local witch = witchOf(show)
	local from = nil
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < 0 then return false end
		-- Called once the hero has been placed (its first pose): before it, its root stands where the body it was copied
		-- from does (the player's, in the theatre), and the broom flew from there.
		if not witch.IsWorn then
			if not show.Hero.Frames.Root then return false end
			witch.IsWorn = true
			show.Fx.rideFx.Wear(show, show.Hero.Model)
		end
		local face = beat.Face
		if not face or since > SUMMON.TURN_AT + SUMMON.TURN then return false end
		from = from or show.Way
		local turn = (since - SUMMON.TURN_AT) / SUMMON.TURN
		pose.At = show.Feet
		pose.Way = lerpWay(from, flat(face), turn)
		if turn >= 1 then show.Way = flat(face) end
		return true
	end
end

-- In from over the stage (the theatre's case: down through a hatch in its ceiling) on her broom (beat: At, Height,
-- Gravity): held up there until beat.At, then falling beat.Height onto her feet, the broom bouncing as it lands
-- (rideFx reads the fall off her body); seated all the way.
function WitchMoves.Fall(show, beat)
	local height = beat.Height or 16
	local seconds = math.sqrt(2 * height / (beat.Gravity or 120))
	local landAt = beat.At + seconds
	local isLanded = false
	return function(t: number, _, pose)
		if t > landAt + 0.3 then return false end
		pose.At = show.Feet
		pose.Way = show.Way
		if t < landAt then
			local share = math.max(t - beat.At, 0) / seconds
			pose.Lift = height * (1 - share * share)
			pose.HeadPitch -= 0.15 * share
			return true
		end
		if not isLanded then
			isLanded = true
			show.Landed(show.Feet, show.Size * 1.2)
			show.Shake(0.5)
			show.Stop(0.05)
			show.HeroModule.Kick(show.Hero, 0.6)
		end
		return true
	end
end

-- Riding on her broom from where she is to beat.To over beat.Seconds (beat: At), eased off and in, facing the way
-- she goes and then beat.Face (its hover banks and pitches into it as it reads her motion).
function WitchMoves.Glide(show, beat)
	local from = nil
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < 0 or since > beat.Seconds + 0.3 then return false end
		from = from or show.Feet
		local share = smooth(since / beat.Seconds)
		show.Feet = from:Lerp(beat.To * FLAT + UP * from.Y, share)
		local going = flat(beat.To - from)
		show.Way = if share < 0.85 then going else lerpWay(going, beat.Face or going, (share - 0.85) / 0.15)
		pose.At = show.Feet
		pose.Way = show.Way
		return true
	end
end

-- ============================== The Potion Flask ==============================

-- A flask's smart aim: the bodies within NEAR of the aim are weighed, and the one picked is led LEAD seconds of its
-- walk (the throw's release and flight).
local AIM = table.freeze({ NEAR = 9, LEAD = 0.45 })

-- A throw of the Potion Flask at beat.Aim (beat.At): sent at the body near it whose splash reaches the most, a little
-- ahead of where it walks (the game's smart aim, AreaAimCore), the body turned to it, the flask thrown as the game
-- throws it (flaskMotion's release, then flaskFx), traced on its lob from the head as the server traces it
-- (GunsCore.Lob, FlaskCore.Floor: on the scene's flat floor), its break and puddle dealt where it lands (Spells/Flask).
function WitchMoves.Flask(show, beat)
	local witch = witchOf(show)
	local hero = show.Hero
	local gun = show.Gun
	local isThrown = false
	local aim = beat.Aim
	local stats = nil
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < -0.3 or since > 0.4 then return false end
		if not isThrown then
			-- This throw's numbers, made once (the throw before has long left the hand by its wind-up).
			stats = stats or show.Cores.FlaskCore.Throw(gun, witch.Count + 1, Game.SEED)
			local target = bestCrowd(show, beat.Aim, AIM.NEAR, stats.Splash)
			aim = if target then target.Feet + target.Velocity * FLAT * AIM.LEAD else beat.Aim
		end
		local way = flat(aim - show.Feet)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, way, (since + 0.3) / 0.25)
		if since >= -0.05 then show.Way = way end
		if since < 0 or isThrown then return true end
		isThrown = true
		local cores = show.Cores
		local count = witch.Count + 1
		local head = show.Feet + UP * (cores.GunsCore.Tune.EYE_HEIGHT + 0.5) * show.Size
		local floorY = show.FloorY
		-- The scene's floor is flat: the lob stops where it comes down onto it.
		local path = cores.GunsCore.Lob(gun, head, aim * FLAT + UP * floorY, function(from: Vector3, step: Vector3)
			local to = from + step
			if to.Y > floorY or step.Y >= 0 then return nil, nil, 0 end
			local share = (from.Y - floorY) / -step.Y
			return step.Magnitude * share, { Normal = UP, Position = from + step * share } :: any, 0
		end)
		local floor = path.At * FLAT + UP * floorY
		witch.Throw = {
			Count = count,
			Stats = stats,
			Path = path,
			Floor = floor,
			Normal = UP,
			Way = way,
		}
		show.HeroModule.FlaskThrow(hero)
		show.HeroModule.Kick(hero, 0.15)
		show.Cue("Flask", "Throw", show.Feet)
		if stats.IsBig then show.Cue("Flask", "ThrowBig", show.Feet) end
		return true
	end
end

-- ============================== Potion Toss ==============================

-- The left hand off the stick for a toss (`since` the release): drawn back low, flung out up ahead through the
-- release, and home onto the stick; the chest wound back and thrown forward (the client kind's stance), the body
-- turned to `way`. True while it has the body.
local function fling(show, pose, since: number, way: Vector3): boolean
	if since < -0.3 or since > 0.45 then return false end
	pose.At = show.Feet
	pose.Way = lerpWay(show.Way, way, (since + 0.3) / 0.2)
	if since >= -0.1 then show.Way = way end
	local wind = smooth((since + 0.3) / 0.2)
	local throw = smooth((since + 0.06) / 0.12)
	local home = smooth((since - 0.2) / 0.25)
	if home < 1 then pose.Hand = HAND.Back:Lerp(HAND.Fling, throw) end
	local windUp = held(since + Game.WIND_SECONDS, 0.06, Game.WIND_SECONDS, 0.05)
	local thrown = held(since, 0.06, Game.THROW_SECONDS, 0.18)
	pose.Chest += Game.WIND_CHEST * windUp * wind + Game.THROW_CHEST * thrown
	pose.HeadPitch += Game.WIND_NOD * windUp * wind + Game.THROW_NOD * thrown
	pose.Twist += 0.25 * wind * (1 - throw) - 0.15 * thrown
	return true
end

-- Where a bottle leaves `hero`'s hand on `arm` (its fist, at the arm's foot).
local function handOf(hero, arm: string): Vector3
	local frame = hero.Frames[arm]
	return if frame then (frame * CFrame.new(0, -1.1, 0)).Position else hero.Root.Position
end

-- A bottle from `from` at `zombie`'s chest, smashing where it stands when it lands (the server's smash and burn):
-- drawn by potionFx, its splash dealt on the flight's beat (WitchCore.PotionFlight).
local function bottleAt(show, from: Vector3, zombie)
	local witch = witchOf(show)
	local ability = show.Abilities.PotionToss
	local flight = show.Cores.WitchCore.PotionFlight((Zombies.Chest(zombie) - from).Magnitude)
	local last = Zombies.Chest(zombie)
	show.Fx.potionFx.ThrowAt(from, function(): Vector3?
		if Zombies.IsAlive(zombie) then last = Zombies.Chest(zombie) end
		return last
	end, nil, flight, ability.BlastRadius)
	-- It smashes where its body stands when it gets there (under the chest it followed), read as it lands.
	table.insert(witch.Owed, {
		At = show.Clock + flight,
		Smash = function(): Vector3
			return last * FLAT + UP * show.FloorY
		end,
	})
end

-- Potion Toss (beat: At, Spot: where to look for the crowd): a bottle tossed out of the left hand at the body whose
-- splash burns the most near beat.Spot (the server's monster pick, with no teammate hurt), its smash burning and
-- shoving the crowd round it.
function WitchMoves.Toss(show, beat)
	local hero = show.Hero
	local isTossed = false
	return function(t: number, _, pose)
		local since = t - beat.At
		if not fling(show, pose, since, flat(beat.Spot - show.Feet)) then return false end
		if since >= 0 and not isTossed then
			isTossed = true
			local ability = show.Abilities.PotionToss
			local target = bestCrowd(show, beat.Spot, ability.Radius * 2, ability.BlastRadius)
				or bestCrowd(show, show.Feet, ability.Range, ability.BlastRadius)
			if target then bottleAt(show, handOf(hero, "Left Arm"), target) end
			show.HeroModule.Kick(hero, 0.2)
			show.Cue("Ability", "PotionThrow", show.Feet)
		end
		return true
	end
end

-- ============================== The Cauldron ==============================

-- The Cauldron (beat: At, Spot, Seconds): called down onto beat.Spot with the left arm thrown up to the sky, the chest
-- back and the head up (the client kind's call); it falls the ability's drop, crashes down hurting and throwing out
-- what it lands among, then boils for beat.Seconds (the ability's Duration when none), every boil spitting what is in
-- its ring up and out past it; boiled dry, it sinks away.
function WitchMoves.Cauldron(show, beat)
	local witch = witchOf(show)
	local hero = show.Hero
	local isCalled = false
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < -0.25 or since > Game.CALL_SECONDS + 0.35 then return false end
		local way = flat(beat.Spot - show.Feet)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, way, (since + 0.25) / 0.2)
		if since >= 0 then show.Way = way end
		local call = held(since + 0.05, 0.12, Game.CALL_SECONDS, 0.3)
		-- Up for the call, then home onto the stick once it is given back.
		pose.Hand = if call < 0.02 and since > 0.2 then nil else HAND.Sky
		pose.Chest += Game.CALL_CHEST * call
		pose.HeadPitch += Game.CALL_NOD * call
		if since < 0 or isCalled then return true end
		isCalled = true
		local ability = show.Abilities.Cauldron
		local tune = show.Cores.WitchCore.Cauldron
		local spot = beat.Spot * FLAT + UP * show.FloorY
		local drop = ability.FlightSeconds or tune.DROP
		local seconds = beat.Seconds or ability.Duration
		witch.Cauldron = {
			At = spot,
			Radius = ability.Radius,
			LandsAt = t + drop,
			BoilAt = t + drop + tune.BOIL_TICK,
			EndsAt = t + drop + seconds,
			IsDown = false,
			IsGone = false,
		}
		show.Fx.cauldronFx.Plant(witch.CauldronId, spot, ability.Radius, seconds, drop)
		show.HeroModule.Kick(hero, 0.4)
		show.Cue("Ability", "CauldronCall", show.Feet)
		show.Cue("Ability", "CauldronFall", spot + UP * tune.DROP_HEIGHT)
		return true
	end
end

-- ============================== Midnight Ride ==============================

-- Midnight Ride (beat: At, Seconds, Center, Turns: + left, Height: under a case's ceiling): the broom climbs
-- (WitchCore.Ride's MOUNT, to its HEIGHT or beat.Height over the floor, its first pass a wave of light from where she
-- took off) and flies a circle about beat.Center that starts and ends where she stands, banking into it, then comes
-- down (DISMOUNT) where she took off. Leaning over the stick, Potion Toss empowered: every EmpoweredCooldown a bottle from the left hand and its twin
-- TWIN_DELAY after from the right, each at the crowd below whose splash burns the most (the second's away from the
-- first's), the ride's sparks raining under her.
function WitchMoves.Ride(show, beat)
	local hero = show.Hero
	local cores = show.Cores
	local tune = cores.WitchCore.Ride
	local ability = show.Abilities.MidnightRide
	local potion = show.Abilities.PotionToss
	local seconds = beat.Seconds or ability.Duration
	local home = show.Feet
	local center = beat.Center * FLAT + UP * home.Y
	local radius = ((home - center) * FLAT).Magnitude
	local turn = beat.Turns or 1
	local startAngle = math.atan2((home - center).Z, (home - center).X)
	local total = tune.MOUNT + seconds + tune.DISMOUNT
	local top = beat.Height or tune.HEIGHT
	local climb = 1.5 * top / tune.CLIMB
	local cooldown = potion.EmpoweredCooldown or 0.4
	local isMounted, isLanded = false, false
	-- The next bottle's time, the twin's and the first's spot it keeps away from, and when the left hand last threw.
	local nextThrowAt, twinAt, twinFrom, thrownAt = 0, nil, nil, -math.huge
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < 0 or since > total + Game.LAND_SECONDS then return false end
		if not isMounted then
			isMounted = true
			show.Fx.rideFx.Mount(hero.Model, seconds, true)
			show.HeroModule.Kick(hero, 0.5)
			show.Cue("Ability", "RideRise", home)
			-- The ride's loop on the rider (MidnightRide's mount), faded out as she lands (hearBroom).
			local witch = witchOf(show)
			if witch.Flight then witch.Flight:Destroy() end
			witch.Flight = show.Loop("RideFly", hero.Root)
			witch.FlightBase = if witch.Flight then witch.Flight.Volume else 0
			witch.FlightFade, witch.FlightWritten = nil, -1
			-- Started silent when the show is not heard: hearBroom only writes it from the next frame.
			if witch.Flight and not show.IsHeard() then
				witch.Flight.Volume = 0
				witch.FlightWritten = 0
			end
			nextThrowAt = t + tune.MOUNT + cooldown
		end
		-- Round the circle at the ride's pace (eased in through the mount, out through the landing), so it is home
		-- when it comes down.
		local flown = math.clamp(since / total, 0, 1)
		local around = flown * flown * (3 - 2 * flown)
		local angle = startAngle + turn * around * 2 * math.pi
		local feet = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle)) * turn
		-- Eased off the floor and back onto it, never faster than the ride's CLIMB (a curve that left at full speed
		-- jumped the whole body two thirds of a stud in its first frame).
		local height = if since > tune.MOUNT + seconds
			then top * (1 - smooth((since - tune.MOUNT - seconds) / tune.DISMOUNT))
			else top * smooth(since / climb)
		if since <= total then
			show.Feet = feet
			show.Way = flat(tangent)
		elseif not isLanded then
			isLanded = true
			show.Feet = home
			show.Fx.rideFx.Dismount(hero.Model)
			show.Cue("Ability", "RideLand", home)
			witchOf(show).FlightFade = 1
			show.Shake(0.3)
		end
		pose.At = show.Feet
		pose.Way = show.Way
		pose.Lift = if since <= total then height else 0
		local riding = held(since, 0.2, total - 0.3, 0.3)
		pose.Grip = riding > 0.5
		pose.Chest += Game.RIDE_CHEST * riding + Game.LAND_CHEST * held(since - total, 0.08, Game.LAND_SECONDS, 0.2)
		pose.HeadPitch += Game.RIDE_NOD * riding

		-- The bombs: a bottle from each hand, the left's flicked off the stick.
		local up = since >= tune.MOUNT and since < tune.MOUNT + seconds
		if up and t >= nextThrowAt then
			nextThrowAt = t + cooldown
			local first = bestCrowd(show, show.Feet, potion.Range, potion.BlastRadius)
			if first then
				bottleAt(show, handOf(hero, "Left Arm"), first)
				thrownAt = t
				twinAt = t + cores.WitchCore.Potion.TWIN_DELAY
				twinFrom = first.Feet
			end
		end
		if twinAt and t >= twinAt then
			local second =
				bestCrowd(show, show.Feet, potion.Range, potion.BlastRadius, twinFrom, potion.BlastRadius * 1.4)
			if second then bottleAt(show, handOf(hero, "Right Arm"), second) end
			twinAt = nil
		end
		local flick = held(t - thrownAt, 0.05, 0.06, 0.15)
		if up then pose.Hand = if flick > 0.02 then HAND.Back:Lerp(HAND.Fling, flick) else nil end
		return true
	end
end

-- ============================== The ending ==============================

-- The flask raised in the ending (torso space, flaskMotion's held frame's terms): the palm up and out past the right
-- shoulder, the stopper up and a little out, the tag turned out ahead to her right (toward the lens).
local RAISED = table.freeze({
	Hand = Vector3.new(1.9, 1.3, -0.35),
	Top = Vector3.new(0.2, 1, 0.05),
	Face = Vector3.new(0.65, 0, -0.75),
	SWAY = 0.06,
})

-- flaskMotion's held frame from a palm, the stopper's way and the tag's (its Held's).
local function heldFrame(hand: Vector3, top: Vector3, face: Vector3): CFrame
	local z = -top.Unit
	local across = face - z * face:Dot(z)
	local x = -across.Unit
	return CFrame.fromMatrix(hand, x, z:Cross(x), z)
end

-- The ending (beat: At, Face, Look: how far her head turns toward the lens): turned on her broom a little past the
-- lens, the flask raised up and out past her right shoulder as a toast, its tag to the lens, her head turned to it, her left
-- hand on the stick, the broom's hover bobbing and swaying under her and her own idle on it (rideFx's: her legs
-- swinging, a look round now and then, a shift in the seat); breathing. Raised from wherever the throw left the hand.
function WitchMoves.Stand(show, beat)
	local hero = show.Hero
	local lens = nil
	local from = nil
	-- The hold handed to the hero each frame, one table rewritten.
	local hold = { Held = CFrame.identity, Right = Vector3.zero }
	return function(t: number, _, pose)
		local since = t - beat.At
		if since < 0 then return false end
		lens = lens or flat(beat.Face or show.Way)
		from = from or hero.Holding.Held
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, lens, since / 0.7)
		if since >= 0.7 then show.Way = lens end
		local breathe = math.sin(since * 2 * math.pi / 3)
		local raise = smooth((since - 0.15) / 0.6)
		local sway = Vector3.new(0, math.sin(since * 2 * math.pi / 2), math.sin(since * 2 * math.pi / 3 + 1))
			* RAISED.SWAY
		local raised = heldFrame(RAISED.Hand + sway, RAISED.Top, RAISED.Face)
		local flask = from:Lerp(raised, raise)
		hold.Held, hold.Right = flask, flask.Position
		pose.Hold = hold
		pose.Chest += 0.04 * raise + 0.02 * breathe
		pose.HeadTurn += (beat.Look or -0.35) * raise
		pose.HeadPitch += 0.04 + 0.015 * breathe
		return true
	end
end

-- ============================== Stepping ==============================

-- The Witch's effects stepped one frame (a show that steps its own: the card's and the film's; the lobby steps the same
-- modules for a world show).
function WitchMoves.StepFx(show, dt: number, scale: number)
	local fx = show.Fx
	fx.rideFx.Step(dt, scale)
	fx.potionFx.Step(dt, scale)
	fx.cauldronFx.Step(dt, scale)
	fx.flaskFx.Step(dt * scale)
end

-- Whatever of the show's the Witch's effects still draw let go (a show cut short): her broom, her cauldron, her flask's
-- fumes.
function WitchMoves.Clear(show)
	local witch = show.Witch
	if not witch then return end
	local fx = show.Fx
	if witch.Flight then witch.Flight:Destroy() end
	if witch.Hover then witch.Hover:Destroy() end
	witch.Flight, witch.Hover, witch.HoverOn = nil, nil, nil
	fx.rideFx.Unwear(show)
	if witch.Cauldron and not witch.Cauldron.IsGone then fx.cauldronFx.Gone(witch.CauldronId) end
	fx.flaskFx.Drop(show.Hero.Model)
end

return WitchMoves
