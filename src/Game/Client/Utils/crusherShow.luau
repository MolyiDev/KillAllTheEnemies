-- The Crusher (EventsService/Kinds/Crusher) as this client draws it (EventsController.Crusher feeds it the server's
-- word, and `Assets/effects/crusher` films it through this module): its plate's square warned on the floor in the
-- enemies' colour (the hitbox: its fill sweeps across as it charges, pulsing faster once armed); its fall from space on
-- fire punching shock rings (the upgrade pod's and the meteor's), plate first, its thrusters braking white-hot; its
-- landing's crush in the meteor's blast. Then it hovers, bobbing on its thrusters' flames: its plate rises on a hiss of
-- steam and bounces to a stop, its gauges fill a segment at a time (a tick each) while its plate's underside heats and
-- shudders; armed, the gauges flash, its button glows and beats, its plate's lamps blink, sparks crackle round the rim,
-- SHOOT! hangs over the button and the plate cocks up, all faster as its own slam nears. Struck, the button goes down
-- with a flash, the plate jerks up and drops: the slam (crusherFx.Slam), the hull yanked down and springing back, the
-- view shaken; then the crowd it crushed counted over it with its word, its pay squeezed out of all four sides to
-- every player, anybody under it pancaked. Done or recalled, it pulls its plate in and lifts off on its flames. Over it,
-- the bodies under its plate are counted as the server says (Bar.Count). The press is crusherPieces (the uploaded
-- model, Models.md 86), its own effects crusherFx.
--
-- What the world round it does (the camera, the figures and coins, the players' bodies) comes through Context, which
-- the controller fills and a film fakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local crusherFx = require(script.Parent.crusherFx)
local crusherPieces = require(script.Parent.crusherPieces)
local fallLean = require(script.Parent.fallLean)
local loopCue = require(script.Parent.loopCue)
local meteorFx = require(script.Parent.meteorFx)
local skyExit = require(script.Parent.skyExit)
local upgradePodFx = require(script.Parent.upgradePodFx)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local WorldWords = require(script.Parent.Parent.Parent.GlobalClient.UI.WorldWords)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local crusherTune = require(ReplicatedStorage.Shared.Utils.crusherTune)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local UP = Vector3.yAxis
-- The four ways out of its plate's sides, flat.
local SIDES = table.freeze({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis })
local Size = crusherTune.Size
local Timing = crusherTune.Timing
-- It is drawn this many times its file (crusherTune): every length of it below is the file's times it.
local SCALE = crusherTune.SCALE
local Palette = crusherPieces.Palette
-- Its cues, each a clip or a bag of takes under ReplicatedStorage.Sounds.Events, silent until it is there.
-- CrusherHum is Looped.
local EVENTS = "Events"
-- The enemies' warning colour (meteorFx's): its plate is a blow on whoever stands under it.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local WARNING = Color3.new(1.5, 0.18, 0.65)

-- How it ended (Events.CrusherEnded), as EventsService/Kinds/Crusher numbers it.
local EOutcome = table.freeze({
	Done = 0,
	Recalled = 1,
	Gone = 2,
})

