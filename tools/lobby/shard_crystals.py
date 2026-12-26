"""The black market's crystals: the meteor crystal's six prisms (Assets/models/Events/MeteorCrystal: the same uploaded
meshes, the same paint) in the seven shards' colours, from the repo's root:

    python3 tools/lobby/shard_crystals.py build     seven colour maps (and each drawn 8 times over, for ror), the ramps
    python3 tools/lobby/shard_crystals.py dress lobby|afk    after a repaint: the crystals that stand there take the new meshes (Models.Events.MeteorCrystal, put
                                                    first) and looks.rbxm's looks, each by the colour map it wears (versions/*/asset_ids.json)

A colourway is a ramp (Textures.md, "A cut gem"), so a shard's map is the violet one with each of its eight tones
swapped for the shard's: tone 3 the shard's own colour (Data/Shards), lighter toward white above it, and below it
darker, fuller and its hue turned a step toward violet, so a dark tone is never the light one with grey in it. The
glow map is the meteor crystal's own (what glows goes by tone)."""
import colorsys
import glob
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCE = os.path.join(ROOT, "Assets", "models", "Events", "MeteorCrystal")
OUT = os.path.join(ROOT, "Assets", "models", "Lobby", "BlackMarket", "crystals")

VIOLET = ("#ffffff", "#dcd0ff", "#c6a0ff", "#b06cff", "#9248f2", "#7230d4", "#5620aa", "#3c167e")
# Data/Shards' colours, in black_market.py's SHARDS order.
SHARDS = {
    "Basic": "#33d980", "Fast": "#59bfff", "Magic": "#ff2e8b", "Heavy": "#8c5aff", "Armored": "#9ebad9",
    "Boss": "#ffc13b", "Explosive": "#ff3a2a",
}
ORDER = ("Basic", "Fast", "Magic", "Heavy", "Armored", "Boss", "Explosive")
# The prisms: the mesh Roblox made of each (meteor_crystal.rbxm), its size, and its box's middle from its foot.
PRISMS = {
    "Spire": ("rbxassetid://93498103473884", (2.761808, 9.4, 2.12578), (-0.00531, 4.7, -0.02827)),
    "Tower": ("rbxassetid://138916460086642", (2.073444, 6.267026, 1.709566), (0.01019, 3.13351, 0.02496)),
    "Pillar": ("rbxassetid://96004748929819", (1.890894, 5.9, 1.429996), (0.02932, 2.95, 0.0347)),
    "Blade": ("rbxassetid://104133894592834", (1.946846, 6.5, 1.1260381), (0.03601, 3.25, 0.0078)),
    "Stub": ("rbxassetid://86161425577723", (1.796988, 3.52668, 1.504626), (0.01571, 1.76334, -0.01538)),
    "Shard": ("rbxassetid://78536301137800", (1.171652, 3.5, 0.91222596), (-0.05368, 1.75, 0.00263)),
}
GLOW = "rbxassetid://121231946198088"
GROW = 8


def rgb(code):
    return tuple(int(code[i : i + 2], 16) for i in (1, 3, 5))


def ramp(code):
    """A shard's eight tones, light to dark."""
    r, g, b = (v / 255 for v in rgb(code))
    hue, fill, value = colorsys.rgb_to_hsv(r, g, b)
    # The short way round to violet (0.75): gold darkens through orange, green through teal, red through crimson.
    turn = ((0.75 - hue + 0.5) % 1) - 0.5
    step = (1 if turn > 0 else -1) * min(abs(turn), 0.014)
    tones = [(255, 255, 255)]
    for share in (0.7, 0.36):
        tones.append(tuple(round(v * 255 + (255 - v * 255) * share) for v in (r, g, b)))
    tones.append(rgb(code))
    for k, (dim, more) in enumerate(((0.93, 1.1), (0.8, 1.22), (0.65, 1.34), (0.48, 1.44)), start=1):
        tone = colorsys.hsv_to_rgb((hue + step * k) % 1, min(fill * more, 1.0), value * dim)
        tones.append(tuple(round(v * 255) for v in tone))
    return tones


def paths(name):
    """A shard's colour map, and the same drawn GROW times over (ror samples no map sharp)."""
    return os.path.join(OUT, f"{name}_color.png"), os.path.join(OUT, f"{name}_color_local.png")


def glow_local():
    return os.path.join(SOURCE, "export", "tex", "MeteorCrystal_emissive_local.png")


def ids():
    path = os.path.join(OUT, "asset_ids.json")
    return json.load(open(path)) if os.path.exists(path) else {}


def build():
    os.makedirs(OUT, exist_ok=True)
    source = Image.open(os.path.join(SOURCE, "export", "tex", "MeteorCrystal_violet_color.png")).convert("RGB")
    violet = [rgb(code) for code in VIOLET]
    for name in ORDER:
        tones = ramp(SHARDS[name])
        swap = dict(zip(violet, tones))
        image = source.copy()
        image.putdata([swap.get(pixel, pixel) for pixel in source.get_flattened_data()])
        plain, local = paths(name)
        image.save(plain)
        image.resize((image.width * GROW, image.height * GROW), Image.NEAREST).save(local)
        print(name, " ".join("#%02x%02x%02x" % tone for tone in tones))


def dress(place):
    import base64
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    from studio_mcp import PLACES, Studio
    data = open(os.path.join(OUT, "looks.rbxm"), "rb").read()
    olds = [json.load(open(path)) for path in glob.glob(os.path.join(OUT, "versions", "*", "asset_ids.json"))]
    known = ",".join(f'["{v["image"]}"]="{name}"' for source in (*olds, ids()) for name, v in source.items())
    studio = Studio(PLACES[place])
    assert studio.mode() == "Edit", "in a playtest"
    studio.luau(f"shared.__looks = buffer.create({len(data)})\nreturn true")
    studio.luau(open(os.path.join(ROOT, "tools", "luau", "base64.luau")).read() + f'\ndecodeInto("{base64.b64encode(data).decode()}", shared.__looks, 0)\nreturn true')
    back = studio.luau("""
local looks = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__looks)[1]
shared.__looks = nil
local known, new, done, lost = {KNOWN}, {}, 0, 0
for _, part in game:GetService("ReplicatedStorage").Models.Events.MeteorCrystal:GetDescendants() do if part:IsA("MeshPart") then new[part.Name] = part end end
for _, part in workspace.Lobby.BlackMarket:GetDescendants() do
	local worn = if part:IsA("MeshPart") then part:FindFirstChildOfClass("SurfaceAppearance") else nil
	local shard = if worn then known[string.match(worn.ColorMapContent.Uri or "", "%d+") or ""] else nil
	if not shard then continue end
	if not new[part.Name] or (new[part.Name].MeshSize - part.MeshSize).Magnitude > 0.01 then lost += 1 continue end
	local size, frame = part.Size, part.CFrame
	part:ApplyMesh(new[part.Name])
	part.Size, part.CFrame, part.CollisionFidelity = size, frame, Enum.CollisionFidelity.Box
	local look = looks[shard]:Clone()
	look.Name, look.Color, look.EmissiveStrength, look.EmissiveTint = worn.Name, worn.Color, worn.EmissiveStrength, worn.EmissiveTint
	worn:Destroy()
	look.Parent = part
	done += 1
end
return { done = done, lost = lost }""".replace("KNOWN", known))
    print(place, back)
    if back["done"] and not back["lost"]:
        print(place, str(studio.call("save_place"))[:100])
    studio.close()


if __name__ == "__main__":
    if sys.argv[1:2] == ["dress"]:
        dress(sys.argv[2])
    else:
        build()
