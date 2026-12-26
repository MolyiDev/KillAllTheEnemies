#!/usr/bin/env python3
"""One long frame of a MicroProfiler dump laid out in time: what ran on each thread, from when to when, so what waited for
what is seen (mpread.py only sums).

    python3 tools/phone/mpline.py <dump.html> [--frame=N | --worst=1] [--over=4] [--threads=C,Main] [--series=TIMER,TIMER]

Frames are numbered as mpread.py --worst prints them, the frame and the one before it are laid out, timers of --over ms or
more, indented by depth. --series: instead, ms and count of each named timer (own time, every thread) frame by frame."""
import os
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE / ".libmp"))
from mpread import IDLE_WORDS, LibMP, longest, text  # re-runs itself under its venv


def option(name, default=None):
    return next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith(f"--{name}=")), default)


def walk(path, first, last):
    """Yields (frame start ms list once, then) (thread, timer, depth, start ms, inclusive ms, own ms)."""
    with LibMP.create() as libmp:
        session = libmp.Session.OpenFromFile(str(path))
        with session:
            tick = session.FetchGlobalDesc().tickToMsCpu
            zero = session.FetchFrameDesc(first).tickStartCpu
            starts = [(session.FetchFrameDesc(f).tickStartCpu - zero) * tick for f in range(first, last + 1)]
            threads, timers, sums, out = {}, {}, {}, []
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
                    who, what = state.ThreadId(), state.TimerId()
                    if who not in threads:
                        desc = session.FetchThreadDesc(who)
                        threads[who] = text(desc.threadName) if desc else str(who)
                    if what not in timers:
                        desc = session.FetchTimerDesc(what)
                        timers[what] = text(desc.timerName) if desc else f"timer{what}"
                    whole = (state.Timestamp() - entered.EnterTimestamp()) * tick
                    mine = sums.setdefault(who, {})
                    own = whole - mine.pop(depth, 0)
                    mine[depth - 1] = mine.get(depth - 1, 0) + whole
                    out.append((threads[who], timers[what], depth, (entered.EnterTimestamp() - zero) * tick, whole, own))
            return starts, out


def main():
    path = sys.argv[1]
    series = option("series")
    if series:
        names = series.split(",")
        with LibMP.create() as libmp:
            session = libmp.Session.OpenFromFile(str(path))
            with session:
                first, last = session.GetFrameIdMin() + 1, session.GetFrameIdMax() - 1
        starts, rows = walk(path, first, last)
        print("frame    ms  " + "  ".join(n[:22].rjust(22) for n in names))
        for index, start in enumerate(starts):
            until = starts[index + 1] if index + 1 < len(starts) else start + 1e9
            cells = []
            for name in names:
                own = [r[5] for r in rows if r[1] == name and start <= r[3] < until]
                cells.append(f"{sum(own):8.1f} n{len(own):4d}".rjust(22))
            print(f"{first + index:5d} {min(until - start, 9999):6.0f}  " + "  ".join(cells))
        return
    frame = int(option("frame") or longest(path, int(option("worst", "1")))[0][0])
    over = float(option("over", "4"))
    wanted = option("threads")
    starts, rows = walk(path, frame - 1, frame)
    print(f"frame {frame - 1} from 0 ms, frame {frame} from {starts[1]:.0f} ms")
    for thread in sorted({r[0] for r in rows}):
        if wanted and not any(w in thread for w in wanted.split(",")):
            continue
        kept = [r for r in rows if r[0] == thread and r[4] >= over and not any(w in r[1] for w in IDLE_WORDS)]
        if kept:
            print(f"== {thread}")
        for _, timer, depth, start, whole, own in sorted(kept, key=lambda r: (r[3], r[2])):
            print(f"  {start:7.1f} - {start + whole:7.1f}  {whole:6.1f} own {own:6.1f}  {'  ' * min(depth, 14)}{timer}")


if __name__ == "__main__":
    main()
