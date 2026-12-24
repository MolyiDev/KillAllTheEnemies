#!/usr/bin/env python3
"""Do the lines of a model's paint break at a bend, or run as a saw along a slanted edge? connected.py's narrower sister (Models.md 135).

    python3 tools/models/slanted.py <file.bbmodel> ... [--top 30]              the worst pieces of all the files, worst first
    python3 tools/models/slanted.py --close out.png <file>[::piece] ...        each piece (none named: the file's three worst) alone and on the whole model, at its worst bend
    python3 tools/models/slanted.py --pair out.png <before> <after> [piece ...] before | after of the same places, the places picked on BEFORE (none named: its eight worst)

The user on the breaker's fork (2026-12-24): "the pixels don't connect". Its bands were counted in from the picture's edge, and a stretch ends on a slant where the bar bends, so
every band began again there. connected.py had listed it, among hundreds of numbers that are wear and facets. Looked at here: only edges two faces share that are SLANTED on a side's pixels.
    miss   a line on both sides of a bend (under 60 degrees, or one flat side bent in its own plane) that does not meet itself: 0.2 to 1.7 pixels apart
    saw    pixels of a line that follows a slanted edge (one tone along it, another two pixels in): teeth
The fork scored miss 18, its legs miss 9 saw 90, its keys saw 217; mended, all 0. Rock, bone, bark, wear and cracks score too: IT IS A LIST TO LOOK AT, never a verdict.
"""
import argparse
import json
import os
import sys
from multiprocessing import Pool

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "..", "Assets", "models", "GunSources", "StarterMinigun")]
sys.dont_write_bytecode = True
import connected as C  # noqa: E402

N = 420


def measure(path):
    """{piece#uuid: (miss, slanted px, saw px, all px, [(score, place, normal, px, long), worst first])}"""
    with open(path) as f:
        doc = json.load(f)
    tex, out = C.textures(doc), {}
    for e in doc.get("elements", []):
        if e.get("visibility") is False or e.get("type", "cube") != "mesh":
            continue
        rows = list(C.edges_of(list(C.mesh_faces(e)), tex))
        origin, key, tot, worst = np.array(e.get("origin", [0, 0, 0]), float), {}, np.zeros(4), []
        for i, r in enumerate(rows):
            key.setdefault(tuple(sorted((tuple(np.round(r[0], 3)), tuple(np.round(r[1], 3))))), []).append(i)
        for ids in key.values():
            if len(ids) != 2:
                continue
            (a, b, long, side, n, tx), (a2, _, _, other, m, ty) = rows[ids[0]], rows[ids[1]]
            px, dot = float(max(tx, ty)), float(n @ m)
            if px < 2.5:
                continue
            slant = [not side.on_line(), not other.on_line()]
            tot[3] += px
            if not any(slant):
                continue
            t = np.linspace(0, 1, max(12, int(px * 12)))
            ends = ((side, t), (other, t if np.linalg.norm(a2 - a) < 1e-2 else 1 - t))
            col = [q.colors(at) for q, at in ends]
            sa, sb = (np.nonzero(np.abs(np.diff(c, axis=0)).sum(1) > C.STEP)[0] * px / (len(t) - 1) for c in col)
            miss = saw = 0.0
            if len(sa) and len(sb) and dot > 0.5:
                d = np.abs(sa[:, None] - sb[None])
                miss = (((d.min(1) > 0.2) & (d.min(1) < 1.7)).sum() + ((d.min(0) > 0.2) & (d.min(0) < 1.7)).sum()) / 2
            for (q, at), c, s in zip(ends, col, slant):
                if not s:
                    continue
                tones, count = np.unique(c, axis=0, return_counts=True)
                top = tones[count.argmax()]
                on = np.abs(c - top).sum(1) <= 12
                line = on & (np.abs(q.colors(at, 2.2) - top).sum(1) > C.STEP)
                if on.mean() > 0.7 and line.mean() > 0.6:
                    saw += px * line.mean()
            tot += (miss, px, saw, 0)
            worst.append((float(miss + saw / 6), (a + b) / 2 + origin, (n + m) / 2, px, float(long)))
        if tot[3]:
            out[f"{e.get('name', '?')}#{e.get('uuid', '')[:4]}"] = (*map(float, tot), sorted(worst, key=lambda w: -w[0]))
    return out


def score(v):
    return v[0] + v[2] / 6


def job(path):
    try:
        return path, measure(path)
    except Exception as why:  # one unreadable file must not lose the list
        return path, f"{type(why).__name__} {why}"


def many(files):
    if len(files) < 4:
        return dict(map(job, files))
    with Pool(min(4, len(files))) as pool:
        return dict(pool.imap_unordered(job, files))


