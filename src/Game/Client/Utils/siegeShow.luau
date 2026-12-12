-- The Crystal Siege (EventsService/Kinds/Siege) as this client draws it, from the server's word
-- (EventsController.Siege) or a film's (`Assets/effects/siege`): the crystal, its turrets and dome from their fall to
-- the break-open, the shots, souls, bites and prizes (VFX.md, "the Crystal Siege"). What the HUD's panel draws of it is
-- Bar.
--
-- What the world round it does (the camera, words and figures, coins, a gun's shot, this player's body and mount) comes
-- through Context, which the controller fills and a film fakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fallLean = require(script.Parent.fallLean)
local chestFx = require(script.Parent.chestFx)
local huntPieces = require(script.Parent.huntPieces)
local meteorFx = require(script.Parent.meteorFx)
local siegeFx = require(script.Parent.siegeFx)
local siegePieces = require(script.Parent.siegePieces)
local domeFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.domeFx)
local upgradePodFx = require(script.Parent.upgradePodFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local SiegeCore = require(ReplicatedStorage.Shared.Core.SiegeCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)

local UP = Vector3.yAxis
local HIDDEN = CFrame.new(0, -10000, 0)
local COLOR = SiegeCore.COLOR
local Layout = SiegeCore.Tune
local Palette = siegePieces.Palette
local EVENTS = "Events"
local GUNS = "Guns"

-- How it ended (Events.SiegeEnded), as EventsService/Kinds/Siege numbers it.
local EOutcome = table.freeze({
	Done = 0,
	Broken = 1,
	Recalled = 2,
	Gone = 3,
})

-- Its cues under ReplicatedStorage.Sounds.Events, one a moment (Assets/sounds/Review/Siege); the turret's gun's are
-- SiegeCore.GUN's. A name the bank has no folder for plays nothing (the hurt pulse, until its pick ships).
local Cue = table.freeze({
	Start = "SiegeStart",
	Fall = "SiegeFall",
	Land = "SiegeLand",
	Wave = "SiegeWave",
	Deploy = "SiegeDeploy",
	Unlatch = "SiegeUnlatch",
	Power = "SiegePower",
	Hum = "SiegeHum",
	Mount = "SiegeMount",
	Soul = "SiegeSoul",
	Level = "SiegeLevel",
	Bite = "SiegeBite",
	Hurt = "SiegeHurt",
	Charge = "SiegeCharge",
	Burst = "SiegeBurst",
	Broken = "SiegeBroken",
	Prize = "SiegePrize",
	Sink = "SiegeSink",
})

local Tune = table.freeze({
	-- Its fall: seen for its last FALL_SHOWN seconds down FALL_LENGTH studs of sky at ELEVATION degrees, turning SPIN
	-- of a turn; a shock ring every SHOCK_EVERY seconds. Its zone ZONE_RADIUS out (the crystal and its turrets).
	FALL_SHOWN = 2.3,
	-- Its zone's warning fills over the last WARN_SECONDS (the server lets it go this long before it lands).
	WARN_SECONDS = 2.8,
	FALL_LENGTH = 340,
	ELEVATION = 60,
	SPIN = 0.75,
	SHOCK_EVERY = 0.14,
	ZONE_RADIUS = 27,
	-- Clamped to it as it falls, each turret this far out and this high: its pad clear of the plinth (7.35 out), its
	-- handlebar too (2.76 behind its pivot).
	CLAMP_OUT = 10.2,
	CLAMP_UP = 0.8,
	-- Its landing: the meteor's blast at LAND_RADIUS, its crater standing CRATER_HOLD; it drives SINK studs in and
	-- springs back.
	LAND_RADIUS = 18,
	CRATER_HOLD = 60,
	SINK = 1.2,
	SETTLE_RATE = 6,
	SETTLE_FREQUENCY = 11,
	-- This player, in its foot as it lands, is put out this far from its middle (its plinth is solid).
	CLEAR_OUT = 9.5,
	-- Its shockwave out over the map, and a tight one first.
	WAVE_RADIUS = 170,
	WAVE_SECONDS = 1.6,
	WAVE_THICK = 3.6,
	NEAR_RADIUS = 34,
	NEAR_SECONDS = 0.45,
	NEAR_THICK = 2,
	-- The turrets hop out to their places one after another from DEPLOY_FROM, DEPLOY_EVERY apart, each over
	-- DEPLOY_SECONDS up a hop DEPLOY_HOP tall, then unfold their guns over UNFOLD, past level by UNFOLD_BACK and back
	-- (folded as far down as the gun goes: siegePieces.PITCH_DOWN).
	DEPLOY_FROM = 0.25,
	DEPLOY_EVERY = 0.14,
	DEPLOY_SECONDS = 0.38,
	DEPLOY_HOP = 6,
	UNFOLD = 0.35,
	UNFOLD_BACK = 1.9,
	FOLDED = siegePieces.PITCH_DOWN,
	-- Its claws let go of the gem from CLAWS_FROM after it lands, swinging open over CLAWS_SECONDS past where they stop
	-- (CLAWS_BACK) and back; then they breathe CLAWS_BREATHE rad with the gem's bob, flex CLAWS_FLEX open as each soul
	-- goes in (relaxing at CLAWS_RELAX) and one jolts CLAWS_JOLT in at a bite.
	CLAWS_FROM = 0.38,
	CLAWS_SECONDS = 0.32,
	CLAWS_BACK = 2.4,
	CLAWS_BREATHE = math.rad(1.2),
	CLAWS_FLEX = math.rad(2.5),
	CLAWS_RELAX = 7,
	CLAWS_JOLT = math.rad(-4),
	CLAWS_JOLT_RATE = 10,
	-- Shuddering as it pays, they open CLAWS_SHUDDER of the way to wide and tremble CLAWS_TREMOR at 11 Hz.
	CLAWS_SHUDDER = 0.55,
	CLAWS_TREMOR = math.rad(1),
	CLAWS_TREMOR_RATE = 2 * math.pi * 11,
	-- The gem lifts out of its claws from HOVER_FROM to hover over HOVER_SECONDS, bobbing BOB at BOB_RATE, turning SPIN_RATE rad a second
	-- (faster the fuller it is); its shards orbit at SHARD_RATE, SHARD_OUT out of its line (wobbling SHARD_WOBBLE in
	-- and out: never nearer than siegePieces.SHARD_CLEAR, or one is in an open claw), up and down SHARD_HIGH, leaning
	-- SHARD_LEAN out and turning on themselves at SHARD_SELF.
	HOVER_FROM = 0.5,
	HOVER_SECONDS = 0.6,
	BOB = 0.4,
	BOB_RATE = 1.7,
	SPIN_RATE = 0.45,
	SPIN_FULL = 1.6,
	SHARD_RATE = 1.3,
	SHARD_OUT = 7.25,
	SHARD_WOBBLE = 0.3,
	SHARD_HIGH = 2.2,
	SHARD_LEAN = 0.3,
	SHARD_SELF = 1.6,
	-- Its collar ratchets COLLAR_STEP round for each soul, eased at COLLAR_RATE.
	COLLAR_STEP = math.rad(7.5),
	COLLAR_RATE = 10,
	-- Its power on (its hum, the lights) POWER_AT after it lands: up the conduits to a surge of POWER_SURGE over
	-- POWER_RAMP, settling to 1 over POWER_SETTLE, POWER_FULL with every level lit; the tint in over TINT_IN.
	POWER_AT = 0.9,
	POWER_RAMP = 0.3,
	POWER_SURGE = 1.9,
	POWER_SETTLE = 0.5,
	POWER_FULL = 1.25,
	-- Its power ringing out over the floor to POWER_RING, white out of its well WELL_UP over its foot.
	POWER_RING = 20,
	WELL_UP = 4.3,
	TINT_IN = 1,
	TINT_OUT = 1.4,
	-- Its fill eases toward full at FILL_SOULS souls a turret; the claws' arrows light a level at a time, every level
	-- lit at LEVELS_AT of full, the newest flashing over LEVEL_FLASH. A soul going in flashes the gem SOUL_PULSE.
	FILL_SOULS = 30,
	LEVELS_AT = 0.8,
	LEVEL_FLASH = 0.5,
	SOUL_PULSE = 0.18,
	-- The gem's glow (siege_views.py's states): as it falls, landed and empty, full; a soul's pulse and a bite's flash
	-- over it; hurt, it pulses HURT_PULSE at HURT_RATE (a cue on each pulse's crest); at the prize it climbs to PRIZE_GLOW
	-- as it shudders.
	GEM_FALLING = 0.25,
	GEM_EMPTY = 0.35,
	GEM_FULL = 1.3,
	GEM_SOUL = 0.9,
	GEM_BITE = 2.2,
	HURT_PULSE = 0.8,
	HURT_RATE = 9,
	PRIZE_GLOW = 3.2,
	-- A turret: a barrel kicked back its whole slide a shot, springing back at RECOIL_RATE, and the gun climbing CLIMB
	-- rad; its drums turning DRUM_STEP a shot, eased at DRUM_RATE; its brakes heating HEAT_SHOT a shot and cooling
	-- COOL_RATE a second (a burst of about two seconds glows); its stripes FIRING_POWER while it fires; its aim eased at
	-- AIM_RATE (another's, an empty one's), OWN_AIM_RATE this player's (the crosshair's point jumps as it passes on and
	-- off a body nearer than the floor behind it, and drawn as it came the gun and its gunner snapped round: the user,
	-- 2026-12-12), turned round its pivot, never cut across it; its pitch held to PITCH.
	RECOIL_RATE = 24,
	CLIMB = math.rad(1.1),
	DRUM_STEP = math.rad(24),
	DRUM_RATE = 18,
	HEAT_SHOT = 0.075,
	COOL_RATE = 0.45,
	FIRING_POWER = 1.25,
	AIM_RATE = 14,
	OWN_AIM_RATE = 22,
	DROOP_RATE = 3,
	PITCH = NumberRange.new(siegePieces.PITCH_DOWN, siegePieces.PITCH_UP),
	-- An empty one with nothing to shoot scans its slice, SCAN of its half arc, at SCAN_RATE.
	SCAN = 0.6,
	SCAN_RATE = 0.7,
	-- A burst's end rings out (its ReleaseSound) once no shot came for RELEASE_AFTER, after at least RELEASE_SHOTS.
	RELEASE_AFTER = 0.18,
	RELEASE_SHOTS = 3,
	-- Bites: a flash over BITE_FLASH, chips at most every BITE_FX_SECONDS, a clank every BITE_SOUND_SECONDS; red from
	-- HURT_FROM of its health.
	BITE_FLASH = 0.12,
	BITE_FX_SECONDS = 0.09,
	BITE_SOUND_SECONDS = 0.18,
	HURT_FROM = 0.4,
	-- Over: it shudders (SiegeCore's SHUDDER), lifting SHUDDER_UP, before it bursts; its prizes stand up as SiegeCore
	-- times them; everything of it sinks away from SINK_FROM after the last over SINK_SECONDS, SINK_DEPTH down (a chest
	-- sinks on its own, huntPieces).
	SHUDDER_UP = 3,
	SHUDDER_SHAKE = 0.4,
	BURST_WAVE = 80,
	BURST_SECONDS = 0.8,
	BURST_OUT = 40,
	BURST_UP = 44,
	-- More shards thrown than it had; its claws swinging out to wide on their stops (ringing at BURST_CLAW_RING,
	-- settling at BURST_CLAW_RATE), its power flaring and going out at BURST_POWER_FADE.
	BURST_SHARDS = 8,
	BURST_CLAW_RING = 26,
	BURST_CLAW_RATE = 7,
	BURST_POWER_FADE = 2.2,
	SINK_FROM = 1.8,
	SINK_SECONDS = 0.9,
	SINK_DEPTH = 12,
	-- The view's answer, within SHAKE_REACH studs, full within SHAKE_NEAR; a lens punch within PUNCH_NEAR.
	LAND_SHAKE = 2.4,
	LAND_PUNCH = 5,
	DEPLOY_SHAKE = 0.35,
	BURST_SHAKE = 1.8,
	BURST_PUNCH = 5,
	PRIZE_SHAKE = 0.5,
	SHAKE_NEAR = 18,
	SHAKE_REACH = 170,
	SHAKE_ROUGHNESS = 0.4,
	PUNCH_NEAR = 50,
	-- The hum: its Volume HUM_QUIET of its own empty, all of it full; its pitch HUM_LOW to HUM_HIGH.
	HUM_QUIET = 0.4,
	HUM_LOW = 0.8,
	HUM_HIGH = 1.25,
	-- This player's soul's tick rises SOUL_RISE a soul, to SOUL_TOP.
	SOUL_RISE = 0.006,
	SOUL_TOP = 1.5,
	-- The Gems' figure stands this far over the Gold's.
	GEMS_LIFT = 3.5,
	-- Its dome rises DOME_RAISE after it lands (its landing read first) and bursts as the siege begins, the view
	-- shaken DOME_SHAKE.
	DOME_RAISE = 0.35,
	DOME_SHAKE = 1.2,
	-- A turret's shot stopped on its wall strikes it this hard (domeFx: a ripple, sparks; it keeps its own cooldown).
	DOME_SHOT = 0.7,
	-- A gunner's view sees past what stands round it: the crystal faded to CLEAR_VIEW while the camera is within
	-- CLEAR_CRYSTAL of its middle (flat), another turret within CLEAR_TURRET of its gun. A gunner's view is held out of
	-- the crystal (EventsController/Kinds/Siege's VIEW_CLEAR): it fades only while the view eases on or off.
	CLEAR_VIEW = 0.93,
	CLEAR_CRYSTAL = 8,
	CLEAR_TURRET = 8,
})

type TLoop = { Sound: Sound?, Volume: number, Written: number, Speed: number }

-- Pieces faded out of a gunner's view (LocalTransparencyModifier, never Transparency), and whether they are now.
type TFade = { Parts: { BasePart }, IsFaded: boolean }

type TTurretShown = {
	Index: number,
	Fade: TFade,
	-- The gun's flat way as drawn (its gunner stands behind it on its handlebar).
	Facing: Vector3,
	Angle: number,
	Drawn: siegePieces.TTurret,
	Prompt: ProximityPrompt,
	Gunner: Player?,
	-- Where it is wanted to aim (its gunner's, the server's, its last shot's), and where it aims as drawn.
	Aim: Vector3,
	Shown: Vector3,
	HasAim: boolean,
	-- Each barrel's kick (right, left), the gun's climb, its drums' turn wanted and drawn, its heat, the barrel firing
	-- next, its last shot (on the show's clock) and shots in this burst.
	Kicks: { number },
	Climb: number,
	Drum: number,
	DrumShown: number,
	Heat: number,
	Barrel: number,
	ShotAt: number,
	Burst: number,
	-- This player's own shots' next (on the show's clock).
	NextOwnAt: number,
	IsDeployed: boolean,
}

-- A player's prize: their turret, their step, its time (after the shudder) and the point it faces (their seat).
type TPrize = { Index: number, Player: Player, Step: number, Due: number, IsOwn: boolean, Faces: Vector3 }

-- A prize's chest (SiegeCore's CHESTS): drawn by huntPieces, popping open at OpensAt (siegeClock) with this player's
-- Gold and Gems if it is theirs.
type TPrizeChest = { Chest: huntPieces.TChest, OpensAt: number, IsOpen: boolean, Prize: TPrize }

type TState = "Falling" | "Standing" | "Ending"

type TShown = {
	At: Vector3,
	Yaw: number,
	Count: number,
	State: TState,
	LandsAt: number,
	Warning: upgradePodFx.TWarning?,
	Way: Vector3,
	-- Leaned along its fall (fallLean).
	Lean: CFrame,
	Carrier: meteorFx.TCarrier?,
	CarrierOffAt: number?,
	IsFallHeard: boolean,
	ShockAt: number,
	Blaze: upgradePodFx.TRunner,
	-- On the show's clock: landed and ended (nil until then).
	LandedAt: number?,
	EndedAt: number?,
	Outcome: number,
	IsUnlatched: boolean,
	IsPowered: boolean,
	-- Game clock its dome bursts and the siege begins; its dome while it stands, and whether it has burst.
	StartsAt: number,
	Dome: domeFx.TDome?,
	IsDomeDown: boolean,
	Crystal: siegePieces.TCrystal,
	CrystalFade: TFade,
	Turrets: { TTurretShown },
	Health: number,
	Total: number,
	Own: number,
	Spin: number,
	ShardSpin: number,
	-- Its claws' flex (a soul going in) and each one's jolt (a bite), its collar wanted and drawn, how many levels of the
	-- claws' arrows are lit and when the newest lit (the show's clock).
	ClawFlex: number,
	ClawJolts: { number },
	Collar: number,
	CollarShown: number,
	Levels: number,
	LevelAt: number,
	PulseAt: number,
	BittenAt: number,
	BiteFxAt: number,
	BiteSoundAt: number,
	Hum: TLoop,
	-- The hurt pulse's last crest heard (nil until its first is counted, which plays nothing).
	HurtCycle: number?,
	-- Over: whether it has burst, its prizes still to stand up, and whether it has begun sinking.
	IsBurst: boolean,
	Prizes: { TPrize },
	Chests: { TPrizeChest },
	LastPrizeAt: number,
	IsSinking: boolean,
}

local siegeShow = {}

siegeShow.EOutcome = EOutcome
siegeShow.Tune = Tune

-- Each turret's prompt's plate under the whole turret, centred on its turning axis (the prompt itself stands at the
-- seat, where the server measures the reach from): its Heart is its foot, and its box measured 6.2 studs tall.
siegeShow.PROMPT_PLACEMENT = table.freeze({ Around = 3.1, Centre = Vector3.new(0, 3.1, 0) })

-- What the world round it does, filled by its owner: the camera's shake and lens punch, a word over a spot, this
-- player's Gold and Gems figures, a throw of Gold or Gems out of a spot to a player, whether a player is this one, the
-- root of this player's body, a shot of the turret's gun drawn out of a muzzle at a point, the kick of this player's
-- own shot, and a turret's prompt held through (mount it).
siegeShow.Context = {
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
	Shot = function(_muzzle: Attachment, _to: Vector3, _isOwn: boolean) end,
	Kick = function() end,
	Mount = function(_index: number) end,
}
local Context = siegeShow.Context

-- What the HUD's panel draws of it while it runs: whether it is up and stands, its health (0 to 1), the game clock its
-- siege ends at and its whole length, this player's souls and the party's, this player's prize step now (1 Gold up to
-- 5), whether this player mans a turret, and once over how (EOutcome; -1 while it runs), the step it paid them and
-- the Gold and Gems.
siegeShow.Bar = {
	IsUp = false,
	IsStanding = false,
	Health = 1,
	EndsAt = 0,
	StartsAt = 0,
	Seconds = SiegeCore.Tune.SIEGE_SECONDS,
	OwnSouls = 0,
	TotalSouls = 0,
	Step = 1,
	IsMounted = false,
	Outcome = -1,
	OwnStep = 1,
	OwnGold = 0,
	OwnGems = 0,
}
local bar = siegeShow.Bar

-- The turret this player mans (0: none), set by its owner.
siegeShow.MountedIndex = 0

local shown: TShown? = nil
-- What it draws moves on this: real seconds at the match's scale, so a stopped match holds everything where it is.
local siegeClock = 0
local random = Random.new()

local function play(name: string, at: Vector3, speed: number?): Sound?
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, name, at)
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

local function wayOf(yaw: number): Vector3
	local elevation = math.rad(Tune.ELEVATION)
	local back = -SiegeCore.Out(yaw)
	return (back * math.cos(elevation) + UP * math.sin(elevation)).Unit
end

-- A looped Sound never fires Ended: dropping its loop destroys the Attachment PlayWorldNamed put it on.
local function dropLoop(loop: TLoop)
	local sound = loop.Sound
	if not sound then return end
	loop.Sound = nil
	local host: Instance = sound.Parent or sound
	host:Destroy()
end

local function startLoop(loop: TLoop, name: string, at: Vector3)
	dropLoop(loop)
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, name, at)
	if not sound then return end
	loop.Sound = sound
	loop.Volume = sound.Volume
	loop.Written = -1
	loop.Speed = -1
	sound.Volume = 0
