#!/usr/bin/env python3
"""What the user has found by eye in model after model, found before a model is shown (the /make-model skill's checks).

    python3 tools/models/check.py <file.bbmodel> ... [-v] [--mirror-x X] [--budget tris=1000,bones=6]

Each rule is one the user wrote back more than once, and each was tested on a kept round the user corrected (the
relics' round 1 and 2, the Gem Drill's round 1); on models the user passed it still lists a few, so the output is a
list to look at, each line fixed or allowed (below), never a pass or fail on its own:

    float     a piece touching nothing of the main body (the Gem Drill's motor 0.9 px off its columns: "Guide Arms
              ... are disconnected completely")
    crack     two pieces of one bone under a pixel apart, touching nowhere (the purse's "Mouth doesn't connect with
              Pouch", 0.81 px; "Cord End is not connected to Cord", 0.49 px). Pieces on two bones part as they move
    shallow   a piece held only by joins under 0.3 px deep ("the Posts don't connect with the Plates": 0.2 px in)
    through   a piece that goes into another and pokes a little out of its far side (a tooth through the mouth, a
              limb's end through the limb); a band over cloth, a band round a limb and a shaft through a collar are not
    hidden    a piece wholly inside another: unseen, or meant to show
    open      an undrawn face, or a hole in a mesh, that a line of sight from outside reaches ("doesn't have a face
              below"; the boot's "Foot is not connected correctly to itself")
    diagonal  a face whose pixels run across its edges ("some pixels seem to go in diagonal")
    stretch   a face whose pixels are not square, or not the model's pixel size
    see       transparent pixels on a drawn face: a hole in the paint
    flipped   one side of a flat showing its mark upside down against the other ("the texture of the coin is flipped")
    shape     a left / right pair whose shapes are not each other's mirror: a slip under 2 px ("Upper Tooth L 1 is
              different than R 1"), a question over it ("Stack L and Stack R should be mirrored?")
    paint     a left / right pair, or a piece on the middle, whose paint is not mirrored ("painted on the same side").
              The kits light one edge of every face the same way and hazard stripes run one way: those are allowed

Not found here, left to the close-ups: a piece sunk too far into another ("the Strap is inside the Foot"), a piece
going a little out of what it sits in ("strut_c ... go a little out"), and anything about the design.

All at rest, in Blockbench units, reported in the model's own pixels. Pieces are elements; a mesh made of shells that
do not touch is a floating shell too. An exception is written in `<model>.allow` beside the model, one a line, with
its reason, and is then left out of the counts:

    float  Crystal                  # floats between the claws by design (the Laser Cannon)
    crack  Hinge Pin | Lug L        # the pin turns in the lug: a gap that shows it is held
    crack  fang_* | fang_*          # the teeth stand apart, each on the jaw (names are patterns)

Exits 1 when anything is left, so a generator can run it after `write`.
"""
import argparse
import base64
import colorsys
import fnmatch
import io
import json
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Assets" / "models" / "GunSources" / "StarterMinigun"))
import bbrender as bb  # noqa: E402

SAMPLE_PX = 0.4  # surface samples this far apart, in pixels
MAX_SPLITS = 30  # per triangle edge, so a big face stays cheap
CRACK_PX = 1.0  # a gap under a pixel is never a design: touch, or stand clearly apart
POKE_SHARE = 0.3  # what pokes out of the far side is small beside the rest (a tooth's tip, a band's corner)
POKE_MAX_PX = 4.0
SHALLOW_PX = 0.3  # the hourglass posts stood 0.2 px in their plates and were read as not joined; 0.4 passed
THROUGH_MIN_PX2 = 1.0  # an end out of the far side must show at least this much
SHAPE_PX = 0.5
SHAPE_MAX_PX = 2.0  # under this a pair is a slip; over it, two shapes that may be on purpose (the mummies' askew bands)
PAINT_SHARE = 0.04
PAINT_SELF = (0.03, 0.12)  # a piece on the middle: a few pixels off is a slip, more is a design
DIAGONAL_SIN = math.sin(math.radians(15))  # an arch's trapezoids lean a half segment off their strip
STRETCH = 1.3
LIST = 12  # lines a section prints without -v
RULES = ("float", "crack", "shallow", "through", "hidden", "open", "diagonal", "stretch", "see", "flipped", "shape", "paint")

CUBE_AXES = {"north": (0, 0, -1), "south": (0, 0, 1), "west": (-1, 0, 0), "east": (1, 0, 0), "up": (0, 1, 0), "down": (0, -1, 0)}
RAYS = np.array([(0.5377, 0.7012, 0.4689), (-0.6121, 0.3343, 0.7166), (0.2931, -0.8264, 0.4808)])
RAYS = RAYS / np.linalg.norm(RAYS, axis=1, keepdims=True)
SIDES = {"L": "R", "R": "L", "Left": "Right", "Right": "Left", "left": "right", "right": "left", "l": "r", "r": "l",
         "LEFT": "RIGHT", "RIGHT": "LEFT"}  # fmt: skip


# ---------------------------------------------------------------- geometry, vectorised


def dot(a, b):
    return np.einsum("...i,...i->...", a, b)


def closest_on_tri(p, a, b, c):
    """The point of each triangle (a, b, c) nearest each p (Ericson's regions); all broadcast together."""
    ab, ac, ap = b - a, c - a, p - a
    d1, d2 = dot(ab, ap), dot(ac, ap)
    bp = p - b
    d3, d4 = dot(ab, bp), dot(ac, bp)
    cp = p - c
    d5, d6 = dot(ab, cp), dot(ac, cp)
    va, vb, vc = d3 * d6 - d5 * d4, d5 * d2 - d1 * d6, d1 * d4 - d3 * d2
    with np.errstate(divide="ignore", invalid="ignore"):
        denom = va + vb + vc
        res = a + ab * (vb / denom)[..., None] + ac * (vc / denom)[..., None]
        w = (d4 - d3) / ((d4 - d3) + (d5 - d6))
        res = np.where(((va <= 0) & (d4 - d3 >= 0) & (d5 - d6 >= 0))[..., None], b + (c - b) * w[..., None], res)
        w = d2 / (d2 - d6)
        res = np.where(((vb <= 0) & (d2 >= 0) & (d6 <= 0))[..., None], a + ac * w[..., None], res)
        res = np.where(((d6 >= 0) & (d5 <= d6))[..., None], c, res)
        v = d1 / (d1 - d3)
        res = np.where(((vc <= 0) & (d1 >= 0) & (d3 <= 0))[..., None], a + ab * v[..., None], res)
        res = np.where(((d3 >= 0) & (d4 <= d3))[..., None], b, res)
        res = np.where(((d1 <= 0) & (d2 <= 0))[..., None], a, res)
    return res


