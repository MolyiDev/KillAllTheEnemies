"""The Spider Queen's silk in her cave (Maps.md 21): solid tapered threads made as the Web of Fortune's are (tools/lobby/web_models.py), tied to the rock that is there by rays. From the repo's root:

    python3 tools/maps/webs.py <built map.rbxm> [out folder]        plan and build (default out: Assets/models/Maps/SpiderCave/webs)

Each web is made twice from the same threads (webs_mesh.py): solid, for near, and `<name>Far`, a picture on a bulged sheet, for far and for low graphics (Client/Utils/mapSilk shows one of the two); the roof's cobwebs are pictures alone.

Writes <name>.mesh / .glb a region, silk.png, web.png / webs.png / cobweb.png (the pictures), parts.json (the meshes, where each stands, what is checked) and, in the default folder, tools/maps/dress/SpiderCave.silk.json, which the cave's dress lays them from. Everything is in the map's own coordinates. Three things are hung, and why there:
    ORBS     her great web (Throne) behind the squad's landing, the one landmark and where she sits in the scenes, and three small ones between pillars
    DRAPES   ropes from pillar to pillar, over every head
    CORNERS  cobwebs in the steps of the roof
    DEN      the funnel round the mouth of her den, the shaft in the roof over her great web (tools/maps/den.luau cuts it, before this), and the ropes from it to the web
Nothing collides. What is checked (and must be 0): thread ends in the air, threads through rock or crystal, silk where a drill comes through, silk lower than HEAD over a floor."""
import hashlib
import json
import math
import os
import random
import subprocess
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "lobby"))
import web_models as W  # noqa: E402
import webs_mesh as M  # noqa: E402
from black_market_flags import write_glb  # noqa: E402

OUT = os.path.join(ROOT, "Assets", "models", "Maps", "SpiderCave", "webs")
DRESS = os.path.join(ROOT, "tools", "maps", "dress", "SpiderCave.silk.json")
MOSS = "4c8429"
# Silk hangs at least this far over what a body stands on.
HEAD = 11.0
V = lambda *p: np.array(p, float)
unit, hung = W.unit, W.hung
# These are seen from 40 studs and more: a point of a thread is left out sooner than in the lobby.
W.LEAN = 0.045


class Rock:
    """The map's boxes, asked by rays and points."""

    def __init__(self, path):
        parts = [p for p in json.load(open(path)) if p["clear"] < 1 and p["folder"] in ("Island", "Ceiling", "Crystals", "Bores")]
        self.parts = parts
        self.at = np.array([p["at"] for p in parts])
        self.turn = np.array([p["turn"] for p in parts]).reshape(-1, 3, 3)
        self.half = np.array([p["size"] for p in parts]) / 2
        thin = self.half.min(1) < 0.6
        moss = np.array([p["ink"] == MOSS for p in parts])
        crystal = np.array([p["folder"] == "Crystals" for p in parts])
        wood = np.array([p["ink"] in ("574c46", "6a5e56", "d5733d", "6c584b") for p in parts])
        self.crystal = crystal
        # What silk is tied to: rock, never moss, timber, a needle or a crystal.
        self.holds = ~(moss | crystal | wood | thin)
        reach = np.abs(self.turn) @ self.half[:, :, None]
        self.low, self.high = self.at - reach[:, :, 0], self.at + reach[:, :, 0]
        self.den = any(p["name"] == "Step" and p["folder"] == "Ceiling" for p in parts)  # den.luau has been here
        self.bores = [(p["at"][0], p["at"][2]) for p in parts if p["folder"] == "Bores"]

    def cast(self, a, way, far=200.0, only=None):
        """(how far the first rock is along `way`, its face's way out), or (None, None)."""
        only = self.holds if only is None else only
        way = unit(way)
        o = np.einsum("nji,nj->ni", self.turn, np.asarray(a, float) - self.at)
        d = np.einsum("nji,j->ni", self.turn, way)
        d = np.where(np.abs(d) < 1e-9, 1e-9, d)
        t0, t1 = (-self.half - o) / d, (self.half - o) / d
        near, last = np.minimum(t0, t1), np.maximum(t0, t1)
        enter, leave = near.max(1), last.min(1)
        hit = (enter <= leave) & (enter > 1e-4) & (enter < far) & only
        if not hit.any():
            return None, None
        k = int(np.argmin(np.where(hit, enter, 1e9)))
        axis = int(np.argmax(near[k]))
        return float(enter[k]), self.turn[k][:, axis] * -np.sign(d[k][axis])

    def inside(self, points, margin=0.0, only=None):
        """For each point: how deep it is in any box (0: in none)."""
        points = np.atleast_2d(points)
        deep = np.zeros(len(points))
        for first in range(0, len(points), 400):
            some = points[first:first + 400]
            local = np.einsum("nji,mnj->mni", self.turn, some[:, None] - self.at)
            room = (self.half + margin - np.abs(local)).min(2)
            if only is not None:
                room = np.where(only, room, -1)
            deep[first:first + 400] = np.maximum(room.max(1), 0)
        return deep

    def floor(self, x, z, under):
        far, _ = self.cast((x, under, z), (0, -1, 0), only=np.ones(len(self.at), bool) & ~self.crystal)
        return None if far is None else under - far


