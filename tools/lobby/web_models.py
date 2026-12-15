"""The black market's webs as models: smooth tapered ribbons of silk, each web one mesh (and its beads of light a
second), from the repo's root:

    python3 tools/lobby/web_models.py build            every piece in every look, as .mesh files ror reads, and counts
    python3 tools/lobby/web_models.py bench [look]     the bench scenes (a cave corner) and their renders

A web is designed flat, on its own sheet in studs (x, y), as threads: a centre line, a width at each point of it. The
sheet is then bulged (it sags and billows, nothing on its tied edges) and stood in the world by three points. Because
every thread is drawn on the one sheet, its paint is the sheet's own (8 pixels a stud, level, whatever way a thread
runs).

What makes a thread read as silk and not as a rod: it is widest where it is tied and thins away from it, it hangs
(never a straight line), a cross thread bows toward the web's heart and widens into the two it joins, and no two
gaps are tied at the same heights."""
import json
import math
import os
import random
import struct
import subprocess
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Assets", "models", "Lobby", "BlackMarket", "webs")
PREVIEW = os.path.join(ROOT, "Assets", "models", "Lobby", "BlackMarket", "preview", "webs")

PIXELS_A_STUD = 8
TILE = 64

# ---------------------------------------------------------------------------------------------------------------------
# Curves on the sheet


def bezier(a, c, b, count):
    t = np.linspace(0, 1, count)[:, None]
    return (1 - t) ** 2 * np.array(a) + 2 * t * (1 - t) * np.array(c) + t**2 * np.array(b)


def hung(a, b, sag, down, count):
    """From `a` to `b`, hanging `sag` of its length toward `down` (a unit on the sheet) at its middle."""
    a, b = np.array(a, float), np.array(b, float)
    middle = (a + b) / 2 + np.array(down) * sag * np.linalg.norm(b - a)
    return bezier(a, 2 * middle - (a + b) / 2, b, count)


def lengths(points):
    steps = np.linalg.norm(np.diff(points, axis=0), axis=1)
    return np.concatenate([[0], np.cumsum(steps)])


def at_share(points, share):
    """The point `share` of the way along a line of points, by length."""
    run = lengths(points)
    return np.array([np.interp(share * run[-1], run, points[:, k]) for k in range(points.shape[1])])


def unit(v):
    v = np.array(v, float)
    size = np.linalg.norm(v)
    return v / size if size > 1e-9 else v


class Web:
    """Threads on a sheet. `threads`: (points N x 2, widths N, sunk start, sunk end); `beads`: (point, size);
    `plumbs`: (point, length, width at its top, at its end, its drop's size), a thread hanging straight down in the
    world from a point of the sheet, a drop of silk at its end."""

    inset = False
    # Which side of the sheet a cut thread's ridge stands on: 1 its belly's, -1 the other.
    ridge = 1
    # A sheet that is not a bulged plane (a cocoon's, wrapped round an egg): where a point of it is in space.
    surface = None

    def __init__(self, bulge):
        self.threads, self.beads, self.plumbs, self.bulge, self.wide = [], [], [], bulge, {}
        # Threads off the sheet: (points in space, widths, the way their ridge faces); and knots of silk: (point, size, tall).
        self.free, self.knots = [], []

    def thread(self, points, widths, sunk=(False, False)):
        self.threads.append((np.array(points, float), np.array(widths, float), sunk))
        self.know(points, widths)

    def know(self, points, widths):
        """Remembers a line's widths, for the threads tied to it."""
        self.wide[id(points)] = (points, np.array(widths, float))

    def width_at(self, points, share):
        known = self.wide.get(id(points))
        if known is None:
            return 0.0
        run = lengths(known[0])
        return float(np.interp(share * run[-1], run, known[1]))


def tapered(count, root, tip, foot=0.0, power=1.4):
    """Widths down a thread tied at its start: `root` there, thinning to `tip`, and `foot` wider again over its last
    tenth, where it is stuck down."""
    t = np.linspace(0, 1, count)
    widths = tip + (root - tip) * (1 - t) ** power
    if foot:
        widths += foot * np.clip((t - 0.88) / 0.12, 0, 1) ** 2
    return widths


def joined(count, middle, ends):
    """Widths along a cross thread: `middle` wide, widening to `ends` where it runs into the threads it ties."""
    s = np.abs(np.linspace(-1, 1, count))
    return middle + (ends - middle) * s**2.6


