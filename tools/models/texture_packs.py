#!/usr/bin/env python3
"""Which SurfaceAppearances of a place have no TEXTURE PACK (their maps as the one texture the live game loads).

Studio makes one for every part as its maps are set, and Roblox refuses most of a big batch (HTTP 429, "PBR textures may
not be visible in game"). Studio still looks right, so only this tells. Edit mode; changes nothing. From the repo's root:

    python3 tools/models/texture_packs.py game|lobby|afk Relics [Stall/TraderRobot ...]     (under ReplicatedStorage.Models)

prints each pack with its parts, then the parts without one; exits 1 if there are any. To mend them: set ONE part's map
again for each pair of maps (`map = s.ColorMapContent; s.ColorMapContent = Content.none; ...; s.ColorMapContent = map`), wait
20 s, run this again, and write the pack's id where the set's build script reads it (`packs` in its ids file), then build and put.
"""
import base64
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

SERIALIZE = '''
local at = game:GetService("ReplicatedStorage").Models
for _, name in string.split("PATH", "/") do at = at[name] end
local copies = Instance.new("Folder")
for _, found in at:GetDescendants() do
	if not found:IsA("SurfaceAppearance") then continue end
	local copy = found:Clone()
	copy.Name = found.Parent.Name
	copy.Parent = copies
end
local bytes = game:GetService("SerializationService"):SerializeInstancesAsync({ copies })
copies:Destroy()
return buffer.tostring(game:GetService("EncodingService"):Base64Encode(bytes))'''
# Studio's scripts may not read TexturePack; lune reads it out of the serialized copy
READ = '''
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local copies = roblox.deserializeModel(fs.readFile(require("@lune/process").args[1]))[1]
for _, surface in copies:GetChildren() do print(`{surface.Name}\\t{(surface :: any).TexturePack}`) end'''


def packs_of(studio, path):
    """{part's name: its pack's content id, "" for none} of everything under ReplicatedStorage.Models.<path>."""
    content = base64.b64decode(studio.luau(SERIALIZE.replace("PATH", path), "Edit").strip().strip('"'))
    with tempfile.TemporaryDirectory() as folder:
        model, script = Path(folder) / "copies.rbxm", Path(folder) / "read.luau"
        model.write_bytes(content)
        script.write_text(READ)
        done = subprocess.run(["lune", "run", str(script), str(model)], capture_output=True, text=True, check=True)
    return dict(line.split("\t") for line in done.stdout.splitlines() if "\t" in line)


def main(place, paths):
    from studio_mcp import PLACES, Studio
    studio, missing = Studio(PLACES[place]), 0
    for path in paths:
        by_pack = {}
        for part, pack in packs_of(studio, path).items():
            by_pack.setdefault(pack, []).append(part)
        without = by_pack.pop("", [])
        missing += len(without)
        for pack, parts in sorted(by_pack.items()):
            print(f"{path}: {pack}: {len(parts)} ({', '.join(sorted(parts))})")
        print(f"{path}: {len(without)} without a pack{': ' + ', '.join(sorted(without)) if without else ''}")
    studio.close()
    return 1 if missing else 0


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2:]))
