"""The drop bays, built into the place (Maps.md section 15), from the repo's root:

    python3 tools/lobby/drop_bays.py plan <dump.json> <out dir> [--afk]     the plan, a preview dump and the Luau
    python3 tools/lobby/drop_bays.py redo <dump.json> <out dir> [--afk] [--from ROUND_n]   for a place built by an earlier round
    python3 tools/lobby/drop_bays.py push <out dir> [lobby|afk]             into the place's Studio, in Edit

`plan` reads a playtest's dump taken before any bay was built (tools/lobby/preview.py dump) and writes
`<out>/preview.json` (the dump with the plan applied, for `preview.py render`), `<out>/bays.luau` (the same plan for
Studio) and prints its report. `redo` reads the same dump and writes a bays.luau that takes a place built by an
earlier round (`--from`, ROUND_2 unless said) to the latest: it puts back every floor piece the earlier plan cut, then builds this
one. The plan:

  1. The PLAY hall is made longer (the lobby only): everything from its mouth (x = MOUTH) to its end wall (x = END) is
     stretched along x by GROW studs, the end wall and what stands past it moved back whole. A piece longer than
     LONG is resized; a shorter one, a turned one and a small Model (a lamp, a planter, the fountain) are moved whole.
     The base slab's edge pieces reach on to the side walls: the plates and lines along the walls stand apart, and
     the planet under the station showed through the slits between them.
  2. The pads go to their places, each with what stands on it: in the lobby two a side of the hall's middle, PAD_OUT
     off its axis; in the AFK world two a side of the plaza's free run (AFK_RUN). The middle ground's blue lines move
     out past them.
  3. Under each pad's four pods a real hole is cut through every floor Part (a Part cannot have a hole: it is
     replaced by the rectangles round them, each keeping the part's turn and its studs in line), with a chute under
     it, two leaves that swing down (LeafLeft, LeafRight), a green rim, and the pod itself (a copy of
     ReplicatedStorage.Models.Events.DropPod, shut, its legs folded) standing on the leaves. All of it under
     Workspace.Lobby.DropBays.<Pad> (Persistent), which DropBayController finds by name.

The pods' places come from PadsCore.PODS: change both together (POD_PITCH, POD_BACK, POD_DROP here). A hatch is
wider than a pod's folded legs reach (5.26 studs from its middle, along both of its axes, at its corners)."""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# The hall's mouth and its end wall's inner face, in the lobby before any plan.
MOUTH, END = -194.1516, -314.1516
LONG = 30.0
# Thinner than this along x, a piece is a line running across the hall: moved, never fattened.
THIN = 3.0
# The hall's axis; each lobby pad's middle goes PAD_OUT off it.
AXIS_Z = -13.0
PAD_OUT = 31.0
# The AFK world's plaza, along the bays' rows: from the range's wall to the blocker at the planters.
AFK_RUN = (-116.5, -20.0)
POD_BACK, POD_DROP = -21.0, -0.4
CHUTE_DEEP = 4.0
LEAF_THICK = 0.3
LINE = 0.3
# The middle ground's long blue lines go this far from the axis (they ran under the pads' front edges).
BLUE_OUT = 37.5
# The lobby's base slab stops short of the side walls, where the plates along them lie: its edges go on to the walls.
SLAB_EDGES = {-75.3: -83.3, 49.3: 57.3}

# The way in to the hall (the lobby only, FIXES): the plaza's floor rises on ramps (their side kerbs from x -106.6,
# under the plaza strip's edges; the ramp itself from -110.95) to the PLAY porch, whose last stud is the mouth's sill
# (SILL); the hologram fountain stood at FOUNTAIN, the two hall strips ending under it at these x (from the mouth, from
# the end wall). An arrow strip lies flat, so none is laid on a ramp (each round's RAMP_FOOT: where the plaza's stops).
SILL = -193.15
# Round 5's route, along the lane (Map.Floor.stairs' middle mesh, z -17.6 to -8.4), its floor's heights measured with
# rays: the ramp rises from RAMP_RISE, a landing at 4.47-4.49 from -119 to -123.75, an even slope to 5.37 at -132, the
# flat at 8.07 from -137.5 to the porch's step at -157.5, the porch at 9.1 to the mouth's sill (-194.15 to -193.15),
# through which a lane is cut (SILL_LANE) where the lane's own floor runs under it. A strip lies 0.03 over its floor.
RAMP_RISE = -110.95
SILL_LANE = (-17.6, -8.4)
FOUNTAIN = -253.58
UNDER_FOUNTAIN = {"mouth": -250.98, "end": -253.81}

# The numbers each round was built with. The pads' pitch is the bays' length plus the gap between two bays.
ROUND_1 = dict(GROW=30.0, HATCH=9.2, RIM=0.7, PAD_PITCH=50.2, AFK_PITCH=None, FILL=False, FIXES=False)
ROUND_2 = dict(GROW=48.0, HATCH=10.7, RIM=0.6, LOBBY_GAP=9.9, AFK_GAP=2.0, FILL=True, FIXES=False)
# Round 3 (the user's, 2026-12-14: arrows short of the fountain and on the ramps, a slit at the porch, lines cut at the
# hall's ends and short of their corners): the same bays with the way in mended.
ROUND_3 = dict(ROUND_2, FIXES=True, RAMP_FOOT=-111.0)
# Round 4: a short piece against the mouth's frame or the end wall stays on it (round 3's border plate moved 0.2 off
# the mouth's sill, opening a slit), and the plaza strip stops clear of the ramp's kerbs.
ROUND_4 = dict(ROUND_3, ANCHOR=True, RAMP_FOOT=-106.5)
# Round 5 (the user's, 2026-12-14): the green rectangles' short sides ran 0.08 past their long sides at the corners
# (a line touching another end-on was not kept on it), the mouth's sill hid the arrows, the landing's strip was missed
# ("not actually a stair, it has some space"), and each strip starts and ends on its flat's edges.
ROUND_5 = dict(ROUND_4, TOUCH=True, ROUTE=True)
# Round 6 (the user's): one strip along the lane's floor from the porch's step to the fountain, not two end to end; the
# sill's pieces and the porch slab beside the lane level with the floors round them (they stood 0.1 and 0.07 proud),
# that slab reaching the sill over the 0.8 strip that filled the space between them.
ROUND_6 = dict(ROUND_5, LEVEL=True)
ROUNDS = {"ROUND_1": ROUND_1, "ROUND_2": ROUND_2, "ROUND_3": ROUND_3, "ROUND_4": ROUND_4, "ROUND_5": ROUND_5, "ROUND_6": ROUND_6}
LATEST = "ROUND_6"
# The floor's level at the mouth and on the porch.
WALK = 9.1


