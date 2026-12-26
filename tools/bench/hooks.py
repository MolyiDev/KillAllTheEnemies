#!/usr/bin/env python3
"""Our own per-frame hooks of a run, dearest first: ms a frame over all its phases, and where each is at its worst.

    python3 tools/bench/hooks.py <run.json> [top] [only cases with this word]"""
import json
import sys


def main(argv):
    top = int(argv[1]) if len(argv) > 1 else 25
    word = argv[2] if len(argv) > 2 else ""
    total, frames, worst = {}, 0, {}
    for case in json.load(open(argv[0]))["Cases"]:
        if word not in case["Case"]:
            continue
        for phase in case["Phases"]:
            frames += phase["Frames"]
            for label, ms in (phase["Labels"] or {}).items():
                total[label] = total.get(label, 0) + ms * phase["Frames"]
                if phase["Frames"] >= 10 and ms > worst.get(label, (0,))[0]:
                    worst[label] = (ms, f"{case['Case']} {phase['Phase']}")
    print(f"{frames} frames, ours {sum(total.values()) / max(frames, 1):.1f} ms a frame")
    for label, ms in sorted(total.items(), key=lambda one: -one[1])[:top]:
        most, where = worst.get(label, (0, ""))
        print(f"  {ms / frames:6.2f}  {label:28s} at most {most:5.1f}  {where}")


if __name__ == "__main__":
    main(sys.argv[1:])
