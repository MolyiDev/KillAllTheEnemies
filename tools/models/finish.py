#!/usr/bin/env python3
"""Finds five things that make a model look unfinished, all sent back by the user on 2026-12-27, all passed by check.py and seams.py.
    python3 tools/models/finish.py <model.bbmodel> [...] [-v]
  square  an outer edge that runs ALONG the model, left at a right angle on a piece that is not small, where everything round it is bevelled (the Double Barrel's action: "too square compared to the things around it")
  fight   two parts with a side in the very same plane, both seen: they flicker (the SCAR's gas block and body, underneath)
  cut     a painted hole or mark that another part covers only partly (the Pump Shotgun's pump lip ended in the middle of a slot of the shield behind it)
  tip     a bright colour that ends at two heights round one piece (the yellow of a front sight ran further down its front than its sides), or is missing on one
  thread  a face whose edge ends a hair inside a pixel (under a third of it) and shows a thread of that pixel's own colour along it: grooves that do not meet over an edge (the pump: "the texture still doesn't connect correctly the pixels").
          GunSources' kit gives such a pixel its neighbour's colour (gunkit5.py `slivers`); another kit needs the same, or its corners on the pixels' lines
Only what is seen from outside counts, but for `thread`. A line is allowed in <model>.allow: `square A  # why`, `fight A | B  # why`, `cut A | B  # why`, `tip A  # why`, `thread A  # why`."""
import argparse, base64, fnmatch, io, json, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import connected  # noqa: E402
from seams import basis, flat, seen, within  # noqa: E402

LONG, WIDE = 7.0, 2.8  # pixels: an edge shorter than this, or a face narrower, is a small thing's: it has no room for a bevel


def load(path):
    d = json.load(open(path)); t = d["textures"][0]; img = np.asarray(Image.open(io.BytesIO(base64.b64decode(t["source"].split(",")[1]))).convert("RGB"), float)
    k = np.array([img.shape[1] / d["resolution"]["width"], img.shape[0] / d["resolution"]["height"]]); out = []
    for e in d["elements"]:
        if e.get("type") != "mesh":
            continue
        o = np.array(e.get("origin", [0, 0, 0]), float); r = np.radians(e.get("rotation", [0, 0, 0])); (cx, cy, cz), (sx, sy, sz) = np.cos(r), np.sin(r)
        R = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
        V = {n: R @ np.array(v, float) + o for n, v in e["vertices"].items()}
        for f in e["faces"].values():
            P, U = np.array([V[n] for n in f["vertices"]]), np.array([f["uv"][n] for n in f["vertices"]], float) * k
            if len(P) < 3:
                continue
            c = np.cross(P[1] - P[0], P[2] - P[0])
            if np.linalg.norm(c) < 1e-6:
                continue
            if len(P) == 4:  # Blockbench keeps a quad's corners in any order
                u, v = basis(c / np.linalg.norm(c)); q = P - P.mean(0); order = np.argsort(np.arctan2(q @ v, q @ u)); P, U = P[order], U[order]
                n = np.cross(P[1] - P[0], P[2] - P[1]); n = n if np.linalg.norm(n) > 1e-6 else np.cross(P[2] - P[1], P[3] - P[2])
            else:
                n = c
            out.append(dict(name=e["name"], P=P, U=U, n=n / np.linalg.norm(n)))
    return out, img


def outward(F):
    """Each face's normal out of its piece: a point a hair before it, not behind it, is outside (rays counted against the piece's own faces)."""
    by = {}
    for f in F:
        by.setdefault(f["name"], []).append(f)
    for fs in by.values():
        T = tris(fs)
        for f in fs:
            m = f["P"][:3].mean(0) * 0.96 + f["P"].mean(0) * 0.04
            if hits(m + f["n"] * 1e-3, f["n"] + np.array([1e-4, 2.1e-4, 1.3e-4]), T).size % 2:
                f["n"] = -f["n"]
    return by


def tris(fs):
    return np.array([(f["P"][0], f["P"][k] - f["P"][0], f["P"][k + 1] - f["P"][0]) for f in fs for k in range(1, len(f["P"]) - 1)])


