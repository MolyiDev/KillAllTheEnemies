#!/usr/bin/env python3
"""A finished map packed tighter: by the pixels its faces lie on, not by their boxes, each piece whole and only ever turned by a quarter, so not one pixel a face shows changes.

    import tight
    uvs, maps, gap = tight.pack(uvs, maps, sizes)
        uvs     a list of arrays, a face's corners on the map, in pixels
        maps    the maps that share the layout (colour, glow ..), arrays (rows, columns[, channels])
        sizes   [(wide, tall), ..] tried in order: the first they all fit in is taken; none: ValueError, and nothing is changed
        gap     how many pixels stand between two pieces: 2 (each has an edge of its own colour round it) or, only where that does not fit, 1

For a model whose faces are many small slanted pictures (the boulders: a third of their map was used). New places on the map: mesh and maps go up together. `python3 tools/models/tight.py` tests it."""
import numpy as np
from PIL import Image, ImageDraw

FINE = 16  # how much finer than a pixel a face's outline is drawn to see which pixels it lies on


def lies_on(q, shape):
    """The pixels a face lies on, however little: (first row, first column, a mask)."""
    q = np.asarray(q, float)
    q = q + (q.mean(0) - q) * min(0.5, 0.02 / max(np.abs(q - q.mean(0)).max(), 1e-6))  # a hair in: an edge ON a pixel line is not on the next pixel
    x0, y0 = np.floor(q.min(0)).astype(int)
    x1, y1 = np.floor(q.max(0)).astype(int) + 1
    im = Image.new("L", ((x1 - x0) * FINE, (y1 - y0) * FINE))
    at = [tuple(v) for v in (q - (x0, y0)) * FINE - 0.5]
    ImageDraw.Draw(im).polygon(at, fill=255, outline=255)
    m = np.asarray(im).reshape(y1 - y0, FINE, x1 - x0, FINE).max((1, 3)) > 0
    assert x0 >= 0 and y0 >= 0 and x1 <= shape[1] and y1 <= shape[0], "a face off its map"
    return y0, x0, m


def grown(m, by):
    m = np.pad(m, by)
    for _ in range(by):
        p = np.pad(m, 1)
        m = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:] | p[:-2, :-2] | p[2:, 2:] | p[:-2, 2:] | p[2:, :-2]
    return m


def pieces(uvs, shape):
    """Faces whose pixels touch are one piece: [(faces, first row, first column, mask)]."""
    owner, group = np.full(shape, -1), list(range(len(uvs)))

    def root(k):
        while group[k] != k:
            group[k] = group[group[k]]
            k = group[k]
        return k

    on = [lies_on(q, shape) for q in uvs]
    for k, (y, x, m) in enumerate(on):
        spot = owner[y:y + m.shape[0], x:x + m.shape[1]]
        for other in np.unique(spot[m & (spot >= 0)]):
            group[root(int(other))] = root(k)
        spot[m] = k
    for a, b in ((owner[1:], owner[:-1]), (owner[:, 1:], owner[:, :-1])):
        for i, j in {(int(i), int(j)) for i, j in zip(a[(a >= 0) & (b >= 0) & (a != b)], b[(a >= 0) & (b >= 0) & (a != b)])}:
            group[root(i)] = root(j)
    out = {}
    for k in range(len(uvs)):
        out.setdefault(root(k), []).append(k)
    made = []
    for faces in out.values():
        y0, x0 = min(on[k][0] for k in faces), min(on[k][1] for k in faces)
        y1, x1 = max(on[k][0] + on[k][2].shape[0] for k in faces), max(on[k][1] + on[k][2].shape[1] for k in faces)
        m = np.zeros((y1 - y0, x1 - x0), bool)
        for k in faces:
            y, x, own = on[k]
            m[y - y0:y - y0 + own.shape[0], x - x0:x - x0 + own.shape[1]] |= own
        made.append((faces, y0, x0, m))
    return made