def cross(web, left, right, share_left, share_right, toward, bow, width, rng, drip=None, down=(0, 1)):
    """A thread from one radial to the next, bowed toward `toward`. Returns its middle."""
    a, b = at_share(left, share_left), at_share(right, share_right)
    chord = np.linalg.norm(b - a)
    if chord < 0.45:
        return None
    middle = (a + b) / 2
    pull = unit(np.array(toward) - middle)
    control = middle + pull * bow * chord * 2
    wide_left, wide_right = web.width_at(left, share_left), web.width_at(right, share_right)
    if web.inset:
        # A flat ribbon stops at the edge of the one it ties (two see-through ribbons one over the other show).
        a = a + unit(control - a) * wide_left * 0.46
        b = b + unit(control - b) * wide_right * 0.46
    # It is widest where it meets the edge of each thread it ties (never wider than that thread), and from there to
    # that thread's middle, under its ridge, it thins away: it melts into it, with no end left standing on it.
    reach = max(float(np.linalg.norm(b - a)), 1e-6)
    edge_left, edge_right = min(wide_left / 2 / reach, 0.2), min(wide_right / 2 / reach, 0.2)
    s = np.concatenate([[0.0], np.linspace(edge_left, 1 - edge_right, 9), [1.0]]) if not web.inset else np.linspace(0, 1, 9)
    t = s[:, None]
    points = (1 - t) ** 2 * a + 2 * t * (1 - t) * np.array(control) + t**2 * b
    widths = width + (width * 1.3) * np.abs(2 * s - 1) ** 2.6
    for wide, near in ((wide_left, 1 - s), (wide_right, s)):
        if wide:
            widths = np.where(near > 0.5, np.minimum(widths, width + (max(wide * 0.9, width) - width) * near**2.6), widths)
    if not web.inset:
        widths[0], widths[-1] = widths[1] * 0.02, widths[-2] * 0.02
    web.thread(points, widths, (False, False))
    mid = points[len(points) // 2]
    if drip:
        web.plumbs.append((mid, drip, width * 1.5, width * 0.55, width * 2.6))
    return mid


# ---------------------------------------------------------------------------------------------------------------------
# The webs


def sail(seed=3, high=9.5, out=13.5, deep=7.5, radials=6, thick=1.0, rings=7, juice=1.0, far_y=None):
    """The corner sail: one knot high on a wall, threads fanning down from it to a line across the floor, the last of
    them a thick free edge. Sheet: the knot at (0, 0), y down the wall to its foot, x out along the floor line."""
    rng = random.Random(seed)
    foot_wall = np.array([-1.2, high])
    foot_far = np.array([out, high * 0.98 if far_y is None else far_y])
    apex = np.array([0.0, 0.0])
    reach = np.linalg.norm(foot_far - apex)

    def bulge(x, y):
        if y < 0:
            # Over the knot: its two ties lean back into the wall the sheet stands just off.
            return 0.24 * -y
        point = np.array([x, y])
        floor = high + (foot_far[1] - high) * min(max(x / out, 0), 1)
        rho = np.clip(np.linalg.norm(point) / max(np.linalg.norm(point) + max(floor - y, 0) * 1.15, 1e-6), 0, 1)
        across = np.clip((x + 1.2 * y / high) / max(out * y / high + 1.2 * y / high, 1e-6), 0, 1) if y > 1e-6 else 0
        return deep * 0.16 * math.sin(math.pi * rho) * math.sin(math.pi * 0.5 * across) ** 0.8

    web = Web(bulge)
    lines = []
    for i in range(radials):
        share = (i / (radials - 1)) ** 1.25
        foot = foot_wall + (foot_far - foot_wall) * (0.07 + 0.93 * share) + np.array([rng.uniform(-0.25, 0.25), 0])
        is_edge = i == radials - 1
        # Every thread hangs the same way and the farther ones more, so no two cross.
        sag = 0.045 + 0.05 * share
        points = hung(apex, foot, sag, unit((-0.75, 0.66)), 19)
        root = (0.5 if is_edge else 0.36) * thick
        tip = (0.2 if is_edge else 0.11) * thick
        web.thread(points, tapered(19, root, tip, foot=0.2 * thick), (False, True))
        lines.append(points)
    # A second, short strand off the knot up the wall, and one down it: the knot is tied, not floating.
    web.thread(hung(apex, (-2.2, -1.6), 0.08, (0, 1), 5), tapered(5, 0.3 * thick, 0.1 * thick, foot=0.12 * thick), (False, True))
    web.thread(hung(apex, (1.9, -2.3), 0.1, (0, 1), 5), tapered(5, 0.26 * thick, 0.09 * thick, foot=0.12 * thick), (False, True))
    for i in range(radials - 1):
        share = 0.34 + rng.uniform(0, 0.08)
        k = 0
        while share < 0.95 and k < rings:
            lean = rng.uniform(-0.045, 0.045)
            width = (0.085 + 0.05 * (1 - share)) * thick
            wants_drip = juice and rng.random() < 0.16 * juice and 0.35 < share < 0.8
            cross(web, lines[i], lines[i + 1], share + lean, share - lean * 0.6 + rng.uniform(-0.02, 0.02), apex,
                  0.2 + rng.uniform(-0.03, 0.05), width, rng, drip=rng.uniform(0.7, 1.7) if wants_drip else None)
            share += (0.085 + 0.05 * share) * (1.25 - 0.5 * rng.random()) * (7 / rings)
            k += 1
    web.ridge = -1
    web.beads.append((apex, 0.34 * thick))
    for i in rng.sample(range(radials), 3):
        web.beads.append((at_share(lines[i], rng.uniform(0.35, 0.8)), 0.2 * thick))
    web.size = (out + 3.5, high + 3)
    web.reach = reach
    return web


def cobweb(seed=5, radius=6.0, radials=7, thick=1.0, rings=6, juice=1.0):
    """The corner cobweb: threads fanned out of a square corner, tied ring on ring, its two outer threads curving back
    to land on the two faces. Sheet: the corner at (0, 0), the faces along +x and +y."""
    rng = random.Random(seed)
    corner = np.array([0.0, 0.0])

    def bulge(x, y):
        rho = min(math.hypot(x, y) / radius, 1.2)
        angle = math.atan2(max(y, 0), max(x, 1e-6)) / (math.pi / 2)
        return radius * 0.13 * rho**1.6 * math.sin(math.pi * min(max(angle, 0), 1)) ** 1.2

    web = Web(bulge)
    lines, tips = [], []
    for i in range(radials):
        share = i / (radials - 1)
        angle = math.radians(7 + 76 * share + (rng.uniform(-3, 3) if 0 < i < radials - 1 else 0))
        far = radius * (1 + rng.uniform(-0.1, 0.12)) * (1.0 if 0 < i < radials - 1 else 1.22)
        tip = np.array([math.cos(angle), math.sin(angle)]) * far
        if i == 0:
            tip = np.array([far, 0.0])
            points = bezier(corner, (far * 0.55, far * 0.2), tip, 15)
        elif i == radials - 1:
            tip = np.array([0.0, far])
            points = bezier(corner, (far * 0.2, far * 0.55), tip, 15)
        else:
            side = unit((-math.sin(angle), math.cos(angle))) * rng.uniform(-0.04, 0.04) * far
            points = bezier(corner, tip / 2 + side, tip, 15)
        is_edge = i in (0, radials - 1)
        web.thread(points, tapered(15, 0.34 * thick, (0.15 if is_edge else 0.09) * thick, foot=0.2 * thick if is_edge else 0.0),
                   (True, is_edge))
        lines.append(points)
        tips.append(tip)
    for i in range(radials - 1):
        share, k = 0.2 + rng.uniform(0, 0.05), 0
        while share < 0.9 and k < rings - 1:
            lean = rng.uniform(-0.03, 0.03)
            wants_drip = juice and rng.random() < 0.1 * juice and share > 0.45
            cross(web, lines[i], lines[i + 1], share + lean, share - lean, corner, 0.17 + rng.uniform(-0.02, 0.05),
                  (0.08 + 0.04 * (1 - share)) * thick, rng, drip=rng.uniform(0.5, 1.2) if wants_drip else None, down=unit((0.7, 0.7)))
            share += (0.12 + 0.07 * share) * (1.2 - 0.4 * rng.random()) * (6 / rings)
            k += 1
        # The rim: the outermost thread, thicker, tying the tips.
        cross(web, lines[i], lines[i + 1], 1.0 if 0 < i else 0.86, 1.0 if i + 1 < radials - 1 else 0.86, corner,
              0.2, 0.13 * thick, rng)
    web.beads.append((corner + 0.25, 0.3 * thick))
    for i in rng.sample(range(1, radials - 1), 2):
        web.beads.append((tips[i], 0.2 * thick))
    web.size = (radius * 1.3, radius * 1.3)
    return web


def orb(seed=11, radius=9.0, spokes=15, thick=1.0, juice=1.0, back=1.75, pins=None, hair=None, bowl=None):
    """The orb web: a hub off its middle, spokes out to a frame of thick threads hung between five pins, rings spun
    round and round, each bowed to the hub. Sheet: the hub near (0, 0), y down."""
    rng = random.Random(seed)
    hub = np.array([rng.uniform(-0.6, 0.6), rng.uniform(-1.0, -0.2)])

    def bulge(x, y):
        # A shallow bowl toward the room; past the frame its guy lines lean back to the rock behind it.
        r = math.hypot(x, y)
        return radius * 0.07 * max(0.0, 1 - (r / (bowl or radius * 1.5)) ** 2) - back * min(max((r - radius * 1.12) / (radius * 0.42), 0), 1.4)

    web = Web(bulge)
    turn = rng.uniform(0, 360)
    corners, frame = [], []
    if pins is None:
        # Five pins round it, each its own distance out.
        for k in range(5):
            angle = math.radians(turn + k * 360 / 5 + rng.uniform(-14, 14))
            way = np.array([math.cos(angle), math.sin(angle)])
            corners.append((way * radius * rng.uniform(1.0, 1.18), way * radius * rng.uniform(1.5, 1.75)))
    else:
        # Pins given (where the rock is): the frame's corner is on each one's line, as far out as the web is wide.
        for pin in pins:
            pin = np.array(pin, float)
            far = np.linalg.norm(pin)
            corners.append((pin / far * min(radius * rng.uniform(1.0, 1.18), far - 2.0), pin))
    pins = len(corners)
    for k in range(pins):
        (a, pin), (b, _) = corners[k], corners[(k + 1) % pins]
        middle = (a + b) / 2
        side = hung(a, b, 0.13, unit(-middle), 17)
        web.thread(side, joined(17, 0.2 * thick, 0.34 * thick), (True, True))
        frame.append(side)
        # The guy line from the frame's corner out to its pin, parting in two before it.
        guy = hung(a, pin, 0.04, (0, 1), 7)
        web.thread(guy, tapered(7, 0.36 * thick, 0.22 * thick, foot=0.2 * thick), (True, True))
        part = at_share(guy, 0.55)
        along = unit(pin - a)
        for sign in (1, -1):
            off = pin + np.array([-along[1], along[0]]) * sign * radius * 0.16 + along * 0.2
            if hair:
                off = hair(part, off)
                if off is None:
                    continue
            web.thread(hung(part, off, 0.05, (0, 1), 6), tapered(6, 0.18 * thick, 0.1 * thick, foot=0.16 * thick), (True, True))
    outline = np.concatenate(frame)

    def to_frame(way):
        """Where the ray from the hub along `way` meets the frame."""
        best = None
        for p, q in zip(outline, np.roll(outline, -1, axis=0)):
            edge = q - p
            det = way[0] * -edge[1] + way[1] * edge[0]
            if abs(det) < 1e-9:
                continue
            rel = p - hub
            t = (rel[0] * -edge[1] + rel[1] * edge[0]) / det
            s = (way[0] * rel[1] - way[1] * rel[0]) / det
            if t > 0 and -1e-6 <= s <= 1 + 1e-6 and (best is None or t < best):
                best = t
        return best

    lines, reaches, angles = [], [], []
    for k in range(spokes):
        angle = math.radians((k + rng.uniform(-0.22, 0.22)) * 360 / spokes)
        way = np.array([math.cos(angle), math.sin(angle)])
        far = to_frame(way)
        if far is None:
            continue
        tip = hub + way * far
        side = np.array([-way[1], way[0]]) * rng.uniform(-0.02, 0.02) * far
        points = bezier(hub, (hub + tip) / 2 + side, tip, 12)
        web.thread(points, joined(12, 0.1 * thick, 0.2 * thick), (True, True))
        lines.append(points)
        reaches.append(far)
        angles.append(angle)
    count = len(lines)
    for i in range(count):
        j = (i + 1) % count
        # The hub's own tight rings, then the open ground, then the spiral.
        for near in (0.45, 0.85):
            cross(web, lines[i], lines[j], near / reaches[i], near / reaches[j], hub, 0.1, 0.07 * thick, rng)
        r = 2.0 + rng.uniform(0, 0.25)
        while True:
            a, b = r * (1 + rng.uniform(-0.03, 0.03)), r * (1 + rng.uniform(-0.03, 0.03))
            if max(a / reaches[i], b / reaches[j]) > 0.93:
                break
            wants_drip = juice and rng.random() < 0.06 * juice and math.sin(angles[i]) > -0.2 and r > 4
            cross(web, lines[i], lines[j], a / reaches[i], b / reaches[j], hub, 0.14 + rng.uniform(-0.02, 0.04),
                  (0.07 + 0.02 * r / radius) * thick, rng, drip=rng.uniform(0.8, 2.0) if wants_drip else None)
            r += 0.62 + r * 0.075
    web.beads.append((hub, 0.42 * thick))
    for i in rng.sample(range(count), 6):
        web.beads.append((at_share(lines[i], rng.uniform(0.3, 0.9)), 0.2 * thick))
    web.size = (radius * 3.6, radius * 3.6)
    web.pins = [pin for _, pin in corners]
    return web


def drape(seed=7, span=16.0, drop=3.6, thick=1.0, juice=1.0, lift=None, deep=1e9):
    """The drape: a thick thread hung from wall to wall, swags of thinner thread hung under it end to end (no two as
    wide or as deep), each tied up to it by a few threads, drips with a drop at their ends. Sheet: its two pins at
    (0, 0) and (span, lift), y down."""
    rng = random.Random(seed)
    a, b = np.array([0.0, 0.0]), np.array([span, rng.uniform(-1.2, 1.2) if lift is None else lift])

    def bulge(x, y):
        return 0.6 * math.sin(math.pi * min(max(x / span, 0), 1)) * max(y, 0) / max(drop, 1e-6)

    web = Web(bulge)
    rope = hung(a, b, drop * 0.55 / span, (0, 1), 25)
    web.thread(rope, joined(25, 0.22 * thick, 0.46 * thick), (True, True))
    share = 0.03
    while share < 0.9:
        wide = min(rng.uniform(0.12, 0.3), 0.97 - share)
        if wide < 0.07:
            break
        start, end = at_share(rope, share), at_share(rope, share + wide)
        chord = np.linalg.norm(end - start)
        swag = hung(start, end, min(rng.uniform(0.3, 0.52), deep / chord), (0, 1), 17)
        web.thread(swag, joined(17, 0.11 * thick, 0.24 * thick), (True, True))
        # Its ties up to the rope: each bowed toward the swag's middle, none at the same share of it.
        ties = max(1, round(chord / 1.5))
        over = np.array([at_share(rope, share + wide * k / 6) for k in range(7)])
        web.know(over, np.full(7, 0.26 * thick))
        heart = (start + end) / 2 + (0, chord * 0.2)
        for k in range(ties):
            at = (k + 0.5 + rng.uniform(-0.25, 0.25)) / ties
            cross(web, over, swag, at, at + rng.uniform(-0.06, 0.06), heart, 0.08, 0.08 * thick, rng)
        if juice and rng.random() < 0.75 * min(juice, 1.3):
            foot = at_share(swag, rng.uniform(0.35, 0.65))
            web.plumbs.append((foot, rng.uniform(0.9, 2.6), 0.15 * thick, 0.06 * thick, 0.24 * thick))
        web.beads.append((start, 0.2 * thick))
        share += wide * rng.uniform(0.82, 1.0)
    web.size = (span, drop + 5)
    return web


# The cocoon (BlackMarketController/Cocoon, which shares these two): how tall and how wide its egg is.
COCOON_HEIGHT, COCOON_RADIUS = 6.2, 2.3


def egg_radius(share):
    """The egg's radius this far down it (0 the cap, 1 the tip): fuller under its middle, as a hung weight is."""
    v = share * 2 - 1
    return COCOON_RADIUS * math.sqrt(max(1 - v * v, 0)) * (0.86 + 0.14 * v)


def egg_point(share, turn, swell=1.0):
    """A point of the egg: its front is -z, `turn` goes round from there."""
    radius = egg_radius(share) * swell
    return np.array([math.sin(turn) * radius, COCOON_HEIGHT / 2 - share * COCOON_HEIGHT, -math.cos(turn) * radius])


# How far under the egg's tip its threads are gathered to a point: the bead hangs there.
COCOON_STALK = 0.6
# The knot over it (its line is tied there), and the share of the height down to which the threads are still coming
# out from the knot; the same under it: from COCOON_HIP down they leave the egg for the point its bead hangs from.
COCOON_KNOT = np.array([0.0, COCOON_HEIGHT / 2 + 1.1, 0.0])
COCOON_UNDER = np.array([0.0, -COCOON_HEIGHT / 2 - COCOON_STALK, 0.0])
COCOON_SHOULDER, COCOON_HIP = 0.17, 0.88


def cocoon_point(share, turn):
    """A point of the cocoon's own shape, a drop: the egg between its shoulder and its hip, and from each of those a
    sweep to a point (the knot over it, the bead under it) that leaves the egg along the egg's own slope."""
    share = min(max(share, 0.0), 1.0)
    if COCOON_SHOULDER <= share <= COCOON_HIP:
        return egg_point(share, turn)
    if share > COCOON_HIP:
        foot, end, t, far = egg_point(COCOON_HIP, turn), COCOON_UNDER, (1 - share) / (1 - COCOON_HIP), 0.55
        slope = unit(foot - egg_point(COCOON_HIP - 0.02, turn))
    else:
        foot, end, t, far = egg_point(COCOON_SHOULDER, turn), COCOON_KNOT, share / COCOON_SHOULDER, 1.25
        slope = unit(foot - egg_point(COCOON_SHOULDER + 0.02, turn))
    control = foot + slope * far
    return (1 - t) ** 2 * end + 2 * t * (1 - t) * control + t**2 * foot


def cocoon(seed=21, meridians=7, thick=0.85, juice=1.0):
    """A cocoon's silk, a net bag hung by its mouth: every thread leaves the knot its line is tied to, sweeps out onto
    the egg's shoulder and runs down it to the tip, where they are gathered again into the stalk its bead hangs on;
    gap by gap they are tied with threads that hang between them; drips under it. Its front is left open over the
    weapon it holds. Nothing crosses anything: a thread meets another only where it runs into it. Sheet: x round it
    (a turn times its radius), y down it (a share of its height), so the webs' own threads and ties are drawn on
    it; it is in the cocoon's own space (y up, its middle at 0)."""
    rng = random.Random(seed)
    high, wide = COCOON_HEIGHT, COCOON_RADIUS
    # How far either side of dead ahead (radians) is left open, between which shares of the height.
    window, rows = 0.72, (0.2, 0.82)
    knot, shoulder = COCOON_KNOT, COCOON_SHOULDER

    def surface(point):
        return cocoon_point(point[1] / high, point[0] / wide)

    web = Web(lambda x, y: 0.0)
    web.surface = surface
    # The threads from knot to tip: the two by the window stand back from it, each one wanders a little.
    lines = []
    count = 29
    for m in range(meridians):
        turn = (m + 0.5) * 2 * math.pi / meridians
        if m == 0:
            turn = window + 0.08
        elif m == meridians - 1:
            turn = 2 * math.pi - window - 0.08
        wander, phase = rng.uniform(0.04, 0.09), rng.uniform(0, 6.28)
        t = np.linspace(0, 1, count)
        points = np.array([[(turn + wander * math.sin(v * 5.2 + phase) * math.sin(math.pi * v) ** 2) * wide, (0.012 + 0.985 * v) * high]
                           for v in t])
        # Widest where it is tied (the knot), thinning down the egg, wider again where the tip gathers them.
        widths = (0.085 + 0.1 * (1 - t) ** 1.6) * thick
        web.thread(points, widths, (True, True))
        lines.append(points)
    # The ties: each hangs toward the tip between its two threads and widens into both; none across the window but
    # over and under it.
    for i in range(meridians):
        j = (i + 1) % meridians
        left = lines[i]
        right = lines[j] + (np.array([2 * math.pi * wide, 0.0]) if j == 0 else 0)
        if j == 0:
            web.know(right, web.wide[id(lines[j])][1])
        is_window = j == 0
        share = shoulder - 0.02 + rng.uniform(0, 0.05)
        while share < 0.85:
            if not (is_window and rows[0] - 0.04 < share < rows[1] + 0.02):
                lean_by = rng.uniform(-0.045, 0.045)
                under = (left[0][0] + right[0][0]) / 2
                wants_drip = juice and share > 0.6 and rng.random() < 0.3 * juice
                cross(web, left, right, share + lean_by, share - lean_by, (under, high * 4), 0.13 + rng.uniform(-0.02, 0.05),
                      (0.06 + 0.025 * (1 - share)) * thick, rng, drip=rng.uniform(0.45, 1.0) if wants_drip else None)
            share += rng.uniform(0.12, 0.17)
    # The knot the threads leave (small: they cover it). Under it they run into the bead itself: no knot of silk there
    # (`held`: where another part takes their ends, and within how far, for gaps()).
    web.held = [(COCOON_UNDER, BEAD_OVER * 0.6)]
    web.knots.append((knot, 0.4 * thick, 1.2))
    return web


# How far the bead's top stands over the point the threads are gathered to: their ends are inside it.
BEAD_OVER = 0.22


def cocoon_shell(swell=0.93, sides=10, rows=9):
    """The cocoon's body under its silk (drawn see-through): the same drop in flat faces, a little inside the
    threads, closed to a point at both ends. In the cocoon's own space."""
    mesh = Mesh()

    def at(share, turn):
        point = cocoon_point(share, turn)
        return np.array([point[0] * swell, point[1], point[2] * swell])

    shares = [0.05 + 0.9 * r / (rows - 1) for r in range(rows)]
    rings = [[at(share, (k + 0.5 * (r % 2)) * 2 * math.pi / sides) for k in range(sides)] for r, share in enumerate(shares)]

    def face(corners):
        corners = list(corners)
        lies = np.cross(corners[1] - corners[0], corners[2] - corners[0])
        if np.linalg.norm(lies) < 1e-9:
            return
        middle = (corners[0] + corners[1] + corners[2]) / 3
        if np.dot(lies, (middle[0], 0.0, middle[2])) + lies[1] * (middle[1] / (COCOON_HEIGHT / 2)) * 1e-3 < 0:
            corners = corners[::-1]
        mesh.face(corners, [(0, 0)] * 3)

    for r in range(rows - 1):
        for k in range(sides):
            n = (k + 1) % sides
            a, b = rings[r][k], rings[r][n]
            if r % 2 == 0:
                face((a, rings[r + 1][k], b))
                face((rings[r + 1][(k - 1) % sides], rings[r + 1][k], a))
            else:
                face((a, rings[r + 1][n], b))
                face((rings[r + 1][k], rings[r + 1][n], a))
    # Its two ends, each a fan to its point: no hole left at either.
    top, under = at(0.0, 0.0), at(1.0, 0.0)
    for k in range(sides):
        n = (k + 1) % sides
        face((top, rings[0][k], rings[0][n]))
        face((under, rings[-1][k], rings[-1][n]))
    return mesh


def drop_bead(size=0.5, tall=1.5):
    """The bead at a cocoon's tip (it burns in its weapon's rarity): a cut drop, about its own middle."""
    mesh = Mesh()
    gem(mesh, np.zeros(3), np.array([0.0, 0, 1]), np.array([0.0, 1, 0]), size, tall, (0, 0))
    return mesh


# ---------------------------------------------------------------------------------------------------------------------
# Meshes


class Mesh:
    def __init__(self):
        self.vertices, self.triangles = [], []

    def face(self, corners, uvs, normal=None):
        """A flat face of three or four corners (each a point of the sheet's space), its own vertices, its normal its
        own unless one is given."""
        if normal is None:
            normal = unit(np.cross(corners[1] - corners[0], corners[2] - corners[0]))
        first = len(self.vertices)
        for point, uv in zip(corners, uvs):
            self.vertices.append((*point, *normal, *uv))
        for k in range(1, len(corners) - 1):
            self.triangles.append((first, first + k, first + k + 1))

    def count(self):
        return len(self.triangles)


# A point of a thread is left out when the thread without it passes within this of it (studs: a quarter of a pixel),
# its width counted as a third way to be off.
LEAN = 0.014


def lean(points, widths, placed):
    """The thread with the points it does not need left out (a line through three of them is one length). Judged
    where the thread is in space (`placed`), never on its sheet: a thread straight on a sheet wrapped round an egg
    is a curve, and left to two points it ran inside the egg, short of everything tied to it."""
    both = np.column_stack([placed, widths])
    keep = np.zeros(len(points), bool)
    keep[[0, -1]] = True
    stack = [(0, len(points) - 1)]
    while stack:
        first, last = stack.pop()
        if last - first < 2:
            continue
        a, b = both[first], both[last]
        along = b - a
        size = np.dot(along, along)
        inner = both[first + 1 : last]
        t = np.clip((inner - a) @ along / size, 0, 1) if size > 1e-12 else np.zeros(len(inner))
        off = np.linalg.norm(inner - (a + t[:, None] * along), axis=1)
        worst = int(np.argmax(off))
        if off[worst] > LEAN:
            keep[first + 1 + worst] = True
            stack += [(first, first + 1 + worst), (first + 1 + worst, last)]
    return points[keep].copy(), widths[keep].copy()


def gaps(web):
    """How far each thread's two ends are, in space, from the nearest other thread as it is built (or a knot): a
    list of distances (0 inside a knot). An end that is tied is on what it is tied to."""
    built = []
    for points, widths, _ in web.threads:
        kept, _ = lean(points, widths, np.array([lift(web, point) for point in points]))
        built.append(np.array([lift(web, point) for point in kept]))
    knots = [(np.array(point, float), size / 2) for point, size, _ in web.knots] + list(getattr(web, "held", []))
    found = []
    for k, line in enumerate(built):
        for end in (line[0], line[-1]):
            best = min((max(float(np.linalg.norm(end - knot)) - half, 0.0) for knot, half in knots), default=1e9)
            for other_k, other in enumerate(built):
                if other_k == k:
                    continue
                a, b = other[:-1], other[1:]
                along = b - a
                t = np.clip(((end - a) * along).sum(axis=1) / np.maximum((along * along).sum(axis=1), 1e-12), 0, 1)
                best = min(best, float(np.linalg.norm(a + t[:, None] * along - end, axis=1).min()))
            found.append(best)
    return found


def lift(web, point):
    if web.surface:
        return web.surface(point)
    return np.array([point[0], point[1], web.bulge(point[0], point[1])])


def normal_at(web, point, step=0.05):
    if web.surface:
        # A sheet wrapped round a body: its normal is the way out of the body, from the sheet's own slopes.
        across = web.surface(point + np.array([step, 0.0])) - web.surface(point - np.array([step, 0.0]))
        down = web.surface(point + np.array([0.0, step])) - web.surface(point - np.array([0.0, step]))
        return unit(np.cross(across, down))
    x, y = point
    dx = (web.bulge(x + step, y) - web.bulge(x - step, y)) / (2 * step)
    dy = (web.bulge(x, y + step) - web.bulge(x, y - step)) / (2 * step)
    return unit((-dx, -dy, 1.0))


def paint(point):
    scale = PIXELS_A_STUD / TILE
    return (point[0] * scale, point[1] * scale)


SINK = 0.12


def build(web, section, frame):
    """The web's mesh and its beads'. `section`: "flat" (a ribbon seen from both sides) or "cut" (a thread with four
    faces, a ridge down its middle: seen from its edge too, and each face catching its own light)."""
    silk, beads = Mesh(), Mesh()
    _, x, y, z = frame
    down = np.array([-x[1], -y[1], -z[1]])

    def strip(rows):
        for (c0, s0, n0, p0, f0), (c1, s1, n1, p1, f1) in zip(rows, rows[1:]):
            if section == "flat":
                corners = [c0 - s0, c0 + s0, c1 + s1, c1 - s1]
                uvs = [paint(p0 - f0), paint(p0 + f0), paint(p1 + f1), paint(p1 - f1)]
                silk.face(corners, uvs, (n0 + n1) / 2)
                silk.face(corners[::-1], uvs[::-1], -(n0 + n1) / 2)
                continue
            # Three faces: a flat back and a ridge (a fourth face bought nothing a camera could tell).
            deep0, deep1 = (np.linalg.norm(s0) * 0.62 + 0.02) * web.ridge, (np.linalg.norm(s1) * 0.62 + 0.02) * web.ridge
            ring0 = [(c0 + s0, p0 + f0), (c0 + n0 * deep0, p0), (c0 - s0, p0 - f0)]
            ring1 = [(c1 + s1, p1 + f1), (c1 + n1 * deep1, p1), (c1 - s1, p1 - f1)]
            for q in range(3):
                (a, ua), (b, ub) = ring0[q], ring0[(q + 1) % 3]
                (c, uc), (d, ud) = ring1[(q + 1) % 3], ring1[q]
                # A thread that turns as it goes has faces that are not flat: each is two triangles, each wound by
                # its own way out (as one face, its second half faced inward and was a dark notch at the bend).
                inside = (c0 + c1 + (n0 * deep0 + n1 * deep1) / 3) / 2
                for corners, uvs in (([a, d, c], [ua, ud, uc]), ([a, c, b], [ua, uc, ub])):
                    lies = np.cross(corners[1] - corners[0], corners[2] - corners[0])
                    if np.linalg.norm(lies) < 1e-10:
                        continue
                    if np.dot(lies, (corners[0] + corners[1] + corners[2]) / 3 - inside) < 0:
                        corners, uvs = corners[::-1], uvs[::-1]
                    silk.face(corners, [paint(uv) for uv in uvs])

    for points, widths, sunk in web.threads:
        points, widths = lean(points, widths, np.array([lift(web, point) for point in points]))
        # A tied end runs on a little, into what it is tied to.
        for end, is_sunk in ((0, sunk[0]), (-1, sunk[1])):
            if is_sunk:
                near = points[1] if end == 0 else points[-2]
                points[end] = points[end] + unit(points[end] - near) * SINK * 0.5
        rows = []
        for k, point in enumerate(points):
            before, after = points[max(k - 1, 0)], points[min(k + 1, len(points) - 1)]
            centre = lift(web, point)
            along = unit(lift(web, after) - lift(web, before))
            normal = normal_at(web, point)
            side = unit(np.cross(normal, along))
            half = widths[k] / 2
            flat_side = unit((after - before)[::-1] * (-1, 1))
            rows.append((centre, side * half, normal, point, flat_side * half))
        strip(rows)
    # What hangs: straight down in the world, whatever way the sheet leans, from just inside its thread.
    for point, length, top, end, drop in web.plumbs:
        start = lift(web, point)
        normal = normal_at(web, point)
        side = np.cross(normal, down)
        if np.linalg.norm(side) < 0.3:
            side = np.cross(np.array([1.0, 0, 0]), down)
        side = unit(side)
        normal = unit(np.cross(down, side))
        rows = []
        for k in range(3):
            t = k / 2
            half = (top + (end - top) * t**0.8) / 2
            rows.append((start + down * (length * t - (0.03 if k == 0 else 0)), side * half, normal, point + (0, length * t),
                         np.array([half, 0.0])))
        strip(rows)
        gem(silk, start + down * (length + drop * 0.55), normal, down, drop, 1.7, paint(point + (0, length)))
    for points, widths, normal in web.free:
        rows = []
        for k, point in enumerate(points):
            along = unit(points[min(k + 1, len(points) - 1)] - points[max(k - 1, 0)])
            side = unit(np.cross(normal, along))
            rows.append((point, side * widths[k] / 2, unit(np.cross(along, side)), np.zeros(2), np.zeros(2)))
        strip(rows)
    for point, size, tall in web.knots:
        gem(silk, np.array(point, float), np.array([0.0, 0, 1]), np.array([0.0, 1, 0]), size, tall, (0, 0))
    for point, size in web.beads:
        gem(beads, lift(web, point), normal_at(web, point), None, size, 1.0, paint(point))
    return silk, beads


def gem(mesh, centre, normal, long, size, tall, uv):
    """An eight-faced bead, `tall` times as long along `long` as it is wide (a drop)."""
    if long is None:
        long = unit(np.cross(normal, (1.0, 0, 0)))
    x = np.cross(long, normal)
    tips = [long * -size * 0.5 * tall, long * size * 0.5 * tall]
    belt = [x * size * 0.5, normal * size * 0.5, -x * size * 0.5, -normal * size * 0.5]
    for tip in tips:
        for q in range(4):
            corners = [centre + tip, centre + belt[q], centre + belt[(q + 1) % 4]]
            outward = (corners[0] + corners[1] + corners[2]) / 3 - centre
            if np.dot(np.cross(corners[1] - corners[0], corners[2] - corners[0]), outward) < 0:
                corners = corners[::-1]
            mesh.face(corners, [uv, uv, uv])


def in_world(mesh, frame):
    """The mesh stood in the world: points, normals, uvs, triangles."""
    origin, x, y, z = frame
    world = np.array([origin + x * v[0] + y * v[1] + z * v[2] for v in mesh.vertices]).reshape(-1, 3)
    normals = np.array([x * v[3] + y * v[4] + z * v[5] for v in mesh.vertices]).reshape(-1, 3)
    uvs = np.array([(v[6], v[7]) for v in mesh.vertices]).reshape(-1, 2)
    triangles = mesh.triangles
    # A frame that mirrors the sheet turns every face inside out: wind them back.
    if np.dot(np.cross(x, y), z) < 0:
        triangles = [(a, c, b) for a, b, c in triangles]
    return world, normals, uvs, np.array(triangles, int).reshape(-1, 3)


def write_joined(path, stood_meshes):
    """Several meshes already in the world (in_world's) as one mesh file about its box's middle. Returns the middle,
    the size and the triangles."""
    points, normals, uvs, triangles, base = [], [], [], [], 0
    for world, normal, uv, faces in stood_meshes:
        points.append(world)
        normals.append(normal)
        uvs.append(uv)
        triangles.append(faces + base)
        base += len(world)
    points, normals, uvs, triangles = (np.concatenate(v) for v in (points, normals, uvs, triangles))
    low, high = points.min(axis=0), points.max(axis=0)
    middle = (low + high) / 2
    out = bytearray(b"version 2.00\n")
    out += struct.pack("<HBBII", 12, 36, 12, len(points), len(triangles))
    for point, normal, uv in zip(points, normals, uvs):
        out += struct.pack("<9f", *(point - middle), *normal, uv[0], 1 - uv[1], 0.0)
    for triangle in triangles:
        out += struct.pack("<3I", *triangle)
    open(path, "wb").write(bytes(out))
    # The same mesh as Roblox takes it for an upload, beside it.
    from black_market_flags import write_glb

    write_glb(os.path.splitext(path)[0] + ".glb", {
        "positions": (points - middle).astype(np.float32), "normals": normals.astype(np.float32), "uvs": uvs.astype(np.float32),
        "colors": np.full((len(points), 4), 255, dtype=np.uint8), "faces": triangles,
    }, os.path.splitext(os.path.basename(path))[0], False)
    return [float(v) for v in middle], [float(v) for v in np.maximum(high - low, 0.05)], len(triangles)


def write_mesh(path, mesh, frame):
    """A Roblox mesh file (version 2.00) about its box's middle, in the world's space. Returns the middle and size."""
    origin, x, y, z = frame
    world = np.array([origin + x * v[0] + y * v[1] + z * v[2] for v in mesh.vertices])
    normals = np.array([x * v[3] + y * v[4] + z * v[5] for v in mesh.vertices])
    triangles = mesh.triangles
    # A frame that mirrors the sheet turns every face inside out: wind them back.
    if np.dot(np.cross(x, y), z) < 0:
        triangles = [(a, c, b) for a, b, c in triangles]
    low, high = world.min(axis=0), world.max(axis=0)
    middle = (low + high) / 2
    out = bytearray(b"version 2.00\n")
    out += struct.pack("<HBBII", 12, 36, 12, len(world), len(triangles))
    for point, normal, vertex in zip(world, normals, mesh.vertices):
        out += struct.pack("<9f", *(point - middle), *normal, vertex[6], 1 - vertex[7], 0.0)
    for triangle in triangles:
        out += struct.pack("<3I", *triangle)
    open(path, "wb").write(bytes(out))
    return [float(v) for v in middle], [float(v) for v in np.maximum(high - low, 0.05)]


def stood(a, b, c, belly):
    """The sheet's frame from three world points: its origin at `a`, its y toward `b`, its x in the plane toward `c`.
    Its z (the way a bulge above 0 goes) is toward the point `belly`."""
    a, b, c = (np.array(p, float) for p in (a, b, c))
    y = unit(b - a)
    x = unit((c - a) - y * np.dot(c - a, y))
    z = np.cross(x, y)
    return a, x, y, z if np.dot(z, np.array(belly, float) - a) > 0 else -z


# ---------------------------------------------------------------------------------------------------------------------
# Paint


def tile(path, tones, seed=1, grow=8):
    """The sheet's paint: silk in flat tones, a few pixels of light and of shade in small runs along the level, drawn
    `grow` times over so an offline render shows the pixels the game samples sharp."""
    from PIL import Image, ImageColor

    rng = random.Random(seed)
    base, light, shade, deep = (ImageColor.getrgb(tone) for tone in tones)
    image = Image.new("RGB", (TILE, TILE), base)
    for _ in range(520):
        x, y, run = rng.randrange(TILE), rng.randrange(TILE), rng.choice((1, 2, 2, 3, 4))
        tone = rng.choices((light, shade, deep), (4, 5, 2))[0]
        for k in range(run):
            image.putpixel(((x + k) % TILE, y), tone)
    image.resize((TILE * grow, TILE * grow), Image.NEAREST).save(path)


# ---------------------------------------------------------------------------------------------------------------------
# Looks and the bench

SILK = ("#e6e5df", "#f6f5f1", "#d3d4dc", "#c4c6d4")
LOOKS = {
    # The reference as it is: flat ribbons, see-through.
    "A_ribbon": {"section": "flat", "thick": 1.0, "material": "SmoothPlastic", "fade": 0.38, "paint": False, "color": "#e9e6dc",
                 "dense": 1.0, "juice": 0.0, "beads": False},
    # Ours: a cut thread (four faces, a ridge), solid, painted in the sheet's pixels, beads of light on its knots.
    "B_cut": {"section": "cut", "thick": 1.0, "material": "SmoothPlastic", "fade": 0.0, "paint": True, "color": "#e6e5df",
              "dense": 1.0, "juice": 1.0, "beads": True},
    # The match's silk (fine glowing thread) with the new shapes: all of it light.
    "C_glow": {"section": "cut", "thick": 0.8, "material": "Neon", "fade": 0.0, "paint": False, "color": "#8f8d86",
               "dense": 1.15, "juice": 1.0, "beads": True},
    # Few fat threads, a toy's web: thick, see-through a little, big drops.
    "D_fat": {"section": "cut", "thick": 1.7, "material": "SmoothPlastic", "fade": 0.0, "paint": True, "color": "#e6e5df",
              "dense": 0.62, "juice": 1.6, "beads": True},
}
BEAD = "#d6d4cc"
ROCK = ("#2a2b33", "#23242b", "#1c1d23", "#16171c")


def pieces(look):
    """Each web of the kit in this look, with where it stands in the bench's cave corner (floor y 0, a wall at z 0
    facing +z, a wall at x 0 facing +x): name, web, frame."""
    thick, dense, juice = look["thick"], look["dense"], look["juice"]
    return [
        ("Sail", sail(thick=thick, radials=max(5, round(6 * dense)), rings=max(4, round(7 * dense)), juice=juice),
         stood((14.0, 9.5, 0.15), (15.0, 0.0, 0.6), (5.0, 0.0, 10.0), (10.0, 1.0, 1.0))),
        ("Cobweb", cobweb(thick=thick, radials=max(5, round(7 * dense)), rings=max(4, round(6 * dense)), juice=juice),
         stood((0.0, 15.65, 0.0), (0.0, 15.65, 6.0), (6.0, 15.65, 0.0), (3.0, 0.0, 3.0))),
        ("Orb", orb(thick=thick, spokes=max(9, round(15 * dense)), juice=juice),
         stood((38.0, 13.0, 1.6), (38.0, 3.0, 1.2), (48.0, 13.0, 1.6), (38.0, 8.0, 20.0))),
        ("Drape", drape(thick=thick, juice=juice), stood((60.0, 13.5, 0.0), (60.0, 3.5, 0.0), (72.0, 13.5, 11.0), (60.0, 5.0, 11.0))),
    ]


def build_look(name):
    look = LOOKS[name]
    Web.inset = look["section"] == "flat"
    folder = os.path.join(OUT, name)
    os.makedirs(folder, exist_ok=True)
    texture = os.path.join(folder, "silk.png")
    tile(texture, SILK)
    parts, total = [], 0
    for piece, web, frame in pieces(look):
        silk, beads = build(web, look["section"], frame)
        middle, size = write_mesh(os.path.join(folder, f"{piece}.mesh"), silk, frame)
        parts.append({"name": piece, "mesh": os.path.join(folder, f"{piece}.mesh"), "at": middle, "size": size,
                      "color": look["color"], "material": look["material"], "fade": look["fade"],
                      "texture": texture if look["paint"] else None})
        line = f"  {piece}: {silk.count()} triangles"
        if look["beads"] and beads.count():
            middle, size = write_mesh(os.path.join(folder, f"{piece}Beads.mesh"), beads, frame)
            parts.append({"name": piece + "Beads", "mesh": os.path.join(folder, f"{piece}Beads.mesh"), "at": middle,
                          "size": size, "color": BEAD, "material": "Neon", "fade": 0.0, "texture": None})
            line += f" + {beads.count()} of beads"
        total += silk.count()
        print(line)
    print(f"{name}: {total} triangles of silk")
    json.dump(parts, open(os.path.join(folder, "parts.json"), "w"), indent=1)
    return parts


CAMERAS = {
    "sail": {"mode": "lookAt", "eye": [20.0, 5.0, 13.5], "target": [10.0, 4.2, 3.2], "fov": 55},
    "sail_close": {"mode": "lookAt", "eye": [14.5, 2.6, 8.5], "target": [10.0, 2.4, 4.2], "fov": 50},
    "cobweb": {"mode": "lookAt", "eye": [8.5, 9.5, 8.5], "target": [1.2, 14.6, 1.2], "fov": 50},
    "orb": {"mode": "lookAt", "eye": [38.0, 9.0, 27.0], "target": [38.0, 10.5, 1.5], "fov": 60},
    "orb_close": {"mode": "lookAt", "eye": [45.0, 8.0, 10.0], "target": [38.5, 10.0, 1.5], "fov": 55},
    "drape": {"mode": "lookAt", "eye": [57.0, 8.5, 16.0], "target": [66.5, 10.5, 5.5], "fov": 55},
}


def bench(*names):
    for name in names or LOOKS:
        parts = build_look(name)
        folder = os.path.join(PREVIEW, name)
        os.makedirs(folder, exist_ok=True)
        scene = os.path.join(OUT, name, "bench.rbxm")
        spec = os.path.join(OUT, name, "bench.json")
        json.dump({"parts": parts, "rock": ROCK}, open(spec, "w"))
        subprocess.run(["lune", "run", "tools/lobby/web_models.luau", spec, scene], check=True, cwd=ROOT)
        env = dict(os.environ)
        subprocess.run(["ror", "render", scene, "--out", folder, "--size", "1280x800", "--camera",
                        json.dumps(list(CAMERAS.values())), "--background", "#0c0c10", "--lighting-from",
                        os.path.join(OUT, "lighting.rbxl"), "--disable", "Lighting.DepthOfField"], check=True, cwd=ROOT, env=env,
                       stdout=subprocess.DEVNULL)
        for k, view in enumerate(CAMERAS):
            os.replace(os.path.join(folder, f"camera{k + 1}.png"), os.path.join(folder, f"{view}.png"))
        subprocess.run(["montage", *[os.path.join(folder, f"{view}.png") for view in CAMERAS], "-tile", "3x2", "-geometry",
                        "853x533+2+2", "-background", "black", os.path.join(folder, "sheet.png")], check=True)
        print(f"-> {folder}")


# The cocoons' bench: one of each rarity a stock can hold and a second Uncommon, each with a weapon of its rarity.
COCOONS = (
    ("#5adc6e", "Uncommon/Ak47"), ("#50a0ff", "Rare/Scar"), ("#b464ff", "Epic/HarpoonGun"), ("#ffbe3c", "Legendary/LaserCannon"),
    ("#ff4650", "Mythic/DoubleAxe"), ("#5adc6e", "Uncommon/Revolver"),
)
LAIR_VIEWS = "Assets/models/Bosses/Spider/pixel"


def cocoon_spec():
    """The cocoon's three meshes as files (its own space, about each one's middle), its weapons' models with their
    meshes and maps as files, and the spec cocoon_scene.luau reads."""
    folder = os.path.join(OUT, "cocoon")
    os.makedirs(folder, exist_ok=True)
    own = (np.zeros(3), np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, 1.0]))
    made = cocoon()
    silk, _ = build(made, "cut", own)
    off = gaps(made)
    print(f"  cocoon: {len(off)} thread ends, the farthest from what it is tied to {max(off):.3f} studs, {sum(1 for v in off if v > 0.02)} over 0.02")
    spec = {"height": COCOON_HEIGHT, "knot": 1.1, "bead_drop": COCOON_STALK - BEAD_OVER + 0.375, "cocoons": []}
    for name, mesh in (("net", silk), ("shell", cocoon_shell()), ("bead", drop_bead())):
        path = os.path.join(folder, f"{name}.mesh")
        middle, size, count = write_joined(path, [in_world(mesh, own)])
        spec[name] = {"mesh": path, "middle": middle, "size": size}
        print(f"  cocoon {name}: {count} triangles")
    for color, gun in COCOONS:
        local = os.path.join(folder, gun.replace("/", "_") + ".rbxm")
        subprocess.run(["lune", "run", "tools/lobby/local_model.luau", f"Assets/models/Guns/{gun}.rbxm", local,
                        os.path.join(ROOT, "Assets", "models", "Guns", "meshes")], check=True, cwd=ROOT)
        spec["cocoons"].append({"color": color, "gun": local})
    path = os.path.join(folder, "spec.json")
    json.dump(spec, open(path, "w"), indent=1)
    return path


