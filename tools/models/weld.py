#!/usr/bin/env python3
"""Lays a model's faces on ONE pixel grid they share round every edge (`lay_piece`), and, for a finished file whose generator is lost, carries its paint over.

**A model that can be built again is PAINTED on the grid, never carried** (Models.md 135; Relics/laid.py): carried paint has no sliced pixels, but its bands still do not
meet round a corner, and the user sent it back.

    python3 tools/models/weld.py <in.bbmodel> <out.bbmodel> [--map in_emissive.png out_emissive.png] [--keep "Piece" ...] [--flat "Piece" ...] [--fold "Piece" ...] [--spread 2]

    from weld import weld                    # in a kit: tools/models on sys.path
    uvs, maps, report = weld(faces, maps)    # faces: dicts of verts (n x 3), uv (n x 2, in pixels of maps[0]), piece, and optionally keep=True

THE FAULT (the user, 2026-12-23: "The pixels on their texture don't really connect with each other and are cutted out"): each flat was drawn on a
pixel grid of its own, centred on itself, so an edge sliced through pixels and its two sides shared no row and no column.

WHAT IT DOES, the shape never touched, no triangle added:
1. A four-sided face (or the two triangles of a twisted one) becomes a WHOLE number of pixels wide and tall, and the edge two faces share gets
   the same number on both. Opposite edges of a face take one number too, so a whole ring of faces agrees all the way round and rows and columns
   run on over every edge. (The "grid unwrap" of github.com/noio/Pixel-Unwrapper, for rings.) Pixels stretch a little to do it: a ring's
   edges join one number only while the longest is under `spread` times the shortest.
   PAINT THAT IS LEVEL STAYS LEVEL (a liquid's line, courses of stone): a face whose rows are level in the world and whose edges are not (a facet
   of a dome, a bent tube) is not squared; its rows become the world's own, one a pixel of height, so they meet its neighbours' at any slope.
2. A face that narrows more than that, and a triangle, keeps square pixels, its corners ON whole pixels and its rows those of its neighbours.
3. Any other flat (a cap, a plate) keeps its picture, brought to a whole number of pixels each way.
4. The paint is carried over from the picture there was, whole columns and rows of it where a face is only stretched (so a thin line stays a line), pixel by
   pixel where it tapers; nothing is painted anew.
5. A line drawn along an edge is mended (a stray gap filled).
6. Only where it is asked for (`--fold`): a pixel that a slanted edge still slices, and that shows it, takes the colour of the pixel it meets over the
   edge: one pixel, folded. Good for one material over a bend (glass); between two it draws teeth along a clean edge, which is why it is off.

What it cannot know: a mark drawn by hand (an eye, a rune, a letter) can lose or gain a row when its face is rounded. Look at each, and give the
piece `--flat` (each flat keeps its one square-pixelled picture, only brought to whole pixels), `--keep` (its pictures stay exactly as they
were) or repaint the mark in the kit. In a kit a face says it itself:
`keep=True`, `flat=True`, `fold=True`; on the command line "*" is every piece. tools/models/connected.py measures before and after.
"""
import argparse
import base64
import io
import json
import math
import sys
from collections import defaultdict

import numpy as np
from PIL import Image

SPREAD = 2.0      # the longest edge of a ring over its shortest, while they still share one number of pixels
LEVEL, LOOSE = 9.0, 36.0  # degrees a level-painted face's row edges, or any other's, may run off its rows and it is still squared
SQUARE = 42.0     # degrees a corner of a four-sided face may be off 90 and still be laid as a rectangle
BEND = 42.0       # degrees two triangles may fold and still be the two halves of one twisted face
STRETCH = 0.45    # of a pixel: how far a corner may lie from the straight stretch and the face is still only stretched
STEP = 24         # the summed difference of r, g, b past which two pixels do not read as one


class Classes:
    """Edges that must be the same number of pixels long."""

    def __init__(self):
        self.up, self.lo, self.hi, self.all = {}, {}, {}, {}

    def add(self, e, long):
        if e not in self.up:
            self.up[e], self.lo[e], self.hi[e], self.all[e] = e, long, long, [long]

    def of(self, e):
        while self.up[e] != e:
            self.up[e] = self.up[self.up[e]]
            e = self.up[e]
        return e

    def join(self, a, b, spread):
        a, b = self.of(a), self.of(b)
        if a == b:
            return True
        lo, hi = min(self.lo[a], self.lo[b]), max(self.hi[a], self.hi[b])
        if hi > max(spread * lo, lo + 0.75):  # a pixel or so apart is always one number
            return False
        self.up[b] = a
        self.lo[a], self.hi[a] = lo, hi
        self.all[a] += self.all.pop(b)
        return True


def angles(p):
    out = []
    for k in range(len(p)):
        a, b = p[k - 1] - p[k], p[(k + 1) % len(p)] - p[k]
        out.append(math.degrees(math.acos(np.clip(a @ b / max(np.linalg.norm(a) * np.linalg.norm(b), 1e-12), -1, 1))))
    return out


def normal(v):
    n = np.zeros(3)
    for j in range(1, len(v) - 1):
        n += np.cross(v[j] - v[0], v[j + 1] - v[0])
    return n / max(np.linalg.norm(n), 1e-12)


class Patch:
    """One laid face: its corners (ids and places), its old uv, its new, its triangles by corner."""

    def __init__(self, ids, at, old, tris, members):
        self.ids, self.at, self.old, self.tris, self.members = list(ids), np.asarray(at, float), np.asarray(old, float), tris, members
        self.kind = "flat"
        self.new = None
        n = len(self.ids)
        self.edges = [(a, (a + 1) % n, None) for a in range(n)]  # corners along its outline, and a corner inside of each edge (None: its middle)


def whole(x, least=1):
    return max(least, int(math.floor(x + 0.5)))


