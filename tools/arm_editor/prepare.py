#!/usr/bin/env python3
"""Reads every weapon as the game's own code draws it, in first person and on a body in third person, into Assets/models/Guns/preview/viewmodel/arms/data/, for the arm editor's page.
    python3 tools/arm_editor/prepare.py [--all] ["<weapon>" ...]     only what changed since the last time; --all or names: again whatever
A weapon that cannot be read keeps what it had, and is named. Then check.mjs and check_body.mjs hold the page's own arithmetic against the game's (under 0.002 studs)."""
import gzip, hashlib, json, os, shutil, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

import numpy as np

import body
import game

DATA = f"{game.ARMS}/data"
HERE = game.HERE
sys.path.insert(0, f"{game.ROOT}/tools")
SHARED = ["src/Global/Client/Controllers/ViewmodelController.luau", "src/Global/Client/Utils/viewMotion.luau", "src/Global/Client/Utils/gunGrips.luau", "src/Global/Client/Utils/gunAction.luau",
          "Assets/models/Guns/preview/viewmodel/round-rivals/film.luau", "Assets/models/Guns/preview/viewmodel/round-rivals/try_hold.py", "tools/arm_editor/client_fields.py", "tools/arm_editor/game.py", "tools/arm_editor/prepare.py"]

SHARED_BODY = [f"tools/arm_editor/{f}" for f in ("body.luau", "body.py", "client_fields.py", "prepare.py")]


def digest(paths, *extra):
    total = hashlib.sha256(json.dumps(extra, sort_keys=True).encode())
    for path in paths: total.update(open(path, "rb").read())
    return total.hexdigest()[:16]


def inputs(weapon, isBody=False):
    """What a weapon's data is made from, as one word."""
    made = weapon["remade"]
    motion = body.MOTIONS.get(weapon["kind"])  # a tool that poses itself is held by its motion
    files = ([f"{game.ROOT}/{p}" for p in SHARED_BODY] + body.sources(weapon["kind"]) if isBody else [f"{game.ROOT}/{p}" for p in SHARED] + ([f"{game.ROOT}/src/Global/Client/Utils/{motion}Motion.luau"] if motion else [])) + [f"{game.WEAPONS}/{weapon['file']}"]
    if made:
        folder = os.path.dirname(made["model"])
        files += ([made["motion"]["file"]] if made.get("motion") else []) + [made["model"]] + ([made["tried"]["hand"]] if made["tried"] else []) + ([made["bake"]] + sorted(f"{folder}/{f}" for f in os.listdir(folder) if f.endswith(".mesh") or f == "color.png") if made["bake"] else [])
    else: files.append(weapon["model"])
    return digest(files, made and made["hold"])


def corners(mesh):
    """A mesh's triangles, three corners each: place in its own box (-0.5 to 0.5), normal, uv."""
    if mesh.startswith("/"):
        data = open(mesh, "rb").read()
        at = data.index(b"\n") + 1
        count, faces = struct.unpack_from("<II", data, at + 4)
        rows = np.frombuffer(data, np.uint8, count * 40, at + 12).reshape(count, 40)[:, :32].copy().view("<f4")
        rows = rows[np.frombuffer(data, "<u4", faces * 3, at + 12 + 40 * count)]
    else:
        file = f"{game.GUNS}/meshes/{mesh}"
        if not os.path.exists(file):
            import studio_mcp
            studio_mcp.download_asset(mesh, file)
        data = open(file, "rb").read()
        if data[:2] == b"\x1f\x8b": data = gzip.decompress(data)
        at, body = data.index(b"\n") + 1, None
        while at < len(data):
            name, size = data[at:at + 8].rstrip(b"\0"), struct.unpack_from("<I", data, at + 12)[0]
            if name == b"COREMESH": body = data[at + 16:at + 16 + size]; break
            at += 16 + size
        with tempfile.TemporaryDirectory() as folder:
            open(f"{folder}/a.drc", "wb").write(body[4:4 + struct.unpack_from("<I", body)[0]])
            subprocess.run(["draco_decoder", "-i", f"{folder}/a.drc", "-o", f"{folder}/a.obj"], check=True, capture_output=True)
            lists, rows = {"v": [], "vt": [], "vn": []}, []
            for line in open(f"{folder}/a.obj"):
                word, *rest = line.split() or [""]
                if word in lists: lists[word].append([float(x) for x in rest])
                elif word == "f":
                    for corner in rest:
                        v, t, n = (corner.split("/") + ["", ""])[:3]
                        rows.append(lists["v"][int(v) - 1][:3] + (lists["vn"][int(n) - 1] if n else [0, 0, 0]) + (lists["vt"][int(t) - 1][:2] if t else [0, 0]))
            rows = np.array(rows, "<f4")
    if not rows[:, 3:6].any():  # the decoder leaves Roblox's normals out: each face's own
        a, b, c = rows[0::3, :3], rows[1::3, :3], rows[2::3, :3]
        flat = np.cross(b - a, c - a)
        rows[:, 3:6] = np.repeat(flat / np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-12), 3, axis=0)
    low, high = rows[:, :3].min(0), rows[:, :3].max(0)
    rows[:, :3] = (rows[:, :3] - (low + high) / 2) / np.maximum(high - low, 1e-6)
    return rows.astype("<f4")


