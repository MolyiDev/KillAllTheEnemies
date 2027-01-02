-- Headless check of the Giant Hands: the real GiantHandsCore and the real server spell (WeaponService/Spells/Hands), and the
-- lobby range's (rangeHands), on real enemy rows in small rooms of boxes, with the payment, the shoves and the network
-- stood in. Who is hit, when and how hard by each kind of shot, a boss by every blow once, who dies or walks in between two
-- blows, a wall, a ledge, a stair and a corridor, a caster who leaves, a new run; and that what every client is told is what
-- was dealt.
--   lune run tools/lune/gianthands.luau "$PWD" [map.rbxm]
-- With a built map (tools/maps/pull.py's or build.luau's), shots from all over its floor too: no hand through its rock, how
-- many turn for want of room, the roof over them, and the rays a shot costs.
-- BREAK=<name> breaks one rule in the code as it is loaded: the check must then fail (BREAK=? lists them).
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local CORE = "ReplicatedStorage/GlobalShared/Core/GiantHandsCore"
local SPELL = "ServerScriptService/Server/Services/WeaponService/Spells/Hands"
local BREAKS = {
	twice = { SPELL, "if taken%[enemyEntity%] or EnemyWorld", "if EnemyWorld" },
	boss = { SPELL, " %* HandsTune%.BOSS_SCALE", "" },
	submerged = { SPELL, " or EnemyWorld:has%(enemyEntity, Tags%.Submerged%)", "" },
	late = { SPELL, "if age < plan%.Blows%[hand%.Next%]%.At then return true end", "" },
	leaver = { SPELL, "if not World:contains%(hand%.Caster%) then return false end", "" },
	clear = { SPELL, "table%.clear%(hands%)", "" },
	sweep = { SPELL, "			sweep%(hand%)\n", "" },
	ring = { SPELL, "return ring ~= nil and run%(hand, ring, age%)", "return false" },
	ringtwice = { SPELL, "		hand%.Met = taken\n", "" },
	pieces = { SPELL, "for _, piece in pieces do", "for _, piece in {} do" },
	told = { SPELL, "Raised%.FireAll%(shooterId, count, floor", "Raised.FireAll(shooterId, count, floor + way" },
	wall = { CORE, "	if wall then\n		reach = distance", "	if false then\n		reach = distance" },
	turn = { CORE, "for _, turn in FALL_TURNS do", "for _, turn in { 0 } do" },
	feet = { CORE, "if isTaken then continue end", "if true then continue end" },
	before = { CORE, "if widest <= Tune.WIDE then return far end", "if true then return far end" },
	near = { CORE, "if short > 0 then", "if short > 99 then" },
	corridor = { CORE, "for _, turn in CLAP_TURNS do", "for _, turn in { 0 } do" },
	stair = { CORE, "at, gone = down%.Position, gone %+ step", "at, gone = at + way * step, gone + step" },
	void = { CORE, "		reach %-= GroundTune%.BACK_STEP", "		reach = 0" },
	grace = { CORE, "	local past = Tune%.GRACE %+ bodyRadius", "	local past = bodyRadius" },
}
local broken = process.env.BREAK
if broken == "?" then
	for name in BREAKS do
		print(name)
	end
	return
end
if broken then
	local cut = assert(BREAKS[broken], `no break {broken}`)
	H.Rewrite[cut[1]] = function(source: string): string
		local out, count = string.gsub(source, cut[2], (string.gsub(cut[3], "%%", "%%%%")))
		assert(count > 0, `the break {broken} is not in the code any more`)
		return out
	end
end

local failed, checked = 0, 0
local function check(isTrue: any, what: string)
	checked += 1
	if isTrue then return end
	failed += 1
	print("  FAIL " .. what)
end

-- ================================================================ The rooms

type TSolid = { At: any, Axes: { { any } }, Name: string }
local BIN = 16
local bins: { [number]: { TSolid } } = {}
local rays = 0

local function add(at: any, axes: { { any } }, name: string)
	local reachX, reachZ = 0, 0
	for _, axis in axes do
		reachX += math.abs(axis[1].X) * axis[2]
		reachZ += math.abs(axis[1].Z) * axis[2]
	end
	local solid = { At = at, Axes = axes, Name = name }
	for bx = math.floor((at.X - reachX) / BIN), math.floor((at.X + reachX) / BIN) do
		for bz = math.floor((at.Z - reachZ) / BIN), math.floor((at.Z + reachZ) / BIN) do
			local key = bx * 65536 + bz
			bins[key] = bins[key] or {}
			table.insert(bins[key], solid)
		end
	end
end

-- A box from one corner to the other.
local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number)
	add(Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), {
		{ Vector3.xAxis, (x1 - x0) / 2 },
		{ Vector3.yAxis, (y1 - y0) / 2 },
		{ Vector3.zAxis, (z1 - z0) / 2 },
	}, "box")
end

-- What sightCast gives: the first box a ray goes into (one it starts in is not met), and how far.
local function cast(from: any, offset: any): (any, number)
	rays += 1
	local length = offset.Magnitude
	if length == 0 then return nil, 0 end
	local unit = offset / length
	local best, bestNormal = length, nil
	local seen = {}
	local to = from + offset
	for bx = math.floor(math.min(from.X, to.X) / BIN), math.floor(math.max(from.X, to.X) / BIN) do
		for bz = math.floor(math.min(from.Z, to.Z) / BIN), math.floor(math.max(from.Z, to.Z) / BIN) do
			for _, solid in bins[bx * 65536 + bz] or {} do
				if seen[solid] then continue end
				seen[solid] = true
				local low, high, normal = -math.huge, math.huge, nil
				for _, axis in solid.Axes do
					local way, reach = axis[1], axis[2]
					local start, speed = (from - solid.At):Dot(way), unit:Dot(way)
					if math.abs(speed) < 1e-9 then
						if math.abs(start) >= reach then low = math.huge end
						continue
					end
					local a, b = (-reach - start) / speed, (reach - start) / speed
					local side = -1
					if a > b then
						a, b = b, a
						side = 1
					end
					if a > low then
						low, normal = a, way * side
					end
					high = math.min(high, b)
				end
				if low > high or low < 0 or low >= best then continue end
				best, bestNormal = low, normal
			end
		end
	end
	if not bestNormal then return nil, length end
	return { Position = from + unit * best, Normal = bestNormal, Distance = best }, best