def level(at, old, up):
    """Do the picture's rows run level in the world, on a face steep enough to count them by height?"""
    n = normal(at)  # corners are rounded in a file: solved in the face's own plane, or the hair they stand off it is a slope
    x = (at[1] - at[0]) / max(np.linalg.norm(at[1] - at[0]), 1e-9)
    x = x - (x @ n) * n
    y = np.cross(n, x)
    rel = at - at.mean(0)
    m = np.linalg.lstsq(np.c_[rel @ x, rel @ y, np.ones(len(at))], old, rcond=None)[0]
    down = x * m[0, 1] + y * m[1, 1]
    if np.linalg.norm(down) < 1e-6 or abs(n @ up) > 0.75:
        return False
    down = down / np.linalg.norm(down)
    want = up - (up @ n) * n
    want = want / np.linalg.norm(want)
    return abs(down @ want) > 0.9995 and down @ up < 0


def off_axis(d):
    return math.degrees(math.atan2(min(abs(d[0]), abs(d[1])), max(abs(d[0]), abs(d[1]), 1e-9)))


def squared(poly, up, flat_rows=None):
    """Can this four-sided face be laid as a rectangle with its paint still the right way?"""
    _, c, at, old, _n = poly
    if len(c) != 4 or len(set(c)) != 4 or max(abs(q - 90) for q in angles(at)) > SQUARE:
        return False
    d = old[[1, 2, 3, 0]] - old
    across = abs(d[0][0]) + abs(d[2][0]) + abs(d[1][1]) + abs(d[3][1]) >= abs(d[0][1]) + abs(d[2][1]) + abs(d[1][0]) + abs(d[3][0])
    rows = (d[0], d[2]) if across else (d[1], d[3])
    return max(off_axis(r) for r in rows) <= (LEVEL if (level(at, old, up) if flat_rows is None else flat_rows) else LOOSE)


def flats_of(polys, by_edge, used):
    """{face: the faces of its flat}: those in its plane that carry on its picture."""
    up = {k: k for k in range(len(polys)) if k not in used}

    def of(k):
        while up[k] != k:
            up[k] = up[up[k]]
            k = up[k]
        return k

    for e, ks in by_edge.items():
        if len(ks) != 2 or any(k in used for k in ks) or len(e) != 2:
            continue
        f, g = polys[ks[0]], polys[ks[1]]
        if f[4] @ g[4] > 0.99996 and all(np.abs(f[3][f[1].index(x)] - g[3][g[1].index(x)]).max() < 0.02 for x in e):
            up[of(ks[0])] = of(ks[1])
    out = defaultdict(list)
    for k in up:
        out[of(k)].append(k)
    return {k: g for g in out.values() for k in g}


def one_flat(polys):
    """Several faces of one flat as one patch."""
    at, old, order = {}, {}, []
    for _, c, v, uv, _n in polys:
        for x, a, b in zip(c, v, uv):
            if x not in at:
                order.append(x)
            at[x], old[x] = a, b
    where = {x: k for k, x in enumerate(order)}
    tris, members, seen = [], [], defaultdict(list)
    for i, c, v, uv, _n in polys:
        w = [where[x] for x in c]
        tris += [((w[0], w[j], w[j + 1]), uv[[0, j, j + 1]]) for j in range(1, len(w) - 1)]
        members.append((i, w))
        for j in range(len(w)):
            a, b = w[j], w[(j + 1) % len(w)]
            seen[frozenset((a, b))].append((a, b, w[(j + 2) % len(w)]))
    p = Patch(order, [at[x] for x in order], [old[x] for x in order], tris, members)
    p.edges = [v[0] for v in seen.values() if len(v) == 1]
    p.group = True
    return p


