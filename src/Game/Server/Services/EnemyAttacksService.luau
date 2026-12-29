-- Every enemy attack that is not a plain swing (GDD 11, 14). enemiesUpdate decides when one starts (BossService for a
-- boss); this shows it and resolves it. A Charge's line only warns: the run does the hitting (BossService, and
-- EnemyMovementService for a crowd body's).
--
-- THE WARNING IS THE HITBOX: what resolves is exactly the shape sent as the ground warning, same centre, same size,
-- same floor (TelegraphCore's footprint), same moment. Once shown it resolves on schedule even if its caster is
-- staggered, frozen, knocked away or killed (GDD 13), except an exploding body killed during its fuse and a boss,
-- whose warnings are taken back: its moves stop with it (BossController lets their sounds and effects go). A body an
-- event throws off its wind-up (EnemyMovementService.Throw) takes its warnings back too: what it was winding up is
-- gone with it.
--
-- A Wrap (the Embalmer's) has no warning: near the graves of fallen bodies it can raise it stops and winds them up,
-- and they rise again unless it is killed first. Graves are where a player's kill fell (OnEnemyDied), so a body it
-- raised, which pays nothing (Tags.Cursed), leaves none.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.CharacterService)
local DefenseService = require(script.Parent.DefenseService)
local EnemiesService = require(script.Parent.EnemiesService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEnemies = Network.Server.Enemies
local ServerNetworkBosses = Network.Server.Bosses

local CharactersQuery =
	World:query(Components.HumanoidRootPart, Components.Humanoid):with(Tags.Character, Tags.Alive):cached()
local WrappersQuery = EnemyWorld:query(Components.Position, Components.AttackWindup, Components.Data)
	:with(Tags.Enemy)
	:without(Tags.Submerged)
	:cached()

-- A defense is in a cone or a line when its centre is this close to it (a circle measures its footprint instead).
local DEFENSE_REACH = 1.5
-- How far behind the front of a blow running down its line it still hurts: the thickness of what comes, no more, since what
-- it has passed is drawn as over.
local FRONT_BAND = 0.5
-- A dive bursting up under a player throws them (studs a second): up, and out from its middle. A blow from under the
-- floor that leaves them standing reads as a miss.
local DIVE_KNOCK_UP = 48
local DIVE_KNOCK_OUT = 26
-- A player nearer than this to a throwing blow's middle is thrown back the way they came, not out from it.
local DEAD_ON = 1
-- A grave stays to be raised this long (enemy seconds), and at most this many are kept: the oldest go first.
local GRAVE_SECONDS = 14
local MAX_GRAVES = 48
-- Wrappers look for graves this often (enemy seconds).
local WRAP_SCAN_SECONDS = 0.25

-- Each type some Wrap raises (TEnemyAttack.Raises): only their kills leave a grave.
local RAISABLE: { [number]: boolean } = {}
for _, enemyData in DataCore.Enemies.Every do
	for _, attack in enemyData.Attacks do
		for _, raised in attack.Raises or {} do
			RAISABLE[raised] = true
		end
	end
end

type TPending = {
	TelegraphId: number,
	Entity: any,
	Attack: TData.TEnemyAttack,
	Warning: TelegraphCore.TWarning,
	-- The nav nodes it covers; nil when there is no grid under it (flat, HEIGHT up and down).
	Footprint: { [number]: boolean }?,
	Damage: number,
	ResolveAt: number,
	-- Who the blow it is part of has hit already (Telegraph's `shared`); nil for one of its own.
	Shared: { [any]: boolean }?,
	-- A line's blow that runs down it once its wind-up is over (Telegraph's `front`): how fast.
	Front: number?,
	-- How much of a running blow's line lands at once, before it runs on.
	Head: number?,
}

-- One running (its Entry's Front), and how far down its line it is.
type TFront = { Entry: TPending, At: number }

type TRing = {
	TelegraphId: number,
	-- Whose ring it is (gone by now, for all it knows): a death by it is that enemy's.
	Entity: any,
	Center: vector,
	Footprint: { [number]: boolean }?,
	Radius: number,
	MaxRadius: number,
	Speed: number,
	Damage: number,
	Hit: { [any]: boolean },
}

local EnemyAttacksService = {}

local pending: { TPending } = {}
-- Each pending entry's Warning, at the same index: what enemiesUpdate keeps new warnings off.
local warnings: { TelegraphCore.TWarning } = {}
local rings: { TRing } = {}
local fronts: { TFront } = {}
-- Where a raisable body fell, which type, until when it can rise, and whether a wrapper has it.
type TGrave = { At: vector, DataId: number, Until: number, IsClaimed: boolean }
local graves: { TGrave } = {}
-- Each wrapper winding graves up: them, and the enemy clock they rise at.
type TWrap = { Graves: { TGrave }, RiseAt: number }
local wraps: { [any]: TWrap } = {}
local wrapScanAt = 0
local nextTelegraphId = 0
local reusableDefenses: { number } = {}

local function newTelegraphId(): number
	nextTelegraphId = nextTelegraphId % 65535 + 1
	return nextTelegraphId
end

-- Called by enemiesUpdate (deferred, after its loop) when an attack's wind-up begins.
function EnemyAttacksService.Start(entity: any, attackIndex: number, attack: TData.TEnemyAttack, center: vector)
	EnemiesService.SignalAttackStarted(entity, attackIndex)
	if attack.Kind == "Melee" then return end

	-- enemiesUpdate has already turned the body to its target, so its yaw is the aim.
	local kind = TelegraphCore.ShapeOf(attack)
	if kind == ETelegraphs.Cone or kind == ETelegraphs.Line then
		center = EnemyWorld:get(entity, Components.Position) or center
	end
	EnemyAttacksService.Telegraph(entity, attack, center, EnemyWorld:get(entity, Components.Yaw) or 0, attack.Delay)
end

-- Shows `attack`'s warning at `center` turned to `yaw` and resolves it `delay` seconds later; `size` stands in for
-- the shape's own (a charge's line, cut short by a wall) when given. A boss's moves come here directly (BossService), so one
-- attack can land several times, behind the body, or after a run. Warnings given one `shared` table are one blow in
-- several shapes: each player and defense takes it once between them. A line given a `front` does not land all at once: it
-- runs down from its start at that many studs a second, and what it has passed is over; its first `head` studs land at once.
-- Returns the warning's id.
function EnemyAttacksService.Telegraph(
	entity: any,
	attack: TData.TEnemyAttack,
	center: vector,
	yaw: number,
	delay: number,
	sizeOverride: number?,
	shared: { [any]: boolean }?,
	front: number?,
	head: number?
): number
	local damage = (EnemyWorld:get(entity, Components.Damage) or 0) * attack.DamageScale
	local id = newTelegraphId()
	local kind, shapeSize, width = TelegraphCore.ShapeOf(attack)
	local size = sizeOverride or shapeSize
	local data = EnemyWorld:get(entity, Components.Data)
	local isBoss = data ~= nil and data.IsBoss == true
	if kind ~= ETelegraphs.Cone and kind ~= ETelegraphs.Line then yaw = 0 end
	-- Who it is, so the client draws what its caster throws onto it or does along it (a cast orb, a dive, a charge).
	local casterId = EnemyWorld:get(entity, Components.InstanceId) or 0

	local footprint = {}
	local floorY = TelegraphCore.Footprint(ArenaCore.Nav, kind, center, yaw, size, width, footprint)
	-- On the floor itself, so the client's flood starts from the same node.
	if floorY then center = vector.create(center.x, floorY, center.z) end

	ServerNetworkEnemies.Telegraph.FireAll(
		id,
		kind,
		center :: any,
		yaw,
		size,
		width,
		delay,
		-- A line's is its blow's; a charge's is the body's own, and nothing the warning shows.
		if kind == ETelegraphs.Line then front or 0 else attack.Speed or 0,
		isBoss,
		attack.Kind == "Explode" or attack.IsBlast == true,
		casterId
	)
	local warning: TelegraphCore.TWarning =
		{ IsBoss = isBoss, Kind = kind, Center = center, Yaw = yaw, Size = size, Width = width }
	table.insert(warnings, warning)
	table.insert(pending, {
		TelegraphId = id,
		Entity = entity,
		Attack = attack,
		Warning = warning,
		Footprint = if floorY then footprint else nil,
		Damage = damage,
		ResolveAt = TimeCore.EnemyClock + delay,
		Shared = if front then shared or {} else shared,
		Front = front,
		Head = head,
	})
	return id
end

-- Whether feet at `feet` stand inside warning `telegraphId` while it is still up: a charge's run hits only what its line
-- covers, as every warning does.
function EnemyAttacksService.IsInsideWarning(telegraphId: number, feet: vector): boolean
	for _, entry in pending do
		if entry.TelegraphId ~= telegraphId then continue end
		local warning = entry.Warning
		return TelegraphCore.IsInside(
			ArenaCore.Nav,
			entry.Footprint,
			warning.Kind,
			warning.Center,
			warning.Yaw,
			warning.Size,
			warning.Width,
			feet
		)
	end

	return false
end

function EnemyAttacksService.HasGraves(): boolean
	return next(graves) ~= nil
end

-- The nearest unclaimed grave of one of `raises` within `range` flat studs of `at`, for a wrapper to walk to; nil for
-- none.
function EnemyAttacksService.NearestGrave(at: vector, raises: { number }, range: number): vector?
	local best: vector? = nil
	local bestSq = range * range
	for _, grave in graves do
		if grave.IsClaimed or not table.find(raises, grave.DataId) then continue end
		local dx, dz = grave.At.x - at.x, grave.At.z - at.z
		local sq = dx * dx + dz * dz
		if sq >= bestSq then continue end
		best, bestSq = grave.At, sq
	end

	return best
end

-- `entity`'s graves, if it was winding some up, unclaimed and left for another wrapper.
local function releaseWrap(entity: any)
	local wrap = wraps[entity]
	if not wrap then return end
	wraps[entity] = nil
	for _, grave in wrap.Graves do
		grave.IsClaimed = false
	end
end

-- `entity`'s warnings taken back: every one with `isEvery`, else only a fuse's and a boss's (what a body's death
-- takes with it).
local function takeBack(entity: any, isEvery: boolean)
	-- What runs down its line is on its body: gone with it.
	for i = #fronts, 1, -1 do
		local entry = fronts[i].Entry
		if entry.Entity ~= entity then continue end
		ServerNetworkEnemies.TelegraphEnded.FireAll(entry.TelegraphId)
		table.remove(fronts, i)
	end
	for i = #pending, 1, -1 do
		local entry = pending[i]
		if entry.Entity ~= entity then continue end
		if not isEvery and entry.Attack.Kind ~= "Explode" and not entry.Warning.IsBoss then continue end
		ServerNetworkEnemies.TelegraphEnded.FireAll(entry.TelegraphId)
		table.remove(pending, i)
		table.remove(warnings, i)
	end
end

-- One warning taken back before it lands (the id Telegraph returned): what it warned of comes some other way than as a blow.
function EnemyAttacksService.TakeBack(telegraphId: number)
	for i, entry in pending do
		if entry.TelegraphId ~= telegraphId then continue end
		ServerNetworkEnemies.TelegraphEnded.FireAll(telegraphId)
		table.remove(pending, i)
		table.remove(warnings, i)
		return
	end
end

-- `entity` thrown off what it was winding up: its warnings taken back, and a wrapper's graves left for another to
-- find.
function EnemyAttacksService.Drop(entity: any)
	releaseWrap(entity)
	takeBack(entity, true)
end

-- `entity` off its move altogether: its warnings taken back and its rings that are still rolling too.
function EnemyAttacksService.Clear(entity: any)
	EnemyAttacksService.Drop(entity)
	for i = #rings, 1, -1 do
		local ring = rings[i]
		if ring.Entity ~= entity then continue end
		ServerNetworkEnemies.TelegraphEnded.FireAll(ring.TelegraphId)
		table.remove(rings, i)
	end
end

-- The warnings still winding up, for enemiesUpdate to keep new ones off. Read only.
function EnemyAttacksService.GetWarnings(): { TelegraphCore.TWarning }
	return warnings
end

function EnemyAttacksService.Reset()
	for _, entry in pending do
		ServerNetworkEnemies.TelegraphEnded.FireAll(entry.TelegraphId)
	end

	for _, ring in rings do
		ServerNetworkEnemies.TelegraphEnded.FireAll(ring.TelegraphId)
	end

	for _, front in fronts do
		ServerNetworkEnemies.TelegraphEnded.FireAll(front.Entry.TelegraphId)
	end

	table.clear(pending)
	table.clear(fronts)
	table.clear(warnings)
	table.clear(rings)
	table.clear(graves)
	table.clear(wraps)
end

-- Everything inside a warning takes its damage: living characters and defenses. A running blow's: what stands between `from`
-- and `to` studs down its line.
local function hitArea(entry: TPending, from: number?, to: number?)
	local nav = ArenaCore.Nav
	local warning = entry.Warning
	local kind, center, yaw, size, width = warning.Kind, warning.Center, warning.Yaw, warning.Size, warning.Width
	local shared = entry.Shared
	local isDive = entry.Attack.Kind == "Dive"
	local knockUp = if isDive then DIVE_KNOCK_UP else entry.Attack.KnockUp
	local knockOut = if isDive then DIVE_KNOCK_OUT else (knockUp or 0) * 0.5
	for characterEntity, rootPart, humanoid in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		if shared and shared[characterEntity] then continue end
		if from and to then
			local _, along = TelegraphCore.ToLocal(center, yaw, feet)
			if along < from or along > to then continue end
		end
		if not TelegraphCore.IsInside(nav, entry.Footprint, kind, center, yaw, size, width, feet) then continue end
		if shared then shared[characterEntity] = true end
		local healthShare = entry.Attack.HealthShare
		local damage = if healthShare
			then (World:get(characterEntity, Components.MaxHealth) or 100) * healthShare
			else entry.Damage
		CharacterService.Damage(characterEntity, damage, entry.Entity)
		if not knockUp then continue end
		local player = getPlayerFromCharacterEntity(characterEntity)
		if not player then continue end
		local out = vector.create(feet.x - center.x, 0, feet.z - center.z)
		-- One it landed right on (somebody standing still is its very middle) has no way out of it: back off the way they
		-- look, so they come down with it before them, never straight up and into it again.
		local look = rootPart.CFrame.LookVector
		local back = vector.create(-look.X, 0, -look.Z)
		local isOn = vector.magnitude(out) < DEAD_ON and vector.magnitude(back) > 1e-3
		local away = if isOn
			then vector.normalize(back)
			elseif vector.magnitude(out) > 1e-3 then vector.normalize(out)
			else vector.zero
		local knock = away * knockOut
		local along = entry.Attack.KnockAlong
		if along then knock = vector.create(math.sin(yaw), 0, math.cos(yaw)) * along end
		ServerNetworkBosses.Knocked.Fire(player, (knock + vector.create(0, knockUp, 0)) :: any)
	end

	local reach = if kind == ETelegraphs.Line then math.sqrt(size * size + width * width / 4) else size
	table.clear(reusableDefenses)
	for _, id in DefenseService.GetInRadius(center, reach, reusableDefenses) do
		local at = DefenseService.GetPosition(id)
		-- Under its negative: a player's entity is a number too.
		if not at or shared and shared[-id] then continue end
		if kind ~= ETelegraphs.Circle then
			local x, z = TelegraphCore.ToLocal(center, yaw, at)
			if TelegraphCore.Distance(kind, size, width, x, z) > DEFENSE_REACH then continue end
			if from and to and (z < from - DEFENSE_REACH or z > to) then continue end
		end

		if shared then shared[-id] = true end
		DefenseService.Damage(id, entry.Damage, entry.Entity)
	end
end

local function resolve(entry: TPending)
	local attack = entry.Attack
	local kind = attack.Kind
	if kind == "Explode" then
		if not EnemyWorld:contains(entry.Entity) then return end
		hitArea(entry)
		-- It is gone with the blast, credited to nobody: a blast is not a kill a player earned.
		EnemiesService.Kill(nil, entry.Entity, 0)
	elseif entry.Front then
		-- What lands at once is struck now; from there it runs on.
		local head = entry.Head or 0
		if head > 0 then hitArea(entry, 0, head) end
		table.insert(fronts, { Entry = entry, At = head })
		return
	elseif kind == "Slam" or kind == "Own" or kind == "Dive" or kind == "Pounce" or kind == "Brood" then
		hitArea(entry)
	elseif kind == "Shockwave" or kind == "Summon" then
		table.insert(rings, {
			TelegraphId = entry.TelegraphId,
			Entity = entry.Entity,
			Center = entry.Warning.Center,
			Footprint = entry.Footprint,
			Radius = 0,
			MaxRadius = entry.Warning.Size,
			Speed = attack.Speed or 25,
			Damage = entry.Damage,
			Hit = {},
		})
		return
	end

	ServerNetworkEnemies.TelegraphEnded.FireAll(entry.TelegraphId)
end

-- `entity` stops to wind up to `attack.Count` of the unclaimed graves within `attack.Range` of `at`, if any: they are
-- its until it is done or dead, and its clip (attack `index`) plays meanwhile.
local function tryWrap(entity: any, at: vector, index: number, attack: TData.TEnemyAttack, now: number)
	local raises = attack.Raises
	if not raises then return end
	local reachSq = attack.Range * attack.Range
	local taken: { TGrave } = {}
	for _, grave in graves do
		if grave.IsClaimed or not table.find(raises, grave.DataId) then continue end
		local dx, dz = grave.At.x - at.x, grave.At.z - at.z
		if dx * dx + dz * dz > reachSq then continue end
		table.insert(taken, grave)
		if #taken >= (attack.Count or 1) then break end
	end

	if #taken == 0 then return end
	for _, grave in taken do
		grave.IsClaimed = true
	end
	wraps[entity] = { Graves = taken, RiseAt = now + attack.Delay }
	EnemyWorld:set(entity, Components.AttackWindup, attack.Delay)
	EnemyWorld:set(entity, Components.AttackIndex, index)
	EnemiesService.SignalAttackStarted(entity, index)
end

-- Every free wrapper (nothing winding up or recovering) near graves starts on them.
local function scanWrappers(now: number)
	for entity, at, windup, data in WrappersQuery do
		if windup ~= 0 or wraps[entity] then continue end
		for index, attack in data.Attacks do
			if attack.Kind ~= "Wrap" then continue end
			tryWrap(entity, at, index, attack, now)
			break
		end
	end
end

-- The wrapped graves rise as bodies of their own types, as strong as their wrapper (its wave's scaling), paying
-- nothing.
local function raise(entity: any, wrap: TWrap)
	local maxHealth, damage, data = EnemyWorld:get(entity, Components.MaxHealth, Components.Damage, Components.Data)
	local healthScale = if maxHealth and data then maxHealth / math.max(data.BaseMaxHealth, 1) else 1
	local damageScale = if damage and data then damage / math.max(data.BaseDamage, 1) else 1
	for _, grave in wrap.Graves do
		local index = table.find(graves, grave)
		if index then table.remove(graves, index) end
		-- Switched off since it fell.
		if not SwitchesCore.IsEnemyOn(DataCore.Enemies.ById[grave.DataId]) then continue end
		local _, raised = EnemiesService.Spawn(grave.DataId, grave.At, healthScale, damageScale)
		if raised then EnemyWorld:add(raised, Tags.Cursed) end
	end
end

local function stepWraps(now: number)
	for entity, wrap in wraps do
		if now < wrap.RiseAt then continue end
		wraps[entity] = nil
		raise(entity, wrap)
	end

	for i = #graves, 1, -1 do
		local grave = graves[i]
		if not grave.IsClaimed and now >= grave.Until then table.remove(graves, i) end
	end

	if next(graves) == nil or now < wrapScanAt then return end
	wrapScanAt = now + WRAP_SCAN_SECONDS
	scanWrappers(now)
end

-- A raisable body a player put down leaves a grave where it fell.
EnemiesService.OnEnemyDied:Connect(function(position: vector, enemyData: TData.TEnemy)
	if not RAISABLE[enemyData.Id] or not SwitchesCore.IsEnemyOn(enemyData) then return end
	if #graves >= MAX_GRAVES then
		for i, grave in graves do
			if grave.IsClaimed then continue end
			table.remove(graves, i)
			break
		end
	end
	table.insert(
		graves,
		{ At = position, DataId = enemyData.Id, Until = TimeCore.EnemyClock + GRAVE_SECONDS, IsClaimed = false }
	)
end)

-- Kill-to-cancel: a fuse or a boss whose body is gone takes its warnings back with it, and a wrapper its graves, left
-- for another to find.
EnemiesService.OnEnemyRemoving:Connect(function(entity)
	releaseWrap(entity)
	takeBack(entity, false)
end)

RunService.Heartbeat:Connect(function(dt: number)
	if TimeCore.IsPaused then return end
	local now = TimeCore.EnemyClock
	if next(graves) ~= nil or next(wraps) ~= nil then stepWraps(now) end
	for i = #pending, 1, -1 do
		local entry = pending[i]
		if now < entry.ResolveAt then continue end
		table.remove(pending, i)
		table.remove(warnings, i)
		resolve(entry)
	end

	local enemyDt = TimeCore.GetEnemyDeltaTime(dt)
	for i = #fronts, 1, -1 do
		local front = fronts[i]
		local entry, was = front.Entry, front.At
		front.At += (entry.Front :: number) * enemyDt
		hitArea(entry, was - FRONT_BAND, front.At)
		if front.At < entry.Warning.Size then continue end
		ServerNetworkEnemies.TelegraphEnded.FireAll(entry.TelegraphId)
		table.remove(fronts, i)
	end

	local nav = ArenaCore.Nav
	local band = TelegraphCore.RING_BAND
	local clearance = TelegraphCore.RING_CLEARANCE
	for i = #rings, 1, -1 do
		local ring = rings[i]
		ring.Radius += ring.Speed * enemyDt
		local outer, inner = ring.Radius, math.max(ring.Radius - band, 0)
		for characterEntity, rootPart, humanoid in CharactersQuery do
			if ring.Hit[characterEntity] then continue end
			local feet = getCharacterFeet(rootPart, humanoid, 0)
			local dx, dz = feet.x - ring.Center.x, feet.z - ring.Center.z
			local distSq = dx * dx + dz * dz
			if distSq > outer * outer or distSq < inner * inner then continue end
			local floorY = TelegraphCore.FloorUnder(nav, ring.Footprint, ring.Center, feet)
			-- On a floor it does not run along, or jumped over it.
			if not floorY or feet.y - floorY > clearance then continue end
			ring.Hit[characterEntity] = true
			CharacterService.Damage(characterEntity, ring.Damage, ring.Entity)
		end

		if ring.Radius < ring.MaxRadius then continue end
		ServerNetworkEnemies.TelegraphEnded.FireAll(ring.TelegraphId)
		table.remove(rings, i)
	end
end)

return Ignis.Register(EnemyAttacksService)
