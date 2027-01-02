-- The Spider Queen's moves as this client plays them (BossController routes them here): each clip's beats thrown off
-- the body at the clip's own timing, its leap drawn on the server's arc, its web, its brood's line and drop, its sacs
-- hatching, the web it winds and throws off its line and whoever that holds, a tick wherever its IK legs come down,
-- and its death. Every spot is the server's (its attacks' Strikes,
-- the landing it sends), so the effect lands on the warning. Its look is Utils/spiderFx, its voice Utils/spiderSounds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local spiderLegs = require(script.Parent.Parent.Parent.Utils.spiderLegs)
local spiderSounds = require(script.Parent.Parent.Parent.Utils.spiderSounds)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromInstanceId =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromInstanceId)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local Spider = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local LEG_SIDES = table.freeze({ "L", "R" })
-- Its two front blades, by the sign of their side in the body's frame (+X its left).
local BLADES = table.freeze({ 1, -1 })
local floorUnder = trexFx.FloorUnder

local Tune = table.freeze({
	-- Shakes (magnitude, seconds[, kick]), as BossController's: a blade biting the floor, a stab, a footfall, its
	-- leap's takeoff and landing, the drop onto its belly, a glob landing, a sac hatching.
	BLADE = { 1.5, 0.3, 0.26 },
	STAB = { 0.9, 0.22, 0.12 },
	STEP = { 0.3, 0.2 },
	TAKEOFF = { 1.2, 0.3, 0.15 },
	LAND = { 3.6, 0.55, 0.55 },
	DROP = { 4.2, 0.6, 0.7 },
	GLOB = { 0.7, 0.22, 0.08 },
	WEB = { 1.6, 0.35, 0.2 },
	HATCH = { 1.4, 0.35, 0.18 },
	-- A footfall is heard every few landings.
	STEP_SOUND_EVERY = 2,
	-- Its drop's landing, as a size of spiderFx's slam (a pounce's is its own circle's).
	DROP_SIZE = 1.25,
	-- A blade catches the light this long before it lands (cocked at its highest) and leaves its swing hanging in the
	-- air for this long before it does; it stays in the floor this long, then is pulled out. Clip seconds.
	BLADE_GLINT = 0.25,
	BLADE_SWING = 0.16,
	BLADE_STUCK = 0.5,
	-- In the air its front blades leave this share of a swing behind them, until they chop down at the floor over the
	-- last LEAP_CHOP of the flight (PounceAir's reach for the floor), which is drawn as a slash.
	LEAP_STREAK = 0.3,
	LEAP_CHOP = 0.2,
	-- Landed, it is held on its spot this long (seconds): the server streams no position while it flies, so let go on
	-- the landing a leap of a second or more is read as stale, parked, and its landing clip stopped with it.
	LAND_HOLD = 0.5,
	-- A sac is laid over this long: its line shot down at its spot, then the sac there with a splat.
	LAY_SECONDS = 0.35,
	-- Silk gathers at its spinnerets from this far into a volley's clip (its abdomen is up) to its last spit.
	CHARGE_AT = 0.3,
	-- A glob leaves along the start of its arc: this share of the way, this high a stud of it.
	SPIT_AHEAD = 0.2,
	SPIT_UP = 0.22,
	-- Its death (its Death clip's seconds): its core leaks from the blow until its belly is down, sinking from
	-- CORE_UP to CORE_DOWN over the body's middle between SINK_FROM and BELLY_DOWN, where it lands with a puff.
	DEATH_SINK_FROM = 1.6,
	DEATH_BELLY_DOWN = 2.4,
	DEATH_CORE_UP = 8.5,
	DEATH_CORE_DOWN = 4.5,
	DEATH_CORE_BACK = -3,
	SOUL_SECONDS = 3.5,
	-- A storm's landing on its front feet, as a size of the pounce's, and how much of a swing its falling blades leave.
	STORM_LAND_SIZE = 0.6,
	-- A storm given up: from wherever its sweep had it into the last heave.
	STORM_OVER_BLEND = 0.6,
	STORM_SHAKE = { 0.5, 0.3 },
	-- The spray is aimed at the circle that lands this long from now (its silk's flight), and one landing in every
	-- STORM_SOUND_EVERY is heard.
	STORM_FLIGHT = 0.15,
	STORM_SOUND_EVERY = 4,
	-- The line runs up from its spinnerets into the sky this fast as it is shot (studs a second).
	SHOOT_SPEED = 320,
	-- A pounce's crouch draws in and scrapes the floor this far into its clip.
	CROUCH_AT = 0.3,
	-- The circle a splat's ring is drawn to at size 1 (a volley's glob's).
	SPLAT_RADIUS = 5,
	-- Landed from a pounce, its legs straighten under it this long after (seconds).
	RISE_AFTER = 0.9,
	-- Hanging, it turns its head to look this far into each loop of its BroodHang clip, HANG_LENGTH long (clip
	-- seconds, spider_clips.py HANG_LEN).
	HANG_LOOK = 2.72,
	HANG_LENGTH = 4,
	-- Its last breaths as it lies leaning, this far into its death.
	DEATH_THROES = 2.5,
	-- A sac gone this near (studs) a hatch heard this recently (seconds) hatched: its burst is the hatch's.
	HATCH_NEAR = 4,
	HATCH_RECENT = 1,
})

-- Its Web Storm's beats, on its clip's seconds (Assets/models/Bosses/Spider/anim/spider_clips.py: STORM_BRACE_AT,
-- STORM_COIL, STORM_FROM, STORM_TO, STORM_SWEEP, STORM_FALL, STORM_LAND, STORM_HOME): its hind feet step out to brace,
-- it leaves the floor with its front four, silk gathers as the abdomen swings under, the spray (its body heaving
-- every HEAVE of it), its front blades falling from FALL to LAND, and each foot stepped home.
local STORM = table.freeze({
	BRACE = table.freeze({ ["3_L"] = 0.33, ["3_R"] = 0.45, ["4_L"] = 0.55, ["4_R"] = 0.67 }),
	REAR = 0.55,
	GATHER = 0.82,
	SPRAY = 1.5,
	SPRAY_END = 5.5,
	HEAVE = 1,
	OVER = BossesCore.STORM_OVER,
	FALL = BossesCore.STORM_FALL,
	LAND = 6.05,
	HOME = table.freeze({
		["4_L"] = 6.75,
		["3_L"] = 6.85,
		["4_R"] = 6.9,
		["2_L"] = 6.97,
		["3_R"] = 6.98,
		["2_R"] = 7.09,
		["1_L"] = 7.1,
		["1_R"] = 7.22,
	}),
	-- The four it rears off the floor and comes down on.
	RAISED = table.freeze({ "1_L", "1_R", "2_L", "2_R" }),
})

-- Its Brood's cast, on its clip's seconds (spider_clips.py: WEB_SPIN, WEB_THROW, WEB_TOP; clips.json's `ball`): the
-- silk shows between its front blades at SPIN and is a ball BALL studs of radius by WOUND, the blades let go at THROW
-- (as the web's warning shows), and its legs are flung open with its line jerked taut at TOP (JERK of the jerk its
-- whole weight gives it). A web that comes within LATE of a cast's throw is that cast's.
local WEB = table.freeze({
	SPIN = 0.18,
	WOUND = 1.2,
	THROW = 1.6,
	TOP = 1.86,
	LENGTH = 2.5,
	BALL = NumberRange.new(0.3, 2.4),
	JERK = 0.3,
	LATE = 0.5,
})

-- When (EnemyClock) the web each boss is winding leaves its blades, by its instance id.
local casts: { [number]: number } = {}
-- When (EnemyClock) each boss last began winding one, by its instance id.
local windAt: { [number]: number } = {}
-- Until when (EnemyClock) each hanging boss is held on the spot it rose from, by its instance id: forever, until its
-- drop says when it has landed.
local hangUntil: { [number]: number } = {}
-- A spray's circles still to land, by its boss's instance id, in the order they do; and how many there have been.
type TSprayLanding = { At: number, Spot: Vector3 }
local sprays: { [number]: { TSprayLanding } } = {}
-- Each storm under way, by its boss's instance id: when its spray stops, and which of its beats still count (one given up,
-- OnSprayOver, goes by its new ones).
type TStormUp = { SprayEnd: number, Beats: number }
local storms: { [number]: TStormUp } = {}
local sprayCount = 0
-- When (EnemyClock) each boss last laid its sacs, by its instance id: the four are heard once.
local laidAt: { [number]: number } = {}
-- The sacs heard hatching lately (the rest left whole hatch together as a brood ends), so their going is not heard
-- popped as well.
type THatch = { At: number, Spot: Vector3 }
local hatches: { THatch } = {}

-- The bones whose turn the hurt rears it by (BossController.poseHurts): the thorax back off its front legs, head and
-- jaws thrown up, the abdomen swung down and away from the shots.
Spider.HURT_POSE = table.freeze({
	{ Bone = "Thorax", Pitch = -0.12, Yaw = 0.08, Lag = 0 },
	{ Bone = "Head", Pitch = -0.2, Yaw = 0.1, Lag = 0.05 },
	{ Bone = "Chelicera_L", Pitch = -0.35, Yaw = 0, Lag = 0.07 },
	{ Bone = "Chelicera_R", Pitch = -0.35, Yaw = 0, Lag = 0.07 },
	{ Bone = "Abdomen", Pitch = 0.16, Yaw = -0.12, Lag = 0.06 },
	{ Bone = "Tail", Pitch = 0.12, Yaw = -0.14, Lag = 0.12 },
})

local feetScratch: { Vector3 } = {}

-- ============================== Helpers ==============================

-- A spot in the body's frame (+X its left, +Z ahead) in the world, for the body at `from` facing `yaw`.
local function pointOf(from: Vector3, yaw: number, spot: Vector3): Vector3
	local c, s = math.cos(yaw), math.sin(yaw)
	return Vector3.new(from.X + spot.X * c + spot.Z * s, from.Y + spot.Y, from.Z - spot.X * s + spot.Z * c)
end

local function frameOf(boss: Types.TBoss): CFrame?
	return EnemiesController.GetCFrame(boss.InstanceId)
end

-- Its spinnerets (TEnemyBoss.Spinnerets), or its abdomen while the rig has no tail.
local function spinnerets(api: Types.TApi, boss: Types.TBoss): Vector3?
	local tail = api.BoneFrame(boss, "Tail")
	if not tail then return api.BonePosition(boss, "Abdomen") end
	return tail:PointToWorldSpace(boss.Kit.Spinnerets or Vector3.zero)
end

-- Its head, or over its middle while the rig is missing.
local function headOf(api: Types.TApi, boss: Types.TBoss): Vector3?
	local head = api.BonePosition(boss, "Head")
	if head then return head end
	local here = frameOf(boss)
	return if here then here.Position + UP * 6 else nil
end

-- ============================== Blades ==============================

-- The front blade on the side of `x` in the body's frame (+X its left): its root and its tip, or nil without the rig.
local function bladeEdge(api: Types.TApi, boss: Types.TBoss, x: number): (Vector3?, Vector3?)
	local side = if x > 0 then "L" else "R"
	return api.BonePosition(boss, `Tarsus1_{side}`), api.BonePosition(boss, `Tip1_{side}`)
end

-- Each blade's strike: a glint on its tip as it is cocked, its swing hung in the air, then the gash cut along its
-- line on the floor with its sparks and the shake, and the blade pulled out again; the whoosh builds into it. (The Red Queen's Haul
-- ends in it too: BossController/RedQueen.)
function Spider.Blades(
	api: Types.TApi,
	boss: Types.TBoss,
	attack: TData.TEnemyAttack,
	from: Vector3,
	yaw: number,
	tempo: number
)
	local strikes = attack.Strikes
	if not strikes then return end
	local now = TimeCore.EnemyClock
	local heard: { [number]: boolean } = {}
	for _, strike in strikes do
		local at = strike.At
		local to = strike.To
		local hit = pointOf(from, yaw, strike.From)
		local rake = if to then pointOf(from, yaw, to) else hit
		if not heard[at] then
			heard[at] = true
			api.Schedule(boss, now + at * tempo - spiderSounds.Lead("Whoosh"), function()
				spiderSounds.Play("Whoosh", headOf(api, boss) or hit, boss.InstanceId)
			end)
			api.Schedule(boss, now + at * tempo, function()
				spiderSounds.Play("BladeHit", hit, boss.InstanceId)
				api.Shake(hit, Tune.BLADE)
			end)
			api.Schedule(boss, now + (at + Tune.BLADE_STUCK) * tempo, function()
				spiderSounds.Play("BladeFree", floorUnder(rake) or rake, boss.InstanceId)
			end)
		end
		local x = strike.From.X
		api.Schedule(boss, now + (at - Tune.BLADE_GLINT) * tempo, function()
			local _, tip = bladeEdge(api, boss, x)
			if tip then spiderFx.Glint(tip) end
		end)
		api.Schedule(boss, now + (at - Tune.BLADE_SWING) * tempo, function()
			spiderFx.Swing(function()
				return bladeEdge(api, boss, x)
			end, Tune.BLADE_SWING * tempo, 1)
		end)
		api.Schedule(boss, now + at * tempo, function()
			local floorHit, normal, color = floorUnder(hit)
			local floorRake = floorUnder(rake)
			if floorHit then spiderFx.Cut(floorHit, floorRake or floorHit, normal, color) end
		end)
		api.Schedule(boss, now + (at + Tune.BLADE_STUCK) * tempo, function()
			local floorRake, normal, color = floorUnder(rake)
			if floorRake then spiderFx.Tick(floorRake, normal, color) end
		end)
	end
end

-- Each stab at its moment: its burst out to its circle, the floor cut and crowned round the hole.
local function stabs(
	api: Types.TApi,
	boss: Types.TBoss,
	attack: TData.TEnemyAttack,
	from: Vector3,
	yaw: number,
	tempo: number
)
	local strikes = attack.Strikes
	if not strikes then return end
	local now = TimeCore.EnemyClock
	spiderSounds.Play("Rear", headOf(api, boss) or from, boss.InstanceId)
	for _, strike in strikes do
		local spot = pointOf(from, yaw, strike.From)
		api.Schedule(boss, now + strike.At * tempo, function()
			local floor, normal, color = floorUnder(spot)
			if not floor then return end
			spiderFx.Stab(floor, normal, color)
			spiderSounds.Play("Stab", floor, boss.InstanceId)
			api.Shake(floor, Tune.STAB)
		end)
	end
end

-- ============================== The storm ==============================

-- One foot put down on the floor.
local function footDown(api: Types.TApi, boss: Types.TBoss, leg: string)
	local tip = api.BonePosition(boss, `Tip{leg}`)
	if not tip then return end
	local floor, normal, color = floorUnder(tip)
	if not floor then return end
	spiderFx.Tick(floor, normal, color)
	spiderSounds.Play("Step", floor, boss.InstanceId)
end

-- The end of a storm, `at` being when a second of its clip is: the spray spent, the front blades fall, it lands on them and
-- steps each foot home.
local function comeDown(
	api: Types.TApi,
	boss: Types.TBoss,
	from: Vector3,
	tempo: number,
	at: (seconds: number, run: () -> ()) -> ()
)
	local id = boss.InstanceId
	at(STORM.SPRAY_END, function()
		sprays[id] = nil
		local tip = spinnerets(api, boss)
		if tip then spiderFx.Snap(tip) end
		spiderSounds.Play("Spent", headOf(api, boss) or from, id)
	end)
	-- The whoosh builds into the landing (spiderSounds.Lead).
	at(math.max(STORM.LAND - spiderSounds.Lead("Whoosh") / tempo, STORM.FALL), function()
		spiderSounds.Play("Whoosh", headOf(api, boss) or from, id)
	end)
	at(STORM.FALL, function()
		for _, leg in STORM.RAISED do
			spiderFx.Swing(function()
				return api.BonePosition(boss, `Tarsus{leg}`), api.BonePosition(boss, `Tip{leg}`)
			end, (STORM.LAND - STORM.FALL) * tempo, Tune.LEAP_STREAK)
		end
	end)
	at(STORM.LAND, function()
		local feet = {}
		for _, leg in STORM.RAISED do
			local tip = api.BonePosition(boss, `Tip{leg}`)
			if tip then feet[#feet + 1] = tip end
		end
		local left, right = feet[1], feet[2]
		local floor, normal, color = floorUnder(if left and right then left:Lerp(right, 0.5) else from)
		if not floor then return end
		spiderFx.Slam(floor, normal, color, Tune.STORM_LAND_SIZE, feet)
		spiderSounds.Play("Land", floor, id)
		api.Shake(floor, Tune.LAND, Tune.STORM_LAND_SIZE)
	end)
	for leg, seconds in STORM.HOME do
		at(seconds, function()
			footDown(api, boss, leg)
		end)
	end
end

-- Its Web Storm (clip seconds `tempo` times as long): braced and reared, silk gathering as the abdomen swings under,
-- then the spray for as long as the clip sweeps it, thrown at each circle the server lays as it comes (OnSpray), its
-- core flushing on every heave; spent, its front blades fall and it lands on them.
local function storm(api: Types.TApi, boss: Types.TBoss, from: Vector3, tempo: number)
	local now = TimeCore.EnemyClock
	local id = boss.InstanceId
	local landings: { TSprayLanding } = {}
	local up: TStormUp = { SprayEnd = now + STORM.SPRAY_END * tempo, Beats = 1 }
	storms[id] = up
	local function at(seconds: number, run: () -> ())
		api.Schedule(boss, now + seconds * tempo, function()
			if storms[id] == up and up.Beats == 1 then run() end
		end)
	end
	-- Its spinnerets and the way the spray leaves them: at the circle its silk reaches next, or where the abdomen's
	-- tip points while there is none; nil once the spray is over.
	sprays[id] = landings
	local function aim(): (Vector3?, Vector3?)
		local tail = api.BoneFrame(boss, "Tail")
		local tip = spinnerets(api, boss)
		local clock = TimeCore.EnemyClock
		if not tail or not tip or clock >= up.SprayEnd or sprays[id] ~= landings then return nil, nil end
		while landings[1] and landings[1].At < clock + Tune.STORM_FLIGHT do
			table.remove(landings, 1)
		end
		local upcoming = landings[1]
		local way = if upcoming then upcoming.Spot - tip else tip - tail.Position
		return tip, if way.Magnitude > 1e-3 then way.Unit else nil
	end

	spiderSounds.Play("Crouch", headOf(api, boss) or from, id)
	for leg, seconds in STORM.BRACE do
		at(seconds, function()
			footDown(api, boss, leg)
		end)
	end
	at(STORM.REAR, function()
		spiderSounds.Play("Rear", headOf(api, boss) or from, id)
		api.Shake(from, Tune.TAKEOFF)
		local floor, normal, color = floorUnder(from)
		if floor then spiderFx.Kick(floor, normal, color) end
	end)
	at(STORM.GATHER, function()
		spiderSounds.Play("Gather", spinnerets(api, boss) or from, id)
		spiderFx.Charge(function()
			return spinnerets(api, boss)
		end, (STORM.SPRAY - STORM.GATHER) * tempo)
	end)

	at(STORM.SPRAY, function()
		local tip, way = aim()
		if not tip or not way then return end
		api.Shake(tip, Tune.STAB)
		spiderFx.Spit(tip, tip + way)
		spiderFx.Storm(aim, (STORM.SPRAY_END - STORM.SPRAY) * tempo)
	end)
	for heave = STORM.SPRAY, STORM.SPRAY_END - 0.01, STORM.HEAVE do
		at(heave, function()
			local core = api.BonePosition(boss, "Abdomen")
			if not core then return end
			spiderFx.Flare(core)
			api.Shake(core, Tune.STORM_SHAKE)
			spiderSounds.Play("Spray", core, id)
		end)
	end
	comeDown(api, boss, from, tempo, at)
end

-- The storm given up: its clip goes on from its last heave, blended out of wherever its sweep had it, the spray thinning out
-- under it (what is in the air lands), and it falls back onto its front feet as after a whole one.
function Spider.OnSprayOver(api: Types.TApi, boss: Types.TBoss, from: Vector3, tempo: number)
	local id = boss.InstanceId
	local now = TimeCore.EnemyClock
	local up: TStormUp = storms[id] or { SprayEnd = 0, Beats = 1 }
	storms[id] = up
	up.Beats += 1
	local beats = up.Beats
	local dry = (STORM.SPRAY_END - STORM.OVER) * tempo
	up.SprayEnd = now + dry
	spiderFx.StormRunsDry(dry)
	local track =
		EnemiesController.PlayClip(id, "WebStorm", { Fade = 0.12, Blend = Tune.STORM_OVER_BLEND, Speed = 1 / tempo })
	if track then track.TimePosition = STORM.OVER end
	comeDown(api, boss, from, tempo, function(seconds: number, run: () -> ())
		api.Schedule(boss, now + (seconds - STORM.OVER) * tempo, function()
			if storms[id] == up and up.Beats == beats then run() end
		end)
	end)
end

-- ============================== The brood ==============================

-- Up its line: shot into the sky from its spinnerets at BroodShoot, the line held until its drop lets go, the hang
-- looping on from the end of the rise.
local function rise(api: Types.TApi, boss: Types.TBoss, from: Vector3)
	local kit = boss.Kit
	local id = boss.InstanceId
	local now = TimeCore.EnemyClock
	-- The server streams no position while it hangs (out of reach, Tags.Submerged), so it is held where it rose until
	-- its drop has landed: let go, a second later it was read as stale and parked, and the hang's clip then walked
	-- its root to the middle of the map.
	local held = frameOf(boss) or CFrame.new(from)
	hangUntil[id] = math.huge
	EnemiesController.Drive(id, function(clock: number): CFrame?
		if not boss.IsDead and clock < (hangUntil[id] or 0) then return held end
		hangUntil[id] = nil
		return nil
	end)
	local shootAt = now + (kit.BroodShoot or 0.55)
	api.Schedule(boss, shootAt, function()
		local here = frameOf(boss)
		local base = spinnerets(api, boss) or from
		spiderSounds.Play("Shoot", base, boss.InstanceId)
		api.Shake(base, Tune.STAB)
		spiderFx.Spit(base, base + UP)
		boss.IsThreaded = true
		local threadAt = if here and kit.BroodThread then here:PointToWorldSpace(kit.BroodThread) else base
		local sky = threadAt + UP * spiderFx.THREAD_SKY
		spiderFx.Thread(function()
			if not boss.IsThreaded then return nil, nil end
			local body = spinnerets(api, boss)
			if not body then return nil, nil end
			-- Shot up out of the spinnerets, then held where it caught.
			local reach = (TimeCore.EnemyClock - shootAt) * Tune.SHOOT_SPEED
			local top = (sky - body).Magnitude
			return if reach >= top then sky else body + (sky - body).Unit * reach, body
		end)
	end)
	-- Hauled off the floor.
	api.Schedule(boss, now + (kit.BroodUp or 1.1), function()
		local floor, normal, color = floorUnder(from)
		if floor then spiderFx.Kick(floor, normal, color) end
		spiderSounds.Play("Haul", api.BonePosition(boss, "Thorax") or from, id)
	end)
	local hangAt = now + (kit.BroodRiseLength or 2.4)
	api.Schedule(boss, hangAt, function()
		if boss.IsThreaded then EnemiesController.PlayClip(id, "BroodHang", { Fade = 0.1, IsLooped = true }) end
	end)
	-- Its head turned to look once a loop of the hang, for as long as it hangs.
	local function look(at: number)
		api.Schedule(boss, at, function()
			if not boss.IsThreaded then return end
			-- A web being wound and thrown moves its head its own way (BroodWeb over the hang).
			local wound = windAt[id]
			local isCasting = wound ~= nil and at >= wound and at < wound + WEB.LENGTH
			local head = headOf(api, boss)
			if head and not isCasting then spiderSounds.Play("Look", head, id) end
			look(at + Tune.HANG_LENGTH)
		end)
	end
	look(hangAt + Tune.HANG_LOOK)
end

-- ============================== Moves ==============================

-- One of its attacks begun (its clip already playing, BossController): what each clip throws, when.
function Spider.OnAttack(
	api: Types.TApi,
	boss: Types.TBoss,
	attack: TData.TEnemyAttack,
	from: Vector3,
	yaw: number,
	tempo: number
)
	local name = attack.AnimationName
	local now = TimeCore.EnemyClock
	if name == "ScytheCross" or name == "ScytheFlurry" then
		spiderSounds.Play("Rear", headOf(api, boss) or from, boss.InstanceId)
		Spider.Blades(api, boss, attack, from, yaw, tempo)
	elseif name == "Impale" or name == "Impale2" then
		stabs(api, boss, attack, from, yaw, tempo)
	elseif name == "WebStorm" then
		storm(api, boss, from, tempo)
	elseif attack.Kind == "Pounce" then
		api.Schedule(boss, now + Tune.CROUCH_AT * tempo, function()
			spiderSounds.Play("Crouch", headOf(api, boss) or from, boss.InstanceId)
			local floor, normal, color = floorUnder(from)
			if floor then spiderFx.Gather(floor, normal, color) end
		end)
	elseif attack.IsVolley then
		spiderSounds.Play("Gather", spinnerets(api, boss) or from, boss.InstanceId)
		local beats = attack.Beats
		local last = if beats then beats[#beats] else attack.Delay
		api.Schedule(boss, now + Tune.CHARGE_AT * tempo, function()
			spiderFx.Charge(function()
				return spinnerets(api, boss)
			end, (last - Tune.CHARGE_AT) * tempo)
		end)
	elseif attack.Kind == "Brood" then
		rise(api, boss, from)
	end
end

-- It broke off the move it was in: no spray of it is still to be aimed.
function Spider.BreakOff(boss: Types.TBoss)
	sprays[boss.InstanceId] = nil
	storms[boss.InstanceId] = nil
end

-- Where each of its eight blades is, for the cuts a landing throws out of them.
local function feetOf(api: Types.TApi, boss: Types.TBoss): { Vector3 }
	local feet = {}
	for pair = 1, 4 do
		for _, side in LEG_SIDES do
			local tip = api.BonePosition(boss, `Tip{pair}_{side}`)
			if tip then feet[#feet + 1] = tip end
		end
	end

	return feet
end

-- Off the floor at `from`, onto `to` in `seconds`, on the server's arc, its front blades streaking; down with its
-- shock out to the pounce's circle, a cut out of every foot and the hardest shake of its moves.
function Spider.OnLeap(
	api: Types.TApi,
	boss: Types.TBoss,
	attack: TData.TEnemyAttack,
	from: Vector3,
	to: Vector3,
	seconds: number
)
	local id = boss.InstanceId
	local startedAt = TimeCore.EnemyClock
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local yaw = if flat.Magnitude > 1e-3 then math.atan2(flat.X, flat.Z) else 0
	EnemiesController.StopClip(id, "PounceCrouch", 0.05)
	-- One clip for the whole flight, played over this leap's seconds: its push, its gathering at the top and its
	-- reach for the floor sit on the arc however far it goes. Looped, a pose cycled in the air read as standing on it.
	local flight = (boss.Kit.PounceFlightLength or 1) / math.max(seconds, 0.05)
	EnemiesController.PlayClip(id, "PounceAir", { Fade = 0.08, Speed = flight })
	-- No floor under the flight: its legs would reach down for the one it left.
	local legs = EnemiesController.GetLegs(id)
	if legs then spiderLegs.Fly(legs, seconds) end
	EnemiesController.Drive(id, function(now: number): CFrame?
		local flown = now - startedAt
		if flown >= seconds + Tune.LAND_HOLD then return nil end
		local at = BossesCore.LeapPoint(from :: any, to :: any, math.min(flown / seconds, 1)) :: any
		return CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	end)

	local floor, normal, color = floorUnder(from)
	if floor then spiderFx.Kick(floor, normal, color) end
	spiderSounds.Play("Leap", from, boss.InstanceId)
	api.Shake(from, Tune.TAKEOFF)
	local chopAt = seconds * (1 - Tune.LEAP_CHOP)
	for _, x in BLADES do
		local function edge(): (Vector3?, Vector3?)
			return bladeEdge(api, boss, x)
		end
		spiderFx.Swing(edge, chopAt, Tune.LEAP_STREAK)
		api.Schedule(boss, startedAt + chopAt, function()
			spiderFx.Swing(edge, seconds - chopAt, 1)
		end)
	end

	api.Schedule(boss, startedAt + seconds, function()
		EnemiesController.StopClip(id, "PounceAir", 0)
		EnemiesController.PlayClip(id, "PounceLand", { Fade = 0.05 })
		local landing, landNormal, landColor = floorUnder(to)
		local at = landing or to
		spiderSounds.Play("Land", at, boss.InstanceId)
		api.Shake(at, Tune.LAND)
		if not landing then return end
		local size = (attack.Radius or spiderFx.SLAM_RADIUS) / spiderFx.SLAM_RADIUS
		spiderFx.Slam(landing, landNormal, landColor, size, feetOf(api, boss))
	end)
	api.Schedule(boss, startedAt + seconds + Tune.RISE_AFTER, function()
		spiderSounds.Play("Rise", api.BonePosition(boss, "Thorax") or to, boss.InstanceId)
	end)
end

-- Its brood over: the hang let go so the drop lands on its belly at `to` in `seconds`, the line snapping as it
-- falls, its shock out past the pounce's, then dazed.
function Spider.OnDrop(api: Types.TApi, boss: Types.TBoss, to: Vector3, seconds: number)
	local kit = boss.Kit
	local id = boss.InstanceId
	local now = TimeCore.EnemyClock
	local land = kit.BroodLand or 0.66
	if hangUntil[id] then hangUntil[id] = now + seconds + Tune.LAND_HOLD end
	api.Schedule(boss, now + math.max(seconds - land, 0), function()
		EnemiesController.StopClip(id, "BroodHang", 0.05)
		EnemiesController.StopClip(id, "BroodRise", 0.05)
		EnemiesController.PlayClip(id, "BroodDrop", { Fade = 0.08 })
		local base = spinnerets(api, boss)
		boss.IsThreaded = false
		if base then
			spiderFx.Snap(base)
			spiderSounds.Play("ThreadSnap", base, boss.InstanceId)
		end
		spiderSounds.Play("Drop", to, boss.InstanceId)
	end)

	api.Schedule(boss, now + seconds, function()
		local floor, normal, color = floorUnder(to)
		local at = floor or to
		spiderSounds.Play("Thud", at, boss.InstanceId)
		spiderSounds.Play("Daze", headOf(api, boss) or at, boss.InstanceId)
		api.Shake(at, Tune.DROP)
		if floor then spiderFx.Slam(floor, normal, color, Tune.DROP_SIZE) end
		local dazed = (kit.BroodDropLength or 2.8) - land + BossesCore.BROOD_DAZE
		spiderFx.Daze(function()
			return headOf(api, boss)
		end, dazed)
	end)
end

-- A sac at `at` burst and its young came out. `isPopped`: the players shot it open, so its pop (OnSacGone) is the
-- burst and the sound, and what is drawn here is only its young spilling out through it.
function Spider.OnHatch(api: Types.TApi, at: Vector3, isPopped: boolean)
	spiderFx.Hatch(at, isPopped)
	api.Shake(at, Tune.HATCH)
	if isPopped then return end
	spiderSounds.Play("Hatch", at)
	hatches[#hatches + 1] = { At = TimeCore.EnemyClock, Spot = at }
end

-- How long a sac's line takes from its body to the sac (BossController draws it).
Spider.LAY_SECONDS = Tune.LAY_SECONDS

-- A sac laid: silk shot from its body at the sac's spot, the sac kept out of sight until the line reaches it, then
-- there with a splat, its strings shot out and pinned to the floor round it.
function Spider.OnSacLaid(api: Types.TApi, boss: Types.TBoss, guardId: number)
	EnemiesController.Hide(guardId, true)
	local body = api.BonePosition(boss, "Thorax")
	local sac = EnemiesController.GetCFrame(guardId)
	-- Laid together, so heard once for them all.
	local id = boss.InstanceId
	local isHeard = TimeCore.EnemyClock - (laidAt[id] or -math.huge) > Tune.LAY_SECONDS
	if isHeard then laidAt[id] = TimeCore.EnemyClock end
	if body and sac then
		spiderFx.Spit(body, sac.Position)
		if isHeard then spiderSounds.Play("SacSpit", body, id) end
	end

	-- On the game's clock, not its timeline: its death clears that, and the sac must not stay unseen.
	api.Later(Tune.LAY_SECONDS, function()
		EnemiesController.Hide(guardId, false)
		local here = EnemiesController.GetCFrame(guardId)
		if not here then return end
		local floor, normal = floorUnder(here.Position)
		if not floor then return end
		spiderFx.Splat(floor, normal)
		spiderFx.Anchors(guardId, floor)
		if isHeard then spiderSounds.Play("SacLand", floor, id) end
		api.Shake(floor, Tune.GLOB)
	end)
end

-- A sac gone: popped by the players, or hatched.
function Spider.OnSacGone(guardId: number, at: Vector3)
	spiderFx.SacGone(guardId)
	spiderFx.Pop(at)
	-- Its hatch comes first (the server sends the sacs left after it), and is the sound of that one going.
	local now = TimeCore.EnemyClock
	local isHatched = false
	for i = #hatches, 1, -1 do
		local hatch = hatches[i]
		if now - hatch.At >= Tune.HATCH_RECENT then
			table.remove(hatches, i)
		elseif ((hatch.Spot - at) * FLAT).Magnitude < Tune.HATCH_NEAR then
			isHatched = true
		end
	end
	if not isHatched then spiderSounds.Play("SacPop", at) end
end

-- One circle of its spray, laid by the server on `to` and landing in `seconds`: the spray is thrown at each in turn
-- (storm's aim) and splashes there as it lands.
function Spider.OnSpray(api: Types.TApi, boss: Types.TBoss, to: Vector3, seconds: number)
	local landings = sprays[boss.InstanceId]
	if not landings then return end
	local landsAt = TimeCore.EnemyClock + seconds
	landings[#landings + 1] = { At = landsAt, Spot = to }
	sprayCount += 1
	local isHeard = sprayCount % Tune.STORM_SOUND_EVERY == 0
	api.Schedule(boss, landsAt, function()
		local floor, normal = floorUnder(to)
		if not floor then return end
		spiderFx.Splat(floor, normal)
		if isHeard then spiderSounds.Play("SprayLand", floor, boss.InstanceId) end
	end)
end

-- Its Brood's web begun on its line, thrown in `seconds` as its warning shows (EBossMoves.WebWind): its BroodWeb clip
-- over the hang (a priority above it, so the hang carries on under it and takes back over as it ends), the silk
-- wound into a ball between its front blades, which OnGlob throws, and its line jerked as its legs fly open after.
function Spider.OnWebWind(api: Types.TApi, boss: Types.TBoss, seconds: number)
	local id = boss.InstanceId
	local now = TimeCore.EnemyClock
	local throwAt = now + seconds
	casts[id] = throwAt
	windAt[id] = now
	EnemiesController.PlayClip(id, "BroodWeb", { Fade = 0.1, Priority = Enum.AnimationPriority.Action2 })
	api.Schedule(boss, now + WEB.SPIN, function()
		local left, right = api.BonePosition(boss, "Tip1_L"), api.BonePosition(boss, "Tip1_R")
		if left and right then spiderSounds.Play("Wind", left:Lerp(right, 0.5), id) end
		spiderFx.Wind(function()
			-- Never thrown (its brood ended first): the ball is not left in its blades.
			if not boss.IsThreaded or TimeCore.EnemyClock > throwAt + WEB.LATE then return nil, nil end
			return api.BonePosition(boss, "Tip1_L"), api.BonePosition(boss, "Tip1_R")
		end, WEB.WOUND - WEB.SPIN, WEB.BALL)
	end)
	api.Schedule(boss, now + WEB.TOP, function()
		spiderFx.Taut(nil, WEB.JERK)
		local base = spinnerets(api, boss)
		if base then spiderSounds.Play("Taut", base, id) end
	end)
end

-- One of a Brood's webs off its line onto `to`, landing in `seconds` as its warning resolves: the ball it wound
-- (OnWebWind) thrown from between its front blades as a net, in the air the warning's whole length; with none wound,
-- out of its spinnerets a glob's flight before it lands. It lands over its whole circle and leaves its sticky middle.
local function castWeb(
	api: Types.TApi,
	boss: Types.TBoss,
	attack: TData.TEnemyAttack,
	web: TData.TEnemyWeb,
	to: Vector3,
	seconds: number,
	patchScale: number
)
	local id = boss.InstanceId
	local now = TimeCore.EnemyClock
	local throwAt = casts[id]
	local isWound = throwAt ~= nil and math.abs(throwAt - now) <= WEB.LATE
	casts[id] = nil
	local flight = if isWound then seconds else math.min(attack.Flight or 0.8, seconds)
	api.Schedule(boss, now + seconds - flight, function()
		local left, right = api.BonePosition(boss, "Tip1_L"), api.BonePosition(boss, "Tip1_R")
		local from = if isWound and left and right then left:Lerp(right, 0.5) else spinnerets(api, boss) or to + UP * 14
		spiderSounds.Play("Cast", from, id)
		spiderFx.Cast(from, to, flight, web.Radius, function(landed: Vector3)
			local floor, normal = floorUnder(landed)
			local at = floor or landed
			spiderFx.Splat(at, normal, web.Radius / Tune.SPLAT_RADIUS)
			spiderSounds.Play("WebLand", at, id)
			api.Shake(at, Tune.WEB)
			if floor and attack.PatchRadius and attack.PatchSeconds then
				spiderFx.Patch(floor, normal, attack.PatchRadius, attack.PatchSeconds * patchScale)
			end
		end)
	end)
end

-- The character `characterId` caught in the middle of a web, held there for `seconds` (the server's word, to
-- everybody; the hold itself is the body's own client's, TimeController): thread whipped round its legs, guy-lines
-- out to the floor round it.
function Spider.OnCaught(characterId: number, seconds: number)
	local entity = getCharacterEntityFromInstanceId(characterId)
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	if not root then return end
	local character = root.Parent
	if not character then return end
	local limbs: spiderFx.TLimbs = {
		Torso = character:FindFirstChild("Torso") :: BasePart?,
		LeftArm = character:FindFirstChild("Left Arm") :: BasePart?,
		RightArm = character:FindFirstChild("Right Arm") :: BasePart?,
		LeftLeg = character:FindFirstChild("Left Leg") :: BasePart?,
		RightLeg = character:FindFirstChild("Right Leg") :: BasePart?,
	}
	spiderFx.Bind(characterId, function(): CFrame?
		return if root.Parent then root.CFrame else nil
	end, seconds, limbs)
	-- Heard by the one it holds (the hold is their client's).
	if entity and getPlayerFromCharacterEntity(entity) == Players.LocalPlayer then
		spiderSounds.Play("Bind", root.Position)
	end
end

-- One glob of a volley, spat at its beat off the raised abdomen, or one of a brood's webs off its line, landing on
-- `to` as the warning there resolves and leaving its sticky patch, which lasts `patchScale` times its PatchSeconds.
function Spider.OnGlob(
	api: Types.TApi,
	boss: Types.TBoss,
	attack: TData.TEnemyAttack,
	to: Vector3,
	seconds: number,
	patchScale: number
)
	local web = attack.Web
	if web then
		castWeb(api, boss, attack, web, to, seconds, patchScale)
		return
	end

	local flight = attack.Flight or 0.8
	local startedAt = TimeCore.EnemyClock + math.max(seconds - flight, 0)
	api.Schedule(boss, startedAt, function()
		local from = spinnerets(api, boss) or to + UP * 14
		spiderSounds.Play("Spit", from, boss.InstanceId)
		local way = to - from
		spiderFx.Spit(from, from + way * Tune.SPIT_AHEAD + UP * (way.Magnitude * Tune.SPIT_UP))
		spiderFx.Glob(from, to, flight, function(landed: Vector3)
			local floor, normal = floorUnder(landed)
			local at = floor or landed
			spiderFx.Splat(at, normal)
			spiderSounds.Play("GlobLand", at, boss.InstanceId)
			api.Shake(at, Tune.GLOB)
			if floor and attack.PatchRadius and attack.PatchSeconds then
				spiderFx.Patch(floor, normal, attack.PatchRadius, attack.PatchSeconds * patchScale)
			end
		end)
	end)
end

-- A frame of it: its thread built ahead, and a tick for every blade its IK puts down. The red Queen's is built by her own step, in
-- her red: from here, through her entrance, her 900 threads were turned white and back.
function Spider.Step(api: Types.TApi, boss: Types.TBoss)
	if not boss.Kit.Swings then spiderFx.Warm() end
	local legs = EnemiesController.GetLegs(boss.InstanceId)
	if not legs or legs.Landings == boss.LegLandings then return end
	boss.LegLandings = legs.Landings
	if legs.Weight < 0.5 then return end
	local feet = spiderLegs.FeetOf(legs, legs.LandedGroup, feetScratch)
	for _, foot in feet do
		local floor, normal, color = floorUnder(foot)
		if floor then spiderFx.Tick(floor, normal, color) end
	end
	local here = frameOf(boss)
	if not here then return end
	api.Shake(here.Position, Tune.STEP)
	if legs.Landings % Tune.STEP_SOUND_EVERY == 0 then spiderSounds.Play("Step", here.Position, boss.InstanceId) end
end

-- Killed where it stood (`last`), the blow at `chest`: bone and steel off it, its core leaking as it staggers and
-- sinks, a puff as its belly reaches the floor, then it comes apart `down` seconds in and its soul leaves the pile.
function Spider.OnDeath(api: Types.TApi, last: CFrame, chest: Vector3, down: number)
	spiderFx.Shatter(chest)
	local diedAt = TimeCore.GameClock
	spiderFx.Bleed(function()
		local elapsed = TimeCore.GameClock - diedAt
		local sunk = math.clamp((elapsed - Tune.DEATH_SINK_FROM) / (Tune.DEATH_BELLY_DOWN - Tune.DEATH_SINK_FROM), 0, 1)
		local height = Tune.DEATH_CORE_UP + (Tune.DEATH_CORE_DOWN - Tune.DEATH_CORE_UP) * sunk
		return last:PointToWorldSpace(Vector3.new(0, height, Tune.DEATH_CORE_BACK))
	end, down)
	api.Later(Tune.DEATH_BELLY_DOWN, function()
		local floor, normal, color = floorUnder(last.Position)
		if floor then spiderFx.Kick(floor, normal, color) end
		spiderSounds.Play("Thud", floor or last.Position)
	end)
	api.Later(Tune.DEATH_THROES, function()
		spiderSounds.Play("Throes", last:PointToWorldSpace(Vector3.new(0, Tune.DEATH_CORE_DOWN, 0)))
	end)
	api.Later(down, function()
		local floor, normal, color = floorUnder(last.Position)
		if floor then spiderFx.Fall(floor, normal, color, last, Tune.SOUL_SECONDS) end
	end)
end

return Spider