local Tune = table.freeze({
	-- Its fall: seen for its last FALL_SHOWN seconds down FALL_LENGTH studs of sky at ELEVATION degrees, a shock ring
	-- every SHOCK_EVERY seconds; its thrusters braking white-hot over the last BRAKE seconds.
	FALL_SHOWN = 2.2,
	FALL_LENGTH = 340,
	ELEVATION = 70,
	SHOCK_EVERY = 0.14,
	BRAKE = 0.7,
	-- Its landing: the meteor's blast at LAND_RADIUS, its crater standing CRATER_HOLD.
	LAND_RADIUS = 12 * SCALE,
	CRATER_HOLD = 6,
	-- Hovering: its hull bobs BOB studs at BOB_RATE (rad a second) and sways SWAY rad.
	BOB = 0.35 * SCALE,
	BOB_RATE = 1.7,
	SWAY = 0.025,
	-- A crush yanks its hull RECOIL studs down, springing back.
	RECOIL = 1.1 * SCALE,
	RECOIL_RATE = 6,
	RECOIL_FREQUENCY = 15,
	-- Its plate's rise: overshooting OVERSHOOT studs past raised and bouncing to rest.
	OVERSHOOT = 0.9 * SCALE,
	-- Charging: its plate shudders up to SHUDDER rad by full charge; armed, it cocks COCK studs up (eased at COCK_RATE)
	-- and the slam's wind-up jerks it WINDUP_LIFT more over the first WINDUP_UP of the wind-up, then it drops.
	SHUDDER = 0.012,
	SHUDDER_RATE = 37,
	COCK = 0.8 * SCALE,
	COCK_RATE = 10,
	WINDUP_LIFT = 1.4 * SCALE,
	WINDUP_UP = 0.6,
	-- Armed: its beat (the gauges' flash, the button's pulse, a beep) from BEAT_SLOW to BEAT_FAST a second as its own
	-- slam nears; sparks crackle round its rim CRACKLE_RATE times a second at the end (a quarter of it at first).
	BEAT_SLOW = 2,
	BEAT_FAST = 9,
	CRACKLE_RATE = 14,
	-- Steam out of its piston every STEAM_EVERY seconds as the plate rises.
	STEAM_EVERY = 0.07,
	-- Its plate's sole: HEAT_FALL hot as it falls (to HEAT_FALL + HEAT_FALL_RISE at the floor), HEAT_CRUSH as it lands
	-- on the crowd, cooling at HEAT_COOL (a rate); white-hot to HEAT_WIND over a wind-up. Its button flashes
	-- white-hot as it is struck, fading at PRESS_FADE. The newest gauge cell flashes over CELL_FLASH seconds.
	HEAT_FALL = 1.2,
	HEAT_FALL_RISE = 0.5,
	HEAT_CRUSH = 1.7,
	HEAT_COOL = 1.8,
	HEAT_WIND = 1.9,
	PRESS_FADE = 5,
	CELL_FLASH = 0.35,
	-- Its thrusters' flames: HOVER as it hovers, more as it brakes, slams and lifts off, settling at FLARE_RATE.
	HOVER = 1,
	BRAKE_FLARE = 2.6,
	SLAM_FLARE = 1.8,
	LIFT_FLARE = 3,
	FLARE_RATE = 3,
	-- The view's answer, within SHAKE_REACH studs, full within SHAKE_NEAR; a lens punch within PUNCH_NEAR.
	LAND_SHAKE = 2.6,
	LAND_PUNCH = 5.5,
	SLAM_SHAKE = 2.2,
	SLAM_PUNCH = 4.5,
	MEGA_SHAKE = 1,
	SHAKE_NEAR = 22,
	SHAKE_REACH = 160,
	SHAKE_ROUGHNESS = 0.45,
	PUNCH_NEAR = 60,
	-- A pancaked player is held flat this long (BodyPoseController.Flatten); this player's own view kicked.
	PANCAKE_SECONDS = 1.1,
	PANCAKE_SHAKE = 1.4,
	-- Leaving: its plate pulled in over PULL_IN, then lifting off at LIFT_ACCEL studs a second a second, shrinking
	-- into the sky after LIFT_SECONDS (skyExit).
	PULL_IN = 0.7,
	LIFT_ACCEL = 60,
	LIFT_SECONDS = 2.8,
	-- The hum's Volume at HUM_QUIET of its own while it hovers, all of it as it brakes or lifts, dying away over the
	-- lift-off; its pitch with it.
	HUM_QUIET = 0.6,
	-- Each gauge cell's tick TICK_CLIMB higher than the last, so the charge is heard advancing (the pod's power strips
	-- climb the same 12%: half of it, a semitone, was not heard as climbing).
	TICK_CLIMB = 0.12,
	-- A slam's pay cue pitched up PAY_RISE a tier (reward sounds rise). A crush has no cue of its own: the kills'
	-- overkill and mass-kill sounds voice it.
	PAY_RISE = 0.08,
	-- The count on it, COUNT_TEXT px, LABEL_AT studs off its hull's middle, in the gap between the hull and the plate
	-- (over the hull it hid behind the HUD's top panels in a playtest), with SHOOT! (SHOOT_TEXT px) pointing up to the
	-- button over it, in a LABEL box the letters' slams and hops draw out of.
	COUNT_TEXT = 58,
	SHOOT_TEXT = 34,
	LABEL_AT = -5.5 * SCALE,
	LABEL = Vector2.new(320, 150),
	-- The Gems' figure stands this far over the Gold's.
	GEMS_LIFT = 3.5,
	-- A shot into its button is drawn this far clear of its hull and plate (Blocks).
	SHOT_MARGIN = 0.6,
})

type TState = "Falling" | "Hovering" | "Leaving"
-- Its plate: down on the floor (after a crush), on a cycle (rising, charging, armed) or winding up to a slam.
type TPlate = "Down" | "Cycle" | "Winding"

-- The count and SHOOT! in the world's lettering (WorldWords): the count written, whether SHOOT! is shown, the beat's
-- phase last step, whether the count is shown and whether the billboard is on, as last written.
type TLabel = {
	Gui: BillboardGui,
	Count: WorldWords.TWords,
	Shoot: WorldWords.TWords,
	Written: number,
	IsShootShown: boolean,
	Beat: number,
	IsUp: boolean,
	IsEnabled: boolean,
}

type TShown = {
	At: Vector3,
	State: TState,
	Plate: TPlate,
	-- Game clock: its landing; its cycle's start, its arming and its own slam; a slam's wind-up and landing.
	LandsAt: number,
	CycleAt: number,
	ArmedAt: number,
	AutoAt: number,
	TriggerAt: number,
	ImpactAt: number,
	-- The plate's drop where a wind-up started from.
	CockFrom: number,
	Cock: number,
	Way: Vector3,
	-- Leaned along its fall (fallLean).
	Lean: CFrame,
	Warning: floorWarning.TFlat,
	WarningAge: number,
	-- On its own clock: its last crush (the warning's flash, the hull's recoil), the last steam, crackle and beep, its
	-- leaving.
	CrushedAt: number,
	TickAt: number,
	SteamAt: number,
	CrackleAt: number,
	BeatCount: number,
	LeftAt: number?,
	IsLifting: boolean,
	-- Its leaving once its climb is over.
	Exit: skyExit.TExit?,
	Carrier: meteorFx.TCarrier?,
	ShockAt: number,
	IsFallHeard: boolean,
	IsBrakeHeard: boolean,
	-- What it has done this cycle: gauge segments heard, armed beats heard, armed heard, the steam's hiss heard.
	Ticks: number,
	Beats: number,
	IsArmedHeard: boolean,
	IsRiseHeard: boolean,
	Flare: number,
	Hum: loopCue.TLoop,
	Drawn: crusherPieces.TCrusher,
	Flames: crusherFx.TFlames,
	Label: TLabel,
}

local crusherShow = {}

crusherShow.EOutcome = EOutcome

