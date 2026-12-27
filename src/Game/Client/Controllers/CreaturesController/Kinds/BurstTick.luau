-- The Burst Tick as this client draws it: its dig into the floor, the mine it waits as, the blow that forces it up out of
-- it or the fuse it burns standing, its burst, and its climb back out. The effects are tickFx's, timed off its clips.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local Types = require(script.Parent.Parent.Types)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local tickFx = require(script.Parent.Parent.Parent.Parent.Utils.tickFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local BurstTickData = require(ReplicatedStorage.Data.Enemies.BurstTick)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local BurstTick: Types.TCreatureKind = {}

-- Its attacks and its states, as its twin in CreaturesService has them.
local DIG, BLOW = 1, 3
local BURIED, BLOWING = 1, 2
local BLAST_RADIUS = BurstTickData.Attacks[BLOW].Radius :: number

local Tune = table.freeze({
	-- Its clips (Assets/models/Enemies/Infested/clips/BurstTick.json): when each of their beats comes, in seconds.
	BELLY_AT = 0.42,
	JERKS_AT = { 0.6, 0.79, 0.97 },
	PLATES_AT = 1.06,
	RISE_HEAVES_AT = { 0.18, 0.36 },
	RISE_LANDS_AT = 0.76,
	BLOW_HEAVES_AT = { 0.16, 0.38, 0.56 },
	BLOW_AT = 0.7,
	FUSE_HEAVES_AT = { 0.27, 0.66, 0.97 },
	-- What a burst kills is told to utils/blasts this long before it.
	THROWS_BEFORE = 0.12,
	-- Gone this near its burst, it burst; sooner in its fuse, it was killed and does not.
	BURST_MARGIN = 0.2,
	-- How often each mine is lit or put out by how far it is from this camera, which comes and goes.
	LOOK_SECONDS = 0.4,
	-- A mine hit and still standing spits, at most this often.
	SPIT_SECONDS = 0.15,
	-- How the crust sits over the floor while it is dug in.
	DOME_UP = 1.8,
})

local STATE_PRIORITY = Enum.AnimationPriority.Action
local MOVE_PRIORITY = Enum.AnimationPriority.Action2

type TBody = {
	State: number,
	Mine: tickFx.TMine?,
	-- Its burst to come: when (enemy clock), where, how far, whether a shot set it off.
	BurstAt: number?,
	At: Vector3,
	Radius: number,
	IsShot: boolean,
	SpitAt: number,
	-- Counts its moves, so what one still owes is dropped as the next begins.
	Move: number,
}

local bodies: { [number]: TBody } = {}
-- Those with a burst to come, and those dug in with when they are mines (enemy clock): all that Step looks at.
local bursting: { [number]: TBody } = {}
local buried: { [number]: number } = {}
local lookAt = 0

-- `run` at `seconds` of the move body `id` is in now, if it is still in it then.
local function after(id: number, body: TBody, seconds: number, run: (at: Vector3) -> ())
	local move = body.Move
	creatureFx.Later(seconds, function()
		if bodies[id] ~= body or body.Move ~= move then return end
		local at = EnemiesController.GetCFrame(id)
		if at then run(at.Position) end
	end)
end

local function placeOf(id: number, body: TBody): Vector3
	return EnemiesController.GetPosition(id) or body.At
end

local function dim(body: TBody)
	if body.Mine then tickFx.Lift(body.Mine) end
	body.Mine = nil
end

-- It is no mine any more: it goes off, climbs out or is gone.
local function liftMine(id: number, body: TBody)
	if not buried[id] then return end
	buried[id] = nil
	dim(body)
	tickFx.Sink(body.At)
end

-- The mine's light and reach, its first beat in `delay` seconds.
local function plant(id: number, body: TBody, delay: number)
	if body.Mine then return end
	body.At = placeOf(id, body)
	body.Mine = tickFx.Plant(body.At, BLAST_RADIUS, delay)
end

local function playBuried(id: number)
	EnemiesController.PlayClip(id, "Buried", { IsLooped = true, Priority = STATE_PRIORITY, Fade = 0.1 })
end

