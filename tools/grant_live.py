"""Lets the LIVE universe use the group's own animations and sounds, by Open Cloud with ROBLOX_OPEN_CLOUD_KEY from .env (the user's
yes, 2026-12-25: "for everything needed"). A grant is permanent, so it sends nothing without --go, and never an id twice (Assets/granted_live.json).

    python3 tools/grant_live.py [--go] [--first <file of ids>]

The ids are grant_test.py's: every animation and sound in the Studios open now, and those the code names. Run it before a live publish that brings
new clips or sounds: one that is refused leaves a monster standing still or a cue unheard."""
import json
import os
import pathlib
import re
import sys
import time
import urllib.error
import urllib.request

import grant_test as test
from studio_mcp import ROOT, Studio

LIVE_UNIVERSE = "10768635421"
# How many a request: one of 100 was answered 504 and 500 (2026-12-27), these go through.
A_REQUEST = 10
DONE = os.path.join(ROOT, "Assets/granted_live.json")


def in_code():
    ids = set()
    for path in pathlib.Path(ROOT, "src").rglob("*.luau"):
        if path.name == "Icons.luau" or path.parent.name == "paintMaps":  # images: open to every experience of ours
            continue
        found = r"\b\d{12,16}\b" if path.name == "soundIds.luau" else r"rbxassetid://(\d{8,})"
        ids |= set(re.findall(found, path.read_text()))
    return ids


def wanted():
    ids = in_code()
    for name, place_id in test.PLACES.items():
        try:
            here = set(Studio(place_id, wait=5).luau(test.FIND) or [])
        except SystemExit as reason:
            print(f"{name}: left out ({str(reason)[:60]})")
            continue
        print(f"{name}: {len(here)}")
        ids |= here
    return ids


def send(ids, secret):
    body = {"subjectType": "Universe", "subjectId": LIVE_UNIVERSE, "action": "Use", "requests": [{"assetId": int(one)} for one in ids]}
    for wait in (3, 10, 30, None):
        request = urllib.request.Request(test.URL, data=json.dumps(body).encode(), method="PATCH",
                                         headers={"x-api-key": secret, "Content-Type": "application/json"})
        try:
            return json.load(urllib.request.urlopen(request, timeout=60))
        except urllib.error.HTTPError as error:
            if error.code not in (429, 500, 503, 504) or wait is None:
                raise SystemExit(f"{error.code}: {error.read().decode()[:400]}")
            time.sleep(wait)


def main():
    done = set(json.load(open(DONE))) if os.path.exists(DONE) else set()
    first = set(re.findall(r"\d{8,}", open(sys.argv[sys.argv.index("--first") + 1]).read())) if "--first" in sys.argv else None
    ids = sorted((first if first is not None else wanted()) - done)
    print(f"{len(ids)} to grant, {len(done)} already")
    if "--go" not in sys.argv or not ids:
        return
    secret, refused = test.key(), {}
    for start in range(0, len(ids), A_REQUEST):
        reply = send(ids[start:start + A_REQUEST], secret)
        done |= {str(one) for one in reply.get("successAssetIds") or []}
        for error in reply.get("errors") or []:
            refused.setdefault(error["code"], []).append(error["assetId"])
        json.dump(sorted(done), open(DONE, "w"))
    print(f"granted {len(done)} in all")
    for code, those in refused.items():
        print(f"{code}: {len(those)}  {those[:10]}")


if __name__ == "__main__":
    main()
