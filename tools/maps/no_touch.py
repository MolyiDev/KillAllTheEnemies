#!/usr/bin/env python3
"""Turns CanTouch off on every part of the Lobby's and the AFK world's map, and saves the place: nothing in the game listens
for a touch, and each part left on is one more the physics looks at round a moving body. Run again after new pieces come in.
A Game map needs none of it: arenaMap does the same as it places one.

    python3 tools/maps/no_touch.py [lobby] [afk]      (those not open in Studio are left out)"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from studio_mcp import PLACES, Studio  # noqa: E402

OFF = """local count = 0
for _, part in workspace:GetDescendants() do
	if part:IsA("BasePart") and part.CanTouch and part ~= workspace.Terrain then
		part.CanTouch = false
		count += 1
	end
end
return count"""

for name in sys.argv[1:] or ["lobby", "afk"]:
    try:
        studio = Studio(PLACES[name], wait=5)
    except SystemExit:
        print(f"{name}: not open, left out")
        continue
    if studio.mode() != "Edit":
        print(f"{name}: a playtest is running, left out")
        continue
    print(f"{name}: {studio.luau(OFF, 'Edit')} parts turned off; {str(studio.call('save_place'))[:60]}")
