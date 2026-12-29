#!/usr/bin/env python3
"""Creates the emote wheel's slot (EmotesCore.SLOT_ROBUX, bought again for each) and writes its id into EProducts.EmoteSlot over its 0;
one already there is found by its name, never a second made.

    python3 tools/shop/create_emote_slot.py              the dry run
    python3 tools/shop/create_emote_slot.py --create     makes it (the user's yes: 2026-12-25)
    python3 tools/shop/create_emote_slot.py --reprice    brings its price on Roblox to the Core's

Costs no Robux; the key is create_bundles.py's.
"""
import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import create_bundles as shop  # noqa: E402

CORE = shop.ROOT / "src/Global/Shared/Core/EmotesCore.luau"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--create", action="store_true")
    parser.add_argument("--reprice", action="store_true")
    args = parser.parse_args()
    args.retext, args.dry = False, not (args.create or args.reprice)
    robux = int(re.search(r"^EmotesCore\.SLOT_ROBUX = (\d+)", CORE.read_text(), re.M)[1])
    image = shop.PICTURES / "emote_slot.png"
    if not image.exists():
        raise SystemExit(f"no picture {image}: python3 Assets/ui/store/make.py emote_slot")
    print("EProducts.EmoteSlot is", shop.enum_id(shop.PRODUCTS, "EmoteSlot"))
    key = shop.api_key(not args.dry)
    products = shop.listed(shop.PRODUCT_API, "developerProducts", key)
    made = shop.ensure("product", "Emote Slot", robux, "One more slot on your emote wheel, forever.", image, products, key, args)
    if made and args.create:
        shop.write_id(shop.PRODUCTS, "EmoteSlot", made)


if __name__ == "__main__":
    main()