def settings(numbers):
    k = dict(numbers)
    k["POD_PITCH"] = k["HATCH"] + k["RIM"]
    k["BAY_LONG"] = 4 * k["HATCH"] + 5 * k["RIM"]
    if "LOBBY_GAP" in k:
        k["PAD_PITCH"] = k["BAY_LONG"] + k["LOBBY_GAP"]
        k["AFK_PITCH"] = k["BAY_LONG"] + k["AFK_GAP"]
    return k


GREYS = {"Dark": [62, 64, 72], "Deck": [75, 76, 86]}
GREEN = [109, 182, 101]
STUD = "rbxassetid://7447638591"


class Dump:
    def __init__(self, source):
        data = json.load(open(source))
        self.place = data["place"]
        self.list = data["list"]
        self.kids = {}
        for index, entry in enumerate(self.list, 1):
            entry["i"] = index
            self.kids.setdefault(entry["p"], []).append(entry)

    def path(self, entry):
        names = []
        while True:
            names.append(entry["n"])
            if entry["p"] == 0:
                break
            entry = self.list[entry["p"] - 1]
        return list(reversed(names))

    def under(self, entry):
        out, stack = [], [entry]
        while stack:
            node = stack.pop()
            out.append(node)
            stack.extend(self.kids.get(node["i"], []))
        return out


def box(entry):
    cf, size = entry["cf"], entry["s"]
    low, high = [], []
    for axis in range(3):
        row = cf[3 + axis * 3 : 6 + axis * 3]
        half = sum(abs(row[k]) * size[k] / 2 for k in range(3))
        low.append(cf[axis] - half)
        high.append(cf[axis] + half)
    return low, high


def box_of(dump, entry):
    low, high = [1e9] * 3, [-1e9] * 3
    for node in dump.under(entry):
        if "cf" in node and "s" in node:
            a, b = box(node)
            low = [min(low[k], a[k]) for k in range(3)]
            high = [max(high[k], b[k]) for k in range(3)]
    return low, high


def x_axis(entry):
    """The part's own axis that lies along the world's x, or None when it is turned off the world's axes."""
    rows = entry["cf"][3:]
    if not all(min(abs(abs(v) - 1), abs(v)) < 2e-3 for v in rows):
        return None
    for k in range(3):
        if abs(abs(rows[k]) - 1) < 2e-3:
            return k
    return None


def to_local(cf, vector):
    """A world offset in the part's own axes (its rotation's transpose: cf[3:] holds the rotation's rows)."""
    r = cf[3:]
    return [sum(r[row * 3 + col] * vector[row] for row in range(3)) for col in range(3)]


def stud_offsets(texture, whole_cf, whole_size, piece_cf, piece_size):
    """A Top or Bottom Texture's offsets on a piece cut from a part, so its studs carry on the part's. A face's studs
    count from its top-left corner (ror's calibration against a client, crates/ror/shaders: on Top the u axis runs
    along the part's -X and v along its -Z, on Bottom u along +X and v along -Z)."""
    centre = to_local(whole_cf, [piece_cf[k] - whole_cf[k] for k in range(3)])
    u0, v0 = texture.get("OffsetStudsU", 0), texture.get("OffsetStudsV", 0)
    tile_u, tile_v = texture["StudsPerTileU"], texture["StudsPerTileV"]
    if texture["Face"] == "Top":
        u = u0 + whole_size[0] / 2 - (centre[0] + piece_size[0] / 2)
    else:
        u = u0 + (centre[0] - piece_size[0] / 2) + whole_size[0] / 2
    v = v0 + whole_size[2] / 2 - (centre[2] + piece_size[2] / 2)
    return round(u % tile_u, 4) % tile_u, round(v % tile_v, 4) % tile_v


