#!/usr/bin/env python3
"""Finds the UI's lines and edges that a UIScale under 1 thins, drops or draws unevenly (UI.md, "Lines and borders in
whole pixels"): every story rendered at its first Moment under a UIScale on the story's mount (as a window under 1080
or a phone draws the game), and its scene read back.

    python3 tools/uimatt/pixels.py <out> [scale=0.7746] [name ...]   (0.7746 is a 837 px window; 0.3 a phone)

It lists, one line for each kind of piece (the last three names of its path, digits as #) with how many and one
example:
  BORDER  a painted frame inset 4 px or less in a painted frame: an edge made of two frames, with the screen px each
          side is drawn (a side of 0, or sides that differ, is the bug). A face under a Components.Border is skipped.
  LINE    a painted frame 4 px or less thick whose screen thickness is not whole: it shows a row more or less, or none.
  STROKE  a UIStroke under one screen px (rur's scene gives a stroke's Thickness in screen px already).
The scale is a UIScale, not rur's DPI --scale, so PixelSnap sees it as the game's own would be. Lines of 2 px and
more, rotated pieces and text strokes it lists are drawn and even; the ones to fix are BORDERs and lines under 2.
Needs rur-native and RUR_ROBLOX_CONTENT (found by itself when unset). rur draws no text under that UIScale.
"""
import collections
import concurrent.futures
import glob
import json
import math
import os
import re
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools/uimatt"))
import compare  # noqa: E402

# Put first in a copy of the story: a UIScale on StoryTarget before the story mounts under it.
INJECT = """do
	local CoreGui = game:GetService("CoreGui")
	local function hold(target)
		if target.Name ~= "StoryTarget" or target:FindFirstChild("PixelsScale") then return end
		local uiScale = Instance.new("UIScale")
		uiScale.Name = "PixelsScale"
		uiScale.Scale = %s
		uiScale.Parent = target
	end
	local found = CoreGui:FindFirstChild("StoryTarget", true)
	if found then hold(found) end
	CoreGui.DescendantAdded:Connect(hold)
end
"""
# What counts as thin, in design px.
THIN = 4.01


def snap(v):
    # Roblox snaps each edge half up.
    return math.floor(v + 0.5 + 1e-6)


def painted(node):
    return node.get("visible", True) and (node.get("bg") or {}).get("transparency", 1) < 0.95


def audit(name, out, scale, projects, copies):
    path = os.path.join(ROOT, "tools/uimatt", name + ".story.luau")
    copy = os.path.join(copies, name + ".story.luau")
    with open(copy, "w") as file:
        file.write(INJECT % scale + open(path).read())
    folder = os.path.join(out, name)
    done = compare.rur(["render", "--headless", "--offline", "--rojo", projects[compare.place_of(path)], "--story",
                        copy, "--viewport", "1920x1080", "--scale", "1", "--background", "40,40,60", "--time", "2",
                        "--dir", folder])
    if done.returncode != 0:
        return [("FAILED", name, done.stderr.strip()[-200:])]

    nodes = json.load(open(os.path.join(folder, "scene.json")))["nodes"]
    by_id = {node["id"]: node for node in nodes}
    bordered = {node["parent"] for node in nodes if node.get("name") == "Border"}

    def shown(node):
        while node:
            if not node.get("visible", True) or node.get("enabled") is False:
                return False
            node = by_id.get(node.get("parent"))
        return True

    found = []
    for node in nodes:
        if not shown(node):
            continue
        x, y, w, h = node.get("rect", [0, 0, 0, 0])
        where = node["path"].replace("CoreGui.RURStory.StoryTarget.", "")
        parent = by_id.get(node.get("parent"))
        is_frame = node["class"] == "Frame" and painted(node)

        if is_frame and 0 < min(w, h) <= THIN * scale and max(w, h) > 8:
            thick = min(w, h)
            drawn = snap(y + h) - snap(y) if h < w else snap(x + w) - snap(x)
            if thick < 1 - 1e-3 or abs(thick - round(thick)) > 0.02:
                found.append(("LINE", where, f"{thick:.2f} screen px, drawn {drawn}"))

        if is_frame and parent and painted(parent) and parent["id"] not in bordered:
            px, py, pw, ph = parent["rect"]
            insets = [x - px, y - py, px + pw - (x + w), py + ph - (y + h)]
            if all(0 < inset <= THIN * scale for inset in insets) and min(pw, ph) > 8:
                sides = [snap(x) - snap(px), snap(y) - snap(py), snap(px + pw) - snap(x + w),
                         snap(py + ph) - snap(y + h)]
                if len(set(sides)) > 1 or 0 in sides:
                    found.append(("BORDER", where, f"{insets[0] / scale:.0f} px, sides L T R B drawn {sides}"))

        for stroke in node.get("strokes") or []:
            if stroke.get("transparency", 0) < 0.95 and stroke["thickness"] < 1 - 1e-3:
                found.append(("STROKE", where, f"{stroke['mode']} {stroke['thickness']:.2f} screen px"))
    return found


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    out = os.path.abspath(sys.argv[1])
    rest = sys.argv[2:]
    scale = float(rest.pop(0)) if rest and re.fullmatch(r"[\d.]+", rest[0]) else 0.7746
    names = rest or sorted(os.path.basename(p)[: -len(".story.luau")]
                           for p in glob.glob(os.path.join(ROOT, "tools/uimatt/*.story.luau")))
    projects = {place: compare.plain_project(place) for place in ("lobby", "game")}

    kinds = collections.Counter()
    example = {}
    with tempfile.TemporaryDirectory() as copies, concurrent.futures.ThreadPoolExecutor(4) as pool:
        results = pool.map(lambda name: (name, audit(name, out, scale, projects, copies)), names)
        for name, found in results:
            for kind, where, what in found:
                key = (kind, re.sub(r"\d+", "#", ".".join(where.split(".")[-3:])))
                kinds[key] += 1
                example.setdefault(key, f"{name}: {what}  {where}")

    for (kind, piece), count in kinds.most_common():
        print(f"{count:4} {kind:6} {piece:45} | {example[(kind, piece)]}")
    print(f"{sum(kinds.values())} found in {len(names)} stories at {scale}")


main()
