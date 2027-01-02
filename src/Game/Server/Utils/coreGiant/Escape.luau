-- The way out where a giant is fought on platforms in lava (PlanDeep.md section 8): how soon a player can stand on dry floor outside
-- a blow, walking, and jumping from platform to platform. A blow that leaves somebody no way in time is not made: his kinds ask
-- here before one, whatever platforms are up, going, or under his own lava just then. With no platforms up every blow is fair.
--
-- The platforms are cut in cells once for each set of them (field.Platforms). A reach is every cell a player can come to and when,
-- earliest first; it is kept a moment, so a choice between many blows walks it once a player.
local Posts = require(script.Parent.Posts)
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)

local Escape = {}

local Tune = table.freeze({
	-- Studs a cell. It counts when its middle is this far inside its platform.
	CELL = 2,
	INSET = 0.6,
	-- Cells apart, squared, that two blocks of one platform are still one floor.
	SEAM = 5,
	-- Players go WALK studs a second, on foot and through the air, start this long after a mark shows, and have this much to spare:
	-- 0.45, and what a cell's width hides.
	WALK = 22,
	STARTS = 0.3,
	SPARE = 0.6,
	-- A jump is no longer than this, take-off to landing: three quarters of what a plain one lasts (0.51 s).
	JUMP = 0.385,
	-- Ways are followed so far ahead, in seconds, by steps of so much.
	MOST = 5,
	STEP = 0.02,
	-- Whoever stands on no cell comes to those this near first, or else to those within REACH.
	NEAR = 2.3,
	REACH = 12,
	-- Floor gone or going within this long of a blow is no way out of it.
	DRY_AFTER = 1.5,
	-- A reach is good for this long, while they are still within so many studs of where it was asked for.
	KEPT = 0.12,
	MOVED = 0.6,
	-- Half a body: no nearer than this to what stands.
	BODY = 0.8,
	-- Nor than this to a stone post: past its corner and a hole is no slit to count on.
	POST = 1.3,
	-- What a moving blow has gone over is safe again this long after.
	PASSED = 0.25,
	-- Turns round him, in degrees, and how far inside a gap counts as in it.
	TURN = 5,
	INSIDE = 4,
	-- A patch may lie when it leaves each this many cells to come to, or this share of what they had.
	ROOM = 60,
	KEEPS = 0.6,
})

local TURNS = 360 // Tune.TURN

-- Block: its place in the set; a platform may be several, of one Number. IsEdge: not all eight round it are floor.
export type TCell = { At: vector, Block: number, Number: number, IsEdge: boolean, Walks: { number }, Jumps: { number } }
-- Cells in the order they can be come to, and the seconds to each, by cell.
export type TReach = { Order: { number }, Times: { [number]: number } }
-- His pull while they run: seconds from now it holds, and how fast (studs a second).
export type TPull = { From: number, Till: number, Speed: number }

local FLAT = vector.create(1, 0, 1)

local field: Types.TField? = nil
-- The set the cells are cut from.
local made: { Types.TPlatform }? = nil
local cells: { TCell } = {}
local middles: { vector } = {}
-- As of `readAt`: seconds each block stays dry, and until when a cell is under his lava, in seconds from then (nil: under none). A
-- strip is no place to stand but may be crossed, a disc is not.
local readAt, readPatches = -1, 0
local dryFor: { number } = {}
local lavaTill: { [number]: number } = {}
local isDisc: { [number]: boolean } = {}

-- What of his stands on the platforms (a prism, a slab), so wide, and the cells it takes.
local solids: { { At: vector } } = {}
local solidRadius = 0
local isSolid: { [number]: boolean } = {}
-- The cells a stone post stands on, for the posts there were at `postsAt`.
local isPost: { [number]: boolean } = {}
local postsAt = -1

type TKept = { At: number, Feet: vector, Reach: TReach }
local kept: { [any]: TKept } = {}

function Escape.Bind(lent: Types.TField)
	field = lent
end

-- What stands is walked round: `list` as his kind keeps it, each `radius` wide.
function Escape.Solids(list: { { At: vector } }, radius: number)
	solids, solidRadius = list, radius
