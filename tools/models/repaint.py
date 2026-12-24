#!/usr/bin/env python3
"""weld.py's layout with the kit's own paint on it, for every kit that paints with CursedTotem's `Picture` (crystals, shards, meteors, pods, machines).

    from repaint import laid
    pictures = laid(pictures)                        # or, in the kit itself, @laid() above the function that makes and paints its pictures
    pictures = laid(pictures, stone=lambda p: ..)    # the options below, each a question asked of a picture

WHY NOT weld() ITSELF: it carries finished pixels over. These kits draw by counting pixels (a line down each ridge, lit on one side and in shade on
the other; vents and lamps counted from the middle and the foot), and a row that is dropped or doubled is a line broken, a light strip gone or
a vent with ragged ends. Here the faces get the same whole pixels their neighbours share (weld.lay_piece) and the kit paints on that grid itself.

HOW: the function is run twice. The first time as it always was, to see every picture there is; then each is given its new grid, and the second time
the n-th picture made is the n-th one's on that grid. So it must make the same pictures in the same order each time, and nothing in the kit changes:
its twins, its mirrored pairs, its sheets and its heat are worked out on the new grid by its own code.

WHAT THERE WAS ROOM FOR STAYS WHAT THERE WAS ROOM FOR. A face laid a pixel narrower still answers "is it 5 wide?" as before (Room), a mark
stamped by hand goes where it went or nowhere (fits), and a picture whose mark lost its room is carried over from the first run as weld does.

A STONE'S SIDE whose foot is broken off on a slant is no rectangle, so weld lays it with its ridges slanted, and a line down a ridge is sliced all
the way. `stone`: it is laid by its two ridges (`ruled`): whole columns from one to the other all the way down, its rows the stone's own height,
counted from its level edge, and only its foot is cut.
"""
import contextlib
import copy
import functools
import io
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from weld import bary, drawn, lay_piece, whole  # noqa: E402

SPREAD = 1.5  # less than weld's 2: both ways at once a face's pixels were 2 to 1, and nothing is lost by it here, a slanted edge's line is drawn whole

RIDGE = 0.36  # how far a ridge may lean across for each pixel down, and still be a column
NARROWS = 0.62  # how narrow a side may get, of its widest, with its columns still running all the way down
SKEW = 1.3  # how far one way of a face's pixels may be stretched
TAPER = 1.5  # how many pixels a face may narrow and still be laid as a rectangle: a ring's piece has mitred ends, and squared, its dashes slant
BENT = 5  # the same for a bar's bent stretch and a broken stone, whose lines run along their slanted sides
MOST = 1.6  # how long a face's pixels may be for their width, at the most, and it is laid as its neighbours want it
no = lambda p: False


class Room(int):
    """A width or a height that answers "is it at least n?" as the picture's first grid did."""

    def __new__(cls, now, then):
        self = int.__new__(cls, now)
        self.then = int(then)
        return self

    def __ge__(self, n):
        return self.then >= n

    def __reduce__(self):
        return int, (int(self),)


def outline(faces):
    """The faces of one picture as one polygon, its corners only: None if they do not make one."""
    if len(faces) == 1:
        pts = [np.asarray(v, float) for v in faces[0]["verts"]]
    else:
        key = lambda v: tuple(np.round(np.asarray(v, float) * 2000).astype(int))
        at, edges = {}, {}
        for f in faces:
            k = [key(v) for v in f["verts"]]
            at.update(zip(k, (np.asarray(v, float) for v in f["verts"])))
            for a, b in zip(k, k[1:] + k[:1]):
                if (b, a) in edges:
                    del edges[b, a]
                else:
                    edges[a, b] = True
        after = {}
        for a, b in edges:
            if a in after:
                return None
            after[a] = b
        if not after:
            return None
        start = here = next(iter(after))
        ring = []
        while True:
            ring.append(here)
            here = after.pop(here, None)
            if here is None:
                return None
            if here == start:
                break
        if after:
            return None
        pts = [at[k] for k in ring]
    out = []
    for k, p in enumerate(pts):
        a, b = p - pts[k - 1], pts[(k + 1) % len(pts)] - p
        if np.linalg.norm(np.cross(a, b)) > 1e-3 * np.linalg.norm(a) * np.linalg.norm(b) or a @ b < 0:
            out.append(p)
    return np.array(out) if len(out) >= 3 else None


