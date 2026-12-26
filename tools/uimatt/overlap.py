#!/usr/bin/env python3
"""Lists every word drawn over another word, or under a plate, in the UI stories: each story's every Moment is rendered
in rur and the drawn lines' boxes compared.

    python3 tools/uimatt/overlap.py [name ...]           (from the repo root; names filter stories, e.g. Hud Index)
    python3 tools/uimatt/overlap.py --phone [name ...]   (the user's phone: 2400 x 1080 at 0.566)
    python3 tools/uimatt/overlap.py --at 1.2,3 --set Goober=true --set FirstPerson=true Hud   (times; other controls)

A pair is counted once both ways by more than SLACK px; copies of one text (a lettered word's block and face) are one
word. A story draws what its Moment sets, so what stands together only in a match (a line said over a toast) is asked for
with --set. What grows is over its neighbour only at the top of its pop: check a counter or a punch at several --at times.
A story that does not swap the baked pages for their files (BakedPage) is drawn without its plates, so a card over
words looks like a fault: those are starred. Words in the world (a BillboardGui) are Client/Utils/clearWords' to keep
apart, not this check's.
"""
import argparse
import collections
import concurrent.futures
import json
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compare  # noqa: E402
import sweep  # noqa: E402

SLACK = 3
# A line's box holds air over and under its letters: their share of it.
LETTERS = 0.62
# Seen by less than this, neither a word nor a plate counts.
FAINT = 0.35


def seen(node, nodes):
    while node:
        if node.get("visible") is False:
            return False
        node = nodes.get(node.get("parent"))
    return True


def chain(node, nodes):
    found = []
    while node:
        found.append(node["id"])
        node = nodes.get(node.get("parent"))
    return found


def clipped(box, node):
    clip = node.get("clip")
    if not clip or None in clip:
        return box
    x, y, w, h = clip
    return max(box[0], x), max(box[1], y), min(box[2], x + w), min(box[3], y + h)


def words(scene):
    nodes = {node["id"]: node for node in scene["nodes"]}
    found, plates = [], []
    # A line is told in the screen's px, a frame in the story's.
    scale = scene["viewport"]["scale"]
    for node in scene["nodes"]:
        # A frame nothing has laid out yet has no size.
        if not seen(node, nodes) or None in node["rect"]:
            continue
        x, y, w, h = node["rect"]
        background = node.get("bg") or {}
        # A scroll's veils and a reel's shades fade what goes under them on purpose.
        isFade = any(word in node["name"] for word in ("Veil", "Shade", "Flash", "Sheen"))
        isSolid = background.get("transparency", 1) < 0.15 and abs(node.get("rotation") or 0) < 1
        if isSolid and not isFade and w > 40 and h > 20:
            plates.append((clipped((x, y, x + w, y + h), node), node))
        text = node.get("text")
        content = (node.get("props") or {}).get("text", "").strip()
        if not text or not content or text.get("transparency", 0) > 1 - FAINT:
            continue
        for line in text["lines"]:
            if line["width"] < 2:
                continue
            air = line["height"] * (1 - LETTERS) / 2
            box = (line["x"], line["top"] + air, line["x"] + line["width"], line["top"] + line["height"] - air)
            box = tuple(value / scale for value in box)
            box = clipped(box, node)
            if box[2] - box[0] > 2 and box[3] - box[1] > 2:
                found.append((box, content, node))
    return found, plates, nodes


def over(a, b):
    return min(a[2], b[2]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[1], b[1])


def faults(scene):
    found, plates, nodes = words(scene)
    listed = set()
    for index, (box, text, node) in enumerate(found):
        for other, said, twin in found[index + 1:]:
            if said == text or twin["id"] == node["id"]:
                continue
            x, y = over(box, other)
            # Letters drawn one by one stand side by side, their boxes a little in each other.
            if x > SLACK and y > SLACK and not (min(len(text), len(said)) == 1 and node["parent"] == twin["parent"]):
                listed.add(("over", *sorted((text[:40], said[:40]))))
        mine = set(chain(node, nodes))
        for plate, cover in plates:
            if cover["order"] <= node["order"] or cover["id"] in mine or node["id"] in chain(cover, nodes):
                continue
            x, y = over(box, plate)
            if x > SLACK and y > SLACK:
                # The plate, not each layer of it.
                listed.add(("under", text[:40], cover["path"].split("Root.")[-1][-70:]))
                break
    return listed


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--phone", action="store_true")
    parser.add_argument("--at", default="1.5,3.2")
    parser.add_argument("--set", action="append", default=[])
    parser.add_argument("names", nargs="*")
    asked = parser.parse_args()
    compare.content()
    viewport, scale = ("2400x1080", "0.566") if asked.phone else ("1920x1080", "1")
    extra = {key: json.loads(value) for key, value in (pair.split("=", 1) for pair in asked.set)}
    projects = {name: sweep.plain_project(name) for name in ("lobby", "game")}
    listed, failed = collections.defaultdict(set), []

    def one(job):
        (path, name, moment, place), at = job
        with tempfile.TemporaryDirectory(prefix="uioverlap-") as out:
            controls = {**({"Moment": moment} if moment else {}), **extra}
            mount = ["--mount", "ReplicatedStorage/UiStories=tools/uimatt"] if "UiStories" in open(path).read() else []
            # Each place twice: rur can crash with many at once.
            for tried in (place, place, "game" if place == "lobby" else "lobby"):
                subprocess.run(
                    ["rur-native", "render", "--headless", "--offline", "--rojo", projects[tried], *mount, "--story", path,
                     "--viewport", viewport, "--scale", scale, "--time", at, "--controls", json.dumps(controls),
                     "--dir", out], cwd=sweep.ROOT, capture_output=True, text=True, timeout=900)
                file = os.path.join(out, "scene.json")
                scene = json.load(open(file)) if os.path.exists(file) else {"nodes": []}
                if len(scene["nodes"]) > 3:
                    return job, faults(scene)
        return job, None

    jobs = [(run, at) for run in sweep.stories(set(asked.names)) for at in asked.at.split(",")]
    plateless = {name for (path, name, _, _), _ in jobs if "BakedPage" not in open(path).read()}
    try:
        with concurrent.futures.ThreadPoolExecutor(3) as pool:
            for ((_, name, moment, _), at), found in pool.map(one, jobs):
                if found is None:
                    failed.append(f"{name} {moment}")
                for fault in found or ():
                    listed[(name, *fault)].add(f"{moment}@{at}")
    finally:
        for path in projects.values():
            os.remove(path)
    print(f"{len(jobs)} renders, {len(listed)} faults, not drawn: {sorted(set(failed))}")
    for (name, kind, a, b), where in sorted(listed.items()):
        print(f"{'*' if name in plateless else ''}{name}: {a!r} {kind} {b!r}   in {', '.join(sorted(where)[:5])}{' ...' if len(where) > 5 else ''}")


if __name__ == "__main__":
    main()