def keep_mesh(mesh):
    name = mesh if not mesh.startswith("/") else "local_" + digest([mesh])
    if not os.path.exists(f"{DATA}/meshes/{name}.bin"): write(f"{DATA}/meshes/{name}.bin", corners(mesh).tobytes())
    return name


def keep_texture(source):
    if source == "none": return None
    if source.startswith("file://"):
        path = source[7:].replace("color_film.png", "color.png")
        name = "local_" + digest([path])
        if not os.path.exists(f"{DATA}/textures/{name}.png"): write(f"{DATA}/textures/{name}.png", open(path, "rb").read())
        return name
    name = "".join(c for c in source if c.isdigit())
    path = f"{DATA}/textures/{name}.png"
    if not os.path.exists(path):
        import studio_mcp
        studio_mcp.download_asset(name, f"{path}.{os.getpid()}")
        os.replace(f"{path}.{os.getpid()}", path)
    return name


def write(path, content):
    """Whole or not at all: another run may be reading it."""
    fd, new = tempfile.mkstemp(dir=os.path.dirname(path))
    with os.fdopen(fd, "wb") as file: file.write(content if isinstance(content, bytes) else content.encode())
    os.chmod(new, 0o644)
    os.replace(new, path)


def inverse(f): r = np.array(f[3:]).reshape(3, 3).T; return r, -r @ np.array(f[:3])


def relative(frame, to):
    turn, move = inverse(to)
    return [*(turn @ np.array(frame[:3]) + move).tolist(), *(turn @ np.array(frame[3:]).reshape(3, 3)).ravel().tolist()]


def maps(weapon):
    """Every mesh of its model: [mesh, colour map, part's name, Transparency]."""
    model = weapon["remade"]["model"] if weapon["remade"] else weapon["model"]
    listed = subprocess.run(["lune", "run", f"{HERE}/textures.luau", os.path.realpath(model)], capture_output=True, text=True, check=True).stdout
    rows = [line.split("\t")[1:] for line in listed.splitlines() if "\t" in line]
    return [(mesh.replace("file://", "").replace("rbxassetid://", ""), texture, name, float(clear)) for mesh, texture, name, clear in rows]


