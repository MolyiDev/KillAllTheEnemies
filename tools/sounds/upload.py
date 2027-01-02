"""Uploads sound clips to Roblox as the user, shared with the group and both games (tools/asset_owner.py), and records their asset ids.

    python3 tools/sounds/upload.py Assets/sounds/<Group>/<Clip>/*.wav
    python3 tools/sounds/upload.py --group <clip>...    with the other accounts' keys: for when the user's quota is spent, on
                                                        their word each time (the user, 2026-12-31)
    python3 tools/sounds/upload.py --room               how many sounds each key can still upload this month

THE OTHER ACCOUNTS' KEYS are .env's ROBLOX_AUDIO_KEY_2, _3 and on: one more is one more line there, nothing here. --group takes them in
that order and goes on to the next as one is spent. A key with asset-permissions:write uploads as its own account, which then lets the
group and both games use the sound; one without it uploads as the group. Either way Roblox wants the account in the group, with a role
that may edit its experiences.

Same key, owner and Open Cloud calls as tools/rig/upload.py. The user's account has a monthly audio quota (2,000). Ids go to Assets/sounds/asset_ids.json keyed by file name, and a file already in it is uploaded as a new
version of its asset. Paste the ids into tools/sounds/Sounds.txt and run tools/sounds/build.luau.
"""
import fcntl
import itertools
import json
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "rig"))
import upload as rig  # noqa: E402
import asset_owner  # noqa: E402
import live_key  # noqa: E402

IDS = os.path.join(rig.ROOT, "Assets", "sounds", "asset_ids.json")
rig.CONTENT_TYPES.update({".wav": "audio/wav", ".mp3": "audio/mpeg", ".ogg": "audio/ogg", ".flac": "audio/flac"})


def group_keys():
    """Name -> key, in their order; a line left empty is not one yet."""
    with open(live_key.ENV) as file:
        names = re.findall(r"^\s*(ROBLOX_AUDIO_KEY_\d+)\s*=", file.read(), re.M)
    return {name: key for name in sorted(names, key=lambda name: int(name.rpartition("_")[2])) if (key := live_key.everyday(name))}


def owner_of(key):
    """Who owns what it makes, and the key that shares it (none: the user's)."""
    told = live_key.about(key)
    if any(scope["name"] == "asset-permissions" and "write" in scope.get("operations", []) for scope in told["scopes"]):
        return {"userId": str(told["authorizedUserId"])}, key
    return {"groupId": asset_owner.SUBJECTS["the group"][1]}, None


def room(key):
    """How many sounds its account can still upload, and when its month starts again."""
    user = live_key.about(key)["authorizedUserId"]
    quotas = rig.request("GET", f"https://apis.roblox.com/cloud/v2/users/{user}/asset-quotas", key)["assetQuotas"]
    audio = next(one for one in quotas if one["assetType"] == "AUDIO" and one["quotaType"] == "RATE_LIMIT_UPLOAD")
    return int(audio["capacity"]) - int(audio.get("usage", 0)), audio.get("usageResetTime", "not started")


def show_room():
    for name, key in {live_key.EVERYDAY: live_key.everyday(), **group_keys()}.items():
        try:
            left, again = room(key)
            print(f"{name}: {left} left, its month starts again {again}")
        except (live_key.DeadKey, rig.UploadError) as error:
            print(f"{name}: {error}")


def keys_with_room():
    """The key, its owner and its sharer, once for each sound they can still take."""
    for name, key in group_keys().items():
        try:
            left, again = room(key)
            owner, sharer = owner_of(key)
        except (live_key.DeadKey, rig.UploadError) as error:
            print(f"[UPLOAD] {name} passed over: {error}")
            continue
        print(f"[UPLOAD] {name}: {left} left, its month starts again {again}; owned by {owner}")
        for _ in range(left):
            yield key, owner, sharer


def main():
    if "--room" in sys.argv:
        return show_room()
    paths = [path for path in sys.argv[1:] if path != "--group"]
    if not paths:
        sys.exit("usage: python3 tools/sounds/upload.py <clip>...")
    keys = keys_with_room() if "--group" in sys.argv else itertools.repeat((*rig.env(), None))
    ids = json.load(open(IDS)) if os.path.isfile(IDS) else {}
    for path in paths:
        label = os.path.splitext(os.path.basename(path))[0]
        key, owner, sharer = next(keys, None) or sys.exit(f"every ROBLOX_AUDIO_KEY in .env is spent: stopped before {label}")
        try:
            rig.upload(key, owner, ids, label, path, "Audio", sharer)
        finally:
            # Saved after every clip, so a failure part way keeps the ids of what did go up; onto the file as it is by
            # then, so two uploads at once keep each other's.
            with open(IDS + ".lock", "w") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                kept = json.load(open(IDS)) if os.path.isfile(IDS) else {}
                if label in ids:
                    kept[label] = ids[label]
                with open(IDS + ".new", "w") as f:
                    json.dump(kept, f, indent=2)
                os.replace(IDS + ".new", IDS)


if __name__ == "__main__":
    main()
