"""The banner flags the black market's rock takes the place of, from the repo's root:

    uv run --with DracoPy --with numpy python tools/lobby/black_market_flags.py cut      decode, report, write the halves
    uv run --with DracoPy --with numpy python tools/lobby/black_market_flags.py upload   the halves not yet uploaded
    uv run --with DracoPy --with numpy python tools/lobby/black_market_flags.py push [lobby|afk]   into Studio, in Edit
    uv run --with DracoPy --with numpy python tools/lobby/black_market_flags.py all [lobby|afk]    the three in turn

Two buildings of the lobby's map (LEADERBOARDS and the Range's front) each hang two flags from ONE pair of meshes: a
dark border (117421828203238) and a blue cloth (83302692596957), each mesh two islands, a flag at each end of its
local Z. A MeshPart cannot be cut in the engine and these two belong to the map's builder, so no EditableMesh of them
loads. So:

  cut     reads the two mesh files (research/LobbyAssets/<id>, Roblox mesh 7.00: a Draco blob), splits each into its
          local +Z and local -Z island, keeping every vertex's normal, UV and colour and every triangle's winding, and
          writes each half as an OBJ (to look at) and a GLB (what is uploaded) in Assets/models/Lobby/BlackMarket/flags.
  upload  uploads each GLB once as a Model owned by the group (Open Cloud, ROBLOX_OPEN_CLOUD_KEY in .env) and keeps
          the ids in that folder's asset_ids.json. An upload is permanent: a half already listed is never sent again.
  push    for each building, stands a MeshPart of the kept half exactly where that flag was (same name, look,
          collisions and Stud textures), then moves the original pair and the two `Arrows` parts of the removed flag
          to ServerStorage.Retired, renamed BlackMarketCleared<Building><Name>. Nothing is destroyed. It checks
          before it changes anything: the new mesh's vertices read back against the cut ones (so a mirrored or
          turned import stops it), and the kept flag's world bounds before and after within 0.03 studs. A building
          whose originals are already gone is left alone, so a second run does nothing.

Which flag goes: LEADERBOARDS loses its east one (local +Z, world x > -40), the Range its south one (local -Z, world
z < -40). The place is not saved here: save it once the market is built."""
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCES = os.path.join(ROOT, "research", "LobbyAssets")
OUT = os.path.join(ROOT, "Assets", "models", "Lobby", "BlackMarket", "flags")
IDS = os.path.join(OUT, "asset_ids.json")
MESHES = {"border": 117421828203238, "cloth": 83302692596957}
PART_NAMES = {"border": "Plane.001", "cloth": "Plane.002"}
# keep: the local Z end that stays. arrows: the world axis the flags are spread along, and the side that goes.
TARGETS = [
    {
        "label": "Leaderboards", "folder": ["Map", "Buildings", "LEADERBOARDS", "Building", "flags"], "keep": "minus",
        "arrowsAxis": "X", "arrowsSide": 1, "arrowsAt": -40,
    },
    {
        "label": "Range", "folder": ["Map", "Range", "Front", "Flags"], "keep": "plus",
        "arrowsAxis": "Z", "arrowsSide": -1, "arrowsAt": -40,
    },
]
TOLERANCE = 0.03


def decode(asset_id):
    import DracoPy
    import numpy

    with open(os.path.join(SOURCES, str(asset_id)), "rb") as handle:
        data = handle.read()
    if data[:13] != b"version 7.00\n" or data[13:21] != b"COREMESH":
        raise SystemExit(f"{asset_id}: not a version 7.00 mesh with a COREMESH chunk first")
    (length,) = struct.unpack_from("<I", data, 29)
    mesh = DracoPy.decode(data[33:33 + length])
    attributes = {entry["unique_id"]: numpy.array(entry["data"]) for entry in mesh.attributes}
    return {
        "positions": numpy.array(mesh.points, dtype=numpy.float32).reshape(-1, 3),
        "faces": numpy.array(mesh.faces, dtype=numpy.uint32).reshape(-1, 3),
        "normals": attributes[1].astype(numpy.float32),
        "uvs": attributes[2].astype(numpy.float32),
        "colors": attributes[4].astype(numpy.uint8),
    }