def read(weapon, film, top):
    """One weapon's entry for the page, and what the game's code draws of it for check.mjs."""
    folder = game.client(f"{top}/{weapon['file']}", weapon)
    seen = {moment: game.run(weapon, folder, film, moment) for moment in game.MOMENTS}
    held, aimed = seen["held"], seen["aimed"]
    made = weapon["remade"]
    map_of = {mesh: texture for mesh, texture, _, clear in maps(weapon) if clear < 1}
    parts = []
    for index, part in enumerate(held["parts"]):
        if part["name"].endswith("_Arm"): continue
        look = held["looks"][index]
        parts.append(dict(mesh=None if part["mesh"] == "box" else keep_mesh(part["mesh"]), texture=None if part["mesh"] == "box" else keep_texture(map_of.get(part["mesh"], "none")), size=part["size"],
                          offset=relative(part["frame"], held["handle"]), color=look["color"], glow=look["material"] == "Neon", clear=[look["clear"], aimed["looks"][index]["clear"]]))
    # the marks are in the view's space: back in the Handle's, at the drawn size
    turn, move = inverse(held["handle"])
    grips = {name: (turn @ np.array(at) + move).tolist() for name, at in held["marks"].items()}
    is_sighted = "sight" in held and "SightReach" in held["hold"]
    skin = next(held["looks"][i]["color"] for i, p in enumerate(held["parts"]) if p["name"] == "Right_Arm")
    entry = dict(name=weapon["name"], kind=weapon["kind"], file=weapon["file"], isNew=bool(made and made["folder"]), isPosed=weapon["kind"] in game.POSED, isSighted=is_sighted, isScoped=any(p["mesh"].endswith("/Front.mesh") for p in held["parts"]),
                 fov=[70, 60 if is_sighted else 65.5], hold=held["hold"], grips=grips, sight=held.get("sight"), posed=held["posed"] or None, parts=parts, skin=skin, inputs=inputs(weapon))
    entry["signature"] = digest([], entry["hold"], [[round(x, 4) for x in g] for g in grips.values()])
    drawn = dict(still={m: {k: seen[m][k] for k in ("parts", "motion", "posed")} for m in seen})
    # and the same without a word of it changed: src itself for what is in the game, try_hold.py's copy for what is not
    plain = game.client(f"{top}/{weapon['file']}_moving", weapon, fields=False, still=False)
    drawn["moving"] = {m: {k: r[k] for k in ("parts", "motion", "posed")} for m in game.MOMENTS for r in [game.run(weapon, plain, film, m)]}
    return entry, drawn, held["tune"]


def trial(weapon, hold):
    """A made-up hold with every field moved, for check_body.mjs: the fields of client_fields.py do in the game's code what the page draws."""
    hands = {"Right": [.03, -.05, .12], "Left": [-.04, .06, -.2]}
    if weapon["kind"] not in body.CONTROLLERS:
        return {**hold, "Grip": [a + b for a, b in zip(hold["Grip"], (.1, -.08, -.15))], "Blade": hold["Blade"] - .2, "Drop": [hold["Drop"][0] + .05, hold["Drop"][1] - .07], "Tilt": hold.get("Tilt", 0) + .08, "HeadRoll": hold.get("HeadRoll", 0) - .1, **hands}
    return {"Move": [.1, .12, -.15], "Turn": [.2, -.15, .1], **(hands if weapon["kind"] in ("Guitar", "Axe") else {"Right": hands["Right"]})}


def read_body(weapon, top):
    """The same for third person: its entry for the page, and what the game's code draws of it for check_body.mjs."""
    kind = weapon["kind"]
    seen = body.run(weapon, body.client(f"{top}/{weapon['file']}_body", weapon))
    map_of = {(mesh, name): texture for mesh, texture, name, _ in maps(weapon)}  # by the part too: a flask's potions are one mesh in many colours
    is_gun, is_fixed, level = kind not in body.CONTROLLERS, kind in body.VIEW_ONLY, seen["poses"][0]
    if is_fixed:
        for pose in seen["poses"]: pose["own"] = dict(Handle=pose["handle"], RightArm=pose["body"]["Right Arm"], LeftArm=pose["body"]["Left Arm"])
    parts = [dict(mesh=None if p["mesh"] == "box" else keep_mesh(p["mesh"]), texture=None if p["mesh"] == "box" else keep_texture(map_of[p["mesh"], p["name"]]), size=p["size"], offset=relative(p["frame"], level["handle"]),
                  color=p["color"], glow=p["material"] == "Neon", clear=p["clear"]) for p in level["parts"]]
    made = weapon["remade"]
    entry = dict(name=weapon["name"], kind=kind, file=weapon["file"], isNew=bool(made and made["folder"]), isGun=is_gun, isFixed=is_fixed, why=body.VIEW_ONLY.get(kind), hold=seen["hold"], grips=seen["grips"], parts=parts, motion=seen["motion"], own=level["own"] or None,
                 inputs=inputs(weapon, True))
    entry["signature"] = digest([], entry["hold"], [[round(x, 4) for x in g] for g in entry["grips"].values()], [round(x, 3) for x in level["own"].get("Held", [])])
    drawn = {"as it is": dict(hold=seen["hold"], poses=seen["poses"])}
    if not is_fixed:
        hold = trial(weapon, seen["hold"])
        drawn["changed"] = dict(hold=hold, poses=body.run(weapon, body.client(f"{top}/{weapon['file']}_changed", weapon, hold))["poses"])
    return entry, drawn, seen["tune"]


