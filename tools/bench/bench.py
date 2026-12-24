#!/usr/bin/env python3
"""The whole game's benchmark: every screen, ability, gun, enemy, boss move, event, look and place, one after another,
each measured by the game itself (src/*/Client/Bench) and, in Studio, by its MicroProfiler (LibMP).

    python3 tools/bench/bench.py studio game|lobby|afk <label> [--only=word,word] [--map=FossilDig] [--keep] [--fast] [--hidden]
        Starts a playtest (one already running is somebody else's: it stops there), runs every case, or those whose
        names hold a word, and stops it (--keep leaves it up). About 45 minutes for a whole place, 25 with --fast, which
        leaves the MicroProfiler out: frame lengths and the labelled hooks only. The window must be on show the whole time;
        --map plays a map other than the one saved in the place (ServerStorage.StudioMap, put back after).
        --hidden runs without: what the scripts and the UI cost is right, what the world costs to draw is missing.
    python3 tools/bench/bench.py phone <label> [--dumps] [--catch]
        Reads a bench running on the phone (adb logcat) until it is done: start it there with the console's `bench`
        or the admin panel. --dumps fetches a MicroProfiler dump 1 s into every phase (tools/phone/mp.py); the dump
        hitches the phone, so read a phase's max and p99 from a run without it. --catch records every
        phase's first frames and keeps the dump only when a frame of 200 ms or more fell in the phase (the phone's
        profiler records the frames after it is asked, never those before).
        Cut short (the game closed, the cable out), it prints the word that starts the rest: `>` and the case it was in.
    python3 tools/bench/bench.py report <run.json> [top]       the worst cases, hitches and leaks
    python3 tools/bench/bench.py case <run.json> <name>        one case whole, with its timers
    python3 tools/bench/bench.py compare <before.json> <after.json> [over ms]

Runs are saved in performance/bench/runs/. Studio must be on screen and the machine quiet (the run notes the load)."""
import datetime
import json
import os
import pathlib
import re
import subprocess
import sys
import threading
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
RUNS = ROOT / "performance" / "bench" / "runs"
# --catch: frames recorded a phase, by its seconds and at most (each is about 45 KB of dump).
CATCH_FPS = 25
CATCH_FRAMES = 250
# Two things end a bench nobody touches, and adb's touches count as a finger's: Samsung's Game Booster locks the touch
# screen after 3 minutes and holds the game to 15 fps, then 5; Roblox drops the player after 20. One goes out between two
# cases once TOUCH_SECONDS have gone by, or in the middle of a case that lasts past TOUCH_LATEST. A plain tap, which our
# buttons do not take (they need a held press), high in the middle of the view.
TOUCH_SECONDS = 60
TOUCH_LATEST = 150
TOUCH_AT = "1200 300"
sys.path.insert(0, str(ROOT / "tools"))

STARTER = """local GlobalCommandsService = require(game:GetService("ServerScriptService").GlobalServer.Services.GlobalCommandsService)
local player = game:GetService("Players"):GetPlayers()[1]
-- Refused until the runner's save is open.
local from = os.clock()
repeat
	local reply = GlobalCommandsService.Run(player, "bench", { n = 1, %s })
	print("[bench] asked: " .. reply.Text)
	local isRefused = string.find(reply.Text, "not open yet", 1, true) ~= nil
	if isRefused then task.wait(3) end
until not isRefused or os.clock() - from > 60"""


def flag(name, default=None):
    for arg in sys.argv:
        if arg == f"--{name}":
            return True
        if arg.startswith(f"--{name}="):
            return arg.split("=", 1)[1]
    return default


TITLES = {"game": "Game - Roblox Studio", "lobby": "KILL ALL MONSTERS - Roblox Studio", "afk": "AFK - Roblox Studio"}
STARTED = datetime.datetime.now()


def save(label, where, records, start):
    RUNS.mkdir(parents=True, exist_ok=True)
    path = RUNS / f"{STARTED:%Y-%m-%d_%H%M}-{where}-{label}.json"
    path.write_text(json.dumps({
        "Label": label, "Where": where, "At": STARTED.isoformat(timespec="seconds"),
        "Start": start, "Load": os.getloadavg(), "Cases": records,
    }))
    return path


