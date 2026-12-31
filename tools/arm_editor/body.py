"""The game's own third person, run offline (body.luau): where the real code puts the body, both arms and the weapon, standing still and aimed at each pitch."""
import json, os, re, subprocess

import client_fields
import game

PITCHES = [0, 40, -35]
# What is not in third person, and why
LEFT_OUT = {
    "Swing": "the plain melee weapons are held and swung by keys of their own (Client/Utils/meleeKinds), not by a hold set here",
    "Whip": "its lash is a skin bent by bones every frame, which this page cannot draw",
    "Rock": "its rock is built out of pieces by its own effects, which are kept quiet here",
}
# Shown as the game holds it, with nothing to change, and why
VIEW_ONLY = {"Book": "its own code moves the book and both hands together"}
CONTROLLERS = {"Melee": "Spatula", "Staff": "Staff", "Skull": "SkullStaff", "Throw": "Flask", "Cast": "Fireball", "Cup": "Dice", "Shoulder": "Boombox", "Guitar": "Guitar", "Axe": "Axe", "Book": "EyeBook"}
MOTIONS = {"Melee": "spatula", "Staff": "staff", "Skull": "skullStaff", "Throw": "flask", "Cast": "fireball", "Cup": "dice", "Shoulder": "boombox", "Guitar": "guitar", "Axe": "axe", "Book": "eyeBook"}


def sources(kind):
    """The game's files the pose of a weapon held as `kind` comes from."""
    base = f"{game.ROOT}/src/Global/Client"
    pose = f"{base}/Controllers/BodyPoseController"
    files = [f"{pose}/{f}" for f in ("init.luau", "Aim.luau", "Motion.luau", "Tune.luau")] + [f"{base}/Utils/{f}.luau" for f in ("gunGrips", "gunAction", "bodyFit")] + [f"{game.ROOT}/src/Global/Server/Utils/buildGunTool.luau"]
    if kind in CONTROLLERS: files += [f"{base}/Controllers/{CONTROLLERS[kind]}Controller.luau", f"{base}/Utils/{MOTIONS[kind]}Motion.luau"]
    return files


def client(folder, weapon, hold=None):
    """A copy of the client and the data in `folder`, with the weapon's new hand points when it is a remade one; with `hold`, the
    fields README.md lists put in the copy and the weapon held by it."""
    game.client(folder, weapon, fields=False, still=False)
    there = f"{folder}/GlobalClient"
    if hold: client_fields.patch_body(there, weapon["name"], weapon["kind"], hold)
    if weapon["kind"] in CONTROLLERS: client_fields.tell_body(there, CONTROLLERS[weapon["kind"]])
    return folder


def run(weapon, folder, pitches=PITCHES):
    """What the game's code draws at each pitch, everything in the space of the body's root (its middle, +x right, +y up, -z ahead)."""
    model = os.path.realpath(weapon["remade"]["model"] if weapon["remade"] else weapon["model"])
    mounts = {"ReplicatedStorage/Packages": "Packages", "ReplicatedStorage/Types": "src/Global/Types", "ReplicatedStorage/Data": f"{folder}/Data", "ReplicatedStorage/GlobalShared": "src/Global/Shared",
              "ReplicatedStorage/Shared": "src/Game/Shared", "ReplicatedStorage/ServerUtils": "src/Global/Server/Utils", "StarterPlayer/StarterPlayerScripts/GlobalClient": f"{folder}/GlobalClient", "StarterPlayer/StarterPlayerScripts/Client": "src/Game/Client"}
    context = json.dumps({"Gun": weapon["name"], "Model": model, "Pitches": pitches})
    done = subprocess.run(["ree", "run", "--harness", f"{game.HERE}/body.luau", "--seconds", str(2 * len(pitches) + .1), "--offline", "--json", "--context", context, *(a for k, v in mounts.items() for a in ("--mount", f"{k}={v}"))],
                          capture_output=True, text=True, cwd=game.ROOT)
    lines = [m for line in done.stdout.splitlines() if line.startswith("{") for m in (o.get("message", "") for o in json.loads(line).get("output", []))]
    out = dict(grips={}, tune={}, hold={}, motion={}, poses=[])
    for line in lines:
        words = line.split(" ")
        def value(text):
            numbers = [float(x) for x in text.split(",")]
            return numbers if len(numbers) > 1 else numbers[0]
        if words[0] in ("GRIP", "TUNE", "HOLD", "MOTION") and len(words) == 3: out[{"GRIP": "grips"}.get(words[0], words[0].lower())][words[1]] = value(words[2])
        elif words[0] == "PITCH": out["poses"].append(dict(pitch=value(words[1]), body={}, own={}, parts=[]))
        elif words[0] == "BODY": out["poses"][-1]["body"][words[1].replace("_", " ")] = value(words[2])
        elif words[0] == "HANDLE": out["poses"][-1]["handle"] = value(words[1])
        elif words[0] == "OWN": out["poses"][-1]["own"][words[1]] = value(words[2])
        elif words[0] == "PART":
            name, mesh, size, frame, color, clear, material = words[1:]
            out["poses"][-1]["parts"].append(dict(name=name, mesh=mesh, size=value(size), frame=value(frame), color=value(color), clear=float(clear), material=material))
    if len(out["poses"]) != len(pitches) or not out["poses"][0]["parts"]: raise RuntimeError(f"{weapon['name']}: the game's code drew no body\n{(done.stdout + done.stderr)[-1500:]}")
    wrong = [m for m in lines if re.search(r"attempt to|error", m)]
    if wrong: raise RuntimeError(f"{weapon['name']}: {wrong[0]}")
    return out
