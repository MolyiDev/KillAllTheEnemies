-- A button's word after the hand leaves (Hand.Spring, the Take rise) and after a pick's punch (Hand.Kick), drawn as the
-- engine draws text: floor(TextSize x scale), at page scale 1 (1080 fullscreen). Prints how often the drawn size turns
-- back on itself and when it last changes. Mount RS/UI at src/Global/Client/UI (or an older copy of it).
return function(Context)
	local RS = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local vide = require(RS.Packages.vide)
	local Hand = require(RS.UI.Hand)
	local label = Context.Label or "?"

	local function watch(name: string, scaleOf: (() -> number) -> () -> number, settleFrames: number, go: () -> ())
		for _, textSize in { 17, 22, 54 } do
			local scale
			vide.root(function()
				scale = scaleOf(function()
					return 0
				end)
			end)
			for _ = 1, settleFrames do
				RunService.Heartbeat:Wait()
			end
			go()
			local t0 = os.clock()
			local last, lastDir, reversals, lastAt, writes, lastScale = nil, 0, 0, 0, 0, nil
			for _ = 1, 60 * 3 do
				RunService.Heartbeat:Wait()
				local s = scale()
				if s ~= lastScale then
					writes += 1
				end
				lastScale = s
				local drawn = math.floor(textSize * s)
				if last and drawn ~= last then
					local dir = if drawn > last then 1 else -1
					if lastDir ~= 0 and dir ~= lastDir then
						reversals += 1
					end
					lastDir = dir
					lastAt = os.clock() - t0
				end
				last = drawn
			end
			print(
				string.format(
					"%s %s text %d: %d reversals, last size change %.2f s, %d scale writes, rests at %s",
					label,
					name,
					textSize,
					reversals,
					lastAt,
					writes,
					tostring(scale())
				)
			)
		end
	end

	-- The hand on a Take button for a while, then gone: 1 + Lift x rise.
	local hovered
	watch(
		"leave",
		function()
			local rise
			vide.root(function()
				hovered = vide.source(true)
				rise = Hand.Spring(function()
					return if hovered() then 1 else 0
				end, 0.26, 0.6)
			end)
			return function()
				return 1 + 0.06 * rise()
			end
		end,
		90,
		function()
			hovered(false)
		end
	)

	-- A pick's punch: 1 + punch, struck at 0.2.
	local strikePunch
	watch(
		"punch",
		function()
			local punch
			vide.root(function()
				punch, strikePunch = Hand.Kick(0.3, 0.5)
			end)
			return function()
				return 1 + punch()
			end
		end,
		5,
		function()
			strikePunch(0.2)
		end
	)
	print("@done")
end
