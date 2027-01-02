-- The platforms a giant is fought on (PlanDeep.md section 8), for giant.luau's COURSE=<field/course/<Map>_<wave>.json>: the ground lent to
-- him, its sinking and flooding, and the way over it in steps of a stud, on foot and by jump. Its own cells and its own walk, not
-- the server's Escape: one checks the other.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local WALK = 22
-- Three quarters of the longest a plain player is in the air (JumpPower 50, gravity 196.2: 0.51 s).
local JUMP, AIR = 0.385, 0.51
local STEP, MOST = 0.02, 5
local PASSED = 0.4

local FLAT = vector.create(1, 0, 1)

local course = {}

type TSlab = {
	Number: number,
	At: vector,
	Right: vector,
	Back: vector,
	Wide: number,
	Deep: number,
	Level: number?,
	Sinks: boolean,
	Near: { number },
}
type TCell = { At: vector, Slab: number, Number: number, Walks: { number }, Jumps: { number } }

function course.Load(path: string, pools: { [string]: any }): any
	local raw = serde.decode("json", fs.readFile(path))
	local pool = pools[raw.Map]
	local slabs: { TSlab } = {}
	for _, row in raw.Course do
		if row.after or row.waves then continue end
		local yaw = math.rad(row.yaw)
		table.insert(slabs, {
			Number = row.n,
			At = vector.create(row.x - pool.x, 0, row.z - pool.z),
			Right = vector.create(math.cos(yaw), 0, -math.sin(yaw)),
			Back = vector.create(math.sin(yaw), 0, math.cos(yaw)),
			Wide = row.w / 2,
			Deep = row.d / 2,
			Level = row.level,
			Sinks = row.sinks == true,
			Near = row.near or {},
		})
	end

	local self: any = { Slabs = slabs, Map = raw.Map, Giant = raw.Giant, Level = 0, LevelAt = math.huge, HeldTill = 0 }
	-- By a platform's number: how long it has been stood on, and when it was told to sink.
	local stood: { [number]: number } = {}
	local sunk: { [number]: number } = {}
	local nears: { [number]: { number } } = {}
	for _, slab in slabs do
		nears[slab.Number] = slab.Near
	end

	local function isOver(slab: TSlab, x: number, z: number, past: number): boolean
		local offset = vector.create(x, 0, z) - slab.At
		return math.abs(vector.dot(offset, slab.Right)) <= slab.Wide + past
			and math.abs(vector.dot(offset, slab.Back)) <= slab.Deep + past
	end
	-- Seconds a slab still stands: 0 for one that is under.
	local function leftOf(slab: TSlab, now: number): number
		local level = slab.Level
		if level and level <= self.Level then
			if level < self.Level or now >= self.LevelAt then return 0 end
			return self.LevelAt - now
		end
		local told = sunk[slab.Number]
		if not told or now >= told + 1.5 + 6 then return math.huge end
		return math.max(told + 1.5 - now, 0)
	end
	function self.SlabAt(x: number, z: number, now: number, past: number?): TSlab?
		for _, slab in slabs do
			if isOver(slab, x, z, past or 0) and leftOf(slab, now) > 0 then return slab end
		end
		return nil
	end
	function self.DryFor(x: number, z: number, now: number): number
		local most = 0
		for _, slab in slabs do
			if isOver(slab, x, z, 0) then most = math.max(most, leftOf(slab, now)) end
		end
		return most
	end

	-- As DeepService lends it: another table when the set is another.
	local lent, lentKey = {}, ""
	function self.Platforms(now: number): { any }
		local key = {}
		for index, slab in slabs do
			if leftOf(slab, now) > 0 then table.insert(key, index) end
		end
		local name = table.concat(key, " ")
		if name == lentKey then return lent end
		lentKey, lent = name, {}
		for _, index in key do
			local slab = slabs[index]
			local at, right, back = slab.At, slab.Right, slab.Back
			table.insert(lent, {
				Number = slab.Number,
				Frame = CFrame.new(at.x, -1, at.z, right.x, 0, back.x, 0, 1, 0, right.z, 0, back.z),
				Size = Vector3.new(slab.Wide * 2, 2, slab.Deep * 2),
				Near = slab.Near,
			})
		end
		return lent
	end

	function self.Reset()
		table.clear(stood)
		table.clear(sunk)
		self.Level, self.LevelAt, self.HeldTill = 0, math.huge, 0
	end
	-- One stood on for five seconds shakes, and goes under, with a neighbour that stays and none that goes.
	function self.Step(now: number, dt: number, feet: { vector })
		local isStood: { [number]: boolean } = {}
		for _, at in feet do
			local slab = self.SlabAt(at.x, at.z, now)
			if slab and slab.Sinks then isStood[slab.Number] = true end
		end
		for number in isStood do
			stood[number] = (stood[number] or 0) + dt
			if stood[number] < 5 or now < self.HeldTill then continue end
			local isGoing, hasNear = sunk[number] ~= nil and now < sunk[number] + 7.5, false
			for _, near in nears[number] do
				if sunk[near] and now < sunk[near] + 7.5 then
					isGoing = true
				else
					hasNear = true
				end
			end
			if isGoing or not hasNear then continue end
			sunk[number], stood[number] = now, 0
		end
		for number in stood do
			if not isStood[number] then stood[number] = nil end
		end
	end

	-- ============================== The way over it ==============================

	local cells: { TCell } = {}
	local at: { [number]: { [number]: number } } = {}
	for x = -75, 75 do
		at[x] = {}
		for z = -75, 75 do
			for index, slab in slabs do
				if not isOver(slab, x, z, -0.3) then continue end
				table.insert(
					cells,
					{ At = vector.create(x, 0, z), Slab = index, Number = slab.Number, Walks = {}, Jumps = {} }
				)
				at[x][z] = #cells
				break
			end
		end
	end
	local far = JUMP * WALK
	for _, cell in cells do
		local isEdge = false
		for x = -1, 1 do
			for z = -1, 1 do
				if x == 0 and z == 0 then continue end
				local other = (at[cell.At.x + x] or {})[cell.At.z + z]
				if other then
					table.insert(cell.Walks, other)
				else
					isEdge = true
				end
			end
		end
		if not isEdge then continue end
		for x = -8, 8 do
			for z = -8, 8 do
				local other = (at[cell.At.x + x] or {})[cell.At.z + z]
				if not other or x * x + z * z > far * far then continue end
				if cells[other].Number ~= cell.Number then
					table.insert(cell.Jumps, other)
				elseif cells[other].Slab ~= cell.Slab and x * x + z * z <= 5 then
					-- Over the seam of two blocks of one platform.
					table.insert(cell.Walks, other)
				end
			end
		end
	end
	self.Cells = cells

	function self.CellAt(feet: vector, within: number?): number?
		local best, nearest = nil, within or 3
		for index, cell in cells do
			local off = vector.magnitude((cell.At - feet) * FLAT)
			if off < nearest then
				best, nearest = index, off
			end
		end
		return best
	end

	-- The soonest way from `feet` to a cell nothing comes to: `strikes` when a blow comes to a cell (seconds from now, nil never; and
	-- when the last one does, if more than one),
	-- `isShut` where nobody can stand or pass, `pull` { From, Till, Speed } towards the middle. The cells on the way and the seconds it
	-- takes; nil with none.
	function self.Way(
		feet: vector,
		now: number,
		strikes: (at: vector) -> (number?, number?),
		isShut: ((at: vector) -> boolean)?,
		pull: any?,
		isGoal: ((at: vector) -> boolean)?
	): ({ number }?, number?)
		local best: { [number]: number }, from: { [number]: number }, done: { [number]: boolean } = {}, {}, {}
		local struckAt: { [number]: any }, lastAt: { [number]: number } = {}, {}
		local buckets: { { number } } = {}
		local left: { [number]: number } = {}
		for index, slab in slabs do
			left[index] = leftOf(slab, now)
		end
		local function comes(index: number): number?
			local known = struckAt[index]
			if known == nil then
				local first, last = strikes(cells[index].At)
				known = first or false
				lastAt[index] = last or 0
				struckAt[index] = known
			end
			return if known then known else nil
		end
		local function offer(index: number, time: number, by: number?)
			if time > MOST or time >= (best[index] or math.huge) or time > left[cells[index].Slab] then return end
			if self.IsShut and self.IsShut(cells[index].At) then return end
			-- (Whoever stands in his lava as they set out gets out of it.)
			if isShut and by and isShut(cells[index].At) and not isShut(cells[by].At) then return end
			local struck = comes(index)
			if struck and time > struck and time < struck + PASSED then return end
			best[index], from[index] = time, by
			local step = time // STEP + 1
			local bucket = buckets[step] or {}
			buckets[step] = bucket
			table.insert(bucket, index)
		end
		for _, within in { 1.6, 14 } do
			local isOn = false
			for index, cell in cells do
				local off = vector.magnitude((cell.At - feet) * FLAT)
				if off >= within or left[cell.Slab] <= 0 then continue end
				isOn = true
				offer(index, off / WALK)
			end
			if isOn then break end
		end
		for step = 1, MOST // STEP + 1 do
			local bucket = buckets[step]
			if not bucket then continue end
			local place = 1
			while place <= #bucket do
				local index = bucket[place]
				place += 1
				local time = best[index]
				if done[index] or time // STEP + 1 ~= step then continue end
				done[index] = true
				local cell = cells[index]
				local struck = comes(index)
				if
					(not struck or time > struck and time > lastAt[index])
					and left[cell.Slab] > time + 1.5
					and (not isGoal or isGoal(cell.At))
				then
					local way = { index }
					while from[way[1]] do
						table.insert(way, 1, from[way[1]])
					end
					return way, time
				end
				local out = math.max(vector.magnitude(cell.At), 0.1)
				local speed = if pull and time >= pull.From and time < pull.Till then pull.Speed else 0
				local function go(to: number, isJump: boolean)
					if done[to] then return end
					local offset = cells[to].At - cell.At
					local long = vector.magnitude(offset)
					local over = long / WALK
					if speed > 0 then
						local with = vector.dot(offset, cell.At / -out) * speed
						local rest = WALK * WALK - speed * speed
						over = (math.sqrt(with * with + rest * long * long) - with) / rest
					end
					if isJump and over > JUMP then return end
					if struck and time <= struck and time + over > struck then return end
					offer(to, time + over, index)
				end
				for _, to in cell.Walks do
					go(to, false)
				end
				for _, to in cell.Jumps do
					go(to, true)
				end
			end
		end
		return nil, nil
	end
	self.Air = AIR
	return self
