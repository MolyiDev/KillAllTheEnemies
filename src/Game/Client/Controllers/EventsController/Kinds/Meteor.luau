-- The meteor shower (EventsService/Kinds/Meteor) as this client draws it: each meteor's floor warning, the meteor
-- tumbling out of the shower's side of the sky on its fire and smoke, its landing and the view's answer to it, the
-- crystal growing out of its crater, a blow jolting it and chipping it, a step breaking prisms off with its Gold and
-- Gems spilling to whoever mined it, a crystal mined out shattering with its bonus fountaining out, its shine climbing
-- to a flashing shake over its fuse with its burst warned on the floor, its burst, a blow from too far answered with a
-- word in its number's place, a dud where it landed and the edge of its reach lit on the floor nearest the player, and
-- what the HUD's shower panel (Bar) and the banners (OnStarted, OnEnded) show of it. The meteors and crystals are
-- Utils/meteorPieces, the effects Utils/meteorFx; the server's crystal is a rig-less enemy (TEnemy.IsProp) every gun
-- and ability hits from within its HitReach. Under a rock roof it is a rain of crystals (Utils/crystalRain): each grows out of the
-- roof over its spot and comes down on it, one to be mined standing where it struck; Bar.IsRain says so to the HUD.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local boreFx = require(script.Parent.Parent.Parent.Parent.Utils.boreFx)
local crystalRain = require(script.Parent.Parent.Parent.Parent.Utils.crystalRain)
local meteorFx = require(script.Parent.Parent.Parent.Parent.Utils.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.Parent.Utils.meteorPieces)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local crystalRainTune = require(ReplicatedStorage.Shared.Utils.crystalRainTune)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkEvents = Network.Server.Events
local LocalPlayer = Players.LocalPlayer

local CRYSTAL = DataCore.Enemies.ById[EEnemiesIds.MeteorCrystal]
local CRYSTAL_SIZE = if CRYSTAL then CRYSTAL.CollisionSize else Vector3.new(6, 8, 6)
local UP = Vector3.yAxis
-- A crystal's screen mark shows on screen only this many studs or more off the camera's focus (it is mined from 15).
local MARK_FROM = 30
-- About how far a grown crystal's top stands over its foot.
local MARK_HEIGHT = 6
-- Its cues, each a clip or a bag of takes under ReplicatedStorage.Sounds.Events, silent until it is there.
local SOUND_GROUP = "Events"

-- How it ended (Events.MeteorEnded), as EventsService/Kinds/Meteor numbers it.
local EOutcome = table.freeze({
	Done = 0,
	Sank = 1,
	Gone = 2,
})

local Tune = table.freeze({
	-- A meteor is seen falling for the last FALL_SHOWN of its warning, along FALL_LENGTH studs of sky at ELEVATION
	-- degrees over the floor, out of the shower's side give or take JITTER_YAW degrees round and JITTER_ELEVATION up
	-- or down (each its own, from its id, so every client draws it alike). It falls steadily: a meteor does not ease.
	FALL_SHOWN = 1.25,
	FALL_LENGTH = 260,
	ELEVATION = 38,
	JITTER_YAW = 14,
	JITTER_ELEVATION = 6,
	-- Its carrier (fire, smoke, ribbon) stays where it landed this long, for its smoke to fade.
	SMOKE_HOLD = 2.8,
	-- A crystal's fuse and the reach of its burst (EventsService/Kinds/Meteor's FUSE_SECONDS and BURST_RADIUS); its
	-- crater sinks with it (mined, burst or fizzled), CRATER_CRYSTAL only a bound; a plain one's stands CRATER_PLAIN.
	FUSE = 13,
	BURST_RADIUS = 15,
	CRATER_PLAIN = 3.5,
	CRATER_CRYSTAL = 14,
	-- A crystal starts growing this long after its landing, its sparkle a beat into it.
	GROW_DELAY = 0.16,
	GROW_FX_DELAY = 0.1,
	-- The view's answer to a landing, a mining out and a burst, within REACH studs, full within NEAR; a lens punch only
	-- within PUNCH_NEAR (a far one is seen, not felt).
	LAND_SHAKE = 1.6,
	LAND_SHAKE_SECONDS = 0.55,
	LAND_PUNCH = 3.5,
	LAND_PUNCH_SECONDS = 0.35,
	BURST_SHAKE = 1.5,
	BURST_SHAKE_SECONDS = 0.55,
	BURST_PUNCH = 4,
	BURST_PUNCH_SECONDS = 0.4,
	MINED_SHAKE = 0.7,
	MINED_SHAKE_SECONDS = 0.35,
	MINED_PUNCH = 3,
	MINED_PUNCH_SECONDS = 0.35,
	STEP_SHAKE = 0.35,
	PUNCH_NEAR = 34,
	SHAKE_NEAR = 16,
	SHAKE_REACH = 130,
	SHAKE_ROUGHNESS = 0.4,
	-- A blow's chips fly at most every HIT_FX_SECONDS a crystal.
	HIT_FX_SECONDS = 0.12,
	-- The reach's edge is lit for a crystal at most this often.
	REACH_SECONDS = 0.9,
	-- A crystal stays listed this long after its end, so every Killed listener still finds it barren.
	BARREN_HOLD = 1,
	-- A crystal-bearing meteor down with no crystal from the server this long after (it found no room) gives up its
	-- place on the panel.
	CRYSTAL_WAIT = 1.5,
	-- A crystal's pedestal sinks this long after it shatters, mined out or burst.
	PEDESTAL_HOLD = 1.2,
	BURST_HOLD = 0.3,
	-- The Gems' figure stands this far over the Gold's, which would cover it at the same height.
	GEMS_LIFT = 3.5,
	-- How long a crystal's fall off the roof is as its cue has it (MapCrystalFall): its end is the smash.
	FALL_SOUND = 1.2,
	-- The warning's call is heard only with this long left before the landing.
	WARN_HEARD = 1.2,
	-- A crystal's standing loop (CrystalHum) fades in over HUM_FADE_IN as it grows, and out as it ends: over
	-- HUM_FADE_OUT mined out, HUM_FADE_BURST bursting (its burst covers it), HUM_FADE_FIZZLE fizzling (as it sinks). Over
	-- its fuse its Volume swells by HUM_SWELL and its pitch rises by HUM_RISE (of 1), on the fuse squared, as its glow
	-- climbs.
	HUM_FADE_IN = 0.5,
	HUM_FADE_OUT = 0.25,
	HUM_FADE_BURST = 0.1,
	HUM_FADE_FIZZLE = 0.8,
	HUM_SWELL = 1,
	HUM_RISE = 0.15,
	-- Only the two nearest hum (up to six stand at once), the others' loops held; one passes to another over HUM_PASS
	-- once that one is HUM_LEAD studs nearer.
	HUM_PASS = 0.4,
	HUM_LEAD = 4,
	-- A tick (CrystalTick) on each beat of its shine until its fuse's cue takes over, higher over its fuse: its
	-- PlaybackSpeed x (1 + TICK_RISE x the share of the fuse gone).
	TICK_RISE = 0.3,
})

