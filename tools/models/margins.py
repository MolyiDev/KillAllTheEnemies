#!/usr/bin/env python3
"""A margin of its own colour round every picture of a model's map, not one painted pixel changed, for any uploaded set (Models.md 136; the T-Rex's own is
Assets/models/Bosses/TRex/story/repad.py, whose way this is). Without one, the GPU reads past a face's edge into whatever lies beside it in the map.

    mend(meshes, maps) -> (new UV of each mesh, {name: new picture}, report)      meshes: [(V (n,3,3), UV (n,3,2) in pixels)], maps: {name: picture}, all laid out alike
    write_fbx(source, out, {geometry name: function of its corners' UV})          the same file with other UVs: bones, normals, names and weights as they were

    python3 tools/models/margins.py <model.bbmodel> [map.png ...]                the picture inside it, and every map named after it (its glow, its other colours), each on the same faces
    python3 tools/models/margins.py <model.fbx> <colour.png> [glow.png]          the check before ANY upload (Textures.md, "Bleeding edges"): exits 1 when a margin is short
    python3 tools/models/margins.py <model.fbx> <colour.png> [glow.png ...] --mend <folder> [--most 256]
                                                                                  the same model and all its maps with margins, written there (256: a gun that is painted)

Islands are packed again PAD pixels apart from each other's margins, each moved by whole pixels. Two that show the same pixels (a mirrored pair) go on sharing them."""
import array
import importlib
import sys
import types
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Assets/models/Bosses/TRex/story"))
import repad  # noqa: E402
import rexkit as K  # noqa: E402

PAD = 2
# Of a map's edges, the share that may lie beside another colour: seen in the game from about 5%; a tip or a slanted end is all that is left of a mended map.
MOST_BLEED = 2.0
FBX = Path("/usr/share/blender/5.3/scripts/addons_core/io_scene_fbx")


def fbx_modules():
    """Blender's own reader and writer of FBX files, without Blender."""
    if "io_fbx_plain" not in sys.modules:
        package = types.ModuleType("io_fbx_plain")
        package.__path__ = [str(FBX)]
        sys.modules["io_fbx_plain"] = package
    return importlib.import_module("io_fbx_plain.parse_fbx"), importlib.import_module("io_fbx_plain.encode_bin")