# Threads off a sheet are placed in the world, so a web here is built about the world itself: this is its frame.
WORLD = (np.zeros(3), V(1, 0, 0), V(0, 1, 0), V(0, 0, 1))


class Silk:
    """One region's threads: webs on sheets (web_models' own) and threads tied from place to place."""

    def __init__(self, name, seed):
        self.name, self.rng, self.webs, self.ends, self.lines = name, random.Random(seed), [], [], []
        self.loose = W.Web(lambda x, y: 0.0)

    def sheet(self, web, frame):
        self.webs.append((web, frame))
        origin, x, y, z = frame
        for points, _, _ in web.threads:
            self.lines.append(np.array([origin + x * p[0] + y * p[1] + z * web.bulge(p[0], p[1]) for p in points]))

    def line(self, points, widths, facing):
        self.loose.free.append((np.array(points, float), np.array(widths, float), unit(facing)))
        self.lines.append(np.array(points, float))

    def tie(self, rock, a, pin, out, root, facing, thick, hairs=True, sag=0.03):
        """A guy line from `a` to `pin` on the rock (`out`: that face's way out), parting in three before it, each strand tied by a ray."""
        a, pin = np.array(a, float), np.array(pin, float)
        far = np.linalg.norm(pin - a)
        end = pin - out * 0.25
        points = np.array([a + (end - a) * t - V(0, 1, 0) * sag * far * 4 * t * (1 - t) for t in np.linspace(0, 1, 9)])
        self.line(points, W.tapered(9, root * thick, root * 0.6 * thick, foot=root * 0.8 * thick), facing)
        self.ends.append(end)
        if not hairs:
            return
        along = unit(points[-1] - points[-2])
        side = unit(np.cross(along, facing))
        part = W.at_share(points, max(0.45, 1 - 9 * thick / max(far, 1)))
        for sign in (1, -1):
            way = unit((pin + side * sign * far * 0.10 * min(1, 26 / far) * 2.2) - part)
            reach, face = rock.cast(part, way, far)
            if reach is None or reach > np.linalg.norm(pin - part) * 1.5:
                continue
            foot = part + way * (reach + 0.25)
            strand = np.array([part + (foot - part) * t - V(0, 1, 0) * 0.05 * reach * 4 * t * (1 - t) for t in np.linspace(0, 1, 6)])
            self.line(strand, W.tapered(6, root * 0.5 * thick, root * 0.28 * thick, foot=root * 0.5 * thick), facing)
            self.ends.append(foot)


