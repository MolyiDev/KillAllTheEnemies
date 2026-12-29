"""The scripts of a binary place file (.rbxl), read and replaced where they lie: every other byte of the file stays as it was.
Never write a place back with lune's serializePlace: it left out 97 property blocks and 7 classes of the Game (2026-12-29)."""
import itertools
import struct
from compression import zstd

SCRIPTS = ("ModuleScript", "LocalScript", "Script")
ZSTD = b"\x28\xb5\x2f\xfd"


def _lz4(data):
    out, at = bytearray(), 0
    while at < len(data):
        token = data[at]
        at += 1
        length = token >> 4
        if length == 15:
            more = 255
            while more == 255:
                more = data[at]
                at += 1
                length += more
        out += data[at:at + length]
        at += length
        if at >= len(data):
            break
        back = data[at] | data[at + 1] << 8
        at += 2
        length = token & 15
        if length == 15:
            more = 255
            while more == 255:
                more = data[at]
                at += 1
                length += more
        for _ in range(length + 4):
            out.append(out[-back])
    return bytes(out)


def _summed(data, count):
    """`count` ints as the format keeps them: their bytes interleaved, zigzagged, each the difference from the last."""
    values = ((data[i] << 24) | (data[count + i] << 16) | (data[2 * count + i] << 8) | data[3 * count + i] for i in range(count))
    return list(itertools.accumulate((v >> 1) ^ -(v & 1) for v in values))


def _strings(data):
    found, at = [], 0
    while at < len(data):
        length = struct.unpack_from("<I", data, at)[0]
        found.append(data[at + 4:at + 4 + length])
        at += 4 + length
    return found


class Place:
    def __init__(self, data):
        self.head, self.blocks = data[:32], []
        at = 32
        while at < len(data):
            packed, whole = struct.unpack_from("<II", data, at + 4)
            end = at + 16 + (packed or whole)
            self.blocks.append(data[at:end])
            at = end
        classes, names, parents, self._sources = {}, {}, {}, {}
        for index, block in enumerate(self.blocks):
            kind = block[:4]
            if kind not in (b"INST", b"PROP", b"PRNT"):
                continue
            body = self._body(block)
            if kind == b"PRNT":
                count = struct.unpack_from("<I", body, 1)[0]
                parents = dict(zip(_summed(body[5:], count), _summed(body[5 + 4 * count:], count)))
                continue
            one, length = struct.unpack_from("<II", body)
            name, rest = body[8:8 + length].decode(), body[8 + length:]
            if kind == b"INST":
                classes[one] = (name, _summed(rest[5:], struct.unpack_from("<I", rest, 1)[0]))
            elif name == "Name":
                names.update(zip(classes[one][1], (each.decode("utf8", "replace") for each in _strings(rest[1:]))))
            elif name == "Source" and classes[one][0] in SCRIPTS:
                self._sources[index] = [body[:9 + length], _strings(rest[1:]), classes[one][1]]
        self._at = {}
        for index, (_, _, refs) in self._sources.items():
            for place, ref in enumerate(refs):
                path, one = [], ref
                while one != -1:
                    path.append(names[one])
                    one = parents[one]
                self._at.setdefault(".".join(reversed(path)), []).append((index, place))
        self._changed = set()

    @staticmethod
    def _body(block):
        packed, data = struct.unpack_from("<I", block, 4)[0], block[16:]
        if not packed:
            return data
        return zstd.decompress(data) if data[:4] == ZSTD else _lz4(data)

    def _find(self, path):
        found = self._at.get(path, [])
        if len(found) > 1:
            raise SystemExit(f"{path}: {len(found)} scripts of that name")
        return found[0] if found else None

    def paths(self):
        return list(self._at)

    def source(self, path):
        """The script's text; None: there is no such script."""
        at = self._find(path)
        return self._sources[at[0]][1][at[1]].decode() if at else None

    def set_source(self, path, text):
        index, place = self._find(path)
        self._sources[index][1][place] = text.encode()
        self._changed.add(index)

    def data(self):
        blocks = list(self.blocks)
        for index in self._changed:
            head, sources, _ = self._sources[index]
            body = head + b"".join(struct.pack("<I", len(each)) + each for each in sources)
            packed = zstd.compress(body, level=9)
            blocks[index] = b"PROP" + struct.pack("<III", len(packed), len(body), 0) + packed
        return self.head + b"".join(blocks)
