--!nonstrict
-- The upgrade pod as this client draws it (UpgradePickController feeds it the server's word, and
-- `Assets/effects/upgradepod` films it through this module): its gold landing zone, its fall from orbit on fire
-- punching shock rings through the air, its landing in the meteor's blast and crater (meteorFx), settling, steaming and
-- cooling, its power coming on strip by strip, its doors slamming down into ramps and this player's own three cards
-- (upgradeCard, on SurfaceGuis) and the reroll die coming up out of its bays, sinking and rising again for the next
-- hand, spinning for a redeal, a card taken flying into its taker (upgradeFx) or an orb to a teammate, the marker over
-- it, and its shutting and lift-off on its fire. Its prompts are made here; what pressing one does is the
-- controller's. Each card out turns on a spring toward this player (so the ones to the sides are read too) and pops
-- toward them when its prompt is up. While it is hot its cards show one rarity higher (UpgradesCore.RarityAt), as the
-- server gives them, and it shows: flames up its corners, its glow on the floor, a warmed hull, each card's HOT tag,
-- fuse, glow and embers, a tick and flare on each of its last seconds, and as it cools each card doused in turn.
--
-- What the world round it does (the camera, the pad, the prompts' look, the bodies it flies to) comes through Context,
-- which the controller fills and a film fakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local fallLean = require(script.Parent.fallLean)
local meteorFx = require(script.Parent.meteorFx)
local padPrompt = require(script.Parent.padPrompt)
local skyExit = require(script.Parent.skyExit)
local upgradeCard = require(script.Parent.upgradeCard)
local upgradeFx = require(script.Parent.upgradeFx)
local upgradePodFx = require(script.Parent.upgradePodFx)
local upgradePodPieces = require(script.Parent.upgradePodPieces)
local diceFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.diceFx)
local domeFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.domeFx)
local uiSounds = require(script.Parent.Parent.Parent.GlobalClient.Utils.uiSounds)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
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
	-- An item comes up RISE_AFTER its door is down on a spring (RISE_RATE, RISE_FREQUENCY: a little overshoot), a card
	-- face down, turning over and sweeping RISE_SWEEP rad on round into place, and sinks back over SINK_SECONDS (turning
	-- face down again) when its card is swapped or done.
	RISE_AFTER = 0.06,
	RISE_SWEEP = 1.3,
	RISE_RATE = 6,
	RISE_FREQUENCY = 9,
	SINK_SECONDS = 0.16,
	-- Out, a card bobs BOB studs at BOB_RATE rad a second (each a beat apart) and the die turns DIE_RATE rad a second.
	BOB = 0.16,
	BOB_RATE = 2.2,
	DIE_RATE = 1.1,
	-- A redeal: each card spins SPIN_TURNS turns over SPIN_SECONDS, SPIN_STAGGER after the last, its new card swapped
	-- in as its back is to the eye on its last turn; the die tumbles with it.
	SPIN_TURNS = 3,
	SPIN_SECONDS = 0.7,
	SPIN_STAGGER = 0.1,
	-- A card taken flies into its taker over FLY_SECONDS on an arc FLY_ARC studs high, shrinking to FLY_SHRINK, turning
	-- FLY_TURNS turns; a teammate's (and one the server picked) as an orb.
	FLY_SECONDS = 0.42,
	FLY_ARC = 5,
	FLY_SHRINK = 0.18,
	FLY_TURNS = 1.5,
	PICK_PUNCH = 3,
	PICK_PUNCH_SECONDS = 0.3,
	-- A pick asked and not answered this long is let go (the prompt comes back).
	ASK_TIMEOUT = 2,
	-- A card's flash fades over FLASH_SECONDS; a glare sweeps across a card out every GLARE_EVERY seconds, each card a
	-- beat apart.
	FLASH_SECONDS = 0.35,
	GLARE_EVERY = 2.6,
	GLARE_SECONDS = 0.55,
	-- Shut, it lifts off LIFT_DELAY after its doors start to close, climbing at LIFT_ACCEL studs a second a second,
	-- and leaves after LIFT_SECONDS (skyExit: gone if out of sight, else shrunk into the sky).
	LIFT_DELAY = 0.45,
	LIFT_ACCEL = 60,
	LIFT_SECONDS = 2.4,
	-- A player standing where it lands is put this far out of its middle (its body is solid).
	CLEAR_OUT = 6.5,
	-- Its prompts: within this reach of a face (a little short of the server's), held this long.
	PROMPT_REACH = 6.5,
	PROMPT_HOLD = 0.25,
	-- Its standing loop (PodHum) fades in over HUM_FADE_IN when power turns on and out over HUM_FADE_OUT on lift-off.
	HUM_FADE_IN = 0.5,
	HUM_FADE_OUT = 0.45,
	-- A card out turns toward this player on a spring (TURN_HZ, TURN_DAMP: a little overshoot), at most TURN_MAX rad,
	-- less as they go round behind it (full to TURN_FADE_FROM off its face, none past TURN_FADE_TO), sliding SLIDE studs
	-- toward them and PUSH out from the pod as it turns, clear of the corner fins.
	TURN_MAX = math.rad(58),
	TURN_FADE_FROM = math.rad(135),
	TURN_FADE_TO = math.rad(170),
	TURN_HZ = 1.4,
	TURN_DAMP = 0.55,
	SLIDE = 0.9,
	PUSH = 1,
	-- Its prompt up, it pops POP_OUT studs toward its player and POP_UP up, on a springier spring.
	POP_HZ = 2.6,
	POP_DAMP = 0.4,
	POP_OUT = 0.75,
	POP_UP = 0.25,
	-- Its heat's last HOT_TICKS seconds each tick and flare, the tick rising TICK_RISE a second.
	HOT_TICKS = 3,
	TICK_RISE = 0.15,
	-- Cooling, each card is doused QUENCH_STAGGER after the last: it drops QUENCH_DIP studs, droops QUENCH_TIP rad and
	-- shudders QUENCH_SHAKE studs, settling over QUENCH_SECONDS.
	QUENCH_STAGGER = 0.09,
	QUENCH_DIP = 0.55,
	QUENCH_TIP = 0.22,
	QUENCH_SHAKE = 0.12,
	QUENCH_FREQUENCY = 13,
	QUENCH_DECAY = 6,
	QUENCH_SECONDS = 0.8,
})

