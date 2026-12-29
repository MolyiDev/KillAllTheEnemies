#!/usr/bin/env python3
"""Turns the user's saved arms into holds, and runs the game's own code with each to see that it puts the arms where the page did. Changes nothing.
    python3 tools/arm_editor/to_hold.py [--file <saved.json>] ["<weapon>" ...]
    --third   the third person ones instead (`thirdPerson` in saved.json)
Prints for each weapon what changed, the fields src does not have yet, the hold for OWN_HOLDS, and how far apart the two are (under 0.002 studs)."""
import json, os, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

import body
import client_fields
import game


def luau(value): return f"Vector3.new({', '.join(f'{x:g}' for x in value)})" if isinstance(value, list) else f"{value:g}"


def third(saved, chosen):
    """The saved third person holds: each put in a copy of the client by the fields of client_fields.py, and the body it draws held against the page's."""
    by_name, is_right = {w["name"]: w for w in game.weapons()}, True
    with tempfile.TemporaryDirectory(prefix="arms_") as top:
        def one(name):
            weapon, entry = by_name[name], saved[name]
            pose = body.run(weapon, body.client(f"{top}/{weapon['file']}", weapon, entry["hold"]), [0])["poses"][0]
            return max(abs(a - b) for part, frame in entry["framesAimedLevel"].items() for a, b in zip(frame[:3], (pose["handle"] if part == "weapon" else pose["body"][part])[:3]))
        with ThreadPoolExecutor(6) as pool:
            for name, worst in zip(chosen, pool.map(one, chosen)):
                entry = saved[name]
                is_right &= worst < .002
                print(f"{name}, third person  ({entry['file']}): the game's code puts the body {worst:.5f} studs from the page{'' if worst < .002 else '   <-- NOT the same'}")
                print(f"  changed: {', '.join(f'{k} = {client_fields.luau(v)}' if isinstance(v, list) else f'{k} = {v:g}' for k, v in entry['changes'].items())}")
                print(f"  not in src yet: {', '.join(entry['newFields'])}")
                print(client_fields.entry(name, entry["hold"]), end="")
    return 0 if is_right else 1


def main(argv):
    path = f"{game.ARMS}/saved.json"
    if "--file" in argv: at = argv.index("--file"); path = os.path.abspath(argv[at + 1]); del argv[at:at + 2]
    whole = json.load(open(path))
    if "--third" in argv:
        argv.remove("--third")
        saved = whole.get("thirdPerson", {})
        return third(saved, argv or list(saved))
    saved = whole["weapons"]
    chosen = argv or list(saved)
    by_name = {w["name"]: w for w in game.weapons()}
    with tempfile.TemporaryDirectory(prefix="arms_") as top:
        film = game.harness(top)
        def one(name):
            entry, weapon = saved[name], by_name[name]
            folder = game.client(f"{top}/{weapon['file']}", weapon, {k: tuple(v) if isinstance(v, list) else v for k, v in entry["hold"].items()})
            worst = 0
            for moment, word in (("held", "Held"), ("aimed", "Aimed")):
                parts = {p["name"]: p for p in game.run(weapon, folder, film, moment)["parts"]}
                # a tool that poses itself drifts a little by itself, so its later moment is not the page's
                if moment == "aimed" and weapon["kind"] in game.POSED: continue
                for side in ("Left", "Right"):
                    arm, point = parts[f"{side}_Arm"], entry["points"][side]
                    worst = max(worst, *(abs(a - b) for a, b in zip(arm["frame"][:3], point[f"armCenterInView{word}"])), abs(arm["size"][0] - point["thickness"]), abs(arm["size"][1] - point["length"]))
            return worst
        with ThreadPoolExecutor(6) as pool:
            is_right = True
            for name, worst in zip(chosen, pool.map(one, chosen)):
                entry = saved[name]
                is_right &= worst < .002
                print(f"{name}  ({entry['file']}): the game's code puts the arms {worst:.5f} studs from the page{'' if worst < .002 else '   <-- NOT the same'}")
                print(f"  changed: {', '.join(f'{k} = {luau(v)}' for k, v in entry['changes'].items())}")
                print(f"  not in src yet: {', '.join(entry['newFields']) or 'none'}")
                key = name if name.isidentifier() else f'["{name}"]'
                print("\n".join([f"\t{key} = {{", *(f"\t\t{k} = {luau(v)}," for k, v in entry["hold"].items()), "\t},"]))
    return 0 if is_right else 1


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
