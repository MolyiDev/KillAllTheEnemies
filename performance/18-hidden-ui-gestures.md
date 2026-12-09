# Hidden UI that keeps animating: the classes screen's tab switches (2026-12-08)

**Question.** Switching the classes screen's tabs (CLASSES, EQUIPMENT, COSMETICS) hitched for about half a second.
What runs, and why?

**Answer.**
- **Every gesture on the equipment pages is worked out from one clock against the screen's stamps** (`state.Now`
  against `ShownAt`, `ModeAt`, `SectionAt`, `TabAt`, `SlotAt`).
  - A tab change stamps them, so every panel built on that clock dealt itself in again, drawn or not.
  - That included the locker under EQUIPMENT, every body place's grid but the picked one, and the locker's COLORS,
    ADJUST and OUTFITS.
- **A hidden panel still costs script work and property writes, even though it is not laid out.**
  - Its writes include its UIScales.
  - `TextSizeController` re-caps every label under a UIScale that changes (`MaxTextSize`).
  - `PixelSnap` re-snaps every stroke under it (`Thickness`).
  - So one animated scale on a big panel rewrites everything inside it, every frame of the motion.
- **The fix is a clock per drawn thing** (`EquipmentController/Parts.WhileOn`).
  - It is the same state, but its `Now` runs only while the thing is drawn.
  - Otherwise `Now` reads a time far past any stamp, so every gesture is over and nothing is written.
  - The page tabs use `Parts.ForMode`, gated by their show rule. The locker's grids, sections and tab rows use their own
    `Visible` rule.

## Measured

Lobby playtest, Studio on Linux under Wine. Frame times come from `RenderStepped`. Writes are `Changed` events on
every instance of the `Classes` ScreenGui (Absolute* and TextBounds are left out). The census ran separately, because
its handlers cost time of their own.

| Switch | Old: frames over 20 ms, ms past 16.7 | Fixed |
| --- | --- | --- |
| EQUIPMENT to COSMETICS | 25, 277 ms | 8, 124 ms |
| COSMETICS to EQUIPMENT | 26, 270 ms | 12, 127 ms |
| CLASSES to EQUIPMENT | (writes only) | 5, 89 ms |

| Switch | Old writes | Fixed |
| --- | --- | --- |
| CLASSES to EQUIPMENT | 12,168 (Thickness 3,075, MaxTextSize 1,519) | 7,756 (Thickness 1,330) |
| EQUIPMENT to COSMETICS | 11,281 | 6,704 |

On the old code, 6,700 of the 16,200 writes in one CLASSES to EQUIPMENT census went to the hidden locker.

Script profile (`ScriptProfilerService`, 4 kHz, a 4 s window holding one EQUIPMENT to COSMETICS switch):

| | Old | Fixed |
| --- | --- | --- |
| vide re-evaluating | 151 ms | 70 ms |
| `Scrollbar.measure`, reading `AbsoluteSize` (forces a layout) | 32 ms | 14 ms |

## Round 2: the constant cost and the rest of the switch

Script profile, 4 s idle on COSMETICS, the stage copy in a dress of 44 pieces (32 of them moving):

| | Before | After |
| --- | --- | --- |
| Worn pieces' joints (`EquipmentWearController` frame) | 309 ms (`JointInstance.C1` 191) | 48 ms |
| Body pose joint writes (`JointInstance.C0`) | 39 ms | 17 ms |

- **A joint's `C1` or `C0` write solves the body's whole assembly again.**
  - Measured on the 51-part stage assembly: 4.7 us a write. A `Motor6D.Transform` write costs 0.23 us; a 2-part
    assembly's `C1` costs 0.96 us.
  - Worn pieces are now held by `Motor6D`s (`equipmentPieces.Attach`). Their `C1` stays at rest, and what moves
    them writes `Transform` (`Move`, `MoveAt`).
  - Checked: over 200 random cases the new placement matches the old to 0.000002 studs.
- **`BodyPoseController` writes a `C0` only when it has moved (`FuzzyEq`, 1e-4).** That covers the root, hips,
  neck and gun grip.
  - It also no longer poses a body a scene hides, or a player's body more than 300 studs from the camera (about
    13 px tall at 1080p).
  - The stage copies are exempt from the distance test, since a story stands them in a ViewportFrame.
- **`EquipmentWearController` no longer steps the joints of a stage copy waiting hidden.**
- **jabby loads only in Studio.** Once required, its loop runs every frame on every client and the server: about
  0.27 ms a client frame.
- **`Scrollbar.measure` reads everything before it writes**, and takes its scale from `PixelSnap.Scale` instead of
  reading `AbsoluteSize`.
  - Reading `AbsoluteSize` after a write forces the whole ScreenGui to lay out.
  - Its 14 to 32 ms a switch left the profile.
- **`TextSizeController` and `PixelSnap` read each UIScale's `Scale` once per change, not once per label or
  stroke.** `TextSizeController` also writes a cap only when its rounded value changes.
- **Entering COSMETICS after both rounds:** vide 78 ms in the window (151 at the start). The worst frame was 26 ms,
  against 8 ms idle in the same session.

## What is left

- **The visible panels' own deal-in:** vide evaluating what is on screen.
- **The Phylactery's soul flame:** about 40 us a frame for one wearer. It flickers by resizing its MeshPart, and a
  size write on a part welded into a dressed body costs 37 to 40 us once a frame. A lone part costs 7 us.
  - The flicker is 6% at 6.5 Hz, which needs a write nearly every frame to stay smooth.
- **`LobbyController`'s per-frame `update`:** about 0.1 ms, many small checks.
- **Roblox's own CoreScripts:** voice chat metering, Rodux.

## Method, and its traps

- **The script profiler**, `ScriptProfilerService`, works from a Client `execute_luau`:
  - Every call takes the player first: `ClientStart(player, hz)`, `ClientStop(player)`,
    `ClientRequestData(player)`.
  - The answer comes on `OnNewData`.
  - Parse its JSON with `HttpService:JSONDecode`, not `DeserializeJSON`. The deserialized nodes lose
    `FunctionIds`, so no time can be put on a function.
  - Raw durations are microseconds. A node's `NodeIds` are its children, and self-time is total minus children.
- **Simulated mouse input:**
  - `user_mouse_input` with an `instance_path` centres on big buttons but missed a small tab.
  - With x and y, the pointer landed 81 px below the y given (this Studio window).
- **Screenshots:** `screen_capture` during these playtests sometimes drew the UI over a black world, with no
  ViewportFrame pictures. A read of the viewports showed them present and opaque.
