-- The Mandrake's Spitter Pods standing on the field (PlanAbilities.md, Mandrake): Spitter Pod sprouts and feeds
-- them, Big Bite has the ones near its knot spit into it, Overgrowth erupts its giant pod among them, mends them and
-- overgrows them, a Witch heals them (Structures). A leaf: each kind reads and changes them here, and no kind reads
-- another. A pod is a ward of the field's (TField.PlaceWard: monsters route round it and bite it, so turrets draw the
-- crowd as barricades do) on the spot held for it from the moment its seed is thrown (TField.HoldWard). Every client
-- draws it from Abilities.Pod* (Utils/podFx).
--
-- A pod spits only the way its stalk faces: it turns first to a body off that way (BogCore.TurnSeconds, which every
-- client times its stalk by too) and its thorns leave when the turn is done, so nothing is ever shot behind a pod.
--
-- Built for many: a pod looks for bodies only when it can spit, every thorn of a frame is dealt where it lands in one
-- Field.Damage a owner and damage, and every spit of a frame is told in one unreliable PodsSpat.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Empower)
local Field = require(script.Parent.Field)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local PodTune = BogCore.Pod
local GIANT = BogCore.Giant
local LEVELS = BogCore.LEVELS
local BEATS = BogCore.BEATS
-- A pod is a u8 on the wire.
local IDS = 255

export type TPod = {
	Id: number,
	Owner: Player,
	-- The ability it was sprouted with (its damage, health and reach), at the level its owner had it: Spitter Pod's,
	-- or Overgrowth's for the giant.
	Ability: TData.TAbility,
	-- Its bulb's foot on the floor and the way it faces (radians about Y, its model's +Z); its level (1 to 4, or
	-- BogCore.Giant.LEVEL for the ultimate's giant pod).
	At: Vector3,
	Yaw: number,
	Level: number,
	IsGiant: boolean,
	-- The field's clock it was sprouted at, lands at and spits from; whether it stands yet.
	SproutedAt: number,
	LandsAt: number,
	ReadyAt: number,
	IsDown: boolean,
	-- Its ward once it stands (nil while the seed flies), its spot held meanwhile.
	WardId: number?,
	HoldId: number?,
	-- Its health, what it stands with, and what its ward stood with (the ward keeps its own copy: each bite and heal
	-- is told to it in that one's share, so both run out together); the step its clients were last told.
	Health: number,
	MaxHealth: number,
	WardHealth: number,
	WornStep: number,
	NextSpitAt: number,
	-- Its stalk's turn off the way it faces (radians), as its last spit left it; the giant's next glob.
	Aim: number,
	NextGlobAt: number,
}

-- A thorn in flight: dealt to its body on the field's clock `DueAt`, in its owner's name.
type THit = { DueAt: number, Owner: Player, Body: Types.TBody, Damage: number }
local HIT_STUB = table.freeze({ DueAt = 0, Owner = nil :: any, Body = nil :: any, Damage = 0 })
-- A glob in flight: a blow on every body within `Radius` of `At` when it lands.
type TGlob = { DueAt: number, Owner: Player, At: Vector3, Radius: number, Damage: number }

-- What a pod spits: thorns a spit, seconds between spits, its thorns' damage times its ability's, how fast its stalk
-- turns.
type TStats = { Thorns: number, Interval: number, Damage: number, TurnRate: number }

-- Each level's, made once.
local LEVEL_STATS: { TStats } = {}
for index, level in LEVELS do
	LEVEL_STATS[index] = table.freeze({
		Thorns = level.Thorns,
		Interval = level.Interval,
		Damage = level.Damage,
		TurnRate = PodTune.TURN_RATE,
	})
end

local Pods = {}

local Tune = table.freeze({
	-- A point this far outside a pod's footprint (flat) or over its top is still on it (the client's hit, rounded).
	ON_MARGIN = 1.2,
	-- A pod with nothing it can see in reach looks again this soon.
	LOOK_AGAIN = 0.25,
	-- At most this many bodies are looked at to find a pod's targets (no better than any other past it).
	CANDIDATES = 28,
	-- A body is aimed at its chest, this high over its feet when its shape is unknown.
	CHEST = 2.5,
	-- A thorn is not looked for past this many rays a spit.
	RAYS = 6,
})

