"""Seeing the Lobby place offline, with Studio off screen (Maps.md section 8), from the repo's root:
    python3 tools/lobby/preview.py dump lobby.json                 a Lobby playtest must be running (F5)
    python3 tools/lobby/preview.py render lobby.json out/          the place as dumped, from the cameras below
    python3 tools/lobby/preview.py render lobby.json out/ --range range.json --cameras '[{...}]' --size 1280x720
`--range` swaps Range.Hall and Range.Door for tools/lobby/range.py's output, and `--leaderboards` the LEADERBOARDS
room's boards for tools/lobby/leaderboards.py's, and `--theatre` the SHOP room's counter and dressing for
tools/lobby/theatre.py's case and keepers, so a change is seen before it is pushed. Meshes and textures are fetched once through Open Cloud (ROBLOX_OPEN_CLOUD_KEY in .env) into
research/LobbyAssets: ror cannot download a private asset itself. SurfaceGui text is not drawn. The dump reads the
playtest's server through Studio's MCP server (tools/studio_mcp.py); it never starts one."""
import glob
import json
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import Studio, download_asset

# The AFK world runs on a copy of the lobby's map: PREVIEW_PLACE=74888852793140 dumps its playtest instead.
LOBBY_PLACE_ID = int(os.environ.get("PREVIEW_PLACE", "105859632802526"))
# PREVIEW_SIDE=Client dumps what the playtest's client holds: what it builds itself (the pads' drop bays) is in it.
SIDE = os.environ.get("PREVIEW_SIDE", "Server")
ASSETS = os.path.abspath("research/LobbyAssets")
SLICE = 60000
CONTENT_KEYS = (
    "MeshId", "TextureID", "Texture", "TextureId", "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt",
    "SkyboxUp", "SunTextureId", "MoonTextureId",
)
# The plaza toward the range's front, then through the door, the booths, the lanes and back.
CAMERAS = [
    {"mode": "lookAt", "eye": [-70, 14, 14], "target": [-7, 16, 14], "fov": 70},
    {"mode": "lookAt", "eye": [-38, 7, -8], "target": [-7, 13, 14], "fov": 70},
    {"mode": "lookAt", "eye": [-2, 6.5, 14], "target": [100, 6, 1], "fov": 70},
    {"mode": "lookAt", "eye": [46, 6, 1], "target": [150, 5, 1], "fov": 70},
    {"mode": "lookAt", "eye": [150, 8, 20], "target": [40, 6, 0], "fov": 70},
    {"mode": "lookAt", "eye": [36, 7, -6], "target": [-7, 7, 14], "fov": 70},
    {"mode": "lookAt", "eye": [62, 6, 12], "target": [110, 8, -44], "fov": 70},
    {"mode": "lookAt", "eye": [41, 9, -21.5], "target": [120, 3, -21.5], "fov": 70},
]

def dump(out):
    studio = Studio(LOBBY_PLACE_ID)
    if studio.mode() == "Edit":
        raise SystemExit("no playtest running in the Lobby's Studio: start one (F5) first")
    total = studio.luau(open("tools/lobby/dump.luau").read(), SIDE)
    pieces = []
    for start in range(1, total + 1, SLICE):
        piece = studio.luau(f"return _G.dump and string.sub(_G.dump, {start}, {start + SLICE - 1})", SIDE)
        if piece is None:
            raise SystemExit("_G.dump is gone between calls: the playtest restarted, or execute_luau does not share _G")
        pieces.append(piece)
    studio.close()
    text = "".join(pieces)
    if json.loads(text)["place"] != LOBBY_PLACE_ID:
        raise SystemExit("the playtest that answered is not the Lobby's")
    open(out, "w").write(text)
    print(f"{len(text)} bytes -> {out}")


# The dump with Range.Hall and Range.Door replaced by the generator's.
def with_range(entries, generated):
    return with_swap(entries, "Lobby.Map.Range", ("Hall", "Door"), generated)


# The dump with the LEADERBOARDS room's old boards and benches replaced by tools/lobby/leaderboards.py's.
def with_leaderboards(entries, generated):
    entries = with_swap(entries, "Lobby.Map.Buildings.LEADERBOARDS.extra", ("bench",), [])
    return with_swap(entries, "Lobby.Map.Buildings.LEADERBOARDS", ("leaderboards", "Boards"), generated)


