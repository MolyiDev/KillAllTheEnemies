#!/usr/bin/env python3
"""Which of the game's threads were busy on the phone, and what they stood waiting for, kept beside a benchmark run: a
freeze that comes once in ten runs is explained by the run it came in, with no MicroProfiler dump (writing one is a 3 s
freeze of its own).

    python3 tools/phone/threads.py record <out.txt>                      until killed. **Never beside a run whose numbers
                                                                         are compared: it takes half a core of an A13, and
                                                                         every frame is 10 to 20% longer (2026-12-26)**
    python3 tools/phone/threads.py read <out.txt> [HH:MM:SS HH:MM:SS]    a line for each reading, or those between two times

A line: the CPU ms of the busiest threads since the reading before (FunctionMarshal is the game's own), the memory left;
DISK, the ms a thread stood waiting for the storage; WAITED, the ms the whole phone did, for storage or memory; STUCK, the
threads that could not even be interrupted.
"""
import collections
import re
import subprocess
import sys

LOOP = ('while true; do p=$(pidof com.roblox.client); [ -n "$p" ] && { echo "@ $(date +%H:%M:%S.%N)"; '
        'cat /proc/$p/task/*/stat 2>/dev/null; grep -E "MemAvailable|SwapFree" /proc/meminfo; '
        'grep -E "pgmajfault|pswpin |pswpout " /proc/vmstat; for w in io memory cpu; do sed "s/^/$w /" /proc/pressure/$w; done; '
        '}; sleep 0.3; done')
TICK_MS = 10


def seconds(clock):
    h, m, s = clock.split(":")
    return int(h) * 3600 + int(m) * 60 + float(s)


def readings(path):
    now = None
    for line in open(path, errors="replace"):
        if line.startswith("@ "):
            if now:
                yield now
            now = {"At": line[2:14], "Threads": {}, "Memory": {}}
        elif now is None:
            continue
        elif found := re.match(r"(\d+) \((.*)\) (\S) (.*)", line):
            rest = found.group(4).split()
            # /proc/<pid>/task/<tid>/stat: utime and stime its 14th and 15th fields, majflt the 12th, the wait for storage the 42nd.
            now["Threads"][found.group(1)] = (found.group(2).strip(), int(rest[10]) + int(rest[11]), int(rest[8]), found.group(3), int(rest[38]))
        elif found := re.match(r"(io|memory|cpu) (some|full) .*total=(\d+)", line):
            # Pressure: microseconds in which something (or everything) on the phone stood waiting for it.
            now["Memory"][f"{found.group(1)} {found.group(2)}"] = int(found.group(3))
        elif found := re.match(r"(\w+):?\s+(\d+)", line):
            now["Memory"][found.group(1)] = int(found.group(2))
    if now:
        yield now


def between(a, b):
    spent = collections.Counter()
    faults = collections.Counter()
    disk = collections.Counter()
    for tid, (name, ticks, major, _, waited) in b["Threads"].items():
        before = a["Threads"].get(tid)
        spent[name] += (ticks - (before[1] if before else 0)) * TICK_MS
        faults[name] += major - (before[2] if before else 0)
        disk[name] += (waited - (before[4] if before else 0)) * TICK_MS
    return spent, faults, disk


def show(a, b):
    wall = (seconds(b["At"]) - seconds(a["At"])) * 1000
    spent, faults, disk = between(a, b)
    memory = b["Memory"]
    swapped = (memory.get("pswpin", 0) - a["Memory"].get("pswpin", 0)) * 4 // 1024
    waits = "  ".join(f"{kind} {ms}" for kind in ("io full", "memory full", "io some", "memory some")
                      if (ms := (memory.get(kind, 0) - a["Memory"].get(kind, 0)) // 1000) > 50)
    stuck = collections.Counter(name for name, _, _, state, _ in b["Threads"].values() if state == "D")
    print(f"{a['At']} +{wall:5.0f} ms  free {memory.get('MemAvailable', 0) // 1024} MB  swapped in {swapped} MB  "
          + "  ".join(f"{name} {ms}" + (f" ({faults[name]} faults)" if faults[name] > 20 else "") for name, ms in spent.most_common(6) if ms > 0)
          + "".join(f"  | DISK {name} {ms}" for name, ms in disk.most_common(3) if ms > 50)
          + (f"  | WAITED {waits}" if waits else "") + (f"  | STUCK {dict(stuck)}" if stuck else ""))


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ("record", "read"):
        sys.exit(__doc__)
    if sys.argv[1] == "record":
        with open(sys.argv[2], "w") as out:
            subprocess.run(["adb", "shell", LOOP], stdout=out)
        return
    known = list(readings(sys.argv[2]))
    if len(sys.argv) > 4:
        low, high = seconds(sys.argv[3]), seconds(sys.argv[4])
        known = [r for r in known if low <= seconds(r["At"]) <= high]
    for a, b in zip(known, known[1:]):
        show(a, b)


if __name__ == "__main__":
    main()
