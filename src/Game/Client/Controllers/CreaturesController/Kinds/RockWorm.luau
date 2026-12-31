-- The Rock Worm as this client draws it: out of sight while it hunts under the floor, only the ridge it pushes up seen
-- (the server's legs of its way, told to everybody: nobody holds a body down there), then the burst, its hole, its blows
-- the rocks it throws, and its way back down. What each breaks is wormFx's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local lobbedBlock = require(script.Parent.Parent.Parent.Parent.Utils.lobbedBlock)
local loopCue = require(script.Parent.Parent.Parent.Parent.Utils.loopCue)
local wormFx = require(script.Parent.Parent.Parent.Parent.Utils.wormFx)
local Types = require(script.Parent.Parent.Types)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local wormTune = require(ReplicatedStorage.Shared.Utils.wormTune)
local RockWormData = require(ReplicatedStorage.Data.Enemies.RockWorm)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local FLAT = Vector3.new(1, 0, 1)
local THROW = RockWormData.Attacks[wormTune.THROW]
-- When in its wind-up the rock leaves its jaws.
local LETS_GO_AT = THROW.Delay * (THROW.ThrowShare :: number)

local Tune = table.freeze({
	-- A step of its ridge every this many studs, drawn this near the camera's focus.
	RIDGE_STEP = 3.2,
	RIDGE_SEEN = 110,
	-- Behind the server by more than this (seconds of its way not drawn yet), it is drawn catching up.
	BEHIND = 0.35,
	-- A trail told of no more is forgotten after this.
	TRAIL_KEPT = 2.5,
	-- The nearest one is heard and felt from this near.
	HEARD = 70,
	FELT = 18,
	RUMBLE_EVERY = 0.13,
	-- Its throat breathes and its body sheds crumbs this often as it hauls back, from this share of the wind-up on.
	HAUL_EVERY = 0.07,
	HAUL_FROM = 0.3,
	HAUL_TO = 0.86,
	-- The heaves of its Strike before the one that frees it, seconds into it.
	TUGS = table.freeze({ 1.2, 1.45 }),
	CHIP_EVERY = 0.07,
	-- Its Burrow clip's pulls.
	PULLS = table.freeze({ 0.05, 0.33, 0.58 }),
	-- Its Death clip's landings: when, and how hard.
	DEATH_BEATS = table.freeze({
		table.freeze({ 1.3, 0.8 }),
		table.freeze({ 1.38, 1 }),
		table.freeze({ 1.62, 0.5 }),
	}),
	-- A dead one's hole stays under it until it has sunk; one blown apart leaves it a moment.
	DEATH_SHUTS = 3.6,
	GONE_SHUTS = 0.5,
	-- The rock it throws: up in its jaws this long before it lets go, this far down its head's bone (its foot's place and this
	-- high while its clips do not play).
	HELD_FOR = 0.5,
	MOUTH = 2.4,
	MOUTH_UP = 8,
})
-- The rock itself, on its arc.
local ROCK = lobbedBlock.NewLook(2.8, creatureFx.COLORS.ROCK, 7, 1.5)

type TLeg = { From: Vector3, To: Vector3, Seconds: number, At: number }
type TTrail = { Legs: { TLeg }, Head: Vector3, Walked: number, Steps: number, QuietFor: number }
type TWorm = {
	Hole: wormFx.TWormHole?,
	-- Counts its moves, so what one owes is dropped once another has begun or it is gone.
	Move: number,
	-- The move it is hauling back for: its wind-up's end on this clock, and how long it is.
	BlowAt: number,
	Windup: number,
	NextHaul: number,
	IsStuck: boolean,
	NextChip: number,
	-- The throw it is in: where to, when it lets go, and the rock in its jaws.
	Throw: TThrow?,
}
type TThrow = { To: Vector3, LeavesAt: number, Rock: Part? }

local worms: { [number]: TWorm } = {}
local trails: { [number]: TTrail } = {}
-- Rocks in the air: they land whatever becomes of who threw them.
local lobs: { lobbedBlock.TLob } = {}
local trailLoop = loopCue.New()
local clock = 0
local nextRumble = 0

