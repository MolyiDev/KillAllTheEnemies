-- The Rock Worm's life on the real crowd (creatures_stage.luau): it hunts from under the floor, comes up, strikes, and is
-- hit, killed, left or cleared at every stage of it. Nothing may reach it under there, a wave may never hang on it, and
-- it may not plug the only way in.
--   lune run tools/lune/creatures_worm.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)
H.Seed = 7
-- The kind with its own tables readable, to see that nothing is left in them.
local PATH = "ServerScriptService/Server/Services/CreaturesService/Kinds/RockWorm"
local TEMP = (process.env.TMPDIR or "/tmp") .. "/creatures_worm_kind.luau"
local source = fs.readFile(ROOT .. "/src/Game/Server/Services/CreaturesService/Kinds/RockWorm.luau")
fs.writeFile(TEMP, (string.gsub(source, "return RockWorm%s*$", "(RockWorm :: any).Kept = worms\nreturn RockWorm\n")))
H.Replace(PATH, TEMP)
local stage = require("./creatures_stage")(H, { "RockWorm" })
local Ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local Acts = H.require("ReplicatedStorage/Types/Enums/ECreatureActs")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local TelegraphCore = H.require("ReplicatedStorage/Shared/Core/TelegraphCore")
local worms = H.require(PATH).Kept
fs.removeFile(TEMP)
local check, get, v = stage.Check, stage.Get, vector.create
local STATES = { "Hunting", "Boiling", "Rising", "Waiting", "Striking", "Sinking" }

local function stateOf(worm): string
	local kept = worms[worm]
	return if kept then STATES[kept.State] or "New" else "Gone"
end
local function isUnder(worm): boolean
	return stage.EnemyWorld:contains(worm) and stage.EnemyWorld:has(worm, stage.Tags.Submerged)
end
local function hitsOn(player): number
	local count = 0
	for _, hit in stage.Struck do
		if hit.Character == player.Entity then
			count += 1
		end
	end
	return count
end
local function until_(limit: number, isDone: () -> boolean, each: (() -> ())?): boolean
	local ends = stage.Clock + limit
	while stage.Clock < ends do
		stage.Run(1 / 60, each)
		if isDone() then return true end
	end
	return false
end

