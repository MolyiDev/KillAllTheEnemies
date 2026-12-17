-- Corpse Lance: every pile of bones lying near its caster (the Corpses leaf) bursts into spikes of bone that fly at a
-- Doomed body first, then the nearest living one to where each burst out. With too few piles near, the rest of a
-- cast's least come out of the floor round the caster's own feet. Each spike is dealt as it lands (LichCore.Lance's
-- flight), never as it is cast, so a body that walks on is still hit and one already dead passes its spike to its
-- neighbour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local Corpses = require(script.Parent.Parent.Corpses)
local Doomed = require(script.Parent.Parent.Doomed)
local Field = require(script.Parent.Parent.Field)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local LanceTune = LichCore.Lance

local Tune = table.freeze({
	-- A spike with nobody to fly at lands this far along its caster's facing.
	IDLE_REACH = 18,
	-- A standing body's root over its feet, for a floor that is not found.
	ROOT_UP = 3,
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
})

type TSpike = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	Damage: number,
	-- The body it flies at (nil once that is gone) and where that stood when last looked at.
	Target: Types.TBody?,
	At: vector,
	LandsAt: number,
}

local CorpseLance = {}

local flying: { TSpike } = {}

-- Scratch, reused so a cast or a landing allocates as little as it can.
local froms: { vector } = {}
local piles: { number } = {}
local candidates: { Types.TBody } = {}
local living: { Types.TBody } = {}
local doomed: { Types.TBody } = {}
-- What each body in reach has left once the spikes already sent at it land.
local left: { [Types.TBody]: number } = {}
local landing: { Types.TBody } = {}
local landed: { [Types.TBody]: number } = {}
local round: { Types.TBody } = {}