end

-- A loop at `share` of its Volume and at `speed`, written only when it changes (in steps of a fiftieth).
local function stepLoop(loop: TLoop, share: number, speed: number)
	local sound = loop.Sound
	if not sound then return end
	local volume = if share <= 0.01 then 0 else math.round(loop.Volume * share * 50) / 50
	local rounded = math.round(speed * 50) / 50
	if volume ~= loop.Written then
		loop.Written = volume
		sound.Volume = volume
	end
	if rounded ~= loop.Speed then
		loop.Speed = rounded
		sound.PlaybackSpeed = rounded
	end
end

-- The middle of its gem now.
local function gemMiddle(current: TShown): Vector3
	return siegePieces.GemMiddle(current.Crystal)
end

-- Where the crystal's heart is now (souls fly into it as it moves).
local function heartPoint(): Vector3
	local current = shown
	return if current then gemMiddle(current) else Vector3.zero
end

-- ============================== Its pieces

local function forget()
	local current = shown
	if not current then return end
	shown = nil
	dropLoop(current.Hum)
	local warning = current.Warning
	if warning then upgradePodFx.FreeWarning(warning) end
	local carrier = current.Carrier
	if carrier then meteorFx.FreeCarrier(carrier) end
	upgradePodFx.Run(current.Blaze, current.Blaze.Frame, false, 0)
	current.Blaze.Part:Destroy()
	for _, turret in current.Turrets do
		turret.Drawn.Model:Destroy()
	end
	current.Crystal.Model:Destroy()
	for _, held in current.Chests do
		held.Chest.Drawn.Model:Destroy()
	end
	local dome = current.Dome
	if dome then domeFx.Drop(dome) end
	siegeFx.Tint(0, COLOR)
	bar.IsUp = false
	bar.IsStanding = false
