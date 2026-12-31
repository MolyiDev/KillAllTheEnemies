-- How far a held trigger's swings move the legs between two frames, for each melee weapon swung by keys (meleeKinds): a leg
-- that goes over 8 degrees, or a body that steps or sinks over 0.15 studs, in one frame is seen to snap (the Katana's went
-- 28 degrees and 0.44 studs as each cut began, 2026-12-31). Run after changing a swing's Stride, Drop, Lunge or Twist:
--     lune run tools/lune/meleelegs.luau "$PWD" [weapon: its every frame]
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local U = "StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/"
local LEG_SWING = 0.45
local MOST = { Stride = math.rad(8), Turn = math.rad(12), Drop = 0.15, Lunge = 0.15 }
local failed = 0
for _, name in { "KnightSword", "Mace", "Katana", "Scythe", "FryingPan" } do
	local ok, spec = pcall(function()
		return H.require(U .. "meleeKinds/" .. name)
	end)
	if not ok then
		print(name, "load failed", spec)
		continue
	end
	local motion = spec.Motion or H.require(U .. "meleeMotion")
	local order = spec.Order or {}
	if #order == 0 then
		for kind in spec.Swings do
			order[#order + 1] = kind
		end
	end
	local state = motion.New(spec)
	local dt, every = 1 / 60, spec.Seconds
	local last, worst = nil, { Stride = 0, Drop = 0, Lunge = 0, Turn = 0, Leg = 0, Chest = 0 }
	local at = {}
	local nextAt, count, clock = 0.5, 0, 0
	for frame = 1, 60 * 6 do
		clock += dt
		if clock >= nextAt then
			count += 1
			motion.Swing(state, order[(count - 1) % #order + 1], every)
			nextAt += every
		end
		motion.Step(state, dt, false)
		local n = state.Now
		local turn = (n.Twist - (n.Stance or 0)) * LEG_SWING + (n.Spin or 0)
		local now = { Stride = n.Stride, Drop = n.Drop, Lunge = n.Lunge, Turn = turn, Leg = n.Stride, Chest = n.Chest }
		if process.args[2] == name then
			print(
				string.format(
					"%.3f %s stride %.3f drop %.3f lunge %.3f turn %.3f",
					clock,
					tostring(state.Kind),
					n.Stride,
					n.Drop,
					n.Lunge,
					turn
				)
			)
		end
		if n.Stride ~= n.Stride or turn ~= turn then
			failed += 1
			print(`FAILED: {name}: no number at {clock}`)
			break
		end
		if last then
			for k, v in now do
				local d = math.abs(v - last[k])
				if d > worst[k] then
					worst[k] = d
					at[k] = string.format("%s@%.3f", tostring(state.Kind), clock - (nextAt - every))
				end
			end
		end
		last = now
	end
	print(
		string.format(
			"%-12s a frame at most: stride %.1f deg (%s), feet's turn %.1f deg (%s), drop %.3f st (%s), lunge %.3f st (%s), chest %.1f deg",
			name,
			math.deg(worst.Stride),
			at.Stride or "-",
			math.deg(worst.Turn),
			at.Turn or "-",
			worst.Drop,
			at.Drop or "-",
			worst.Lunge,
			at.Lunge or "-",
			math.deg(worst.Chest)
		)
	)
	for channel, most in MOST do
		if worst[channel] <= most then continue end
		failed += 1
		print(`FAILED: {name}: {channel} jumps at {at[channel]}`)
	end
end
print(`{failed} failed`)
if failed > 0 then process.exit(1) end
