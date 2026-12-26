"""How the cave's silk (tools/maps/webs.py) is drawn, two ways from the same threads (Maps.md 21):

    SOLID    a thread is two faces and the ridge between them, drawn on both sides: from anywhere it has the outline of the closed three-faced one, at two thirds of the triangles. It keeps the points it bends at (LEAN) and ends inside the thread it is tied to.
    PICTURE  what is far, and all a client below High draws: the web painted on a sheet of a few dozen triangles that bulges as the web does, its long ropes still solid.

A picture is white silk with the web in its alpha; a corner of each web's square in it (SPOT) is silk all over, for the ropes."""
import math

import numpy as np

import web_models as W

unit = W.unit
# A point of a thread is kept when leaving it out would move the thread this far (studs), its width counted WIDE times.
LEAN, WIDE = 0.1, 1.2
ROPE_LEAN = 0.25
# Drawn this many times as large, then brought down.
FINE = 4
INK, BRIGHT = (230, 229, 223), (255, 255, 255)


def keeps(points, widths, lean=LEAN):
    both = np.column_stack([points, np.asarray(widths) * WIDE])
    keep, stack = {0, len(points) - 1}, [(0, len(points) - 1)]
    while stack:
        a, b = stack.pop()
        if b - a < 2:
            continue
        along = both[b] - both[a]
        size = along @ along
        inner = both[a + 1:b]
        t = np.clip((inner - both[a]) @ along / size, 0, 1) if size > 1e-12 else np.zeros(len(inner))
        off = np.linalg.norm(inner - (both[a] + t[:, None] * along), axis=1)
        k = int(off.argmax())
        if off[k] > lean:
            keep.add(a + 1 + k)
            stack += [(a, a + 1 + k), (a + 1 + k, b)]
    return sorted(keep)


def blunt(widths):
    """A cross thread thinned to nothing at its ends (web_models.cross) is as wide there as before it: its end is inside what it ties."""
    widths = np.array(widths, float)
    if len(widths) > 2:
        if widths[0] < 0.1 * widths[1]:
            widths[0] = widths[1]
        if widths[-1] < 0.1 * widths[-2]:
            widths[-1] = widths[-2]
    return widths


class Mesh:
    def __init__(self):
        self.P, self.N, self.T, self.F, self.count = [], [], [], [], 0

    def add(self, points, normals, uvs, faces):
        self.P.append(np.asarray(points, float))
        self.N.append(np.asarray(normals, float))
        self.T.append(np.asarray(uvs, float))
        self.F.append(np.asarray(faces, int) + self.count)
        self.count += len(points)

    def stood(self):
        return tuple(np.concatenate(v) for v in (self.P, self.N, self.T, self.F))

    def strip(self, points, sides, ups, uv, uv_side):
        """A thread: `sides` half its width, `ups` its ridge over its middle. Each of its two faces is smooth along it."""
        along = np.gradient(points, axis=0)
        for sign in (1, -1):
            edge, ridge = points + sides * sign, points + ups
            normals = np.cross(along, ridge - edge)
            normals *= np.sign((normals * (ups + sides * sign)).sum(1))[:, None]
            normals /= np.maximum(np.linalg.norm(normals, axis=1), 1e-9)[:, None]
            n = len(points)
            faces = []
            for k in range(n - 1):
                for tri in ((k, k + 1, n + k + 1), (k, n + k + 1, n + k)):
                    p = [(edge if t < n else ridge)[t % n] for t in tri]
                    out = np.cross(p[1] - p[0], p[2] - p[0]) @ normals[k]
                    faces.append(tri if out > 0 else tri[::-1])
            self.add(np.concatenate([edge, ridge]), np.concatenate([normals, normals]), np.concatenate([uv + uv_side * sign, uv]), faces)

    def gem(self, *a):
        one = W.Mesh()
        W.gem(one, *a)
        v = np.array(one.vertices, float)
        self.add(v[:, :3], v[:, 3:6], v[:, 6:8], one.triangles)


def ropes(mesh, threads, knots, lean=LEAN, spot=None):
    """Threads tied from place to place, solid: (points, widths, the way the ridge faces), and knots of silk. `spot`: where a picture is silk all over."""
    at = np.zeros(2) if spot is None else np.array(spot, float)
    for points, widths, normal in threads:
        kept = keeps(points, widths, lean)
        points, half = points[kept], widths[kept] / 2
        along = np.array([unit(points[min(k + 1, len(points) - 1)] - points[max(k - 1, 0)]) for k in range(len(points))])
        sides = np.array([unit(np.cross(normal, a)) for a in along])
        ups = np.array([unit(np.cross(a, s)) for a, s in zip(along, sides)])
        mesh.strip(points, sides * half[:, None], ups * (half * 0.62 + 0.02)[:, None], np.tile(at, (len(points), 1)), np.zeros((len(points), 2)))
    for point, size, tall in knots:
        mesh.gem(np.array(point, float), np.array([0.0, 0, 1]), np.array([0.0, 1, 0]), size, tall, tuple(at))