def orb(rock, name, hub, facing, radius, thick, pins, seed=11, spokes=17):
    """A web in the open: a hub, spokes to a frame hung between corners, rings bowed to the hub; every corner tied to the rock by a line of its own, wherever the rock is (`pins`: angles, degrees, 0 to the right as one looks at it, 90 up)."""
    made = Silk(name, seed)
    rng = made.rng
    facing = unit(facing)
    right = unit(np.cross(V(0, 1, 0), facing))
    up = np.cross(facing, right)
    frame = (V(*hub), right, -up, facing)  # the sheet's y goes down
    web = W.Web(lambda x, y: radius * 0.10 * -max(0.0, 1 - (math.hypot(x, y) / radius) ** 2))
    web.ridge = 1
    place = lambda p: frame[0] + right * p[0] - up * p[1] + facing * web.bulge(p[0], p[1])
    corners = []
    for angle, lean in pins:
        a = math.radians(angle)
        way = right * math.cos(a) + up * math.sin(a)
        # The line may lean off the web's plane to where the rock is.
        reach, out = rock.cast(frame[0] + way * radius, unit(way + facing * lean), 90)
        assert reach is not None, f"no rock for the pin at {angle}"
        pin = frame[0] + way * radius + unit(way + facing * lean) * reach
        corners.append((V(math.cos(a), -math.sin(a)) * radius * rng.uniform(0.98, 1.1), pin, out))
    outline = []
    count = len(corners)
    for k in range(count):
        a, b = corners[k][0], corners[(k + 1) % count][0]
        side = hung(a, b, 0.13, unit(-(a + b) / 2), 17)
        web.thread(side, W.joined(17, 0.2 * thick, 0.36 * thick), (True, True))
        outline.append(side)
        made.tie(rock, place(a), corners[k][1], corners[k][2], 0.36, facing, thick)
    outline = np.concatenate(outline)
    # The hub is the middle of what it hangs in: a web with no tie on one side is a smaller one.
    middle = outline.mean(0) * 0.9 + V(rng.uniform(-0.5, 0.5), 0.0)
    lines, reaches = [], []
    for k in range(spokes):
        angle = math.radians((k + rng.uniform(-0.2, 0.2)) * 360 / spokes + 5)
        way = V(math.cos(angle), math.sin(angle))
        best = None
        for p, q in zip(outline, np.roll(outline, -1, axis=0)):
            edge, rel = q - p, p - middle
            det = way[0] * -edge[1] + way[1] * edge[0]
            if abs(det) < 1e-9:
                continue
            t, s = (rel[0] * -edge[1] + rel[1] * edge[0]) / det, (way[0] * rel[1] - way[1] * rel[0]) / det
            if t > 0 and -1e-6 <= s <= 1 + 1e-6 and (best is None or t < best):
                best = t
        tip = middle + way * best
        points = W.bezier(middle, (middle + tip) / 2 + V(-way[1], way[0]) * rng.uniform(-0.015, 0.015) * best, tip, 12)
        web.thread(points, W.joined(12, 0.13 * thick, 0.22 * thick), (True, True))
        lines.append(points)
        reaches.append(best)
    for i in range(spokes):
        j = (i + 1) % spokes
        for near in (0.05 * radius, 0.09 * radius):
            W.cross(web, lines[i], lines[j], near / reaches[i], near / reaches[j], middle, 0.1, 0.09 * thick, rng)
        r = radius * (0.19 + rng.uniform(0, 0.02))
        while True:
            a, b = r * (1 + rng.uniform(-0.025, 0.025)), r * (1 + rng.uniform(-0.025, 0.025))
            if max(a / reaches[i], b / reaches[j]) > 0.93:
                break
            drip = rng.uniform(1.6, 4.0) if rng.random() < 0.05 and r > 0.4 * radius and math.sin((i + 0.5) / spokes * 2 * math.pi) > 0 else None
            W.cross(web, lines[i], lines[j], a / reaches[i], b / reaches[j], middle, 0.14 + rng.uniform(-0.02, 0.04), (0.085 + 0.03 * r / radius) * thick, rng, drip=drip)
            r += radius * 0.062 + r * 0.062
    web.beads.append((middle, 0.42 * thick))
    for i in rng.sample(range(spokes), 7):
        web.beads.append((W.at_share(lines[i], rng.uniform(0.35, 0.9)), 0.24 * thick))
    made.sheet(web, frame)
    made.hub, made.facing, made.right, made.up, made.radius = frame[0], facing, right, up, radius
    made.sides = count  # its first threads are its frame
    return made


def drape(rock, made, a, b, high, sag, thick, seed):
    """A rope hung between two pillars, tied on their faces, from middle to middle (x, z), `high` up at each: it hangs `sag` studs at its middle, and a few swags hang under it, no two as wide or as deep, each held up by a tie or two."""
    rng = random.Random(seed)
    a, b = V(a[0], high[0], a[1]), V(b[0], high[1], b[1])
    middle = (a + b) / 2
    ends = []
    for goal in (a, b):
        start = V(middle[0], goal[1], middle[2])
        far, out = rock.cast(start, goal - start, 200)
        assert far is not None, f"nothing holds a drape at {goal}"
        ends.append((start + unit(goal - start) * (far + 0.3), out))
    a, b = ends[0][0], ends[1][0]
    side = unit(np.cross(b - a, V(0, 1, 0)))
    down = V(0, -1, 0)
    rope = np.array([a + (b - a) * t + down * sag * 4 * t * (1 - t) for t in np.linspace(0, 1, 21)])
    wide = W.joined(21, 0.2 * thick, 0.42 * thick)
    made.line(rope, wide, side)
    made.ends += [a, b]
    # Its ends part in three on the rock.
    for (end, out), near in zip(ends, (0.09, 0.91)):
        part = W.at_share(rope, near)
        for sign in (1, -1):
            way = unit(end + V(0, 1, 0) * sign * 2.6 + np.cross(out, V(0, 1, 0)) * sign * 1.0 - part)
            far, _ = rock.cast(part, way, 14)
            if far is None:
                continue
            foot = part + way * (far + 0.25)
            strand = np.array([part + (foot - part) * t + down * 0.05 * far * 4 * t * (1 - t) for t in np.linspace(0, 1, 6)])
            made.line(strand, W.tapered(6, 0.2 * thick, 0.11 * thick, foot=0.2 * thick), side)
            made.ends.append(foot)
    share = rng.uniform(0.10, 0.16)
    while share < 0.80:
        width = rng.uniform(0.13, 0.27)
        if share + width > 0.92:
            break
        p, q = W.at_share(rope, share), W.at_share(rope, share + width)
        chord = np.linalg.norm(q - p)
        deep = chord * rng.uniform(0.2, 0.34)
        swag = np.array([p + (q - p) * t + down * (deep + sag * width * 0.3) * 4 * t * (1 - t) for t in np.linspace(0, 1, 13)])
        made.line(swag, W.joined(13, 0.1 * thick, 0.24 * thick), side)
        for k in range(2 if chord > 11 else 1):
            at = (k + 1) / (3 if chord > 11 else 2) + rng.uniform(-0.09, 0.09)
            top, foot = W.at_share(rope, share + width * at), W.at_share(swag, at + rng.uniform(-0.05, 0.05))
            tie = np.array([top + (foot - top) * t for t in np.linspace(0, 1, 3)])
            made.line(tie, np.array([0.13, 0.08, 0.13]) * thick, side)
        if rng.random() < 0.6:
            made.loose.free.append((np.array([W.at_share(swag, 0.5) + down * d for d in (0, 1.2, rng.uniform(2.2, 3.4))]), np.array([0.12, 0.08, 0.05]) * thick, side))
            last = made.loose.free[-1][0][-1]
            made.loose.knots.append((last + down * 0.2, 0.22 * thick, 1.7))
        share += width + rng.uniform(0.02, 0.2)


