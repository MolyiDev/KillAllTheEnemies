"""Puts the generated theatre (tools/lobby/theatre.py's JSON) into the Lobby place open in Studio, through Studio's
MCP server (tools/studio_mcp.py):
    python3 tools/lobby/theatre.py /tmp/theatre.json && python3 tools/lobby/theatre_push.py /tmp/theatre.json
The new Theatre model is built beside the old one under Workspace.Lobby.Map.Buildings.SHOP, and only when every
instance was made are the old Theatre, the room's counter, the dressing standing behind the case's glass (its
benches and planters, past z GLASS_Z), the room's back wall and its ceiling lamps over the stage deleted and the new one named, all one undo step. Run it with no playtest going
(an edit made during one is lost), then save the place."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import Studio, lua_string

LOBBY_PLACE_ID = 105859632802526
BUILDING = "Workspace.Lobby.Map.Buildings.SHOP"
GLASS_Z = 35.6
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
if not (building and building:FindFirstChild("Building")) then return { error = "no SHOP building: wrong place?" } end

local function decode(kind, value, enum)
	if kind == "CFrame" then return CFrame.new(table.unpack(value)) end
	if kind == "Vector3" then return Vector3.new(table.unpack(value)) end
	if kind == "Color3" then return Color3.new(table.unpack(value)) end
	if kind == "EnumItem" then return (Enum :: any)[enum][value] end
	return value
end

local recording = ChangeHistoryService:TryBeginRecording("theatre_push")
local stale = building:FindFirstChild("Theatre_new")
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
	for _, name in { "Theatre", "counter" } do
		local old = building:FindFirstChild(name)
		if old then
			old:Destroy()
			removed += 1
		end
	end
	local extra = building:FindFirstChild("extra")
	for _, child in if extra then extra:GetChildren() else {} do
		local frame = if child:IsA("Model") then child:GetBoundingBox() elseif child:IsA("BasePart") then child.CFrame else nil
		if frame and frame.Position.Z > %s then
			child:Destroy()
			removed += 1
		end
	end
	-- The room's back wall (the case runs on past it) and its ceiling lamps over the stage.
	local shell = building:FindFirstChild("Building")
	for _, child in if shell then shell:GetChildren() else {} do
		local isBackWall = child.Name == "wall" and child:IsA("Model") and child:GetBoundingBox().Position.Z > 57
		if isBackWall then
			child:Destroy()
			removed += 1
		end
	end
	local lamps = if shell then shell:FindFirstChild("Lamps") else nil
	for _, child in if lamps then lamps:GetChildren() else {} do
		local frame = if child:IsA("Model") then child:GetBoundingBox() elseif child:IsA("BasePart") then child.CFrame else nil
		if frame and frame.Position.Z > %s then
			child:Destroy()
			removed += 1
		end
	end
	local new = building:FindFirstChild("Theatre_new")
	if new then new.Name = "Theatre" end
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

    result = studio.luau(PUSH % (lua_string(json.dumps(items)), json.dumps(BUILDING), GLASS_Z, GLASS_Z))
    studio.close()
    if result.get("error"):
        raise SystemExit(result["error"])
    for line in result.get("first") or []:
        print("failed:", line)
    if result["failed"]:
        raise SystemExit(f"{result['failed']} failures: nothing removed, {BUILDING}.Theatre_new holds what was made")
    print(f"pushed {result['made']} instances, removed {result['removed']} old pieces; save the place")


main()
