-- The crowd fight the headless balance tools share (guns.luau, run.luau): one player standing still, shooting the
-- nearest body of a round's own mix as it walks in from the spawn ring. Shots are resolved as WeaponService resolves
-- them (GunsCore's pellets against the bodies' aim shapes, the pierce, the splash), aimed at the chest of the nearest
-- body, as the aim assist does, and lined up through the bodies behind it as the game lines them up (GunsCore.LineUp);
-- a shot that bursts goes where its burst does most, as the game sends it (AreaAimCore, Crowd.AreaAim).
-- A shove is only a step back here: the second a shoved body then takes to get back up to speed (enemiesUpdate) is not
-- modelled, so a shoving gun holds a crowd off better than this shows.
-- A spell (TGun.Spell, the Eye Book's) is dealt on EyeBookCore's beats as WeaponService deals it: a small eye lands
-- after its flight, drags the bodies round its point in for its gather (Push: slowed by Mass, never a boss) and
-- bursts; every HOLE_EVERY-th shot is the hole, which drags its reach in (a body once pulled is spared it for the
-- respite) and bursts.
-- A shot that flies (TGun.ProjectileSpeed, the Rocket Launcher's) is dealt as WeaponService deals it: it stops in the
-- first body in its way (or at its range), and when it gets there the body it stopped in takes its damage if still in
-- the blast, the rest in it SPLASH_SHARE, and each survivor is shoved away from it.
-- The Spatula's swing (TGun.Spell "Smack") is dealt as WeaponService/Spells/Smack deals it on SpatulaCore's numbers:
-- the player swings at the nearest body once it is in the swing's reach (a melee waits for the crowd to walk in), every
-- body in the sector takes the blow and the survivors are shoved out along it, each body it kills is batted away low
-- and bowls over every body near its line (those it kills batted on in turn), and every FLIP_EVERY-th swing is the
-- flip, whose kills go up and land in a burst.
-- A bolt that jumps (TGun.Chain, the Lightning Staff's) goes on from the body it stopped in as WeaponService sends it:
-- the bodies GunsCore.ChainOrder picks when it is fired, each struck CHAIN_HOP_SECONDS after the last for the chain's
-- share of the shot, if it still stands. Its thunder strike (TGun.Strike) comes down every few shots where the shot
-- stopped, after its delay, on everything within its radius, and shoves the survivors out of it.
-- The Fireball (TGun.Spell "Fireball") is a shot that flies, dealt as a rocket is, leaving the palm FireballCore RELEASE
-- after the cast (WeaponService/Spells/Fireball).
-- The Hand Crossbow's bolt (TGun.Stick) is a shot that flies and sticks in the body it stops in, dealt as WeaponService's
-- stuck bolts are on CrossbowCore's numbers: the body takes the shot's Damage when it gets there, and Fuse seconds after
-- the first bolt went into it every bolt in it blows as one, where it stands or where it fell.
-- The Potion Flask (TGun.Spell "Flask") is dealt as WeaponService/Spells/Flask deals it on FlaskCore's numbers: thrown
-- at the nearest body, it breaks where that body stood after its release and flight, everything within SplashRadius
-- takes Damage, and its puddle lies there, every body standing in any puddle taking one tick each FlaskCore TICK.
-- The Boombox (TGun.Spell "Beat") is dealt as WeaponService/Spells/Beat deals it on BoomboxCore's numbers: the player
-- beats once a body is in the ring's reach, the ring runs out from the player's feet, each body its front reaches takes
-- the beat's blow and walks slowed for a moment; every DROP_EVERY-th beat is the drop, wider and harder, shoving the
-- survivors out of it.
-- The Drum Sticks (TGun.Spell "Drum") are dealt as WeaponService/Spells/Drum deals them on DrumCore's numbers, struck once a body is in
-- the widest wave's reach, the beat of rest after the skull kept. A pair that splits its aim (TGunPair.IsSplit) sends every second shot
-- at the second nearest body within SPLIT_REACH; one whose streams sweep (SweepDeg) turns each shot off the aim as the client does.
-- The Electric Guitar (TGun.Spell "Strum") is dealt as WeaponService/Spells/Strum deals it on GuitarCore's numbers:
-- the player strums at the nearest body once one is in the cone's reach, the wave runs out from the player's feet in a
-- cone down the aim, each body its front reaches takes the strum and is shoved back; every PYRO_EVERY-th strum also
-- rolls its arc of fire out over the same cone behind it, each body it reaches taking FIRE_SCALE of the strum and
-- thrown back.
-- The Whip (TGun.Spell "Crack") is dealt as WeaponService/Spells/Crack deals it on WhipCore's numbers: the player cracks
-- at the nearest body once one is in the lash's reach, its cracker reaching that body's distance (WhipCore.Reach), and
-- WhipCore CRACK_AFTER later the bodies at its sweet spot take the crack's Power there (the survivors shoved on along
-- it) and those its lash crossed LINE_SHARE of it, on a flat floor.
-- A plain melee weapon (TGun.Spell "Swing") is dealt as WeaponService/Spells/Swing deals it on MeleeCore's numbers, at the
-- nearest body, once one is in its reach.
-- The Double Axe (TGun.Spell "Chop") is dealt as WeaponService/Spells/Chop deals it on AxeCore's numbers: the player
-- swings at the nearest body once one is in a sweep's reach; a sweep lands on each body in its arc as the blade reaches
-- it and shoves the survivors away from the player, and every SLAM_EVERY-th swing is the slam, bursting ahead and running
-- its fissure on forward. Its holder stands at full health here, so its rage is never in it.
-- The Dice Cup (TGun.Spell "Dice") is dealt as WeaponService/Spells/Dice deals it on DiceCore's numbers: thrown at the
-- nearest body's feet on a flat floor, each die rolls through the bodies near its way (its ROLL_SHARE once a body) and
-- blows where it stops by its face; doubles fuse into the giant die's one crush. The survivors of a blow are shoved out.
-- The Harpoon Gun (TGun.Spell "Harpoon") is dealt as WeaponService/Spells/Harpoon deals it on HarpoonCore's numbers:
-- fired at the nearest body, at the floor AIM_PAST studs behind it (where the crosshair over a body meets the floor), each
-- body on its line takes Damage as the tip reaches it, the first Most that live ride the shaft (carried, walking no
-- more), and where it stops (the floor, or its Range) the slam lands on everything round it, harder and wider for each
-- body carried, the survivors shoved out of it.
-- The Slime Blaster (TGun.Spell "Blob") is SlimeBlasterCore's own rule run on the crowd: a blob a shot onto the body its aim
-- picks (one fed already first), a body full of them popping onto those round it, who pop in turn.
-- The Giant Hands (TGun.Spell "Hands") are dealt as WeaponService/Spells/Hands deals them on GiantHandsCore's plan, out of a
-- flat floor at the feet of the body the smart aim picked: each blow on its second on everything in it, the Clap's sweep in
-- and its ring. HANDS_ONLY=Slam, Grab or Clap makes every shot that one (what each kind is worth alone).
-- The Skull Staff (TGun.Spell "Skulls") is dealt as WeaponService/Spells/Skulls deals it on SkullStaffCore's numbers:
-- cast at the nearest body, its skulls' hunt is planned from the bodies where they stand (SkullStaffCore.Plan) and each
-- bite lands on its beat if its body still stands (a boss BOSS_SCALE of it); every HEAD_EVERY-th cast is the Death's
-- Head, flown down the line to the nearest body on a flat floor, chomping each body it closes on, its swarm planned
-- where it stops.
-- The Boulder (TGun.Spell "Boulder") is dealt as WeaponService/Spells/Boulder deals it on BoulderCore's numbers: thrown
-- at the nearest body's chest lined up, its throw's stage (a rock bigger each throw, starting again after the 8th)
-- goes through its first Plough bodies on the line, each taking the blow as it gets there and shoved off the line, and
-- bursts in the next, on the floor or at its Range, its stage's reach round it. Every press is timed when
-- Crowd.BoulderTimed is set (pressed at the window's middle and thrown SNAP_SECONDS later, its rock TIMED_* bigger),
-- the plain rhythm when not.
-- A trigger pull is a crit as WeaponService rolls it (GunsCore.Tune.CRIT_*: every pellet, a rocket or a lob's blast
-- doubled; a spell's bursts never), and a pellet that pulverizes a body spends no pierce on it and goes on at
-- OVERKILL_PIERCE_KEEP. Jackpots are Gold, run.luau's.
-- A worn set (worn.luau) plays in a wave through its hooks: a step a frame, each gun hit (its marks), each kill and
-- each blow that lands on the player.
--   local Crowd = require("./crowd")(H)
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

-- WeaponService's Tune.KNOCKBACK_MIN_SHARE and BLAST_SHOVE_EDGE, EnemiesService's OVERKILL_DAMAGE_RATIO and
-- CharacterService's Tune.HURT_WINDOW_SECONDS: keep them in step.
local KNOCKBACK_MIN_SHARE = 0.25
local BLAST_SHOVE_EDGE = 0.5
local OVERKILL_RATIO = 4
-- A Potion Flask's thrower (FlaskCore.PotionOf's seed), its run's seed added so each run throws its own bag.
local FLASK_SEED = 1000
local HURT_WINDOW = 0.35
-- The Harpoon Gun is aimed this far past the body nearest: the crosshair on a body meets the floor behind it.
local AIM_PAST = 4
-- How far off a pair's left hand finds a body of its own (the aim assist's, on a crowd ahead).
local SPLIT_REACH = 45
-- An R6 body's root over its feet: the shot leaves EYE_HEIGHT above it.
local ROOT_HEIGHT = 3
-- RoundService's spawn ring.
local RING_MIN, RING_MAX = 60, 85
local ARC = math.rad(120)
local REACH = 3
-- How far apart (centre to centre) the crowd stands as it closes, fitted to the bodies a blast at the nearest catches in
-- the game's crowd (swarm.luau: 2.1, 6.8 and 13.8 within 4, 6 and 10 studs at 255, where 5 here gives 2.3, 5.2 and
-- 14.5). 2.6 before the crowd kept its gap (2026-12-14), when the game's crowd overlapped far past it (18.7 within 4).
local SPACING = 5
local DT = 0.05
local SECONDS = 60
-- A wave that is never cleared (a gun that cannot keep up) stops here.
local WAVE_SECONDS_MAX = 600

return function(H)
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
	local AreaAimCore = H.require("ReplicatedStorage/GlobalShared/Core/AreaAimCore")
	local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
	local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
	local EyeBookCore = H.require("ReplicatedStorage/GlobalShared/Core/EyeBookCore")
	local Eye = EyeBookCore.Tune
	local PULL_AT, _, HOLE_BURST_AT = EyeBookCore.HoleBeats()
	local SpatulaCore = H.require("ReplicatedStorage/GlobalShared/Core/SpatulaCore")
	local FlaskCore = H.require("ReplicatedStorage/GlobalShared/Core/FlaskCore")
	local FireballCore = H.require("ReplicatedStorage/GlobalShared/Core/FireballCore")
	local CrossbowCore = H.require("ReplicatedStorage/GlobalShared/Core/CrossbowCore")
	local DiceCore = H.require("ReplicatedStorage/GlobalShared/Core/DiceCore")
	local Dice = DiceCore.Tune
	local BoomboxCore = H.require("ReplicatedStorage/GlobalShared/Core/BoomboxCore")
	local Beat = BoomboxCore.Tune
	local DrumCore = H.require("ReplicatedStorage/GlobalShared/Core/DrumCore")
	local GuitarCore = H.require("ReplicatedStorage/GlobalShared/Core/GuitarCore")
	local Guitar = GuitarCore.Tune
	local WhipCore = H.require("ReplicatedStorage/GlobalShared/Core/WhipCore")
	local Whip = WhipCore.Tune
	local AxeCore = H.require("ReplicatedStorage/GlobalShared/Core/AxeCore")
	local MeleeCore = H.require("ReplicatedStorage/GlobalShared/Core/MeleeCore")
	local Specials = require("./specials")(H)
	local HarpoonCore = H.require("ReplicatedStorage/GlobalShared/Core/HarpoonCore")
	local HarpoonTune = HarpoonCore.Tune
	local SharkCore = H.require("ReplicatedStorage/GlobalShared/Core/SharkCore")
	local SharkTune = SharkCore.Tune
	local FrogCore = H.require("ReplicatedStorage/GlobalShared/Core/FrogCore")
	local FrogTune = FrogCore.Tune
	local BlasterCore = H.require("ReplicatedStorage/GlobalShared/Core/SlimeBlasterCore")
	local HandsCore = H.require("ReplicatedStorage/GlobalShared/Core/GiantHandsCore")
	local HandsTune = HandsCore.Tune
	local SkullStaffCore = H.require("ReplicatedStorage/GlobalShared/Core/SkullStaffCore")
	local Skull = SkullStaffCore.Tune
	local BoulderCore = H.require("ReplicatedStorage/GlobalShared/Core/BoulderCore")
	local DebuffsCore = H.require("ReplicatedStorage/GlobalShared/Core/DebuffsCore")
	local Axe = AxeCore.Tune
	local Spatula = SpatulaCore.Tune

	local LAG_PAD = GunsCore.Tune.LAG_PAD
	local EYE = Vector3.new(0, ROOT_HEIGHT + GunsCore.Tune.EYE_HEIGHT, 0)
	local bodies = GunsCore.NewBodies()
	local directions = {}

	local Crowd = {}

	-- Whether every Boulder press is timed (its window's middle, the rock bigger), or none is (the plain rhythm).
	Crowd.BoulderTimed = true

	-- The damage a pellet of `gun` does on a trigger pull that is a crit or not.
	function Crowd.PelletDamage(gun, isCrit)
		return gun.Damage / gun.Pellets * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
	end

	-- The arena as a flat floor at height 0 and nothing else (DiceCore.TCast).
	function Crowd.FlatCast(origin, direction)
		if direction.Y >= 0 then return nil end
		local share = -origin.Y / direction.Y
		if share < 0 or share > 1 then return nil end
		return {
			Position = origin + direction * share,
			Normal = Vector3.new(0, 1, 0),
			Distance = direction.Magnitude * share,
		}
	end

	-- Whether a trigger pull is a crit, rolled as WeaponService rolls it.
	function Crowd.RollCrit(random)
		return random:NextNumber() < GunsCore.Tune.CRIT_CHANCE
	end

	-- What crits add to a gun's damage on average (an eye's bursts are never one; a swing is, as a trigger pull).
	function Crowd.CritFactor(gun)
		if gun.Spell == "Eye" then return 1 end
		return 1 + GunsCore.Tune.CRIT_CHANCE * (GunsCore.Tune.CRIT_MULTIPLIER - 1)
	end

	-- One shot at `aim` against `crowd` (bodies with x, z, hp): the damage each body takes, as WeaponService.shoot adds
	-- it up. Returns the map body -> damage, the shot's direction and the body the last pellet stopped in.
	function Crowd.Resolve(gun, crowd, aim, seed, isCrit)
		bodies.Count = 0
		for _, body in crowd do
			GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
		end

		local direction = (aim - EYE).Unit
		local pellets = math.min(gun.Pellets, GunsCore.Tune.MAX_PELLETS)
		local pelletDamage = Crowd.PelletDamage(gun, isCrit)
		local pad = gun.HitRadius + LAG_PAD
		local pierce = gun.Pierce or 0
		local pierceKeep = gun.PierceKeep or 1
		local damage = {}
		local lastStop = nil
		GunsCore.PelletDirections(direction, seed, gun.SpreadDeg, pellets, directions, gun.FanDeg)
		for pellet = 1, pellets do
			local unit = directions[pellet]
			local index, distance = GunsCore.CastBodies(bodies, EYE, unit, gun.Range, pad, -1)
			local piercesLeft = pierce
			local stoppedIn = nil
			local dealt = pelletDamage
			while index > 0 do
				local body = crowd[index]
				local total = (damage[body] or 0) + dealt
				damage[body] = total
				-- A body it pulverizes costs it no pierce, and it goes on weaker.
				if total >= body.max * OVERKILL_RATIO then
					dealt *= GunsCore.Tune.OVERKILL_PIERCE_KEEP
				elseif piercesLeft == 0 then
					stoppedIn = body
					break
				else
					piercesLeft -= 1
					dealt *= pierceKeep
				end
				index, distance = GunsCore.CastBodies(bodies, EYE, unit, gun.Range, pad, distance)
			end
			lastStop = stoppedIn

			-- A blast where the bullet stopped in a body, as WeaponService's addSplash (a miss lands on the arena, which
			-- is not here).
			if gun.SplashRadius and stoppedIn then
				local at = EYE + unit * distance
				local splash = pelletDamage * GunsCore.Tune.SPLASH_SHARE
				for _, body in crowd do
					if body == stoppedIn then continue end
					local dx, dz = body.x - at.X, body.z - at.Z
					if dx * dx + dz * dz <= gun.SplashRadius * gun.SplashRadius then
						damage[body] = (damage[body] or 0) + splash
					end
				end
			end
		end

		return damage, direction, lastStop
	end

	-- Where a shot at the chest of `target` in `crowd` goes, lined up as WeaponController lines it up (no floor or wall
	-- here). The crowd's own bodies are each one's owner.
	local shot = {
		Bodies = bodies,
		Owners = {},
		Origin = EYE,
		CastWall = function(_, vector)
			return vector.Magnitude
		end,
	}
	function Crowd.LineUp(gun, crowd, target)
		bodies.Count = 0
		for index, body in crowd do
			GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
			if body == target then shot.Body = index end
		end

		shot.Owners = crowd
		shot.Target = Vector3.new(target.x, target.aim.x, target.z)
		shot.Pierce = gun.Pierce or 0
		shot.Range = gun.Range
		shot.Pad = gun.HitRadius + LAG_PAD
		return GunsCore.LineUp(shot)
	end

	-- What a lob meets on its way here (GunsCore.TLobCast): the crowd's bodies, then the flat floor.
	local lobPad = 0
	local function lobCast(from, offset)
		local length = offset.Magnitude
		if length < 1e-6 then return nil, nil, 0 end
		local floor = Crowd.FlatCast(from, offset)
		local reach = if floor then floor.Distance else length
		local index, distance = GunsCore.CastBodies(bodies, from, offset / length, reach, lobPad, -1)
		if index > 0 then return distance, nil, index end
		if floor then return reach, floor, 0 end
		return nil, nil, 0
	end

	-- The count shot number `shots` of the Giant Hands plays: its own, or one of the only kind asked for (HANDS_ONLY).
	Crowd.HandsOnly = process.env.HANDS_ONLY
	function Crowd.HandsCount(gun, shots)
		local only = Crowd.HandsOnly
		if not only then return shots end
		local every = HandsCore.ClapEvery(gun)
		-- By turns one side and the other.
		local cycle = every * (shots % 2)
		return cycle + (if only == "Clap" then every elseif only == "Slam" then 1 else 2)
	end

	-- Whether a shot of `gun` goes where its burst does most (WeaponController's `bursts`).
	function Crowd.Bursts(gun)
		return gun.SplashRadius ~= nil and gun.Spell ~= "Beat" and gun.Spell ~= "Eye" and gun.Spell ~= "Blob"
	end

	local area = {
		Bodies = bodies,
		Origin = EYE,
		CastArena = function(from, offset)
			local floor = Crowd.FlatCast(from, offset)
			return floor, if floor then floor.Distance else offset.Magnitude
		end,
		CastWall = function(_, vector)
			return vector.Magnitude
		end,
	}
	-- The body of `crowd` the smart aim sends a bursting shot at with the crosshair on `target` (AreaAimCore, asked as
	-- WeaponController asks it), and the point it is sent to.
	function Crowd.AreaAim(gun, crowd, target)
		bodies.Count = 0
		for index, body in crowd do
			GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
			if body == target then area.Aimed = index end
		end
		lobPad = gun.HitRadius + LAG_PAD
		area.LobPad = lobPad
		area.Range = gun.Range
		area.Aim = Crowd.ChestOf(target)
		area.Radius = gun.SplashRadius
		area.IsStraight = gun.Lob == nil and gun.Spell ~= "Shark" and gun.Spell ~= "Frog" and gun.Spell ~= "Hands"
		area.Lob = if gun.Lob then gun else nil
		local index = AreaAimCore.Best(area)
		if index == 0 then return target, Crowd.ChestOf(target) end
		return crowd[index], AreaAimCore.Point(bodies, index)
	end

	-- Where `gun`'s lob at `point` ends over `crowd`: (the spot, its seconds in the air, the body it blows in).
	function Crowd.LobTo(gun, crowd, point)
		bodies.Count = 0
		for _, body in crowd do
			GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
		end
		lobPad = gun.HitRadius + LAG_PAD
		local path = GunsCore.Lob(gun, EYE, point, lobCast)
		return path.At, path.Seconds, if path.Body > 0 then crowd[path.Body] else nil
	end

	function Crowd.NewBody(enemyData, healthScale, speedScale, x, z)
		-- A player standing still shoots a guard's front (TEnemy.FrontGuard): it takes that share of each blow.
		local health = enemyData.BaseMaxHealth * healthScale / (enemyData.FrontGuard or 1)
		return {
			x = x,
			z = z,
			hp = health,
			max = health,
			speed = enemyData.BaseMovementSpeed * speedScale,
			mass = enemyData.Mass,
			aim = EnemiesCore.AimShape(enemyData),
			data = enemyData,
		}
	end

	function Crowd.ChestOf(body)
		return Vector3.new(body.x, body.aim.x, body.z)
	end

	-- `gun` against `round`'s mix for one player standing still: `count` bodies poured in at the game's rate and
	-- fought to the last (a wave), or with no `count`, `alive` bodies kept up for a minute, each replaced at the ring
	-- as it dies. Returns kills a second, overkills a second, the seconds it ran, the share of the bodies killed that
	-- got to the player first, and the health their blows would take from a player who never steps away (every body
	-- in reach striking as often as its attack allows, the hardest blow of each hurt window).
	local function fight(gun, round, seed, alive, count, worn, started)
		-- The spells' own reaches as this gun has them (TGun.AreaScale, PassivesCore.Area), as WeaponService deals them.
		local gatherRadius, eyeBurst = EyeBookCore.EyeRadii(gun)
		local pullRadius, holeBurst = EyeBookCore.HoleRadii(gun)
		local bowlRadius = SpatulaCore.Bowl(gun)
		-- A set changes the gun's damage as it plays (a damage stack): its own copy.
		if worn then gun = table.clone(gun) end
		local random = H.Random.new(seed)
		-- Its own stream, so the crowd drawn is the same with crits or without.
		local critRandom = H.Random.new(seed * 7907 + 13)
		local healthScale, damageScale, speedScale = RoundCore.GetScales(round)
		local pool = {}
		local weight = RoundCore.GetPool(round, "Baseplate", DataCore.Enemies.All, pool)
		local function spawn(minRadius)
			local enemyData = RoundCore.Draw(pool, weight, random:NextNumber())
			local radius = random:NextNumber(minRadius, RING_MAX)
			local angle = random:NextNumber(-ARC / 2, ARC / 2)
			return Crowd.NewBody(
				enemyData,
				healthScale,
				speedScale,
				math.sin(angle) * radius,
				-math.cos(angle) * radius
			)
		end

		local crowd = if started then started.Bodies else {}
		local toSpawn, spawnBank = 0, 0
		if count then
			toSpawn = count
		else
			for index = 1, alive do
				crowd[index] = spawn(12)
			end
		end

		local kills, overkills, shots, nextShotAt = 0, 0, 0, 0
		local reached, hurt, windowUntil, windowBlow = 0, 0, 0, 0
		-- A spell's shots in the air or gathering: { Kind, X, Z, LandAt, EndAt }.
		local spells = {}
		-- The Hand Crossbow's stacks by the body their bolts are in (each also in spells, as Kind "Stack").
		local stacks = {}
		-- The Potion Flask's puddles lying ({ X, Z, EndAt, Radius, Damage, Marks, Blow, Ticks }), all dealing on one beat.
		local puddles = {}
		local nextTickAt = 0
		local stepNow = 0
		local trick = nil
		-- The gun's own burn (TGun.Marks), laid as DebuffsService lays it: lit on each body its shots hit before the
		-- blow (Prime), the blow's Strength a second, the hotter fire and the longer time kept, dealt every DebuffsCore
		-- TICK. A fire that travels is the same fire with the time it has left: each tick it catches the bodies within
		-- the mark's Catch of a burning one (gathered first: one body a tick, as the server's), and a body that dies
		-- burning passes it to the nearest body within its Spread that is not burning.
		-- Each fire keeps its own reach (a body's burnCatch, burnSpread), as DebuffsService's state does, since a Potion
		-- Flask's marks change throw to throw.
		local burning = {}
		local nextBurnAt = 0
		-- The gun's own chill (TGun.Marks), laid as DebuffsService lays it: each hit on a body that lives builds it by the
		-- mark's Strength (none on a boss, none in its respite), walking it slower the more; built through, the body is
		-- brittle (every blow on it times BRITTLE_SCALE) for BRITTLE_SECONDS, and one killed brittle shatters on the next
		-- step into the SHATTER_MOST nearest within SHATTER_RADIUS for SHATTER_SHARE of its max health (a shatter lays no
		-- marks, but what it kills brittle shatters in turn).
		local Chill = DebuffsCore.Tune
		local shatters = {}
		-- A poison's stacks (each its share of the body's max health a second, a boss's POISON_BOSS_SHARE of it), a
		-- shock's build (full, a strike from it on the next step into the SHOCK_MOST nearest within SHOCK_RADIUS for
		-- SHOCK_SHARE of the blows that built it) and a curse's stacks (each CURSE_PER_STACK more from every blow), as
		-- DebuffsService keeps them.
		local poisoned = {}
		local nextPoisonAt = 0
		local strikes = {}
		local function chill(body, chillMark)
			if body.data.IsBoss or stepNow < (body.respiteUntil or 0) then return end
			local seconds = DebuffsCore.Seconds(chillMark)
			body.chill = (if stepNow >= (body.chillUntil or 0) then 0 else body.chill) + chillMark.Strength
			body.chillUntil = stepNow + seconds
			if body.chill < 1 then
				body.slowUntil = stepNow + seconds
				body.slowShare = DebuffsCore.ChillSlow(body.chill)
				return
			end
			body.chill = 0
			body.chillUntil = 0
			body.brittleUntil = stepNow + Chill.BRITTLE_SECONDS
			body.respiteUntil = body.brittleUntil + Chill.CHILL_RESPITE
			body.slowUntil = body.brittleUntil
			body.slowShare = DebuffsCore.ChillSlow(1)
		end
		local function ignite(body, dps, untilAt, catch, spread)
			local isOut = (body.burnUntil or 0) <= stepNow
			if isOut or dps >= body.burnDps then body.burnDps = dps end
			body.burnCatch = math.max(if isOut then 0 else body.burnCatch or 0, catch or 0)
			body.burnSpread = math.max(if isOut then 0 else body.burnSpread or 0, spread or 0)
			if not body.isBurning then
				body.isBurning = true
				burning[#burning + 1] = body
			end
			body.burnUntil = math.max(body.burnUntil or 0, untilAt)
		end
		local function pass(from)
			local spread = from.burnSpread
			if not spread or spread <= 0 or (from.burnUntil or 0) <= stepNow then return end
			local nearest, best = nil, spread * spread
			for _, body in crowd do
				if body == from or body.hp <= 0 or (body.burnUntil or 0) > stepNow then continue end
				local dx, dz = body.x - from.x, body.z - from.z
				local distanceSq = dx * dx + dz * dz
				if distanceSq <= best then
					nearest, best = body, distanceSq
				end
			end
			if nearest then ignite(nearest, from.burnDps, from.burnUntil, from.burnCatch, from.burnSpread) end
		end

		-- Lays `mark` on a `body` still standing, hit for `blow` (a burn is lit before the blow: `land`).
		local function lay(body, mark, blow)
			local debuff = mark.Debuff
			local seconds = DebuffsCore.Seconds(mark)
			if debuff == "Burn" then
				ignite(body, blow * mark.Strength, stepNow + seconds, mark.Catch, mark.Spread)
			elseif debuff == "Chill" then
				chill(body, mark)
			elseif debuff == "Poison" then
				local isOut = stepNow >= (body.poisonUntil or 0)
				body.poisonStacks = math.min((if isOut then 0 else body.poisonStacks) + 1, Chill.POISON_MAX_STACKS)
				body.poisonShare = math.max(if isOut then 0 else body.poisonShare, mark.Strength)
				body.poisonUntil = stepNow + seconds
				if not body.isPoisoned then
					body.isPoisoned = true
					poisoned[#poisoned + 1] = body
				end
			elseif debuff == "Shock" then
				if stepNow >= (body.shockUntil or 0) then
					body.shock, body.shockStored = 0, 0
				end
				body.shock += mark.Strength
				body.shockStored += blow
				body.shockUntil = stepNow + seconds
				if body.shock >= 1 then
					strikes[#strikes + 1] =
						{ From = body, X = body.x, Z = body.z, Damage = body.shockStored * Chill.SHOCK_SHARE }
					body.shock, body.shockStored = 0, 0
				end
			elseif debuff == "Curse" then
				local isOut = stepNow >= (body.curseUntil or 0)
				local added = math.max(math.floor(mark.Strength + 0.5), 1)
				body.curse = math.min((if isOut then 0 else body.curse) + added, Chill.CURSE_MAX_STACKS)
				body.curseUntil = stepNow + seconds
			end
		end

		-- The damage a shot or a spell dealt, taken off the bodies: a kill counted (and replaced while holding a
		-- count), a survivor shoved by a shoving gun. `isTrick`: a worn set's own blow, which lays no gun marks. `marks`:
		-- what this blow lays instead of the gun's own (a Potion Flask's throw's).
		local function land(damage, direction, isTrick, marks)
			marks = if isTrick then nil else marks or gun.Marks
			-- What this blow hit, for a holding that answers a whole volley (relics.luau), told once it is dealt.
			local volley = if trick and trick.Volley and not isTrick then {} else nil
			for index = #crowd, 1, -1 do
				local body = crowd[index]
				local taken = damage[body]
				if not taken then continue end
				if trick and trick.Scale and not isTrick then
					taken *= trick.Scale(body)
				end
				if volley then volley[#volley + 1] = { Body = body, Taken = taken } end
				-- A class's Brittle and curse (classes.luau): every blow on the body, the gun's too.
				if body.takenScale then
					taken *= body.takenScale
				end
				local isBrittle = stepNow < (body.brittleUntil or 0)
				if isBrittle then
					taken *= Chill.BRITTLE_SCALE
				end
				if stepNow < (body.curseUntil or 0) then
					taken *= 1 + Chill.CURSE_PER_STACK * body.curse
				end
				if marks then
					for _, mark in marks do
						if mark.Debuff == "Burn" then lay(body, mark, taken) end
					end
				end
				body.hp -= taken
				if trick and not isTrick and body.hp > 0 then trick.Hit(body, stepNow) end
				if marks and body.hp > 0 then
					for _, mark in marks do
						if mark.Debuff ~= "Burn" then lay(body, mark, taken) end
					end
				end
				if body.hp <= 0 then
					if body.isBurning then pass(body) end
					if isBrittle then
						shatters[#shatters + 1] = { X = body.x, Z = body.z, Damage = body.max * Chill.SHATTER_SHARE }
					end
					kills += 1
					if trick then trick.Kill(body, stepNow) end
					if body.reached then
						reached += 1
					end
					if taken >= body.max * OVERKILL_RATIO then
						overkills += 1
					end
					if count then
						table.remove(crowd, index)
					else
						crowd[index] = spawn(RING_MIN)
					end
				elseif direction and gun.Knockback and taken >= gun.Damage * KNOCKBACK_MIN_SHARE then
					local push = gun.Knockback * math.min(taken / gun.Damage, 1) / body.mass
					body.x += direction.X * push
					body.z += direction.Z * push
				end
			end
			if volley and #volley > 0 then trick.Volley(volley, stepNow) end
		end

		-- Drags the bodies within `radius` of (x, z) in at `speedOf(distance)` for a step, as Push moves them.
		local function drag(spell, radius, speedOf, stop, now)
			for _, body in crowd do
				if body.data.IsBoss then continue end
				if spell.Kind == "Hole" and (body.sparedUntil or 0) > now and not spell.Pulled[body] then continue end
				local dx, dz = spell.X - body.x, spell.Z - body.z
				local distance = math.sqrt(dx * dx + dz * dz)
				if distance > radius or distance <= stop then continue end
				if spell.Kind == "Hole" and not spell.Pulled[body] then
					spell.Pulled[body] = true
					body.sparedUntil = spell.EndAt + Eye.PULL_RESPITE
				end
				local move = math.min(speedOf(distance) * DT / body.mass, distance - stop)
				body.x += dx / distance * move
				body.z += dz / distance * move
			end
		end

		local function eyeSpeed()
			return Eye.GATHER_SPEED
		end

		-- The Boombox's rings running out: { BeatAt, Radius, Damage, IsDrop, Struck }.
		local rings = {}

		-- The Electric Guitar's strums out: { StrumAt, Way, Damage, Struck, IsPyro, Burnt }.
		local waves = {}

		-- `damage`'s survivors shoved off (x, z) by `studs(distance)`; a boss is not shoved.
		local function shoveOff(damage, x, z, studs)
			for body in damage do
				if body.hp <= 0 or body.data.IsBoss then continue end
				local dx, dz = body.x - x, body.z - z
				local distance = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
				local push = studs(distance) / body.mass
				body.x += dx / distance * push
				body.z += dz / distance * push
			end
		end

		-- The Drum Sticks' waves out: { Beat, At, Way, Damage, Struck }.
		local drums = {}

		local function stepDrums(now)
			for index = #drums, 1, -1 do
				local wave = drums[index]
				local age = now - wave.At
				local front = DrumCore.HitFront(wave.Beat, age, gun)
				if front <= 0 then continue end
				local damage = {}
				for _, body in crowd do
					if wave.Struck[body] then continue end
					if not DrumCore.InWave(wave.Beat, body.x, body.z, body.aim.z, wave.Way.X, wave.Way.Z, front) then
						continue
					end
					wave.Struck[body] = true
					damage[body] = wave.Damage * (if body.data.IsBoss then DrumCore.Tune.BOSS_SCALE else 1)
				end
				if next(damage) then
					land(damage, nil)
					shoveOff(damage, 0, 0, function(distance)
						return DrumCore.Shove(wave.Beat, distance, gun)
					end)
				end
				if DrumCore.IsOut(wave.Beat, age) then table.remove(drums, index) end
			end
		end

		-- Each strum's front a step further out (the bodies in its cone it reaches take the strum, the survivors shoved
		-- back) and its pyro's arc of fire behind it.
		local function stepWaves(now)
			local knockback = gun.Knockback or 0
			local done = GuitarCore.Reach(gun) + Guitar.GRACE
			for index = #waves, 1, -1 do
				local wave = waves[index]
				local age = now - wave.StrumAt
				local front = GuitarCore.HitFront(age, gun)
				local damage = {}
				for _, body in crowd do
					if wave.Struck[body] then continue end
					if not GuitarCore.InCone(body.x, body.z, body.aim.z, wave.Way.X, wave.Way.Z, front) then
						continue
					end
					wave.Struck[body] = true
					damage[body] = wave.Damage * (if body.data.IsBoss then Guitar.BOSS_SCALE else 1)
				end
				if next(damage) then
					land(damage, nil)
					shoveOff(damage, 0, 0, function(distance)
						return GuitarCore.Shove(knockback, distance, gun)
					end)
				end
				local fire = if wave.IsPyro then GuitarCore.FireHitFront(age, gun) else 0
				local burnt = {}
				for _, body in crowd do
					if fire <= 0 or wave.Burnt[body] then continue end
					if not GuitarCore.InCone(body.x, body.z, body.aim.z, wave.Way.X, wave.Way.Z, fire) then continue end
					wave.Burnt[body] = true
					burnt[body] = wave.Damage * Guitar.FIRE_SCALE * (if body.data.IsBoss then Guitar.BOSS_SCALE else 1)
				end
				if next(burnt) then
					land(burnt, nil)
					shoveOff(burnt, 0, 0, function()
						return Guitar.FIRE_SHOVE
					end)
				end
				if front >= done and (not wave.IsPyro or fire >= done) then table.remove(waves, index) end
			end
		end

		-- The Whip's cracks on their way out: { CrackAt, Way, Reach, Damage }.
		local cracks = {}

		-- Each crack that breaks: its sweet spot's bodies take it and are shoved on along the lash, its lash's LINE_SHARE.
		local function stepCracks(now)
			local knockback = gun.Knockback or 0
			for index = #cracks, 1, -1 do
				local crack = cracks[index]
				if now < crack.CrackAt then continue end
				table.remove(cracks, index)
				local damage, tips = {}, {}
				for _, body in crowd do
					local place = WhipCore.Place(body.x, body.z, body.aim.z, crack.Way.X, crack.Way.Z, crack.Reach, gun)
					if place == "None" then continue end
					damage[body] = crack.Damage * WhipCore.Share(place, crack.Reach)
					if place == "Tip" then tips[body] = true end
				end
				land(damage, nil)
				for body in tips do
					if body.hp <= 0 or body.data.IsBoss then continue end
					body.x += crack.Way.X * knockback / body.mass
					body.z += crack.Way.Z * knockback / body.mass
				end
			end
		end

		-- The Harpoon Gun's harpoons out: { CastAt, Way, Stop, Bodies, Alongs, Next, First, Pile, Damage }.
		local harpoons = {}
		local harpoonHomeAt = 0

		-- Each harpoon's flight a step on: the bodies its tip has reached take the shot (the first Most that live ride
		-- the shaft, carried to their places on it), and at its stop the slam.
		local function stepHarpoons(now)
			local speed = HarpoonCore.Speed(gun)
			local most = HarpoonCore.Most(gun)
			for index = #harpoons, 1, -1 do
				local shot = harpoons[index]
				local tip = HarpoonCore.TipAt(now - shot.CastAt, shot.First, speed, shot.Stop)
				local damage = {}
				local reached = {}
				while shot.Next <= #shot.Bodies and shot.Alongs[shot.Next] <= tip do
					local body = shot.Bodies[shot.Next]
					shot.Next += 1
					if body.hp <= 0 then continue end
					damage[body] = shot.Damage
					reached[#reached + 1] = body
				end
				if next(damage) then land(damage, nil) end
				for _, body in reached do
					if #shot.Pile >= most then break end
					if body.hp <= 0 or body.data.IsBoss then continue end
					body.carried = true
					shot.Pile[#shot.Pile + 1] = body
				end
				-- Carried to its place on the shaft (a dead one let go).
				local kept = 0
				for _, body in shot.Pile do
					if body.hp <= 0 then continue end
					kept += 1
					shot.Pile[kept] = body
					local along = math.max(tip - HarpoonCore.SlotBack(kept), 0)
					local spot = EYE + shot.Way * along
					body.x, body.z = spot.X, spot.Z
				end
				for drop = kept + 1, #shot.Pile do
					shot.Pile[drop] = nil
				end
				if tip < shot.Stop then continue end

				table.remove(harpoons, index)
				local at = EYE + shot.Way * shot.Stop
				local radius, blow = HarpoonCore.Slam(gun, #shot.Pile)
				blow *= shot.Crit
				local reachOut = radius + HarpoonTune.GRACE
				local slammed = {}
				for _, body in shot.Pile do
					slammed[body] = blow
					body.carried = nil
				end
				for _, body in crowd do
					if slammed[body] then continue end
					local dx, dz = body.x - at.X, body.z - at.Z
					local edge = reachOut + body.aim.z
					if dx * dx + dz * dz <= edge * edge then slammed[body] = blow end
				end
				if next(slammed) then
					land(slammed, nil)
					shoveOff(slammed, at.X, at.Z, function(distance)
						return HarpoonCore.Shove(gun, distance, radius)
					end)
				end
			end
		end

		-- The Shark Launcher's sharks out: { CastAt, Run, Crit, Flown, Passed }.
		local sharks = {}

		-- Each shark a step on: it bites the bodies it flew through since the last step (each once, shoved off its line),
		-- and on its beat the landing's bite on everything round it, the survivors shoved out.
		local function stepSharks(now)
			for index = #sharks, 1, -1 do
				local shark = sharks[index]
				local run = shark.Run
				local age = now - shark.CastAt
				local flown = SharkCore.Flown(run, age, gun)
				if flown > shark.Flown then
					local from = SharkCore.At(run, shark.Flown)
					local to = SharkCore.At(run, flown)
					shark.Flown = flown
					local radius = SharkCore.PassRadius(gun, run.IsGiant, flown)
					local passDamage = SharkCore.PassDamage(gun, run.IsGiant, flown) * shark.Crit
					local shove = SharkCore.PassShove(gun, run.IsGiant)
					local damage = {}
					for _, body in crowd do
						if shark.Passed[body] then continue end
						local feet = Vector3.new(body.x, 0, body.z)
						if not SharkCore.Passes(from, to, radius, feet, body.aim.z, body.aim.y) then continue end
						shark.Passed[body] = true
						damage[body] = passDamage * (if body.data.IsBoss then SharkTune.BOSS_SCALE else 1)
					end
					if next(damage) then
						land(damage, nil)
						-- Shoved off the line, to the side it stands on.
						local side = Vector3.new(-run.Way.Z, 0, run.Way.X)
						for body in damage do
							if body.hp <= 0 or body.data.IsBoss then continue end
							local sign = if (body.x - to.X) * side.X + (body.z - to.Z) * side.Z >= 0 then 1 else -1
							body.x += side.X * sign * shove / body.mass
							body.z += side.Z * sign * shove / body.mass
						end
					end
				end
				if age < run.BiteAt then continue end

				table.remove(sharks, index)
				local radius, blow = SharkCore.Bite(gun, run.IsGiant, run.Length)
				blow *= shark.Crit
				local at = run.Bite
				local bitten = {}
				for _, body in crowd do
					if
						not SharkCore.Within(
							at,
							radius + SharkTune.GRACE,
							Vector3.new(body.x, at.Y, body.z),
							body.aim.z
						)
					then
						continue
					end
					bitten[body] = blow * (if body.data.IsBoss then SharkTune.BOSS_SCALE else 1)
				end
				if next(bitten) then
					land(bitten, nil)
					shoveOff(bitten, at.X, at.Z, function(distance)
						return SharkCore.Shove(gun, distance, radius)
					end)
				end
			end
		end

		-- The Frog Launcher's toads out: { Landings = { { Body, At, DueAt } }, Next, Squash, Splash, Radius, IsBull }.
		local frogs = {}

		-- Plans a toad from the eye at `target`'s feet over the living bodies, as WeaponService/Spells/Frog plans it.
		local function frogShot(target, shots, now, isCrit)
			local coming = {}
			for _, frog in frogs do
				for index = frog.Next, #frog.Landings do
					local body = frog.Landings[index].Body
					if body then coming[body] = (coming[body] or 0) + frog.Squash end
				end
			end
			local prey, byId = {}, {}
			for _, body in crowd do
				if body.hp <= 0 then continue end
				local id = #prey + 1
				prey[id] = {
					Id = id,
					At = Vector3.new(body.x, 0, body.z),
					Height = body.aim.y,
					Radius = body.aim.z,
					IsBoss = body.data.IsBoss == true,
					Left = body.hp - (coming[body] or 0),
				}
				byId[id] = body
			end
			local crit = if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1
			local plan = { Start = EYE, Landings = {}, PlopAt = EYE, PlopBeat = 0, IsBull = false }
			FrogCore.Plan(prey, EYE, Vector3.new(target.x, 0, target.z), shots, gun, nil, plan, crit)
			local radius, squash, splash = FrogCore.Splash(gun, plan.IsBull)
			squash *= crit
			splash *= crit
			local landings = {}
			for index, landing in plan.Landings do
				landings[index] = { Body = byId[landing.Id], At = landing.At, DueAt = now + landing.Beat }
			end
			frogs[#frogs + 1] = {
				Landings = landings,
				Next = 1,
				Squash = squash,
				Splash = splash,
				Radius = radius,
				IsBull = plan.IsBull,
			}
		end

		-- Each toad's landings that are due: its body squashed where it stands now, every body round it splashed, the
		-- survivors shoved out.
		local function stepFrogs(now)
			for index = #frogs, 1, -1 do
				local frog = frogs[index]
				while frog.Next <= #frog.Landings and now >= frog.Landings[frog.Next].DueAt do
					local landing = frog.Landings[frog.Next]
					frog.Next += 1
					local target = landing.Body
					local isStanding = target ~= nil and target.hp > 0 and table.find(crowd, target) ~= nil
					local at = if isStanding then Vector3.new(target.x, 0, target.z) else landing.At
					local damage = {}
					for _, body in crowd do
						if body.hp <= 0 then continue end
						local scale = if body.data.IsBoss then FrogTune.BOSS_SCALE else 1
						if body == target then
							damage[body] = frog.Squash * scale
							continue
						end
						if FrogCore.Within(at, frog.Radius, Vector3.new(body.x, at.Y, body.z), body.aim.z) then
							damage[body] = frog.Splash * scale
						end
					end
					if next(damage) then
						land(damage, nil)
						shoveOff(damage, at.X, at.Z, function(distance)
							return FrogCore.Shove(gun, frog.IsBull, distance, frog.Radius)
						end)
					end
				end
				if frog.Next > #frog.Landings then table.remove(frogs, index) end
			end
		end

		-- The Slime Blaster's blobs: the rule's own (SlimeBlasterCore), dealt on this crowd.
		local blaster = if gun.Spell == "Blob"
			then BlasterCore.New({
				Feet = function(body)
					return if body.hp > 0 then Vector3.new(body.x, 0, body.z) else nil
				end,
				Radius = function(body)
					return body.aim.z
				end,
				IsBoss = function(body)
					return body.data.IsBoss == true
				end,
				Near = function(at, radius, into)
					table.clear(into)
					for _, body in crowd do
						local dx, dz = body.x - at.X, body.z - at.Z
						local far = radius + body.aim.z
						if body.hp > 0 and dx * dx + dz * dz <= far * far then table.insert(into, body) end
					end
				end,
				Deal = function(_, list, amount, link)
					local damage = {}
					for _, body in list do
						damage[body] = amount
					end
					land(damage, nil, link > 0)
				end,
				Shove = function(body, away, studs)
					if body.data.IsBoss then return end
					body.x += away.X * studs / body.mass
					body.z += away.Z * studs / body.mass
				end,
				OnFed = function() end,
				OnPopped = function() end,
				OnDried = function() end,
			})
			else nil
		-- A blob spat at `target`, or at the one its aim would rather feed.
		local function blobShot(target, now, isCrit)
			local coming = {}
			for _, blob in blaster.Blobs do
				if blob.Body then coming[blob.Body] = (coming[blob.Body] or 0) + 1 end
			end
			local targets = {}
			for index, body in crowd do
				targets[index] = {
					At = Vector3.new(body.x, 0, body.z),
					Radius = body.aim.z,
					IsBoss = body.data.IsBoss == true,
					Load = BlasterCore.LoadOf(blaster, body) + (coming[body] or 0),
				}
			end
			local picked = crowd[BlasterCore.Pick(targets, Vector3.new(target.x, 0, target.z)) or 0] or target
			local at = Vector3.new(picked.x, 0, picked.z)
			local crit = if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1
			local shot = { Caster = "Player", Gun = gun, IsCrit = isCrit, CritScale = crit }
			BlasterCore.Shoot(blaster, shot, picked, at, now + BlasterCore.LandsIn(gun, at.Magnitude))
		end

		-- The Giant Hands' plans out: { Plan, CastAt, Next, Crit, HasSwept, Met }.
		local giantHands = {}

		-- Each hand's blows that are due (those of one second are one: a body in two takes one), what they leave standing
		-- shoved, the Clap's sweep before its two meet and its ring after.
		local function stepGiantHands(now)
			for index = #giantHands, 1, -1 do
				local hand = giantHands[index]
				local plan = hand.Plan
				local age = now - hand.CastAt
				while hand.Next <= #plan.Blows do
					if plan.Kind == "Clap" and not hand.HasSwept and hand.Next > 2 and age >= HandsTune.SWEEP then
						hand.HasSwept = true
						for _, body in crowd do
							if body.hp <= 0 or body.data.IsBoss then continue end
							local way, studs = HandsCore.Swept(plan, body.x, 0, body.z, 0)
							if not way then continue end
							body.x += way.X * studs / body.mass
							body.z += way.Z * studs / body.mass
						end
					end
					local first = plan.Blows[hand.Next]
					if age < first.At - 1e-6 then break end
					local damage = {}
					while hand.Next <= #plan.Blows and plan.Blows[hand.Next].At == first.At do
						local blow = plan.Blows[hand.Next]
						hand.Next += 1
						for _, body in crowd do
							if
								body.hp <= 0 or not HandsCore.InBlow(blow, body.x, 0, body.z, body.aim.z, body.aim.y)
							then
								continue
							end
							if first.Beat == "Meet" then hand.Met[body] = true end
							damage[body] = gun.Damage
								* first.Share
								* hand.Crit
								* (if body.data.IsBoss then HandsTune.BOSS_SCALE else 1)
						end
					end
					if not next(damage) then continue end
					land(damage, nil)
					local knockback = (gun.Knockback or 0) * first.Shove
					local center = first.Center
					for body in damage do
						if body.hp <= 0 or body.data.IsBoss or knockback == 0 then continue end
						local dx, dz = body.x - center.X, body.z - center.Z
						local distance = math.sqrt(dx * dx + dz * dz)
						if distance <= 0.3 then continue end
						local studs = (if knockback < 0 then -math.min(-knockback, distance) else knockback) / body.mass
						body.x += dx / distance * studs
						body.z += dz / distance * studs
					end
				end
				if hand.Next <= #plan.Blows then continue end
				local ring = plan.Ring
				if not ring then
					table.remove(giantHands, index)
					continue
				end
				local front = HandsCore.RingFront(ring, age)
				local damage = {}
				for _, body in crowd do
					if hand.Met[body] or body.hp <= 0 then continue end
					if not HandsCore.InRing(ring, math.max(front, 0), body.x, 0, body.z, body.aim.z, body.aim.y) then
						continue
					end
					hand.Met[body] = true
					damage[body] = gun.Damage
						* ring.Share
						* hand.Crit
						* (if body.data.IsBoss then HandsTune.BOSS_SCALE else 1)
				end
				if next(damage) then
					land(damage, nil)
					shoveOff(damage, ring.Center.X, ring.Center.Z, function(distance)
						return HandsCore.RingShove(ring, gun, distance)
					end)
				end
				if front >= ring.Radius then table.remove(giantHands, index) end
			end
		end

		-- The Double Axe's swings on their way: { CastAt, Kind, Way, Damage, Struck }.
		local chops = {}

		-- Each swing's blows that are due: a sweep's on each body as the blade reaches it, the slam's as the burst and
		-- the crack reach it; the survivors shoved away from the player (a sweep) or the head's impact (the slam).
		local function stepChops(now)
			local reach = AxeCore.Reach(gun) + Axe.GRACE
			for index = #chops, 1, -1 do
				local chop = chops[index]
				local age = now - chop.CastAt
				local isSlam = chop.Kind == "Slam"
				local damage = {}
				for _, body in crowd do
					if chop.Struck[body] then continue end
					local at = nil
					if isSlam then
						at = AxeCore.SlamAt(body.x, body.z, body.aim.z, chop.Way.X, chop.Way.Z, gun)
					else
						local bearing = AxeCore.Bearing(body.x, body.z, body.aim.z, chop.Way.X, chop.Way.Z, reach)
						at = if bearing
							then AxeCore.SweepAt(chop.Kind, bearing, math.sqrt(body.x * body.x + body.z * body.z))
							else nil
					end
					if not at or at > age then continue end
					chop.Struck[body] = true
					damage[body] = chop.Damage
				end
				land(damage, nil)
				local fromX = if isSlam then chop.Way.X * Axe.SLAM_AHEAD else 0
				local fromZ = if isSlam then chop.Way.Z * Axe.SLAM_AHEAD else 0
				local shove = if isSlam then Axe.SLAM_SHOVE else gun.Knockback or 0
				for body in damage do
					if body.hp <= 0 or body.data.IsBoss then continue end
					local dx, dz = body.x - fromX, body.z - fromZ
					local distance = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
					body.x += dx / distance * shove / body.mass
					body.z += dz / distance * shove / body.mass
				end
				local ends = if isSlam then AxeCore.SlamEnd(gun) else AxeCore.SweepEnd(gun)
				if age >= ends then table.remove(chops, index) end
			end
		end

		-- The plain melee weapons' swings on their way: { CastAt, Kind, Way, Damage, Struck }.
		-- A special melee weapon in the hand: its own rule, dealt on this crowd (specials.luau).
		local special = if gun.Spell == "Special"
			then Specials.New(gun, {
				Bodies = function()
					return table.clone(crowd)
				end,
				Land = function(damage)
					land(damage, nil)
				end,
				CritScale = function()
					return if Crowd.RollCrit(critRandom) then GunsCore.Tune.CRIT_MULTIPLIER else 1
				end,
			})
			else nil
		local specialFaces = nil
		-- The plain melee weapons' swings on their way: { CastAt, Kind, Way, Damage, Struck }.
		local swings = {}

		-- Each swing's blows that are due, the survivors shoved from the holder (a circle's blow: from its near half).
		local function stepSwings(now)
			for index = #swings, 1, -1 do
				local swing = swings[index]
				local age = now - swing.CastAt
				local damage = {}
				for _, body in crowd do
					if swing.Struck[body] then continue end
					local at = MeleeCore.At(gun, swing.Kind, body.x, body.z, body.aim.z, swing.Way.X, swing.Way.Z)
					if not at or at > age then continue end
					swing.Struck[body] = true
					damage[body] = swing.Damage
				end
				land(damage, nil)
				local from = MeleeCore.ShoveFrom(gun, Vector3.zero, swing.Way)
				for body in damage do
					if body.hp <= 0 or body.data.IsBoss then continue end
					local dx, dz = body.x - from.X, body.z - from.Z
					local distance = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
					body.x += dx / distance * (gun.Knockback or 0) / body.mass
					body.z += dz / distance * (gun.Knockback or 0) / body.mass
				end
				if age >= MeleeCore.Ends(gun) then table.remove(swings, index) end
			end
		end

		-- The Skull Staff's bites to come ({ At, Body, Damage }) and its Death's Heads out ({ CastAt, Start, Way,
		-- Reach, Damage, Chomped }).
		local skullBites = {}
		local skullHeads = {}
		local skullPrey, skullBodies, skullHunts = {}, {}, {}

		-- Plans `skulls` from `from` round `aim` over the living bodies, their bites from `startAt`.
		local function skullHunt(from, aim, skulls, lead, startAt, damage)
			table.clear(skullPrey)
			table.clear(skullBodies)
			local coming = {}
			for _, bite in skullBites do
				coming[bite.Body] = (coming[bite.Body] or 0) + bite.Damage
			end
			for _, body in crowd do
				if body.hp <= 0 then continue end
				local index = #skullPrey + 1
				skullPrey[index] = {
					Id = index,
					At = Crowd.ChestOf(body),
					IsBoss = body.data.IsBoss == true,
					Left = body.hp - (coming[body] or 0),
				}
				skullBodies[index] = body
			end
			SkullStaffCore.Plan(skullPrey, from, aim, skulls, lead, damage, gun, skullHunts)
			for _, hunt in skullHunts do
				for bite, id in hunt.Ids do
					local body = skullBodies[id]
					skullBites[#skullBites + 1] = {
						At = startAt + hunt.Beats[bite],
						Body = body,
						Damage = damage * (if body.data.IsBoss then Skull.BOSS_SCALE else 1),
					}
				end
			end
		end

		-- Each Death's Head's step (its chomps; where it stops, its swarm), then the bites due, as one blow a body.
		local function stepSkulls(now)
			local damage = {}
			for index = #skullHeads, 1, -1 do
				local head = skullHeads[index]
				local at, along = SkullStaffCore.HeadAt(head.Start, head.Way, head.Reach, now - head.CastAt)
				if now - head.CastAt >= Skull.HEAD_RELEASE then
					for _, body in crowd do
						if head.Chomped[body] or body.hp <= 0 then continue end
						if not SkullStaffCore.InJaws(at, Vector3.new(body.x, 0, body.z), body.aim.z, gun) then
							continue
						end
						head.Chomped[body] = true
						local chomp = head.Damage
							* Skull.HEAD_SHARE
							* (if body.data.IsBoss then Skull.BOSS_SCALE else 1)
						damage[body] = (damage[body] or 0) + chomp
					end
				end
				if along >= head.Reach then
					table.remove(skullHeads, index)
					skullHunt(at, at, Skull.SWARM, Skull.FAN_SECONDS, now, head.Damage)
				end
			end
			for index = #skullBites, 1, -1 do
				local bite = skullBites[index]
				if now < bite.At then continue end
				table.remove(skullBites, index)
				if bite.Body.hp <= 0 then continue end
				damage[bite.Body] = (damage[bite.Body] or 0) + bite.Damage
			end
			if next(damage) then land(damage, nil) end
		end

		-- The Dice Cup's throws out: { Throw, At, Damage, Struck (a set a die), Blown }.
		local throws = {}

		-- A die's blow (or the giant's) of `share` within `radius` of `at`: dealt, then the survivors shoved out of it.
		local function diceBlow(thrown, at, radius, share)
			local damage = {}
			local way = thrown.Throw.Way
			for _, body in crowd do
				if DiceCore.InBlow(at, radius, way, Vector3.new(body.x, at.Y, body.z)) then
					damage[body] = thrown.Damage * share
				end
			end
			land(damage, nil)
			if not gun.Knockback then return end
			for _, body in crowd do
				if not damage[body] or body.data.IsBoss then continue end
				local dx, dz = body.x - at.X, body.z - at.Z
				local distance = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
				local near = 1 - math.min(distance / math.max(radius, 1), 1) * (1 - BLAST_SHOVE_EDGE)
				local push = gun.Knockback * math.sqrt(share) * near / body.mass
				body.x += dx / distance * push
				body.z += dz / distance * push
			end
		end

		-- Each throw's dice rolling through the crowd and blowing on their beats.
		local function stepThrows(now)
			for index = #throws, 1, -1 do
				local thrown = throws[index]
				local t = now - thrown.At
				local throw = thrown.Throw
				for dieIndex, die in throw.Dice do
					if t >= die.LandAt and t <= die.StopAt + DT then
						local at = DiceCore.Along(die, DiceCore.Rolled(die, t))
						local damage = {}
						local struck = thrown.Struck[dieIndex]
						for _, body in crowd do
							if struck[body] then continue end
							local dx, dz = body.x - at.X, body.z - at.Z
							if dx * dx + dz * dz > DiceCore.Contact(gun) ^ 2 then continue end
							struck[body] = true
							damage[body] = thrown.Damage * Dice.ROLL_SHARE
						end
						land(damage, nil)
					end
					if throw.IsFused[dieIndex] or thrown.Blown[dieIndex] or t < die.BlowAt then continue end
					thrown.Blown[dieIndex] = true
					local radius, share = DiceCore.Blow(die.Face, gun)
					diceBlow(thrown, die.Stop, radius, share)
				end
				if throw.IsDouble and not thrown.IsGiantDone and t >= throw.GiantAt then
					thrown.IsGiantDone = true
					local radius, share = DiceCore.Giant(throw.GiantFace, #throw.Fused, gun)
					diceBlow(thrown, throw.Giant, radius, share)
				end
				local isDone = thrown.IsGiantDone or not throw.IsDouble
				for dieIndex in throw.Dice do
					if not throw.IsFused[dieIndex] and not thrown.Blown[dieIndex] then isDone = false end
				end
				if isDone then table.remove(throws, index) end
			end
		end

		-- Each ring's front a step further out: the bodies it reaches take the beat, the survivors slowed (the drop's
		-- shoved out too). A boss is neither slowed nor shoved.
		local function stepRings(now)
			for index = #rings, 1, -1 do
				local ring = rings[index]
				local front = BoomboxCore.HitFront(now - ring.BeatAt, ring.Radius)
				local damage, reachedNow = {}, {}
				for _, body in crowd do
					if ring.Struck[body] then continue end
					if math.sqrt(body.x * body.x + body.z * body.z) - body.aim.z > front then continue end
					ring.Struck[body] = true
					damage[body] = ring.Damage * (if body.data.IsBoss then Beat.BOSS_SCALE else 1)
					reachedNow[#reachedNow + 1] = body
				end
				if #reachedNow > 0 then
					land(damage, nil)
					for _, body in reachedNow do
						if body.hp <= 0 or body.data.IsBoss then continue end
						body.slowUntil = now + if ring.IsDrop then Beat.DROP_SLOW_SECONDS else Beat.SLOW_SECONDS
						body.slowShare = if ring.IsDrop then Beat.DROP_SLOW_SHARE else Beat.SLOW_SHARE
						if not ring.IsDrop or not gun.Knockback then continue end
						local distance = math.max(math.sqrt(body.x * body.x + body.z * body.z), 0.1)
						local near = 1 - math.min(distance / math.max(ring.Radius, 1), 1) * (1 - Beat.SHOVE_EDGE)
						local push = gun.Knockback * near / body.mass
						body.x += body.x / distance * push
						body.z += body.z / distance * push
					end
				end
				if front >= ring.Radius + Beat.GRACE then table.remove(rings, index) end
			end
		end

		-- The Spatula's bodies in flight: { Flight, LeftAt, SweptTo, Generation, IsFlip, Struck, Damage }.
		local flights = {}

		-- `hit`'s bodies take `blow` (Smack's own: Damage, the swing's Figure, Shove, and the way the struck go, IsAway
		-- from From or bent off Way by a body flying at From, and what it bats, Generation and IsFlip); then each dead
		-- one (not a boss) is batted on while its chain may still bowl, and each living one shoved.
		local function smackDeal(hit, blow, now)
			if #hit == 0 then return end
			local taken, feet = {}, {}
			for _, body in hit do
				taken[body] = blow.Damage
				feet[body] = Vector3.new(body.x, 0, body.z)
			end
			land(taken, nil)
			for _, body in hit do
				local at = feet[body]
				local way = if blow.IsAway
					then SpatulaCore.Away(blow.From, at, blow.Way)
					else SpatulaCore.Deflect(blow.Way, blow.From, at)
				if body.hp <= 0 then
					if not body.data.IsBoss and blow.Generation <= Spatula.BOWL_GENERATIONS then
						flights[#flights + 1] = {
							Flight = SpatulaCore.Bat(at, way, blow.IsFlip),
							LeftAt = now,
							SweptTo = 0,
							Generation = blow.Generation,
							IsFlip = blow.IsFlip,
							Struck = {},
							Damage = blow.Figure,
						}
					end
				elseif blow.Shove > 0 and not body.data.IsBoss then
					body.x += way.X * blow.Shove / body.mass
					body.z += way.Z * blow.Shove / body.mass
				end
			end
		end

		-- What a flying body deals (a bowl or a landing): `share` of its swing, `isAway` from `from` or bent off its way.
		local function chainBlow(spell, share, isAway, from)
			return {
				Damage = spell.Damage * share,
				Figure = spell.Damage,
				Shove = Spatula.BOWL_SHOVE,
				IsAway = isAway,
				From = from,
				Way = spell.Flight.Way,
				Generation = spell.Generation + 1,
				IsFlip = false,
			}
		end

		-- Swing number `count` at `target` from the player's feet.
		local function smack(target, count, isCrit, now)
			local way = SpatulaCore.Away(Vector3.zero, Vector3.new(target.x, 0, target.z), Vector3.new(0, 0, -1))
			local isFlip = SpatulaCore.IsFlip(count)
			local reach, cosHalf, most = SpatulaCore.Sector(count, gun)
			local figure = gun.Damage * (if isFlip then Spatula.FLIP_SCALE else 1)
			local hit = {}
			for _, body in crowd do
				if SpatulaCore.InSector(body.x, body.z, body.aim.z, way.X, way.Z, reach, cosHalf) then
					hit[#hit + 1] = body
				end
			end
			-- The nearest `most` of them.
			table.sort(hit, function(a, b)
				return a.x * a.x + a.z * a.z < b.x * b.x + b.z * b.z
			end)
			for index = #hit, most + 1, -1 do
				hit[index] = nil
			end
			smackDeal(hit, {
				Damage = figure * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1),
				Figure = figure,
				Shove = if isFlip then Spatula.FLIP_SHOVE else gun.Knockback or 0,
				IsAway = true,
				From = Vector3.zero,
				Way = way,
				Generation = 1,
				IsFlip = isFlip,
			}, now)
		end

		-- Each flight's step: a low one bowls over the bodies near its line under it, a flip's bursts where it lands.
		local function stepFlights(now)
			for index = #flights, 1, -1 do
				local spell = flights[index]
				local flight = spell.Flight
				local t = math.min(now - spell.LeftAt, flight.Seconds)
				if spell.IsFlip then
					if t < flight.Seconds then continue end
					table.remove(flights, index)
					local at = SpatulaCore.At(flight, flight.Seconds)
					local hit = {}
					for _, body in crowd do
						local dx, dz = body.x - at.X, body.z - at.Z
						if dx * dx + dz * dz <= SpatulaCore.LandRadius(gun) ^ 2 then hit[#hit + 1] = body end
					end
					smackDeal(hit, chainBlow(spell, Spatula.LAND_SHARE, true, at), now)
					continue
				end

				local hit = {}
				local steps = math.max(1, math.ceil((t - spell.SweptTo) * flight.Speed / 1.5))
				for step = 1, steps do
					local at = spell.SweptTo + (t - spell.SweptTo) * step / steps
					if SpatulaCore.Height(flight, at) > Spatula.BOWL_HEIGHT then continue end
					local point = SpatulaCore.At(flight, at)
					for _, body in crowd do
						if spell.Struck[body] or body.hp <= 0 then continue end
						local dx, dz = body.x - point.X, body.z - point.Z
						if dx * dx + dz * dz <= bowlRadius * bowlRadius then
							spell.Struck[body] = true
							hit[#hit + 1] = body
						end
					end
				end
				spell.SweptTo = t
				if t >= flight.Seconds then table.remove(flights, index) end
				smackDeal(hit, chainBlow(spell, Spatula.BOWL_SHARE, false, SpatulaCore.At(flight, t)), now)
			end
		end

		-- Each spell's step: dragging while it gathers or pulls, its burst once due.
		local function stepSpells(now)
			for index = #spells, 1, -1 do
				local spell = spells[index]
				if now < spell.LandAt then continue end
				-- A small eye homes on the body it was aimed at: it lands where that body is (WeaponService).
				local mark = spell.Mark
				if mark then
					spell.Mark = nil
					if mark.hp > 0 then
						spell.X, spell.Z = mark.x, mark.z
					end
				end
				local isHole = spell.Kind == "Hole"
				if now < spell.EndAt then
					if not isHole then
						drag(spell, gatherRadius, eyeSpeed, Eye.GATHER_STOP, now)
					elseif now >= spell.LandAt + PULL_AT and now < spell.EndAt - Eye.COLLAPSE_SECONDS then
						drag(spell, pullRadius, EyeBookCore.PullSpeed, Eye.PULL_STOP, now)
					end
					continue
				end

				table.remove(spells, index)
				-- A bolt gets there: the body it stopped in takes its hit (if still standing), and the bolt joins that
				-- body's stack, which blows Fuse after its first bolt (WeaponService's stuck bolts).
				if spell.Kind == "Bolt" then
					local struck = spell.Body
					if not struck then continue end
					if struck.hp > 0 then land({ [struck] = spell.Damage }, nil) end
					local stack = stacks[struck]
					if stack then
						stack.Bolts += 1
						stack.Blow += spell.Blow
						continue
					end
					local blowAt = CrossbowCore.BlowAt(gun.Stick, now)
					stack = {
						Kind = "Stack",
						Body = struck,
						Bolts = 1,
						Blow = spell.Blow,
						X = 0,
						Z = 0,
						LandAt = blowAt,
						EndAt = blowAt,
						Pulled = {},
					}
					stacks[struck] = stack
					spells[#spells + 1] = stack
					continue
				end
				-- Every bolt in one body blows as one, where the body stands or where it fell (a body keeps its last
				-- place): it takes the whole blow, the rest in its radius the splash's share, the survivors shoved out.
				if spell.Kind == "Stack" then
					local struck = spell.Body
					stacks[struck] = nil
					local stick = gun.Stick
					local radius = CrossbowCore.Radius(stick, spell.Bolts)
					local damage = {}
					for _, body in crowd do
						local dx, dz = body.x - struck.x, body.z - struck.z
						if dx * dx + dz * dz > radius * radius then continue end
						damage[body] = if body == struck then spell.Blow else spell.Blow * GunsCore.Tune.SPLASH_SHARE
					end
					land(damage, nil)
					for _, body in crowd do
						if not damage[body] or body.data.IsBoss then continue end
						local dx, dz = body.x - struck.x, body.z - struck.z
						local distance = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
						local near = 1 - math.min(distance / math.max(radius, 1), 1) * (1 - BLAST_SHOVE_EDGE)
						local push = stick.Knockback * near / body.mass
						body.x += dx / distance * push
						body.z += dz / distance * push
					end
					continue
				end
				if spell.Kind == "Hop" then
					-- A body gone meanwhile is not in the crowd any more, so land passes it by.
					land({ [spell.Body] = spell.Damage }, nil)
					continue
				end
				-- A rock going through a body: its blow, and the survivor shoved off its line.
				if spell.Kind == "Plough" then
					local body = spell.Body
					land({ [body] = spell.Damage }, nil)
					if body.hp > 0 and gun.Knockback and not body.data.IsBoss then
						local way = spell.Way
						local dx, dz = body.x, body.z
						local along = dx * way.X + dz * way.Z
						local offX, offZ = dx - way.X * along, dz - way.Z * along
						local off = math.sqrt(offX * offX + offZ * offZ)
						if off < 0.1 then
							offX, offZ, off = -way.Z, way.X, 1
						end
						local push = gun.Knockback * BoulderCore.Tune.PLOUGH_SHOVE / body.mass
						body.x += offX / off * push
						body.z += offZ / off * push
					end
					continue
				end
				if spell.Kind == "Strike" then
					local strike = gun.Strike
					local damage = {}
					for _, body in crowd do
						local dx, dz = body.x - spell.X, body.z - spell.Z
						if dx * dx + dz * dz <= strike.Radius * strike.Radius then damage[body] = spell.Damage end
					end
					land(damage, nil)
					for _, body in crowd do
						if not damage[body] or body.data.IsBoss then continue end
						local dx, dz = body.x - spell.X, body.z - spell.Z
						local distance = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
						body.x += dx / distance * strike.Knockback / body.mass
						body.z += dz / distance * strike.Knockback / body.mass
					end
					continue
				end
				-- A flask breaks where it was thrown: its splash, then its puddle there.
				if spell.Kind == "Flask" then
					local throw = spell.Throw
					local radius = throw.Splash
					local damage = {}
					for _, body in crowd do
						local dx, dz = body.x - spell.X, body.z - spell.Z
						if dx * dx + dz * dz <= radius * radius then damage[body] = spell.Damage end
					end
					land(damage, nil, false, FlaskCore.Marked(gun, throw.Marks).Marks)
					local puddle = throw.Puddle
					if #puddles == 0 then nextTickAt = now + FlaskCore.Tune.TICK end
					puddles[#puddles + 1] = {
						X = spell.X,
						Z = spell.Z,
						EndAt = now + puddle.Seconds,
						Radius = puddle.Radius,
						Damage = puddle.Damage,
						Marks = throw.PuddleMarks,
						Blow = throw.PuddleBlow,
						Ticks = 0,
					}
					continue
				end
				if spell.Kind == "Rocket" and not gun.SplashRadius then
					-- No blast (the Flare Gun's): the body it stopped in takes it where it has walked to, stuck in it.
					if spell.Body and spell.Body.hp > 0 then land({ [spell.Body] = spell.Damage }, nil) end
					continue
				end
				if spell.Kind == "Rocket" then
					local radius = spell.Radius or gun.SplashRadius or 0
					local damage = {}
					for _, body in crowd do
						local dx, dz = body.x - spell.X, body.z - spell.Z
						if dx * dx + dz * dz > radius * radius then continue end
						damage[body] = if body == spell.Body
							then spell.Damage
							else spell.Damage * GunsCore.Tune.SPLASH_SHARE
					end
					land(damage, nil)
					if gun.Knockback then
						for _, body in crowd do
							if not damage[body] or body.data.IsBoss then continue end
							local dx, dz = body.x - spell.X, body.z - spell.Z
							local distance = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
							local near = 1 - math.min(distance / math.max(radius, 1), 1) * (1 - BLAST_SHOVE_EDGE)
							local push = gun.Knockback * near / body.mass
							body.x += dx / distance * push
							body.z += dz / distance * push
						end
					end
					continue
				end
				local radius = if isHole then holeBurst else eyeBurst
				local figure = if isHole then gun.HoleDamage or gun.Damage else gun.Damage
				local damage = {}
				for _, body in crowd do
					local dx, dz = body.x - spell.X, body.z - spell.Z
					if dx * dx + dz * dz <= radius * radius then damage[body] = figure end
				end
				land(damage, nil)
			end
		end
		if worn then
			trick = worn.Begin({
				Crowd = crowd,
				Gun = gun,
				Land = function(damage)
					land(damage, nil, true)
				end,
				ShoveOff = shoveOff,
				-- A debuff's mark laid on a living body for a `blow` (DebuffsService.Lay).
				Lay = lay,
			})
		end

		local seconds = if count then WAVE_SECONDS_MAX else SECONDS
		local ran = seconds
		for step = 1, seconds / DT do
			local now = step * DT
			stepNow = now
			if toSpawn > 0 then
				spawnBank += RoundCore.SPAWNS_PER_SECOND * DT
				while spawnBank >= 1 and toSpawn > 0 do
					spawnBank -= 1
					toSpawn -= 1
					crowd[#crowd + 1] = spawn(RING_MIN)
				end
			end

			-- Walk in, queueing behind whoever is already in the way.
			local blow = 0
			local onPlayer = 0
			for _, body in crowd do
				if body.carried then continue end
				local distance = math.sqrt(body.x * body.x + body.z * body.z)
				if distance <= REACH then
					onPlayer += 1
					if not body.reached then
						body.reached = true
						-- Its first blow lands a wind-up after it arrives.
						body.blowAt = now + body.data.Attacks[1].Delay
					end
					-- A staggered body (TField.Calm) starts no swing.
					if now >= body.blowAt and now >= (body.calmUntil or 0) then
						local attack = body.data.Attacks[1]
						body.blowAt = now + attack.Delay + attack.Cooldown
						blow = math.max(blow, body.data.BaseDamage * damageScale * attack.DamageScale)
					end
					continue
				end

				local slow = if body.slowUntil and now < body.slowUntil then body.slowShare else 1
				local move = math.min(body.speed * slow * DT, distance - REACH)
				local nx, nz = body.x - body.x / distance * move, body.z - body.z / distance * move
				local isBlocked = false
				for _, other in crowd do
					if other == body then continue end
					local dx, dz = other.x - nx, other.z - nz
					if
						dx * dx + dz * dz < SPACING * SPACING
						and other.x * other.x + other.z * other.z < distance * distance
					then
						isBlocked = true
						break
					end
				end
				if not isBlocked then
					body.x, body.z = nx, nz
				end
			end

			-- CharacterService.Damage: one blow a window, and a harder one in it for what it is over the hardest.
			if blow > 0 and now >= windowUntil then
				windowUntil, windowBlow = now + HURT_WINDOW, 0
			end
			if blow > windowBlow then
				local landed = blow - windowBlow
				windowBlow = blow
				hurt += if trick then trick.Hurt(landed, now) else landed
			end
			if trick then
				-- How long the player is left alone (a lure's worth beside what it kills).
				if trick.Watch then trick.Watch(onPlayer, DT) end
				trick.Step(now)
			end

			if #spells > 0 then stepSpells(now) end
			-- Every puddle's beat: a body standing in any takes one puddle's tick (WeaponService/Spells/Flask).
			if #puddles > 0 and now >= nextTickAt then
				nextTickAt = math.max(nextTickAt + FlaskCore.Tune.TICK, now)
				local damage = {}
				-- Each body's first puddle (the newest, as the server walks them), whose marks it takes on a mark tick.
				local markedBy = {}
				for index = #puddles, 1, -1 do
					local puddle = puddles[index]
					if now >= puddle.EndAt then
						table.remove(puddles, index)
						continue
					end
					puddle.Ticks += 1
					local isMarkTick = (puddle.Ticks - 1) % FlaskCore.Tune.MARK_EVERY == 0
					local radius = puddle.Radius
					for _, body in crowd do
						if damage[body] then continue end
						local dx, dz = body.x - puddle.X, body.z - puddle.Z
						if dx * dx + dz * dz > radius * radius then continue end
						damage[body] = puddle.Damage
						if isMarkTick then markedBy[body] = puddle end
					end
				end
				land(damage, nil, true)
				for body, puddle in markedBy do
					if body.hp <= 0 then continue end
					for _, mark in puddle.Marks do
						lay(body, mark, puddle.Blow)
					end
				end
			end
			-- Every poisoned body's tick, on the debuffs' beat (DebuffsService's tick).
			if #poisoned > 0 and now >= nextPoisonAt then
				nextPoisonAt = math.max(nextPoisonAt + DebuffsCore.Tune.TICK, now)
				local damage = {}
				for index = #poisoned, 1, -1 do
					local body = poisoned[index]
					if body.hp <= 0 or body.poisonUntil <= now then
						body.isPoisoned = false
						table.remove(poisoned, index)
						continue
					end
					local share = if body.data.IsBoss then Chill.POISON_BOSS_SHARE else 1
					damage[body] = body.poisonShare * body.poisonStacks * body.max * share * DebuffsCore.Tune.TICK
				end
				land(damage, nil, true)
			end
			-- The shock strikes queued last step: the nearest bodies round each, never the body it went from.
			if #strikes > 0 then
				local due = strikes
				strikes = {}
				for _, strike in due do
					local near = {}
					for _, body in crowd do
						if body.hp <= 0 or body == strike.From then continue end
						local dx, dz = body.x - strike.X, body.z - strike.Z
						local distanceSq = dx * dx + dz * dz
						if distanceSq <= Chill.SHOCK_RADIUS * Chill.SHOCK_RADIUS then
							near[#near + 1] = { Body = body, Distance = distanceSq }
						end
					end
					table.sort(near, function(a, b)
						return a.Distance < b.Distance
					end)
					local damage = {}
					for index = 1, math.min(#near, Chill.SHOCK_MOST) do
						damage[near[index].Body] = strike.Damage
					end
					land(damage, nil, true)
				end
			end
			-- Every burning body's tick, one beat for all (DebuffsService's tick): a tick lays no marks.
			if #burning > 0 and now >= nextBurnAt then
				nextBurnAt = math.max(nextBurnAt + DebuffsCore.Tune.TICK, now)
				local damage = {}
				for index = #burning, 1, -1 do
					local body = burning[index]
					if body.hp <= 0 or body.burnUntil <= now then
						body.isBurning = false
						table.remove(burning, index)
						continue
					end
					damage[body] = body.burnDps * DebuffsCore.Tune.TICK
				end
				-- A catching fire (the mark's Catch) sets alight the bodies pressed against a burning one, with the time
				-- it has left.
				local caught = {}
				for _, from in burning do
					local catch = from.burnCatch or 0
					if catch <= 0 or from.hp <= 0 or from.burnUntil <= now then continue end
					for _, body in crowd do
						if caught[body] or body.hp <= 0 or (body.burnUntil or 0) > now then continue end
						local dx, dz = body.x - from.x, body.z - from.z
						if dx * dx + dz * dz <= catch * catch then caught[body] = from end
					end
				end
				for body, from in caught do
					ignite(body, from.burnDps, from.burnUntil, from.burnCatch, from.burnSpread)
				end
				land(damage, nil, true)
			end
			-- The shatters queued last step: the nearest bodies round each (its own is gone from the crowd).
			if #shatters > 0 then
				local due = shatters
				shatters = {}
				for _, shatter in due do
					local near = {}
					for _, body in crowd do
						if body.hp <= 0 then continue end
						local dx, dz = body.x - shatter.X, body.z - shatter.Z
						local distanceSq = dx * dx + dz * dz
						if distanceSq <= Chill.SHATTER_RADIUS * Chill.SHATTER_RADIUS then
							near[#near + 1] = { Body = body, Distance = distanceSq }
						end
					end
					table.sort(near, function(a, b)
						return a.Distance < b.Distance
					end)
					local damage = {}
					for index = 1, math.min(#near, Chill.SHATTER_MOST) do
						damage[near[index].Body] = shatter.Damage
					end
					land(damage, nil, true)
				end
			end
			if #flights > 0 then stepFlights(now) end
			if #rings > 0 then stepRings(now) end
			if #throws > 0 then stepThrows(now) end
			if #waves > 0 then stepWaves(now) end
			if #drums > 0 then stepDrums(now) end
			if #cracks > 0 then stepCracks(now) end
			if #chops > 0 then stepChops(now) end
			if #swings > 0 then stepSwings(now) end
			if special then special.Step(now, DT, specialFaces) end
			if #harpoons > 0 then stepHarpoons(now) end
			if #skullBites > 0 or #skullHeads > 0 then stepSkulls(now) end
			if #sharks > 0 then stepSharks(now) end
			if #frogs > 0 then stepFrogs(now) end
			if #giantHands > 0 then stepGiantHands(now) end
			if blaster then BlasterCore.Step(blaster, now) end

			if started and started.Watch and started.Watch(crowd, now) then
				ran = now
				break
			end
			-- A wave is over with its last body, whatever is still in the air.
			if #crowd == 0 then
				if toSpawn == 0 then
					ran = now
					break
				end
				continue
			end

			-- A gun faster than a step shoots as often as it is due in it.
			while nextShotAt <= now and #crowd > 0 do
				-- One harpoon out at a time: the next waits until the last is home (HarpoonCore.HomeAfter).
				if now < harpoonHomeAt then break end
				-- A swing waits for a body in its reach: swung at the air it would only be spent.
				if gun.Spell == "Smack" then
					local reach = SpatulaCore.Sector(shots + 1, gun)
					local isNear = false
					for _, body in crowd do
						local far = reach + body.aim.z
						if body.x * body.x + body.z * body.z <= far * far then
							isNear = true
							break
						end
					end
					if not isNear then break end
				end
				-- A beat waits for a body in its ring's reach, as a swing does.
				if gun.Spell == "Beat" then
					local reach = BoomboxCore.Ring(shots + 1, gun.SplashRadius, gun.Damage) + Beat.GRACE
					local isNear = false
					for _, body in crowd do
						local far = reach + body.aim.z
						if body.x * body.x + body.z * body.z <= far * far then
							isNear = true
							break
						end
					end
					if not isNear then break end
				end
				-- A stroke waits for a body a wave of its beat would reach.
				if gun.Spell == "Drum" then
					local beat = DrumCore.BeatOf(shots + 1, gun)
					local reach = DrumCore.HitFront(beat, 9, gun)
					local isNear = false
					for _, body in crowd do
						local far = reach + body.aim.z
						if body.x * body.x + body.z * body.z <= far * far then
							isNear = true
							break
						end
					end
					if not isNear then break end
				end
				-- A strum waits for a body in its cone's reach, as a swing does.
				if gun.Spell == "Strum" then
					local isNear = false
					for _, body in crowd do
						local far = GuitarCore.Reach(gun) + Guitar.GRACE + body.aim.z
						if body.x * body.x + body.z * body.z <= far * far then
							isNear = true
							break
						end
					end
					if not isNear then break end
				end
				-- A crack waits for a body in its lash's reach, as a swing does.
				if gun.Spell == "Crack" then
					local isNear = false
					for _, body in crowd do
						local far = Whip.REACH * Whip.STRIKE + Whip.GRACE + body.aim.z
						if body.x * body.x + body.z * body.z <= far * far then
							isNear = true
							break
						end
					end
					if not isNear then break end
				end
				-- A chop waits for a body in its arc's reach, as a swing does.
				if gun.Spell == "Chop" then
					local isNear = false
					for _, body in crowd do
						local far = AxeCore.Reach(gun) + Axe.GRACE + body.aim.z
						if body.x * body.x + body.z * body.z <= far * far then
							isNear = true
							break
						end
					end
					if not isNear then break end
				end
				-- A plain melee weapon's swing waits for a body it would reach.
				-- A special one's too (its rule's own reach).
				if special then
					local reach = Specials.Rule(gun).Reach(gun)
					local isNear = false
					for _, body in crowd do
						local far = reach + body.aim.z
						if body.x * body.x + body.z * body.z <= far * far then
							isNear = true
							break
						end
					end
					if not isNear then break end
				end
				if gun.Spell == "Swing" then
					local isNear = false
					for _, body in crowd do
						local far = MeleeCore.QueryRadius(gun) + body.aim.z
						if body.x * body.x + body.z * body.z <= far * far then
							isNear = true
							break
						end
					end
					if not isNear then break end
				end
				-- Kept on the gun's own rhythm, not re-armed from this step: the game checks every frame, and re-arming at
				-- this 20 Hz step would round a 0.1 s gun down to one shot every 0.15 s.
				local interval = gun.FireInterval * DrumCore.Waits(shots + 1, gun)
				if gun.Spell == "Boulder" and Crowd.BoulderTimed then
					interval = interval * (BoulderCore.Tune.WINDOW_OPEN + BoulderCore.Tune.WINDOW_CLOSE) / 2
						+ BoulderCore.Tune.SNAP_SECONDS
				end
				nextShotAt = math.max(nextShotAt + interval, now - DT)
				shots += 1
				local isCrit = Crowd.RollCrit(critRandom)

				-- A spell's aim passes over a body an eye up (flying or gathering) will burst on, unless every body is one
				-- (WeaponController's spellPoint).
				local taken = nil
				if gun.Spell == "Eye" then
					taken = {}
					for _, spell in spells do
						if spell.Kind ~= "Eye" then continue end
						local mark = spell.Mark
						local cx, cz = if mark then mark.x else spell.X, if mark then mark.z else spell.Z
						for _, body in crowd do
							local dx, dz = body.x - cx, body.z - cz
							if dx * dx + dz * dz <= eyeBurst * eyeBurst then taken[body] = true end
						end
					end
				end
				local target, best = nil, math.huge
				local fallback, fallbackBest = nil, math.huge
				for _, body in crowd do
					local distanceSq = body.x * body.x + body.z * body.z
					if distanceSq < fallbackBest then
						fallback, fallbackBest = body, distanceSq
					end
					if taken and taken[body] then continue end
					if distanceSq < best then
						target, best = body, distanceSq
					end
				end
				target = target or fallback
				-- The body under the crosshair, wherever the smart aim then sends the shot.
				local aimed = target
				-- A shot that bursts goes where its burst does most (WeaponController), not at the nearest body lined up.
				local burstAt = nil
				if Crowd.Bursts(gun) then
					target, burstAt = Crowd.AreaAim(gun, crowd, target)
				end

				if gun.Spell == "Smack" then
					smack(target, shots, isCrit, now)
					continue
				end

				if gun.Spell == "Beat" then
					local radius, damage = BoomboxCore.Ring(shots, gun.SplashRadius, gun.Damage)
					rings[#rings + 1] = {
						BeatAt = now,
						Radius = radius,
						Damage = damage * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1),
						IsDrop = BoomboxCore.IsDrop(shots),
						Struck = {},
					}
					continue
				end

				if gun.Spell == "Drum" then
					local beat = DrumCore.BeatOf(shots, gun)
					drums[#drums + 1] = {
						Beat = beat,
						At = now,
						Way = DrumCore.Way(EYE, Vector3.new(target.x, 0, target.z), Vector3.new(0, 0, -1)),
						Damage = gun.Damage * DrumCore.Share(beat) * (if isCrit
							then GunsCore.Tune.CRIT_MULTIPLIER
							else 1),
						Struck = {},
					}
					continue
				end

				if gun.Spell == "Strum" then
					-- Strummed at the nearest body, as the aim assist aims.
					local way = GuitarCore.Way(EYE, Vector3.new(target.x, 0, target.z), Vector3.new(0, 0, -1))
					waves[#waves + 1] = {
						StrumAt = now,
						Way = way,
						Damage = gun.Damage * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1),
						Struck = {},
						IsPyro = GuitarCore.IsPyro(shots),
						Burnt = {},
					}
					continue
				end

				if gun.Spell == "Crack" then
					-- Cracked at the nearest body, as the aim assist aims.
					local feet = Vector3.new(target.x, 0, target.z)
					local way = WhipCore.Way(EYE, feet, Vector3.new(0, 0, -1))
					cracks[#cracks + 1] = {
						CrackAt = now + Whip.CRACK_AFTER,
						Way = way,
						Reach = WhipCore.Reach(Vector3.zero, way, feet),
						Damage = gun.Damage * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1),
					}
					continue
				end

				if gun.Spell == "Harpoon" then
					-- Fired at the floor just behind the nearest body, as the crosshair on it meets the floor.
					local flat = Vector3.new(target.x, 0, target.z)
					local aimAt = flat + flat.Unit * AIM_PAST
					local way, stop = HarpoonCore.Line(EYE, aimAt, gun.Range, nil)
					bodies.Count = 0
					for _, body in crowd do
						GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
					end
					local indices, alongs = {}, {}
					local met =
						GunsCore.CastBodiesAll(bodies, EYE, way, stop, gun.HitRadius + HarpoonTune.PAD, indices, alongs)
					local onLine, distances = {}, {}
					for hit = 1, math.min(met, HarpoonTune.LINE_MOST) do
						local body = crowd[indices[hit]]
						onLine[hit] = body
						distances[hit] = alongs[hit]
						if body.data.IsBoss then
							stop = alongs[hit]
							break
						end
					end
					local crit = if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1
					harpoonHomeAt = now + HarpoonCore.HomeAfter(stop, distances[1], HarpoonCore.Speed(gun))
					harpoons[#harpoons + 1] = {
						CastAt = now,
						Way = way,
						Stop = stop,
						Bodies = onLine,
						Alongs = distances,
						Next = 1,
						First = distances[1],
						Pile = {},
						Damage = gun.Damage * crit,
						Crit = crit,
					}
					continue
				end

				if gun.Spell == "Shark" then
					-- Launched at the feet of the body the smart aim picked.
					local run = SharkCore.Run(gun, EYE, Vector3.new(target.x, 0, target.z), shots, Crowd.FlatCast)
					local crit = if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1
					sharks[#sharks + 1] = { CastAt = now, Run = run, Crit = crit, Flown = 0, Passed = {} }
					continue
				end

				if gun.Spell == "Frog" then
					frogShot(target, shots, now, isCrit)
					continue
				end

				if gun.Spell == "Hands" then
					-- Out of the floor under the body the smart aim picked.
					local played = Crowd.HandsCount(gun, shots)
					local at =
						HandsCore.AimAt(gun, played, EYE, Crowd.ChestOf(aimed), burstAt, bodies, aimed.data.IsBoss)
					local floor = Vector3.new(at.X, 0, at.Z)
					giantHands[#giantHands + 1] = {
						Plan = HandsCore.Plan(gun, played, floor, floor.Unit),
						CastAt = now,
						Next = 1,
						Crit = if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1,
						HasSwept = false,
						Met = {},
					}
					continue
				end

				if gun.Spell == "Blob" then
					blobShot(target, now, isCrit)
					continue
				end

				if gun.Spell == "Boulder" then
					-- Thrown where the smart aim sends it; its line ends on the floor.
					local isTimed = Crowd.BoulderTimed
					local blow, radius, width = BoulderCore.Blow(
						shots,
						isTimed,
						Crowd.PelletDamage(gun, isCrit),
						gun.SplashRadius,
						gun.HitRadius
					)
					local direction = (burstAt - EYE).Unit
					local floor = Crowd.FlatCast(EYE, direction * gun.Range)
					local reach = if floor then (floor.Position - EYE).Magnitude else gun.Range
					bodies.Count = 0
					for _, body in crowd do
						GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
					end
					local indices, alongs = {}, {}
					local met = GunsCore.CastBodiesAll(bodies, EYE, direction, reach, width + LAG_PAD, indices, alongs)
					local ploughed, burstIn = BoulderCore.Stops(shots, met, function(k)
						return crowd[indices[k]].data.IsBoss == true
					end)
					local speed = BoulderCore.Speed(shots, gun.ProjectileSpeed)
					local flat = Vector3.new(direction.X, 0, direction.Z)
					local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
					for k = 1, ploughed do
						local landAt = now + BoulderCore.Seconds(speed, alongs[k])
						spells[#spells + 1] = {
							Kind = "Plough",
							Body = crowd[indices[k]],
							Damage = blow,
							Way = way,
							X = 0,
							Z = 0,
							LandAt = landAt,
							EndAt = landAt,
							Pulled = {},
						}
					end
					local stop = if burstIn > 0 then alongs[burstIn] else reach
					local at = EYE + direction * stop
					local landAt = now + BoulderCore.Seconds(speed, stop)
					spells[#spells + 1] = {
						Kind = "Rocket",
						Body = if burstIn > 0 then crowd[indices[burstIn]] else nil,
						Damage = blow,
						Radius = radius,
						X = at.X,
						Z = at.Z,
						LandAt = landAt,
						EndAt = landAt,
						Pulled = {},
					}
					continue
				end

				if gun.Spell == "Skulls" then
					-- Cast at the nearest body's chest, as the aim assist aims.
					local damage = gun.Damage * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
					local aim = Crowd.ChestOf(target)
					if SkullStaffCore.IsHead(shots, gun) then
						local start, way, reach = SkullStaffCore.HeadLine(EYE, aim, Vector3.new(0, 0, -1), nil)
						skullHeads[#skullHeads + 1] =
							{ CastAt = now, Start = start, Way = way, Reach = reach, Damage = damage, Chomped = {} }
					else
						skullHunt(EYE, aim, Skull.SKULLS, Skull.RELEASE + Skull.FAN_SECONDS, now, damage)
					end
					continue
				end

				if gun.Spell == "Chop" then
					-- Swung at the nearest body, as the aim assist aims.
					local kind = AxeCore.Kind(shots)
					chops[#chops + 1] = {
						CastAt = now,
						Kind = kind,
						Way = AxeCore.Way(EYE, Vector3.new(target.x, 0, target.z), Vector3.new(0, 0, -1)),
						Damage = gun.Damage * (if kind == "Slam" then Axe.SLAM_SCALE else 1) * (if isCrit
							then GunsCore.Tune.CRIT_MULTIPLIER
							else 1),
						Struck = {},
					}
					continue
				end

				if special then
					specialFaces = target
					special.Cast(now, target, shots)
					local wait = Specials.Rule(gun).Wait
					if wait then nextShotAt = math.max(nextShotAt, now + wait(gun)) end
					continue
				end

				if gun.Spell == "Swing" then
					swings[#swings + 1] = {
						CastAt = now,
						Kind = MeleeCore.Kind(shots),
						Way = MeleeCore.Way(EYE, Vector3.new(target.x, 0, target.z), Vector3.new(0, 0, -1)),
						Damage = gun.Damage * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1),
						Struck = {},
					}
					continue
				end

				if gun.Spell == "Dice" then
					-- Thrown at the nearest body's feet, on the shot's seed.
					local throw = DiceCore.Throw(
						gun.Range,
						EYE,
						Vector3.new(target.x, 0, target.z),
						DiceCore.Seed(shots, seed),
						shots,
						Crowd.FlatCast
					)
					local rolledThrough = {}
					for dieIndex = 1, #throw.Dice do
						rolledThrough[dieIndex] = {}
					end
					throws[#throws + 1] = {
						Throw = throw,
						At = now,
						Damage = Crowd.PelletDamage(gun, isCrit),
						Struck = rolledThrough,
						Blown = {},
					}
					continue
				end

				if gun.Spell == "Eye" then
					-- Aimed at the nearest body's chest, as the aim assist picks it; the hole hangs over the floor there.
					local chest = Crowd.ChestOf(target)
					local isHole = EyeBookCore.IsHole(shots)
					local landAt = now
						+ if isHole
							then EyeBookCore.HoleFlight(EYE, Vector3.new(target.x, Eye.HOLE_HEIGHT, target.z))
							else EyeBookCore.EyeFlight(EYE, chest)
					spells[#spells + 1] = {
						Kind = if isHole then "Hole" else "Eye",
						Mark = if isHole then nil else target,
						X = target.x,
						Z = target.z,
						LandAt = landAt,
						EndAt = landAt + if isHole then HOLE_BURST_AT else Eye.GATHER_SECONDS,
						Pulled = {},
					}
					continue
				end

				-- A flask (TGun.Spell "Flask") leaves the hand FlaskCore RELEASE after the throw and comes down on its lob on
				-- the body aimed at, breaking where it stood.
				if gun.Spell == "Flask" then
					local at, flight, struck = Crowd.LobTo(gun, crowd, burstAt)
					local landAt = now + FlaskCore.Tune.RELEASE + flight
					local throw = FlaskCore.Throw(gun, shots, FLASK_SEED + seed)
					spells[#spells + 1] = {
						Kind = "Flask",
						Throw = throw,
						Body = struck,
						Damage = Crowd.PelletDamage(gun, isCrit) * throw.Damage / gun.Damage,
						X = at.X,
						Z = at.Z,
						LandAt = landAt,
						EndAt = landAt,
						Pulled = {},
					}
					continue
				end

				-- A lob (TGun.Lob) bursts where its way ends, traced as the server traces it: a front row stops it.
				if gun.Lob and gun.ProjectileSpeed then
					local at, flight, struck = Crowd.LobTo(gun, crowd, burstAt)
					local landAt = now + flight
					spells[#spells + 1] = {
						Kind = "Rocket",
						Body = struck,
						Damage = Crowd.PelletDamage(gun, isCrit),
						X = at.X,
						Z = at.Z,
						LandAt = landAt,
						EndAt = landAt,
						Pulled = {},
					}
					continue
				end

				if gun.ProjectileSpeed then
					-- It stops in the first body on its line to the aim (lined up, or the smart aim's), or at its range.
					local direction = ((burstAt or Crowd.LineUp(gun, crowd, target)) - EYE).Unit
					bodies.Count = 0
					for _, body in crowd do
						GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
					end
					local index, distance =
						GunsCore.CastBodies(bodies, EYE, direction, gun.Range, gun.HitRadius + LAG_PAD, -1)
					if index == 0 then distance = gun.Range end
					local at = EYE + direction * distance
					-- A fireball leaves the palm FireballCore RELEASE after the cast (WeaponService/Spells/Fireball).
					local landAt = if gun.Spell == "Fireball"
						then now + FireballCore.Seconds(gun.ProjectileSpeed, distance)
						else now + distance / gun.ProjectileSpeed
					-- A bolt sticks in the body it stops in (TGun.Stick); one that stops in nothing is spent.
					if gun.Stick then
						spells[#spells + 1] = {
							Kind = "Bolt",
							Body = if index > 0 then crowd[index] else nil,
							Damage = Crowd.PelletDamage(gun, isCrit),
							Blow = gun.Stick.Damage * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1),
							X = at.X,
							Z = at.Z,
							LandAt = landAt,
							EndAt = landAt,
							Pulled = {},
						}
						continue
					end
					spells[#spells + 1] = {
						Kind = "Rocket",
						Body = if index > 0 then crowd[index] else nil,
						Damage = Crowd.PelletDamage(gun, isCrit),
						X = at.X,
						Z = at.Z,
						LandAt = landAt,
						EndAt = landAt,
						Pulled = {},
					}
					continue
				end

				local aimAt = Crowd.LineUp(gun, crowd, target)
				local pair = gun.Pair
				if pair and not target.data.IsBoss then
					aimAt = Crowd.PairAim(pair, crowd, target, aimAt, shots, gun.FireInterval)
				end
				local damage, direction, stoppedIn = Crowd.Resolve(gun, crowd, aimAt, seed * 7919 + shots, isCrit)
				-- Picked before the bolt's own damage, as WeaponService picks it, from where the body it stopped in stands.
				local chain = gun.Chain
				if chain and stoppedIn then
					local candidates, positions = {}, {}
					for _, body in crowd do
						if body == stoppedIn then continue end
						candidates[#candidates + 1] = body
						positions[#positions + 1] = Vector3.new(body.x, 0, body.z)
					end
					local order = {}
					local start = Vector3.new(stoppedIn.x, 0, stoppedIn.z)
					local jumps = GunsCore.ChainOrder(start, positions, chain.Jumps, chain.Radius, order)
					local hopDamage = Crowd.PelletDamage(gun, isCrit) * chain.Share
					for hop = 1, jumps do
						local landAt = now + hop * GunsCore.Tune.CHAIN_HOP_SECONDS
						spells[#spells + 1] = {
							Kind = "Hop",
							Body = candidates[order[hop]],
							Damage = hopDamage,
							X = 0,
							Z = 0,
							LandAt = landAt,
							EndAt = landAt,
							Pulled = {},
						}
					end
				end
				if gun.Strike and GunsCore.IsStrike(gun, shots) then
					-- Where the shot stopped: the body it stopped in, else the one aimed at.
					local at = stoppedIn or target
					local landAt = now + gun.Strike.Delay
					spells[#spells + 1] = {
						Kind = "Strike",
						Damage = Crowd.PelletDamage(gun, isCrit) * gun.Strike.Share,
						X = at.x,
						Z = at.z,
						LandAt = landAt,
						EndAt = landAt,
						Pulled = {},
					}
				end
				land(damage, direction)
			end
		end

		return kills / ran, overkills / ran, ran, reached / math.max(kills, 1), hurt
	end

	-- Where shot number `shot` of a pair goes (PairController.Aim): a second body of its own for the left hand, or off the aim by how far
	-- the streams are open.
	function Crowd.PairAim(pair, crowd, target, aimAt: Vector3, shot: number, interval: number): Vector3
		local isLeft = shot % 2 == 0
		if pair.IsSplit then
			if not isLeft then return aimAt end
			local second, best = nil, SPLIT_REACH * SPLIT_REACH
			for _, body in crowd do
				local distanceSq = body.x * body.x + body.z * body.z
				if body ~= target and distanceSq < best then
					second, best = body, distanceSq
				end
			end
			return if second then Vector3.new(second.x, second.aim.x, second.z) else aimAt
		end
		if not pair.SweepDeg then return aimAt end
		local open = pair.SweepDeg * (0.5 + 0.5 * math.cos(shot * interval * 2 * math.pi / pair.SweepSeconds))
		local turn = math.rad(open) * (if isLeft then 1 else -1)
		local way = aimAt - EYE
		local cos, sin = math.cos(turn), math.sin(turn)
		return EYE + Vector3.new(way.X * cos + way.Z * sin, way.Y, way.Z * cos - way.X * sin)
	end

	-- A crowd kept at `alive` bodies for a minute: (kills a second, overkills a second).
	function Crowd.Hold(gun, round, alive, seed)
		local kills, overkills = fight(gun, round, seed, alive, nil)
		return kills, overkills
	end

	-- A wave of `count` bodies fought to the last: (its seconds, the share of it that reached the player, the health
	-- their blows took).
	-- `worn` (worn.luau's, optional) plays its set in it.
	function Crowd.Wave(gun, round, count, seed, worn)
		local _, _, ran, reached, hurt = fight(gun, round, seed, 0, count, worn)
		return ran, reached, hurt
	end

	-- `bodies` (Crowd.NewBody's, where they stand) fought to the last: the seconds it took, and the health their blows took.
	-- `watch` is told of them each step, and ends it with true.
	function Crowd.Stand(gun, round, bodies, seed, watch)
		local _, _, ran, _, hurt = fight(gun, round, seed, 0, 0, nil, { Bodies = bodies, Watch = watch })
		return ran, hurt
	end

	return Crowd
end
