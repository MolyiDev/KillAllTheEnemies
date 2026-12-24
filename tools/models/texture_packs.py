#!/usr/bin/env python3
"""Which SurfaceAppearances of a place have no TEXTURE PACK (their maps as the one texture the live game loads).

Studio makes one for every part as its maps are set, and Roblox refuses most of a big batch (HTTP 429, "PBR textures may
not be visible in game"). Studio still looks right, so only this tells. Edit mode. From the repo's root:

    python3 tools/models/texture_packs.py game|lobby|afk Relics [Stall/TraderRobot ...]     (under ReplicatedStorage.Models)
    python3 tools/models/texture_packs.py --mend game|lobby|afk Enemies ...                 (then save the place)

prints each pack with its parts, then the parts without one; exits 1 if there are any. `--mend` sets the maps of those again, a few at a time, until Studio has
read a pack back for each: for what is built in Studio (the enemies' place_build.py, GoldGuns). A set that goes in as a file has its packs made before the build
(make_packs.py) and written into it (its build script's `packs`, or wear_packs.luau).
"""
import base64
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

SERIALIZE = '''
local at = game:GetService("ReplicatedStorage").Models
for _, name in string.split("PATH", "/") do at = at[name] end
local copies = Instance.new("Folder")
local above = #at:GetFullName() + 2
for nth, found in at:GetDescendants() do
	if not found:IsA("SurfaceAppearance") then continue end
	local copy = found:Clone()
	copy.Name = `{nth}\t{string.sub(found.Parent:GetFullName(), above)}`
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
# A surface is told by its place in the walk: parts share names
AGAIN = '''
local at = game:GetService("ReplicatedStorage").Models
for _, name in string.split("PATH", "/") do at = at[name] end
local all = at:GetDescendants()
for _, nth in { NTHS } do
	local surface = all[nth]
	local color, glow = surface.ColorMapContent, surface.EmissiveMaskContent
	surface.ColorMapContent = Content.none
	surface.EmissiveMaskContent = Content.none
	surface.ColorMapContent = color
	surface.EmissiveMaskContent = glow
end
return true'''
AT_ONCE, WAIT, TURNS = 3, 12, 60


def packs_of(studio, path):
    """[(place in the walk, its part's path under `path`, its pack's content id or "")] of each surface under ReplicatedStorage.Models.<path>."""
    content = base64.b64decode(studio.luau(SERIALIZE.replace("PATH", path), "Edit").strip().strip('"'))
    with tempfile.TemporaryDirectory() as folder:
        model, script = Path(folder) / "copies.rbxm", Path(folder) / "read.luau"
        model.write_bytes(content)
        script.write_text(READ)
        done = subprocess.run(["lune", "run", str(script), str(model)], capture_output=True, text=True, check=True)
    return [(int(nth), part, pack) for nth, part, pack in (line.split("\t") for line in done.stdout.splitlines() if line.count("\t") == 2)]


def mend(studio, path):
    """Sets the maps of the surfaces without a pack again, a few at a time, until none is left. The next few each turn: Roblox may refuse one for a while."""
    for turn in range(TURNS):
        while studio.mode() != "Edit":  # somebody else's playtest: waited for, never stopped
            time.sleep(20)
        bare = [nth for nth, _, pack in packs_of(studio, path) if not pack]
        print(f"{path}: {len(bare)} to mend", flush=True)
        if not bare:
            return
        now = {bare[(turn * AT_ONCE + k) % len(bare)] for k in range(AT_ONCE)}
        studio.luau(AGAIN.replace("PATH", path).replace("NTHS", ", ".join(map(str, now))))
        time.sleep(WAIT)


def main(place, paths, is_mending):
    from studio_mcp import PLACES, Studio
    studio, missing = Studio(PLACES[place]), 0
    for path in paths:
        if is_mending:
            mend(studio, path)
        by_pack = {}
        for _, part, pack in packs_of(studio, path):
            by_pack.setdefault(pack, []).append(part)
        without = by_pack.pop("", [])
        missing += len(without)
        for pack, parts in sorted(by_pack.items()):
            print(f"{path}: {pack}: {len(parts)} ({', '.join(sorted(parts))})")
        print(f"{path}: {len(without)} without a pack{': ' + ', '.join(sorted(without)) if without else ''}")
    studio.close()
    return 1 if missing else 0


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--mend"]
    if len(args) < 2:
        sys.exit(__doc__)
    sys.exit(main(args[0], args[1:], "--mend" in sys.argv))
