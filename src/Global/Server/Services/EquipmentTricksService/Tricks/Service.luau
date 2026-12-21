-- The Mini GOOBER (TricksCore.TRICKS.Service): the wearer's kills fill it, and full it throws them what they need most: a
-- med kit when they are hurt, a bomb when monsters crowd them, else a bag of Gold. What it throws counts as it lands,
-- THROW and its flight after it is told, when every client draws it landing. The kills are kept between the wearer's
-- lives, and let go with the run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

type TGood = TricksCore.TGood

local SERVICE = TricksCore.TRICKS.Service
local FIRED = TricksCore.FIRED

local Tune = table.freeze({
	-- An R6 root's middle over its feet.
	ROOT_HEIGHT = 3,
	-- A bomb lands this far from the wearer's feet at least and at most, toward the crowd's middle: at their feet its
	-- fire would hide them, and further out it would miss what stands behind them.
	BOMB_NEAR = 4,
	BOMB_FAR = 7,
	-- How far over the wearer's root the bag bursts (the client's Service draws it there).
	BAG_HIGH = 4.6,
})

-- The kills toward the next throw (held at KILLS until it can go), when the next may go, what is in the air (nil:
-- nothing), where a bomb lands from the wearer's root and when it does, and what was told last.
type TState = {
	Kills: number,
	RestUntil: number,
	Good: TGood?,
	BombFrom: Vector3,
	LandAt: number,
	ToldFill: number,
	ToldHurt: boolean,
}

local Service = {}

local states: { [Player]: TState } = {}

local function stateOf(player: Player): TState
	local state = states[player]
	if not state then
		state = {
			Kills = 0,
			RestUntil = 0,
			Good = nil,
			BombFrom = Vector3.zero,
			LandAt = 0,
			ToldFill = -1,
			ToldHurt = false,
		}
		states[player] = state
	end
	return state
end

local function isHurt(field: Types.TField, player: Player): boolean
	local health, most = field.HealthOf(player)
	return health < most * SERVICE.HURT
end

-- Everybody hears the kills toward the next throw, a step at a time, and whether the wearer is hurt.
local function tell(wearer: Types.TWearer, state: TState, field: Types.TField)
	local fill = math.floor(state.Kills / SERVICE.KILLS * SERVICE.FILL_STEPS) / SERVICE.FILL_STEPS
	local hurt = isHurt(field, wearer.Player)
	if fill == state.ToldFill and hurt == state.ToldHurt then return end
	state.ToldFill = fill
	state.ToldHurt = hurt
	Shared.Fire(wearer, FIRED.ServiceFill, Vector3.new(fill, if hurt then 1 else 0, 0))
end

-- What the wearer needs most now, and where from their root a bomb would land.
local function choose(wearer: Types.TWearer, field: Types.TField): (TGood, Vector3)
	if isHurt(field, wearer.Player) then return "MedKit", Vector3.zero end
	local root = wearer.Root
	local feet = root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	local count, middle = field.Crowd(feet, SERVICE.CROWD_RADIUS)
	if count < SERVICE.CROWD or not middle then return "GoldBag", Vector3.zero end

	local toward = Vector3.new(middle.X - feet.X, 0, middle.Z - feet.Z)
	local distance = toward.Magnitude
	local look = root.CFrame.LookVector
	local way = if distance > 0.5 then toward / distance else Vector3.new(look.X, 0, look.Z).Unit
	-- On the crowd's floor, not the wearer's feet: they may be in the air.
	local out = way * math.clamp(distance, Tune.BOMB_NEAR, Tune.BOMB_FAR)
	return "Bomb", Vector3.new(out.X, middle.Y - root.Position.Y, out.Z)
end

local function throw(wearer: Types.TWearer, state: TState, field: Types.TField, now: number)
	local good, bombFrom = choose(wearer, field)
	state.Kills = 0
	state.RestUntil = now + SERVICE.REST
	state.Good = good
	state.BombFrom = bombFrom
	state.LandAt = now + SERVICE.THROW + SERVICE.FLIGHT[good]
	Shared.Fire(wearer, TricksCore.SERVED[good], bombFrom)
end

local function land(wearer: Types.TWearer, good: TGood, bombFrom: Vector3, field: Types.TField)
	local root = wearer.Root.Position
	if good == "MedKit" then
		local _, most = field.HealthOf(wearer.Player)
		field.Heal(wearer.Player, most * SERVICE.HEAL)
	elseif good == "Bomb" then
		Shared.Strike(wearer, root + bombFrom, SERVICE.RADIUS, SERVICE.GUN_SECONDS, 0)
		-- Away from the wearer, never from the bomb: what stood between the two would be thrown at them.
		Shared.Strike(wearer, root - Vector3.yAxis * Tune.ROOT_HEIGHT, SERVICE.RADIUS, 0, SERVICE.SHOVE)
	else
		field.Pay(wearer.Player, SERVICE.GOLD_KILLS, root + Vector3.yAxis * Tune.BAG_HIGH)
	end
end

function Service.Begin(wearer: Types.TWearer, _now: number)
	local field = Shared.Field
	local state = stateOf(wearer.Player)
	state.ToldFill = -1
	if field then tell(wearer, state, field) end
end

-- What was in the air is lost with its wearer gone. A wearer still standing has left where tricks play, or taken it
-- off: every client draws it calm again.
function Service.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if state then state.Good = nil end
	local field = Shared.Field
	if field and field.Standing(wearer.Player) then Shared.Fire(wearer, FIRED.ServiceFill, Vector3.new(-1, 0, 0)) end
end

function Service.Forget(player: Player)
	states[player] = nil
end

function Service.Killed(wearer: Types.TWearer, _at: Vector3, isOwn: boolean, _now: number)
	if not isOwn then return end
	local state = stateOf(wearer.Player)
	state.Kills = math.min(state.Kills + 1, SERVICE.KILLS)
end

-- The console's: full and rested, so it throws at the next step.
function Service.Force(wearer: Types.TWearer)
	local state = stateOf(wearer.Player)
	state.Kills = SERVICE.KILLS
	state.RestUntil = 0
end

function Service.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end
	local good = state.Good
	if good and now >= state.LandAt then
		state.Good = nil
		land(wearer, good, state.BombFrom, field)
	elseif not good and state.Kills >= SERVICE.KILLS and now >= state.RestUntil and field.CanAct(wearer.Player) then
		throw(wearer, state, field, now)
	end
	tell(wearer, state, field)
end

return Service
