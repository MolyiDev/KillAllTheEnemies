"""Saves a live place from its Studio (never publishes): only in Edit, and only when every script is the disk's.
    python3 tools/phone/probes/save.py game lobby"""
import subprocess, sys
sys.path.insert(0, "tools")
from studio_mcp import PLACES, Studio
for name in sys.argv[1:]:
    said = subprocess.run(["python3", "tools/studio_sources.py", name, "--check"], capture_output=True, text=True)
    if "is the disk's" not in said.stdout + said.stderr:
        sys.exit(f"{name}: NOT SAVED: {(said.stdout + said.stderr).strip().splitlines()[-1][:160]}")
    studio = Studio(PLACES[name], wait=6)
    if studio.mode() != "Edit": sys.exit(f"{name}: NOT SAVED: a playtest is running")
    print(name, str(studio.call("save_place", {}))[:150])
