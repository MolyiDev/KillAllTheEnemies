"""Uploads the black market's silk and crystals' maps (tools/lobby/web_models.py, shard_crystals.py,
black_market.py's plan) through Open Cloud, from the repo's root:

    python3 tools/lobby/web_upload.py          what WOULD go up, and what already has (nothing is sent)
    python3 tools/lobby/web_upload.py --go     uploads what the two asset_ids.json files do not hold yet

Each mesh (.glb beside its .mesh: the lair's three webs and their beads, the cocoon's silk, body and bead) goes up
as a Model, is brought back, and the id of the mesh Roblox made of it is read out of it (web_ids.luau); each map (the
silk's tile, the seven shards' colours) as a Decal whose Image id is then read. AN UPLOAD IS PERMANENT: a changed
mesh or map needs its own key taken out of its asset_ids.json first (webs/lair/asset_ids.json for the silk,
crystals/asset_ids.json for the shards). Run `black_market.py plan` and `web_models.py cocoons` first: they write
what goes up."""
import gzip
import json
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shard_crystals  # noqa: E402
import web_models  # noqa: E402

ROOT = web_models.ROOT
LAIR = os.path.join(web_models.OUT, "lair")
COCOON = os.path.join(web_models.OUT, "cocoon")
WEB_IDS = os.path.join(LAIR, "asset_ids.json")
SHARD_IDS = os.path.join(shard_crystals.OUT, "asset_ids.json")
GROUP = "34796361"
MESHES = [(name, os.path.join(LAIR, f"{name}.glb")) for name in ("OrbWeb", "OrbWebBeads", "SideWebs", "SideWebsBeads", "MouthWeb", "MouthWebBeads")]
MESHES += [(f"Cocoon{name.capitalize()}", os.path.join(COCOON, f"{name}.glb")) for name in ("net", "shell", "bead")]


def fetch(asset, path, tries=10):
    """An asset's file, unzipped. A new upload is not served for a few seconds."""
    from studio_mcp import download_asset

    for attempt in range(tries):
        try:
            download_asset(asset, path)
            content = open(path, "rb").read()
            if content[:2] == b"\x1f\x8b":
                content = gzip.decompress(content)
                open(path, "wb").write(content)
            return content
        except (RuntimeError, OSError, KeyError) as error:
            if attempt == tries - 1:
                raise
            print(f"   waiting for {asset}: {str(error)[:120]}")
            time.sleep(6)


def load(path):
    return json.load(open(path)) if os.path.exists(path) else {}


def main():
    webs, shards = load(WEB_IDS), load(SHARD_IDS)
    maps = [("silk", os.path.join(LAIR, "silk_color.png"), webs)]
    maps += [(name, shard_crystals.paths(name)[0], shards) for name in shard_crystals.ORDER]
    for name, path in MESHES:
        assert os.path.exists(path), f"{path} is not built"
        print(f"  {'has    ' if name in webs else 'UPLOAD '} Model  {os.path.relpath(path, ROOT)}  {webs.get(name, '')}")
    for name, path, known in maps:
        assert os.path.exists(path), f"{path} is not built"
        print(f"  {'has    ' if name in known else 'UPLOAD '} Decal  {os.path.relpath(path, ROOT)}  {known.get(name, '')}")
    if "--go" not in sys.argv[1:]:
        print("nothing sent: this is the list. `web_upload.py --go` uploads it")
        return

    from studio_mcp import env, upload_asset

    assert env("ROBLOX_CREATOR_GROUP_ID", False) == GROUP and not env("ROBLOX_CREATOR_USER_ID", False), f".env does not upload as group {GROUP}"
    for name, path in MESHES:
        if name in webs:
            continue
        asset = int(upload_asset(path, "Model", f"Web of Fortune {name}", "The black market's silk")["assetId"])
        back = os.path.splitext(path)[0] + "_upload.rbxm"
        fetch(asset, back)
        read = subprocess.run(["lune", "run", "tools/lobby/web_ids.luau", back], check=True, cwd=ROOT, capture_output=True, text=True).stdout
        found = json.loads(read.strip().splitlines()[-1])
        webs[name] = {"asset": asset, "mesh": found["mesh"], "size": found["size"]}
        json.dump(webs, open(WEB_IDS, "w"), indent=1)
        print(f"  uploaded {name}: {webs[name]}")
    for name, path, known in maps:
        if name in known:
            continue
        asset = int(upload_asset(path, "Decal", f"Web of Fortune {name}")["assetId"])
        content = fetch(asset, os.path.splitext(path)[0] + "_decal.rbxm")
        found = re.search(rb"id=(\d+)", content)
        if not found:
            raise RuntimeError(f"no image id in decal {asset}")
        known[name] = {"decal": asset, "image": int(found.group(1))}
        json.dump(known, open(SHARD_IDS if known is shards else WEB_IDS, "w"), indent=1)
        print(f"  uploaded {name}: {known[name]}")


main()
