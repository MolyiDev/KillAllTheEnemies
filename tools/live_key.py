#!/usr/bin/env python3
"""The key that can change the LIVE game, kept where only root reads it, so nothing goes live unless the user types their sudo password.

    python3 tools/live_key.py             # what each key can change in the live game (never prints a key)
    python3 tools/live_key.py --lock      # the user's: paste the live key; sudo locks it
    python3 tools/live_key.py --everyday  # the user's: paste the everyday key; refused if it could change the live game
    python3 tools/live_key.py --wait      # the user's, once: the live key's password question waits for ever (sudo gives up after 5 minutes)

The everyday key (.env's ROBLOX_OPEN_CLOUD_KEY) uploads assets and changes the test universe only. A script that changes the
live game takes its key from for_live(), which asks for the password in the terminal. A Claude session has none, so it runs
such a script through `ask-terminal '<command>'`: a split opens and waits for the user. Never ask for the password in chat.
Until a key is locked, for_live() gives the everyday one, as before.
"""
import argparse
import getpass
import json
import os
import re
import shlex
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENV = ROOT / ".env"
LOCKED = Path("/etc/killallthemonsters/live-key")
READ_IT = ["/usr/bin/cat", str(LOCKED)]
# For that one command alone. Never by asking again: each time sudo gives up counts as a wrong password, and three lock the user out.
WAIT_RULE = Path("/etc/sudoers.d/killallthemonsters-wait")
WAIT = f"Cmnd_Alias KATM_LIVE_KEY = {shlex.join(READ_IT)}\nDefaults!KATM_LIVE_KEY passwd_timeout=0\n"
LIVE_UNIVERSE, TEST_UNIVERSE = "10768635421", "10793605229"
EVERYDAY = "ROBLOX_OPEN_CLOUD_KEY"
# Theirs reach no universe: assets are the group's, and a grant only lets a game play one.
NOT_A_GAMES = ("asset", "asset.audio", "asset-permissions", "legacy-asset", "user.inventory-item")
READS = ("read", "list")
# Said over the password, by the script's path (tools/): what the user is saying yes to.
WHAT = {
    "publish_live": "Publishes the Lobby, Game and AFK places, or with --files only those in that folder. Players get the new version as they join a new server.\nUndo: each place's version history on Roblox, but not once players saved in the new version.",
    "save_live": "Saves the clean Lobby, Game and AFK places as their newest SAVED version, which Studio opens next.\nPlayers get nothing new: it is not published.\nUndo: each place's version history on Roblox.",
    "configs/upload": "Changes the live game's settings, at once on every server.\nUndo: send the old value again.",
    "phone/restart": "Restarts every live server: whoever is playing is put out of their match.\nUndo: none.",
    "rtbf/templates": "Changes which saves Roblox deletes when a player asks to be forgotten.\nUndo: restore the earlier version on Roblox.",
    "localization/upload": "Reads the live game's translations; with --upload, adds the missing words.",
    "badges/publish": "Makes or changes the live game's badges, for as many Robux as --max-cost says (0 without it).\nUndo: Robux do not come back.",
    "shop/": "Makes or changes what the live game sells for Robux: prices, words, pictures or sale.\nUndo: send the old value again.",
}
unlocked = None


class DeadKey(Exception):
    pass


def everyday(name=EVERYDAY):
    """From .env alone: the shell exports a key of another game under the same name."""
    for line in ENV.read_text().splitlines() if ENV.exists() else []:
        match = re.match(rf"\s*(?:export\s+)?{name}\s*=\s*(.*)", line)
        if match and match[1].strip():
            return shlex.split(match[1], comments=True)[0]
    return None


def sudo(command, prompt, **options):
    """-k: the password is typed every time, though sudo was just used."""
    return subprocess.run(["sudo", "-k", "-p", prompt, *command], **options)


def has_terminal():
    try:
        os.close(os.open("/dev/tty", os.O_RDWR))
        return True
    except OSError:
        return False


def for_live(fallback=None):
    """The key for a change to the live game: sudo asks for the password, once a run."""
    global unlocked
    if unlocked:
        return unlocked
    if not LOCKED.exists():
        return fallback or everyday() or sys.exit(f"no {EVERYDAY} in .env")
    command = shlex.join(["python3", os.path.relpath(sys.argv[0], ROOT), *sys.argv[1:]])
    if not has_terminal():
        sys.exit("This changes the LIVE game, so the user types its password. Nothing was sent. With their yes, in the background and with no time limit:\n"
                 f"  ask-terminal {shlex.quote(command)}")
    what = next((text for name, text in WHAT.items() if f"tools/{name}" in command), "It does not say what it does: ask before you type.")
    print(f"\nThis changes the LIVE game, the one players are in.\n\n{what}\n\nCommand: {command}\nCtrl+C to stop: nothing is sent.\n", flush=True)
    try:
        answer = sudo(READ_IT, "Your sudo password, to change the LIVE game: ", stdout=subprocess.PIPE)
    except KeyboardInterrupt:
        sys.exit("\nStopped. Nothing was sent.")
    unlocked = answer.stdout.decode().strip()
    return unlocked if answer.returncode == 0 and unlocked else sys.exit("The live key stays locked. Nothing was sent.")


def about(key):
    """What Roblox says of it: whose it is ("authorizedUserId") and its scopes."""
    request = urllib.request.Request("https://apis.roblox.com/api-keys/v1/introspect", data=json.dumps({"apiKey": key}).encode(),
                                     headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=30) as answer:
            told = json.load(answer)
    except urllib.error.HTTPError as error:
        raise DeadKey(f"Roblox does not take this key ({error.code})") from None
    if not told.get("enabled") or told.get("expired"):
        raise DeadKey("Roblox says this key is off or expired")
    return told


