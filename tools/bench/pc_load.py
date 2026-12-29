#!/usr/bin/env python3
"""What the PC was doing while a benchmark ran on it, once a second, the game's own share apart from everything else's: a slow
phase may be another program's fault.

    python3 tools/bench/pc_load.py [seconds] [game's processes, a regex]      (prints it live)

bench.py keeps one going through every run on this PC and marks the phases something else was busy in (`busy`)."""
import collections
import os
import pathlib
import re
import sys
import threading
import time

THREADS = os.cpu_count() or 1
TICKS = os.sysconf("SC_CLK_TCK")
# Past these, by anything but the game, a phase is not to be believed: a third of the threads, a disk mostly at work, tasks
# held up by one, a graphics chip shared, little memory left.
OTHERS_CPU, DISK, HELD_UP, OTHERS_GPU, FREE_GB = 33, 60, 10, 25, 3


def _cpu_times():
    fields = [int(n) for n in pathlib.Path("/proc/stat").read_text().split("\n", 1)[0].split()[1:9]]
    return sum(fields), fields[3] + fields[4]


def _processes():
    """{pid: (ticks, name)}"""
    found = {}
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            text = pathlib.Path(f"/proc/{pid}/stat").read_text()
        except OSError:
            continue
        name, rest = text[text.index("(") + 1:text.rindex(")")], text[text.rindex(")") + 2:].split()
        found[pid] = (int(rest[11]) + int(rest[12]), name)
    return found


def _disks():
    """{disk: (ms at work, sectors moved)}"""
    found = {}
    for line in pathlib.Path("/proc/diskstats").read_text().splitlines():
        f = line.split()
        if re.fullmatch(r"sd[a-z]|nvme\d+n\d+", f[2]):
            found[f[2]] = (int(f[12]), int(f[5]) + int(f[9]))
    return found


def _held_up(what):
    """Percent of the last 10 s some task waited on `what`."""
    try:
        return float(re.search(r"some avg10=([\d.]+)", pathlib.Path(f"/proc/pressure/{what}").read_text())[1])
    except (OSError, TypeError):
        return 0.0


def _memory():
    text = pathlib.Path("/proc/meminfo").read_text()
    read = {k: int(re.search(rf"{k}:\s+(\d+)", text)[1]) / 1048576 for k in ("MemAvailable", "SwapTotal", "SwapFree")}
    return read["MemAvailable"], read["SwapTotal"] - read["SwapFree"]


class Watch(threading.Thread):
    """Samples until stopped. `game`: a regex of its processes' command lines."""

    def __init__(self, game, seconds=1.0):
        super().__init__(daemon=True)
        self.game, self.every, self.samples, self.isOver = re.compile(game), seconds, [], threading.Event()
        self.mine = {}
        amd = [p for p in pathlib.Path("/sys/class/drm").glob("card[0-9]/device/gpu_busy_percent")]
        self.amd = amd[0] if amd else None

    def is_game(self, pid):
        if pid not in self.mine:
            # The group too: Sober's own process calls itself /proc/self/exe.
            try:
                line = "".join(pathlib.Path(f"/proc/{pid}/{what}").read_bytes().replace(b"\0", b" ").decode(errors="replace")
                               for what in ("cmdline", "cgroup"))
            except OSError:
                return False
            self.mine[pid] = bool(self.game.search(line)) and "bench.py" not in line
        return self.mine[pid]

    def nvidia(self):
        import subprocess
        read = subprocess.run(["nvidia-smi", "--query-gpu=utilization.gpu,memory.used", "--format=csv,noheader,nounits"],
                              capture_output=True, text=True, check=False).stdout.split(",")
        return (int(read[0]), int(read[1])) if len(read) == 2 else (0, 0)

    def run(self):
        total, idle = _cpu_times()
        procs, disks, at = _processes(), _disks(), time.time()
        while not self.isOver.wait(self.every):
            now = time.time()
            took, (total2, idle2), procs2, disks2 = now - at, _cpu_times(), _processes(), _disks()
            others, game = collections.Counter(), 0.0
            for pid, (ticks, name) in procs2.items():
                share = (ticks - procs.get(pid, (0 if pid not in procs else ticks, ""))[0]) / TICKS / took * 100 / THREADS
                if share <= 0:
                    continue
                if self.is_game(pid):
                    game += share
                else:
                    others[name] += share
            disk = max(((v[0] - disks.get(k, v)[0]) / took / 10, k) for k, v in disks2.items())
            moved = sum(v[1] - disks.get(k, v)[1] for k, v in disks2.items()) * 512 / took / 1e6
            free, swapped = _memory()
            gpu, vram = self.nvidia()
            self.samples.append({
                "At": now, "Cpu": 100 * (1 - (idle2 - idle) / max(total2 - total, 1)), "Game": game,
                "Others": sum(others.values()), "Who": [f"{n} {s:.0f}%" for n, s in others.most_common(3)],
                "Disk": min(disk[0], 100), "DiskOf": disk[1], "DiskMb": moved, "FreeGb": free, "SwapGb": swapped,
                "Nvidia": gpu, "NvidiaMb": vram, "Amd": int(self.amd.read_text()) if self.amd else 0,
                "CpuWait": _held_up("cpu"), "DiskWait": _held_up("io"), "MemWait": _held_up("memory"),
            })
            total, idle, procs, disks, at = total2, idle2, procs2, disks2, now

    def stop(self):
        self.isOver.set()
        self.join(5)

    def between(self, start, end):
        """The PC over a phase: its means, and in `Busy` what else was at work past the marks above."""
        found = [s for s in self.samples if start < s["At"] <= end + self.every]
        if not found:
            return None
        mean = {k: round(sum(s[k] for s in found) / len(found), 1)
                for k in ("Cpu", "Game", "Others", "Disk", "DiskMb", "FreeGb", "SwapGb", "Nvidia", "Amd", "CpuWait", "DiskWait", "MemWait")}
        busy = []
        if mean["Others"] > OTHERS_CPU:
            busy.append(f"processor {mean['Others']:.0f}% by others ({', '.join(max(found, key=lambda s: s['Others'])['Who'])})")
        if mean["Disk"] > DISK or mean["DiskWait"] > HELD_UP:
            busy.append(f"disk {mean['Disk']:.0f}%")
        if min(s["FreeGb"] for s in found) < FREE_GB or mean["MemWait"] > HELD_UP:
            busy.append(f"memory {mean['FreeGb']:.1f} GB free")
        mean["Busy"] = busy
        return mean


def line(s):
    return (f"cpu {s['Cpu']:3.0f}% (game {s['Game']:.0f}, others {s['Others']:.0f}: {', '.join(s['Who'])})  "
            f"ram {s['FreeGb']:.1f} GB free, swap {s['SwapGb']:.1f}  disk {s['Disk']:.0f}% {s['DiskMb']:.0f} MB/s  "
            f"nvidia {s['Nvidia']}%  radeon {s['Amd']}%  held up cpu {s['CpuWait']:.0f} disk {s['DiskWait']:.0f}")


if __name__ == "__main__":
    watch = Watch(sys.argv[2] if len(sys.argv) > 2 else r"(?i)sober|RobloxStudio|wineserver")
    watch.start()
    time.sleep(float(sys.argv[1]) if len(sys.argv) > 1 else 5)
    watch.stop()
    for sample in watch.samples:
        print(line(sample))
