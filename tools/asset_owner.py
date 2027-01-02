#!/usr/bin/env python3
"""Who owns what is uploaded: the user's own account (MolyiEZ; their decision, 2026-12-28), and the group that owns the game and both
its universes are let use it. Every uploader sends with CREATOR and calls share() on what it made; nothing else is needed.

    python3 tools/asset_owner.py              # what is still to be shared, from a share that failed
    python3 tools/asset_owner.py --go         # shares it
    python3 tools/asset_owner.py --go <id>    # shares these
    python3 tools/asset_owner.py --go <id> --key ROBLOX_AUDIO_KEY_3    # a sound that account owns (tools/sounds/upload.py --group)

A universe needs its own word beside the group's, or a clip stands still and a sound is silent there. One given to a universe is
for good. Assets uploaded before that day are the group's and stay so: Roblox cannot move one, a new version of it too.
"""
import fcntl
import json
import sys
import time
import urllib.error
import urllib.request
from contextlib import contextmanager

import live_key

CREATOR = {"userId": "702304787"}
SUBJECTS = {"the group": ("Group", "34796361"), "the live game": ("Universe", live_key.LIVE_UNIVERSE), "the test game": ("Universe", live_key.TEST_UNIVERSE)}
URL = "https://apis.roblox.com/asset-permissions-api/v1/assets/permissions"
LEFT = live_key.ROOT / "Assets/not_shared.json"
# grant_live.py's list, which publish_live.py asks for before it sends anything.
LIVE_DONE = live_key.ROOT / "Assets/granted_live.json"
# Images and meshes are open to every game as they are made.
IS_FINE = ("PublicAssetCannotBeGrantedTo", "AlreadyHasAccess")


@contextmanager
def ids_in(path):
    """The list in the file, written back: several uploads run at once."""
    with open(path, "a+") as file:
        fcntl.flock(file, fcntl.LOCK_EX)
        file.seek(0)
        ids = set(json.loads(file.read() or "[]"))
        yield ids
        file.seek(0)
        file.truncate()
        json.dump(sorted(ids), file)


def grant(asset, kind, subject, key=None):
    """None once they may use it, else why not. The key is its owner's: the user's if none is given."""
    # What it is made of goes with it (a model's meshes and maps); Roblox takes that for a universe only.
    one = {"assetId": int(asset)} | ({"grantToDependencies": True} if kind == "Universe" else {})
    body = {"subjectType": kind, "subjectId": subject, "action": "Use", "requests": [one]}
    why = ""
    for wait in (3, 8, 20, None):
        request = urllib.request.Request(URL, data=json.dumps(body).encode(), method="PATCH",
                                         headers={"x-api-key": key or live_key.everyday(), "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(request, timeout=60) as answer:
                reply = json.load(answer)
            codes = [error.get("code") for error in reply.get("errors") or []]
            if int(asset) in [int(one) for one in reply.get("successAssetIds") or []] or (codes and all(code in IS_FINE for code in codes)):
                return None
            why = ", ".join(map(str, codes)) or f"an answer that says nothing: {str(reply)[:200]}"
        except urllib.error.HTTPError as error:
            why = f"{error.code} {error.read().decode(errors='replace')[:200]}"
            if error.code == 400:
                return why
        except (urllib.error.URLError, TimeoutError) as error:
            why = str(error)
        # A new asset is not known everywhere for some seconds.
        if wait:
            time.sleep(wait)
    return why


def share(asset, key=None):
    """Lets the group and both games use it. Never stops an upload: the asset is made, so its id has to be kept whatever happens here."""
    asset = str(asset)
    failed = {name: why for name, subject in SUBJECTS.items() if (why := grant(asset, *subject, key))}
    if "the live game" not in failed:
        with ids_in(LIVE_DONE) as done:
            done.add(asset)
    with ids_in(LEFT) as left:
        (left.add if failed else left.discard)(asset)
    for name, why in failed.items():
        print(f"[OWNER] {asset} is NOT shared with {name}: {why}. Later: python3 tools/asset_owner.py --go{' (with --key, its owner\'s line in .env)' if key else ''}", file=sys.stderr)
    return not failed


def main():
    ids = [one for one in sys.argv[1:] if one.isdigit()] or (json.loads(LEFT.read_text() or "[]") if LEFT.exists() else [])
    key = live_key.everyday(sys.argv[sys.argv.index("--key") + 1]) if "--key" in sys.argv else None
    print(f"{len(ids)} to share {' '.join(ids[:20])}")
    if "--go" in sys.argv:
        shared = sum(share(asset, key) for asset in ids)
        print(f"shared {shared} of {len(ids)}")
        sys.exit(shared != len(ids))


if __name__ == "__main__":
    main()