def corners(rock, middle, wanted, apart, sizes, taken, seed):
    """Where the roof steps: every place a side of rock meets the rock over it with room for a cobweb, the biggest first, none near another or in `taken` ((x, z, reach)). -> (corner, side's way out, how big)."""
    found = []
    ways = [V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1)]
    for x in range(-140, 150, 7):
        for z in range(-160, 115, 7):
            low = rock.floor(x + 0.37, z + 0.41, 30.0)
            up, face = rock.cast((x + 0.37, 24.0, z + 0.41), (0, 1, 0), 80)
            if up is None or face[1] > -0.99:
                continue
            top = 24.0 + up
            for way in ways:
                side, out = rock.cast((x + 0.37, top - 1.0, z + 0.41), way, 5.0)
                if side is None or np.dot(out, way) > -0.99:
                    continue
                corner = V(x + 0.37, top, z + 0.41) + way * side
                for size in sizes:
                    held = True
                    for far in (0.35, 0.7, 1.0, 1.22):
                        for off in (-0.3, 0.0, 0.3):
                            across = np.cross(way, V(0, 1, 0)) * off * size * 0.4
                            d, o = rock.cast(corner - way * size * far - V(0, 0.8, 0) + across, (0, 1, 0), 3)
                            e, p = rock.cast(corner - V(0, size * far, 0) - way * 0.8 + across, way, 3)
                            held = held and d is not None and abs(d - 0.8) < 0.05 and e is not None and abs(e - 0.8) < 0.05
                    if held:
                        fan = [corner - way * size * r * math.cos(a) - V(0, size * r * math.sin(a), 0) - np.cross(way, V(0, 1, 0)) * size * 0.13 * r * k for r in (0.3, 0.6, 0.9, 1.05) for a in (0.15, 0.5, 0.8, 1.1, 1.4) for k in (0, 1, -1)]
                        ground = rock.floor(corner[0] - way[0] * size, corner[2] - way[2] * size, top - 1)
                        held = rock.inside(fan, 0.3).max() < 0.05 and ground is not None and ground < 25 and top - size * 1.2 - ground > HEAD + 3
                    if held:
                        found.append((size, corner, -way))
                        break
    rng = random.Random(seed)
    rng.shuffle(found)
    found.sort(key=lambda f: -f[0] + 0.09 * np.linalg.norm((f[1] - middle) * V(1, 0, 1)) + (8 if np.dot(f[2], unit((middle - f[1]) * V(1, 0, 1))) < 0.2 else 0))
    picked = []
    for size, corner, out in found:
        if len(picked) >= wanted:
            break
        if any(np.linalg.norm(corner - c) < apart for _, c, _ in picked) or any(math.hypot(corner[0] - t[0], corner[2] - t[1]) < t[2] for t in taken):
            continue
        picked.append((size, corner, out))
    return picked


DEN = V(-28, 65.3, -32)  # the middle of the den's mouth, on the rock's face (den.luau's square)


