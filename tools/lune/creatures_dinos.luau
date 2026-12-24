-- The dig's dinosaurs on the real crowd (creatures_stage.luau): the Long Neck's three blows (who stands is hit, who
-- answers is not, its head stuck after, one rock at a time however many stand) and the Pterodactyl's dive (stuck, then
-- back up), each killed, thrown and cleared at every stage.
--   lune run tools/lune/creatures_dinos.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
H.Seed = 7
local stage = require("./creatures_stage")(H, {})
local Ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local LongNeck = H.require("ReplicatedStorage/Data/Enemies/LongNeck")
local Pterodactyl = H.require("ReplicatedStorage/Data/Enemies/Pterodactyl")
local longNeckTune = H.require("ReplicatedStorage/Shared/Utils/longNeckTune")
local pteroTune = H.require("ReplicatedStorage/Shared/Utils/pteroTune")
local check, get = stage.Check, stage.Get
local v = vector.create

local function until_(seconds: number, done: () -> any): number
	local from = stage.Clock
	while stage.Clock - from < seconds and not done() do
		stage.Run(1 / 60)
	end
	return stage.Clock - from
end
local function warnings(): number
	return stage.Count("Telegraph")
end
-- A Long Neck out of the floor with a player `away` studs off, run until it starts attack `index`.
local function startOf(index: number, away: number)
	stage.Clean()
	local player = stage.Player(v(0, 0, 0))
	local neck = stage.Spawn(Ids.LongNeck, v(0, 0, away))
	until_(20, function()
		return warnings() > 0 and get(neck, "AttackIndex") == index
	end)
	return neck, player
end

-- 1. Each blow on one who stands, and on one who answers it 0.45 s after its warning shows.
local MOVES = {
	{ Name = "NeckSlam", Index = 1, Away = 12, Answer = v(16, 0, 0), Length = 3 },
	{ Name = "TailSpin", Index = 2, Away = 4.5, Answer = v(0, 0, -16), Length = 2.3 },
	{ Name = "Boulder", Index = 3, Away = 34, Answer = v(16, 0, 0), Length = 3 },
}
for _, move in MOVES do
	for _, answers in { false, true } do
		local neck, player = startOf(move.Index, move.Away)
		check(warnings() > 0, `{move.Name} starts`)
		if warnings() == 0 then continue end
		local at, yaw, from = get(neck, "Position"), get(neck, "Yaw"), stage.Clock
		if answers then
			stage.Run(0.45)
			player.Velocity = move.Answer
		end
		stage.Run(move.Length - (stage.Clock - from) - 0.05)
		local hits = #stage.Struck
		check(
			if answers then hits == 0 else hits == 1,
			`{move.Name}: {hits} blows on one who {if answers then "answers" else "stands"}`
		)
		check(
			vector.magnitude(get(neck, "Position") - at) < 0.8,
			`{move.Name}: it holds its ground (a body it stands in nudges it)`
		)
		check(math.abs(get(neck, "Yaw") - yaw) < 1e-3, `{move.Name}: it holds its facing`)
		player.Velocity = v(0, 0, 0)
		player.Feet = get(neck, "Position") + v(30, 0, 30)
		stage.Run(2)
		check(vector.magnitude(get(neck, "Position") - at) > 1, `{move.Name}: it walks again`)
	end
end

-- 2. Its head stuck: from the blow to LOOSE a gun hits it on the floor, and its state says so.
do
	local neck = startOf(1, 12)
	local seen, stuckFor = false, 0
	for _ = 1, 200 do
		stage.Run(1 / 60)
		local isStuck = stage.Enemies.GetState(neck) == longNeckTune.STUCK_STATE
		check(isStuck == (get(neck, "AimPieces") == longNeckTune.STUCK), "its pieces are its state's")
		if isStuck then
			seen = true
			stuckFor += 1 / 60
		end
	end
	check(seen and math.abs(stuckFor - 0.9) < 0.05, `stuck {stuckFor} s`)
	check(get(neck, "AimPieces") == LongNeck.AimPieces, "its own pieces again")
	print(string.format("stuck %.2f s", stuckFor))
end

