-- The Web Spinner's puppets on the real crowd (creatures_stage.luau): it drops in, casts, holds, a thread is outrun, it
-- is killed or cleared at every stage, and its puppets are killed under it.
--   lune run tools/lune/creatures_spinner.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)
H.Seed = 7
local PATH = "ServerScriptService/Server/Services/CreaturesService/Kinds/WebSpinner"
local TEMP = (process.env.TMPDIR or "/tmp") .. "/creatures_spinner_kind.luau"
local source = fs.readFile(ROOT .. "/src/Game/Server/Services/CreaturesService/Kinds/WebSpinner.luau")
fs.writeFile(
	TEMP,
	(
		string.gsub(
			source,
			"return WebSpinner%s*$",
			"local opened: any = WebSpinner\nopened.Kept = { spinners = spinners, holders = holders, stunned = stunned }\nreturn WebSpinner\n"
		)
	)
)
H.Replace(PATH, TEMP)
local stage = require("./creatures_stage")(H, { "WebSpinner" })
local Ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local Acts = H.require("ReplicatedStorage/Types/Enums/ECreatureActs")
local kept = H.require(PATH).Kept
fs.removeFile(TEMP)
local check, get = stage.Check, stage.Get
local v = vector.create

local told: { [number]: number } = {}
local act = stage.Enemies.Act
stage.Enemies.Act = function(entity, name, ...)
	told[name] = (told[name] or 0) + 1
	act(entity, name, ...)
end
local function setUp(miners: number, healthScale: number?)
	stage.Clean()
	table.clear(told)
	local player = stage.Player(v(-30, 0, 0))
	local spinner = stage.Spawn(Ids.WebSpinner, v(0, 0, 0), healthScale or 1000)
	local crowd = {}
	for n = 1, miners do
		crowd[n] = stage.Spawn(Ids.InfestedMiner, v(-3, 0, n * 4 - miners * 2 - 2), 1000)
	end
	return spinner, player, crowd
end
local function countHeld(crowd): number
	local count = 0
	for _, body in crowd do
		if get(body, "HitShare") then
			count += 1
		end
	end
	return count
end
local function checkEmpty(what: string)
	for name, list in kept do
		check(next(list) == nil, `{what}: {name} is empty`)
	end
end

