-- The map after wave 20 for who stays (PlanDeep.md, DeepCore): each stage's ground as it comes (what it takes and lays:
-- Ground), the lava's burn, the bodies on ground that moves, the crowd's grid made again once it lies still, the bursts
-- under players, the Core's flood, and the tide of each giant's fight (Tide). RestService hands the run over as a rest ends (Stay) and has it back once the ground
-- can be fought on. What is drawn is every client's own, on the same clock (DeepController): the game network has one event
-- for all of it (Deep.Told, EDeepActs).
--
-- LAVA BURNS PLAYERS AND NOBODY ELSE, where and when it is drawn hot. It is floor to the crowd, so a flood changes no grid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.CharacterService)
local ChestsService = require(script.Parent.ChestsService)
local DefenseService = require(script.Parent.DefenseService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local MapCrystalsService = require(script.Parent.MapCrystalsService)
local MissionsService = require(script.Parent.MissionsService)
local RoundService = require(script.Parent.RoundService)
local WeaponPadService = require(script.Parent.WeaponPadService)
local arenaMap = require(script.Parent.Parent.Utils.arenaMap)
local coreGiant = require(script.Parent.Parent.Utils.coreGiant)
local mapRoom = require(script.Parent.Parent.Utils.mapRoom)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local EDeepActs = require(ReplicatedStorage.Types.Enums.EDeepActs)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local Bursts = require(script.Bursts)
local Ground = require(script.Ground)
local Lava = require(script.Lava)
local TheEnd = require(script.TheEnd)
local Tide = require(script.Tide)

local ServerNetworkDeep = Network.Server.Deep
local CharactersQuery =
	World:query(Components.HumanoidRootPart, Components.InstanceId):with(Tags.Character, Tags.Alive):cached()
local EnemiesQuery = EnemyWorld:query(Components.Position):with(Tags.Enemy):cached()

local Coming = DeepCore.Coming

local Tune = table.freeze({
	-- How often who stands in the lava is looked for.
	LOOK_SECONDS = 0.1,
	-- An R6 body's root over the floor under it.
	ROOT_HEIGHT = 3,
	-- Whoever can step out of the lava this near is not thrown clear of it.
	STEPS_OUT = 5,
	-- Only ground that breaks within this long of a look is thrown clear.
	BREAKS_WITHIN = 2.6,
	-- Nobody is let stand this near what comes down.
	FALL_PAST = 3,
	-- Two thrown bodies land this far apart, and one that is not down this long after its flight is stood there.
	APART = 4,
	LATE = 0.8,
	-- A chest with lava this near is taken up.
	CHEST = 4,
	-- A body this far under risen ground is in it.
	BURIED = 1.2,
	-- What the bake takes of a frame, in seconds: nobody fights meanwhile.
	BAKE_SECONDS = 0.005,
	-- ...and as the map is given back: a run starts over, and its first monsters are seconds away.
	BACK_SECONDS = 0.01,
	-- A stage played at once stands as if it had come this long ago.
	LONG_AGO = 60,
})

local AXES = table.freeze({ Vector3.xAxis, Vector3.yAxis, Vector3.zAxis })

local DeepService = {}

-- The stage the ground is at: 0 the map as it was, or the one coming.
DeepService.Stage = 0
-- (stage), once its ground lies still and the grid is baked on it: 0 as the map is given back.
DeepService.OnStage = Signal.new()

type TThrown = { Player: Player, To: Vector3, DownAt: number }

local ground = Ground.New()
-- The stage's field, its clock (the game's seconds, coreField's times are on it) and what that started at as the stage began
-- to come (DeepCore.ClockFrom).
local field: coreField.TField? = nil
local clock = 0
local startedAt = 0
-- A stage is on its way until its grid is baked. `onLies`: whoever waits for it (Stay).
local isComing = false
local isBaking = false
-- The stage coming lies on the ground that is there already (the one after the last giant): its grid is the one there is.
local isSameGround = false
local onLies: (() -> ())? = nil
local nextThrow = 1
local isSettled = false
local thrown: { TThrown } = {}
-- Counted up by each stage begun or given back.
local version = 0
-- The bake going, until its grid is out, and whose ground the grid that is out lies on (DeepCore.Raw's; 0: the map as it was).
local going: thread? = nil
local gridOf = 0
-- The Core's flood: the clock each level told of goes under at.
local levels: Lava.TLevels = {}
-- The strips of floor torn out, or about to be.
local torn: Lava.TTorn = {}
local bursts = Bursts.New()
local lookAccumulator = 0
-- When each body last burnt, and since when it has stood in what burns (TimeCore.GameClock).
local burntAt: { [jecs.Entity<any>]: number } = {}
local hotSince: { [jecs.Entity<any>]: number } = {}
local random = Random.new()

local function tellAll(act: number, number: number, at: Vector3, seconds: number)
	ServerNetworkDeep.Told.FireAll(act, number, at, seconds)
end

-- Whether a stage is on its way: its ground still moves, or its grid is not baked yet.
function DeepService.IsComing(): boolean
	return isComing
end

-- One burn, a tenth of a full health and at most one every half second, whatever does it: the ground's lava and what the
-- giants' blows leave burning share it. Whether it burnt.
function DeepService.Burn(characterEntity: jecs.Entity<any>): boolean
	local now = TimeCore.GameClock
	if now - (burntAt[characterEntity] or -math.huge) < DeepCore.Burn.SECONDS then return false end
	burntAt[characterEntity] = now
	local most = World:get(characterEntity, Components.MaxHealth) or 0
	CharacterService.Damage(characterEntity, most * DeepCore.Burn.SHARE, nil)
	return true
end

-- ============================== The bodies on ground that moves

-- A body stood on `floor`, as it faces. Its place is its client's to say: this is for one whose client has not moved it.
local function standOn(root: BasePart, floor: Vector3)
	root.CFrame = root.CFrame.Rotation + floor + Vector3.yAxis * (Tune.ROOT_HEIGHT + 0.1)
	root.AssemblyLinearVelocity = Vector3.zero
end

-- Whether the upright line through (x, z) goes through `fall`'s box, FALL_PAST wider every way.
local function isUnder(fall: Ground.TFall, x: number, z: number): boolean
	local from = fall.Frame:PointToObjectSpace(Vector3.new(x, fall.Frame.Position.Y, z))
	local way = fall.Frame:VectorToObjectSpace(Vector3.yAxis)
	local low, high = -math.huge, math.huge
	for _, axis in AXES do
		local reach = fall.Reach:Dot(axis) + Tune.FALL_PAST
		local at, slope = from:Dot(axis), way:Dot(axis)
		if math.abs(slope) < 1e-4 then
			if math.abs(at) > reach then return false end
			continue
		end
		local a, b = (-reach - at) / slope, (reach - at) / slope
		low, high = math.max(low, math.min(a, b)), math.min(high, math.max(a, b))
	end
	return low <= high
end

-- When something heavy comes down on (x, z), nil where nothing does.
local function fallsAt(x: number, z: number): number?
	local soonest: number? = nil
	for _, fall in ground.Falls do
		if (not soonest or fall.At < soonest) and isUnder(fall, x, z) then soonest = fall.At end
	end
	return soonest
end

local function isUnderFall(x: number, z: number): boolean
	return fallsAt(x, z) ~= nil
end

-- Whoever stands on ground about to break, or under what is coming down on it, with no safe floor a step away, is thrown
-- clear of it by their own client.
local function throwClear(read: coreField.TField, seconds: number)
	local taken: { Vector3 } = {}
	for _, one in thrown do
		table.insert(taken, one.To)
	end
	for characterEntity, root in CharactersQuery do
		local at = root.Position
		local burns, falls = Lava.ComesAt(read, at.X, at.Z), fallsAt(at.X, at.Z)
		local comes = if burns and falls then math.min(burns, falls) else burns or falls
		local player = getPlayerFromCharacterEntity(characterEntity)
		if not comes or comes < clock or comes > clock + Tune.BREAKS_WITHIN or not player or root.Anchored then
			continue
		end
		local isAway = false
		for _, one in thrown do
			if one.Player == player then isAway = true end
		end
		if isAway then continue end
		local feet = at - Vector3.yAxis * Tune.ROOT_HEIGHT
		local to, far = Lava.Dry(read, feet, taken, Tune.APART, if #ground.Falls > 0 then isUnderFall else nil)
		if not to or far <= Tune.STEPS_OUT then continue end
		table.insert(taken, to)
		table.insert(thrown, { Player = player, To = to, DownAt = clock + seconds })
		-- Nothing hurts a body its player does not hold.
		CharacterService.Shield(characterEntity, seconds + 0.5)
		ServerNetworkDeep.Told.Fire(player, EDeepActs.Throw, 0, to, seconds)
	end
end

-- Whoever is over this ground's own lava (a platform of the tide is about to go from under them) is thrown to dry floor.
-- With no `seconds` they are stood there at once.
local function throwDry(roots: { [BasePart]: Player }, seconds: number?)
	local read = field
	if not read then return end
	local taken: { Vector3 } = {}
	for characterEntity, root in CharactersQuery do
		local at = root.Position
		local player = roots[root]
		if not player or root.Anchored or not Lava.IsNear(read, at.X, at.Z, 0.5) then continue end
		local to = Lava.Dry(read, at - Vector3.yAxis * Tune.ROOT_HEIGHT, taken, Tune.APART)
		if not to then continue end
		table.insert(taken, to)
		if not seconds then
			standOn(root, to)
			continue
		end
		CharacterService.Shield(characterEntity, seconds + 0.5)
		ServerNetworkDeep.Told.Fire(player, EDeepActs.Throw, 0, to, seconds)
	end
end

-- Whoever was to be thrown and still stands where the lava is (a client that froze) is stood where they were to land.
local function checkThrown(read: coreField.TField)
	for index = #thrown, 1, -1 do
		local one = thrown[index]
		if clock < one.DownAt + Tune.LATE then continue end
		table.remove(thrown, index)
		for characterEntity, root in CharactersQuery do
			if getPlayerFromCharacterEntity(characterEntity) ~= one.Player then continue end
			local at = root.Position
			local isLeft = (Lava.ComesAt(read, at.X, at.Z) ~= nil or isUnderFall(at.X, at.Z))
				and ((at - one.To) * Vector3.new(1, 0, 1)).Magnitude > 8
			if isLeft and not root.Anchored then standOn(root, one.To) end
		end
	end
end

-- Whoever a plate stood up round is stood on it.
local function standOnPlates()
	for index = #ground.Rises, 1, -1 do
		local plate = ground.Rises[index]
		if clock < plate.At then continue end
		table.remove(ground.Rises, index)
		for _, root in CharactersQuery do
			if root.Anchored then continue end
			local feet = root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
			local off = plate.Frame:PointToObjectSpace(feet)
			local isIn = math.abs(off.X) <= plate.Reach.X and math.abs(off.Z) <= plate.Reach.Z
			if not isIn or off.Y >= plate.Reach.Y - 0.1 or off.Y < -plate.Reach.Y - Tune.BURIED then continue end
			local top = plate.Frame:PointToWorldSpace(Vector3.new(off.X, plate.Reach.Y, off.Z))
			standOn(root, top)
		end
	end
end

-- Whoever is still under ground that has risen is stood on it: their client lifts them with it, unless it could not.
local function standPlayers(read: coreField.TField)
	for _, root in CharactersQuery do
		local at = root.Position
		local shelf = coreField.ShelfAt(read, at.X, at.Z)
		if not shelf or root.Anchored then continue end
		local feet = at.Y - Tune.ROOT_HEIGHT
		if feet > shelf.Y - Tune.BURIED or feet < shelf.Y - shelf.High - Tune.BURIED then continue end
		standOn(root, Vector3.new(at.X, shelf.Y, at.Z))
	end
end

-- The monsters left on the map, on the new grid's floors.
local function standMonsters(read: coreField.TField)
	local moved: { [jecs.Entity<any>]: vector } = {}
	for enemyEntity, position in EnemiesQuery do
		local shelf = coreField.ShelfAt(read, position.x, position.z)
		if not shelf or position.y > shelf.Y - 0.1 or EnemyWorld:has(enemyEntity, Tags.Scenery) then continue end
		moved[enemyEntity] = vector.create(position.x, shelf.Y, position.z)
	end
	for enemyEntity, position in moved do
		EnemiesService.Resurface(enemyEntity, position, true)
	end
end

-- ============================== A stage

-- A bake still going reads ground that is gone: dropped, and nothing of it is ever out (ArenaCore.Bake).
local function dropBake()
	local thread = going
	going = nil
	if thread and coroutine.status(thread) == "suspended" then task.cancel(thread) end
end

-- The grid again on ground `of` as it stands now, `seconds` of each frame. Yields; false with another stage begun or the map
-- given back meanwhile.
local function bakeGround(of: number, seconds: number): boolean
	local mine = version
	going = coroutine.running()
	ArenaCore.Bake(
		ArenaCore.RestAfter(function()
			return seconds
		end),
		true
	)
	if version ~= mine then return false end
	going = nil
	gridOf = of
	return true
end

-- The grid of the stage that lies now; then the clients', what else stood on the old one, and whoever waits.
local function bake()
	isBaking = true
	local _, made = DeepCore.Raw(RoundService.MapName, DeepService.Stage)
	task.spawn(function()
		if not isSameGround and not bakeGround(made, Tune.BAKE_SECONDS) then return end
		-- One stood while the ground came: its nodes are the old grid's (its floor is let go before navFoot walls the new one).
		DefenseService.BreakAll()
		isBaking, isComing = false, false
		local read = field
		if read then standMonsters(read) end
		Tide.StandStones()
		WeaponPadService.Resettle()
		ChestsService.SetDownAgain()
		tellAll(EDeepActs.Bake, DeepService.Stage, Vector3.zero, 0)
		DeepService.OnStage:Fire(DeepService.Stage)
		local waits = onLies
		onLies = nil
		if waits then waits() end
	end)
end

-- What the field says no longer stands or can be stood on: told to whoever sets something down on the map.
local function claim(raw: coreField.TRow, read: coreField.TField)
	arenaMap.GiveUp(raw.Given or {})
	local course = coreTide.Course(RoundService.MapName, DeepService.Stage)
	mapRoom.SetLava(function(x: number, z: number, radius: number): boolean
		return Lava.IsNear(read, x, z, radius) or Tide.IsTaken(x, z, radius)
	end)
	mapRoom.SetPromised(function(x: number, z: number, radius: number): boolean
		return coreTide.SlabAt(course, x, z, radius) ~= nil
	end)
	MapCrystalsService.Drain(DeepCore.Drained(RoundService.MapName, DeepService.Stage))
end

-- Stage `stage` of the map begins to come, or with `isAsked` stands as if it had long come. False where there is none.
local function begin(stage: number, isAsked: boolean): boolean
	local mapName = RoundService.MapName
	local raw, made = DeepCore.Raw(mapName, stage)
	local read = DeepCore.Field(mapName, stage)
	if not raw or not read then return false end
	isSameGround = made < stage and DeepService.Stage >= made and gridOf == made
	dropBake()
	if isSameGround then
		Tide.Drop()
	else
		Tide.Clear()
	end
	-- A stage with no ground of its own (the one after the last giant) has the one before's, which came long ago.
	local isAtOnce = isAsked or made < stage
	version += 1
	DeepService.Stage = stage
	field = read
	startedAt = DeepCore.ClockFrom(stage)
	clock = startedAt + (if isAtOnce then Tune.LONG_AGO else 0)
	isComing, isBaking, isSettled = true, false, false
	nextThrow = if isAtOnce then #Coming.THROWS + 1 elseif DeepService.Stage > 1 then 1 else Coming.FIRST_THROW
	table.clear(thrown)
	table.clear(levels)
	table.clear(torn)
	bursts = Bursts.New()
	-- Before the wards go: a mission's drill is one, and with its own gone it would come again at once.
	MissionsService.LeaveGround()
	-- A statue or a pod an ability stood is on the old grid's nodes, and on ground that breaks.
	DefenseService.BreakAll()
	local missing = Ground.Plan(ground, raw, read, isAtOnce, isSameGround)
	if missing > 0 then
		warn(
			`[DeepService] {missing} of stage {stage}'s rows are not on {mapName}: the field is of another build of it`
		)
	end
	claim(raw, read)
	local course = coreTide.Course(mapName, stage)
	ChestsService.TakeUp(function(x: number, z: number): boolean
		return coreField.ShelfAt(read, x, z) ~= nil
			or Lava.IsNear(read, x, z, Tune.CHEST)
			or coreTide.SlabAt(course, x, z, Tune.CHEST) ~= nil
	end)
	tellAll(EDeepActs.Stage, stage, Vector3.zero, clock - startedAt)
	Ground.Step(ground, clock)
	return true
end

-- The map as it was: a run starts over, or the console asks. Players are there, so its grid comes a little a frame, and the old
-- one answers until then.
local function giveBack()
	if DeepService.Stage == 0 then return end
	Tide.Clear()
	version += 1
	dropBake()
	DeepService.Stage = 0
	field = nil
	isComing, isBaking = false, false
	onLies = nil
	table.clear(thrown)
	table.clear(levels)
	table.clear(torn)
	table.clear(burntAt)
	table.clear(hotSince)
	bursts = Bursts.New()
	arenaMap.GiveUp({})
	mapRoom.SetLava(nil)
	mapRoom.SetPromised(nil)
	MapCrystalsService.Drain({})
	tellAll(EDeepActs.Stage, 0, Vector3.zero, 0)
	if Ground.Clear(ground) or gridOf ~= 0 then
		task.spawn(function()
			if not bakeGround(0, Tune.BACK_SECONDS) then return end
			WeaponPadService.Resettle()
			tellAll(EDeepActs.Bake, 0, Vector3.zero, 0)
		end)
	end
	DeepService.OnStage:Fire(0)
end

-- The rest is over and somebody stays: the next stage comes if its wave is up, and `onDone` is called once its ground can be
-- fought on (never, if the run ends first). False when there is none to come: the caller goes on by itself.
function DeepService.Stay(onDone: () -> ()): boolean
	if not DeepCore.IsOn(RoundService.MapName) then return false end
	local stage = DeepCore.StageOf(RoundService.Round)
	if stage <= DeepService.Stage or not begin(stage, false) then return false end
	onLies = onDone
	return true
end

-- The ground as stage `stage` leaves it, at once (the console: a wave jumped to; 0: the map as it was). Whether the map
-- has it.
function DeepService.Set(stage: number): boolean
	if stage == DeepService.Stage then return true end
	if stage <= 0 then
		giveBack()
		return true
	end
	-- Going back up from a later one is from the map as it was.
	if stage < DeepService.Stage then giveBack() end
	return begin(stage, true)
end

-- A run reset: the map as it was.
function DeepService.Reset()
	giveBack()
end

-- ============================== The Core's flood

-- The ground of `level` (1 to DeepCore.FLOODS, each on top of those before) goes under in `warnSeconds`, told meanwhile.
function DeepService.Flood(level: number, warnSeconds: number)
	if not field or levels[level] then return end
	levels[level] = clock + warnSeconds
	local raw = DeepCore.Raw(RoundService.MapName, DeepService.Stage)
	if raw then Ground.Raise(ground, raw, level) end
	tellAll(EDeepActs.Flood, level, Vector3.zero, warnSeconds)
end

-- It runs back, all of it: he is beaten.
function DeepService.EndFlood()
	Tide.Ebb()
	if next(levels) == nil then return end
	table.clear(levels)
	Ground.Sink(ground)
	tellAll(EDeepActs.Ebb, 0, Vector3.zero, 0)
end

-- Strip `number` of the ground (DeepCore.Tears) is torn out in `warnSeconds`: lava for DeepCore.TEAR_SECONDS, then floor
-- again. The crowd walks over it all the while. False where there is none, or it is out already.
function DeepService.Tear(number: number, warnSeconds: number): boolean
	local tear = DeepCore.Tears(RoundService.MapName)[number]
	local last = torn[number]
	if not field or not tear or (last and clock <= last.Until) then return false end
	torn[number] = { From = clock + warnSeconds, Until = clock + warnSeconds + DeepCore.TEAR_SECONDS }
	tellAll(EDeepActs.Tear, number, tear.At, warnSeconds)
	return true
end

-- How long (x, z) stays floor to a player: 0 in lava, seconds until what has been told of takes it, math.huge when nothing
-- does. A level of the flood not told of yet does not count (DeepCore.IsUnder says what it will take). And its floor's
-- height, nil where there is none; `near`: the feet it is looked for from.
function DeepService.DryFor(x: number, z: number, near: number): (number, number?)
	local read = field
	local y = ArenaCore.GetFloorY(x, z, near + ArenaCore.MAX_STEP)
	if not read then return math.huge, y end
	local tide, top = Tide.DryFor(x, z)
	if tide and top then return tide, top end
	local dry = Lava.DryFor(read, RoundService.MapName, levels, torn, x, z, clock)
	return if tide then math.min(tide, dry) else dry, y
end

-- How long `characterEntity` has stood off the platforms on something a giant's lava leaves dry, him up: 0 on a platform, wading in
-- the lava, and with none up. From DeepCore.Burst.OUT_SECONDS on a burst comes up under them, and he aims at them first.
function DeepService.OutFor(characterEntity: jecs.Entity<any>): number
	return Tide.OutFor(characterEntity)
end

-- How long from his kill the lava of giant `dataId`'s fight still runs back to where it was: less where it fell in the scene of his
-- death, 0 with no tide on.
function DeepService.FallSeconds(dataId: number): number
	return if DeepCore.IsGiant(dataId) then Tide.FallLeft() else 0
end

-- ============================== Each step

local function look(read: coreField.TField)
	local now = TimeCore.GameClock
	local mapName = RoundService.MapName
	for characterEntity, root in CharactersQuery do
		local at = root.Position
		local feet = at.Y - Tune.ROOT_HEIGHT
		-- The tide speaks first: on a platform nothing under it burns.
		local isHot = Tide.IsHot(at.X, feet, at.Z)
		if isHot == nil then
			isHot = Lava.IsHot(read, at.X, feet, at.Z, clock)
				or Lava.IsFlooded(mapName, levels, at.X, feet, at.Z, clock)
				or Lava.IsTorn(mapName, torn, at.X, feet, at.Z, clock)
		end
		if not isHot or root.Anchored then
			hotSince[characterEntity] = nil
			continue
		end
		local since = hotSince[characterEntity]
		if not since then
			hotSince[characterEntity] = now
		elseif now - since >= DeepCore.Burn.GRACE then
			DeepService.Burn(characterEntity)
		end
	end
	for characterEntity in hotSince do
		if not World:contains(characterEntity) then hotSince[characterEntity] = nil end
	end
	for characterEntity in burntAt do
		if not World:contains(characterEntity) then burntAt[characterEntity] = nil end
	end
end

-- One standing player's feet, and where they will be.
local function pickTarget(): (vector?, ((seconds: number) -> vector)?)
	local roots: { { Root: BasePart, Id: number } } = {}
	for _, root, instanceId in CharactersQuery do
		if not root.Anchored then table.insert(roots, { Root = root, Id = instanceId }) end
	end
	if #roots == 0 then return nil, nil end
	local one = roots[random:NextInteger(1, #roots)]
	local at = one.Root.Position
	local feet = vector.create(at.X, at.Y - Tune.ROOT_HEIGHT, at.Z)
	return feet, function(seconds: number): vector
		return EnemyMovementService.AheadOf(one.Id, feet, seconds)
	end
end

-- The bursts: only while waves are fought, none with a boss coming or up.
local function stepBursts()
	local now = TimeCore.GameClock
	for _, burst in Bursts.Due(bursts, now) do
		-- He fell meanwhile: the lava runs back, and there is no platform to be sent to.
		if burst.IsOut and not Tide.IsUp() then continue end
		local hit: { jecs.Entity<any> } = {}
		for characterEntity, root in CharactersQuery do
			local at = root.Position
			if not Bursts.IsIn(burst, vector.create(at.X, at.Y - Tune.ROOT_HEIGHT, at.Z)) then continue end
			if burst.IsOut and not Tide.IsOut(at) then continue end
			table.insert(hit, characterEntity)
		end
		for _, characterEntity in hit do
			local most = World:get(characterEntity, Components.MaxHealth) or 0
			CharacterService.Damage(characterEntity, most * DeepCore.Burst.SHARE, nil)
		end
		if burst.IsOut then Tide.ThrowBack(hit) end
	end
	if
		RoundService.State ~= RoundService.ERoundState.Fighting
		or RoundService.IsBossTime()
		or isComing
		or TheEnd.IsOn()
		or Tide.IsOn()
	then
		Bursts.Hold(bursts, now, DeepService.Stage)
		return
	end
	local burst = Bursts.Next(bursts, now, DeepService.Stage, pickTarget, random)
	if burst then tellAll(EDeepActs.Burst, burst.Id, burst.At, DeepCore.Burst.WARNING) end
end

-- The fronts run on a while after the ground lies still.
local function stepThrows(read: coreField.TField)
	if nextThrow <= #Coming.THROWS and clock - startedAt >= Coming.THROWS[nextThrow] then
		throwClear(read, Coming.THROW_SECONDS[nextThrow])
		nextThrow += 1
	end
	if #thrown > 0 then checkThrown(read) end
end

local function stepComing(read: coreField.TField)
	Ground.Step(ground, clock)
	standOnPlates()
	local since = clock - startedAt
	if not isSettled and since >= Coming.SETTLES then
		isSettled = true
		standPlayers(read)
	end
	if not isBaking and since >= Coming.BAKES and #ground.Steps == 0 and #ground.Rises == 0 then bake() end
end

RunService.Heartbeat:Connect(function(dt: number)
	local read = field
	if not read then return end
	Tide.Step(dt)
	if TimeCore.IsPaused then return end
	clock += TimeCore.GetDeltaTime(dt)
	if isComing then stepComing(read) end
	if nextThrow <= #Coming.THROWS or #thrown > 0 then stepThrows(read) end
	stepBursts()
	lookAccumulator += dt
	if lookAccumulator < Tune.LOOK_SECONDS then return end
	lookAccumulator = 0
	look(read)
end)

-- Who comes in later is told the ground as it is, the levels under and those coming.
DeepService.OnPlayerConnected = function(player: Player)
	if DeepService.Stage == 0 then return end
	ServerNetworkDeep.Told.Fire(player, EDeepActs.Stage, DeepService.Stage, Vector3.zero, clock - startedAt)
	for level, at in levels do
		ServerNetworkDeep.Told.Fire(player, EDeepActs.Flood, level, Vector3.zero, at - clock)
	end
	for number, when in torn do
		local tear = DeepCore.Tears(RoundService.MapName)[number]
		if clock <= when.Until then
			ServerNetworkDeep.Told.Fire(player, EDeepActs.Tear, number, tear.At, when.From - clock)
		end
	end
	Tide.Tell(player)
end :: TPlayerEvents.OnPlayerConnected

-- The console's `wave`: the ground of the wave jumped to.
RoundService.OnJumped:Connect(function(round: number)
	if DeepCore.IsOn(RoundService.MapName) then DeepService.Set(DeepCore.StageOf(round)) end
end)

-- The giants' own lava burns on the same clock, and they say when the ground goes under or comes up in strips.
Tide.Bind({
	Tell = tellAll,
	TellOne = function(player: Player, act: number, number: number, at: Vector3, seconds: number)
		ServerNetworkDeep.Told.Fire(player, act, number, at, seconds)
	end,
	Stand = function(slabs: { coreTide.TSlab })
		Ground.StandSlabs(ground, slabs)
	end,
	Drop = function(slabs: { coreTide.TSlab })
		Ground.DropSlabs(ground, slabs)
	end,
	Clock = function(): number
		return clock
	end,
	LevelAt = function(level: number): number?
		return levels[level]
	end,
	Stage = function(): number
		return if isComing then 0 else DeepService.Stage
	end,
	ThrowDry = throwDry,
	StandDry = throwDry,
	EndFlood = DeepService.EndFlood,
	DryAt = function(feet: Vector3): Vector3?
		local read = field
		return if read then (Lava.Dry(read, feet)) else nil
	end,
	Burst = function(at: Vector3)
		local burst = Bursts.Add(bursts, TimeCore.GameClock, at, true)
		tellAll(EDeepActs.Burst, burst.Id, burst.At, DeepCore.Burst.WARNING)
	end,
	MovePlates = function(far: number?)
		local pool = DeepCore.PoolOf(RoundService.MapName)
		if not pool then return end
		Ground.MovePlates(ground, pool.Center, far)
		if #ground.Rises > 0 then standOnPlates() end
	end,
	IsPlateDown = function(x: number, z: number): boolean
		return Ground.IsPlateDown(ground, x, z)
	end,
})

TheEnd.Bind({
	EndFlood = DeepService.EndFlood,
	DryFor = DeepService.DryFor,
	IsWetAfter = function(x: number, z: number): boolean
		local read = field
		return read ~= nil and Lava.IsNear(read, x, z, 1)
	end,
})

coreGiant.BindField({
	Burn = DeepService.Burn,
	Flood = DeepService.Flood,
	EndFlood = DeepService.EndFlood,
	DryFor = DeepService.DryFor,
	Tear = DeepService.Tear,
	Platforms = Tide.Platforms,
	Hold = Tide.Hold,
	OutFor = DeepService.OutFor,
})

return Ignis.Register(DeepService)
