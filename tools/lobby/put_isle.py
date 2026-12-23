#!/usr/bin/env python3
"""The planet's uploaded pictures (the dig's island: Assets/models/Lobby/Planet/isle.py) onto what a place already holds,
its meshes left as they are:

    lobby, afk   Workspace.Planet's ground and sky; and in the lobby, which alone has it, Models.MissionLight's four
                 lights and the mission map's own MapGlobe and MapClouds (made from the planet's own parts)
    game         ReplicatedStorage.Models.Planet and PlanetSpread's shells

    python3 tools/lobby/put_isle.py <lobby|afk|game>      (from the repo root, that place open in Studio, in Edit)

Reads it back and saves the place; not saved when a picture is missing or a part is not sampled Pixelated."""
import json
import sys

sys.path.insert(0, "tools")
from studio_mcp import PLACES, Studio  # noqa: E402

PLANET = json.load(open("Assets/models/Lobby/Planet/planet_ids.json"))
SPREAD = json.load(open("Assets/models/Station/spread/spread_ids.json"))
LIGHT = json.load(open("Assets/ui/missionmap/game/asset_ids.json"))
PUT = """
local HttpService = game:GetService("HttpService")
local ids = HttpService:JSONDecode([=[@IDS@]=])
local models = game:GetService("ReplicatedStorage"):FindFirstChild("Models")
local set, wrong = {}, {}
local function look(part, color, mask)
	local surface = part and part:FindFirstChildOfClass("SurfaceAppearance")
	if not surface then
		table.insert(wrong, if part then part:GetFullName() else `missing for {color}`)
		return
	end
	surface.ColorMapContent = Content.fromUri(`rbxassetid://{color}`)
	if mask then surface.EmissiveMaskContent = Content.fromUri(`rbxassetid://{mask}`) end
	if surface.ResampleMode ~= Enum.ResamplerMode.Pixelated or surface.ColorMapContent.Uri ~= `rbxassetid://{color}` then
		table.insert(wrong, part:GetFullName())
	end
	table.insert(set, part.Name)
end
local isGame = game.PlaceId == @GAME@
local planet = if isGame then models.Planet else workspace.Planet
look(planet:FindFirstChild("Globe"), ids.color)
look(planet:FindFirstChild("Clouds"), ids.clouds)
if isGame then
	for step, id in ids.spread do look(models.PlanetSpread:FindFirstChild(step), id) end
else
	local kept = models and models:FindFirstChild("MissionLight")
	if kept then
		for level = 1, 4 do look(kept:FindFirstChild(`Light{level}`), ids.light[level], ids.glow[level]) end
		for name, id in { Globe = ids.map_color, Clouds = ids.map_clouds } do
			local old = kept:FindFirstChild(`Map{name}`)
			if old then old:Destroy() end
			local part = planet[name]:Clone()
			part.Name = `Map{name}`
			part.CFrame = CFrame.identity
			part.Parent = kept
			look(part, id)
		end
	elseif game.PlaceId == @LOBBY@ then
		table.insert(wrong, "no Models.MissionLight")
	end
end
return { place = game.PlaceId, set = #set, wrong = wrong }
"""


def main(place):
    ids = {name: PLANET[name]["image"] for name in ("color", "clouds", "map_color", "map_clouds")}
    ids["spread"] = {step: row["image"] for step, row in SPREAD.items()}
    assert len(ids["spread"]) == 18, "a shell is not uploaded"
    ids["light"] = [LIGHT[f"Light{n}"]["image"] for n in range(1, 5)]
    ids["glow"] = [LIGHT[f"Glow{n}"]["image"] for n in range(1, 5)]
    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        studio.close()
        raise SystemExit(f"{place} is in a playtest: not touched")
    code = PUT.replace("@IDS@", json.dumps(ids))
    for name in ("game", "lobby"):
        code = code.replace(f"@{name.upper()}@", str(PLACES[name]))
    back = studio.luau(code)
    print(json.dumps(back))
    if back["wrong"]:
        studio.close()
        raise SystemExit("NOT SAVED")
    print(studio.call("save_place"))
    studio.close()


main(sys.argv[1])
