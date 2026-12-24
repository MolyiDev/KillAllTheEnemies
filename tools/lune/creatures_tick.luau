-- The Burst Tick's whole life on the real crowd (creatures_stage.luau): it digs in, waits, is walked into, is shot, is
-- killed at every stage, is waited out, chains, loses its target and is cleared mid-move.
--   lune run tools/lune/creatures_tick.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
H.Seed = 7
local stage = require("./creatures_stage")(H, { "BurstTick" })
local Ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local check, get = stage.Check, stage.Get
local v = vector.create

local function stateOf(tick)
	return stage.Enemies.GetState(tick)
end
-- A tick dug in and armed at about 14 studs from a player standing at the middle, and that player.
local function mine(healthScale: number?)
	stage.Clean()
	local player = stage.Player(v(0, 0, 0))
	local tick = stage.Spawn(Ids.BurstTick, v(24, 0, 0), healthScale)
	for _ = 1, 60 do
		stage.Run(0.2)
		if stateOf(tick) == 1 then break end
	end
	stage.Run(1.3)
	return tick, player
end
local function until_(seconds: number, done: () -> boolean): number
	local from = stage.Clock
	while stage.Clock - from < seconds and not done() do
		stage.Run(1 / 60)
	end
	return stage.Clock - from
end

-- 1. Digs in in the way, and holds there under a crowd.
do
	local tick, player = mine()
	check(stateOf(tick) == 1, "it digs in")
	local at = get(tick, "Position")
	print(
		string.format(
			"dug in %.1f studs from a standing player, at %.1f s",
			vector.magnitude(at - player.Feet),
			stage.Clock
		)
	)
	check(vector.magnitude(at - player.Feet) > 7, "never inside its own trigger")
	for i = 1, 12 do
		stage.Spawn(Ids.InfestedMiner, at + v(3 + i % 4, 0, i % 5 - 2))
	end
	stage.Movement.Throw({ tick }, 40)
	stage.Movement.Push({ tick }, v(1, 0, 0) :: any, 12)
	stage.Run(4)
	check(get(tick, "Position") == at, "nothing moves it: the crowd, a throw, a push")
end

-- 2. A runner: it digs in ahead of them.
do
	local ahead, tries = 0, 0
	for run = 1, 8 do
		stage.Clean()
		local player = stage.Player(v(-60, 0, 0))
		player.Velocity = v(16, 0, 0)
		local tick = stage.Spawn(Ids.BurstTick, v(-10 + run * 2, 0, if run % 2 == 0 then 16 else -16))
		local took = until_(6, function()
			return stateOf(tick) == 1
		end)
		if took >= 6 then continue end
		tries += 1
		if get(tick, "Position").x > player.Feet.x + 7 then
			ahead += 1
		end
	end
	print(`a runner at 16 studs a second: {tries} of 8 dug in, {ahead} of them ahead`)
	check(tries >= 5 and ahead == tries, "it digs in ahead of a runner")
end

-- 3. Walked into: who stands is hit, who turns back is not.
do
	local hits = { Stand = 0, Leave = 0 }
	for run = 1, 20 do
		for _, how in { "Stand", "Leave" } do
			local tick, player = mine()
			local at = get(tick, "Position")
			local way = vector.normalize(at - player.Feet)
			player.Velocity = way * 16
			local set = until_(4, function()
				return stateOf(tick) == 2
			end)
			check(set < 4, "a player near sets it off")
			-- They see it 0.2 to 0.35 s late, then stop, or turn back.
			stage.Run(0.2 + run / 20 * 0.15)
			player.Velocity = if how == "Stand" then vector.zero else way * -16
			stage.Run(1.2)
			if #stage.Struck > 0 then
				hits[how] += 1
			end
			check(not stage.EnemyWorld:contains(tick), "it is gone with its blast")
		end
	end
	print(`walked into, 20 each: standing hit {hits.Stand}, turning back within 0.35 s hit {hits.Leave}`)
	check(hits.Stand == 20 and hits.Leave == 0, "who stands is hit and who leaves is not")
end

