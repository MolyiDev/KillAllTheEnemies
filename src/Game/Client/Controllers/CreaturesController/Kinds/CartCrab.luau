-- The Cart Crab as this client draws it: it slams shut and bullets ring off it, it rattles before it springs, its claw
-- sweeps and snaps, and it stands lit from inside while the cart is off it. The effects are crabFx's, timed off its clips.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local Types = require(script.Parent.Parent.Types)
local crabFx = require(script.Parent.Parent.Parent.Parent.Utils.crabFx)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local CartCrab: Types.TCreatureKind = {}

-- Its states, as its twin in CreaturesService has them.
local SHUT, SOFT = 1, 2
local SOUNDS = "Enemies.CartCrab"
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Its clips (Assets/models/Enemies/Infested/clips/CartCrab.json): when each of their beats comes, in seconds.
	SHUT_CART_AT = 0.29,
	SHUT_CLAW_AT = 0.43,
	PEEK_AT = 2.19,
	AMBUSH_UP_AT = 0.36,
	AMBUSH_SWEEP_AT = 0.4,
	AMBUSH_SNAP_AT = 0.6,
	AMBUSH_CART_AT = { 0.74, 0.94 },
	OPEN_CART_AT = 0.66,
	OPEN_CLAW_AT = 0.81,
	ATTACK_SNAP_AT = 0.6,
	ATTACK_CART_AT = 0.73,
	-- Its claw's tip and its cart's front rim, off their bones (`places` of the same file), and with no rig posed here,
	-- the claw this far ahead of its feet and up.
	CLAW = Vector3.new(-2.04, -1.45, 1.11),
	CLAW_AHEAD = 6,
	CLAW_UP = 1.4,
	-- Its cart, for what strikes it: how wide of its middle its side is, and its middle over its feet.
	CART_SIDE = 2.4,
	CART_FRONT = 3,
	CART_UP = 1.9,
	BODY_UP = 2.4,
	-- It rocks under fire at most this often, and gushes light at most this often.
	RATTLE_SECONDS = 0.3,
	GUSH_SECONDS = 0.07,
	-- The rattles that give its ambush away, that long apart.
	TELL_EVERY = 0.13,
})

local STATE_PRIORITY = Enum.AnimationPriority.Action
local MOVE_PRIORITY = Enum.AnimationPriority.Action2

type TBody = {
	State: number,
	-- Counts its moves, so what one still owes is dropped as the next begins.
	Move: number,
	RattleAt: number,
	GushAt: number,
	IsAmbushing: boolean,
	Way: Vector3,
	Glow: crabFx.TGlow?,
	Sweep: crabFx.TSweep?,
}

local bodies: { [number]: TBody } = {}
-- Those with a light or a sweep that follows them: all that Step looks at.
local followed: { [number]: TBody } = {}
local random = Random.new()

local function after(id: number, body: TBody, seconds: number, run: (at: Vector3) -> ())
	local move = body.Move
	creatureFx.Later(seconds, function()
		if bodies[id] ~= body or body.Move ~= move then return end
		local cframe = EnemiesController.GetCFrame(id)
		if cframe and crabFx.IsSeen(cframe.Position) then run(cframe.Position) end
	end)
end

-- Where its claw is this frame; ahead of it, along `way`, with no rig posed here.
local function clawOf(id: number, at: Vector3, way: Vector3): Vector3
	local jaw = EnemiesController.BoneOf(id, "Jaw")
	return if jaw then jaw * Tune.CLAW else at + way * Tune.CLAW_AHEAD + UP * Tune.CLAW_UP
end