def nearest(points, tris, chunk=250_000):
    """(distance, triangle index, nearest point) from each point to a set of triangles."""
    n = len(points)
    dist, index, at = np.full(n, np.inf), np.zeros(n, int), np.zeros((n, 3))
    if n == 0 or len(tris) == 0:
        return dist, index, at
    step = max(1, chunk // len(tris))
    a, b, c = tris[:, 0][None], tris[:, 1][None], tris[:, 2][None]
    for s in range(0, n, step):
        p = points[s : s + step, None, :]
        q = closest_on_tri(p, a, b, c)
        d = np.linalg.norm(q - p, axis=-1)
        i = np.argmin(d, axis=1)
        rows = np.arange(len(i))
        dist[s : s + step], index[s : s + step], at[s : s + step] = d[rows, i], i, q[rows, i]
    return dist, index, at


def inside(points, tris, chunk=400_000):
    """Whether each point is inside a closed surface: the parity of three rays, the majority kept (a ray that grazes
    an edge is outvoted)."""
    n = len(points)
    if n == 0 or len(tris) == 0:
        return np.zeros(n, bool)
    v0, e1, e2 = tris[:, 0], tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]
    votes = np.zeros(n, int)
    step = max(1, chunk // len(tris))
    for ray in RAYS:
        h = np.cross(ray, e2)
        a = dot(e1, h)
        ok = np.abs(a) > 1e-12
        f = np.where(ok, 1 / np.where(ok, a, 1), 0)
        for s in range(0, n, step):
            o = points[s : s + step, None, :] - v0[None]
            u = f * dot(o, h)
            q = np.cross(o, e1)
            v = f * dot(q, ray)
            t = f * dot(q, e2)
            hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)
            votes[s : s + step] += hit.sum(axis=1) % 2
    return votes >= 2


def seg_seg(p1, q1, p2, q2):
    """Distance between segments, elementwise (Ericson's clamped closest points)."""
    d1, d2, r = q1 - p1, q2 - p2, p1 - p2
    a, e, f, c, b = dot(d1, d1), dot(d2, d2), dot(d2, r), dot(d1, r), dot(d1, d2)
    with np.errstate(divide="ignore", invalid="ignore"):
        denom = a * e - b * b
        s = np.where(denom > 1e-12, np.clip((b * f - c * e) / denom, 0, 1), 0)
        t = (b * s + f) / e
        s = np.where(t < 0, np.clip(-c / a, 0, 1), np.where(t > 1, np.clip((b - c) / a, 0, 1), s))
        t = np.clip((b * s + f) / e, 0, 1)
    return np.linalg.norm(p1 + d1 * s[..., None] - (p2 + d2 * t[..., None]), axis=-1)


def seg_hits_tri(p, q, tri):
    """Whether each segment p-q crosses its triangle (Moller-Trumbore, the hit inside the segment)."""
    d = q - p
    e1, e2 = tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]
    h = np.cross(d, e2)
    a = dot(e1, h)
    ok = np.abs(a) > 1e-12
    f = np.where(ok, 1 / np.where(ok, a, 1), 0)
    s = p - tri[:, 0]
    u = f * dot(s, h)
    qq = np.cross(s, e1)
    v = f * dot(d, qq)
    t = f * dot(e2, qq)
    return ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t >= 0) & (t <= 1)


def tri_tri_gap(ta, tb, reach, chunk=40_000):
    """The least distance between two sets of triangles (0 where they cross), looking only within `reach`."""
    lo_a, hi_a = ta.min(axis=1), ta.max(axis=1)
    lo_b, hi_b = tb.min(axis=1), tb.max(axis=1)
    near = np.all((lo_a[:, None] - reach <= hi_b[None]) & (lo_b[None] - reach <= hi_a[:, None]), axis=2)
    ia, ib = np.nonzero(near)
    best = np.inf
    for s in range(0, len(ia), chunk):
        a, b = ta[ia[s : s + chunk]], tb[ib[s : s + chunk]]
        for k in range(3):
            p, q = a[:, k], a[:, (k + 1) % 3]
            if seg_hits_tri(p, q, b).any():
                return 0.0
            p, q = b[:, k], b[:, (k + 1) % 3]
            if seg_hits_tri(p, q, a).any():
                return 0.0
        for k in range(3):
            best = min(best, np.linalg.norm(closest_on_tri(a[:, k], b[:, 0], b[:, 1], b[:, 2]) - a[:, k], axis=-1).min())
            best = min(best, np.linalg.norm(closest_on_tri(b[:, k], a[:, 0], a[:, 1], a[:, 2]) - b[:, k], axis=-1).min())
            for j in range(3):
                best = min(best, seg_seg(a[:, k], a[:, (k + 1) % 3], b[:, j], b[:, (j + 1) % 3]).min())
    return best


_grids = {}


def bary_grid(n):
    """Barycentric points of a triangle split n to a side, and whether each is off the edges."""
    if n not in _grids:
        pts = [(n - i - j, i, j) for i in range(n + 1) for j in range(n + 1 - i)]
        g = np.array(pts, float) / n
        if n >= 3:
            interior = np.array([min(p) > 0 for p in pts])
        else:
            g = np.vstack([g, [[1 / 3, 1 / 3, 1 / 3]]])
            interior = np.array([False] * len(pts) + [True])
        _grids[n] = (g, interior)
    return _grids[n]


# ---------------------------------------------------------------- the model


