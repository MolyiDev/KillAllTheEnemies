-- The mission's drill (MissionsService/Kinds/Drill) as this client draws it (MissionsController/Kinds/Drill feeds it the
-- server's word, and `Assets/effects/megadrill` films it through this module): its zone on the floor, its fall from
-- orbit on four fires, its landing in the meteor's blast; its legs stomping down one by one, the twelve lamp posts of
-- its ring coming up round it, its string breaking the ground; then running on who stands in its ring, a light going
-- out of each of them into a hopper, and on what is killed there, whose fuel flies in: both kick the motor up and light
-- its tanks a cell at a time, the head riding down as they fill.
-- Bitten down it breaks down: it sags, smokes and sparks, its lamps and its ring red; and the players in its ring weld it
-- back with light of their own, its lamp posts turned green one after another, until it kicks back to life. Full, it winds
-- up, bursts, winds its head back, folds and lifts off. Under a rock roof (drillBore) it grinds in through it with its
-- string hanging out under it and slams down, and full it follows its string away down through the floor.
--
-- The drill is gemDrillPieces on a model of its own (Assets/models/Missions/MegaDrill), its spoil and smoke a drillFx
-- kit at its size; the fall, crater and lift-off are meteorFx's and upgradePodFx's, the fuel's flight and the waves of
-- its burst siegeFx's. What the world round it does comes through Context, which the controller fills and a film fakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local drillBore = require(script.Parent.drillBore)
local drillFx = require(script.Parent.drillFx)
local fallLean = require(script.Parent.fallLean)
local gemDrillPieces = require(script.Parent.gemDrillPieces)
local loopCue = require(script.Parent.loopCue)
local megaDrillLook = require(script.Parent.megaDrillLook)
local megaDrillRing = require(script.Parent.megaDrillRing)
local meteorFx = require(script.Parent.meteorFx)
local siegeFx = require(script.Parent.siegeFx)
local skyExit = require(script.Parent.skyExit)
local upgradePodFx = require(script.Parent.upgradePodFx)
local blasts = require(script.Parent.Parent.Parent.GlobalClient.Utils.blasts)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local megaDrillTune = require(ReplicatedStorage.Shared.Utils.megaDrillTune)

local UP = Vector3.yAxis
local SCALE = megaDrillTune.SCALE
local CELLS = megaDrillTune.CELLS
local EOutcome = megaDrillTune.EOutcome
-- Its own cues are the Mega ones (Assets/sounds/Review/MegaDrill), played as they are; the rest are the Gem Drill's, slowed
-- for its size (Tune.DEEP, playDeep).
local EVENTS = "Events"

local Palette = megaDrillLook.Palette

local Tune = table.freeze({
	-- Its fall: seen for its last FALL_SHOWN seconds down FALL_LENGTH studs of sky at ELEVATION degrees, turning SPIN of a
	-- turn; a shock ring every SHOCK_EVERY seconds. Its zone ZONE_RADIUS out, warned ZONE_SECONDS.
	FALL_SHOWN = 2.6,
	FALL_LENGTH = 420,
	ELEVATION = 62,
	SPIN = 0.35,
	SHOCK_EVERY = 0.12,
	ZONE_RADIUS = 5.1 * SCALE,
	ZONE_SECONDS = 3,
	-- The four fires it falls and lifts on: this far out, each way.
	FIRE_OUT = 2 * SCALE,
	-- Its landing: the meteor's blast at LAND_RADIUS, its crater kept until it lifts off (CRATER_HOLD only a bound); it
	-- drives SINK studs in and springs back, slower than the Gem Drill for its weight.
	LAND_RADIUS = 24,
	CRATER_HOLD = 900,
	SINK = 3.2,
	SETTLE_SECONDS = 1.8,
	SETTLE_RATE = 4.2,
	SETTLE_FREQUENCY = 8,
	ROCK = 0.035,
	-- This player, standing in its body as it lands, is put out past its collider's side.
	BODY_HALF = 3.2 * SCALE + 1.4,
	-- Its legs swing down one after another from LEGS_FROM, LEG_EVERY apart, over LEG_SWING; its beacon comes on at
	-- POWER_AT and its motor at SPIN_FROM.
	LEGS_FROM = 0.45,
	LEG_EVERY = 0.2,
	LEG_SWING = 0.38,
	LEG_DRIVE = 0.02,
	LEG_BACK = 0.14,
	POWER_AT = 1.4,
	SPIN_FROM = 1.7,
	BOOT_SPIN = 0.5,
	-- Its string's spin in rad a second flat out. It idles at IDLE of it; each kill's fuel kicks its revs up REV_KICK,
	-- which die away at REV_FADE a second: fed, it roars.
	FULL_SPIN = 11,
	IDLE = 0.42,
	REV_KICK = 0.16,
	REV_FADE = 0.45,
	SPIN_RATE = 3,
	DOWN_RATE = 5,
	ERUPT_SPIN = 1.7,
	WHEEL = 0.55,
	-- Its judder, chugs and their kick.
	JUDDER = 0.09,
	JUDDER_TILT = 0.006,
	JUDDER_RATE = 27,
	CHUG_SECONDS = 0.5,
	CHUG_KICK = 0.16,
	CHUG_KICK_SECONDS = 0.14,
	CHUG_HEAD = 0.014,
	CHUG_QUIETEST = 0.3,
	-- Its bit's heat: falling white hot, then as hard as it runs.
	GRIND_HEAT = 0.75,
	HEAT_RATE = 1.6,
	COOL_RATE = 0.6,
	-- Its spoil at full spin, thrown every SPOIL_EVERY seconds (slower as it slows), one throw in HEAVE_CHANCE a heave.
	SPOIL_EVERY = NumberRange.new(0.18, 0.5),
	SPOIL_COUNT = NumberRange.new(1, 3),
	SPOIL_SLOWEST = 0.25,
	SPOIL_ORE = 0.12,
	HEAVE_CHANCE = 0.2,
	HEAVE_COUNT = NumberRange.new(5, 8),
	-- Its fuel: an orb FUEL_SIZE times a soul's, into the nearest hopper, its mouth this far out and up. The shown fuel
	-- follows at FUEL_RATE once it is in. A cell lit pops the body up CELL_POP studs, kicks the head CELL_KICK of its ride
	-- back and flashes its tanks over CELL_FLASH; its cue climbs CELL_CLIMB a cell.
	FUEL_SIZE = 2.1,
	HOPPER = Vector3.new(0, 6.6 * SCALE, 2.85 * SCALE),
	FUEL_RATE = 7,
	CELL_POP = 1.1,
	CELL_KICK = 0.05,
	CELL_FLASH = 0.7,
	CELL_HEAVE = 8,
	CELL_CLIMB = 1.12,
	CELL_FROM = 0.95,
	-- A bite: its flash, sparks and clank, at most this often.
	BITE_FLASH = 0.12,
	BITE_FX_SECONDS = 0.1,
	BITE_SOUND_SECONDS = 0.18,
	-- Smoke from this share of its health down, and the alarm's blink under ALARM_FROM and while it is down.
	SMOKE_FROM = 0.55,
	ALARM_FROM = 0.35,
	ALARM_RATE = 2.6,
	-- Its siren sounds on one blink in this many: each blast is longer than a blink.
	ALARM_EVERY = 2,
	-- Its fires' loop, by how many still burn, and how fast it and the welding's follow.
	FIRE_LOUD = table.freeze({ 0.4, 0.67, 1 }),
	LOOP_RATE = 7,
	-- The welding's loop: how loud it starts, and how high it has climbed as it is whole.
	WELD_QUIET = 0.56,
	WELD_HIGH = 1.45,
	-- Broken down: it sags this far over toward a leg and drops, on a spring; sparks burst out of it every SPARK_EVERY.
	SAG = math.rad(5.5),
	SAG_DROP = 1.2,
	-- Its motor slips this much of its ride down its columns as it sags.
	SAG_HEAD = 0.1,
	-- It burns at FIRES places on its hull while it is down, one put out for each share of its repair.
	FIRES = 3,
	SAG_PERIOD = 1.1,
	SAG_DAMPING = 0.42,
	SPARK_EVERY = NumberRange.new(0.18, 0.55),
	-- Repaired: a spark of light off each player in its ring every WELD_EVERY seconds (MEND_EVERY while it runs).
	WELD_EVERY = 0.15,
	MEND_EVERY = 0.7,
	WELD_SIZE = 1.1,
	-- Filled: a light of fuel off each player in its ring every FEED_EVERY seconds, kicking its motor up FEED_KICK.
	FEED_EVERY = 0.8,
	FEED_SIZE = 1.3,
	FEED_KICK = 0.3,
	-- Whole again: it jumps this far up, and a wave throws the crowd.
	START_POP = 2.6,
	START_REACH = 34,
	-- Its burst: its waves, their thickness, and its pillar.
	BURST_WAVES = 3,
	BURST_GAP = 0.16,
	BURST_THICK = 3.2,
	PILLAR = 1.2,
	LAST_PILLAR = 2,
	-- Its geyser out of its deck: this long at full, then dying away.
	GEYSER_UP = 6.6 * SCALE,
	GEYSER_SECONDS = 1.1,
	GEYSER_FADE = 0.5,
	-- The view's answer, whole within SHAKE_NEAR studs and gone at SHAKE_REACH.
	LAND_SHAKE = 4,
	LAND_SHAKE_SECONDS = 1.1,
	LAND_PUNCH = 8,
	STOMP_SHAKE = 0.9,
	BREAK_SHAKE = 1.4,
	CELL_SHAKE = 0.7,
	CELL_PUNCH = 2,
	DOWN_SHAKE = 2,
	DOWN_PUNCH = 4,
	START_SHAKE = 1.8,
	START_PUNCH = 5,
	-- Winding up to burst, a shake every ERUPT_SHAKE_EVERY seconds, each lasting two of them: one a frame piles up with the
	-- frame rate.
	ERUPT_SHAKE = 1.1,
	ERUPT_SHAKE_EVERY = 0.1,
	BURST_SHAKE = 3.2,
	LAST_SHAKE = 4.5,
	BURST_PUNCH = 8,
	LIFT_SHAKE = 1.4,
	SHAKE_NEAR = 40,
	SHAKE_REACH = 240,
	SHAKE_ROUGHNESS = 0.4,
	-- Under a rock roof: its string turns BORE_SPIN of flat out as it comes through; down, it is wound back up out of the
	-- floor over STRING_UP seconds from STRING_FROM; leaving, its legs fold as it starts down. However far off, a player
	-- feels FAR of its blows.
	BORE_SPIN = 1.5,
	STRING_FROM = 1.3,
	STRING_UP = 1.7,
	FAR = 0.45,
	-- Leaving: it holds megaDrillTune.LEAVE_HOLD (its burst read first), its head winding back up and its tanks emptying, folds over FOLD
	-- and lifts at LIFT_ACCEL, shrinking into the sky after LIFT_SECONDS (skyExit).
	RECALL_HOLD = 0.3,
	FOLD = 0.6,
	LIFT_ACCEL = 60,
	LIFT_SECONDS = 3,
	-- Its loops: the motor's pitch and the grind's, low for its size.
	MOTOR_UP = 11 * SCALE,
	MOTOR_QUIET = 0.4,
	MOTOR_LOW = 0.42,
	MOTOR_HIGH = 0.9,
	GRIND_LOW = 0.6,
	GRIND_HIGH = 0.85,
	-- How much lower than the Gem Drill's its one-shots play.
	DEEP = 0.8,
})