def tapers(old):
    """How many pixels wider a four-sided picture is at one end than at the other."""
    d = np.linalg.norm(np.roll(old, -1, 0) - old, axis=1)
    return max(abs(d[0] - d[2]), abs(d[1] - d[3]))


def stretched(at, new):
    """The longest pixel of a face for its width: its corners in space, and on its grid."""
    worst = 1.0
    for j in range(1, len(at) - 1):
        a, b = at[j] - at[0], at[j + 1] - at[0]
        n = np.cross(a, b)
        if np.linalg.norm(n) < 1e-6:
            continue
        x = a / np.linalg.norm(a)
        y = np.cross(n / np.linalg.norm(n), x)
        s = np.linalg.svd(np.array([new[j] - new[0], new[j + 1] - new[0]]).T @ np.linalg.inv(np.array([[a @ x, b @ x], [a @ y, b @ y]])))[1]
        worst = max(worst, s[0] / max(s[1], 1e-6))
    return worst


def ruled(patch, up):
    """Lays a patch by its two ridges, if it has two and a level edge between them. `up`: the stone's own."""
    n = len(patch.ids)
    if n < 4 or len(set(patch.ids)) != n:
        return
    old, high = patch.old, patch.at @ up
    steep, level = [], []
    for a in range(n):
        b = (a + 1) % n
        d = np.abs(old[b] - old[a])
        if d[1] > 1.5 and d[0] < RIDGE * d[1]:
            steep.append((a, b))
        elif abs(high[a] - high[b]) < 0.02 and d[0] > 0.7:
            level.append((a, b))
    if len(steep) != 2 or not level or set(steep[0]) & set(steep[1]):
        return
    steep.sort(key=lambda e: old[list(e), 0].mean())
    top = max(level, key=lambda e: abs(old[e[0], 0] - old[e[1], 0]))
    across = whole(float(np.linalg.norm(patch.at[top[1]] - patch.at[top[0]])))
    ends = []
    for a, b in steep:
        (x0, y0), (x1, y1) = old[a], old[b]
        ends.append(lambda y, x0=x0, y0=y0, k=(x1 - x0) / (y1 - y0): x0 + (y - y0) * k)
    wide = [ends[1](y) - ends[0](y) for y in old[:, 1]]
    if min(wide) < NARROWS * max(wide):
        return
    new = np.zeros((n, 2))
    for k, (x, y) in enumerate(old):
        left, right = ends[0](y), ends[1](y)
        new[k] = np.clip((x - left) / (right - left), 0, 1) * across, high[top[0]] - high[k]
    new[:, 1] -= np.floor(new[:, 1].min() + 1e-3)
    patch.new, patch.kind = new, "ruled"


def outer(at, new, point):
    """A wedge's side: the two ends of its outer edge (the highest on its picture), and how far the wedge's point is from it."""
    n = len(at)
    k = min(range(n), key=lambda a: new[a, 1] + new[(a + 1) % n, 1])
    a, b = at[k], at[(k + 1) % n]
    return a, b, float(np.linalg.norm(np.cross(point - a, (b - a) / np.linalg.norm(b - a))))


def coned(at, new, point, tall):
    """A wedge's side on rows its neighbours share: how far each corner is from its outer edge toward the wedge's `point`, in `tall` rows. Two sides
    that meet say the same of every place on their edge, whatever the slope of each. A side the point is not over keeps its own rows."""
    a, b, deep = outer(at, new, point)
    along = (b - a) / np.linalg.norm(b - a)
    rows = np.array([np.linalg.norm(np.cross(q - a, along)) for q in at]) / max(deep, 1e-9) * tall
    if rows.max() > 1.05 * tall:
        return new
    return np.stack([new[:, 0], rows], axis=1)


