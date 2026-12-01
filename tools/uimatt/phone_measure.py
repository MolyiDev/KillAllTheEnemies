"""How every label and button of the UI stories draws on a phone, from rur's scene.json.

Render each story at its design size first (1920x1080, --scale 1, one folder per story under ROOT), then:
    python3 tools/uimatt/phone_measure.py ROOT [--labels] [--buttons]
A size on the phone is the design px times the place's UIScale there: the user's Android is 880 x 394 points, where
the screens and both HUDs scale by its height, 394 / 1080 = 0.365. The bar (2026-11-30): no word under 20 design px
(7.3 pt), close to the smallest captions Survive a Million Monkeys draws on the same phone (ui/SAMM).
"""
import collections
import json
import os
import sys

SCALE = 394 / 1080
FLOOR = 20


def load(path):
    scene = json.load(open(path))
    nodes = {node["id"]: node for node in scene["nodes"]}

    def shown(node):
        while node:
            if not node.get("visible", True):
                return False
            node = nodes.get(node.get("parent"))
        return True

    return scene["nodes"], shown


def labels(root, name):
    found = []
    nodes, shown = load(os.path.join(root, name, "scene.json"))
    for node in nodes:
        text = node.get("text")
        words = (node.get("props") or {}).get("text", "")
        rect = node["rect"]
        if not text or not words.strip() or text.get("transparency", 0) >= 0.95:
            continue
        if None in rect or rect[2] <= 0 or rect[3] <= 0 or not shown(node):
            continue
        found.append((text["size"], words.replace("\n", " ")[:30], ".".join(node["path"].split(".")[-3:])))
    return found


def buttons(root, name):
    found = []
    nodes, shown = load(os.path.join(root, name, "scene.json"))
    for node in nodes:
        rect = node["rect"]
        if node["class"] not in ("TextButton", "ImageButton") or None in rect:
            continue
        if rect[2] >= 1800 or rect[2] <= 2 or rect[3] <= 2 or not shown(node):
            continue
        found.append((rect[2] * SCALE, rect[3] * SCALE, ".".join(node["path"].split(".")[-3:])))
    return found


def main():
    root = sys.argv[1]
    names = sorted(n for n in os.listdir(root) if os.path.isfile(os.path.join(root, n, "scene.json")))
    print(f"{'story':14} {'labels':>6} {'<7pt':>5} {'<9pt':>5} {'smallest pt':>11} {'buttons <44pt':>13}")
    for name in names:
        sizes = [size * SCALE for size, _, _ in labels(root, name)]
        small = [b for b in buttons(root, name) if min(b[0], b[1]) < 44]
        if not sizes:
            continue
        print(f"{name:14} {len(sizes):6} {sum(s < 7 for s in sizes):5} {sum(s < 9 for s in sizes):5} "
              f"{min(sizes):11.1f} {len(small):13}")
        if "--labels" in sys.argv:
            for size, words, path in sorted(set(labels(root, name))):
                if size < FLOOR:
                    print(f"    {size:4.0f} px {size * SCALE:4.1f} pt  {words!r:32} {path}")
        if "--buttons" in sys.argv:
            for w, h, path in sorted(small, key=lambda b: min(b[0], b[1])):
                print(f"    {w:4.0f} x {h:3.0f} pt  {path}")


main()