def lay_piece(faces, idx, px, spread, keep, up=np.array([0.0, 1.0, 0.0]), flat=False):
    """The patches of one piece, each with its new corners in pixels."""
    ids = {}

    def number(p):
        k = tuple(np.round(np.asarray(p, float) * px * 50).astype(int))
        for d in ((0, 0, 0),):
            if k in ids:
                return ids[k]
        for near in ids:  # within a rounding of it
            if max(abs(near[0] - k[0]), abs(near[1] - k[1]), abs(near[2] - k[2])) <= 1:
                return ids[near]
        ids[k] = len(ids)
        return ids[k]

    polys = []
    for i in idx:
        v = np.asarray(faces[i]["verts"], float)
        polys.append((i, [number(p) for p in v], v * px, np.asarray(faces[i]["uv"], float), normal(v)))
    patches, used = [], set()
    # the two halves of a twisted (or merely cut) four-sided face
    by_edge = defaultdict(list)
    for k, (_, c, *_rest) in enumerate(polys):
        for a, b in zip(c, c[1:] + c[:1]):
            by_edge[frozenset((a, b))].append(k)
    if not keep and not flat:
        pairs = []
        for e, ks in by_edge.items():
            if len(ks) != 2 or len(e) != 2:
                continue
            f, g = polys[ks[0]], polys[ks[1]]
            if len(f[1]) != 3 or len(g[1]) != 3 or len(set(f[1])) != 3 or len(set(g[1])) != 3:
                continue
            bend = math.degrees(math.acos(np.clip(f[4] @ g[4], -1, 1)))
            if bend > BEND:
                continue
            k = next(j for j in range(3) if f[1][j] not in e)
            a, b, c = f[1][k], f[1][(k + 1) % 3], f[1][(k + 2) % 3]
            d = next(x for x in g[1] if x not in e)
            if d == a:
                continue
            P = np.array([f[2][k], f[2][(k + 1) % 3], g[2][g[1].index(d)], f[2][(k + 2) % 3]])
            off = max(abs(q - 90) for q in angles(P))
            if off <= SQUARE and abs(sum(angles(P)) - 360) < 25:
                old = carried(f[3][[k, (k + 1) % 3, (k + 2) % 3]], P)
                flat_rows = level(f[2], f[3], up) and level(g[2], g[3], up)
                if squared((0, [a, b, d, c], P, old, None), up, flat_rows):
                    pairs.append((off + bend * 0.5, ks[0], ks[1], k, d))
        for _, i, j, k, d in sorted(pairs):
            if i in used or j in used:
                continue
            f, g = polys[i], polys[j]
            m = g[1].index(d)
            corners = [f[1][k], f[1][(k + 1) % 3], d, f[1][(k + 2) % 3]]
            at = [f[2][k], f[2][(k + 1) % 3], g[2][m], f[2][(k + 2) % 3]]
            gb, gc = g[1].index(corners[1]), g[1].index(corners[3])
            # each half keeps its own old picture: `olds` by triangle
            p = Patch(corners, at, np.zeros((4, 2)), [((0, 1, 3), f[3][[k, (k + 1) % 3, (k + 2) % 3]]), ((1, 2, 3), g[3][[gb, m, gc]])],
                      [(f[0], [corners.index(x) for x in f[1]]), (g[0], [corners.index(x) for x in g[1]])])
            # one frame for the pair: the second half's old uv carried over the shared edge
            p.old = carried(f[3][[k, (k + 1) % 3, (k + 2) % 3]], P=np.array(at))
            patches.append(p)
            used |= {i, j}
    grouped = flats_of(polys, by_edge, used) if not keep else {}
    for group in {id(g): g for g in grouped.values()}.values():
        if flat or len(group) > 1 and not all(squared(polys[k], up) for k in group):
            patches.append(one_flat([polys[k] for k in group]))
            used |= set(group)
    for k, (i, c, v, uv, n) in enumerate(polys):
        if k in used:
            continue
        tris = [((0, j, j + 1), uv[[0, j, j + 1]]) for j in range(1, len(c) - 1)]
        patches.append(Patch(c, v, uv, tris, [(i, list(range(len(c))))]))
    if keep:
        for p in patches:
            p.kind, p.new = "keep", p.old - np.floor(p.old.min(0) + 1e-3)
        return patches
    # ---------------------------------------------------------------- how many pixels each edge is
    cl = Classes()
    edge = lambda p, a: frozenset((p.ids[a], p.ids[(a + 1) % len(p.ids)]))
    long = lambda p, a: float(np.linalg.norm(p.at[(a + 1) % len(p.ids)] - p.at[a]))
    todo = []
    for p in patches:
        n = len(p.ids)
        if len(set(p.ids)) != n or getattr(p, "group", False):
            continue
        for a in range(n):
            cl.add(edge(p, a), long(p, a))
        if n == 4 and (len(p.members) == 2 or squared((0, p.ids, p.at, p.old, None), up)):
            d = p.old[[1, 2, 3, 0]] - p.old
            # which edges run along the picture's rows: 0 and 2, or 1 and 3
            across = abs(d[0][0]) + abs(d[2][0]) + abs(d[1][1]) + abs(d[3][1]) >= abs(d[0][1]) + abs(d[2][1]) + abs(d[1][0]) + abs(d[3][0])
            p.rows = (0, 2) if across else (1, 3)
            p.cols = (1, 3) if across else (0, 2)
            p.kind = "quad"
            for pair in (p.rows, p.cols):
                x, y = long(p, pair[0]), long(p, pair[1])
                todo.append((max(x, y) / max(min(x, y), 1e-6), p, pair))
        elif n == 3 and not (level(p.at, p.old, up) and min(off_axis(d) for d in p.old[[1, 2, 0]] - p.old if abs(d[0]) > abs(d[1])) > LEVEL if any(abs(d[0]) > abs(d[1]) for d in p.old[[1, 2, 0]] - p.old) else False):
            p.kind = "tri"
    for _, p, pair in sorted(todo, key=lambda q: q[0]):
        cl.join(edge(p, pair[0]), edge(p, pair[1]), spread)
    for p in patches:  # a point's two long sides have the same rows
        if p.kind == "tri":
            d = np.abs(p.old[[1, 2, 0]] - p.old)
            slope = [min(q) / max(max(q), 1e-6) for q in d]
            base = int(np.argmin([s - 1e-3 * long(p, a) for a, s in enumerate(slope)]))
            p.base = base
            cl.join(edge(p, (base + 1) % 3), edge(p, (base + 2) % 3), spread)
    size = {}

    def count(e):
        r = cl.of(e)
        if r not in size:
            size[r] = whole(math.exp(np.mean(np.log(np.maximum(cl.all[r], 1e-3)))))
        return size[r]

    # a face that narrows keeps its middle on a pixel line: both ends odd, or both even
    for p in patches:
        if p.kind != "quad":
            continue
        for pair in (p.rows, p.cols):
            a, b = cl.of(edge(p, pair[0])), cl.of(edge(p, pair[1]))
            if a != b:
                na, nb = count(edge(p, pair[0])), count(edge(p, pair[1]))
                if (na - nb) % 2:
                    big, n = (a, na) if na > nb else (b, nb)
                    mean = math.exp(np.mean(np.log(np.maximum(cl.all[big], 1e-3))))
                    size[big] = n + 1 if mean > n else max(1, n - 1)
    for p in patches:
        lay(p, count, edge)
        if p.kind == "flat" and level(p.at, p.old, up):  # its rows are the world's, so they meet every neighbour's
            v = -(p.at @ up)
            p.new[:, 1] = v - math.floor(v.min() + 1e-3)
    return patches


def carried(uv3, P):
    """The old uv of a twisted face's four corners in the first half's frame (its picture carried flat over the diagonal)."""
    a, b, d = P[0], P[1], P[3]
    e1, e2 = b - a, d - a
    n = np.cross(e1, e2)
    n = n / max(np.linalg.norm(n), 1e-12)
    c = P[2] - a
    c = c - (c @ n) * n
    m = np.stack([e1, e2], axis=1)
    s, t = np.linalg.lstsq(m, c, rcond=None)[0]
    return np.array([uv3[0], uv3[1], uv3[0] + s * (uv3[1] - uv3[0]) + t * (uv3[2] - uv3[0]), uv3[2]])


