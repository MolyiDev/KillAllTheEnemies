#!/bin/sh
# The loaners' whole check (loaners.luau): their rows, every pair and the game's own rules, in parts side by side (they wait
# their turn in the shared queue; about 3 minutes). From the repo root:
#   tools/lune/loaners.sh
# After a weapon, the crowd or a loan's passives change, the rows are written again first (into LoanerCore.ROWS by hand):
#   WRITE=1 lune run tools/lune/loaners.luau "$PWD" rows
parts=6
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
(lune run tools/lune/loaners.luau "$PWD" game >"$out/game" 2>&1 || touch "$out/game.failed") &
for part in $(seq $parts); do
	(lune run tools/lune/loaners.luau "$PWD" rows "$part" $parts >"$out/rows$part" 2>&1 || touch "$out/rows$part.failed") &
	(lune run tools/lune/loaners.luau "$PWD" pairs "$part" $parts >"$out/pairs$part" 2>&1 || touch "$out/pairs$part.failed") &
done
wait
grep -hv rigsem "$out"/game "$out"/rows[0-9] "$out"/pairs[0-9]
failed=$(ls "$out" | grep -c failed)
echo "loaners: $failed of $((2 * parts + 1)) parts failed"
[ "$failed" = 0 ]
