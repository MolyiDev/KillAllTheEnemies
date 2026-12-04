-- The Rex Skull's roar (TricksCore.TRICKS.Roar): a blow that leaves its wearer low on health lets it out, shoving the
-- crowd back and halving every blow for a moment.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local ROAR = TricksCore.TRICKS.Roar

local Tune = table.freeze({
	-- An R6 root's middle over its feet.
	ROOT_HEIGHT = 3,
})

type TState = { ReadyAt: number, RoaringUntil: number }

local Roar = {}

local states: { [Player]: TState } = {}

function Roar.Begin(wearer: Types.TWearer, now: number)
	local state = states[wearer.Player]
	-- A body standing up again keeps the recharge it fell with.
	if not state then
		state = { ReadyAt = now, RoaringUntil = 0 }
		states[wearer.Player] = state
	end
	state.RoaringUntil = 0
	Shared.Charged(wearer.Player, "Roar", state.ReadyAt - now)
end

function Roar.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if state then state.RoaringUntil = 0 end
end

-- The field's clock started again (a new run): every recharge goes with the old one.
function Roar.Forget(player: Player)
	states[player] = nil
end

function Roar.Guard(wearer: Types.TWearer, amount: number, _from: Vector3?, now: number): number
	local state = states[wearer.Player]
	if not state or now >= state.RoaringUntil then return amount end
	return amount * ROAR.TAKEN
end

local function roar(wearer: Types.TWearer, state: TState, now: number)
	local recharge = TricksCore.Recharge("Roar", wearer.SetName)
	state.ReadyAt = now + recharge
	state.RoaringUntil = now + ROAR.SECONDS
	local feet = wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	Shared.Strike(wearer, feet, ROAR.RADIUS, 0, ROAR.SHOVE)
	Shared.Fire(wearer, TricksCore.FIRED.Roar, wearer.Root.Position)
	Shared.Charged(wearer.Player, "Roar", recharge)
end

function Roar.Hurt(wearer: Types.TWearer, share: number, now: number)
	local state = states[wearer.Player]
	if not state or share >= ROAR.UNDER or now < state.ReadyAt then return end
	roar(wearer, state, now)
end

-- The console's: a roar now, whatever the health and the recharge.
function Roar.Force(wearer: Types.TWearer, now: number)
	local state = states[wearer.Player]
	if state then roar(wearer, state, now) end
end

return Roar
