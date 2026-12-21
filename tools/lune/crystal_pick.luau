-- Headless check of which crystal the tutorial asks its player to shoot (TutorialController/Pick) as they stand, turn
-- and walk over the dig's own field: tools/lune/data/crystal_field.json, each crystal's feet, reach and height as a
-- client had them (`Field.Spots` in a playtest, the first four Bravo's: dump it again after changing
-- TutorialService/Field). Third-person lens, a desk screen, a phone and a square one. Keep every count at 0:
--   behind    asked for one off the screen while one was on it
--   far       asked for one on the screen with another plainly nearer on it
--   turn      with none on the screen, one that is not the least turning away
--   bravo     one of Bravo's four
--   flicker   back to one it had left within 0.5 s, the lens turning steadily (a spin round in a second comes back to
--             it by itself: not counted) or shaking about where it rests
--   walk      changed for a farther one while walking to it
-- Run after changing Pick or the field (SEEDS=n for fewer places):
--   lune run tools/lune/crystal_pick.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])

local Vector3 = roblox.Vector3
local Pick = H.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/TutorialController/Pick")
local FLAT = Vector3.new(1, 0, 1)
local BRAVO = 4
local DT = 0.1
local SEEDS = tonumber(process.env.SEEDS) or 150
local ZOOM, SHOULDER, HEAD = 12.5, 3, 1.5
local ASPECTS = { 16 / 9, 20 / 9, 4 / 3 }

