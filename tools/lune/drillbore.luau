-- The drills' way in and out under a rock roof (Client/Utils/drillBore, the real file): no step of it ever goes back up, its
-- speed never jumps, and how long it all takes, on roofs of 40 to 66 studs. Run after changing its curves or a spec:
--
--     lune run tools/lune/drillbore.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ROOT = process.args[1] or process.cwd
local function any(): any
	return setmetatable({}, {
		__index = function()
			return any()
		end,
		__call = function()
			return any()
		end,
	})
end
local function load(file: string, stub: any?): any
	return luau.load(fs.readFile(`{ROOT}/{file}`), {
		debugName = file,
		environment = setmetatable({
			game = any(),
			script = any(),
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			Random = any(),
			require = function()
				return stub or any()
			end,
		}, { __index = getfenv() }),
	})()
end
local drillBore = load("src/Game/Client/Utils/drillBore.luau")
local mega = load("src/Game/Shared/Utils/megaDrillTune.luau")
local gem = load("src/Game/Shared/Utils/drillTune.luau")

local failed = 0
for _, case in { { "mega", mega }, { "gem", gem } } do
	local name, tune = case[1], case[2]
	local spec = tune.Bore
	for roof = if name == "mega" then mega.ROOF_LEAST else 24, 66, 6 do
		local times = drillBore.Times(spec, roof)
		local last, lastSpeed, worst, fastest = nil, nil, 0, 0
		for tick = math.round(times.PointAt * 480), 0, -1 do
			local height = drillBore.HeightAt(spec, times, tick / 480)
			if last then
				local speed = (last - height) * 480
				if speed < -1e-3 then
					failed += 1
					print(`FAILED: {name} on {roof}: back up at {tick / 480}`)
					break
				end
				if lastSpeed then worst = math.max(worst, math.abs(speed - lastSpeed)) end
				lastSpeed, fastest = speed, math.max(fastest, speed)
			end
			last = height
		end
		print(
			string.format(
				"%s, roof %d: bit %.2f s before it is down, skid %.2f, free %.2f, bite %.2f; fastest %.0f, worst step of speed %.1f (at 480 fps)",
				name,
				roof,
				times.PointAt,
				times.SkidAt,
				times.FreeAt,
				times.BiteAt,
				fastest,
				worst
			)
		)
		if times.PointAt + spec.Warn > tune.BORE_FALL_SECONDS + 0.01 then
			failed += 1
			print(`FAILED: {name} on {roof}: warned {tune.BORE_FALL_SECONDS} s, takes {times.PointAt + spec.Warn}`)
		end
	end
	local before = -1
	local out = 0
	for tick = 0, 480 * 12 do
		local sunk, _, isOut = drillBore.SunkAt(spec, tick / 480, 18)
		if sunk < before - 1e-6 then
			failed += 1
			print(`FAILED: {name} leaving goes back up at {tick / 480}`)
			break
		end
		before = sunk
		if isOut then
			out = tick / 480
			break
		end
	end
	print(string.format("%s leaving: out of sight %.2f s in", name, out))
	if out + tune.LEAVE_HOLD > tune.BORE_SETTLE_SECONDS then
		failed += 1
		print(`FAILED: {name}: settled at {tune.BORE_SETTLE_SECONDS}, gone at {out + tune.LEAVE_HOLD}`)
	end
end
print(if failed == 0 then "drillbore: all right" else `drillbore: {failed} FAILED`)
if failed > 0 then process.exit(1) end
