"""Reads a place dump (tools/lobby/dump.luau's JSON) as a tree: paths, subtrees and world boxes. Shared by layout.py."""
import json
import math


class Dump:
    def __init__(self, path):
        data = json.load(open(path))
        self.place = data["place"]
        self.list = data["list"]
        self.children = {}
        for index, entry in enumerate(self.list, 1):
            self.children.setdefault(entry["p"], []).append(index)

    def path(self, index):
        names = []
        while index:
            names.append(self.list[index - 1]["n"])
            index = self.list[index - 1]["p"]
        return ".".join(reversed(names))

    def find(self, dotted):
        """Every index whose path is `dotted` (names repeat)."""
        return [i for i in range(1, len(self.list) + 1) if self.path(i) == dotted]

    def subtree(self, index):
        out, stack = [], [index]
        while stack:
            current = stack.pop()
            out.append(current)
            stack.extend(self.children.get(current, []))
        return out

    def box(self, index):
        low, high = [math.inf] * 3, [-math.inf] * 3
        for i in self.subtree(index):
            entry = self.list[i - 1]
            if "cf" not in entry or "s" not in entry:
                continue
            cf, size = entry["cf"], entry["s"]
            for sx in (-0.5, 0.5):
                for sy in (-0.5, 0.5):
                    for sz in (-0.5, 0.5):
                        lx, ly, lz = sx * size[0], sy * size[1], sz * size[2]
                        point = (
                            cf[0] + cf[3] * lx + cf[4] * ly + cf[5] * lz,
                            cf[1] + cf[6] * lx + cf[7] * ly + cf[8] * lz,
                            cf[2] + cf[9] * lx + cf[10] * ly + cf[11] * lz,
                        )
                        for axis in range(3):
                            low[axis] = min(low[axis], point[axis])
                            high[axis] = max(high[axis], point[axis])
        return low, high


if __name__ == "__main__":
    import sys

    dump = Dump(sys.argv[1])
    depth = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    for root in dump.find(sys.argv[2]):
        def show(index, level):
            low, high = dump.box(index)
            entry = dump.list[index - 1]
            size = len(dump.subtree(index))
            if low[0] != math.inf:
                where = " x %.0f..%.0f y %.0f..%.0f z %.0f..%.0f" % (low[0], high[0], low[1], high[1], low[2], high[2])
            else:
                where = ""
            print("  " * level + f"{entry['n']} [{entry['c']}] {size}{where}")
            if level < depth:
                for child in dump.children.get(index, []):
                    show(child, level + 1)
        show(root, 0)
