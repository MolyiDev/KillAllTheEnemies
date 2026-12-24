#!/usr/bin/env python3
"""Do a model's pixels carry on round its edges? Measured from the .bbmodel itself (its meshes, UVs and textures), so it works for every kit.

    python3 tools/models/connected.py <file.bbmodel> ... [-v]     one line a file; -v: its pieces, the worst first
    python3 tools/models/connected.py --list <file of paths>      many, over all cores, the worst first

The user, zooming in on a potion in Blockbench (2026-12-23): "The pixels on their texture don't really connect with each other and are cutted
out". Two faces that share an edge each had a pixel grid of their own, so a step in the paint of one met the middle of a pixel of the other.
For every edge two faces of one mesh share, folded or flat:

    breaks    a colour step along the edge on one side that no pixel line of the other side meets (within 0.15 of a pixel), the ones seen.
              `/100` is breaks for each 100 pixels of shared edge: the number to bring down
    JUMPS     a line of the paint that runs over the edge and does not meet itself: a step in colour on one side whose nearest step on the other is 0.2 to
              1.7 pixels away. For each 100 pixels of edge. The user sent potions back for it after `RAGGED` was down to 3% (the Leech Volley's bands
              of liquid, a different height on each side): **bring down both**
    cut       the share of the edge's length that is not along a pixel line on one side or both: pixels sliced by it. A slanted edge of a true
              flat is always cut; there the cut pixel should at least take the colour of the pixel it meets
    RAGGED    the share of all the edges' length where a pixel is sliced AND shows it: unlike the pixel behind it on its own face and unlike the one
              it meets over the edge. This is what reads as "cut out", and the list is sorted by it

Edges between two different elements are not looked at. It is a list to look at, not a verdict: a tone that changes AT the edge because
the two faces take the light apart is right, and is not counted.
"""
import argparse
import base64
import io
import json
import os
import sys
from collections import defaultdict

import numpy as np
from PIL import Image

NEAR = 0.15  # of a pixel: how close the other side's pixel line has to be to a step
STEP = 24    # the summed difference of r, g and b past which two pixels do not read as one


def textures(doc):
    out = []
    for t in doc.get("textures", []):
        src = t.get("source", "")
        if not src.startswith("data:"):
            out.append(None)
            continue
        im = np.asarray(Image.open(io.BytesIO(base64.b64decode(src.split(",", 1)[1]))).convert("RGBA")).astype(int)
        wide = t.get("uv_width") or doc.get("resolution", {}).get("width") or im.shape[1]
        tall = t.get("uv_height") or doc.get("resolution", {}).get("height") or im.shape[0]
        out.append((im, im.shape[1] / wide, im.shape[0] / tall))
    return out


def cube_faces(e):
    lo, hi = np.array(e["from"], float), np.array(e["to"], float)
    grow = e.get("inflate", 0) or 0
    (x, y, z), (X, Y, Z) = lo - grow, hi + grow
    corners = {"north": [(X, Y, z), (x, Y, z), (x, y, z), (X, y, z)], "south": [(x, Y, Z), (X, Y, Z), (X, y, Z), (x, y, Z)],
               "east": [(X, Y, Z), (X, Y, z), (X, y, z), (X, y, Z)], "west": [(x, Y, z), (x, Y, Z), (x, y, Z), (x, y, z)],
               "up": [(x, Y, z), (X, Y, z), (X, Y, Z), (x, Y, Z)], "down": [(x, y, Z), (X, y, Z), (X, y, z), (x, y, z)]}
    for side, f in e.get("faces", {}).items():
        if f.get("texture") is None:
            continue
        a, b, c, d = f["uv"]
        uv = [(a, b), (c, b), (c, d), (a, d)]
        turn = int(f.get("rotation", 0) or 0) // 90
        yield np.array(corners[side], float), np.array(uv[-turn:] + uv[:-turn] if turn else uv, float), f["texture"]


