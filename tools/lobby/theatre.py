# The shop's theatre (Workspace.Lobby.Map.Buildings.SHOP.Theatre), generated: the whole SHOP room sealed behind a glass
# front in the portico's opening into a show case where the shop's featured things play their scenes in the world
# (TheatreController). Built in the plaza's kit: its stud texture, its greys, neon lines; the Accent* parts are
# recoloured by the client to the show on (the offer's colour).
#
#   python3 tools/lobby/theatre.py out.json         writes the parts and prints the checks; z-fights must be 0
#   python3 tools/lobby/theatre_push.py out.json    puts them in the Lobby place (Edit, no playtest), then save
#
# The JSON is range.py's flat list ({n, c, p (index of the parent, 0 = the SHOP model), cf, s, ...}).
# TheatreController finds the pieces by these names: Theatre.Case (Stage, Accent*, Glass*, Hatch<n>.Plate / .Rim*,
# Marquee.Face, Hologram, Backdrop, Sill).
import json
import math
import sys

STUD = "rbxassetid://7447638591"

WALL = "#4b4c56"
WALL_LIGHT = "#767a93"  # the room's own walls
WALL_DARK = "#3e4048"
PILLAR = "#5b5d69"
INK = "#16161b"
CREAM = "#b0ae92"
GLASS = "#cfeeff"
# The show's colour until the client paints it (the plaza's blue).
ACCENT = "#5978ce"

# The room (measured off the place with raycasts, 2026-12-08): its floor's top, the ceiling's light plane, the side
# walls' pilaster faces; its middle on the plaza's axis. The portico's inner frame is at z 35.2.
FLOOR = 0.981
CEIL = 16.97
LEFT, RIGHT = -91.35, -45.21
MID = (LEFT + RIGHT) / 2
# The room's front: a lintel across it (its underside) and a pilaster either side, both from z 35.2 to 37.4.
LINTEL_LOW = 16.09
LINTEL_BACK = 37.38
PILASTER_IN = (-91.07, -45.5)
# The case runs back past the room's old back wall (taken out) to the building's shell (its inner face, measured with
# a ray past the old wall: the shell is solid behind it), faced with a back wall of its own: the deeper the stage, the
# further from the glass its fights stand.
BACK_SHELL = 59.47
BACK_THICK = 0.4
BACK = BACK_SHELL - BACK_THICK

# The case's front: a studded sill and header in front of the glass, posts either side of the big middle pane. In the
# portico's opening, under the room's lintel (round three: the stage as deep as the room, 5.5 studs more than in front
# of the keepers, so the fight stands off the back wall); the header runs up into the lintel.
GLASS_Z = 35.25  # the sill's and header's front face, a hair behind the portico's inner frame
FRAME_D = 1.4  # their depth
SILL_TOP = FLOOR + 1.2
HEADER_LOW = 13.7
STRIP = 0.12  # the accent strip on the sill and under the header
POST_X = 11.6  # off the middle
POST_W = 1.0
PANE_Z = (GLASS_Z + 0.55, GLASS_Z + 0.75)
# The stage's middle (its scenes' origin): halfway from the sill's back to the back wall.
STAGE_Z = (GLASS_Z + FRAME_D + BACK) / 2
# Where the show's bodies drop in from: hatches in the case's ceiling, in the stage's frame (+Z toward the glass, +X the
# audience's right: world -X), the scenes' HATCHES.
HATCHES = ((15.0, -3.0), (-15.0, -3.0), (0.0, -5.5))
HATCH_HALF = 2.2
# The case's own ceiling, under the room's, and the two accent lines along it either side of the middle.
CEILING = 16.8
CEIL_LINES_X = 7.5

entries = []
checks = {}  # assembly -> [(name, lo, hi)] in world axes, for the z-fight check


def rgb(code):
    return [round(int(code[i : i + 2], 16) / 255, 4) for i in (1, 3, 5)]


def add(entry, parent):
    entry["p"] = parent
    entries.append(entry)
    return len(entries)


def group(name, parent, kind="Model"):
    return add({"n": name, "c": kind}, parent)


IDENTITY = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