def den(rock, throne, thick=2.0, seed=23, count=15):
    """The silk of her den: lines from the roof all round it, over the lip and up its walls to the dark, ringed as a funnel is, and ropes from the lip to the top of her great web."""
    made = Silk("Den", seed)
    rng = made.rng
    lines, funnel, rings = [], [], []
    made.funnel, made.outside, made.period = (funnel, rings, DEN), [], 5  # for its picture
    for k in range(count):
        a = 2 * math.pi * (k + rng.uniform(-0.2, 0.2)) / count
        way = V(math.cos(a), 0, math.sin(a))
        lip, foot = 9.0 + rng.uniform(-0.3, 0.3), None
        for r in np.arange(rng.uniform(13.5, 18.0), 10.5, -0.5):  # tied where the roof is still at the mouth's height
            far, out = rock.cast(DEN + way * r - V(0, 2.5, 0), V(0, 1, 0), 4)
            near, _ = rock.cast(DEN + way * lip - V(0, 1.6, 0), way, r - lip)
            if far is not None and abs(far - 2.5) < 0.4 and near is None:
                foot = DEN + way * r + V(0, far - 2.5 + 0.25, 0)
                break
        up = lambda r, y: DEN + way * r + V(0, y, 0)
        inner = [up(lip, -1.2), up(8.9, 0.6), up(8.8, 3.0), up(8.7, 6.0), up(8.4, 9.5), up(8.0, 13.5), up(7.5, 19.9)]
        if foot is not None:
            r = np.linalg.norm((foot - DEN) * V(1, 0, 1))
            tied = True
            points = np.array([foot, up(lip + (r - lip) * 0.6, -0.75), up(lip + (r - lip) * 0.25, -1.25), *inner])
            made.ends.append(foot)
        else:
            tied = False
            points = np.array([up(lip - 0.1, -1.9), *inner])
        # Thickest where it is stuck to the roof and over the lip, thinning to a hair in the dark: no end of it is seen.
        made.line(points, np.interp(points[:, 1] - DEN[1], (-1.3, 3.0, 9.5, 13.5, 19.9), (0.21, 0.16, 0.12, 0.08, 0.015)) * thick + (np.arange(len(points)) == 0) * 0.14 * thick * tied, -way)
        lines.append((points, foot is not None))
        funnel.append((made.loose.free[-1][0][-7:], made.loose.free[-1][1][-7:]))
        if tied:
            made.outside.append((made.loose.free[-1][0][:4], made.loose.free[-1][1][:4], -way))
    def ring(height, wide, bow):
        """Round the funnel at a height over the rock's face, sagging in between line and line."""
        at = []
        for points, _ in lines:
            some = points[-7:]
            j = max(1, min(len(some) - 1, int(np.searchsorted(some[:, 1] - DEN[1], height))))
            u = (height - (some[j - 1][1] - DEN[1])) / (some[j][1] - some[j - 1][1])
            at.append(some[j - 1] + (some[j] - some[j - 1]) * u)
        rings.append([])
        for p, q in zip(at, at[1:] + at[:1]):
            inn = unit((DEN - (p + q) / 2) * V(1, 0, 1))
            far = np.linalg.norm(q - p)
            arc = np.array([p + (q - p) * t + (inn * bow * far * 0.6 - V(0, bow * far, 0)) * 4 * t * (1 - t) for t in np.linspace(0, 1, 7)])
            made.line(arc, W.joined(7, wide * 0.7 * thick, wide * thick), inn)
            rings[-1].append(made.loose.free[-1][:2])
        return at
    lip = ring(-1.2, 0.26, 0.10)
    for height, wide in ((1.2, 0.15), (3.8, 0.13), (6.8, 0.11), (10.4, 0.08), (14.5, 0.04)):
        ring(height + rng.uniform(-0.3, 0.3), wide, 0.13)
    for (a, tied), (b, too) in zip(lines, lines[1:] + lines[:1]):  # and outside it, under the roof, where two lines are tied side by side
        if tied and too:
            p, q = a[1] + (a[2] - a[1]) * 0.3, b[1] + (b[2] - b[1]) * 0.3
            mid = unit((DEN - (p + q) / 2) * V(1, 0, 1))
            far = np.linalg.norm(q - p)
            made.line(np.array([p + (q - p) * t + (mid * 0.10 * far - V(0, 0.05 * far, 0)) * 4 * t * (1 - t) for t in np.linspace(0, 1, 7)]), W.joined(7, 0.10 * thick, 0.16 * thick), V(0, -1, 0))
            made.outside.append(made.loose.free[-1])
    # Up to it from the great web: ropes off the top of its frame, spread, the way she takes.
    ropes = Silk("DenRopes", seed)  # on their own: a scene that tears the great web down takes them off
    all_ = np.concatenate(throne.lines[:len(throne.webs[0][0].threads)])
    us, vs = (all_ - throne.hub) @ throne.right, (all_ - throne.hub) @ throne.up
    for u, angle in ((-14.0, 200), (-8.0, 235), (-2.5, 268), (3.0, 292), (9.5, 325)):
        near = np.nonzero((abs(us - u) < 0.9) & (np.hypot(us, vs) < throne.radius))[0]
        end = all_[near[int(np.argmax(vs[near]))]]
        goal = DEN + 9 * V(math.cos(math.radians(angle)), 0, math.sin(math.radians(angle)))
        start = lip[int(np.argmin([np.linalg.norm(p - goal) for p in lip]))]
        far = np.linalg.norm(end - start)
        rope = np.array([start + (end - start) * t - V(0, 0.05 * far, 0) * 4 * t * (1 - t) for t in np.linspace(0, 1, 9)])
        ropes.line(rope, W.joined(9, 0.19 * thick, 0.30 * thick), throne.facing)
    return made, ropes


