-- The shards a kill drops for this player, flown in the world (VFX.md 112): each its type's model (shardPieces) popping
-- out of the body, hanging, let go and pulled in by coinFlight's magnet. The match's MutationController throws them and
-- counts each landing on its chip; Assets/effects/shards films this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ObjectPooler = require(ReplicatedStorage.GlobalShared.Utils.ObjectPooler)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local CoinFlight = require(script.Parent.coinFlight)
local shardPieces = require(script.Parent.shardPieces)

local shardDrops = {}

-- A shard's flight from its kill into the player (UI.md 5j's recipe, as a kill's coins fly: VFX.md 16): thrown up out of
-- the body and away from them against drag, hanging there spinning on its own axis, winding up and twinkling as it is
-- let go, then pulled in by coinFlight's magnet, tumbling. Its landing has nothing of its own: the trail, the chip's
-- tick and its sound are the arrival. Studs and seconds.
local Flight = table.freeze({
	-- At most this many in the air; one past it lands at once.
	MAX = 24,
	-- Born this high over where the body died (its chest), thrown this far up and out, give or take a share, over
	-- THROW_ARC radians away from the player (all round when they stand on it).
	LIFT = 2,
	UP = 2.8,
	OUT = 2.6,
	JITTER = 0.25,
	THROW_ARC = 3,
	-- 1 - e^(-DRAG t) of its throw: half of it in 0.1 s. Hanging, it bobs this high this fast.
	DRAG = 7,
	BOB = 0.18,
	BOB_RATE = 5,
	-- How long it hangs before its pull; shards dropped together hang on gaps that close (the first at HANG, the last
	-- SPREAD later), so a blast's shards come in as a rattle speeding up. A boss's is thrown BIG_UP times as high and
	-- hangs BIG_HANG longer: it is the prize of the fight.
	HANG = 0.55,
	SPREAD = 0.5,
	BIG_UP = 1.3,
	BIG_HANG = 0.35,
	-- Its spin about its own axis, upright and leaning LEAN radians: thrown at SPIN, slowing to IDLE as it hangs, and
	-- wound up to WIND over the last WIND_SECONDS before it is let go (radians a second).
	LEAN = 0.32,
	SPIN = 22,
	IDLE = 3.5,
	SPIN_DECAY = 5,
	WIND = 26,
	WIND_SECONDS = 0.16,
	-- Pulled, it tumbles faster the faster it flies.
	TUMBLE = 7,
	TUMBLE_PER_STUD = 0.25,
	-- A landed shard is hidden and kept this long, so its trail fades where it was.
	RETIRE = 0.25,
})
-- In first person the chest is a stud under the eye: a shard comes in past the side of the view, as a coin does.
local FIRST_PERSON = table.freeze({ DISTANCE = 1.5, SIDE = 2.2, BACK = 0.6 })
local CHEST_UP = Vector3.new(0, 1, 0)
local LEANED = CFrame.Angles(0, 0, Flight.LEAN)

export type TDrop = { Type: number, At: Vector3 }

-- A shard in the air: its type, its part, where it was born and thrown, its clocks (match seconds since its throw),
-- its spin and its pull once it is let go.
type TShard = {
	Type: number,
	Part: BasePart,
	From: Vector3,
	Throw: Vector3,
	Age: number,
	HangSeconds: number,
	Turn: number,
	Spin: number,
	Side: number,
	Rotation: CFrame,
	Flight: CoinFlight.TFlight?,
	-- How near the eye it starts to fade, and how see-through it was last written (nearView).
	Reach: number,
	Faded: number,
}
local shards: { TShard } = table.create(Flight.MAX)
local retired: { { Type: number, Part: BasePart, Faded: number, ReturnAt: number } } = {}
local pools: { [number]: ObjectPooler.ObjectPoolerAPI<BasePart> } = {}
local flightRandom = Random.new()
local moveParts: { BasePart } = table.create(Flight.MAX)
local moveCFrames: { CFrame } = table.create(Flight.MAX)
local TemporalFolder = Workspace:WaitForChild("Temporal")

-- A type's pool, made on its first drop (its template built then).
local function poolOf(shardId: number): ObjectPooler.ObjectPoolerAPI<BasePart>
	local pool = pools[shardId]
	if not pool then
		pool = ObjectPooler.new(shardPieces.Template(shardId), 2, 2, ObjectPooler.ReturnCF, TemporalFolder)
		pools[shardId] = pool
	end

	return pool
end