local function dig(id: number, body: TBody)
	body.Move += 1
	EnemiesController.PlayClip(id, "DigIn", { Priority = MOVE_PRIORITY, Fade = 0.1 })
	after(id, body, Tune.BELLY_AT, function(at)
		creatureFx.Burst("Dust", 9, at + Vector3.new(0, 0.6, 0))
		creatureFx.Ring("RingRock", 1, at + Vector3.new(0, 0.5, 0), 0.35)
		creatureFx.Shake(at, 0.4, 28)
		tickFx.Heap(at)
	end)
	buried[id] = TimeCore.EnemyClock + Tune.PLATES_AT
	for i, seconds in Tune.JERKS_AT do
		after(id, body, seconds, function(at)
			-- It screws itself down left, right, left: the rock flies the other way.
			local side = Vector3.new(if i % 2 == 0 then 1 else -1, 1.6, 0.3)
			creatureFx.Burst("Gravel", 7, at + Vector3.new(0, 0.5, 0), side)
			creatureFx.Burst("Dust", 4, at + Vector3.new(0, 0.5, 0), side)
			creatureFx.Shake(at, 0.22, 22)
		end)
	end
	-- Its plates clap shut, and it is a mine: the first beat at once.
	after(id, body, Tune.PLATES_AT, function(at)
		creatureFx.Burst("Core", 1, at + Vector3.new(0, 3, 0), nil, "Fire")
		creatureFx.Burst("Sparks", 6, at + Vector3.new(0, 2.6, 0))
		plant(id, body, 0)
	end)
end

local function rise(id: number, body: TBody)
	body.Move += 1
	liftMine(id, body)
	-- It needs no keeping once it stands, seen or not.
	creatureFx.Later(Tune.RISE_LANDS_AT, function()
		if bodies[id] == body and body.State == 0 then EnemiesController.KeepPosed(id, false) end
	end)
	EnemiesController.StopClip(id, "Buried", 0.1)
	EnemiesController.PlayClip(id, "Rise", { Priority = MOVE_PRIORITY, Fade = 0.1 })
	EnemiesController.Say(id, "Rise", placeOf(id, body))
	for _, seconds in Tune.RISE_HEAVES_AT do
		after(id, body, seconds, function(at)
			creatureFx.Burst("Gravel", 6, at + Vector3.new(0, 0.5, 0))
			creatureFx.Burst("Dust", 5, at + Vector3.new(0, 0.5, 0))
			creatureFx.Shake(at, 0.25, 22)
		end)
	end
	after(id, body, Tune.RISE_LANDS_AT, function(at)
		creatureFx.Ring("RingRock", 1, at + Vector3.new(0, 0.5, 0), 0.35)
		creatureFx.Shake(at, 0.4, 28)
	end)
end

-- The mine is set off, to burst in `seconds`: a white-hot click, then its clip so that it bursts on time (its start
-- waited for, or its first heave skipped).
local function goOff(id: number, body: TBody, at: Vector3, seconds: number, isShot: boolean)
	body.Move += 1
	body.IsShot = isShot
	body.At = at
	liftMine(id, body)

	local dome = at + Vector3.new(0, Tune.DOME_UP, 0)
	creatureFx.Burst("Core", 1, dome, nil, "Fire")
	creatureFx.Burst("Glow", 2, dome, nil, "Fire")
	creatureFx.Burst("Sparks", if isShot then 16 else 9, dome)
	creatureFx.Shake(at, 0.5, 30)

	local wait = seconds - Tune.BLOW_AT
	local function start()
		local track = EnemiesController.PlayClip(id, "Blow", { Priority = MOVE_PRIORITY, Fade = 0.08 })
		if track and wait < 0 then track.TimePosition = -wait end
		EnemiesController.Say(id, "Blow", at)
	end
	if wait > 0 then
		after(id, body, wait, start)
	else
		start()
	end
	for i, beat in Tune.BLOW_HEAVES_AT do
		if beat + wait <= 0 then continue end
		after(id, body, beat + wait, function()
			tickFx.Heave(at, i / 3)
		end)
	end
end

