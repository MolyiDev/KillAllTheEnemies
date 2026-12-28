#!/usr/bin/env python3
"""Walks the screen that is up in a Studio playtest with a real controller (studio_pad.py) and judges every move by what is on
the screen: right has to land on what is at the right, and so on. From the repo root, the pad's marker on the screen first:

    python3 tools/studio_pad.py lobby Right 2          (open something: ORDERS)
    python3 tools/studio_pad_walk.py lobby [seconds]   (45 unless said; "whole screen" once every way was tried from every button)
    python3 tools/studio_pad_walk.py lobby 45 --hud    (Select's cursor, which walks every layer at once)

It says where a press went the wrong way, far off to the side, past a nearer button, nowhere with something there, or out of the
window, which buttons were never reached, and where the stick's four diagonals went. Open a screen for the FIRST time in a visit:
it is still being built then, and that is when the marker and the fence were lost (UI.md, "Every move lands where it is pushed")."""
import re
import sys
import time
from collections import deque

from studio_mcp import PLACES, Studio
from studio_pad import KEYS, Pad

STATE = """local GS=game:GetService("GuiService") local LP=game:GetService("Players").LocalPlayer
local function short(d) return (d:GetFullName():gsub("^Players%.[^.]+%.PlayerGui%.","")) end
local function rect(d) local p,z=d.AbsolutePosition,d.AbsoluteSize
 return math.round(p.X),math.round(p.Y),math.round(z.X),math.round(z.Y) end
local function isDrawn(g) while g and not g:IsA("LayerCollector") do
  if g:IsA("GuiObject") and (not g.Visible or g:IsA("CanvasGroup") and g.GroupTransparency>.95) then return false end
  g=g.Parent end return g~=nil and g.Enabled end
local at=GS.SelectedObject local root=at and (HUD and LP.PlayerGui or at:FindFirstAncestorWhichIsA("LayerCollector"))
local all={} for _,d in if root then root:GetDescendants() else {} do
 if (d:IsA("GuiButton") or d:IsA("TextBox")) and d.Selectable and d.AbsoluteSize.X>4 and isDrawn(d) then
  local list=d:FindFirstAncestorWhichIsA("ScrollingFrame") all[#all+1]={short(d),list and short(list) or "",rect(d)} end end
return {at=at and short(at),rect=at and {rect(at)},all=all}"""
WAYS = {"Right": (1, 0), "Left": (-1, 0), "Down": (0, 1), "Up": (0, -1)}


def name(path):
    """A fade moves its content between two parents: one name for both."""
    return re.sub(r"(Still|Fading)\b", "", path) if path else None


def tail(path):
    return ".".join((path or "nothing").split(".")[-3:])[-48:]


def middle(rect):
    return rect[0] + rect[2] / 2, rect[1] + rect[3] / 2


def gap(a, b, way):
    """From a's edge to b's along `way`, and how much of a row or column they share."""
    axis = 0 if way[0] else 1
    other = 1 - axis
    ahead = way[axis] > 0
    along = b[axis] - (a[axis] + a[axis + 2]) if ahead else a[axis] - (b[axis] + b[axis + 2])
    return along, min(a[other] + a[other + 2], b[other] + b[other + 2]) - max(a[other], b[other])


def nearest(start, rects, here, way, among):
    best = None
    size = 3 if way[0] else 2
    for path in among:
        if path == here:
            continue
        along, shared = gap(start, rects[path], way)
        if along >= -6 and shared > 0.3 * min(start[size], rects[path][size]) and (best is None or along < best[0]):
            best = along, path
    return best