class Plan:
    def __init__(self, dump, is_afk, numbers):
        self.dump = dump
        self.is_afk = is_afk
        self.k = settings(numbers)
        # index -> [cf, size] as they will be; the dump's own values are kept as the address.
        self.sets = {}
        self.deletes = set()
        # index -> [cf, size] of a part as it stood when it was cut.
        self.cut_from = {}
        # What the stretch did to each piece, by its box before it: resized, or moved whole.
        self.resized, self.moved = [], []
        # Arrow strips: index -> what to set on its beams.
        self.arrows = {}
        # Pieces the place already holds where this plan puts them (an edit made in Studio): found there.
        self.found_at = {}
        self.new = []
        self.report = []

    def grown(self, x):
        grow = self.k["GROW"]
        if x >= MOUTH:
            return x
        if x <= END:
            return x - grow
        return MOUTH + (x - MOUTH) * (1 + grow / (MOUTH - END))

    def now(self, entry):
        found = self.sets.get(entry["i"])
        return (found[0], found[1]) if found else (entry["cf"], entry["s"])

    def where(self, index):
        """Where the part stands once this plan is built (a cut part: where it stood before the cut)."""
        entry = self.dump.list[index - 1]
        found = self.sets.get(index) or self.cut_from.get(index)
        return found if found else (entry["cf"], entry["s"])

    def move(self, entry, dx, dz=0.0):
        cf, size = self.now(entry)
        cf = list(cf)
        cf[0] += dx
        cf[2] += dz
        self.sets[entry["i"]] = [cf, list(size)]

    def move_all(self, entry, dx, dz=0.0):
        for node in self.dump.under(entry):
            if "cf" in node and "s" in node:
                self.move(node, dx, dz)

    def span(self, entry, low, high):
        """The part's x extent set to low..high, by its own axis along x."""
        axis = x_axis(entry)
        cf, size = self.now(entry)
        cf, size = list(cf), list(size)
        cf[0] = (low + high) / 2
        size[axis] = high - low
        self.sets[entry["i"]] = [cf, size]

    # ------------------------------------------------------------------ 1. the hall, longer
    def grow(self, entry, is_floor=False):
        dump = self.dump
        if "cf" in entry and "s" in entry:
            low, high = box(entry)
            # A piece of the mouth's own frame stays as it is.
            if (low[0] + high[0]) / 2 > MOUTH - 1e-3:
                return
            length = high[0] - low[0]
            axis = x_axis(entry)
            # An Arrows part only holds its Beam's ends.
            wanted = (length > LONG or (is_floor and length > THIN)) and entry["n"] != "Arrows"
            if wanted and axis is not None:
                self.span(entry, self.grown(low[0]), self.grown(high[0]))
                self.resized.append((entry, low, high))
                self.counts["resized"] += 1
            else:
                middle = (low[0] + high[0]) / 2
                shift = self.grown(middle) - middle
                if self.k.get("ANCHOR") and abs(high[0] - MOUTH) < 0.01:
                    # a short piece against the mouth's frame (its border plate) stays on it
                    shift = 0.0
                elif self.k.get("ANCHOR") and abs(low[0] - END) < 0.01:
                    # and one against the end wall goes back with the wall
                    shift = self.grown(END) - END
                self.move(entry, shift)
                self.moved.append((entry, low, high))
                self.counts["moved"] += 1
                if wanted:
                    self.report.append(f"turned, moved whole: {'.'.join(dump.path(entry))} {length:.1f} long")
            return
        low, high = box_of(dump, entry)
        if low[0] > 1e8 or low[0] > MOUTH - 1e-3:
            return
        name = entry["n"]
        floor_like = is_floor or name == "floor"
        if entry["c"] == "Model" and high[0] - low[0] <= LONG and not floor_like:
            middle = (low[0] + high[0]) / 2
            self.move_all(entry, self.grown(middle) - middle)
            for node in dump.under(entry):
                if "cf" in node and "s" in node:
                    self.moved.append((node, *box(node)))
            self.counts["models"] += 1
            return
        for child in dump.kids.get(entry["i"], []):
            self.grow(child, floor_like)

    def extent(self, entry, axis, low, high):
        """The part's extent along world axis 0 (x) or 2 (z) set to low..high, by its own axis lying that way."""
        cf, size = self.now(entry)
        cf, size = list(cf), list(size)
        rows = cf[3:]
        k = next(k for k in range(3) if abs(abs(rows[axis * 3 + k]) - 1) < 2e-3)
        cf[axis] = (low + high) / 2
        size[k] = high - low
        self.sets[entry["i"]] = [cf, size]

    def snap(self):
        """A resized piece whose end touched a piece moved whole touches it still: the stretch moves a short line by
        its middle, so a long line meeting it stopped 0.4 of its width short (the green and blue rectangles' corners)."""
        moved = [(m, lo, hi) for m, lo, hi in self.moved if m["c"] == "Part"]
        snapped = 0
        for entry, low, high in self.resized:
            if entry["c"] != "Part":
                continue
            ends = [self.box_now(entry)[0][0], self.box_now(entry)[1][0]]
            for side in (0, 1):
                end = low[0] if side == 0 else high[0]
                for other, olo, ohi in moved:
                    # side by side, or (round 5) meeting end-on at a corner
                    reach = -0.01 if self.k.get("TOUCH") else 0.01
                    if not (olo[1] < high[1] + 0.01 and ohi[1] > low[1] - 0.01 and olo[2] < high[2] - reach and ohi[2] > low[2] + reach):
                        continue
                    now_low, now_high = self.box_now(other)
                    if abs(end - olo[0]) < 0.01:
                        ends[side] = now_low[0]
                    elif abs(end - ohi[0]) < 0.01:
                        ends[side] = now_high[0]
                    else:
                        continue
                    snapped += 1
                    break
            self.extent(entry, 0, ends[0], ends[1])
        self.report.append(f"line ends kept on the short pieces they touched: {snapped}")

    def box_now(self, entry):
        cf, size = self.now(entry)
        return box(dict(entry, cf=cf, s=size))

    def join_lines(self):
        """The hall's floor lines of one colour on one axis meet: a break under 1.5 studs is closed (the blue lines by
        the mouth and the end wall broke for a stud, in the place as it came)."""
        dump = self.dump
        lines = []
        for entry in dump.list:
            path = dump.path(entry)
            if entry.get("Material") != "Neon" or "cf" not in entry or "PLAY" not in path or "floor" not in path:
                continue
            if entry["i"] in self.deletes or x_axis(dict(entry, cf=self.now(entry)[0])) is None:
                continue
            low, high = self.box_now(entry)
            if high[1] - low[1] > 0.35:
                continue
            axis = 0 if high[0] - low[0] >= high[2] - low[2] else 2
            across = 2 - axis
            lines.append((entry, axis, low, high, tuple(round(c, 2) for c in entry.get("Color", [0, 0, 0])), round((low[across] + high[across]) / 2, 2), round(high[across] - low[across], 2)))
        joined = 0
        for a in lines:
            for b in lines:
                if a is b or a[1] != b[1] or a[4] != b[4] or a[5] != b[5] or a[6] != b[6] or abs(a[3][1] - b[3][1]) > 0.05:
                    continue
                axis = a[1]
                low_a, high_a = self.box_now(a[0])
                low_b, _ = self.box_now(b[0])
                gap = low_b[axis] - high_a[axis]
                if 0.02 < gap < 1.5:
                    self.extent(a[0], axis, low_a[axis], low_b[axis])
                    joined += 1
        self.report.append(f"breaks closed in the hall's floor lines: {joined}")

    def close_slits(self):
        """Two floor Parts at one level with a hairline between them (under 0.1) meet: the higher one reaches the other
        (the PLAY porch's two slabs stood 0.034 apart, the planet showing through)."""
        dump = self.dump
        floors = []
        for entry in dump.list:
            if entry["c"] != "Part" or "cf" not in entry or entry["i"] in self.deletes or entry.get("Transparency", 0) >= 0.95:
                continue
            if entry.get("Shape", "Block") != "Block" or x_axis(dict(entry, cf=self.now(entry)[0])) is None:
                continue
            low, high = self.box_now(entry)
            if high[1] > 12.5 or high[1] - low[1] < 0.05:
                continue
            floors.append((entry, low, high))
        closed = 0
        for a, alo, ahi in floors:
            for b, blo, bhi in floors:
                if a is b or abs(ahi[1] - bhi[1]) > 0.1:
                    continue
                for axis in (0, 2):
                    across = 2 - axis
                    gap = blo[axis] - ahi[axis]
                    overlap = min(ahi[across], bhi[across]) - max(alo[across], blo[across])
                    if 0.001 < gap < 0.1 and overlap > 1.0:
                        if ahi[1] >= bhi[1]:
                            self.extent(a, axis, alo[axis], blo[axis])
                        else:
                            self.extent(b, axis, ahi[axis], bhi[axis])
                        closed += 1
                        self.report.append(f"slit of {gap:.3f} closed: {'.'.join(dump.path(a))} and {'.'.join(dump.path(b))}")
        self.report.append(f"slits closed: {closed}")

    def arrow_strips(self):
        """The arrow strips on the way in: the plaza's stops at the ramps' foot, the first ramp's goes, the porch's
        stops at the mouth's sill, and the hall's two run in under the fountain as they did before the stretch."""
        dump = self.dump
        fountain = self.grown(FOUNTAIN)
        wanted = [
            (["Lobby", "Map", "Floor", "Arrows"], (-89.71, -16.2), ("end", self.k["RAMP_FOOT"])),
            (["Lobby", "Map", "Buildings", "PLAY", "Building", "floor", "Arrows"], (-118.21, -16.15), ("off",)),
            (["Lobby", "Map", "Buildings", "PLAY", "Building", "floor", "Arrows"], (-160.14, -16.15), ("end", SILL)),
            (["Lobby", "Map", "Buildings", "PLAY", "Building", "floor", "Arrows"], (-194.75, -16.15), ("end", fountain + UNDER_FOUNTAIN["mouth"] - FOUNTAIN)),
            (["Lobby", "Map", "Buildings", "PLAY", "Building", "floor", "Arrows"], (-314.15, -9.8), ("end", fountain + UNDER_FOUNTAIN["end"] - FOUNTAIN)),
        ]
        if self.k.get("ROUTE"):
            under = 9.13
            wanted = [
                (wanted[0][0], wanted[0][1], {"a1": (RAMP_RISE, None), "width1": 8}),
                (wanted[1][0], wanted[1][1], {"a0": (-119.0, 4.50), "a1": (-123.75, 4.52), "slope": ((-123.75, 4.52), (-132.0, 5.40))}),
                (wanted[1][0], (-138.81, -16.15), {"a0": (-137.5, None), "a1": (-157.5, None)}),
                (wanted[2][0], wanted[2][1], {"a0": (-157.5, None), "a1": (-194.84, under)}),
                wanted[3],
                wanted[4],
            ]
        if self.k.get("LEVEL"):
            # one strip from the porch's step to the fountain; the hall's own from the mouth goes
            wanted[3] = (wanted[3][0], wanted[3][1], {"a0": (-157.5, None), "a1": (wanted[4][2][1], under)})
            wanted[4] = (wanted[4][0], wanted[4][1], {"on": False})
        for path, (x, z), what in wanted:
            entry = next(e for e in dump.list if dump.path(e) == path and "cf" in e and abs(e["cf"][0] - x) < 0.05 and abs(e["cf"][2] - z) < 0.05)
            if isinstance(what, tuple):
                what = {"on": False} if what[0] == "off" else {"a1": (what[1], None)}
            self.arrows[entry["i"]] = what
        self.report.append(f"arrow strips set: {len(self.arrows)}")

    def level_porch(self):
        """The porch slab beside the lane (its top 0.07 over the floors round it) down to the floor's level and on to
        the sill, over the 0.8 strip (0.1 proud) that filled the space between them, which goes."""
        dump = self.dump
        floor = ["Lobby", "Map", "Floor", "Part"]
        slab = next(e for e in dump.list if dump.path(e) == floor and abs(box(e)[0][0] + 192.355) < 0.01 and abs(box(e)[1][2] + 3.833) < 0.01)
        path = ["Lobby", "Map", "Buildings", "PLAY", "Building", "floor", "Part"]
        strip = next(e for e in dump.list if dump.path(e) == path and abs(box(e)[0][0] - SILL) < 0.01 and abs(box(e)[1][0] + 192.355) < 0.02)
        low, high = self.box_now(slab)
        self.extent(slab, 0, SILL, high[0])
        cf, size = self.now(slab)
        cf = list(cf)
        cf[1] -= high[1] - WALK
        self.sets[slab["i"]] = [cf, list(size)]
        self.deletes.add(strip["i"])
        self.report.append(f"porch slab down {high[1] - WALK:.2f} and on to the sill; the strip between them goes")

    def kept_edits(self):
        """Edits made by hand in Studio, kept by every later build: the end wall's foot under the PLAY screens reaches
        down to 8.5 (the user's, 2026-12-14: a slot under it showed the planet)."""
        dump = self.dump
        path = ["Lobby", "Map", "Buildings", "PLAY", "Building", "wall", "Cube.009"]
        foot = next(e for e in dump.list if dump.path(e) == path and abs(e["cf"][0] - (END - 1.61)) < 0.05 and abs(e["cf"][2] + 13) < 0.05)
        cf, size = self.now(foot)
        cf, size = list(cf), list(size)
        rows = cf[3:]
        k = next(k for k in range(3) if abs(abs(rows[3 + k]) - 1) < 2e-3)
        top = cf[1] + size[k] / 2
        size[k] = top - 8.5
        cf[1] = (top + 8.5) / 2
        self.sets[foot["i"]] = [cf, size]
        self.found_at[foot["i"]] = cf[:3]
        self.report.append("kept: the end wall's foot down to 8.5")

    def sill_lane(self):
        """A lane through the mouth's sill where the arrows run: the sill stands 0.1 over the floor and hid them."""
        dump = self.dump
        path = ["Lobby", "Map", "Buildings", "PLAY", "Building", "floor", "Part"]
        sill = next(e for e in dump.list if dump.path(e) == path and abs(e["cf"][0] - (SILL - 0.5)) < 0.05 and abs(e["s"][1] - 0.2) < 0.01)
        cf, size = self.now(sill)
        low, high = box(dict(sill, cf=cf, s=size))
        self.deletes.add(sill["i"])
        self.cut_from[sill["i"]] = [list(cf), list(size)]
        textures = [c for c in dump.kids.get(sill["i"], []) if c["c"] == "Texture" and c.get("Face") in ("Top", "Bottom")]
        for z0, z1 in ((low[2], SILL_LANE[0]), (SILL_LANE[1], high[2])):
            piece = {k: v for k, v in sill.items() if k not in ("i", "p", "cf", "s", "Size")}
            piece["sibling"] = sill["i"]
            top = WALK if self.k.get("LEVEL") else high[1]
            piece_cf = [cf[0], (low[1] + top) / 2, (z0 + z1) / 2, *cf[3:]]
            piece_size = [abs(v) for v in to_local(cf, [high[0] - low[0], top - low[1], z1 - z0])]
            piece["cf"], piece["s"] = piece_cf, piece_size
            piece["textures"] = [dict(t, OffsetStudsU=u, OffsetStudsV=v) for t in textures for u, v in [stud_offsets(t, cf, size, piece_cf, piece_size)]]
            self.new.append(piece)
        self.report.append("a lane cut through the mouth's sill")

    # ------------------------------------------------------------------ 2. the pads
    def pads(self):
        dump = self.dump
        pads = sorted(
            (e for e in dump.list if e["c"] == "Part" and dump.path(e)[:2] == ["Lobby", "Pads"]), key=lambda e: e["n"]
        )
        if self.is_afk:
            # What stands on a pad: the AFK world's spot and zone, found by where they were.
            riders = [e for e in dump.list if dump.path(e)[:3] == ["Lobby", "Map", "AfkWorld"] and len(dump.path(e)) == 4]
            middle_x = side_of = (AFK_RUN[0] + AFK_RUN[1]) / 2
        else:
            riders = [e for e in dump.list if dump.path(e)[-2:] == ["PLAY", "Queue"]]
            riders = [folder for queue in riders for folder in dump.kids.get(queue["i"], [])]
            middle_x = (self.grown(MOUTH) + self.grown(END)) / 2
            side_of = (MOUTH + END) / 2
        pitch = self.k["AFK_PITCH" if self.is_afk else "PAD_PITCH"]
        out = []
        for pad in pads:
            cf, _ = self.now(pad)
            before = (pad["cf"][0], pad["cf"][2])
            if pitch is None:
                out.append((pad, cf))
                continue
            side_x = -1 if before[0] < side_of else 1
            x = middle_x + side_x * pitch / 2
            if self.is_afk:
                z = before[1]
            else:
                z = AXIS_Z + (-1 if before[1] < AXIS_Z else 1) * PAD_OUT
            dx, dz = x - cf[0], z - cf[2]
            self.move(pad, dx, dz)
            moved = 0
            for folder in riders:
                low, high = box_of(dump, folder)
                if abs((low[0] + high[0]) / 2 - before[0]) < 3 and abs((low[2] + high[2]) / 2 - before[1]) < 3:
                    for node in dump.under(folder):
                        if "cf" in node and "s" in node:
                            if self.is_afk:
                                self.move(node, dx, dz)
                            else:
                                now_cf, _ = self.now(node)
                                self.move(node, x - now_cf[0], z - now_cf[2])
                            moved += 1
            self.report.append(f"{pad['n']}: to ({x:.2f}, {z:.2f}), {moved} pieces with it")
            out.append((pad, self.now(pad)[0]))
        return out

    def blue_lines(self):
        """The middle ground's blue lines: the long ones out to BLUE_OUT, the short ones' ends with them."""
        dump = self.dump
        for entry in dump.list:
            if entry.get("Material") != "Neon" or dump.path(entry)[-2:] != ["floor", "Part"]:
                continue
            low, high = box(entry)
            for side in (-1, 1):
                old = AXIS_Z + side * 32.0
                new = AXIS_Z + side * BLUE_OUT
                cf, size = self.now(entry)
                cf, size = list(cf), list(size)
                if high[2] - low[2] < 1 and abs((low[2] + high[2]) / 2 - old) < 0.6 and high[0] - low[0] > 40:
                    cf[2] = new
                    self.sets[entry["i"]] = [cf, size]
                    self.counts["blue"] += 1
                elif high[0] - low[0] < 1 and high[2] - low[2] > 20:
                    end = low[2] if side < 0 else high[2]
                    if abs(end - (old + side * 0.3)) < 0.6:
                        other = high[2] if side < 0 else low[2]
                        far = new + side * 0.3
                        axis = next(k for k in range(3) if abs(abs(entry["cf"][3 + 6 + k]) - 1) < 2e-3)
                        cf[2] = (far + other) / 2
                        size[axis] = abs(far - other)
                        self.sets[entry["i"]] = [cf, size]
                        self.counts["blue"] += 1

    # ------------------------------------------------------------------ 3. the bays
    def part(self, parent, name, cf, size, color, **more):
        entry = {"n": name, "c": "Part", "parent": parent, "cf": cf, "s": size, "Color": [c / 255 for c in color]}
        entry.update({"Material": "SmoothPlastic", "Transparency": 0, "CanCollide": False, "Anchored": True})
        entry.update(more)
        self.new.append(entry)
        return entry

    def is_slab(self, path, size_y):
        return path[-2:] == ["floor", "Part"] and "PLAY" in path and abs(size_y - 0.9) < 0.01

    def cut(self, holes, y):
        """Every floor Part the holes pass through at height y, replaced by the rectangles round them."""
        dump = self.dump
        for entry in dump.list:
            if entry["c"] != "Part" or entry.get("Shape", "Block") != "Block" or "cf" not in entry:
                continue
            if entry["i"] in self.deletes or entry.get("Transparency", 0) >= 1:
                continue
            cf, size = self.now(entry)
            now = dict(entry, cf=cf, s=size)
            low, high = box(now)
            if low[1] > y + 0.02 or high[1] < y - 1.25 or high[1] - low[1] > 3:
                continue
            mine = [h for h in holes if h[0] < high[0] and h[1] > low[0] and h[2] < high[2] and h[3] > low[2]]
            if not mine:
                continue
            if x_axis(now) is None:
                self.report.append(f"CANNOT CUT (turned): {'.'.join(dump.path(entry))}")
                continue
            if entry.get("Material") == "Neon":
                self.report.append(f"a neon line crosses a hatch: {'.'.join(dump.path(entry))}")
            # Rows of holes share their z: bands across, then the strips between the holes of each band.
            rects = []
            zs = sorted({low[2], high[2], *(max(low[2], min(high[2], v)) for h in mine for v in (h[2], h[3]))})
            for z0, z1 in zip(zs, zs[1:]):
                if z1 - z0 < 1e-3:
                    continue
                inside = sorted(h for h in mine if h[2] < z1 - 1e-3 and h[3] > z0 + 1e-3)
                x = low[0]
                for h in inside:
                    if h[0] - x > 1e-3:
                        rects.append((x, min(h[0], high[0]), z0, z1))
                    x = max(x, h[1])
                if high[0] - x > 1e-3:
                    rects.append((x, high[0], z0, z1))
            self.deletes.add(entry["i"])
            self.cut_from[entry["i"]] = [list(cf), list(size)]
            self.sets.pop(entry["i"], None)
            textures = [c for c in dump.kids.get(entry["i"], []) if c["c"] == "Texture" and c.get("Face") in ("Top", "Bottom")]
            path = dump.path(entry)
            for x0, x1, z0, z1 in rects:
                if self.k["FILL"] and self.is_slab(path, size[1]):
                    z0 = next((to for edge, to in SLAB_EDGES.items() if abs(z0 - edge) < 0.01 and to < edge), z0)
                    z1 = next((to for edge, to in SLAB_EDGES.items() if abs(z1 - edge) < 0.01 and to > edge), z1)
                piece = {k: v for k, v in entry.items() if k not in ("i", "p", "cf", "s", "Size")}
                piece["sibling"] = entry["i"]
                # Its own turn kept: a turned plate's studs run its way.
                piece_cf = [(x0 + x1) / 2, (low[1] + high[1]) / 2, (z0 + z1) / 2, *cf[3:]]
                piece_size = [abs(v) for v in to_local(cf, [x1 - x0, high[1] - low[1], z1 - z0])]
                piece["cf"], piece["s"] = piece_cf, piece_size
                piece["textures"] = [
                    dict(t, OffsetStudsU=u, OffsetStudsV=v)
                    for t in textures
                    for u, v in [stud_offsets(t, cf, size, piece_cf, piece_size)]
                ]
                self.new.append(piece)
            self.counts["cut"] += 1
            self.report.append(f"cut: {'.'.join(path)} into {len(rects)}")

    def fill(self):
        """The base slab's uncut edge pieces on to the side walls (the cut ones are reached in `cut`)."""
        dump = self.dump
        for entry in dump.list:
            if entry["c"] != "Part" or "cf" not in entry or entry["i"] in self.deletes:
                continue
            cf, size = self.now(entry)
            if not self.is_slab(dump.path(entry), size[1]) or x_axis(dict(entry, cf=cf)) != 0:
                continue
            low, high = box(dict(entry, cf=cf, s=size))
            z0 = next((to for edge, to in SLAB_EDGES.items() if abs(low[2] - edge) < 0.01 and to < edge), low[2])
            z1 = next((to for edge, to in SLAB_EDGES.items() if abs(high[2] - edge) < 0.01 and to > edge), high[2])
            if (z0, z1) != (low[2], high[2]):
                cf, size = list(cf), list(size)
                cf[2], size[2] = (z0 + z1) / 2, z1 - z0
                self.sets[entry["i"]] = [cf, size]
                self.report.append(f"slab on to the walls: {'.'.join(dump.path(entry))}")

    def bays(self, pads):
        k = self.k
        hatch, rim, pitch = k["HATCH"], k["RIM"], k["POD_PITCH"]
        half = hatch / 2
        holes = []
        frames = []
        for pad, cf in pads:
            top = cf[1] + pad["s"][1] / 2
            y = top + POD_DROP
            # The pad's axes in the world (it is level): its x and its z.
            ax, az = (cf[3], cf[9]), (cf[5], cf[11])
            if abs(ax[0]) < 0.999:
                self.report.append(f"{pad['n']} is turned off the axes: its hatches are not cut square")
            pods = []
            for spot, along in enumerate((-0.5, 0.5, -1.5, 1.5), 1):
                px, pz = along * pitch, POD_BACK
                x = cf[0] + ax[0] * px + az[0] * pz
                z = cf[2] + ax[1] * px + az[1] * pz
                pods.append((spot, x, z))
                holes.append((x - half, x + half, z - half, z + half))
            frames.append((pad, cf, y, ax, az, pods))
        self.cut(holes, frames[0][2])
        if k["FILL"] and not self.is_afk:
            self.fill()

        for pad, cf, y, ax, az, pods in frames:
            bay = pad["n"]
            row_z = pods[0][2]
            xs = sorted(p[1] for p in pods)
            left, right = xs[0] - half, xs[-1] + half
            self.report.append(f"{bay}: hatches x {left - rim:.2f} to {right + rim:.2f}, z {row_z - half:.2f} to {row_z + half:.2f}")
            flat = [1, 0, 0, 0, 1, 0, 0, 0, 1]
            # The pod's frame: its door (-Z) toward the pad's front.
            turn = [-az[1], 0, -az[0], 0, 1, 0, az[0], 0, -az[1]]
            # The rim: a line along the front and the back of the row, one across at every hole's side, the long
            # ones ending on the outer edge of the end ones (a square corner).
            line_y = y + 0.03
            for side in (-1, 1):
                self.part(
                    bay, "Rim", [(left + right) / 2, line_y, row_z + side * (half + rim / 2), *flat],
                    [right - left + rim + LINE, 0.06, LINE], GREEN, Material="Neon", CastShadow=False, CanQuery=False,
                )
                self.part(
                    bay, "Chute", [(left + right) / 2, y - 1 - CHUTE_DEEP / 2, row_z + side * (half + rim / 2), *flat],
                    [right - left + 2 * rim, CHUTE_DEEP, rim], GREYS["Dark"], studs=["Front", "Back"],
                )
            edges = [left - rim / 2] + [(a + b) / 2 for a, b in zip(xs, xs[1:])] + [right + rim / 2]
            for x in edges:
                self.part(
                    bay, "Rim", [x, line_y, row_z, *flat], [LINE, 0.06, hatch + rim - LINE], GREEN,
                    Material="Neon", CastShadow=False, CanQuery=False,
                )
                self.part(
                    bay, "Chute", [x, y - 1 - CHUTE_DEEP / 2, row_z, *flat], [rim, CHUTE_DEEP, hatch], GREYS["Dark"],
                    studs=["Left", "Right"],
                )
            for spot, x, z in pods:
                frame = [x, y, z, *turn]
                folder = f"{bay}/Hatch{spot}"
                # The two leaves close the whole hole, edge to edge.
                for name, side in (("LeafLeft", -1), ("LeafRight", 1)):
                    self.part(
                        folder, name, [x + side * half / 2, y - LEAF_THICK / 2, z, *flat],
                        [half, LEAF_THICK, hatch], GREYS["Deck"], CanCollide=True, studs=["Top", "Bottom"],
                    )
                wall = self.part(
                    bay, f"PodWall{spot}", [x, y + 5.5, z, *flat], [hatch + 0.2, 11, hatch + 0.2], GREYS["Dark"],
                    Transparency=1, CanCollide=True, CastShadow=False, CanQuery=False,
                )
                wall["preview"] = False
                self.new.append({"n": f"Pod{spot}", "c": "Pod", "parent": bay, "cf": frame})
            self.counts["bays"] += 1

    def run(self):
        self.counts = dict(resized=0, moved=0, models=0, blue=0, cut=0, bays=0)
        lobby = next(e for e in self.dump.list if e["n"] == "Lobby" and e["p"] == 0)
        if not self.is_afk:
            self.grow(lobby)
            if self.k["FIXES"]:
                self.snap()
            self.blue_lines()
        self.bays(self.pads())
        if self.k["FIXES"] and not self.is_afk:
            self.join_lines()
            self.close_slits()
            self.arrow_strips()
            if self.k.get("ROUTE"):
                self.sill_lane()
                self.kept_edits()
            if self.k.get("LEVEL"):
                self.level_porch()
        self.report.append(str(self.counts))