end

local function cut(platforms: { Types.TPlatform })
	table.clear(cells)
	table.clear(middles)
	table.clear(kept)
	readAt = -1
	local size = Tune.CELL
	local at: { [number]: { [number]: number } } = {}
	for block, platform in platforms do
		local frame, half = platform.Frame, platform.Size / 2
		local up = frame.UpVector * half.Y
		middles[block] = vector.create(frame.X + up.X, frame.Y + up.Y, frame.Z + up.Z)
		local wide = math.sqrt(half.X * half.X + half.Z * half.Z)
		local right, look = frame.RightVector, frame.LookVector
		for x = math.ceil((frame.X - wide) / size), math.floor((frame.X + wide) / size) do
			for z = math.ceil((frame.Z - wide) / size), math.floor((frame.Z + wide) / size) do
				local offX, offZ = x * size - frame.X, z * size - frame.Z
				if math.abs(offX * right.X + offZ * right.Z) > half.X - Tune.INSET then continue end
				if math.abs(offX * look.X + offZ * look.Z) > half.Z - Tune.INSET then continue end
				local column = at[x] or {}
				at[x] = column
				if column[z] then continue end
				local top = vector.create(x * size, middles[block].y, z * size)
				table.insert(
					cells,
					{ At = top, Block = block, Number = platform.Number, IsEdge = false, Walks = {}, Jumps = {} }
				)
				column[z] = #cells
			end
		end
	end

	local far = Tune.JUMP * Tune.WALK / size
	local steps = math.floor(far)
	for _, cell in cells do
		local x, z = math.round(cell.At.x / size), math.round(cell.At.z / size)
		local isEdge = false
		for stepX = -1, 1 do
			for stepZ = -1, 1 do
				if stepX == 0 and stepZ == 0 then continue end
				local column = at[x + stepX]
				local other = if column then column[z + stepZ] else nil
				if other then
					table.insert(cell.Walks, other)
				else
					isEdge = true
				end
			end
		end
		if not isEdge then continue end
		cell.IsEdge = true
		for stepX = -steps, steps do
			local column = at[x + stepX]
			if not column then continue end
			for stepZ = -steps, steps do
				local other = column[z + stepZ]
				local stepped = stepX * stepX + stepZ * stepZ
				if not other or stepped > far * far then continue end
				if cells[other].Number ~= cell.Number then
					table.insert(cell.Jumps, other)
				elseif cells[other].Block ~= cell.Block and stepped > 2 and stepped <= Tune.SEAM then
					-- One platform's two blocks, no cell on the seam between them: walked over.
					table.insert(cell.Walks, other)
				end
			end
		end
	end
end

local function isInPatch(patch: Types.TPatch, point: vector): boolean
	local offset = (point - patch.At) * FLAT
	local to = patch.To
	if not to then return vector.magnitude(offset) < patch.Size end
	local along = (to - patch.At) * FLAT
	local lengthSq = vector.dot(along, along)
	local u = if lengthSq > 0 then math.clamp(vector.dot(offset, along) / lengthSq, 0, 1) else 0
	return vector.magnitude(offset - along * u) < patch.Size / 2
end

-- Whether he is fought on platforms now, with all that is asked below read up to `now`.
local function read(giant: Types.TGiant, now: number): boolean
	local lent = field
	local platforms = if lent and lent.Platforms then lent.Platforms() else nil
	if not lent or not platforms or #platforms == 0 then
		made = nil
		return false
	end
	if platforms ~= made then
		made = platforms
		cut(platforms)
		postsAt = -1
	end
	if postsAt ~= Posts.Version then
		postsAt, readAt = Posts.Version, -1
		table.clear(isPost)
		table.clear(kept)
		for index, cell in cells do
			if Posts.IsNear(cell.At, Tune.POST) then isPost[index] = true end
		end
	end
	if readAt == now and readPatches == #giant.Lava.Patches then return true end
	readAt, readPatches = now, #giant.Lava.Patches
	for block, middle in middles do
		dryFor[block] = lent.DryFor(middle.x, middle.z, middle.y)
	end
	table.clear(lavaTill)
	table.clear(isDisc)
	table.clear(isSolid)
	for index in isPost do
		isSolid[index] = true
	end
	for _, solid in solids do
		for index, cell in cells do
			if vector.magnitude((cell.At - solid.At) * FLAT) < solidRadius + Tune.BODY then isSolid[index] = true end
		end
	end
	for _, patch in giant.Lava.Patches do
		for index, cell in cells do
			if not isInPatch(patch, cell.At) then continue end
			lavaTill[index] = math.max(lavaTill[index] or 0, patch.Until - now)
			if not patch.To then isDisc[index] = true end
		end
	end

	return true
