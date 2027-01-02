#!/usr/bin/env python3
"""The class grid of Balance.md section 15: each class's run to a wave, eight runs of four seeds, averaged.

    python3 tools/lune/classgrid.py                              every class, levels 1 4 6, normal
    python3 tools/lune/classgrid.py Slime Human -l 1 6 -s pro normal noob
    python3 tools/lune/classgrid.py Slime -l 1 -t "Slime Ball.Damage=40" -t "Slime Ball.Damage=50"   a sweep: one row a TUNE
    ... --blocks 4 (fewer runs: a gap is good to 20 or 30 s), --last 20, --share 0.6

Prints time, downs, left alone and Gold a cell, and keeps every run in --keep (a JSON file), so asking again costs nothing. **A kept
run is of the numbers as they were**: delete the file after the data, a Core or the model has changed.
"""
import argparse
import concurrent.futures
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLASSES = ["Human", "Slime", "Witch", "Mandrake", "Gargoyle", "Minotaur", "Lich", "Dragon"]


def read(job, text):
    row = re.search(r"the run with .*?: (\d+):(\d\d) in all.* goes down ([\d.]+) times", text)
    if not row:
        raise SystemExit(f"{job}: no run\n{text[-1500:]}")
    alone = re.search(r"left alone (\d+)%", text)
    gold = re.search(r"Gold on abilities: (\d+)", text)
    parts = re.search(r"the class: (.*)", text)
    dealt = {}
    for part in parts.group(1).split("; ") if parts else []:
        found = re.match(r"(.+?): (?:(\d+) casts)?(?:, )?(?:(\d+) dealt)?", part)
        if found:
            dealt[found.group(1)] = [int(found.group(2) or 0), int(found.group(3) or 0)]
    return {"seconds": int(row.group(1)) * 60 + int(row.group(2)), "downs": float(row.group(3)), "alone": int(alone.group(1)),
            "gold": int(gold.group(1)) if gold else 0, "dealt": dealt}


def run(cell, blocks, last, share, seeds):
    """A cell's `blocks`, one after another in one place of the PC's queue (behind `heavy`, lune takes none of its own)."""
    name, level, skill, tune = cell
    env = dict(os.environ, TIME="0", SEEDS=str(seeds), SHARE=str(share), TUNE=tune)
    froms = [str(1 + block * seeds) for block in blocks]
    # (a script of its own name, or the queue cannot learn that it takes one thread)
    out = subprocess.run(["heavy", "python3", os.path.abspath(__file__), "--play", name, str(level), skill, str(last), *froms],
                         cwd=ROOT, env=env, capture_output=True, text=True)
    texts = out.stdout.split("=====NEXT")
    if len(texts) <= len(blocks):
        raise SystemExit(f"{cell}: {(out.stdout + out.stderr)[-1500:]}")
    return {block: read((*cell, block), texts[index]) for index, block in enumerate(blocks)}


def play(name, level, skill, last, *froms):
    for first in froms:
        subprocess.run(["lune", "run", "tools/lune/run.luau", ROOT, "1", last, "none", name, level, skill], cwd=ROOT, check=True,
                       env=dict(os.environ, SEED_FROM=first))
        print("=====NEXT", flush=True)


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("classes", nargs="*", default=CLASSES)
    ask.add_argument("-l", "--levels", nargs="*", type=int, default=[1, 4, 6])
    ask.add_argument("-s", "--skills", nargs="*", default=["normal"])
    ask.add_argument("-t", "--tune", action="append", default=None)
    ask.add_argument("--blocks", type=int, default=8)
    ask.add_argument("--seeds", type=int, default=4)
    ask.add_argument("--last", type=int, default=45)
    ask.add_argument("--share", type=float, default=0.3)
    ask.add_argument("--keep", default=None)
    ask.add_argument("--parts", action="store_true", help="what each ability dealt")
    said = ask.parse_args()
    kept = json.load(open(said.keep)) if said.keep and os.path.exists(said.keep) else {}

    def key(job):
        return "|".join(map(str, (*job, said.last, said.share, said.seeds)))

    cells = [(name, level, skill, tune) for tune in (said.tune or [""]) for skill in said.skills
             for level in said.levels for name in said.classes]
    asked = {}
    for cell in cells:
        blocks = [block for block in range(said.blocks) if key((*cell, block)) not in kept]
        if blocks:
            asked[cell] = blocks
    with concurrent.futures.ThreadPoolExecutor(24) as pool:
        waiting = {pool.submit(run, cell, blocks, said.last, said.share, said.seeds): cell for cell, blocks in asked.items()}
        for done in concurrent.futures.as_completed(waiting):
            for block, one in done.result().items():
                kept[key((*waiting[done], block))] = one
            if said.keep:
                with open(said.keep + ".part", "w") as file:
                    json.dump(kept, file)
                os.replace(said.keep + ".part", said.keep)
    for cell in cells:
        runs = [kept[key((*cell, block))] for block in range(said.blocks)]
        mean = sum(one["seconds"] for one in runs) / len(runs)
        spread = (sum((one["seconds"] - mean) ** 2 for one in runs) / max(len(runs) - 1, 1) / len(runs)) ** 0.5
        name, level, skill, tune = cell
        line = f"{name:9} {level} {skill:6} {int(mean) // 60}:{int(mean) % 60:02} +-{spread:2.0f} s  {sum(o['downs'] for o in runs) / len(runs):5.1f} downs  {sum(o['alone'] for o in runs) / len(runs):3.0f}% alone  {sum(o['gold'] for o in runs) / len(runs):6.0f} Gold"
        if said.parts:
            for what in runs[0]["dealt"]:
                casts, dealt = (sum(o["dealt"].get(what, [0, 0])[i] for o in runs) / len(runs) for i in (0, 1))
                line += f" | {what} {casts:.0f}x {dealt / 1000:.0f}k"
        print(line, tune, flush=True)


if sys.argv[1:2] == ["--play"]:
    play(*sys.argv[2:])
else:
    main()
