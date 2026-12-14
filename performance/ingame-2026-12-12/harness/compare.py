"""Selected timers side by side from raw-<tag>.txt captures (profile.client.luau lines).
    python3 compare.py <tag> <tag> ... [-- timer substring ...]"""
import re, sys
args = sys.argv[1:]
tags, names = (args[:args.index("--")], args[args.index("--") + 1:]) if "--" in args else (args, [])
def load(tag):
    d, head = {}, ""
    for l in open(f"raw-{tag}.txt"):
        l = l.strip()
        m = re.match(r"PROF \S+ self ([\d.]+) incl ([\d.]+) n ([\d.]+) (.*)$", l)
        if m: d[m.group(4).strip()] = (float(m.group(1)), float(m.group(2)))
        if " frames " in l and "mean" in l and not head: head = l.split(" ", 2)[2]
        r = re.search(r"rebuildMs ([\d.]+)", l)
        if r: d["REBUILD ms/212"] = (float(r.group(1)), float(r.group(1)))
    return d, head
data = [load(t) for t in tags]
for t, (_, head) in zip(tags, data): print(f"{t:>8}: {head}")
names = names or ["Fill tiled casters", "performUpdateCoordinateFrame", "updateInstancedClusters2", "FastClusters",
                  "updateGeometry", "Main|upload", "Id_Opaque", "Main|Prepare", "PrepareBound", "Main|Perform",
                  "queryOcclusion", "updateBones", "EnemiesRender", "REBUILD"]
for n in names:
    keys = sorted({k for d, _ in data for k in d if n in k})
    for k in keys:
        print(f"{k[:60]:<60}" + "".join(f"{d.get(k, (0, 0))[0]:>8.3f}/{d.get(k, (0, 0))[1]:<7.3f}" for d, _ in data))
