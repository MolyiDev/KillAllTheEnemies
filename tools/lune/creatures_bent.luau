-- The Bent Miner's silk line on the real crowd (creatures_stage.luau): it comes round the crowd, spits, holds, drags,
-- and is hit, killed, walled off, outrun or cleared at every stage of it.
--   lune run tools/lune/creatures_bent.luau "$PWD" [1 to 7]
-- A number runs that check alone (all of them take some minutes: run them side by side).
local fs = require("@lune/fs")
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)
H.Seed = 7
-- The kind with its own tables readable, to see that nothing is left in them.
local PATH = "ServerScriptService/Server/Services/CreaturesService/Kinds/BentMiner"
local TEMP = (process.env.TMPDIR or "/tmp") .. `/creatures_bent_kind_{process.args[2] or "all"}.luau`
local source = fs.readFile(ROOT .. "/src/Game/Server/Services/CreaturesService/Kinds/BentMiner.luau")
fs.writeFile(
	TEMP,
	(
		string.gsub(
			source,
			"return BentMiner%s*$",
			"(BentMiner :: any).Kept = { moves = moves, lines = lines, graces = graces, reloads = reloads, granted = granted }\nreturn BentMiner\n"
		)
	)
)
H.Replace(PATH, TEMP)
local stage = require("./creatures_stage")(H, { "BentMiner" })
local Ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local Acts = H.require("ReplicatedStorage/Types/Enums/ECreatureActs")
local Shared = H.require("ServerScriptService/Server/Services/CreaturesService/Shared")
local kept = H.require(PATH).Kept
fs.removeFile(TEMP)
local ONLY = tonumber(process.args[2])
local check, get = stage.Check, stage.Get
local v = vector.create

-- What the held player's client lays on their body (CreaturesController's BentMiner): PULL studs of each heave.
local PULL, FROM, TO = 4.6, 0.03, 0.3
local told: { [number]: { any } } = {}
local act = stage.Enemies.Act
stage.Enemies.Act = function(entity, name, at, to, seconds, other, isForAll)
	local list = told[name] or {}
	told[name] = list
	table.insert(list, { At = stage.Clock, Seconds = seconds, Other = other })
	act(entity, name, at, to, seconds, other, isForAll)
end
local function acts(name: number): { any }
	return told[name] or {}
end
local clean = stage.Clean
stage.Clean = function()
	clean()
	table.clear(told)
	table.clear(kept.graces)