class Piece:
    """One Blockbench element, placed: every face's triangles (drawn or not), their UVs in pixels, which face each
    triangle is, and whether the element closes into a solid."""

    def __init__(self, name, group):
        self.name, self.group = name, group
        self.tris, self.uv, self.tex, self.face, self.drawn = [], [], [], [], []
        self.faces = []  # {"key", "loop", "drawn", "out": outward normal or None}
        self.solid = True
        self.shells = []  # lists of triangle indexes that share no corner with another list
        self.holes = []  # each an outline of corners round an opening in a mesh

    def finish(self):
        self.tris = np.array(self.tris, float).reshape(-1, 3, 3)
        self.uv = np.array(self.uv, float).reshape(-1, 3, 2)
        self.tex, self.face, self.drawn = np.array(self.tex, int), np.array(self.face, int), np.array(self.drawn, bool)
        self.lo, self.hi = self.tris.reshape(-1, 3).min(axis=0), self.tris.reshape(-1, 3).max(axis=0)
        self.solid = self.solid and bool(np.all(self.hi - self.lo > 1e-6))
        n = np.cross(self.tris[:, 1] - self.tris[:, 0], self.tris[:, 2] - self.tris[:, 0])
        self.normals = n / np.linalg.norm(n, axis=1, keepdims=True)
        if not self.shells:
            self.shells = [list(range(len(self.tris)))]
        self.shell_of = np.zeros(len(self.tris), int)
        for k, shell in enumerate(self.shells):
            self.shell_of[shell] = k


def holes(edges, place):
    """The outlines of a mesh's openings: its edges used by one face only, chained corner to corner."""
    links = {}
    for a, b in edges:
        links.setdefault(a, []).append(b)
        links.setdefault(b, []).append(a)
    used, loops = set(), []
    for a, b in edges:
        if frozenset((a, b)) in used:
            continue
        loop, here = [a], b
        used.add(frozenset((a, b)))
        while here != a and len(loop) < 10_000:
            loop.append(here)
            nxt = next((n for n in links[here] if frozenset((here, n)) not in used), None)
            if nxt is None:
                break
            used.add(frozenset((here, nxt)))
            here = nxt
        loops.append(np.array([place(v) for v in loop]))
    return loops


def load(path):
    m = json.loads(Path(path).read_text(encoding="utf-8", errors="replace"))
    res = m.get("resolution", {})
    textures = []
    for t in m.get("textures", []):
        img = None
        src = t.get("source") or ""
        if src.startswith("data:"):
            img = Image.open(io.BytesIO(base64.b64decode(src.split(",", 1)[1]))).convert("RGBA")
        else:
            for key in ("path", "relative_path"):
                p = t.get(key)
                q = Path(p) if p and Path(p).is_absolute() else Path(path).parent / (p or "")
                if p and q.is_file():
                    img = Image.open(q).convert("RGBA")
                    break
        arr = np.array(img) if img is not None else None
        wide, tall = (arr.shape[1], arr.shape[0]) if arr is not None else (res.get("width", 16), res.get("height", 16))
        uw, uh = t.get("uv_width") or res.get("width", wide), t.get("uv_height") or res.get("height", tall)
        textures.append((arr, wide / uw, tall / uh))
    by_uuid = {t.get("uuid"): i for i, t in enumerate(m.get("textures", []))}

    groups = {g["uuid"]: g for g in m.get("groups", [])} if isinstance(m.get("groups"), list) else {}
    chain, bones = {}, [0]

    def walk(node, stack, path_names):
        if isinstance(node, str):
            chain[node] = (stack, "/".join(path_names))
            return
        g = {**groups.get(node.get("uuid"), {}), **{k: v for k, v in node.items() if k != "children"}}
        if g.get("visibility") is False:
            return
        bones[0] += 1
        rot = g.get("rotation") or (0, 0, 0)
        here = [(np.array(g.get("origin") or (0, 0, 0), float), bb.rot_matrix(rot))] + stack if any(rot) else stack
        for child in node.get("children", []):
            walk(child, here, path_names + [g.get("name", "")])

    for node in m.get("outliner", []):
        walk(node, [], [])

    def texture_of(fd):
        ti = fd.get("texture")
        if ti is None or ti is False:
            return None
        if isinstance(ti, str):
            ti = by_uuid.get(ti, 0)
        return ti if 0 <= ti < len(textures) else None

    pieces = []
    for e in m.get("elements", []):
        kind = e.get("type", "cube")
        if e.get("visibility") is False or kind not in ("cube", "mesh") or e.get("uuid") not in chain:
            continue
        stack, group = chain[e["uuid"]]
        piece = Piece(e.get("name", "?"), group)
        origin = np.array(e.get("origin") or (0, 0, 0), float)
        turn = bb.rot_matrix(e.get("rotation") or (0, 0, 0), "ZYX" if kind == "cube" else "XYZ")

        def place(p, origin=origin, turn=turn, stack=stack):
            p = turn @ (np.asarray(p, float) - origin) + origin
            for o, r in stack:
                p = r @ (p - o) + o
            return p

        def add(loop, uvs, ti, key, out):
            fi = len(piece.faces)
            piece.faces.append({"key": key, "loop": np.array(loop), "drawn": ti is not None, "out": out})
            for i in range(1, len(loop) - 1):
                tri = np.array([loop[0], loop[i], loop[i + 1]])
                if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) < 1e-12:
                    continue
                piece.tris.append(tri)
                piece.uv.append([uvs[0], uvs[i], uvs[i + 1]])
                piece.tex.append(-1 if ti is None else ti)
                piece.face.append(fi)
                piece.drawn.append(ti is not None)

        if kind == "cube":
            size = np.array(e["to"], float) - np.array(e["from"], float)
            piece.solid = bool(np.all(np.abs(size) + 2 * (e.get("inflate") or 0) > 1e-6))
            quads = bb.box_quads(e["from"], e["to"], e.get("inflate") or 0)
            zero = place((0, 0, 0))
            for name in bb.FACES:
                fd = (e.get("faces") or {}).get(name) or {}
                ti = texture_of(fd)
                tl, tr, bl, br = (place(p) for p in quads[name])
                sx, sy = textures[ti][1:] if ti is not None else (1, 1)
                u = [np.array(x) * (sx, sy) for x in bb.face_uvs(fd.get("uv") or (0, 0, 0, 0), fd.get("rotation"))]
                out = place(CUBE_AXES[name]) - zero
                add([tl, tr, br, bl], [u[0], u[1], u[3], u[2]], ti, name, out / np.linalg.norm(out))
        else:
            verts = {k: np.array(v, float) + origin for k, v in e.get("vertices", {}).items()}
            edges, parent = {}, {k: k for k in verts}

            def root(k):
                while parent[k] != k:
                    parent[k] = parent[parent[k]]
                    k = parent[k]
                return k

            for key, fd in (e.get("faces") or {}).items():
                vs = [v for v in fd.get("vertices", []) if v in verts]
                if len(vs) < 3:
                    continue
                if len(vs) == 4:  # Blockbench stores a quad's corners unordered: sort them round the middle
                    pts = [verts[v] for v in vs]
                    c = sum(pts) / 4
                    n = np.cross(pts[1] - pts[0], pts[2] - pts[0])
                    a = pts[0] - c
                    b = np.cross(n, a)
                    vs = sorted(vs, key=lambda v: math.atan2(np.dot(verts[v] - c, b), np.dot(verts[v] - c, a)))
                for i, v in enumerate(vs):
                    w = vs[(i + 1) % len(vs)]
                    edges[frozenset((v, w))] = edges.get(frozenset((v, w)), 0) + 1
                    parent[root(v)] = root(w)
                ti = texture_of(fd)
                sx, sy = textures[ti][1:] if ti is not None else (1, 1)
                uvs = [np.array(fd.get("uv", {}).get(v, (0, 0)), float) * (sx, sy) for v in vs]
                add([place(verts[v]) for v in vs], uvs, ti, key, None)
                piece.faces[-1]["ids"] = vs
            piece.holes = holes([tuple(k) for k, n in edges.items() if n == 1], lambda v: place(verts[v]))
            piece.solid = len(piece.faces) >= 4
            shells = {}
            for ti_, fi in enumerate(piece.face):
                shells.setdefault(root(piece.faces[fi]["ids"][0]), []).append(ti_)
            piece.shells = list(shells.values())
        piece.finish()
        if len(piece.tris):
            pieces.append(piece)

    names = {}
    for p in pieces:
        names[p.name] = names.get(p.name, 0) + 1
    for p in pieces:
        p.label = p.name if names[p.name] == 1 or not p.group else f"{p.group}/{p.name}"
    return pieces, textures, bones[0]