-- Hidden where it landed and kept a trail's lifetime before it goes back to its pool.
local function retireShard(index: number, now: number)
	local shard = shards[index]
	shardPieces.Light(shard.Part, false)
	shard.Part.Transparency = 1
	retired[#retired + 1] =
		{ Type = shard.Type, Part = shard.Part, Faded = shard.Faded, ReturnAt = now + Flight.RETIRE }
	local last = #shards
	shards[index] = shards[last]
	shards[last] = nil
end

local function returnRetired(now: number)
	for i = #retired, 1, -1 do
		local entry = retired[i]
		if now < entry.ReturnAt then continue end
		entry.Part.Transparency = 0
		if entry.Faded > 0 then nearView.Write(entry.Part, 0) end
		poolOf(entry.Type):Return(entry.Part)
		retired[i] = retired[#retired]
		retired[#retired] = nil
	end
end

-- Throws `drops` in their order, each its type's shard out of the body that died at `At`, hanging on a gap that closes
-- on the one before. `root`: the player's body to fly into; nil (no body, flights switched off) or past the cap, `land`
-- is called for it at once.
function shardDrops.Throw(drops: { TDrop }, root: BasePart?, land: (shardId: number) -> ())
	local count = #drops
	for i, drop in drops do
		local kind = DataCore.Shards.ById[drop.Type]
		if not kind or not root or #shards >= Flight.MAX then
			land(drop.Type)
			continue
		end

		local from = drop.At + Vector3.new(0, Flight.LIFT, 0)
		local toward = root.Position - drop.At
		local isAside = Vector3.new(toward.X, 0, toward.Z).Magnitude > 1
		local arc = if isAside then Flight.THROW_ARC else 2 * math.pi
		local center = if isAside then math.atan2(-toward.Z, -toward.X) else flightRandom:NextNumber(0, 2 * math.pi)
		local angle = center + flightRandom:NextNumber(-0.5, 0.5) * arc
		local out = Flight.OUT * (1 + flightRandom:NextNumber(-Flight.JITTER, Flight.JITTER))
		local up = Flight.UP * (1 + flightRandom:NextNumber(-Flight.JITTER, Flight.JITTER))
		local order = if count > 1 then (i - 1) / (count - 1) else 0
		local isBig = shardPieces.IsBig(drop.Type)
		local part = poolOf(drop.Type):Get()
		part.CFrame = CFrame.new(from)
		local across = Workspace.CurrentCamera.CFrame:PointToObjectSpace(from).X
		shards[#shards + 1] = {
			Type = drop.Type,
			Part = part,
			From = from,
			Throw = Vector3.new(
				math.cos(angle) * out,
				up * (if isBig then Flight.BIG_UP else 1),
				math.sin(angle) * out
			),
			Age = 0,
			HangSeconds = Flight.HANG + Flight.SPREAD * order ^ 0.8 + (if isBig then Flight.BIG_HANG else 0),
			Turn = flightRandom:NextNumber(0, 2 * math.pi),
			Spin = if flightRandom:NextNumber() < 0.5 then 1 else -1,
			Side = if math.abs(across) > 0.5 then math.sign(across) else 1,
			Rotation = CFrame.identity,
			Flight = nil,
			Reach = nearView.Reach(part.Size.Magnitude),
			Faded = 0,
		}
		-- Switched on only once placed: on at the parking spot, the trails would draw a ribbon from there.
		shardPieces.Light(part, true)
		shardPieces.Pop(drop.Type, from)
	end
end

-- Where a hanging shard is `age` seconds after its throw, and how fast it is turning about its own axis.
local function hangFrame(shard: TShard, age: number): (Vector3, number)
	local thrown = 1 - math.exp(-Flight.DRAG * age)
	local bob = math.sin(age * Flight.BOB_RATE) * Flight.BOB * thrown
	local spin = Flight.IDLE + (Flight.SPIN - Flight.IDLE) * math.exp(-Flight.SPIN_DECAY * age)
	local windFrom = shard.HangSeconds - Flight.WIND_SECONDS
	if age > windFrom then
		local wound = (age - windFrom) / Flight.WIND_SECONDS
		spin += (Flight.WIND - spin) * wound * wound
	end
	return shard.From + shard.Throw * thrown + Vector3.new(0, bob, 0), spin
end

-- Moves every shard in the air by `dt` (match seconds) toward `root`; `land` is called for each that is in. With no
-- `root` (no body, flights switched off) every one is in at once.
function shardDrops.Step(dt: number, root: BasePart?, land: (shardId: number) -> ())
	scaledEmitters.Set(shardPieces.Bursts, TimeCore.TimeScale)
	local now = os.clock()
	if #retired > 0 then returnRetired(now) end
	if #shards == 0 then return end
	if not root then
		for index = #shards, 1, -1 do
			land(shards[index].Type)
			retireShard(index, now)
		end
		return
	end

	local camera = Workspace.CurrentCamera
	local isFirstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < FIRST_PERSON.DISTANCE
	local target = root.Position + CHEST_UP
	local aside = camera.CFrame.RightVector * FIRST_PERSON.SIDE
	local behind = camera.CFrame.LookVector * -FIRST_PERSON.BACK
	local eye = nearView.Eye()
	local moved = 0
	table.clear(moveParts)
	table.clear(moveCFrames)

	for index = #shards, 1, -1 do
		local shard = shards[index]
		shard.Age += dt
		local flight = shard.Flight
		local cframe: CFrame
		if not flight then
			local at, spin = hangFrame(shard, shard.Age)
			shard.Turn += spin * shard.Spin * dt
			local pose = CFrame.Angles(0, shard.Turn, 0) * LEANED
			if shard.Age >= shard.HangSeconds then
				-- Let go: its pull starts from standing, carrying on the way it was thrown, turned as the hang left it.
				local flat = Vector3.new(shard.Throw.X, 0, shard.Throw.Z)
				shard.Flight = CoinFlight.New(at, flat.Unit * 0.01, 0)
				shard.Rotation = pose
				shard.Turn = 0
				shardPieces.Twinkle(shard.Part, at)
			end
			cframe = CFrame.new(at) * pose
		else
			local aim = if isFirstPerson then target + aside * shard.Side + behind else target
			if CoinFlight.Step(flight, aim, dt) then
				land(shard.Type)
				retireShard(index, now)
				continue
			end
			shard.Turn += (Flight.TUMBLE + flight.Velocity.Magnitude * Flight.TUMBLE_PER_STUD) * dt
			local turn = shard.Turn
			cframe = CFrame.new(flight.Position) * CFrame.Angles(turn, turn * 0.7, turn * 0.4) * shard.Rotation
		end
		local away = (cframe.Position - eye).Magnitude
		if away < shard.Reach or shard.Faded > 0 then
			shard.Faded = nearView.Fade(shard.Part, shard.Faded, away, shard.Reach)
		end
		moved += 1
		moveParts[moved] = shard.Part
		moveCFrames[moved] = cframe
	end

	if moved > 0 then Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged) end
end

return shardDrops