def one_line(record):
    if record.get("Skipped"):
        return f"  skipped: {record['Skipped']}"
    parts = [f"{p['Phase']} {p['Mean']:.1f}/{p['P99']:.1f}/{p['Max']:.0f}" for p in record["Phases"]]
    if record.get("Note"):
        parts.append(json.dumps(record["Note"]))
    return "  " + "  ".join(parts) + (f"  ERROR {record['Error'][:160]}" if record.get("Error") else "")


# ============================== Studio ==============================

def studio_run(place, label, only, keep, fast, allow_hidden, map_name=None):
    from studio_mcp import PLACES, Studio, lua_string

    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        sys.exit("a playtest is running there already: it is somebody else's")
    title = TITLES[place]
    if not allow_hidden and not is_on_show(title):
        sys.exit(f'"{title}" must be on a desktop on show (--hidden: the scripts\' cost alone)')
    print(f"load {os.getloadavg()[0]:.1f}")
    saved_map = pick_map(studio, map_name) if map_name else None
    try:
        studio.call("start_stop_play", {"is_start": True})
    except SystemExit as error:
        if map_name:
            pick_map(studio, saved_map)
        sys.exit(f"Studio would not start: {error}. Look at its window for a dialog, or restart it")
    for _ in range(60):
        time.sleep(2)
        try:
            if studio.luau("""local p = game:GetService("Players").LocalPlayer
return p ~= nil and p.Character ~= nil and p:FindFirstChild("PlayerScripts") ~= nil""", "Client"):
                break
        except (SystemExit, Exception):
            continue
    time.sleep(12)
    try:
        if not fast:
            studio.call("execute_luau", {"code": (HERE / "agent.client.luau").read_text(), "datamodel_type": "Client"})
        studio.luau(f"""local script = Instance.new("Script")
script.Name = "BenchStarter"
script.Source = {lua_string(STARTER % json.dumps(only or ""))}
script.Parent = game:GetService("ServerScriptService")
return 1""", "Server")
        records = collect(studio, title, allow_hidden, lambda done: save(label, place, done, {"Only": only}))
    finally:
        if not keep:
            try:
                studio.call("start_stop_play", {"is_start": False})
            except SystemExit:
                pass
        if map_name and not keep:
            for _ in range(20):
                try:
                    pick_map(studio, saved_map)
                    break
                except (SystemExit, Exception):
                    time.sleep(1)
            else:
                print(f"ServerStorage.StudioMap is still {map_name}: put it back to {saved_map}")
        elif map_name:
            print(f"ServerStorage.StudioMap is {map_name} until you put it back to {saved_map}")
    path = save(label, place, records, {"Only": only})
    studio.close()
    report(path)


def pick_map(studio, name):
    """Sets the map a playtest places, in Edit; returns the one it was."""
    return studio.luau(f"""local value = game:GetService("ServerStorage"):FindFirstChild("StudioMap")
assert(value, "no ServerStorage.StudioMap in this place")
local was = value.Value
value.Value = {json.dumps(name)}
return was""", "Edit")


def is_on_show(title):
    """Whether Studio's window is on a desktop on show: on a hidden one it draws the UI and no world."""
    found = subprocess.run(["xdotool", "search", "--onlyvisible", "--name", title], capture_output=True, text=True)
    return found.stdout.strip() != ""


