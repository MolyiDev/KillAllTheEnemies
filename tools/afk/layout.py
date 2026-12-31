"""The AFK world's map, as edits to a dump of the copy of the lobby's map it started from (Maps.md section 10).

    python3 tools/afk/layout.py research/afk/current.json research/afk        AfkWorld.json and AfkWorld.luau
    python3 tools/lobby/preview.py render research/afk/AfkWorld.json <out> --cameras ...    offline
    python3 tools/afk/build.py research/afk                           into the AFK place's Studio

It drops lobby pieces, moves or copies others (the lobby's own kit: benches, beds, lamps, letters) and adds a few
studded parts in the plaza's greys and neon, and invisible walls. What the range, the pads and the keeper need stays
where the code expects it (Architecture.md, "The AFK world"). Lit as the lobby is."""
import copy
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dumpmap import Dump

STUD = "rbxassetid://7447638591"
GREYS = {"dark": (0x3E, 0x40, 0x48), "mid": (0x4B, 0x4C, 0x56), "light": (0x5B, 0x5D, 0x69), "pale": (0x63, 0x66, 0x7A),
         "floor": (0x76, 0x7A, 0x93)}
NEON = {"blue": (0x59, 0x78, 0xCE), "green": (0x6D, 0xB6, 0x65), "cream": (0xB0, 0xAE, 0x92)}
# The alphabet pack the plaza's signs are lettered in (Maps.md section 8): id, mesh size.
LETTERS = {
    "A": 3265177951, "F": 3265177684, "K": 3265177402, "E": 3265180705, "R": 3265177028, "S": 3265176963,
    "T": 3265176909, "O": 3265177206, "L": 3265177358, "D": 3265177764, "P": 3265177142, "H": 3265177579,
}
LETTER_MESH = (0.6005, 0.6005, 0.05)


def rgb(color):
    return [round(c / 255, 4) for c in color]


# ---- CFrame maths on the dump's 12 numbers: position, then the rotation row by row.

def compose(a, b):
    ax, ay, az, *ar = a
    bx, by, bz, *br = b
    rot = [sum(ar[r * 3 + k] * br[k * 3 + c] for k in range(3)) for r in range(3) for c in range(3)]
    pos = [a[i] + sum(ar[i * 3 + k] * [bx, by, bz][k] for k in range(3)) for i in range(3)]
    return [round(v, 4) for v in pos + rot]


def place(x, y, z, yaw=0.0):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return [x, y, z, c, 0, s, 0, 1, 0, -s, 0, c]


def shift(dx, dy, dz, yaw=0.0, pivot=(0, 0, 0)):
    """Turns by `yaw` about `pivot`, then moves by (dx, dy, dz)."""
    px, py, pz = pivot
    return compose(place(px + dx, py + dy, pz + dz, yaw), place(-px, -py, -pz))