# ---------------------------------------------------------------- sampling and paint


def sample(piece, step, drawn_only=False):
    """Points over a piece's surface: (points, area each stands for, triangle, barycentric, off the edges)."""
    pts, wts, tri_of, bary, interior = [], [], [], [], []
    for i, t in enumerate(piece.tris):
        if drawn_only and not piece.drawn[i]:
            continue
        longest = max(np.linalg.norm(t[1] - t[0]), np.linalg.norm(t[2] - t[1]), np.linalg.norm(t[0] - t[2]))
        n = int(min(MAX_SPLITS, max(1, math.ceil(longest / step))))
        g, inner = bary_grid(n)
        area = np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0])) / 2
        pts.append(g @ t)
        wts.append(np.full(len(g), area / len(g)))
        tri_of.append(np.full(len(g), i))
        bary.append(g)
        interior.append(inner)
    if not pts:
        return np.zeros((0, 3)), np.zeros(0), np.zeros(0, int), np.zeros((0, 3)), np.zeros(0, bool)
    return np.vstack(pts), np.concatenate(wts), np.concatenate(tri_of), np.vstack(bary), np.concatenate(interior)


def colours(textures, piece, tri, bary):
    """The set of colours round each point's UV (a quarter pixel each way, so a point on a pixel's edge matches either
    side), transparent ones dropped."""
    out = []
    for t, b in zip(tri, bary):
        ti = piece.tex[t]
        img = textures[ti][0] if ti >= 0 else None
        if img is None:
            out.append(None)
            continue
        u, v = b @ piece.uv[t]
        seen = set()
        for du, dv in ((0, 0), (0.25, 0), (-0.25, 0), (0, 0.25), (0, -0.25)):
            x = min(max(int(math.floor(u + du)), 0), img.shape[1] - 1)
            y = min(max(int(math.floor(v + dv)), 0), img.shape[0] - 1)
            if img[y, x, 3] > 8:
                seen.add(tuple(int(c) for c in img[y, x, :3]))
        out.append(seen or None)
    return out


def bary_of(point, tri):
    a, b, c = tri
    v0, v1, v2 = b - a, c - a, point - a
    d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
    den = d00 * d11 - d01 * d01
    if abs(den) < 1e-18:
        return np.array([1.0, 0, 0])
    v, w = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    return np.array([1 - v - w, v, w])


def pixel_axes(tri, uv):
    """The 3D step of one pixel along U and along V on a triangle, or None for a face laid on one pixel."""
    m = np.array([uv[1] - uv[0], uv[2] - uv[0]])
    if abs(np.linalg.det(m)) < 1e-9:
        return None
    inv = np.linalg.inv(m)
    e = np.array([tri[1] - tri[0], tri[2] - tri[0]])
    du, dv = inv @ e
    return du, dv


