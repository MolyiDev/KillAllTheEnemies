-- The Nest Walker and its eggs as this client draws them. The eggs are bodies the server tells apart (NestEgg) with no rig
-- of their own: they are bones of their walker's, so each egg's row is put on its bone every frame (what this client
-- aims at and draws a blow on), and one gone keeps the last frame of its own clip for as long as she is drawn. What each
-- moment throws is walkerFx's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local walkerFx = require(script.Parent.Parent.Parent.Parent.Utils.walkerFx)
local Types = require(script.Parent.Parent.Types)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local walkerTune = require(ReplicatedStorage.Shared.Utils.walkerTune)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local FLAT = Vector3.new(1, 0, 1)
-- Her hoofs' points off the two bones that carry a pair of legs each (the rig's `places`).
local HOOFS: { [string]: { Bone: string, Offset: Vector3 } } = table.freeze({
	FL = table.freeze({ Bone = "LegsA", Offset = Vector3.new(8.786, -8.25, 6.559) }),
	FR = table.freeze({ Bone = "LegsB", Offset = Vector3.new(-8.786, -8.25, 6.559) }),
	BL = table.freeze({ Bone = "LegsB", Offset = Vector3.new(8.661, -8.25, -6.434) }),
	BR = table.freeze({ Bone = "LegsA", Offset = Vector3.new(-8.661, -8.25, -6.434) }),
})
type TFootfall = { At: number, Hoof: string }
-- When in her Walk clip each hoof lands (seconds of the clip).
local FOOTFALLS: { TFootfall } = table.freeze({
	table.freeze({ At = 0, Hoof = "BR" }),
	table.freeze({ At = 0.156, Hoof = "FL" }),
	table.freeze({ At = 0.65, Hoof = "BL" }),
	table.freeze({ At = 0.806, Hoof = "FR" }),
})

local Tune = table.freeze({
	-- Her steps are drawn this near the camera's focus.
	STEPS_SEEN = 100,
	-- An egg's clip is stopped here, by when it is gone for good, before its end drops the pose.
	POPPED_AT = 0.26,
	HATCHED_AT = 1.3,
	STRAIN_EVERY = 0.13,
	SHED_EVERY = 0.05,
	FUME_EVERY = 0.22,
	-- An egg is some walker's when it rides within this of where hers would.
	EGG_NEAR = 5,
	-- A row is moved only past this.
	EGG_MOVED = 0.03,
	-- Her Stomp lifts her fore hoofs here, seconds into it; her Spawn brings her body out here.
	LIFTS_AT = 0.3,
	OUT_AT = 1.5,
	-- Her Death clip: a fore knee gives, her belly lands, her head.
	KNEE_AT = 0.92,
	BELLY_AT = 1.72,
	HEAD_AT = 2.38,
	-- The eggs left on her burst under her weight, this long between two.
	LEFT_EVERY = 0.09,
	-- The hatchling's leap in its Pounce clip: from where it is off the floor to its landing.
	LEAP_FROM = 0.45,
	LEAP_TO = 1,
})

type TWalker = {
	State: number,
	-- Each egg gone by its number: which clip holds it gone, when that is stopped, and whether it is.
	Gone: { [number]: { Clip: string, StopAt: number, IsStopped: boolean } },
	-- The attack whose clip she is in and when it began.
	Index: number,
	ClipAt: number,
	IsDown: boolean,
	-- Counts her moves, so what one owes is dropped once another has begun.
	Move: number,
	Stride: number,
	-- The egg opening, when it does, and its next strain.
	Hatching: number,
	OutAt: number,
	NextStrain: number,
	NextFume: number,
}
type TFlight = { From: vector, To: vector, LeftAt: number, NextShed: number, HasClip: boolean }

-- Asked for every egg every frame: never put together there.
local EGG_BONES: { string } = {}
for number = 1, walkerTune.EGGS do
	EGG_BONES[number] = `Egg{number}`
end

local walkers: { [number]: TWalker } = {}
-- Each egg's number and the walker it was last seen on.
local eggs: { [number]: { Number: number, Walker: number? } } = {}
local flights: { [number]: TFlight } = {}
local clock = 0
local random = Random.new()

