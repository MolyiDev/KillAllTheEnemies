#!/usr/bin/env python3
"""python3 tools/models/seated.py <model.bbmodel> "Fitting:Holder:axis" ...    does every fitting stand whole on ONE flat of what holds it?

    python3 tools/models/seated.py Jackhammer.bbmodel "Throttle Shoe:Head:0" "Bolts:Flange:0" "Exhaust:Shell:1"      axis: the one it stands along, 0 = x, 1 = y, 2 = z

For each: the flat it stands on, how much of that flat shows round it (the least, in pixels; under 0 it hangs over an edge) and how deep it is sunk. A fitting is a shoe, a lug, a rivet, a bolt, a collar on a face; what goes right round a
bar is judged by eye. Name every fitting of the model: no other check sees one that hangs over a bevel with air under it (the user, 2026-12-29: the Jackhammer's throttle, then found on the Scythe's collars and the Pan's rivet)."""
import json, os, sys
import numpy as np
STANDS = [(a, b, int(c)) for a, b, c in (q.split(":") for q in sys.argv[2:])]
if not STANDS:
    sys.exit(__doc__)
doc = json.load(open(sys.argv[1]))


def faces(name):
    out = []
    for e in doc["elements"]:
        if e["name"].split(" (")[0] == name:
            V = {k: np.array(v, float) + e["origin"] for k, v in e["vertices"].items()}
            out += [np.array([V[k] for k in f["vertices"]]) for f in e["faces"].values()]
    return out


def apart(P):
    """Lots of faces that share corners: four bolts are four."""
    lots = []
    for f in P:
        keys = {tuple(np.round(v, 2)) for v in f}; same = [q for q in lots if q[0] & keys]
        for q in same: lots.remove(q); keys |= q[0]
        lots.append((keys, [f] + [g for q in same for g in q[1]]))
    return [np.unique(np.round(np.concatenate(q[1]), 3), axis=0) for q in lots]


def hull(P):
    """The outline of some points in a plane, going round against the clock."""
    P, turn = sorted(map(tuple, np.round(P, 4))), lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    half = []
    for way in (P, P[::-1]):
        row = []
        for q in way:
            while len(row) > 1 and turn(row[-2], row[-1], q) <= 1e-6: row.pop()
            row.append(q)
        half += row[:-1]
    return np.array(half)


for name, holder, axis in STANDS:
    flats = []
    for f in faces(holder):
        n = np.cross(f[1] - f[0], f[2] - f[0]); n = n / np.linalg.norm(n)
        if abs(n[axis]) > 0.999: flats.append((f[0][axis], f))
    for P in ([np.concatenate(faces(name))] if name in ("Latch", "Throttle", "Plug", "Plug Ring", "Throttle Shoe") else apart(faces(name))):
        lo, hi = P[:, axis].min(), P[:, axis].max(); other = [k for k in range(3) if k != axis]
        level = min({round(q, 3) for q, _ in flats}, key=lambda q: 0 if lo - 0.6 <= q <= hi else min(abs(q - lo), abs(q - hi)))
        own = np.concatenate([f for q, f in flats if abs(q - level) < 0.01])[:, other]
        if not (np.abs(P[:, axis] - level) < 1.05).any():
            print(f"{name:14s} on {holder:14s}: SUNK INTO it, not standing on a flat: look from three angles, or measure as GunRemakes/Scythe/seated.py does"); continue
        ring = hull(own); deep = np.abs(P[:, axis] - level); foot = P[deep < (0.6 if (deep < 0.6).any() else 1.05)][:, other]      # the flat's outline, and the fitting's points within a pixel of it
        room = min(min((b[0] - a[0]) * (foot[:, 1] - a[1]) - (b[1] - a[1]) * (foot[:, 0] - a[0])) / np.linalg.norm(b - a) for a, b in zip(ring, np.roll(ring, -1, 0)))
        print(f"{name:14s} on {holder:14s} at {np.round(P.mean(0), 1).tolist()}: {room:5.2f} px of the flat round it, {'sunk' if lo < level < hi else 'touching' if min(abs(lo - level), abs(hi - level)) < 0.02 else 'CLEAR OF IT'}")
