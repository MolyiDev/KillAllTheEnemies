--!nonstrict
-- The upgrade pod as this client draws it (UpgradePickController feeds it the server's word, and
-- `Assets/effects/upgradepod` films it through this module): its gold landing zone, its fall from orbit on fire
-- punching shock rings through the air, its landing in the meteor's blast and crater (meteorFx), settling, steaming and
-- cooling, its power coming on strip by strip, its doors slamming down into ramps and this player's own three upgrades,
-- each in the trader's vase (upgradeVase), and the reroll die coming out of its bays, sinking and rising again for the
-- next hand, spinning for a redeal, the marker over it, and its shutting and lift-off on its fire. The vases come out
-- dark and light up one after another, the rarest last, each one's name slamming in over it; what an upgrade does is in
-- the tip over the vase its prompt is up on (nearTip), as at the trader's stall. Pressed, a vase crouches and shakes;
-- taken, it opens as the stall's does (vaseOpen): its cap blown off, the upgrade up and out into its taker (upgradeFx;
-- a teammate's flies as an orb), and the cap down on the next hand's in it, which lights up as it shuts. Its prompts
-- are made here; what pressing one does is the controller's. Each vase out turns on a spring toward this player (so the
-- ones to the sides are read too) and pops toward them when its prompt is up. While it is hot its upgrades show one
-- rarity higher (UpgradesCore.RarityAt), as the server gives them, and it shows: flames up its corners, its glow on the
-- floor, a warmed hull, embers and flames off each vase, a tick and flare on each of its last seconds, and as it cools
-- each vase doused in turn. On a map with a rock roof (bore) it drills: in through the roof straight down, and away
-- through the floor, which closes over it.
--
-- What the world round it does (the camera, the pad, the prompts' look, the bodies it flies to) comes through Context,
-- which the controller fills and a film fakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local bore = require(script.Parent.bore)
local boreFx = require(script.Parent.boreFx)
local clearWords = require(script.Parent.clearWords)
local fallLean = require(script.Parent.fallLean)
local meteorFx = require(script.Parent.meteorFx)
local nearTip = require(script.Parent.nearTip)
local padPrompt = require(script.Parent.padPrompt)
local skyExit = require(script.Parent.skyExit)
local upgradeFx = require(script.Parent.upgradeFx)
local upgradePodFx = require(script.Parent.upgradePodFx)
local upgradePodPieces = require(script.Parent.upgradePodPieces)
local upgradeVase = require(script.Parent.upgradeVase)
local vaseOpen = require(script.Parent.vaseOpen)
local diceFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.diceFx)
local domeFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.domeFx)
local springStep = require(script.Parent.Parent.Parent.GlobalClient.Utils.springStep)
local uiSounds = require(script.Parent.Parent.Parent.GlobalClient.Utils.uiSounds)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local NetworkTypes = require(ReplicatedStorage.Types.NetworkTypes)

local UPGRADES = DataCore.Upgrades.ById
local RARITIES = Theme.RaritiesByNumber

local source = vide.source

local upgradePodShow = {}

local UP = Vector3.yAxis
local FACES = upgradePodPieces.FACES
local DIE_FACE = upgradePodPieces.DIE_FACE
local CARD_FACES = UpgradesCore.HAND_SIZE

local Tune = table.freeze({
	-- It is seen falling for the last FALL_SHOWN seconds before it lands, down FALL_LENGTH studs of sky at ELEVATION
	-- degrees from behind its reroll face, turning SPIN of a turn about itself on the way (ending square to its yaw),
	-- punching a shock ring every SHOCK_EVERY seconds. Steady: a thing from orbit does not ease.
	FALL_SHOWN = 2.4,
	FALL_LENGTH = 340,
	ELEVATION = 48,
	SPIN = 0.6,
	SHOCK_EVERY = 0.15,
	-- Its heat shield's underside, this far under its foot (export_pod/manifest.json's Shield): its fire burns over it.
	SHIELD_UNDER = 2.1,
	-- Its landing zone's radius on the floor, the meteor's landing at LAND_RADIUS (its slam, fireball and crater) and
	-- the crater standing CRATER_HOLD seconds.
	ZONE_RADIUS = 7,
	LAND_RADIUS = 11,
	CRATER_HOLD = 14,
	-- It drives SINK studs into the floor and springs back up, rocking ROCK rad as it settles, still after
	-- SETTLE_SECONDS (its spring is then under a thousandth of a stud: nothing more is written).
	SINK = 1.6,
	SETTLE_SECONDS = 1.5,
	SETTLE_RATE = 7,
	SETTLE_FREQUENCY = 11,
	ROCK = 0.07,
	-- The view's answer to its landing, within SHAKE_REACH studs, full within SHAKE_NEAR; a lens punch within
	-- PUNCH_NEAR.
	LAND_SHAKE = 2.4,
	LAND_SHAKE_SECONDS = 0.7,
	LAND_PUNCH = 5,
	LAND_PUNCH_SECONDS = 0.4,
	SHAKE_NEAR = 18,
	SHAKE_REACH = 150,
	SHAKE_ROUGHNESS = 0.4,
	PUNCH_NEAR = 45,
	-- Its power: a level of its strips every POWER_STEP seconds from POWER_FROM after it lands, full (the flash, the
	-- ring, the beacon popping up on a spring and the dome rising) at POWER_FULL (UpgradesCore.POD_DOME_SECONDS).
	POWER_FROM = 0.55,
	POWER_STEP = 0.17,
	POWER_FULL = UpgradesCore.POD_DOME_SECONDS,
	-- Its beacon pops up on a damped spring (film.py's curve), still after BEACON_SETTLE.
	BEACON_HZ = 3.2,
	BEACON_DAMP = 0.38,
	BEACON_SETTLE = 1.6,
	-- Its doors fall open DOOR_EARLY before the server opens it (so the first card is up as picks open), one after
	-- another DOOR_STAGGER apart, each taking DOOR_FALL to slam down and bouncing BOUNCE of the way back. Shut over
	-- CLOSE_SECONDS.
	DOOR_EARLY = 0.5,
	DOOR_STAGGER = 0.1,
	DOOR_FALL = 0.34,
	BOUNCE = 0.07,
	CLOSE_SECONDS = 0.32,
	-- An item comes up RISE_AFTER its door is down on a spring (RISE_RATE, RISE_FREQUENCY: a little overshoot), a vase
	-- from RISE_FROM of its size, sweeping RISE_SWEEP rad round into place and drawn out by RISE_STRETCH of its speed
	-- (shares out a second), and sinks back over SINK_SECONDS when it is swapped or done.
	RISE_AFTER = 0.06,
	RISE_FROM = 0.5,
	RISE_SWEEP = 1.7 * math.pi,
	RISE_STRETCH = 0.022,
	STRETCH_MOST = 0.2,
	RISE_RATE = 6,
	RISE_FREQUENCY = 9,
	SINK_SECONDS = 0.16,
	-- The vases of a hand light LIT_AFTER the last of them started out, the commonest first, each LIT_EVERY after the one
	-- before: its light comes on over LIT_SECONDS, it jumps (KICK_LIT) and its upgrade swells from LIT_FROM of its size.
	LIT_AFTER = 0.2,
	LIT_EVERY = 0.11,
	LIT_SECONDS = 0.1,
	LIT_FROM = 0.55,
	LIT_SWELL = 0.3,
	-- Out, a vase bobs BOB studs at BOB_RATE rad a second (each a beat apart) and the die turns DIE_RATE rad a second.
	-- The upgrade in it sways SWAY rad either way of its front at SWAY_RATE, never turning its back or its edge; looked
	-- at (its prompt up) it faces its player, LOOK_GROW bigger.
	BOB = 0.16,
	BOB_RATE = 2.2,
	SWAY = math.rad(34),
	SWAY_RATE = 1.3,
	LOOK_GROW = 0.14,
	DIE_RATE = 1.1,
	-- Its size's own spring (KICK_HZ, KICK_DAMP): a kick of it is a share of its size a second, taller and thinner first.
	-- Each of the heat's last ticks (flashing it TICK_FLASH) and each reel stop kick it too.
	KICK_HZ = 4.2,
	KICK_DAMP = 0.32,
	KICK_LIT = 5,
	KICK_TICK = 2.2,
	TICK_FLASH = 0.6,
	KICK_REEL = -5.5,
	-- Pressed, it crouches PRESS of its height (PRESS_ASKED once the pick is asked, until the answer) and shakes
	-- PRESS_SHAKE studs, its upgrade turning faster and faster (PRESS_SPIN rad a second) and its light rising PRESS_FLASH.
	PRESS_RATE = 14,
	PRESS = 0.14,
	PRESS_ASKED = 1.5,
	PRESS_SHAKE = 0.07,
	PRESS_SPIN = 16,
	PRESS_FLASH = 0.45,
	-- A redeal: each vase spins SPIN_TURNS turns over SPIN_SECONDS, SPIN_STAGGER after the last, another upgrade in its
	-- gold glass each half turn as a reel shows them, drawn out SPIN_STRETCH, stopping on its new one on its last turn; the
	-- die tumbles with it.
	SPIN_TURNS = 3,
	SPIN_SECONDS = 0.7,
	SPIN_STAGGER = 0.1,
	SPIN_STRETCH = 0.12,
	-- Taken, it opens (vaseOpen): shut on the next upgrade, it is the pod's to move again SHUT_HOLD later (its cap still by
	-- then); with none coming its cap snaps shut and it sinks at once, as the others of its hand did.
	SHUT_HOLD = 0.5,
	-- It lands this far over its taker's root (the chest).
	TARGET_UP = 0.5,
	-- A teammate's upgrade (and one the server picked) flies as an orb over FLY_SECONDS on an arc FLY_ARC studs high.
	FLY_SECONDS = 0.42,
	FLY_ARC = 5,
	-- A pick asked and not answered this long is let go (the prompt comes back).
	ASK_TIMEOUT = 2,
	-- A vase's flash fades over FLASH_SECONDS.
	FLASH_SECONDS = 0.35,
	-- Its name over its jewel in the world's letters (NAME_TEXT px in a box NAME_BOX): NAME_STUDS tall, drawn at least
	-- NAME_LEAST and at most NAME_MOST of their px size in NAME_STEP steps, gone past NAME_FAR studs and while the tip
	-- stands there, or a nearer vase's name or the HUD covers it (clearWords).
	NAME_TEXT = 36,
	NAME_BOX = Vector2.new(420, 90),
	NAME_UP = 0.5,
	NAME_STUDS = 0.7,
	NAME_LEAST = 0.55,
	NAME_MOST = 1.25,
	NAME_STEP = 0.05,
	NAME_FAR = 90,
	-- Drawn on top of everything (its own light stands in it), so gone with its vase behind the pod: the way to it from
	-- the camera passing this near the pod's middle.
	NAME_BEHIND = 3.4,
	-- The tip stands over the vase as it stands popped toward its player: moved once that is this far from where it is.
	TIP_STEP = 0.5,
	-- Shut, it lifts off LIFT_DELAY after its doors start to close, climbing at LIFT_ACCEL studs a second a second,
	-- and leaves after LIFT_SECONDS (skyExit: gone if out of sight, else shrunk into the sky).
	LIFT_DELAY = 0.45,
	LIFT_ACCEL = 60,
	LIFT_SECONDS = 2.4,
	-- Through a rock roof (dropPodShow's BORE_*): shown from BORE_SHOWN before it is down, its body shuddering as the rock
	-- holds it, its drill running down over BORE_STOP once it stands. BORE_BODY is how it is built, BORE_RADIUS its cutter's.
	BORE_SHOWN = UpgradesCore.POD_FALL_SECONDS,
	BORE_BODY = table.freeze({ Under = 8.6, Top = 14.7 }),
	BORE_RADIUS = 5.9,
	BORE_SHAKE = 0.14,
	BORE_TWIST = 0.04,
	BORE_STOP = 0.9,
	BORE_HULL = 0.5,
	BORE_IN_LEAD = 0.65,
	-- A player standing where it lands is put this far out of its middle (its body is solid).
	CLEAR_OUT = 6.5,
	-- Its prompts: within this reach of a vase's point, 7.5 studs out of its middle (a little short of the server's
	-- UpgradesCore.POD_REACH: raise both), held this long. Under 11, the vase stood at is the only one in reach.
	PROMPT_REACH = 10,
	PROMPT_HOLD = 0.25,
	-- A vase's plate stands this far under its prompt's point.
	PROMPT_AROUND = 0.2,
	-- Its standing loop (PodHum) fades in over HUM_FADE_IN when power turns on and out over HUM_FADE_OUT on lift-off.
	HUM_FADE_IN = 0.5,
	HUM_FADE_OUT = 0.45,
	-- A vase out turns toward this player on a spring (TURN_HZ, TURN_DAMP: a little overshoot), at most TURN_MAX rad,
	-- less as they go round behind it (full to TURN_FADE_FROM off its face, none past TURN_FADE_TO), sliding SLIDE studs
	-- toward them and PUSH out from the pod as it turns, clear of the corner fins.
	TURN_MAX = math.rad(58),
	TURN_FADE_FROM = math.rad(135),
	TURN_FADE_TO = math.rad(170),
	TURN_HZ = 1.4,
	TURN_DAMP = 0.55,
	SLIDE = 0.8,
	PUSH = 0.6,
	-- Its prompt up, it pops POP_OUT studs toward its player and POP_UP up, on a springier spring.
	POP_HZ = 2.6,
	POP_DAMP = 0.4,
	POP_OUT = 0.75,
	POP_UP = 0.25,
	-- Its heat's last HOT_TICKS seconds each tick and flare, the tick rising TICK_RISE a second.
	HOT_TICKS = 3,
	-- A vase burns at this much of its fire at the least, until it is doused.
	VASE_HEAT = 0.5,
	TICK_RISE = 0.15,
	-- Cooling, each vase is doused QUENCH_STAGGER after the last: it drops QUENCH_DIP studs, droops QUENCH_TIP rad and
	-- shudders QUENCH_SHAKE studs, settling over QUENCH_SECONDS.
	QUENCH_STAGGER = 0.09,
	QUENCH_DIP = 0.55,
	QUENCH_TIP = 0.22,
	QUENCH_SHAKE = 0.12,
	QUENCH_FREQUENCY = 13,
	QUENCH_DECAY = 6,
	QUENCH_SECONDS = 0.8,
	-- One thing its vases do, done twice within this (two go back in, and come up, in one frame), is heard once.
	SOUND_GAP = 0.05,
	-- A press let go before it is through takes its sound with it over this long.
	PRESS_FADE = 0.08,
})

