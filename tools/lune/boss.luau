-- Headless check of a boss's moves (PlanBosses.md, "Every warning is a dodge"): for each, how much reaction its worst
-- spot leaves a player who looks, how often one who does not (standing, or running on) is hit, and what it costs
-- against a player's health. Moves are made as BossService makes them: a close slam only where it would land on its
-- target (wouldHit, a front one turned onto them), a pounce and a glob Lead of the way to where they run, the brood's
-- drop round where it hung, the Crystal T-Rex's own moves as his module makes them (crystalRex), and the webs it throws from its line: BroodWeb's whole circle, which hurts, and
-- BroodWebHold's middle, which holds (TEnemyWeb). One player on flat open ground, running at a fixed speed in a straight line after their
-- reaction plus ping (the best of DIRECTIONS ways out). Charges, dives and rings are not measured here.
-- Last, how much it throws (its pace): its moves drawn as BossService's think draws them, round a player who stands near it
-- or far off, the moves a minute and the damage a minute they cost a player who dodges none. Two bosses are compared by
-- it (Balance.md section 8). Its goal-changer, its walk and what its summons do are not in it.
-- Run from the repo root:
--   lune run tools/lune/boss.luau "$PWD" "<Boss Name>" [overrides.luau]
-- The Red Queen's EggBurst is a lane of her swing, HaulWeb the
-- web she pulls under whoever wades in it at its slow, HaulCross her blades on whoever she has just let go of.
-- `overrides.luau` returns { [AnimationName] = { field = value } }, to try numbers before they go into Data/Enemies; its
-- Boss entry is the kit's (TempoStart...).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

-- The Crystal T-Rex's and the Red Queen's own moves are their modules' (Tune): only its numbers are read, no service of it
-- runs.
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function() end)
for _, name in { "CharacterService", "DefenseService", "EnemiesService", "EnemyAttacksService" } do
	H.Stub("ServerScriptService/Server/Services/" .. name, {})
end
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local RexTune = H.require("ServerScriptService/Server/Utils/crystalRex").Tune
local redQueen = H.require("ServerScriptService/Server/Utils/redQueen")
local BossesCore = H.require("ReplicatedStorage/Shared/Core/BossesCore")
local TelegraphCore = H.require("ReplicatedStorage/Shared/Core/TelegraphCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local healthUpgrades = H.require("ReplicatedStorage/Shared/Utils/healthUpgrades")

-- The Game place's CharacterWalkSpeed, and the warning's half round trip plus the dodge's.
local SPEED = 22
local PING = 0.1
local REACTIONS = { 0.3, 0.4 }
-- Health shares the tempo is read at: full, and near death.
local SHARES = { 1, 0.05 }
local DIRECTIONS = 72
local GRID = 0.75
local LANE_SLICE = 4
local HEADINGS = 16
-- What a web leaves of a player's speed (TimeController's WEB_SLOW).
local WEB_SLOW = 0.45
local WAVES = { 20, 40, 60 }
local VOLLEY_SEEDS = 24
-- Kept in step with CharacterService's Tune.HURT_WINDOW_SECONDS and BossService's Tune.
local HURT_WINDOW = 0.35
local STRIKE_TURN = 0.55
local POUNCE_FLIGHT = { 0.55, 1.4 }
local LEAD_MAX = 30
local STILL_SPEED = 4
local SPINE_FLICK = 10
local SPINE_SCATTER = { 6, 13 }
local SPINE_STAGGER = 0.08
local REST = 0.35
local THINK_SECONDS = 0.1
local FRESH_WEIGHT = 2
local FRESH_SECONDS = 20
local REPEAT_SHARE = 0.25
local RUN_TEMPO_POWER = 0.5
local MIN_UNDER = 0.6
local CHAIN_POUNCE_AFTER = 0.9
-- The pace: seconds of fight at each health share, and where the player stands (studs off, every side of it near, in
-- front of it far off).
local PACE_SECONDS = 1500
local PACE_SHARES = { 1, 0.75, 0.5, 0.25, 0.05 }
local PACE_SPOTS = {
	{ Name = "near", From = 8, To = 20, Arc = math.pi },
	{ Name = "far", From = 30, To = 60, Arc = 0 },
}

local ROW = "%-14s %-5s %-11s %-14s %-12s %-12s %-9s %s"

-- A shape a move lands, in seconds from the move's start, and when its warning shows.
type THit = { At: number, Shown: number, Kind: number, Size: number, Width: number, Center: vector, Yaw: number }
-- One case a move is measured on: a player's feet, how they are moving, and what the move lands round them.
type TCase = { Feet: vector, Velocity: vector, Hits: { THit } }

local function flat(x: number, z: number): vector
	return vector.create(x, 0, z)
end