def lay(p, count, edge):
    """The new corners, in pixels from the patch's own top left."""
    old = p.old
    if p.kind == "quad":
        (r0, r1), (c0, c1) = p.rows, p.cols
        w0, w1, h0, h1 = count(edge(p, r0)), count(edge(p, r1)), count(edge(p, c0)), count(edge(p, c1))
        if w0 != w1 and h0 != h1:
            p.kind = "flat"
        else:
            new = np.zeros((4, 2))
            top = r0 if old[r0][1] + old[(r0 + 1) % 4][1] < old[r1][1] + old[(r1 + 1) % 4][1] else r1
            H, W = max(h0, h1), max(w0, w1)
            for r, w in ((r0, w0), (r1, w1)):
                a, b = r, (r + 1) % 4
                left, right = (a, b) if old[a][0] < old[b][0] else (b, a)
                slack = W - w
                lead = 0
                if slack:
                    o = r1 if r == r0 else r0
                    ol = min(old[o][0], old[(o + 1) % 4][0])
                    oright = max(old[o][0], old[(o + 1) % 4][0])
                    a0, a1 = old[left][0] - ol, oright - old[right][0]
                    share = np.clip(a0 / (a0 + a1), 0, 1) if a0 + a1 > 1e-6 else 0.5
                    lead = int(math.floor(slack * share + 0.5))
                new[left], new[right] = (lead, 0 if r == top else H), (lead + w, 0 if r == top else H)
            if h0 != h1:  # it narrows up its height instead: a side shorter than the other
                for c, h in ((c0, h0), (c1, h1)):
                    a, b = c, (c + 1) % 4
                    up, low = (a, b) if old[a][1] < old[b][1] else (b, a)
                    o = c1 if c == c0 else c0
                    a0 = old[up][1] - min(old[o][1], old[(o + 1) % 4][1])
                    a1 = max(old[o][1], old[(o + 1) % 4][1]) - old[low][1]
                    slack = H - h
                    share = np.clip(a0 / (a0 + a1), 0, 1) if a0 + a1 > 1e-6 else 0.5
                    lead = int(math.floor(slack * share + 0.5)) if slack else 0
                    new[up][1], new[low][1] = lead, lead + h
            p.new = new
            return
    if p.kind == "tri":
        b = p.base
        a, c, t = b, (b + 1) % 3, (b + 2) % 3
        d = old[c] - old[a]
        flat = abs(d[0]) >= abs(d[1])
        u, v = (0, 1) if flat else (1, 0)
        w = count(edge(p, b))
        h_px = abs(old[t][v] - (old[a][v] + old[c][v]) / 2)
        sides = count(edge(p, (b + 1) % 3)), count(edge(p, (b + 2) % 3))
        h = min(sides) if sides[0] == sides[1] and min(sides) <= 1.35 * h_px + 0.5 else whole(h_px)
        lo, hi = (a, c) if old[a][u] < old[c][u] else (c, a)
        span = max(old[hi][u] - old[lo][u], 1e-6)
        tip = math.floor((old[t][u] - old[lo][u]) / span * w * 2 + 0.5) / 2
        new = np.zeros((3, 2))
        down = old[t][v] < (old[a][v] + old[c][v]) / 2
        new[lo][u], new[hi][u], new[t][u] = 0, w, tip
        new[lo][v] = new[hi][v] = h if down else 0
        new[t][v] = 0 if down else h
        new[:, u] -= new[:, u].min() if new[:, u].min() == int(new[:, u].min()) else math.floor(new[:, u].min())
        p.new = new
        return
    # any other flat: its own picture, brought to whole pixels each way
    lo, hi = old.min(0), old.max(0)
    span = np.maximum(hi - lo, 1e-6)
    real = np.array([whole(s) for s in span], float)
    p.kind = "flat"
    p.new = (old - lo) / span * real


# -------------------------------------------------------------------- the paint carried over
def bary(t, q):
    a, b, c = t
    m = np.array([b - a, c - a]).T
    det = m[0, 0] * m[1, 1] - m[0, 1] * m[1, 0]
    if abs(det) < 1e-12:
        return None
    d = q - a
    s = (d[..., 0] * m[1, 1] - d[..., 1] * m[0, 1]) / det
    r = (m[0, 0] * d[..., 1] - m[1, 0] * d[..., 0]) / det
    return np.stack([1 - s - r, s, r], axis=-1)


def sampled(p, maps):
    """The patch's pixels, taken from the old maps: [array H x W x channels] a map, and which pixels are wholly or partly its own."""
    W, H = (int(math.ceil(v - 1e-3)) for v in p.new.max(0))
    W, H = max(1, W), max(1, H)
    if p.kind == "keep":  # copied as it is, the pixels its edges slice too
        x0, y0 = np.floor(p.old.min(0) + 1e-3).astype(int)
        ys, xs = np.clip(np.arange(y0, y0 + H), 0, maps[0].shape[0] - 1), np.clip(np.arange(x0, x0 + W), 0, maps[0].shape[1] - 1)
        return [m[np.ix_(ys, xs)].copy() for m in maps]
    jj, ii = np.mgrid[0:H, 0:W]
    q = np.stack([ii + 0.5, jj + 0.5], axis=-1).astype(float)
    if p.kind == "quad" and max(W, H) > 2:  # the pixels along an edge: what most of the pixel was, so a line drawn along it stays whole
        spots = [(dx, dy) for dx in (-0.3, -0.1, 0.1, 0.3) for dy in (-0.3, 0.0, 0.3)]
        votes = [taken(p, q + np.array(s), maps) for s in spots]
        code = np.stack([v[0].reshape(H, W, -1).astype(np.int64) @ (256 ** np.arange(v[0].reshape(H, W, -1).shape[-1])) for v in votes])
        same = (code[:, None] == code[None]).sum(0)
        pick = same.argmax(0)
        mid = taken(p, q, maps)
        rim = np.zeros((H, W), bool)
        rim[:, [0, -1]] = W > 2
        rim[[0, -1], :] |= H > 2
        return [np.where(rim.reshape(H, W, *(1,) * (m.ndim - 2)), np.take_along_axis(np.stack([v[k] for v in votes]), pick.reshape(1, H, W, *(1,) * (m.ndim - 2)), 0)[0], m) for k, m in enumerate(mid)]
    return taken(p, q, maps)


