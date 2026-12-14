"""The lobby's or the AFK world's floor and trim checked in its Studio (Edit), from the repo's root (Maps.md section 16):

    python3 tools/lobby/audit.py [lobby|afk]

Prints counts and the first 60 of each kind (tools/lobby/audit.luau's header lists them). Read every line: a kind
that is meant (the map's outer rim, a dashed line) is said so in Maps.md."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import PLACES, Studio


def main(argv):
    place = argv[0] if argv else "lobby"
    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        raise SystemExit("stop the playtest first: the audit runs in Edit")
    print(studio.luau(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "audit.luau")).read()))
    studio.close()


if __name__ == "__main__":
    main(sys.argv[1:])
