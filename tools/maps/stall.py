"""Writes the trader robot's stall back from the Game place's Studio into tools/maps/dress/<Map>.stall.json, after the
user has moved its pieces in ServerStorage.Maps.<Map>.Stall by hand: tools/maps/import.py replaces the map whole, so a
move kept only in Studio would be lost on the next import. The dress then places them there and cuts the chest's hole
at ChestHole's pivot again (snapped to the ground's 4-stud cells: run the import after a move of ChestHole).

    python3 tools/maps/stall.py <Map>          prints what changed and writes the file
    python3 tools/maps/stall.py <Map> --dry    prints only"""
import json
import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from studio_mcp import PLACES, Studio  # noqa: E402


def main(argv):
    if not argv or argv[0].startswith("-"):
        raise SystemExit(__doc__)
    name = argv[0]
    path = os.path.join(ROOT, "tools", "maps", "dress", f"{name}.stall.json")
    with open(path) as handle:
        layout = json.load(handle)
    studio = Studio(PLACES["game"])
    found = studio.luau(f"""
local map = game:GetService("ServerStorage").Maps:FindFirstChild("{name}")
local stall = map and map:FindFirstChild("Stall")
if not stall then return {{}} end
local out = {{}}
for _, piece in stall:GetChildren() do
	local pivot = if piece:IsA("PVInstance") then piece:GetPivot() else nil
	if not pivot then continue end
	local look = pivot.LookVector
	out[piece.Name] = {{ at = {{ pivot.X, pivot.Y, pivot.Z }}, look = {{ look.X, look.Z }} }}
end
return out""")
    studio.close()
    if not found:
        raise SystemExit(f"no ServerStorage.Maps.{name}.Stall in the Game place's Studio")
    changed = 0
    for piece, place in sorted(found.items()):
        # CFrame.Angles(0, yaw, 0) looks along (-sin yaw, 0, -cos yaw).
        yaw = round(math.degrees(math.atan2(-place["look"][0], -place["look"][1])), 2)
        new = {"at": [round(v, 3) for v in place["at"]], "yaw": yaw}
        old = layout["pieces"].get(piece)
        if old == new:
            continue
        changed += 1
        print(f"  {piece}: {old} -> {new}")
        layout["pieces"][piece] = new
    if not changed:
        print("nothing moved")
        return
    if "--dry" in argv:
        print("not written (--dry)")
        return
    with open(path, "w") as handle:
        json.dump(layout, handle, indent=1)
        handle.write("\n")
    print(f"wrote {os.path.relpath(path, ROOT)}: {changed} moved")


if __name__ == "__main__":
    main(sys.argv[1:])
