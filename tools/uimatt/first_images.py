#!/usr/bin/env python3
"""Writes src/Global/FirstShared/firstImages.luau: the image ids the loading screen waits for, asked for the moment
ReplicatedFirst is in. They used to be read from Icons and BakedLooks, which come with the rest of the place and are first
read once all of its scripts have loaded: on a phone 5.3 s in, behind the whole map (2026-12-26).

    python3 tools/uimatt/first_images.py [--check]      --check writes nothing, and fails when the file is out of date

Run by Assets/ui/rendered/build.py and tools/uibake/bake.py as they write new ids. A picture that is on a place's first
screen (the lobby's buttons and top bar, last run's results, a match's HUD) goes in FIRST by its EIcons name; its small
cuts (`Under<px>`) have pages of their own, which come with it."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
UI = ROOT / "src/Global/Client/UI"
OUT = ROOT / "src/Global/FirstShared/firstImages.luau"

FIRST = """
AddFriend Arrow Bomb BossSigil Chart Crown Exclamation Flask Friends Gear Gem GiftBox GoldCoin GoldSack Hanger HealthKit
Helmet MonsterBook Player Potion Rank Rifle Scroll ShoppingBag Skip Skull Squad Star Stopwatch Ticket Trophy UpArrow
UpgradeArmor UpgradeDamage WaveFlag
""".split()


def ids():
    icons = (UI / "Icons.luau").read_text()
    pages = re.search(r"Pages = table\.freeze\(\{(.*?)\}\)", (UI / "BakedLooks.luau").read_text(), re.S).group(1)
    found = re.findall(r'"rbxassetid://(\d+)"', pages)
    found.append(re.search(r'Icons\.IMAGE = "rbxassetid://(\d+)"', icons).group(1))
    pictures = dict(re.findall(r'\t(\w+) = table\.freeze\(\{ Image = "rbxassetid://(\d+)"', icons))
    missing = [name for name in FIRST if name not in pictures]
    if missing:
        sys.exit(f"first_images.py: no such picture: {', '.join(missing)}")
    found += [image for name, image in pictures.items() if re.sub(r"Under\d+$", "", name) in FIRST]
    return list(dict.fromkeys(found))


def write(is_check=False):
    lines = [
        "-- Written by tools/uimatt/first_images.py: the images of the first screen of any place (the baked faces, the flat",
        "-- glyphs, the pictures named there), which the loading screen asks for before anything else and waits for.",
        "return table.freeze({",
        *(f'\t"rbxassetid://{image}",' for image in ids()),
        "})",
        "",
    ]
    text = "\n".join(lines)
    if OUT.exists() and OUT.read_text() == text:
        return
    if is_check:
        sys.exit("firstImages.luau is out of date: run tools/uimatt/first_images.py")
    OUT.write_text(text)
    print(f"wrote {OUT.relative_to(ROOT)}: {len(ids())} images")


if __name__ == "__main__":
    write("--check" in sys.argv)