end

-- ============================== Every blow at every place of every platform ==============================

-- What `kind` of giant can lay at somebody standing at `at`: its name, the seconds from its mark, and where it strikes. `pull` as Way's.
type TBlow = { Name: string, Lands: number, IsIn: (at: vector) -> boolean, Pull: any? }

local function circle(name: string, at: vector, radius: number, lands: number): TBlow
	return {
		Name = name,
		Lands = lands,
		IsIn = function(point)
			return vector.magnitude((point - at) * FLAT) < radius
		end,
	}
end
local function strip(name: string, from: vector, to: vector, wide: number, lands: number): TBlow
	local along = to - from
	return {
		Name = name,
		Lands = lands,
		IsIn = function(point)
			local u = math.clamp(vector.dot(point - from, along) / vector.dot(along, along), 0, 1)
			return vector.magnitude(point - from - along * u) < wide / 2
		end,
	}
end

local function box(name: string, at: vector, way: vector, clap: any, lands: number): TBlow
	local aside = vector.create(way.z, 0, -way.x)
	return {
		Name = name,
		Lands = lands,
		IsIn = function(point)
			local offset = point - at
			return math.abs(vector.dot(offset, way)) < clap.Long / 2
				and math.abs(vector.dot(offset, aside)) < clap.Wide / 2
		end,
	}
