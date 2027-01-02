import sys,json,pathlib,subprocess
sys.path.insert(0,'tools'); import publish_test as P
S=pathlib.Path('/tmp/claude-1000/s/883586138682/scratchpad'); k=P.api_key(); f=S/'l52.rbxl'
if not f.exists(): f.write_bytes(P.download(P.PLACES['lobby'][1],k))
(S/'getk.luau').write_text('local fs, r = require("@lune/fs"), require("@lune/roblox") local S="%s/" local g=r.deserializePlace(fs.readFile(S.."l52.rbxl")) fs.writeFile(S.."Kept.old.luau", g:GetService("StarterPlayer").StarterPlayerScripts.GlobalClient.UI.Kept.Source)'%S)
subprocess.run(['lune','run',str(S/'getk.luau')],check=True,capture_output=True)
t=(S/'Kept.old.luau').read_text()
def one(a,b):
    global t
    assert t.count(a)==1,(t.count(a),a); t=t.replace(a,b)
one('	local piece: TAhead = { IsBuilt = isBuilt }\n','	local piece: any = { IsBuilt = isBuilt, From = string.gsub(debug.traceback("", 2), "\\n", " < ") }\n')
one('			piece.IsBuilt(true)\n			isBuildingAhead = false\n		end\n	end\n	nextAheadAt','			local t0 = os.clock()\n			piece.IsBuilt(true)\n			local ms = (os.clock() - t0) * 1000\n			if ms > 6 then print(string.format("[probe] ahead %.1f ms ", ms) .. string.sub((piece :: any).From, 1, 420)) end\n			isBuildingAhead = false\n		end\n	end\n	nextAheadAt')
one('		piece.IsBuilt(true)\n		isBuildingAhead = false\n	end\n	if isGapOver','		local t0 = os.clock()\n		piece.IsBuilt(true)\n		local ms = (os.clock() - t0) * 1000\n		if ms > 6 then print(string.format("[probe] turn %.1f ms ", ms) .. string.sub((piece :: any).From or "?", 1, 420)) end\n		isBuildingAhead = false\n	end\n	if isGapOver')
one('		IsAhead = isBuildingAhead,\n	}\n','		IsAhead = isBuildingAhead,\n		From = string.gsub(debug.traceback("", 2), "\\n", " < "),\n	} :: any\n')
(S/'Kept.new.luau').write_text(t); print('patched')