class Layout:
    def __init__(self, dump):
        self.dump = dump
        self.list = copy.deepcopy(dump.list)
        self.dropped = set()
        # For the Studio build (luau()): every move in order, and each copy's new root with its source and transform.
        self.moves = []
        self.copies = {}
        # Dump pieces given a new parent (a new folder of the layout's): index -> that folder's index.
        self.reparents = {}

    def matches(self, dotted, which=None):
        found = self.dump.find(dotted)
        if not found:
            raise SystemExit(f"nothing at {dotted}")
        return found if which is None else [found[i] for i in which]

    def drop(self, dotted, which=None):
        for index in self.matches(dotted, which):
            self.dropped.update(self.dump.subtree(index))

    def move(self, dotted, transform, which=None):
        for index in self.matches(dotted, which):
            self.moves.append((index, transform))
            for i in self.dump.subtree(index):
                entry = self.list[i - 1]
                if "cf" in entry:
                    entry["cf"] = compose(transform, entry["cf"])

    def copy(self, dotted, transform, parent_index, which=0):
        """A copy of the piece at `dotted` (its `which`th match), moved by `transform`, under `parent_index`."""
        root = self.matches(dotted, [which])[0]
        order = []

        def walk(index):
            order.append(index)
            for child in self.dump.children.get(index, []):
                walk(child)

        walk(root)
        remap = {}
        for index in order:
            entry = copy.deepcopy(self.dump.list[index - 1])
            entry["p"] = parent_index if index == root else remap[entry["p"]]
            if "cf" in entry:
                entry["cf"] = compose(transform, entry["cf"])
            self.list.append(entry)
            remap[index] = len(self.list)
        self.copies[remap[root]] = (root, transform, set(remap.values()))
        return remap[root]

    def folder(self, name, parent_index, class_name="Model"):
        self.list.append({"n": name, "c": class_name, "p": parent_index})
        return len(self.list)

    def part(self, name, parent_index, size, cf, color, material="Plastic", stud=True, collide=True, shadow=True):
        self.list.append({
            "n": name, "c": "Part", "p": parent_index, "cf": cf, "s": list(size), "Size": list(size),
            "Color": rgb(color), "Material": material, "Anchored": True, "CanCollide": collide, "CanQuery": collide,
            "CanTouch": collide, "CastShadow": shadow, "Transparency": 0, "Shape": "Block", "Reflectance": 0,
        })
        index = len(self.list)
        if stud and material != "Neon":
            tile = 1 if min(size) < 1.5 and max(size) < 6 else 2
            for face in ("Top", "Bottom", "Front", "Back", "Left", "Right"):
                self.list.append({"n": "Stud", "c": "Texture", "p": index, "Face": face, "Texture": STUD,
                                  "StudsPerTileU": tile, "StudsPerTileV": tile, "Color3": [1, 1, 1],
                                  "Transparency": 0, "OffsetStudsU": 0, "OffsetStudsV": 0})
        return index

    def letter(self, char, parent_index, height, cf, color=NEON["blue"]):
        scale = height / LETTER_MESH[1]
        size = [round(LETTER_MESH[0] * scale, 4), round(height, 4), round(max(LETTER_MESH[2] * scale, 0.5), 4)]
        self.list.append({
            "n": char, "c": "MeshPart", "p": parent_index, "cf": cf, "s": size, "Size": size,
            "ms": list(LETTER_MESH), "MeshId": f"rbxassetid://{LETTERS[char]}", "TextureID": "",
            "Color": rgb(color), "Material": "Neon", "Anchored": True, "CanCollide": False, "CanQuery": False,
            "CanTouch": False, "CastShadow": False, "Transparency": 0,
        })
        return len(self.list)

    def word(self, text, parent_index, height, middle, yaw, pitch_share=1.17, color=NEON["blue"]):
        """Letters `height` tall centred on `middle`, turned by `yaw` (0: their faces look -Z, read from there)."""
        pitch = height * pitch_share
        start = -pitch * (len(text) - 1) / 2
        for i, char in enumerate(text):
            offset = start + pitch * i
            # A letter turned by `yaw` reads along its own -X (the LEADERBOARDS sign: yaw 180, read along +X).
            cf = compose(place(middle[0], middle[1], middle[2], yaw), place(-offset, 0, 0))
            self.letter(char, parent_index, height, cf, color)

    def index_of(self, dotted):
        return self.matches(dotted, [0])[0]

    def move_index(self, index, transform):
        """Moves one dump piece (its subtree) by `transform`."""
        self.moves.append((index, transform))
        for i in self.dump.subtree(index):
            entry = self.list[i - 1]
            if "cf" in entry:
                entry["cf"] = compose(transform, entry["cf"])

    def write(self, path, place_id):
        """Every entry left, parents first as they were, its parent's index renumbered; a reparented piece goes after
        everything, under its new parent."""
        kept, moved = [], {}
        later = set()
        for root in self.reparents:
            later |= set(self.dump.subtree(root))

        def keep(index, parent):
            kept.append(dict(self.list[index - 1], p=parent))
            moved[index] = len(kept)

        for index, entry in enumerate(self.list, 1):
            if index in self.dropped or index in later:
                continue
            if entry["p"] and entry["p"] not in moved:
                continue
            keep(index, moved.get(entry["p"], 0))
        for root, parent in self.reparents.items():
            for index in sorted(self.dump.subtree(root)):
                keep(index, moved[parent] if index == root else moved[self.list[index - 1]["p"]])
        json.dump({"place": place_id, "list": kept}, open(path, "w"))
        return len(kept)


    def _address(self, index):
        """A dump piece as Studio can find it whatever order it lists children in: its names from the copy's root, and
        the middle of its box, which picks between same-named siblings."""
        names = []
        current = index
        while self.dump.list[current - 1]["p"]:
            names.append(self.dump.list[current - 1]["n"])
            current = self.dump.list[current - 1]["p"]
        names.reverse()
        low, high = self.dump.box(index)
        at = "nil" if low[0] == math.inf else "Vector3.new(%s)" % ", ".join(str(round((low[k] + high[k]) / 2, 3)) for k in range(3))
        return "{%s}, %s" % (", ".join(json.dumps(n) for n in names), at)

    def luau(self, lobby_count):
        """Luau that makes this layout in Studio from a copy of the place's Workspace.Lobby and returns it. A piece of
        the dump is found by its path and place (Studio lists some children in another order than the playtest the dump
        came from: found by number, every piece past the first difference was its neighbour). Lighting is the
        caller's."""
        lines = [
            "local AssetService = game:GetService('AssetService')",
            "local source = ...",
            "local clone = source:Clone()",
            "local function middle(x) if x:IsA('BasePart') then return x.Position end "
            "if x:IsA('Model') then return (x:GetBoundingBox()).Position end return nil end",
            "local function find(root, names, at)",
            "  local found = { root }",
            "  for _, name in names do",
            "    local next = {}",
            "    for _, x in found do for _, child in x:GetChildren() do if child.Name == name then table.insert(next, child) end end end",
            "    found = next",
            "  end",
            "  assert(#found > 0, 'not in the place: ' .. table.concat(names, '.'))",
            "  if #found == 1 or not at then return found[1] end",
            "  local best, bestDistance = nil, math.huge",
            "  for _, x in found do local m = middle(x) if m and (m - at).Magnitude < bestDistance then best, bestDistance = x, (m - at).Magnitude end end",
            "  assert(bestDistance < 0.5, 'no piece where the dump has it: ' .. table.concat(names, '.'))",
            "  return best",
            "end",
            "local made, original = {}, {}",
        ]
        lines.append("local function turn(root, cf) local parts = root:GetDescendants() table.insert(parts, root) "
                     "for _, part in parts do if part:IsA('BasePart') then part.CFrame = cf * part.CFrame end end end")
        dropped_roots = []
        for index in sorted(self.dropped):
            if index > lobby_count:
                continue
            parent = self.dump.list[index - 1]["p"]
            if parent and parent in self.dropped:
                continue
            dropped_roots.append(index)
        covered = set()
        for root, (_, _, members) in self.copies.items():
            covered |= members - {root}
        # Every piece found before anything changes.
        wanted = {index for index, _ in self.moves} | set(dropped_roots) | set(self.reparents)
        for index in range(len(self.dump.list) + 1, len(self.list) + 1):
            if index in covered:
                continue
            parent = self.list[index - 1]["p"]
            if parent <= len(self.dump.list):
                wanted.add(parent)
        for index in sorted(wanted):
            lines.append(f"made[{index}] = find(clone, {self._address(index)})")
        for source_index, _, _ in self.copies.values():
            lines.append(f"original[{source_index}] = find(source, {self._address(source_index)})")
        for index, transform in self.moves:
            lines.append(f"turn(made[{index}], CFrame.new({', '.join(map(str, transform))}))")
        for index in range(len(self.dump.list) + 1, len(self.list) + 1):
            if index in covered:
                continue
            entry = self.list[index - 1]
            parent = f"made[{entry['p']}]"
            if index in self.copies:
                source_index, transform, _ = self.copies[index]
                lines.append(f"do local c = original[{source_index}]:Clone() turn(c, CFrame.new({', '.join(map(str, transform))}))"
                             f" c.Parent = {parent} made[{index}] = c end")
                continue
            lines.append(self._create(index, entry, parent))
        for index, parent in self.reparents.items():
            lines.append(f"made[{index}].Parent = made[{parent}]")
            if self.dump.list[index - 1]["c"] == "Model":
                # Every client holds it whole, wherever its player is: its client moves it.
                lines.append(f"made[{index}].ModelStreamingMode = Enum.ModelStreamingMode.Persistent")
        for index in dropped_roots:
            lines.append(f"made[{index}]:Destroy()")
        lines.append("return clone")
        return "\n".join(lines)

    def _create(self, index, entry, parent):
        cls = entry["c"]
        if cls == "MeshPart":
            head = f"local x = AssetService:CreateMeshPartAsync(Content.fromUri({json.dumps(entry['MeshId'])}))"
        else:
            head = f"local x = Instance.new({json.dumps(cls)})"
        props = [f"x.Name = {json.dumps(entry['n'])}"]
        if "s" in entry:
            props.append(f"x.Size = Vector3.new({', '.join(map(str, entry['s']))})")
        if "cf" in entry:
            props.append(f"x.CFrame = CFrame.new({', '.join(map(str, entry['cf']))})")
        for key in ("Anchored", "CanCollide", "CanQuery", "CanTouch", "CastShadow"):
            if key in entry:
                props.append(f"x.{key} = {str(entry[key]).lower()}")
        for key in ("Transparency", "StudsPerTileU", "StudsPerTileV"):
            if key in entry:
                props.append(f"x.{key} = {entry[key]}")
        if "Color" in entry:
            props.append(f"x.Color = Color3.new({', '.join(map(str, entry['Color']))})")
        if "Material" in entry:
            props.append(f"x.Material = Enum.Material.{entry['Material']}")
        if "Face" in entry:
            props.append(f"x.Face = Enum.NormalId.{entry['Face']}")
        if cls == "Texture":
            props.append(f"x.Texture = {json.dumps(entry['Texture'])}")
        return f"do {head} {' '.join(props)} x.Parent = {parent} made[{index}] = x end"