def named(got, piece):
    """The worst of a file's pieces called `piece` (with its #uuid or without)."""
    mine = [k for k in got if k == piece or k.rsplit("#", 1)[0] == piece]
    if not mine:
        sys.exit(f"no piece {piece!r}: {sorted({k.rsplit('#', 1)[0] for k in got})}")
    return max(mine, key=lambda k: score(got[k]))


def triangles(path, only=None):
    import tempfile

    import bbrender
    if only:
        with open(path) as f:
            doc = json.load(f)
        doc["elements"] = [e for e in doc["elements"] if f"{e.get('name', '?')}#{e.get('uuid', '')[:4]}" == only]
        with tempfile.NamedTemporaryFile("w", suffix=".bbmodel", delete=False) as f:
            json.dump(doc, f)
        got = bbrender.load(f.name)
        os.unlink(f.name)
    else:
        got = bbrender.load(path)
    return got[0] if isinstance(got, tuple) else got


def shot(tris, place):
    """The place seen from in front of it, about 34 pixels of the paint across."""
    import bbrender
    from PIL import Image
    _, at, n, px, long = place
    n = np.array(n) + (0, 0.1, 0)
    yaw, pitch = max(((y, p) for y in range(0, 360, 15) for p in range(-80, 81, 20)), key=lambda v: float(np.array(bbrender.view_matrix(*v))[2] @ n))
    im = bbrender.render(tris, yaw, pitch, (N, N), bg=(58, 62, 70), scale=N / 34 * px / long, centre=np.array(at))
    return im.convert("RGB") if isinstance(im, Image.Image) else Image.fromarray(np.asarray(im)[..., :3])


def sheet(rows, out):
    from PIL import Image, ImageDraw
    across = 2 if len(rows) > 3 else 1
    im = Image.new("RGB", (across * (2 * N + 14), -(-len(rows) // across) * (N + 24)), (20, 22, 26))
    for i, (words, left, right) in enumerate(rows):
        x, y = i % across * (2 * N + 14), i // across * (N + 24)
        ImageDraw.Draw(im).text((x + 5, y + 4), words, fill=(255, 230, 120), font_size=13)
        im.paste(left, (x, y + 20)), im.paste(right, (x + N + 4, y + 20))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    im.save(out)
    print("wrote", out, im.size)


def close(out, wanted):
    rows = []
    for w in wanted:
        path, _, piece = w.partition("::")
        got, all_ = measure(path), triangles(path)
        for k in [named(got, piece)] if piece else sorted(got, key=lambda k: -score(got[k]))[:3]:
            v = got[k]
            if v[4]:
                rows.append((f"{os.path.basename(path)[:-8]} / {k}  miss {v[0]:.0f} saw {v[2]:.0f}   alone | in place", shot(triangles(path, k), v[4][0]), shot(all_, v[4][0])))
    sheet(rows, out)


def pair(out, before, after, pieces):
    was, now = measure(before), measure(after)
    byname = {}
    for k in sorted(was, key=lambda k: -score(was[k])):
        byname.setdefault(k.rsplit("#", 1)[0], k)
    rows = []
    for k in [named(was, p) for p in pieces] or list(byname.values())[:8]:
        if not was[k][4]:
            continue
        name = k.rsplit("#", 1)[0]
        same = k if k in now else next((q for q in now if q.rsplit("#", 1)[0] == name), None)
        if same is None:
            print("not in the new file:", k)
            continue
        a, b, place = was[k], now[same], was[k][4][0]
        rows.append((f"{name}  miss {a[0]:.0f} saw {a[2]:.0f}  ->  miss {b[0]:.0f} saw {b[2]:.0f}", shot(triangles(before, k), place), shot(triangles(after, same), place)))
    sheet(rows, out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+")
    ap.add_argument("--top", type=int, default=30)
    ap.add_argument("--close", metavar="OUT")
    ap.add_argument("--pair", metavar="OUT")
    a = ap.parse_args()
    if a.close:
        return close(a.close, a.files)
    if a.pair:
        return pair(a.pair, a.files[0], a.files[1], a.files[2:])
    rows = []
    for path, got in many(a.files).items():
        if isinstance(got, str):
            print("could not read:", got, path)
            continue
        print(f"miss {sum(v[0] for v in got.values()):6.1f}  saw {sum(v[2] for v in got.values()):6.0f} px  {path}")
        rows += [(score(v), path, k, v) for k, v in got.items()]
    for sc, path, k, v in sorted(rows, key=lambda r: -r[0])[:a.top]:
        if sc:
            print(f"  {sc:6.1f}  miss {v[0]:5.1f}  saw {v[2]:4.0f}  slanted {v[1]:5.0f} of {v[3]:5.0f} px  {k:30s} {os.path.basename(path)}")


if __name__ == "__main__":
    main()