local spots = {}
for _, row in serde.decode("json", fs.readFile(process.args[1] .. "/tools/lune/data/crystal_field.json")) do
	spots[#spots + 1] = { At = Vector3.new(row[1], row[2], row[3]), Foot = row[4], Height = row[5] }
end

local function viewOf(root, yaw: number, pitch: number, aspect: number)
	local look = Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local tanY = math.tan(math.rad(35))
	return {
		Eye = root + Vector3.new(0, HEAD, 0) - look * ZOOM + right * SHOULDER,
		Look = look,
		Right = right,
		Up = right:Cross(look),
		TanX = tanY * aspect,
		TanY = tanY,
		Feet = root,
	}
end

-- A shot from the body to one passes the others' trunks.
local function reachFrom(root)
	return function(index: number): boolean
		local to = (spots[index].At - root) * FLAT
		local distance = to.Magnitude
		if distance < 1 then return true end
		local way = to / distance
		for i, other in spots do
			if i == index then continue end
			local off = (other.At - root) * FLAT
			local along = off:Dot(way)
			if along > 0 and along < distance and (off - way * along).Magnitude < other.Foot * 0.55 then
				return false
			end
		end
		return true
	end
end

local function awayOf(root, index: number): number
	local rise = math.max(math.abs(spots[index].At.Y + 3 - root.Y) - Pick.Tune.STEP, 0)
	return math.max(((spots[index].At - root) * FLAT).Magnitude - spots[index].Foot, 0) + rise * Pick.Tune.RISE
end

local function turnOf(view, index: number): number
	local ahead = ((view.Look - view.Up * view.Look.Y) * FLAT).Unit
	local to = (spots[index].At - view.Feet) * FLAT
	return math.acos(math.clamp(to.Unit:Dot(ahead), -1, 1))
end

local faults = { behind = 0, far = 0, turn = 0, bravo = 0, flicker = 0, walk = 0 }
local looked, unseen, turns, changes = 0, 0, 0, 0

-- A fault in a place looked from, once the lens has rested there.
local function judge(view, root, index: number?, canReach, isFresh: boolean)
	looked += 1
	if not index or index <= BRAVO then
		faults.bravo += 1
		return
	end
	local nearest, least = math.huge, math.huge
	for i = BRAVO + 1, #spots do
		if not canReach(i) then continue end
		least = math.min(least, turnOf(view, i))
		if Pick.IsSeen(view, spots[i], Pick.Tune.ENTER) then nearest = math.min(nearest, awayOf(root, i)) end
	end
	if nearest < math.huge then
		if not Pick.IsSeen(view, spots[index], Pick.Tune.KEEP) then
			faults.behind += 1
		end
		local mine = awayOf(root, index)
		local gap = if isFresh then 0.01 else math.max(Pick.Tune.GAP, mine * Pick.Tune.GAP_SHARE)
		if mine > nearest + gap then
			faults.far += 1
		end
	else
		unseen += 1
		-- STUD's share of a distance across the dig is under 15 degrees.
		if turnOf(view, index) > least + math.rad(15) + (if isFresh then 0 else Pick.Tune.TURN_GAP) then
			faults.turn += 1
		end
	end
end

local random = H.Random.new(7)
local middle = Vector3.zero
for _, spot in spots do
	middle += spot.At / #spots
end

for seed = 1, SEEDS do
	local root
	repeat
		root = middle * FLAT
			+ Vector3.new(random:NextNumber(-150, 150), spots[1].At.Y + 3, random:NextNumber(-150, 150))
		local isInside = false
		for _, spot in spots do
			if ((spot.At - root) * FLAT).Magnitude < spot.Foot + 1 then isInside = true end
		end
	until not isInside
	local canReach = reachFrom(root)
	local aspect = ASPECTS[seed % #ASPECTS + 1]

	-- Looked from fresh, every way and pitch, straight down and straight up with them.
	for _, pitch in { -1.57, -0.9, -0.26, 0, 0.5, 1.57 } do
		local view = viewOf(root, random:NextNumber(0, 2 * math.pi), pitch, aspect)
		judge(view, root, Pick.Step(Pick.New(), view, spots, 0, canReach), canReach, true)
	end

	-- Turned round at three speeds, then shaken about where it stops: judged at rest, never back and forth.
	for _, speed in { 0.8, 2.5, 6 } do
		local pick, now, yaw = Pick.New(), 0, random:NextNumber(0, 2 * math.pi)
		local leftAt, last, isShaken = {}, nil, false
		local function look(at: number)
			now += DT
			local index = Pick.Step(pick, viewOf(root, at, -0.2, aspect), spots, now, canReach)
			if index == last then return end
			if last then
				changes += 1
				leftAt[last] = now
				if leftAt[index] and now - leftAt[index] < 0.5 and (speed < 5 or isShaken) then
					faults.flicker += 1
				end
			end
			last = index
		end
		for _ = 1, math.ceil(2 * math.pi / speed / DT) do
			yaw += speed * DT
			look(yaw)
		end
		turns += 1
		-- Rested first: what the turn left behind it is taken up again.
		for _ = 1, 12 do
			look(yaw)
		end
		isShaken = true
		for i = 1, 30 do
			look(yaw + math.rad(3) * math.sin(i * 1.3))
		end
		for _ = 1, 15 do
			look(yaw)
		end
		judge(viewOf(root, yaw, -0.2, aspect), root, pick.Index, canReach, false)
	end

	-- Walked to, the lens on it: it is the one until they are there.
	local pick, now, at = Pick.New(), 0, root
	local yaw = random:NextNumber(0, 2 * math.pi)
	for _ = 1, 120 do
		now += DT
		local was = pick.Index
		local index = Pick.Step(pick, viewOf(at, yaw, -0.2, aspect), spots, now, reachFrom(at))
		if not index then break end
		-- One on a deck goes over the top of the screen as they come under it: that one may be let go of.
		local isLeft = was ~= nil
			and index ~= was
			and Pick.IsSeen(viewOf(at, yaw, -0.2, aspect), spots[was], Pick.Tune.KEEP)
		if isLeft and awayOf(at, index) > awayOf(at, was) and reachFrom(at)(was) then
			faults.walk += 1
		end
		local to = (spots[index].At - at) * FLAT
		if to.Magnitude < spots[index].Foot + 4 then break end
		yaw = math.atan2(-to.X, -to.Z)
		at += to.Unit * 16 * DT
	end
end

print(
	string.format(
		"%d crystals, %d places: %d looks (%d with none on the screen), %.1f changes a turn round",
		#spots,
		SEEDS,
		looked,
		unseen,
		changes / turns
	)
)
local total = 0
for _, name in { "behind", "far", "turn", "bravo", "flicker", "walk" } do
	total += faults[name]
	print(string.format("  %-8s %d", name, faults[name]))
end
if total > 0 then process.exit(1) end
