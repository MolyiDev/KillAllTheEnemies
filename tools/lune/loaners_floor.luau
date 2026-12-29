-- Where a loaner comes down (LoanerService's spotFor), asked for from all over a real map for players looking every way: on
-- the map's walked floor, off every wall, near and in front of them. The nav grid is the map's own; a wall is a collidable
-- box of the map standing in the capsule's room. Run after changing where they land, or a map:
--   lune run tools/lune/loaners_floor.luau "$PWD" <map.rbxm, tools/maps/pull.py> [players]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local floorsOf = require("../maps/floors")
local Vector3 = roblox.Vector3
local MANY = tonumber(process.args[3]) or 300
local SERVICES, UTILS = "ServerScriptService/Server/Services/", "ServerScriptService/Server/Utils/"

local map = floorsOf.Read(process.args[2])
local floors = floorsOf.Of(H, map)
local ArenaCore, nav = floors.ArenaCore, floors.Nav
ArenaCore.Nav = nav
local spawnAt = map:FindFirstChildWhichIsA("SpawnLocation", true).CFrame.Position

-- The walked floor, as one player's field that reaches it all.
local INF = 4294967295
local dist = buffer.create(nav.NodeCount * 4)
buffer.fill(dist, 0, 255)
local walked = {}
for node in floors.WalkedFrom(spawnAt.X, spawnAt.Z) do
	buffer.writeu32(dist, node * 4, 1)
	table.insert(walked, node)
end
table.sort(walked)

-- Every box that stands on the map, by the columns its bounds cross.
type TBox = { At: any, Axes: { any }, Half: { number }, Low: any, High: any }
local BIN = 8
local bins: { [number]: { TBox } } = {}
for _, part in map:GetDescendants() do
	if not part:IsA("BasePart") or not part.CanCollide then continue end
	local frame, half = part.CFrame, part.Size / 2
	local axes = { frame.RightVector, frame.UpVector, frame.LookVector }
	local bounds = Vector3.zero
	for index, axis in axes do
		local reach = if index == 1 then half.X elseif index == 2 then half.Y else half.Z
		bounds += Vector3.new(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)) * reach
	end
	local at = frame.Position
	local box = { At = at, Axes = axes, Half = { half.X, half.Y, half.Z }, Low = at - bounds, High = at + bounds }
	for x = box.Low.X // BIN, box.High.X // BIN do
		for z = box.Low.Z // BIN, box.High.Z // BIN do
			local key = x * 4096 + z
			bins[key] = bins[key] or {}
			table.insert(bins[key], box)
		end
	end
end

-- The boxes whose bounds cross those from `low` to `high`.
local function boxesIn(low, high): { TBox }
	local list, isIn = {}, {}
	for x = low.X // BIN, high.X // BIN do
		for z = low.Z // BIN, high.Z // BIN do
			for _, box in bins[x * 4096 + z] or {} do
				if isIn[box] or box.High.Y < low.Y or box.Low.Y > high.Y then continue end
				if box.High.X < low.X or box.Low.X > high.X or box.High.Z < low.Z or box.Low.Z > high.Z then
					continue
				end
				isIn[box] = true
				table.insert(list, box)
			end
		end
	end
	return list
end

local function isInside(boxes: { TBox }, x: number, y: number, z: number): boolean
	for _, box in boxes do
		local at = box.At
		local dx, dy, dz = x - at.X, y - at.Y, z - at.Z
		local isOut = false
		for index, axis in box.Axes do
			if math.abs(dx * axis.X + dy * axis.Y + dz * axis.Z) >= box.Half[index] then
				isOut = true
				break
			end
		end
		if not isOut then return true end
	end
	return false
end

-- Whether the box of `size` on the floor at `feet` is clear, looked at every half a stud.
local function isClear(feet, size, lift: number): boolean
	local low = Vector3.new(feet.x - size.X / 2, feet.y + lift, feet.z - size.Z / 2)
	local boxes = boxesIn(low, low + size)
	if #boxes == 0 then return true end
	for x = 0, size.X, 0.5 do
		for z = 0, size.Z, 0.5 do
			for y = 0, size.Y, 0.5 do
				if isInside(boxes, low.X + x, low.Y + y, low.Z + z) then return false end
			end
		end
	end
	return true
end

