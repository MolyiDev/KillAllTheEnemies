#!/usr/bin/env python3
"""Before | after of a .bbmodel from the same sides, close: what to look at after tools/models/weld.py.

    python3 tools/models/weld_views.py <before.bbmodel> <after.bbmodel> <out.png> [--views 30,15 150,15 270,10] [--zoom 1.0] [--at x,y,z] [--size 700]

A row a view (yaw, pitch), before on the left. `--zoom` 2.5 fills the frame with a part; `--at` (Blockbench units) is what it looks at.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "Assets", "models", "GunSources", "StarterMinigun"))
sys.dont_write_bytecode = True
import bbrender  # noqa: E402

ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ap.add_argument("before"), ap.add_argument("after"), ap.add_argument("out")
ap.add_argument("--views", nargs="*", default=["30,15", "150,15", "270,10"])
ap.add_argument("--zoom", type=float, default=1.0)
ap.add_argument("--at")
ap.add_argument("--size", type=int, default=700)
a = ap.parse_args()
sets = [bbrender.load(p) for p in (a.before, a.after)]
sets = [s[0] if isinstance(s, tuple) else s for s in sets]
pts = np.array([q for t in sets[0] for q in t[:3]], float)
lo, hi = pts.min(0), pts.max(0)
mid = np.array([float(v) for v in a.at.split(",")]) if a.at else (lo + hi) / 2
scale = a.size * a.zoom / (float(np.linalg.norm(hi - lo)) * 0.95)
sheet = Image.new("RGB", (2 * a.size + 8, len(a.views) * (a.size + 8)), (20, 22, 26))
for r, v in enumerate(a.views):
    yaw, pitch = (float(x) for x in v.split(","))
    for c, tris in enumerate(sets):
        shot = bbrender.render(tris, yaw, pitch, (a.size, a.size), bg=(58, 62, 70), scale=scale, centre=mid)
        sheet.paste(shot.convert("RGB") if isinstance(shot, Image.Image) else Image.fromarray(np.asarray(shot)[..., :3]), (c * (a.size + 8), r * (a.size + 8)))
sheet.save(a.out)
print("wrote", a.out)