local function setPieces(id: number, isStuck: boolean)
	local entity = EnemyWorldRef:Search(id)
	if entity then setAimPieces(entity, if isStuck then wormTune.STUCK else nil) end
end

-- Out of sight at once; under the floor it is sent no more places, so EnemiesController parks it (its clips stopped, out of
-- every aim) a second later. Up again it is a new arrival, with neither.
local function hide(id: number)
	EnemiesController.Hide(id, true)
	EnemiesController.Hush(id, true)
end

local function footOf(id: number): (Vector3?, Vector3)
	local ground = EnemiesController.GetCFrame(id)
	if not ground then return nil, Vector3.zAxis end
	local ahead = ground.ZVector * FLAT
	return ground.Position, if ahead.Magnitude > 1e-3 then ahead.Unit else Vector3.zAxis
end

-- `run` `seconds` from now if worm `id` is still in the move it is in now.
local function later(id: number, seconds: number, run: (worm: TWorm) -> ())
	local worm = worms[id]
	if not worm then return end
	local move = worm.Move
	creatureFx.Later(seconds, function()
		if worms[id] == worm and worm.Move == move then run(worm) end
	end)
end

-- Where its jaws are in the floor.
local function biteOf(id: number): (Vector3?, Vector3?)
	local foot, ahead = footOf(id)
	if not foot then return nil, nil end
	return foot + ahead * wormTune.BITE_AHEAD, foot
end

local function strike(id: number, delay: number)
	later(id, delay, function(worm)
		worm.IsStuck = true
		setPieces(id, true)
		local bite, foot = biteOf(id)
		if bite and foot then wormFx.Bite(bite, foot) end
	end)
	for _, at in Tune.TUGS do
		later(id, at, function()
			local bite = biteOf(id)
			if bite then wormFx.Tug(bite) end
		end)
	end
	later(id, wormTune.TEARS_AT, function(worm)
		worm.IsStuck = false
		setPieces(id, false)
		local bite, foot = biteOf(id)
		if not bite or not foot then return end
		EnemiesController.Say(id, "TearOut", bite)
		wormFx.Tear(bite, foot)
	end)
end

local function lunge(id: number, delay: number)
	later(id, delay, function()
		local head = EnemiesController.BoneOf(id, "Head")
		local foot = footOf(id)
		if head and foot then wormFx.Snap(head, foot) end
	end)
end

-- The rock it has not let go of yet, dropped.
local function dropThrow(worm: TWorm)
	local throw = worm.Throw
	worm.Throw = nil
	if throw and throw.Rock then lobbedBlock.Give(ROCK, throw.Rock) end
end

local function mouthOf(id: number): CFrame?
	local head = EnemiesController.BoneOf(id, "Head")
	if head then return head * CFrame.new(0, Tune.MOUTH, 0) end
	local foot = footOf(id)
	return if foot then CFrame.new(foot + Vector3.yAxis * Tune.MOUTH_UP) else nil
end

-- The rock in its jaws, and off out of them.
local function stepThrow(id: number, worm: TWorm, throw: TThrow)
	if clock < throw.LeavesAt - Tune.HELD_FOR then return end
	local mouth = mouthOf(id)
	if not mouth then
		dropThrow(worm)
		return
	end
	local rock = throw.Rock or lobbedBlock.Take(ROCK, mouth)
	throw.Rock = rock
	rock.CFrame = mouth
	if clock < throw.LeavesAt then return end
	worm.Throw = nil
	table.insert(lobs, lobbedBlock.Throw(ROCK, rock, throw.To, throw.LeavesAt, THROW.Delay - LETS_GO_AT, 0))
	creatureFx.Burst("Gravel", 5, mouth.Position)
end

local function stepLobs()
	for i = #lobs, 1, -1 do
		local lob = lobs[i]
		local _, isDone = lobbedBlock.Step(lob, clock)
		if not isDone then continue end
		table.remove(lobs, i)
		lobbedBlock.Give(ROCK, lob.Part)
		wormFx.RockLands(lob.To)
	end
end