local function quiet(fields: any?): any
	return setmetatable(fields or {}, {
		__index = function(_, key)
			if string.match(key, "^On%u") then return { Connect = function() end } end
			return function() end
		end,
	})
end
local everybody: { any } = {}
H.StubService("Players", {
	GetPlayers = function()
		return everybody
	end,
})
for _, path in
	{
		"ServerScriptService/GlobalServer/Services/DatabaseService",
		"ServerScriptService/GlobalServer/Services/VisitsService",
		SERVICES .. "CutsceneService",
		SERVICES .. "EnemyMovementService",
		SERVICES .. "EventsService",
		SERVICES .. "RoundService",
		SERVICES .. "StoryScenesService",
		SERVICES .. "WeaponService",
		UTILS .. "passives",
	}
do
	H.Stub(path, quiet())
end
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", { Server = { Loaners = {} } })
H.Stub(
	SERVICES .. "CharacterService",
	quiet({
		IsStanding = function()
			return true
		end,
	})
)
H.Stub(SERVICES .. "AOIService", {
	GetCameraLook = function(player)
		return player.Look
	end,
})
local blocked = nav.Blocked or buffer.create(nav.NodeCount)
H.Stub(
	SERVICES .. "NavService",
	{ CharacterFields = { { IsReady = true, Dist = dist } }, INF = INF, Blocked = blocked }
)
H.Stub(
	UTILS .. "mapRoom",
	quiet({
		IsFree = function()
			return true
		end,
		IsClear = isClear,
	})
)
-- Whether anything of the map stands between two points.
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function(from, offset)
	local to = from + offset
	local low = Vector3.new(math.min(from.X, to.X), math.min(from.Y, to.Y), math.min(from.Z, to.Z))
	local high = Vector3.new(math.max(from.X, to.X), math.max(from.Y, to.Y), math.max(from.Z, to.Z))
	local boxes = boxesIn(low, high)
	local steps = math.ceil(offset.Magnitude * 4)
	for index = 1, steps do
		local at = from + offset * (index / steps)
		if isInside(boxes, at.X, at.Y, at.Z) then return {} end
	end
	return nil
end)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function() end)
H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", { Observe = function() end })
H.Rewrite[SERVICES .. "LoanerService"] = function(source: string): string
	return (string.gsub(source, "return Ignis%.Register%(LoanerService%)", "LoanerService.SpotFor = spotFor\n%0"))
end
local LoanerService = H.require(SERVICES .. "LoanerService")

local random = H.Random.new(7)
local ahead, near, own, walls, offFloor, furthest = 0, 0, 0, 0, 0, 0
for _ = 1, MANY do
	local node = walked[random:NextInteger(1, #walked)]
	local x, z = ArenaCore.NodeXZ(nav, node)
	local feet = Vector3.new(x, ArenaCore.NodeHeight(nav, node), z)
	local angle = random:NextNumber(0, 2 * math.pi)
	local look = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local root = { Position = feet + Vector3.yAxis * 3, CFrame = { LookVector = look } }
	local at = LoanerService.SpotFor({ Look = look }, root)

	local way = (at - feet) * Vector3.new(1, 0, 1)
	furthest = math.max(furthest, way.Magnitude)
	if way.Magnitude < 1 then
		own += 1
		continue
	end
	if way.Magnitude >= 5.5 and way.Magnitude <= 10.5 then
		near += 1
	end
	if way.Unit:Dot(look) > 0.4 then
		ahead += 1
	end
	if not isClear(vector.create(at.X, at.Y, at.Z), Vector3.new(4, 6, 4), 1.2) then
		walls += 1
	end
	local landed = ArenaCore.NodeAt(nav, at.X, at.Y + 1, at.Z, 0)
	if landed == ArenaCore.NO_NODE or buffer.readu32(dist, landed * 4) == INF then
		offFloor += 1
	end
end
local function share(count: number): string
	return string.format("%.1f%%", 100 * count / MANY)
end
print(
	`{map.Name}, {MANY} players: {share(ahead)} ahead of them, {share(near)} 6 to 10 studs off, {share(own)} at their own feet, `
		.. `{share(walls)} by a wall for want of room, {offFloor} off the floor, the furthest {string.format(
			"%.1f",
			furthest
		)} studs`
)
if offFloor > 0 or (own + walls) / MANY > 0.05 or furthest > 14 then
	print("FAILED")
	process.exit(1)
end