local function willBurst(id: number, body: TBody, at: Vector3, radius: number, seconds: number)
	body.At, body.Radius = at, radius
	body.BurstAt = TimeCore.EnemyClock + seconds
	bursting[id] = body
	creatureFx.Later(math.max(seconds - Tune.THROWS_BEFORE, 0), function()
		if bursting[id] == body then tickFx.Throws(at, radius) end
	end)
end

local function burst(id: number, body: TBody)
	bursting[id] = nil
	body.BurstAt = nil
	-- Gone on this frame, whenever its death is told.
	EnemiesController.Hide(id, true)
	tickFx.Burst(body.At, body.Radius, body.IsShot)
end

function BurstTick.Added(id: number, _: TData.TEnemy, at: Vector3, state: number)
	local body: TBody = {
		State = state,
		Mine = nil,
		BurstAt = nil,
		At = at,
		Radius = BLAST_RADIUS,
		IsShot = false,
		SpitAt = 0,
		Move = 0,
	}
	bodies[id] = body
	if state ~= BURIED then return end
	EnemiesController.KeepPosed(id, true)
	buried[id] = TimeCore.EnemyClock
end

function BurstTick.Posed(id: number)
	local body = bodies[id]
	if body and body.State ~= 0 then playBuried(id) end
end

function BurstTick.AttackStarted(id: number, index: number)
	local body = bodies[id]
	if body and index == DIG then dig(id, body) end
end

function BurstTick.State(id: number, state: number, old: number)
	local body = bodies[id]
	if not body then return end
	body.State = state
	if state == BURIED then
		-- Under its dig, which runs out into it.
		EnemiesController.KeepPosed(id, true)
		playBuried(id)
		-- Out of sight as it dug in: it is there already.
		if not buried[id] then buried[id] = TimeCore.EnemyClock end
	elseif state == 0 and old == BURIED then
		rise(id, body)
	end
end

function BurstTick.Acted(id: number, act: number, at: Vector3, _: Vector3, seconds: number, other: number)
	local body = bodies[id]
	if body and act == ECreatureActs.TickBlow then goOff(id, body, at, seconds, other == 1) end
end

function BurstTick.Shown(id: number, warning: Types.TWarning)
	local body = bodies[id]
	if not body then return end
	willBurst(id, body, warning.Center, warning.Size, warning.Seconds)
	if body.State == BLOWING then return end

	-- Its fuse, burned standing (its clip is its attack's).
	body.Move += 1
	for i, seconds in Tune.FUSE_HEAVES_AT do
		after(id, body, seconds, function(at)
			tickFx.Heave(at + Vector3.new(0, 1.4, 0), i / 3)
		end)
	end
end

function BurstTick.Hurt(id: number): boolean
	local body = bodies[id]
	if not body or not body.Mine then return false end
	local now = TimeCore.EnemyClock
	if now < body.SpitAt then return false end
	body.SpitAt = now + Tune.SPIT_SECONDS
	creatureFx.Burst("Bone", 5, body.At + Vector3.new(0, Tune.DOME_UP, 0))
	return false
end

function BurstTick.Removed(id: number, _: Vector3?, isKilled: boolean)
	local body = bodies[id]
	if not body then return end
	bodies[id] = nil
	liftMine(id, body)
	-- Killed as it bursts, by its own blast or its shooter's: said a moment before this client's own count of it.
	local burstAt = body.BurstAt
	if burstAt and isKilled and (body.State == BLOWING or TimeCore.EnemyClock >= burstAt - Tune.BURST_MARGIN) then
		burst(id, body)
	end
	bursting[id] = nil
end

BurstTick.Warm = tickFx.Warm

function BurstTick.Step(dt: number, clock: number)
	for id, body in bursting do
		local burstAt = body.BurstAt
		if burstAt and clock >= burstAt then burst(id, body) end
	end
	if clock >= lookAt or clock < lookAt - Tune.LOOK_SECONDS then
		lookAt = clock + Tune.LOOK_SECONDS
		for id, from in buried do
			local body = bodies[id]
			if clock < from then continue end
			if not tickFx.IsSeen(placeOf(id, body)) then
				dim(body)
			else
				plant(id, body, 0.2)
			end
		end
	end
	tickFx.Step(dt)
end

return BurstTick