end

local function newFade(model: Model): TFade
	local parts: { BasePart } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 1 then table.insert(parts, item) end
	end
	return { Parts = parts, IsFaded = false }
end

-- `fade`'s pieces faded (a gunner's camera stands in them) or not, written only on a change.
local function setFade(fade: TFade, isFaded: boolean)
	if fade.IsFaded == isFaded then return end
	fade.IsFaded = isFaded
	local modifier = if isFaded then Tune.CLEAR_VIEW else 0
	for _, part in fade.Parts do
		part.LocalTransparencyModifier = modifier
	end
end

-- Whether `eye` stands within `reach` of `at` (flat).
local function isWithin(eye: Vector3, at: Vector3, reach: number): boolean
	local dx, dz = eye.X - at.X, eye.Z - at.Z
	return dx * dx + dz * dz < reach * reach
end

-- A gunner's view (this player mans a turret): the crystal and the other turrets faded where the camera stands in or
-- just behind them, the third-person view over the shoulder sitting over the crystal.
local function clearView(current: TShown)
	local camera = Workspace.CurrentCamera
	local mounted = siegeShow.MountedIndex
	local eye = if camera and mounted ~= 0 then camera.CFrame.Position else nil
	setFade(current.CrystalFade, eye ~= nil and isWithin(eye, current.At, Tune.CLEAR_CRYSTAL))
	for _, turret in current.Turrets do
		local isNear = eye ~= nil
			and turret.Index ~= mounted
			and isWithin(eye, turret.Drawn.Gun.Position, Tune.CLEAR_TURRET)
		setFade(turret.Fade, isNear)
	end
end

