#!/usr/bin/env python3
"""Creates a shop bundle or pass on Roblox: its game pass and the developer product that gifts it, on sale, with their
store pictures, and writes both ids into EGamePasses and EProducts. The ids are all the shop waits for.

    python3 tools/shop/create_bundles.py                                the dry run: what is there, what would be made
    python3 tools/shop/create_bundles.py --create                       makes what is missing, every bundle of BUNDLES
    python3 tools/shop/create_bundles.py --create GargoyleBundle        one of them
    python3 tools/shop/create_bundles.py --create --off-sale DragonBundle   made, but nobody can buy it yet: for a class the live
                                                                        game has not got (its page on Roblox sells at once)
    python3 tools/shop/create_bundles.py --sale DragonBundle            puts it on sale, as the update that has it goes live
    python3 tools/shop/create_bundles.py --reprice WitchBundle          puts a price changed in ShopCore on Roblox
    python3 tools/shop/create_bundles.py --retext WitchBundle           a changed description (--dry: only says)

A bundle's name, price and description are read off its offer in ShopCore.OFFERS, so a price is changed there first.
One already on Roblox is found by its name and its id used, never a second made; one found at another price stops the
run, as somebody set it by hand, unless --reprice names it. Each id is written the moment it exists. A create is never
sent twice: if one times out it may still have gone through, so run again and it is found by name.

Costs no Robux. A change takes the live key, whose password the user types (tools/live_key.py: run it through
ask-terminal); a dry run reads with ROBLOX_OPEN_CLOUD_KEY. The scopes are game-pass:read,
game-pass:write, developer-product:read and developer-product:write on the universe; it is never printed. Free trials
stay off: during one UserOwnsGamePassAsync says the pass is owned, and ShopService gives a pass's contents for good.
"""

import argparse
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import live_key  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SHOP = ROOT / "src/Global/Shared/Core/ShopCore.luau"
PASSES = ROOT / "src/Global/Types/Enums/EGamePasses.luau"
PRODUCTS = ROOT / "src/Global/Types/Enums/EProducts.luau"
PICTURES = ROOT / "Assets/ui/store"
UNIVERSE = 10768635421
PASS_API = f"https://apis.roblox.com/game-passes/v1/universes/{UNIVERSE}/game-passes"
PRODUCT_API = f"https://apis.roblox.com/developer-products/v2/universes/{UNIVERSE}/developer-products"

# Offer (ShopCore's Name) -> its pictures' name in Assets/ui/store (pass_<name>.png, gift_<name>.png: make.py).
BUNDLES = {
    "GargoyleBundle": "gargoyle_bundle",
    "BogMonsterBundle": "mandrake_bundle",
    "WitchBundle": "witch_bundle",
    "DragonBundle": "dragon_bundle",
    "SlimeBundle": "slime_bundle",
    "DoubleShards": "double_shards",
    "DoubleGems": "double_gems",
    "DoubleXp": "double_xp",
    "Luck": "luck",
    "Vip": "vip",
    "ArsenalBundle": "arsenal_bundle",
    "MinotaurBundle": "minotaur_bundle",
    "LichBundle": "lich_bundle",
    "SharkLauncher": "shark_launcher",
    "ExtraSpin": "extra_spin",
    "ExtraBrew": "extra_brew",
    "PotionSlot": "potion_slot",
    "Colors": "colors",
}


def api_key(is_changing):
    key = live_key.for_live() if is_changing else live_key.everyday()
    return key or sys.exit("Missing ROBLOX_OPEN_CLOUD_KEY in .env")


def request(url, key, body=None, content_type=None, method=None):
    headers = {"x-api-key": key, "User-Agent": "shop-tool/1.0"}
    if content_type:
        headers["Content-Type"] = content_type
    call = urllib.request.Request(url, data=body, headers=headers, method=method or ("POST" if body else "GET"))
    try:
        with urllib.request.urlopen(call, timeout=60) as response:
            return json.loads(response.read() or b"{}")
    except urllib.error.HTTPError as error:
        detail = error.read().decode(errors="replace").replace(key, "[key]")
        raise RuntimeError(f"Roblox HTTP {error.code}: {detail[:1000]}") from None


