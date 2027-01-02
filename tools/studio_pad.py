#!/usr/bin/env python3
"""Plays a real controller in a Studio's playtest, through Studio's own Controller Emulator: the game hears Gamepad input,
A, B and the d-pad included (user_keyboard_input refuses those, and its other pad keys count as a keyboard's). The
Studio's window need not be in front; on a hidden desktop (`xprop -id <window> WM_STATE`: Iconic) it heard every key on
2026-12-31 and none on 2026-12-27, so try one press first. From the repo root, with a playtest running:

    python3 tools/studio_pad.py lobby|game|afk R1 R1 A 2.5 B     (buttons in turn; a number waits that many seconds)
    python3 tools/studio_pad.py lobby LSup:600 X:1400 Select     (KEY:ms holds it; LS / RS up, down, left, right: the sticks)
    python3 tools/studio_pad.py lobby --close                    (unplugs it: close it when done, it was closed before)

Whether every move lands where it is pushed: tools/studio_pad_walk.py. With a real pad plugged in too, this one is the second
(Gamepad2) and Roblox's movement script hears the first alone: the body does not walk (unplug yours, or point the script at it).
A mouse click puts the game back on the mouse: play a pad's run with the pad alone. In a script: Pad(studio).press("A")."""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio_mcp import PLACES, Studio

GUI = "rplg_sabuiltin_ControlsEmulator.rbxm_ControlsEmulator"
# The emulator's default mapping, a key a button.
KEYS = {
    "A": "Nine", "B": "Zero", "X": "Eight", "Y": "Seven",
    "L1": "R", "R1": "O", "L2": "E", "R2": "P",
    "Up": "One", "Left": "Two", "Down": "Three", "Right": "Four",
    "L3": "F", "R3": "H", "Select": "Q", "Start": "U",
    "LSup": "W", "LSleft": "A", "LSdown": "S", "LSright": "D",
    "RSup": "I", "RSleft": "J", "RSdown": "K", "RSright": "L",
}
GAP = 0.6


class Pad:
    def __init__(self, studio):
        self.studio = studio
        self.toggle(True)
        for _ in range(20):
            if GUI in studio.call("list_plugin_guis"):
                break
            time.sleep(0.5)
        # Keys reach it only once it has the focus, and picking the first device of the list at its top (the gamepad) gives it: a
        # click lower down missed a smaller panel, or landed on a control. The TV remote of that list has only A and B.
        for y in (20, 60):
            self.send("user_mouse_input", [
                {"action": "moveTo", "x": 160, "y": y},
                {"action": "mouseButtonClick", "mouse_button": "left"},
            ])
            time.sleep(0.35)

    def toggle(self, is_open):
        self.studio.call("open_plugin", {
            "plugin_id": "ControlsEmulator", "item_id": "Toggle", "plugin_type": "Feature",
            "data_model": "Standalone", "open": is_open,
        })

    def send(self, tool, actions):
        self.studio.call(tool, {"datamodel_type": "Client", "plugin_gui_id": GUI, "actions": actions})

    def press(self, button, milliseconds=120):
        key = KEYS[button]
        self.send("user_keyboard_input", [
            {"action": "keyDown", "key_code": key},
            {"action": "wait", "wait_time_ms": milliseconds},
            {"action": "keyUp", "key_code": key},
        ])


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in PLACES:
        raise SystemExit(__doc__)
    studio = Studio(PLACES[sys.argv[1]])
    if sys.argv[2] == "--close":
        studio.call("open_plugin", {
            "plugin_id": "ControlsEmulator", "item_id": "Toggle", "plugin_type": "Feature",
            "data_model": "Standalone", "open": False,
        })
        return
    unknown = [word for word in sys.argv[2:] if word.split(":")[0] not in KEYS and not word.replace(".", "", 1).isdigit()]
    if unknown:
        raise SystemExit(f"not a button: {' '.join(unknown)} (one of {' '.join(KEYS)})")
    if studio.mode() != "Play":
        raise SystemExit("start a playtest first")
    pad = Pad(studio)
    for word in sys.argv[2:]:
        button, _, held = word.partition(":")
        if button in KEYS:
            pad.press(button, int(held or 120))
            time.sleep(GAP)
        else:
            time.sleep(float(word))


if __name__ == "__main__":
    main()
