#!/usr/bin/env python3
"""Sums a MicroProfiler dump (a phone's from mp.py, or any `.html` dump) per thread and timer, the same table
performance/ingame-2026-12-12/harness/profile.client.luau prints from Studio, so the two read side by side.

    python3 tools/phone/mpread.py <dump.html> [top] [--wait] [--under=TIMER] [--parents=TIMER]

Frame times first (the CPU frame, start to start), then the timers by self time (inclusive less its children on the
same thread) and by inclusive time, each a mean per frame. Sleep, idle and wait scopes are left out of the lists unless
--wait. --under=TIMER keeps only what runs inside a timer of that name (ProcessInput, Pass2d/PlayerGui);
--parents=TIMER sums a timer by the timers it ran under (who forced a Layout). --worst=N shows the N longest frames
instead, each with its place in the dump and what ran in it (a freeze). Needs
tools/phone/setup.sh run once (LibMP and its venv); re-runs itself under that venv."""
import os
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
VENV_PYTHON = HERE / ".venv" / "bin" / "python"
sys.path.insert(0, str(HERE / ".libmp"))

try:
    import LibMP
except ImportError:
    if VENV_PYTHON.exists() and pathlib.Path(sys.prefix).resolve() != (HERE / ".venv").resolve():
        os.execv(str(VENV_PYTHON), [str(VENV_PYTHON), *sys.argv])
    sys.exit("LibMP is missing: run tools/phone/setup.sh once")

IDLE_WORDS = ("Sleep", "Idle", "Wait")


def text(value):
    return value.decode("utf-8", errors="replace").strip() if isinstance(value, bytes) else str(value).strip()


def percentile(values, p):
    return values[min(len(values) - 1, int(len(values) * p))]


