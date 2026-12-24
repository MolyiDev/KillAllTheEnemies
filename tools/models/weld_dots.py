#!/usr/bin/env python3
"""Did tools/models/weld.py read a pixel from the wrong place? Lists the pieces that show a colour they never had.

    python3 tools/models/weld_dots.py <before.bbmodel> <after.bbmodel>      exits 1 if any (a piece repainted on purpose is listed too)

A black or stray dot comes from a map packed by the pixels its faces touch: past them lies nothing, or another picture.
"""
import sys,json,base64,io,os,numpy as np
from PIL import Image
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import weld as w
def shown(path):
    d=json.load(open(path)); t=d['textures'][0]; im=np.asarray(Image.open(io.BytesIO(base64.b64decode(t['source'].split(',')[1]))).convert('RGB'))
    k=im.shape[1]/(t.get('uv_width') or d['resolution']['width']); out={}
    for e in d['elements']:
        if e.get('type')!='mesh': continue
        got=set()
        for f in e['faces'].values():
            ids=f['vertices']
            if len(ids)<3: continue
            if len(ids)==4: ids=[ids[q] for q in w.quad_order(np.array([e['vertices'][i] for i in ids],float))]
            uv=np.array([f['uv'][i] for i in ids],float)*k
            class P: tris=[((0,j,j+1),uv[[0,j,j+1]]) for j in range(1,len(ids)-1)]
            c=np.clip(w.touched(P),0,[im.shape[1]-1,im.shape[0]-1]); got|=set(map(tuple,im[c[:,1],c[:,0]].tolist()))
        out[e['uuid']]=(e['name'],got)
    return out
a,b=shown(sys.argv[1]),shown(sys.argv[2])
every=set().union(*(g for _,g in a.values()))  # a piece renamed since is held against the whole model's colours
bad={n:g-a.get(u,(n,every))[1] for u,(n,g) in b.items() if g-a.get(u,(n,every))[1]}
new=[n for u,(n,_) in b.items() if u not in a]
if new: print('   pieces with another name or id than before:',', '.join(new))
print(sys.argv[2].split('/')[-1],'pieces with a colour they never had:',{n:len(v) for n,v in bad.items()} or 'none')
sys.exit(1 if bad else 0)
