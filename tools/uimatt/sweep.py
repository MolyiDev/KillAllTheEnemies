#!/usr/bin/env python3
"""Runs every UI story through every one of its Moments in rur and lists the runtime errors, grouped.

    python3 tools/uimatt/sweep.py [name ...]      (from the repo root; names filter stories, e.g. Weapons Index)

A story is run on the place whose controllers it requires (the lobby's, else the game's, retried on the other when it
cannot mount), for 3.5 s at 10 fps with no pictures. What it catches is what a story drives: a story that sets its
state by hand never runs the controller's own order of updates, so a playtest is still the check for those.
Needs RUR_ROBLOX_CONTENT (Vinegar's Studio content folder) for fonts; it is found by itself when unset.
"""
import collections
import concurrent.futures
import glob
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LOBBY_CONTROLLERS = set(os.listdir(os.path.join(ROOT, "src/Lobby/Client/Controllers")))
GAME_CONTROLLERS = set(os.listdir(os.path.join(ROOT, "src/Game/Client/Controllers")))
# The game's own client Utils (a story of one, as ExtractCard's of extractedPanel, runs on the game's place).
GAME_UTILS = {name.split(".")[0] for name in os.listdir(os.path.join(ROOT, "src/Game/Client/Utils"))}
LOBBY_UTILS = {name.split(".")[0] for name in os.listdir(os.path.join(ROOT, "src/Lobby/Client/Utils"))} if os.path.isdir(
    os.path.join(ROOT, "src/Lobby/Client/Utils")) else set()


CRASHED = "rur crashed three times"


def plain_project(name):
    # rur reads the project as plain JSON; ours are JSONC.
    text = open(os.path.join(ROOT, f"{name}.project.json")).read()
    # One per run (beside the project: its paths are relative), so runs side by side never delete each other's.
    path = os.path.join(ROOT, f".sweep_{name}_{os.getpid()}.project.json")
    with open(path, "w") as file:
        file.write(re.sub(r"(?m)^\s*//.*$", "", text))
    return path


def clear_left():
    # A run killed on its way (a timeout) never reaches its own removal: those of runs that are gone go now.
    for path in glob.glob(os.path.join(ROOT, ".sweep_*.project.json")):
        owner = re.search(r"_(\d+)\.project\.json$", path)
        if not owner or os.path.exists(f"/proc/{owner.group(1)}"):
            continue
        try:
            os.remove(path)
        except FileNotFoundError:
            pass  # another run starting now took it


def stories(filters):
    files = sorted(set(glob.glob(os.path.join(ROOT, "tools/uimatt/*.story.luau"))
                       + glob.glob(os.path.join(ROOT, "src/**/Stories/*.story.luau"), recursive=True)))
    for path in files:
        name = os.path.basename(path)[: -len(".story.luau")]
        if filters and name not in filters:
            continue
        text = open(path).read()
        found = re.search(r"Moment\s*=\s*\{([^}]*)\}", text)
        moments = re.findall(r'"([^"]+)"', found.group(1)) if found else [None]
        controllers = set(re.findall(r"Client\.Controllers\.(\w+)", text))
        utils = set(re.findall(r"Client\.Utils\.(\w+)", text))
        place = "game" if (controllers & GAME_CONTROLLERS) or (utils & (GAME_UTILS - LOBBY_UTILS)) or "/src/Game/" in path else "lobby"
        if controllers & LOBBY_CONTROLLERS:
            place = "lobby"
        for moment in moments:
            yield path, name, moment, place


def run(projects, path, moment, place, out_dir):
    controls = json.dumps({"Moment": moment}) if moment else "{}"
    # A bench that reads the modules beside it (PanelLooks, TagLooks) has the folder mounted, as its header says.
    mount = ["--mount", "ReplicatedStorage/UiStories=tools/uimatt"] if "UiStories" in open(path).read() else []
    for attempt in (place, "game" if place == "lobby" else "lobby"):
        # rur itself can crash (in the graphics driver, with many at once): run again, and said if it never gets through,
        # or a run that checked nothing passes for a clean one.
        for _ in range(3):
            result = subprocess.run(
                ["rur-native", "sequence", "--headless", "--offline", "--rojo", projects[attempt], *mount, "--story", path,
                 "--viewport", "1920x1080", "--scale", "1", "--from", "0", "--to", "3.5", "--fps", "10", "--no-png",
                 "--no-video", "--controls", controls, "--dir", out_dir],
                cwd=ROOT, capture_output=True, text=True, timeout=1800)  # its wait in the shared queue counts
            output = result.stdout + result.stderr
            if '"status":"' in output:
                break
        else:
            return CRASHED
        if '"status":"ok"' in output or not re.search(r"is not a valid member|Unable to find|not found", output):
            return output
    return output


def errors(output):
    if output == CRASHED:
        return [("NOT CHECKED: " + CRASHED, "")]
    found = []
    for match in re.finditer(r'\{"kind":"error","message":"((?:[^"\\]|\\.)*)","time":([\d.e-]+),"trace":"((?:[^"\\]|\\.)*)"', output):
        message = json.loads(f'"{match.group(1)}"').strip().replace("\n", " | ")
        trace = [line for line in json.loads(f'"{match.group(3)}"').split("\n") if line and "vide" not in line]
        found.append((message[:220], " <- ".join(trace)[:300]))
    failure = re.search(r'"failure":("(?:[^"\\]|\\.)*")', output)
    if failure:
        # The mount's error is the failure itself: one line for it, not two.
        message = json.loads(failure.group(1)).strip().replace("\n", " | ")[:220]
        found = [error for error in found if not message.startswith(error[0][:60])]
        found.append(("FAILED TO MOUNT: " + message, ""))
    elif "mount is still waiting" in output or '"status":"yielded"' in output:
        # Nothing was drawn, so nothing was checked: something it requires waits for what only the place holds.
        found.append(("NEVER MOUNTED: a require waits (an instance the project does not serve?)", ""))
    return found


def main():
    if not os.environ.get("RUR_ROBLOX_CONTENT"):
        content = glob.glob(os.path.expanduser("~/.var/app/org.vinegarhq.Vinegar/data/vinegar/versions/*/content"))
        if content:
            os.environ["RUR_ROBLOX_CONTENT"] = content[0]
    work = tempfile.mkdtemp(prefix="uisweep-")
    clear_left()
    projects = {name: plain_project(name) for name in ("lobby", "game")}
    runs = list(stories(set(sys.argv[1:])))
    grouped = collections.defaultdict(set)
    try:
        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            jobs = {
                pool.submit(run, projects, path, moment, place, os.path.join(work, f"{name}_{moment}")):
                    f"{name} {moment or ''}".strip()
                for path, name, moment, place in runs
            }
            for job in concurrent.futures.as_completed(jobs):
                for error in errors(job.result()):
                    grouped[error].add(jobs[job])
    finally:
        for path in projects.values():
            os.remove(path)

    print(f"{len(runs)} runs, {len(grouped)} distinct errors")
    for (message, trace), where in sorted(grouped.items(), key=lambda item: -len(item[1])):
        print(f"\n{len(where)} x {message}\n   trace: {trace}\n   in: {', '.join(sorted(where))}")
    sys.exit(1 if grouped else 0)


if __name__ == "__main__":
    main()
