-- GOOBER's loaners (PlanLoaner.md; LoanerCore's beats and strengths): on the wave they are due, once nothing else is on,
-- every standing player has a capsule come down by them with a weapon they do not have in this run, no two of a squad the
-- same, far stronger than their own for as long as its charge lasts. The next one is picked as one ends and told at once
-- (Loaners.Next), so its shape on the HUD is a true tease, and picked again if its player has since got it.
--
-- None comes with a boss, a rest or a scene on, and a boss waits for it: it is over in seconds, and at once with every
-- monster dead and the boss waiting for it alone. An event and the upgrade pod come as ever, with it or not: their monsters
-- are there for it too (the user, 2026-12-29).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local VisitsService = require(ServerScriptService.GlobalServer.Services.VisitsService)
local AOIService = require(script.Parent.AOIService)
local CharacterService = require(script.Parent.CharacterService)
local CutsceneService = require(script.Parent.CutsceneService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local EventsService = require(script.Parent.EventsService)
local NavService = require(script.Parent.NavService)
local RoundService = require(script.Parent.RoundService)
local StoryScenesService = require(script.Parent.StoryScenesService)
local WeaponService = require(script.Parent.WeaponService)
local levelFloor = require(script.Parent.Parent.Utils.levelFloor)
local mapRoom = require(script.Parent.Parent.Utils.mapRoom)
local passives = require(script.Parent.Parent.Utils.passives)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local LoanerCore = require(ReplicatedStorage.Shared.Core.LoanerCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkLoaners = NetworkMeta.Server.Loaners
local EEnds = LoanerCore.EEnds
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- Game seconds into its wave they come: its monsters are out by then.
	WAVE_DELAY = 1,
	-- With less of the wave than this left to kill they wait for the next one: a charge over an empty map is wasted.
	LEAST_LEFT = 0.5,
	-- Game seconds after a boss, a rest or a scene before they come.
	BREATH_SECONDS = 3,
	-- With nobody left to shoot and the boss waiting for them (or for them and an event), they are over after this long of it.
	NOBODY_SECONDS = 1,
	-- How often the picks and the strength of what is in hand are looked at again.
	LOOK_SECONDS = 0.25,
	-- An R6 root's middle over its feet; the floor is looked for from LOOK_UP over them and kept within DROP of them.
	ROOT_HEIGHT = 3,
	LOOK_UP = 3,
	DROP = 6,
	-- Its floor runs level (within LEVEL) out to FOOTPRINT; nothing of the map stands in ROOM, LIFT over the floor.
	FOOTPRINT = 1.6,
	LEVEL = 1,
	ROOM = Vector3.new(4, 6, 4),
	LIFT = 1.2,
	-- It holds this much floor while it is out, and stands clear of every other one and of every standing player.
	HOLD = 2.5,
	APART = 6,
	CLEAR = 3.5,
	-- Its landing throws the monsters within LoanerCore.PUSH_REACH (PUSH_HEIGHT up or down) PUSH_STUDS away and PUSH_UP up.
	PUSH_HEIGHT = 10,
	PUSH_STUDS = 12,
	PUSH_UP = 28,
})

-- Whose hold on the boss it is (RoundService.HoldBossArrival), and the start of its floors' keys (mapRoom).
local HOLDER = "Loaner"
local FOOTPRINT = levelFloor.Footprint(Tune.FOOTPRINT)
-- The ways one may lie from its player, in degrees off the way they look, and how far in flat studs: the best first, then
-- all round.
local AHEAD = table.freeze({ 0, 20, -20, 40, -40, 65, -65 })
local ROUND = table.freeze({ 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 })
local REACHES = table.freeze({ 8, 7, 9 })
local WIDE_REACHES = table.freeze({ 7, 9, 5, 12 })

type TLoan = {
	Gun: TData.TGun,
	At: Vector3,
	-- Times are TimeCore.GameClock's.
	LandAt: number,
	HeldAt: number,
	HasLanded: boolean,
	IsHeld: boolean,
	EndsAt: number?,
	-- Run dry: when their own is back in hand.
	BackAt: number?,
	-- What its blows are times their own now (LoanerCore.DamageOf).
	Damage: number,
}