end

function Escape.IsOn(): boolean
	return field ~= nil and field.Platforms ~= nil and #field.Platforms() > 0
end

-- Seconds from cell to cell by `offset` with `pull` studs a second towards `inward`.
local function secondsOver(offset: vector, inward: vector, pull: number): number
	local far = vector.magnitude(offset)
	if pull == 0 then return far / Tune.WALK end
	local with = vector.dot(offset, inward) * pull
	local left = Tune.WALK * Tune.WALK - pull * pull
	return (math.sqrt(with * with + left * far * far) - with) / left
end

-- `strikes`: when a blow on its way comes to each cell (nil: never), in seconds from as they set out.
local function walk(giant: Types.TGiant, feet: vector, pull: TPull?, strikes: { [number]: number }?): TReach
	local order: { number }, times: { [number]: number } = {}, {}
	local buckets: { { number } } = {}
	local best: { [number]: number } = {}
	local function offer(index: number, time: number)
		if isSolid[index] or time > Tune.MOST or time >= (best[index] or math.huge) then return end
		if time > dryFor[cells[index].Block] - Tune.STARTS then return end
		local struck = if strikes then strikes[index] else nil
		if struck and time > struck and time < struck + Tune.PASSED then return end
		best[index] = time
		local step = time // Tune.STEP + 1
		local bucket = buckets[step]
		if bucket then
			table.insert(bucket, index)
		else
			buckets[step] = { index }
		end
	end
	-- Whoever is out of his lava does not set out through it: a cell beside them that is under it is no way of theirs.
	local isIn = false
	for _, patch in giant.Lava.Patches do
		isIn = isIn or not patch.To and isInPatch(patch, feet)
	end
	local isOn = false
	local either: { boolean } = if isIn then { true } else { false, true }
	for _, isLava in either do
		for _, near in { Tune.NEAR, Tune.REACH } do
			for index, cell in cells do
				local far = vector.magnitude((cell.At - feet) * FLAT)
				-- (By a prism the nearest cells are in it.)
				if far >= near or dryFor[cell.Block] <= 0 or isSolid[index] then continue end
				if isDisc[index] and not isLava then continue end
				isOn = true
				offer(index, far / Tune.WALK)
			end
			if isOn then break end
		end
		if isOn then break end
	end

	local root, ring = giant.Root, giant.Lava.Ring
	for step = 1, Tune.MOST // Tune.STEP + 1 do
		local bucket = buckets[step]
		if not bucket then continue end
		-- (It may grow as it is gone through: a cell right by.)
		local place = 1
		while place <= #bucket do
			local index = bucket[place]
			place += 1
			local time = best[index]
			if times[index] or time // Tune.STEP + 1 ~= step then continue end
			times[index] = time
			table.insert(order, index)
			local cell = cells[index]
			local struck = if strikes then strikes[index] else nil
			local inward = (root - cell.At) * FLAT
			inward /= math.max(vector.magnitude(inward), 0.1)
			local isPulled = pull and time + Tune.STARTS >= pull.From and time + Tune.STARTS < pull.Till
			local speed = if pull and isPulled then pull.Speed else 0
			local function go(to: number, isJump: boolean)
				if times[to] then return end
				local at = cells[to].At
				local over = secondsOver((at - cell.At) * FLAT, inward, speed)
				if isJump and over > Tune.JUMP then return end
				local there = time + over
				-- They are off it before the blow comes, or it has gone by.
				if struck and time <= struck and there > struck then return end
				if isDisc[to] and not isDisc[index] and lavaTill[to] > there then return end
				if ring then
					local out = vector.magnitude((at - root) * FLAT)
					local reach = math.min(ring.Reach + ring.Speed * (there + Tune.STARTS), ring.To)
					if out < reach and out < vector.magnitude((cell.At - root) * FLAT) then return end
				end
				offer(to, there)
			end
			for _, to in cell.Walks do
				go(to, false)
			end
			for _, to in cell.Jumps do
				go(to, true)
			end
		end
	end

	return { Order = order, Times = times }
