"""Puts the AFK world's invisible walls (layout.py's walls()) into its Studio in Edit, in place of the ones there, and
touches nothing else, from the repo's root; then the check, then save_place:

    python3 tools/afk/blockers.py && python3 tools/lobby/escape.py afk && python3 tools/lobby/escape.py afk --climb"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from layout import walls
from studio_mcp import PLACES, Studio

CODE = """
local world = workspace.Lobby.Map.AfkWorld
local old = world.Blockers
for _, child in old:GetChildren() do
	if child.Name ~= "Blocker" then error("not a wall of ours in Blockers: " .. child.Name) end
end
local folder = Instance.new("Folder")
folder.Name = "Blockers"
for _, wall in { %s } do
	local low, high = Vector3.new(wall[1], wall[2], wall[3]), Vector3.new(wall[4], wall[5], wall[6])
	local part = Instance.new("Part")
	part.Name = "Blocker"
	part.Anchored = true
	part.Transparency = 1
	part.CastShadow = false
	part.CanTouch = false
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = high - low
	part.Position = (low + high) / 2
	part.Parent = folder
end
old:Destroy()
folder.Parent = world
return #folder:GetChildren()
"""


def main():
    studio = Studio(PLACES["afk"])
    if studio.mode() != "Edit":
        raise SystemExit("stop the playtest first: walls go in in Edit")
    rows = ", ".join("{ %s }" % ", ".join(f"{value:g}" for value in (*low, *high)) for low, high in walls())
    print(studio.luau(CODE % rows), "walls")
    studio.close()


if __name__ == "__main__":
    main()
