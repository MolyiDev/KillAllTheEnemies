# Pushes the given repo files into the Game Studio through Studio's MCP server (tools/studio_mcp.py; Rojo has been
# dropping changes) and checks each against disk. It never creates a missing script: Rojo adds its own copy once it
# syncs again, and two modules of one name break Ignis ("already registered") and everything requiring them
# (2026-11-26). A new file is Rojo's to make. Edit mode only: a source set during a playtest is lost. From the repo root:
#   python3 performance/optimization-2026-11-26/harness/studio_sync.py src/Game/Client/Controllers/Foo.luau ...
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
R = os.path.normpath(os.path.join(HERE, '..', '..', '..')) + '/'
sys.path.insert(0, R + 'tools')
from studio_mcp import Studio, lua_string
GAME_PLACE_ID = 113327793187086
roots={'src/Game/Shared/':'ReplicatedStorage.Shared.','src/Global/Shared/':'ReplicatedStorage.GlobalShared.','src/Game/Server/':'ServerScriptService.Server.','src/Global/Server/':'ServerScriptService.GlobalServer.','src/Game/Client/':'StarterPlayer.StarterPlayerScripts.Client.','src/Global/Client/':'StarterPlayer.StarterPlayerScripts.GlobalClient.'}
# The script at a dotted path, or nil: names are walked one at a time, never a FindFirstChild with dots.
FIND = '''local script = game
for _, name in string.split(%s, ".") do
	script = script and script:FindFirstChild(name)
end
'''
studio = Studio(GAME_PLACE_ID)
if studio.mode() != 'Edit':
    raise SystemExit('a playtest is running: stop it first (a source set during one is lost)')
def get(path):
    return studio.luau(FIND % lua_string(path) + 'return script and (script :: any).Source')
def put(path, src):
    studio.luau(FIND % lua_string(path) + 'local source = %s\ngame:GetService("ScriptEditorService"):UpdateSourceAsync(script, function() return source end)' % lua_string(src))
for f in sys.argv[1:]:
    for k,v in roots.items():
        if f.startswith(k):
            rel=f[len(k):].replace('.luau','')
            if rel.endswith('/init'): rel=rel[:-5]
            path=v+rel.replace('/','.')
    src=open(R+f).read()
    cur=get(path)
    if cur is None:
        print(f.split('/')[-1], 'MISSING in Studio: a new file is Rojo\'s to create; check `rojo serve` and the plugin')
        continue
    if cur.rstrip()!=src.rstrip():
        put(path, src)
    print(f.split('/')[-1], 'identical' if (get(path) or '').rstrip()==src.rstrip() else 'DIFFERENT')
studio.close()
