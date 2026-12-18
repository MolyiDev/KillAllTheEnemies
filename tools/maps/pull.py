"""A map out of the Game place open in Studio, as a model file, to read, render and measure it offline:

    python3 tools/maps/pull.py <Map in ServerStorage.Maps> <out.rbxm>"""
import base64
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import PLACES, Studio

# An answer much longer than this comes back cut short.
SLICE = 60000


def main(argv):
    if len(argv) != 2:
        raise SystemExit(__doc__)
    studio = Studio(PLACES["game"])
    size = studio.luau(f"""shared.__mapPull = game:GetService("SerializationService"):SerializeInstancesAsync({{ game.ServerStorage.Maps["{argv[0]}"] }})
return buffer.len(shared.__mapPull)""")
    data = b""
    for offset in range(0, size, SLICE):
        data += base64.b64decode(studio.luau(f"""local piece = buffer.create(math.min({SLICE}, buffer.len(shared.__mapPull) - {offset}))
buffer.copy(piece, 0, shared.__mapPull, {offset}, buffer.len(piece))
return buffer.tostring(game:GetService("EncodingService"):Base64Encode(piece))"""))
    studio.luau("shared.__mapPull = nil")
    studio.close()
    with open(argv[1], "wb") as handle:
        handle.write(data)
    print(f"{argv[1]}: {len(data)} bytes")


if __name__ == "__main__":
    main(sys.argv[1:])