-- The words a blow from too far shows in its number's place, in turn.
local TOO_FAR_WORDS = table.freeze({ "TOO FAR!", "GET CLOSER!", "MOVE IN!" })

type TMeteor = {
	Id: number,
	At: Vector3,
	Radius: number,
	LandsAt: number,
	WarnSeconds: number,
	HasCrystal: boolean,
	-- The way up its path from where it lands, out to the sky it falls from.
	Way: Vector3,
	Warning: meteorFx.TWarning?,
	Rock: meteorPieces.TRock?,
	Carrier: meteorFx.TCarrier?,
	-- Its landing as drawn (its own clock), nil until it lands.
	LandedAt: number?,
	-- Under a rock roof, its crystal (nil for a meteor).
	Drop: crystalRain.TDrop?,
}

-- A crystal's standing loop: the looped Sound PlayWorldNamed put on an Attachment at its middle, its Volume as the bank
-- sets it, the meteorClock it started at, once let go when its fade began and how long it takes, the Volume and speed
-- last written (written only when they change), whether it is one of the nearest two, and the share of it that lets
-- through (nil until its first step: it starts where it belongs).
type THum = {
	Sound: Sound,
	Volume: number,
	StartedAt: number,
	FadeFrom: number?,
	FadeSeconds: number,
	Written: number,
	Speed: number,
	IsNear: boolean,
	Near: number?,
}

type TCrystal = {
	Drawn: meteorPieces.TCrystal,
	BurstAt: number,
	-- The crater it stands in, ended as it sinks (nil: none drawn here, a player who came in on it).
	Crater: meteorFx.TCrater?,
	Warning: meteorFx.TWarning?,
	-- On its own clock: its growing's sparkle (nil once thrown), its last chips, its reach's last flash, and whether its
	-- fuse's cue was heard.
	GrowFxAt: number?,
	HitFxAt: number,
	ReachAt: number,
	IsFuseHeard: boolean,
	-- It is over (mined, burst or fizzled), sinking away.
	IsDone: boolean,
	-- Its loop, the share of its fuse gone (held from its end on, for the loop's fade), and the last beat of its shine
	-- counted (nil until first read, so a crystal shown to a player who came in does not tick on it).
	Hum: THum?,
	FuseShare: number,
	Beat: number?,
}

-- A warning flashing out after its blow landed.
type TFlashing = { Warning: meteorFx.TWarning, At: Vector3, Radius: number }

-- A crystal's place on the panel, in the order they came down: how it stands (ESlot), the share of its fuse left
-- (1 to 0) and how far it is mined (0 to 4).
export type TSlot = { State: number, Fuse: number, Stage: number }

-- How a crystal's place on the panel stands.
local ESlot = table.freeze({
	Sky = 0,
	Standing = 1,
	Mined = 2,
	Burst = 3,
})

local Meteor = {}

-- (as it starts): the HUD's banner.
Meteor.OnStarted = Signal.new()
-- (outcome (EOutcome), the Gold and the Gems it paid this player), as it ends.
Meteor.OnEnded = Signal.new()
Meteor.EOutcome = EOutcome
Meteor.ESlot = ESlot

-- What the HUD's shower panel draws of it while it runs (never with a boss): whether it is on, its meteors and how many
-- are down, its crystals' places, the Gold its crystals paid this player so far, and once it is over, how (EOutcome;
-- -1 while it runs).
Meteor.Bar = {
	IsUp = false,
	-- Off a rock roof: a rain of crystals.
	IsRain = false,
	Meteors = 0,
	Landed = 0,
	Slots = {} :: { TSlot },
	OwnGold = 0,
	Outcome = -1,
}