def main(argv):
    for name in ("meshes", "textures", "drawn", "body"): os.makedirs(f"{DATA}/{name}", exist_ok=True)
    everything = game.weapons()
    names = [a for a in argv if not a.startswith("--")]
    unknown = set(names) - {w["name"] for w in everything}
    if unknown: raise SystemExit(f"no such weapon in the editor: {', '.join(unknown)}")
    with tempfile.TemporaryDirectory(prefix="arms_") as top:
        film = game.harness(top)
        views = [dict(word="first person", listing="weapons.json", drawn="drawn", left_out=game.LEFT_OUT, inputs=inputs, read=lambda w: read(w, film, top), check="check.mjs"),
                 dict(word="third person", listing="third.json", drawn="body", left_out=body.LEFT_OUT, inputs=lambda w: inputs(w, True), read=lambda w: read_body(w, top), check="check_body.mjs")]
        return 1 if sum([refresh(everything, names, "--all" in argv, **view) for view in views]) else 0


def is_as_it_was(was, now):
    """The same hold on the same hand points, but for a rounding (a new model on the old one's box): what was saved on it still stands."""
    return was["hold"] == now["hold"] and all(abs(a - b) < .001 for name in now["grips"] for a, b in zip(was["grips"][name], now["grips"][name]))


def refresh(everything, names, is_all, word, listing, drawn, left_out, inputs, read, check):
    """One view's weapons read again where they changed, its list written and the page's arithmetic checked. How many could not be read."""
    listing = f"{DATA}/{listing}"
    old = json.load(open(listing)) if os.path.exists(listing) else dict(weapons=[], tune={})
    had = {w["name"]: w for w in old["weapons"]}
    found = [w for w in everything if w["kind"] not in left_out]
    out = [dict(name=w["name"], why=left_out[w["kind"]]) for w in everything if w["kind"] in left_out]
    wanted = []
    for weapon in found:
        try: is_same = had.get(weapon["name"], {}).get("inputs") == inputs(weapon)
        except OSError: is_same = False
        if is_all or weapon["name"] in names or not is_same: wanted.append(weapon)
    if not wanted: return 0
    print(f"reading {len(wanted)} weapon{'s' if len(wanted) > 1 else ''} in {word} from the game's code...", flush=True)
    failed, tune = {}, old["tune"]
    def one(weapon):
        try: return weapon["name"], read(weapon)
        except (Exception, SystemExit) as error: return weapon["name"], error
    with ThreadPoolExecutor(6) as pool:
        for name, result in pool.map(one, wanted):
            if isinstance(result, BaseException): failed[name] = str(result).strip()[-600:] or repr(result); continue
            was, (had[name], seen, tune) = had.get(name), result
            if was and is_as_it_was(was, had[name]): had[name]["signature"] = was["signature"]
            write(f"{DATA}/{drawn}/{had[name]['file']}.json", json.dumps(seen))
    order = [w["name"] for w in found]
    write(listing, json.dumps(dict(weapons=sorted((w for w in had.values() if w["name"] in order), key=lambda w: order.index(w["name"])), leftOut=out, tune=tune)))
    for name, why in failed.items(): print(f"  {name}: could not be read{', its last data is kept' if name in had else ''}: {why}")
    right = [w["name"] for w in wanted if w["name"] not in failed]
    if right: subprocess.run(["node", f"{HERE}/{check}", *right])
    return len(failed)


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
