#!/usr/bin/env python3
"""Publish MainConfig.json to Roblox Experience Configs (Creator Hub > Configs).

Configs live on the universe, so each universe below covers both its lobby and
its game place. By default every universe gets the upload, in order (test
first), and a later one is only touched once the earlier published
and verified.

Usage:
    python3 tools/configs/upload.py                    # test, then prod
    python3 tools/configs/upload.py Shop Codes         # only these keys
    python3 tools/configs/upload.py --only test        # one universe
    python3 tools/configs/upload.py --dry-run

Turning something off in the live game (Architecture.md, "Turning something off
live"). Each edits MainConfig.json's "Disabled" and sends that key alone:
    python3 tools/configs/upload.py --off Weapons "Eye Book"
    python3 tools/configs/upload.py --on Weapons "Eye Book"
    python3 tools/configs/upload.py --names Weapons    # how its names are spelled (no kind: every kind)
    python3 tools/configs/upload.py --live             # what is off right now, read back from Roblox
Each goes to the test universe first, then the live game; --only prod for the live game alone.

The test universe's key is ROBLOX_CONFIGS_API_KEY_TEST, from the environment or the root .env. The live game's is locked:
the user types its password (tools/live_key.py), so a Claude session runs an upload that reaches the live game as
`ask-terminal 'python3 tools/configs/upload.py ...'`, and --only test as it is. Each needs
the universe:write and universe:read scopes on its universe. With no key
names every top-level key in MainConfig.json is sent;
keys not named are left as they are (a PATCH, never an overwrite). "Disabled"
is checked first by the game's own code, run in lune (tools/lune/switches.luau):
a name the game does not have, or one that can never be turned off, stops the
whole upload before anything is sent. After
publishing, the live values are read back and compared, because Roblox can
answer a request made with a missing scope with success while ignoring it.
"""

import argparse
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import live_key  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
CONFIG_PATH = ROOT / "MainConfig.json"
ENUM_PATH = ROOT / "src/Global/Types/Enums/EConfigKeys.luau"
SWITCHES_PATH = ROOT / "tools/lune/switches.luau"
SWITCHES_KEY = "Disabled"

# Lobby and game places share one universe per environment, uploaded in this order: test stays
# first. The prod universe also holds the old game place
# (104435679031452), so a config published here is live for it too.
UNIVERSES = {
    "test": 10793605229,  # lobby 98738088429658, game 131663110055306, afk 122709818965099
    "prod": 10768635421,  # lobby 105859632802526, game 113327793187086
}

API_BASE = "https://apis.roblox.com/creator-configs-public-api/v1/configs/universes/{}/repositories/InExperienceConfig"


class ApiError(Exception):
    def __init__(self, method: str, url: str, code: int, body: str):
        super().__init__(f"{method} {url} failed with {code}: {body}")
        self.body = body


def request(method: str, url: str, api_key: str, body: dict | None = None) -> dict:
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("x-api-key", api_key)
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as response:
            text = response.read().decode()
    except urllib.error.HTTPError as error:
        raise ApiError(method, url, error.code, error.read().decode()) from None
    return json.loads(text) if text else {}


# The API docs don't say whether a JSON value reads back as an object or as a JSON string.
def decode(value):
    if isinstance(value, str):
        try:
            return json.loads(value)
        except json.JSONDecodeError:
            return value
    return value


def enum_keys() -> set[str]:
    return set(re.findall(r"^\s*(\w+) = \"\w+\",", ENUM_PATH.read_text(), re.MULTILINE))


def switches(mode: str, *args: str) -> tuple[int, str]:
    """Runs the game's own reading of "Disabled" (SwitchesCatalog), so its names are never kept twice."""
    lune = shutil.which("lune")
    if not lune:
        sys.exit("lune is not on the PATH: it checks the names in Disabled (tools/lune/switches.luau)")
    run = subprocess.run(
        [lune, "run", str(SWITCHES_PATH), str(ROOT), mode, *args], capture_output=True, text=True, cwd=ROOT
    )
    # Anything but "fine" and "here is what is wrong" is the check itself failing: never sent unchecked.
    if run.returncode not in (0, 1) or (run.returncode == 1 and (run.stderr.strip() or not run.stdout.strip())):
        sys.exit(f"Could not check Disabled:\n{run.stdout}{run.stderr}")
    return run.returncode, run.stdout.strip()


def check_switches(value) -> None:
    code, problems = switches("check", json.dumps(value))
    if code != 0:
        listed = "\n  ".join(problems.splitlines())
        sys.exit(f"Disabled is wrong, nothing was sent:\n  {listed}\nHow names are spelled: --names <Kind>")


def flip(config: dict, kind: str, name: str, is_off: bool) -> None:
    """Puts `name` in Disabled's `kind` list, or takes it out."""
    lists = config.setdefault(SWITCHES_KEY, {})
    known = {each.lower(): each for each in lists}
    kind = known.get(kind.lower(), kind)
    names = lists.setdefault(kind, [])
    if is_off and name not in names:
        names.append(name)
    elif not is_off:
        if name not in names:
            sys.exit(f"{name!r} is not in Disabled's {kind}: {', '.join(names) or 'nothing is off there'}")
        names.remove(name)


def show_off(value) -> None:
    lines = [f"  {kind}: {', '.join(names)}" for kind, names in (value or {}).items() if names]
    print("turned off:" if lines else "nothing is turned off")
    for line in lines:
        print(line)


