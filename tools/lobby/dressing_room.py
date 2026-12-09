# The lobby's show rooms: where a screen's camera goes (Lobby/Client/Utils/showRoom), rooms only the client looking at
# them ever has, cloned far from the plaza while the screen is up, in the plaza's own look (its stud texture and greys,
# its blue, green and cream neon, its planters, lifted from the place), so what is shown is seen in the world it is
# used in.
#   dressing  the classes screen's (Lobby/Client/Utils/dressingRoom): the player's avatar on a round lit pedestal in
#             front of a dark niche framed in neon, so what it wears, its aura and how it moves are seen.
#   armoury   the weapons screen's (Lobby/Client/Utils/armoury): the gun floating over a square studded plinth in a
#             column of its rarity's light, in front of a wide frame of it, so its glow and its look are seen.
#
#   python3 tools/lobby/dressing_room.py research/afk/current.json <out.json> [dressing|armoury]   the checks: all 0
#   lune run tools/lobby/dressing_room.luau <out.json> Assets/models/Lobby/<DressingRoom|Armoury>/<Name>.rbxm \
#     Assets/effects/dressingroom/dressing_room_effects.rbxmx [Name]   the model Rojo maps, with its effects kit
#
# Room space: the stand's middle on the floor is the origin, the camera stands up +Z and what is shown faces it. The
# code finds pieces by name: Origin, Pedestal.Disc (the dressing room's turns with the avatar), the Accent* parts (lit
# in the shown thing's rarity, one after another as the room comes up), the Run* parts (the floor lines, lit from the
# front back), Rig.Light (the shaft's attachments Top and Bottom, its SpotLight), Rig.Feet (the stand's top, where the
# kit's motes and landing ride), and the armoury's Rig.Heart (the gun's middle, where its bursts ride) and Rig.Column
# (the Accent* Beams rising off the plinth's lens, coloured in the accent).
#
# The JSON is a flat list ({n, c, p (index of the parent, 0 = the room's Model), cf, s, properties...}), as
# tools/lobby/range.py's; a value {"seq": [[t, v], ...]} is a NumberSequence, {"cseq": [[t, [r, g, b]], ...]} a
# ColorSequence, {"ref": "Name"} an instance of that name under the same parent.
import json
import sys

STUD = "rbxassetid://7447638591"  # the plaza's stud

# The plaza's palette (Maps.md section 9).
WALL = "#4b4c56"
WALL_DARK = "#3e4048"
PILLAR = "#5b5d69"
TRIM = "#63667a"
FLOOR = "#767a93"
CEILING = "#2e3034"
BLUE = "#5978ce"
GREEN = "#6db665"
CREAM = "#b0ae92"
# Lit in the shown thing's rarity by the code; this until it is.
ACCENT = "#a35cff"

# Interior faces, the niche, the stand, per layout: SIDE the side walls' faces either side of the middle, BACK the back
# wall's face, FRONT how far the room runs on past the camera, NICHE half the niche's width, RING the accent's ring in
# the niche (half its width, its bottom and top, its bars' width).
LAYOUTS = {
    "dressing": {
        "SIDE": 40.0, "BACK": -18.0, "FRONT": 28.0, "TOP": 30.0,
        "NICHE": 9.0, "NICHE_BACK": -22.0, "NICHE_TOP": 20.0, "PILASTERS": (15.0, 28.0),
        "LIGHT_Y": 23.0, "LINE_Y": 14.6, "PLANTER_X": 11.9, "RING": (5.4, 2.2, 13.0, 0.5),
        # The floor lines: their x either side, where each run is cut, the cross line behind the stand.
        "LINES": (8.0, 8.6), "CUTS": (28.0, 20.0, 13.0, 6.0, -1.0, -9.6),
    },
    "armoury": {
        "SIDE": 30.0, "BACK": -11.0, "FRONT": 26.0, "TOP": 24.0,
        "NICHE": 8.6, "NICHE_BACK": -14.0, "NICHE_TOP": 12.0, "PILASTERS": (13.6, 21.0),
        "LIGHT_Y": 19.0, "LINE_Y": 13.4, "PLANTER_X": 10.2, "RING": (5.2, 1.4, 7.8, 0.4),
        "LINES": (6.4, 7.0), "CUTS": (26.0, 18.0, 12.0, 6.0, 0.0, -5.6),
    },
}
L = LAYOUTS["dressing"]

