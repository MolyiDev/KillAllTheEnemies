"""The colour to give a part so the Game place's grading draws the one you want (Maps.md section 18):

    python3 tools/maps/colours.py Sand=t:efdb9e Rust=s:ae553a ...

Each is a name, the face it is mostly seen by (t: a top, s: a sunlit side) and the colour wanted ON SCREEN, read off a
picture or a screenshot. Prints the source to put in tools/maps/kit.luau's INK. A source looks grey in a colour box: the
grading puts its colour back, a top's far more than a side's."""
import math
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render import render

SWATCH = """
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local model = roblox.Instance.new("Model")
for index = 2, #process.args do
	local block = roblox.Instance.new("Part")
	block.Anchored = true
	block.Size = roblox.Vector3.new(8, 8, 8)
	block.CFrame = roblox.CFrame.new(((index - 2) % 11) * 9, 4, (index - 2) // 11 * 18)
	block.Color = roblox.Color3.fromHex(process.args[index])
	block.Material = roblox.Enum.Material.Plastic
	block.MaterialVariant = "Studs"
	block.Parent = model
end
fs.writeFile(process.args[1], roblox.serializeModel({ model }))
"""
EYE, TARGET = np.array([45, 70, 95.0]), np.array([45, 0, 26.0])
CAMERA = {"mode": "lookAt", "eye": EYE.tolist(), "target": TARGET.tolist(), "fov": 50}


def on_screen(point):
    ahead = (TARGET - EYE) / np.linalg.norm(TARGET - EYE)
    right = np.cross(ahead, [0, 1, 0])
    right /= np.linalg.norm(right)
    up = np.cross(right, ahead)
    away = np.array(point) - EYE
    scale = 360 / math.tan(math.radians(25)) / (away @ ahead)
    return int(640 + away @ right * scale), int(360 - away @ up * scale)


def main(argv):
    if not argv or len(argv) > 33:
        raise SystemExit(__doc__)
    wanted = []
    for argument in argv:
        name, rest = argument.split("=")
        face, colour = rest.split(":")
        wanted.append((name, face, np.array([int(colour[i:i + 2], 16) for i in (0, 2, 4)], float)))
    target = np.array([colour for _, _, colour in wanted])
    source = target * 0.85
    best = [(math.inf, "", None)] * len(wanted)
    with tempfile.TemporaryDirectory() as folder:
        script, model = os.path.join(folder, "swatch.luau"), os.path.join(folder, "swatch.rbxm")
        with open(script, "w") as handle:
            handle.write(SWATCH)
        for _ in range(16):
            hexes = ["%02x%02x%02x" % tuple(int(round(v)) for v in row) for row in source]
            subprocess.run(["lune", "run", script, model, *hexes], check=True)
            picture = np.array(Image.open(render(model, folder, [CAMERA, CAMERA])[0]).convert("RGB")).astype(float)
            drawn = []
            for index, (_, face, _) in enumerate(wanted):
                x, z = index % 11 * 9, index // 11 * 18
                px, py = on_screen((x, 8, z) if face == "t" else (x, 4, z + 4))
                drawn.append(np.median(picture[py - 9:py + 9, px - 9:px + 9].reshape(-1, 3), 0))
            drawn = np.array(drawn)
            for index, off in enumerate(np.abs(drawn - target).max(1)):
                if off < best[index][0]:
                    best[index] = (off, hexes[index], drawn[index])
            source = np.clip(source + (target - drawn) * 0.45, 8, 255)
    for (name, face, _), (off, colour, drawn) in zip(wanted, best):
        print('%s = "%s",  -- draws %02x%02x%02x on a %s, %d off' % (name, colour, *(int(v) for v in drawn), "top" if face == "t" else "side", off))


if __name__ == "__main__":
    main(sys.argv[1:])
