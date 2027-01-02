-- The tide of a giant's fight, played on the ground deepfloor.luau has just made (DeepService/Tide, DeepController/Tide and coreTide:
-- the real files). Asks that nobody is left off the platforms as he comes, that his entrance burns nobody, that while he is up
-- every floor burns but a platform and nobody standing still on one does, that who comes in or is stood up lands on one, that the
-- crowd's grid keeps every link and is given back to the last number, on the server and on a client of its own, and that a
-- giant called by command, taken off, skipped, or stopped by a reset leaves nothing behind.
--
-- With no `Course` in the ground's file yet, field's draft is read (Assets/effects/core/field/course/<Map>_<wave>.json), or one
-- is made up: a check of this code, not of the platforms.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local FLAT = Vector3.new(1, 0, 1)

return function(T: any)
	local H, check, map, Round = T.H, T.check, T.map, T.Round
	local ArenaCore, DeepCore, TimeCore = T.ArenaCore, T.DeepCore, T.TimeCore
	local DeepService = T.DeepService
	local coreTide = H.require("ReplicatedStorage/Shared/Utils/coreTide")
	local Tide = H.require("ServerScriptService/Server/Services/DeepService/Tide")
	local Client = H.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/DeepController/Tide")
	local EDeepActs = H.require("ReplicatedStorage/Types/Enums/EDeepActs")
	local MapsCore = H.require("ReplicatedStorage/GlobalShared/Core/MapsCore")
	local EPhases, Tune = coreTide.EPhases, coreTide.Tune
	local random = H.Random.new(11)
	local stage = DeepService.Stage
	local number = stage + 1
	local dataId = MapsCore.DEEP.Giants[number]
	if not dataId then return end
	local name = `giant {number}`
	local center = DeepCore.PoolOf(map.Name).Center

	-- ============================== The platforms

	local raw = DeepCore.Raw(map.Name, stage)
	local from = "its file's"
	if not raw.Course then
		local path = `Assets/effects/core/field/course/{map.Name}_{number * 20}.json`
		if fs.isFile(path) then
			raw.Course = serde.decode("json", fs.readFile(path)).Course
			from = "field's draft"
		else
			-- Two rings, on whatever floor is there.
			local rows = {}
			for ring, out in { 24, 38 } do
				local count = 8 + ring * 3
				for index = 1, count do
					local turn = (index + ring / 2) / count * 2 * math.pi
					local x, z = center.X + math.sin(turn) * out, center.Z + math.cos(turn) * out
					local least, most = math.huge, -math.huge
					for dx = -5, 5 do
						for dz = -5, 5 do
							local y = ArenaCore.GetFloorY(x + dx, z + dz, center.Y + 6)
							if y then
								least, most = math.min(least, y), math.max(most, y)
							end
						end
					end
					if least == math.huge or most - least > 1.4 or math.abs(most - center.Y) > 5 then continue end
					local top = most + 1
					table.insert(rows, {
						n = #rows + 1,
						rest = { x, top - 1.5, z, 1, 0, 0, 0, 1, 0, 0, 0, 1 },
						size = { 9, 3, 9 },
						sinks = number >= 4 and #rows % 3 == 0 or nil,
						level = if number == 5 and #rows % 2 == 1 then #rows % 5 + 1 else nil,
					})
				end
			end
			for _, row in rows do
				row.near = {}
				for _, other in rows do
					local away = Vector3.new(row.rest[1] - other.rest[1], 0, row.rest[3] - other.rest[3]).Magnitude
					if other ~= row and away < 18 then table.insert(row.near, other.n) end
				end
			end
			raw.Course = rows
			from = "made up"
		end
	end
	-- A stone over the ground's own lava, of the kind this ground has, with none laid yet.
	local hasStone = false
	for _, row in raw.Course do
		if row.after or row.waves then hasStone = true end
	end
	local own = DeepCore.Field(map.Name, stage)
	for node = 0, if hasStone then -1 else ArenaCore.Nav.NodeCount - 1 do
		local x, z = ArenaCore.NodeXZ(ArenaCore.Nav, node)
		local out = math.sqrt((x - center.X) ^ 2 + (z - center.Z) ^ 2)
		if out < 24 or not T.Lava.IsNear(own, x, z, 0.1) then continue end
		local least, most = math.huge, -math.huge
		for dx = -3, 3 do
			for dz = -3, 3 do
				local y = ArenaCore.GetFloorY(x + dx, z + dz) or -math.huge
				least, most = math.min(least, y), math.max(most, y)
			end
		end
		local isOff = true
		for _, row in raw.Course do
			local away = math.sqrt((row.rest[1] - x) ^ 2 + (row.rest[3] - z) ^ 2)
			if away < math.max(row.size[1], row.size[3]) / 2 + 7 then isOff = false end
		end
		if most - least > 0.8 or not isOff then continue end
		table.insert(raw.Course, {
			n = 900,
			rest = { x, most - 0.3, z, 1, 0, 0, 0, 1, 0, 0, 0, 1 },
			size = { 5, 3, 5 },
			near = {},
			after = stage == 1 or nil,
			waves = stage > 1 or nil,
		})
		break
	end
	-- As the ground's bake leaves it, with what was in its file.
	Tide.Clear()
	local course = coreTide.Course(map.Name, stage)
	local stones = {}
	for _, slab in course do
		if slab.IsAfter then table.insert(stones, slab) end
	end
	check(#stones > 0, `{name}: no stone to try`)
	local numbers = {}
	for _, slab in course do
		if not slab.IsAfter then numbers[slab.Number] = slab end
	end
	for index, slab in numbers do
		local standing = 0
		for _, near in slab.Near do
			if not numbers[near] then
				check(false, `{name}: platform {index} names {near} beside it, which is none`)
				continue
			end
			standing += 1
			check(table.find(numbers[near].Near, index), `{name}: platform {near} does not name {index} back`)
		end
		check(standing >= 2, `{name}: platform {index} has {standing} others a jump away`)
	end
	-- From any to any.
	local met, queue = {}, { (next(numbers)) }
	met[queue[1]] = true
	for _, index in queue do
		for _, near in numbers[index].Near do
			if met[near] or not numbers[near] then continue end
			met[near] = true
			table.insert(queue, near)
		end
	end
	local count = 0
	for index in numbers do
		count += 1
		check(met[index], `{name}: platform {index} is reached from no other`)
	end

	-- ============================== The grid

	local nav = ArenaCore.Nav
	local kept = buffer.create(buffer.len(nav.NodeHeight))
	buffer.copy(kept, 0, nav.NodeHeight)
	local function isAsItWas(of: any, hasStones: boolean?): boolean
		local meant = table.clone(nav)
		meant.NodeHeight = buffer.create(buffer.len(kept))
		buffer.copy(meant.NodeHeight, 0, kept)
		for _, slab in if hasStones then stones else {} do
			coreTide.Lift(meant, slab, {})
		end
		return buffer.tostring(of.NodeHeight) == buffer.tostring(meant.NodeHeight)
	end
	-- A client's own grid: the same floor in a buffer of its own.
	local clientNav = table.clone(nav)
	clientNav.NodeHeight = buffer.create(buffer.len(kept))
	buffer.copy(clientNav.NodeHeight, 0, kept)
	-- As a client's bake finds them: standing, where they stand from the ground's coming on.
	for _, slab in course do
		if slab.IsWaves then coreTide.Lift(clientNav, slab, {}) end
	end
	local function onClient(act: () -> ...any): ...any
		ArenaCore.Nav = clientNav
		local results = table.pack(act())
		ArenaCore.Nav = nav
		return table.unpack(results, 1, results.n)
	end

	local lifted, platforms = {}, {}
	for _, slab in course do
		if not slab.IsAfter then table.insert(platforms, slab) end
	end
	-- The best of many: what else runs on this machine is not its cost.
	local up, down = math.huge, math.huge
	for _ = 1, 30 do
		local began = os.clock()
		coreTide.Restand(nav, {}, platforms, lifted)
		local mid = os.clock()
		coreTide.Restand(nav, platforms, {}, lifted)
		up, down = math.min(up, mid - began), math.min(down, os.clock() - mid)
	end
	check(isAsItWas(nav), `{name}: the grid is not given back as it was`)
	for _, slab in course do
		if not slab.IsAfter then coreTide.Lift(nav, slab, lifted) end
	end
	local nodes, broken = 0, 0
	local under = {}
	for node, height in lifted do
		nodes += 1
		local top = ArenaCore.NodeHeight(nav, node)
		check(top - height <= ArenaCore.MAX_STEP, `{name}: a platform's top is {top - height} over the floor`)
		local x, z = ArenaCore.NodeXZ(nav, node)
		local slab = coreTide.SlabAt(course, x, z)
		if slab then under[slab.Number] = true end
		for way = 1, 8 do
			local to = ArenaCore.Link(nav, node, way)
			if to == ArenaCore.NO_NODE then continue end
			if math.abs(ArenaCore.NodeHeight(nav, to) - top) > ArenaCore.MAX_STEP + 1e-3 then
				broken += 1
			end
		end
	end
	for index in numbers do
		check(under[index], `{name}: the crowd's grid has no floor on platform {index}`)
	end
	check(broken == 0, `{name}: {broken} links of the crowd's grid are no step any more`)
	coreTide.Lower(nav, lifted)
	print(
		string.format(
			"%s: %d platforms of %d solids (%s); %d nodes lifted in %.2f ms and let down in %.2f here",
			name,
			count,
			#course,
			from,
			nodes,
			up * 1000,
			down * 1000
		)
	)

	-- ============================== The clients

	local carried = 0
	T.OnTold = function(word: any)
		if word.Player and word.Player ~= T.watcher then return end
		onClient(function()
			if word.Act == EDeepActs.Tide then
				Client.Set(map.Name, stage, word.Number, word.At.X, word.Seconds)
			elseif word.Act == EDeepActs.Sink then
				Client.Sink(word.Number, word.Seconds)
			elseif word.Act == EDeepActs.Flood then
				Client.Flood(word.Number, word.Seconds)
			elseif word.Act == EDeepActs.Ebb then
				Client.Ebb()
			elseif word.Act == EDeepActs.Stage then
				Client.Reset()
			end
			return nil
		end)
	end
	T.OnFrame = function(dt: number)
		onClient(function()
			Client.Step(dt, T.Scene.IsOn)
			return nil
		end)
	end
	T.OnBody = function(root: any, dt: number)
		local was = root.Position.Y
		Client.Carry(root, dt, 1)
		if root.Position.Y > was then
			carried += 1
		end
	end

	T.IsUp = function(): boolean
		return Client.Phase() ~= EPhases.Gone
	end

	-- ============================== A fight of it

	local entity: any
	local function onPlatform(root: any): any
		local slab, top = coreTide.SlabAt(Tide.Platforms(), root.Position.X, root.Position.Z)
		local over = if slab then root.Position.Y - 3 - top else math.huge
		return if math.abs(over) < 1 then slab else nil
	end
	local function phase(): number
		return (Client.Phase())
	end
	local function burnt(what: string)
		for index, one in T.bodies do
			check(
				not T.hurt[one.Entity],
				`{name}: player {index} burns {what} at {one.Root.Position}, from {one.Start}`
			)
		end
	end
	local function spots(): { any }
		local list = {}
		for index, slab in numbers do
			if not slab.Sinks and not slab.Level then table.insert(list, slab) end
		end
		return list
	end
	local function topOf(slab: any): any
		return slab.Frame:PointToWorldSpace(Vector3.yAxis * (slab.Size.Y / 2))
	end
	-- Players all over the floor, dry when he is told of.
	local function crowd(most: number)
		T.clearBodies()
		local list = {}
		for node in T.reach() do
			table.insert(list, node)
		end
		table.sort(list)
		while #T.bodies < most do
			local node = list[random:NextInteger(1, #list)]
			local x, z = ArenaCore.NodeXZ(nav, node)
			if DeepService.DryFor(x, z, ArenaCore.NodeHeight(nav, node)) ~= math.huge then continue end
			T.add(Vector3.new(x, ArenaCore.NodeHeight(nav, node), z))
		end
	end
	local function arrive(isIntro: boolean)
		entity = T.EnemyWorld:entity()
		T.EnemyWorld:set(entity, T.Components.Data, { Id = dataId })
		T.EnemyWorld:set(entity, T.Components.Position, vector.create(center.X, center.Y, center.Z))
		T.EnemyWorld:set(entity, T.Components.Yaw, 0)
		T.OnArriving:Fire(entity, { Id = dataId })
		Round.Due = nil
		if isIntro then
			T.Scene.IsOn = true
			TimeCore.TimeScale = 0
		end
	end
	local function letGo()
		T.Scene.IsOn = false
		TimeCore.TimeScale = 1
	end
	local function clean(what: string)
		T.run(0.5)
		check(not Tide.IsOn() and phase() == EPhases.Gone, `{name}: the tide is gone {what}`)
		check(not Round.Holds.Tide, `{name}: nobody holds the boss {what}`)
		check(#Tide.Platforms() == 0, `{name}: no platform stands {what}`)
		check(Round.Cap == nil, `{name}: the crowd is kept small {what}`)
	end
	local function lowered(what: string)
		check(isAsItWas(nav, true), `{name}: the crowd's grid is as it was {what}`)
		check(isAsItWas(clientNav, true), `{name}: a client's grid is as it was {what}`)
	end

	-- A stone holds whoever stands on it, over the lava round it.
	local function stands(what: string)
		T.clearBodies()
		table.clear(T.hurt)
		local top = topOf(stones[1])
		local one = T.add(top)
		T.run(2)
		check(not T.hurt[one.Entity], `{name}: a stone burns {what}`)
		check(math.abs(one.Root.Position.Y - 3 - top.Y) < 0.2, `{name}: a stone holds nobody {what}`)
		local dryFor = DeepService.DryFor(top.X, top.Z, top.Y)
		check(dryFor == math.huge, `{name}: a stone is said dry for {dryFor} {what}`)
	end
	Tide.StandStones()
	if stones[1].IsWaves then stands("before he comes") end

	Round.State = "Fighting"
	Round.Round = number * DeepCore.STAGE_WAVES
	table.clear(T.hurt)
	table.clear(T.told)
	table.clear(T.toldAt)
	crowd(12)
	-- One down out there, and one on the floor a platform comes up from.
	local downed = { Name = "Downed" }
	T.fell[downed] = CFrame.new(T.bodies[1].Root.Position)
	T.players[downed] = true
	local downedEntity = T.World:entity()
	T.World:set(downedEntity, T.Components.InstanceId, 900)
	T.entityOf[downed] = downedEntity
	-- Where every client was last told that what is left of them lies, and how often.
	local function pileAt(player: any?): (any, number)
		local at, times = nil, 0
		for _, word in T.told do
			if word.Act ~= EDeepActs.Pile or word.Player ~= player then continue end
			check(word.Number == 900, `{name}: a pile of nobody's is thrown`)
			at, times = word.At, times + 1
		end
		return at, times
	end
	local function isPileWithThem(what: string)
		local at = pileAt()
		local fell = T.fell[downed].Position
		check(
			at and (at + Vector3.yAxis * 3 - fell).Magnitude < 0.05,
			`{name}: {what} what is left of who is down lies at {at}, they are stood up at {fell}`
		)
	end
	local first
	for _, slab in spots() do
		local on = slab.Frame.Position
		if DeepService.DryFor(on.X, on.Z, topOf(slab).Y) == math.huge then first = first or slab end
	end
	local floorY = ArenaCore.GetFloorY(first.Frame.Position.X, first.Frame.Position.Z, topOf(first).Y)
	local rider = T.add(Vector3.new(first.Frame.Position.X, floorY, first.Frame.Position.Z))

	Round.Due = { number, true }
	T.run(1)
	check(not Tide.IsOn(), `{name}: he is not told of while an event keeps him`)
	Round.Due = { number, false }
	T.run(0.2)
	check(Tide.IsOn() and Round.Holds.Tide, `{name}: his way full, he is held and told of`)
	T.run(2)
	check(phase() == EPhases.Told, `{name}: a client is told`)
	check(Round.Holds.Tide, `{name}: he is held at 2.2 s`)
	T.run(1.4)
	check(not Round.Holds.Tide, `{name}: he is let come at 3.6 s`)
	T.run(1.5)
	burnt("before he comes")
	check(carried > 0, `{name}: the platform under a player carries them up`)
	check(
		onPlatform(rider.Root) == first,
		`{name}: and they stand on it: {rider.Root.Position}, its top {topOf(first)}`
	)
	local out = 0
	for _, one in T.bodies do
		if not onPlatform(one.Root) then
			out += 1
			print(`  off: {one.Start} -> {one.Root.Position}, in the air: {one.Throw ~= nil}`)
		end
	end
	check(out == 0, `{name}: {out} of {#T.bodies} are off the platforms as he comes`)
	-- A small knock is no fall: off the edge by 2.5 studs at least, wherever they were thrown.
	local edged = 0
	for _, one in T.bodies do
		if one == rider or not onPlatform(one.Root) then continue end
		local least = math.huge
		for turn = 0, 15 do
			local way = Vector3.new(math.cos(turn * math.pi / 8), 0, math.sin(turn * math.pi / 8))
			local reach = 0
			while reach < 6 do
				local at = one.Root.Position + way * reach
				if not coreTide.SlabAt(Tide.Platforms(), at.X, at.Z) then break end
				reach += 0.25
			end
			least = math.min(least, reach)
		end
		if least < 2.5 then
			edged += 1
		end
	end
	print(`  {edged} of {#T.bodies} were set down within 2.5 studs of an edge`)
	check(edged * 4 <= #T.bodies, `{name}: {edged} of {#T.bodies} are set down at an edge`)

	arrive(true)
	local risesAt = Tune.RISES_AT[number]
	T.run(risesAt - 0.5)
	local far = coreTide.Reach(map.Name)
	check(coreTide.Front(map.Name, Client.Phase()) < 16, `{name}: the front waits for his hands`)
	T.run(0.5 + Tune.RISES / 2)
	local front = coreTide.Front(map.Name, Client.Phase())
	check(front > far * 0.3 and front < far * 0.8, `{name}: the front is {front} of {far} half way`)
	T.run(Tune.RISES)
	burnt("in his entrance")
	letGo()
	T.run(0.5)
	check(phase() == EPhases.Up, `{name}: it lies once the match is let go of`)
	for index, one in T.bodies do
		check(
			onPlatform(one.Root),
			`{name}: player {index} is off the platforms as the fight begins: {one.Root.Position}`
		)
	end
	local fellTo = T.fell[downed].Position
	check(coreTide.SlabAt(course, fellTo.X, fellTo.Z), `{name}: who is down is drawn onto a platform`)
	isPileWithThem("as he comes,")
	local _, times = pileAt()
	check(times <= 2, `{name}: a pile is thrown {times} times as he comes`)
	for node = 0, nav.NodeCount - 1 do
		if ArenaCore.NodeHeight(nav, node) == ArenaCore.NodeHeight(clientNav, node) then continue end
		check(false, `{name}: a client's grid is another than the server's at node {node}`)
		break
	end

	-- Every floor but theirs.
	local dry, wet = 0, 0
	for node = 0, nav.NodeCount - 1, 7 do
		local x, z = ArenaCore.NodeXZ(nav, node)
		-- What is stood on there: under a plate the floor it lies on.
		local y = ArenaCore.NodeHeight(nav, node)
		y = T.Under(x, z, y - 1.15) or y
		local slab = coreTide.SlabAt(Tide.Platforms(), x, z)
		local dryFor, top = DeepService.DryFor(x, z, y)
		if slab and y > buffer.readf32(kept, node * 4) then
			dry += 1
			check(dryFor > 0 and top and math.abs(top - y) < 0.01, `{name}: a platform is dry for {dryFor} at {top}`)
			check(Tide.IsHot(x, y, z) == false, `{name}: a platform burns`)
		elseif not slab then
			wet += 1
			check(dryFor == 0, `{name}: open floor at {x}, {z} is said dry for {dryFor}`)
			check(Tide.IsHot(x, y, z) == true, `{name}: open floor at {x}, {y}, {z} burns nobody`)
			check(Tide.IsHot(x, y + 2, z) ~= true, `{name}: a jump over it burns`)
		end
	end
	check(dry > 0 and wet > 0, `{name}: {dry} dry and {wet} wet of the grid looked at`)

	-- Who stands still, who is in it, who comes in.
	T.clearBodies()
	table.clear(T.hurt)
	local steady = {}
	for index, slab in spots() do
		if index <= 6 then table.insert(steady, T.add(topOf(slab))) end
	end
	T.run(0.3)
	local late = T.add(T.home)
	T.run(4)
	burnt("on a platform")
	check(onPlatform(late.Root), `{name}: who comes in late stands on a platform: {late.Root.Position}`)
	table.clear(T.hurt)
	local at = T.home
	for _ = 1, 40 do
		late.Root.CFrame = CFrame.new(at.X, ArenaCore.GetFloorY(at.X, at.Z) + 3, at.Z)
		T.run(0.05)
	end
	local harm = T.hurt[late.Entity] or 0
	check(harm >= 20 and harm <= 50, `{name}: 2 s out in it burn {harm} of 100`)
	T.toldTo = {}
	T.watcher = { Name = "Late" }
	DeepService.OnPlayerConnected(T.watcher)
	local isTold = false
	for _, word in T.told do
		if word.Player == T.watcher and word.Act == EDeepActs.Tide and word.At.X == EPhases.Up then isTold = true end
	end
	check(isTold, `{name}: who comes in late is told of it`)
	check(pileAt(T.watcher), `{name}: who comes in late sees the downed where they fell`)

	-- Off the platforms on something the lava leaves dry: warned, burst on and thrown back, and nobody on a platform with them.
	local dryAt
	for out = 20, 90, 2 do
		for turn = 0, 47 do
			if dryAt then break end
			local x = center.X + math.sin(turn * math.pi / 24) * out
			local z = center.Z + math.cos(turn * math.pi / 24) * out
			local y = T.Under(x, z, center.Y + 12)
			-- With room to stand, and not inside a wall nobody sees.
			if not y or y < center.Y - 1 or not T.IsOpen(x, z, y) or coreTide.SlabAt(course, x, z, 2) then continue end
			if Tide.IsHot(x, y, z) ~= true then dryAt = Vector3.new(x, y, z) end
		end
	end
	local function burstsTold(): { any }
		local list = {}
		for _, word in T.told do
			if word.Act == EDeepActs.Burst then table.insert(list, word) end
		end
		return list
	end
	check(#burstsTold() == 0, `{name}: a burst comes up under who is on a platform`)
	if dryAt then
		T.clearBodies()
		table.clear(T.hurt)
		local beside = T.add(topOf(spots()[1]))
		local outside = T.add(topOf(spots()[2]))
		T.run(0.5)
		outside.Root.CFrame = CFrame.new(dryAt + Vector3.yAxis * 3)
		T.run(2.8)
		check(#burstsTold() == 0, `{name}: a burst is told of before 3 s off the platforms`)
		check(DeepService.OutFor(outside.Entity) > 2.5, `{name}: they are out for {DeepService.OutFor(outside.Entity)}`)
		check(DeepService.OutFor(beside.Entity) == 0, `{name}: who is on a platform is out`)
		T.run(0.5)
		local list = burstsTold()
		check(
			#list == 1 and ((list[1].At - dryAt) * FLAT).Magnitude < 1,
			`{name}: {#list} bursts told of for one 3 s off the platforms`
		)
		check(not T.hurt[outside.Entity], `{name}: a burst hurts before it lands`)
		T.run(1.2)
		check(T.hurt[outside.Entity] == 20, `{name}: a burst off the platforms takes {T.hurt[outside.Entity]} of 100`)
		T.run(2)
		check(onPlatform(outside.Root), `{name}: thrown back they are at {outside.Root.Position}, not on a platform`)
		check(T.hurt[outside.Entity] == 20, `{name}: thrown back they are burnt {T.hurt[outside.Entity]}`)
		check(not T.hurt[beside.Entity], `{name}: a burst for another hurts who is on a platform`)
		T.run(4)
		check(#burstsTold() == 1, `{name}: {#burstsTold()} bursts, the last with everybody back`)
		-- One wading, and hopping through it: burning, and no burst nor giant's first aim.
		local wet = nil
		for _, one in T.homes do
			if not coreTide.SlabAt(course, one.X, one.Z, 4) and Tide.IsHot(one.X, one.Y, one.Z) then wet = one end
		end
		if wet then
			local most = 0
			for step = 1, 100 do
				outside.Root.CFrame = CFrame.new(wet + Vector3.yAxis * (3 + (if step % 20 < 12 then 3 else 0)))
				outside.Speed = 0
				T.run(0.05)
				most = math.max(most, DeepService.OutFor(outside.Entity))
			end
			check(#burstsTold() == 1, `{name}: a burst comes up under who wades in the lava`)
			check(most == 0, `{name}: who wades in the lava is out for {most}`)
		else
			check(false, `{name}: nowhere to wade`)
		end
		-- One on its way as he falls lands on nobody: his death below.
	end
	print(`  dry off the platforms: {dryAt}`)

	-- The great plates: let through, whoever is on one is down in the lava as it is drawn, and burnt.
	local tops, tried = {}, 0
	for _, row in raw.Plates or {} do
		local frame = CFrame.new(table.unpack(row.rest))
		local top = frame:PointToWorldSpace(Vector3.yAxis * (row.size[2] / 2))
		if coreTide.SlabAt(course, top.X, top.Z) then continue end
		table.insert(tops, top)
	end
	if #tops > 0 then
		T.clearBodies()
		table.clear(T.hurt)
		local least = math.huge
		-- One who has been stood on a platform already, and walks out.
		local one = T.add(T.home)
		T.run(0.5)
		for index = 1, #tops, 4 do
			local top = tops[index]
			table.clear(T.hurt)
			one.Speed = 0
			one.Root.CFrame = CFrame.new(top + Vector3.yAxis * 3)
			tried += 1
			T.run(1.2)
			local feet = one.Root.Position.Y - 3
			least = math.min(least, top.Y - feet)
			local harm = T.hurt[one.Entity] or 0
			check(top.Y - feet > 0.15, `{name}: a plate at {top} is stood on under the lava, feet at {feet}`)
			check(harm >= 10, `{name}: a body on the plate at {top} is burnt {harm} in 1.2 s`)
			check(Tide.IsHot(top.X, feet, top.Z) == true, `{name}: the lava on the plate at {top} burns nobody`)
			check(Tide.IsHot(top.X, feet + 3.5, top.Z) ~= true, `{name}: a jump over the plate at {top} burns`)
		end
		T.clearBodies()
		print(
			string.format("  %d plates let through, %d tried: feet %.2f under their tops at least", #tops, tried, least)
		)
	end

	check(
		Round.Cap == (DeepCore.TideAlive(number, #T.bodies)),
		`{name}: the crowd is let be {Round.Cap} for {#T.bodies}`
	)

	-- ============================== What sinks

	local sinks
	for _, slab in numbers do
		if slab.Sinks and (not sinks or slab.Number < sinks.Number) then sinks = slab end
	end
	if sinks then
		T.clearBodies()
		table.clear(T.hurt)
		local rides = {}
		for _, slab in numbers do
			if slab.Sinks then table.insert(rides, { Slab = slab, One = T.add(topOf(slab)) }) end
		end
		Tide.Hold(7)
		T.run(6.5)
		local function sunk(): { number }
			local list = {}
			for index in numbers do
				local isUp = false
				for _, slab in Tide.Platforms() do
					if slab.Number == index then isUp = true end
				end
				if not isUp then table.insert(list, index) end
			end
			return list
		end
		check(#sunk() == 0, `{name}: none sinks while it is held`)
		burnt("on one held")
		local most, isBeside, toldAt = 0, false, {}
		for index = #T.told + 1, #T.told do
			toldAt[index] = true
		end
		for _ = 1, 200 do
			T.run(0.1)
			-- They stay where they are, up or down.
			for _, ride in rides do
				local top = topOf(ride.Slab)
				local root = ride.One.Root
				root.CFrame = CFrame.new(top.X, root.Position.Y, top.Z)
			end
			local now = sunk()
			most = math.max(most, #now)
			for _, one in now do
				for _, other in now do
					if table.find(numbers[one].Near, other) then isBeside = true end
				end
			end
		end
		check(most > 0, `{name}: one stood on too long goes under`)
		check(not isBeside, `{name}: two beside each other are under at once`)
		print(`  {#rides} platforms may sink; {most} were under at once in 20 s, stood on all the while`)
	end

	-- ============================== The Core's flood over it

	if number == 5 then
		T.clearBodies()
		for level = 1, DeepCore.FLOODS do
			DeepService.Flood(level, 2)
			T.run(1)
			local isSaid = true
			for _, slab in numbers do
				local middle = topOf(slab)
				local dryFor = DeepService.DryFor(middle.X, middle.Z, middle.Y)
				if slab.Level == level and dryFor > 1.2 then isSaid = false end
			end
			check(isSaid, `{name}: a platform of level {level} is not said to go`)
			T.run(1.3)
			local left = {}
			for _, slab in Tide.Platforms() do
				check(
					not slab.Level or slab.Level > level,
					`{name}: platform {slab.Number} stands after level {slab.Level}`
				)
				left[slab.Number] = true
			end
			check(next(left) ~= nil, `{name}: level {level} leaves no platform`)
		end
	end

	-- ============================== His death

	T.clearBodies()
	table.clear(T.hurt)
	T.add(T.home)
	T.add(topOf(spots()[1]))
	T.run(0.3)
	local length = coreTide.Length(EPhases.Fall, number)
	check(DeepService.FallSeconds(dataId) == length, `{name}: the rest waits for the fall`)
	-- One in the lava over a plate as it runs back: on top of it after.
	local plated = if #tops > 0 then T.add(topOf(spots()[1])) else nil
	T.run(0.3)
	-- One over the ground's own lava, where any platform is.
	local over = T.add(topOf(spots()[1]))
	for _, slab in Tide.Platforms() do
		local top = topOf(slab)
		if T.Lava.IsNear(own, top.X, top.Z, 0.1) then over.Root.CFrame = CFrame.new(top + Vector3.yAxis * 3) end
	end
	local leaving = if dryAt then T.add(topOf(spots()[2])) else nil
	if leaving then
		T.run(0.3)
		leaving.Root.CFrame = CFrame.new(dryAt + Vector3.yAxis * 3)
		T.run(3.4)
	end
	local toldOf = #burstsTold()
	T.removing:Fire(entity, true)
	T.EnemyWorld:delete(entity)
	if plated then plated.Root.CFrame = CFrame.new(tops[1] + Vector3.yAxis * 3) end
	table.clear(T.hurt)
	check(Round.Cap == 0, `{name}: {Round.Cap} may come while he dies`)
	local most, mostAt = 0, 0
	local last = #Tide.Platforms()
	for step = 1, math.floor((length - 0.5) * 2) do
		T.bodies[1].Root.CFrame = CFrame.new(T.home.X, T.home.Y + 3, T.home.Z)
		T.run(0.5)
		local left = #Tide.Platforms()
		check(left <= last, `{name}: a platform comes up again as it falls`)
		if last - left > most then
			most, mostAt = last - left, step / 2
		end
		last = left
	end
	check(last == 0, `{name}: {last} platforms stand to the end of the fall`)
	check(Tide.IsOn(), `{name}: it is still falling just before its end`)
	T.run(1.2)
	if plated then
		T.hurt[plated.Entity] = nil
		local feet = plated.Root.Position.Y - 3
		-- The Core's ending stands the squad before him: they are not there any more.
		local isThere = ((plated.Root.Position - tops[1]) * FLAT).Magnitude < 1
		check(isThere or number == 5, `{name}: who was in a plate is moved to {plated.Root.Position}`)
		check(
			not isThere or math.abs(feet - tops[1].Y) < 0.3,
			`{name}: a plate up again has whoever was in it at {feet}, its top {tops[1]}`
		)
	end
	for _, top in tops do
		local under = T.Under(top.X, top.Z, top.Y)
		check(under and under > top.Y - 0.3, `{name}: the plate at {top} is not there again: {under}`)
	end
	burnt("as he dies")
	check(#burstsTold() == toldOf, `{name}: a burst is told of as he falls`)
	isPileWithThem("after his death")
	local lies = T.fell[downed].Position
	check(
		DeepService.DryFor(lies.X, lies.Z, lies.Y - 3) == math.huge,
		`{name}: who is down is left in the lava at {lies} after his death`
	)
	print(`  as he dies: at most {most} of the {#course} solids go in one half second, at {mostAt} s`)
	clean("after his death")
	lowered("after his death")
	stands("after his death")
	check(not Round.IsEnding, `{name}: the wave is let go of`)

	-- ============================== The last of the flood, and his death round it

	-- How many nodes of a client's grid are at another height than the server's, and one of them.
	local function apart(): (number, any)
		local count, one = 0, nil
		for node = 0, nav.NodeCount - 1 do
			if math.abs(ArenaCore.NodeHeight(nav, node) - ArenaCore.NodeHeight(clientNav, node)) < 0.02 then
				continue
			end
			count += 1
			local x, z = ArenaCore.NodeXZ(nav, node)
			one = one or `{x}, {z}: {ArenaCore.NodeHeight(clientNav, node)} for {ArenaCore.NodeHeight(nav, node)}`
		end
		return count, one
	end
	-- Never apart for longer than a word takes, over `seconds`.
	local function agrees(seconds: number, what: string)
		local since = 0
		for _ = 1, math.ceil(seconds / 0.2) do
			T.run(0.2)
			local count, one = apart()
			since = if count > 0 then since + 1 else 0
			check(since < 3, `{name}: {count} nodes of a client's grid are not the server's {what}, one at {one}`)
		end
	end
	if number == 5 then
		local open
		for _, slab in numbers do
			if slab.Level then open = open or slab end
		end
		for _, after in { -1, 1, 3, 8 } do
			local when = if after < 0 then "before the last flood" else `{after} s into the last flood`
			T.clearBodies()
			table.clear(T.told)
			table.clear(T.toldAt)
			arrive(true)
			T.run(1)
			letGo()
			T.run(0.5)
			-- One on a platform of each kind, one in the lava, one dry off them, and one who only waits.
			T.add(topOf(spots()[1]))
			T.add(topOf(spots()[3]))
			T.add(topOf(open))
			local wading = T.add(topOf(spots()[2]))
			local dry = T.add(topOf(spots()[4]))
			T.run(0.3)
			wading.Root.CFrame = CFrame.new(T.home.X, T.home.Y + 3, T.home.Z)
			for level = 1, DeepCore.FLOODS do
				DeepService.Flood(level, 0.5)
				agrees(0.8, `with level {level} under`)
			end
			table.clear(T.hurt)
			DeepService.Flood(DeepCore.FLOODS + 1, 2)
			T.run(1)
			if after < 0 then
				check(#Tide.Platforms() > 0, `{name}: the last flood takes its platforms before it is under`)
			else
				agrees(1 + after, when)
				check(#Tide.Platforms() == 0, `{name}: {#Tide.Platforms()} platforms stand in the last flood`)
				-- Nowhere is safe: who is in it burns, and who stands out of it is burst on.
				if after >= 3 then
					local from = #burstsTold()
					if dryAt then
						table.clear(T.hurt)
						dry.Root.CFrame = CFrame.new(dryAt + Vector3.yAxis * 3)
						T.run(4.5)
						check(
							(T.hurt[dry.Entity] or 0) >= 20,
							`{name}: who stands at {dryAt} in the last flood is hurt {T.hurt[dry.Entity]}, {#burstsTold() - from} bursts`
						)
					end
					for index, one in T.bodies do
						check(
							(T.hurt[one.Entity] or 0) > 0,
							`{name}: player {index} is safe in the last flood at {one.Root.Position}`
						)
					end
				end
			end
			table.clear(T.hurt)
			T.removing:Fire(entity, true)
			T.EnemyWorld:delete(entity)
			agrees(length + 0.4, `as he dies {when}`)
			burnt(`as he dies {when}`)
			clean(`after he dies {when}`)
			-- Everything that hurts is over, and what stays is lava still: nobody is in that.
			T.run(3)
			burnt(`after he dies {when}`)
			for index, one in T.bodies do
				local at = one.Root.Position
				local dryFor = DeepService.DryFor(at.X, at.Z, at.Y - 3)
				check(dryFor == math.huge, `{name}: player {index} is left at {at}, dry for {dryFor}, he died {when}`)
				check(one.Throw == nil, `{name}: player {index} is still thrown, he died {when}`)
			end
			lowered(`after he dies {when}`)
		end
		print("  the last flood, and his death before, in and after it: looked at")
	end

	-- ============================== His death in a scene (StoryScenesCore.GiantFall)

	local giantScenes = H.require("ReplicatedStorage/Shared/Utils/giantScenes")
	local EStoryScenes = H.require("ReplicatedStorage/Types/Enums/EStoryScenes")
	local StoryScenesCore = H.require("ReplicatedStorage/Shared/Core/StoryScenesCore")
	local sceneId: number? = nil
	for _, id in EStoryScenes :: { [string]: number } do
		local fallOf = StoryScenesCore.GiantFall(id)
		if
			fallOf
			and giantScenes.Fall[fallOf]
			and ({ "Crystal", "Molten", "Shattered", "Core" })[number - 1] == fallOf
		then
			sceneId = id
		end
	end
	check(sceneId, `{name}: he has no scene`)
	-- Where it does not play he falls as above.
	if sceneId and StoryScenesCore.PlaysOn(sceneId, map.Name) then
		local _, death = StoryScenesCore.GiantFall(sceneId)
		local comesDown = giantScenes.RealAt(death, death.Falls)
		local held = StoryScenesCore.HeldSeconds(sceneId)
		local under = if death.Under then death.Under[map.Name] or {} else {}
		for _, at in under do
			check(numbers[at], `{name}: platform {at} he comes down on is none`)
		end
		-- Run out, and skipped just begun, a moment before he is down, a moment after, and late.
		for _, ends in { held, 0.3, comesDown - 0.3, comesDown + 0.3, held - 1 } do
			local when = if ends == held then "his scene run out" else string.format("skipped at %.1f s", ends)
			T.clearBodies()
			table.clear(T.told)
			table.clear(T.toldAt)
			T.fell[downed] = nil
			arrive(true)
			T.run(1)
			letGo()
			T.run(0.5)
			local on = {}
			for _, at in under do
				if numbers[at] then on[at] = T.add(topOf(numbers[at])) end
			end
			T.add(topOf(spots()[1]))
			T.add(topOf(spots()[2]))
			local wading = T.add(topOf(spots()[3]))
			-- Who is down where he comes down, and one who comes in half way.
			T.fell[downed] = CFrame.new(topOf(numbers[under[1]] or spots()[4]) + Vector3.yAxis * 3)
			T.run(0.3)
			wading.Root.CFrame = CFrame.new(T.home.X, T.home.Y + 3, T.home.Z)
			if number == 5 then
				for level = 1, DeepCore.FLOODS + 1 do
					DeepService.Flood(level, 0.3)
					T.run(0.4)
				end
			end
			table.clear(T.hurt)

			T.EnemyWorld:set(entity, T.Components.InstanceId, 77)
			-- A scene of somebody else's is nothing to him.
			T.OnScene:Fire(sceneId, 78)
			check(phase() == EPhases.Up, `{name}: another's scene lets his lava down`)
			T.OnScene:Fire(sceneId, 77)
			T.Scene.IsOn = true
			TimeCore.TimeScale = 0
			-- He is alive under it, as RoundService has it.
			local isBossTime = Round.IsBossTime
			Round.IsBossTime = function()
				return true
			end
			for at, one in on do
				local slab = coreTide.SlabAt(course, one.Root.Position.X, one.Root.Position.Z)
				check(
					slab and not table.find(under, slab.Number),
					`{name}: who stood on platform {at} is on {if slab then slab.Number else "none"} as he comes down, {when}`
				)
			end
			check(Round.Cap == 0, `{name}: {Round.Cap} may come under his scene`)
			local count = #burstsTold()
			local ran, frontAt = 0, nil
			while ran < ends do
				T.run(1 / 30)
				ran += 1 / 30
				local now, second = Client.Phase()
				if not frontAt and now == EPhases.Fall and second >= Tune.FALLS_AT[number] then frontAt = ran end
			end
			if ends > comesDown + 0.25 then
				check(
					frontAt and math.abs(frontAt - comesDown - 0.12) < 0.2,
					`{name}: his lava leaves at {frontAt} s, he is down at {comesDown}`
				)
				check(not DeepService.IsFlooded or not DeepService.IsFlooded(), `{name}: the flood stands, {when}`)
			else
				check(frontAt == nil, `{name}: his lava left at {frontAt} s, he is down at {comesDown}`)
			end
			burnt(`under his scene, {when}`)

			-- The kill comes in the frame it ends, before the tide's own step.
			local blast = T.BlastAt()
			letGo()
			local left = DeepService.FallSeconds(dataId)
			T.removing:Fire(entity, true)
			T.EnemyWorld:delete(entity)
			check(not Round.IsEnding, `{name}: his wave is held open after his scene, {when}`)
			if number == 5 then check(T.BlastAt() ~= blast, `{name}: his kill leaves the crowd, {when}`) end
			T.run(1 / 30)
			-- (Not before: the clock here jumps over the held scene as it is let go, where the game's goes on from where it stood.)
			Round.IsBossTime = isBossTime
			for index, one in T.bodies do
				local at = one.Root.Position
				check(one.Throw == nil, `{name}: player {index} is thrown as they have their view again, {when}`)
				local dryFor = DeepService.DryFor(at.X, at.Z, at.Y - 3)
				-- His lava still running back burns nobody, and under a platform that goes is floor: but never the ground's own.
				check(
					dryFor > 1.5 or not T.Lava.IsNear(own, at.X, at.Z, 0.5),
					`{name}: player {index} is let go at {at} over the ground's lava, dry for {dryFor}, {when}`
				)
			end
			T.run(0.3)
			local mine, here = Client.Phase()
			check(
				mine == (if left > 0.4 then EPhases.Fall else EPhases.Gone) and here >= Tune.FALLS_AT[number] - 0.05,
				`{name}: a client's lava is at {here} of phase {mine}, {when}`
			)
			local waited = 0.3 + 1 / 30
			while Tide.IsOn() and waited < 60 do
				T.run(0.1)
				waited += 0.1
			end
			check(
				math.abs(waited - left) < 0.5,
				`{name}: his rest is told {left} s, the lava is gone after {waited}, {when}`
			)
			check(left <= length - Tune.FALLS_AT[number] + 0.1, `{name}: his rest waits {left} s, {when}`)
			burnt(`after his scene, {when}`)
			check(#burstsTold() == count, `{name}: a burst is told of in his scene, {when}`)
			-- (The ground's own bursts come again with the fight.)
			Round.State = "Resting"
			T.run(3)
			for index, one in T.bodies do
				local at = one.Root.Position
				check(
					DeepService.DryFor(at.X, at.Z, at.Y - 3) == math.huge,
					`{name}: player {index} is left in the lava at {at}, {when}`
				)
			end
			local fellAt = T.fell[downed].Position
			check(
				DeepService.DryFor(fellAt.X, fellAt.Z, fellAt.Y - 3) == math.huge,
				`{name}: who is down is left in the lava at {fellAt}, {when}`
			)
			clean(`after his scene, {when}`)
			lowered(`after his scene, {when}`)
			Round.State = "Fighting"
			print(string.format("  %s: the lava is gone %.1f s after his kill", when, left))
		end
	end

	-- ============================== Brought, skipped, taken off and stopped

	crowd(6)
	table.clear(T.hurt)
	arrive(true)
	check(Tide.IsOn(), `{name}: one called by command brings it`)
	T.run(2)
	letGo()
	T.run(0.4)
	check(phase() == EPhases.Up, `{name}: skipped, it lies at once`)
	burnt("as it is skipped")
	for index, one in T.bodies do
		check(onPlatform(one.Root), `{name}: player {index} is off the platforms, his entrance skipped`)
	end
	T.removing:Fire(entity, false)
	T.EnemyWorld:delete(entity)
	T.run(length - Tune.FALLS_AT[number] + 0.3)
	burnt("as he is taken off")
	clean("with him taken off")
	lowered("with him taken off")

	Round.Due = { number, false }
	T.run(1.5)
	check(Tide.IsOn(), `{name}: he is told of again`)
	Round.State = "Resting"
	T.run(0.5)
	check(not Tide.IsOn(), `{name}: he is told of in a rest`)
	T.run(8)
	check(not Tide.IsOn() and not Round.Holds.Tide, `{name}: he is told of again in a rest`)
	Round.State = "Fighting"
	T.run(12)
	local kept, seconds = Client.Phase()
	check(kept == EPhases.Told and seconds <= Tune.TOLD, `{name}: late, his word runs on to {seconds} s`)
	Round.Due = nil
	clean("with the run stopped as he is told of")
	lowered("with the run stopped as he is told of")

	arrive(false)
	T.run(1)
	check(phase() == EPhases.Up, `{name}: one with no entrance has it lie`)
	T.players[downed] = nil
	T.fell[downed] = nil
	T.entityOf[downed] = nil
	T.World:delete(downedEntity)
	T.clearBodies()
	T.watcher = nil
	T.OnFrame, T.OnBody, T.IsUp = nil, nil, nil
	DeepService.Reset()
	T.run(0.5)
	check(not Tide.IsOn() and phase() == EPhases.Gone, `{name}: a reset with him up ends it`)
	check(#Tide.Platforms() == 0, `{name}: and no platform stands`)
	T.EnemyWorld:delete(entity)
	T.OnTold = nil
	Round.OnJumped:Fire(stage * DeepCore.STAGE_WAVES + 5)
	T.run(1)
	check(DeepService.Stage == stage, `{name}: the ground is stage {stage}'s again`)
	Round.State = "Resting"
	table.clear(T.told)
	table.clear(T.toldAt)
	table.clear(T.hurt)
	print(`  {name}: his tide checked`)
end