type TState = "Falling" | "Standing"

type TShown = {
	At: Vector3,
	State: TState,
	-- How it drills in and out, nil under an open sky.
	Bore: drillBore.TWay?,
	WarnSeconds: number,
	LandsAt: number,
	DigsAt: number,
	Warning: upgradePodFx.TWarning?,
	Way: Vector3,
	Lean: CFrame,
	Fires: { upgradePodFx.TRunner },
	Carriers: { meteorFx.TCarrier },
	CarriersOffAt: number?,
	IsFallHeard: boolean,
	ShockAt: number,
	LandedAt: number?,
	LeftAt: number?,
	LeaveHold: number,
	IsLifting: boolean,
	-- Its crater (drawn by its landing on this client), until it lifts off.
	Crater: meteorFx.TCrater?,
	-- Its leaving once its climb is over.
	Exit: skyExit.TExit?,
	IsFoldHeard: boolean,
	Stomped: number,
	IsPowered: boolean,
	IsSpinning: boolean,
	IsBroken: boolean,
	-- Its fuel as the server last said, the orbs of it still flying, how much one is, what is drawn and the cells lit.
	Fuel: number,
	Flying: number,
	PerKill: number,
	ShownFuel: number,
	Cells: number,
	CellAt: number,
	Health: number,
	IsDown: boolean,
	Repairers: number,
	EruptingAt: number?,
	ShakenAt: number,
	Revs: number,
	Spin: number,
	SpinSpeed: number,
	Wheel: number,
	Chug: number,
	ChugSide: number,
	KickAt: number,
	PopAt: number,
	PopHeight: number,
	Heat: number,
	SpoilAt: number,
	BittenAt: number,
	BiteFxAt: number,
	BiteSoundAt: number,
	AlarmBeat: number,
	SparkAt: number,
	WeldAt: number,
	FeedAt: number,
	-- Its sag, a spring: 0 upright, 1 down.
	Sag: number,
	SagVelocity: number,
	SagAxis: Vector3,
	Motor: loopCue.TLoop,
	Grind: loopCue.TLoop,
	Fire: loopCue.TLoop,
	Weld: loopCue.TLoop,
	-- What burns on it while it is down, and where, off its foot (none until it has been down).
	Burns: { drillFx.TFire },
	BurnAt: { Vector3 },
	Geyser: drillFx.TGeyser,
	GeyserAt: number,
	Drawn: gemDrillPieces.TDrill,
	Runner: drillFx.TRunner,
	Ring: megaDrillRing.TRing,
}

-- A wave of its burst still to be thrown.
type TWave = { At: number, Center: Vector3, Reach: number, Speed: number }

local megaDrillShow = {}

megaDrillShow.EOutcome = EOutcome
megaDrillShow.Palette = Palette

-- What the world round it does, filled by its owner: the camera's shake and lens punch, a word over a spot, this
-- player's Gold figure, a throw of Gold out of a spot to a player, whether a player is this one, this player's root, and
-- every standing player's.
megaDrillShow.Context = {
	Shake = function(_magnitude: number, _roughness: number, _seconds: number) end,
	Punch = function(_degrees: number, _seconds: number) end,
	Word = function(_at: Vector3, _word: string) end,
	Gold = function(_at: Vector3, _amount: number) end,
	Throw = function(_from: Vector3, _amount: number, _taker: Player) end,
	IsSelf = function(_player: Player): boolean
		return false
	end,
	RootOf = function(): BasePart?
		return nil
	end,
	Roots = function(_out: { BasePart }) end,
}
local Context = megaDrillShow.Context

-- What the HUD's plate draws of it: whether one is on the map, its fuel and its health (Places, as a pair of crystals'),
-- whether it is broken down, how many repair it, whether this player stands in its ring, and the part its mark rides.
megaDrillShow.Bar = {
	IsUp = false,
	Places = { { State = 0, Health = 0 }, { State = 0, Health = 1 } },
	IsDown = false,
	Repairers = 0,
	IsInRing = false,
	Heart = nil :: BasePart?,
}
local bar = megaDrillShow.Bar

local kit = drillFx.New({
	Name = "MegaDrill",
	Scale = 2,
	Ore = {
		Pale = Palette.FuelPale,
		Hue = Palette.Fuel,
		Deep = Color3.fromRGB(214, 98, 24),
		Dark = Color3.fromRGB(94, 36, 16),
	},
	Bricks = 1.25,
	Blast = 10,
	Weld = Palette.Repair,
})
-- The beats of a blast still to come, on its own clock.
local later: fxLater.TCalls = {}

local shown: TShown? = nil
local waves: { TWave } = {}
local drillClock = 0
local random = Random.new()
local reusableRoots: { BasePart } = {}

-- ============================== Small things

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(EVENTS, name, at)
end

-- One of the Gem Drill's cues, at `speed` of its own.
local function playDeep(name: string, at: Vector3, speed: number?)
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, name, at)
	if sound then
		sound.PlaybackSpeed *= speed or Tune.DEEP
	end
end

-- How near this player's view is to `at`: 1 within SHAKE_NEAR, 0 from SHAKE_REACH.
local function nearness(at: Vector3): number
	local camera = Workspace.CurrentCamera
	if not camera then return 0 end
	local distance = (camera.CFrame.Position - at).Magnitude
	return 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
end

