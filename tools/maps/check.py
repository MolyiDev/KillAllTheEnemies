"""Everything a map must pass before anybody is asked to look at it (Maps.md section 18), offline, in a minute or two:

    python3 tools/maps/check.py <sent.rbxl> <Map> <out folder> [--fast] [--plain]

Builds it, then: z-fights, spots out of every enemy's reach, floors a player cannot walk to, how much longer the crowd walks
than the straight line, the real enemiesUpdate against a player on every awkward spot (--fast leaves it out; --plain: the map as sent, undressed: what is wrong with it), what it costs
to draw, and pictures of it and of its routes, to be LOOKED AT. Exits 1 with what failed."""
import collections
import concurrent.futures
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Fossil Dig passes at 1.09 and 1; Matt's own file, its alley open, was at 1.42 and 22.
WALK, LONG = 1.15, 5
SLICES, BODIES = 12, 10

COUNT = """
local fs = require("@lune/fs")
local process = require("@lune/process")
local map = require("@lune/roblox").deserializeModel(fs.readFile(process.args[1]))[1]
local drawn, shadows, clear, studless = 0, 0, 0, 0
for _, part in map:GetDescendants() do
	if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
	drawn += 1
	if part.CastShadow then shadows += 1 end
	if part.Transparency > 0 then clear += 1 elseif part.MaterialVariant == "" then studless += 1 end
end
print(drawn, shadows, clear, studless)
"""


def lune(*arguments):
    run = subprocess.run(["lune", "run", *arguments], cwd=ROOT, capture_output=True, text=True)
    if run.returncode:
        raise SystemExit(run.stdout[-3000:] + run.stderr[-3000:])
    return run.stdout


def main(argv):
    is_fast = "--fast" in argv
    if "--plain" in argv:
        os.environ["PLAIN"] = "1"
    argv = [a for a in argv if not a.startswith("--")]
    if len(argv) != 3:
        raise SystemExit(__doc__)
    sent, name, out = os.path.abspath(argv[0]), argv[1], os.path.abspath(argv[2])
    os.makedirs(out, exist_ok=True)
    model, spots, rows = (os.path.join(out, f) for f in ("map.rbxm", "spots.txt", "routes.txt"))
    failed = []

    built = lune("tools/maps/build.luau", ROOT, sent, model, name)
    print(built.strip())
    spawn = re.search(r"spawn (-?\d+) (-?\d+), floor", built).groups()
    left = re.search(r"(\d+) settled, (\d+) left", built)
    if left and int(left[2]):
        failed.append(f"{left[2]} z-fights left")

    if "SHUT to players" in built:
        failed.append("an invisible wall shuts floor to players (CUT, CROSSED above)")
    # A walled place is no part of the play area, so nothing below asks about it.
    if "PLACE SHUT" in built:
        failed.append("something lands where nobody can walk (PLACE SHUT above)")

    # To be looked at: a sail and a cloth hang too.
    print(lune("tools/maps/floating.luau", model).strip())

    reach = lune("tools/maps/reach.luau", ROOT, model, *spawn, spots)
    print(reach.strip())
    if int(re.search(r"(\d+) of them out of every blow's reach", reach)[1]):
        failed.append("spots where no enemy reaches a player")

    routes = lune("tools/maps/routes.luau", ROOT, model, rows, *spawn)
    print(routes.strip())
    walk, long = re.search(r"a walk is ([\d.]+) times the straight line, (\d+)%", routes).groups()
    if float(walk) > WALK or int(long) > LONG:
        failed.append(f"routes: {walk} times the straight line, {long}% of walks far longer (want {WALK}, {LONG}%)")
    subprocess.run([sys.executable, "tools/maps/routes.py", rows, os.path.join(out, "routes.png")], cwd=ROOT, check=True)

    if not is_fast:
        with concurrent.futures.ThreadPoolExecutor(SLICES) as pool:
            parts = list(pool.map(
                lambda k: lune("tools/maps/crowd.luau", ROOT, model, *spawn, spots, f"{k}/{SLICES}", str(BODIES)),
                range(1, SLICES + 1)))
        text = "".join(parts)
        tried = sum(int(n) for n in re.findall(r"(\d+) spots, \d+ bodies each", text))
        types = int(re.search(r"bodies each of (\d+) types", text)[1])
        hit = sum(int(n) for n in re.findall(r"hit at (\d+) of them", text))
        print(f"the horde: a player stood on {tried} spots, hit at {hit}")
        if hit < tried:
            failed.append("the horde never hit: " + "; ".join(re.findall(r"NEVER HIT (.*)", text)))
        failed += [f"a body went through the floor: {fell}" for fell in re.findall(r"FELL (.*)", text)]
        # A few wait their turn on open floor (more of them the more spots are tried); the same place again and again is a snag.
        # So is one in a hundred of a single type there: a wide one is too few to show among them all (the Nest Walker's neck).
        held = collections.defaultdict(collections.Counter)
        for count, x, z, kind in re.findall(r"STUCK x(\d+) at (-?[\d.]+), -?[\d.]+, (-?[\d.]+) \((.+?),", text):
            held[round(float(x) / 10) * 10, round(float(z) / 10) * 10][kind] += int(count)
        for (x, z), kinds in sorted(held.items(), key=lambda item: -item[1].total()):
            told = f"{kinds.total()} held near {x}, {z} ({', '.join(f'{count} {kind}' for kind, count in kinds.most_common())})"
            print("  " + told)
            if kinds.total() >= max(3, tried / 30) or max(kinds.values()) >= max(3, tried * BODIES / types / 100):
                failed.append(told + ": look for a neck or half a step there")

    script = os.path.join(out, "count.luau")
    with open(script, "w") as handle:
        handle.write(COUNT)
    drawn, shadows, clear, studless = (int(n) for n in lune(script, model).split())
    os.remove(script)
    print(f"{drawn} parts drawn, {shadows} casting a shadow, {clear} see-through, {studless} solid ones with no studs")

    subprocess.run([sys.executable, "tools/maps/render.py", model, os.path.join(out, "views")], cwd=ROOT, check=True,
                   env={"MATERIALS": sent, **os.environ, "MAP": name})
    print(f"look at {out}/views/sheet.png and {out}/routes.png")
    print("FAILED:\n  " + "\n  ".join(failed) if failed else "passed; next: import.py, then live.py in a playtest")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main(sys.argv[1:])