local GIANT_STATS: TStats = table.freeze({
	Thorns = GIANT.THORNS,
	Interval = GIANT.INTERVAL,
	Damage = 1,
	TurnRate = GIANT.TURN_RATE,
})

local pods: { [number]: TPod } = {}
local nextId = 0
local hits: { THit } = {}
-- Thorn records done with, reused: a dozen pods spit a hundred thorns a second.
local spareHits: { THit } = {}
local globs: { TGlob } = {}
-- Scratch, reused so a frame allocates little.
local candidates: { Types.TBody } = {}
local picked: { Types.TBody } = {}
-- A spit's looked-at bodies: each one's flat way from the pod (radians) and its distance.
local looked: { Types.TBody } = {}
local lookedYaw: { number } = {}
local lookedDistance: { number } = {}
local around: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)
local spatPods: { number } = {}
local spatBodies: { number } = {}
-- Bodies to deal this frame, by owner then damage.
local buckets: { [Player]: { [number]: { Types.TBody } } } = {}
local freeLists: { { Types.TBody } } = {}

-- Pod `id`, if it stands (or its seed flies).
function Pods.Get(id: number): TPod?
	return pods[id]
end

-- Every pod there is, by id.
function Pods.All(): { [number]: TPod }
	return pods
end

-- `owner`'s pods, oldest first, into `out` (cleared), which is returned.
function Pods.Of(owner: Player, out: { TPod }): { TPod }
	table.clear(out)
	for _, pod in pods do
		if pod.Owner == owner then out[#out + 1] = pod end
	end
	table.sort(out, function(a, b)
		return a.SproutedAt < b.SproutedAt
	end)
	return out
end

-- The pod `point` is on (its footprint widened by ON_MARGIN, up to its top), if any: what a crosshair on one aims at.
function Pods.At(point: Vector3): TPod?
	local best, bestSq = nil, math.huge
	for _, pod in pods do
		if pod.IsGiant then continue end
		local offset = point - pod.At
		if offset.Y < -Tune.ON_MARGIN or offset.Y > BogCore.GROWN_TOP[pod.Level] + Tune.ON_MARGIN then continue end
		local reach = PodTune.HALF + Tune.ON_MARGIN
		local flatSq = offset.X * offset.X + offset.Z * offset.Z
		-- within the round its square footprint's corners make
		if flatSq <= reach * reach * 2 and flatSq < bestSq then
			best, bestSq = pod, flatSq
		end
	end

	return best
end

-- Where `pod`'s thorns leave from on the floor's frame (its mouth, its stalk turned `aim` off the way it faces).
function Pods.MouthOf(pod: TPod, aim: number?): Vector3
	local mouth = BogCore.MouthOf(pod.Level)
	local yaw = pod.Yaw + (aim or pod.Aim)
	local s, c = math.sin(yaw), math.cos(yaw)
	return pod.At + Vector3.new(mouth.Z * s, mouth.Y, mouth.Z * c)
end

-- Whether `pod` is overgrown now (its owner's Overgrowth empowers Spitter Pod).
local function isOvergrown(pod: TPod, now: number): boolean
	local empower = Empower.Of(pod.Owner, now)
	return empower ~= nil and empower.Kinds ~= nil and empower.Kinds["SpitterPod" :: TData.TAbilityKind] == true
end

local function statsOf(pod: TPod): TStats
	return if pod.IsGiant then GIANT_STATS else LEVEL_STATS[pod.Level]
end

-- How far `pod` reaches.
local function reachOf(pod: TPod): number
	if pod.IsGiant then return GIANT.REACH end
	return (pod.Ability.Radius or 0) + LEVELS[pod.Level].Reach
end

-- What `pod` stands with at its level now, grown with the wave's blows (so it lasts as long against a late crowd) and by
-- its owner's DefenseHealth (a Rock Head's).
local function maxHealthOf(pod: TPod): number
	local share = if pod.IsGiant then 1 else LEVELS[pod.Level].Health
	local field = Field.Get()
	return (pod.Ability.Health or 1) * share * field.WaveScale() * (1 + field.Stat(pod.Owner, "DefenseHealth"))
end

-- Every client told `pod`'s health when it has moved a step.
local function tellWorn(pod: TPod, isBitten: boolean)
	local share = if pod.MaxHealth > 0 then math.clamp(pod.Health / pod.MaxHealth, 0, 1) else 1
	local step = math.ceil(share * PodTune.WORN_STEPS)
	if step == pod.WornStep then return end
	pod.WornStep = step
	ServerNetworkAbilities.PodWorn.FireAll(pod.Id, math.floor(step / PodTune.WORN_STEPS * 255 + 0.5), isBitten)
end

-- `amount` of `pod`'s health given back, never past what it stands with (a Witch's heal). False when it stands whole,
-- or not at all.
function Pods.Heal(pod: TPod, amount: number): boolean
	local wardId = pod.WardId
	if not wardId or pods[pod.Id] ~= pod or pod.Health >= pod.MaxHealth or amount <= 0 then return false end
	local given = math.min(amount, pod.MaxHealth - pod.Health)
	pod.Health += given
	Field.Get().HealWard(wardId, given * pod.WardHealth / pod.MaxHealth)
	tellWorn(pod, false)
	return true
