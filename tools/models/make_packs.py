#!/usr/bin/env python3
"""The TEXTURE PACK (texture_packs.py says what it is) of each pair of uploaded maps, made one after another before the set that wears them is put.

    python3 tools/models/make_packs.py <game|lobby|afk> <out.json> <colour image id>[,<glow image id>] ...

Roblox takes few packs a minute and refuses the rest of a batch (HTTP 429), so each pair goes on ONE scratch part (a folder that is never saved), a few at a
time, and is asked for again until its pack is read back. <out.json> ({"colour,glow": "rbxassetid://pack"}) is written as they come, and what it already holds
is skipped: run it again to go on. Any place will do, a pack belongs to the maps. Edit mode. Then write each id where the set's build script reads it.
"""
import json
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tools/models")]
from studio_mcp import PLACES, Studio  # noqa: E402
from asset_owner import share  # noqa: E402
from texture_packs import packs_of  # noqa: E402

AT_ONCE, WAIT, TRIES = 3, 20, 40
WEAR = '''
local models = game:GetService("ReplicatedStorage").Models
local folder = models:FindFirstChild("PackScratch")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "PackScratch"
	folder.Archivable = false
	folder.Parent = models
end
local function wear(name, color, glow)
	local old = folder:FindFirstChild(name)
	if old then old:Destroy() end
	local part
	for _, found in models:GetDescendants() do
		if found:IsA("MeshPart") and found:FindFirstChildOfClass("SurfaceAppearance") and found.Parent ~= folder then part = found:Clone() break end
	end
	part:ClearAllChildren()
	part.Name = name
	part.Parent = folder
	local surface = Instance.new("SurfaceAppearance")
	surface.ResampleMode = Enum.ResamplerMode.Pixelated
	surface.Parent = part
	surface.ColorMapContent = Content.fromAssetId(color)
	if glow then surface.EmissiveMaskContent = Content.fromAssetId(glow) end
end
'''
DROP = 'local f = game:GetService("ReplicatedStorage").Models:FindFirstChild("PackScratch") if f then f:Destroy() end return true'


def main(place, out, pairs):
    out = Path(out)
    made = json.loads(out.read_text()) if out.exists() else {}
    left = [p for p in dict.fromkeys(pairs) if p not in made]
    tries = dict.fromkeys(left, 0)
    studio = Studio(PLACES[place])
    try:
        while left:
            if studio.mode() != "Edit":
                time.sleep(20)
                continue
            now = left[:AT_ONCE]
            lines = []
            for p in now:
                color, _, glow = p.partition(",")
                lines.append(f'wear("{p}", {int(color)}, {int(glow) if glow else "nil"})')
                tries[p] += 1
            studio.luau(WEAR + "\n".join(lines) + "\nreturn true")
            time.sleep(WAIT)
            found = {name: pack for _, name, pack in packs_of(studio, "PackScratch")}
            for p in now:
                left.remove(p)
                if "://" in found.get(p, ""):
                    made[p] = found[p]
                    out.write_text(json.dumps(made, indent=1))
                    # A pack made outside the group's places is the user's own, and the games cannot load it until they are let.
                    share(found[p].rsplit("/", 1)[-1])
                    print(f"{p}: {found[p]} (try {tries[p]}); {len(left)} left", flush=True)
                elif tries[p] < TRIES:
                    left.append(p)
                else:
                    print(f"{p}: NO PACK after {TRIES} tries", flush=True)
    finally:
        studio.luau(DROP)
        studio.close()
    return 0 if all(p in made for p in pairs) else 1


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2], sys.argv[3:]))