def summarize(path, top=40, keep_waits=False, under=None, parents=None, only=None):
    lines = []
    with LibMP.create() as libmp:
        session = libmp.Session.OpenFromFile(str(path))
        if session is None or not session.IsValid():
            sys.exit(f"LibMP could not open {path}")
        with session:
            tick = session.FetchGlobalDesc().tickToMsCpu
            # The last frame may still be open and the first may start mid-frame on some threads
            first, last = session.GetFrameIdMin() + 1, session.GetFrameIdMax() - 1
            if only is not None:
                first = last = only
            frames = last - first + 1
            frame_ms = sorted(
                (d.tickEndCpu - d.tickStartCpu) * tick for d in (session.FetchFrameDesc(f) for f in range(first, last + 1))
            )
            lines.append(
                f"frames {frames}  mean {sum(frame_ms) / frames:.2f}  median {percentile(frame_ms, 0.5):.2f}"
                f"  p90 {percentile(frame_ms, 0.9):.2f}  p99 {percentile(frame_ms, 0.99):.2f}  max {frame_ms[-1]:.2f} ms"
            )

            thread_names, timer_names = {}, {}

            def thread_of(thread_id):
                if thread_id not in thread_names:
                    desc = session.FetchThreadDesc(thread_id)
                    thread_names[thread_id] = text(desc.threadName) if desc else str(thread_id)
                return thread_names[thread_id]

            def timer_of(timer_id):
                if timer_id not in timer_names:
                    desc = session.FetchTimerDesc(timer_id)
                    timer_names[timer_id] = text(desc.timerName) if desc else f"timer{timer_id}"
                return timer_names[timer_id]

            stats = {}  # "thread|timer" -> [self ms, inclusive ms, count]
            child_sums = {}
            with session.CreateLogIterator() as iterator:
                iterator.Configure({"SkipGpuThreads": True, "SkipEvents": True})
                state = iterator.GetState()
                iterator.RewindTo(first, last)
                while iterator.Step():
                    if not state.IsExit() or state.ThreadStackIsUnderflowed() or state.ThreadStackWasOverflowed():
                        continue
                    depth = state.ThreadStackDepth()
                    entered = iterator.GetCurrentThreadStackElement(depth)
                    if not entered:
                        continue
                    sums = child_sums.setdefault(state.ThreadId(), {})
                    inclusive = (state.Timestamp() - entered.EnterTimestamp()) * tick
                    children = sums.get(depth, 0)
                    sums[depth] = 0
                    if depth > 0:
                        sums[depth - 1] = sums.get(depth - 1, 0) + inclusive
                    key = f"{thread_of(state.ThreadId())}|{timer_of(state.TimerId())}"
                    if parents:
                        # A timer named `parents`, by the chain of timers it ran under (innermost three).
                        if timer_of(state.TimerId()) != parents:
                            continue
                        chain = []
                        for level in range(depth - 1, -1, -1):
                            parent = iterator.GetCurrentThreadStackElement(level)
                            name = timer_of(parent.EnterTimerId()) if parent else "?"
                            if name in ("deferredThreads", "Thread (FG)", "TS::JobStep", "TS::ArbiterStep"):
                                break
                            chain.append(name)
                            if len(chain) == 3:
                                break
                        key = "by|" + (" < ".join(chain) or "(top)")
                    if under:
                        # Only what runs inside a timer named `under` (at any depth), keyed by its own name.
                        inside = False
                        for level in range(depth - 1, -1, -1):
                            parent = iterator.GetCurrentThreadStackElement(level)
                            if parent and timer_of(parent.EnterTimerId()) == under:
                                inside = True
                                break
                        if not inside:
                            continue
                    entry = stats.setdefault(key, [0.0, 0.0, 0])
                    entry[0] += inclusive - children
                    entry[1] += inclusive
                    entry[2] += 1

    rows = [
        (key, s / frames, i / frames, n / frames)
        for key, (s, i, n) in stats.items()
        if keep_waits or not any(word in key.split("|", 1)[1] for word in IDLE_WORDS)
    ]
    lines.append("")
    lines.append("by self time (ms a frame)")
    for key, self_ms, incl_ms, count in sorted(rows, key=lambda r: -r[1])[:top]:
        lines.append(f"  self {self_ms:7.3f}  incl {incl_ms:7.3f}  n {count:6.1f}  {key}")
    lines.append("")
    lines.append("by inclusive time (ms a frame)")
    for key, self_ms, incl_ms, count in sorted(rows, key=lambda r: -r[2])[:top]:
        lines.append(f"  incl {incl_ms:7.3f}  self {self_ms:7.3f}  n {count:6.1f}  {key}")
    return "\n".join(lines)


def longest(path, count):
    """The `count` longest frames, in order: (frame id, ms, seconds into the dump)."""
    with LibMP.create() as libmp:
        session = libmp.Session.OpenFromFile(str(path))
        with session:
            tick = session.FetchGlobalDesc().tickToMsCpu
            ids = range(session.GetFrameIdMin() + 1, session.GetFrameIdMax())
            descs = {f: session.FetchFrameDesc(f) for f in ids}
            start = descs[ids[0]].tickStartCpu
            rows = [(f, (d.tickEndCpu - d.tickStartCpu) * tick, (d.tickStartCpu - start) * tick / 1000)
                    for f, d in descs.items()]
    return sorted(sorted(rows, key=lambda row: -row[1])[:count])


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args:
        sys.exit(__doc__)
    under = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--under=")), None)
    parents = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--parents=")), None)
    worst = next((int(a.split("=", 1)[1]) for a in sys.argv[1:] if a.startswith("--worst=")), None)
    if worst:
        for frame, ms, at in longest(args[0], worst):
            print(f"===== frame {frame}: {ms:.0f} ms, {at:.2f} s in")
            print(summarize(args[0], int(args[1]) if len(args) > 1 else 25, "--wait" in sys.argv, under, parents, frame))
        sys.exit()
    print(summarize(args[0], int(args[1]) if len(args) > 1 else 40, "--wait" in sys.argv, under, parents))