-- How far a redeal's spin has turned (rad) as its back is to the eye on its last turn.
local SPIN_SWAP = (Tune.SPIN_TURNS - 0.5) * 2 * math.pi
-- The beacon spring's decay rate, its damped angular frequency and its sine's weight.
local BEACON_DECAY = Tune.BEACON_DAMP * 2 * math.pi * Tune.BEACON_HZ
local BEACON_RING = 2 * math.pi * Tune.BEACON_HZ * math.sqrt(1 - Tune.BEACON_DAMP * Tune.BEACON_DAMP)
local BEACON_SINE = BEACON_DECAY / BEACON_RING
-- The turn's, the pop's and the size's springs, radians a second.
local TURN_OMEGA = 2 * math.pi * Tune.TURN_HZ
local POP_OMEGA = 2 * math.pi * Tune.POP_HZ
local KICK_OMEGA = 2 * math.pi * Tune.KICK_HZ

-- Its cues under Sounds.Events (PodWarn, PodFall, PodLand, PodCharge, PodPowerOn, PodHum, PodUnlatch, PodDoorSlam,
-- PodCardFly, PodCool, PodDoorClose, PodLiftOff), its vases' own (vaseSound: PodVase<what>), the rarity's reveal
-- (uiSounds), a vase's opening (StallController/Cues) and the body's level-up (Upgrades).
local EVENT_SOUNDS = "Events"
local BODY_SOUNDS = "Upgrades"
-- An upgrade this rare stands a light up out of its vase's jewel.
local LIGHT_RARITY = ERarities.Rare
-- Its tip's owner (nearTip).
local TIP = "UpgradePod"

type THand = NetworkTypes.Server_Upgrades_Hand
type TCard = UpgradesCore.TCard
-- What stands on a face but the die's: its vase, what it throws and its name over it.
type THeld = {
	Vase: upgradeVase.TVase,
	Fx: upgradePodFx.TVaseFx,
	Item: BasePart,
	NameGui: BillboardGui,
	NameWords: WorldWords.TWords,
	NameScale: UIScale,
	NameShare: number,
	NameClear: clearWords.TWords,
	IsNamed: boolean,
	Accent: Color3?,
}
-- A vase opened by a pick: the stall's opening of it, its order (whose Fresh is the next hand's upgrade, once it is
-- dealt) and whether it has shut on it and lit.
type TOpening = { Vase: vaseOpen.TVase, Order: vaseOpen.TOrder, HasLit: boolean }

-- A face as drawn: its card (nil on the die's face and an empty one), its door and its item's motions, each a clock
-- on podClock (nil when not running).
export type TFace = {
	Index: number,
	-- Nil on the die's, and until the pod is made.
	Held: THeld?,
	Opening: TOpening?,
	-- On its way back in with nothing in it.
	IsEmpty: boolean,
	Prompt: ProximityPrompt,
	Card: TCard?,
	-- The card to show once its item is back in its bay or half spun (a redeal, the next hand).
	Pending: TCard?,
	HasPending: boolean,
	DoorOpenAt: number?,
	DoorCloseAt: number?,
	DoorFrom: number,
	IsSlammed: boolean,
	RiseAt: number?,
	SinkAt: number?,
	SpinAt: number?,
	-- The half turns its reel has shown an upgrade for.
	Reeled: number,
	IsUp: boolean,
	-- The rarity it shows, its place in its hand by rarity (0 lights first), when it lit (nil: dark), and its flash.
	Rarity: number,
	Rank: number,
	LitAt: number?,
	Flash: number,
	-- The share out it stood at, for a sink from where it is, and the one it was last drawn at.
	Out: number,
	LastOut: number,
	-- Its turn toward this player (rad), the pop of its prompt being up (0 to 1) and its size's kick, each with its
	-- spring's speed; how far it is pressed, and how far the upgrade in it has turned beyond its sway.
	Turn: number,
	TurnSpeed: number,
	Pop: number,
	PopSpeed: number,
	Kick: number,
	KickSpeed: number,
	Press: number,
	Wind: number,
	-- How the upgrade in it was last turned (rad).
	Yaw: number,
	IsHovered: boolean,
	IsPressed: boolean,
	-- When it is doused as its pod cools (podClock), and whether it has been.
	QuenchAt: number?,
	IsQuenched: boolean,
}

-- An orb on its way to its taker (nil: this player).
type TFlight = { Orb: upgradePodFx.TOrb, From: Vector3, Player: Player?, At: number, Rarity: number, Color: Color3 }

-- Its standing loop (PodHum): the looped Sound PlayWorldNamed put on an Attachment at its middle, its bank Volume,
-- the podClock it started at, once fading out when that began, and the Volume last written.
type THum = {
	Sound: Sound,
	Volume: number,
	StartedAt: number,
	FadeFrom: number?,
	Written: number,
}

-- A pod that drills: its way in, the rock over it and the floor under it, and what has happened of it.
type TBore = {
	Plan: bore.TPlan,
	Runner: boreFx.TRunner,
	RoofColor: Color3?,
	FloorColor: Color3,
	IsInHeard: boolean,
	HasBroken: boolean,
	IsThrough: boolean,
	HasBitten: boolean,
	HasDived: boolean,
	IsUnder: boolean,
}

type TShown = {
	-- Nil under an open sky.
	Bore: TBore?,
	At: Vector3,
	Yaw: number,
	LandsAt: number,
	-- Game seconds from its landing to this player's picks cooling (their walk to it counted) and to the rest being
	-- picked, as the server said.
	HotSeconds: number,
	Seconds: number,
	Way: Vector3,
	-- Leaned along its fall (fallLean).
	Lean: CFrame,
	IsLanded: boolean,
	LandedAt: number,
	ShockAt: number,
	IsFallHeard: boolean,
	Warning: upgradePodFx.TWarning?,
	Carrier: meteorFx.TCarrier?,
	CarrierOffAt: number?,
	Lit: number,
	IsPowered: boolean,
	PoweredAt: number?,
	Dome: domeFx.TDome?,
	Hum: THum?,
	IsHot: boolean,
	-- The whole seconds of heat left at its last tick.
	HotTick: number,
	-- Its runner's frame once down: at its foot, square to its faces (so its roof vents stand over its hoods).
	FootFrame: CFrame,
	-- podClock it was told to go, whether its lift-off has begun, its leaving once its climb is over and whether that
	-- is done.
	GoneAt: number?,
	IsLifting: boolean,
	Exit: skyExit.TExit?,
	IsAway: boolean,
}

local pod: upgradePodPieces.TPod? = nil
local runner: upgradePodFx.TRunner? = nil
local shown: TShown? = nil
local faces: { TFace } = {}
local flights: { TFlight } = {}
-- The vases opened, stepped until the last of what each threw is gone.
local openings: { vaseOpen.TVase } = {}
-- This player's hand at the pod, the face a pick was asked at and when (os.clock).
local hand: THand? = nil
local askedFace: number? = nil
local askedAt = 0
-- When the first of a hand's vases may light (podClock): moved on as each one starts out.
local litFrom = 0
-- What the tip says and where: the face, its rarity and whether it was hot, as last set (face 0: none).
local tipFace, tipRarity, tipIsHot = 0, 0, false
local tipCard: TCard? = nil
local tipAt = Vector3.zero
-- A match-scaled clock for its own motions, and the frame's step on it.
local podClock = 0
local frameDt = 0
-- When each thing its vases do was last heard (podClock), and the sound of the press on, from its face.
local vaseHeardAt: { [string]: number } = {}
local pressHeard: { Sound: Sound, Index: number, Volume: number, FadeFrom: number? }? = nil
-- Where the strips' sparks fly as a level lights, refilled each time.
local reusableSpots: { Vector3 } = {}
local random = Random.new()

-- What the world round it does, filled by its owner: the camera's shake and lens punch, the pad's rumble, a prompt drawn
-- in the house look by name with a picture (an EIcons name) in its place (WorldPrompt.TPlacement), and the root of a
-- player's body (nil: this player's).
upgradePodShow.Context = {
	Shake = function(_magnitude: number, _roughness: number, _seconds: number) end,
	Punch = function(_degrees: number, _seconds: number) end,
	Rumble = function(_amplitude: number, _seconds: number) end,
	DrawPrompt = function(_name: string, _picture: string?, _placement: any?) end,
	RootOf = function(_player: Player?): BasePart?
		return nil
	end,
}
local Context = upgradePodShow.Context

