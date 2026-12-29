#!/usr/bin/env python3
"""Creates and reprices the run's products whose prices live in RunProductsCore.ROBUX: the climbing results' revive
(Revive, ReviveRun2 to 5), the DOUBLE YOUR GEMS tiers, HEAL ALL and NUKE ALL. A new one is made on sale and its id
written into EProducts over its 0; one already there is found by its name, never a second made.

    python3 tools/shop/create_run_products.py                       the dry run: what is there, what would change
    python3 tools/shop/create_run_products.py --create              makes what is missing
    python3 tools/shop/create_run_products.py --reprice             brings the prices on Roblox to the Core's

Its store picture is one of make.py's (Assets/ui/store). Costs no Robux; the key is create_bundles.py's
(developer-product:read and developer-product:write).
"""

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import create_bundles as shop  # noqa: E402

CORE = shop.ROOT / "src/Global/Shared/Core/RunProductsCore.luau"
REVIVE = "Get back on your feet and keep the run going with your squad."
DOUBLE = "Get as many Gems again as you earned this run."
# EProducts key -> (its name on Roblox, description, make.py picture).
PRODUCTS = {
    "Revive": ("Revive", REVIVE, "revive"),
    "ReviveRun2": ("Revive (2nd in a run)", REVIVE, "revive"),
    "ReviveRun3": ("Revive (3rd in a run)", REVIVE, "revive"),
    "ReviveRun4": ("Revive (4th in a run)", REVIVE, "revive"),
    "ReviveRun5": ("Revive (5th and after)", REVIVE, "revive"),
    "DoubleGemsSmall": ("Double Gems (Small)", DOUBLE, "double_gems_small"),
    "DoubleGemsMedium": ("Double Gems (Medium)", DOUBLE, "double_gems_medium"),
    "DoubleGemsLarge": ("Double Gems (Large)", DOUBLE, "double_gems_large"),
    "DoubleGemsHuge": ("Double Gems (Huge)", DOUBLE, "double_gems_huge"),
    "DoubleGemsGiant": ("Double Gems (Giant)", DOUBLE, "double_gems_giant"),
    "DoubleGemsMega": ("Double Gems (Mega)", DOUBLE, "double_gems_mega"),
    "DoubleGemsUltra": ("Double Gems (Ultra)", DOUBLE, "double_gems_ultra"),
    "HealAll": ("Heal All", "Heal your whole squad to full health and bring back everyone who is down.", "heal_all"),
    "NukeAll": ("Nuke All", "Blow up every monster on the map at once. Every kill pays you its Gold.", "nuke_all"),
}


def prices():
    """RunProductsCore.ROBUX, key -> Robux."""
    block = re.search(r"RunProductsCore\.ROBUX = table\.freeze\(\{(.*?)\}\)", CORE.read_text(), re.S)
    if not block:
        raise SystemExit("RunProductsCore.ROBUX not found: update prices()")
    return {name: int(robux) for name, robux in re.findall(r"^\t(\w+) = (\d+),", block[1], re.M)}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--create", action="store_true", help="make what is missing (a dry run without it)")
    parser.add_argument("--reprice", action="store_true", help="bring the prices on Roblox to RunProductsCore's")
    args = parser.parse_args()
    args.retext = False
    args.dry = not (args.create or args.reprice)

    robux_of = prices()
    plan = []
    for key_name, (title, description, picture) in PRODUCTS.items():
        if key_name not in robux_of:
            raise SystemExit(f"RunProductsCore.ROBUX has no {key_name}")
        shop.enum_id(shop.PRODUCTS, key_name)
        image = shop.PICTURES / f"{picture}.png"
        if not image.exists():
            raise SystemExit(f"no picture {image}")
        plan.append((key_name, title, robux_of[key_name], description, image))

    key = shop.api_key(not args.dry)
    products = shop.listed(shop.PRODUCT_API, "developerProducts", key)
    for key_name, title, robux, description, image in plan:
        print(f"{key_name} ({robux} Robux)")
        made = shop.ensure("product", title, robux, description, image, products, key, args)
        if made and args.create:
            shop.write_id(shop.PRODUCTS, key_name, made)


if __name__ == "__main__":
    main()