def components(points, reach):
    """Groups of points each within about `reach` of another of its group: the points binned into cells `reach`
    wide, cells touching (26 ways) joined."""
    cells = np.floor(points / reach).astype(np.int64)
    keys, cell_of = np.unique(cells, axis=0, return_inverse=True)
    cell_of = cell_of.ravel()
    index = {tuple(k): i for i, k in enumerate(keys)}
    parent = list(range(len(keys)))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    offsets = [(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if (x, y, z) > (0, 0, 0)]
    for i, k in enumerate(map(tuple, keys)):
        for o in offsets:
            j = index.get((k[0] + o[0], k[1] + o[1], k[2] + o[2]))
            if j is not None:
                ri, rj = root(i), root(j)
                if ri != rj:
                    parent[ri] = rj
    roots = np.array([root(i) for i in range(len(keys))])
    return roots[cell_of]


def counterpart(name):
    tokens = re.split(r"([\s_\-.]+)", name)
    swapped = [SIDES.get(t, t) for t in tokens]
    if swapped != tokens:
        return "".join(swapped)
    m = re.match(r"^(.*?[a-z0-9])(Left|Right|L|R)(\d*)$", name)
    if m:
        return m.group(1) + SIDES[m.group(2)] + m.group(3)
    return None


# ---------------------------------------------------------------- the checks


def check(path, args):
    pieces, textures, bones = load(path)
    if not pieces:
        return {"triangles": 0, "pieces": 0, "bones": bones, "px": 1.0, "texture": None, "mirror": 0.0}, {}
    found = {k: [] for k in RULES}
    all_tris = np.vstack([p.tris for p in pieces])

    # The model's pixel: the area-weighted middle of every drawn face's.
    sizes, weights = [], []
    for p in pieces:
        for t, uv, d in zip(p.tris, p.uv, p.drawn):
            axes = d and pixel_axes(t, uv)
            if axes:
                sizes.append(math.sqrt(np.linalg.norm(axes[0]) * np.linalg.norm(axes[1])))
                weights.append(np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0])))
    is_pixel_art = False
    if sizes:
        order = np.argsort(sizes)
        cum = np.cumsum(np.array(weights)[order])
        at = lambda share: float(np.array(sizes)[order][np.searchsorted(cum, cum[-1] * share)])  # noqa: E731
        px = at(0.5)
        is_pixel_art = at(0.9) / at(0.1) < 1.5  # pixel_density.py's test: every face's pixel alike
    else:
        px = 0.25
    eps = max(1e-4, 0.03 * px)
    step = SAMPLE_PX * px
    samples = {id(p): sample(p, step) for p in pieces}

    # --- joins: touching pieces (and shells) make islands; everything off the biggest island floats
    parts = []
    for p in pieces:
        for k, shell in enumerate(p.shells):
            parts.append((p, k, p.tris[shell]))
    n = len(parts)
    parent = list(range(n))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    lo = [t.reshape(-1, 3).min(axis=0) for _, _, t in parts]
    hi = [t.reshape(-1, 3).max(axis=0) for _, _, t in parts]
    reach = CRACK_PX * px
    gaps, touching = {}, {}
    for i in range(n):
        for j in range(i + 1, n):
            if np.any(lo[i] - reach > hi[j]) or np.any(lo[j] - reach > hi[i]):
                continue
            d = tri_tri_gap(parts[i][2], parts[j][2], reach)
            if d > eps and np.all(lo[i] <= hi[j]) and np.all(lo[j] <= hi[i]):
                for a, b in ((i, j), (j, i)):  # one wholly inside the other touches it
                    if parts[b][0].solid and inside(parts[a][2][:1, 0], parts[b][2])[0]:
                        d = 0.0
            gaps[(i, j)] = d
            if d <= eps:
                parent[root(i)] = root(j)
                for a, b in ((i, j), (j, i)):
                    touching.setdefault((id(parts[a][0]), parts[a][1]), set()).add(id(parts[b][0]))
    islands = {}
    for i in range(n):
        islands.setdefault(root(i), []).append(i)
    area = lambda t: np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1).sum() / 2  # noqa: E731
    top = lambda i: parts[i][0].group.split("/")[0]  # noqa: E731  # a file of several models: each its own body
    mains = {}
    for members in islands.values():
        for name in {top(i) for i in members}:
            size = sum(area(parts[i][2]) for i in members if top(i) == name)
            if size > mains.get(name, (0, None))[0]:
                mains[name] = (size, members)
    for members in islands.values():
        lost = [i for i in members if mains[top(i)][1] is not members]
        if not lost:
            continue
        main = mains[top(lost[0])][1]
        near = min((gaps.get((min(i, j), max(i, j)), np.inf), j) for i in lost for j in main)
        where = f"{near[0] / px:.1f} px from {parts[near[1]][0].label}" if near[0] < np.inf else "over a pixel from anything of it"
        names = list(dict.fromkeys(parts[i][0].label for i in lost))
        found["float"].append((tuple(names[:1]), f"{shortlist(names)}: {'touch' if len(names) > 1 else 'touches'} nothing of the main body ({where})"))
    near_pairs = {}
    for (i, j), d in gaps.items():
        a, b = parts[i][0], parts[j][0]
        if a is b or not eps < d < 0.95 * reach or a.group != b.group:  # pieces on two bones part as they move
            continue
        key = tuple(sorted((a.label, b.label)))
        near_pairs[key] = min(near_pairs.get(key, np.inf), d)
    for (i, j), d in gaps.items():  # two pieces that touch anywhere are joined
        if d <= eps and parts[i][0] is not parts[j][0]:
            near_pairs.pop(tuple(sorted((parts[i][0].label, parts[j][0].label))), None)
    for (a, b), d in sorted(near_pairs.items(), key=lambda kv: kv[1]):
        found["crack"].append(((a, b), f"{a} | {b}: {d / px:.2f} px apart, touching nowhere"))

    # --- through, hidden and how well each shell is held: a piece's surface sorted into inside, on and outside another
    hold = {}  # (piece, shell) -> (deepest it goes into anything, area lying flush on anything)
    for a in pieces:
        pts, wts, tri_of, *_ = samples[id(a)]
        shell = a.shell_of[tri_of]
        for b in pieces:
            if a is b or np.any(a.lo > b.hi + eps) or np.any(b.lo > a.hi + eps):
                continue
            d, ti, _ = nearest(pts, b.tris)
            on = d <= 2 * eps
            for k in np.unique(shell[on]):
                deep, flush = hold.get((id(a), k), (0.0, 0.0))
                hold[(id(a), k)] = (deep, flush + wts[on & (shell == k)].sum())
            if not b.solid:
                continue
            ins = inside(pts, b.tris) & ~on
            if not ins.any():
                continue
            out = ~ins & ~on
            for k in np.unique(shell[ins]):
                deep, flush = hold.get((id(a), k), (0.0, 0.0))
                hold[(id(a), k)] = (max(deep, d[ins & (shell == k)].max()), flush)
            if not out.any():
                found["hidden"].append(((a.label, b.label), f"{a.label}: wholly inside {b.label} (unseen: cut it, or bring it out if it should show)"))
                continue
            if wts[ins].sum() < 0.5 * px * px:
                continue
            for k in np.unique(shell[out]):
                mine = out & (shell == k)
                label = components(pts[mine], 2.5 * step)
                ends = sorted(((wts[mine][label == r].sum(), r) for r in np.unique(label)), reverse=True)
                ends = [(size, r) for size, r in ends if size >= THROUGH_MIN_PX2 * px * px]
                if len(ends) < 2 or ends[1][0] > POKE_SHARE * ends[0][0]:  # out far on both sides: a shaft through a collar
                    continue
                ends = [r for _, r in ends]
                axis = pts[mine][label == ends[0]].mean(axis=0) - pts[mine][label == ends[1]].mean(axis=0)
                axis /= np.linalg.norm(axis)
                crossing = ins & (shell == k)
                along = np.abs(b.normals[ti[crossing]] @ axis)
                if wts[crossing].sum() <= 0 or np.average(along, weights=wts[crossing]) < 0.5:  # it passes UNDER b, along b's face: a band over cloth
                    continue
                hug = nearest(samples[id(b)][0], a.tris)[0]  # a band round a limb hugs it all over
                if np.percentile(hug, 90) <= 2.5 * px:
                    continue
                poke = nearest(pts[mine][label == ends[1]], b.tris)[0].max()
                if poke > POKE_MAX_PX * px:  # a rod out a long way is a shaft through a collar
                    continue
                found["through"].append(((a.label, b.label), f"{a.label}: goes through {b.label} and pokes {poke / px:.1f} px out of its far side"))
                break
    for p in pieces:
        weak = [k for k in range(len(p.shells)) if (id(p), k) in touching and (id(p), k) in hold
                and hold[(id(p), k)][0] < SHALLOW_PX * px and hold[(id(p), k)][1] < px * px]  # fmt: skip
        if weak:
            deepest = max(hold[(id(p), k)][0] for k in weak)
            which = p.label if len(p.shells) == 1 else f"{p.label} ({len(weak)} of its {len(p.shells)} shells)"
            found["shallow"].append(((p.label,), f"{which}: held only by joins {deepest / px:.2f} px deep and nothing lying flush"))

    # --- openings: an undrawn face, or a hole in a mesh, that a line of sight from outside reaches
    for p in pieces:
        for fi, f in enumerate(p.faces):
            if f["drawn"] or not (p.face == fi).any():
                continue
            centre = f["loop"].mean(axis=0)
            probes = np.array([centre] + [centre + 0.6 * (c - centre) for c in f["loop"]])
            normal = p.normals[np.nonzero(p.face == fi)[0][0]]
            sides = [f["out"]] if f["out"] is not None else [normal, -normal]
            seen = [s for s in sides if seen_from_outside(probes + s * 0.05 * px, all_tris, s)]
            if seen:
                found["open"].append(((p.label,), f"{p.label}.{f['key']}: undrawn and seen from outside ({facing(seen[0])})"))
        size = 0.0
        for loop in p.holes:
            centre = loop.mean(axis=0)
            mids = (loop + np.roll(loop, -1, axis=0)) / 2
            probes = np.vstack([centre[None], centre + 0.5 * (mids[:: max(1, len(mids) // 12)] - centre)])
            if seen_from_outside(probes, all_tris):
                size += sum(np.linalg.norm(np.roll(loop, -1, axis=0) - loop, axis=1))
        if size:
            found["open"].append(((p.label,), f"{p.label}: a hole in the mesh seen from outside, {size / px:.0f} px round"))

    # --- each drawn face's pixels, holes in the paint, and flats painted on both sides
    for p in pieces:
        bad_diag, bad_stretch, see = [], [], 0
        for fi, f in enumerate(p.faces):
            tris = np.nonzero((p.face == fi) & p.drawn)[0]
            if not len(tris):
                continue
            for t in tris:
                see += transparent(p, t, textures)
            axes = pixel_axes(p.tris[tris[0]], p.uv[tris[0]])
            if not axes or not is_pixel_art:
                continue
            du, dv = axes
            lu, lv = np.linalg.norm(du), np.linalg.norm(dv)
            uvs = p.uv[tris].reshape(-1, 2)
            if np.any(uvs.max(axis=0) - uvs.min(axis=0) < 2):  # a strip or a pixel: no grid to read
                continue
            loop = f["loop"]
            if min(np.ptp(loop @ (du / lu)), np.ptp(loop @ (dv / lv))) < 1.5 * px:  # too small to see its pixels
                continue
            edges = [loop[(k + 1) % len(loop)] - loop[k] for k in range(len(loop))]
            edges = [e / np.linalg.norm(e) for e in edges if np.linalg.norm(e) > 1e-9]
            unit = du / lu
            if len(loop) == 4 and not any(min(abs(unit @ e), np.linalg.norm(np.cross(unit, e))) < DIAGONAL_SIN for e in edges):
                bad_diag.append(f["key"])
            shear = abs(np.dot(du, dv)) / (lu * lv)
            size = math.sqrt(lu * lv)
            if max(lu, lv) / min(lu, lv) > STRETCH or shear > 0.25 or not (1 / STRETCH < size / px < STRETCH):
                bad_stretch.append(f"{f['key']} ({lu / px:.2f} x {lv / px:.2f})")
        if bad_diag:
            found["diagonal"].append(((p.label,), f"{p.label}: pixels across the edges on {shortlist(bad_diag)}"))
        if bad_stretch:
            found["stretch"].append(((p.label,), f"{p.label}: pixels stretched or off the model's size on {shortlist(bad_stretch)} px"))
        if see:
            found["see"].append(((p.label,), f"{p.label}: {see} transparent pixels on drawn faces"))
        found["flipped"] += flat_sides(p, textures, px)

    # --- mirror: left / right pairs, and pieces on the middle against themselves
    lo_all = np.min([p.lo for p in pieces], axis=0)
    hi_all = np.max([p.hi for p in pieces], axis=0)
    if args.mirror_x is not None:
        x0 = args.mirror_x
    else:
        mid = (lo_all[0] + hi_all[0]) / 2
        x0 = 0.0 if abs(mid) <= 0.05 * (hi_all[0] - lo_all[0]) else mid
    by_label = {p.label: p for p in pieces}
    done = set()
    for p in pieces:
        other = counterpart(p.label)
        q = by_label.get(other) if other else None
        if q is None and other is None and len(p.shells) == 1 and p.lo[0] < x0 < p.hi[0]:
            q = p
        if q is None or (q.label, p.label) in done:
            continue
        done.add((p.label, q.label))
        pts, _, tri, bary, inner = samples[id(p)]
        flip = pts * (-1, 1, 1) + (2 * x0, 0, 0)
        dev = nearest(flip, q.tris)[0].max()
        back = samples[id(q)][0] * (-1, 1, 1) + (2 * x0, 0, 0)
        dev = max(dev, nearest(back, p.tris)[0].max())
        if dev > SHAPE_PX * px:
            if q is not p and dev <= SHAPE_MAX_PX * px:
                found["shape"].append(((p.label, q.label), f"{p.label} | {q.label}: nearly each other's mirror, {dev / px:.1f} px off (a slip?)"))
            elif q is not p:  # the user asks of such a pair "should they be mirrored?" (the Gem Drill's stacks)
                found["shape"].append(((p.label, q.label), f"{p.label} | {q.label}: two different shapes, up to {dev / px:.0f} px apart (on purpose?)"))
            continue
        keep = inner & p.drawn[tri]
        if not keep.any():
            continue
        mine = colours(textures, p, tri[keep], bary[keep])
        _, qtri, qat = nearest(flip[keep], q.tris)
        theirs = colours(textures, q, qtri, [bary_of(a, q.tris[t]) for a, t in zip(qat, qtri)])
        both = [i for i, (a, b) in enumerate(zip(mine, theirs)) if a and b]
        if len(both) < 20:
            continue
        rel_a = relative([mine[i] for i in both], p.face[tri[keep]][both])
        rel_b = relative([theirs[i] for i in both], q.face[qtri][both])
        differ = sum(1 for i, ra, rb in zip(both, rel_a, rel_b) if not alike(mine[i], theirs[i], ra, rb)) / len(both)
        if q is not p and differ > PAINT_SHARE:
            found["paint"].append(((p.label, q.label), f"{p.label} | {q.label}: paint not mirrored ({differ:.0%} of it differs)"))
        elif q is p and PAINT_SELF[0] < differ <= PAINT_SELF[1]:  # a few pixels off; more is a design
            found["paint"].append(((p.label,), f"{p.label}: paint not symmetric about x = {x0:g} ({differ:.0%} of it differs)"))

    drawn = sum(int(p.drawn.sum()) for p in pieces)
    tex = textures[0][0].shape[1::-1] if textures and textures[0][0] is not None else None
    budget = {"triangles": drawn, "pieces": len(pieces), "bones": bones, "px": px, "texture": tex, "mirror": x0,
              "pixel_art": is_pixel_art}  # fmt: skip
    return budget, found


def seen_from_outside(points, tris, side=None):
    """Whether a line of sight from far away reaches any of the points: 26 ways out, each blocked by any triangle it
    meets, one the point lies on included (an opening laid flush on another piece is shut by it). With `side`, only
    the ways out on that side."""
    ways = np.array([(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if (x, y, z) != (0, 0, 0)], float)
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    ways = ways + np.array([0.0123, 0.0071, 0.0037])  # off the axes, so no way runs along a face
    if side is not None:
        ways = ways[ways @ side > 0.2]
    v0, e1, e2 = tris[:, 0], tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]
    for point in points:
        o = point - v0
        q = np.cross(o, e1)
        for ray in ways:
            h = np.cross(ray, e2)
            a = dot(e1, h)
            ok = np.abs(a) > 1e-12
            f = np.where(ok, 1 / np.where(ok, a, 1), 0)
            u = f * dot(o, h)
            v = f * dot(q, ray)
            t = f * dot(q, e2)
            if not (ok & (u >= -1e-9) & (v >= -1e-9) & (u + v <= 1 + 1e-9) & (t >= -1e-7)).any():
                return True
    return False


def tone(colour_set):
    return sum(0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2] for c in colour_set) / len(colour_set)


def relative(colour_sets, faces):
    """Each point's tone against the middle tone of its face: the kits shade each face by one fixed light, so the lit
    side of a left piece is the shaded side of its right one, and only the pattern on a face is the paint."""
    tones = np.array([tone(c) for c in colour_sets])
    faces = np.asarray(faces)
    out = np.zeros(len(tones))
    for f in np.unique(faces):
        out[faces == f] = tones[faces == f] - np.median(tones[faces == f])
    return out


def alike(a, b, rel_a, rel_b):
    """Two points of paint agree: no step of tone between them as big as a line of art, and a hue near enough where
    there is one. The kits light every face's same edge, so a mirrored pair never matches at its lit edges."""
    if abs(rel_a - rel_b) > 70:  # a line of the art against its ground, not a lit or shaded edge (each face has one, one way)
        return False
    for ca in a:
        for cb in b:
            ha, sa, _ = colorsys.rgb_to_hsv(*(c / 255 for c in ca))
            hb, sb, _ = colorsys.rgb_to_hsv(*(c / 255 for c in cb))
            if min(sa, sb) < 0.2 or min(abs(ha - hb), 1 - abs(ha - hb)) <= 25 / 360:
                return True
    return False


def flat_sides(piece, textures, px):
    """A flat stood up and painted on both its sides (a coin, a tag, a medal) shows its mark the same way up from each
    side: each side is read as a viewer facing it sees it, world up being up, and compared with the other turned half
    round and mirrored. Only a picture that matches the other better turned or mirrored than as it is counts, so two
    sides painted differently on purpose say nothing (Models.md 85, `turned`: the coin's skull stood on its head)."""
    planes = {}
    for fi, f in enumerate(piece.faces):
        tris = np.nonzero((piece.face == fi) & piece.drawn)[0]
        if not len(tris):
            continue
        t = piece.tris[tris[0]]
        n = np.cross(t[1] - t[0], t[2] - t[0])
        n = n / np.linalg.norm(n)
        if f["out"] is not None:
            n = f["out"]
        elif piece.solid and inside((f["loop"].mean(axis=0) + n * 0.25 * px)[None], piece.tris)[0]:
            n = -n
        if abs(n[1]) > 0.7:  # lying down: no world up to read it by
            continue
        key = tuple(np.round(n, 2)) + (round(float(n @ t[0]) / px),)
        planes.setdefault(key, []).extend(tris)
    out = []
    keys = list(planes)
    for i, ka in enumerate(keys):
        for kb in keys[i + 1 :]:
            na, nb = np.array(ka[:3]), np.array(kb[:3])
            if na @ nb > -0.98:
                continue
            views = []
            for k, n in ((ka, na), (kb, nb)):
                tris = piece.tris[planes[k]]
                centre = (tris.mean(axis=1) * np.linalg.norm(np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]), axis=1)[:, None]).sum(0)
                centre /= np.linalg.norm(np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]), axis=1).sum()
                up = np.array([0.0, 1, 0]) - n * n[1]
                up /= np.linalg.norm(up)
                right = np.cross(-n, up)
                rel = tris.reshape(-1, 3) - centre
                half = np.array([np.abs(rel @ right).max(), np.abs(rel @ up).max()])
                views.append((planes[k], centre, right, up, half))
            half = np.minimum(views[0][4], views[1][4])
            offset = views[1][1] - views[0][1]
            apart = abs(offset @ na)
            sideways = np.linalg.norm(offset - (offset @ na) * na)
            if half.min() < 2 * px or apart > half.max() or sideways > 0.5 * half.min():  # two sides of ONE flat  # a flat, thin for its size: a coin, not a boot's two sides
                continue
            grid = np.stack(np.meshgrid(np.linspace(-0.9, 0.9, 19), np.linspace(-0.9, 0.9, 19)), -1).reshape(-1, 2) * half

            def look(view, ab):
                idx, centre, right, up, _ = view
                pts = centre + ab[:, :1] * right + ab[:, 1:] * up
                d, ti, at = nearest(pts, piece.tris[idx])
                cols = colours(textures, _Sub(piece, idx), ti, [bary_of(a, piece.tris[idx][t]) for a, t in zip(at, ti)])
                return [c if dd <= 0.3 * px else None for c, dd in zip(cols, d)]

            mine = look(views[0], grid)
            score = {}
            for how, turn in (("as it is", (1, 1)), ("upside down", (-1, -1))):
                theirs = look(views[1], grid * turn)
                both = [(a, b) for a, b in zip(mine, theirs) if a and b]
                score[how] = sum(1 for a, b in both if a & b) / len(both) if len(both) >= 20 else 0
            best = max(score, key=score.get)
            if best != "as it is" and score[best] >= 0.6 and score[best] - score["as it is"] >= 0.2:
                out.append(((piece.label,), f"{piece.label}: one side of its flat shows the mark {best} against the other ({score[best]:.0%} match that way, {score['as it is']:.0%} as it is)"))
    return out


