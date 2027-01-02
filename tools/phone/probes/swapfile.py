# variant.py <out> <script file> <old> <new> ...: the published test Game (g113b.rbxl) with text swapped inside named scripts' sources, the rest byte for byte
import sys, struct, subprocess, pathlib
sys.path.insert(0,'tools'); import publish_test as P
S=pathlib.Path('/tmp/claude-1000/s/883586138682/scratchpad'); out,*rest=sys.argv[1:]
c=(S/__import__('os').environ.get('BASE','g113b.rbxl')).read_bytes(); swaps=[]
for i in range(0,len(rest),2): swaps.append((pathlib.Path(rest[i]).read_bytes(),pathlib.Path(rest[i+1]).read_bytes()))
new=bytearray(c[:32]); at=32; hits=0
while at+16<=len(c):
    name,packed,size=struct.unpack_from('<4sII',c,at); n=packed or size; body=c[at+16:at+16+n]; whole=c[at:at+16+n]; at+=16+n
    if name==b'PROP':
        raw=subprocess.run(['zstd','-dcq'],input=body,capture_output=True,check=True).stdout if packed and body[:4]==b'\x28\xb5\x2f\xfd' else (P.unlz4(body,size) if packed else body)
        if raw[4:14]==struct.pack('<I',6)+b'Source':
            was=raw
            for a,b in swaps:
                A=struct.pack('<I',len(a))+a; hits+=raw.count(A); raw=raw.replace(A,struct.pack('<I',len(b))+b)
            if raw!=was:
                (S/'chunk').write_bytes(raw); z=subprocess.run(['zstd','-q','-c',str(S/'chunk')],capture_output=True,check=True).stdout
                whole=struct.pack('<4sIII',b'PROP',len(z),len(raw),0)+z
    new+=whole
    if name==b'END\0': break
assert hits==len(swaps),hits; (S/out).write_bytes(new+c[at:]); print(out,len(new),'swapped',hits)
