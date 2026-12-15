"""The black market's cave: the Spider Queen's lair behind a cave mouth in a wall of the plaza, on the plaza's own floor
(PlanBlackMarket.md section 5, Maps.md section 17), from the repo's root:

    python3 tools/lobby/black_market.py plan <dump.json> <out dir> [--afk]   the parts, a preview dump and the checks
    python3 tools/lobby/black_market.py push <out dir> [lobby|afk]           into the place's Studio, in Edit

`plan` reads a playtest's dump taken before any market was built (tools/lobby/preview.py dump) and writes
`<out>/market.json` (the flat list of range.py: {n, c, p (the parent's index, 0 = Workspace.Lobby), cf, s, ...}),
`<out>/preview.json` (the dump with the plan applied, for `preview.py render`) and prints its checks. `push` builds
Workspace.Lobby.BlackMarket beside the old one and swaps them only when every instance was made.

Everything is drawn in the LOBBY's coordinates; the AFK world's is the same thing moved to its mouth (PLACES' `to`).
What is built, all of it standing still (BlackMarketController draws what moves: her, her cocoons, the mist in the
door):

  Mouth   the cave mouth in a wall of the plaza: a solid front of rock round the opening, web.
  Lair    the cave straight behind it: walls and a roof of stepped stud blocks, crystals in the shards' colours, her
          web across the far corner with her dais under it, webs from wall to wall.
  Block   what the cave stands in (a Part cannot have a hole): the wall's block, replaced by the pieces round it.

Change the numbers here together with src/Lobby/Shared/Core/LairCore.luau: the client stands her, hangs the cocoons
and draws the mist by them, never by finding a part."""
import json
import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shard_crystals  # noqa: E402
import web_models  # noqa: E402

STUD = "rbxassetid://7447638591"
# The plaza's greys, and three darker for rock in the dark.
HULL = "#3e4048"
# The scenery's pillars (the ones that stood where the cave is): their grey, and the neon round the one in its middle.
PILLAR = "#4b4c56"
BAND_COLOR = "#6db665"
ROCKS = ("#3e4048", "#35363e", "#2d2e36", "#26272e")
ROCK_LIGHT = "#4b4c56"
INK = "#0d0d11"
# The cave's inside: the lobby is lit the same indoors as out (Ambient 250), so its dark is its rock's own.
INNER = ("#2a2b33", "#23242b", "#1c1d23", "#16171c")
# Silk is fine glowing thread (VFX.md 43): Neon, well short of white (near white it bloomed into bars in Studio).
SILK = "#8f8d86"
SILK_DIM = "#6a6964"
BEAD = "#d6d4cc"
# The match's own web: the orb web a glob leaves on the floor (Assets/effects/spider/web.png, images.json).
WEB = "rbxassetid://125570642499933"
# Each kind's shard (TEnemyEnergy.Color): Basic, Fast, Exploding, Slammer, Sarcophagus Guard, T-Rex, Spider Queen.
SHARDS = ("#33d980", "#59bfff", "#ff2e8b", "#8c5aff", "#9ebad9", "#ffc13b", "#ff3a2a")
ORDER = shard_crystals.ORDER
assert tuple(shard_crystals.SHARDS[name] for name in ORDER) == SHARDS

# The mouth (the lobby's): its middle, its two sides (the wall of LEADERBOARDS ends at x -33, the range's porch starts
# at -21.07), the wall's face and the plaza's floor.
FACE, GROUND = -61.17, 0.9
# The front stands across the plaza's corner, from LEADERBOARDS' pier to the range's (the user's: it fills the diagonal
# between the two walls, never past them): its outer face's middle on the floor (x, z), the way in (degrees south of
# east: square to that diagonal), its half length, the opening's half width and height over the floor, its
# thickness and its top.
DOOR_AT = (-27.85, -53.35)
WAY_IN = 45.0
FRONT_HALF = 9.4
OPEN_HALF, OPEN_HIGH = 7.5, 18.0
FRONT = 2.0
FRONT_TOP = 25.0
IN_X, IN_Z = math.cos(math.radians(WAY_IN)), -math.sin(math.radians(WAY_IN))
MOUTH_A = (DOOR_AT[0] - FRONT_HALF * -IN_Z, DOOR_AT[1] - FRONT_HALF * IN_X)
MOUTH_B = (DOOR_AT[0] + FRONT_HALF * -IN_Z, DOOR_AT[1] + FRONT_HALF * IN_X)

# The cavern: a corridor straight in from the front (wider than its opening), to a round dome, the same either side
# of the line from the door. What bounds it in the lobby: LEADERBOARDS' body (x -33) and the range's porch (its
# corner at x -19.2, z -48) either side of the corridor, the range's hall (x 30 north of z -58), a pillar south-west
# (its corner at x -34.8, z -92.5). The two buildings' banners (y 21.1 up: LEADERBOARDS' to x -22.2 at z -69, the
# range's at x -11.7 from z -58.8 north) end inside the corridor's haunches, which is why its vault is high only in
# the middle (round 7; since round 8 the flag at that end of each is cut off, tools/lobby/black_market_flags.py, and
# the vault is higher). Five pillars stood in it and are taken out (PLACES' `clear`). OX0 to OX1, OZ0 to FACE: what the wall's
# block loses.
OX0, OX1 = -33.0, 29.5
OZ0 = -90.0
FLOOR = GROUND + 0.1
# The dome: how far its middle is in from the front's outer face, its radius, its wall's height and its top's.
REACH_TO_MIDDLE = 44.0
RADIUS = 28.0
CENTER = (DOOR_AT[0] + IN_X * REACH_TO_MIDDLE, DOOR_AT[1] + IN_Z * REACH_TO_MIDDLE)
WALL_HIGH, DOME_HIGH = 14.0, 38.0
LAYERS = 12
SHELL = 2.5
FILL_TOP = 26.0
# The corridor: its half width, how far in its walls run (to inside the dome's wall), its walls' top, and its vault
# from the haunches to the crown: (from this far off the middle, the underside's height).
CORRIDOR_HALF = 9.8
REACH = REACH_TO_MIDDLE - math.sqrt(RADIUS ** 2 - CORRIDOR_HALF ** 2) + 0.4
CORRIDOR_TOP = 29.5
VAULT_STEPS = ((6.5, 21.5), (3.5, 24.5), (0.0, 26.5))
VAULT = VAULT_STEPS[-1][1]
# The corridor's rock ends this far off its middle (both buildings' banner posts stand just past it), and the
# pillar's grey over it is this thick, to this height.
CORRIDOR_OUT = 11.4
CLAD = 0.4
NECK_TOP = CORRIDOR_TOP + 0.5
# What is seen from outside (casing()): an eight-sided pillar round the dome: its sides' distance from the dome's
# middle, their thickness, its foot and top, its line of neon, and its lid inside the walls' tops.
DRUM = 31.3
DRUM_WALL = 1.2
DRUM_LOW, DRUM_TOP = GROUND - 6.0, 47.0
BAND = (38.5, 41.5)
LID = 41.5
# The rings that carry stalactites come in by no more than this past their radius, and the cap's lower block.
ROOF_JITTER = 0.5
CAP_HALF = 7.4
# Her orb web's hub stands this far behind her.
WEB_BACK = 7.0
# Where she stands (her dais' top): behind the dome's middle, facing the door, the open floor in front of her.
QUEEN_BACK = 10.0
QUEEN = (CENTER[0] + IN_X * QUEEN_BACK, FLOOR + 0.5, CENTER[1] + IN_Z * QUEEN_BACK)
# Her six cocoons hang on an arc in front of her (LairCore's numbers: checked here against the rock).
COCOON_RADIUS = 16.0
COCOON_ANGLES = (55, 33, 11, -11, -33, -55)

# How a place's copy stands: None for the lobby's own; else how far it is moved along x, y and z.
PLACE = None

entries = []
# The webs' meshes as files for the preview (silk_parts), and how many triangles each is.
WEB_OUT = os.path.join(web_models.OUT, "lair")
triangles = {}
# Every prism stood (its box's middle, its turn, its half size) and every point of silk, in the lobby's coordinates:
# plan() counts the silk inside a prism's box.
prisms, silk_points = [], []
WEB_IDS = json.load(open(os.path.join(WEB_OUT, "asset_ids.json"))) if os.path.exists(os.path.join(WEB_OUT, "asset_ids.json")) else {}
# Every part drawn or read from the dump, in the place's coordinates: (name, middle, rotation, half size, whether a
# body or a thread is stopped by it, whether it is seen, whether this plan made it). Threads, crystals and spikes are
# seated on these by rays, and the z-fight check reads them.
solids = []
loose = []  # threads that found no rock to end on
_rock = [None, -1]


def rgb(code):
    return [round(int(code[i : i + 2], 16) / 255, 4) for i in (1, 3, 5)]


def add(entry, parent):
    entry["p"] = parent
    entries.append(entry)
    return len(entries)


def group(name, parent, kind="Model", **extra):
    return add({"n": name, "c": kind, **extra}, parent)


IDENTITY = ((1, 0, 0), (0, 1, 0), (0, 0, 1))


def turned(yaw=0.0, pitch=0.0, roll=0.0):
    """Rows of a rotation: yaw about y, then pitch about x, then roll about z, in degrees."""
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    ry = ((cy, 0, sy), (0, 1, 0), (-sy, 0, cy))
    rx = ((1, 0, 0), (0, cp, -sp), (0, sp, cp))
    rz = ((cr, -sr, 0), (sr, cr, 0), (0, 0, 1))

    def mul(a, b):
        return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))

    return mul(mul(ry, rx), rz)


# The front's frame: its middle on the floor's plane (y 0), u along it from MOUTH_A to MOUTH_B, w out to the plaza.
MOUTH_AT = ((MOUTH_A[0] + MOUTH_B[0]) / 2, 0.0, (MOUTH_A[1] + MOUTH_B[1]) / 2)
MOUTH_ALONG = math.hypot(MOUTH_B[0] - MOUTH_A[0], MOUTH_B[1] - MOUTH_A[1])
MOUTH_HALF = MOUTH_ALONG / 2 + 1.1
XW, XE = MOUTH_A[0], MOUTH_B[0]
MOUTH_TURN = turned(-math.degrees(math.atan2(MOUTH_B[1] - MOUTH_A[1], MOUTH_B[0] - MOUTH_A[0])))
# The way out of the cave along the floor (x, z), and the dome's turn that faces it (ring(), polar()).
OUT = (MOUTH_TURN[0][2], MOUTH_TURN[2][2])
DOOR = math.degrees(math.atan2(OUT[0], OUT[1]))


