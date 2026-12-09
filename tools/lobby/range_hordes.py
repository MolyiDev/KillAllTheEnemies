"""Stands two little hordes of dummies at the back of the lobby's shooting range, one on the left and one on the right,
so a weapon made for crowds (the Spatula's bowling, a blast, a chain) has one to try on, and between them, where a
third horde stood, one tough dummy (RangeCore's TOUGH: a debuff is seen working on it):
    python3 tools/lobby/range_hordes.py [lobby|afk]  # build them in that place open in Studio (the lobby by default)
    python3 tools/lobby/range_hordes.py --check      # only print the layout and its overlap check
Each is a copy of Target7 (a dummy that does not sway) under Range.Targets, named on from the hand-placed twelve
(Target13 up): RangeCore names a dummy by the number in its name. The middle horde keeps its numbers (Target20-26) in
the layout so the right one keeps its own and its jitter, and is taken out; the tough one is Target37, past the biters.
Running it again replaces the copies it made. Run it with no playtest going (an edit made during one is lost), then
save the place."""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import PLACES, Studio, lua_string

TEMPLATE = "Target7"
FIRST_NUMBER = 13
# The shooter faces +X down the hall (RangeCore.BOOTHS), so their left is -Z. The berm's face is at x = 192 and the
# hall's side walls at z -58 and 32; the plaza's axis (z = -13) is the middle.
HORDES = ((180, -43), (180, -13), (180, 17))
# The hordes laid out but not built (by place in HORDES): the middle one, where the tough dummy stands instead.
SKIPPED = (1,)
TOUGH = {"name": "Target37", "x": 180, "z": -13, "yaw": 0}
# A horde: two in front, three in the middle row, two behind, each row staggered off the next (x along the hall).
SPOTS = ((-5, -2.75), (-5, 2.75), (0, -5.5), (0, 0), (0, 5.5), (5, -2.75), (5, 2.75))
JITTER_STUDS = 0.6
JITTER_YAW_DEG = 15
# A stand's footprint along the firing line (x) and across the hall (z): the Stand part is 4 by 3, turned so its 4 is
# across. And the gap kept between any two.
STAND = (3, 4)
GAP = 0.5
SEED = 7

BUILD = """
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local SPOTS = HttpService:JSONDecode(%s)
local GONE = HttpService:JSONDecode(%s)
local targets = workspace:FindFirstChild("Lobby")
targets = targets and targets:FindFirstChild("Map")
targets = targets and targets:FindFirstChild("Range")
targets = targets and targets:FindFirstChild("Targets")
if not targets then return { error = "no Workspace.Lobby.Map.Range.Targets: wrong place?" } end
local template = targets:FindFirstChild(%s)
if not template then return { error = "no template dummy" } end

local recording = ChangeHistoryService:TryBeginRecording("Range hordes")
local removed = 0
for _, list in { SPOTS, GONE } do
	for _, spot in list do
		local old = targets:FindFirstChild(spot.name)
		if old then
			old:Destroy()
			removed += 1
		end
	end
end
local rotation = template:GetPivot().Rotation
local height = template:GetPivot().Y
for _, spot in SPOTS do
	local copy = template:Clone()
	copy.Name = spot.name
	copy:PivotTo(CFrame.new(spot.x, height, spot.z) * CFrame.Angles(0, math.rad(spot.yaw), 0) * rotation)
	copy.Parent = targets
end
if recording then ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit) end
return { made = #SPOTS, replaced = removed }
"""


def layout():
    """The spots built and the spots taken out (the skipped hordes')."""
    rng = random.Random(SEED)
    spots, gone = [], []
    number = FIRST_NUMBER
    for horde, (cx, cz) in enumerate(HORDES):
        for dx, dz in SPOTS:
            (gone if horde in SKIPPED else spots).append({
                "name": f"Target{number}",
                "x": round(cx + dx + rng.uniform(-JITTER_STUDS, JITTER_STUDS), 2),
                "z": round(cz + dz + rng.uniform(-JITTER_STUDS, JITTER_STUDS), 2),
                "yaw": round(rng.uniform(-JITTER_YAW_DEG, JITTER_YAW_DEG), 1),
            })
            number += 1
    spots.append(dict(TOUGH))
    return spots, gone


def corners(spot):
    yaw = math.radians(spot["yaw"])
    c, s = math.cos(yaw), math.sin(yaw)
    hx, hz = STAND[0] / 2 + GAP / 2, STAND[1] / 2 + GAP / 2
    return [(spot["x"] + px * c + pz * s, spot["z"] - px * s + pz * c) for px, pz in
            ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz))]


def separated(a, b):
    # Two convex footprints are apart when one of their edges' normals separates them.
    for poly in (a, b):
        for i in range(4):
            (x1, z1), (x2, z2) = poly[i], poly[(i + 1) % 4]
            nx, nz = z2 - z1, x1 - x2
            pa = [nx * x + nz * z for x, z in a]
            pb = [nx * x + nz * z for x, z in b]
            if max(pa) < min(pb) or max(pb) < min(pa):
                return True
    return False


def main():
    spots, gone = layout()
    feet = [corners(spot) for spot in spots]
    overlaps = [(spots[i]["name"], spots[j]["name"]) for i in range(len(spots)) for j in range(i + 1, len(spots))
                if not separated(feet[i], feet[j])]
    for spot in spots:
        print(f'{spot["name"]:9} x {spot["x"]:7.2f} z {spot["z"]:7.2f} yaw {spot["yaw"]:5.1f}')
    print(f"stands closer than {GAP}: {len(overlaps)} {overlaps}")
    if overlaps or "--check" in sys.argv:
        return

    place = next((arg for arg in sys.argv[1:] if not arg.startswith("--")), "lobby")
    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running: stop it first")
    # The space keeps the list's closing bracket off the long string's: "]]]" would close it one early.
    code = BUILD % (lua_string(json.dumps(spots) + " "), lua_string(json.dumps(gone) + " "), lua_string(TEMPLATE))
    print(studio.luau(code, "Edit"))
    studio.close()


if __name__ == "__main__":
    main()