-- What the world round it does, filled by its owner: the camera's shake and lens punch, a word over a spot, this
-- player's Gold and Gems figures, a throw of Gold or Gems (`isGem`) out of a spot to a player, whether a player is
-- this one, and a player's body (its root) to pancake.
crusherShow.Context = {
	Shake = function(_magnitude: number, _roughness: number, _seconds: number) end,
	Punch = function(_degrees: number, _seconds: number) end,
	Word = function(_at: Vector3, _word: string) end,
	Gold = function(_at: Vector3, _amount: number) end,
	Gems = function(_at: Vector3, _amount: number) end,
	Throw = function(_from: Vector3, _amount: number, _isGem: boolean, _taker: Player) end,
	IsSelf = function(_player: Player): boolean
		return false
	end,
	Pancake = function(_player: Player, _seconds: number): BasePart?
		return nil
	end,
}
local Context = crusherShow.Context

-- What the HUD's panel draws of it while it runs: whether it is on and hovering, the monsters under its plate now and
-- in its last slam (-1 before the first), the slams landed of how many, its charge (0 to 1), whether it is armed and how much of its time armed
-- is left (1 to 0), the Gold and Gems it paid this player, and once it is over, how (EOutcome; -1 while it runs).
crusherShow.Bar = {
	IsUp = false,
	IsHovering = false,
	Count = 0,
	LastCount = -1,
	Slams = 0,
	SlamsTotal = Timing.SLAMS,
	Charge = 0,
	IsArmed = false,
	ArmedLeft = 1,
	OwnGold = 0,
	OwnGems = 0,
	Outcome = -1,
}

local bar = crusherShow.Bar

local shown: TShown? = nil
-- Its frame and its plate's bottom over its floor as Blocks last read them, on crusherClock `At`, for the shown `Of`.
local blocksReach = { At = -1, Of = nil :: TShown?, Frame = CFrame.identity, PlateBottom = 0 }
local folder: Folder? = nil
-- What it draws moves on this: real seconds at the match's scale, so a stopped match holds everything where it is.
local crusherClock = 0
local random = Random.new()

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "CrusherFx"
	made.Parent = Workspace
	folder = made
	return made
end

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(EVENTS, name, at)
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

local function smooth(u: number): number
	local t = math.clamp(u, 0, 1)
	return t * t * (3 - 2 * t)
end

-- ============================== The count over it

local function newLabel(drawn: crusherPieces.TCrusher): TLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "CrusherCount"
	gui.Adornee = drawn.Heart
	gui.Size = UDim2.fromOffset(Tune.LABEL.X, Tune.LABEL.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, Tune.LABEL_AT, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.ClipsDescendants = false
	gui.MaxDistance = 400

	local count = WorldWords.new({ Name = "Count", Size = Tune.COUNT_TEXT })
	count.Set("\u{00D7}0")
	count.Root.AnchorPoint = Vector2.new(0.5, 0.5)
	count.Root.Position = UDim2.fromScale(0.5, 0.64)
	count.Root.Parent = gui

	-- The lettering's arrow points right: turned up, at the button.
	local shoot = WorldWords.new({
		Name = "Shoot",
		Size = Tune.SHOOT_TEXT,
		Lead = "ArrowBold",
		LeadRotation = -90,
		Trail = "ArrowBold",
		TrailRotation = -90,
	})
	shoot.Accent(Palette.Red)
	shoot.Set("SHOOT!")
	shoot.Root.AnchorPoint = Vector2.new(0.5, 0.5)
	shoot.Root.Position = UDim2.fromScale(0.5, 0.16)
	shoot.Root.Parent = gui

	gui.Parent = drawn.Heart
	return {
		Gui = gui,
		Count = count,
		Shoot = shoot,
		Written = 0,
		IsShootShown = false,
		Beat = 0,
		IsUp = false,
		-- On until its first step: ror leaves out a gui that is off on its first frame (Assets/effects/crusher).
		IsEnabled = true,
	}
end

-- Its count's colour: white for a few, gold toward a full slam, hot red past it.
local function countColor(count: number): Color3
	local share = crusherTune.Share(count)
	if share >= 1 then return Palette.Red:Lerp(Color3.new(1, 1, 1), 0.15) end
	return Color3.new(1, 1, 1):Lerp(Palette.Gold, math.clamp(share * 1.6, 0, 1))
end

-- The count over it (its changed figures slamming in) and SHOOT! under it while armed, flushing on each `beat`; each
-- dropping out as it goes, the billboard on while anything of it is drawn.
local function stepLabel(current: TShown, count: number, isArmed: boolean, beat: number)
	local label = current.Label
	local isUp = current.State == "Hovering" and not current.LeftAt
	if count ~= label.Written then
		label.Written = count
		label.Count.Accent(countColor(count))
		label.Count.Set(`\u{00D7}{count}`)
	end
	if isUp ~= label.IsUp then
		label.IsUp = isUp
		if isUp then
			label.Count.Show()
		else
			label.Count.Hide()
		end
	end
	local isShootShown = isUp and isArmed and current.Plate == "Cycle"
	if isShootShown ~= label.IsShootShown then
		label.IsShootShown = isShootShown
		if isShootShown then
			label.Shoot.Show()
		else
			label.Shoot.Hide()
		end
	end
	-- Its phase starting over is the beat (its beep): SHOOT! flushes red on each, however fast they come.
	if isShootShown and beat < label.Beat then label.Shoot.Flush(Palette.Red) end
	label.Beat = beat
	local isEnabled = label.Count.IsDrawn() or label.Shoot.IsDrawn()
	if isEnabled ~= label.IsEnabled then
		label.IsEnabled = isEnabled
		label.Gui.Enabled = isEnabled
	end
end

-- ============================== Its life

local function forget()
	local current = shown
	if not current then return end
	shown = nil
	loopCue.Drop(current.Hum)
	floorWarning.FreeFlat(current.Warning)
	local carrier = current.Carrier
	if carrier then meteorFx.FreeCarrier(carrier) end
	crusherFx.FreeFlames(current.Flames)
	current.Label.Count.Destroy()
	current.Label.Shoot.Destroy()
	crusherPieces.Free(current.Drawn)
	bar.IsHovering = false
end

-- The way up its path from where it lands, out to the sky.
local function wayOf(): Vector3
	local yaw = random:NextNumber(-math.pi, math.pi)
	local elevation = math.rad(Tune.ELEVATION)
	local back = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	return (back * math.cos(elevation) + UP * math.sin(elevation)).Unit
end

local function newShown(at: Vector3, landsAt: number): TShown
	local drawn = crusherPieces.New()
	drawn.Model.Parent = folderOf()
	-- Out of sight until its fall is drawn, its plate down: it lands plate first.
	crusherPieces.Place(drawn, CFrame.new(at - UP * 500))
	crusherPieces.Plate(drawn, Size.PLATE_UP)
	local way = wayOf()
	return {
		At = at,
		State = "Falling",
		Plate = "Down",
		LandsAt = landsAt,
		CycleAt = math.huge,
		ArmedAt = math.huge,
		AutoAt = math.huge,
		TriggerAt = math.huge,
		ImpactAt = math.huge,
		CockFrom = 0,
		Cock = 0,
		Way = way,
		Lean = fallLean(way),
		Warning = floorWarning.NewFlat("CrusherWarning", ETelegraphs.Line, Size.PLATE_HALF * 2, folderOf()),
		WarningAge = 0,
		CrushedAt = -math.huge,
		TickAt = -math.huge,
		SteamAt = -math.huge,
		CrackleAt = -math.huge,
		BeatCount = 0,
		LeftAt = nil,
		IsLifting = false,
		Exit = nil,
		Carrier = nil,
		ShockAt = -math.huge,
		IsFallHeard = false,
		IsBrakeHeard = false,
		Ticks = 0,
		Beats = 0,
		IsArmedHeard = false,
		IsRiseHeard = false,
		Flare = 0,
		Hum = loopCue.New(),
		Drawn = drawn,
		Flames = crusherFx.NewFlames(drawn.Thrusters),
		Label = newLabel(drawn),
	}
end

local function startHum(current: TShown)
	loopCue.Start(current.Hum, EVENTS, "CrusherHum", current.At + UP * Size.HULL_BOTTOM)
end

-- ============================== Its warning

-- Its plate's square on the floor (the server's PLATE_PAD wider): filled `filled` across, pulsing at `hz`, `heat` of
-- the way to white-hot; flashing white-hot and fading for IMPACT_SECONDS after a crush.
local function drawWarning(current: TShown, filled: number, hz: number, heat: number, dt: number)
	local half = Size.PLATE_HALF + Size.PLATE_PAD
	local frame = CFrame.new(current.At - Vector3.zAxis * half)
	local flat = current.Warning
	local since = crusherClock - current.CrushedAt
	if since < floorWarning.Look.IMPACT_SECONDS then
		local swell, tint, clear = floorWarning.Impact(WARNING, since / floorWarning.Look.IMPACT_SECONDS)
		floorWarning.DrawFlat(flat, frame, half * 2, half * 2, swell, tint, clear, 0, tint, 1)
		return
	end
	current.WarningAge += dt
	floorWarning.DrawFlat(
		flat,
		frame,
		half * 2,
		half * 2,
		floorWarning.PopScale(current.WarningAge),
		floorWarning.Pulse(flat, WARNING, dt, hz, heat),
		floorWarning.PopClear(current.WarningAge),
		filled,
		floorWarning.FillTint(WARNING, heat),
		0
	)