def islands(mesh):
    """Connected pieces, joined through vertices at one place (the file splits a vertex per normal and UV)."""
    import numpy

    positions, faces = mesh["positions"], mesh["faces"]
    _, welded = numpy.unique(numpy.round(positions, 4), axis=0, return_inverse=True)
    welded = welded.reshape(-1)
    parent = list(range(int(welded.max()) + 1))

    def find(index):
        while parent[index] != index:
            parent[index] = parent[parent[index]]
            index = parent[index]
        return index

    for a, b, c in welded[faces]:
        parent[find(int(a))] = find(int(b))
        parent[find(int(c))] = find(int(b))
    roots = numpy.array([find(int(w)) for w in welded])
    return [numpy.nonzero(roots == root)[0] for root in sorted(set(roots.tolist()))]


def halves(mesh):
    """{"plus", "minus"}: the vertices and triangles wholly on each side of local Z = 0, re-indexed, order kept."""
    import numpy

    positions, faces = mesh["positions"], mesh["faces"]
    out = {}
    for name, sign in (("plus", 1), ("minus", -1)):
        used = numpy.nonzero(positions[:, 2] * sign > 0)[0]
        remap = numpy.full(len(positions), -1, dtype=numpy.int64)
        remap[used] = numpy.arange(len(used))
        kept = faces[numpy.all(remap[faces] >= 0, axis=1)]
        half = {key: mesh[key][used] for key in ("positions", "normals", "uvs", "colors")}
        half["faces"] = remap[kept].astype(numpy.uint32)
        out[name] = half
    if len(out["plus"]["faces"]) + len(out["minus"]["faces"]) != len(faces):
        raise SystemExit("a triangle crosses local Z = 0: the mesh is not two flags")
    return out


def bounds(positions):
    low, high = positions.min(axis=0), positions.max(axis=0)
    return [round(float(v), 4) for v in low], [round(float(v), 4) for v in high]


def write_obj(path, half, name):
    lines = [f"# {name}: cut by tools/lobby/black_market_flags.py, v flipped back for OBJ", f"o {name}"]
    lines += [f"v {x:.6f} {y:.6f} {z:.6f}" for x, y, z in half["positions"].tolist()]
    lines += [f"vt {u:.6f} {1 - v:.6f}" for u, v in half["uvs"].tolist()]
    lines += [f"vn {x:.6f} {y:.6f} {z:.6f}" for x, y, z in half["normals"].tolist()]
    lines += ["f " + " ".join(f"{i + 1}/{i + 1}/{i + 1}" for i in face) for face in half["faces"].tolist()]
    with open(path, "w") as handle:
        handle.write("\n".join(lines) + "\n")