def taken(p, q, maps):
    H, W = q.shape[:2]
    best, src = np.full((H, W), -np.inf), np.zeros((H, W, 2))
    for corners, uv in p.tris:
        t = p.new[list(corners)]
        w = bary(t, q)
        if w is None:
            continue
        inside = w.min(-1)
        if p.kind == "flat":  # one picture: a pixel sliced by its outline was painted too, and is read where it lies
            c = w
        else:
            c = np.clip(w, 0.02, None)
            c = c / c.sum(-1, keepdims=True)
        take = inside > best
        best = np.where(take, inside, best)
        got = c @ uv
        src = np.where(take[..., None], got, src)
    if p.kind == "flat":  # only from pixels the face touches: past them a tightly packed map holds nothing, or another picture
        mine = touched(p)
        x0, y0 = mine.min(0)
        own = np.zeros(mine.max(0) - (x0, y0) + 1, bool)
        own[mine[:, 0] - x0, mine[:, 1] - y0] = True
        at = np.floor(src).astype(int) - (x0, y0)
        inside = (at >= 0).all(-1) & (at < own.shape).all(-1)
        good = inside.copy()
        good[inside] = own[at[inside][:, 0], at[inside][:, 1]]
        for j, i in zip(*np.nonzero(~good)):
            src[j, i] = mine[((mine + 0.5 - src[j, i]) ** 2).sum(1).argmin()] + 0.5
    out = []
    for m in maps:
        x = np.clip(np.floor(src[..., 0]).astype(int), 0, m.shape[1] - 1)
        y = np.clip(np.floor(src[..., 1]).astype(int), 0, m.shape[0] - 1)
        out.append(m[y, x].copy())
    return out


def touched(p):
    """Every pixel of the old map the patch lies on, however little."""
    got = []
    for _, uv in p.tris:
        n = int(np.ceil(max(np.linalg.norm(uv - np.roll(uv, 1, 0), axis=1)) * 5)) + 2
        a, b = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n))
        on = a + b <= 1 + 1e-9
        a, b = a[on][:, None], b[on][:, None]
        q = uv[0] + a * (uv[1] - uv[0]) + b * (uv[2] - uv[0])
        q = q + (uv.mean(0) - q) * 1e-3  # a corner on a pixel line belongs to the face's own side of it
        got.append(np.floor(q).astype(int))
    return np.unique(np.concatenate(got), axis=0)


# A line one pixel wide stays a line: a face that is only stretched shows, in each new column, ONE old column all the way (rows the same), chosen
# near its place, never skipping one that shows something its neighbours do not, never doubling a line, and going on from the face beside it.
# Sampled pixel by pixel, 5.4 pixels brought to 5 left a slot as a row of dots.
def picks(ideal, code, seen, lo, hi, want_code=None, ends=()):
    """The old column (offset from code's first) each new one shows. code: rows x old columns; seen: which of those pixels are the face's own."""
    n, m = len(ideal), code.shape[1]
    cover = np.clip(np.minimum(np.arange(m) + 1, hi) - np.maximum(np.arange(m), lo), 0, 1)
    rows = np.maximum(seen.sum(0), 1)

    def unlike(a, b):  # share of column a's rows that column b does not show
        both = seen[:, a] & seen[:, b]
        return float((both & (code[:, a] != code[:, b])).sum()) / rows[a]
    near = np.array([[unlike(a, b) if abs(a - b) < 4 else 1.0 for b in range(m)] for a in range(m)])
    line = np.array([min(near[c, c - 1] if c else near[c, min(1, m - 1)], near[c, c + 1] if c < m - 1 else near[c, max(m - 2, 0)]) for c in range(m)])
    alone = np.array([float((seen[:, c] & (code[:, c] != code[:, max(c - 1, 0)]) & (code[:, c] != code[:, min(c + 1, m - 1)])).sum()) / rows[c] for c in range(m)])
    weigh = np.maximum(cover, 0.25)
    place = lambda i, c: pull[i, c] + 0.12 * (c + 0.5 - ideal[i]) ** 2 + 0.25 * (1 - cover[c]) * (cover[c] < 0.5)
    pull = np.zeros((n, m))
    for row, want in ends:  # the paint already laid over the edge at this end: the line goes on where it came from
        for i in range(n):
            by = [c for c in range(m) if abs(c + 0.5 - ideal[i]) < 1.6 and seen[row(c), c]] if want[i] >= 0 else []
            same = [c for c in by if want_code[row(c), c] == want[i]]
            if same:
                pull[i, [c for c in by if c not in same]] += 0.3
    lose = lambda c, l, r: weigh[c] * min(near[c, l] if l is not None else 9, near[c, r] if r is not None else 9) + (weigh[c] * alone[c] if l is not None and r is not None else 0)
    best, back = np.full((n, m), np.inf), np.zeros((n, m), int)
    for c in range(m):
        if abs(c + 0.5 - ideal[0]) < 2.6:
            best[0, c] = place(0, c) + sum(lose(k, None, c) for k in range(c))
    for i in range(1, n):
        for c in range(m):
            if abs(c + 0.5 - ideal[i]) >= 2.6:
                continue
            for s in range(0, 4):
                b = c - s
                if b < 0 or not np.isfinite(best[i - 1, b]):
                    continue
                cost = best[i - 1, b] + place(i, c) + (0.02 + 0.8 * alone[c] + 0.2 * line[c] if s == 0 else sum(lose(k, b, c) for k in range(b + 1, c)))
                if cost < best[i, c] - 1e-9:
                    best[i, c], back[i, c] = cost, b
    ends = [best[-1, c] + sum(lose(k, c, None) for k in range(c + 1, m)) for c in range(m)]
    c = int(np.argmin(ends))
    if not np.isfinite(ends[c]):
        return None
    out = [c]
    for i in range(n - 1, 0, -1):
        c = int(back[i, c])
        out.append(c)
    return np.array(out[::-1])


