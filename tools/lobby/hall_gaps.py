"""The PLAY hall's gaps onto space, closed (Maps.md section 15), from the repo's root:

    python3 tools/lobby/hall_gaps.py plan <dump.json> <out dir>     <out>/preview.json (for preview.py render), hall_gaps.luau
    python3 tools/lobby/hall_gaps.py push <out dir>                 into the Lobby's Studio, in Edit; then save the place

Every extent is absolute and what it makes is replaced, so it can run again. Run it after any drop_bays.py build, whose
stretch is what opened the ceiling: it moved a short piece by its middle and kept its width, so ceiling pieces that
touched stood up to 2.5 studs apart.

  1. CEILING: each short piece's two edges, as they were before the stretch, are put through it, so what touched does.
  2. CORNERS: the side walls stop 0.61 short of the end wall's face: a studded piece in each corner, flush with them.
  3. BACKINGS: the walls' two lower blocks, and the ceiling's middle slats, meet on bevelled edges with up to 0.04 open
     between: a strip or a plate inside, behind each."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from drop_bays import END, MOUTH, ROUND_6

HALL = ["Lobby", "Map", "Buildings", "PLAY", "Building"]
GROW = ROUND_6["GROW"]
# x before the stretch, from the old lobby's map (Assets/models/Maps/OldLobbyMap.rbxm).
CEILING = {
    "Cube.003": ((-305.6581, -303.1540), (-205.9416, -203.4375)),
    "Cube.004": ((-271.3416, -268.8375), (-240.2581, -237.7540)),
    "Cube.009": ((-256.1912, -254.5478), (-254.5477, -252.9042)),
    "Cube.010": ((-268.8377, -261.9138), (-247.1818, -240.2578)),
    "Cube.011": ((-261.9138, -256.1912), (-252.9043, -247.1818)),
    "Cube.012": ((-319.9478, -311.5746), (-197.5210, -189.1477)),
    "Cube.013": ((-321.2578, -310.2645), (-198.8310, -187.8377)),
    "Cube.014": ((-312.8841, -310.9588), (-198.1367, -196.2114)),
    "Cube.015": ((-311.5746, -309.5913), (-199.5042, -197.5210)),
    "Cube.016": ((-309.5913, -305.9003), (-203.1953, -199.5042)),
    "Cube.017": ((-311.1787, -310.0796), (-199.0160, -197.9168)),
    "Cube.018": ((-311.2818, -309.9765), (-199.1191, -197.8137)),
}
# An edge this near the end wall lay against its pieces, which were moved back whole.
AT_WALL = END + 1.5
# A piece stands this near to where it is going (the two Cube.009 are 2.3 apart).
NEAR = 1.0

SIDE_END, WALL_FACE = -362.1516, -362.7612
CORNER_LONG = SIDE_END - WALL_FACE + 0.04
WALL_GREY, WALL_BOTTOM, WALL_TOP = [91, 93, 105], 8.9, 74.501
STUD = "rbxassetid://7447638591"
# name, low, high, and a corner's one face in sight with its studs carrying on from the side wall's (its tiles count
# from its left edge: at the south corner that is this piece's own far edge).
MADE = [
    ("CornerNorth", (WALL_FACE - 0.04, WALL_BOTTOM, 56.3428), (SIDE_END, WALL_TOP, 57.0), ("Front", 0.0)),
    ("CornerSouth", (WALL_FACE - 0.04, WALL_BOTTOM, -83.0), (SIDE_END, WALL_TOP, -82.3419), ("Back", 2 - CORNER_LONG)),
    ("BackingEnd", (-363.0, 16.1, -46.1), (-362.6, 16.85, 20.1), None),
    ("BackingNorth", (-319.1, 16.1, 56.2), (-237.2, 16.85, 56.6), None),
    ("BackingSouth", (-319.1, 16.1, -82.6), (-237.2, 16.85, -82.2), None),
    ("BackingCeilingFar", (-291.5, 74.25, -46.2), (-278.7, 74.6, 20.2), None),
    ("BackingCeilingNear", (-278.7, 74.25, -42.2), (-265.9, 74.6, 16.2), None),
]


def stretched(x):
    if x >= MOUTH:
        return x
    if x <= AT_WALL:
        return x - GROW
    return MOUTH + (x - MOUTH) * (1 + GROW / (MOUTH - END))


def targets():
    return [(name, stretched(low), stretched(high)) for name, pairs in CEILING.items() for low, high in pairs]


def preview(source, out):
    data = json.load(open(source))
    entries = data["list"]

    def path(entry):
        found = [entry["n"]]
        while entry["p"]:
            entry = entries[entry["p"] - 1]
            found.append(entry["n"])
        return found[::-1]

    ceiling = [e for e in entries if "cf" in e and path(e)[:6] == HALL + ["ceiling"]]
    for name, low, high in targets():
        middle = (low + high) / 2
        near = [e for e in ceiling if e["n"] == name and abs(e["cf"][0] - middle) < NEAR]
        if len(near) != 1:
            raise SystemExit(f"{len(near)} pieces answer to {name} at x {middle:.2f}")
        entry = near[0]
        axis = next(k for k in range(3) if abs(entry["cf"][3 + k]) > 0.999)
        print(f"{name} x {entry['cf'][0]:.2f} wide {entry['s'][axis]:.2f} -> {low:.2f}..{high:.2f} wide {high - low:.2f}")
        entry["cf"][0] = middle
        entry["s"][axis] = high - low
        entry["Size"] = list(entry["s"])
    building = next(i + 1 for i, e in enumerate(entries) if path(e) == HALL)
    entries.append(dict(n="Closers", c="Model", p=building))
    closers = len(entries)
    for name, low, high, face in MADE:
        entries.append(dict(
            n=name, c="Part", p=closers, cf=[(a + b) / 2 for a, b in zip(low, high)] + [1, 0, 0, 0, 1, 0, 0, 0, 1],
            s=[b - a for a, b in zip(low, high)], Color=[c / 255 for c in WALL_GREY], Material="SmoothPlastic",
            Anchored=True, Transparency=0,
        ))
        if face:
            entries.append(dict(
                n="Stud", c="Texture", p=len(entries), Face=face[0], Texture=STUD, StudsPerTileU=2, StudsPerTileV=2,
                OffsetStudsU=face[1], OffsetStudsV=0, Transparency=0,
            ))
    json.dump(data, open(os.path.join(out, "preview.json"), "w"))


def luau():
    vector = lambda v: "Vector3.new(%s)" % ", ".join(f"{x:.4f}" for x in v)
    rows = ",\n".join(f'\t{{ "{name}", {low:.4f}, {high:.4f} }}' for name, low, high in targets())
    made = ",\n".join(
        f'\t{{ "{name}", {vector(low)}, {vector(high)}, {f"Enum.NormalId.{face[0]}, {face[1]:.4f}" if face else "nil, 0"} }}'
        for name, low, high, face in MADE
    )
    return f"""local building = workspace.Lobby.Map.Buildings.PLAY.Building
