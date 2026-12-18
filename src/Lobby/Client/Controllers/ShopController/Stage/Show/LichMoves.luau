-- The Lich's moves in a show (Moves' contract: LichMoves[beat.Move](show, beat) makes a step, true while it has the
-- body), each drawn through the game's own Lich effects (doomFx, skullFx, graspFx, corpseLanceFx, bonePileFx,
-- doomsdayFx, doomRayFx over lichFx) on LichCore's and SkullStaffCore's numbers, as the caster's client draws them,
-- with the server's part played here as the Lich's preview plays it (Assets/effects/lich/preview_abilities.luau): who
-- the Doom marks, the staff's hunts, where the hand slides and when it falls, which bodies the spikes go for, where the
-- guards hunt and strike, what the ray burns. The Lich glides (Hero's glide), holds the Skull Staff on skullStaffMotion
-- and gestures with the free hand.
--
-- The effects find the show's bodies through their own callbacks (BodyFrame, BodyShape, skullFx.Bodies), routed by
-- the bodies' ids (each zombie's, negative: Director's), and answer through theirs, routed by the scene's caster id
-- (scene.CasterId). skullFx's sound and shake hooks carry no caster: one fired near the show's hero is the show's (a
-- player's staff in the lobby is far off) and is voiced only while the show is heard (show.IsHeard).
local Flight = require(script.Parent:WaitForChild("Flight"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local LichMoves = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- The game's numbers where they live in a client kind or controller no show can require: the casters' stances
-- (Kinds/CorpseLance, GraveGrasp, Doomsday), the pull's burst (GraveGrasp's PULL), what the ray throws off its line
-- (Doomsday's THROW_*), how a pulled body goes (Utils/sinks), the guards' hunt (the preview's stand-in for the server
-- kind).
local Game = table.freeze({
	-- The ending's staff planted: the Grasp's slam at this share of its volume (the hand is a giant's).
	PLANT_SLAM = 0.7,
	PULL = { Pool = NumberRange.new(1, 1), Drag = NumberRange.new(8, 12), Puffs = NumberRange.new(2, 3) },
	THROW_EVERY = 10,
	THROW_REACH = 160,
	THROW_PAST = 4,
	PLOUGH_THROW = 3,
	SINK_DELAY = 0.06,
	SINK_SPEED = 17,
	-- The guards: they float onto their prey at up to HUNT_SPEED (gathering HUNT_GATHER a second, braking at
	-- HUNT_BRAKE), turning HUNT_TURN radians a second, strike once within STRIKE_NEAR, keep GUARDS_APART from each other
	-- and RAY_CLEAR past the ray's side, and shun what the other one is after (SHUN studs).
	HUNT_SPEED = 20,
	HUNT_GATHER = 26,
	HUNT_BRAKE = 34,
	HUNT_TURN = math.rad(160),
	STRIKE_NEAR = 14,
	GUARDS_APART = 17,
	RAY_CLEAR = 8,
	SHUN = 20,
	-- Corpse Lance's ring voices a lance once each SPEAR_GAP seconds at most (Kinds/CorpseLance's).
	SPEAR_GAP = 0.15,
	-- The guards are told where they are this often, as the server tells them.
	MOVE_EVERY = 0.1,
	-- A skull hook fired within this of the hero is the show's.
	NEAR = 90,
})

-- The free hand's keys (torso space) the moves pose with: hung out (Hero's own rest), thrust down at the floor
-- clawing (the Grasp's call), raised to the sky (Doomsday's call), out ahead palm first (a cast, the charge), swept up
-- (the slam's), and held up at the chest (the ending).
local HAND = table.freeze({
	Claw = Vector3.new(-1.45, -1.55, -1.05),
	Sky = Vector3.new(-1.35, 2.35, -0.35),
	Ahead = Vector3.new(-1.05, 0.5, -1.85),
	High = Vector3.new(-1.3, 1.55, -1.25),
	Chest = Vector3.new(-1.15, 0.35, -1.45),
	Back = Vector3.new(-1.75, -0.45, 0.55),
	-- Opened out from the body and down at the floor, as the arm on the planted staff is (the ending's float).
	Open = Vector3.new(-2.3, -1.05, -0.45),
})

-- A glide's lean into where it goes (Glide, Flight's terms): a float, gentler than wings.
local GLIDE: Flight.TTilt = table.freeze({
	AccelLean = 0.009,
	SideBank = 0.014,
	Most = 0.18,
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

-- The ray's bent line is dealt in this many pieces (the server kind's RAY_PIECES).
local RAY_PIECES = 10

-- The point of the flat segment `a` to `b` nearest `point` (heights kept from the segment).
local function closestOn(point: Vector3, a: Vector3, b: Vector3): Vector3
	local along = (b - a) * FLAT
	local length = along:Dot(along)
	if length < 1e-6 then return a end
	return a + (b - a) * math.clamp(((point - a) * FLAT):Dot(along) / length, 0, 1)
end

-- A held frame for the staff on `hand` (torso space): -Z along `head` to the skull, +X out of `face`, its back
-- (skullStaffMotion's frameOf).
local function staffFrame(hand: Vector3, head: Vector3, face: Vector3): CFrame
	local z = -head.Unit
	local side = face - z * face:Dot(z)
	local x = if side.Magnitude > 1e-3 then side.Unit else z:Cross(UP).Unit
	return CFrame.fromMatrix(hand, x, z:Cross(x), z)
end

-- ============================== The Lich's own state on a show ==============================

-- The show's zombie by its body id (Director's negative ids), or nil.
local function bodyOf(show, id: number)
	return show.ZombieOf[id]
end

-- How much health a body has left in the show (the scene's for its kind, else its enemy data's first wave's), taken
-- down by the moves' blows.
local function healthOf(show, zombie): number
	if not zombie.Health then
		local given = show.Scene.Health
		zombie.Health = (given and given[zombie.Kind]) or (zombie.Data and zombie.Data.BaseMaxHealth) or 60
	end
	return zombie.Health
end

-- The Lich's state on `show`, made by the first Lich move: the routes from the effects' callbacks to the show's bodies
-- and its own answers, the piles of bones lying, who the Doom marks, and every body's life for the mark's bursts.
local function lichOf(show)
	local lich = show.Lich
	if lich then return lich end
	local fx = show.Fx
	lich = {
		Id = show.CasterId,
		Piles = {},
		NextPile = 0,
		Doomed = nil,
		Alive = {},
		Casts = 0,
		RayWay = nil,
	}
	show.Lich = lich
	-- Where the Lich is, as the effects ask each frame they are stepped (StepFx).
	lich.ChestOf = function(): Vector3
		return show.Hero.Torso.Position
	end
	lich.StandOf = function(): (Vector3, Vector3)
		return show.Feet, lich.RayWay or show.Way
	end
	lich.FeetOf = function(): Vector3
		return show.Feet
	end

	-- The bodies, as each effect asks for them.
	local function frameOf(id: number): CFrame?
		local zombie = bodyOf(show, id)
		if not zombie or not Zombies.IsAlive(zombie) then return nil end
		return CFrame.new(zombie.Feet)
	end
	local function shapeOf(id: number): vector?
		local zombie = bodyOf(show, id)
		return if zombie then Zombies.Aim(zombie) else nil
	end
	for index in show.Scene.Zombies do
		local id = show.BodyId(index)
		show.On(fx.corpseLanceFx, "BodyFrame", id, frameOf)
		show.On(fx.corpseLanceFx, "BodyShape", id, shapeOf)
		show.On(fx.doomFx, "BodyFrame", id, frameOf)
		show.On(fx.doomFx, "BodyShape", id, shapeOf)
		show.On(fx.skullFx.Bodies, "GetCFrame", id, frameOf)
		show.On(fx.skullFx.Bodies, "Shape", id, function(bodyId: number): (vector?, boolean)
			return shapeOf(bodyId), false
		end)
	end

	-- Its answers, by its caster id.
	local id = lich.Id
	show.On(fx.doomFx, "OnLanded", id, function(_, at: Vector3)
		show.Cue("Ability", "DoomLand", at)
		show.HeroModule.Kick(show.Hero, 0.35)
	end)
	show.On(fx.doomFx, "OnPopped", id, function(_, at: Vector3)
		show.Cue("Ability", "DoomPop", at)
		show.Shake(0.4)
	end)
	-- A line's skull pops with its Lich given as 0.
	show.On(fx.doomFx, "OnPopped", 0, function(_, at: Vector3)
		show.Cue("Ability", "DoomPop", at)
	end)

	-- skullFx's hooks carry no caster: one fired near the hero is the show's.
	local function near(at: Vector3?): boolean
		if typeof(at) ~= "Vector3" then return true end
		return (at - show.Hero.Root.Position).Magnitude < Game.NEAR * show.Size
	end
	for _, field in { "OnCast", "OnBite", "OnBurnOut", "OnGrow", "OnChomp", "OnGulp" } do
		show.Hook(fx.skullFx, field, function(own, at: Vector3, ...)
			if not near(at) then return false end
			if own and show.IsHeard() then own(at, ...) end
			return true
		end)
	end
	for _, field in { "OnRelease", "OnBurst" } do
		show.Hook(fx.skullFx, field, function(own, head, at: Vector3, ...)
			if not near(at) then return false end
			if own and show.IsHeard() then own(head, at, ...) end
			return true
		end)
	end
	show.Hook(fx.skullFx, "OnHeadBlow", function(_, at: Vector3, isBurst: boolean)
		if not near(at) then return false end
		show.Shake(if isBurst then 0.9 else 0.35)
		if isBurst then show.Stop(0.05) end
		return true
	end)

	if not fx.corpseLanceFx.OnPileSpent then fx.corpseLanceFx.OnPileSpent = fx.bonePileFx.Spend end
	return lich
end

-- A pile of bones laid where `zombie` died (Corpse Lance's charge), under a show id of its own.
local function layPile(show, lich, at: Vector3, cause: number, seconds: number)
	lich.NextPile += 1
	local pileId = show.PileId(lich.NextPile)
	show.Fx.bonePileFx.Lay(pileId, at * FLAT + UP * show.FloorY, cause, seconds)
	lich.Piles[pileId] = { At = at * FLAT + UP * show.FloorY, Spikes = 0 }
end

-- A blow of `damage` on `zombie` from `from`: killed (thrown as a match corpse) if it has no health left, else hit.
local function deal(show, zombie, damage: number, from: Vector3, launch: Vector3?): boolean
	if not Zombies.IsAlive(zombie) then return false end
	zombie.Health = healthOf(show, zombie) - damage
	if zombie.Health > 0 then
		Zombies.Hit(zombie, show.Clock)
		return false
	end
	Zombies.Kill(zombie, from, launch)
	return true
end

-- The toughest body standing within `reach` of `at` (the Doom's pick: the tallest, the nearest of those).
local function toughest(show, at: Vector3, reach: number)
	local best, bestHeight, bestOff = nil, -1, math.huge
	for _, zombie in show.Zombies do
		if not Zombies.IsUp(zombie) then continue end
		local off = ((zombie.Feet - at) * FLAT).Magnitude
		if off > reach then continue end
		if zombie.Height > bestHeight + 0.2 or (math.abs(zombie.Height - bestHeight) <= 0.2 and off < bestOff) then
			best, bestHeight, bestOff = zombie, zombie.Height, off
		end
	end
	return best
end

-- Set up as the show starts (Director's, for a Lich scene): the routes, and the Lich Aura on the hero (doomFx: soul
-- fire off the body, both hands and its glide's mist).
function LichMoves.Begin(show)
	lichOf(show)
	show.Fx.doomFx.Aura(show.Hero.Model, true)
end

-- ============================== The way in ==============================

-- Down through a hatch (the theatre's case): held up there until beat.At, then floating down beat.Height over
-- beat.Seconds, eased in and out onto the glide's height, the mist under it blown out as it settles.
function LichMoves.Descend(show, beat)
	local height = beat.Height or 16
	local seconds = beat.Seconds or 1.1
	local isLanded = false
	return function(t: number, _, pose)
		if t > beat.At + seconds + (beat.Hold or 0.4) then return false end
		pose.At = show.Feet
		pose.Way = show.Way
		local share = math.clamp((t - beat.At) / seconds, 0, 1)
		-- Eased in and out (smootherstep): it lets go of the hatch slowly and floats onto its height, never starting at
		-- speed in a frame.
		local left = 1 - share * share * share * (share * (share * 6 - 15) + 10)
		pose.Lift = height * left
		pose.Lean = -0.1 * left
		pose.HeadPitch = -0.25 * left
		pose.Hand = HAND.Back:Lerp(HAND.High, left * 0.6)
		pose.Right += Vector2.new(-0.35 * left, 0.08 * left)
		pose.Left += Vector2.new(-0.25 * left, 0.08 * left)
		if share >= 1 and not isLanded then
			isLanded = true
			-- It floats down onto its glide: the mist under it blown out, no stomp.
			show.Fx.doomFx.GlideCue(show.Hero.Model, "Land", 0.9)
			show.Cue("Ability", "DoomLand", show.Feet)
			show.Shake(0.4)
			show.HeroModule.Kick(show.Hero, 0.6)
		end
		return true
	end
end

-- From where it stands to beat.To over beat.Seconds on Flight's way (eased, floated up beat.Rise and bowed out by
-- beat.Bow at its middle, leant into setting off and back coming in, banked into its speed sideways: GLIDE, gentler
-- than wings), facing its way and turned onto beat.Face from beat.TurnFrom of it on (0.66 when nil); the free hand
-- trailing.
function LichMoves.Glide(show, beat)
	local seconds = beat.Seconds
	local rise = beat.Rise or 0
	local bow = beat.Bow or Vector3.zero
	local turnFrom = beat.TurnFrom or 0.66
	local from = nil
	local isDone = false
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
			show.Fx.doomFx.GlideCue(show.Hero.Model, "Hop", 0.3)
		end
		local way = flat(beat.To - from)
		local face = if beat.Face then flat(beat.Face) else way
		local facing = lerpWay(lerpWay(show.Way, way, u / 0.25), face, (u - turnFrom) / (1 - turnFrom))
		pose.At = Flight.At(from, beat.To, bow, u)
		pose.Way = facing
		pose.Lift += Flight.Rise(rise, u)
		local lean, roll = Flight.Tilt(from, beat.To, bow, u, seconds, facing, GLIDE)
		pose.Lean += lean
		pose.Roll += roll
		pose.Hand = HAND.Back
		show.Feet = pose.At
		return true
	end
end

-- ============================== Doom ==============================

-- The passive from beat.At on: the crystal skull over the toughest body within LichCore.Doom.REACH of the Lich, flying
-- on to the next when that one dies; every body that dies under a skull (the mark's or a Doomsday line's) bursts it.
-- It never takes the body.
function LichMoves.Doom(show, beat)
	local lich = lichOf(show)
	local reach = show.Cores.LichCore.Doom.REACH * (beat.Reach or 1)
	local fx = show.Fx
	return function(t: number)
		if t < beat.At then return false end
		-- A death the effects are told of, as Bodies.Killed tells them in the game.
		for index, zombie in show.Zombies do
			local id = show.BodyId(index)
			local isAlive = Zombies.IsAlive(zombie)
			if lich.Alive[id] and not isAlive then fx.doomFx.BodyGone(id) end
			lich.Alive[id] = isAlive
		end
		local doomed = lich.Doomed
		if doomed and Zombies.IsAlive(doomed) then return false end
		local next = toughest(show, show.Feet, reach)
		if next ~= doomed then
			lich.Doomed = next
			fx.doomFx.Mark(lich.Id, if next then next.Id else 0)
		end
		return false
	end
end

-- ============================== The Skull Staff ==============================

-- Each of beat.Casts ({ At, Aim }) cast as SkullStaffController casts (the lunge, the jaw, the skulls out of it in a
-- fan) and hunted as the server hunts (SkullStaffCore.Plan round the aim, each bite dealt on its beat). The hero faces
-- each aim; the free hand flung out after the skulls.
function LichMoves.Staff(show, beat)
	local lich = lichOf(show)
	local fx, core = show.Fx, show.Cores.SkullStaffCore
	local tune = core.Tune
	local hero, gun = show.Hero, show.Gun
	local done, bites, hunts = 0, {}, {}
	local last = 0
	for _, cast in beat.Casts do
		last = math.max(last, cast.At)
	end
	local function mouth(): (Vector3?, Vector3?)
		return show.HeroModule.Mouth(hero)
	end

	return function(t: number, _, pose)
		if t < beat.Casts[1].At - 0.3 or t > last + (beat.Hold or 0.9) then return false end
		-- The cast now (or the next), which the body turns to.
		local current = beat.Casts[math.max(done, 1)]
		local upcoming = beat.Casts[done + 1]
		if upcoming and t >= upcoming.At - 0.3 then current = upcoming end
		local way = flat(current.Aim - show.Feet)
		pose.At = show.Feet
		pose.Way = way
		show.Way = way
		for index, cast in beat.Casts do
			if done >= index or t < cast.At then continue end
			done = index
			lich.Casts += 1
			hero.staffMotion.Cast(hero.Motion, gun.FireInterval)
			fx.skullFx.Cast(hero.Model, lich.Casts, mouth, cast.Aim)
			-- The server's hunt, planned at the press from the head.
			local from = hero.Head.Position
			local prey = {}
			for zombieIndex, zombie in show.Zombies do
				if not Zombies.IsUp(zombie) then continue end
				table.insert(prey, {
					Id = show.BodyId(zombieIndex),
					At = Zombies.Chest(zombie),
					IsBoss = false,
					Left = healthOf(show, zombie),
				})
			end
			core.Plan(prey, from, cast.Aim, tune.SKULLS, tune.RELEASE + tune.FAN_SECONDS, gun.Damage, gun, hunts)
			local sent = {}
			for skull, hunt in hunts do
				local out = { Ids = {}, Beats = {} }
				for bite, bodyId in hunt.Ids do
					out.Ids[bite] = bodyId
					out.Beats[bite] = math.round(hunt.Beats[bite] * 1000)
					table.insert(bites, { Id = bodyId, At = t + hunt.Beats[bite], From = from })
				end
				sent[skull] = out
			end
			fx.skullFx.Hunt(hero.Model, lich.Casts, from, false, sent)
			show.HeroModule.Kick(hero, 0.25)
			show.Shake(0.12)
		end
		for index = #bites, 1, -1 do
			local bite = bites[index]
			if t < bite.At then continue end
			table.remove(bites, index)
			local zombie = bodyOf(show, bite.Id)
			if zombie then deal(show, zombie, gun.Damage, bite.From) end
		end
		-- The free hand flung out after each volley.
		local since = t - beat.Casts[math.max(done, 1)].At
		local fling = if done > 0 then math.max(0, 1 - math.abs(since - 0.18) / 0.35) else 0
		pose.Hand = HAND.Back:Lerp(HAND.Ahead, fling)
		pose.Chest += -0.06 * fling
		return true
	end
end

-- The Death's Head (beat: At, Aim): the staff raised and the giant skull grown in its jaws, let out down the aim,
-- chomping every body it closes on (swallowed as they die) and bursting where it stops into a swarm that hunts.
function LichMoves.DeathsHead(show, beat)
	local lich = lichOf(show)
	local fx, core = show.Fx, show.Cores.SkullStaffCore
	local tune = core.Tune
	local hero, gun = show.Hero, show.Gun
	local count, start, way, reach = nil, nil, nil, nil
	local chomped, isBurst, burstAt = {}, false, nil
	local bites, hunts = {}, {}
	-- The bodies its jaws close on this frame (skullFx.Chomp reads them and keeps nothing).
	local ids = {}
	local function mouth(): (Vector3?, Vector3?)
		return show.HeroModule.Mouth(hero)
	end
	local function never(): boolean
		return false
	end

	return function(t: number, _, pose)
		if t < beat.At - 0.25 then return false end
		local age = t - beat.At
		if isBurst and #bites == 0 and t > burstAt + 0.6 then return false end
		local aimWay = flat(beat.Aim - show.Feet)
		pose.At = show.Feet
		pose.Way = aimWay
		show.Way = aimWay
		if age >= 0 and not count then
			lich.Casts = math.max(lich.Casts + 1, core.HeadEvery(gun))
			count = lich.Casts
			hero.staffMotion.Head(hero.Motion)
			fx.skullFx.Head(hero.Model, count, mouth, false, never)
		end
		if count and not start and age >= tune.HEAD_RELEASE then
			local eye = hero.Head.Position
			start, way, reach = core.HeadLine(eye, beat.Aim, aimWay, nil)
			reach = math.min(reach, beat.Reach or reach)
			fx.skullFx.HeadLine(hero.Model, count, start, way, reach, mouth, never)
		end
		-- The free hand thrown up as the skull grows, out after it as it goes.
		local raise = smooth(age / 0.3) * (1 - smooth((age - tune.HEAD_RELEASE) / 0.25))
		local after = smooth((age - tune.HEAD_RELEASE) / 0.2) * (1 - smooth((age - 1.2) / 0.5))
		pose.Hand = HAND.Back:Lerp(HAND.High, raise):Lerp(HAND.Ahead, after)
		pose.Chest += 0.12 * raise - 0.1 * after
		pose.HeadPitch += 0.15 * raise
		if start and not isBurst then
			local at, along = core.HeadAt(start, way, reach, age)
			table.clear(ids)
			for index, zombie in show.Zombies do
				if chomped[zombie] or not Zombies.IsUp(zombie) then continue end
				if not core.InJaws(at, zombie.Feet, zombie.Height * 0.2, gun) then continue end
				chomped[zombie] = true
				table.insert(ids, show.BodyId(index))
				deal(show, zombie, gun.Damage * tune.HEAD_SHARE * 4, at)
			end
			if #ids > 0 then fx.skullFx.Chomp(hero.Model, count, ids) end
			if along >= reach then
				-- Burst into the swarm, which hunts from where it stopped.
				isBurst, burstAt = true, t
				local prey = {}
				for index, zombie in show.Zombies do
					if not Zombies.IsUp(zombie) then continue end
					table.insert(prey, {
						Id = show.BodyId(index),
						At = Zombies.Chest(zombie),
						IsBoss = false,
						Left = healthOf(show, zombie),
					})
				end
				core.Plan(prey, at, at, tune.SWARM, 0, gun.Damage, gun, hunts)
				local sent = {}
				for skull, hunt in hunts do
					local out = { Ids = {}, Beats = {} }
					for bite, bodyId in hunt.Ids do
						out.Ids[bite] = bodyId
						out.Beats[bite] = math.round(hunt.Beats[bite] * 1000)
						table.insert(bites, { Id = bodyId, At = t + hunt.Beats[bite], From = at })
					end
					sent[skull] = out
				end
				fx.skullFx.Hunt(hero.Model, count, at, true, sent)
			end
		end
		for index = #bites, 1, -1 do
			local bite = bites[index]
			if t < bite.At then continue end
			table.remove(bites, index)
			local zombie = bodyOf(show, bite.Id)
			if zombie then deal(show, zombie, gun.Damage, bite.From) end
		end
		return true
	end
end

-- ============================== The Grasp of the Grave ==============================

-- The hand clawing out ahead of the Lich (beat.Way), sliding and steering onto the crowd round beat.Target as the
-- server slides it (LichCore.GraspSteer), ploughing through what its forearm meets, and toppling palm first onto the
-- crowd: what the palm lands on is pulled under the floor, and each leaves a pile of bones (the Doomed two).
function LichMoves.Grasp(show, beat)
	local lich = lichOf(show)
	local fx, core = show.Fx, show.Cores.LichCore
	local tune = core.Grasp
	local hero = show.Hero
	local data = show.Abilities.GraveGrasp
	local id = lich.Id
	local radius = beat.Radius or data.Radius
	local size = radius / tune.HAND_RADIUS
	local speed = beat.Speed or data.Speed
	local hole, facing = nil, nil
	local isCast, fallAt, landedAt = false, nil, nil
	local fallFrom, fallSpeed = nil, 0
	local lastOff, toldAt = math.huge, -1
	local slamStance = 0
	-- What it is sent at: the middle of the crowd standing round beat.Target, looked for again every LOOK seconds as the
	-- server looks (the crowd walks on meanwhile).
	local target, lookedAt = beat.Target, -math.huge
	local function lookForCrowd(): Vector3
		local sum, count = Vector3.zero, 0
		for _, zombie in show.Zombies do
			if not Zombies.IsUp(zombie) then continue end
			if ((zombie.Feet - target) * FLAT).Magnitude > (beat.Gather or 12) then continue end
			sum += zombie.Feet
			count += 1
		end
		return if count > 0 then (sum / count) * FLAT + UP * show.FloorY else target
	end

	show.On(fx.graspFx, "OnBurst", id, function(_, at: Vector3)
		show.Cue("Ability", "GraspBurst", at)
		show.Shake(0.8)
		show.HeroModule.Kick(hero, 0.5)
	end)
	show.On(fx.graspFx, "OnTorn", id, function(_, at: Vector3)
		show.Blasts.Add(at, tune.PLOUGH_REACH * size + Game.PLOUGH_THROW)
		show.Cue("Ability", "GraspTear", at)
		show.Shake(0.12)
	end)
	show.On(fx.graspFx, "OnFalling", id, function(_, palm: Vector3)
		show.Cue("Ability", "GraspFall", palm)
	end)
	show.On(fx.graspFx, "OnLanded", id, function(_, palm: Vector3, reach: number)
		landedAt = show.Clock
		show.Cue("Ability", "GraspSlam", palm)
		show.Blasts.Add(palm - UP * 2, reach + tune.GRACE)
		local laid = 0
		for _, zombie in show.Zombies do
			if not Zombies.IsUp(zombie) then continue end
			if ((zombie.Feet - palm) * FLAT).Magnitude > reach + tune.GRACE then continue end
			local isDoomed = zombie == lich.Doomed
			Zombies.Sink(zombie, Game.SINK_DELAY, Game.SINK_SPEED)
			fx.lichFx.Burst("Pull", Game.PULL, zombie.Feet * FLAT + UP * show.FloorY, UP)
			show.Cue("Ability", "GraspPull", zombie.Feet)
			for _ = 1, if isDoomed then show.Cores.LichCore.Doom.GRASPED_PILES else 1 do
				if laid >= tune.PILES_MOST then break end
				laid += 1
				local turn = laid * 2.39996
				local off = if isDoomed then Vector3.new(math.cos(turn), 0, math.sin(turn)) * 1.5 else Vector3.zero
				layPile(show, lich, zombie.Feet + off, 1, beat.PileSeconds or tune.PILE_SECONDS)
			end
		end
		show.Shake(1.2)
		show.Stop(0.1)
		show.HeroModule.Kick(hero, 1)
	end)

	return function(t: number, dt: number, pose)
		if t < beat.At then return false end
		if landedAt and t > landedAt + (beat.After or 0.6) then return false end
		local age = t - beat.At
		local way = flat(beat.Way or show.Way)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, way, age / 0.2)
		if not isCast then
			isCast = true
			hole = show.Feet * FLAT + UP * show.FloorY + way * (tune.FROM * size)
			facing = way
			show.Cue("Ability", "GraspCall", hero.Root.Position)
			fx.graspFx.Burst(id, hole, facing, size)
		end
		if not fallAt and age - lookedAt >= tune.LOOK then
			lookedAt = age
			target = lookForCrowd()
		end
		if not fallAt and age >= tune.BURST then
			-- The server's slide: slow, then faster, steered onto the crowd, toppling once its palm (with what it slides
			-- on as it falls) would land on it.
			local travelled = age - tune.BURST
			local pace = core.GraspPace(travelled)
			local reach = tune.PALM_AHEAD * size + core.GraspGlide(speed * pace)
			hole, facing = core.GraspSteer(hole, facing, target, reach, speed * pace * dt, math.rad(tune.TURN_DEG) * dt)
			if age - toldAt >= Game.MOVE_EVERY then
				toldAt = age
				fx.graspFx.Move(id, hole, facing)
			end
			local off = core.GraspOff(hole, facing, target, reach)
			local isOver = travelled >= tune.TRAVEL_LEAST and core.GraspIsOver(off, lastOff, size, radius)
			lastOff = off
			if isOver or travelled >= data.Duration then
				fallAt, fallFrom, fallSpeed = age, hole, speed * pace
				fx.graspFx.Slam(id, hole, facing, hole + facing * reach, radius, tune.FALL)
			end
		elseif fallAt and age < fallAt + tune.FALL then
			-- Sliding on as it topples.
			hole = fallFrom + facing * (core.GraspGlide(fallSpeed) * core.GraspFallShare((age - fallAt) / tune.FALL))
		end
		if age >= tune.BURST and (not fallAt or age < fallAt + tune.FALL) then
			-- What its forearm ploughs through is killed and thrown off its way.
			for _, zombie in show.Zombies do
				if not Zombies.IsUp(zombie) then continue end
				if ((zombie.Feet - hole) * FLAT).Magnitude > tune.PLOUGH_REACH * size + 1 then continue end
				local side = (zombie.Feet - hole) * FLAT
				local out = if side.Magnitude > 1e-3 then side.Unit else Vector3.new(-facing.Z, 0, facing.X)
				Zombies.Kill(zombie, hole - UP * 2, out * 16 + facing * 10 + UP * 26)
			end
		end

		-- The body: sunk and leant in as it calls the hand up, the free hand clawing at the floor; then steering it,
		-- the hand raised and following it; brought down with it.
		local call = smooth(age / 0.18) * (1 - smooth((age - tune.BURST) / 0.3))
		if fallAt and age >= fallAt then slamStance = smooth((age - fallAt) / 0.15) end
		local steer = smooth((age - tune.BURST) / 0.3) * (1 - slamStance)
		pose.Drop = 0.5 * call + 0.2 * slamStance
		pose.Chest += -0.3 * call - 0.2 * slamStance + 0.08 * steer
		pose.Lean += 0.12 * call + 0.1 * slamStance
		pose.HeadPitch += -0.1 * call + 0.05 * steer
		local slam = if fallAt then smooth((age - fallAt) / tune.FALL) else 0
		pose.Hand = HAND.Back:Lerp(HAND.Claw, call):Lerp(HAND.High, steer):Lerp(HAND.Claw, slam)
		-- The way it faces follows the hand as it slides.
		if hole and age >= tune.BURST then pose.Way = lerpWay(way, flat(hole + facing * 6 - show.Feet), steer * 0.6) end
		return true
	end
end

-- ============================== Corpse Lance ==============================

-- The ring of bone round the Lich spearing the nearest bodies in its reach (as the server picks them: TAbility.Blows
-- of them, each as the ring reaches it), then the spikes out of the piles of bones near the Lich (two a pile,
-- beat.Piles at the most) and the Lich's own LichCore.Lance.OWN out of the floor round it: all at the Doomed first
-- while it is owed beat.Doomed spikes, then each at the nearest living body, flown on LanceFlight; each body a spike
-- goes into is killed and thrown on.
function LichMoves.Lance(show, beat)
	local lich = lichOf(show)
	local fx, core = show.Fx, show.Cores.LichCore
	local tune = core.Lance
	local hero = show.Hero
	local id = lich.Id
	local isCast, lastAt = false, math.huge
	local data = show.Abilities.CorpseLance

	show.On(fx.corpseLanceFx, "OnBurst", id, function(_, at: Vector3)
		show.Cue("Ability", "LanceBurst", at)
	end)
	show.On(fx.corpseLanceFx, "OnLeft", id, function(_, at: Vector3, index: number)
		show.Cue("Ability", "LanceFly", at)
		show.Shake(0.08 + 0.02 * math.min(index, 8))
	end)
	show.On(fx.corpseLanceFx, "OnRing", id, function(_, at: Vector3)
		show.Cue("Ability", "LanceRing", at)
		show.Shake(0.4)
	end)
	-- A lance is heard once each SPEAR_GAP seconds at most, as the game voices them (Kinds/CorpseLance).
	local spearHeardAt = -math.huge
	show.On(fx.corpseLanceFx, "OnSpear", id, function(_, at: Vector3, out: Vector3)
		if os.clock() - spearHeardAt >= Game.SPEAR_GAP then
			spearHeardAt = os.clock()
			show.Cue("Ability", "LanceSpear", at)
		end
		local best, bestOff = nil, 3
		for _, zombie in show.Zombies do
			if not Zombies.IsAlive(zombie) then continue end
			local off = ((zombie.Feet - at) * FLAT).Magnitude
			if off < bestOff then
				best, bestOff = zombie, off
			end
		end
		if best then deal(show, best, data.Damage * (beat.Strength or 1), at - out * 3) end
		show.Shake(0.12)
	end)
	show.On(fx.corpseLanceFx, "OnLanded", id, function(_, at: Vector3, way: Vector3, isBody: boolean)
		show.Cue("Ability", if isBody then "LanceHit" else "LanceStick", at)
		if not isBody then return end
		show.Blasts.Add(at - way * tune.THROW_BACK, tune.THROW_RADIUS)
		local best, bestOff = nil, 4
		for _, zombie in show.Zombies do
			if not Zombies.IsAlive(zombie) then continue end
			local off = ((zombie.Feet - at) * FLAT).Magnitude
			if off < bestOff then
				best, bestOff = zombie, off
			end
		end
		if best then deal(show, best, data.Damage * (beat.Strength or 1), at - way * 3) end
		-- No hit-stop a spike: a volley of them stuttered.
		show.Shake(0.25)
	end)

	return function(t: number, _, pose)
		if t < beat.At then return false end
		local age = t - beat.At
		if isCast and age > lastAt + 0.5 then return false end
		local way = flat(beat.Way or show.Way)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, way, age / 0.2)
		if not isCast then
			isCast = true
			show.Way = way
			show.Cue("Ability", "LanceCall", hero.Root.Position)
			-- Every pile on the field, nearest first, two spikes each; then its own round it.
			local feet = show.Feet * FLAT + UP * show.FloorY
			local piles = {}
			for pileId, pile in lich.Piles do
				table.insert(piles, { Id = pileId, Off = ((pile.At - feet) * FLAT).Magnitude, At = pile.At })
			end
			table.sort(piles, function(a, b)
				return a.Off < b.Off
			end)
			local froms, pileIds = {}, {}
			for _, pile in piles do
				if #froms >= tune.MOST then break end
				for index = 1, tune.PILE_SPIKES do
					local turn = index * 2.39996 + #froms
					table.insert(froms, pile.At + Vector3.new(math.cos(turn), 0, math.sin(turn)) * 1.6)
					table.insert(pileIds, pile.Id)
				end
				lich.Piles[pile.Id] = nil
			end
			local own = math.max(tune.OWN, beat.Own or 0)
			local facing = math.atan2(way.Z, way.X)
			for index = 1, own do
				local turn = facing + math.rad((index - (own + 1) / 2) * tune.OWN_FAN_DEG)
				table.insert(froms, feet + Vector3.new(math.cos(turn), 0, math.sin(turn)) * tune.OWN_OUT)
				table.insert(pileIds, 0)
			end
			-- The server's picks: the Doomed while it is owed, then the nearest living one not yet owed a spike.
			local owed = {}
			if lich.Doomed and Zombies.IsUp(lich.Doomed) then owed[lich.Doomed] = beat.Doomed or 4 end
			local targets, seconds, ends = {}, {}, {}
			for index, from in froms do
				local target = nil
				local doomed = lich.Doomed
				if doomed and (owed[doomed] or 0) > 0 then
					target = doomed
				else
					local bestOff = math.huge
					for _, zombie in show.Zombies do
						if not Zombies.IsUp(zombie) or owed[zombie] == 0 then continue end
						local off = (zombie.Feet - from).Magnitude
						if off < bestOff and off < data.Range then
							target, bestOff = zombie, off
						end
					end
				end
				if target then owed[target] = (owed[target] or 1) - 1 end
				targets[index] = if target then target.Id else 0
				ends[index] = if target then target.Feet else from + way * 14
				seconds[index] = core.LanceFlight((ends[index] - from).Magnitude)
			end
			-- The server's ring: the nearest Blows bodies standing in its reach, each as the ring reaches it.
			local ringed = {}
			for _, zombie in show.Zombies do
				if not Zombies.IsUp(zombie) then continue end
				local off = ((zombie.Feet - feet) * FLAT).Magnitude
				if off <= data.BlastRadius then table.insert(ringed, { Zombie = zombie, Off = off }) end
			end
			table.sort(ringed, function(a, b)
				return a.Off < b.Off
			end)
			local ringIds, delays = {}, {}
			for index = 1, math.min(#ringed, data.Blows) do
				ringIds[index] = ringed[index].Zombie.Id
				delays[index] = core.RingDelay(ringed[index].Off)
			end
			fx.corpseLanceFx.Ring(id, feet, data.BlastRadius, ringIds, delays)
			fx.corpseLanceFx.Volley(id, hero.Torso.Position, froms, targets, pileIds, seconds, ends)
			lastAt = core.LanceLeaves(#froms) + 0.9
			show.HeroModule.Kick(hero, 0.4)
		end
		-- Thrown back as it calls the dead up, then forward as the ring bursts, the free hand flung out after it.
		local throw = smooth((age - tune.RING_AT) / 0.12)
		local call = smooth(age / 0.15) * (1 - throw)
		local back = smooth((age - lastAt + 0.4) / 0.4)
		pose.Chest += (0.2 * call - 0.24 * throw) * (1 - back)
		pose.HeadPitch += (0.18 * call - 0.08 * throw) * (1 - back)
		pose.Hand = HAND.Back:Lerp(HAND.Sky, call * 0.7):Lerp(HAND.Ahead, throw * (1 - back))
		return true
	end
end

-- ============================== Doomsday ==============================

-- The storm, the two guards rising either side, the ray charged in a ball before the Lich and fired along beat.Way at
-- LichCore.Doomsday.RAY_AT, swept to beat.SweepTo over its burn (LichCore.RaySteer and RayPoint, as the server steers
-- it), burning what it crosses (a third of the line Doomed instead, under the line's skulls); the guards hunting and
-- striking for beat.Guard seconds once up (the preview's stand-in for the server's hunt), then dying one after another
-- into piles of bones (beat.Room: two corners they float between, a world show's case). The Lich calls with the
-- staff raised and the free hand to the sky, levels both at the ball as it fills, and is thrown on by the shot,
-- turning with the ray.
function LichMoves.Doomsday(show, beat)
	local lich = lichOf(show)
	local fx, core = show.Fx, show.Cores.LichCore
	local tune = core.Doomsday
	local blows = core.BLOWS
	local hero = show.Hero
	local data = show.Abilities.Doomsday
	local id = lich.Id
	local guardSeconds = beat.Guard or 4
	-- Under a low ceiling (the theatre's case) the guards are drawn smaller, and hunt and strike at that size.
	local guardSize = beat.GuardSize or tune.SIZE
	local reach = beat.Reach or tune.RAY_LENGTH
	-- Under a low ceiling (the theatre's case) the ray is narrower too (beat.Half), drawn and dealt.
	local half = beat.Half or data.Radius
	local way = flat(beat.Way or show.Way)
	local sweepTo = flat(beat.SweepTo or way)
	local feet = nil
	local isCast, firedAt, isEnded = false, nil, false
	local rayWay, rayFar, raySpin = way, way, 0
	local guards = {}
	-- Read by the offline probe: what each guard hunts.
	lich.Guards = guards
	local movedAt = -1
	local burned = {}
	-- Where the guards are told they are (doomsdayFx.Move reads them and keeps nothing), and the steered ray's points
	-- this frame.
	local ats, ways = {}, {}
	local rayPoints = table.create(RAY_PIECES + 1)
	-- The staff held up over the head as the storm is called.
	local staffUp = staffFrame(Vector3.new(1.25, 1.35, -0.55), Vector3.new(0.08, 1, 0.12), Vector3.new(-0.05, -0.1, 1))

	show.On(fx.doomsdayFx, "OnCalled", id, function(_, at: Vector3)
		show.Cue("Ability", "DoomsdaySky", at)
	end)
	show.On(fx.doomsdayFx, "OnRise", id, function(_, at: Vector3)
		show.Cue("Ability", "GuardRise", at)
		show.Shake(0.9)
	end)
	show.On(fx.doomsdayFx, "OnRoar", id, function(_, at: Vector3)
		show.Cue("Ability", "GuardRoar", at)
		show.Shake(0.5)
	end)
	show.On(fx.doomsdayFx, "OnSwing", id, function(_, at: Vector3, blowId: number)
		show.Cue("Ability", if blowId == core.SLAM then "GuardSlamUp" else "GuardSwing", at)
	end)
	show.On(fx.doomsdayFx, "OnBlow", id, function(_, middle: Vector3, blowId: number, blowReach: number)
		local isSlam = blowId == core.SLAM
		show.Cue("Ability", if isSlam then "GuardSlam" else "GuardRake", middle)
		show.Blasts.Add(middle - UP * 2, blowReach + 3)
		for _, zombie in show.Zombies do
			if not Zombies.IsUp(zombie) then continue end
			if ((zombie.Feet - middle) * FLAT).Magnitude > blowReach + 2 then continue end
			deal(show, zombie, data.GuardDamage * 4, middle - UP * 2)
		end
		show.Shake(if isSlam then 1 else 0.6)
	end)
	show.On(fx.doomsdayFx, "OnDeath", id, function(_, at: Vector3)
		show.Cue("Ability", "GuardDeath", at)
	end)
	show.On(fx.doomsdayFx, "OnCatch", id, function(_, at: Vector3)
		show.Cue("Ability", "GuardCatch", at)
		show.Shake(0.25)
	end)
	show.On(fx.doomsdayFx, "OnThud", id, function(_, at: Vector3)
		show.Cue("Ability", "GuardThud", at)
		show.Shake(0.4)
	end)
	show.On(fx.doomsdayFx, "OnDown", id, function(_, at: Vector3)
		show.Cue("Ability", "GuardFall", at)
		show.Shake(0.6)
		layPile(show, lich, at, 2, tune.PILE_SECONDS)
	end)
	show.On(fx.doomRayFx, "OnNotch", id, function(_, at: Vector3, level: number)
		show.Cue("Ability", "DoomsdayCharge" .. level, at)
		show.Shake(0.15 * level)
		show.HeroModule.Kick(hero, 0.2 * level)
	end)
	show.On(
		fx.doomRayFx,
		"OnFired",
		id,
		function(_, from: Vector3, rayWayNow: Vector3, length: number, halfWidth: number, far: Vector3, isWall: boolean)
			show.Cue("Ability", "DoomsdayRay", from)
			if isWall then show.Cue("Ability", "DoomsdayRayBurn", far) end
			for along = 0, math.min(length, Game.THROW_REACH), Game.THROW_EVERY do
				show.Blasts.Add(from + rayWayNow * along - UP * tune.RAY_UP, halfWidth + Game.THROW_PAST)
			end
			show.Shake(1.4)
			show.Stop(0.08)
			show.HeroModule.Kick(hero, 1.2)
		end
	)
	show.On(fx.doomRayFx, "OnBurning", id, function(_, at: Vector3, halfWidth: number)
		show.Blasts.Add(at, halfWidth + Game.THROW_PAST)
	end)
	show.On(fx.doomRayFx, "OnOut", id, function(_, at: Vector3)
		show.Cue("Ability", "DoomsdayRayOut", at)
	end)

	-- Which side of the ray's line (as it is cast) a flat `offset` from the Lich's feet lies: 1 or -1.
	local function sideOf(offset: Vector3): number
		return if way:Cross(offset).Y >= 0 then 1 else -1
	end

	-- How far `point` is across the floor from the ray's near part while it burns, and the way out of it.
	local function offRay(point: Vector3, age: number): (number, Vector3)
		if not firedAt or age > tune.RAY_AT + tune.RAY_SECONDS then return math.huge, Vector3.zero end
		local near = math.min(reach, tune.RAY_LENGTH * tune.RAY_SPLIT)
		local off = (point - feet) * FLAT
		local along = math.clamp(off:Dot(rayWay), 0, near)
		local out = off - rayWay * along
		return out.Magnitude, if out.Magnitude > 1e-3 then out.Unit else Vector3.new(-rayWay.Z, 0, rayWay.X)
	end

	return function(t: number, dt: number, pose)
		if t < beat.At then return false end
		local age = t - beat.At
		local endsAt = tune.GUARD_AT + guardSeconds
		-- The body is let go once the guards are told to die and the staff is home from the shot; the move runs on until
		-- the last guard has died (let go with the body, a guard due to die after it stood on to the end).
		local homeAt = tune.RAY_AT + tune.RAY_SECONDS + 0.65
		local isBodyDone = isEnded and age > math.max(endsAt + (beat.After or 0.4), homeAt)
		if isBodyDone then
			local isAllDead = true
			for _, guard in guards do
				if not guard.DiedAt then isAllDead = false end
			end
			if isAllDead then return false end
		end
		feet = feet or (show.Feet * FLAT + UP * show.FloorY)
		if not isBodyDone then pose.At = show.Feet end
		if not isCast then
			isCast = true
			show.Way = way
			show.Cue("Ability", "DoomsdayCall", hero.Root.Position)
			fx.doomsdayFx.Call(id, false, feet, way, tune.GUARDS, guardSeconds, guardSize, true)
			fx.doomRayFx.Charge(id, feet, way)
			show.HeroModule.Kick(hero, 0.8)
			for index = 1, tune.GUARDS do
				local post = core.PostWay(index, way)
				guards[index] = {
					At = feet + post * (tune.POST * guardSize / tune.SIZE),
					Way = post,
					GoesAt = core.GuardGoes(index),
					ReadyAt = core.GuardGoes(index),
					Turn = index - 1,
					Speed = 0,
					Prey = nil,
					DiedAt = nil :: number?,
					-- Which side of the ray's line its post is (beat.OwnSide: it hunts that side only).
					Side = sideOf(post),
				}
			end
		end
		lich.RayWay = rayWay
		if not firedAt and age >= tune.RAY_AT then
			firedAt = age
			fx.doomRayFx.Fire(id, feet, way, reach, half)
			-- The server's blow down the line: its damage to everything on it, and the Doom on whatever lives through
			-- it, under the line's skulls (a third Doomed and unhurt walked on through the beam).
			local doomed = {}
			for index, zombie in show.Zombies do
				if not Zombies.IsUp(zombie) then continue end
				local off = zombie.Feet - feet
				local radius = zombie.Height * 0.2
				if not core.IsInRay(off.X, off.Z, radius, way.X, way.Z, tune.RAY_FROM, reach, half, tune.RAY_GRACE) then
					continue
				end
				burned[zombie] = true
				if not deal(show, zombie, data.Damage, zombie.Feet - way * 6) then
					table.insert(doomed, show.BodyId(index))
				end
			end
			if #doomed > 0 then fx.doomFx.Line(doomed, guardSeconds) end
		end
		-- Read by the offline probe: whether the ray burns now.
		lich.RayBurning = firedAt ~= nil and age < firedAt + tune.RAY_SECONDS
		if firedAt and age < firedAt + tune.RAY_SECONDS then
			-- The server's steering: the aim swept to beat.SweepTo, the near part after it, the far part after that.
			local share = math.clamp((age - firedAt) / (tune.RAY_SECONDS - 0.4), 0, 1)
			local aim = lerpWay(way, sweepTo, share)
			rayWay, raySpin = core.RaySteer(rayWay, raySpin, aim, dt)
			local behind = math.abs(math.atan2(rayFar.Z * rayWay.X - rayFar.X * rayWay.Z, rayFar:Dot(rayWay)))
			rayFar = core.TurnFlat(rayFar, rayWay, behind * (1 - math.exp(-tune.RAY_BEND * dt)))
			local nearMost = tune.RAY_LENGTH * tune.RAY_SPLIT
			local near = math.min(reach, nearMost)
			local from = feet + UP * tune.RAY_UP
			fx.doomRayFx.Steer(id, from, rayWay, rayFar, near, math.max(reach - near, 0))
			-- What it sweeps over dies.
			-- Its line in pieces from its start, each tested whole as the server does (points alone are 24 studs
			-- apart near the Lich, and a body between two walked through the beam).
			rayPoints[1] = from
			for step = 1, RAY_PIECES do
				rayPoints[step + 1] =
					core.RayPoint(from, rayWay, rayFar, near, math.max(reach - near, 0), step / RAY_PIECES)
			end
			for index, zombie in show.Zombies do
				if not Zombies.IsUp(zombie) or burned[zombie] then continue end
				for step = 1, RAY_PIECES do
					local point = closestOn(zombie.Feet, rayPoints[step], rayPoints[step + 1])
					if ((zombie.Feet - point) * FLAT).Magnitude > half + 1 then continue end
					burned[zombie] = true
					if not deal(show, zombie, data.Damage, point - UP * 6) then
						fx.doomFx.Line({ show.BodyId(index) }, guardSeconds)
					end
					break
				end
			end
		end

		-- The guards, each once up: float to the nearest of the crowd (shunning the other's prey and the ray), brake onto
		-- it and strike it, a swing left, a swing right, a slam, each from its own; told where they are as the server
		-- tells them.
		if not isEnded and age < endsAt then
			for index, guard in guards do
				if age < guard.GoesAt or age < guard.ReadyAt then continue end
				local other = guards[if index == 1 then 2 else 1]
				local best, bestOff = nil, math.huge
				for _, zombie in show.Zombies do
					if not Zombies.IsUp(zombie) then continue end
					-- The field's, never what has reached the Lich (beat.Keep studs round it): coming for those, the
					-- guards crowded the Lich and stood between it and the lens.
					if ((zombie.Feet - feet) * FLAT).Magnitude < (beat.Keep or 14) then continue end
					-- Its own side of the ray's line only (beat.OwnSide, a small case): one sent after the other's
					-- crowd slid along the wall behind the ray for seconds and never got a blow in.
					if beat.OwnSide and sideOf(zombie.Feet - feet) ~= guard.Side then continue end
					local off = ((zombie.Feet - guard.At) * FLAT).Magnitude
					local otherPrey = if other then other.Prey else nil
					if
						other
						and (
							(otherPrey and ((zombie.Feet - otherPrey.Feet) * FLAT).Magnitude < Game.SHUN)
							or ((zombie.Feet - other.At) * FLAT).Magnitude < Game.SHUN
						)
					then
						off += 40
					end
					if offRay(zombie.Feet, age) <= half then
						off += 40
					end
					if off < bestOff then
						best, bestOff = zombie, off
					end
				end
				guard.Prey = best
				if not best then continue end
				local flatOff = ((best.Feet - guard.At) * FLAT).Magnitude
				local toward = flat(best.Feet - guard.At)
				if flatOff > Game.STRIKE_NEAR * guardSize then
					local wanted = math.min(
						Game.HUNT_SPEED * guardSize,
						math.sqrt(2 * Game.HUNT_BRAKE * math.max(flatOff - 11.2 * guardSize, 0))
					)
					guard.Speed = math.min(wanted, guard.Speed + Game.HUNT_GATHER * dt)
					guard.Way = core.TurnFlat(guard.Way, toward, Game.HUNT_TURN * dt)
					guard.At += guard.Way * (guard.Speed * dt)
					if other then
						local away = (guard.At - other.At) * FLAT
						local apart = Game.GUARDS_APART * guardSize
						if away.Magnitude < apart and away.Magnitude > 1e-3 then
							guard.At += away.Unit * math.min(apart - away.Magnitude, 24 * dt)
						end
					end
					local rayOff, rayOut = offRay(guard.At, age)
					if rayOff < half + Game.RAY_CLEAR then
						guard.At += rayOut * math.min(half + Game.RAY_CLEAR - rayOff, 24 * dt)
					end
					local room = beat.Room
					if room then
						guard.At = Vector3.new(
							math.clamp(guard.At.X, math.min(room.A.X, room.B.X), math.max(room.A.X, room.B.X)),
							guard.At.Y,
							math.clamp(guard.At.Z, math.min(room.A.Z, room.B.Z), math.max(room.A.Z, room.B.Z))
						)
					end
					continue
				end
				guard.Speed = 0
				local blowId = guard.Turn % #blows + 1
				local blow = blows[blowId]
				if age + blow.Impact >= endsAt then continue end
				local wanted = best.Feet - toward * (blow.Ahead * guardSize)
				local off = (wanted - guard.At) * FLAT
				if off.Magnitude > 6 then off = off.Unit * 6 end
				guard.At += off
				guard.Way = toward
				guard.Turn += 1
				guard.ReadyAt = age + blow.Chain + tune.REST
				fx.doomsdayFx.Strike(id, index, blowId, guard.At, toward)
			end
		end
		if age - movedAt >= Game.MOVE_EVERY and not isEnded then
			movedAt = age
			for index, guard in guards do
				ats[index], ways[index] = guard.At, guard.Way
			end
			fx.doomsdayFx.Move(id, ats, ways)
		end
		if not isEnded and age >= endsAt then
			isEnded = true
			fx.doomsdayFx.End(id, true)
		end
		-- Its time over, the guards die one after another (the server's DoomsdayGuardDied): each once the blow in hand
		-- is done, END_STAGGER after the one before it.
		if isEnded then
			local dueAt = endsAt
			for index, guard in guards do
				dueAt = math.max(dueAt, guard.ReadyAt - tune.REST)
				if not guard.DiedAt and age >= dueAt then
					guard.DiedAt = age
					fx.doomsdayFx.Died(id, index, guard.At, guard.Way)
				end
				dueAt = (guard.DiedAt or dueAt) + tune.END_STAGGER
			end
		end

		if isBodyDone then return false end

		-- The body. The call: the staff raised high and the free hand to the sky, the chest back and the head up at
		-- the storm. The charge: both levelled at the ball, leant in, trembling more at each step. The shot: thrown on
		-- by it, turning with the ray as it is swept; then home.
		local call = smooth(age / 0.35)
		local level = smooth((age - 1.1) / 0.6)
		local shot = if firedAt then smooth((age - firedAt) / 0.08) else 0
		local home = if firedAt then smooth((age - firedAt - tune.RAY_SECONDS) / 0.6) else 0
		-- The charge's shiver: two slow waves growing with it (one fast wave read as a jitter).
		local tremble = if firedAt
			then 0
			else level * (0.6 * math.sin(t * 19) + 0.4 * math.sin(t * 27 + 1)) * 0.004 * (1 + age)
		-- The burn: never held still while the ray pours out (the user's, 2026-12-09: a caster standing while its
		-- summons work reads as idle). The body strains against it, surging back with each pulse and shivering, swaying,
		-- the head following the ray's far part as it bends after the near one, the free hand braced and working.
		local burnFor = if firedAt then age - firedAt else 0
		local burn = if firedAt
			then smooth(burnFor / 0.3) * (1 - smooth((burnFor - tune.RAY_SECONDS + 0.3) / 0.6))
			else 0
		local surge = burn * (0.5 - 0.5 * math.cos(burnFor * 2 * math.pi / 0.9))
		local strain = burn * (0.6 * math.sin(t * 21) + 0.4 * math.sin(t * 29 + 1)) * 0.01
		local bend = math.atan2(rayWay.X * rayFar.Z - rayWay.Z * rayFar.X, rayWay:Dot(rayFar))
		local rayFace = if firedAt then rayWay else way
		pose.Way = lerpWay(show.Way, rayFace, math.min(age / 0.2, 1))
		if firedAt and home < 1 then show.Way = rayWay end
		local raised = call * (1 - level)
		local lean = level * (1 - shot) + shot * (1 - home)
		pose.Chest += 0.26 * raised - 0.12 * level * (1 - shot) - 0.34 * shot * (1 - home) + tremble + 0.07 * surge + strain
		pose.HeadPitch += 0.3 * raised - 0.1 * shot * (1 - home) - 0.05 * surge
		pose.HeadTurn += -0.6 * bend * burn
		pose.Roll += 0.04 * math.sin(burnFor * 1.9) * burn
		pose.Drop = 0.3 * shot * (1 - home) + 0.08 * surge
		pose.Lean += 0.06 * lean
		pose.Hand = HAND.Back:Lerp(HAND.Sky, raised):Lerp(HAND.Ahead, lean)
			+ Vector3.new(0.22 * math.sin(burnFor * 2.6), 0.2 * surge, 0.12 * surge) * burn
		if home < 1 then
			-- The staff: up over the head, then levelled at the ball, its skull at it, held through the shot.
			local aimed = staffFrame(
				Vector3.new(1.3, 0.35, -1.55) + Vector3.new(0, tremble * 3 + strain * 2, 0),
				Vector3.new(-0.12, 0.55, -1),
				Vector3.new(-0.1, 1, 0.3)
			)
			local frame = staffUp:Lerp(aimed, level)
			local rest = hero.staffMotion.Held(hero.Motion)
			frame = rest:Lerp(frame, call * (1 - home))
			pose.Hold = { Held = frame, Right = frame.Position }
			pose.Jaw = 0.35 * raised + 0.85 * lean
		end
		return true
	end
end

-- ============================== The ending ==============================

-- The ending, from beat.At to the end: turned to the lens (beat.Face), the staff twirled once in front of the body
-- and driven down by its right side, its foot biting the floor (the Lich's blow, small, and the jaw snapping), then
-- held there planted while the Lich hovers over the floor on the glide, both arms open (the free hand out and down at
-- the floor as the staff's arm is), breathing in the chest with the head kept level, and every beat.Laugh seconds a
-- laugh in the shoulders, the staff's jaw chattering. The head is no metronome: a nod each laugh and each breath read
-- as a robot's (the user's, 2026-12-09). Its slow waves come round in the film's closing loop (6 s).
function LichMoves.Reign(show, beat)
	local hero = show.Hero
	local twirlAt, plantAt = beat.Twirl or 0.5, beat.Plant or 1.45
	local isPlanted = false
	local foot = hero.Foot
	-- Planted by its right foot, a little ahead, leaning out a touch (ground space: feet at the origin, -Z ahead).
	local PLANTED = Vector3.new(2.25, 0, -1.05)
	local PLANTED_HEAD = Vector3.new(0.1, 1, -0.06).Unit
	local PLANTED_FACE = Vector3.new(-0.2, 0.05, 1)
	local planted = staffFrame(PLANTED + PLANTED_HEAD * foot, PLANTED_HEAD, PLANTED_FACE)
	-- The twirl's keys: before the chest (spun about the palm), then lifted for the drive down.
	local front = staffFrame(Vector3.new(0.9, 0.25, -1.45), Vector3.new(0, 1, -0.15), Vector3.new(0, 0, 1))
	local lifted = staffFrame(Vector3.new(1.35, 0.75, -1.0), Vector3.new(0.05, 1, -0.1), Vector3.new(-0.1, 0, 1))
	local lens = nil
	return function(t: number, _, pose)
		if t < beat.At then return false end
		local since = t - beat.At
		lens = lens or flat(beat.Face or show.Way)
		pose.At = show.Feet
		pose.Way = lerpWay(show.Way, lens, since / 0.5)
		if since >= 0.5 then show.Way = lens end
		local rest = hero.staffMotion.Held(hero.Motion)
		local held
		if since < plantAt then
			-- The twirl: brought before the chest and spun once about the palm in the body's plane, then up and down.
			local spinShare = smooth((since - twirlAt) / 0.55)
			local spun = CFrame.new(front.Position) * CFrame.Angles(0, 0, -spinShare * 2 * math.pi) * front.Rotation
			local intoFront = smooth((since - twirlAt + 0.25) / 0.25)
			local lift = smooth((since - twirlAt - 0.55) / 0.35)
			held = rest:Lerp(spun, intoFront):Lerp(lifted, lift)
			-- Driven down onto the floor over the last fifth of a second, gathering speed into the bite.
			local down = math.clamp((since - plantAt + 0.2) / 0.2, 0, 1) ^ 2
			if down > 0 then
				local torsoOnGround = hero.TorsoOnGround
				held = held:Lerp(torsoOnGround:Inverse() * planted, down)
			end
			pose.Hold = { Held = held, Right = held.Position }
			-- The free arm flung out and down with the drive, a little up on its way, open by the bite (it slid there
			-- after the plant, the user's, 2026-12-09).
			local fling = smooth((since - plantAt + 0.5) / 0.4)
			pose.Hand = HAND.Back:Lerp(HAND.Chest, spinShare * (1 - lift)):Lerp(HAND.Open, fling)
				+ Vector3.new(-0.35, 0.45, 0) * math.sin(math.pi * fling)
			pose.HeadPitch += -0.08 * intoFront + 0.15 * lift
			pose.Chest += 0.06 * lift - 0.1 * down
			pose.Jaw = 0.3 * spinShare * (1 - lift) + lift * (1 - down)
			return true
		end
		if not isPlanted then
			isPlanted = true
			local ground = CFrame.lookAt(show.Feet, show.Feet + show.Way)
			local at = ground * (PLANTED * show.Size)
			show.Fx.lichFx.Blow(at * FLAT + UP * show.FloorY, 3.5 * show.Size, nil, 8)
			show.Fx.doomFx.GlideCue(hero.Model, "Land", 0.6)
			-- The Lich's own floor slam (the Grasp's palm), under its giant's level for a staff, the point going in on it.
			show.Cue("Ability", "GraspSlam", at, Game.PLANT_SLAM)
			show.Cue("Ability", "LanceStick", at)
			show.Shake(0.5)
			show.Stop(0.05)
			show.HeroModule.Kick(hero, 0.7)
			-- Nothing is left standing for the ending.
			for _, zombie in show.Zombies do
				if not Zombies.IsUp(zombie) then continue end
				local away = flat(zombie.Feet - at)
				Zombies.Kill(zombie, at, away * 16 + UP * 24)
			end
		end
		-- Planted: the fist on it where its palm stands, the body hovering over it, a laugh now and then.
		local after = since - plantAt
		local laughEvery = beat.Laugh or 3
		local laughAt = after % laughEvery
		local laugh = smooth((laughAt - 0.6) / 0.35) * (1 - smooth((laughAt - 1.4) / 0.6))
		local chatter = laugh * (0.5 + 0.5 * math.sin(after * 38))
		-- One breath every 3 s and a look about every 6, in from the plant so nothing steps.
		local settle = smooth(after / 0.8)
		local breath = math.sin(after * 2 * math.pi / 3) * settle
		local look = math.sin(after * 2 * math.pi / 6) * settle
		pose.Hold = {
			Held = planted,
			HeldOnGround = true,
			Right = planted.Position,
			RightOnGround = true,
		}
		pose.Jaw = chatter
		pose.Hand = HAND.Open + Vector3.new(0.05 * breath, -0.06 * breath - 0.08 * laugh, 0.04 * look)
		-- The head held against most of what the chest does, so it stays near level in the world.
		pose.Chest += 0.02 + 0.02 * breath + 0.045 * laugh
		pose.HeadPitch += 0.01 * laugh - 0.016 * breath
		pose.HeadTurn += 0.06 * look - 0.12
		pose.Roll += -0.03
		return true
	end
end

-- ============================== The effects' frame ==============================

-- The Lich's effects stepped a frame (a show that steps its own: the card, the film), on the show's clock.
function LichMoves.StepFx(show, dt: number, scale: number)
	local fx = show.Fx
	local lich = lichOf(show)
	fx.corpseLanceFx.Step(dt, scale, lich.ChestOf)
	fx.graspFx.Step(dt, scale)
	fx.doomRayFx.Step(dt, lich.StandOf)
	fx.doomsdayFx.Step(dt, scale, lich.FeetOf)
	fx.doomFx.Step(dt, scale)
	fx.bonePileFx.Step(dt)
	fx.skullFx.Step(dt, scale)
end

-- Whatever of the show's the Lich's effects still draw let go (a show cut short): its hand, guards, ray and mark, the
-- staff's skulls, its piles, and the aura on its hero.
function LichMoves.Clear(show)
	local fx = show.Fx
	local lich = show.Lich
	if fx.skullFx then fx.skullFx.Drop(show.Hero.Model) end
	if fx.doomFx then fx.doomFx.Aura(show.Hero.Model, false) end
	if not lich then return end
	fx.graspFx.Drop(lich.Id)
	fx.doomsdayFx.Drop(lich.Id)
	fx.doomRayFx.Drop(lich.Id)
	fx.doomFx.Mark(lich.Id, 0)
	for pile = 1, lich.NextPile do
		fx.bonePileFx.Drop(show.PileId(pile))
	end
end

return LichMoves