def behind(x, z):
    """How far a point of the floor is behind the front's outer face."""
    return -((x - MOUTH_AT[0]) * OUT[0] + (z - MOUTH_AT[2]) * OUT[1])


def mul3(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def placed(point):
    """A point of the drawing where this place has it."""
    if PLACE is None:
        return tuple(point)
    return (point[0] + PLACE[0], point[1] + PLACE[1], point[2] + PLACE[2])


def note(name, middle, rotation, size, hard, seen, own=True):
    solids.append((name, np.array(middle, float), np.array(rotation, float), np.array(size, float) / 2, hard, seen, own))


def box(name, parent, lo, hi, color, stud="", tile=2, solid=True, material="SmoothPlastic", origin=(0, 0, 0),
        rotation=IDENTITY, shadow=None, **extra):
    """A box from `lo` to `hi` in a frame (an origin and a rotation's rows) that lands it in the world."""
    size = [round(hi[i] - lo[i], 4) for i in range(3)]
    assert min(size) > 0, (name, lo, hi)
    local = [(lo[i] + hi[i]) / 2 for i in range(3)]
    centre = [origin[i] + sum(rotation[i][j] * local[j] for j in range(3)) for i in range(3)]
    centre = list(placed(centre))
    flat = [round(rotation[i][j], 6) for i in range(3) for j in range(3)]
    entry = {
        "n": name, "c": "Part", "cf": [round(v, 4) for v in centre] + flat, "s": size, "Color": rgb(color),
        "Material": material, "Anchored": True, "CanCollide": solid, "CanQuery": solid, "CanTouch": False,
        "CastShadow": solid if shadow is None else shadow, "Transparency": 0, **extra,
    }
    owner = add(entry, parent)
    note(name, centre, rotation, size, solid, entry["Transparency"] < 1)
    for face in stud.split():
        add({"n": "Stud", "c": "Texture", "Texture": STUD, "Face": face, "StudsPerTileU": tile, "StudsPerTileV": tile}, owner)
    return owner


ALL = "Top Bottom Front Back Left Right"


def rock():
    """The rock as arrays: middles, rotations and half sizes of everything that stops a thread."""
    if _rock[1] != len(solids):
        hard = [s for s in solids if s[4]]
        _rock[0] = (np.array([s[1] for s in hard]), np.array([s[2] for s in hard]), np.array([s[3] for s in hard]))
        _rock[1] = len(solids)
    return _rock[0]


def cast(a, b):
    """How far along the way from `a` to `b` (0 to 1) the first rock is met; None with none. From inside rock: 0."""
    middles, turns, halves = rock()
    a, d = np.array(a, float), np.array(b, float) - np.array(a, float)
    start = np.einsum("nij,ni->nj", turns, a - middles)
    way = np.einsum("nij,i->nj", turns, d)
    with np.errstate(divide="ignore", invalid="ignore"):
        t1, t2 = (-halves - start) / way, (halves - start) / way
    still = np.abs(way) < 1e-12
    out = still & (np.abs(start) > halves)
    near = np.where(still, np.where(out, np.inf, -np.inf), np.minimum(t1, t2)).max(axis=1)
    far = np.where(still, np.where(out, -np.inf, np.inf), np.maximum(t1, t2)).min(axis=1)
    hit = (near <= far) & (far >= 0) & (near <= 1)
    if not hit.any():
        return None
    return float(np.maximum(near[hit], 0).min())


def unit(v):
    length = math.sqrt(sum(c * c for c in v))
    return tuple(c / length for c in v)


def along(a, way, far):
    return tuple(a[i] + way[i] * far for i in range(3))


def into_rock(point, way, far=8.0, sink=0.15):
    """`point` moved along `way` (a unit) to just inside the first rock; None with none within `far`."""
    found = cast(point, along(point, way, far))
    if found is None:
        return None
    return along(point, way, found * far + sink)


def light(parent, color, brightness, reach):
    add({"n": "Glow", "c": "PointLight", "Color": rgb(color), "Brightness": brightness, "Range": reach, "Shadows": False}, parent)


def strand(name, parent, a, b, thick, color=SILK, material="Neon"):
    """A thread of silk from `a` to `b`: a thin box along the line, never collided with."""
    d = [b[i] - a[i] for i in range(3)]
    length = math.sqrt(sum(v * v for v in d))
    if length < 0.05:
        return
    z = [v / length for v in d]
    up = (0, 1, 0) if abs(z[1]) < 0.95 else (1, 0, 0)
    x = [up[1] * z[2] - up[2] * z[1], up[2] * z[0] - up[0] * z[2], up[0] * z[1] - up[1] * z[0]]
    xl = math.sqrt(sum(v * v for v in x))
    x = [v / xl for v in x]
    y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]]
    rotation = tuple((x[i], y[i], z[i]) for i in range(3))
    mid = tuple((a[i] + b[i]) / 2 for i in range(3))
    box(name, parent, (-thick / 2, -thick / 2, -length / 2), (thick / 2, thick / 2, length / 2), color, solid=False,
        material=material, origin=mid, rotation=rotation, shadow=False)


def tie(name, parent, a, b, thick, color=SILK, far=8.0):
    """A thread through `a` and `b` (both in the air) run on at each end into the rock its line meets, so neither end
    hangs in the air. Returns its two ends, or None (and a line in `loose`) when an end finds no rock."""
    way = unit([b[i] - a[i] for i in range(3)])
    back = tuple(-v for v in way)
    end_a, end_b = into_rock(a, back, far), into_rock(b, way, far)
    if end_a is None or end_b is None:
        loose.append(name)
        return None
    strand(name, parent, end_a, end_b, thick, color)
    return end_a, end_b


def pinned(name, parent, a, way, thick, color=SILK, far=40.0, hairs=0.0, rng=None):
    """A thread from `a` along `way` to the rock it meets. With `hairs`, it parts in three that far before its pin,
    each hair to its own spot on the rock (a sac's threads do in the match). Returns its pin, or None."""
    way = unit(way)
    end = into_rock(a, way, far)
    if end is None:
        loose.append(name)
        return None
    strand(name, parent, a, end, thick, color)
    length = math.dist(a, end)
    if hairs and rng and length > hairs * 2.5:
        part = along(end, way, -hairs)
        side = unit((way[1] * 0.3 - way[2], way[2] * 0.2 - way[0] * 0.3 + 1e-3, way[0] - way[1] * 0.2))
        other = (way[1] * side[2] - way[2] * side[1], way[2] * side[0] - way[0] * side[2], way[0] * side[1] - way[1] * side[0])
        turn = rng.uniform(0, math.pi)
        for sign in (1, -1):
            lean = tuple(way[i] + sign * 0.42 * (side[i] * math.cos(turn) + other[i] * math.sin(turn)) for i in range(3))
            hair = into_rock(part, unit(lean), hairs + 5.0)
            if hair is not None:
                strand(name, parent, part, hair, thick * 0.62, color)
    return end


def sag(name, parent, a, b, drop, thick, pieces=7, color=SILK):
    """A thread hanging between two points, `drop` studs down at its middle. Returns its points."""
    points = []
    for i in range(pieces + 1):
        t = i / pieces
        points.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - drop * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t))
    for i in range(pieces):
        strand(name, parent, points[i], points[i + 1], thick, color)
    return points


def bow(name, parent, a, b, toward, share, thick, color=SILK, pieces=3):
    """A thread from `a` to `b` bowed toward the point `toward` by `share` of the way to it at its middle: an orb
    web's rings sag to the hub."""
    middle = tuple((a[i] + b[i]) / 2 + (toward[i] - (a[i] + b[i]) / 2) * share for i in range(3))
    control = tuple(2 * middle[i] - (a[i] + b[i]) / 2 for i in range(3))
    last = a
    for k in range(1, pieces + 1):
        t = k / pieces
        point = tuple((1 - t) ** 2 * a[i] + 2 * t * (1 - t) * control[i] + t * t * b[i] for i in range(3))
        strand(name, parent, last, point, thick, color)
        last = point


def picture(name, parent, middle, wide, yaw, fade=0.2):
    """The match's own web (the orb web a glob leaves on the floor), lying flat: one picture on a part nobody sees."""
    owner = box(name, parent, (-wide / 2, 0, -wide / 2), (wide / 2, 0.04, wide / 2), SILK, solid=False, origin=middle,
                rotation=turned(yaw), shadow=False, Transparency=1)
    add({"n": "Web", "c": "Decal", "Texture": WEB, "Face": "Top", "Transparency": fade}, owner)


def mix(a, b, t):
    ca, cb = rgb(a), rgb(b)
    return "#" + "".join(f"{round((ca[i] + (cb[i] - ca[i]) * t) * 255):02x}" for i in range(3))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


# Which prisms a cluster grows, by its size: the tall one in its middle (the first that fits under the rock over it)
# and the ones round it. The prisms are the meteor crystal's, at their own size: a pixel of theirs is the game's.
GROWN = (
    (1.0, ("Spire", "Tower", "Pillar"), ("Pillar", "Blade", "Stub", "Shard", "Tower")),
    (0.85, ("Tower", "Pillar", "Stub"), ("Blade", "Stub", "Shard", "Pillar")),
    (0.0, ("Stub", "Shard"), ("Shard",)),
)
# How far a prism's root is sunk in the rock it grows from.
ROOTED = 0.4


def prism(parent, kind, shard, foot_at, frame):
    """One of the meteor crystal's prisms in a shard's colour, its foot at `foot_at`, its y up `frame`'s."""
    mesh, size, middle = shard_crystals.PRISMS[kind]
    centre = placed(tuple(foot_at[i] + sum(frame[i][j] * middle[j] for j in range(3)) for i in range(3)))
    prisms.append((np.array(foot_at, float) + np.array(frame) @ np.array(middle), np.array(frame), np.array(size) / 2))
    owner = add({
        "n": kind, "c": "MeshPart", "cf": [round(v, 4) for v in centre] + [round(frame[i][j], 6) for i in range(3) for j in range(3)],
        "s": list(size), "ms": list(size), "MeshId": mesh, "Color": [1, 1, 1], "Material": "SmoothPlastic", "Anchored": True,
        "CanCollide": False, "CanQuery": False, "CanTouch": False, "CastShadow": False,
    }, parent)
    add({"n": "SurfaceAppearance", "c": "SurfaceAppearance", "ColorMapContent": f"shard:{shard}", "EmissiveMaskContent": "shard:glow",
         "EmissiveStrength": 1, "ResampleMode": "Pixelated"}, owner)
    return owner


