"""Roblox Studio's built-in MCP server, for scripts that drive Studio with no chat in between.

Runs `studio-mcp` (~/.local/bin: Studio's own StudioMCP.exe under system Wine) and speaks MCP over its stdio, so
any number of scripts and Claude sessions share one Studio. It replaced the Tripwire daemon (127.0.0.1:44331).
Nothing here starts or stops a playtest.

    studio = Studio(place_id)                    # the connected Studio with that place open (None: the only one)
    studio.mode()                                # "Edit", or "Play"/"Run" during a playtest
    studio.luau(code, "Edit" | "Server" | "Client")  # what the code returned, like Tripwire's run_luau_live
    studio.call(tool, arguments)                 # any other tool, its text; studio_id is filled in
    lua_string(text)                             # text as a Luau long string, to embed data or a source in code

From a shell, an effects snippet (`Assets/effects/*/*_effects.luau`) goes into a place's Studio and is saved with it:

    python3 tools/studio_mcp.py run game|lobby|<place id> <snippet.luau> ... [--save]

download_asset() and upload_asset() are Open Cloud with ROBLOX_OPEN_CLOUD_KEY from .env, the calls Tripwire's tools of
those names made: the built-in server has no download tool, and its uploads ask Studio's per-game permissions."""
import gzip
import json
import os
import re
import subprocess
import time
import urllib.request
import uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COMMAND = os.environ.get("STUDIO_MCP", "studio-mcp")
OPEN, CLOSE = "<<studio_mcp>>", "<</studio_mcp>>"
# The code runs as a function so a `return` anywhere comes back, framed so prints around it are ignored.
WRAP = """local __HttpService = game:GetService("HttpService")
local __result = (function()
%s
end)()
return "%s" .. __HttpService:JSONEncode({ result = __result }) .. "%s\""""


