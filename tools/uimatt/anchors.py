#!/usr/bin/env python3
"""Every piece of UI that grows about its top left corner (UI.md, "Nothing that grows is left on the default anchor").

    python3 tools/uimatt/anchors.py [sizes] [listed] [path ...]      (from the repo root; every UI file by default)

Reads the source: a piece grows when it holds a UIScale, and it must then say its AnchorPoint, in its own props or in the
helper that builds it. `sizes` lists those whose Size is a function as well (most are laid out once), and `listed`
those a list places (only a centred list grows them from their middle): read those. Exits 1 when one does not. A piece whose corner IS the point says why on the line of its
Size or UIScale, or the one over it: `-- corner: <reason>` (a bar's fill, a root laid out by its scale).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ["src/Global/Client", "src/Lobby/Client", "src/Game/Client", "src/Lobby/FirstShared", "src/Game/FirstShared",
           "src/Global/FirstShared"]
OPEN, CLOSE = "({[", ")}]"
# Names whose corner is the point wherever they are: a bar's fill and what trails it, a root laid out by its scale.
CORNER = re.compile(r"Fill|Trail|Ghost|Charge|Fuse|Root|Scaled|Scrim|Wash|Content|Shade|Burn")
HELPERS = {}
SIZES = "sizes" in sys.argv
# Those a list places, to read by hand: only a centred list grows them from their middle.
LISTED = "listed" in sys.argv


def helpers():
    """Every function that builds a piece, by its name, and whether it says an AnchorPoint of its own."""
    for base in DEFAULT:
        for path in (ROOT / base).rglob("*.luau"):
            code = blank(path.read_text())
            for match in re.finditer(r"function ([\w.]+)\(", code):
                end = code.find("\nend", match.end())
                key = (str(path) if "." not in match[1] else "") + match[1]
                HELPERS[key] = HELPERS.get(key, False) or "AnchorPoint" in code[match.end() : end]


def blank(text):
    """The source with its comments and strings' insides blanked out, every character kept in place."""
    out = list(text)
    i = 0
    while i < len(text):
        if text.startswith("--[[", i) or text.startswith("[[", i):
            end = text.find("]]", i)
            end = len(text) if end < 0 else end + 2
        elif text.startswith("--", i):
            end = text.find("\n", i)
            end = len(text) if end < 0 else end
        elif text[i] in "\"'`":
            end = i + 1
            while end < len(text) and text[end] != text[i] and text[end] != "\n":
                end += 2 if text[end] == "\\" else 1
            end = min(end + 1, len(text))
        else:
            i += 1
            continue
        for k in range(i, end):
            if out[k] != "\n":
                out[k] = " "
        i = end
    return "".join(out)


def tables(code):
    """(start, end) of every brace pair, and the innermost one round each place."""
    stack, pairs = [], []
    for i, c in enumerate(code):
        if c == "{":
            stack.append(i)
        elif c == "}" and stack:
            pairs.append((stack.pop(), i))
    return sorted(pairs)


def own(code, start, end):
    """The table's text with everything nested in it blanked: its own keys alone."""
    out, depth = [], 0
    for c in code[start + 1 : end]:
        if c in CLOSE:
            depth -= 1
        out.append(c if depth == 0 or c == "\n" else " ")
        if c in OPEN:
            depth += 1
    return "".join(out)


def builder(code, at):
    """The function whose call the table opening at `at` is an argument of."""
    depth = 0
    for i in range(at - 1, -1, -1):
        if code[i] in CLOSE:
            depth += 1
        elif code[i] in OPEN:
            if depth == 0:
                name = re.search(r"([\w.]+)$", code[max(i - 80, 0) : i]) if code[i] == "(" else None
                return name[1] if name else None
            depth -= 1
    return None


def audit(path):
    text = path.read_text()
    if "AnchorPoint" not in text and "UIScale" not in text and "Size = function" not in text:
        return []
    code = blank(text)
    pairs = tables(code)
    lines = text.split("\n")
    found = []

    def round_(at):
        best = None
        for start, end in pairs:
            if start < at < end and (best is None or start > best[0]):
                best = (start, end)
        return best

    def note(at, table, why):
        line = text.count("\n", 0, at)
        if any("-- corner: " in lines[k] for k in (line - 1, line) if k >= 0):
            return
        mine = own(code, *table)
        if re.search(r"\bAnchorPoint\s*=", mine):
            return
        # A layout, a constraint or a spec handed to a builder is no piece of UI.
        head = text[max(table[0] - 60, 0) : table[0]]
        kind = re.search(r'create\("(\w+)"\)\($', head)
        if kind and kind[1].startswith("UI"):
            return
        call = builder(code, table[0])
        if call and (HELPERS.get(call) or HELPERS.get(str(path) + call)):
            return
        # Placed by a list: its anchor is ignored, and a centred row grows from its middle.
        if re.search(r"\bLayoutOrder\s*=", mine):
            if LISTED:
                found.append((line + 1, "listed", call or "?", "?", False))
            return
        name = re.search(r'\bName\s*=\s*["`]([^"`]*)', text[table[0] : table[1]])
        if name and CORNER.search(name[1]):
            return
        found.append((line + 1, why, (kind[1] if kind else re.split(r"\s", head.strip())[-1][-40:]), name[1] if name else "?",
                      bool(re.search(r"\bprops\b", mine))))

    for match in re.finditer(r'create\("UIScale"\)', text):
        if code[match.start()] != "c":
            continue
        table = round_(match.start())
        if table:
            note(match.start(), table, "UIScale")
    for match in re.finditer(r"(?<![\w.])Size = function\(", code):
        table = round_(match.start())
        if table:
            note(match.start(), table, "Size")
    return found


def main():
    helpers()
    roots = [ROOT / p for p in ([a for a in sys.argv[1:] if a not in ("sizes", "listed")] or DEFAULT)]
    total = 0
    for root in roots:
        for path in sorted(root.rglob("*.luau")) if root.is_dir() else [root]:
            if "TopbarPlus" in path.parts or not path.exists():
                continue
            for line, why, kind, name, has_props in audit(path):
                if why == "Size" and not SIZES:
                    continue
                total += 1
                props = "  (takes props: its caller may say it)" if has_props else ""
                print(f"{path.relative_to(ROOT)}:{line}  {why:7} {kind}  {name}{props}")
    print(f"{total} grow about their top left corner")
    sys.exit(1 if total else 0)


main()