local LoanerService = {}

local loans: { [Player]: TLoan } = {}
-- What each player has had in their hands this run, by UserId (it waits for one who left) and gun id.
local had: { [number]: { [number]: true } } = {}
-- Who manned a turret as everybody's came: theirs comes as they get off it.
local late: { [Player]: true } = {}
-- What GOOBER has for each player, and what they were last told of it.
local nextGuns: { [Player]: TData.TGun } = {}
local told: { [Player]: string } = {}
-- The wave they come on next.
local nextWave = LoanerCore.FIRST_WAVE
-- The last wave that opened (a skip has the countdown to the next one on while it is still being fought), how many it brought,
-- the game clock it opened at, and the last moment something was on that keeps them away (whyNot).
local openedWave = 0
local openedSize = 0
local waveOpenedAt = 0
local busyAt = -math.huge
-- Since when nobody is left to shoot (Tune.NOBODY_SECONDS), math.huge while somebody is.
local nobodySince = math.huge
local lookedAt = -math.huge
local isHolding = false
local random = Random.new()
local bodies: { any } = {}
local one: { any } = {}

local function isOn(): boolean
	return LoanerCore.IsOut() and SwitchesCore.IsSystemOn(ESystems.Loaners)
end

local function hadOf(player: Player): { [number]: true }
	local list = had[player.UserId]
	if not list then
		list = {}
		had[player.UserId] = list
	end
	return list
end

-- Whether `gun` would be new to `player` in this run.
local function isNew(player: Player, gun: TData.TGun): boolean
	return not hadOf(player)[gun.Id]
		and not WeaponService.IsOwn(player, gun)
		and gun.Enabled
		and LoanerCore.IsLent(gun)
		and SwitchesCore.IsOn("Weapons", gun.Name)
end

-- Whether another of the squad has `gun` coming, or in hand on loan.
local function isSomebodys(player: Player, gun: TData.TGun): boolean
	for other, coming in nextGuns do
		if other ~= player and coming == gun then return true end
	end
	for other, loan in loans do
		if other ~= player and loan.Gun == gun then return true end
	end
	return false
end

-- A weapon for `player`'s next: one they do not own at all while there is any, else one not in this run.
local function pick(player: Player): TData.TGun?
	local profile = DatabaseService.Get(player)
	local owned = if profile then profile.Loadout.Owned else {}
	local unowned: { TData.TGun }, others: { TData.TGun } = {}, {}
	for _, guns in LoadoutCore.ByTier do
		for _, gun in guns do
			if not isNew(player, gun) or isSomebodys(player, gun) then continue end
			table.insert(if LoadoutCore.LevelOf(owned, gun) then others else unowned, gun)
		end
	end
	local pool = if #unowned > 0 then unowned else others
	return if #pool > 0 then pool[random:NextInteger(1, #pool)] else nil
end

-- Tells `player` what is coming to them and when, if that is not what they were last told.
local function tell(player: Player, gunId: number, wave: number)
	local words = `{gunId} {wave}`
	if told[player] == words then return end
	told[player] = words
	ServerNetworkLoaners.Next.Fire(player, gunId, wave)
end

-- `player` has a weapon coming that is new to them and nobody else's, and knows of it. Not while one is on: what is next is
-- for its end.
local function refresh(player: Player)
	local loan = loans[player]
	if (loan and not loan.BackAt) or late[player] then return end
	-- Their save says what they own; whoever plays with nothing in hand (Disarm) has no run of their own yet.
	if not DatabaseService.Get(player) then return end
	local own = WeaponService.OwnGun(player)
	if own then hadOf(player)[own.Id] = true end

	local gun: TData.TGun? = nextGuns[player]
	if not gun or not isNew(player, gun) or isSomebodys(player, gun) then
		nextGuns[player] = nil
		gun = pick(player)
		-- None left that is new to them: from the start again, but for the one that just ended.
		if not gun then
			had[player.UserId] = if loan then { [loan.Gun.Id] = true } else nil
			gun = pick(player)
		end
		nextGuns[player] = gun
	end
	tell(player, if gun then gun.Id else 0, nextWave)
