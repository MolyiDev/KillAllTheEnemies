#!/usr/bin/env python3
"""Writes the words the code translates itself as a CSV for the game's cloud localization table (Creator Hub,
Localization, the table, Update via CSV), and checks how they are written.

    python3 tools/localization/extract.py [out.csv]     (from the repo root; default tools/localization/out/sources.csv)
    python3 tools/localization/extract.py --check        (only the checks; fails on a fault)

What goes in: every literal given to `Translate.T`, `Translate.F` or `Translate.Mark` (or a local `T`, `F` taken from
them); every literal a client file or a Shared Core gives a word field (Text, Title, Word, Caption...: a lettered piece
translates its own words through T, the engine's capture never sees them) or `:Set(...)`; every literal in capitals in
those files (the UI's words: "PLAY", "WAVE REACHED"); and every record's Name, Description, Short, Title, Goal, Story
and Text under src/Global/Data plus the Names in the Shared Cores, each Name in capitals too (drawn upper-cased). A word
set on a label the engine translates is listed as well: uploaded early, it is translated before a player first sees it.
Uploading fills only blank rows and keeps every translation already there.

Checks: a template built in the call (`T("WAVE " .. n)`, an interpolated string) instead of F's gaps, and an F whose
values do not name every gap of its template.
"""
import csv
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
STRING = r'"((?:[^"\\\n]|\\.)*)"'
CALL = re.compile(r'\b(?:Translate\.)?(T|F|Mark)\(\s*' + STRING + r'\s*([,)]|\.\.)')
BUILT = re.compile(r'\b(?:Translate\.)?(T|F)\(\s*(`[^`]*\{|"[^"]*"\s*\.\.)')
FIELD = re.compile(r'^\s*(Name|Description|Short|Title|Goal|LetGo|Story|Text)\s*=\s*' + STRING + r'\s*,', re.M)
CORE_NAME = re.compile(r'\bName\s*=\s*' + STRING)
WORD_FIELD = re.compile(
    r'\b(Text|Title|Subtitle|Word|Words|Caption|Label|Hint|Message|Line|Foot|Tag|Back|Body|Info|Kind|Sub|Note|Prompt'
    r'|Header|Heading|Button|Action|Reason|Short|Long|Placeholder|PlaceholderText)\s*=\s*' + STRING)
SET_CALL = re.compile(r':Set\(\s*' + STRING)
CAPITALS = re.compile(r'"([A-Z0-9][A-Z0-9 ,.!?\'%+\-:/&#()]*)"')
# Literal shapes that are never words: an instance or key name, a path, an id, a rich-text colour.
NOT_WORDS = re.compile(r"^(rbxasset|http|#|[A-Z]{1,2}$|[A-Z0-9]+[_/.][A-Z0-9_/.]+$)")
GAP = re.compile(r"\{(\w+)\}")


def unescape(text):
    return bytes(text, "utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8")


def luau_files(*patterns):
    for pattern in patterns:
        yield from glob.glob(os.path.join(ROOT, pattern), recursive=True)


def uses_translate(text):
    return "GlobalClient.UI.Translate" in text or "Translate.T" in text or "Translate.F" in text


def values_after(text, start):
    """The keys of the table literal after an F call's template, or None when it is not a literal."""
    rest = text[start:start + 600]
    match = re.match(r"\s*\{", rest)
    if not match:
        return None
    depth, end = 0, None
    for index, char in enumerate(rest):
        if char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                end = index
                break
    if end is None:
        return None
    body = rest[match.end():end]
    return set(re.findall(r"(?:^|[,{\s])(\w+)\s*=", body))