def in_file(path, stood):
    """A mesh file of webs_mesh's arrays. -> its part's place, size and triangles."""
    P, N, T, F = stood
    middle, size, count = W.write_joined(path, [(P, N, T * (1, -1) + (0, 1), F)])
    # A picture's places run down it: as they are in the file that is sent, and write_joined turns them over in the one ror reads.
    write_glb(os.path.splitext(path)[0] + ".glb", dict(positions=(P - middle).astype(np.float32), normals=N.astype(np.float32), uvs=T.astype(np.float32), colors=np.full((len(P), 4), 255, np.uint8), faces=F), os.path.splitext(os.path.basename(path))[0], True)
    return dict(mesh=path, at=middle, size=size, triangles=count)


def pictures(regions, out):
    """The far looks: the pictures, and a part for each mesh laid with them."""
    web, webs, cobweb = M.Picture(1024, 1024), M.Picture(1024, 1024), M.Picture(1024, 512)
    named = {made.name: made for made in regions}
    file = lambda name: os.path.join(out, f"{name}.mesh")
    parts = []
    for name, picture, sheet, box in (("Throne", web, "web", (0, 0, 1024)), ("North", webs, "webs", (0, 0, 508)), ("South", webs, "webs", (516, 0, 508)), ("East", webs, "webs", (0, 516, 508))):
        stood, lost = M.orb_far(named[name], picture, box)
        print(f"  {name}Far: {100 * lost:.2f}% of its picture is off its sheet")
        parts.append(dict(name=name + "Far", picture=sheet, **in_file(file(name + "Far"), stood)))
    if "Den" in named:
        parts.append(dict(name="DenFar", picture="webs", **in_file(file("DenFar"), M.den_far(named["Den"], webs, (516, 516, 508, 508)))))
    looks = []
    for k, seed in enumerate((30, 31)):
        one = W.cobweb(seed=seed, radius=M.COBWEB, thick=M.COBWEB / 5.0, radials=6, rings=5, juice=0.5)
        looks.append(in_file(file(f"Cobweb{k + 1}"), M.cobweb_far(one, cobweb, (512 * k, 0, 508))))
    for k, (size, corner, out_) in enumerate(named["Corners"].hung):
        look, down = looks[k % 2], V(0, -1, 0)
        turn = np.stack([out_, down, np.cross(out_, down)], 1)
        share = size / M.COBWEB
        # Its name says Corners: what falls through the roof does not go round these (roofSites).
        parts.append(dict(name=f"Corners{k + 1}", picture="cobweb", mesh=look["mesh"], triangles=look["triangles"], at=(corner + turn @ np.array(look["at"]) * share).tolist(), size=(np.array(look["size"]) * share).tolist(), whole=look["size"], turn=turn.reshape(-1).tolist()))
    for name, picture in (("web", web), ("webs", webs), ("cobweb", cobweb)):
        picture.save(os.path.join(out, f"{name}.png"))
    for part in parts:
        print(f"  {part['name']}: {part['triangles']} triangles")
    return parts


def built(made):
    """A region's silk and beads, each in the world."""
    silk, beads = [], []
    for web, frame in [*made.webs, (made.loose, WORLD)]:
        both = W.build(web, "cut", frame)
        for kind, mesh in zip((silk, beads), both):
            if mesh.count():
                kind.append(W.in_world(mesh, frame))
    return silk, beads


def check(rock, regions):
    """The faults, printed; -> how many."""
    faults = 0
    for made in regions:
        for end in made.ends:
            if rock.inside(end, 0.12, rock.holds)[0] <= 0:
                faults += 1
                print("  LOOSE", made.name, np.round(end, 1))
        through = low = drilled = 0
        for line in made.lines:
            share = np.linspace(0, 1, max(8, int(W.lengths(line)[-1] / 0.8)))
            run = W.lengths(line)
            points = np.stack([np.interp(share * run[-1], run, line[:, k]) for k in range(3)], 1)
            deep = rock.inside(points)
            bad = (deep > 0.35) & (share * run[-1] > 1.6) & ((1 - share) * run[-1] > 1.6)
            if bad.any():
                through += 1
                if through < 4:
                    print("  THROUGH", made.name, np.round(points[np.argmax(deep * bad)], 1), "deep", round(float(deep[bad].max()), 2))
            for x, z in rock.bores:
                if (np.hypot(points[:, 0] - x, points[:, 2] - z) < 8.5).any():
                    drilled += 1
                    print("  DRILLED", made.name, round(x), round(z))
                    break
            if True:
                p = points[np.argmin(points[:, 1])]
                ground = rock.floor(p[0], p[2], p[1] - 0.3)
                if ground is not None and p[1] - ground < HEAD and min(np.linalg.norm(p - line[0]), np.linalg.norm(p - line[-1])) > 6:
                    low += 1
                    if low < 4:
                        print("  LOW", made.name, np.round(p, 1), round(p[1] - ground, 1))
        faults += through + low + drilled
        print(f"{made.name}: {len(made.lines)} threads, {len(made.ends)} ends on rock, through {through}, low {low}, where a drill comes {drilled}")
    return faults


