"""The silk net of the black market's cocoons (BlackMarketController/Cocoon) as one mesh, from the repo's root:

    uv run --with numpy --with DracoPy python tools/lobby/cocoon_net.py build     the net's GLB, and what it counts
    uv run --with numpy --with DracoPy python tools/lobby/cocoon_net.py upload    once (asset_ids.json keeps the id)
    uv run --with numpy --with DracoPy python tools/lobby/cocoon_net.py model     Cocoon.rbxm, which Rojo maps to Models.Cocoon
    python3 tools/lobby/cocoon_net.py push lobby|afk     that file into an open place, in Edit, then save the place

(push: Rojo's live sync makes the part but cannot write a mesh's id, so it stands there blank; Studio's own serializer can.)

An egg of fine thread round a weapon: MERIDIANS from cap to tip, rings tying some of their rows, two laces wound round
opposite ways, and three hairs from the cap up to the knot its line hangs from. The front (local -Z) is left open over the
weapon. It was about 130 welded parts a cocoon, 780 for the six, all moving every frame; none of them ever moves against
another, so it is one. HEIGHT and RADIUS are Cocoon.luau's too: change them together, then build, upload (after taking the
old id out of asset_ids.json) and model again."""
import json
import math
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Assets", "models", "Lobby", "BlackMarket", "cocoon")
IDS = os.path.join(OUT, "asset_ids.json")
GLB = os.path.join(OUT, "net.glb")

HEIGHT, RADIUS = 6.2, 2.3
MERIDIANS, LENGTHS = 7, 8
# The rows tied round with a ring. The gap dead ahead is tied only at the first: the weapon shows through the rest.
RINGS = (2, 4, 6)
LACE_TURNS, LACE_LENGTHS = 2.5, 34
# How far either side of dead ahead (radians) the laces leave open, and between which shares of the height.
WINDOW, WINDOW_ROWS = 0.75, (0.22, 0.8)
KNOT = 1.1
THREAD = 0.07
# Each length runs this far past its ends, so two meet with no notch at a bend.
OVERLAP = 0.02


def radius_at(share):
    """The egg's radius this far down it (0 the cap, 1 the tip): fuller under its middle, as a hung weight is."""
    v = share * 2 - 1
    return RADIUS * math.sqrt(max(1 - v * v, 0)) * (0.86 + 0.14 * v)


def point(share, turn, swell=1.0):
    radius = radius_at(share) * swell
    return (math.sin(turn) * radius, HEIGHT / 2 - share * HEIGHT, -math.cos(turn) * radius)


def threads():
    lengths = []

    def at(meridian, row):
        return point(row / LENGTHS, (meridian + 0.5) * 2 * math.pi / MERIDIANS)

    for meridian in range(MERIDIANS):
        lengths += [(at(meridian, row), at(meridian, row + 1)) for row in range(LENGTHS)]
        is_front = meridian == MERIDIANS - 1
        lengths += [(at(meridian, row), at(meridian + 1, row)) for row in RINGS if not is_front or row == RINGS[0]]

    for way in (1, -1):
        last = None
        for step in range(LACE_LENGTHS + 1):
            share = 0.06 + 0.88 * step / LACE_LENGTHS
            turn = way * LACE_TURNS * 2 * math.pi * step / LACE_LENGTHS + math.pi
            off = abs((turn + math.pi) % (2 * math.pi) - math.pi)
            here = None if off < WINDOW and WINDOW_ROWS[0] < share < WINDOW_ROWS[1] else point(share, turn, 1.03)
            if last and here:
                lengths.append((last, here))
            last = here

    knot = (0, HEIGHT / 2 + KNOT, 0)
    lengths += [(knot, point(0.13, hair * 2 * math.pi / 3 + 0.5, 1.03)) for hair in range(3)]
    return lengths


