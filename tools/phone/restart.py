"""Restarts the servers of the universe that run an older version, through Open Cloud, so a phone joins what was just
published: every place's, or only those of the place ids named (the Game's left out, nobody loses a run). The live
game's takes the live key's password (tools/live_key.py), the test game's the everyday key.

    python3 tools/phone/restart.py [universeId] [placeId ...]
"""
import json
import pathlib
import sys
import urllib.error
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import live_key  # noqa: E402

UNIVERSE = "10768635421"


def main():
    universe = sys.argv[1] if len(sys.argv) > 1 else UNIVERSE
    # An id that is no number stops here: with none named, every place would restart.
    places = [int(place) for place in sys.argv[2:]]
    key = live_key.everyday() if universe == live_key.TEST_UNIVERSE else live_key.for_live()
    if not key:
        sys.exit("no ROBLOX_OPEN_CLOUD_KEY in .env")
    request = urllib.request.Request(
        f"https://apis.roblox.com/cloud/v2/universes/{universe}:restartServers",
        data=json.dumps({"placeIds": places} if places else {}).encode(),
        method="POST",
        headers={"x-api-key": key, "Content-Type": "application/json"},
    )
    try:
        urllib.request.urlopen(request, timeout=60).read()
        print(f"restarted universe {universe}'s servers: {places or 'every place'}")
    except urllib.error.HTTPError as error:
        sys.exit(f"{error.code} {error.read()[:400].decode(errors='replace')}")


if __name__ == "__main__":
    main()
