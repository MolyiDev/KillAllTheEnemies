-- What a cheating client sends, against the real modules: aims past any map (isRealPoint, the grid's queries, the Skull
-- Staff's spell), more events than a client may (the budget blink/postprocess.py writes into both networks), and a body
-- flown or run where none can be (bodyWatch), with what honest bodies do let through.
--   lune run tools/lune/cheats.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local roblox = require("@lune/roblox")
local V3 = roblox.Vector3

local failed, checked = 0, 0
local function check(isTrue: any, what: string)
	checked += 1
	if isTrue then return end
	failed += 1
	print("  FAIL " .. what)
end

-- Aims.
local isRealPoint = H.require("ReplicatedStorage/GlobalShared/Utils/isRealPoint")
local huge, nan = math.huge, 0 / 0
for _, value in { huge, -huge, nan, 1e18, -1e18, 1e6 } do
	check(not isRealPoint(V3.new(value, 0, 0)), `x = {value} is taken`)
	check(not isRealPoint(V3.new(0, value, 0)), `y = {value} is taken`)
	check(not isRealPoint(V3.new(0, 0, value)), `z = {value} is taken`)
end
check(isRealPoint(V3.new(1500, 1500, -1500)), "an aim at the sky is refused")
for _, file in
	{
		"src/Game/Server/Services/WeaponService/init.luau",
		"src/Game/Server/Services/EventsService/Kinds/Siege.luau",
		"src/Global/Server/Services/AbilityService/init.luau",
		"src/Lobby/Server/Services/RangeService.luau",
	}
do
	local source = fs.readFile(`{process.args[1]}/{file}`)
	check(string.find(source, "if not isRealPoint%(aim"), `{file} takes any aim`)
end

-- The grid, past where adding 1 to a cell changes it: each query answers, and still finds what is near. One that does
-- not hangs here.
local SpatialHash = H.require("ReplicatedStorage/GlobalShared/Utils/SpatialHash")
local grid = SpatialHash.new(5)
grid:AddPoint(1, vector.create(3, 0, 3))
for _, at in { 0, 1e6, 1e15, 1e17, 1e18, 1e300, huge } do
	local found = 0
	local function count()
		found += 1
	end
	grid:QueryRadius(at, 0, 8, count)
	grid:QueryRadiusAsPoints(at, 0, 8, count)
	grid:QueryAABB(at - 8, -8, at + 8, 8, count)
	grid:QueryAABBAsPoints(at - 8, -8, at + 8, 8, count)
	check(found == if at == 0 then 4 else 0, `queries at {at} found {found}`)
end

-- The networks' budgets.
local BLOCK = "(local Budgets = .-\n\treturn true\nend\n)"
for _, name in { "Network", "NetworkMeta" } do
	local source = fs.readFile(`{process.args[1]}/src/Global/Server/{name}.luau`)
	local block = string.match(source, BLOCK)
	check(block, `{name} has no budget: run blink/generate.sh`)
	if not block then continue end
	local _, loops = string.gsub(source, "while %(RecieveCursor < Size%) do\n%s*if not Spend", "")
	check(loops == 2, `{name} asks for the budget in {loops} of its 2 remotes`)
	local _, queues = string.gsub(source, "table%.insert%(Queue%.", "")
	local _, held = string.gsub(source, "if #Queue%.%w+%[%d+%] < %d+ then table%.insert%(Queue%.", "")
	check(queues > 0 and queues == held, `{name}: {queues - held} queues grow without end`)

	local clock = 0
	local gone
	local env = setmetatable({
		os = {
			clock = function()
				return clock
			end,
		},
		warn = function() end,
		Players = { PlayerRemoving = {
			Connect = function(_, fn)
				gone = fn
			end,
		} },
	}, { __index = _G })
	local spend = luau.load(luau.compile(block .. "return Spend"), { environment = env })()
	local cheat, honest = { UserId = 1, Name = "Cheat" }, { UserId = 2, Name = "Honest" }
	local passed, refused = 0, 0
	-- 10 s: 4,096 events a frame from one, 40 a second from the other.
	for frame = 1, 600 do
		clock = frame / 60
		for _ = 1, 4096 do
			if spend("Reliable", cheat) then
				passed += 1
			end
		end
		if frame % 3 == 0 then
			for _ = 1, 2 do
				if not spend("Reliable", honest) then
					refused += 1
				end
			end
		end
	end
	check(passed <= 240 + 1200 + 1, `{name}: {passed} of a flood's events in 10 s`)
	check(refused == 0, `{name}: {refused} of an honest client's events refused`)
	check(spend("Unreliable", cheat), `{name}: one remote's flood starves the other`)
	gone(cheat)
	check(spend("Reliable", cheat), `{name}: a budget outlives its player`)
end

-- Bodies: flat ground 160 studs across with a deck 20 up that no monster's floor is on, an 8-stud hole, and a piece
-- set down in the run.
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local W, CELL = 80, 2
local floors = table.create(W * W)
for index = 1, W * W do
	floors[index] = { 0 }
end
for z = 60, 63 do
	for x = 60, 63 do
		floors[z * W + x + 1] = {}
	end
end
local ORIGIN = -(W - 1) * CELL / 2
ArenaCore.Nav = ArenaCore.Build(W, W, CELL, ORIGIN, ORIGIN, floors)
local HOLE = V3.new(ORIGIN + 61.5 * CELL, 0, ORIGIN + 61.5 * CELL)
local DECK, PIECE = V3.new(-40, 20, -40), V3.new(40, 0, -40)
local function floorAt(at: any): number?
	local onDeck = math.abs(at.X - DECK.X) < 6 and math.abs(at.Z - DECK.Z) < 6
	if onDeck and at.Y >= DECK.Y then return DECK.Y end
	return if math.abs(at.X - HOLE.X) < 4 and math.abs(at.Z - HOLE.Z) < 4 then nil else 0
end
H.StubService("Workspace", {
	FindFirstChild = function()
		return nil
	end,
	Raycast = function(_, origin, way)
		local y = floorAt(origin)
		return if y and origin.Y + way.Y <= y then { Position = V3.new(origin.X, y, origin.Z) } else nil
	end,
	GetPartBoundsInBox = function(_, box)
		local at = box.Position
		local onEdge = math.abs(at.X - DECK.X) < 7.5 and math.abs(at.Z - DECK.Z) < 7.5
		return if onEdge and math.abs(at.Y - DECK.Y) <= 1 then { true } else {}
	end,
})
local isCommanded, isAbuse, isSwitchedOn = false, false, true
local aside: { [any]: boolean } = {}
H.Stub("ServerScriptService/GlobalServer/Services/AbuseService", {
	IsAny = function()
		return isAbuse
	end,
})
H.Stub("ServerScriptService/GlobalServer/Utils/runCheats", {
	HasUsedCommand = function()
		return isCommanded
	end,
	SetAside = function(player)
		if aside[player] then return false end
		aside[player] = true
		return true
	end,
})
H.Stub("ServerScriptService/Server/Utils/mapRoom", {
	IsFree = function(feet: vector)
		return math.abs(feet.x - PIECE.X) > 8 or math.abs(feet.z - PIECE.Z) > 8
	end,
	IsHeldBy = function(_, feet: vector)
		return math.abs(feet.x - PIECE.X) <= 8 and math.abs(feet.z - PIECE.Z) <= 8
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Core/SwitchesCore", {
	IsSystemOn = function()
		return isSwitchedOn
	end,
})
local watchSource = fs.readFile(`{process.args[1]}/src/Game/Server/Utils/bodyWatch.luau`)
local watchFile = `{process.env.TMPDIR or "/tmp"}/body-watch-{math.random(1, 1e9)}.luau`
-- The harness has no RaycastParams or OverlapParams.
H.Replace("ServerScriptService/Server/Utils/bodyWatch", watchFile)
fs.writeFile(
	watchFile,
	`local RaycastParams, OverlapParams = \{ new = function() return \{} end }, \{ new = function() return \{} end }\n{watchSource}`
)
local bodyWatch = H.require("ServerScriptService/Server/Utils/bodyWatch")
fs.removeFile(watchFile)

local LOOK = 0.2
-- Plays `path` (seconds in to the feet's place) for `seconds`. Whether the body was set aside, when it was first kept from
-- fighting, and whether it was stood back. `isStubborn`: its client puts it back where the path says.
local function play(seconds: number, isStubborn: boolean, path: (t: number) -> any)
	local player = { Name = "Player" }
	local root: any = { Size = V3.new(2, 2, 1), AssemblyLinearVelocity = V3.zero, Position = V3.zero }
	local setAt: any = nil
	local body = setmetatable({}, {
		__index = function(_, key)
			if key == "CFrame" then return { Position = root.Position } end
			return root[key]
		end,
		__newindex = function(_, key, value)
			if key == "CFrame" then
				setAt = value.Position
				root.Position = value.Position
			else
				root[key] = value
			end
		end,
	})
	local outAt: number? = nil
	local shots = 0
	for index = 0, math.floor(seconds / LOOK) do
		local t = index * LOOK
		if isStubborn or not setAt then root.Position = path(t) + V3.new(0, 3, 0) end
		bodyWatch.Look(player, body, { HipHeight = 2 }, LOOK, { Position = V3.new(0, 3, 0) })
		if bodyWatch.IsOut(player) then
			outAt = outAt or t
		else
			shots += 1
		end
	end
	return aside[player] == true, outAt, setAt, shots
end
local function run(speed: number): (number) -> any
	-- Up and down the map, 60 studs a way.
	return function(t)
		local along = (t * speed) % 120
		return V3.new(if along > 60 then 90 - along else along - 30, 0, 0)
	end
end

local HONEST: { [string]: { any } } = {
	["stands five minutes"] = {
		300,
		function()
			return V3.zero
		end,
	},
	["walks as fast as it may (31)"] = { 120, run(31) },
	["Bull Rushes on end (40)"] = { 60, run(40) },
	["jumps on end"] = {
		120,
		function(t)
			return V3.new(0, 7 * math.abs(math.sin(t * 4)), 0)
		end,
	},
	["rides eleven seconds, 11 up"] = {
		14,
		function(t)
			return V3.new(t * 3, if t < 11.2 then 11 else 0, 0)
		end,
	},
	["rides over a hole"] = {
		14,
		function(t)
			return HOLE + V3.new(t - 6, if t < 11.2 then 11 else 0, 0)
		end,
	},
	["leaps 17 up for a second"] = {
		5,
		function(t)
			return V3.new(0, if t > 1 and t < 2 then 17 else 0, 0)
		end,
	},
	["stands on a set piece 18 up"] = {
		120,
		function()
			return PIECE + V3.new(0, 18, 0)
		end,
	},
	["is on a deck half a minute"] = {
		32,
		function(t)
			return DECK + V3.new(0, if t < 30 then 0 else -20, 0)
		end,
	},
	["stands on a deck's edge ten seconds"] = {
		10,
		function()
			return DECK + V3.new(6.8, 0, 0)
		end,
	},
	["lags: frozen two seconds, then there"] = {
		60,
		function(t)
			return run(31)(t // 2 * 2)
		end,
	},
}
for name, case in HONEST do
	local isAside, outAt, setAt = play(case[1], false, case[2])
	check(not isAside and not outAt and not setAt, `an honest body that {name} was caught ({outAt})`)
end

local CHEATS: { [string]: { any } } = {
	["hangs 100 up"] = {
		60,
		5,
		function(t)
			return V3.new(0, if t < 1 then 0 else 100, 0)
		end,
	},
	["hangs 12 up"] = {
		60,
		18,
		function(t)
			return V3.new(0, if t < 1 then 0 else 12, 0)
		end,
	},
	["is off the map"] = {
		60,
		6,
		function(t)
			return V3.new(if t < 1 then 0 else 500, 0, 0)
		end,
	},
	["is under the map"] = {
		60,
		6,
		function(t)
			return V3.new(0, if t < 1 then 0 else -10, 0)
		end,
	},
	["lives on the deck"] = {
		120,
		42,
		function(t)
			return if t < 1 then V3.zero else DECK
		end,
	},
	["is at no number"] = {
		10,
		2,
		function(t)
			return if t < 1 then V3.zero else V3.new(nan, 0, 0)
		end,
	},
	["is at infinity"] = {
		10,
		2,
		function(t)
			return if t < 1 then V3.zero else V3.new(huge, 0, 0)
		end,
	},
}
for name, case in CHEATS do
	local isAside, outAt, setAt = play(case[1], true, case[3])
	check(isAside, `a body that {name} still counts`)
	check(outAt and outAt <= case[2], `a body that {name} fights on (out at {outAt})`)
	check(setAt and setAt.Y < 4 and math.abs(setAt.X) < 1, `a body that {name} is not stood back`)
	local _, _, _, shots = play(case[1], true, case[3])
	check(shots * LOOK <= case[2] + 1, `a body that {name} fights {shots * LOOK} s once caught`)
	-- One whose client lets it be stood back fights again from there.
	local wasAside, _, _, honestShots = play(case[1], false, case[3])
	check(wasAside and honestShots * LOOK > case[1] - 2, `a body stood back ({name}) may not fight again`)
end
-- Up before it was ever seen on a floor.
local _, _, homeAt = play(10, false, function()
	return V3.new(0, 100, 0)
end)
check(homeAt and homeAt.Y < 4, "a body never seen on a floor is not stood back")
for _, speed in { 70, 200 } do
	local isAside, outAt = play(60, true, function(t)
		return V3.new(-70 + (t * speed) % 140, 0, 0)
	end)
	-- Around the map's edge and back: a window that wraps reads slow, most do not.
	check(speed > 140 or isAside, `a body at {speed} studs a second still counts`)
	check(not outAt, "a fast body is kept from fighting")
end

isCommanded = true
check(not play(30, true, CHEATS["hangs 100 up"][3]), "a body a command sent up is caught")
isCommanded, isAbuse = false, true
check(not play(30, true, CHEATS["hangs 100 up"][3]), "a body an admin's fun sent up is caught")
isAbuse, isSwitchedOn = false, false
check(not play(30, true, CHEATS["hangs 100 up"][3]), "switched off, it still catches")

print(`{checked} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
