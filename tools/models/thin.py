#!/usr/bin/env python3
"""What a baked weapon's triangles cost for nothing: python3 tools/models/thin.py <folder of a bake (bake.json, <Part>.json, color.png)> ...   [-v]

For each: its triangles; `flat`: how many fewer the same flats need when neighbours in one plane whose picture runs on are cut again together (a lossless saving: not a pixel changes);
`unseen`: triangles no camera round, over or under it sees, with each moving part at rest and at the end of its travel; `speck`: those that show under an eighth of a square pixel at their best;
`corners`: corners written, and how many are left when the same corner (place, picture, normal) is written once. -v names the parts and the biggest flats."""
import json, math, os, sys
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "Assets", "models", "GunSources", "StarterMinigun"))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "Assets", "models", "Relics"))
from lean import outline as OUTLINE  # noqa: E402
PIXEL = 0.05   # studs: a held thing's


def load(folder):
    doc = json.load(open(f"{folder}/bake.json")); parts = {}
    for name in doc["Parts"]:
        d = json.load(open(f"{folder}/{name}.json")); t = np.array(d["Tris"])
        parts[name] = (np.array(d["Verts"], float)[t], np.array(d["Uvs"], float)[t], np.array(d["Normals"], float)[t] if "Normals" in d else None)
    return doc, parts


def regions(v, uv, size):
    """Triangles in groups of one plane and one run of picture."""
    n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]); area = np.linalg.norm(n, axis=1) / 2; keep = area > 1e-9; n[keep] /= (2 * area[keep])[:, None]
    px = uv * size; groups = []
    for k in np.nonzero(keep)[0]:
        a = np.c_[v[k], np.ones(3)]
        for g in groups:
            r = g[0]
            if n[k] @ n[r] < 0.99999 or np.abs((v[k] - v[r][0]) @ n[r]).max() > 2e-4: continue
            # the picture of the group's first triangle, carried on to this one
            e1, e2 = v[r][1] - v[r][0], v[r][2] - v[r][0]; m = np.linalg.lstsq(np.c_[e1, e2], (v[k] - v[r][0]).T, rcond=None)[0]
            on = px[r][0] + m.T @ np.array([px[r][1] - px[r][0], px[r][2] - px[r][0]])
            if np.abs(on - px[k]).max() < 0.02: g.append(k); break
        else: groups.append([k])
    return groups, n


def fewest(v, n, group):
    """The fewest triangles that cover a group's outline."""
    loops = OUTLINE([v[k] for k in group], n[group[0]], eps=2e-4)
    if not loops: return len(group)   # outlines that touch at a corner: left
    return sum(len(c) - 2 if a > 0 else len(c) + 2 for c, a in loops)


def seen(doc, parts):
    import bbrender as R
    from PIL import Image
    names = [(p, k) for p, (v, *_) in parts.items() for k in range(len(v))]; ids = Image.new("RGBA", (len(names), 1)); ids.putdata([(1 + k % 250, 1 + k // 250, 255, 255) for k in range(len(names))])
    best = np.zeros(len(names)); every = np.concatenate([v for v, *_ in parts.values()]); lo, hi = every.reshape(-1, 3).min(0), every.reshape(-1, 3).max(0); tall = np.linalg.norm(hi - lo) * 1.05; size = 1100
    for end in (False, True):
        if end and not doc.get("Pieces"): break
        tris, at = [], 0
        for p, (v, *_) in parts.items():
            w = v.copy(); move = doc.get("Pieces", {}).get(p)
            if end and move:
                if "Slide" in move: w[..., 0] += move["Slide"]
                else:
                    a = math.radians(move["Turn"]); c, s = math.cos(a), math.sin(a); q = w - np.array(move["Pivot"]); i, j = (0, 1) if move["Axis"] == "z" else (1, 2)
                    q[..., i], q[..., j] = q[..., i] * c - q[..., j] * s, q[..., i] * s + q[..., j] * c; w = q + np.array(move["Pivot"])
            for t in w: tris.append((t[0], t[1], t[2], (at + 0.5, 0.5), (at + 0.5, 0.5), (at + 0.5, 0.5), ids)); at += 1
        for pitch in (-89, -60, -35, -15, 0, 15, 35, 60, 89):
            for yaw in range(0, 360, 24 if abs(pitch) < 80 else 180):
                shot = np.asarray(R.render(tris, yaw + 3, pitch, (size, size), bg=(0, 0, 0), scale=size / tall, centre=(lo + hi) / 2, shade=False)); hit = shot[shot[..., 2] == 255]
                best = np.maximum(best, np.bincount((hit[:, 0].astype(int) - 1) + (hit[:, 1].astype(int) - 1) * 250, minlength=len(names))[:len(names)])
    return names, best * (tall / size / PIXEL) ** 2


def one(folder):
    doc, parts = load(folder); size = np.array(doc["Texture"], float); out = dict(name=doc["Model"], tris=0, flat=0, corners=0, left=0, big=[])
    for p, (v, uv, nn) in parts.items():
        out["tris"] += len(v); g, n = regions(v, uv, size)
        for grp in g:
            if len(grp) > 1:
                f = fewest(v, n, grp)
                if f < len(grp): out["flat"] += len(grp) - f; out["big"].append((len(grp) - f, len(grp), p, np.round(v[grp].reshape(-1, 3).mean(0), 2).tolist()))
        rows = np.c_[v.reshape(-1, 3).round(5), (uv.reshape(-1, 2) * size).round(2), n.repeat(3, 0).round(3) if nn is None else nn.reshape(-1, 3).round(3)]
        out["corners"] += len(rows); out["left"] += len(np.unique(rows, axis=0))
    names, best = seen(doc, parts); out["unseen"] = int((best == 0).sum()); out["speck"] = int(((best > 0) & (best < 0.12)).sum())
    lost = defaultdict(int)
    for (p, _), b in zip(names, best):
        if b == 0: lost[p] += 1
    out["lost"] = dict(lost); return out


if __name__ == "__main__":
    args = [a.rstrip("/") for a in sys.argv[1:] if a != "-v"]
    with ProcessPoolExecutor(8) as ex:
        print(f"{'':16s} tris  flat unseen speck  corners -> once"); total = np.zeros(4, int)
        for o in ex.map(one, args):
            print(f"{o['name']:16s} {o['tris']:4d}  {o['flat']:4d} {o['unseen']:6d} {o['speck']:5d}  {o['corners']:5d} -> {o['left']}", o["lost"] if "-v" in sys.argv else "", flush=True); total += (o["tris"], o["flat"], o["unseen"], o["speck"])
            if "-v" in sys.argv: print("      ", sorted(o["big"], reverse=True)[:6])
        print("all", *total)
