#!/usr/bin/env python3
"""Makes the achievements' badges on Roblox, the ones of catalog.json that have no id yet, and puts right the ones there
whose words the game has changed since (name, description and picture; free).

    python3 tools/badges/publish.py                              what is left, today's free ones and the cost: makes nothing
    python3 tools/badges/publish.py --create --max-cost 0        only the free ones left today
    python3 tools/badges/publish.py --create --max-cost 2500     every one left, up to that many Robux in all

Never spends more than --max-cost (0 unless given): the price and the free ones left are read from Roblox before each
badge, and each one is sent with the price it is expected to cost, so Roblox refuses it at any other. An id is written
to catalog.json and EBadges.luau the moment it exists. A creation whose answer is lost is never tried again by itself:
run this again, which first looks for badges of the same name already there, and then sends the key the lost one was sent
with (kept in catalog.json), so Roblox never charges for it twice.

Robux come out of the group's funds. The key is ROBLOX_CONFIGS_API_KEY_PROD (or ROBLOX_CONFIGS_API_KEY), from the
environment or .env, with the scope legacy-universe.badge:manage-and-spend-robux; it is never printed, and only
--create reads it.
"""
import argparse
import json
import os
import re
import shlex
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = Path(__file__).with_name("catalog.json")
ENUM = ROOT / "src/Global/Types/Enums/EBadges.luau"
KEYS = ("ROBLOX_CONFIGS_API_KEY_PROD", "ROBLOX_CONFIGS_API_KEY")
SCOPE, OPERATION = "legacy-universe.badge", "manage-and-spend-robux"
PUBLIC = "https://badges.roblox.com/v1"
CREATE = "https://apis.roblox.com/legacy-badges/v1/universes/{}/badges"
UPDATE = "https://apis.roblox.com/legacy-badges/v1/badges/{}"
ICON = "https://apis.roblox.com/legacy-publish/v1/badges/{}/icon"
PAID_BY_GROUP = 2


def api_key():
    env = ROOT / ".env"
    lines = env.read_text().splitlines() if env.exists() else []
    for name in KEYS:
        if os.environ.get(name):
            return os.environ[name]
        for line in lines:
            match = re.match(rf"\s*(?:export\s+)?{name}\s*=\s*(.*)", line)
            if match:
                return shlex.split(match[1], comments=True)[0]
    raise RuntimeError(f"No {KEYS[0]} in the environment or .env")


class Refused(RuntimeError):
    """Roblox answered no (a 4xx): nothing was made, and nothing was paid."""


def request(url, key=None, body=None, content_type=None, method=None):
    headers = {"User-Agent": "badge-publisher/1.0"}
    if key:
        headers["x-api-key"] = key
    if content_type:
        headers["Content-Type"] = content_type
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data=body, headers=headers, method=method), timeout=30) as answer:
            return json.loads(answer.read() or b"{}")
    except urllib.error.HTTPError as error:
        detail = error.read().decode(errors="replace")
        if key:
            detail = detail.replace(key, "[key]")
        kind = Refused if 400 <= error.code < 500 else RuntimeError
        raise kind(f"Roblox answered {error.code}: {detail[:800]}") from None


def price_and_free(universe):
    """What the next badge costs past the free ones, and how many free ones are left today (GMT)."""
    price = request(f"{PUBLIC}/badges/metadata")["badgeCreationPrice"]
    free = request(f"{PUBLIC}/universes/{universe}/free-badges-quota")
    if not isinstance(price, int) or price < 0 or not isinstance(free, int) or free < 0:
        raise RuntimeError(f"Roblox gave a price or a free quota this does not understand: {price}, {free}")
    return price, free


def badges_there(universe):
    found, cursor = [], None
    while True:
        query = {"limit": 100, "sortOrder": "Asc"}
        if cursor:
            query["cursor"] = cursor
        page = request(f"{PUBLIC}/universes/{universe}/badges?" + urllib.parse.urlencode(query))
        found += page["data"]
        cursor = page.get("nextPageCursor")
        if not cursor:
            return found


