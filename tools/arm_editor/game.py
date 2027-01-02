"""The game's own first person, run offline: every weapon, its model and its hold, and where the game's code draws each part of it (film.luau's DUMP)."""
import json, os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(f"{HERE}/../..")
KIT = f"{ROOT}/Assets/models/Guns/preview/viewmodel/round-rivals"
ARMS = os.environ.get("ARM_EDITOR_DATA") or f"{ROOT}/Assets/models/Guns/preview/viewmodel/arms"  # another place: only for its own tests
GUNS = f"{ROOT}/Assets/models/Guns"
WEAPONS = f"{ROOT}/src/Global/Data/Weapons"
REMADE = ["Scar", "M16", "Ak47", "Ump45", "Spas12", "DoubleBarrel", "Dragunov", "Uzi", "Revolver",
          "Glock19", "M249", "M107", "AutoShotgun", "GrenadeLauncher", "RocketLauncher", "StarterSmg", "FreezeRay", "HandCrossbow", "LaserCannon", "FrogLauncher", "SharkLauncher", "FlareGun", "HarpoonGun"]
# A remade gun's folder is in the first of these that has its hold.py
MADE_IN = ("GunRemakes", "GunSources")
# The other guns' holds that wait for the game, and the models of those whose sights do
WAITING = f"{KIT}/round47_src/holds.py"
# The tools that pose themselves with a new pose that waits for the game: their motion (in place of the one of its name in src) and their hold.
# By weapon: dict(util="axeMotion", file=<its motion>, hold=dict(<a THoldShape: Grip its right fist, at the depth its arms are sized by>)). Taken out once it is in src.
WAITING_MOTIONS = {}
# The tools whose pose offline is not the game's, and why
LEFT_OUT = {
    "Swing": "the plain melee weapons are held and swung by keys of their own (Client/Utils/meleeKinds), not by a hold set here",
    "Book": "its covers and pages are opened by its own controller, which does not run offline: it would show shut in an open hand",
    "Whip": "its lash is bent every frame by its own controller, which does not run offline: it would show as a stiff stick",
    "Rock": "its rock is drawn by its own effects, which do not run offline: it would show an empty hand",
}
POSED = {"Book", "Melee", "Throw", "Cast", "Rock", "Staff", "Cup", "Shoulder", "Guitar", "Whip", "Axe", "Skull"}
MOMENTS = {"held": (1.2, ""), "aimed": (2.6, ',"Times":{"Focus":[0.5,9]},"AimRate":18')}

sys.path[:0] = [HERE, KIT]
import client_fields
import remade_tools
import try_hold  # changes the working folder to the repo's root


def own_tries():
    """By a remade gun's folder: try_hold.py as that gun's own hand.py changes it (`tried`), where it has one: the Heavy Sniper's fades its Barrel too when aimed.
    Read on its own each time, so what the gun's files say is what the page fades."""
    found, kept, env, there = {}, sys.modules["try_hold"], dict(os.environ), os.getcwd()
    for folder in REMADE:
        path = next((p for p in (f"{ROOT}/Assets/models/{root}/{folder}/hand.py" for root in MADE_IN) if os.path.exists(p)), None)
        if not path: continue
        own = {"__file__": path, "__name__": "hand"}
        exec(compile(open(path).read(), path, "exec"), own)
        if "tried" in own: found[folder] = dict(hand=path, module=own["tried"]())
    sys.modules["try_hold"] = kept
    os.environ.clear(); os.environ.update(env); os.chdir(there)
    return found