-- The view's answer to a blow at `at`: shaken by distance, with a lens punch to match.
local function feel(at: Vector3, magnitude: number, seconds: number, punch: number?)
	local share = nearness(at)
	if share <= 0 then return end
	Context.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds)
	if punch then Context.Punch(punch * share, seconds * 0.6) end
end

-- A spot on its hull on the side `from` is on, for what flies at it or sparks off it.
local function hullSpot(current: TShown, from: Vector3?): Vector3
	local angle = random:NextNumber(0, 2 * math.pi)
	if from then angle = math.atan2(from.X - current.At.X, from.Z - current.At.Z) + random:NextNumber(-0.6, 0.6) end
	local out = Vector3.new(math.sin(angle), 0, math.cos(angle))
	return current.At + out * 2.5 * SCALE + UP * random:NextNumber(3.5, 6.2) * SCALE
end

-- The mouth of the hopper on side `side` (0 to 3 round it), and of the one nearest `from`.
local function hopperOn(current: TShown, side: number): Vector3
	return (current.Drawn.Heart.CFrame * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(Tune.HOPPER)).Position
end

local function hopperBy(current: TShown, from: Vector3): Vector3
	local here = current.Drawn.Heart.CFrame:PointToObjectSpace(from)
	return hopperOn(current, math.round(math.atan2(here.X, here.Z) / (math.pi / 2)))
end

-- ============================== Its life

local function freeCarriers(current: TShown)
	current.CarriersOffAt = nil
	for _, carrier in current.Carriers do
		meteorFx.FreeCarrier(carrier)
	end
	table.clear(current.Carriers)
end

-- Its crater going with it, `delay` seconds from now.
local function endCrater(current: TShown, delay: number)
	local crater = current.Crater
	if not crater then return end
	current.Crater = nil
	meteorFx.EndCrater(crater, delay)
end

local function forget()
	local current = shown
	if not current then return end
	shown = nil
	endCrater(current, 0)
	for _, loop in { current.Motor, current.Grind, current.Fire, current.Weld } do
		loopCue.Drop(loop)
	end
	local warning = current.Warning
	if warning then upgradePodFx.FreeWarning(warning) end
	freeCarriers(current)
	for _, fire in current.Fires do
		upgradePodFx.Run(fire, fire.Frame, false, 0)
		fire.Part:Destroy()
	end
	kit.FreeRunner(current.Runner)
	for _, fire in current.Burns do
		kit.FreeFire(fire)
	end
	kit.FreeGeyser(current.Geyser)
	if current.Bore then drillBore.Free(current.Bore) end
	table.clear(later)
	megaDrillRing.Free(current.Ring)
	gemDrillPieces.Free(current.Drawn)
	bar.Heart = nil
	bar.IsInRing = false
end

-- The way up its path from where it lands, its site's own.
local function wayOf(site: number): Vector3
	local yaw = Random.new(site * 11 + 5):NextNumber(0, 2 * math.pi)
	local elevation = math.rad(Tune.ELEVATION)
	return Vector3.new(math.sin(yaw) * math.cos(elevation), math.sin(elevation), math.cos(yaw) * math.cos(elevation))
end

-- What it does for the way it drills: every blow of it is felt right across the cave.
local boreOwner: drillBore.TOwner = {
	Cue = play,
	Feel = function(at: Vector3, magnitude: number, seconds: number, punch: number?)
		local share = math.max(nearness(at), Tune.FAR)
		Context.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds)
		if punch then Context.Punch(punch * share, seconds * 0.6) end
	end,
	Shed = function(at: Vector3)
		kit.RoofDust(at)
	end,
}

local function begin(site: number, at: Vector3, landsAt: number): TShown
	forget()
	local way = drillBore.New(megaDrillTune.Bore, boreOwner, at)
	if way then kit.SetRock(way.FloorColor) end
	local drawn = gemDrillPieces.New(megaDrillLook.MODEL)
	drawn.Model.Parent = kit.Folder()
	-- Out of sight until its fall is drawn.
	gemDrillPieces.Place(drawn, CFrame.new(at - UP * 500))
	local skyWay = wayOf(site)
	local fires = table.create(4)
	for index = 1, 4 do
		fires[index] = upgradePodFx.NewRunner()
	end
	local burns = table.create(Tune.FIRES)
	for index = 1, Tune.FIRES do
		burns[index] = kit.NewFire()
	end
	local current: TShown = {
		At = at,
		State = "Falling",
		Bore = way,
		WarnSeconds = Tune.ZONE_SECONDS,
		LandsAt = landsAt,
		DigsAt = math.huge,
		Warning = nil,
		Way = skyWay,
		Lean = fallLean(skyWay),
		Fires = fires,
		Carriers = {},
		CarriersOffAt = nil,
		IsFallHeard = false,
		ShockAt = -math.huge,
		LandedAt = nil,
		LeftAt = nil,
		LeaveHold = 0,
		IsLifting = false,
		Crater = nil,
		Exit = nil,
		IsFoldHeard = false,
		Stomped = 0,
		IsPowered = false,
		IsSpinning = false,
		IsBroken = false,
		Fuel = 0,
		Flying = 0,
		PerKill = 0,
		ShownFuel = 0,
		Cells = 0,
		CellAt = -math.huge,
		Health = 1,
		IsDown = false,
		Repairers = 0,
		EruptingAt = nil,
		ShakenAt = -math.huge,
		Revs = 0,
		Spin = 0,
		SpinSpeed = 0,
		Wheel = 0,
		Chug = 0,
		ChugSide = 1,
		KickAt = -math.huge,
		PopAt = -math.huge,
		PopHeight = 0,
		Heat = 1,
		SpoilAt = -math.huge,
		BittenAt = -math.huge,
		BiteFxAt = -math.huge,
		BiteSoundAt = -math.huge,
		AlarmBeat = 0,
		SparkAt = -math.huge,
		WeldAt = -math.huge,
		FeedAt = -math.huge,
		Sag = 0,
		SagVelocity = 0,
		SagAxis = Vector3.xAxis,
		Motor = loopCue.New(),
		Grind = loopCue.New(),
		Fire = loopCue.New(),
		Weld = loopCue.New(),
		Burns = burns,
		BurnAt = {},
		Geyser = kit.NewGeyser(),
		GeyserAt = -math.huge,
		Drawn = drawn,
		Runner = kit.NewRunner(),
		Ring = megaDrillRing.New(at, kit.Folder(), Tune.ALARM_RATE),
	}
	shown = current
	bar.IsUp = true
	bar.Heart = drawn.Heart
	bar.Places[1].Health = 0
	bar.Places[2].Health = 1
	bar.IsDown = false
	bar.Repairers = 0
	return current
end

-- This player, standing where its body came down, put out past its nearest side.
local function clearOut(at: Vector3)
	local root = Context.RootOf()
	if not root then return end
	local offset = root.Position - at
	local half = Tune.BODY_HALF
	if math.abs(offset.X) >= half or math.abs(offset.Z) >= half or math.abs(offset.Y) > 14 * SCALE then return end
	if math.abs(offset.X) > math.abs(offset.Z) then
		root.CFrame += Vector3.new(math.sign(offset.X) * half - offset.X, 0, 0)
	else
		root.CFrame += Vector3.new(0, 0, (if offset.Z < 0 then -half else half) - offset.Z)
	end
end

-- Its four fires under it at `frame`, on or out.
local function stepFires(current: TShown, frame: CFrame, isOn: boolean)
	for index, fire in current.Fires do
		local out = CFrame.new(
			if index % 2 == 0 then Tune.FIRE_OUT else -Tune.FIRE_OUT,
			0,
			if index > 2 then Tune.FIRE_OUT else -Tune.FIRE_OUT
		)
		upgradePodFx.Run(fire, frame * out, isOn, 0)
	end
end

local function lightCarriers(current: TShown, at: Vector3)
	if #current.Carriers > 0 then return end
	for index = 1, 3 do
		local carrier = meteorFx.NewCarrier(nil)
		meteorFx.Light(carrier, true, at)
		current.Carriers[index] = carrier
	end
end

local function placeCarriers(current: TShown, at: Vector3)
	for index, carrier in current.Carriers do
		local angle = index * 2 * math.pi / 3
		carrier.Part.CFrame = CFrame.new(at + Vector3.new(math.sin(angle), 0, math.cos(angle)) * Tune.FIRE_OUT)
	end
end

