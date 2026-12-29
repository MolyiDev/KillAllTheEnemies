"""The tools that pose themselves, remade (Assets/models/GunRemakes/<Name>): their new model as the films draw it, built from its bake into the editor's own data folder.
They have no hold.py: their hold is the game's own. Nothing in GunRemakes is written."""
import hashlib, json, os, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(f"{HERE}/../..")
MADE = f"{ROOT}/Assets/models/GunRemakes"
KIT = f"{ROOT}/Assets/models/Guns/preview/viewmodel/round-rivals"
NAMES = ["PoisonFlask", "SkullStaff", "Spatula", "Fireball", "DiceCup", "DoubleAxe", "ElectricGuitar", "Boombox", "LightningStaff", "EyeBook"]  # not Whip and Boulder, which are in neither view
FLASK = {"Frost": "frost", "Fire": "fire", "Shock": "shock", "Curse": "curse", "Mix": "mix"}  # the flask's other potions: its one mesh in another colour


def lune(*words): subprocess.run(["lune", "run", *words], check=True, capture_output=True, text=True, cwd=ROOT)


def model(name, rarity, data):
    """The path of the new model of `name`. A bake that cannot be built (its maker is in the middle of it) leaves the last one that could."""
    try: return build(name, rarity, data)
    except (RuntimeError, subprocess.CalledProcessError, OSError, KeyError, ValueError) as fault:
        top = f"{data}/models"
        last = [f"{top}/{d}" for d in os.listdir(top) if d.startswith(f"{name}_") and os.path.exists(f"{top}/{d}/done")]
        if not last: raise
        print(f"{name}: its newest bake could not be built, so its last model is used ({str(fault).splitlines()[0][:120]})", file=sys.stderr)
        return f"{max(last, key=os.path.getmtime)}/{name}/{name}.rbxm"


def build(name, rarity, data):
    """Built when its bake is not the one the last was built from."""
    bake = f"{MADE}/{name}/out/{name}"
    total = hashlib.sha256()
    for path in [f"{bake}/{f}" for f in sorted(os.listdir(bake))] + [__file__, f"{KIT}/local_model.py", f"{KIT}/sights.luau", f"{ROOT}/Assets/models/Guns/{rarity}/{name}.rbxm"]: total.update(open(path, "rb").read())
    top = f"{data}/models"
    home = f"{top}/{name}_{total.hexdigest()[:12]}"
    made = f"{home}/{name}/{name}.rbxm"
    if os.path.exists(f"{home}/done"): return made
    shutil.rmtree(home, ignore_errors=True)
    shutil.copytree(bake, f"{home}/bake/{name}")
    spec = json.load(open(f"{home}/bake/{name}/bake.json"))
    spec.setdefault("Sight", [0, 0, 0])  # a book has none, and local_model.py asks for one
    json.dump(spec, open(f"{home}/bake/{name}/bake.json", "w"))
    done = subprocess.run([sys.executable, f"{KIT}/local_model.py", f"{home}/bake", name, rarity, home], capture_output=True, text=True, cwd=ROOT)
    folder = f"{home}/{name}"
    if name == "PoisonFlask":  # its film.sh's way: local_model.py's last step knows no variants
        sights = json.load(open(f"{folder}/sights.json"))
        for potion in FLASK:
            sights["Parts"][f"Body{potion}"] = sights["Parts"]["Body"]
            shutil.copy(f"{folder}/Body.mesh", f"{folder}/Body{potion}.mesh")
        json.dump(sights, open(f"{folder}/sights.json", "w"))
        lune(f"{KIT}/sights.luau", f"{ROOT}/Assets/models/Guns/{rarity}/{name}.rbxm", folder, made)
        for word in FLASK.values(): shutil.copy(f"{bake}/color_{word}.png", f"{folder}/color_{word}.png")
        lune(f"{HERE}/recolor.luau", made, *(f"Body{potion}={folder}/color_{word}.png" for potion, word in FLASK.items()))
    # its last step wants a gun's Body and fails on the eye's pieces; the meshes and sights.json are written before it, and build_book.luau does the rest
    elif done.returncode and not (name == "EyeBook" and os.path.exists(f"{folder}/sights.json")): raise RuntimeError(f"{name}: its new model could not be made\n{(done.stdout + done.stderr)[-800:]}")
    if name == "EyeBook": lune(f"{MADE}/{name}/src/build_book.luau", folder, made)
    shutil.rmtree(f"{home}/bake")
    open(f"{home}/done", "w").close()
    for old in os.listdir(top):
        if old.startswith(f"{name}_") and f"{top}/{old}" != home: shutil.rmtree(f"{top}/{old}")
    return made
