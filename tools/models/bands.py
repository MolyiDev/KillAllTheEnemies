#!/usr/bin/env python3
"""Does every BAND of a model's paint carry on over the corner it reaches? The strict sister of connected.py and slanted.py (Models.md 135).

    python3 tools/models/bands.py <file.bbmodel> ... [--top N]     a line a file (worst first), then its pieces
    python3 tools/models/bands.py --close out.png <file>[::piece] ...   the place of each piece's worst corner, drawn close

The user on the Gargoyle's horns (2026-12-24): each face's grooves at a height of its own, one face with a groove the next one has not. The other two missed it: they count only a line that is met 0.2 to
1.7 pixels off, on edges that turn under 60 degrees or on slanted ones. Here every line of the paint that runs ACROSS a face (at least 2 pixels, whole) is followed to the edge it ends at, and on the
face beyond there must be a step the same way (lighter or darker) within 0.3 of a pixel, whichever element that face belongs to.
    torn   band ends that nothing meets, of all the band ends that reach a shared corner
    rims   the same for the lines that lie along a face's own edge (a lit edge, a crease): often right to stop at a corner, so counted apart
A band meant for one face only (a panel, a label, a plate's own rim) is counted too: A LIST TO LOOK AT. But a ring, a groove, a stripe, a level or a tone that goes round is a fault every time."""
import argparse
import json
import os
import sys
from collections import defaultdict
from multiprocessing import Pool

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "..", "Assets", "models", "GunSources", "StarterMinigun")]
sys.dont_write_bytecode = True
import connected as C  # noqa: E402

LIGHT = np.array([0.3, 0.59, 0.11])


def inside(poly, p):
    d = np.roll(poly, -1, axis=0) - poly
    s = d[:, 0] * (p[1] - poly[:, 1]) - d[:, 1] * (p[0] - poly[:, 0])
    return (s >= -0.05).all() or (s <= 0.05).all()


def crossings(side, poly, px, least=C.STEP):
    """The band ends on one side of an edge: [(where along it 0..1, lighter or darker, is it a whole band)]."""
    t = np.linspace(0, 1, max(12, int(px * 12)))
    c = side.colors(t)
    out = []
    im = side.tex
    tone = lambda q: im[min(max(int(np.floor(q[1])), 0), im.shape[0] - 1), min(max(int(np.floor(q[0])), 0), im.shape[1] - 1), :3]
    along = (side.b - side.a) / max(np.linalg.norm(side.b - side.a), 1e-9)
    for k in np.nonzero(np.abs(np.diff(c, axis=0)).sum(1) > least)[0]:
        at = (t[k] + t[k + 1]) / 2
        q = side.at(at)
        light = float((c[k + 1] - c[k]) @ LIGHT)
        off = np.abs(q - np.round(q))
        axis = int(off.argmin())  # the pixel line it crosses: x = whole (0) or y = whole (1)
        if abs(along[axis]) < 0.2:  # an edge that lies ON a pixel line is always nearest its own: the line crossed is the other one
            axis = 1 - axis
        run = np.zeros(2)
        run[1 - axis] = 1.0
        if run @ side.inn < 0:
            run = -run
        whole = False
        if run @ side.inn > 0.25 and abs(along[axis]) > 0.2:
            q = q.copy()
            q[axis] = round(q[axis])
            step = np.zeros(2)
            step[axis] = 0.5 * np.sign(along[axis])
            good = far = 0
            while far < 40:
                p = q + run * (far + 0.5)
                if not (inside(poly, p + step * 0.2) and inside(poly, p - step * 0.2)):
                    break
                far += 1
                d = tone(p + step).astype(int) - tone(p - step)
                good += np.abs(d).sum() > C.STEP and float(d @ LIGHT) * light > 0
            whole = far >= 2 and good >= 0.85 * far
            mid = q + run * far * 0.5
            if whole and not (inside(poly, mid + step * 3) and inside(poly, mid - step * 3)):
                whole = "rim"  # within a pixel and a half of the face's own edge: a lit or a dark edge line
        out.append((at, light, whole))
    return out