def write_glb(path, half, name, double_sided):
    """One mesh at the scene's root. glTF's UV runs as Roblox's does. Roblox's importer turns a glTF half a turn
    about Y (measured: x and z both came in negated), so the file is written turned the other way first."""
    import numpy

    turn = numpy.array([-1, 1, -1], dtype=numpy.float32)
    indices = half["faces"].astype(numpy.uint16).reshape(-1)
    positions = half["positions"] * turn
    chunks = [
        (positions.astype("<f4"), 34962, "VEC3", 5126, False),
        ((half["normals"] * turn).astype("<f4"), 34962, "VEC3", 5126, False),
        (half["uvs"].astype("<f4"), 34962, "VEC2", 5126, False),
        (half["colors"].astype("u1"), 34962, "VEC4", 5121, True),
        (indices.astype("<u2"), 34963, "SCALAR", 5123, False),
    ]
    blob, views, accessors = b"", [], []
    for array, target, kind, component, normalized in chunks:
        raw = array.tobytes()
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), "target": target})
        accessor = {"bufferView": len(views) - 1, "componentType": component, "count": len(array), "type": kind}
        if normalized:
            accessor["normalized"] = True
        accessors.append(accessor)
        blob += raw + b"\0" * (-len(raw) % 4)
    low, high = positions.min(axis=0), positions.max(axis=0)
    accessors[0]["min"], accessors[0]["max"] = [float(v) for v in low], [float(v) for v in high]
    document = {
        "asset": {"version": "2.0", "generator": "black_market_flags.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": name}],
        "materials": [{
            "name": name, "doubleSided": double_sided,
            "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1},
        }],
        "meshes": [{"name": name, "primitives": [{
            "attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "COLOR_0": 3}, "indices": 4, "material": 0,
        }]}],
        "buffers": [{"byteLength": len(blob)}], "bufferViews": views, "accessors": accessors,
    }
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as handle:
        handle.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(text) + 8 + len(blob)))
        handle.write(struct.pack("<I4s", len(text), b"JSON") + text)
        handle.write(struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def cut(quiet=False):
    """Writes the four halves and returns {"border_plus": {"low", "high", "vertices"}, ...}."""
    os.makedirs(OUT, exist_ok=True)
    say = (lambda *_: None) if quiet else print
    cut_halves = {}
    for kind, asset_id in MESHES.items():
        mesh = decode(asset_id)
        low, high = bounds(mesh["positions"])
        say(f"{kind} {asset_id}: {len(mesh['positions'])} vertices, {len(mesh['faces'])} triangles, {low} .. {high}")
        for index, island in enumerate(islands(mesh)):
            island_low, island_high = bounds(mesh["positions"][island])
            say(f"  island {index + 1}: {len(island)} vertices, {island_low} .. {island_high}")
        for side, half in halves(mesh).items():
            name = f"{kind}_{side}"
            write_obj(os.path.join(OUT, name + ".obj"), half, name)
            write_glb(os.path.join(OUT, name + ".glb"), half, name, kind == "cloth")
            half_low, half_high = bounds(half["positions"])
            say(f"  {name}: {len(half['positions'])} vertices, {len(half['faces'])} triangles, {half_low} .. {half_high}")
            cut_halves[name] = {"low": half_low, "high": half_high, "vertices": half["positions"].tolist()}
    return cut_halves


def read_ids():
    if not os.path.exists(IDS):
        return {}
    with open(IDS) as handle:
        return json.load(handle)


def upload():
    from studio_mcp import upload_asset

    ids = read_ids()
    for kind in MESHES:
        for side in ("plus", "minus"):
            name = f"{kind}_{side}"
            if name in ids:
                print(f"{name}: already {ids[name]}")
                continue
            path = os.path.join(OUT, name + ".glb")
            if not os.path.exists(path):
                raise SystemExit(f"{path} is missing: run cut first")
            made = upload_asset(path, "Model", f"LobbyFlag_{name}", f"Half of lobby flag mesh {MESHES[kind]}")
            ids[name] = int(made["assetId"])
            with open(IDS, "w") as handle:
                json.dump(ids, handle, indent=2)
            print(f"{name}: uploaded as {ids[name]}")
    return ids


PUSH = r"""
local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local targets = HttpService:JSONDecode(%s)
local TOLERANCE = %s
local PREFIX = "BlackMarketCleared"
local AXES = { "X", "Y", "Z" }

local lobby = workspace:FindFirstChild("Lobby")
if not lobby then return { error = "no Workspace.Lobby in this place" } end
local retired = ServerStorage:FindFirstChild("Retired")
if not retired then
	retired = Instance.new("Folder")
	retired.Name = "Retired"
	retired.Parent = ServerStorage
end

local function v3(list) return Vector3.new(list[1], list[2], list[3]) end

local function grow(low, high, point)
	return low:Min(point), high:Max(point)
end

-- The world box of a local box under a CFrame: all eight corners.
local function worldBox(cframe, low, high)
	local outLow, outHigh = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, x in { low.X, high.X } do
		for _, y in { low.Y, high.Y } do
			for _, z in { low.Z, high.Z } do
				outLow, outHigh = grow(outLow, outHigh, cframe:PointToWorldSpace(Vector3.new(x, y, z)))
			end
		end
	end
	return outLow, outHigh
end

-- A new MeshPart of one uploaded half, checked against the cut vertices, standing where `original` has that flag.
local function build(original, piece)
	local model = InsertService:LoadAsset(piece.model)
	local loaded = model:FindFirstChildWhichIsA("MeshPart", true)
	if not loaded then
		model:Destroy()
		error("asset " .. piece.model .. " holds no MeshPart")
	end
	local meshId = loaded.MeshId
	model:Destroy()

	local part = AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
		CollisionFidelity = original.CollisionFidelity,
		RenderFidelity = original.RenderFidelity,
	})
	local low, high = v3(piece.low), v3(piece.high)
	local centre, extent = (low + high) / 2, high - low
	local meshSize = part.MeshSize
	local factor = meshSize.Z / extent.Z
	for _, axis in AXES do
		if math.abs(meshSize[axis] / factor - extent[axis]) > 0.01 then
			error(string.format("%%s came in turned or stretched: MeshSize %%s against the cut's %%s", piece.name, tostring(meshSize), tostring(extent)))
		end
	end

	-- Read the upload back: every cut vertex must be in it, about the box's middle, or it came in mirrored.
	local editable = AssetService:CreateEditableMeshAsync(Content.fromUri(meshId))
	local read = {}
	for _, id in editable:GetVertices() do
		table.insert(read, editable:GetPosition(id) / factor)
	end
	editable:Destroy()
	local worst = 0
	for _, list in piece.vertices do
		local want = v3(list) - centre
		local nearest = math.huge
		for _, have in read do
			nearest = math.min(nearest, (have - want).Magnitude)
		end
		worst = math.max(worst, nearest)
	end
	if worst > 0.01 then
		error(string.format("%%s came in mirrored or changed: a cut vertex is %%.4f from any uploaded one", piece.name, worst))
	end

	local ratio = original.Size / original.MeshSize
	part.Size = extent * ratio
	part.CFrame = original.CFrame * CFrame.new(centre * ratio)

	-- The kept flag's world box: from the original's own CFrame and the cut, then from the new part's read vertices.
	local beforeLow, beforeHigh = worldBox(original.CFrame, low * ratio, high * ratio)
	local afterLow, afterHigh = Vector3.one * math.huge, Vector3.one * -math.huge
	local scale = part.Size / (meshSize / factor)
	for _, have in read do
		afterLow, afterHigh = grow(afterLow, afterHigh, part.CFrame:PointToWorldSpace(have * scale))
	end
	local apart = 0
	for _, axis in AXES do
		apart = math.max(apart, math.abs(beforeLow[axis] - afterLow[axis]), math.abs(beforeHigh[axis] - afterHigh[axis]))
	end
	if apart > TOLERANCE then
		error(string.format("%%s would stand %%.4f studs off where the flag was", piece.name, apart))
	end

	part.Name = original.Name
	part.Color = original.Color
	part.Material = original.Material
	part.MaterialVariant = original.MaterialVariant
	part.Anchored = original.Anchored
	part.CanCollide = original.CanCollide
	part.CanQuery = original.CanQuery
	part.CanTouch = original.CanTouch
	part.CastShadow = original.CastShadow
	part.Reflectance = original.Reflectance
	part.Transparency = original.Transparency
	part.Massless = original.Massless
	part.Locked = original.Locked
	part.CollisionGroup = original.CollisionGroup
	part.DoubleSided = original.DoubleSided
	part.TextureID = original.TextureID
	for _, child in original:GetChildren() do
		child:Clone().Parent = part
	end

	local function list(v) return { math.round(v.X * 1000) / 1000, math.round(v.Y * 1000) / 1000, math.round(v.Z * 1000) / 1000 } end
	return part, {
		name = piece.name, meshId = meshId, worstVertex = worst, boundsApart = apart,
		before = { list(beforeLow), list(beforeHigh) }, after = { list(afterLow), list(afterHigh) },
		size = list(part.Size), meshSize = list(meshSize), factor = factor,
	}
end

local report = {}
for _, target in targets do
	local folder = lobby
	for _, name in target.folder do
		folder = folder and folder:FindFirstChild(name)
	end
	if not folder then return { error = "missing " .. table.concat(target.folder, "."), report = report } end

	local originals = {}
	for _, piece in target.pieces do
		for _, child in folder:GetChildren() do
			if child:IsA("MeshPart") and child.Name == piece.part and child.MeshId == "rbxassetid://" .. piece.original then
				originals[piece] = child
			end
		end
	end
	local arrows = {}
	for _, child in folder:GetChildren() do
		if child.Name == "Arrows" and child:IsA("BasePart") and (child.Position[target.arrowsAxis] - target.arrowsAt) * target.arrowsSide > 0 then
			table.insert(arrows, child)
		end
	end

	local found = 0
	for _ in originals do found += 1 end
	if found == 0 then
		table.insert(report, { label = target.label, skipped = "its original meshes are already gone" })
		continue
	end
	if found ~= #target.pieces then
		return { error = target.label .. ": only " .. found .. " of its original meshes found: nothing changed there", report = report }
	end

	-- Every new part is made and checked before anything in the place moves.
	local made, pieces = {}, {}
	local ok, problem = pcall(function()
		for _, piece in target.pieces do
			local part, numbers = build(originals[piece], piece)
			made[piece] = part
			table.insert(pieces, numbers)
		end
	end)
	if not ok then
		for _, part in made do part:Destroy() end
		return { error = target.label .. ": " .. tostring(problem), report = report }
	end

	for _, piece in target.pieces do
		local original = originals[piece]
		made[piece].Parent = folder
		original.Name = PREFIX .. target.label .. original.Name
		original.Parent = retired
	end
	for _, part in arrows do
		part.Name = PREFIX .. target.label .. part.Name
		part.Parent = retired
	end
	table.insert(report, { label = target.label, pieces = pieces, arrows = #arrows })
end
ChangeHistoryService:SetWaypoint("Black market: flags cleared")

return { report = report }
"""


def push(place):
    from studio_mcp import PLACES, Studio, lua_string

    ids, cut_halves = read_ids(), cut(quiet=True)
    targets = []
    for target in TARGETS:
        pieces = []
        for kind, original in MESHES.items():
            name = f"{kind}_{target['keep']}"
            if name not in ids:
                raise SystemExit(f"{name} has no asset id: run upload first")
            pieces.append({"name": name, "part": PART_NAMES[kind], "original": str(original), "model": ids[name], **cut_halves[name]})
        targets.append({**target, "pieces": pieces})
    studio = Studio(PLACES[place])
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running: stop it first")
    result = studio.luau(PUSH % (lua_string(json.dumps(targets)), TOLERANCE))
    studio.close()
    for entry in result.get("report") or []:
        if entry.get("skipped"):
            print(f"{entry['label']}: nothing to do, {entry['skipped']}")
            continue
        print(f"{entry['label']}: {len(entry['pieces'])} meshes replaced, {entry['arrows']} Arrows retired")
        for piece in entry["pieces"]:
            print(f"  {piece['name']} {piece['meshId']}: size {piece['size']}, world {piece['before']} before, "
                  f"{piece['after']} after ({piece['boundsApart']:.4f} apart, worst vertex {piece['worstVertex']:.4f})")
    if result.get("error"):
        raise SystemExit(result["error"])
    print("not saved: save the place when the market is built")


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    place = sys.argv[2] if len(sys.argv) > 2 else "lobby"
    if command == "cut":
        cut()
    elif command == "upload":
        upload()
    elif command == "push":
        push(place)
    elif command == "all":
        cut()
        upload()
        push(place)
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