end

-- Where whoever is at `feet` can come to, kept for `key` a moment.
local function reachOf(giant: Types.TGiant, key: any, feet: vector, now: number): TReach
	local had = kept[key]
	if had and now - had.At < Tune.KEPT and vector.magnitude((had.Feet - feet) * FLAT) < Tune.MOVED then
		return had.Reach
	end
	local reach = walk(giant, feet)
	kept[key] = { At = now, Feet = feet, Reach = reach }
	return reach
end

-- Whether a cell is floor to stand on from `lands` seconds from now.
local function isHeld(giant: Types.TGiant, index: number, lands: number): boolean
	if dryFor[cells[index].Block] < lands + Tune.DRY_AFTER then return false end
	if lavaTill[index] and lavaTill[index] > lands then return false end
	local ring = giant.Lava.Ring
	if not ring then return true end
	local out = vector.magnitude((cells[index].At - giant.Root) * FLAT)
	return out > math.min(ring.Reach + ring.Speed * (lands + Tune.DRY_AFTER), ring.To)
end

local function spareOf(giant: Types.TGiant, reach: TReach, isStruck: (at: vector) -> boolean, lands: number): number
	for _, index in reach.Order do
		if isStruck(cells[index].At) or not isHeld(giant, index, lands) then continue end
		return lands - Tune.STARTS - reach.Times[index]
	end

	return -math.huge
end

-- Whether everybody a blow finds gets out of it: `isStruck` says where it is, `lands` how many seconds after its mark shows a
-- place in it is struck. Asked of where they stand now and, with `ahead`, of where they will be as it shows.
function Escape.IsFair(
	giant: Types.TGiant,
	now: number,
	isStruck: (at: vector) -> boolean,
	lands: number | ((at: vector) -> number),
	ahead: { [any]: vector }?
): boolean
	if not read(giant, now) then return true end
	local function has(key: any, feet: vector): boolean
		if not isStruck(feet) then return true end
		local seconds = if type(lands) == "number" then lands else lands(feet)
		return spareOf(giant, reachOf(giant, key, feet, now), isStruck, seconds) >= Tune.SPARE
	end
	for _, watched in giant.Watch.List do
		if watched.IsOut then continue end
		if not has(watched.Entity, watched.Feet) then return false end
		local there = if ahead then ahead[watched.Entity] else nil
		-- (Kept apart from the way from where they stand.)
		if there and not has(watched, there) then return false end
	end

	return true
end