end

-- ================================================================ What surrounds the spell

H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", cast)
local told: { any } = {}
H.Stub("ServerScriptService/GlobalServer/NetworkClasses", {
	Server = {
		GiantHands = {
			Raised = {
				FireAll = function(shooter, count, floor, way, spots)
					table.insert(
						told,
						{ Shooter = shooter, Count = count, Floor = floor, Way = way, Spots = table.clone(spots) }
					)
				end,
			},
		},
	},
})

local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local PassivesCore = H.require("ReplicatedStorage/GlobalShared/Core/PassivesCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")

local clock = 0
type THitRow = { Name: string, At: number, Damage: number, Feet: any }
local hits: { THitRow } = {}
local names: { [any]: string } = {}
local tossed: { [string]: number } = {}
local castAt = 0

local function feetOf(row: any): any
	local at = EnemyWorld:get(row, Components.Position)
	return Vector3.new(at.x, at.y, at.z)
end

H.Stub("ServerScriptService/Server/Services/EnemyMovementService", {
	Push = function(list, way, studs)
		assert(way.X == way.X and studs == studs and studs < 100, "a push that is no number")
		for _, row in list do
			if EnemyWorld:has(row, Tags.Boss) then continue end
			local at = EnemyWorld:get(row, Components.Position)
			local unit = Vector3.new(way.X, 0, way.Z).Unit
			EnemyWorld:set(row, Components.Position, vector.create(at.x + unit.X * studs, at.y, at.z + unit.Z * studs))
		end
	end,
	Toss = function(list, speed)
		for _, row in list do
			tossed[names[row]] = speed
		end
	end,
})
H.Stub("ServerScriptService/Server/Services/WeaponService/Hit", {
	Multiple = function(caster, _, list, damage)
		assert(World:contains(caster), "a blow of nobody's")
		for _, row in list do
			table.insert(hits, { Name = names[row], At = clock - castAt, Damage = damage, Feet = feetOf(row) })
			local left = EnemyWorld:get(row, Components.CurrentHealth) - damage
			EnemyWorld:set(row, Components.CurrentHealth, left)
			if left <= 0 then EnemyWorld:delete(row) end
		end
	end,
})

local Core = H.require(CORE)
local Spell = H.require(SPELL)
local Tune = Core.Tune

local record = nil
for _, data in DataCore.Weapons.Every do
	if data.Name == "Giant Hands" then record = data end
end
assert(record, "no Giant Hands in Data/Weapons")
local gun = table.clone(PassivesCore.Shape(record, function()
	return 0
end))
-- No luck in it.
gun.MoreCritChance = -1
local area = gun.AreaScale

local basic, boss, long = nil, nil, nil
for _, data in DataCore.Enemies.Every or DataCore.Enemies.All do
	if data.Name == "Basic" then basic = data end
	if data.IsBoss and not data.AimPieces and not boss then boss = data end
	if data.ModelName == "TRex" or data.Name == "T-Rex" then long = data end
end
basic = basic or DataCore.Enemies.ById[1]
assert(basic and long, "no Basic, or no T-Rex")
local slim = EnemiesCore.AimShape(basic).z

local caster = nil
local rows: { [string]: any } = {}

local function room(build: () -> ())
	table.clear(bins)
	build()
	for _, row in rows do
		if EnemyWorld:contains(row) then EnemyWorld:delete(row) end
	end
	table.clear(rows)
	table.clear(names)
	table.clear(hits)
	table.clear(told)
	table.clear(tossed)
	Spell.Clear()
	if not caster or not World:contains(caster) then
		caster = World:entity()
		World:set(caster, Components.InstanceId, 7)
	end
end

local function put(name: string, x: number, y: number, z: number, data: any?, health: number?): any
	local row = EnemyWorld:entity()
	local kind = data or basic
	EnemyWorld:set(row, Components.Position, vector.create(x, y, z))
	EnemyWorld:set(row, Components.Yaw, 0)
	EnemyWorld:set(row, Components.Data, kind)
	EnemyWorld:set(row, Components.CurrentHealth, health or 1e9)
	EnemyWorld:set(row, Components.MaxHealth, health or 1e9)
	EnemyWorld:add(row, Tags.Enemy)
	if kind.AimPieces then EnemyWorld:set(row, Components.AimPieces, kind.AimPieces) end
	rows[name], names[row] = row, name
	return row
end

-- Shot `count` from a holder standing at `feet` at `aim`, run to its end; `on` is called each frame with the shot's age.
local function shoot(count: number, feet: any, aim: any, on: ((age: number) -> ())?)
	table.clear(hits)
	castAt = clock
	TimeCore.GameClock = clock
	Spell.Cast(caster, gun, feet + Vector3.new(0, 4.5, 0), aim, count)
	while clock - castAt < 1.6 do
		EnemiesCore.EnemiesSpatialHash:Reset()
		for _, row in rows do
			if EnemyWorld:contains(row) then
				EnemiesCore.EnemiesSpatialHash:AddPoint(row, EnemyWorld:get(row, Components.Position))
			end
		end
		if on then on(clock - castAt) end
		TimeCore.GameClock = clock
		Spell.Step(clock, 1 / 60)
		clock += 1 / 60
	end