end
-- One frame of the drag, and of a run of `velocity` against it.
local function client(player, miner, run: vector?)
	local heaves = acts(Acts.SilkHeave)
	local last = heaves[#heaves]
	local ended = #acts(Acts.SilkSnap) + #acts(Acts.SilkDrop) > 0
	local velocity = run or vector.zero
	if last and not ended and last.Other == player.Id then
		local at = get(miner, "Position")
		local age = stage.Clock - last.At
		if at then
			local way = v(at.x - player.Feet.x, 0, at.z - player.Feet.z)
			local unit = way / math.max(vector.magnitude(way), 1e-3)
			local out = -(velocity.x * unit.x + velocity.z * unit.z)
			if out > 0 then
				velocity += unit * out * 0.45
			end
			if age >= FROM and age < TO then
				velocity += unit * (PULL / (TO - FROM))
			end
		end
	end
	player.Velocity = velocity
end
local function isEmpty(name: string): boolean
	return next(kept[name]) == nil
end
local function checkEmpty(what: string)
	for _, name in { "moves", "lines", "granted", "reloads" } do
		check(isEmpty(name), `{what}: {name} is empty`)
	end
end
-- A miner that has started its Silk at a player, both alone.
local function spitting(healthScale: number?)
	stage.Clean()
	Shared.Sight = function(from, to)
		return vector.magnitude(to - from)
	end
	local player = stage.Player(v(0, 0, 0))
	local miner = stage.Spawn(Ids.BentMiner, v(24, 0, 0), healthScale or 100)
	for _ = 1, 600 do
		if kept.moves[miner] then break end
		stage.Run(1 / 60)
	end
	check(kept.moves[miner] ~= nil, "it spits at a player alone")
	return miner, player
end

-- 1. Who is caught: one who stands, one who runs on, one who turns when they see it.
if not ONLY or ONLY == 1 then
	do
		local results = {}
		for _, mode in { "stands", "runs on", "steps out", "stops" } do
			local caughtCount, tries = 0, 0
			for n = 1, 16 do
				stage.Clean()
				local angle = n / 16 * 2 * math.pi
				local player = stage.Player(v(0, 0, 0))
				local miner = stage.Spawn(Ids.BentMiner, v(math.cos(angle) * 34, 0, math.sin(angle) * 34), 100)
				local run = if mode == "stands" then vector.zero else v(math.cos(n * 2.1), 0, math.sin(n * 2.1)) * 20
				local seenAt = nil
				for _ = 1, 480 do
					if not seenAt and kept.moves[miner] then seenAt = stage.Clock end
					if seenAt and stage.Clock - seenAt > 1.1 then break end
					local now = run
					if seenAt and stage.Clock - seenAt >= 0.3 then
						if mode == "steps out" and kept.moves[miner] then
							-- Straight off the line as it is drawn, to the side they are on.
							local move = kept.moves[miner]
							local off = player.Feet - move.From
							local side = v(math.cos(move.Yaw), 0, -math.sin(move.Yaw))
							now = side * (if vector.dot(off, side) >= 0 then 16 else -16)
						end
						if mode == "stops" then now = vector.zero end
					end
					-- Turned back at the arena's edge, before it is seen.
					local isOut = math.abs(player.Feet.x) > 45 or math.abs(player.Feet.z) > 45
					if isOut and not seenAt and vector.dot(player.Feet, run) > 0 then run = -run end
					player.Velocity = now
					stage.Run(1 / 60)
				end
				if not seenAt then continue end
				tries += 1
				if #acts(Acts.SilkHeave) > 0 then
					caughtCount += 1
				end
			end
			results[mode] = caughtCount / tries
			print(string.format("%-8s caught %d of %d", mode, caughtCount, tries))
		end
		check(results.stands == 1, "one who stands is always caught")
		check(results["steps out"] == 0, "one who steps out of the line never is")
	end
end

-- 2. The whole drag of one who stands, of one who runs from it.
if not ONLY or ONLY == 2 then
	for _, run in { 0, 20 } do
		local miner, player = spitting()
		local before = 0
		local from = stage.Clock
		local held, heldFor = false, 0
		for _ = 1, 900 do
			client(player, miner, if run > 0 and held then v(-run, 0, 0) else nil)
			stage.Run(1 / 60)
			if #acts(Acts.SilkHeave) > 0 and not held then
				held = true
				before = vector.magnitude(get(miner, "Position") - player.Feet)
				from = stage.Clock
			end
			if held and #acts(Acts.SilkSnap) + #acts(Acts.SilkDrop) > 0 then break end
		end
		heldFor = stage.Clock - from
		print(
			string.format(
				"dragged one running at %d away: %.1f -> %.1f studs, %d heaves, %.1f s, ended by %s",
				run,
				before,
				vector.magnitude(get(miner, "Position") - player.Feet),
				#acts(Acts.SilkHeave),
				heldFor,
				if #acts(Acts.SilkDrop) > 0 then "letting go" else "snapping"
			)
		)
		check(#acts(Acts.SilkHeave) <= 6, "six heaves at most")
		player.Velocity = vector.zero
		local strikes = #stage.Struck
		stage.Run(3)
		if run == 0 then check(#stage.Struck > strikes, "it bites whoever it hauled in") end
		check(isEmpty("moves") and isEmpty("lines"), "the drag over, nothing is kept of it")
		local at = get(miner, "Position")
		check(at ~= nil, "it lives on")
	end
end

-- 3. Hit at every stage: the line is gone at once, it lies open, and walks again.
if not ONLY or ONLY == 3 then
	for _, wait_ in { 0.05, 0.5, 0.85, 1.0, 1.6, 2.3 } do
		local miner, player = spitting()
		for _ = 1, math.round(wait_ * 60) do
			client(player, miner)
			stage.Run(1 / 60)
		end
		local struck = #stage.Struck
		local at = get(miner, "Position")
		stage.Enemies.Damage(player.Entity, miner, 1)
		check(#acts(Acts.SilkSnap) == 1, `hit at {wait_}: snapped`)
		local heaves = #acts(Acts.SilkHeave)
		stage.Run(1.3)
		local flung = vector.magnitude(get(miner, "Position") - at)
		check(flung > 2, `hit at {wait_}: flung back ({flung})`)
		check(#acts(Acts.SilkHeave) == heaves, `hit at {wait_}: no heave after`)
		check(#stage.Struck == struck, `hit at {wait_}: nobody hurt after`)
		stage.Run(0.3)
		check(kept.moves[miner] == nil, `hit at {wait_}: up again`)
		local stood = get(miner, "Position")
		player.Feet = v(-stood.x * 0.8, 0, 30)
		stage.Run(1.5)
		check(vector.magnitude(get(miner, "Position") - stood) > 3, `hit at {wait_}: walks again`)
	end
end

-- 4. Killed, and cleared, at every stage; the player gone at every stage.
if not ONLY or ONLY == 4 then
	for _, wait_ in { 0.05, 0.5, 0.85, 1.0, 1.6, 2.3 } do
		for _, how in { "killed", "cleared", "left" } do
			local miner, player = spitting(1)
			for _ = 1, math.round(wait_ * 60) do
				client(player, miner)
				stage.Run(1 / 60)
			end
			local struck = #stage.Struck
			if how == "killed" then
				stage.Enemies.Damage(player.Entity, miner, 1e6)
				check(#acts(Acts.SilkSnap) == 1, `killed at {wait_}: snapped`)
			elseif how == "cleared" then
				stage.Enemies.ClearAll()
			else
				player.Leave()
			end
			stage.Run(if how == "left" then 3 else 0.5)
			if how == "killed" then check(#stage.Struck == struck, `killed at {wait_}: nobody hurt after`) end
			if how == "left" then stage.Enemies.ClearAll() end
			stage.Run(5)
			checkEmpty(`{how} at {wait_}`)
			check(isEmpty("graces"), `{how} at {wait_}: graces run out`)
		end
	end
end

-- 5. A wall comes between them.
if not ONLY or ONLY == 5 then
	do
		local miner, player = spitting()
		for _ = 1, 90 do
			client(player, miner)
			stage.Run(1 / 60)
		end
		Shared.Sight = function()
			return 1
		end
		stage.Run(0.5)
		check(#acts(Acts.SilkSnap) == 1, "a wall between them snaps it")
	end
end

-- 6. Five of them on one player: never two lines at once, and a rest between.
if not ONLY or ONLY == 6 then
	do
		stage.Clean()
		Shared.Sight = function(from, to)
			return vector.magnitude(to - from)
		end
		local player = stage.Player(v(0, 0, 0))
		for n = 1, 5 do
			stage.Spawn(Ids.BentMiner, v(26, 0, n * 4 - 12), 100)
		end
		local most, catches = 0, 0
		local wasHeld = false
		for _ = 1, 60 * 40 do
			stage.Run(1 / 60)
			player.Feet = vector.zero
			local count = 0
			for _, move in kept.moves do
				if move.Stage == "Spit" or move.Stage == "Reel" then
					count += 1
				end
			end
			most = math.max(most, count)
			local isHeld = next(kept.lines) ~= nil
				and kept.moves[kept.lines[player.Id]] ~= nil
				and kept.moves[kept.lines[player.Id]].Stage == "Reel"
			if isHeld and not wasHeld then
				catches += 1
			end
			wasHeld = isHeld
		end
		print(string.format("five on one player for 40 s: at most %d lines at once, %d catches", most, catches))
		check(most == 1, "one line on a player at a time")
	end
end

-- 7. It comes from the side: a crowd of 30 from one way with 4 behind it, how far round from the crowd's middle each
-- spits from.
if not ONLY or ONLY == 7 then
	do
		local angles = {}
		for run = 1, 6 do
			stage.Clean()
			stage.Player(v(-40, 0, 0))
			for n = 1, 30 do
				stage.Spawn(Ids.InfestedMiner, v(10 + n % 6 * 3, 0, (n // 6) * 4 - 10), 100)
			end
			local miners = {}
			for n = 1, 4 do
				miners[n] = stage.Spawn(Ids.BentMiner, v(40, 0, n * 4 - 10 + run), 100)
			end
			local seen = {}
			stage.Run(14, function()
				for _, miner in miners do
					local move = kept.moves[miner]
					if not move or seen[miner] then continue end
					seen[miner] = true
					local at = get(miner, "Position")
					local sum = vector.zero
					for entity, position in
						stage.EnemyWorld:query(stage.Components.Position):with(stage.Tags.Enemy) :: any
					do
						if table.find(miners, entity) then continue end
						local way = position - v(-40, 0, 0)
						sum += way / math.max(vector.magnitude(way), 1)
					end
					local way = at - v(-40, 0, 0)
					local cos = vector.dot(vector.normalize(sum), vector.normalize(way))
					table.insert(angles, math.deg(math.acos(math.clamp(cos, -1, 1))))
				end
			end)
		end
		table.sort(angles)
		print(
			string.format(
				"spits from %.0f degrees round the crowd's middle (median of %d; %.0f to %.0f)",
				angles[math.ceil(#angles / 2)] or -1,
				#angles,
				angles[1] or -1,
				angles[#angles] or -1
			)
		)
		check((angles[math.ceil(#angles / 2)] or 0) > 30, "it comes from the side")
	end
end

print(`{stage.Checked - stage.Failed} of {stage.Checked} checks passed`)
process.exit(if stage.Failed > 0 then 1 else 0)
