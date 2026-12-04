"""Stands the lobby's shooting range's biters (RangeCore.BITERS) just past the counter, one between each two booths'
lanes, so a player walks up to the counter beside one to have it strike at them (RangeTricksService):
    python3 tools/lobby/range_biters.py            # build them in the Lobby place open in Studio
    python3 tools/lobby/range_biters.py --check    # only print the layout
Each is a copy of Target7 (a dummy that does not sway) under Range.Targets, named on from the hordes
(tools/lobby/range_hordes.py, Target13 to Target33): RangeCore names a dummy by the number in its name, and BITERS
lists these names. Running it again replaces the copies it made. Run it with no playtest going (an edit made during
one is lost), then save the place."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import Studio, lua_string

LOBBY_PLACE_ID = 105859632802526
TEMPLATE = "Target7"
# The counter's far face is at x = 57.4 (its top 57.7: tools/lobby/range.py's COUNTER_X + 2.5); a stand is 3 along the
# hall, so its middle at 60 leaves it 0.8 clear, and a player leaning on the counter stands about 5.3 from its feet
# (RangeCore.BITE.REACH 6.5). The booths' lanes are at z -35.5, -20.5, -5.5 and 9.5 (RangeCore.BOOTHS): a biter halfway
# between two is 7.5 to the side of each, 13.7 from a player at a booth, out of its reach.
X = 60.0
SPOTS = (("Target34", -28.0), ("Target35", -13.0), ("Target36", 2.0))

BUILD = """
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local SPOTS = HttpService:JSONDecode(%s)
local targets = workspace:FindFirstChild("Lobby")
targets = targets and targets:FindFirstChild("Map")
targets = targets and targets:FindFirstChild("Range")
targets = targets and targets:FindFirstChild("Targets")
if not targets then return { error = "no Workspace.Lobby.Map.Range.Targets: wrong place?" } end
local template = targets:FindFirstChild(%s)
if not template then return { error = "no template dummy" } end

local recording = ChangeHistoryService:TryBeginRecording("Range biters")
local removed = 0
for _, spot in SPOTS do
	local old = targets:FindFirstChild(spot.name)
	if old then
		old:Destroy()
		removed += 1
	end
end
local pivot = template:GetPivot()
for _, spot in SPOTS do
	local copy = template:Clone()
	copy.Name = spot.name
	copy:PivotTo(CFrame.new(spot.x, pivot.Y, spot.z) * pivot.Rotation)
	copy.Parent = targets
end
if recording then ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit) end
return { made = #SPOTS, replaced = removed }
"""


def main():
    spots = [{"name": name, "x": X, "z": z} for name, z in SPOTS]
    for spot in spots:
        print(f'{spot["name"]:9} x {spot["x"]:7.2f} z {spot["z"]:7.2f}')
    if "--check" in sys.argv:
        return

    studio = Studio(LOBBY_PLACE_ID)
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running: stop it first")
    # The space keeps the list's closing bracket off the long string's: "]]]" would close it one early.
    print(studio.luau(BUILD % (lua_string(json.dumps(spots) + " "), lua_string(TEMPLATE)), "Edit"))
    studio.close()


if __name__ == "__main__":
    main()