# A box from `lo` to `hi` in a frame (an origin and a rotation's rows) that lands it in the world.
def box(name, parent, assembly, lo, hi, color, stud="", tile=2, solid=True, material="SmoothPlastic", seen=True,
        origin=(0, 0, 0), rotation=IDENTITY, check=True, **extra):
    size = [round(hi[i] - lo[i], 4) for i in range(3)]
    assert min(size) > 0, name
    local = [(lo[i] + hi[i]) / 2 for i in range(3)]
    centre = [origin[i] + sum(rotation[i][j] * local[j] for j in range(3)) for i in range(3)]
    flat = [round(rotation[i][j], 6) for i in range(3) for j in range(3)]
    entry = {
        "n": name, "c": "Part", "cf": [round(v, 4) for v in centre] + flat, "s": size, "Color": rgb(color),
        "Material": material, "Anchored": True, "CanCollide": solid, "CanQuery": solid, "CanTouch": False,
        "CastShadow": solid and seen, "Transparency": 0 if seen else 1, **extra,
    }
    owner = add(entry, parent)
    if seen and check:
        checks.setdefault(assembly, []).append((name, tuple(lo), tuple(hi)))
    for face in stud.split():
        add({"n": "Stud", "c": "Texture", "Texture": STUD, "Face": face, "StudsPerTileU": tile, "StudsPerTileV": tile}, owner)
    return owner


def neon(name, parent, assembly, lo, hi, color, **extra):
    return box(name, parent, assembly, lo, hi, color, solid=False, material="Neon", **extra)


