"""Whether a player can get out of the lobby or the AFK world, in its Studio (Edit), from the repo's root (Maps.md 16):

    python3 tools/lobby/escape.py [lobby|afk] [--climb] [--out <spots.txt>]

Prints how many spots a player can stand on, every place among them with nothing overhead (the lobby has a lid or a
ceiling over all of it; the AFK world is open to the sky, so there only the falls count), the highest things stood on,
and every way off the edge. `--climb` lets them climb any height, which a wall-hopper nearly does: run both."""
import os
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import PLACES, Studio

SLICE = 60000


def fetch(studio, name, length):
    return "".join(
        studio.luau(f"return string.sub(_G.{name}, {start}, {start + SLICE - 1})") or ""
        for start in range(1, length + 1, SLICE)
    )


def main(argv):
    place = argv[0] if argv and not argv[0].startswith("--") else "lobby"
    code = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "escape.luau")).read()
    if "--climb" in argv:
        assert "local JUMP = 8\n" in code
        code = code.replace("local JUMP = 8\n", "local JUMP = 150\n")
    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        raise SystemExit("stop the playtest first: this runs in Edit")
    count, falls, length, falls_length = studio.luau(code)
    text = fetch(studio, "escape", length)
    off = fetch(studio, "escapeFalls", falls_length)
    studio.close()
    if "--out" in argv:
        open(argv[argv.index("--out") + 1], "w").write(text)
    spots = [line.split() for line in text.splitlines()]
    spots = [(int(x), float(y), int(z), on, sky == "1") for x, y, z, _, on, sky in spots]
    groups = defaultdict(list)
    for spot in spots:
        groups[spot[3]].append(spot)

    def tell(title, chosen, key):
        print(title)
        for on, found in sorted(chosen.items(), key=key)[:40]:
            xs, ys, zs = zip(*[spot[:3] for spot in found])
            print(f"  {on}: {len(found)}, x {min(xs)}..{max(xs)}, y {min(ys)}..{max(ys)}, z {min(zs)}..{max(zs)}")

    under_sky = {on: [s for s in found if s[4]] for on, found in groups.items()}
    under_sky = {on: found for on, found in under_sky.items() if found}
    print(f"{count} spots, {sum(map(len, under_sky.values()))} with nothing overhead, {falls} ways off the edge")
    tell("NOTHING OVERHEAD", under_sky, lambda item: -len(item[1]))
    tell("HIGHEST", {on: f for on, f in groups.items() if max(s[1] for s in f) > 12}, lambda i: -max(s[1] for s in i[1]))
    for line in off.splitlines()[:20]:
        print("  OFF THE EDGE at", line)


if __name__ == "__main__":
    main(sys.argv[1:])
