#!/usr/bin/env python3
"""Measures the middle of every piece of a UI story that changes size, frame by frame, and lists those whose middle moves
as they do: what grows from a corner, or is pushed aside as it swells and so reads as growing from its far side.

    python3 tools/uimatt/middles.py <Story> <Moment> [seconds=6] [px=1.5]      (from the repo root)

anchors.py reads the source, for a missing AnchorPoint; this one plays the story, so it sees a move and a growth that
come from two places. A piece is a GuiObject that changed its own size (its Size written, or a UIScale on it), measured against
its parent's middle and scale, so what its parent does is not told for each child. What flies from one place to another as it
grows (a prize on its way) is listed too: read those. A turn is about a GuiObject's middle in the engine, always.
"""
import collections
import json
import os
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compare  # noqa: E402
import sweep  # noqa: E402

WRAPPER = """local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local story = require(ReplicatedStorage:WaitForChild("UiStories"):WaitForChild("{module}"))
local wrapped = table.clone(story)
wrapped.story = function(props)
	local root = story.story(props)
	local seen = {}
	local frame = 0
	local function middle(gui)
		return gui.AbsolutePosition + gui.AbsoluteSize / 2
	end
	RunService.Heartbeat:Connect(function()
		frame += 1
		for _, gui in root:GetDescendants() do
			if not gui:IsA("GuiObject") or not gui.Visible then continue end
			local parent = gui.Parent
			if not parent or not parent:IsA("GuiObject") then continue end
			local size = gui.AbsoluteSize
			local parentSize = parent.AbsoluteSize
			if size.X < 6 or size.Y < 6 or parentSize.X < 6 then continue end
			-- In the parent's own px, so its scale and move are not this piece's.
			local scale = 1
			local above = parent
			while above and above ~= root.Parent do
				local own = above:FindFirstChildWhichIsA("UIScale")
				if own then scale *= math.max(own.Scale, 1e-3) end
				above = above.Parent
			end
			-- Its own doing: a UIScale on it, or its Size written.
			local own = gui:FindFirstChildWhichIsA("UIScale")
			local key = `{own and own.Scale} {gui.Size}`
			local at = (middle(gui) - middle(parent)) / scale
			local now = size / scale
			local was = seen[gui]
			if was and frame - was.Frame == 1 then
				local grown = math.max(math.abs(now.X - was.Size.X), math.abs(now.Y - was.Size.Y))
				local moved = (at - was.At).Magnitude
				if grown > 0.5 and key ~= was.Key then
					was.Grown += grown
					was.Moved += moved
					was.Frames += 1
				end
			end
			seen[gui] = {
				Frame = frame, At = at, Size = now, Key = key,
				Grown = if was then was.Grown else 0,
				Moved = if was then was.Moved else 0,
				Frames = if was then was.Frames else 0,
			}
		end
	end)
	task.delay({seconds}, function()
		for gui, entry in seen do
			if entry.Frames == 0 then continue end
			print(string.format("MIDDLE %s || %.2f %.2f %d", gui:GetFullName(), entry.Grown, entry.Moved, entry.Frames))
		end
	end)
	return root
end
return wrapped
"""


def main():
    name, moment = sys.argv[1:3]
    seconds = float(sys.argv[3]) if len(sys.argv) > 3 else 6
    limit = float(sys.argv[4]) if len(sys.argv) > 4 else 1.5
    compare.content()
    path = compare.story_path(name)
    with tempfile.TemporaryDirectory() as work:
        wrapper = os.path.join(work, f"{name}.story.luau")
        with open(wrapper, "w") as file:
            file.write(WRAPPER.replace("{module}", f"{name}.story").replace("{seconds}", str(seconds)))
        project = os.path.join(sweep.ROOT, f".middles_{os.getpid()}.project.json")
        with open(os.path.join(sweep.ROOT, f"{compare.place_of(path)}.project.json")) as source, open(project, "w") as out:
            out.write(re.sub(r"(?m)^\s*//.*$", "", source.read()))
        try:
            result = subprocess.run(
                ["rur-native", "render", "--headless", "--offline", "--rojo", project, "--mount",
                 "ReplicatedStorage/UiStories=tools/uimatt", "--story", wrapper, "--viewport", "1920x1080", "--scale",
                 "1", "--time", str(seconds + 0.2), "--no-png", "--controls", json.dumps({"Moment": moment}), "--dir",
                 os.path.join(work, "out")], cwd=sweep.ROOT, capture_output=True, text=True, timeout=300)
        finally:
            os.remove(project)
        scene = json.load(open(os.path.join(work, "out", "scene.json")))
    output = (scene.get("diagnostics") or {}).get("output") or []
    lines = [entry.get("message") or "" for entry in output if (entry.get("message") or "").startswith("MIDDLE ")]
    if not lines:
        sys.exit("nothing measured:\n" + (result.stdout + result.stderr)[-800:])
    worst = collections.defaultdict(lambda: [0, 0.0, 0.0])
    for line in lines:
        where, _, numbers = line[len("MIDDLE "):].partition(" || ")
        grown, moved, frames = numbers.split()
        moved = float(moved)
        # A px of rounding a frame is no move.
        if moved <= limit + 0.72 * int(frames):
            continue
        key = re.sub(r"\d+", "#", ".".join(where.split(".")[-3:]))
        entry = worst[key]
        entry[0] += 1
        entry[1] = max(entry[1], float(grown))
        entry[2] = max(entry[2], moved)
    for key, (count, grown, moved) in sorted(worst.items(), key=lambda item: -item[1][2]):
        print(f"{count:4} {key:<60} middle moved {moved:.0f} px over {grown:.0f} px of growth")
    print(f"{len(lines)} pieces changed size, {sum(entry[0] for entry in worst.values())} with a middle that moved")


main()
