#!/usr/bin/env python3
"""Finds joins that read as a mistake: two pieces that meet with their sides ALMOST level, one a sliver out of the other.
    python3 tools/models/seams.py <model.bbmodel> [...] [--px 0.45] [-v]
The SCAR's back sight (2026-12-27): its legs stood 0.35 pixels out of the base they stand on and 0.06 out of the rail; check.py, which looks for gaps and pieces that
go through, passed it. Where two pieces meet, their sides are one plane, or one stands plainly proud (half a pixel or more).
Only what is seen from outside counts. Each line: the two pieces, how far one is out of the other in pixels, which way that side looks, how long they run side by side.
A line is allowed in <model>.allow as `sliver A | B  # why`."""
import argparse, fnmatch, json, os, sys
import numpy as np


def pieces(path):
    d = json.load(open(path)); out = {}
    for e in d["elements"]:
        if e.get("type") != "mesh":
            continue
        o = np.array(e.get("origin", [0, 0, 0]), float); r = np.radians(e.get("rotation", [0, 0, 0]))
        cx, cy, cz = np.cos(r); sx, sy, sz = np.sin(r)
        R = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
        V = {k: R @ np.array(v, float) + o for k, v in e["vertices"].items()}
        mid = np.mean(list(V.values()), 0)
        for f in e["faces"].values():
            P = np.array([V[k] for k in f["vertices"]])
            if len(P) < 3:
                continue
            n = np.linalg.svd(P - P.mean(0))[2][2]
            c = np.cross(P[1] - P[0], P[2] - P[0])
            if np.linalg.norm(c) < 1e-6:
                continue
            n = n if n @ c > 0 else -n
            out.setdefault(e["name"], []).append((n, float(n @ P.mean(0)), P))
    return out


def flat(P, n):
    """The face as a convex outline on its own plane, counterclockwise."""
    a = np.eye(3)[np.argmin(np.abs(n))]; u = np.cross(n, a); u /= np.linalg.norm(u); v = np.cross(n, u)
    pts = sorted({(round(float(p @ u), 5), round(float(p @ v), 5)) for p in P})
    def half(points):
        h = []
        for q in points:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (q[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (q[0] - h[-2][0]) <= 0:
                h.pop()
            h.append(q)
        return h[:-1]
    return np.array(half(pts) + half(pts[::-1]))


def basis(n):
    a = np.eye(3)[np.argmin(np.abs(n))]; u = np.cross(n, a); u /= np.linalg.norm(u)
    return u, np.cross(n, u)


def within(B, q, grow=0.02):
    for a, b in zip(B, np.roll(B, -1, 0)):
        e = (b - a) / max(np.linalg.norm(b - a), 1e-9)
        if (q - a) @ np.array([-e[1], e[0]]) < -grow:
            return False
    return True


def seen(p, n, T, up=0.6):
    """Whether anything outside sees this point of a side: rays from it over the half ball it looks into."""
    u, v = basis(n); o = p + n * 0.015; free = 0
    for tilt in (0.35, 0.8, 1.2):
        for k in range(8):
            a = k * np.pi / 4 + tilt; d = n * np.cos(tilt) + (u * np.cos(a) + v * np.sin(a)) * np.sin(tilt)
            h = np.cross(d, T[:, 2]); det = np.einsum("ij,ij->i", T[:, 1], h); good = np.abs(det) > 1e-9; inv = np.where(good, 1 / np.where(good, det, 1), 0)
            w = o - T[:, 0]; a1 = np.einsum("ij,ij->i", w, h) * inv; q = np.cross(w, T[:, 1]); b1 = (q @ d) * inv; t = np.einsum("ij,ij->i", T[:, 2], q) * inv
            free += not np.any(good & (a1 >= -1e-6) & (b1 >= -1e-6) & (a1 + b1 <= 1 + 1e-6) & (t > 1e-3))
    return free >= 4


STEP = 0.2


def slivers(ps, most):
    names = sorted(ps); found = {}
    T = np.array([(P[0], P[k] - P[0], P[k + 1] - P[0]) for F in ps.values() for _, _, P in F for k in range(1, len(P) - 1)])
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            for n, d, P in ps[a]:
                for m, e, Q in ps[b]:
                    if n @ m < 0.9995:
                        continue
                    off = d - float(n @ Q.mean(0))
                    if not 0.02 < abs(off) < most:
                        continue
                    A, B = flat(P, n), flat(Q, n)
                    if len(A) < 3 or len(B) < 3:
                        continue
                    out, low, h = (A, B, float(n @ Q.mean(0))) if off > 0 else (B, A, d)
                    u, v = basis(n); run = 0
                    for x, y in zip(out, np.roll(out, -1, 0)):  # along the edge of the one that stands out: is the other's side beside it, and seen?
                        L = np.linalg.norm(y - x); away = np.array([(y - x)[1], -(y - x)[0]]) / max(L, 1e-9)
                        for t in np.arange(STEP / 2, L, STEP):
                            q = x + (y - x) * t / L + away * 0.08
                            if within(low, q) and seen(q[0] * u + q[1] * v + h * n, n, T):
                                run += STEP
                    if run >= 0.6:
                        k = (a, b, tuple(np.round(np.abs(n), 1)))
                        if k not in found or found[k][1] < run:
                            found[k] = (abs(off), run, n)
    return [(a, b, o, r, n) for (a, b, _), (o, r, n) in found.items()]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("models", nargs="+"); ap.add_argument("--px", type=float, default=0.45); ap.add_argument("-v", action="store_true")
    o = ap.parse_args(); bad = 0
    for path in o.models:
        allow = []
        f = os.path.splitext(path)[0] + ".allow"
        if os.path.exists(f):
            for l in open(f):
                l = l.split("#")[0].strip()
                if l.startswith("sliver") and "|" in l:
                    allow.append([s.strip() for s in l[6:].split("|")])
        ok = lambda a, b: any(fnmatch.fnmatch(a, x) and fnmatch.fnmatch(b, y) or fnmatch.fnmatch(b, x) and fnmatch.fnmatch(a, y) for x, y in allow)
        S = sorted((s for s in slivers(pieces(path), o.px) if o.v or not ok(s[0], s[1])), key=lambda s: -s[3]); bad += len(S)
        print(f"{os.path.basename(path)}: {len(S)} slivers")
        for a, b, off, run, n in S:
            print(f"   {a} | {b}: {off:.2f} px out, looks {[round(float(c), 1) + 0.0 for c in n]}, {run:.1f} px long{'  (allowed)' if ok(a, b) else ''}")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
