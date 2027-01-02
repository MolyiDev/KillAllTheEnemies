-- Wildfire: a monster that dies burning in a holder's fire (Fires) sets the ones next to it alight, and they the next.
-- Each link burns less hot, a body passes its fire on once, and only so many leap a second, however many die.
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local Field = require(script.Parent.Parent.Field)
local Fires = require(script.Parent.Parent.Fires)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkFire = NetworkClasses.Server.DragonFire

local Tune = table.freeze({
	-- How far a fire leaps (between the bodies' middles), onto how many from each death, and how high.
	REACH = 9,
	TARGETS = 3,
	HEIGHT = 7,
	-- What it leaps onto burns this long, at this share of the heat it came from: a chain dies out by itself. Under
	-- LEAST of the hottest fire a holder has had it leaps no more.
	SECONDS = 3,
	DECAY = 0.72,
	LEAST = 0.2,
	-- Leaps a second for a holder, saved up to a second's worth; deaths past them pass nothing on.
	LEAPS_A_SECOND = 22,
	LEAPS_A_STEP = 12,
})

-- A holder's leaps left, and the hottest fire a body of theirs has died in this run.
type THolder = { Left: number, Hottest: number }

local Wildfire = {}

local states: { [Player]: THolder } = {}

-- Scratch, reused.
local dead: { Fires.TDead } = {}
local candidates: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)
local froms: { Vector3 } = {}
local ids: { number } = {}
-- The bodies near one death not alight yet, and how near.
local near: { Types.TBody } = {}
local distances: { [Types.TBody]: number } = {}

local function isNearer(a: Types.TBody, b: Types.TBody): boolean
	return distances[a] < distances[b]
end

-- The bodies a fire at `at` can leap onto, nearest first, into `near`.
local function gather(at: vector)
	local field = Field.Get()
	table.clear(near)
	table.clear(distances)
	for _, body in field.Bodies(Vector3.new(at.x, at.y, at.z), Tune.REACH, candidates) do
		if Fires.IsAlight(body) or not field.IsLiving(body) then continue end
		local feet = field.Feet(body)
		if not feet or math.abs(feet.y - at.y) > Tune.HEIGHT then continue end
		near[#near + 1] = body
		distances[body] = vector.magnitude(feet - at)
	end
	if #near > 1 then table.sort(near, isNearer) end
end

function Wildfire.Step(_: number, dt: number, holders: { Types.TCaster })
	Fires.TakeDead(dead)
	for _, holder in holders do
		local state = states[holder.Player]
		if not state then
			state = { Left = Tune.LEAPS_A_SECOND, Hottest = 0 }
			states[holder.Player] = state
		end
		state.Left = math.min(state.Left + Tune.LEAPS_A_SECOND * dt, Tune.LEAPS_A_SECOND)
	end
	if #dead == 0 then return end

	local field = Field.Get()
	table.clear(froms)
	table.clear(ids)
	for _, holder in holders do
		local state = states[holder.Player]
		local most = Tune.LEAPS_A_STEP
		for _, death in dead do
			if state.Left < 1 or most <= 0 then break end
			if death.Player ~= holder.Player then continue end
			state.Hottest = math.max(state.Hottest, death.PerSecond)
			local heat = death.PerSecond * Tune.DECAY
			if heat < state.Hottest * Tune.LEAST then continue end

			gather(death.At)
			for index = 1, math.min(#near, Tune.TARGETS) do
				local body = near[index]
				local id = field.Id(body)
				if state.Left < 1 or most <= 0 or not id then break end
				state.Left -= 1
				most -= 1
				one[1] = body
				Fires.Burn(holder, one, Tune.SECONDS, heat)
				froms[#froms + 1] = Vector3.new(death.At.x, death.At.y, death.At.z)
				ids[#ids + 1] = id
			end
		end
	end
	if #ids > 0 then ServerNetworkFire.FireLeapt.FireAll(froms, ids) end
end

function Wildfire.Clear()
	table.clear(states)
end

function Wildfire.PlayerLeft(player: Player)
	states[player] = nil
end

return Wildfire :: Types.TPassive