def save(catalog):
    """Both files, every id known: called as each one exists."""
    CATALOG.write_text(json.dumps(catalog, indent=2) + "\n")
    enum = ENUM.read_text()
    for badge in catalog["badges"]:
        if not badge["badgeId"]:
            continue
        enum, count = re.subn(rf"(\t{badge['name_in_code']} = )\d+,", rf"\g<1>{badge['badgeId']},", enum)
        if count != 1:
            raise RuntimeError(f"EBadges.luau has {count} lines for {badge['name_in_code']}: run catalog.py")
    ENUM.write_text(enum)


def reconcile(catalog, there):
    """Ids of badges that exist and were never written down, found by their name. Returns how many."""
    by_name = {}
    for badge in there:
        by_name.setdefault(badge["name"], []).append(badge["id"])
    found = 0
    for badge in catalog["badges"]:
        ids = by_name.get(badge["name"], [])
        if badge["badgeId"]:
            continue
        if len(ids) > 1:
            raise RuntimeError(f"Roblox has {len(ids)} badges named {badge['name']}: settle that by hand")
        if ids:
            badge["badgeId"] = ids[0]
            badge.pop("createKey", None)
            found += 1
    used = [badge["badgeId"] for badge in catalog["badges"] if badge["badgeId"]]
    if len(used) != len(set(used)):
        raise RuntimeError("Two achievements have the same badge id")
    return found


def check(catalog):
    for badge in catalog["badges"]:
        image = (ROOT / badge["icon"]).read_bytes()
        if not image.startswith(b"\x89PNG\r\n\x1a\n"):
            raise RuntimeError(f"{badge['icon']} is not a PNG")
        width, height = int.from_bytes(image[16:20], "big"), int.from_bytes(image[20:24], "big")
        if (width, height) != (512, 512):
            raise RuntimeError(f"{badge['icon']} is {width} x {height}, not 512 x 512")
        if len(badge["name"]) > 50 or len(badge["description"]) > 1000:
            raise RuntimeError(f"{badge['name']}: too long for Roblox (50 and 1,000 characters)")


def multipart(fields, file_field, icon):
    """The body and content type of a form of `fields` with the picture at `icon` as `file_field`."""
    boundary = uuid.uuid4().hex
    parts = [
        f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode()
        for name, value in fields.items()
    ]
    parts.append(
        f'--{boundary}\r\nContent-Disposition: form-data; name="{file_field}"; filename="badge.png"\r\n'
        "Content-Type: image/png\r\n\r\n".encode() + (ROOT / icon).read_bytes() + b"\r\n"
    )
    parts.append(f"--{boundary}--\r\n".encode())
    return b"".join(parts), f"multipart/form-data; boundary={boundary}"


def outdated(catalog, there):
    """The badges on Roblox whose words are not the game's any more."""
    live = {badge["id"]: (badge["name"], badge["description"]) for badge in there}
    return [badge for badge in catalog["badges"]
            if badge["badgeId"] in live and live[badge["badgeId"]] != (badge["name"], badge["description"])]


def repaint(names, catalog, key):
    """Only the pictures of badges already on Roblox: their words are the same, so outdated() never sees them."""
    for name in names:
        badge = next((badge for badge in catalog["badges"] if badge["name_in_code"] == name), None)
        if not badge or not badge["badgeId"]:
            raise RuntimeError(f"{name}: no such badge on Roblox")
        request(ICON.format(badge["badgeId"]), key, *multipart({}, "Files", badge["icon"]))
        print(f"{badge['name']}: {badge['badgeId']} has its new picture", flush=True)


def update(badge, key):
    """Its picture, then its words: they are what outdated() sees, so a run cut short between the two does both again."""
    try:
        request(ICON.format(badge["badgeId"]), key, *multipart({}, "Files", badge["icon"]))
    except Refused as error:
        print(f"{badge['name']}: its picture was refused ({error}).\n  Put {badge['icon']} on it by hand: Creator Hub, "
              "Engagement > Badges.")
    words = json.dumps({"name": badge["name"], "description": badge["description"]}).encode()
    request(UPDATE.format(badge["badgeId"]), key, words, "application/json", "PATCH")
    print(f"{badge['name']}: now says \"{badge['description']}\"", flush=True)


