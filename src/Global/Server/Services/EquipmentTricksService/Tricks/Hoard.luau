-- Dragon's Hoard (TricksCore.TRICKS.Hoard): each monster that pays its wearer Gold throws a coin into the chest too; full, it draws a
-- breath, bursts and throws its coins up, each down on a monster within reach of its wearer a moment later: a blow and a burn.
-- What it holds is kept between the wearer's lives, and let go with the run. What the rain kills fills nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local HOARD = TricksCore.TRICKS.Hoard
local FIRED = TricksCore.FIRED
-- An R6 root's middle over its feet.
local ROOT_HEIGHT = 3

-- A coin on its way: the monster it falls on, and when it is down.
type TFall = { Target: any, At: number }
type TState = {
	Coins: number,
	-- Kills since the last step: their feet, and the coins of each.
	Caught: { { At: Vector3, Coins: number } },
	BurstAt: number?,
	HasBurst: boolean,
	Left: number,
	ThrowAt: number,
	Falls: { TFall },
	-- Who has had one, this time round.
	Struck: { [any]: any },
	ShutAt: number,
}

local Hoard = {}
local states: { [Player]: TState } = {}
local random = Random.new()
local MARK = table.freeze({ Debuff = "Burn" :: "Burn", Strength = HOARD.BURN, Seconds = HOARD.BURN_SECONDS })

local function stateOf(player: Player): TState
	local state = states[player]
	if not state then
		state = {
			Coins = 0,
			Caught = {},
			BurstAt = nil,
			HasBurst = false,
			Left = 0,
			ThrowAt = 0,
			Falls = {},
			Struck = {},
			ShutAt = 0,
		}
		states[player] = state
	end
	return state
end

local function tell(wearer: Types.TWearer, state: TState)
	Shared.Fire(wearer, FIRED.HoardFill, Vector3.new(state.Coins / HOARD.FULL, 0, 0))
end

local function reset(state: TState)
	state.BurstAt, state.HasBurst, state.Left = nil, false, 0
	table.clear(state.Falls)
	table.clear(state.Struck)
	table.clear(state.Caught)
end

function Hoard.Begin(wearer: Types.TWearer, _now: number)
	local state = stateOf(wearer.Player)
	reset(state)
	tell(wearer, state)
end

-- Its coins still in the air are lost with it.
function Hoard.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if state then reset(state) end
	local field = Shared.Field
	if field and field.Standing(wearer.Player) then Shared.Fire(wearer, FIRED.HoardFill, Vector3.new(-1, 0, 0)) end
end

function Hoard.Forget(player: Player)
	states[player] = nil
end

function Hoard.Paid(wearer: Types.TWearer, at: Vector3, isJackpot: boolean)
	local state = stateOf(wearer.Player)
	if state.BurstAt then return end
	table.insert(state.Caught, { At = at, Coins = if isJackpot then HOARD.JACKPOT else 1 })
end

local function gather(wearer: Types.TWearer, state: TState, now: number)
	state.Coins = 0
	state.BurstAt = now + HOARD.GATHER
	state.HasBurst = false
	Shared.Fire(wearer, FIRED.HoardGather, wearer.Root.Position)
end

-- The console's: filled and burst now.
function Hoard.Force(wearer: Types.TWearer, now: number)
	local state = stateOf(wearer.Player)
	if not state.BurstAt then gather(wearer, state, now) end
end

local function catch(wearer: Types.TWearer, state: TState, now: number)
	for _, caught in state.Caught do
		if state.BurstAt then break end
		state.Coins += caught.Coins
		Shared.Fire(wearer, if caught.Coins > 1 then FIRED.HoardJackpot else FIRED.HoardCoin, caught.At)
		if state.Coins >= HOARD.FULL then gather(wearer, state, now) end
	end
	table.clear(state.Caught)
end

local function throw(wearer: Types.TWearer, state: TState, field: Types.TField, now: number)
	state.Left -= 1
	local feet = wearer.Root.Position - Vector3.yAxis * ROOT_HEIGHT
	local spot
	if state.Left % HOARD.AHEAD == 0 then
		local off = random:NextNumber(HOARD.AHEAD_OFF_LEAST, HOARD.AHEAD_OFF_MOST)
		if random:NextNumber() < 0.5 then off = -off end
		local look = wearer.Root.CFrame.LookVector
		local yaw = math.atan2(look.Z, look.X) + off
		spot = feet
			+ Vector3.new(math.cos(yaw), 0, math.sin(yaw)) * random:NextNumber(HOARD.AHEAD_LEAST, HOARD.AHEAD_MOST)
	else
		local turn, out = random:NextNumber(0, 2 * math.pi), HOARD.RADIUS * math.sqrt(random:NextNumber())
		spot = feet + Vector3.new(math.cos(turn) * out, 0, math.sin(turn) * out)
	end
	local grace = TricksCore.GRACE
	-- Near the place picked; else anybody who has had none; else round again.
	local target, at = field.Nearest(spot, HOARD.REACH, state.Struck)
	if target and at and (at - feet).Magnitude > HOARD.RADIUS + grace then target = nil end
	if not target then
		target, at = field.Nearest(feet, HOARD.RADIUS + grace, state.Struck)
	end
	if not target then
		table.clear(state.Struck)
		target, at = field.Nearest(feet, HOARD.RADIUS + grace, state.Struck)
	end
	if not target or not at then
		Shared.Fire(wearer, FIRED.HoardThrow, spot)
		return
	end
	state.Struck[target] = true
	table.insert(state.Falls, { Target = target, At = now + HOARD.FLIGHT })
	Shared.Fire(wearer, FIRED.HoardThrow, at, nil, field.IdOf(target))
end

function Hoard.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end
	if #state.Caught > 0 then catch(wearer, state, now) end
	local burstAt = state.BurstAt
	if not burstAt or now < burstAt then return end
	if not state.HasBurst then
		state.HasBurst = true
		state.Left = HOARD.COINS
		state.ThrowAt = now
		state.ShutAt = math.huge
		table.clear(state.Struck)
		Shared.Fire(wearer, FIRED.HoardBurst, wearer.Root.Position)
	end
	if state.Left > 0 and now >= state.ThrowAt then
		-- (after a hitch the next a whole beat on, never a volley)
		local beat = HOARD.GAP * HOARD.GAP_GROWS ^ (HOARD.COINS - state.Left)
		state.ThrowAt = math.max(state.ThrowAt, now - beat) + beat
		throw(wearer, state, field, now)
		if state.Left == 0 then state.ShutAt = now + HOARD.SPENT end
	end
	-- Down: what they fall on takes it if it still stands. The gun is asked now: what they hold as it lands.
	local damage = -1
	for index = #state.Falls, 1, -1 do
		local fall = state.Falls[index]
		if now < fall.At then continue end
		table.remove(state.Falls, index)
		if damage < 0 then
			damage = if field.CanAct(wearer.Player) then field.GunDamage(wearer.Player) * HOARD.GUN_SECONDS else 0
		end
		local at = if damage > 0 then field.FeetOf(fall.Target) else nil
		if not at then continue end
		field.StrikeOne(wearer, fall.Target, damage, MARK)
		-- (what still stands is jolted, away from its wearer)
		field.Jolt(fall.Target, at - wearer.Root.Position, HOARD.SHOVE, HOARD.SHOVE_HOP)
	end
	if state.Left > 0 or now < state.ShutAt then return end
	if state.ShutAt > 0 then
		state.ShutAt = 0
		tell(wearer, state)
	end
	if #state.Falls == 0 then reset(state) end
end

return Hoard