-- Velocities at SPEED round the compass, for the ways out and the runners.
local function compass(count: number): { vector }
	local out = table.create(count)
	for i = 1, count do
		local angle = i / count * 2 * math.pi
		out[i] = flat(math.sin(angle), math.cos(angle)) * SPEED
	end
	return out
end

local WAYS_OUT = compass(DIRECTIONS)
local RUNS = compass(HEADINGS)
-- A target standing, then running each way.
local MOTIONS = { vector.zero, table.unpack(RUNS) }

local bossName = process.args[2]
assert(bossName, 'usage: lune run tools/lune/boss.luau "$PWD" "<Boss Name>" [overrides.luau]')
local overrides = {}
if process.args[3] then overrides = luau.load(luau.compile(fs.readFile(process.args[3])))() end

local data
for _, enemy in DataCore.Enemies.All do
	if enemy.Name == bossName then data = enemy end
end
assert(data and data.Boss, "no boss named " .. bossName)
local kit = table.clone(data.Boss)
for field, value in overrides.Boss or {} do
	kit[field] = value
end

local function attackOf(raw)
	local attack = table.clone(raw)
	for field, value in overrides[raw.AnimationName or ""] or {} do
		attack[field] = value
	end
	return attack
end

local function newHit(attack, at: number, shown: number, center: vector, yaw: number, size: number?): THit
	local kind, shapeSize, width = TelegraphCore.ShapeOf(attack)
	return { At = at, Shown = shown, Kind = kind, Size = size or shapeSize, Width = width, Center = center, Yaw = yaw }
end

local function isIn(hit: THit, point: vector): boolean
	local x, z = TelegraphCore.ToLocal(hit.Center, hit.Yaw, point)
	return TelegraphCore.Distance(hit.Kind, hit.Size, hit.Width, x, z) <= 0
end

-- A spot in the body's frame (+X its left, +Z ahead) for the body at the origin facing `yaw` (BossService.strikePoint).
local function strikePoint(yaw: number, spot: Vector3): vector
	local c, s = math.cos(yaw), math.sin(yaw)
	return flat(spot.X * c + spot.Z * s, -spot.X * s + spot.Z * c)
end

-- Every shape a slam made at `yaw` lands on a target `distance` away (BossService.startSlam; a spray's Reach is
-- taken where they stood as the move began).
local function slamHits(attack, yaw: number, tempo: number, distance: number): { THit }
	local hits = {}
	if attack.Strikes then
		for i, strike in attack.Strikes do
			local at = strike.At * tempo
			local shown = math.max(at - attack.Delay * tempo, 0)
			local from = strikePoint(yaw, BossesCore.ReachedSpot(attack, strike.From, distance))
			if not strike.To then
				hits[i] = newHit(attack, at, shown, from, 0)
				continue
			end
			local along = strikePoint(yaw, strike.To) - from
			hits[i] =
				newHit(attack, at, shown, from, math.atan2(along.x, along.z), math.max(vector.magnitude(along), 1))
		end
		return hits
	end

	local shapeYaw = if attack.Facing == "Behind" then yaw + math.pi else yaw
	local beats = attack.Beats
	if not beats then return { newHit(attack, attack.Delay * tempo, 0, vector.zero, shapeYaw) } end
	-- Each beat's circle shows from the blow before it.
	for i, beat in beats do
		local shown = if i == 1 then 0 else beats[i - 1] * tempo
		hits[i] = newHit(attack, beat * tempo, shown, vector.zero, shapeYaw)
	end
	return hits
end

-- The yaw the slam is made at on a target at `feet` round a body facing +Z, nil when it is not made
-- (BossService.aimedYaw): a front one turned onto them, a strike's middle laid on them.
local function slamYaw(attack, feet: vector): number?
	if attack.Facing ~= "Front" then
		for _, hit in slamHits(attack, 0, 1, vector.magnitude(feet)) do
			if isIn(hit, feet) then return 0 end
		end
		return nil
	end

	if BossesCore.Facing(kit, vector.zero, 0, feet) ~= "Front" then return nil end
	local aim = math.atan2(feet.x, feet.z)
	local strikes = attack.Strikes
	if not strikes then return if isIn(slamHits(attack, aim, 1, 0)[1], feet) then aim else nil end

	local distance = vector.magnitude(feet)
	for i, strike in strikes do
		local turned = aim + math.clamp(BossesCore.StrikeTurn(strike, distance), -STRIKE_TURN, STRIKE_TURN)
		if isIn(slamHits(attack, turned, 1, distance)[i], feet) then return turned end
	end
	return nil
end

-- Whether a player moving at `velocity` from `feet`, and from `moveAt` on running along `run` instead, is caught by
-- any of `hits`. No `run`: they never turn.
local function isCaught(hits: { THit }, feet: vector, velocity: vector, moveAt: number, run: vector?): boolean
	for _, hit in hits do
		local t = hit.At
		local at = if run and t > moveAt then feet + velocity * moveAt + run * (t - moveAt) else feet + velocity * t
		if isIn(hit, at) then return true end
	end
	return false
