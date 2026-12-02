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

`src/Global/Data/Guns/<Gun>.luau`, all shares of the BUILT gun's box (after `buildGunTool` scales and turns it):

| Field | Meaning |
| --- | --- |
| `Hold` | `Rifle`, `Pistol`, `Heavy` (handles on top, carried low) or `Launcher` (on the shoulder) |
| `Hands.Right`, `Hands.Left` | where each hand closes: X = share of the length from the BACK, Y = share of the height from the BOTTOM |
| `Barrel` | share of the height, from the bottom, where the barrel's axis runs |
| `LeftHandOn` | the moving piece the left hand holds and goes with (`"Pump"`, `"Break"`): Models.md section 20 |
| `Skins` | its other looks, each a model with its own `Hands`, `Barrel` and `Fx` (Models.md section 20): check each as a gun of its own, by its Tool's name |
| `IsFlipped` | the model's long axis points backwards (a model with a `Muzzle` attachment points at it and needs none) |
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
the run in lune from `eyeBookMotion`). `ViewmodelController.GetHandle()` is where the copy was drawn, for the effects.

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
- A hold is shared: after moving one, render every gun that uses it (`grep -l 'Hold = "Heavy"' src/Global/Data/Guns`).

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
it. It leaves the back while that same gun is held in hand (the range).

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