def collect():
    """({source: where it was found}, [fault lines]) for the whole tree."""
    sources = {}
    faults = []
    for path in luau_files("src/**/*.luau"):
        text = open(path, encoding="utf-8").read()
        if not uses_translate(text):
            continue
        where = os.path.relpath(path, ROOT)
        for match in BUILT.finditer(text):
            line = text.count("\n", 0, match.start()) + 1
            faults.append(f"{where}:{line}: a template built in the call: give F one with gaps ({{name}})")
        for match in CALL.finditer(text):
            kind, literal = match.group(1), unescape(match.group(2))
            line = text.count("\n", 0, match.start()) + 1
            if match.group(3) == "..":
                continue
            sources.setdefault(literal, f"{where}:{line}")
            if kind == "F":
                after = text.find(",", match.end() - 1) + 1 if match.group(3) == "," else -1
                keys = values_after(text, after) if after > 0 else None
                missing = set(GAP.findall(literal)) - keys if keys is not None else set()
                if missing:
                    faults.append(f"{where}:{line}: F({literal!r}) gives no value for {', '.join(sorted(missing))}")

    def is_word(literal):
        letters = len(re.findall(r"[A-Za-z]", literal))
        if letters < 2 or NOT_WORDS.search(literal):
            return False
        # A pixel picture's row ("999BBB88"), a run of one character, or a name in humps (CrowdVoice) is no word.
        if re.search(r"(.)\1{3}", literal) or len(re.findall(r"\d", literal)) > letters:
            return False
        return not re.fullmatch(r"[A-Z][a-z]+(?:[A-Z][a-z0-9]*)+", literal)

    for path in luau_files("src/*/Client/**/*.luau", "src/*/Shared/Core/*.luau", "src/Global/Shared/Core/*.luau"):
        if "/ConsoleUI/" in path or "/AdminUI/" in path or "DebugInfo" in path or "/Stories/" in path:
            continue
        text = open(path, encoding="utf-8").read()
        where = os.path.relpath(path, ROOT)
        for pattern in (WORD_FIELD, SET_CALL):
            for match in pattern.finditer(text):
                literal = unescape(match.groups()[-1])
                if is_word(literal):
                    sources.setdefault(literal, where)
        # A template a Shared Core fills after the client's translate (MapsCore.RequirementText, TricksCore.Text).
        if "/Shared/Core/" in path:
            for match in re.finditer(STRING, text):
                literal = unescape(match.group(1))
                if GAP.search(literal) and is_word(literal):
                    sources.setdefault(literal, where)
        for match in CAPITALS.finditer(text):
            literal = unescape(match.group(1))
            if is_word(literal) and re.search(r"[A-Z]{2}", literal):
                sources.setdefault(literal, where)

    for path in luau_files("src/Global/Data/**/*.luau"):
        text = open(path, encoding="utf-8").read()
        where = os.path.relpath(path, ROOT)
        for match in FIELD.finditer(text):
            field, literal = match.group(1), unescape(match.group(2))
            sources.setdefault(literal, where)
            if field == "Name":
                sources.setdefault(literal.upper(), where)
    for path in luau_files("src/Global/Shared/Core/*.luau", "src/*/Shared/Core/*.luau"):
        text = open(path, encoding="utf-8").read()
        where = os.path.relpath(path, ROOT)
        for match in CORE_NAME.finditer(text):
            literal = unescape(match.group(1))
            if is_word(literal):
                sources.setdefault(literal, where)
                sources.setdefault(literal.upper(), where)

    return sources, faults


def example_of(literal):
    """What the table shows a translator for a template: its gaps as words (WAVE {wave} -> WAVE WAVE)."""
    return re.sub(GAP, lambda gap: gap.group(1).upper(), literal) if GAP.search(literal) else ""


def main():
    arguments = sys.argv[1:]
    is_check = "--check" in arguments
    arguments = [argument for argument in arguments if argument != "--check"]
    out = arguments[0] if arguments else os.path.join(ROOT, "tools/localization/out/sources.csv")
    sources, faults = collect()

    for fault in faults:
        print(fault)
    if is_check:
        print(f"{len(sources)} sources, {len(faults)} faults")
        sys.exit(1 if faults else 0)

    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", newline="", encoding="utf-8") as file:
        writer = csv.writer(file)
        writer.writerow(["Key", "Source", "Context", "Example"])
        for literal in sorted(sources):
            writer.writerow(["", literal, "", example_of(literal)])
    print(f"{len(sources)} sources -> {os.path.relpath(out, ROOT)}, {len(faults)} faults")
    sys.exit(1 if faults else 0)


if __name__ == "__main__":
    main()
