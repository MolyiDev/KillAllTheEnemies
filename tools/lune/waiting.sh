#!/bin/sh
# waiting.luau over 1,000 players: ten ranges side by side, about a minute each (they wait their turn in the shared queue).
#   tools/lune/waiting.sh [players a range]      from the repo root
# A player it names runs alone in seconds: lune run tools/lune/waiting.luau "$PWD" <player>
each=${1:-100}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
for range in 0 1 2 3 4 5 6 7 8 9; do
	lune run tools/lune/waiting.luau "$PWD" $((range * each + 1)) $(((range + 1) * each)) >"$out/$range" 2>&1 &
done
wait
passed=$(grep -l "every check passed" "$out"/* | wc -l)
for range in 0 1 2 3 4 5 6 7 8 9; do
	grep -q "every check passed" "$out/$range" || grep -v rigsem "$out/$range" | tail -20
done
echo "waiting: $passed of 10 ranges passed, $((each * 10)) players"
[ "$passed" = 10 ]