# The dressing room's pedestal: two tiers and the disc the avatar stands on (its top is where the feet go).
BASE_R, BASE_TOP = 5.0, 0.6
TIER_R, TIER_TOP = 4.0, 1.1
DISC_R, DISC_TOP = 3.6, 1.18
# The armoury's plinth: square tiers (half widths and tops), the cap, the lens the column rises off, and where the gun
# floats (its middle, the Heart).
PLINTH_BASE, PLINTH_BASE_TOP = 3.3, 0.7
PLINTH_TIER, PLINTH_TIER_TOP = 2.6, 1.9
PLINTH_CAP, PLINTH_CAP_TOP = 2.2, 2.05
LENS, LENS_TOP = 1.3, 2.09
HEART = 4.7
COLUMN = 6.5
# The column and the shaft stand this far behind the gun's middle: a camera-facing sheet of light through a gun is drawn
# over every piece of it behind the sheet (the Hand Crossbow's back half washed out), and at rest (its sway) no gun
# reaches further back than this.
BEHIND = 2.4

entries = []
boxes = []  # (name, lo, hi, drawn) for the checks


def rgb(code):
    return [round(int(code[i : i + 2], 16) / 255, 4) for i in (1, 3, 5)]


def add(entry, parent):
    entry["p"] = parent
    entries.append(entry)
    return len(entries)


def group(name, parent=0, kind="Model"):
    return add({"n": name, "c": kind}, parent)


def box(name, parent, lo, hi, color, stud="", tile=2, solid=False, material="SmoothPlastic", transparency=0):
    size = [round(hi[i] - lo[i], 4) for i in range(3)]
    assert min(size) > 0, name
    centre = [round((lo[i] + hi[i]) / 2, 4) for i in range(3)]
    entry = {
        "n": name, "c": "Part", "cf": centre + [1, 0, 0, 0, 1, 0, 0, 0, 1], "s": size, "Color": rgb(color),
        "Material": material, "Anchored": True, "CanCollide": solid, "CanQuery": False, "CanTouch": False,
        "CastShadow": solid, "Transparency": transparency,
    }
    owner = add(entry, parent)
    boxes.append((name, tuple(lo), tuple(hi), transparency < 1))
    for face in stud.split():
        add({"n": "Stud", "c": "Texture", "Texture": STUD, "Face": face, "StudsPerTileU": tile, "StudsPerTileV": tile}, owner)
    return owner


def neon(name, parent, lo, hi, color, transparency=0):
    return box(name, parent, lo, hi, color, material="Neon", transparency=transparency)


# An upright cylinder from `bottom` to `top`: its axis is the part's X, turned up, so its top cap is the Right face.
def disc(name, parent, radius, bottom, top, color, stud=False, material="SmoothPlastic", transparency=0, shadow=True):
    entry = {
        "n": name, "c": "Part", "Shape": "Cylinder",
        "cf": [0, round((bottom + top) / 2, 4), 0, 0, -1, 0, 1, 0, 0, 0, 0, 1],
        "s": [round(top - bottom, 4), 2 * radius, 2 * radius], "Color": rgb(color), "Material": material,
        "Anchored": True, "CanCollide": False, "CanQuery": False, "CanTouch": False, "CastShadow": shadow,
        "Transparency": transparency,
    }
    owner = add(entry, parent)
    # Round things are checked as their boxes: the tiers stack, the rings sit inside what they ring.
    boxes.append((name, (-radius, bottom, -radius), (radius, top, radius), transparency < 1))
    if stud:
        add({"n": "Stud", "c": "Texture", "Texture": STUD, "Face": "Right", "StudsPerTileU": 1, "StudsPerTileV": 1}, owner)
    return owner