end

-- Whether some straight way out clears every hit for a player reacting `reaction` after the first warning under them
-- shows (any warning, when none is under them yet): a sequence's later shapes do not warn the spot they land on.
local function canDodge(case: TCase, reaction: number): boolean
	local hits, feet = case.Hits, case.Feet
	local first, firstAny = math.huge, math.huge
	for _, hit in hits do
		firstAny = math.min(firstAny, hit.Shown)
		if isIn(hit, feet) then first = math.min(first, hit.Shown) end
	end
	if first == math.huge then first = firstAny end

	local moveAt = first + reaction + PING
	for _, way in WAYS_OUT do
		if not isCaught(hits, feet, case.Velocity, moveAt, way) then return true end
	end
	return false
end

-- The longest reaction that still gets out (to 0.01 s), 0 when none does.
local function reactionLeft(case: TCase): number
	if not canDodge(case, 0) then return 0 end
	local low, high = 0, 2
	while high - low > 0.01 do
		local mid = (low + high) / 2
		if canDodge(case, mid) then
			low = mid
		else
			high = mid
		end
	end
	return low
end

-- Damage shares a player standing in `case` takes, one blow per hurt window.
local function standingTaken(case: TCase, attack): number
	local sorted = table.clone(case.Hits)
	table.sort(sorted, function(a, b)
		return a.At < b.At
	end)

	local total, lastAt = 0, -math.huge
	for _, hit in sorted do
		if hit.At - lastAt < HURT_WINDOW or not isIn(hit, case.Feet) then continue end
		total += attack.DamageScale
		lastAt = hit.At
	end
	return total
end

local function slamCases(attack, tempo: number): { TCase }
	local cases = {}
	local reach = attack.Range
	for x = -reach, reach, GRID do
		for z = -reach, reach, GRID do
			local feet = flat(x, z)
			if vector.magnitude(feet) > reach then continue end
			local yaw = slamYaw(attack, feet)
			if yaw then
				table.insert(
					cases,
					{ Feet = feet, Velocity = vector.zero, Hits = slamHits(attack, yaw, tempo, vector.magnitude(feet)) }
				)
			end
		end
	end
	return cases
end

-- Where a target running at `velocity` is `seconds` on, `share` of the way, at most LEAD_MAX off (BossService.leadPoint).
local function leadOffset(velocity: vector, seconds: number, share: number): vector
	local offset = velocity * (seconds * share)
	local length = vector.magnitude(offset)
	return if length > LEAD_MAX then offset * (LEAD_MAX / length) else offset
end

-- A pounce's seconds in the air over `offset` (BossService.flightOf).
local function flightOf(attack, offset: vector): number
	return math.clamp(vector.magnitude(offset) / (attack.Speed or 45), POUNCE_FLIGHT[1], POUNCE_FLIGHT[2])
end

-- A pounce from the origin at a target each distance ahead, standing or running each way (BossService.beginPounce).
local function pounceCases(attack, tempo: number): { TCase }
	local cases = {}
	local leave = (kit.PounceLeave or 0.8) * tempo
	for distance = attack.MinRange or 0, attack.Range, 6 do
		local feet = flat(0, distance)
		for _, velocity in MOTIONS do
			local land = feet + leadOffset(velocity, leave + flightOf(attack, feet), attack.Lead or 0)
			local hit = newHit(attack, leave + flightOf(attack, land), 0, land, 0)
			table.insert(cases, { Feet = feet, Velocity = velocity, Hits = { hit } })
		end
	end
	return cases
end

-- BossService.salvoSpots round feet at the origin: the first where they run, the second to the side they would cut
-- to, then where they stand, the other side, the rest scattered round the first.
local function salvoSpots(attack, velocity: vector, warning: number, count: number, random): { vector }
	local speed = vector.magnitude(velocity)
	local ahead = leadOffset(velocity, warning, attack.Lead or 0)
	local isRunning = speed > STILL_SPEED
	local angle = random:NextNumber() * 2 * math.pi
	local across = if isRunning
		then flat(velocity.z / speed, -velocity.x / speed)
		else flat(math.cos(angle), math.sin(angle))
	if random:NextNumber() < 0.5 then across = -across end
	local flick = across * SPINE_FLICK
	local pattern = {
		ahead,
		ahead + flick,
		if isRunning then vector.zero else ahead - flick,
		if isRunning then ahead - flick else ahead + flat(flick.z, -flick.x),
	}

	local spots = table.create(count)
	for i = 1, count do
		local spot = pattern[i]
		if not spot then
			local turn = random:NextNumber() * 2 * math.pi
			local reach = SPINE_SCATTER[1] + random:NextNumber() * (SPINE_SCATTER[2] - SPINE_SCATTER[1])
			spot = ahead + flat(math.cos(turn), math.sin(turn)) * reach
		end
		spots[i] = spot
	end
	return spots