def weapons():
    """Every weapon's data that the harness needs, the remade ones with their new model and hold."""
    found = []
    for file in sorted(os.listdir(WEAPONS)):
        text = open(f"{WEAPONS}/{file}").read()
        field = lambda key: (re.search(r'^\t%s = "([^"]*)",$' % key, text, re.M) or [None, None])[1]
        name, kind = field("Name"), field("Hold")
        if not name or not kind: continue
        stem = f"{GUNS}/{field('Rarity')}/{field('ModelName')}"
        found.append(dict(name=name, kind=kind, rarity=field("Rarity"), model_name=field("ModelName"), file=file, model=next((p for p in (f"{stem}.rbxm", f"{stem}.rbxmx") if os.path.exists(p)), None), remade=None))
    by_name, tries = {w["name"]: w for w in found}, own_tries()
    for folder in REMADE:
        source = next(p for p in (f"{ROOT}/Assets/models/{root}/{folder}" for root in MADE_IN) if os.path.exists(f"{p}/hold.py"))
        made = {"__file__": f"{source}/hold.py"}
        exec(open(f"{source}/hold.py").read(), made)
        name, hold = next(iter(made["HOLDS"].items()))
        by_name[name]["remade"] = dict(folder=folder, hold=hold, model=f"{source}/out/local/{folder}/{folder}.rbxm", bake=f"{source}/out/{folder}/bake.json", tried=tries.get(folder))
    for weapon in found:
        if weapon["model_name"] in remade_tools.NAMES:
            weapon["remade"] = dict(folder=weapon["model_name"], hold=None, model=remade_tools.model(weapon["model_name"], weapon["rarity"], f"{ARMS}/data"), bake=None, tried=None)
            waiting = WAITING_MOTIONS.get(weapon["name"])
            if waiting: weapon["remade"].update(hold=waiting["hold"], motion=waiting)
    made = {"__file__": WAITING}
    exec(open(WAITING).read(), made)
    for name, hold in made["HOLDS"].items():
        # A weapon since taken out of the game (the Multi Pistol) keeps its hold in the file.
        if name not in by_name or by_name[name]["remade"]: continue
        model, bake = made["MODELS"].get(name, (by_name[name]["model"], None))
        by_name[name]["remade"] = dict(folder=None, hold=hold, model=os.path.realpath(model), bake=bake, tried=None)
    return found


def harness(folder):
    """film.luau with more to say: the Handle's frame, what the motion added, each part's look and the hold."""
    text = open(f"{KIT}/film.luau").read()
    mark = "\t\tlocal eye = Workspace.CurrentCamera.CFrame\n"
    assert text.count(mark) == 1, "film.luau has changed: tools/arm_editor/game.py cannot find its DUMP"
    hidden = "part.Transparency >= 1 then"
    assert text.count(hidden) == 1, "film.luau has changed: tools/arm_editor/game.py cannot find what its DUMP leaves out"
    text = text.replace(hidden, "isUnseen(part) then")
    text = text.replace(mark, mark + """
		local function isUnseen(part: BasePart): boolean
			local scoped = (Viewmodel :: any).EditorScoped
			return part.Transparency >= 1 and not (scoped and scoped(part))
		end
		local editor, motion = Viewmodel :: any, require(running.Utils.viewMotion) :: any
		local function say(name: string, ...: number)
			print(`{name} {table.concat({ ... }, ",")}`)
		end
		say("HANDLE", eye:ToObjectSpace(editor.GetHandle()):GetComponents())
		for _, name in { "RigMove", "RigTurn", "GunMove", "GunTurn" } do
			say(`MOTION {name}`, motion[name].X, motion[name].Y, motion[name].Z)
		end
		if editor.EditorHold then
			for name, value in editor.EditorHold(gun.Name, gun.Hold) do
				if typeof(value) == "Vector3" then say(`HOLD {name}`, value.X, value.Y, value.Z) else say(`HOLD {name}`, value) end
			end
			for name, value in editor.EditorTune do
				if type(value) == "number" then say(`TUNE {name}`, value) end
			end
		end
		local posed = Viewmodel.Posers[gun.Hold]
		if posed then
			local at, right, left = posed(tool)
			say("POSED Handle", at:GetComponents())
			say("POSED Right", right.X, right.Y, right.Z)
			say("POSED Left", left.X, left.Y, left.Z)
		end
		local mark = view:FindFirstChild("Sight", true)
		if mark then
			local at = drawn.CFrame:PointToObjectSpace(mark.WorldPosition)
			say("SIGHT", at.X, at.Y, at.Z)
		end
		for _, part in view:GetDescendants() do
			if not part:IsA("BasePart") or part.Name == "Handle" or isUnseen(part) then continue end
			print(`LOOK {part.Color.R},{part.Color.G},{part.Color.B} {part.Transparency} {part.Material.Name}`)
		end
""")
    # GuitarController hands FretHand the left grip less the right one; the film handed it the left grip alone
    wrong = "ownMotion.FretHand(ownState, held, fret)"
    if wrong in text: text = text.replace(wrong, "ownMotion.FretHand(ownState, held, grips.Left - palm)")
    path = f"{folder}/film.luau"
    open(path, "w").write(text)
    return path