-- Turret `index`'s prompt, mounting it as it is held through (F, a pad's stick press: the abilities have E and X).
local function newPrompt(index: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = `SiegeTurret{index}`
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = "USE TURRET"
	prompt.ObjectText = ""
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = Layout.MOUNT_REACH - 1
	-- Its own pieces take no ray, and the crystal stands between some turrets and a player: never through a wall is the
	-- server's reach.
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = false
	prompt.Triggered:Connect(function()
		Context.Mount(index)
	end)
	return prompt
end

local function newTurret(index: number, angle: number): TTurretShown
	local drawn = siegePieces.NewTurret()
	-- At its gunner's seat, behind the pivot (the base faces out, the crystal behind it).
	drawn.PromptAt.Position = Vector3.new(0, 2.4, Layout.SEAT_BACK)
	local prompt = newPrompt(index)
	prompt.Parent = drawn.PromptAt
	drawn.Model.Parent = siegeFx.Folder()
	siegePieces.PlaceTurret(drawn, HIDDEN, 0, Tune.FOLDED)
	return {
		Index = index,
		Fade = newFade(drawn.Model),
		Facing = SiegeCore.Out(angle),
		Angle = angle,
		Drawn = drawn,
		Prompt = prompt,
		Gunner = nil,
		Aim = Vector3.zero,
		Shown = Vector3.zero,
		HasAim = false,
		Kicks = { 0, 0 },
		Climb = 0,
		Drum = 0,
		DrumShown = 0,
		Heat = 0,
		Barrel = 1,
		ShotAt = -math.huge,
		Burst = 0,
		NextOwnAt = 0,
		IsDeployed = false,
	}
end

local function newShown(at: Vector3, yaw: number, count: number, landsAt: number): TShown
	local crystal = siegePieces.NewCrystal()
	crystal.Model.Parent = siegeFx.Folder()
	siegePieces.PlaceCrystal(crystal, HIDDEN)
	local turrets = table.create(count)
	for index = 1, count do
		turrets[index] = newTurret(index, SiegeCore.TurretAngle(yaw, index, count))
	end
	local way = wayOf(yaw)
	return {
		At = at,
		Yaw = yaw,
		Count = count,
		State = "Falling",
		LandsAt = landsAt,
		Warning = nil,
		Way = way,
		Lean = fallLean(way),
		Carrier = nil,
		CarrierOffAt = nil,
		IsFallHeard = false,
		ShockAt = -math.huge,
		Blaze = upgradePodFx.NewRunner(),
		LandedAt = nil,
		EndedAt = nil,
		Outcome = -1,
		IsUnlatched = false,
		IsPowered = false,
		StartsAt = math.huge,
		Dome = nil,
		IsDomeDown = false,
		Crystal = crystal,
		CrystalFade = newFade(crystal.Model),
		Turrets = turrets,
		Health = 1,
		Total = 0,
		Own = 0,
		Spin = 0,
		ShardSpin = 0,
		ClawFlex = 0,
		ClawJolts = table.create(siegePieces.CLAWS, 0),
		Collar = 0,
		CollarShown = 0,
		Levels = 0,
		LevelAt = -math.huge,
		PulseAt = -math.huge,
		BittenAt = -math.huge,
		BiteFxAt = -math.huge,
		BiteSoundAt = -math.huge,
		Hum = { Sound = nil, Volume = 0, Written = -1, Speed = -1 },
		HurtCycle = nil,
		IsBurst = false,
		Prizes = {},
		Chests = {},
		LastPrizeAt = 0,
		IsSinking = false,
	}
end

-- ============================== Its fall and landing

-- Down as this client draws it: its zone flashing out, the meteor's blast and crater, its shockwaves, the view's
-- answer, and this player put out of its foot.
local function land(current: TShown)
	current.LandedAt = siegeClock
	current.State = "Standing"
	local warning = current.Warning
	if warning then upgradePodFx.WarningLanded(warning) end
	local carrier = current.Carrier
	if carrier then
		meteorFx.Light(carrier, false, current.At + UP * 2)
		current.CarrierOffAt = siegeClock
	end
	upgradePodFx.Run(current.Blaze, CFrame.new(current.At), false, 0)
	meteorFx.Land(current.At, Tune.LAND_RADIUS, true, Tune.CRATER_HOLD)
	upgradePodFx.Land(current.At)
	siegeFx.Wave(current.At, Tune.NEAR_RADIUS, Tune.NEAR_SECONDS, Color3.new(1, 1, 1), Tune.NEAR_THICK)
	siegeFx.Wave(current.At, Tune.WAVE_RADIUS, Tune.WAVE_SECONDS, COLOR, Tune.WAVE_THICK)
	play(Cue.Land, current.At)
	SoundsCore.PlayFlatNamed(EVENTS, Cue.Wave)
	feel(current.At, Tune.LAND_SHAKE, 0.7, Tune.LAND_PUNCH, 0.45)
	bar.IsStanding = true

	local root = Context.RootOf()
	if not root then return end
	local flat = Vector3.new(root.Position.X - current.At.X, 0, root.Position.Z - current.At.Z)
	if flat.Magnitude >= Tune.CLEAR_OUT or math.abs(root.Position.Y - current.At.Y) > 8 then return end
	local away = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.xAxis
	root.CFrame += away * (Tune.CLEAR_OUT - flat.Magnitude)
end

-- `t` (0 to 1) eased out past its end by `back` and home (a swing that stops on a catch).
local function backOut(t: number, back: number): number
	local u = t - 1
	return 1 + (back + 1) * u * u * u + back * u * u
end

-- Its foot's frame where it stands, `sink` down.
local function footOf(current: TShown, sink: number): CFrame
	return CFrame.new(current.At + UP * sink) * CFrame.Angles(0, current.Yaw, 0)
end

-- Its shards orbiting the gem, `offset` (in its foot's frame) off its middle where it hovers: never nearer its line
-- than SHARD_CLEAR (inside that one is in an open claw), each leaning out and turning on itself.
local function placeShards(current: TShown, offset: Vector3)
	local count = siegePieces.SHARDS
	for index = 1, count do
		local angle = current.ShardSpin + index / count * 2 * math.pi
		local radius = Tune.SHARD_OUT + Tune.SHARD_WOBBLE * math.sin(siegeClock * 2 + index)
		local height = Tune.SHARD_HIGH * math.sin(siegeClock * 1.3 + index * 1.9)
		local at = offset + Vector3.new(math.sin(angle) * radius, height, math.cos(angle) * radius)
		local turn = CFrame.Angles(0, angle, 0)
			* CFrame.Angles(Tune.SHARD_LEAN, siegeClock * Tune.SHARD_SELF + index * 1.3, 0)
		siegePieces.Shard(current.Crystal, index, CFrame.new(at) * turn)
	end
end

-- The crystal (its claws shut on the gem, dark) and its clamped turrets (folded) at `frame` (its foot as it falls).
local function placeFalling(current: TShown, frame: CFrame, dt: number)
	local crystal = current.Crystal
	siegePieces.PlaceCrystal(crystal, frame)
	siegePieces.Gem(crystal, Vector3.zero, 0)
	current.ShardSpin = (current.ShardSpin + dt * Tune.SHARD_RATE) % (2 * math.pi)
	placeShards(current, UP * -siegePieces.HOVER)
	siegePieces.GemGlow(crystal, Tune.GEM_FALLING)
	for _, turret in current.Turrets do
		local out = SiegeCore.Out(turret.Angle - current.Yaw)
		local clamp = frame * CFrame.new(out * Tune.CLAMP_OUT + UP * Tune.CLAMP_UP)
		local facing = frame.Rotation * CFrame.lookAt(Vector3.zero, out)
		siegePieces.PlaceTurret(turret.Drawn, CFrame.new(clamp.Position) * facing, 0, Tune.FOLDED)
	end
end

local function stepFall(current: TShown, now: number, dt: number)
	local left = current.LandsAt - now
	local warning = current.Warning
	if warning then
		upgradePodFx.DrawWarning(
			warning,
			current.At,
			Tune.ZONE_RADIUS,
			1 - math.clamp(left / Tune.WARN_SECONDS, 0, 1),
			left,
			dt
		)
	end
	if left <= 0 then
		land(current)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local share = left / Tune.FALL_SHOWN
	local at = current.At + current.Way * Tune.FALL_LENGTH * share
	local lean = current.Lean
	local spin = CFrame.Angles(0, Tune.SPIN * 2 * math.pi * share, 0)
	placeFalling(current, CFrame.new(at) * lean * CFrame.Angles(0, current.Yaw, 0) * spin, dt)
	local tip = at - current.Way * 0.5
	upgradePodFx.Run(current.Blaze, CFrame.new(tip) * lean, true, 1)
	local carrier = current.Carrier or meteorFx.NewCarrier(COLOR)
	if not current.Carrier then
		current.Carrier = carrier
		meteorFx.Light(carrier, true, tip)
	end
	carrier.Part.CFrame = CFrame.new(tip)
	if not current.IsFallHeard then
		current.IsFallHeard = true
		play(Cue.Fall, current.At + current.Way * Tune.FALL_LENGTH * 0.3)
	end
	if siegeClock - current.ShockAt >= Tune.SHOCK_EVERY then
		current.ShockAt = siegeClock
		upgradePodFx.Shock(tip - current.Way * 1.5, current.Way)
	end
end

-- ============================== Its turrets

-- Where turret `turret` stands in its hop out to its place, `since` seconds after the landing: its share of the hop
-- (1 home) and whether it just landed this frame.
local function deployOf(current: TShown, turret: TTurretShown, since: number): number
	local from = Tune.DEPLOY_FROM + (turret.Index - 1) * Tune.DEPLOY_EVERY
	local share = math.clamp((since - from) / Tune.DEPLOY_SECONDS, 0, 1)
	if share >= 1 and not turret.IsDeployed then
		turret.IsDeployed = true
		local feet = current.At + SiegeCore.Out(turret.Angle) * Layout.GUN_RADIUS
		upgradePodFx.Segment(feet + UP * 0.5)
		siegeFx.Glints(feet + UP, 4, COLOR)
		SoundsCore.PlayWorldClimb(EVENTS, Cue.Deploy, feet, 0.9 + 0.08 * turret.Index)
		feel(feet, Tune.DEPLOY_SHAKE, 0.2)
	end
	return share
end

-- An empty turret's rest: scanning its slice slowly, level, a little way out; over, straight out and drooping as its
-- power goes (DROOP_RATE: its barrels never swing over the prize beside it).
local function restAim(current: TShown, turret: TTurretShown): Vector3
	if current.State == "Ending" then
		return current.At + SiegeCore.Out(turret.Angle) * (Layout.GUN_RADIUS + 20) + UP * (Layout.GUN_HEIGHT - 14)
	end
	local half = SiegeCore.HalfArc(current.Count)
	local sweep = math.sin(siegeClock * Tune.SCAN_RATE + turret.Index * 1.7) * half * Tune.SCAN
	local angle = turret.Angle + sweep
	return current.At + SiegeCore.Out(angle) * 30 + UP * Layout.GUN_HEIGHT
end

-- `drawn` (an aim point) turned `share` of the way toward `wanted` round `pivot`: its way eased and its reach, so a
-- point that jumps from near to far swings the gun round rather than cutting across its pivot.
local function turnAim(pivot: Vector3, drawn: Vector3, wanted: Vector3, share: number): Vector3
	local from, to = drawn - pivot, wanted - pivot
	local fromLength, toLength = from.Magnitude, to.Magnitude
	if fromLength < 1e-3 or toLength < 1e-3 then return wanted end
	local way = from.Unit:Lerp(to.Unit, share)
	if way.Magnitude < 1e-3 then way = to.Unit end
	return pivot + way.Unit * (fromLength + (toLength - fromLength) * share)
end

-- The turret's gun and yoke placed at its pivot aiming at what it is shown aiming at, its barrels kicked back by their
-- last shots and its drums turned; its base where it stands, its stripes `power` of on (they go dark as it sinks
-- away).
local function placeTurret(
	current: TShown,
	turret: TTurretShown,
	since: number,
	dt: number,
	sink: number,
	power: number
)
	local wanted = if turret.HasAim then turret.Aim else restAim(current, turret)
	local rate = if current.State == "Ending"
		then Tune.DROOP_RATE
		elseif turret.Index == siegeShow.MountedIndex then Tune.OWN_AIM_RATE
		else Tune.AIM_RATE
	local standing = SiegeCore.Pivot(current.At, turret.Angle)
	turret.Shown = turnAim(standing, turret.Shown, wanted, 1 - math.exp(-rate * dt))

	local deploy = deployOf(current, turret, since)
	local out = SiegeCore.Out(turret.Angle)
	local down = UP * -sink
	local pivot = standing + down
	local floor = current.At + out * Layout.GUN_RADIUS + down
	if deploy < 1 then
		-- Hopping out from its clamp on the crystal, unfolded only once home.
		local from = current.At + out * Tune.CLAMP_OUT + UP * Tune.CLAMP_UP
		local hop = UP * Tune.DEPLOY_HOP * 4 * deploy * (1 - deploy)
		floor = from:Lerp(floor, deploy * deploy) + hop
		pivot = floor + UP * Layout.GUN_HEIGHT
	end
	local unfold = math.clamp(
		(since - Tune.DEPLOY_FROM - (turret.Index - 1) * Tune.DEPLOY_EVERY - Tune.DEPLOY_SECONDS) / Tune.UNFOLD,
		0,
		1
	)
	-- It swings up past level and back, caught on its stop.
	local fold = Tune.FOLDED * (1 - backOut(unfold, Tune.UNFOLD_BACK))

	local toward = turret.Shown - pivot
	local flat = Vector3.new(toward.X, 0, toward.Z)
	local facing = if flat.Magnitude > 0.5 then flat.Unit else out
	local pitch = math.clamp(math.atan2(toward.Y, math.max(flat.Magnitude, 0.5)), Tune.PITCH.Min, Tune.PITCH.Max)
	turret.Facing = facing
	local base = CFrame.lookAt(floor, floor + out)
	local localFacing = base:VectorToObjectSpace(facing)
	local yaw = math.atan2(-localFacing.X, -localFacing.Z)
	local recoil = math.exp(-Tune.RECOIL_RATE * dt)
	turret.Kicks[1] *= recoil
	turret.Kicks[2] *= recoil
	turret.Climb *= recoil
	turret.DrumShown += (turret.Drum - turret.DrumShown) * (1 - math.exp(-Tune.DRUM_RATE * dt))
	if math.abs(turret.Drum - turret.DrumShown) < 1e-3 then turret.DrumShown = turret.Drum end
	local drawn = turret.Drawn
	siegePieces.PlaceTurret(drawn, base, yaw, pitch * unfold + fold + Tune.CLIMB * turret.Climb)
	siegePieces.Kick(drawn, turret.Kicks[1], turret.Kicks[2], turret.DrumShown)

	turret.Heat = math.max(turret.Heat - Tune.COOL_RATE * dt, 0)
	local isManned = turret.Gunner ~= nil
	local isFiring = siegeClock - turret.ShotAt < 0.15
	local lamp = if isManned then COLOR else Palette.Amber
	local isLampOn = isManned or (isFiring and (siegeClock * 8) % 1 < 0.5)
	local lit = if deploy < 1 then 0 else unfold * power * (if isFiring then Tune.FIRING_POWER else 1)
	siegePieces.TurretPower(drawn, lit)
	siegePieces.Heat(drawn, turret.Heat)
	siegePieces.Lamp(drawn, lamp, isLampOn and deploy >= 1 and power > 0.5)

	-- A burst's end rings out.
	if turret.Burst >= Tune.RELEASE_SHOTS and siegeClock - turret.ShotAt >= Tune.RELEASE_AFTER then
		local muzzle = drawn.Muzzles[1]
		SoundsCore.PlayWorldNamed(GUNS, SiegeCore.GUN.ReleaseSound or "", muzzle.WorldPosition)
		turret.Burst = 0
	elseif siegeClock - turret.ShotAt >= Tune.RELEASE_AFTER then
		turret.Burst = 0
	end

	turret.Prompt.Enabled = current.State == "Standing"
		and turret.IsDeployed
		and turret.Gunner == nil
		and siegeShow.MountedIndex == 0
end

-- One shot of `turret` drawn at `to` out of its next barrel: its flash, sound, tracer and casing, that barrel's kick,
-- the gun's climb, its drums' feed and its heat. Under its dome it stops on the wall and ripples it (the server's
-- shot stops there too).
local function drawShot(current: TShown, turret: TTurretShown, to: Vector3)
	local muzzles = turret.Drawn.Muzzles
	local barrel = turret.Barrel
	turret.Barrel = barrel % #muzzles + 1
	if current.Dome then
		local from = muzzles[barrel].WorldPosition
		local clipped, isClipped, wall = domes.Clip(from :: any, to :: any, 0.05)
		if isClipped then
			to = clipped :: any
			domeFx.StrikeDome(wall, to, Tune.DOME_SHOT)
		end
	end
	Context.Shot(muzzles[barrel], to, turret.Index == siegeShow.MountedIndex)
	turret.Kicks[barrel] = 1
	turret.Climb = 1
	turret.Drum += Tune.DRUM_STEP
	if turret.Drum > 2 * math.pi then
		turret.Drum -= 2 * math.pi
		turret.DrumShown -= 2 * math.pi
	end
	turret.Heat = math.min(turret.Heat + Tune.HEAT_SHOT, 1)
	turret.ShotAt = siegeClock
	turret.Burst += 1
end

-- ============================== The crystal

-- Its power at `since` after it lands: dark, up the conduits to a surge, settling on, brighter the fuller it is.
local function powerOf(since: number, fill: number): number
	local on = since - Tune.POWER_AT
	if on <= 0 then return 0 end
	if on < Tune.POWER_RAMP then return Tune.POWER_SURGE * on / Tune.POWER_RAMP end
	local settle = math.clamp((on - Tune.POWER_RAMP) / Tune.POWER_SETTLE, 0, 1)
	local full = 1 + (Tune.POWER_FULL - 1) * fill
	return Tune.POWER_SURGE + (full - Tune.POWER_SURGE) * (1 - (1 - settle) * (1 - settle))
end

-- Its gem hovering and turning in its claws, its shards orbiting, its collar ratcheting round, its claws letting go and
-- breathing, the arrows up them lit level by level with the souls, its power and its gem's glow (flashed by souls and
-- bites, pulsing hurt). `ending` (0 to 1) is its shudder before it bursts: the gem climbing and glowing, gold (grey
-- broken), the claws opening wide and trembling.
local function stepCrystal(current: TShown, since: number, dt: number, ending: number)
	local crystal = current.Crystal
	local fill = 1 - math.exp(-current.Total / (Tune.FILL_SOULS * current.Count))
	current.Spin = (current.Spin + dt * (Tune.SPIN_RATE + Tune.SPIN_FULL * (fill + ending))) % (2 * math.pi)
	current.ShardSpin = (current.ShardSpin + dt * Tune.SHARD_RATE * (1 + fill + 2 * ending)) % (2 * math.pi)
	local decay = math.exp(-Tune.SETTLE_RATE * since)
	local sink = -Tune.SINK * decay * math.cos(Tune.SETTLE_FREQUENCY * since)
	local rising = math.clamp((since - Tune.HOVER_FROM) / Tune.HOVER_SECONDS, 0, 1)
	local hovering = rising * rising * (3 - 2 * rising)
	local bob = Tune.BOB * math.sin(siegeClock * Tune.BOB_RATE) * hovering
	local lift = Tune.SHUDDER_UP * ending * ending
	local shake = Tune.SHUDDER_SHAKE * ending
	local jitter = if shake > 0
		then Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * shake
		else Vector3.zero
	siegePieces.PlaceCrystal(crystal, footOf(current, sink))
	local rise = UP * (siegePieces.HOVER * hovering + bob + lift) + jitter
	siegePieces.Gem(crystal, rise, current.Spin)
	placeShards(current, rise - UP * siegePieces.HOVER)

	-- The claws: let go of the gem with a catch, then breathing with its bob, flexed by souls, jolted by bites.
	local open = math.clamp((since - Tune.CLAWS_FROM) / Tune.CLAWS_SECONDS, 0, 1)
	current.ClawFlex *= math.exp(-Tune.CLAWS_RELAX * dt)
	local claws = siegePieces.CLAW_SHUT * (1 - backOut(open, Tune.CLAWS_BACK))
		+ Tune.CLAWS_BREATHE * math.sin(siegeClock * Tune.BOB_RATE) * hovering
		+ Tune.CLAWS_FLEX * current.ClawFlex
		+ siegePieces.CLAW_WIDE * Tune.CLAWS_SHUDDER * ending * ending
	local jolt = math.exp(-Tune.CLAWS_JOLT_RATE * dt)
	local tremor = Tune.CLAWS_TREMOR * ending
	for index, kick in current.ClawJolts do
		current.ClawJolts[index] = kick * jolt
		local shiver = tremor * math.sin(siegeClock * Tune.CLAWS_TREMOR_RATE + index * 1.9)
		siegePieces.Claw(crystal, index, claws + Tune.CLAWS_JOLT * kick + shiver)
	end

	-- The collar ratchets round with the souls.
	current.CollarShown += (current.Collar - current.CollarShown) * (1 - math.exp(-Tune.COLLAR_RATE * dt))
	siegePieces.Collar(crystal, current.CollarShown)

	-- Its colourway: gold as it pays, grey broken, red under HURT_FROM of its health.
	local hurt = math.clamp((Tune.HURT_FROM - current.Health) / Tune.HURT_FROM, 0, 1)
	local way: siegePieces.TWay = if current.Outcome == EOutcome.Broken
		then "Dead"
		elseif current.State == "Ending" then "Gold"
		elseif hurt > 0 then "Hurt"
		else "Teal"
	siegePieces.Way(crystal, way)

	-- The claws' arrows, a level at a time: each new one flashes up all four claws.
	local lit = math.min(fill / Tune.LEVELS_AT, 1)
	if current.State == "Ending" then lit = math.max(lit, ending) end
	local levels = lit * siegePieces.LEVELS
	local whole = math.floor(levels)
	if whole > current.Levels then
		current.Levels = whole
		current.LevelAt = siegeClock
		for claw = 1, siegePieces.CLAWS do
			local at = siegePieces.FillAt(crystal, claw, whole)
			if at then siegeFx.Glints(at, 2, COLOR) end
		end
		if current.State == "Standing" then
			SoundsCore.PlayWorldClimb(EVENTS, Cue.Level, gemMiddle(current), 1.15 + 0.12 * whole)
		end
	end
	local flash = math.max(1 - (siegeClock - current.LevelAt) / Tune.LEVEL_FLASH, 0)
	siegePieces.Fill(crystal, levels, flash)
	siegePieces.Power(crystal, powerOf(since, fill) * (1 + ending))

	local pulse = math.max(1 - (siegeClock - current.PulseAt) / Tune.SOUL_PULSE, 0)
	local bite = math.max(1 - (siegeClock - current.BittenAt) / Tune.BITE_FLASH, 0)
	local glow = if since < Tune.HOVER_FROM
		then Tune.GEM_FALLING + (Tune.GEM_EMPTY - Tune.GEM_FALLING) * since / Tune.HOVER_FROM
		else Tune.GEM_EMPTY + (Tune.GEM_FULL - Tune.GEM_EMPTY) * fill
	glow += pulse * Tune.GEM_SOUL + bite * Tune.GEM_BITE
	glow += hurt * Tune.HURT_PULSE * (0.5 + 0.5 * math.sin(siegeClock * Tune.HURT_RATE))
	-- Each crest of the hurt pulse is heard while it stands hurt.
	if hurt > 0 and current.State == "Standing" then
		local cycle = math.floor((siegeClock * Tune.HURT_RATE - math.pi / 2) / (2 * math.pi))
		local heard = current.HurtCycle
		current.HurtCycle = cycle
		if heard and cycle > heard then play(Cue.Hurt, gemMiddle(current)) end
	else
		current.HurtCycle = nil
	end
	glow += (Tune.PRIZE_GLOW - glow) * ending * ending
	siegePieces.GemGlow(crystal, glow)
	stepLoop(
		current.Hum,
		Tune.HUM_QUIET + (1 - Tune.HUM_QUIET) * fill,
		Tune.HUM_LOW + (Tune.HUM_HIGH - Tune.HUM_LOW) * (fill + 0.3 * ending)
	)
end

-- ============================== Over

-- It bursts open: its gem's pieces (the great prism, its spurs, the shards and more of them) flung out, glints and
-- chips in its colour, a second shockwave, the view's answer.
local function burst(current: TShown)
	current.IsBurst = true
	local crystal = current.Crystal
	local middle = gemMiddle(current)
	local isBroken = current.Outcome == EOutcome.Broken
	local color = if isBroken then Palette.StoneDark else Palette.Gold
	local function throw(piece: BasePart, at: Vector3)
		local out = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1))
		local way = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
		local velocity = way * random:NextNumber(0.5, 1) * Tune.BURST_OUT
			+ UP * random:NextNumber(0.5, 1) * Tune.BURST_UP
		meteorFx.ThrowPlate(piece, at, velocity, current.At.Y)
	end
	local pieces = siegePieces.BurstGem(crystal)
	for _, piece in pieces do
		throw(piece, piece.Position)
	end
	-- More shards than it had: copies of the last.
	local shard = pieces[#pieces]
	if shard then
		for _ = 1, Tune.BURST_SHARDS do
			local around = Vector3.new(random:NextNumber(-2, 2), random:NextNumber(-4, 4), random:NextNumber(-2, 2))
			throw(shard, middle + around)
		end
	end
	siegeFx.Chips(middle, 18, color)
	siegeFx.Glints(middle, 16, color)
	siegeFx.Glints(middle, 10, COLOR)
	siegeFx.Wave(
		current.At,
		Tune.BURST_WAVE,
		Tune.BURST_SECONDS,
		if isBroken then Palette.SteelLight else Color3.new(1, 1, 1),
		3
	)
	if not isBroken then
		siegeFx.Wave(current.At, Tune.BURST_WAVE * 0.55, Tune.BURST_SECONDS * 0.8, Palette.Gold, 2.2)
	end
	play(Cue.Burst, middle)
	if isBroken then play(Cue.Broken, middle) end
	feel(middle, Tune.BURST_SHAKE, 0.6, Tune.BURST_PUNCH, 0.4)
	dropLoop(current.Hum)
end

-- This player's Gold and Gems thrown out of `from` to them, with their figures.
local function throwOwn(from: Vector3, player: Player)
	if bar.OwnGold > 0 then
		Context.Throw(from, bar.OwnGold, false, player)
		Context.Gold(from + UP * 2, bar.OwnGold)
	end
	if bar.OwnGems > 0 then
		Context.Throw(from, bar.OwnGems, true, player)
		Context.Gems(from + UP * (2 + Tune.GEMS_LIFT), bar.OwnGems)
	end
end

-- A prize's chest coming up out of the floor at `at`, its front to its turret's seat (where its player stands),
-- rattling until it opens.
local function raiseChest(current: TShown, prize: TPrize, at: Vector3, name: string)
	local turn = CFrame.lookAt(at, Vector3.new(prize.Faces.X, at.Y, prize.Faces.Z)).Rotation
	local chest = huntPieces.NewChest(prize.Index, at, turn, siegeFx.Folder(), name)
	local opensIn = Layout.CHEST_OPENS[prize.Step] or 0
	huntPieces.Dig(chest, siegeClock, opensIn)
	table.insert(current.Chests, { Chest = chest, OpensAt = siegeClock + opensIn, IsOpen = false, Prize = prize })
	play(huntPieces.GradeOf(chest).BuildCue, at + UP * 1.5)
end

-- Its prizes' chests: each popping open on time (its Gold and Gems out of its mouth, the relic the server grants then
-- flying out of it too: RelicsController), then sinking away of itself.
local function stepChests(current: TShown, dt: number)
	local chests = current.Chests
	for index = #chests, 1, -1 do
		local held = chests[index]
		local chest = held.Chest
		if not held.IsOpen and siegeClock >= held.OpensAt then
			held.IsOpen = true
			huntPieces.Open(chest, siegeClock)
			local mouth = huntPieces.MouthOf(chest)
			local grade = huntPieces.GradeOf(chest)
			play(grade.OpenCue, mouth)
			feel(chest.Feet, Tune.PRIZE_SHAKE * grade.Shake, 0.3 + 0.08 * grade.Shake, grade.Punch, 0.3)
			if held.Prize.IsOwn then throwOwn(mouth, held.Prize.Player) end
		end
		local isStanding, isSinkStart = huntPieces.StepChest(chest, siegeClock, dt)
		if isSinkStart then play("HuntChestSink", chest.Feet) end
		if isStanding then continue end
		chest.Drawn.Model:Destroy()
		table.remove(chests, index)
	end