def case(parent):
    holder = group("Case", parent)
    key = "Case"
    z0, z1 = GLASS_Z, GLASS_Z + FRAME_D
    # The sill the glass stands on and the header over it, each the room's whole width, wall to wall.
    box("Sill", holder, key, (LEFT, FLOOR, z0), (RIGHT, SILL_TOP, z1), WALL_DARK, "Front Back Top")
    # Up into the lintel, its top buried in it.
    box("Header", holder, key, (LEFT, HEADER_LOW, z0), (RIGHT, LINTEL_LOW + 0.1, z1), WALL, "Front Back Bottom")
    neon("AccentSill", holder, key, (LEFT, SILL_TOP, z0), (RIGHT, SILL_TOP + STRIP, z0 + 0.3), ACCENT)
    neon("AccentHeader", holder, key, (LEFT, HEADER_LOW - STRIP, z0), (RIGHT, HEADER_LOW, z0 + 0.3), ACCENT)
    # The posts, from the sill's strip to the header's, a cream line up each one's face ending on both.
    low, high = SILL_TOP + STRIP, HEADER_LOW - STRIP
    for name, side in (("PostLeft", -1), ("PostRight", 1)):
        x = MID + side * POST_X
        box(name, holder, key, (x - POST_W / 2, low, z0), (x + POST_W / 2, high, z1), PILLAR, "Front Back Left Right", tile=1)
        neon(name + "Line", holder, key, (x - 0.12, low, z0 - 0.06), (x + 0.12, high, z0), CREAM)
    # The panes: see-through plates in the frame's depth, never Glass material (it hides the particles behind it).
    spans = (
        ("GlassLeft", LEFT, MID - POST_X - POST_W / 2),
        ("GlassMiddle", MID - POST_X + POST_W / 2, MID + POST_X - POST_W / 2),
        ("GlassRight", MID + POST_X + POST_W / 2, RIGHT),
    )
    for name, x0, x1 in spans:
        # Standing on the sill and up to the header, behind their strips (no slit under or over a pane).
        box(name, holder, key, (x0, SILL_TOP, PANE_Z[0]), (x1, HEADER_LOW, PANE_Z[1]), GLASS, Transparency=0.9, Reflectance=0.08,
            CastShadow=False, check=False)
        # Two glints across each pane, a hair in front of it, leaning: what tells a plate of glass from the air.
        width = x1 - x0
        for index, (share, lean, long) in enumerate(((0.28, 32, 0.5), (0.36, 32, 0.22))):
            cx = x0 + width * share + index * 0.9
            cy = (low + high) / 2 + 1.2
            c, s = math.cos(math.radians(lean)), math.sin(math.radians(lean))
            roll = [[c, -s, 0], [s, c, 0], [0, 0, 1]]
            length = (high - low) * long
            box(f"{name}Glint{index + 1}", holder, key, (-0.11 - 0.06 * (1 - index), -length / 2, -0.02),
                (0.11 + 0.06 * (1 - index), length / 2, 0), "#ffffff", solid=False, origin=(cx, cy, PANE_Z[0]),
                rotation=roll, Transparency=0.82, CastShadow=False, check=False)
    # The case's back wall, a facing on the shell's own (which the room's old back wall stood in front of).
    box("BackWall", holder, "BackWall", (LEFT, FLOOR, BACK), (RIGHT, CEIL, BACK_SHELL), WALL_LIGHT, "Front")
    # The backdrop: a dark niche framed in the accent (a SurfaceGui the client paints the show on), cream lines either
    # side from the floor to the ceiling.
    nx, n0, n1 = 12.0, FLOOR + 1.6, CEILING - 3.2
    face = BACK - 0.06
    box("Backdrop", holder, key, (MID - nx, n0, face), (MID + nx, n1, BACK), INK, solid=False)
    fr = 0.3
    neon("AccentFrameTop", holder, key, (MID - nx - fr, n1, face - 0.06), (MID + nx + fr, n1 + fr, BACK), ACCENT)
    neon("AccentFrameBottom", holder, key, (MID - nx - fr, n0 - fr, face - 0.06), (MID + nx + fr, n0, BACK), ACCENT)
    neon("AccentFrameLeft", holder, key, (MID - nx - fr, n0, face - 0.06), (MID - nx, n1, BACK), ACCENT)
    neon("AccentFrameRight", holder, key, (MID + nx, n0, face - 0.06), (MID + nx + fr, n1, BACK), ACCENT)
    for name, side in (("BackLineLeft", -1), ("BackLineRight", 1)):
        x = MID + side * 17.5
        # From the floor line's top to the ceiling: a line ends on another line or a part's edge.
        neon(name, holder, key, (x - 0.12, FLOOR + 0.05, face), (x + 0.12, CEILING, BACK), CREAM)
    # The case's ceiling, under the room's (its lamps behind the glass are taken out), two accent lines along it.
    # From inside the lintel's back (which hangs under it) to the back wall.
    ceiling_from = LINTEL_BACK - 0.08
    box("Ceiling", holder, key, (LEFT, CEILING, ceiling_from), (RIGHT, CEIL - 0.02, BACK), WALL_DARK, "Bottom")
    for name, side in (("AccentCeilingLeft", -1), ("AccentCeilingRight", 1)):
        x = MID + side * CEIL_LINES_X
        neon(name, holder, key, (x - 0.15, CEILING - 0.05, LINTEL_BACK + 0.2), (x + 0.15, CEILING, BACK - 0.2), ACCENT)
    # The stage's edge, a neon line on the floor along the inside of the sill, the back wall and the side walls.
    lift = 0.05
    neon("AccentFloorFront", holder, key, (LEFT + 0.3, FLOOR, z1), (RIGHT - 0.3, FLOOR + lift, z1 + 0.3), ACCENT)
    neon("AccentFloorBack", holder, key, (LEFT + 0.3, FLOOR, BACK - 0.3), (RIGHT - 0.3, FLOOR + lift, BACK), ACCENT)
    neon("AccentFloorLeft", holder, key, (LEFT, FLOOR, z1), (LEFT + 0.3, FLOOR + lift, BACK), ACCENT)
    neon("AccentFloorRight", holder, key, (RIGHT - 0.3, FLOOR, z1), (RIGHT, FLOOR + lift, BACK), ACCENT)
    # The marquee, where the show's name is drawn (a SurfaceGui the client makes): the header's whole front, from the
    # pilaster to the pilaster and from the accent strip to the lintel (round three: a band inside it was "underwhelming").
    marquee = group("Marquee", holder)
    box("Face", marquee, key, (PILASTER_IN[0] + 0.01, HEADER_LOW, z0 - 0.06), (PILASTER_IN[1] - 0.01, LINTEL_LOW, z0),
        INK, solid=False)
    # The hatches the bodies drop through, dark plates in the ceiling with a rim of the accent.
    for index, (lx, lz) in enumerate(HATCHES):
        hatch = group(f"Hatch{index + 1}", holder)
        x, z = MID - lx, STAGE_Z - lz
        h = HATCH_HALF
        top = CEILING
        box("Plate", hatch, key, (x - h, top - 0.06, z - h), (x + h, top, z + h), INK, solid=False)
        r = 0.25
        neon("RimFront", hatch, key, (x - h - r, top - 0.08, z - h - r), (x + h + r, top, z - h), ACCENT)
        neon("RimBack", hatch, key, (x - h - r, top - 0.08, z + h), (x + h + r, top, z + h + r), ACCENT)
        neon("RimLeft", hatch, key, (x - h - r, top - 0.08, z - h), (x - h, top, z + h), ACCENT)
        neon("RimRight", hatch, key, (x + h, top - 0.08, z - h), (x + h + r, top, z + h), ACCENT)
    # Never seen: the stage's floor frame (its middle on the floor) the scenes are laid out in, and the hologram's face
    # on the middle pane (the client's SurfaceGui: the show's switch, BUY and sound; queried, so it takes the clicks).
    box("Stage", holder, key, (MID - 0.5, FLOOR, STAGE_Z - 0.5), (MID + 0.5, FLOOR + 0.1, STAGE_Z + 0.5), INK, solid=False,
        seen=False)
    hx = POST_X - POST_W / 2
    box("Hologram", holder, key, (MID - hx, SILL_TOP, PANE_Z[0] - 0.08), (MID + hx, HEADER_LOW, PANE_Z[0] - 0.04), INK,
        solid=False, seen=False, CanQuery=True)