-- Down through the roof onto the floor: the rock's own answer (drillBore), and the ground broken at each corner of it.
local function landBored(current: TShown, way: drillBore.TWay)
	local at = current.At
	drillBore.Down(way)
	upgradePodFx.Land(at)
	for index = 1, gemDrillPieces.LegCount(current.Drawn) do
		local angle = (index - 0.5) * math.pi / 2
		local corner = at + Vector3.new(math.sin(angle), 0, math.cos(angle)) * 3.6 * SCALE
		fxLater.Add(later, drillClock + 0.04 * index, function()
			kit.BreakGround(corner)
		end)
	end
	kit.Heave(at, 16, 0)
	kit.Slam(at)
	siegeFx.Wave(at, 62, 0.75, Palette.Blast, 4)
	gemDrillPieces.Solid(current.Drawn, true)
	clearOut(at)
end

local function land(current: TShown)
	current.LandedAt = drillClock
	current.State = "Standing"
	local at = current.At
	local warning = current.Warning
	if warning then upgradePodFx.WarningLanded(warning) end
	local bored = current.Bore
	if bored then
		landBored(current, bored)
		return
	end
	for _, carrier in current.Carriers do
		meteorFx.Light(carrier, false, at + UP * 2)
	end
	current.CarriersOffAt = drillClock
	stepFires(current, CFrame.new(at), false)
	current.Crater = meteorFx.Land(at, Tune.LAND_RADIUS, false, Tune.CRATER_HOLD, true)
	upgradePodFx.Land(at)
	kit.BreakGround(at)
	-- It is as wide as a house: the ground breaks at each corner of it, not out of its middle alone.
	for index = 1, gemDrillPieces.LegCount(current.Drawn) do
		local angle = (index - 0.5) * math.pi / 2
		local corner = at + Vector3.new(math.sin(angle), 0, math.cos(angle)) * 3.6 * SCALE
		kit.BreakGround(corner)
		siegeFx.Chips(corner + UP * 2, 9, Palette.Blast)
		-- One after another round it, so it is one blast rolling, not four at once.
		fxLater.Add(later, drillClock + 0.05 * index, function()
			kit.Blast(corner + UP * 3, 1)
		end)
	end
	siegeFx.Wave(at, 62, 0.75, Palette.Blast, 4)
	play("MegaLand", at)
	feel(at, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_PUNCH)
	gemDrillPieces.Solid(current.Drawn, true)
	clearOut(at)
end

-- Its string turned on by `dt` at `speed`, its head `drop` of the way down its columns.
local function spinString(current: TShown, speed: number, drop: number, dt: number)
	current.SpinSpeed = speed
	current.Spin = (current.Spin + speed * dt) % (2 * math.pi)
	current.Wheel = (current.Wheel + speed * Tune.WHEEL * dt) % (2 * math.pi)
	gemDrillPieces.Turn(current.Drawn, drop, current.Spin, current.Wheel)
end

local function stepFall(current: TShown, now: number, dt: number)
	local left = current.LandsAt - now
	local warning = current.Warning
	if warning then
		local share = 1 - math.clamp(left / current.WarnSeconds, 0, 1)
		upgradePodFx.DrawWarning(warning, current.At, Tune.ZONE_RADIUS, share, left, dt)
	end
	if left <= 0 then
		land(current)
		return
	end
	local bored = current.Bore
	if bored then
		local height, shake = drillBore.Arrive(bored, left, dt)
		gemDrillPieces.Place(current.Drawn, CFrame.new(current.At + UP * height) * shake)
		gemDrillPieces.Heat(current.Drawn, 1)
		spinString(current, Tune.FULL_SPIN * Tune.BORE_SPIN, 1, dt)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local share = left / Tune.FALL_SHOWN
	local way = current.Way
	local at = current.At + way * Tune.FALL_LENGTH * share
	local spin = CFrame.Angles(0, Tune.SPIN * 2 * math.pi * share, 0)
	local frame = CFrame.new(at) * current.Lean
	gemDrillPieces.Place(current.Drawn, frame * spin)
	gemDrillPieces.Heat(current.Drawn, 1)
	local tip = at - way * 4
	stepFires(current, CFrame.new(tip) * current.Lean, true)
	lightCarriers(current, tip)
	placeCarriers(current, tip)
	if not current.IsFallHeard then
		current.IsFallHeard = true
		playDeep("DrillFall", current.At + way * Tune.FALL_LENGTH * 0.25)
	end
	if drillClock - current.ShockAt >= Tune.SHOCK_EVERY then
		current.ShockAt = drillClock
		upgradePodFx.Shock(tip - way * 3, way)
	end
end

-- Its legs at `since` seconds after it landed (folding back once leaving), each claw's stomp heard and felt.
local function stepLegs(current: TShown, since: number)
	local drawn = current.Drawn
	local leftAt = current.LeftAt
	local foldAt = current.LeaveHold + (if current.Bore then megaDrillTune.Bore.SpinUp else 0)
	local folding = if leftAt then math.clamp((drillClock - leftAt - foldAt) / Tune.FOLD, 0, 1) else 0
	if folding > 0 and not current.IsFoldHeard then
		current.IsFoldHeard = true
		playDeep("DrillFold", gemDrillPieces.Middle(drawn))
	end
	for index = 1, gemDrillPieces.LegCount(drawn) do
		local from = Tune.LEGS_FROM + (index - 1) * Tune.LEG_EVERY
		local swing = math.clamp((since - from) / Tune.LEG_SWING, 0, 1)
		local share = swing * swing
		local after = since - from - Tune.LEG_SWING
		if after > 0 then
			share = 1 + Tune.LEG_DRIVE * math.max(1 - after / Tune.LEG_BACK, 0)
			if index > current.Stomped then
				current.Stomped = index
				local claw = gemDrillPieces.ClawAt(drawn, index)
				kit.Stomp(claw)
				playDeep("DrillLeg", claw)
				feel(claw, Tune.STOMP_SHAKE, 0.25)
			end
		end
		gemDrillPieces.Leg(drawn, index, share * (1 - folding * folding))
	end
end

-- A cell of its tanks just filled: the whole rig jumps, its tanks flash on every side, fuel heaves out of the hole.
local function lightCell(current: TShown)
	current.Cells += 1
	current.CellAt = drillClock
	current.PopAt = drillClock
	current.PopHeight = Tune.CELL_POP
	current.Revs = 1
	local drawn = current.Drawn
	for side = 0, 3 do
		siegeFx.Glints(gemDrillPieces.LampAt(drawn, current.Cells, side), 6, Palette.Fuel)
		kit.Flare(hopperOn(current, side), 12)
	end
	kit.Heave(current.At, Tune.CELL_HEAVE, 0.6)
	siegeFx.Wave(current.At, 22, 0.4, Palette.Fuel, 1.6)
	SoundsCore.PlayWorldClimb(
		EVENTS,
		"MegaTank",
		gemDrillPieces.Middle(drawn),
		Tune.CELL_FROM * Tune.CELL_CLIMB ^ (current.Cells - 1)
	)
	feel(current.At, Tune.CELL_SHAKE, 0.35, Tune.CELL_PUNCH)
end

-- Its fuel as drawn: what the server has said, less what is still in the air, followed up; each whole cell lit.
local function stepFuel(current: TShown, dt: number)
	local target = math.clamp(current.Fuel - current.Flying * current.PerKill, current.ShownFuel, 1)
	local shownFuel = current.ShownFuel + (target - current.ShownFuel) * (1 - math.exp(-Tune.FUEL_RATE * dt))
	if target - shownFuel < 1e-3 then shownFuel = target end
	current.ShownFuel = shownFuel
	bar.Places[1].Health = shownFuel
	if math.floor(shownFuel * CELLS + 1e-3) > current.Cells then lightCell(current) end
end

-- How far down its columns the head is drawn (0 to 1): as full as its tanks are, kicked back up by a cell and shuddered by
-- a chug, and wound back up as it leaves.
local function headDrop(current: TShown, share: number): number
	local drop = current.ShownFuel
	local landedAt = current.LandedAt
	if current.Bore and landedAt then
		-- It came down on its string: wound back up out of the floor before it digs.
		local up = math.clamp((drillClock - landedAt - Tune.STRING_FROM) / Tune.STRING_UP, 0, 1)
		drop = math.max(drop, 1 - up * up * (3 - 2 * up))
	end
	local popSince = drillClock - current.PopAt
	if popSince < 0.6 then
		drop -= Tune.CELL_KICK * math.exp(-8 * popSince) * math.cos(18 * popSince)
	end
	drop -= Tune.CHUG_HEAD * share * math.max(1 - (drillClock - current.KickAt) / Tune.CHUG_KICK_SECONDS, 0)
	drop += Tune.SAG_HEAD * current.Sag * (1 - drop)
	local leftAt = current.LeftAt
	if leftAt then
		local u = math.clamp((drillClock - leftAt) / (current.LeaveHold + Tune.FOLD), 0, 1)
		local eased = u * u * (3 - 2 * u)
		-- Down the hole it is about to follow, or back up to be lifted off.
		drop += ((if current.Bore then 1 else 0) - drop) * eased
	end
	return math.max(drop, 0)
