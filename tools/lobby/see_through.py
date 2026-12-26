"""Thin gaps onto space between two pieces that nearly touch, anywhere in the lobby (Maps.md section 16), from the
repo's root, offline and in about ten seconds:

    python3 tools/lobby/see_through.py <dump.json> <out dir>        a dump (preview.py dump), or a plan's preview.json

ror draws which part is in front at every pixel, from standing points in every room, four ways each. A thin strip of
nothing between two parts whose boxes are within NEAR studs is printed: its pixels in all, the two parts, and the view
showing the most of it (<out>/j<batch>/camera<n>.png). tools/lobby/audit.py reads floors' edges: a slit up a wall's
corner or in a ceiling shows only here. Not every line is a fault: plants, the hologram, the pillars' outlines and a
view from inside a solid block (between the range and the cave) are listed too. Look at the picture."""
import collections
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image

NEAR = 1.5
THIN = 5  # a strip under twice this many pixels wide is thin
LEAST = 12  # pixels in one view
BATCH = 64
KEEP = {"Model", "Folder", "Part", "MeshPart", "UnionOperation", "WedgePart", "CornerWedgePart", "Lighting", "SpecialMesh", "BlockMesh"}


def standing_points():
    grid = lambda xs, y, zs: [(x, y, z) for x in xs for z in zs]
    return (
        grid(range(-352, -201, 25), 14.5, (-76, -55, -34, -13, 8, 29, 50))  # the PLAY hall
        + grid(range(-352, -201, 25), 24, (-76, -13, 50))  # and jumping in it
        + grid(range(-184, -119, 16), 15, (-24, -13, -2))  # its porch
        + grid(range(-112, -23, 22), 6.5, (-56, -34, -13, 8, 30))  # the plaza
        + grid((-88, -68, -48), 7, (42, 52, -68, -80))  # the SHOP and the leaderboards
        + grid(range(0, 151, 25), 7, (-40, -20, 1, 14))  # the range
        + grid((-18, 0, 20), 7, (-62, -80, -100))  # the black market
    )


def box(entry):
    cf, size = entry["cf"], entry["s"]
    half = np.array([sum(abs(cf[3 + 3 * r + k]) * size[k] for k in range(3)) / 2 for r in range(3)])
    return np.array(cf[:3]) - half, np.array(cf[:3]) + half


def erode(mask, reach):
    for axis in (0, 1):
        found = mask.copy()
        for step in range(1, reach + 1):
            found &= np.roll(mask, step, axis) & np.roll(mask, -step, axis)
        mask = found
    return mask


def thin_strips(nothing):
    padded = np.pad(nothing, 8, mode="edge")
    opened = ~erode(~erode(padded, THIN), THIN)
    return (padded & ~opened)[8:-8, 8:-8]


def main(source, out):
    os.makedirs(out, exist_ok=True)
    data = json.load(open(source))
    entries = data["list"]

    def path(index):
        found = []
        while index:
            found.append(entries[index - 1]["n"])
            index = entries[index - 1]["p"]
        return ".".join(reversed(found))

    # Each part is named by its number, so ror's list of parts leads back here; what is glass is not drawn.
    boxes = {i + 1: (path(i + 1), *box(e)) for i, e in enumerate(entries) if "cf" in e}
    for i, entry in enumerate(entries):
        if "cf" in entry:
            entry["n"] = f"P{i + 1}"
            if entry.get("Transparency", 0) > 0.3:
                entry["Transparency"] = 1
        elif entry["c"] not in KEEP:
            entry["c"] = "Folder"
    plain, place = f"{out}/plain.json", f"{out}/plain.rbxl"
    json.dump(data, open(plain, "w"))
    subprocess.run(["lune", "run", "tools/lobby/place.luau", plain, place, os.path.abspath("research/LobbyAssets")], check=True)
    os.remove(plain)

    cameras = [
        {"mode": "lookAt", "eye": [x, y, z], "target": [x + dx, y + 0.15, z + dz], "fov": 88}
        for x, y, z in standing_points()
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1))
    ]
    batches = [cameras[i : i + BATCH] for i in range(0, len(cameras), BATCH)]

    def render(number):
        subprocess.run(
            ["ror", "render", place, "--size", "640x560", "--msaa", "1", "--no-bloom", "--ids", "--offline", "--json",
             "--out", f"{out}/j{number}", "--camera", json.dumps(batches[number])],
            check=True, capture_output=True,
        )

    with ThreadPoolExecutor(3) as pool:
        list(pool.map(render, range(len(batches))))
    os.remove(place)

    total, best = collections.Counter(), {}
    for number, batch in enumerate(batches):
        listed = json.load(open(f"{out}/j{number}/parts.json"))
        listed = listed if isinstance(listed, list) else listed["parts"]
        names = [p["path"].split(".")[-1][1:] for p in listed]
        parts = [int(n) if n.isdigit() else 0 for n in names]
        for view, camera in enumerate(batch, 1):
            pixels = np.asarray(Image.open(f"{out}/j{number}/camera{view}.ids.png").convert("RGB")).astype(np.int32)
            ids = pixels[..., 0] | pixels[..., 1] << 8 | pixels[..., 2] << 16
            if ids.all():
                continue
            high, wide = ids.shape
            pairs = collections.Counter()
            for y, x in zip(*np.nonzero(thin_strips(ids == 0))):
                for down, across in ((0, 1), (1, 0)):
                    sides = []
                    for way in (1, -1):
                        for step in range(1, 2 * THIN + 2):
                            row, column = y + down * way * step, x + across * way * step
                            if not (0 <= row < high and 0 <= column < wide):
                                break
                            if ids[row, column]:
                                sides.append(parts[ids[row, column] - 1])
                                break
                    if len(sides) == 2 and all(sides) and sides[0] != sides[1]:
                        pairs[tuple(sorted(sides))] += 1
            for pair, count in pairs.items():
                (_, low_a, high_a), (_, low_b, high_b) = boxes[pair[0]], boxes[pair[1]]
                if np.maximum(low_a - high_b, low_b - high_a).max() > NEAR:
                    continue
                total[pair] += count
                if count > best.get(pair, (0,))[0]:
                    best[pair] = (count, f"j{number}/camera{view}.png", camera["eye"])
    for pair, count in total.most_common():
        most, picture, eye = best[pair]
        if most >= LEAST:
            print(f"{count} {boxes[pair[0]][0]} | {boxes[pair[1]][0]}: {most} px in {picture} from {eye}")
    print(f"{len(cameras)} views")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