end

local function hideWarning(current: TShown)
	floorWarning.ShowPiece(current.Warning.Body, false, folderOf())
	floorWarning.ShowPiece(current.Warning.Sweep, false, folderOf())
end

-- ============================== A crush

-- Its plate hits the floor (its landing with `isLanding`): the slam's beats, the warning's flash, the hull yanked,
-- the view shaken.
local function crushDrawn(current: TShown, isLanding: boolean)
	current.Plate = "Down"
	current.CrushedAt = crusherClock
	current.TriggerAt = math.huge
	current.ImpactAt = math.huge
	current.Cock = 0
	current.Flare = math.max(current.Flare, Tune.SLAM_FLARE)
	current.WarningAge = 0
	crusherPieces.Plate(current.Drawn, Size.PLATE_UP)
	crusherFx.Slam(current.At, Size.PLATE_HALF, bar.Count)
	-- The ram's stroke spent: steam blown out of the barrel's mouth under the hull.
	crusherFx.Vent(crusherPieces.BarrelMouth(current.Drawn))
	if isLanding then
		meteorFx.Land(current.At, Tune.LAND_RADIUS, false, Tune.CRATER_HOLD)
		upgradePodFx.Land(current.At)
		play("CrusherLand", current.At)
		feel(current.At, Tune.LAND_SHAKE, 0.7, Tune.LAND_PUNCH, 0.45)
		return
	end
	play("CrusherSlam", current.At)
	feel(current.At, Tune.SLAM_SHAKE, 0.55, Tune.SLAM_PUNCH, 0.4)
end

-- ============================== Its fall

local function land(current: TShown)
	current.State = "Hovering"
	local carrier = current.Carrier
	if carrier then meteorFx.Light(carrier, false, current.At + UP * 2) end
	bar.IsHovering = true
	startHum(current)
	crushDrawn(current, true)
end