-- Its way along its legs this frame: a step of the ridge every RIDGE_STEP studs of it.
local function walkTrail(trail: TTrail, dt: number, focus: Vector3)
	local owed = 0
	for _, leg in trail.Legs do
		owed += leg.Seconds - leg.At
	end
	local left = dt * math.max(owed / Tune.BEHIND, 1)
	while left > 0 do
		local leg = trail.Legs[1]
		if not leg then return end
		local step = math.min(left, leg.Seconds - leg.At)
		leg.At += step
		left -= step
		local isDone = leg.At >= leg.Seconds - 1e-4
		local head = if isDone then leg.To else leg.From:Lerp(leg.To, leg.At / leg.Seconds)
		local way = (leg.To - leg.From) * FLAT
		trail.Walked += ((head - trail.Head) * FLAT).Magnitude
		trail.Head = head
		if isDone then table.remove(trail.Legs, 1) end
		if way.Magnitude < 1e-3 or (head - focus).Magnitude > Tune.RIDGE_SEEN then
			trail.Walked = 0
			continue
		end
		way = way.Unit
		while trail.Walked >= Tune.RIDGE_STEP do
			trail.Walked -= Tune.RIDGE_STEP
			trail.Steps += 1
			wormFx.Ridge(head - way * trail.Walked, way, trail.Steps)
		end
	end
end

