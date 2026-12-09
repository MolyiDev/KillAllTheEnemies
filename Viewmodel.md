# First-person guns

How a gun is held in first person (`ViewmodelController`), and how to add or fix one without a round of guessing.
Section 7 is the same gun worn across the back, section 8 the same grips in third person, section 10 how to check a
hold on a model that is not in the game yet.
The look was matched to reference screenshots of a first-person arena shooter at 90 FOV; this game's base FOV is 70.

## 1. The picture to hit

Judge every gun against these, on the straight-ahead frame:

- **The barrel runs along the view.** The gun sits under the eye and a little right, and its barrel line ends just
  below and right of the crosshair (about 2% right, 6-9% down the screen). A gun parked far right and turned inward
  reads as pointing somewhere else.
- **Arms run forward, never down or up into the gun.** The shoulders are behind and below the camera, so an arm
  enters from the bottom edge and runs along the gun to its hand. To fix an arm that comes down onto a handle, move
  the GUN (lower, further), not the shoulder.
- **Left arm from the bottom left** to the handguard or the top handle, beside the gun, not across it. The right arm
  is mostly hidden under the gun.
- **Hands on the model's real grips.** The user checks each gun's handles. Never place a hand by a guess from the
  bounding box.
- **An arm is one fixed block, the same on screen in every hold** (2026-11-30, off BeACastleLord's Minecraft arm,
  0.64 studs at its guns' 1.5 studs and FOV 90): `ARM_THICKNESS` (0.3) studs across for every stud its hand sits from
  the eye at the hold's rest, and `ARM_LENGTH_RATIO` (3) times as long. It hangs off the hand toward its shoulder,
  which only gives it a direction: it is never stretched to reach it. Running back toward the eye, its cut end leaves
  the view under it. One width in studs for every hold made the far holds' arms look thin (the Pistol's at 1.65 studs,
  the Eye Book's at 4.4) beside the Rifle's at 0.63.
- **A thicker arm still lands on the grip**: the holds' grips were placed for a 0.3 stud arm whose hand end sat 0.1
  past the hand point (`PLACED_ARM_THICKNESS`, `PLACED_ARM_REACH`). Every arm keeps that hand end and stands off the
  barrel's line by its extra half-thickness, so its face toward the gun is where the thin arm's was. Change a gun's
  `Hands` for the gun, never to fit an arm's size.

## 2. What each gun carries (its data file)

`src/Global/Data/Weapons/<Gun>.luau`, all shares of the BUILT gun's box (after `buildGunTool` scales and turns it):

| Field | Meaning |
| --- | --- |
| `Hold` | `Rifle`, `Pistol`, `Heavy` (handles on top, carried low) or `Launcher` (on the shoulder) |
| `Hands.Right`, `Hands.Left` | where each hand closes: X = share of the length from the BACK, Y = share of the height from the BOTTOM |
| `Barrel` | share of the height, from the bottom, where the barrel's axis runs |
| `LeftHandOn` | the moving piece the left hand holds and goes with (`"Pump"`, `"Break"`): Models.md section 20 |
| `Skins` | its other looks, each a model with its own `Hands`, `Barrel` and `Fx` (Models.md section 20): check each as a gun of its own, by its Tool's name |
| `IsFlipped` | the model's long axis points backwards. A model with a `Muzzle` attachment points at it and needs none, unless its `Muzzle` is behind the middle of its box: the front is the side of the box's middle the `Muzzle` is on (the Fireball, section 13) |
| `PitchDeg` | roll about the barrel, for a model built on its side |

Which grip each hand takes:

- **Rifle:** right on the pistol grip, left under the handguard (the hold lowers it by `LeftDrop`).
- **Pistol:** both on the grip, left a little lower. A gun as short as the UZI is a pistol here even with a stock:
  shouldered, it sat against the chest.
- **Heavy:** right on the rear handle, left on the TOP carry handle. A handle that runs across the gun looks like a
  thin post from the side: look at a three-quarter view before deciding it is a sight.
- **Launcher:** right on the trigger grip, left on the grip AHEAD of it (a fore grip under the tube), 1.3 studs or
  more apart. A second grip behind the trigger's, where a real RPG-7 has it, does not work on an R6 body (section
  10): the right hand is a stud in front of the chest and behind it is the shoulder.

## 3. Adding or fixing a gun

1. Put the model in `Assets/models/Guns/<Rarity folder>/<ModelName>.rbxm` and write its data file with a first guess
   for `Hands` and `Barrel` (copy a gun of the same hold; for a model we built, work them out from its own numbers:
   Models.md sections 18 and 19, "The hold"; a pack gun's are printed by `GunSources/BlockyPack/bake.py` from the
   points its `guns.py` entry names). A second gun in a tier needs a `Price` above 0, or it takes the tier's
   starter's place. A gun firing another gun's effect kit from a different model needs its own look in `gunFx`
   (`Templates`, with its `Port` and `FlashOffset`): Models.md section 19.
2. Run `tools/ree/guns.sh "<gun Name>"` from the repo root. It fetches the model's meshes through Tripwire if they
   are missing (they are private; Tripwire must be running), and writes
   `Assets/models/Guns/preview/viewmodel/check/<Name>.png`: the side view on top, two first-person frames under it.
3. Read the side view. The grid is one line per tenth of the box (white 0 and 1, yellow the half), the red ball is
   the right hand, the blue the left, the green line the barrel. Move the numbers until each ball is ON its grip and
   the green line runs down the middle of the barrel. If the muzzle is on the left of the picture, the model is
   backwards: set or remove `IsFlipped`.
4. Run it again and read the first-person frames against section 1. The red cross is the crosshair.
5. If the gun is right on its side view but wrong in first person, the problem is the HOLD, not the gun: section 4.
   Check what else uses that hold before changing it (`tools/ree/guns.sh` with no names renders every gun).
6. For motion (raise, look, shots, walk, jump, a free cursor's aim, the upgrade flourish):
   `MESHES=Assets/models/Guns/meshes tools/ree/viewmodel.sh "<gun Name>" <model file> <out dir>` writes a clip and a
   frame sheet. Each shot works the gun's moving pieces; with `'"Debug":true'` as the fifth argument the harness
   prints how far each piece of the copy is off its rest. A skin is filmed by its Tool's name
   (`"Minigun (Stylized)"`) and its own model file.
7. Measure it for the back (section 7). Do it again whenever its model or its `Length` changes.
8. Look at it in third person (section 8): `tools/ree/bodyposeall.sh "<gun Name>"`.
9. Code of its own that reads the held tool asks `wornLooks` (`ModelOf`, `ToolDescendants`, `CloneTool`), never
   `tool.Model`, `tool:GetDescendants()` or `tool:Clone()`: on every client the Tool's `Model` is drawn outside the
   character while it is held (`Workspace.HeldLooks`), so its glow rebuilds nothing. Models.md section 64 has why and
   the whole list.

## 4. The holds (`HOLDS` in `ViewmodelController`)

Camera space: +X right, +Y up, -Z forward. At FOV 70 a point is on screen while `|y / depth| < 0.70` and
`|x / depth| < 1.245`.

| Field | Meaning |
| --- | --- |
| `Scale` | the copy's size against the Tool |
| `Grip` | where the barrel line passes at the right hand's depth |
| `Cant` | resting pitch (X, up), yaw (Y, inward) and roll (Z), radians |
| `FocusGrip`, `FocusCant` | `Grip` and `Cant` with the aim held (section 9): nearer the middle, squarer to the view |
| `Right`, `Left` | the shoulders. Keep Z positive (behind the camera) and Y near -1, or an arm's cut end shows |
| `LeftDrop`, `LeftSide` | lower the left hand, or move it left of the gun's middle, so the arm sits beside the gun |
| `Back`, `Climb` | how far a shot pushes the gun back and tips it up |
| `Reach` | (optional) the hold is drawn this many times as far from the eye as a gun's, at full size: its sway, bob and raise grow by it, so on screen they are a gun's, and so do the placed arm's thickness and hand end the grips assume (the arms themselves are sized by their hands' depth) |
| `ArmLength` | (optional) its arms this many times as long as they are thick, for a hand that reaches far past its rest |