def measure(path):
    """{piece: [torn, band ends, [(place, normal, px, long)], rims torn, rim ends]}"""
    with open(path) as f:
        doc = json.load(f)
    tex, rows = C.textures(doc), []
    turned = any(any(abs(v) > 1e-6 for v in (e.get("rotation") or [0])) for e in doc.get("elements", []))
    for n, e in enumerate(doc.get("elements", [])):
        kind = e.get("type", "cube")
        if e.get("visibility") is False or kind not in ("cube", "mesh"):
            continue
        origin = np.array(e.get("origin") or [0, 0, 0], float) if kind == "mesh" else np.zeros(3)
        for v, uv, k in C.cube_faces(e) if kind == "cube" else C.mesh_faces(e):
            i = k if isinstance(k, int) else 0
            if i >= len(tex) or tex[i] is None:
                continue
            poly = uv * tex[i][1:]
            for a, b, long, side, normal, px in C.edges_of([(v + origin, uv, k)], tex):
                rows.append((a, b, long, side, normal, px, poly, f"{e.get('name', '?')}#{str(e.get('uuid', ''))[:4]}", n))
    out = defaultdict(lambda: [0, 0, [], 0, 0])
    if not rows:
        return {}
    A, B = np.array([r[0] for r in rows]), np.array([r[1] for r in rows])
    owner = np.array([r[8] for r in rows])
    for i, (a, b, long, side, n, px, poly, name, me) in enumerate(rows):
        if px < 2:
            continue
        d = (b - a) / long
        ta, tb = (A - a) @ d, (B - a) @ d
        off = np.maximum(np.linalg.norm(A - a - ta[:, None] * d, axis=1), np.linalg.norm(B - a - tb[:, None] * d, axis=1))
        lo, hi = np.maximum(np.minimum(ta, tb), 0), np.minimum(np.maximum(ta, tb), long)
        ok = (off < 2e-3 * max(1, long)) & (hi - lo > 0.02 * long)
        ok[i] = False
        if turned:
            ok &= owner == me
        near = np.nonzero(ok)[0]
        if not len(near):
            continue
        mine = [x for x in crossings(side, poly, px) if x[2]]
        if not mine:
            continue
        theirs = {j: [(ta[j] + (tb[j] - ta[j]) * at, light * np.sign(tb[j] - ta[j])) for at, light, _ in crossings(rows[j][3], rows[j][6], rows[j][5], 8)] for j in near if float(rows[j][4] @ n) > -0.9}
        pixel = long / px
        for at, light, sort in mine:
            here = at * long
            if here < 0.6 * pixel or here > long - 0.6 * pixel:
                continue
            beyond = [j for j in theirs if lo[j] - 1e-6 <= here <= hi[j] + 1e-6 and rows[j][5] >= 1]
            if not beyond:
                continue
            got = out[name]
            k = 3 if sort == "rim" else 0
            got[k + 1] += 1
            if not any(abs(w - here) < 0.3 * pixel and s * light > 0 for j in beyond for w, s in theirs[j]):
                got[k] += 1
                if not k:
                    got[2].append((a + (b - a) * at, n + rows[beyond[0]][4], px, long))
    return dict(out)


def job(path):
    try:
        return path, measure(path)
    except Exception as err:  # noqa: BLE001
        return path, f"{type(err).__name__}: {err}"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+")
    ap.add_argument("--top", type=int, default=12)
    ap.add_argument("--close", metavar="OUT")
    a = ap.parse_args()
    if a.close:
        import slanted as L
        rows = []
        for w in a.files:
            path, _, piece = w.partition("::")
            got, all_ = measure(path), L.triangles(path)
            names = [k for k in got if k.rsplit("#", 1)[0] == piece or k == piece] if piece else sorted(got, key=lambda k: -got[k][0])[:3]
            for k in names[:1] if piece else names:
                if got[k][2]:
                    where = got[k][2]
                    p, n, px, long = where[len(where) // 2]
                    place = (0, p, n, px, long)
                    rows.append((f"{os.path.basename(path)[:-8]} / {k}  torn {got[k][0]} of {got[k][1]}", L.shot(L.triangles(path, k), place), L.shot(all_, place)))
        return L.sheet(rows, a.close)
    with Pool(min(8, len(a.files))) as pool:
        got = list(pool.imap_unordered(job, a.files, chunksize=1))
    for path, r in sorted(got, key=lambda g: -sum(v[0] for v in g[1].values()) if isinstance(g[1], dict) else 0):
        if isinstance(r, str):
            print("could not read:", r, path)
            continue
        print(f"torn {sum(v[0] for v in r.values()):4d} of {sum(v[1] for v in r.values()):4d}   rims {sum(v[3] for v in r.values()):4d} of {sum(v[4] for v in r.values()):4d}  {path}")
        for k in sorted(r, key=lambda k: -r[k][0])[:a.top]:
            if r[k][0]:
                print(f"      {r[k][0]:4d} of {r[k][1]:4d}  rims {r[k][3]:3d} of {r[k][4]:3d}  {k}")


if __name__ == "__main__":
    main()
