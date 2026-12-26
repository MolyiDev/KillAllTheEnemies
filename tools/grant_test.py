"""Lets the private TEST universe use the group's own animations and sounds, 50 a request, by Open Cloud with
ROBLOX_OPEN_CLOUD_KEY from .env (the user's yes, 2026-12-25). It can grant to no other universe.

    python3 tools/grant_test.py [--dry-run] [--code] [file of ids ...]

Animations and audio play only in the experiences they are granted to, so a new one is refused in the test game (403,
"Requester does not have permission") until this has run: monsters stand still and nothing is heard. The ids are every
animation and sound in the Studios open now (Lobby, Game, AFK), those the code names, and those in the files given.
--code leaves the Studios out (listing one that plays takes minutes): enough for a new sound."""
import json
import os
import pathlib
import re
import sys
import time
import urllib.error
import urllib.request

from studio_mcp import ROOT, Studio

URL = "https://apis.roblox.com/asset-permissions-api/v1/assets/permissions"
TEST_UNIVERSE = "10793605229"
PLACES = {"lobby": 105859632802526, "game": 113327793187086, "afk": 74888852793140}
A_REQUEST = 50
FIND = """local found = {}
for _, one in game:GetDescendants() do
	local id = nil
	if one:IsA("Animation") then
		id = one.AnimationId
	elseif one:IsA("Sound") then
		id = one.SoundId
	elseif one:IsA("AudioPlayer") then
		id = one.Asset
	end
	local number = if id then string.match(id, "%d+$") else nil
	if number then
		found[number] = true
	end
end
local list = {}
for number in found do
	table.insert(list, number)
end
return list"""


def key():
    for line in open(os.path.join(ROOT, ".env")):
        if line.startswith("ROBLOX_OPEN_CLOUD_KEY="):
            return line.split("=", 1)[1].strip().strip("\"'")
    raise SystemExit("no ROBLOX_OPEN_CLOUD_KEY in .env")


def grant(ids, secret):
    body = {"subjectType": "Universe", "subjectId": TEST_UNIVERSE, "action": "Use",
            "requests": [{"assetId": int(one)} for one in ids]}
    request = urllib.request.Request(URL, data=json.dumps(body).encode(), method="PATCH",
                                     headers={"x-api-key": secret, "Content-Type": "application/json"})
    for wait in (2, 8, 30, None):
        try:
            return json.load(urllib.request.urlopen(request, timeout=60))
        except urllib.error.HTTPError as error:
            if error.code not in (429, 500, 503) or wait is None:
                raise SystemExit(f"{error.code}: {error.read().decode()[:400]}")
            time.sleep(wait)


def main():
    ids = set()
    for path in [one for one in sys.argv[1:] if not one.startswith("--")]:
        ids |= set(re.findall(r"\d{8,}", open(path).read()))
    for name, place_id in ({} if "--code" in sys.argv else PLACES).items():
        try:
            here = set(Studio(place_id, wait=5).luau(FIND) or [])
        except SystemExit as reason:
            print(f"{name}: left out ({str(reason)[:60]})")
            continue
        print(f"{name}: {len(here)}")
        ids |= here
    for path in pathlib.Path(ROOT, "src").rglob("*.luau"):
        if path.name == "Icons.luau" or path.parent.name == "paintMaps":  # images: open to every experience of ours
            continue
        # These name their clips by their numbers alone: GOOBER's, and the abilities' bodies'.
        is_bare = path.name in ("soundIds.luau", "Clips.luau", "BogCore.luau", "GargoyleCore.luau", "LichCore.luau")
        found = r"\b\d{12,16}\b" if is_bare else r"rbxassetid://(\d{8,})"
        ids |= set(re.findall(found, path.read_text()))
    ids = sorted(ids)
    print(f"{len(ids)} animations and sounds")
    if "--dry-run" in sys.argv:
        return
    secret, granted, refused = key(), 0, {}
    for start in range(0, len(ids), A_REQUEST):
        reply = grant(ids[start:start + A_REQUEST], secret)
        granted += len(reply.get("successAssetIds") or [])
        for error in reply.get("errors") or []:
            refused.setdefault(error["code"], []).append(error["assetId"])
    print(f"granted {granted}")
    for code, those in refused.items():
        print(f"{code}: {len(those)}  {those[:10]}")


if __name__ == "__main__":
    main()
