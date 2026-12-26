#!/usr/bin/env python3
"""After a set was repainted and put (put.py): gives the COPIES of its parts that stand in the maps and the lobby the new mesh and look. Edit mode.

    python3 tools/models/swap_copies.py <game|lobby|afk> [--save] <old file.rbxm>=<path under ReplicatedStorage.Models its new parts are at> ...

The old file says which mesh each part had; every MeshPart outside Models with that mesh takes the new part's (ApplyMesh) and a clone of its SurfaceAppearance (with
its texture pack), and keeps its own size, place, colour, tint and glow strength. Only for a repaint: the shape must be the same (each new part's size is compared). A copy
in colours of its own (the black market's crystals, tools/lobby/shard_crystals.py) is named and left alone: its map has to be made again on the new layout first.
"""
import base64
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from studio_mcp import PLACES, Studio  # noqa: E402

SWAP = '''
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__swap)
shared.__swap = nil
local at: any = game:GetService("ReplicatedStorage").Models
for _, name in string.split("PATH", "/") do if name ~= "" then at = at:FindFirstChild(name) assert(at, "no Models/PATH") end end
local new, wrong, wore = {}, {}, {}
local function colour(part) local s = part:FindFirstChildOfClass("SurfaceAppearance") return if s then string.match(s.ColorMapContent.Uri or "", "%d+") else nil end
local function pair(old, now)
	if not now then table.insert(wrong, "gone: " .. old.Name) return end
	if old:IsA("MeshPart") then
		if (old.MeshSize - now.MeshSize).Magnitude > 0.01 then table.insert(wrong, "another shape: " .. old.Name) return end
		new[old.MeshId] = now
		wore[colour(old) or ""] = true
	end
	for _, child in old:GetChildren() do if child:IsA("MeshPart") or child:IsA("Model") or child:IsA("Folder") then pair(child, now:FindFirstChild(child.Name)) end end
end
for _, one in made do pair(one, if at.Name == one.Name then at else at:FindFirstChild(one.Name)) end
local swapped, places = 0, {}
for _, service in { "Workspace", "ServerStorage" } do
	for _, part in game:GetService(service):GetDescendants() do
		local now = if part:IsA("MeshPart") then new[part.MeshId] else nil
		if not now or (now.MeshId == part.MeshId and colour(now) == colour(part)) then continue end -- (a mesh that stayed may wear a new map)
		if not wore[colour(part) or ""] then table.insert(wrong, "a colour map of its own (left as it is): " .. part:GetFullName()) continue end
		local size, frame, pivot = part.Size, part.CFrame, part.PivotOffset
		local collision, fidelity = part.CollisionFidelity, part.RenderFidelity
		part:ApplyMesh(now)
		part.Size, part.CFrame, part.PivotOffset = size, frame, pivot
		if part.CollisionFidelity ~= collision then part.CollisionFidelity = collision end
		if part.CollisionFidelity ~= collision then table.insert(wrong, "collision of " .. part:GetFullName()) end
		if part.RenderFidelity ~= fidelity then pcall(function() part.RenderFidelity = fidelity end) end
		local worn, look = part:FindFirstChildOfClass("SurfaceAppearance"), now:FindFirstChildOfClass("SurfaceAppearance")
		if worn and look then
			local copy = look:Clone()
			copy.Name, copy.Color, copy.EmissiveStrength, copy.EmissiveTint = worn.Name, worn.Color, worn.EmissiveStrength, worn.EmissiveTint
			worn:Destroy()
			copy.Parent = part
		end
		swapped += 1
		local where = string.match(part:GetFullName(), "^[^.]+%.[^.]+%.[^.]+%.?[^.]*") or part:GetFullName()
		places[where] = (places[where] or 0) + 1
	end
end
return { swapped = swapped, places = places, wrong = #wrong, first = { wrong[1], wrong[2], wrong[3], wrong[4] } }'''


def main(args):
    place, save = args[0], "--save" in args
    decoder = (ROOT / "tools/luau/base64.luau").read_text()
    studio = Studio(PLACES[place])
    assert studio.mode() == "Edit", "in a playtest"
    bad = 0
    for job in [a for a in args[1:] if "=" in a]:
        file, _, path = job.partition("=")
        data = (ROOT / file).read_bytes()
        studio.luau(f"shared.__swap = buffer.create({len(data)})\nreturn true")
        for at in range(0, len(data), 90_000):
            studio.luau(f'{decoder}\ndecodeInto("{base64.b64encode(data[at:at + 90_000]).decode()}", shared.__swap, {at})\nreturn true')
        back = studio.luau(SWAP.replace("PATH", path))
        bad += back["wrong"]
        print(place, path, back)
    if save and not bad:
        print(place, str(studio.call("save_place"))[:110])
    studio.close()
    return 1 if bad else 0


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1:]))