def content():
    import glob

    found = sorted(glob.glob(os.path.expanduser("~/.var/app/org.vinegarhq.Vinegar/data/vinegar/versions/*/content")))
    return dict(os.environ, **({"ROR_ROBLOX_CONTENT": found[-1]} if found else {}))


def cocoons():
    """The cocoons in a row, from the front, from a side and close."""
    spec = cocoon_spec()
    folder = os.path.join(PREVIEW, "cocoons")
    scene = os.path.join(OUT, "cocoon", "row.rbxm")
    subprocess.run(["lune", "run", "tools/lobby/cocoon_scene.luau", spec, scene], check=True, cwd=ROOT)
    cameras = [
        {"mode": "lookAt", "eye": [0, 7.5, -27], "target": [0, 7.5, 0], "fov": 50},
        {"mode": "lookAt", "eye": [-10, 8.5, -9], "target": [-3.75, 7.0, 0], "fov": 50},
        {"mode": "lookAt", "eye": [9, 4.5, -9], "target": [3.75, 7.2, 0], "fov": 50},
        {"mode": "lookAt", "eye": [-21, 9, 9], "target": [-11.25, 7, 0], "fov": 50},
        # Its joins, close: the knot and the shoulder, the tip and the bead, a tie into its threads.
        {"mode": "lookAt", "eye": [1.2, 12.6, -6.0], "target": [3.75, 10.4, 0], "fov": 40},
        {"mode": "lookAt", "eye": [1.0, 3.2, -5.5], "target": [3.75, 3.9, 0], "fov": 40},
        {"mode": "lookAt", "eye": [8.5, 7.5, -4.5], "target": [5.6, 7.2, -0.6], "fov": 40},
    ]
    subprocess.run(["ror", "render", scene, "--out", folder, "--size", "1600x900", "--camera", json.dumps(cameras), "--background",
                    "#0c0c10", "--lighting-from", os.path.join(OUT, "lighting.rbxl"), "--disable", "Lighting.DepthOfField"],
                   check=True, cwd=ROOT, env=content(), stdout=subprocess.DEVNULL)
    print(f"-> {folder}")


