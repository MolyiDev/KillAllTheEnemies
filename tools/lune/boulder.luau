-- Headless check of the Boulder Run's rolling (Game/Shared/Core/BoulderRunCore) against one player, on open floor and
-- round walls, the boulder aiming at their feet a little ahead of their run (EventsService/Kinds/Boulder string-pulls
-- its way along their flowfield round a wall, which this does not: round a pillar it aims through it, so a pillar here
-- is struck more than in a match). It strikes walls, slams and is stunned, or grinds on, through the Core's own
-- Contact, Strike and Grind. Each case over 30 s: how often it ran the player over (4 s apart, coasting 3 s after,
-- as the server does), when first, its top speed, its slams (and the seconds stunned) and grinds, and the floor it swept
-- (its width with its reach times its way, thousands of square studs: what it flattens goes by it). The user's rule
-- (2026-12-12): turns never slow it, so in the open it catches you; make it strike what stands in its way and it
-- stops. A tree's trunk and a crane's mast are posts, struck as round (Core.PostContact). Run from the repo root:
--   lune run tools/lune/boulder.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local Core = H.require("ReplicatedStorage/Shared/Core/BoulderRunCore")
local Tune = Core.Tune

local DT = 1 / 30
local WALK = 22
local LIMIT = 30
local LEAD = 0.25
local HIT_GRACE = 4
local COAST = 3
local COAST_BRAKE = 0.5
local HIT_KEEP = 0.8

type TBox = { number } -- minX, minZ, maxX, maxZ

local function floorOf(boxes: { TBox }): (number, number) -> boolean
	return function(x: number, z: number): boolean
		for _, box in boxes do
			if x >= box[1] and x <= box[3] and z >= box[2] and z <= box[4] then return false end
		end
		return true
	end
end

-- `move(t, px, pz, bx, bz)` returns the player's flat heading at `t` (zero: standing). The player starts at
-- (startX, startZ), the boulder at the origin facing them, rolling at `startSpeed` (START by default).
local function run(
	label: string,
	steps: number,
	boxes: { TBox },
	startX: number,
	startZ: number,
	move: (number, number, number, number, number) -> (number, number),
	startSpeed: number?,
	posts: { any }?
)
	local isFloor = floorOf(boxes)
	local px, pz = startX, startZ
	local bx, bz = 0, 0
	local length0 = math.sqrt(px * px + pz * pz)
	local hx, hz, speed = px / length0, pz / length0, startSpeed or Tune.START
	local radius = Core.Radius(steps)
	local top, hits, first = 0, 0, nil :: number?
	local slams, stunned, grinds, swept = 0, 0, 0, 0
	local hitAt, coastUntil, dazedUntil = -math.huge, -math.huge, -math.huge - Tune.RAGE_SECONDS
	local vx, vz = 0, 0
	local isDazed = false
	local t = 0
	while t < LIMIT do
		local mx, mz = move(t, px, pz, bx, bz)
		local length = math.sqrt(mx * mx + mz * mz)
		vx, vz = 0, 0
		if length > 0 then
			vx, vz = mx / length * WALK, mz / length * WALK
			local nx, nz = px + vx * DT, pz + vz * DT
			if isFloor(nx, nz) then
				px, pz = nx, nz
			end
		end

		if t < dazedUntil then
			speed *= math.exp(-Tune.RECOIL_BRAKE * DT)
		elseif t < coastUntil then
			speed *= math.exp(-COAST_BRAKE * DT)
		else
			if isDazed then
				isDazed = false
				speed = Tune.START
			end
			hx, hz, speed = Core.Steer(hx, hz, speed, px + vx * LEAD - bx, pz + vz * LEAD - bz, DT)
		end

		local x, z = bx + hx * speed * DT, bz + hz * speed * DT
		local isBlocked, nx, nz = Core.PostContact(x, z, 0, hx, hz, radius, posts or {})
		if not isBlocked then
			isBlocked, nx, nz = Core.Contact(x, z, hx, hz, radius, isFloor)
		end
		if isBlocked then
			local square, _, daze = Core.Strike(speed, hx, hz, nx, nz)
			if daze > 0 and t >= dazedUntil + Tune.RAGE_SECONDS then
				slams += 1
				stunned += daze
				dazedUntil = t + daze
				isDazed = true
				hx, hz, speed = nx, nz, Tune.RECOIL
			else
				if square > 0.05 then
					grinds += 1
				end
				hx, hz, speed = Core.Grind(hx, hz, speed, nx, nz, square)
				if t < dazedUntil then speed = math.min(speed, Tune.RECOIL) end
				x, z = bx + hx * speed * DT, bz + hz * speed * DT
				if isFloor(x, z) then
					bx, bz = x, z
				end
			end
		else
			bx, bz = x, z
		end
		top = math.max(top, speed)
		swept += 2 * (radius + Core.Reach(speed)) * speed * DT
		t += DT

		local dx, dz = px - bx, pz - bz
		if t >= dazedUntil and t - hitAt >= HIT_GRACE and math.sqrt(dx * dx + dz * dz) <= radius + 0.8 then
			hits += 1
			first = first or t
			hitAt = t
			coastUntil = t + COAST
			speed = math.max(speed * HIT_KEEP, Tune.LEAST)
		end
	end
	print(
		string.format(
			"%-40s hit %d x (first %s)  top %4.1f  slams %d (%4.1f s stunned)  grinds %3d  swept %4.1f k",
			label,
			hits,
			if first then string.format("%4.1f s", first) else "  -   ",
			top,
			slams,
			stunned,
			grinds,
			swept / 1000
		)
	)