end

-- `pod` whole again (Overgrowth's mend).
function Pods.Restore(pod: TPod)
	local wardId = pod.WardId
	if not wardId or pods[pod.Id] ~= pod then return end
	pod.Health = pod.MaxHealth
	Field.Get().RestoreWard(wardId)
	tellWorn(pod, false)
end

-- `pod` fed a level: bigger, more thorns, quicker, and whole again. False at the top, or when it does not stand.
function Pods.Grow(pod: TPod): boolean
	if pods[pod.Id] ~= pod or not pod.WardId or pod.IsGiant or pod.Level >= #LEVELS then return false end
	pod.Level += 1
	pod.MaxHealth = maxHealthOf(pod)
	pod.Health = pod.MaxHealth
	Field.Get().RestoreWard(pod.WardId :: number)
	pod.WornStep = PodTune.WORN_STEPS
	ServerNetworkAbilities.PodGrown.FireAll(pod.Id, pod.Level)
	return true
end

-- A pod withers (`isQuiet`: it only goes, a new run's or a leaver's): its ward comes down and every client sees it go.
function Pods.Remove(pod: TPod, isQuiet: boolean)
	if pods[pod.Id] ~= pod then return end
	pods[pod.Id] = nil
	local field = Field.Get()
	local wardId = pod.WardId
	pod.WardId = nil
	if wardId then field.RemoveWard(wardId) end
	local holdId = pod.HoldId
	pod.HoldId = nil
	if holdId then field.FreeHold(holdId) end
	ServerNetworkAbilities.PodWithered.FireAll(pod.Id, isQuiet)
end

-- A bite on `pod`: its share of the ward's copy is what lands there.
local function onBitten(pod: TPod, damage: number): number
	if pods[pod.Id] ~= pod or pod.MaxHealth <= 0 then return 0 end
	pod.Health = math.max(pod.Health - damage, 0)
	if pod.Health > 0 then tellWorn(pod, true) end
	return damage * pod.WardHealth / pod.MaxHealth
end

-- `pod`'s seed has landed: it stands as a ward from now on, or withers at once with no spot held for it.
local function stand(pod: TPod)
	pod.IsDown = true
	local field = Field.Get()
	local holdId = pod.HoldId
	pod.HoldId = nil
	if not holdId then
		Pods.Remove(pod, false)
		return
	end
	pod.MaxHealth = maxHealthOf(pod)
	pod.Health = pod.MaxHealth
	pod.WardHealth = pod.MaxHealth
	pod.WardId = field.PlaceWard(
		holdId,
		if pod.IsGiant then GIANT.HEIGHT else PodTune.HEIGHT,
		pod.WardHealth,
		function(_: Types.TBody, damage: number): number
			return onBitten(pod, damage)
		end,
		function()
			pod.WardId = nil
			Pods.Remove(pod, false)
		end
	)
	if not pod.WardId then Pods.Remove(pod, false) end
end

-- A new pod of `owner`'s sprouted with `ability` at `at` facing `yaw` (a TField.WardSpot for its outline), its seed
-- landing `flight` seconds after the field's clock `now`, its spot held until then. Their oldest withers first when
-- they already stand BogCore.Pod.LIMIT. With `isGiant` it is the ultimate's giant pod (none of the limit), coming up out
-- of the floor at `flight`. Every client sees it come.
function Pods.Sprout(
	owner: Player,
	ownerId: number,
	ability: TData.TAbility,
	at: Vector3,
	yaw: number,
	now: number,
	flight: number,
	isGiant: boolean?
): TPod
	if not isGiant then
		local mine = Pods.Of(owner, {})
		local count = 0
		for _, pod in mine do
			if not pod.IsGiant then
				count += 1
			end
		end
		for _, pod in mine do
			if count < PodTune.LIMIT then break end
			if pod.IsGiant then continue end
			Pods.Remove(pod, false)
			count -= 1
		end
	end
	repeat
		nextId = nextId % IDS + 1
	until not pods[nextId]

	local level = if isGiant then GIANT.LEVEL else 1
	local pod: TPod = {
		Id = nextId,
		Owner = owner,
		Ability = ability,
		At = at,
		Yaw = yaw,
		Level = level,
		IsGiant = isGiant == true,
		SproutedAt = now,
		LandsAt = now + flight,
		ReadyAt = now + flight + (if isGiant then GIANT.READY else PodTune.READY),
		IsDown = false,
		WardId = nil,
		HoldId = if isGiant
			then Field.Get().HoldWard(at, GIANT.HALF, BogCore.GIANT_OUTLINE, yaw)
			else Field.Get().HoldWard(at, PodTune.HALF, BogCore.OUTLINE, yaw),
		Health = 0,
		MaxHealth = 0,
		WardHealth = 0,
		WornStep = PodTune.WORN_STEPS,
		NextSpitAt = 0,
		Aim = 0,
		NextGlobAt = if isGiant then now + flight + GIANT.READY + GIANT.GLOB_EVERY * 0.5 else math.huge,
	}
	pods[nextId] = pod
	ServerNetworkAbilities.PodSprouted.FireAll(nextId, ownerId, at, yaw, level, flight)
	return pod
end

-- Whether a thorn from `mouth` reaches `body`'s chest with nothing in the way.
local function inSight(body: Types.TBody, mouth: Vector3): boolean
	local field = Field.Get()
	local feet = field.Feet(body)
	if not feet then return false end
	local shape = field.Shape(body)
	local chest = Vector3.new(feet.x, feet.y + (if shape then shape.x else Tune.CHEST), feet.z)
	return field.Sight(mouth, chest - mouth) == nil
end

-- `pod`'s targets among `list` into `picked` (cleared): how many. The first is the body nearest once a turn to it is
-- paid for (TURN_COST studs a radian off its stalk's way), in sight of its mouth turned to it; the rest of a volley the
-- nearest in sight within CONE of the first's way, so the volley goes one way. At most `count`.
local function pickTargets(pod: TPod, list: { Types.TBody }, count: number): number
	local field = Field.Get()
	local from = pod.At
	local seen = 0
	table.clear(picked)
	for _, body in list do
		if seen >= Tune.CANDIDATES then break end
		if not field.IsLiving(body) then continue end
		local feet = field.Feet(body)
		if not feet then continue end
		local dx, dz = feet.x - from.X, feet.z - from.Z
		seen += 1
		looked[seen] = body
		lookedYaw[seen] = math.atan2(dx, dz)
		lookedDistance[seen] = math.sqrt(dx * dx + dz * dz)
	end
	for index = #looked, seen + 1, -1 do
		looked[index] = nil
	end
	if seen == 0 then return 0 end

	-- the first: cheapest to turn to and near, in sight
	local rays = 0
	local firstYaw = 0
	local chosen = 0
	while rays < Tune.RAYS do
		local best, bestScore = 0, math.huge
		for index = 1, seen do
			if lookedDistance[index] < 0 then continue end
			local turn = math.abs(BogCore.Wrap(lookedYaw[index] - pod.Yaw - pod.Aim))
			local score = lookedDistance[index] + turn * PodTune.TURN_COST
			if score < bestScore then
				best, bestScore = index, score
			end
		end
		if best == 0 then break end
		rays += 1
		local aim = BogCore.Wrap(lookedYaw[best] - pod.Yaw)
		if inSight(looked[best], Pods.MouthOf(pod, aim)) then
			chosen = best
			firstYaw = lookedYaw[best]
			break
		end
		lookedDistance[best] = -1
	end
	if chosen == 0 then return 0 end
	picked[1] = looked[chosen]
	lookedDistance[chosen] = -1

	-- the rest: the nearest within the cone of the first's way, in sight
	local mouth = Pods.MouthOf(pod, BogCore.Wrap(firstYaw - pod.Yaw))
	while #picked < count and rays < Tune.RAYS do
		local best, bestDistance = 0, math.huge
		for index = 1, seen do
			local distance = lookedDistance[index]
			if distance < 0 or math.abs(BogCore.Wrap(lookedYaw[index] - firstYaw)) > PodTune.CONE then continue end
			if distance < bestDistance then
				best, bestDistance = index, distance
			end
		end
		if best == 0 then break end
		rays += 1
		lookedDistance[best] = -1
		if inSight(looked[best], mouth) then picked[#picked + 1] = looked[best] end
	end

	return #picked
end

-- `pod` spits its volley: it turns to the first of `targets` (`count` of them), then thorn by thorn at them (round
-- again when there are fewer than its thorns), each told to every client and dealt where it lands, after the turn and
-- the clip's Fire. Its next spit is due an interval after the turn.
local function volley(pod: TPod, targets: { Types.TBody }, count: number, now: number)
	local field = Field.Get()
	local stats = statsOf(pod)
	local first = field.Feet(targets[1])
	if not first then return end
	local aim = BogCore.Wrap(math.atan2(first.x - pod.At.X, first.z - pod.At.Z) - pod.Yaw)
	local turn = BogCore.TurnSeconds(BogCore.Wrap(aim - pod.Aim), stats.TurnRate)
	pod.Aim = aim
	local overgrown = isOvergrown(pod, now)
	local damage = (pod.Ability.Damage or 0)
		* stats.Damage
		* (if overgrown and not pod.IsGiant then PodTune.OVERGROWN_DAMAGE else 1)
	local mouth = Pods.MouthOf(pod)
	local fireAt = now + turn + (if pod.IsGiant then BEATS.GiantSpitFire else BEATS.SpitFire)
	for thorn = 1, stats.Thorns do
		local body = targets[(thorn - 1) % count + 1]
		local feet = field.Feet(body)
		local id = field.Id(body)
		if not feet or not id then continue end
		local distance = (Vector3.new(feet.x, feet.y + Tune.CHEST, feet.z) - mouth).Magnitude
		local hit = table.remove(spareHits) or (table.clone(HIT_STUB) :: THit)
		hit.DueAt = fireAt + distance / PodTune.THORN_SPEED
		hit.Owner = pod.Owner
		hit.Body = body
		hit.Damage = damage
		hits[#hits + 1] = hit
		spatPods[#spatPods + 1] = pod.Id
		spatBodies[#spatBodies + 1] = id
	end
	local rate = if overgrown and not pod.IsGiant then PodTune.OVERGROWN_RATE else 1
	pod.NextSpitAt = now + turn + stats.Interval / rate
end

-- The giant's glob: a bud's ball of sap thrown at the feet of the body in its reach with the most bodies round it,
-- landing GLOB_FLIGHT later as a blow on every body within its ability's Radius. Picked as it is thrown, never as its
-- ball begins to fill: every client fills it on this timing by itself (BogCore.Giant), so the crowd it lands on is the
-- crowd there now.
local function glob(pod: TPod, now: number)
	local field = Field.Get()
	local radius = pod.Ability.Radius or 6
	local best: Vector3? = nil
	local bestCount = 0
	local seen = 0
	for _, body in field.Bodies(pod.At, GIANT.REACH, candidates) do
		if seen >= Tune.CANDIDATES then break end
		local feet = field.Feet(body)
		if not feet or not field.IsLiving(body) then continue end
		seen += 1
		local spot = Vector3.new(feet.x, feet.y, feet.z)
		local crowd = #field.Bodies(spot, radius, around)
		if crowd > bestCount then
			best, bestCount = spot, crowd
		end
	end
	if not best then return end
	globs[#globs + 1] = {
		DueAt = now + GIANT.GLOB_FLIGHT,
		Owner = pod.Owner,
		At = best,
		Radius = radius,
		Damage = (pod.Ability.Damage or 0) * GIANT.GLOB_SHARE,
	}
	ServerNetworkAbilities.PodGlobbed.FireAll(pod.Id, best, GIANT.GLOB_FLIGHT)
end

local function landGlobs(now: number)
	local field = Field.Get()
	for index = #globs, 1, -1 do
		local g = globs[index]
		if g.DueAt > now then continue end
		table.remove(globs, index)
		if not g.Owner.Parent then continue end
		local struck = field.Bodies(g.At, g.Radius, around, true)
		if #struck == 0 then continue end
		field.Damage(getCharacterEntityFromPlayer(g.Owner), struck, g.Damage)
		field.Slow(struck, GIANT.GLOB_SLOW, GIANT.GLOB_SLOW_SECONDS)
	end
end

-- The giant's slam as it erupts (Overgrowth's, on the Erupt clip's Slam): every body within `radius` of it hurt by
-- `damage`, thrown up and shoved out.
function Pods.Slam(pod: TPod, radius: number, damage: number)
	local field = Field.Get()
	local struck = field.Bodies(pod.At, radius + GIANT.HALF, around, true)
	if #struck == 0 then return end
	field.Damage(getCharacterEntityFromPlayer(pod.Owner), struck, damage)
	for _, body in struck do
		local feet = if field.IsLiving(body) then field.Feet(body) else nil
		if not feet then continue end
		local out = Vector3.new(feet.x - pod.At.X, 0, feet.z - pod.At.Z)
		local way = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
		one[1] = body
		field.Push(one, way, GIANT.SLAM_SHOVE)
	end
	field.Toss(struck, GIANT.SLAM_TOSS)
end

-- Every pod of `owner`'s standing within `reach` of `at` spits a whole volley into `bodies` now, whether it is due or
-- not (Big Bite's snap). How many did.
function Pods.VolleyAt(owner: Player, at: Vector3, reach: number, bodies: { Types.TBody }, now: number): number
	local count = 0
	for _, pod in pods do
		if pod.Owner ~= owner or not pod.WardId or now < pod.ReadyAt then continue end
		local offset = pod.At - at
		if offset.X * offset.X + offset.Z * offset.Z > reach * reach then continue end
		local found = pickTargets(pod, bodies, statsOf(pod).Thorns)
		if found == 0 then continue end
		volley(pod, picked, found, now)
		count += 1
	end

	return count
end

-- A body list to deal, from the free ones.
local function takeList(): { Types.TBody }
	local list = freeLists[#freeLists]
	if list then
		freeLists[#freeLists] = nil
		return list
	end
	return {}
end

-- The thorns due by `now`, each owner's of one damage dealt in one blow.
local function dealDue(now: number)
	local field = Field.Get()
	local count = #hits
	if count == 0 then return end

	local index = 1
	while index <= count do
		local hit = hits[index]
		if hit.DueAt > now then
			index += 1
			continue
		end
		hits[index] = hits[count]
		hits[count] = nil
		count -= 1
		local owner, body, damage = hit.Owner, hit.Body, hit.Damage
		hit.Body = nil
		spareHits[#spareHits + 1] = hit
		if not owner.Parent or not field.IsLiving(body) then continue end
		local byDamage = buckets[owner]
		if not byDamage then
			byDamage = {}
			buckets[owner] = byDamage
		end
		local list = byDamage[damage]
		if not list then
			list = takeList()
			byDamage[damage] = list
		end
		list[#list + 1] = body
	end

	for owner, byDamage in buckets do
		local characterEntity = getCharacterEntityFromPlayer(owner)
		for damage, list in byDamage do
			field.Damage(characterEntity, list, damage)
			table.clear(list)
			freeLists[#freeLists + 1] = list
		end
		table.clear(byDamage)
	end
	table.clear(buckets)
end

-- Each frame the field runs: seeds land, pods that can spit look for bodies and spit, thorns land, and every spit of
-- the frame is told at once.
function Pods.Step(now: number)
	local field = Field.Get()
	for _, pod in pods do
		if not pod.IsDown then
			if now >= pod.LandsAt then stand(pod) end
			continue
		end
		if not pod.WardId or now < pod.ReadyAt then continue end
		if pod.IsGiant and now >= pod.NextGlobAt then
			pod.NextGlobAt = now + GIANT.GLOB_EVERY
			glob(pod, now)
		end
		if now < pod.NextSpitAt then continue end
		local found = pickTargets(pod, field.Bodies(pod.At, reachOf(pod), candidates), statsOf(pod).Thorns)
		if found == 0 then
			pod.NextSpitAt = now + Tune.LOOK_AGAIN
			continue
		end
		volley(pod, picked, found, now)
	end

	landGlobs(now)
	dealDue(now)
	if #spatPods == 0 then return end
	ServerNetworkAbilities.PodsSpat.FireAll(spatPods, spatBodies)
	table.clear(spatPods)
	table.clear(spatBodies)
end

-- A body is leaving the field: the thorns flying at it hit nothing (its entity may be given to a new body).
function Pods.BodyRemoving(body: Types.TBody)
	for index = #hits, 1, -1 do
		local hit = hits[index]
		if hit.Body ~= body then continue end
		hits[index] = hits[#hits]
		hits[#hits] = nil
		hit.Body = nil
		spareHits[#spareHits + 1] = hit
	end
end

-- Every pod goes, harming nothing (a new run).
function Pods.Clear()
	for _, pod in pods do
		Pods.Remove(pod, true)
	end
	table.clear(hits)
	table.clear(globs)
end

-- `owner`'s pods wither (`isQuiet`: they only go).
function Pods.RemoveOf(owner: Player, isQuiet: boolean)
	for _, pod in pods do
		if pod.Owner == owner then Pods.Remove(pod, isQuiet) end
	end
end

-- `player`'s pods go (they left).
function Pods.PlayerLeft(player: Player)
	Pods.RemoveOf(player, true)
	for index = #hits, 1, -1 do
		if hits[index].Owner ~= player then continue end
		hits[index] = hits[#hits]
		hits[#hits] = nil
	end
end

return Pods