def mesh_faces(e):
    at = {k: np.array(v, float) for k, v in e["vertices"].items()}
    for f in e["faces"].values():
        ids = f["vertices"]
        if len(ids) < 3 or f.get("texture") is None:
            continue
        v = np.array([at[k] for k in ids])
        if len(ids) == 4:  # Blockbench does not keep a quad's corners in order round it
            n = lambda a, b, c: np.cross(v[b] - v[a], v[c] - v[a])
            for order in ((0, 1, 2, 3), (0, 2, 1, 3), (0, 1, 3, 2)):
                a, b, c, d = order
                if n(a, b, c) @ n(a, c, d) > 0 and n(b, c, d) @ n(b, d, a) > 0:
                    ids = [ids[k] for k in order]
                    break
            v = np.array([at[k] for k in ids])
        yield v, np.array([f["uv"][k] for k in ids], float), f["texture"]


class Side:
    """A face along one of its edges, the uv in the texture's own pixels."""

    def __init__(self, uva, uvb, inward, tex):
        self.a, self.b, self.inn, self.tex = uva, uvb, inward, tex

    def at(self, s):
        return self.a + (self.b - self.a) * s

    def lines(self, s0, s1, long):
        """Where along the shared stretch (in pixels of length) this face's grid is crossed."""
        out = []
        p, q = self.at(s0), self.at(s1)
        for k in (0, 1):
            d = q[k] - p[k]
            if abs(d) < 0.05 * max(long, 1):
                continue
            lo, hi = sorted((p[k], q[k]))
            for line in range(int(np.ceil(lo - 0.2)), int(np.floor(hi + 0.2)) + 1):
                out.append((line - p[k]) / d * long)
        return np.array(sorted(out))

    def on_line(self):
        d = np.abs(self.b - self.a)
        k = int(d.argmin())
        return d[k] < 0.12 and abs(self.a[k] - round(self.a[k])) < 0.12

    def colors(self, s, deep=0.03):
        im = self.tex
        uv = self.a + (self.b - self.a) * s[:, None] + self.inn * deep
        x = np.clip(np.floor(uv[:, 0]).astype(int), 0, im.shape[1] - 1)
        y = np.clip(np.floor(uv[:, 1]).astype(int), 0, im.shape[0] - 1)
        return im[y, x, :3]


def edges_of(faces, tex):
    """Each edge of each face: (ends, Side), and the length of a pixel on it."""
    for v, uv, t in faces:
        k = t if isinstance(t, int) else 0
        if k >= len(tex) or tex[k] is None:
            continue
        im, su, sv = tex[k]
        uv = uv * (su, sv)
        mid = uv.mean(0)
        n = np.zeros(3)
        for j in range(1, len(v) - 1):
            n += np.cross(v[j] - v[0], v[j + 1] - v[0])
        if np.linalg.norm(n) < 1e-9:
            continue
        for j in range(len(v)):
            a, b = v[j], v[(j + 1) % len(v)]
            long = np.linalg.norm(b - a)
            if long < 1e-6:
                continue
            ua, ub = uv[j], uv[(j + 1) % len(v)]
            d = ub - ua
            side = np.array([-d[1], d[0]])
            size = np.linalg.norm(side)
            side = side / size if size > 1e-9 else np.zeros(2)
            if side @ (mid - (ua + ub) / 2) < 0:
                side = -side
            yield a, b, long, Side(ua, ub, side, im), n / np.linalg.norm(n), size


