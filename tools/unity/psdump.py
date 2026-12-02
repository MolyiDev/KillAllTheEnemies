"""Prints every ParticleSystem in a Unity project's prefabs as numbers, to study a reference game's effects.

    python3 -I tools/unity/psdump.py <Assets dir> <prefab or folder> [...] > out.txt

For an AssetRipper export the Assets dir is `ExportedProject/Assets` and the effects are its `GameObject/*.prefab`
(VFX.md section 50). Each system prints its name, length, start lifetime / speed / size / colour, emission and bursts,
shape, the modules that are on (colour and size over life, velocity, limit, noise, trail, sheet, sub-emitters, lights,
collision), and its renderer: mode (billboard, stretched, mesh), material, shader, texture and blend. Lights and scripts
on the prefab are listed first. MinMaxCurves print as `a..b` (random between), `s*curve[t:v,...]` (a curve times its
scalar) or a constant; gradients as `col[#hex@t ...] a[alpha@t ...]`.
"""

import os
import re
import sys

import yaml

_guids = None


def guid_map(assets):
    """Every asset's guid to its path, read off the .meta files once."""
    global _guids
    if _guids is not None:
        return _guids
    _guids = {}
    for root, _, files in os.walk(assets):
        for name in files:
            if not name.endswith(".meta"):
                continue
            path = os.path.join(root, name)
            try:
                with open(path, errors="ignore") as handle:
                    for line in handle:
                        if line.startswith("guid:"):
                            _guids[line.split()[1]] = path[:-5]
                            break
            except OSError:
                pass
    return _guids


def load_docs(path):
    """A Unity YAML file's objects by fileID: (class id, kind, fields). PyYAML cannot read the !u! tags, so each
    document is split off its header line and parsed alone."""
    text = open(path, errors="ignore").read()
    docs = {}
    parts = re.split(r"^--- !u!(\d+) &(-?\d+)[^\n]*$", text, flags=re.M)
    for i in range(1, len(parts), 3):
        try:
            data = yaml.load(parts[i + 2], Loader=yaml.CSafeLoader)
        except Exception:
            continue
        if not data:
            continue
        kind = next(iter(data))
        docs[parts[i + 1]] = (int(parts[i]), kind, data[kind])
    return docs


def mmc(curve):
    if not isinstance(curve, dict):
        return str(curve)
    state = curve.get("minMaxState", 0)
    scalar = curve.get("scalar", 0)
    if state == 0:
        return f"{scalar:g}"
    if state == 3:
        return f"{curve.get('minScalar', 0):g}..{scalar:g}"
    points = ",".join(f"{k['time']:.2f}:{k['value']:.2f}" for k in curve.get("maxCurve", {}).get("m_Curve", []))
    if state == 1:
        return f"{scalar:g}*curve[{points}]"
    low = ",".join(f"{k['time']:.2f}:{k['value']:.2f}" for k in curve.get("minCurve", {}).get("m_Curve", []))
    return f"{scalar:g}*between[{low}]&[{points}]"


def hexc(color):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(color[k] * 255))) for k in "rgb")


def grad(gradient):
    colors = " ".join(
        f"{hexc(gradient[f'key{i}'])}@{gradient[f'ctime{i}'] / 65535:.2f}" for i in range(gradient.get("m_NumColorKeys", 2))
    )
    alphas = " ".join(
        f"{gradient[f'key{i}']['a']:.2f}@{gradient[f'atime{i}'] / 65535:.2f}"
        for i in range(gradient.get("m_NumAlphaKeys", 2))
    )
    return f"col[{colors}] a[{alphas}]"


def mmg(color):
    state = color.get("minMaxState", 0)
    if state == 0:
        return f"{hexc(color['maxColor'])} a{color['maxColor']['a']:.2f}"
    if state == 2:
        low, high = color["minColor"], color["maxColor"]
        return f"rand {hexc(low)}a{low['a']:.2f} .. {hexc(high)}a{high['a']:.2f}"
    if state == 1:
        return "grad " + grad(color["maxGradient"])
    return "2grad " + grad(color["minGradient"]) + " | " + grad(color["maxGradient"])


