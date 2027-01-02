# putfile.py <file>: that place file to the TEST Game, never anywhere else
import sys, json, hashlib, pathlib
sys.path.insert(0,'tools'); import publish_test as P
name=sys.argv[2] if len(sys.argv)>2 else 'game'; test=P.PLACES[name][1]; assert test in (131663110055306,98738088429658) and P.TEST_UNIVERSE==10793605229
c=pathlib.Path('/tmp/claude-1000/s/883586138682/scratchpad',sys.argv[1]).read_bytes(); assert P.names_test_places(c); key=P.api_key()
v=json.loads(P.send(f"{P.API}/universes/v1/{P.TEST_UNIVERSE}/places/{test}/versions?versionType=Published",{"x-api-key":key,"Content-Type":"application/octet-stream"},c))['versionNumber']
d=json.loads(P.VERSIONS.read_text()); d[str(test)]=v; P.VERSIONS.write_text(json.dumps(d)); P.close_old_servers(key)
print(sys.argv[1],'is TEST',name,v,'same' if hashlib.sha256(P.download(test,key)).digest()==hashlib.sha256(c).digest() else 'READS BACK DIFFERENT')
