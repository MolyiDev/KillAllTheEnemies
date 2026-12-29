-- The tutorial's story after the landing (PlanTutorial.md section 3), as both sides read it: the beats a client tells
-- (EBeats), the steps the server tells (ESteps) and the numbers both draw and check by.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)

local TutorialCore = {}

-- The story told by its waves, 1 to 20 (PlanTutorial.md section 3a): off in the live game until the user has seen it,
-- where everything is as it was with it off.
TutorialCore.COUNTS_WAVES = RunService:IsStudio() or EPlaceIds.IsTest

-- What a client tells the server (Cutscenes.TutorialBeat): the intro's, in order (the pod coming down, hitting, its door
-- open), then what the player did.
TutorialCore.EBeats = table.freeze({
	Coming = 1,
	Hit = 2,
	Open = 3,
	-- The pod's door opens on the Decoy: thrown for them if their press was not.
	Decoy = 4,
	-- The thumb on the Cannon's button in its scene (after their press, or its prompt run out): it is called now.
	Cannon = 5,
	-- In at the one pod's door (the forced run there ended).
	Extract = 6,
	-- The escape's lift-off: the ring of the dead round the pod flattened by its blast.
	Lift = 7,
	-- The escape's cut inside the pod: the dig emptied for its last look (nobody there but the wind).
	Clear = 8,
	-- The intro's dig (shots 1 and 2, before the station): the first hand out of the sand by Mira's boot, the dead
	-- climbing out all round Bravo, the T-Rex bursting out of his heap, his run at them, and the cut to the station.
	DigHand = 9,
	DigRise = 10,
	DigRex = 11,
	DigOver = 12,
	-- The T-Rex under the sand, his crack running from the pit at Bravo: the dead over it thrown down as it passes.
	DigCharge = 13,
	-- (14, once the escape's door shut, is no longer told.)
	-- A shot at a crystal while one is asked for (ESteps.Shoot), and the one that makes STRIKES of them, sent as the
	-- field is to answer: each with the crystal's index.
	Struck = 15,
	Answered = 18,
	-- A prompt is up on their client (the Decoy's in the pod, the Double Barrel's card): the world crawls while this
	-- keeps being told (PROMPT_TOLD_EVERY). The Cannon's needs none: its slow motion is the server's own.
	PromptUp = 16,
	-- And its press went in: time comes back.
	PromptDown = 17,
	-- The intro is still on their screen, told every INTRO_TOLD_EVERY of it: the server waits for it, however slow.
	Playing = 19,
	-- One of the cinematic's numbered scenes has started (StationController/Scenes), with its number; and a prompt is
	-- being pressed for a player who never did. Both only tell how a new player gets on.
	Scene = 20,
	PressedFor = 21,
	-- The intro was held to skip: told before the beats it is run on through, and only tells how a new player gets on.
	-- In the story, what follows the Cannon's press was, and the picture is black: the server goes on to the results.
	Skipped = 22,
})

-- Real seconds between two of a client's words that the intro still plays (EBeats.Playing).
TutorialCore.INTRO_TOLD_EVERY = 4

-- The slow motion under a prompt (the user's, 2026-12-21: "all the times that the prompt appears the time should be
-- slowed so the player is not distracted by the movement"): the world's speed, how long it takes to get there and to
-- come back (real seconds). Slow, never stopped. Held on a lease: its client says the prompt is up every TOLD_EVERY,
-- each word good for LEASE, so whatever becomes of that client the world is never left slow.
TutorialCore.PROMPT_SLOW = 0.15
TutorialCore.PROMPT_IN = 0.35
TutorialCore.PROMPT_OUT = 0.3
TutorialCore.PROMPT_TOLD_EVERY = 0.8
TutorialCore.PROMPT_LEASE = 2.5

-- A crystal's reach on the floor at size 1 (the meteor crystal's rock is about 9 across): TutorialService/Field lays
-- the field by it, and the dig's dead climb out just past it.
TutorialCore.CRYSTAL_FOOT = 4.2
-- Where the dig's first hand comes up: this far out from Mira, the way she looks, and the crystal that raises it this
-- far on past it and to her right (studs), of this size, look and turn from that way. It is the field's own, laid
-- before any other (TutorialService/Field) right after Bravo's four: left to the nearest of a field strewn at random it
-- stood 18 to 44 studs from her, another each run, and the lens showed a far crystal (the user's, 2026-12-26).
TutorialCore.DIG_HAND_OUT = 15
TutorialCore.DIG_STONE_PAST = 8.4
TutorialCore.DIG_STONE_SIDE = 1.5
TutorialCore.DIG_STONE_SIZE = 1.09
TutorialCore.DIG_STONE_LOOK = 3
TutorialCore.DIG_STONE_TURN = -0.62
-- The T-Rex's way under the sand at Bravo (both sides time it alike: the client's crack, the server's trampled lane):
-- from this far ahead of where he went down (the boss's dive heaves the floor there), over this many seconds, to
-- where he bursts up this far short of their middle (his head reaches about 15 ahead of his feet: never over them),
-- bending round onto them from the way he faced (its bend this share of the way out), as this many points.
TutorialCore.DIG_TUNNEL_FROM = 15
TutorialCore.DIG_TUNNEL_SECONDS = 0.85
TutorialCore.DIG_REX_NEAR = 30
TutorialCore.DIG_CRACK_BEND = 0.3
TutorialCore.DIG_CRACK_POINTS = 24

-- The T-Rex's crack: from DIG_TUNNEL_FROM ahead of his stage (BossesCore.HeapStage: he dives the way his Rebuild
-- leaves him facing), bending round onto Bravo, to DIG_REX_NEAR short of their middle; DIG_CRACK_POINTS points along it.
function TutorialCore.DigCrack(stage: CFrame, bravo: Vector3): { Vector3 }
	local flat = Vector3.new(1, 0, 1)
	local face = stage.ZVector * flat
	face = if face.Magnitude > 1e-3 then face.Unit else Vector3.zAxis
	local from = stage.Position + face * TutorialCore.DIG_TUNNEL_FROM
	local toBravo = (bravo - from) * flat
	local distance = toBravo.Magnitude
	local run = math.max(distance - TutorialCore.DIG_REX_NEAR, 0)
	local to = if distance > 1e-3 then from + toBravo.Unit * run else from
	local bend = from + face * (run * TutorialCore.DIG_CRACK_BEND)
	local count = TutorialCore.DIG_CRACK_POINTS
	local points = table.create(count)
	for i = 1, count do
		local u = (i - 1) / (count - 1)
		points[i] = from * ((1 - u) * (1 - u)) + bend * (2 * (1 - u) * u) + to * (u * u)
	end
	return points
end

-- What the server tells its player (Cutscenes.TutorialStep: the step, a place, a second place), each once, in order.
TutorialCore.ESteps = table.freeze({
	-- The scan: a ray from the sky lands SCAN_LANDS later and its shockwave runs out over the field (at: where the ray
	-- lands; to: Reyes's crystal). Told inside the second wave, which goes on under it (the client keeps that step).
	Scan = 2,
	-- The wave is down and Bravo found: the commander shoots a crystal to see whether it breaks (at: nothing; their
	-- client asks for the one they see, and any of the field's counts). It does not.
	Shoot = 3,
	-- The struck crystals let go of their dead: the stand with the minigun while the Cannon charges (at: the crystal
	-- they shot, whose anger runs out over the field).
	Stand = 4,
	-- The T-Rex's charge in slow motion: the Cannon's prompt (at: where the T-Rex is).
	Charge = 5,
	-- The Cannon called: its scene (at: where it was called).
	Cannon = 6,
	-- The T-Rex down under the beam, the shard thrown out of his armor (at: his chest) straight to the commander.
	Down = 7,
	-- The shard in their hand (at: the commander).
	Shard = 8,
	-- One pod home (at: where it is coming down now; to: a point its door faces).
	OnePod = 9,
	-- In the pod: the escape's scene, then the results.
	Escape = 10,
	-- The Decoy popped out of the pod's door and took every monster on the dig with it (at: where it stood).
	Cleared = 11,
	-- The first wave comes at the commander, the gun they landed with in hand (at: nothing): TutorialCount counts it
	-- down.
	Wave = 13,
	-- The first wave down: its Gold buys the Double Barrel from the weapon card, the one buy taught (at: nothing).
	Upgrade = 14,
	-- The Double Barrel bought: a bigger wave to try it on (at: nothing), counted as the first.
	More = 15,
	-- A wave's or the stand's crystal near the commander shines for POUR_CHARGE, then pours its dead out (at: its
	-- feet; to: with COUNTS_WAVES, the wave of the stand its burst starts in X, 0 for none). Told once for each crystal
	-- in turn, inside the step it serves (the client keeps that step).
	Pour = 16,
	-- The one pod still out of sight, its place moved to where the commander is now (at, to: as OnePod's), and settled
	-- ONE_POD_LOCK before it lands (at, to): the run to it starts there. Told inside OnePod.
	PodAim = 17,
	PodLock = 18,
	-- A wave nobody is ending (the commander does not shoot, or cannot find its last): GOOBER ends it with a ray out of
	-- the sky (at: where it lands, SCAN_LANDS later, the whole wave falling with it). Told inside the wave.
	Help = 19,
	-- COUNTS_WAVES: the second wave down, the third at once, the last slow one, the scan under it (at: nothing).
	Third = 20,
})

-- The Decoy out of the pod's door: where it lands in the pod's frame (out in front and off to the side the walk out's
-- camera looks down: 40 studs, inside the Decoy's Range of 45 and the field's clear cone before the door), how long it
-- stands, whatever bites it, and how far it draws the dead from (every one round the pod, so the walk out is clear).
-- It is thrown on the press, and the hand back comes 7 s after it (StationController/Landing's T.HAND less T.WAIT):
-- its flight and life put the pop a little over a second after the player has their body back. Change them together.
TutorialCore.DECOY_AT = Vector3.new(26, 0, -31)
TutorialCore.DECOY_LIFE = 8
TutorialCore.DECOY_REACH = 110
-- The stand over Bravo while the Orbital Cannon charges (game seconds; the user's, 2026-12-20: 18, not 30): the goal
-- counts it down, and the T-Rex comes as it runs out.
TutorialCore.STAND = 18
-- A stand's crystal shines this long (game seconds) before its dead pour out of it (ESteps.Pour).
TutorialCore.POUR_CHARGE = 1
-- The count (COUNTS_WAVES): how many waves to the boss, the one the stand starts on, and how far into the stand (game
-- seconds) each of the rest comes at the latest: FIRST to the next, then the steps close from SLOW to FAST, the one
-- before the boss's a little after (LAST_STEP), and a breath before his (BOSS), which leaves the plate up a moment
-- before his arrival takes the screen.
TutorialCore.WAVES = 20
TutorialCore.STAND_WAVE = 4
do
	local FIRST, SLOW, FAST, LAST_STEP, BOSS = 2, 1.15, 0.6, 0.8, 16.5
	local from, to = TutorialCore.STAND_WAVE + 2, TutorialCore.WAVES - 2
	local times: { [number]: number } = {
		[TutorialCore.STAND_WAVE] = 0,
		[TutorialCore.STAND_WAVE + 1] = FIRST,
		[TutorialCore.WAVES] = BOSS,
	}
	local at = FIRST
	for wave = from, to do
		at += SLOW + (FAST - SLOW) * (wave - from) / (to - from)
		times[wave] = at
	end
	times[TutorialCore.WAVES - 1] = at + LAST_STEP
	TutorialCore.StandWaves = table.freeze(times)
end
-- The scan's ray lands this long after the scan is told (game seconds): the client builds up to it, the server throws
-- the dead round it on it.
TutorialCore.SCAN_LANDS = 2.6
-- How many shots the crystal takes before the field answers (ESteps.Shoot): the client counts what it draws landing on
-- any of them, a shot's pellets as one. One for each word over it (TutorialController's WORDS), the last UNBREAKABLE.
TutorialCore.STRIKES = 3
-- The first wave's bodies (TutorialService raises them, the goal counts them), and the second's, after the Double Barrel
-- (the user's, 2026-12-20: a few with the pistol, enough Gold for the next gun, then more to try it on).
-- With COUNTS_WAVES the second is two, 2 and 3 of the count: a few to try it on, then the last slow one.
TutorialCore.WAVE = 6
TutorialCore.MORE = if TutorialCore.COUNTS_WAVES then 3 else 16
TutorialCore.THIRD = 6
-- A wave's last this many are outlined through walls as a round's last few are (EnemiesController.MarkLast; the
-- user's, 2026-12-20: "just like in-game", with no ENEMIES LEFT words), and shown to the commander wherever they are.
TutorialCore.LAST_MARKED = 3
-- The shard's flight from the T-Rex's chest to the commander's hand (game seconds).
TutorialCore.SHARD_FLIGHT = 1.6
-- The one pod (the user's, 2026-12-20): called once the Cannon's blast has cleared the field, it lands this long (game
-- seconds) after GOOBER says so (its fall is drawn over the last of it), by the commander wherever they have got to
-- (the user's, 2026-12-21: never a place chosen beforehand, nor marked). Its place follows them until ONE_POD_LOCK
-- before it lands, just before it is in sight (dropPodShow's FALL_SHOWN, 2.2, and the message's way there), so its fall
-- is one straight line (the user's, 2026-12-21: steered in sight, it swung about the sky). From there the body is run
-- for them, no prompt: turned to it as it comes down, and in at its door.
TutorialCore.ONE_POD_WAIT = 4
TutorialCore.ONE_POD_LOCK = 2.4
-- The pod's dome round it from its landing (studs: the user's, 2026-12-20, up as it lands and a little bigger), run
-- into, clawed at by the dead until the lift-off bursts it.
TutorialCore.POD_DOME_RADIUS = 14
-- As far as the one pod's middle can need to be from the T-Rex's feet to stand clear of his remains, whatever way they
-- lie (never on or near them: the user's, 2026-12-20): his fossil heap's whole footprint (HEAP_SIZE round its Bone
-- part), the Bone part's way off his feet (HEAP_ROOT), the dome and a margin. About 52 studs. (TutorialService's PodSpot
-- asks the heap itself, laid as he fell.)
TutorialCore.REMAINS_CLEAR = math.sqrt((BossesCore.HEAP_SIZE.X / 2) ^ 2 + (BossesCore.HEAP_SIZE.Z / 2) ^ 2)
	+ Vector3.new(BossesCore.HEAP_ROOT.X, 0, BossesCore.HEAP_ROOT.Z).Magnitude
	+ TutorialCore.POD_DOME_RADIUS
	+ 4
-- The four in Bravo's crystals, in the field's first four: Reyes, who knocks, is the first.
TutorialCore.BRAVO = table.freeze({ "REYES", "KANE", "MIRA", "DOC" })
TutorialCore.MIRA = 3
-- The crystal that raises the dig's first hand, in the field right after the four (DigHand).
TutorialCore.DIG_STONE = #TutorialCore.BRAVO + 1
-- Where the four stand back to back in the dig's fight (their crystals after it: BRAVO_CRYSTALS), off Bravo's middle: studs toward the
-- pit, studs to their right as they face it, and which way each looks out (degrees from the pit, to the right). Strung
-- out along the way to the pit, which the commander comes down with it on their right, so each is made out by
-- themselves from there; Reyes the nearest the pit, Kane and Doc side by side on their left, where the fight's lens is,
-- Mira at the back (Bravo.md).
TutorialCore.BRAVO_SPOTS = table.freeze({
	table.freeze({ Ahead = 7, Right = 0.6, Out = 20 }),
	table.freeze({ Ahead = 2.2, Right = -2.6, Out = -55 }),
	table.freeze({ Ahead = -7, Right = 0.6, Out = 160 }),
	table.freeze({ Ahead = -1.6, Right = -2.2, Out = -120 }),
})

type TBravoSpot = { At: Vector3, Out: Vector3 }

-- The ways toward the pit and to its right, from Bravo's middle.
local function axesTo(bravo: Vector3, pit: Vector3): (Vector3, Vector3)
	local ahead = (pit - bravo) * Vector3.new(1, 0, 1)
	ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else Vector3.zAxis
	return ahead, ahead:Cross(Vector3.yAxis)
end

-- The way `degrees` from `ahead`, toward `right`.
local function wayAt(degrees: number, ahead: Vector3, right: Vector3): Vector3
	local angle = math.rad(degrees)
	return ahead * math.cos(angle) + right * math.sin(angle)
end

-- The four's places (at Bravo's height) and the ways they look out, for Bravo's middle and the pit's.
function TutorialCore.BravoSpots(bravo: Vector3, pit: Vector3): { TBravoSpot }
	local ahead, right = axesTo(bravo, pit)
	local spots = {}
	for i, spot in TutorialCore.BRAVO_SPOTS do
		spots[i] = {
			At = bravo + ahead * spot.Ahead + right * spot.Right,
			Out = wayAt(spot.Out, ahead, right),
		}
	end
	return spots
end

-- How much bigger than the meteor shower's Bravo's four crystals stand, a trooper caught in each.
TutorialCore.BRAVO_SIZE = 2.3

-- The four's crystals, by number, where the tutorial and Rescue Bravo have them, none growing through another's. Found by
-- Assets/cinematics/bravo_shut/fit.py for BRAVO_SIZE and the clusters as they are (run it again after changing either), and
-- checked on the real meshes by overlaps.luau beside it.
-- At and Body are studs toward the pit and to its right off Bravo's middle, as BRAVO_SPOTS: the cluster's feet, and the
-- face of its spire its trooper comes half out of, the way Comes (degrees from the pit, to the right: all on the side the
-- squad comes from, Kane and Doc toward each other). Look is its cluster (meteorPieces.NewCrystal's meteor), turned Turn
-- degrees; Keeps, the prisms of it that stand whole, Stumps those broken short.
local BRAVO_CRYSTALS = table.freeze({
	table.freeze({
		At = Vector2.new(11.051, 1.089),
		Body = Vector2.new(10.54, 2.58),
		Comes = 28,
		Look = 1,
		Turn = 210,
		Keeps = table.freeze({ 1, 2, 5, 8 }),
		Stumps = table.freeze({ 4, 6, 7 }),
	}),
	table.freeze({
		At = Vector2.new(2.804, -3.817),
		Body = Vector2.new(2.40, -0.64),
		Comes = 116,
		Look = 0,
		Turn = 60,
		Keeps = table.freeze({ 1, 3, 4, 8 }),
		Stumps = table.freeze({ 2, 7 }),
	}),
	table.freeze({
		At = Vector2.new(-10.393, 2.535),
		Body = Vector2.new(-10.88, 2.71),
		Comes = 152,
		Look = 2,
		Turn = 120,
		Keeps = table.freeze({ 1, 3, 5, 7, 8 }),
		Stumps = table.freeze({ 2, 4, 6 }),
	}),
	table.freeze({
		At = Vector2.new(-1.486, -5.395),
		Body = Vector2.new(-1.70, -0.64),
		Comes = 64,
		Look = 1,
		Turn = 255,
		Keeps = table.freeze({ 1, 2, 3, 5 }),
		Stumps = table.freeze({ 4 }),
	}),
})

-- Which cluster crystal `index` of the four is, the prisms of it that stand whole and those broken short.
function TutorialCore.BravoCluster(index: number): (number, { number }, { number })
	local crystal = BRAVO_CRYSTALS[index]
	return crystal.Look, crystal.Keeps, crystal.Stumps
end

-- The four's crystals (their feet, at Bravo's height, and the way each is turned) for Bravo's middle and the pit's.
function TutorialCore.BravoCrystals(bravo: Vector3, pit: Vector3): { { At: Vector3, Yaw: number } }
	local ahead, right = axesTo(bravo, pit)
	local turned = math.atan2(-ahead.Z, ahead.X)
	local crystals = {}
	for i, crystal in BRAVO_CRYSTALS do
		crystals[i] = {
			At = bravo + ahead * crystal.At.X + right * crystal.At.Y,
			Yaw = turned + math.rad(crystal.Turn),
		}
	end
	return crystals
end

-- Bravo's middle and the two axes, back from crystal `index` of the four with its feet at `at`, turned `yaw`.
local function bravoFrom(index: number, at: Vector3, yaw: number): (Vector3, Vector3, Vector3)
	local crystal = BRAVO_CRYSTALS[index]
	local turned = yaw - math.rad(crystal.Turn)
	local ahead = Vector3.new(math.cos(turned), 0, -math.sin(turned))
	local right = Vector3.new(math.sin(turned), 0, math.cos(turned))
	return at - ahead * crystal.At.X - right * crystal.At.Y, ahead, right
end

-- Where the trooper of crystal `index` stood when it took them, on the floor, looking out (BRAVO_SPOTS).
function TutorialCore.BravoStood(index: number, at: Vector3, yaw: number): CFrame
	local middle, ahead, right = bravoFrom(index, at, yaw)
	local spot = TutorialCore.BRAVO_SPOTS[index]
	local place = middle + ahead * spot.Ahead + right * spot.Right
	return CFrame.lookAt(place, place + wayAt(spot.Out, ahead, right))
end

-- The dig's hand and its crystal's feet (DIG_HAND_OUT), at the floor of `stand` (where Mira stands, looking out), the
-- way she looks turned `turn` radians: with something in the way there they come up to one side, never farther.
function TutorialCore.DigPlaces(stand: CFrame, turn: number): (Vector3, Vector3)
	local out = CFrame.Angles(0, turn, 0) * stand.LookVector
	local hand = stand.Position + out * TutorialCore.DIG_HAND_OUT
	return hand, hand + out * TutorialCore.DIG_STONE_PAST + out:Cross(Vector3.yAxis) * TutorialCore.DIG_STONE_SIDE
end

-- Where the first hand comes up, from the field's crystals alone, so the server raises it and the client points its
-- lens at one place: DigPlaces worked back from where its crystal stands.
function TutorialCore.DigHand(crystals: { { At: Vector3, Yaw: number } }): Vector3
	local mira = crystals[TutorialCore.MIRA]
	local stand = TutorialCore.BravoStood(TutorialCore.MIRA, mira.At, mira.Yaw)
	local way = (crystals[TutorialCore.DIG_STONE].At - stand.Position) * Vector3.new(1, 0, 1)
	local aside = math.atan2(TutorialCore.DIG_STONE_SIDE, TutorialCore.DIG_HAND_OUT + TutorialCore.DIG_STONE_PAST)
	return stand.Position + CFrame.Angles(0, aside, 0) * way.Unit * TutorialCore.DIG_HAND_OUT
end

-- Where they come out of it, on the floor, looking the way they do.
function TutorialCore.BravoCaught(index: number, at: Vector3, yaw: number): CFrame
	local middle, ahead, right = bravoFrom(index, at, yaw)
	local crystal = BRAVO_CRYSTALS[index]
	local place = middle + ahead * crystal.Body.X + right * crystal.Body.Y
	return CFrame.lookAt(place, place + wayAt(crystal.Comes, ahead, right))
end

-- The violet of the dig's crystals and the green of the T-Rex's (his stones, his guards' light: TRex's paint).
TutorialCore.VIOLET = Color3.fromRGB(176, 104, 255)
TutorialCore.GREEN = Color3.fromRGB(96, 255, 140)
-- The Cannon's scene (real seconds from the call: the thumb on the button, StationController/Cannon's T.PRESS after the
-- player's press): the slow motion lets go as its salute ends, and the beam lands (its TargetSeconds of game time after
-- the call, most of it run out at SLOW_SCALE) as it does. Change it with Cannon's beats.
TutorialCore.CANNON_SECONDS = 8.3
TutorialCore.CANNON_OUT = 0.5
-- The slow motion under the T-Rex's charge: this share of the speed, held until the Cannon is called.
TutorialCore.SLOW_SCALE = 0.11
-- The escape's scene (real seconds), held as a cutscene: the lift-off, the climb, the window, the dig, the results. Its
-- length is StationController/Escape's, worked out from its beats; the server cannot read them, so this is kept by hand
-- and the client warns with the number to write when the two part.
TutorialCore.ESCAPE_SECONDS = 39.15
-- Its results are up this long at its end, then the squad goes to the lobby.
TutorialCore.ESCAPE_RESULTS_SECONDS = 5
-- The mission its results say comes next: the one the first PLAY opens on, Break the Crystals (Data/Missions/Crystals).
-- Rescue Bravo is levels away: the card says it is the way there.
TutorialCore.NEXT_MISSION = 1
-- `tutorial scene <n>`: the scenes past the intro the server sets the story up for (StationController/Scenes' numbers,
-- PlanTutorial.md "The scenes, numbered": change them together). 1 to 7 are the intro's, played from their start on its
-- client (STATION the first in space, LANDING back on the map, where somebody who has seen the intro starts, DECOY shut in the
-- pod, where a skip of the intro cuts to: the player's first press is in it); SCAN the
-- story from the scan, CHARGE from the stand's end (the T-Rex's arrival), CANNON the same with the Cannon called at
-- once, ESCAPE to LAST the escape (its client plays it from the scene's start).
TutorialCore.SCENES =
	table.freeze({ STATION = 3, LANDING = 6, DECOY = 7, SCAN = 8, CHARGE = 9, CANNON = 10, ESCAPE = 11, LAST = 13 })

return table.freeze(TutorialCore)
