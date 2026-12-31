# The arm editor

Every weapon as the game draws it, in first person and on a body in third person (the switch at the top, or T), its arms posed by hand. For the user; what they save is read back by Claude.

    python3 tools/arm_editor/start.py            reads what changed, starts the tool, opens its page (safe to run twice)
    python3 tools/arm_editor/start.py --stop     stops it
    python3 tools/arm_editor/prepare.py [--all]  only reads the weapons again (also the page's "Reload the models")
    python3 tools/arm_editor/to_hold.py [--third] [names]   the saved arms (or third person) as holds, each run through the game's own code

`ARM_EDITOR_DATA=<folder> ARM_EDITOR_PORT=<port>` run it on another folder: for its own tests, never on the user's `arms/`. It serves the page's files from `web/` as they are on the disk, so a change to them is live at the next reload: work in a copy while the user has it open.

It serves 127.0.0.1 only (port 8377, or the next free one). Nothing in `src` is written.

## How an arm is held

The hand point is on the weapon and says where the arm is; the shoulder point only turns the arm about it. The rest is `ViewmodelController`'s: a block 1 : 3, its hand end a little past the hand point.
One hold is drawn held and aimed, so an edit shows in both. `web/pose.js` is that code line for line; `check.mjs` holds it against where the game's code really draws each part (`prepare.py` runs it: under 0.002 studs).
Change `build`, `armFrame` or `place` in the client and `pose.js` (and `client_fields.py`) must follow: the check says so.

The remade guns (`game.py`, `REMADE`) come from `Assets/models/GunRemakes/<Name>/` or `Assets/models/GunSources/<Name>/` (`hold.py`, `out/`), the rest from the game, with the holds and sights that wait for it in `round-rivals/round47_src/holds.py` (`game.py`, `WAITING`). A gun whose own `hand.py` changes `try_hold.py` (`tried`: the Heavy Sniper's fades its `Barrel` too when aimed) is read with that one.
The remade tools that pose themselves (`remade_tools.py`) have no hold of their own: their new model is built from its bake into `data/models/`, on the game's hold. A new model on the old one's box keeps its `signature`, so what is saved on it stands.
A tool that poses itself with a NEW pose that waits for the game (`game.py`, `WAITING_MOTIONS`: the Double Axe had one, 2026-12-30) is drawn from that motion file and hold. Its arms are judged and saved like any other's; `in_game.py` says it is off the page until the pose is in `src`, and then its entry goes, and its hands' offsets with it (they are in the motion's own pose by then: `HOME` in `axeMotion`): its `saved.json` entry is left with no `changes` and a newer `at`, or the page lays them on twice.
Not in first person: Eye Book, Whip, Boulder (their own controllers move them; `game.py`, `LEFT_OUT`).

Copy and Paste (`web/copy.js`) put one weapon's hold on others: the shoulders, the hands' offsets from each weapon's own grips, the roll, the weapon's place and tilt. The arms' thickness (so their length), the size, the kick and the sights stay the target's: the user's word, 2026-12-28. "What to paste" has a tick for each NUMBER the panel shows (`ROWS` in `copy.js`; "only the forward and right but not up"), kept over a reload; the word over a column or before a row ticks all of it. A number not ticked reads the same after the paste. The numbers a paste changed are lit for six seconds, and a weapon that already had the same settings is told of (all pistols start with one hold, and most long guns in third person): "Pasted" over nothing changed read as a paste that did not work.

**A hand's numbers and its point are where the arm is DRAWN** (`drawnHand` in `pose.js`), not the hold's own hand point: the game pushes the arm off that point, away from the gun, by `Stand` or by its thickness (0.12 studs on the Pistol, up to 0.38 on the hand weapons). Told by the hidden point, the Flare Gun and the Pistol had the same numbers and different arms ("even though they have the same parameters"). `Stand` itself is never pasted; the drawn place is.
Pasting leaves the arms' thickness alone unless its own tick, off at first and not in "Tick all", is on.

First person's **Weapon** (the green point, `Grip`; aimed without sights `FocusGrip`) moves the gun with both hands on it. Guns are lined up by their BARRELS: one with its grip far under it (the Flare Gun, 0.27 studs lower than the Pistol's) has its hands lower with the very same hold, and no paste of the hold changes that. "Same spot on screen" with Weapon place ticked moves the gun until its right hand is where the copied one is (`withGun`).

**One hold on many weapons** (the user, 2026-12-29: the Pistol's on the Flare Gun, Hand Crossbow, Multi Pistol, Revolver and UZI, "not changing the weapon position, only how its held with the hands"): the copied shoulders and roll, the right hand
at a height on the weapon's OWN handle that leaves its back in sight, along the handle's slant, and the left hand off the right by the copied step times the arms' thickness over the copied ones' (0.44 of a thickness out, 0.28 down). A plain paste keeps a weapon's own height, wrong or not.

`/tmp` full ("Disk quota exceeded") leaves weapons on their last data: run `prepare.py` with `TMPDIR` on the real disk.

`drive.mjs`: the page in a headless Chrome with real clicks, on a copy of the files, for tests and pictures.

**As one file, no server** (the user, 2026-12-29: "as an .html like we've done with the sounds webpages"): `python3 tools/arm_editor/page.py` packs the page, its models and what is saved into `Assets/models/Guns/preview/viewmodel/arms/Arm_editor.html` and opens it. It saves in the browser; SEND TO CLAUDE copies the changed weapons as JSON.
When that text is pasted: write it to a file, `page.py take <file>`, then into each `hold.py`, then `page.py` again. The server (`start.py`) still works the old way.

## What is saved

`Assets/models/Guns/preview/viewmodel/arms/`: `saved.json` (the file as it was before each save is in `earlier/`), `unsaved.json` (edits not saved yet, also in the browser), `data/` (made by `prepare.py`).
Third person's edits that are not saved yet are in `unsaved_third.json`. Under `weapons`, by the gun's `Name`:

- `changes`: the `THoldShape` fields that differ from what the weapon had. `newFields`: those of them `src` cannot read yet.
- `hold`: the whole hold with the changes in, for `OWN_HOLDS` or a `hold.py`. Angles are radians, lengths studs at the drawn size.
- `points`, for `Left` and `Right`: `handInHandleSpace` (guns), `handInViewHeld` / `handInViewAimed` and the arm's centre in the view (+x right, +y up, -z ahead of the eye), `shoulderInHoldSpace` (the hold's `Left` / `Right`), `thickness`, `length`, `handEndPastPoint`, `rollRadians`.
- `signature`: the hold and hand points it was made on; the page says when they have changed since.

## Whether the game holds them so

`python3 tools/arm_editor/in_game.py ["<weapon>" ...]`: `src` and the served models as they are, against what the page shows and what is saved. Every weapon under 0.002 studs.

## The fields first person needs in `src`

`client_fields.py` has each as an exact replacement in `ViewmodelController.luau`, used on a copy; make the same change in `src` when a hold needs one.

| Field | What it does |
| --- | --- |
| `LeftAhead`, `RightSide`, `RightAhead`, `ScopeDrop` | **in `src` since 2026-12-30** (a tool that poses itself reads its right hand's three; its left hand's are not in `src`) |
| `RightRoll` | **in `src` since 2026-12-30**: the right arm turned about its length, as `LeftRoll` |
| `LeftArm` | the left arm's own `Arm` (nil: `Arm`) |
| `Arm` without a `Fist` | scales the arms of a hold sized by depth too |
| the Side, Drop and Ahead fields on a tool that poses itself | move its hands off the points its own motion gives |
| `ScopeDrop` | not the editor's: the Sniper's, in its `hold.py` and `try_hold.py` |

## Third person

The body, both arms and the weapon standing still and aimed ahead at any pitch: `BodyPoseController`'s `Motion.Pose` and `Aim.Hold`, and for a tool that poses itself its controller's `animate`, line for line in `web/body.js`. `body.luau` and `body.py` run the real controllers offline (their effects and sounds quiet) at level, 40 up and 35 down; `check_body.mjs` holds the page against that (under 0.002 studs and 0.1 degrees), as the game has it and with a made-up hold through the fields below. Change one of those files and `body.js` must follow: the check says so.
A body in the game also has its idle animation under this (the head and the legs), which is not drawn. A tool that poses itself is drawn as its motion had it at rest when it was read (it sways a little by itself).

Every weapon of first person is in it, and the Eye Book to look at only. `body.py`, `LEFT_OUT`, `VIEW_ONLY`. Not in it, and what it would take:

- **Whip**: its lash is one skin on 19 bones that `whipLash` bends every frame, and the page draws only stiff meshes. The bones' frames at rest read out by `body.luau`, and the lash drawn as a three.js `SkinnedMesh` with its bake's weights (`Lash.json`).
- **Boulder**: its rock is put together over the palm by `boulderFx` from the model's pieces, on the Gargoyle's effect templates, which `body.luau` keeps quiet. That module run for real there (as `GunRemakes/Boulder`'s films do) until the rock is whole, and each piece's frame read out.

**What is saved is for that weapon in third person alone.** `Hands` and `Barrel` in a weapon's data are first person's too, and a hold (`Tune.HOLDS.Rifle`) is many weapons', so neither is ever the place for it. `thirdPerson` in `saved.json`, by `Name`: `changes`, `hold` (whole), `newFields`, `signature` as above; `handInHandleSpace`; `framesAimedLevel` (each part's frame in the root's space, what `to_hold.py --third` compares).

The fields third person needs in `src`, exact replacements in `client_fields.py` (from "third person" on), used on a copy:

| Where | What |
| --- | --- |
| `BodyPoseController/Tune.luau` `OWN_HOLDS`, read first in `init.luau`'s `equip` | a gun's whole `THold` by its `Name`, in place of its `Hold`'s |
| `THold.Right`, `THold.Left` (`Types.luau`, `Aim.luau`) | that hand moved along the gun off its own point, in its Handle's space; the gun stays |
| `Utils/ownHolds.luau` (new), asked by each tool's controller in `animate` | a tool that poses itself, by its `Name`: `Move` (the palm, torso space), `Turn` (about the palm), `Right`, `Left` (a hand along the tool). First person's `pose` does not ask it |

`Grip`, `Blade`, `Drop`, `Tilt`, `HeadRoll` are the game's own. `EmotesController/Bodies` asks `HOLDS` only for whether a tool is a gun, so it needs no change; the shop's `Stage/Show/Hero.luau` has the Frog Launcher's hold copied as numbers.

`web/three/` is three.js 0.170.0 (MIT, its LICENSE beside it).
