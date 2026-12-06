"""Builds the AFK world's map in its Studio from tools/afk/layout.py's AfkWorld.luau: a fresh copy of the lobby's map
(ServerStorage.AfkWorldSource, which the dump was taken from) with the layout's edits, swapped in for Workspace.Lobby.
From the repo root, the place in Edit:

    python3 tools/afk/build_layouts.py research/afk"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio_mcp import PLACES, Studio

SOURCE = "game:GetService('ServerStorage'):FindFirstChild('AfkWorldSource')"
SWAP = """
local made = ...
local old = workspace:FindFirstChild("Lobby")
if old then old:Destroy() end
made.Name = "Lobby"
made.Parent = workspace
return true"""


def main(argv):
    if not argv:
        raise SystemExit(__doc__)
    studio = Studio(PLACES["afk"])
    if studio.mode() != "Edit":
        raise SystemExit("stop the playtest first: the map is built in Edit")
    code = open(os.path.join(argv[0], "AfkWorld.luau")).read()
    code = code.replace("local source = ...", f"local source = {SOURCE}\nassert(source, 'no AfkWorldSource in ServerStorage')")
    code = code.replace("return clone", SWAP.replace("local made = ...", "local made = clone"))
    studio.luau(code)
    print("built the AFK world into Workspace.Lobby")
    studio.close()


if __name__ == "__main__":
    main(sys.argv[1:])
