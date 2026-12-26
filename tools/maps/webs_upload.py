"""Sends what tools/maps/webs.py made and tools/maps/dress/SpiderCave.silk.json has no id for, through Open Cloud, from the repo's root:

    python3 tools/maps/webs_upload.py          what WOULD go up (nothing is sent)
    python3 tools/maps/webs_upload.py --go     sends it and writes each id down as it comes

A mesh goes up as a Model, is brought back and the id of the mesh Roblox made of it read out of it, its size compared; a picture as a Decal whose Image id is read. AN UPLOAD IS PERMANENT. After it: tools/models/make_packs.py for each picture with the light, into `packs`."""
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "maps")]
from studio_mcp import download_asset, env, upload_asset  # noqa: E402
from webs import DRESS, OUT  # noqa: E402

GROUP = "34796361"


def fetch(asset, path, tries=10):
    import gzip
    import time

    for attempt in range(tries):  # a new one is not served for a few seconds
        try:
            download_asset(asset, path)
            content = open(path, "rb").read()
            if content[:2] == b"\x1f\x8b":
                content = gzip.decompress(content)
                open(path, "wb").write(content)
            return content
        except (RuntimeError, OSError, KeyError):
            if attempt == tries - 1:
                raise
            time.sleep(6)


def send_mesh(file, size, folder):
    asset = int(upload_asset(os.path.join(OUT, f"{file}.glb"), "Model", f"Spider Cave silk {file}", "The Spider Queen's silk")["assetId"])
    back = os.path.join(folder, f"{file}.rbxm")
    fetch(asset, back)
    read = subprocess.run(["lune", "run", "tools/lobby/web_ids.luau", back], check=True, cwd=ROOT, capture_output=True, text=True).stdout
    found = json.loads(read.strip().splitlines()[-1])
    assert all(abs(a - b) < 0.02 + 0.001 * b for a, b in zip(found["size"], size)), f"{file} came back {found['size']}, not {size}"
    return found["mesh"]


def send_picture(name, folder):
    asset = int(upload_asset(os.path.join(OUT, f"{name}.png"), "Decal", f"Spider Cave silk {name}")["assetId"])
    found = re.search(rb"id=(\d+)", fetch(asset, os.path.join(folder, f"{name}.decal")))
    assert found, f"no image id in decal {asset}"
    return f"rbxassetid://{found.group(1).decode()}"


def main():
    dress = json.load(open(DRESS))
    meshes = {p["file"]: p.get("whole", p["size"]) for p in dress["parts"] if not p["mesh"]}
    images = [name for name, id_ in dress["pictures"].items() if not id_]
    print("meshes:", *meshes, "\npictures:", *images)
    if "--go" not in sys.argv[1:]:
        return
    assert env("ROBLOX_CREATOR_GROUP_ID", False) == GROUP and not env("ROBLOX_CREATOR_USER_ID", False), f".env does not upload as group {GROUP}"
    with tempfile.TemporaryDirectory() as folder, ThreadPoolExecutor(4) as pool:
        jobs = [("mesh", file, pool.submit(send_mesh, file, size, folder)) for file, size in meshes.items()]
        jobs += [("picture", name, pool.submit(send_picture, name, folder)) for name in images]
        failed = []
        for kind, name, job in jobs:
            try:
                made = job.result()
            except Exception as error:  # the others' ids are kept
                failed.append(f"{name}: {error}")
                continue
            if kind == "picture":
                dress["pictures"][name] = made
            else:
                for part in dress["parts"]:
                    if part["file"] == name:
                        part["mesh"] = made
            json.dump(dress, open(DRESS, "w"), indent=1)
            print(f"  {name}: {made}")
        if failed:
            raise SystemExit("NOT SENT\n" + "\n".join(failed))


if __name__ == "__main__":
    main()
