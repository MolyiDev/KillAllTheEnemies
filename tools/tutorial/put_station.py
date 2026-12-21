#!/usr/bin/env python3
"""Puts the tutorial's station (station.luau's model) into the Game place's Studio. From the repo root, in Edit:

    lune run tools/tutorial/station.luau Assets/models/Station/Station.rbxm
    python3 tools/tutorial/put_station.py           # ReplicatedStorage.Models.Station, .SkyPieces, .StationHeadset,
                                                    # .Planet, .PlanetSpread and .StationClips (the commander's), and
                                                    # saves the place
    python3 tools/tutorial/put_station.py clips     # the commander's clips alone (a pod clip made again), and saves
    python3 tools/tutorial/put_station.py look      # and a copy to look at in the Lobby place, Workspace.StationPreview
    python3 tools/tutorial/put_station.py clear     # the copies taken out of both

The stored one is out of the world: StationController brings it in (the console's `station` plays it in a playtest). The sky's
pieces are the lobby's (Assets/models/Lobby/Sky). The copy has its screens drawn (the
StationController's Screens) and the drop pod on its hatch, stands at LOOK_AT over the lobby, whose light is the scene's (the Game
place's is a day in the desert, its glow a tenth of it), and the Edit camera is put at its desk.
Team Create saves whatever is in the place, the copy too: `clear` it before a publish."""
import base64
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from studio_copy import BASE64, SLICE  # noqa: E402
from studio_mcp import PLACES, Studio  # noqa: E402

LOOK_AT = "Vector3.new(0, 1200, 0)"
STORE = """
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__station)
shared.__station = nil
local models = game:GetService("ReplicatedStorage").Models
local old = models:FindFirstChild("Station")
if old then old:Destroy() end
local station = made[1]
station.Parent = models
local counts = { Part = 0, Texture = 0, loose = 0, local_files = 0 }
for _, item in station:GetDescendants() do
	if item:IsA("BasePart") then
		counts.Part += 1
		if not item.Anchored or item.CanCollide or item.CanTouch or item.CanQuery then counts.loose += 1 end
	elseif item:IsA("Texture") then
		counts.Texture += 1
		if string.match(item.Texture, "^file") then counts.local_files += 1 end
	end
end
return counts"""
LOOK = """
local Screens = (function()
%s
end)()
local old = workspace:FindFirstChild("StationPreview")
if old then old:Destroy() end
local storage = game:GetService("ReplicatedStorage").Models
local copy = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__station)[1]
shared.__station = nil
copy.Name = "StationPreview"
copy:PivotTo(CFrame.new(%s))
local squad = {
	{ Name = "REYES", Role = "SQUAD LEAD", Mark = Color3.fromRGB(255, 200, 60), Rack = 3 },
	{ Name = "KANE", Role = "HEAVY", Mark = Color3.fromRGB(255, 110, 70), Rack = 2 },
	{ Name = "MIRA", Role = "SCOUT", Mark = Color3.fromRGB(90, 230, 255), Rack = 1 },
	{ Name = "DOC", Role = "MEDIC", Mark = Color3.fromRGB(240, 240, 240), Rack = 4 },
}
local vitals = Screens.Vitals(copy.Screen.Face, squad)
Screens.StepVitals(vitals, 1, 1 / 60, function() end)
Screens.Squads(copy.Sides.SquadsFace)
Screens.StepDig(Screens.Dig(copy.Sides.DigFace, squad), 1, 1 / 60)
for _, who in squad do
	Screens.Sign(copy.Racks["Rack" .. who.Rack].Sign, who)
end
Screens.Header(copy.Last.Header)
for name, seed in { WingLeftFace = 1, WingRightFace = 4 } do
	Screens.StepWing(Screens.Wing(copy.Desk[name], seed), 1, Screens.Colors.Cyan, 1)
end
-- The alarm is off.
for _, beacon in copy.Beacons:GetChildren() do
	beacon.Lamp.Material = Enum.Material.SmoothPlastic
	beacon.Lamp.Color = Color3.fromRGB(70, 24, 24)
end
local pod = storage.Events.DropPod:Clone()
pod.Parent = copy
-- Its door is toward -Z (PodCore): back up the lane, at the screen.
pod:PivotTo(copy:GetPivot() * CFrame.new(0, -2.4, 58))
copy.Parent = workspace
local at = copy.Origin.CFrame
workspace.CurrentCamera.CFrame = CFrame.lookAt(at * Vector3.new(-5, 8.5, -9), at * Vector3.new(2, 1, 60))
workspace.CurrentCamera.Focus = at * CFrame.new(0, 2, 20)
game:GetService("Selection"):Set({ copy })
return #copy:GetDescendants()"""


