#!/usr/bin/env python3
"""How new players' first real run goes (the tutorial's left out): how far they get, how it ends, what they could not pay.

    python3 tools/visits.py --hours 12 --count 6 > day.txt      (the Lobby open in Studio, in edit)
    python3 tools/first_runs.py day.txt [another.txt ...] [--runs]

A new player is one whose save was made in the hours read. `--runs` prints every run on a line. Counted: a run that lasted; one
that is still going, or began at a later wave with none cleared (a rejoin), is left out. What was read before is kept in
performance/bench/runs/first_runs_*.txt: a few dozen runs a side, so a difference under ~15 points says nothing (the margin is printed).
"""
import collections
import math
import re
import sys

WAVES = (1, 2, 3, 5, 10, 15, 20)


def seconds(text):
    return sum(int(part) * 60**place for place, part in enumerate(reversed(text.split(":"))))


def clock(value):
    return f"{value // 60}:{value % 60:02d}"


def middle(values):
    values = sorted(values)
    return clock(values[len(values) // 2]) if values else "-"


def share(part, whole):
    """The share, and how far off it chance alone would take it (19 times of 20)."""
    if not whole:
        return "-"
    at = part / whole
    return f"{part:>3} {100 * at:>3.0f}% (+-{100 * 1.96 * math.sqrt(at * (1 - at) / whole):.0f})"


def players_of(texts):
    seen, found = set(), []
    for block in re.split(r"\n\n(?=[^\s=!][^\n]*\(saved )", "\n\n".join(texts)):
        head = block.split("\n")[0]
        name = head.split()[0] if head.split() else ""
        if name in seen or "first time" not in head:
            continue
        seen.add(name)
        found.append(block)
    return found


def first_run(block):
    visits = re.split(r"\n  (?=(?:Lobby|Tutorial|Game|AFK)\b[^\n]*:)", block)
    games = [visit for visit in visits if visit.startswith("Game") and "Run begins" in visit]
    begun = games and re.search(r"(\d+(?::\d+)+) Run begins: (\S+) (\S+), ([^,]+), party of (\d+)", games[0])
    if not begun:
        return None
    text, start = games[0], seconds(begun[1])
    lines = [(seconds(at) - start, line) for at, line in re.findall(r"\n    (\d+(?::\d+)+) ([^\n]*)", text)]
    over = re.search(r"(\d+(?::\d+)+) Run over: (\w+), wave (\d+)", text)
    left = re.search(r"-> (\w+): ([^\n]*)", text)
    cleared = {int(match[1]): at for at, line in lines if (match := re.match(r"Cleared wave (\d+)", line))}
    return {
        "map": begun[2], "party": int(begun[5]), "lines": lines, "cleared": cleared, "top": max(cleared, default=0),
        "end": over and over[2], "wave": over and int(over[3]), "seconds": over and seconds(over[1]) - start,
        "left": (left and left[2]) or "", "again": len(games) > 1,
    }


def said(run, pattern):
    return [(at, line) for at, line in run["lines"] if re.search(pattern, line)]


def main():
    files = [one for one in sys.argv[1:] if not one.startswith("--")]
    players = players_of([open(path).read() for path in files])
    every = [run for block in players if (run := first_run(block))]
    runs = [run for run in every if run["end"] and not (run["top"] == 0 and run["wave"] >= 5)]
    count = len(runs)
    print(f"new players {len(players)}, reached the lobby {sum('LobbyIsTheirs' in block for block in players)}, first real run {len(every)}, counted {count}")
    if not count:
        return
    for wave in WAVES:
        times = [run["cleared"][wave] for run in runs if wave in run["cleared"]]
        print(f"  cleared wave {wave:<3} {share(sum(run['top'] >= wave for run in runs), count)}  after {middle(times)}")
    print(f"  length          median {middle([run['seconds'] for run in runs])}, under a minute {share(sum(run['seconds'] < 60 for run in runs), count)}, over 10 min {share(sum(run['seconds'] >= 600 for run in runs), count)}")
    for end, times in collections.Counter(run["end"] for run in runs).most_common():
        print(f"  {end:<15} {share(times, count)}")
    met = [run for run in runs if said(run, r"^Boss .*: (Beaten|Left|Wiped)")]
    print(f"  met a boss      {share(len(met), count)}, beat one {share(sum(bool(said(run, r'^Boss .*: Beaten')) for run in runs), count)}")
    print(f"  went down       {share(sum(bool(said(run, r'^Downed by')) for run in runs), count)}, a second run {share(sum(run['again'] for run in runs), count)}")
    refused = collections.Counter(line for run in runs for line in {line for _, line in said(run, "Could not afford")})
    print(f"  could not pay   {share(sum(bool(said(run, 'Could not afford')) for run in runs), count)}: {', '.join(f'{line[17:]} {n}' for line, n in refused.most_common(6))}")
    quit_at = collections.Counter(run["wave"] for run in runs if run["end"] == "LeftStanding")
    print(f"  quit alive in wave {dict(sorted(quit_at.items()))}")
    slow = sum(int(rate[1]) < 25 for run in runs if (rate := re.search(r"(\d+) FPS", run["left"])))
    print(f"  under 25 fps as they left {slow}; maps {dict(collections.Counter(run['map'] for run in runs))}; parties {dict(collections.Counter(run['party'] for run in runs))}")
    print("  what is told of", collections.Counter(re.sub(r"[\d,]+", "#", line)[:44] for run in runs for _, line in run["lines"]).most_common(30))
    if "--runs" in sys.argv:
        for run in runs:
            print("--", run["end"], "wave", run["wave"], clock(run["seconds"]), "party", run["party"], "|", " ; ".join(f"{clock(max(at, 0))} {line}" for at, line in run["lines"] if not line.startswith("Achievement"))[-500:])


if __name__ == "__main__":
    main()
