"""adb access to an Android phone running Roblox: the readings the bench and the MicroProfiler fetch share. Nothing here
needs root: frame times come from SurfaceFlinger's time stats for Roblox's own surface, clocks and GPU load from sysfs,
temperatures from the thermal service, threads from /proc."""
import re
import subprocess
import urllib.parse

PACKAGE = "com.roblox.client"
CLOCK_TICKS = 100  # /proc stat times are in 1/100 s on Android


def adb(*args, check=True, timeout=30):
    out = subprocess.run(["adb", *args], capture_output=True, text=True, timeout=timeout)
    if check and out.returncode != 0:
        raise RuntimeError(f"adb {' '.join(args)}: {out.stderr.strip() or out.stdout.strip()}")
    return out.stdout


def shell(command, timeout=30):
    return adb("shell", command, timeout=timeout)


def device_info():
    props = {
        key: shell(f"getprop {prop}").strip()
        for key, prop in {
            "model": "ro.product.model",
            "android": "ro.build.version.release",
            "soc": "ro.hardware",
        }.items()
    }
    refresh = re.search(r"refresh-rate\s*:\s*([\d.]+)", shell("dumpsys SurfaceFlinger | grep -m1 refresh-rate"))
    props["refreshHz"] = float(refresh.group(1)) if refresh else None
    props["gpu"] = shell("cat /sys/kernel/gpu/gpu_model 2>/dev/null").strip()
    return props


def roblox_pid():
    pid = shell(f"pidof {PACKAGE}").strip()
    return int(pid.split()[0]) if pid else None


def launch_place(place_id, data=""):
    """Opens a place in the Roblox app as a link would: joins a public server of it on the phone's account. `data`: the
    link's launchData (BenchService takes `bench:<words>` in the test experience)."""
    link = f"roblox://placeId={place_id}" + (f"&launchData={urllib.parse.quote(data, safe='')}" if data else "")
    shell(f"am start -a android.intent.action.VIEW -d '{link}' {PACKAGE}")


def keep_awake():
    """Keeps the screen on while plugged in (a dimmed or sleeping screen draws nothing). Returns the old setting."""
    old = shell("settings get global stay_on_while_plugged_in").strip()
    shell("svc power stayon usb")
    shell("input keyevent KEYCODE_WAKEUP")
    return old


def restore_awake(old):
    shell(f"settings put global stay_on_while_plugged_in {old if old.isdigit() else 0}")


# Time stats ------------------------------------------------------------------------------------------------------


def timestats_start():
    shell("dumpsys SurfaceFlinger --timestats -enable -clear")


def timestats_stop():
    shell("dumpsys SurfaceFlinger --timestats -disable")


def timestats_take():
    """The present-to-present histogram of Roblox's game surface since the last take, then cleared. Bins are ms -> count.
    The surface with the most frames wins: the app has several, and the menu's own layer draws ~1 fps."""
    text = shell("dumpsys SurfaceFlinger --timestats -dump -clear")
    best = None
    for block in text.split("layerName = ")[1:]:
        name = block.split("\n", 1)[0]
        if PACKAGE not in name:
            continue
        total = int(re.search(r"totalFrames = (\d+)", block).group(1))
        hist = re.search(r"present2present histogram is as below:\n(.*)", block)
        bins = {}
        if hist:
            for ms, count in re.findall(r"(\d+)ms=(\d+)", hist.group(1)):
                if int(count):
                    bins[int(ms)] = int(count)
        dropped = re.search(r"droppedFrames = (\d+)", block)
        janky = re.search(r"jankyFrames = (\d+)", block)
        layer = {
            "layer": name,
            "frames": total,
            "dropped": int(dropped.group(1)) if dropped else 0,
            "janky": int(janky.group(1)) if janky else 0,
            "bins": bins,
        }
        if best is None or total > best["frames"]:
            best = layer
    return best