local function hoofAt(id: number, name: string): Vector3?
	local hoof = HOOFS[name]
	local bone = EnemiesController.BoneOf(id, hoof.Bone)
	local ground = EnemiesController.GetCFrame(id)
	if not bone or not ground then return nil end
	local at = bone * hoof.Offset
	return Vector3.new(at.X, ground.Position.Y, at.Z)
end

-- Where egg `number` of walker `id` is as drawn, or as the server has it.
local function eggAt(id: number, number: number): Vector3?
	local bone = EnemiesController.BoneOf(id, EGG_BONES[number])
	if bone then return bone.Position end
	local ground = EnemiesController.GetCFrame(id)
	local spot = walkerTune.EGG_SPOTS[number]
	return if ground then ground * (Vector3.new(spot.x, spot.y + walkerTune.EGG_FOOT, spot.z)) else nil
end

-- Egg `number` of walker `id` held gone: its clip stopped near its end. Never left to run out (it would drop the pose),
-- and played as a loop at no speed, so no change of the match's clock sets it going.
local function stopEgg(id: number, number: number)
	local gone = walkers[id].Gone[number]
	local track = EnemiesController.PlayClip(id, gone.Clip, { IsLooped = true, Speed = 0, Fade = 0 })
	-- Its clip or its rig still loading: tried again next frame.
	if not track or track.Length <= 0 then return end
	track.TimePosition = track.Length * 0.96
	gone.IsStopped = true
end

-- Every egg her state says is gone, shown gone at once unless its own end is on (`Gone` has it already).
local function takeGone(walker: TWalker)
	for number = 1, walkerTune.EGGS do
		if walker.Gone[number] or not walkerTune.IsGone(walker.State, number) then continue end
		walker.Gone[number] = { Clip = `Popped{number}`, StopAt = clock, IsStopped = false }
	end
end

local function later(id: number, seconds: number, run: (walker: TWalker) -> ())
	local walker = walkers[id]
	if not walker then return end
	local move = walker.Move
	creatureFx.Later(seconds, function()
		if walkers[id] == walker and walker.Move == move then run(walker) end
	end)
end

local function setDown(id: number, walker: TWalker, isDown: boolean)
	if walker.IsDown == isDown then return end
	walker.IsDown = isDown
	local entity = EnemyWorldRef:Search(id)
	if entity then setAimPieces(entity, if isDown then walkerTune.DOWN else nil) end
end

local function enrage(id: number)
	EnemiesController.SetWalkPace(id, walkerTune.RAGE_PACE)
end

-- Dust and a thud under each hoof as her Walk clip sets it down.
local function stepStride(id: number, walker: TWalker, focus: Vector3)
	local ground = EnemiesController.GetCFrame(id)
	if not ground or (ground.Position - focus).Magnitude > Tune.STEPS_SEEN then return end
	local track = EnemiesController.GetTrack(id, "Walk")
	if not track or not track.IsPlaying or walker.Index > 0 then
		walker.Stride = -1
		return
	end
	local at, last = track.TimePosition, walker.Stride
	walker.Stride = at
	if last < 0 then return end
	for _, fall in FOOTFALLS do
		local isPast = if at >= last then fall.At > last and fall.At <= at else fall.At > last or fall.At <= at
		if not isPast then continue end
		local hoof = hoofAt(id, fall.Hoof)
		if hoof then walkerFx.Footfall(hoof) end
	end
end

local function stepWalker(id: number, walker: TWalker, focus: Vector3)
	for number, gone in walker.Gone do
		if not gone.IsStopped and clock >= gone.StopAt then stopEgg(id, number) end
	end

	if walker.Index > 0 then
		local t = clock - walker.ClipAt
		setDown(id, walker, walkerTune.Lift(walker.Index, t) < walkerTune.DOWN_FROM)
		if t >= walkerTune.CLIP_LENGTHS[walker.Index] then walker.Index = 0 end
	end
	if walker.Hatching > 0 and clock >= walker.NextStrain and clock < walker.OutAt then
		local u = 1 - (walker.OutAt - clock) / walkerTune.HATCH_OUT
		-- Quicker and quicker.
		walker.NextStrain = clock + Tune.STRAIN_EVERY * (1.3 - 0.8 * u)
		local at = eggAt(id, walker.Hatching)
		if at then walkerFx.Strain(at, u) end
	end
	if walker.State == walkerTune.ALL_GONE and clock >= walker.NextFume then
		walker.NextFume = clock + Tune.FUME_EVERY * random:NextNumber(0.7, 1.3)
		local ground = EnemiesController.GetCFrame(id)
		local body = EnemiesController.BoneOf(id, "Body")
		if ground and body and (ground.Position - focus).Magnitude < Tune.STEPS_SEEN then
			local spot = walkerTune.EGG_SPOTS[random:NextInteger(1, walkerTune.EGGS)]
			walkerFx.Fume(body * Vector3.new(spot.x, 3.2, spot.z))
		end
	end
	stepStride(id, walker, focus)