def cluster(parent, at, normal, shard, rng, count=5, big=1.0):
    """Crystals out of the rock by `at` (a point in the air just off it, `normal` the way out of the rock): a tall one
    and smaller ones round it, each leaning away from the middle so no two meet, each seated by a ray down its own
    axis (the rock is uneven: one seated by a formula floated or was buried) and left out where rock stands in its
    way. `shard` is its colour's place in SHARDS. Returns how many were made."""
    holder = group("Crystals", parent)
    normal = unit(normal)
    ref = (1, 0, 0) if abs(normal[0]) < 0.8 else (0, 0, 1)
    side = unit(cross(normal, ref))
    other = cross(normal, side)
    first = rng.uniform(0, 360)
    made = 0
    mains, smalls = next((m, s) for least, m, s in GROWN if big >= least)
    wide0 = shard_crystals.PRISMS[mains[0]][1][0]
    for i in range(count):
        kinds = mains if i == 0 else (rng.choice(smalls),)
        if i == 0:
            lean, out, away = 0.0, (0, 0, 0), 0.0
        else:
            turn = math.radians(first + (i - 1) * 360 / (count - 1) + rng.uniform(-14, 14))
            out = tuple(side[k] * math.cos(turn) + other[k] * math.sin(turn) for k in range(3))
            lean = math.radians(rng.uniform(18, 32))
            away = 0.5 * (wide0 + shard_crystals.PRISMS[kinds[0]][1][0]) + 0.15
        axis = unit(tuple(normal[k] * math.cos(lean) + out[k] * math.sin(lean) for k in range(3)))
        start = tuple(at[k] + out[k] * away for k in range(3))
        if cast(start, start) is not None:
            continue
        found = cast(start, along(start, axis, -5.0))
        if found is None:
            continue
        foot_at = along(start, axis, -5.0 * found)
        # Its frame: y up its axis, turned about it by chance (a prism has a lit side: no two show the same one).
        x = unit(cross(axis, (0.31, 0.2, 0.93) if abs(axis[1]) > 0.9 else (0, 1, 0)))
        z = cross(x, axis)
        frame = mul3(tuple((x[k], axis[k], z[k]) for k in range(3)), turned(rng.uniform(0, 360)))
        # Rock in its way (a block proud of the one it grows from): a shorter prism, or left out.
        for kind in kinds:
            _, (wide, tall, _), _ = shard_crystals.PRISMS[kind]
            clear = True
            for du, dw in ((0, 0), (0.5, 0), (-0.5, 0), (0, 0.5), (0, -0.5)):
                edge = tuple(foot_at[k] + frame[k][0] * du * wide + frame[k][2] * dw * wide for k in range(3))
                if cast(along(edge, axis, 0.6), along(edge, axis, tall + 0.3)) is not None:
                    clear = False
            if clear:
                break
        else:
            continue
        owner = prism(holder, kind, ORDER[shard], along(foot_at, axis, -ROOTED), frame)
        if i == 0:
            light(owner, SHARDS[shard], 0.3, 16)
        made += 1
    return made


def along_front(x, z):
    """How far a point of the floor is along the front from its middle (toward MOUTH_B)."""
    return (x - MOUTH_AT[0]) * MOUTH_TURN[0][0] + (z - MOUTH_AT[2]) * MOUTH_TURN[2][0]


def inside(x, z, margin=0.0):
    """Whether a point of the floor is in the cavern's free room, `margin` clear of its rock: the dome, or the
    corridor from the front to it."""
    if math.hypot(x - CENTER[0], z - CENTER[1]) < RADIUS - margin:
        return True
    return abs(along_front(x, z)) < CORRIDOR_HALF - margin and FRONT + margin < behind(x, z) < REACH


def ceiling(r):
    """The dome's underside over a point `r` from its middle, as a smooth dome (its steps are all under it)."""
    if r >= RADIUS:
        return WALL_HIGH
    return WALL_HIGH + (DOME_HIGH - WALL_HIGH) * math.sqrt(1 - (r / RADIUS) ** 2)


def facing():
    """The way she faces along the floor: (x, z), a unit: straight down the corridor at the door."""
    return OUT


def polar(off, reach):
    """A point of the floor `reach` from the dome's middle, `off` degrees round from the door's line: (x, z)."""
    turn = math.radians(DOOR + off)
    return CENTER[0] + math.sin(turn) * reach, CENTER[1] + math.cos(turn) * reach


def cocoons():
    """Where the six cocoons hang, (x, z) each: LairCore's own sum."""
    fx, fz = facing()
    base = math.atan2(fz, fx)
    return [(QUEEN[0] + math.cos(base + math.radians(a)) * COCOON_RADIUS, QUEEN[2] + math.sin(base + math.radians(a)) * COCOON_RADIUS)
            for a in COCOON_ANGLES]


def ring(parent, rng, inner, outer, y0, y1, count, palette, gap=None, jitter=1.2, rank=0):
    """A ring of rock round the dome's middle: `count` blocks from about `inner` to `outer`, each its own depth, none
    where `gap(angle off the door's line, in degrees)` says the corridor comes in. Every other block reaches a little
    lower and the ones between a little higher: neighbours overlap at their ends, and two undersides or two ledges on
    one plane flickered. Returns each block: its turn, how far in it comes, its underside and its width."""
    count += count % 2
    wide = 2 * outer * math.tan(math.pi / count) + 0.4
    made = []
    for i in range(count):
        angle = i * 360 / count
        off = (angle - DOOR + 180) % 360 - 180
        if gap and gap(off):
            continue
        # In steps of a twentieth, each ring a little off the one under it: two faces within a hair of one plane flicker.
        near = max(inner - round(rng.uniform(0, jitter) * 20) / 20 - 0.012 * (rank % 4), 0.0)
        lower, lift = (0.35, 0.0) if i % 2 else (0.0, 0.3)
        box("Rock", parent, (-wide / 2, y0 - lower, near), (wide / 2, y1 + lift, outer), rng.choice(palette), stud=ALL,
            origin=(CENTER[0], 0.0, CENTER[1]), rotation=turned(angle))
        made.append({"angle": angle, "off": off, "near": near, "under": y0 - lower, "wide": wide})
    return made


def casing(root):
    """What is seen of the cave from outside: the map's own pillar round the dome (studded grey, a line of neon round
    it near its top, as the pillars that stood here had) with eight sides so it clears both buildings, and the same
    grey over the corridor between them. The dome's rings, each block its own depth, are inside it."""
    holder = group("Casing", root)
    cx, cz = CENTER
    origin = (cx, 0.0, cz)
    side = (DRUM + DRUM_WALL) * math.tan(math.pi / 8)
    neck = CORRIDOR_OUT + CLAD

    def wall(name, k, x0, x1, y0, y1, z0, z1, color, **extra):
        return box(name, holder, (x0, y0, z0), (x1, y1, z1), color, origin=origin, rotation=turned(DOOR + k * 45), **extra)

    for k in range(8):
        if k == 0:
            # The side the corridor comes in at: a piece either side of it and one over it.
            for sign in (-1, 1):
                x0, x1 = sorted((sign * (neck - 0.2), sign * side))
                wall("Wall", k, x0, x1, DRUM_LOW - 0.2 * (k % 2), DRUM_TOP, DRUM, DRUM + DRUM_WALL, PILLAR, stud=ALL)
            wall("Wall", k, -neck + 0.2, neck - 0.2, NECK_TOP - 0.2, DRUM_TOP, DRUM, DRUM + DRUM_WALL, PILLAR, stud=ALL)
        else:
            wall("Wall", k, -side, side, DRUM_LOW - 0.2 * (k % 2), DRUM_TOP, DRUM, DRUM + DRUM_WALL, PILLAR, stud=ALL)
        # The line of neon, proud of the wall, its ends inside the ribs.
        wall("Band", k, -side, side, BAND[0], BAND[1], DRUM + DRUM_WALL - 0.1, DRUM + DRUM_WALL + 0.25, BAND_COLOR, material="Neon",
             solid=False, shadow=False)
        # A rib up each corner, over where two sides meet.
        corner = (DRUM + DRUM_WALL) / math.cos(math.pi / 8)
        box("Rib", holder, (-1.3, DRUM_LOW - 0.5, DRUM - 0.2), (1.3, DRUM_TOP + 0.6, corner + 0.45), HULL, stud=ALL, origin=origin,
            rotation=turned(DOOR + k * 45 + 22.5))
    # The lid, inside the walls' tops: four plates crossing, each its own height (two tops on one plane flicker).
    for k in range(4):
        wall("Lid", k, -DRUM * math.tan(math.pi / 8), DRUM * math.tan(math.pi / 8), LID - k * 0.15, LID + 1.5 + k * 0.3, -DRUM - 0.5, DRUM + 0.5, HULL,
             stud="Top")

    def part(name, lo, hi, color, **extra):
        return box(name, holder, lo, hi, color, origin=MOUTH_AT, rotation=MOUTH_TURN, **extra)

    # Over the corridor: its sides and roof in the pillar's grey, from the front's back into the pillar's wall, and a
    # brow on the front's top over the ends of the rock behind it.
    depth = -(REACH_TO_MIDDLE - DRUM - DRUM_WALL / 2)
    low = GROUND - 1.0
    for sign in (-1, 1):
        u0, u1 = sorted((sign * CORRIDOR_OUT, sign * neck))
        part("Side", (u0, low, depth), (u1, NECK_TOP, -FRONT), PILLAR, stud=ALL)
    part("Roof", (-CORRIDOR_OUT, CORRIDOR_TOP, depth), (CORRIDOR_OUT, NECK_TOP, -FRONT), PILLAR, stud=ALL)
    part("Brow", (-neck, FRONT_TOP, -FRONT), (neck, NECK_TOP + 0.4, -FRONT + 0.6), HULL, stud=ALL)
    return holder