end

-- One beat of a volley on a player at the origin, at the most it throws on one beat (BossService.startVolley).
local function volleyCases(attack, tempo: number): { TCase }
	local beats = attack.Beats or { attack.Delay }
	local total = if attack.SpineCount then attack.SpineCount[2] else #beats
	local count = math.ceil(total / #beats)
	local warning = attack.Delay * tempo
	local random = H.Random.new(7)
	local cases = {}
	for _ = 1, VOLLEY_SEEDS do
		for _, velocity in MOTIONS do
			local hits = {}
			for n, spot in salvoSpots(attack, velocity, warning, count, random) do
				local shown = (n - 1) * SPINE_STAGGER
				hits[n] = newHit(attack, shown + warning, shown, spot, 0)
			end
			table.insert(cases, { Feet = vector.zero, Velocity = velocity, Hits = hits })
		end
	end
	return cases
end

-- The brood's drop: its circle round where it hung, shown its Delay at any tempo (BossService.endBrood).
local function broodCases(attack): { TCase }
	local _, size = TelegraphCore.ShapeOf(attack)
	local hits = { newHit(attack, attack.Delay, 0, vector.zero, 0) }
	local cases = {}
	for x = -size, size, GRID do
		for z = -size, size, GRID do
			local feet = flat(x, z)
			if vector.magnitude(feet) <= size then
				table.insert(cases, { Feet = feet, Velocity = vector.zero, Hits = hits })
			end
		end
	end
	return cases
end

-- A brood's web thrown at a player at the origin, standing or running each way: its circle Lead of the way to where
-- they would be when it lands (BossService.throwWeb).
local function webCases(attack): { TCase }
	local cases = {}
	for _, velocity in MOTIONS do
		local land = leadOffset(velocity, attack.Delay, attack.Lead or 0)
		table.insert(
			cases,
			{ Feet = vector.zero, Velocity = velocity, Hits = { newHit(attack, attack.Delay, 0, land, 0) } }
		)
	end
	return cases
end

-- The Crystal T-Rex's club: his front's three sectors in turn, then the fan's lines past them (crystalRex.startSwing).
local function swingHits(yaw: number, tempo: number): { THit }
	local hits = {}
	local shown = RexTune.SWING_SHOWN * tempo
	for _, sector in RexTune.SWING_SECTORS do
		local at = yaw + math.rad(sector.Degrees)
		table.insert(hits, newHit(RexTune.SWING, sector.At * tempo, shown, vector.zero, at))
	end
	for _, degrees in RexTune.FAN_DEGREES do
		local at = yaw + math.rad(degrees)
		local from = flat(math.sin(at), math.cos(at)) * RexTune.FAN_FROM
		table.insert(hits, newHit(RexTune.FAN, RexTune.FAN_LANDS * tempo, shown, from, at))
	end
	return hits
end

-- His breath: its cone's slices, each landing as the stream is over it (crystalRex.startBreath).
local function breathHits(yaw: number, tempo: number): { THit }
	local hits = {}
	local shown = RexTune.BREATH_SHOWN * tempo
	for _, slice in RexTune.BREATH_SLICES do
		table.insert(hits, newHit(RexTune.BREATH, slice.At * tempo, shown, vector.zero, yaw + math.rad(slice.Degrees)))
	end
	return hits
end

-- One of his own moves on everybody it would be made at: the club and the breath round his front, the pull's lines from
-- crystals standing all round him (its beats' rings are jumped, not measured).
local function ownCases(attack, tempo: number): { TCase }
	local cases = {}
	if attack.AnimationName == "CrystalPull" then
		local random = H.Random.new(5)
		local lands = (RexTune.PULL_HAUL + RexTune.PULL_LANDS) * tempo
		for _ = 1, 40 do
			local hits = {}
			for i = 1, RexTune.THROWN_COUNT[2] do
				local angle = (i + random:NextNumber()) / RexTune.THROWN_COUNT[2] * 2 * math.pi
				local far = random:NextNumber(RexTune.THROWN_FAR[1], RexTune.THROWN_FAR[2])
				local spot = flat(math.sin(angle), math.cos(angle)) * far
				local length = far - RexTune.PULL_NEAR
				if length <= 1 then continue end
				local shown = RexTune.PULL_SHOWN * tempo
				table.insert(hits, newHit(RexTune.PULL, lands, shown, spot, angle + math.pi, length))
			end
			for _ = 1, 12 do
				local angle = random:NextNumber() * 2 * math.pi
				local feet = flat(math.sin(angle), math.cos(angle)) * random:NextNumber(8, 40)
				local velocity = MOTIONS[random:NextInteger(1, #MOTIONS)]
				table.insert(cases, { Feet = feet, Velocity = velocity, Hits = hits })
			end
		end
		return cases
	end

	local reach = attack.Range
	for x = -reach, reach, 1.5 do
		for z = 0, reach, 1.5 do
			local feet = flat(x, z)
			if vector.magnitude(feet) > reach then continue end
			local yaw = slamYaw(attack, feet)
			if not yaw then continue end
			local hits = if attack.AnimationName == "ClubSwing" then swingHits(yaw, tempo) else breathHits(yaw, tempo)
			table.insert(cases, { Feet = feet, Velocity = vector.zero, Hits = hits })
		end
	end
	return cases
end

-- One of her lanes laid through a player at the origin, standing or running each way, as they would be once her blades
-- get there (redQueen.warnLane): from every side, by its near, its middle and its far part.
local function laneCases(attack, share: number): { TCase }
	local cases = {}
	local tune = redQueen.Tune
	-- The longest at full health, the shortest and quickest near death: the two ends of what it can be.
	local quarter = if share == 1 then 1 else 3
	local lengths = tune.LANE_LENGTHS
	local size = if share == 1 then lengths[#lengths] else lengths[1]
	local laneShape = { Kind = "Slam", Shape = "Line", Width = attack.Width }
	local seconds = BossesCore.SwingSeconds(vector.zero, flat(size, 0), quarter)
	-- As settlesIn has it, off a lane as long as this one.
	local shortest = BossesCore.SwingSeconds(vector.zero, flat(lengths[1], 0), quarter)
	local warned = math.max(BossesCore.SWING_TOP * seconds, tune.LANE_WARNED - tune.FIRST_CUT * shortest)
	for turn = 1, 8 do
		local yaw = turn / 8 * 2 * math.pi
		local way = flat(math.sin(yaw), math.cos(yaw))
		for _, along in { 0.25, 0.5, 0.75 } do
			for _, velocity in MOTIONS do
				local from = velocity * (warned + seconds / 2) - way * (size * along)
				local lane = {
					From = from,
					To = from + way * size,
					Way = way,
					Yaw = yaw,
					Length = size,
					Seconds = seconds,
					RakeFrom = tune.RAKE_FROM,
					RakeTo = tune.RAKE_TO,
					Clutter = 0,
				}
				local hits = {}
				-- Its blow runs down it: a slice every LANE_SLICE studs, each as it gets there.
				local reaches, speed = redQueen.LaneRun(lane)
				local start, raked = size * tune.RAKE_FROM, size * (tune.RAKE_TO - tune.RAKE_FROM)
				local slices = math.ceil(raked / LANE_SLICE)
				local slice = raked / slices
				for i = 1, slices do
					local at = warned + reaches + (i - 0.5) * slice / speed
					hits[i] = newHit(laneShape, at, 0, from + way * (start + (i - 1) * slice), yaw, slice)
				end
				table.insert(cases, { Feet = vector.zero, Velocity = velocity, Hits = hits })
			end
		end
	end
	return cases
end

-- Her Haul's web, pulled off the floor from under a player standing anywhere on it: they wade out at its slow, which is the
-- web that much bigger to one at a run.
local function haulWebCases(attack, tempo: number): { TCase }
	local cases = {}
	for x = -attack.Radius, attack.Radius, GRID do
		for z = -attack.Radius, attack.Radius, GRID do
			local feet = flat(x, z)
			if vector.magnitude(feet) > attack.Radius then continue end
			local hit = newHit(attack, kit.Swings.Pull * tempo, 0, vector.zero, 0, attack.Radius / WEB_SLOW)
			table.insert(cases, { Feet = feet / WEB_SLOW, Velocity = vector.zero, Hits = { hit } })
		end
	end
	return cases
end

-- And her blades, on whoever she let go of where it leaves them, one of up to four: the clock from when they are let go.
local function haulCrossCases(attack, tempo: number): { TCase }
	local cases = {}
	local hits = {}
	for i, hit in slamHits(attack, 0, tempo, 0) do
		hit.At -= kit.Swings.LetGo * tempo
		hit.Shown = 0
		hits[i] = hit
	end
	for i = -3, 3 do
		local feet = flat(i / 2 * redQueen.Tune.DRAG_APART, redQueen.Tune.DRAG_TO)
		table.insert(cases, { Feet = feet, Velocity = vector.zero, Hits = hits })
	end
	return cases
end

-- His dive's circle with the star that bursts out after it (crystalRex.OnSurface), Lead of the way ahead of its target.
local function starCases(attack): { TCase }
	local cases = {}
	for turn = 1, 6 do
		for _, velocity in MOTIONS do
			local land = leadOffset(velocity, attack.Delay, attack.Lead or 0)
			local hits = { newHit(attack, attack.Delay, 0, land, 0) }
			for i = 1, RexTune.STAR_WAYS do
				local angle = (i + turn / 6) / RexTune.STAR_WAYS * 2 * math.pi
				local from = land + flat(math.sin(angle), math.cos(angle)) * RexTune.STAR_FROM
				table.insert(hits, newHit(RexTune.STAR, attack.Delay + RexTune.STAR_AFTER, 0, from, angle))
			end
			table.insert(cases, { Feet = vector.zero, Velocity = velocity, Hits = hits })
		end
	end
	return cases
end

-- How far off the boss a web's target is measured standing: its warning is shorter the nearer they are
-- (BossesCore.WebDelay).
local WEB_DISTANCES = { 15, 25, 32, 45 }

-- A brood's web as moves to measure, at each distance: its whole circle, and the middle that holds.
local function webMoves(attack): { any }
	local web = attack.Web
	local moves = {}
	for _, distance in WEB_DISTANCES do
		local circle = {
			Kind = "Web",
			AnimationName = `BroodWeb@{distance}`,
			Radius = web.Radius,
			Delay = BossesCore.WebDelay(web, distance),
			Lead = web.Lead,
			DamageScale = web.DamageScale,
			HealthLines = attack.HealthLines,
		}
		local middle = table.clone(circle)
		middle.AnimationName = `WebHold@{distance}`
		middle.Radius = web.StunRadius
		middle.DamageScale = 0
		table.insert(moves, circle)
		table.insert(moves, middle)
	end
	return moves
end

local function casesOf(attack, tempo: number, share: number): { TCase }?
	if attack.AnimationName == "EggBurst" then return laneCases(attack, share) end
	if attack.AnimationName == "HaulWeb" then return haulWebCases(attack, tempo) end
	if attack.AnimationName == "HaulCross" then return haulCrossCases(attack, tempo) end
	if attack.Kind == "Pounce" then return pounceCases(attack, tempo) end
	if attack.Kind == "Web" then return webCases(attack) end
	if attack.Kind == "Brood" then return broodCases(attack) end
	if attack.Kind == "Own" then return ownCases(attack, tempo) end
	if attack.Kind == "Dive" and kit.Armor then return starCases(attack) end
	if attack.Kind ~= "Slam" then return nil end
	if attack.IsVolley then return volleyCases(attack, tempo) end
	return slamCases(attack, tempo)
end

local function shortestWarning(cases: { TCase }): number
	local warning = math.huge
	for _, case in cases do
		for _, hit in case.Hits do
			warning = math.min(warning, hit.At - hit.Shown)
		end
	end
	return warning
end

-- (worst reaction left, share dodged at each of REACTIONS, share of runners on autopilot hit, of standers hit). A close
-- slam's cases all stand: its runners are the same spots, running on each way.
local function measure(cases: { TCase })
	local worst = math.huge
	local dodged = table.create(#REACTIONS, 0)
	local runners, runnersHit, standers, standersHit = 0, 0, 0, 0
	local isAllStill = true
	for _, case in cases do
		local left = reactionLeft(case)
		worst = math.min(worst, left)
		for i, reaction in REACTIONS do
			if left >= reaction then
				dodged[i] += 1 / #cases
			end
		end
		local isHit = isCaught(case.Hits, case.Feet, case.Velocity, math.huge)
		if case.Velocity == vector.zero then
			standers += 1
			standersHit += if isHit then 1 else 0
		else
			isAllStill = false
			runners += 1
			runnersHit += if isHit then 1 else 0
		end
	end

	if isAllStill then
		for _, case in cases do
			for _, velocity in RUNS do
				runners += 1
				runnersHit += if isCaught(case.Hits, case.Feet, velocity, math.huge) then 1 else 0
			end
		end
	end

	return worst, dodged, runnersHit / math.max(runners, 1), standersHit / math.max(standers, 1)
end

local function percent(share: number): string
	return string.format("%3d%%", math.floor(share * 100 + 0.5))
end

local function phaseOf(attack): string
	if attack.AnimationName == "HaulWeb" then return "all" end
	if attack.HealthLines then return "lines" end
	if attack.Broken then return `{attack.Broken[1]}-{attack.Broken[2]}off` end
	if attack.HealthAbove then return string.format(">%d%%", attack.HealthAbove * 100) end
	if attack.HealthBelow then return string.format("<%d%%", attack.HealthBelow * 100) end
	return "all"
end

local function rounded(value: number): number
	return math.floor(value + 0.5)
end

print(`{bossName}: {data.BaseMaxHealth} health, {data.BaseDamage} damage a blow at DamageScale 1 (wave 1, solo)`)
print(`A player: {healthUpgrades.BASE} health, {SPEED} studs a second, reacting 0.3 / 0.4 s plus {PING} s of ping.`)
print("Reaction left: the longest reaction its worst spot still gets out of (target near death: about 0.3 s).")
print()
local damageTitle = "damage a blow (most a move, standing) at waves 20 / 40 / 60"
print(
	string.format(
		ROW,
		"move",
		"phase",
		"warning",
		"reaction left",
		"dodged 0.3s",
		"dodged 0.4s",
		"autopilot",
		damageTitle
	)
)
print(string.format(ROW, "", "", "full/death", "full/death", "full/death", "full/death", "run/stand", ""))

local moves = {}
for _, raw in data.Attacks do
	local attack = attackOf(raw)
	if attack.AnimationName == "Haul" then
		local web = table.clone(redQueen.Tune.WEB)
		web.AnimationName = "HaulWeb"
		web.Radius = 6 * redQueen.Tune.WEB_SHARE
		-- Never drawn in the pace: the Haul is, by its cross.
		web.HealthLines = {}
		table.insert(moves, web)
		attack.AnimationName = "HaulCross"
	end
	table.insert(moves, attack)
	if attack.Web then
		for _, move in webMoves(attack) do
			table.insert(moves, move)
		end
	end
end

-- The most of its damage shares one of each move deals a player who dodges none of it.
local mostOf: { [any]: number } = {}
for _, attack in moves do
	local name = attack.AnimationName or attack.Kind
	local warnings, lefts, dodged3, dodged4 = {}, {}, {}, {}
	local runnerShare, standShare = 0, 0
	local most = attack.DamageScale
	local isMeasured = true
	for i, share in SHARES do
		local isAsAuthored = attack.Kind == "Brood" or attack.Kind == "Web" or attack.Kind == "Dive"
		local tempo = if isAsAuthored then 1 else BossesCore.WindupTempo(kit, share)
		local cases = casesOf(attack, tempo, share)
		if not cases or #cases == 0 then
			isMeasured = false
			break
		end
		warnings[i] = shortestWarning(cases)
		local worst, dodged, runners, standers = measure(cases)
		lefts[i], dodged3[i], dodged4[i] = worst, dodged[1], dodged[2]
		runnerShare, standShare = runners, standers
		-- Only at a pace it is ever made at: slowed to full health's, a move of the last half lands blows a hurt window
		-- shuts out.
		if attack.HealthBelow and share >= attack.HealthBelow then continue end
		if attack.HealthAbove and share < attack.HealthAbove then continue end
		-- One of his own moves lands several shapes worth different shares: its data's is what one deals.
		if attack.Kind == "Own" or attack.Kind == "Dive" then continue end
		for _, case in cases do
			if case.Velocity == vector.zero then most = math.max(most, standingTaken(case, attack)) end
		end
	end

	-- A volley's cases are one beat of it; a charge or a pounce lands once more a chain.
	mostOf[attack] = most * (if attack.IsVolley then #(attack.Beats or { 0 }) else 1 + (attack.Chains or 0))
	local damages = table.create(#WAVES)
	for i, wave in WAVES do
		local _, damageScale = RoundCore.GetScales(wave)
		local blow = data.BaseDamage * damageScale
		damages[i] = `{rounded(blow * attack.DamageScale)} ({rounded(blow * most)})`
	end
	local damageText = table.concat(damages, " / ")
	if not isMeasured then
		print(
			string.format(
				"%-14s %-5s %-60s %s",
				name,
				phaseOf(attack),
				`({attack.Kind}: not measured here)`,
				damageText
			)
		)
		continue
	end

	local pair = "%4.2f/%4.2f"
	print(
		string.format(
			ROW,
			name,
			phaseOf(attack),
			string.format(pair, warnings[1], warnings[2]),
			string.format(pair, lefts[1], lefts[2]),
			`{percent(dodged3[1])}/{percent(dodged3[2])}`,
			`{percent(dodged4[1])}/{percent(dodged4[2])}`,
			`{percent(runnerShare)}/{percent(standShare)}`,
			damageText
		)
	)
end

-- Seconds from a move's start until it is free again, on a target `distance` off (BossService's start, stepRun, surface
-- and stepLeap), every chain made.
local function moveSeconds(attack, distance: number, tempo: number): number
	if attack.Kind == "Charge" then
		local chains = attack.Chains or 0
		local run = (attack.Radius or 70) / ((attack.Speed or 50) / tempo ^ RUN_TEMPO_POWER)
		return attack.Delay * tempo + run + (kit.SkidStop + kit.TurnLength + run) * chains + kit.SkidLength
	end
	if attack.Kind == "Dive" then
		-- Its circle shows once it has run under to them, and it breaks the floor as the circle resolves.
		local under = math.max(distance / kit.DiveSpeed, MIN_UNDER) + attack.Delay - kit.DiveRiseImpact
		return kit.DiveUnder + under + kit.DiveRiseLength + kit.ReassembleLength
	end
	if attack.Kind == "Pounce" then
		-- A chained one is at whoever just stepped out of the last: the shortest flight.
		local leave = (kit.PounceLeave or 0.8) * tempo
		local chained = CHAIN_POUNCE_AFTER * tempo + leave + POUNCE_FLIGHT[1]
		local flight = flightOf(attack, flat(0, distance))
		return leave + flight + chained * (attack.Chains or 0) + (kit.PounceLandLength or 1.7) * tempo
	end
	return (attack.Length or attack.Delay) * tempo
end

-- How many pieces of its armor are off at health `share` (TEnemyArmor).
local function brokenAt(share: number): number
	local count = 0
	for _, line in if kit.Armor then kit.Armor.Lines else {} do
		if share <= line then
			count += 1
		end
	end
	return count
end

-- Whether it is open on a player at `feet` round a body facing +Z (BossService.think), and whether it is a close one.
local function isOpenOn(attack, feet: vector, share: number): (boolean, boolean)
	if attack.HealthLines or attack.Kind == "Web" then return false, false end
	if attack.HealthBelow and share >= attack.HealthBelow then return false, false end
	if attack.HealthAbove and share < attack.HealthAbove then return false, false end
	local range = attack.Broken
	if range and (brokenAt(share) < range[1] or brokenAt(share) > range[2]) then return false, false end
	local distance = vector.magnitude(feet)
	if distance > attack.Range then return false, false end
	if (attack.Kind == "Slam" and not attack.IsVolley) or (attack.Kind == "Own" and attack.Facing) then
		if slamYaw(attack, feet) then return true, true end
		-- A last beat's ring reaches past its circle (wouldHit).
		return attack.FinisherRadius ~= nil and distance <= attack.FinisherRadius, true
	end
	return distance >= (attack.MinRange or 0), false
end

-- (moves a minute, damage shares a minute) at health `share` on a player standing about `spot`.
local function paceAt(spot, share: number, random): (number, number)
	local readyAt, usedAt = {}, {}
	local now, count, taken = 0, 0, 0
	local last = nil
	local rest = if kit.Armor then kit.Armor.Rest[brokenAt(share) + 1] else 1
	local tempo, windup = BossesCore.Tempo(kit, share) * rest, BossesCore.WindupTempo(kit, share)
	while now < PACE_SECONDS do
		local angle = (random:NextNumber() * 2 - 1) * spot.Arc
		local distance = spot.From + random:NextNumber() * (spot.To - spot.From)
		local feet = flat(math.sin(angle) * distance, math.cos(angle) * distance)
		local open, weights, total, isClose = {}, {}, 0, false
		for _, attack in moves do
			if now < (readyAt[attack] or 0) then continue end
			local isOpen, isNear = isOpenOn(attack, feet, share)
			if not isOpen or (isClose and not isNear) then continue end
			-- A close move that would land goes before any far one.
			if isNear and not isClose then
				isClose = true
				open, weights, total = {}, {}, 0
			end
			local since = math.min((now - (usedAt[attack] or -math.huge)) / FRESH_SECONDS, 1)
			local weight = (1 + FRESH_WEIGHT * since) * (if attack == last then REPEAT_SHARE else 1)
			table.insert(open, attack)
			table.insert(weights, weight)
			total += weight
		end
		if #open == 0 then
			now += THINK_SECONDS
			continue
		end

		local roll = random:NextNumber() * total
		local picked = open[#open]
		for i, weight in weights do
			roll -= weight
			if roll > 0 then continue end
			picked = open[i]
			break
		end
		local seconds = moveSeconds(picked, distance, windup)
		usedAt[picked], last = now, picked
		readyAt[picked] = now + (if picked.Kind == "Dive" then 0 else seconds) + picked.Cooldown * tempo
		count += 1
		taken += mostOf[picked]
		now += seconds + REST * tempo
	end
	return count / now * 60, taken / now * 60
end

print()
local _, paceDamage = RoundCore.GetScales(WAVES[1])
print(`Its pace: moves a minute, and the damage a minute (wave {WAVES[1]}) a player who dodges none of it would take`)
print(string.format("%-6s %-9s %-13s %s", "health", "tempo", "near", "far"))
local function paceText(count: number, damage: number): string
	return string.format("%4.1f %5d", count, rounded(damage))
end
local pacedMoves, pacedDamage = { 0, 0 }, { 0, 0 }
for _, share in PACE_SHARES do
	local texts = {}
	for i, spot in PACE_SPOTS do
		local count, taken = paceAt(spot, share, H.Random.new(11))
		local damage = taken * data.BaseDamage * paceDamage
		pacedMoves[i] += count / #PACE_SHARES
		pacedDamage[i] += damage / #PACE_SHARES
		texts[i] = paceText(count, damage)
	end
	local tempos = string.format("%4.2f/%4.2f", BossesCore.Tempo(kit, share), BossesCore.WindupTempo(kit, share))
	print(string.format("%5d%% %-9s %-13s %s", share * 100, tempos, texts[1], texts[2]))
end
print(
	string.format(
		"%-6s %-9s %-13s %s",
		"fight",
		"",
		paceText(pacedMoves[1], pacedDamage[1]),
		paceText(pacedMoves[2], pacedDamage[2])
	)
)