def hits(p, d, T):
    h = np.cross(d, T[:, 2]); det = np.einsum("ij,ij->i", T[:, 1], h); good = np.abs(det) > 1e-9; inv = np.where(good, 1 / np.where(good, det, 1), 0)
    w = p - T[:, 0]; a = np.einsum("ij,ij->i", w, h) * inv; q = np.cross(w, T[:, 1]); b = (q @ d) * inv; t = np.einsum("ij,ij->i", T[:, 2], q) * inv
    return t[good & (a >= 0) & (b >= 0) & (a + b <= 1) & (t > 1e-4)]


def fight(by, T):
    lines, names = [], sorted(by)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            area, at = 0, None
            for f in by[a]:
                for g in by[b]:
                    if f["n"] @ g["n"] < 0.9995 or abs(f["n"] @ (g["P"].mean(0) - f["P"][0])) > 0.02:
                        continue
                    A, B = flat(f["P"], f["n"]), flat(g["P"], f["n"])
                    if len(A) < 3 or len(B) < 3:
                        continue
                    u, v = basis(f["n"]); lo, hi = np.maximum(A.min(0), B.min(0)), np.minimum(A.max(0), B.max(0)); h = f["n"] @ f["P"][0]
                    for x in np.arange(lo[0] + 0.05, hi[0], 0.2):
                        for y in np.arange(lo[1] + 0.05, hi[1], 0.2):
                            q = np.array([x, y])
                            if within(A, q, 0) and within(B, q, 0) and seen(x * u + y * v + h * f["n"], f["n"], T):
                                area += 0.04; at = x * u + y * v + h * f["n"]
            if area > 0.15:
                lines.append(("fight", a, b, f"{area:.1f} square px in one plane, near x {at[0]:.0f} y {at[1]:.0f} z {at[2]:.0f}"))
    return lines


def square(by, T):
    found = {}
    every = np.concatenate([f["P"] for fs in by.values() for f in fs]); along = np.eye(3)[np.argmax(np.ptp(every, 0))]  # bevels are on the long sides only, "not in the front and back" (the user)
    for name, fs in by.items():
        for i, f in enumerate(fs):
            for g in fs[i + 1:]:
                if abs(f["n"] @ g["n"]) > 0.3:
                    continue
                for a, b in zip(f["P"], np.roll(f["P"], -1, 0)):
                    L = np.linalg.norm(b - a)
                    if L < 0.5:
                        continue
                    d = (b - a) / L
                    if abs(d @ along) < 0.7:
                        continue
                    for x, y in zip(g["P"], np.roll(g["P"], -1, 0)):
                        if np.linalg.norm(np.cross(x - a, d)) > 0.03 or np.linalg.norm(np.cross(y - a, d)) > 0.03:
                            continue
                        lo, hi = max(0, min((x - a) @ d, (y - a) @ d)), min(L, max((x - a) @ d, (y - a) @ d))
                        if hi - lo < 0.5:
                            continue
                        wide = [max(np.linalg.norm(np.cross(p - a, d)) for p in q["P"]) for q in (f, g)]
                        out = f["n"] + g["n"]; mid = (f["P"].mean(0) + g["P"].mean(0)) / 2
                        if min(wide) < WIDE or (a - mid) @ out < 0:
                            continue
                        out = out / np.linalg.norm(out)
                        run = sum(0.5 for t in np.arange(lo + 0.25, hi, 0.5) if seen(a + d * t + out * 0.03, out, T))
                        at = found.setdefault((name, tuple(np.round(np.abs(d), 1)), tuple(np.round(out, 1))), [0, a + d * (lo + hi) / 2]); at[0] += run
    return [("square", n, "", f"{r:.0f} px along {tuple(float(c) for c in d)}, looks {tuple(float(c) + 0.0 for c in o)}, near x {w[0]:.0f} y {w[1]:.0f}") for (n, d, o), (r, w) in found.items() if r >= LONG]


def turn(a, b):
    return a[0] * b[1] - a[1] * b[0]


