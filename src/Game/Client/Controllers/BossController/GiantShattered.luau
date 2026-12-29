-- The Shattered Giant's and The Core's own moves on this client (two kinds of BossController's Giant, and one code): his two hands,
-- each at its own clip and place (GiantHands), the pull that draws this client's own player to him, his slabs, his light round the
-- prism in his hand, and The Core's ending (GiantEnd). Utils/shatteredShow draws his effects.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeepController = require(script.Parent.Parent.DeepController)
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local MatchController = require(script.Parent.Parent.MatchController)
local TelegraphController = require(script.Parent.Parent.TelegraphController)
local coreGiantFx = require(script.Parent.Parent.Parent.Utils.coreGiantFx)
local coreGiantPool = require(script.Parent.Parent.Parent.Utils.coreGiantPool)
local coreGiantShow = require(script.Parent.Parent.Parent.Utils.coreGiantShow)
local coreLava = require(script.Parent.Parent.Parent.Utils.coreLava)
local deepPrism = require(script.Parent.Parent.Parent.Utils.deepPrism)
local giantSounds = require(script.Parent.Parent.Parent.Utils.giantSounds)
local shatteredBeats = require(script.Parent.Parent.Parent.Utils.shatteredBeats)
local redQueenHaul = require(script.Parent.Parent.Parent.Utils.redQueenHaul)
local shatteredShow = require(script.Parent.Parent.Parent.Utils.shatteredShow)
local shatteredTorn = require(script.Parent.Parent.Parent.Utils.shatteredTorn)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local GiantEnd = require(script.Parent.GiantEnd)
local GiantHands = require(script.Parent.GiantHands)
local GiantTypes = require(script.Parent.GiantTypes)
local Types = require(script.Parent.Types)

type TGiant = GiantTypes.TGiant
type TBoss = Types.TBoss
type TApi = Types.TApi
type TSide = GiantHands.TSide

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local LEFT, RIGHT = "L" :: TSide, "R" :: TSide
local SIDES: { TSide } = table.freeze({ LEFT, RIGHT })

local HUNT = GiantCore.Shattered.Hunt
local LOCK = GiantCore.Shattered.Lock
local PULL = GiantCore.Shattered.Pull
local PRISM = GiantCore.Molten.Prism

local Tune = table.freeze({
	-- The Lock's ring as a warning of this client's own: the server tells its gaps alone.
	LOCK_WARNING = -80,
	LOCK_OTHER = -81,
	LOCK_CONE = 120,
	-- Nobody this far over or under him is pulled.
	LEVEL = 14,
	-- The middle of him over his Root.
	CHEST = 20,
	-- A slab that stands lands within this of where it was aimed.
	SLAB_NEAR = 6,
	-- What is left of the prism as its body's state has it, for its cracks.
	PRISM_CRACKED = 0.6,
	PRISM_BREAKING = 0.3,
})

-- The holes in the maps' roofs, for the sky after The Core's end.
local ROOFS: { [string]: GiantEnd.TRoof } = table.freeze({
	SpiderCave = table.freeze({ At = Vector3.new(14.6, 74, -26), Radius = 10 }),
}) :: any

-- One of the two stands at a time: this is his.
local isCore = false
local pool: coreGiantPool.TPool? = nil
local ground: () -> CFrame = function()
	return CFrame.identity
end
local slabs = 3
local pull: { Till: number, Reach: number, Speed: number }? = nil
-- The enemies' clock the Lock's warning lands at.
local lockLandsAt = 0
-- He is gone with no kill told of yet: nothing of his stays past this frame.
local isGone = false
-- The bodies that are his, by what they are: a hand's id by side, and the crack each shows; the prism; a standing slab's number.
local handIds: { [string]: number } = {}
local cracks: { [string]: number } = {}
local prismId, prismState = 0, 0
local slabIds: { [number]: number } = {}
-- Where each slab that will stand comes down.
local drops: { [number]: Vector3 } = {}
-- What each slab on its way down has still to say.
local landings: { [number]: { any } } = {}
-- The enemies' clock his body's clip ends at: he idles from there on, and a piece of The Core slips each time round.
local busyTill = 0
local idledAt = 0

-- ============================== His hands ==============================

local function sideOf(index: number): (TSide, number)
	return if index > GiantCore.HAND_RIGHT_CLIP then RIGHT else LEFT, index % GiantCore.HAND_RIGHT_CLIP
end

-- Both at once, from his Root's place, as his body begins a clip that has them in it.
local function both(name: string)
	for _, side in SIDES do
		GiantHands.Play(side, name)
		shatteredShow.Play(side, name)
	end
end

local function onHandClip(index: number, to: Vector3, yaw: number, since: number)
	local side, number = sideOf(index)
	local name = GiantCore.HandClips[number]
	if not name then return end
	local radius = HUNT.Radius
	if name == "SmallFist" then
		name, radius = "HuntFist", HUNT.SmallRadius
	end
	local place = CFrame.new(to) * CFrame.Angles(0, yaw, 0)
	GiantHands.Play(side, name, since, place)
	shatteredShow.Play(side, name, { Mark = place, Radius = radius, Count = slabs }, 1, since)
	-- A clap is both hands' and one sound: the left one's.
	giantSounds.Hand(side, if name == "Clap" and side == RIGHT then "" else name, since, to)
end

-- ============================== The pull ==============================

-- This client's own player drawn to him by this frame's share: a body is moved by its own client alone.
local function stepPull(root: Vector3, dt: number)
	local going = pull
	if not going then return end
	if TimeCore.EnemyClock >= going.Till then
		pull = nil
		return
	end
	if dt <= 0 then return end
	local character = getCharacterEntityFromPlayer(Players.LocalPlayer)
	local body = if character then World:get(character, Components.HumanoidRootPart) else nil
	-- A scene, a pod or a machine has them, or they lie there.
	if not character or not body or body.Anchored then return end
	if (World:get(character, Components.CurrentHealth) or 0) <= 0 then return end
	local at = body.Position
	local way = (root - at) * FLAT
	local far = way.Magnitude
	if far > going.Reach or far <= PULL.Nearest or math.abs(at.Y - root.Y) > Tune.LEVEL then return end
	local move, lift = redQueenHaul.RoomFor(at, way / far, math.min(going.Speed * dt, far - PULL.Nearest))
	-- Up a rise as it comes to it, not in one frame.
	if move > 0 then
		body.CFrame += way / far * move + UP * math.min(lift, move * 1.5)
	end
end

-- ============================== The Lock's ring ==============================

local function warnLock(at: Vector3, seconds: number)
	local now = TimeCore.EnemyClock
	if now < lockLandsAt or seconds <= 0 then return end
	lockLandsAt = now + seconds
	TelegraphController.Show(Tune.LOCK_WARNING, ETelegraphs.Circle, at, 0, LOCK.Reach, 0, seconds, 0, true, false)
end

-- Its gaps are told, one along `yaw` and one opposite: what strikes is what lies between them.
local function warnGaps(at: Vector3, yaw: number, seconds: number)
	if seconds <= 0 then return end
	local landsAt = TimeCore.EnemyClock + seconds
	lockLandsAt = landsAt
	local function show(id: number, middle: number)
		local left = landsAt - TimeCore.EnemyClock
		if lockLandsAt ~= landsAt or left <= 0 then return end
		TelegraphController.Show(id, ETelegraphs.Cone, at, middle, LOCK.Reach, Tune.LOCK_CONE, left, 0, true, false)
	end
	show(Tune.LOCK_WARNING, yaw + math.pi * 0.5)
	-- Each is hundreds of pieces over broken ground: never both in one frame. Broken off meanwhile, it does not come.
	task.delay(0, show, Tune.LOCK_OTHER, yaw + math.pi * 1.5)
end

local function endLockWarning()
	if TimeCore.EnemyClock < lockLandsAt then
		TelegraphController.End(Tune.LOCK_WARNING)
		TelegraphController.End(Tune.LOCK_OTHER)
	end
	lockLandsAt = 0
end

-- ============================== The bodies that are his ==============================

local function onHandState(side: TSide, state: number)
	local crack = if bit32.band(state, PRISM.Breaking) > 0
		then 2
		elseif bit32.band(state, PRISM.Cracked) > 0 then 1
		else 0
	local was = cracks[side] or 0
	if crack == was then return end
	cracks[side] = crack
	shatteredShow.Crack(side, crack)
	-- It starts where it hangs; in a move it goes on with that.
	if crack <= was then return end
	local palm = GiantHands.Bone(side, "Palm")
	if palm then giantSounds.At(`HandCracks{crack}`, palm.Position, 0) end
	if GiantHands.ClipOf(side) ~= "HandIdle" then return end
	GiantHands.Play(side, "HandHurt")
	giantSounds.Hand(side, "HandHurt", 0)
end

local function onPrismState(id: number, state: number)
	if id == prismId and state == prismState then return end
	prismId, prismState = id, state
	if bit32.band(state, PRISM.Breaking) > 0 then
		shatteredShow.PrismHurt(Tune.PRISM_BREAKING)
	elseif bit32.band(state, PRISM.Cracked) > 0 then
		shatteredShow.PrismHurt(Tune.PRISM_CRACKED)
	end
end

local function onSlabBody(id: number)
	if slabIds[id] then return end
	local at = EnemiesController.GetPosition(id)
	if not at then return end
	local best, nearest = 0, Tune.SLAB_NEAR
	for number, spot in drops do
		local off = ((spot - at) * FLAT).Magnitude
		if off < nearest then
			best, nearest = number, off
		end
	end
	slabIds[id] = best
end

local function stepBodies()
	for id, dataId in EnemiesController.GiantParts do
		local state = EnemiesController.BossStates[id] or 0
		if dataId == EEnemiesIds.GiantHand then
			local side = if bit32.band(state, 1) == 1 then RIGHT else LEFT
			handIds[side] = id
			onHandState(side, state)
		elseif dataId == EEnemiesIds.GiantPrism then
			onPrismState(id, state)
		elseif dataId == EEnemiesIds.GiantSlab then
			onSlabBody(id)
		end
	end
	for _, side in SIDES do
		if GiantHands.ClipOf(side) ~= "Wake" then continue end
		local id = handIds[side]
		local at = if id then EnemiesController.GetPosition(id) else nil
		local seen = if at then shatteredShow.Wake(side, at) else nil
		if seen then GiantHands.Put(side, seen * CFrame.Angles(0, math.pi, 0)) end
	end
end

-- Slab `number` is broken, wherever it is by now.
local function breakSlab(number: number)
	for _, call in landings[number] or {} do
		giantSounds.Drop(call)
	end
	landings[number] = nil
	local at = shatteredTorn.Place(number)
	if at then giantSounds.At("SlabBreaks", at.Position, 0) end
	shatteredShow.SlabGone(number)
end

EnemiesController.OnEnemyDamaged:Connect(function(instanceId: number)
	for _, side in SIDES do
		if handIds[side] == instanceId then GiantHands.Hit(side) end
	end
end)

EnemiesController.OnEnemyKilled:Connect(function(instanceId: number)
	if instanceId == prismId then
		prismId = 0
		local palm = GiantHands.Bone(LEFT, "Palm")
		if palm then giantSounds.At("PrismBreaks", palm.Position, 0) end
		giantSounds.LetGo(LEFT)
		shatteredShow.PrismGone()
		return
	end
	local slab = slabIds[instanceId]
	if not slab then return end
	slabIds[instanceId] = nil
	if slab > 0 then breakSlab(slab) end
end)

-- The Core at rest: one of his pieces slips and is yanked back, once each time his idle clip goes round.
local function stepSlip(id: number, root: Vector3)
	local idle = EnemiesController.GetTrack(id, "Idle")
	if not idle or not idle.IsPlaying then return end
	local at, was = idle.TimePosition, idledAt
	idledAt = at
	local slips = shatteredBeats.CoreIdle.Slip
	if was >= slips or at < slips or at - was > 1 or TimeCore.EnemyClock < busyTill then return end
	giantSounds.At("PieceSlips", root + UP * Tune.CHEST, shatteredBeats.CoreIdle.Yank - at)
end

-- ============================== The two kinds ==============================

local function reset()
	slabs, pull, isGone = 3, nil, false
	prismId, prismState = 0, 0
	table.clear(handIds)
	table.clear(cracks)
	table.clear(slabIds)
	table.clear(drops)
	table.clear(landings)
	busyTill, idledAt = 0, 0
	endLockWarning()
end

local function takeHands()
	GiantHands.Own(isCore, ground, function(side: TSide)
		shatteredShow.Dive(side)
	end)
end

local hasPrisms = false

-- The stones his prism is drawn by, as the Molten Giant's.
local function makePrisms()
	if hasPrisms then return end
	hasPrisms = true
	local models = ReplicatedStorage.Models:FindFirstChild("CoreGiant")
	local whole = if models then models:FindFirstChild("PrismWhole") else nil
	if not models or not whole or not whole:IsA("BasePart") then return end
	local pieces: { BasePart } = {}
	for _, stone in models:GetChildren() do
		local name = stone.Name
		if not stone:IsA("BasePart") or string.sub(name, 1, 5) ~= "Prism" then continue end
		if name ~= "PrismWhole" and name ~= "PrismCracked" and name ~= "PrismBlazing" then
			table.insert(pieces, stone)
		end
	end
	deepPrism.Make({
		Whole = whole,
		Cracked = models:FindFirstChild("PrismCracked") :: BasePart?,
		Blazing = models:FindFirstChild("PrismBlazing") :: BasePart?,
		Pieces = pieces,
	})
end

local function newKind(name: string, core: boolean): GiantTypes.TKind
	local kind = {
		Name = name,
		Rise = if core then GiantCore.Core.Rise.Length else GiantCore.Shattered.Rise.Length,
		Death = if core then GiantCore.Core.End.Length else GiantCore.Shattered.Death.Length,
		-- The Core goes dark part by part in his end; the Shattered Giant only shuts his eyes.
		Looks = if core
			then table.freeze({ Body = { "Bone" }, Crystal = { "Crystal" }, Heart = { "Heart" }, Eyes = { "Eyes" } })
			else table.freeze({ Eyes = { "Eyes" } }),
		Glass = table.freeze({}),
		Loop = nil,
	}

	function kind.Host(host: coreGiantShow.THost, at: coreGiantPool.TPool)
		isCore, pool, ground = core, at, host.Ground
		reset()
		takeHands()
		shatteredShow.SetHost({
			Bone = host.Bone,
			Hand = function(side: string, bone: string): CFrame?
				return GiantHands.Bone(side :: TSide, bone)
			end,
			Ground = host.Ground,
			OnLook = function(part: string, isLit: boolean)
				host.OnLook(part, isLit)
				GiantHands.SetLook(part, isLit)
			end,
			Cool = (host :: any).Cool,
			Roof = ROOFS[MatchController.MapName],
		}, at, core)
	end

	function kind.Play(clip: string, pace: number?, order: any?)
		if clip == "Rise" then
			both(if core then "CoreRiseHands" else "RiseHands")
			shatteredShow.Play("Body", if core then "CoreRise" else "Rise")
			return
		elseif clip == "Death" then
			isGone = false
			pull = nil
			endLockWarning()
			shatteredShow.BreakOff()
			both(if core then "EndHands" else "DeathHands")
			shatteredShow.Play("Body", if core then "End" else "Death")
			if core then GiantEnd.Begin(ground(), ROOFS[MatchController.MapName]) end
			return
		end
		shatteredShow.Play("Body", clip, order, pace)
		local beats = (shatteredBeats :: { [string]: any })[clip]
		busyTill = if beats then TimeCore.EnemyClock + beats.Length / (pace or 1) else 0
	end

	-- A hand's bone by its side ("PalmL"), and the strip it tears out: with a tide up nothing is torn, his claws come up on platforms.
	function kind.Where(_: TGiant, where: string): (Vector3 | false)?
		local what = string.sub(where, 1, 4)
		if what == "Torn" and DeepController.Platforms() then return false end
		if what ~= "Palm" and what ~= "Torn" then return nil end
		local palm = GiantHands.Bone((if string.sub(where, 5) == "R" then RIGHT else LEFT) :: TSide, "Palm")
		return if palm then palm.Position else false
	end

	function kind.OnWell(_: TGiant, _: number, to: Vector3?)
		if to then giantSounds.At("Well", to, 0) end
	end

	function kind.Stand()
		shatteredShow.Stand()
		both("HandIdle")
	end

	function kind.Step(dt: number)
		if isGone then
			-- Taken away and not killed: his hands go with him.
			isGone = false
			reset()
			GiantHands.Clear()
			shatteredShow.Clear()
		end
		GiantHands.Step(dt)
		local scale = TimeCore.TimeScale * TimeCore.EnemyTimeScale
		-- An entrance runs while the match is held.
		shatteredShow.Step(dt, if scale > 0 or dt <= 0 then scale else 1)
		coreGiantShow.Step(dt)
		if core then GiantEnd.Step() end
	end

	function kind.Clear()
		reset()
		if core then GiantEnd.Stop() end
		GiantHands.Clear()
		shatteredShow.Clear()
		coreGiantShow.Clear()
		local lying = pool
		pool = nil
		-- His end put the pool out.
		if lying then coreLava.Quiet(lying.At.X, lying.At.Z, lying.Radius, false) end
	end

	function kind.Gone()
		isGone = true
	end

	function kind.Warm(): boolean
		if core then GiantEnd.Warm() end
		makePrisms()
		return GiantHands.Warm(core) and coreGiantFx.Warm() and shatteredShow.Warm(core)
	end

	function kind.Attack(
		_: TApi,
		_: TBoss,
		giant: TGiant,
		clip: string,
		_: Vector3,
		_: Vector3,
		_: number,
		tempo: number,
		_: any
	)
		if clip == "Lock" then warnLock(giant.Root, LOCK.Slam * tempo) end
	end

	function kind.Move(
		api: TApi,
		boss: TBoss,
		giant: TGiant,
		move: number,
		index: number,
		from: Vector3,
		to: Vector3,
		value: number,
		tempo: number
	)
		if move == EBossMoves.HandClip then
			onHandClip(index, to, value, tempo)
		elseif move == EBossMoves.HandCarry then
			local side = if index == 1 then LEFT else RIGHT
			local place = CFrame.new(to) * CFrame.Angles(0, value, 0)
			GiantHands.Carry(side, place, tempo)
			shatteredShow.HandCarry(side, place)
		elseif move == EBossMoves.PullIn then
			pull = { Till = TimeCore.EnemyClock + value, Reach = index, Speed = tempo }
		elseif move == EBossMoves.GapRing then
			warnGaps(giant.Root, value, tempo)
			shatteredShow.GapRing(value, tempo)
		elseif move == EBossMoves.SlabsOver then
			slabs = index
		elseif move == EBossMoves.SlabGone then
			breakSlab(index)
		elseif move == EBossMoves.GiantThrow then
			local number = index % GiantCore.SLAB_STANDS
			local stands = index > GiantCore.SLAB_STANDS
			drops[number] = nil
			if stands then drops[number] = to end
			shatteredShow.Slab(number, to, value, if stands then GiantCore.Core.Slab.Seconds else nil)
			landings[number] = { giantSounds.At("SlabFalls", to, value), giantSounds.At("SlabLands", to, value) }
		elseif move == EBossMoves.GiantWell then
			giantSounds.At("BurstTold", to, value)
			giantSounds.At("Well", to, value)
			api.Schedule(boss, TimeCore.EnemyClock + value, function()
				coreGiantShow.Burst({ { At = to, Radius = tempo } })
			end)
		elseif move == EBossMoves.LightRound then
			shatteredShow.LightRound(from, value, if index % 2 == 1 then 1 else -1, index > 2, tempo)
		elseif move == EBossMoves.BreakOff then
			pull = nil
			endLockWarning()
			shatteredShow.BreakOff()
		end
	end

	function kind.StepBody(_: TApi, boss: TBoss, giant: TGiant, dt: number)
		stepBodies()
		if core then stepSlip(boss.InstanceId, giant.Root) end
		stepPull(giant.Root, dt)
	end

	return kind :: any
end

return table.freeze({ Shattered = newKind("Shattered", false), Core = newKind("Core", true) })