class Walk:
    def __init__(self, studio, pad, is_hud=False):
        self.studio, self.pad, self.is_hud = studio, pad, is_hud
        self.code = f"local HUD={'true' if is_hud else 'false'} {STATE}"
        self.look()

    def look(self):
        state = self.studio.luau(self.code, "Client")
        self.at = name(state.get("at"))
        self.rect = state.get("rect")
        self.rects = {name(entry[0]): entry[2:] for entry in state["all"]}
        self.lists = {name(entry[0]): entry[1] for entry in state["all"]}

    def judge(self, way, here, start, rects, lists):
        to, own = self.at, lists.get(here)
        peers = [path for path in rects if lists[path] == own]
        best = nearest(start, rects, here, way, peers)
        if not best and (to == here or lists.get(to) != own):
            best = nearest(start, rects, here, way, rects)
        if to == here:
            return f"NOWHERE, with {tail(best[1])} {best[0]:.0f} px that way" if best else None
        if to is None:
            return "THE SELECTION WAS LOST"
        if not self.is_hud and to.split(".")[0] != here.split(".")[0]:
            return f"OUT OF THE WINDOW, onto {tail(to)}"
        end = rects.get(to)
        if end is None:
            # Built or scrolled in by the press: where it would have stood before the list moved.
            moved = self.rects.get(here) or start
            end = [self.rect[0] - moved[0] + start[0], self.rect[1] - moved[1] + start[1], *self.rect[2:]]
        (ax, ay), (bx, by) = middle(start), middle(end)
        along = (bx - ax) * way[0] + (by - ay) * way[1]
        aside = abs(by - ay) if way[0] else abs(bx - ax)
        distance, shared = gap(start, end, way)
        if along <= 2:
            return f"THE WRONG WAY, onto {tail(to)}"
        if best and best[1] != to and (shared <= 0 or distance > best[0] + 20):
            return f"PAST {tail(best[1])} ({best[0]:.0f} px, straight on), onto {tail(to)}"
        if not best and shared <= 0 and aside > 2.2 * along and own != lists.get(to) and not to.endswith(".Exit"):
            return f"OFF TO THE SIDE ({along:.0f} px along, {aside:.0f} aside), onto {tail(to)}"
        return None

    def run(self, seconds):
        if not self.at:
            raise SystemExit("nothing is selected: open a screen with the pad first")
        end, moves, count, faults, seen, met = time.time() + seconds, {}, 0, [], {self.at}, set(self.rects)
        while time.time() < end:
            way = self.next_way(moves)
            if not way:
                break
            here, start, rects, lists = self.at, self.rect, self.rects, self.lists
            self.pad.press(way, 60)
            time.sleep(0.13)
            self.look()
            count += 1
            fault = None if way in moves.setdefault(here, {}) else self.judge(WAYS[way], here, start, rects, lists)
            if fault:
                faults.append(f"{tail(here)}  {way}: {fault}")
            moves[here][way] = self.at
            if not self.at:
                break
            seen.add(self.at)
            met |= set(self.rects)
        else:
            print("out of time: not every way was tried")
        missed = sorted(path for path in met - seen if self.is_hud or path.split(".")[0] in {s.split(".")[0] for s in seen})
        print(f"{count} moves, {len(seen)} buttons reached, {len(faults)} wrong")
        for fault in faults:
            print("  " + fault)
        if missed:
            print(f"  never reached ({len(missed)}): {', '.join(tail(path) for path in missed[:20])}")

    def next_way(self, moves):
        """A way not tried from here, else the first step towards the nearest button with one."""
        queue, known = deque([(self.at, None)]), {self.at}
        while queue:
            path, first = queue.popleft()
            untried = [way for way in WAYS if way not in moves.get(path, {})]
            if untried:
                return first or untried[0]
            for way, to in moves[path].items():
                if to and to not in known:
                    known.add(to)
                    queue.append((to, first or way))
        return None

    def diagonals(self):
        for one, two in (("LSup", "LSright"), ("LSdown", "LSright"), ("LSdown", "LSleft"), ("LSup", "LSleft")):
            here, start = self.at, self.rect
            keys = [KEYS[one], KEYS[two]]
            self.pad.send("user_keyboard_input", [
                *({"action": "keyDown", "key_code": key} for key in keys),
                {"action": "wait", "wait_time_ms": 90},
                *({"action": "keyUp", "key_code": key} for key in keys),
            ])
            time.sleep(0.3)
            self.look()
            if not self.at:
                return
            (ax, ay), (bx, by) = middle(start), middle(self.rect)
            print(f"  stick {one[2:]} and {two[2:]}: {tail(here)} -> {tail(self.at)} ({bx - ax:.0f}, {by - ay:.0f} px)")


def main():
    words = [word for word in sys.argv[1:] if word != "--hud"]
    if not words or words[0] not in PLACES:
        raise SystemExit(__doc__)
    studio = Studio(PLACES[words[0]])
    if studio.mode() != "Play":
        raise SystemExit("start a playtest first")
    walk = Walk(studio, Pad(studio), "--hud" in sys.argv)
    walk.run(float(words[1]) if len(words) > 1 else 45)
    walk.diagonals()


if __name__ == "__main__":
    main()
