#!/usr/bin/env python3
"""python3 tools/models/overlaps.py <model.bbmodel> ... [--least 0.3]    which parts of a model share space, the deepest first

The user, 2026-12-29, on the Lawn Mower's silencer in the engine's plate and its tank in the engine's cover: "They are overlaping instead of being made to be on joint with each other." No other check lists that (check.py's `through` wants a
piece out of the far side). For each pair: how deep they are in each other (pixels), and how much of the smaller one's corners lie in the other.
The list is READ, not driven to nought: a joint made for it is right (a shaft in its collar, a shoe sunk half a pixel in its flat, a grip's end in the frame, a hoop round a bar). Wrong: two bodies that only bite into each other's edge or corner:
they stand clear with an even gap, or meet at a flange, a collar, a neck, a seat.
A part's loose shells are taken one by one, each as the solid round its corners: a bent or hollow one says more than there is (marked ~): look at those."""
import itertools, json, sys
import numpy as np


def shells(e):
    """The part's loose shells: (corners, face normals, edge ways, is it bulging everywhere)."""
    V = {k: np.array(v, float) + e.get("origin", [0, 0, 0]) for k, v in e["vertices"].items()}; key = {k: tuple(np.round(v, 2)) for k, v in V.items()}; lots = []
    for f in e["faces"].values():
        ks = {key[k] for k in f["vertices"]}; same = [q for q in lots if q[0] & ks]
        for q in same: lots.remove(q); ks |= q[0]
        lots.append((ks, [f["vertices"]] + [g for q in same for g in q[1]]))
    for ks, fs in lots:
        P = np.array(sorted(ks)); eq, ways = [], []
        for vs in fs:
            q = np.array([key[k] for k in vs]); ways += list(q - np.roll(q, 1, 0))
            n = sum(np.cross(q[i] - q[0], q[i + 1] - q[0]) for i in range(1, len(q) - 1)); z = np.linalg.norm(n)
            if z > 1e-6: eq += [(*(w * n / z), -(w * n / z) @ q[0]) for w in (1, -1)]
        for k in range(3): eq += [(*np.eye(3)[k], -P[:, k].max()), (*-np.eye(3)[k], P[:, k].min())]          # its box too: a shell with a face left out
        eq = np.array(eq); out = (P @ eq[:, :3].T + eq[:, 3]).max(0); eq = np.unique(np.round(eq[out < 0.05], 3), axis=0)          # the planes that all of it lies behind
        E = np.array(ways); E = E / np.maximum(np.linalg.norm(E, axis=1), 1e-9)[:, None]; E = np.unique(np.round(E * np.where(E[:, :1] < 0, -1, 1), 2), axis=0)
        inside = (eq[:, :3] @ P.T + eq[:, 3:]).max(0) < -0.15          # corners sunk under the outline: a bent or hollow part
        yield P, np.unique(eq[:, :3], axis=0), E, eq, not inside.any()


def deep(a, b):
    if (a[0].min(0) > b[0].max(0)).any() or (b[0].min(0) > a[0].max(0)).any(): return -1.0
    axes = [a[1], b[1]]
    if len(a[2]) * len(b[2]) < 40000:
        c = np.cross(a[2][:, None], b[2][None]).reshape(-1, 3); n = np.linalg.norm(c, axis=1); axes.append(np.unique(np.round(c[n > 1e-3] / n[n > 1e-3][:, None], 2), axis=0))
    A = np.vstack(axes); p, q = A @ a[0].T, A @ b[0].T
    return float(np.minimum(p.max(1) - q.min(1), q.max(1) - p.min(1)).min())


def share(a, b):
    """Of a's corners, how many lie in b."""
    return float(((b[3][:, :3] @ a[0].T + b[3][:, 3:]).max(0) < -0.02).mean())


if __name__ == "__main__":
    args = sys.argv[1:]; least = 0.3
    if "--least" in args: i = args.index("--least"); least = float(args[i + 1]); del args[i:i + 2]
    for path in args or sys.exit(__doc__):
        parts = {}
        for e in json.load(open(path))["elements"]:
            if "vertices" in e: parts.setdefault(e["name"].split(" (")[0], []).extend(shells(e))
        out = []
        for x, y in itertools.combinations(parts, 2):
            best = max(((deep(a, b), a, b) for a in parts[x] for b in parts[y]), key=lambda q: q[0], default=(-1,))
            if best[0] >= least: d, a, b = best; out.append((d, x, y, max(share(a, b), share(b, a)), a[4] and b[4]))
        print(f"== {path.split('/')[-1]}: {len(out)} pairs share more than {least} px")
        for d, x, y, s, sure in sorted(out, reverse=True, key=lambda q: q[0]): print(f"   {d:5.2f} px{' ' if sure else '~'} {x} | {y}   ({s * 100:.0f}% of the smaller's corners inside)")