-- Its fall over its last moment: down its path plate first, blazing, punching shock rings, braking at the end.
local function stepFall(current: TShown, now: number, dt: number)
	local left = current.LandsAt - now
	drawWarning(
		current,
		1 - math.clamp(left / Timing.FALL, 0, 1),
		floorWarning.PulseHz(1 - left / Timing.FALL),
		floorWarning.Heat(left),
		dt
	)
	if left <= 0 then
		land(current)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local share = left / Tune.FALL_SHOWN
	local way = current.Way
	local at = current.At + way * Tune.FALL_LENGTH * share
	-- Leaned along its path (its flames and rings go with it), righted level by its brake to hover.
	local righted = math.clamp(left / Tune.BRAKE, 0, 1)
	local tilt = CFrame.identity:Lerp(current.Lean, righted * righted * (3 - 2 * righted))
	local wobble = CFrame.Angles(0.05 * math.sin(crusherClock * 9), 0, 0)
	crusherPieces.Place(current.Drawn, CFrame.new(at) * tilt * wobble)
	local tip = at + tilt.UpVector * (Size.HULL_TOP + 1)
	local carrier = current.Carrier
	if not carrier then
		carrier = meteorFx.NewCarrier(nil)
		current.Carrier = carrier
		meteorFx.Light(carrier, true, tip)
	end
	carrier.Part.CFrame = CFrame.new(tip)
	if not current.IsFallHeard then
		current.IsFallHeard = true
		play("CrusherFall", current.At + way * Tune.FALL_LENGTH * 0.3)
	end
	if crusherClock - current.ShockAt >= Tune.SHOCK_EVERY then
		current.ShockAt = crusherClock
		upgradePodFx.Shock(tip + way * 2, way)
	end

	local isBraking = left < Tune.BRAKE
	if isBraking and not current.IsBrakeHeard then
		current.IsBrakeHeard = true
		play("CrusherBrake", at)
	end
	local power = if isBraking then Tune.BRAKE_FLARE else 0.3
	crusherFx.Flames(current.Flames, power)
	crusherPieces.Thrust(current.Drawn, if isBraking then 1.8 else 0.4)
	-- Its sole burning as it comes down plate first, hottest at the floor.
	crusherPieces.Underglow(current.Drawn, Tune.HEAT_FALL + Tune.HEAT_FALL_RISE * (1 - share))
end

-- ============================== Hovering

-- Its plate's drop now (0 raised, `floorDrop` on the floor under the hull as it bobs, negative cocked over raised) and
-- how far it is charged (0 to 1), whether it is armed, and how near its own slam is (0 to 1).
local function plateNow(current: TShown, now: number, dt: number, floorDrop: number): (number, number, boolean, number)
	if current.Plate == "Down" then return floorDrop, 0, false, 0 end
	if current.Plate == "Winding" then
		local length = math.max(current.ImpactAt - current.TriggerAt, 1e-3)
		local u = math.clamp((now - current.TriggerAt) / length, 0, 1)
		local up = Tune.WINDUP_UP
		if u < up then
			local v = 1 - (1 - u / up) ^ 3
			return current.CockFrom - Tune.WINDUP_LIFT * v, 1, true, 0
		end
		-- Dropping, faster and faster, onto the floor at its landing.
		local v = (u - up) / (1 - up)
		local from = current.CockFrom - Tune.WINDUP_LIFT
		return from + (floorDrop - from) * v * v, 1, true, 0
	end

	local since = now - current.CycleAt
	if since < Timing.RISE then
		-- Slow off the floor, fast, past raised and bouncing to rest.
		local u = math.max(since / Timing.RISE, 0)
		local eased = smooth(u)
		local bounce = Tune.OVERSHOOT * math.sin(math.pi * u) * u * u
		return floorDrop * (1 - eased) - bounce, 0, false, 0
	end
	-- Pulled in to lift off: nothing more to charge.
	if current.LeftAt then return 0, 0, false, 0 end
	local charge = math.clamp((since - Timing.RISE) / Timing.CHARGE, 0, 1)
	local isArmed = now >= current.ArmedAt
	local want = if isArmed then Tune.COCK else 0
	current.Cock += (want - current.Cock) * (1 - math.exp(-Tune.COCK_RATE * dt))
	local urgency = if isArmed then math.clamp(1 - (current.AutoAt - now) / Timing.ARMED, 0, 1) else 0
	return -current.Cock, charge, isArmed, urgency
end

-- Its sole's heat left from its last crush, cooling.
local function cooling(current: TShown): number
	return Tune.HEAT_CRUSH * math.exp(-Tune.HEAT_COOL * (crusherClock - current.CrushedAt))
end