-- The way it faces, flat (a drawn body's +Z).
local function wayOf(id: number, body: TBody): Vector3
	local cframe = EnemiesController.GetCFrame(id)
	return if cframe then cframe.ZVector else body.Way
end

local function play(id: number, name: string): AnimationTrack?
	return EnemiesController.PlayClip(id, name, { Priority = MOVE_PRIORITY, Fade = 0.08 })
end

local function playClosed(id: number)
	EnemiesController.PlayClip(id, "Closed", { IsLooped = true, Priority = STATE_PRIORITY, Fade = 0.08 })
end

local function letGo(id: number, body: TBody)
	followed[id] = nil
	if body.Glow then crabFx.Dim(body.Glow) end
	if body.Sweep then crabFx.EndSweep(body.Sweep) end
	body.Glow, body.Sweep = nil, nil
end

local function shut(id: number, body: TBody)
	body.Move += 1
	body.IsAmbushing = false
	letGo(id, body)
	EnemiesController.KeepPosed(id, true)
	-- Under its shutting, which runs out into it.
	playClosed(id)
	play(id, "Shut")
	EnemiesController.Say(id, "Shut", EnemiesController.GetPosition(id) or Vector3.zero)
	after(id, body, Tune.SHUT_CART_AT, function(at)
		crabFx.Bang(at, 1)
	end)
	after(id, body, Tune.SHUT_CLAW_AT, function(at)
		crabFx.Snap(at + wayOf(id, body) * Tune.CART_SIDE + UP * Tune.CART_UP, wayOf(id, body), false)
	end)
	after(id, body, Tune.PEEK_AT, function(at)
		crabFx.Bang(at, 0.2)
	end)
end

-- The cart is off it: lit from inside till it is over.
local function soften(id: number, body: TBody)
	local at = EnemiesController.GetPosition(id)
	if not at or body.Glow then return end
	body.Glow = crabFx.Light(at + UP * Tune.BODY_UP)
	if body.Glow then followed[id] = body end
end

local function open(id: number, body: TBody)
	body.Move += 1
	EnemiesController.StopClip(id, "Closed", 0.08)
	play(id, "Open")
	EnemiesController.Say(id, "Open", EnemiesController.GetPosition(id) or Vector3.zero)
	after(id, body, 0.05, function(at)
		creatureFx.Burst("Glow", 1, at + UP * Tune.BODY_UP, nil, "Iron")
		creatureFx.Burst("Pixels", 8, at + UP * Tune.BODY_UP, nil, "Iron")
	end)
	after(id, body, Tune.OPEN_CART_AT, function(at)
		crabFx.Bang(at, 0.35)
	end)
	after(id, body, Tune.OPEN_CLAW_AT, function(at)
		local way = wayOf(id, body)
		crabFx.Snap(clawOf(id, at, way), way, false)
	end)
end

-- Its trap: shaken `seconds` less its clip's own, then sprung so its claw lands on time.
local function ambush(id: number, body: TBody, seconds: number)
	body.Move += 1
	body.IsAmbushing = true
	local tell = math.max(seconds - Tune.AMBUSH_SNAP_AT, 0)
	for i = 0, math.floor((tell - 0.05) / Tune.TELL_EVERY) do
		after(id, body, i * Tune.TELL_EVERY, function(at)
			play(id, "Rattle")
			crabFx.Tell(at + body.Way * Tune.CART_FRONT + UP * 0.6, body.Way, math.min(i * Tune.TELL_EVERY / tell, 1))
		end)
	end
	-- Not `after`: seen or not, its body has to move.
	local move = body.Move
	creatureFx.Later(tell, function()
		if bodies[id] ~= body or body.Move ~= move then return end
		EnemiesController.StopClip(id, "Closed", 0.08)
		play(id, "Ambush")
		EnemiesController.Say(id, "Ambush", EnemiesController.GetPosition(id) or Vector3.zero)
	end)
	after(id, body, tell + Tune.AMBUSH_UP_AT, function(at)
		crabFx.Bang(at, 0.8)
		creatureFx.Burst("Pixels", 10, at + UP * Tune.BODY_UP, nil, "Iron")
	end)
	after(id, body, tell + Tune.AMBUSH_SWEEP_AT, function(at)
		local jaw = EnemiesController.BoneOf(id, "Jaw")
		if not jaw then return end
		body.Sweep = crabFx.Sweep(CFrame.lookAt(jaw * Tune.CLAW, at + UP * Tune.CART_UP))
		followed[id] = body
	end)
	after(id, body, seconds, function(at)
		crabFx.Snap(clawOf(id, at, body.Way), body.Way, true)
	end)
	-- A frame past the snap, so the sweep reaches it.
	after(id, body, seconds + 0.03, function()
		if body.Sweep then crabFx.EndSweep(body.Sweep) end
		body.Sweep = nil
	end)
	for _, beat in Tune.AMBUSH_CART_AT do
		after(id, body, tell + beat, function(at)
			crabFx.Bang(at, 0.4)
		end)
	end
end

function CartCrab.Added(id: number, _: TData.TEnemy, _: Vector3, state: number)
	bodies[id] = {
		State = state,
		Move = 0,
		RattleAt = 0,
		GushAt = 0,
		IsAmbushing = false,
		Way = Vector3.zAxis,
		Glow = nil,
		Sweep = nil,
	}
	if state == SHUT then EnemiesController.KeepPosed(id, true) end
end

function CartCrab.Posed(id: number)
	local body = bodies[id]
	if body and body.State == SHUT then playClosed(id) end
end

function CartCrab.State(id: number, state: number, old: number)
	local body = bodies[id]
	if not body then return end
	body.State = state
	if state == SHUT then
		shut(id, body)
		return
	end

	-- Opening, sprung, or knocked open by a throw.
	if old == SHUT and not body.IsAmbushing then open(id, body) end
	if state == SOFT then
		soften(id, body)
		return
	end
	body.IsAmbushing = false
	EnemiesController.KeepPosed(id, false)
	letGo(id, body)
end

function CartCrab.Acted(id: number, act: number, at: Vector3, to: Vector3, seconds: number)
	local body = bodies[id]
	if not body or act ~= ECreatureActs.CrabAmbush then return end
	local way = (to - at) * Vector3.new(1, 0, 1)
	if way.Magnitude > 1e-3 then body.Way = way.Unit end
	ambush(id, body, seconds)
end

function CartCrab.AttackStarted(id: number, _: number, attack: TData.TEnemyAttack)
	local body = bodies[id]
	if not body or attack.Kind ~= "Melee" then return end
	body.Move += 1
	after(id, body, Tune.ATTACK_SNAP_AT, function(at)
		local way = wayOf(id, body)
		crabFx.Snap(clawOf(id, at, way), way, false)
	end)
	after(id, body, Tune.ATTACK_CART_AT, function(at)
		crabFx.Bang(at, 0.2)
	end)
end

function CartCrab.Hurt(id: number, at: Vector3, from: Vector3?, _: number): boolean
	local body = bodies[id]
	if not body or body.State == 0 then return false end
	local cframe = EnemiesController.GetCFrame(id)
	if not cframe then return false end
	local now = TimeCore.EnemyClock
	if body.State == SOFT then
		if now >= body.GushAt then
			body.GushAt = now + Tune.GUSH_SECONDS
			crabFx.Gush(at, from or at + UP)
		end
		return false
	end

	local center = cframe.Position + UP * Tune.CART_UP
	local toward = ((from or center + cframe.ZVector) - center) * Vector3.new(1, 0, 1)
	local side = if toward.Magnitude > 1e-3 then toward.Unit else cframe.ZVector
	local across = side:Cross(UP) * random:NextNumber(-1.3, 1.3) + UP * random:NextNumber(-0.8, 1.1)
	local struck = center + side * Tune.CART_SIDE + across
	crabFx.Ricochet(struck, center, from or center + side * 10)
	SoundsCore.PlayWorldNamed(SOUNDS, "Ping", struck)
	-- Rocked by it, but never out of the move that opens it.
	if now >= body.RattleAt and not body.IsAmbushing then
		body.RattleAt = now + Tune.RATTLE_SECONDS
		play(id, "Rattle")
		creatureFx.Burst("Dust", 2, cframe.Position + UP * 0.3)
	end
	return true
end

function CartCrab.Removed(id: number)
	local body = bodies[id]
	if not body then return end
	bodies[id] = nil
	letGo(id, body)
end

function CartCrab.Step()
	for id, body in followed do
		local cframe = EnemiesController.GetCFrame(id)
		if not cframe then
			letGo(id, body)
			continue
		end
		local glow, sweep = body.Glow, body.Sweep
		if glow then
			local bone = EnemiesController.BoneOf(id, "Body")
			crabFx.MoveLight(glow, if bone then bone.Position else cframe.Position + UP * Tune.BODY_UP)
		end
		local jaw = if sweep then EnemiesController.BoneOf(id, "Jaw") else nil
		if sweep and jaw then
			crabFx.MoveSweep(sweep, CFrame.lookAt(jaw * Tune.CLAW, cframe.Position + UP * Tune.CART_UP))
		end
		if not glow and not sweep then followed[id] = nil end
	end
end

return CartCrab