def layouts(pictures, px, spread, stone, keep, flat, middle, taper, wedge):
    """{a picture's number: (its patch, the numbers of the pictures on that patch)}. A picture with no entry stays as it was."""
    groups, out = {}, {}
    for n, p in enumerate(pictures):
        ring = None if keep(p) or hasattr(p, "sheet") else outline(p.faces)
        if ring is None:
            continue
        frame = p.block.frame
        key = p.bone, p.piece, tuple(np.round(frame.r.reshape(-1), 3) + 0.0), bool(flat(p))
        groups.setdefault(key, []).append((n, dict(verts=ring, uv=p.flat_of(ring) - (p.u0, p.v0) + (0.0, 4096.0 * n))))
    for key, group in groups.items():
        up = pictures[group[0][0]].block.frame.r[:, 1]
        for patch in lay_piece([f for _, f in group], range(len(group)), px, spread, False, up=up, flat=key[-1]):
            theirs = [group[i][0] for i, _ in patch.members]
            first = np.array([0.0, 4096.0 * theirs[0]])
            patch.old = patch.old - first
            patch.tris = [(c, np.asarray(uv) - first) for c, uv in patch.tris]
            if patch.kind == "flat":  # its own rows, its top one whole (weld lays a level one by the world's)
                lo, span = patch.old.min(0), np.maximum(np.ptp(patch.old, axis=0), 1e-6)
                patch.new = (patch.old - lo) / span * [whole(s) for s in span]
            elif patch.kind in ("quad", "tri"):  # weld counts a face's rows along its slanted side, which is longer than the face is tall
                true, now = np.maximum(np.ptp(patch.old, axis=0), 1e-6), np.ptp(patch.new, axis=0)
                level = len(patch.ids) == 4 and len(set(np.round(patch.new[:, 0], 3))) == 2
                most = BENT if stone(pictures[theirs[0]]) or pictures[theirs[0]].chain else taper
                if level and tapers(patch.old) > most:  # squared, one half of a big face that narrows is sheared: it keeps its own shape
                    patch.kind, patch.new = "flat", (patch.old - patch.old.min(0)) / true * [whole(s) for s in true]
                    now = np.ptp(patch.new, axis=0)
                for k in (0, 1) if level else (1,):
                    if not 1 / SKEW < now[k] / true[k] < SKEW:
                        patch.new[:, k] = np.round(patch.new[:, k] / now[k] * whole(true[k]) * 2) / 2
                if len(theirs) == 1 and stretched(patch.at, patch.new) > MOST:
                    patch.kind, patch.new = "flat", (patch.old - patch.old.min(0)) / true * [whole(s) for s in true]
            if len(theirs) == 1 and stone(pictures[theirs[0]]):
                ruled(patch, up)
            if len(theirs) == 1 and middle(pictures[theirs[0]]):
                was = np.array([int(pictures[theirs[0]].W), int(pictures[theirs[0]].H)], float)
                patch.new = patch.new / np.ceil(patch.new.max(0) - 1e-3) * was
            for n in theirs:
                out[n] = patch, theirs
    # the sides of a wedge: one number of rows from its edge to its point, all round it
    cones = {}
    for n, (patch, theirs) in out.items():
        point = wedge(pictures[n]) if len(theirs) == 1 else None
        if point is not None:
            cones.setdefault((pictures[n].bone, pictures[n].piece), []).append((patch, np.asarray(point, float) * px))
    for sides in cones.values():
        tall = [outer(patch.at, patch.new, point)[2] for patch, point in sides]
        for patch, point in sides:
            patch.new, patch.kind = coned(patch.at, patch.new, point, whole(float(np.mean(tall)))), "wedge"
    # a picture that is another's twin, or its mirror image, is laid as that one is, so the pair stays one painting
    number = {id(p): n for n, p in enumerate(pictures)}
    for n, p in enumerate(pictures):
        q = getattr(p, "twin", None)
        while q is not None and getattr(q, "twin", None) is not None:
            q = q.twin
        if q is None:
            continue
        other = out.get(number[id(q)])
        if other is None:
            out.pop(n, None)
        else:
            out[n] = like(p, q, other[0], getattr(p, "flipped", False), px), [n]
    for n, (patch, theirs) in list(out.items()):  # one half of a pair is another's twin: the other half is drawn by itself
        if any(m not in out or out[m][1] != theirs for m in theirs):
            out[n] = patch, [n]
    return out