def mesh():
    """Every length a square tube with no ends (they are inside the next one): 8 triangles, in the cocoon's own space."""
    import numpy

    positions, normals, faces = [], [], []
    for start, end in threads():
        a, b = numpy.array(start), numpy.array(end)
        along = (b - a) / numpy.linalg.norm(b - a)
        side = numpy.cross(along, (1.0, 0.0, 0.0) if abs(along[1]) > 0.95 else (0.0, 1.0, 0.0))
        side /= numpy.linalg.norm(side)
        up = numpy.cross(side, along)
        base = len(positions)
        for end_point, reach in ((a, -OVERLAP), (b, OVERLAP)):
            for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
                out = side * x + up * y
                positions.append(end_point + along * reach + out * THREAD / 2)
                normals.append(out / numpy.linalg.norm(out))
        for corner in range(4):
            p, q = base + corner, base + (corner + 1) % 4
            outward = normals[p] + normals[q]
            for face in ((p, q, q + 4), (p, q + 4, p + 4)):
                u, v, w = (positions[i] for i in face)
                faces.append(face if numpy.dot(numpy.cross(v - u, w - u), outward) > 0 else face[::-1])
    count = len(positions)
    return {
        "positions": numpy.array(positions, dtype=numpy.float32), "normals": numpy.array(normals, dtype=numpy.float32),
        "uvs": numpy.zeros((count, 2), dtype=numpy.float32), "colors": numpy.full((count, 4), 255, dtype=numpy.uint8),
        "faces": numpy.array(faces),
    }


def build():
    from black_market_flags import write_glb

    os.makedirs(OUT, exist_ok=True)
    made = mesh()
    write_glb(GLB, made, "CocoonNet", False)
    low, high = made["positions"].min(axis=0), made["positions"].max(axis=0)
    print(f"{len(threads())} threads, {len(made['positions'])} vertices, {len(made['faces'])} triangles -> {GLB}")
    return [float(v) for v in low], [float(v) for v in high]


def ids():
    return json.load(open(IDS)) if os.path.exists(IDS) else {}


def upload():
    from studio_mcp import upload_asset

    known = ids()
    if "model" in known:
        print(f"already uploaded: {known['model']}")
        return
    known["model"] = int(upload_asset(GLB, "Model", "CocoonNet", "The net of the Web of Fortune's cocoons")["assetId"])
    json.dump(known, open(IDS, "w"), indent=2)
    print(f"uploaded as {known['model']}")


def model():
    from studio_mcp import download_asset

    low, high = build()
    source = os.path.join(OUT, "uploaded.rbxm")
    download_asset(ids()["model"], source)
    box = json.dumps({"low": low, "high": high})
    subprocess.run(["lune", "run", "tools/lobby/cocoon_net.luau", source, os.path.join(OUT, "Cocoon.rbxm"), box], check=True, cwd=ROOT)
    os.remove(source)


PUSH = """
local SerializationService = game:GetService("SerializationService")
%s
local file = buffer.create(%d)
decodeInto(%s, file, 0)
local made = SerializationService:DeserializeInstancesAsync(file)
local net = made[1]
assert(net and net.ClassName == "MeshPart" and net.MeshId ~= "", "the file holds no mesh")
local models = game:GetService("ReplicatedStorage").Models
local old = models:FindFirstChild(net.Name)
if old then old:Destroy() end
net.Parent = models
return `{net:GetFullName()}: {net.MeshId}, {net.MeshSize}`
"""


def push(place):
    import base64

    from studio_copy import BASE64, studio_for

    studio = studio_for(place)
    if studio.mode() != "Edit":
        raise SystemExit("stop the playtest first")
    data = open(os.path.join(OUT, "Cocoon.rbxm"), "rb").read()
    print(studio.luau(PUSH % (BASE64, len(data), json.dumps(base64.b64encode(data).decode()))))
    studio.close()


if __name__ == "__main__":
    {"build": build, "upload": upload, "model": model, "push": push}[sys.argv[1]](*sys.argv[2:])