def stretched(p, wide, tall):
    """(ideal old x of each new column, ideal old y of each new row), or None where the face is more than stretched."""
    new = np.concatenate([p.new[list(c)] for c, _ in p.tris])
    old = np.concatenate([uv for _, uv in p.tris])
    m = np.linalg.lstsq(np.c_[new, np.ones(len(new))], old, rcond=None)[0]
    if abs(m[1, 0]) * tall > STRETCH or abs(m[0, 1]) * wide > STRETCH or m[0, 0] <= 0 or m[1, 1] <= 0:
        return None
    x = lambda i: m[0, 0] * i + m[2, 0] + m[1, 0] * tall / 2
    y = lambda j: m[1, 1] * j + m[2, 1] + m[0, 1] * wide / 2
    if np.abs(x(new[:, 0]) - old[:, 0]).max() > STRETCH or np.abs(y(new[:, 1]) - old[:, 1]).max() > STRETCH:
        return None
    return x(np.arange(wide) + 0.5), y(np.arange(tall) + 0.5)


def plain(m):
    q = m.reshape(*m.shape[:2], -1).astype(np.int64)
    return sum(q[..., k] << (8 * k) for k in range(q.shape[-1]))


def in_order(patches):
    """The patches of a piece one after another over their shared edges, the largest first; each told of those beside it that come before it."""
    edges = {}
    for p in patches:
        p.beside = []
        for a, b, c in p.edges:
            edges.setdefault(frozenset((p.ids[a], p.ids[b])), []).append((p, a, b))
    size = lambda p: -float(np.prod(p.new.max(0) - p.new.min(0)))
    left, done, out = sorted(patches, key=size), set(), []
    near = {id(p): [] for p in patches}
    for sides in edges.values():
        if len(sides) == 2 and sides[0][0] is not sides[1][0]:
            (p, a, b), (q, c, d) = sides
            if p.ids[a] != q.ids[c]:
                c, d = d, c
            near[id(p)].append((q, a, b, c, d))
            near[id(q)].append((p, c, d, a, b))
    for first in left:
        if id(first) in done:
            continue
        line = [first]
        done.add(id(first))
        while line:
            p = line.pop(0)
            p.beside = [((q, c, d), a, b, None) for q, a, b, c, d in near[id(p)] if id(q) in {id(o) for o in out}]
            out.append(p)
            for q, *_ in sorted(near[id(p)], key=lambda n: size(n[0])):
                if id(q) not in done:
                    done.add(id(q))
                    line.append(q)
    return out


def drawn(p, maps):
    wide, tall = (max(1, int(math.ceil(v - 1e-3))) for v in p.new.max(0))
    ideal = None if p.kind == "keep" else stretched(p, wide, tall)
    if ideal is None:
        return sampled(p, maps)
    mine = touched(p)
    x0, y0 = mine.min(0)
    w, h = mine.max(0) - (x0, y0) + 1
    seen = np.zeros((h, w), bool)
    seen[mine[:, 1] - y0, mine[:, 0] - x0] = True
    ys, xs = np.clip(np.arange(y0, y0 + h), 0, maps[0].shape[0] - 1), np.clip(np.arange(x0, x0 + w), 0, maps[0].shape[1] - 1)
    code = np.zeros((h, w), np.uint64)
    for m in maps:
        q = m[np.ix_(ys, xs)].reshape(h, w, -1).astype(np.uint64)
        for k in range(q.shape[-1]):
            code = code * np.uint64(1099511628211) + q[..., k] + np.uint64(1)
    lo, hi = p.old.min(0) - (x0, y0), p.old.max(0) - (x0, y0)
    flat0 = plain(maps[0][np.ix_(ys, xs)])
    sides = {}
    for q, a, b, inside in getattr(p, "beside", ()):  # laid already, over a shared edge
        pa, pb = p.new[a], p.new[b]
        k = int(np.abs(pb - pa).argmin())  # 1: a level edge, its columns meet; 0: an upright one, its rows do
        if abs(pb[k] - pa[k]) > 1e-3:
            continue
        long, size = 1 - k, (wide, tall)[1 - k]
        t = (np.arange(size) + 0.5 - pa[long]) / (pb[long] - pa[long])
        o, oa, ob = q
        d = o.new[ob] - o.new[oa]
        inn = np.array([-d[1], d[0]]) / max(np.linalg.norm(d), 1e-9)
        inn = inn if inn @ (o.new.mean(0) - (o.new[oa] + o.new[ob]) / 2) > 0 else -inn
        at = np.floor(o.new[oa] + d * t[:, None] + inn * 0.5).astype(int)
        H, Wd = o.pix[0].shape[:2]
        got = plain(o.pix[0])[np.clip(at[:, 1], 0, H - 1), np.clip(at[:, 0], 0, Wd - 1)]
        got = np.where((t > 0) & (t < 1), got, -1)
        first = pa[k] < (tall, wide)[1 - k] / 2 if k == 1 else pa[k] < wide / 2
        sides.setdefault(k, []).append((first, got))

    def row_of(first, own):  # the outermost of the face's own pixels in a column, at that end
        where = [np.nonzero(own[:, c])[0] for c in range(own.shape[1])]
        return lambda c: (where[c][0] if first else where[c][-1]) if len(where[c]) else 0
    cx = picks(ideal[0] - x0, code, seen, lo[0], hi[0], flat0, [(row_of(f, seen), w) for f, w in sides.get(1, ())])
    cy = picks(ideal[1] - y0, code.T, seen.T, lo[1], hi[1], flat0.T, [(row_of(f, seen.T), w) for f, w in sides.get(0, ())])
    if cx is None or cy is None:
        return sampled(p, maps)
    px, py = np.broadcast_to(cx[None], (tall, wide)).copy(), np.broadcast_to(cy[:, None], (tall, wide)).copy()
    for j, i in zip(*np.nonzero(~seen[py, px])):  # past the outline: the nearest pixel the face lies on
        near = mine[((mine - (x0, y0) - (px[j, i], py[j, i])) ** 2).sum(1).argmin()]
        px[j, i], py[j, i] = near[0] - x0, near[1] - y0
    return [m[ys[py], xs[px]].copy() for m in maps]


def straight(a, b):
    d = np.abs(b - a)
    k = int(d.argmin())
    return bool(d[k] < 1e-3 and abs(a[k] - round(a[k])) < 1e-3)


