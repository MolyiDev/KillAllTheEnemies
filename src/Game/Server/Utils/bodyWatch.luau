-- Whether each player's body is where a body can be. Its client owns its physics, so the server is only told: a body hung
-- in the air is out of the crowd's reach while its shots still land and are paid. One that stays out of reach is stood back
-- on the last floor it was on, neither shoots nor casts until it is on one (IsOut), and takes its run off the
-- leaderboards and the records (runCheats.SetAside), as a body running faster than anything makes it does.
--
-- An honest body off the map is put back by its own client within two seconds (UnstuckController), so every limit here
-- is well past that, past the longest ability in the air (Midnight Ride) and past a bad connection's jumps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local AbuseService = require(ServerScriptService.GlobalServer.Services.AbuseService)
local Form = require(ServerScriptService.GlobalServer.Services.AbilityService.Form)
local runCheats = require(ServerScriptService.GlobalServer.Utils.runCheats)
local mapRoom = require(ServerScriptService.Server.Utils.mapRoom)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)

local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- Feet this far over the floor under them (studs) are off it: a jump's height and a step more.
	LOW = 8,
	-- Over this they are higher than a ride goes (WitchCore.Ride.HEIGHT, 11): only a leap does, for under a second.
	HIGH = 14,
	-- What is set down on the map in the run is solid on the clients alone (mapRoom's floors): a body over one may be
	-- standing on it, up to this high.
	PIECE_HIGH = 24,
	-- How fast each counts toward LIMIT, a second: off the map or HIGH in the air is out in 4 s, LOW in 16 (a ride is
	-- over in 11), standing on something HIGH over all the crowd's floor in 40.
	FAR_RATE = 4,
	LOW_RATE = 1,
	PERCH_RATE = 0.4,
	LIMIT = 16,
	-- How far under the feet something to stand on is looked for, and the box at the feet that finds a ledge's edge.
	PROBE = 60,
	FEET = Vector3.new(3, 2, 3),
	-- Feet this near a floor of the crowd's, over or under it, stand on it.
	STEP = 2,
	-- Flat studs a second no body makes for long: the walk is held to 31, a Bull Rush runs at 40, a leap at 45. Measured
	-- over WINDOW seconds, so packets that come in a lump are one window's; FAST_LIMIT seconds of it more than without.
	FAST = 60,
	WINDOW = 1,
	FAST_LIMIT = 6,
})

type TWatch = {
	-- Seconds out of reach, at their rates (LIMIT).
	Out: number,
	-- The last floor stood on: the root's CFrame there.
	Floor: CFrame?,
	-- The window being measured: where it began, the seconds in it, and the seconds of too fast so far.
	From: Vector3?,
	Measured: number,
	Fast: number,
}

local bodyWatch = {}

local watches: { [Player]: TWatch } = {}
local solidRay: RaycastParams? = nil
local solidBox: OverlapParams? = nil

local function paramsOf(): (RaycastParams, OverlapParams)
	if solidRay and solidBox then return solidRay, solidBox end
	local bodies = Workspace:FindFirstChild("Characters")
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { bodies }
	ray.RespectCanCollide = true
	local box = OverlapParams.new()
	box.FilterType = Enum.RaycastFilterType.Exclude
	box.FilterDescendantsInstances = { bodies }
	box.RespectCanCollide = true
	box.MaxParts = 1
	solidRay, solidBox = ray, box
	return ray, box
end