-- 4. Shot among the pack: it goes off and the pack with it, paid to the shooter.
do
	local tick, player = mine()
	local at = get(tick, "Position")
	local pack = {}
	for i = 1, 10 do
		local angle = i / 10 * math.pi * 2
		pack[i] = stage.Spawn(Ids.InfestedMiner, at + v(math.cos(angle) * 6, 0, math.sin(angle) * 6))
	end
	local big = stage.Spawn(Ids.CartCrab, at + v(0, 0, 5))
	stage.Run(0.4)
	player.Feet = at + v(-25, 0, 0)
	stage.Run(0.2)
	local paid = 0
	stage.Enemies.OnEnemyDied:Connect(function()
		paid += 1
	end)
	stage.Enemies.Damage(player.Entity, tick, 500)
	check(stage.EnemyWorld:contains(tick), "the shot leaves it standing to go off")
	local took = until_(2, function()
		return not stage.EnemyWorld:contains(tick)
	end)
	local left = 0
	for _, body in pack do
		if stage.EnemyWorld:contains(body) then
			left += 1
		end
	end
	print(
		string.format(
			"shot in a pack of 10: burst %.2f s later, %d left, a cart crab at %.0f of 80, %d kills paid",
			took,
			left,
			get(big, "CurrentHealth") or 0,
			paid
		)
	)
	check(took < 0.5 and left == 0 and paid == 11, "it clears the pack round it, each paid")
	stage.Run(1)
	check(#stage.Struck == 0, "its shooter 25 studs off is not hit")
end

-- 5. A chain: mines in each other's blast go one after another.
do
	stage.Clean()
	local player = stage.Player(v(0, 0, 0))
	local ticks = {}
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2
		ticks[i] = stage.Spawn(Ids.BurstTick, v(math.cos(angle) * 30, 0, math.sin(angle) * 30))
	end
	stage.Run(7)
	local dug, nearest = 0, math.huge
	for i, tick in ticks do
		if stateOf(tick) ~= 1 then continue end
		dug += 1
		for j = i + 1, #ticks do
			if stateOf(ticks[j]) == 1 then
				nearest = math.min(nearest, vector.magnitude(get(tick, "Position") - get(ticks[j], "Position")))
			end
		end
	end
	print(string.format("8 round one player: %d dug in, the nearest two %.1f studs apart", dug, nearest))
	check(dug >= 1 and dug <= 5 and nearest >= 7.5, "at most 5, none on another")
	player.Leave()
end

-- 6. Killed at every stage: before it is armed it only dies, in its fuse it does not burst, nothing is left behind.
do
	stage.Clean()
	local player = stage.Player(v(0, 0, 0))
	local tick = stage.Spawn(Ids.BurstTick, v(24, 0, 0))
	until_(12, function()
		return stateOf(tick) == 1
	end)
	stage.Run(0.3)
	stage.Enemies.Damage(player.Entity, tick, 500)
	check(not stage.EnemyWorld:contains(tick), "half dug in it only dies")
	stage.Run(2)
	check(stage.Count("Telegraph") == 0, "and warns of nothing")

	stage.Clean()
	player = stage.Player(v(0, 0, 0))
	tick = stage.Spawn(Ids.BurstTick, v(5, 0, 0))
	stage.Run(2.2)
	check(stage.Count("Telegraph") == 1, "with its target on it, it stands and burns its fuse")
	stage.Enemies.Damage(player.Entity, tick, 500)
	stage.Run(2)
	check(not stage.EnemyWorld:contains(tick) and #stage.Struck == 0, "killed in its fuse it does not burst")
	check(#stage.Attacks.GetWarnings() == 0, "and its warning is taken back")

	stage.Clean()
	player = stage.Player(v(0, 0, 0))
	tick = stage.Spawn(Ids.BurstTick, v(5, 0, 0))
	stage.Run(4)
	check(#stage.Struck == 1 and not stage.EnemyWorld:contains(tick), "left alone, its fuse bursts and hits who stands")

	tick, player = mine()
	stage.Enemies.Damage(player.Entity, tick, 500)
	stage.Run(0.1)
	stage.Enemies.Damage(player.Entity, tick, 5000)
	check(stage.EnemyWorld:contains(tick), "going off, nothing stops it")
	stage.Enemies.Remove(tick, true)
	stage.Run(2)
	check(#stage.Struck == 0 and #stage.Attacks.GetWarnings() == 0, "taken out as it goes off, no blast is left")
end

-- 7. Waited out, left behind, its target gone, the match cleared.
do
	local tick, player = mine()
	local out = until_(20, function()
		return stateOf(tick) == 0
	end)
	print(string.format("waited out, it climbs out after %.1f s", out))
	check(out < 15, "it climbs out")
	stage.Run(1.2)
	local at = get(tick, "Position")
	stage.Run(4)
	check(not stage.EnemyWorld:contains(tick) or get(tick, "Position") ~= at, "and hunts again")

	tick, player = mine()
	player.Feet = get(tick, "Position") + v(60, 0, 0)
	out = until_(20, function()
		return stateOf(tick) == 0
	end)
	print(string.format("left 60 studs behind, after %.1f s", out))
	check(out < 4, "left behind it climbs out sooner")

	tick, player = mine()
	player.Leave()
	stage.Run(6)
	check(stage.EnemyWorld:contains(tick) and stateOf(tick) == 0, "with nobody left it is out and waiting")

	tick, player = mine()
	stage.Enemies.Damage(player.Entity, tick, 500)
	stage.Run(0.1)
	player.Leave()
	stage.Run(2)
	check(not stage.EnemyWorld:contains(tick), "its shooter gone, it bursts all the same")

	tick = mine()
	stage.Enemies.ClearAll()
	stage.Attacks.Reset()
	stage.Run(2)
	check(stage.Enemies.GetCount() == 0, "cleared mid-move, nothing stays")
end

-- 8. Nothing kept of the bodies gone: every table of the kind empty (its upvalues, read through debug is not lune's:
-- a hundred lives, then the memory).
do
	stage.Clean()
	local entity = stage.Spawn(Ids.BurstTick, v(0, 0, 20))
	check(stage.EnemyWorld:has(entity, stage.Tags.Rooted) == false, "a fresh one on a used id is not rooted")
	stage.Clean()
	local kind = H.require("ServerScriptService/Server/Services/CreaturesService/Kinds/BurstTick")
	check(pcall(kind.Step, 1e6, 0), "with none alive its step does nothing")
end

print(`{stage.Checked - stage.Failed} of {stage.Checked} held`)
if stage.Failed > 0 then process.exit(1) end