def lair(root):
    rng = random.Random(1213)
    lair = group("Lair", root)
    low = GROUND - 1.0
    cx, cz = CENTER
    fx, fz = facing()
    origin = (cx, 0.0, cz)

    def part(holder, name, lo, hi, color, **extra):
        return box(name, holder, lo, hi, color, origin=MOUTH_AT, rotation=MOUTH_TURN, **extra)

    # The floor: a square under the dome and a strip at each of its sides (one plate that wide stood out of the
    # pillar's corners), all on one plane and none over another, and one down the corridor.
    shell = group("Shell", lair)
    box("Floor", shell, (cx - 23, GROUND - 1.5, cz - 23), (cx + 23, FLOOR, cz + 23), INNER[0], stud="Top")
    for sx, sz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        lo = (cx + (23 if sx > 0 else -29 if sx < 0 else -17), GROUND - 1.5, cz + (23 if sz > 0 else -29 if sz < 0 else -17))
        hi = (cx + (29 if sx > 0 else -23 if sx < 0 else 17), FLOOR, cz + (29 if sz > 0 else -23 if sz < 0 else 17))
        box("Floor", shell, lo, hi, INNER[0], stud="Top")
    part(shell, "Floor", (-CORRIDOR_OUT, GROUND - 0.5, -REACH - 2.0), (CORRIDOR_OUT, FLOOR + 0.03, -FRONT), INNER[0], stud="Top")
    # What closes the view past the front's ends, and the place of the pillar taken out by the range's way in.
    box("CornerWest", shell, (OX0 - 2.5, low, FACE), (OX0, FRONT_TOP - 0.35, FACE + 3.2), ROCKS[2], stud=ALL)
    box("CornerEast", shell, (MOUTH_B[0] - 0.7, low, -48.6), (MOUTH_B[0] + 2.2, FRONT_TOP - 0.6, MOUTH_B[1] + 1.2), ROCKS[2], stud=ALL)
    box("Fill", shell, (-7.1, low, -52.5), (OX1, FILL_TOP, -23.05), HULL, stud=ALL)

    # The corridor: two walls of uneven rock and a stepped vault, from the front's back to inside the dome's wall.
    corridor = group("Corridor", lair)
    for side in (-1, 1):
        w = -FRONT
        while w > -REACH + 0.1:
            deep = min(rng.uniform(3.0, 5.5), w + REACH)
            v = low
            while v < CORRIDOR_TOP - 0.1:
                tall = min(rng.uniform(3.0, 5.5), CORRIDOR_TOP - v)
                if CORRIDOR_TOP - (v + tall) < 1.5:
                    tall = CORRIDOR_TOP - v
                near = CORRIDOR_HALF - rng.uniform(0, 1.2)
                lo_u, hi_u = (near, CORRIDOR_OUT) if side > 0 else (-CORRIDOR_OUT, -near)
                part(corridor, "Rock", (lo_u, v, w - deep), (hi_u, v + tall, w), rng.choice(INNER), stud=ALL)
                v += tall
            w -= deep
    # The vault: steps from each haunch to the crown, side by side. Their tops and the walls' are under the roof's
    # grey (casing()), their ends behind the front.
    outer = CORRIDOR_OUT
    for u0, under in VAULT_STEPS:
        for side in (-1, 1):
            lo_u, hi_u = (u0, outer) if side > 0 else (-outer, -u0)
            part(corridor, "Vault", (lo_u, under, -REACH - 3.5), (hi_u, CORRIDOR_TOP, -FRONT), INNER[2], stud=ALL)
        outer = u0

    # The dome: a round wall in four courses, then rings stepping in to a cap, each block its own depth.
    rock_holder = group("Dome", lair)

    def mouth_gap(reach):
        half = math.degrees(math.asin(min((CORRIDOR_HALF + 0.6) / reach, 1.0)))
        return lambda off: abs(off) < half

    count = 46
    courses = (low, FLOOR + 3.5, FLOOR + 7.0, FLOOR + 10.5, WALL_HIGH)
    for rank, (y0, y1) in enumerate(zip(courses, courses[1:])):
        ring(rock_holder, rng, RADIUS, RADIUS + SHELL, y0, y1, count, INNER, gap=mouth_gap(RADIUS), jitter=1.6, rank=rank)
    step = (DOME_HIGH - WALL_HIGH) / LAYERS
    radii = [RADIUS * math.sqrt(1 - (k / LAYERS) ** 2) for k in range(LAYERS + 1)]
    rings = {}
    for k in range(1, LAYERS):
        y0 = WALL_HIGH + (k - 1) * step
        gap = mouth_gap(radii[k]) if y0 < VAULT else None
        rings[k] = ring(rock_holder, rng, radii[k], radii[k - 1] + SHELL, y0, y0 + step, max(12, round(count * radii[k - 1] / RADIUS)), INNER,
                        gap=gap, jitter=ROOF_JITTER if k >= 8 else 1.2, rank=k + 3)
    half = radii[LAYERS - 1] + 1.0
    box("Cap", rock_holder, (cx - half, DOME_HIGH - step, cz - half), (cx + half, DOME_HIGH + SHELL, cz + half), INNER[2], stud=ALL)
    cap_under = DOME_HIGH - step - 1.2
    box("Cap", rock_holder, (-CAP_HALF, cap_under, -CAP_HALF), (CAP_HALF, DOME_HIGH - step + 0.2, CAP_HALF), INNER[3], stud=ALL,
        origin=origin, rotation=turned(45))

    # Her dais in the dome's middle: two low eight-sided steps (each two squares, one turned).
    ground = group("Ground", lair)
    qx, qy, qz = QUEEN
    for wide, y0, y1, color in ((11.5, FLOOR - 0.3, FLOOR + 0.36, INNER[3]), (9.0, FLOOR + 0.2, qy, INNER[1])):
        for yaw in (0, 45):
            box("Dais", ground, (-wide, y0, -wide), (wide, y1 - (0.06 if yaw else 0), wide), color, stud=ALL, origin=(qx, 0.0, qz),
                rotation=turned(yaw + DOOR))

    hung = cocoons()
    for x, z in hung:
        assert inside(x, z, 3.0), ("a cocoon in the rock", x, z)
    # Her orb web's foot on the floor, behind her: nothing of the roof hangs through it.
    hub = (qx - fx * WEB_BACK, qz - fz * WEB_BACK)

    def by_web(x, z):
        return abs((x - hub[0]) * fx + (z - hub[1]) * fz) < 5.5

    # Crystals in the shards' colours, the same either side of her: out of the floor by the wall, the wall and the
    # roof. Each stands off the others and off every spike.
    glow = group("Crystals", lair)
    sites = []
    for off, reach, height, shards, big in (
        (34, RADIUS - 5.5, 0.0, (3, 0), 1.0), (46, RADIUS - 2.6, 11.0, (1, 4), 0.9), (88, RADIUS - 5.5, 0.0, (2, 5), 1.1),
        (97, RADIUS - 2.6, 13.0, (4, 1), 0.9), (142, RADIUS - 5.5, 0.0, (0, 3), 1.1), (152, RADIUS - 2.6, 11.5, (5, 2), 0.9),
        (174, RADIUS - 2.6, 9.0, (6, 6), 0.9), (30, 16.6, None, (5, 2), 0.9), (95, 16.8, None, (0, 3), 0.9),
        (150, 16.6, None, (2, 5), 0.9), (70, 5.0, None, (6, 6), 0.8),
    ):
        for side, shard in zip((1, -1), shards):
            x, z = polar(off * side, reach)
            ux, uz = unit((x - cx, 0, z - cz))[0], unit((x - cx, 0, z - cz))[2]
            if height is None:
                up = cast((x, 20.0, z), (x, 60.0, z))
                made = cluster(glow, (x, 20.0 + up * 40.0 - 0.7, z), (0, -1, 0), shard, rng, count=5, big=big)
            elif height == 0.0:
                made = cluster(glow, (x, FLOOR + 0.6, z), (0, 1, 0), shard, rng, count=6, big=big)
            else:
                made = cluster(glow, (x, FLOOR + height, z), (-ux, 0, -uz), shard, rng, count=5, big=big)
            assert made, ("a cluster with no crystal", off, side)
            sites.append((x, z, height is None))
    for side, shard in ((-1, 3), (1, 0)):
        at = tuple(MOUTH_AT[i] + MOUTH_TURN[i][0] * side * (CORRIDOR_HALF - 3.2) + MOUTH_TURN[i][2] * -(REACH * 0.55) for i in range(3))
        cluster(glow, (at[0], FLOOR + 0.6, at[2]), (0, 1, 0), shard, rng, count=4, big=0.6)

    # Stalactites: each hangs from one block of a ring, in that block's own turn, under the strip of it the ring
    # below leaves bare, its top inside that block alone. Stacks of three, each narrower.
    spikes = group("Spikes", lair)
    hosts = []
    for k in (9, 10, 11):
        limit = radii[k - 1] - ROOF_JITTER - 0.25
        for block in rings[k]:
            room = limit - block["near"] - 0.2
            x, z = polar(block["off"], block["near"] + 0.2 + room / 2)
            if room >= 1.3 and not by_web(x, z):
                hosts.append((room, x, z, block))
    rng.shuffle(hosts)
    hanging = []
    for room, x, z, block in hosts:
        if len(hanging) >= 14:
            break
        if any(math.hypot(x - a, z - b) < 4.0 for a, b in hung) or any(math.hypot(x - a, z - b) < 5.0 for a, b in hanging):
            continue
        if any(up and math.hypot(x - a, z - b) < 4.5 for a, b, up in sites):
            continue
        hanging.append((x, z))
        deep = min(room, 3.0) / 2
        wide = min(block["wide"] / 2 - 0.45, rng.uniform(1.0, 1.5))
        middle = block["near"] + 0.2 + room / 2
        y = block["under"] + 0.3
        for share in (1.0, 0.66, 0.4):
            tall = rng.uniform(1.6, 3.2) * (0.7 + share * 0.3)
            box("Spike", spikes, (-wide * share, y - tall, middle - deep * share), (wide * share, y, middle + deep * share), rng.choice(INNER),
                stud=ALL, origin=origin, rotation=turned(block["angle"]))
            y -= tall
    for u, w in ((3.4, -2.6), (-3.8, 1.8), (0.6, 4.2)):
        y, wide = cap_under + 0.3, rng.uniform(1.1, 1.5)
        for share in (1.0, 0.66, 0.4):
            tall = rng.uniform(1.8, 3.4) * (0.7 + share * 0.3)
            box("Spike", spikes, (u - wide * share, y - tall, w - wide * share), (u + wide * share, y, w + wide * share), rng.choice(INNER),
                stud=ALL, origin=origin, rotation=turned(45))
            y -= tall
    # Stalagmites stand on the floor just off the wall, turned as the wall is there.
    for off in (56, 108, 163, -56, -108, -163):
        wide = rng.uniform(1.2, 1.6)
        y = FLOOR - 0.3
        for share in (1.0, 0.66, 0.4):
            tall = rng.uniform(1.5, 2.8) * (0.7 + share * 0.3) + (0.3 if share == 1.0 else 0)
            box("Spike", spikes, (-wide * share, y, RADIUS - 4.0 - wide * share), (wide * share, y + tall, RADIUS - 4.0 + wide * share),
                rng.choice(INNER), stud=ALL, origin=origin, rotation=turned(DOOR + off))
            y += tall

    web(lair, rng)
    return lair


