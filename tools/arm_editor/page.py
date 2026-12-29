#!/usr/bin/env python3
"""The arm editor as ONE .html file that opens with a double click and needs no server, like the sound pages (the user, 2026-12-29): the page's own code, its models and what is saved now, packed in.
    python3 tools/arm_editor/page.py [--no-open]      ->  Assets/models/Guns/preview/viewmodel/arms/Arm_editor.html
    python3 tools/arm_editor/page.py take <file>      what SEND TO CLAUDE copied from it (the line, or its JSON), put in saved.json by the page's own Save in a headless Chrome
A page from a file cannot write to the project: it saves in the browser, and SEND TO CLAUDE copies the weapons changed since the file was made. Make the file again after `take`, a new model or a new hold."""
import base64, glob, json, os, re, shutil, subprocess, sys, tempfile, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(f"{HERE}/../.."); ARMS = os.environ.get("ARM_EDITOR_DATA") or f"{ROOT}/Assets/models/Guns/preview/viewmodel/arms"; OUT = f"{ARMS}/Arm_editor.html"
b64 = lambda path: base64.b64encode(open(path, "rb").read()).decode()
read = lambda path: json.load(open(path)) if os.path.exists(path) else {}
VIEWS = (("weapons", "unsaved.json"), ("thirdPerson", "unsaved_third.json"))

SHIM = """
const PACK = JSON.parse(document.getElementById("pack").textContent), KEY = "arm-editor-file";
const kept = () => { try { return JSON.parse(localStorage.getItem(KEY)) ?? {}; } catch { return {}; } };
const newer = (view) => { const all = { ...PACK.saved[view] }; for (const [n, e] of Object.entries(kept()[view] ?? {})) if (e.at > (all[n]?.at ?? 0)) all[n] = e; return all; };
const answers = {
	saved: () => ({ path: "", weapons: newer("weapons"), draft: PACK.drafts.weapons, third: newer("thirdPerson"), thirdDraft: PACK.drafts.thirdPerson }),
	save: (body) => put("weapons", body), "third/save": (body) => put("thirdPerson", body), draft: () => ({}), "third/draft": () => ({}),
};
function put(view, body) { const all = kept(); all[view] = { ...all[view], ...body }; localStorage.setItem(KEY, JSON.stringify(all)); return { weapons: newer("weapons"), thirdPerson: newer("thirdPerson") }; }
window.fetch = async (path, init) => {
	if (path.startsWith("api/")) return new Response(JSON.stringify(answers[path.slice(4)](init?.body && JSON.parse(init.body))));
	const file = PACK.files[path];
	return file === undefined ? new Response("", { status: 404 }) : typeof file === "string" ? new Response(Uint8Array.from(atob(file), (c) => c.charCodeAt(0))) : new Response(JSON.stringify(file));
};
// what SEND TO CLAUDE copies: the weapons that are not as the project has them
window.offline = { told: () => {
	const out = {};
	for (const view of ["weapons", "thirdPerson"]) for (const [n, e] of Object.entries(newer(view))) if (JSON.stringify(e.changes) !== JSON.stringify(PACK.saved[view][n]?.changes)) (out[view] ??= {})[n] = { changes: e.changes, at: e.at };
	const count = Object.values(out).reduce((sum, v) => sum + Object.keys(v).length, 0);
	return count ? `Use my arms from the arm editor page, ${count} changed: ${JSON.stringify(out)}` : null;
} };
"""


