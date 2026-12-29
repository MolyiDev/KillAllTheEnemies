-- Headless check of a boss's chests (ChestsService, StallService's floor and mapRoom, the real files, over a built map):
-- for squads of one to four, where each comes down once the rest opens, and what becomes of one never opened. Asks that
-- they wait for the rest and come down after its pods, one a player, on level floor clear of the map, of the stall, the
-- pods and each other, no further from the stall's opening than NEAR; that one still shut as the rest ends opens for its owner
-- before the run is paid; that a boss with no rest to come leaves them where it fell. Run after changing any of the three
-- or a map's stall:
--
--   [STAGE=1] lune run tools/lune/bosschests.luau "$PWD" <map.rbxm> [out.json]      (out.json: the floor and what stands, to draw)
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])
local floorsOf = require("../maps/floors")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local DT = 1 / 20
local map = floorsOf.Read(process.args[2])
-- STAGE=1 to 5: on the ground of that stage after wave 20 (DeepService/Ground), the lava on it.
local STAGE = tonumber(process.env.STAGE)
-- From the third stage on lava takes a quarter of the floor: what holds is one each, dry, clear and in a walk's reach, not the
-- row before the shop.
local IS_CUT = STAGE ~= nil and STAGE >= 3
local NEAR = if IS_CUT then 60 else 45
local isLavaNear: ((number, number, number) -> boolean)? = nil
if STAGE then
	H.StubService("Workspace", {
		FindFirstChild = function()
			return map
		end,
	})
	H.Env.Instance = roblox.Instance
	local DeepCore = H.require("ReplicatedStorage/Shared/Core/DeepCore")
	local Ground = H.require("ServerScriptService/Server/Services/DeepService/Ground")
	local Lava = H.require("ServerScriptService/Server/Services/DeepService/Lava")
	local raw, made = DeepCore.Raw(map.Name, STAGE)
	assert(raw and made == STAGE, `{map.Name} has no stage {STAGE}`)
	local field = DeepCore.Field(map.Name, STAGE)
	local ground = Ground.New()
	assert(Ground.Plan(ground, raw, field, true) == 0, "rows not on the map")
	Ground.Step(ground, math.huge)
	H.Env.Instance = nil
	isLavaNear = function(x: number, z: number, radius: number): boolean
		return Lava.IsNear(field, x, z, radius)
	end
end

-- A service nothing here asks anything of: whatever is read of it can be called.
local loose
loose = setmetatable({}, {
	__index = function()
		return loose
	end,
	__call = function()
		return loose
	end,
})
local function answers(given)
	return setmetatable(given, { __index = loose })
end
local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end

-- What of the map a player bumps into, for mapRoom's queries: by its box about it.
local solids = {}
for _, part in map:GetDescendants() do
	if not part:IsA("BasePart") or not part.CanCollide then continue end
	local frame, half = part.CFrame, part.Size / 2
	local reach = Vector3.zero
	for _, axis in { frame.RightVector * half.X, frame.UpVector * half.Y, frame.LookVector * half.Z } do
		reach += Vector3.new(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z))
	end
	table.insert(solids, { At = frame.Position, Reach = reach, Size = part.Size, CFrame = frame })
end
H.StubService("Workspace", {
	FindFirstChild = function()
		return {}
	end,
	GetPartBoundsInBox = function(_, box, size)
		local found = {}
		for _, solid in solids do
			local off, reach = solid.At - box.Position, solid.Reach + size / 2
			if math.abs(off.X) < reach.X and math.abs(off.Y) < reach.Y and math.abs(off.Z) < reach.Z then
				table.insert(found, solid)
			end
		end
		return found
	end,
	Raycast = function()
		return nil
	end,
})
H.Env.OverlapParams = {
	new = function()
		return {}
	end,
}
H.Env.RaycastParams = H.Env.OverlapParams

local players = {}
H.StubService("Players", {
	GetPlayers = function()
		return table.clone(players)
	end,
})
local placed, openedFor, gone = {}, {}, {}
-- How near the nearest body stood as a chest came down at `feet` (told below).
local nearest = function(_feet): number
	return math.huge
