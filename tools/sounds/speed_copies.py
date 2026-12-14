"""Finds the takes in tools/sounds/Sounds.txt that need no upload of their own, and with --write points them at one.

    python3 -I tools/sounds/speed_copies.py "$PWD" [--write]

A bag's takes are often one take played a few percent faster or slower (Sounds.md, "A bag's takes"): such a take is
the bag's first take's id at its own PlaybackSpeed, one download where there were several. Each line's source file is
found through Assets/sounds/asset_ids.json (the newest file of that name) and decoded with ffmpeg; a take counts as a
speed copy when it matches the first take resampled to its length at CORRELATION or better. Audio that is identical
under two ids takes the first id. Volume and every other column stay. Run tools/sounds/build.luau after --write.
"""
import collections
import hashlib
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np

RATE = 16000
CORRELATION = 0.97
# Of the takes' cross-correlation, how far either way their starts may sit apart.
LAG_SECONDS = 0.01


def decode(path):
    raw = subprocess.run(
        ["ffmpeg", "-v", "quiet", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True
    ).stdout
    return np.frombuffer(raw, dtype=np.float32)


def similarity(first, take):
    """Best normalised correlation of `take` against `first` resampled to its length (`first` at another speed)."""
    if len(first) < 400 or len(take) < 400:
        return 0.0
    resampled = np.interp(np.linspace(0, len(first) - 1, len(take)), np.arange(len(first)), first)
    size = 1 << int(np.ceil(np.log2(len(resampled) + len(take))))
    correlation = np.fft.irfft(np.fft.rfft(resampled, size) * np.conj(np.fft.rfft(take, size)), size)
    lag = int(LAG_SECONDS * RATE)
    best = max(correlation[:lag].max(), correlation[-lag:].max())
    return float(best / (np.linalg.norm(resampled) * np.linalg.norm(take) + 1e-9))


def main():
    root = sys.argv[1]
    is_write = "--write" in sys.argv
    bank = os.path.join(root, "tools", "sounds", "Sounds.txt")
    lines = [line.rstrip("\n").split("|") for line in open(bank) if line.strip()]
    label_of = {v: k for k, v in json.load(open(os.path.join(root, "Assets", "sounds", "asset_ids.json"))).items()}
    files = {}
    for folder, _, names in os.walk(os.path.join(root, "Assets", "sounds")):
        for name in names:
            stem, ext = os.path.splitext(name)
            if ext.lower() not in (".wav", ".ogg", ".mp3", ".flac"):
                continue
            path = os.path.join(folder, name)
            if stem not in files or os.path.getmtime(path) > os.path.getmtime(files[stem]):
                files[stem] = path

    sources = {}
    for line in lines:
        label = label_of.get(line[1].removeprefix("rbxassetid://"))
        if label in files:
            sources[line[0]] = files[label]
    with ThreadPoolExecutor(16) as pool:
        audio = dict(zip(sources, pool.map(decode, sources.values())))
    print(f"{len(audio)} of {len(lines)} lines found and decoded")

    by_path = {line[0]: line for line in lines}
    bags = collections.defaultdict(list)
    for line in lines:
        if line[0] in audio:
            bags[line[0].rsplit("/", 1)[0]].append(line[0])

    # Each line rewritten: path -> (id, speed).
    rewrites = {}
    merged_bags = 0
    for paths in bags.values():
        if len(paths) < 2:
            continue
        first = audio[paths[0]]
        if any(similarity(first, audio[path]) < CORRELATION for path in paths[1:]):
            continue
        merged_bags += 1
        first_id, first_speed = by_path[paths[0]][1], float(by_path[paths[0]][3])
        for path in paths[1:]:
            speed = first_speed * len(first) / len(audio[path])
            rewrites[path] = (first_id, f"{speed:.4f}".rstrip("0").rstrip("."))

    by_hash = collections.defaultdict(list)
    for path, samples in audio.items():
        if path in rewrites or len(samples) == 0:
            continue
        by_hash[hashlib.sha1(np.round(samples[::4] * 512).astype(np.int16).tobytes()).hexdigest()].append(path)
    duplicates = 0
    for paths in by_hash.values():
        keeper = by_path[paths[0]]
        for path in paths[1:]:
            if by_path[path][1] != keeper[1]:
                rewrites[path] = (keeper[1], by_path[path][3])
                duplicates += 1

    seconds = sum(len(audio[path]) for path in rewrites) / RATE
    ids_before = len({line[1] for line in lines})
    for path, (soundId, speed) in rewrites.items():
        by_path[path][1] = soundId
        by_path[path][3] = speed
    ids_after = len({line[1] for line in lines})
    print(
        f"{merged_bags} bags of speed copies and {duplicates} identical takes: {len(rewrites)} lines onto another's id, "
        f"{seconds:.0f} s of audio; {ids_before} -> {ids_after} ids"
    )
    if not is_write:
        return
    with open(bank, "w") as out:
        out.write("".join("|".join(line) + "\n" for line in lines))
    print("written: run lune run tools/sounds/build.luau \"$PWD\"")


if __name__ == "__main__":
    main()
