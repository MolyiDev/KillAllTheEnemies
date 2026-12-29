#!/usr/bin/env python3
"""Publish the live places' latest SAVES to the private test universe. It can never publish to the live game.

    python3 tools/publish_test.py                 # lobby, game and afk
    python3 tools/publish_test.py lobby game      # only these
    python3 tools/publish_test.py --dry-run       # download and check, send nothing

A save is what Studio last wrote to Roblox (File > Save, the MCP's save_place or an autosave), published or not: save
first for the newest work. The file goes over byte for byte, so nothing is lost to a rewrite. One whose EPlaceIds does
not name the test places is refused: running there it would take itself for the live game and teleport into it.

The test universe's servers still on an older version are then closed (a join would land on one and measure the old
game), and the versions sent are kept in performance/bench/runs/test_versions.json, which tools/phone/run_bench.sh asks for.

The key is ROBLOX_OPEN_CLOUD_KEY in .env (asset:read, legacy-asset:manage, universe-places:write, universe:write).
"""

import argparse
import gzip
import hashlib
import json
import re
import struct
import subprocess
import sys
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
API = "https://apis.roblox.com"
VERSIONS = ROOT / "performance/bench/runs/test_versions.json"

# The only universe this ever writes to. The key could publish to the live one too, so no option takes an id.
TEST_UNIVERSE = 10793605229
# name: (live place read from, test place written to)
PLACES = {
    "lobby": (105859632802526, 98738088429658),
    "game": (113327793187086, 131663110055306),
    "afk": (74888852793140, 122709818965099),
}


def api_key() -> str:
    found = re.search(r"^\s*(?:export\s+)?ROBLOX_OPEN_CLOUD_KEY=(.*)$", (ROOT / ".env").read_text(), re.MULTILINE)
    key = found and found[1].strip().strip("\"'")
    return key or sys.exit("Set ROBLOX_OPEN_CLOUD_KEY in .env")


def send(url: str, headers: dict, data: bytes | None = None) -> bytes:
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data=data, headers=headers), timeout=300) as response:
            return response.read()
    except urllib.error.HTTPError as error:
        raise RuntimeError(f"{url.split('?')[0]} failed with {error.code}: {error.read().decode()[:300]}") from None


def download(place: int, key: str) -> bytes:
    answer = json.loads(send(f"{API}/asset-delivery-api/v1/assetId/{place}", {"x-api-key": key}))
    if "location" not in answer:
        raise RuntimeError(f"no file for {place}: {answer}")
    content = send(answer["location"], {})
    return gzip.decompress(content) if content[:2] == b"\x1f\x8b" else content


def unlz4(source: bytes, size: int) -> bytes:
    out, at = bytearray(), 0
    while at < len(source):
        token = source[at]
        at += 1
        count = token >> 4
        if count == 15:
            while True:
                more = source[at]
                at += 1
                count += more
                if more != 255:
                    break
        out += source[at : at + count]
        at += count
        if at >= len(source):
            break
        back = source[at] | source[at + 1] << 8
        at += 2
        count = (token & 15) + 4
        if count == 19:
            while True:
                more = source[at]
                at += 1
                count += more
                if more != 255:
                    break
        start = len(out) - back
        if back >= count:
            out += out[start : start + count]
        else:
            piece = bytes(out[start:])
            out += (piece * (count // back + 1))[:count]
    if len(out) != size:
        raise RuntimeError("the place file did not unpack to its own size")
    return bytes(out)


def names_test_places(content: bytes) -> bool:
    """Whether the place's scripts hold the three test ids (EPlaceIds.TEST), read from the .rbxl's Source chunks."""
    if content[:8] != b"<roblox!":
        raise RuntimeError("not a binary place file")
    wanted = {str(test).encode() for _, test in PLACES.values()}
    at = 32
    while at + 16 <= len(content):
        name, packed, size = struct.unpack_from("<4sII", content, at)
        body = content[at + 16 : at + 16 + (packed or size)]
        at += 16 + (packed or size)
        if name == b"END\0":
            break
        if name != b"PROP":
            continue
        if packed and body[:4] == b"\x28\xb5\x2f\xfd":
            body = subprocess.run(["zstd", "-dcq"], input=body, capture_output=True, check=True).stdout
        elif packed:
            body = unlz4(body, size)
        # A PROP chunk: class id, then the property's name with its length.
        if body[4:14] == struct.pack("<I", 6) + b"Source" and all(each in body for each in wanted):
            return True
    return False


def publish(name: str, key: str, is_dry: bool, folder: Path | None) -> str:
    live, test = PLACES[name]
    content = (folder / f"{name}.rbxl").read_bytes() if folder else download(live, key)
    if not names_test_places(content):
        raise RuntimeError("the latest save's EPlaceIds has no test ids: save the place in Studio, with Rojo connected")
    if is_dry:
        return f"{len(content):,} bytes, names the test places (dry run: not sent)"

    answer = json.loads(
        send(
            f"{API}/universes/v1/{TEST_UNIVERSE}/places/{test}/versions?versionType=Published",
            {"x-api-key": key, "Content-Type": "application/octet-stream"},
            content,
        )
    )
    versions = json.loads(VERSIONS.read_text()) if VERSIONS.exists() else {}
    VERSIONS.write_text(json.dumps(versions | {str(test): answer["versionNumber"]}))
    same = hashlib.sha256(download(test, key)).digest() == hashlib.sha256(content).digest()
    read = "read back identical" if same else "READ BACK DIFFERENT (Roblox may still be processing it)"
    return f"published version {answer['versionNumber']} to {test}, {len(content):,} bytes, {read}"


def close_old_servers(key: str) -> None:
    send(
        f"{API}/cloud/v2/universes/{TEST_UNIVERSE}:restartServers",
        {"x-api-key": key, "Content-Type": "application/json"},
        json.dumps({"closeAllVersions": False}).encode(),
    )


def main() -> None:
    parser = argparse.ArgumentParser(description="Publish the latest saves to the test universe.")
    parser.add_argument("places", nargs="*", metavar="place", help="lobby, game, afk (default: all)")
    parser.add_argument("--dry-run", action="store_true", help="download and check, send nothing")
    parser.add_argument("--files", type=Path, default=None, help="send <folder>/<place>.rbxl instead of the last saves")
    parser.add_argument("--under-phone", action="store_true",
                        help="publish though the phone is on a run: for a place it is not on, whose own is the newest")
    args = parser.parse_args()
    # The old servers are told to close: a run on one is sent to the lobby and its reader waits for good (2026-12-26).
    if not args.dry_run and not args.under_phone:
        if subprocess.run(["pgrep", "-f", "tools/bench/bench.py phone"], capture_output=True).returncode == 0:
            sys.exit("The phone is on a benchmark: this would close its server. After it, or --under-phone.")
    names = args.places or list(PLACES)
    unknown = [name for name in names if name not in PLACES]
    if unknown:
        sys.exit(f"No such place: {', '.join(unknown)} (lobby, game, afk)")

    key = api_key()
    is_failed = False
    with ThreadPoolExecutor(1 if not args.dry_run else len(names)) as pool:
        for name, job in [(name, pool.submit(publish, name, key, args.dry_run, args.files)) for name in names]:
            try:
                print(f"{name}: {job.result()}")
            except Exception as error:
                is_failed = True
                print(f"{name}: NOT published: {error}")
    if not args.dry_run:
        try:
            close_old_servers(key)
            print("the test universe's servers on older versions were told to close")
        except Exception as error:
            is_failed = True
            print(f"old servers NOT closed: {error}")
    sys.exit(1 if is_failed else 0)


if __name__ == "__main__":
    main()