-- Whom a blow that comes whatever happens would find with no way out of it: it leaves them alone (Blows' `Shared`).
function Escape.Stuck(
	giant: Types.TGiant,
	now: number,
	isStruck: (at: vector) -> boolean,
	lands: number
): { [any]: boolean }
	local stuck: { [any]: boolean } = {}
	if not read(giant, now) then return stuck end
	for _, watched in giant.Watch.List do
		if watched.IsOut then continue end
		if not isStruck(watched.Feet) then continue end
		local reach = reachOf(giant, watched.Entity, watched.Feet, now)
		if spareOf(giant, reach, isStruck, lands) < Tune.SPARE then stuck[watched.Entity] = true end
	end

	return stuck
end

-- The same for a blow that goes over the floor (a light that turns): `strikesAt` says when it passes a place, in seconds from now,
-- nil where it never does; it is told `shown` seconds from now. Whoever it has gone past is out of it.
function Escape.IsOutrun(giant: Types.TGiant, now: number, strikesAt: (at: vector) -> number?, shown: number): boolean
	if not read(giant, now) then return true end
	local less = shown + Tune.STARTS + Tune.SPARE
	local strikes: { [number]: number } = {}
	for index, cell in cells do
		local at = strikesAt(cell.At)
		-- (Told too late for it is not gone by.)
		if at then strikes[index] = math.max(at - less, 0) end
	end
	for _, watched in giant.Watch.List do
		if watched.IsOut then continue end
		local isOut = false
		local reach = walk(giant, watched.Feet, nil, strikes)
		for _, index in reach.Order do
			local struck, time = strikes[index], reach.Times[index]
			if struck and time <= struck or not isHeld(giant, index, time) then continue end
			isOut = true
			break
		end
		if not isOut then return false end
	end

	return true
end

-- The same from every place of every platform, whoever stands where, over dry floor alone (none of his lava asked): what holds for a set
-- of platforms once holds as long as they stand. Nobody is counted on to come through behind it.
function Escape.IsOutrunByAll(
	giant: Types.TGiant,
	now: number,
	strikesAt: (at: vector) -> number?,
	shown: number
): boolean
	if not read(giant, now) then return true end
	local less = shown + Tune.STARTS + Tune.SPARE
	-- The latest anybody may be at a cell and still get out, in seconds from as they set out: back from where it never comes.
	local latest: { [number]: number } = {}
	local buckets: { { number } } = {}
	local last = 1
	local function offer(index: number, time: number)
		if time < 0 or time <= (latest[index] or -1) then return end
		latest[index] = time
		local step = time // Tune.STEP + 1
		last = math.max(last, step)
		local bucket = buckets[step]
		if bucket then
			table.insert(bucket, index)
		else
			buckets[step] = { index }
		end
	end
	local strikes: { [number]: number } = {}
	local longest = 0
	for index, cell in cells do
		if dryFor[cell.Block] <= 0 or isPost[index] then continue end
		local at = strikesAt(cell.At)
		if not at then continue end
		strikes[index] = math.max(at - less, 0)
		longest = math.max(longest, strikes[index])
	end
	for index, cell in cells do
		if dryFor[cell.Block] > 0 and not isPost[index] and not strikes[index] then
			offer(index, longest + Tune.JUMP * 2)
		end
	end
	-- Whoever is on `from` in time gets onto `cell`, which has to be left by `time`.
	local function back(from: number, cell: TCell, time: number, isJump: boolean)
		local struck = strikes[from]
		if not struck then return end
		local over = vector.magnitude((cells[from].At - cell.At) * FLAT) / Tune.WALK
		if isJump and over > Tune.JUMP then return end
		-- As `walk` has it: they are off it, and down, before the blow comes to it.
		offer(from, math.min(struck, time) - over)
	end
	for step = last, 1, -1 do
		local bucket = buckets[step]
		if not bucket then continue end
		-- (It may grow as it is gone through: a cell right by.)
		local place = 1
		while place <= #bucket do
			local index = bucket[place]
			place += 1
			local time = latest[index]
			if time // Tune.STEP + 1 ~= step then continue end
			local cell = cells[index]
			for _, from in cell.Walks do
				back(from, cell, time, false)
			end
			for _, from in cell.Jumps do
				back(from, cell, time, true)
			end
		end
	end
	for index in strikes do
		if not latest[index] then return false end
	end

	return true
end

-- Whether everybody gets further than `radius` from him by `lands`, `pull` on them the while.
function Escape.IsOutPulled(giant: Types.TGiant, now: number, radius: number, lands: number, pull: TPull): boolean
	if not read(giant, now) then return true end
	local function isStruck(at: vector): boolean
		return vector.magnitude((at - giant.Root) * FLAT) < radius
	end
	for _, watched in giant.Watch.List do
		if watched.IsOut then continue end
		if not isStruck(watched.Feet) then continue end
		if spareOf(giant, walk(giant, watched.Feet, pull), isStruck, lands) < Tune.SPARE then return false end
	end

	return true
end

-- What each has to spare to dry floor in a gap `half` degrees each side of a turn round him, by player and by turn (TurnOf): he
-- strikes all between his gaps in `lands` seconds, by how far out it is. `waits`: how long whoever stands so far out has to stay
-- where they are first (the ring before is still to go by). nil with no platforms up.
function Escape.Gaps(
	giant: Types.TGiant,
	now: number,
	half: number,
	lands: (out: number) -> number,
	pull: TPull?,
	waits: ((out: number) -> number)?
): { { number } }?
	if not read(giant, now) then return nil end
	local spares: { { number } } = {}
	local inside = (half - Tune.INSIDE) // Tune.TURN
	for _, watched in giant.Watch.List do
		if watched.IsOut then continue end
		local reach = if pull
			then walk(giant, watched.Feet, pull)
			else reachOf(giant, watched.Entity, watched.Feet, now)
		-- (Off every platform, in the lava: nobody else goes without gaps for them.)
		if #reach.Order == 0 then continue end
		local at = table.create(TURNS, -math.huge)
		local _, from = Watch.Round(giant.Root, watched.Feet)
		local starts = math.max(Tune.STARTS, if waits then waits(from) else 0)
		for _, index in reach.Order do
			local degrees, out = Watch.Round(giant.Root, cells[index].At)
			-- What is nearest him is struck first: their way there may go by it.
			local seconds = lands(math.min(out, from))
			if not isHeld(giant, index, seconds) then continue end
			local turn = Escape.TurnOf(degrees)
			at[turn] = math.max(at[turn], seconds - starts - reach.Times[index])
		end
		local spare = table.create(TURNS, -math.huge)
		for turn = 1, TURNS do
			for step = -inside, inside do
				spare[turn] = math.max(spare[turn], at[(turn - 1 + step) % TURNS + 1])
			end
		end
		table.insert(spares, spare)
	end

	return spares
end

-- Whom a ring round him with gaps would find with no floor in reach at all (in his lava, far from every platform).
function Escape.Lost(giant: Types.TGiant, now: number): { [any]: boolean }
	local lost: { [any]: boolean } = {}
	if not read(giant, now) then return lost end
	for _, watched in giant.Watch.List do
		if watched.IsOut then continue end
		if #reachOf(giant, watched.Entity, watched.Feet, now).Order == 0 then lost[watched.Entity] = true end
	end

	return lost
end

-- The place of `degrees` in what Gaps answers.
function Escape.TurnOf(degrees: number): number
	return math.round(degrees / Tune.TURN) % TURNS + 1
end

-- The share of the floor that is up further than `out` from him.
function Escape.ShareBeyond(giant: Types.TGiant, now: number, out: number): number
	if not read(giant, now) then return 1 end
	local count = 0
	for _, cell in cells do
		if vector.magnitude((cell.At - giant.Root) * FLAT) > out then
			count += 1
		end
	end

	return count / math.max(#cells, 1)
end

-- Whether `patch` of his lava, lying too, would leave somebody hardly any floor to come to.
function Escape.IsShutting(giant: Types.TGiant, now: number, patch: Types.TPatch): boolean
	if not read(giant, now) then return false end
	for _, watched in giant.Watch.List do
		if watched.IsOut then continue end
		local had, left = 0, 0
		for _, index in reachOf(giant, watched.Entity, watched.Feet, now).Order do
			if not isHeld(giant, index, 0) then continue end
			had += 1
			if not isInPatch(patch, cells[index].At) then
				left += 1
			end
		end
		if left < Tune.ROOM and left < had * Tune.KEEPS then return true end
	end

	return false
end

-- Every cell of floor that is up.
function Escape.Cells(giant: Types.TGiant, now: number): { TCell }
	if not read(giant, now) then return {} end
	return cells
end

-- Whether the floor at `at` is dry for `seconds`.
function Escape.IsDry(at: vector, seconds: number): boolean
	return field == nil or field.DryFor(at.x, at.z, at.y) >= seconds
end

return Escape
