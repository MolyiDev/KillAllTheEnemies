"""Puts the generated leaderboards (tools/lobby/leaderboards.py's JSON) into the Lobby place open in Studio, through
Studio's MCP server (tools/studio_mcp.py):
    python3 tools/lobby/leaderboards.py /tmp/boards.json && python3 tools/lobby/leaderboards_push.py /tmp/boards.json
The new Boards model is built beside the old one under Workspace.Lobby.Map.Buildings.LEADERBOARDS, and only when every
instance was made are the old boards (Boards, and the room's first blank panels, `leaderboards`) and the two benches
the plinths stand in place of deleted, with the back corners' plants and ceiling lamps, the circle under the middle
plinth set to the donations' gold, and the new one named, all one undo step. Run it with no playtest going (an
edit made during one is lost), then save the place."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import Studio, lua_string

LOBBY_PLACE_ID = 105859632802526
BUILDING = "Workspace.Lobby.Map.Buildings.LEADERBOARDS"
# The donations board's gold (leaderboards.py's ACCENT), for the circle under the donor's plinth.
CIRCLE = "#ffc93c"
ENUMS = {"Material": "Material", "Face": "NormalId", "ModelStreamingMode": "ModelStreamingMode"}
COLORS = ("Color",)
SKIP = ("n", "c", "p")

PUSH = """
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local ITEMS = HttpService:JSONDecode(%s)

local building = game
for _, name in string.split(%s, ".") do
	building = building and building:FindFirstChild(name)
end
if not (building and building:FindFirstChild("Building")) then return { error = "no LEADERBOARDS building: wrong place?" } end

local function decode(kind, value, enum)
	if kind == "CFrame" then return CFrame.new(table.unpack(value)) end
	if kind == "Vector3" then return Vector3.new(table.unpack(value)) end
	if kind == "Color3" then return Color3.new(table.unpack(value)) end
	if kind == "EnumItem" then return (Enum :: any)[enum][value] end
	return value
end

local BACK_CORNER_Z, MIDDLE_X, CIRCLE = -78, -68, %s

local recording = ChangeHistoryService:TryBeginRecording("leaderboards_push")
local stale = building:FindFirstChild("Boards_new")
if stale then stale:Destroy() end

local made, roots, failed = {}, {}, {}
for index, item in ITEMS do
	local ok, err = pcall(function()
		local instance = Instance.new(item.c)
		instance.Name = item.name
		for _, prop in item.props do
			local set, why = pcall(function()
				(instance :: any)[prop[1]] = decode(prop[2], prop[3], prop[4])
			end)
			if not set then table.insert(failed, item.name .. "." .. prop[1] .. ": " .. tostring(why)) end
		end
		if item.parent == 0 then
			table.insert(roots, instance)
		else
			instance.Parent = made[item.parent]
		end
		made[index] = instance
	end)
	if not ok then table.insert(failed, item.name .. ": " .. tostring(err)) end
end
for _, root in roots do
	root.Parent = building
end

local removed = 0
if #failed == 0 then
	for _, name in { "Boards", "leaderboards" } do
		local old = building:FindFirstChild(name)
		if old then
			old:Destroy()
			removed += 1
		end
	end
	-- The benches the plinths stand in place of, and the back corners' plants, which the side boards now reach.
	local extra = building:FindFirstChild("extra")
	for _, child in if extra then extra:GetChildren() else {} do
		local isBackPlant = child.Name == "plantbed2" and child:IsA("Model") and child:GetPivot().Position.Z < BACK_CORNER_Z
		if child.Name == "bench" or isBackPlant then
			child:Destroy()
			removed += 1
		end
	end
	-- The ceiling lamps of the back corners: they glowed over the side boards' title bands.
	local lamps = building.Building:FindFirstChild("Lamps")
	for _, lamp in if lamps then lamps:GetChildren() else {} do
		if lamp.Name ~= "lamp" or not lamp:IsA("Model") then continue end
		local at = lamp:GetPivot().Position
		if at.Z < BACK_CORNER_Z and math.abs(at.X - MIDDLE_X) > 10 then
			lamp:Destroy()
			removed += 1
		end
	end
	-- The circle under the middle plinth, the old place's neon mesh, in the donor's gold.
	local base = building.Building:FindFirstChild("Base")
	local mid = base and base:FindFirstChild("mid")
	local circle = mid and mid:FindFirstChild("Cube.001")
	if circle and circle:IsA("BasePart") then circle.Color = Color3.fromHex(CIRCLE) end
	local new = building:FindFirstChild("Boards_new")
	if new then new.Name = "Boards" end
end
if recording then ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit) end
return { made = #ITEMS - #failed, failed = #failed, removed = removed, first = { failed[1], failed[2], failed[3] } }
"""


def typed(key, value):
    if key == "cf":
        return ["CFrame", "CFrame", value]
    if key == "s":
        return ["Size", "Vector3", value]
    if key in COLORS:
        return [key, "Color3", value]
    if key in ENUMS:
        return [key, "EnumItem", value, ENUMS[key]]
    return [key, "primitive", value]


def main():
    entries = json.load(open(sys.argv[1]))
    studio = Studio(LOBBY_PLACE_ID)
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running: stop it first")

    items = []
    for entry in entries:
        # Size before CFrame, and both before the rest, as a part is authored.
        keys = sorted((k for k in entry if k not in SKIP), key=lambda k: (k != "s", k != "cf", k))
        items.append({
            "c": entry["c"], "name": entry["n"] + ("_new" if entry["p"] == 0 else ""), "parent": entry["p"],
            "props": [typed(key, entry[key]) for key in keys],
        })

    result = studio.luau(PUSH % (lua_string(json.dumps(items)), json.dumps(BUILDING), json.dumps(CIRCLE)))
    studio.close()
    if result.get("error"):
        raise SystemExit(result["error"])
    for line in result.get("first") or []:
        print("failed:", line)
    if result["failed"]:
        raise SystemExit(f"{result['failed']} failures: nothing removed, {BUILDING}.Boards_new holds what was made")
    print(f"pushed {result['made']} instances, removed {result['removed']} old pieces; save the place")


main()