end

-- Its motor: spun up over its boot, idling, roaring as it is fed, dead as it breaks down, past its most as it winds up to
-- burst. Returns its share of a full spin.
local function stepMotor(current: TShown, now: number, dt: number, since: number): number
	local isDigging = now >= current.DigsAt and not current.LeftAt and not current.IsDown
	current.Revs = math.max(current.Revs - Tune.REV_FADE * dt, 0)
	local target = 0
	local leftAt = current.LeftAt
	if leftAt and current.Bore then
		target = if drillClock - leftAt > current.LeaveHold then Tune.FULL_SPIN * Tune.BORE_SPIN else 0
	elseif leftAt or current.IsDown then
		target = 0
	elseif current.EruptingAt then
		target = Tune.FULL_SPIN * Tune.ERUPT_SPIN
	elseif isDigging then
		target = Tune.FULL_SPIN * (Tune.IDLE + (1 - Tune.IDLE) * current.Revs)
	elseif since >= Tune.SPIN_FROM then
		target = Tune.FULL_SPIN * Tune.BOOT_SPIN
	end
	local rate = if target < current.SpinSpeed and current.IsDown then Tune.DOWN_RATE else Tune.SPIN_RATE
	current.SpinSpeed += (target - current.SpinSpeed) * (1 - math.exp(-rate * dt))
	current.Spin = (current.Spin + current.SpinSpeed * dt) % (2 * math.pi)
	current.Wheel = (current.Wheel + current.SpinSpeed * Tune.WHEEL * dt) % (2 * math.pi)
	local share = math.clamp(current.SpinSpeed / Tune.FULL_SPIN, 0, Tune.ERUPT_SPIN)

	local drawn = current.Drawn
	gemDrillPieces.Turn(drawn, headDrop(current, share), current.Spin, current.Wheel)
	local loud = math.min(share, 1)
	loopCue.Step(
		current.Motor,
		if loud <= 0.01 then 0 else Tune.MOTOR_QUIET + (1 - Tune.MOTOR_QUIET) * loud,
		Tune.MOTOR_LOW + (Tune.MOTOR_HIGH - Tune.MOTOR_LOW) * share
	)
	loopCue.Step(
		current.Grind,
		if current.IsBroken and not current.LeftAt then loud else 0,
		Tune.GRIND_LOW + (Tune.GRIND_HIGH - Tune.GRIND_LOW) * share
	)

	local isDiving = leftAt ~= nil and current.Bore ~= nil and drillClock - leftAt > current.LeaveHold
	local heat = if isDiving or current.EruptingAt and not current.LeftAt
		then 1
		elseif isDigging then Tune.GRIND_HEAT * loud
		else 0
	local heatRate = if heat > current.Heat then Tune.HEAT_RATE else Tune.COOL_RATE
	current.Heat += (heat - current.Heat) * (1 - math.exp(-heatRate * dt))
	gemDrillPieces.Heat(drawn, current.Heat)

	current.Chug += dt * share / Tune.CHUG_SECONDS
	if current.Chug >= 1 then
		current.Chug -= 1
		current.ChugSide = -current.ChugSide
		current.KickAt = drillClock
		local stack = gemDrillPieces.StackTop(drawn, current.ChugSide)
		kit.Chug(stack, 0.7 + share)
		SoundsCore.PlayWorldNamed(EVENTS, "DrillChug", stack, math.max(loud, Tune.CHUG_QUIETEST))
	end
	if isDigging and drillClock >= current.SpoilAt then
		if random:NextNumber() < Tune.HEAVE_CHANCE then
			local count = random:NextInteger(Tune.HEAVE_COUNT.Min, Tune.HEAVE_COUNT.Max)
			kit.Heave(current.At, count, Tune.SPOIL_ORE)
		else
			kit.Spoil(current.At, random:NextInteger(Tune.SPOIL_COUNT.Min, Tune.SPOIL_COUNT.Max), Tune.SPOIL_ORE)
		end
		local every = random:NextNumber(Tune.SPOIL_EVERY.Min, Tune.SPOIL_EVERY.Max)
		current.SpoilAt = drillClock + every / math.max(loud, Tune.SPOIL_SLOWEST)
	end

	return share
end

-- How many of its fires burn: all of them as it breaks down, one put out for each share of its repair.
local function firesBurning(current: TShown): number
	if not current.IsDown then return 0 end
	return math.clamp(math.ceil(Tune.FIRES * (1 - current.Health) - 1e-3), 0, Tune.FIRES)
end

-- What is heard for as long as it is broken down: its fires, fewer as each is put out, and the welding, climbing with the
-- repair while somebody is at it.
local function stepDownLoops(current: TShown, middle: Vector3, dt: number)
	local burning = firesBurning(current)
	local fire = if burning > 0 then Tune.FIRE_LOUD[burning] else 0
	loopCue.Ease(current.Fire, EVENTS, "MegaFire", middle, fire, 1, Tune.LOOP_RATE, dt)
	-- Whole again, the welding fades at the top of its climb.
	local mended = if current.IsDown then current.Health else 1
	local weld = if current.IsDown and current.Repairers > 0
		then Tune.WELD_QUIET + (1 - Tune.WELD_QUIET) * mended
		else 0
	local speed = 1 + (Tune.WELD_HIGH - 1) * mended
	loopCue.Ease(current.Weld, EVENTS, "MegaWeld", middle, weld, speed, Tune.LOOP_RATE, dt)
end

-- Its sag on its spring: over toward a leg as it breaks down, and back up.
local function stepSag(current: TShown, dt: number): CFrame
	local goal = if current.IsDown and not current.LeftAt then 1 else 0
	if goal == 0 and current.Sag == 0 and current.SagVelocity == 0 then return CFrame.identity end
	local w = 2 * math.pi / Tune.SAG_PERIOD
	local step = math.min(dt, 1 / 30)
	current.SagVelocity += (w * w * (goal - current.Sag) - 2 * w * Tune.SAG_DAMPING * current.SagVelocity) * step
	current.Sag += current.SagVelocity * step
	if goal == 0 and math.abs(current.Sag) < 1e-3 and math.abs(current.SagVelocity) < 1e-2 then
		current.Sag, current.SagVelocity = 0, 0
	end
	return CFrame.new(0, -Tune.SAG_DROP * current.Sag, 0)
		* CFrame.fromAxisAngle(current.SagAxis, Tune.SAG * current.Sag)
end

-- A light off each player in its ring into the place `spotOf` picks for them; `onArrive` as each goes in.
local function sendLights(
	current: TShown,
	spotOf: (current: TShown, from: Vector3) -> Vector3,
	color: Color3,
	size: number,
	onArrive: (spot: Vector3) -> ()
)
	local own = Context.RootOf()
	table.clear(reusableRoots)
	Context.Roots(reusableRoots)
	for _, root in reusableRoots do
		local from = root.Position
		if not megaDrillRing.Holds(current.At, from) then continue end
		local spot = spotOf(current, from)
		siegeFx.Soul(
			from,
			function(): Vector3
				return spot
			end,
			color,
			root == own,
			function()
				if shown == current then onArrive(spot) end
			end,
			size
		)
	end
end

-- Mended by who stands in its ring while it has health to get back, welded where their light lands.
local function stepRepair(current: TShown)
	if current.Health >= 0.995 or current.LeftAt or current.EruptingAt or drillClock < current.WeldAt then return end
	current.WeldAt = drillClock + (if current.IsDown then Tune.WELD_EVERY else Tune.MEND_EVERY)
	sendLights(current, hullSpot, Palette.Repair, Tune.WELD_SIZE, kit.Weld)
end

-- Filled by who stands in its ring as it digs: their light goes into a hopper and kicks the motor up.
local function stepFeed(current: TShown, now: number)
	if now < current.DigsAt or drillClock < current.FeedAt then return end
	if current.IsDown or current.LeftAt or current.EruptingAt then return end
	current.FeedAt = drillClock + Tune.FEED_EVERY
	sendLights(current, hopperBy, Palette.Fuel, Tune.FEED_SIZE, function(mouth: Vector3)
		current.Revs = math.min(current.Revs + Tune.FEED_KICK, 1)
		kit.Flare(mouth, 2)
	end)
