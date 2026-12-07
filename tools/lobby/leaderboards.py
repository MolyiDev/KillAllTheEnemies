# The lobby's leaderboards (Workspace.Lobby.Map.Buildings.LEADERBOARDS.Boards), generated: in the LEADERBOARDS room,
# a board for MOST KILLS and one for HIGHEST WAVE on the back wall, each turned toward the room's middle under a
# studded title band, and beside each, where the benches stood, a plinth the board's #1 stands on as a
# statue; in the room's middle, on the green circle, a grander plinth for whoever is #1 on both (purple, empty while
# nobody is). Built in the plaza's kit (its stud texture, its greys); each board's neon is its own colour, red for kills
# and cyan for waves, which LeaderboardController draws its screen, sign and plinth in.
#
#   python3 tools/lobby/leaderboards.py out.json     writes the parts and prints the checks; z-fights must be 0
#   python3 tools/lobby/leaderboards_push.py out.json   puts them in the Lobby place (Edit, no playtest), then save
#
# The JSON is range.py's flat list ({n, c, p (index of the parent, 0 = the LEADERBOARDS model), cf, s, ...}).
# LeaderboardController finds the pieces by these names: Boards.<Kills|Wave>.Board.Screen, .Sign.Face,
# .Sign.Neon*, and Boards.<Kills|Wave|Both>.Pedestal.Plate, .Pedestal.Stand, .Pedestal.Glow and .Pedestal.Ring*.
import json
import math
import sys

STUD = "rbxassetid://7447638591"

WALL = "#4b4c56"
WALL_DARK = "#3e4048"
PILLAR = "#5b5d69"
TRIM = "#63667a"
INK = "#16161b"
ACCENT = {"Kills": "#ff3b55", "Wave": "#38d8ff", "Both": "#a35cff"}

# The room (measured off the place, 2026-12-06): its floor's top, the wall pillars' fronts and the ceiling trim's
# underside; the plaza's axis through its middle.
FLOOR = 0.98
MIDDLE_X = -68.0
PILLAR_FRONT_Z = -83.97
CEILING = 17.1

# A board: its middle (the back of its frame), turned TURN degrees toward the room's middle; its frame W x H, its
# bottom LIFT over the floor.
BOARD_Z = -80.8
BOARD_X = 9.52  # off the axis
TURN = 15.0
FRAME_W, FRAME_H, FRAME_D = 16.6, 12.0, 0.6
LIFT = 1.0
SCREEN_IN = 0.5  # the frame round the screen
PROUD = 0.06  # the screen and its neon stand this far off the frame's face
EDGE = 0.15
# The title band: SIGN_W x SIGN_H over the frame, SIGN_GAP up; its neon line under LINE_LOW thick, over LINE_HIGH.
SIGN_W, SIGN_H = 16.6, 2.4
SIGN_GAP = 0.3
LINE_LOW, LINE_HIGH = 0.2, 0.08
# A plinth where the bench stood, facing a point in the room by the door.
PEDESTAL_X = 18.3  # off the axis
PEDESTAL_Z = -72.0
FACING = (MIDDLE_X, -62.0)
STAND = 2.3  # the plinth's top over the floor
# #1 ON BOTH's plinth: on the middle of the room's green circle (measured off the place, 2026-12-06), facing the door,
# wider and a little taller than a board's, with neon up its corners.
GRAND_Z = -73.16
GRAND_HALF = 2.6  # its body's half width
GRAND_STAND = 2.6

entries = []
checks = {}  # assembly -> [(name, lo, hi)] in the assembly's own frame, for the z-fight check


def rgb(code):
    return [round(int(code[i : i + 2], 16) / 255, 4) for i in (1, 3, 5)]


def add(entry, parent):
    entry["p"] = parent
    entries.append(entry)
    return len(entries)


def group(name, parent, kind="Model"):
    return add({"n": name, "c": kind}, parent)


