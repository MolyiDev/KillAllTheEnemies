#!/usr/bin/env python3
"""Creates what the cosmetic boxes sell (PlanCosmeticBoxes.md 5b): the four packs of BOX SNACKS, AUTO SKIP, and the
product that gifts each. Prices are read off ShopCore. Each id is written into EProducts or EGamePasses over its 0.

    python3 tools/shop/create_snacks.py            the dry run: what is there, what would be made
    python3 tools/shop/create_snacks.py --create   makes what is missing, OFF sale (the user's yes: 2026-12-26)
    python3 tools/shop/create_snacks.py --sell     puts all ten on sale: right after the box is published live

They are made off sale because a pass shows on the game's page the moment it is on sale, before the box is there to use
it in. One already there is found by its name, never a second made. Pictures: make.py's snacks_<n>, pass_box_skip and
their gift_ copies. Costs no Robux; the key is create_bundles.py's.
"""

import argparse
import re
import sys
import time
import urllib.error
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import create_bundles as shop  # noqa: E402

SKIP = "BoxSkip"


def packs():
    """(count, Robux) of each pack, off ShopCore's snackPack calls."""
    source = shop.SHOP.read_text()
    small = [int(re.search(rf"^local {name} = (\d+)", source, re.M)[1]) for name in ("SMALL_PACK_SNACKS", "SMALL_SNACKS_ROBUX")]
    found = [tuple(small)] + [(int(a), int(b)) for a, b in re.findall(r"\tsnackPack\((\d+), (\d+)\)", source)]
    if len(found) != 4:
        raise SystemExit(f"ShopCore has {len(found)} packs of snacks, not 4: update packs()")
    return found


def plan():
    """(kind, the enum's file, its key, the name on Roblox, Robux, description, picture)."""
    rows = []
    for count, robux in packs():
        title = f"{count} Box Snacks"
        text = f"{count} Box Snacks. Each one opens any cosmetic box in the lobby. What a box gives is random: its odds are shown on its screen."
        rows.append(("product", shop.PRODUCTS, f"Snacks{count}", title, robux, text, f"snacks_{count}"))
        rows.append(("product", shop.PRODUCTS, f"GiftSnacks{count}", f"Gift: {title}", robux,
                     f"Gift {title} to another player in your server, or to a friend who has played.\n\n{text}", f"gift_snacks_{count}"))
    title, robux, text = shop.offer_of(SKIP)
    rows.append(("game pass", shop.PASSES, SKIP, title, robux, text, "pass_box_skip"))
    rows.append(("product", shop.PRODUCTS, f"Gift{SKIP}", f"Gift: {title}", robux,
                 f"Gift {title} to another player in your server, or to a friend who has played.\n\n{text}", "gift_box_skip"))
    return rows


def sell(kind, item, key):
    if item["isForSale"]:
        return
    url = f"{shop.PASS_API}/{item['gamePassId']}" if kind == "game pass" else f"{shop.PRODUCT_API}/{item['productId']}"
    body, content_type = shop.multipart({"isForSale": "true"})
    shop.request(url, key, body, content_type, method="PATCH")
    time.sleep(0.5)
    if not shop.request(f"{url}/creator", key)["isForSale"]:
        raise RuntimeError(f"{item['name']} is still off sale")
    print("    now on sale")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--create", action="store_true")
    parser.add_argument("--sell", action="store_true")
    args = parser.parse_args()
    args.retext = args.reprice = args.dry = False

    # Everything that can be wrong here is found before anything is made.
    rows = plan()
    for _, path, name, _, _, _, icon in rows:
        shop.enum_id(path, name)
        if not (shop.PICTURES / f"{icon}.png").exists():
            raise SystemExit(f"no picture: python3 Assets/ui/store/make.py {icon}")

    key = shop.api_key(args.create or args.sell)
    there = {
        "game pass": shop.listed(shop.PASS_API, "gamePasses", key),
        "product": shop.listed(shop.PRODUCT_API, "developerProducts", key),
    }
    for kind, path, name, title, robux, text, icon in rows:
        image = shop.PICTURES / f"{icon}.png"
        made = shop.ensure(kind, title, robux, text, image, there[kind], key, args, is_on_sale=False)
        if made and args.create:
            shop.write_id(path, name, made)
        if args.sell:
            if not made:
                raise RuntimeError(f"{title} is not there yet: --create first")
            sell(kind, next(item for item in there[kind] if item["name"] == title), key)
    if not args.create and not args.sell:
        print("Dry run: nothing made, nothing written. --create makes it.")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, urllib.error.URLError, TimeoutError) as error:
        print(f"Stopped: {error}", file=sys.stderr)
        sys.exit(1)
