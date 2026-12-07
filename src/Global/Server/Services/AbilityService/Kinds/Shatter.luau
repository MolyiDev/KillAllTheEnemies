-- Shatter: every statue of its Gargoyle's standing as stone gathers itself and throws itself open, firing stone shards
-- at the bodies round it (each shard a body of its own, nearest first; the shards left over land on the floor round
-- it). With no statue standing the Gargoyle throws a few itself: a press always acts. The shards go on the clip's Fire
-- beat (GargoyleCore.Shatter.FIRE), the statues one after another and each one's shards one after another, and each is
-- dealt as it arrives, FLIGHT after it left.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Field = require(script.Parent.Parent.Field)
local Statues = require(script.Parent.Parent.Statues)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local ShatterTune = GargoyleCore.Shatter
-- A body is in reach when its feet are no farther over or under the statue's foot than this.
local HEIGHT = 14

-- One volley: who throws it (a statue, or nil for the Gargoyle), from where, with what, when it fires and its first
-- shard lands, and how many of its targets have been dealt.
type TVolley = {
	Owner: Player,
	OwnerId: number,
	Ability: TData.TAbility,
	StatueId: number,
	From: Vector3,
	Shards: number,
	FireAt: number,
	HitAt: number,
	HasFired: boolean,
	Targets: { Types.TBody },
	Dealt: number,
}

local Shatter = {}

local volleys: { TVolley } = {}

-- Scratch, reused so a volley allocates little.
local candidates: { Types.TBody } = {}
local distances: { [Types.TBody]: number } = {}
local mine: { Statues.TStatue } = {}
local standing: { Statues.TStatue } = {}
local away: { [Statues.TStatue]: number } = {}
local living: { Types.TBody } = {}

-- The volley's targets: the nearest living bodies within its Range, one shard each.
local function aim(volley: TVolley): { Types.TBody }
	local field = Field.Get()
	local from = volley.From
	local targets = {}

	table.clear(distances)
	for _, body in field.Bodies(from, volley.Ability.Range, candidates) do
		local feet = field.Feet(body)
		if not feet or math.abs(feet.y - from.Y) > HEIGHT or not field.IsLiving(body) then continue end
		targets[#targets + 1] = body
		distances[body] = (Vector3.new(feet.x, from.Y, feet.z) - from).Magnitude
	end
	table.sort(targets, function(a, b)
		return distances[a] < distances[b]
	end)
	for index = #targets, volley.Shards + 1, -1 do
		targets[index] = nil
	end

	return targets
end

-- It fires: its targets picked now, every client told where each shard goes (the spare ones at the floor round it).
local function fire(volley: TVolley)
	volley.HasFired = true
	if volley.StatueId ~= 0 then
		-- Broken or woken while it gathered: it throws nothing.
		local statue = Statues.Get(volley.StatueId)
		if not statue or not Statues.IsStone(statue) then return end
	end

	local field = Field.Get()
	local targets = aim(volley)
	volley.Targets = targets
	local ids = table.create(#targets)
	for _, body in targets do
		local id = field.Id(body)
		if id then ids[#ids + 1] = id end
	end

	local spareCount = math.max(volley.Shards - #targets, 0)
	local spares = table.create(spareCount)
	for index = 1, spareCount do
		local turn = (index / spareCount + math.random() * 0.3) * 2 * math.pi
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			* (ShatterTune.SPARE_REACH * (0.5 + math.random() * 0.5))
		local spot = volley.From + out
		spares[index] = Vector3.new(spot.X, field.FloorY(spot.X, spot.Z, spot.Y + 4) or volley.From.Y, spot.Z)
	end
	ServerNetworkAbilities.ShardsThrown.FireAll(volley.StatueId, volley.OwnerId, ids, spares)
end

local function newVolley(
	caster: Types.TCaster,
	ability: TData.TAbility,
	statueId: number,
	from: Vector3,
	shards: number,
	fireAt: number
)
	volleys[#volleys + 1] = {
		Owner = caster.Player,
		OwnerId = caster.InstanceId,
		Ability = ability,
		StatueId = statueId,
		From = from,
		Shards = shards,
		FireAt = fireAt,
		HitAt = fireAt + ShatterTune.FLIGHT,
		HasFired = false,
		Targets = {},
		Dealt = 0,
	}
end

function Shatter.Cast(caster: Types.TCaster, ability: TData.TAbility, _: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local root = caster.Root.Position

	table.clear(standing)
	for _, statue in Statues.Of(caster.Player, mine) do
		if not Statues.IsStone(statue) then continue end
		standing[#standing + 1] = statue
		away[statue] = (statue.At - root).Magnitude
	end
	table.sort(standing, function(a, b)
		return away[a] < away[b]
	end)
	table.clear(away)

	-- In that order, clients play each statue's clip the same STATUE_GAP apart.
	local ids = table.create(#standing)
	for order, statue in standing do
		ids[order] = statue.Id
		local fireAt = now + ShatterTune.FIRE + (order - 1) * ShatterTune.STATUE_GAP
		newVolley(caster, ability, statue.Id, statue.At, ability.Shards or 1, fireAt)
	end

	if #ids == 0 then
		local floor = field.FloorY(root.X, root.Z, root.Y) or root.Y - 3
		newVolley(
			caster,
			ability,
			0,
			Vector3.new(root.X, floor, root.Z),
			ShatterTune.SELF_SHARDS,
			now + ShatterTune.FIRE
		)
	end
	ServerNetworkAbilities.StatuesShatter.FireAll(caster.InstanceId, ids)
end

function Shatter.Step(now: number, _: number, _: number)
	for index = #volleys, 1, -1 do
		local volley = volleys[index]
		if not volley.HasFired then
			if now < volley.FireAt then continue end
			fire(volley)
		end

		-- Target k's shard left (k - 1) SHARD_GAP after the first: the ones arrived since the last step go as one blow.
		local targets = volley.Targets
		local arrived = math.min(math.floor((now - volley.HitAt) / ShatterTune.SHARD_GAP) + 1, #targets)
		if arrived > volley.Dealt then
			local field = Field.Get()
			table.clear(living)
			for k = volley.Dealt + 1, arrived do
				local body = targets[k]
				if field.IsLiving(body) then living[#living + 1] = body end
			end
			volley.Dealt = arrived
			if #living > 0 then
				field.Damage(getCharacterEntityFromPlayer(volley.Owner), living, volley.Ability.Damage or 0)
			end
		end
		if volley.Dealt < #targets then continue end

		volleys[index] = volleys[#volleys]
		volleys[#volleys] = nil
	end
end

function Shatter.Clear()
	table.clear(volleys)
end

function Shatter.PlayerLeft(player: Player)
	for index = #volleys, 1, -1 do
		if volleys[index].Owner ~= player then continue end
		volleys[index] = volleys[#volleys]
		volleys[#volleys] = nil
	end
end

return Shatter :: Types.TKind
