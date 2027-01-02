--[[
	EnemyMovementService.Fling on the real crowd (creatures_stage.luau): a body flung by a Bounce Pad keeps its arc, comes
	down on its spot on its beat, strikes nobody meanwhile, is told of once, walks on after, and leaves nothing behind when
	it dies in the air. Run from the repo root:
		lune run tools/lune/fling.luau "$PWD"
]]
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local stage = require("./creatures_stage")(H, {})
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local BouncePadCore = H.require("ReplicatedStorage/GlobalShared/Core/BouncePadCore")
local check, get = stage.Check, stage.Get
local v = vector.create

local function named(name: string)
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == name then return enemy.Id end
	end
	error(name)
end
local MUMMY = named("Mummy")

stage.Clean()
local player = stage.Player(v(0, 0, 0))
local bodies = {}
for index = 0, 11 do
	bodies[index + 1] = stage.Spawn(MUMMY, v(-9 + (index % 4) * 6, 0, 55 + (index // 4) * 5))
end
-- (They climb out of the floor first.)
stage.Run(4)
local seconds = 1.4
local height = BouncePadCore.Height(seconds)
local one = bodies[1]
local from = get(one, "Position")
local to = from + v(9, 0, 12)
local told, at = 0, 0
local started = stage.Clock
check(
	stage.Movement.Fling(one, to, height, seconds, function()
		told += 1
		at = stage.Clock
	end),
	"a Mummy flies"
)
check(not stage.Movement.Fling(one, to, height, seconds, function() end), "not twice at once")
local top, off = 0, 0
local blowsBefore = #stage.Struck
stage.Run(seconds - 0.02, function(clock: number)
	local position = get(one, "Position")
	if not position then return end
	local share = math.clamp((clock - started) / seconds, 0, 1)
	top = math.max(top, position.y)
	-- (The server's body steps ten times a second, so at its fastest it is some six studs behind the arc until its first.)
	local lead = math.clamp((clock + 0.1 - started) / seconds, 0, 1)
	local y = position.y
	local a, b = BouncePadCore.Lift(height, share), BouncePadCore.Lift(height, lead)
	off = math.max(
		off,
		if y < math.min(a, b) then math.min(a, b) - y elseif y > math.max(a, b) then y - math.max(a, b) else 0
	)
end)
check(told == 0, "not told before it is down")
stage.Run(0.1)
local landed = get(one, "Position")
check(told == 1, `told once ({told})`)
check(math.abs(at - started - seconds) < 0.03, `on its beat ({at - started - seconds} s off)`)
check(
	vector.magnitude((landed - to) * v(1, 0, 1)) < 1.5,
	`on its spot ({vector.magnitude((landed - to) * v(1, 0, 1))} studs off)`
)
check(top > height * 0.9 and off < 6.5, `up its arc: {top} of {height}, {off} off it`)
print(
	`  a flight of {seconds} s: {math.floor(top * 10) / 10} studs up, {math.floor(off * 100) / 100} off its arc at most`
)
stage.Run(3)
check(get(one, "Position").y < 0.1, "stands on the floor after")
check(vector.magnitude(get(one, "Position") - landed) > 4, "and walks on")

-- Killed in the air.
local two = bodies[2]
stage.Movement.Fling(two, get(two, "Position") + v(0, 0, 8), height, seconds, function()
	told += 1
end)
stage.Run(0.5)
stage.Enemies.Kill(player.Entity, two, 1e6)
stage.Run(2)
check(told == 1, "killed in the air, it never lands")

-- One with the player in its arms: thrown off its blow, it strikes nobody till it is up again.
stage.Clean()
player = stage.Player(v(0, 0, 0))
local near = stage.Spawn(MUMMY, v(0, 0, 4))
stage.Run(4)
blowsBefore = #stage.Struck
check(stage.Movement.Fling(near, get(near, "Position"), height, seconds, function() end), "flies out of its swing")
stage.Run(seconds + 0.3)
check(#stage.Struck == blowsBefore, "strikes nobody in the air")
stage.Run(4)
check(#stage.Struck > blowsBefore, "and strikes again once it is up")

-- Flung again on the frame it lands, as the pad does.
local bounces = 0
local function again()
	bounces += 1
	if bounces < 3 then
		check(stage.Movement.Fling(near, get(near, "Position"), height, 1, again), "goes up again as it lands")
	end
end
stage.Movement.Fling(near, get(near, "Position"), height, 1, again)
stage.Run(3.4)
check(bounces == 3, `three bounces ({bounces})`)
check(stage.Movement.RunLength(v(70, 0, 0), v(1, 0, 0), 40) < 12, "no way off the map")

print(`{stage.Checked - stage.Failed} of {stage.Checked} ok`)
if stage.Failed > 0 then process.exit(1) end