def pins_for(rock, hub, facing, radius, count, lowest, turn=88):
    """Where a great web is tied: round it, one a sector, a line from its frame to the rock that is near, runs through nothing, does not land on a floor and is tied over `lowest`. -> [(angle, lean)]."""
    facing = unit(facing)
    right = unit(np.cross(V(0, 1, 0), facing))
    up = np.cross(facing, right)
    found = []
    for k in range(count):
        best = None
        for off in range(-18, 19, 3):
            angle = turn - k * 360 / count + off
            a = math.radians(angle)
            way = right * math.cos(a) + up * math.sin(a)
            start = V(*hub) + way * radius
            if rock.inside(start, 1.0)[0] > 0:
                continue
            for lean in (0, 0.2, -0.2, 0.4, -0.4, 0.7, -0.7):
                line = unit(way + facing * lean)
                far, out = rock.cast(start, line, 75)
                if far is None or far < 5 or out[1] > 0.7 or (start + line * far)[1] < lowest:
                    continue
                path = start + line * np.linspace(0, far - 0.6, 24)[:, None]
                if rock.inside(path, 0.6)[:-1].max() > 0.3 or min(math.hypot(q[0] - x, q[2] - z) for q in path for x, z in rock.bores) < 9.5:
                    continue
                score = abs(far - 16) + abs(off) * 0.5 + abs(lean) * 12 + (0 if abs(np.dot(out, line)) > 0.35 else 12)
                if best is None or score < best[0]:
                    best = (score, angle, lean, far)
        if best:
            found.append((best[1], best[2]))
        print(f"  pin {k}: {best and tuple(round(float(v), 1) for v in best)}")
    return found


# Webs in the open: name, hub, facing, radius, thickness, how many corners, spokes.
ORBS = [
    ("Throne", (-25, 42, -44), (0.0, -0.14, 1), 24, 2.5, 7, 17),
    ("North", (49, 33, -64), (-0.3, -0.1, 1), 12, 1.9, 6, 13),
    ("South", (56, 34, 78), (0.2, -0.1, -1), 12, 1.9, 6, 13),
    ("East", (114, 33, 7), (-1, -0.1, 0), 12, 1.9, 6, 13),
]
# Where the great web is tied, as pins_for found it before the den was cut over it: her scenes stand her blades on these threads.
THRONE_PINS = [(39.57142857142857, 0), (-29.85714285714286, -0.2), (-51.28571428571428, -0.2), (-114.71428571428572, 0), (-157.14285714285717, 0), (-217.57142857142856, 0)]
# Between two pillars: (x, z) and (x, z), how high at each, how deep it hangs, its thickness.
DRAPES = [
    ((3, 66), (38, 74), (28, 28), 6.0, 1.7),
]


def plan(rock):
    made = []
    for k, (name, hub, facing, radius, thick, count, spokes) in enumerate(ORBS):
        pins = THRONE_PINS if name == "Throne" else pins_for(rock, hub, V(*facing), radius * 1.02, count, 13)
        made.append(orb(rock, name, hub, V(*facing), radius, thick, pins, seed=11 + k, spokes=spokes))
    if rock.den:
        made += den(rock, made[0])
    drapes = Silk("Drapes", 3)
    for k, (a, b, high, sag, thick) in enumerate(DRAPES):
        drape(rock, drapes, a, b, high, sag, thick, 7 + k * 6)
    made.append(drapes)
    roof = Silk("Corners", 5)
    roof.hung = []  # drawn as pictures: its threads are here to be checked
    where = corners(rock, V(-10, 60, -10), 10, 40, (13, 10, 7.5), [(-25, -44, 30), *((x, z, 16) for x, z in rock.bores)], 6)
    for k, (size, corner, out) in enumerate(where):
        web = W.cobweb(seed=30 + k, radius=size, thick=size / 5.0, radials=6, rings=5, juice=0.5)
        frame = W.stood(corner, corner - V(0, 5, 0), corner + out * 5, corner + out * 5 + np.cross(out, V(0, 1, 0)) * 3 - V(0, 5, 0))
        roof.sheet(web, frame)
        roof.hung.append((size, corner, out))
        roof.ends.append(corner + V(0, 0.1, 0))
        print("  corner", np.round(corner), size)
    made.append(roof)
    return made


PICTURES = ("silk", "light", "web", "webs", "cobweb")


