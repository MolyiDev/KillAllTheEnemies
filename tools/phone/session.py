#!/usr/bin/env python3
"""Records a whole game on the phone, however long: bench.py's windows end to end, and between two of them, every
--every seconds, a screenshot and a MicroProfiler dump.

    python3 tools/phone/session.py <label> [--every S] [--frames N] [--window S] [--max S]

Stop it with SIGINT or SIGTERM, or by closing Roblox. It is saved after every window, in
performance/phone/runs/<date>-<label>/ (run.json, the shots, output.log: the client's printed lines); the dumps go to
performance/phone/mp/. Dumps and shots are taken outside the windows, so their cost is not in the frame times."""
import argparse
import datetime
import json
import signal
import subprocess
import sys
import time

import bench
import mp
import phone

GONE_SECONDS = 60


def stop(*_):
    raise KeyboardInterrupt


def is_in_front():
    return phone.PACKAGE in phone.shell("dumpsys window | grep mCurrentFocus")


def follow_output(pid, path):
    with open(path, "ab") as out:
        return subprocess.Popen(
            ["adb", "logcat", f"--pid={pid}", "-T", "1", "-v", "time", "-e", "FLog::Output"], stdout=out, stderr=out
        )


def take_window(pid, seconds):
    phone.timestats_take()
    first, start, ticks = phone.tick(pid), time.monotonic(), []
    while time.monotonic() - start < seconds:
        time.sleep(bench.TICK_SECONDS)
        ticks.append(phone.tick(pid))
    layer = phone.timestats_take()
    window = bench.summarize_window(first, ticks, layer, time.monotonic() - start)
    window["bins"] = layer["bins"] if layer else {}
    return window


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("label")
    parser.add_argument("--every", type=float, default=60)
    parser.add_argument("--frames", type=int, default=30)
    parser.add_argument("--window", type=float, default=5)
    parser.add_argument("--max", type=float, default=3 * 3600)
    args = parser.parse_args()
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    folder = bench.RUNS / f"{datetime.datetime.now():%Y-%m-%d_%H%M%S}-{args.label}"
    folder.mkdir(parents=True)
    run = {"label": args.label, "date": datetime.datetime.now().isoformat(timespec="seconds"), "windows": [], "dumps": []}
    run["device"] = phone.device_info()

    def save():
        run["bins"] = phone.merge_bins([w["bins"] for w in run["windows"]])
        run["frames"] = phone.frame_summary(run["bins"])
        whole = folder / "run.json.tmp"
        whole.write_text(json.dumps(run, indent=1))
        whole.replace(folder / "run.json")

    awake = phone.keep_awake()
    start = seen = time.monotonic()
    last_dump, log, log_pid = start - args.every + 15, None, None
    print(f"recording to {folder}", flush=True)
    try:
        phone.timestats_start()
        while time.monotonic() - start < args.max and time.monotonic() - seen < GONE_SECONDS:
            try:
                pid = phone.roblox_pid()
            except Exception:
                pid = None
            if not pid:
                time.sleep(2)
                continue
            seen = time.monotonic()
            try:
                if log is None or log.poll() is not None or log_pid != pid:
                    if log:
                        log.terminate()
                    log, log_pid = follow_output(pid, folder / "output.log"), pid
                at = time.monotonic() - start
                window = take_window(pid, args.window)
                window["at"] = round(at, 1)
                window["clock"] = datetime.datetime.now().isoformat(timespec="seconds")
                window["inFront"] = is_in_front()
                run["windows"].append(window)
                bench.print_window(window)
                if window["inFront"] and time.monotonic() - last_dump >= args.every:
                    last_dump = time.monotonic()
                    dump = {"at": round(last_dump - start, 1), "shot": f"{last_dump - start:05.0f}.png"}
                    with open(folder / dump["shot"], "wb") as shot:
                        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=shot, timeout=20)
                    try:
                        dump["mp"] = mp.fetch(f"{args.label}-{last_dump - start:05.0f}s", args.frames).name
                    except SystemExit as error:
                        dump["error"] = str(error)
                        print(error)
                    run["dumps"].append(dump)
                save()
            except Exception as error:  # the cable or Roblox went for a moment: what is recorded stands
                print(f"skipped: {error!r}")
                time.sleep(2)
            sys.stdout.flush()
    except KeyboardInterrupt:
        pass
    finally:
        save()
        if log:
            log.terminate()
        try:
            phone.timestats_stop()
            phone.restore_awake(awake)
        except Exception as error:
            print(f"phone not put back: {error!r}")
    print(f"saved {folder}, {len(run['windows'])} windows, {len(run['dumps'])} dumps: {run['frames']}")


if __name__ == "__main__":
    main()