def solid(made):
    """A region's silk: (points, normals, uvs, faces) in the world."""
    mesh = Mesh()
    for web, frame in made.webs:
        origin, x, y, z = frame
        put = lambda p: origin + x * p[0] + y * p[1] + z * web.bulge(p[0], p[1])
        turn = lambda v: x * v[0] + y * v[1] + z * v[2]
        for points, widths, _ in web.threads:
            widths = blunt(widths)
            world = np.array([put(p) for p in points])
            kept = keeps(world, widths)
            points, world, half = points[kept], world[kept], widths[kept] / 2
            sides, ups, flat = [], [], []
            for k, p in enumerate(points):
                before, after = max(k - 1, 0), min(k + 1, len(points) - 1)
                normal = turn(W.normal_at(web, p))
                sides.append(unit(np.cross(normal, unit(world[after] - world[before]))) * half[k])
                ups.append(normal * web.ridge * (half[k] * 0.62 + 0.02))
                flat.append(unit((points[after] - points[before])[::-1] * (-1, 1)) * half[k])
            scale = W.PIXELS_A_STUD / W.TILE
            mesh.strip(world, np.array(sides), np.array(ups), points * scale, np.array(flat) * scale)
        for point, length, top, end, drop in web.plumbs:
            start, down = put(point), np.array([0.0, -1, 0])
            normal = unit(turn(W.normal_at(web, point)) * (1, 0, 1))
            side = np.cross(down, normal)
            half = np.array([top, end]) / 2
            mesh.strip(np.array([start, start + down * length]), side * half[:, None], normal * (half * 0.62 + 0.02)[:, None], np.tile(np.array(W.paint(point)), (2, 1)), np.zeros((2, 2)))
            mesh.gem(start + down * (length + drop * 0.55), normal, down, drop, 1.7, W.paint(point))
    ropes(mesh, made.loose.free, made.loose.knots)
    return mesh.stood()


# ---------------------------------------------------------------------------------------------------------------------
# The pictures


class Picture:
    """A picture of `wide` by `high` pixels; places on it are 0 to 1, y down."""

    def __init__(self, wide, high):
        from PIL import Image, ImageDraw

        self.wide, self.high = wide, high
        self.shape = Image.new("L", (wide * FINE, high * FINE), 0)
        self.light = Image.new("L", (wide * FINE, high * FINE), 0)
        self.draw, self.glow = ImageDraw.Draw(self.shape), ImageDraw.Draw(self.light)

    def thread(self, points, widths):
        """`points` and `widths` in pixels."""
        points, half = np.asarray(points, float) * FINE, np.asarray(widths, float) * FINE / 2
        for a, b, p, q in zip(points, points[1:], half, half[1:]):
            way = b - a
            if np.linalg.norm(way) < 1e-6:
                continue
            side = unit((-way[1], way[0]))
            self.draw.polygon([tuple(v) for v in (a + side * p, b + side * q, b - side * q, a - side * p)], fill=255)
        for p, r in zip(points, half):
            self.draw.ellipse([*(p - r), *(p + r)], fill=255)

    def dot(self, point, size, tall=1.0, is_light=False):
        p, r = np.asarray(point, float) * FINE, size * FINE / 2
        shape = [(p[0], p[1] - r * tall), (p[0] + r, p[1]), (p[0], p[1] + r * tall), (p[0] - r, p[1])]
        self.draw.polygon(shape, fill=255)
        if is_light:
            self.glow.polygon(shape, fill=255)

    def patch(self, box):
        self.draw.rectangle([v * FINE for v in box], fill=255)

    def save(self, path):
        from PIL import Image

        size = (self.wide, self.high)
        shape, light = (np.asarray(v.resize(size, Image.BOX), float)[..., None] / 255 for v in (self.shape, self.light))
        # The silk's colour is under all of it: a thread's soft edge has no dark rim.
        ink = np.array(INK, float) * (1 - light) + np.array(BRIGHT, float) * light
        Image.fromarray(np.concatenate([ink, shape * 255], 2).round().astype(np.uint8), "RGBA").save(path)