end

-- The walker egg `number` at `at` rides: the one whose own egg of that number would be nearest.
local function walkerOf(number: number, at: Vector3): number?
	local best: number? = nil
	local bestFar = Tune.EGG_NEAR
	local spot = walkerTune.EGG_SPOTS[number]
	if not spot then return nil end
	for id in walkers do
		local ground = EnemiesController.GetCFrame(id)
		if not ground then continue end
		local far = ((ground * Vector3.new(spot.x, spot.y, spot.z) - at) * FLAT).Magnitude
		if far >= bestFar then continue end
		best, bestFar = id, far
	end

	return best
end

local function stepEggs()
	for id, egg in eggs do
		local entity = EnemyWorldRef:Search(id)
		local sent = EnemiesController.GetPosition(id)
		if not entity or not sent then continue end
		local walkerId = egg.Walker
		if not walkerId or not walkers[walkerId] then
			walkerId = walkerOf(egg.Number, sent)
			egg.Walker = walkerId
		end
		local at = if walkerId then eggAt(walkerId, egg.Number) else nil
		local foot = if at then at - Vector3.yAxis * walkerTune.EGG_FOOT else sent
		local was = EnemyWorld:get(entity, Components.CFrame)
		if was and (was.Position - foot).Magnitude < Tune.EGG_MOVED then continue end
		EnemyWorld:set(entity, Components.CFrame, CFrame.new(foot))
	end
end

local function toVector3(at: vector): Vector3
	return Vector3.new(at.x, at.y, at.z)
end

-- A hatchling drawn along its throw, as the server moves it: its packets are ten a second.
local function throwYoung(id: number, from: Vector3, to: Vector3, seconds: number)
	if not EnemiesController.GetPosition(id) then return end
	local skipRise = EnemiesController.Creatures.SkipRise
	if skipRise then skipRise(id) end
	local start, finish = vector.create(from.X, from.Y, from.Z), vector.create(to.X, to.Y, to.Z)
	local flight: TFlight = { From = start, To = finish, LeftAt = clock, NextShed = 0, HasClip = false }
	flights[id] = flight
	local facing = math.atan2(to.X - from.X, to.Z - from.Z)
	EnemiesController.Drive(id, function(): CFrame?
		if flights[id] ~= flight then return nil end
		local share = math.clamp((clock - flight.LeftAt) / seconds, 0, 1)
		-- Nose up off her back, down onto the floor.
		local pitch = math.rad(-38 + 60 * share) * (1 - share ^ 6)
		return CFrame.new(toVector3(walkerTune.FlightPoint(start, finish, share)))
			* CFrame.Angles(0, facing, 0)
			* CFrame.Angles(pitch, 0, 0)
	end)
	creatureFx.Later(seconds, function()
		if flights[id] == flight then flights[id] = nil end
		walkerFx.Land(to)
	end)
end

local function stepFlights()
	for id, flight in flights do
		local share = (clock - flight.LeftAt) / walkerTune.FLIGHT_SECONDS
		-- Its rig may come a frame or two after it does.
		if not flight.HasClip then
			local span = Tune.LEAP_TO - Tune.LEAP_FROM
			local track =
				EnemiesController.PlayClip(id, "Pounce", { Speed = span / walkerTune.FLIGHT_SECONDS, Fade = 0 })
			if track and track.Length > 0 then
				track.TimePosition = Tune.LEAP_FROM + span * math.clamp(share, 0, 0.9)
				flight.HasClip = true
			end
		end
		if clock < flight.NextShed then continue end
		flight.NextShed = clock + Tune.SHED_EVERY
		walkerFx.Shed(toVector3(walkerTune.FlightPoint(flight.From, flight.To, math.clamp(share, 0, 1))))
	end
