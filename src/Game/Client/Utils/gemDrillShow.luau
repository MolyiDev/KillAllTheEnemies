-- The Gem Drill (EventsService/Kinds/Drill) as this client draws it (EventsController.Drill feeds it the server's word,
-- and `Assets/effects/gemdrill` films it through this module): its gold zone on the floor, its fall from orbit on fire
-- punching shock rings (the upgrade pod's), its landing in the meteor's blast and crater, sinking and springing back;
-- its legs swinging down one by one and stomping in, its beacon and motor coming on, the drill string spinning up and
-- breaking the ground; then digging: spinning and juddering, dirt thrown out of its hole and its spoil off its sides
-- as stud bricks on a random beat (a heave now and then, gems among them nearer a vein), a puff out of a stack on each
-- chug, its string sliding down, its health over it; bitten, a flash, sparks and a jam (it slows and grinds, JAMMED!
-- over it), black smoke and a red alarm as it is hurt; each vein a flash and a geyser of gems out of its hole with the
-- Gold and Gems thrown to every player, its lamp lit, the last the jackpot; done or recalled, it folds and lifts off on
-- its fire; broken, it blows apart. The drill is gemDrillPieces (the uploaded rig: its head rides down its columns as
-- it digs, its bit's flutes glow as they grind, its tanks fill a vein at a time), its own effects gemDrillFx; the fall,
-- crater and lift-off are meteorFx's and upgradePodFx's. What the HUD's drill panel draws of it is Bar.
--
-- Under a rock roof (drillBore) it grinds in through it with its string hanging out under it, and leaves down through the
-- floor after it; broken, its husk sinks into that hole.
--
-- What the world round it does (the camera, the figures and coins, this player's body) comes through Context, which
-- the controller fills and a film fakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local drillBore = require(script.Parent.drillBore)
local gemDrillFx = require(script.Parent.gemDrillFx)
local fallLean = require(script.Parent.fallLean)
local gemDrillPieces = require(script.Parent.gemDrillPieces)
local loopCue = require(script.Parent.loopCue)
local meteorFx = require(script.Parent.meteorFx)
local skyExit = require(script.Parent.skyExit)
local upgradePodFx = require(script.Parent.upgradePodFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local drillTune = require(ReplicatedStorage.Shared.Utils.drillTune)

local UP = Vector3.yAxis
local Palette = gemDrillPieces.Palette
-- It is drawn this many times its file (drillTune): every length of it below is the file's times it.
local SCALE = drillTune.SCALE
-- Its cues, each a clip or a bag of takes under ReplicatedStorage.Sounds.Events (Assets/sounds/Review/Drill), silent
-- until it is there. DrillMotor and DrillGrind are Looped.
local EVENTS = "Events"

-- How it ended (Events.DrillEnded), as EventsService/Kinds/Drill numbers it.
local EOutcome = table.freeze({
	Done = 0,
	Broken = 1,
	Recalled = 2,
	Gone = 3,
})

local Tune = table.freeze({
	-- Its fall: seen for its last FALL_SHOWN seconds down FALL_LENGTH studs of sky at ELEVATION degrees from behind it,
	-- turning SPIN of a turn about itself, steady; a shock ring every SHOCK_EVERY seconds. Its zone ZONE_RADIUS out.
	FALL_SHOWN = 2.3,
	FALL_LENGTH = 320,
	ELEVATION = 52,
	SPIN = 0.5,
	SHOCK_EVERY = 0.15,
	ZONE_RADIUS = 6 * SCALE,
	-- Its landing: the meteor's blast at LAND_RADIUS, its crater standing until it lifts off or its husk sinks
	-- (CRATER_HOLD only a bound: a bitten dig runs past 100 s); it drives SINK studs in and springs back, rocking ROCK
	-- rad, still after SETTLE_SECONDS.
	LAND_RADIUS = 10 * SCALE,
	CRATER_HOLD = 600,
	SINK = 1.4 * SCALE,
	SETTLE_SECONDS = 1.4,
	SETTLE_RATE = 6,
	SETTLE_FREQUENCY = 11,
	ROCK = 0.06,
	-- This player, standing in its foot as it lands, is put out this far from its middle (its body is solid).
	CLEAR_OUT = 4.5 * SCALE,
	-- Bracing: its legs swing down one after another from LEGS_FROM, LEG_EVERY apart, each over LEG_SWING (falling
	-- faster as it goes) and driving its foot a little in (LEG_DRIVE of a swing more, and back over LEG_BACK: its legs
	-- are 6.5 studs to the ankle, so a share of their swing goes far); its body jolts JOLT rad toward each stomp.
	LEGS_FROM = 0.3,
	LEG_EVERY = 0.13,
	LEG_SWING = 0.26,
	LEG_DRIVE = 0.035,
	LEG_BACK = 0.12,
	JOLT = 0.035,
	-- Its beacon comes on POWER_AT seconds after it lands, its motor SPIN_FROM, spinning up toward BOOT_SPIN of a full
	-- spin by the time it digs.
	POWER_AT = 0.95,
	SPIN_FROM = 1.1,
	BOOT_SPIN = 0.55,
	-- Its drill string's spin in rad a second, full and jammed, eased toward at SPIN_RATE (faster down: a jam bites)
	-- and kicked KICK more as a vein is struck; the pulley turns at WHEEL of it.
	FULL_SPIN = 15,
	JAM_SPIN = 4,
	SPIN_RATE = 3,
	SPIN_JAM_RATE = 10,
	-- Its rush (every monster dead: EventsService's hurry): its string RUSH_SPIN times its full spin, its bit white hot,
	-- its judder RUSH_JUDDER more, its chugs and its spoil as much quicker; it sets off with a heave of RUSH_HEAVE.
	RUSH_SPIN = 2.1,
	RUSH_JUDDER = 0.05 * SCALE,
	RUSH_HEAVE = 9,
	VEIN_KICK = 9,
	WHEEL = 0.55,
	-- Its judder: this far at full spin, JAM_JUDDER more while jammed, at JUDDER_RATE.
	JUDDER = 0.035 * SCALE,
	JAM_JUDDER = 0.1 * SCALE,
	JUDDER_TILT = 0.012,
	JUDDER_RATE = 31,
	-- A chug of its motor every CHUG_SECONDS at full spin (slower as it slows): a puff out of a stack, a kick up of its
	-- body and CHUG_HEAD of the head's ride up its columns.
	CHUG_SECONDS = 0.36,
	CHUG_KICK = 0.07 * SCALE,
	CHUG_HEAD = 0.025,
	-- Its bit's flutes: white hot from its fall (FALL_HEAT), cooling at COOL_RATE; grinding at GRIND_HEAT of full spin,
	-- JAM_HEAT jammed (a bite slows it and the bit grinds against the rock), heating at HEAT_RATE; a vein flashes them
	-- full.
	FALL_HEAT = 1,
	GRIND_HEAT = 0.6,
	JAM_HEAT = 1,
	HEAT_RATE = 1.4,
	COOL_RATE = 0.7,
	-- The next vein's cells fill as it digs toward it, breathing at FILL_RATE (rad a second) by FILL_BREATH of it.
	FILL_RATE = 7,
	FILL_BREATH = 0.25,
	-- A vein kicks its head HEAD_KICK of its ride back up its columns, springing back.
	HEAD_KICK = 0.06,
	-- Gem glints out of its hole as it digs, every GLINT_SECONDS.
	GLINT_SECONDS = 0.55,
	-- Its spoil off its sides: SPOIL_COUNT bricks every SPOIL_EVERY seconds at full spin, less often the slower it
	-- spins (a jam's quarter spin throws a quarter as often; never slower than at SPOIL_SLOWEST), one throw in
	-- HEAVE_CHANCE a heave of HEAVE_COUNT; gems among them from SPOIL_GEMS of a vein's depth, up to SPOIL_GEMS_MOST of
	-- them just over one. Breaking the ground heaves BREAK_HEAVE, a vein VEIN_HEAVE (half of them gems).
	SPOIL_EVERY = NumberRange.new(0.16, 0.48),
	SPOIL_COUNT = NumberRange.new(1, 3),
	SPOIL_SLOWEST = 0.2,
	HEAVE_CHANCE = 0.16,
	HEAVE_COUNT = NumberRange.new(5, 8),
	SPOIL_GEMS = 0.5,
	SPOIL_GEMS_MOST = 0.3,
	BREAK_HEAVE = 12,
	VEIN_HEAVE = 10,
	-- A bite: its flash over BITE_FLASH, its sparks and cue at most every BITE_FX_SECONDS; JAMMED! over it at most
	-- every JAM_WORD_SECONDS.
	BITE_FLASH = 0.14,
	BITE_FX_SECONDS = 0.09,
	JAM_WORD_SECONDS = 2.4,
	-- Hurt: smoke from SMOKE_FROM of its health down, the alarm (red, blinking ALARM_RATE a second, a tick each) under
	-- ALARM_FROM.
	SMOKE_FROM = 0.6,
	ALARM_FROM = 0.35,
	ALARM_RATE = 3.5,
	-- A vein: its lamp flashes over LAMP_FLASH; it is kicked VEIN_POP studs up and springs back; the cue is VEIN_RISE
	-- higher a vein (reward sounds rise).
	LAMP_FLASH = 0.6,
	VEIN_POP = 0.45 * SCALE,
	VEIN_RISE = 0.07,
	-- The view's answer, within SHAKE_REACH studs, full within SHAKE_NEAR; a lens punch within PUNCH_NEAR.
	LAND_SHAKE = 2.2,
	LAND_SHAKE_SECONDS = 0.65,
	LAND_PUNCH = 4.5,
	LAND_PUNCH_SECONDS = 0.4,
	STOMP_SHAKE = 0.35,
	BREAK_SHAKE = 0.9,
	BREAK_PUNCH = 2.5,
	VEIN_SHAKE = 0.8,
	VEIN_PUNCH = 3,
	JACKPOT_SHAKE = 1.6,
	JACKPOT_PUNCH = 5,
	WRECK_SHAKE = 2,
	WRECK_PUNCH = 5,
	SHAKE_NEAR = 18,
	SHAKE_REACH = 150,
	SHAKE_ROUGHNESS = 0.4,
	PUNCH_NEAR = 45,
	-- Under a rock roof: its string turns BORE_SPIN of full as it comes through; down, it is wound back up out of the
	-- floor over STRING_UP seconds from STRING_FROM.
	BORE_SPIN = 1.3,
	STRING_FROM = 0.75,
	STRING_UP = 1.35,
	-- Leaving: it holds drillTune.LEAVE_HOLD (its jackpot's geyser read first; RECALL_HOLD recalled), its head winding back up its
	-- columns from RETRACT_FROM of the hold, folds its legs over FOLD, then lifts off at LIFT_ACCEL studs a second a
	-- second, shrinking into the sky after LIFT_SECONDS (skyExit).
	RECALL_HOLD = 0.35,
	RETRACT_FROM = 0.35,
	FOLD = 0.45,
	LIFT_ACCEL = 70,
	LIFT_SECONDS = 2.6,
	-- Broken: its legs, head, string, flywheels and beacon thrown out this fast and up; the charred husk knocked over
	-- HUSK_TIP rad (a spring), smoking for HUSK_HOLD, then sinking HUSK_DEPTH studs into its crater over HUSK_SINK.
	WRECK_OUT = 26,
	WRECK_UP = 30,
	HUSK_TIP = 0.2,
	HUSK_HOLD = 2.4,
	HUSK_SINK = 1.4,
	HUSK_DEPTH = 15 * SCALE,
	-- The motor's loop, MOTOR_UP studs over its foot (its motor, up its gantry): its Volume at MOTOR_QUIET of its own
	-- still, all of it at full spin; its pitch MOTOR_LOW to MOTOR_HIGH.
	MOTOR_UP = 9 * SCALE,
	MOTOR_QUIET = 0.35,
	MOTOR_LOW = 0.55,
	MOTOR_HIGH = 1.05,
	-- The bit's grind (a loop while it digs): its Volume follows the bit's heat (a jam grinds hardest), its pitch
	-- GRIND_LOW to GRIND_HIGH with the spin (a jam drags it down).
	GRIND_LOW = 0.78,
	GRIND_HIGH = 1,
	-- A bite's clank at most every BITE_SOUND_SECONDS (a crowd bites many a second; the sparks keep their own pace).
	BITE_SOUND_SECONDS = 0.16,
	-- A chug's cue at the motor's share of its Volume, never under CHUG_QUIETEST.
	CHUG_QUIETEST = 0.3,
	-- The Gems' figure stands this far over the Gold's.
	GEMS_LIFT = 3.5,
})

type TState = "Falling" | "Standing" | "Wrecked"

-- A loop it plays (nil until started), its Volume as authored, and its Volume and speed as last written.

type TShown = {
	At: Vector3,
	Yaw: number,
	Turn: CFrame,
	State: TState,
	-- How it drills in and out, nil under an open sky.
	Bore: drillBore.TWay?,
	WarnSeconds: number,
	-- Game clock: its landing and its first bite into the floor.
	LandsAt: number,
	DigsAt: number,
	Warning: upgradePodFx.TWarning?,
	Way: Vector3,
	-- Leaned along its fall (fallLean).
	Lean: CFrame,
	Carrier: meteorFx.TCarrier?,
	CarrierOffAt: number?,
	IsFallHeard: boolean,
	ShockAt: number,
	-- On its own clock: landed (nil while it falls), left (nil while it stands).
	LandedAt: number?,
	LeftAt: number?,
	LeaveHold: number,
	IsLifting: boolean,
	-- Its crater (drawn by its landing on this client), until it lifts off or its husk sinks.
	Crater: meteorFx.TCrater?,
	-- Its leaving once its climb is over.
	Exit: skyExit.TExit?,
	-- What it has done of its boot: legs stomped, powered, motor started, ground broken.
	Stomped: number,
	IsPowered: boolean,
	IsSpinning: boolean,
	IsBroken: boolean,
	-- Depth as the server last said and the game clock it said it, and its pace.
	Depth: number,
	DepthAt: number,
	Rate: number,
	-- Its pace unbitten (the fastest it was told), against which a slower one is a jam.
	FullRate: number,
	ShownDepth: number,
	Health: number,
	Veins: number,
	VeinCount: number,
	-- Its motion: spin and its speed, the flywheels' turn, the chug's count up, a kick's clock, the vein's pop clock,
	-- its bit's heat.
	Spin: number,
	SpinSpeed: number,
	Wheel: number,
	Chug: number,
	ChugSide: number,
	KickAt: number,
	PopAt: number,
	GlintAt: number,
	Heat: number,
	-- Broken: when, and the axis its husk is knocked over about.
	WreckedAt: number,
	WreckAxis: Vector3,
	-- When its next spoil is thrown, on its own clock.
	SpoilAt: number,
	-- Bites: the flash's clock, the last sparks, the last clank, the last JAMMED!, the alarm's last blink counted.
	BittenAt: number,
	BiteFxAt: number,
	BiteSoundAt: number,
	JamWordAt: number,
	AlarmBeat: number,
	LampAt: number,
	-- Leaving: its legs' fold heard; broken: its husk's sinking heard.
	IsFoldHeard: boolean,
	IsSinkHeard: boolean,
	-- Its motor's loop and its bit's grind.
	Motor: loopCue.TLoop,
	Grind: loopCue.TLoop,
	Drawn: gemDrillPieces.TDrill,
	Runner: gemDrillFx.TRunner,
	Blaze: upgradePodFx.TRunner,
}

local gemDrillShow = {}

gemDrillShow.EOutcome = EOutcome

-- What the world round it does, filled by its owner: the camera's shake and lens punch, a word over a spot, this
-- player's Gold and Gems figures, a throw of Gold or Gems (`isGem`) out of a spot to a player, and the root of this
-- player's body.
gemDrillShow.Context = {
	Shake = function(_magnitude: number, _roughness: number, _seconds: number) end,
	Punch = function(_degrees: number, _seconds: number) end,
	Word = function(_at: Vector3, _word: string) end,
	Gold = function(_at: Vector3, _amount: number) end,
	Gems = function(_at: Vector3, _amount: number) end,
	Throw = function(_from: Vector3, _amount: number, _isGem: boolean, _taker: Player) end,
	IsSelf = function(_player: Player): boolean
		return false
	end,
	RootOf = function(): BasePart?
		return nil
	end,
}
local Context = gemDrillShow.Context

-- What the HUD's drill panel draws of it while it runs: whether it is on, whether it stands, how deep it is (0 to 1),
-- its health (0 to 1), the part its health bar rides (nil while none is drawn: the HUD draws the bar over it,
-- gemDrillPieces.BAR_AT off it) and whether the bar is up, its veins and how many are struck, whether it is jammed
-- or racing to the bottom (its rush), the Gold and Gems it paid this player, and once it is over, how (EOutcome; -1 while it runs).
gemDrillShow.Bar = {
	IsUp = false,
	IsStanding = false,
	Depth = 0,
	Health = 1,
	Heart = nil :: BasePart?,
	IsHealthShown = false,
	Veins = 4,
	Struck = 0,
	IsJammed = false,
	IsRushed = false,
	OwnGold = 0,
	OwnGems = 0,
	Outcome = -1,
}

local bar = gemDrillShow.Bar

local shown: TShown? = nil
-- What it draws moves on this: real seconds at the match's scale, so a stopped match holds everything where it is.
local drillClock = 0
local random = Random.new()

local function play(group: string, name: string, at: Vector3, speed: number?): Sound?
	local _, sound = SoundsCore.PlayWorldNamed(group, name, at)
	if sound and speed then
		sound.PlaybackSpeed *= speed
	end
	return sound
end

-- The view's answer to a blow at `at`: shaken by distance, and with `punch` a lens punch when near.
local function feel(at: Vector3, magnitude: number, seconds: number, punch: number?, punchSeconds: number?)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share > 0 then Context.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds) end
	if punch and punchSeconds and distance < Tune.PUNCH_NEAR then Context.Punch(punch * share, punchSeconds) end
end

-- The way up its path from where it lands, out to the sky behind it.
local function wayOf(yaw: number): Vector3
	local elevation = math.rad(Tune.ELEVATION)
	local back = -Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	return (back * math.cos(elevation) + UP * math.sin(elevation)).Unit
end

local function dropLoops(current: TShown)
	loopCue.Drop(current.Motor)
	loopCue.Drop(current.Grind)
end

-- Its motor's loop at `share` of its full spin (louder and higher as it spins up), and its bit's grind at its heat.
local function stepLoops(current: TShown, share: number)
	local motor = if share <= 0.01 then 0 else Tune.MOTOR_QUIET + (1 - Tune.MOTOR_QUIET) * share
	loopCue.Step(current.Motor, motor, Tune.MOTOR_LOW + (Tune.MOTOR_HIGH - Tune.MOTOR_LOW) * share)
	local grind = if current.IsBroken and not current.LeftAt then math.clamp(current.Heat, 0, 1) else 0
	loopCue.Step(current.Grind, grind, Tune.GRIND_LOW + (Tune.GRIND_HIGH - Tune.GRIND_LOW) * share)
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
	dropLoops(current)
	local warning = current.Warning
	if warning then upgradePodFx.FreeWarning(warning) end
	local carrier = current.Carrier
	if carrier then meteorFx.FreeCarrier(carrier) end
	if current.Bore then drillBore.Free(current.Bore) end
	gemDrillFx.FreeRunner(current.Runner)
	upgradePodFx.Run(current.Blaze, current.Blaze.Frame, false, 0)
	current.Blaze.Part:Destroy()
	gemDrillPieces.Free(current.Drawn)
	bar.Heart = nil
	bar.IsHealthShown = false
end

-- What it does for the way it drills.
local boreOwner: drillBore.TOwner = {
	Cue = function(name: string, at: Vector3)
		play(EVENTS, name, at)
	end,
	Feel = function(at: Vector3, magnitude: number, seconds: number, punch: number?)
		feel(at, magnitude, seconds, punch, if punch then seconds * 0.6 else nil)
	end,
	Shed = function(at: Vector3)
		gemDrillFx.RoofDust(at)
	end,
}

local function newShown(at: Vector3, yaw: number, landsAt: number): TShown
	local bored = drillBore.New(drillTune.Bore, boreOwner, at)
	if bored then gemDrillFx.SetRock(bored.FloorColor) end
	local drawn = gemDrillPieces.New()
	drawn.Model.Parent = gemDrillFx.Folder()
	bar.Heart = drawn.Heart
	-- Out of sight until its fall is drawn.
	gemDrillPieces.Place(drawn, CFrame.new(at - UP * 500))
	local blaze = upgradePodFx.NewRunner()
	local way = wayOf(yaw)
	return {
		At = at,
		Yaw = yaw,
		Turn = CFrame.Angles(0, yaw, 0),
		State = "Falling",
		Bore = bored,
		WarnSeconds = drillTune.FALL_SECONDS,
		LandsAt = landsAt,
		DigsAt = math.huge,
		Warning = nil,
		Way = way,
		Lean = fallLean(way),
		Carrier = nil,
		CarrierOffAt = nil,
		IsFallHeard = false,
		ShockAt = -math.huge,
		LandedAt = nil,
		LeftAt = nil,
		LeaveHold = 0,
		IsLifting = false,
		Crater = nil,
		Exit = nil,
		Stomped = 0,
		IsPowered = false,
		IsSpinning = false,
		IsBroken = false,
		Depth = 0,
		DepthAt = TimeCore.GameClock,
		Rate = 0,
		FullRate = 0,
		ShownDepth = 0,
		Health = 1,
		Veins = 0,
		VeinCount = 4,
		Spin = 0,
		SpinSpeed = 0,
		Wheel = 0,
		Chug = 0,
		ChugSide = 1,
		KickAt = -math.huge,
		PopAt = -math.huge,
		GlintAt = -math.huge,
		Heat = Tune.FALL_HEAT,
		WreckedAt = 0,
		WreckAxis = Vector3.xAxis,
		SpoilAt = -math.huge,
		BittenAt = -math.huge,
		BiteFxAt = -math.huge,
		BiteSoundAt = -math.huge,
		JamWordAt = -math.huge,
		AlarmBeat = 0,
		LampAt = -math.huge,
		IsFoldHeard = false,
		IsSinkHeard = false,
		Motor = loopCue.New(),
		Grind = loopCue.New(),
		Drawn = drawn,
		Runner = gemDrillFx.NewRunner(),
		Blaze = blaze,
	}
end

-- ============================== Its fall and landing

-- Down as this client draws it: its zone flashing out, the meteor's blast and crater, steam, the view's answer, and
-- this player put out of its foot (its body is solid).
local function land(current: TShown)
	current.LandedAt = drillClock
	current.State = "Standing"
	local warning = current.Warning
	if warning then upgradePodFx.WarningLanded(warning) end
	local carrier = current.Carrier
	if carrier then
		meteorFx.Light(carrier, false, current.At + UP * 2)
		current.CarrierOffAt = drillClock
	end
	local bored = current.Bore
	if bored then
		drillBore.Down(bored)
		gemDrillFx.BreakGround(current.At)
		gemDrillFx.Heave(current.At, Tune.BREAK_HEAVE, 0)
		gemDrillFx.Slam(current.At)
	else
		upgradePodFx.Run(current.Blaze, CFrame.new(current.At), false, 0)
		current.Crater = meteorFx.Land(current.At, Tune.LAND_RADIUS, false, Tune.CRATER_HOLD)
		play(EVENTS, "DrillLand", current.At)
		feel(current.At, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_PUNCH, Tune.LAND_PUNCH_SECONDS)
	end
	upgradePodFx.Land(current.At)
	gemDrillPieces.Solid(current.Drawn, true)

	local root = Context.RootOf()
	if not root then return end
	local flat = Vector3.new(root.Position.X - current.At.X, 0, root.Position.Z - current.At.Z)
	if flat.Magnitude >= Tune.CLEAR_OUT or math.abs(root.Position.Y - current.At.Y) > 8 * SCALE then return end
	local away = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.xAxis
	root.CFrame += away * (Tune.CLEAR_OUT - flat.Magnitude)
end

-- Its fall over its last moment: down its path, turning square, blazing, punching shock rings.
local function stepFall(current: TShown, now: number, dt: number)
	local left = current.LandsAt - now
	local warning = current.Warning
	if warning then
		upgradePodFx.DrawWarning(
			warning,
			current.At,
			Tune.ZONE_RADIUS,
			1 - math.clamp(left / current.WarnSeconds, 0, 1),
			left,
			dt
		)
	end
	if left <= 0 then
		land(current)
		return
	end
	local bored = current.Bore
	if bored then
		local height, shake = drillBore.Arrive(bored, left, dt)
		gemDrillPieces.Place(current.Drawn, CFrame.new(current.At + UP * height) * current.Turn * shake)
		gemDrillPieces.Heat(current.Drawn, 1)
		current.SpinSpeed = Tune.FULL_SPIN * Tune.BORE_SPIN
		current.Spin = (current.Spin + current.SpinSpeed * dt) % (2 * math.pi)
		current.Wheel = (current.Wheel + current.SpinSpeed * Tune.WHEEL * dt) % (2 * math.pi)
		gemDrillPieces.Turn(current.Drawn, 1, current.Spin, current.Wheel)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local share = left / Tune.FALL_SHOWN
	local way = current.Way
	local at = current.At + way * Tune.FALL_LENGTH * share
	local lean = current.Lean
	local spin = CFrame.Angles(0, Tune.SPIN * 2 * math.pi * share, 0)
	gemDrillPieces.Place(current.Drawn, CFrame.new(at) * lean * current.Turn * spin)
	gemDrillPieces.Heat(current.Drawn, current.Heat)
	local tip = at - way * 2.5

	upgradePodFx.Run(current.Blaze, CFrame.new(tip) * lean, true, 1)
	local carrier = current.Carrier
	if not carrier then
		carrier = meteorFx.NewCarrier(nil)
		current.Carrier = carrier
		meteorFx.Light(carrier, true, tip)
	end
	carrier.Part.CFrame = CFrame.new(tip)
	if not current.IsFallHeard then
		current.IsFallHeard = true
		play(EVENTS, "DrillFall", current.At + way * Tune.FALL_LENGTH * 0.3)
	end
	if drillClock - current.ShockAt >= Tune.SHOCK_EVERY then
		current.ShockAt = drillClock
		upgradePodFx.Shock(tip - way * 1.5, way)
	end
end

-- ============================== Standing

-- Its legs at `since` seconds after it landed (folding back once leaving), each claw's stomp heard and felt.
local function stepLegs(current: TShown, since: number)
	local drawn = current.Drawn
	local leftAt = current.LeftAt
	local foldAt = current.LeaveHold + (if current.Bore then drillTune.Bore.SpinUp else 0)
	local folding = if leftAt then math.clamp((drillClock - leftAt - foldAt) / Tune.FOLD, 0, 1) else 0
	if folding > 0 and not current.IsFoldHeard then
		current.IsFoldHeard = true
		play(EVENTS, "DrillFold", gemDrillPieces.Middle(drawn))
	end
	for index = 1, gemDrillPieces.LegCount(drawn) do
		local from = Tune.LEGS_FROM + (index - 1) * Tune.LEG_EVERY
		local swing = math.clamp((since - from) / Tune.LEG_SWING, 0, 1)
		-- Falling faster as it goes, then driven in a little and back.
		local share = swing * swing
		local after = since - from - Tune.LEG_SWING
		if after > 0 then
			share = 1 + Tune.LEG_DRIVE * math.max(1 - after / Tune.LEG_BACK, 0)
			if index > current.Stomped then
				current.Stomped = index
				local claw = gemDrillPieces.ClawAt(drawn, index)
				gemDrillFx.Stomp(claw)
				play(EVENTS, "DrillLeg", claw)
				feel(claw, Tune.STOMP_SHAKE, 0.2)
			end
		end
		gemDrillPieces.Leg(drawn, index, share * (1 - folding * folding))
	end
end

-- Whether it digs slower than its own pace: bitten.
local function isJammedAt(current: TShown, rate: number): boolean
	return rate > 0 and rate < current.FullRate * 0.9
end

-- Whether it races to the bottom: the server's rate is its rush's (drillTune).
local function isRushedAt(rate: number): boolean
	return rate >= 0.99 / drillTune.RUSH_SECONDS
end

-- Its spoil off its sides at `share` of its full spin: a few bricks or a heave, gems among them deeper into a vein, and
-- the next throw drawn further off the slower it spins.
local function throwSpoil(current: TShown, share: number)
	local into = (current.ShownDepth * current.VeinCount) % 1
	local gemShare = Tune.SPOIL_GEMS_MOST * math.clamp((into - Tune.SPOIL_GEMS) / (1 - Tune.SPOIL_GEMS), 0, 1)
	if random:NextNumber() < Tune.HEAVE_CHANCE then
		gemDrillFx.Heave(current.At, random:NextInteger(Tune.HEAVE_COUNT.Min, Tune.HEAVE_COUNT.Max), gemShare)
	else
		gemDrillFx.Spoil(current.At, random:NextInteger(Tune.SPOIL_COUNT.Min, Tune.SPOIL_COUNT.Max), gemShare)
	end
	local every = random:NextNumber(Tune.SPOIL_EVERY.Min, Tune.SPOIL_EVERY.Max)
	current.SpoilAt = drillClock + every / math.max(share, Tune.SPOIL_SLOWEST)
end

-- How deep it is drawn now: the server's word carried on at its pace, never past the next vein before the server
-- strikes it.
local function depthNow(current: TShown, now: number): number
	local nextVein = math.min((current.Veins + 1) / current.VeinCount, 1) - 1e-3
	local carried = current.Depth + current.Rate * math.max(now - current.DepthAt, 0)
	return math.clamp(carried, current.Depth, math.max(nextVein, current.Depth))
end

-- Its alarm and beacon: amber while it works, red and blinking with a tick under ALARM_FROM of its health, gold once
-- its jackpot is struck, out while it is off.
local function stepBeacon(current: TShown)
	local drawn = current.Drawn
	if not current.IsPowered then
		gemDrillPieces.Beacon(drawn, Palette.Lamp, 0)
		return
	end
	if current.Veins >= current.VeinCount then
		gemDrillPieces.Beacon(drawn, Palette.Jackpot, 1)
		return
	end
	if current.Health < Tune.ALARM_FROM and not current.LeftAt then
		local beat = drillClock * Tune.ALARM_RATE
		local isOn = beat % 1 < 0.5
		gemDrillPieces.Beacon(drawn, Palette.Alarm, if isOn then 1 else 0.15)
		local whole = math.floor(beat)
		if whole > current.AlarmBeat then
			-- Its first beat counted is already under way: heard from the next blink on.
			local isFirst = current.AlarmBeat == 0
			current.AlarmBeat = whole
			if not isFirst then play(EVENTS, "DrillAlarm", gemDrillPieces.BeaconAt(drawn)) end
		end
		return
	end
	gemDrillPieces.Beacon(drawn, Palette.Lamp, 0.75 + 0.25 * math.sin(drillClock * 6))
end

-- How far down its columns the head is drawn (0 to 1): as deep as it has dug, kicked back up by a vein and shuddered
-- by a chug (by `share` of its full spin), winding back up to the top as it leaves.
local function headDrop(current: TShown, share: number): number
	local drop = current.ShownDepth
	local landedAt = current.LandedAt
	if current.Bore and landedAt then
		-- It came down on its string: wound back up out of the floor before it digs.
		local up = math.clamp((drillClock - landedAt - Tune.STRING_FROM) / Tune.STRING_UP, 0, 1)
		drop = math.max(drop, 1 - up * up * (3 - 2 * up))
	end
	local popSince = drillClock - current.PopAt
	if popSince < 0.6 then
		drop -= Tune.HEAD_KICK * math.exp(-9 * popSince) * math.cos(22 * popSince)
	end
	drop -= Tune.CHUG_HEAD * share * math.max(1 - (drillClock - current.KickAt) / 0.12, 0)
	local leftAt = current.LeftAt
	if leftAt then
		local from = current.LeaveHold * Tune.RETRACT_FROM
		local u = math.clamp((drillClock - leftAt - from) / (current.LeaveHold - from + Tune.FOLD), 0, 1)
		local eased = u * u * (3 - 2 * u)
		-- Down the hole it is about to follow, or back up to be lifted off.
		drop += ((if current.Bore then 1 else 0) - drop) * eased
	end
	return math.max(drop, 0)
end

-- Its motor: spun up over its boot, full or jammed while it digs, down as it leaves; the string turning, the head
-- riding down, the flywheels turning, the bit heating as it grinds, a chug puffing out of a stack.
local function stepMotor(current: TShown, now: number, dt: number, since: number): (number, boolean)
	local isDigging = now >= current.DigsAt and not current.LeftAt
	local isJammed = isDigging and isJammedAt(current, current.Rate)
	local isRushed = isDigging and isRushedAt(current.Rate)
	local target = 0
	local leftAt = current.LeftAt
	local isDiving = leftAt ~= nil and current.Bore ~= nil and drillClock - leftAt > current.LeaveHold
	if isDiving then
		target = Tune.FULL_SPIN * Tune.BORE_SPIN
	elseif leftAt then
		target = 0
	elseif isDigging then
		target = if isJammed then Tune.JAM_SPIN elseif isRushed then Tune.FULL_SPIN * Tune.RUSH_SPIN else Tune.FULL_SPIN
	elseif since >= Tune.SPIN_FROM then
		local boot = math.max(current.DigsAt - TimeCore.GameClock, 0)
		local share = if boot > 0
			then math.clamp((since - Tune.SPIN_FROM) / (since - Tune.SPIN_FROM + boot), 0, 1)
			else 1
		target = Tune.FULL_SPIN * Tune.BOOT_SPIN * share
	end
	local rate = if target < current.SpinSpeed then Tune.SPIN_JAM_RATE else Tune.SPIN_RATE
	current.SpinSpeed += (target - current.SpinSpeed) * (1 - math.exp(-rate * dt))
	current.Spin = (current.Spin + current.SpinSpeed * dt) % (2 * math.pi)
	current.Wheel = (current.Wheel + current.SpinSpeed * Tune.WHEEL * dt) % (2 * math.pi)
	local share = math.clamp(current.SpinSpeed / Tune.FULL_SPIN, 0, 1)
	-- What it throws and how often it chugs go past full with its rush.
	local pace = if isRushed then math.max(current.SpinSpeed / Tune.FULL_SPIN, share) else share

	local drawn = current.Drawn
	current.ShownDepth = depthNow(current, now)
	gemDrillPieces.Turn(drawn, headDrop(current, share), current.Spin, current.Wheel)
	stepLoops(current, share)

	local heat = if isDiving
		then 1
		elseif leftAt or not isDigging then 0
		elseif isJammed or isRushed then Tune.JAM_HEAT
		else Tune.GRIND_HEAT * share
	local heatRate = if heat > current.Heat then Tune.HEAT_RATE else Tune.COOL_RATE
	current.Heat += (heat - current.Heat) * (1 - math.exp(-heatRate * dt))
	gemDrillPieces.Heat(drawn, current.Heat)

	current.Chug += dt * pace / Tune.CHUG_SECONDS
	if current.Chug >= 1 then
		current.Chug -= 1
		current.ChugSide = -current.ChugSide
		current.KickAt = drillClock
		local stack = gemDrillPieces.StackTop(drawn, current.ChugSide)
		gemDrillFx.Chug(stack, 0.6 + share)
		SoundsCore.PlayWorldNamed(EVENTS, "DrillChug", stack, math.max(share, Tune.CHUG_QUIETEST))
	end
	if isDigging and drillClock - current.GlintAt >= Tune.GLINT_SECONDS then
		current.GlintAt = drillClock
		meteorFx.Sparkle(gemDrillPieces.Hole(drawn) + UP * 0.6, 2)
	end
	if isDigging and drillClock >= current.SpoilAt then throwSpoil(current, pace) end

	return share, isJammed
end

-- Its climb is over and it would stand at `frame`: where it stands as it shrinks into the sky (skyExit), its fire out and
-- what it shed left behind it; nil once it is out of sight.
local function leave(current: TShown, frame: CFrame): CFrame?
	local exit = current.Exit
	if not exit then
		exit = skyExit.New(current.Drawn.Model, drillClock)
		current.Exit = exit
		local fire = current.Carrier
		if fire then meteorFx.FreeCarrier(fire) end
		current.Carrier = nil
	end
	return skyExit.Step(exit, frame, drillClock)
end

-- Away down through the floor, `t` seconds after its string began to turn. Returns false once it is out of sight.
local function stepDive(current: TShown, way: drillBore.TWay, t: number, dt: number): boolean
	if not current.IsLifting then
		current.IsLifting = true
		gemDrillPieces.Solid(current.Drawn, false)
		bar.IsHealthShown = false
	end
	local wasUnder = way.IsUnder
	local sunk, shake, _, isOut = drillBore.Dive(way, t, dt)
	if way.IsUnder and not wasUnder then dropLoops(current) end
	gemDrillPieces.Place(current.Drawn, CFrame.new(current.At - UP * sunk) * current.Turn * shake)
	gemDrillFx.Run(current.Runner, current.At, current.At, 0, 0)
	return not isOut
end

-- One frame of it standing at `now` (the game clock): settling, bracing, booting, digging, hurt, leaving.
local function stepStanding(current: TShown, now: number, dt: number)
	local warning = current.Warning
	if warning and not upgradePodFx.DrawWarning(warning, current.At, Tune.ZONE_RADIUS, 1, 0, dt) then
		upgradePodFx.FreeWarning(warning)
		current.Warning = nil
	end
	local carrier = current.Carrier
	local offAt = current.CarrierOffAt
	if carrier and offAt and drillClock - offAt > 3 then
		meteorFx.FreeCarrier(carrier)
		current.Carrier = nil
	end

	local drawn = current.Drawn
	local since = drillClock - (current.LandedAt or drillClock)
	stepLegs(current, since)
	if not current.IsPowered and since >= Tune.POWER_AT then
		current.IsPowered = true
		play(EVENTS, "DrillPower", gemDrillPieces.BeaconAt(drawn))
		-- The pod's sparks at its beacon, not its power ring: a floor ring that wide reads as the pod's.
		upgradePodFx.Segment(gemDrillPieces.BeaconAt(drawn))
		gemDrillFx.Chug(gemDrillPieces.StackTop(drawn, 1), 2)
		gemDrillFx.Chug(gemDrillPieces.StackTop(drawn, -1), 2)
	end
	if not current.IsSpinning and since >= Tune.SPIN_FROM and not current.LeftAt then
		current.IsSpinning = true
		play(EVENTS, "DrillSpinUp", gemDrillPieces.Crown(drawn))
		loopCue.Start(current.Motor, EVENTS, "DrillMotor", current.At + UP * Tune.MOTOR_UP)
	end
	if not current.IsBroken and now >= current.DigsAt and not current.LeftAt then
		current.IsBroken = true
		gemDrillFx.BreakGround(current.At)
		gemDrillFx.Heave(current.At, Tune.BREAK_HEAVE, 0)
		play(EVENTS, "DrillBreak", current.At)
		loopCue.Start(current.Grind, EVENTS, "DrillGrind", current.At + UP)
		feel(current.At, Tune.BREAK_SHAKE, 0.4, Tune.BREAK_PUNCH, 0.3)
	end

	local share, isJammed = stepMotor(current, now, dt, since)
	bar.Depth = current.ShownDepth
	bar.IsJammed = isJammed
	stepBeacon(current)
	local bored = current.Bore
	local goneAt = current.LeftAt
	if bored and goneAt and drillClock - goneAt >= current.LeaveHold then
		if not stepDive(current, bored, drillClock - goneAt - current.LeaveHold, dt) then forget() end
		return
	end

	-- Its body: settling after the landing, juddering as it digs (harder jammed), kicked on a chug, popped by a vein,
	-- jolted toward a stomp, and lifting off once it leaves.
	local decay = if since < Tune.SETTLE_SECONDS then math.exp(-Tune.SETTLE_RATE * since) else 0
	local sink = -Tune.SINK * decay * math.cos(Tune.SETTLE_FREQUENCY * since)
	local rock = Tune.ROCK * decay * math.sin(Tune.SETTLE_FREQUENCY * 1.2 * since)
	local extra = if isJammed then Tune.JAM_JUDDER elseif bar.IsRushed then Tune.RUSH_JUDDER else 0
	local judder = Tune.JUDDER * share + extra
	local t = drillClock * Tune.JUDDER_RATE
	local shake = Vector3.new(math.noise(t, 1.3), math.noise(t, 7.1) * 0.5, math.noise(t, 13.7)) * judder
	local kick = Tune.CHUG_KICK * share * math.max(1 - (drillClock - current.KickAt) / 0.1, 0)
	local popSince = drillClock - current.PopAt
	local pop = if popSince < 0.6 then Tune.VEIN_POP * math.exp(-7 * popSince) * math.cos(16 * popSince) else 0
	local lastLeg = Tune.LEGS_FROM + (gemDrillPieces.LegCount(drawn) - 1) * Tune.LEG_EVERY + Tune.LEG_SWING
	local jolt = if since > Tune.LEGS_FROM and since < lastLeg + 0.15
		then Tune.JOLT * math.sin((since - Tune.LEGS_FROM) / Tune.LEG_EVERY * math.pi)
		else 0
	local tilt = CFrame.Angles(
		rock + jolt + math.noise(t, 21.1) * Tune.JUDDER_TILT * share,
		0,
		rock * 0.5 + math.noise(t, 29.3) * Tune.JUDDER_TILT * share
	)

	local lift = 0
	local leftAt = current.LeftAt
	local up = if leftAt then drillClock - leftAt - current.LeaveHold - Tune.FOLD else -1
	if up >= 0 then
		if not current.IsLifting then
			current.IsLifting = true
			upgradePodFx.Lift(current.At)
			play(EVENTS, "DrillLift", current.At)
			endCrater(current, 0)
			dropLoops(current)
			gemDrillPieces.Solid(drawn, false)
			bar.IsHealthShown = false
			local fire = meteorFx.NewCarrier(nil)
			if current.Carrier then meteorFx.FreeCarrier(current.Carrier) end
			current.Carrier = fire
			current.CarrierOffAt = nil
			meteorFx.Light(fire, true, current.At)
		end
		lift = 0.5 * Tune.LIFT_ACCEL * up * up + 2 * up
		tilt = CFrame.Angles(0.03 * math.sin(up * 23), 0, 0)
		local fire = current.Carrier
		if fire then fire.Part.CFrame = CFrame.new(current.At + UP * (lift - 1)) end
	end
	local frame = CFrame.new(current.At + UP * (sink + kick + pop + lift) + shake) * current.Turn * tilt
	if up >= Tune.LIFT_SECONDS then
		local leaving = leave(current, frame)
		if not leaving then
			forget()
			return
		end
		frame = leaving
	end
	gemDrillPieces.Place(drawn, frame)

	-- Hurt and bitten: its flash, its health over it, smoke off it.
	local flash = math.max(1 - (drillClock - current.BittenAt) / Tune.BITE_FLASH, 0)
	gemDrillPieces.Flash(drawn, flash)
	bar.IsHealthShown = current.IsBroken and not leftAt
	local lampFlash = math.max(1 - (drillClock - current.LampAt) / Tune.LAMP_FLASH, 0)
	local into = if current.IsBroken and not leftAt
		then math.clamp(current.ShownDepth * current.VeinCount - current.Veins, 0, 1)
		else 0
	local breath = 1 - Tune.FILL_BREATH * (0.5 + 0.5 * math.sin(drillClock * Tune.FILL_RATE))
	gemDrillPieces.Lamps(drawn, current.Veins, lampFlash, into * breath)
	-- Out as it shrinks away: its smoke rides it, and would be drawn out across the sky.
	local hurt = if current.Exit then 0 else math.clamp((Tune.SMOKE_FROM - current.Health) / Tune.SMOKE_FROM, 0, 1)
	local dig = if current.IsBroken and not leftAt then share else 0
	gemDrillFx.Run(current.Runner, current.At + UP * 0.3, gemDrillPieces.Middle(drawn) + UP * 1.5 * SCALE, dig, hurt)
	upgradePodFx.Run(current.Blaze, CFrame.new(current.At + UP * 0.6), false, 0)
end

-- ============================== Broken

-- Its husk knocked over, charred and smoking, then sinking into its crater and gone.
local function stepWreck(current: TShown)
	local since = drillClock - current.WreckedAt
	local tip = Tune.HUSK_TIP * (1 - math.exp(-6 * since) * math.cos(9 * since))
	local sinking = math.max(since - Tune.HUSK_HOLD, 0) / Tune.HUSK_SINK
	local drawn = current.Drawn
	if sinking > 0 and not current.IsSinkHeard then
		current.IsSinkHeard = true
		play(EVENTS, "DrillSink", current.At)
	end
	local frame = CFrame.new(current.At - UP * Tune.HUSK_DEPTH * sinking * sinking) * current.Turn
	gemDrillPieces.Place(drawn, frame * CFrame.fromAxisAngle(current.WreckAxis, tip))
	gemDrillFx.Run(
		current.Runner,
		current.At + UP * 0.3,
		gemDrillPieces.Middle(drawn) + UP * 1.5 * SCALE,
		0,
		1 - sinking
	)
	if sinking >= 1 then
		-- Its hole was under it: open a while, then filled.
		if current.Bore then drillBore.Shut(current.Bore) end
		forget()
	end
end

-- ============================== The frame

-- Once a frame, with the real seconds since the last.
function gemDrillShow.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	drillClock += dt
	gemDrillFx.Step(TimeCore.TimeScale)
	drillBore.Step()
	local current = shown
	if not current then return end
	upgradePodFx.Step(TimeCore.TimeScale)
	meteorFx.Step(TimeCore.TimeScale)

	local now = TimeCore.GameClock
	if current.State == "Falling" then
		stepFall(current, now, dt)
		return
	end
	if current.State == "Wrecked" then
		stepWreck(current)
		return
	end
	stepStanding(current, now, dt)
end

-- ============================== The server's word

local function begin(at: Vector3, yaw: number, landsAt: number): TShown
	forget()
	local current = newShown(at, yaw, landsAt)
	shown = current
	bar.IsUp = true
	bar.IsStanding = false
	bar.Depth = 0
	bar.Health = 1
	bar.Struck = 0
	bar.IsJammed = false
	bar.IsRushed = false
	bar.OwnGold = 0
	bar.OwnGems = 0
	bar.Outcome = -1
	return current
end

-- It is let go, to land at `at` facing `yaw` in `seconds` (game seconds).
function gemDrillShow.Falling(at: Vector3, yaw: number, seconds: number)
	local current = begin(at, yaw, TimeCore.GameClock + seconds)
	current.Warning = upgradePodFx.NewWarning(Tune.ZONE_RADIUS)
	current.WarnSeconds = math.max(seconds, drillTune.FALL_SECONDS)
	if seconds > 1 then SoundsCore.PlayFlatNamed(EVENTS, "DrillStart") end
end

-- It is down (Events.DrillLanded's word). Returns whether it was new to this client (a player who came in on it).
function gemDrillShow.Landed(
	at: Vector3,
	yaw: number,
	depth: number,
	rate: number,
	health: number,
	veinCount: number,
	veins: number,
	bootLeft: number,
	isShown: boolean
): boolean
	local now = TimeCore.GameClock
	local current = shown
	local isNew = not current or isShown
	if isNew then current = begin(at, yaw, now) end
	local made = current :: TShown
	made.DigsAt = now + bootLeft
	made.Depth = depth
	made.DepthAt = now
	made.Rate = rate
	made.FullRate = math.max(made.FullRate, rate)
	made.Health = health
	made.VeinCount = math.max(veinCount, 1)
	made.Veins = veins
	bar.IsStanding = true
	bar.Veins = made.VeinCount
	bar.Struck = veins
	bar.IsRushed = isRushedAt(rate)
	bar.Health = health
	bar.Depth = depth
	if made.State == "Falling" and not isShown then
		-- The server lands it on its own clock: one this client has not drawn down yet lands now.
		land(made)
		return isNew
	end
	if made.State ~= "Falling" then return isNew end

	-- A player who came in on it standing: braced and running, with no landing or stomps of its own.
	local warning = made.Warning
	if warning then upgradePodFx.FreeWarning(warning) end
	made.Warning = nil
	made.State = "Standing"
	if made.Bore then drillBore.Stand(made.Bore) end
	local booted = math.max(2.4 - bootLeft, 0)
	made.LandedAt = drillClock - math.max(booted, Tune.SETTLE_SECONDS + 1)
	made.Stomped = gemDrillPieces.LegCount(made.Drawn)
	made.IsPowered = true
	made.IsSpinning = true
	made.IsBroken = bootLeft <= 0
	made.SpinSpeed = if bootLeft <= 0 then Tune.FULL_SPIN else 0
	loopCue.Start(made.Motor, EVENTS, "DrillMotor", made.At + UP * Tune.MOTOR_UP)
	if made.IsBroken then loopCue.Start(made.Grind, EVENTS, "DrillGrind", made.At + UP) end
	gemDrillPieces.Solid(made.Drawn, true)
	return isNew
end

-- Its pace and health (Events.DrillProgress's word).
function gemDrillShow.Progress(depth: number, rate: number, health: number)
	local current = shown
	if not current then return end
	local now = TimeCore.GameClock
	local wasJammed = isJammedAt(current, current.Rate)
	local wasRushed = isRushedAt(current.Rate)
	current.Depth = math.max(depth, current.Depth)
	current.DepthAt = now
	current.Rate = rate
	current.FullRate = math.max(current.FullRate, rate)
	local isJammed = isJammedAt(current, rate)
	local drawn = current.Drawn
	if isJammed and not wasJammed and drillClock - current.JamWordAt >= Tune.JAM_WORD_SECONDS then
		current.JamWordAt = drillClock
		Context.Word(gemDrillPieces.Crown(drawn) + UP * 1.5, "JAMMED!")
		play(EVENTS, "DrillJam", gemDrillPieces.Crown(drawn))
	end
	-- Nothing left to fight: its motor winds up past full and it goes for the bottom.
	bar.IsRushed = isRushedAt(rate)
	if bar.IsRushed and not wasRushed then
		Context.Word(gemDrillPieces.Crown(drawn) + UP * 1.5, "FULL SPEED!")
		play(EVENTS, "DrillSpinUp", gemDrillPieces.Crown(drawn))
		gemDrillFx.Heave(current.At, Tune.RUSH_HEAVE, 0.3)
		current.SpoilAt = drillClock
	end

	-- Bitten: a flash, sparks off a random spot round its body, a clank.
	if health < current.Health - 1e-4 then
		current.BittenAt = drillClock
		if drillClock - current.BiteFxAt >= Tune.BITE_FX_SECONDS then
			current.BiteFxAt = drillClock
			local around = CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
			local spot = (drawn.Heart.CFrame * around * CFrame.new(0, random:NextNumber(0.8, 5.8) * SCALE, 2.6 * SCALE)).Position
			gemDrillFx.Bite(spot)
			if drillClock - current.BiteSoundAt >= Tune.BITE_SOUND_SECONDS then
				current.BiteSoundAt = drillClock
				play(EVENTS, "DrillBite", spot)
			end
		end
	end
	current.Health = health
	bar.Health = health
end

-- A vein struck and paid (Events.DrillVein's word).
function gemDrillShow.Vein(vein: number, takers: { Player }, golds: { number }, gems: { number })
	local current = shown
	if not current then return end
	local drawn = current.Drawn
	local isJackpot = vein >= current.VeinCount
	current.Veins = vein
	current.Depth = math.max(current.Depth, vein / current.VeinCount)
	current.DepthAt = TimeCore.GameClock
	current.LampAt = drillClock
	current.PopAt = drillClock
	current.SpinSpeed += Tune.VEIN_KICK
	bar.Struck = vein

	local hole = current.At
	gemDrillFx.Vein(hole, isJackpot)
	gemDrillFx.Heave(hole, Tune.VEIN_HEAVE, 0.5)
	current.Heat = 1
	for side = 0, 3 do
		meteorFx.Sparkle(gemDrillPieces.LampAt(drawn, vein, side), 3)
	end
	if isJackpot then
		play(EVENTS, "DrillJackpot", hole)
		feel(hole, Tune.JACKPOT_SHAKE, 0.6, Tune.JACKPOT_PUNCH, 0.45)
	else
		play(EVENTS, "DrillVein", hole, 1 + Tune.VEIN_RISE * (vein - 1))
		feel(hole, Tune.VEIN_SHAKE, 0.4, Tune.VEIN_PUNCH, 0.35)
	end

	-- Its Gold and Gems out of the hole to every player (each a picture of a teammate's), and this player's figures.
	local from = hole + UP * 1.5
	local top = gemDrillPieces.Crown(drawn)
	for i, taker in takers do
		local gold, gem = golds[i] or 0, gems[i] or 0
		if gold > 0 then Context.Throw(from, gold, false, taker) end
		if gem > 0 then Context.Throw(from, gem, true, taker) end
		if not Context.IsSelf(taker) then continue end
		bar.OwnGold += gold
		bar.OwnGems += gem
		if gold > 0 then Context.Gold(top, gold) end
		if gem > 0 then Context.Gems(top + UP * Tune.GEMS_LIFT, gem) end
	end
end

-- It is over (Events.DrillEnded's word: how, and what it paid this player).
function gemDrillShow.Ended(outcome: number, gold: number, gems: number)
	bar.Outcome = outcome
	bar.OwnGold = gold
	bar.OwnGems = gems
	bar.IsJammed = false
	bar.IsRushed = false
	local current = shown
	if outcome == EOutcome.Gone or not current then
		forget()
	elseif outcome == EOutcome.Broken or current.State == "Falling" then
		-- Blown apart: the meteor's blast as its fire, sparks and smoke, its pieces thrown out.
		local drawn = current.Drawn
		local middle = gemDrillPieces.Middle(drawn)
		if current.State ~= "Falling" then
			gemDrillFx.Wreck(middle)
			-- Its landing's crater sinks with the husk; the blast's own (after it, untouched) stands its few seconds.
			endCrater(current, Tune.HUSK_HOLD)
			if not current.Bore then meteorFx.Land(current.At, Tune.LAND_RADIUS * 0.8, false, 6) end
			-- What is thrown is gone from it; the husk stays, knocked over and smoking, until it sinks.
			bar.IsHealthShown = false
			for _, piece in gemDrillPieces.Wreck(drawn) do
				local out = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1))
				local way = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
				local velocity = way * random:NextNumber(0.5, 1) * Tune.WRECK_OUT
					+ UP * random:NextNumber(0.6, 1) * Tune.WRECK_UP
				meteorFx.ThrowPlate(piece, middle + way * 1.5, velocity, current.At.Y)
			end
			play(EVENTS, "DrillWreck", middle)
			feel(middle, Tune.WRECK_SHAKE, 0.7, Tune.WRECK_PUNCH, 0.45)
			dropLoops(current)
			local away = random:NextNumber(0, 2 * math.pi)
			current.State = "Wrecked"
			current.WreckedAt = drillClock
			current.WreckAxis = Vector3.new(math.cos(away), 0, math.sin(away))
			return
		end
		forget()
	elseif not current.LeftAt then
		current.LeftAt = drillClock
		current.LeaveHold = if outcome == EOutcome.Done then drillTune.LEAVE_HOLD else Tune.RECALL_HOLD
		if not current.Bore then play(EVENTS, "DrillRetract", gemDrillPieces.Crown(current.Drawn)) end
	end
end

return gemDrillShow
