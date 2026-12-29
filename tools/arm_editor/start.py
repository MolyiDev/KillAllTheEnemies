#!/usr/bin/env python3
"""The arm editor: every weapon in first person and on a body in third person, its arms posed by hand. From anywhere:
    python3 tools/arm_editor/start.py              reads the weapons that changed, starts the tool if it is not running, opens its page
    python3 tools/arm_editor/start.py --stop       stops it
    --no-open     starts it without opening the page
It serves 127.0.0.1 only. What is saved is Assets/models/Guns/preview/viewmodel/arms/saved.json (README.md)."""
import datetime, http.server, json, os, re, signal, subprocess, sys, tempfile, threading, time, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(f"{HERE}/../..")
ARMS = os.environ.get("ARM_EDITOR_DATA") or f"{ROOT}/Assets/models/Guns/preview/viewmodel/arms"  # another place: only for its own tests
SAVED, EARLIER = f"{ARMS}/saved.json", f"{ARMS}/earlier"
# Each view's part of saved.json, and where its edits that are not saved yet are kept
DRAFTS = {"weapons": f"{ARMS}/unsaved.json", "thirdPerson": f"{ARMS}/unsaved_third.json"}
PORTS = [int(os.environ["ARM_EDITOR_PORT"])] if "ARM_EDITOR_PORT" in os.environ else range(8377, 8387)
KINDS = {".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".json": "application/json", ".png": "image/png"}
ABOUT = "The arms the user posed in tools/arm_editor. Its README.md says what each word is and how a weapon's `hold` goes in the game."
lock = threading.Lock()


def read(path, empty):
    return json.load(open(path)) if os.path.exists(path) else empty


def write(path, value):
    """Whole or not at all, and on the disk before the old one goes."""
    handle, new = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".new-")
    with os.fdopen(handle, "w") as file:
        json.dump(value, file, indent=1)
        file.flush()
        os.fsync(file.fileno())
    os.chmod(new, 0o644)
    os.replace(new, path)


def save(changed, view="weapons"):
    """Puts the changed weapons in that view's part of saved.json (null takes one out) and leaves everything else; the file as it was goes to earlier/."""
    whole = read(SAVED, {"about": ABOUT, "weapons": {}})
    if os.path.exists(SAVED):
        os.makedirs(EARLIER, exist_ok=True)
        stamp = datetime.datetime.now().strftime("%Y-%m-%d_%H%M%S_%f")[:-3]
        with open(SAVED, "rb") as old, open(f"{EARLIER}/saved_{stamp}.json", "xb") as copy: copy.write(old.read())
    draft, kept = read(DRAFTS[view], {}), whole.setdefault(view, {})
    for name, entry in changed.items():
        draft.pop(name, None)
        if entry is None: kept.pop(name, None)
        else: kept[name] = entry
    whole["savedAt"] = datetime.datetime.now().isoformat(timespec="seconds")
    write(SAVED, whole)
    write(DRAFTS[view], draft)
    return whole