local bar = Meteor.Bar
-- Each crystal's place on the panel, by its body.
local slotOf: { [number]: TSlot } = {}
-- Crystal-bearing meteors down whose crystal has not come, each with the meteorClock it is given up at.
local awaited: { [number]: number } = {}
-- Crystal-bearing meteors' craters, by meteor, until their crystal takes them.
local craters: { [number]: meteorFx.TCrater } = {}

-- The flat way (radians) the shower comes from.
local showerYaw = 0
local meteors: { [number]: TMeteor } = {}
local crystals: { [number]: TCrystal } = {}
local flashing: { TFlashing } = {}
-- Barren ids to let go of, each at an os.clock (BARREN_HOLD after its end).
local releaseAt: { [number]: number } = {}
local lastFrameAt = os.clock()
-- What it draws moves on this: real seconds at the match's scale, so a stopped match holds everything where it is.
local meteorClock = 0
local tooFarWord = 0
local random = Random.new()
-- Reused for one BulkMoveTo a frame.
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

-- This player's root, off their character entity: nil while it loads or once it is gone.
local function selfRoot(): BasePart?
	local entity = getCharacterEntityFromPlayer(LocalPlayer)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, name, at)
end

-- A looped Sound never fires Ended: dropping its loop destroys the Attachment PlayWorldNamed put it on.
local function dropHum(crystal: TCrystal)
	local hum = crystal.Hum
	if not hum then return end
	crystal.Hum = nil
	local host: Instance = hum.Sound.Parent or hum.Sound
	host:Destroy()
end

-- Its loop fading out over `seconds`.
local function stopHum(crystal: TCrystal, seconds: number)
	local hum = crystal.Hum
	if not hum or hum.FadeFrom then return end
	hum.FadeFrom = meteorClock
	hum.FadeSeconds = math.max(seconds, 1e-3)
end

-- Its loop from a random point of it, faded in at its middle.
local function startHum(crystal: TCrystal)
	dropHum(crystal)
	local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "CrystalHum", meteorPieces.MiddleOf(crystal.Drawn))
	if not sound then return end
	crystal.Hum = {
		Sound = sound,
		Volume = sound.Volume,
		StartedAt = meteorClock,
		FadeFrom = nil,
		FadeSeconds = 0,
		Written = 0,
		Speed = 1,
		IsNear = false,
		Near = nil,
	}
	sound.Volume = 0
	if sound.TimeLength > 0 then sound.TimePosition = random:NextNumber(0, sound.TimeLength) end
end

-- Which two hums are heard: the nearest to the camera, those heard so far kept until another is clearly nearer. One
-- fading out keeps what it had.
local function pickHums()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local from = camera.CFrame.Position
	local first: THum?, second: THum? = nil, nil
	local firstAt, secondAt = math.huge, math.huge
	for _, crystal in crystals do
		local hum = crystal.Hum
		if not hum or hum.FadeFrom then continue end
		local distance = (crystal.Drawn.Feet - from).Magnitude - (if hum.IsNear then Tune.HUM_LEAD else 0)
		hum.IsNear = false
		if distance < firstAt then
			second, secondAt = first, firstAt
			first, firstAt = hum, distance
		elseif distance < secondAt then
			second, secondAt = hum, distance
		end
	end
	if first then first.IsNear = true end
	if second then second.IsNear = true end
end

local function stepHum(crystal: TCrystal, dt: number)
	local hum = crystal.Hum
	if not hum then return end
	local fadeFrom = hum.FadeFrom
	local share = if fadeFrom
		then 1 - (meteorClock - fadeFrom) / hum.FadeSeconds
		else math.min((meteorClock - hum.StartedAt) / Tune.HUM_FADE_IN, 1)
	-- Only a fade out ends it: fading in, its first frame's share is 0 too.
	if fadeFrom and share <= 0 then
		dropHum(crystal)
		return
	end

	local goal = if hum.IsNear then 1 else 0
	local pass = dt / Tune.HUM_PASS
	local near = hum.Near or goal
	near += math.clamp(goal - near, -pass, pass)
	hum.Near = near
	local isHeard = near > 0
	if hum.Sound.Playing ~= isHeard then hum.Sound.Playing = isHeard end
	if not isHeard then return end

	local fuse = crystal.FuseShare * crystal.FuseShare
	local volume = hum.Volume * share * near * (1 + Tune.HUM_SWELL * fuse)
	local speed = 1 + Tune.HUM_RISE * fuse
	if volume ~= hum.Written then
		hum.Written = volume
		hum.Sound.Volume = volume
	end
	if speed ~= hum.Speed then
		hum.Speed = speed
		hum.Sound.PlaybackSpeed = speed
	end
end

-- A tick on each beat of its shine (a peak of its phase), higher over its fuse.
local function stepTick(crystal: TCrystal)
	local drawn = crystal.Drawn
	local beat = math.floor((drawn.Phase - math.pi / 2) / (2 * math.pi))
	local last = crystal.Beat
	crystal.Beat = beat
	if not last or beat <= last then return end
	local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "CrystalTick", meteorPieces.TopOf(drawn))
	if sound then
		sound.PlaybackSpeed *= 1 + Tune.TICK_RISE * crystal.FuseShare
	end
end