-- How far a redeal's spin has turned (rad) as its back is to the eye on its last turn.
local SPIN_SWAP = (Tune.SPIN_TURNS - 0.5) * 2 * math.pi
-- The beacon spring's decay rate, its damped angular frequency and its sine's weight.
local BEACON_DECAY = Tune.BEACON_DAMP * 2 * math.pi * Tune.BEACON_HZ
local BEACON_RING = 2 * math.pi * Tune.BEACON_HZ * math.sqrt(1 - Tune.BEACON_DAMP * Tune.BEACON_DAMP)
local BEACON_SINE = BEACON_DECAY / BEACON_RING
-- The turn's and the pop's springs, as stiffness and damping.
local TURN_STIFFNESS = (2 * math.pi * Tune.TURN_HZ) ^ 2
local TURN_DAMPING = 2 * Tune.TURN_DAMP * 2 * math.pi * Tune.TURN_HZ
local POP_STIFFNESS = (2 * math.pi * Tune.POP_HZ) ^ 2
local POP_DAMPING = 2 * Tune.POP_DAMP * 2 * math.pi * Tune.POP_HZ
-- The heat on a card in steps of a fuse's px or so (a SurfaceGui lays out again on each write).
local HEAT_STEPS = 300

-- Its cues under Sounds.Events (PodWarn, PodFall, PodLand, PodCharge, PodPowerOn, PodHum, PodUnlatch, PodDoorSlam,
-- PodCardFly, PodCool, PodDoorClose, PodLiftOff), plus the cards' own (uiSounds) and body level-up (Upgrades).
local EVENT_SOUNDS = "Events"
local BODY_SOUNDS = "Upgrades"
-- A card this rare stands a light up out of its pad.
local LIGHT_RARITY = ERarities.Rare

