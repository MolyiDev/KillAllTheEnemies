-- The tutorial's story after the landing (PlanTutorial.md section 3), as both sides read it: the beats a client tells
-- (EBeats), the steps the server tells (ESteps) and the numbers both draw and check by.
local TutorialCore = {}

-- What a client tells the server (Cutscenes.TutorialBeat): the intro's, in order (the pod coming down, hitting, its door
-- open), then what the player did.
TutorialCore.EBeats = table.freeze({
	Coming = 1,
	Hit = 2,
	Open = 3,
	-- The Decoy pressed in the dark pod (or fired for them): thrown out of its door.
	Decoy = 4,
	-- The Cannon's prompt ran out unpressed: it is called for them.
	Cannon = 5,
	-- The pod home held at its door.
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
})

-- A crystal's reach on the floor at size 1 (the meteor crystal's rock is about 9 across): TutorialService/Field lays
-- the field by it, and the dig's dead climb out just past it.
TutorialCore.CRYSTAL_FOOT = 4.2
-- Where the dig's first hand comes up: beside the field's crystal nearest the point this far out past Mira's crystal
-- (away from Bravo's middle), this far off its foot on its side toward them. The dead climb out by the crystals that
-- woke them (the user's, 2026-12-20), never beside one of the four.
TutorialCore.DIG_HAND_OUT = 15
TutorialCore.DIG_HAND_GAP = 2
-- The T-Rex's way under the sand at Bravo (both sides time it alike: the client's crack, the server's trampled lane):
-- from this far ahead of where he went down (the boss's dive heaves the floor there), over this many seconds, to
-- where he bursts up this far short of their middle (his head reaches about 15 ahead of his feet: never over them),
-- bending round onto them from the way he faced (its bend this share of the way out), as this many points.
TutorialCore.DIG_TUNNEL_FROM = 15
TutorialCore.DIG_TUNNEL_SECONDS = 0.85
TutorialCore.DIG_REX_NEAR = 30
TutorialCore.DIG_CRACK_BEND = 0.3
TutorialCore.DIG_CRACK_POINTS = 24

type TCrystalSpot = { At: Vector3, Size: number }

-- Where it comes up, from Bravo's middle, Mira's crystal and the field's crystals (the first four Bravo's).
function TutorialCore.DigHand(bravo: Vector3, mira: Vector3, crystals: { TCrystalSpot }): Vector3
	local flat = Vector3.new(1, 0, 1)
	local out = (mira - bravo) * flat
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.zAxis
	local wanted = mira + out * TutorialCore.DIG_HAND_OUT
	local best: TCrystalSpot? = nil
	local bestAt = math.huge
	for i, crystal in crystals do
		if i <= 4 then continue end
		local away = ((crystal.At - wanted) * flat).Magnitude
		if away < bestAt then
			best, bestAt = crystal, away
		end
	end
	if not best then return wanted end
	local toward = (bravo - best.At) * flat
	toward = if toward.Magnitude > 1e-3 then toward.Unit else -out
	local spot = best.At + toward * (TutorialCore.CRYSTAL_FOOT * best.Size + TutorialCore.DIG_HAND_GAP)
	return Vector3.new(spot.X, bravo.Y, spot.Z)
end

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
	-- The caller's scan rings out over the field (at: Bravo's middle; to: Reyes's crystal).
	Scan = 2,
	-- The scan has found them: Reyes knocks from inside his crystal (at: the crystal), wherever the commander stands.
	Alive = 3,
	-- The stand in Bravo's place with the minigun while the Cannon comes round (at: Bravo's middle).
	Stand = 4,
	-- The T-Rex's charge in slow motion: the Cannon's prompt (at: where the T-Rex is).
	Charge = 5,
	-- The Cannon called: its scene (at: where it was called).
	Cannon = 6,
	-- The T-Rex down under the beam, the shard thrown out of his armor (at: his chest) straight to the commander.
	Down = 7,
	-- The shard in their hand (at: the commander).
	Shard = 8,
	-- One pod home (at: where it lands; to: a point its door faces).
	OnePod = 9,
	-- In the pod: the escape's scene, then the results.
	Escape = 10,
	-- The Decoy popped out of the pod's door and took every monster on the dig with it (at: where it stood).
	Cleared = 11,
	-- Out of the pod: the first weapon is bought from its card (at: nothing).
	Buy = 12,
	-- The first wave comes at the commander (at: nothing): TutorialCount counts it down.
	Wave = 13,
	-- The first wave down: its Gold buys the Double Barrel from the same card (at: nothing).
	Upgrade = 14,
	-- The Double Barrel bought: a bigger wave to try it on (at: nothing), counted as the first.
	More = 15,
})

