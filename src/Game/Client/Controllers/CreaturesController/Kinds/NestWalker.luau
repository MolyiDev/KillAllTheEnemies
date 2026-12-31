-- The Nest Walker as this client draws it: its steps, its blows, its fall, the eggs it throws (the ones on its back are its
-- model's) and the young that leap out of them. What each moment throws is walkerFx's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local lobbedBlock = require(script.Parent.Parent.Parent.Parent.Utils.lobbedBlock)
local walkerFx = require(script.Parent.Parent.Parent.Parent.Utils.walkerFx)
local Types = require(script.Parent.Parent.Types)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local walkerTune = require(ReplicatedStorage.Shared.Utils.walkerTune)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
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
	SHED_EVERY = 0.05,
	-- Her Stomp lifts her fore hoofs here, seconds into it; her Spawn brings her body out here.
	LIFTS_AT = 0.3,
	OUT_AT = 1.5,
	-- Her Death clip: a fore knee gives, her belly lands, her head.
	KNEE_AT = 0.92,
	BELLY_AT = 1.72,
	HEAD_AT = 2.38,
	-- The hatchling's leap in its Pounce clip: from where it is off the floor to its landing.
	LEAP_FROM = 0.45,
	LEAP_TO = 1,
})
-- The egg she throws, on its arc.
local EGG = lobbedBlock.NewLook(2.4, Color3.fromRGB(196, 30, 34), 7, 1)

type TWalker = {
	-- The attack whose clip she is in and when it began.
	Index: number,
	ClipAt: number,
	IsDown: boolean,
	-- Counts her moves, so what one owes is dropped once another has begun.
	Move: number,
	Stride: number,
	-- The egg she threw, until it opens, and whether it is on the floor.
	Egg: lobbedBlock.TLob?,
	HasLanded: boolean,
}
type TFlight = { From: vector, To: vector, LeftAt: number, NextShed: number, HasClip: boolean }

local walkers: { [number]: TWalker } = {}
local flights: { [number]: TFlight } = {}
local clock = 0

local function hoofAt(id: number, name: string): Vector3?
	local hoof = HOOFS[name]
	local bone = EnemiesController.BoneOf(id, hoof.Bone)
	local ground = EnemiesController.GetCFrame(id)
	if not bone or not ground then return nil end
	local at = bone * hoof.Offset
	return Vector3.new(at.X, ground.Position.Y, at.Z)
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

-- An egg of hers leaves `from` for the floor at `to`.
local function throwEgg(walker: TWalker, from: Vector3, to: Vector3)
	local part = lobbedBlock.Take(EGG, CFrame.new(from))
	walker.HasLanded = false
	walker.Egg = lobbedBlock.Throw(EGG, part, to, clock, walkerTune.EGG_SECONDS, walkerTune.EGG_LIES)
end

local function dropEgg(walker: TWalker)
	local egg = walker.Egg
	walker.Egg = nil
	if egg then lobbedBlock.Give(EGG, egg.Part) end
end

local function stepEgg(id: number, walker: TWalker, egg: lobbedBlock.TLob)
	local isDown, isDone = lobbedBlock.Step(egg, clock)
	if isDown and not walker.HasLanded then
		walker.HasLanded = true
		walkerFx.Land(egg.To - Vector3.yAxis * EGG.Size / 2)
		EnemiesController.Say(id, "Hatch", egg.To)
	end
	if not isDone then return end
	dropEgg(walker)
	walkerFx.Hatch(egg.To)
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
	if walker.Egg then stepEgg(id, walker, walker.Egg) end
	if walker.Index > 0 then
		local t = clock - walker.ClipAt
		setDown(id, walker, walkerTune.Lift(walker.Index, t) < walkerTune.DOWN_FROM)
		if t >= walkerTune.CLIP_LENGTHS[walker.Index] then walker.Index = 0 end
	end
	stepStride(id, walker, focus)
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
		-- Nose up out of its egg, down onto the floor.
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

-- She falls: her knee, her belly, her head. Her corpse is on the rig it died in, so each place is read off its bones.
local function die(id: number, at: Vector3)
	local death = EnemiesController.GetTrack(id, "Death")
	local model = EnemiesController.GetModel(id)
	-- Blown apart, she leaves nothing to fall.
	if not death or not death.IsPlaying or not model then return end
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
end

local NestWalker: Types.TCreatureKind = {
	Added = function(id: number, _: TData.TEnemy, at: Vector3, _: number, isArriving: boolean)
		walkers[id] = {
			Index = 0,
			ClipAt = 0,
			IsDown = false,
			Move = 0,
			Stride = -1,
			Egg = nil,
			HasLanded = false,
		}
		if not isArriving then return end
		later(id, Tune.OUT_AT, function()
			walkerFx.Fall(at, 1)
		end)
	end,
	-- An egg of hers not open yet goes with her.
	Removed = function(id: number, at: Vector3?, isKilled: boolean)
		local walker = walkers[id]
		if not walker then return end
		walkers[id] = nil
		if walker.Egg and isKilled then walkerFx.EggPop(walker.Egg.Part.Position) end
		dropEgg(walker)
		if isKilled and at then die(id, at) end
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
		if act == ECreatureActs.EggThrown then
			if not walker then return end
			EnemiesController.PlayClip(id, "Brood")
			later(id, seconds, function()
				local ground = EnemiesController.GetCFrame(id)
				throwEgg(walker, if ground then ground.Position + Vector3.yAxis * walkerTune.EGG_UP else at, to)
			end)
		elseif act == ECreatureActs.EggFlung then
			throwYoung(other, at, to, seconds)
		end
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
		if next(flights) ~= nil then stepFlights() end
		walkerFx.Step()
	end,
}

return NestWalker