local found = {{}}
for _, want in {{
{rows}
}} do
	local middle, near = (want[2] + want[3]) / 2, {{}}
	for _, part in building.ceiling:GetDescendants() do
		if part:IsA("BasePart") and part.Name == want[1] and math.abs(part.Position.X - middle) < {NEAR} then
			table.insert(near, part)
		end
	end
	if #near ~= 1 then return `nothing changed: {{#near}} pieces answer to {{want[1]}} at x {{middle}}` end
	table.insert(found, {{ part = near[1], middle = middle, wide = want[3] - want[2] }})
end
-- Every piece is found before any is changed.
local history = game:GetService("ChangeHistoryService")
local recording = history:TryBeginRecording("Close the PLAY hall's gaps")
for _, piece in found do
	local part, cf, size = piece.part, piece.part.CFrame, piece.part.Size
	if math.abs(cf.RightVector.X) > 0.999 then
		part.Size = Vector3.new(piece.wide, size.Y, size.Z)
	elseif math.abs(cf.UpVector.X) > 0.999 then
		part.Size = Vector3.new(size.X, piece.wide, size.Z)
	else
		part.Size = Vector3.new(size.X, size.Y, piece.wide)
	end
	part.CFrame = cf + Vector3.xAxis * (piece.middle - cf.X)
end
local old = building:FindFirstChild("Closers")
if old then old:Destroy() end
local closers = Instance.new("Model")
closers.Name = "Closers"
for _, want in {{
{made}
}} do
	local part = Instance.new("Part")
	part.Name = want[1]
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB({", ".join(map(str, WALL_GREY))})
	part.Size = want[3] - want[2]
	part.CFrame = CFrame.new((want[2] + want[3]) / 2)
	if want[4] then
		local stud = Instance.new("Texture")
		stud.Name = "Stud"
		stud.Texture = "{STUD}"
		stud.StudsPerTileU, stud.StudsPerTileV = 2, 2
		stud.OffsetStudsU = want[5]
		stud.Face = want[4]
		stud.Parent = part
	end
	part.Parent = closers
end
closers.Parent = building
if recording then history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit) end
return `{{#found}} ceiling pieces set, {{#closers:GetChildren()}} made`
"""


def main(argv):
    if len(argv) == 3 and argv[0] == "plan":
        os.makedirs(argv[2], exist_ok=True)
        preview(argv[1], argv[2])
        open(os.path.join(argv[2], "hall_gaps.luau"), "w").write(luau())
    elif len(argv) == 2 and argv[0] == "push":
        from studio_mcp import PLACES, Studio

        studio = Studio(PLACES["lobby"])
        if studio.mode() != "Edit":
            raise SystemExit("stop the playtest first: an edit made during one is lost")
        print(studio.luau(open(os.path.join(argv[1], "hall_gaps.luau")).read()))
        studio.close()
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