def build():
    theatre = group("Theatre", 0)
    # Streamed whole: the client finds the case and the keepers by name as the lobby loads.
    entries[theatre - 1]["ModelStreamingMode"] = "Persistent"
    case(theatre)


# leaderboards.py's check, on one assembly's boxes (world axes; a turned keeper is checked in its own frame).
def zfight(boxes, tolerance=0.012):
    def buried(point, skip):
        for index, (_, lo, hi) in enumerate(boxes):
            if index in skip:
                continue
            if all(lo[a] - 1e-6 <= point[a] <= hi[a] + 1e-6 for a in range(3)):
                return True
        return False

    found = []
    for i in range(len(boxes)):
        name1, lo1, hi1 = boxes[i]
        for j in range(i + 1, len(boxes)):
            name2, lo2, hi2 = boxes[j]
            if any(lo1[a] > hi2[a] + tolerance or lo2[a] > hi1[a] + tolerance for a in range(3)):
                continue
            for axis in range(3):
                others = [a for a in range(3) if a != axis]
                patch = [(max(lo1[a], lo2[a]), min(hi1[a], hi2[a])) for a in others]
                if not all(high - low > 0.02 for low, high in patch):
                    continue
                for side1, side2, outward in ((lo1, lo2, -1), (hi1, hi2, 1)):
                    if abs(side1[axis] - side2[axis]) > tolerance:
                        continue
                    shown = False
                    for u in (0.1, 0.5, 0.9):
                        for v in (0.1, 0.5, 0.9):
                            point = [0.0, 0.0, 0.0]
                            point[axis] = (max(side1[axis], side2[axis]) + 0.02) if outward > 0 else (min(side1[axis], side2[axis]) - 0.02)
                            point[others[0]] = patch[0][0] + (patch[0][1] - patch[0][0]) * u
                            point[others[1]] = patch[1][0] + (patch[1][1] - patch[1][0]) * v
                            shown = shown or not buried(point, (i, j))
                    if shown:
                        found.append(f"{name1} / {name2}: axis {'xyz'[axis]} at {side1[axis]:.3f}")
    return found


# The room's own faces the case meets (the floor's top, the ceiling's plane, the walls) against the case's parts:
# a part's face on one of those planes over a patch of it z-fights with the room.
def against_room():
    problems = []
    for assembly, boxes in checks.items():
        if assembly != "Case":
            continue
        for name, lo, hi in boxes:
            if abs(lo[1] - FLOOR) < 0.012 and not name.startswith(("Accent", "Sill")):
                problems.append(f"{name}: bottom on the floor's top")
    return problems


def main():
    build()
    fights = [line for boxes in checks.values() for line in zfight(boxes)]
    for line in fights[:40]:
        print("z-fight:", line)
    room = against_room()
    for line in room:
        print("room:", line)
    kinds = {}
    for entry in entries:
        kinds[entry["c"]] = kinds.get(entry["c"], 0) + 1
    print(f"z-fights: {len(fights)}, against the room: {len(room)}")
    print("instances:", len(entries), kinds)
    if len(sys.argv) > 1:
        with open(sys.argv[1], "w") as out:
            json.dump(entries, out)


main()