def collect(studio, title, allow_hidden, keep_so_far):
    """Each result as it lands under ReplicatedStorage.BenchResults, paged: execute_luau cuts an answer at about 100 KB."""
    records, quiet = [], 0
    while True:
        time.sleep(3)
        try:
            size = studio.luau(f"""local folder = game:GetService("ReplicatedStorage"):FindFirstChild("BenchResults")
local value = folder and folder:FindFirstChild("{len(records) + 1}")
if value then return #value.Value end
return if folder and not game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Bench") then -1 else 0""", "Client")
        except SystemExit:
            size = 0
        if size == -1:
            return records
        if not size:
            quiet += 1
            if quiet % 4 == 0 and studio.mode() == "Edit":
                print("the playtest was stopped from outside")
                return records
            if not records and quiet == 40 and not studio.luau(
                'return game:GetService("ReplicatedStorage"):FindFirstChild("BenchResults") ~= nil', "Client"):
                sys.exit("the bench never began: read the playtest's output (a module that failed to load stops it all)")
            # The tutorial is one case of about five minutes, more on a slow machine.
            if quiet > 200:
                print("nothing for ten minutes: stopping")
                return records
            continue
        quiet = 0
        text = ""
        while len(text.encode()) < size:
            text += studio.luau(f"""local value = game:GetService("ReplicatedStorage").BenchResults["{len(records) + 1}"]
return string.sub(value.Value, {len(text.encode()) + 1}, {len(text.encode()) + 60000})""", "Client")
        record = json.loads(text)
        records.append(record)
        record["IsHidden"] = not is_on_show(title)
        if record["IsHidden"] and not allow_hidden:
            sys.exit("Studio went off the screen: it draws no world there (--hidden takes the scripts' cost alone)")
        keep_so_far(records)
        print(f"{len(records):3d} {record['Case']} #{record['Pass']}\n{one_line(record)}", flush=True)


# ============================== The phone ==============================

def phone_run(label, with_dumps, catch=False):
    sys.path.insert(0, str(ROOT / "tools" / "phone"))
    import mp
    import phone

    def heat():
        # The skin's and the chip's, and Android's thermal status: the A13 throttles from ~36 C skin.
        try:
            read = phone.temperatures()
        except Exception:
            return None
        return {"Skin": read["temps"].get("SKIN"), "Chip": read["temps"].get("AP"), "Status": read["status"]}

    phone.adb("logcat", "-c")
    awake = phone.keep_awake()
    records, start, pieces, case, seen = [], {}, {}, "", set()
    caught = None
    path = None
    is_done = is_cut = False
    touched_at = time.monotonic()

    def touch(after):
        nonlocal touched_at
        if time.monotonic() - touched_at < after:
            return
        touched_at = time.monotonic()
        phone.adb("shell", f"input tap {TOUCH_AT}", check=False)

    def touch_long_cases():
        while not is_done and not is_cut:
            time.sleep(5)
            try:
                touch(TOUCH_LATEST)
            except Exception as err:
                print(f"no touch: {err}", flush=True)

    print("waiting for the phone's bench (the console's `bench`, or the admin panel) ...", flush=True)
    print(f"heat {heat()}", flush=True)
    try:
        threading.Thread(target=touch_long_cases, daemon=True).start()
        while not is_done and not is_cut:
            # A long run's stream can end (the phone's log restarting, the cable): take it up again from its last line.
            follow = ["-T", "1"] if start else []
            log = subprocess.Popen(["adb", "logcat", "-v", "raw", *follow], stdout=subprocess.PIPE, text=True,
                                   errors="replace")
            for line in log.stdout:
                # The client goes on with its cases without a server: none of them would mean anything.
                cut = re.search(r"replicator disconnect reason to (\d+)", line)
                if cut and start:
                    print(f"DISCONNECTED (code {cut[1]}) in {case}: stopped here", flush=True)
                    is_cut = True
                    break
                # The phone's own cap on the game's frames (SurfaceFlinger's word for it): 60 with none.
                cap = re.match(r"DFS = (\d+)", line)
                if cap and start and int(cap[1]) < 60:
                    print(f"THE PHONE CAPPED THE GAME at {cap[1]} fps in {case}: stopped here", flush=True)
                    is_cut = True
                    break
                found = re.search(r"\[bench\] (START|CASE|PHASE|FREEZE|RESULT|DONE)(\+?) (.*)$", line)
                if not found:
                    continue
                # Roblox on Android cuts a printed line at about 1,000 bytes: the runner sends a long one in pieces.
                kind, more, body = found.groups()
                if more:
                    pieces[kind] = pieces.get(kind, "") + body
                    continue
                body = pieces.pop(kind, "") + body
                try:
                    data = json.loads(body)
                except json.JSONDecodeError:
                    print(f"cut short: {body[:100]}")
                    continue
                if kind == "START":
                    start = data
                    # The version its server runs, the published one: a place's date and its newest version move on a save too.
                    print(f"{data['Cases']} cases, tier {data['Tier']}, place version {data.get('PlaceVersion')}", flush=True)
                elif kind == "CASE":
                    case = data["Case"]
                    data["Heat"] = heat()
                    start.setdefault("Heat", {})[f"{case} #{data['Pass']}"] = data["Heat"]
                elif kind == "PHASE" and catch:
                    caught = mp.record(re.sub(r"[^\w]+", "-", f"freeze {case} {data['Phase']}"),
                                       min(int(data["Seconds"] * CATCH_FPS), CATCH_FRAMES))
                elif kind == "PHASE" and with_dumps:
                    # Inside the phase: a case's set-up (the 740 rigs built) is over by then.
                    time.sleep(1)
                    mp.fetch(re.sub(r"[^\w]+", "-", f"{case} {data['Phase']}"), 30)
                elif kind == "FREEZE":
                    print(f"  FREEZE {case} {data['Phase']} {data['Ms']} ms", flush=True)
                    if caught:
                        caught.keep()
                elif kind == "RESULT":
                    key = (data["Case"], data["Pass"])
                    if key in seen:
                        continue
                    seen.add(key)
                    data["Heat"] = start.get("Heat", {}).get(f"{data['Case']} #{data['Pass']}")
                    records.append(data)
                    path = save(label, "phone", records, start)
                    skin = (data["Heat"] or {}).get("Skin")
                    print(f"{len(records):3d} {data['Case']} #{data['Pass']}  skin {skin}\n{one_line(data)}", flush=True)
                    touch(TOUCH_SECONDS)
                elif kind == "DONE":
                    is_done = True
                    break
            log.terminate()
            if not is_done and not is_cut:
                print("the phone's log stream ended: taking it up again", flush=True)
                time.sleep(2)
    except KeyboardInterrupt:
        print("stopped here: what was read is kept", flush=True)
    finally:
        phone.restore_awake(awake)
    print(f"heat {heat()}", flush=True)
    if not is_done and case:
        print(f'to go on from here, on the phone: bench ">{case}"   (it was in {case}; name the next one if that closed it)')
    if records:
        report(save(label, "phone", records, start))