# The dump with the SHOP room's counter and the dressing behind its glass replaced by tools/lobby/theatre.py's
# Theatre (theatre_push.py takes the same pieces out of the place).
def with_theatre(entries, generated):
    shop = "Lobby.Map.Buildings.SHOP"
    entries = with_swap(entries, shop, ("counter", "Theatre"), [])
    behind = set()
    for i, entry in enumerate(entries):
        parent = entry["p"]
        if parent and entries[parent - 1]["n"] == "extra" and "cf" not in entry:
            parts = [e for e in entries if e["p"] == i + 1 and "cf" in e]
            if parts and parts[0]["cf"][2] > THEATRE_GLASS_Z:
                entry["n"] = "behind_glass"
    entries = with_swap(entries, shop + ".extra", ("behind_glass",), [])
    # The room's back wall (the case runs on past it) and the ceiling lamps over the stage.
    for i, entry in enumerate(entries):
        parent = entry["p"]
        if not parent or "cf" in entry:
            continue
        holder = entries[parent - 1]["n"]
        inside, zs = {i + 1}, []
        for k, e in enumerate(entries):
            if e["p"] in inside:
                inside.add(k + 1)
                if "cf" in e:
                    zs.append(e["cf"][2])
        middle = sum(zs) / len(zs) if zs else 0
        if holder == "Building" and entry["n"] == "wall" and middle > THEATRE_BACK_WALL_Z:
            entry["n"] = "behind_glass"
        elif holder == "Lamps" and middle > THEATRE_GLASS_Z:
            entry["n"] = "behind_glass"
    entries = with_swap(entries, shop + ".Building", ("behind_glass",), [])
    entries = with_swap(entries, shop + ".Building.Lamps", ("behind_glass",), [])
    return with_swap(entries, shop, (), generated)


# What theatre_push.py removes from the SHOP's dressing: anything standing behind the case's glass (z over it).
THEATRE_GLASS_Z = 35.6
THEATRE_BACK_WALL_Z = 57.0


# The dump with `holder`'s children named in `names` (and theirs) dropped and `generated` (parents 0 = holder) added.
def with_swap(entries, holder_path, names, generated):
    def path(index):
        found = []
        while index:
            found.append(entries[index - 1]["n"])
            index = entries[index - 1]["p"]
        return ".".join(reversed(found))

    holder = next(i + 1 for i in range(len(entries)) if path(i + 1) == holder_path)
    dropped = set()
    for i, entry in enumerate(entries):
        if (entry["p"] == holder and entry["n"] in names) or entry["p"] in dropped:
            dropped.add(i + 1)
    kept, moved = [], {}
    for i, entry in enumerate(entries):
        if i + 1 not in dropped:
            kept.append(entry)
            moved[i + 1] = len(kept)
    for entry in kept:
        entry["p"] = moved.get(entry["p"], 0)
    base = len(kept)
    for entry in generated:
        kept.append({**entry, "p": moved[holder] if entry["p"] == 0 else base + entry["p"]})
    return kept


def fetch(entries):
    os.makedirs(ASSETS, exist_ok=True)
    wanted = set()
    for entry in entries:
        for key in CONTENT_KEYS:
            found = re.search(r"(\d{5,})", str(entry.get(key) or ""))
            if found and not os.path.exists(f"{ASSETS}/{found.group(1)}"):
                wanted.add(found.group(1))
    for asset in sorted(wanted):
        download_asset(asset, f"{ASSETS}/{asset}")
    if wanted:
        print(f"fetched {len(wanted)} assets")


def render(source, out, options):
    data = json.load(open(source))
    if "--range" in options:
        data["list"] = with_range(data["list"], json.load(open(options["--range"])))
    if "--theatre" in options:
        data["list"] = with_theatre(data["list"], json.load(open(options["--theatre"])))
    if "--leaderboards" in options:
        data["list"] = with_leaderboards(data["list"], json.load(open(options["--leaderboards"])))
    fetch(data["list"])
    os.makedirs(out, exist_ok=True)
    merged, place = f"{out}/place.json", f"{out}/place.rbxl"
    json.dump(data, open(merged, "w"))
    subprocess.run(["lune", "run", "tools/lobby/place.luau", merged, place, ASSETS], check=True)
    os.remove(merged)

    content = sorted(glob.glob(os.path.expanduser("~/.var/app/org.vinegarhq.Vinegar/data/vinegar/versions/*/content")))
    environment = dict(os.environ, **({"ROR_ROBLOX_CONTENT": content[-1]} if content else {}))
    cameras = options.get("--cameras", json.dumps(CAMERAS))
    command = ["ror", "render", place, "--size", options.get("--size", "1280x720"), "--out", out, "--json", "--camera", cameras]
    result = json.loads(subprocess.run(command, check=True, capture_output=True, text=True, env=environment).stdout.strip().splitlines()[-1])
    os.remove(place)
    missing = result["stats"].get("missing", [])
    print(f"{result['stats']['parts']} parts, {len(missing)} assets missing, {len(result['views'])} views in {out}")
    for line in missing[:5]:
        print("missing:", line)


def main():
    command, arguments = sys.argv[1], sys.argv[2:]
    options = {arguments[i]: arguments[i + 1] for i in range(len(arguments) - 1) if arguments[i].startswith("--")}
    if command == "dump":
        dump(arguments[0])
    elif command == "render":
        render(arguments[0], arguments[1], options)
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
