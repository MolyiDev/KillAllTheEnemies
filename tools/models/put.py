#!/usr/bin/env python3
"""Puts many built model files into a place's Studio at once and saves the place ONCE, for a repaint that touches many sets. Edit mode. From the repo's root:

    python3 tools/models/put.py <game|lobby|afk> [--no-save] [--present] <file.rbxm>=<path under ReplicatedStorage.Models>[:Name,Name] ...

Each root of a file takes the place of the instance of its name under the path ("" is Models itself); with names, those children of the file's one root do. A
model keeps the pivot the old one had. An old one that is missing, a blank mesh, an appearance that is not Pixelated, a mesh count that changed or a surface with
no texture pack (make_packs.py, before the build) is printed, and the place is then NOT saved: `--allow name,name` lets a known one through, `--present` passes
over what the place does not hold.
What a set's own put script does besides (the drop bays' pods, DropPod/put_pod.py) is still that script's.
"""
import base64
import json
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tools/models")]
from studio_mcp import PLACES, Studio  # noqa: E402

SLICE = 90_000
PUT = '''
local ok, made = pcall(function() return game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__put) end)
shared.__put = nil
assert(ok, made)
local at: any = game:GetService("ReplicatedStorage").Models
for _, name in string.split("PATH", "/") do
	if name == "" then continue end
	at = at:FindFirstChild(name)
	if not at and PRESENT then return {} end
	assert(at, "no Models/PATH")
end
local names = if "NAMES" ~= "" then string.split("NAMES", ",") else nil
local list = {}
if names then
	for _, name in names do local one = made[1]:FindFirstChild(name) assert(one, name .. " is not in the file") table.insert(list, one) end
else list = made end
local Serial = game:GetService("SerializationService")
local function look(root)
	local out = { meshes = 0, blank = 0, soft = 0, bare = 0 }
	local all = root:GetDescendants()
	table.insert(all, root)
	for _, d in all do
		if d:IsA("MeshPart") then out.meshes += 1 if (d.MeshContent.Uri or "") == "" then out.blank += 1 end end
		if d:IsA("SurfaceAppearance") then
			if d.ResampleMode ~= Enum.ResamplerMode.Pixelated then out.soft += 1 end
			local bytes = buffer.tostring(Serial:SerializeInstancesAsync({ d }))
			local from = string.find(bytes, "TexturePackContent", 1, true)
			if not from or not string.find(bytes, "rbxassetid://%d+", from) then out.bare += 1 end
		end
	end
	return out
end
local out = {}
for _, one in list do
	local old = at:FindFirstChild(one.Name)
	if PRESENT and not old then continue end
	local had = if old then #(function() local t = {} for _, d in old:GetDescendants() do if d:IsA("MeshPart") then table.insert(t, d) end end return t end)() + (if old:IsA("MeshPart") then 1 else 0) else -1
	if old then
		if one:IsA("Model") and old:IsA("Model") then one.WorldPivot = old.WorldPivot end
		for _, d in one:GetDescendants() do
			if not d:IsA("Model") then continue end
			local twin = old:FindFirstChild(d.Name, true)
			if twin and twin:IsA("Model") then d.WorldPivot = twin.WorldPivot end
		end
		old:Destroy()
	end
	one.Parent = at
	local seen = look(one)
	seen.name, seen.had = one.Name, had
	table.insert(out, seen)
end
return out'''


def main(args):
    place, args = args[0], args[1:]
    save = "--no-save" not in args
    allow = args[args.index("--allow") + 1].split(",") if "--allow" in args else []
    jobs = [a for a in args if "=" in a]
    decoder = (ROOT / "tools/luau/base64.luau").read_text()
    studio = Studio(PLACES[place])
    end = time.time() + 600
    while studio.mode() != "Edit":  # somebody else's playtest: waited for, never stopped
        if time.time() > end:
            print(f"{place}: still in a playtest, nothing put")
            return 1
        time.sleep(10)
    wrong = []
    for job in jobs:
        file, _, where = job.partition("=")
        path, _, names = where.partition(":")
        data = (ROOT / file).read_bytes()
        studio.luau(f"shared.__put = buffer.create({len(data)})\nreturn true")
        for at in range(0, len(data), SLICE):
            text = base64.b64encode(data[at:at + SLICE]).decode()
            studio.luau(f'{decoder}\ndecodeInto("{text}", shared.__put, {at})\nreturn true')
        for one in studio.luau(PUT.replace("PATH", path).replace("NAMES", names).replace("PRESENT", "true" if "--present" in args else "false")):
            faults = [f"{one[k]} {k}" for k in ("blank", "soft", "bare") if one[k]]
            if one["had"] != one["meshes"]:
                faults.append(f"had {one['had']} meshes")
            print(f"{place} {path}/{one['name']}: {one['meshes']} meshes{'  WRONG: ' + ', '.join(faults) if faults else ''}", flush=True)
            if faults and one["name"] not in allow:
                wrong.append(one["name"])
    if wrong:
        print(f"{place}: NOT SAVED: {', '.join(wrong)}")
    elif save:
        print(f"{place}: {str(studio.call('save_place'))[:120]}")
    studio.close()
    return 1 if wrong else 0


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1:]))