end
local paid = {}
H.Stub("ServerScriptService/GlobalServer/Network", {
	Server = {
		Chests = {
			ChestPlaced = {
				FireAll = function(id, grade, _, owner, feet, yaw, left)
					table.insert(placed, {
						Id = id,
						Grade = grade,
						Owner = owner,
						Feet = feet,
						Yaw = yaw,
						Left = left,
						Off = nearest(feet),
					})
				end,
				Fire = function() end,
			},
			ChestOpened = {
				FireAll = function(id, opener)
					openedFor[id] = opener
				end,
			},
			ChestGone = {
				FireAll = function(id)
					gone[id] = true
				end,
			},
			ChestWarded = { FireAll = function() end },
		},
	},
	Client = loose,
})
local round = answers({
	Round = 21,
	IsScripted = false,
	State = "Fighting",
	ERoundState = { Idle = "Idle", Resting = "Resting" },
	OnRoundStarted = signal(),
	IsOwed = false,
})
round.IsRestTime = function()
	return round.IsOwed or round.State == "Resting"
end
round.IsBossTime = function()
	return true
end
local enemies = answers({ OnEnemyDied = signal() })
enemies.BossDamage = function()
	local dealt = {}
	for index, player in players do
		dealt[player] = 100 / index
	end
	return dealt
end
enemies.BossHealing = function()
	return {}
end
local S = "ServerScriptService/Server/Services/"
local G = "ServerScriptService/GlobalServer/Services/"
H.Stub(S .. "RoundService", round)
H.Stub(S .. "EnemiesService", enemies)
H.Stub(S .. "EconomyService", {
	AddGold = function(player, amount)
		paid[player] = (paid[player] or 0) + amount
	end,
	AddGameplayGems = function(player, amount)
		paid[player] = (paid[player] or 0) + amount
		return amount
	end,
})
H.Stub(S .. "WeaponPadService", {
	IsReachClear = function()
		return true
	end,
})
for _, name in { "RelicsService", "AOIService", "CharacterService", "MutationService", "UpgradesService" } do
	H.Stub(S .. name, loose)
end
H.Stub(S .. "EventsService/Shockwave", loose)
for _, name in { "AnalyticsEventsService", "PurchasesService", "ShopService" } do
	H.Stub(G .. name, loose)
