#!/usr/bin/env python3
"""Puts scripts of the disk into the place file open in a windowless Studio, new modules too, and saves it. For an update that
brings a new script to a published file: tools/patch_place.py only rewrites the ones it has. Whole files, so what they hold
beside your change goes along: look at `git diff` first.

    flatpak run org.vinegarhq.Vinegar --headless -localPlaceFile 'C:\\users\\...\\copy.rbxl' &      (~18 s, one place a Studio)
    python3 tools/place_scripts.py lobby src/Global/Client/UI/Breath.luau src/Global/Client/UI/Kept.luau
"""
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from patch_place import OWN, ROOT, SHARED  # noqa: E402
from studio_mcp import Studio  # noqa: E402


def where(place, path):
    """The instance path of a source file, as the project files map it."""
    own = "Game" if place == "game" else "Lobby"
    trees = {**SHARED, **{f"src/{own}/{part}": tree for part, tree in OWN.items()}}
    for folder, tree in trees.items():
        if path.startswith(folder + "/"):
            names = path[len(folder) + 1:].removesuffix(".luau").split("/")
            if names[-1] == "init":
                names.pop()
            if names[-1].endswith((".client", ".server")):
                raise SystemExit(f"{path}: an entry script is not for this tool")
            return tree.split(".") + names
    raise SystemExit(f"{path}: not in {place}")


def open_file():
    """The Studio with a file open (it has no place id), once its tree is in."""
    for _ in range(20):
        try:
            studio = Studio(None, wait=4)
            if str(studio.luau('return workspace:FindFirstChild("Lobby") ~= nil or #game.ServerScriptService:GetChildren() > 0', "Edit")).lower() == "true":
                return studio
        except (SystemExit, Exception):  # noqa: BLE001
            time.sleep(1.5)
    raise SystemExit("no Studio with a file open")


def main():
    place, files = sys.argv[1], sys.argv[2:]
    studio = open_file()
    for path in files:
        names = where(place, path)
        source = (ROOT / path).read_text()
        fence = "=" * 6
        assert f"]{fence}]" not in source
        steps = "".join(f' at = at:FindFirstChild("{name}") or error("no {name}")' for name in names[1:-1])
        print(path, studio.luau(f'''local at: any = game:GetService("{names[0]}"){steps}
local script = at:FindFirstChild("{names[-1]}") local isNew = not script
if not script then script = Instance.new("ModuleScript") script.Name = "{names[-1]}" script.Parent = at end
script.Source = string.sub([{fence}[
{source}]{fence}], 1)
return if isNew then "new" else "rewritten"''', "Edit"))
    print(str(studio.call("save_place"))[:70])


if __name__ == "__main__":
    main()