-- The view's answer to a blow at `at`: shaken by distance, and with `punch` a lens punch when near.
local function feel(at: Vector3, magnitude: number, seconds: number, punch: number?, punchSeconds: number?)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share > 0 then CameraController.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds) end
	if punch and punchSeconds and distance < Tune.PUNCH_NEAR then fovPunch.Punch(punch * share, punchSeconds) end
end

-- The way up meteor `id`'s path, out of the shower's side of the sky.
local function wayOf(id: number): Vector3
	local own = Random.new(id)
	local yaw = showerYaw + math.rad(own:NextNumber(-Tune.JITTER_YAW, Tune.JITTER_YAW))
	local elevation = math.rad(Tune.ELEVATION + own:NextNumber(-Tune.JITTER_ELEVATION, Tune.JITTER_ELEVATION))
	return Vector3.new(math.cos(yaw) * math.cos(elevation), math.sin(elevation), math.sin(yaw) * math.cos(elevation))
end

-- Loot out of a crystal at `at` for `taker` (already credited): its coins and Gems thrown to them (a step's Spill or
-- the bonus's Fountain), and to this player their figures.
local function payOut(at: Vector3, taker: Player, gold: number, gems: number, throw: CoinsController.TThrow)
	if gold > 0 then CoinsController.Throw(at, gold, false, throw, taker) end
	if gems > 0 then CoinsController.Throw(at, gems, true, throw, taker) end
	if taker ~= LocalPlayer then return end
	if gold > 0 then DamageNumbersController.ShowGold(at, gold) end
	if gems > 0 then DamageNumbersController.ShowGems(at + UP * Tune.GEMS_LIFT, gems) end
end

local function flashOut(warning: meteorFx.TWarning, at: Vector3, radius: number)
	meteorFx.WarningLanded(warning)
	table.insert(flashing, { Warning = warning, At = at, Radius = radius })
end

local function release(instanceId: number)
	releaseAt[instanceId] = os.clock() + Tune.BARREN_HOLD
end

-- The panel's places for `count` crystals, the first `mined` mined out and the next `burst` burst, the rest to come.
local function resetSlots(count: number, mined: number, burst: number)
	table.clear(bar.Slots)
	table.clear(slotOf)
	table.clear(awaited)
	table.clear(craters)
	for index = 1, math.max(count, mined + burst) do
		local slotState = if index <= mined
			then ESlot.Mined
			elseif index <= mined + burst then ESlot.Burst
			else ESlot.Sky
		bar.Slots[index] = { State = slotState, Fuse = if slotState == ESlot.Sky then 1 else 0, Stage = 0 }
	end
end

-- A crystal that will not come gives up the last place still in the sky, or with `isAll` every one (places are taken in
-- order, so the ones in the sky are the last).
local function dropSky(isAll: boolean)
	local slots = bar.Slots
	local count = #slots
	while count > 0 and slots[count].State == ESlot.Sky do
		slots[count] = nil
		count -= 1
		if not isAll then return end
	end
end

-- The place a crystal coming up takes: its own if it has one, else the first still in the sky (or a new one).
local function takeSlot(instanceId: number): TSlot
	local own = slotOf[instanceId]
	if own then return own end
	local slot: TSlot? = nil
	for _, free in bar.Slots do
		if free.State == ESlot.Sky then
			slot = free
			break
		end
	end
	local taken: TSlot = slot or { State = ESlot.Sky, Fuse = 1, Stage = 0 }
	if not slot then table.insert(bar.Slots, taken) end
	slotOf[instanceId] = taken

	return taken
end

local function dropMeteor(meteor: TMeteor)
	meteors[meteor.Id] = nil
	local warning = meteor.Warning
	if warning then meteorFx.FreeWarning(warning) end
	meteor.Warning = nil
	local rock = meteor.Rock
	if rock then meteorPieces.FreeRock(rock) end
	meteor.Rock = nil
	local carrier = meteor.Carrier
	if carrier then meteorFx.FreeCarrier(carrier) end
	meteor.Carrier = nil
	local drop = meteor.Drop
	if drop then crystalRain.Free(drop) end
	meteor.Drop = nil
end

-- A crystal's screen mark (EdgeMarkController), keyed by its body.
local function markKey(instanceId: number): string
	return `MeteorCrystal{instanceId}`
end

-- Its mark on the screen while it stands: over its top, ticking over its fuse's last seconds.
local function addMark(instanceId: number, crystal: TCrystal)
	EdgeMarkController.Add(markKey(instanceId), {
		Picture = EIcons.MeteorCrystal,
		Accent = Theme.Palette.Violet,
		ShowFrom = MARK_FROM,
		Height = MARK_HEIGHT,
		-- Once freed its pieces may be another's: the mark holds where it last pointed.
		Where = function(): Vector3?
			return if crystals[instanceId] == crystal then meteorPieces.TopOf(crystal.Drawn) else nil
		end,
		Alarm = function(): number?
			return crystal.BurstAt - TimeCore.GameClock
		end,
	})
end

local function forgetAll()
	for _, meteor in meteors do
		dropMeteor(meteor)
	end
	table.clear(meteors)
	for instanceId, crystal in crystals do
		local warning = crystal.Warning
		if warning then meteorFx.FreeWarning(warning) end
		dropHum(crystal)
		meteorPieces.FreeCrystal(crystal.Drawn)
		release(instanceId)
		EdgeMarkController.End(markKey(instanceId), "Gone")
		local crater = crystal.Crater
		if crater then meteorFx.EndCrater(crater, 0) end
	end
	table.clear(crystals)
	for _, crater in craters do
		meteorFx.EndCrater(crater, 0)
	end
	table.clear(craters)
end

-- ============================== A meteor

-- Down as this client draws it: its warning flashing out, its rock gone into its crater, the blow and the view's
-- answer (a crystal off the roof has its own of both).
local function land(meteor: TMeteor)
	if meteor.LandedAt then return end
	meteor.LandedAt = meteorClock
	local warning = meteor.Warning
	if warning then
		meteor.Warning = nil
		flashOut(warning, meteor.At, meteor.Radius)
	end
	local rock = meteor.Rock
	if rock then
		meteorPieces.BreakRock(rock, meteor.At)
		meteorPieces.FreeRock(rock)
	end
	meteor.Rock = nil
	local carrier = meteor.Carrier
	if carrier then meteorFx.Light(carrier, false, meteor.At + UP * 1.5) end

	bar.Landed = math.min(bar.Landed + 1, bar.Meteors)
	if meteor.HasCrystal then awaited[meteor.Id] = meteorClock + Tune.CRYSTAL_WAIT end
	local drop = meteor.Drop
	if drop then
		crystalRain.Land(drop, meteorClock)
		return
	end

	local hold = if meteor.HasCrystal then Tune.CRATER_CRYSTAL else Tune.CRATER_PLAIN
	local crater = meteorFx.Land(meteor.At, meteor.Radius, meteor.HasCrystal, hold)
	if meteor.HasCrystal then craters[meteor.Id] = crater end
	play("MeteorLand", meteor.At)
	feel(meteor.At, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_PUNCH, Tune.LAND_PUNCH_SECONDS)
end

-- One frame of a meteor's warning, `left` seconds before it lands: over its last WARN_SECONDS.
local function stepWarning(meteor: TMeteor, left: number, dt: number)
	if left <= 0 or left > meteor.WarnSeconds then return end
	local warning = meteor.Warning
	if not warning then
		warning = meteorFx.NewWarning(meteor.Radius)
		meteor.Warning = warning
	end
	local share = 1 - math.clamp(left / math.max(meteor.WarnSeconds, 1e-3), 0, 1)
	meteorFx.DrawWarning(warning :: meteorFx.TWarning, meteor.At, meteor.Radius, share, left, dt)
end

-- One frame of a crystal off the roof at `now`, its frames added after `count`. Returns the new count.
local function stepDrop(meteor: TMeteor, drop: crystalRain.TDrop, now: number, dt: number, count: number): number
	local left = meteor.LandsAt - now
	if not meteor.LandedAt then
		stepWarning(meteor, left, dt)
		if left <= 0 then land(meteor) end
	end
	local isOver
	count, isOver = crystalRain.Step(drop, left, meteorClock, dt, reusableParts, reusableFrames, count)
	if isOver then dropMeteor(meteor) end
	return count
end

-- One frame of a meteor at `now` (the game clock): its warning, its fall over its last moment, its landing, and once
-- down its smoke left to fade.
local function stepMeteor(meteor: TMeteor, now: number, dt: number)
	local landedAt = meteor.LandedAt
	if landedAt then
		if meteorClock - landedAt >= Tune.SMOKE_HOLD then dropMeteor(meteor) end
		return
	end

	local left = meteor.LandsAt - now
	stepWarning(meteor, left, dt)
	if left <= 0 then
		land(meteor)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local at = meteor.At + meteor.Way * Tune.FALL_LENGTH * (left / Tune.FALL_SHOWN)
	local fallen = Tune.FALL_SHOWN - left
	local share = fallen / Tune.FALL_SHOWN
	local rock, carrier = meteor.Rock, meteor.Carrier
	if rock and carrier then
		meteorPieces.PlaceRock(rock, at, meteorClock, fallen, share)
		carrier.Part.CFrame = CFrame.new(at)
		return
	end

	-- Let go: its rock and its fire, at the top of its path.
	local taken = meteorPieces.TakeRock(meteor.Id, meteor.HasCrystal, meteorFx.Folder())
	local lit = meteorFx.NewCarrier(taken.Color)
	meteor.Rock, meteor.Carrier = taken, lit
	meteorPieces.PlaceRock(taken, at, meteorClock, fallen, share)
	meteorFx.Light(lit, true, at)
	play("MeteorFall", meteor.At + meteor.Way * Tune.FALL_LENGTH * 0.3)
end

-- ============================== A crystal

-- Turned so it faces this client's camera from `at`, flat (its prisms' turns are its own).
local function facing(at: Vector3): CFrame
	local camera = Workspace.CurrentCamera
	local toward = if camera then camera.CFrame.Position else at - Vector3.zAxis
	local flat = Vector3.new(toward.X - at.X, 0, toward.Z - at.Z)
	if flat.Magnitude < 1e-3 then return CFrame.identity end
	return CFrame.lookAt(Vector3.zero, flat)