end

-- A prize stands up in front of its turret: a pillar of its step's colour, its word, and this player's Gold and Gems
-- out of it to them, or its chest coming up to open with them.
local function standPrize(current: TShown, prize: TPrize)
	local turret = current.Turrets[prize.Index]
	local angle = if turret then turret.Angle else current.Yaw
	local at = SiegeCore.PrizeAt(current.At, angle)
	local step = prize.Step
	local color = SiegeCore.STEP_COLORS[step] or COLOR
	local height = 0.45 + 0.14 * step
	siegeFx.Pillar(at, color, height)
	siegeFx.Glints(at + UP * 2, 6, color)
	siegeFx.Glints(at + UP, 3 + step * 2, color)
	Context.Word(at + UP * (5 + step), `{SiegeCore.Tune.STEP_NAMES[step] or "GOLD"}!`)
	play(Cue.Prize, at, 0.85 + 0.1 * step)
	if step >= #SiegeCore.Tune.STEPS then feel(at, Tune.PRIZE_SHAKE * 2, 0.4, 2.5, 0.3) end
	local chestName = Layout.CHESTS[step] or ""
	if chestName ~= "" and current.Outcome ~= EOutcome.Broken then
		raiseChest(current, prize, at, chestName)
		return
	end
	if not prize.IsOwn then return end

	feel(at, Tune.PRIZE_SHAKE, 0.3)
	throwOwn(at + UP * 3, prize.Player)
