"""Restarts every server of the universe on its latest published version, through Open Cloud, so a phone joins what
was just published. Needs ROBLOX_OPEN_CLOUD_KEY in .env (universe:write; it cannot publish a place).

    python3 tools/phone/restart.py [universeId]
"""
import json
import pathlib
import re
import sys
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[2]
UNIVERSE = "10768635421"


def key():
    for line in (ROOT / ".env").read_text().splitlines():
        found = re.match(r"^ROBLOX_OPEN_CLOUD_KEY=(.*)$", line.strip())
        if found:
            return found[1].strip().strip('"').strip("'")
    sys.exit("no ROBLOX_OPEN_CLOUD_KEY in .env")


def main():
    universe = sys.argv[1] if len(sys.argv) > 1 else UNIVERSE
    request = urllib.request.Request(
        f"https://apis.roblox.com/cloud/v2/universes/{universe}:restartServers",
        data=b"{}",
        method="POST",
        headers={"x-api-key": key(), "Content-Type": "application/json"},
    )
    try:
        urllib.request.urlopen(request, timeout=60).read()
        print(f"restarted universe {universe}'s servers")
    except urllib.error.HTTPError as error:
        sys.exit(f"{error.code} {error.read()[:400].decode(errors='replace')}")


if __name__ == "__main__":
    main()