def cells_along(p, a, b, inside):
    """The pixels of a patch that lie along one of its edges, in order from corner a to corner b: [(row, column)], the ones behind them, and
    which place along the edge (0 to 1) each is met at."""
    pa, pb = p.new[a], p.new[b]
    d = (pb - pa) / max(np.linalg.norm(pb - pa), 1e-9)
    inn = np.array([-d[1], d[0]])
    if inn @ (inside - (pa + pb) / 2) < 0:
        inn = -inn
    H, W = p.pix[0].shape[:2]
    n = max(2, int(np.linalg.norm(pb - pa) * 12))
    order, met = [], defaultdict(list)
    for t in (np.arange(n) + 0.5) / n:
        c = pa + (pb - pa) * t + inn * 0.02
        key = int(np.clip(c[1], 0, H - 1)), int(np.clip(c[0], 0, W - 1))
        if key not in met:
            order.append(key)
        met[key].append(t)
    behind = []
    for y, x in order:
        c = np.array([x + 0.5, y + 0.5]) + inn
        behind.append((int(np.clip(c[1], 0, H - 1)), int(np.clip(c[0], 0, W - 1))))
    return order, behind, met


far = lambda a, b: np.abs(a.astype(int)[:3] - b.astype(int)[:3]).sum() > STEP


def mend(p, order, behind):
    """A line drawn along an edge is whole: a pixel of it that is missing is the nearest one's that has the same paint behind it. A few stray
    ones are no line. Its two end pixels are never copied from: they belong to the next edge's line (a dark crease ran down a bone's side). Gives the
    share of the edge that has a line."""
    if len(order) < 3:
        return 0.0
    pix = p.pix[0]
    on = [far(pix[c], pix[b]) for c, b in zip(order, behind)]
    share = sum(on) / len(on)
    if share < 0.55 or share == 1.0:
        return share
    was = [m.copy() for m in p.pix]
    for k, (c, b) in enumerate(zip(order, behind)):
        if on[k]:
            continue
        near = sorted((q for q in range(1, len(order) - 1) if on[q] and not far(was[0][behind[q]], was[0][b])), key=lambda q: abs(q - k))
        if near:
            for m, w in zip(p.pix, was):
                m[c] = w[order[near[0]]]
    return share


def fold(patches):
    """Every edge two faces share: the lines drawn along it made whole, then, where it slices pixels, the sliced ones of one side take the colour of
    the ones they meet: one pixel, folded over the edge. The side whose pixels are whole there leads; if neither's are, the lighter line."""
    edges = defaultdict(list)
    for p in patches:
        for a, b, c in p.edges:
            edges[frozenset((p.ids[a], p.ids[b]))].append((p, (a, b, c)))
    done = 0
    todo = []
    for e, sides in edges.items():
        if len(sides) != 2 or len(e) != 2 or sides[0][0] is sides[1][0]:
            continue
        got = []
        for p, (a, b, c) in sides:
            if p.ids[a] != sides[0][0].ids[sides[0][1][0]]:
                a, b = b, a
            inside = p.new.mean(0) if c is None else p.new[c]
            got.append((p, *cells_along(p, a, b, inside), straight(p.new[a], p.new[b])))
        todo.append(got)
    share = {}
    for got in todo:
        for k, (p, order, behind, met, even) in enumerate(got):
            share[id(got), k] = mend(p, order, behind) if p.kind != "keep" else 0.0
    for got in sorted(todo, key=lambda g: -(g[0][4] + g[1][4])):
        if got[0][4] and got[1][4]:
            continue
        light = []
        for k, (p, order, behind, met, even) in enumerate(got):
            line = [p.pix[0][c].astype(int)[:3].sum() for c, b in zip(order, behind) if far(p.pix[0][c], p.pix[0][b])]
            light.append((even, share[id(got), k] >= 0.55, float(np.mean(line)) if line else -1.0))
        lead = 0 if light[0] >= light[1] else 1
        whole_line = light[lead][1]
        (o, o_order, _, o_met, _), (p, order, behind, met, even) = got[lead], got[1 - lead]
        if even or p.kind == "keep" or not getattr(p, "fold", False):
            continue
        whole_line = whole_line and share[id(got), 1 - lead] >= 0.3  # never a line's steps drawn on a side that was clean
        spots = [(t, c) for c, ts in o_met.items() for t in ts]
        spots.sort()
        ts = np.array([t for t, _ in spots])
        fresh = []
        for c, b in zip(order, behind):
            if len(met[c]) < 5:
                continue
            votes = defaultdict(int)
            for t in met[c]:
                votes[spots[int(np.abs(ts - t).argmin())][1]] += 1
            meets = max(votes, key=votes.get)
            if far(p.pix[0][c], o.pix[0][meets]) and (whole_line or far(p.pix[0][c], p.pix[0][b])):
                fresh.append((c, meets))
        for c, meets in fresh:
            for m, q in zip(p.pix, o.pix):
                m[c] = q[meets]
        done += len(fresh)
    return done


# -------------------------------------------------------------------- the map
def pack(patches, maps, widths=range(32, 1056, 16)):
    drawn_, users = {}, {}
    for p in patches:
        key = tuple((m.shape, m.tobytes()) for m in p.pix)
        drawn_.setdefault(key, p.pix)
        users.setdefault(key, []).append(p)
    order = sorted(drawn_, key=lambda k: (-drawn_[k][0].shape[0], -drawn_[k][0].shape[1]))
    widest = max(drawn_[k][0].shape[1] for k in order) + 2
    best = None
    for width in widths:
        if width < widest:
            continue
        x = y = shelf = 0
        place = {}
        for k in order:
            h, w = drawn_[k][0].shape[0] + 2, drawn_[k][0].shape[1] + 2
            if x + w > width:
                x, y, shelf = 0, y + shelf, 0
            place[k] = (x + 1, y + 1)
            x, shelf = x + w, max(shelf, h)
        tall = int(math.ceil((y + shelf) / 16) * 16)
        if max(width, tall) > 2.1 * min(width, tall) and best is not None:
            continue
        cost = (max(width, tall) > 2.1 * min(width, tall), width * tall, max(width, tall))
        if best is None or cost < best[0]:
            best = cost, width, tall, place
    _, width, tall, place = best
    out = [np.zeros((tall, width) + m.shape[2:], dtype=m.dtype) for m in maps]
    for k in order:
        x, y = place[k]
        for sheet, pix in zip(out, drawn_[k]):
            pad = ((1, 1), (1, 1)) + ((0, 0),) * (pix.ndim - 2)
            sheet[y - 1:y + pix.shape[0] + 1, x - 1:x + pix.shape[1] + 1] = np.pad(pix, pad, mode="edge")
        for p in users[k]:
            p.place = np.array([x, y], float)
    return out