def pixels(f, img, part=1):
    """(pixel, its place in the world) for every pixel whose middle is on the face; with `part`, for every such share of a pixel."""
    U, P = f["U"], f["P"]; best = max(((i, j) for i in range(1, len(U)) for j in range(i + 1, len(U))), key=lambda ij: abs(turn(U[ij[0]] - U[0], U[ij[1]] - U[0])))
    M = np.array([U[best[0]] - U[0], U[best[1]] - U[0]]).T
    if abs(np.linalg.det(M)) < 1e-6:
        return []
    M = np.linalg.inv(M); s = np.sign(sum(turn(a, b) for a, b in zip(U - U[0], np.roll(U, -1, 0) - U[0]))); lo, hi = np.floor(U.min(0)).astype(int), np.ceil(U.max(0)).astype(int); out = []
    for j in range(lo[1] * part, hi[1] * part):
        for i in range(lo[0] * part, hi[0] * part):
            q = np.array([(i + 0.5) / part, (j + 0.5) / part]); x, y = i // part, j // part
            if all(s * turn(b - a, q - a) >= -1e-6 for a, b in zip(U, np.roll(U, -1, 0))):
                w = M @ (q - U[0]); out.append(((x % img.shape[1], y % img.shape[0]), P[0] + w[0] * (P[best[0]] - P[0]) + w[1] * (P[best[1]] - P[0])))
    return out


def painted(by, T, img):
    lum = img @ (0.3, 0.59, 0.11); warm = (img[..., 0] - img[..., 2] > 110) & (img[..., 0] > 200); lines = []; every = [f for fs in by.values() for f in fs]; Ts = {n: tris(fs) for n, fs in by.items()}
    for name, fs in by.items():
        ends = {}
        flats, whole = {}, True
        for f in fs:
            (x0, y0), (x1, y1) = np.floor(f["U"].min(0)).astype(int), np.ceil(f["U"].max(0)).astype(int)
            if abs(f["n"][1]) < 0.6 and warm[y0:y1, x0:x1].any():  # followed to a tenth of a pixel: a face can end in a strip of the next row
                S = pixels(f, img, 12); y = [w[1] for q, w in S if warm[q[1], q[0]]]
                if y and any(seen(w, f["n"], T) for q, w in S[::7] if warm[q[1], q[0]]):
                    k = (tuple(np.round(f["n"], 1)[[0, 2]] > 0), tuple(np.round(f["n"], 1)[[0, 2]] < 0)); ends[k] = min(min(y), ends.get(k, 1e9)); whole = whole and len(y) == len(S)
            for q, w in pixels(f, img):
                flats.setdefault((tuple(np.round(f["n"], 2)), round(float(f["n"] @ f["P"][0]), 1)), {})[q] = (w, f["n"])
        for key, px in flats.items():
            todo = set(px)
            while todo:
                blob, stack = [], [todo.pop()]
                while stack:
                    q = stack.pop(); blob.append(q)
                    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        r = (q[0] + d[0], q[1] + d[1])
                        if r in todo and abs(lum[r[1], r[0]] - lum[q[1], q[0]]) < 3:
                            todo.discard(r); stack.append(r)
                ring = [lum[r[1], r[0]] for q in blob for d in ((1, 0), (-1, 0), (0, 1), (0, -1)) for r in [(q[0] + d[0], q[1] + d[1])] if r in px and r not in blob]
                own = lum[blob[0][1], blob[0][0]]
                if not 3 <= len(blob) <= 40 or len(ring) < 3 or own > 0.62 * np.median(ring):
                    continue
                over, part = {}, False
                for q in blob:
                    w, n = px[q]
                    u, v = basis(n)
                    for other, To in Ts.items():  # the pixel's four quarters: a part may end in the middle of a row
                        c = sum(bool(t.size and t.min() < 5) for a, b in ((-0.3, -0.3), (-0.3, 0.3), (0.3, -0.3), (0.3, 0.3)) for t in [hits(w + u * a + v * b + n * 0.01, n + 1e-4, To)]) if other != name else 0
                        if c:
                            over[q] = other; part = part or c < 4; break
                if over and (part or len(over) < len(blob)):
                    w = np.mean([px[q][0] for q in blob], 0); lines.append(("cut", name, max(set(over.values()), key=list(over.values()).count), f"{len(over)} of {len(blob)} dark pixels covered, at x {w[0]:.0f} y {w[1]:.0f}"))
        if ends:  # and is it on every side it can be seen from, at that height
            mid = min(ends.values()) + 0.5
            bare = [f for f in fs if abs(f["n"][1]) < 0.6 and f["P"][:, 1].min() < mid - 0.3 and f["P"][:, 1].max() > mid + 0.3 and (tuple(np.round(f["n"], 1)[[0, 2]] > 0), tuple(np.round(f["n"], 1)[[0, 2]] < 0)) not in ends and seen(f["P"].mean(0) * (1, 0, 1) + (0, mid, 0), f["n"], T)]
            if bare:
                lines.append(("tip", name, "", f"its bright colour is missing on {len(bare)} of its sides"))
        if ends and not whole and max(ends.values()) - min(ends.values()) > 0.11:
            lines.append(("tip", name, "", f"its bright colour ends {max(ends.values()) - min(ends.values()):.1f} px lower on one side than on another"))
    return lines


