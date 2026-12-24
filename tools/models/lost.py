#!/usr/bin/env python3
"""lost.py before after [before after ...] [--top N]: how much painted DETAIL each piece lost when its paint was made again.

slanted.py counts teeth, and a model with its lines wiped off has none: a pass judged by it alone took the hems and folds off the Gargoyle's wings, the veins off the
Crystal Eye (the user, 2026-12-24: "it actually loses some detail"). So every mend is read with both: teeth down AND detail kept.

Detail = how far the brightness inside a face strays from that face's own mean (and how many of its places do), by the face's area: a facet that is one flat tone has none.
kept = after / before. Faces are matched by element and by where they are in space, so a new layout does not matter."""
import sys, os, json, tempfile
from multiprocessing import Pool
import numpy as np
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "Assets/models/GunSources/StarterMinigun"))
import bbrender

G = [((i + 0.5) / 14, (j + 0.5) / 14) for i in range(14) for j in range(14) if (i + j + 1) / 14 < 1]


def tris_of(path):
    """{element name: [(corners key, area, detail, share)]}"""
    doc = json.load(open(path))
    out = {}
    base = dict(doc)
    for e in doc["elements"]:
        base["elements"] = [e]
        tmp = os.path.join(tempfile.gettempdir(), f"lost_{os.getpid()}.bbmodel")
        json.dump(base, open(tmp, "w"))
        got = bbrender.load(tmp)
        for t in got[0] if isinstance(got, tuple) else got:
            p = np.array(t[:3], float); uv = np.array(t[3:6], float); im = CACHE.setdefault(path, np.asarray(t[6].convert("RGBA"), float))
            w = np.array([(1 - a - b, a, b) for a, b in G])
            q = np.floor(w @ uv).astype(int)
            c = im[q[:, 1].clip(0, im.shape[0] - 1), q[:, 0].clip(0, im.shape[1] - 1)]
            y = c[:, :3] @ (0.3, 0.59, 0.11)
            area = float(np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0]))) / 2
            mid = np.median(y)
            out.setdefault(e["name"], []).append((area, float(np.abs(y - mid).mean()), float((np.abs(y - mid) > 5).mean())))
        os.remove(tmp)
    return out


CACHE = {}


def job(pair):
    a, b = (tris_of(p) for p in pair)
    rows = []
    for name in a:
        if name not in b:
            continue
        s = [sum(t[0] for t in x[name]) for x in (a, b)]
        d = [sum(t[0] * t[1] for t in x[name]) for x in (a, b)]
        c = [sum(t[0] * t[2] for t in x[name]) for x in (a, b)]
        rows.append((d[0] - d[1], name, s[0], d[0] / max(s[0], 1e-9), d[1] / max(s[1], 1e-9), c[0] / max(s[0], 1e-9), c[1] / max(s[1], 1e-9)))
    whole = (sum(r[3] * r[2] for r in rows), sum(r[4] * r[2] for r in rows))
    return pair[1], whole[1] / max(whole[0], 1e-9), sorted(rows, reverse=True)


if __name__ == "__main__":
    args = sys.argv[1:]
    top = 12
    if "--top" in args:
        k = args.index("--top"); top = int(args[k + 1]); del args[k:k + 2]
    with Pool(6) as pool:
        for path, kept, rows in sorted(pool.imap_unordered(job, list(zip(args[::2], args[1::2]))), key=lambda r: r[1]):
            print(f"{kept * 100:4.0f}% kept  {path}")
            for lost, name, area, d0, d1, c0, c1 in rows[:top]:
                if lost > 0:
                    print(f"        {name:32} detail {d0:5.1f} -> {d1:5.1f}   marked {c0 * 100:3.0f}% -> {c1 * 100:3.0f}%   lost {lost:7.1f}")