class Studio:
    def __init__(self, place_id=None, wait=30):
        try:
            self.process = subprocess.Popen(
                [COMMAND], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True
            )
        except FileNotFoundError:
            raise SystemExit(f"{COMMAND} not found: it lives in ~/.local/bin (dotfiles)")
        self.calls, self.place_id = 0, place_id
        self.request("initialize", {
            "protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "studio_mcp.py", "version": "1"},
        })
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        self.id = self.find(place_id, wait)

    def send(self, message):
        self.process.stdin.write(json.dumps(message) + "\n")
        self.process.stdin.flush()

    def request(self, method, params):
        self.calls += 1
        self.send({"jsonrpc": "2.0", "id": self.calls, "method": method, "params": params})
        while True:
            line = self.process.stdout.readline()
            if not line:
                raise SystemExit(f"{COMMAND} exited (run it by hand to see why)")
            reply = json.loads(line)
            if reply.get("id") == self.calls:
                if reply.get("error"):
                    raise SystemExit(f"{method}: {reply['error']}")
                return reply["result"]

    def call(self, tool, arguments=None):
        arguments = dict(arguments or {})
        if tool != "list_roblox_studios":
            arguments.setdefault("studio_id", self.id)
        result = self.request("tools/call", {"name": tool, "arguments": arguments})
        text = "".join(piece.get("text", "") for piece in result.get("content", []))
        if result.get("isError"):
            raise SystemExit(f"{tool}: {text[:1500]}")
        return text

    # Studio connects to a new proxy within ~3 s, so an empty list right after start is retried.
    def find(self, place_id, wait):
        end = time.time() + wait
        while True:
            result = self.request("tools/call", {"name": "list_roblox_studios", "arguments": {}})
            text = "".join(piece.get("text", "") for piece in result.get("content", []))
            studios = [] if result.get("isError") else json.loads(text)["studios"]
            if place_id is not None:
                # A multiplayer test's windows are listed with no name.
                studios = [s for s in studios if f"(placeId: {place_id})" in (s["name"] or "")]
            # A Studio that has closed may stay listed beside the live one: STUDIO_ID=<id> names which is meant.
            if os.environ.get("STUDIO_ID"):
                studios = [s for s in studios if s["id"] == os.environ["STUDIO_ID"]]
            if len(studios) == 1:
                return studios[0]["id"]
            if len(studios) > 1:
                raise SystemExit(f"{len(studios)} Studios match: {[s['name'] for s in studios]}")
            if time.time() > end:
                raise SystemExit(f"no connected Studio{f' with place {place_id}' if place_id else ''}: is it open, with "
                                 "Assistant > Manage MCP Servers > Enable Studio as MCP server on?")
            time.sleep(1)

    def mode(self):
        found = re.search(r"Current Studio Mode: (\w+)", self.call("get_studio_state"))
        return found.group(1) if found else "?"

    def play(self):
        """Starts a playtest. The tool's own start can jam ("Start play hasn't finished yet" to every call, the mode
        staying Edit): StudioTestService's is then used, and stop() ends whichever it was."""
        self.is_test = False
        try:
            self.call("start_stop_play", {"is_start": True})
            return
        except SystemExit as reason:
            if "hasn't finished yet" not in str(reason) or self.mode() != "Edit":
                raise
        self.is_test = True
        self.luau('task.spawn(function() game:GetService("StudioTestService"):ExecutePlayModeAsync({}) end)')

    def stop(self):
        """Ends the playtest play() started: on a connection of its own if this one was cut off in the middle of an answer."""
        try:
            self.end_play()
            if self.mode() == "Edit":
                return
        except (SystemExit, ValueError, OSError):
            pass
        fresh = Studio(self.place_id)
        fresh.is_test = getattr(self, "is_test", False)
        fresh.end_play()

    def end_play(self):
        if not getattr(self, "is_test", False):
            self.call("start_stop_play", {"is_start": False})
            return
        try:
            self.luau('game:GetService("StudioTestService"):EndTest(1)', "Server")
        except SystemExit:
            pass  # its answer goes with the playtest
        for _ in range(30):
            if self.mode() == "Edit":
                return
            time.sleep(1)
        raise SystemExit("the playtest did not end")

    def luau(self, code, datamodel="Edit"):
        text = self.call("execute_luau", {"code": WRAP % (code, OPEN, CLOSE), "datamodel_type": datamodel})
        found = re.findall(re.escape(OPEN) + "(.*?)" + re.escape(CLOSE), text, re.S)
        if not found:
            raise SystemExit(f"execute_luau gave no framed result (cut short?): {text[:500]}")
        data = json.loads(found[-1])
        return data.get("result") if isinstance(data, dict) else None  # {result = nil} encodes as []

    def close(self):
        self.process.stdin.close()
        self.process.wait(timeout=10)


def lua_string(text):
    level = 0
    # Tested with the closing "]" appended: text ending in "]" (a JSON list) would close the string one early.
    while f"]{'=' * level}]" in text + "]":
        level += 1
    return f"[{'=' * level}[{text}]{'=' * level}]"


CONTENT_TYPES = {
    ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".bmp": "image/bmp", ".tga": "image/tga",
    ".mp3": "audio/mpeg", ".ogg": "audio/ogg", ".wav": "audio/wav", ".flac": "audio/flac", ".fbx": "model/fbx",
    ".gltf": "model/gltf+json", ".glb": "model/gltf-binary", ".rbxm": "model/x-rbxm", ".rbxmx": "model/x-rbxmx",
    ".mp4": "video/mp4", ".mov": "video/mov",
}


def env(name, required=True):
    with open(os.path.join(ROOT, ".env")) as f:
        for line in f:
            key, _, value = line.strip().partition("=")
            if key.strip() == name:
                return value.strip().strip('"').strip("'")
    if required:
        raise SystemExit(f"missing {name} in .env")
    return None