def create(catalog, badge, cost, key):
    fields = {
        "name": badge["name"],
        "description": badge["description"],
        "paymentSourceType": PAID_BY_GROUP,
        "expectedCost": cost,
        "isActive": "true",
        "idempotencyKey": badge["createKey"],
    }
    answer = request(CREATE.format(catalog["universeId"]), key, *multipart(fields, "files", badge["icon"]))
    return int(answer["id"])


def require_scope(key):
    about = request("https://apis.roblox.com/api-keys/v1/introspect", body=json.dumps({"apiKey": key}).encode(),
                    content_type="application/json")
    can = any(scope.get("name") == SCOPE and OPERATION in scope.get("operations", [])
              for scope in about.get("scopes", []))
    if not can or not about.get("enabled") or about.get("expired"):
        raise RuntimeError(f"The key is off, expired or without {SCOPE}:{OPERATION}")


def plan(left, price, free):
    print(f"\nFree: {free} left today, 5 a day. Past them: {price} Robux each.")
    days = -(-max(len(left) - free, 0) // 5)
    print(f"Everything at no cost: {free} today and 5 a day after, {days} more day(s).")
    print(f"Everything today: {max(len(left) - free, 0) * price} Robux.\n")
    for order, badge in enumerate(left):
        day = 0 if order < free else (order - free) // 5 + 1
        print(f"  {'today' if day == 0 else f'day +{day}':7} {badge['name']:20} {badge['description']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--create", action="store_true", help="make them; without it nothing is made")
    parser.add_argument("--max-cost", type=int, default=0, help="Robux this run may spend in all (0)")
    parser.add_argument("--limit", type=int, help="make at most this many")
    parser.add_argument("--pictures", nargs="+", metavar="NAME", help="put these badges' pictures on again (free), nothing else")
    args = parser.parse_args()
    if args.max_cost < 0 or (args.limit is not None and args.limit < 1):
        parser.error("--max-cost is 0 or more, --limit 1 or more")

    catalog = json.loads(CATALOG.read_text())
    universe = catalog["universeId"]
    check(catalog)
    if args.pictures:
        repaint(args.pictures, catalog, api_key())
        return
    there = badges_there(universe)
    found = reconcile(catalog, there)
    left = [badge for badge in catalog["badges"] if not badge["badgeId"]]
    changed = outdated(catalog, there)
    price, free = price_and_free(universe)
    print(f"{len(catalog['badges'])} achievements, {len(there)} badges on Roblox, {found} found again, {len(left)} to make")
    if not args.create:
        plan(left, price, free)
        for badge in changed:
            print(f"\n  to put right: {badge['name']}: {badge['description']}")
        print("\nDry run: nothing was made or written. --create makes them.")
        return

    key = api_key()
    require_scope(key)
    if found:
        save(catalog)
    for badge in changed:
        update(badge, key)
    spent = made = 0
    for badge in left:
        if args.limit and made >= args.limit:
            break
        # Asked again each time: somebody may be making badges by hand, and the day may turn.
        price, free = price_and_free(universe)
        cost = 0 if free > 0 else price
        if spent + cost > args.max_cost:
            print(f"Stopped at {args.max_cost} Robux: {len(left) - made} left.")
            break
        # Written down before it is sent: an answer lost on the way leaves the key to send it with again.
        badge.setdefault("createKey", str(uuid.uuid4()))
        save(catalog)
        try:
            badge["badgeId"] = create(catalog, badge, cost, key)
        except Refused:
            del badge["createKey"]
            save(catalog)
            raise
        del badge["createKey"]
        spent += cost
        made += 1
        save(catalog)
        print(f"{badge['name']}: {badge['badgeId']} ({cost} Robux, {spent} in all)", flush=True)
        time.sleep(1)
    print(f"Made {made} for {spent} Robux.")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError) as error:
        sys.exit(str(error))
