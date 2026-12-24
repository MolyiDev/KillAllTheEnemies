#!/usr/bin/env python3
"""marks.py before after [before after ...] [--top N] [--json out] [--sheet out.png]: the MARKS of a model that are gone since its paint was made again, each looked for in its own place.

lost.py says how much detail a piece has, so a new stripe hides an old shadow that was taken out: the Spitter read 100% and had lost the shadow under its spikes and the pattern of its bulb (the
user, 2026-12-24). Here every place of the old paint that stands out from its own flat (darker or lighter) asks the new one: within a pixel and a half of you, is there a mark of the same kind?

gone = the share of the marked surface with no answer. A mark that moved a pixel, or was made straight, answers. Read it with a picture: a saw's teeth that went are gone too.
over an edge = its flat has it no more, the flat beside it does: a line laid on the bevel instead of the face (the Healing Hex: it met the next line with a notch, and the face it framed looked bare)."""
import sys, os, json, tempfile
from multiprocessing import Pool
import numpy as np
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "Assets/models/GunSources/StarterMinigun"))
import bbrender

STEP, REACH, STANDS = 0.5, 1.5, 7.0  # samples a pixel apart, how far a mark may have moved (pixels), how much brightness makes a mark


def picture(im, seen):
    now = np.asarray(im.convert("RGB"))
    for old in seen:
        if old is now or old.shape == now.shape and (old == now).all():
            return old
    seen.append(now)
    return now


def samples(path):
    """{piece: (places, normals, colours, how far each stands out from its flat, area of a sample)}, and the size of a pixel"""
    doc, out, sizes = json.load(open(path)), {}, []
    base = dict(doc)
    tris, seen = [], []  # one copy of a picture, not one a triangle: a big model took 4 GB
    for e in doc["elements"]:
        base["elements"] = [e]
        fd, tmp = tempfile.mkstemp(suffix=".bbmodel")
        with os.fdopen(fd, "w") as f:
            json.dump(base, f)
        got = bbrender.load(tmp)
        os.remove(tmp)
        for t in got[0] if isinstance(got, tuple) else got:
            p, uv = np.array(t[:3], float), np.array(t[3:6], float)
            n = np.cross(p[1] - p[0], p[2] - p[0])
            a, b = np.linalg.norm(n) / 2, abs(np.linalg.det(uv[1:] - uv[0])) / 2
            if a > 1e-8:
                tris.append((e["name"], p, uv, n / (2 * a), a, picture(t[6], seen)))
                sizes.append((a, np.sqrt(a / max(b, 1e-6))))
    s = np.array(sizes)
    order = np.argsort(s[:, 1])
    pixel = float(s[order, 1][np.searchsorted(np.cumsum(s[order, 0]), s[:, 0].sum() / 2)])
    rng = np.random.default_rng(1)
    for name, p, uv, n, a, im in tris:
        k = max(3, int(a / (STEP * pixel) ** 2))
        w = rng.dirichlet(np.ones(3), min(k, 4000))
        q = np.floor(w @ uv).astype(int)
        c = im[q[:, 1].clip(0, im.shape[0] - 1), q[:, 0].clip(0, im.shape[1] - 1)]
        out.setdefault(name, []).append((w @ p, np.tile(n, (len(w), 1)), c, np.full(len(w), a / len(w))))
    done = {}
    for name, parts in out.items():
        x, n, c, a = (np.concatenate(v) for v in zip(*parts))
        flat = np.unique(np.round(np.c_[n * 20, (x * n).sum(1) / pixel]).astype(int), axis=0, return_inverse=True)[1].ravel()
        y, off = c @ (0.3, 0.59, 0.11), np.zeros(len(x))
        for f in np.unique(flat):
            m = flat == f
            off[m] = y[m] - np.median(y[m])
        done[name] = (x, n, c, off, a)
    return done, pixel


CELL = 0.5  # of a pixel: the boxes marks are looked up in
R = int(np.ceil(REACH / CELL))
AROUND = np.array([(i, j, k) for i in range(-R, R + 1) for j in range(-R, R + 1) for k in range(-R, R + 1) if i * i + j * j + k * k <= (REACH / CELL) ** 2])


def key(cells, way):
    c = cells.astype(np.int64) % 50000
    return ((c[:, 0] * 50021 + c[:, 1]) * 50021 + c[:, 2]) * 15629 + way


def facing(n):
    """a number for the way a flat looks: the same flat, before and after, has the same; the bevel beside it another"""
    q = np.round(n * 12).astype(np.int64) + 12
    return (q[:, 0] * 25 + q[:, 1]) * 25 + q[:, 2]


def patches(cells):
    """a number for each group of cells that touch"""
    left, group, g = {tuple(c): None for c in cells}, {}, 0
    near = [(i, j, k) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1)]
    while left:
        stack = [left.popitem()[0]]
        while stack:
            c = stack.pop()
            group[c] = g
            for d in near:
                q = (c[0] + d[0], c[1] + d[1], c[2] + d[2])
                if q in left:
                    del left[q]
                    stack.append(q)
        g += 1
    return np.array([group[tuple(c)] for c in cells])


def view(tris, centre, normal, pixel, size=240, across=32):
    from PIL import Image
    ways = [(y, p, bbrender.view_matrix(y, p)[2]) for y in range(0, 360, 15) for p in (-60, -35, -10, 10, 35, 60)]
    yaw, pitch, _ = max(ways, key=lambda v: float(v[2] @ normal))
    reach = across * 0.9 * pixel
    near = [t for t in tris if (np.min(t[:3], 0) < centre + reach).all() and (np.max(t[:3], 0) > centre - reach).all()]
    got = bbrender.render(near, yaw, pitch, (size, size), bg=(58, 62, 70), scale=size / (across * pixel), centre=centre)
    return (got if isinstance(got, Image.Image) else Image.fromarray(np.asarray(got)[..., :3])).convert("RGB")


