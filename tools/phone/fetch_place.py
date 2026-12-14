"""Downloads a place's latest saved version (Studio's save_place makes one; it is what a publish of that Studio ships)
and dumps every script in it, to see what code a version carries. Needs ROBLOX_OPEN_CLOUD_KEY in .env (asset read)
and lune.

    python3 tools/phone/fetch_place.py <placeId> <out dir>
"""
import gzip
import json
import pathlib
import subprocess
import sys
import urllib.request

from restart import key

HERE = pathlib.Path(__file__).resolve().parent
DUMP = """
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")
local game = roblox.deserializePlace(fs.readFile(process.args[1]))
local out, count = process.args[2], 0
local function walk(instance, path)
	for _, child in instance:GetChildren() do
		local at = path .. "/" .. child.Name
		if child:IsA("LuaSourceContainer") then
			fs.writeDir(out .. path)
			fs.writeFile(out .. at .. ".luau", child.Source)
			count += 1
		end
		walk(child, at)
	end
end
for _, service in game:GetChildren() do
	walk(service, "/" .. service.Name)
end
print(count, "scripts")
"""


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    place, out = sys.argv[1], pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    request = urllib.request.Request(
        f"https://apis.roblox.com/asset-delivery-api/v1/assetId/{place}", headers={"x-api-key": key()}
    )
    found = json.load(urllib.request.urlopen(request, timeout=30))
    location = found.get("location") or (found.get("locations") or [{}])[0].get("location")
    data = urllib.request.urlopen(location, timeout=120).read()
    if data[:2] == b"\x1f\x8b":
        data = gzip.decompress(data)
    place_file = out / f"{place}.rbxl"
    place_file.write_bytes(data)
    script = out / "dump.luau"
    script.write_text(DUMP)
    subprocess.run(["lune", "run", str(script), str(place_file), str(out / "scripts")], check=True)
    print(f"{len(data)} bytes -> {place_file}")


if __name__ == "__main__":
    main()
