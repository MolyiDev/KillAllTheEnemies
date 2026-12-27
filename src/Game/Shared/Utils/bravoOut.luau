-- Where Bravo's four come out of their crystals (Rescue Bravo), for the server, which stands them there and walks them
-- on from it (MissionsService/Kinds/Bravo), and for each client, which acts it (bravoHome): each one's body as its
-- crystal holds it, and the ground of their scene, worked out from the crystals and the breaker alone, never from a
-- player. Seconds are after the crystal's burst.
local TutorialCore = require(script.Parent.Parent.Core.TutorialCore)

local bravoOut = {}

-- The four by number (TutorialCore.BRAVO), and as their scenes call them.
bravoOut.REYES, bravoOut.KANE, bravoOut.MIRA, bravoOut.DOC = 1, 2, 3, 4
bravoOut.NAMES = table.freeze({ "Reyes", "Kane", "Mira", "Doc" })
local KANE, MIRA, DOC = bravoOut.KANE, bravoOut.MIRA, bravoOut.DOC

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- The crystal grew up round them and carried them up in it: their root this far off the sand, clear of its rock.
local ROOT_UP = 5.4

-- Who each faces in their crystal (one of the others; nil: the way they come out), turned that much more, how much
-- higher in it than the rest (Kane bent over Doc), and how far out of its face (under 0, in).
type TCaught = { Faces: number?, Yaw: number, Up: number, Out: number }
bravoOut.CAUGHT = table.freeze({
	{ Faces = nil, Yaw = 0.35, Up = 0, Out = -1.5 },
	{ Faces = DOC, Yaw = 0.35, Up = 0.6, Out = -1.9 },
	{ Faces = nil, Yaw = -0.68, Up = 0, Out = -1.35 },
	{ Faces = KANE, Yaw = -0.6, Up = -0.7, Out = -1.45 },
}) :: { TCaught }

-- The rock a crystal leaves, as high as this from the body in it out to FLAT_TO, down to the sand by END (off the
-- meshes).
bravoOut.ROCK = table.freeze({ High = 3.7, FlatTo = 7, End = 12 })

