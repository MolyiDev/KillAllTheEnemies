-- Bull Rush: a charge whose caster's client runs the body; this side follows the root, takes every body in its way
-- onto a heap carried ahead of it (TField.Carry, BullRushCore's rows), and when the charge ends deals it, harder the
-- more it caught: run out, the heap is thrown into a clump ahead and the charger's roar is a shockwave round them;
-- stopped by a wall or a boss, the heap is crushed there in a bigger blow (the slam). Pressed again, it skids to a stop
-- and roars at once. One charge a caster.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Swallowed = require(script.Parent.Parent.Swallowed)
local BullRushCore = require(ReplicatedStorage.GlobalShared.Core.BullRushCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities
local ClientNetworkAbilities = Network.Client.Abilities

local RushTune = BullRushCore.Tune

local Tune = table.freeze({
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
	-- The floor under the charger is looked for from this far over the feet getCharacterFeet gives (the hips on R6).
	FLOOR_LOOK_UP = 1,
	-- The root moving slower than this (studs a second) keeps the way it had.
	WAY_SPEED = 4,
	-- A body on the heap starts no swing until this long after the dump.
	CALM_SECONDS = 0.8,
	-- A slam crushes the heap WALL_GAP short of the wall it found, never nearer the charger's feet than CRUSH_LEAST.
	WALL_GAP = 1,
	CRUSH_LEAST = 0.5,
})

type TRush = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	InstanceId: number,
	Ability: TData.TAbility,
	-- How many times their own body the caster is (an ultimate's), and the heap's half width at that.
	Size: number,
	HalfWidth: number,
	-- The flat unit way it last ran, and its feet on the floor.
	Way: Vector3,
	Feet: Vector3,
	-- The field's clock it began and ends by itself (sooner when pressed again), the seconds it brakes over before,
	-- and since when it has been stalled (nil: running).
	StartedAt: number,
	EndsAt: number,
	BrakeSeconds: number,
	StalledAt: number?,
	-- The bodies it carries, in the order they ride, and every body it took in all (the ones the horns killed too).
	Heap: { Types.TBody },
	Caught: number,
	-- Once it has ended: why (BullRushCore's END_ values), when the heap lands and is dealt, where the clump's middle
	-- is, the boss it ran into, and the middle of its shockwave on the floor (a slam's: the roar's is the charger's
	-- feet as it goes off).
	Cause: number,
	DumpAt: number?,
	Clump: Vector3,
	Boss: Types.TBody?,
	ShockAt: Vector3,
}

local BullRush = {}

local rushes: { [Player]: TRush } = {}

-- Scratch, reused so a step allocates nothing.
local candidates: { Types.TBody } = {}
local fresh: { Types.TBody } = {}
local freshIds: { number } = {}
local struck: { Types.TBody } = {}
local shocked: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)

-- The charger's feet on the nav grid's floor, and its flat velocity.
local function feetOf(characterEntity: jecs.Entity<any>, root: BasePart): (Vector3, Vector3)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local position = root.Position
	local hipsY = if humanoid then getCharacterFeet(root, humanoid, 0).y else position.Y
	local floorY = Field.Get().FloorY(position.X, position.Z, hipsY + Tune.FLOOR_LOOK_UP)
	local velocity = root.AssemblyLinearVelocity
	return Vector3.new(position.X, floorY or hipsY, position.Z), Vector3.new(velocity.X, 0, velocity.Z)
end

-- The charge kept on its charger's feet, running the way the root moves (or the way it had, slow): how fast it goes.
local function follow(rush: TRush, root: BasePart): number
	local feet, velocity = feetOf(rush.CharacterEntity, root)
	local speed = velocity.Magnitude
	rush.Feet = feet
	if speed > Tune.WAY_SPEED then rush.Way = velocity / speed end
	return speed
end

-- Lets every carried body go, harming nothing.
local function drop(rush: TRush)
	local field = Field.Get()
	for _, body in rush.Heap do
		field.Carry(body, nil)
	end
	table.clear(rush.Heap)
end

-- Gone at once with nothing dealt: its caster went down or left, or the run is over.
local function abort(rush: TRush)
	rushes[rush.Player] = nil
	drop(rush)
	ServerNetworkAbilities.BullRushEnded.FireAll(
		rush.InstanceId,
		rush.Feet,
		rush.Way,
		0,
		BullRushCore.END_TIME,
		rush.Feet,
		0,
		0
	)
end

-- The heap without what died or left it, each body carried toward its place ahead of the charger. A body left far
-- behind its place (a ledge it would not step off) is let go.
local function carryHeap(rush: TRush)
	local heap = rush.Heap
	local feet, way = rush.Feet, rush.Way
	local side = Vector3.new(-way.Z, 0, way.X)
	local field = Field.Get()
	local kept = 0
	for index = 1, #heap do
		local body = heap[index]
		local position = if field.IsLiving(body) then field.Feet(body) else nil
		if not position then
			field.Carry(body, nil)
			continue
		end

		local ahead, across = BullRushCore.Slot(kept + 1, rush.HalfWidth, rush.Size)
		local spot = feet + way * ahead + side * across
		local dx, dz = spot.X - position.x, spot.Z - position.z
		if dx * dx + dz * dz > RushTune.LOST * RushTune.LOST then
			field.Carry(body, nil)
			continue
		end

		kept += 1
		heap[kept] = body
		field.Carry(body, vector.create(spot.X, spot.Y, spot.Z))
	end
	for index = kept + 1, #heap do
		heap[index] = nil
	end
end

-- Takes every body in the charge's way onto the heap: each takes the horns' blow, and the ones that live ride.
-- Returns a boss it has run into, if any.
local function catch(rush: TRush, speed: number, now: number): Types.TBody?
	local feet, way, halfWidth = rush.Feet, rush.Way, rush.HalfWidth
	local heap = rush.Heap
	local ahead = RushTune.CATCH_AHEAD * rush.Size + speed * RushTune.LEAD_SECONDS
	local field = Field.Get()
	local boss: Types.TBody? = nil

	table.clear(fresh)
	field.Bodies(feet, ahead + halfWidth + Tune.MAX_BODY_RADIUS, candidates)
	for _, body in candidates do
		local position = field.Feet(body)
		local aim = field.Shape(body)
		if not position or not aim or not field.IsLiving(body) then continue end
		if math.abs(position.y - feet.Y) > RushTune.HEIGHT then continue end
		local dx, dz = position.x - feet.X, position.z - feet.Z
		local along = dx * way.X + dz * way.Z
		local across = math.abs(dz * way.X - dx * way.Z)
		if across > halfWidth + aim.z then continue end
		if field.IsBoss(body) then
			-- It stands its ground: the charge stops on it.
			if along > 0 and along < RushTune.BOSS_REACH * rush.Size + aim.z then boss = body end
			continue
		end
		if along < -RushTune.CATCH_BEHIND or along > ahead + aim.z then continue end
		if table.find(heap, body) or Swallowed.Is(body) then continue end
		if #heap + #fresh >= RushTune.HEAP_MOST then continue end
		fresh[#fresh + 1] = body
	end

	if #fresh == 0 then return boss end
	rush.Caught += #fresh
	field.Damage(rush.CharacterEntity, fresh, (rush.Ability.Damage or 0) * RushTune.CATCH_SHARE)

	-- The living ride, starting no swing from the heap.
	local calm = math.max(rush.EndsAt - now, 0) + RushTune.DUMP_SECONDS + Tune.CALM_SECONDS
	table.clear(freshIds)
	for _, body in fresh do
		local bodyId = if field.IsLiving(body) then field.Id(body) else nil
		if not bodyId then continue end
		heap[#heap + 1] = body
		freshIds[#freshIds + 1] = bodyId
		field.Calm(body, calm)
	end
	if #freshIds > 0 then ServerNetworkAbilities.BullRushCaught.FireAll(rush.InstanceId, freshIds) end
	return boss
end

-- The wall ahead of the charge, where it is and the seconds until the charge meets it, or nil: within `seconds` of the
-- charge at `speed` plus `studs` past where the heap's front meets it.
local function wallAhead(rush: TRush, speed: number, seconds: number, studs: number): (Vector3?, number)
	local field = Field.Get()
	local front = BullRushCore.WallReach(#rush.Heap, rush.HalfWidth, rush.Size)
	local wallAt =
		BullRushCore.WallAhead(rush.Feet, rush.Way, front + speed * seconds + studs, field.Sight, field.FloorY)
	if not wallAt then return nil, 0 end
	return wallAt, BullRushCore.ContactSeconds(rush.Feet, rush.Way, wallAt, front, speed)
end

-- The seconds a message takes there and back between this side and `player`'s client: GetNetworkPing is the round
-- trip (measured: 0.2 with 100 ms of lag each way).
local function roundTrip(player: Player): number
	return math.min(player:GetNetworkPing(), RushTune.PROBE_LATEST)
end

-- The charge is over, dealt when its heap lands (deal). Run out (END_TIME), the heap is thrown into a clump ahead;
-- stopped (by the wall at `wallAt`, when one was found, or by the boss in rush.Boss), it is crushed where it rides,
-- short of the wall. A wall the charge has yet to reach is met `landsIn` seconds from now, as its caster's client gets
-- there.
local function finish(rush: TRush, now: number, cause: number, wallAt: Vector3?, landsIn: number)
	local heap = rush.Heap
	local feet, way = rush.Feet, rush.Way
	local field = Field.Get()
	local isSlam = cause ~= BullRushCore.END_TIME
	local horns = RushTune.FRONT * rush.Size
	local ahead = BullRushCore.DumpAhead(#heap, rush.HalfWidth, rush.Size)
	if isSlam then
		-- At a wall wherever it stands (the charge gets there as it lands), at a boss or something no look saw on the
		-- horns.
		local toWall = if wallAt then Vector3.new(wallAt.X - feet.X, 0, wallAt.Z - feet.Z).Magnitude else nil
		ahead = if toWall then math.max(toWall - Tune.WALL_GAP, Tune.CRUSH_LEAST) else horns
	end
	local clump = feet + way * ahead
	local floorY = field.FloorY(clump.X, clump.Z, feet.Y + Tune.FLOOR_LOOK_UP)
	-- Over no floor (a ledge's edge), the clump lands where the heap is.
	if not floorY then clump = feet + way * math.min(ahead, horns) end
	rush.Clump = Vector3.new(clump.X, floorY or feet.Y, clump.Z)
	rush.Cause = cause
	-- The heap lands BUMP_LEAD before the charge meets the wall, never sooner than it can be thrown.
	local throwSeconds = if isSlam then RushTune.SLAM_SECONDS else RushTune.DUMP_SECONDS
	rush.DumpAt = now + math.max(landsIn - RushTune.BUMP_LEAD, throwSeconds)
	rush.ShockAt = if isSlam then rush.Clump else feet

	for index, body in heap do
		local x, z = BullRushCore.ClumpSpot(index)
		field.Carry(body, vector.create(rush.Clump.X + x, rush.Clump.Y, rush.Clump.Z + z))
	end
	ServerNetworkAbilities.BullRushEnded.FireAll(
		rush.InstanceId,
		rush.Clump,
		way,
		math.min(rush.Caught, 255),
		cause,
		rush.ShockAt,
		BullRushCore.ShockRadius(cause, rush.Size),
		landsIn
	)
end

-- Every living body that is no boss and not yet in `taken`, standing within `reach` of `center` on its floor, added to
-- `into` (which may be `taken` itself).
local function gather(center: Vector3, reach: number, taken: { Types.TBody }, into: { Types.TBody })
	local field = Field.Get()
	field.Bodies(center, reach + Tune.MAX_BODY_RADIUS, candidates, true)
	for _, body in candidates do
		local position = field.Feet(body)
		local aim = field.Shape(body)
		if not position or not aim or not field.IsLiving(body) then continue end
		if field.IsBoss(body) or table.find(taken, body) then continue end
		if math.abs(position.y - center.Y) > RushTune.HEIGHT then continue end
		local dx, dz = position.x - center.X, position.z - center.Z
		local near = reach + aim.z
		if dx * dx + dz * dz <= near * near then into[#into + 1] = body end
	end
end

-- The heap lands: every body of it, everything else standing in the clump and the boss the charge ran into take the
-- blow, by how many the charge caught; the survivors hop and are slow for a moment. With it goes the shockwave: a
-- slam's deals the same blow to everything in it and throws it back off the wall, the roar's a share of the damage to
-- everything round the charger that the heap's blow missed, shoved out.
local function deal(rush: TRush)
	rushes[rush.Player] = nil
	local isSlam = rush.Cause ~= BullRushCore.END_TIME
	local shockAt = if isSlam then rush.ShockAt else rush.Feet
	local shockReach = BullRushCore.ShockRadius(rush.Cause, rush.Size) + RushTune.GRACE
	local field = Field.Get()

	table.clear(struck)
	table.clear(shocked)
	for _, body in rush.Heap do
		field.Carry(body, nil)
		if field.IsLiving(body) then struck[#struck + 1] = body end
	end
	gather(rush.Clump, BullRushCore.ClumpRadius(#rush.Heap) + RushTune.DUMP_REACH, struck, struck)
	gather(shockAt, shockReach, struck, if isSlam then struck else shocked)
	table.clear(rush.Heap)

	local base = rush.Ability.Damage or 0
	if #shocked > 0 then
		field.Damage(rush.CharacterEntity, shocked, base * RushTune.ROAR_SHARE)
		field.Toss(shocked, RushTune.ROAR_TOSS)
		for _, body in shocked do
			local position = field.Feet(body)
			if not position then continue end
			local away = Vector3.new(position.x - shockAt.X, 0, position.z - shockAt.Z)
			one[1] = body
			field.Push(one, if away.Magnitude > 0.1 then away else rush.Way, RushTune.ROAR_SHOVE)
		end
	end
	-- A slam throws what it crushed back off the wall. The boss it ran into joins the blow after: it stands its ground.
	if isSlam and #struck > 0 then field.Push(struck, -rush.Way, RushTune.SLAM_SHOVE) end
	local boss = rush.Boss
	if boss and field.IsLiving(boss) then struck[#struck + 1] = boss end
	if #struck == 0 then return end

	local damage = base * BullRushCore.DumpScale(rush.Caught) * (if isSlam then RushTune.SLAM_BONUS else 1)
	field.Damage(rush.CharacterEntity, struck, damage)
	field.Toss(struck, if isSlam then RushTune.SLAM_TOSS else RushTune.DUMP_TOSS)
	field.Slow(struck, RushTune.SLOW_SHARE, RushTune.SLOW_SECONDS)
end

local function stepRush(rush: TRush, now: number)
	local characterEntity = rush.CharacterEntity
	local root = Field.Get().Root(characterEntity)
	if not root then
		abort(rush)
		return
	end
	if rush.DumpAt then
		if now < rush.DumpAt then return end
		-- The roar goes off round the charger where they have skidded to.
		if rush.Cause == BullRushCore.END_TIME then rush.Feet = feetOf(characterEntity, root) end
		deal(rush)
		return
	end

	local speed = follow(rush, root)
	local boss = catch(rush, speed, now)
	carryHeap(rush)
	if boss then
		rush.Boss = boss
		finish(rush, now, BullRushCore.END_BOSS, nil, 0)
		return
	end

	-- Stalled: against something no probe saw, or its client never ran it. Braking is no stall.
	local age, duration, brakeSeconds = now - rush.StartedAt, rush.EndsAt - rush.StartedAt, rush.BrakeSeconds
	local wanted = (rush.Ability.Speed or 0) * BullRushCore.Pace(age, duration, brakeSeconds) * RushTune.STALL_SHARE
	local isBraking = BullRushCore.IsBraking(age, duration, brakeSeconds)
	local isStalled = age > RushTune.START_SECONDS and not isBraking and speed < wanted
	rush.StalledAt = if isStalled then rush.StalledAt or now else nil
	local stalledAt = rush.StalledAt

	-- Looked for a round trip ahead of this side's copy of the charger, which its client is half of that ahead of.
	local trip = roundTrip(rush.Player)
	local wallAt, contact = wallAhead(rush, speed, RushTune.PROBE_SECONDS + trip, 0)
	if wallAt or (stalledAt and now - stalledAt >= RushTune.STALL_SECONDS) then
		finish(rush, now, BullRushCore.END_WALL, wallAt, if wallAt then math.max(contact - trip / 2, 0) else 0)
	elseif now >= rush.EndsAt then
		finish(rush, now, BullRushCore.END_TIME, nil, 0)
	end
end

function BullRush.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local now = Field.Get().Clock()
	local root = caster.Root
	local feet = feetOf(caster.CharacterEntity, root)
	local toAim = Vector3.new(aimPoint.X - feet.X, 0, aimPoint.Z - feet.Z)
	local look = root.CFrame.LookVector
	local way = if toAim.Magnitude > 0.5 then toAim.Unit else Vector3.new(look.X, 0, look.Z).Unit
	local size = Empower.SizeOf(caster.Player, now)
	local halfWidth = BullRushCore.HalfWidth(ability, size)
	rushes[caster.Player] = {
		Player = caster.Player,
		CharacterEntity = caster.CharacterEntity,
		InstanceId = caster.InstanceId,
		Ability = ability,
		Size = size,
		HalfWidth = halfWidth,
		Way = way,
		Feet = feet,
		StartedAt = now,
		EndsAt = now + ability.Duration,
		BrakeSeconds = RushTune.BRAKE_SECONDS,
		StalledAt = nil,
		Heap = {},
		Caught = 0,
		Cause = BullRushCore.END_TIME,
		DumpAt = nil,
		Clump = feet,
		Boss = nil,
		ShockAt = feet,
	}
	ServerNetworkAbilities.BullRushStarted.FireAll(caster.InstanceId, way, ability.Duration, halfWidth, size)
end

-- The slot pressed again: the charge skids to a stop now and roars (BullRushCore.Cut), told to every client.
function BullRush.Recast(caster: Types.TCaster, _: TData.TAbility, _: Vector3)
	local rush = rushes[caster.Player]
	if not rush or rush.DumpAt then return end
	local now = Field.Get().Clock()
	local duration = BullRushCore.Cut(now - rush.StartedAt, rush.EndsAt - rush.StartedAt)
	if not duration then return end
	rush.EndsAt = rush.StartedAt + duration
	rush.BrakeSeconds = RushTune.CUT_BRAKE_SECONDS
	ServerNetworkAbilities.BullRushBraking.FireAll(rush.InstanceId, RushTune.CUT_BRAKE_SECONDS)
end

function BullRush.Step(now: number, _: number, _: number)
	for _, rush in rushes do
		stepRush(rush, now)
	end
end

function BullRush.IsOut(player: Player): boolean
	return rushes[player] ~= nil
end

function BullRush.Clear()
	for _, rush in rushes do
		abort(rush)
	end
end

function BullRush.PlayerLeft(player: Player)
	local rush = rushes[player]
	if rush then abort(rush) end
end

-- The caster's client says its charge meets a wall `seconds` from when it sent that: granted when this side finds one
-- too, as far on as the claim, the round trip and some slack reach at the charge's full speed. It lands when the
-- client gets there: the claim spent half the round trip coming here.
local function wallClaimed(player: Player, seconds: number)
	local rush = rushes[player]
	if not rush or rush.DumpAt or seconds ~= seconds then return end
	local field = Field.Get()
	local root = field.Root(rush.CharacterEntity)
	if not root then return end
	follow(rush, root)
	local claimed = math.clamp(seconds, 0, RushTune.LOOK_MOST)
	local trip = roundTrip(player)
	local reachSeconds = claimed + trip + RushTune.TRUST_SECONDS
	local wallAt = wallAhead(rush, rush.Ability.Speed or 0, reachSeconds, RushTune.TRUST_STUDS)
	if not wallAt then return end
	finish(rush, field.Clock(), BullRushCore.END_WALL, wallAt, math.max(claimed - trip / 2, 0))
end

ClientNetworkAbilities.BullRushWall.On(wallClaimed)

return BullRush :: Types.TKind