def load_env() -> None:
    path = ROOT / ".env"
    if not path.is_file():
        return

    for line in path.read_text().splitlines():
        name, separator, value = line.strip().removeprefix("export ").partition("=")
        name = name.strip()
        if not separator or name not in (
            "ROBLOX_CONFIGS_API_KEY_TEST",
            "ROBLOX_CONFIGS_API_KEY_PROD",
            "ROBLOX_CONFIGS_API_KEY",
        ):
            continue
        parts = shlex.split(value, comments=True)
        if len(parts) != 1:
            sys.exit(f"Invalid value for {name} in .env")
        os.environ.setdefault(name, parts[0])


def api_key_for(target: str, is_writing: bool = True) -> str | None:
    key = os.environ.get(f"ROBLOX_CONFIGS_API_KEY_{target.upper()}") or os.environ.get("ROBLOX_CONFIGS_API_KEY")
    if target != "prod":
        return key
    # Reading what is live takes no password.
    return live_key.for_live(key) if is_writing else key or live_key.everyday()


def publish(target: str, api_key: str, entries: dict, message: str) -> None:
    base = API_BASE.format(UNIVERSES[target])
    draft = request("PATCH", f"{base}/draft", api_key, {"entries": entries})
    draft_hash = draft.get("draftHash")
    if not draft_hash:
        sys.exit(f"{target}: draft response had no draftHash: {draft}")

    try:
        published = request(
            "POST",
            f"{base}/publish",
            api_key,
            {"draftHash": draft_hash, "message": message, "deploymentStrategy": "Immediate"},
        )
        print(f"{target}: published {published}")
    except ApiError as error:
        # Roblox refuses to publish a draft identical to what is live.
        if "EmptyDraft" not in error.body:
            raise
        print(f"{target}: already up to date")

    live = request("GET", base, api_key).get("entries", {})
    mismatched = [key for key, value in entries.items() if decode(live.get(key)) != value]
    if mismatched:
        sys.exit(f"{target}: live values differ after publish (check the key's scopes): {', '.join(mismatched)}")
    print(f"{target}: verified {len(entries)} keys live")


def main() -> None:
    parser = argparse.ArgumentParser(description="Publish MainConfig.json to Roblox Experience Configs.")
    parser.add_argument("--only", choices=list(UNIVERSES), help="upload to one universe instead of all")
    parser.add_argument("keys", nargs="*", help="only send these top-level keys")
    parser.add_argument("--dry-run", action="store_true", help="print what would be sent and stop")
    parser.add_argument("--message", default="Upload MainConfig.json", help="version history message")
    parser.add_argument("--off", nargs=2, metavar=("KIND", "NAME"), help="turn something off in the live game")
    parser.add_argument("--on", nargs=2, metavar=("KIND", "NAME"), help="turn it back on")
    parser.add_argument("--names", nargs="?", const="", metavar="KIND", help="list the names that can be turned off")
    parser.add_argument("--live", action="store_true", help="print what is turned off in the live game now")
    args = parser.parse_args()

    if args.names is not None:
        print(switches("names", *([args.names] if args.names else []))[1] or f"There is no kind {args.names!r}")
        return

    load_env()
    if args.live:
        for target in [args.only] if args.only else list(UNIVERSES):
            api_key = api_key_for(target, is_writing=False)
            if not api_key:
                sys.exit(f"Set ROBLOX_CONFIGS_API_KEY_{target.upper()} (or ROBLOX_CONFIGS_API_KEY for all)")
            print(f"{target}: ", end="")
            try:
                show_off(decode(request("GET", API_BASE.format(UNIVERSES[target]), api_key).get("entries", {}).get(SWITCHES_KEY)))
            except ApiError as error:
                sys.exit(f"{target}: {error}")
        return

    config = json.loads(CONFIG_PATH.read_text())
    if args.off or args.on:
        if args.keys:
            sys.exit("--off and --on send Disabled alone: name no keys")
        if args.off:
            flip(config, *args.off, is_off=True)
        if args.on:
            flip(config, *args.on, is_off=False)
        args.keys = [SWITCHES_KEY]
        if args.message == parser.get_default("message"):
            parts = [f"off {args.off[0]} {args.off[1]}"] if args.off else []
            parts += [f"on {args.on[0]} {args.on[1]}"] if args.on else []
            args.message = f"Disabled: {', '.join(parts)}"
    keys = args.keys or list(config)
    missing = [key for key in keys if key not in config]
    if missing:
        sys.exit(f"Not in MainConfig.json: {', '.join(missing)}")

    # A key the game never observes would publish fine and silently do nothing.
    unknown = [key for key in keys if key not in enum_keys()]
    if unknown:
        sys.exit(f"Not in EConfigKeys: {', '.join(unknown)}")

    if SWITCHES_KEY in keys:
        check_switches(config[SWITCHES_KEY])
    entries = {key: config[key] for key in keys}
    for key, value in entries.items():
        print(f"{key:14} {len(json.dumps(value, separators=(',', ':'))):6} chars")
    if SWITCHES_KEY in entries:
        show_off(entries[SWITCHES_KEY])
    if args.dry_run:
        print("dry run: nothing was sent or written")
        return

    targets = [args.only] if args.only else list(UNIVERSES)
    # Check every key up front so a missing prod key can't strand a half-done upload.
    missing_keys = [target for target in targets if not api_key_for(target)]
    if missing_keys:
        names = ", ".join(f"ROBLOX_CONFIGS_API_KEY_{target.upper()}" for target in missing_keys)
        sys.exit(f"Set {names} (or ROBLOX_CONFIGS_API_KEY for all)")

    # Written once everything above has passed, so the file says what the live game is told.
    if args.off or args.on:
        CONFIG_PATH.write_text(json.dumps(config, indent=4, ensure_ascii=False) + "\n")
    for target in targets:
        try:
            publish(target, api_key_for(target), entries, args.message)
        except ApiError as error:
            sys.exit(f"{target}: {error}")


if __name__ == "__main__":
    main()
