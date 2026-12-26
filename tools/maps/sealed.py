"""Takes out of a built map the blocks sealed inside its rock: no air a player can be in reaches any of their faces (Maps.md 18).

    python3 tools/maps/sealed.py SpiderCave            # says which, changes nothing
    python3 tools/maps/sealed.py SpiderCave --remove   # and takes them out of the Game place open in Studio; save it after

Run after import.py, which brings them back. Edit mode. The air is flooded from the spawn on a half-stud grid; what is see-through
seals nothing. Never taken: `Earth` (the ground under a thin floor, which the holes are cut into), a hole's Lid, anything
within BY_HOLE studs of one, a block with children. The flood is run again without them and must not have grown."""
import collections
import ctypes
import os
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import Studio  # noqa: E402

GAME = 113327793187086
GRID = 0.5
BY_HOLE = 16
FLOOD = """
#include <stdlib.h>
#include <stdint.h>
int64_t flood(uint8_t*s,int64_t nx,int64_t ny,int64_t nz,int64_t from){int64_t*st=malloc(nx*ny*nz*8),t=0,n=0;s[from]=2;st[t++]=from;
while(t){int64_t c=st[--t],z=c%nz,y=(c/nz)%ny,x=c/(nz*ny);n++;
#define P(ok,d) if(ok){int64_t q=c+(d);if(!s[q]){s[q]=2;st[t++]=q;}}
P(z>0,-1)P(z<nz-1,1)P(y>0,-nz)P(y<ny-1,nz)P(x>0,-nz*ny)P(x<nx-1,nz*ny)}free(st);return n;}
"""
READ = """local map = game.ServerStorage.Maps.%s
local out, at = {}, 0
for _, part in map:GetDescendants() do
	if not part:IsA("Part") then continue end
	at += 1
	if at <= %d or at > %d then continue end
	local c = { part.CFrame:GetComponents() }
	for i = 1, 12 do c[i] = string.format("%%.4f", c[i]) end
	table.insert(out, table.concat({ part.Parent.Name .. "/" .. part.Name, #part:GetChildren(), table.concat(c, ","), string.format("%%.4f,%%.4f,%%.4f,%%.2f", part.Size.X, part.Size.Y, part.Size.Z, part.Transparency) }, ","))
end
local spawn = map.SpawnLocation.Position
return at .. "," .. spawn.X .. "," .. spawn.Y .. "," .. spawn.Z .. "\\n" .. table.concat(out, "\\n")"""


def read(studio, name):
    rows, at = [], 0
    while True:
        head, *lines = studio.luau(READ % (name, at, at + 600), "Edit").splitlines()
        rows += lines
        at += 600
        count, *spawn = head.split(",")
        if at >= int(count):
            assert len(rows) == int(count), (len(rows), count)
            return rows, np.array(spawn, float)


