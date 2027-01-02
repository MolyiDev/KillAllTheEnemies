#!/usr/bin/env python3
"""Where a model is seen THROUGH: Blockbench and Roblox draw one side of a face, so wherever the first face the eye meets is turned away, it looks into the model and out again (the user, 2026-12-31: "some triangles see-through
around the eye", the young dragon; open edges alone do not say it: a piece sunk in another is open and whole).

    python3 tools/models/seethrough.py <model.bbmodel> ... [--sheet out.png] [--dirs 62] [--px 520] [--near=x,y,z,r] [--inner "Far Wall,Depth"]

Each model is drawn from many directions, orthographic; a pixel whose nearest face is a back is a hole. Printed: the share of the model's own picture that is, its worst part and view, and the parts by how much of them.
--sheet draws the worst views, holes in magenta. --near looks at a ball of it alone, bigger. A sheet meant to be two-sided (a sail) has both its faces in the model, so it is no hole. --inner names the walls meant to be
seen from one side only (the far wall inside a jelly): they are left out. A worn piece is checked on its body (<Piece>OnBody.bbmodel). 0 is the aim; under 3 pixels a view is an edge's rounding."""
import json
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "Assets/models/GunSources/StarterMinigun"))
from bbrender import box_quads, rot_matrix  # noqa: E402


def order4(p):
    """Four corners as Blockbench walks them: round the face, whichever order the file has."""
    c = p.mean(0); n = np.cross(p[1] - p[0], p[2] - p[0]); a = p[0] - c
    b = np.cross(n, a); ang = [math.atan2(np.dot(q - c, b) / (np.linalg.norm(b) + 1e-9), np.dot(q - c, a) / (np.linalg.norm(a) + 1e-9)) for q in p]
    i = np.argsort(np.unwrap([0, *[(x - ang[0]) % (2 * math.pi) for x in ang[1:]]], period=1e9)); return list(i)


def triangles(path):
    d = json.loads(Path(path).read_text()); groups, hidden, T, own, C = {}, set(), [], [], []
    from PIL import Image
    import base64, io
    tex = [np.asarray(Image.open(io.BytesIO(base64.b64decode(t["source"].split(",", 1)[1]))).convert("RGB")) for t in d.get("textures", []) if "base64" in t.get("source", "")]
    res = [(t.get("uv_width") or d["resolution"]["width"], t.get("uv_height") or d["resolution"]["height"]) for t in d.get("textures", [])]
    byid = {e["uuid"]: e for e in d["elements"]}; old = {g["uuid"]: g for g in d.get("groups", [])}

    def walk(items, M, at):
        for it in items:
            if isinstance(it, str): put(byid[it], M, at)
            else:
                g = {**old.get(it["uuid"], {}), **it}; o = np.array(g.get("origin", (0, 0, 0)), float); R = rot_matrix(g.get("rotation", (0, 0, 0)))
                if g.get("visibility", True) is False: continue
                walk(it.get("children", []), M @ R, at + M @ (o - R @ o))

    def tone(ti, uv):
        if ti is None or ti is False or ti >= len(tex): return (150, 150, 150)
        w, h = res[ti]; im = tex[ti]; u, v = np.mean(uv, 0); return im[min(im.shape[0] - 1, max(0, int(v * im.shape[0] / h))), min(im.shape[1] - 1, max(0, int(u * im.shape[1] / w)))]

    def put(e, M, at):
        if e.get("visibility", True) is False or e.get("type") in ("locator", "null_object"): return
        o = np.array(e.get("origin", (0, 0, 0)), float)
        if e.get("type") == "mesh":
            R = rot_matrix(e.get("rotation", (0, 0, 0)), "XYZ")
            for f in e["faces"].values():
                vs = f["vertices"]
                if len(vs) < 3: continue
                p = np.array([e["vertices"][v] for v in vs], float); i = order4(p) if len(vs) == 4 else [0, 1, 2]; p = (p[i] @ R.T + o) @ M.T + at; uv = [f.get("uv", {}).get(v, (0, 0)) for v in vs]; c = tone(f.get("texture"), uv)
                for t in ((0, 1, 2), (0, 2, 3))[:len(vs) - 2]: T.append(p[list(t)]); own.append(e["name"]); C.append(c)
        elif "from" in e:
            R = rot_matrix(e.get("rotation", (0, 0, 0)))
            mid = (np.array(e["from"], float) + e["to"]) / 2
            for name, q in box_quads(e["from"], e["to"], e.get("inflate", 0)).items():
                f = e["faces"].get(name, {})
                if f.get("texture", 0) is None: continue
                p = np.array(q, float)[[0, 2, 3, 1]]
                if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), p.mean(0) - mid) < 0: p = p[::-1]
                uv = f.get("uv", (0, 0, 0, 0)); c = tone(f.get("texture", 0), [uv[:2], uv[2:]]); p = ((p - o) @ R.T + o) @ M.T + at
                for t in ((0, 1, 2), (0, 2, 3)): T.append(p[list(t)]); own.append(e["name"]); C.append(c)
    walk(d["outliner"], np.eye(3), np.zeros(3)); return np.array(T), np.array(own), np.array(C, float)