def build():
    data = f"{ARMS}/data"; saved = read(f"{ARMS}/saved.json"); files = {f"data/{n}.json": read(f"{data}/{n}.json") for n in ("weapons", "third")}
    for path in glob.glob(f"{data}/meshes/*.bin"): files[f"data/meshes/{os.path.basename(path)}"] = b64(path)
    pack = dict(saved={v: saved.get(v, {}) for v, _ in VIEWS}, drafts={v: read(f"{ARMS}/{f}") for v, f in VIEWS}, files=files, textures={os.path.basename(p)[:-4]: "data:image/png;base64," + b64(p) for p in glob.glob(f"{data}/textures/*.png")})
    code = {"three": f"{HERE}/web/three/three.module.min.js", "OrbitControls": f"{HERE}/web/three/OrbitControls.js", **{os.path.basename(p)[:-3]: p for p in glob.glob(f"{HERE}/web/*.js")}}; urls = {}
    for name, path in code.items():
        s = re.sub(r'from\s*"\./(?:three/)?([\w.]+?)\.js"', r'from "\1"', open(path).read()) if name != "three" else open(path).read()
        if name == "draw":
            assert s.count("`data/textures/${name}.png`") == 1; s = s.replace("`data/textures/${name}.png`", "window.PACK.textures[name]")
        urls[name] = "data:text/javascript;base64," + base64.b64encode(s.encode()).decode()
    html = open(f"{HERE}/web/index.html").read(); safe = lambda o: json.dumps(o).replace("</", "<\\/")
    html, a = re.subn(r'<link rel="stylesheet"[^>]*>', lambda _: "<style>\n" + open(f"{HERE}/web/style.css").read() + "#refresh { display: none }\n</style>", html)
    html, b = re.subn(r'<script type="importmap">.*?</script>', lambda _: f'<script type="importmap">{safe({"imports": urls})}</script>', html, flags=re.S)
    html, c = re.subn(r'<script type="module" src="app.js"></script>', "", html)
    html, d = re.subn(r"</body>", lambda _: f'<script type="application/json" id="pack">{safe(pack)}</script>\n<script>{SHIM}window.PACK = PACK;</script>\n<script type="module">import "app";</script>\n</body>', html)
    assert (a, b, c, d) == (1, 1, 1, 1), (a, b, c, d)
    open(OUT + ".new", "w").write(html); os.replace(OUT + ".new", OUT); print(f"{OUT}  {len(html) / 1e6:.1f} MB, {len(pack['saved']['weapons'])} weapons saved in it")


def take(path):
    text = open(path).read(); told = json.loads(text[text.index("{"):text.rindex("}") + 1])
    with tempfile.TemporaryDirectory(dir=os.path.expanduser("~/.cache")) as top:
        os.makedirs(f"{top}/arms"); os.symlink(f"{ARMS}/data", f"{top}/arms/data"); shutil.copy(f"{ARMS}/saved.json", f"{top}/arms/saved.json")
        for view, file in VIEWS: json.dump(told.get(view, {}), open(f"{top}/arms/{file}", "w"))
        open(f"{top}/t.mjs", "w").write(f'import {{ page }} from "{HERE}/drive.mjs";\nawait page("{top}", 8395, async ({{ click, wait, run, $ }}) => {{ await click($("save")); await wait(900); console.log(await run(`${{$("save")}}.textContent`)); }});\n')
        subprocess.run(["node", f"{top}/t.mjs"], check=True, timeout=60); made = read(f"{top}/arms/saved.json")
    os.makedirs(f"{ARMS}/earlier", exist_ok=True); stamp = __import__("datetime").datetime.now().strftime("%Y-%m-%d_%H%M%S"); shutil.copy(f"{ARMS}/saved.json", f"{ARMS}/earlier/saved_{stamp}.json")
    for view, _ in VIEWS:
        for name in told.get(view, {}): assert made[view][name]["changes"] == told[view][name]["changes"], name
    json.dump(made, open(f"{ARMS}/saved.json", "w"), indent=1); print("taken:", {v: sorted(told.get(v, {})) for v, _ in VIEWS if told.get(v)})


if __name__ == "__main__":
    if sys.argv[1:2] == ["take"]: take(sys.argv[2])
    else:
        build()
        if "--no-open" not in sys.argv: subprocess.run(["show", OUT])