def placed(made, wide, tall, gap):
    """Where each piece goes: [(row, column, quarter turns)], or None. A piece needs `gap` pixels to the next one, none to the map's edge."""
    near = np.zeros((tall, wide), bool)  # every pixel closer than `gap` to a piece that lies already
    where = [None] * len(made)
    for n in sorted(range(len(made)), key=lambda n: (-max(made[n][3].shape), -made[n][3].sum())):
        best = None
        taken = np.fft.rfft2(near.astype(float))
        for turn in range(4):
            m = np.rot90(made[n][3], turn)
            h, w = m.shape
            if h > tall or w > wide or turn > 1 and (m == np.rot90(made[n][3], turn - 2)).all():
                continue
            kernel = np.zeros((tall, wide))
            kernel[:h, :w] = m
            hits = np.fft.irfft2(taken * np.conj(np.fft.rfft2(kernel)), s=(tall, wide))[:tall - h + 1, :wide - w + 1]
            free = np.argwhere(hits < 0.5)
            if len(free):
                score = np.maximum(free[:, 0] + h, 0) * wide + free[:, 1]
                k = int(score.argmin())
                if best is None or score[k] < best[0]:
                    best = (score[k], int(free[k][0]), int(free[k][1]), turn, m)
        if best is None:
            return None
        _, y, x, turn, m = best
        where[n] = (y, x, turn)
        g = grown(m, gap)
        y0, x0 = max(0, y - gap), max(0, x - gap)
        cut = g[y0 - (y - gap):, x0 - (x - gap):][:tall - y0, :wide - x0]
        near[y0:y0 + cut.shape[0], x0:x0 + cut.shape[1]] |= cut
    return where


def pack(uvs, maps, sizes):
    uvs = [np.asarray(q, float) for q in uvs]
    maps = [np.asarray(m) for m in maps]
    shape = maps[0].shape[:2]
    made = pieces(uvs, shape)
    for (wide, tall), gap in ((s, g) for s in sizes for g in (2, 1)):
        where = placed(made, wide, tall, gap)
        if where:
            break
    else:
        raise ValueError(f"{sum(int(m.sum()) for *_, m in made)} pixels in {len(made)} pieces do not fit in any of {sizes}")
    out, known = [np.zeros((tall, wide) + m.shape[2:], m.dtype) for m in maps], np.zeros((tall, wide), bool)
    new = [None] * len(uvs)
    for (faces, y0, x0, m), (y, x, turn) in zip(made, where):
        h, w = m.shape
        mask = np.rot90(m, turn)
        spot = np.s_[y:y + mask.shape[0], x:x + mask.shape[1]]
        assert not known[spot][mask].any()
        for o, src in zip(out, maps):
            o[spot][mask] = np.rot90(src[y0:y0 + h, x0:x0 + w], turn)[mask]
        known[spot] |= mask
        for k in faces:
            u, v = (uvs[k] - (x0, y0)).T
            u, v = ((u, v), (v, w - u), (w - u, h - v), (h - v, u))[turn]  # as np.rot90 turns the pixels
            new[k] = np.round(np.stack([u + x, v + y], 1), 6).clip(0, (wide, tall))  # (a corner may stand a fiftieth of a pixel past its last one: never past the map)
    while not known.all():  # between the pieces: the nearest one's colour, for the map seen from afar
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            take = np.roll(known, (dy, dx), (0, 1)) & ~known
            for o in out:
                o[take] = np.roll(o, (dy, dx), (0, 1))[take]
            known |= take
    check(uvs, maps, new, out)
    return new, out, gap


def check(uvs, maps, new, out):
    """Every face shows on the new maps what it showed on the old, at 200 places each."""
    w = np.random.default_rng(0).dirichlet(np.ones(3), 200)
    for a, b in zip(uvs, new):
        for k in range(1, len(a) - 1):
            p, q = (w @ t[[0, k, k + 1]] for t in (a, b))
            sure = (np.abs(p - np.round(p)) > 1e-6).all(1)  # (a place on a pixel line is either pixel's)
            for m, o in zip(maps, out):
                (x, y), (u, v) = np.floor(p[sure]).astype(int).T, np.floor(q[sure]).astype(int).T
                assert (m[y, x] == o[v, u]).all(), "a face lost a pixel"


if __name__ == "__main__":
    rng = np.random.default_rng(3)
    big = rng.integers(0, 255, (128, 256, 3)).astype(np.uint8)
    faces = [np.array(q, float) + (24 * (k % 10) + 1, 24 * (k // 10) + 1) for k, q in enumerate([[(0, 0), (20, 0), (0, 20)], [(0, 3.5), (18, 0), (20.2, 9), (4, 11)], [(2, 0), (9, 0), (11, 19), (0, 19)]] * 15)]
    uv, (got, glow), gap = pack(faces, [big, big[..., 0]], [(64, 64), (128, 128)])
    print("packed", big.shape[:2], "->", got.shape[:2], "gap", gap)
    assert got.shape[:2] == (128, 128) and glow.shape == (128, 128)