end

-- What every blow of `gun` is times on loan to `player`: LoanerCore's, for their own gun at its level, what they wear and
-- drank for its kind of weapon counted (a loan of another kind has none of that).
local function damageFor(player: Player, gun: TData.TGun): number
	local own, scale = WeaponService.OwnGun(player)
	if not own then return 1 end
	local theirs = 1 + passives.Get(player, PassivesCore.KIND_DAMAGE[own.Kinds[1]])
	local lent = 1 + passives.Get(player, PassivesCore.KIND_DAMAGE[gun.Kinds[1]])
	return LoanerCore.DamageOf(gun, own, scale * math.max(theirs / lent, 1))
end

-- ============================== Where it comes down ==============================

local function rootOf(player: Player): BasePart?
	local characterEntity = getCharacterEntityFromPlayer(player)
	return if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
end

local function floorKey(player: Player): string
	return `{HOLDER}{player.UserId}`
end

-- Whether every other capsule out and every standing player is clear of `at`.
local function isApart(at: vector): boolean
	for _, loan in loans do
		local offset = Vector3.new(at.x - loan.At.X, 0, at.z - loan.At.Z)
		if offset.Magnitude < Tune.APART then return false end
	end
	for _, player in Players:GetPlayers() do
		local root = if CharacterService.IsStanding(player) then rootOf(player) else nil
		if not root then continue end
		local offset = Vector3.new(at.x - root.Position.X, 0, at.z - root.Position.Z)
		if offset.Magnitude < Tune.CLEAR then return false end
	end
	return true
end

-- The floor at `x`, `z` for one whose player's feet are at `feet` and head at `head`, nil when it is no good: off the floor
-- players reach, walled, not level, in lava, held by something else, out of their sight. `isLoose`: only a floor there is.
local function floorAt(x: number, z: number, feet: Vector3, head: Vector3, isLoose: boolean): vector?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local node = ArenaCore.NodeAt(nav, x, feet.Y + Tune.LOOK_UP, z, 0)
	if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then return nil end
	local floor = levelFloor.At(nav, node, if isLoose then {} else FOOTPRINT, Tune.LEVEL)
	if not floor or math.abs(floor.y - feet.Y) > Tune.DROP then return nil end
	if not mapRoom.IsFree(floor, Tune.FOOTPRINT) then return nil end
	if isLoose then return floor end

	if not isApart(floor) or not mapRoom.IsClear(floor, Tune.ROOM, Tune.LIFT) then return nil end
	local over = Vector3.new(floor.x, floor.y + Tune.LOOK_UP, floor.z)
	return if sightCast(head, over - head) then nil else floor
end

-- Where `player`'s comes down: ahead of them, else all round them, else on any floor by them, else at their own feet.
local function spotFor(player: Player, root: BasePart): Vector3
	local feet = root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	local head = root.Position + Vector3.yAxis
	local look = (AOIService.GetCameraLook(player) or root.CFrame.LookVector) * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.05 then look = root.CFrame.LookVector * Vector3.new(1, 0, 1) end
	local facing = math.atan2(look.Z, look.X)

	local tries = {
		{ Turns = AHEAD, Reaches = REACHES, IsLoose = false },
		{ Turns = ROUND, Reaches = WIDE_REACHES, IsLoose = false },
		{ Turns = ROUND, Reaches = WIDE_REACHES, IsLoose = true },
	}
	for _, try in tries do
		for _, turn in try.Turns do
			local angle = facing + math.rad(turn)
			for _, reach in try.Reaches do
				local x, z = feet.X + math.cos(angle) * reach, feet.Z + math.sin(angle) * reach
				local floor = floorAt(x, z, feet, head, try.IsLoose)
				if floor then return Vector3.new(floor.x, floor.y, floor.z) end
			end
		end
	end

	if ArenaCore.Nav then return feet end
	-- No grid (a bare test place).
	return feet + Vector3.new(math.cos(facing), 0, math.sin(facing)) * REACHES[1]
end

