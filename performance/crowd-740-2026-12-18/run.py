"""The 740-body crowd probe's runner (2026-12-18), on tools/studio_mcp.py and the 2026-12-12 harness's driver.
A playtest must be running in the Game Studio with its window on screen.

    python3 run.py prep                      the driver parented, god, the game's crowd cleared and spawns paused
    python3 run.py <tag> <variant> <phases>  crowd.client.luau on the Client (phases comma-separated), its lines saved
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../tools"))
sys.path.insert(0, os.path.join(HERE, "../ingame-2026-12-12/harness"))
from studio_mcp import PLACES, Studio, lua_string  # noqa: E402

studio = Studio(PLACES["game"])
DRIVER = os.path.join(HERE, "../ingame-2026-12-12/harness/driver.server.luau")


def log(pattern, datamodel="Client"):
    return studio.luau(f"""local lines = {{}}
for _, entry in game:GetService("LogService"):GetLogHistory() do
	if entry.message:find({lua_string(pattern)}) then table.insert(lines, entry.message) end
end
return table.concat(lines, "\\n")""", datamodel) or ""


def fire(line, wait=1.5):
    studio.luau(f"""game:GetService("ServerStorage"):WaitForChild("PerfDriver", 5):Fire({lua_string(line)}) return 1""",
                "Server")
    time.sleep(wait)


if sys.argv[1] == "prep":
    source = open(DRIVER).read()
    studio.luau(f"""local old = game:GetService("ServerScriptService"):FindFirstChild("PerfDriver")
if old then old:Destroy() end
local script = Instance.new("Script")
script.Name = "PerfDriver"
script.Source = {lua_string(source)}
script.Parent = game:GetService("ServerScriptService")
return 1""", "Server")
    time.sleep(3)
    fire("god")
    fire("cycle 1 0")
    fire("clear", 3)
    print(log("^DRIVER", "Server"))
    sys.exit()

tag, variant, phases = sys.argv[1], sys.argv[2], sys.argv[3]
source = open(os.path.join(HERE, "crowd.client.luau")).read()
source = source.replace("__FLASH__", os.environ.get("FLASH", "4")).replace("__VARIANT__", variant).replace("__PHASES__", phases).replace("__TAG__", tag)
studio.call("execute_luau", {"code": source, "datamodel_type": "Client"})
for _ in range(150):
    time.sleep(4)
    try:
        done = log(f"^CROWD {tag} DONE")
    except SystemExit:
        continue
    if done:
        break
kept = studio.luau(f"""local value = game:GetService("ReplicatedStorage"):FindFirstChild("CrowdResult{tag}")
return if value then value.Value else "" """, "Client") or ""
text = kept + "\n" + done
open(os.path.join(HERE, f"raw-{tag}.txt"), "w").write(text)
print(text)
