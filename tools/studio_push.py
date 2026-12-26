"""Puts a project's script trees into a place's Studio when Rojo cannot (no `rojo serve` running, a new place).

Reads the tree from `rojo sourcemap`, builds each root asked for (Folders and scripts with their sources, and
whether a script is off) in a staging Folder in ServerStorage a slice at a time, then swaps each in for the instance
of its name. The names and classes are Rojo's own, so once the plugin connects it pairs them and syncs on as if it had
made them. Never run it while Rojo is connected to that Studio (it would make a second copy), and only in Edit mode.
From the repo root:

    python3 tools/studio_push.py afk.project.json afk ServerScriptService.Server StarterPlayer.StarterPlayerScripts.Client

With no roots it pushes every script tree but Packages and PlayerModule (Wally's and Roblox's, which change rarely)."""
import json
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio_mcp import PLACES, ROOT, Studio, lua_string

# Sources a call carries: execute_luau's code is one string, and Studio stalls on a huge one.
SLICE_BYTES = 350_000
SKIPPED = {
    "ReplicatedStorage.Packages",
    "StarterPlayer.StarterPlayerScripts.PlayerModule",
    # A disabled script the project sets properties on, which this does not write.
    "StarterPlayer.StarterPlayerScripts.RbxCharacterSounds",
}
STAGE = "__StudioPush"
# A string property holds under 200,000 characters; a longer source goes in through the script editor.
SOURCE_PROPERTY_MAX = 190_000


def sourcemap(project):
    with tempfile.NamedTemporaryFile(suffix=".json", delete=False) as handle:
        path = handle.name
    subprocess.run(["rojo", "sourcemap", project, "-o", path], cwd=ROOT, check=True, capture_output=True)
    with open(path) as handle:
        tree = json.load(handle)
    os.unlink(path)
    return tree


def roots_of(tree):
    """Every script tree two levels down (a service's child), dotted."""
    for service in tree.get("children", []):
        for child in service.get("children", []):
            if child["className"] in ("StarterPlayerScripts",):
                for grandchild in child.get("children", []):
                    yield f"{service['name']}.{child['name']}.{grandchild['name']}", grandchild
            else:
                yield f"{service['name']}.{child['name']}", child


def is_switched_off(node):
    """Whether a script's meta.json says `Enabled: false` (paintWorker's Worker, which its clones switch on)."""
    for meta in (f for f in node.get("filePaths", []) if f.endswith(".meta.json")):
        with open(os.path.join(ROOT, meta)) as handle:
            return json.load(handle).get("properties", {}).get("Enabled") is False
    return False


def flatten(node, path, out):
    files = [f for f in node.get("filePaths", []) if f.endswith((".luau", ".lua"))]
    source = None
    if files:
        with open(os.path.join(ROOT, files[0])) as handle:
            source = handle.read()
    out.append((path, node["className"], source, is_switched_off(node)))
    for child in node.get("children", []):
        flatten(child, path + [child["name"]], out)


def build_code(items):
    lines = [f'local stage = game:GetService("ServerStorage"):FindFirstChild("{STAGE}")', "local function at(path)",
             "\tlocal node = stage", "\tfor _, name in path do node = node:FindFirstChild(name) end", "\treturn node",
             "end"]
    for path, class_name, source, is_off in items:
        parent = json.dumps(path[:-1]).replace("[", "{").replace("]", "}")
        lines.append("do")
        lines.append(f'\tlocal made = Instance.new("{class_name}")')
        lines.append(f"\tmade.Name = {lua_string(path[-1])}")
        if source is not None and len(source) < SOURCE_PROPERTY_MAX:
            lines.append(f"\tmade.Source = {lua_string(source)}")
        if is_off:
            lines.append("\tmade.Enabled = false")
        lines.append(f"\tmade.Parent = at({parent})")
        if source is not None and len(source) >= SOURCE_PROPERTY_MAX:
            lines.append(f"\tlocal source = {lua_string(source)}")
            lines.append('\tgame:GetService("ScriptEditorService"):UpdateSourceAsync(made, function() return source end)')
        lines.append("end")
    lines.append("return true")
    return "\n".join(lines)


def main(argv):
    if len(argv) < 2:
        raise SystemExit(__doc__)
    project, place = argv[0], argv[1]
    wanted = argv[2:]
    tree = sourcemap(project)
    roots = {path: node for path, node in roots_of(tree) if node.get("filePaths") or node.get("children")}
    if wanted:
        missing = [w for w in wanted if w not in roots]
        if missing:
            raise SystemExit(f"not in {project}: {missing}")
        roots = {w: roots[w] for w in wanted}
    else:
        roots = {path: node for path, node in roots.items() if path not in SKIPPED}

    studio = Studio(PLACES.get(place.lower()) or int(place))
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running in that Studio: push in Edit")
    studio.luau(f'local old = game:GetService("ServerStorage"):FindFirstChild("{STAGE}")\nif old then old:Destroy() end\n'
                f'local stage = Instance.new("Folder")\nstage.Name = "{STAGE}"\n'
                'stage.Parent = game:GetService("ServerStorage")\nreturn true')

    for index, (dotted, node) in enumerate(roots.items()):
        items = []
        flatten(node, [str(index)], items)
        batch, size = [], 0
        for item in items:
            batch.append(item)
            size += len(item[2] or "") + 200
            if size >= SLICE_BYTES:
                studio.luau(build_code(batch))
                batch, size = [], 0
        if batch:
            studio.luau(build_code(batch))
        print(f"built {dotted}: {len(items)} instances")

    swaps = []
    for index, dotted in enumerate(roots):
        parts = dotted.split(".")
        swaps.append(f"swap({json.dumps(str(index))}, {json.dumps(parts[:-1]).replace('[', '{').replace(']', '}')}, "
                     f"{lua_string(parts[-1])})")
    studio.luau("\n".join([
        f'local stage = game:GetService("ServerStorage"):FindFirstChild("{STAGE}")',
        "local function swap(key, parentPath, name)",
        "\tlocal parent = game:GetService(parentPath[1])",
        "\tfor i = 2, #parentPath do parent = parent:FindFirstChild(parentPath[i]) end",
        "\tlocal made = stage:FindFirstChild(key)",
        "\tlocal old = parent:FindFirstChild(name)",
        "\tif old then old:Destroy() end",
        "\tmade.Name = name",
        "\tmade.Parent = parent",
        "end",
        *swaps,
        "stage:Destroy()",
        "return true",
    ]))
    print(f"swapped in {len(roots)} trees")
    studio.close()


if __name__ == "__main__":
    main(sys.argv[1:])