local function stepTrails(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local focus = camera.Focus.Position
	local nearest: TTrail? = nil
	local nearestAt = Tune.HEARD
	for id, trail in trails do
		if #trail.Legs == 0 then
			trail.QuietFor += dt
			if trail.QuietFor > Tune.TRAIL_KEPT then trails[id] = nil end
			continue
		end
		trail.QuietFor = 0
		walkTrail(trail, dt, focus)
		local distance = (trail.Head - focus).Magnitude
		if distance >= nearestAt then continue end
		nearest, nearestAt = trail, distance
	end

	-- One voice for them all, on the nearest: a cue apiece would be a roar.
	local at = if nearest then nearest.Head else focus
	loopCue.Ease(trailLoop, "Enemies.RockWorm", "Trail", at, if nearest then 1 else 0, 1, 7, dt)
	local sound = trailLoop.Sound
	local host = if sound then sound.Parent else nil
	if nearest and host and host:IsA("Attachment") then host.WorldPosition = at end
	if nearest and nearestAt < Tune.FELT and clock >= nextRumble then
		nextRumble = clock + Tune.RUMBLE_EVERY
		creatureFx.Shake(at, 0.4, Tune.FELT * 1.3)
	end
end

local RockWorm: Types.TCreatureKind = {
	Added = function(id: number, _: TData.TEnemy, at: Vector3, state: number, isArriving: boolean)
		if state == wormTune.UNDER then
			hide(id)
			return
		end

		trails[id] = nil
		local worm: TWorm = {
			Hole = wormFx.Open(at, if isArriving then wormTune.BREAKS_AT - 0.05 else 0),
			Move = 0,
			BlowAt = 0,
			Windup = 0,
			NextHaul = 0,
			IsStuck = false,
			NextChip = 0,
			Throw = nil,
		}
		worms[id] = worm
		if isArriving then EnemiesController.Say(id, "Burst", at) end
	end,
	Removed = function(id: number, at: Vector3?, isKilled: boolean)
		local worm = worms[id]
		if not worm then return end
		dropThrow(worm)
		worms[id] = nil
		local model = if isKilled then EnemiesController.GetModel(id) else nil
		local hole = worm.Hole
		if not model or not at then
			if hole then wormFx.Shut(hole, Tune.GONE_SHUTS) end
			return
		end

		-- Its corpse, if it leaves one (a blow that blows it apart does not), is on its rig: where its head is says so.
		local head = model:FindFirstChild("Head", true)
		local function headAt(): Vector3?
			if not head or not head:IsA("Bone") then return nil end
			local spot = head.TransformedWorldCFrame.Position
			return if (spot - at).Magnitude < 24 then spot else nil
		end
		if head and head:IsA("Bone") and headAt() then wormFx.Die(head.TransformedWorldCFrame) end
		creatureFx.Later(0.1, function()
			if hole then wormFx.Shut(hole, if headAt() then Tune.DEATH_SHUTS else Tune.GONE_SHUTS) end
		end)
		for _, beat in Tune.DEATH_BEATS do
			creatureFx.Later(beat[1], function()
				local spot = headAt()
				if spot then wormFx.Slam(Vector3.new(spot.X, at.Y, spot.Z), at, beat[2]) end
			end)
		end
	end,
	State = function(id: number, state: number)
		if state ~= wormTune.UNDER then return end
		local worm = worms[id]
		worms[id] = nil
		if worm then dropThrow(worm) end
		if worm and worm.Hole then wormFx.Shut(worm.Hole, 0) end
		hide(id)
	end,
	AttackStarted = function(id: number, index: number, attack: TData.TEnemyAttack)
		local worm = worms[id]
		if not worm then return end
		worm.Move += 1
		worm.IsStuck = false
		dropThrow(worm)
		if index == wormTune.THROW then
			worm.BlowAt = clock + LETS_GO_AT
			worm.Windup = LETS_GO_AT
			-- Where to comes with its warning (Shown).
			worm.Throw = { To = Vector3.zero, LeavesAt = math.huge, Rock = nil }
			return
		end
		worm.BlowAt = clock + attack.Delay
		worm.Windup = attack.Delay
		if index == wormTune.STRIKE then
			strike(id, attack.Delay)
		else
			lunge(id, attack.Delay)
		end
	end,
	Shown = function(id: number, warning: Types.TWarning)
		local worm = worms[id]
		local throw = if worm then worm.Throw else nil
		if not throw then return end
		throw.To = warning.Center
		throw.LeavesAt = clock + warning.Seconds - (THROW.Delay - LETS_GO_AT)
	end,
	Acted = function(id: number, act: number, at: Vector3, to: Vector3, seconds: number)
		if act == ECreatureActs.WormTrail then
			local trail = trails[id]
			if not trail then
				trail = { Legs = {}, Head = at, Walked = 0, Steps = 0, QuietFor = 0 }
				trails[id] = trail
			end
			table.insert(trail.Legs, { From = at, To = to, Seconds = math.max(seconds, 1 / 60), At = 0 })
		elseif act == ECreatureActs.WormBoil then
			wormFx.Boil(at, 4.6, seconds)
			-- Told to everybody, as the trail is: who was not shown its body yet still sees the floor go.
			creatureFx.Later(seconds, function()
				wormFx.Burst(at)
			end)
		elseif act == ECreatureActs.WormSink then
			local worm = worms[id]
			if not worm then return end
			worm.Move += 1
			worm.BlowAt = 0
			EnemiesController.Say(id, "Sink", at)
			for _, pull in Tune.PULLS do
				later(id, pull, function()
					wormFx.Pull(at, false)
				end)
			end
			later(id, wormTune.CROWN_UNDER, function()
				wormFx.Pull(at, true)
				if worm.Hole then wormFx.Shut(worm.Hole, 0.05) end
			end)
		end
	end,
	Hurt = function(id: number, at: Vector3, from: Vector3?): boolean
		local worm = worms[id]
		if not worm or not worm.IsStuck or clock < worm.NextChip then return false end
		worm.NextChip = clock + Tune.CHIP_EVERY
		local neck = EnemiesController.BoneOf(id, "Mid")
		wormFx.Chip(if neck then neck.Position else at, from)
		return false
	end,
	Warm = wormFx.Warm,
	Step = function(dt: number)
		clock += dt
		for id, worm in worms do
			if worm.Throw then stepThrow(id, worm, worm.Throw) end
			if worm.BlowAt <= clock or clock < worm.NextHaul then continue end
			local u = 1 - (worm.BlowAt - clock) / worm.Windup
			if u < Tune.HAUL_FROM or u > Tune.HAUL_TO then continue end
			worm.NextHaul = clock + Tune.HAUL_EVERY
			local head = EnemiesController.BoneOf(id, "Head")
			local foot = footOf(id)
			if head and foot then wormFx.Haul(head, foot, u) end
		end
		stepLobs()
		stepTrails(dt)
		wormFx.Step(dt)
	end,
}

return RockWorm