def preview(plan, out):
    dump = plan.dump
    kept, renumber = [], {}
    lobby_index = next(e["i"] for e in dump.list if e["n"] == "Lobby" and e["p"] == 0)
    dead = set()
    for index in plan.deletes:
        dead.update(node["i"] for node in dump.under(dump.list[index - 1]))
    for entry in dump.list:
        if entry["i"] in dead:
            continue
        copy = {k: v for k, v in entry.items() if k != "i"}
        found = plan.sets.get(entry["i"])
        if found:
            # the dump keeps the size twice, and place.luau sets `Size` after `s`
            copy["cf"], copy["s"] = found
            copy["Size"] = found[1]
        kept.append(copy)
        renumber[entry["i"]] = len(kept)
    for copy in kept:
        copy["p"] = renumber.get(copy["p"], 0)
    for entry in plan.new:
        if entry.get("preview") is False:
            continue
        copy = {k: v for k, v in entry.items() if k not in ("parent", "sibling", "textures", "studs", "preview", "Size")}
        copy["p"] = renumber[lobby_index]
        if entry["c"] == "Pod":
            cf = list(entry["cf"])
            cf[1] += 5.2
            copy.update(c="Part", cf=cf, s=[8.4, 10.4, 8.4], Color=[0.16, 0.2, 0.33], Material="SmoothPlastic")
            copy.update(Transparency=0, Anchored=True, CanCollide=False)
        kept.append(copy)
        index = len(kept)
        if "sibling" in entry:
            # The cut piece keeps the part's other faces' textures.
            for texture in dump.kids.get(entry["sibling"], []):
                if texture["c"] == "Texture" and texture.get("Face") not in ("Top", "Bottom"):
                    kept.append({k: v for k, v in texture.items() if k != "i"} | {"p": index})
        for texture in entry.get("textures") or []:
            kept.append({k: v for k, v in texture.items() if k != "i"} | {"p": index})
        for face in entry.get("studs") or []:
            kept.append({"n": "Stud", "c": "Texture", "p": index, "Face": face, "Texture": STUD, "StudsPerTileU": 2,
                         "StudsPerTileV": 2, "Transparency": 0, "Color3": [1, 1, 1], "OffsetStudsU": 0, "OffsetStudsV": 0})
    json.dump({"place": dump.place, "list": kept}, open(os.path.join(out, "preview.json"), "w"))