class _Sub:
    """A piece's triangles cut to a list, for `colours`."""

    def __init__(self, piece, idx):
        self.tex, self.uv = piece.tex[idx], piece.uv[idx]


def transparent(piece, t, textures):
    ti = piece.tex[t]
    img = textures[ti][0] if ti >= 0 else None
    if img is None:
        return 0
    uv = piece.uv[t]
    lo, hi = np.floor(uv.min(axis=0)).astype(int), np.ceil(uv.max(axis=0)).astype(int)
    lo, hi = np.maximum(lo, 0), np.minimum(hi, (img.shape[1], img.shape[0]))
    if np.any(hi <= lo):
        return 0
    xs, ys = np.meshgrid(np.arange(lo[0], hi[0]) + 0.5, np.arange(lo[1], hi[1]) + 0.5)
    p = np.stack([xs.ravel(), ys.ravel()], -1)
    a, b, c = uv
    den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(den) < 1e-9:
        return 0
    w1 = ((b[1] - c[1]) * (p[:, 0] - c[0]) + (c[0] - b[0]) * (p[:, 1] - c[1])) / den
    w2 = ((c[1] - a[1]) * (p[:, 0] - c[0]) + (a[0] - c[0]) * (p[:, 1] - c[1])) / den
    within = (w1 > 1e-6) & (w2 > 1e-6) & (1 - w1 - w2 > 1e-6)
    cells = p[within].astype(int)
    return int((img[cells[:, 1], cells[:, 0], 3] <= 8).sum())


