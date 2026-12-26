#!/usr/bin/env python3
"""Sends the scripts that changed on the disk to a place's Studio, for a Studio Rojo is not connected to: its plugin waits
for a click on Connect whenever a place is opened, so nothing arrives by itself in one opened by `open_place`.

    python3 tools/studio_sources.py lobby|game|afk [--check] [--save] [--only=src/a.luau,src/b.luau]

A script new on the disk is made in Studio when what it stands in is there already; one that is gone, or in a new folder,
is named and left: push its tree with tools/studio_push.py. --check writes nothing, --save saves the place when the two are the same. Compared by content, never
by length alone. In Edit mode only. --only sends those files and says nothing of the rest: another session is half way through its own."""
import pathlib
import re
import struct
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tools/phone")]
import ready  # noqa: E402
from studio_mcp import PLACES, Studio, lua_string  # noqa: E402

SUMS = """local out, root = {}, %s
local all = root:QueryDescendants("LuaSourceContainer")
if root:IsA("LuaSourceContainer") then table.insert(all, root) end
for _, d in all do
	local path, at = d.Name, d.Parent
	while d ~= root and at and at ~= root do path = at.Name .. "/" .. path at = at.Parent end
	if d == root then path = "." end
	local source = d.Source
	local bytes, sum = buffer.fromstring(source .. "\\0\\0\\0"), 0
	for i = 0, #source - 1, 4 do sum = (sum * 31 + buffer.readu32(bytes, i)) %% 4294967296 end
	table.insert(out, path .. "=" .. #source .. ":" .. string.format("%%d", sum))
end
return table.concat(out, "\\n")"""
WRITE = """local at = %s
for _, name in string.split(%s, "/") do
	if name == "." then break end
	local child = at:FindFirstChild(name)
	if not child then
		child = Instance.new(%s)
		child.Name = name
		child.Parent = at
	end
	at = child
end
local source = %s
game:GetService("ScriptEditorService"):UpdateSourceAsync(at, function() return source end)
return true"""


def sum_of(data):
    total = 0
    padded = data + b"\0\0\0"
    for (word,) in struct.iter_unpack("<I", padded[: (len(data) + 3) // 4 * 4]):
        total = (total * 31 + word) % 4294967296
    return f"{len(data)}:{total}"


def class_of(file):
    return {".client": "LocalScript", ".server": "Script"}.get(pathlib.Path(file.stem).suffix, "ModuleScript")


def on_disk(tree, classes=None):
    files = {}
    for file in (ROOT / tree).rglob("*.lua*"):
        path = file.relative_to(ROOT / tree).parent / re.sub(r"(\.client|\.server)?\.luau?$", "", file.name)
        if path.name == "init":
            path = path.parent
        # "." is the tree's own root: a place's entry script.
        files[str(path)] = file.read_bytes()
        if classes is not None:
            classes[str(path)] = class_of(file)
    return files


def compare(studio, trees):
    changed, uneven = [], []
    for tree, root in trees.items():
        there = dict(line.rsplit("=", 1) for line in studio.luau(SUMS % root, "Edit").splitlines())
        classes = {}
        here = on_disk(tree, classes)
        for p, data in here.items():
            if p in there:
                continue
            parent = p.rpartition("/")[0]
            holds = not parent or studio.luau(f"""local at = {root}
for _, name in string.split({lua_string(parent)}, "/") do at = at and at:FindFirstChild(name) end
return tostring(at ~= nil)""", "Edit").strip() == "true"
            if holds:
                changed.append((root, p, data, classes[p]))
            else:
                uneven.append(f"new on the disk, in a folder Studio has not: {tree}/{p}")
        uneven += [f"in Studio alone: {tree}/{p}" for p in there if p not in here]
        changed += [(root, p, data, classes[p]) for p, data in here.items() if p in there and there[p] != sum_of(data)]
    return changed, uneven


def main(argv):
    place = argv[0] if argv else ""
    if place not in ("lobby", "game", "afk"):
        raise SystemExit(__doc__)
    trees = ready.TREES if place == "game" else {t.replace("src/Game/", "src/Lobby/"): r for t, r in ready.TREES.items()}
    studio = Studio(PLACES[place], wait=8)
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running")
    only = next((a.partition("=")[2].split(",") for a in argv if a.startswith("--only=")), None)

    def compared():
        changed, uneven = compare(studio, trees)
        if only is None:
            return changed, uneven
        asked = {(ROOT / file).read_bytes() for file in only}
        return [c for c in changed if c[2] in asked], []

    changed, uneven = compared()
    for root, path, data, class_name in changed:
        print(("differs: " if "--check" in argv else "sent: ") + f"{root.split('.')[-1]}/{path}")
        if "--check" not in argv:
            studio.luau(WRITE % (root, lua_string(path), lua_string(class_name), lua_string(data.decode())), "Edit")
    # A script reads its old Source until the call that wrote it is over, and a moment after.
    for _ in range(5 if changed and "--check" not in argv else 0):
        time.sleep(0.5)
        changed, uneven = compared()
        if not changed:
            break
    for line in uneven:
        print(line)
    if changed or uneven:
        raise SystemExit(f"{place}: {len(changed)} scripts differ, {len(uneven)} on one side only")
    print(f"{place}: every script {'asked for ' if only else ''}is the disk's")
    if "--save" in argv:
        print(str(studio.call("save_place"))[:110])


if __name__ == "__main__":
    main(sys.argv[1:])
