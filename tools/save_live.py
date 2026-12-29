#!/usr/bin/env python3
"""Put place files up as the newest SAVED version of the live places, published to nobody: what Studio opens next. For after
tools/publish_live.py --files, whose files become the newest version and hide the last saves (2026-12-28).

    python3 tools/save_live.py <folder> --dry-run          # <folder>/<place>.rbxl: checks, sends nothing
    ask-terminal 'python3 tools/save_live.py <folder>'     # the user's password; game, afk, then lobby

Nothing is sent when a place's newest version is not the one players have: somebody saved since, and this would hide it.
After each one the version players have is read again, and anything but the same number stops it. Nobody may have the
places open in Studio meanwhile.
"""
import argparse
import json
import pathlib
import sys
import time

import live_key
import publish_test as test

LIVE_UNIVERSE = 10768635421
ORDER = ("game", "afk", "lobby")
# A saved version. Never the other word: that one hands unfinished work to every player.
KIND = "Saved"


def versions(place, key):
    """The newest version's number, and the number of the one players have."""
    url = f"{test.API}/assets/v1/assets/{place}/versions?maxPageSize=20"
    found = json.loads(test.send(url, {"x-api-key": key}))["assetVersions"]
    numbers = [(int(one["path"].rsplit("/", 1)[1]), one.get("published", False)) for one in found]
    return numbers[0][0], next((number for number, is_live in numbers if is_live), None)


def main():
    options = argparse.ArgumentParser()
    options.add_argument("folder", type=pathlib.Path)
    options.add_argument("--dry-run", action="store_true")
    chosen = options.parse_args()
    key = test.api_key()
    files = {name: (chosen.folder / f"{name}.rbxl").read_bytes() for name in ORDER}
    playing = {}
    for name, content in files.items():
        if not test.names_test_places(content):
            sys.exit(f"{name}: its EPlaceIds is not this project's, nothing was sent")
        newest, playing[name] = versions(test.PLACES[name][0], key)
        print(f"{name}: {len(content):,} bytes; players have version {playing[name]}, the newest is {newest}")
        if newest != playing[name]:
            sys.exit(f"{name}: somebody saved it since the publish, nothing was sent")
    if chosen.dry_run:
        return
    live = live_key.for_live()
    for name in ORDER:
        place = test.PLACES[name][0]
        url = f"{test.API}/universes/v1/{LIVE_UNIVERSE}/places/{place}/versions?versionType={KIND}"
        answer = json.loads(test.send(url, {"x-api-key": live, "Content-Type": "application/octet-stream"}, files[name]))
        number = answer["versionNumber"]
        time.sleep(3)
        newest, now_playing = versions(place, key)
        is_same = test.download(place, key) == files[name]
        print(f"{name}: saved as version {number}, read back {'identical' if is_same else 'DIFFERENT'}; players still have"
              f" {now_playing}", flush=True)
        if now_playing != playing[name] or newest != number:
            sys.exit(f"STOPPED: players had {playing[name]} and the newest should be {number}, it is {newest}. Look before anything else.")


if __name__ == "__main__":
    main()