end

function course.BlowsAt(kind: string, core: any, at: vector): { TBlow }
	local list: { TBlow } = {}
	local out = vector.magnitude(at)
	local radial = at / out
	local across = vector.create(radial.z, 0, -radial.x)
	local function put(blow: TBlow)
		table.insert(list, blow)
	end
	if kind == "Crystal" then
		local slam, sweep, spear, dive = core.Crystal.Slam, core.Crystal.Sweep, core.Crystal.Spear, core.Crystal.Dive
		for _, aside in { -3, 0, 3 } do
			local off = math.asin(aside / out)
			local yaw = math.atan2(at.x, at.z) + off
			local way = vector.create(math.sin(yaw), 0, math.cos(yaw))
			local lands = slam.Hit - slam.Shown + math.max(out - slam.AtOnce, 0) / slam.Speed
			put(strip("Slam", way * 15, way * slam.Far, slam.Width, lands))
		end
		for _, turn in { 74, 50, 25, 0, -20, -38 } do
			local seconds = sweep.From
			while seconds < sweep.To and core.SweepTurn(seconds) > turn do
				seconds += 0.01
			end
			put({
				Name = "Sweep",
				Lands = seconds,
				IsIn = function(point)
					local far = vector.magnitude(point)
					if far <= sweep.Out.Inner or far >= sweep.Out.Outer then return false end
					local off = math.deg(math.atan2(point.x, point.z) - math.atan2(at.x, at.z))
					off = (off + 180) % 360 - 180 + turn
					return off <= sweep.FromTurn and off >= sweep.ToTurn
				end,
			})
		end
		local lands = 2.2 - spear.Shown
		for _, wide in { false, true } do
			local radius = if wide then spear.WideRadius else spear.Radius
			local lava = if wide then spear.WideLavaRadius else spear.LavaRadius
			local name = if wide then "Spear 11" else "Spear 7"
			if out < spear.Nearest then continue end
			for _, moved in { vector.zero, across * 3, -across * 3 } do
				put(circle(name, at + moved, radius, lands))
				put(circle(name .. " lava", at + moved, lava, lands + spear.LavaAfter))
			end
		end
		put(circle("Dive", vector.zero, dive.Radius, dive.Under + dive.Set))
	elseif kind == "Molten" then
		local molten = core.Molten
		put(
			circle("Prism", at, molten.Prisms.Radius, molten.Prisms.Offs[1] + molten.Prisms.Flight - molten.Prisms.Snap)
		)
		put(strip("Ray", radial * 20, at + radial * 25, 6, molten.Ray.Fire - molten.Ray.Shown))
		put(strip("Ray", at - across * 30, at + across * 30, 6, molten.Ray.Fire - molten.Ray.Shown))
		local lands = molten.Hammer.Hit - molten.Hammer.Shown
		local lines = {}
		for _, side in { -30, 30 } do
			local yaw = math.atan2(at.x, at.z) + math.rad(side)
			local from = vector.create(math.sin(yaw), 0, math.cos(yaw)) * 15
			local way = vector.normalize(at - from)
			table.insert(lines, strip("", from, at + way * molten.Hammer.Past, molten.Hammer.Width, lands))
		end
		put({
			Name = "Hammer",
			Lands = lands,
			IsIn = function(point)
				return lines[1].IsIn(point) or lines[2].IsIn(point)
			end,
		})
		put(circle("Hammer's head", at, molten.Hammer.HeadRadius, lands))
		put(circle("Drip", at, molten.Hammer.DripRadius, lands + molten.Hammer.DripAfter))
	else
		local his = core.Shattered
		put(circle("Fist 9", at, his.Hunt.Radius, his.Hunt.Fist))
		put(circle("Fist 5.5", at, his.Hunt.SmallRadius, his.Hunt.Fist))
		put(box("Clap", at, across, his.Clap, his.Clap.Meet1))
		put(box("Clap 2", at, radial, his.Clap, his.Clap.Meet2 - his.Clap.Show2))
		put(circle("Cage", at, his.Cage.Radius, his.Cage.Shut))
		put(circle("Slab", at, his.Rip.Radius, his.Rip.Lead))
		for _, speed in { 11, 8, 6, 4.5 } do
			local ring = circle(`Collapse {speed}`, vector.zero, his.Collapse.Radius, his.Collapse.Slam)
			ring.Pull = { From = his.Collapse.PullFrom, Till = his.Collapse.PullTo, Speed = speed }
			put(ring)
		end
	end
	return list
end

return course