type THand = NetworkTypes.Server_Upgrades_Hand
type TCard = UpgradesCore.TCard
-- What a card face is told, and whether it is drawn.
export type TCardSources = upgradeCard.TCardState & { IsShown: vide.Source<boolean> }
-- A face as drawn: its card (nil on the die's face and an empty one), its door and its item's motions, each a clock
-- on podClock (nil when not running).
export type TFace = {
	Index: number,
	Sources: TCardSources?,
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
	FlyAt: number?,
	FlyRarity: number,
	-- The streak in its rarity that follows its card on its flight.
	FlyOrb: upgradePodFx.TOrb?,
	IsUp: boolean,
	-- The share out it was last drawn at, for a sink from where it is.
	Out: number,
	-- Its turn toward this player (rad) and the pop of its prompt being up (0 to 1), each with its spring's speed.
	Turn: number,
	TurnSpeed: number,
	Pop: number,
	PopSpeed: number,
	-- When it is doused as its pod cools (podClock), and whether it has been; what its card throws while hot.
	QuenchAt: number?,
	IsQuenched: boolean,
	HeatKit: upgradePodFx.TCardHeat?,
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

type TShown = {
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
-- This player's hand at the pod, the face a pick was asked at and when (os.clock).
local hand: THand? = nil
local askedFace: number? = nil
local askedAt = 0
-- A match-scaled clock for its own motions, and the frame's step on it.
local podClock = 0
local frameDt = 0
-- Where the strips' sparks fly as a level lights, refilled each time.
local reusableSpots: { Vector3 } = {}
local random = Random.new()

-- What the world round it does, filled by its owner: the camera's shake and lens punch, the pad's rumble, a prompt drawn
-- in the house look by name with a picture (an EIcons name), and the root of a player's body (nil: this player's).
upgradePodShow.Context = {
	Shake = function(_magnitude: number, _roughness: number, _seconds: number) end,
	Punch = function(_degrees: number, _seconds: number) end,
	Rumble = function(_amplitude: number, _seconds: number) end,
	DrawPrompt = function(_name: string, _picture: string?) end,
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

-- The faces as drawn, each with its card's sources (nil on the die's) and its prompt.
upgradePodShow.Faces = faces

local function play(group: string, name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(group, name, at)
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

-- Writes `card` (or none) on face `face`: its sources, its prompt's words and picture.
local function writeFace(face: TFace, card: TCard?)
	face.Card = card
	local sources = face.Sources
	if not sources or not card then return end
	local data = UPGRADES[card.Id]
	local rarity = rarityOf(shown, card)
	sources.Id(card.Id)
	sources.Level(card.Level)
	sources.Rarity(rarity)
	sources.IsRevealed(false)
	if data then
		face.Prompt.ActionText = string.upper(data.Name)
		Context.DrawPrompt(face.Prompt.Name, data.Icon)
	end
	local look = RARITIES[rarity]
	face.Prompt.ObjectText = if look then look.Text else ""
end

-- The words on each prompt as the hand and the heat stand.
local function writePrompts()
	for _, face in faces do
		local card = face.Card
		if face.Index == DIE_FACE then
			face.Prompt.ObjectText = if hand then Translate.F("{price} GOLD", { price = hand.RerollPrice }) else ""
		elseif card then
			local rarity = RARITIES[rarityOf(shown, card)]
			face.Prompt.ObjectText = if rarity then rarity.Text else ""
		end
	end
end

-- Shows `newHand`'s cards on their faces: straight in a face whose item is in its bay, after its sink or spin in one
-- that is out, after its flight in one flying.
local function showHand(newHand: THand, isReroll: boolean)
	for index = 1, CARD_FACES do
		local face = faces[index]
		local card = newHand.Cards[index]
		face.Pending = card
		face.HasPending = true
		if isReroll and face.IsUp then
			face.SpinAt = podClock + (index - 1) * Tune.SPIN_STAGGER
		elseif face.FlyAt then
			continue
		elseif face.IsUp or face.RiseAt then
			face.SinkAt = podClock
		end
	end
	if isReroll then faces[DIE_FACE].SpinAt = podClock end
	writePrompts()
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
	if newHand.IsReroll then uiSounds.Play("ReelStart") end
	showHand(newHand, newHand.IsReroll)
end

-- The hand is closed (picked, or taken back with the pod).
function upgradePodShow.ClearHand()
	hand = nil
	askedFace = nil
end

-- A pick was asked at face `index`: its prompts wait for the answer, and its card flashes.
function upgradePodShow.Ask(index: number)
	askedFace = index
	askedAt = os.clock()
	local sources = faces[index] and faces[index].Sources
	if sources then sources.Flash(1) end
end

-- Starts a card's flight from face `index` to `player` (nil: this player), taken at `rarity`: this player's own card
-- itself, anyone else's (or one the server picked) as an orb.
function upgradePodShow.Fly(player: Player?, index: number, rarity: number, isAuto: boolean)
	local made = pod
	if not made then return end
	local face = faces[index]
	local _, middle = upgradePodPieces.FaceAt(made, math.clamp(index, 1, FACES))
	play(EVENT_SOUNDS, "PodCardFly", middle)
	if player == nil and not isAuto and face and not face.FlyAt then
		face.Prompt.Enabled = false
		face.FlyAt = podClock
		face.FlyRarity = rarity
		face.FlyOrb = upgradePodFx.NewOrb(upgradeCard.RarityColor(rarity))
		face.IsUp = false
		return
	end

	local color = upgradeCard.RarityColor(rarity)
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

-- The pod's model and runner, made once and kept.
local function podOf(): (upgradePodPieces.TPod, upgradePodFx.TRunner)
	local made = pod
	if not made then
		made = upgradePodPieces.New(upgradeCard.CANVAS, cupDie())
		pod = made
		for _, face in faces do
			local drawn = made.Faces[face.Index]
			face.Prompt.Parent = drawn.PromptAt
			if face.Sources then
				-- Its top edge: the card's drawn half height, of the part sized to the whole canvas.
				local top = drawn.ItemSize.Y * upgradeCard.SIZE.Y / upgradeCard.CANVAS.Y / 2
				face.HeatKit = upgradePodFx.NewCardHeat(drawn.Item, top)
			end
		end
		marker.Adornee(made.Beacon)
	end
	local madeRunner = runner or upgradePodFx.NewRunner()
	runner = madeRunner
	return made, madeRunner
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
		face.FlyAt = nil
		if face.FlyOrb then
			upgradePodFx.FreeOrb(face.FlyOrb, upgradePodPieces.Palette.Gold, 1)
			face.FlyOrb = nil
		end
		face.IsUp = false
		face.Out = 0
		face.Turn, face.TurnSpeed, face.Pop, face.PopSpeed = 0, 0, 0, 0
		face.QuenchAt = nil
		face.IsQuenched = false
		face.Prompt.Enabled = false
		if face.HeatKit then upgradePodFx.CardHeat(face.HeatKit, 0) end
		local sources = face.Sources
		if sources then
			sources.IsShown(false)
			sources.Heat(0)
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
	for _, face in faces do
		if face.Sources then face.Sources.HotSeconds(hotSeconds) end
	end
	local current: TShown = {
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
	end
	upgradePodPieces.ShowShield(made, not current.IsLanded)
	upgradePodPieces.Heat(made, 1)
	upgradePodPieces.NozzleHeat(made, 0)
	upgradePodPieces.Power(made, if current.IsPowered then 4 else 0, if current.IsPowered then 1 else 0)
	upgradePodPieces.BeaconLift(made, if current.IsPowered then upgradePodPieces.BEACON_LIFT else 0)
	for index = 1, FACES do
		upgradePodPieces.Door(made, index, 0)
		upgradePodPieces.ItemReset(made, index)
		upgradePodPieces.Tint(made, index, upgradePodPieces.Palette.Dark, false)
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
	meteorFx.Land(current.At, Tune.LAND_RADIUS, false, Tune.CRATER_HOLD)
	upgradePodFx.Land(current.At)
	play(EVENT_SOUNDS, "PodLand", current.At)
	feel(current.At, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_PUNCH, Tune.LAND_PUNCH_SECONDS)
	clearFoot(current.At)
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
		if face.Sources then face.QuenchAt = podClock + (face.Index - 1) * Tune.QUENCH_STAGGER end
	end
	writePrompts()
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
	if gone and podClock - gone >= Tune.LIFT_DELAY then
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
	if gone and podClock - gone >= Tune.LIFT_DELAY + Tune.LIFT_SECONDS then frame = leave(current, made, frame) end
	upgradePodPieces.PlaceFrame(made, frame)

	-- Heat: white-hot down to cooled over its hot seconds, a tick and a flare on each of its last, a hiss as it goes and
	-- each card doused in turn.
	local heat = 1 - math.clamp(age / current.HotSeconds, 0, 1)
	upgradePodPieces.Heat(made, heat ^ 0.6)
	upgradePodFx.Run(madeRunner, current.FootFrame, false, if current.IsLifting then 0 else heat)
	if current.IsHot then
		local whole = math.ceil(current.HotSeconds - age)
		if whole < current.HotTick then
			current.HotTick = whole
			if whole >= 1 and whole <= Tune.HOT_TICKS and not current.GoneAt then
				upgradePodFx.Flare(madeRunner)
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

-- A card out turned toward this player on its spring, slid toward them and pushed out from the pod as it turns, popped
-- toward them while its prompt is up, and shuddering down as it is doused: (turn, shift, tip) for upgradePodPieces.Item.
local function aimCard(made: upgradePodPieces.TPod, face: TFace, out: number): (number, Vector3, number)
	local root = Context.RootOf(nil)
	local target = 0
	if root and face.IsUp and not face.SinkAt then
		local bearing = upgradePodPieces.Bearing(made, face.Index, root.Position)
		local behind = (math.abs(bearing) - Tune.TURN_FADE_FROM) / (Tune.TURN_FADE_TO - Tune.TURN_FADE_FROM)
		target = math.clamp(bearing, -Tune.TURN_MAX, Tune.TURN_MAX) * (1 - math.clamp(behind, 0, 1))
	end
	face.TurnSpeed += (TURN_STIFFNESS * (target - face.Turn) - TURN_DAMPING * face.TurnSpeed) * frameDt
	face.Turn += face.TurnSpeed * frameDt
	local sources = face.Sources
	local hover = if sources then sources.Hover() else 0
	face.PopSpeed += (POP_STIFFNESS * (hover - face.Pop) - POP_DAMPING * face.PopSpeed) * frameDt
	face.Pop += face.PopSpeed * frameDt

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
	local shift = Vector3.new(
		-across * (Tune.SLIDE + Tune.POP_OUT * pop) + shake,
		Tune.POP_UP * pop + dip,
		-(1 - along) * Tune.PUSH - along * Tune.POP_OUT * pop
	) * share

	return turn, shift, tip * share
end

-- Its card doused as its pod cools: its rarity back down with a flash, steam and ash off it and a falling tick.
local function quench(made: upgradePodPieces.TPod, face: TFace)
	face.IsQuenched = true
	local sources, card = face.Sources, face.Card
	if not sources or not card then return end
	sources.Rarity(card.Rarity)
	sources.Flash(1)
	if not face.IsUp or face.FlyAt then return end
	if face.HeatKit then upgradePodFx.Quench(face.HeatKit) end
	local _, middle = upgradePodPieces.FaceAt(made, face.Index)
	SoundsCore.PlayWorldClimb("UI.Shared", "Count", middle, 0.85 - 0.08 * (face.Index - 1))
end

-- One face's item: its way out (rise, sink, spin), its flight, its card shown, its tint and its door.
local function stepFace(current: TShown, made: upgradePodPieces.TPod, face: TFace, isOpen: boolean)
	local index = face.Index
	local sources = face.Sources
	local wantsOpen = isOpen and not current.GoneAt and (hand ~= nil or face.FlyAt ~= nil or face.IsUp)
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
	if hand == nil and face.IsUp and not face.SinkAt and not face.SpinAt then
		face.SinkAt = podClock
		face.Pending = nil
		face.HasPending = true
	end
	-- What is to be shown comes in once its item is in its bay.
	if face.HasPending and not face.SinkAt and not face.FlyAt and not face.SpinAt and not face.IsUp then
		face.HasPending = false
		writeFace(face, face.Pending)
		face.Pending = nil
	end
	local hasItem = if index == DIE_FACE then hand ~= nil else face.Card ~= nil
	if hasItem and face.IsSlammed and not face.IsUp and not face.RiseAt and not face.SinkAt and not face.FlyAt then
		face.RiseAt = podClock + Tune.RISE_AFTER
	end

	-- Its flight into this player.
	local flyAt = face.FlyAt
	if flyAt then
		local u = math.clamp((podClock - flyAt) / Tune.FLY_SECONDS, 0, 1)
		local _, middle, outward = upgradePodPieces.FaceAt(made, index)
		local root = Context.RootOf(nil)
		local target = if root then root.Position else middle
		local eased = 1 - (1 - u) ^ 2
		local at = middle:Lerp(target, eased) + UP * (Tune.FLY_ARC * 4 * u * (1 - u))
		-- Its face out of the pod as it was held, turning over as it goes.
		local frame = CFrame.lookAt(at, at + outward) * CFrame.Angles(0, Tune.FLY_TURNS * 2 * math.pi * eased, 0)
		upgradePodPieces.ItemWorld(made, index, frame, 1 + (Tune.FLY_SHRINK - 1) * u)
		local orb = face.FlyOrb
		if orb then upgradePodFx.PlaceOrb(orb, at, u * 9) end
		if u >= 1 then
			face.FlyAt = nil
			if orb then
				face.FlyOrb = nil
				upgradePodFx.FreeOrb(orb, upgradeCard.RarityColor(face.FlyRarity), face.FlyRarity)
			end
			face.RiseAt = nil
			face.Out = 0
			face.Turn, face.TurnSpeed, face.Pop, face.PopSpeed = 0, 0, 0, 0
			face.Card = nil
			upgradePodPieces.ItemReset(made, index)
			if sources then sources.IsShown(false) end
			if root then
				upgradeFx.Cast(root, face.FlyRarity)
				SoundsCore.PlayNamedOnPart(BODY_SOUNDS, "LevelUp", root)
				upgradePodFx.Reveal(root.Position, upgradeCard.RarityColor(face.FlyRarity), face.FlyRarity)
			end
			Context.Punch(Tune.PICK_PUNCH, Tune.PICK_PUNCH_SECONDS)
			Context.Rumble(0.35, 0.15)
		end
		return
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
			elseif face.Card then
				local rarity = rarityOf(current, face.Card)
				local _, middle = upgradePodPieces.FaceAt(made, index)
				upgradePodFx.Reveal(middle, upgradeCard.RarityColor(rarity), rarity)
				uiSounds.Play("DealPod")
				if index == rarestFace(current) then uiSounds.Reveal(rarity) end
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
			out = 0
		end
	elseif not riseAt then
		out = 0
	end
	if not sinkAt then face.Out = out end

	local spin = 0
	local spinAt = face.SpinAt
	if spinAt and podClock >= spinAt then
		local u = math.clamp((podClock - spinAt) / Tune.SPIN_SECONDS, 0, 1)
		spin = Tune.SPIN_TURNS * 2 * math.pi * (1 - (1 - u) ^ 3)
		if spin >= SPIN_SWAP and face.HasPending then
			face.HasPending = false
			writeFace(face, face.Pending)
			face.Pending = nil
			if face.Card and sources then
				sources.IsRevealed(true)
				sources.Flash(1)
				local rarity = rarityOf(current, face.Card)
				local _, middle = upgradePodPieces.FaceAt(made, index)
				upgradePodFx.Reveal(middle, upgradeCard.RarityColor(rarity), rarity)
				uiSounds.Count(index - 1)
			end
		end
		if u >= 1 then face.SpinAt = nil end
	end
	local bob = Tune.BOB * math.clamp(out, 0, 1) * math.sin(podClock * Tune.BOB_RATE + index * 1.7)
	if index == DIE_FACE then
		spin += podClock * Tune.DIE_RATE
		upgradePodPieces.Item(made, index, out, spin, bob)
	else
		-- Coming up, it turns over and sweeps round into place.
		spin += (math.pi + Tune.RISE_SWEEP) * (1 - math.clamp(out, 0, 1))
		if face.QuenchAt and not face.IsQuenched and podClock >= face.QuenchAt then quench(made, face) end
		local turn, shift, tip = aimCard(made, face, out)
		upgradePodPieces.Item(made, index, out, spin, bob, turn, shift, tip)
	end

	-- Its card's face, glare, heat and tint: its rarity as its face shows it (a card waits for its douse to drop).
	local card = face.Card
	local rarity = if card and sources then sources.Rarity() elseif card then rarityOf(current, card) else 0
	if sources then
		-- Its heat: the pod's heat left until it is doused (a hair over 0 while its douse waits its turn).
		local heat = 0
		if card and not face.IsQuenched and (current.IsHot or face.QuenchAt) then
			local left = 1 - ageOf(current) / current.HotSeconds
			heat = math.max(math.round(left * HEAT_STEPS) / HEAT_STEPS, 1 / HEAT_STEPS)
		end
		if sources.Heat() ~= heat then sources.Heat(heat) end
		if face.HeatKit then
			local isThrowing = heat > 0 and out > 0.4 and not face.SinkAt and math.cos(spin) > 0
			upgradePodFx.CardHeat(face.HeatKit, if isThrowing then heat else 0)
		end
		local isShown = card ~= nil and (out > 0.02 or door > 0.05)
		sources.IsShown(isShown)
		-- Its ribbon slaps in as its face first turns out.
		if math.cos(spin) > 0 and not sources.IsRevealed() then sources.IsRevealed(true) end
		sources.Flash(math.max(sources.Flash() - frameDt / Tune.FLASH_SECONDS, 0))
		local glare = ((podClock + index * 0.6) % Tune.GLARE_EVERY) / Tune.GLARE_SECONDS
		sources.GlareAt(if glare <= 1 then glare * 2.4 - 1.2 else -2)
	end
	if index == DIE_FACE then
		upgradePodPieces.Tint(
			made,
			index,
			if hand then upgradePodPieces.Palette.Gold else upgradePodPieces.Palette.Dark,
			false
		)
	else
		local color = if card then upgradeCard.RarityColor(rarity) else upgradePodPieces.Palette.Dark
		upgradePodPieces.Tint(made, index, color, card ~= nil and rarity >= LIGHT_RARITY and out > 0.5)
	end

	-- Its prompt: a card up and still, nothing asked, and this player not at their weapon pad (padPrompt).
	local canPrompt = isOpen
		and not current.GoneAt
		and hand ~= nil
		and face.IsUp
		and not face.SinkAt
		and not face.SpinAt
		and askedFace == nil
		and not padPrompt.IsInReach
	if index ~= DIE_FACE then canPrompt = canPrompt and card ~= nil end
	if face.Prompt.Enabled ~= canPrompt then face.Prompt.Enabled = canPrompt end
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

-- Once a frame, `dt` real seconds on: everything it draws, on the match's clock.
function upgradePodShow.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	podClock += dt
	frameDt = dt
	upgradePodFx.Step(TimeCore.TimeScale)
	domeFx.Step(TimeCore.TimeScale)
	upgradeFx.Step()
	stepFlights()
	if askedFace and os.clock() - askedAt > Tune.ASK_TIMEOUT then askedFace = nil end

	local current, made, madeRunner = shown, pod, runner
	if not current or not made or not madeRunner then return end
	local age = ageOf(current)
	if not current.IsLanded then
		if age < 0 then
			stepFall(current, made, madeRunner, age)
			return
		end
		land(current, made)
	end
	stepDown(current, made, madeRunner, age)
	local isOpen = age >= UpgradesCore.POD_OPEN_SECONDS - Tune.DOOR_EARLY
	for _, face in faces do
		stepFace(current, made, face, isOpen)
	end

	marker.IsHot(current.IsHot)
	local left = if current.IsHot then current.HotSeconds - age else current.Seconds - age
	marker.Seconds(math.max(math.ceil(left), 0))
	local punch = if current.IsHot and left < Tune.HOT_TICKS then math.round((left % 1) ^ 3 * 20) / 20 else 0
	if marker.Punch() ~= punch then marker.Punch(punch) end
	if not current.GoneAt and hand == nil and #flights == 0 then marker.Owed(0) end

	if current.IsAway then upgradePodShow.Drop() end
end

-- Told to go: its cards sink, its doors shut and it lifts off (still in the sky, it burns up where it is).
function upgradePodShow.Gone()
	local current = shown
	if not current then return end
	if not current.IsLanded then
		local made = pod
		if made then meteorFx.BurnUp(made.Heart.Position) end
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
		if face.IsUp then face.SinkAt = podClock end
	end
end

local function newPrompt(index: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = `UpgradePod{index}`
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = if index == DIE_FACE then Translate.Mark("REROLL") else ""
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
		local sources: TCardSources? = nil
		if index ~= DIE_FACE then
			sources = {
				Id = source(0),
				Level = source(1),
				Rarity = source(1),
				IsRevealed = source(false),
				Hover = source(0),
				GlareAt = source(-2),
				Shade = source(0),
				Flash = source(0),
				IsPadHeld = source(false),
				IsShown = source(false),
				Heat = source(0),
				HotSeconds = source(UpgradesCore.HotSeconds(UpgradesCore.HANDS_PER_POD)),
			}
		end
		local face: TFace = {
			Index = index,
			Sources = sources,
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
			FlyAt = nil,
			FlyRarity = 1,
			FlyOrb = nil,
			IsUp = false,
			Out = 0,
			Turn = 0,
			TurnSpeed = 0,
			Pop = 0,
			PopSpeed = 0,
			QuenchAt = nil,
			IsQuenched = false,
			HeatKit = nil,
		}
		faces[index] = face
		face.Prompt.Triggered:Connect(function()
			onTriggered(face)
		end)
		face.Prompt.PromptShown:Connect(function()
			if sources then sources.Hover(1) end
			SoundsCore.PlayUINamed("UI.UpgradePick", "Hover")
		end)
		face.Prompt.PromptHidden:Connect(function()
			if sources then sources.Hover(0) end
		end)
	end
	Context.DrawPrompt(`UpgradePod{DIE_FACE}`, EIcons.Dice)
	return podOf()
end

return upgradePodShow
