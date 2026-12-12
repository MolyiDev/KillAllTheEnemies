#!/usr/bin/env python3
"""How big a painted model's pixels are: texture pixels a Blockbench unit of each .bbmodel given, and with its size
in the game, pixels a stud there (Models.md section 90: what stands in the world is 8 a stud AS THE GAME DRAWS IT).

    python3 tools/pixel_density.py <file.bbmodel> ...                     pixels a unit, and the texture's size
    python3 tools/pixel_density.py --units 2.75 --scale 1.35 <file> ...   and pixels a stud in the game

`--units`: Blockbench units a stud (the generator's `STUD` or `UNIT`, or its length in units over `LENGTH_STUDS`).
`--scale`: what the game draws it at over its file's size (a `Model:ScaleTo`, a data `CollisionSize` it is grown to).

Per face, the texture pixels along it over its length; the tenth, the middle and the ninetieth face by area. A model
painted in pixels has all three alike (4.00 4.00 4.00); one with a flat colour map or a baked one does not, and is
not this kind of texture. "One-colour faces" are faces laid on a single pixel of the map.
"""
import json
import math
import sys

import numpy as np

CUBE_AXES = {"north": (0, 1), "south": (0, 1), "east": (2, 1), "west": (2, 1), "up": (0, 2), "down": (0, 2)}


def measure(path):
    """((tenth, middle, ninetieth) pixels a unit or None, the share of area on one-colour faces, the map's size)."""
    with open(path) as file:
        doc = json.load(file)
    texture = (doc.get("textures") or [{}])[0]
    resolution = doc.get("resolution", {})
    wide, tall = texture.get("width", resolution.get("width", 16)), texture.get("height", resolution.get("height", 16))
    sx = wide / (texture.get("uv_width") or resolution.get("width", wide))
    sy = tall / (texture.get("uv_height") or resolution.get("height", tall))
    rates, areas, flat, total = [], [], 0.0, 0.0
    for element in doc.get("elements", []):
        if element.get("type", "cube") == "cube" and "from" in element:
            size = [abs(b - a) for a, b in zip(element["from"], element["to"])]
            for name, f in element.get("faces", {}).items():
                if f.get("texture") is None:
                    continue
                a, b = CUBE_AXES[name]
                area = size[a] * size[b]
                if area < 1e-9:
                    continue
                u, v = abs(f["uv"][2] - f["uv"][0]) * sx, abs(f["uv"][3] - f["uv"][1]) * sy
                total += area
                if u * v < 1e-6:
                    flat += area
                    continue
                rates.append(math.sqrt(u * v / area))
                areas.append(area)
        elif element.get("type") == "mesh":
            corners = {k: np.array(v, float) for k, v in element["vertices"].items()}
            for f in element["faces"].values():
                ids = f["vertices"]
                if len(ids) < 3 or f.get("texture") is None:
                    continue
                p = [corners[i] for i in ids[:3]]
                uv = [np.array(f["uv"][i], float) * (sx, sy) for i in ids[:3]]
                area = float(np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0]))) / 2
                d1, d2 = uv[1] - uv[0], uv[2] - uv[0]
                on_map = abs(d1[0] * d2[1] - d1[1] * d2[0]) / 2
                if area < 1e-9:
                    continue
                total += area
                if on_map < 1e-6:
                    flat += area
                    continue
                rates.append(math.sqrt(on_map / area))
                areas.append(area)
    share = flat / total if total else 0.0
    if not rates:
        return None, share, (wide, tall)
    rates, areas = np.array(rates), np.array(areas)
    order = np.argsort(rates)
    filled = np.cumsum(areas[order]) / areas.sum()
    at = lambda t: float(rates[order][min(len(rates) - 1, int(np.searchsorted(filled, t)))])
    return (at(0.1), at(0.5), at(0.9)), share, (wide, tall)


def main(args):
    units, scale = None, 1.0
    while args and args[0] in ("--units", "--scale"):
        if args[0] == "--units":
            units = float(args[1])
        else:
            scale = float(args[1])
        args = args[2:]
    for path in args:
        name = "/".join(path.split("/")[-2:])
        try:
            rates, share, size = measure(path)
        except (OSError, ValueError, KeyError) as error:
            print(f"{name}: not read ({error})")
            continue
        if rates is None:
            print(f"{name:52s} {size[0]:4d} x {size[1]:<4d} no face has a picture ({share:.0%} on one colour)")
            continue
        painted = rates[2] - rates[0] < 0.1 * rates[1]
        line = f"{name:52s} {size[0]:4d} x {size[1]:<4d} pixels a unit {rates[0]:6.2f} {rates[1]:6.2f} {rates[2]:6.2f}  one-colour faces {share:.0%}"
        if units and painted:
            in_file = rates[1] * units
            line += f"  |  {in_file:.1f} a stud in the file, {in_file / scale:.1f} in the game"
        elif not painted:
            line += "  |  not painted in pixels (its faces differ)"
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