def like(p, q, patch, turned, px):
    """`q`'s patch as `p`'s own; `turned`: turned over."""
    over = lambda uv, wide: np.stack([wide - uv[:, 0], uv[:, 1]], axis=1) if turned else uv
    new = copy.copy(patch)
    mine = q.flat_of(patch.at / px) - (q.u0, q.v0)  # in `q`'s own frame: a folded pair's corners are in its first half's, which may be the other one
    new.old, new.new = over(mine, int(q.W)), over(patch.new, np.ceil(patch.new[:, 0].max() - 1e-3))
    new.at = p.at * px + (new.old[:, :1] + p.u0) * p.across + (new.old[:, 1:] + p.v0) * p.down
    new.tris = [(c, over(np.asarray(uv), int(q.W))) for c, uv in patch.tris]
    return new


def grid(self, patch, px, theirs, number):
    """The picture on the patch's grid."""
    W, H = (max(1, int(np.ceil(v - 1e-3))) for v in patch.new.max(0))
    ii, jj = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
    q = np.stack([ii, jj], axis=-1)
    best, world, holds = np.full((H, W), -np.inf), np.zeros((H, W, 3)), np.zeros((H, W), int)
    self.tris = []
    for k, (corners, _) in enumerate(patch.tris):
        flat, solid = patch.new[list(corners)], patch.at[list(corners)] / px
        w = bary(flat, q)
        if w is None:
            continue
        self.tris.append((flat, solid))
        inside = w.min(-1)
        take = inside > best
        best = np.where(take, inside, best)
        world[take] = (w @ solid)[take]
        holds[take] = k
    mask = best >= -1e-6
    if not mask.any():  # thinner than a pixel all the way
        mask[:] = True
    if len(theirs) > 1:
        whose = [next(theirs[m] for m, (_, w) in enumerate(patch.members) if set(c) <= set(w)) for c, _ in patch.tris]
        self.mine = np.array([n == number for n in whose])[holds]
    frame = self.block.frame
    self.W, self.H, self.mask, self.world = Room(W, self.W), Room(H, self.H), mask, world
    self.u0 = self.v0 = 0.0
    self.local = ((world - frame.p) @ frame.r) / getattr(frame, "k", 1.0)
    self.x, self.y, self.z = self.local[..., 0], self.local[..., 1], self.local[..., 2]
    self.i, self.j = np.meshgrid(np.arange(W), np.arange(H))
    self.mid = np.abs(self.i - (W - 1) / 2)
    self.over, self.under = self.run(mask), self.run(mask[::-1])[::-1]
    self.left, self.right = self.run(mask.T).T, self.run(mask.T[::-1])[::-1].T
    unit = lambda v: v / np.linalg.norm(v)
    if self.chain:
        a, b, before, long = self.chain[:4]
        self.t = (before + (world - a) @ unit(b - a)) / long
    elif self.grow:
        root, tip = self.grow
        self.t = np.clip((world - root) @ unit(tip - root) / np.linalg.norm(tip - root), 0, 1)
    self.tone, self.other = np.zeros((H, W), dtype=int), []


def carried(new, old, patch):
    """The first run's paint on the new grid, brought over pixel by pixel."""
    marks = np.zeros(old.tone.shape, int)
    for k, (y, x, _ramp, _tone) in enumerate(old.other):
        marks[y, x] = k + 1
    new.tone, marks, known = drawn(patch, [old.tone, marks, old.mask.astype(int)])
    new.other = [(int(y), int(x), *old.other[marks[y, x] - 1][2:]) for y, x in zip(*np.nonzero(marks))]
    new.ramp = old.ramp
    if known.any():
        new.mask = known > 0