def silk_parts(name, parent, made):
    """Webs (web_models': each a web and the frame it stands in, in the lobby's coordinates) as two meshes, one of
    silk and one of its beads of light, written beside the plan for the preview. Nothing collides with them."""
    os.makedirs(WEB_OUT, exist_ok=True)
    built = [(web_models.build(web, "cut", frame), frame) for web, frame in made]
    for kind, index, color, material in (("", 0, web_models.SILK[0], "SmoothPlastic"), ("Beads", 1, BEAD, "Neon")):
        stood = [web_models.in_world(both[index], frame) for both, frame in built]
        silk_points.extend(points for points, _, _, _ in stood)
        middle, size, count = web_models.write_joined(os.path.join(WEB_OUT, f"{name}{kind}.mesh"), stood)
        owner = add({
            "n": name + kind, "c": "MeshPart", "cf": [round(v, 4) for v in placed(middle)] + [1, 0, 0, 0, 1, 0, 0, 0, 1],
            "s": [round(v, 4) for v in size], "ms": [round(v, 4) for v in size], "MeshId": f"web:{name}{kind}", "Color": rgb(color),
            "Material": material, "Anchored": True, "CanCollide": False, "CanQuery": False, "CanTouch": False, "CastShadow": False,
        }, parent)
        if not kind:
            add({"n": "SurfaceAppearance", "c": "SurfaceAppearance", "ColorMapContent": "web:silk", "ResampleMode": "Pixelated"}, owner)
        triangles[name + kind] = count


def web(lair, rng):
    """Her silk as models (tools/lobby/web_models.py: smooth threads that taper, hang and widen into what they tie):
    an orb web behind her on guy lines to the rock; a sail in each of four corners, from a knot on the wall down to
    the floor; a drape of swags across each side of the dome; the match's own web lying on the floor. Every thread
    ends in rock or on another thread."""
    silk = group("Web", lair)
    qx, qy, qz = QUEEN
    cx, cz = CENTER
    fx, fz = facing()
    made = []
    # The orb's plane stands behind her, leaning out over her at its top.
    hub = np.array((qx - fx * WEB_BACK, FLOOR + 15.0, qz - fz * WEB_BACK))
    lean = 0.2
    down = np.array(unit((-fx * lean, -1.0, -fz * lean)))
    frame = web_models.stood(hub, hub + down, hub + np.array((fz, 0.0, -fx)), QUEEN)
    _, across, _, _ = frame

    def on_sheet(point):
        return hub + across * point[0] + down * point[1]

    # Its pins: where six lines out of the hub, in its plane, meet the rock.
    pins = []
    for k in range(6):
        angle = math.radians(30 + k * 60 + rng.uniform(-9, 9))
        way = np.array((math.cos(angle), math.sin(angle)))
        way3 = tuple(across * way[0] + down * way[1])
        start = along(tuple(hub), way3, 0.5)
        end = into_rock(start, way3, 44.0)
        if end is None:
            loose.append("Guy")
            continue
        pins.append(way * (math.dist(tuple(hub), end)))

    def hair(part, off):
        """Where a guy line's hair, from `part` toward `off` on the sheet, meets the rock."""
        start, toward = on_sheet(part), on_sheet(off)
        way = unit(toward - start)
        end = into_rock(tuple(start), way, math.dist(start, toward) + 6.0)
        if end is None:
            return None
        return part + np.array((np.dot(np.array(end) - start, across), np.dot(np.array(end) - start, down)))

    nearest = min(np.linalg.norm(pin) for pin in pins)
    silk_parts("OrbWeb", silk, [(web_models.orb(seed=11, radius=min(11.0, nearest - 3.0), spokes=15, back=0.0, pins=pins, hair=hair, bowl=nearest), frame)])

    def rim(off, height, back=4.0):
        """A point in the air `back` studs in from the wall at `off`, and the way from it out to the wall."""
        x, z = polar(off, RADIUS - back)
        out = unit((x - cx, 0, z - cz))
        return (x, height, z), out

    for sign in (1, -1):
        # A drape across the dome's side: a thick thread tied into the rock at both ends, swags under it, drips.
        (a, out_a), (b, out_b) = rim(62 * sign, WALL_HIGH + 5.5), rim(166 * sign, WALL_HIGH + 7.0)
        end_a, end_b = into_rock(a, out_a), into_rock(b, out_b)
        if end_a is None or end_b is None:
            loose.append("Drape")
        else:
            flat = math.hypot(end_b[0] - end_a[0], end_b[2] - end_a[2])
            frame = web_models.stood(end_a, (end_a[0], end_a[1] - 1.0, end_a[2]), end_b, (cx, FLOOR, cz))
            made.append((web_models.drape(seed=7 if sign > 0 else 19, span=flat, drop=5.2, thick=1.3, lift=end_a[1] - end_b[1], deep=3.2), frame))
        # A sail in a corner: a knot high on the wall, threads fanned down from it to a line across the floor.
        for off, height in ((70, 9.5), (124, 8.0)):
            top, out = rim(off * sign, FLOOR + height, back=3.0)
            pin = into_rock(top, out)
            if pin is None:
                loose.append("Sail")
                continue
            knot = along(pin, out, -0.3)
            x, z = polar((off - 7.0) * sign, RADIUS - 3.0)
            foot = into_rock((x, FLOOR + 1.0, z), (0, -1, 0), 3.0, sink=0.0)
            x, z = polar((off + 11.0) * sign, RADIUS - 12.5)
            far = into_rock((x, FLOOR + 1.0, z), (0, -1, 0), 3.0, sink=0.0)
            if foot is None or far is None:
                loose.append("Sail")
                continue
            under = polar(off * sign, RADIUS - 1.0)
            frame = web_models.stood(knot, foot, far, (under[0], FLOOR + 1.5, under[1]))
            origin, sx, sy, _ = frame
            reach = np.array(far) - origin
            made.append((web_models.sail(seed=3 + off + sign, high=math.dist(knot, foot), out=float(np.dot(reach, sx)),
                                         far_y=float(np.dot(reach, sy))), frame))
    silk_parts("SideWebs", silk, made)
    # The match's web on the floor, either side of the open ground before her, and one down the corridor.
    side = (fz, -fx)
    for u, ahead, wide, yaw in ((15.0, 17.0, 13.0, 20), (-15.0, 17.0, 13.0, 200), (0.0, 25.0, 11.0, 75)):
        picture("FloorWeb", silk, (qx + fx * ahead + side[0] * u, FLOOR + 0.02, qz + fz * ahead + side[1] * u), wide, DOOR + yaw)
    at = tuple(MOUTH_AT[i] + MOUTH_TURN[i][2] * -(REACH * 0.5) for i in range(3))
    picture("FloorWeb", silk, (at[0], FLOOR + 0.06, at[2]), 12.0, DOOR + 140, fade=0.3)


def mouth(root):
    """The cave mouth, across the plaza's corner: a solid front of rock round the opening (so nothing behind it shows
    at its corners) and blocks proud of it for the frame, all drawn in the front's own frame (u along it, w out of
    it). The opening is left clear: the client hangs its mist in it."""
    rng = random.Random(77)
    holder = group("Mouth", root)
    top = FRONT_TOP
    lintel = GROUND + OPEN_HIGH
    high = FRONT_TOP - GROUND
    low = GROUND - 1.0
    edge = MOUTH_HALF

    def part(name, lo, hi, color, **extra):
        return box(name, holder, lo, hi, color, stud=ALL, origin=MOUTH_AT, rotation=MOUTH_TURN, **extra)

    def at(u, v, w):
        return tuple(MOUTH_AT[i] + MOUTH_TURN[i][0] * u + (v if i == 1 else 0) + MOUTH_TURN[i][2] * w for i in range(3))

    def way(u, v, w):
        return unit(tuple(MOUTH_TURN[i][0] * u + (v if i == 1 else 0) + MOUTH_TURN[i][2] * w for i in range(3)))

    # The front: two piers and a lintel, the wall's thickness, whole.
    part("PierWest", (-edge, low, -FRONT), (-OPEN_HALF, top, 0), ROCKS[1])
    part("PierEast", (OPEN_HALF, low, -FRONT), (edge, top, 0), ROCKS[1])
    head = part("Lintel", (-OPEN_HALF, lintel, -FRONT), (OPEN_HALF, top, 0), ROCKS[2])
    light(head, SHARDS[6], 0.3, 16)
    # The threshold: one plate across the opening, over the ragged ends of the floor's strips.
    box("Threshold", holder, (-OPEN_HALF, GROUND - 0.5, -FRONT), (OPEN_HALF, FLOOR + 0.03, 0), INNER[0], stud="Top Front",
        origin=MOUTH_AT, rotation=MOUTH_TURN)
    # The frame: rock proud of the front, never behind it: jambs up each pier, an arch stepping in over the opening,
    # a keystone.
    for side in (-1, 1):
        v = low
        while v < lintel - 5.0:
            tall = min(rng.uniform(2.4, 4.0), lintel - 5.0 - v)
            if lintel - 5.0 - (v + tall) < 1.4:
                tall = lintel - 5.0 - v
            lip = OPEN_HALF + rng.uniform(-0.3, 0.4)
            lo_u, hi_u = (lip, edge - 0.6) if side > 0 else (-edge + 0.6, -lip)
            part("Jamb", (lo_u, v, 0), (hi_u, v + tall, rng.uniform(0.8, 1.6)), rng.choice(ROCKS[:3]))
            v += tall
        for step, (u0, u1, v0, v1) in enumerate((
            (OPEN_HALF - 0.6, edge - 0.6, OPEN_HIGH - 5.0, OPEN_HIGH - 3.0),
            (OPEN_HALF - 1.6, edge - 0.6, OPEN_HIGH - 3.0, OPEN_HIGH - 1.4),
            (OPEN_HALF - 3.0, edge - 0.6, OPEN_HIGH - 1.4, OPEN_HIGH - 0.2),
            (OPEN_HALF - 5.0, edge - 0.6, OPEN_HIGH - 0.2, OPEN_HIGH + 2.2),
            (2.0, edge - 1.8, OPEN_HIGH + 2.2, high - 0.4),
        )):
            lo_u, hi_u = (u0, u1) if side > 0 else (-u1, -u0)
            part("Arch", (lo_u, GROUND + v0, 0), (hi_u, GROUND + v1, 0.8 + step * 0.18 + rng.uniform(0, 0.25)), rng.choice(ROCKS[:3]))
    part("Keystone", (-2.4, lintel - 1.0, 0), (2.4, top + 0.5, 1.9), ROCK_LIGHT)
    for side in (-1, 1):
        for k in range(3):
            u = side * (OPEN_HALF + 1.0 + k * 0.4)
            s = 1.9 - k * 0.45
            part("Rubble", (u - s / 2, low, 1.2 + k * 0.6), (u + s / 2, GROUND + s * 0.8, 1.2 + k * 0.6 + s), rng.choice(ROCKS))

    # A cobweb in each of the opening's top corners, in the front's thickness: fanned out of the corner, its two outer
    # threads landing on the jamb and under the lintel.
    silk = group("Web", holder)
    depth = -FRONT / 2
    made = []
    for side in (-1, 1):
        corner = at(side * OPEN_HALF, lintel, depth)
        frame = web_models.stood(corner, at(side * OPEN_HALF, lintel - 1.0, depth), at(0.0, lintel, depth), at(0.0, lintel - 4.0, depth + 6.0))
        made.append((web_models.cobweb(seed=5 if side > 0 else 9, radius=5.2), frame))
    silk_parts("MouthWeb", silk, made)
    # Her web spilled out of the door onto the plaza's floor: the match's own, one picture.
    picture("FloorWeb", silk, at(0.4, GROUND + 0.02, 6.6), 13.0, DOOR + 35, fade=0.15)
    for side, shard in ((-1, 3), (1, 0)):
        cluster(holder, at(side * (OPEN_HALF + 1.6), GROUND + 0.6, 4.8), (0, 1, 0), shard, rng, count=4, big=0.55)
    return holder


