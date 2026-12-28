"""Collects every error a running playtest prints, each once, until its Studio is back in Edit (or `stop` exists).
    python3 tools/phone/probes/errors.py lobby|game|afk <out.txt> <stop file>"""
import os, re, sys, time
sys.path.insert(0, "tools")
from studio_mcp import PLACES, Studio
name, out, stop = sys.argv[1:4]
BAD = re.compile(r"rror|ttempt to|not a valid member|Failed to load|already registered|\[Signal\]|Stack Begin|exhausted|Infinite yield|\[Promise\]")
seen, polls, played = {}, 0, False
def write():
    with open(out, "w") as f: f.write(f"{polls} looks\n" + "".join(f"{n}x {line}\n" for line, n in seen.items()))
while not os.path.exists(stop):
    try:
        studio = Studio(PLACES[name], wait=4)
        if studio.mode() == "Edit":
            if played: break
        else:
            played = True
            said = str(studio.call("get_console_output", {})).replace("\\n", "\n").split("\n")
            polls += 1
            for line in said:
                if BAD.search(line): seen[line[:400]] = seen.get(line[:400], 0) + 1
            write()
    except (SystemExit, Exception) as error:
        seen[f"(the watcher: {str(error)[:120]})"] = seen.get(f"(the watcher: {str(error)[:120]})", 0) + 1; write()
    time.sleep(12)
write()