-- 1. It drops in, casts, ties two, and they take a third of a blow and walk quicker; two of them hop on its pulls.
do
	local spinner, player, crowd = setUp(6)
	stage.Run(1.5)
	check(countHeld(crowd) == 0, "nothing is held while it drops in")
	local tiedAt = nil
	local from = stage.Clock
	stage.Run(4, function(clock)
		if not tiedAt and countHeld(crowd) == 2 then tiedAt = clock - from + 1.5 end
	end)
	check(tiedAt ~= nil, "it ties two")
	print(string.format("two tied %.1f s after it came on", tiedAt or -1))
	check(countHeld(crowd) <= 2, "two and no more")
	local held, free = nil, nil
	for _, body in crowd do
		if get(body, "HitShare") then
			held = body
		else
			free = body
		end
	end
	stage.Run(0.5)
	local before, freeBefore = get(held, "CurrentHealth"), get(free, "CurrentHealth")
	stage.Enemies.Damage(player.Entity, held, 100)
	stage.Enemies.Damage(player.Entity, free, 100)
	print(
		string.format(
			"a blow of 100: %.0f off a puppet, %.0f off a free one; %.1f and %.1f studs a second",
			before - get(held, "CurrentHealth"),
			freeBefore - get(free, "CurrentHealth"),
			get(held, "MovementSpeed"),
			get(free, "MovementSpeed")
		)
	)
	check(math.abs(before - get(held, "CurrentHealth") - 35) < 0.1, "a puppet takes 0.35 of a blow")
	local highest, longest = 0, 0
	stage.Run(12, function()
		for _, body in crowd do
			if get(body, "HitShare") then
				highest = math.max(highest, get(body, "Position").y)
				local away = get(body, "Position") - get(spinner, "Position")
				longest = math.max(longest, vector.magnitude(v(away.x, 0, away.z)))
			end
		end
	end)
	print(
		string.format(
			"hopped %.1f studs at most, longest thread %.1f flat, snapped %d",
			highest,
			longest,
			told[Acts.TieSnap] or 0
		)
	)
	check(highest > 0.3 and highest < 4, "pulled up a little")
	check(longest <= 23, "no thread past its length")
	-- Its body is over their heads: they stand under it.
	local nearest = math.huge
	for _, body in crowd do
		local away = get(body, "Position") - get(spinner, "Position")
		nearest = math.min(nearest, vector.magnitude(v(away.x, 0, away.z)))
	end
	print(string.format("nearest monster to under it: %.1f studs", nearest))
	-- Cut down: all it held falls, takes the whole of a blow, and moves again after.
	local puppets = {}
	for _, body in crowd do
		if get(body, "HitShare") then table.insert(puppets, body) end
	end
	stage.Enemies.Damage(player.Entity, spinner, 1e9)
	check((told[Acts.TieFall] or 0) == #puppets and #puppets > 0, "every puppet falls")
	local struck = #stage.Struck
	stage.Run(0.4)
	for _, body in puppets do
		check(get(body, "HitShare") == nil, "a fallen one takes the whole of a blow")
		check(math.abs(get(body, "MovementSpeed") - 12) < 1e-6, "its own speed again")
		check(kept.stunned[body] ~= nil, "it is stunned")
	end
	local struckBy = {}
	stage.Run(2.4)
	for i = struck + 1, #stage.Struck do
		struckBy[stage.Struck[i].Source] = true
	end
	for _, body in puppets do
		check(not struckBy[body], "a stunned one hurts nobody")
	end
	player.Velocity = v(20, 0, 6)
	stage.Run(0.8)
	local spots = {}
	for i, body in puppets do
		spots[i] = get(body, "Position")
	end
	stage.Run(3)
	for i, body in puppets do
		local walked = vector.magnitude(get(body, "Position") - spots[i])
		check(walked > 1, `it walks again ({walked} studs)`)
	end
	stage.Enemies.ClearAll()
	checkEmpty("killed and cleared")
end

-- 2. Killed or cleared at every stage; its puppets killed one after the other under it.
for _, wait_ in { 0.5, 1.75, 2.2, 2.75, 3.0, 3.6, 5 } do
	for _, how in { "killed", "cleared", "puppets killed", "all in one volley" } do
		local spinner, player, crowd = setUp(3)
		stage.Run(wait_)
		if how == "killed" then
			stage.Enemies.Damage(player.Entity, spinner, 1e9)
		elseif how == "cleared" then
			stage.Enemies.ClearAll()
		elseif how == "puppets killed" then
			for _, body in crowd do
				stage.Enemies.Damage(player.Entity, body, 1e9)
				stage.Run(0.3)
			end
			check(next(kept.holders) == nil, `puppets killed at {wait_}: none held`)
			stage.Run(1)
			stage.Enemies.Damage(player.Entity, spinner, 1e9)
		else
			local all = table.clone(crowd)
			table.insert(all, 2, spinner)
			stage.Enemies.DamageMultiple(player.Entity, all, 1e9)
		end
		stage.Run(3.5)
		for _, body in crowd do
			check(get(body, "HitShare") == nil, `{how} at {wait_}: nobody is left held`)
		end
		checkEmpty(`{how} at {wait_}`)
	end
end

-- 3. A puppet carried far off snaps its thread, and it casts again.
do
	local spinner, _, crowd = setUp(2)
	for _ = 1, 80 do
		if countHeld(crowd) == 2 then break end
		stage.Run(0.1)
	end
	check(countHeld(crowd) == 2, "both held")
	stage.EnemyWorld:set(crowd[1], stage.Components.Position, get(spinner, "Position") + v(0, 0, 40))
	stage.Run(0.1)
	check((told[Acts.TieSnap] or 0) == 1 and countHeld(crowd) == 1, "too long a thread snaps")
	stage.Clean()
	checkEmpty("cleaned")
end

print(`{stage.Checked - stage.Failed} of {stage.Checked} checks passed`)
process.exit(if stage.Failed > 0 then 1 else 0)