def measure(path):
    with open(path) as f:
        doc = json.load(f)
    tex = textures(doc)
    total = defaultdict(lambda: np.zeros(5))  # breaks, length, cut, ragged, jumps
    for e in doc.get("elements", []):
        kind = e.get("type", "cube")
        if e.get("visibility") is False or kind not in ("cube", "mesh"):
            continue
        rows = list(edges_of(list(cube_faces(e) if kind == "cube" else mesh_faces(e)), tex))
        if not rows:
            continue
        here = total[e.get("name", "?")]
        A, B = np.array([r[0] for r in rows]), np.array([r[1] for r in rows])
        L = np.array([r[2] for r in rows])
        for i, (a, b, long, side, n, texels) in enumerate(rows):
            d = (b - a) / long
            ta, tb = (A - a) @ d, (B - a) @ d
            off = np.maximum(np.linalg.norm(A - a - ta[:, None] * d, axis=1), np.linalg.norm(B - a - tb[:, None] * d, axis=1))
            lo, hi = np.maximum(np.minimum(ta, tb), 0), np.minimum(np.maximum(ta, tb), long)
            for j in np.nonzero((off < 1e-3 * max(1, long)) & (hi - lo > 1e-3 * long))[0]:
                if j <= i:
                    continue
                other = rows[j][3]
                s0, s1 = lo[j] / long, hi[j] / long
                r0, r1 = (lo[j] - ta[j]) / (tb[j] - ta[j]), (hi[j] - ta[j]) / (tb[j] - ta[j])
                px = max(texels, rows[j][5]) * (s1 - s0) if texels else 0
                px = float(px)
                if px < 0.5:
                    continue
                t = np.linspace(0, 1, max(8, int(px * 12)))
                ca, cb = side.colors(s0 + (s1 - s0) * t), other.colors(r0 + (r1 - r0) * t)
                la, lb = side.lines(s0, s1, px), other.lines(r0, r1, px)
                for c, mine, yours in ((ca, la, lb), (cb, lb, la)):
                    step = np.nonzero(np.abs(np.diff(c, axis=0)).sum(1) > 6)[0]
                    for k in step:
                        where = (t[k] + t[k + 1]) / 2 * px
                        if len(mine):
                            where = mine[np.abs(mine - where).argmin()]
                        if where < NEAR or where > px - NEAR:
                            continue
                        if not len(yours) or np.abs(yours - where).min() > NEAR:
                            here[0] += 1
                here[1] += px
                sa, sb = (np.nonzero(np.abs(np.diff(c, axis=0)).sum(1) > STEP)[0] * px / (len(t) - 1) for c in (ca, cb))
                if len(sa) and len(sb):
                    d = np.abs(sa[:, None] - sb[None])
                    here[4] += (((d.min(1) > 0.2) & (d.min(1) < 1.7)).sum() + ((d.min(0) > 0.2) & (d.min(0) < 1.7)).sum()) / 2
                far = np.abs(ca - cb).sum(1) > STEP
                cut = False
                for one, at, c in ((side, s0 + (s1 - s0) * t, ca), (other, r0 + (r1 - r0) * t, cb)):
                    if not one.on_line():
                        cut = True
                        here[3] += px / 2 * float((far & (np.abs(c - one.colors(at, 1.0)).sum(1) > STEP)).mean())
                here[2] += px * cut
    return {k: v for k, v in total.items() if v[1] > 0}


def line_of(path, got):
    s = sum(got.values(), np.zeros(5))
    if s[1] == 0:
        return 0.0, f"   no shared edges       {path}"
    return s[3] / s[1], f"ragged {s[3] / s[1]:4.0%} ({s[3]:5.0f} of {s[1]:6.0f} px)  jumps {100 * s[4] / s[1]:4.1f}/100  breaks {100 * s[0] / s[1]:5.1f}/100  cut {s[2] / s[1]:4.0%}  {path}"


def job(path):
    try:
        return line_of(path, measure(path))
    except Exception as why:  # one unreadable file must not lose the list
        return -1.0, f"   could not read: {type(why).__name__} {why}  {path}"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="*")
    ap.add_argument("-v", action="store_true")
    ap.add_argument("--list")
    args = ap.parse_args()
    files = args.files + ([ln.strip() for ln in open(args.list) if ln.strip()] if args.list else [])
    if len(files) > 4:
        from multiprocessing import Pool
        with Pool(min(6, os.cpu_count() or 2)) as pool:
            for _, text in sorted(pool.imap_unordered(job, files, chunksize=2), reverse=True):
                print(text)
        return 0
    for path in files:
        got = measure(path)
        print(line_of(path, got)[1])
        if args.v:
            for name, v in sorted(got.items(), key=lambda q: -q[1][4] - q[1][3] / 10):
                print(f"    {name:26s} ragged {v[3] / v[1]:4.0%} ({v[3]:4.0f} of {v[1]:5.0f} px)  jumps {v[4]:5.1f}  breaks {int(v[0]):4d}  cut {v[2] / v[1]:4.0%}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