def multipart(fields, image=None):
    boundary = uuid.uuid4().hex
    chunks = [
        f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode()
        for name, value in fields.items()
    ]
    if not image:
        return b"".join(chunks) + f"--{boundary}--\r\n".encode(), f"multipart/form-data; boundary={boundary}"
    chunks.append(
        f'--{boundary}\r\nContent-Disposition: form-data; name="imageFile"; filename="icon.png"\r\n'
        "Content-Type: image/png\r\n\r\n".encode()
        + image
        + f"\r\n--{boundary}--\r\n".encode()
    )
    return b"".join(chunks), f"multipart/form-data; boundary={boundary}"


def listed(url, field, key):
    found, token = [], None
    while True:
        page = request(f"{url}/creator?pageSize=50" + (f"&pageToken={urllib.parse.quote(token)}" if token else ""), key)
        found += page.get(field, [])
        token = page.get("nextPageToken")
        if not token:
            return found


def offer_of(name):
    """The offer's title, price and description, off its pass() call or its block in ShopCore.OFFERS."""
    source = SHOP.read_text()
    passed = re.search(rf'\bpass\(\s*"{name}",\s*"([^"]+)",\s*(\d+),\s*"((?:[^"\\]|\\.)*)"', source)
    if passed:
        return passed[1].title().replace("Xp", "XP").replace("Vip", "VIP"), int(passed[2]), passed[3].replace("\\n", "\n")
    start = source.find(f'Name = "{name}",')
    if start < 0:
        raise SystemExit(f"ShopCore has no offer {name}")
    block = source[start:]
    block = block[: block.index("Contents = {")]
    title = re.search(r'\bTitle = "([^"]+)"', block)[1]
    subtitle = re.search(r'\bSubtitle = "([^"]+)"', block)
    description = re.search(r'\bDescription = "((?:[^"\\]|\\.)*)"', block)[1].replace("\\n", "\n")
    robux = int(re.search(r"\bRobux = (\d+)", block)[1])
    return " ".join([title] + ([subtitle[1]] if subtitle else [])).title(), robux, description


def picture(kind, name):
    path = PICTURES / f"{kind}_{name}.png"
    data = path.read_bytes() if path.exists() else b""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit(f"No picture at {path}: python3 Assets/ui/store/make.py {kind}_{name}")
    if len(data) > 5 * 1024 * 1024:
        raise SystemExit(f"{path} is over Roblox's 5 MB")
    return path


def enum_id(path, name):
    match = re.search(rf"^\t{name} = (\d+),", path.read_text(), re.M)
    if not match:
        raise SystemExit(f"{path.name} has no {name}")
    return int(match[1])


def write_id(path, name, value):
    """Writes the id over the 0, read again just before: the file is shared with whoever else is editing."""
    have = enum_id(path, name)
    if have == value:
        return
    if have != 0:
        raise RuntimeError(f"{path.name}'s {name} is {have}, not {value}: resolve by hand")
    text = path.read_text()
    path.write_text(re.sub(rf"^\t{name} = 0,", f"\t{name} = {value},", text, count=1, flags=re.M))
    print(f"  wrote {path.name} {name} = {value}")


def update(kind, item, field, value, key, is_dry):
    """Puts `value` in `field` ("price", "description" or "isForSale") of a pass or product that is there, and reads it back."""
    def read(config):
        return config["priceInformation"]["defaultPriceInRobux"] if field == "price" else config[field]

    had = read(item)
    if had == value:
        return
    print(f"    {field}: {had!r}\n      -> {value!r}{' (dry)' if is_dry else ''}")
    if is_dry:
        return
    if field == "price" and item.get("isManagedPricingEnabled"):
        raise RuntimeError(f"{item['name']}'s price is managed by Roblox: turn that off first")
    url = f"{PASS_API}/{item['gamePassId']}" if kind == "game pass" else f"{PRODUCT_API}/{item['productId']}"
    body, content_type = multipart({field: str(value).lower() if isinstance(value, bool) else value})
    request(url, key, body, content_type, method="PATCH")
    time.sleep(0.5)
    if read(request(f"{url}/creator", key)) != value:
        raise RuntimeError(f"{item['name']}'s {field} did not change")


