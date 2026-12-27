#!/usr/bin/env python3
"""What one thing costs in a fight: a run's `turns/` cases, each half with it against each half without.

    python3 tools/bench/turns.py <label> [label ...]      (phone runs: performance/bench/runs/*-phone-<label>.json)

Each line: the mean frame with it and without, their difference, and how far the pairs of neighbours disagree. A
difference no larger than that is none."""
import glob
import json
import statistics as st
import sys

for label in sys.argv[1:]:
    found = sorted(glob.glob(f"performance/bench/runs/*-phone-{label}.json"))
    if not found:
        print(f"{label}: no such run")
        continue
    for case in json.load(open(found[-1]))["Cases"]:
        if not case["Case"].startswith("turns/"):
            continue
        halves = [p for p in case["Phases"] if p["Phase"].startswith("with")]
        gaps = []
        for one, two in zip(halves[::2], halves[1::2]):
            sign = 1 if one["Phase"].startswith("with ") else -1
            gaps.append(sign * (one["Mean"] - two["Mean"]))
        mean = {
            w: st.mean(p["Mean"] for p in halves if p["Phase"].startswith(w)) for w in ("with ", "without")
        }
        spread = st.stdev(gaps) / len(gaps) ** 0.5
        print(
            f"{label:14} {case['Case'][6:]:16} with {mean['with ']:6.1f}  without {mean['without']:6.1f}  "
            f"costs {st.mean(gaps):+5.1f} ms (+- {spread:.1f})  pairs {' '.join(f'{g:+.0f}' for g in gaps)}"
        )
        # What was drawn in each half: a look that costs in the drawing shows here before it shows in the frame.
        for name, key in (("things drawn", "SceneDrawcallCount"), ("GPU ms", "RenderGPUFrameTime")):
            drawn = {
                w: [p["Engine"][key] for p in halves if p["Phase"].startswith(w) and key in (p.get("Engine") or {})]
                for w in ("with ", "without")
            }
            if all(drawn.values()):
                print(f"    {name:13} with {st.mean(drawn['with ']):6.1f}  without {st.mean(drawn['without']):6.1f}")