-- 3. Killed before its blow, the blow never lands; a rock already in the air does.
for _, move in MOVES do
	local neck, player = startOf(move.Index, move.Away)
	stage.Run(0.8)
	stage.Enemies.Kill(player.Entity, neck, 1e6)
	stage.Run(3)
	check(#stage.Struck == 0, `{move.Name}: killed first, it still hit`)
end
do
	local neck, player = startOf(3, 34)
	stage.Run(longNeckTune.ROCK.RELEASE + 0.1)
	stage.Enemies.Kill(player.Entity, neck, 1e6)
	stage.Run(1)
	check(#stage.Struck == 1, "a rock let go lands")
end

-- 4. Thrown off its blow by an event it lets go of everything.
for _, move in MOVES do
	local neck = startOf(move.Index, move.Away)
	stage.Run(0.5)
	stage.Movement.Throw({ neck }, 20)
	stage.Run(0.1)
	stage.Run(3)
	check(#stage.Struck <= 1 and stage.Enemies.GetState(neck) == 0, `{move.Name}: thrown off it`)
end

-- 5. Four of them after a player who runs wide round them: one rock at a time.
do
	stage.Clean()
	local player = stage.Player(v(56, 0, 0))
	for i = 1, 4 do
		stage.Spawn(Ids.LongNeck, v(i * 8 - 20, 0, i * 5 - 12))
	end
	local from = stage.Clock
	stage.Run(40, function(clock)
		local angle = (clock - from) * 16 / 56
		player.Velocity = v(-math.sin(angle), 0, math.cos(angle)) * 16
	end)
	local rocks, last, closest = 0, -math.huge, math.huge
	for _, sent in stage.Sent do
		if sent.Name ~= "Telegraph" or sent.Args[5] ~= 7 then continue end
		rocks += 1
		closest = math.min(closest, sent.At - last)
		last = sent.At
	end
	print(
		`four of them, 40 s: {rocks} rocks, the nearest two {string.format("%.2f", closest)} s apart, {warnings()} blows`
	)
	check(rocks > 0 and closest >= longNeckTune.ROCK.RELEASE + 2.4, "one rock at a time")
end

-- 6. The Pterodactyl: it dives, is stuck where it lands till its beak is loose, and climbs back.
do
	stage.Clean()
	local player = stage.Player(v(0, 0, 0))
	local ptero = stage.Spawn(Ids.Pterodactyl, v(0, 0, 24))
	local waited = until_(20, function()
		return warnings() > 0
	end)
	check(warnings() == 1, "it dives")
	player.Velocity = v(16, 0, 0)
	until_(3, function()
		return get(ptero, "Position").y < 0.1
	end)
	player.Velocity = v(0, 0, 0)
	local down, stuck = get(ptero, "Position"), 0
	for _ = 1, 60 * 4 do
		stage.Run(1 / 60)
		if get(ptero, "AimPieces") == pteroTune.STUCK then
			stuck += 1 / 60
			check(vector.magnitude(get(ptero, "Position") - down) < 0.05, "it stays on its mark while it is stuck")
		end
	end
	check(#stage.Struck == 0, "one who runs off the mark is not hit")
	check(math.abs(stuck - pteroTune.LOOSE) < 0.17, `stuck {stuck} s`)
	check(get(ptero, "Position").y > Pterodactyl.Flight.Height - 2, "it is back in the air")
	print(string.format("its first dive after %.1f s, stuck %.2f s", waited, stuck))
end

-- 7. Cleared in the middle of everything: nothing left, and the next run starts clean.
for _ = 1, 3 do
	stage.Clean()
	stage.Player(v(0, 0, 0))
	for i = 1, 4 do
		stage.Spawn(Ids.LongNeck, v(i * 6, 0, 14))
		stage.Spawn(Ids.Pterodactyl, v(-i * 5, 0, 20))
	end
	stage.Run(6 + _)
end
stage.Clean()
stage.Run(1)
check(stage.Enemies.GetCount() == 0, "all gone")

print(`{stage.Checked} checked, {stage.Failed} failed`)
if stage.Failed > 0 then process.exit(1) end