-- Its marker over it: what it hangs on, the hands it holds for this player, the seconds hot or left, and the punch of
-- each of the heat's last seconds (1 as one goes, falling to 0 by the next).
upgradePodShow.Marker = {
	Adornee = source(nil :: BasePart?),
	Owed = source(0),
	IsHot = source(false),
	Seconds = source(0),
	Punch = source(0),
}
local marker = upgradePodShow.Marker

-- The faces as drawn, each with its prompt.
upgradePodShow.Faces = faces

local function play(group: string, name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(group, name, at)
end

-- What face `index`'s vase does (Assets/sounds/Review/PodVases), `step` (1 to 3) of a run of them, each its own pitch.
local function vaseSound(what: string, index: number, step: number?): Sound?
	local made = pod
	if not made or podClock - (vaseHeardAt[what] or -math.huge) < Tune.SOUND_GAP then return nil end
	vaseHeardAt[what] = podClock
	local _, middle = upgradePodPieces.FaceAt(made, index)
	local _, sound = SoundsCore.PlayWorldNamed(EVENT_SOUNDS, `PodVase{what}{step or ""}`, middle)
	return sound
end

-- The press's sound stopped where it is (what it hangs on is gone already if it has ended).
local function dropPressSound()
	local heard = pressHeard
	if not heard then return end
	pressHeard = nil
	local host: Instance = heard.Sound.Parent or heard.Sound
	host:Destroy()
end

-- The press's sound, gone with the press when it is let go unasked.
local function stepPressSound()
	local heard = pressHeard
	if not heard then return end
	local face = faces[heard.Index]
	if not heard.FadeFrom then
		if face.IsPressed or face.Opening or askedFace == heard.Index then return end
		heard.FadeFrom = podClock
	end
	local share = 1 - (podClock - heard.FadeFrom :: number) / Tune.PRESS_FADE
	if share <= 0 then
		dropPressSound()
		return
	end
	heard.Sound.Volume = heard.Volume * share
end

-- A looped Sound never fires Ended: dropping its loop destroys the Attachment PlayWorldNamed put it on.
local function dropHum(current: TShown)
	local hum = current.Hum
	if not hum then return end
	current.Hum = nil
	local host: Instance = hum.Sound.Parent or hum.Sound
	host:Destroy()
end

local function stopHum(current: TShown)
	local hum = current.Hum
	if not hum or hum.FadeFrom then return end
	hum.FadeFrom = podClock
end

local function startHum(current: TShown)
	dropHum(current)
	local _, sound = SoundsCore.PlayWorldNamed(EVENT_SOUNDS, "PodHum", current.At + UP * 4)
	if not sound then return end
	current.Hum = {
		Sound = sound,
		Volume = sound.Volume,
		StartedAt = podClock,
		FadeFrom = nil,
		Written = 0,
	}
	sound.Volume = 0
	if sound.TimeLength > 0 then sound.TimePosition = random:NextNumber(0, sound.TimeLength) end
end

local function stepHum(current: TShown)
	local hum = current.Hum
	if not hum then return end
	local fadeFrom = hum.FadeFrom
	local share = if fadeFrom
		then 1 - (podClock - fadeFrom) / Tune.HUM_FADE_OUT
		else math.min((podClock - hum.StartedAt) / Tune.HUM_FADE_IN, 1)
	-- Only a fade out ends it: fading in, its first frame's share is 0 too.
	if fadeFrom and share <= 0 then
		dropHum(current)
		return
	end

	local volume = hum.Volume * share
	if volume ~= hum.Written then
		hum.Written = volume
		hum.Sound.Volume = volume
	end
end

-- The view's answer to something at `at`, by how near the camera is.
local function feel(at: Vector3, magnitude: number, seconds: number, punch: number, punchSeconds: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share > 0 then Context.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds) end
	if distance >= Tune.PUNCH_NEAR then return end
	Context.Punch(punch * share, punchSeconds)
	Context.Rumble(0.6 * share, 0.25)
end

-- How long the pod has been down (game seconds; negative while it falls).
local function ageOf(current: TShown): number
	return TimeCore.GameClock - current.LandsAt
end

-- The rarity `card` shows and gives now.
local function rarityOf(current: TShown?, card: TCard): number
	return if current then UpgradesCore.RarityAt(card.Rarity, ageOf(current), current.HotSeconds) else card.Rarity
end

-- The face of the hand's rarest card, the first of several: the one whose reveal is heard, as three would pile up.
local function rarestFace(current: TShown?): number
	local rarest, best = 0, 0
	if not hand then return rarest end
	for index, card in hand.Cards do
		local rarity = rarityOf(current, card)
		if rarity > best then
			rarest, best = index, rarity
		end
	end
	return rarest
end

-- ============================== Faces

-- What a rarity is drawn in.
local function colorOf(rarity: number): Color3
	return RARITIES[rarity].Accent
end

-- Face `index`'s place in this player's hand by rarity, 0 the commonest (its vase lights first).
local function rankOf(index: number, card: TCard): number
	local rank = 0
	if not hand then return rank end
	for other, one in hand.Cards do
		if one.Rarity < card.Rarity or (one.Rarity == card.Rarity and other < index) then
			rank += 1
		end
	end
	return rank
end

-- Puts `card` (or none) in face `face`'s vase, dark.
local function writeFace(face: TFace, card: TCard?)
	face.Card = card
	face.IsEmpty = false
	face.LitAt = nil
	face.Flash = 0
	local held = face.Held
	if not held or not card then return end
	face.Rarity = rarityOf(shown, card)
	face.Rank = rankOf(face.Index, card)
	upgradeVase.Hold(held.Vase, card.Id)
	local upgrade = UPGRADES[card.Id]
	face.Prompt.ObjectText = if upgrade then string.upper(upgrade.Name) else ""
end

-- The reroll's price on its prompt.
local function writeReroll()
	faces[DIE_FACE].Prompt.ObjectText = if hand then tostring(hand.RerollPrice) else ""
end

-- Face `face`'s name over its vase in its rarity.
local function writeName(face: TFace)
	local held, card = face.Held, face.Card
	if not held or not card then return end
	local upgrade = UPGRADES[card.Id]
	if upgrade then held.NameWords.Set(string.upper(upgrade.Name)) end
	local accent = colorOf(face.Rarity)
	if held.Accent == accent then return end
	held.Accent = accent
	held.NameWords.Accent(accent)
end

-- Its vase lights up in its rarity, with a jump, heard a step higher for each of its hand that stands lit.
local function lightUp(face: TFace)
	local held = face.Held
	if not held or not face.Card then return end
	face.LitAt = podClock
	face.Flash = 1
	face.KickSpeed += Tune.KICK_LIT
	upgradePodFx.VaseLit(held.Fx, colorOf(face.Rarity), face.Rarity)
	writeName(face)
	local lit = 0
	for index = 1, CARD_FACES do
		local other = faces[index]
		if other.LitAt and not other.SinkAt and not other.HasPending then
			lit += 1
		end
	end
	vaseSound("Light", face.Index, math.max(lit, 1))
end

-- Face `face`'s item starts back into its bay.
local function putBack(face: TFace)
	if face.SinkAt then return end
	face.SinkAt = podClock
	if face.IsUp and face.Index ~= DIE_FACE then vaseSound("Sink", face.Index) end
end

-- How the upgrade in face `face`'s vase stands to its front as it sways (rad).
local function swayOf(face: TFace): number
	return Tune.SWAY * math.sin(podClock * Tune.SWAY_RATE + face.Index * 2.1) * (1 - math.clamp(face.Pop, 0, 1))
end

-- `card` in face `face`'s open jar, its lamps out: its rarity is told as the cap shuts on it.
local function refill(face: TFace, opening: TOpening, card: TCard): BasePart
	local held = face.Held :: THeld
	writeFace(face, card)
	local body = upgradeVase.Free(held.Vase, upgradePodFx.Folder()) :: BasePart
	opening.Vase.Tint = upgradeVase.DARK
	vaseSound("Refill", face.Index)
	return body
end

-- Face `face`'s vase is the pod's own again, as the stall's opening left it: shut on what is in it.
local function endOpening(face: TFace)
	local held, opening = face.Held, face.Opening
	if not held or not opening then return end
	face.Opening = nil
	local vase = opening.Vase
	-- What is in it turns on from where it stands.
	face.Wind = vase.Turn - swayOf(face)
	vaseOpen.Release(vase)
	local inside = vase.Inside
	vase.Inside = nil
	if inside then inside:Destroy() end
	upgradeVase.PutAway(held.Vase)
end

-- Shows `newHand`'s cards on their faces: straight in a face whose item is in its bay, after its sink or spin in one
-- that is out, in the open jar of the one just taken from.
local function showHand(newHand: THand, isReroll: boolean)
	for index = 1, CARD_FACES do
		local face = faces[index]
		local card = newHand.Cards[index]
		if face.Opening and isReroll then endOpening(face) end
		local opening = face.Opening
		if opening and card and not opening.Vase.PoppedAt then
			-- It comes up in the open jar for the cap to come down on.
			opening.Order.Fresh = function(): BasePart
				return refill(face, opening, card)
			end
			continue
		end
		face.Pending = card
		face.HasPending = true
		if isReroll and face.IsUp and not face.SinkAt then
			face.SpinAt = podClock + (index - 1) * Tune.SPIN_STAGGER
			face.Reeled = 0
		elseif face.IsUp or face.RiseAt then
			putBack(face)
		end
	end
	if isReroll then faces[DIE_FACE].SpinAt = podClock end
	writeReroll()
end

-- ============================== This player's hand

-- This player's hand at the pod, nil with none.
function upgradePodShow.Hand(): THand?
	return hand
end

-- A hand at the pod for this player: a new one, the next after a pick, a redeal, or the same with more owed.
function upgradePodShow.SetHand(newHand: THand)
	local old = hand
	hand = newHand
	askedFace = nil
	marker.Owed(newHand.Owed)
	if old and not newHand.IsReroll then
		local isSame = #old.Cards == #newHand.Cards
		for index, card in newHand.Cards do
			local was = old.Cards[index]
			if not was or was.Id ~= card.Id or was.Rarity ~= card.Rarity or was.Level ~= card.Level then
				isSame = false
			end
		end
		if isSame then return end
	end
	if newHand.IsReroll then vaseSound("Reel", DIE_FACE) end
	showHand(newHand, newHand.IsReroll)
end

-- The hand is closed (picked, or taken back with the pod).
function upgradePodShow.ClearHand()
	hand = nil
	askedFace = nil
	for _, face in faces do
		face.IsPressed = false
	end
end

-- Face `index`'s prompt is held down (its vase crouches), or let go.
function upgradePodShow.Press(index: number, isPressed: boolean)
	local face = faces[index]
	if isPressed and not face.IsPressed and face.Card then
		dropPressSound()
		local sound = vaseSound("Press", index)
		if sound then pressHeard = { Sound = sound, Index = index, Volume = sound.Volume, FadeFrom = nil } end
	end
	face.IsPressed = isPressed
end

-- Face `index`'s prompt is up (this player looks at it), or gone.
function upgradePodShow.Hover(index: number, isHovered: boolean)
	local face = faces[index]
	face.IsHovered = isHovered
	if not isHovered then
		face.IsPressed = false
		return
	end
	-- What its opening throws is made while it is looked at, so the pick itself makes nothing.
	if face.Card then vaseOpen.Warm(colorOf(face.Rarity)) end
end

-- A pick was asked at face `index`: its prompts wait for the answer, and its vase flashes and crouches lower.
function upgradePodShow.Ask(index: number)
	askedFace = index
	askedAt = os.clock()
	local face = faces[index]
	if face then face.Flash = 1 end
end

-- Face `face`'s vase opens for this player, who took the upgrade in it at `rarity`. False with nothing in it to take.
local function open(made: upgradePodPieces.TPod, face: TFace, rarity: number): boolean
	local held = face.Held
	if not held or not face.Card or not face.IsUp then return false end
	endOpening(face)
	local folder = upgradePodFx.Folder()
	local body = upgradeVase.Free(held.Vase, folder)
	if not body then return false end
	local stand = upgradeVase.Stand(held.Vase, folder)
	local box = upgradeVase.BOX
	local foot = upgradePodPieces.ItemFrame(made, face.Index) * CFrame.new(0, -box.Under, 0)
	local vase = vaseOpen.New(foot, colorOf(rarity), stand, body, box.Under, face.Yaw, 0, upgradeVase.SCALE)
	vase.ShutsEmpty = true
	-- From the crouch it was pressed into.
	vase.Tall = 1 - Tune.PRESS * face.Press
	local order: vaseOpen.TOrder = {
		Target = function(): Vector3?
			local root = Context.RootOf(nil)
			return if root then root.Position + UP * Tune.TARGET_UP else nil
		end,
		IsHanded = false,
		OnTaken = function()
			local root = Context.RootOf(nil)
			if not root then return end
			upgradeFx.Cast(root, rarity)
			SoundsCore.PlayNamedOnPart(BODY_SOUNDS, "LevelUp", root)
			Context.Rumble(0.35, 0.15)
		end,
		Fresh = nil,
	}
	face.Opening = { Vase = vase, Order = order, HasLit = false }
	table.insert(openings, vase)
	vaseOpen.Open(vase, order)

	face.Prompt.Enabled = false
	face.Card, face.LitAt = nil, nil
	face.IsPressed, face.Press = false, 0
	return true
end

-- The upgrade of face `index` on its way to `player` (nil: this player), taken at `rarity`: this player's own out of its
-- vase, anyone else's (or one the server picked) as an orb.
function upgradePodShow.Fly(player: Player?, index: number, rarity: number, isAuto: boolean)
	local made = pod
	if not made then return end
	local face = faces[index]
	local _, middle = upgradePodPieces.FaceAt(made, math.clamp(index, 1, FACES))
	if player == nil and not isAuto and face and open(made, face, rarity) then return end

	play(EVENT_SOUNDS, "PodCardFly", middle)
	local color = colorOf(rarity)
	table.insert(flights, {
		Orb = upgradePodFx.NewOrb(color),
		From = middle,
		Player = player,
		At = podClock,
		Rarity = rarity,
		Color = color,
	})
end

-- ============================== The pod's life

-- The Dice Cup's own die, for its reroll face (nil with no cup in the place: it makes its own).
local function cupDie(): upgradePodPieces.TDie?
	local cup = DataCore.Weapons.ById[EWeaponsIds.DiceCup]
	local model = if cup then GunsCore.GetModel(cup) else nil
	if not model then return nil end
	-- The part itself: other things in the cup bear its name (a group, the Handle's weld).
	for _, part in model:GetDescendants() do
		if part.Name == "Die1" and part:IsA("BasePart") then return { Part = part, Cube = diceFx.CUBES.Die1 } end
	end

	return nil
end

-- What rides `item`: its vase, what it throws and its name over its jewel.
local function newHeld(item: BasePart): THeld
	local box = upgradeVase.BOX
	local gui = Instance.new("BillboardGui")
	gui.Name = "UpgradeName"
	gui.Size = UDim2.fromOffset(Tune.NAME_BOX.X, Tune.NAME_BOX.Y)
	-- Its foot on the jewel's tip, raised along the camera's up (VFX.md 110).
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.StudsOffset = Vector3.new(0, box.Top + Tune.NAME_UP, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.ClipsDescendants = false
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local words = WorldWords.new({ Name = "Name", Size = Tune.NAME_TEXT })
	words.Root.AnchorPoint = Vector2.new(0.5, 1)
	words.Root.Position = UDim2.fromScale(0.5, 1)
	words.Root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Name = "Distance"
	scale.Parent = words.Root
	gui.Parent = item
	return {
		Vase = upgradeVase.New(item),
		Fx = upgradePodFx.NewVaseFx(item, box.Top, box.Under, box.Size.X),
		Item = item,
		NameGui = gui,
		NameWords = words,
		NameScale = scale,
		NameShare = 1,
		NameClear = clearWords.New(),
		IsNamed = false,
		Accent = nil,
	}
end

-- The pod's model and runner, made once and kept.
local function podOf(): (upgradePodPieces.TPod, upgradePodFx.TRunner)
	local made = pod
	if not made then
		made = upgradePodPieces.New(upgradeVase.BOX, cupDie(), bore.HasRoof())
		pod = made
		for _, face in faces do
			local drawn = made.Faces[face.Index]
			face.Prompt.Parent = drawn.PromptAt
			if face.Index ~= DIE_FACE then face.Held = newHeld(drawn.Item) end
		end
		marker.Adornee(made.Beacon)
	end
	local madeRunner = runner or upgradePodFx.NewRunner()
	runner = madeRunner
	return made, madeRunner
end

-- Its item's springs at rest, nothing pressing it.
local function still(face: TFace)
	face.Turn, face.TurnSpeed, face.Pop, face.PopSpeed = 0, 0, 0, 0
	face.Kick, face.KickSpeed, face.Press, face.Wind = 0, 0, 0, 0
end

-- Every face back to shut, empty and still.
local function resetFaces()
	for _, face in faces do
		face.Card = nil
		face.Pending = nil
		face.HasPending = false
		face.DoorOpenAt = nil
		face.DoorCloseAt = nil
		face.DoorFrom = 0
		face.IsSlammed = false
		face.RiseAt = nil
		face.SinkAt = nil
		face.SpinAt = nil
		face.Reeled = 0
		face.IsUp = false
		face.IsEmpty = false
		face.LitAt = nil
		face.Flash = 0
		face.Out = 0
		still(face)
		face.QuenchAt = nil
		face.IsQuenched = false
		face.Prompt.Enabled = false
		local held = face.Held
		if held then
			endOpening(face)
			upgradeVase.Show(held.Vase, false)
			upgradePodFx.VaseHeat(held.Fx, 0)
			upgradePodFx.VaseMotes(held.Fx, 0)
			held.NameWords.Hide()
			held.NameGui.Enabled = false
			held.IsNamed = false
			clearWords.Lift(held.NameClear)
		end
	end
end

-- Takes the pod off the map at once (its smoke and crater stay to fade).
function upgradePodShow.Drop()
	local current = shown
	if not current then return end
	shown = nil
	if current.Warning then upgradePodFx.FreeWarning(current.Warning) end
	if current.Carrier then meteorFx.FreeCarrier(current.Carrier) end
	if current.Dome then domeFx.Drop(current.Dome) end
	if current.Bore then boreFx.FreeRunner(current.Bore.Runner) end
	dropHum(current)
	local made, madeRunner = pod, runner
	if made then made.Model.Parent = nil end
	if madeRunner then upgradePodFx.Run(madeRunner, CFrame.new(0, -500, 0), false, 0) end
	resetFaces()
	marker.Owed(0)
	padPrompt.ClearPod("UpgradePod")
end

-- How many strip levels are lit `age` seconds after it lands.
local function litLevel(age: number): number
	return math.clamp(math.floor((age - Tune.POWER_FROM) / Tune.POWER_STEP) + 1, 0, 4)
end

-- Its dome, quiet when it stands already for a player who came in.
local function raiseDome(current: TShown, isQuietStart: boolean)
	current.Dome = domeFx.New({
		Key = "UpgradePod",
		At = current.At,
		Radius = UpgradesCore.POD_DOME_RADIUS,
		Color = upgradePodPieces.Palette.Gold,
		IsQuietStart = isQuietStart,
	})
end

-- The pod called down at `at`, landing `seconds` from now (negative: it is down already, for a player who came in),
-- this player's picks hot for `hotSeconds` from its landing (their walk to it counted) and the rest picked
-- `podSeconds` from it.
function upgradePodShow.Call(at: Vector3, yaw: number, seconds: number, hotSeconds: number, podSeconds: number)
	-- Its faces are reset by the drop (or never used).
	upgradePodShow.Drop()
	padPrompt.SetPod("UpgradePod", at, UpgradesCore.POD_REACH)
	local made = podOf()
	-- Out of the sky behind its reroll face (the fourth): it comes at whoever its middle card faces.
	local back = yaw + 1.5 * math.pi
	local elevation = math.rad(Tune.ELEVATION)
	local way =
		Vector3.new(math.cos(back) * math.cos(elevation), math.sin(elevation), math.sin(back) * math.cos(elevation))
	local roof, roofColor = bore.RoofOver(at)
	if roof then way = UP end
	local current: TShown = {
		Bore = if roof
			then {
				Plan = bore.Plan(Tune.BORE_BODY, roof),
				Runner = boreFx.NewRunner(Tune.BORE_RADIUS),
				RoofColor = roofColor,
				FloorColor = boreFx.FloorColor(at),
				IsInHeard = false,
				HasBroken = false,
				IsThrough = false,
				HasBitten = false,
				HasDived = false,
				IsUnder = false,
			}
			else nil,
		At = at,
		Yaw = yaw,
		LandsAt = TimeCore.GameClock + seconds,
		HotSeconds = hotSeconds,
		Seconds = podSeconds,
		Way = way,
		Lean = fallLean(way),
		IsLanded = seconds < -0.3,
		LandedAt = podClock + math.min(seconds, 0),
		ShockAt = -math.huge,
		IsFallHeard = seconds < Tune.FALL_SHOWN,
		Warning = if seconds > 0 then upgradePodFx.NewWarning(Tune.ZONE_RADIUS) else nil,
		Carrier = nil,
		CarrierOffAt = nil,
		-- A beat already past for a player who came in (its strips lit, its heat gone) is not played again.
		Lit = litLevel(-seconds),
		IsPowered = seconds < -Tune.POWER_FULL,
		PoweredAt = if seconds < -Tune.POWER_FULL then podClock + seconds + Tune.POWER_FULL else nil,
		Dome = nil,
		Hum = nil,
		IsHot = -seconds < hotSeconds,
		HotTick = math.ceil(hotSeconds + seconds),
		FootFrame = CFrame.lookAt(at + UP * 0.6, at + UP * 0.6 + Vector3.new(math.cos(yaw), 0, math.sin(yaw))),
		GoneAt = nil,
		IsLifting = false,
		Exit = nil,
		IsAway = false,
	}
	shown = current
	if current.IsPowered then
		raiseDome(current, true)
		startHum(current)
	else
		domeFx.Ready(UpgradesCore.POD_DOME_RADIUS, math.max(seconds, 0) + Tune.POWER_FULL)
	end
	upgradePodPieces.ShowShield(made, not current.IsLanded)
	upgradePodPieces.Heat(made, 1)
	upgradePodPieces.DrillHeat(made, 1)
	upgradePodPieces.NozzleHeat(made, 0)
	upgradePodPieces.Power(made, if current.IsPowered then 4 else 0, if current.IsPowered then 1 else 0)
	upgradePodPieces.BeaconLift(made, if current.IsPowered then upgradePodPieces.BEACON_LIFT else 0)
	for index = 1, FACES do
		upgradePodPieces.Door(made, index, 0)
		upgradePodPieces.ItemReset(made, index)
		upgradePodPieces.Tint(made, index, upgradePodPieces.Palette.Dark, false, false)
	end
	-- Out of sight until its fall is shown.
	upgradePodPieces.Place(made, at - UP * 500, yaw)
	made.Model.Parent = upgradePodFx.Folder()
	if seconds > 0 then SoundsCore.PlayFlatNamed(EVENT_SOUNDS, "PodWarn") end
end

-- Puts this player out of its foot if they stand where it lands: its body is solid.
local function clearFoot(at: Vector3)
	local root = Context.RootOf(nil)
	if not root then return end
	local flat = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
	if flat.Magnitude >= Tune.CLEAR_OUT or math.abs(root.Position.Y - at.Y) > 8 then return end
	local away = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.xAxis
	root.CFrame = root.CFrame + away * (Tune.CLEAR_OUT - flat.Magnitude)
end

local function land(current: TShown, made: upgradePodPieces.TPod)
	current.IsLanded = true
	current.LandedAt = podClock
	if current.Warning then upgradePodFx.WarningLanded(current.Warning) end
	local carrier = current.Carrier
	if carrier then
		meteorFx.Light(carrier, false, current.At + UP * 2)
		current.CarrierOffAt = podClock
	end
	upgradePodPieces.ShowShield(made, false)
	local drill = current.Bore
	if drill then
		boreFx.Land(current.At, Tune.BORE_RADIUS, Tune.CRATER_HOLD, drill.FloorColor)
	else
		meteorFx.Land(current.At, Tune.LAND_RADIUS, false, Tune.CRATER_HOLD)
		play(EVENT_SOUNDS, "PodLand", current.At)
	end
	upgradePodFx.Land(current.At)
	feel(current.At, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_PUNCH, Tune.LAND_PUNCH_SECONDS)
	clearFoot(current.At)
end

-- A shudder of up to `size` studs and `twist` radians.
local function shudder(size: number, twist: number): CFrame
	return CFrame.new(math.noise(podClock * 23, 1.7) * size, 0, math.noise(podClock * 21, 6.1) * size)
		* CFrame.Angles(0, math.noise(podClock * 13, 3.3) * twist, 0)
end

-- The way its first face looks.
local function faceOf(yaw: number): Vector3
	return Vector3.new(math.cos(yaw), 0, math.sin(yaw))
end

-- Its way in through the rock, `left` seconds before it is down.
local function stepBore(current: TShown, made: upgradePodPieces.TPod, drill: TBore, left: number)
	local plan = drill.Plan
	local foot = current.At
	local height = bore.HeightAt(plan, left)
	local isHeld = left > plan.ClearAt or left < plan.BiteAt
	local shake = if isHeld then shudder(Tune.BORE_SHAKE, Tune.BORE_TWIST) else CFrame.identity
	upgradePodPieces.PlaceFrame(made, upgradePodPieces.FrameOf(foot + UP * height, current.Yaw, shake))
	upgradePodPieces.Heat(made, Tune.BORE_HULL)
	upgradePodPieces.Drill(made, 1, frameDt)

	local roof = foot + UP * plan.Roof
	if not drill.IsInHeard and left <= plan.BreakAt + Tune.BORE_IN_LEAD then
		drill.IsInHeard = true
		if left > plan.BreakAt then play(EVENT_SOUNDS, "BoreIn", roof) end
	end
	if not drill.HasBroken then
		boreFx.Crumble(
			drill.Runner,
			roof,
			1 - math.clamp((left - plan.BreakAt) / (Tune.BORE_SHOWN - plan.BreakAt), 0, 1)
		)
		if left > plan.BreakAt then return end
		drill.HasBroken = true
		boreFx.Crumble(drill.Runner, roof, 0)
		boreFx.Break(drill.Runner, roof, foot.Y, drill.RoofColor)
		feel(roof, 0.9, 0.4, 0, 0)
	end
	if not drill.IsThrough and left <= plan.ClearAt then
		drill.IsThrough = true
		boreFx.Through(drill.Runner, foot.Y)
	end
	if not drill.HasBitten and left <= plan.BiteAt then
		drill.HasBitten = true
		boreFx.Bite(drill.Runner, foot, drill.FloorColor, faceOf(current.Yaw))
		play(EVENT_SOUNDS, "BoreLand", foot)
		feel(foot, 1, 0.3, 0, 0)
	end
	local body = plan.Body
	local at = foot.Y + height
	boreFx.Grind(drill.Runner, foot, at - body.Under, at + body.Top, roof.Y, 1, drill.RoofColor, drill.FloorColor)
end

-- Away down through the floor, `t` seconds in: its drill up to speed on its foot, then under, and the floor closed on
-- it. How far down it stands.
local function dive(current: TShown, made: upgradePodPieces.TPod, drill: TBore, t: number): number
	local foot = current.At
	if not current.IsLifting then
		current.IsLifting = true
		boreFx.Start(foot)
		play(EVENT_SOUNDS, "BoreOut", foot)
		stopHum(current)
	end
	local power = bore.SpinUp(t)
	if not drill.HasDived and t >= bore.Tune.SPIN_UP then
		drill.HasDived = true
		boreFx.Bite(drill.Runner, foot, drill.FloorColor, faceOf(current.Yaw), true)
		boreFx.Crater(foot, Tune.BORE_RADIUS, bore.Tune.SINK * 2, drill.FloorColor)
		feel(foot, 1.4, 0.7, 0, 0)
	end
	local sunk, isUnder, isOut = bore.SunkAt(drill.Plan.Body, t, boreFx.DeepAt(foot))
	upgradePodPieces.Drill(made, power, frameDt)
	upgradePodPieces.DrillHeat(made, power)
	boreFx.Grind(drill.Runner, foot, foot.Y - 1, foot.Y - sunk + drill.Plan.Body.Top, nil, power, nil, drill.FloorColor)
	if isUnder and not drill.IsUnder then
		drill.IsUnder = true
		boreFx.Quiet(drill.Runner)
		boreFx.Close(foot, Tune.BORE_RADIUS, drill.FloorColor)
		feel(foot, 0.8, 0.4, 0, 0)
	end
	if isOut then current.IsAway = true end
	return sunk
end

-- Its fall over its last moment: down its path, spinning square, shield first, blazing, punching shock rings.
local function stepFall(current: TShown, made: upgradePodPieces.TPod, madeRunner: upgradePodFx.TRunner, age: number)
	local left = -age
	local warning = current.Warning
	if warning then
		local warn = UpgradesCore.POD_FALL_SECONDS
		upgradePodFx.DrawWarning(
			warning,
			current.At,
			Tune.ZONE_RADIUS,
			1 - math.clamp(left / warn, 0, 1),
			left,
			frameDt
		)
	end
	local drill = current.Bore
	if drill then
		stepBore(current, made, drill, left)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local share = left / Tune.FALL_SHOWN
	local way = current.Way
	local at = current.At + way * Tune.FALL_LENGTH * share
	local tilt = current.Lean
	local look = Vector3.new(math.cos(current.Yaw), 0, math.sin(current.Yaw))
	local base = CFrame.lookAt(Vector3.zero, look)
	local spin = CFrame.Angles(0, Tune.SPIN * 2 * math.pi * share, 0)
	upgradePodPieces.PlaceFrame(made, CFrame.new(at) * tilt * base * spin)
	local blaze, fire, shock = upgradePodFx.FallPoints(at - tilt.UpVector * Tune.SHIELD_UNDER, tilt)

	upgradePodFx.Run(madeRunner, blaze, true, 1)
	local carrier = current.Carrier
	if not carrier then
		carrier = meteorFx.NewCarrier(nil)
		current.Carrier = carrier
		meteorFx.Light(carrier, true, fire)
	end
	carrier.Part.CFrame = CFrame.new(fire)
	if not current.IsFallHeard then
		current.IsFallHeard = true
		play(EVENT_SOUNDS, "PodFall", current.At + way * Tune.FALL_LENGTH * 0.3)
	end
	if podClock - current.ShockAt >= Tune.SHOCK_EVERY then
		current.ShockAt = podClock
		upgradePodFx.Shock(shock, way)
	end
end

-- It has cooled: a hiss and its vents snuffed, and each card doused in turn (a wave, a beat apart).
local function cool(current: TShown, madeRunner: upgradePodFx.TRunner)
	upgradePodFx.Cool(madeRunner, current.At)
	play(EVENT_SOUNDS, "PodCool", current.At)
	feel(current.At, 0.6, 0.3, 0, 0)
	for _, face in faces do
		if face.Held then face.QuenchAt = podClock + (face.Index - 1) * Tune.QUENCH_STAGGER end
	end
end

-- Its climb is over and it would stand at `frame`: where it stands as it leaves (skyExit), its fire out (what it shed
-- stays behind it); away once it is out of sight.
local function leave(current: TShown, made: upgradePodPieces.TPod, frame: CFrame): CFrame
	local exit = current.Exit
	if not exit then
		exit = skyExit.New(made.Model, podClock)
		current.Exit = exit
		local fire = current.Carrier
		if fire then meteorFx.Light(fire, false, fire.Part.Position) end
	end
	local placed = skyExit.Step(exit, frame, podClock)
	if not placed then
		current.IsAway = true
		return frame
	end
	return placed
end

-- Down: settling, cooling, powering on.
local function stepDown(current: TShown, made: upgradePodPieces.TPod, madeRunner: upgradePodFx.TRunner, age: number)
	local warning = current.Warning
	if warning and not upgradePodFx.DrawWarning(warning, current.At, Tune.ZONE_RADIUS, 1, 0, frameDt) then
		upgradePodFx.FreeWarning(warning)
		current.Warning = nil
	end
	local carrier = current.Carrier
	if carrier and current.CarrierOffAt and podClock - current.CarrierOffAt > 3 then
		meteorFx.FreeCarrier(carrier)
		current.Carrier = nil
	end

	-- Settling: driven in and sprung back, rocking on its foot, then still.
	local since = podClock - current.LandedAt
	local decay = if since < Tune.SETTLE_SECONDS then math.exp(-Tune.SETTLE_RATE * since) else 0
	local sink = -Tune.SINK * decay * math.cos(Tune.SETTLE_FREQUENCY * since)
	local rock = Tune.ROCK * decay * math.sin(Tune.SETTLE_FREQUENCY * 1.2 * since)
	local lift = 0
	local gone = current.GoneAt
	local drill = current.Bore
	if drill and gone and podClock - gone >= Tune.LIFT_DELAY then
		lift = -dive(current, made, drill, podClock - gone - Tune.LIFT_DELAY)
		rock = 0.012 * math.sin(podClock * 47) * bore.SpinUp(podClock - gone - Tune.LIFT_DELAY)
	elseif gone and podClock - gone >= Tune.LIFT_DELAY then
		local t = podClock - gone - Tune.LIFT_DELAY
		if not current.IsLifting then
			current.IsLifting = true
			upgradePodFx.Lift(current.At)
			play(EVENT_SOUNDS, "PodLiftOff", current.At)
			stopHum(current)
			local fire = meteorFx.NewCarrier(nil)
			if current.Carrier then meteorFx.FreeCarrier(current.Carrier) end
			current.Carrier = fire
			current.CarrierOffAt = nil
			meteorFx.Light(fire, true, current.At)
		end
		lift = 0.5 * Tune.LIFT_ACCEL * t * t + 2 * t
		rock = 0.03 * math.sin(t * 23)
		upgradePodPieces.NozzleHeat(made, 1)
		if current.Carrier and not current.Exit then
			current.Carrier.Part.CFrame = CFrame.new(current.At + UP * (lift - 1))
		end
	end
	local frame =
		upgradePodPieces.FrameOf(current.At + UP * (sink + lift), current.Yaw, CFrame.Angles(rock, 0, rock * 0.5))
	if not drill and gone and podClock - gone >= Tune.LIFT_DELAY + Tune.LIFT_SECONDS then
		frame = leave(current, made, frame)
	end
	upgradePodPieces.PlaceFrame(made, frame)

	-- Heat: white-hot down to cooled over its hot seconds, a tick and a flare on each of its last, a hiss as it goes and
	-- each vase doused in turn.
	local heat = 1 - math.clamp(age / current.HotSeconds, 0, 1)
	upgradePodPieces.Heat(made, heat ^ 0.6)
	if drill and not current.IsLifting then
		-- Under the floor its drill runs down, the last of its sparks round its foot.
		local power = 1 - math.clamp(since / Tune.BORE_STOP, 0, 1)
		upgradePodPieces.Drill(made, power * power, frameDt)
		upgradePodPieces.DrillHeat(made, heat ^ 0.6)
		local grind = 1 - math.clamp(since / 0.35, 0, 1)
		boreFx.Grind(drill.Runner, current.At, current.At.Y - 1, current.At.Y + 1, nil, grind, nil, drill.FloorColor)
	end
	upgradePodFx.Run(madeRunner, current.FootFrame, false, if current.IsLifting then 0 else heat)
	if current.IsHot then
		local whole = math.ceil(current.HotSeconds - age)
		if whole < current.HotTick then
			current.HotTick = whole
			if whole >= 1 and whole <= Tune.HOT_TICKS and not current.GoneAt then
				upgradePodFx.Flare(madeRunner)
				for _, face in faces do
					if not face.LitAt then continue end
					face.KickSpeed += Tune.KICK_TICK
					face.Flash = math.max(face.Flash, Tune.TICK_FLASH)
				end
				SoundsCore.PlayWorldClimb(
					EVENT_SOUNDS,
					"PodCharge",
					made.Beacon.Position,
					1 + Tune.TICK_RISE * (Tune.HOT_TICKS - whole)
				)
			end
		end
	end
	if current.IsHot and heat <= 0 then
		current.IsHot = false
		-- Gone while still hot, it cools in the sky unheard.
		if not current.GoneAt then cool(current, madeRunner) end
	end

	-- Power: its strips a level at a time, then the flash.
	if not current.IsPowered then
		local level = litLevel(age)
		if level > current.Lit then
			current.Lit = level
			for _, spot in upgradePodPieces.StripSpots(made, level, reusableSpots) do
				upgradePodFx.Segment(spot)
			end
			SoundsCore.PlayWorldClimb(EVENT_SOUNDS, "PodCharge", reusableSpots[1], 1 + 0.12 * (level - 1))
		end
		upgradePodPieces.Power(made, current.Lit, 0)
		if age >= Tune.POWER_FULL then
			current.IsPowered = true
			current.PoweredAt = podClock
			upgradePodPieces.Power(made, 4, 1)
			upgradePodFx.PowerOn(made.Beacon.Position, current.At)
			play(EVENT_SOUNDS, "PodPowerOn", made.Beacon.Position)
			startHum(current)
			if not current.Dome then raiseDome(current, false) end
		end
	end
	-- The beacon springs up once power is on, then is left still.
	local poweredAt = current.PoweredAt
	if poweredAt then
		local t = podClock - poweredAt
		if t < Tune.BEACON_SETTLE then
			local ring = BEACON_RING * t
			local sprung = 1 - math.exp(-BEACON_DECAY * t) * (math.cos(ring) + BEACON_SINE * math.sin(ring))
			upgradePodPieces.BeaconLift(made, upgradePodPieces.BEACON_LIFT * sprung)
		else
			upgradePodPieces.BeaconLift(made, upgradePodPieces.BEACON_LIFT)
			current.PoweredAt = nil
		end
	end
	if current.Dome then domeFx.SetWarning(current.Dome, current.Seconds - age) end
	stepHum(current)
end

-- One door's share open now (film.py's curve: accelerates down, slams and bounces once).
local function doorShare(face: TFace): number
	local closeAt = face.DoorCloseAt
	if closeAt then
		local u = math.clamp((podClock - closeAt) / Tune.CLOSE_SECONDS, 0, 1)
		return face.DoorFrom * (1 - u * u * (3 - 2 * u))
	end
	local openAt = face.DoorOpenAt
	if not openAt then return 0 end
	local u = (podClock - openAt) / Tune.DOOR_FALL
	if u < 1 then return math.max(u, 0) ^ 2.2 end
	local b = podClock - openAt - Tune.DOOR_FALL
	return 1 - Tune.BOUNCE * math.exp(-7 * b) * math.abs(math.sin(2 * math.pi * 2.6 * b))
end

-- A vase out turned toward this player on its spring, slid toward them and pushed out from the pod as it turns, popped
-- toward them while its prompt is up, and shuddering down as it is doused: (turn, shift, tip) for upgradePodPieces.Item.
local function aimVase(made: upgradePodPieces.TPod, face: TFace, out: number): (number, Vector3, number)
	local root = Context.RootOf(nil)
	local target = 0
	if root and face.IsUp and not face.SinkAt then
		local bearing = upgradePodPieces.Bearing(made, face.Index, root.Position)
		local behind = (math.abs(bearing) - Tune.TURN_FADE_FROM) / (Tune.TURN_FADE_TO - Tune.TURN_FADE_FROM)
		target = math.clamp(bearing, -Tune.TURN_MAX, Tune.TURN_MAX) * (1 - math.clamp(behind, 0, 1))
	end
	face.Turn, face.TurnSpeed = springStep(face.Turn, face.TurnSpeed, target, TURN_OMEGA, Tune.TURN_DAMP, frameDt)
	local hover = if face.IsHovered then 1 else 0
	face.Pop, face.PopSpeed = springStep(face.Pop, face.PopSpeed, hover, POP_OMEGA, Tune.POP_DAMP, frameDt)

	local dip, shake, tip = 0, 0, 0
	local t = if face.QuenchAt and face.IsQuenched then podClock - face.QuenchAt else math.huge
	if t < Tune.QUENCH_SECONDS then
		local wave = math.exp(-Tune.QUENCH_DECAY * t) * math.sin(Tune.QUENCH_FREQUENCY * t)
		dip = -Tune.QUENCH_DIP * wave
		tip = -Tune.QUENCH_TIP * wave
		shake = Tune.QUENCH_SHAKE * math.exp(-2 * Tune.QUENCH_DECAY * t) * math.sin(70 * t)
	end
	local share = math.clamp(out, 0, 1)
	local turn = face.Turn * share
	local across, along = math.sin(turn), math.cos(turn)
	local pop = face.Pop
	shake += Tune.PRESS_SHAKE * face.Press * math.sin(podClock * 83)
	local shift = Vector3.new(
		-across * (Tune.SLIDE + Tune.POP_OUT * pop) + shake,
		Tune.POP_UP * pop + dip,
		-(1 - along) * Tune.PUSH - along * Tune.POP_OUT * pop
	) * share

	return turn, shift, tip * share
end

-- Its vase doused as its pod cools: its rarity back down with a flash, steam and ash off it, each heard lower.
local function quench(face: TFace)
	face.IsQuenched = true
	local held, card = face.Held, face.Card
	if not held or not card then return end
	face.Rarity = card.Rarity
	if not face.IsUp or face.SinkAt or not face.LitAt then return end
	face.Flash = 1
	writeName(face)
	held.NameWords.Hop()
	upgradePodFx.VaseQuench(held.Fx, colorOf(card.Rarity))
	if face.IsHovered then vaseOpen.Warm(colorOf(card.Rarity)) end
	vaseSound("Douse", face.Index, face.Index)
end

-- A size on its way to 1 past it and back, `u` of its time gone.
local function outBack(u: number): number
	local t = math.clamp(u, 0, 1) - 1
	return 1 + t * t * (2.7 * t + 1.7)
end

-- Its name over its vase: shown while it stands lit and nothing else says it (the tip does while its prompt is up), as
-- big as its letters stand in the world within what can be read.
local function stepName(made: upgradePodPieces.TPod, face: TFace, held: THeld)
	local view = Workspace.CurrentCamera
	if not view then return end
	local toward = view.CFrame.Position - held.Item.Position
	local distance = toward.Magnitude
	-- How near the pod's middle the way from the camera to it passes, seen from above.
	local flat = toward * Vector3.new(1, 0, 1)
	local middle = (made.Frame.Position - held.Item.Position) * Vector3.new(1, 0, 1)
	local along = math.clamp(middle:Dot(flat) / math.max(flat:Dot(flat), 1e-3), 0, 1)
	local passes = (middle - flat * along).Magnitude
	local isNamed = face.LitAt ~= nil
		and face.IsUp
		and not face.SinkAt
		and not face.SpinAt
		and tipFace ~= face.Index
		and distance < Tune.NAME_FAR
		and passes > Tune.NAME_BEHIND
	if isNamed then
		local root = held.NameWords.Root
		local foot = held.Item.Position + view.CFrame.UpVector * (upgradeVase.BOX.Top + Tune.NAME_UP)
		local width = root.Size.X.Offset * held.NameShare
		isNamed = clearWords.Place(held.NameClear, foot, 0, width, Tune.NAME_TEXT * held.NameShare)
	else
		clearWords.Lift(held.NameClear)
	end
	if isNamed ~= held.IsNamed then
		held.IsNamed = isNamed
		if isNamed then
			held.NameWords.Show()
		else
			held.NameWords.Hide()
		end
	end
	local isDrawn = held.NameWords.IsDrawn()
	if held.NameGui.Enabled ~= isDrawn then held.NameGui.Enabled = isDrawn end
	if not isDrawn then return end
	local perStud = view.ViewportSize.Y / (2 * math.tan(math.rad(view.FieldOfView) / 2))
	local wanted = Tune.NAME_STUDS * perStud / math.max(distance, 1) / Tune.NAME_TEXT
	local share = math.round(math.clamp(wanted, Tune.NAME_LEAST, Tune.NAME_MOST) / Tune.NAME_STEP) * Tune.NAME_STEP
	if share == held.NameShare then return end
	held.NameShare = share
	held.NameScale.Scale = share
end

-- Its vase as it stands, `out` of its way out and turned by its `spin`: its size and its squash (its way out, its
-- kicks, a press, a reel), the upgrade in it, its light, what it throws and its name.
local function stepVase(
	made: upgradePodPieces.TPod,
	current: TShown,
	face: TFace,
	held: THeld,
	out: number,
	isReeling: boolean,
	isSeen: boolean
)
	local vase, fx = held.Vase, held.Fx
	upgradeVase.Show(vase, isSeen)
	upgradePodFx.StepVase(fx, frameDt, isSeen and face.LitAt ~= nil and not face.SinkAt)
	local speed = if frameDt > 0 then (out - face.LastOut) / frameDt else 0
	face.LastOut = out
	stepName(made, face, held)
	if not isSeen then
		upgradePodFx.VaseHeat(fx, 0)
		upgradePodFx.VaseMotes(fx, 0)
		return
	end

	face.Kick, face.KickSpeed = springStep(face.Kick, face.KickSpeed, 0, KICK_OMEGA, Tune.KICK_DAMP, frameDt)
	local press = if askedFace == face.Index then Tune.PRESS_ASKED elseif face.IsPressed then 1 else 0
	face.Press += (press - face.Press) * (1 - math.exp(-Tune.PRESS_RATE * frameDt))
	if face.Press > 0.05 then
		face.Wind += Tune.PRESS_SPIN * face.Press * frameDt
	else
		-- Let go, it turns on to its front.
		local front = math.ceil(face.Wind / (2 * math.pi) - 0.01) * 2 * math.pi
		face.Wind += (front - face.Wind) * (1 - math.exp(-8 * frameDt))
	end

	local size = Tune.RISE_FROM + (1 - Tune.RISE_FROM) * math.clamp(out * 1.2, 0, 1)
	local drawnOut = math.clamp(math.abs(speed) * Tune.RISE_STRETCH, 0, Tune.STRETCH_MOST)
		+ face.Kick
		+ (if isReeling then Tune.SPIN_STRETCH else 0)
		- Tune.PRESS * face.Press
	local litAge = if face.LitAt then podClock - face.LitAt else 0
	local swell = if face.LitAt
		then Tune.LIT_FROM + (1 - Tune.LIT_FROM) * outBack(litAge / Tune.LIT_SWELL)
		else Tune.LIT_FROM
	local look = math.clamp(face.Pop, 0, 1.2)
	local sway = swayOf(face)
	face.Yaw = sway + face.Wind
	-- It leans back against its vase's turn.
	local lag = math.clamp(-face.TurnSpeed * 0.07, -0.2, 0.2)
	upgradeVase.Pose(
		vase,
		size * (1 - 0.5 * drawnOut),
		size * (1 + drawnOut),
		swell * (1 + Tune.LOOK_GROW * look),
		CFrame.Angles(0, face.Yaw, lag)
	)

	face.Flash = math.max(face.Flash - frameDt / Tune.FLASH_SECONDS, 0)
	local lit = if face.LitAt then math.clamp(litAge / Tune.LIT_SECONDS, 0, 1) else 0
	local color = if isReeling then upgradePodPieces.Palette.Gold else colorOf(math.max(face.Rarity, 1))
	upgradeVase.Light(vase, color, lit, math.max(face.Flash, Tune.PRESS_FLASH * math.min(face.Press, 1)))

	-- Hot, it throws fire until it is doused (its douse waits its turn).
	local isHeldOut = out > 0.4 and not face.SinkAt
	local heat = if isHeldOut
			and not face.IsQuenched
			and (current.IsHot or face.QuenchAt)
		then Tune.VASE_HEAT + (1 - Tune.VASE_HEAT) * math.clamp(1 - ageOf(current) / current.HotSeconds, 0, 1)
		else 0
	upgradePodFx.VaseHeat(fx, heat)
	upgradePodFx.VaseMotes(fx, if isHeldOut and face.LitAt then face.Rarity else 0)
end

-- Face `face`'s vase while it opens: carried as its item is, lit as its cap shuts on the next upgrade, the pod's again once
-- the cap is still; shut empty, it goes back in at once. True as it shuts.
local function stepOpening(made: upgradePodPieces.TPod, face: TFace, opening: TOpening): boolean
	local vase = opening.Vase
	vaseOpen.Move(vase, upgradePodPieces.ItemFrame(made, face.Index) * CFrame.new(0, -upgradeVase.BOX.Under, 0))
	local landed = vase.LandedAt
	if not landed then return false end
	local since = vase.Clock - landed
	if vase.IsShort then
		upgradeVase.Empty((face.Held :: THeld).Vase)
		endOpening(face)
		face.IsEmpty = true
		putBack(face)
		-- A hand that came too late for the jar comes out as any other.
		if not face.HasPending then
			face.HasPending, face.Pending = true, nil
		end
		return false
	end
	if not opening.HasLit then
		opening.HasLit = true
		vase.Tint = colorOf(face.Rarity)
		vase.LevelShown = -1
		return true
	end
	if since >= Tune.SHUT_HOLD then endOpening(face) end
	return false
end

-- One face: its door, its item's way out (rise, sink, spin), its vase and its prompt.
local function stepFace(current: TShown, made: upgradePodPieces.TPod, face: TFace, isOpen: boolean)
	local index = face.Index
	local held = face.Held
	local wantsOpen = isOpen and not current.GoneAt and (hand ~= nil or face.IsUp)
	if wantsOpen and not face.DoorOpenAt then
		face.DoorOpenAt = podClock + (index - 1) * Tune.DOOR_STAGGER
		face.DoorCloseAt = nil
		face.IsSlammed = false
		if index == 1 then play(EVENT_SOUNDS, "PodUnlatch", current.At + UP * 3) end
	elseif not wantsOpen and face.DoorOpenAt and not face.DoorCloseAt and not face.IsUp and not face.RiseAt then
		face.DoorFrom = doorShare(face)
		face.DoorCloseAt = podClock
		if index == 1 then play(EVENT_SOUNDS, "PodDoorClose", current.At + UP * 3) end
	end
	if face.DoorCloseAt and podClock - face.DoorCloseAt >= Tune.CLOSE_SECONDS then
		face.DoorCloseAt = nil
		face.DoorOpenAt = nil
	end
	local door = doorShare(face)
	upgradePodPieces.Door(made, index, door)
	if face.DoorOpenAt and not face.IsSlammed and podClock - face.DoorOpenAt >= Tune.DOOR_FALL then
		face.IsSlammed = true
		local foot = upgradePodPieces.FaceAt(made, index)
		upgradePodFx.DoorDown(foot)
		play(EVENT_SOUNDS, "PodDoorSlam", foot)
	end

	-- Nothing left for this player: what is up goes back in.
	if hand == nil and face.IsUp and not face.SinkAt and not face.SpinAt and not face.Opening then
		putBack(face)
		face.Pending = nil
		face.HasPending = true
	end
	-- What is to be shown comes in once its item is in its bay.
	if face.HasPending and not face.SinkAt and not face.SpinAt and not face.IsUp then
		face.HasPending = false
		writeFace(face, face.Pending)
		face.Pending = nil
	end
	local hasItem = if index == DIE_FACE then hand ~= nil else face.Card ~= nil
	if hasItem and face.IsSlammed and not face.IsUp and not face.RiseAt and not face.SinkAt then
		face.RiseAt = podClock + Tune.RISE_AFTER
		litFrom = math.max(litFrom, face.RiseAt + Tune.LIT_AFTER)
	end

	-- Its way out.
	local out = 0
	local riseAt = face.RiseAt
	if riseAt and podClock >= riseAt then
		local t = podClock - riseAt
		out = 1 - math.exp(-Tune.RISE_RATE * t) * math.cos(Tune.RISE_FREQUENCY * t)
		if not face.IsUp then
			face.IsUp = true
			if index == DIE_FACE then
				upgradePodFx.Reveal(upgradePodPieces.FaceAt(made, index), upgradePodPieces.Palette.Gold, 1)
				vaseSound("Die", index)
			else
				vaseSound("Rise", index, index)
			end
		end
	end
	local sinkAt = face.SinkAt
	if sinkAt then
		local u = math.clamp((podClock - sinkAt) / Tune.SINK_SECONDS, 0, 1)
		out = face.Out * (1 - u)
		if u >= 1 then
			face.SinkAt = nil
			face.RiseAt = nil
			face.IsUp = false
			face.LitAt = nil
			endOpening(face)
			still(face)
			out = 0
		end
	elseif not riseAt then
		out = 0
	end
	if not sinkAt then face.Out = out end

	local spin = 0
	local isReeling = false
	local spinAt = face.SpinAt
	if spinAt and podClock >= spinAt then
		local u = math.clamp((podClock - spinAt) / Tune.SPIN_SECONDS, 0, 1)
		spin = Tune.SPIN_TURNS * 2 * math.pi * (1 - (1 - u) ^ 3)
		if spin >= SPIN_SWAP and face.HasPending then
			face.HasPending = false
			writeFace(face, face.Pending)
			face.Pending = nil
			if face.Card then lightUp(face) end
		elseif held and face.HasPending then
			-- The reel: another upgrade each half turn.
			local half = math.floor(spin / math.pi)
			if half > face.Reeled then
				face.Reeled = half
				local all = DataCore.Upgrades.All
				upgradeVase.Hold(held.Vase, all[(half * 3 + index * 4) % #all + 1].Id)
			end
			isReeling = true
		end
		if u >= 1 then
			face.SpinAt = nil
			face.KickSpeed += Tune.KICK_REEL
			if index ~= DIE_FACE then vaseSound("Stop", index, index) end
		end
	end
	local bob = Tune.BOB * math.clamp(out, 0, 1) * math.sin(podClock * Tune.BOB_RATE + index * 1.7)
	if index == DIE_FACE then
		spin += podClock * Tune.DIE_RATE
		upgradePodPieces.Item(made, index, out, spin, bob)
	else
		-- Coming up, it sweeps round into place.
		spin += Tune.RISE_SWEEP * (1 - math.clamp(out, 0, 1))
		if face.QuenchAt and not face.IsQuenched and podClock >= face.QuenchAt then quench(face) end
		local turn, shift, tip = aimVase(made, face, out)
		upgradePodPieces.Item(made, index, out, spin, bob, turn, shift, tip)
	end

	local card = face.Card
	if index == DIE_FACE then
		local gold = if hand then upgradePodPieces.Palette.Gold else upgradePodPieces.Palette.Dark
		upgradePodPieces.Tint(made, index, gold, false, false)
	elseif held then
		local isDue = podClock >= litFrom + face.Rank * Tune.LIT_EVERY
		if face.Opening then isDue = stepOpening(made, face, face.Opening) end
		if face.IsUp and card and not face.LitAt and not sinkAt and isDue then
			lightUp(face)
			if index == rarestFace(current) then uiSounds.Reveal(face.Rarity) end
		end
		local isSeen = (card ~= nil or face.IsEmpty) and not face.Opening and (out > 0.02 or door > 0.05)
		stepVase(made, current, face, held, out, isReeling, isSeen)
		-- Its bay and window dark until it lights: its rarity is news.
		local isLit = card ~= nil and face.LitAt ~= nil and not isReeling
		upgradePodPieces.Tint(
			made,
			index,
			if isLit then colorOf(face.Rarity) else upgradePodPieces.Palette.Dark,
			isLit and face.Rarity >= LIGHT_RARITY and out > 0.5 and not face.SinkAt,
			out > 0.4 and not face.SinkAt
		)
	end

	-- Its prompt: a vase up, lit and still, nothing asked, and this player not at their weapon pad (padPrompt).
	local canPrompt = isOpen
		and not current.GoneAt
		and hand ~= nil
		and face.IsUp
		and not face.SinkAt
		and not face.SpinAt
		and askedFace == nil
		and not padPrompt.IsInReach
	if index ~= DIE_FACE then canPrompt = canPrompt and card ~= nil and face.LitAt ~= nil end
	if face.Prompt.Enabled ~= canPrompt then face.Prompt.Enabled = canPrompt end
end

-- The tip over the vase this player's prompt is up on, as at the trader's stall: what it does, its rarity, whether it is
-- new to this run or the level it takes it to, and that it is hot. Set only when what it tells of changes or its vase
-- has moved off it.
local function stepTip(current: TShown?)
	local near: TFace? = nil
	if current and hand and not askedFace then
		for _, face in faces do
			if face.IsHovered and face.Held and face.Card and face.LitAt and face.Prompt.Enabled then near = face end
		end
	end
	local held = if near then near.Held else nil
	local card = if near then near.Card else nil
	local upgrade = if card then UPGRADES[card.Id] else nil
	if not near or not held or not card or not upgrade then
		if tipFace ~= 0 then
			tipFace, tipCard = 0, nil
			nearTip.Set(TIP, nil)
		end
		return
	end

	local isHot = not near.IsQuenched and card.Rarity ~= near.Rarity
	local at = held.Item.Position + UP * (upgradeVase.BOX.Top + Tune.NAME_UP)
	local isSame = tipFace == near.Index and tipCard == card and tipRarity == near.Rarity and tipIsHot == isHot
	if isSame and (at - tipAt).Magnitude < Tune.TIP_STEP then return end
	tipFace, tipCard, tipRarity, tipIsHot, tipAt = near.Index, card, near.Rarity, isHot, at
	local look = RARITIES[near.Rarity]
	local level = if card.Level > 1 then Translate.F("LV {level}", { level = card.Level }) else Translate.T("NEW")
	nearTip.Set(TIP, {
		Info = {
			Title = string.upper(upgrade.Name),
			Tag = look.Text,
			Accent = look.Accent,
			IsInk = look.IsInk,
			Line = UpgradesCore.Describe(upgrade, near.Rarity, Translate.T),
			Foot = if isHot then `{level}, {Translate.T("HOT +1")}` else level,
		},
		At = at,
		Around = 0,
	})
end

-- The orbs in flight: each on its arc to its taker, and on arrival the level-up on their body.
local function stepFlights()
	for i = #flights, 1, -1 do
		local flight = flights[i]
		local u = math.clamp((podClock - flight.At) / Tune.FLY_SECONDS, 0, 1)
		local root = Context.RootOf(flight.Player)
		local target = if root then root.Position else flight.From
		local at = flight.From:Lerp(target, 1 - (1 - u) ^ 2) + UP * (Tune.FLY_ARC * 4 * u * (1 - u))
		upgradePodFx.PlaceOrb(flight.Orb, at, u * 9)
		if u < 1 then continue end
		table.remove(flights, i)
		upgradePodFx.FreeOrb(flight.Orb, flight.Color, flight.Rarity)
		if root then
			upgradeFx.Cast(root, flight.Rarity)
			SoundsCore.PlayNamedOnPart(BODY_SOUNDS, "LevelUp", root)
		end
	end
end

-- The vases that opened, after their faces have placed them, and what they threw until it has drained.
local function stepOpenings()
	local view = Workspace.CurrentCamera
	if #openings == 0 or not view then return end
	vaseOpen.Step(openings, frameDt, view.CFrame.Position)
	for index = #openings, 1, -1 do
		if vaseOpen.IsDone(openings[index]) then table.remove(openings, index) end
	end
end

-- Once a frame, `dt` real seconds on: everything it draws, on the match's clock.
function upgradePodShow.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	podClock += dt
	frameDt = dt
	upgradePodFx.Step(TimeCore.TimeScale)
	boreFx.Step(TimeCore.TimeScale)
	domeFx.Step(TimeCore.TimeScale)
	upgradeFx.Step()
	stepFlights()
	stepPressSound()
	if askedFace and os.clock() - askedAt > Tune.ASK_TIMEOUT then askedFace = nil end

	local current, made, madeRunner = shown, pod, runner
	stepTip(current)
	if not current or not made or not madeRunner then
		stepOpenings()
		return
	end
	local age = ageOf(current)
	if not current.IsLanded then
		if age < 0 then
			stepFall(current, made, madeRunner, age)
			stepOpenings()
			return
		end
		land(current, made)
	end
	stepDown(current, made, madeRunner, age)
	local isOpen = age >= UpgradesCore.POD_OPEN_SECONDS - Tune.DOOR_EARLY
	for _, face in faces do
		stepFace(current, made, face, isOpen)
	end

	stepOpenings()

	marker.IsHot(current.IsHot)
	local left = if current.IsHot then current.HotSeconds - age else current.Seconds - age
	marker.Seconds(math.max(0, math.ceil(left)))
	local punch = if current.IsHot and left < Tune.HOT_TICKS then math.round((left % 1) ^ 3 * 20) / 20 else 0
	if marker.Punch() ~= punch then marker.Punch(punch) end
	if not current.GoneAt and hand == nil and #flights == 0 then marker.Owed(0) end

	if current.IsAway then upgradePodShow.Drop() end
end

-- Where it stands while it holds a hand for this player, nil in the air, on its way out or with nothing left for them.
function upgradePodShow.Waiting(): Vector3?
	local current = shown
	if not current or not current.IsLanded or current.GoneAt or marker.Owed() == 0 then return nil end
	return current.At
end

-- Told to go: its cards sink, its doors shut and it lifts off (still in the sky, it burns up where it is).
function upgradePodShow.Gone()
	local current = shown
	if not current then return end
	if not current.IsLanded then
		local made = pod
		-- In a cave it is still in the rock, or as good as.
		if made and not current.Bore then meteorFx.BurnUp(made.Heart.Position) end
		upgradePodShow.Drop()
		return
	end
	current.GoneAt = podClock
	if current.Dome then
		domeFx.Burst(current.Dome)
		current.Dome = nil
	end
	upgradePodShow.ClearHand()
	marker.Owed(0)
	padPrompt.ClearPod("UpgradePod")
	for _, face in faces do
		if face.IsUp then putBack(face) end
	end
end

local function newPrompt(index: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = `UpgradePod{index}`
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = if index == DIE_FACE then Translate.Mark("REROLL") else Translate.Mark("TAKE")
	prompt.ObjectText = ""
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	-- X and the face buttons are abilities and the jump; the stick's press is free.
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = Tune.PROMPT_HOLD
	prompt.MaxActivationDistance = Tune.PROMPT_REACH
	-- Never through a wall; the pod's own parts take no ray (CanQuery off), so they never hide its prompts.
	prompt.RequiresLineOfSight = true
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = false
	return prompt
end

-- Its faces and their prompts, made once. `onTriggered` runs as a face's prompt is held through.
function upgradePodShow.Init(onTriggered: (face: TFace) -> ())
	for index = 1, FACES do
		local face: TFace = {
			Index = index,
			Held = nil,
			Opening = nil,
			IsEmpty = false,
			Prompt = newPrompt(index),
			Card = nil,
			Pending = nil,
			HasPending = false,
			DoorOpenAt = nil,
			DoorCloseAt = nil,
			DoorFrom = 0,
			IsSlammed = false,
			RiseAt = nil,
			SinkAt = nil,
			SpinAt = nil,
			Reeled = 0,
			IsUp = false,
			Rarity = 1,
			Rank = 0,
			LitAt = nil,
			Flash = 0,
			Out = 0,
			LastOut = 0,
			Turn = 0,
			TurnSpeed = 0,
			Pop = 0,
			PopSpeed = 0,
			Kick = 0,
			KickSpeed = 0,
			Press = 0,
			Wind = 0,
			Yaw = 0,
			IsHovered = false,
			IsPressed = false,
			QuenchAt = nil,
			IsQuenched = false,
		}
		faces[index] = face
		face.Prompt.Triggered:Connect(function()
			onTriggered(face)
		end)
		face.Prompt.PromptShown:Connect(function()
			upgradePodShow.Hover(index, true)
			vaseSound("Look", index)
		end)
		face.Prompt.PromptHidden:Connect(function()
			upgradePodShow.Hover(index, false)
		end)
		face.Prompt.PromptButtonHoldBegan:Connect(function()
			upgradePodShow.Press(index, true)
		end)
		face.Prompt.PromptButtonHoldEnded:Connect(function()
			upgradePodShow.Press(index, false)
		end)
		if index ~= DIE_FACE then Context.DrawPrompt(face.Prompt.Name, nil, { Around = Tune.PROMPT_AROUND }) end
	end
	Context.DrawPrompt(`UpgradePod{DIE_FACE}`, EIcons.Dice, { Around = 0, SubLead = EIcons.GoldCoin })
	return podOf()
end

return upgradePodShow
