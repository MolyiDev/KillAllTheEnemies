"""Starts a live place once in its Studio, waits, prints its errors and stops: exit 1 when its client did not come up whole.
    python3 tools/phone/probes/joinchk.py lobby 25"""
import re, sys, time
sys.path.insert(0, "tools")
from studio_mcp import PLACES, Studio
name, seconds = sys.argv[1], float(sys.argv[2])
studio = Studio(PLACES[name], wait=8)
if studio.mode() != "Edit": sys.exit(f"{name}: a playtest is running")
studio.play()
try:
    time.sleep(seconds)
    said = str(studio.call("get_console_output", {})).replace("\\n", "\n").split("\n")
finally:
    studio.stop()
bad = [l[:220] for l in said if re.search(r"rror|ttempt to|not a valid member|Failed to load|already registered", l)]
ready = [l[:160] for l in said if "ready" in l and "LoadingScreen" in l]
print(name, ready[:1], f"{len(bad)} bad lines"); print("\n".join(bad[:8]))
sys.exit(0 if ready and not bad else 1)
