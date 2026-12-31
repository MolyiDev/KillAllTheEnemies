#!/usr/bin/env python3
"""Does each gun's front sight stand on the middle of the screen with the right click held? Rays from the aiming eye (the hold's
SightReach, ViewmodelController's sightedGrip) through every gun that has a `Sight`, no renderer: a second a gun.
  python3 tools/models/aimed.py [Model ...] [--sheet out.png]
`tip` is how far under (-) or over (+) the middle the front tip's top is, in px at 1080 with the aim's 60 degrees; the bar is 3 either
way: the first thing met going down the screen's middle column from clear air."""
import json, re, sys, math
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Assets/models/GunSources/BlockyPack/out"
SCALE, FOV, BAR = 0.6, 60, 3
PX = 540 / math.tan(math.radians(FOV / 2))

def holds():
    text = (ROOT / "src/Global/Client/Controllers/ViewmodelController.luau").read_text()
    base = {k: float(re.search(r"local %s = \{.*?SightReach = ([-\d.]+)" % k, text, re.S)[1]) for k in ("LONG_GUN", "HANDGUN")}
    base["HOLDS.Launcher"] = float(re.search(r"\tLauncher = \{.*?SightReach = ([-\d.]+)", text, re.S)[1])
    found, tilts = {}, {}
    for quoted, plain, of, body in re.findall(r'\n\t(?:\["([^"]+)"\]|(\w+)) = like\(([\w.]+), \{(.*?)\n\t\}\)', text, re.S):
        own = dict(re.findall(r"(SightReach|SightTilt) = ([-\d.]+)", body)); name = quoted or plain
        found[name] = float(own["SightReach"]) if "SightReach" in own else base.get(of)
        tilts[name] = float(own.get("SightTilt", 0))
    names = {}
    for f in (ROOT / "src/Global/Data/Weapons").glob("*.luau"):
        t = f.read_text(); m = re.search(r'\n\tModelName = "([^"]+)"', t); n = re.search(r'\n\tName = "([^"]+)"', t)
        if m and n: names[m[1]] = n[1]
    return found, names, tilts

def cast(tris, eye, ys, zs):
    """First hit's distance ahead for rays (-1, y, z) off the eye; inf for none."""
    a = tris[:, 0] - eye; e1 = tris[:, 1] - tris[:, 0]; e2 = tris[:, 2] - tris[:, 0]
    best = np.full((len(ys), len(zs)), np.inf); who = np.full(best.shape, -1)
    for i, y in enumerate(ys):
        d = np.stack([-np.ones_like(zs), np.full_like(zs, y), zs], 1)
        p = np.cross(d[:, None], e2[None]); det = (e1[None] * p).sum(2); det = np.where(abs(det) < 1e-12, np.nan, det)
        t = -a; u = (t[None] * p).sum(2) / det; q = np.cross(t, e1); v = (d[:, None] * q[None]).sum(2) / det
        s = (e2 * q).sum(1)[None] / det
        s = np.where((u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (s > 0.02), s, np.inf)
        k = s.argmin(1); best[i] = s[np.arange(len(zs)), k]; who[i] = k
    return best, who

def main():
    args = sys.argv[1:]; sheet = None
    if "--sheet" in args: k = args.index("--sheet"); sheet = args[k + 1]; del args[k:k + 2]
    reach, names, tilts = holds(); tiles = []; bad = 0
    for bake in sorted(OUT.glob("*/bake.json")):
        d = json.loads(bake.read_text()); model = d["Model"]
        if "Sight" not in d or (args and model not in args) or names.get(model) not in reach: continue
        name = names[model]; r = reach[name]
        if r is None: continue
        T = []; scope = "Front" in d["Parts"]
        for part in d["Parts"]:
            if scope and part in ("Front", "Bolt", "Barrel"): continue
            j = json.loads((bake.parent / f"{part}.json").read_text()); v = np.array(j["Verts"], float); T.append(v[np.array(j["Tris"])])
        T = np.concatenate(T); s = np.array(d["Sight"], float)
        # Tipped up about its sight (SightTilt): the muzzle is toward -x, so the butt goes down.
        a = math.radians(tilts[name]); m = np.array([[math.cos(a), math.sin(a), 0], [-math.sin(a), math.cos(a), 0], [0, 0, 1]])
        T = (T - s) @ m.T + s
        eye = np.array([T[..., 0].max() + r / SCALE, s[1], s[2]])
        n = 161; half = 90 / PX; ys = np.linspace(half, -half, n) + 1e-5; zs = np.linspace(-half * 1.5, half * 1.5, 241) + 1e-5
        hit, who = cast(T, eye, ys, zs)
        text = "looked through its scope"
        if not scope:
            # Down the middle column: where the first thing stands, from the first clear ray over the middle.
            col = np.arange(-60, 12, 0.5); ray, _ = cast(T, eye, -col / PX, np.array([-1.5, 0.0, 1.5]) / PX + 1e-5)
            seen = np.isfinite(ray).any(1); clear = np.nonzero(~seen & (col <= 8))[0]
            start = clear.max() if len(clear) else 0
            low = np.nonzero(seen[start:])[0]; tip = -col[start + low[0]] if len(low) else -99.0
            if len(low) == 0:
                col = np.arange(12, 200, 0.5); ray, _ = cast(T, eye, -col / PX, np.array([0.0]) + 1e-5); low = np.nonzero(np.isfinite(ray[:, 0]))[0]
                tip = -col[low[0]] if len(low) else -200.0
            ok = abs(tip) <= BAR; bad += not ok
            text = f"tip {tip:+6.1f} px  {'ok' if ok else 'OFF THE MIDDLE'}"
        print(f"{name:17s} {model:15s} {text}")
        if sheet:
            far = np.where(np.isfinite(hit), hit, 0); nz = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); nz /= np.linalg.norm(nz, axis=1)[:, None] + 1e-9
            lit = 60 + 150 * abs(nz[who] @ np.array([0.5, 0.8, 0.33])); img = np.where(np.isfinite(hit), lit * np.clip(1.15 - 0.12 * far, 0.4, 1), 235)
            tiles.append((f"{name} {text}", np.repeat(img[..., None], 3, 2).astype(np.uint8)))
    if sheet:
        from PIL import Image, ImageDraw
        W, H, c = 482, 322, 4; im = Image.new("RGB", (W * c, H * -(-len(tiles) // c)))
        for i, (label, a) in enumerate(tiles):
            p = Image.fromarray(a).resize((W, H), 0); g = ImageDraw.Draw(p); x, y = W // 2, H // 2
            for l in ((x - 40, y, x - 8, y), (x + 8, y, x + 40, y), (x, y - 40, x, y - 8), (x, y + 8, x, y + 40)): g.line(l, fill=(255, 0, 60), width=2)
            g.text((6, 4), label, fill=(0, 0, 200)); im.paste(p, (i % c * W, i // c * H))
        im.save(sheet)
    sys.exit(bad > 0)
if __name__ == "__main__": main()
