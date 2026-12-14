#!/usr/bin/env python3
"""Fetches a MicroProfiler dump from the phone over USB instead of a browser over Wi-Fi, and saves it under
performance/phone/mp/.

    python3 tools/phone/mp.py <label> [frames]

Turn the MicroProfiler on first in Roblox's in-game settings on the phone. The phone serves the dump on port 1338
(frames by the path, `/90`; 30 by default); adb forwards that port to this machine, so no IP or Wi-Fi is needed."""
import datetime
import pathlib
import sys
import time
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import phone  # noqa: E402

PORT = 1338
OUT = pathlib.Path(__file__).resolve().parents[2] / "performance" / "phone" / "mp"


def fetch(label, frames=60):
    phone.adb("forward", f"tcp:{PORT}", f"tcp:{PORT}")
    url = f"http://127.0.0.1:{PORT}/{frames}"
    start = time.monotonic()
    try:
        with urllib.request.urlopen(url, timeout=120) as response:
            body = response.read()
    except OSError as error:
        sys.exit(f"no MicroProfiler answered on the phone ({error}): turn it on in Roblox's in-game settings")
    seconds = time.monotonic() - start
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{datetime.datetime.now():%Y-%m-%d_%H%M%S}-{label}-{frames}f.html"
    path.write_bytes(body)
    print(f"{len(body) / 1e6:.1f} MB in {seconds:.1f} s -> {path.relative_to(OUT.parents[2])}")
    return path


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    fetch(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 60)