def part_in(P, x, y):
    """What of an outline, in pixels, lies in one pixel."""
    for axis, c, keep in ((1, y, 1), (1, y + 1, -1), (0, x, 1), (0, x + 1, -1)):
        out = []
        for a, b in zip(P, np.roll(P, -1, 0)):
            p, q = (a[axis] - c) * keep, (b[axis] - c) * keep
            if p >= 0:
                out.append(a)
            if p * q < 0:
                out.append(a + (b - a) * p / (p - q))
        if len(out) < 3:
            return None
        P = np.array(out)
    return P


def thread(path):
    doc = json.load(open(path)); tex = connected.textures(doc); lines = []
    for e in doc["elements"]:
        got, n = {}, 0
        for _, uv, t in connected.mesh_faces(e) if e.get("type") == "mesh" else connected.cube_faces(e):
            if tex[t] is None:
                continue
            P = np.asarray(uv, float) * tex[t][1:]; a, b = np.floor(P.min(0) + 1e-6).astype(int), np.ceil(P.max(0) - 1e-6).astype(int)
            for y in range(a[1], b[1]):
                for x in range(a[0], b[0]):
                    Q = part_in(P, x, y)
                    if Q is not None:
                        lo, hi = got.get((t, x, y), (Q.min(0), Q.max(0))); got[t, x, y] = np.minimum(lo, Q.min(0)), np.maximum(hi, Q.max(0))
        for (t, x, y), (lo, hi) in got.items():
            for axis in (0, 1):
                if hi[axis] - lo[axis] < 0.34 and hi[1 - axis] - lo[1 - axis] > 0.6:
                    step = 1 if hi[axis] > (x, y)[axis] + 0.99 else -1; k = (t, x + step, y) if axis == 0 else (t, x, y + step); im = tex[t][0]
                    n += k in got and np.abs(im[y, x][:3] - im[k[2], k[1]][:3]).sum() >= 9
        if n:
            lines.append(("thread", e["name"], "", f"{n} pixels along its edges are a thread of another colour"))
    return lines


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); ap.add_argument("models", nargs="+"); ap.add_argument("-v", action="store_true"); o = ap.parse_args(); bad = 0
    for path in o.models:
        allow, f = [], os.path.splitext(path)[0] + ".allow"
        for l in open(f) if os.path.exists(f) else ():
            l = l.split("#")[0].strip()
            if l.split(" ")[0] in ("square", "fight", "cut", "tip", "thread"):
                rule, rest = l.split(" ", 1); allow.append((rule, *[s.strip() for s in (rest + "|").split("|")][:2]))
        F, img = load(path); by = outward(F); T = tris(F)
        ok = lambda l: any(l[0] == r and fnmatch.fnmatch(l[1], a) and fnmatch.fnmatch(l[2], b or "*") for r, a, b in allow)
        L = [l for l in square(by, T) + fight(by, T) + painted(by, T, img) + thread(path) if o.v or not ok(l)]; bad += len(L)
        print(f"{os.path.basename(path)}: {len(L)} unfinished")
        for l in L:
            print(f"   {l[0]:7}{l[1]}{' | ' + l[2] if l[2] else ''}: {l[3]}{'  (allowed)' if ok(l) else ''}")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