def scopes_of(key):
    return about(key).get("scopes", [])


def universes_of(scope):
    """The universes it names; a scope that names none reaches every one."""
    named = [str(one) for one in scope.get("universeIds") or []]
    named += [str(one.get("universeId")) for one in scope.get("universeDatastores") or []]
    return named or ["*"]


def changes(scopes, universe=LIVE_UNIVERSE):
    """What the scopes can change in that universe, as "scope:operation"."""
    found = []
    for scope in scopes:
        if scope["name"] in NOT_A_GAMES or not {universe, "*"} & set(universes_of(scope)):
            continue
        found += [f"{scope['name']}:{operation}" for operation in scope.get("operations", []) if operation not in READS]
    return sorted(set(found))


def pasted(what):
    key = getpass.getpass(f"Paste {what} (nothing shows as you paste), then Enter: ").strip()
    return key or sys.exit("Nothing was pasted. Nothing was changed.")


def lock():
    key = pasted("the LIVE key")
    can = changes(scopes_of(key))
    if "universe-places:write" not in can:
        sys.exit(f"This key cannot publish the live game (universe-places, Write, on {LIVE_UNIVERSE}). Nothing was changed.")
    print("In the live game it can change:\n  " + "\n  ".join(can))
    risky = [one for one in can if "datastore" in one or "luau-execution" in one or one.endswith(":delete")]
    if risky:
        print("It does not need these, better taken off it on Roblox: " + ", ".join(risky))
    if subprocess.run(["sudo", "-k", "-n", "true"], capture_output=True).returncode == 0:
        sys.exit("sudo asks for no password on this computer, so it would lock nothing. Nothing was changed.")
    # The folder can be looked into, so the scripts see that there is a key; the key only root can read.
    keep = 'umask 077 && mkdir -p -m 755 "$(dirname "$1")" && cat > "$1.new" && mv "$1.new" "$1"'
    made = sudo(["sh", "-c", keep, "sh", str(LOCKED)], "Your sudo password, to lock it: ", input=key.encode())
    if made.returncode != 0 or not LOCKED.exists():
        sys.exit("It was not locked. Nothing was changed.")
    print("Locked: from now on a change to the live game asks for your sudo password.")


def wait_for_ever():
    print(f"Adds this rule to sudo, for reading the live key alone, so its password question never gives up:\n\n{WAIT}\nUndo: sudo rm {WAIT_RULE}\n", flush=True)
    # A rule sudo cannot read would break sudo itself: checked beside its place (a name with a dot is not read), and again once in.
    keep = """umask 337; new="$(dirname "$1")/.$(basename "$1").new"; rm -f "$new"
cat > "$new" && visudo -cf "$new" && mv -f "$new" "$1" || { rm -f "$new"; exit 1; }
visudo -c | grep -F "$1" || { rm -f "$1"; echo "sudo does not take it: removed"; exit 1; }"""
    made = sudo(["sh", "-c", keep, "sh", str(WAIT_RULE)], "Your sudo password, to add it: ", input=WAIT.encode())
    sys.exit(None if made.returncode == 0 else "It was not added. Nothing was changed.")


def replace_everyday():
    if not LOCKED.exists():
        sys.exit("Lock the live key first (--lock): without it nothing could reach the live game.")
    key = pasted("the EVERYDAY key")
    scopes = scopes_of(key)
    can = changes(scopes)
    if can:
        sys.exit("This key could change the LIVE game, so it was not taken. Take these off it, or off the live game:\n  " + "\n  ".join(can))
    missing = {"universe-places:write", "universe:write"} - set(changes(scopes, TEST_UNIVERSE))
    held = {f"{scope['name']}:{operation}" for scope in scopes for operation in scope.get("operations", [])}
    missing |= {"asset:read", "asset:write", "asset-permissions:write", "legacy-asset:manage"} - held
    if missing:
        sys.exit("It lacks what everyday work needs, so it was not taken:\n  " + "\n  ".join(sorted(missing)))
    names = {EVERYDAY, "ROBLOX_CONFIGS_API_KEY_TEST"}
    lines, written = [], set()
    for line in ENV.read_text().splitlines():
        name = line.strip().removeprefix("export ").partition("=")[0].strip()
        if name in ("ROBLOX_CONFIGS_API_KEY_PROD", "ROBLOX_CONFIGS_API_KEY"):
            continue
        if name in names:
            line = f"{name}={key}"
            written.add(name)
        lines.append(line)
    lines += [f"{name}={key}" for name in sorted(names - written)]
    fresh = ENV.with_name(".env.new")
    fresh.touch(0o600)
    fresh.write_text("\n".join(lines) + "\n")
    fresh.replace(ENV)
    print("In .env. It cannot change the live game.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--lock", action="store_true")
    parser.add_argument("--everyday", action="store_true")
    parser.add_argument("--wait", action="store_true")
    options = parser.parse_args()
    if options.lock:
        return lock()
    if options.wait:
        return wait_for_ever()
    if options.everyday:
        return replace_everyday()
    print(f"the live key: {'locked' if LOCKED.exists() else 'NOT locked yet'}")
    for name in re.findall(r"^\s*(?:export\s+)?(ROBLOX_\w*KEY\w*)=.", ENV.read_text(), re.M):
        try:
            can = changes(scopes_of(everyday(name)))
        except DeadKey as error:
            print(f"{name}: {error}")
            continue
        print(f"{name} can change in the live game: {', '.join(can) or 'nothing'}")


if __name__ == "__main__":
    try:
        main()
    except DeadKey as error:
        sys.exit(f"{error}. Nothing was changed.")
    except KeyboardInterrupt:
        sys.exit("\nStopped. Nothing was changed.")