end

-- Its beacon and floodlights: the fuel's amber as it runs, red as it is down or near it, green while it is being repaired,
-- gold as it winds up to burst. Returns whether the blink is on.
local function stepBeacon(current: TShown): boolean
	local drawn = current.Drawn
	local beat = drillClock * Tune.ALARM_RATE
	local isOn = beat % 1 < 0.5
	if not current.IsPowered then
		gemDrillPieces.Beacon(drawn, Palette.Fuel, 0)
		return isOn
	end
	local eruptingAt = current.EruptingAt
	if eruptingAt then
		gemDrillPieces.Beacon(drawn, Palette.FuelPale, 1)
		return isOn
	end
	if current.IsDown or current.Health < Tune.ALARM_FROM then
		local isRepaired = current.IsDown and current.Repairers > 0
		gemDrillPieces.Beacon(
			drawn,
			if isRepaired then Palette.Repair else Palette.Down,
			if isOn or isRepaired then 1 else 0.15
		)
		local whole = math.floor(beat)
		if whole > current.AlarmBeat then
			-- Its first beat counted is already under way: heard from the next blink on.
			local isFirst = current.AlarmBeat == 0
			current.AlarmBeat = whole
			if not isFirst and not isRepaired and whole % Tune.ALARM_EVERY == 0 then
				play("MegaAlarm", gemDrillPieces.BeaconAt(drawn))
			end
		end
		return isOn
	end
	current.AlarmBeat = 0
	gemDrillPieces.Beacon(drawn, Palette.Fuel, 0.8 + 0.2 * math.sin(drillClock * 4))
	return isOn
end

-- Its lift-off, `up` seconds in, on its fires: how high it is.
local function stepLift(current: TShown, up: number): number
	if not current.IsLifting then
		current.IsLifting = true
		upgradePodFx.Lift(current.At)
		playDeep("DrillLift", current.At)
		feel(current.At, Tune.LIFT_SHAKE, 0.8)
		loopCue.Drop(current.Motor)
		loopCue.Drop(current.Grind)
		gemDrillPieces.Solid(current.Drawn, false)
		freeCarriers(current)
		lightCarriers(current, current.At)
	end
	local lift = 0.5 * Tune.LIFT_ACCEL * up * up + 2 * up
	placeCarriers(current, current.At + UP * (lift - 2))
	stepFires(current, CFrame.new(current.At + UP * lift), current.Exit == nil)

	return lift
end

-- Its climb is over and it would stand at `frame`: where it stands as it shrinks into the sky (skyExit), its fires out and
-- what they shed left behind it; nil once it is out of sight.
local function leave(current: TShown, frame: CFrame): CFrame?
	local exit = current.Exit
	if not exit then
		exit = skyExit.New(current.Drawn.Model, drillClock)
		current.Exit = exit
		freeCarriers(current)
	end
	return skyExit.Step(exit, frame, drillClock)
end

-- What is left of its fall: its zone on the floor and the fires' light, let go once they have faded.
local function stepLanded(current: TShown, dt: number)
	local warning = current.Warning
	if warning and not upgradePodFx.DrawWarning(warning, current.At, Tune.ZONE_RADIUS, 1, 0, dt) then
		upgradePodFx.FreeWarning(warning)
		current.Warning = nil
	end
	local offAt = current.CarriersOffAt
	if offAt and drillClock - offAt > 3 then freeCarriers(current) end
end

-- Coming to life `since` seconds after it landed: its beacon, its motor, then its string into the ground.
local function stepBoot(current: TShown, now: number, since: number)
	if current.LeftAt then return end
	local drawn = current.Drawn
	local at = current.At
	if not current.IsPowered and since >= Tune.POWER_AT then
		current.IsPowered = true
		local beacon = gemDrillPieces.BeaconAt(drawn)
		playDeep("DrillPower", beacon)
		upgradePodFx.Segment(beacon)
		for side = -1, 1, 2 do
			kit.Chug(gemDrillPieces.StackTop(drawn, side), 2.5)
		end
	end
	if not current.IsSpinning and since >= Tune.SPIN_FROM then
		current.IsSpinning = true
		playDeep("DrillSpinUp", gemDrillPieces.Crown(drawn))
		loopCue.Start(current.Motor, EVENTS, "DrillMotor", at + UP * Tune.MOTOR_UP)
	end
	if not current.IsBroken and now >= current.DigsAt then
		current.IsBroken = true
		kit.BreakGround(at)
		kit.Heave(at, 14, 0)
		playDeep("DrillBreak", at)
		loopCue.Start(current.Grind, EVENTS, "DrillGrind", at + UP)
		feel(at, Tune.BREAK_SHAKE, 0.5, 3)
	end
end

-- Where its body is this frame, `lift` studs up: driven in and springing back as it landed, juddering with its motor at
-- `share` of its spin (harder by `winding`), kicked by each chug, jumping at each cell, sagging while it is down.
local function frameOf(current: TShown, since: number, dt: number, share: number, winding: number, lift: number): CFrame
	local decay = if since < Tune.SETTLE_SECONDS then math.exp(-Tune.SETTLE_RATE * since) else 0
	local sink = -Tune.SINK * decay * math.cos(Tune.SETTLE_FREQUENCY * since)
	local rock = Tune.ROCK * decay * math.sin(Tune.SETTLE_FREQUENCY * 1.2 * since)

	local kicked = math.max(1 - (drillClock - current.KickAt) / Tune.CHUG_KICK_SECONDS, 0)
	local kick = Tune.CHUG_KICK * math.min(share, 1) * kicked
	local popSince = drillClock - current.PopAt
	local pop = if popSince < 0.8
		then math.max(current.PopHeight * math.exp(-6 * popSince) * math.cos(13 * popSince), -0.5)
		else 0

	local judder = Tune.JUDDER * share * (1 + 3 * winding)
	local tip = Tune.JUDDER_TILT * share
	local t = drillClock * Tune.JUDDER_RATE
	local shake = Vector3.new(math.noise(t, 1.3), math.noise(t, 7.1) * 0.5, math.noise(t, 13.7)) * judder
	local tilt = CFrame.Angles(rock + math.noise(t, 21.1) * tip, 0, rock * 0.5 + math.noise(t, 29.3) * tip)
	return CFrame.new(current.At + UP * (sink + kick + pop + lift) + shake) * stepSag(current, dt) * tilt
end

-- Its tanks and its paint: the cells lit, the newest flashing and the next filling, the bite's flash, all of it flickering
-- by `winding`. Leaving, its tanks run dry from the top.
local function stepTanks(current: TShown, winding: number)
	local drawn = current.Drawn
	local leftAt = current.LeftAt
	local bitten = math.max(1 - (drillClock - current.BittenAt) / Tune.BITE_FLASH, 0)
	gemDrillPieces.Flash(drawn, math.max(bitten, winding * 0.35))

	local flash = math.max(1 - (drillClock - current.CellAt) / Tune.CELL_FLASH, 0)
	if winding > 0 then flash = math.max(flash, 0.5 + 0.5 * math.sin(drillClock * 30)) end
	local lit, filling = current.Cells, math.clamp(current.ShownFuel * CELLS - current.Cells, 0, 1)
	if leftAt then
		local emptied = math.clamp((drillClock - leftAt - 0.6) / (current.LeaveHold + Tune.FOLD), 0, 1)
		lit, filling = math.ceil(lit * (1 - emptied)), 0
	end
	gemDrillPieces.Lamps(drawn, lit, flash, filling)
end

