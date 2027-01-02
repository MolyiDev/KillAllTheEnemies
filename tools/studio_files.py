#!/usr/bin/env python3
"""Puts what a project serves out of model files (Sounds.rbxmx, effect kits, models) into a place's Studio that Rojo is not connected to; its scripts are tools/studio_push.py's.

    python3 tools/studio_files.py game ReplicatedStorage.Sounds ReplicatedStorage.Effects.SlimeFx ...

Each path is a node of <place>.project.json with a "$path" of a model file. Rojo builds it, the bytes cross a slice at a time, and it takes the place of the child of its name.
Never while Rojo is connected to that Studio, and only in Edit. Saves nothing. STUDIO_ID as in studio_mcp.py."""
import base64
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio_mcp import PLACES, ROOT, Studio  # noqa: E402

BASE64 = (Path(ROOT) / "tools/luau/base64.luau").read_text()
SLICE = 180_000


def served(project, path):
    text = re.sub(r"^\s*//.*$", "", (Path(ROOT) / project).read_text(), flags=re.M)
    node = json.loads(re.sub(r",(\s*[}\]])", r"\1", text))["tree"]
    for name in path.split("."):
        node = node[name]
    return Path(ROOT) / node["$path"]


def built(path, file):
    with tempfile.TemporaryDirectory() as folder:
        project, out = Path(folder) / "one.project.json", Path(folder) / "one.rbxm"
        project.write_text(json.dumps({"name": path.split(".")[-1], "tree": {"$path": str(file)}}))
        subprocess.run(["rojo", "build", str(project), "-o", str(out)], check=True, capture_output=True)
        return out.read_bytes()


def main(place, *paths):
    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running")
    for path in paths:
        data = built(path, served(f"{place}.project.json", path))
        studio.luau(f"shared.__studioFile = buffer.create({len(data)}) return true")
        for at in range(0, len(data), SLICE):
            text = base64.b64encode(data[at:at + SLICE]).decode()
            studio.luau(BASE64 + f'\ndecodeInto("{text}", shared.__studioFile, {at})\nreturn true')
        where, _, name = path.rpartition(".")
        said = studio.luau(f"""
local parent = game
for i, name in string.split("{where}", ".") do parent = if i == 1 then game:GetService(name) else parent[name] end
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__studioFile)
shared.__studioFile = nil
assert(#made == 1, "one root was expected, not " .. #made)
local old = parent:FindFirstChild("{name}")
made[1].Name = "{name}"
if old then old:Destroy() end
made[1].Parent = parent
return `{{made[1].ClassName}} with {{#made[1]:GetDescendants()}} under it, {{if old then "in place of the old one" else "new"}}`""")
        print(f"{path}: {len(data)} bytes, {said}", flush=True)
    studio.close()


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    main(*sys.argv[1:])