def directions(n):
    k = np.arange(n) + .5; z = 1 - 2 * k / n; a = math.pi * (1 + 5 ** .5) * k; r = np.sqrt(1 - z * z); return np.stack([r * np.cos(a), z, r * np.sin(a)], 1)


def view(T, d, px, mid, half):
    """The nearest face at each pixel (-1: none), looking along -d; and which faces show their fronts."""
    up = np.array([0, 1, 0.]) if abs(d[1]) < .97 else np.array([0, 0, 1.]); x = np.cross(up, d); x /= np.linalg.norm(x); y = np.cross(d, x); P = (T - mid) @ np.stack([x, y, d], 1); S = P[..., :2] / half * px / 2 + px / 2; S[..., 1] = px - S[..., 1]
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); L = np.linalg.norm(n, axis=1); f = (n @ d) / (L + 1e-12); z = np.full((px, px), -1e9); who = np.full((px, px), -1)
    for i in np.nonzero(L > 1e-9)[0]:
        a, b, c = S[i]; x0, y0 = np.maximum(np.floor(S[i].min(0)).astype(int), 0); x1, y1 = np.minimum(np.ceil(S[i].max(0)).astype(int) + 1, px)
        if x1 <= x0 or y1 <= y0: continue
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-6: continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); w1 = ((gx - a[0]) * (c[1] - a[1]) - (gy - a[1]) * (c[0] - a[0])) / area; w2 = ((b[0] - a[0]) * (gy - a[1]) - (b[1] - a[1]) * (gx - a[0])) / area; w0 = 1 - w1 - w2; on = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
        if not on.any(): continue
        # a front beats a back at one depth: two faces back to back are one sheet
        zz = w0 * P[i, 0, 2] + w1 * P[i, 1, 2] + w2 * P[i, 2, 2] + (half * 4e-3 if f[i] > 0 else 0); win = z[y0:y1, x0:x1]; nearer = on & (zz > win); win[nearer] = zz[nearer]; who[y0:y1, x0:x1][nearer] = i
    return who, f


def main():
    args = [b for a in sys.argv[1:] for b in (a.split("=", 1) if a.startswith("--") and "=" in a else [a])]; opt = lambda k, v: type(v)(args[args.index(k) + 1]) if k in args else v; inner = [x.strip() for x in opt("--inner", "").split(",") if x.strip()]
    files = [a for i, a in enumerate(args) if not a.startswith("--") and (i == 0 or not args[i - 1].startswith("--"))]; px, nd, near, out = opt("--px", 520), opt("--dirs", 62), opt("--near", ""), opt("--sheet", ""); tiles = []
    for path in files:
        T, own, C = triangles(path); ok = ~np.isin(own, inner); T, own, C = T[ok], own[ok], C[ok]; lo, hi = T.reshape(-1, 3).min(0), T.reshape(-1, 3).max(0); mid, half = (lo + hi) / 2, np.linalg.norm(hi - lo) / 2 * 1.01
        if near: *m, r = map(float, near.split(",")); mid, half = np.array(m), r
        total = seen = 0; by, views = {}, []
        for d in directions(nd):
            who, f = view(T, d, px, mid, half); on = who >= 0; hole = on & (f[who] <= -.02)
            # one pixel wide is an edge's rounding: a hole is two by two
            solid = hole[:-1, :-1] & hole[1:, :-1] & hole[:-1, 1:] & hole[1:, 1:]; keep = np.zeros_like(hole)
            for dy in (0, 1):
                for dx in (0, 1): keep[dy:px - 1 + dy, dx:px - 1 + dx] |= solid
            hole = keep; total += hole.sum(); seen += on.sum(); names, n = np.unique(own[who[hole]], return_counts=True)
            for a, b in zip(names, n): by[a] = by.get(a, 0) + int(b)
            views.append((int(hole.sum()), d, who, f, hole))
        views.sort(key=lambda v: -v[0]); w = views[0]; name = Path(path).stem
        print(f"{name}: {100 * total / max(1, seen):.3f}% seen through, worst view {w[0]} px from ({', '.join(f'{x:.2f}' for x in w[1])}); " + ", ".join(f"{a} {b}" for a, b in sorted(by.items(), key=lambda t: -t[1])[:8]))
        if out:
            for n, d, who, f, hole in views[:4]: im = np.zeros((px, px, 3)) + (58, 62, 70); on = who >= 0; im[on] = C[who[on]] * (.62 + .38 * np.abs(f[who[on]]))[:, None]; im[hole] = (255, 0, 255); tiles.append((f"{name}  {n} px", im.astype(np.uint8)))
    if out and tiles:
        from PIL import Image, ImageDraw
        rows = math.ceil(len(tiles) / 4); S = Image.new("RGB", (4 * px, rows * px)); D = ImageDraw.Draw(S)
        for i, (t, im) in enumerate(tiles): S.paste(Image.fromarray(im), (i % 4 * px, i // 4 * px)); D.text((i % 4 * px + 8, i // 4 * px + 6), t, fill=(255, 220, 90))
        S.save(out)


if __name__ == "__main__": main()
