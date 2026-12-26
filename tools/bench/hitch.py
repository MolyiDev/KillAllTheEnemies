#!/usr/bin/env python3
"""What the engine and the game did in each long frame of something short (a scene, a screen's open, a boss coming on).

    python3 tools/bench/hitch.py game <label> [--map=FossilDig] [--keep] [--over=11] [--log=<regex>] "<seconds>:<console command>" ...

Starts a playtest (one running is somebody else's: it stops there), then for each step runs the command (none after the
colon: only waits) and watches `seconds`; every frame over 11 ms (--over: another floor,
to see what an ordinary frame is made of) is written down with its timers, own time and inclusive
(hitch.client.luau). Saved as performance/bench/runs/<date>-hitch-<label>.json, printed short. Studio's window must be on show
for what the world costs to draw. --log: the playtest's output lines that match, after the last step."""
import datetime
import json
import re
import signal
import sys
import time

from bench import HERE, RUNS, TITLES, is_on_show, pick_map

# execute_luau has copies of its own of every module, its console with no words in it: a script of the playtest's own passes
# the words on. Put in the place before the playtest, taken out after it.
DOOR = """local door = Instance.new("BindableFunction")
door.Name = "HitchDoor"
door.OnInvoke = function(text)
	require(game:GetService("ReplicatedStorage").Packages.conch).execute(text)
	return "asked"
end
door.Parent = game:GetService("ReplicatedStorage")"""
SCRIPTS = 'game:GetService("StarterPlayer").StarterPlayerScripts'
COMMAND = 'return game:GetService("ReplicatedStorage").HitchDoor:Invoke(%s)'


def take_out(studio):
    studio.luau(f'local old = {SCRIPTS}:FindFirstChild("HitchDoor") if old then old:Destroy() end')


def main(argv):
    from studio_mcp import PLACES, Studio, lua_string
    words = [a for a in argv if not a.startswith("--")]
    place, label, steps = words[0], words[1], [s.split(":", 1) for s in words[2:]]
    keep = "--keep" in argv
    log = next((a[6:] for a in argv if a.startswith("--log=")), None)
    over = next((a[7:] for a in argv if a.startswith("--over=")), None)
    map_name = next((a[6:] for a in argv if a.startswith("--map=")), None)
    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        sys.exit("a playtest is running there already: it is somebody else's")
    shown = is_on_show(TITLES[place])
    print("on show" if shown else "NOT on show: what the world costs to draw is missing")
    saved = pick_map(studio, map_name) if map_name else None
    out = []
    # One left by a run cut short.
    take_out(studio)
    studio.luau(f'local s = Instance.new("LocalScript") s.Name = "HitchDoor" s.Source = {lua_string(DOOR)} s.Parent = {SCRIPTS}')
    try:
        studio.play()
        for _ in range(60):
            time.sleep(2)
            try:
                if studio.luau('local p = game:GetService("Players").LocalPlayer return p ~= nil and p.Character ~= nil', "Client"):
                    break
            except (SystemExit, Exception):
                continue
        time.sleep(12)
        reader = (HERE / "hitch.client.luau").read_text()
        if over:
            reader = reader.replace("local OVER_MS = 11", f"local OVER_MS = {float(over)}", 1)
        studio.luau(reader, "Client")
        for seconds, command in steps:
            # What the last read cost is still in the profiler.
            time.sleep(1.5)
            studio.luau('return game:GetService("ReplicatedStorage").HitchProbe:Invoke("Begin")', "Client")
            said = studio.luau(COMMAND % lua_string(command), "Client") if command else "wait"
            time.sleep(float(seconds))
            frames = studio.luau('return game:GetService("ReplicatedStorage").HitchProbe:Invoke("Read")', "Client") or []
            out.append({"Command": command, "Said": said, "Frames": frames})
            show(out[-1])
        if log:
            lines = [l for l in studio.call("get_console_output").splitlines() if re.search(log, l)]
            print("\n".join(lines))
    finally:
        if not keep:
            studio.stop()
            time.sleep(3)
            take_out(studio)
            if map_name:
                pick_map(studio, saved)
        studio.close()
        path = RUNS / f"{datetime.datetime.now():%Y-%m-%d_%H%M}-hitch-{label}.json"
        path.write_text(json.dumps({"OnShow": shown, "Steps": out}))
        print("->", path)


def show(step):
    print(f"\n=== {step['Command'] or '(wait)'}   [{str(step['Said'])[:90]}]")
    for f in step["Frames"]:
        print(f"  {f['At']:6.2f} s (clock {f.get('Clock', 0):.3f})  {f['Ms']:5.1f} ms (frame {f.get('FrameMs', 0):.1f}) {f.get('Error', '')}")
        came = sorted((f.get("Fresh") or {}).items(), key=lambda x: -x[1])
        if came:
            print("      came " + ", ".join(f"{k} {n}" for k, n in came[:10]))
        for name, index in (("own ", 1), ("incl", 2)):
            rows = f.get("Self" if index == 1 else "Incl") or []
            print(f"      {name} " + "; ".join(f"{r[0].replace('RBX ', '').strip()} {r[index]:.1f}" for r in rows[:12] if r[index] > 0.4))


if __name__ == "__main__":
    # Killed (a `timeout` round it), it still stops the playtest it started: one left up looked like somebody else's.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit("cut off"))
    main(sys.argv[1:])