end

local function straight()
	return 0, 1
end

-- Zigzag: `degrees` off its line either way, switching every `every` seconds.
local function zigzag(degrees: number, every: number)
	return function(t: number)
		local side = if (t // every) % 2 == 0 then 1 else -1
		local a = math.rad(degrees) * side
		return math.sin(a), math.cos(a)
	end
end

-- A matador: away from it, and once it is `near` studs off, a hard cut square across its way, held a second.
local function cuts(near: number)
	local side, cutUntil, cx, cz = 1, -1, 0, 0
	return function(t, px, pz, bx, bz)
		local dx, dz = px - bx, pz - bz
		local length = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
		if t < cutUntil then return cx, cz end
		if length < near then
			cx, cz = -dz / length * side, dx / length * side
			side = -side
			cutUntil = t + 1
			return cx, cz
		end
		return dx, dz
	end
end

-- A circle `radius` round (cx, cz), from where the player stands.
local function circle(radius: number, cx: number, cz: number)
	return function(_, px, pz)
		local dx, dz = px - cx, pz - cz
		local length = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
		local tx, tz = dz / length, -dx / length
		local pull = (radius - length) / radius
		return tx + dx / length * pull, tz + dz / length * pull
	end
end

-- Toward a wall along +Z standing at `wallZ`; `gap` studs short of it, along it (+X, then back the other way each
-- time it comes round), the wall at their side.
local function lure(wallZ: number, gap: number)
	local side = 1
	local lastTurn = -10
	return function(t, px, pz, bx, _bz)
		if pz < wallZ - gap - 0.5 then return 0, 1 end
		-- Run along the wall; once it is past and turning back, run the other way.
		if t - lastTurn > 2 and (bx - px) * side > 4 then
			side = -side
			lastTurn = t
		end
		return side, 0
	end
end

-- Back to a wall at `wallZ` waiting, then a sidestep along it once the boulder is `near` studs off; back to waiting
-- in front of the wall once it passed.
local function bait(wallZ: number, near: number)
	local side, stepUntil = 1, -1
	return function(t, px, pz, bx, bz)
		if t < stepUntil then return side, 0 end
		local dx, dz = px - bx, pz - bz
		if math.sqrt(dx * dx + dz * dz) < near then
			stepUntil = t + 0.6
			side = -side
			return side, 0
		end
		if pz < wallZ - 3 then return 0, 1 end
		return 0, 0
	end
end

local OPEN: { TBox } = {}
-- A long wall 60 studs ahead.
local WALL: { TBox } = { { -200, 60, 200, 64 } }
-- A pillar 6 studs square 40 ahead.
local PILLAR: { TBox } = { { -3, 37, 3, 43 } }
-- A dead tree's trunk 40 ahead, and a crane's mast (ArenaCore.Posts: no part of the floor's grid).
local TREE = { { X = 0, Z = 40, Radius = 1.1, Bottom = -1, Top = 12 } }
local MAST = { { X = 0, Z = 40, Radius = 2.5, Bottom = -1, Top = 64 } }

for _, steps in { 0, 4, Tune.STEPS } do
	print(`-- size step {steps} (radius {Core.Radius(steps)})`)
	print("   open floor")
	run("straight, 18 ahead", steps, OPEN, 0, 18, straight)
	run("straight, 30 ahead", steps, OPEN, 0, 30, straight)
	run("weave 25 deg every 1.5 s", steps, OPEN, 0, 18, zigzag(25, 1.5))
	run("zigzag 45 deg every 1 s", steps, OPEN, 0, 18, zigzag(45, 1))
	run("zigzag 70 deg every 0.7 s", steps, OPEN, 0, 18, zigzag(70, 0.7))
	run("matador, cut at 10 studs", steps, OPEN, 0, 18, cuts(10))
	run("matador, cut at 6 studs", steps, OPEN, 0, 18, cuts(6))
	run("circle 12 round", steps, OPEN, 0, 18, circle(12, 12, 18))
	run("circle 25 round", steps, OPEN, 0, 18, circle(25, 25, 18))
	print("   a wall 60 ahead")
	run("lure: along it 6 short", steps, WALL, 0, 18, lure(60, 6))
	run("lure: along it 3 short", steps, WALL, 0, 18, lure(60, 3))
	run("bait at it, sidestep at 10", steps, WALL, 0, 30, bait(60, 10))
	run("bait at it, sidestep at 6", steps, WALL, 0, 30, bait(60, 6))
	print("   a wall 60 ahead, it charging at full speed 12 behind")
	run("lure: along it 6 short", steps, WALL, 0, 12, lure(60, 6), Tune.MOST)
	run("lure: along it 3 short", steps, WALL, 0, 12, lure(60, 3), Tune.MOST)
	run("bait at it, sidestep at 10", steps, WALL, 0, 50, bait(60, 10), Tune.MOST)
	run("bait at it, sidestep at 6", steps, WALL, 0, 50, bait(60, 6), Tune.MOST)
	print("   a pillar 40 ahead (aimed through)")
	run("circle it 7 round", steps, PILLAR, 0, 33, circle(7, 0, 40))
	run("circle it 10 round", steps, PILLAR, 0, 30, circle(10, 0, 40))
	for _, post in { { "a tree's trunk", TREE }, { "a crane's mast", MAST } } do
		print(`   {post[1]} 40 ahead (aimed through)`)
		run("behind it, sidestep at 10", steps, OPEN, 0, 30, bait(47, 10), nil, post[2])
		run("behind it, sidestep at 6", steps, OPEN, 0, 30, bait(47, 6), nil, post[2])
		run("circle it 7 round", steps, OPEN, 0, 33, circle(7, 0, 40), nil, post[2])
		run("circle it 10 round", steps, OPEN, 0, 30, circle(10, 0, 40), nil, post[2])
	end
end

-- One charge: the player stands 60 ahead (a wall 4 behind them, or none), it comes at full speed, and they step aside
-- (+X, 1.2 s) once it is `near` studs off. The clearance its edge passed them by (under 0: run over) and, at the wall,
-- the seconds it was stunned. Stepping aside 0.55 to 0.9 s before it arrives (20 to 32 studs) must clear it at every
-- size, and at a wall slam it.
local function charge(steps: number, near: number, wallZ: number?): (number, number)
	local isFloor = function(_x: number, z: number): boolean
		return not (wallZ and z >= wallZ and z <= wallZ + 4)
	end
	local px, pz, bx, bz, hx, hz, speed = 0, 60, 0, 0, 0, 1, Tune.MOST
	local radius = Core.Radius(steps)
	local stepAt: number? = nil
	local closest, daze = math.huge, 0
	local t = 0
	while t < 3 and daze == 0 do
		local dx, dz = px - bx, pz - bz
		if not stepAt and math.sqrt(dx * dx + dz * dz) < near then stepAt = t end
		local vx = if stepAt and t - stepAt < 1.2 then WALK else 0
		px += vx * DT
		hx, hz, speed = Core.Steer(hx, hz, speed, px + vx * LEAD - bx, pz - bz, DT)
		local x, z = bx + hx * speed * DT, bz + hz * speed * DT
		local isBlocked, nx, nz = Core.Contact(x, z, hx, hz, radius, isFloor)
		if isBlocked then
			local square, _, seconds = Core.Strike(speed, hx, hz, nx, nz)
			daze = seconds
			hx, hz, speed = Core.Grind(hx, hz, speed, nx, nz, square)
		else
			bx, bz = x, z
		end
		-- Only on its way past them: what it does after it drifted round is the next charge.
		if bz < pz + 1 then closest = math.min(closest, math.sqrt((px - bx) ^ 2 + (pz - bz) ^ 2) - (radius + 0.8)) end
		t += DT
	end
	return closest, daze
end

print("-- one charge at full speed, stepping aside at N studs: clearance open / at a wall (stunned)")
for _, steps in { 0, 4, Tune.STEPS } do
	local line = string.format("size %d:", steps)
	for _, near in { 8, 12, 16, 20, 24, 28, 32 } do
		local open = charge(steps, near, nil)
		local atWall, daze = charge(steps, near, 64)
		line ..= string.format("  %2d: %+4.1f / %+4.1f (%.1f s)", near, open, atWall, daze)
	end
	print(line)
end