print("1. One stands still: hunted, hit, and out of every reach meanwhile")
do
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	local worm = stage.Spawn(Ids.RockWorm, v(50, 0, 0))
	stage.Run(0.1)
	check(isUnder(worm), "it is under the floor from its first frame")
	check(EnemiesCore.EnemiesSpatialHash.Records[worm] == nil, "under, it is out of the hash")
	check(stage.Enemies.Damage(player.Entity, worm, 1000) == nil, "under, nothing hurts it")
	stage.Movement.Push({ worm }, v(1, 0, 0) :: any, 20)
	local longest, wentAt = 0, stage.Clock
	local up, upFrom = 0, nil
	local log, last = {}, ""
	stage.Run(40, function()
		local state = stateOf(worm)
		if state ~= last then
			table.insert(log, string.format("%.1f %s", stage.Clock, state))
			last = state
		end
		if isUnder(worm) then
			if upFrom then
				up = math.max(up, stage.Clock - upFrom)
				wentAt, upFrom = stage.Clock, nil
			end
			longest = math.max(longest, stage.Clock - wentAt)
		else
			upFrom = upFrom or stage.Clock
		end
	end)
	print("  " .. table.concat(log, ", ", 1, math.min(#log, 16)))
	print(string.format("  %d hits in 40 s; longest under %.1f s, longest up %.1f s", hitsOn(player), longest, up))
	check(hitsOn(player) >= 4, "who stands still is hit")
	check(longest <= 8, "never under more than 8 s")
	stage.Clean()
	stage.Run(0.1)
	check(next(worms) == nil, "nothing left of it once cleared")
end

-- How often one who plays it right is hit: a runner who keeps running, one who steps out of each warning, one who does
-- nothing. A life is 40 s of one worm.
print("2. Who is hit, in 40 s of one worm")
for _, kind in { "still", "straight", "circle", "dodge", "amble" } do
	local hits, bursts, total = 0, 0, 3
	for try = 1, total do
		local player = stage.Player(v(0, 0, 0))
		stage.Run(0.3)
		local worm = stage.Spawn(Ids.RockWorm, v(36, 0, try * 6))
		local seen: { [any]: number } = {}
		local away: vector? = nil
		stage.Run(40, function(clock)
			local feet = player.Feet
			local go = vector.zero
			if kind == "straight" or kind == "amble" then
				-- Back and forth along the arena, turning at its ends.
				local speed = if kind == "straight" then 22 else 9
				local dir = if player.Velocity.x >= 0 then 1 else -1
				if math.abs(feet.x) > 60 then dir = if feet.x > 0 then -1 else 1 end
				go = v(dir * speed, 0, 0)
			elseif kind == "circle" then
				local a = clock * 22 / 25
				go = v(-math.sin(a), 0, math.cos(a)) * 22
			elseif kind == "dodge" then
				-- Stands and shoots; 0.35 s after a warning takes them in, runs out of it the short way.
				away = nil
				for _, warning in stage.Attacks.GetWarnings() do
					local x, z = TelegraphCore.ToLocal(warning.Center, warning.Yaw, feet)
					local isIn = TelegraphCore.Distance(warning.Kind, warning.Size, warning.Width, x, z) <= 1
					if not isIn then continue end
					seen[warning] = seen[warning] or clock
					if clock - seen[warning] < 0.35 then continue end
					local best, bestAt = nil, math.huge
					for i = 0, 15 do
						local way = v(math.sin(i * math.pi / 8), 0, math.cos(i * math.pi / 8))
						for step = 1, 16 do
							local at = feet + way * step
							local ax, az = TelegraphCore.ToLocal(warning.Center, warning.Yaw, at)
							if TelegraphCore.Distance(warning.Kind, warning.Size, warning.Width, ax, az) > 1.5 then
								if step < bestAt then
									best, bestAt = way, step
								end
								break
							end
						end
					end
					if best then away = best * 22 end
				end
				go = away or vector.zero
				if vector.magnitude(feet) > 55 then go = vector.normalize(feet) * -22 end
			end
			player.Velocity = go
		end)
		hits += hitsOn(player)
		for _, sent in stage.Sent do
			if sent.Name == "Acted" and sent.Args[2] == Acts.WormBoil then
				bursts += 1
			end
		end
		check(stage.EnemyWorld:contains(worm), kind .. ": the worm lives on")
		stage.Clean()
	end
	print(string.format("  %-9s %.1f hits, %.1f bursts", kind, hits / total, bursts / total))
	-- It comes up where a run leads: turning off it is the answer, running on is not (2026-12-25).
	if kind == "dodge" then check(hits == 0, kind .. " is never hit") end
	if kind == "straight" then check(hits > 0, kind .. " runs into it") end
end

print("3. Its blow on the crowd")
do
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	local crowd = {}
	for i = 1, 8 do
		local a = i / 8 * 2 * math.pi
		table.insert(crowd, stage.Spawn(Ids.InfestedMiner, v(math.cos(a) * 3, 0, math.sin(a) * 3)))
	end
	local crab = stage.Spawn(Ids.CartCrab, v(0, 0, 4))
	stage.Run(2.5)
	local worm = stage.Spawn(Ids.RockWorm, v(20, 0, 0))
	until_(10, function()
		return stateOf(worm) == "Striking"
	end)
	local left, hurt = 0, 0
	for _, body in crowd do
		if not stage.EnemyWorld:contains(body) then continue end
		left += 1
		if get(body, "CurrentHealth") < get(body, "MaxHealth") then
			hurt += 1
		end
	end
	print(
		string.format(
			"  of 8 miners round them %d hurt, %d dead; the crab at %.0f of %.0f; the worm at %.0f",
			hurt,
			8 - left,
			get(crab, "CurrentHealth") or 0,
			get(crab, "MaxHealth") or 0,
			get(worm, "CurrentHealth")
		)
	)
	check(hurt + 8 - left >= 5, "most of the miners round them are hurt")
	check(get(worm, "CurrentHealth") == get(worm, "MaxHealth"), "it does not hurt itself")
	stage.Clean()
end

print("4. Killed, left alone and cleared at each stage")
for _, state in STATES do
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	local worm = stage.Spawn(Ids.RockWorm, v(20, 0, 0))
	check(
		until_(20, function()
			return stateOf(worm) == state
		end),
		`reaches {state}`
	)
	stage.Run(0.1)
	stage.Enemies.Kill(player.Entity, worm, 1e6)
	stage.Run(3)
	check(next(worms) == nil, `killed while {state}: nothing left`)
	stage.Clean()

	player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	worm = stage.Spawn(Ids.RockWorm, v(20, 0, 0))
	until_(20, function()
		return stateOf(worm) == state
	end)
	player.Leave()
	local wentAt, longest = stage.Clock, 0
	stage.Run(25, function()
		if isUnder(worm) then
			longest = math.max(longest, stage.Clock - wentAt)
		else
			wentAt = stage.Clock
		end
	end)
	check(longest <= 8.2, string.format("its target gone while %s: never under more than 8 s (%.1f)", state, longest))
	stage.Clean()
	stage.Run(0.1)
	check(next(worms) == nil, "cleared: nothing left")
end

print("5. Stuck, it takes more; foam holds it; a calm never frees it")
do
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	local worm = stage.Spawn(Ids.RockWorm, v(20, 0, 0), 100)
	until_(20, function()
		return stateOf(worm) == "Waiting"
	end)
	player.Feet = get(worm, "Position") + v(11, 0, 0)
	until_(5, function()
		return stateOf(worm) == "Striking"
	end)
	until_(5, function()
		return get(worm, "HitShare") ~= nil
	end)
	local before = get(worm, "CurrentHealth")
	stage.Enemies.Damage(player.Entity, worm, 100)
	print(string.format("  100 on it stuck lands %.0f", before - get(worm, "CurrentHealth")))
	check(before - get(worm, "CurrentHealth") > 150, "stuck it takes more")
	stage.EnemyWorld:set(worm, stage.Components.Brittle, 1.2)
	local since = stateOf(worm)
	stage.Run(4)
	check(stateOf(worm) == since, "foam holds it where it is")
	stage.EnemyWorld:remove(worm, stage.Components.Brittle)
	stage.EnemyWorld:set(worm, stage.Components.AttackWindup, -2)
	stage.Run(10)
	check(stage.EnemyWorld:contains(worm), "and it goes on")
	stage.Clean()
end

print("6. A room with one way in, 6 studs wide: 24 miners after the player in it, three worms among them")
do
	local W, D, CELL = 80, 80, 2
	local floors = table.create(W * D)
	for z = 0, D - 1 do
		for x = 0, W - 1 do
			local wx, wz = -(W - 1) * CELL / 2 + x * CELL, -(D - 1) * CELL / 2 + z * CELL
			local isRoom = wx > 20 and wx < 40 and math.abs(wz) < 10
			local isNeck = wx >= 0 and wx <= 20 and math.abs(wz) < 3.5
			table.insert(floors, if wx < 0 or isRoom or isNeck then { 0 } else {})
		end
	end
	local open = ArenaCore.Nav
	for _, count in { 0, 3 } do
		ArenaCore.Nav = ArenaCore.Build(W, D, CELL, -(W - 1) * CELL / 2, -(D - 1) * CELL / 2, floors)
		NavService.Reset()
		local player = stage.Player(v(36, 0, 0))
		stage.Run(0.5)
		local miners = {}
		for i = 1, 24 do
			table.insert(miners, stage.Spawn(Ids.InfestedMiner, v(-20 - i % 4 * 4, 0, i * 2 - 24)))
		end
		for i = 1, count do
			stage.Spawn(Ids.RockWorm, v(-12, 0, i * 6 - 12))
		end
		local firstIn, inNeck, neckUp = nil, 0, 0
		stage.Run(30, function()
			local n = 0
			for _, miner in miners do
				local at = get(miner, "Position")
				if at and at.x > 21 then
					n += 1
				end
			end
			if n > 0 and not firstIn then firstIn = stage.Clock end
			inNeck = math.max(inNeck, n)
			for worm in worms do
				local at = get(worm, "Position")
				if at and not isUnder(worm) and at.x > 0 and at.x < 20 then
					neckUp += 1 / 60
				end
			end
		end)
		print(
			string.format(
				"  %d worms: at most %d miners in the room; a worm up in the neck %.1f s of 30; %d hits",
				count,
				inNeck,
				neckUp,
				hitsOn(player)
			)
		)
		check(inNeck >= 8, "the crowd gets in")
		stage.Clean()
	end
	ArenaCore.Nav = open
	NavService.Reset()
end

print("7. Twenty at one player: how many at them at once")
do
	local player = stage.Player(v(0, 0, 0))
	stage.Run(0.3)
	for i = 1, 20 do
		stage.Spawn(Ids.RockWorm, v(math.cos(i) * 45, 0, math.sin(i) * 45))
	end
	local most, longest = 0, 0
	local wentAt = {}
	stage.Run(30, function()
		local near = 0
		for worm, kept in worms do
			if kept.State ~= 1 and kept.State ~= 6 and vector.magnitude(kept.Head - player.Feet) < 14 then
				near += 1
			end
			if isUnder(worm) then
				wentAt[worm] = wentAt[worm] or stage.Clock
				longest = math.max(longest, stage.Clock - wentAt[worm])
			else
				wentAt[worm] = nil
			end
		end
		if near > most and process.env.DEBUG then
			local line = {}
			for _, kept in worms do
				table.insert(
					line,
					string.format("%s%.0f", if kept.HasTurn then "*" else "", vector.magnitude(kept.Head - player.Feet))
						.. (STATES[kept.State] or "New")
				)
			end
			print(string.format("    %.1f ", stage.Clock) .. table.concat(line, " "))
		end
		most = math.max(most, near)
	end)
	local sent = 0
	for _, one in stage.Sent do
		if one.Name == "Acted" then
			sent += 1
		end
	end
	print(
		string.format(
			"  at most %d; longest under %.1f s; %d hits; %.0f acts a second",
			most,
			longest,
			hitsOn(player),
			sent / 30
		)
	)
	check(longest <= 8.3, "none under more than 8 s")
	stage.Clean()
end
print("8. Six at one player: two dig, the rest stand off and throw")
do
	for _, kind in { "still", "dodge" } do
		local player = stage.Player(v(0, 0, 0))
		stage.Run(0.3)
		for i = 1, 6 do
			stage.Spawn(Ids.RockWorm, v(math.cos(i) * 45, 0, math.sin(i) * 45))
		end
		local digging, standing, throws, tooNear, seen, was = 0, 0, 0, 0, {}, {}
		stage.Run(40, function(clock)
			local dig, stand = 0, 0
			for worm, one in worms do
				if one.HasTurn then
					dig += 1
				end
				if one.Stands and not isUnder(worm) then
					stand += 1
				end
				local isThrow = one.State == 5 and one.Index == 4
				if isThrow and not was[worm] then
					throws += 1
					if vector.magnitude(one.Head - player.Feet) < 13 then
						tooNear += 1
					end
				end
				was[worm] = isThrow
			end
			digging, standing = math.max(digging, dig), math.max(standing, stand)
			if kind == "still" then return end
			local best, bestAt = nil, math.huge
			for _, warning in stage.Attacks.GetWarnings() do
				local x, z = TelegraphCore.ToLocal(warning.Center, warning.Yaw, player.Feet)
				if TelegraphCore.Distance(warning.Kind, warning.Size, warning.Width, x, z) > 1 then continue end
				seen[warning] = seen[warning] or clock
				if clock - seen[warning] < 0.35 then continue end
				for i = 0, 15 do
					local way = v(math.sin(i * math.pi / 8), 0, math.cos(i * math.pi / 8))
					for step = 1, 16 do
						local isClear = true
						for _, other in stage.Attacks.GetWarnings() do
							local ax, az = TelegraphCore.ToLocal(other.Center, other.Yaw, player.Feet + way * step)
							local off = TelegraphCore.Distance(other.Kind, other.Size, other.Width, ax, az)
							if off <= 1.5 then isClear = false end
						end
						if not isClear then continue end
						if step < bestAt then
							best, bestAt = way, step
						end
						break
					end
				end
			end
			player.Velocity = if best then best * 22 else vector.zero
		end)
		print(
			string.format(
				"  %-6s at most %d dig, %d stand; %d throws in 40 s; %d hits",
				kind,
				digging,
				standing,
				throws,
				hitsOn(player)
			)
		)
		check(digging <= 2, "never more than two dig")
		check(standing >= 3, "the others stand up")
		check(throws >= 7, "and throw")
		check(tooNear == 0, "never at one in reach of their jaws")
		if kind == "still" then
			check(hitsOn(player) > 0, "who stands is hit")
		else
			check(hitsOn(player) <= 2, "who steps out of the circles is not")
		end
		stage.Clean()
		stage.Run(0.1)
		check(next(worms) == nil, "nothing left of them")
	end

	-- Killed with the rock in its jaws, and once it has left them.
	for _, case in { { At = 0.4, Lands = false }, { At = 1.1, Lands = true } } do
		local player = stage.Player(v(0, 0, 0))
		stage.Run(0.3)
		for i = 1, 6 do
			stage.Spawn(Ids.RockWorm, v(math.cos(i) * 45, 0, math.sin(i) * 45), 100)
		end
		local thrower = nil
		until_(20, function()
			for worm, one in worms do
				if one.State == 5 and one.Index == 4 then
					thrower = worm
					return true
				end
			end
			return false
		end)
		stage.Run(case.At)
		local center = nil
		for _, warning in stage.Attacks.GetWarnings() do
			if warning.Size == 6 then center = warning.Center end
		end
		stage.Enemies.Kill(player.Entity, thrower, 1e9)
		stage.Run(0.05)
		local stands = false
		for _, warning in stage.Attacks.GetWarnings() do
			if warning.Size == 6 and center and vector.magnitude(warning.Center - center) < 0.1 then stands = true end
		end
		check(
			stands == case.Lands,
			`killed {case.At} s into its throw, its rock {if case.Lands then "lands" else "is dropped"}`
		)
		stage.Clean()
	end
end
if process.args[2] then
	print("9. The real map: a player in the corner of the cave's far end, where one worm held the only way in")
	local floorsOf = require("../maps/floors")
	local floors = floorsOf.Of(H, floorsOf.Read(process.args[2]))
	local open = ArenaCore.Nav
	for _, count in { 0, 1, 4 } do
		ArenaCore.Nav = floors.Nav
		NavService.Reset()
		local player = stage.Player(v(-16.5, 2.4, -160.5))
		-- Over no node of the grid the crowd comes from the nearest, as the game keeps the last one they stood on.
		NavService.SetCharacterNode(player.Id, ArenaCore.NodeBeside(floors.Nav, -16.5, 2.4, -160.5))
		stage.Run(1)
		local walked = {}
		local field = NavService.CharacterFields[player.Id]
		for node = 0, floors.Nav.NodeCount - 1 do
			local cost = buffer.readu32(field.Dist, node * 4)
			if cost ~= NavService.INF and cost > 200 and cost < 400 then table.insert(walked, node) end
		end
		local rng = H.Random.new(5)
		local function place()
			local node = walked[rng:NextInteger(1, #walked)]
			local x, z = ArenaCore.NodeXZ(floors.Nav, node)
			return v(x, ArenaCore.NodeHeight(floors.Nav, node), z)
		end
		for _ = 1, 24 do
			stage.Spawn(Ids.InfestedMiner, place())
		end
		for _ = 1, count do
			stage.Spawn(Ids.RockWorm, place())
		end
		local ups, longest, wentAt = 0, 0, {}
		stage.Run(40, function()
			for worm in worms do
				if isUnder(worm) then
					wentAt[worm] = wentAt[worm] or stage.Clock
					longest = math.max(longest, stage.Clock - wentAt[worm])
				else
					wentAt[worm] = nil
					ups += 1 / 60
				end
			end
		end)
		local byMiners, byWorms, first = 0, 0, nil
		for _, hit in stage.Struck do
			first = first or hit.At
			if hit.Amount == 8 then
				byMiners += 1
			else
				byWorms += 1
			end
		end
		print(
			string.format(
				"  %d worms (%d nodes to come from): %d blows by miners, %d by worms; up %.0f s in all, longest under %.1f s",
				count,
				#walked,
				byMiners,
				byWorms,
				ups,
				longest
			)
		)
		check(byMiners > 0, "the miners get to them")
		check(longest <= 8.3, "none under more than 8 s")
		stage.Clean()
	end
	ArenaCore.Nav = open
	NavService.Reset()
end
print(`{stage.Checked - stage.Failed} of {stage.Checked} checks hold`)
if stage.Failed > 0 then process.exit(1) end