def paint(picture, web, to):
    """All of a web on its sheet; `to`: a place on the sheet in pixels, and how many to a stud."""
    place, scale = to
    for points, widths, _ in web.threads:
        picture.thread([place(p) for p in points], blunt(widths) * scale)
    for point, length, top, end, drop in web.plumbs:
        foot = np.asarray(point, float) + (0, length)
        picture.thread([place(point), place(foot)], np.array([top, end]) * scale)
        picture.dot(place(foot + (0, drop * 0.55)), drop * scale, 1.7)
    for point, size in web.beads:
        picture.dot(place(point), size * scale, 1.0, True)


def sheet(mesh, web, frame, points, faces, uv):
    origin, x, y, z = frame
    at = np.array([origin + x * p[0] + y * p[1] + z * web.bulge(p[0], p[1]) for p in points])
    normals = np.array([x * n[0] + y * n[1] + z * n[2] for n in (W.normal_at(web, np.array(p, float)) for p in points)])
    faces = [f if np.cross(at[f[1]] - at[f[0]], at[f[2]] - at[f[0]]) @ normals[f[0]] > 0 else f[::-1] for f in faces]
    mesh.add(at, normals, [uv(p) for p in points], faces)


SPOT = 6  # a corner of each web's square is silk all over, this many pixels


def orb_far(made, picture, box):
    """An orb web as a picture in `box` (x, y, side in pixels) of `picture`, on a dish cut to its frame, and its ropes. -> the mesh, and how much of what is drawn the dish does not hold (0 to 1)."""
    (web, frame), = made.webs
    outline = np.concatenate([p for p, _, _ in web.threads[:made.sides]])
    low, high = outline.min(0) - 1.0, outline.max(0) + 1.0
    side = float((high - low).max())
    scale = box[2] / side
    shift = np.array(box[:2], float) + (box[2] - (high - low) * scale) / 2
    place = lambda p: (np.asarray(p, float) - low) * scale + shift
    paint(picture, web, (place, scale))
    size = np.array([picture.wide, picture.high], float)
    picture.patch([box[0], box[1], box[0] + SPOT, box[1] + SPOT])
    # The dish: its rim just outside the frame (whose sides bow in, so a corner and two points a side), a ring half way, the hub.
    middle = web.beads[0][0]
    rim = []
    for points, widths, _ in web.threads[:made.sides]:
        for k in (0, 5, 11):
            way = unit(points[k] - middle)
            rim.append(points[k] + way * (1.0 if k == 0 else 0.7))
    rim = np.array(rim)
    order = np.argsort(np.arctan2(*(rim - middle).T[::-1]))
    rim = rim[order]
    n = len(rim)
    ring = middle + (rim[::3] - middle) * 0.55
    m = len(ring)
    points = np.concatenate([rim, ring, [middle]])
    faces = []
    for k in range(m):
        a, b = n + k, n + (k + 1) % m
        faces += [(3 * k, (3 * k + 1) % n, a), ((3 * k + 1) % n, (3 * k + 2) % n, a), ((3 * k + 2) % n, b, a), ((3 * k + 2) % n, (3 * k + 3) % n, b), (a, b, n + m)]
    mesh = Mesh()
    sheet(mesh, web, frame, points, faces, lambda p: place(p) / size)
    ropes(mesh, made.loose.free, made.loose.knots, ROPE_LEAN, (np.array(box[:2]) + SPOT / 2) / size)
    from PIL import Image, ImageDraw

    held = Image.new("L", (picture.wide, picture.high), 0)
    draw = ImageDraw.Draw(held)
    for f in faces:
        draw.polygon([tuple(place(points[i])) for i in f], fill=255)
    held = np.asarray(held)[int(box[1]):int(box[1] + box[2]), int(box[0]):int(box[0] + box[2])] > 0
    shape = np.asarray(picture.shape.resize((picture.wide, picture.high), Image.BOX), float)[int(box[1]):int(box[1] + box[2]), int(box[0]):int(box[0] + box[2])].copy()
    shape[:SPOT + 1, :SPOT + 1] = 0
    return mesh.stood(), float(shape[~held].sum() / shape.sum())


COBWEB = 13.0  # the size a cobweb's sheet is built at: one hangs in the map at its own share of it


