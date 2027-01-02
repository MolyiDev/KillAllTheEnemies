#!/usr/bin/env python3
"""Sets every pass's and product's store picture on Roblox from Assets/ui/store (make.py's icons).

    python3 tools/shop/update_icons.py              the dry run: what would change, prices against make.py's JUICE
    python3 tools/shop/update_icons.py --update     sends the pictures
    python3 tools/shop/update_icons.py --update pass_vip gems_small    those icons alone
    python3 tools/shop/update_icons.py --update --changed-from Assets/ui/store/before_remade_icons
                                                    those that no longer look as in that folder (kept before make.py ran)

Each icon is matched to its pass or product by the id in EGamePasses or EProducts (ICONS below). Only the picture is
sent: name, price, description and sale stay as they are. One off sale is left alone. Costs no Robux. The key is
create_bundles.py's (ROBLOX_OPEN_CLOUD_KEY with game-pass:write and developer-product:write).
"""

import argparse
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import create_bundles as shop  # noqa: E402
from PIL import Image, ImageChops  # noqa: E402

sys.path.insert(0, str(shop.PICTURES))
import make  # noqa: E402

# make.py's icon -> ("pass" or "product", its key in EGamePasses or EProducts). An entry whose name is no icon of its
# own takes a third, the make.py icon it shares (the revives that climb through a run).
ICONS = {
    "revive": ("product", "Revive"),
    "revive_run2": ("product", "ReviveRun2", "revive"),
    "revive_run3": ("product", "ReviveRun3", "revive"),
    "revive_run4": ("product", "ReviveRun4", "revive"),
    "revive_run5": ("product", "ReviveRun5", "revive"),
    "quick_revive": ("product", "QuickRevive"),
    "charge_ultimate": ("product", "ChargeUltimate"),
    "double_gems_small": ("product", "DoubleGemsSmall"),
    "double_gems_medium": ("product", "DoubleGemsMedium"),
    "double_gems_large": ("product", "DoubleGemsLarge"),
    "double_gems_huge": ("product", "DoubleGemsHuge"),
    "double_gems_giant": ("product", "DoubleGemsGiant"),
    "double_gems_mega": ("product", "DoubleGemsMega"),
    "double_gems_ultra": ("product", "DoubleGemsUltra"),
    "gold_pack_small": ("product", "GoldPackSmall"),
    "gold_pack_large": ("product", "GoldPackLarge"),
    "extra_spin": ("product", "ExtraSpin"),
    "extra_brew": ("product", "ExtraBrew"),
    "market_restock": ("product", "MarketRestock"),
    "mission_drill": ("product", "MissionDrill"),
    "mission_bravo": ("product", "MissionBravo"),
    "mission_trex": ("product", "MissionTRex"),
    "mythic_chest": ("product", "MythicChest"),
    "outfit_slot": ("product", "OutfitSlot"),
    "emote_slot": ("product", "EmoteSlot"),
    "heal_all": ("product", "HealAll"),
    "nuke_all": ("product", "NukeAll"),
    "gems_small": ("product", "GemsSmall"),
    "gems_medium": ("product", "GemsMedium"),
    "gems_large": ("product", "GemsLarge"),
    "gems_huge": ("product", "GemsHuge"),
    "gems_mega": ("product", "GemsMega"),
    "gift_gems_small": ("product", "GiftGemsSmall"),
    "gift_gems_medium": ("product", "GiftGemsMedium"),
    "gift_gems_large": ("product", "GiftGemsLarge"),
    "gift_gems_huge": ("product", "GiftGemsHuge"),
    "gift_gems_mega": ("product", "GiftGemsMega"),
    "gift_starter_pack": ("product", "GiftStarterPack"),
    "gift_arsenal_bundle": ("product", "GiftArsenalBundle"),
    "gift_minotaur_bundle": ("product", "GiftMinotaurBundle"),
    "gift_lich_bundle": ("product", "GiftLichBundle"),
    "gift_gargoyle_bundle": ("product", "GiftGargoyleBundle"),
    "gift_mandrake_bundle": ("product", "GiftBogMonsterBundle"),
    "gift_witch_bundle": ("product", "GiftWitchBundle"),
    "gift_dragon_bundle": ("product", "GiftDragonBundle"),
    "gift_slime_bundle": ("product", "GiftSlimeBundle"),
    "gift_shark_launcher": ("product", "GiftSharkLauncher"),
    "gift_double_gems": ("product", "GiftDoubleGems"),
    "gift_double_xp": ("product", "GiftDoubleXp"),
    "gift_double_shards": ("product", "GiftDoubleShards"),
    "gift_extra_spin": ("product", "GiftExtraSpin"),
    "gift_vip": ("product", "GiftVip"),
    "gift_luck": ("product", "GiftLuck"),
    "gift_potion_slot": ("product", "GiftPotionSlot"),
    "gift_extra_brew": ("product", "GiftExtraBrew"),
    "gift_level_pass": ("product", "GiftLevelPass"),
    "pass_double_gems": ("pass", "DoubleGems"),
    "pass_double_xp": ("pass", "DoubleXp"),
    "pass_double_shards": ("pass", "DoubleShards"),
    "pass_extra_spin": ("pass", "ExtraSpin"),
    "pass_vip": ("pass", "Vip"),
    "pass_luck": ("pass", "Luck"),
    "pass_potion_slot": ("pass", "PotionSlot"),
    "pass_extra_brew": ("pass", "ExtraBrew"),
    "pass_level_pass": ("pass", "LevelPass"),
    # Sold by its product; its old pass is off sale (tools/shop/starter_pack.py).
    "starter_pack": ("product", "StarterPack", "pass_starter_pack"),
    "pass_arsenal_bundle": ("pass", "ArsenalBundle"),
    "pass_minotaur_bundle": ("pass", "MinotaurBundle"),
    "pass_lich_bundle": ("pass", "LichBundle"),
    "pass_gargoyle_bundle": ("pass", "GargoyleBundle"),
    "pass_mandrake_bundle": ("pass", "BogMonsterBundle"),
    "pass_witch_bundle": ("pass", "WitchBundle"),
    "pass_dragon_bundle": ("pass", "DragonBundle"),
    "pass_slime_bundle": ("pass", "SlimeBundle"),
    "pass_shark_launcher": ("pass", "SharkLauncher"),
    "pass_colors": ("pass", "Colors"),
    "gift_colors": ("product", "GiftColors"),
    "snacks_3": ("product", "Snacks3"),
    "snacks_8": ("product", "Snacks8"),
    "snacks_17": ("product", "Snacks17"),
    "snacks_38": ("product", "Snacks38"),
    "gift_snacks_3": ("product", "GiftSnacks3"),
    "gift_snacks_8": ("product", "GiftSnacks8"),
    "gift_snacks_17": ("product", "GiftSnacks17"),
    "gift_snacks_38": ("product", "GiftSnacks38"),
    "pass_box_skip": ("pass", "BoxSkip"),
    "gift_box_skip": ("product", "GiftBoxSkip"),
    "extra_spin_3": ("product", "ExtraSpin3"),
    "extra_spin_5": ("product", "ExtraSpin5"),
    "extra_brew_3": ("product", "ExtraBrew3"),
    "extra_brew_5": ("product", "ExtraBrew5"),
    "extra_brew_10": ("product", "ExtraBrew10"),
    "run_weapon": ("product", "RunWeapon"),
    "market_fireball": ("product", "MarketFireball"),
    "market_hand_crossbow": ("product", "MarketHandCrossbow"),
    "market_spatula": ("product", "MarketSpatula"),
    "market_whip": ("product", "MarketWhip"),
    "market_boombox": ("product", "MarketBoombox"),
    "market_dice_cup": ("product", "MarketDiceCup"),
    "market_freeze_ray": ("product", "MarketFreezeRay"),
    "market_lightning_staff": ("product", "MarketLightningStaff"),
    "market_electric_guitar": ("product", "MarketElectricGuitar"),
    "market_harpoon_gun": ("product", "MarketHarpoonGun"),
    "market_laser_cannon": ("product", "MarketLaserCannon"),
    "market_eye_book": ("product", "MarketEyeBook"),
    "market_boxing_gloves": ("product", "MarketBoxingGloves"),
    "market_katana": ("product", "MarketKatana"),
    "market_jackhammer": ("product", "MarketJackhammer"),
    "market_vacuum": ("product", "MarketVacuum"),
    "market_twin_smgs": ("product", "MarketTwinSmgs"),
    "market_twin_miniguns": ("product", "MarketTwinMiniguns"),
    "market_drum_sticks": ("product", "MarketDrumSticks"),
    "gift_outfit_slot": ("product", "GiftOutfitSlot"),
    "gift_emote_slot": ("product", "GiftEmoteSlot"),
    "gift_market_fireball": ("product", "GiftMarketFireball"),
    "gift_market_hand_crossbow": ("product", "GiftMarketHandCrossbow"),
    "gift_market_spatula": ("product", "GiftMarketSpatula"),
    "gift_market_whip": ("product", "GiftMarketWhip"),
    "gift_market_boombox": ("product", "GiftMarketBoombox"),
    "gift_market_dice_cup": ("product", "GiftMarketDiceCup"),
    "gift_market_freeze_ray": ("product", "GiftMarketFreezeRay"),
    "gift_market_lightning_staff": ("product", "GiftMarketLightningStaff"),
    "gift_market_electric_guitar": ("product", "GiftMarketElectricGuitar"),
    "gift_market_harpoon_gun": ("product", "GiftMarketHarpoonGun"),
    "gift_market_laser_cannon": ("product", "GiftMarketLaserCannon"),
    "gift_market_eye_book": ("product", "GiftMarketEyeBook"),
    "gift_market_boxing_gloves": ("product", "GiftMarketBoxingGloves"),
    "gift_market_katana": ("product", "GiftMarketKatana"),
    "gift_market_jackhammer": ("product", "GiftMarketJackhammer"),
    "gift_market_vacuum": ("product", "GiftMarketVacuum"),
    "gift_market_twin_smgs": ("product", "GiftMarketTwinSmgs"),
    "gift_market_twin_miniguns": ("product", "GiftMarketTwinMiniguns"),
    "gift_market_drum_sticks": ("product", "GiftMarketDrumSticks"),
    "donate_10": ("product", "Donate10"),
    "donate_100": ("product", "Donate100"),
    "donate_1000": ("product", "Donate1000"),
    "donate_10000": ("product", "Donate10000"),
    "donate_100000": ("product", "Donate100000"),
    "donate_1000000": ("product", "Donate1000000"),
}


