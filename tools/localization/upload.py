#!/usr/bin/env python3
"""Adds the words the code translates itself (tools/localization/extract.py's list) to the game's cloud localization
table through Open Cloud, so automatic translation fills them: only the ones the table does not hold yet, never
changing or deleting a row already there (a translation written by hand stays).

    python3 tools/localization/upload.py            (from the repo root: says what it would add, adds nothing)
    python3 tools/localization/upload.py --upload   (adds them, then reads the table back to check)

The key is ROBLOX_LOCALIZATION_API_KEY or ROBLOX_OPEN_CLOUD_KEY (.env before the environment), with the scope
legacy-universe:manage on universe 10768635421; it is never printed. A key without the scope can be answered 200 with
nothing written (the docs' warning), so the table is always read back.
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import extract  # noqa: E402

ROOT = extract.ROOT
API = "https://apis.roblox.com"
UNIVERSE_ID = "10768635421"
# Rows a request (the limits answer says 300 per update, but 75 is refused as over it and 50 goes: measured
# 2026-12-20) and the longest source (entryOperationLimits.maxSourceLength, GET .../localization-table/limits).
BATCH = 50
LONGEST = 300
# 100 calls a minute for a key's owner.
PAUSE = 0.7


def key_of():
    # .env before the shell's environment: a shell can export an older key without the scope.
    found = {}
    path = os.path.join(ROOT, ".env")
    if os.path.exists(path):
        for line in open(path):
            match = re.match(r"^([A-Z0-9_]+)=(.*)$", line.strip())
            if match:
                found[match.group(1)] = match.group(2).strip().strip('"').strip("'")
    for value in (os.environ.get("ROBLOX_LOCALIZATION_API_KEY"), found.get("ROBLOX_LOCALIZATION_API_KEY"),
                  found.get("ROBLOX_OPEN_CLOUD_KEY"), os.environ.get("ROBLOX_OPEN_CLOUD_KEY")):
        if value:
            return value
    sys.exit("No key: set ROBLOX_LOCALIZATION_API_KEY or ROBLOX_OPEN_CLOUD_KEY (legacy-universe:manage)")


def call(key, method, path, body=None):
    for attempt in range(5):
        request = urllib.request.Request(
            API + path,
            data=json.dumps(body).encode() if body is not None else None,
            headers={"x-api-key": key, "Content-Type": "application/json"},
            method=method,
        )
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                text = response.read().decode()
                return json.loads(text) if text else {}
        except urllib.error.HTTPError as error:
            if error.code == 429 or error.code >= 500:
                time.sleep(2 ** attempt)
                continue
            sys.exit(f"{method} {path}: {error.code} {error.read().decode()[:300]}")
    sys.exit(f"{method} {path}: still refused after retries")


def table_of(key):
    # Answers the game's table, made only if it has none (text capture made it already).
    answer = call(key, "POST", f"/legacy-localization-tables/v1/autolocalization/games/{UNIVERSE_ID}/autolocalizationtable", {})
    return answer["autoLocalizationTableId"]


def held_sources(key, table):
    """Every source the table holds with no context (the rows T and F look up)."""
    held = set()
    cursor = ""
    while True:
        query = f"?gameId={UNIVERSE_ID}" + (f"&cursor={cursor}" if cursor else "")
        page = call(key, "GET", f"/legacy-localization-tables/v1/localization-table/tables/{table}/entries{query}")
        for entry in page.get("data") or []:
            identifier = entry.get("identifier") or {}
            if not identifier.get("context"):
                held.add(identifier.get("source"))
        cursor = page.get("nextPageCursor")
        if not cursor:
            return held
        time.sleep(PAUSE)


def main():
    is_upload = "--upload" in sys.argv[1:]
    sources, faults = extract.collect()
    if faults:
        for fault in faults:
            print(fault)
        sys.exit("Fix the templates first (extract.py --check)")
    too_long = sorted(source for source in sources if len(source) > LONGEST)
    for source in too_long:
        print(f"too long for the table ({len(source)} > {LONGEST}), left out: {source[:70]!r} ({sources[source]})")

    key = key_of()
    table = table_of(key)
    held = held_sources(key, table)
    missing = sorted(source for source in sources if source not in held and len(source) <= LONGEST)
    print(f"{len(sources)} sources, {len(held)} rows in the table, {len(missing)} to add")
    if not is_upload:
        for source in missing[:20]:
            print(f"  + {source[:80]!r}")
        if len(missing) > 20:
            print(f"  ... and {len(missing) - 20} more (--upload adds them)")
        return

    for start in range(0, len(missing), BATCH):
        batch = missing[start:start + BATCH]
        entries = [
            {
                "identifier": {"key": "", "context": "", "source": source},
                "metadata": {"example": extract.example_of(source)},
                "translations": [],
            }
            for source in batch
        ]
        call(key, "PATCH", f"/legacy-localization-tables/v1/localization-table/tables/{table}?gameId={UNIVERSE_ID}",
             {"entries": entries})
        print(f"sent {start + len(batch)} / {len(missing)}")
        time.sleep(PAUSE)

    after = held_sources(key, table)
    still = [source for source in missing if source not in after]
    print(f"read back: {len(after)} rows in the table, {len(missing) - len(still)} of {len(missing)} added")
    if still:
        for source in still[:10]:
            print(f"  not there: {source[:80]!r}")
        sys.exit(1)


if __name__ == "__main__":
    main()