end

-- Its end (mined, burst or fizzled): its warning gone or flashed out, sinking away from `sinkAt`, its loop fading out
-- over `humFade`.
local function endCrystal(
	instanceId: number,
	crystal: TCrystal,
	isWarningFlashed: boolean,
	sinkAt: number,
	humFade: number
)
	crystal.IsDone = true
	stopHum(crystal, humFade)
	local warning = crystal.Warning
	crystal.Warning = nil
	if warning and isWarningFlashed then
		flashOut(warning, crystal.Drawn.Feet, Tune.BURST_RADIUS)
	elseif warning then
		meteorFx.FreeWarning(warning)
	end
	meteorPieces.Sink(crystal.Drawn, sinkAt)
	release(instanceId)
	-- Its crater sinks with it.
	local crater = crystal.Crater
	if not crater then return end
	crystal.Crater = nil
	meteorFx.EndCrater(crater, math.max(sinkAt - meteorClock, 0))
end

local function stepCrystal(instanceId: number, crystal: TCrystal, now: number, dt: number, count: number): number
	local drawn = crystal.Drawn
	local left = if crystal.IsDone then Tune.FUSE else crystal.BurstAt - now
	local isGone
	count, isGone = meteorPieces.Step(drawn, meteorClock, dt, left, Tune.FUSE, reusableParts, reusableFrames, count)
	if isGone then
		crystals[instanceId] = nil
		dropHum(crystal)
		meteorPieces.FreeCrystal(drawn)
		return count
	end
	if not crystal.IsDone then
		crystal.FuseShare = 1 - math.clamp(left / Tune.FUSE, 0, 1)
		local slot = slotOf[instanceId]
		if slot then slot.Fuse = 1 - crystal.FuseShare end
	end
	stepHum(crystal, dt)
	if crystal.IsDone then return count end

	local growFxAt = crystal.GrowFxAt
	if growFxAt and meteorClock >= growFxAt then
		crystal.GrowFxAt = nil
		meteorFx.Grow(drawn.Feet, meteorPieces.MiddleOf(drawn))
		play("CrystalGrow", drawn.Feet)
		startHum(crystal)
	end
	-- Its ticks count down until its fuse's cue takes over (none while it grows: its growing has its own).
	if not crystal.GrowFxAt and left > meteorPieces.WARN then stepTick(crystal) end

	-- Its last moment: its burst warned on the floor (the hitbox) and its rising cue.
	if left > meteorPieces.WARN then return count end
	local warning = crystal.Warning
	if not warning then
		local made = meteorFx.NewWarning(Tune.BURST_RADIUS)
		crystal.Warning = made
		warning = made
	end
	if not crystal.IsFuseHeard then
		crystal.IsFuseHeard = true
		play("CrystalFuse", drawn.Feet)
	end
	local share = 1 - math.clamp(left / meteorPieces.WARN, 0, 1)
	meteorFx.DrawWarning(warning :: meteorFx.TWarning, drawn.Feet, Tune.BURST_RADIUS, share, left, dt)

	return count
