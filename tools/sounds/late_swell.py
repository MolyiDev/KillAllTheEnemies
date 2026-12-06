"""Finds takes that come back after dying away: a layer cut from a longer recording whose next event plays on.

    python3 tools/sounds/late_swell.py <wav or folder> ...

Reads each take's loudness in 50 ms windows and, after its peak, the most it climbs over its own quietest moment so far.
A climb over 15 dB that ends within 50 dB of the peak is flagged: the Lich's GuardThud rose 37 dB, back to 14 dB under
its hit, after falling to 56 dB under (Sounds.md, "The Lich class"). A flagged take that is a storm's own roll or a
creature's second breath is fine; one that is a layer's source carrying on past its cut is not.
"""
import sys
import wave
from pathlib import Path

import numpy as np

WINDOW = 0.05
RISE_DB = 15.0
WITHIN_DB = 50.0


def read(path):
    with wave.open(str(path)) as w:
        rate, channels, width, raw = w.getframerate(), w.getnchannels(), w.getsampwidth(), w.readframes(w.getnframes())
    if width == 3:
        b = np.frombuffer(raw, np.uint8).reshape(-1, 3).astype(np.int32)
        data = ((b[:, 0] | (b[:, 1] << 8) | (b[:, 2] << 16)) << 8 >> 8) / 2 ** 23
    else:
        data = np.frombuffer(raw, {1: np.uint8, 2: np.int16, 4: np.int32}[width]) / 2 ** (8 * width - 1)
    return data.reshape(-1, channels).mean(1), rate


def late_swell(path):
    """(dB climbed, seconds in, dB under the peak where it got to)."""
    data, rate = read(path)
    w = round(rate * WINDOW)
    levels = [20 * np.log10(np.sqrt(np.mean(data[i:i + w] ** 2)) + 1e-9) for i in range(0, len(data) - w, w)]
    top = int(np.argmax(levels))
    lowest, best = levels[top], (0.0, 0.0, 0.0)
    for i in range(top, len(levels)):
        lowest = min(lowest, levels[i])
        if levels[i] - lowest > best[0]:
            best = (levels[i] - lowest, i * WINDOW, levels[i] - levels[top])
    return best


def main():
    paths = []
    for arg in sys.argv[1:]:
        p = Path(arg)
        paths += sorted(p.rglob("*.wav")) if p.is_dir() else [p]
    if not paths:
        sys.exit(__doc__)
    flagged = 0
    for path in paths:
        rise, at, under = late_swell(path)
        if rise > RISE_DB and under > -WITHIN_DB:
            flagged += 1
            print(f"{path}: rises {rise:.1f} dB at {at:.2f} s, {-under:.0f} dB under its peak")
    print(f"{flagged} of {len(paths)} takes come back after dying away")


if __name__ == "__main__":
    main()