def facing(v):
    k = int(np.argmax(np.abs(v)))
    return ("seen from -x", "seen from +x", "seen from below", "seen from above", "seen from -z (north)", "seen from +z (south)")[2 * k + (v[k] > 0)]


def shortlist(items, most=4):
    items = list(dict.fromkeys(items))
    return ", ".join(items[:most]) + (f" and {len(items) - most} more" if len(items) > most else "")


def allowed(path):
    """{(rule, piece name patterns)} from <model>.allow, and the lines with no reason."""
    file = Path(str(path).removesuffix(".bbmodel") + ".allow")
    rules, bare = set(), []
    if not file.is_file():
        return rules, bare
    for line in file.read_text().splitlines():
        body, _, reason = line.partition("#")
        body = body.strip()
        if not body:
            continue
        rule, _, names = body.partition(" ")
        rules.add((rule, tuple(n.strip() for n in names.split("|"))))
        if not reason.strip():
            bare.append(line.strip())
    return rules, bare


def excused(rule, names, rules):
    """Whether an .allow line covers a finding: its rule, and its names as patterns (`fang_*`) in either order."""
    for r, patterns in rules:
        if r != rule or len(patterns) != len(names):
            continue
        for order in (names, tuple(reversed(names))):
            if all(fnmatch.fnmatchcase(n, pat) for n, pat in zip(order, patterns)):
                return True
    return False


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("models", nargs="+")
    parser.add_argument("-v", "--verbose", action="store_true")
    parser.add_argument("--mirror-x", type=float, default=None, help="the plane left and right mirror across")
    parser.add_argument("--budget", default="", help="tris=1000,bones=6,pieces=25")
    args = parser.parse_args()
    limits = dict((k, int(v)) for k, v in (kv.split("=") for kv in args.budget.split(",") if kv))
    left = 0
    for path in args.models:
        budget, found = check(path, args)
        rules, bare = allowed(path)
        kept = {k: [msg for names, msg in v if not excused(k, names, rules)] for k, v in found.items()}
        over = [f"{k} {budget.get('triangles' if k == 'tris' else k)} > {n}" for k, n in limits.items()
                if (budget.get("triangles" if k == "tris" else k) or 0) > n]  # fmt: skip
        total = sum(len(v) for v in kept.values()) + len(over)
        left += total
        counts = "  ".join(f"{k} {len(v)}" for k, v in kept.items())
        print(f"{Path(path).name}: {total} to look at | {counts}")
        print(f"   {budget['triangles']} triangles, {budget['pieces']} pieces, {budget['bones']} bones, "
              f"{budget['px']:.4g} units a pixel ({1 / budget['px']:.2f} a unit), texture {budget['texture']}, mirror x = {budget['mirror']:g}"
              + ("" if budget.get("pixel_art") else ", NOT painted in pixels (faces differ): diagonal and stretch not read")
              + (f"   OVER: {', '.join(over)}" if over else ""))  # fmt: skip
        for k, msgs in kept.items():
            for msg in msgs if args.verbose else msgs[:LIST]:
                print(f"   {k:<8} {msg}")
            if not args.verbose and len(msgs) > LIST:
                print(f"   {k:<8} ... {len(msgs) - LIST} more (-v)")
        for line in bare:
            print(f"   allow    no reason given: {line}")
    sys.exit(1 if left else 0)


if __name__ == "__main__":
    main()