-- How fast the body counts as out of reach where it is (0: it is not), and whether it stands on the crowd's floor.
local function rateAt(nav: ArenaCore.TNavGrid, root: BasePart, feet: vector): (number, boolean)
	local cx, cz = ArenaCore.CellOf(nav, feet.x, feet.z)
	if cx < 0 or cx >= nav.Width or cz < 0 or cz >= nav.Depth then return Tune.FAR_RATE, false end

	local node = ArenaCore.NodeAt(nav, feet.x, feet.y, feet.z, Tune.STEP)
	local over = if node == ArenaCore.NO_NODE then math.huge else feet.y - ArenaCore.NodeHeight(nav, node)
	if over <= Tune.LOW then return 0, over <= Tune.STEP end
	if node == ArenaCore.NO_NODE and ArenaCore.IsUnderFloors(nav, cx, cz, feet.y) then return Tune.FAR_RATE, false end

	-- Nothing of the crowd's floor near under it: something else may hold it up (a prop, a wall's top, a ledge's edge).
	local ray, box = paramsOf()
	local top = root.Position
	local under = Workspace:Raycast(top, Vector3.yAxis * -(top.Y - feet.y + Tune.PROBE), ray)
	local air = if under then feet.y - under.Position.Y else math.huge
	local at = CFrame.new(feet.x, feet.y, feet.z)
	if air <= Tune.LOW or #Workspace:GetPartBoundsInBox(at, Tune.FEET, box) > 0 then
		return if over > Tune.HIGH and node ~= ArenaCore.NO_NODE then Tune.PERCH_RATE else 0, false
	end

	air = math.min(air, over)
	if air <= Tune.PIECE_HIGH and mapRoom.IsHeldBy("", feet, Tune.FEET.X) then return 0, false end
	-- With nothing under it at all (a ride over a pit), how high it is cannot be told.
	return if air > Tune.HIGH and air < math.huge then Tune.FAR_RATE else Tune.LOW_RATE, false
end

-- The run stops counting for `player`, once: said in the server's log, the only place a body wrongly caught shows.
local function setAside(player: Player, root: BasePart, why: string)
	if not runCheats.SetAside(player) then return end
	warn(`[bodyWatch] {player.Name}'s run no longer counts: {why} at {root.Position}`)
end

local function measure(player: Player, watch: TWatch, root: BasePart, seconds: number)
	local at = root.Position * FLAT
	local from = watch.From
	if not from then
		watch.From = at
		watch.Measured = 0
		return
	end
	watch.Measured += seconds
	if watch.Measured < Tune.WINDOW then return end

	local speed = (at - from).Magnitude / watch.Measured
	watch.Fast = if speed > Tune.FAST then watch.Fast + watch.Measured else math.max(watch.Fast - watch.Measured, 0)
	watch.From = at
	watch.Measured = 0
	if watch.Fast < Tune.FAST_LIMIT then return end
	watch.Fast = 0
	setAside(player, root, `ran at {math.floor(speed)} studs a second`)
end

-- `player`'s standing, free body, `seconds` (real) since it was last looked at. `home`: where it is stood back when it was
-- never seen on a floor.
function bodyWatch.Look(player: Player, root: BasePart, humanoid: Humanoid, seconds: number, home: CFrame?)
	local nav = ArenaCore.Nav
	-- A command or an admin's fun may send a body anywhere.
	local isExcused = runCheats.HasUsedCommand(player) or AbuseService.IsAny()
	if not nav or isExcused or not SwitchesCore.IsSystemOn(ESystems.BodyWatch) then
		bodyWatch.Forget(player)
		return
	end

	-- A Dragon Form's flight is higher than any ride's, and its ability's own to time and to end.
	if Form.IsAloft(player) then
		bodyWatch.Rest(player)
		return
	end

	local watch = watches[player]
	if not watch then
		watch = { Out = 0, Floor = nil, From = nil, Measured = 0, Fast = 0 }
		watches[player] = watch
	end

	if isRealPoint(root.Position) then
		local rate, isOnFloor = rateAt(nav, root, getCharacterFeet(root, humanoid, 0))
		watch.Out = if rate > 0 then watch.Out + rate * seconds else 0
		if isOnFloor then watch.Floor = root.CFrame end
		measure(player, watch, root, seconds)
	else
		watch.Out = Tune.LIMIT
	end
	if watch.Out < Tune.LIMIT then return end

	setAside(player, root, "out of the crowd's reach")
	local floor = watch.Floor or home
	if not floor then return end
	root.CFrame = floor
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	-- Its way back is not a run.
	watch.From = nil
end

-- `player`'s body is held, down or in a scene: where it is now is the server's doing.
function bodyWatch.Rest(player: Player)
	local watch = watches[player]
	if not watch then return end
	watch.Out = 0
	watch.From = nil
end

-- Whether `player`'s body is out of the crowd's reach for too long, and so may not fight.
function bodyWatch.IsOut(player: Player): boolean
	local watch = watches[player]
	return watch ~= nil and watch.Out >= Tune.LIMIT
end

function bodyWatch.Forget(player: Player)
	watches[player] = nil
end

return bodyWatch