SKY = """
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__station)[1]
shared.__station = nil
assert(made.Name == "SkyPieces", "not the sky's pieces")
local blank = 0
for _, piece in made:GetChildren() do
	if piece:IsA("MeshPart") and (piece.MeshContent.Uri or "") == "" then blank += 1 end
end
if blank > 0 then return { blank = blank } end
local models = game:GetService("ReplicatedStorage").Models
local old = models:FindFirstChild("SkyPieces")
if old then old:Destroy() end
made.Parent = models
return { blank = 0, pieces = #made:GetChildren() }"""
# The commander's headset (Assets/models/Station/CommanderHeadset.rbxm, uploaded) as Models.StationHeadset.
HEADSET = """
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__station)[1]
shared.__station = nil
local blank = 0
for _, piece in made:GetChildren() do
	if piece:IsA("MeshPart") and (piece.MeshContent.Uri or "") == "" then blank += 1 end
end
if blank > 0 then return { blank = blank } end
local models = game:GetService("ReplicatedStorage").Models
local old = models:FindFirstChild("StationHeadset")
if old then old:Destroy() end
made.Name = "StationHeadset"
made.Parent = models
return { blank = 0, parts = #made:GetChildren() }"""
# One of the commander's clips (Assets/animations/Pod/clips) into Models.StationClips, which StationController samples.
CLIP = """
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__station)[1]
shared.__station = nil
assert(made:IsA("KeyframeSequence"), "not a clip")
local models = game:GetService("ReplicatedStorage").Models
local folder = models:FindFirstChild("StationClips")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "StationClips"
	folder.Parent = models
end
local old = folder:FindFirstChild(made.Name)
if old then old:Destroy() end
made.Parent = folder
return #made:GetChildren()"""
CLIPS = ("GetIn", "Launch", "PoseCommand", "Ride", "Impact", "Seat", "GetOut")
# The planet under the station (the lobby's: Assets/models/Lobby/Planet) as Models.Planet, and the crystals' light over it
# (Assets/models/Station/spread) as Models.PlanetSpread, for the fall (StationController's Planet). Pixelated may not
# carry across a model file: it is set here, and every map read back.
PLANET = """
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__station)[1]
shared.__station = nil
local name = "%s"
made.Name = name
local blank, soft, parts = 0, 0, 0
for _, item in made:GetDescendants() do
	if item:IsA("MeshPart") then
		parts += 1
		if (item.MeshContent.Uri or "") == "" then blank += 1 end
		item.Anchored = true
		item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
	elseif item:IsA("SurfaceAppearance") then
		item.ResampleMode = Enum.ResamplerMode.Pixelated
		if (item.ColorMapContent.Uri or "") == "" then blank += 1 end
		if item.ResampleMode ~= Enum.ResamplerMode.Pixelated then soft += 1 end
	end
end
if blank > 0 or soft > 0 then return { blank = blank, soft = soft } end
local models = game:GetService("ReplicatedStorage").Models
local old = models:FindFirstChild(name)
if old then old:Destroy() end
made.Parent = models
return { blank = 0, soft = 0, parts = parts }"""
CLEAR = 'local it = workspace:FindFirstChild("StationPreview")\nif it then it:Destroy() end\nreturn it ~= nil'


def edit(place):
    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        raise SystemExit(f"the {place} place is in a playtest (it may be somebody else's): nothing done there")
    return studio


def send(studio, path="Assets/models/Station/Station.rbxm"):
    data = open(os.path.join(ROOT, path), "rb").read()
    studio.luau(f"shared.__station = buffer.create({len(data)})\nreturn true")
    for offset in range(0, len(data), SLICE):
        text = base64.b64encode(data[offset:offset + SLICE]).decode()
        studio.luau(BASE64 + f'\ndecodeInto("{text}", shared.__station, {offset})\nreturn true')


def put_clips(studio):
    for name in CLIPS:
        send(studio, f"Assets/animations/Pod/clips/{name}.rbxm")
        print(name, studio.luau(CLIP), "keyframes")


def main(argv):
    if argv == ["clear"]:
        for place in ("game", "lobby"):
            studio = edit(place)
            print(place, "copy taken out:", studio.luau(CLEAR))
            studio.close()
        return
    studio = edit("game")
    if argv == ["clips"]:
        put_clips(studio)
        print(studio.call("save_place"))
        studio.close()
        return
    send(studio)
    counts = studio.luau(STORE)
    print(json.dumps(counts))
    if counts["loose"] or counts["local_files"]:
        raise SystemExit("NOT SAVED: a piece is loose, or a stud reads a local file")
    send(studio, "Assets/models/Lobby/Sky/SkyPieces.rbxm")
    sky = studio.luau(SKY)
    print(json.dumps(sky))
    if sky["blank"]:
        raise SystemExit("NOT SAVED: a piece of the sky came in blank")
    send(studio, "Assets/models/Station/CommanderHeadset.rbxm")
    headset = studio.luau(HEADSET)
    print(json.dumps(headset))
    if headset["blank"]:
        raise SystemExit("NOT SAVED: a piece of the headset came in blank")
    for name, path in (("Planet", "Assets/models/Lobby/Planet/planet.rbxm"),
                       ("PlanetSpread", "Assets/models/Station/PlanetSpread.rbxm")):
        send(studio, path)
        made = studio.luau(PLANET % name)
        print(name, json.dumps(made))
        if made["blank"] or made["soft"]:
            raise SystemExit(f"NOT SAVED: a piece of {name} came in blank or not Pixelated")
    put_clips(studio)
    studio.luau(CLEAR)
    print(studio.call("save_place"))
    studio.close()
    if argv == ["look"]:
        studio = edit("lobby")
        send(studio)
        source = open(os.path.join(ROOT, "src/Game/Client/Controllers/StationController/Screens.luau")).read()
        print("the copy:", studio.luau(LOOK % (source, LOOK_AT)), "instances")
        studio.close()


main(sys.argv[1:])