end

-- She falls: her knee, her belly with every egg left on her, her head. Her corpse is on the rig it died in, so each
-- place is read off its bones, and its eggs' clips are set going there: it has no row to ask by any more.
local function die(id: number, walker: TWalker, at: Vector3)
	local death = EnemiesController.GetTrack(id, "Death")
	local model = EnemiesController.GetModel(id)
	-- Blown apart, she leaves nothing to fall.
	if not death or not death.IsPlaying or not model then return end
	local tracks: { [number]: AnimationTrack } = {}
	local spots: { [number]: Bone } = {}
	for number = 1, walkerTune.EGGS do
		local isGone = walker.Gone[number] ~= nil
		local name = if isGone then walker.Gone[number].Clip else `Popped{number}`
		local track = EnemiesController.PlayClip(id, name, {
			IsLooped = true,
			Speed = 0,
			Fade = 0,
			Priority = Enum.AnimationPriority.Action4,
		})
		if track and isGone and track.Length > 0 then track.TimePosition = track.Length * 0.96 end
		local bone = model:FindFirstChild(`Egg{number}`, true)
		if isGone or not track or not bone or not bone:IsA("Bone") then continue end
		tracks[number], spots[number] = track, bone
	end

	local head = model:FindFirstChild("Head", true)
	local body = model:FindFirstChild("Body", true)
	local function floorUnder(bone: Instance?): Vector3?
		if not bone or not bone:IsA("Bone") then return nil end
		local spot = bone.TransformedWorldCFrame.Position
		return if ((spot - at) * FLAT).Magnitude < 20 then Vector3.new(spot.X, at.Y, spot.Z) else nil
	end
	creatureFx.Later(Tune.KNEE_AT, function()
		local spot = floorUnder(head)
		if spot then walkerFx.Fall(spot, 0.4) end
	end)
	creatureFx.Later(Tune.BELLY_AT, function()
		local spot = floorUnder(body)
		if spot then walkerFx.Fall(spot, 1) end
	end)
	creatureFx.Later(Tune.HEAD_AT, function()
		local spot = floorUnder(head)
		if spot then walkerFx.Fall(spot, 0.35) end
	end)

	local order = 0
	for number, track in tracks do
		creatureFx.Later(Tune.BELLY_AT + order * Tune.LEFT_EVERY, function()
			local bone = spots[number]
			if not floorUnder(bone) then return end
			walkerFx.EggPop(bone.TransformedWorldCFrame.Position)
			track:AdjustSpeed(1)
			creatureFx.Later(Tune.POPPED_AT, function()
				-- Its rig given to another body meanwhile, its clips were stopped with it.
				if track.IsPlaying then track:AdjustSpeed(0) end
			end)
		end)
		order += 1
	end
end

