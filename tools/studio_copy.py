"""Copies instances from one Studio's place to another's (the lobby's map into the AFK world), through Studio's MCP.

The source Studio serializes them (SerializationService, the binary model format), the bytes cross as base64 a slice
at a time through this script (never through a chat), and the target Studio deserializes them under the parent asked
for, replacing a child of the same name. Edit mode in both, and save the target after. From the repo root:

    python3 tools/studio_copy.py lobby afk Workspace.Lobby Workspace ReplicatedStorage.Effects ReplicatedStorage

Arguments after the two places are pairs: the instance's path in the source, its new parent's path in the target."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio_mcp import PLACES, Studio

BASE64 = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "luau", "base64.luau")).read()
# Bytes a call carries back or forth (a third more as base64).
SLICE = 45_000
FIND = """local function find(path)
	local parts = string.split(path, ".")
	local node = game:GetService(parts[1])
	for i = 2, #parts do node = node and node:FindFirstChild(parts[i]) end
	return node
end
"""


def studio_for(place):
    return Studio(PLACES.get(place.lower()) or int(place))


def copy(source, target, path, parent):
    size = source.luau(FIND + f"""
local node = find("{path}")
assert(node, "no {path} in the source")
shared.__studioCopy = game:GetService("SerializationService"):SerializeInstancesAsync({{ node }})
return buffer.len(shared.__studioCopy)""")
    target.luau(f"shared.__studioCopy = buffer.create({size})\nreturn true")
    for offset in range(0, size, SLICE):
        count = min(SLICE, size - offset)
        text = source.luau(BASE64 + f"\nreturn encode(shared.__studioCopy, {offset}, {count})")
        target.luau(BASE64 + f'\ndecodeInto("{text}", shared.__studioCopy, {offset})\nreturn true')
    name = path.split(".")[-1]
    result = target.luau(FIND + f"""
local parent = find("{parent}")
assert(parent, "no {parent} in the target")
local made = game:GetService("SerializationService"):DeserializeInstancesAsync(shared.__studioCopy)
shared.__studioCopy = nil
local old = parent:FindFirstChild("{name}")
if old then old:Destroy() end
for _, instance in made do instance.Parent = parent end
return #made""")
    source.luau("shared.__studioCopy = nil\nreturn true")
    print(f"{path} -> {parent}: {size} bytes, {result} root(s)")


def main(argv):
    if len(argv) < 4 or len(argv) % 2:
        raise SystemExit(__doc__)
    source, target = studio_for(argv[0]), studio_for(argv[1])
    for studio in (source, target):
        if studio.mode() != "Edit":
            raise SystemExit("both Studios must be in Edit")
    pairs = argv[2:]
    for index in range(0, len(pairs), 2):
        copy(source, target, pairs[index], pairs[index + 1])
    source.close()
    target.close()


if __name__ == "__main__":
    main(sys.argv[1:])