def upload_asset(path, asset_type, display_name, description=""):
    """A new asset (Decal, Audio, Model, Animation, Video) from a file, owned by ROBLOX_CREATOR_USER_ID or
    ROBLOX_CREATOR_GROUP_ID. Permanent: Open Cloud cannot delete one. Returns {"assetId", "revisionId"}."""
    key = env("ROBLOX_OPEN_CLOUD_KEY")
    user, group = env("ROBLOX_CREATOR_USER_ID", False), env("ROBLOX_CREATOR_GROUP_ID", False)
    if not (user or group):
        raise SystemExit("missing ROBLOX_CREATOR_USER_ID or ROBLOX_CREATOR_GROUP_ID in .env")
    meta = {
        "assetType": asset_type, "displayName": display_name, "description": description,
        "creationContext": {"creator": {"userId": user} if user else {"groupId": group}},
    }
    boundary = uuid.uuid4().hex
    with open(path, "rb") as f:
        content = f.read()
    body = b"".join([
        f'--{boundary}\r\nContent-Disposition: form-data; name="request"\r\nContent-Type: application/json\r\n\r\n'.encode()
        + json.dumps(meta).encode() + b"\r\n",
        f'--{boundary}\r\nContent-Disposition: form-data; name="fileContent"; filename="{os.path.basename(path)}"\r\n'
        f"Content-Type: {CONTENT_TYPES[os.path.splitext(path)[1].lower()]}\r\n\r\n".encode() + content + b"\r\n",
        f"--{boundary}--\r\n".encode(),
    ])
    request = urllib.request.Request(
        "https://apis.roblox.com/assets/v1/assets", data=body, method="POST",
        headers={"x-api-key": key, "Content-Type": f"multipart/form-data; boundary={boundary}"},
    )
    with urllib.request.urlopen(request, timeout=120) as reply:
        operation = json.load(reply)
    op_path = operation.get("path") or f"operations/{operation.get('operationId')}"
    for _ in range(60):
        poll = urllib.request.Request(f"https://apis.roblox.com/assets/v1/{op_path}", headers={"x-api-key": key})
        with urllib.request.urlopen(poll, timeout=60) as reply:
            done = json.load(reply)
        if done.get("done"):
            if done.get("error"):
                raise RuntimeError(f"asset rejected: {done['error']}")
            return {"assetId": done["response"].get("assetId"), "revisionId": done["response"].get("revisionId")}
        time.sleep(2)
    # the file is up and may still become an asset: ask https://apis.roblox.com/assets/v1/<operation> before sending it again
    raise RuntimeError(f"upload did not finish within 120 s: {op_path}")


def download_asset(asset_id, out_path):
    """An asset's content to a file (legacy-asset:manage): the API answers with a short-lived CDN location."""
    request = urllib.request.Request(
        f"https://apis.roblox.com/asset-delivery-api/v1/assetId/{asset_id}",
        headers={"x-api-key": env("ROBLOX_OPEN_CLOUD_KEY")},
    )
    with urllib.request.urlopen(request, timeout=60) as reply:
        location = json.load(reply)["location"]
    with urllib.request.urlopen(location, timeout=120) as reply:
        content = reply.read()
        if reply.headers.get("Content-Encoding") == "gzip":
            content = gzip.decompress(content)
    with open(out_path, "wb") as handle:
        handle.write(content)
    return len(content)


PLACES = {
    "game": 113327793187086,
    "lobby": 105859632802526,
    "afk": 74888852793140,
    # The private test universe's copies (EPlaceIds.TEST).
    "test-game": 131663110055306,
    "test-lobby": 98738088429658,
    "test-afk": 122709818965099,
}


def run_snippets(argv):
    """Runs each snippet in the place's Edit DataModel, in order, then saves the place when asked."""
    save = "--save" in argv
    argv = [a for a in argv if a != "--save"]
    if len(argv) < 2:
        raise SystemExit("usage: studio_mcp.py run game|lobby|<place id> <snippet.luau> ... [--save]")
    place, files = argv[0], argv[1:]
    studio = Studio(PLACES.get(place.lower()) or int(place))
    if studio.mode() != "Edit":
        raise SystemExit("a playtest is running in that Studio: snippets go into the place in Edit")
    for path in files:
        with open(path) as handle:
            studio.luau(handle.read(), "Edit")
        print(f"ran {path}")
    if save:
        # Under Team Create a code edit is on the server at once and may already be in an autosave: "NotNeeded" is fine.
        print(studio.call("save_place"))
    studio.close()


if __name__ == "__main__":
    import sys

    if len(sys.argv) < 2 or sys.argv[1] != "run":
        raise SystemExit("usage: studio_mcp.py run game|lobby|<place id> <snippet.luau> ... [--save]")
    run_snippets(sys.argv[2:])