end

-- Over: it shudders and bursts, its prizes stand up one by one, then everything of it sinks away. Burst, its claws
-- swing out wide and ring on their stops, its power flares and goes out.
local function stepEnding(current: TShown, dt: number)
	local endedAt = current.EndedAt or siegeClock
	local since = siegeClock - endedAt
	local landedSince = siegeClock - (current.LandedAt or endedAt)
	local crystal = current.Crystal
	if not current.IsBurst then
		local shudder = math.clamp(since / Layout.SHUDDER, 0, 1)
		stepCrystal(current, landedSince, dt, shudder)
		if (siegeClock * (6 + 18 * shudder)) % 1 < dt * (6 + 18 * shudder) then
			siegeFx.Glints(gemMiddle(current) + UP * random:NextNumber(-2, 2), 2, Palette.Gold)
		end
		if since >= Layout.SHUDDER then burst(current) end
	end

	for index = #current.Prizes, 1, -1 do
		local prize = current.Prizes[index]
		if siegeClock < endedAt + Layout.SHUDDER + prize.Due then continue end
		table.remove(current.Prizes, index)
		standPrize(current, prize)
	end
	stepChests(current, dt)

	local sinkFrom = Layout.SHUDDER + current.LastPrizeAt + Tune.SINK_FROM
	local sinking = math.clamp((since - sinkFrom) / Tune.SINK_SECONDS, 0, 1)
	local sink = Tune.SINK_DEPTH * sinking * sinking
	if sinking > 0 and not current.IsSinking then
		current.IsSinking = true
		play(Cue.Sink, current.At + UP * siegePieces.GEM_AT)
	end
	for _, turret in current.Turrets do
		placeTurret(current, turret, landedSince, dt, sink, 1 - sinking)
		turret.Prompt.Enabled = false
	end
	if current.IsBurst then
		local after = math.max(since - Layout.SHUDDER, 0)
		siegePieces.PlaceCrystal(crystal, footOf(current, -sink))
		local ring = math.exp(-Tune.BURST_CLAW_RATE * after) * math.cos(Tune.BURST_CLAW_RING * after)
		for index = 1, siegePieces.CLAWS do
			siegePieces.Claw(crystal, index, siegePieces.CLAW_WIDE * (1 - ring))
		end
		local out = math.exp(-Tune.BURST_POWER_FADE * after)
		siegePieces.Power(crystal, Tune.POWER_SURGE * out)
		siegePieces.Fill(crystal, siegePieces.LEVELS * out, 0)
	end
	siegeFx.Tint(1 - math.clamp(since / Tune.TINT_OUT, 0, 1), COLOR)
	if sinking >= 1 and #current.Prizes == 0 and #current.Chests == 0 then forget() end