def rect_minus(rect, holes):
    """A rectangle (x0, x1, z0, z1) less `holes`, as rectangles: strips along x at every hole's edge, each strip's free
    runs of z, strips with the same runs joined."""
    x0, x1, z0, z1 = rect
    xs = sorted({x0, x1} | {min(max(h[k], x0), x1) for h in holes for k in (0, 1)})
    strips = []
    for a, b in zip(xs, xs[1:]):
        if b - a < 0.02:
            continue
        cuts = sorted((max(h[2], z0), min(h[3], z1)) for h in holes if h[0] < b - 0.01 and h[1] > a + 0.01 and h[3] > z0 and h[2] < z1)
        runs, at = [], z0
        for c0, c1 in cuts:
            if c0 - at > 0.02:
                runs.append((at, c0))
            at = max(at, c1)
        if z1 - at > 0.02:
            runs.append((at, z1))
        if strips and strips[-1][2] == runs and abs(strips[-1][1] - a) < 1e-6:
            strips[-1] = (strips[-1][0], b, runs)
        else:
            strips.append((a, b, runs))
    return [(a, b, r0, r1) for a, b, runs in strips for r0, r1 in runs]


def stud_offsets(texture, whole, piece):
    """A Top or Bottom Texture's offsets on a piece cut from an unturned part, so its studs carry on the part's: a
    face's studs count from its corner at +X (Top) or -X (Bottom) and +Z (tools/lobby/drop_bays.py's, which has why)."""
    (wx0, wx1, wz0, wz1), (px0, px1, pz0, pz1) = whole, piece
    u0, v0 = texture.get("OffsetStudsU", 0), texture.get("OffsetStudsV", 0)
    u = u0 + (wx1 - px1) if texture["Face"] == "Top" else u0 + (px0 - wx0)
    v = v0 + (wz1 - pz1)
    return round(u % texture["StudsPerTileU"], 4), round(v % texture["StudsPerTileV"], 4)


def carve(root, items, cuts):
    """Each part of `cuts` ({middle, holes}) replaced by the pieces round its holes, with the part's own colour,
    material and studs. Works in the place's own coordinates. Returns the parts' indexes in `items`."""
    holder = group("Block", root)
    gone = []
    for cut in cuts:
        index = next((i for i, item in enumerate(items) if item.get("c") == "Part" and "cf" in item
                      and all(abs(item["cf"][k] - cut["middle"][k]) < 0.05 for k in range(3))), None)
        if index is None:
            raise SystemExit(f"the part to cut at {cut['middle']} is not in the dump: plan from one taken before any market")
        part = items[index]
        gone.append(index)
        (cx, cy, cz), (sx, sy, sz) = part["cf"][:3], part["s"]
        whole = (cx - sx / 2, cx + sx / 2, cz - sz / 2, cz + sz / 2)
        textures = [item for item in items if item["p"] == index + 1 and item.get("c") == "Texture"]
        for piece in rect_minus(whole, cut["holes"]):
            px0, px1, pz0, pz1 = piece
            entry = {
                "n": cut["name"], "c": "Part", "cf": [round((px0 + px1) / 2, 4), cy, round((pz0 + pz1) / 2, 4), 1, 0, 0, 0, 1, 0, 0, 0, 1],
                "s": [round(px1 - px0, 4), sy, round(pz1 - pz0, 4)], "Color": part["Color"], "Material": part["Material"],
                "Anchored": True, "CanCollide": True, "CanQuery": True, "CanTouch": False, "CastShadow": True, "Transparency": 0,
            }
            if part.get("MaterialVariant"):
                entry["MaterialVariant"] = part["MaterialVariant"]
            owner = add(entry, holder)
            for texture in textures:
                copy = {k: texture[k] for k in ("n", "c", "Texture", "Face", "StudsPerTileU", "StudsPerTileV") if k in texture}
                if texture["Face"] in ("Top", "Bottom"):
                    copy["OffsetStudsU"], copy["OffsetStudsV"] = stud_offsets(texture, whole, piece)
                add(copy, owner)
    return gone


def hole(x0, x1, z0, z1):
    """A hole of the drawing where this place has it: (x0, x1, z0, z1)."""
    a, b = placed((x0, 0, z0)), placed((x1, 0, z1))
    return (a[0], b[0], a[2], b[2])


# Each place: how its copy stands (`to`: how far it is moved along x and z; None for the lobby's own), the wall's block
# it stands in (found by its middle), what stood in the mouth's way (`moves`: the child of `path` whose middle is `near`,
# moved `by`), and where what stands on the block is taken away from (`clear`: every child of these whose middle is
# over the cave).
#   Lobby: in the block between LEADERBOARDS and the range's porch; a green lamp hung where the mouth is, a plant bed
#     and a lamp stood on the block's top, and five of the scenery's pillars stood where the cavern is (one behind
#     the block, one between it and the range's way in, its place filled with rock, three south of the block).
#   AFK: in the lawn's south wall, right of the AFK letters' plinth, the whole cave 0.4 up, on the lawn; the
#     planter in the way is taken out (an earlier push had moved it: found at either place).
PLACES = {
    "lobby": {
        "id": 105859632802526, "to": None, "block": (-6.6906, 5.5, -68.9881),
        "moves": [{"path": "Map.Lighting", "near": (-31.2373, 12.7747, -65.0058), "by": (0, 0, 8)}],
        "clear": ["Map.Scenery.Decorations.PlantBeds", "Map.Lighting.Lamps", "Map.Scenery.Pillars.pillars"],
        "clear_also": [{"path": "Map.Scenery.Pillars.pillars", "near": near} for near in (
            (11.6, 1.4, -39.7), (11.6, 32.2, -39.7), (8.4, 31.3, -103.0), (8.4, 54.5, -103.0), (-20.7, 12.4, -106.0),
            (-20.7, 38.6, -106.0), (-20.7, 41.9, -116.0), (-20.7, 73.9, -116.0))],
    },
    "afk": {
        "id": 74888852793140, "to": (-121.1, 0.4, 21.17), "block": (-145.1202, 5.5, -66.0),
        "moves": [], "clear": ["Map.AfkWorld"],
        "clear_also": [{"path": "Map.AfkWorld", "near": (-153.29, 3.02, -26.32)}],
    },
}


def path_of(items, index):
    found = []
    while index:
        found.append(items[index - 1]["n"])
        index = items[index - 1]["p"]
    return ".".join(reversed(found))


def box_of(items, index):
    """The middle of an entry: a part's own, a Model's parts' boxes' middle."""
    lows, highs = [1e9] * 3, [-1e9] * 3
    inside = {index + 1}
    for k, item in enumerate(items):
        if k != index and item["p"] not in inside:
            continue
        inside.add(k + 1)
        if "cf" in item and "s" in item:
            for axis in range(3):
                half = sum(abs(item["cf"][3 + axis * 3 + j]) * item["s"][j] / 2 for j in range(3))
                lows[axis] = min(lows[axis], item["cf"][axis] - half)
                highs[axis] = max(highs[axis], item["cf"][axis] + half)
    return [(lows[k] + highs[k]) / 2 for k in range(3)], inside


def moved_in_preview(items, moves):
    """What `push` moves out of the mouth's way, moved in the dump too."""
    for move in moves:
        holder = next((i + 1 for i in range(len(items)) if path_of(items, i + 1) == "Lobby." + move["path"]), None)
        for index, item in enumerate(items):
            if item["p"] != holder:
                continue
            middle, inside = box_of(items, index)
            if any(abs(middle[k] - move["near"][k]) > 1.5 for k in range(3)):
                continue
            for k in inside:
                if "cf" in items[k - 1]:
                    for axis in range(3):
                        items[k - 1]["cf"][axis] += move["by"][axis]


