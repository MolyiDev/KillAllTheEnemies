-- Bravo's faces in the game against their drawing: every case face.py's parity.py writes is drawn by
-- bravoFace/Draw and compared pixel for pixel. `python3 Assets/models/Bravo/faces/parity.py` first.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])

local Draw = H.require("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/bravoFace/Draw")
local cases = serde.decode("json", fs.readFile(process.args[1] .. "/Assets/models/Bravo/faces/work/parity.json"))

local grid = table.create(Draw.N * Draw.N, 0)
local portrait = table.create(Draw.W * Draw.H, 0)
local bad = 0
for _, case in cases do
	Draw.Face(case.Index, case, grid)
	Draw.Portrait(grid, case, portrait, 0)
	for name, pair in { Face = { grid, case.Face }, Portrait = { portrait, case.Portrait } } do
		local mine, theirs = pair[1], pair[2]
		for i, want in theirs do
			if mine[i] ~= want then
				bad += 1
				if bad <= 8 then
					print(
						`{name} differs: trooper {case.Index} {case.Mood} gaze {case.Gaze} blink {case.Blink} open {case.Open} lift {case.Lift} at {(i - 1) % 32},{(i - 1) // 32}: {mine[i]} want {want}`
					)
				end
				break
			end
		end
	end
end
print(`{#cases} cases, {bad} differ`)
if bad > 0 then process.exit(1) end
