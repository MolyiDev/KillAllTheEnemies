#!/usr/bin/env python3
"""A place file as it was published, with only the scripts named brought up to the disk's: an update that carries nobody
else's unfinished work. Publish it with tools/publish_test.py --files, then tools/publish_live.py --files.

    python3 tools/patch_place.py game <published.rbxl> <out.rbxl> [--base COMMIT] src/Game/Client/Utils/loanerFx.luau ...

A script the published place has as it is at COMMIT (HEAD if left out) takes the disk's whole. One that differs is merged by
line: what changed on the disk since COMMIT goes into the published text; lines both changed stop it, and nothing is written.
"""
import argparse
import pathlib
import subprocess
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import rbxl  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[1]
SHARED = {
    "src/Global/FirstShared": "ReplicatedFirst.GlobalFirstShared", "src/Global/Shared": "ReplicatedStorage.GlobalShared",
    "src/Global/Types": "ReplicatedStorage.Types", "src/Global/Data": "ReplicatedStorage.Data",
    "src/Global/Server": "ServerScriptService.GlobalServer", "src/Global/Client": "StarterPlayer.StarterPlayerScripts.GlobalClient",
}
OWN = {
    "FirstShared": "ReplicatedFirst.FirstShared", "Shared": "ReplicatedStorage.Shared",
    "Server": "ServerScriptService.Server", "Client": "StarterPlayer.StarterPlayerScripts.Client",
}


def path_in(place, file):
    """Where `file` stands in the place; None: the place has no such tree."""
    trees = {**SHARED, **{f"src/{'Game' if place == 'game' else 'Lobby'}/{one}": where for one, where in OWN.items()}}
    for tree, where in trees.items():
        if not file.startswith(tree + "/"):
            continue
        parts = file[len(tree) + 1:].removesuffix(".luau").removesuffix(".server").removesuffix(".client").split("/")
        if parts[-1] == "init":
            parts.pop()
        return ".".join([where, *parts])
    return None


def main():
    options = argparse.ArgumentParser()
    options.add_argument("place", choices=("lobby", "game", "afk"))
    options.add_argument("published", type=pathlib.Path)
    options.add_argument("out", type=pathlib.Path)
    options.add_argument("--base", default="HEAD")
    options.add_argument("files", nargs="+")
    chosen = options.parse_args()
    where = {file: path_in(chosen.place, file) for file in chosen.files}
    where = {file: path for file, path in where.items() if path}
    place = rbxl.Place(chosen.published.read_bytes())
    for file, path in where.items():
        shown, disk = place.source(path), (ROOT / file).read_text()
        if shown is None:
            sys.exit(f"{file}: the published place has no {path} (a new script is not added here), nothing was written")
        base = subprocess.run(["git", "show", f"{chosen.base}:{file}"], cwd=ROOT, capture_output=True, text=True).stdout
        if shown == base:
            place.set_source(path, disk)
            print(f"whole    {file}")
            continue
        with tempfile.TemporaryDirectory() as folder:
            texts = [pathlib.Path(folder, name) for name in ("published", "base", "disk")]
            for one, text in zip(texts, (shown, base, disk)):
                one.write_text(text)
            merged = subprocess.run(["git", "merge-file", "-p", *map(str, texts)], capture_output=True, text=True)
        if merged.returncode != 0:
            sys.exit(f"{file}: {merged.returncode} places changed on both sides, nothing was written")
        place.set_source(path, merged.stdout)
        print(f"merged   {file}")
    chosen.out.write_bytes(place.data())
    print(f"{chosen.out}: {chosen.out.stat().st_size:,} bytes")


if __name__ == "__main__":
    main()