def cobweb_far(web, picture, box):
    """A corner cobweb as a picture, on a fan of its own sheet about its corner: the sheet's x and y are the mesh's, and it bellies toward -z (a sheet in a corner of the roof is a mirrored frame, which a part cannot be turned to)."""
    far = COBWEB * 1.3
    scale = box[2] / far
    place = lambda p: np.array(box[:2], float) + np.asarray(p, float) * scale + 2
    paint(picture, web, (place, scale))
    size = np.array([picture.wide, picture.high], float)
    turns, rows = np.radians(np.linspace(0, 90, 6)), (0.45, 0.8, 1.27)
    points = [np.zeros(2)] + [np.array([math.cos(a), math.sin(a)]) * COBWEB * r for r in rows for a in turns]
    # Between its two long arms its rim is nearer.
    last = 1 + 2 * len(turns)
    for k in range(1, len(turns) - 1):
        points[last + k] = points[last + k] * (1.17 / 1.27)
    faces = [(0, 1 + k, 2 + k) for k in range(len(turns) - 1)]
    for row in range(len(rows) - 1):
        a, b = 1 + row * len(turns), 1 + (row + 1) * len(turns)
        for k in range(len(turns) - 1):
            faces += [(a + k, b + k, b + k + 1), (a + k, b + k + 1, a + k + 1)]
    mesh = Mesh()
    sheet(mesh, web, (np.zeros(3), *np.diag([1.0, 1.0, -1.0])), points, faces, lambda p: np.clip(place(p) / size, 0, 1))
    return mesh.stood()


def den_far(made, picture, box):
    """The funnel of her den as a picture on its own sides: `made.funnel` has its lines (each its points from the lip up) and its rings; `made.period` lines are painted, and go round it. What is tied to the roof outside it stays solid."""
    lines, rings, middle = made.funnel
    count = len(lines)
    period = made.period
    wide, high = box[2], box[3]
    size = np.array([picture.wide, picture.high], float)
    picture.patch([box[0], box[1], box[0] + SPOT, box[1] + SPOT])
    top = SPOT + 6
    heights = lines[0][0][:, 1]
    low, up = heights[0] - 0.9, heights[-1]
    chord = 2 * 8.9 * math.sin(math.pi / count)
    across, tall = (wide - 16) / period, (high - top - 2) / (up - low)
    row = lambda y: box[1] + top + (up - y) * tall
    column = lambda k: box[0] + 8 + k * across
    # Pixels are not square here: a line's width is laid across it, a ring's up it.
    for k in range(period + 1):
        points, widths = lines[k % count]
        for (a, p), (b, q) in zip(zip(points, widths), zip(points[1:], widths[1:])):
            ends = [(column(k) - p / 2 * across / chord, row(a[1])), (column(k) + p / 2 * across / chord, row(a[1])), (column(k) + q / 2 * across / chord, row(b[1])), (column(k) - q / 2 * across / chord, row(b[1]))]
            picture.draw.polygon([(x * FINE, y * FINE) for x, y in ends], fill=255)
    for ring in rings:
        for k in range(period):
            points, widths = ring[k]
            share = np.linspace(0, 1, len(points))
            upper = [((column(k + s)) * FINE, (row(p[1]) - w / 2 * tall) * FINE) for s, p, w in zip(share, points, widths)]
            lower = [((column(k + s)) * FINE, (row(p[1]) + w / 2 * tall) * FINE) for s, p, w in zip(share, points, widths)]
            picture.draw.polygon(upper + lower[::-1], fill=255)
    mesh = Mesh()
    keep = [0, 2, 4, len(heights) - 1]
    for k in range(count):
        a, b = lines[k][0], lines[(k + 1) % count][0]
        cell = k % period
        points, uvs = [], []
        for n, i in enumerate(keep):
            for line, col in ((a, cell), (b, cell + 1)):
                p = line[i].copy()
                if n == 0:
                    p = p + (line[0] - line[1]) * (0.9 / abs(line[0][1] - line[1][1]))
                points.append(p)
                uvs.append((column(col), box[1] + top + (up - p[1]) * tall))
        points = np.array(points)
        out = np.array([unit((middle - p) * (1, 0, 1)) for p in points])
        faces = []
        for n in range(len(keep) - 1):
            i = 2 * n
            faces += [(i, i + 1, i + 3), (i, i + 3, i + 2)]
        faces = [f if np.cross(points[f[1]] - points[f[0]], points[f[2]] - points[f[0]]) @ out[f[0]] > 0 else f[::-1] for f in faces]
        mesh.add(points, out, np.array(uvs) / size, faces)

    ropes(mesh, made.outside, [], ROPE_LEAN, (np.array(box[:2]) + SPOT / 2) / size)
    return mesh.stood()
