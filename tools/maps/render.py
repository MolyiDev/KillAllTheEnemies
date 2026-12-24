"""A map drawn offline under the Game place's own Lighting, which a screenshot of Studio matched closely:

    python3 tools/maps/render.py <map.rbxm> <out folder> ['<cameras as ror takes them, a JSON list>']

With no cameras: from above, from the four sides at a player's height. Writes the views and sheet.png of them all.
MAP=<Map> lights it as the game does that map. MATERIALS is the file whose MaterialService has the map's MaterialVariants (the place its builder sent)."""
import glob
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MATERIALS = os.environ.get("MATERIALS", os.path.join(ROOT, "Assets/models/Maps/FossilDig/backup/MAP1MATT.rbxl"))
CAMERAS = [
    {"mode": "lookAt", "eye": [-330, 190, 300], "target": [0, 10, 0], "fov": 60},
    {"mode": "lookAt", "eye": [0, 420, 1], "target": [0, 0, 0], "fov": 60},
    {"mode": "lookAt", "eye": [-90, 34, 0], "target": [60, 24, 0], "fov": 70},
    {"mode": "lookAt", "eye": [90, 34, 0], "target": [-60, 24, 0], "fov": 70},
    {"mode": "lookAt", "eye": [0, 34, 90], "target": [0, 24, -60], "fov": 70},
    {"mode": "lookAt", "eye": [0, 34, -90], "target": [0, 24, 60], "fov": 70},
]


def lighting(name=None):
    """The game project as a place, for its Lighting: built again when the project file is newer. `name`: with that map's
    own light laid over it (src/Game/Server/Utils/mapLight.luau), if it has one."""
    place = os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")), "katm-game-lighting.rbxl")
    project = os.path.join(ROOT, "game.project.json")
    if not os.path.exists(place) or os.path.getmtime(place) < os.path.getmtime(project):
        subprocess.run(["rojo", "build", project, "-o", place], check=True, stdout=subprocess.DEVNULL)
    if not name:
        return place
    lit = place.replace(".rbxl", f"-{name}.rbxl")
    subprocess.run(["lune", "run", "tools/maps/light.luau", place, name, lit], cwd=ROOT, check=True)
    return lit


def render(model, out, cameras, size="1280x720", seconds=0, name=None):
    env = dict(os.environ)
    studio = "~/.var/app/org.vinegarhq.Vinegar/data/vinegar/versions/*/content"
    env.setdefault("ROR_ROBLOX_CONTENT", sorted(glob.glob(os.path.expanduser(studio)))[-1])
    with open(os.path.join(ROOT, ".env")) as handle:
        for line in handle:
            if line.startswith("ROBLOX_OPEN_CLOUD_KEY="):
                env["ROBLOX_ASSET_DELIVERY_API_KEY"] = line.split("=", 1)[1].strip().strip('"')
    # --no-service: the warm service was started without the key, and every group asset then answers 401.
    run = subprocess.run(
        ["ror", "render", model, "--out", out, "--camera", json.dumps(cameras), "--size", size, "--no-service",
         "--lighting-from", lighting(name), "--materials-from", MATERIALS, "--time", str(seconds),
         "--set", "Lighting.DepthOfField.Enabled=false"],
        env=env, capture_output=True, text=True)
    if run.returncode:
        raise SystemExit((run.stdout + run.stderr)[-1500:])
    return [os.path.join(out, f"camera{i + 1}.png") for i in range(len(cameras))]


def main(argv):
    if len(argv) not in (2, 3):
        raise SystemExit(__doc__)
    # --time 4: whatever scrolls or emits has begun.
    views = render(argv[0], argv[1], json.loads(argv[2]) if len(argv) == 3 else CAMERAS, seconds=4,
                   name=os.environ.get("MAP"))
    sheet = os.path.join(argv[1], "sheet.png")
    subprocess.run(["montage", *views, "-tile", "2x", "-geometry", "960x540+4+4", sheet], check=True)
    print(sheet)


if __name__ == "__main__":
    main(sys.argv[1:])
