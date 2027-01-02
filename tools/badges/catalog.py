#!/usr/bin/env python3
"""Writes catalog.json, what each achievement's badge is called, says and shows, from the game's own list.

    python3 tools/badges/catalog.py            (after adding or changing an achievement; needs lune)

The words are AchievementsCore's, so a badge and its achievement never say two things; a secret one's badge tells only
its hint. Badge ids already in catalog.json are kept: they are written by publish.py alone. Every achievement added to
the game gets a 0 in EBadges.luau, so it is never missing there.
"""
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = Path(__file__).with_name("catalog.json")
ENUM = ROOT / "src/Global/Types/Enums/EBadges.luau"
ICONS = "Assets/ui/achievements/badges"
UNIVERSE = 10768635421
GROUP = 34796361
SMALL_WORDS = {"A", "And", "Of", "To"}
# The order they are made in, five free a day: what a first evening finishes comes first, so a new player has badges to
# earn from the first day the game is open, and the ones that take months last.
ORDER = [
    "PestControl", "BabySteps", "Extinct", "FindersKeepers", "PartyCrasher",
    "SnackTime", "HotHands", "SpidersGuest", "NewMe", "Diehard",
    "GunShow", "HordeBreaker", "NobodyLeftBehind", "SquadGoals", "BugSpray",
    "Strike", "Pancakes", "FullyLoaded", "Untouchable", "ToughCookie",
    "SeenItAll", "DressedToKill", "MasterClass", "RelicHunter", "Curator",
    "Unbreakable", "NightTerror", "HellAndBack", "Shapeshifter", "Apocalypse",
    "MissionAccomplished", "HomeSafe", "MadScientist", "PoweredUp", "WellOiled",
    "MonsterExpert", "OldSchool", "PotionMaster", "WebCollector", "InAHurry",
    "BoneToPick", "SixSeven", "GangnamStyle", "Dab", "RescueBravo",
    "WhileTheyPartied", "InfiniteAura", "MonkeySee",
    "Exterminator", "HeavyHitter", "CrowdControl", "Checkmate", "MowedDown",
    "DemolitionCrew", "ArmedToTheTeeth",
    "JustBorrowingIt", "CaseClosed", "NoGunsAllowed", "PerfectAttendance", "DapGod",
    # Listed once the waves past 20 are live (TitlesCore.DEEP_ONLY).
    "GlassJaw", "CoolDown", "PickUpThePieces", "Hardcore", "FinalBoss",
    # The six hard ones stay last: they are played before their badges exist. A new achievement goes above them.
    "NotAScratch", "LoneWolf", "Flawless", "KingOfHell", "Impossible",
    "HundredPercent",
]


def title_case(words):
    cased = [word[0] + word[1:].lower() for word in words.split()]
    return " ".join(word.lower() if place and word in SMALL_WORDS else word for place, word in enumerate(cased))


def achievements():
    out = subprocess.run(["lune", "run", "tools/lune/achievements.luau", str(ROOT), "json"],
                         cwd=ROOT, capture_output=True, text=True)
    for line in out.stdout.splitlines():
        if line.startswith("JSON "):
            return json.loads(line[5:])
    raise SystemExit(out.stdout + out.stderr)


def main():
    old = json.loads(CATALOG.read_text()) if CATALOG.exists() else {"badges": []}
    made = {entry["name_in_code"]: entry for entry in old["badges"]}
    badges = []
    for entry in achievements():
        name = entry["Name"]
        hint = entry.get("Hint")
        goal = entry["Description"]
        says = f"Secret: {hint}" if hint else f"{goal}. {entry['Note']}"
        badges.append({
            "name_in_code": name,
            "name": title_case(entry["Title"]),
            "description": says,
            "icon": f"{ICONS}/{name}.png",
            "badgeId": made.get(name, {}).get("badgeId", 0),
        })
        # A creation whose answer was lost (publish.py): its key goes on with it.
        if "createKey" in made.get(name, {}):
            badges[-1]["createKey"] = made[name]["createKey"]
    place = {name: index for index, name in enumerate(ORDER)}
    badges.sort(key=lambda badge: place.get(badge["name_in_code"], len(place)))
    CATALOG.write_text(json.dumps({"universeId": UNIVERSE, "groupId": GROUP, "badges": badges}, indent=2) + "\n")

    enum = ENUM.read_text()
    missing = [badge["name_in_code"] for badge in badges if not re.search(rf"\t{badge['name_in_code']} = \d+,", enum)]
    if missing:
        end = enum.rindex("})")
        ENUM.write_text(enum[:end] + "".join(f"\t{name} = 0,\n" for name in missing) + enum[end:])
    print(f"{len(badges)} badges, {sum(1 for badge in badges if badge['badgeId'])} made, {len(missing)} new in EBadges")


main()