PREAMBLE = """
local lobby = workspace:WaitForChild("Lobby")
local byPath = {}
local function index(root, path)
  for _, child in root:GetChildren() do
    local here = path .. "." .. child.Name
    if child:IsA("BasePart") then
      local list = byPath[here]
      if not list then list = {} byPath[here] = list end
      table.insert(list, child)
    end
    index(child, here)
  end
end
index(lobby, "Lobby")
local function find(path, x, y, z)
  local at = Vector3.new(x, y, z)
  local best, bestDistance = nil, math.huge
  for _, part in byPath[path] or {} do
    local distance = (part.Position - at).Magnitude
    if distance < bestDistance then best, bestDistance = part, distance end
  end
  assert(best and bestDistance < 0.05, "not where the dump has it (the plan is for another state of the place): " .. path)
  return best
end
local STUD = "%s"
local function studs(part, faces, offsets)
  for _, face in faces do
    local texture = Instance.new("Texture")
    texture.Name = "Stud" texture.Texture = STUD texture.Face = Enum.NormalId[face]
    texture.StudsPerTileU = 2 texture.StudsPerTileV = 2
    if offsets then texture.OffsetStudsU = offsets[1] texture.OffsetStudsV = offsets[2] end
    texture.Parent = part
  end
end
local function bare(part)
  for _, child in part:GetChildren() do
    if child:IsA("Texture") and (child.Face == Enum.NormalId.Top or child.Face == Enum.NormalId.Bottom) then child:Destroy() end
  end
end
""" % STUD