def cleared(items, paths, also):
    """Every child of `paths` standing over the cavern or at one of `also`'s places: (its path, its middle, the
    indexes of it and all under it). A path can be several holders of one name."""
    lo, hi = placed((OX0, 0, OZ0)), placed((OX1, 0, FACE))
    corner_lo, corner_hi = placed((OX0, 0, FACE)), placed((MOUTH_B[0], 0, MOUTH_B[1]))
    found = []
    for path in paths:
        holders = {i + 1 for i in range(len(items)) if path_of(items, i + 1) == "Lobby." + path}
        for index, item in enumerate(items):
            if item["p"] not in holders:
                continue
            middle, within = box_of(items, index)
            over = lo[0] < middle[0] < hi[0] and lo[2] < middle[2] < hi[2] and middle[1] > GROUND + 1.0
            front = corner_lo[0] < middle[0] < corner_hi[0] and corner_lo[2] < middle[2] < corner_hi[2] and item.get("c") == "Model"
            named = any(spot["path"] == path and all(abs(middle[k] - spot["near"][k]) < 2.5 for k in range(3)) for spot in also)
            if over or front or named:
                found.append((path, middle, within))
    return found


def resolved(entry, is_preview):
    """An entry with its content named for good: for the preview the files beside the plan (a map drawn 8 times
    over: ror samples none sharp), for the place the uploaded assets (`web:` and `shard:` left as they are where one
    is not uploaded yet: push refuses those)."""
    out = dict(entry)
    if is_preview and entry["n"] in shard_crystals.PRISMS and out.get("MeshId") == shard_crystals.PRISMS[entry["n"]][0]:
        out["MeshId"] = "file://" + os.path.join(shard_crystals.SOURCE, "export", "meshes", f"MeteorCrystal.{entry['n']}.mesh")
    for key in ("MeshId", "ColorMapContent", "EmissiveMaskContent"):
        value = out.get(key)
        if not isinstance(value, str) or value.split(":", 1)[0] not in ("web", "shard"):
            continue
        kind, name = value.split(":", 1)
        if kind == "web":
            local = os.path.join(WEB_OUT, "silk.png" if name == "silk" else f"{name}.mesh")
            known = WEB_IDS.get(name)
        elif name == "glow":
            local, known = shard_crystals.glow_local(), shard_crystals.GLOW
        else:
            local, known = shard_crystals.paths(name)[1], shard_crystals.ids().get(name)
        if is_preview:
            out[key] = "file://" + local
        elif known:
            if isinstance(known, dict):
                known = known.get("mesh") or known["image"]
            out[key] = known if str(known).startswith("rbxassetid") else f"rbxassetid://{known}"
    return out


def plan(dump_path, out, name):
    global PLACE
    place = PLACES[name]
    PLACE = place["to"]
    dump = json.load(open(dump_path))
    items = dump["list"]
    root = group("BlackMarket", 0, kind="Model", ModelStreamingMode="Atomic")
    # The wall's block loses the cave's whole footprint; the plaza's floor under it stays whole.
    cuts = [{"name": "Wall", "middle": place["block"], "holes": [hole(OX0, OX1, OZ0, FACE + 0.1)]}]
    gone = carve(root, items, cuts)
    taken = cleared(items, place["clear"], place.get("clear_also", []))
    # The place's own blocks near the cave (less what this plan takes out) are rock too: threads and crystals are
    # seated on the plaza's floor, and the z-fight check reads what the cave stands against.
    out_of_it = set(gone)
    for _, _, within in taken:
        out_of_it |= {k - 1 for k in within}
    middle = placed((CENTER[0], 0, CENTER[1]))
    for i, item in enumerate(items):
        if item.get("c") != "Part" or "cf" not in item or i in out_of_it or path_of(items, i + 1).startswith("Lobby.BlackMarket"):
            continue
        if math.hypot(item["cf"][0] - middle[0], item["cf"][2] - middle[2]) > 110 or item.get("Shape", "Block") != "Block":
            continue
        turn = [item["cf"][3 + r * 3 : 6 + r * 3] for r in range(3)]
        note(item["n"], item["cf"][:3], turn, item["s"], bool(item.get("CanCollide")), item.get("Transparency", 0) < 0.5, own=False)
    for entry in entries:
        if entry.get("c") == "Part":
            note(entry["n"], entry["cf"][:3], IDENTITY, entry["s"], True, True)
    casing(root)
    lair(root)
    mouth(root)

    os.makedirs(out, exist_ok=True)
    silk_map = os.path.join(WEB_OUT, "silk.png")
    web_models.tile(silk_map, web_models.SILK)
    web_models.tile(os.path.join(WEB_OUT, "silk_color.png"), web_models.SILK, grow=1)
    drawn = [resolved(entry, True) for entry in entries]
    json.dump([resolved(entry, False) for entry in entries], open(f"{out}/market.json", "w"))
    json.dump({"retire": [cut["middle"] for cut in cuts], "moves": place["moves"],
               "clear": [{"path": path, "near": middle} for path, middle, _ in taken]
               + [spot for spot in place.get("clear_also", []) if not any(all(abs(m[k] - spot["near"][k]) < 2.5 for k in range(3)) for _, m, _ in taken)]},
              open(f"{out}/report.json", "w"))

    # The preview: the dump without the parts cut or cleared, with this plan under Lobby.
    lobby = next(i + 1 for i in range(len(items)) if path_of(items, i + 1) == "Lobby")
    dropped = set()
    for _, _, within in taken:
        dropped |= within
    for i, item in enumerate(items):
        if (item["p"] == lobby and item["n"] == "BlackMarket") or item["p"] in dropped or i in gone:
            dropped.add(i + 1)
    kept, moved = [], {}
    for i, item in enumerate(items):
        if i + 1 not in dropped:
            kept.append(item)
            moved[i + 1] = len(kept)
    for item in kept:
        item["p"] = moved.get(item["p"], 0)
    moved_in_preview(kept, place["moves"])
    base = len(kept)
    for entry in drawn:
        kept.append({**entry, "p": moved[lobby] if entry["p"] == 0 else base + entry["p"]})
    dump["list"] = kept
    json.dump(dump, open(f"{out}/preview.json", "w"))

    fights = zfights()
    print(f"{len(entries)} instances ({sum(1 for e in entries if e['c'] == 'Part')} parts), cleared: {len(taken)}, z-fights: {len(fights)}, "
          f"loose threads: {len(loose)}")
    points = np.concatenate(silk_points)
    through = sum(int((np.abs((points - middle) @ turn) < half * 0.8).all(axis=1).sum()) for middle, turn, half in prisms)
    print(f"  silk inside a crystal: {through} points")
    print("  triangles:", ", ".join(f"{name} {count}" for name, count in triangles.items()),
          f"; crystals: {sum(1 for e in entries if e.get('MeshId', '').startswith('rbxassetid'))} prisms")
    for line in fights[:400]:
        print("  z-fight:", line)
    if loose:
        print("  loose:", sorted(set(loose)))


def clipped(polygon, low, high):
    """A flat polygon (2D points) cut to the rectangle `low` to `high`."""
    for axis in (0, 1):
        for bound, keep in ((low[axis], 1), (high[axis], -1)):
            cut = []
            for k, point in enumerate(polygon):
                last = polygon[k - 1]
                a, b = (last[axis] - bound) * keep, (point[axis] - bound) * keep
                if (a >= 0) != (b >= 0):
                    t = a / (a - b)
                    cut.append((last[0] + (point[0] - last[0]) * t, last[1] + (point[1] - last[1]) * t))
                if b >= 0:
                    cut.append(point)
            polygon = cut
            if not polygon:
                return polygon
    return polygon


def sealed(point):
    """Whether a point (of the drawing) is in the closed space between the cave's rock and its casing, which nothing
    looks into: under the pillar's lid or the corridor's roof, and not in the room a body walks."""
    x, y, z = point
    r = math.hypot(x - CENTER[0], z - CENTER[1])
    aside, back = abs(along_front(x, z)), behind(x, z)
    in_room = (r < RADIUS + 0.2 and y < ceiling(r) + 0.6) or (aside < CORRIDOR_HALF + 0.1 and back < REACH + 4.0 and y < VAULT + 0.1)
    if in_room:
        return False
    turn = math.atan2(x - CENTER[0], z - CENTER[1]) - math.radians(DOOR)
    in_drum = r * math.cos((turn + math.pi / 8) % (math.pi / 4) - math.pi / 8) < DRUM + 0.05 and y < LID + 2.5
    in_neck = aside < CORRIDOR_OUT + 0.05 and FRONT - 0.05 < back < REACH_TO_MIDDLE - DRUM and y < NECK_TOP - 0.3
    return in_drum or in_neck


