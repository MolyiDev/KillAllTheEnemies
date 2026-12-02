"""Puts the generated shooting range (tools/lobby/range.py's JSON) into the Lobby place open in Studio, through
Studio's MCP server (tools/studio_mcp.py):
    python3 tools/lobby/range.py /tmp/range.json && python3 tools/lobby/range_push.py /tmp/range.json
The new Hall and Door are built beside the old ones under Workspace.Lobby.Map.Range, and only when every instance
was made are the old ones deleted and the new ones given their names, all one undo step. Range.Targets is never
touched. Run it with no playtest going (an edit made during one is lost), then save the place."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import Studio, lua_string

LOBBY_PLACE_ID = 105859632802526
RANGE = "Workspace.Lobby.Map.Range"
ENUMS = {
    "Material": "Material", "Shape": "PartType", "Face": "NormalId", "MeshType": "MeshType", "Font": "Font",
    "SizingMode": "SurfaceGuiSizingMode",
}
COLORS = ("Color", "TextColor3")
SKIP = ("n", "c", "p")

PUSH = """
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local ITEMS = HttpService:JSONDecode(%s)

local range = game
for _, name in string.split(%s, ".") do
	range = range and range:FindFirstChild(name)
end
if not (range and range:FindFirstChild("Targets")) then return { error = "no Range.Targets: wrong place?" } end

local function decode(kind, value, enum)
	if kind == "CFrame" then return CFrame.new(table.unpack(value)) end
	if kind == "Vector3" then return Vector3.new(table.unpack(value)) end
	if kind == "Color3" then return Color3.new(table.unpack(value)) end
	if kind == "UDim2" then return UDim2.new(table.unpack(value)) end
	if kind == "EnumItem" then return (Enum :: any)[enum][value] end
	return value
end

local recording = ChangeHistoryService:TryBeginRecording("range_push")
for _, stale in { "Hall_new", "Door_new" } do
	local old = range:FindFirstChild(stale)
	if old then old:Destroy() end
end

-- Built outside the DataModel, each root parented once at the end: inserting is what costs.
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
	root.Parent = range
end

if #failed == 0 then
	for _, name in { "Hall", "Door" } do
		local old = range:FindFirstChild(name)
		if old then old:Destroy() end
		local new = range:FindFirstChild(name .. "_new")
		if new then new.Name = name end
	end
end
if recording then ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit) end
return { made = #ITEMS - #failed, failed = #failed, first = { failed[1], failed[2], failed[3], failed[4], failed[5] } }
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
    if isinstance(value, list):
        return [key, "UDim2" if len(value) == 4 else "Vector3", value]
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

    result = studio.luau(PUSH % (lua_string(json.dumps(items)), json.dumps(RANGE)))
    studio.close()
    if result.get("error"):
        raise SystemExit(result["error"])
    for line in result.get("first") or []:
        print("failed:", line)
    if result["failed"]:
        raise SystemExit(f"{result['failed']} failures: the old range is left in place, {RANGE}.Hall_new holds what was made")
    print(f"pushed {result['made']} instances; save the place")


main()