**A tool that poses itself** (`Hold = "Book"`, the Eye Book, 2026-11-30) goes through this same controller, never a
first-person view of its own: its game controller sets `ViewmodelController.Pose`, which hands back its Handle's frame
and both hands' points in the view's space each frame, and the copy follows the held tool's own Welds, transparency and
glow (`TMirror`). Its `Grip` is only where its palm rests (the point the rig turns about and the depth its arms are
sized at). It is drawn at full size 4 to 5 studs out (`Reach` 2.67), not shrunk near the eye like a gun: its effects
start on its pages, and a near, shrunk copy hid them behind it. Its casting hand reaches 7.7 studs out, so its arms are
`ArmLength` 6: at 3 the left arm's cut end was on screen in half of a casting run's frames, at 6 in none (measured over
the run in lune from `eyeBookMotion`). `ViewmodelController.GetHandle()` is where the copy was drawn, for the effects,
and `GetHandlePart()` the copy's Handle itself, for effects that ride it (`Client/Utils/heldRide`, VFX.md section 6):
an effect placed from `GetHandle()` alone trails the view whenever the copy is placed after it in the frame.

How to move things:

- Muzzle too low on screen: raise `Grip.Y`, or add `Cant.X` (0.05 is 3 degrees). Too far right: lower `Grip.X`.
- Gun too small: raise `Scale`, or bring `Grip.Z` toward 0. Nothing nearer than depth 0.5 should be on screen (the
  near plane can clip it): that is why the Heavy hold sits at -0.75.