# ============================== Reading ==============================

def load(path):
    return json.loads(pathlib.Path(path).read_text())


def phases(run):
    for record in run["Cases"]:
        for phase in record["Phases"]:
            yield f"{record['Case']} #{record['Pass']} {phase['Phase']}", phase


def busiest(table, count=4):
    """The top timers of a profile's table, as `timer ms`."""
    return ", ".join(f"{row[0].split('|', 1)[1]} {row[1]:.1f}" for row in (table or [])[:count])


def cpu(phase):
    return (phase["Engine"] or {}).get("RenderCPUFrameTime", 0)


def baseline(run):
    """The place with nothing going on, run again through the bench: how much slower the device got as it went."""
    turns = [(at, r) for at, r in enumerate(run["Cases"], 1) if r.get("IsBase") and r["Phases"]]
    if len(turns) < 2:
        return
    print(f"\nthe same nothing ({turns[0][1]['Case']}) through the run: a case late in it is slower by as much")
    for at, record in turns:
        phase = record["Phases"][0]
        skin = (record.get("Heat") or {}).get("Skin")
        print(f"  after {at:3d} cases  P50 {phase['P50']:5.1f}  CPU {cpu(phase):5.1f}"
              f"  memory {phase.get('MemoryMb', 0):5.0f} MB{f'  skin {skin}' if skin else ''}")