def shell():
    room = group("Shell")
    box("Floor", room, (-L["SIDE"] - 2, -1, L["BACK"] - 8), (L["SIDE"] + 2, 0, L["FRONT"] + 2), FLOOR, "Top", solid=True)
    # The back wall is cut round the niche; the niche's sides are the cut's faces.
    box("BackLeft", room, (-L["SIDE"], -0.5, L["NICHE_BACK"] - 1), (-L["NICHE"], L["TOP"], L["BACK"]), WALL, "Back Right", solid=True)
    box("BackRight", room, (L["NICHE"], -0.5, L["NICHE_BACK"] - 1), (L["SIDE"], L["TOP"], L["BACK"]), WALL, "Back Left", solid=True)
    box("BackTop", room, (-L["NICHE"], L["NICHE_TOP"], L["NICHE_BACK"] - 1), (L["NICHE"], L["TOP"], L["BACK"]), WALL, "Back Bottom", solid=True)
    box("NicheBack", room, (-L["NICHE"], -0.5, L["NICHE_BACK"] - 3), (L["NICHE"], L["NICHE_TOP"], L["NICHE_BACK"]), WALL_DARK, "Back", solid=True)
    box("SideLeft", room, (-L["SIDE"] - 4, -0.5, L["BACK"] - 6), (-L["SIDE"], L["TOP"] + 1, L["FRONT"] + 3), WALL, "Right", solid=True)
    box("SideRight", room, (L["SIDE"], -0.5, L["BACK"] - 6), (L["SIDE"] + 4, L["TOP"] + 1, L["FRONT"] + 3), WALL, "Left", solid=True)


def walls():
    trim = group("Walls")
    # Pilasters up the back wall with a cream strip up each, a blue line between them, as the range's hall has.
    edges = []
    for x in L["PILASTERS"]:
        for side in (-1, 1):
            middle = side * x
            box("Pilaster", trim, (middle - 1.5, 0, L["BACK"]), (middle + 1.5, L["TOP"], L["BACK"] + 1.4), PILLAR, "Left Right Back", solid=True)
            neon("PilasterLight", trim, (middle - 0.3, 3.0, L["BACK"] + 1.4), (middle + 0.3, 13.0, L["BACK"] + 1.55), CREAM)
            edges += [middle - 1.5, middle + 1.5]
    # The line runs from the side walls to the niche's frame, broken by the pilasters.
    stops = sorted(edges + [-L["SIDE"], L["SIDE"], -L["NICHE"] - 0.9, L["NICHE"] + 0.9])
    for low, high in zip(stops[0::2], stops[1::2]):
        neon("WallLine", trim, (low, L["LINE_Y"], L["BACK"]), (high, L["LINE_Y"] + 0.6, L["BACK"] + 0.15), BLUE)
    for side, face in ((-1, -L["SIDE"]), (1, L["SIDE"])):
        z0, z1 = L["BACK"] + 0.15, L["FRONT"]
        x0, x1 = (face, face + 0.15) if side < 0 else (face - 0.15, face)
        neon("SideLine", trim, (x0, L["LINE_Y"], z0), (x1, L["LINE_Y"] + 0.6, z1), BLUE)

    # The niche's frame: blue neon round its opening and a ring of the accent's neon behind what is shown (the house's
    # square ring: wide round a gun), lit in the shown thing's rarity. Nothing bright up its back corners: the
    # equipment page's WEARING column stands over them.
    niche = group("Niche")
    neon("FrameLeft", niche, (-L["NICHE"] - 0.9, 0, L["BACK"]), (-L["NICHE"] - 0.3, L["NICHE_TOP"], L["BACK"] + 0.15), BLUE)
    neon("FrameRight", niche, (L["NICHE"] + 0.3, 0, L["BACK"]), (L["NICHE"] + 0.9, L["NICHE_TOP"], L["BACK"] + 0.15), BLUE)
    neon("FrameTop", niche, (-L["NICHE"] - 0.9, L["NICHE_TOP"], L["BACK"]), (L["NICHE"] + 0.9, L["NICHE_TOP"] + 0.6, L["BACK"] + 0.15), BLUE)
    half, low, high, width = L["RING"]
    z0, z1 = L["NICHE_BACK"], L["NICHE_BACK"] + 0.15
    neon("AccentRingLeft", niche, (-half, low, z0), (-half + width, high, z1), ACCENT)
    neon("AccentRingRight", niche, (half - width, low, z0), (half, high, z1), ACCENT)
    neon("AccentRingTop", niche, (-half + width, high - width, z0), (half - width, high, z1), ACCENT)
    neon("AccentRingBottom", niche, (-half + width, low, z0), (half - width, low + width, z1), ACCENT)

    # The plaza's green floor lines, leading from the camera to the pedestal and closing behind it, in runs lit one
    # after another from the front as the room comes up. Lines meet at the corner: the long sides run to the cross
    # line's far edge, the cross line stops at their inner edges.
    floor = group("FloorLines")
    cuts = L["CUTS"]
    behind = cuts[-1]
    inner, outer = L["LINES"]
    for index in range(len(cuts) - 1):
        high, low = cuts[index], cuts[index + 1]
        for side in (-1, 1):
            x0, x1 = (-outer, -inner) if side < 0 else (inner, outer)
            neon(f"Run{index + 1}", floor, (x0, 0, low), (x1, 0.1, high), GREEN)
    neon(f"Run{len(cuts)}", floor, (-inner, 0, behind), (inner, 0.1, behind + 0.6), GREEN)