def bracket(robux):
    return 1 if robux < 150 else 2 if robux < 400 else 3 if robux < 900 else 4


def picture_of(icon):
    entry = ICONS[icon]
    return entry[2] if len(entry) > 2 else icon


def juice_of(icon):
    picture = picture_of(icon)
    return make.JUICE[make.GIFTS.get(picture, picture)]


def differs(picture, folder):
    """Whether a picture was redrawn, past the noise of a rebuild (a few dozen pixels)."""
    old = folder / f"{picture}.png"
    if not old.exists():
        return True
    now, was = (Image.open(path).convert("RGBA") for path in (shop.PICTURES / f"{picture}.png", old))
    changed = ImageChops.difference(now, was).convert("L").point(lambda v: 255 if v > 12 else 0)
    return changed.histogram()[255] > 100


def patch(url, key, image):
    body, content_type = shop.multipart({}, image)
    headers = {"x-api-key": key, "User-Agent": "shop-tool/1.0", "Content-Type": content_type}
    call = urllib.request.Request(url, data=body, headers=headers, method="PATCH")
    try:
        with urllib.request.urlopen(call, timeout=60) as response:
            response.read()
    except urllib.error.HTTPError as error:
        detail = error.read().decode(errors="replace").replace(key, "[key]")
        raise RuntimeError(f"Roblox HTTP {error.code}: {detail[:1000]}") from None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--update", action="store_true")
    parser.add_argument("--changed-from", type=Path)
    parser.add_argument("icons", nargs="*")
    args = parser.parse_args()
    if args.changed_from:
        args.icons = [icon for icon in ICONS if differs(picture_of(icon), args.changed_from)]
        print(f"{len(args.icons)} of {len(ICONS)} pictures changed since {args.changed_from}")
    wanted = args.icons or list(ICONS)
    unknown = [icon for icon in wanted if icon not in ICONS]
    if unknown:
        raise SystemExit(f"No such icon: {', '.join(unknown)}")

    key = shop.api_key(args.update)
    passes = {item["gamePassId"]: item for item in shop.listed(shop.PASS_API, "gamePasses", key)}
    products = {item["productId"]: item for item in shop.listed(shop.PRODUCT_API, "developerProducts", key)}
    covered = set()
    failed = 0
    for icon in wanted:
        kind, name, *_ = ICONS[icon]
        item_id = shop.enum_id(shop.PASSES if kind == "pass" else shop.PRODUCTS, name)
        item = (passes if kind == "pass" else products).get(item_id)
        covered.add(item_id)
        if not item:
            print(f"  {icon}: {kind} {name} ({item_id}) is not on Roblox")
            failed += 1
            continue
        robux = item.get("priceInformation", {}).get("defaultPriceInRobux") or 0
        juice, due = juice_of(icon), bracket(robux)
        note = "" if juice == due else f"  (JUICE {juice}, its price's bracket {due})"
        if not item["isForSale"]:
            print(f"  {icon}: {item['name']} is off sale, left alone{note}")
            continue
        image = shop.PICTURES / f"{picture_of(icon)}.png"
        if not args.update:
            print(f"  {icon}: {item['name']}, {robux} Robux, would take {image.name}{note}")
            continue
        url = f"{shop.PASS_API}/{item_id}" if kind == "pass" else f"{shop.PRODUCT_API}/{item_id}"
        try:
            patch(url, key, image.read_bytes())
            print(f"  {icon}: {item['name']} set")
        except (RuntimeError, urllib.error.URLError, TimeoutError) as error:
            print(f"  {icon}: {item['name']} FAILED: {error}")
            failed += 1
        time.sleep(0.5)

    if not args.icons:
        everything = {**passes, **products}
        left = [item["name"] for item_id, item in everything.items() if item_id not in covered and item["isForSale"]]
        print(f"On sale with no icon from make.py (left as they are): {', '.join(sorted(left))}")
    if failed:
        raise SystemExit(f"{failed} failed")


if __name__ == "__main__":
    main()