# A frame: an origin and a 3x3 rotation (rows), so a box laid out in it lands in the world.
class Frame:
    def __init__(self, origin, rotation):
        self.origin = origin
        self.rotation = rotation

    def point(self, local):
        r = self.rotation
        return [self.origin[i] + sum(r[i][j] * local[j] for j in range(3)) for i in range(3)]

    def then(self, offset, rotation):
        r = self.rotation
        combined = [[sum(r[i][k] * rotation[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
        return Frame(self.point(offset), combined)


def yaw(degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def box(name, parent, frame, assembly, lo, hi, color, stud="", tile=2, solid=True, material="SmoothPlastic", seen=True, **extra):
    size = [round(hi[i] - lo[i], 4) for i in range(3)]
    assert min(size) > 0, name
    centre = frame.point([(lo[i] + hi[i]) / 2 for i in range(3)])
    rotation = [round(frame.rotation[i][j], 6) for i in range(3) for j in range(3)]
    entry = {
        "n": name, "c": "Part", "cf": [round(v, 4) for v in centre] + rotation, "s": size, "Color": rgb(color),
        "Material": material, "Anchored": True, "CanCollide": solid, "CanQuery": solid, "CanTouch": False,
        "CastShadow": solid and seen, "Transparency": 0 if seen else 1, **extra,
    }
    owner = add(entry, parent)
    if seen:
        checks.setdefault(assembly, []).append((name, tuple(lo), tuple(hi)))
    for face in stud.split():
        add({"n": "Stud", "c": "Texture", "Texture": STUD, "Face": face, "StudsPerTileU": tile, "StudsPerTileV": tile}, owner)
    return owner


def neon(name, parent, frame, assembly, lo, hi, color):
    return box(name, parent, frame, assembly, lo, hi, color, solid=False, material="Neon")


# One board and its sign. Its frame: x along the board, y up from its bottom, -z out of its face into the room.
def board(stat, side, parent):
    accent = ACCENT[stat]
    turn = 180 - side * TURN
    frame = Frame([MIDDLE_X + side * BOARD_X, FLOOR + LIFT, BOARD_Z], yaw(turn))
    holder = group("Board", parent)
    key = stat + "Board"
    hw, hh = FRAME_W / 2, FRAME_H
    box("Frame", holder, frame, key, (-hw, 0, -FRAME_D), (hw, hh, 0), WALL, "Front Back Left Right Top Bottom")
    sw, sb, st = hw - SCREEN_IN, SCREEN_IN, hh - SCREEN_IN
    face = -FRAME_D - PROUD
    box("Screen", holder, frame, key, (-sw, sb, face), (sw, st, -FRAME_D), INK)
    neon("EdgeTop", holder, frame, key, (-sw - EDGE, st, face), (sw + EDGE, st + EDGE, -FRAME_D), accent)
    neon("EdgeBottom", holder, frame, key, (-sw - EDGE, sb - EDGE, face), (sw + EDGE, sb, -FRAME_D), accent)
    neon("EdgeLeft", holder, frame, key, (-sw - EDGE, sb, face), (-sw, st, -FRAME_D), accent)
    neon("EdgeRight", holder, frame, key, (sw, sb, face), (sw + EDGE, st, -FRAME_D), accent)

    # The title band over the board, flush with its frame, as the plaza's buildings carry their names: a studded
    # band, a neon line under and a thin one over, the words (LeaderboardController's Sign) on the plate between.
    band = frame.then((0, hh + SIGN_GAP, 0), yaw(0))
    sign = group("Sign", parent)
    skey = stat + "Sign"
    w = SIGN_W / 2
    box("Box", sign, band, skey, (-w, 0, -FRAME_D), (w, SIGN_H, 0), WALL, "Front Back Top Bottom Left Right")
    face = -FRAME_D - PROUD
    inner = w - 0.4
    box("Face", sign, band, skey, (-inner, LINE_LOW + 0.12, face), (inner, SIGN_H - LINE_HIGH - 0.12, -FRAME_D), INK, solid=False)
    neon("NeonBottom", sign, band, skey, (-w, 0, face), (w, LINE_LOW, -FRAME_D), accent)
    neon("NeonTop", sign, band, skey, (-w, SIGN_H - LINE_HIGH, face), (w, SIGN_H, -FRAME_D), accent)


# One plinth. Its frame: on the floor at its middle, -z the way the statue faces.
def pedestal(stat, side, parent):
    accent = ACCENT[stat]
    x, z = MIDDLE_X + side * PEDESTAL_X, PEDESTAL_Z
    dx, dz = FACING[0] - x, FACING[1] - z
    turn = math.degrees(math.atan2(-dx, -dz))
    frame = Frame([x, FLOOR, z], yaw(turn))
    holder = group("Pedestal", parent)
    key = stat + "Pedestal"
    box("Base", holder, frame, key, (-2.7, 0, -2.7), (2.7, 0.5, 2.7), WALL_DARK, "Top Front Back Left Right")
    box("Body", holder, frame, key, (-2.2, 0.5, -2.2), (2.2, STAND - 0.3, 2.2), PILLAR, "Back Left Right")
    box("Cap", holder, frame, key, (-2.5, STAND - 0.3, -2.5), (2.5, STAND, 2.5), TRIM, "Front Back Left Right Bottom", tile=1)
    # The top: a glowing square under the statue and a ring of neon round it.
    box("Glow", holder, frame, key, (-2.0, STAND, -2.0), (2.0, STAND + 0.03, 2.0), accent, solid=False, material="Neon", Transparency=0.35)
    r0, r1 = 2.12, 2.3
    neon("RingFront", holder, frame, key, (-r1, STAND, -r1), (r1, STAND + 0.06, -r0), accent)
    neon("RingBack", holder, frame, key, (-r1, STAND, r0), (r1, STAND + 0.06, r1), accent)
    neon("RingLeft", holder, frame, key, (-r1, STAND, -r0), (-r0, STAND + 0.06, r0), accent)
    neon("RingRight", holder, frame, key, (r0, STAND, -r0), (r1, STAND + 0.06, r0), accent)
    # The plaque the #1's name is drawn on, on the plinth's front.
    box("Plate", holder, frame, key, (-1.95, 0.7, -2.2 - PROUD), (1.95, STAND - 0.45, -2.2), INK, solid=False)
    # Where the statue's feet go, facing the way it looks: never seen, never in the way.
    box("Stand", holder, frame, key, (-0.5, STAND, -0.5), (0.5, STAND + 0.1, 0.5), INK, solid=False, seen=False)


# The grand plinth. Its frame as a board's plinth's: on the floor at its middle, -z the way the statue faces.
def grand_pedestal(parent):
    accent = ACCENT["Both"]
    frame = Frame([MIDDLE_X, FLOOR, GRAND_Z], yaw(180))
    holder = group("Pedestal", parent)
    key = "BothPedestal"
    b, top = GRAND_HALF, GRAND_STAND
    box("Base", holder, frame, key, (-b - 0.6, 0, -b - 0.6), (b + 0.6, 0.5, b + 0.6), WALL_DARK, "Top Front Back Left Right")
    box("Body", holder, frame, key, (-b, 0.5, -b), (b, top - 0.3, b), PILLAR, "Back Left Right")
    box("Cap", holder, frame, key, (-b - 0.35, top - 0.3, -b - 0.35), (b + 0.35, top, b + 0.35), TRIM, "Front Back Left Right Bottom", tile=1)
    for name, sx, sz in (("CornerFL", -1, -1), ("CornerFR", 1, -1), ("CornerBL", -1, 1), ("CornerBR", 1, 1)):
        lo = (sx * b - 0.08, 0.5, sz * b - 0.08)
        neon(name, holder, frame, key, lo, (lo[0] + 0.16, top - 0.3, lo[2] + 0.16), accent)
    box("Glow", holder, frame, key, (-b + 0.15, top, -b + 0.15), (b - 0.15, top + 0.03, b - 0.15), accent, solid=False, material="Neon", Transparency=0.35)
    r0, r1 = b - 0.03, b + 0.15
    neon("RingFront", holder, frame, key, (-r1, top, -r1), (r1, top + 0.06, -r0), accent)
    neon("RingBack", holder, frame, key, (-r1, top, r0), (r1, top + 0.06, r1), accent)
    neon("RingLeft", holder, frame, key, (-r1, top, -r0), (-r0, top + 0.06, r0), accent)
    neon("RingRight", holder, frame, key, (r0, top, -r0), (r1, top + 0.06, r0), accent)
    box("Plate", holder, frame, key, (-b + 0.25, 0.75, -b - PROUD), (b - 0.25, top - 0.5, -b), INK, solid=False)
    box("Stand", holder, frame, key, (-0.5, top, -0.5), (0.5, top + 0.1, 0.5), INK, solid=False, seen=False)


def build():
    boards = group("Boards", 0)
    # Streamed whole: the client finds its screens, signs and plinths by name as the lobby loads.
    entries[boards - 1]["ModelStreamingMode"] = "Persistent"
    for stat, side in (("Kills", -1), ("Wave", 1)):
        holder = group(stat, boards)
        board(stat, side, holder)
        pedestal(stat, side, holder)
    grand_pedestal(group("Both", boards))


# range.py's check, on one assembly's boxes in its own frame.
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


# Every corner of the assembly's parts against the room: in front of the wall's pillars, under the ceiling, off the
# side walls and on or over the floor.
def clearance():
    problems = []
    for entry in entries:
        if entry.get("c") != "Part" or entry.get("Transparency") == 1:
            continue
        cf, size = entry["cf"], entry["s"]
        r = [cf[3:6], cf[6:9], cf[9:12]]
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    local = (sx * size[0] / 2, sy * size[1] / 2, sz * size[2] / 2)
                    p = [cf[i] + sum(r[i][j] * local[j] for j in range(3)) for i in range(3)]
                    if p[2] < PILLAR_FRONT_Z + 0.2 or p[1] > CEILING + 0.35 or p[1] < FLOOR - 1e-3 or not (-91.0 < p[0] < -45.0):
                        problems.append(f"{entry['n']} corner at ({p[0]:.2f}, {p[1]:.2f}, {p[2]:.2f})")
    return problems


def main():
    build()
    fights = [line for boxes in checks.values() for line in zfight(boxes)]
    for line in fights[:40]:
        print("z-fight:", line)
    problems = clearance()
    for line in problems[:20]:
        print("out of the room:", line)
    kinds = {}
    for entry in entries:
        kinds[entry["c"]] = kinds.get(entry["c"], 0) + 1
    print(f"z-fights: {len(fights)}, out of the room: {len(problems)}")
    print("instances:", len(entries), kinds)
    if len(sys.argv) > 1:
        with open(sys.argv[1], "w") as out:
            json.dump(entries, out)


main()