def zfights():
    """Seen faces of two blocks on one plane, facing the same way, over an area nothing covers: they flicker. Every
    block is read in its own turn (the rings and the front are turned), against the place's own blocks too; a pair
    is told only when one of the two is this plan's."""
    seen = [s for s in solids if s[5]]
    middles, turns, halves = np.array([s[1] for s in seen]), np.array([s[2] for s in seen]), np.array([s[3] for s in seen])

    def covered(point):
        local = np.abs(np.einsum("nij,ni->nj", turns, point - middles))
        return bool((local < halves - 1e-4).all(axis=1).any())

    planes = {}
    for index, (name, middle, turn, half, _, _, own) in enumerate(seen):
        if half.min() < 0.06:
            continue
        for axis in range(3):
            for sign in (1, -1):
                normal = turn[:, axis] * sign
                depth = float(normal @ middle + half[axis])
                key = tuple(np.round(normal * 300).astype(int))
                planes.setdefault((key, math.floor(depth / 0.008)), []).append((index, axis, sign, depth))
    found = []
    told = set()
    for (key, slot), faces in planes.items():
        for step in (0, 1):
            others = faces if step == 0 else planes.get((key, slot + 1), [])
            for ia, axis_a, sign_a, depth_a in faces:
                for ib, axis_b, sign_b, depth_b in others:
                    if ia == ib or (step == 0 and ia > ib) or abs(depth_a - depth_b) > 0.004 or not (seen[ia][6] or seen[ib][6]):
                        continue
                    (name_a, mid_a, turn_a, half_a), (name_b, mid_b, turn_b, half_b) = seen[ia][:4], seen[ib][:4]
                    u, v = [k for k in range(3) if k != axis_a]
                    p, q = [k for k in range(3) if k != axis_b]
                    face_b = mid_b + turn_b[:, axis_b] * sign_b * half_b[axis_b]
                    corners = []
                    for sp, sq in ((1, 1), (1, -1), (-1, -1), (-1, 1)):
                        corner = face_b + turn_b[:, p] * sp * half_b[p] + turn_b[:, q] * sq * half_b[q] - mid_a
                        corners.append((float(corner @ turn_a[:, u]), float(corner @ turn_a[:, v])))
                    both = clipped(corners, (-half_a[u], -half_a[v]), (half_a[u], half_a[v]))
                    if len(both) < 3:
                        continue
                    area = abs(sum(both[k - 1][0] * both[k][1] - both[k][0] * both[k - 1][1] for k in range(len(both)))) / 2
                    if area < 0.05:
                        continue
                    cu, cv = sum(c[0] for c in both) / len(both), sum(c[1] for c in both) / len(both)
                    normal = turn_a[:, axis_a] * sign_a
                    bare = 0
                    for a, b in [(cu, cv)] + [(cu + (c[0] - cu) * 0.8, cv + (c[1] - cv) * 0.8) for c in both]:
                        point = mid_a + normal * (half_a[axis_a] + 0.03) + turn_a[:, u] * a + turn_a[:, v] * b
                        bare += not covered(point)
                    # The undersides of what stands through the plaza's floor are under the map.
                    under = normal[1] < -0.99 and mid_a[1] - half_a[axis_a] < GROUND
                    at = mid_a + normal * half_a[axis_a] + turn_a[:, u] * cu + turn_a[:, v] * cv
                    closed = sealed(tuple(at + normal * 0.03 - (np.array(PLACE) if PLACE else 0)))
                    if bare and not under and not closed and (ia, ib) not in told:
                        told.add((ia, ib))
                        found.append(f"{name_a} / {name_b} at ({at[0]:.1f}, {at[1]:.1f}, {at[2]:.1f}), {area:.1f} studs, facing "
                                     f"({normal[0]:.2f}, {normal[1]:.2f}, {normal[2]:.2f})")
    return found


ENUMS = {"Material": "Material", "Face": "NormalId", "ModelStreamingMode": "ModelStreamingMode", "ResampleMode": "ResamplerMode"}
# `ms` is the preview's (a mesh's own size); a MeshPart is made from its MeshId, never given one.
SKIP = ("n", "c", "p", "ms", "MeshId")
CONTENTS = ("ColorMapContent", "EmissiveMaskContent")

PUSH = """
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local ITEMS = HttpService:JSONDecode(%s)
local REPORT = HttpService:JSONDecode(%s)

local lobby = workspace:FindFirstChild("Lobby")
if not lobby then return { error = "no Workspace.Lobby: wrong place?" } end

local function decode(kind, value, enum)
	if kind == "CFrame" then return CFrame.new(table.unpack(value)) end
	if kind == "Vector3" then return Vector3.new(table.unpack(value)) end
	if kind == "Color3" then return Color3.new(table.unpack(value)) end
	if kind == "EnumItem" then return (Enum :: any)[enum][value] end
	if kind == "Content" then return Content.fromUri(value) end
	return value
end
local AssetService = game:GetService("AssetService")

-- The parts the plan cuts, by their middles, found before anything changes: in the map, or already kept in
-- ServerStorage.Retired by an earlier push (whose pieces go with the old market).
local retired = ServerStorage:FindFirstChild("Retired") or Instance.new("Folder")
retired.Name = "Retired"
retired.Parent = ServerStorage
local cut = {}
for _, middle in REPORT.retire do
	local at = Vector3.new(table.unpack(middle))
	local found = nil
	for _, part in lobby.Map.Floor:GetChildren() do
		if part:IsA("Part") and (part.Position - at).Magnitude < 0.1 then found = part end
	end
	local kept = false
	for _, part in retired:GetChildren() do
		if part:IsA("Part") and string.sub(part.Name, 1, 11) == "BlackMarket" and (part.Position - at).Magnitude < 0.1 then kept = true end
	end
	if not found and not kept then return { error = "a part to cut was not found, at " .. tostring(at) } end
	if found then table.insert(cut, found) end
end
-- What an earlier push cut and this plan leaves whole (the floor slabs the stairs went through) goes back.
local back = {}
for _, part in retired:GetChildren() do
	if not part:IsA("Part") or string.sub(part.Name, 1, 11) ~= "BlackMarket" or string.sub(part.Name, 1, 18) == "BlackMarketCleared" then continue end
	local isCut = false
	for _, middle in REPORT.retire do
		if (part.Position - Vector3.new(table.unpack(middle))).Magnitude < 0.1 then isCut = true end
	end
	if not isCut then table.insert(back, part) end
end

local recording = ChangeHistoryService:TryBeginRecording("black_market_push")
local stale = lobby:FindFirstChild("BlackMarket_new")
if stale then stale:Destroy() end

local made, roots, failed, meshes = {}, {}, {}, {}
for index, item in ITEMS do
	local ok, err = pcall(function()
		-- A mesh's id cannot be written: the part is made from it (nothing collides with silk or a crystal: a box).
		local instance
		if item.mesh then
			if not meshes[item.mesh] then
				meshes[item.mesh] = AssetService:CreateMeshPartAsync(Content.fromUri(item.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
			end
			instance = meshes[item.mesh]:Clone()
		else
			instance = Instance.new(item.c)
		end
		instance.Name = item.name
		for _, prop in item.props do
			local set, why = pcall(function()
				(instance :: any)[prop[1]] = decode(prop[2], prop[3], prop[4])
			end)
			if not set then table.insert(failed, item.name .. "." .. prop[1] .. ": " .. tostring(why)) end
		end
		if item.parent == 0 then
			table.insert(roots, instance)
		else
			instance.Parent = made[item.parent]
		end
		made[index] = instance
	end)
	if not ok then table.insert(failed, item.name .. ": " .. tostring(err)) end
	if index %% 400 == 0 then task.wait() end
end
for _, root in roots do
	root.Parent = lobby
	task.wait()
end

local removed = 0
if #failed == 0 then
	local old = lobby:FindFirstChild("BlackMarket")
	if old then
		old:Destroy()
		removed += 1
	end
	-- Kept out of the world, as they were, so a cut can be undone by hand.
	for _, part in cut do
		part.Name = "BlackMarket" .. part.Name
		part.Parent = retired
		removed += 1
	end
	for _, part in back do
		part.Name = string.sub(part.Name, 12)
		part.Parent = lobby.Map.Floor
		removed += 1
	end
	-- What stood on the block over the cave, kept out of the world.
	for _, clear in REPORT.clear do
		-- A path can be several holders of one name: every one is looked in.
		local holders = { lobby }
		for _, name in string.split(clear.path, ".") do
			local nextHolders = {}
			for _, holder in holders do
				for _, child in holder:GetChildren() do
					if child.Name == name then table.insert(nextHolders, child) end
				end
			end
			holders = nextHolders
		end
		local near = Vector3.new(table.unpack(clear.near))
		for _, holder in holders do
			for _, child in holder:GetChildren() do
				local at = if child:IsA("Model") then child:GetBoundingBox().Position elseif child:IsA("BasePart") then child.Position else nil
				if at and (at - near).Magnitude < 2.5 then
					child.Name = "BlackMarketCleared" .. child.Name
					child.Parent = retired
					removed += 1
				end
			end
		end
	end
	-- What stood in the mouth's way, moved once: found by where it stood before.
	for _, move in REPORT.moves do
		local holder = lobby
		for _, name in string.split(move.path, ".") do
			holder = holder and holder:FindFirstChild(name)
		end
		local near, by = Vector3.new(table.unpack(move.near)), Vector3.new(table.unpack(move.by))
		for _, child in if holder then holder:GetChildren() else {} do
			local at = if child:IsA("Model") then child:GetBoundingBox().Position elseif child:IsA("BasePart") then child.Position else nil
			if at and math.abs(at.X - near.X) < 1.5 and math.abs(at.Y - near.Y) < 1.5 and math.abs(at.Z - near.Z) < 1.5 then
				if child:IsA("Model") then child:PivotTo(child:GetPivot() + by) else (child :: BasePart).CFrame += by end
			end
		end
	end
	lobby.BlackMarket_new.Name = "BlackMarket"
end
if recording then ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit) end
return { made = #ITEMS - #failed, failed = #failed, removed = removed, first = { failed[1], failed[2], failed[3] } }
"""


def typed(key, value):
    if key == "cf":
        return ["CFrame", "CFrame", value]
    if key == "s":
        return ["Size", "Vector3", value]
    if key in ("Color", "Color3"):
        return [key, "Color3", value]
    if key in ENUMS:
        return [key, "EnumItem", value, ENUMS[key]]
    if key in CONTENTS:
        return [key, "Content", value]
    return [key, "primitive", value]


def push(out, place):
    from studio_mcp import Studio, lua_string

    listed = json.load(open(f"{out}/market.json"))
    report = json.load(open(f"{out}/report.json"))
    studio = Studio(PLACES[place]["id"])
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running: stop it first")
    owed = sorted({str(v) for e in listed for v in e.values() if isinstance(v, str) and v.split(":", 1)[0] in ("web", "shard")})
    if owed:
        raise SystemExit(f"not uploaded yet (tools/lobby/web_upload.py --go, then plan again): {owed}")
    items = []
    for entry in listed:
        keys = sorted((k for k in entry if k not in SKIP), key=lambda k: (k != "s", k != "cf", k))
        items.append({
            "c": entry["c"], "name": entry["n"] + ("_new" if entry["p"] == 0 else ""), "parent": entry["p"], "mesh": entry.get("MeshId"),
            "props": [typed(key, entry[key]) for key in keys],
        })
    result = studio.luau(PUSH % (lua_string(json.dumps(items)), lua_string(json.dumps(report))))
    studio.close()
    if result.get("error"):
        raise SystemExit(result["error"])
    for line in result.get("first") or []:
        print("failed:", line)
    if result["failed"]:
        raise SystemExit(f"{result['failed']} failures: nothing removed, Workspace.Lobby.BlackMarket_new holds what was made")
    print(f"pushed {result['made']} instances, removed {result['removed']} old pieces; save the place")


def main():
    command, arguments = sys.argv[1], sys.argv[2:]
    if command == "plan":
        plan(arguments[0], arguments[1], "afk" if "--afk" in arguments else "lobby")
    elif command == "push":
        push(arguments[0], arguments[1] if len(arguments) > 1 else "lobby")
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