class Page(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_): pass

    def answer(self, code, body, kind="application/json"):
        body = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        self.wfile.write(body)

    def is_ours(self):
        """Only this page may ask: a site open in the same browser could otherwise write here."""
        own = f"127.0.0.1:{self.server.server_port}"
        return self.headers.get("Host") == own and self.headers.get("Origin", f"http://{own}") == f"http://{own}"

    def do_GET(self):
        if not self.is_ours(): return self.answer(403, {"error": "not from here"})
        path = self.path.split("?")[0]
        if path == "/api/hello": return self.answer(200, {"tool": "arm-editor", "root": ROOT, "arms": ARMS, "pid": os.getpid(), "code": self.server.code})
        if path == "/api/saved":
            try:
                with lock: whole, drafts = read(SAVED, {"weapons": {}}), {view: read(path, {}) for view, path in DRAFTS.items()}
                return self.answer(200, {"path": SAVED, "weapons": whole["weapons"], "draft": drafts["weapons"], "third": whole.get("thirdPerson", {}), "thirdDraft": drafts["thirdPerson"]})
            except (ValueError, KeyError) as error: return self.answer(500, {"error": f"{SAVED} or an unsaved file beside it cannot be read: {error}"})
        path = "/index.html" if path == "/" else path
        base, path = (f"{ARMS}/data", path[5:]) if path.startswith("/data/") else (f"{HERE}/web", path)
        file = os.path.realpath(base + path)
        if not re.fullmatch(r"[\w/.-]+", path) or not file.startswith(os.path.realpath(base) + "/") or not os.path.isfile(file): return self.answer(404, {"error": "no such file"})
        self.answer(200, open(file, "rb").read(), KINDS.get(os.path.splitext(file)[1], "application/octet-stream"))

    def do_POST(self):
        if not self.is_ours() or self.headers.get("Content-Type") != "application/json": return self.answer(403, {"error": "not from here"})
        try:
            body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            if not isinstance(body, dict): raise ValueError("not a list of weapons")
            view = "thirdPerson" if self.path.startswith("/api/third/") else "weapons"
            if self.path in ("/api/save", "/api/third/save"):
                with lock: return self.answer(200, save(body, view))
            if self.path in ("/api/draft", "/api/third/draft"):
                with lock: write(DRAFTS[view], body)
                return self.answer(200, {})
            if self.path == "/api/refresh": return self.answer(200, {"failed": prepare() != 0})
            self.answer(404, {"error": "no such thing to do"})
        except Exception as error: self.answer(500, {"error": str(error)})


def prepare(): return subprocess.run([sys.executable, f"{HERE}/prepare.py"], cwd=ROOT).returncode


def running(port):
    """What answers on the port: our own tool's word about itself, False for another program, None for nobody."""
    try:
        with urllib.request.urlopen(f"http://127.0.0.1:{port}/api/hello", timeout=2) as reply: said = json.load(reply)
        return said if said.get("tool") == "arm-editor" and said.get("root") == ROOT and said.get("arms") == ARMS else False
    except ConnectionRefusedError: return None
    except OSError as error: return None if isinstance(getattr(error, "reason", None), ConnectionRefusedError) else False
    except ValueError: return False


def code(): return os.stat(__file__).st_mtime_ns


def serve(port):
    http.server.ThreadingHTTPServer.allow_reuse_address = True
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), Page)
    server.code = code()
    server.serve_forever()


def stop(port, said):
    os.kill(said["pid"], signal.SIGTERM)
    for _ in range(50):
        if running(port) is None: return
        time.sleep(.1)


def main(argv):
    if "--serve" in argv: return serve(int(argv[argv.index("--serve") + 1]))
    found = {port: running(port) for port in PORTS}
    ours = next(((p, said) for p, said in found.items() if said), None)
    if "--stop" in argv:
        if ours: stop(*ours)
        return print("Stopped." if ours else "It was not running.")
    os.makedirs(ARMS, exist_ok=True)
    prepare()
    if ours and ours[1]["code"] != code():
        stop(*ours)
        found[ours[0]], ours = None, None
    port = ours[0] if ours else next((p for p, said in found.items() if said is None), None)
    if port is None: raise SystemExit(f"Ports {PORTS[0]} to {PORTS[-1]} are all in use by other programs.")
    if not ours:
        with open(f"{ARMS}/server.log", "a") as log: subprocess.Popen([sys.executable, os.path.abspath(__file__), "--serve", str(port)], stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True)
        for _ in range(50):
            if running(port): break
            time.sleep(.1)
        else: raise SystemExit(f"It did not start: see {ARMS}/server.log")
    url = f"http://127.0.0.1:{port}/"
    print(f"The arm editor is at {url}")
    if "--no-open" not in argv: subprocess.run(["show", url])


if __name__ == "__main__": main(sys.argv[1:])