def pedestal():
    stand = group("Pedestal")
    disc("Base", stand, BASE_R, 0, BASE_TOP, PILLAR, stud=True)
    disc("AccentBase", stand, BASE_R + 0.1, 0.22, 0.38, ACCENT, material="Neon", shadow=False)
    disc("Tier", stand, TIER_R, BASE_TOP, TIER_TOP, WALL_DARK)
    disc("AccentTier", stand, TIER_R + 0.08, 0.79, 0.91, ACCENT, material="Neon", shadow=False)
    # Turned with the avatar: its studs show the turn.
    disc("Disc", stand, DISC_R, TIER_TOP, DISC_TOP, TRIM, stud=True)
    # A pool of the accent's light on the floor round the foot.
    disc("AccentPool", stand, BASE_R + 1.4, 0, 0.04, ACCENT, material="Neon", transparency=0.55, shadow=False)


# The armoury's plinth: square studded tiers in the plaza's greys, a band of the accent round the base, a rim of it round
# the tier's top joined by its neon up the tier's corners (the leaderboards' grandest plinth's), a lens of it on the cap that a column of the accent's light
# rises off through the gun, and a pool of it on the floor. Nothing on it turns: the gun floats free over it.
def plinth():
    stand = group("Pedestal")
    box("Base", stand, (-PLINTH_BASE, 0, -PLINTH_BASE), (PLINTH_BASE, PLINTH_BASE_TOP, PLINTH_BASE), PILLAR,
        "Top Front Back Left Right", tile=1, solid=True)
    band = PLINTH_BASE + 0.1
    neon("AccentBase", stand, (-band, 0.26, -band), (band, 0.42, band), ACCENT)
    box("Tier", stand, (-PLINTH_TIER, PLINTH_BASE_TOP, -PLINTH_TIER), (PLINTH_TIER, PLINTH_TIER_TOP, PLINTH_TIER),
        WALL_DARK, "Front Back Left Right", tile=1, solid=True)
    # A rim round the tier's top edge and its neon up the four corners into it, standing as far out as the rim, so the
    # five read as one frame (corners that stopped short of the top and ended in nothing were sent back). The rim's top
    # stops under the tier's, whose top face it would otherwise share.
    out = 0.12
    rim_low, rim_high = PLINTH_TIER_TOP - 0.16, PLINTH_TIER_TOP - 0.02
    band = PLINTH_TIER + out
    neon("AccentTier", stand, (-band, rim_low, -band), (band, rim_high, band), ACCENT)
    for x in (-PLINTH_TIER, PLINTH_TIER):
        for z in (-PLINTH_TIER, PLINTH_TIER):
            neon("AccentCorner", stand, (x - out, PLINTH_BASE_TOP, z - out), (x + out, rim_low, z + out), ACCENT)
    box("Disc", stand, (-PLINTH_CAP, PLINTH_TIER_TOP, -PLINTH_CAP), (PLINTH_CAP, PLINTH_CAP_TOP, PLINTH_CAP), TRIM,
        "Top", tile=1, solid=True)
    neon("AccentLens", stand, (-LENS, PLINTH_CAP_TOP, -LENS), (LENS, LENS_TOP, LENS), ACCENT, transparency=0.2)
    pool = PLINTH_BASE + 1.3
    neon("AccentPool", stand, (-pool, 0, -pool), (pool, 0.04, pool), ACCENT, transparency=0.55)


