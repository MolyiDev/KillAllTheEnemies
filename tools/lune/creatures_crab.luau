-- The Cart Crab's whole life on the real crowd (creatures_stage.luau): it shuts when hurt enough, takes next to nothing,
-- springs at who stands at its claw or only climbs out, is soft while it does, and is hit, killed, thrown and cleared at
-- every stage.
--   lune run tools/lune/creatures_crab.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
H.Seed = 7
local stage = require("./creatures_stage")(H, { "CartCrab" })
local Ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local check, get = stage.Check, stage.Get
local v = vector.create

local function stateOf(crab)
	return stage.Enemies.GetState(crab)
end
local function until_(seconds: number, done: () -> boolean): number
	local from = stage.Clock
	while stage.Clock - from < seconds and not done() do
		stage.Run(1 / 60)
	end
	return stage.Clock - from
end
-- A crab shut 14 studs from a player (out of its claw's reach), facing them, of 100 times its health so it lives.
local function shutCrab(scale: number?)
	stage.Clean()
	local player = stage.Player(v(0, 0, 0))
	local crab = stage.Spawn(Ids.CartCrab, v(0, 0, 26), scale or 100)
	stage.Run(2.4)
	stage.Enemies.Damage(player.Entity, crab, 80 * (scale or 100) * 0.21)
	until_(1, function()
		return stateOf(crab) == 1
	end)
	return crab, player
end
local function takes(crab, player): number
	local before = get(crab, "CurrentHealth")
	stage.Enemies.Damage(player.Entity, crab, 100)
	return (before - (get(crab, "CurrentHealth") or 0)) / 100
end

-- 1. Shut, soft, open: what a blow takes in each, how long each lasts, and never shut again at once.
do
	local crab, player = shutCrab()
	check(stateOf(crab) == 1, "hurt a fifth of its health it shuts")
	stage.Run(0.4)
	local at = get(crab, "Position")
	local inShut = takes(crab, player)
	local shutFor = 0.4 + until_(6, function()
		return stateOf(crab) == 2
	end)
	stage.Run(0.2)
	local inSoft = takes(crab, player)
	local softFor = 0.2 + until_(4, function()
		return stateOf(crab) == 0
	end)
	check(get(crab, "Position") == at, "it stands where it shut till it is out")
	local inOpen = takes(crab, player)
	stage.Enemies.Damage(player.Entity, crab, 8000 * 0.3)
	local openFor = until_(8, function()
		return stateOf(crab) == 1
	end)
	print(
		string.format("a blow of 100 takes %.0f shut, %.0f soft, %.0f open", inShut * 100, inSoft * 100, inOpen * 100)
	)
	print(
		string.format(
			"shut %.1f s, soft %.1f s, open %.1f s under fire before it shuts again",
			shutFor,
			softFor,
			openFor
		)
	)
	check(
		math.abs(inShut - 0.12) < 0.01 and math.abs(inSoft - 1.75) < 0.01 and math.abs(inOpen - 1) < 0.01,
		"the shares"
	)
	check(shutFor > 2.9 and shutFor < 4.4, "shut 2.5 to 3.5 s past its clip")
	check(openFor >= 3.9, "open 4 s at least")
end

-- 2. The ambush: who stands at its claw is hit, who steps out on its warning is not, who stands behind it is let be.
do
	local hits = { Stand = 0, Leave = 0, Behind = 0, Wide = 0 }
	local told = 0
	for run = 1, 20 do
		for _, how in { "Stand", "Leave", "Behind", "Wide" } do
			local crab, player = shutCrab()
			local at, yaw = get(crab, "Position"), get(crab, "Yaw")
			local ahead = v(math.sin(yaw), 0, math.cos(yaw))
			local side = v(ahead.z, 0, -ahead.x)
			player.Feet = if how == "Behind"
				then at - ahead * 6
				elseif how == "Wide" then at + (ahead * 0.5 + side * 0.87) * 6
				else at + ahead * 6
			table.clear(stage.Struck)
			table.clear(stage.Sent)
			local waited = until_(6, function()
				return stage.Count("Telegraph") > 0 or stateOf(crab) == 2
			end)
			check(waited < 5, "it opens")
			if stage.Count("Telegraph") > 0 then
				told += 1
				if how == "Leave" then
					stage.Run(0.2 + run / 20 * 0.15)
					player.Velocity = ahead * 16
				end
			end
			stage.Run(1.2)
			for _, struck in stage.Struck do
				if struck.Amount > 30 then
					hits[how] += 1
					break
				end
			end
		end
	end
	print(
		`ambush, 20 each: standing hit {hits.Stand}, 60 degrees to its side hit {hits.Wide}, leaving hit {hits.Leave}, behind it hit {hits.Behind} ({told} warned)`
	)
	check(hits.Stand == 20 and hits.Wide == 20 and hits.Leave == 0 and hits.Behind == 0, "the ambush")
end

-- 3. Killed at every stage: nothing lands, nothing is kept.
do
	for _, when in { "shut", "rattling", "snapping", "soft" } do
		local crab, player = shutCrab()
		local at, yaw = get(crab, "Position"), get(crab, "Yaw")
		if when ~= "soft" then player.Feet = at + v(math.sin(yaw), 0, math.cos(yaw)) * 6 end
		table.clear(stage.Sent)
		if when == "rattling" or when == "snapping" then
			until_(6, function()
				return stage.Count("Telegraph") > 0
			end)
			stage.Run(if when == "rattling" then 0.2 else 0.8)
		elseif when == "soft" then
			until_(6, function()
				return stateOf(crab) == 2
			end)
		end
		table.clear(stage.Struck)
		stage.Enemies.Kill(player.Entity, crab, 1)
		stage.Run(2)
		check(not stage.EnemyWorld:contains(crab) and #stage.Struck == 0, `killed {when}, nothing lands`)
		check(#stage.Attacks.GetWarnings() == 0, `killed {when}, no warning stays`)
	end
	-- The next body on a used entity takes whole blows.
	stage.Clean()
	local player = stage.Player(v(0, 0, 0))
	for _ = 1, 5 do
		local miner = stage.Spawn(Ids.InfestedMiner, v(30, 0, 0), 100)
		stage.Run(0.5)
		check(math.abs(takes(miner, player) - 1) < 0.01, "no share is left on a used id")
	end
end

-- 4. Thrown by an event mid-shut: knocked open; its player gone; the match cleared.
do
	local crab = shutCrab()
	stage.Run(1)
	stage.Movement.Throw({ crab }, 40)
	stage.Run(0.2)
	check(stateOf(crab) == 0 and get(crab, "HitShare") == nil, "a throw knocks it open")
	local at = get(crab, "Position")
	stage.Run(3)
	check(get(crab, "Position") ~= at, "and it walks on")

	local other, player = shutCrab()
	player.Leave()
	stage.Run(7)
	check(stage.EnemyWorld:contains(other) and stateOf(other) == 0, "its player gone, it is out all the same")

	shutCrab()
	stage.Enemies.ClearAll()
	stage.Attacks.Reset()
	stage.Run(2)
	check(stage.Enemies.GetCount() == 0, "cleared shut, nothing stays")
end

-- 5. How long a crab lasts under one steady gun, against the same health with no cart.
do
	local crab, player = shutCrab(5)
	stage.Clean()
	player = stage.Player(v(0, 0, 0))
	crab = stage.Spawn(Ids.CartCrab, v(0, 0, 40), 5)
	stage.Run(2)
	local from, shots = stage.Clock, 0
	while stage.EnemyWorld:contains(crab) and stage.Clock - from < 60 do
		stage.Enemies.Damage(player.Entity, crab, 10)
		shots += 1
		player.Feet = (get(crab, "Position") or v(0, 0, 0)) + v(0, 0, -20)
		stage.Run(0.1)
	end
	print(string.format("400 health at 100 a second: %.1f s with the cart, 4.0 without", stage.Clock - from))
end

print(`{stage.Checked - stage.Failed} of {stage.Checked} held`)
if stage.Failed > 0 then process.exit(1) end