def layout(V, uv, W, H, most=1024):
    """The new UV in pixels, and for each pixel of the new map the old one it copies (-1: none). `most`: the longest its sides may be."""
    own = repad.islands(V, uv)
    parts = []
    for o in np.unique(own):
        k = np.nonzero(own == o)[0]
        lo = np.floor(uv[k].reshape(-1, 2).min(0) + 1e-3).astype(int)
        hi = np.ceil(uv[k].reshape(-1, 2).max(0) - 1e-3).astype(int)
        w, h = np.maximum(hi - lo, 1)
        m = repad.read(uv[k], lo[0], lo[1], w, h)
        parts.append([[k], lo[0], lo[1], m])
    # one that shows what a bigger one shows already rides on it
    parts.sort(key=lambda p: -int(p[3].sum()))
    taken, kept = np.full((H, W), -1), []
    for p in parts:
        k, x, y, m = p
        yy, xx = np.nonzero(m)
        there = taken[np.clip(yy + y, 0, H - 1), np.clip(xx + x, 0, W - 1)]
        on = np.bincount(there[there >= 0]).argmax() if (there >= 0).any() else -1
        if on >= 0 and (there == on).all():
            kept[on][0] += k
            continue
        taken[np.clip(yy + y, 0, H - 1), np.clip(xx + x, 0, W - 1)] = len(kept)
        kept.append(p)
    parts = []
    for k, x, y, m in kept:
        h, w = m.shape
        m = np.pad(m, PAD)
        yy, xx = np.mgrid[0:h + 2 * PAD, 0:w + 2 * PAD]
        src = np.where(m, np.clip(yy + y - PAD, 0, H - 1) * W + np.clip(xx + x - PAD, 0, W - 1), -1)
        for _ in range(PAD):
            m, src = repad.grown(m, src)
        parts.append((np.concatenate(k), x - PAD, y - PAD, m, src))
    parts.sort(key=lambda p: (-p[3].size, -p[3].shape[0]))
    ws, hs = (np.array([p[3].shape[a] for p in parts], np.int32) for a in (1, 0))
    masks = np.concatenate([p[3].ravel() for p in parts]).astype(np.uint8)
    at = np.r_[0, np.cumsum(ws.astype(np.int64) * hs)[:-1]].astype(np.int64)
    best, side = None, np.sqrt(masks.sum())
    widths = [w for w in (16, 24, 32, 48, 64, 96, 128, 160, 192, 256, 320, 384, 512, 640, 768, 1024) if w >= ws.max() and 0.6 * side <= w <= 2.2 * side]
    if most < 1024:
        widths = [w for w in range(16, most + 1, 16) if w >= ws.max()]
    for width in widths or [int(-(-ws.max() // 16) * 16)]:
        X, Y = np.zeros(len(parts), np.int32), np.zeros(len(parts), np.int32)
        tall = (K.LIB.pack(width, 4096, len(parts), *(K._p(a) for a in (ws, hs, masks, at, X, Y))) + 3) // 4 * 4
        if tall <= most and (best is None or width * tall < best[0]):
            best = (width * tall, width, tall, X, Y)
    assert best, f"does not fit {most} x {most} with its margins"
    _, w, t, X, Y = best
    index, new = np.full((t, w), -1), uv.copy()
    for (k, x, y, m, src), a, b in zip(parts, X, Y):
        index[b:b + m.shape[0], a:a + m.shape[1]][m] = src[m]
        new[k] += (a - x, b - y)
    return new, index, len(parts)


def mend(meshes, maps, most=1024):
    W, H = next(iter(maps.values())).size
    assert all(im.mode in ("RGB", "RGBA") for im in maps.values()), "convert the pictures first: a palette's numbers are not colours"
    counts = np.cumsum([0] + [len(uv) for _, uv in meshes])
    # apart in space, so that no two meshes are ever joined
    V = np.concatenate([v / max(np.abs(v).max(), 1e-9) * 40 + 200 * i for i, (v, _) in enumerate(meshes)]).astype(float)
    uv = np.concatenate([u for _, u in meshes]).astype(float)
    over = np.maximum(np.ceil(uv.reshape(-1, 2).max(0) - (W, H) - 0.05), 0).astype(int)
    assert uv.min() > -0.05 and over.max() < 8, "UVs far outside the map (it repeats)"
    if over.any():  # a face that runs on over the map's end reads its start: drawn on there
        w, h = over
        maps = {n: Image.fromarray(np.pad(np.asarray(im), ((0, h), (0, w)) + ((0, 0),) * (np.asarray(im).ndim - 2), "wrap")) for n, im in maps.items() if im.size == (W, H)}
        W, H = int(W + w), int(H + h)
    # a cap painted from one point of the map: on a pixel's line it shows either side of it, so it goes to the middle of its pixel
    points = np.ptp(uv, axis=1).max(1) < 1e-3
    uv[points] = np.floor(uv[points].mean(1, keepdims=True) + 1e-3) + 0.5
    new, index, count = layout(V, uv, W, H, most)
    h, w = index.shape
    now = {}
    dice = np.random.default_rng(3)
    b = dice.dirichlet((1, 1, 1), (len(uv), 200))
    p, q = np.einsum("nsk,nkc->nsc", b, uv).astype(int), np.einsum("nsk,nkc->nsc", b, new).astype(int)
    off = total = 0
    for name, im in maps.items():
        scale = im.size[0] / W
        assert im.size == (int(W * scale), int(H * scale)), (name, im.size, (W, H))
        a = np.asarray(im)
        if scale != 1:  # a glow map drawn at another size
            assert scale == int(scale), (name, scale)
            s = int(scale)
            big = np.repeat(np.repeat(index, s, 0), s, 1)
            yy, xx = np.mgrid[0:h * s, 0:w * s]
            wide = np.where(big >= 0, (big // W * s + yy % s) * W * s + big % W * s + xx % s, -1)
            now[name] = repad.moved(im, wide)
            continue
        now[name] = repad.moved(im, index)
        c = np.asarray(now[name])
        off_line = (np.abs(np.einsum("nsk,nkc->nsc", b, uv) % 1 - 0.5) < 0.4999).all(-1)  # a sample right on a pixel's line is either side's
        d = a[p[..., 1].clip(0, H - 1), p[..., 0].clip(0, W - 1)].astype(int) != c[q[..., 1], q[..., 0]].astype(int)
        off += int(((d.any(-1) if d.ndim == 3 else d) & off_line).sum())
        total += d.shape[0] * d.shape[1]
    split = [new[counts[i]:counts[i + 1]] for i in range(len(meshes))]
    return split, now, dict(was=(W, H), now=(w, h), islands=count, changed=off, samples=total, index=index)


def corners(geometry):
    """Of an FBX geometry: positions, vertex of each corner, UV of each corner (v down), the triangles (corners)."""
    c = {x.id: x for x in geometry.elems}
    if b"LayerElementUV" not in c or b"PolygonVertexIndex" not in c:
        return None
    P = np.array(c[b"Vertices"].props[0]).reshape(-1, 3)
    I = np.array(c[b"PolygonVertexIndex"].props[0])
    layer = {x.id: x for x in c[b"LayerElementUV"].elems}
    UV = np.array(layer[b"UV"].props[0]).reshape(-1, 2)
    J = np.array(layer[b"UVIndex"].props[0]) if b"UVIndex" in layer else np.arange(len(I))
    T, s = [], 0
    for e in np.nonzero(I < 0)[0]:
        T += [(s, k, k + 1) for k in range(s + 1, e)]
        s = e + 1
    return P, np.where(I < 0, -I - 1, I), UV[J] * (1, -1) + (0, 1), np.array(T).reshape(-1, 3)


def geometries(tree):
    for e in tree.elems:
        if e.id == b"Objects":
            for g in e.elems:
                if g.id == b"Geometry" and g.props[-1] == b"Mesh":
                    yield g.props[1].split(b"\0")[0].decode(), g


def read_fbx(path):
    tree, _ = fbx_modules()[0].parse(str(path))
    return {name: corners(g) for name, g in geometries(tree)}


def write_fbx(source, out, uvs):
    """`uvs`: {geometry: its corners' new UV (v down, 0 to 1)}."""
    parse, encode = fbx_modules()
    tree, version = parse.parse(str(source))
    done = set()
    for name, g in geometries(tree):
        if name not in uvs:
            continue
        layer = {x.id: x for x in next(x for x in g.elems if x.id == b"LayerElementUV").elems}
        n = len(uvs[name])
        layer[b"UV"].props[0] = array.array("d", (uvs[name] * (1, -1) + (0, 1)).ravel().tolist())
        layer[b"UVIndex"].props[0] = array.array("i", range(n))
        done.add(name)
    assert done == set(uvs), set(uvs) - done

    def copy(e):
        new = encode.FBXElem(e.id)
        for kind, value in zip(e.props_type, e.props):
            {ord("B"): new.add_bool, ord("C"): new.add_char, ord("Z"): new.add_int8, ord("Y"): new.add_int16, ord("I"): new.add_int32, ord("L"): new.add_int64,
             ord("F"): new.add_float32, ord("D"): new.add_float64, ord("R"): new.add_bytes, ord("S"): new.add_string, ord("i"): new.add_int32_array,
             ord("l"): new.add_int64_array, ord("f"): new.add_float32_array, ord("d"): new.add_float64_array, ord("b"): new.add_bool_array,
             ord("c"): new.add_byte_array}[kind](value)
        new.elems = [copy(x) for x in e.elems]
        return new
    top = encode.FBXElem(b"")
    top.elems = [copy(x) for x in tree.elems]
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    encode.write(str(out), top, version)


def rims(V, uv, tolerance=0.08):
    """The edges of the faces with no neighbour lying against them on the map: start, end, outward normal, length and the face's depth behind it. `uv` in pixels."""
    size = max(np.ptp(V.reshape(-1, 3), axis=0).max(), 1e-9)
    key = np.round(V / size * 20000).astype(np.int64)
    edges = {}
    for face in range(len(V)):
        for a in range(3):
            b = (a + 1) % 3
            one, two = (tuple(key[face, a]), uv[face, a]), (tuple(key[face, b]), uv[face, b])
            if one[0] > two[0]:
                one, two = two, one
            edges.setdefault((one[0], two[0]), []).append((face, a, one[1], two[1]))
    inner = np.zeros((len(V), 3), bool)
    for found in edges.values():
        for i, x in enumerate(found):
            for y in found[i + 1:]:
                if max(np.abs(x[2] - y[2]).max(), np.abs(x[3] - y[3]).max()) < tolerance:
                    inner[x[0], x[1]] = inner[y[0], y[1]] = True
    P, Q, C = (np.roll(uv, -k, 1)[~inner] for k in range(3))
    along = Q - P
    length = np.linalg.norm(along, axis=1)
    keep = length > 1e-4
    P, along, C, length = P[keep], along[keep], C[keep], length[keep]
    normal = np.stack([along[:, 1], -along[:, 0]], 1) / length[:, None]
    depth = ((C - P) * normal).sum(1)
    return P, along, normal * np.where(depth > 0, -1, 1)[:, None], length, np.abs(depth)


def bleeding(V, uv, maps, far=1.0, limit=45):
    """The share (%) of the map's edges with another colour `far` pixels past them, in any of `maps` (arrays laid out alike; a glow map may be of another size)."""
    P, along, normal, length, depth = rims(V, uv)
    if not len(length):
        return 0.0
    count = np.maximum(np.ceil(length * 2).astype(int), 1)
    i = np.repeat(np.arange(len(length)), count)
    step = np.arange(len(i)) - np.repeat(np.cumsum(count) - count, count)
    at = P[i] + along[i] * ((step + 0.5) / count[i])[:, None]
    weight, bad = (length / count)[i], np.zeros(len(i), bool)
    H, W = maps[0].shape[:2]
    for image in maps:
        h, w = image.shape[:2]

        def read(p):
            q = np.floor(p * (w / W, h / H)).astype(int)
            return image[q[:, 1] % h, q[:, 0] % w, :3].astype(int)
        own = read(at - normal[i] * np.minimum(0.12, depth[i] * 0.4)[:, None])
        bad |= np.abs(read(at + normal[i] * far) - own).max(1) > limit
    return float(100 * (weight * bad).sum() / weight.sum())


def told(name, V, uv, maps):
    near, far = bleeding(V, uv, maps, 0.12), bleeding(V, uv, maps, 1.0)
    fault = max(near, far) > MOST_BLEED
    print(f"{name}: {near:.1f}% of its edges touch another colour, {far:.1f}% have one a pixel past them" + ("   <<< BLEEDS: lay it out with margins" if fault else "   ok"))
    return fault


def mend_files(fbx, pictures, out, most):
    shapes = {n: g for n, g in read_fbx(fbx).items() if g}
    maps = {}
    for p in pictures:
        im = Image.open(p)
        maps[p] = im.convert("RGBA" if im.mode in ("RGBA", "LA") or "transparency" in im.info else "RGB")
    W, H = maps[pictures[0]].size
    new, now, report = mend([(g[0][g[1][g[3]]], g[2][g[3]] * (W, H)) for g in shapes.values()], maps, most)
    assert report["changed"] == 0, f"{report['changed']} samples changed colour"
    out, uvs = Path(out), {}
    for (name, g), u in zip(shapes.items(), new):
        uvs[name] = np.zeros_like(g[2])
        uvs[name][g[3].ravel()] = u.reshape(-1, 2) / report["now"]
    write_fbx(fbx, out / Path(fbx).name, uvs)
    for p, im in now.items():
        im.save(out / Path(p).name)
    print(f"{report['was']} to {report['now']}, {report['islands']} islands, no pixel changed: {out}")
    return [str(out / Path(fbx).name)] + [str(out / Path(p).name) for p in pictures]


def main(args):
    if not args:
        raise SystemExit(__doc__)
    most = int(args[args.index("--most") + 1]) if "--most" in args else 1024
    folder = args[args.index("--mend") + 1] if "--mend" in args else None
    args = args[:min(args.index(x) for x in args if x.startswith("--"))] if any(x.startswith("--") for x in args) else args
    if folder:
        assert Path(folder).resolve() != Path(args[0]).resolve().parent, "into a folder of its own"
        args = mend_files(args[0], args[1:], folder, most)
    left = False
    if args[0].endswith(".bbmodel"):
        sys.path.insert(0, str(ROOT / "Assets/models/GunSources/StarterMinigun"))
        import bbrender
        sheets = {}
        for a, b, c, *uv, image in bbrender.load(args[0])[0]:
            faces = sheets.setdefault(id(image), (image, [], []))
            faces[1].append((a, b, c))
            faces[2].append(uv)
        name = Path(args[0]).name
        found = [(f"{name}, texture {i + 1} (inside it)", np.array(V, float), np.array(uv, float), [np.asarray(image)]) for i, (image, V, uv) in enumerate(sheets.values())]
        if len(args) > 1 and len(sheets) != 1:
            print(f"{name}: NOT CHECKED {', '.join(args[1:])}: it holds {len(sheets)} pictures and nothing says which one these are laid like")
            left = True
        elif len(args) > 1:  # until 2026-12-28 these were passed over without a word
            _, V, uv, (own,) = found[0]
            for p in args[1:]:
                image = np.asarray(Image.open(p).convert("RGBA"))
                found.append((f"{name}, {p}", V, uv * image.shape[1::-1] / own.shape[1::-1], [image]))
    else:
        assert len(args) > 1, "an FBX needs its colour map"
        maps = [np.asarray(Image.open(p).convert("RGBA")) for p in args[1:]]
        shapes = [g for g in read_fbx(args[0]).values() if g]
        size = max(np.abs(g[0]).max() for g in shapes)
        V = np.concatenate([g[0][g[1][g[3]]] / size + 10 * i for i, g in enumerate(shapes)])
        uv = np.concatenate([g[2][g[3]] for g in shapes]) * maps[0].shape[1::-1]
        found = [(Path(args[0]).name, V, uv, maps)]
    raise SystemExit(any([told(*x) for x in found]) or left)


if __name__ == "__main__":
    main(sys.argv[1:])
