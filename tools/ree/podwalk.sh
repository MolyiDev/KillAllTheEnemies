#!/bin/bash
# Whether a body gets into a rest's pod without a jump (tools/ree/PodWalk.luau). From the repo root:
#   tools/ree/podwalk.sh
# The clips are read from Assets/animations/Pod/clips. Exits 1 with any start failed.
LOG=$(mktemp)
ree run --harness tools/ree/PodWalk.luau --seconds 150 --viewport 640x360 --offline \
	--context "{\"Clips\":\"$PWD/Assets/animations/Pod/clips\"}" \
	--mount ReplicatedStorage/Packages=Packages --mount ReplicatedStorage/Types=src/Global/Types \
	--mount ReplicatedStorage/Data=src/Global/Data --mount ReplicatedStorage/GlobalShared=src/Global/Shared \
	--mount ReplicatedStorage/Shared=src/Game/Shared \
	--mount StarterPlayer/StarterPlayerScripts/GlobalClient=src/Global/Client \
	--mount StarterPlayer/StarterPlayerScripts/Client=src/Game/Client > "$LOG" 2>&1
grep -o '\(ok    \|FAILED\) [^"]*\|podwalk: [^"]*' "$LOG"
grep -q "podwalk: all" "$LOG" && { rm -f "$LOG"; exit 0; }
tail -5 "$LOG" | cut -c1-600
rm -f "$LOG"
exit 1