end

-- ============================== Its dome

-- Its dome raised over it (`isQuiet`: already standing, for a player who came in).
local function raiseDome(current: TShown, isQuiet: boolean)
	current.Dome = domeFx.New({
		Key = "CrystalSiege",
		At = current.At,
		Radius = Layout.DOME_RADIUS,
		Color = COLOR,
		IsQuietStart = isQuiet,
	})
end

-- Its dome burst: the siege is on (a boss recalling it under its dome bursts it too).
local function burstDome(current: TShown)
	local dome = current.Dome
	current.Dome = nil
	current.IsDomeDown = true
	if not dome then return end
	domeFx.Burst(dome)
	siegeFx.Wave(current.At, Layout.DOME_RADIUS * 1.8, 0.7, Color3.new(1, 1, 1), 2.4)
	feel(current.At, Tune.DOME_SHAKE, 0.5, 3, 0.3)
end

-- Its dome up after its landing, counting down to its burst.
local function stepDome(current: TShown, now: number, since: number)
	if current.IsDomeDown then return end
	if now >= current.StartsAt then
		burstDome(current)
		return
	end
	if not current.Dome and since >= Tune.DOME_RAISE then raiseDome(current, false) end
	local dome = current.Dome
	if dome then domeFx.SetWarning(dome, current.StartsAt - now) end
end

-- ============================== The frame

local function stepStanding(current: TShown, now: number, dt: number)
	local warning = current.Warning
	if warning and not upgradePodFx.DrawWarning(warning, current.At, Tune.ZONE_RADIUS, 1, 0, dt) then
		upgradePodFx.FreeWarning(warning)
		current.Warning = nil
	end
	local carrier = current.Carrier
	local offAt = current.CarrierOffAt
	if carrier and offAt and siegeClock - offAt > 3 then
		meteorFx.FreeCarrier(carrier)
		current.Carrier = nil
	end
	upgradePodFx.Run(current.Blaze, CFrame.new(current.At + UP * 0.6), false, 0)

	local since = siegeClock - (current.LandedAt or siegeClock)
	-- A player who came in on it standing hears neither its claws nor its power come on.
	if not current.IsUnlatched and since >= Tune.CLAWS_FROM then
		current.IsUnlatched = true
		if since < Tune.CLAWS_FROM + 1 then
			play(Cue.Unlatch, gemMiddle(current), 0.8)
			for claw = 1, siegePieces.CLAWS do
				local at = siegePieces.FillAt(current.Crystal, claw, 1)
				if at then siegeFx.Glints(at, 2, COLOR) end
			end
		end
	end
	if not current.IsPowered and since >= Tune.POWER_AT then
		current.IsPowered = true
		if since < Tune.POWER_AT + 1 then
			play(Cue.Power, gemMiddle(current))
			siegeFx.Glints(gemMiddle(current), 10, COLOR)
			siegeFx.Glints(current.At + UP * Tune.WELL_UP, 6, Color3.new(1, 1, 1))
			siegeFx.Wave(current.At, Tune.POWER_RING, 0.45, COLOR, 1.4)
		end
		startLoop(current.Hum, Cue.Hum, current.At + UP * siegePieces.GEM_AT)
	end
	stepDome(current, now, since)
	stepCrystal(current, since, dt, 0)
	for _, turret in current.Turrets do
		placeTurret(current, turret, since, dt, 0, 1)
	end
	clearView(current)
	siegeFx.Tint(math.clamp(since / Tune.TINT_IN, 0, 1), COLOR)
	bar.Health = current.Health
end

-- The middle of the crystal's gem as drawn now (its screen mark points there), nil while none stands.
function siegeShow.Heart(): Vector3?
	local current = shown
	return if current then gemMiddle(current) else nil
end

-- Once a frame, with the real seconds since the last.
function siegeShow.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	siegeClock += dt
	siegeFx.Step(dt)
	local current = shown
	if not current then return end
	upgradePodFx.Step(TimeCore.TimeScale)
	meteorFx.Step(TimeCore.TimeScale)
	-- The upgrade pod never stands with it (EventsService holds it), so the domes are stepped once.
	domeFx.Step(TimeCore.TimeScale)
	chestFx.StepFrame(TimeCore.TimeScale)

	local now = TimeCore.GameClock
	if current.State == "Falling" then
		stepFall(current, now, dt)
		return
	end
	if current.State == "Ending" then
		stepEnding(current, dt)
		return
	end
	stepStanding(current, now, dt)
end

-- This player's own turret this frame (index MountedIndex): its aim (held to its slice) and, with the trigger held, its
-- shots drawn at once on this client's clock (the server deals its own on its clock: SiegeAim).
function siegeShow.Own(aim: Vector3, isFiring: boolean): Vector3
	local current = shown
	local turret = if current then current.Turrets[siegeShow.MountedIndex] else nil
	if not current or not turret then return aim end
	local held = SiegeCore.Clamp(current.At, turret.Angle, aim)
	turret.Aim = held
	turret.HasAim = true
	if not isFiring or current.State ~= "Standing" or TimeCore.IsPaused then
		turret.NextOwnAt = math.max(turret.NextOwnAt, siegeClock)
		return held
	end
	local interval = SiegeCore.GUN.FireInterval
	local shots = 0
	while siegeClock >= turret.NextOwnAt and shots < 3 do
		shots += 1
		turret.NextOwnAt += interval
		drawShot(current, turret, held)
		Context.Kick()
	end
	turret.NextOwnAt = math.max(turret.NextOwnAt, siegeClock - interval)
	return held
end

-- Where turret `index`'s gunner stands (its seat, facing out), nil with none.
function siegeShow.SeatOf(index: number): CFrame?
	local current = shown
	local turret = if current then current.Turrets[index] else nil
	if not current or not turret then return nil end
	return SiegeCore.Seat(current.At, turret.Angle, turret.Facing)
end

-- Where turret `index`'s gunner sits with its gun along the flat way `way`, and the crystal's foot it stands round; nil
-- with none.
function siegeShow.SeatAlong(index: number, way: Vector3): (CFrame?, Vector3?)
	local current = shown
	local turret = if current then current.Turrets[index] else nil
	if not current or not turret then return nil, nil end
	return SiegeCore.Seat(current.At, turret.Angle, way), current.At
end