def report(path, top=25):
    run = load(path)
    rows = list(phases(run))
    print(f"-> {path}")
    hidden = sum(1 for record in run["Cases"] if record.get("IsHidden"))
    if hidden:
        print(f"{hidden} cases ran with Studio off the screen: no world was drawn in them")
    print(f"\n{run['Label']} ({run['Where']}, load {run['Load'][0]:.0f}): {len(run['Cases'])} cases")
    for record in run["Cases"]:
        if record.get("Error") or record.get("Skipped"):
            print(f"  ! {record['Case']}: {record.get('Error') or 'skipped, ' + record['Skipped']}")
        elif record.get("WasOpen") is False:
            print(f"  ! {record['Case']}: never opened (or never reached its end), so its numbers are not of it")
    baseline(run)
    # A frame's length is held up by the 240 fps cap (or a phone's refresh): the engine's own CPU time is not.
    print("\nheaviest (CPU ms a frame, then the frame's length)")
    for name, p in sorted(rows, key=lambda r: -cpu(r[1]))[:top]:
        labels = sorted(p["Labels"].items() if p["Labels"] else [], key=lambda i: -i[1])[:4]
        print(f"  {cpu(p):6.2f}  mean {p['Mean']:5.1f}  p99 {p['P99']:6.1f}  {name}   {', '.join(f'{k} {v:.2f}' for k, v in labels)}")
    print("\nhitches (longest frame)")
    for name, p in sorted(rows, key=lambda r: -r[1]["Max"])[:top]:
        hitch = p.get("Hitch") or p.get("Profile") or {}
        ours = ", ".join(f"{k} {v:.0f}" for k, v in sorted((p.get("MaxLabels") or {}).items(), key=lambda i: -i[1])[:4])
        print(f"  {p['Max']:6.1f}  over16 {p['Over16']:3d}  {name}   {ours or busiest(hitch.get('Worst'))}")
    print("\nleft behind (instances, Luau MB)")
    for name, p in sorted(rows, key=lambda r: -r[1]["InstancesAdded"])[:10]:
        print(f"  {p['InstancesAdded']:6.0f}  {p['LuauMbAdded']:6.1f}  {name}")
    if any("MemoryMb" in p for _, p in rows):
        print("\nmost memory (the whole game's, MB)")
        for name, p in sorted(rows, key=lambda r: -r[1].get("MemoryMb", 0))[:5]:
            print(f"  {p.get('MemoryMb', 0):6.0f}  {name}")


def show_case(path, wanted):
    for record in load(path)["Cases"]:
        if wanted.lower() not in record["Case"].lower():
            continue
        print(f"== {record['Case']} #{record['Pass']} {record.get('Error', '')}{record.get('Skipped', '')}")
        for p in record["Phases"]:
            print(f"-- {p['Phase']}: mean {p['Mean']} p95 {p['P95']} p99 {p['P99']} max {p['Max']}"
                  f" over16 {p['Over16']} of {p['Frames']}; instances {p['InstancesAdded']:+}, Luau {p['LuauMbAdded']:+} MB")
            print(f"   {p['Engine']}\n   {p['Labels']}")
            for key in ("Profile", "Hitch"):
                profile = p.get(key)
                if not profile or profile.get("Error"):
                    continue
                print(f"   {key}: {profile['Frames']} frames, mean {profile['MeanMs']}, worst {profile['WorstMs']}")
                for table in ("Self", "Incl", "Worst", "WorstIncl"):
                    print(f"     {table}")
                    for row in profile[table][:14]:
                        print(f"       self {row[1]:7.2f} incl {row[2]:7.2f} n {row[3]:6.1f}  {row[0]}")


def compare(before, after, over=0.5):
    a, b = dict(phases(load(before))), dict(phases(load(after)))
    for key in ("Mean", "Max"):
        print(f"{key}, moved by over {over if key == 'Mean' else over * 10} ms")
        moved = [(b[n][key] - a[n][key], n) for n in a if n in b]
        for change, name in sorted(moved):
            if abs(change) >= (over if key == "Mean" else over * 10):
                print(f"  {change:+7.2f}  {a[name][key]:7.2f} -> {b[name][key]:7.2f}  {name}")
    for name in sorted(set(b) - set(a)):
        print(f"  new: {name}")


if __name__ == "__main__":
    words = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not words:
        sys.exit(__doc__)
    if words[0] == "studio" and len(words) == 3:
        studio_run(words[1], words[2], flag("only"), flag("keep"), flag("fast"), flag("hidden"),
                   flag("map"))
    elif words[0] == "phone" and len(words) == 2:
        phone_run(words[1], flag("dumps"), flag("catch"))
    elif words[0] == "report":
        report(words[1], int(words[2]) if len(words) > 2 else 25)
    elif words[0] == "case":
        show_case(words[1], words[2])
    elif words[0] == "compare":
        compare(words[1], words[2], float(words[3]) if len(words) > 3 else 0.5)
    else:
        sys.exit(__doc__)
