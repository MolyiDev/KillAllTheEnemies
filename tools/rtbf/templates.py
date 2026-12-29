#!/usr/bin/env python3
"""The universe's right-to-be-forgotten templates: which DataStore keys hold one player's data, so Roblox deletes
them by itself when that player asks (docs: cloud-services/data-stores/right-to-be-forgotten).

Every key of one player's data is `userKey.Of(userId)` ("User_<id>", src/Global/Server/Utils/userKey.luau), in the
stores listed below; the old places' ProfileStore saves are "Player_<id>". A new store of one player's data gets a
line here and is published again.

Usage:
    python3 tools/rtbf/templates.py              # print the templates, send nothing
    python3 tools/rtbf/templates.py --live       # what Roblox has now
    python3 tools/rtbf/templates.py --publish    # draft, publish and read back (only on the user's yes)

Uses tools/configs/upload.py's universe and key (universe:read and universe:write; the key's owner must be allowed to
publish games). Publishing overwrites the whole list: Roblox's only undo is restoring an earlier version.
"""

import argparse
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "configs"))
import upload  # noqa: E402

ROOT = upload.ROOT
API_BASE = "https://apis.roblox.com/creator-configs-public-api/v1/configs/universes/{}/repositories/DataStoresConfig"
KEY = "User_{UserId}"
PLACES = ("Live", "Studio")


def source(path: str) -> str:
    return (ROOT / path).read_text()


# Each name is read off the code that writes it, so a renamed store fails here instead of going unmatched.
def check_sources() -> None:
    checks = {
        "src/Global/Server/Utils/userKey.luau": r'PREFIX = "User_"',
        "src/Global/Shared/Utils/Functions/getStoreName.luau": r'"KillAllTheMonsters_Studio" else "KillAllTheMonsters_Live"',
        "src/Global/Server/Services/ShopService.luau": r"\{getStoreName\(\)\}_Gifts",
        "src/Lobby/Server/Services/InvitesService.luau": r"\{getStoreName\(\)\}_Invites",
        "src/Global/Shared/Core/LeaderboardsCore.luau": r"KATM_\{place\}_Board_\{STORE_KEYS\[stat\]\}_\{period\}",
    }
    for path, pattern in checks.items():
        if not re.search(pattern, source(path)):
            sys.exit(f"{path} no longer names its store as this tool expects ({pattern}): update the templates")


def board_names() -> list[str]:
    core = source("src/Global/Shared/Core/LeaderboardsCore.luau")
    stats = re.search(r"local STORE_KEYS = table\.freeze\(\{(.*?)\}\)", core, re.S)
    periods = re.search(r"LeaderboardsCore\.PERIODS = table\.freeze\(\{(.*?)\}", core, re.S)
    if not stats or not periods:
        sys.exit("LeaderboardsCore's STORE_KEYS or PERIODS moved: update board_names")
    keys = re.findall(r'= "(\w+)"', stats.group(1))
    names = re.findall(r'"(\w+)"', periods.group(1))
    return [f"KATM_{place}_Board_{key}_{period}" for place in PLACES for key in keys for period in names]


def key_template(kind: str, store: str, pattern: str = KEY) -> dict:
    return {
        "key_template": {
            "data_store_type": kind,
            "data_store_name": store,
            "key_pattern": pattern,
            "scope_pattern": "global",
        }
    }


def templates() -> list[dict]:
    check_sources()
    standard = []
    for place in PLACES:
        profile = f"KillAllTheMonsters_{place}"
        standard += [profile, f"{profile}_Gifts", f"{profile}_Invites"]
    result = [key_template("STANDARD", name) for name in standard]
    # The old Lobby and Game places' saves, still in this universe (research/OldLobby: DataStoreServer, AfkConfig).
    result += [key_template("STANDARD", name, "Player_{UserId}") for name in ("Profiles", "AfkEarnings")]
    result += [key_template("ORDERED", name) for name in board_names()]
    if len(result) > 100:
        sys.exit(f"{len(result)} templates: Roblox takes 100 at most")
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--live", action="store_true", help="print the templates Roblox has now")
    parser.add_argument("--publish", action="store_true", help="draft, publish and read back")
    args = parser.parse_args()

    entries = {"user_data_templates": templates()}
    if not args.live and not args.publish:
        print(json.dumps(entries, indent=2))
        print(f"\n{len(entries['user_data_templates'])} templates; nothing sent (--publish sends them)")
        return

    upload.load_env()
    api_key = upload.api_key_for("prod", is_writing=args.publish)
    if not api_key:
        sys.exit("No ROBLOX_CONFIGS_API_KEY_PROD (or ROBLOX_CONFIGS_API_KEY) in the environment or .env")
    base = API_BASE.format(upload.UNIVERSES["prod"])

    if args.live:
        try:
            print(json.dumps(upload.request("GET", f"{base}/full", api_key), indent=2))
        except upload.ApiError as error:
            if "no published DataStoresConfig" not in error.body:
                raise
            print("No templates published yet: a deletion request is done by hand")
        return

    draft = upload.request("PUT", f"{base}/draft:overwrite", api_key, {"entries": entries})
    body = {"deploymentStrategy": "Immediate"}
    if draft.get("draftHash"):
        body["draftHash"] = draft["draftHash"]
    try:
        print(f"published {upload.request('POST', f'{base}/publish', api_key, body)}")
    except upload.ApiError as error:
        if "EmptyDraft" not in error.body:
            raise
        print("already up to date")

    live = upload.decode(upload.request("GET", f"{base}/full", api_key).get("entries", {}).get("user_data_templates"))
    # Read back as { variants, value }.
    if isinstance(live, dict) and "value" in live:
        live = live["value"]
    if live != entries["user_data_templates"]:
        sys.exit(f"the live templates differ from what was sent (check the key's scopes):\n{json.dumps(live, indent=2)}")
    print(f"verified {len(live)} templates live")


if __name__ == "__main__":
    main()
