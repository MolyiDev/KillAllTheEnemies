#!/usr/bin/env python3
"""Downloads gun meshes by asset id into Assets/models/Guns/meshes (each a file named by its id), through Open Cloud
with ROBLOX_OPEN_CLOUD_KEY from .env: the guns' meshes are private, so the offline renderer cannot fetch them itself.
    python3 tools/ree/gunmeshes.py <asset id> ...
Ids already on disk are skipped. No Studio needed."""
import gzip
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import download_asset

OUT = os.path.abspath("Assets/models/Guns/meshes")


def main():
    wanted = [i for i in sys.argv[1:] if not os.path.exists(os.path.join(OUT, i))]
    if not wanted:
        return
    os.makedirs(OUT, exist_ok=True)
    failed = []
    for asset in wanted:
        path = os.path.join(OUT, asset)
        try:
            download_asset(asset, path)
        except Exception as error:
            print(f"{asset}: {error}")
            failed.append(asset)
            continue
        # A freshly uploaded mesh comes down gzipped (2026-11-29), which the renderer reads as "not a Roblox mesh"
        with open(path, "rb") as handle:
            content = handle.read()
        if content[:2] == b"\x1f\x8b":
            with open(path, "wb") as handle:
                handle.write(gzip.decompress(content))
    print(f"downloaded {len(wanted) - len(failed)}, failed {len(failed)} {' '.join(failed)}")
    sys.exit(1 if failed else 0)


main()
