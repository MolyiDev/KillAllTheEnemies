#!/usr/bin/env python3
"""Publish the three places' latest SAVES to the LIVE game, which real players join. Never without the user's yes: for one
publish they asked for, or in a loop whose prompt lets a broken live game be fixed (performance/bench/LOOP.md, "The next loop").

    python3 tools/publish_live.py --dry-run                     # download and check the saves, send nothing
    python3 tools/publish_live.py --files <folder> ...          # the tested lobby.rbxl, game.rbxl, afk.rbxl, not the last saves
    python3 tools/publish_live.py --asked "the user's words"    # game, afk, then lobby, each read back
    python3 tools/publish_live.py --broken "what is broken"     # the same, for the loop's emergency

All three go together (one network between them), the Lobby last, so a new one never sends anybody into an old match. It
sends whatever is saved, everybody's work in it: read LOOP.md's list first. Each place is sent once: an answer that fails
stops it, to be looked at. "Server is busy" is a place open in Studio (2026-12-25). What was sent, and why, is kept in
performance/bench/runs/live_versions.json. Never rolled back past a version players have saved in: an older server refuses their
save. Nothing goes out while an animation or a sound of theirs is not granted to the live universe (tools/grant_live.py).
"""
import argparse
import datetime
import json
import pathlib
import re
import subprocess
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor

import grant_live
import publish_test as test

LIVE_UNIVERSE = 10768635421
ORDER = ("game", "afk", "lobby")
LOG = test.ROOT / "performance/bench/runs/live_versions.json"
LEFT = test.ROOT / "performance/bench/runs/live_not_granted.txt"


def download(place, key):
    for wait in (3, 6, 12, None):
        try:
            return test.download(place, key)
        except Exception:
            if wait is None:
                raise
            time.sleep(wait)


def not_granted(files):
    """The ids the three files play, by an instance or named in the code, that the live universe was never granted (left out of the publish of
    2026-12-27: 171 of them, for an hour and a half)."""
    ids = grant_live.in_code()
    with tempfile.TemporaryDirectory() as folder:
        paths = []
        for name, data in files.items():
            paths.append(pathlib.Path(folder, f"{name}.rbxl"))
            paths[-1].write_bytes(data)
        said = subprocess.run(["lune", "run", "tools/lune/place_media.luau", *map(str, paths)], capture_output=True, text=True, check=True, cwd=test.ROOT)
    ids |= set(re.findall(r"^\d+$", said.stdout, re.M))
    return sorted(ids - set(json.loads(pathlib.Path(grant_live.DONE).read_text())))


def main():
    options = argparse.ArgumentParser()
    options.add_argument("--dry-run", action="store_true")
    options.add_argument("--broken", default="")
    options.add_argument("--asked", default="")
    # A shared place saves by itself, other sessions' unfinished work with it: the files that were tested, kept as
    # <folder>/<place>.rbxl, go out instead of the last saves.
    options.add_argument("--files", type=pathlib.Path, default=None)
    chosen = options.parse_args()
    why = chosen.asked or chosen.broken
    if not chosen.dry_run and len(why) < 15:
        raise SystemExit('say why: --asked "the user\'s words" or --broken "what is broken in the live game"')
    key = test.api_key()
    if chosen.files:
        files = {name: (chosen.files / f"{name}.rbxl").read_bytes() for name in ORDER}
    else:
        with ThreadPoolExecutor(len(ORDER)) as pool:
            files = dict(zip(ORDER, pool.map(lambda name: download(test.PLACES[name][0], key), ORDER)))
    for name, data in files.items():
        if not test.names_test_places(data):
            raise SystemExit(f"{name}: its EPlaceIds is not this project's, nothing was sent")
        print(f"{name}: {len(data):,} bytes")
    left = not_granted(files)
    if left:
        LEFT.write_text("\n".join(left))
        raise SystemExit(f"nothing was sent: {len(left)} animations and sounds are not granted to the live universe, so they would stand still or be"
                         f" silent there. First: python3 tools/grant_live.py --first {LEFT} --go")
    print("every animation and sound of theirs is granted to the live universe")
    if chosen.dry_run:
        return
    sent = {}
    log = json.loads(LOG.read_text()) if LOG.exists() else []
    log.append({"At": datetime.datetime.now().isoformat(timespec="minutes"), "Asked": chosen.asked, "Broken": chosen.broken, "Sent": sent})
    for name in ORDER:
        place = test.PLACES[name][0]
        url = f"{test.API}/universes/v1/{LIVE_UNIVERSE}/places/{place}/versions?versionType=Published"
        answer = json.loads(test.send(url, {"x-api-key": key, "Content-Type": "application/octet-stream"}, files[name]))
        sent[name] = answer["versionNumber"]
        LOG.write_text(json.dumps(log, indent=1))
        is_same = download(place, key) == files[name]
        print(f"{name}: published version {sent[name]}, read back {'identical' if is_same else 'DIFFERENT'}", flush=True)


if __name__ == "__main__":
    main()