end

local function blowsOn(name: string): { THitRow }
	local own = {}
	for _, hit in hits do
		if hit.Name == name then table.insert(own, hit) end
	end
	return own
end

-- That `name` was hit at `seconds` (each within a frame of its own) for `shares` of the gun's Damage.
local function struck(what: string, name: string, seconds: { number }, shares: { number })
	local own = blowsOn(name)
	local words = {}
	for _, hit in own do
		table.insert(words, string.format("%.2f x%.2f", hit.At, hit.Damage / gun.Damage))
	end
	local isRight = #own == #seconds
	for index, second in seconds do
		local hit = own[index]
		if not hit then break end
		if hit.At < second - 1e-6 or hit.At > second + 1 / 60 + 1e-6 then isRight = false end
		if math.abs(hit.Damage / gun.Damage - shares[index]) > 1e-3 then isRight = false end
	end
	check(isRight, `{what}: {name} is hit at [{table.concat(words, ", ")}], not at [{table.concat(seconds, ", ")}]`)
end

local function flat()
	box(-200, -4, -200, 200, 0, 200)
end
local HOLDER = Vector3.new(0, 0, 0)
local AIM = Vector3.new(0, 2, -30)

-- ================================================================ On a flat floor

do
	local kinds, sides = {}, {}
	for count = 1, 12 do
		local kind, side = Core.Of(count, gun)
		kinds[count], sides[count] = kind, side
	end
	check(
		table.concat(kinds, " ") == "Slam Grab Slam Grab Slam Clap Slam Grab Slam Grab Slam Clap",
		`the shots go {table.concat(kinds, " ")}`
	)
	check(
		table.concat(sides, " ", 1, 5) == "1 -1 1 -1 1" and table.concat(sides, " ", 7, 11) == "-1 1 -1 1 -1",
		`the hands go {table.concat(sides, " ")}`
	)
	-- A Clap sooner (Charge): still every other cycle's Slams the other hand's, and turn about in one.
	for sooner = 1, 4 do
		local quick = table.clone(gun)
		quick.ChargeShots = sooner
		local every = Core.ClapEvery(quick)
		for count = 1, every * 4 do
			local kind, side = Core.Of(count, quick)
			check((kind == "Clap") == (count % every == 0), `a Clap every {every}: shot {count} is a {kind}`)
			local _, last = Core.Of(count + every, quick)
			check(last == -side, `a Clap every {every}: shot {count} and the next cycle's are one hand`)
			if count % every > 1 then
				local _, before = Core.Of(count - 1, quick)
				check(before == -side, `a Clap every {every}: shots {count - 1} and {count} are one hand`)
			end
		end
	end
	check(
		Core.Charge(5, gun) == 1 and Core.Charge(6, gun) == 0,
		"the charge is not full for the Clap and empty after it"
	)
end

-- A Slam: who is under it, who it falls on, whom it does not reach.
room(flat)
-- The right hand falls to its holder's left.
local leanDeg = math.rad(Tune.FALL_LEAN_DEG)
local function putAlong(name: string, far: number)
	put(name, -math.sin(leanDeg) * far, 0, -30 - math.cos(leanDeg) * far)
end
put("Under", 1, 0, -30)
putAlong("Behind", (Tune.FALL_AHEAD + Tune.FALL_RADIUS) * area - 1)
putAlong("Edge", (Tune.FALL_AHEAD + Tune.FALL_RADIUS) * area + Tune.GRACE + slim - 0.05)
putAlong("Past", (Tune.FALL_AHEAD + Tune.FALL_RADIUS) * area + Tune.GRACE + slim + 0.2)
put("Near", 0, 0, -30 + Tune.RISE_RADIUS * area + Tune.GRACE + slim + 2)
put("Over", 0, Tune.OVER + 1, -30)
put("Flying", 2, Tune.OVER - 1, -30)
put("Dug", -1, 0, -30)
EnemyWorld:add(rows.Dug, Tags.Submerged)
shoot(1, HOLDER, AIM)
struck("a Slam", "Under", { Tune.RISE, Tune.FALL }, { Tune.RISE_SHARE, Tune.FALL_SHARE })
struck("a Slam", "Flying", { Tune.RISE, Tune.FALL }, { Tune.RISE_SHARE, Tune.FALL_SHARE })
struck("a Slam", "Behind", { Tune.FALL }, { Tune.FALL_SHARE })
struck("a Slam", "Edge", { Tune.FALL }, { Tune.FALL_SHARE })
for _, name in { "Past", "Over", "Dug" } do
	struck("a Slam", name, {}, {})
