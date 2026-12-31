#!/usr/bin/env python3
"""Creates the products that give somebody else what another screen than the shop sells: a slot of the locker or the emote
wheel, and the black market's weapons; and those weapons' own products (Market<Weapon>), for whoever buys one. Each price is read off its Core, where the thing itself is priced. A new one is
made on sale and its id written into EProducts over its 0, which is all the gift button waits for; one already there is
found by its name, never a second made. (A gift of a bundle or a pass is create_bundles.py's.)

    python3 tools/shop/create_gifts.py                       the dry run: what is there, what would be made
    python3 tools/shop/create_gifts.py --create [Name ...]   makes what is missing (the user's yes: 2026-12-25)
    python3 tools/shop/create_gifts.py --reprice [Name ...]  brings the prices on Roblox to the Cores'

Its store picture is make.py's gift_<icon> (Assets/ui/store). Costs no Robux; the key is create_bundles.py's.
"""

import argparse
import re
import sys
import urllib.error
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import create_bundles as shop  # noqa: E402

CORES = shop.ROOT / "src/Global/Shared/Core"


def slot_price(core, name):
    return int(re.search(rf"^\w+\.{name} = (\d+)", (CORES / core).read_text(), re.M)[1])


def record(name):
    """The weapon's tier and rarity, as its description says them."""
    for path in (shop.ROOT / "src/Global/Data/Weapons").glob("*.luau"):
        text = path.read_text()
        if f'\n\tName = "{name}",' in text:
            return re.search(r"\n\tTier = (\d)", text)[1], re.search(r'\n\tRarity = "(\w+)"', text)[1]
    raise SystemExit(f"no weapon named {name}")


def gifts():
    """EProducts' key -> (the thing's name, Robux, what it is, make.py's picture). A key that starts with Market is the thing itself, not a gift of it."""
    found = {
        "GiftOutfitSlot": (
            "Outfit Slot",
            slot_price("EquipmentCore.luau", "OUTFIT_SLOT_ROBUX"),
            "One more slot to save a whole outfit in, forever.",
            "gift_outfit_slot",
        ),
        "GiftEmoteSlot": (
            "Emote Slot",
            slot_price("EmotesCore.luau", "SLOT_ROBUX"),
            "One more slot on their emote wheel, forever.",
            "gift_emote_slot",
        ),
    }
    # A long one is on lines of its own.
    row = r'^\t\["([^"]+)"\] = \{\s*Price = (\d+),\s*Product = EProducts\.(\w+),\s*Gift = EProducts\.(\w+),?\s*\},'
    weapons = re.findall(row, (CORES / "BlackMarketCore.luau").read_text(), re.M)
    if not weapons:
        raise SystemExit("BlackMarketCore.ROBUX not found: update gifts()")
    for name, robux, own, key in weapons:
        icon = f"gift_market_{name.lower().replace(' ', '_')}"
        tier, rarity = record(name)
        found[own] = (name, int(robux), f"The {name}, a tier {tier} {rarity} weapon from the Web of Fortune. Yours to keep.", icon.removeprefix("gift_"))
        found[key] = (name, int(robux), f"The {name}, a weapon of the black market, forever.", icon)
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", help="only these (EProducts' keys)")
    parser.add_argument("--create", action="store_true", help="make what is missing (a dry run without it)")
    parser.add_argument("--reprice", action="store_true", help="bring the prices on Roblox to the Cores'")
    args = parser.parse_args()
    args.retext, args.dry = False, not (args.create or args.reprice)
    every = gifts()
    unknown = [name for name in args.names if name not in every]
    if unknown:
        raise SystemExit(f"No such gift: {', '.join(unknown)}")

    # Everything that can be wrong here is found before anything is made.
    plan = []
    for name in args.names or every:
        title, robux, description, icon = every[name]
        shop.enum_id(shop.PRODUCTS, name)
        image = shop.PICTURES / f"{icon}.png"
        if not image.exists():
            raise SystemExit(f"no picture {image}: python3 Assets/ui/store/make.py {icon}")
        if name.startswith("Gift"):
            title, description = f"Gift: {title}", f"Gift this to another player or a friend.\n\n{description}"
        plan.append((name, title, robux, description, image))

    key = shop.api_key(not args.dry)
    products = shop.listed(shop.PRODUCT_API, "developerProducts", key)
    for name, title, robux, description, image in plan:
        print(f"{name} ({robux} Robux)")
        made = shop.ensure("product", title, robux, description, image, products, key, args)
        if made and args.create:
            shop.write_id(shop.PRODUCTS, name, made)
    if args.dry:
        print("Dry run: nothing made, nothing written. --create makes it.")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, urllib.error.URLError, TimeoutError) as error:
        print(f"Stopped: {error}", file=sys.stderr)
        sys.exit(1)
