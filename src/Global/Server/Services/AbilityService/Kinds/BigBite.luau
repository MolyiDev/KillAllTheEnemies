-- Big Bite: the floor cracks round where its Mandrake aims (the client sends where the ring catches the most:
-- AreaAimCore), roots burst up under every body within its Radius and drag it into a knot (Carry), a giant pod's jaws
-- come up out of the floor round the knot and snap on it: every body in it takes the bite, a boss there is bitten for
-- a share of its health and never dragged. What lives is chewed twice and spat out flying and slowed, into a swamp
-- that slows what walks in it for the ability's Duration. Every pod of its Mandrake's near the knot spits a volley
-- into it on the snap. With nothing near the aim it still cracks the floor and snaps (a press always acts). Every
-- client draws it from Abilities.BiteCast on its own clock (BogCore.Bite).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Field = require(script.Parent.Parent.Field)
local Swallowed = require(script.Parent.Parent.Swallowed)
local Pods = require(script.Parent.Parent.Pods)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local BiteTune = BogCore.Bite
local FLAT = Vector3.new(1, 0, 1)

-- A bite at work: its caster, ability and knot, the bodies hooked (in their knot places) and where each was hooked from,
-- the bosses bitten, the field's clock it was cast at, the beats already dealt, and when its swamp next slows.
type TBite = {
	Owner: Player,
	Ability: TData.TAbility,
	Center: Vector3,
	Hooked: { Types.TBody },
	From: { Vector3 },
	Spots: { Vector3 },
	Bosses: { Types.TBody },
	CastAt: number,
	Dealt: number,
	PoolAt: number,
	-- Bodies that left the field meanwhile (an entity's id can be given to a new body: never drag that one).
	Gone: { [Types.TBody]: true },
}

local BigBite = {}

local bites: { TBite } = {}
-- Scratch, reused.
local candidates: { Types.TBody } = {}
local living: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)
local ids: { number } = {}
local bossIds: { number } = {}

-- The living bodies of `list` into `living` (cleared), none of `gone`: how many.
local function livingOf(list: { Types.TBody }, gone: { [Types.TBody]: true }): number
	local field = Field.Get()
	local count = 0
	table.clear(living)
	for _, body in list do
		if gone[body] or not field.IsLiving(body) then continue end
		count += 1
		living[count] = body
	end
	return count
end