def mark(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()[:16]


def write_dress(parts, out):
    """What the cave's dress lays its `Silk` folder from: where each mesh stands and its upload. An upload is kept while its mesh is the one that was uploaded (`made`: the file's own mark); a new one waits for its id (`mesh` empty: the dress leaves it out and says so)."""
    before = json.load(open(DRESS)) if os.path.exists(DRESS) else {}
    # By the mesh's own mark: the roof's cobwebs are two meshes, hung ten times.
    known = {p["made"]: p["mesh"] for p in before.get("parts", []) if p["mesh"]}
    rows = []
    for part in parts:
        made = mark(part["mesh"])
        row = dict(name=part["name"], at=[round(float(v), 4) for v in part["at"]], size=[round(float(v), 4) for v in part["size"]], triangles=part["triangles"], made=made, file=os.path.splitext(os.path.basename(part["mesh"]))[0], mesh=known.get(made, ""))
        rows.append(row | {key: part[key] if key == "picture" else [round(float(v), 4) for v in part[key]] for key in ("picture", "turn", "whole") if key in part})
    about = "The Spider Queen's silk in her cave (Maps.md 21), written by tools/maps/webs.py: each mesh, its middle in the map, its size, and its upload (`mesh`: rbxassetid://...; Assets/models/Maps/SpiderCave/webs/<file>.glb, sent by tools/maps/webs_upload.py). `picture`: a far look, and which of `pictures` it wears; `turn`, `whole`: how it is turned, its mesh's own size. `pictures`: the .png files there (`marks`: of the ones that were sent); `packs`: the texture pack of each picture with its light (tools/models/make_packs.py)."
    marks, was, ids = {name: mark(os.path.join(out, f"{name}.png")) for name in PICTURES}, before.get("marks", {}), before.get("pictures", {})
    images = {name: ids.get(name, "") if was.get(name) == marks[name] else "" for name in PICTURES}
    json.dump(dict(about=about, pictures=images, marks=marks, packs=before.get("packs", {}), parts=rows), open(DRESS, "w"), indent=1)


def main(path, out):
    os.makedirs(out, exist_ok=True)
    rocks = os.path.join(out, "rock.json")
    if not os.path.exists(rocks) or os.path.getmtime(rocks) < os.path.getmtime(path):
        subprocess.run(["lune", "run", "tools/maps/webs_rock.luau", path, rocks], check=True, cwd=ROOT)
    rock = Rock(rocks)
    regions = plan(rock)
    faults = check(rock, regions)
    W.tile(os.path.join(out, "silk.png"), W.SILK)
    from PIL import Image

    Image.new("RGB", (64, 64), (255, 255, 255)).save(os.path.join(out, "light.png"))
    parts = []
    for made in regions:
        if made.name == "Corners":
            continue
        closed, beads = built(made) if made.webs else ([], [])
        for kind, stood in (("", [M.solid(made)]), ("Beads", beads)):
            if not stood:
                continue
            file = os.path.join(out, f"{made.name}{kind}.mesh")
            middle, size, count = W.write_joined(file, stood)
            parts.append(dict(name=made.name + kind, mesh=file, at=middle, size=size, triangles=count))
            print(f"  {made.name}{kind}: {count} triangles")
            if made.name == "Throne":
                # Her great web as numbers, for the films, where it moves (Assets/cinematics/queen_story/webrig.py): its threads closed.
                stood = stood if kind else closed
                P, N, T, F = (np.concatenate(v) for v in ([m[0] for m in stood], [m[1] for m in stood], [m[2] for m in stood], [m[3] + b for m, b in zip(stood, np.cumsum([0] + [len(m[0]) for m in stood]))]))
                np.savez_compressed(os.path.join(out, f"Throne{kind}.npz"), P=P[F], N=N[F][:, 0], UV=T[F])
                if not kind:
                    np.savez_compressed(os.path.join(out, "ThroneLines.npz"), hub=made.hub, right=made.right, up=made.up, facing=made.facing, radius=made.radius, long=[len(v) for v in made.lines], lines=np.concatenate(made.lines))
        if made.name == "Den":
            np.savez_compressed(os.path.join(out, "DenLines.npz"), hub=DEN, long=[len(v) for v in made.lines], lines=np.concatenate(made.lines))
        elif made.name == "DenRopes":
            np.savez_compressed(os.path.join(out, "DenRopes.npz"), lines=np.array(made.lines))
    far = pictures(regions, out)
    parts += far
    json.dump(parts, open(os.path.join(out, "parts.json"), "w"), indent=1)
    if os.path.abspath(out) == OUT:
        write_dress(parts, out)
    solid = sum(p["triangles"] for p in parts if not p["name"].endswith("Far"))
    print(f"{len(parts)} pieces, {solid} triangles with every web solid, FAULTS {faults}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else OUT)