def classes(Base, px, plan, first, carry):
    """The two Pictures the two runs are given."""

    class Seen(Base):
        def __init__(self, faces):
            super().__init__(faces)
            self.room = []
            first.append(self)

        def fits(self, rows, i, j):
            self.room.append(bool(super().fits(rows, i, j)))
            return self.room[-1]

    class Laid(Base):
        made = []

        def __init__(self, faces):
            super().__init__(faces)
            self.number = len(Laid.made)
            Laid.made.append(self)
            self.was = first[self.number]
            assert len(self.was.faces) == len(faces) and np.allclose(self.was.at, self.at), "the second run made another picture than the first"
            self.found, self.asked, self.lost = 0, iter(self.was.room), False
            if self.number in plan:
                self.patch, self.theirs = plan[self.number]
                grid(self, self.patch, px, self.theirs, self.number)

        def flat_of(self, pts):
            if not hasattr(self, "tris"):
                return super().flat_of(pts)
            out = []
            for v in np.asarray(pts, float):
                near = None
                for flat, solid in self.tris:
                    w = np.linalg.lstsq(np.vstack([solid.T, np.ones(3)]), np.append(v, 1.0), rcond=None)[0]
                    if near is None or w.min() > near[0]:
                        near = w.min(), w @ flat
                out.append(near[1])
            out = np.array(out)
            # a twin's outline may be a hair off the one it is laid as: a corner past its picture is on its edge
            held = np.clip(out, 0, [int(self.W), int(self.H)])
            return held if np.abs(held - out).max() < 1.6 else out

        def fits(self, rows, i, j):
            has = i >= 0 and j >= 0 and i + len(rows[0]) <= int(self.W) and j + len(rows) <= int(self.H) and bool(self.mask[j:j + len(rows), i:i + len(rows[0])].all())
            if not self.lost and hasattr(self, "patch"):
                had = next(self.asked, True)
                self.lost = had and not has
                has = had and has
            self.found += has
            return has

        def image(self):
            if hasattr(self, "patch"):
                twin = getattr(self, "twin", None)
                if twin is not None and not getattr(self, "flipped", False):
                    return twin.image()
                self.settle()
                if len(self.theirs) > 1:
                    halves = [Laid.made[n] for n in self.theirs]
                    if len({h.ramp for h in halves}) == 1:  # a pixel on the fold is one half's or the other's, whole
                        for h in halves:
                            h.settle()
                        whole_one = object.__new__(Base)
                        whole_one.__dict__.update(self.__dict__, tone=self.tone.copy(), other=[])
                        for h in halves:
                            src = h if getattr(h, "twin", None) is None or getattr(h, "flipped", False) else h.twin
                            whole_one.tone[h.mine] = src.tone[h.mine]
                            whole_one.other += [o for o in src.other if h.mine[o[0], o[1]]]
                        return Base.image(whole_one)
            return super().image()

        def settle(self):
            """Its paint is done: was a mark lost on the way?"""
            if getattr(self, "settled", False):
                return
            self.settled = True
            if (self.lost and self.found < sum(self.was.room) or carry(self.was)) and len(self.theirs) == 1:
                carried(self, self.was, self.patch)

    return Seen, Laid


def laid(paints=None, spread=SPREAD, stone=no, carry=no, keep=no, flat=no, middle=no, taper=TAPER, wedge=lambda p: None, mend=None):
    """The function that makes and paints a kit's pictures, on the grid. `stone`: laid by its ridges. `carry`: its paint brought over from the first run
    (scattered chips would fall anew). `keep`: left as it was. `flat`: weld's, each flat its own whole pixels and nobody's.
    `middle`: as many columns and rows as it had, whole ones (a mark counted from its middle, a die's spots, is another mark on one more or less).
    `taper`: how many pixels a face may narrow and still be squared (BENT for broken stones).
    `mend`: called with (the first run's pictures, the plan) once it is laid: a kit that knows its shapes lays some of them itself (Enemies/Mummy/mummy.py `level_walls`).
    `wedge`: the place a side's wedge comes to a point at, or None: its bands then run round the stone at one height (`coned`)."""
    if paints is None:
        return functools.partial(laid, spread=spread, stone=stone, carry=carry, keep=keep, flat=flat, middle=middle, taper=taper, wedge=wedge, mend=mend)

    @functools.wraps(paints)
    def twice(*args, **named):
        import totem_pixel as tp
        Base, first, plan = tp.Picture, [], {}
        Seen, Laid = classes(Base, tp.PX, plan, first, carry)
        try:
            tp.Picture = Seen
            with contextlib.redirect_stdout(io.StringIO()):
                paints(*args, **named)
            plan.update(layouts(first, tp.PX, spread, stone, keep, flat, middle, taper, wedge))
            if mend:
                mend(first, plan)
            tp.Picture = Laid
            return paints(*args, **named)
        finally:
            blocks = tp.Picture.blocks
            tp.Picture = Base
            Base.blocks = blocks

    return twice
