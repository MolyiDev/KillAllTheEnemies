-- The Crystal Heart (TricksCore.TRICKS.CrystalPull): every few of the wearer's kills leave a crystal standing where one
-- of them fell; with the last one up they are all torn out and fly home, each dealing what is in its way one blow (a
-- body takes one a pull, however many cross it). Every client flies them on the same curve (PullEase), so what is seen
-- passing through is what strikes. Those standing are counted between the wearer's lives, and let go with the run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local PULL = TricksCore.TRICKS.CrystalPull
local FIRED = TricksCore.FIRED
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- The console's: the crystals it lacks stand round the wearer, this far out.
	FORCED_OUT = 16,
	ROOT_HEIGHT = 3,
	-- A body killed farther than REACH (a sniper's) leaves its crystal by the wearer, NEAR studs their way on the floor
	-- there: out there it would be left behind before it stood, and theirs would never fill. The floor is looked for
	-- from UP over their feet to DOWN under it.
	REACH = 30,
	NEAR = 16,
	UP = 5,
	DOWN = 14,
	-- Those standing are looked over for one left behind this often.
	LOOK_EVERY = 0.5,
})

-- A crystal on its way: where it stood, when it is torn loose and the seconds it flies in, and where it was last step.
type TFlight = { From: Vector3, LeavesAt: number, Seconds: number, Last: Vector3 }

-- The kills toward the next crystal and where they fell; the crystals standing; how many more come up at a kill each
-- (one left behind, or lost with a life); what is flying home and what it has struck; when the next may be left.
type TState = {
	Fallen: { Vector3 },
	Standing: { Vector3 },
	Owed: number,
	Flights: { TFlight },
	Struck: { [any]: any },
	RestUntil: number,
	LookAt: number,
}

local CrystalPull = {}

local states: { [Player]: TState } = {}

local function stateOf(player: Player): TState
	local state = states[player]
	if not state then
		state = { Fallen = {}, Standing = {}, Owed = 0, Flights = {}, Struck = {}, RestUntil = 0, LookAt = 0 }
		states[player] = state
	end
	return state
end