-- Its gauges, button, lamps and underside for `charge`, armed or not, at `beat` (0 to 1 the beat's phase).
local function stepLights(current: TShown, now: number, charge: number, isArmed: boolean, beat: number)
	local drawn = current.Drawn
	if current.Plate == "Winding" then
		-- Struck: the button white-hot and fading, the gauges spent, the sole heating white as it drops.
		local length = math.max(current.ImpactAt - current.TriggerAt, 1e-3)
		local u = math.clamp((now - current.TriggerAt) / length, 0, 1)
		crusherPieces.Gauge(drawn, 0, Palette.Charge)
		crusherPieces.Button(drawn, 0.15 + 1.85 * math.exp(-Tune.PRESS_FADE * (now - current.TriggerAt)), 1)
		crusherPieces.Lamps(drawn, 1, 1)
		crusherPieces.Underglow(drawn, 1 + (Tune.HEAT_WIND - 1) * u)
		return
	end
	if current.Plate == "Down" then
		-- On the floor: the sole cooling from the crush.
		crusherPieces.Gauge(drawn, 0, Palette.Charge)
		crusherPieces.Button(drawn, 0.15, 0)
		crusherPieces.Lamps(drawn, 0.2, 0.2)
		crusherPieces.Underglow(drawn, cooling(current))
		return
	end
	if isArmed then
		local isOn = beat < 0.5
		crusherPieces.Gauge(drawn, crusherPieces.SEGMENTS, if isOn then Color3.new(1, 1, 1) else Palette.Red)
		crusherPieces.Button(drawn, if isOn then 2 else 1, 0)
		crusherPieces.Lamps(drawn, if isOn then 1 else 0, if isOn then 0 else 1)
		crusherPieces.Underglow(drawn, if isOn then 1 else 0.75)
		return
	end
	local flash = math.max(1 - (crusherClock - current.TickAt) / Tune.CELL_FLASH, 0)
	crusherPieces.Gauge(drawn, charge * crusherPieces.SEGMENTS, Palette.Charge, flash * flash)
	crusherPieces.Button(drawn, 0.1 + 0.25 * charge, 0)
	local idle = 0.35 + 0.25 * math.sin(crusherClock * 3)
	crusherPieces.Lamps(drawn, idle, idle)
	-- The sole still cooling from the last crush, and heating again with the charge.
	crusherPieces.Underglow(drawn, math.max(charge * 0.6, cooling(current)))
end

-- Its beat while armed (faster as its own slam nears: a beep on each, sparks crackling round the rim, `drop` its
-- plate's), or a tick as each gauge segment lights while it charges. Returns the beat's phase (0 to 1; 0 unarmed).
local function stepBeats(
	current: TShown,
	charge: number,
	isArmed: boolean,
	urgency: number,
	drop: number,
	dt: number
): number
	local drawn = current.Drawn
	-- The last cell lights on the frame it arms: ticked here, before the armed beat takes over.
	local lit = math.floor(charge * crusherPieces.SEGMENTS)
	if lit > current.Ticks then
		current.Ticks = lit
		current.TickAt = crusherClock
		SoundsCore.PlayWorldClimb(EVENTS, "CrusherTick", crusherPieces.ButtonTop(drawn), 1 + Tune.TICK_CLIMB * lit)
	end
	if not isArmed then return 0 end

	local hz = Tune.BEAT_SLOW + (Tune.BEAT_FAST - Tune.BEAT_SLOW) * urgency * urgency
	current.BeatCount += hz * dt
	local whole = math.floor(current.BeatCount)
	if whole > current.Beats then
		current.Beats = whole
		SoundsCore.PlayWorldClimb(EVENTS, "CrusherBeep", crusherPieces.ButtonTop(drawn), 1 + 0.25 * urgency)
	end
	if not current.IsArmedHeard then
		current.IsArmedHeard = true
		local top = crusherPieces.ButtonTop(drawn)
		play("CrusherArmed", top)
		crusherFx.Button(top)
	end
	if crusherClock - current.CrackleAt >= 1 / (Tune.CRACKLE_RATE * (0.25 + 0.75 * urgency)) then
		current.CrackleAt = crusherClock
		crusherFx.Crackle(current.At, Size.PLATE_HALF, Size.PLATE_UP - drop + Size.PLATE_THICK / 2)
	end

	return current.BeatCount % 1
end

-- Its plate rising: its hiss, and steam out of its piston.
local function stepRise(current: TShown)
	local drawn = current.Drawn
	if not current.IsRiseHeard then
		current.IsRiseHeard = true
		play("CrusherRise", crusherPieces.PistonFoot(drawn))
	end
	if crusherClock - current.SteamAt >= Tune.STEAM_EVERY then
		current.SteamAt = crusherClock
		crusherFx.Steam(crusherPieces.PistonFoot(drawn))
	end
end

-- Its climb is over and it stands where that took it: pushed on from there as it shrinks into the sky (skyExit, by its
-- heart: the model's pivot, its frame being the floor under it). False once it is out of sight.
local function leave(current: TShown): boolean
	local heart = current.Drawn.Heart
	local exit = current.Exit
	if not exit then
		exit = skyExit.New(current.Drawn.Model, crusherClock)
		current.Exit = exit
	end
	local frame = skyExit.Step(exit, heart.CFrame, crusherClock)
	if not frame then return false end
	heart.CFrame = frame
	return true
end

-- One frame of it hovering at `now` (the game clock).
local function stepHovering(current: TShown, now: number, dt: number)
	local drawn = current.Drawn
	-- Its hull: bobbing, swaying, yanked down by a crush; the plate on the floor stays on it as the hull moves.
	local since = crusherClock - current.CrushedAt
	local recoil = if since < 1.2
		then -Tune.RECOIL * math.exp(-Tune.RECOIL_RATE * since) * math.cos(Tune.RECOIL_FREQUENCY * since)
		else 0
	local bob = Tune.BOB * math.sin(crusherClock * Tune.BOB_RATE)
	local drop, charge, isArmed, urgency = plateNow(current, now, dt, Size.PLATE_UP + bob + recoil)

	local isCycle = current.Plate == "Cycle"
	local beat = if isCycle then stepBeats(current, charge, isArmed, urgency, drop, dt) else 0
	if isCycle and now - current.CycleAt < Timing.RISE then stepRise(current) end

	-- Its plate: shuddering as it charges, harder armed.
	local shudder = Tune.SHUDDER * (charge + (if isArmed then 1 else 0))
	local t = crusherClock * Tune.SHUDDER_RATE
	local tilt = if shudder > 0
		then CFrame.Angles(math.noise(t, 3.1) * shudder, 0, math.noise(t, 9.7) * shudder)
		else nil
	crusherPieces.Plate(drawn, drop, tilt)
	stepLights(current, now, charge, isArmed, beat)

	-- Lifting off once it leaves.
	local sway =
		CFrame.Angles(Tune.SWAY * math.sin(crusherClock * 1.1), 0, Tune.SWAY * math.sin(crusherClock * 0.8 + 1.3))
	local lift = 0
	-- Its hum dies away as it climbs (the sound stays where it hovered, and stopping at full would snap).
	local humFade = 1
	local leftAt = current.LeftAt
	local up = if leftAt then crusherClock - leftAt - Tune.PULL_IN else 0
	if up > 0 then
		if not current.IsLifting then
			current.IsLifting = true
			play("CrusherLift", current.At)
			crusherFx.Roar(current.At)
			upgradePodFx.Lift(current.At)
		end
		lift = 0.5 * Tune.LIFT_ACCEL * up * up + 2 * up
		humFade = math.max(1 - up / Tune.LIFT_SECONDS, 0) ^ 2
		current.Flare = Tune.LIFT_FLARE
	end
	crusherPieces.Place(drawn, CFrame.new(current.At + UP * (bob + recoil + lift)) * sway)
	if up >= Tune.LIFT_SECONDS and not leave(current) then
		forget()
		return
	end

	-- Its flames, hum and glow: hovering, flaring on a crush, roaring as it lifts, its flames out as it shrinks away.
	current.Flare += (0 - current.Flare) * (1 - math.exp(-Tune.FLARE_RATE * dt))
	local power = Tune.HOVER + current.Flare
	crusherFx.Flames(current.Flames, if current.Exit then 0 else power)
	crusherPieces.Thrust(drawn, 0.8 + 0.4 * current.Flare)
	local hum = math.min(Tune.HUM_QUIET + 0.25 * current.Flare, 1.5) * humFade
	loopCue.Step(current.Hum, hum, 0.85 + 0.3 * hum)

	-- Its square on the floor: swept full as it charges, beating with its beat once armed, white-hot as it drops.
	if not leftAt then
		local heat = if current.Plate == "Winding" then floorWarning.Heat(current.ImpactAt - now) else 0
		local hz = if isArmed then Tune.BEAT_SLOW + (Tune.BEAT_FAST - Tune.BEAT_SLOW) * urgency else 1.2
		local filled = if current.Plate == "Down" then 0 elseif isArmed then 1 else charge
		drawWarning(current, filled, hz, heat, dt)
	end

	stepLabel(current, bar.Count, isArmed, beat)
	bar.Charge = charge
	bar.IsArmed = isArmed and isCycle
	bar.ArmedLeft = if bar.IsArmed then 1 - urgency else 1
end

-- ============================== The frame

-- Once a frame, with the real seconds since the last.
function crusherShow.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	crusherClock += dt
	crusherFx.Step(TimeCore.TimeScale)
	local current = shown
	if not current then return end
	upgradePodFx.Step(TimeCore.TimeScale)
	meteorFx.Step(TimeCore.TimeScale)

	local now = TimeCore.GameClock
	if current.State == "Falling" then
		stepFall(current, now, dt)
		return
	end
	-- A slam's plate lands on its own clock: drawn now, its count and pay when the server's word comes.
	if current.Plate == "Winding" and now >= current.ImpactAt then crushDrawn(current, false) end
	stepHovering(current, now, dt)
end

-- ============================== The server's word

local function begin(at: Vector3, landsAt: number): TShown
	forget()
	local current = newShown(at, landsAt)
	shown = current
	bar.IsUp = true
	bar.IsHovering = false
	bar.Count = 0
	bar.LastCount = -1
	bar.Slams = 0
	bar.Charge = 0
	bar.IsArmed = false
	bar.ArmedLeft = 1
	bar.OwnGold = 0
	bar.OwnGems = 0
	bar.Outcome = -1
	return current
end

-- It is let go, to land at `at` in `seconds` (game seconds).
function crusherShow.Falling(at: Vector3, seconds: number)
	begin(at, TimeCore.GameClock + seconds)
	if seconds > 1 then SoundsCore.PlayFlatNamed(EVENTS, "CrusherStart") end
end

-- Its plate lets go of the floor (Events.CrusherCycle's word): rising, then charging, armed in `armedIn` game seconds
-- and slamming on its own in `autoIn`. Returns whether it was new to this client (a player who came in on it).
function crusherShow.Cycle(
	at: Vector3,
	slams: number,
	total: number,
	armedIn: number,
	autoIn: number,
	isShown: boolean
): boolean
	local now = TimeCore.GameClock
	local current = shown
	local isNew = not current or isShown
	if isNew then current = begin(at, now) end
	local made = current :: TShown
	if made.State == "Falling" then
		if isShown then
			-- A player who came in on it hovering: drawn there at once, with no fall or landing of its own.
			made.State = "Hovering"
			bar.IsHovering = true
			startHum(made)
		else
			land(made)
		end
	end
	made.Plate = "Cycle"
	made.CycleAt = now + armedIn - Timing.CHARGE - Timing.RISE
	made.ArmedAt = now + armedIn
	made.AutoAt = now + autoIn
	made.Ticks = 0
	made.Beats = 0
	made.BeatCount = 0
	made.IsArmedHeard = false
	made.IsRiseHeard = false
	made.WarningAge = 0
	bar.Slams = slams
	bar.SlamsTotal = math.max(total, 1)
	return isNew
end

-- The bodies under its plate (Events.CrusherCount's word).
function crusherShow.Count(count: number)
	bar.Count = count
end

-- It slams (Events.CrusherTrigger's word): struck by `shooter` (nil on its own), landing in `seconds`.
function crusherShow.Trigger(shooter: Player?, seconds: number)
	local current = shown
	if not current or current.State ~= "Hovering" then return end
	local now = TimeCore.GameClock
	local drop = crusherPieces.DropOf(current.Drawn)
	current.Plate = "Winding"
	current.TriggerAt = now
	current.ImpactAt = now + seconds
	current.CockFrom = drop
	local top = crusherPieces.ButtonTop(current.Drawn)
	crusherFx.Button(top)
	play(if shooter then "CrusherButtonPress" else "CrusherAuto", top)
	play("CrusherCock", crusherPieces.PistonFoot(current.Drawn))
	if shooter and Context.IsSelf(shooter) then Context.Word(top + UP * 2, "SLAM!") end
end

-- Splits `amount` into four throws out of its four sides to `taker`.
local function throwSides(current: TShown, amount: number, isGem: boolean, taker: Player)
	if amount <= 0 then return end
	local half = Size.PLATE_HALF + 0.5
	local each = amount // 4
	local rest = amount - each * 4
	for index, out in SIDES do
		local part = each + (if index <= rest then 1 else 0)
		if part > 0 then Context.Throw(current.At + out * half + UP * 1.5, part, isGem, taker) end
	end
end

-- Its plate hit the floor (Events.CrusherImpact's word): `count` crushed, `pancaked` under it, each taker paid.
function crusherShow.Impact(
	slam: number,
	count: number,
	pancaked: { Player },
	takers: { Player },
	golds: { number },
	gems: { number }
)
	local current = shown
	if not current then return end
	-- The server's word came before this client drew it down: drawn now.
	if current.Plate ~= "Down" then
		bar.Count = count
		crushDrawn(current, false)
	end

	for _, player in pancaked do
		local root = Context.Pancake(player, Tune.PANCAKE_SECONDS)
		if root then crusherFx.Pancake(root.Position - UP * 2.5) end
		if Context.IsSelf(player) then
			Context.Shake(Tune.PANCAKE_SHAKE, 0.6, 0.5)
			Context.Word((if root then root.Position else current.At) + UP * 2, "SQUASH!")
		end
	end
	if slam <= 0 then return end

	bar.LastCount = count
	bar.Slams = slam
	local top = current.At + UP * (Size.PLATE_THICK + 3)
	Context.Word(top, if count > 0 then `{crusherTune.Word(count)} \u{00D7}{count}` else "MISS!")
	if count <= 0 then
		play("CrusherMiss", current.At)
		return
	end
	local share = crusherTune.Share(count)
	crusherFx.Squeeze(current.At, Size.PLATE_HALF, share)
	if share >= 1 then feel(current.At, Tune.MEGA_SHAKE, 0.4) end

	-- Its pay out of all four sides to every player (each a picture of a teammate's), and this player's figures.
	local figures = crusherPieces.ButtonTop(current.Drawn)
	for i, taker in takers do
		local gold, gem = golds[i] or 0, gems[i] or 0
		throwSides(current, gold, false, taker)
		throwSides(current, gem, true, taker)
		if not Context.IsSelf(taker) then continue end
		bar.OwnGold += gold
		bar.OwnGems += gem
		if gold > 0 then Context.Gold(figures, gold) end
		if gem > 0 then Context.Gems(figures + UP * Tune.GEMS_LIFT, gem) end
	end
	if #takers == 0 then return end
	SoundsCore.PlayWorldClimb(EVENTS, "CrusherPay", current.At, 1 + Tune.PAY_RISE * crusherTune.Tier(count))
end

-- It is over (Events.CrusherEnded's word: how, and what it paid this player).
function crusherShow.Ended(outcome: number, gold: number, gems: number)
	bar.Outcome = outcome
	bar.OwnGold = gold
	bar.OwnGems = gems
	bar.IsArmed = false
	local current = shown
	if outcome == EOutcome.Gone or not current then
		forget()
		return
	end
	if current.State == "Falling" then
		-- Recalled before it landed: it burns up in the sky.
		local carrier = current.Carrier
		if carrier then meteorFx.BurnUp(carrier.Part.Position) end
		forget()
		return
	end
	if current.LeftAt then return end
	current.LeftAt = crusherClock
	-- Its plate pulled in (from the floor, or from wherever a slam left it) while it spins up to lift off.
	current.Plate = "Cycle"
	current.CycleAt = TimeCore.GameClock - Timing.RISE * 0.3
	current.ArmedAt = math.huge
	current.AutoAt = math.huge
	current.IsRiseHeard = false
	hideWarning(current)
	play("CrusherRetract", crusherPieces.PistonFoot(current.Drawn))
	crusherFx.Vent(crusherPieces.BarrelMouth(current.Drawn))
end

-- ============================== Shots at its button

-- Whether `point` is inside its hull or its plate as drawn now, a shot's width wider: what a shot into its button is
-- drawn round (WeaponController.Magnets), tested at many points a shot. Its parts cannot be raycast (CanQuery off), so
-- this is its sizes'. Its frame and plate are read once a frame (a property read is an engine call).
function crusherShow.Blocks(point: Vector3): boolean
	local current = shown
	if not current then return false end
	local reach = blocksReach
	if reach.At ~= crusherClock or reach.Of ~= current then
		reach.At, reach.Of = crusherClock, current
		reach.Frame = crusherPieces.Frame(current.Drawn)
		reach.PlateBottom = Size.PLATE_UP - crusherPieces.DropOf(current.Drawn)
	end

	local inFrame = reach.Frame:PointToObjectSpace(point)
	local x, y, z = math.abs(inFrame.X), inFrame.Y, math.abs(inFrame.Z)
	local margin = Tune.SHOT_MARGIN
	local hull = Size.HULL_HALF + margin
	if x <= hull and z <= hull and y >= Size.HULL_BOTTOM - margin and y <= Size.HULL_TOP + margin then return true end
	local plate = Size.PLATE_HALF + margin
	local bottom = reach.PlateBottom
	return x <= plate and z <= plate and y >= bottom - margin and y <= bottom + Size.PLATE_THICK + margin
end

return crusherShow
