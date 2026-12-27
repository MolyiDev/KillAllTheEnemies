-- The Long Neck as this client draws it: its three blows, its steps, its climb out of the floor, its way back under and its
-- fall, each beat timed by its clips (longNeckTune, Assets/models/Enemies/Dino/clips/LongNeck.json) on the enemies' clock
-- and drawn where its bones are. What each beat throws is longNeckFx's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local longNeckFx = require(script.Parent.Parent.Parent.Parent.Utils.longNeckFx)
local Types = require(script.Parent.Parent.Types)
local longNeckTune = require(ReplicatedStorage.Shared.Utils.longNeckTune)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local TData = require(ReplicatedStorage.Types.TData)

local SLAM, SPIN, ROCK = longNeckTune.SLAM, longNeckTune.SPIN, longNeckTune.ROCK
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

-- Its places off their bones (the clips' `places`), its skull's crown, and the way its light goes up its neck.
local SNOUT = Vector3.new(0, -0.79, 3.13)
local CLUB = Vector3.new(0, -0.31, -3.21)
local ROCK_AT = Vector3.new(0, -3.105, 3.189)
local HEART = Vector3.new(0, -0.04, 0.33)
local MOUTH = Vector3.new(0, -0.9, 1.9)
local CROWN = Vector3.new(0, 0.9, 1.4)
local SOLE = Vector3.new(0, -1.05, 0)
-- Where its rock is as it lets go, off its ground frame, for a body that is not posed.
local LEAVES_AT = Vector3.new(-0.6, 15.8, 3.8)
local NECK = table.freeze({ "Body", "Neck1", "Neck2", "Neck3", "Head" })
-- What sand lies on, and pours off as it comes up out of the floor.
local LENGTH = table.freeze({ "Tail3", "Tail1", "Body", "Neck1", "Neck2", "Neck3", "Head" })
local FEET = table.freeze({ FL = "FrontFootL", FR = "FrontFootR", BL = "BackFootL", BR = "BackFootR" })
local FOOT_NAMES = table.freeze({ "FL", "FR", "BL", "BR" })

type TBeat = { At: number, Foot: string }
type TFall = { At: number, Bone: string, Strength: number }
local function beats(list: { any }): { TBeat }
	local made = table.create(#list // 2)
	for i = 1, #list, 2 do
		table.insert(made, table.freeze({ At = list[i], Foot = list[i + 1] }))
	end
	return table.freeze(made)
end

local Tune = table.freeze({
	STEPS_SEEN = 100,
	-- Its Walk clip's feet, and those of the Boulder's stride.
	WALK = beats({ 0, "BL", 0.22, "FL", 0.55, "BR", 0.77, "FR" }),
	STRIDE = beats({ 1.24, "FR", 1.33, "FL", 1.67, "FR", 1.93, "BR", 2.05, "FL", 2.09, "BL" }),
	-- The Spawn's last steps, and its weight coming down on the way out.
	SPAWN_STEPS = beats({ 2.18, "BR", 2.42, "BL", 2.56, "FR", 2.72, "BR", 2.84, "FL", 2.98, "BL" }),
	BREACH = 0.08,
	JAW = 1.08,
	ARM_RIGHT = 1.46,
	CHEST = 1.6,
	ARM_LEFT = 1.72,
	-- Sand pours off it from its first look out to the end of its shake.
	SHED_TO = 3.3,
	SHED_EVERY = 0.055,
	SPAWN_STANDS = 1.9,
	-- The slam: its light gathers from FROM, and is held in its skull until OUT, a breath before the blow.
	GATHER_FROM = 0.3,
	GATHER_OUT = 1.1,
	-- A bead up its neck takes this long; they come this far apart at first, and quicker.
	BEAD_TAKES = 0.26,
	BEAD_EVERY = 0.2,
	BEAD_LAST = 0.07,
	FALLS_AT = 1.05,
	FOREFEET = 1.24,
	HIND_FEET = 1.61,
	HEAVES = table.freeze({ 1.76, 2.06 }),
	-- Dirt falls off its jaw this long after it is out.
	POURS = 0.6,
	POUR_EVERY = 0.045,
	-- The spin: its light gathers in its club, and lets go as the club does.
	COIL_FROM = 0.15,
	SWINGS_AT = 0.767,
	SWEEP_FROM = 0.9,
	SWEEP_TO = 1.32,
	SWEEP_EVERY = 0.034,
	GRIND_EVERY = 0.09,
	-- The hole its rock leaves stands this long.
	HOLE_STANDS = 1.5,
	SLING_FROM = 1.5,
	-- A warning of its belongs to the attack begun this near it.
	SAME_MOVE = 0.4,
	CHIP_EVERY = 0.07,
	-- Its Burrow's plunge, and its club going last.
	UNDER = 0.66,
	CLUB_UNDER = 1.62,
	SWALLOW_EVERY = 0.09,
	-- Its Death: when each part of it lands, what bone, and how hard.
	FALLS = table.freeze({
		table.freeze({ At = 1.03, Bone = "Body", Strength = 0.75 }),
		table.freeze({ At = 1.62, Bone = "Neck1", Strength = 0.3 }),
		table.freeze({ At = 1.75, Bone = "Neck3", Strength = 0.45 }),
		table.freeze({ At = 1.97, Bone = "Head", Strength = 1 }),
		table.freeze({ At = 2.22, Bone = "Tail1", Strength = 0.55 }),
		table.freeze({ At = 2.43, Bone = "Tail3", Strength = 0.35 }),
	}) :: { TFall },
	SOULS_FROM = 0.3,
	SOULS_TO = 1.75,
	SOUL_EVERY = 0.06,
	-- A corpse's bones further from where it died than this are another body's: its rig was given on.
	CORPSE_REACH = 26,
})

type TNeck = {
	-- The attack it is in (0 none) and when that began; Move counts them, so what one owes is dropped by the next.
	Index: number,
	StartAt: number,
	Move: number,
	Warning: Types.TWarning?,
	WarnedAt: number,
	Gather: longNeckFx.TNeckGather?,
	Beads: { number },
	NextBead: number,
	Rock: longNeckFx.TNeckRock?,
	-- It has been drawn in its jaws: a body not posed yet has a rock nobody has placed.
	IsHeld: boolean,
	NextShed: number,
	ShedTo: number,
	NextSweep: number,
	NextGrind: number,
	NextChip: number,
	-- Where a shot into its stuck skull came from, owed its spark.
	ChipFrom: Vector3?,
	IsStuck: boolean,
	Stride: number,
	UnderAt: number,
}

local necks: { [number]: TNeck } = {}
local clock = 0
local random = Random.new()

local function placeOf(id: number, bone: string, offset: Vector3): Vector3?
	local at = EnemiesController.BoneOf(id, bone)
	return if at then at * offset else nil
end

-- Its ground frame, upright, Z ahead of it.
local function frameOf(id: number): CFrame?
	local ground = EnemiesController.GetCFrame(id)
	if not ground then return nil end
	local ahead = ground.ZVector * FLAT
	if ahead.Magnitude < 1e-3 then return CFrame.new(ground.Position) end
	return CFrame.lookAlong(ground.Position, -ahead.Unit)
end

-- `offset` off its ground frame where its bone is not posed.
local function placeOr(id: number, bone: string, offset: Vector3, frame: CFrame, fallback: Vector3): Vector3
	return placeOf(id, bone, offset) or frame * fallback
end

-- `run` at `seconds` of the move it is in now, if it is still in it then.
local function at(id: number, seconds: number, run: (neck: TNeck) -> ())
	local neck = necks[id]
	if not neck then return end
	local move = neck.Move
	creatureFx.Later(math.max(neck.StartAt + seconds - clock, 0), function()
		if necks[id] == neck and neck.Move == move then run(neck) end
	end)
end

local function footOf(id: number, foot: string): Vector3?
	local spot = placeOf(id, FEET[foot], SOLE)
	local ground = EnemiesController.GetCFrame(id)
	return if spot and ground then Vector3.new(spot.X, ground.Position.Y, spot.Z) else nil
end

local function setFoot(id: number, foot: string, strength: number)
	local spot = footOf(id, foot)
	if spot then longNeckFx.Foot(spot, strength) end
end

local function dropGather(neck: TNeck)
	if neck.Gather then longNeckFx.LetGo(neck.Gather) end
	neck.Gather = nil
end

local function setPieces(id: number, isStuck: boolean)
	local entity = EnemyWorldRef:Search(id)
	if entity then setAimPieces(entity, if isStuck then longNeckTune.STUCK else nil) end
end

local function slam(id: number)
	at(id, Tune.FALLS_AT, function(neck)
		local frame = frameOf(id)
		if frame then longNeckFx.Fall(frame, clock - neck.StartAt) end
	end)
	at(id, Tune.FOREFEET, function()
		setFoot(id, "FL", 1)
		setFoot(id, "FR", 1)
	end)
	at(id, SLAM.BLOW, function()
		local frame = frameOf(id)
		if not frame then return end
		longNeckFx.Slam(frame, placeOr(id, "Head", SNOUT, frame, Vector3.new(0, 1, 14.9)), SLAM.LOOSE - SLAM.BLOW)
	end)
	at(id, Tune.HIND_FEET, function()
		setFoot(id, "BL", 0.75)
		setFoot(id, "BR", 0.75)
	end)
	for _, heave in Tune.HEAVES do
		at(id, heave, function()
			local snout = placeOf(id, "Head", SNOUT)
			local ground = EnemiesController.GetPosition(id)
			if snout and ground then longNeckFx.Heave(snout, ground.Y) end
		end)
	end
	at(id, SLAM.LOOSE, function(neck)
		local frame = frameOf(id)
		if not frame then return end
		local snout = placeOr(id, "Head", SNOUT, frame, Vector3.new(0, 1, 14.2))
		EnemiesController.Say(id, "TearOut", snout)
		longNeckFx.TearOut(snout, frame.Position)
		neck.ShedTo = clock + Tune.POURS
		neck.NextShed = clock
	end)
end

local function spin(id: number)
	at(id, Tune.SWINGS_AT, function(neck)
		dropGather(neck)
		local frame = frameOf(id)
		if frame then longNeckFx.Swing(frame, clock - neck.StartAt) end
	end)
	at(id, SPIN.BLOW, function()
		local frame = frameOf(id)
		if not frame then return end
		-- Its club goes to its left as it crosses the front of it.
		longNeckFx.Spin(frame.Position, placeOr(id, "Tail3", CLUB, frame, Vector3.new(0.9, 3.2, 9)), frame.XVector)
	end)
end

local function boulder(id: number)
	local function jaws(run: (at: Vector3) -> ())
		local frame = frameOf(id)
		if frame then run(frame * Vector3.new(0.5, 0, 9.5)) end
	end
	at(id, ROCK.BITE, function(neck)
		neck.Rock = longNeckFx.TakeRock()
		neck.IsHeld = false
		jaws(function(spot)
			longNeckFx.Bite(spot, false, ROCK.FREE - ROCK.BITE + Tune.HOLE_STANDS)
		end)
	end)
	at(id, ROCK.TUG, function()
		jaws(function(spot)
			longNeckFx.Bite(spot, true, ROCK.FREE - ROCK.TUG + Tune.HOLE_STANDS)
		end)
	end)
	at(id, ROCK.FREE, function(neck)
		jaws(function(spot)
			longNeckFx.TearRock(spot, Tune.HOLE_STANDS)
		end)
		neck.ShedTo = clock + 0.55
		neck.NextShed = clock
	end)
	at(id, Tune.SLING_FROM, function(neck)
		if neck.Rock and neck.IsHeld then longNeckFx.Sling(neck.Rock) end
	end)
	for _, beat in Tune.STRIDE do
		at(id, beat.At, function()
			setFoot(id, beat.Foot, 0.5)
		end)
	end
	at(id, ROCK.RELEASE, function(neck)
		local rock, frame = neck.Rock, frameOf(id)
		if not rock then return end
		neck.Rock = nil
		if not neck.IsHeld then
			if not frame then
				longNeckFx.FreeRock(rock)
				return
			end
			longNeckFx.PlaceRock(rock, frame * CFrame.new(LEAVES_AT), 0.5, 2)
		end
		local warning = neck.Warning
		if warning then
			local seconds = math.max(neck.WarnedAt + warning.Seconds - clock, 0.12)
			longNeckFx.ThrowRock(rock, warning.Center, warning.Size, seconds)
		elseif frame then
			-- Told of no warning (it came into view in the middle of it): thrown on ahead.
			longNeckFx.ThrowRock(rock, frame * Vector3.new(0, 0, 28), 7, longNeckTune.FLIGHT_MAX)
		end
	end)
end

local function begin(id: number, index: number)
	local neck = necks[id]
	if not neck then return end
	neck.Move += 1
	neck.Index = index
	neck.StartAt = clock
	neck.NextBead = clock + Tune.GATHER_FROM
	neck.NextSweep = 0
	neck.NextGrind = 0
	neck.ShedTo = 0
	table.clear(neck.Beads)
	dropGather(neck)
	if neck.Rock then
		longNeckFx.FreeRock(neck.Rock)
		neck.Rock = nil
	end
	if index == longNeckTune.NECK_SLAM then
		slam(id)
	elseif index == longNeckTune.TAIL_SPIN then
		spin(id)
	else
		boulder(id)
	end
end

local function indexOf(warning: Types.TWarning): number
	if warning.Kind == ETelegraphs.Line then return longNeckTune.NECK_SLAM end
	return if warning.Seconds > SPIN.BLOW + 0.3 then longNeckTune.BOULDER else longNeckTune.TAIL_SPIN
end

-- Where a bead is, `u` (0 to 1) of the way from its ribs up its neck to its mouth.
local function neckAt(id: number, u: number): Vector3?
	local along = math.clamp(u, 0, 1) * (#NECK - 1)
	local index = math.min(math.floor(along), #NECK - 2)
	local from = placeOf(id, NECK[index + 1], if index == 0 then HEART else Vector3.zero)
	local to = placeOf(id, NECK[index + 2], if index == #NECK - 2 then MOUTH else Vector3.zero)
	return if from and to then from:Lerp(to, along - index) else nil
end

-- Its light drawn up its neck into its skull, a bead at a time, quicker and quicker, and held there until just before the
-- neck falls.
local function stepSlam(id: number, neck: TNeck, t: number)
	local fill = math.clamp((t - Tune.GATHER_FROM) / (Tune.GATHER_OUT - Tune.GATHER_FROM - 0.1), 0, 1)
	if t >= Tune.GATHER_FROM and t < Tune.GATHER_OUT then
		local mouth = placeOf(id, "Head", MOUTH)
		if mouth then
			local gather = neck.Gather or longNeckFx.TakeGather(mouth)
			neck.Gather = gather
			if gather then longNeckFx.Gather(gather, mouth, fill) end
		end
	elseif neck.Gather then
		dropGather(neck)
	end

	if clock >= neck.NextBead and t < Tune.GATHER_OUT - Tune.BEAD_TAKES then
		neck.NextBead = clock + Tune.BEAD_EVERY + (Tune.BEAD_LAST - Tune.BEAD_EVERY) * fill
		table.insert(neck.Beads, clock)
	end
	for index = #neck.Beads, 1, -1 do
		local u = (clock - neck.Beads[index]) / Tune.BEAD_TAKES
		if u >= 1 then
			table.remove(neck.Beads, index)
			continue
		end
		local spot = neckAt(id, u)
		if spot then longNeckFx.Bead(spot, fill) end
	end
end

local function stepSpin(id: number, neck: TNeck, t: number)
	local club = placeOf(id, "Tail3", CLUB)
	local frame = frameOf(id)
	if not club or not frame then return end
	if t >= Tune.COIL_FROM and t < Tune.SWINGS_AT then
		local gather = neck.Gather or longNeckFx.TakeGather(club)
		neck.Gather = gather
		if gather then
			longNeckFx.Gather(gather, club, (t - Tune.COIL_FROM) / (Tune.SWINGS_AT - Tune.COIL_FROM) * 0.75)
		end
	end
	if t < Tune.SWEEP_FROM or t > Tune.SWEEP_TO then return end
	if clock >= neck.NextSweep then
		neck.NextSweep = clock + Tune.SWEEP_EVERY
		-- Round to its left: the way it goes is square to where it is.
		local out = (club - frame.Position) * FLAT
		if out.Magnitude > 1 then
			local way = UP:Cross(out.Unit)
			longNeckFx.Sweep(club, frame.Position.Y, (way * 0.6 + out.Unit).Unit, t < SPIN.BLOW)
		end
	end
	if clock >= neck.NextGrind then
		neck.NextGrind = clock + Tune.GRIND_EVERY
		local foot = footOf(id, FOOT_NAMES[random:NextInteger(1, #FOOT_NAMES)])
		if foot then longNeckFx.Swallow(foot) end
	end
end

-- The rock in its jaws, its seams beating open on a quickening beat as the neck winds round.
local function stepBoulder(id: number, neck: TNeck, t: number)
	local rock = neck.Rock
	if not rock then return end
	local head = EnemiesController.BoneOf(id, "Head")
	if not head then return end
	neck.IsHeld = true
	local u = math.clamp((t - ROCK.FREE) / (ROCK.RELEASE - ROCK.FREE), 0, 1)
	local beat = math.sin(u * u * 9 * math.pi) * 0.5 + 0.5
	longNeckFx.PlaceRock(rock, head * CFrame.new(ROCK_AT), u * (0.25 + 0.45 * beat), 0.5 + 2 * u * (0.4 + 0.6 * beat))
end

-- Sand and clods off what has just come out of the floor: its jaw after a slam, its rock, or all of it as it climbs out.
local function shed(id: number, neck: TNeck, t: number)
	if clock >= neck.ShedTo or clock < neck.NextShed then return end
	if neck.Index == 0 then
		neck.NextShed = clock + Tune.SHED_EVERY
		local spot = placeOf(id, LENGTH[random:NextInteger(1, #LENGTH)], Vector3.new(random:NextNumber(-1, 1), 0, 0))
		local ground = EnemiesController.GetPosition(id)
		if spot and ground and spot.Y > ground.Y + 0.5 then longNeckFx.Pour(spot, 1) end
		return
	end
	neck.NextShed = clock + Tune.POUR_EVERY
	local left = math.clamp((neck.ShedTo - clock) / Tune.POURS, 0, 1)
	if neck.Index == longNeckTune.BOULDER and t < ROCK.RELEASE then
		local spot = placeOf(id, "Head", ROCK_AT - UP * 1.2)
		if spot then longNeckFx.Pour(spot, 0.4 + 1.2 * left) end
	else
		local spot = placeOf(id, "Head", SNOUT - Vector3.new(0, 0.6, random:NextNumber(0, 2)))
		if spot then longNeckFx.Pour(spot, 0.2 + left) end
	end
end

-- A little sand and a faint thud under each foot its Walk sets down.
local function stepStride(id: number, neck: TNeck, focus: Vector3)
	local track = EnemiesController.GetTrack(id, "Walk")
	local ground = EnemiesController.GetPosition(id)
	local isNear = ground ~= nil and (ground - focus).Magnitude < Tune.STEPS_SEEN
	if not track or not track.IsPlaying or neck.Index > 0 or not isNear then
		neck.Stride = -1
		return
	end
	local now, last = track.TimePosition, neck.Stride
	neck.Stride = now
	if last < 0 then return end
	for _, beat in Tune.WALK do
		local isPast = if now >= last then beat.At > last and beat.At <= now else beat.At > last or beat.At <= now
		if isPast then setFoot(id, beat.Foot, 0.5) end
	end
end

-- Nobody tells a kind its body goes back under the floor (EnemiesController plays its Burrow): seen by its clip.
local function stepBurrow(id: number, neck: TNeck)
	if neck.UnderAt > 0 then
		local t = clock - neck.UnderAt
		if t < Tune.UNDER or t > Tune.CLUB_UNDER or clock < neck.NextShed then return end
		neck.NextShed = clock + Tune.SWALLOW_EVERY
		local ground = EnemiesController.GetPosition(id)
		local around = random:NextNumber(0, math.pi * 2)
		if ground then
			longNeckFx.Swallow(
				ground + Vector3.new(math.sin(around), 0, 1 + math.cos(around)) * random:NextNumber(1, 3.4)
			)
		end
		return
	end
	local track = EnemiesController.GetTrack(id, "Burrow")
	local frame = if track and track.IsPlaying then frameOf(id) else nil
	if not track or not frame then return end
	neck.Move += 1
	neck.Index = 0
	neck.ShedTo = 0
	neck.StartAt = clock - track.TimePosition
	neck.UnderAt = neck.StartAt
	EnemiesController.Say(id, "Sink", frame.Position)
	at(id, Tune.UNDER, function()
		longNeckFx.GoUnder(frame * Vector3.new(0, 0, 2.5), Tune.CLUB_UNDER - Tune.UNDER)
	end)
	at(id, Tune.CLUB_UNDER, function()
		longNeckFx.Slap(frame * Vector3.new(0.5, 0, -0.3), 0.6)
	end)
end

local function rise(id: number, spot: Vector3)
	local neck = necks[id]
	neck.StartAt = clock
	neck.ShedTo = clock + Tune.SHED_TO
	neck.NextShed = clock + 0.15
	at(id, Tune.BREACH, function()
		-- Its skull comes up behind its middle.
		local frame = frameOf(id)
		longNeckFx.Breach(if frame then frame * Vector3.new(0, 0, -2) else spot, Tune.SPAWN_STANDS)
	end)
	at(id, Tune.JAW, function()
		local frame = frameOf(id)
		if frame then longNeckFx.Slap(frame * Vector3.new(0, 0, 7.5), 1) end
	end)
	for foot, seconds in { FR = Tune.ARM_RIGHT, FL = Tune.ARM_LEFT } :: { [string]: number } do
		at(id, seconds, function()
			local down = footOf(id, foot)
			if down then longNeckFx.Slap(down, 1.1) end
		end)
	end
	at(id, Tune.CHEST, function()
		local frame = frameOf(id)
		if frame then longNeckFx.Slap(frame * Vector3.new(0, 0, 1.4), 0.7) end
	end)
	for _, beat in Tune.SPAWN_STEPS do
		at(id, beat.At, function()
			setFoot(id, beat.Foot, 0.45)
		end)
	end
end

-- Its light goes out of it, and it comes down a part at a time. Its corpse is on the rig it died in and has no row to ask by
-- any more, so each place is read off that rig's bones.
local function die(id: number, feet: Vector3)
	local model = EnemiesController.GetModel(id)
	local death = EnemiesController.GetTrack(id, "Death")
	if not model then return end
	local bones: { [string]: Bone } = {}
	for _, name in LENGTH do
		local bone = model:FindFirstChild(name, true)
		if bone and bone:IsA("Bone") then bones[name] = bone end
	end
	local function spotOf(name: string): Vector3?
		local bone = bones[name]
		local spot = if bone then bone.TransformedWorldCFrame.Position else nil
		return if spot and (spot - feet).Magnitude < Tune.CORPSE_REACH then spot else nil
	end
	-- With the frame's other beats, once its corpse is placed.
	creatureFx.Later(0, function()
		longNeckFx.Die(spotOf("Body") or feet + UP * 5)
	end)
	-- Blown apart, it leaves nothing to fall.
	if not death or not death.IsPlaying then return end

	local souls = math.floor((Tune.SOULS_TO - Tune.SOULS_FROM) / Tune.SOUL_EVERY)
	for i = 0, souls do
		creatureFx.Later(Tune.SOULS_FROM + i * Tune.SOUL_EVERY, function()
			-- Out of its ribs first, then up along its neck, its skull's the last.
			local u = i / souls
			local index = math.clamp(math.round(3 + u * 4 + random:NextNumber(-1, 0.6)), 3, #LENGTH)
			local spot = spotOf(LENGTH[index])
			if spot then longNeckFx.Soul(spot, if i % 2 == 0 then 3 else 2) end
		end)
	end
	for _, fall in Tune.FALLS do
		creatureFx.Later(fall.At, function()
			local spot = spotOf(fall.Bone)
			if not spot then return end
			local ground = Vector3.new(spot.X, feet.Y, spot.Z)
			if fall.Bone == "Head" then
				-- It lands on its chin, ahead of the bone.
				local head = bones.Head.TransformedWorldCFrame
				ground += head.ZVector * FLAT * 2
				longNeckFx.Soul(spot, 8)
			end
			longNeckFx.Drop(ground, fall.Strength)
		end)
	end
end

local LongNeck: Types.TCreatureKind = {
	Added = function(id: number, _: TData.TEnemy, spot: Vector3, state: number, isArriving: boolean)
		necks[id] = {
			Index = 0,
			StartAt = 0,
			Move = 0,
			Warning = nil,
			WarnedAt = -1,
			Gather = nil,
			Beads = {},
			NextBead = 0,
			Rock = nil,
			IsHeld = false,
			NextShed = 0,
			ShedTo = 0,
			NextSweep = 0,
			NextGrind = 0,
			NextChip = 0,
			ChipFrom = nil,
			IsStuck = state == longNeckTune.STUCK_STATE,
			Stride = -1,
			UnderAt = 0,
		}
		if state == longNeckTune.STUCK_STATE then setPieces(id, true) end
		if isArriving then rise(id, spot) end
	end,
	Removed = function(id: number, spot: Vector3?, isKilled: boolean)
		local neck = necks[id]
		if not neck then return end
		necks[id] = nil
		dropGather(neck)
		local rock = neck.Rock
		if rock then
			-- In its jaws still: it falls with it.
			if isKilled and neck.IsHeld then
				longNeckFx.DropRock(rock)
			else
				longNeckFx.FreeRock(rock)
			end
		end
		if isKilled and spot then die(id, spot) end
	end,
	State = function(id: number, state: number)
		local neck = necks[id]
		if not neck then return end
		neck.IsStuck = state == longNeckTune.STUCK_STATE
		setPieces(id, neck.IsStuck)
	end,
	AttackStarted = function(id: number, index: number)
		local neck = necks[id]
		if not neck then return end
		-- Its warning may have come first, and begun it.
		if neck.Index == index and clock - neck.StartAt < Tune.SAME_MOVE then return end
		begin(id, index)
	end,
	Shown = function(id: number, warning: Types.TWarning)
		local neck = necks[id]
		if not neck then return end
		neck.Warning = warning
		neck.WarnedAt = clock
		local index = indexOf(warning)
		if neck.Index == index and clock - neck.StartAt < Tune.SAME_MOVE then return end
		begin(id, index)
	end,
	Hurt = function(id: number, spot: Vector3, from: Vector3?): boolean
		local neck = necks[id]
		if not neck or not neck.IsStuck or clock < neck.NextChip then return false end
		neck.NextChip = clock + Tune.CHIP_EVERY
		-- Drawn in Step, where its skull is this frame.
		neck.ChipFrom = from or spot + UP
		return false
	end,
	Warm = longNeckFx.Warm,
	Step = function(dt: number)
		clock += dt
		local camera = Workspace.CurrentCamera
		local focus = if camera then camera.Focus.Position else Vector3.zero
		for id, neck in necks do
			local t = clock - neck.StartAt
			if neck.Index == longNeckTune.NECK_SLAM then
				stepSlam(id, neck, t)
				if t >= SLAM.LENGTH then neck.Index = 0 end
			elseif neck.Index == longNeckTune.TAIL_SPIN then
				stepSpin(id, neck, t)
				if t >= SPIN.LENGTH then neck.Index = 0 end
			elseif neck.Index == longNeckTune.BOULDER then
				stepBoulder(id, neck, t)
				if t >= ROCK.LENGTH then neck.Index = 0 end
			end
			local from = neck.ChipFrom
			if from then
				neck.ChipFrom = nil
				local skull = placeOf(id, "Head", CROWN + random:NextUnitVector() * 0.7)
				if skull then longNeckFx.Chip(skull, from) end
			end
			shed(id, neck, t)
			stepBurrow(id, neck)
			stepStride(id, neck, focus)
		end
		longNeckFx.Step(dt)
	end,
}

return LongNeck
