#!/usr/bin/env python3
"""Publish the three places' latest SAVES to the LIVE game, which real players join. Never without the user's yes: for one
publish they asked for, or in a loop whose prompt lets a broken live game be fixed (performance/bench/LOOP.md, "The next loop").

    python3 tools/publish_live.py --dry-run                     # download and check the saves, send nothing
    python3 tools/publish_live.py --asked "the user's words"    # game, afk, then lobby, each read back
    python3 tools/publish_live.py --broken "what is broken"     # the same, for the loop's emergency

All three go together (one network between them), the Lobby last, so a new one never sends anybody into an old match. It
sends whatever is saved, everybody's work in it: read LOOP.md's list first. Each place is sent once: an answer that fails
stops it, to be looked at. "Server is busy" is a place open in Studio (2026-12-25). What was sent, and why, is kept in
performance/bench/runs/live_versions.json. Undone from a place's version history on Roblox.
"""
import argparse
import datetime
import json
import time
from concurrent.futures import ThreadPoolExecutor

import publish_test as test

LIVE_UNIVERSE = 10768635421
ORDER = ("game", "afk", "lobby")
LOG = test.ROOT / "performance/bench/runs/live_versions.json"


def download(place, key):
    for wait in (3, 6, 12, None):
        try:
            return test.download(place, key)
        except Exception:
            if wait is None:
                raise
            time.sleep(wait)


def main():
    options = argparse.ArgumentParser()
    options.add_argument("--dry-run", action="store_true")
    options.add_argument("--broken", default="")
    options.add_argument("--asked", default="")
    chosen = options.parse_args()
    why = chosen.asked or chosen.broken
    if not chosen.dry_run and len(why) < 15:
        raise SystemExit('say why: --asked "the user\'s words" or --broken "what is broken in the live game"')
    key = test.api_key()
    with ThreadPoolExecutor(len(ORDER)) as pool:
        files = dict(zip(ORDER, pool.map(lambda name: download(test.PLACES[name][0], key), ORDER)))
    for name, data in files.items():
        if not test.names_test_places(data):
            raise SystemExit(f"{name}: its EPlaceIds is not this project's, nothing was sent")
        print(f"{name}: {len(data):,} bytes")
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