end

-- ============================== The frame

-- Once a frame from EventsController's step (PreRender).
function Meteor.Step()
	local real = os.clock()
	local dt = math.min(real - lastFrameAt, 1 / 15) * TimeCore.TimeScale
	lastFrameAt = real
	meteorClock += dt
	local now = TimeCore.GameClock

	for i = #flashing, 1, -1 do
		local item = flashing[i]
		if meteorFx.DrawWarning(item.Warning, item.At, item.Radius, 1, 0, dt) then continue end
		meteorFx.FreeWarning(item.Warning)
		table.remove(flashing, i)
	end

	table.clear(reusableParts)
	table.clear(reusableFrames)
	local count = 0
	for _, meteor in meteors do
		local drop = meteor.Drop
		if drop then
			count = stepDrop(meteor, drop, now, dt, count)
		else
			stepMeteor(meteor, now, dt)
		end
	end
	pickHums()
	for instanceId, crystal in crystals do
		count = stepCrystal(instanceId, crystal, now, dt, count)
	end
	if count > 0 then Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged) end

	-- A crystal-bearing meteor whose crystal never came, and once every meteor is down, every place still in the sky.
	for meteorId, at in awaited do
		if meteorClock < at then continue end
		awaited[meteorId] = nil
		dropSky(false)
	end
	if bar.IsUp and bar.Outcome < 0 and bar.Landed >= bar.Meteors and next(awaited) == nil then dropSky(true) end

	-- A crystal of that id made since cleared its release, so one still listed here is ending.
	for instanceId, at in releaseAt do
		if real < at then continue end
		releaseAt[instanceId] = nil
		targetHits.Barren[instanceId] = nil
	end

	meteorFx.Step(TimeCore.TimeScale)
	-- What the roof throws as a crystal tears out of it, and its holes cooling.
	if not bar.IsRain then return end
	crystalRain.Scale(TimeCore.TimeScale)
	boreFx.Step(TimeCore.TimeScale)
end

-- ============================== The server's word

crystalRain.OnCue = play
-- A fall of any length is the end of one take, whose end is the smash.
crystalRain.OnFall = function(riding: BasePart, seconds: number)
	local sound = SoundsCore.PlayNamedOnPart(SOUND_GROUP, "MapCrystalFall", riding)
	if sound then sound.TimePosition = math.max(Tune.FALL_SOUND - seconds, 0) end
end
crystalRain.OnFeel = function(at: Vector3, how: Vector3)
	local punch = if how.Z > 0 then how.Z else nil
	feel(at, how.X, how.Y, punch, if punch then how.Y * 0.7 else nil)
end