end
check(tossed.Under == Tune.TOSS_RISE, "the uppercut hops nobody")
check(#told == 1 and told[1].Shooter == 7 and told[1].Count == 1, "the clients are not told of it once")

-- A Grab: both blows on everybody in its ring, drawn in by the first.
room(flat)
put("In", 5, 0, -33)
put("Out", 0, 0, -30 - Tune.GRAB_RADIUS * area - Tune.GRACE - slim - 0.2)
shoot(2, HOLDER, AIM)
struck("a Grab", "In", { Tune.RISE, Tune.SHUT }, { Tune.GRAB_RISE_SHARE, Tune.SHUT_SHARE })
struck("a Grab", "Out", {}, {})
check((feetOf(rows.In) - Vector3.new(0, 0, -30)).Magnitude < 5.8, "the claws draw nobody in")

-- A Clap: each hand as it rises, all between them as they meet, the ring on the rest as it comes to them.
room(flat)
local out = Tune.CLAP_OUT * area
put("Right", out, 0, -30)
put("Left", -out, 0, -30)
put("Middle", 0, 0, -30)
put("Between", out * 0.5, 0, -33)
put("Ringed", 0, 0, -30 - 24)
put("Far", 0, 0, -30 - Tune.RING * area - Tune.GRACE - slim - 0.3)
shoot(6, HOLDER, AIM, function(age)
	if age < Tune.SWEEP or age > Tune.SWEEP + 0.03 then return end
end)
struck("a Clap", "Right", { Tune.CLAP_RISE, Tune.MEET }, { Tune.CLAP_RISE_SHARE, Tune.MEET_SHARE })
struck("a Clap", "Left", { Tune.CLAP_RISE, Tune.MEET }, { Tune.CLAP_RISE_SHARE, Tune.MEET_SHARE })
struck("a Clap", "Middle", { Tune.MEET }, { Tune.MEET_SHARE })
struck("a Clap", "Between", { Tune.MEET }, { Tune.MEET_SHARE })
struck("a Clap", "Ringed", { Tune.MEET + (24 - Tune.GRACE - slim) / Tune.RING_SPEED }, { Tune.RING_SHARE })
struck("a Clap", "Far", {}, {})
for _, name in { "Right", "Left", "Between" } do
	local own = blowsOn(name)
	local met = own[#own]
	check(
		met and math.abs(met.Feet.X) < out * (1 - Tune.SWEEP_SHARE) + 0.5,
		`{name} is not swept in before the hands meet`
	)
end

-- Right at the holder's feet: the hand comes up ahead of them, not in their face, and hits who stands there all the same.
for _, count in { 1, 2, 6 } do
	room(flat)
	put("At the feet", 0, 0, -3)
	local near = Vector3.new(0, 2, -3)
	local none = { Count = 0, X = {}, Z = {}, FloorY = {}, Radius = {} }
	shoot(count, HOLDER, Core.AimAt(gun, count, HOLDER + Vector3.new(0, 4.5, 0), near, nil, none))
	local off = -told[1].Floor.Z
	check(math.abs(off - Core.Nearest(count, gun)) < 0.01, `aimed at the feet shot {count} comes up {off} ahead`)
	check(#blowsOn("At the feet") > 0, `who stands at the holder's feet is not hit by shot {count}`)
end
-- Twelve that stand at the holder's feet, three to five studs off: every one before them (within 60 degrees of the crosshair) is hit
-- by the first shot of each kind, whatever else the smart aim would rather have, unless the crosshair is on a boss.
do
	local random = H.Random.new(5)
	local head = HOLDER + Vector3.new(0, 4.5, 0)
	for _, count in { 1, 2, 6, 7, 8 } do
		local missed, fronts = 0, 0
		for _ = 1, 40 do
			room(flat)
			local bodies = { Count = 12, X = {}, Z = {}, FloorY = {}, Radius = {} }
			for index = 1, 12 do
				local angle, far = math.rad(random:NextNumber(-130, 130)), random:NextNumber(3, 5)
				bodies.X[index], bodies.Z[index] = math.sin(angle) * far, -math.cos(angle) * far
				bodies.FloorY[index], bodies.Radius[index] = 0, slim
				put(`{index}`, bodies.X[index], 0, bodies.Z[index])
			end
			-- The smart aim's spot: a body of theirs, or a thicker crowd further off.
			local pick = random:NextInteger(1, 20)
			local spot = if pick <= 12
				then Vector3.new(bodies.X[pick], 3, bodies.Z[pick])
				else Vector3.new(random:NextNumber(-25, 25), 3, random:NextNumber(-45, -12))
			local aim = Vector3.new(random:NextNumber(-8, 8), 2, -20)
			local before = {}
			local look = Vector3.new(aim.X, 0, aim.Z).Unit
			for index = 1, 12 do
				local way = Vector3.new(bodies.X[index], 0, bodies.Z[index])
				before[index] = way.Unit:Dot(look) >= 0.5
			end
			shoot(count, HOLDER, Core.AimAt(gun, count, head, aim, spot, bodies))
			for index = 1, 12 do
				if not before[index] then continue end
				fronts += 1
				if #blowsOn(`{index}`) == 0 then
					missed += 1
				end
			end
			local onBoss = Core.AimAt(gun, count, head, aim, spot, bodies, { IsKept = true, Mass = {} })
			local sent = math.sqrt(onBoss.X ^ 2 + onBoss.Z ^ 2)
			local own = math.max(math.sqrt(spot.X ^ 2 + spot.Z ^ 2), Core.Nearest(count, gun))
			check(math.abs(sent - own) < 1e-3, `a shot at a boss is pulled in, {own} -> {sent}`)
		end
		check(missed == 0, `shot {count} leaves {missed} of {fronts} standing at the holder's feet before them`)
	end
end
-- With a wall there, as far as there is room.
room(function()
	flat()
	box(-50, 0, -6, 50, 30, -5)
end)
shoot(2, HOLDER, Vector3.new(0, 2, -3))
check(told[1].Floor.Z > -5, `pushed on it comes up past a wall, at {told[1].Floor}`)

-- ================================================================ A boss, and long bodies

local function bossShares(count: number, name: string): (number, boolean)
	local total, seconds, isOnce = 0, {}, true
	shoot(count, HOLDER, AIM)
	for _, hit in blowsOn(name) do
		total += hit.Damage / gun.Damage
		if seconds[hit.At] then isOnce = false end
		seconds[hit.At] = true
	end
	return total, isOnce
end

-- One wide enough for both of a Clap's hands to come up under.
local wide = table.clone(basic)
wide.Id = 99901
wide.AimPieces = { { Ahead = 0, Bottom = 0, Height = 12, Radius = 14 } }
wide.IsBoss = true
local wideShape = EnemiesCore.AimShape(wide)
for _, count in { 1, 2, 6 } do
	room(flat)
	EnemyWorld:add(put("Boss", 0, 0, -30, wide), Tags.Boss)
	local total, isOnce = bossShares(count, "Boss")
	local want = 0
	local seconds = {}
	for _, blow in Core.Plan(gun, count, Vector3.new(0, 0, -30), -Vector3.zAxis).Blows do
		if seconds[blow.At] or not Core.InBlow(blow, 0, 0, -30, wideShape.z, wideShape.y) then continue end
		seconds[blow.At] = true
		want += blow.Share
	end
	check(isOnce, `a boss takes two blows of shot {count} in one second`)
	check(
		math.abs(total - want * Tune.BOSS_SCALE) < 1e-3,
		string.format("a boss takes %.2f of shot %d, not %.2f", total, count, want * Tune.BOSS_SCALE)
	)
end

-- The T-Rex's head is 19.5 studs ahead of his feet: a hand under it hits him, once a blow, and one past his tail does not.
room(flat)
EnemyWorld:add(put("Rex", 0, 0, -30 - 19.5, long), Tags.Boss)
shoot(2, HOLDER, AIM)
struck("a Grab under his head", "Rex", { Tune.RISE, Tune.SHUT }, {
	Tune.GRAB_RISE_SHARE * Tune.BOSS_SCALE,
	Tune.SHUT_SHARE * Tune.BOSS_SCALE,
})
room(flat)
EnemyWorld:add(put("Rex", 0, 0, -30 + 42, long), Tags.Boss)
shoot(2, HOLDER, Vector3.new(0, 2, -30))
struck("a Grab past his tail", "Rex", {}, {})

-- Every boss there is, in his own shape and turned every way, near and far: a hand comes up before him and not in him (nor out of
-- a giant's pool), the Clap's two either side, and each blow still finds him, once.
local GiantCore = H.require("ReplicatedStorage/Shared/Core/GiantCore")
check(Tune.POOL == GiantCore.POOL_RADIUS, "the giants' pool is not as wide as GiantHandsCore has it")
do
	local function before(what: string, data: any, isFixed: boolean)
		local pieces = data.AimPieces
			or { { Ahead = 0, Bottom = 0, Height = 12, Radius = EnemiesCore.AimShape(data).z } }
		local lost, hidden, wet, doubled, shots = {}, 0, 0, 0, 0
		local dealt = { 0, 0 }
		for place, away in { 24, 40 } do
			for yawDeg = 0, 345, 15 do
				for count = 1, 12 do
					room(flat)
					local row = put("Boss", 0, 0, -away, data)
					EnemyWorld:add(row, Tags.Boss)
					local yaw = math.rad(yawDeg)
					EnemyWorld:set(row, Components.Yaw, yaw)
					local bodies = { Count = 0, X = {}, Z = {}, FloorY = {}, Radius = {} }
					local aimed = { IsKept = true, Mass = {}, Pool = if isFixed then Vector3.new(0, 0, -away) else nil }
					for _, piece in pieces do
						local left = piece.Left or 0
						local index = bodies.Count + 1
						bodies.Count = index
						bodies.X[index] = math.sin(yaw) * piece.Ahead + math.cos(yaw) * left
						bodies.Z[index] = -away + math.cos(yaw) * piece.Ahead - math.sin(yaw) * left
						bodies.FloorY[index], bodies.Radius[index] = piece.Bottom, piece.Radius
						aimed.Mass[index] = index
					end
					local aim = Vector3.new(0, 6, -away)
					shoot(
						count,
						HOLDER,
						Core.AimAt(gun, count, HOLDER + Vector3.new(0, 4.5, 0), aim, nil, bodies, aimed)
					)
					shots += 1
					local plan = Core.Plan(gun, count, told[1].Floor, told[1].Way, told[1].Spots)
					-- As near as it comes already: from that close to him nothing stands before him.
					local least = if isFixed then Tune.SLAM_NEAR * area else Core.Nearest(count, gun)
					local isNearest = -plan.Floor.Z < least + 0.6
					for _, hand in plan.Hands do
						for index = 1, bodies.Count do
							if bodies.FloorY[index] > Tune.HIGH or isNearest then continue end
							local off =
								Vector3.new(hand.At.X - bodies.X[index], 0, hand.At.Z - bodies.Z[index]).Magnitude
							if off < bodies.Radius[index] + 2 then
								hidden += 1
								break
							end
						end
						if isFixed and (hand.At - Vector3.new(0, 0, -away)).Magnitude < Tune.POOL then
							wet += 1
						end
					end
					local own, seconds = blowsOn("Boss"), {}
					for _, hit in own do
						local second = math.floor(hit.At * 60 + 0.5)
						if seconds[second] then
							doubled += 1
						end
						seconds[second] = true
						dealt[place] += hit.Damage
					end
					for _, blow in plan.Blows do
						if plan.Kind == "Clap" and blow.Beat == "Rise" then continue end
						local isFound = false
						for _, hit in own do
							isFound = isFound or (hit.At >= blow.At - 1e-6 and hit.At < blow.At + 0.02)
						end
						if not isFound then
							lost[`{plan.Kind}'s {blow.Beat}`] = (lost[`{plan.Kind}'s {blow.Beat}`] or 0) + 1
						end
					end
				end
			end
		end
		local words = {}
		for name, times in lost do
			table.insert(words, `{times} of the {name}`)
		end
		check(#words == 0, `{what}: {table.concat(words, ", ")} miss him in {shots} shots`)
		check(hidden == 0, `{what}: {hidden} hands come up in him`)
		check(wet == 0, `{what}: {wet} hands come up out of his pool`)
		check(doubled == 0, `{what}: {doubled} blows hit him twice`)
		-- Without luck: a crit's share comes on top (score.luau's 2,005 has it).
		local rate = { dealt[1] * 2 / shots / gun.FireInterval, dealt[2] * 2 / shots / gun.FireInterval }
		if process.env.BOSSES then
			print(string.format("%-18s %4.0f a second at 24 studs, %4.0f at 40", what, rate[1], rate[2]))
		end
	end
	for _, data in DataCore.Enemies.Every do
		if data.IsBoss then before(data.Name, data, data.IsFixed == true) end
	end
	before("The Crystal Giant, drinking", {
		Id = 99902,
		Name = "Drinks",
		Mass = 1,
		CollisionSize = Vector3.new(26, 26, 26),
		AimPieces = GiantCore.Crystal.Drink.Pieces,
	}, true)
end

-- ================================================================ Between two blows

room(flat)
put("Dies", 0, 0, -30, nil, gun.Damage * 0.9)
local walker = put("Walks in", 0, 0, -80)
local leaver = put("Walks out", 0, 0, -31)
shoot(1, HOLDER, AIM, function(age)
	if age < Tune.RISE + 0.05 or age > Tune.RISE + 0.08 then return end
	EnemyWorld:set(walker, Components.Position, vector.create(0, 0, -36))
	EnemyWorld:set(leaver, Components.Position, vector.create(0, 0, -80))
end)
struck("between two blows", "Dies", { Tune.RISE }, { Tune.RISE_SHARE })
struck("between two blows", "Walks in", { Tune.FALL }, { Tune.FALL_SHARE })
struck("between two blows", "Walks out", { Tune.RISE }, { Tune.RISE_SHARE })

room(flat)
put("Body", 0, 0, -30)
shoot(1, HOLDER, AIM, function(age)
	if age > Tune.RISE + 0.1 and World:contains(caster) then World:delete(caster) end
end)
struck("its caster gone", "Body", { Tune.RISE }, { Tune.RISE_SHARE })

room(flat)
put("Body", 0, 0, -30)
shoot(6, HOLDER, AIM, function(age)
	if age > Tune.CLAP_RISE + 0.1 and age < Tune.CLAP_RISE + 0.13 then Spell.Clear() end
end)
struck("a new run", "Body", {}, {})

-- ================================================================ Walls, ledges and stairs

-- Whether a wall stands between two places at chest height.
local function isParted(from: any, to: any): boolean
	local up = Vector3.new(0, 3, 0)
	local flatWay = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	return cast(from + up, flatWay) ~= nil
end

-- A wall across the way, aimed through: the hand comes up on this side of it and falls along it.
room(function()
	flat()
	box(-200, 0, -32, 200, 30, -30)
end)
put("Other room", 0, 0, -36, nil, nil)
shoot(1, HOLDER, Vector3.new(0, 2, -40))
do
	local plan = Core.Plan(gun, 1, told[1].Floor, told[1].Way, told[1].Spots)
	check(plan.Floor.Z > -30 and plan.Blows[2].Center.Z > -30, "a hand comes up or falls in the other room")
	local tip = plan.Floor + plan.Hands[1].Facing * Tune.LENGTH * Tune.SLAM_SIZE * area
	check(not isParted(plan.Floor, tip), "a hand falls through a wall with room beside it")
end
-- One at the far wall's foot, and two that clap there.
shoot(6, HOLDER, Vector3.new(0, 2, -28))
do
	local plan = Core.Plan(gun, 6, told[2].Floor, told[2].Way, told[2].Spots)
	for _, hand in plan.Hands do
		check(not isParted(plan.Floor, hand.At), "a clapping hand is in the other room")
	end
	check(math.abs(plan.Blows[3].Radius - out) < 1, `two with room along a wall stand {plan.Blows[3].Radius} out`)
end

-- A corridor 12 wide across the shot's own way's sides: the two stand along it.
room(function()
	flat()
	box(-20, 0, -200, -6, 30, 200)
	box(6, 0, -200, 20, 30, 200)
end)
put("In it", 0, 0, -30)
shoot(6, HOLDER, AIM)
do
	local plan = Core.Plan(gun, 6, told[1].Floor, told[1].Way, told[1].Spots)
	for index, hand in plan.Hands do
		check(math.abs(hand.At.X) < 5.5, `hand {index} of a Clap in a corridor is in its wall ({hand.At})`)
	end
	check(plan.Blows[3].Radius > out - 1, `in a corridor they stand {plan.Blows[3].Radius} out`)
	check(math.abs(plan.Hands[1].At.Z + 30) > 10, "in a corridor they do not stand along it")
end
struck("a Clap in a corridor", "In it", { Tune.MEET }, { Tune.MEET_SHARE })

-- A room of 16 by 16: nothing leaves it.
room(function()
	flat()
	box(-60, 0, -38.5, 60, 30, -38)
	box(-60, 0, -22, -2, 30, -21.5)
	box(2, 0, -22, 60, 30, -21.5)
	box(-8.5, 0, -60, -8, 30, 0)
	box(8, 0, -60, 8.5, 30, 0)
end)
for _, count in { 1, 2, 6 } do
	shoot(count, HOLDER, AIM)
	local last = told[#told]
	local plan = Core.Plan(gun, count, last.Floor, last.Way, last.Spots)
	for _, hand in plan.Hands do
		check(
			math.abs(hand.At.X) < 8 and hand.At.Z > -38 and hand.At.Z < -22,
			`in a small room a hand of shot {count} is at {hand.At}`
		)
	end
	for _, blow in plan.Blows do
		check(
			math.abs(blow.Center.X) < 8 and blow.Center.Z > -38 and blow.Center.Z < -22,
			`in a small room shot {count}'s {blow.Beat} is at {blow.Center}`
		)
	end
end

-- Over nothing: the nearest floor under the aim's line.
room(function()
	box(-50, -4, -20, 50, 0, 50)
end)
shoot(2, HOLDER, Vector3.new(0, 4.5, -60))
check(
	told[1].Floor.Z < -15 and told[1].Floor.Z >= -20 and math.abs(told[1].Floor.Y) < 1e-3,
	`over nothing it is at {told[1].Floor}`
)
-- The sky, and straight down.
shoot(2, HOLDER, Vector3.new(0, 500, -60))
check(told[2].Floor.Y == 0, `aimed at the sky it is at {told[2].Floor}`)
shoot(1, HOLDER, Vector3.new(0, 0, -0.01))
check(
	math.abs(told[3].Floor.Magnitude - Core.Nearest(1, gun)) < 0.5 and told[3].Way.Magnitude > 0.99,
	`aimed at the holder's own feet it goes {told[3].Way}`
)

-- Up a stair (a stud up every two): the palm lies on the steps it falls on, and hits who stands there.
room(function()
	flat()
	for index = 1, 12 do
		box(-50, 0, -30 - index * 2 - 200, 50, index, -30 - index * 2)
	end
end)
put("Up the stair", 0, 6, -43)
shoot(1, HOLDER, Vector3.new(0, 2, -30))
do
	local palm = told[1].Spots[1]
	local want = math.floor((-palm.Z - 30) / 2)
	check(math.abs(palm.Y - want) < 1.01 and palm.Y > 1, `up a stair the palm is at {palm}, its step at {want}`)
end
struck("up a stair", "Up the stair", { Tune.FALL }, { Tune.FALL_SHARE })

-- ================================================================ What is told is what is dealt

-- A crowd all round in a room of pillars, every kind of shot from many places: each body's blows worked out again from the
-- event alone, as a client has it.
do
	local random = H.Random.new(7)
	local wrong, blows = 0, 0
	for shot = 1, 60 do
		room(function()
			flat()
			for x = -3, 3 do
				for z = -5, 0 do
					box(x * 22 - 2, 0, z * 22 - 2, x * 22 + 2, 20, z * 22 + 2)
				end
			end
		end)
		for index = 1, 60 do
			put(`{index}`, random:NextNumber(-40, 40), 0, random:NextNumber(-70, -8))
		end
		local count = if shot % 3 == 0 then 6 elseif shot % 3 == 1 then 1 else 2
		-- Held where they stand, so the blows alone are compared.
		local places = {}
		for name, row in rows do
			places[name] = EnemyWorld:get(row, Components.Position)
		end
		shoot(
			count,
			Vector3.new(11, 0, 11),
			Vector3.new(random:NextNumber(-30, 30), 2, random:NextNumber(-60, -15)),
			function()
				for name, row in rows do
					EnemyWorld:set(row, Components.Position, places[name])
				end
			end
		)
		local last = told[1]
		local plan = Core.Plan(gun, last.Count, last.Floor, last.Way, last.Spots)
		for name, at in places do
			local want, met, seconds = 0, false, {}
			for _, blow in plan.Blows do
				if seconds[blow.At] or not Core.InBlow(blow, at.x, at.y, at.z, slim, 5) then continue end
				seconds[blow.At] = true
				want += 1
				met = met or blow.Beat == "Meet"
			end
			if plan.Ring and not met and Core.InRing(plan.Ring, plan.Ring.Radius, at.x, at.y, at.z, slim, 5) then
				want += 1
			end
			blows += want
			if #blowsOn(name) ~= want then
				wrong += 1
			end
		end
	end
	check(blows > 500, `only {blows} blows in the crowd`)
	check(wrong == 0, `{wrong} bodies are hit otherwise than every client is told`)
end

-- ================================================================ The bodies thrown

do
	local plan = Core.Plan(gun, 1, Vector3.zero, -Vector3.zAxis)
	local up, breaks = Core.Throw(plan, Tune.RISE + 0.05, Vector3.new(1, 0, 0))
	check(up and up.Y > 30 and not breaks, "an uppercut's kill does not fly")
	local _, isFlat = Core.Throw(plan, Tune.FALL + 0.05, plan.Blows[2].Center)
	local left = Core.Plan(gun, 3, Vector3.zero, -Vector3.zAxis).Hands[1]
	local right = Core.Plan(gun, 7, Vector3.zero, -Vector3.zAxis).Hands[1]
	check(
		left.Side == 1 and left.Facing.X < -0.4 and right.Side == -1 and right.Facing.X > 0.4,
		"a hand does not fall to the other side of its own"
	)
	check(isFlat, "a kill right under the palm does not break")
	check(Core.Throw(plan, 2, Vector3.zero) == nil, "a kill long after is the hand's")
	check(Core.Throw(plan, Tune.RISE, Vector3.new(60, 0, 0)) == nil, "a kill far off is the hand's")
	local clap = Core.Plan(gun, 6, Vector3.zero, -Vector3.zAxis)
	local _, isShut = Core.Throw(clap, Tune.MEET + 0.02, Vector3.zero)
	check(isShut, "a kill between the two does not break")
	local away = Core.Throw(clap, Tune.MEET + 0.2, Vector3.new(0, 0, -24))
	check(away and away.Z < -20, "the ring throws nobody back")
end

-- ================================================================ The lobby's range

do
	local root = process.args[1]
	H.Replace("ServerScriptService/Server/Utils/rangeHands", root .. "/src/Lobby/Server/Utils/rangeHands.luau")
	H.Stub("ServerScriptService/Server/Utils/rangeSpecials", {})
	local now = 0
	H.Os = setmetatable({
		clock = function()
			return now
		end,
	}, { __index = os }) :: any
	local range = H.require("ServerScriptService/Server/Utils/rangeHands")
	local stands = { Vector3.new(0, 0, -30), Vector3.new(0, 0, -54), Vector3.new(out, 0, -30), Vector3.new(0, 0, -90) }
	local paid = {}
	range.Bind({
		Gather = function()
			return stands
		end,
		Aim = function()
			return vector.create(2.5, 5, 1)
		end,
		Health = function()
			return 100, 100
		end,
		Pay = function(_, _, _, _, damage)
			for index, blow in damage do
				paid[index] = (paid[index] or 0) + blow / gun.Damage
			end
		end,
	})
	room(flat)
	range.Cast(7, gun, Vector3.new(0, 4.5, 0), AIM, 6, false, cast)
	while now < 2 do
		now += 1 / 60
		range.Step(now)
	end
	local want = { Tune.MEET_SHARE, Tune.RING_SHARE, Tune.CLAP_RISE_SHARE + Tune.MEET_SHARE, 0 }
	for index, share in want do
		check(
			math.abs((paid[index] or 0) - share) < 1e-3,
			`on the range dummy {index} takes {paid[index] or 0}, not {share}`
		)
	end
	check(#told == 1, "the range tells nobody")
end

-- ================================================================ On a built map

if process.args[2] then
	local map = roblox.deserializeModel(fs.readFile(process.args[2]))[1]
	room(function() end)
	local parts = 0
	for _, part in (map :: any):GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
		local frame, half = part.CFrame, part.Size / 2
		add(
			frame.Position,
			{ { frame.RightVector, half.X }, { frame.UpVector, half.Y }, { frame.LookVector, half.Z } },
			part.Name
		)
		parts += 1
	end
	local floors = require("../maps/floors")
	local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
	local nav = floors.Of(H, map).Nav
	local random = H.Random.new(tonumber(process.env.SEED) or 3)
	local UP = Vector3.new(0, 1, 0)
	for _, kind in { { 1, "Slam" }, { 2, "Grab" }, { 6, "Clap" } } do
		local shots, through, turned, short, cost, most, low = 0, 0, 0, 0, 0, 0, {}
		local tries = 0
		while shots < 1500 and tries < 30000 do
			tries += 1
			local node = random:NextInteger(0, nav.NodeCount - 1)
			local x, z = ArenaCore.NodeXZ(nav, node)
			local head = Vector3.new(x, ArenaCore.NodeHeight(nav, node) + 4.5, z)
			-- At a body it sees, standing on the crowd's floor.
			local aimed = random:NextInteger(0, nav.NodeCount - 1)
			local ax, az = ArenaCore.NodeXZ(nav, aimed)
			local aim = Vector3.new(ax, ArenaCore.NodeHeight(nav, aimed) + 3, az)
			local way = aim - head
			if way.Magnitude > gun.Range or way.Magnitude < 8 or cast(head, way) then continue end
			shots += 1
			rays = 0
			local floor, flatWay, spots = Core.Ground(gun, kind[1], head, aim, cast)
			cost += rays
			most = math.max(most, rays)
			local plan = Core.Plan(gun, kind[1], floor, flatWay, spots)
			local own = Vector3.new(way.X, 0, way.Z).Unit
			local goes = if kind[2] == "Slam" then plan.Hands[1].Facing else plan.Way
			if own:Dot(goes) < (if kind[2] == "Slam" then math.cos(leanDeg + 0.02) else 0.98) then
				turned += 1
			end
			for _, hand in plan.Hands do
				-- Over its floor and not in the rock: what is under it from its chest is its own floor.
				local hit = cast(hand.At + UP * 3, -UP * 4)
				if not hit or math.abs(hit.Position.Y - hand.At.Y) > 0.1 then
					through += 1
				end
				local _, roof = cast(hand.At + UP * 3, UP * 60)
				table.insert(low, (roof + 3) / (Tune.LENGTH * hand.Size))
			end
			if kind[2] == "Clap" and plan.Blows[3].Radius < out - 1 then
				short += 1
			end
		end
		table.sort(low)
		local cut = 0
		for _, share in low do
			if share < 1 then
				cut += 1
			end
		end
		print(
			string.format(
				"%s: %d shots, %d hands in the rock, %.0f%% turn, %.0f%% stand nearer, roof under the hand's height over %.1f%% of hands (the lowest 1%% at %.2f of it), %.0f rays a shot, %d at most",
				kind[2],
				shots,
				through,
				turned / math.max(shots, 1) * 100,
				short / math.max(shots, 1) * 100,
				cut / math.max(#low, 1) * 100,
				low[math.max(1, #low // 100)] or 0,
				cost / math.max(shots, 1),
				most
			)
		)
		check(through <= shots * 0.01, `{through} of {shots} {kind[2]}s come out of the rock`)
	end
	print(`({parts} parts)`)
end

print(`giant hands: {checked - failed} of {checked} checks`)
if failed > 0 then process.exit(1) end