local function collect(enemyEntity: any)
	bodies[#bodies + 1] = enemyEntity
end

-- One lands at `at`: the monsters round it are thrown back, unhurt, and nothing of an event's or the map's is.
local function land(at: Vector3)
	table.clear(bodies)
	EnemiesSpatialHash:QueryRadius(at.X, at.Z, LoanerCore.PUSH_REACH, collect)
	for _, enemyEntity in bodies do
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not enemyData or not position or enemyData.IsProp or enemyData.Treasure then continue end
		if EnemyWorld:has(enemyEntity, Tags.Boss) or EnemyWorld:has(enemyEntity, Tags.Scenery) then continue end
		if math.abs(position.y - at.Y) > Tune.PUSH_HEIGHT then continue end
		local away = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		one[1] = enemyEntity
		EnemyMovementService.Throw(one, Tune.PUSH_UP)
		EnemyMovementService.Push(one, if away.Magnitude > 0.05 then away else Vector3.xAxis, Tune.PUSH_STUDS, true)
	end
	table.clear(bodies)
	table.clear(one)
end

-- ============================== One loan, from the sky to dry ==============================

-- While any is out no boss comes (let go once the last one's player has their own again).
local function hold(isHeld: boolean)
	if isHeld == isHolding then return end
	isHolding = isHeld
	RoundService.HoldBossArrival(isHeld, HOLDER)
	EventsService.HoldForLoaner(isHeld)
	-- A countdown not done away with by the end is counted down as any.
	if not isHeld then RoundService.Rush(0) end
	nobodySince = math.huge
end

-- Theirs is over and out of the way: their own is what they hold.
local function drop(player: Player)
	loans[player] = nil
	mapRoom.Free(floorKey(player))
	WeaponService.TakeBack(player)
	if next(loans) == nil then hold(false) end
end

-- `player`'s is over, everybody told why, and what is next told with it. Dry, it stays in their hands for a moment.
local function finish(player: Player, loan: TLoan, why: number, now: number)
	ServerNetworkLoaners.Ended.FireAll(player, why)
	if why == EEnds.Dry then
		WeaponService.Empty(player)
		loan.BackAt = now + LoanerCore.DRY_SECONDS
	else
		drop(player)
	end
	refresh(player)
end

-- `gun` is on its way down to `player`.
local function send(player: Player, gun: TData.TGun)
	late[player] = nil
	local root = rootOf(player)
	if not root then return end
	local at = spotFor(player, root)
	local landAt = TimeCore.GameClock + LoanerCore.FALL_SECONDS
	loans[player] = {
		Gun = gun,
		At = at,
		LandAt = landAt,
		HeldAt = landAt + LoanerCore.OPEN_SECONDS + LoanerCore.FLY_SECONDS,
		HasLanded = false,
		IsHeld = false,
		EndsAt = nil,
		BackAt = nil,
		Damage = 1,
	}
	if nextGuns[player] == gun then nextGuns[player] = nil end
	mapRoom.Hold(floorKey(player), vector.create(at.X, at.Y, at.Z), Tune.HOLD)
	hold(true)
	ServerNetworkLoaners.Dropped.FireAll(player, gun.Id, at, LoanerCore.FALL_SECONDS, LoanerCore.Wire(gun))
end

local function start(player: Player, loan: TLoan, now: number)
	loan.EndsAt = now + LoanerCore.CHARGE_SECONDS
	ServerNetworkLoaners.Started.FireAll(player, LoanerCore.CHARGE_SECONDS)
end

-- One frame of `player`'s. `isNobodyLeft`: nothing is left to shoot and the boss waits.
local function step(player: Player, loan: TLoan, now: number, isNobodyLeft: boolean)
	local backAt = loan.BackAt
	if backAt then
		if now >= backAt or not CharacterService.IsStanding(player) then drop(player) end
		return
	end
	if not CharacterService.IsStanding(player) then
		finish(player, loan, EEnds.Down, now)
		return
	end
	if not loan.HasLanded and now >= loan.LandAt then
		loan.HasLanded = true
		land(loan.At)
	end
	if not loan.IsHeld then
		if now < loan.HeldAt then return end
		loan.Damage = damageFor(player, loan.Gun)
		if not WeaponService.Lend(player, loan.Gun, loan.Damage) then
			finish(player, loan, EEnds.Over, now)
			return
		end
		loan.IsHeld = true
		hadOf(player)[loan.Gun.Id] = true
		VisitsService.Note(player, `Loaner: {loan.Gun.Name}`)
		return
	end
	-- The console put another in their hands.
	if not WeaponService.IsLent(player) then
		finish(player, loan, EEnds.Over, now)
		return
	end

	local endsAt = loan.EndsAt
	if (endsAt and now >= endsAt) or isNobodyLeft then
		finish(player, loan, EEnds.Dry, now)
		return
	end
	if endsAt then return end
	-- A boss waiting is not kept waiting for a first shot.
	local hasShot = WeaponService.ShotAt(player) >= loan.HeldAt
	if hasShot or now >= loan.HeldAt + LoanerCore.GRACE_SECONDS or RoundService.IsBossTime() then
		start(player, loan, now)
	end
end

-- ============================== When they come ==============================

-- What keeps one from coming now, for the console; nil for nothing.
local function whyNot(): string?
	local state = RoundService.State
	if state == RoundService.ERoundState.Idle then return "no run is on." end
	if RoundService.IsScripted then return "the run is scripted (the tutorial has none)." end
	if RoundService.IsBossTime() then return "a boss is coming or up." end
	if RoundService.IsRestTime() then return "the pods are coming or down." end
	if StoryScenesService.IsOpening() or StoryScenesService.IsEnding() or CutsceneService.IsPlaying() then
		return "a scene is playing."
	end
	if EventsService.IsMissionHolding() then return "the mission's T-Rex is out." end
	return nil
end

-- Everybody standing has theirs on its way, and the next ones' wave is counted from this one. Returns how many.
local function sendAll(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		local gun = nextGuns[player]
		if not gun or loans[player] or not CharacterService.IsStanding(player) then continue end
		if EventsService.IsGunner(player) then
			late[player] = true
			continue
		end
		send(player, gun)
		if loans[player] then
			count += 1
		end
	end
	if count == 0 then
		-- Nobody but who mans a turret: it is due still.
		table.clear(late)
		return 0
	end

	nextWave = LoanerCore.NextWave(math.max(openedWave, 1))
	RoundService.Rush(LoanerCore.RUSHED_WAVES)
	-- Who had none this time (down) is told the new wave.
	for _, player in Players:GetPlayers() do
		refresh(player)
	end
	return count
end

-- Theirs to whoever is off the turret they manned as everybody's came. One who fell has missed it, as the rest do.
local function sendLate()
	for player in late do
		local gun = nextGuns[player]
		if not gun or not CharacterService.IsStanding(player) then
			late[player] = nil
		elseif RoundService.WaveLeft() > 0 and not EventsService.IsGunner(player) then
			send(player, gun)
			refresh(player)
		end
	end
end

-- Whether their wave is on with enough of it left, a breath after the boss, the rest or the scene that was on.
local function isDue(now: number): boolean
	if RoundService.IsSpawningPaused or openedWave < nextWave or RoundService.IsBossRound(openedWave) then
		return false
	end
	if now < waveOpenedAt + Tune.WAVE_DELAY then return false end
	if now < busyAt + Tune.BREATH_SECONDS then return false end
	return RoundService.WaveLeft() >= math.max(openedSize * Tune.LEAST_LEFT, 1)
end

-- One comes to `player` now, `gun` or what GOOBER has for them (the console's `loaner`): in place of one they have. False
-- when it cannot, and why.
function LoanerService.Give(player: Player, gun: TData.TGun?): (TData.TGun?, string?)
	local why = whyNot()
	if why then return nil, why end
	if not CharacterService.IsStanding(player) then return nil, "you are not standing." end
	local chosen = gun or nextGuns[player]
	if not chosen then return nil, "GOOBER has nothing new for you." end
	if not LoanerCore.IsLent(chosen) then return nil, `the {chosen.Name} is never lent.` end
	if WeaponService.IsOwn(player, chosen) then return nil, `the {chosen.Name} is yours already in this run.` end

	local before = loans[player]
	if before then
		if not before.BackAt then ServerNetworkLoaners.Ended.FireAll(player, EEnds.Over) end
		drop(player)
	end
	send(player, chosen)
	return chosen, nil
end

-- Everybody's next one comes now, as its wave brings it (the console's `loaner next`). How many came, or why none.
function LoanerService.ComeNow(): (number, string?)
	local why = whyNot()
	if why then return 0, why end
	local count = sendAll()
	return count, if count == 0 then "nobody stands with one coming." else nil
end

-- Catches a player who came into the run up on the loans out now: what they make of their weapons is what this client
-- draws of them. What is coming to them is told by the next look (refresh).
function LoanerService.SendState(player: Player)
	local now = TimeCore.GameClock
	for owner, loan in loans do
		if loan.BackAt then continue end
		ServerNetworkLoaners.Dropped.Fire(
			player,
			owner,
			loan.Gun.Id,
			loan.At,
			loan.LandAt - now,
			LoanerCore.Wire(loan.Gun)
		)
		local endsAt = loan.EndsAt
		if endsAt then ServerNetworkLoaners.Started.Fire(player, owner, math.max(endsAt - now, 0)) end
	end
end

-- Whatever is out is over, everybody told.
local function endAll()
	for player, loan in loans do
		if not loan.BackAt then ServerNetworkLoaners.Ended.FireAll(player, EEnds.Over) end
		drop(player)
	end
	hold(false)
end

-- A new run: nobody has had any.
function LoanerService.ResetRun()
	endAll()
	table.clear(had)
	table.clear(late)
	table.clear(nextGuns)
	table.clear(told)
	nextWave = LoanerCore.FIRST_WAVE
	openedWave, openedSize, waveOpenedAt = 0, 0, 0
	busyAt = -math.huge
	lookedAt = -math.huge
end

RoundService.OnRoundStarted:Connect(function()
	openedWave = RoundService.Round
	local _, size = RoundService.WaveLeft()
	openedSize = size
	waveOpenedAt = TimeCore.GameClock
end)

RoundService.OnJumped:Connect(function(round: number)
	openedWave, openedSize = 0, 0
	nextWave = LoanerCore.FirstFrom(round)
end)

-- What is coming to everybody, and what is in hand set against their own gun again: they may have bought either. Switched
-- off, nothing is coming.
local function look()
	if not isOn() then
		table.clear(nextGuns)
		for player in told do
			tell(player, 0, 0)
		end
	else
		for _, player in Players:GetPlayers() do
			refresh(player)
		end
	end

	for player, loan in loans do
		if not loan.IsHeld or loan.BackAt then continue end
		local damage = damageFor(player, loan.Gun)
		if damage == loan.Damage then continue end
		loan.Damage = damage
		WeaponService.Relend(player, damage)
	end
end

LoanerService.OnPlayerDisconnected = function(player: Player)
	-- Their weapon went with them (WeaponService).
	if loans[player] then drop(player) end
	nextGuns[player] = nil
	late[player] = nil
	told[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

RunService.Heartbeat:Connect(function()
	if not LoanerCore.IsOut() or TimeCore.IsPaused then return end
	if RoundService.State == RoundService.ERoundState.Idle or RoundService.IsScripted then
		if isHolding then endAll() end
		return
	end

	local now = TimeCore.GameClock
	if now < lookedAt or now >= lookedAt + Tune.LOOK_SECONDS then
		lookedAt = now
		look()
	end

	if next(late) ~= nil and not whyNot() then sendLate() end
	if isHolding then
		busyAt = now
		if RoundService.IsWaitingForEvent() and not EventsService.HasMonsters() then
			nobodySince = math.min(nobodySince, now)
		else
			nobodySince = math.huge
		end
		local isNobodyLeft = now - nobodySince >= Tune.NOBODY_SECONDS
		for player, loan in loans do
			step(player, loan, now, isNobodyLeft)
		end
		return
	end

	if whyNot() then
		busyAt = now
	elseif isOn() and isDue(now) then
		sendAll()
	end
end)

return Ignis.Register(LoanerService)