-- When each goes with the squad again, their scene acted out (the client's own hand over: bravoHome).
bravoOut.FREE = table.freeze({ 3.55, 4.95, 3.55, 4.75 })
-- Doc watches Kane's crystal from beside it before it bursts, for so long at the least.
bravoOut.WATCH = 1.2
-- Kane and Doc's palms meet, and the blast of it leaves them.
bravoOut.DAP = 2.86
bravoOut.BLAST = 2.96
-- How far the blast of their palms goes, and how fast (studs a second).
bravoOut.BLAST_REACH, bravoOut.BLAST_SPEED = 26, 95
-- The big one Doc stands up to by Kane's crystal: the ray's answer, still up within GIANT_REACH of it, or one that
-- climbs out of the sand COMES after his own crystal's burst, COMES_OUT from Kane's.
bravoOut.GIANT_REACH = 60
bravoOut.COMES = 0.35
bravoOut.COMES_OUT = 9

local function flat(v: Vector3): Vector3
	return v * FLAT
end

-- Each one's root, half out of the face of their spire, by number: `places` is where that is on the floor, facing the
-- way they come out (TutorialCore.BravoCaught); one who is not there may be left out.
function bravoOut.Bodies(places: { [number]: CFrame }): { [number]: CFrame }
	local bodies = {}
	for index, caught in bravoOut.CAUGHT do
		local place = places[index]
		if not place then continue end
		local other = if caught.Faces then places[caught.Faces] else nil
		local to = if other then flat(other.Position - place.Position) else place.LookVector
		local at = place.Position + place.LookVector * caught.Out + Vector3.new(0, ROOT_UP + caught.Up, 0)
		bodies[index] = CFrame.lookAt(at, at + to) * CFrame.Angles(0, caught.Yaw, 0)
	end
	return bodies
end

export type TSite = {
	-- By number: a crystal's feet, its trooper's place on the floor and their body in it.
	Crystals: { Vector3 },
	Places: { [number]: CFrame },
	Bodies: { [number]: CFrame },
	Breaker: Vector3,
}

function bravoOut.Site(crystals: { Vector3 }, yaws: { number }, breaker: Vector3): TSite
	local places = {}
	for who, feet in crystals do
		places[who] = TutorialCore.BravoCaught(who, feet, yaws[who])
	end
	return { Crystals = crystals, Places = places, Bodies = bravoOut.Bodies(places), Breaker = breaker }
end

-- `site` told from a floor at height 0 (the scenes' own space: Stage).
function bravoOut.Lowered(site: TSite): TSite
	local down = Vector3.new(0, -site.Crystals[1].Y, 0)
	local crystals, places, bodies = {}, {}, {}
	for who, feet in site.Crystals do
		crystals[who], places[who], bodies[who] = feet + down, site.Places[who] + down, site.Bodies[who] + down
	end
	return { Crystals = crystals, Places = places, Bodies = bodies, Breaker = site.Breaker + down }
end

-- From crystal `who`: its foot; the side the breaker (and so the fight) is on; and to the right as it is seen from
-- there.
function bravoOut.Ground(site: TSite, who: number): (Vector3, Vector3, Vector3)
	local crystal = site.Crystals[who]
	local out = flat(site.Breaker - crystal).Unit
	return crystal, out, (-out):Cross(UP)
end

-- Kane and Doc's meeting: Kane out of his crystal (`Land`, slid to `Slid`), Doc beside it (`Near`) thrown back by the
-- burst (`Blown`), the run at each other (`KaneAt`, `DocAt`, `To` from one to the other, their palms over `Middle`),
-- and side by side after it, each to the side of the field he came from.
export type TDap = {
	Land: Vector3,
	Way: Vector3,
	Slid: Vector3,
	Near: Vector3,
	Blown: Vector3,
	To: Vector3,
	KaneAt: Vector3,
	DocAt: Vector3,
	Middle: Vector3,
	KaneStands: Vector3,
	DocStands: Vector3,
	KaneFights: Vector3,
	DocFights: Vector3,
}
-- Chest to chest as their palms meet: nearer, two bodies read as holding each other.
local APART = 3.7

function bravoOut.Dap(site: TSite): TDap
	local crystal, squad, right = bravoOut.Ground(site, KANE)
	local land = crystal + squad * 10.2 + right * 3
	local way = flat(land - site.Bodies[KANE].Position).Unit
	local slid = land + way * 0.5
	local near = crystal + right * 8.6 + squad * 6.6
	local blown = near + (near - crystal).Unit * 3.6 + flat(near - land).Unit * 3.2
	local between = flat(blown - slid)
	local to = between.Unit
	local kaneAt = slid + to * (between.Magnitude - APART) * 0.36
	local docAt = kaneAt + to * APART
	local middle = (kaneAt + docAt) / 2

	return {
		Land = land,
		Way = way,
		Slid = slid,
		Near = near,
		Blown = blown,
		To = to,
		KaneAt = kaneAt,
		DocAt = docAt,
		Middle = middle,
		KaneStands = middle - to * 2.7,
		DocStands = middle + to * 2.7,
		KaneFights = (squad * 0.6 - to).Unit,
		DocFights = (squad * 0.6 + to).Unit,
	}
end

-- What Doc's scene is played on: the way Kane comes out and the way he looks, off the foot of his spire.
function bravoOut.KaneAxes(site: TSite): (Vector3, Vector3, Vector3)
	local kane = site.Bodies[KANE]
	local base = kane.Position - Vector3.new(0, kane.Position.Y - site.Crystals[KANE].Y, 0)
	return base, flat(site.Places[KANE].LookVector).Unit, flat(kane.LookVector).Unit
end

-- The way the one that comes for Doc is from Kane's crystal, and before it.
function bravoOut.ComesFrom(site: TSite): (Vector3, Vector3)
	local base, front, face = bravoOut.KaneAxes(site)
	return base, (front * 6 - face * 6.4).Unit
end

-- Where trooper `who` ends their scene, on the floor, and the way they look.
function bravoOut.Ends(site: TSite, who: number): (Vector3, Vector3)
	if who == KANE then
		local dap = bravoOut.Dap(site)
		return dap.KaneStands, dap.KaneFights
	elseif who == DOC then
		local base, front, face = bravoOut.KaneAxes(site)
		local _, comes = bravoOut.ComesFrom(site)
		local at = base + front * 10.6 - face * 0.4
		return at, flat(base + comes * bravoOut.COMES_OUT - at).Unit
	end

	local out = flat(site.Places[who].LookVector).Unit
	local body = site.Bodies[who].Position
	local from = Vector3.new(body.X, site.Crystals[who].Y, body.Z)
	if who == MIRA then return from + out * (bravoOut.ROCK.End + 4.6), out end
	local stop = from + out * (bravoOut.ROCK.End + 4.4)
	return stop + flat(site.Bodies[KANE].Position - stop).Unit * 0.8, out
end

return table.freeze(bravoOut)