function BigBite.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local field = Field.Get()
	local root = caster.Root
	local now = field.Clock()
	local feet = getCharacterFeet(root, humanoid, 0)
	local aim = AbilitiesCore.ClampAim(root.Position, aimPoint, ability.Range)
	local found = field.Landing(feet, aim)
	local center = Vector3.new(found.x, found.y, found.z)

	-- the nearest bodies in reach, a boss aside
	local hooked, distances, bosses = {}, {}, {}
	for _, body in field.Bodies(center, ability.Radius, candidates) do
		local at = field.Feet(body)
		if not at or math.abs(at.y - center.Y) > BiteTune.HEIGHT or not field.IsLiving(body) then continue end
		if field.IsBoss(body) then
			bosses[#bosses + 1] = body
			continue
		end
		if Swallowed.Is(body) then continue end
		hooked[#hooked + 1] = body
		distances[body] = (Vector3.new(at.x, center.Y, at.z) - center).Magnitude
	end
	table.sort(hooked, function(a, b)
		return distances[a] < distances[b]
	end)
	for index = #hooked, BiteTune.MAX_HOOKED + 1, -1 do
		hooked[index] = nil
	end

	local from, spots = table.create(#hooked), table.create(#hooked)
	table.clear(ids)
	for index, body in hooked do
		local at = field.Feet(body) :: vector
		from[index] = Vector3.new(at.x, at.y, at.z)
		spots[index] = BogCore.KnotSpot(center, index)
		ids[index] = field.Id(body) or 0
	end
	table.clear(bossIds)
	for index, body in bosses do
		bossIds[index] = field.Id(body) or 0
	end

	bites[#bites + 1] = {
		Owner = caster.Player,
		Ability = ability,
		Center = center,
		Hooked = hooked,
		From = from,
		Spots = spots,
		Bosses = bosses,
		CastAt = now,
		Dealt = 0,
		PoolAt = math.huge,
		Gone = {},
	}
	ServerNetworkAbilities.BiteCast.FireAll(caster.InstanceId, center, ability.Radius, ability.Duration, ids, bossIds)
end

-- Its beats, each dealt once in order: 1 the snap, 2 and 3 the chews, 4 the spit.
local function deal(bite: TBite, beat: number, now: number)
	local field = Field.Get()
	local characterEntity = if bite.Owner.Parent then getCharacterEntityFromPlayer(bite.Owner) else nil
	local damage = bite.Ability.Damage or 0
	if beat == 1 then
		-- whatever slipped into the knot by itself is bitten too
		local count = livingOf(bite.Hooked, bite.Gone)
		for _, body in field.Bodies(bite.Center, BiteTune.KNOT_SPACING * 3, candidates) do
			if table.find(living, body) or bite.Gone[body] or field.IsBoss(body) or not field.IsLiving(body) then
				continue
			end
			count += 1
			living[count] = body
		end
		if count > 0 then
			Pods.VolleyAt(bite.Owner, bite.Center, BiteTune.POD_REACH, living, now)
			field.Damage(characterEntity, living, damage)
		end
		for _, boss in bite.Bosses do
			if not bite.Gone[boss] and field.IsLiving(boss) then
				field.DamageOne(
					characterEntity,
					boss,
					field.MaxHealth(boss) * (bite.Ability.BossShare or 0) / field.BossScale()
				)
			end
		end
	elseif beat == 2 or beat == 3 then
		if livingOf(bite.Hooked, bite.Gone) > 0 then
			field.Damage(characterEntity, living, damage * BiteTune.CHEW_SHARE)
		end
	elseif beat == 4 then
		local count = livingOf(bite.Hooked, bite.Gone)
		for _, body in living do
			field.Carry(body, nil)
		end
		if count > 0 then
			for _, body in living do
				local at = field.Feet(body)
				if not at then continue end
				local out = (Vector3.new(at.x, bite.Center.Y, at.z) - bite.Center) * FLAT
				local distance = out.Magnitude
				local way = if distance > 0.1
					then out / distance
					else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
				one[1] = body
				field.Push(one, way, BiteTune.SPIT_PUSH + distance * 2)
			end
			field.Toss(living, BiteTune.SPIT_TOSS)
			field.Slow(living, BiteTune.SLOW, BiteTune.SLOW_SECONDS)
		end
		bite.PoolAt = now
	end
end

local BEATS = { BiteTune.SNAP, BiteTune.CHEW1, BiteTune.CHEW2, BiteTune.SPIT }

function BigBite.Step(now: number, _: number, _: number)
	local field = Field.Get()
	for index = #bites, 1, -1 do
		local bite = bites[index]
		local t = now - bite.CastAt
		-- the drag: each hooked body carried along its way to its place in the knot, held there until it is spat
		if t >= BiteTune.HOOK and bite.Dealt < 4 then
			local share = BogCore.DragShare(t)
			for slot, body in bite.Hooked do
				if bite.Gone[body] or not field.IsLiving(body) then continue end
				local to = bite.From[slot]:Lerp(bite.Spots[slot], share)
				field.Carry(body, vector.create(to.X, to.Y, to.Z))
			end
		end
		while bite.Dealt < #BEATS and t >= BEATS[bite.Dealt + 1] do
			bite.Dealt += 1
			deal(bite, bite.Dealt, now)
		end
		-- the swamp
		if now >= bite.PoolAt then
			bite.PoolAt = now + BiteTune.POOL_TICK
			local inPool = field.Bodies(bite.Center, BiteTune.POOL_RADIUS, candidates)
			if #inPool > 0 then field.Slow(inPool, BiteTune.POOL_SLOW, BiteTune.POOL_TICK * 1.5) end
		end
		if t >= BiteTune.SPIT + bite.Ability.Duration and t >= BiteTune.OVER then table.remove(bites, index) end
	end
end

-- Its caster's last bite is still at work until its swamp has dried (the range gives the slot back after).
function BigBite.IsBusy(player: Player): boolean
	for _, bite in bites do
		if bite.Owner == player and bite.Dealt < 4 then return true end
	end
	return false
end

function BigBite.BodyRemoving(body: Types.TBody)
	for _, bite in bites do
		if table.find(bite.Hooked, body) or table.find(bite.Bosses, body) then bite.Gone[body] = true end
	end
end

local function letGo(bite: TBite)
	local field = Field.Get()
	if bite.Dealt >= 4 then return end
	for _, body in bite.Hooked do
		if not bite.Gone[body] and field.IsLiving(body) then field.Carry(body, nil) end
	end
end

function BigBite.Clear()
	for _, bite in bites do
		letGo(bite)
	end
	table.clear(bites)
end

function BigBite.PlayerLeft(player: Player)
	for index = #bites, 1, -1 do
		if bites[index].Owner ~= player then continue end
		letGo(bites[index])
		table.remove(bites, index)
	end
end

return BigBite :: Types.TKind