local function flatDistance2(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return dx * dx + dz * dz
end

-- The body a spike bursting out at `from` flies at: a Doomed one the spikes before it will not have killed, else the
-- nearest such living one, else the nearest of all (a blow too many is better than a spike with nowhere to go).
local function pick(from: vector): Types.TBody?
	local field = Field.Get()
	for _, body in doomed do
		if left[body] > 0 then return body end
	end

	local best: Types.TBody? = nil
	local bestDistance2 = math.huge
	local spare: Types.TBody? = nil
	local spareDistance2 = math.huge
	for _, body in living do
		local feet = field.Feet(body)
		if not feet then continue end
		local distance2 = flatDistance2(feet, from)
		if distance2 < spareDistance2 then
			spare, spareDistance2 = body, distance2
		end
		if left[body] > 0 and distance2 < bestDistance2 then
			best, bestDistance2 = body, distance2
		end
	end

	return best or spare
end

-- The living body nearest `at` within the spike's second reach, or nil.
local function nearestLiving(at: vector): Types.TBody?
	local field = Field.Get()
	local best: Types.TBody? = nil
	local bestDistance2 = math.huge

	field.Bodies(Vector3.new(at.x, at.y, at.z), LanceTune.RETARGET + Tune.MAX_BODY_RADIUS, candidates)
	for _, body in candidates do
		local feet = field.Feet(body)
		if not feet or not field.IsLiving(body) then continue end
		local distance2 = flatDistance2(feet, at)
		if distance2 < bestDistance2 then
			best, bestDistance2 = body, distance2
		end
	end

	return best
end

function CorpseLance.Cast(caster: Types.TCaster, ability: TData.TAbility, _: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local origin = caster.Root.Position
	local look = caster.Root.CFrame.LookVector
	local count = Corpses.Take(origin, ability.Radius, LanceTune.MOST, now, froms, piles)

	-- The Lich's own: out of the floor in a fan before them, so a cast with no pile near is still a volley.
	local own = LanceTune.LEAST - count
	local facing = math.atan2(look.Z, look.X)
	for index = 1, own do
		local turn = facing + math.rad((index - (own + 1) / 2) * LanceTune.OWN_FAN_DEG)
		local x = origin.X + math.cos(turn) * LanceTune.OWN_OUT
		local z = origin.Z + math.sin(turn) * LanceTune.OWN_OUT
		count += 1
		froms[count] = vector.create(x, field.FloorY(x, z, origin.Y) or origin.Y - Tune.ROOT_UP, z)
		piles[count] = 0
	end

	local shelter = if domes.IsAny() then domes.Around(origin) else nil
	table.clear(living)
	table.clear(doomed)
	table.clear(left)
	field.Bodies(origin, ability.Range, candidates)
	for _, body in candidates do
		local feet = field.Feet(body)
		if not field.IsLiving(body) or not feet then continue end
		if shelter and not domes.Holds(shelter, feet) then continue end
		living[#living + 1] = body
		left[body] = field.Health(body)
		if Doomed.Is(body, now) then doomed[#doomed + 1] = body end
	end

	local idle =
		vector.create(origin.X + look.X * Tune.IDLE_REACH, origin.Y - Tune.ROOT_UP, origin.Z + look.Z * Tune.IDLE_REACH)
	if shelter then idle = domes.ClipTo(shelter, origin, idle, 0.5) end
	local damage = ability.Damage or 0
	local dealt = damage * field.Power()
	local wireFroms = table.create(count)
	local wireTargets = table.create(count)
	local wireSeconds = table.create(count)
	local wireEnds = table.create(count)

	for index = 1, count do
		local from = froms[index]
		local target = pick(from)
		local feet = if target then field.Feet(target) else nil
		local at = feet or idle
		local seconds = LichCore.LanceFlight(math.sqrt(flatDistance2(from, at)))
		if target then
			left[target] -= dealt
		end
		flying[#flying + 1] = {
			Player = caster.Player,
			CharacterEntity = caster.CharacterEntity,
			Damage = damage,
			Target = target,
			At = at,
			LandsAt = now + LichCore.LanceLeaves(index) + seconds,
		}
		wireFroms[index] = from
		wireTargets[index] = if target then field.Id(target) or 0 else 0
		wireSeconds[index] = seconds
		wireEnds[index] = at
	end

	ServerNetworkAbilities.CorpseLanced.FireAll(
		caster.InstanceId,
		wireFroms :: any,
		wireTargets,
		table.clone(piles),
		wireSeconds,
		wireEnds :: any
	)
end

-- The spikes landing this step, one blow a body a caster and a figure: a body two spikes land on in one step takes the
-- second in a second blow.
function CorpseLance.Step(now: number, _: number, _: number)
	if #flying == 0 then return end
	local field = Field.Get()

	for index = #flying, 1, -1 do
		local spike = flying[index]
		local target = spike.Target
		local feet = if target then field.Feet(target) else nil
		if feet then spike.At = feet end
		if now < spike.LandsAt then continue end
		flying[index] = flying[#flying]
		flying[#flying] = nil

		if not target or not field.IsLiving(target) then target = nearestLiving(spike.At) end
		if not target then continue end

		-- Everything landing this step from this caster at this figure goes in rounds: each body once a round.
		table.clear(landing)
		table.clear(landed)
		landing[1] = target
		landed[target] = 1
		for other = #flying, 1, -1 do
			local also = flying[other]
			if also.LandsAt > now or also.CharacterEntity ~= spike.CharacterEntity or also.Damage ~= spike.Damage then
				continue
			end
			flying[other] = flying[#flying]
			flying[#flying] = nil
			local alsoTarget = also.Target
			if not alsoTarget or not field.IsLiving(alsoTarget) then alsoTarget = nearestLiving(also.At) end
			if not alsoTarget then continue end
			if not landed[alsoTarget] then landing[#landing + 1] = alsoTarget end
			landed[alsoTarget] = (landed[alsoTarget] or 0) + 1
		end

		local isMore = true
		while isMore do
			isMore = false
			table.clear(round)
			for _, body in landing do
				local owed = landed[body]
				if owed <= 0 or not field.IsLiving(body) then continue end
				landed[body] = owed - 1
				round[#round + 1] = body
				if owed > 1 then isMore = true end
			end
			if #round > 0 then field.Damage(spike.CharacterEntity, round, spike.Damage) end
		end

		-- The list was shortened under this loop: start over on what is left.
		return CorpseLance.Step(now, 0, 0)
	end
end

function CorpseLance.IsBusy(player: Player): boolean
	for _, spike in flying do
		if spike.Player == player then return true end
	end
	return false
end

function CorpseLance.Clear()
	table.clear(flying)
end

function CorpseLance.PlayerLeft(player: Player)
	for index = #flying, 1, -1 do
		if flying[index].Player ~= player then continue end
		flying[index] = flying[#flying]
		flying[#flying] = nil
	end
end

function CorpseLance.BodyRemoving(body: Types.TBody)
	local feet = Field.Get().Feet(body)
	for _, spike in flying do
		if spike.Target ~= body then continue end
		spike.Target = nil
		if feet then spike.At = feet end
	end
end

return CorpseLance :: Types.TKind
