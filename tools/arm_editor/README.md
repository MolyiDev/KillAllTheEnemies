# The arm editor

Every weapon in first person as the game draws it, its two arms posed by hand. For the user; what they save is read back by Claude.

    python3 tools/arm_editor/start.py            reads what changed, starts the tool, opens its page (safe to run twice)
    python3 tools/arm_editor/start.py --stop     stops it
    python3 tools/arm_editor/prepare.py [--all]  only reads the weapons again (also the page's "Reload the models")
    python3 tools/arm_editor/to_hold.py [names]  the saved arms as holds, each run through the game's own code

It serves 127.0.0.1 only (port 8377, or the next free one). Nothing in `src` is written.

## How an arm is held

The hand point is on the weapon and says where the arm is; the shoulder point only turns the arm about it. The rest is `ViewmodelController`'s: a block 1 : 3, its hand end a little past the hand point.
One hold is drawn held and aimed, so an edit shows in both. `web/pose.js` is that code line for line; `check.mjs` holds it against where the game's code really draws each part (`prepare.py` runs it: under 0.002 studs).
Change `build`, `armFrame` or `place` in the client and `pose.js` (and `client_fields.py`) must follow: the check says so.

The nine remade guns come from `Assets/models/GunSources/<Name>/` (`hold.py`, `out/`), the rest from the game, with the holds and sights that wait for it in `round-rivals/round47_src/holds.py` (`game.py`, `WAITING`). Not in it: Eye Book, Whip, Boulder (their own controllers move them and do not run offline; `game.py`, `LEFT_OUT`).

## What is saved

`Assets/models/Guns/preview/viewmodel/arms/`: `saved.json` (the file as it was before each save is in `earlier/`), `unsaved.json` (edits not saved yet, also in the browser), `data/` (made by `prepare.py`).
Under `weapons`, by the gun's `Name`:

- `changes`: the `THoldShape` fields that differ from what the weapon had. `newFields`: those of them `src` cannot read yet.
- `hold`: the whole hold with the changes in, for `OWN_HOLDS` or a `hold.py`. Angles are radians, lengths studs at the drawn size.
- `points`, for `Left` and `Right`: `handInHandleSpace` (guns), `handInViewHeld` / `handInViewAimed` and the arm's centre in the view (+x right, +y up, -z ahead of the eye), `shoulderInHoldSpace` (the hold's `Left` / `Right`), `thickness`, `length`, `handEndPastPoint`, `rollRadians`.
- `signature`: the hold and hand points it was made on; the page says when they have changed since.

## The fields `src` does not have

`client_fields.py` has each as an exact replacement in `ViewmodelController.luau`, used on a copy; make the same change in `src` when a hold needs one.

| Field | What it does |
| --- | --- |
| `LeftAhead` | the left hand forward along the gun, beside `LeftSide` and `LeftDrop` (`try_hold.py` has it too) |
| `RightSide`, `RightAhead` | the right hand left of the gun's middle and forward, beside `RightDrop` |
| `RightRoll` | the right arm turned about its length, as `LeftRoll` |
| `LeftArm` | the left arm's own `Arm` (nil: `Arm`) |
| `Arm` without a `Fist` | scales the arms of a hold sized by depth too |
| the Side, Drop and Ahead fields on a tool that poses itself | move its hands off the points its own motion gives |
| `ScopeDrop` | not the editor's: the Sniper's, in its `hold.py` and `try_hold.py` |

`web/three/` is three.js 0.170.0 (MIT, its LICENSE beside it).