def pairs(entries):
    """A material's saved properties as (name, value), in either of the layouts Unity writes."""
    if isinstance(entries, dict):
        return list(entries.items())
    out = []
    for entry in entries or []:
        if not isinstance(entry, dict):
            continue
        if "first" in entry:
            first = entry["first"]
            out.append((first.get("name") if isinstance(first, dict) else first, entry["second"]))
        else:
            out.extend(entry.items())
    return out


SHAPES = {0: "sphere", 1: "hemisphere", 2: "cone", 4: "cone", 5: "box", 6: "mesh", 8: "coneVolume", 10: "circle",
          12: "edge", 13: "meshRenderer", 16: "donut", 18: "rectangle", 20: "sprite"}
RENDER = {0: "billboard", 1: "stretched", 2: "horizontal", 3: "vertical", 4: "mesh", 5: "none"}
BLEND_KEYS = ("_Surface", "_Blend", "_SrcBlend", "_DstBlend", "_SoftParticlesEnabled", "_Cutoff", "_AlphaClip")


def material(assets, guid):
    """A material by guid: its file, shader, textures, colours and blend (SrcBlend 5 / DstBlend 10 is alpha, DstBlend
    1 additive)."""
    guids = guid_map(assets)
    path = guids.get(guid)
    if not path:
        return f"?{guid[:6]}"
    name = os.path.basename(path)
    if not path.endswith(".mat"):
        return name
    for _, kind, data in load_docs(path).values():
        if kind != "Material":
            continue
        shader_guid = data.get("m_Shader", {}).get("guid")
        shader = os.path.basename(guids.get(shader_guid, "builtin")) if shader_guid else "?"
        props = data.get("m_SavedProperties", {})
        textures = []
        for key, value in pairs(props.get("m_TexEnvs", [])):
            texture = value.get("m_Texture", {}).get("guid") if isinstance(value, dict) else None
            if texture:
                textures.append(f"{key}={os.path.basename(guids.get(texture, texture[:6]))}")
        colors = [
            f"{key}={hexc(value)}a{value['a']:.2f}"
            for key, value in pairs(props.get("m_Colors", []))
            if key in ("_BaseColor", "_Color", "_TintColor") and isinstance(value, dict)
        ]
        floats = [f"{key}={value:g}" for key, value in pairs(props.get("m_Floats", [])) if key in BLEND_KEYS]
        return f"{name} <{shader}> {' '.join(textures)} {' '.join(colors)} {' '.join(floats)}"
    return name


def modules(system, names, docs):
    out = []
    m = system.get("ColorModule", {})
    if m.get("enabled"):
        out.append("colorOL " + mmg(m["gradient"]))
    m = system.get("SizeModule", {})
    if m.get("enabled"):
        out.append("sizeOL " + mmc(m["curve"]))
    m = system.get("RotationModule", {})
    if m.get("enabled"):
        out.append("rotOL " + mmc(m["curve"]))
    m = system.get("VelocityModule", {})
    if m.get("enabled"):
        out.append(f"velOL x{mmc(m['x'])} y{mmc(m['y'])} z{mmc(m['z'])} radial{mmc(m.get('radial', {}))}")
    m = system.get("ClampVelocityModule", {})
    if m.get("enabled"):
        out.append(f"limitVel {mmc(m['magnitude'])} dampen {m.get('dampen')} drag {mmc(m.get('drag', {}))}")
    m = system.get("ForceModule", {})
    if m.get("enabled"):
        out.append(f"force x{mmc(m['x'])} y{mmc(m['y'])} z{mmc(m['z'])}")
    m = system.get("NoiseModule", {})
    if m.get("enabled"):
        out.append(f"noise str {mmc(m['strength'])} freq {m.get('frequency')}")
    m = system.get("TrailModule", {})
    if m.get("enabled"):
        out.append(f"trail ratio {m.get('ratio')} life {mmc(m['lifetime'])} width {mmc(m['widthOverTrail'])}")
    m = system.get("UVModule", {})
    if m.get("enabled"):
        out.append(f"sheet {m.get('tilesX')}x{m.get('tilesY')} frame {mmc(m['frameOverTime'])} cycles {m.get('cycles')}")
    m = system.get("SubModule", {})
    if m.get("enabled"):
        subs = []
        for sub in m.get("subEmitters", []):
            emitter = docs.get(str(sub["emitter"]["fileID"]))
            owner = str(emitter[2]["m_GameObject"]["fileID"]) if emitter else None
            subs.append(f"{sub.get('type')}->{names.get(owner)}")
        out.append(f"sub {subs} (0 birth, 1 collision, 2 death)")
    m = system.get("LightsModule", {})
    if m.get("enabled"):
        out.append(f"lights ratio {m.get('ratio')} range {mmc(m.get('range', {}))} int {mmc(m.get('intensity', {}))}")
    m = system.get("CollisionModule", {})
    if m.get("enabled"):
        out.append(f"collision bounce {mmc(m.get('m_Bounce', {}))} damp {mmc(m.get('m_Dampen', {}))}")
    m = system.get("InheritVelocityModule", {})
    if m.get("enabled"):
        out.append(f"inherit {mmc(m['m_Curve'])}")
    return out


