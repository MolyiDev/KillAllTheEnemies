"""Saves the Game place for the phone, if it is fit to be: no playtest, no probe left in it, its map as it rests, and
its scripts the disk's (Rojo may be behind, or another session half way through the network files: a version saved then never
set up a match, 2026-12-25). Says what is wrong and saves nothing otherwise.

    python3 tools/phone/ready.py && python3 tools/publish_test.py game"""
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from studio_mcp import PLACES, Studio  # noqa: E402

TREES = {
    "src/Global/Client": "game.StarterPlayer.StarterPlayerScripts.GlobalClient",
    "src/Game/Client": "game.StarterPlayer.StarterPlayerScripts.Client",
    "src/Global/Server": "game.ServerScriptService.GlobalServer",
    "src/Game/Server": "game.ServerScriptService.Server",
    "src/Global/Shared": "game.ReplicatedStorage.GlobalShared",
    "src/Game/Shared": "game.ReplicatedStorage.Shared",
    "src/Global/Types": "game.ReplicatedStorage.Types",
    "src/Global/Data": "game.ReplicatedStorage.Data",
    "src/Global/FirstShared": "game.ReplicatedFirst.GlobalFirstShared",
}
SIZES = """local out, root = {}, %s
local all = root:QueryDescendants("LuaSourceContainer")
if root:IsA("LuaSourceContainer") then table.insert(all, root) end
for _, d in all do
	local path, at = d.Name, d.Parent
	while d ~= root and at and at ~= root do path = at.Name .. "/" .. path at = at.Parent end
	if d == root then path = "." end
	table.insert(out, path .. "=" .. #d.Source)
end
return table.concat(out, "\\n")"""


def on_disk(tree):
    sizes = {}
    for file in (ROOT / tree).rglob("*.lua*"):
        name = re.sub(r"(\.client|\.server)?\.luau?$", "", file.name)
        path = file.relative_to(ROOT / tree).parent / name
        if name == "init":
            path = path.parent
        # "." is the tree's own root: the place's entry script.
        sizes[str(path)] = len(file.read_bytes())
    return sizes


def main():
    wrong = []
    changing = subprocess.run(["find", "src", "blink", "-type", "f", "-mmin", "-0.5"], cwd=ROOT, capture_output=True, text=True)
    if changing.stdout.strip():
        wrong.append("changed in the last half minute: " + changing.stdout.split()[0])
    studio = Studio(PLACES["game"])
    if studio.mode() != "Edit":
        sys.exit("a playtest is running")
    rest = studio.luau('return game.ServerStorage.StudioMap.Value .. #game.StarterPlayer.StarterPlayerScripts:GetChildren()')
    if rest != "FossilDig5":
        wrong.append(f"map and scripts at rest: {rest}, not FossilDig5")
    for tree, root in TREES.items():
        there = dict(line.rsplit("=", 1) for line in studio.luau(SIZES % root).splitlines())
        here = on_disk(tree)
        wrong += [f"{tree}/{p}" for p in here if there.get(p) != str(here[p])]
        wrong += [f"{tree}/{p}: in Studio alone" for p in there if p not in here]
    if wrong:
        sys.exit("not ready:\n  " + "\n  ".join(wrong[:20]))
    print(studio.call("save_place")[:105])


if __name__ == "__main__":
    main()