def lair():
    """The cave as a player walking in sees it (lair_views.py's views): planned afresh, the Queen at her place, the
    cocoons' own models hung at theirs."""
    sys.path.insert(0, os.path.join(ROOT, LAIR_VIEWS))
    spec = cocoon_spec()
    work = os.path.join(ROOT, "research", "blackmarket", "webs")
    run = lambda *args: subprocess.run(args, check=True, cwd=ROOT, stdout=subprocess.DEVNULL)
    run("python3", "tools/lobby/black_market.py", "plan", "research/blackmarket/lobby.json", work, "lobby")
    cave, bare, place = (os.path.join(work, name) for name in ("cave.rbxl", "bare.rbxl", "lair.rbxl"))
    run("lune", "run", "tools/lobby/place.luau", os.path.join(work, "preview.json"), cave, os.path.join(ROOT, "research", "LobbyAssets"))
    run("lune", "run", f"{LAIR_VIEWS}/lair_place.luau", cave, f"{LAIR_VIEWS}/local/spider_market_local.rbxmx", bare, "bare")
    run("lune", "run", "tools/lobby/cocoon_scene.luau", spec, place, bare)
    door, way, queen = (-27.85, 1.5, -53.35), (0.7071, 0.0, -0.7071), (10.33, 1.5, -91.53)
    at = lambda depth, up, aside=0.0: [door[0] + way[0] * depth - way[2] * aside, door[1] + up, door[2] + way[2] * depth + way[0] * aside]
    head = [queen[0], queen[1] + 7.0, queen[2]]
    views = {"door": (at(-6, 5.5), head, 70), "corridor": (at(14, 5.5), head, 70), "shop": (at(30, 5.5), head, 70),
             "close": (at(40, 5.0, 4.0), head, 70), "side": (at(42, 9.0, 20.0), head, 60),
             "cocoons": (at(24, 5.5, -7.0), at(38, 8.0, -9.0), 60)}
    folder = os.path.join(PREVIEW, "lair")
    cameras = [{"mode": "lookAt", "eye": eye, "target": target, "fov": fov} for eye, target, fov in views.values()]
    subprocess.run(["ror", "render", place, "--out", folder, "--size", "1920x1080", "--camera", json.dumps(cameras)], check=True,
                   cwd=ROOT, env=content(), stdout=subprocess.DEVNULL)
    for k, view in enumerate(views):
        os.replace(os.path.join(folder, f"camera{k + 1}.png"), os.path.join(folder, f"{view}.png"))
    for path in (cave, bare, place):
        os.remove(path)
    print(f"-> {folder}")


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else "build"
    if command in ("cocoons", "lair"):
        {"cocoons": cocoons, "lair": lair}[command]()
        raise SystemExit
    if command == "build":
        for name in LOOKS:
            build_look(name)
    else:
        bench(*sys.argv[2:])
