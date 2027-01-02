# First-person guns

How a gun is held in first person (`ViewmodelController`), and how to add or fix one without a round of guessing. **Before
touching any hold: sections 1, 27 (the method, step by step) and 28 (sights); a melee weapon: 20 and 29.** Section 7 is the gun worn across the back, 8 the
same grips in third person, 9 the aim, 10 a model not yet in the game, 11 to 26 each self-posed or special hold. Base FOV 70
(the player's own is a setting, 60 to 100: section 4, "Another field of view").

**Two kinds of hold live side by side until every gun has been redone** (state: `Assets/models/Guns/preview/viewmodel/round-rivals/
README.md`). REDONE: it has a `Fist` (the Pistol in `OWN_HOLDS`, `Heavy`, `Launcher`); copy these. OLD: no `Fist` (`Rifle`, `Pistol`,
`Cannon`, `Shark`, `Frog`): their numbers, their thick left arm and their thin right one are what is being replaced. Never
copy one, never tune one: redo the gun by section 27.

## 1. The picture to hit

Settled with the user on 2026-12-26, against a Rivals video of every weapon (`references/Rivals120FovAllWeapons.mp4`, 120 FOV) and
the photos of the real guns. Judge every gun held AND with the right click.

- **The hand HOLDS the grip**: the handle is inside the fist, never touched by its side. Look at the model from its side first
  and find each handle: a top handle, a trigger grip, a front grip.
- **A forearm lies LEVEL and runs along the view, seen from above.** Extend both edges of the reference's arm: they meet at the
  crosshair. An arm that stands up from the bottom of the screen is wrong ("not even how they are in the handgun").
- **A pistol**: both arms straight ahead side by side, the left one lower, a third of it showing, tilted a little with its outer
  edge up.
- **A long gun**: the right arm is hidden under the gun; the left comes from the bottom of the screen, a little from the left and
  from below, to the front grip. It passes beside or under the magazine and the drum, never through them.
- **An arm goes to the left only as far as it must** ("I don't like how the arms go too much to the left").
- **The two arms never go through each other**, nor an arm through the gun.
- **Arms are one Minecraft box** (as BeACastleLord's: `ARM_LENGTH_RATIO` 3 times as long as thick), both of a gun the same, at the
  gun's own scale (`ARM_SCALE`): sized any other way the gun looks massive. On a thin gun that is too thick: about 1.5 to 2.2 times
  the gun's body is right, and the AK-47 at 2.8 was sent back (`Arm` 0.75 there).
- **An arm is cut off, never endless: the same 1 : 3 box in every hold and every swing, as BeACastleLord's** (the user, 2026-12-30: "I want them to be cutted out ... I don't like them being super large"). At rest and aimed its cut end
  sits under the bottom edge; in a swing or a stab it may come into the view, and that is right. Nothing hides it: no longer arm (`ArmLong` is gone from the code), no rig pulled nearer on a wide view.
- **The gun leaves the crosshair and the crowd free**: its tip ends a little under and right of the crosshair. Too big on screen =
  further away (`Grip.Z` more negative) or a smaller `Scale`.
- **Always held, as in Counter-Strike and Valorant**: no run pose, the gun ready at every moment. `Utils/viewMotion` has every move (raise,
  sway, step, lean, landing, kick), all springs, a feel a hold, so one cuts into another and no loop starts over. Rivals is the
  reference for where hands go, not a thing to copy whole: its run swing was liked and still refused ("a 100% copy of rivals").
- **Third person is not touched for first person's sake** (the Rocket Launcher's is "cheff kiss"): what first person alone needs is a
  field of its hold (`LeftAhead`, `RightDrop`), never a change to the gun's `Hands` or its model.

## 2. What each gun carries (its data file)

`src/Global/Data/Weapons/<Gun>.luau`, all shares of the BUILT gun's box (after `buildGunTool` scales and turns it):

| Field | Meaning |
| --- | --- |
| `Hold` | `Rifle`, `Pistol`, `Heavy` (handles on top, carried low), `Launcher` (on the shoulder), or a special hold (section 4 on) |
| `Hands.Right`, `Hands.Left` | where each hand closes: X = share of the length from the BACK, Y = share of the height from the BOTTOM |
| `Barrel` | share of the height, from the bottom, where the barrel's axis runs |
| `LeftHandOn` | the moving piece the left hand holds and goes with (`"Pump"`, `"Break"`): Models.md section 20 |
| `Skins` | its other looks, each a model with its own `Hands`, `Barrel` and `Fx` (Models.md section 20): check each as a gun of its own, by its Tool's name |
| `IsFlipped` | the model's long axis points backwards. A model with a `Muzzle` points at it and needs none, unless its `Muzzle` is behind the middle of its box: the front is the side of the box's middle the `Muzzle` is on (the Fireball, section 13) |
| `PitchDeg` | roll about the barrel, for a model built on its side |

Which grip each hand takes:

- **Rifle:** right on the pistol grip, left under the handguard (lowered by the hold's `LeftDrop`).
- **Pistol:** both on the grip, left a little lower. A gun as short as the UZI is a pistol even with a stock
  (shouldered, it sat against the chest).
- **Heavy:** right on the rear handle, left on the TOP carry handle. A handle across the gun looks like a thin post
  from the side: look at a three-quarter view before deciding it is a sight.
- **Launcher:** right on the trigger grip, left on a fore grip AHEAD of it, 1.3 studs or more apart. A grip behind the
  trigger's (a real RPG-7's) does not work on an R6 body in third person (section 10); tried for first person and put back.

## 3. Adding or fixing a gun

1. Put the model in `Assets/models/Guns/<Rarity folder>/<ModelName>.rbxm` and write its data file with a first guess
   for `Hands` and `Barrel` (copy a gun of the same hold; for a model we built, work them out from its own numbers:
   Models.md sections 18 and 19; a pack gun's are printed by `GunSources/BlockyPack/bake.py`). A second gun in a tier
   needs a `Price` above 0. A gun firing another gun's effect kit from a different model needs its own look in `gunFx`
   (Models.md section 19).
2. `tools/ree/guns.sh "<gun Name>"` from the repo root (missing meshes are fetched through Open Cloud,
   `gunmeshes.py`). It writes `Assets/models/Guns/preview/viewmodel/check/<Name>.png`: the side view over two
   first-person frames.
3. Read the side view: one grid line per tenth of the box (white 0 and 1, yellow the half), red ball the right hand,
   blue the left, green line the barrel. Move the numbers until each ball is ON its grip and the green line runs down
   the barrel's middle. Muzzle on the picture's left = the model is backwards: set or remove `IsFlipped`.
4. Run again and read the first-person frames against section 1 (the red cross is the crosshair).
5. Right on its side view but wrong in first person: the HOLD is wrong. Give the gun a hold of its own in `OWN_HOLDS`, by section
   27; a shared hold moved for one gun moves every other.
6. Motion (raise, look, shots, walk, jump, a free cursor's aim, the upgrade flourish):
   `MESHES=Assets/models/Guns/meshes tools/ree/viewmodel.sh "<gun Name>" <model file> <out dir>`; a fifth argument
   `'"Debug":true'` prints how far each moving piece of the copy is off its rest. A skin is filmed by its Tool's name
   (`"<gun> (<skin>)"`) and its own model file.
7. Measure it for the back (section 7) whenever its model or `Length` changes.
8. Look at it in third person (section 8): `tools/ree/bodyposeall.sh "<gun Name>"`.
9. Code that reads the held tool asks `wornLooks` (`ModelOf`, `ToolDescendants`, `CloneTool`), never `tool.Model`,
   `tool:GetDescendants()` or `tool:Clone()`: the Tool's model is drawn outside the character while held
   (`Workspace.HeldLooks`), Models.md section 64.

## 4. The holds (`HOLDS` in `ViewmodelController`)

Camera space: +X right, +Y up, -Z forward. At FOV 70 a point is on screen while `|y / depth| < 0.70` and
`|x / depth| < 1.245`.

| Field | Meaning |
| --- | --- |
| `Scale` | the copy's size against the Tool |
| `Grip` | where the barrel line passes at the right hand's depth |
| `Cant` | resting pitch (X, up), yaw (Y, inward) and roll (Z), radians |
| `FocusGrip`, `FocusCant` | `Grip` and `Cant` with the aim held (section 9): nearer the middle, squarer to the view |
| `Right`, `Left` | the shoulders. ONLY A DIRECTION from the hand (the arm's length is its own). Far behind the hand (Z 8) for a level forearm; X and Y then turn it by a few degrees each |
| `LeftDrop`, `LeftSide` | lower the left hand, or move it left of the gun's middle, so the arm sits beside the gun |
| `Back`, `Climb` | how far a shot pushes the gun back and tips it up |
| `Reach` | (optional) the hold is drawn this many times as far from the eye as a gun's, at full size: its sway, bob and raise grow by it (so on screen they are a gun's), and so do the placed arm's thickness and hand end |
| `Fist` | (optional) how far past the grip the hand's end is, in arm widths: the grip is in the fist and the arms are at the gun's scale. `Arm` makes them thicker or thinner, `RightDrop` lowers the right hand, `Stand` moves both off the barrel's line. Without it the arms are the old kind |
| `LeftAhead` | (optional) studs the left hand is further ahead than its mark, in first person alone. Comes with the AK-47, Grenade Launcher and Freeze Ray: not in `src` before them |
| `SightReach` | (optional) a model with a `Sight` attachment is aimed down its sights, its back end this far from the eye (section 9) |

**A tool that poses itself** (the Eye Book's "Book" first) goes through this same controller, never a first-person view
of its own (a second view gave plain thin arms unlike every gun's). Its controller answers `ViewmodelController.Posers
[hold]` with its Handle's frame and both hands' points in view space each frame, and the copy follows the held tool's
own Welds, transparency and glow (`POSED_HOLDS`, `TMirror`). Its `Grip` is only where its palm rests (the point the rig
turns about and the depth its arms are sized at). **A posed copy is drawn at full size** (its parts ride the held tool's
Welds; a `Scale` under 1 splits them), so a big thing is kept small on screen by distance (`Reach`). The Eye Book is
drawn 4 to 5 studs out (`Reach` 2.67): near and shrunk, it hid its effects. `GetHandle()` is where the copy
was drawn; `GetHandlePart()` is the copy's Handle, for effects that ride it (`Client/Utils/heldRide`, VFX.md section 6):
an effect placed from `GetHandle()` alone trails the view when the copy is placed after it in the frame.

**Another field of view** (the FIELD OF VIEW setting, `CameraController.BaseFov`, 2026-12-30): every hold is placed at 70 and judged there.
On another one nothing is moved to make up for it: a wider view shows the weapon and its arms smaller, with the arms' cut ends in it, at rest too. That is what one camera for world and weapon does, as in BeACastleLord, and the user's pick (2026-12-30) over a rig
brought nearer the eye, which kept the gun as big as at 70 and made the arms huge and run off the screen in a swing.
Film a hold at both ends: `tools/ree/viewmodel.sh ... '"Fov":100'` and `'"Fov":60'`, held and aimed.

How to move things (a hold with a `Fist`):

- Tip too low: raise `Grip.Y`, or add `Cant.X` (0.05 is 3 degrees). Too far right: lower `Grip.X`.
- Gun too big: `Grip.Z` further from 0 first, then `Scale` (the arms follow the scale).
- An arm stands up out of the bottom edge: its shoulder is under the hand. Put it far behind (Z 8), Y near the hand's own.
- The left arm is in the magazine, the drum or the right arm: the hand further ahead (`LeftAhead`) and to the side (`LeftSide`), then the
  arm from further left or below (`Left.X`, `Left.Y`), the least that clears. Measure it (section 27): **from the eye an arm
  through a drum looks right**, and 50 to 70% of three left arms was inside their guns.
- A cut end in view: a steeper `Left.Y`, or `Arm` up a little. Never a longer arm.
- **Heavy**: seen from above and behind, the grip standing up off the gun's back. Its barrel line starts under the bottom edge and climbs
  (`Cant.X` 0.17) to end under the crosshair; `Cant.Y` stays small (0.05), or the barrel points to the left of the middle. On a top
  handle `LeftSide` stays near 0 (moved off, the hand held nothing).
- A hold is shared: `rg -l 'Hold = "Heavy"' src/Global/Data/Weapons` says by whom. Look at all of them after moving one, or give the
  gun its own in `OWN_HOLDS`.
- **A fat cannon on the shoulder has its own hold, "Cannon"** (the Laser Cannon): on the Launcher hold its pack filled
  half the screen and in third person sat inside the head. A gun whose back is far wider than its barrel needs its back's place
  checked, not only its muzzle's.

## 5. Mistakes already made

- **"Shoulders go behind and BELOW the camera"** (this file's own rule until 2026-12-26): it made arms that stand up from the bottom of the
  screen. Behind, yes; the direction is level.
- **A check that only counts an arm inside the gun pushes the hands off their handles**: a round went out with every hand beside its
  grip. The first number is how much of the grip is in the fist; the second is the rest.
- **Every weapon redone in one go**: each correction then meant all of them again. A few at a time, each shown first.
- **Hands placed by the gun's box, or by the reference's**: the model's own handles, seen from the side, first.
- **The arms' size taken from the hand's depth**: every gun looked massive beside them. They are at the gun's scale.
- Placing the gun by a share of its box height: a scope or long magazine moved every gun differently. It is placed by
  its barrel (`Barrel`).
- A gun bob at a different step rate from the camera's beats and the hands shake: `viewMotion`'s `BOB_STRIDE` is the camera's.
- Feeding the look sway the final camera (bob, recoil, shake) rattles: it reads `CameraController.AimCFrame`.
- Coins homing on the chest in first person fly through the view: each homes on a point beside the body
  (`CoinsController`'s `FIRST_PERSON_SIDE`).
- **A preview's arm is the controller's own block**, or it proves nothing about clipping: a thin stand-in hid the Dice Cup's arm
  through the cup and the Whip's handle through the arm, both found first in the user's playtest. Every preview of a held thing
  draws the game's arms.
- **Keep a liked grip; nudge the hand point alone to clear a clip.** Moving the Dice Cup's grip to another side put the
  arm over the mouth all the time and was sent back.
- **Never put a held tool's model back in the Tool**, even for an instant: the PlayerModule set its
  `LocalTransparencyModifier` to 0 a frame later and the third-person gun showed in first person. Clone through
  `wornLooks.CloneTool`, scale through `wornLooks.WithToolsIn` (Models.md section 64).
- The viewmodel's Humanoid (for the shirt) made the gun's glow rebuild the whole viewmodel: the Humanoid and arms live
  in an `Arms` Model inside the viewmodel, the gun beside it.
- **A held thing's rest pose is how a person holds it; look it up first** (a whip pointed ahead or held level was sent
  back: the handle stands up out of the fist, the lash over the top, the butt down along the arm).

## 6. Known rough spots

- A model without a `Muzzle` gets the middle of its front (every current model names one).
- The offline renders have bare arms: sleeves are seen only in a playtest. `tools/ree`'s have untextured guns too; the round's `film.sh`
  (section 27) draws the real paint.
- A gun with a `Spin` piece (Models.md section 18) turns it in first person from `gunSpin.Get`, after the slide's parts.
- **A harness that stands in for the engine must keep up with what the controller reads**: `viewmodel.sh` once moved
  every MeshPart flat under the model (pieces stopped moving: the copy tells a piece's parts by the piece they sit
  in), and once never set `camera.Focus` (the controller calls it first person only within 1.2 studs of the focus, so
  nothing was recorded). **A harness that records nothing and reports `"status":"yielded"`** has a module the controller
  newly requires waiting for something the emulator lacks (`SoundsCore` waiting for `ReplicatedStorage.Sounds`: the
  harness stands it in).

## 7. The gun on the back (`BackGunController`, `Utils/backGunModel`)

The gun a player picks with SHOW on the lobby's weapons screen (`TProfile.Loadout.Shown`) is worn across the back in the
lobby only: `BackGunService` tells every client (`Loadout.Worn`) and every client draws it. It leaves the back while
that gun is held (the range). The copy and its weld are drawn in the wearer's worn pieces' folder (`wornLooks.Of`),
never in the character: breathing and `ScaleTo` there rebuilt the avatar (Models.md section 64).

### The picture to hit

- The same size as in the hand (scaled to `Length`, as `buildGunTool` does).
- Barrel up over the right shoulder (`SLANT_DEG`), its side flat on the back, never standing off it at a lean.
- What is SEEN of it centred across the back (`RISE` over the torso's middle), its nearest face just off the back
  (`GAP`): `Tune` in `backGunModel`.
- Judge it from behind (centred?), side on (touching, no lean?) and from straight above (parallel to the back?). The
  bug reports came from the last two: from behind a lean does not show.

### Adding a gun, or changing its model or `Length`

1. Get its hold right first (section 3), which also fetches its meshes into `Assets/models/Guns/meshes`.
2. `tools/ree/backgunfits.sh` measures every gun (and every skin under its Tool's name) and rewrites
   `src/Lobby/Client/Utils/backGunFits.luau` (generated: never edit by hand): `lean` and `roll` (this pass's
   correction, degrees), `ratio` (how much taller than wide down the barrel), `near` and the outline's point count. It
   repeats until every correction is under 0.3 degrees (one pass from fits in place, four or five from scratch). "not
   converged": a gun whose correction swings sign each pass is what `ROLL_DAMPING` is for.
3. Look: `tools/ree/backgunall.sh Assets/models/Guns/preview/backgun-all` draws every gun from behind, side on and above
   (`sheet.png`).
4. Motion (on, off, drawn into the hand, put back):
   `MESHES=Assets/models/Guns/meshes tools/ree/backgun.sh "<gun Name>" <model file> <out dir>`.

A gun with no entry in `backGunFits` is fitted by its parts' boxes: close, but it can sit off centre and stand off the
back. Measure it.

### Why it is measured off renders

Each was a bug on screen first:

- **A part's box is not the gun**: a pistol's box is mostly air under the slide, and some models carry invisible effect
  parts (`VFXPart`, `Tip`, `TrinketPoint`, `FirePart`) far bigger than the gun. Only what is drawn counts.
- **Some meshes are modelled at a lean inside their own part box** (one leaned 10.6 degrees): nothing in the engine sees
  inside a mesh.
- **`GunsCore.FindAxes` takes the gun's top from the MODEL's pivot**, which on some models is turned against the parts:
  the unmeasured fallback snaps the side to the biggest visible part's nearest axis.
- **"Lay it on its thinnest side" is wrong**: some guns are wider than tall (one went onto its belly).
- **The vertices cannot be read**: `EditableMesh` refuses meshes owned by another group, and the files are
  Draco-compressed (mesh version 7). So `ror --ids` draws each gun as exact per-part masks from cameras 400 studs away
  at 1.5 degrees (a stud the same pixels at every depth). From above, the silhouette's long axis is the barrel (the
  lean); down the barrel, its tall axis is the top (the roll); side on, the outline seen from behind (for centring);
  the lowest it reaches along its side is the face that goes on the back.
- **Roll is left alone on a round gun** (`ratio` under `ROLL_RATIO`, 1.5: a drum has no top to find) and halved each
  pass (`ROLL_DAMPING`) because a gun turned in its own plane by data (`PitchDeg`) swung past its answer.
- **A gun with a drum or a tank touches the back with it**: its barrel sits off the back by that much. That is its
  shape, not a fit to fix.

### How it moves

- At rest it costs nothing a frame: welded to the torso, the body carries it.
- While it moves (on, off, into the hand) every part is anchored, its welds off, scaled and placed by hand each frame:
  scaling a model welded into a live body drags the body. The welds go back on in the frame the motion ends.
- Each gun is built once and cloned for every back. Past `MOTION_RANGE` from the camera it goes on and off at once and
  silently.
- The lobby's avatars wear the blocky R15 UpperTorso (2 x 1.6 x 1); the slot reads the torso's `Size`, so a scaled body
  moves it.

### Known rough spots

- A player's own avatar items on the back (a cape, a backpack) overlap the gun. Nothing removes them.
- A gun's particles and beams run on the back as in the hand.
- The landing knock is `Weapons.Revolver.Holster`, wired before a listening round.

## 8. Third person (`BodyPoseController`: `Aim`, `Tune.HOLDS`)

Every R6 body holding a gun puts its hands on the same grips as first person (both read `Hands` and `Barrel` through
`Utils/gunGrips`). A new gun whose side view is right (section 3) usually needs NOTHING here.

### The picture to hit

- **Hands on the gun's real grips**, as in first person.
- **The gun rests ON the hands**, never through them: an R6 hand is a 1-stud block, and a thin gun centred in one
  vanishes.
- **The hand blocks lie flat** against the gun, never on a corner.
- **The gun is clear of the body**: out in front, right of centre, never in the torso or head.
- Per hold: a **rifle** shouldered (stock at the right shoulder, right arm along it, left under the fore-end); a
  **pistol** out in front of the right shoulder, both hands under it; a **heavy** at the hip, hands over its top
  handles; a **launcher**'s tube beside the head.

### Checking a gun (about a minute)

1. `tools/ree/bodyposeall.sh "<gun Name>"` (several names, or none for all; meshes fetched by `guns.sh` first). It
   writes `Assets/models/Guns/preview/bodypose/<Name>/views.png` and a row in `.../bodypose/all.png`: front-right,
   right side, behind on the left. Red ball the right grip, blue the left.
2. Read it against the picture above (a rifle's blue ball just above the left hand is the drop: right).
3. If anything is off, print the numbers:

   ```sh
   ree run --harness tools/ree/BodyPose.luau --seconds 1.55 --offline \
     --context '{"Gun":"<Name>","Model":"<absolute model path>","Debug":true}' \
     --mount ReplicatedStorage/Packages=Packages --mount ReplicatedStorage/Types=src/Global/Types \
     --mount ReplicatedStorage/Data=src/Global/Data --mount ReplicatedStorage/GlobalShared=src/Global/Shared \
     --mount ReplicatedStorage/Shared=src/Game/Shared --mount ReplicatedStorage/ServerUtils=src/Global/Server/Utils \
     --mount StarterPlayer/StarterPlayerScripts/GlobalClient=src/Global/Client 2>&1 | grep -o 'DEBUG t=1.5[^"]*'
   ```

   `off` is each hand's end from its grip: landed, it is exactly `HAND_INSET` and `Drop` together (0.32 and 0.49 on a
   rifle, 0.25 and 0.40 on a pistol, 0.34 and 0.48 on a heavy). Bigger means the hand fell short. `slides` is how far
   each arm came out of its shoulder: at 0.50 that arm is at its limit and the gun was moved to meet it.
4. Fix by the table below and render again. Motion for one gun:
   `VIDEO=1 tools/ree/bodypose.sh "<gun Name>" <model file> <out dir>` (`<out>/video/sheet.png` and a clip).
5. A hold change moves every gun of that hold: run `bodyposeall.sh` with no names and look at all of them.

| What is wrong | Fix |
| --- | --- |
| A hand on the wrong part of the gun | the gun's `Hands` (section 3): first person moves with it |
| The gun through a hand | raise that hand's `Drop` (`.X` right, `.Y` left) in its hold |
| A hand floating under or over the gun | lower that `Drop` |
| A hand on a top handle swallowing the gun | make its `Drop` more negative |
| The gun inside the body, or the left arm at `slides` 0.50 | more `Blade` (the gatlings went from 40 to 55 degrees) |
| The gun too close or too central | move `Grip` out (-Z) or right (+X); the arms slide out to follow |
| The gun through the head | `Grip.X` further right (the head is about 1.25 across) |
| One gun of a hold is off, the rest are right | that gun's `Hands` or `Barrel`, not the hold |

### How it works

- **The gun goes where it looks right; the arms come to it.** R6 arms are rigid (no elbow, the grip 1.58 studs from the
  shoulder joint), so an arm slides along itself out of the shoulder (`ARM_SLIDE_OUT`) or into it (`ARM_SLIDE_IN`). The
  hold's `Grip` (the barrel line at the right hand's depth, in the aim frame at the torso's centre) is kept while both
  hands reach it; past that the gun moves the least that brings them in (`SETTLE_ROUNDS`, the right hand last: it
  carries the gun).
- **`Drop`** puts each hand's end that far under its grip, so the gun rests on the hand's face; **`HAND_INSET`** puts
  the grip that far inside the hand's end. Each arm is rolled about its reach so its FRONT face is toward the gun.
- **`Blade`** turns the torso right off the aim, bringing the left shoulder forward; the head turns back onto the aim,
  the standing legs take `LEG_BLADE` of it.
- **The kick** tips the aim frame, shoves the gun back along its barrel (`KICK_BACK`) and lets the arms into the
  shoulders (`KICK_SLIDE`). **The raise** brings a new gun up from low and pointing down (`RAISE_*`).
- Shoulders, grips and the grip weld are read once per body or gun: a frame does no lookups by name.
- In first person the body's gun and arms are hidden: the gun sits at `HOLD_FIRST_PERSON` and nothing is settled.

### Mistakes already made

- **Pulling the gun in until rigid arms reached its grips exactly**: the pistol ended against the chest, the minigun
  inside the body. Let the arms slide out of the shoulder.
- **Centring a hand on its grip**: the block swallowed fore-ends. Hands go under.
- **An arm left at its minimal turn** sits on its corner, which pokes up through the gun.
- **Rolling to whichever face is nearest the gun**: the face (and the sleeve on it) swaps mid-aim. Always the front.
- **Too little blade** (under 40 degrees on a rifle): both hands reach only at the chest's middle, the right arm folded
  across it.
- **Judging with a 2 x 1 x 1 head**: an avatar's head mesh is about 1.25 across (round, CLAUDE.md); the stand-in's is
  1.25.
- **Not looking from behind on the left and from the side**: the reported bugs show there, not from the front-right.

## 9. Focus: the aim held (2026-11-29)

Holding the right mouse button or L2 with a gun in hand, every gun, both views. `WeaponController` owns it (`Focus`, 0
to 1 on a critically damped spring: 90% in 0.32 s, 0.78 s for a Heavy hold, let go in 0.16 s) and everything else reads
it. Touch has no aim button (the one-button rule).

| What | Where | Number |
| --- | --- | --- |
| The shot's cone closes, for real | `GunsCore.SpreadDeg(gun, isFocused)`: `Weapons.Fire` carries the flag, both servers and `Weapons.Shot` use it | `FOCUS_SPREAD` 0.4 of the cone |
| The crosshair closes with it | `CrosshairController.spreadOf`: it draws the cone, so it cannot shrink unless the cone does | |
| The gun comes to the middle | `ViewmodelController`: `Grip` to `FocusGrip`, `Cant` to `FocusCant`; with a `Sight` and a `SightReach`, the sight's tip to the exact middle (section 28) | per hold |
| Barrels that turn wind up, cold | `gunSpin.Drive(tool)` each frame it is held: no heat, only a shot heats | full speed in 0.3 s |
| The view pushes in | `WeaponController.FocusFov()`, subtracted by the match's `TweensController` and the lobby's `RangeController` (each its place's only FieldOfView writer) | 4.5 degrees off the player's own field of view (70 unless they set it); 10 down a gun's sights |
| The screen's edges dim | `CrosshairController`'s `FocusDim` ScreenGui, four gradients under the HUD, off when not focused | 0.5 at the edge |
| A stream shivers half as much | `WeaponController.shakeView` | `STREAM_SHAKE_FOCUS` 0.5 |

- **Down the sights** (first person only; the guns that have them: section 28). The tip is on the middle in 0.22 s and the crosshair's corners
  and dot fade out (`WeaponController.SightsUp`; the hit marks stay): the sights are then the crosshair, so they may not lie. Little of
  the sway, step and lean about the wrists is left (`SIGHTS_STEADY`): the rest is about the sight (section 31), and the gun does not turn toward a near target (at a wall 9 studs away the tip was
  9 px off until `stepAim` let go of it).
- **Aiming is the camera's zoom, never the gun coming nearer**: it stays as far from the eye, in Rivals too (its world grows 2.9 times, its gun
  2.6). A gun that must feel closer gets more zoom. 10 degrees is the user's pick.
- **A gun whose right click is its own** (the Minigun's spin) is not aimed down sights.
- **Measured off the reference, not felt** (a Rivals minigun clip, phase correlation between frames at 1080p): aiming
  pushes the view in about 8% (ours: 70 to 65.5 is 7.6%); from the hip the view jitters about 3 px a frame, changing
  direction 15 to 25 times a second; aimed, about half; it fades in and out over 0.2 s. Measure a reference with
  `python3 tools/clipshake.py <clip> <start s> <seconds>` (the crop must be far background, no gun, flash or HUD).
- **A stream's rumble** (a gun firing again sooner than `SHAKE_SECONDS`): one small `CameraController.Shake` every 0.1 s
  it fires, each fading over 0.2 s at 4 swings, overlapping into a steady shiver that starts and stops with the trigger
  (0.34 in third person, 0.2 in first). Positional, as every shake here, so far walls move less than a turned view's:
  what reads at range is the gun's rattle and the flash.
- **The flag is the client's word**: nothing on the server to check it against, and it only narrows the cone; both
  `Fire` handlers say so.
- Checked in a lobby playtest with simulated `ButtonL2` / `ButtonR2` (a simulated click is too short to fire): focus,
  FOV, dim, barrels and focused shots all right, back at rest on release (barrels coast down over 1.1 s).
- **Rendering it**: the harness has a `Focus` act from 10.0 s (shots at 10.7, 10.9, 11.1, out from 11.5):
  `MESHES=Assets/models/Guns/meshes TIMES=2.0,2.25,10.6,10.75 SIZE=960x540 tools/ree/viewmodel.sh "<gun Name>"
  <model file> <out dir> 12.2` (the last number is the seconds recorded: the default 9.8 stops before the act). Sheets:
  `Assets/models/Guns/preview/viewmodel/focus/`.
- **Not done**: a spin-up sound (needs a listening round), other players seeing barrels wind up before the first shot
  (focus is not replicated).

## 10. Checking a hold before the model is in the game (the Rocket Launcher, 2026-12-01)

Where a model's grips go is a question for the MODEL, answered before a bake and upload, on a stand-in:
`Assets/models/GunSources/RocketLauncher/hold/check.sh [length in studs]` (Models.md section 23; the Boombox's and the
Shark Launcher's `hold/` folders do the same).

- **The stand-in** is the generator's boxes as plain coloured Parts in a Model with what `buildGunTool` reads: an unseen
  `Frame` spanning the gun (the biggest part, so `FindAxes` takes the barrel from it) carrying a `Muzzle`. Built by lune
  at 0.2 studs a unit; the game scales it to `Length`. A turned box's CFrame is written as its twelve numbers (lune's
  `CFrame.Angles` is not trusted).
- **The gun record** goes into a COPY of `src/Global/Data`, mounted in place of the game's
  (`--mount ReplicatedStorage/Data=<copy>`), so nothing in `src` changes.
- **Both harnesses run as they are** (`tools/ree/BodyPose.luau`, `Viewmodel.luau`); plain Parts need no `MESHES`.
  `ree record` prints nothing a script printed: the hands' numbers come from a short `ree run` with `"Debug":true`.
- **Read it** as section 8 says, and look from above as well: two arms merged or crossing show there.

What it found:

- **An R6 hand is a block a stud wide**: grips half a stud apart (a real RPG-7's spacing) put the arms through each
  other.
- **A left grip behind the trigger's fails at any distance**: it is beside the head, the left arm at its limit across
  the right one.
- **A left grip ahead works from 1.3 studs**: both hands land with a gap (left arm `slides` 0.50, right 0.06). At 0.9
  and 1.1 the hands touch.
- **Not judged on a stand-in**: the look, the back fit, the kick. Run sections 3, 7 and 8 on the real model.
- The Launcher hold's `Grip`, `Blade` and `Drop` were tuned on the stand-in only: if the left arm at its limit reads as
  a stretch on the real gun, that is the hold's to fix (section 8's table), not the grips'.

## 11. A tool that poses itself in one hand (the Spatula's "Melee", 2026-12-02)

What every self-posed tool takes (section 4's rule; the Spatula is the model):

- **`ViewmodelController.Posers[hold]`**, a table by hold. A Poser answers the Handle's frame and each hand's point in
  view space; the copy follows the held tool's parts (`POSED_HOLDS`), Welds, fades and glow, so anything lit on the
  held tool shows in first person with no code of its own.
- **Its `HOLDS` entry is only where the palm rests and the shoulders are**: `Grip` the palm at rest in first person,
  the right shoulder behind it under the view, the left low and out of sight (a one-handed tool's left hand hangs below
  the screen).
- **The tool carries a `Tip`, not a `Muzzle`** (`buildGunTool` for posed holds): BodyPoseController takes a Handle with
  a Muzzle as a gun and aims both arms. Third person is the controller's: the right arm reached at the palm after the
  Animator (`reachArm`), the Handle placed through `RightGrip` so the palm is the arm's own hand end.
- **First person is the third-person pose pushed out from the eye** (`spatulaMotion.FIRST_PERSON_REACH`, `_SHIFT`): at
  the shoulder it filled the right third of the screen. Effects off it in first person leave from the tip.

## 12. A staff held upright (the Lightning Staff's "Staff", 2026-12-02)

A self-posed tool that fires shots as a gun does: `StaffController` answers `Posers.Staff` and plays each shot's motion
from `WeaponController.ShotKicks.Staff`, while `WeaponController` draws the shot as any gun's from the tool's `Tip`
(`getMuzzle` and the copy's `GetMuzzle` take a `Tip` where there is no `Muzzle`). `HOLDS` as the Spatula's, `Reach` 1.3;
the left hand hangs out of view. Animations.md 23 has the motion.

## 13. A ball over the open palm (the Fireball's "Cast", 2026-12-03)

`FireballController` answers `Posers.Cast` from `fireballMotion` (VFX.md 56), copying the flask's "Throw"; the copy
follows the held tool's transparency, glow and its flames' `Spin` Weld (gunSpin turns it too while aimed; its step runs
first, so the controller's write is drawn).

- **Kept small by distance**: the Grip is the palm 6 studs out, low on the right (`Reach` 3.1), the ball and flames
  about a fifth of the screen. At 3.7 studs they stood half the screen tall over the crosshair.
- **Third person: a rigid R6 arm has no wrist**, so the palm is not the arm's hand end: palm up it sits on the forearm's
  top near the fist, pushed out it is the fist's end (`fireballMotion.PalmOnArm`). A ball over the hand end with the
  hand below the shoulder was drawn inside the arm.
- **Upside down for want of `IsFlipped`**: its `Muzzle` (the ball's middle) is under its box's middle, so `FindAxes`
  took the ball's bottom for the front (Models.md 30). A self-posed tool's films are read for its own way up first.
- **A new ball grows, never pops in**: while the held ball is hidden `fireballFx.Form` draws a growing copy at
  `ViewmodelController.GetHandle()` (VFX.md 56).

## 14. A box on the shoulder, checked before it has a carry (the Boombox, 2026-12-03)

What `Assets/models/GunSources/Boombox/hold/check.sh` found with a stand-in on the Cannon hold (section 10's method),
before its own carry (section 15):

- **A tall box is carried by its TOP, not its middle**: `Barrel` at the case's middle put the handle beside the
  crosshair; at the deck's top (`CARRY_Y`, Barrel 0.603) first person looks DOWN on the deck. Third person's `Grip.Y` is
  then that much higher (2.9 for a case whose foot rests on the shoulder).
- **First person never sees the face that looks away from the head**: what must read in first person goes on the deck;
  turning the copy end for end is the other way (a Poser hands back any frame), which section 15 does.
- **Two hands under a box 1.15 studs deep need the torso turned 75 degrees** (at 60 the case went into the head): a
  reason for the one-hand carry.
- **Colour the stand-in by which way a face looks** (woofers pink, end radiators yellow): one picture answers "is the
  right face outward". `hold/clear.py` prints how far each part is inside the head and torso; arms through the model are
  not measured: look at `preview/hold_third.png`.

## 15. A box carried on the shoulder (the Boombox's "Shoulder", 2026-12-03)

`BoomboxController` answers `Posers.Shoulder` from `boomboxMotion`: carried in one hand, the right forearm held out
level under the base, the box on the shoulder and forearm (Animations.md 24), the left arm free.

- **First person shows the far face by turning the copy**: drawn end for end and toward the eye (`FIRST_PERSON_YAW` 205
  degrees, its top tipped 12 toward the eye), so the woofers pump in view, low on the right 5.6 studs out (`Reach`
  2.9). At 4.6 studs it covered the right third of the screen.
- **Its pieces are moved on their Welds** (Models.md 32), which the copy mirrors: a posed tool's pieces other than Spin
  and Crystal stay on their mirror.
- Seen in ror (`Assets/effects/boombox/preview.sh fp`), not from the real viewmodel.

## 16. A cup shaken and slammed in one hand (the Dice Cup's "Cup", 2026-12-03)

`DiceController` answers `Posers.Cup` from `diceMotion` (Animations.md 25), a `Tip` at the mouth.

- **A rigid R6 arm cannot reach every point, so the cup goes where the fist lands.** The fist holds one spot on the
  wall, turning with the cup (`diceMotion.Fist`, `Tune.GRIP`: 0.62 studs off the middle line, on the shoulder's side
  at rest; worked out each frame as the point nearest the shoulder, it slid round the cup and snapped the arm). Third
  person reaches the arm for that point, then places the cup by where the arm's hand end really is, so the fist never
  floats off the wall or goes through it. At rest the fist is 1.55 studs from the shoulder joint (reach 1.58).
- **First person looks down into the mouth**: low on the right 5.3 studs out (`Reach` 2.7), the dice in view.
- **First person's fist is third person's grip pushed out** (`diceMotion.FistFirstPerson`): the arm there is a block as
  thick as the cup, so on the grip itself it showed inside the rim when the cup tipped. The liked grip is kept, 0.3
  further off the cup's line and 0.3 toward its foot (a grip moved to another side was sent back: "I liked how it was
  held before").
- **Its dice are pieces moved on their Welds** (`Die1`, `Die2`, Models.md 31), mirrored with their transparency; new
  dice dropping in are `diceFx` copies at `GetHandle()`, as the Fireball's ball.
- Seen in ror (`Assets/effects/dice/preview.sh fp`), not from the real viewmodel.

## 17. A guitar slung across the body (the Electric Guitar's "Guitar", 2026-12-03)

`GuitarController` answers `Posers.Guitar` from `guitarMotion` (Animations.md 26), the first posed tool with BOTH hands
on it, a `Tip` on the strings under the strumming hand.

- **Third person: two rigid arms reach for two moving points** (the strumming hand swept across the strings, the
  fretting hand moved down the neck). `guitarMotion.ArmFrame` lays each arm from its shoulder to its point, its end a
  little past, sliding along itself (out at most 0.5, in 0.15, BodyPoseController's limits). The guitar is placed off
  the torso (slung), not off the hand.
- **First person: carried as third person carries it, faced ahead.** The neck rises to the left and away, the strings'
  face ahead and tipped 15 degrees up, the strum point low on the right 3.6 studs out (`Reach` 1.9); the eye sees the
  guitar's back. Sent back first: the strings turned to the eye, then turned up ("looking upwards" next to third
  person's, which looks ahead). **Match first person's turn to third person's before anything else.**
  - **The neck's raise turns in the screen's plane** once faced ahead: first person takes a quarter of it
    (`FIRST_PERSON_RAISE`), or the headstock lands on the crosshair.
  - **The strumming hand is in front of the strings, its forearm along the body's top front edge**, coming at the
    strings from the side or above, never from below ("the right hand is going through the guitar"). The fist (1.08
    studs across at this depth) stands `FIRST_PERSON_OUT` (0.57) further out than third person's
    (`guitarMotion.StrumHandFirstPerson`); the right shoulder is far out right at the strings' depth (5.5, -1.2, -3.9).
    From behind the eye the arm ran through the body; from low beyond the guitar it came up from under.
  - **The left shoulder** is low and out left (-2.4, -4.6, -2.0): the fretting arm comes in diagonally under the neck,
    the headstock clear.
  - **The pyro's charge shows on the body's back** (Models.md 33).
  - `Assets/effects/guitar/hold/fp_candidates.sh '<candidates JSON>' <out>` draws carries side by side with the
    controller's arms (`"NoArms":true`, `"Lit":n`, `VIEW=side` / `VIEW=top` to see what goes through what).
- Seen in ror (`Assets/effects/guitar/preview.sh fp`), not from the real viewmodel.

## 18. A whip carried coiled and cracked down the aim (the Whip's "Whip", 2026-12-03)

`WhipController` answers `Posers.Whip` from `whipMotion` (Animations.md 27), a `Tip` at the knot.

- **A posed copy follows the held tool's bones too**: the lash is a skinned mesh (Models.md 34), so the copy's Bones are
  paired with the held tool's (`pairBones`) and each `Transform` copied every frame. WhipController writes the bones
  once, for the frame the whip is drawn in (first person's copy's Handle for your own whip).
- **The lash is aimed from the space the hand is drawn in** (`whipMotion.FromFirstPerson`), so it breaks on the point
  the server deals on.
- **`HOLDS`**: the palm at rest (1.15, -1.1, -2.37) (`whipMotion.FirstPerson` of `REST_HAND` plus `FIRST_PERSON_CALM`),
  shoulders as the Spatula's, `Reach` 1.3.
- **At rest first person has a pose of its own** (`whipMotion.HeldFirstPerson`; on the throw's mapping alone the palm
  was under the screen): lifted 1.25 studs into the bottom right, the handle standing up out of the fist (tipped up 70
  degrees, turned 20 in, rolled 10 left), coil on top, butt down inside the arm's block. Off rest the handle is tipped
  12 degrees in its own plane (`FIRST_PERSON_TUCK`) and drawn 0.15 back along it (`FIRST_PERSON_SINK`). A crack takes
  the lift off over the first half of its wind-up; it comes back 0.35 s after the hand is home.
- **A tool that bends by where it is drawn gets a Bender** (`ViewmodelController.Benders[hold]`): called with the held
  tool and the copy's Handle frame after the copy is placed and before it takes the bones. Bent in last frame's frame,
  the lash's end went studs under the floor.
- **In first person the lash's ribbon lights late** (`CLOSE_RIBBON_FROM`, 0.6 of the way to the crack): through the
  wind-up the lash passes by the eye and its ribbon filled the view.
- Seen in ror (`Assets/effects/whip/preview.sh fp`, `fpidle`, `fpretract`), not from the real viewmodel.

## 19. A crossbow whose pieces are posed together (the Hand Crossbow, 2026-12-03)

A gun-hold gun (Pistol), but its seven pieces are not on a travel each (Animations.md 28): the copy takes each one's
place off the held tool's (`crossbowAction.Shift`, in the Handle's space, scaled by the hold's `Scale`) and hides the
bolt on the rail while the held one is hidden (`IsCrossbow` pieces). `guns.sh "Hand Crossbow"`: the bolt's line ends
under and right of the crosshair.

## 20. A great axe in both hands (the Double Axe's "Axe", 2026-12-04)

`AxeController` answers `Posers.Axe` from `axeMotion` (Animations.md 31), a `Tip` at the spike, both hands on it. Its
lessons are for every melee weapon. Its hold and its swings were made again on 2026-12-30: how, in section 29's "A hold taken from another game" and Animations.md 89.

### The rules

- **First person shows what third person does: where a move goes, and how far.** The user: "the actual third person
  was making it go to the center, raising it and slamming. So actually what I wanted is to look more like third
  person", and "in first person they seem to want to stay always on screen which is not a thing that always are done
  in games". Where the views differ (the middle, a side, up; how big), first person is wrong. A weapon leaving the view
  on its wind-up and follow-through is ordinary; never shrink a swing to keep it on screen.
- **When first person "looks strange", compare it with third person move by move before restyling**, and ask which
  move if unclear (a whole new track was built and the complained-of slam was still on the right).
- **But it is keyed on the screen, not carried over from the body**: the camera never turns or leans with the torso, so
  the body's pose seen from the eye was two arm blocks, the grips and a pommel. `axeMotion`'s `VIEW_KEYS` are a second
  track on the same clock and beats (`TViewKey`: the right fist in view space, the haft's yaw, pitch and roll, how far
  the axe slides out through the fists, the ease of the stretch to it).

### How the track is built (BeACastleLord's sword's method: its `ToolSwingAnims`, and its Animations.md section 1)

- **The hands lead and the head follows**: every turn has hand travel under it. Channels run straight key to key, never
  a slerp, each stretch on its own curve: a wind-up thrown out and settling, a cut speeding up to its blow (a square,
  not a cube: a cube over a tenth of a second lands half its way in the last frame), a follow-through carrying past and
  slowing, the way home even by way of a gather off the line, settling.
- **A swing caught by the next starts from where the axe is**, so a held trigger is one figure.
- **For a one-handed weapon or a spear the ARM must be seen doing the swing** (the user, 2026-12-29: "you need to do the motion with the arm and just a little with the actual mace"): keyed as this
  axe, fists under the edge, the mace turned 117 degrees while its arm turned 26. How a new melee weapon is held and swung: section 29.
- **The working end is what the eye follows** (this axe, both hands, liked as it is): the fists swing low, mostly under the bottom edge, the haft rising out of
  it; the haft points up to its head (17 degrees at the blow) so the eye looks down ONTO the blades (level, they are a
  sliver). The axe slides a stud out through the fists on a swing.
- **A sweep** winds behind the right shoulder (125 degrees off the aim), crosses the aim on the blow at the slash's
  height and carries to behind the left (126), held there for the sweep back. From rest, a sweep to the right goes over
  the top to its wind-up on the left (`VIEW_VIA`): straight across was itself a sweep the wrong way.
- **The slam** comes to the middle and is hauled straight up, the fists past the eye and out of the top ("raise more
  with the two hands over the player head, like a real hammer slam"), tips back 20 degrees past upright and falls
  straight down the middle onto the blow's floor. The fists end well under the eye (3.2 studs) so the eye looks down
  the haft; the blades are turned 25 degrees off the fall's plane (dead in it, a head from behind is a line).

### The hold and how it was checked

- `HOLDS`: the right palm 4 studs out low on the right (`Reach` 2.1), the haft rising to the head over the right
  corner; right shoulder out and under on the right, left low on the left. `VIEW_REST` is that palm:
  change them together.
- Filmed in ror (`Assets/effects/axe/preview.sh fpidle`, `fp`, `fpslow`, `fpslowright`, `fpslam`, `fpslamslow`). A
  sheet of twelve frames misses a sweep whole (across the view in 0.14 s): grab frames a twentieth of a second apart
  through the blow, and watch a held trigger at real speed.
- A lobby playtest read the real viewmodel's Handle through a held trigger with no error; not seen on screen there.

## 21. A spell carried as a rifle (the Harpoon Gun, 2026-12-06)

The first `TGun.Spell` in a gun hold (`Rifle`): its shots are its spell's (`WeaponService/Spells/Harpoon`,
`HarpoonController`), but it is held, kicked and filmed as any rifle.

- **WeaponController kicks a spell carried in a gun hold as a gun** (`GUN_HOLDS`: Rifle, Pistol, Heavy, Launcher,
  Cannon): recoil, shake, punch, the body's and copy's kick, gunSpin's heat. A self-posed tool's spell kicks only the
  view.
- **One harpoon out at a time**: WeaponController asks `SpellReady[spell]` (is the last harpoon home,
  `harpoonFx.HomeAt`); the server refuses one sooner than `HarpoonCore.EARLY` before its own count.
- **Its two pieces are posed off each shot** (`harpoonAction.Shift`, `IsHarpoon`, the crossbow's way), the harpoon
  hidden while the held one is out.
- **The line leaves the muzzle the player sees**: the copy's `Muzzle` while first person is drawn
  (`ViewmodelController.GetMuzzle`), else the tool's; the flying copy starts at the copy's harpoon's size and grows to
  its flight's over its first 6 studs.

## 22. A staff carried planted, its skull out at the right (the Skull Staff's "Skull", 2026-12-06)

`SkullStaffController` answers `Posers.Skull` from `skullStaffMotion` (Animations.md 42), a `Tip` at the fangs.

- **First person is third person's motion laid on a rest of its own** (`skullStaffMotion.HeldFirstPerson`): the held
  frame's move off its rest, the same in the view, up and down at 0.55 so the Death's Head's raise does not take the
  skull out of the top. The palm just under the bottom right 5.4 studs out (`Reach` 2.5), the nine-stud staff standing
  to the skull a third of the way to the right edge at the crosshair's height, its back to the eye with the charge in
  view. Nearer (2.1 right, 4.8 out) the skull stood over the crowd by the crosshair.
- **The Death's Head is drawn 6 studs further down its line from its holder's own first-person eye** (`skullFx`'s
  `CLOSE_AHEAD`): 2.5 studs from the eye it filled the view.
- Seen in ror (`Assets/effects/skull/preview.sh fp`, `fphead`), not from the real viewmodel.

## 23. A break-action pistol whose shell rides its barrel (the Flare Gun, 2026-12-06)

A Pistol-hold gun (both hands on the bird's-head grip), checked on a stand-in (Models.md 56) and on the real model
(`guns.sh "Flare Gun"`). Its `Tube`, `Shell` and `Lanyard` are posed by `flareAction` (Animations.md 43); the copy takes
them off the held tool's (`IsFlare`, `flareAction.Shift`) and hides the shell while the held one is hidden. First person
sees the barrel drop, the breech come up toward the eye, the spent case thrown past the view (flareFx throws it off the
copy's Handle at the copy's size) and the next shell slide in.

## 24. A ray rifle (the Freeze Ray, 2026-12-07)

Its `Barrel` and `Spin` are gunAction's and gunSpin's pieces; its left hand is to go under the cyan
glass (the user), clear of the front ring's icicles: ready, not in `src` yet. Each shot
charges first: its crystal sits in front of the drawn muzzle (first person's copy's, at 0.45 of its size), and the ray
starts there and follows it each frame from Terrain, never parented to the gun (`freezeFx`, VFX.md 79); first person
draws the ray at 0.55 of its width, its neck reaching 0.6 as far.

## 25. A launcher bigger than every other (the Shark Launcher's "Shark", 2026-12-07)

8.4 studs (Models.md section 66) and far wider at the back than its mouth: a hold of its own, `Shark`, carried as the
Cannon with its own numbers, measured with `Assets/models/GunSources/SharkLauncher/hold/check.sh` (`HOLD=Shark`).

- **Third person** (`BodyPoseController/Tune`'s `Shark`): Grip (2.3, 2.2, -1.6), Blade 80 degrees, and two fields a
  hold may carry (`Types.THold`): `Tilt` 9 degrees, the tip carried up off the aim the way its shark leaves (SharkCore's
  `LAUNCH_DEG`; the user: "the sharks come a little below from where the shark in the gun is"), and `HeadRoll` 30
  degrees, the head leaned toward the left shoulder away from the launcher, as a shoulder launcher's gunner leans.
  Measured against the round head (a cylinder 0.6 in radius, not the box `clear.py` prints): tilted with the head
  upright the cradle went 0.38 into it; leaned, 0.21, the same as untilted.
- **First person** (`ViewmodelController`'s `Shark`): smaller, lower and further right than the Cannon, `Tilt` on top of its Cant: the fin's top under and right of the crosshair, the shark's head and channel in
  view, the cylinder cut by the corner. An old-kind hold (no `Fist`); its aim was never measured.
- **Its pieces in first person** are sharkAction's (`IsShark`, its `Shift`; each set's fade written the first frame
  whatever the copy was cloned with), and its charge windows take the held ones' Transparency (`Cells`).
- **`ViewmodelController.GetPiece(name)`**: the copy's mesh of a moving piece while first person is drawn (nil
  otherwise), so an effect leaving it starts where and as big as the player sees it (sharkFx). Played in the range; in
  third person the shark mesh sat exactly on its Weld (0.000 studs).

## 26. A rock floating over the open hand (the Boulder's "Rock", 2026-12-07)

A posed hold with the Fireball's shoulders and reach: `BoulderController`'s Poser gives the palm's Handle and the hand
point from `boulderMotion` (`HeldFirstPerson`, `HandFirstPerson`), a `Tip` from `buildGunTool`. The tool's own model is
hidden; the rock is `boulderFx`'s, riding first person's copy of the Handle at 0.85 of its size, placed where the view
draws its spot over the hand (Animations.md 48), right of the crosshair at about its height. The user's last round
("the arm is too up / middle of the screen and the boulder is too tiny"): `FIRST_PERSON_SHIFT` (1.5, -1.9, -2.6), the
rock 0.85. Judged in ror's `fp` film only, not measured against the other holds' corners.

## 27. Redoing a gun's first person, step by step (2026-12-26)

One to three guns a round, each hold with its aim and its sights together, all of it shown before anything is in the game.
Tools: `Assets/models/Guns/preview/viewmodel/round-rivals/` (`R` below).

1. **The model from its side**, with its hand points on it: which handle each hand takes. A picture that shows the wrong
   handle held is a round lost.
2. **The reference**: the nearest weapon in the video, held and aimed, cut to our FOV; extend its arm's edges and see where they
   meet. And photos of the REAL gun (its handles, its sights).
3. **A holds file** (`R/round13_src/holds.py` is one) and `python3 R/try_hold.py <holds.py> --draw <folder>`: it works on a copy, so
   Rojo sends nothing to the user's Studio. It prints the numbers and draws the gun held and aimed, in seconds. Start from the AK-47's
   for a rifle, the Pistol's for a pistol, the Launcher's for a tube.
4. **Search instead of guessing**: a loop in the holds file over `LeftAhead`, `LeftSide`, `LeftDrop`, `Left` and `Arm`
   (names `"AK-47#1"`, ...) and `--best 5`. A hundred take about a minute.
5. **Look from outside too, every time: from the eye a wrong left arm looks right** (`ror video <folder>/record/scene.rbxm --camera ...` from the left and from below): that is where a hand
   off its grip shows: `round-rivals/outside.py` draws the four views.
6. **Film it** beside the game's: `R/film.sh before|after`, joined by `R/join.sh`. Look at frames of it fired, run, turned and
   heated.
7. **Show**: reference, now, new, held and with the right click, close enough to read. Then wait for the yes.
8. **Into the game**: the hold into `OWN_HOLDS`; the model's generator, bake, checks, upload, texture packs and gold version
   (Models.md 20); `Hands` and `Barrel` as the bake prints them (a taller model changes both); the back's fit (section 7); the
   icons (UI.md, "guns in the standard box"), shown first. Play it held, aimed and fired; save the places.

| What `try_hold.py` prints | The bar |
| --- | --- |
| `in hand` | right hand 80% and up. A long gun's left hand cups the wood from below, a quarter of the fist up in it (the table under this one): this number is counted round the model's mark, so it says nothing once the hand is moved along the gun. A front grip is held whole, 80% (`HELD` in the holds file says where it is). A pistol's second hand holds the first one |
| `left arm .. down .. out` | **10 to 11 degrees down, nearly level, and 21 to 25 out** (the user's own picks). `Left` = (-4.036, -2.881, 8.756) |
| `of its widths along the gun` | up to 1.8 on a level arm: it runs along under the gun, touching little of it |
| `through` | under 5% or so, and never a drum. Their AK's arm brushes its magazine; elsewhere the hand goes further forward until it does not |
| `arms` | under 1%, except a pistol's two hands |
| `cut end` | up to 0.2: the arm's square end may show at the bottom of the screen, as it does on three of their four picks. The right arm's never |
| `arm/gun` | about 1.5 to 2.2; a gun wider than its arms is lower and right too |

**The left arm of a long gun, from the four the user posed** (AK-47, Assault Rifle, Double Barrel, Pump Shotgun; 2026-12-28, `tools/arm_editor`). Mine had pointed 21 to 28 degrees down with half the fist and more in the wood.

| | Their pick |
| --- | --- |
| Shoulder | one point for all: `Left` = (-4.036, -2.881, 8.756), x -4.5 on the wide Double Barrel |
| Fist's top corner over the gun's underside | 0.21 to 0.31 of the arm's thickness |
| Fist's middle left of the gun's | 0.23 to 0.32 of it (`LeftSide` about 0.075) |
| Hand ahead of the right one | 0.8 to 0.92 studs, 1.2 on the Sniper, 1.32 on the pump: the front half of the wood |
| Right arm | left as it was, or the hand up to 0.06 studs further forward and a little higher |

Three more the same day over my own tries after these four (SCAR, SMG, Sniper): the hand lower still (0.14 to 0.18 of a fist in the wood), the SCAR's arm 7 degrees down, the SMG's fist nearer the middle of its grip (`LeftSide` 0.042).

Carried to the others (`R/round47_src/holds.py`, and `hold.py` of the SCAR, Sniper, SMG): a magazine in the way = the hand further forward, then the shoulder further out (SMG, x -5.5), and steeper only when nothing else clears it
(the Grenade Launcher's drum, 18 degrees). Two hands on one grip: the live Pistol's arms. Two grips under a big body (Laser Cannon, Frog and Shark Launchers): a fist round each, top at the body's underside, `Fist` set so that arm and gun are one scale.

**What the user corrected, in the order it came**: the wrong handle held; an arm through the drum; hands overlapping; arms too thick, too
far left, endless; hands beside the grip; the gun pointing left of the middle; motion too smooth, then too much a copy; arms from below;
the left hand not tilted; the arms too thick on a thin gun. Go through that list before showing.

## 28. Iron sights (2026-12-26)

The right click aims down a gun's own sights: they are the crosshair then. A model has them when its generator gives a `sight` point
(the front tip), which `build_rbxm.luau` makes a `Sight` attachment, and its hold has a `SightReach`.

In the game: every gun whose own hold has a `SightReach` (`OWN_HOLDS`, 2026-12-30).

- **A scope is looked through** (the Sniper, the Heavy Sniper): their model has a `Front` (all that is ahead of the eyepiece), a `Dot` and a `Shade`
  (`build_rbxm.luau`'s SCOPE). Aimed, `Front`, the bolt and the barrel clear over the last third of the aim (`ViewmodelController`'s `ScopeParts`), the left hand goes
  down by the hold's `ScopeDrop`, and a shot kicks 0.3 of its own (`viewMotion`'s `SCOPE_KICK`).

- **A sight is the gun's OWN, never one post put on every gun** (sent back on three guns at once). It grows out of the shapes the model
  has, is never wider than what it stands on, and is in the gun's own metal (the Freeze Ray's are its silver steel, not black).
- **What a model is known by stays.** The Grenade Launcher's ladder was taken off for a clean aim and asked back: it is aimed THROUGH, its
  lower rungs out, a post inside it.
- **Look at the real one first**: an AK's rear sight is a small notch on the end of the sloped block between the wood and the body, its front
  one a post on a wedge; an M79's is a leaf on a clamp, leaning back.
- **A back sight that goes round the tip is a thin rim** (half a pixel), as Rivals' rings: a whole pixel hid the crowd beside the aim.
- **Low**: "too large vertically" twice. The Pistol's is 40% of its slide's height, the least that clears what is between the eye and
  the tip.
- **The front tip stands half a pixel (0.125 units) under the top of the back sight**, so the back frames it. Level looked wrong; a whole
  pixel under hid the enemies behind the back sight.
- **The front post's tip is yellow** over an orange pixel (`pack_paint.sight_face`, `is_post`): the one colour that says "here" on
  every gun. It stays readable beside a glow (the Freeze Ray's line at full heat).
- **Every box shows its underside unless it rests wholly on the gun**: a frame's top bar without one looks hollow from the eye.
- The gun must clear itself: whatever stands between the eye and the tip and is taller than the tip hides the target.

## 29. A new melee weapon in first person (the Knight Sword, the Mace, the Spear; 2026-12-29, in the game since 2026-12-30)

Kit, numbers and tools: `Assets/effects/melee/` (`BRIEF.md`, "WHAT IS SETTLED"). The order that would have saved the first four:

1. **RENDER the reference at rest first, and lay ours beside it at the same size.** The user, on the fourth send-back: "you've looked to the bemycastlelord code like 3 times now and you cannot get the same idle stance". Each time its
   numbers were read, then the pose "adjusted" (tilted 38 degrees, rolled, other shoulders). BeACastleLord's sword: `../BeACastleLord/Assets/models/Weapons/Sword/Sword.blend`, camera `FirstPerson`, action `Idle` (its guard is not drawn there).
2. **Carry it to our view by a rule, not by eye.** Theirs is 90 degrees tall, ours 70: every depth times tan(45) / tan(35) = 1.428, then every place times (our arm's thickness / theirs): the same picture. The weapon's `Scale` and `Arm` are worked out so its length and the arm come out in theirs' proportion.
3. **The arms by `ViewmodelController`'s own code, sizes too** ("You should use the exact same code"): a posed hold with a `Fist`. A film lifts it (`shared/lift_arms.py`); arms drawn by a film's own code showed holds the game would never draw.
4. **What a good rest is**: the weapon stands up out of the top of the fist, about square to the forearm; the arm runs forward from beside or behind the eye, its top seen; the hand is closed round the grip. Sent back: forearms rising from the bottom edge ("the arm points up and the
   shoulders are in the floor"), a hand that touches the grip with its end ("the tip of the fingers").
5. **Too big on the screen is mended with `Scale`** or by holding it further out, never by pushing the elbows down: that is what made 4's fault. Measure weapon and arms together, at rest and through the swing.
6. **An arm is 3 thicknesses long: its cut end shows once the fist is much further from the shoulder than that**, which is fine in a swing, not at rest. A shoulder right by the eye suits a level sweep; for an overhead blow it puts the
   raised arm across the screen, so the Mace's is lower and behind (0.75, -1.6, 0.78).
7. As the weapon comes in line with the forearm (a blow straight ahead) the hand runs out to the grip's end, or the pommel shows through the arm.
8. **Look at the frames of the whole swing with no bodies and no effects** (`"Empty":true,"NoFx":true,"NoShake":true`) before filming it whole: the arm's end, a pommel through it and a weapon gone from the view are all hidden by the bricks.

- **The swing** (round 7): the hands cross the view and leave it; how, and Rivals' numbers, in Animations.md 89. The arms are the common box all through it, their cut ends in the picture as they cross.
- **A shaft lies ON the arms, in view for its whole length** (the Spear): round 7 put the fist over it and the user sent it back ("almost entirely inside the arms", they liked the arms before). A stab's hands then travel less (2.2 studs), and that is right.
- **The Spear is carried on the right, its blade up beside the crosshair, and stabs from the hip, then from over the shoulder** (2027-01-01; the user, of the one before: "too close of how it is in rivals"). That one was Rivals' own: dead center, the point
  under the crosshair, a stab from the right and one from the left, which our body never did. They picked this out of four (`Assets/effects/melee/Spear/variants/`: `NOTES.md`, the films, `in_game.sh` for the real controllers offline). **A reference's stance is for ideas: ours shows OUR third person's move.**
  Its shoulders move with the keys (`TArms`), and at the hip's full stretch the forearm falls away under the shaft, or the shaft's butt comes out through the arm.
- **A weapon on each hand** (the Dragon Claws, 2026-12-31): at rest both stand in the lower corners, pitched up with the talons half open and pointing in, the right one nearer and higher, the left one out low ahead (`clawStance`), the middle third of the view empty. Pointed ahead they are two fists; higher, they are over what is aimed at. `Posers.Special` gives the left arm's roll as its seventh value.

### A hold taken from another game (the Double Axe from Rivals' Battle Axe, 2026-12-30: six takes, so in this order)

1. **What a reference gives is where things are in the picture, never sizes, fields of view or shoulders.** Rivals is filmed at 120, ours is 70: match the picture, not the numbers. If it holds on the other side, turn its frame over first.
2. **Fit it, do not turn it by eye.** Read about eight points off the frame (both tips of each blade, the collar, two places on the haft, where a blade leaves the view), take the same points off our model's own vertices, and let a search find the place, the three
   turns and where on the haft each fist is. By eye it took five tries and was "too different still"; the fit put every point within 5% of the view on the first.
3. **Lay ours half clear over theirs and send THAT picture** (`Assets/effects/axe/round3/idle.sh`). Side by side, both of us missed what one over the other shows at once.
4. **Heavy is a head that lies flat, points ahead and has its near blade big and off the edge of the view.** Whole in the view and tipped up toward the middle it is light, however big.
5. **The arms are ours: as thick and as long as on our other weapons** ("I care more about coherence"; "They don't are anywhere near like the other weapons"). The right arm at the fist is 9 to 13% of the view's width (10.9 in the middle of 33 weapons), and an arm is
   3 times as long as wide (the Double Axe's too, since 2026-12-30). Shown on a sheet beside our weapons (`round3/beside_our_weapons.png`).
6. **A cut end that comes into the view AT REST is mended in the hold, the fists lower or nearer, never with a longer arm; in a swing it is left.** `ENDS=1 Assets/effects/axe/round2/film.sh game <out> 4.4 ''` says how far in each ever comes: keep both under -0.1, for the sway (at 0.0 offline it was in the view in
   97 of 3,461 frames of a playtest; at -0.14, in none of 3,597).
7. **Asked to move the hands, move the hands**: the shoulders stay the game's. An arm that then crosses the weapon is answered by where on the haft the fists are.
8. **Then give it to the user in the arm editor before it is in the game** (`tools/arm_editor/game.py`, `WAITING_MOTIONS`): they posed in minutes what five rounds had not. A tool that poses itself takes their hands into its own motion (`HOME` in `axeMotion`, blended out as a swing begins), their
   shoulders and rolls into both the motion and its hold, and its `saved.json` entry is emptied.

- **How a fist holds a haft**: across the arm, the haft goes THROUGH the fist, which reaches a little past it. Along the arm (a cut, a slam) it would come out through the arm's side, so there the fist stands under it from the eye and the haft lies on it. `axeMotion.FirstPersonArms` goes from one to the
  other by how far the two are in line.

## 30. The remade weapons and the user's arms in the game (2026-12-30)

All 36 remade weapons are in `src` and the served files, each held as `Arm_editor.html` shows it.

- **The numbers are the user's, set by hand** (`tools/arm_editor`): `OWN_HOLDS` is each gun over `LONG_GUN`, `HANDGUN` or its kind's hold (`like`). They are changed in the page, then `hold.py`, then
  here, never here alone. The Potion Flask, the Skull Staff and the Spatula pose themselves and take only their arm's place from it.
- **`python3 tools/arm_editor/in_game.py`** runs `src` and the served models as they are against the page: every arm and piece under 0.002 studs (all were 0.0000). Run it after any change to
  `ViewmodelController`, a gun's `Hands`, `Barrel` or `Length`, or a gun's model.
- **The film harnesses rename a gun's meshes**, so nothing finds one by its name there but a scope's `Front`, which they keep.
- The UZI and the SCAR stay at the `Length` the page showed them at (2.7 and 3.9), though they were built at 2.525 and 3.92.

## 31. Aimed, a gun moves about its sight (2026-12-30)

The user, on the first remade guns in the game: the Double Barrel's right click "doesn't go where the crosshair is"; then the strafe, the recoil and the camera, against `references/RivalsReference2.mp4`. Films:
`Assets/models/Guns/preview/viewmodel/round-rivals/films/aim_2026-12-30/`.

- **The `sight` point is the front tip itself, never the air over it.** The Double Barrel's stood 0.25 studs over its bead so its barrels would show: 66 px off at 1080. A breech that hides the barrels is answered with `SightTilt` (degrees the gun is
  tipped up about the tip; 3 there), which leaves the tip on the middle. **`python3 tools/models/aimed.py [Model ...] [--sheet out.png]` after any new sight or `SightReach`**: every gun within 3 px, no renderer.
- **Turned about the grip, a shot throws the sight off the target** (72 px on the Double Barrel, 17 px on average through a SCAR's burst). Turned about the sight (`viewMotion.SightTurn`, laid on by `ViewmodelController`'s `SightAt`), it may
  roll and jolt hard and the point stays: 2 to 9 px at a shot's peak, 17 on the Rocket Launcher. So a new move for an aimed gun goes in `SightTurn`; what moves it along the view (the push) is harmless as it is.
- **Measured off Rivals, frame by frame**: strafing, the gun rolls 9.7 degrees INTO the way it goes, 13 at the most, there in 0.23 s (`SIGHTS_LEAN`, rate 15.5, damping 0.44). A shot is all there on its own frame: 12% nearer, 8 degrees of roll,
  through to the other side 6 frames later, still by 0.25 s. Its view hardly moves.
- **The view's own throw is `Utils/viewPunch`** (up and tipped, first person only): home before the gun's next shot (under 2 px, streams too), or the middle of the screen lies about where that shot goes.
- **It is laid on UNDER every roll** (`CameraController`: `aimCFrame * tip`, then the strafe's roll, the recoil, the shake). The PlayerModule turns its next view from the camera as drawn; a tip laid over a roll swings the look sideways and comes
  off as a turn of the player's own aim: 5 degrees in 4 s of strafing fire at 60 fps, 20 at 240. After a change there, compare `AimCFrame` before and after a long burst while strafing: the same to the last digit.
- The kick's springs and each shot's side are `Utils/recoilSpring`, one for the gun and the view. What is worked out from how fast something changes forgets its last value when a gun comes to hand (`viewMotion.Raise`): swapped with the
  right click held, the aim goes 0 to 1 in one frame, and the new gun flashed 41 degrees over.
- `film.luau` takes `Trace` (the sight's place on the screen each frame, no pictures, 0.1 s a gun) and `StrafeEvery`.

## 32. A gun in each hand (the pairs, 2026-12-31; films only, not in `src`)

Kit, code and films: `Assets/effects/pairs/` (README first). `Hold = "Pair"`: PairController poses both, `ViewmodelController.Posers.Pair`, the Handle between the hands and every piece of both guns on its own Weld.

- **Each hand is the Pistol's right hand moved out**, never a gun laid in the corner: the eye looks down its back, the arm is level and runs straight ahead under it. **The user's own arms (2026-12-31): fist x 0.96 to 1.02, y -0.82 to -0.98, z about -1.65, tip up 3 to 6 degrees and in 3, the gun's top leaning OUT 12 with the arm rolled as much (`RightRoll` 0.2094)**, shoulder 8 behind. The models' first pictures had them at x 1.26 to 1.57, turned, the arms cutting in from the sides: like no other weapon of ours. **Lay a new hold under the Pistol's and the UZI's on one sheet before anything moves.**
- The middle stays free: both tips end about 10% of the view under the crosshair. The right click is the same hand drawn in (x 0.66 to 0.90), its roll KEPT: a gun that stands upright as it aims leaves the rolled arm behind. Nobody aims down a sight.
- **A stick is held as a drummer's: ACROSS the fist, standing up out of it, the hand closed on its grip and the butt under it** (the user: "they are pointing forward when they should be pointing more up and be grabbed more from the handle like other weapons"; photos in `Assets/effects/pairs/drums/reference/`).
  Rest 60 degrees up, raised 82, on the skin -7. Mine came out of the arm's front like a barrel. In line with the arm, for the 3 frames of a hit, the fist goes back so that the butt is inside it, never on top.
- **What goes up in a stroke stays low**: the Drum Sticks' lifted arms filled the sides of the view (23% of it on average, now 12%). Seven beats are the wrist's; only the eighth goes over the head, which makes it bigger.
- The first frame is drawn before the pair's controller has seen the tool: `pose` lays the pieces itself then.
- The user's page with them in: `Assets/effects/pairs/arm_editor/Arm_editor.html` (a copy of the editor; its README says how it goes into `tools/arm_editor`).

## 33. Two stone arms and nothing held (the Giant Hands, 2027-01-01, in the game)

Nothing is in the hand, so the arms ARE the weapon: `Hold = "Puppet"`, `Hold.Arm = 1.77`, `GiantArmClose` in first person (the third person's blocks 1.18 units longer at their far ends: every weapon's arm here is 1 : 3), at rest `X 1.04, Y -0.87, Z -2.15`.
The user asked "the arms are in the correct size like the other viewmodels?" and they were not: 6.4% of the view against the others' 9.9%. **Measure a new hold's arms as a share of the view beside three shipped ones before the first showing.**