def density(faces):
    """Pixels to a unit of length, the middle one of all the faces' edges."""
    got = []
    for f in faces:
        v, uv = np.asarray(f["verts"], float), np.asarray(f["uv"], float)
        a, b = np.linalg.norm(np.roll(v, -1, 0) - v, axis=1), np.linalg.norm(np.roll(uv, -1, 0) - uv, axis=1)
        on = a > 1e-6
        got += list(zip(b[on] / a[on], a[on]))
    got.sort()
    k, half = 0.0, sum(w for _, w in got) / 2
    for d, w in got:
        k += w
        if k >= half:
            return d
    return 1.0


def weld(faces, maps, spread=SPREAD, px=None):
    """faces: dicts of verts, uv (pixels of maps[0]), piece, keep. maps: arrays of one size. Gives (a uv array a face, the new maps, a report)."""
    px = px or density(faces)
    pieces = defaultdict(list)
    for i, f in enumerate(faces):
        pieces[(f.get("piece"), bool(f.get("keep")), bool(f.get("flat")), bool(f.get("fold")))].append(i)
    patches, folds = [], 0
    for (_, keep, flat, over), idx in pieces.items():
        mine = in_order(lay_piece(faces, idx, px, spread, keep, flat=flat))
        for p in mine:
            p.fold = over
            p.pix = drawn(p, maps)
        folds += fold(mine)
        patches += mine
    out = pack(patches, maps)
    uvs = [None] * len(faces)
    for p in patches:
        for i, corners in p.members:
            uvs[i] = p.new[corners] + p.place
    kinds = defaultdict(int)
    for p in patches:
        kinds[p.kind] += 1
    return uvs, out, dict(px=round(float(px), 4), patches=dict(kinds), folded=folds, size=(out[0].shape[1], out[0].shape[0]), was=(maps[0].shape[1], maps[0].shape[0]))


# -------------------------------------------------------------------- a .bbmodel
def quad_order(v):
    n = lambda a, b, c: np.cross(v[b] - v[a], v[c] - v[a])
    for order in ((0, 1, 2, 3), (0, 2, 1, 3), (0, 1, 3, 2)):
        a, b, c, d = order
        if n(a, b, c) @ n(a, c, d) > 0 and n(b, c, d) @ n(b, d, a) > 0:
            return order
    return (0, 1, 2, 3)


def weld_file(path, out, keep=(), spread=SPREAD, extra=None, flat=(), folded=()):
    """Every mesh of a .bbmodel, one texture at a time. Cubes are left as they are (a texture a cube also uses is not touched)."""
    with open(path) as f:
        doc = json.load(f)
    report = []
    for number, t in enumerate(doc["textures"]):
        sheet = np.asarray(Image.open(io.BytesIO(base64.b64decode(t["source"].split(",", 1)[1]))).convert("RGBA"))
        wide, tall = t.get("uv_width") or doc["resolution"]["width"], t.get("uv_height") or doc["resolution"]["height"]
        scale = np.array([sheet.shape[1] / wide, sheet.shape[0] / tall])
        faces, back, cubes = [], [], False
        for e in doc["elements"]:
            if e.get("type", "cube") != "mesh":
                cubes |= any(f.get("texture") == number for f in e.get("faces", {}).values())
                continue
            for key, f in e["faces"].items():
                if f.get("texture") != number or len(f["vertices"]) < 3:
                    continue
                ids = f["vertices"]
                v = np.array([e["vertices"][k] for k in ids], float)
                if len(ids) == 4:
                    order = quad_order(v)
                    ids, v = [ids[k] for k in order], v[list(order)]
                faces.append(dict(verts=v, uv=np.array([f["uv"][k] for k in ids], float) * scale, piece=e["uuid"], keep=e["name"] in keep, flat=e["name"] in flat, fold=e["name"] in folded or "*" in folded))
                back.append((f, ids))
        if not faces:
            continue
        if cubes:
            report.append(f"texture {number}: a cube uses it too, left as it was")
            continue
        maps = [sheet]
        if extra and number == 0:
            glow = np.asarray(Image.open(extra[0]))
            assert glow.shape[:2] == sheet.shape[:2], "the second map is not the size of the first"
            maps.append(glow)
        uvs, maps, said = weld(faces, maps, spread)
        for (f, ids), uv in zip(back, uvs):
            f["uv"] = {k: [round(float(a), 5), round(float(b), 5)] for k, (a, b) in zip(ids, uv)}
        buf = io.BytesIO()
        Image.fromarray(maps[0]).save(buf, "PNG")
        t["source"] = "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
        t["width"], t["height"] = said["size"]
        t["uv_width"], t["uv_height"] = said["size"]
        if len(doc["textures"]) == 1 and "resolution" in doc:
            doc["resolution"] = {"width": said["size"][0], "height": said["size"][1]}
        if extra and number == 0:
            Image.fromarray(maps[1]).save(extra[1])
        report.append(f"texture {number}: {said}")
    with open(out, "w") as f:
        json.dump(doc, f)
    return report


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("source")
    ap.add_argument("out")
    ap.add_argument("--map", nargs=2, metavar=("IN", "OUT"))
    ap.add_argument("--keep", nargs="*", default=[])
    ap.add_argument("--flat", nargs="*", default=[])
    ap.add_argument("--fold", nargs="*", default=[])
    ap.add_argument("--spread", type=float, default=SPREAD)
    args = ap.parse_args()
    print("\n".join(weld_file(args.source, args.out, args.keep, args.spread, args.map, args.flat, args.fold)))
    sys.exit(0)
