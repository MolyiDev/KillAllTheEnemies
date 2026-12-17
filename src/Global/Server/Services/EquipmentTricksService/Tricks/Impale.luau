-- The Spider Legs (TricksCore.TRICKS.Impale): a leg stabs the nearest body within its blade's reach on its own, a
-- stab every few tenths of a second for a share of the held gun's shot, landing as the blade does (STRIKE after every
-- client is told to swing it), and the wearer's kills feed them until they rear up and impale everything round the
-- feet. With the Brood whole (TricksCore.SETS) they impale sooner, their stabs carry the
-- Fangs' poison and every body they impale is left in silk.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local TData = require(ReplicatedStorage.Types.TData)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local IMPALE = TricksCore.TRICKS.Impale
local SILK = TricksCore.TRICKS.SilkTrail

local Tune = table.freeze({
	-- An R6 root's middle over its feet: the stabs reach from the feet across the floor.
	ROOT_HEIGHT = 3,
	-- A body's height when its shape is not known; its head's middle this far under its top, and the blade aims this
	-- far out of the head's middle toward the wearer (its near side).
	HEIGHT = 5,
	HEAD_DOWN = 0.6,
	HEAD_SIDE = 0.45,
})

-- A stab swung and not landed yet: the body, when the blade lands, its blow and its mark.
type TStab = { Target: any, LandsAt: number, Damage: number, Mark: TData.TDebuffMark? }

-- When the next stab may go, the kills counted toward the next impale, whether it is due, the hunger last told, when
-- a rearing impale's slam lands (nil: none rearing), and the stabs in the air.
type TState = { StabAt: number, Kills: number, IsDue: boolean, Told: number, SlamAt: number?, Stabs: { TStab } }

local Impale = {}

local states: { [Player]: TState } = {}

-- The poison the Fangs' hits leave (the first mark of the piece that bites), for the set's stabs.
local function fangsPoison(): TData.TDebuffMark?
	for _, item in DataCore.Equipment.Every do
		if item.Trick ~= "Bite" or not item.Marks then continue end
		local first = item.Marks[1]
		if first then return first.Debuff end
	end
	return nil
end

local POISON = fangsPoison()

local function stateOf(player: Player): TState
	local state = states[player]
	if not state then
		state = { StabAt = 0, Kills = 0, IsDue = false, Told = -1, SlamAt = nil, Stabs = {} }
		states[player] = state
	end
	return state
end

-- Everybody hears how hungry the legs are each time another of HUNGER_STEPS is passed (and after an impale).
local function tell(wearer: Types.TWearer, state: TState)
	local need = TricksCore.ImpaleKills(wearer.SetName)
	local share = math.clamp(state.Kills / need, 0, 1)
	local step = math.floor(share * IMPALE.HUNGER_STEPS)
	if step == state.Told then return end
	state.Told = step
	Shared.Fire(wearer, TricksCore.FIRED.Hunger, Vector3.new(share, 0, 0))
end

function Impale.Begin(wearer: Types.TWearer, now: number)
	local state = stateOf(wearer.Player)
	state.StabAt = math.max(state.StabAt, now)
	state.Told = -1
	tell(wearer, state)
end

-- A rearing impale and the stabs in the air are lost with their wearer (downed, out of the range).
function Impale.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if not state then return end
	state.SlamAt = nil
	table.clear(state.Stabs)
end

function Impale.Forget(player: Player)
	states[player] = nil
end

function Impale.Killed(wearer: Types.TWearer, _at: Vector3, isOwn: boolean, _now: number)
	if not isOwn then return end
	local state = stateOf(wearer.Player)
	state.Kills += 1
	if state.Kills >= TricksCore.ImpaleKills(wearer.SetName) then state.IsDue = true end
end

-- The legs rear: everybody draws it now, and the blow lands on the slam (Step).
local function rear(wearer: Types.TWearer, state: TState, now: number)
	state.IsDue = false
	state.Kills = 0
	state.SlamAt = now + IMPALE.WINDUP
	Shared.Fire(wearer, TricksCore.FIRED.Impale, wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT)
end

local function slam(wearer: Types.TWearer, state: TState, field: Types.TField)
	state.SlamAt = nil
	local feet = wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	Shared.Strike(wearer, feet, IMPALE.RADIUS, IMPALE.GUN_SECONDS, 0)
	if TricksCore.SilkUnderImpaled(wearer.SetName) then
		field.Slow(feet, IMPALE.RADIUS + TricksCore.GRACE, 1 - SILK.SLOW, SILK.SLOW_SECONDS)
	end
end

-- The console's: an impale now, fed or not.
function Impale.Force(wearer: Types.TWearer, now: number)
	local state = stateOf(wearer.Player)
	if state.SlamAt then return end
	rear(wearer, state, now)
	tell(wearer, state)
end

-- Where a leg aims at a body whose feet are at `feet` and shape is `aim`: the near side of its head (the user,
-- 2026-12-04: the leg "aims for the head and snaps it off"), no higher than a blade reaches.
local function aimPoint(root: Vector3, feet: Vector3, aim: vector?): Vector3
	local head = math.min((if aim then aim.y else Tune.HEIGHT) - Tune.HEAD_DOWN, IMPALE.STAB_HIGH)
	local toward = Vector3.new(root.X - feet.X, 0, root.Z - feet.Z)
	local side = if toward.Magnitude > 1e-3 then toward.Unit * Tune.HEAD_SIDE else Vector3.zero
	return feet + Vector3.yAxis * head + side
end

function Impale.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end

	local stabs = state.Stabs
	for index = #stabs, 1, -1 do
		local stab = stabs[index]
		if now < stab.LandsAt then continue end
		table.remove(stabs, index)
		field.StrikeOne(wearer, stab.Target, stab.Damage, stab.Mark)
	end

	local slamAt = state.SlamAt
	if slamAt and now >= slamAt then slam(wearer, state, field) end
	if state.IsDue and not state.SlamAt then rear(wearer, state, now) end
	tell(wearer, state)
	-- No stab while the legs rear: they are all up.
	if state.SlamAt then
		state.StabAt = now + IMPALE.STAB_EVERY
		return
	end
	if now < state.StabAt or not field.CanAct(wearer.Player) then return end

	local damage = field.GunDamage(wearer.Player) * IMPALE.STAB_GUN_SECONDS
	if damage <= 0 then return end
	local root = wearer.Root.Position
	local feet = root - Vector3.yAxis * Tune.ROOT_HEIGHT
	local target, at, aim = field.Nearest(feet, IMPALE.STAB_RADIUS)
	if target == nil or not at then return end
	-- Steady through a long frame; after a wait with nothing in reach, the next stab a whole beat after this one.
	state.StabAt = if now - state.StabAt > IMPALE.STAB_EVERY
		then now + IMPALE.STAB_EVERY
		else state.StabAt + IMPALE.STAB_EVERY
	Shared.Fire(wearer, TricksCore.FIRED.Stab, aimPoint(root, at, aim))
	local poison = if TricksCore.StabPoisons(wearer.SetName) and table.find(wearer.Tricks, "Bite") then POISON else nil
	table.insert(stabs, { Target = target, LandsAt = now + IMPALE.STRIKE, Damage = damage, Mark = poison })
end

return Impale
