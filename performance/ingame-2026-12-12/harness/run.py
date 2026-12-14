"""In-game bench helpers (2026-12-12), on tools/studio_mcp.py. A playtest must be running in the Game Studio
(start_stop_play), with the Studio window on screen and the machine quiet (RESULTS.md, "Method and traps").

    python3 run.py driver                  parent driver.server.luau into the playtest's ServerScriptService
    python3 run.py do "<command>" [wait]   fire a driver command (god, hold M249, crowd 255 30 90, cycle 12 60, ...)
    python3 run.py setup                   the standard fight, no capture
    python3 run.py bench <tag>             the standard fight, then prof and reb captures
    python3 run.py wavebench <tag>         the same on a natural wave 30 with kills on top
    python3 run.py burst <tag>             the arena emptied, then a capture while 255 bodies arrive (KIND=reb)
    python3 run.py prof <tag> [frames] [top]   profile.client.luau (ROOTS=a,b adds those timers' children)
    python3 run.py reb <tag> [frames]      rebuilds.client.luau: FastCluster rebuilds beside rig events, frame by frame
    python3 run.py exp <tag> <action>      cluster-exp.client.luau: one write on a rig, 12 times
    python3 run.py sprof <tag> [s] [top]   scripts.client.luau: the script profiler (FOCUS=a,b prints their callees)
    python3 run.py ucen <tag> [frames]     uicensus.client.luau: per GUI root, shown elements and frames written
    python3 run.py log <pattern> [Client|Server]

Captures are written to raw-<tag>.txt beside this file.
"""
import os
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "../../../tools"))
from studio_mcp import PLACES, Studio, lua_string  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
studio = Studio(PLACES["game"])


def log(pattern, datamodel="Client"):
    code = f"""local lines = {{}}
for _, entry in game:GetService("LogService"):GetLogHistory() do
	if entry.message:find({lua_string(pattern)}) then table.insert(lines, entry.message) end
end
return table.concat(lines, "\\n")"""
    return studio.luau(code, datamodel) or ""


def fire(line, wait=1.5):
    studio.luau(f"""game:GetService("ServerStorage"):WaitForChild("PerfDriver", 5):Fire({lua_string(line)}) return 1""",
                "Server")
    time.sleep(wait)


def parent_driver():
    source = open(os.path.join(HERE, "driver.server.luau")).read()
    studio.luau(f"""local old = game:GetService("ServerScriptService"):FindFirstChild("PerfDriver")
if old then old:Destroy() end
local script = Instance.new("Script")
script.Name = "PerfDriver"
script.Source = {lua_string(source)}
script.Parent = game:GetService("ServerScriptService")
return 1""", "Server")
    time.sleep(3)


def paste(file, **fills):
    """Runs a probe on the Client with its __NAME__ placeholders filled (lists given as comma-separated strings)."""
    source = open(os.path.join(HERE, file)).read()
    for name, value in fills.items():
        source = source.replace(f"__{name}__", str(value))
    studio.call("execute_luau", {"code": source, "datamodel_type": "Client"})


def wait_done(prefix, tag, polls=80, every=4):
    """The probe's tagged lines once its DONE line is logged (a client execute_luau that yields loses its answer)."""
    for _ in range(polls):
        time.sleep(every)
        try:
            text = log(f"^{prefix} {tag} ")
        except SystemExit:
            continue
        if " DONE " in text:
            return text
    return f"{prefix} {tag} no DONE line"


def lua_list(variable):
    return ", ".join(f'"{item}"' for item in os.environ.get(variable, "").split(",") if item)


def capture(kind, tag, frames, top=45):
    """A prof or reb capture's lines; prof's full result is kept in a StringValue (the log keeps a few hundred lines)."""
    if kind == "prof":
        paste("profile.client.luau", FRAMES=frames, TAG=tag, TOP=top, ROOTS=lua_list("ROOTS"))
        text = wait_done("PROF", tag)
        kept = studio.luau(f"""local value = game:GetService("ReplicatedStorage"):FindFirstChild("PerfResult{tag}")
return if value then value.Value else "" """, "Client") or ""
        return kept + "\n" + text
    paste("rebuilds.client.luau", FRAMES=frames, TAG=tag)
    return wait_done("REB", tag)