- **Heavy is seen from above and behind** (2026-11-29, laid out off Rivals' minigun). A minigun's rear grip stands up
  off its back: with the eye level with it, the grip filled the middle of the screen and hid the whole gun. The
  barrel line now starts under the bottom edge (`Grip.Y` -1.12) and climbs 8.6 degrees (`Cant.X` 0.15) to put the
  muzzle's top about one muzzle's width (7% of the screen) under the crosshair, and focused 10%: a fat muzzle right
  under it read as too close (2026-11-29); the carry handle and the left arm
  are in view, the right arm under the screen. Work it out the same way for another such gun: the grip's top and
  the muzzle as `y / depth` at their own depths, then the pitch between them.
- An arm covers the gun: move the hand to the side (`LeftSide`), or push the gun further so the arm is smaller, or
  move that shoulder out and down. For a hand on a rear handle near the camera, lower the gun until the hand is at
  the bottom edge.
- The left arm crosses the gun: move `Left.X` further left, so it comes in diagonally from the bottom left. On the
  Heavy hold the shoulder went out and down (`Left` (-0.45, -1.0, 0.4) to (-0.8, -1.3, 0.3)). Moving the hand off
  the handle as well (`LeftSide` 0.3, `LeftDrop` 0.1) left it holding nothing (2026-11-29): the minigun's bar is
  0.1 studs wide on screen. On a top handle `LeftSide` and `LeftDrop` stay 0, and the arm comes over the gun.
- A hold is shared: after moving one, render every gun that uses it
  (`grep -l 'Hold = "Heavy"' src/Global/Data/Weapons`).
- **A fat cannon on the shoulder has its own hold, "Cannon"** (the Laser Cannon, 2026-12-02): on the Launcher hold its
  pack sat beside the eye and filled half the screen, and in third person half a stud inside the head. First person it
  is drawn smaller (0.65), further out and lower (Grip (0.6, -0.78, -2.0)), the head under and right of the crosshair
  and the pack in the bottom right corner; third person the barrel's line is further out and higher with more blade
  (Models.md section 29). A gun whose back half is far wider than its barrel needs its back's place checked, not only
  its muzzle's.

## 5. Mistakes already made

- Reading the reference's code and keeping our own placement. Copy the reference's LAYOUT first (where the gun and
  arms are on screen, measured off its screenshots), then adapt.
- Placing the gun by a share of its box height: a scope or a long magazine moved every gun differently. It is
  placed by its barrel (`Barrel`).
- Arms hung from above or beside the eye: they came down onto the gun. Shoulders go behind and below the camera.
- A gun bob at a different step rate from the camera's bob: the two beat and the hands shake. `Tune.BOB_STRIDE` is
  the camera's rate.
- Feeding the look sway the final camera (bob, recoil, shake): it rattles. It reads `CameraController.AimCFrame`.
- Coins homing on the chest in first person fly through the view: each homes on a point beside the body
  (`CoinsController`'s `FIRST_PERSON_SIDE`).

- 2026-11-30: a second first-person view for the Eye Book (its own copy and arms in its controller): the arms came out
  plain, thin and unlike every gun's. A new hold kind gets a hold here and, if it moves itself, a Poser (section 11).
- 2026-11-30: one arm width in studs for every hold. The same block reads thinner the further its hand is from the
  eye: size it by the hand's depth.
- 2026-11-30: an arm sized from the right hand's depth and used for both: the rifle's left hand sits twice as far out
  on the handguard, and its fixed-length arm ended in the middle of the screen. Each arm is sized at its own hand.
- 2026-12-03: a posed tool's film drew first person's arm as a thin rod, and it hid that the real arm (a block as thick
  as the cup at that depth) went through the Dice Cup. A preview's arm is the controller's own block (its thickness by
  the hand's depth, its length, its end past the hand, its shift off the tool), or it proves nothing about clipping.
- 2026-12-03: moving a liked grip to another side of the tool to clear a clip (the Dice Cup) put the arm over the mouth
  all the time and was sent back. Nudge the hand point alone; if that cannot clear it, keep the liked hold.
- 2026-12-03, the same again (the Whip): its film's arms were stand-ins (a 1-stud first-person arm from another
  shoulder, a third-person arm stretched to the palm), so the handle through the first-person arm and the raised
  third-person arm in the head showed first in the user's playtest. Both films now draw the game's arms
  (`preview_whip.luau`). Every preview of a held thing draws the controller's own arms before anything is shown.
- 2026-12-07: putting a held tool's model back in the Tool for an instant (to clone it) made the PlayerModule set
  its parts' `LocalTransparencyModifier` to 0 a frame later, and the third-person gun showed in first person. Clone
  through `wornLooks.CloneTool`; scale through `wornLooks.WithToolsIn` (Models.md section 64).
- 2026-12-07: the viewmodel's Humanoid (there for the shirt) made the gun's glow rebuild the whole viewmodel on every
  write. The Humanoid and the arms live in an `Arms` Model inside the viewmodel, the gun beside it.
- 2026-12-03 (the Whip): a held thing's rest pose is how a person holds it. A whip pointed ahead and then held level
  were sent back: its handle stands up out of the fist with the lash over the top, the butt down along the arm.
  Look up how the real thing is held before posing it.

## 6. Known rough spots

- Every model now names its `Muzzle` (2026-11-29); a model without one gets the middle of its front, under or over
  the barrel.
- 2026-11-29: no moving piece of a mesh gun moved in `tools/ree/viewmodel.sh`'s films, though the held Tool's did.
  The harness moved every MeshPart flat under the model (to give `ror --set` a short path), and the first-person
  copy tells a piece's parts by the piece they sit in. It now leaves them in place and prints each one's path. A
  harness that rearranges the model changes what the controller reads off it.
- The offline renders have bare arms and untextured guns: sleeves and skins are only seen in a playtest.
- 2026-11-29: `tools/ree/viewmodel.sh` recorded no viewmodel for a mesh gun (`ror` then failed 'no instance
  "Viewmodel.Model.m1"'). The controller calls it first person while the view is within 1.2 studs of
  `camera.Focus`, and the harness never set a focus (it stayed at the origin, 5.5 studs under the eye). The harness
  now sets `camera.Focus` to the eye each frame. A harness that stands in for the camera has to keep up with what
  the controller reads off it.
- A gun with a `Spin` piece (Models.md section 18) turns it in first person from `gunSpin.Get`, after the slide's parts.
- 2026-11-29, the same symptom again (no viewmodel recorded, for every gun): `gunSpin` had begun to play the
  barrels' sounds through `SoundsCore`, which waits for `ReplicatedStorage.Sounds` when it loads, so the
  controller's `require` never came back and the harness sat yielded with no error. The harness now stands
  `SoundsCore` in. When a harness records nothing and reports `"status":"yielded"`, look for a module the
  controller newly requires that waits for something the emulator does not have.

## 7. The gun on the back (`BackGunController`, `Utils/backGunModel`)

The gun a player picks with SHOW on the lobby's weapons screen (`TProfile.Loadout.Shown`) is worn across the back
in the lobby only (never in a match): `BackGunService` tells every client (`Loadout.Worn`) and every client draws
it. It leaves the back while that same gun is held in hand (the range). The copy and its weld to the torso are drawn
in the wearer's worn pieces' folder (`wornLooks.Of`), never in the character: the Eye Book's breathing on the back
and every swing-on's `ScaleTo` rebuilt the avatar there (Models.md section 64).

### The picture to hit

- The same size as in the hand (scaled to `Length`, as `buildGunTool` does).
- Barrel up over the right shoulder (`SLANT_DEG`), its side flat on the back, never standing off it at a lean.
- What is SEEN of it centred across the back (`RISE` over the UpperTorso's middle), and its nearest face just off
  the back (`GAP`). The three are `Tune` in `backGunModel`.
- Judge it from behind (centred?), side on (touching, and no lean?) and from straight above (parallel to the back?).
  The bug reports came from the last two: from behind a lean does not show.

### Adding a gun, or changing its model or `Length`

1. Get its hold right first (section 3). That also puts its meshes in `Assets/models/Guns/meshes`.
2. From the repo root, run `tools/ree/backgunfits.sh`. It measures every gun, and every skin of one under its Tool's
   name (`"Minigun (Stylized)"`), and rewrites
   `src/Lobby/Client/Utils/backGunFits.luau` (generated: never edit it by hand), one line per gun:
   `lean` and `roll` (the correction this pass, degrees), `ratio` (how much taller than wide the gun is seen down its
   barrel), `near` and the outline's point count. It runs again until every correction is under 0.3 degrees, which
   from fits already in place is one pass; from scratch, four or five. "not converged" means read the numbers: a gun
   whose correction swings sign each pass is the case `ROLL_DAMPING` is for.
3. Look: `tools/ree/backgunall.sh Assets/models/Guns/preview/backgun-all` draws every gun on a body from behind,
   side on and from above (`sheet.png`, three pictures a gun in that order).
4. For the motion (on, off, drawn into the hand, put back):
   `MESHES=Assets/models/Guns/meshes tools/ree/backgun.sh "<gun Name>" <model file> <out dir>`.

A gun with no entry in `backGunFits` still goes on the back, fitted by its parts' boxes: close, but it can sit off
centre and stand off the back (the next section says why). Measure it.

### Why it is measured off renders

Every one of these was a bug on screen first:

- **A part's box is not the gun.** Centring a pistol's box put it off to one side: the box is mostly air under the
  slide. Several models carry invisible effect parts (`VFXPart`, `Tip`, `TrinketPoint`, `FirePart`) far bigger than
  the gun: Poison Pistol, Hacker Drum, UFO Bullpup (one 7.8 studs long), Lavaforge, Corrupted Runes AK. Only what is
  drawn counts.
- **Some meshes are modelled at a lean inside their own part box.** The Starter Sniper leans 10.6 degrees in its
  box, so a gun lying flat by its box stood off the back at a tilt. Nothing in the engine can see inside a mesh.
- **`GunsCore.FindAxes` takes the gun's top from the MODEL's pivot**, which on some models is turned against the
  parts. Every part of one model is turned alike, so the unmeasured fallback snaps the side to the biggest visible
  part's nearest axis.
- **"Lay it on its thinnest side" is wrong**: some guns are wider than they are tall. The Starter Sniper went onto
  its belly.
- **The vertices cannot be read.** `EditableMesh` refuses the guns' meshes (they belong to another group, not to
  this experience's owner) and the files are Draco-compressed (mesh version 7). So `ror --ids` draws each gun as
  exact per-part masks, from cameras 400 studs away at 1.5 degrees, so a stud is the same number of pixels at every
  depth of the gun. Seen from above, the silhouette's long axis is where the barrel runs (the lean). Down the
  barrel, its tall axis is the gun's top (the roll). Side on, it is what is seen from behind (the outline used for
  centring). The lowest it reaches along its side is the face that goes on the back.
- **Roll is left alone on a round gun** (`ratio` under `ROLL_RATIO`, 1.5): down the barrel a drum or a gatling has
  no top to find, and the Hacker Drum wobbled half a degree each pass. It is halved each pass (`ROLL_DAMPING`)
  because a gun turned in its own plane by its data (the RPG's `PitchDeg`) swung past its answer every pass.
- **A gun with a drum or a tank touches the back with it.** The Hacker Drum's barrel and the Flame Gatling's body
  sit off the back by that much. That is the gun's shape, not a fit to fix.

### How it moves

- At rest a back gun costs nothing a frame: it is welded to the UpperTorso and the body carries it.
- While it moves (on, off, into the hand) every part is anchored and its welds are off, and it is scaled and placed
  by hand each frame: scaling a model welded into a live body drags the body. The welds go back on in the same frame
  the motion ends.
- Each gun is built once and cloned for every back. Further than `MOTION_RANGE` from the camera it goes on and off
  at once and silently.
- The lobby has no `R6Body`, so its avatars wear the default blocky R15 UpperTorso (2 x 1.6 x 1, the bench's body).
  The slot reads the torso's `Size`, so a scaled body moves it.

### Known rough spots

- A player's own avatar items on the back (a cape, a backpack) overlap the gun. Nothing removes them.
- A gun's particle effects and beams run on the back as well as in the hand (the Corrupted Runes AK has 99
  emitters, the UFO Bullpup 71).
- The landing knock is `Weapons.Revolver.Holster`, wired before a listening round.

## 8. Third person (`BodyPoseController`: `Aim`, `Tune.HOLDS`)

Every R6 body holding a gun puts its hands on the same grips as first person: both read `Hands` and `Barrel` through
`Utils/gunGrips`. A new gun whose side view is right (section 3) usually needs NOTHING here: its hold places it.

### The picture to hit

- **Hands on the gun's real grips**, the same as first person.
- **The gun rests ON the hands**, never through them. An R6 hand is a 1-stud block; a thin gun centred in one vanishes.
- **The hand blocks lie flat** against the gun, never on a corner.
- **The gun is clear of the body**: out in front, right of centre, never inside the torso or the head.
- Per hold: a **rifle** shouldered (stock at the right shoulder, right arm along it, left under the fore-end); a
  **pistol** out in front of the right shoulder, both hands under it; a **heavy** at the hip, hands over its top
  handles; a **launcher**'s tube beside the head.

### Checking a gun (about a minute)

1. `tools/ree/bodyposeall.sh "<gun Name>"` (several names, or none for every gun). The meshes must be in
   `Assets/models/Guns/meshes` already (`tools/ree/guns.sh` fetches them). It writes
   `Assets/models/Guns/preview/bodypose/<Name>/views.png` and every gun's row in `.../bodypose/all.png`: front-right,
   right side, behind on the left. A red ball marks the right grip, a blue the left.
2. Read it against the picture above. A rifle's blue ball shows just above the left hand: that is the drop, right.
3. If anything is off, print the numbers (paste the gun's Name and its model file's absolute path):

   ```sh
   ree run --harness tools/ree/BodyPose.luau --seconds 1.55 --offline \
     --context '{"Gun":"<Name>","Model":"<absolute model path>","Debug":true}' \
     --mount ReplicatedStorage/Packages=Packages --mount ReplicatedStorage/Types=src/Global/Types \
     --mount ReplicatedStorage/Data=src/Global/Data --mount ReplicatedStorage/GlobalShared=src/Global/Shared \
     --mount ReplicatedStorage/Shared=src/Game/Shared --mount ReplicatedStorage/ServerUtils=src/Global/Server/Utils \
     --mount StarterPlayer/StarterPlayerScripts/GlobalClient=src/Global/Client 2>&1 | grep -o 'DEBUG t=1.5[^"]*'
   ```

   `off` is each hand's end from its grip: when it lands it is exactly `HAND_INSET` and `Drop` together (0.32 and
   0.49 on a rifle, 0.25 and 0.40 on a pistol, 0.34 and 0.48 on a heavy: its left hand sits over the top handle,
   the posts running up into it). Bigger means the hand fell short. `slides` is how far each arm came out of its
   shoulder: at 0.50 that arm is at its limit and the gun was moved to meet it.
4. Fix by the table below, and render again. For motion (the raise, an aim sweep, a burst), one gun:
   `VIDEO=1 tools/ree/bodypose.sh "<gun Name>" <model file> <out dir>` writes `<out>/video/sheet.png` and a clip.
5. A hold change moves every gun of that hold: run `tools/ree/bodyposeall.sh` with no names and look at all of them.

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

- **The gun goes where it looks right; the arms come to it.** R6 arms are rigid (no elbow, the grip 1.58 studs from
  the shoulder joint), so an arm slides along itself out of the shoulder (up to `ARM_SLIDE_OUT`) or into it
  (`ARM_SLIDE_IN`). The hold's `Grip` (the barrel line at the right hand's depth, in the aim frame at the torso's
  centre) is kept while both hands reach it that way; past that the gun moves the least that brings them in
  (`SETTLE_ROUNDS` of pulling each hand into reach, the right last: its hand carries the gun).
- **`Drop`** puts each hand's end that far under its grip, across the arm, so the gun rests on the hand's face.
  **`HAND_INSET`** puts the grip that far inside the hand's end. Each arm is rolled about its reach so its front face
  is toward the gun.
- **`Blade`** turns the torso right off the aim, bringing the left shoulder forward to a grip far up the gun. The
  head turns back onto the aim; the standing legs take `LEG_BLADE` of it.
- **The kick** tips the aim frame, shoves the gun back along its barrel (`KICK_BACK`) and lets the arms further into
  the shoulders (`KICK_SLIDE`). **The raise** brings a new gun up from low and pointing down, past the hold and back
  (`RAISE_*`).
- Each body's shoulders are read once (`Aim.Shoulder`), its gun's grips once per gun (`gunGrips`), its grip weld once
  per gun: a frame does no lookups by name.
- In first person the body's gun and arms are hidden: the gun sits at `HOLD_FIRST_PERSON` and nothing is settled.

### Mistakes already made

- **Pulling the gun in until rigid arms reached its grips exactly.** Both hands landed, but the pistol ended up
  against the chest and the minigun inside the body. Let the arms slide out of the shoulder instead.
- **Centring a hand on its grip.** The 1-stud block swallowed the shotgun's and the rifle's fore-ends. Hands go under.
- **An arm left at its minimal turn** sits on its corner, which pokes up through the gun.
- **Rolling to whichever face is nearest the gun.** The face (and the shirt's sleeve on it) swaps mid-aim. Always
  the front face.
- **Too little blade** (under 40 degrees on a rifle): the only place both hands reach is the chest's middle, with the
  right arm folded flat across it.
- **Judging with a 2 x 1 x 1 head.** That is the part's box; an avatar's head mesh is about 1.25 across, and the
  RPG looked to go through it. The stand-in's head is 1.25.
- **Not looking from behind on the left and from the side.** The reported bugs (a hand through the gun, the gun in the
  body) show there; the front-right view hides them.

## 9. Focus: the aim held (2026-11-29)

Holding the right mouse button or L2 with a gun in hand: every gun, in both views. `WeaponController` owns it
(`Focus`, 0 to 1 on a critically damped spring: 90% in 0.32 s, 0.78 s for a Heavy hold, let go in 0.16 s) and
everything else reads it. Touch has no aim button (the one-button rule).

| What | Where | Number |
| --- | --- | --- |
| The shot's cone closes, for real | `GunsCore.SpreadDeg(gun, isFocused)`: `Weapons.Fire` carries the flag, both servers and `Weapons.Shot` use it | `FOCUS_SPREAD` 0.4 of the cone |
| The crosshair closes with it | `CrosshairController.spreadOf`: it draws the cone, so it cannot shrink unless the cone does | |
| The gun comes to the middle | `ViewmodelController`: `Grip` to `FocusGrip`, `Cant` to `FocusCant` | per hold |
| Barrels that turn wind up, cold | `gunSpin.Drive(tool)` each frame it is held: no heat, only a shot heats | full speed in 0.3 s |
| The view pushes in | `WeaponController.FocusFov()`, subtracted by the match's `TweensController` and the lobby's `RangeController` (each is its place's only FieldOfView writer) | 4.5 degrees off 70 |
| The screen's edges dim | `CrosshairController`'s `FocusDim` ScreenGui, four gradients under the HUD, off when not focused | 0.5 at the edge |
| A stream shivers half as much | `WeaponController.shakeView` | `STREAM_SHAKE_FOCUS` 0.5 |

- **Measured off the reference, not felt** (a clip of Rivals' minigun, phase correlation between frames at 1080p):
  aiming pushes the view in about 8% (ours: 70 to 65.5 degrees is 7.6%); firing from the hip the whole view jitters
  about 3 pixels a frame, changing direction 15 to 25 times a second; aimed, about half that; it fades in and out
  over 0.2 s.
- **A stream's rumble** (a gun firing again sooner than `SHAKE_SECONDS`, which used to get no shake at all): one small
  `CameraController.Shake` every 0.1 s it fires, each fading over 0.2 s at 4 swings (20 a second), so they overlap
  into a steady shiver that starts and stops with the trigger. 0.34 in third person, 0.2 in first. It is positional,
  as every shake here is, so far walls move less than Rivals' (theirs turns the view): what reads at range is the
  gun's own rattle and the flash.
- **The flag is the client's word.** It is a held button with nothing on the server to check it against, and it only
  narrows the cone; both `Fire` handlers say so.
- **Checked in a lobby playtest** with simulated keys (Tripwire `simulate_keyboard_input` press / release of
  `ButtonL2` and `ButtonR2`; a simulated mouse click is too short to fire a shot) and a probe printing on change:
  focus 0 to 1, FieldOfView 70 to 65.5, the dim on and its edge at 0.5, the barrels at full speed, shots fired
  focused with no error on either side, and everything back at rest on release (the barrels coast down over 1.1 s).
- **Rendering it:** the harness has a `Focus` act from 10.0 s (on the same spring, three shots at 10.7, 10.9 and 11.1,
  out from 11.5). Rest, a shot, focused and a focused shot as four frames:
  `MESHES=Assets/models/Guns/meshes TIMES=2.0,2.25,10.6,10.75 SIZE=960x540 tools/ree/viewmodel.sh "<gun Name>"
  <model file> <out dir> 12.2` (the last number is the seconds recorded: the default 9.8 stops before the act).
  The sheets kept: `Assets/models/Guns/preview/viewmodel/focus/`.
- **Measuring a reference's shake:** `python3 tools/clipshake.py minigun.mp4 3.4 2.2` (the hip stream) printed 2 to
  3.7 pixels a frame; the crop must be far background with no gun, flash or HUD in it.
- **Not done:** a spin-up sound (it needs its own listening round), other players seeing the barrels wind up before
  the first shot (the focus is not replicated; they see them turn from the first shot), and a cost for holding it
  (nothing stops a player holding the aim all match).

## 10. Checking a hold before the model is in the game (the Rocket Launcher, 2026-12-01)

Sections 3 and 8 need the gun's `.rbxm`, which a model of ours only has after a bake and an upload. Where its grips
go is a question for the MODEL, so it is answered first, on a stand-in:
`Assets/models/GunSources/RocketLauncher/hold/check.sh [length in studs]` (Models.md section 23).

- **The stand-in** is the generator's boxes as plain coloured Parts in a Model with what `buildGunTool` reads: an
  unseen `Frame` spanning the gun (the biggest part, so `GunsCore.FindAxes` takes the barrel from it) carrying a
  `Muzzle` attachment. Built by lune at 0.2 studs a unit; the game scales it to `Length`. lune's `CFrame.Angles`
  is not trusted (CLAUDE.md): a turned box's CFrame is written as its twelve numbers.
- **The gun record** is written into a COPY of `src/Global/Data` (an Id no gun has, the Name, `Hold`, `Hands` and
  `Barrel` worked out from the boxes, a `Length`), and the copy is mounted in place of the game's data
  (`--mount ReplicatedStorage/Data=<copy>`), so nothing in `src` changes.
- **Both harnesses run as they are** (`tools/ree/BodyPose.luau`, `tools/ree/Viewmodel.luau`). ror draws plain Parts
  with no mesh files, so the `MESHES` step is not needed. `ree record` prints nothing a script printed: the hands'
  numbers come from a second, short `ree run` with `"Debug":true`.
- **Read it** as section 8 says: each hand's `off` about 0.32 is on its grip, `slides` 0.50 is an arm at its limit.
  Look from above as well as from the front, the right and behind: two arms merged into one lump, or crossing,
  show there.

What it found for the launcher (Length 6.0, 0.195 studs a unit):

- **An R6 hand is a block a stud wide.** Two grips half a stud apart (the real RPG-7's spacing at this size) put
  both hands on their grips and the two arms through each other.
- **A left grip behind the trigger's fails at any distance.** At 1.3 studs behind, the grip is beside the head, the
  left arm is at its limit and lies across the right one.
- **A left grip ahead of the trigger's works from 1.3 studs** (6.5 units): both hands land, a gap between them, the
  left arm at its limit (0.50) and the right barely out (0.06). At 0.9 and 1.1 studs the hands touch.
- **First person** (the Launcher hold): the gun sits low on the right with its back half filling the bottom right
  corner, the left arm comes in from the bottom to the fore grip, the right arm is under the gun.
- **Not judged on a stand-in**: anything of the look (it has no texture and a stepped nose), the back fit, the kick.
  Run sections 3, 7 and 8 on the real model once it is built.
- The Launcher hold has no gun in the game yet: its `Grip`, `Blade` and `Drop` were never tuned against a real
  model. If the left arm at its limit reads as a stretch on the real gun, that is the hold's to fix (section 8's
  table), not the grips'.

## 11. A tool that poses itself in one hand (the Spatula's "Melee", 2026-12-02)

The second hold whose tool is posed by its own code, after the Eye Book's "Book". What a new one takes:

- **`ViewmodelController.Posers[hold]`**, a table by hold (it was one `Pose` hook, which a second self-posed tool
  would have taken from the first). A Poser answers the Handle's frame and each hand's point in the view's space; the
  copy then follows the held tool's own parts (`POSED_HOLDS`), its Welds, fades and glow, so anything the controller
  lights on the held tool (the Spatula's charge cells' Transparency, its polish's EmissiveStrength) shows in first
  person with no code of its own.
- **Its `HOLDS` entry is only where the palm rests and the shoulders are**: `Grip` is the palm at rest in first person
  (`spatulaMotion.FirstPerson` of its rest hand), the right shoulder behind it under the view, the left one low and
  out of sight (a one-handed tool's left hand hangs below the screen: `SpatulaController`'s `FIRST_PERSON_LEFT`).
- **The tool carries a `Tip`, not a `Muzzle`** (`buildGunTool` for "Melee"): BodyPoseController takes a Handle with a
  Muzzle as a gun and would aim both arms at the target. Third person is the controller's: the right arm reached at
  the palm after the Animator (`reachArm`), the Handle placed through `RightGrip` so the palm is the arm's own hand end
  (the Eye Book's book floats; a held handle cannot).
- **First person is the third-person pose pushed out from the eye** (`spatulaMotion.FIRST_PERSON_REACH`, `_SHIFT`):
  at the shoulder it filled the right third of the screen; pushed back and right, it stands at the right edge with
  its blade up and its swings crossing the lower screen. Effects off it in first person leave from the tip, the
  furthest point from the eye.


## 12. A staff held upright (the Lightning Staff's "Staff", 2026-12-02)

The third hold whose tool poses itself and the first that fires shots as a gun does: `StaffController` answers
`Posers.Staff` and plays each shot's motion from `WeaponController.ShotKicks.Staff` (the gun, the holder, the shot's
count), while `WeaponController` draws the shot as any gun's, from the tool's `Tip` (`getMuzzle` and the copy's
`GetMuzzle` take a `Tip` where there is no `Muzzle`). A `Tip`, not a `Muzzle`, so BodyPoseController's gun holds leave
it alone. Its `HOLDS` entry is the palm at rest in first person and the shoulders, as the Spatula's; it is drawn at full
size with `Reach` 1.3. The left hand hangs out of the view. Animations.md 23 has the motion.

## 13. A ball over the open palm (the Fireball's "Cast", 2026-12-03)

The fifth hold whose tool poses itself, after the flask's "Throw" it copies: `FireballController` answers
`Posers.Cast` from `fireballMotion` (VFX.md 56 has the cast), the copy following the held tool's transparency, glow and
its flames' `Spin` Weld, which the controller turns every frame (gunSpin turns it too while the aim is held; its step
runs first, so the controller's write is the one drawn). Its tip is a `Tip` (`buildGunTool`), so no gun hold takes it.

- **A posed copy is drawn at full size** (its parts ride the held tool's own Welds; a `Scale` under 1 would split them),
  so a big held thing is kept small on screen by distance: the `Cast` hold's Grip is the palm at rest 6 studs out, low on
  the right (`Reach` 3.1), where the ball and its flames stand about a fifth of the screen. At the flask's 3.7 studs they
  stood half the screen tall over the crosshair.
- **Third person: a rigid R6 arm has no wrist**, so the palm is not the arm's hand end: with the palm up it sits on the
  forearm's top near the fist, pushed out it is the fist's end (`fireballMotion.PalmOnArm`, from the arm's own line).
  A ball over the hand end with the hand below the shoulder was drawn inside the arm.
- **Upside down, for want of `IsFlipped`** (2026-12-03): its `Muzzle` is the ball's middle, under the middle of its
  box, so `FindAxes` took the ball's bottom for the front and the palm sat at the main flame's tip (Models.md 30). A
  self-posed tool's films are read for the tool's own way up (flame on top, the skull upright) before its effects.
- **A new ball grows, it never pops in**: the copy here follows the held tool's transparency, so while the held ball is
  hidden `fireballFx.Form` draws a growing copy of its parts at `ViewmodelController.GetHandle()` (VFX.md 56).

## 14. A box on the shoulder, checked before it has a carry (the Boombox, 2026-12-03)

The Boombox is a model only (Models.md section 32): it has no data, no hold and no controller. Its plan is a carry of
its own posed in code (PlanWeapons.md section 4). What `Assets/models/GunSources/Boombox/hold/check.sh` found by
putting a stand-in of it on the body with the Cannon hold (section 10's method, with the boombox's own line in a copy
of `Tune.HOLDS.Cannon`), for whoever builds that carry:

- **A tall box is carried by its TOP, not its middle.** `Barrel` is the line a hold runs along the view. With it at
  the case's middle, the deck stood 0.6 studs over the line in first person: the handle beside the crosshair and the
  antenna filling the right edge. With it at the deck's top (`CARRY_Y`, Barrel 0.603) first person looks DOWN
  on the deck, the handle under and right of the crosshair, the rear end below the screen. Third person's `Grip.Y` is
  then that much higher (2.9 for a case whose foot rests on the shoulder).
- **First person never sees the face that looks away from the head.** Along the shoulder with its woofers out to the
  right, the eye sees the deck and the face toward the head. So what must read in first person goes on the deck (the
  boombox's level meter, on the half beside the handle), and the pumping cones are third person's. Drawing first
  person's copy turned end for end would show them: a Poser hands back any frame (section 4). Not tried.
- **Two hands under a box 1.15 studs deep need the torso turned 75 degrees.** The left arm is the limit: at the
  Cannon's 60 the hold pulled the case 0.05 to 0.2 studs into the head however far out its line was put (`slides`
  0.50 on the left). Nothing was inside the head or the torso with the line 1.9 studs out, the torso at 75 and the
  hands 5 units (1 stud) apart under the base (`off` 0.31 each, `slides` 0.50 right and 0.29 left). That much turn is
  a reason for the planned one-hand carry: the right hand under it, the left free.
- **The stand-in's colours say which way a face looks**: the woofers' boxes pink, the end radiators' yellow. One
  picture then answers "is the right face outward" (it was: with the front toward -x a holder's right is -z).
- `hold/clear.py` prints how far each part is inside the head and the torso, as the Laser Cannon's does. Arms through
  the model are not measured: look at `preview/hold_third.png`.

## 15. A box carried on the shoulder (the Boombox's "Shoulder", 2026-12-03)

The sixth hold whose tool poses itself (`BoomboxController` answers `Posers.Shoulder` from `boomboxMotion`), with a
`Tip` (`buildGunTool`), so no gun hold takes it. Section 14's stand-in found a two-handed carry on the Cannon hold
needed the torso turned 75 degrees; posed in code it is carried in one hand: the right forearm held out level under the
base, the box on the shoulder and the forearm (Animations.md 24), the left arm free.

- **First person sees the face that looks away from the head only if the box is turned.** The copy is drawn end for end
  and toward the eye (`FIRST_PERSON_YAW` 205 degrees, its top tipped 12 toward the eye), so the woofers pump in view,
  low on the right 5.6 studs out (the hold's Grip, `Reach` 2.9; a posed copy is drawn at full size, so kept small by
  distance). At 4.6 studs it covered the right third of the screen and the crowd behind it.
- **Its pieces are moved on their Welds** (Models.md 32), which the copy mirrors: ViewmodelController leaves a posed
  tool's pieces other than Spin and Crystal on their mirror (the Dice Cup's change, which this needed too).
- Seen in ror (`Assets/effects/boombox/preview.sh fp`, a stand-in arm at the hold's place), not from the real viewmodel.

## 16. A cup shaken and slammed in one hand (the Dice Cup's "Cup", 2026-12-03)

The seventh hold whose tool poses itself: `DiceController` answers `Posers.Cup` from `diceMotion` (Animations.md 25),
with a `Tip` at the mouth (`buildGunTool`), so no gun hold takes it.

- **A rigid R6 arm cannot reach every point, so the cup goes where the fist lands.** The motion says where the cup's
  middle goes; the fist holds one spot on its wall, turning with the cup (`diceMotion.Fist`, `Tune.GRIP`: 0.62 studs off
  the middle line, a stud-wide fist sunk into a cup 1.6 across, on the shoulder's side at rest; worked out each frame as
  the point nearest the shoulder, it slid round the cup and snapped the arm, Animations.md 25 round 2). Third person reaches the arm for
  that point, then places the cup by where the arm's hand end really is, the same offset off it, so the fist never
  floats off the wall or goes through it however far the keys send the cup. The rest pose puts the fist 1.55 studs
  from the shoulder joint, the arm's reach (1.58), so at rest the two agree.
- **First person looks down into the mouth**: the cup low on the right 5.3 studs out (the hold's Grip, `Reach` 2.7; a
  posed copy is drawn at full size), its dice in view; the slam turns its foot to the eye for a moment.
- **First person's fist is third person's grip pushed out** (`diceMotion.FistFirstPerson`, 2026-12-03): the arm there
  is a block as thick as the cup (0.3 a stud of the palm's 5.3 studs' depth), so with its end on the grip itself it
  showed inside the rim once the cup tipped at the aim. A grip on the cup's side toward the view's bottom right was
  tried and sent back ("now the hand is mostly always inside... I liked how it was held before"): the thick block then
  crossed in front of the mouth all the time. The grip is the liked one, 0.3 further off the cup's line and 0.3 toward
  its foot: the cup does not move. The film's arm is that block now, not a thin stand-in, which had hidden it.
- **Its dice are pieces moved on their Welds** (`Die1`, `Die2`, Models.md 31): the rattle is written on the held tool's
  Welds and the copy mirrors them (section 15: a posed tool's pieces other than Spin and Crystal stay on their mirror).
  Their transparency (out of the cup while thrown) is mirrored the same way; the new dice dropping in are `diceFx`
  copies drawn at `ViewmodelController.GetHandle()`, as the Fireball's new ball is (section 13).
- Seen in ror (`Assets/effects/dice/preview.sh fp`, a stand-in arm at the hold's place), not from the real viewmodel.

## 17. A guitar slung across the body (the Electric Guitar's "Guitar", 2026-12-03)

The eighth hold whose tool poses itself and the first with BOTH hands on it: `GuitarController` answers `Posers.Guitar`
from `guitarMotion` (Animations.md 26), with a `Tip` on the strings under the strumming hand (`buildGunTool`), so no gun
hold takes it.

- **Third person: two rigid R6 arms reach for two moving points**, the strumming hand (over the strings, swept across
  them on each stroke) and the fretting hand (under the neck and behind it, moved down it chord by chord).
  `guitarMotion.ArmFrame` lays each arm from its shoulder's line to its point, its hand end a little past the point, and
  slides it along itself to reach (out of the shoulder at most 0.5, into it 0.15, BodyPoseController's limits). The
  guitar is placed off the torso, not off the hand (slung, as a strap carries it), through the grip weld; the right arm
  then only moves over it.
- **First person: carried as third person carries it, faced ahead** (round 3, 2026-12-03). The neck rises across the
  screen to the left and away, the strings' face ahead and tipped 15 degrees up, the strum point low on the right 3.6
  studs out (the hold's Grip, `Reach` 1.9; a posed copy is drawn at full size). The eye sees the guitar's back with
  its yellow edge, as a player sees their own guitar. Two carries were sent back first: the strings' face turned to
  the eye (the guitar looking at the player) and then turned up (a guitar lying on its back, "looking upwards" next
  to third person's, which looks ahead). Match first person's turn to third person's before anything else.
  - **The neck's raise turns in the screen's plane** once the guitar faces ahead: the pyro's thrust at the jolt's share
    put the headstock on the crosshair, so first person takes a quarter of the raise (`FIRST_PERSON_RAISE`).
  - **The strumming hand is in front of the strings, its arm in front of the body** (round 4: "the right hand is going
    through the guitar instead of being in front touching the strings"). A strummer's forearm lies along the body's
    top front edge and swings from the elbow, the hand sweeping across the strings in front of the body. Here the fist
    is a block 1.08 studs across (an arm's width at the hold's depth), so it stands `FIRST_PERSON_OUT` (0.57) further
    out of the strings than third person's (`guitarMotion.StrumHandFirstPerson`). The right shoulder is far out to the
    right at the strings' depth, a little over the strum point (5.5, -1.2, -3.9): the forearm comes in from the side
    over the body's top edge, as a strummer's lies along the top front edge (round 5: a strumming hand comes at the
    strings from above or from the side, almost never from below). From a shoulder behind the eye the arm ran back
    through the body; from one low and beyond the guitar (4.6, -3.4, -5.4) it came up at the strings from under the
    body. `fp_candidates.sh` with `VIEW=side` or `VIEW=top` looks across the carry, where what goes through what shows.
    The arms are `ArmLength` 7 here, so the right one's cut end is off the screen's edge.
  - **The left shoulder** is low and out on the left (-2.4, -4.6, -2.0): the fretting arm comes in diagonally under
    the neck and the headstock stays clear (straight up from under the fretting hand, it stood over the headstock).
  - **The pyro's charge shows on the body's back** (Models.md 33): seen from behind, the inlays are out of sight.
  - `Assets/effects/guitar/hold/fp_candidates.sh '<candidates JSON>' <out>` draws carries side by side, one an eye 200
    studs apart, with the arms as the controller draws them (`"NoArms":true` for the guitar alone, `"Lit":n` lights the
    first n charge cells, `VIEW=side` looks across from the right).
- Seen in ror (`Assets/effects/guitar/preview.sh fp`, stand-in arms at the hold's shoulders), not from the real
  viewmodel.

## 18. A whip carried coiled and cracked down the aim (the Whip's "Whip", 2026-12-03)

The ninth hold whose tool poses itself: `WhipController` answers `Posers.Whip` from `whipMotion` (Animations.md 27),
with a `Tip` at the knot (`buildGunTool`), so no gun hold takes it.

- **A posed copy follows the held tool's bones too.** The lash is a skinned mesh bent by its Bones (Models.md 34), so
  ViewmodelController pairs the copy's Bones with the held tool's when it builds a posed copy (`pairBones`, beside
  `pairParts`) and copies each `Transform` every frame. WhipController writes the bones once, for the frame the whip is
  drawn in: first person's copy's Handle for your own whip, the held tool's for everyone else's.
- **The lash is aimed from the space the hand is drawn in**: in first person the crack's target is taken into view space
  and back through `whipMotion.FromFirstPerson`, so the handle (and the lash's plane) points at the target from where
  first person draws the hand, and the cracker breaks on the same point the server deals on.
- **Its `HOLDS` entry is the palm at rest in first person** (`whipMotion.FirstPerson` of `REST_HAND` plus
  `FIRST_PERSON_CALM`: (1.15, -1.1, -2.37)), the shoulders as the Spatula's, `Reach` 1.3. The lash crosses the view
  from there to the crosshair as it cracks.
- **At rest first person has a pose of its own** (2026-12-03: at the throw's mapping alone the palm was at
  `y / depth` -1.27, under the screen, and the whip was not seen at all): `whipMotion.HeldFirstPerson` lifts it
  1.25 studs into the bottom right and stands the handle up out of the fist (tipped up 70 degrees, turned 20 in, rolled
  10 to the left), the coil on top and the butt down inside the arm's block, as a whip is held (pointed ahead or held
  level it read wrong; turned 40 in across the view it pointed left). Off rest the handle is tipped 12 degrees in its
  own plane (`FIRST_PERSON_TUCK`: the lash is aimed off the drawn handle, so it still lands on the target), which keeps
  its butt in the arm through the throw. The whip is drawn 0.15 studs back along its handle from the palm
  (`FIRST_PERSON_SINK`), so the hand closes up to the collar instead of holding it on the arm's end. A crack takes the lift off over the first half of its wind-up and it comes back 0.35 s after the hand is home,
  so the throw is drawn as before. The plane the lash is aimed in is read off the drawn handle, so it stays true.
- **A tool that bends by where it is drawn gets a Bender** (`ViewmodelController.Benders[hold]`, 2026-12-03): called
  with the held tool and the copy's Handle frame after the copy is placed and before it takes the bones. The Whip's
  lash lies on the floor, which depends on the frame it is drawn in, and first person's rig (sway, bob, aim) is only
  known inside this step: bent in the frame drawn a frame before, its end went studs under the floor through the throw.
- **In first person the lash's ribbon lights late** (`CLOSE_RIBBON_FROM`, 0.6 of the way to the crack): through the
  wind-up the lash's end passes by the eye, and its ribbon filled the view.
- Seen in ror (`Assets/effects/whip/preview.sh fp`, `fpidle`, `fpretract`), its arm the controller's own block, not
  from the real viewmodel.

## 19. A crossbow whose pieces are posed together (the Hand Crossbow, 2026-12-03)

A gun-hold gun (Hold "Pistol", both hands on the grip), so first person is the copy gunAction's pieces ride, but its
seven pieces are not on a travel each (Animations.md 28): the copy takes each one's place off the held tool's
(`crossbowAction.Shift`, in the Handle's space at the held size, its move scaled by the hold's `Scale`), and hides the
bolt on the rail while the held one is hidden (`IsCrossbow` pieces). `tools/ree/guns.sh "Hand Crossbow"`: the bolt's
line ends under and right of the crosshair, the limbs spread across the bottom of the view.


## 20. A great axe in both hands (the Double Axe's "Axe", 2026-12-04)

The tenth hold whose tool poses itself: `AxeController` answers `Posers.Axe` from `axeMotion` (Animations.md 31), with
a `Tip` at the spike (`buildGunTool`), so no gun hold takes it. Both hands are on it. Its first person took five
rounds in one day, and what they taught is for every melee weapon after it.

### The rules

- **First person shows what third person does: where a move goes, and how far.** The user, of a slam drawn on the
  right of the view while the body brought it to the middle: "Not what I meant... the actual third person was making
  it go to the center, raising it and slamming. So actually what I wanted is to look more like third person." And of
  sweeps kept inside the view: "On third person is more exaggerated, the swings of the axe go a lot more, in first
  person they seem to want to stay always on screen which is not a thing that always are done in games." When the
  two views differ in where a move goes (the middle, a side, up) or how big it is, first person is the one that is
  wrong. A weapon leaving the view on its wind-up and its follow-through is ordinary; never shrink a swing to keep the
  weapon on screen.
- **When first person "looks strange", compare it with third person move by move before restyling anything**, and ask
  which move if it is not clear. The first complaint ("the animations of the axe look very strange on first person.
  You can look at the ones of BeACastleLord and its heavy attack of the swords") was read as "restyle it like that
  game's sword": a whole new track was built, and the slam, which was the complaint, was still on the right.
- **But it is keyed on the screen, not carried over from the body.** The camera never turns or leans with the torso,
  so the body's pose seen from the eye (rounds 2 and 3: the palm carried a share of its way, turned by a share of the
  twist, leaned with the chest) was two arm blocks, the grips and a pommel. `axeMotion`'s `VIEW_KEYS` are a second
  track on the same clock and beats (`TViewKey`: the right fist in view space, the haft's yaw, pitch and roll, how far
  the axe has slid out through the fists, and how the stretch up to it is eased). The same move, framed for the eye.

### How the track is built (BeACastleLord's sword's method: its `ToolSwingAnims`, and its Animations.md section 1)

- **The hands lead and the head follows**: every turn has hand travel under it. Channels run straight from key to
  key, never a slerp, each stretch on its own curve: a wind-up is thrown out and settles, a cut speeds up all the way
  to its blow (a square, not a cube: a cube over a tenth of a second lands half its way in the last frame), a
  follow-through carries past and slows, the way home is even by way of a gather off the line back, and settles.
- **A swing caught by the next starts from where the axe is** (the first stretch runs from the pose at the press), so
  a held trigger is one figure.
- **The working end is what the eye follows**, and an axe is not a sword: its blade is at the far end of a long haft.
  Held up in the view, the swings were two arm blocks and a pole, so the fists swing low, most of the way under the
  bottom edge, the haft rising out of it. Level or pointing down, a sweep's flat blades are a sliver, edge on, so the
  haft points up to its head (17 degrees at the blow) and the eye looks down ONTO them. The axe slides a stud out
  through the fists on a swing, its pommel out of the eye.
- **A sweep** winds behind the right shoulder (125 degrees off the aim, the hands out and back), crosses the aim on
  the blow at the slash's own height, and carries on to behind the left shoulder (126), held there for the sweep back.
  Thrown from rest, a sweep to the right goes over the top to its wind-up on the left (`VIEW_VIA`): straight across,
  the wind-up was itself a sweep through the view, the wrong way.
- **The slam** comes to the middle of the view and is hauled straight up it, the fists going up past the eye and out
  of the top of the view (the user: "raise more with the two hands over the player head, like a real hammer slam";
  the arms are a V across the view for that beat), tips back a beat (20 degrees past upright, as the body's) and falls
  straight down the middle onto the floor where the blow lands. On the eye's own line a fallen axe is its pommel's end
  and nothing else: what shows it is the fists well under the eye (3.2 studs), so the eye looks down along the haft
  to the head. Its blades are turned 25 degrees off the plane it falls in: dead in it, a head seen from behind is a
  line.

### The hold and how it was checked

- Its `HOLDS` entry: the right palm at rest 4 studs out low on the right (`Reach` 2.1; a posed copy is drawn at full
  size), the haft rising to the head over the right corner; the right shoulder out and under on the right, the left low
  on the left, `ArmLength` 7. `VIEW_REST` is that palm: change them together.
- Filmed in ror (`Assets/effects/axe/preview.sh fpidle`, `fp`, `fpslow`, `fpslowright`, `fpslam`, `fpslamslow`), its
  arms the controller's own blocks. A sheet of twelve frames misses a sweep whole (the blade is across the view in
  0.14 s): grab frames a twentieth of a second apart through the blow, and a held trigger at real speed.
- In a lobby playtest the real viewmodel's Handle was read off the camera every tenth of a second through a held
  trigger with the camera locked in first person (a probe setting `CameraMode`): it ran the sweeps and the slam with
  no error. Not seen on screen there.

## 21. A spell carried as a rifle (the Harpoon Gun, 2026-12-06)

The first `TGun.Spell` held in a gun hold (`Hold = "Rifle"`): its shots are its spell's (`WeaponService/Spells/Harpoon`,
`HarpoonController` draws them), but it is held, kicked and filmed as any rifle, so nothing here poses it.

- **WeaponController kicks a spell carried in a gun hold as a gun** (`GUN_HOLDS`: Rifle, Pistol, Heavy, Launcher, Cannon):
  the view's recoil, shake and punch, the body's and the copy's kick, gunSpin's heat; others' holders kick on `Shot`. A
  self-posed tool's spell still kicks only the view.
- **One harpoon out at a time**: WeaponController asks `SpellReady[spell]` before a shot (HarpoonController's: is the
  local player's last harpoon home, `harpoonFx.HomeAt`); the server refuses one sooner than `HarpoonCore.EARLY` before its
  own count of the same.
- **Its two pieces are posed off each shot** (`Client/Utils/harpoonAction`, the crossbow's way): the copy takes each
  one's place from `harpoonAction.Shift` (`IsHarpoon`, beside `IsCrossbow`), scaled to the copy, and hides the harpoon
  while the held one is out.
- **The line leaves the muzzle the player sees**: first person's copy's `Muzzle` while it is drawn
  (`ViewmodelController.GetMuzzle`), else the tool's; the flying copy starts at the copy's harpoon's size (the ratio of
  the two muzzles' distances from their Handles) and grows to its flight's over its first 6 studs.
- `tools/ree/guns.sh "Harpoon Gun"`: the right hand on the grip, the left under the tank, the barrel line down the
  harpoon's shaft, the muzzle under and right of the crosshair. Third person (`bodyposeall.sh`) shoulders it as the
  rifles, clear of the head. The back: `backGunFits` ratio 2.23.

## 22. A staff carried planted, its skull out at the right (the Skull Staff's "Skull", 2026-12-06)

The eleventh hold whose tool poses itself: `SkullStaffController` answers `Posers.Skull` from `skullStaffMotion`
(Animations.md 42), with a `Tip` at the fangs (`buildGunTool`), so no gun hold takes it.

- **First person is third person's motion laid on a rest of its own** (`skullStaffMotion.HeldFirstPerson`): the held
  frame's move off its rest, the same move in the view (torso space and the view share their axes), up and down at 0.55
  so the Death's Head's raise does not take the skull out of the top. A nine stud staff drawn at full size: the palm
  just under the bottom right of the view 5.4 studs out (the hold's Grip, `Reach` 2.5), the staff standing up out of it
  to the skull a third of the way to the right edge at the crosshair's height, its back to the eye with the charge on
  its spine in view. At 2.1 studs right and 4.8 out the skull stood over the crowd by the crosshair.
- **The Death's Head is drawn 6 studs further down its line from its holder's own first-person eye**
  (`skullFx`'s `CLOSE_AHEAD`): a 4.2 stud skull 2.5 studs from the eye filled the view.
- Seen in ror (`Assets/effects/skull/preview.sh fp`, `fphead`), a stand-in arm from the hold's shoulder, not from the
  real viewmodel.

## 23. A break-action pistol whose shell rides its barrel (the Flare Gun, 2026-12-06)

A gun-hold gun (Hold "Pistol", both hands on the bird's-head grip), its hold checked on a stand-in before it was built
(Models.md 56) and on the real model since (`tools/ree/guns.sh "Flare Gun"`: the barrel line through the bore, under
and right of the crosshair). Its `Tube`, `Shell` and `Lanyard` are posed by `flareAction` (Animations.md 43), so the copy
takes them off the held tool's (`IsFlare` pieces beside the crossbow's and the harpoon's: `flareAction.Shift`, its place
scaled to the copy) and hides the shell while the held one is hidden. First person sees the barrel drop and the breech
come up toward the eye, the spent case thrown up past the view (flareFx throws it off the copy's Handle at the copy's
size), and the next shell slide in.

## 24. A ray rifle (the Freeze Ray, 2026-12-07)

A gun-hold gun (Hold "Rifle": the right hand on the trigger grip, the left under the rail ahead of the glass), with
nothing of its own here: its `Barrel` (the emitter) and `Spin` (the lens) are gunAction's and gunSpin's pieces, which the
copy already moves. `tools/ree/guns.sh "Freeze Ray"`: the barrel line down the bore, the muzzle under and right of the
crosshair. Each shot charges first: its crystal sits in front of the muzzle drawn (first person's copy's, at 0.45 of
its size), and the ray starts there and follows it each frame from Terrain, never parented to the gun (`freezeFx`,
VFX.md 79); first person draws the ray at 0.55 of its width, its neck reaching 0.6 as far.


## 25. A launcher bigger than every other (the Shark Launcher's "Shark", 2026-12-07)

The Shark Launcher is 8.4 studs (Models.md section 66) and far wider at the back than its mouth, so it has a hold of its
own, `Shark`, carried as the Cannon in both views with its own numbers. Measured with
`Assets/models/GunSources/SharkLauncher/hold/check.sh` (`HOLD=Shark`) on a stand-in of its boxes:

- **Third person** (`BodyPoseController/Tune`'s `Shark`): Grip (2.3, 2.2, -1.6), Blade 80 degrees, and two fields
  a hold may now carry (`Types.THold`): `Tilt` 9 degrees, the tip carried up off the aim the way its shark leaves
  (SharkCore's `LAUNCH_DEG`; the user, 2026-12-07: "the sharks come a little below from where the shark in the gun
  is ... tilted the tip a little bit up"), applied in `Aim` with the kick's tip, and `HeadRoll` 30 degrees, the head
  leaned toward the left shoulder away from the launcher (`Motion`'s neck, coming in with the raise), as a shoulder
  launcher's gunner leans. Both hands on their grips (0.32), the arms slid 0.5 and 0.46. Measured against the round
  head (a cylinder 0.6 studs in radius, not the box `clear.py` prints): untilted, the cradle's rib was 0.21 into its
  side; tilted with the head upright, 0.38 (the arms cannot carry the gun further out); tilted with the head leaned,
  0.21 again, and the torso 0.01 (0.14 before). Before the tilt (Grip (2.1, 1.75, -1.3)), on the Cannon's numbers the
  bigger launcher's wall went 0.52 studs into the head's box.
- **First person** (`ViewmodelController`'s `Shark`): Scale 0.42, Grip (0.8, -1.14, -2.0), Cant (0.207, 0.04, 0): its
  resting 0.05 and the 9 degrees (0.157) of the tilt, a little lower so the fin stays under the crosshair. On the
  Cannon's numbers the cylinder and the ram's plate filled the bottom right and the dorsal fin stood at the crosshair;
  here the fin's top is under it and to its right, the shark's head and the channel in view, the cylinder cut by the
  corner. The focused numbers (FocusGrip (0.62, -1.1, -1.95), FocusCant (0.197, 0.02, 0)) are not measured.
- **Its pieces in first person** are sharkAction's (`IsShark`, its `Shift`: a black twin goes where its blue piece goes,
  each set's fade written the first frame whatever the copy was cloned with), and its charge windows take the held
  ones' Transparency (`Cells`: a gun's cells were never mirrored before, a posed tool's are its Mirrors).
- **`ViewmodelController.GetPiece(name)`**: the copy's mesh of a moving piece while first person is drawn (nil
  otherwise), so an effect that leaves it starts where and as big as the player sees it (sharkFx: `Shark`, or
  `SharkBlack` while the giant is in the channel, whichever `sharkAction.Shark` names). Played in the Lobby's range:
  the blue shark shown and the black hidden at rest, swapped for the giant after the 5th shot and back after the 6th,
  the copy's shark gone on each shot and up again; in third person the shark mesh sat exactly on its Weld (0.000
  studs), so a piece's CFrame is where it is drawn.

## 26. A rock floating over the open hand (the Boulder's "Rock", 2026-12-07)

A posed hold (`POSED_HOLDS`), the Fireball's shoulders and reach: `BoulderController`'s Poser gives the palm's Handle and
the hand point from `boulderMotion` (HeldFirstPerson, HandFirstPerson), and `buildGunTool` gives it a `Tip`. The tool's own
model is hidden; the rock is `boulderFx`'s, riding first person's copy of the Handle at 0.85 of its size, placed where the
view draws its spot over the hand (Animations.md 48), to the right of the crosshair at about its height. Round 5 (the user:
"the arm is too up / middle of the screen and the boulder is too tiny"): `FIRST_PERSON_SHIFT` (0.7, -1.0, -3.3) to (1.5, -1.9,
-2.6) and the rock 0.55 to 0.85 of its size. Not measured against the
other holds' corners; judged in ror's `fp` film only.