def ensure(kind, title, robux, description, image, existing, key, args, is_on_sale=True):
    """The id of the pass or product named `title`: the one there, else made now (None in a dry run)."""
    id_field = "gamePassId" if kind == "game pass" else "productId"
    found = [item for item in existing if item["name"] == title]
    if len(found) > 1:
        raise RuntimeError(f"{len(found)} are named {title}: resolve by hand")
    if found:
        item = found[0]
        price = item.get("priceInformation", {}).get("defaultPriceInRobux")
        print(f"  {kind} {title}: there already, {item[id_field]}, {price} Robux, on sale: {item['isForSale']}")
        if getattr(args, "sale", False):
            update(kind, item, "isForSale", True, key, args.dry)
        if args.retext:
            update(kind, item, "description", description, key, args.dry)
        if args.reprice:
            update(kind, item, "price", robux, key, args.dry)
        elif price != robux:
            raise RuntimeError(f"{title} is {price} Robux on Roblox and {robux} in ShopCore: make them agree first")
        return item[id_field]
    if not args.create:
        print(f"  {kind} {title}: would be made at {robux} Robux, with {image.relative_to(ROOT)}")
        print("    " + description.replace("\n", "\n    "))
        return None

    fields = {
        "name": title,
        "description": description,
        "price": robux,
        "isForSale": "true" if is_on_sale and not getattr(args, "off_sale", False) else "false",
        "isManagedPricingEnabled": "false",
    }
    if kind == "game pass":
        fields["isTrialEnabled"] = "false"
    body, content_type = multipart(fields, image.read_bytes())
    made = request(PASS_API if kind == "game pass" else PRODUCT_API, key, body, content_type)
    print(f"  {kind} {title}: made, {made[id_field]}, {robux} Robux{', OFF SALE' if getattr(args, "off_sale", False) else ''}")
    time.sleep(0.5)
    return made[id_field]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("bundles", nargs="*", help="offers by ShopCore's Name; all of BUNDLES when none is given")
    parser.add_argument("--create", action="store_true", help="make what is missing (a dry run without it)")
    parser.add_argument("--off-sale", action="store_true", help="with --create: made, but not on sale")
    parser.add_argument("--sale", action="store_true", help="put the bundles named on sale")
    parser.add_argument("--reprice", action="store_true", help="bring the prices on Roblox to ShopCore's")
    parser.add_argument("--retext", action="store_true", help="bring the descriptions on Roblox to ShopCore's")
    parser.add_argument("--dry", action="store_true", help="with --reprice, --retext or --sale: only say what would change")
    args = parser.parse_args()
    is_changing = args.reprice or args.retext or args.sale
    if is_changing and not args.bundles:
        raise SystemExit("--reprice, --retext and --sale need the bundles named")
    names = args.bundles or list(BUNDLES)
    for name in names:
        if name not in BUNDLES:
            raise SystemExit(f"{name} is not one of {', '.join(BUNDLES)}")

    # Everything that can be wrong here is found before anything is made.
    plan = []
    for name in names:
        title, robux, description = offer_of(name)
        enum_id(PASSES, name), enum_id(PRODUCTS, f"Gift{name}")
        plan.append((name, title, robux, description, picture("pass", BUNDLES[name]), picture("gift", BUNDLES[name])))

    key = api_key((args.create or is_changing) and not args.dry)
    passes = listed(PASS_API, "gamePasses", key)
    products = listed(PRODUCT_API, "developerProducts", key)
    for name, title, robux, description, pass_image, gift_image in plan:
        print(f"{name} ({title}, {robux} Robux)")
        pass_id = ensure("game pass", title, robux, description, pass_image, passes, key, args)
        if pass_id and args.create:
            write_id(PASSES, name, pass_id)
        gift_text = f"Gift {title} to another player in your server, or to a friend who has played.\n\n{description}"
        gift_id = ensure("product", f"Gift: {title}", robux, gift_text, gift_image, products, key, args)
        if gift_id and args.create:
            write_id(PRODUCTS, f"Gift{name}", gift_id)
    if not args.create and not is_changing:
        print("Dry run: nothing made, nothing written. --create makes it.")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, urllib.error.URLError, TimeoutError) as error:
        print(f"Stopped: {error}", file=sys.stderr)
        sys.exit(1)