def save(name, text):
    open(os.path.join(HERE, f"raw-{name}.txt"), "w").write(text)


def drawn_rigs():
    return studio.luau("""local live, all = 0, 0
for _, model in workspace.Enemies:GetChildren() do
	local root = model:IsA("Model") and model.PrimaryPart and model.PrimaryPart:FindFirstChild("Root")
	if root then
		all += 1
		if root.TransformedWorldCFrame.Position.Magnitude < 1e5 then live += 1 end
	end
end
return live .. " drawn of " .. all""", "Client")


def arg(index, default):
    return sys.argv[index] if len(sys.argv) > index else default


command = sys.argv[1]
if command == "driver":
    parent_driver()
    print(log("^DRIVER", "Server"))
elif command == "do":
    fire(sys.argv[2], float(arg(3, 2)))
    print("\n".join(log("^DRIVER", "Server").splitlines()[-3:]))
elif command in ("setup", "bench", "wavebench"):
    # The standard fight: god, the M249, 255 bodies with 12 killed and 12 arriving a second (cycle). wavebench lets a
    # wave send its own bodies in bursts instead, with kills on top.
    tag = arg(2, "setup")
    parent_driver()
    fire("god")
    fire("hold M249")
    if command == "wavebench":
        fire("cycle 1 0", 1)
        fire("wave 30", 25)
        fire("churn 8 900", 10)
    else:
        fire("clear", 2)
        fire("crowd 255 30 90", 12)
        fire("cycle 12 900", 8)
    print("rigs", drawn_rigs())
    if command != "setup":
        prof = capture("prof", tag, 240, int(os.environ.get("TOP", "45")))
        reb = capture("reb", tag + "r", 200)
        save(tag, prof + "\n" + reb)
        print("\n".join(prof.splitlines()[:25]))
        print("\n".join(line for line in reb.splitlines() if "rebuildFrames" in line))
elif command == "burst":
    tag = sys.argv[2]
    kind = os.environ.get("KIND", "prof")
    fire("churn 1 0", 0.5)
    fire("cycle 1 0", 0.5)
    fire("clear", 6)
    if kind == "prof":
        paste("profile.client.luau", FRAMES=200, TAG=tag, TOP=45, ROOTS="")
    else:
        paste("rebuilds.client.luau", FRAMES=200, TAG=tag)
    time.sleep(0.3)
    fire("crowd 255 30 90", 0.1)
    text = wait_done("PROF" if kind == "prof" else "REB", tag)
    save(tag, text)
    print(text.splitlines()[0])
elif command in ("prof", "reb"):
    tag = sys.argv[2]
    text = capture(command, tag, int(arg(3, 240)), int(arg(4, 45)))
    save(tag, text)
    print(text)
elif command == "exp":
    tag = sys.argv[2]
    paste("cluster-exp.client.luau", TAG=tag, ACTION=sys.argv[3])
    print(wait_done("CEXP", tag, polls=40, every=3))
elif command == "sprof":
    tag = sys.argv[2]
    paste("scripts.client.luau", TAG=tag, SECONDS=arg(3, 5), TOP=arg(4, 50), FOCUS=lua_list("FOCUS"))
    text = wait_done("SPROF", tag, polls=60, every=3)
    save(f"sprof-{tag}", text)
    print(text)
elif command == "ucen":
    tag = sys.argv[2]
    paste("uicensus.client.luau", TAG=tag, FRAMES=arg(3, 120))
    text = wait_done("UCEN", tag, polls=60, every=3)
    save(f"ucen-{tag}", text)
    print(text)
elif command == "log":
    print(log(sys.argv[2], arg(3, "Client")))
studio.close()