end
H.Stub(G .. "AbilityService", {
	GetClass = function()
		return { Abilities = {} }
	end,
})
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", loose)
H.Stub("ReplicatedStorage/GlobalShared/Core/SwitchesCore", {
	IsSystemOn = function()
		return true
	end,
	IsOn = function()
		return true
	end,
	IsProductOn = function()
		return false
	end,
	Observe = function() end,
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/domes", loose)

-- The map's own places, as arenaMap reads and holds them.
local stall, pods = {}, {}
for _, piece in map:FindFirstChild("Stall"):GetChildren() do
	stall[piece.Name] = piece.WorldPivotData
end
for _, spot in map:FindFirstChild("Places"):GetChildren() do
	if string.match(spot.Name, "^Pod") then pods[spot.Name] = spot.WorldPivotData end
end
H.Stub(
	"ServerScriptService/Server/Utils/arenaMap",
	answers({
		StallPieces = function()
			return stall
		end,
	})
)
local mapRoom = H.require("ServerScriptService/Server/Utils/mapRoom")
if isLavaNear then mapRoom.SetLava(isLavaNear) end
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local PodCore = H.require("ReplicatedStorage/Shared/Core/PodCore")
local NavService = H.require(S .. "NavService")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local nav = floorsOf.Of(H, map).Nav
ArenaCore.Nav = nav
local middle, furthest = Vector3.zero, 0
local kept = 0
for _, frame in pods do
	middle += frame.Position
	kept += 1
end
middle /= math.max(kept, 1)
for _, frame in pods do
	furthest = math.max(furthest, (frame.Position - middle).Magnitude)
end
mapRoom.Hold("PlacePods", vector.create(middle.X, middle.Y, middle.Z), furthest + 8, furthest + 16)

-- Every floor walked to from the stall is a player's.
local navRoute = H.require("StarterPlayer/StarterPlayerScripts/Client/Utils/navRoute")
local own = navRoute.New(stall.PotionTable.Position)
navRoute.Step(own, math.huge)
local reach = buffer.create(nav.NodeCount * 4)
buffer.copy(reach, 0, own.Dist, 0, nav.NodeCount * 4)
table.clear(NavService.CharacterFields)
table.insert(NavService.CharacterFields, { IsReady = true, Dist = reach })
-- INF is alike on both sides.
assert(NavService.INF == 0xFFFFFFFF)

local bodies = {}
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function(player)
	return bodies[player]
end)
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local StallService = H.require(S .. "StallService")
local ChestsService = H.require(S .. "ChestsService")

local failed = 0
local function check(isOk: boolean, what: string)
	if isOk then return end
	failed += 1
	print("  FAIL", what)
end
local function run(seconds: number)
	for _ = 1, math.ceil(seconds / DT) do
		local was = TimeCore.GameClock
		H.step(DT)
		if TimeCore.GameClock == was then
			TimeCore.GameClock += DT
		end
	end
end
local function flat(a, b): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

nearest = function(feet)
	local least = math.huge
	for _, player in players do
		if not World:has(bodies[player], Tags.Alive) then continue end
		local at = World:get(bodies[player], Components.HumanoidRootPart).Position
		least = math.min(least, flat(at, feet))
	end
	return least
end

local drawn = {}
local random = H.Random.new(3)
local open = {}
for node = 0, nav.NodeCount - 1 do
	if buffer.readu32(reach, node * 4) ~= 0xFFFFFFFF then table.insert(open, node) end
end
local function anywhere()
	local node = open[random:NextInteger(1, #open)]
	local x, z = ArenaCore.NodeXZ(nav, node)
	return Vector3.new(x, ArenaCore.NodeHeight(nav, node), z)
end
local function newSquad(size: number)
	for _, entity in bodies do
		World:delete(entity)
	end
	table.clear(bodies)
	table.clear(players)
	for index = 1, size do
		local player = { UserId = index, Parent = true, Name = `P{index}` }
		local entity = World:entity()
		World:set(entity, Components.HumanoidRootPart, { Position = anywhere() + Vector3.yAxis * 3 })
		World:add(entity, Tags.Character)
		World:add(entity, Tags.Alive)
		bodies[player] = entity
		players[index] = player
	end
	table.clear(placed)
	table.clear(openedFor)
	table.clear(paid)
end
local function clear()
	round.State = "Idle"
	run(0.1)
	round.State = "Fighting"
end

-- A squad's stand as one arc: the same walk from the opening, evenly apart, each facing it, come down one after another along it.
local function checkArc(front, what: string)
	if IS_CUT then return end
	for index, chest in placed do
		if #placed < 2 then break end
		check(math.abs(flat(chest.Feet, front) - flat(placed[1].Feet, front)) < 0.1, `{what}: the same walk each`)
		local toward = ((front - chest.Feet) * Vector3.new(1, 0, 1)).Unit
		check(
			toward:Dot(Vector3.new(-math.sin(chest.Yaw), 0, -math.cos(chest.Yaw))) > 0.99,
			`{what}: {index} faces the shop`
		)
		local after = placed[index + 1]
		if after then
			local gap = flat(after.Feet, chest.Feet)
			check(gap > 9.4 and gap < 9.6, `{what}: evenly apart, in order ({gap})`)
		end
	end
end

local BOSS = { IsBoss = true }
for size = 1, 4 do
	newSquad(size)
	local fell = anywhere()
	round.IsOwed = true
	enemies.OnEnemyDied:Fire(vector.create(fell.X, fell.Y, fell.Z), BOSS)
	run(20)
	check(#placed == 0, `{size}: none before the rest`)

	-- As RestService.open.
	round.IsOwed, round.State = false, "Resting"
	StallService.Open(false)
	local mine, podOf = {}, {}
	for index = 1, size do
		local frame = pods[`Pod{size}_{index}`]
		mine[index] = frame.Position
		podOf[players[index]] = frame.Position
		mapRoom.Hold(`RestPod{index}`, vector.create(frame.X, frame.Y, frame.Z), PodCore.RADIUS, PodCore.PROMPT_REACH)
	end
	local front = StallService.Front()
	ChestsService.OpenRest(front, podOf)
	run(PodCore.REST_FALL_SECONDS)
	check(#placed == 0, `{size}: none before the pods are down`)
	run(60)
	check(#placed == size, `{size}: one a player ({#placed})`)
	check(next(openedFor) == nil, `{size}: they wait through the rest`)
	local far = {}
	for index, chest in placed do
		local away = flat(chest.Feet, front)
		table.insert(far, string.format("%.0f", away))
		check(away <= NEAR, `{size}: near the opening ({away})`)
		for _, at in mine do
			check(flat(at, chest.Feet) > PodCore.RADIUS + 4, `{size}: clear of the pods`)
		end
		for _, name in { "Counter", "CardStand", "AbilityStand", "PotionTable", "Shredder", "ChestHole" } do
			check(flat(stall[name].Position, chest.Feet) > 11, `{size}: clear of the {name}`)
		end
		for before = 1, index - 1 do
			check(flat(placed[before].Feet, chest.Feet) >= 9, `{size}: clear of each other`)
		end
	end
	print(`{size}: {table.concat(far, ", ")} studs from the stall's opening`)
	checkArc(front, `{size}`)
	local row = { Size = size, Front = { front.X, front.Z }, Fell = { fell.X, fell.Z }, Pods = {}, Chests = {} }
	for _, at in mine do
		table.insert(row.Pods, { at.X, at.Z })
	end
	for _, chest in placed do
		table.insert(row.Chests, {
			X = chest.Feet.X,
			Y = chest.Feet.Y,
			Z = chest.Feet.Z,
			Yaw = chest.Yaw,
			Owner = table.find(players, chest.Owner),
		})
	end
	table.insert(drawn, row)

	-- The arrows there go round the stall, not through it.
	local StallCore = H.require("ReplicatedStorage/Shared/Core/StallCore")
	local boxes = {}
	for name, long in
		{
			Counter = StallCore.Layout.COUNTER_SIZE,
			CardStand = StallCore.Layout.STAND_SIZE,
			AbilityStand = StallCore.Layout.STAND_SIZE,
			PotionTable = StallCore.Layout.TABLE_SIZE,
		}
	do
		table.insert(boxes, { Frame = stall[name], HalfX = long.X / 2, HalfZ = long.Z / 2 })
	end
	navRoute.Block("Stall", boxes)
	-- And who stands against a stand has a way out, not none.
	local through, ways, stuck = 0, 0, 0
	for index = 1, size do
		table.insert(boxes, { Frame = pods[`Pod{size}_{index}`], HalfX = 4.5, HalfZ = 4.5 })
	end
	navRoute.Block("Stall", boxes)
	local standing = #boxes
	for _, chest in placed do
		-- (the squad's other chests, as ChestsController tells them)
		for index = #boxes, standing + 1, -1 do
			boxes[index] = nil
		end
		for _, other in placed do
			if other == chest then continue end
			local frame = CFrame.new(other.Feet) * CFrame.Angles(0, other.Yaw, 0)
			table.insert(boxes, { Frame = frame, HalfX = 3.86, HalfZ = 2.84 })
		end
		navRoute.Block("Stall", boxes)
		local route = navRoute.New(chest.Feet)
		navRoute.Step(route, math.huge)
		for _, box in boxes do
			for side = -1, 1, 2 do
				local by = (box.Frame * CFrame.new(0, 0, side * (box.HalfZ + 1))).Position
				if not navRoute.Far(route, by) then
					stuck += 1
				end
			end
		end
		for _ = 1, 40 do
			local last, corners = anywhere(), {}
			-- (one that starts in a stand comes out of it)
			local isIn = false
			for _, box in boxes do
				local off = box.Frame:PointToObjectSpace(last)
				if math.abs(off.X) < box.HalfX + 3 and math.abs(off.Z) < box.HalfZ + 3 then isIn = true end
			end
			if isIn or not navRoute.Far(route, last) then continue end
			ways += 1
			navRoute.Follow(route, last, corners)
			table.insert(corners, chest.Feet)
			for _, corner in corners do
				for share = 0, 1, 0.02 do
					local spot = last:Lerp(corner, share)
					for _, box in boxes do
						local off = box.Frame:PointToObjectSpace(spot)
						if math.abs(off.X) < box.HalfX and math.abs(off.Z) < box.HalfZ then
							through += 1
						end
					end
				end
				last = corner
			end
		end
	end
	check(stuck == 0, `{size}: {stuck} places against a stand have no way to the chest`)
	navRoute.Block("Stall", nil)
	check(
		ways > 0 and through == 0,
		`{size}: the arrows go round the stall, the pods and the others' chests ({through} points in it, {ways} ways)`
	)

	-- As RestService.finish: what is still shut is paid before the pods leave.
	ChestsService.PayOwed()
	for _, chest in placed do
		check(openedFor[chest.Id] == chest.Owner, `{size}: opens itself for its owner`)
		check((paid[chest.Owner] or 0) > 0, `{size}: paid at once`)
	end
	StallService.Close()
	for index = 1, size do
		mapRoom.Free(`RestPod{index}`)
	end
	clear()
end

-- The T-Rex's missions stand the shop and the pods elsewhere (StoryScenesCore.ShopBy): an arc there too.
local ShopMove = H.require("ReplicatedStorage/Shared/Core/StoryScenesCore").ShopBy(map.Name)
-- And with no room for one (`isTight`: the floor held all round but for scraps), each still has a floor of its own by the shop.
local function rest(size: number, what: string, isTight: boolean)
	newSquad(size)
	round.IsOwed = true
	enemies.OnEnemyDied:Fire(vector.create(0, 2.4, 0), BOSS)
	run(3)
	round.IsOwed, round.State = false, "Resting"
	StallService.Open(false)
	local podOf = {}
	for index = 1, size do
		podOf[players[index]] = pods[`Pod{size}_{index}`].Position
	end
	local front = StallService.Front()
	local walls = {}
	if isTight then
		for x = -84, 84, 14 do
			for z = -84, 84, 14 do
				local key = `Tight{x}_{z}`
				mapRoom.Hold(key, vector.create(front.X + x, front.Y, front.Z + z), 3)
				table.insert(walls, key)
			end
		end
	end
	ChestsService.OpenRest(front, podOf)
	local took, all, steps = 0, 0, 0
	-- A minute of it, or until they are down: a slice is real time, and a busy PC does less in one.
	while steps < 1200 or (#placed < size and steps < 12000) do
		local began = os.clock()
		run(DT)
		steps += 1
		local spent = (os.clock() - began) * 1000
		took = math.max(took, spent)
		if #placed < size then
			all += spent
		end
	end
	local far = {}
	for _, chest in placed do
		table.insert(far, string.format("%.0f", flat(chest.Feet, front)))
	end
	print(
		`{what} {size}: {table.concat(far, ", ")} studs from the stall's opening ({math.round(all)} ms to find, {math.round(
			took
		)} in one step, lune)`
	)
	check(#placed == size, `{what} {size}: one a player ({#placed})`)
	if isTight then
		local isEven = true
		for _, chest in placed do
			if math.abs(flat(chest.Feet, front) - flat(placed[1].Feet, front)) > 0.1 then isEven = false end
		end
		check(size < 4 or not isEven, `{what} {size}: no arc fits, yet they stand as one`)
	else
		checkArc(front, `{what} {size}`)
	end
	for index, chest in placed do
		for before = 1, index - 1 do
			check(flat(placed[before].Feet, chest.Feet) >= 9, `{what} {size}: clear of each other`)
		end
	end
	ChestsService.PayOwed()
	StallService.Close()
	for _, key in walls do
		mapRoom.Free(key)
	end
	clear()
end
for size = 2, 4 do
	rest(size, "tight", true)
end
if ShopMove then
	for _, frames in { stall, pods } do
		for name, frame in frames do
			frames[name] = frame + ShopMove
		end
	end
	for size = 2, 4 do
		rest(size, "the T-Rex's shop", false)
	end
	for _, frames in { stall, pods } do
		for name, frame in frames do
			frames[name] = frame - ShopMove
		end
	end
end

-- Nobody has one come up under them or in their face: players stood on the very spots they would take, in the shop's opening, at its
-- stands, at the table and by their pods; one who walks onto a spot as the row comes down is waited for, one who stays there has it come down beside
-- them.
local function put(player, at)
	World:get(bodies[player], Components.HumanoidRootPart).Position = at + Vector3.yAxis * 3
end
local function openShop(size: number)
	round.IsOwed, round.State = false, "Resting"
	StallService.Open(false)
	local podOf = {}
	for index = 1, size do
		podOf[players[index]] = pods[`Pod{size}_{index}`].Position
	end
	ChestsService.OpenRest(StallService.Front(), podOf)
	return StallService.Front()
end
local function closeShop()
	ChestsService.PayOwed()
	StallService.Close()
	clear()
end
local function owe(size: number)
	newSquad(size)
	round.IsOwed = true
	enemies.OnEnemyDied:Fire(vector.create(0, 2.4, 0), BOSS)
	run(3)
end
local far = Vector3.new(5000, 0, 5000)
-- Until they are all down: the look for their places is cut in slices of real time, so a busy PC takes it more of the clock.
-- What the looks cost altogether is said at the end.
local looks, longestLook = 0, 0
local function land(size: number)
	run(3.7)
	local began, since = os.clock(), TimeCore.GameClock
	while #placed < size and TimeCore.GameClock - since < 60 do
		run(DT)
	end
	looks += 1
	longestLook = math.max(longestLook, os.clock() - began)
	run(4)
end
for size = 1, 4 do
	-- With everybody away: the spots they take.
	owe(size)
	for _, player in players do
		put(player, far)
	end
	openShop(size)
	land(size)
	local spots = {}
	for _, chest in placed do
		table.insert(spots, chest.Feet)
	end
	closeShop()

	local places = { ["on the spots"] = spots, ["in the opening"] = {}, ["at the stands"] = {}, ["by the pods"] = {} }
	for index = 1, size do
		local front = (stall.Counter * CFrame.new((index - 2.5) * 4, 0, -30)).Position
		places["in the opening"][index] = front
		local name = ({ "CardStand", "AbilityStand", "PotionTable", "Counter" })[index]
		places["at the stands"][index] = (stall[name] * CFrame.new(0, 0, -5)).Position
		places["by the pods"][index] = (pods[`Pod{size}_{index}`] * CFrame.new(0, 0, -8)).Position
	end
	for what, at in places do
		owe(size)
		for index, player in players do
			put(player, at[index])
		end
		local front = openShop(size)
		land(size)
		check(#placed == size, `{size} {what}: one each ({#placed})`)
		local away, off = 0, math.huge
		for _, chest in placed do
			away, off = math.max(away, flat(chest.Feet, front)), math.min(off, chest.Off)
		end
		print(
			string.format(
				"%d %s: %.0f studs off the nearest body, at most %.0f from the opening",
				size,
				what,
				off,
				away
			)
		)
		check(off >= 15.9, `{size} {what}: {off} off a body`)
		check(away <= (if IS_CUT then 66 else 61), `{size} {what}: {away} from the shop`)
		checkArc(front, `{size} {what}`)
		closeShop()
	end

	if size < 2 then continue end
	for _, isStaying in { false, true } do
		local what = `{size}, one {if isStaying then "stays on" else "crosses"} the next spot`
		owe(size)
		for _, player in players do
			put(player, far)
		end
		openShop(size)
		while #placed == 0 do
			run(DT)
		end
		put(players[1], spots[2])
		run(1)
		check(#placed == 1, `{what}: waited for ({#placed})`)
		if not isStaying then put(players[1], far) end
		run(6)
		check(#placed == size, `{what}: one each ({#placed})`)
		for index, chest in placed do
			check(chest.Off >= 7.9, `{what}: {index} came down {chest.Off} off a body`)
			local moved = flat(chest.Feet, spots[index])
			if index == 2 and isStaying then
				print(string.format("%s: it moved %.0f studs", what, moved))
				check(moved < (if IS_CUT then 30 else 20), `{what}: moved {moved}`)
			else
				check(moved < 0.1, `{what}: {index} moved {moved}`)
			end
			for before = 1, index - 1 do
				check(flat(placed[before].Feet, chest.Feet) >= 9, `{what}: clear of each other`)
			end
		end
		closeShop()
	end
end
print(`the longest of {looks} looks: {math.round(longestLook * 1000)} ms in all (lune)`)
-- A map with no floor known has none by its owner's feet either.
owe(1)
ArenaCore.Nav = nil
round.IsOwed, round.State = false, "Resting"
ChestsService.OpenRest(nil, {})
run(8)
check(#placed == 1 and placed[1].Off >= 8, `no floor known: not on its owner ({placed[1] and placed[1].Off})`)
ArenaCore.Nav = nav
ChestsService.PayOwed()
clear()

-- A rest cut short before they are down.
newSquad(2)
round.IsOwed = true
enemies.OnEnemyDied:Fire(vector.create(0, 2.4, 0), BOSS)
run(3)
round.IsOwed, round.State = false, "Resting"
StallService.Open(false)
ChestsService.OpenRest(StallService.Front(), {})
run(1)
ChestsService.PayOwed()
check((paid[players[1]] or 0) > 0 and (paid[players[2]] or 0) > 0, "cut short: both paid")
StallService.Close()
clear()

-- One who left has none, and no stall: by its owner.
newSquad(2)
round.IsOwed = true
enemies.OnEnemyDied:Fire(vector.create(0, 2.4, 0), BOSS)
run(3)
players[2].Parent = nil
local left = players[2]
table.remove(players, 2)
round.IsOwed, round.State = false, "Resting"
ChestsService.OpenRest(nil, {})
run(10)
check(#placed == 1 and placed[1].Owner ~= left, "one who left has none")
local root = World:get(bodies[players[1]], Components.HumanoidRootPart)
check(placed[1] ~= nil and flat(placed[1].Feet, root.Position) < 30, "no stall: by its owner")
ChestsService.PayOwed()
clear()

-- The squad falls with its chests owed (MatchService.endMatch, all of them down and the clock stopped): before the rest,
-- while they come down, and with them standing shut. Each is paid once, whatever pays again after (a revive on the
-- results, then the rest, then its end), and one who left has nothing and stops nobody's.
for _, moment in { "before the rest", "coming down", "standing" } do
	for _, hasLeft in { false, true } do
		local what = `wiped {moment}{if hasLeft then ", one gone" else ""}`
		newSquad(3)
		local fell = anywhere()
		round.IsOwed = true
		enemies.OnEnemyDied:Fire(vector.create(fell.X, fell.Y, fell.Z), BOSS)
		run(6)
		if moment ~= "before the rest" then
			round.IsOwed, round.State = false, "Resting"
			StallService.Open(false)
			ChestsService.OpenRest(StallService.Front(), {})
			run(if moment == "standing" then 10 else 1)
			check(#placed == (if moment == "standing" then 3 else 0), `{what}: {#placed} up`)
		end
		local all = table.clone(players)
		if hasLeft then
			players[3].Parent = nil
			table.remove(players, 3)
		end
		for _, player in players do
			World:remove(bodies[player], Tags.Alive)
		end
		check(next(paid) == nil, `{what}: nothing paid yet`)
		ChestsService.PayOwed()
		local first = {}
		for index, player in all do
			first[player] = paid[player] or 0
			check((first[player] > 0) == (not hasLeft or index < 3), `{what}: {index} paid {first[player]}`)
		end
		-- Revived: the run goes on to its rest and the rest's end.
		for _, player in players do
			World:add(bodies[player], Tags.Alive)
		end
		run(5)
		round.IsOwed, round.State = false, "Resting"
		ChestsService.OpenRest(StallService.Front(), {})
		run(10)
		ChestsService.PayOwed()
		ChestsService.PayOwed()
		for index, player in all do
			check((paid[player] or 0) == first[player], `{what}: {index} paid once`)
		end
		StallService.Close()
		clear()
	end
end

-- And after a rest's end has paid them, falling pays nothing more.
newSquad(2)
round.IsOwed = true
enemies.OnEnemyDied:Fire(vector.create(0, 2.4, 0), BOSS)
run(3)
round.IsOwed, round.State = false, "Resting"
ChestsService.OpenRest(nil, {})
run(10)
ChestsService.PayOwed()
local had = { paid[players[1]], paid[players[2]] }
round.State = "Fighting"
run(5)
ChestsService.PayOwed()
check(had[1] ~= nil and had[1] == paid[players[1]] and had[2] == paid[players[2]], "paid at the rest's end, not again")
clear()

-- No rest to come (the console's boss): where it fell.
newSquad(1)
local at = anywhere()
enemies.OnEnemyDied:Fire(vector.create(at.X, at.Y, at.Z), BOSS)
run(3)
check(#placed == 1, "no rest: up after its fall")
run(46)
check(placed[1] ~= nil and openedFor[placed[1].Id] == players[1], "no rest: opens itself in time")
clear()

if process.args[3] then
	local cells = {}
	for node = 0, nav.NodeCount - 1 do
		local x, z = ArenaCore.NodeXZ(nav, node)
		table.insert(cells, { x, z, math.round(ArenaCore.NodeHeight(nav, node) * 10) / 10 })
	end
	local pieces = {}
	for name, frame in stall do
		pieces[name] = { frame.X, frame.Z, frame.LookVector.X, frame.LookVector.Z }
	end
	fs.writeFile(process.args[3], serde.encode("json", { Cells = cells, Stall = pieces, Rests = drawn }))
end
print(if failed == 0 then "all right" else `{failed} wrong`)
if failed > 0 then process.exit(1) end
