#!/usr/bin/env python3
"""Whether the game draws each weapon in first person as the page shows it: src and the served model files run as they are, against the page's saved arms (saved.json)
and its weapons (data/weapons.json: the model's pieces and hand points). Changes nothing. From the repo root:
    python3 tools/arm_editor/in_game.py ["<weapon>" ...]"""
import json, os, shutil, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

import numpy as np

import client_fields
import game

MOST = .002


def frame(v):
    m = np.eye(4); m[:3, 3] = v[:3]; m[:3, :3] = np.array(v[3:12]).reshape(3, 3)
    return m


def main(argv):
    saved = json.load(open(f"{game.ARMS}/saved.json"))["weapons"]
    page = {w["name"]: w for w in json.load(open(f"{game.ARMS}/data/weapons.json"))["weapons"]}
    served = {w["name"]: dict(w, remade=None) for w in game.weapons()}
    bad = 0
    with tempfile.TemporaryDirectory(prefix="ingame_") as top:
        film, folder = game.harness(top), f"{top}/src"
        shutil.copytree("src/Global/Client", f"{folder}/GlobalClient"); shutil.copytree("src/Global/Data", f"{folder}/Data")
        client_fields.still(f"{folder}/GlobalClient")

        def one(name):
            told, weapon = [], served[name]
            for moment, word in (("held", "Held"), ("aimed", "Aimed")):
                out = game.run(weapon, folder, film, moment)
                parts = {p["name"]: p for p in out["parts"]}
                if name in saved and not (moment == "aimed" and weapon["kind"] in game.POSED):
                    for side in ("Left", "Right"):
                        arm, point = parts[f"{side}_Arm"], saved[name]["points"][side]
                        told.append((f"{side} arm {moment}", max(*(abs(a - b) for a, b in zip(arm["frame"][:3], point[f"armCenterInView{word}"])), abs(arm["size"][0] - point["thickness"]), abs(arm["size"][1] - point["length"]))))
                if moment == "held":
                    handle = np.linalg.inv(frame(out["handle"]))
                    drawn = [(p["size"], (handle @ frame(p["frame"]))[:3, 3]) for p in out["parts"] if not p["name"].endswith("_Arm")]
                    for p in page[name]["parts"]:  # each piece of the page's gun has one of its size in its place
                        told.append(("gun", min(max(np.abs(np.array(s) - p["size"]).max(), np.abs(at - p["offset"][:3]).max()) for s, at in drawn)))
            return told

        names = argv or [n for n in page if n in served]
        with ThreadPoolExecutor(8) as pool:
            for name, told in zip(names, pool.map(one, names)):
                worst = max(told, key=lambda t: t[1]); arms = max([v for k, v in told if k != "gun"], default=None); bad += worst[1] >= MOST
                print(f"{name}: arms {'not saved' if arms is None else f'{arms:.4f}'}, gun {max([v for k, v in told if k == 'gun'], default=0):.4f} studs from the page{'' if worst[1] < MOST else f'   <-- {worst[0]} {worst[1]:.4f}'}")
    return bool(bad)


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