-- What comes off it: its spoil's dirt at `share` of its spin, the smoke and the fires of what it has suffered, and its
-- geyser.
local function stepFx(current: TShown, share: number)
	local drawn = current.Drawn
	local at = current.At
	local leftAt = current.LeftAt
	local middle = gemDrillPieces.Middle(drawn) + UP * 2 * SCALE
	local hurt = if leftAt
		then 0
		elseif current.IsDown then 1
		else math.clamp((Tune.SMOKE_FROM - current.Health) / Tune.SMOKE_FROM, 0, 1)
	local dig = if current.IsBroken and not leftAt then math.min(share, 1) else 0
	kit.Run(current.Runner, at + UP * 0.3, middle, dig, hurt)

	-- The last opened goes out last.
	local out = Tune.FIRES - firesBurning(current)
	for index, off in current.BurnAt do
		kit.SetFire(current.Burns[index], drawn.Heart.CFrame:PointToWorldSpace(off), if index > out then 1 else 0)
	end

	local spouting = drillClock - current.GeyserAt - Tune.GEYSER_SECONDS
	kit.SetGeyser(current.Geyser, at + UP * Tune.GEYSER_UP, math.clamp(1 - spouting / Tune.GEYSER_FADE, 0, 1))

	if not current.IsDown or drillClock < current.SparkAt then return end
	current.SparkAt = drillClock + random:NextNumber(Tune.SPARK_EVERY.Min, Tune.SPARK_EVERY.Max)
	kit.Bite(hullSpot(current))
	-- Its stacks choking out black, seen from across the map.
	current.ChugSide = -current.ChugSide
	kit.Chug(gemDrillPieces.StackTop(drawn, current.ChugSide), 2)
end

local function stepRing(current: TShown, since: number, winding: number, isBlinkOn: boolean, dt: number)
	local ring = current.Ring
	local state = ring.State
	local leftAt = current.LeftAt
	state.Since = since
	state.LeftFor = if leftAt then drillClock - leftAt else nil
	state.Winding = if current.EruptingAt then winding else nil
	state.IsPowered = current.IsPowered
	state.IsDown = current.IsDown
	state.Health = current.Health
	state.Repairers = current.Repairers
	state.IsBlinkOn = isBlinkOn
	state.IsInRing = bar.IsInRing
	megaDrillRing.Step(ring, dt)
end

-- Away down through the floor, `t` seconds after its string began to turn. Returns false once it is out of sight.
local function stepDive(current: TShown, way: drillBore.TWay, t: number, dt: number): boolean
	if not current.IsLifting then
		current.IsLifting = true
		gemDrillPieces.Solid(current.Drawn, false)
	end
	local wasUnder = way.IsUnder
	local sunk, shake, _, isOut = drillBore.Dive(way, t, dt)
	if way.IsUnder and not wasUnder then
		loopCue.Drop(current.Motor)
		loopCue.Drop(current.Grind)
	end
	gemDrillPieces.Place(current.Drawn, CFrame.new(current.At - UP * sunk) * shake)
	stepTanks(current, 0)
	stepFx(current, 0)
	return not isOut
end

-- One frame of it standing at `now` (the game clock).
local function stepStanding(current: TShown, now: number, dt: number)
	local drawn = current.Drawn
	local since = drillClock - (current.LandedAt or drillClock)
	stepLanded(current, dt)
	stepLegs(current, since)
	stepBoot(current, now, since)
	local own = Context.RootOf()
	bar.IsInRing = own ~= nil and megaDrillRing.Holds(current.At, own.Position)
	stepRepair(current)
	stepFeed(current, now)
	stepFuel(current, dt)
	local share = stepMotor(current, now, dt, since)
	stepDownLoops(current, gemDrillPieces.Middle(drawn), dt)

	local eruptingAt = current.EruptingAt
	local winding = if eruptingAt then math.clamp((drillClock - eruptingAt) / megaDrillTune.ERUPT_SECONDS, 0, 1) else 0
	if winding > 0 and drillClock - current.ShakenAt >= Tune.ERUPT_SHAKE_EVERY then
		current.ShakenAt = drillClock
		feel(current.At, Tune.ERUPT_SHAKE * winding, Tune.ERUPT_SHAKE_EVERY * 2)
	end
	stepRing(current, since, winding, stepBeacon(current), dt)

	local leftAt = current.LeftAt
	local bored = current.Bore
	if leftAt and bored and drillClock - leftAt >= current.LeaveHold then
		if not stepDive(current, bored, drillClock - leftAt - current.LeaveHold, dt) then forget() end
		return
	end
	local up = if leftAt and not bored then drillClock - leftAt - current.LeaveHold - Tune.FOLD else -1
	local lift = if up >= 0 then stepLift(current, up) else 0
	local frame = frameOf(current, since, dt, share, winding, lift)
	if up >= Tune.LIFT_SECONDS then
		local leaving = leave(current, frame)
		if not leaving then
			forget()
			return
		end
		frame = leaving
	end
	gemDrillPieces.Place(drawn, frame)
	stepTanks(current, winding)
	stepFx(current, share)
end

-- ============================== The frame

-- Once a frame, with the real seconds since the last. siegeFx is stepped by the siege's own show.
function megaDrillShow.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	drillClock += dt
	kit.Step(TimeCore.TimeScale)
	fxLater.Step(later, drillClock)
	for index = #waves, 1, -1 do
		local wave = waves[index]
		if drillClock < wave.At then continue end
		table.remove(waves, index)
		-- Steady: the server kills each body as it reaches it.
		siegeFx.Wave(wave.Center, wave.Reach, wave.Reach / wave.Speed, Palette.Blast, Tune.BURST_THICK, true)
	end
	local current = shown
	drillBore.Step()
	if not current then return end
	upgradePodFx.Step(TimeCore.TimeScale)
	meteorFx.Step(TimeCore.TimeScale)
	if current.State == "Falling" then
		stepFall(current, TimeCore.GameClock, dt)
	else
		stepStanding(current, TimeCore.GameClock, dt)
	end
end

-- ============================== The server's word

-- It is let go, to land at `at` in `seconds` (game seconds).
function megaDrillShow.Falling(site: number, at: Vector3, seconds: number)
	local current = begin(site, at, TimeCore.GameClock + seconds)
	current.Warning = upgradePodFx.NewWarning(Tune.ZONE_RADIUS)
	current.WarnSeconds = math.max(seconds, Tune.ZONE_SECONDS)
	if seconds > 1 then SoundsCore.PlayFlatNamed(EVENTS, "DrillStart") end
end

-- Where its hull is open this time, FIRES places round it and up it, and the side it sags over to.
local function openHull(current: TShown)
	local angle = random:NextNumber(0, 2 * math.pi)
	current.SagAxis = Vector3.new(math.cos(angle), 0, math.sin(angle))
	for index = 1, Tune.FIRES do
		local turn = angle + (index - 1) * 2 * math.pi / Tune.FIRES
		local out = Vector3.new(math.sin(turn), 0, math.cos(turn))
		current.BurnAt[index] = (out * 2.5 + UP * (4.2 + 0.7 * index)) * SCALE
	end
end

