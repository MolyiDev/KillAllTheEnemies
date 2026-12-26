-- Who stands how in the group hug (HugScene): the way in on each one's own tell (Bravo.md), the ring, off the floor,
-- the photo's row, and all of them up at the sky.
local Acts = require(script.Parent.Acts)

local Commander, pose = Acts.Commander, Acts.Pose

-- A gun arm written a whole turn back goes over the top and down BEHIND its body, where nobody stands, and never down
-- in front through the next one.
local ROUND = 2 * math.pi
local BACK = { -0.7, 0, 0.4 }

-- `isCrowded`: the ring is a wide one, and they bow further into it.
return function(isCrowded: boolean): { [string]: any }
	local BOW, IN = if isCrowded then -0.75 else -0.55, if isCrowded then -0.5 else -0.3
	return {
		-- Everybody's in the ring: bowed into it, heads together (the hands are put where they hold: Hands).
		Huddle = pose({
			Torso = { 0, -0.2, IN, BOW, 0, 0 },
			Head = { 0.02, 0, 0 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
		}),
		HuddleB = pose({
			Torso = { 0, -0.25, IN - 0.06, BOW - 0.06, 0.06, 0.05 },
			Head = { 0.06, 0, 0.08 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
		}),
		HuddleC = pose({
			Torso = { 0, -0.18, IN + 0.04, BOW + 0.04, -0.06, -0.05 },
			Head = { 0.04, 0, -0.08 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
		}),
		-- The commander in a small ring: further in, their face clear of their own arm.
		HuddleYou = pose({
			Torso = { 0, -0.25, -0.6, -0.72, -0.12, 0.05 },
			Head = { 0.05, 0, 0 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
		}),
		-- Off the floor, held by the shoulders: the chest hauled up, the legs hanging after it.
		Hung = pose({
			Torso = { 0, 0.05, -0.1, BOW + 0.18, 0, 0 },
			Head = { 0.06, 0, 0 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
			LegR = { -0.28, 0, 0.14 },
			LegL = { 0.3, 0, -0.1 },
		}),
		HungB = pose({
			Torso = { 0, 0.05, 0.05, -0.12, 0.05, 0.06 },
			Head = { 0.12, 0, 0 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
			LegR = { 0.5, 0, 0.2 },
			LegL = { -0.42, 0, -0.18 },
		}),
		-- The two the lens goes out between: thrown back laughing, their heads apart.
		Apart = pose({
			Torso = { 0, 0, 0.1, 0.14, 0, 0 },
			Head = { 0.2, 0, 0 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
			LegR = { 0.35, 0, 0.16 },
			LegL = { -0.3, 0, -0.14 },
		}),
		-- Down again, deep in the knees.
		Down = pose({
			Torso = { 0, -0.42, -0.08, -0.38, 0, 0 },
			Head = { 0.1, 0, 0 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
		}),
		-- The row for the photo.
		Row = pose({ Torso = { 0, 0, 0.02, 0.04, 0, 0 }, Head = { 0.06, 0, 0 }, ArmR = BACK, ArmL = { 0.6, 0, -1.6 } }),
		RowB = pose({
			Torso = { 0, -0.03, 0.03, 0.08, 0, 0.05 },
			Head = { 0.1, 0, 0.06 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
		}),
		You = pose({
			Torso = { 0, 0, 0.03, 0.08, 0, 0.1 },
			Head = { 0.08, 0, 0.05 },
			ArmR = { -0.35, 0, 0.12 },
			ArmL = { -0.45, 0, -0.06 },
		}),
		Wave = pose({
			Torso = { 0, 0, 0.03, 0.08, -0.05, -0.08 },
			Head = { 0.1, 0, -0.05 },
			ArmR = { 2.7, 0, 0.55 },
			ArmL = { 0.3, 0, -0.5 },
		}),
		-- And all of them up at the sky.
		Up = pose({
			Torso = { 0, 0, 0.08, 0.18, 0, 0.02 },
			Head = { 0.3, 0, 0.03 },
			ArmR = { 0.1, 0, 0.22 },
			ArmL = { 0.1, 0, -0.22 },
		}),
		ReyesUp = pose({
			Torso = { 0, 0, 0.08, 0.18, 0, 0.02 },
			Head = { 0.3, 0, 0.03 },
			ArmR = { 2.9 - ROUND, 0, 0.3 },
			ArmL = { 0.1, 0, -0.22 },
		}),
		YouUp = pose({
			Torso = { 0, 0, 0.08, 0.18, 0, 0.02 },
			Head = { 0.3, 0, 0.03 },
			ArmR = { 0.1, 0, 0.22 },
			ArmL = { -0.45, 0, -0.06 },
		}),
		KaneRow = pose({
			Torso = { 0, -0.03, 0.03, 0.08, 0, 0.05 },
			Head = { 0.1, 0, 0.06 },
			ArmR = { 0.12, 0, -0.06 },
			ArmL = { 0.6, 0, -1.6 },
		}),
		KaneUpAt = pose({
			Torso = { 0, 0, 0.08, 0.18, 0, 0.02 },
			Head = { 0.3, 0, 0.03 },
			ArmR = { 0.12, 0, -0.06 },
			ArmL = { 0.1, 0, -0.22 },
		}),
		-- His arm up already as he comes: it goes over Reyes's shoulder from above, and Reyes's rifle hangs under it.
		ReachOver = pose({ Torso = { 0, -0.05, 0, -0.1, 0, 0 }, ArmR = { 0.35, 0, 0.3 }, ArmL = { 0.3, 0, -2.2 } }),
		-- On a knee before them.
		KneelR = pose({
			Torso = { 0, -1.0, 0, -0.06, 0.1, 0.05 },
			Head = { 0.08, 0, 0.05 },
			ArmR = { 0.35, 0, 0.5 },
			ArmL = { 0.75, 0, 0.05 },
		}),
		KneelL = pose({
			Torso = { 0, -1.0, 0, -0.06, -0.1, -0.05 },
			Head = { 0.08, 0, -0.05 },
			ArmR = { 0.75, 0, -0.05 },
			ArmL = { 0.35, 0, -0.5 },
		}),
		-- The same, their faces to the sky.
		KneelUpR = pose({
			Torso = { 0, -0.95, 0.05, 0.12, 0.05, 0.05 },
			Head = { 0.08, 0, 0.05 },
			ArmR = { 0.1, 0, 0.3 },
			ArmL = { 0.7, 0, 0.05 },
		}),
		KneelUpL = pose({
			Torso = { 0, -0.95, 0.05, 0.12, -0.05, -0.05 },
			Head = { 0.08, 0, -0.05 },
			ArmR = { 0.7, 0, -0.05 },
			ArmL = { 0.1, 0, -0.3 },
		}),

		-- Spent: bent over, the hands on the thighs; up out of it, the shoulders dropping.
		Spent = pose({
			Torso = { 0, -0.12, -0.05, -0.42, 0.05, 0 },
			Head = { 0.12, 0, 0 },
			ArmR = { 0.62, 0, 0.05 },
			ArmL = { 0.66, 0, -0.05 },
		}),
		Rises = pose({
			Torso = { 0, 0, 0.05, 0.06, 0, 0.03 },
			Head = { 0.04, 0, 0.04 },
			ArmR = { 0.05, 0, 0.12 },
			ArmL = { 0.1, 0, -0.14 },
		}),
		Loose = pose({
			Torso = { 0, -0.05, 0, -0.1, 0.1, 0.04 },
			Head = { 0, 0, 0.05 },
			ArmR = { 0.12, 0, 0.16 },
			ArmL = { 0.05, 0, -0.12 },
		}),
		LooseB = pose({
			Torso = { 0, 0, 0.04, 0.04, -0.12, -0.04 },
			Head = { 0.05, 0, -0.04 },
			ArmR = { 0.02, 0, 0.1 },
			ArmL = { 0.18, 0, -0.16 },
		}),
		Reach = pose({ Torso = { 0, -0.05, 0, -0.1, 0, 0 }, ArmR = { 0.35, 0, 0.6 }, ArmL = { 0.9, 0, -0.7 } }),

		-- Reyes: the rifle coming down off his shoulder, his free arm to each of them in turn; then both arms thrown
		-- open.
		Aiming = pose({
			Torso = { 0, -0.12, 0, -0.1, -0.3, 0 },
			Head = { 0, 0.2, 0 },
			ArmR = { 1.5, 0, -0.1 },
			ArmL = { 1.3, 0, 0.4 },
		}),
		CountA = pose({
			Torso = { 0, -0.02, 0, -0.02, -0.25, 0.03 },
			Head = { 0.02, 0, 0.05 },
			ArmR = { 0.4, 0, 0.2 },
			ArmL = { 1.25, 0, -0.35 },
		}),
		CountB = pose({
			Torso = { 0, 0, 0.02, 0.02, 0.05, 0 },
			Head = { 0.03, 0, 0 },
			ArmR = { 0.2, 0, 0.22 },
			ArmL = { 1.1, 0, -0.75 },
		}),
		Four = pose({
			Torso = { 0, -0.04, 0.05, 0.06, 0.3, -0.03 },
			Head = { 0.05, 0, 0.06 },
			ArmR = { 0.08, 0, 0.2 },
			ArmL = { 0.35, 0, -0.35 },
		}),
		Open = pose({
			Torso = { 0, 0.03, 0.08, 0.16, 0.05, -0.05 },
			Head = { 0.08, 0, 0.05 },
			ArmR = { -0.1, 0, 0.95 },
			ArmL = { 0.5, 0, -1.75 },
		}),
		OpenIn = pose({
			Torso = { 0, -0.02, 0, 0.02, 0.05, 0 },
			Head = { 0.02, 0, 0 },
			ArmR = { -0.15, 0, 0.8 },
			ArmL = { 0.8, 0, -1.5 },
		}),
		Port = pose({
			Torso = { 0, 0, 0.02, 0.04, -0.1, 0.03 },
			Head = { 0.06, 0, 0 },
			ArmR = { 3.05 - ROUND, 0, 0.1 },
			ArmL = { 0.6, 0, -1.6 },
		}),
		Cheer = pose({
			Torso = { 0, 0.03, 0.04, 0.12, 0, 0.04 },
			Head = { 0.12, 0, 0.04 },
			ArmR = { 2.95 - ROUND, 0, 0.26 },
			ArmL = { 0.6, 0, -1.6 },
		}),

		-- Kane: the gun hung from his fist; looks over at her and grins; the long arm out for her, and hauls.
		KaneStand = pose({
			Torso = { 0, 0, 0.05, 0.08, 0.1, -0.03 },
			Head = { 0.05, 0, 0 },
			ArmR = { 0.05, 0, 0.3 },
			ArmL = { 0.1, 0, -0.35 },
		}),
		KaneRoll = pose({
			Torso = { 0, 0.03, 0.02, 0.14, -0.15, 0.06 },
			Head = { 0.1, 0, 0.08 },
			ArmR = { -0.15, 0, 0.36 },
			ArmL = { 0.3, 0, -0.5 },
		}),
		KaneOut = pose({
			Torso = { 0, 0, 0, -0.04, 0.35, 0.08 },
			Head = { 0, 0, 0.05 },
			ArmR = { -0.1, 0, 0.4 },
			ArmL = { 1.0, 0, -1.6 },
		}),
		KaneHaul = pose({
			Torso = { 0, -0.05, 0, -0.1, -0.25, -0.1 },
			Head = { 0.06, 0, -0.06 },
			ArmR = { -0.2, 0, 0.35 },
			ArmL = { 0.8, 0, -1.4 },
		}),
		KaneBrace = pose({
			Torso = { 0, -0.62, -0.12, -0.42, 0, 0 },
			Head = { 0.12, 0, 0 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
			FootR = { 0.85, 0.25, 0 },
			FootL = { -0.85, -0.3, 0.12 },
		}),
		KaneUp = pose({
			Torso = { 0, 0.04, 0.2, 0.34, 0, 0 },
			Head = { 0.3, 0, 0 },
			ArmR = BACK,
			ArmL = { 0.6, 0, -1.6 },
			FootR = { 0.85, 0.25, 0 },
			FootL = { -0.85, -0.3, 0.12 },
		}),
		KaneShow = pose({
			Torso = { 0, 0.02, 0.05, 0.14, 0.1, 0.12 },
			Head = { 0.18, 0, 0.02 },
			ArmR = { 0.12, 0, -0.06 },
			ArmL = { 0.6, 0, -1.6 },
			FootR = { 0.75, 0.1, 0 },
			FootL = { -0.75, -0.1, 0 },
		}),

		-- Mira: her rifle looked over; jolted; after it, and this time she is held; a hand still out to it, and she
		-- lets it lie.
		Inspect = Commander.POSES.Inspect,
		InspectTilt = Commander.POSES.InspectTilt,
		Jolt = pose({
			Torso = { 0.05, 0, 0.05, 0.12, 0.3, -0.12 },
			Head = { 0.25, 0, 0 },
			ArmR = { 1.9, 0, 0.5 },
			ArmL = { 1.7, 0, -0.5 },
		}),
		Chase = pose({
			Torso = { 0, -0.3, -0.25, -0.38, -0.25, -0.05 },
			Head = { 0.2, 0, -0.1 },
			ArmR = { 2.1, 0, 0.2 },
			ArmL = { 1.5, 0, -0.9 },
		}),
		Lets = pose({
			Torso = { 0, -0.12, 0, -0.26, 0.05, 0.08 },
			Head = { 0.05, 0, 0.1 },
			ArmR = { 1.0, 0, 1.0 },
			ArmL = { 1.3, 0, -0.9 },
		}),
		MiraOver = pose({
			Torso = { 0, 0, 0.03, 0.06, 0, 0.08 },
			Head = { 0.1, 0, 0.06 },
			ArmR = { 2.7, 0, 0.35 },
			ArmL = { 1.2, 0, -0.6 },
		}),
		MiraUp = pose({
			Torso = { 0.05, 0, 0, 0.1, 0.1, 0.14 },
			Head = { 0.14, 0, 0.1 },
			ArmR = { 0.6, 0, 1.2 },
			ArmL = { 2.75, 0, -0.42 },
			LegR = { 0.45, 0, 0.12 },
			LegL = { -0.6, 0, -0.16 },
		}),

		-- Doc: his back to them, watching where it fell; round at Kane's call; the run, both arms already out; the
		-- dive.
		Watch = pose({
			Torso = { 0, -0.14, 0, -0.18, 0.1, 0 },
			Head = { 0.12, 0, 0 },
			ArmR = { 1.15 - ROUND, 0, -0.35 },
			ArmL = { 1.25, 0, 0.55 },
		}),
		Hears = pose({
			Torso = { 0, -0.05, 0.03, 0.05, 0.5, 0 },
			Head = { 0.08, 0.3, 0 },
			ArmR = { 0.8 - ROUND, 0, -0.1 },
			ArmL = { 0.9, 0, -0.3 },
		}),
		Runs = pose({
			Torso = { 0, -0.05, 0, -0.3, 0, 0 },
			Head = { 0.25, 0, 0 },
			ArmR = { 1.5 - ROUND, 0, 0.9 },
			ArmL = { 1.7, 0, -0.9 },
		}),
		Dive = pose({
			Torso = { 0, 0, -0.1, -0.55, 0, 0 },
			Head = { 0.5, 0, 0 },
			ArmR = { 2.8 - ROUND, 0, 0.3 },
			ArmL = { 1.9, 0, -0.9 },
			LegR = { -0.75, 0, 0.14 },
			LegL = { -0.35, 0, -0.14 },
		}),
		Ducks = pose({
			Torso = { 0, -0.12, 0.05, -0.12, 0.1, -0.16 },
			Head = { 0.12, 0, -0.18 },
			ArmR = { 0, 0, 2.5 },
			ArmL = { 2.75, 0, 0.05 },
		}),
		DocUp = pose({
			Torso = { 0, 0.02, 0, 0.08, 0, 0.04 },
			Head = { 0.2, 0, 0.04 },
			ArmR = { 0, 0, 2.55 },
			ArmL = { 0.6, 0, -1.6 },
			LegR = { 0.55, 0, 0.2 },
			LegL = { -0.6, 0, -0.2 },
		}),
	}
end
