#!/usr/bin/env python3
"""Frame times of whatever Roblox is drawing on the phone over USB, any game: ours or another to compare with. Prints
a summary and saves the run as JSON under performance/phone/runs/.

    python3 tools/phone/bench.py <seconds> <label> [--place ID] [--settle S] [--window S]

Play or stand where the run should measure, then start it. --place opens that place on the phone first (a public
server, on the phone's account) and waits --settle seconds (default 40) for it to load. Every --window seconds
(default 5) it takes the frame histogram, temperatures and memory, so a run shows the fps falling as the phone heats.

Frame times are SurfaceFlinger's gaps between the frames Roblox presented, the same numbers a player sees, capped by
the screen's refresh. The phone throttles on skin temperature (the A13 from 36 C): compare runs started cool, and
read the windows' clocks before blaming a game. The readings cost the phone a little CPU (one adb shell a second)."""
import argparse
import datetime
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import phone  # noqa: E402

RUNS = pathlib.Path(__file__).resolve().parents[2] / "performance" / "phone" / "runs"
TICK_SECONDS = 1.0


def thread_load(first, last, seconds):
    """Each thread name's CPU over the window, in % of one core (threads sharing a name are summed)."""
    by_name = {}
    for tid, (name, ticks) in last["threads"].items():
        before = first["threads"].get(tid)
        spent = ticks - (before[1] if before else 0)
        by_name[name] = by_name.get(name, 0) + spent
    return {name: 100 * ticks / phone.CLOCK_TICKS / seconds for name, ticks in by_name.items() if ticks > 0}


def mean(values):
    values = [v for v in values if v is not None]
    return sum(values) / len(values) if values else None


def summarize_window(first, ticks, layer, seconds):
    """What the phone did over `seconds`: its frames (`layer`, timestats_take's), clocks, load, heat and memory."""
    thermal = phone.temperatures()
    return {
        "frames": phone.frame_summary(layer["bins"]) if layer else None,
        "temps": thermal["temps"],
        "thermalStatus": thermal["status"],
        "memory": phone.memory_mb(),
        "cpuMhz": [mean([t["cpuMhz"][i] for t in ticks if len(t["cpuMhz"]) > i]) for i in range(2)],
        "gpuMhz": mean([t["gpuMhz"] for t in ticks]),
        "gpuBusy": mean([t["gpuBusy"] for t in ticks]),
        "threads": thread_load(first, ticks[-1], seconds),
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("seconds", type=float)
    parser.add_argument("label")
    parser.add_argument("--place", type=int)
    parser.add_argument("--settle", type=float, default=40)
    parser.add_argument("--window", type=float, default=5)
    args = parser.parse_args()

    awake = phone.keep_awake()
    try:
        run_bench(args)
    finally:
        phone.restore_awake(awake)


def run_bench(args):
    if args.place:
        print(f"opening place {args.place}, measuring in {args.settle:.0f} s")
        phone.launch_place(args.place)
        time.sleep(args.settle)
    pid = phone.roblox_pid()
    if not pid:
        sys.exit("Roblox is not running on the phone")
    device = phone.device_info()

    phone.timestats_start()
    windows, histograms, ticks = [], [], []
    start = time.monotonic()
    window_first = phone.tick(pid)
    window_start = start
    run_first = window_first
    try:
        while time.monotonic() - start < args.seconds:
            time.sleep(TICK_SECONDS)
            reading = phone.tick(pid)
            ticks.append(reading)
            now = time.monotonic()
            if now - window_start < args.window and now - start < args.seconds:
                continue
            layer = phone.timestats_take()
            if layer:
                histograms.append(layer["bins"])
            window = {"at": round(now - start, 1), **summarize_window(window_first, ticks, layer, now - window_start)}
            windows.append(window)
            print_window(window)
            ticks.clear()
            window_first, window_start = reading, now
    finally:
        phone.timestats_stop()

    elapsed = time.monotonic() - start
    threads = thread_load(run_first, window_first, elapsed)
    run = {
        "label": args.label,
        "place": args.place,
        "date": datetime.datetime.now().isoformat(timespec="seconds"),
        "seconds": round(elapsed, 1),
        "device": device,
        "frames": phone.frame_summary(phone.merge_bins(histograms)),
        "bins": phone.merge_bins(histograms),
        "threads": dict(sorted(threads.items(), key=lambda kv: -kv[1])),
        "windows": windows,
    }
    RUNS.mkdir(parents=True, exist_ok=True)
    path = RUNS / f"{datetime.datetime.now():%Y-%m-%d_%H%M%S}-{args.label}.json"
    path.write_text(json.dumps(run, indent=1))
    print_run(run)
    print(f"saved {path.relative_to(RUNS.parents[2])}")


def print_window(w):
    f = w["frames"]
    t = w["temps"]
    fps = f"{f['fps']:5.1f} fps p95 {f['p95']:3d} ms" if f else "  no frames        "
    cpu = "/".join(f"{c:.0f}" if c else "-" for c in w["cpuMhz"])
    print(
        f"{w['at']:6.1f}s {fps}  skin {t.get('SKIN', 0):4.1f} C ap {t.get('AP', 0):4.1f} C"
        f"  cpu {cpu} MHz gpu {w['gpuMhz'] or 0:4.0f} MHz {w['gpuBusy'] or 0:3.0f}%"
        f"  mem {w['memory']['pssMb'] or 0:4.0f} MB"
    )


def print_run(run):
    f = run["frames"]
    print()
    print(f"{run['label']}: {run['seconds']:.0f} s on {run['device']['model']}")
    if not f:
        print("no frames drawn")
        return
    print(
        f"  {f['fps']:.1f} fps   frame ms p50 {f['p50']} p90 {f['p90']} p95 {f['p95']} p99 {f['p99']} max {f['max']}"
    )
    print(
        f"  frames over 20 ms {100 * f['over20']:.1f}%  over 34 ms {100 * f['over34']:.1f}%"
        f"  over 50 ms {100 * f['over50']:.1f}%  hitches >= 100 ms: {f['hitches100']}"
    )
    top = list(run["threads"].items())[:8]
    print("  busiest threads (% of a core): " + ", ".join(f"{name} {load:.0f}" for name, load in top))


if __name__ == "__main__":
    main()