local NestWalker: Types.TCreatureKind = {
	Added = function(id: number, enemyData: TData.TEnemy, at: Vector3, state: number, isArriving: boolean)
		if enemyData.Id == EEnemiesIds.NestEgg then
			eggs[id] = { Number = state, Walker = nil }
			return
		end

		walkers[id] = {
			State = state,
			Gone = {},
			Index = 0,
			ClipAt = 0,
			IsDown = false,
			Move = 0,
			Stride = -1,
			Hatching = 0,
			OutAt = 0,
			NextStrain = 0,
			NextFume = 0,
		}
		if state ~= 0 then
			EnemiesController.KeepPosed(id, true)
			takeGone(walkers[id])
			if state == walkerTune.ALL_GONE then enrage(id) end
		end
		if not isArriving then return end
		later(id, Tune.OUT_AT, function()
			walkerFx.Fall(at, 1)
		end)
	end,
	Removed = function(id: number, at: Vector3?, isKilled: boolean)
		if eggs[id] then
			eggs[id] = nil
			return
		end
		local walker = walkers[id]
		if not walker then return end
		if isKilled and at then die(id, walker, at) end
		walkers[id] = nil
	end,
	-- Every clip was stopped with it: what is gone is put back gone.
	Posed = function(id: number)
		local walker = walkers[id]
		if not walker then return end
		for _, gone in walker.Gone do
			gone.IsStopped = false
		end
		takeGone(walker)
	end,
	State = function(id: number, state: number)
		local egg = eggs[id]
		if egg then
			egg.Number = state
			return
		end
		local walker = walkers[id]
		if not walker then return end
		walker.State = state
		-- Posed however far she stands: past the clips' distance a gone egg would stand whole on her again.
		EnemiesController.KeepPosed(id, state ~= 0)
		if state == walkerTune.ALL_GONE then enrage(id) end
		-- Its act comes with it (a pop, or the opening begun a second ago): what says neither is only shown gone.
		creatureFx.Later(0.1, function()
			if walkers[id] == walker and walker.State == state then takeGone(walker) end
		end)
	end,
	AttackStarted = function(id: number, index: number, attack: TData.TEnemyAttack)
		local walker = walkers[id]
		if not walker then return end
		walker.Move += 1
		walker.Index = index
		walker.ClipAt = clock
		if index == walkerTune.STOMP then
			later(id, Tune.LIFTS_AT, function()
				for _, name in { "FL", "FR" } do
					local hoof = hoofAt(id, name)
					if hoof then walkerFx.Lift(hoof) end
				end
			end)
			later(id, attack.Delay, function()
				local left, right = hoofAt(id, "FL"), hoofAt(id, "FR")
				local ground = EnemiesController.GetCFrame(id)
				if left and right and ground then walkerFx.Stomp({ left, right }, (ground.ZVector * FLAT).Unit) end
			end)
			return
		end
		later(id, attack.Delay, function()
			local ground = EnemiesController.GetCFrame(id)
			if ground then walkerFx.Crush(ground.Position, attack.Radius or 7) end
		end)
	end,
	Acted = function(id: number, act: number, at: Vector3, to: Vector3, seconds: number, other: number)
		local walker = walkers[id]
		if act == ECreatureActs.EggPopped then
			local spot = if walker then eggAt(id, other) else nil
			walkerFx.EggPop(spot or at)
			if not walker then return end
			if walker.Hatching == other then
				walker.Hatching = 0
				EnemiesController.StopClip(id, `Hatch{other}`, 0)
			end
			EnemiesController.PlayClip(id, `Popped{other}`, { IsLooped = true })
			walker.Gone[other] = { Clip = `Popped{other}`, StopAt = clock + Tune.POPPED_AT, IsStopped = false }
			if seconds <= 0 then return end
			-- She buckles away from the side it was on: the odd eggs ride her left.
			walker.Move += 1
			EnemiesController.StopClip(id, "Brood", 0.1)
			EnemiesController.PlayClip(id, if other % 2 == 1 then "GrieveL" else "GrieveR", { Fade = 0.08 })
			EnemiesController.Say(id, "Grieve", spot or at)
		elseif act == ECreatureActs.EggHatching then
			if not walker then return end
			walker.Hatching = other
			walker.OutAt = clock + seconds
			walker.NextStrain = clock
			local clip = `Hatch{other}`
			EnemiesController.PlayClip(id, clip, { IsLooped = true })
			EnemiesController.PlayClip(id, "Brood")
			EnemiesController.Say(id, "Hatch", at)
			creatureFx.Later(seconds, function()
				if walkers[id] ~= walker or walker.Hatching ~= other then return end
				walker.Hatching = 0
				walker.Gone[other] = { Clip = clip, StopAt = clock + Tune.HATCHED_AT - seconds, IsStopped = false }
				local spot = eggAt(id, other)
				if spot then walkerFx.Hatch(spot) end
			end)
		elseif act == ECreatureActs.EggFlung then
			throwYoung(other, at, to, seconds)
		end
	end,
	Hurt = function(id: number, at: Vector3, from: Vector3?): boolean
		if eggs[id] then walkerFx.EggHit(at, from) end
		return false
	end,
	Warm = walkerFx.Warm,
	Step = function(dt: number)
		clock += dt
		local camera = Workspace.CurrentCamera
		if camera then
			local focus = camera.Focus.Position
			for id, walker in walkers do
				stepWalker(id, walker, focus)
			end
		end
		if next(eggs) ~= nil then stepEggs() end
		if next(flights) ~= nil then stepFlights() end
		walkerFx.Step()
	end,
}

return NestWalker