def client(folder, weapon, hold=None, fields=True, still=True):
    """A copy of the client and the data in `folder`; with `hold`, the weapon draws with it. Its models' and shapes' own changes are try_hold.py's."""
    remade = weapon["remade"]
    hold = hold or (remade and remade["hold"])
    if hold:
        tried = remade and remade["tried"]
        (tried["module"] if tried else try_hold).client(folder, weapon["name"], hold, (remade["model"], remade["bake"]) if remade and remade["bake"] else None)
    else:
        shutil.copytree("src/Global/Client", f"{folder}/GlobalClient")
        shutil.copytree("src/Global/Data", f"{folder}/Data")
    if remade and remade.get("motion"): shutil.copy(remade["motion"]["file"], f"{folder}/GlobalClient/Utils/{remade['motion']['util']}.luau")
    if fields: client_fields.patch(f"{folder}/GlobalClient")
    client_fields.tell(f"{folder}/GlobalClient")
    if still: client_fields.still(f"{folder}/GlobalClient")
    return folder


def run(weapon, folder, film, moment):
    """What the game's code draws of the weapon at the moment ("held" or "aimed"), from the client in `folder` (None: src itself)."""
    at, extra = MOMENTS[moment]
    model = os.path.realpath(weapon["remade"]["model"] if weapon["remade"] else weapon["model"])
    there = f"{folder}/GlobalClient" if folder else "src/Global/Client"
    data = f"{folder}/Data" if folder else "src/Global/Data"
    mounts = {"ReplicatedStorage/Packages": "Packages", "ReplicatedStorage/Types": "src/Global/Types", "ReplicatedStorage/Data": data, "ReplicatedStorage/GlobalShared": "src/Global/Shared",
              "ReplicatedStorage/Shared": "src/Game/Shared", "ReplicatedStorage/ServerUtils": "src/Global/Server/Utils", "StarterPlayer/StarterPlayerScripts/GlobalClient": there, "StarterPlayer/StarterPlayerScripts/Client": "src/Game/Client"}
    context = '{"Gun":%s,"Model":%s,"Dump":%s%s}' % (json.dumps(weapon["name"]), json.dumps(model), at, extra)
    done = subprocess.run(["ree", "run", "--harness", film, "--seconds", str(at + .1), "--offline", "--json", "--context", context, *(a for k, v in mounts.items() for a in ("--mount", f"{k}={v}"))],
                          capture_output=True, text=True, cwd=ROOT)
    lines = [m for line in done.stdout.splitlines() if line.startswith("{") for m in (o.get("message", "") for o in json.loads(line).get("output", []))]
    numbers = lambda s: [float(x) for x in s.split(",")]
    out = dict(parts=[], marks={}, motion={}, hold={}, tune={}, posed={}, looks=[])
    for line in lines:
        word, _, rest = line.partition(" ")
        if word == "DUMP":
            name, mesh, size, frame = rest.split(" ")
            out["parts"].append(dict(name=name, mesh=mesh, size=numbers(size), frame=numbers(frame)))
        elif word == "LOOK":
            color, clear, material = rest.split(" ")
            out["looks"].append(dict(color=numbers(color), clear=float(clear), material=material))
        elif word in ("MARK", "MOTION", "HOLD", "TUNE", "POSED"):
            key, _, value = rest.partition(" ")
            value = numbers(value)
            out[{"MARK": "marks", "MOTION": "motion", "HOLD": "hold", "TUNE": "tune", "POSED": "posed"}[word]][key] = value if len(value) > 1 else value[0]
        elif word in ("HANDLE", "SIGHT"): out[word.lower()] = numbers(rest)
    if not out["parts"]: raise RuntimeError(f"{weapon['name']}: the game's code drew nothing\n{(done.stdout + done.stderr)[-1500:]}")
    return out