def frame_summary(bins):
    """Frame-time figures from a histogram. A bin is the gap up to the next frame, so the gaps add up to the time the
    surface drew; fps is frames over that time, not frames over the wall clock (a paused surface is not 0 fps)."""
    gaps = sorted(bins.items())
    count = sum(c for _, c in gaps)
    if count == 0:
        return None
    total_ms = sum(ms * c for ms, c in gaps)

    def percentile(p):
        target = p * count
        seen = 0
        for ms, c in gaps:
            seen += c
            if seen >= target:
                return ms
        return gaps[-1][0]

    def share_over(limit):
        return sum(c for ms, c in gaps if ms > limit) / count

    return {
        "frames": count,
        "fps": 1000 * count / total_ms if total_ms else None,
        "p50": percentile(0.5),
        "p90": percentile(0.9),
        "p95": percentile(0.95),
        "p99": percentile(0.99),
        "max": gaps[-1][0],
        "over20": share_over(20),  # under 50 fps
        "over34": share_over(34),  # under 30 fps
        "over50": share_over(50),
        "hitches100": sum(c for ms, c in gaps if ms >= 100),
    }


def merge_bins(histograms):
    merged = {}
    for bins in histograms:
        for ms, count in bins.items():
            merged[ms] = merged.get(ms, 0) + count
    return merged


# Machine readings ------------------------------------------------------------------------------------------------

TICK_SCRIPT = (
    "echo C $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq "
    "/sys/devices/system/cpu/cpu4/cpufreq/scaling_cur_freq); "
    "echo G $(cat /sys/kernel/gpu/gpu_clock /sys/kernel/gpu/gpu_busy 2>/dev/null); "
)


def tick(pid):
    """One cheap reading: CPU clusters' clocks (MHz), the GPU's clock and load, and every Roblox thread's CPU ticks."""
    # A thread that ends between the glob and the read makes cat fail: the rest of the reading still stands.
    text = shell(TICK_SCRIPT + f"cat /proc/{pid}/task/*/stat 2>/dev/null; true")
    reading = {"cpuMhz": [], "gpuMhz": None, "gpuBusy": None, "threads": {}}
    for line in text.splitlines():
        if line.startswith("C "):
            reading["cpuMhz"] = [int(v) // 1000 for v in line.split()[1:]]
        elif line.startswith("G "):
            parts = line.replace("%", "").split()[1:]
            if len(parts) >= 2:
                reading["gpuMhz"], reading["gpuBusy"] = int(parts[0]) // 1000, int(parts[1])  # kHz, 0 while powered off
        elif "(" in line:
            tid = int(line.split(" ", 1)[0])
            name = line[line.index("(") + 1 : line.rindex(")")].strip()
            fields = line[line.rindex(")") + 2 :].split()
            # fields[11], [12] are utime and stime once pid and comm are stripped
            reading["threads"][tid] = (name, int(fields[11]) + int(fields[12]))
    return reading


def temperatures():
    """The thermal service's current temperatures (deg C by sensor) and Android's thermal status (0 none .. 6 shutdown)."""
    text = shell("dumpsys thermalservice")
    status = re.search(r"Thermal Status: (\d+)", text)
    current = text.split("Current temperatures from HAL:", 1)[-1].split("Current cooling devices", 1)[0]
    temps = {name: float(value) for value, name in re.findall(r"mValue=([\d.]+), mType=\d+, mName=(\w+)", current)}
    return {"status": int(status.group(1)) if status else None, "temps": temps}


def memory_mb():
    text = shell(f"dumpsys meminfo {PACKAGE}")
    pss = re.search(r"TOTAL PSS:\s+(\d+)", text)
    graphics = re.search(r"Graphics:\s+(\d+)", text)
    return {
        "pssMb": int(pss.group(1)) / 1024 if pss else None,
        "graphicsMb": int(graphics.group(1)) / 1024 if graphics else None,
    }
