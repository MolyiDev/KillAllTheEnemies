#!/usr/bin/env python3
"""Creates the donation tiers on Roblox (DonationsCore.TIERS): a developer product each, on sale, with its store icon,
and writes each id into EProducts (Donate<Robux>). The ids are all the donate screen waits for.

    python3 tools/shop/create_donations.py              the dry run: what is there, what would be made
    python3 tools/shop/create_donations.py --create     makes what is missing

A tier's price is read off DonationsCore. One already on Roblox is found by its name and its id used, never a second
made; one found at another price stops the run. Its picture is make.py's donate_<robux> (Assets/ui/store: the tier's
Picture over its title); a tier added there needs its icon in make.py and update_icons.py. Costs no Robux; the key is
create_bundles.py's (developer-product:read and developer-product:write).
"""

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import create_bundles as shop  # noqa: E402

CORE = shop.ROOT / "src/Global/Shared/Core/DonationsCore.luau"


def tiers():
    """Each tier's name, Robux and EProducts key, off DonationsCore.TIERS."""
    found = []
    for block in re.findall(r"table\.freeze\(\{(.*?)\}\)", CORE.read_text(), re.S):
        name = re.search(r'Name = "([^"]+)"', block)
        robux = re.search(r"Robux = (\d+)", block)
        key = re.search(r"ProductId = EProducts\.(\w+)", block)
        if name and robux and key:
            found.append((name[1], int(robux[1]), key[1]))
    if len(found) == 0:
        raise SystemExit("DonationsCore.TIERS not found: update tiers()")
    return found


def store_picture(robux):
    """make.py's icon for the tier."""
    out = shop.PICTURES / f"donate_{robux}.png"
    if not out.exists():
        raise SystemExit(f"no picture {out}: add donate_{robux} to make.py and run it")
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--create", action="store_true", help="make what is missing (a dry run without it)")
    args = parser.parse_args()
    args.retext, args.reprice, args.dry = False, False, False

    plan = []
    for name, robux, key_name in tiers():
        shop.enum_id(shop.PRODUCTS, key_name)
        title = f"Donate {robux:,} Robux"
        description = (
            f"A {name.title()} donation to support Kill All The Monsters. It gives nothing in the game but your place on "
            "the TOP DONATORS board in the lobby; the #1 donor of all time wears the Money Aura. Thank you!"
        )
        plan.append((key_name, title, robux, description, store_picture(robux)))

    key = shop.api_key(args.create)
    products = shop.listed(shop.PRODUCT_API, "developerProducts", key)
    for key_name, title, robux, description, image in plan:
        print(f"{key_name} ({robux} Robux)")
        made = shop.ensure("product", title, robux, description, image, products, key, args)
        if made and args.create:
            shop.write_id(shop.PRODUCTS, key_name, made)


if __name__ == "__main__":
    main()