def main(name, remove):
    library = os.path.join(tempfile.mkdtemp(), "flood.so")
    subprocess.run(["gcc", "-O2", "-shared", "-fPIC", "-x", "c", "-", "-o", library], input=FLOOD.encode(), check=True)
    fill = ctypes.CDLL(library).flood
    fill.restype = ctypes.c_int64
    studio = Studio(GAME)
    rows, spawn = read(studio, name)
    cells = [r.split(",") for r in rows]
    names = [c[0] for c in cells]
    v = np.array([c[1:] for c in cells], float)
    kids, at, turn, half, clear = v[:, 0], v[:, 1:4], v[:, 4:13].reshape(-1, 3, 3), v[:, 13:16] / 2, v[:, 16]
    reach = (np.abs(turn) * half[:, None, :]).sum(2)
    rock, lids = clear == 0, np.array([n.endswith("/Lid") for n in names])
    stage = (clear < 1) & (reach.max(1) < 500)
    low = (at - reach)[stage].min(0) - 12
    shape = np.ceil(((at + reach)[stage].max(0) + 12 - low) / GRID).astype(int)

    def air(without):
        solid = np.zeros(shape, np.uint8)
        for i in np.where(rock)[0]:
            if i in without:
                continue
            a = np.maximum(np.floor((at[i] - reach[i] - low) / GRID).astype(int), 0)
            b = np.minimum(np.ceil((at[i] + reach[i] - low) / GRID).astype(int) + 1, shape)
            if (b <= a).any():
                continue
            x, y, z = np.meshgrid(*[low[k] + (np.arange(a[k], b[k]) + 0.5) * GRID - at[i][k] for k in range(3)], indexing="ij", sparse=True)
            within = True
            for k in range(3):
                within = within & (np.abs(x * turn[i][0, k] + y * turn[i][1, k] + z * turn[i][2, k]) <= half[i][k] + 0.01)
            solid[a[0]:b[0], a[1]:b[1], a[2]:b[2]] |= within
        start = np.floor((spawn + [0, 8, 0] - low) / GRID).astype(int)
        assert solid[tuple(start)] == 0, "the spawn is in rock"
        size = fill(solid.ctypes.data_as(ctypes.c_void_p), *[ctypes.c_int64(int(n)) for n in shape], ctypes.c_int64(int(np.ravel_multi_index(start, shape))))
        return solid == 2, size

    open_air, size = air(set())
    near = open_air.copy()
    for k in range(3):
        a, b = [slice(None)] * 3, [slice(None)] * 3
        a[k], b[k] = slice(1, None), slice(None, -1)
        near[tuple(a)] |= open_air[tuple(b)]
        near[tuple(b)] |= open_air[tuple(a)]

    def is_seen(i):
        for k in range(3):
            others = [o for o in range(3) if o != k]
            p, q = np.meshgrid(*[np.linspace(-0.98, 0.98, max(3, int(half[i][o] * 2 / GRID) + 1)) * half[i][o] for o in others])
            for side in (-1, 1):
                spots = np.zeros((p.size, 3))
                spots[:, k], spots[:, others[0]], spots[:, others[1]] = side * (half[i][k] + 0.3), p.ravel(), q.ravel()
                cell = np.floor((spots @ turn[i].T + at[i] - low) / GRID).astype(int)
                if ((cell < 0) | (cell >= shape)).any() or near[cell[:, 0], cell[:, 1], cell[:, 2]].any():
                    return True
        return False

    holes = at[lids][:, [0, 2]]
    sealed = [
        i for i in np.where(rock & ~lids & (kids == 0))[0]
        if not names[i].endswith("/Earth")
        and not (len(holes) and (np.abs(holes - at[i][[0, 2]]) <= half[i].max() + BY_HOLE).all(1).any())
        and not is_seen(i)
    ]
    after = air(set(sealed))[1]
    print(name, len(names), "blocks,", len(sealed), "sealed:", dict(collections.Counter(names[i] for i in sealed)), "| air", size, "->", after)
    assert after == size, "taking them out opens something: nothing done"
    if not remove or not sealed:
        return
    wanted = ",".join('{"%s",%s}' % (names[i], ",".join("%.4f" % n for n in (*at[i], *(half[i] * 2)))) for i in sealed)
    print(studio.luau("""local map, found = game.ServerStorage.Maps.%s, {}
for _, one in { %s } do
	local at, size, hit = Vector3.new(one[2], one[3], one[4]), Vector3.new(one[5], one[6], one[7]), nil
	for _, part in map:GetDescendants() do
		if not part:IsA("Part") or found[part] or part.Parent.Name .. "/" .. part.Name ~= one[1] then continue end
		if (part.Position - at).Magnitude < 0.001 and (part.Size - size).Magnitude < 0.001 then hit = part break end
	end
	if not hit then return one[1] .. " not found: nothing taken" end
	found[hit] = true
end
local count = 0
for part in found do part:Destroy() count += 1 end
return count .. " taken out"
""" % (name, wanted), "Edit"))


main(sys.argv[1], "--remove" in sys.argv)