ServerNetworkEvents.MeteorStarted.On(
	function(yaw: number, count: number, crystalCount: number, landed: number, mined: number, burst: number)
		forgetAll()
		showerYaw = yaw
		bar.IsUp = true
		bar.IsRain = crystalRain.HasRoof()
		bar.Meteors = count
		bar.Landed = math.min(landed, count)
		resetSlots(crystalCount, mined, burst)
		bar.OwnGold = 0
		bar.Outcome = -1
		-- With the panel landing (a player who came in on it sees the panel, and hears its call with it).
		SoundsCore.PlayFlatNamed(SOUND_GROUP, "MeteorShower")
		Meteor.OnStarted:Fire()
	end
)

ServerNetworkEvents.MeteorFalling.On(
	function(id: number, at: Vector3, radius: number, seconds: number, hasCrystal: boolean)
		local old = meteors[id]
		if old then dropMeteor(old) end
		local isRain = crystalRain.HasRoof()
		meteors[id] = {
			Id = id,
			At = at,
			Radius = radius,
			LandsAt = TimeCore.GameClock + seconds,
			WarnSeconds = math.min(seconds, crystalRainTune.WARN_SECONDS),
			HasCrystal = hasCrystal,
			Way = wayOf(id),
			Warning = nil,
			Rock = nil,
			Carrier = nil,
			LandedAt = nil,
			Drop = if isRain
				then crystalRain.New(id, at, radius, seconds, meteorClock, if hasCrystal then facing(at) else nil)
				else nil,
		}
		-- One off the roof is heard growing.
		if seconds >= Tune.WARN_HEARD and not isRain then play("MeteorWarn", at) end
	end
)

ServerNetworkEvents.MeteorCrystal.On(
	function(
		instanceId: number,
		at: Vector3,
		meteorId: number,
		maxHealth: number,
		burstIn: number,
		stage: number,
		isGrown: boolean
	)
		local old = crystals[instanceId]
		if old then
			dropHum(old)
			meteorPieces.FreeCrystal(old.Drawn)
		end
		-- The server lands a meteor on its own clock: one this client has not drawn down yet lands now.
		local meteor = meteors[meteorId]
		local isJustDown = meteor ~= nil and meteor.LandedAt == nil
		if meteor then land(meteor) end
		-- The very crystal that came off the roof stands; one a player finds standing is of its colours.
		local drop = if meteor then meteor.Drop else nil
		local struck, struckCrater = nil, nil
		if drop then
			struck, struckCrater = crystalRain.Take(drop)
		end
		local paletteName = if crystalRain.HasRoof() then crystalRain.PALETTE else nil
		local drawn = struck
			or meteorPieces.NewCrystal(instanceId, meteorId, at, facing(at), maxHealth, nil, paletteName)
		if struck then
			struck.InstanceId, struck.MaxHealth, struck.Health = instanceId, math.max(maxHealth, 1), maxHealth
		end
		drawn.Model.Parent = meteorFx.Folder()
		meteorPieces.MineTo(drawn, stage, nil)
		targetHits.Barren[instanceId] = true
		releaseAt[instanceId] = nil

		local crystal: TCrystal = {
			Drawn = drawn,
			BurstAt = TimeCore.GameClock + burstIn,
			Crater = struckCrater or (if old then old.Crater else nil),
			Warning = nil,
			GrowFxAt = nil,
			HitFxAt = -math.huge,
			ReachAt = -math.huge,
			IsFuseHeard = false,
			IsDone = false,
			Hum = nil,
			FuseShare = 1 - math.clamp(burstIn / Tune.FUSE, 0, 1),
			Beat = nil,
		}
		crystals[instanceId] = crystal
		addMark(instanceId, crystal)
		local slot = takeSlot(instanceId)
		slot.State = ESlot.Standing
		slot.Fuse = 1 - crystal.FuseShare
		slot.Stage = stage
		if isGrown then
			meteorPieces.Show(drawn)
			startHum(crystal)
			return
		end

		awaited[meteorId] = nil
		if struck then
			startHum(crystal)
			return
		end
		crystal.Crater = craters[meteorId] or crystal.Crater
		craters[meteorId] = nil
		local growAt = meteorClock + (if isJustDown then Tune.GROW_DELAY else 0)
		meteorPieces.Grow(drawn, growAt)
		crystal.GrowFxAt = growAt + Tune.GROW_FX_DELAY
	end
)

ServerNetworkEvents.MeteorStep.On(function(instanceId: number, stage: number, taker: Player, gold: number, gems: number)
	local crystal = crystals[instanceId]
	if not crystal or crystal.IsDone then return end
	local drawn = crystal.Drawn
	local middle = meteorPieces.MiddleOf(drawn)
	meteorPieces.MineTo(drawn, stage, function(at: Vector3, color: Color3)
		meteorFx.BreakOff(drawn.Feet, at, color)
		middle = at
	end, meteorClock)
	play("CrystalStep", middle)
	EdgeMarkController.Hit(markKey(instanceId))
	feel(drawn.Feet, Tune.STEP_SHAKE, 0.2)
	local slot = slotOf[instanceId]
	if slot then slot.Stage = math.max(slot.Stage, stage) end
	if taker == LocalPlayer then
		bar.OwnGold += gold
	end

	payOut(middle, taker, gold, gems, "Spill")
end)