-- The tutorial's run, both sides: standing this near the pod's ramp foot holds EXTRACT; the pod falls this long (game
-- seconds) once told.
-- The Decoy out of the pod's door: where it lands in the pod's frame (out in front and off to the side the walk out's
-- camera looks down), and how long it stands, whatever bites it (the commander is out and watching for the last of it).
TutorialCore.DECOY_AT = Vector3.new(14, 0, -20)
TutorialCore.DECOY_LIFE = 10
-- The stand over Bravo while the Orbital Cannon charges (game seconds): the goal counts it down.
TutorialCore.STAND = 30
-- The first wave's bodies (TutorialService raises them, the goal counts them), and the second's, after the Double Barrel
-- (the user's, 2026-12-20: a few with the pistol, enough Gold for the next gun, then more to try it on).
TutorialCore.WAVE = 6
TutorialCore.MORE = 16
-- The shard's flight from the T-Rex's chest to the commander's hand (game seconds).
TutorialCore.SHARD_FLIGHT = 1.6
TutorialCore.POD_REACH = 10
TutorialCore.POD_FALL = 4.2
-- The four in Bravo's crystals, in the field's first four: Reyes, who knocks, is the first.
TutorialCore.BRAVO = table.freeze({ "REYES", "KANE", "MIRA", "DOC" })
-- How much bigger than the meteor shower's Bravo's four crystals stand, a trooper's body inside each.
TutorialCore.BRAVO_SIZE = 2.3
-- The violet of the dig's crystals and the green of the T-Rex's (his stones, his guards' light: TRex's paint).
TutorialCore.VIOLET = Color3.fromRGB(176, 104, 255)
TutorialCore.GREEN = Color3.fromRGB(96, 255, 140)
-- The Cannon's scene (real seconds from the press: StationController/Cannon's): the slow motion lets go as its salute
-- ends, and the beam lands (its TargetSeconds of game time after the call, most of it run out at SLOW_SCALE) as it
-- does. Change it with Cannon's beats.
TutorialCore.CANNON_SECONDS = 9.35
TutorialCore.CANNON_OUT = 0.5
-- The slow motion under the T-Rex's charge: this share of the speed, held until the Cannon is called.
TutorialCore.SLOW_SCALE = 0.11
-- The escape's scene (real seconds), held as a cutscene: the lift-off, the climb, the window, the dig, the results.
TutorialCore.ESCAPE_SECONDS = 34
-- Its results come up this far into it, and stay until it ends and the squad goes to the lobby.
TutorialCore.ESCAPE_RESULTS_AT = 29
-- The mission its results say comes next: Rescue Bravo (Data/Missions/Bravo).
TutorialCore.NEXT_MISSION = 4
-- `tutorial scene <n>`: the scenes past the intro the server sets the story up for (StationController/Scenes' numbers,
-- PlanTutorial.md "The scenes, numbered": change them together). 1 to 7 are the intro's, played from their start on its
-- client; SCAN the story from the scan, CHARGE from the stand's end (the T-Rex's arrival), CANNON the same with the
-- Cannon called at once, ESCAPE to LAST the escape (its client plays it from the scene's start).
TutorialCore.SCENES = table.freeze({ SCAN = 8, CHARGE = 9, CANNON = 10, ESCAPE = 11, LAST = 13 })

return table.freeze(TutorialCore)
