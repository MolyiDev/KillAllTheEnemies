-- Potion Toss: a bottle lobbed at a teammate (WitchCore.Potion's flight, wherever they have got to by then), its
-- splash healing every player and structure within BlastRadius of where it smashes by how near (all of it on what it
-- smashes on: WitchCore.SplashHeal) and burning every monster there, as healing burns the undead. Players come first:
-- a teammate near the crosshair, else the Witch when she aims at her own feet, else a hurt structure under the
-- crosshair, else a monster near it (its splash heals whoever stands near it), else the most hurt teammate in reach,
-- else the nearest, else the Witch herself, so a press always acts. Empowered (a Midnight Ride), each throw is two
-- bottles, the second to the next most hurt; with nobody in reach hurt, both go where their splashes burn the most
-- monsters, apart (the user's, 2026-12-05).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Structures = require(script.Parent.Parent.Structures)
local AreaAimCore = require(ReplicatedStorage.GlobalShared.Core.AreaAimCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local PotionTune = WitchCore.Potion
local FLAT = Vector3.new(1, 0, 1)

-- What a bottle goes to: a teammate (`Ally`), a monster (`Body`) or a structure, one of the three.
type TTarget = { Ally: Types.TCaster?, Body: Types.TBody?, Structure: Structures.TStructure? }
-- A bottle in the air: who threw it, what it is after, the ability it is (what it heals and burns), where its target
-- was last seen (a teammate's root, a monster's feet, a structure's foot) and the field's clock it smashes.
type TBottle = { Owner: Player, Target: TTarget, Ability: TData.TAbility, At: Vector3, LandsAt: number }
-- A second bottle still in the hand.
type TTwin = { Caster: Types.TCaster, Target: TTarget, Ability: TData.TAbility, ThrowAt: number }

local PotionToss = {}

local bottles: { TBottle } = {}
local twins: { TTwin } = {}
-- Scratch, reused.
local standing: { Types.TCaster } = {}
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = {}
local structures: { Structures.TStructure } = {}
-- The monsters near a caster as AreaAimCore weighs them, and which body each index is.
local area = GunsCore.NewBodies()
local areaHandles: { Types.TBody } = {}

-- Everybody standing within the ability's Range of the caster (the caster too).
local function inReach(caster: Types.TCaster, ability: TData.TAbility): { Types.TCaster }
	local field = Field.Get()
	local from = caster.Root.Position
	local reached = {}
	for _, ally in field.Standing(standing) do
		if ally.Player == caster.Player or ((ally.Root.Position - from) * FLAT).Magnitude <= ability.Range then
			reached[#reached + 1] = ally
		end
	end

	return reached
end

-- The aim's line: from the caster's head toward the aim point, as far as the aim point or the ability's Range.
type TLine = { From: Vector3, Way: Vector3, Length: number, Aim: Vector3 }

local function lineOf(caster: Types.TCaster, ability: TData.TAbility, aim: Vector3): TLine
	local from = caster.Root.Position + Vector3.yAxis * PotionTune.HEAD_UP
	local offset = aim - from
	local length = offset.Magnitude
	local way = if length > 1e-3 then offset / length else caster.Root.CFrame.LookVector
	return { From = from, Way = way, Length = math.min(length, ability.Range), Aim = aim }
end

-- How far along `line` a point is, and how far off it (nil when behind the head or past the line's end).
local function along(line: TLine, point: Vector3): (number?, number)
	local t = (point - line.From):Dot(line.Way)
	if t < 0 or t > line.Length + PotionTune.AIM_WIDTH then return nil, math.huge end
	return t, (point - (line.From + line.Way * t)).Magnitude
end

-- How well a body is aimed at, as a rank and a key (both lower is better), or nil when it is not: 1 when the aim
-- point is on it (the client sends the point where the crosshair's ray goes into the body it is on), keyed by how far
-- off its middle line; 2 when the aim's line passes within AIM_WIDTH of its middle, keyed by how far along; 3 when it
-- stands within the ability's Radius of the aim point, keyed by how far from it. `feet`, `middle` (its height over
-- them), `height` and `half` (its half width) are its shape.
local function aimedAt(
	line: TLine,
	ability: TData.TAbility,
	feet: Vector3,
	middle: number,
	height: number,
	half: number
): (number?, number)
	local aim = line.Aim
	local flatOff = ((feet - aim) * FLAT).Magnitude
	local isOnIt = flatOff <= half + PotionTune.ON_BODY
		and aim.Y >= feet.Y - PotionTune.ON_BODY
		and aim.Y <= feet.Y + height + PotionTune.ON_BODY
	if isOnIt then return 1, flatOff end
	local t, off = along(line, feet + Vector3.yAxis * middle)
	if t and off <= PotionTune.AIM_WIDTH + half then return 2, t end
	if flatOff <= ability.Radius then return 3, flatOff end
	return nil, 0
end

-- Whether rank and key `rank`, `key` beat `bestRank`, `bestKey`.
local function beats(rank: number?, key: number, bestRank: number, bestKey: number): boolean
	if not rank then return false end
	return rank < bestRank or (rank == bestRank and key < bestKey)
end

-- The living monster aimed at best (aimedAt's ranks) within the ability's Range of the caster, or nil.
local function aimedBody(caster: Types.TCaster, ability: TData.TAbility, line: TLine): Types.TBody?
	local field = Field.Get()
	local from = caster.Root.Position
	local middle = line.From + line.Way * (line.Length / 2)
	local best, bestRank, bestKey = nil, math.huge, math.huge
	for _, body in field.Bodies(middle, line.Length / 2 + ability.Radius, candidates) do
		local at = field.Feet(body)
		if not at or not field.IsLiving(body) then continue end
		local feet = Vector3.new(at.x, at.y, at.z)
		if ((feet - from) * FLAT).Magnitude > ability.Range then continue end
		local shape = field.Shape(body)
		local rank, key = aimedAt(
			line,
			ability,
			feet,
			if shape then shape.x else PotionTune.BODY_MIDDLE,
			if shape then shape.y else PotionTune.BODY_HEIGHT,
			if shape then shape.z else 1
		)
		if beats(rank, key, bestRank, bestKey) then
			best, bestRank, bestKey = body, rank :: number, key
		end
	end

	return best
end

-- Whether `aim` is on the floor at the caster's own feet: she looks down at them to heal herself.
local function isSelfAimed(caster: Types.TCaster, aim: Vector3): boolean
	local feet = caster.Root.Position - Vector3.yAxis * PotionTune.ROOT_UP
	if math.abs(aim.Y - feet.Y) > PotionTune.SELF_HEIGHT then return false end
	return ((aim - feet) * FLAT).Magnitude <= PotionTune.SELF_REACH
end

-- Who a bottle goes to, players first: the teammate aimed at best (aimedAt), else the Witch aimed at her own feet
-- (over a teammate only loosely near the aim), else a hurt structure the aim point is on, else the monster aimed at
-- best, else the most hurt teammate by share of their health (a teammate before the Witch on a tie), else the teammate
-- nearest the crosshair, else the Witch. What `skip` went to (the first bottle of a throw) is passed over: a teammate
-- while anyone else is left, a monster always, a structure while a teammate is hurt.
local function pick(caster: Types.TCaster, ability: TData.TAbility, aim: Vector3, skip: TTarget?): TTarget?
	local field = Field.Get()
	local skipAlly = if skip then skip.Ally else nil
	local skipPlayer = if skipAlly then skipAlly.Player else nil
	local skipBody = if skip then skip.Body else nil
	local reached = inReach(caster, ability)
	local line = lineOf(caster, ability, aim)
	-- The teammate aimed at best (aimedAt's ranks).
	local aimed, aimedRank, aimedKey = nil, math.huge, math.huge
	local hurt, hurtShare = nil, PotionTune.HURT_BELOW
	local near, nearOff = nil, math.huge
	for _, ally in reached do
		if ally.Player == skipPlayer and #reached > 1 then continue end
		local off = ((ally.Root.Position - aim) * FLAT).Magnitude
		local isOther = ally.Player ~= caster.Player
		if isOther then
			-- An avatar's feet are ROOT_UP under its root, its middle at the root.
			local feet = ally.Root.Position - Vector3.yAxis * PotionTune.ROOT_UP
			local rank, key = aimedAt(line, ability, feet, PotionTune.ROOT_UP, PotionTune.BODY_HEIGHT, 1)
			if beats(rank, key, aimedRank, aimedKey) then
				aimed, aimedRank, aimedKey = ally, rank :: number, key
			end
		end
		local health, max = field.HealthOf(ally.Player)
		local share = if max > 0 then health / max else 1
		-- A teammate before the Witch: her own share is counted a hair fuller.
		if not isOther then
			share += 1e-3
		end
		if share < hurtShare then
			hurt, hurtShare = ally, share
		end
		if isOther and off < nearOff then
			near, nearOff = ally, off
		end
	end
	local isSelf = skipPlayer ~= caster.Player and isSelfAimed(caster, aim)
	if aimed and not (isSelf and aimedRank == 3) then return { Ally = aimed } end
	if isSelf then
		for _, ally in reached do
			if ally.Player == caster.Player then return { Ally = ally } end
		end
	end
	-- The second bottle of a throw at a structure goes to the most hurt teammate, or with none hurt to it again.
	local structure = if skip and skip.Structure and hurt then nil else Structures.HurtAt(aim, structures)
	if structure and ((structure.At - caster.Root.Position) * FLAT).Magnitude <= ability.Range then
		-- A copy: the list's records are written over on its next use, and the bottle keeps this one.
		return { Structure = table.clone(structure) }
	end
	local body = aimedBody(caster, ability, line)
	if body and body ~= skipBody then return { Body = body } end
	if hurt then return { Ally = hurt } end
	if near then return { Ally = near } end

	for _, ally in reached do
		if ally.Player == caster.Player then return { Ally = ally } end
	end
	return nil
end

-- Where `target` is now: a teammate's root, a monster's feet, a structure's foot; nil once it is down or gone.
local function whereIs(target: TTarget): Vector3?
	local field = Field.Get()
	local structure = target.Structure
	if structure then return structure.At end
	local body = target.Body
	if body then
		local feet = field.Feet(body)
		return if feet and field.IsLiving(body) then Vector3.new(feet.x, feet.y, feet.z) else nil
	end
	local ally = target.Ally
	if not ally then return nil end
	for _, standingAlly in field.Standing(standing) do
		if standingAlly.Player == ally.Player then return standingAlly.Root.Position end
	end
	return nil
end

local function throw(caster: Types.TCaster, target: TTarget, ability: TData.TAbility, index: number)
	local field = Field.Get()
	local at = whereIs(target)
	if not at then return end
	local flight = WitchCore.PotionFlight((at - caster.Root.Position).Magnitude)
	bottles[#bottles + 1] = {
		Owner = caster.Player,
		Target = target,
		Ability = ability,
		At = at,
		LandsAt = field.Clock() + flight,
	}
	local reach = ability.BlastRadius or 0
	local ally, body, structure = target.Ally, target.Body, target.Structure
	if ally then
		ServerNetworkAbilities.PotionThrown.FireAll(caster.InstanceId, ally.InstanceId, flight, index, reach)
		return
	end
	if structure then
		local smash = structure.At + Vector3.yAxis * math.min(structure.Half.Y, PotionTune.STRUCTURE_UP)
		ServerNetworkAbilities.PotionThrownAtSpot.FireAll(caster.InstanceId, smash, flight, index, reach)
		return
	end
	local id = if body then field.Id(body) else nil
	if id then ServerNetworkAbilities.PotionThrownAtBody.FireAll(caster.InstanceId, id, flight, index, reach) end
end

-- Its splash burns every monster within BlastRadius of `at` (not far over or under it) and shoves each back from it.
local function burn(bottle: TBottle, at: Vector3)
	local field = Field.Get()
	local ability = bottle.Ability
	local radius = ability.BlastRadius or 0
	local damage = ability.Damage or 0
	if radius <= 0 or damage <= 0 then return end
	local count = 0
	table.clear(struck)
	field.Bodies(at, radius, candidates, true)
	for _, body in candidates do
		local feet = field.Feet(body)
		if not feet or math.abs(feet.y - at.Y) > PotionTune.SPLASH_HEIGHT or not field.IsLiving(body) then continue end
		count += 1
		struck[count] = body
	end
	if count == 0 then return end

	local ids = table.create(count)
	for _, body in struck do
		local id = field.Id(body)
		if id then ids[#ids + 1] = id end
	end
	field.Damage(getCharacterEntityFromPlayer(bottle.Owner), struck, damage)
	for _, body in struck do
		local feet = field.Feet(body)
		if not feet or not field.IsLiving(body) then continue end
		local out = (Vector3.new(feet.x, at.Y, feet.z) - at) * FLAT
		one[1] = body
		field.Push(one, if out.Magnitude > 0.1 then out else Vector3.xAxis, PotionTune.SPLASH_SHOVE)
	end
	ServerNetworkAbilities.PotionBurned.FireAll(ids)
end

-- Whether `a` and `b` are one structure (each a record of its own).
local function isSame(a: Structures.TStructure, b: Structures.TStructure?): boolean
	if not b then return false end
	return if a.Statue then a.Statue == b.Statue else a.Pod == b.Pod
end

-- Its splash heals every standing player and structure within BlastRadius of `at` (not far over or under it) by how
-- near (WitchCore.SplashHeal), what it smashes on as if at its middle. Every client is told who and what besides its
-- own teammate, whose heal the landing draws.
local function heal(bottle: TBottle, at: Vector3)
	local field = Field.Get()
	local ability = bottle.Ability
	local amount = ability.Heal or 0
	local reach = ability.BlastRadius or 0
	if amount <= 0 then return end
	local target = bottle.Target
	local targetAlly = target.Ally
	local targetPlayer = if targetAlly then targetAlly.Player else nil

	local splashed: { number }? = nil
	for _, ally in field.Standing(standing) do
		local offset = ally.Root.Position - at
		local isTarget = ally.Player == targetPlayer
		if not isTarget and math.abs(offset.Y) > PotionTune.SPLASH_HEIGHT then continue end
		local given = WitchCore.SplashHeal(amount, if isTarget then 0 else (offset * FLAT).Magnitude, reach)
		local health, max = field.HealthOf(ally.Player)
		if given <= 0 or health >= max then continue end
		field.Heal(ally.Player, given, bottle.Owner)
		if isTarget then continue end
		splashed = splashed or {}
		table.insert(splashed :: { number }, ally.InstanceId)
	end
	if splashed then ServerNetworkAbilities.PotionHealed.FireAll(splashed) end

	local mended: { Vector3 }? = nil
	for _, structure in Structures.All(structures) do
		local isTarget = isSame(structure, target.Structure)
		if not isTarget and math.abs(structure.At.Y - at.Y) > PotionTune.SPLASH_HEIGHT then continue end
		local given = WitchCore.SplashHeal(amount, if isTarget then 0 else Structures.Gap(structure, at), reach)
		if not Structures.Heal(structure, given) then continue end
		mended = mended or {}
		table.insert(mended :: { Vector3 }, Structures.Top(structure))
	end
	if mended then ServerNetworkAbilities.PotionMended.FireAll(mended) end
end

-- The bottle smashes on its target where it is now (where it was last seen, if it went down meanwhile: a heal never
-- raises a teammate, a revive is the cards'), healing round it and burning the monsters there.
local function land(bottle: TBottle)
	local at = whereIs(bottle.Target)
	if at then bottle.At = at end
	heal(bottle, bottle.At)
	burn(bottle, bottle.At)
end

-- Whether anybody standing within Range of the caster (the caster too) is hurt.
local function isAnyoneHurt(caster: Types.TCaster, ability: TData.TAbility): boolean
	local field = Field.Get()
	for _, ally in inReach(caster, ability) do
		local health, max = field.HealthOf(ally.Player)
		if max > 0 and health / max < PotionTune.HURT_BELOW then return true end
	end
	return false
end

-- Where a bottle's splash burns the most monsters within Range of the caster, the nearest the aim among the best
-- (AreaAimCore over the server's bodies), leaving out every monster within `apart` of `away` (the first bottle's
-- splash); nil for no monster there.
local function bestMonsters(
	caster: Types.TCaster,
	ability: TData.TAbility,
	aim: Vector3,
	away: Vector3?,
	apart: number
): TTarget?
	local field = Field.Get()
	local from = caster.Root.Position
	local radius = ability.BlastRadius or 0
	if radius <= 0 then return nil end

	area.Count = 0
	table.clear(areaHandles)
	for _, body in field.Bodies(from, ability.Range, candidates) do
		local at = field.Feet(body)
		if not at or not field.IsLiving(body) then continue end
		local feet = Vector3.new(at.x, at.y, at.z)
		if away and ((feet - away) * FLAT).Magnitude <= apart then continue end
		local shape = field.Shape(body)
		GunsCore.AddBody(area, feet, if shape then shape.z else 1, if shape then shape.y else PotionTune.BODY_HEIGHT)
		areaHandles[area.Count] = body
	end
	if area.Count == 0 then return nil end

	local index = AreaAimCore.Best({
		Bodies = area,
		Origin = from + Vector3.yAxis * PotionTune.HEAD_UP,
		Range = ability.Range,
		Aim = aim,
		Aimed = 0,
		Radius = radius,
		Reach = ability.Range * 2,
		IsStraight = false,
		Lob = nil,
		CastWall = function(origin: Vector3, vector: Vector3): number
			local _, length = field.Sight(origin, vector)
			return length
		end,
	})
	if index == 0 then return nil end
	return { Body = areaHandles[index] }
end

-- An empowered throw with nobody in reach hurt: both bottles at monsters, the first where the crosshair is on one or
-- where its splash burns the most, the second where its own splash burns the most of what the first's leaves. False
-- when no monster is in reach (the throw is the usual one).
local function throwAtMonsters(caster: Types.TCaster, ability: TData.TAbility, aim: Vector3, now: number): boolean
	local line = lineOf(caster, ability, aim)
	local aimed = aimedBody(caster, ability, line)
	local first: TTarget? = if aimed then { Body = aimed } else bestMonsters(caster, ability, aim, nil, 0)
	if not first then return false end
	throw(caster, first, ability, 1)

	local at = whereIs(first)
	local radius = ability.BlastRadius or 0
	local second = bestMonsters(caster, ability, aim, at, radius * AreaAimCore.Tune.EDGE * 2) or first
	twins[#twins + 1] = { Caster = caster, Target = second, Ability = ability, ThrowAt = now + PotionTune.TWIN_DELAY }
	return true
end

function PotionToss.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local empower = Empower.Of(caster.Player, now)
	local isTwin = empower ~= nil and empower.Kinds ~= nil and empower.Kinds.PotionToss == true
	-- Healing nobody needs is wasted: an empowered throw with everyone well goes at the monsters, unless it is aimed at
	-- a hurt structure.
	local isAllWell = isTwin and not isAnyoneHurt(caster, ability) and not Structures.HurtAt(aimPoint, structures)
	if isAllWell and throwAtMonsters(caster, ability, aimPoint, now) then return end

	local first = pick(caster, ability, aimPoint, nil)
	if not first then return end
	throw(caster, first, ability, 1)
	if not isTwin then return end
	-- The second to whoever is next: past the first teammate, or past the first monster or structure to the most hurt
	-- teammate.
	local second = pick(caster, ability, aimPoint, first) or first
	twins[#twins + 1] = { Caster = caster, Target = second, Ability = ability, ThrowAt = now + PotionTune.TWIN_DELAY }
end

function PotionToss.Step(now: number, _: number, _: number)
	local field = Field.Get()
	for index = #twins, 1, -1 do
		local twin = twins[index]
		if now < twin.ThrowAt then continue end
		table.remove(twins, index)
		local caster = twin.Caster
		local root = field.Root(caster.CharacterEntity)
		if not root then continue end
		caster.Root = root
		throw(caster, twin.Target, twin.Ability, 2)
	end

	for index = #bottles, 1, -1 do
		local bottle = bottles[index]
		if now < bottle.LandsAt then continue end
		table.remove(bottles, index)
		land(bottle)
	end
end

function PotionToss.Clear()
	table.clear(bottles)
	table.clear(twins)
end

function PotionToss.PlayerLeft(player: Player)
	for index = #twins, 1, -1 do
		if twins[index].Caster.Player == player then table.remove(twins, index) end
	end
end

return PotionToss :: Types.TKind
