#!/usr/bin/env bash
# A whole bench on the phone with nobody touching it: closes Roblox there, starts the reader (`bench.py phone`) and joins
# the place by a link that carries the bench's words, which the TEST experience starts by itself (BenchService.OnDataLoaded).
#
#     tools/phone/run_bench.sh <label> "<words>" <place id> lobby|game [bench.py's options]
#
# An account a universe has never seen is sent from its Lobby to the tutorial's run first: let that play out once (about
# 4 minutes, by itself) and start again. The reader's log is performance/bench/runs/<label>.log; a start that fails leaves
# "Error: NOT STARTED" in it and a picture beside. By hand, on a place that takes no link: start_bench.sh.
set -uo pipefail
cd "$(dirname "$0")/../.."
label=$1 words=$2 place=$3
shift 4
# Commas between its words: with spaces they match no case, and the body is left standing in the run.
if [[ "$words" == *" "* ]]; then
    echo "commas between the words, not spaces" >&2
    exit 2
fi
log=performance/bench/runs/$label.log
fail() {
    adb exec-out screencap -p > "${log%.log}.png"
    echo "Error: NOT STARTED, $1: look at ${log%.log}.png" | tee -a "$log" >&2
    exit 1
}
join() { python3 -c "import sys;sys.path.insert(0,'tools/phone');import phone;phone.launch_place($place, sys.argv[1])" "bench:$words"; }

# An earlier start still at it would close and join over this one.
for other in $(pgrep -f "^bash tools/phone/run_bench.sh"); do [ "$other" = $$ ] || kill "$other"; done
pkill -f "tools/bench/bench.py phone"
# KEEP=1: joins from the game that is open. Roblox forgets a graphics level set in its menu when the app is closed.
[ -n "${KEEP:-}" ] || adb shell am force-stop com.roblox.client
# A hot phone slows its chip: a run at 41 degrees (status 3) is no match for one at 36 (status 1) (2026-12-25).
# Up to 15 minutes to be under COOL (tenths of a degree, the battery's) and no more than lightly throttled.
# A run for its dumps alone, compared with nothing, need not wait: STATUS=3.
COOL=${COOL:-350}
for i in $(seq 90); do
    warm=$(adb shell dumpsys battery | awk '/temperature/ {print $2}' | tr -d '\r')
    status=$(adb shell dumpsys thermalservice | awk '/Thermal Status/ {print $3; exit}' | tr -d '\r')
    [ "${warm:-999}" -le "$COOL" ] && [ "${status:-9}" -le "${STATUS:-1}" ] && break
    [ $((i % 6)) = 1 ] && echo "cooling: battery $warm, status $status"
    sleep 10
done
echo "started at battery $warm, status $status"
# Nothing on the glass: a phone lying on its face, or in somebody's hands, presses things and turns the camera all through
# a run (a night of them, 2026-12-28). adb's own touches do not show in getevent.
adb shell input keyevent KEYCODE_WAKEUP
sleep 1
touched=$(timeout 6 adb shell getevent -lt 2> /dev/null | grep -ac ABS_MT_POSITION)
# No picture of it: it may be in its owner's hands, with their own things on the screen. Exit 3: whoever queues runs stops there.
if [ "$touched" != 0 ]; then
    echo "Error: NOT STARTED, something touches the screen ($touched moves in 6 s: is it face down, or in use?)" | tee -a "$log" >&2
    exit 3
fi
adb logcat -c
nohup python3 -u tools/bench/bench.py phone "$label" "$@" > "$log" 2>&1 &
# A link opened in a game only leaves it.
if [ -n "${KEEP:-}" ]; then
    join
    sleep 12
fi
join
# A map asked for (@map) is a second join, by itself.
for i in $(seq 240); do
    sleep 1
    if found=$(grep -m1 "place version" "$log"); then
        echo "$found"
        wanted=$(python3 -c "import json;print(json.load(open('performance/bench/runs/test_versions.json')).get('$place',''))" 2> /dev/null)
        [ -z "$wanted" ] || [ "${found##* }" -ge "$wanted" ] && exit 0
        pkill -f "tools/bench/bench.py phone"
        adb shell am force-stop com.roblox.client
        echo "Error: AN OLD SERVER, version ${found##* }, the last one published is $wanted. Closed; start again in a minute." | tee -a "$log" >&2
        exit 2
    fi
    if [ "$i" = 90 ] && ! adb logcat -d | grep -qa "\[LoadingScreen\] place loaded"; then
        adb shell am force-stop com.roblox.client
        sleep 2
        join
    fi
done
fail "no bench in 4 minutes"
