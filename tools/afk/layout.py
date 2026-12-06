"""The AFK world's map, as edits to a dump of the copy of the lobby's map it started from (Maps.md section 10).

    python3 tools/afk/layout.py research/afk/current.json research/afk        AfkWorld.json and AfkWorld.luau
    python3 tools/lobby/preview.py render research/afk/AfkWorld.json <out> --cameras ...    offline
    python3 tools/afk/build_layouts.py research/afk                           into the AFK place's Studio

It drops lobby pieces, moves or copies others (the lobby's own kit: benches, beds, lamps, letters) and adds a few
studded parts in the plaza's greys and neon, and invisible walls. What the range, the pads and the keeper need stays
where the code expects it (CLAUDE.md, "The AFK world"). Lit as the lobby is."""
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

    def set(self, class_name, **values):
        for entry in self.list:
            if entry["c"] == class_name:
                entry.update(values)

    def index_of(self, dotted):
        return self.matches(dotted, [0])[0]

    def write(self, path, place_id):
        """Every entry left, parents first as they were, its parent's index renumbered."""
        kept, moved = [], {}
        for index, entry in enumerate(self.list, 1):
            if index in self.dropped:
                continue
            if entry["p"] and entry["p"] not in moved:
                continue
            kept.append(dict(entry, p=moved.get(entry["p"], 0)))
            moved[index] = len(kept)
        json.dump({"place": place_id, "list": kept}, open(path, "w"))
        return len(kept)


    def luau(self, lobby_count):
        """Luau that makes this layout in Studio from a copy of the place's Workspace.Lobby, numbered as the dump
        numbers it (tools/lobby/dump.luau's walk), and returns it. Lighting is the caller's."""
        lines = [
            "local AssetService = game:GetService('AssetService')",
            "local source = ...",
            "local clone = source:Clone()",
            "local function walk(instance, out) table.insert(out, instance) for _, child in instance:GetChildren() do walk(child, out) end end",
            "local made, original = {}, {}",
            "walk(clone, made)",
            "walk(source, original)",
            f"assert(#made == {lobby_count}, 'the place is not the dump: ' .. #made .. ' instances')",
        ]
        # Not 1: the root is the copy, kept under its own name in ServerStorage.
        for index in (2, lobby_count):
            lines.append(f"assert(made[{index}].Name == {json.dumps(self.dump.list[index - 1]['n'])}, 'not the dump at {index}')")
        lines.append("local function turn(root, cf) local parts = root:GetDescendants() table.insert(parts, root) "
                     "for _, part in parts do if part:IsA('BasePart') then part.CFrame = cf * part.CFrame end end end")
        for index, transform in self.moves:
            lines.append(f"turn(made[{index}], CFrame.new({', '.join(map(str, transform))}))")
        covered = set()
        for root, (_, _, members) in self.copies.items():
            covered |= members - {root}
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
        for index in sorted(self.dropped):
            if index > lobby_count:
                continue
            parent = self.dump.list[index - 1]["p"]
            if parent and parent in self.dropped:
                continue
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


def lamps(layout, parent, points):
    for x, z in points:
        layout.copy("Lobby.Map.Lighting.Lamps.lamp", shift(x + 114.5, 0, z + 43, 0, (-114.5, 1, -43)), parent, which=3)


def standing_word(layout, parent, text, height, middle, yaw):
    """Letters stood on a dark studded plinth, the kind a player stands in front of for a picture."""
    width = height * 1.17 * len(text) + height * 0.4
    plinth = compose(place(middle[0], middle[1] + 1.5, middle[2], yaw), place(0, 0, 0))
    layout.part("Plinth", parent, (width, 3, height * 0.45), plinth, GREYS["dark"])
    layout.part("PlinthLine", parent, (width + 0.1, 0.25, height * 0.45 + 0.1),
                compose(place(middle[0], middle[1] + 2.9, middle[2], yaw), place(0, 0, 0)), NEON["blue"], "Neon",
                stud=False, collide=False, shadow=False)
    layout.word(text, parent, height, (middle[0], middle[1] + 3 + height / 2, middle[2]), yaw)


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


def hub(layout):
    """The PLAY hall comes down and the pads stand round the plaza where the SHOP and LEADERBOARDS stood, so a party
    forms among the players hanging out; the west end, where PLAY stood, is a garden with AFK in big letters. Nothing
    stands in a pad or its rails, nobody gets out past the walls, and the results elevator is the lobby's alone."""
    holder = layout.folder("AfkWorld", layout.index_of("Lobby.Map"), "Folder")
    layout.drop("Lobby.Map.Buildings.SHOP")
    layout.drop("Lobby.Map.Buildings.LEADERBOARDS")
    layout.drop("Lobby.Map.Buildings.PLAY")
    layout.drop("Lobby.Map.Floor.stairs")
    layout.drop("Lobby.Map.ResultsElevator")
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

    layout.part("WestRail", holder, (0.8, 1, 72), place(-166, 3.4, -13), GREYS["mid"])
    layout.part("WestLine", holder, (0.85, 0.25, 72), place(-166, 3.95, -13), NEON["blue"], "Neon", stud=False,
                collide=False, shadow=False)
    layout.part("Lawn", holder, (40, 0.4, 60), place(-142, 1.1, -13), (70, 110, 60), "Grass", stud=False)
    standing_word(layout, holder, "AFK", 12, (-150, 1, -13), -90)
    for z in (-36, 10):
        bench_row(layout, holder, -150, -126, z, 0 if z > 0 else 180)
    beds(layout, holder, [(-160, -40), (-160, 14), (-124, -40), (-124, 14)])
    lamps(layout, holder, [(-120, -46), (-120, 20)])

    walls = layout.folder("Blockers", holder, "Folder")
    west, east, top, bottom = BOUNDS["West"], BOUNDS["East"], BOUNDS["Top"], BOUNDS["Bottom"]
    north_z, south_z = BOUNDS["North"], BOUNDS["South"]
    blocker(layout, walls, (west - 2, bottom, south_z - 2), (west, top, north_z + 2))
    blocker(layout, walls, (west, bottom, north_z), (east, top, north_z + 2))
    blocker(layout, walls, (west, bottom, south_z - 2), (east, top, south_z))
    blocker(layout, walls, (east, bottom, RANGE_FRONT_Z[1]), (east + 2, top, north_z))
    blocker(layout, walls, (east, bottom, south_z), (east + 2, top, RANGE_FRONT_Z[0]))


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