def strip(a):
    """The biggest places a file lost, each square on: before | after."""
    from PIL import Image, ImageDraw
    before, after, rows, many = a
    both = [bbrender.load(p) for p in (before, after)]
    both = [t[0] if isinstance(t, tuple) else t for t in both]
    im = Image.new("RGB", (many * 490, 258), (20, 22, 26))
    d = ImageDraw.Draw(im)
    for k, r in enumerate(rows[:many]):
        for i in (0, 1):
            im.paste(view(both[i], np.array(r[3]), np.array(r[5]), r[6]), (k * 490 + i * 242, 16))
        d.text((k * 490 + 3, 2), f"{os.path.basename(after)[:-8]} / {r[1]} {r[2]} {r[0]:.0f} px" + ("  OVER ITS EDGE" if r[7] > 0.4 else "") + "   before | after", fill=(255, 230, 120))
    return im


def job(pair):
    try:
        (old, px), (new, _) = samples(pair[0]), samples(pair[1])
    except Exception as e:
        return pair[1], -1, [(0, repr(e), 0, [0, 0, 0], 0)], 0, 0
    rows, marked, lost, moved = [], 0.0, 0.0, 0.0
    for name, (x, n, c, off, a) in old.items():
        on = np.abs(off) > STANDS
        marked += a[on].sum()
        if name not in new or not on.any():
            continue
        X, N, _, OFF, _ = new[name]
        gone, over = np.ones(int(on.sum()), bool), np.zeros(int(on.sum()), bool)
        here, way, o = np.round(x[on] / px / CELL).astype(int), facing(n[on]), off[on]
        for sign in (1, -1):
            mine = np.nonzero(o * sign > 0)[0]
            there = OFF * sign > STANDS * 0.6
            known = np.unique(key(np.round(X[there] / px / CELL).astype(int), facing(N[there])))
            for d in AROUND[np.argsort((AROUND ** 2).sum(1))]:
                if not len(mine) or not len(known):
                    break
                k = key(here[mine] + d, way[mine])
                hit = known[np.searchsorted(known, k).clip(0, len(known) - 1)] == k
                gone[mine[hit]] = False
                mine = mine[~hit]
            known = np.unique(key(np.round(X[there] / px / CELL).astype(int), 0))
            for d in AROUND:  # not on its own flat: on the one beside it?
                if len(mine) and len(known):
                    k = key(here[mine] + d, 0)
                    over[mine[known[np.searchsorted(known, k).clip(0, len(known) - 1)] == k]] = True
        if not gone.any():
            continue
        lost += a[on][gone].sum()
        at, area, dark, over = x[on][gone], a[on][gone], off[on][gone] < 0, over[gone]
        moved += area[over].sum()
        group = patches(np.round(at / px).astype(int))
        for g in np.unique(group):
            m = group == g
            size = area[m].sum() / px ** 2
            if size >= 3:
                rows.append((float(size), name, "dark" if dark[m].mean() > 0.5 else "light", [round(float(v), 2) for v in at[m].mean(0)], float(np.abs(off[on][gone][m]).mean()),
                             [round(float(v), 2) for v in n[on][gone][m].mean(0)], px, float(over[m].mean())))
    return pair[1], lost / max(marked, 1e-9), sorted(rows, reverse=True), lost / px ** 2, moved / px ** 2


if __name__ == "__main__":
    args, top, out, sheet = sys.argv[1:], 8, None, None
    if "--sheet" in args:
        k = args.index("--sheet")
        sheet = args[k + 1]
        del args[k:k + 2]
    for flag in ("--top", "--json"):
        if flag in args:
            k = args.index(flag)
            top, out = (int(args[k + 1]), out) if flag == "--top" else (top, args[k + 1])
            del args[k:k + 2]
    with Pool(int(os.environ.get("MARKS_WORKERS", 3)), maxtasksperchild=4) as pool:
        got = sorted(pool.imap_unordered(job, list(zip(args[::2], args[1::2]))), key=lambda r: -r[1])
    for path, share, rows, size, moved in got:
        print(f"{share * 100:4.0f}% of its marks gone ({size:.0f} pixels, {moved:.0f} of them over an edge)  {path}")
        for r in rows[:top]:
            print(f"        {r[1]:30} {r[2]:5} {r[0]:6.1f} px  at {r[3]}  strength {r[4]:.0f}" + (f"  over its edge, on the next flat ({r[7] * 100:.0f}%)" if len(r) > 7 and r[7] > 0.4 else ""))
    if out:
        json.dump(got, open(out, "w"))
    if sheet:  # the eye decides: each lost place beside the original, six a row
        from PIL import Image
        old = dict(zip(args[1::2], args[::2]))
        asked = [(old[path], path, [r for r in rows if len(r) == 8 and r[0] >= 8][k:k + 6], 6) for path, _, rows, _, _ in got for k in range(0, min(top, sum(len(r) == 8 and r[0] >= 8 for r in rows)), 6)]
        if asked:
            with Pool(int(os.environ.get("MARKS_WORKERS", 3))) as pool:
                ims = pool.map(strip, asked, chunksize=1)
            page = Image.new("RGB", (ims[0].width, 264 * len(ims)))
            for k, im in enumerate(ims):
                page.paste(im, (0, 264 * k))
            page.save(sheet)
        print(f"{sheet}: {sum(len(a[2]) for a in asked)} places of 8 pixels or more" if asked else "no place of 8 pixels or more: no sheet")
    print("A number passes nothing (Models.md 135): look at each place, then the whole model beside its original.")