-- Where `player`'s hands close on the grips of the turret they man (right, left, the grips' up), nil when on none.
function siegeShow.GripsOf(player: Player): (Vector3?, Vector3?, Vector3?)
	local current = shown
	if not current or current.State == "Falling" then return nil, nil, nil end
	for _, turret in current.Turrets do
		if turret.Gunner ~= player then continue end
		local drawn = turret.Drawn
		return drawn.RightGrip.WorldPosition, drawn.LeftGrip.WorldPosition, drawn.Yoke.CFrame.UpVector
	end
	return nil, nil, nil
end

-- Whether it stands (a turret can be manned).
function siegeShow.IsStanding(): boolean
	local current = shown
	return current ~= nil and current.State == "Standing"
end

-- ============================== The server's word

local function begin(at: Vector3, yaw: number, count: number, landsAt: number): TShown
	forget()
	local current = newShown(at, yaw, count, landsAt)
	shown = current
	bar.IsUp = true
	bar.IsStanding = false
	bar.Health = 1
	bar.OwnSouls = 0
	bar.TotalSouls = 0
	bar.Step = 1
	bar.Outcome = -1
	bar.OwnStep = 1
	bar.OwnGold = 0
	bar.OwnGems = 0
	return current
end

-- It is let go, to land at `at` with `count` turrets in `seconds` (game seconds).
function siegeShow.Falling(at: Vector3, yaw: number, count: number, seconds: number)
	local current = begin(at, yaw, count, TimeCore.GameClock + seconds)
	current.Warning = upgradePodFx.NewWarning(Tune.ZONE_RADIUS)
	if seconds > 1 then SoundsCore.PlayFlatNamed(EVENTS, Cue.Start) end
end

-- It is down (Events.SiegeLanded's word). Returns whether it was new to this client (a player who came in on it).
function siegeShow.Landed(
	at: Vector3,
	yaw: number,
	count: number,
	left: number,
	health: number,
	isShown: boolean
): boolean
	local now = TimeCore.GameClock
	local current = shown
	local isNew = not current or isShown
	if isNew then current = begin(at, yaw, count, now) end
	local made = current :: TShown
	made.Health = health
	bar.EndsAt = now + left
	made.StartsAt = bar.EndsAt - Layout.SIEGE_SECONDS
	bar.StartsAt = made.StartsAt
	bar.Health = health
	bar.IsStanding = true
	if made.State == "Falling" and not isShown then
		land(made)
		return isNew
	end
	if made.State ~= "Falling" then return isNew end

	-- A player who came in on it standing: its turrets home, its power on, with no landing of its own.
	local warning = made.Warning
	if warning then upgradePodFx.FreeWarning(warning) end
	made.Warning = nil
	made.State = "Standing"
	made.LandedAt = siegeClock - 5
	for _, turret in made.Turrets do
		turret.IsDeployed = true
	end
	if now < made.StartsAt then raiseDome(made, true) end
	return isNew
end

-- Who mans which turret now (Events.SiegeGunners).
function siegeShow.Gunners(players: { Player }, indices: { number })
	local current = shown
	if not current then return end
	for _, turret in current.Turrets do
		local was = turret.Gunner
		turret.Gunner = nil
		local found = table.find(indices, turret.Index)
		if found then turret.Gunner = players[found] end
		if turret.Gunner and turret.Gunner ~= was then
			play(Cue.Mount, turret.Drawn.Gun.Position)
			siegeFx.Glints(turret.Drawn.Lamp.Position, 3, COLOR)
		end
		if not turret.Gunner and turret.Index ~= siegeShow.MountedIndex then turret.HasAim = false end
	end
end

-- Where each manned turret aims (Events.SiegeAims): another's, eased toward.
function siegeShow.Aims(indices: { number }, aims: { Vector3 })
	local current = shown
	if not current then return end
	for position, index in indices do
		local turret = current.Turrets[index]
		if not turret or index == siegeShow.MountedIndex then continue end
		turret.Aim = aims[position]
		turret.HasAim = true
	end
end

-- Shots the server dealt (Events.SiegeShots): drawn, but this player's own (drawn as fired); none once it is over (a
-- late one would lift a drooping gun).
function siegeShow.Shots(indices: { number }, tos: { Vector3 })
	local current = shown
	if not current or current.State ~= "Standing" then return end
	for position, index in indices do
		local turret = current.Turrets[index]
		if not turret or index == siegeShow.MountedIndex then continue end
		local to = tos[position]
		if not turret.Gunner then
			turret.Aim = to
			turret.HasAim = true
		end
		drawShot(current, turret, to)
	end
end

-- Souls out of kills into the crystal (Events.SiegeSouls).
function siegeShow.Souls(indices: { number }, froms: { Vector3 })
	local current = shown
	if not current then return end
	for position, index in indices do
		local from = froms[position]
		local turret = current.Turrets[index]
		local isOwn = turret ~= nil and (turret.Index == siegeShow.MountedIndex)
		siegeFx.Soul(from + UP * 2.5, heartPoint, COLOR, isOwn, function()
			local now = shown
			if now ~= current then return end
			current.PulseAt = siegeClock
			-- The claws flex open on it and the collar ratchets a notch round.
			current.ClawFlex = math.min(current.ClawFlex + 1, 1.6)
			current.Collar += Tune.COLLAR_STEP
			siegeFx.Glints(heartPoint() + UP * random:NextNumber(-1.5, 2.5), 2, COLOR)
			if isOwn then play(Cue.Soul, heartPoint(), math.min(1 + Tune.SOUL_RISE * current.Own, Tune.SOUL_TOP)) end
		end)
	end
end

-- Its health and the souls (Events.SiegeProgress's word): a bite flashes and chips it.
function siegeShow.Progress(health: number, own: number, total: number)
	local current = shown
	if not current then return end
	if health < current.Health - 1e-4 and current.State == "Standing" then
		current.BittenAt = siegeClock
		local claw = random:NextInteger(1, siegePieces.CLAWS)
		current.ClawJolts[claw] = 1
		if siegeClock - current.BiteFxAt >= Tune.BITE_FX_SECONDS then
			current.BiteFxAt = siegeClock
			local around = random:NextNumber(0, 2 * math.pi)
			local spot = gemMiddle(current) + SiegeCore.Out(around) * 1.2 + UP * random:NextNumber(-2, 1)
			siegeFx.Glints(spot, 3, Color3.new(1, 1, 1))
			siegeFx.Chips(spot, 2, COLOR)
			if siegeClock - current.BiteSoundAt >= Tune.BITE_SOUND_SECONDS then
				current.BiteSoundAt = siegeClock
				play(Cue.Bite, spot)
			end
		end
	end
	current.Health = health
	current.Own = own
	current.Total = total
	bar.Health = health
	bar.OwnSouls = own
	bar.TotalSouls = total
	bar.Step = SiegeCore.StepOf(own)
end

-- It is over (Events.SiegeEnded's word: how, this player's step and pay, everybody's steps and turrets).
function siegeShow.Ended(
	outcome: number,
	step: number,
	gold: number,
	gems: number,
	players: { Player },
	steps: { number },
	turrets: { number }
)
	bar.Outcome = outcome
	bar.OwnStep = step + 1
	bar.OwnGold = gold
	bar.OwnGems = gems
	local current = shown
	if outcome == EOutcome.Gone or not current then
		forget()
		return
	end
	if current.State == "Falling" then
		forget()
		return
	end

	current.State = "Ending"
	current.Outcome = outcome
	if current.Dome then burstDome(current) end
	setFade(current.CrystalFade, false)
	for _, turret in current.Turrets do
		setFade(turret.Fade, false)
	end
	current.EndedAt = siegeClock
	if outcome == EOutcome.Broken then current.EndedAt = siegeClock - Layout.SHUDDER end
	for _, turret in current.Turrets do
		turret.Gunner = nil
		turret.HasAim = false
		turret.Prompt.Enabled = false
	end
	if outcome ~= EOutcome.Broken then
		-- It turns gold as it pays (its Gold colourway, stepCrystal's): a flare of it as it does.
		play(Cue.Charge, gemMiddle(current))
		siegeFx.Glints(gemMiddle(current), 12, Palette.Gold)
		siegeFx.Glints(gemMiddle(current), 6, Color3.new(1, 1, 1))
	end

	-- Lowest step first, the best last, in the order the server times their chests by (SiegeCore.PrizeOrder).
	local ladder = table.create(#players)
	for index in players do
		ladder[index] = (steps[index] or 0) + 1
	end
	local places = SiegeCore.PrizeOrder(ladder)
	table.clear(current.Prizes)
	current.LastPrizeAt = 0
	for index, player in players do
		local due = Layout.PRIZE_FROM + (places[index] - 1) * Layout.PRIZE_EVERY
		current.LastPrizeAt = math.max(current.LastPrizeAt, due)
		local turret = current.Turrets[turrets[index] or 0]
		table.insert(current.Prizes, {
			Index = turrets[index] or 0,
			Player = player,
			Step = ladder[index],
			Due = due,
			IsOwn = Context.IsSelf(player),
			Faces = SiegeCore.Seat(current.At, if turret then turret.Angle else current.Yaw).Position,
		})
	end
end

return siegeShow