-- It is down (Missions.DrillLanded's word). Returns whether it was new to this client (a player who came in on it).
function megaDrillShow.Landed(
	site: number,
	at: Vector3,
	fuel: number,
	health: number,
	isDown: boolean,
	bootLeft: number,
	isShown: boolean
): boolean
	local now = TimeCore.GameClock
	local known = shown
	local isNew = not known or isShown
	local current = if known and not isNew then known else begin(site, at, now)
	current.DigsAt = now + bootLeft
	if not isShown and current.State == "Falling" then
		-- The server lands it on its own clock: one this client has not drawn down yet lands now.
		land(current)
		return isNew
	end
	if current.State ~= "Falling" then return isNew end

	-- A player who came in on it standing: braced, its ring up, its tanks as full as they are.
	current.State = "Standing"
	if current.Bore then drillBore.Stand(current.Bore) end
	current.LandedAt = drillClock - 60
	current.Stomped = gemDrillPieces.LegCount(current.Drawn)
	current.IsPowered = true
	current.IsSpinning = true
	current.IsBroken = bootLeft <= 0
	current.Fuel = fuel
	current.ShownFuel = fuel
	current.Cells = math.floor(fuel * CELLS + 1e-3)
	current.Health = health
	current.IsDown = isDown
	megaDrillRing.Stand(current.Ring, health)
	if isDown then
		current.Sag = 1
		openHull(current)
	end
	bar.IsDown = isDown
	bar.Places[1].Health = fuel
	bar.Places[2].Health = health
	loopCue.Start(current.Motor, EVENTS, "DrillMotor", at + UP * Tune.MOTOR_UP)
	if current.IsBroken then loopCue.Start(current.Grind, EVENTS, "DrillGrind", at + UP) end
	gemDrillPieces.Solid(current.Drawn, true)
	return isNew
end

local function breakDown(current: TShown)
	current.IsDown = true
	current.AlarmBeat = 0
	megaDrillRing.Redden(current.Ring)
	openHull(current)
	-- Blown open from the outside, one place after another, each left burning.
	for index, off in current.BurnAt do
		fxLater.Add(later, drillClock + 0.16 * (index - 1), function()
			if shown ~= current then return end
			local spot = current.At + off + Vector3.new(off.X, 0, off.Z).Unit * 2
			kit.Blast(spot, 0.8)
			siegeFx.Chips(spot, 7, Palette.Blast)
			feel(current.At, Tune.DOWN_SHAKE * 0.6, 0.3)
		end)
	end
	local middle = gemDrillPieces.Middle(current.Drawn)
	siegeFx.Wave(current.At, 30, 0.5, Palette.Down, 2.4)
	Context.Word(middle + UP * 4, "BROKEN DOWN!")
	play("MegaDown", middle)
	feel(current.At, Tune.DOWN_SHAKE, 0.6, Tune.DOWN_PUNCH)
end

-- Whole again: it jumps, its stacks blow, and a wave throws the crowd off it (the server's throw).
local function startAgain(current: TShown)
	current.IsDown = false
	current.PopAt = drillClock
	current.PopHeight = Tune.START_POP
	current.Revs = 1
	local drawn = current.Drawn
	local middle = gemDrillPieces.Middle(drawn)
	for side = 0, 3 do
		siegeFx.Glints(gemDrillPieces.LampAt(drawn, CELLS // 2, side), 10, Palette.Repair)
	end
	for side = -1, 1, 2 do
		kit.Chug(gemDrillPieces.StackTop(drawn, side), 4)
	end
	megaDrillRing.Cheer(current.Ring)
	kit.Heave(current.At, 14, 0.2)
	siegeFx.Wave(current.At, Tune.START_REACH, 0.5, Palette.Repair, 3.5)
	siegeFx.Wave(current.At, megaDrillTune.RING, 0.75, Palette.Fuel, 2)
	Context.Word(middle + UP * 4, "BACK ON!")
	play("MegaBackOn", middle)
	feel(current.At, Tune.START_SHAKE, 0.5, Tune.START_PUNCH)
end

-- Its fuel and health (Missions.DrillState's word).
function megaDrillShow.State(fuel: number, health: number, isDown: boolean, repairers: number)
	local current = shown
	if not current or current.State == "Falling" then return end
	current.Fuel = math.max(fuel, current.Fuel)
	current.Repairers = repairers
	bar.Repairers = repairers
	if isDown and not current.IsDown then
		breakDown(current)
	elseif not isDown and current.IsDown then
		startAgain(current)
	elseif health < current.Health - 1e-4 and not isDown then
		-- Bitten: a flash, sparks off a spot of its hull, a clank.
		current.BittenAt = drillClock
		if drillClock - current.BiteFxAt >= Tune.BITE_FX_SECONDS then
			current.BiteFxAt = drillClock
			local angle = random:NextNumber(0, 2 * math.pi)
			local out = Vector3.new(math.sin(angle), 0, math.cos(angle)) * 3.3 * SCALE
			local spot = current.At + out + UP * random:NextNumber(1.5, 5)
			kit.Bite(spot)
			if drillClock - current.BiteSoundAt >= Tune.BITE_SOUND_SECONDS then
				current.BiteSoundAt = drillClock
				playDeep("DrillBite", spot, 0.85)
			end
		end
	end
	current.Health = health
	bar.IsDown = isDown
	bar.Places[2].Health = health

	if isDown then megaDrillRing.Repair(current.Ring, health) end
	if current.Fuel >= 1 and not current.EruptingAt then
		current.EruptingAt = drillClock
		-- Cut to ERUPT_SECONDS, its last breath silent: the burst falls on its end.
		play("MegaWindUp", gemDrillPieces.Crown(current.Drawn))
	end
end

-- Monsters killed in its ring (Missions.DrillFuel): `froms` where each fell, the first `#killers` of them those players'.
-- Each one's fuel out of it into the nearest hopper, where it kicks the motor up.
function megaDrillShow.Fuel(froms: { Vector3 }, killers: { Player }, needed: number)
	local current = shown
	if not current or current.State == "Falling" then return end
	current.PerKill = 1 / math.max(needed, 1)
	for index, from in froms do
		local killer = killers[index]
		local isOwn = killer ~= nil and Context.IsSelf(killer)
		local start = from + UP * 2.5
		local mouth = hopperBy(current, from)
		current.Flying += 1
		siegeFx.Glints(start, 3, Palette.Fuel)
		siegeFx.Soul(
			start,
			function(): Vector3
				return mouth
			end,
			Palette.Fuel,
			isOwn,
			function()
				current.Flying -= 1
				if shown ~= current then return end
				current.Revs = math.min(current.Revs + Tune.REV_KICK, 1)
				siegeFx.Glints(mouth, if isOwn then 7 else 4, Palette.Fuel)
				kit.Flare(mouth, if isOwn then 5 else 3)
				if isOwn then
					-- A little higher as the tanks fill: a stream, so its own takes keep rolling.
					playDeep("SiegeSoul", mouth, 0.8 + 0.5 * current.ShownFuel)
				end
			end,
			Tune.FUEL_SIZE
		)
	end
end

-- It is full and bursts, or is sent off (Missions.DrillDone's word).
function megaDrillShow.Done(outcome: number, takers: { Player }, golds: { number }, speed: number, reach: number)
	bar.IsUp = false
	bar.IsDown = false
	local current = shown
	if not current then return end
	if current.State == "Falling" then
		forget()
		return
	end
	local at = current.At
	local drawn = current.Drawn
	current.IsDown = false
	current.LeftAt = drillClock
	current.LeaveHold = if outcome == EOutcome.Recalled then Tune.RECALL_HOLD else megaDrillTune.LEAVE_HOLD
	current.EruptingAt = nil
	if not current.Bore then playDeep("DrillRetract", gemDrillPieces.Crown(drawn)) end
	-- Its landing's crater sinks as it lifts off; its burst's own (after it, untouched) stands its few seconds.
	endCrater(current, current.LeaveHold + Tune.FOLD)
	if outcome == EOutcome.Recalled then return end
	-- What it takes is thrown out of it as its edge gets there.
	blasts.Roll(at + UP * 2, speed, reach)

	local isLast = outcome == EOutcome.Last
	bar.Places[1].Health = 1
	current.Fuel, current.ShownFuel = 1, 1
	current.Cells = CELLS
	current.CellAt = drillClock
	current.PopAt = drillClock
	current.PopHeight = Tune.START_POP * 1.4
	current.GeyserAt = drillClock
	for index = 0, 4 do
		local turn = index * 2 * math.pi / 5
		local out = Vector3.new(math.sin(turn), 0, math.cos(turn)) * 3.8 * SCALE
		fxLater.Add(later, drillClock + 0.06 * index, function()
			kit.Blast(at + out + UP * 4, 1)
		end)
	end
	kit.BreakGround(at)
	kit.Heave(at, 20, 0.7)
	if current.Bore then
		-- Its hole is under it: the blast without the meteor's crater.
		kit.Blast(at + UP * 5, 2)
	else
		meteorFx.Land(at, Tune.LAND_RADIUS * 0.8, false, 4, true)
	end
	siegeFx.Pillar(at, Palette.Blast, if isLast then Tune.LAST_PILLAR else Tune.PILLAR)
	for side = 0, 3 do
		siegeFx.Glints(gemDrillPieces.LampAt(drawn, CELLS, side), 12, Palette.FuelPale)
	end
	local shownReach = math.min(reach, 260)
	for index = 1, Tune.BURST_WAVES do
		table.insert(
			waves,
			{ At = drillClock + Tune.BURST_GAP * (index - 1), Center = at, Reach = shownReach, Speed = speed }
		)
	end
	play("MegaBurst", at)
	if isLast then
		-- The whole map feels it, however far.
		Context.Shake(Tune.LAST_SHAKE, Tune.SHAKE_ROUGHNESS, 1.5)
		Context.Punch(Tune.BURST_PUNCH, 0.7)
	else
		feel(at, Tune.BURST_SHAKE, 1, Tune.BURST_PUNCH)
	end

	local from = at + UP * 5 * SCALE
	for index, taker in takers do
		local gold = golds[index] or 0
		if gold <= 0 then continue end
		Context.Throw(from, gold, taker)
		if Context.IsSelf(taker) then Context.Gold(from + UP * 4, gold) end
	end
end

-- Nothing of it is left: the run has no mission any more, or takes one on.
function megaDrillShow.Clear()
	bar.IsUp = false
	bar.IsDown = false
	table.clear(waves)
	forget()
end

return megaDrillShow
