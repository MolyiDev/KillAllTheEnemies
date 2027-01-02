#!/usr/bin/env python3
"""How much a hand is on the phone's glass: prints the touches seen in some seconds, 0 for none.

    python3 tools/phone/touched.py [seconds]

One contact that never lifts and stays where it is counts as none: something lies on the glass, or the glass is at fault (11,000 moves
a minute within 26 px for an hour, 2027-01-01). A game opened under it is never told of it, and `bench.py phone` stops if it taps."""
import re
import subprocess
import sys

# A finger held still wanders further than this over a few seconds.
STILL = 60


def main():
    seconds = sys.argv[1] if len(sys.argv) > 1 else "6"
    said = subprocess.run(["timeout", seconds, "adb", "shell", "getevent", "-lt"], capture_output=True, text=True, errors="ignore").stdout
    at = {"X": [], "Y": []}
    for axis, value in re.findall(r"ABS_MT_POSITION_([XY])\s+([0-9a-f]+)", said):
        at[axis].append(int(value, 16))
    is_resting = "BTN_TOUCH" not in said and all(max(one) - min(one) <= STILL for one in at.values() if one)
    print(0 if is_resting else len(at["X"]) + len(at["Y"]))


if __name__ == "__main__":
    main()
