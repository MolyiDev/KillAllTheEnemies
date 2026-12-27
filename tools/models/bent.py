#!/usr/bin/env python3
"""Flats whose pixels bend: a column that leans one way and then the other over ONE flat face ("goes to the left and then right for some reason", the user, 2026-12-27, on a SCAR's
cheek rest: a side wider at its foot than at its top, its picture a rectangle, so its two triangles stretch it two ways and it breaks along the line between them).

    python3 tools/models/bent.py <file.bbmodel> ... [--most 0.35]

For each mesh's flat (faces within 20 degrees of one plane that share an edge both in space and on the map: a twisted side is two triangles and bends the same way): the one straight laying that fits its corners best, and how far off it the worst corner is, in
pixels. 0: the pixels run straight over the whole flat. Over 0.35 of a pixel it can be seen. Exits 1 when any is."""
import argparse, json, sys
from collections import defaultdict
import numpy as np


def flats(e):
    """Each flat of a mesh as [(corner in space, corner on the map)], the corners of every face in it."""
    v = {k: np.array(p, float) for k, p in e["vertices"].items()}
    faces = []
    for name, f in e["faces"].items():
        ids = f["vertices"]
        if len(ids) < 3 or f.get("texture") is None: continue
        n = np.cross(v[ids[1]] - v[ids[0]], v[ids[2]] - v[ids[0]])
        if np.linalg.norm(n) < 1e-9: continue
        faces.append((name, ids, n / np.linalg.norm(n), {i: np.array(f["uv"][i], float) for i in ids}))
    left, out = list(range(len(faces))), []
    while left:
        group = [left.pop(0)]
        for a in group:
            for b in list(left):
                _, ia, na, ua = faces[a]; _, ib, nb, ub = faces[b]
                both = [i for i in ia if i in ib and np.abs(ua[i] - ub[i]).max() < 1e-3]
                if len(both) >= 2 and na @ nb > 0.94: group.append(b); left.remove(b)
        out.append(([faces[k][0] for k in group], [(v[i], faces[k][3][i]) for k in group for i in faces[k][1]]))
    return out


def bend(corners):
    """(how far the worst corner is off the best straight laying, in map pixels; the flat's size on the map)."""
    p, u = np.array([c[0] for c in corners]), np.array([c[1] for c in corners])
    if len({tuple(np.round(q, 4)) for q in p}) < 4: return 0.0, np.ptp(u, axis=0)
    mid = p.mean(0); axes = np.linalg.svd(p - mid)[2][:2]
    a = np.c_[(p - mid) @ axes.T, np.ones(len(p))]
    return float(np.linalg.norm(a @ np.linalg.lstsq(a, u, rcond=None)[0] - u, axis=1).max()), np.ptp(u, axis=0)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); a.add_argument("files", nargs="+"); a.add_argument("--most", type=float, default=0.35); a = a.parse_args(); bad = 0
    for path in a.files:
        d = json.load(open(path)); found = defaultdict(list); total = 0
        k = d["textures"][0]["width"] / (d["textures"][0].get("uv_width") or d["resolution"]["width"]) if d.get("textures") else 1
        for e in d["elements"]:
            if e.get("type") != "mesh": continue
            for names, corners in flats(e):
                total += 1; off, size = bend(corners)
                if off * k > a.most: found[e["name"]].append((round(off * k, 2), "%.0fx%.0f" % tuple(size * k)))
        n = sum(map(len, found.values())); bad += n
        print(f"{path}: {n} of {total} flats bend")
        for name, rows in sorted(found.items(), key=lambda r: -max(r[1])[0]): print(f"   {name:18s} {len(rows)}: " + ", ".join(f"{o} px ({s})" for o, s in sorted(rows, reverse=True)[:6]))
    return bad > 0


if __name__ == "__main__": sys.exit(main())