def light(stand_top, feet_half, behind=0.0):
    # Over the top of the picture: a truss across the room holding the light the shaft falls from. It casts no
    # shadow: the sun at noon is straight over it.
    rig = group("Rig")
    box("Truss", rig, (-L["SIDE"], L["LIGHT_Y"] + 1.0, -behind - 0.7), (L["SIDE"], L["LIGHT_Y"] + 2.4, -behind + 0.7), CEILING,
        "Bottom", tile=1)
    lamp = add({
        "n": "Light", "c": "Part", "cf": [0, L["LIGHT_Y"], -behind if behind else 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [1, 1, 1],
        "Anchored": True, "CanCollide": False, "CanQuery": False, "CanTouch": False, "CastShadow": False,
        "Transparency": 1,
    }, rig)
    top = add({"n": "Top", "c": "Attachment", "cf": [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]}, lamp)
    add({"n": "Spot", "c": "SpotLight", "Face": "Bottom", "Angle": 34, "Range": 30, "Brightness": 1.2,
         "Color": rgb("#fff4e6"), "Shadows": True}, top)
    add({"n": "Bottom", "c": "Attachment", "cf": [0, round(stand_top - L["LIGHT_Y"], 4), 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]}, lamp)
    # Two shafts of light down onto the disc: a narrow core in a wide haze, faint at the top where it leaves the
    # picture and fading out onto the disc.
    for name, width0, width1, peak in (("Shaft", 1.6, 6.6, 0.86), ("Haze", 3.4, 10.5, 0.93)):
        add({
            "n": name, "c": "Beam", "Attachment0": {"ref": "Top"}, "Attachment1": {"ref": "Bottom"},
            "FaceCamera": True, "Width0": width0, "Width1": width1, "Segments": 1, "LightEmission": 1,
            "LightInfluence": 0, "Color": {"cseq": [[0, rgb("#fff6e8")], [1, rgb("#fff6e8")]]},
            "Transparency": {"seq": [[0, 1], [0.35, peak], [0.85, peak + 0.02], [1, 1]]},
        }, lamp)
    # Where the room's effects ride: the stand's top (the motes, a landing's burst).
    add({
        "n": "Feet", "c": "Part", "cf": [0, stand_top, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [2 * feet_half, 0.2, 2 * feet_half],
        "Anchored": True, "CanCollide": False, "CanQuery": False, "CanTouch": False, "CastShadow": False,
        "Transparency": 1,
    }, rig)
    return rig


# The armoury's gun: where it floats (the Heart, where its bursts ride), and the column of the accent's light rising off
# the plinth past it (behind it: BEHIND), a narrow core in a wide haze, fading out over the gun.
def column(rig):
    add({
        "n": "Heart", "c": "Part", "cf": [0, HEART, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [1, 1, 1],
        "Anchored": True, "CanCollide": False, "CanQuery": False, "CanTouch": False, "CastShadow": False,
        "Transparency": 1,
    }, rig)
    rise = add({
        "n": "Column", "c": "Part", "cf": [0, LENS_TOP, -BEHIND, 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [1, 1, 1],
        "Anchored": True, "CanCollide": False, "CanQuery": False, "CanTouch": False, "CastShadow": False,
        "Transparency": 1,
    }, rig)
    add({"n": "Low", "c": "Attachment", "cf": [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]}, rise)
    add({"n": "High", "c": "Attachment", "cf": [0, COLUMN, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]}, rise)
    for name, width0, width1, low in (("AccentColumn", 2.4, 2.9, 0.55), ("AccentHaze", 4.6, 5.6, 0.82)):
        add({
            "n": name, "c": "Beam", "Attachment0": {"ref": "Low"}, "Attachment1": {"ref": "High"},
            "FaceCamera": True, "Width0": width0, "Width1": width1, "Segments": 1, "LightEmission": 1,
            "LightInfluence": 0, "Color": {"cseq": [[0, rgb(ACCENT)], [1, rgb(ACCENT)]]},
            "Transparency": {"seq": [[0, low], [0.55, (low + 1) / 2], [1, 1]]},
        }, rise)


# The plaza's planters (Range.Front.Planters' plantbed2, read from a dump of the place) stood either side of the
# niche: lifted, never rebuilt (Maps.md section 9).
def planters(dump):
    data = json.load(open(dump))["list"]
    source = None
    for index, entry in enumerate(data):
        if entry["n"] == "plantbed2" and entry["c"] == "Model":
            source = index + 1
            break
    assert source, "no plantbed2 in the dump"
    pot = next(e for e in data if e["p"] == source and e["n"] == "Plane")
    middle = (pot["cf"][0], pot["cf"][1] - pot["s"][1] / 2, pot["cf"][2])

    kept = group("Planters")
    for x in (-L["PLANTER_X"], L["PLANTER_X"]):
        target = (x, 0.0, L["BACK"] + 1.7)
        root = add({"n": "Planter", "c": "Model"}, kept)
        made = {source: root}
        for index, entry in enumerate(data):
            if entry["p"] not in made or index + 1 == source:
                continue
            copy = dict(entry)
            if "cf" in copy:
                cf = list(copy["cf"])
                for axis in range(3):
                    cf[axis] = round(cf[axis] - middle[axis] + target[axis], 4)
                copy["cf"] = cf
            for key in ("CanCollide", "CanQuery", "CanTouch"):
                if key in copy:
                    copy[key] = False
            made[index + 1] = add(copy, made[entry["p"]])
        boxes.append(("Planter", (x - 1.36, 0, target[2] - 1.36), (x + 1.36, 1.74, target[2] + 1.36), False))


def origin():
    add({
        "n": "Origin", "c": "Part", "cf": [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [1, 1, 1], "Anchored": True,
        "CanCollide": False, "CanQuery": False, "CanTouch": False, "CastShadow": False, "Transparency": 1,
    }, 0)


# Two drawn boxes with faces on one plane, facing the same way, whose rectangles overlap: z-fighting, unless the
# shared patch is buried in a third box (range.py's check).
def zfight(all_boxes, tolerance=0.012):
    def buried(point, skip):
        for index, (_, lo, hi, drawn) in enumerate(all_boxes):
            if index in skip or not drawn:
                continue
            if all(lo[a] - 1e-6 <= point[a] <= hi[a] + 1e-6 for a in range(3)):
                return True
        return False

    found = []
    for i in range(len(all_boxes)):
        name1, lo1, hi1, drawn1 = all_boxes[i]
        if not drawn1:
            continue
        for j in range(i + 1, len(all_boxes)):
            name2, lo2, hi2, drawn2 = all_boxes[j]
            if not drawn2:
                continue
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


# Pieces that hang in the air: a drawn box touching no other box (the truss and the light are over the picture).
def loose(all_boxes, tolerance=0.02):
    found = []
    for i, (name, lo, hi, drawn) in enumerate(all_boxes):
        if name in ("Truss",):
            continue
        touching = False
        for j, (_, lo2, hi2, _) in enumerate(all_boxes):
            if i != j and all(lo[a] <= hi2[a] + tolerance and lo2[a] <= hi[a] + tolerance for a in range(3)):
                touching = True
                break
        if not touching:
            found.append(name)
    return found


def main():
    global L
    if len(sys.argv) < 3:
        raise SystemExit("usage: dressing_room.py <lobby dump.json> <out.json> [dressing|armoury]")
    layout = sys.argv[3] if len(sys.argv) > 3 else "dressing"
    L = LAYOUTS[layout]
    origin()
    shell()
    walls()
    if layout == "armoury":
        plinth()
        column(light(LENS_TOP, LENS, BEHIND))
    else:
        pedestal()
        light(DISC_TOP, DISC_R)
    planters(sys.argv[1])

    fights = zfight(boxes)
    for line in sorted(set(fights))[:40]:
        print("z-fight:", line)
    hanging = loose(boxes)
    for name in hanging:
        print("loose:", name)
    kinds = {}
    for entry in entries:
        kinds[entry["c"]] = kinds.get(entry["c"], 0) + 1
    print(f"z-fights: {len(fights)}, loose: {len(hanging)}")
    print("instances:", len(entries), kinds)
    with open(sys.argv[2], "w") as out:
        json.dump(entries, out)


main()
