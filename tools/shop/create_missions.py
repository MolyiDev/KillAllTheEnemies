#!/usr/bin/env python3
"""Creates and reprices the products that open a mission of the story before its level (MissionsCore.ROBUX, where the
prices live). A new one is made on sale and its id written into EProducts over its 0, which is all the mission map waits
for; one already there is found by its name, never a second made. A mission still off (Enabled false) is made only when
it is named: nobody can be sold it in the game, but its product would stand on the game's page.

    python3 tools/shop/create_missions.py                       the dry run: what is there, what would change
    python3 tools/shop/create_missions.py --create [Drill ...]  makes what is missing
    python3 tools/shop/create_missions.py --reprice             brings the prices on Roblox to the Core's

Its store picture is one of make.py's (Assets/ui/store). Costs no Robux; the key is create_bundles.py's
(developer-product:read and developer-product:write).
"""

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import create_bundles as shop  # noqa: E402

CORE = shop.ROOT / "src/Global/Shared/Core/MissionsCore.luau"
DATA = shop.ROOT / "src/Global/Data/Missions"
# Mission Name -> (its name on Roblox, description, make.py picture).
MISSIONS = {
    "Drill": (
        "Unlock Guard the Drill",
        "Play Guard the Drill now, before level {level}. Finish Break the Crystals first.",
        "mission_drill",
    ),
    "Bravo": (
        "Unlock Rescue Bravo",
        "Play Rescue Bravo now, before level {level}. Finish Guard the Drill first.",
        "mission_bravo",
    ),
    "TRex": (
        "Unlock Defeat the T-Rex",
        "Play Defeat the T-Rex now, before level {level}. Finish Rescue Bravo first.",
        "mission_trex",
    ),
}


def prices():
    """MissionsCore.ROBUX, mission Name -> Robux."""
    block = re.search(r"MissionsCore\.ROBUX = table\.freeze\(\{(.*?)\n\}\)", CORE.read_text(), re.S)
    if not block:
        raise SystemExit("MissionsCore.ROBUX not found: update prices()")
    return {name: int(robux) for name, robux in re.findall(r"^\t(\w+) = .*?Price = (\d+),", block[1], re.M)}


def record(name):
    """The mission's level and whether it is in the game."""
    text = (DATA / f"{name}.luau").read_text()
    return int(re.search(r"^\tLevel = (\d+),", text, re.M)[1]), "\n\tEnabled = true," in text


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("missions", nargs="*", help="only these (their Name)")
    parser.add_argument("--create", action="store_true", help="make what is missing (a dry run without it)")
    parser.add_argument("--reprice", action="store_true", help="bring the prices on Roblox to MissionsCore's")
    args = parser.parse_args()
    args.retext = False
    args.dry = not (args.create or args.reprice)
    unknown = [name for name in args.missions if name not in MISSIONS]
    if unknown:
        raise SystemExit(f"No such mission: {', '.join(unknown)}")

    robux_of = prices()
    plan = []
    for name, (title, description, picture) in MISSIONS.items():
        level, is_on = record(name)
        if args.missions and name not in args.missions:
            continue
        if not args.missions and not is_on:
            print(f"{name}: off in the game, left out (name it to make it)")
            continue
        key_name = f"Mission{name}"
        shop.enum_id(shop.PRODUCTS, key_name)
        image = shop.PICTURES / f"{picture}.png"
        if not image.exists():
            raise SystemExit(f"no picture {image}")
        plan.append((key_name, title, robux_of[name], description.format(level=level), image))

    key = shop.api_key(not args.dry)
    products = shop.listed(shop.PRODUCT_API, "developerProducts", key)
    for key_name, title, robux, description, image in plan:
        print(f"{key_name} ({robux} Robux)")
        made = shop.ensure("product", title, robux, description, image, products, key, args)
        if made and args.create:
            shop.write_id(shop.PRODUCTS, key_name, made)


if __name__ == "__main__":
    main()
