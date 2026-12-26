#!/usr/bin/env python3
"""Fetches a MicroProfiler dump from the phone over USB instead of a browser over Wi-Fi, and saves it under
performance/phone/mp/.

    python3 tools/phone/mp.py <label> [frames]

Turn the MicroProfiler on first in Roblox's in-game settings on the phone. The phone serves the dump on port 1338
(frames by the path, `/90`; 30 by default); adb forwards that port to this machine, so no IP or Wi-Fi is needed."""
import datetime
import http.client
import pathlib
import subprocess
import sys
import threading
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
    # It hangs up now and then, soon after a join most of all.
    for left in (2, 1, 0):
        try:
            with urllib.request.urlopen(url, timeout=120) as response:
                body = response.read()
            break
        except (OSError, http.client.HTTPException) as error:
            if left == 0:
                sys.exit(f"no MicroProfiler answered on the phone ({error}): turn it on in Roblox's in-game settings")
            time.sleep(1)
    seconds = time.monotonic() - start
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{datetime.datetime.now():%Y-%m-%d_%H%M%S}-{label}-{frames}f.html"
    path.write_bytes(body)
    print(f"{len(body) / 1e6:.1f} MB in {seconds:.1f} s -> {path.relative_to(OUT.parents[2])}")
    return path


class record:
    """The next `frames` frames recorded while the caller goes on, and written only once keep() says so (before or
    after they are all in). A phone that does not answer is told, never fatal: the bench it watches runs on."""

    def __init__(self, label, frames):
        self.label, self.frames = label, frames
        self.body, self.is_kept, self.is_written = None, False, False
        self.read_at, self.kept_at = 0, 0
        self.is_reading = True
        self.lock = threading.Lock()
        threading.Thread(target=self.read).start()

    def read(self):
        try:
            phone.adb("forward", f"tcp:{PORT}", f"tcp:{PORT}")
            with urllib.request.urlopen(f"http://127.0.0.1:{PORT}/{self.frames}", timeout=120) as response:
                body = response.read()
        except (OSError, http.client.HTTPException, subprocess.SubprocessError, RuntimeError) as error:
            print(f"  no recording of {self.label}: {error}", flush=True)
            self.is_reading = False
            return
        with self.lock:
            self.body, self.read_at = body, time.monotonic()
        self.is_reading = False
        self.write()

    def keep(self):
        with self.lock:
            self.is_kept, self.kept_at = True, time.monotonic()
        self.write()

    def write(self):
        with self.lock:
            if not self.is_kept or self.body is None or self.is_written:
                return
            self.is_written = True
        OUT.mkdir(parents=True, exist_ok=True)
        path = OUT / f"{datetime.datetime.now():%Y-%m-%d_%H%M%S}-{self.label}-{self.frames}f.html"
        path.write_bytes(self.body)
        print(f"  {len(self.body) / 1e6:.1f} MB -> {path.relative_to(OUT.parents[2])}", flush=True)
        # Handing a dump over stops the phone for 0.1 to 0.3 s, as its last recorded frame ends.
        if abs(self.kept_at - self.read_at) < 1:
            print("  that freeze came as this was handed over: likely the recorder's own", flush=True)


class follow:
    """Records one `frames` long after another until stop(), and writes the one a freeze told by keep() is in: one
    recording alone covered a phase's first frames, and wave 20's freeze came after them in every run (2026-12-25)."""

    def __init__(self, label, frames):
        self.label, self.frames = label, frames
        self.is_on = True
        self.last, self.now = None, None
        threading.Thread(target=self.run, daemon=True).start()

    def run(self):
        while self.is_on:
            began = time.monotonic()
            self.now = record(self.label, self.frames)
            while self.now.is_reading:
                time.sleep(0.02)
            # A phone that does not answer is asked again, slowly.
            if time.monotonic() - began < 0.5:
                time.sleep(2)
            self.last = self.now

    def keep(self):
        # Told a moment after it ended: it may be in the recording handed over just before.
        if self.last and time.monotonic() - self.last.read_at < 1.5:
            self.last.keep()
        if self.now:
            self.now.keep()

    def stop(self):
        self.is_on = False


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    fetch(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 60)
