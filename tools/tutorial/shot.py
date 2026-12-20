"""A frame of the running playtest drawn offline, for when Studio has no window to capture (a headless Studio draws its
UI only): what the client has in its Workspace, pulled out as a model file and rendered from the client's own camera.

    python3 tools/tutorial/shot.py <out folder> <name> [eye x,y,z look x,y,z fov]

Writes <out folder>/<name>.png and prints the camera. The map is pulled once (<out folder>/base.rbxm: delete it after a
change to the map), the scene each time (<name>.rbxm, kept): with a camera given, that scene is drawn again from it
with nothing pulled, to try another eye on the same moment. Hold the scene first (StationController.Hold) or it is a
frame of whatever went by. Skinned bodies (the crowd, a boss) come out in their rest pose where their model stands;
particles and the screen's own pictures are not drawn; the light is the place's own, without a scene's grade."""
import base64
import json
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
sys.path.insert(0, os.path.join(ROOT, "tools", "maps"))
from studio_mcp import PLACES, Studio  # noqa: E402
import render  # noqa: E402

SLICE = 60000
# The map as it stands all match, and what a scene puts in the world.
BASE = 'local arena = workspace:FindFirstChild("Arena")\nlocal kept = { workspace:FindFirstChild("Backdrop") }\nfor _, name in { "Island", "Posts", "Caps" } do\n\ttable.insert(kept, arena and arena:FindFirstChild(name))\nend'
SCENE = """local arena = workspace:FindFirstChild("Arena")
local kept = { arena and arena:FindFirstChild("TutorialField") }
local names = { StationDrop = true, TutorialCannon = true, DropPods = true, PodRider = true, Commander = true, Station = true, MeteorPieces = true, MeteorSlabs = true, OrbitalFx = true, StationSpace = true }
for _, child in workspace:GetChildren() do
	if names[child.Name] or child:FindFirstChild("Commander") then table.insert(kept, child) end
end
-- The crowd is skinned (each rig stands at a home far off, its Root bone carrying it): a plain block where each one is.
local bodies = Instance.new("Folder")
bodies.Name = "ShotBodies"
local enemies = workspace:FindFirstChild("Enemies")
for _, rig in (if enemies then enemies:GetDescendants() else {}) do
	if not rig:IsA("Bone") or rig.Name ~= "Root" then continue end
	local at = rig.TransformedWorldCFrame
	if at.Position.Magnitude > 5000 then continue end
	local block = Instance.new("Part")
	block.Anchored = true
	-- A boss: a block of its mesh's size, its front marked.
	local mesh = rig:FindFirstAncestorWhichIsA("MeshPart")
	local isBig = mesh ~= nil and mesh.Size.Z > 20
	block.Size = if isBig and mesh then mesh.Size else Vector3.new(2, 5, 1.2)
	block.Color = if isBig then Color3.fromRGB(70, 200, 110) else Color3.fromRGB(150, 60, 40)
	block.Transparency = if isBig then 0.35 else 0
	block.Name = if isBig then "Boss" else "Body"
	-- The T-Rex's front is its mesh's +Z, its Root 2.5 behind its middle.
	block.CFrame = if isBig and mesh then at * CFrame.new(0, mesh.Size.Y / 2, 2.5) else at * CFrame.new(0, 2.5, 0)
	if isBig and mesh then
		local nose = Instance.new("Part")
		nose.Anchored = true
		nose.Size = Vector3.new(5, 5, 5)
		nose.Color = Color3.fromRGB(255, 240, 80)
		nose.CFrame = at * CFrame.new(0, 9, mesh.Size.Z / 2)
		nose.Name = "BossHead"
		nose.Parent = bodies
	end
	block.Parent = bodies
end
bodies.Parent = workspace
table.insert(kept, bodies)
task.defer(bodies.Destroy, bodies)
for _, child in workspace:GetChildren() do
	if child:IsA("Model") and child.Name ~= "Arena" and not game:GetService("Players"):GetPlayerFromCharacter(child) and not table.find(kept, child) then table.insert(kept, child) end
end"""
PULL = """
%s
local list = {}
for _, item in kept do
	if item then table.insert(list, item) end
end
shared.__shotPull = game:GetService("SerializationService"):SerializeInstancesAsync(list)
local camera = workspace.CurrentCamera
local at, look = camera.CFrame.Position, camera.CFrame.LookVector
return string.format("%%d|%%.3f,%%.3f,%%.3f|%%.4f,%%.4f,%%.4f|%%.2f", buffer.len(shared.__shotPull), at.X, at.Y, at.Z, look.X, look.Y, look.Z, camera.FieldOfView)
"""
MERGE = """
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
-- Under one root: a part welded to one in another root has nothing to point at once each is written alone.
local root = roblox.Instance.new("Folder")
root.Name = "Shot"
for i = 2, #process.args do
	for _, item in roblox.deserializeModel(fs.readFile(process.args[i])) do
		item.Parent = root
	end
end
fs.writeFile(process.args[1], roblox.serializeModel({ root }))
"""


def pull(studio, what, path):
    head = studio.luau(PULL % what, "Client").split("|")
    length = int(head[0])
    data = b""
    for offset in range(0, length, SLICE):
        data += base64.b64decode(studio.luau(f"""local piece = buffer.create(math.min({SLICE}, buffer.len(shared.__shotPull) - {offset}))
buffer.copy(piece, 0, shared.__shotPull, {offset}, buffer.len(piece))
return buffer.tostring(game:GetService("EncodingService"):Base64Encode(piece))""", "Client"))
    studio.luau("shared.__shotPull = nil", "Client")
    with open(path, "wb") as handle:
        handle.write(data)
    eye = [float(v) for v in head[1].split(",")]
    look = [float(v) for v in head[2].split(",")]
    return {"mode": "lookAt", "eye": eye, "target": [eye[i] + look[i] * 20 for i in range(3)], "fov": float(head[3])}


def main(argv):
    if len(argv) < 2:
        raise SystemExit(__doc__)
    out, name = argv[0], argv[1]
    os.makedirs(out, exist_ok=True)
    base = os.path.join(out, "base.rbxm")
    scene = os.path.join(out, f"{name}.rbxm")
    if len(argv) >= 5:
        eye = [float(v) for v in argv[2].split(",")]
        target = [float(v) for v in argv[3].split(",")]
        camera = {"mode": "lookAt", "eye": eye, "target": target, "fov": float(argv[4])}
        name = argv[5] if len(argv) > 5 else name + "_alt"
    else:
        studio = Studio(PLACES["game"])
        if not os.path.exists(base):
            pull(studio, BASE, base)
        camera = pull(studio, SCENE, scene)
        studio.close()
        with open(os.path.join(out, f"{name}.json"), "w") as handle:
            json.dump(camera, handle)
    merged = os.path.join(out, "merged.rbxm")
    script = os.path.join(out, "merge.luau")
    with open(script, "w") as handle:
        handle.write(MERGE)
    subprocess.run(["lune", "run", script, merged, base, scene], check=True, cwd=ROOT)
    work = os.path.join(out, "render")
    pictures = render.render(merged, work, [camera], "1280x720")
    shutil.copy(pictures[0], os.path.join(out, f"{name}.png"))
    print(json.dumps(camera), "->", os.path.join(out, f"{name}.png"))


if __name__ == "__main__":
    main(sys.argv[1:])