def dump(assets, path):
    docs = load_docs(path)
    names = {fid: d.get("m_Name") for fid, (_, kind, d) in docs.items() if kind == "GameObject"}
    transforms = {str(d["m_GameObject"]["fileID"]): d for _, kind, d in docs.values() if kind == "Transform"}
    renderers = {
        str(d["m_GameObject"]["fileID"]): d for _, kind, d in docs.values() if kind == "ParticleSystemRenderer"
    }
    guids = guid_map(assets)
    print(f"##### {os.path.basename(path)}")
    for _, kind, data in docs.values():
        owner = names.get(str(data.get("m_GameObject", {}).get("fileID")))
        if kind == "Light":
            print(f"  LIGHT on {owner}: type {data.get('m_Type')} {hexc(data['m_Color'])} int {data.get('m_Intensity')} range {data.get('m_Range')}")
        elif kind == "MonoBehaviour":
            script = data.get("m_Script", {}).get("guid")
            fields = {k: v for k, v in data.items() if not k.startswith("m_") and not isinstance(v, (dict, list))}
            print(f"  SCRIPT {os.path.basename(guids.get(script, '?'))} on {owner} {fields}")
    for _, kind, system in docs.values():
        if kind != "ParticleSystem":
            continue
        owner = str(system["m_GameObject"]["fileID"])
        scale = transforms.get(owner, {}).get("m_LocalScale", {})
        initial = system["InitialModule"]
        print(f"  == {names.get(owner)}  len {system['lengthInSec']} loop {system['looping']} sim {system.get('simulationSpeed')} delay {mmc(system['startDelay'])} scale ({scale.get('x')},{scale.get('y')},{scale.get('z')})")
        size = mmc(initial["startSize"]) if not initial.get("size3D") else f"3D x{mmc(initial['startSize'])} y{mmc(initial['startSizeY'])}"
        print(f"     life {mmc(initial['startLifetime'])} speed {mmc(initial['startSpeed'])} size {size} grav {mmc(initial['gravityModifier'])}")
        print(f"     color {mmg(initial['startColor'])}")
        emission = system.get("EmissionModule", {})
        if emission.get("enabled"):
            bursts = [f"t{b['time']}:{mmc(b['countCurve'])}" for b in emission.get("m_Bursts", [])]
            print(f"     emit rate {mmc(emission['rateOverTime'])} dist {mmc(emission.get('rateOverDistance', {}))} bursts {bursts}")
        shape = system.get("ShapeModule", {})
        if shape.get("enabled"):
            print(f"     shape {SHAPES.get(shape.get('type'), shape.get('type'))} r {shape.get('radius', {}).get('value')} angle {shape.get('angle')}")
        for line in modules(system, names, docs):
            print("     " + line)
        renderer = renderers.get(owner)
        if renderer:
            print(f"     render {RENDER.get(renderer.get('m_RenderMode'), renderer.get('m_RenderMode'))} on {renderer.get('m_Enabled')} lenScale {renderer.get('m_LengthScale')} velScale {renderer.get('m_VelocityScale')}")
            for entry in renderer.get("m_Materials", []):
                if entry.get("guid"):
                    print("       mat " + material(assets, entry["guid"]))


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    assets = sys.argv[1]
    for target in sys.argv[2:]:
        paths = (
            sorted(os.path.join(target, f) for f in os.listdir(target) if f.endswith(".prefab"))
            if os.path.isdir(target)
            else [target]
        )
        for path in paths:
            try:
                dump(assets, path)
            except Exception as error:
                print("ERR", path, error)


main()
