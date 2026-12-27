"""An uploaded Roblox mesh file -> its faces: V (n,3,3), UV (n,3,2, v down, 0 to 1), of its finest level. Reads the Draco ones with the decoder Blender ships."""
import ctypes,struct,numpy as np
L=ctypes.CDLL('/usr/lib/blender/5.3/scripts/addons_core/io_scene_gltf2/libbf_intern_draco_bridge.so')
P,S,U=ctypes.c_void_p,ctypes.c_size_t,ctypes.c_uint32
for n,r,a in (('Create',P,[]),('Release',None,[P]),('Decode',ctypes.c_bool,[P,P,S]),('GetVertexCount',U,[P]),('GetIndexCount',U,[P]),('ReadIndices',ctypes.c_bool,[P,S]),('GetIndicesByteLength',S,[P]),('CopyIndices',None,[P,P]),('ReadAttribute',ctypes.c_bool,[P,U,S,ctypes.c_char_p]),('GetAttributeByteLength',S,[P,U]),('CopyAttribute',None,[P,U,P])):
    f=getattr(L,'decoder'+n); f.restype=r; f.argtypes=a
def draco(b):
    d=L.decoderCreate(); buf=ctypes.create_string_buffer(b,len(b))
    try:
        assert L.decoderDecode(d,buf,len(b))
        assert L.decoderReadIndices(d,5125); n=L.decoderGetIndicesByteLength(d); o=ctypes.create_string_buffer(n); L.decoderCopyIndices(d,o); idx=np.frombuffer(o.raw,np.uint32).copy()
        got=[]
        for a,t in ((0,b'VEC3'),(2,b'VEC2')):
            assert L.decoderReadAttribute(d,a,5126,t),a
            n=L.decoderGetAttributeByteLength(d,a); o=ctypes.create_string_buffer(n); L.decoderCopyAttribute(d,a,o); got.append(np.frombuffer(o.raw,np.float32).reshape(-1,int(t[3:4])).copy())
        return got[0],got[1],idx.reshape(-1,3)
    finally: L.decoderRelease(d)
def load(path):
    b=open(path,'rb').read(); ver=b[8:12].decode()
    lods=None
    if ver[0] in '67':
        i=13
        while i<len(b):
            tag,v,n=b[i:i+8],*struct.unpack_from('<II',b,i+8); body=b[i+16:i+16+n]; i+=16+n
            if tag==b'COREMESH':
                if v==2:
                    m,=struct.unpack_from('<I',body); p,uv,f=draco(body[4:4+m])
                else:
                    nv,=struct.unpack_from('<I',body); a=np.frombuffer(body,np.uint8,nv*40,4).reshape(nv,40); p=a[:,:12].copy().view('<f4'); uv=a[:,24:32].copy().view('<f4'); nf,=struct.unpack_from('<I',body,4+nv*40); f=np.frombuffer(body,'<u4',nf*3,8+nv*40).reshape(-1,3)
            elif tag==b'LODS\0\0\0\0':
                _,_,k=struct.unpack_from('<HBI',body); lods=struct.unpack_from(f'<{k}I',body,7)
    elif ver[0] in '2345':
        h=struct.unpack_from('<H',b,13)[0]; q=13
        if ver[0]=='2': _,vs,fs,nv,nf=struct.unpack_from('<HBBII',b,q); nl=0; nb=0
        elif ver[0]=='3': _,vs,fs,_,nl,nv,nf=struct.unpack_from('<HBBHHII',b,q); nb=0
        else: _,_,nv,nf,nl,nb=struct.unpack_from('<HHIIHH',b,q); vs,fs=40,12
        q+=h; a=np.frombuffer(b,np.uint8,nv*vs,q).reshape(nv,vs); p=a[:,:12].copy().view('<f4'); uv=a[:,24:32].copy().view('<f4'); q+=nv*vs
        if nb: q+=nv*8
        f=np.frombuffer(b,'<u4',nf*3,q).reshape(-1,3); q+=nf*12
        if nl: lods=struct.unpack_from(f'<{nl}I',b,q)
    elif ver[0]=='1':
        import re
        v=np.array([[float(x) for x in t.split(',')] for t in re.findall(r'\[([^\]]*)\]',b.decode())]).reshape(-1,3,3,3); return (v[:,:,0]*(.5 if ver=='1.00' else 1)).astype(np.float32),(v[:,:,2,:2]*(1,-1)+(0,1)).astype(np.float32)
    else: raise ValueError(ver)
    if lods and len(lods)>1 and lods[1]: f=f[:lods[1]]
    f=f[(f<len(p)).all(1)]
    return p[f],uv[f]
