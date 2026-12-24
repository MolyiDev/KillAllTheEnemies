"""Lay a face so that the lines it needs ARE rows or columns of its pixels, instead of taking the lines out.

A lit edge, a hem or a rim along an edge that is slanted on the picture is a row of teeth. The pass of 2026-12-24 took such lines out and the models lost their detail (the user: "it actually loses
some detail"). Here the face's corners are moved on the MAP a little (never in the model), until each wanted edge runs along the pixels: the line is then whole, and the face keeps its detail.

    places, got = straighten(corners, triangles, lines, level)
        corners    {corner: (x, y) in pixels of the picture}
        triangles  [(corner, corner, corner)], the face or faces the picture covers
        lines      [(corner, corner, weight)] the edges a line runs along, any slant
        level      [(corner, corner)] edges that already run along the pixels and must go on doing so
        places     the corners' new places; got: the lines that lie along the pixels now

rows=True: the rows stay as they are (they are counted by a shared number: by_rows), so a line can only become a column.

An edge is taken only while no triangle's pixels are squeezed or stretched past SQUEEZE and none turns over; the edges of most weight first."""
import numpy as np

SQUEEZE = 1.6


def by_rows(points, values, px, normal):
    """A face whose ROWS are counted by a number its corners share with every other face that has them (a height, how far along a horn, which ring): a band is then one height on both sides of every
    edge, whatever way the faces turn, because along an edge both sides go from the same number to the same number. `points` the face's corners in space, `values` theirs in pixels (one number a CORNER OF
    THE MODEL, never one a face), `px` pixels a stud. The corners' places on the map, or None where the face lies across the count (a cap: it has no rows of it)."""
    points, values, normal = np.asarray(points, float), np.asarray(values, float), np.asarray(normal, float)
    d, v = points[1:] - points[0], values[1:] - values[0]
    a = np.vstack([d, normal])
    slope = np.linalg.lstsq(a, np.append(v, 0.0), rcond=None)[0]
    steep = float(np.linalg.norm(slope))
    if steep < 0.35 * px:
        return None
    side = np.cross(slope / steep, normal)
    across = (points - points[0]) @ side * px
    return np.stack([across - across.min(), values], -1)


def fits(old, new, triangles, squeeze):
    for t in triangles:
        a, b = (np.array([p[t[1]] - p[t[0]], p[t[2]] - p[t[0]]]).T for p in (old, new))
        if abs(np.linalg.det(a)) < 1e-6:
            continue
        m = b @ np.linalg.inv(a)
        s = np.linalg.svd(m, compute_uv=False)
        if np.linalg.det(m) <= 0 or s[0] > squeeze or s[1] < 1 / squeeze:
            return False
    return True


def solve(corners, held):
    """The corners with every held edge's two ends on one row (axis 1) or column (axis 0), on a whole pixel, each moved as little as the rest allow."""
    new = {k: np.array(v, dtype=float) for k, v in corners.items()}
    for axis in (0, 1):
        group = {k: k for k in corners}

        def root(k):
            while group[k] != k:
                k = group[k]
            return k

        for a, b, ax in held:
            if ax == axis:
                group[root(a)] = root(b)
        sets = {}
        for k in corners:
            sets.setdefault(root(k), []).append(k)
        for ks in sets.values():
            if len(ks) > 1:
                at = float(np.round(np.mean([corners[k][axis] for k in ks])))
                for k in ks:
                    new[k][axis] = at
    return new


def straighten(corners, triangles, lines, level=(), squeeze=SQUEEZE, rows=False):
    corners = {k: np.array(v, dtype=float) for k, v in corners.items()}
    way = lambda a, b: int(abs(corners[b][1] - corners[a][1]) <= abs(corners[b][0] - corners[a][0]))  # 1: it becomes a row
    held = [(a, b, way(a, b)) for a, b in level]
    best = solve(corners, held)
    if not fits(corners, best, triangles, squeeze):
        held, best = [], corners
    if rows:
        held, best = [], corners
    got = []
    for a, b, _weight in sorted(lines, key=lambda e: -e[2]):
        for axis in (0,) if rows else (way(a, b), 1 - way(a, b)):
            trial = solve(corners, held + [(a, b, axis)])
            if np.linalg.norm(trial[a] - trial[b]) > 0.5 and fits(corners, trial, triangles, squeeze):
                held, best = held + [(a, b, axis)], trial
                got.append((a, b))
                break
    return best, got


if __name__ == "__main__":  # a taper: both its sides become columns; a thin sliver cannot
    q = {0: (0, 0), 1: (10, 0), 2: (8, 12), 3: (1, 12)}
    new, got = straighten(q, [(0, 1, 2), (0, 2, 3)], [(1, 2, 12), (3, 0, 12)], [(0, 1), (2, 3)])
    print({k: v.tolist() for k, v in new.items()}, got)
    assert len(got) == 2 and new[1][0] == new[2][0] and new[0][0] == new[3][0]
    assert straighten({0: (0, 0), 1: (20, 0), 2: (19, 3)}, [(0, 1, 2)], [(1, 2, 3), (0, 2, 19)], [(0, 1)])[1] == [(1, 2)]