local function tell(wearer: Types.TWearer, state: TState)
	Shared.Fire(wearer, FIRED.CrystalFill, Vector3.new(#state.Standing / PULL.MOST, 0, 0))
end

function CrystalPull.Begin(wearer: Types.TWearer, _now: number)
	tell(wearer, stateOf(wearer.Player))
end

-- Those standing go with their wearer, and come up again at their next kills; a pull in the air is lost. Said whether
-- the body stands or not: nobody else takes them out of the floor.
function CrystalPull.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if not state then return end
	state.Owed += #state.Standing
	table.clear(state.Standing)
	table.clear(state.Flights)
	table.clear(state.Fallen)
	Shared.Fire(wearer, FIRED.CrystalFill, Vector3.new(-1, 0, 0))
end

function CrystalPull.Forget(player: Player)
	states[player] = nil
end

function CrystalPull.Killed(wearer: Types.TWearer, at: Vector3, isOwn: boolean, now: number)
	if not isOwn then return end
	local state = stateOf(wearer.Player)
	if #state.Flights > 0 or now < state.RestUntil then return end
	-- No more than a pull asks for: what one blow of a nuke kills past that is let be.
	if #state.Fallen >= PULL.KILLS * PULL.MOST then return end
	table.insert(state.Fallen, at)
end

-- The one of `spots` farthest from every crystal standing, taken out of them: so they never stand in one heap.
local function takeLoneliest(state: TState, spots: { Vector3 }, count: number): Vector3
	local best, bestAway = 1, -1
	for index = 1, math.min(count, #spots) do
		local away = math.huge
		for _, stood in state.Standing do
			away = math.min(away, (spots[index] - stood).Magnitude)
		end
		if away > bestAway then
			best, bestAway = index, away
		end
	end

	return spots[best]
end

local function stand(wearer: Types.TWearer, state: TState, at: Vector3)
	table.insert(state.Standing, at)
	Shared.Fire(wearer, FIRED.CrystalStood, at)
end

-- Where the crystal of a body killed at `at` comes up.
local function rootedAt(wearer: Types.TWearer, field: Types.TField, at: Vector3): Vector3
	local feet = wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	local way = Vector3.new(at.X - feet.X, 0, at.Z - feet.Z)
	if way.Magnitude <= Tune.REACH then return at end
	local spot = feet + way.Unit * Tune.NEAR
	local found = field.Sight(spot + Vector3.yAxis * Tune.UP, Vector3.yAxis * -Tune.DOWN)
	return if found then found.Position else spot
end

-- The kills since the last step leave their crystals: one a KILLS of them, and one more a kill while any is owed.
local function leave(wearer: Types.TWearer, state: TState, field: Types.TField)
	local fallen = state.Fallen
	local hasLeft = false
	while #state.Standing < PULL.MOST do
		local count = if state.Owed > 0 then 1 else PULL.KILLS
		if #fallen < count then break end
		stand(wearer, state, rootedAt(wearer, field, takeLoneliest(state, fallen, count)))
		table.move(fallen, count + 1, #fallen + count, 1)
		state.Owed = math.max(state.Owed - 1, 0)
		hasLeft = true
	end
	if hasLeft then tell(wearer, state) end
end

-- One the wearer has left FAR behind sinks: owed, it comes up again at a kill of theirs.
local function dropBehind(wearer: Types.TWearer, state: TState)
	local at = wearer.Root.Position
	local hasSunk = false
	for index = #state.Standing, 1, -1 do
		local stood = state.Standing[index]
		if (stood - at).Magnitude <= PULL.FAR then continue end
		table.remove(state.Standing, index)
		state.Owed += 1
		Shared.Fire(wearer, FIRED.CrystalSank, stood)
		hasSunk = true
	end
	if hasSunk then tell(wearer, state) end
end

local function pull(wearer: Types.TWearer, state: TState, now: number)
	local home = wearer.Root.Position
	for index, stood in state.Standing do
		table.insert(state.Flights, {
			From = stood,
			LeavesAt = now + PULL.WINDUP + (index - 1) * PULL.STAGGER,
			-- Over the floor, as every client times it.
			Seconds = TricksCore.PullSeconds(((stood - home) * FLAT).Magnitude),
			Last = stood,
		})
	end
	table.clear(state.Standing)
	table.clear(state.Fallen)
	table.clear(state.Struck)
	Shared.Fire(wearer, FIRED.CrystalPull, home)
end

-- The console's: the crystals still missing stand round the wearer, and the next step pulls them.
function CrystalPull.Force(wearer: Types.TWearer, now: number)
	local state = stateOf(wearer.Player)
	if #state.Flights > 0 then return end
	state.RestUntil = now
	local feet = wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	for index = #state.Standing + 1, PULL.MOST do
		local angle = index / PULL.MOST * 2 * math.pi
		stand(wearer, state, feet + Vector3.new(math.cos(angle), 0, math.sin(angle)) * Tune.FORCED_OUT)
	end
	tell(wearer, state)
end

local function fly(wearer: Types.TWearer, state: TState, field: Types.TField, now: number)
	local home = wearer.Root.Position
	local floor = home - Vector3.yAxis * Tune.ROOT_HEIGHT
	local damage = field.GunDamage(wearer.Player) * PULL.GUN_SECONDS
	for index = #state.Flights, 1, -1 do
		local flight = state.Flights[index]
		if now < flight.LeavesAt then continue end
		local share = math.min((now - flight.LeavesAt) / flight.Seconds, 1)
		local at = flight.From:Lerp(floor, TricksCore.PullEase(share))
		field.StrikeAlong(wearer, flight.Last, at, PULL.WIDTH + TricksCore.GRACE, damage, state.Struck)
		flight.Last = at
		if share >= 1 then table.remove(state.Flights, index) end
	end
	if #state.Flights > 0 then return end

	table.clear(state.Struck)
	state.RestUntil = now + PULL.REST
	tell(wearer, state)
end

function CrystalPull.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end
	if #state.Flights > 0 then
		fly(wearer, state, field, now)
		return
	end

	if #state.Fallen > 0 then leave(wearer, state, field) end
	if now >= state.LookAt then
		state.LookAt = now + Tune.LOOK_EVERY
		dropBehind(wearer, state)
	end
	if #state.Standing >= PULL.MOST and field.CanAct(wearer.Player) then pull(wearer, state, now) end
end

return CrystalPull
