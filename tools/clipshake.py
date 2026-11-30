#!/usr/bin/env python3
"""How hard a reference clip's view shakes: the whole-frame shift between consecutive frames, by phase correlation,
printed for every fifth of a second. For putting a number on another game's camera shake before tuning ours.

    python3 tools/clipshake.py <clip> <start s> <seconds> [w:h:x:y]

The crop (ffmpeg's w:h:x:y, 560:330:60:60 without) must be a piece of far background with no gun, flash or HUD in
it: anything that moves on its own is read as shake. A still view prints 0.00; a pan prints its speed. Needs ffmpeg,
numpy and Pillow."""
import glob
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

clip, start, seconds = sys.argv[1], float(sys.argv[2]), float(sys.argv[3])
crop = sys.argv[4] if len(sys.argv) > 4 else "560:330:60:60"
PER_LINE = 12  # frames a line: a fifth of a second at 60 fps


def peak(values, index):
    """The peak's place to a part of a pixel, from the parabola through it and its neighbours."""
    n = len(values)
    left, mid, right = values[(index - 1) % n], values[index], values[(index + 1) % n]
    return index + (left - right) / (2 * (left - 2 * mid + right) + 1e-9)


with tempfile.TemporaryDirectory() as folder:
    command = ["ffmpeg", "-v", "error", "-y", "-ss", str(start), "-t", str(seconds), "-i", clip]
    subprocess.run([*command, "-vf", f"crop={crop},format=gray", f"{folder}/%04d.png"], check=True)
    shifts, window, last = [], None, None
    for path in sorted(glob.glob(f"{folder}/*.png")):
        frame = np.asarray(Image.open(path), dtype=np.float32)
        if window is None:
            window = np.outer(np.hanning(frame.shape[0]), np.hanning(frame.shape[1]))
        spectrum = np.fft.fft2((frame - frame.mean()) * window)
        if last is not None:
            cross = last * np.conj(spectrum)
            surface = np.fft.ifft2(cross / (np.abs(cross) + 1e-6)).real
            y, x = np.unravel_index(np.argmax(surface), surface.shape)
            dy, dx = peak(surface[:, x], y), peak(surface[y, :], x)
            shifts.append((dx - surface.shape[1] if dx > surface.shape[1] / 2 else dx, dy - surface.shape[0] if dy > surface.shape[0] / 2 else dy))
        last = spectrum

shifts = np.array(shifts)
print(f"{len(shifts)} frame pairs; pixels are the clip's own")
for first in range(0, len(shifts), PER_LINE):
    part = shifts[first : first + PER_LINE]
    size = np.hypot(part[:, 0], part[:, 1])
    turns = int((np.diff(np.sign(part[:, 0])) != 0).sum() + (np.diff(np.sign(part[:, 1])) != 0).sum()) // 2
    print(f"  t={start + first / 60:6.2f}  mean {size.mean():5.2f} px a frame  most {size.max():5.2f}  direction changes {turns}")
