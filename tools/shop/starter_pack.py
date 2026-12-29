#!/usr/bin/env python3
"""The Starter Pack's sale on Roblox. It is sold for a few days a player (ShopCore.STARTER_SECONDS), and a game pass stays
for sale on the game's page whatever the shop says, so it is sold as a developer product and its old pass is off sale
(whoever bought the pass keeps it: ShopService still reads it).

    python3 tools/shop/starter_pack.py             the dry run: what is there, what would change
    python3 tools/shop/starter_pack.py --create    makes the product (its id into EProducts), then takes the pass off sale

The price and words are ShopCore's. Costs no Robux; the key is create_bundles.py's.
"""

import argparse
import sys
import time
import urllib.error
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import create_bundles as shop  # noqa: E402

NAME = "StarterPack"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--create", action="store_true", help="make the product and take the pass off sale")
    args = parser.parse_args()
    args.retext = args.reprice = False

    title, robux, description = shop.offer_of(NAME)
    pass_id = shop.enum_id(shop.PASSES, NAME)
    shop.enum_id(shop.PRODUCTS, NAME)
    image = shop.picture("pass", "starter_pack")
    key = shop.api_key(args.create)
    products = shop.listed(shop.PRODUCT_API, "developerProducts", key)
    made = shop.ensure("product", title, robux, description, image, products, key, args)
    if made and args.create:
        shop.write_id(shop.PRODUCTS, NAME, made)

    # Only once the product is there, so the pack is never left with nothing to sell it.
    url = f"{shop.PASS_API}/{pass_id}"
    item = shop.request(f"{url}/creator", key)
    print(f"  game pass {item['name']}: {pass_id}, on sale: {item['isForSale']}")
    if not item["isForSale"]:
        return
    if not (made and args.create):
        print("    would be taken off sale")
        return
    body, content_type = shop.multipart({"isForSale": "false"})
    shop.request(url, key, body, content_type, method="PATCH")
    time.sleep(0.5)
    if shop.request(f"{url}/creator", key)["isForSale"]:
        raise RuntimeError("the pass is still on sale")
    print("    taken off sale")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, urllib.error.URLError, TimeoutError) as error:
        print(f"Stopped: {error}", file=sys.stderr)
        sys.exit(1)