# ---- The pieces.

# The plaza's floor arrows, by where each points: their parts' places in the dump.
ARROWS = {"Range": (-47.6, -9.8), "Shop": (-71.2, 7.3), "Leaderboards": (-65.1, -35.1), "Play": (-89.7, -16.2)}


def drop_arrows(layout, *names):
    """The plaza's arrow strips to buildings that are gone."""
    for index in layout.dump.find("Lobby.Map.Floor.Arrows"):
        x, z = layout.dump.list[index - 1]["cf"][0], layout.dump.list[index - 1]["cf"][2]
        for name in names:
            if abs(x - ARROWS[name][0]) < 1 and abs(z - ARROWS[name][1]) < 1:
                layout.dropped.update(layout.dump.subtree(index))


def bench_row(layout, parent, x0, x1, z, yaw, spacing=12):
    count = int((x1 - x0) // spacing) + 1
    for i in range(count):
        x = x0 + i * spacing
        # The lobby's bench stands along Z at x -89, z -73.5; turned to lie along X here.
        layout.copy("Lobby.Map.Buildings.LEADERBOARDS.extra.bench", shift(x + 89, 0, z + 73.5, yaw, (-89, 1, -73.5)),
                    parent)


def beds(layout, parent, points, which="Lobby.Map.Buildings.LEADERBOARDS.extra.plantbed2"):
    for x, z in points:
        layout.copy(which, shift(x + 46.5, 0, z + 64.5, 0, (-46.5, 1, -64.5)), parent)


def standing_word(layout, parent, text, height, middle, yaw):
    """Letters stood on a dark studded plinth, the kind a player stands in front of for a picture."""
    width = height * 1.17 * len(text) + height * 0.4
    plinth = compose(place(middle[0], middle[1] + 1.5, middle[2], yaw), place(0, 0, 0))
    layout.part("Plinth", parent, (width, 3, height * 0.45), plinth, GREYS["dark"])
    # Its glowing top stops 0.05 inside the plinth's edge: past it, the glow ran over the edge (the user's, 2026-12-14),
    # and flush, its sides would fight the plinth's.
    layout.part("PlinthLine", parent, (width - 0.1, 0.25, height * 0.45 - 0.1),
                compose(place(middle[0], middle[1] + 2.9, middle[2], yaw), place(0, 0, 0)), NEON["blue"], "Neon",
                stud=False, collide=False, shadow=False)
    layout.word(text, parent, height, (middle[0], middle[1] + 3 + height / 2, middle[2]), yaw)


def kerb(layout, parent, low, high, gap=None):
    """A studded kerb round the rectangle `low`..`high` (x, z), one stud wide and 0.8 high on the 0.9 floor, a green
    line 0.6 wide and 0.1 high along the middle of its top, left open on its east side between gap[0] and gap[1] (z).
    The lines are laid along the kerb's middle, corner to corner: the long sides' run past each corner by half a line,
    the short sides' stop at their edge, so they meet with no gap and no two lines in one place (each line laid along
    its own piece of kerb stopped half a stud short of the next: the user's, 2026-12-06)."""
    (x0, z0), (x1, z1) = low, high
    y, height = 0.9, 0.8
    pieces = [((x0 - 1, z0 - 1), (x1 + 1, z0)), ((x0 - 1, z1), (x1 + 1, z1 + 1)), ((x0 - 1, z0), (x0, z1))]
    if gap:
        pieces += [((x1, z0), (x1 + 1, gap[0])), ((x1, gap[1]), (x1 + 1, z1))]
    else:
        pieces.append(((x1, z0), (x1 + 1, z1)))
    for (a, b), (c, d) in pieces:
        layout.part("Kerb", parent, (c - a, height, d - b), place((a + c) / 2, y + height / 2, (b + d) / 2),
                    GREYS["light"])

    half = 0.3
    top = y + height + 0.05
    west, east, south, north = x0 - 0.5, x1 + 0.5, z0 - 0.5, z1 + 0.5
    runs = [("x", south, west - half, east + half), ("x", north, west - half, east + half),
            ("z", west, south + half, north - half)]
    if gap:
        runs += [("z", east, south + half, gap[0]), ("z", east, gap[1], north - half)]
    else:
        runs.append(("z", east, south + half, north - half))
    for axis, at, start, finish in runs:
        length = finish - start
        middle = (start + finish) / 2
        size, where = ((length, 0.1, 0.6), (middle, top, at)) if axis == "x" else ((0.6, 0.1, length), (at, top, middle))
        layout.part("KerbLine", parent, size, place(*where), NEON["green"], "Neon", stud=False, collide=False,
                    shadow=False)


def blocker(layout, parent, low, high):
    """An invisible wall from `low` to `high` (Maps.md section 1: Transparency 1, so only bodies meet it)."""
    size = [high[k] - low[k] for k in range(3)]
    middle = [(high[k] + low[k]) / 2 for k in range(3)]
    index = layout.part("Blocker", parent, size, place(*middle), GREYS["dark"], stud=False, shadow=False)
    layout.list[index - 1].update(Transparency=1, CanQuery=False, CanTouch=False)


def overlaps(a, b, margin=0.5):
    return all(a[0][k] - margin < b[1][k] and b[0][k] - margin < a[1][k] for k in range(3))


def moved_box(box, offset):
    return [box[0][k] + offset[k] for k in range(3)], [box[1][k] + offset[k] for k in range(3)]


def part_box(entry):
    """A part's world box from its CFrame and size."""
    cf, size = entry["cf"], entry["s"]
    rot = cf[3:]
    half = [abs(rot[r * 3]) * size[0] / 2 + abs(rot[r * 3 + 1]) * size[1] / 2 + abs(rot[r * 3 + 2]) * size[2] / 2
            for r in range(3)]
    return [cf[k] - half[k] for k in range(3)], [cf[k] + half[k] for k in range(3)]


def standing(layout):
    """Every kept part as (index, box, is it solid: seen or collided), and each kept entry's children."""
    children, kept = {}, set()
    for index, entry in enumerate(layout.list, 1):
        if index in layout.dropped or (entry["p"] and entry["p"] not in kept):
            continue
        kept.add(index)
        children.setdefault(entry["p"], []).append(index)
    parts = []
    for index in kept:
        entry = layout.list[index - 1]
        if "cf" in entry and "s" in entry:
            solid = entry.get("Transparency", 0) < 1 or entry.get("CanCollide", False)
            parts.append((index, part_box(entry), solid))
    return parts, children


def subtree_of(children, index):
    out, stack = set(), [index]
    while stack:
        current = stack.pop()
        out.add(current)
        stack.extend(children.get(current, []))
    return out


def box_of(layout, members):
    low, high = [math.inf] * 3, [-math.inf] * 3
    for index in members:
        entry = layout.list[index - 1]
        if "cf" in entry and "s" in entry:
            a, b = part_box(entry)
            low = [min(low[k], a[k]) for k in range(3)]
            high = [max(high[k], b[k]) for k in range(3)]
    return low, high


# The lobby's dressing: what sat on or hung off something. With what held it gone it floats.
DRESSING = ("Lobby.Map.Scenery.Decorations.PlantBeds", "Lobby.Map.Scenery.Decorations.Plants",
            "Lobby.Map.Scenery.Decorations.Waterfalls", "Lobby.Map.Lighting.Lamps", "Lobby.Map.Lighting")


def drop_floating(layout, floating):
    """Drops every piece of dressing touching no part outside the dressing (a wall lamp whose wall came down), and a bed
    without floor under every corner, but for a bed touching nothing at all: that one floats (the user's: lifted by a
    force under it, AfkController/Levitation), put in `floating` (a folder's index). Returns what went, by path."""
    parts, children = standing(layout)
    dressing_roots = set()
    for folder in DRESSING:
        for index in layout.dump.children.get(layout.index_of(folder), []):
            if layout.list[index - 1]["c"] in ("Model", "Part", "MeshPart") and index not in layout.dropped:
                dressing_roots.add(index)
    in_dressing = set()
    for root in dressing_roots:
        in_dressing |= subtree_of(children, root)
    supports = [(index, box) for index, box, solid in parts if solid and index not in in_dressing]
    beds_folder = layout.index_of("Lobby.Map.Scenery.Decorations.PlantBeds")
    gone = []
    for root in sorted(dressing_roots):
        box = box_of(layout, subtree_of(children, root))
        if box[0][0] == math.inf:
            continue
        if layout.list[root - 1]["p"] == beds_folder:
            # A bed stands on floor under every corner: touching a block's side, or over its edge, is not standing.
            low, high = box
            corners = [(x, z) for x in (low[0] + 1, high[0] - 1) for z in (low[2] + 1, high[2] - 1)]
            held = all(any(other[0][0] <= x <= other[1][0] and other[0][2] <= z <= other[1][2]
                           and abs(other[1][1] - low[1]) < 0.6 for _, other in supports) for x, z in corners)
        else:
            held = any(overlaps(box, other, 0.3) for _, other in supports)
        if held:
            continue
        if layout.list[root - 1]["p"] == beds_folder and not any(overlaps(box, other, 0.3) for _, other in supports):
            layout.reparents[root] = floating
            continue
        layout.dropped.update(layout.dump.subtree(root))
        gone.append(layout.dump.path(root))
    return gone


def crowded_lamps(layout, apart=12.0):
    """Every pair of kept lamps (the lobby's and the layout's) standing closer than `apart` studs across the floor."""
    parts, children = standing(layout)
    kept = {index for index, _, _ in parts}
    lamps_at = []
    for index, entry in enumerate(layout.list, 1):
        if entry["n"] in ("lamp", "lamp2") and entry["c"] == "Model" and any(i in kept for i in subtree_of(children, index)):
            low, high = box_of(layout, subtree_of(children, index))
            lamps_at.append((index, ((low[0] + high[0]) / 2, (low[2] + high[2]) / 2)))
    found = []
    for a in range(len(lamps_at)):
        for b in range(a + 1, len(lamps_at)):
            (_, pa), (_, pb) = lamps_at[a], lamps_at[b]
            if math.dist(pa, pb) < apart:
                found.append(([round(v) for v in pa], [round(v) for v in pb]))
    return found


def holes(layout, step=2.0):
    """Points on a `step` grid inside the walls (BOUNDS) with no collidable part under them: a hole to fall through."""
    parts, _ = standing(layout)
    floors = [box for index, box, _ in parts
              if layout.list[index - 1].get("CanCollide") and layout.list[index - 1]["n"] != "Blocker"]
    found = []
    x = BOUNDS["West"] + 1
    while x < BOUNDS["East"]:
        z = BOUNDS["South"] + 1
        while z < BOUNDS["North"]:
            if not any(b[0][0] <= x <= b[1][0] and b[0][2] <= z <= b[1][2] and -2 < b[1][1] < 60 for b in floors):
                found.append((x, z))
            z += step
        x += step
    return found


# What may stand touching nothing: the lobby's floating pillars (scenery, as designed) and the lifted beds.
LOOSE_ALLOWED = ("Lobby.Map.Scenery.Pillars", "Lobby.Map.AfkWorld.Floating")


def loose(layout):
    """Every top-level piece of the map over the floor (its bottom 1.5 or more up) that touches nothing solid."""
    parts, children = standing(layout)
    kept = {index for index, _, _ in parts}
    solid = [(index, box) for index, box, is_solid in parts
             if is_solid and layout.list[index - 1]["n"] != "Blocker"]
    folders = ("Lobby.Map.Floor", "Lobby.Map.Scenery.Decorations.PlantBeds", "Lobby.Map.Scenery.Decorations.Plants",
               "Lobby.Map.Scenery.Decorations.Waterfalls", "Lobby.Map.Lighting.Lamps", "Lobby.Map.Lighting",
               "Lobby.Map.Extra", "Lobby.Map.Range", "Lobby.Pads")
    roots = []
    for folder in folders:
        roots += [i for i in layout.dump.children.get(layout.index_of(folder), []) if i not in layout.dropped]
    roots += [i for i, e in enumerate(layout.list, 1) if e["n"] not in ("Floating", "Blockers")
              and e["p"] == layout_holder(layout)]
    found = []
    for root in roots:
        if layout.list[root - 1]["c"] not in ("Model", "Part", "MeshPart", "SpawnLocation") or root in layout.reparents:
            continue
        members = subtree_of(children, root)
        if not members & kept:
            continue
        low, high = box_of(layout, members)
        if low[0] == math.inf or low[1] < 1.5:
            continue
        if not any(overlaps((low, high), box, 0.3) for index, box in solid if index not in members):
            found.append((layout.list[root - 1]["n"], [round(v) for v in low]))
    return found


def layout_holder(layout):
    """The layout's own folder (Lobby.Map.AfkWorld), or 0 before it is made."""
    for index, entry in enumerate(layout.list, 1):
        if entry["n"] == "AfkWorld" and entry["c"] == "Folder" and index > len(layout.dump.list):
            return index
    return 0


def sunk(layout, roots, ignore):
    """The pieces among `roots` that stand inside something solid (more than a touch), but for the floor under them and
    the parts in `ignore`: (path, what it is in)."""
    parts, children = standing(layout)
    found = []
    for root in roots:
        members = subtree_of(children, root)
        low, high = box_of(layout, members)
        for index, box, solid in parts:
            if not solid or index in members or index in ignore:
                continue
            if layout.list[index - 1].get("CanCollide") is False:
                continue
            if box[1][1] <= low[1] + 0.35:
                continue
            if overlaps((low, high), box, -0.25):
                found.append((layout.list[root - 1]["n"], layout.list[index - 1]["n"], [round(v) for v in low]))
                break
    return found


# ---- The AFK world.

# Where the pads go (pure moves of the PLAY hall's, down onto the plaza floor): 3 and 4 open onto the plaza from +Z,
# 1 and 2 from -Z, each row's front 35.5 off the plaza's axis (z -13), its rails' back clear of the floating pillars.
NORTH = (186, -8, 9.5)
SOUTH = (186, -8, -8.5)
# The play area's walls, flush with the floor's own edges (a gap between floor and wall is a slot to fall down and slide
# under it: the first walls stood 2 studs out and a body did), from far under the floor to far over every roof.
BOUNDS = {"West": -167, "East": -20, "North": 68, "South": -94, "Bottom": -100, "Top": 200}
# The range's front spans this much of the east side; the walls close the rest.
RANGE_FRONT_Z = (-59, 33)
# Its sign's face and doorway's head, its porch's front and two sides, and the back of the recess on each side of it.
SIGN_X, SIGN_HEAD, PORCH_X, PORCH_Z, RECESS_X = -22.9, 18, -19.3, (-49.1, 23.1), -7.6


def walls():
    """The invisible walls, each (low, high): what nobody leaves the map through (tools/lobby/escape.py afk --climb).
    tools/afk/blockers.py puts these alone into the place."""
    west, east, top, bottom = BOUNDS["West"], BOUNDS["East"], BOUNDS["Top"], BOUNDS["Bottom"]
    north, south = BOUNDS["North"], BOUNDS["South"]
    range_south, range_north = RANGE_FRONT_Z
    return [
        ((west - 2, bottom, south - 2), (west, top, north + 2)),
        ((west, bottom, north), (east, top, north + 2)),
        ((west, bottom, south - 2), (east, top, south)),
        ((east, bottom, range_north), (east + 2, top, north)),
        ((east, bottom, south), (east + 2, top, range_south)),
        # Over the range's front, from the head of its doorway up: flush with the sign, then along its two sides.
        ((SIGN_X, SIGN_HEAD, PORCH_Z[0]), (PORCH_X, top, PORCH_Z[1])),
        ((PORCH_X, SIGN_HEAD, PORCH_Z[1] - 1), (RECESS_X, top, PORCH_Z[1])),
        ((PORCH_X, SIGN_HEAD, PORCH_Z[0]), (RECESS_X, top, PORCH_Z[0] + 1)),
        # The recess on each side of it: its end, and its side, which led round behind the walls above.
        ((RECESS_X, bottom, PORCH_Z[1] - 1), (RECESS_X + 2, top, range_north + 2)),
        ((RECESS_X, bottom, range_south - 2), (RECESS_X + 2, top, PORCH_Z[0] + 1)),
        ((east + 2, bottom, range_north), (RECESS_X, top, range_north + 2)),
        ((east + 2, bottom, range_south - 2), (RECESS_X, top, range_south)),
        # The lid.
        ((west - 2, top, south - 2), (RECESS_X + 2, top + 2, north + 2)),
    ]


def hub(layout):
    """The PLAY hall comes down and the pads stand round the plaza where the SHOP and LEADERBOARDS stood, so a party
    forms among the players hanging out; the west end, where PLAY stood, is a garden with AFK in big letters. Nothing
    stands in a pad or its rails, and nobody gets out past the walls."""
    holder = layout.folder("AfkWorld", layout.index_of("Lobby.Map"), "Folder")
    layout.drop("Lobby.Map.Buildings.SHOP")
    layout.drop("Lobby.Map.Buildings.LEADERBOARDS")
    layout.drop("Lobby.Map.Buildings.PLAY")
    layout.drop("Lobby.Map.Floor.stairs")
    drop_arrows(layout, "Shop", "Leaderboards", "Play")
    # What stood on the PLAY deck or its front, now over nothing.
    for dotted in ("Lobby.Map.Scenery.Decorations.PlantBeds.plantbed", "Lobby.Map.Scenery.Decorations.PlantBeds.plantbed2",
                   "Lobby.Map.Lighting.Lamps.lamp", "Lobby.Map.Lighting.Part", "Lobby.Map.Scenery.Pillars.pillars"):
        for index in layout.dump.find(dotted):
            low, high = layout.dump.box(index)
            if high[0] < -150 or (low[1] > 7 and high[0] < -125):
                layout.dropped.update(layout.dump.subtree(index))
    for index in layout.dump.find("Lobby.Map.Floor.Part"):
        low, high = layout.dump.box(index)
        if low[1] > 7:
            layout.dropped.update(layout.dump.subtree(index))

    north, south = shift(*NORTH), shift(*SOUTH)
    kept = []
    for name, offset, transform in (("Pad3", NORTH, north), ("Pad4", NORTH, north), ("Pad1", SOUTH, south),
                                    ("Pad2", SOUTH, south)):
        layout.move(f"Lobby.Pads.{name}", transform)
        kept.append(moved_box(layout.dump.box(layout.index_of(f"Lobby.Pads.{name}")), offset))
    # The queue rails went with PLAY: copied back from the dump at the pads' new places.
    for queue, offset, transform in (("1", SOUTH, south), ("2", SOUTH, south), ("3", NORTH, north), ("4", NORTH, north)):
        dotted = f"Lobby.Map.Buildings.PLAY.Queue.{queue}"
        layout.copy(dotted, transform, holder)
        kept.append(moved_box(layout.dump.box(layout.index_of(dotted)), offset))
    # Anything of the lobby's left standing in a pad or its rails goes: the terrace blocks that flanked the side
    # buildings, the beds and wall lamps on them, the beds at the plaza's corners.
    for folder in ("Lobby.Map.Floor", "Lobby.Map.Scenery.Decorations.PlantBeds", "Lobby.Map.Scenery.Decorations.Plants",
                   "Lobby.Map.Lighting.Lamps", "Lobby.Map.Lighting", "Lobby.Map.Scenery.Pillars", "Lobby.Map.Extra"):
        parent = layout.index_of(folder)
        for index in layout.dump.children.get(parent, []):
            entry = layout.dump.list[index - 1]
            if entry["c"] not in ("Model", "Part", "MeshPart"):
                continue
            box = layout.dump.box(index)
            # The plaza's own floor slabs lie under the pads.
            if folder == "Lobby.Map.Floor" and box[1][1] < 1.6:
                continue
            if any(overlaps(box, other) for other in kept):
                layout.dropped.update(layout.dump.subtree(index))

    # The west garden fills the walk between the two terrace blocks (z -40 to 14, x -167 to -117): a lawn inside a
    # studded kerb with a green line along its top (the plaza's floor lines), open on the plaza's axis where the walk
    # comes in; the plinth at the far end; benches facing across the walk, beds and lamps in the corners, all clear.
    # Its kerb flush with the terrace blocks' faces (x -117, z -40 and 14).
    lawn_low, lawn_high = (-165, -39), (-118, 13)
    layout.part("Lawn", holder, (lawn_high[0] - lawn_low[0], 0.4, lawn_high[1] - lawn_low[1]),
                place((lawn_low[0] + lawn_high[0]) / 2, 1.1, (lawn_low[1] + lawn_high[1]) / 2), (70, 110, 60), "Grass",
                stud=False)
    kerb(layout, holder, lawn_low, lawn_high, gap=(-17, -9))
    first = len(layout.list) + 1
    standing_word(layout, holder, "AFK", 12, (-158, 1, -13), -90)
    for z in (-34, 8):
        bench_row(layout, holder, -140, -128, z, 0 if z > 0 else 180)
    beds(layout, holder, [(-162, -35), (-162, 9), (-150, -35), (-150, 9)])
    # No lamps of its own: the lobby's two stand at the garden's mouth by the terrace corners, and a pair beside them
    # read as one lamp doubled (the user's, 2026-12-06).
    placed = [index for index in range(first, len(layout.list) + 1) if layout.list[index - 1]["p"] == holder]

    # The tree bed that stood on the north-west terrace's corner hangs half off it now: back onto it, clear of the
    # pillar behind.
    for index in layout.dump.find("Lobby.Map.Scenery.Decorations.PlantBeds.plantbed"):
        low, high = layout.dump.box(index)
        if abs((low[0] + high[0]) / 2 + 120.5) < 1 and abs((low[2] + high[2]) / 2 - 56.5) < 1:
            layout.move_index(index, shift(-7, 0, -3))
    floating = layout.folder("Floating", holder, "Folder")
    for path in drop_floating(layout, floating):
        print("floating, dropped:", path)
    print(f"floating: {len(layout.reparents)} beds lifted")
    lawn = {index for index, entry in enumerate(layout.list, 1) if entry["n"] in ("Lawn", "Kerb", "KerbLine") and entry["p"] == holder}
    for a, b in crowded_lamps(layout):
        print(f"LAMPS TOO CLOSE: {a} and {b}")
    for name, inside, at in sunk(layout, placed, lawn):
        print(f"SUNK: {name} in {inside} at {at}")

    for x, z in holes(layout):
        print(f"HOLE in the floor at ({x}, {z})")
    for name, at in loose(layout):
        print(f"LOOSE: {name} at {at} touches nothing")

    folder = layout.folder("Blockers", holder, "Folder")
    for low, high in walls():
        blocker(layout, folder, low, high)


def main():
    source, out = sys.argv[1], sys.argv[2]
    dump = Dump(source)
    lobby_count = len(dump.subtree(dump.find("Lobby")[0]))
    layout = Layout(dump)
    hub(layout)
    count = layout.write(os.path.join(out, "AfkWorld.json"), dump.place)
    open(os.path.join(out, "AfkWorld.luau"), "w").write(layout.luau(lobby_count))
    print(f"{count} instances")


if __name__ == "__main__":
    main()
