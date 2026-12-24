"""Puts a map its builder sent into the Game place's ServerStorage.Maps, through Studio's MCP.

    python3 tools/maps/import.py <sent.rbxl> <Map>      # FossilDig: a line of tools/maps/build.luau's MAPS
    python3 tools/maps/import.py <sent.rbxl> <Map> --backup    # as its builder sent it, beside it as <Map>Backup

build.luau makes the model (its Blockers, Caps, Backdrop and spawn worked out from the floor); this replaces the map of
that name, and the MaterialVariants it is drawn with, in the Game place open in Studio. Edit mode; save the place after."""
import base64
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from studio_copy import BASE64, SLICE
from studio_mcp import PLACES, Studio


def main(argv):
    if "--backup" in argv:
        os.environ["SENT"] = "1"
        argv = [a for a in argv if a != "--backup"]
    if len(argv) != 2:
        raise SystemExit(__doc__)
    sent, name = os.path.abspath(argv[0]), argv[1]
    with tempfile.TemporaryDirectory() as folder:
        out = os.path.join(folder, "map.rbxm")
        made = subprocess.run(["lune", "run", "tools/maps/build.luau", ROOT, sent, out, name], cwd=ROOT, text=True,
                              stdout=subprocess.PIPE)
        print(made.stdout.strip())
        if made.returncode:
            raise SystemExit("the build failed")
        if "PLACE SHUT" in made.stdout:
            raise SystemExit("something lands where nobody can walk: run tools/maps/check.py")
        if "SHUT to players" in made.stdout:
            raise SystemExit("an invisible wall shuts floor to players: run tools/maps/check.py")
        with open(out, "rb") as handle:
            data = handle.read()

    studio = Studio(PLACES["game"])
    if studio.mode() != "Edit":
        raise SystemExit("the Game place's Studio must be in Edit")
    studio.luau(f"shared.__mapImport = buffer.create({len(data)})\nreturn true")
    for offset in range(0, len(data), SLICE):
        text = base64.b64encode(data[offset:offset + SLICE]).decode()
        studio.luau(BASE64 + f'\ndecodeInto("{text}", shared.__mapImport, {offset})\nreturn true')
    print(studio.luau(f"""
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__mapImport)
shared.__mapImport = nil
local maps = game:GetService("ServerStorage").Maps
local materials = game:GetService("MaterialService")
local said = {{}}
for _, root in made do
	if root:IsA("Model") then
		local old = maps:FindFirstChild(root.Name)
		if old then old:Destroy() end
		root.Parent = maps
		table.insert(said, `{{root:GetFullName()}}: {{#root:GetDescendants()}} instances`)
	else
		for _, variant in root:GetChildren() do
			local old = materials:FindFirstChild(variant.Name)
			if old then old:Destroy() end
			variant.Parent = materials
			table.insert(said, `MaterialService.{{variant.Name}}`)
		end
	end
end
return table.concat(said, "\\n")"""))
    studio.close()


if __name__ == "__main__":
    main(sys.argv[1:])