ServerNetworkEvents.MeteorMined.On(
	function(instanceId: number, at: Vector3, takers: { Player }, golds: { number }, gems: { number })
		local crystal = crystals[instanceId]
		local middle = if crystal then meteorPieces.MiddleOf(crystal.Drawn) else at + UP * 4
		if crystal and not crystal.IsDone then
			meteorPieces.Shatter(crystal.Drawn, meteorClock)
			endCrystal(instanceId, crystal, false, meteorClock + Tune.PEDESTAL_HOLD, Tune.HUM_FADE_OUT)
		end
		EdgeMarkController.End(markKey(instanceId), "Done")
		meteorFx.Mined(at, middle)
		play("CrystalMined", middle)
		feel(at, Tune.MINED_SHAKE, Tune.MINED_SHAKE_SECONDS)

		local slot = slotOf[instanceId]
		if slot then slot.State = ESlot.Mined end
		for i, taker in takers do
			local gold = golds[i] or 0
			payOut(middle, taker, gold, gems[i] or 0, "Fountain")
			if taker ~= LocalPlayer then continue end
			fovPunch.Punch(Tune.MINED_PUNCH, Tune.MINED_PUNCH_SECONDS)
			bar.OwnGold += gold
		end
	end
)

ServerNetworkEvents.MeteorBurst.On(function(instanceId: number, at: Vector3, radius: number)
	local crystal = crystals[instanceId]
	local middle = if crystal then meteorPieces.MiddleOf(crystal.Drawn) else at + UP * 4
	if crystal and not crystal.IsDone then
		meteorPieces.Shatter(crystal.Drawn, meteorClock)
		endCrystal(instanceId, crystal, true, meteorClock + Tune.BURST_HOLD, Tune.HUM_FADE_BURST)
	end
	EdgeMarkController.End(markKey(instanceId), "Lost")
	local slot = slotOf[instanceId]
	if slot then slot.State = ESlot.Burst end
	meteorFx.Burst(at, middle, radius)
	play("CrystalBurst", middle)
	feel(at, Tune.BURST_SHAKE, Tune.BURST_SHAKE_SECONDS, Tune.BURST_PUNCH, Tune.BURST_PUNCH_SECONDS)
end)

ServerNetworkEvents.MeteorTooFar.On(function(instanceId: number)
	local crystal = crystals[instanceId]
	if not crystal or crystal.IsDone then return end
	local drawn = crystal.Drawn
	tooFarWord = tooFarWord % #TOO_FAR_WORDS + 1
	DamageNumbersController.ShowWord(meteorPieces.TopOf(drawn), TOO_FAR_WORDS[tooFarWord])
	play("CrystalTooFar", drawn.Feet)
	local root = selfRoot()
	if not root then return end
	local from = root.Position
	meteorFx.Dud(drawn.Feet, CRYSTAL_SIZE, from, WeaponController.AimOnBody)
	if meteorClock - crystal.ReachAt < Tune.REACH_SECONDS then return end
	crystal.ReachAt = meteorClock
	meteorFx.Reach(drawn.Feet, from)
end)

ServerNetworkEvents.MeteorEnded.On(function(outcome: number, gold: number, gems: number)
	bar.Outcome = outcome
	bar.OwnGold = gold
	if outcome == EOutcome.Gone then
		forgetAll()
	elseif outcome == EOutcome.Sank then
		-- A boss came: its meteors burn up in the sky, its crystals fizzle into the floor.
		for _, meteor in meteors do
			if meteor.LandedAt then continue end
			local drop = meteor.Drop
			if drop then
				-- Its warning goes; its pieces fall where they were.
				local warning = meteor.Warning
				if warning then meteorFx.FreeWarning(warning) end
				meteor.Warning = nil
				meteor.LandedAt = meteorClock
				crystalRain.Fizzle(drop, meteorClock)
				continue
			end
			local rock = meteor.Rock
			if rock then meteorFx.BurnUp(rock.Root.Position) end
			dropMeteor(meteor)
		end
		local first: Vector3? = nil
		for instanceId, crystal in crystals do
			if crystal.IsDone then continue end
			meteorFx.Fizzle(meteorPieces.MiddleOf(crystal.Drawn))
			endCrystal(instanceId, crystal, false, meteorClock, Tune.HUM_FADE_FIZZLE)
			EdgeMarkController.End(markKey(instanceId), "Gone")
			first = first or crystal.Drawn.Feet
		end
		if first then play("CrystalFizzle", first) end
	end
	Meteor.OnEnded:Fire(outcome, gold, gems)
end)

targetHits.Damaged:Connect(function(bodyId: number, _, damage: number, chest: Vector3)
	local crystal = crystals[bodyId]
	local camera = Workspace.CurrentCamera
	if not crystal or crystal.IsDone or not camera then return end
	local drawn = crystal.Drawn
	meteorPieces.Strike(drawn, damage, chest, camera.CFrame.Position)
	if meteorClock - crystal.HitFxAt < Tune.HIT_FX_SECONDS then return end
	crystal.HitFxAt = meteorClock
	local top = meteorPieces.TopOf(drawn)
	local hit = Vector3.new(chest.X, math.min(chest.Y, top.Y - 0.5), chest.Z)
	meteorFx.Hit(drawn.Feet, hit + Vector3.new(random:NextNumber(-0.8, 0.8), 0, random:NextNumber(-0.8, 0.8)))
end)

return Meteor
