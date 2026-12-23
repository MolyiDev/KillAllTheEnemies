#!/usr/bin/env python3
"""Compares the UI stories side by side, so one kind of element drawn two ways is found before the user finds it
(UI.md, "One look, one gesture").

    python3 tools/uimatt/compare.py rest  <out> [name ...]   every story at rest, each element tabulated per screen
    python3 tools/uimatt/compare.py film  <out> <Story> <Moment> [from=0.15] [seconds=1.0] [fps=20] [scale=0.5]
    python3 tools/uimatt/compare.py sheet <out.png> <x0> <y0> <x1> <y1> <film dir> [film dir ...]

`rest` renders each story's first Moment at 1920 x 1080, scale 1, and writes <out>/<Story>/render.png and
<out>/elements.txt: every visible text by size, weight and colour, every rule and every small picture, grouped by kind
across screens, so an odd one out reads as a line of its own. `film` writes a frame sequence (a screen's open: its
Enter / Open moment). `sheet` crops the same 1920 x 1080 region (design px) out of every frame of several films, one
film a row, frames left to right, to compare the pace and order of the same piece on different screens.
Run from anywhere; needs rur-native and RUR_ROBLOX_CONTENT (found by itself when unset), and Pillow for `sheet`.
"""
import collections
import concurrent.futures
import glob
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GAME_CONTROLLERS = set(os.listdir(os.path.join(ROOT, "src/Game/Client/Controllers")))


def plain_project(place):
    # rur reads the project as plain JSON; ours are JSONC. A name of its own, so a sweep running at once keeps its own.
    text = open(os.path.join(ROOT, f"{place}.project.json")).read()
    path = os.path.join(ROOT, f".compare_{place}.project.json")
    with open(path, "w") as file:
        file.write(re.sub(r"(?m)^\s*//.*$", "", text))
    return path


def place_of(story):
    text = open(story).read()
    uses_game = any(f"Controllers.{name}" in text for name in GAME_CONTROLLERS)
    return "game" if uses_game else "lobby"


def content():
    if os.environ.get("RUR_ROBLOX_CONTENT"):
        return
    found = glob.glob(os.path.expanduser("~/.var/app/org.vinegarhq.Vinegar/data/vinegar/versions/*/content"))
    if found:
        os.environ["RUR_ROBLOX_CONTENT"] = found[0]


def story_path(name):
    return os.path.join(ROOT, "tools/uimatt", f"{name}.story.luau")


def rur(args):
    # Half an hour: the time in the queue every session shares (~/.local/lib/heavy) counts too.
    return subprocess.run(["rur-native", *args], cwd=ROOT, capture_output=True, text=True, timeout=1800)


def render(name, out, projects):
    path = story_path(name)
    rur(["render", "--headless", "--offline", "--rojo", projects[place_of(path)], "--story", path,
         "--viewport", "1920x1080", "--scale", "1", "--background", "40,40,60", "--time", "2", "--dir", out])
    return os.path.exists(os.path.join(out, "scene.json"))


def rgb(color):
    return tuple(round(c * 255) for c in color[:3])


# One line per element worth comparing: (kind, description).
def elements(scene):
    for node in scene["nodes"]:
        rect = node.get("rect", [0, 0, 0, 0])
        if not node.get("visible", True) or rect[2] <= 0 or rect[3] <= 0:
            continue
        text = node.get("text")
        words = (node.get("props", {}).get("text") or "").strip()
        if text and words and text.get("transparency", 1) < 0.95:
            yield "text", f"{text['textSize']:>3} w{text['weight']} {rgb(text['color'])}  '{words[:40]}'"
        elif "Rule" in node.get("name", "") and node.get("bg", {}).get("transparency", 1) < 1:
            background = node.get("bg", {})
            yield "rule", f"{round(rect[3], 1)} px {rgb(background.get('color', [0, 0, 0]))} " \
                          f"tr {round(background.get('transparency', 0), 2)}"
        elif node.get("class") == "ImageLabel" and rect[2] <= 60 and node.get("image", {}).get("transparency", 1) < 0.95:
            yield "picture", f"{round(max(rect[2], rect[3]))} px  {node['name']}"


def rest(out, names):
    names = names or sorted(os.path.basename(p)[: -len(".story.luau")]
                            for p in glob.glob(os.path.join(ROOT, "tools/uimatt/*.story.luau")))
    projects = {place: plain_project(place) for place in ("lobby", "game")}
    try:
        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            done = dict(zip(names, pool.map(lambda n: render(n, os.path.join(out, n), projects), names)))
    finally:
        for path in projects.values():
            os.remove(path)

    # kind -> description -> screens that draw it, and one example of its words
    table = collections.defaultdict(lambda: collections.defaultdict(set))
    examples = {}
    for name, ok in done.items():
        if not ok:
            print(f"{name}: did not render")
            continue
        scene = json.load(open(os.path.join(out, name, "scene.json")))
        for kind, line in elements(scene):
            key = re.sub(r"'.*'", "", line).rstrip() if kind == "text" else line
            table[kind][key].add(name)
            examples.setdefault((kind, key), line[len(key):].strip())
    with open(os.path.join(out, "elements.txt"), "w") as file:
        for kind, rows in table.items():
            file.write(f"== {kind}: one line per look, with the screens that draw it\n")
            for look, screens in sorted(rows.items(), key=lambda row: -len(row[1])):
                example = examples[(kind, look)]
                file.write(f"{look:<34} {', '.join(sorted(screens)):<40} {example}\n")
    print(os.path.join(out, "elements.txt"))


def film(out, name, moment, start="0.15", seconds="1.0", fps="20", scale="0.5"):
    path = story_path(name)
    place = place_of(path)
    project = plain_project(place)
    try:
        rur(["sequence", "--headless", "--offline", "--rojo", project, "--story", path, "--viewport", "1920x1080",
             "--scale", scale, "--background", "40,40,60", "--controls", json.dumps({"Moment": moment}),
             "--from", start, "--duration", seconds, "--fps", fps, "--dir", out])
    finally:
        os.remove(project)
    print(os.path.join(out, "frames"))


def sheet(out, x0, y0, x1, y1, *films):
    from PIL import Image, ImageDraw

    rows = []
    for directory in films:
        frames = sorted(glob.glob(os.path.join(directory, "frames", "*.png")))
        images = [Image.open(frame).convert("RGB") for frame in frames]
        if images:
            # Frames may be drawn at any scale: the crop is in design px.
            factor = images[0].width / 1920
            box = tuple(round(float(v) * factor) for v in (x0, y0, x1, y1))
            rows.append((os.path.basename(directory.rstrip("/")), [image.crop(box) for image in images]))
    width, height = rows[0][1][0].size
    columns = max(len(images) for _, images in rows)
    result = Image.new("RGB", (columns * width, len(rows) * (height + 4)))
    draw = ImageDraw.Draw(result)
    for row, (name, images) in enumerate(rows):
        for column, image in enumerate(images):
            result.paste(image, (column * width, row * (height + 4)))
        draw.text((3, row * (height + 4) + 3), name, fill=(255, 255, 0))
    result.save(out)
    print(out)


def main():
    content()
    command, *args = sys.argv[1:] or ["help"]
    if command == "rest" and args:
        rest(args[0], args[1:])
    elif command == "film" and len(args) >= 3:
        film(*args)
    elif command == "sheet" and len(args) >= 6:
        sheet(*args)
    else:
        print(__doc__)


if __name__ == "__main__":
    main()