def number(value):
    return f"{value:.4f}".rstrip("0").rstrip(".")


def numbers(values):
    return ", ".join(number(v) for v in values)


def luau(plan, out, before=None):
    """The Luau that builds `plan` into a place as the dump has it, or, given `before`, into a place `before` was
    built into: every part `before` cut is put back whole first (a clone of one of its pieces, its own studs)."""
    dump = plan.dump
    lines = [PREAMBLE, "local found = {}", "local pieces = {}"]
    touched = set(plan.sets) | plan.deletes | {e["sibling"] for e in plan.new if "sibling" in e} | set(plan.arrows)
    olds = []
    if before:
        touched |= set(before.sets) | before.deletes
        olds = [e for e in before.new if "sibling" in e]
        for number_, piece in enumerate(olds, 1):
            path = ".".join(dump.path(dump.list[piece["sibling"] - 1]))
            lines.append(f'pieces[{number_}] = find("{path}", {numbers(piece["cf"][:3])})')
    for index in sorted(touched):
        if before and index in before.deletes:
            continue
        entry = dump.list[index - 1]
        at = plan.found_at.get(index) or (before.where(index)[0] if before else entry["cf"])
        lines.append(f'found[{index}] = find("{".".join(dump.path(entry))}", {numbers(at[:3])})')
    lines.append("-- Every piece is found before any is changed.")

    if before:
        firsts = {}
        for number_, piece in enumerate(olds, 1):
            firsts.setdefault(piece["sibling"], number_)
        for index, number_ in sorted(firsts.items()):
            cf, size = before.cut_from[index]
            lines.append("do")
            lines.append(f"  local whole = pieces[{number_}]:Clone()")
            lines.append("  bare(whole)")
            lines.append(f"  whole.Size = Vector3.new({numbers(size)}) whole.CFrame = CFrame.new({numbers(cf)})")
            for texture in dump.kids.get(index, []):
                if texture["c"] == "Texture" and texture.get("Face") in ("Top", "Bottom"):
                    offsets = numbers([texture.get("OffsetStudsU", 0), texture.get("OffsetStudsV", 0)])
                    lines.append(f'  studs(whole, {{"{texture["Face"]}"}}, {{{offsets}}})')
            lines.append(f"  whole.Parent = pieces[{number_}].Parent")
            lines.append(f"  found[{index}] = whole")
            lines.append("end")
        lines.append("for _, piece in pieces do piece:Destroy() end")

    for index in sorted(touched - plan.deletes):
        entry = dump.list[index - 1]
        cf, size = plan.sets.get(index) or (entry["cf"], entry["s"])
        lines.append(f"found[{index}].Size = Vector3.new({numbers(size)}) found[{index}].CFrame = CFrame.new({numbers(cf)})")

    def at(attachment, spot):
        x, y = spot
        height = number(y) if y is not None else f"{attachment}.WorldPosition.Y"
        return f"{attachment}.WorldPosition = Vector3.new({number(x)}, {height}, {attachment}.WorldPosition.Z)"

    for index, what in sorted(plan.arrows.items()):
        lines.append(f"do local part = found[{index}] local beam = part:FindFirstChild('Beam')")
        lines.append("  local old = part:FindFirstChild('BeamSlope') if old then old:Destroy() end")
        lines.append("  for _, a in part:GetChildren() do if a.Name == 'SlopeFrom' or a.Name == 'SlopeTo' then a:Destroy() end end")
        if what.get("on") is False:
            lines.append("  beam.Enabled = false")
        else:
            lines.append("  beam.Enabled = true")
            if "a0" in what:
                lines.append("  local a = beam.Attachment0 " + at("a", what["a0"]))
            if "a1" in what:
                lines.append("  local a = beam.Attachment1 " + at("a", what["a1"]))
            if "width1" in what:
                lines.append(f"  beam.Width1 = {number(what['width1'])}")
            if "slope" in what:
                (x0, y0), (x1, y1) = what["slope"]
                lines.append("  local from, to = beam.Attachment0:Clone(), beam.Attachment1:Clone()")
                lines.append("  from.Name, to.Name = 'SlopeFrom', 'SlopeTo' from.Parent, to.Parent = part, part")
                lines.append("  " + at("from", (x0, y0)) + " " + at("to", (x1, y1)))
                lines.append("  local slope = beam:Clone() slope.Name = 'BeamSlope' slope.Attachment0, slope.Attachment1 = from, to slope.Parent = part")
        lines.append("end")

    lines.append("""
local old = lobby:FindFirstChild("DropBays")
if old then old:Destroy() end
local bays = Instance.new("Model")
bays.Name = "DropBays"
bays.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
local folders = {}
local function folderOf(path)
  local made = folders[path]
  if made then return made end
  local parent, name = bays, path
  local slash = string.find(path, "/", 1, true)
  if slash then parent, name = folderOf(string.sub(path, 1, slash - 1)), string.sub(path, slash + 1) end
  made = Instance.new("Model")
  made.Name = name
  made.Parent = parent
  folders[path] = made
  return made
end
local function new(parent, name, cf, size, color, material, transparency, collide, query, shadow)
  local part = Instance.new("Part")
  part.Name = name part.Anchored = true part.CanTouch = false
  part.TopSurface = Enum.SurfaceType.Smooth part.BottomSurface = Enum.SurfaceType.Smooth
  part.Size = size part.CFrame = cf part.Color = color part.Material = material part.Transparency = transparency
  part.CanCollide = collide part.CanQuery = query part.CastShadow = shadow
  part.Parent = parent
  return part
end
local template = game:GetService("ReplicatedStorage").Models.Events.DropPod
local LEG_FOLD = math.rad(144.496)
local function pod(parent, name, frame)
  local copy = template:Clone()
  copy.Name = name
  local toPod = template:GetPivot():Inverse()
  for _, part in copy:GetChildren() do
    if not part:IsA("BasePart") then continue end
    local placed = toPod * template[part.Name].CFrame
    if string.match(part.Name, "^Leg%d$") then
      local joint = part:FindFirstChild("Joint")
      local inPart = if joint then joint.CFrame else CFrame.identity
      placed = placed * inPart * CFrame.Angles(LEG_FOLD, 0, 0) * inPart:Inverse()
    end
    part.Anchored = true part.CanCollide = false part.CanQuery = false part.CanTouch = false
    part.CFrame = frame * placed
  end
  copy.WorldPivot = frame
  copy.Parent = parent
end
""")
    for entry in plan.new:
        cf = f"CFrame.new({numbers(entry['cf'])})"
        if entry["c"] == "Pod":
            lines.append(f'pod(folderOf("{entry["parent"]}"), "{entry["n"]}", {cf})')
            continue
        if "sibling" in entry:
            lines.append("do")
            lines.append(f"  local piece = found[{entry['sibling']}]:Clone()")
            lines.append("  bare(piece)")
            lines.append(f"  piece.Size = Vector3.new({numbers(entry['s'])}) piece.CFrame = {cf}")
            for texture in entry["textures"]:
                lines.append(f'  studs(piece, {{"{texture["Face"]}"}}, {{{number(texture["OffsetStudsU"])}, {number(texture["OffsetStudsV"])}}})')
            lines.append(f"  piece.Parent = found[{entry['sibling']}].Parent")
            lines.append("end")
            continue
        color = "Color3.fromRGB(%d, %d, %d)" % tuple(round(c * 255) for c in entry["Color"])
        made = (
            f'new(folderOf("{entry["parent"]}"), "{entry["n"]}", {cf}, Vector3.new({numbers(entry["s"])}), {color}, '
            f'Enum.Material.{entry["Material"]}, {number(entry["Transparency"])}, {str(entry["CanCollide"]).lower()}, '
            f'{str(entry.get("CanQuery", True)).lower()}, {str(entry.get("CastShadow", True)).lower()})'
        )
        if entry.get("studs"):
            faces = ", ".join(f'"{face}"' for face in entry["studs"])
            lines.append(f"studs({made}, {{{faces}}})")
        else:
            lines.append(made)
    for index in sorted(plan.deletes):
        # a part an earlier round already took out (no piece of it left to find) is not there to destroy
        lines.append(f"if found[{index}] then found[{index}]:Destroy() end")
    lines.append("bays.Parent = lobby")
    lines.append('return "done"')
    text = "\n".join(lines)
    open(os.path.join(out, "bays.luau"), "w").write(text)
    return len(text)


def main(argv):
    if len(argv) >= 3 and argv[0] in ("plan", "redo"):
        os.makedirs(argv[2], exist_ok=True)
        is_afk = "--afk" in argv
        plan = Plan(Dump(argv[1]), is_afk, ROUNDS[LATEST])
        plan.run()
        before = None
        if argv[0] == "redo":
            built = argv[argv.index("--from") + 1] if "--from" in argv else "ROUND_2"
            before = Plan(Dump(argv[1]), is_afk, ROUNDS[built])
            before.run()
        preview(plan, argv[2])
        size = luau(plan, argv[2], before)
        print("\n".join(plan.report))
        print(f"{len(plan.sets)} pieces set, {len(plan.deletes)} replaced, {len(plan.new)} made; bays.luau is {size} characters")
        return
    if len(argv) >= 2 and argv[0] == "push":
        from studio_mcp import PLACES, Studio

        studio = Studio(PLACES[argv[2] if len(argv) > 2 else "lobby"])
        if studio.mode() != "Edit":
            raise SystemExit("stop the playtest first: the bays are built in Edit")
        print(studio.luau(open(os.path.join(argv[1], "bays.luau")).read()))
        studio.close()
        return
    raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
