#!/usr/bin/env bash
# Fills in the admin panel's BENCHMARK card on the phone over adb, then takes a picture of it: look at it, and only then
# press START (the card beside it gives things away). A plain tap does nothing on our buttons, so every press is held.
#
#     tools/phone/start_bench.sh lobby|game "<words>" <picture.png>        up to 60 letters
#     tools/phone/start_bench.sh lobby|game "<words>" <picture.png> go     presses START too, if the card is on show
#
# The place is up on the phone, landscape, and `bench.py phone <label>` already waits. It may still be loading: the
# panel's button is pressed until the panel is up. In a match use `go`: nobody plays, and wave 1 wipes the squad in 30 s
# (the lobby's results then want LOBBY pressed first). The points are the Galaxy A13's (2408 x 1080).
set -euo pipefail
place=$1 words=$2 picture=$3 go=${4:-}
[ ${#words} -le 60 ] || { echo "the card takes 60 letters: ${#words}" >&2; exit 1; }
press() { adb shell input swipe "$1" "$2" "$1" "$2" 120; }
type_in() { adb shell "input text '$1'; sleep 0.4; input keyevent 66"; sleep "$2"; }
# Whether the pixel at $2 is bright green: the panel's GIVE, the card's START.
is_green() {
    local r g b
    read -r r g b < <(magick "$1" -format "%[fx:int(255*p{$2}.r)] %[fx:int(255*p{$2}.g)] %[fx:int(255*p{$2}.b)]" info:)
    [ "$g" -gt 150 ] && [ "$r" -lt 120 ]
}
look() { adb exec-out screencap -p > "$picture"; }

# Whether the panel is up within some 5 s: pressed again sooner, a slow phone shuts the one it was about to show.
is_up() {
    for _ in $(seq 5); do
        sleep 0.6
        look
        if is_green "$picture" 1345,340; then return 0; fi
    done
    return 1
}
for _ in $(seq 10); do
    if [ "$place" = game ]; then press 879 95; else press 734 95; fi
    if is_up; then break; fi
done
is_green "$picture" 1345,340 || { echo "the admin panel never came up: look at $picture" >&2; exit 1; }
# Its search, the card it finds, and the card's ONLY field.
press 1033 331; sleep 0.6; type_in benchmark 1.5
press 860 520; sleep 1.5
press 1870 735; sleep 0.8; type_in "$words" 1
look
[ "$go" = go ] || exit 0
is_green "$picture" 1720,870 || { echo "no START to press: look at $picture" >&2; exit 1; }
press 1870 870
