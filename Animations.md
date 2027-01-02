# Animating in this project

> Sections 1-15 come from Ballarc (Last Wave) and keep only their lessons: the method, the engine facts and the
> measured numbers. Their Last Wave tools (`tools/bbanim/`, `animation/*.py`, `refs/*_anim/`, `HitPoses`) are in
> neither this repo nor `../Ballarc` any more, and the old game's pixel look does not apply here (stud-style maps,
> sleek UI). Sections 10 (the second one) and 16 on are this game's own.

Two things sit under all of it. **A swing is judged on where the working end is and how fast it is going there**,
and neither shows in a list of Euler angles: measure, do not squint. And **every number here was measured in this
engine on these rigs**; where one contradicts general advice, the measurement wins.

---

## 1. The shape of an attack

Every attack has the same five parts:

| | | |
|---|---|---|
| **dip** | ~5-8% | Down and BACK before anything goes up, elbows STRAIGHTENING. Without it a wind-up looks already in progress |
| **charge** | 30-45% | The haul. Continuous, slightly decelerating, never snapping to the top |
| **strain** | 12-18% | The pose stops travelling and SHAKES. The only near-still stretch a clip is allowed |
| **strike** | 6-10% | Accelerating the whole way, fastest frame ON contact |
| **recover** | 35-45% | Follow-through, a long even haul home to a gather, a short settle |

The charge-to-strike ratio is the character: on a brute, 0.30 studs a frame charging, 0.09 straining, 2.5 dropping
(eight to one, twenty-five to one from the tremble). That ratio is what "massive" means, not the pose or the length.

### Easing vocabulary, and it is short on purpose

- **`draw`** (`t^0.8`) for a charge. A cubic spends ~70% of its travel in its first third: a snap, then a freeze.
- **`outCubic`** to throw a limb out and settle it at the top of a short reach.
- **`inQuad`** for a fall (constant acceleration). `inCubic` over 0.1 s puts 43% of the travel in the last frame: a
  teleport, not a fast attack.
- **`linear`** for travel and for a follow-through (section 3).

### The strain is a tremor, not a hold

**A held key is a stop**: a pose unchanged for 0.1 s reads as the animation hanging. The beat a hold was meant to buy
comes from motion instead: a **COIL** (chest and head snap back while the arms stay up) or a **TREMOR** (11 Hz,
amplitude building across the window, released on the strike frame, each bone on its own phase). Measured: without
it the claw creeps at a constant 0.052-0.058 studs a frame; with it, 0.027-0.101. Author a tremor as a shake in code,
not as keys.

---

## 2. Sign conventions and the shoulder, which is where the real bugs are

### THE BRANCH BUG. Read this before aiming any limb.

A hanging arm aimed overhead has two Euler answers, `z = 180` (out to the side and over) and `x = -180` (up the
front). Same end pose, different paths, and nothing in the file tells them apart. Picked wrong, an overhead wind-up
plays as a T-pose that keeps going. Rules:

- Pick the branch that keeps **elevation on X** (the smaller `|z|`).
- **Never** pick the branch nearest the previous key: coming out of an overhead pose it keeps rotating the same way,
  over the shoulder instead of back down the front. The previous key resolves FULL TURNS only.
- Carry the branch forward so a track cannot flip where the two nearly tie.
- Settle which way a raise goes (+180 or -180) with an intermediate key pointing the arm **FORWARD**.

### A shoulder's actual range

Backward and up exclude each other: about **70 degrees behind with the arm hanging, 33 at shoulder height, 6
overhead**. Getting behind the head is the ELBOW's job. More than about 0.6 across the body is a shrug: yaw the chest.
**Check the PATH, not just the keys**: two legal poses can be joined by an illegal sweep. Sample ~11 points between
every pair of keys.

### An elbow inherits its hinge plane from the shoulder's roll

A shoulder rolling 30 degrees through a walk sends a third of the elbow bend sideways and a heavy shamble reads as a
mince. **Cancel the shoulder's y on the forearm** (sideways drift 2.3 -> 0.4 units). Keep the locomotion elbow small
(a reference walk: shoulder 75 degrees, elbow a 30-degree band round a 12-degree bend).

### Reading a rig's axes off the rig

Never assume which way a rig faces. Settle it from the mesh (the face carrying eyes and mouth, its outward normal)
and from how the game builds the body's CFrame. This game's enemy rigs face their own +Z (section 7, "An R6 Humanoid
clip onto the enemy rig").

---

## 3. Timing, measured

### Never let an `out` curve own a follow-through

Every `out` curve ends at zero velocity, so a follow-through on its own `out` beat stops mid-clip ("it stops mid
way"). Run it **`linear`**: the speed steps down three times (strike, follow, haul) and only the last tenth eases.

### A recovery has three beats

Weights `0.35 / 0.44 / 0.21`:

1. **follow-through**: the working end carries past the impact (a cut that stops where it lands is a poke);
2. **travel**, linear: an eased haul front-loads the distance and whips back (22 degrees of screen a frame against 8);
3. **settle**, eased, to a GATHER pose ~85% of the way home, off the straight line (limbs drawn in), so the return is
   not a rewind and does not stop dead ("robotic").

**A recovery is slower than the strike**, as a ratio of peak speeds: 62% still read as a snap, ~34% as a recovery.

### Protect peak speed

Smoothing a swing to remove its stall halves the peak and it stops reading as a blow (a C1 spline took peak tip
speed 204 -> 99: "they look really smooth, but it doesn't look good"). Fix stalls with POSE changes (a tighter
wind-up), not a different interpolator.

### The band a strike frame lives in

Claw ~31 units from the shoulder:

| studs/frame at peak | reads as |
|---|---|
| under ~1.0 | soft; the strike does not separate from the wind-up |
| **1.8 - 2.6** | fast and trackable, five or six frames of arc into contact |
| over ~3.0 | a jump cut |

Judge per frame, and check the frame distribution too (an `inCubic` peaking at 2.5 can land 43% on one frame).

---

## 4. Rigs without the joints you want

- **No pelvis**: the legs hang off the torso, so a chest fold swings the feet. Counter it on the legs, a few
  hundredths of a second BEHIND the torso and a little short of 1:1, so the stance drags and catches up.
- **No knee**: every unit of crouch is foot through the floor. Hold the sink to about a third of a stud; buy reach
  with the fold and the arm angle.
- **Feet through the floor is normal on these rigs** (shipped Walk 0.32 under, Death 0.66): measure against those.
- **A head jutting forward is most of the silhouette**: a fold the head goes along with hides the attack behind the
  face. Counter the head against the chest, and lift it a beat BEFORE the body rises.
- **A stance must not OPEN under a downward blow** (reads as slipping).

---

## 5. What the engine will and will not let you animate

- **`Root` is the renderer's on an enemy**: `EnemiesController` writes `Root.Transform` every frame for world
  placement. Weight shift goes on `Torso`.
- **A hit react is two things**: the POSE belongs in the clip; the DISPLACEMENT is code, along the real hit
  direction (a clip can only step the way it was authored, so a body shot in the back would step into the shot).
- **A fall is not a lean**: a lean can be yawed toward the blow, a fall cannot (a face-down fall yawed 90 degrees
  lands on its shoulder). Which way a death clip topples is read off the clip (the torso's last frame), never
  hand-coded: assuming it turned two of three species a half turn.
- **A code re-aim of a clip only touches the bones under a `Root` pose**: a KeyframeSequence with no Root channel
  replays as authored from every angle.
- **An attack's delay is also the window in which a hit cancels it**: a longer, more readable wind-up is a more
  interruptible one. Decide which you want. A species whose attacks land on different beats gives each its own
  `Delay` and `Cooldown` and sends the index, so the client plays the clip matching the beat.
- **A ranged body holds still for its whole throw** (wind-up and the rest of its clip): a body walking under a clip
  with planted feet is a statue sliding. It keeps its target through a throw it has begun, and never throws past its
  range (beyond, it throws at the ground at range on the line).
- **Blend targets**: a one-shot over locomotion ends at or near the pose the idle starts from. The switch is blended
  either way (section 17).

---

## 6. Working method

- **Author in code, bake at 60 fps, linear**: what the preview draws is what Roblox plays, and the code buys easing
  shapes no editor names. The code IS the authoring surface.
- **Emit a key at every authored time as well as on the frame grid** (0.62 s falls between frames and the peak is
  rounded off), and author a release ON a whole frame: the FBX export bakes whole frames.
- **Measure the fastest point on the WHOLE BODY, per frame, in studs, in 0.1 s windows.** Under **0.05 studs a
  frame across a window is a stop**; the top of a charge may sit near 0.07.
- **Look at it from where the player is**: front, side and a high three-quarter, and every frame of the strike as a
  flipbook (where a two-frame teleport shows).
- **Verify the file says what you think it says**: load it back and compare every key (serialization differs from
  the maths: a value in scientific notation came back as something else).
- **Steal structure from a reference and measure it**: pose its clip and trace where the hand goes (the dip, the
  drifting top, the coil, the long tail were invisible in its key list).
- **Read a published clip's beats in a playtest when its source is not in the repo**:
  `KeyframeSequenceProvider:GetKeyframeSequenceAsync(id)` gives each keyframe's time, its Poses and
  `Keyframe:GetMarkers()`; put a sound's plant on the beat read there.

---

## 7. Getting a rig and its clips into Roblox

The upload takes `Model` for the rig and `Animation` for each clip (the type IS accepted, whatever the public docs
list). Everything below was measured by uploading and reading it back, because none of it shows in the file. Today's
tools: `tools/rig/` (`to_fbx.py`, `export.py`, `upload.py`, `ClipCheck.luau`) and the bosses' `anim/` folders.

### Four conventions the round trip changes, and every one is silent

1. **A rigid PARENTED FBX is not a skinned one**: Roblox needs skin deformers to give back one MeshPart with `Bone`
   children. A rigid rig converts losslessly (each mesh one full-weight vertex group).
2. **Roblox ignores the FBX's `UnitScaleFactor`**: Blender writes centimetres, so export at `global_scale=0.01` or
   the rig arrives 100x too big. Resizing the MeshPart fixes only the mesh: Pose translations are absolute studs.
3. **The axis mapping that survives is `(x, y, z) -> (-x, z, y)`**, not `(x, -z, y)`, which faces the whole rig
   backwards and is perfectly self-consistent.
4. **The bone frame can arrive half-turned about Y**, so every channel plays with X and Z inverted (rotation and
   translation). Rolling the bones cannot fix it (the exporter discards roll): undo it in the data.

A throwaway clip isolating all six channels settles 3 and 4 in one upload. **The rest pose is right under every one
of these**, so a rig looks perfect in Studio and is wrong the moment it moves.

### An uploaded clip is a COPY of the exporter, and the two drift apart in silence

An exporter fix made after a set was uploaded left six wrong clips looking fine (the fault scales with how far a
bone travels) and one got reported. So:

- **Touching the exporter invalidates every clip already uploaded, of every species**: re-export and re-upload the
  set. The only trace is the asset's `revisionCreateTime` (Open Cloud `GET /assets/v1/assets/<id>`) older than the
  exporter's last change.
- **Only the upload settles a sign**: comparing Blender against the source passes a wrong half turn both ways. Fetch
  the live asset (`GetKeyframeSequenceAsync`) and compare a bone that TRANSLATES a long way.
- A rig built by our exporter rests at identity, so a Pose compares against the source directly; an imported rig
  does not (conjugate by its rest first).

### Animating an enemy in Blender

The file animated is the file exported: one armature, one skinned body with a full-weight vertex group per bone,
pose bones in XYZ Euler, 60 fps, `Root` locked (the renderer owns it). Check Blender's pose against the source by
forward kinematics before trusting it (0.00000 studs when the axis conversion is right, 8.1 off when it is not).

### What the user will ask for anyway: get it right the first time

Check a new enemy against all of these BEFORE showing it:

- **A named reference is measured, not remembered** ("like the charger of l4d2"): measure its clips (section 12) and
  retarget by direction. The user wanted the SHOULDER leading a charge, not a raised hand.
- **Moves lead with the body**: an arm held out reads as a hand raised; a small arm motion at speed reads as shaking.
- **Keep the reference's timing**: cadence decides walk against run. For a faster body change the stride, never the
  cadence (a squeezed cycle read as scurrying).
- **A menacing stance**: straight legs splayed a little OUT, feet wider than the hips, a crouch on bent knees.
  Knock-knees read goofy. A crouch needs knees AND ankles.
- **Size by role**, in the generator before painting (Models.md section 7), and multiply every stud distance in the
  clips by the same factor.
- **Chase speeds against the player's RUN, and prove the catch in numbers**: (speed - run speed) x run time + reach
  against the range.
- **Every ending carries its momentum**: a run that runs out skids (the server bleeds the speed off over ~0.5 s,
  still hitting; the clip braces, slides, lurches as the feet catch). A hit is the one ending that stops dead.
- **Every number in the data that comes from a pose is measured off that pose**, and again when the clip or the body
  changes (reach, where the fist lands).

### An enemy animated in Blender, start to finish (the Spitter, 2026-09-26)

**Authoring** (in the user's open Blender, over the MCP):

- **Clips are functions of time, baked one key per frame, LINEAR, pose bones only, fake user on**; key times on whole
  frames.
- **Blender 5 keeps an action's curves in layers**: `action.fcurves` is empty. Read them through
  `bpy_extras.anim_utils.action_get_channelbag_for_slot(action, action.slots[0]).fcurves`, set
  `animation_data.action_slot` when swapping actions, evaluate poses off the curves or your own FK rather than
  `frame_set` on the user's scene, and put the rig's action back after.
- **Search a pose numerically when a number decides it** (a release angle from a grid of a few hundred poses a second
  through FK; hand-tuning had it at 108 degrees, straight up).
- **Solve the stance legs, never key them**: a planted foot rolls heel then toe on its foot box's real corners and
  holds its ground point (0.0000 slide); the torso height is the lowest any planted leg allows, sinking at a capped
  rate. On a rigid foot a stride set further BACK than forward (19 at strike, 26 at toe-off) balances heel and toe.
- **Secondary motion is damped springs on each child's parent pitch** (2.4-5 Hz, zeta 0.2-0.7), trailing 2-4 frames,
  tapered to zero over the last 10-14 frames so a one-shot lands on rest.
- **A strain tremor**: 11 Hz plus an off-ratio 1.37x component, each bone its own phase, enveloped `u^grow`, released
  on the strike frame.
- **A part hung off the head but sitting in the jaw** (a throat sac) swings with the jaw (85% of its angle), or it
  fills the open mouth like a ball.
- **On a body with its hunch baked in, pitching the torso past ~10 degrees buries the head**: drive the chest FORWARD
  and whip the head up relative to it.
- **A throw moves the release point ALONG the projectile's launch.** A mouth dropping through the release while the
  glob leaves 40-60 degrees up reads as two things. Gather LOW, heave the chest forward while the head comes up (mouth
  leaving at +43 and +50); a head still whipping up on the release throws the mouth up and BACK, so it arrives early;
  pitching the chest forward drives the mouth DOWN. Measure the mouth's velocity INTO the release frame and put the
  data's mouth point on that frame; the server throws at THAT angle at every distance.
- **A slow gather is a body loading up, not a pose held** (two gulps in a 0.9 s wind-up; 0.617 s read too fast).
- **A step into a throw on legs with no knee**: the stepping leg stops holding the body up in the air, and the foot
  moves LATE (`inQuad`) so it never leads the hip (1.5 studs at most).
- **A charged attack reads at range from its silhouette** (arms flaring into a wide A, the mouth growing a second).
- **A one-shot ending in a slump** keeps the recover moving (a plain settle went under 0.05 a frame for 0.2 s).
- **A death that topples about the toes** falls clearly forward. Face down, "forward" is the floor: trail the arms
  BACK along the flanks, or swing them OUT to sprawl; search the arm angles that lie on the floor rather than prop it.
- **A one-shot is built on the Idle's first frame, not on zero.**

**Legs with no knee, on a runner**: a rigid sole rolling onto a long toe lifts the hip, so hand the height across
double support (smoothstep from the trailing leg's need to the leading one's) and cap how fast the torso may sink
(0.016 a frame, swept backwards so it starts down ahead of the strike). Stance targets are relative to where the hips
actually are (a run pitched 16 degrees carries them back 0.2). A flight phase with no knee buries the swinging toe:
sweep duty, stride and swing ease together.

**The Charger's knees** (after the user found straight, knock-kneed legs goofy):

- **A knee needs an ankle**: with the foot fixed to the shin, any bent knee tips the sole. Add both or neither.
- **Solve from where the foot is**: place the sole (toe up at heel strike, flat, heel up onto the toe), which fixes
  the ankle; thigh and shin reach it with the knee bent FORWARD in one plane. Bend between 8 degrees (a full stretch
  pops) and 145 (a folded shin buries its top in the thigh).
- **Hinge the knee about the body's side axis, never "toward forward"** (forward lies along a leg kicked up behind,
  and the thigh flipped 2 studs in a frame: found by the fastest-vertex-per-bone read).
- **The height is designed** (a crouch, a bounce twice a cycle); cancel what the torso's rotation does to the hips.
- **Never plant a frame already planted** (the crouch goes on twice).
- **Crossfade legs by ankle position, not joint angles** (Euler blending swung a foot 0.25 through the floor).
- **Proportions cap the lift**: a short thigh barely raises the knee, so a charge's lift comes from the heel kicking
  up behind. **The shin ends above the ankle**, or its corner digs in.
- **A retargeted loop shorter than its source has a seam**: crossfade the source's first cycle into the one before
  your start across the loop.
- **A clip for a bigger body is the same clip times its size**: every stud distance through one `SIZE` read off the
  rig; speeds are the game's and stay.

**A charge that runs out skids**: a planted foot moves with the body, so a planted foot IS the skid (front leg
locked out on its heel, back one dragged on its toe, body thrown back and juddering at 13 Hz, then the lurch as the
feet catch). A fast gait gets a short stance and a long flight, with the walk's sink-rate limit.

**Checking**, before the user sees anything:

- **Measure** the fastest vertex per 0.1 s (section 6), the planted foot's slide against the ground speed, depth under
  the floor, and for an attack the release frame's speed, the recover's peak as a fraction of it (0.28-0.34) and the
  release point's position.
- **Render from a COPY of the file** (`save_as_mainfile(copy=True)`, then `blender -b copy.blend --python
  render.py`), never the user's scene: orthographic front, side and high three-quarter sheets, the release as a
  flipbook, and a close three-quarter (where a buried head showed and the side view hid it).
- **Never run a headless rebuild or a `reset=True` builder inside the live Blender**: it resets to a factory scene
  and unloads the MCP add-on, and the session is gone until the user reopens and reconnects.
- **A clip script imports its libraries once per Blender session**: pop them from `sys.modules` before each `runpy`,
  or an edit is silently not used.
- **A clip built in the live session is kept by saving the live file**, after checking `bpy.data.is_dirty` was
  False before starting (a new action with a fake user does not mark the file dirty).
- A headless render printing "BlenderMCP server stopped / addon unregistered" is the headless copy of the add-on.
- **Name a copy exactly like the file**: exports are named after the `.blend`.
- **Verify the FBX against the `.blend` by the SKINNED MESH**, frame by frame (FBX frame `f` is source `f - 1`),
  vertices by index, the import times 100 (its `global_scale`). Two traps that report a clean file as broken: the FBX
  importer CONNECTS `Torso` to `Root` (a connected bone ignores its location: disconnect every edit bone), and
  sampling several actions from one open file leaks state (reopen per clip).
- **Read the upload back** (above). Roblox spaces an N-frame clip's keys at `length/(N-1)`, so they arrive slightly
  apart from the FBX's frames: the "one frame later" below.

### After the import, before it works

- **Cancel the Root bone's x and z in the MeshPart's CFrame**: the renderer writes a world CFrame into
  `Root.Transform`, so any leftover offset is a permanent gap between where a body is and where it is drawn.
- **Clear the MeshPart's `PivotOffset`** (the importer leaves it turned 90 degrees about X): `GetExtentsSize()` is
  taken in the pivot's frame, so Y and Z swap and a ground lift off `Size.Y / 2` sinks every body. Identity is the
  house convention.
- **Rebuild the wrapper Model** (the imported one carries a `WorldPivot` that cannot be cleared); set `PrimaryPart`,
  `Anchored`, `CanCollide = false`, `CanTouch = false`.
- **Verify the rig PLAYS it right**, a separate question from the asset data: each track's `Length` against the
  source, then one stepped with `AdjustSpeed(0)` and `TimePosition`, a known vertex against your FK.

### An R6 Humanoid clip onto the enemy rig (the old Game place's clips, 2026-11-20)

`tools/lune/retarget_r6.luau` turns a Motor6D KeyframeSequence into one on the rig's bones. A Pose holds its Motor6D's
`Transform` in the joint's frame (C0's rotation), so the bone takes `J * R * J^-1`.

- **The rig is R6 turned half round**: it faces its own +Z with `ArmLeft` at +X; R6 faces -Z with its left arm at -X.
  Without the turn in `J` every clip plays mirrored (the first upload swung the attack's arm backwards). The rest
  pose is right either way, so only a moving check shows it.
- **Check it in ree against the original** (`tools/rig/ClipCheck.luau`, command in its header): every frame prints
  the largest angle between an R6 part and its bone (0.0 when right, 179 unturned). ree simulates no physics, so the
  harness poses the R6 parts from each Motor6D's `Transform` itself.
- **Rotations only**, because the set plays on every body size (a clip whose life is a translation loses it). An
  attack is retimed so its blow lands at `ATTACK_CLIP_IMPACT`.

### The one thing that stays slightly off

Roblox plays a clip about **one frame later** than the source (16 ms): below perception and inside the damage
packet's jitter, so it is left alone. It is why a check at a strike's fastest frame reads ~0.9 studs out.

---

## 8. First-person guns authored in Blockbench (the RevolverNew)

A viewmodel gun whose clips were drawn in Blockbench. Most of this is invisible in Blockbench and only shows in game.
This game's guns are held by code (Viewmodel.md); these are the lessons that carry.

### The pipeline, and which file is the source

- **The `.bbmodel` is the source** (rig, meshes, clips); everything else is generated from it and never hand-edited.
  A converter that decodes every bezier key back to a named easing and **fails on one it cannot name** catches a key
  rewritten without its handles.
- **A draw keyed off the BODY** (keyposes on the right hip, taken into the eye's space) lands on the hip in third
  person and under the lens in first, from one clip. A long gun cannot swing down through the bottom at the hip:
  pull it forward along its line and flip it up and over.
- **To see what the GAME plays, replay the game's own pose code offline** and bake both views into Blender beside the
  authored file; it agreed to 0.00001 studs except where the game really differs.

### Spaces, measured

- **Blockbench's Generic format**: `world = parent . T(origin - parentOrigin + pos) . Rz.Ry.Rx`; Blender's `XYZ`
  euler is the same product. **Blockbench 5.0.5's own preview** moved a group toward -X for a +X position key
  (2026-12-01, Models.md section 23): read a group's `mesh.position` after `Timeline.setTime(t);
  Animator.preview()` before trusting a sign, and say which Blockbench it was read in.
- **Measure framing, do not eyeball it**: project the muzzle, hammer, grip and cylinder through the camera and keep
  them roughly inside 0.2-0.85 of the screen. Camera: 90 degrees VERTICAL field of view.

### What the player actually sees

- **The editor's arms are not the game's**: the game draws its own fixed box arm from hand to shoulder, so a pose
  that reads because a long arm runs off screen shows a stub in game.
- **An arm laid from the shoulder ignores the wrist**: tip the gun and it swivels in a frozen fist. Lay the GUN arm
  at the idle and carry it with the hand bone; the off arm stays shoulder-laid.
- **Put the hand IN FRONT of the grip** (at the trigger guard), so the arm box swallows the grip like a fist.
- **To make a new gun feel like an old one, copy its GRIP POINT, hand offset and shoulders**, not where its muzzle
  lands on screen (that reads as a smaller gun held further out).
- **A rest-pose cant is undone with a roll on the mount about the hand, never in the keys.**

### Clips, and the player's taste on them

- **Idle is ONE still frame** when code already breathes the viewmodel.
- **The gun's kick lives in the Fire clip** when there is one; the camera kick stays code.
- **Keep the gun upright; move the HAND.** A big wrist tilt reads as the gun balanced on the arm's end.
- **A slam that closes something**: gather one way top leading, swing back through the close straight into the idle.
- **Inspects are motion, not particles** ("effects" meant flair), taken with patience: each side held about a
  second, the roll limited to ~120 degrees and done TOP FIRST.
- **Author wrist poses as wrist poses** (yaw about the camera's up, pitch across the wrist, roll about the forearm),
  then convert. Key a big roll every ~60 degrees, all one way, or it takes the short way round.
- **Copy another gun's clip about its GRIP** (`CF0^-1 . CF(t)`), applied to the new grip.

### Things that leave the gun

- **They leave along the chamber axis until clear**, then fall, and **keep their momentum**: exit speed carried on
  with drag, gravity from the same instant (`p = exit + v0 (1 - e^-k.t) / k - 1/2 g t^2`), keyed every 1/30 s. A fall
  from rest reads as hitting something; a rise after leaving reads as being punched back up.
- **Re-aim thrown things in CAMERA space after any change to the hand's motion.**
- **Anything that docks is solved per frame in the frame of what it docks INTO**, not interpolated between hand keys;
  solving a child needs the parent's FINAL motion loaded.

### What the engine does to it

- **A Motor6D that RESTS at exactly 180 degrees jitters in random directions** (float noise flips +180/-180). Rest at
  178. Moving through 180 is fine. Blender cannot show it.
- **A part that moves on its own needs its own part and joint** (a mesh of six rounds had to be split). An upload can
  arrive yawed 180 against the original: compare which end carries which UVs.
- **A turn kept between clips is a turn about the moving part's own axis** (a cylinder's), applied to every joint
  under it.
- **A bezier key rewritten keeps its old handles**: re-encode the easing of every segment touched.

### Checking it in the running game

The game is read as numbers: a throwaway probe logs each part's CFrame relative to the gun at fixed steps for the whole
clip (it starts a network hop after the trigger). To tell bad data from a runtime fault, replay the pose offline: smooth
offline and jittering in game is the engine (the 180 case).

---

## 9. A held tool driven by baked clips (the pack)

A held tool whose hands are animation, not a mount and two fixed grips (six rounds with the player).

### What a clip is, and why it is not a rig

A held tool is one welded model the viewmodel re-frames onto the camera, with fixed-length box arms laid from the
shoulders to the hands. So a clip is five things a frame: **the model in CAMERA space, a moving part's angle, the
camera's pitch, and both hands in camera space.** **Its first and last frames ARE the tool's resting hold, number for
number**, so the idle needs no seam.

- **Author in AIM space, bake in camera space**: the bake takes the tilt out, so the game does one multiply.
- **Hands are weights between holds** (on a grip, on the lid, or free); a hand moving between holds lifts on an arc.
- **Start the clip's clock on the first frame it is DRAWN** (a model still replicating spends its equip unseen).
- **Left-handed variants are the right ones MIRRORED by the script**, never authored twice.
- **Check every seam in numbers** (each ends exactly where the next begins: 0.0).
- **The tool is usable the moment it comes out**: a press CUTS into the equip, blending from the pose on screen on
  `1 - (1 - u)^2`, **timed by the distance** so the blend's peak is the clip's own (a fixed 0.22 s cut threw it at
  0.53 studs a frame against 0.31).

### Smoothness: what "snappy" and "robotic" were, measured

- **A snap was a hand going between holds in eight frames** (1.15 studs a frame; fixed, 0.108). Flag any weight that
  changes in under 0.28 s; strikes (a flick, a yank) may run 0.2-0.27.
- **The default curve: Catmull-Rom in TIME, held MONOTONE (Fritsch-Carlson).** Plain Catmull-Rom overshoots (a yaw
  keyed at 58 ran to 66.6 and swung back: "a shake"); monotone never passes a key.
- **A hand letting go starts free from EXACTLY where its hold had it** (read off the evaluator, never typed).
- **A lid resting SHUT can only bounce, never ring** (a ring swings below its rest, into the body).
- The player's taste: the hand that opens the lid HOLDS it the whole time and closes it; no push-back before a close;
  no press at its end.

### The box arms decide a lot

A hand about 2.5 studs or more from its shoulder puts the arm's near end at the camera, filling a third of the screen.
Measure where a hand lands on screen before keying it, and sweep candidate holds in the script's own projection (the
obvious fix measured worse).

### The camera's pitch is held, never laid on

A pitch written onto `Camera.CFrame` is read back as aim by the PlayerModule and stays there. So a clip's pitch plays
only while the view is HELD by the camera controller, and only where it matters.

- **Release such a hold in Heartbeat, never inside the viewmodel's PreRender** (released after the camera was placed,
  that frame drew the arms against a camera that moved under them).
- **While a hold owns the camera, the aiming mouse delta reads zero**: do not drive look sway off it then.

### Engine facts this cost

- **A weak-keyed table of Instances can lose its entries while the Instances live** (a cached rest offset vanished
  mid-open and the lid came home half a stud out). Hold a plain reference.
- **A hinged part turns about its HINGE**: `C0 = T(hinge) * R * T(rest - hinge)`, written only when the angle changes.

### What everyone else sees: the same moves on his body

Every first-person clip has a third-person twin of the same name and length, relayed to everyone as its index in the
clip list. It is not a Roblox Animation but the body's pose baked (lean and look on the Root's and Neck's rest, the
item in torso space, each upper arm through the shoulder's Transform), moving like R6 (section 10). **Author in body
space**, so a leaning chest brings the shoulders to the item. **He goes down WITH the push** (a head that bows after
the thing is open reads as not quite human). The item is worn when not in his hands, and the equip starts where it
hangs. A part every viewer writes (the lid) is written by our own body too, for the over-the-shoulder view, and in
first person EVERY frame (a skip-if-unchanged let the other writer's angle stand).

### Doing the next one: a third-person twin for a held item's clips

1. **Author it beside the first-person clips, one evaluator, same names and lengths.**
2. **Judge it on the R6 body** from where another player stands, never through the first-person lens.
3. **Check it in numbers before looking**: arms off their shoulders, the item's depth into the body, **head clearance
   sampled through a moving part's whole thickness** (a check of one face missed a lid going into the forehead), the
   gaze against what is looked into, **aimed from the EYES** (from the neck it missed a near target by 40 degrees) and
   timed WITH the action.
4. **When the numbers fight each other, sweep, do not nudge**: a grid over one clip's keys filtered on every check at
   once found in seconds what four rounds of hand-tuning did not, and showed what could not be had at all.

### Blender facts this cost

- **A second scene does not animate in the background**: `frame_set` on a scene that is not the window's evaluates
  nothing, and `blender -b` has no window. Render it headless from a copy with the other scenes deleted.
- **Objects loaded from another .blend have no `matrix_world`** until linked with their armature and the view layer
  updated, and arrive RENAMED (`.001`) where a name is taken: map by the names asked for.
- **An armature's `matrix_world` set before it is in a view layer does not stick; set `matrix_basis`.**
- **A builder that deletes and rebuilds scenes is never run (or saved) while the player is judging a preview in that
  session.** A file rebuilt headless is not what an open session shows.

---

## 10. Third-person clips on the R6 body

Every player wears the same R6-shaped body, so a third-person clip is posed like R6: **nothing bends inside a block.**
The first one took five rounds, two of them spent undoing work the player had not asked for.

### How to work with the player on it

1. **Preview in Blender first, change nothing else**: a SEPARATE scene (a full copy, its own actions under a new
   prefix) in the player's open session. Do not touch the repo, the game or the existing scene, and do not save.
2. **Iterate on the preview only**, one ask at a time, applied to EVERY clip ("check if this happens in other actions
   too" was meant every time). Measure the thing pointed at over all clips and quote the numbers back.
3. **"Add them to the game" means THE PREVIEW, AS IT IS**: move its maths into the repo (same constants, same order)
   and prove it key by key against the preview's actions. Never re-derive the pose from the game's own systems, and
   never rebuild the preview from the game (done once: it looked different and deleted the approved scene).
4. **Leave the player's Blender alone while porting.**

### The R6 rules the player chose (all measured on the pack, `packclips.py` R6 BODY)

- **The torso is one block**, leaned about the lower torso's centre. No waist bend.
- **The legs stay standing**: each hip turned back by the lean, so the gap opens at the hips. No knee.
- **An arm is one straight block** and may leave its shoulder ("you don't have to be strict on having them exactly
  unified on the shoulders"). Aimed from the shoulder at the hand's target, then corrected:
  - slid along its line toward the target, at most 0.3 back into the shoulder;
  - **forward**: an arm held forward put its back end out through his back, so it moves up to 0.5 out in front,
    scaled by how far forward it points, AFTER the slide, less the more the target already pulled it off ("almost
    detached");
  - **not flared**: it turns toward only half the sideways offset, so the arms stay near parallel;
  - **not too high**: a forward arm is lowered 0.2.
- **The item follows the hands** (the holding hands' shift averaged), or it ends up on the forearms.

### What the game does with it (`PackHoldClient`)

- **Bake the pose, not targets**: nothing is aimed or solved in game, so it cannot drift from Blender.
- **Arms through the shoulder's `Transform`**: `Transform = C0^-1 * upperArm * C1`, elbow and wrist identity, written
  EVERY frame (the Animator puts its pose back each frame), worked out only when the pose moves.
- **The lean on the Root's REST** about the lower torso's centre (`rest * T(-rootAt) * lean * T(rootAt)`), hips
  `lean^-1 * hipRest`; put all three back when the item leaves the hands.
- **Left-handed clips are mirrors** (x -> -x, a turn's y and z negated, arms swapped); check the mirror is exact.

### The R6 body's numbers (read off `ReplicatedStorage.Models.R6Body` in edit mode)

That body was an R6 shape on an R15 rig. This game's players are true R6: read the numbers off a live R6 character
(section 10, the players' body, and section 20).

### Tools this cost

- **Render to compare from where the player looks**: `render.opengl(view_context=True)` through a camera moved to the
  side, front and behind, tiled with `magick montage`. The player's screenshots are side and back views.
- **A generated table of long rows** is wrapped in `-- stylua: ignore start` / `end`, or StyLua puts every number on
  its own line (12,387 lines against 486).

---

## 11. A melee weapon's baked clips (the Sword)

- **Third person is derived from first person**: a body clip is the first-person move laid on the body's hold, only
  the chest, head and free hand keyed per clip (section 10's rules). The player's asks: two hands as in first person,
  placed like the game's own hold, a pierce that goes forward point first (the chest must not carry it), and a parry
  that is one simple fast stroke from the bottom to the top (a guard that stopped, got knocked back and shoved out was
  rejected).
- **A swing thrown at another speed is stretched onto its clip a part at a time**: a baked `Strike` marker maps the
  strike onto the strike and the recover onto the rest.
- **The draw starts where the weapon hung**, its first frame taken from the worn spot in body space, blended in
  rather than snapped.
- **Anything the player does cuts a clip**, handing its pose to the attack.

---

## 12. A structure's clips (the Nest)

A structure is not a body, and most of sections 1-6 assume one. What changed:

- **Author in the user's LIVE Blender session**; if it holds unsaved work on another file, ask them to save or switch
  rather than building headless into a new file (they did not want that).
- **A mesh with culled faces (Models.md section 7) has holes by design: check every frame for them** (sample each
  culled face and assert it stays inside another posed box, or no higher than it rests for a ground face). What that
  makes a rule: a body lying on the ground NEVER RISES above rest, and a lean needs a sink under it,
  `sink = r * sin(lean)` for the footprint's reach `r`.
- **A mouth that is one bone cannot open**: give it a jaw before any clip is keyed. Ask before re-rigging.
- **A gape tips the maw UP-forward** (pitching it forward brought the upper lip down over the opening: a slot, not a
  mouth).
- **A mound's charge needs a limb with reach** (the body alone sat at 0.02-0.04 studs a frame); keep the strike off
  `inCubic` over six frames (40% of the jaw's travel in one frame); `inQuad` over eight peaks at 0.28.
- **A structure's hit carries no displacement**, its death caves in rather than topples, and it is never turned
  toward the blow (the corpse turn spins debris and all). Anything left on Root when the body sinks floats.
- **Crawl as stick-slip over a constant slide**: the server moves Root at a flat speed and the clip surges the body
  ahead and lets it lag, so the mass swings 3.1 to 8.0 studs/s over a constant 4.5. The clip's speed constant must
  match the data's. The client plays the walk track whenever a body moved between packets, so a moving structure
  needs nothing else.
- **Whatever a structure brings out looks where it looks**: a newborn's yaw is held through its hold time and seeded
  on the client, since every server tick recomputes a walker's yaw toward its target.
- **Work a placement rule out in code first** (a neighbour rule that failed every tile a round wall clips at a corner
  sent bodies 80-110 studs deep).

---

## 12. Measured against Left 4 Dead 2's infected

L4D2's infected were measured bone by bone for study only (never shipped). H is the body's head height as it walks.

**Locomotion**
- Cadence decides walk against run; speed comes from the stride. Walk: a step every 0.48 s, stride 1.1-1.5 H, feet
  down 0.47-0.58 of the cycle. Run: a step every 0.26 s, stride 2.1-2.5 H, feet down 0.28-0.33 (a flight phase). A
  charge keeps the run's cadence, doubles the stride and leans about 28 degrees further.
- A straight leg swings about ±29 degrees walking and ±30 running. The body bounces 5-8% H twice a cycle, lowest about
  0.3 of a step after the foot lands (a brute's run 17%).
- Shoulders twist ±13 degrees walking and ±21 running, the right shoulder ahead as the left foot lands; arms swing
  ±19 / ±42 against the legs. A heavy arm is carried still. Heads nod 1.6x the torso, except a brute's, which is
  locked (that is what reads as heavy).

**Attacks**
- The fastest hand at about 41% of the clip; the strike about 0.23 s, the recover about three times that. The damage
  frame is one frame after the fastest.
- The wind-up is a cocked pose reached fast and held 1-3 frames: shoulders turned 20-90 degrees away, the hand behind
  the pelvis. Whole-body blows wind up for 0.57-0.87 s.
- The chain runs hips, chest, then arm, compressed: hips peak about 67 ms before the hand, chest 50 ms. The shoulder
  line turns about 66 degrees into the blow.
- Ranged attacks release on a HEAD move, not a hand (a head whip riding a torso lunge after a 0.13 s rear-back), and
  the body keeps folding after the release.

**Hit reactions, deaths, idles**
- A flinch: the head snaps back first (24 degrees at 0.17 s), the torso follows (28 at 0.30 s), home by 0.67 s, feet
  never step. A heavy body leads with the torso.
- Specials have no death clips (ragdolls); commons hand off mid-fall, so we author the rest of the fall.
- Fighters breathe every 1.1-1.5 s, heavy bodies every 2.7-4.6 s, 7-13 degrees of torso pitch on a hunched body.

**What does not carry over to rigs with no knees, pelvis or elbows**
- No knees: no foot lift or heel kick; clearance comes from the bounce and the flight phase. With knees (their
  Charger): 22-49 degrees bent standing, 12-70 walking, 0-134 charging.
- No pelvis: torso roll lifts one hip and drops the other. Keep torso yaw within about ±8 degrees and roll within ±5 on
  anything with feet down, and put the rest into the arms and head.
- No elbows: hand speed is angular speed times arm length (8 H/s is about 1100 degrees/s for an arm 0.4 H long), so
  reach comes from starting the arm further back.
- Their lean and twist are offsets from their own hunch: retarget by DIRECTION (lean absolute, twist and roll as the
  change from their walk, arms as absolute segment directions).

---

## 13. A boss's clips (the Bloater)

- **Two lives, one rig, and the ground is Root's plane in both** (hanging, then crashed and crawling): the game picks
  idle, walk, attack and hit clips by phase, or a hanging clip played on a crashed body lifts it back into the air.
- **Check a body can do the move with its proportions before authoring it** (arms too short to crawl upright: it
  crawls on its face).
- **A hanging body turns about what it hangs from**, so a sway swings the feet; its own moves (a retch, a hit) turn
  about its middle.
- **A body lying on its gut has its height solved every frame** (lowest vertex on the floor), not keyed.
- **A planted hand is an IK target**, and three angles for one point have more than one answer: steer a hand in the
  air by ANGLE onto the rest's own branch before the IK takes it. Hands moving between holds go by target along an
  arc above the floor (blending angles put a fist 1.1 under it).
- **A throw from a face-down body lets go of the ground**: rear the front up, hands torn up, and throw on the slam
  down (throwing UP while the face looks down was caught by the user).
- **A throw is judged by where the mouth FACES and where it MOVES on the release, and the ball leaves between them**
  (a mouth facing 76 degrees down threw through its own gut).
- **Data off the poses** (release frames, mouth points, landing frames, crawl speed) is read off the clip and written
  into the data, and the clip's speed constant matches the data's.
- **Death plays on the ground only**; a body that ends face down skips the corpse turn toward the blow.
- **Something hung on a body's bones** is placed by composing each joint's Transform by hand when the renderer wrote
  Root that frame (`TransformedWorldCFrame` lagged a frame and things trailed the body).

---

## 14. A body carrying something in both hands (the Shield)

- **The hands are on the arm bones and the held thing on its own, so nothing holds them together**: author the THING
  (in the torso's frame) and SOLVE the arms onto its grips every frame. Two locked arms can only carry it on a circle
  about the shoulders' line, plus a small tip for the wrists; anything else slides the arm along its line. Measured
  0.0000 off the grips.
- **A long toe caps the walk's double support**: read both legs' needs across a cycle before choosing a duty (0.6
  landed a heel in the air; 0.52 did not).
- **A swinging foot's clearance without a knee**: slide the leg up into the pelvis at mid-swing.
- **Face down, a jutting head props the body up**: turn the head UP off the ground as it lands, sprawl the arms OUT,
  drop the legs toward the floor.
- **Use the held thing as what it is, or the move reads as someone else's** (a door rocked behind read as the
  Spitter's throw: "nothing to do with a door"): heaved up over the head on straight arms, the wrists standing it
  upright, cocked back, chopped down flat onto the target, driven on into the ground where the thud is. The chest
  leads by two frames.
- **Get a helper's sign from the rig before writing a clip on it** (a documented-backwards pitch tipped the door into
  his face).
- **Knocked open is a gate, not a shove**: a parry that snapped the door straight back put it through his chest (a
  crossing test caught 35 frames). It swings out on the fists and rolls, then sags with its top tipped away.
- **Twist is the joint a culled-face guard may not cover**: keep yaw small over planted legs, or widen the guard.
- **A state that lasts as long as the game says is three clips, not one**: start, loop, stop, each seam exact (0.00000)
  and the loop's motion on its own clock, faded in and out over the seams. **Preload clips that hand on** (an unfetched
  clip reports itself playing while it downloads; Start held 1.2 s).
- **A body that only acts the way it faces walks an arc toward its target** at its turn rate and full pace; it stood
  still to turn at a right angle when slowed by how far it had to turn, and the user wanted it turning as it walks.
- **The damage lands after the blow is SEEN to land** ("the sword doesn't do the damage just when it starts doing the
  swing"). Three things put the picture behind the number: the client starts the clip a network hop late, the server
  lands blows on its 0.1 s tick (a delay of 1.0 hit at 1.1-1.12, measured), and an unfetched clip starts late (every
  clip a blow is timed by is fetched when its template is built). Set a delay so that, with the tick's ~0.12 s added,
  the blow lands on the frames where it is seen to connect.
- **A parry that opens a body leaves time to use the opening** (1 s closed before a blow could land; 2.5 s worked).

---

## 15. A floating weapon's motion in code (the Shovel and the Revolver, 2026-11-11, unjudged)

The bar, from the Yo-Yo's rework: every path blends, nothing snaps, every beat has its own move. Motion written as code
(a pure function of the wielder's clock, sampled by the game and by a bench alike), never `task.spawn` loops.

### A blow the server has already landed

With no wind-up to show, the recovery carries all the weight. Four beats:

- **Slam**, `inQuad`, ending on the frame the effect draws the blow (a slam before or after the dust reads as a miss).
- **Bite**: held in the ground with a 22 Hz tremor fading out (a stuck blade that does not shake reads as hanging).
- **Pry**: `linear` from the bite to a pose PAST rest.
- **Settle**: `(1 - u)^2 * cos(1.5 pi u)` of that overshoot: one small counter-swing, landing at rest with no speed.

Kinds differ in numbers, not in shape.

- **A new blow starts from where the last one has the weapon** (the last drawn values), never from rest.
- **A long blow is locked against short ones** (or the next strike pulls a buried blade out mid-move).
- **Things that come and go rise and sink** (`easeOutBack` with a twirl out of the floor; a taken one sinks from the
  slot it left, keeping that slot so the rest do not jump).
- **Give every copy its own phase**: four on one sine read as one rigid piece.

### Recoil is a spring, not a curve

- **Numbers, measured in lune**: 30 rad/s at damping 0.42 peaks two frames after the kick (0.033 s), then dips 23%
  past the aim before settling (the gun coming back past the aim). 0.5 damping (15%) reads stiff, 0.35 (30%)
  wobbles; 26 rad/s peaks on the third frame and reads soft.
- **Normalise the kick, then tune in shots**: the speed for a peak of exactly 1 from the closed form (at
  `t* = atan2(wd, z w) / wd` the peak is `exp(-z w t*) sin(wd t*) / wd` per unit speed); then every moment is a
  number of shots. Soften big kicks (`x / (1 + 0.3|x|)`).
- **Step a stiff spring in substeps** (240 Hz) and let it sleep once too small to see.
- **A charge strains, a release kicks**: drawn back and trembling at 11 Hz, each axis its own phase, building with the
  share squared; released on the fire frame.

### Joints a clip owns

**Never write a joint's Transform while a clip is animating it** (the gun hung at the player's side when recoil wrote
the joint a shooting clip owned). Find out whether a clip animates that joint first; if one does, the layer goes on a
part the clip does not own, or nowhere. **A held pose outranks every per-shot pose**: a big moment that owns the
weapon's pose is checked by every writer (the shot, the ability start, the per-frame update).

### A bite with a wind-up the server waits out (the Greatshield, 2026-11-11, unjudged)

- **The jaw meets ON the damage**: the snap (`inQuad`, fastest on contact) ends on the wind-up, and sound, jolt and
  effects fire on that frame. Check at several attack speeds.
- **Dip, open, strain, snap, chew, pry, settle**: section 1's shape whole, with a 22 Hz chew while it holds its prey.
- **A new bite starts from the last drawn pose**; an ability's bite locks the automatic one out until its jaw meets.
- **Idle**: a slow bob and sway on its own phase, and a lean into the way the aim turns, eased.
- **A pose layered over tracking cannot see the floor; lift it by what it would sink**: read the model's box once,
  and each frame raise the transform by how far the posed box's lowest point
  (`|Right.Y| * half.X + |Up.Y| * half.Y + |Look.Y| * half.Z`) is under the feet. Keeps every tilt (the user ruled
  out straightening it).
- **Read an animation's beats off its body parts, not its name**: play it on the live character and log the hands'
  or feet's height and reach in the root's frame. A sound or a puff placed on those beats lands on the motion.

### A hat on a head (the Mortar Hat, 2026-11-11, unjudged)

A joint no clip keys is free to write (read the KeyframeSequences to be sure). With C1 identity, a pose M in the
parent's space is `Transform = M^-1` when Part0 is the hat (checked in a playtest). Recoil a softer spring (22 rad/s,
0.36); several kicks on one frame are softened to read as about two; an idle wobble on a random phase per copy.

### A gun that swings to its shots (the Shotgun, 2026-11-15, unjudged)

- **Two springs, not one**: the recoil and a stiffer pump kicked 0.16 s after the last shot; a burst never pumps
  between shots.
- **A move is keys, each from the last key's pose**; the first starts from wherever the gun is drawn (angles wrapped
  into one turn so a move ending a whole turn round never unwinds), the last ends at rest with the settle. **A move
  owns its shot's kick** (a separate kick's rack landed mid-swing).
- **A swing and the recoil's flip add up**: a kick's flip on a swing to the sky put the gun past vertical and its
  twirls swept the muzzle through the torso. Scale the flip by the cosine of the move's pitch, and turn nothing about
  the grip toward the body. Measure the muzzle's distance from the body's axis over every move.
- **The tip's speed decides the swing's length**: a quarter turn of a 2.9-stud muzzle takes 0.09-0.11 s `OutQuad`
  (`OutCubic` put 3.5 studs on its first frame); a spin-cock at 0.085 s peaked at 5 studs a frame, at 0.3 s at 2.0.
- **Check directions with real engine CFrames**, not lune's.

### Making it cheap, and keeping it so

- **Build a layer only while it moves**: an ease toward zero never reaches it, so snap to 0 under 1e-3 or the branch
  runs every idle frame.
- **Fold turns into one rotation**: `CFrame.lookAt(at, at + (sin a, 0, -cos a), up)` is
  `CFrame.new(at) * CFrame.Angles(0, -a, 0)` (checked in the engine to 2e-7); a fixed rest rotation is a constant.
  Lune's `CFrame.lookAt` faces backwards: check facing against its definition (Look = target direction,
  Right = Look x Up).
- **Hold the data, not its name** (no per-frame lookup).

## 10. The players' procedural body (Kill All The Monsters, 2026-11-20)

Players are R6 and walk on Roblox's default Animate. `BodyPoseController` lays the rest on top in code: `Motion`
(lean, legs), `Aim` (aim, hands), numbers in its `Tune`.

- **Holding a gun, the body faces the aim, cursor locked or free.** Left to Roblox, a free cursor turns the body to
  each walk key, so backpedalling spun it round and the torso twisted back to its 80 degree limit: a body sideways to
  its own gun. Movement never turns an armed body; the legs and the lean show it. A free cursor turns it eased (16/s,
  at most 900 degrees/s).
- **The lean tips from the feet toward the acceleration, plus a little toward the speed**, on a spring that overshoots
  once (13 rad/s, damping 0.5). Simulated in lune: a start peaks at 16 degrees and settles at 7, a stop skids back 9,
  a backpedal holds 7 back. Acceleration alone makes starts, brakes and turns read right; speed alone only says
  "moving". A third of it in the air, and a dip forward on landing scaled by the fall.
- **The legs turn toward the walk, up to 60 degrees, while the chest stays on the aim.** Past 100 degrees off the
  facing (12 either side of hysteresis) it is a backpedal: the hips face the aim and the walk clip runs backwards. The
  default Animate re-sets the clip's speed whenever the walking speed changes, so the sign is re-asserted every frame.
- **The head takes back 85 percent of the lean** and the arms' aim frame undoes it exactly (in reverse order), so the
  eyes and the gun stay on the target while the body tips under them.
- **Order:** every C0 before the Animator (PreRender), the arms' Transforms after it (PreSimulation), so the walk plays
  under the pose and the arms have the last word.
- **"In the air" is read off the vertical speed, not `Humanoid.FloorMaterial`**, which is simulated only for the local
  body.
- **A walk can be left playing on a body standing still** (2026-12-25): a key let go 0.05 to 0.14 s before a landing left
  0.01 to 0.5 studs a second as `Landed` became `Running`; the engine told that speed and never the drop to 0, and the
  default Animate walks on anything over 0.01. `MovementController.endStuckWalk` pushes the root 1 stud a second for a
  step, so the engine tells the push and the stop (0.3 was not told; the body moves under 0.003 studs).
- **Per frame:** one gun lookup per body, no tables built. The same pose runs for every body on every client, from
  replicated velocity and the relayed aim (`Weapons.Aims`).
- **A gun drawn in a scene comes from where the arms hang** (`BodyPoseController.DrawFromHands`, the drop pod's copy
  at the end of its walk out, 2026-12-18/19): the gun appears hanging in the right hand as a Tool does and each part
  goes to the hold as a spring let go, on its own clock (`Tune.DRAW_RIGHT`, `DRAW_LEFT`, `DRAW_GUN`; `Aim`'s `settled`
  is the closed form, so nothing is stepped): the right arm leads (rate 8, damping 0.7: 10-90% in 0.07-0.33 s, 4.6%
  past), the left follows 0.08 s later (rate 7), the gun flicks up in the hand (rate 9, damping 0.55: 12.6% past, so
  it swings over its aim and settles back). Three rounds: the usual raise (from low, pointing down, 0.32 s) jumped the
  arms onto a low gun in a frame ("still is a snap, or it's too fast"); a 1.1 s smoothstep for every part was "too
  slow and linearly, looks robotic" (one curve, one clock, easing to a dead stop: section 22's rule). Measured in a
  playtest, in the torso's frame every 0.05 s: the right hand 0.22, 0.41, 0.53 (its peak at 0.15 s), 0.51, 0.42 ...
  0.03 at 0.5 s; the left a tenth behind; the gun's pitch -75, -47 at 0.15 s, 11 past its hold at 0.45 s, back to 3
  by 0.9 s.

## 16. A skinned boss from a delivered place (the Skeleton T-Rex, 2026-11-24)

The T-Rex's 18 clips were built in three review rounds; the user liked the walk and the charge built from it. This is
the recipe for every boss (`PlanBosses.md`): the tools carry over, and the checklist below is what the user corrected,
so run it before showing anything.

### Files and commands

Everything is under `Assets/models/Bosses/TRex/` (gitignored, like all of `Assets/`):

- `src/extract.luau`, `src/dump.luau`: lune, the model cut from the place to `trex.json` (parts, bones, the clip);
  `src/meshdump.rs`: a mesh (v7 Draco too) to JSON with its skin, on ror's `ror-mesh` crate.
- `anim/build_rig.py` builds `Rig` and the skinned `Bone` and `Neon` meshes in the OPEN Blender; `anim/rest.json` is
  that rig dumped once (redo after any rebuild).
- `anim/trex_lib.py`: numpy FK and skinning (Blender's deform to 0.000005 studs), the leg solver, springs.
  `anim/trex_clips.py`: every clip as a function of time (`measure`, `turns`, `run_name="bake"`); `intro.py` the
  delivered clip by deform matrices; `settle.py` the Intro's settle (section 17).
- Checks: `clipcheck.py` (arms inside the body), `diag_folds.py` (knee or ankle past its limit), `gait_search.py`,
  `shake.py` (each vertex off its own smoothed path).
- `bake.py` (one LINEAR key a frame into Blender 5's layered action), `render.py` (headless, from a COPY;
  `TREX_TOP=1`), `export.py` and `verify.py` (FBXs out, imported back and compared by vertex).
- `pixel/cut_bones.py`, `cut_check.py`, `bone_cost.py`: the painted rig cut from 30 bones to 26 (the feet
  and the hands) with every clip refitted, and what each bone is worth (Textures.md section 4, the T-Rex's sub-heading).
  **Since 2026-12-12 the game plays the 26-bone rig's clips** (`pixel/fbx/ids.json`, all 28 uploaded again by
  `pixel/upload.py`, built into the three places by `pixel/place_build.py`); `fbx/ids.json` is the 30-bone rig's, kept
  as the record. A clip changed in `TRex.blend` or `trex_clips.py` goes through the cut again before it is exported.
- `clips.json`, `turns.json` (lengths, loops, speeds, beats, the turns' yaw) for the game; `TRex.blend`, `preview/`
  (what the user is shown), `fbx/ids.json`.

```sh
cd Assets/models/Bosses/TRex/anim
python3 trex_clips.py measure [Clip ...]   # feet, floor, seams, leg shape, skin stretch, speeds
python3 clipcheck.py [Clip ...]            # limbs inside the body ({} for every clip is the pass)
python3 diag_folds.py Clip ...             # where a leg folds too far
python3 gait_search.py walk|charge         # gait numbers against the leg's limits
# in the live Blender (pop trex_lib, trex_clips, bake, intro, build_rig, clipcheck from sys.modules first):
#   runpy.run_path(".../trex_clips.py", run_name="bake")["build"](["Walk", ...]); bpy.ops.wm.save_mainfile()
# review: save_as_mainfile(copy=True) to <scratch>/c/TRex.blend, then
#   blender -b <scratch>/c/TRex.blend --python render.py -- <out> Walk:13 Charge:50 Chomp ...
```

### Order of work that held

1. Dump the place (strip its Tags chunk first, `tools/uimatt/strip.py`), decode every mesh, and check the bind
   CFrames in the meshes against the place's Bone instances.
2. FK the delivered clip both ways (translations raw and times the Model's scale): the right one keeps the feet on the
   floor.
3. Build the rig in the open Blender, dump `rest.json`, and check the library against Blender's own deform on a few
   frames before trusting either.
4. Look at the rest pose closely (a jaw hinge, a wrong pivot) and fix pivots in the builder.
5. Write the stance, then the loops, then the one-shots, measuring each (`measure` + `clipcheck`) before baking.
6. Render, look at the sheets yourself, then show the user the `preview/` folder.

### What the user corrected (check every clip against this first)

- **Runs take long strides**: a 5-stud bounding gallop read as short steps; built from the liked walk (same leg
  action, same 7.8-stud stroke, a faster 0.6 s cycle with a flight) it was accepted.
- **Legs never fold flat or cross**: limits knee 125 and ankle 120 (rest 78 and 76), a deep planted crouch near 130.
- **Limbs never sink into the body**, the little arms above all.
- **Skin never stretches between pieces**: bones sharing blended vertices move as one piece when a body comes apart.
- **A jump starts with an impulse**: crouch, then drive up off planted legs before the feet leave.
- **A turn at speed drifts, it does not hop**: braced feet scraping round, a lean in, the tail swinging out.
- **A death has no roar and nothing robotic**: a recoil, a stagger with a catching step, the knees giving, catching
  and giving, the topple, all on the loose-part springs. Its falling-apart ending was liked as it was.
- **The Intro's hand-over to the Idle was robotic** (twice): a frozen Walk showed under it, then a crossfade slid the
  head and feet at one even speed and stopped dead. It now ends settled into the Idle (section 17).
- Not corrected: Idle, Walk, Chomp, TailSweep, Stomp, Quake, the charge windup and skid, Barrage, Summon, Reassemble
  and the delivered part of the Intro.

### Before showing: what `measure` and `clipcheck` must read

- Planted toes slide 0.0000 studs a frame (walk and charge against their ground speed); loops seam 0.00000.
- Nothing but a foot under the floor (a heel spur to -0.1 is fine; the dives are exempt).
- Thigh never far behind vertical in the hips' frame; knee 125 and ankle 120 at most in the air, ~130 for a deep
  planted crouch.
- Skin stretch under about 0.45 (the belly's own bending); over a stud is pieces tearing apart.
- `clipcheck`: `{}` for every clip.
- Fastest vertex per 0.1 s: no lone spike (a 2.8 in a run of 1.0s was a toe-off snapping; a 7.9 a knee flipping).
  Find it with the per-frame owner of the fastest vertex.

### Exporting (done 2026-11-24)

`anim/export.py` (headless, on a COPY) writes the rig and one FBX per action; `anim/verify.py` imports each back and
compares both meshes by vertex (worst 0.00002 studs). Ids in `fbx/ids.json` and `Assets/README.md`. What the round
trip did, checked in a playtest:

- **The importer builds its own rig** (a `RootPart` holding the bones, MeshParts on Motor6Ds, an `InitialPoses`
  folder). Rebuilt into the contract by hand: `Root` under the `Bone` MeshPart; RootPart, Motor6Ds and InitialPoses
  deleted; an Animator added; both parts' `PivotOffset` cleared; both moved down by half the extents so Root rests at
  the box's bottom centre; a fresh wrapper Model with `Bone` as PrimaryPart. Rest rotations came in identity, front
  +Z, its left +X: no flip.
- **A second skinned MeshPart bends with another part's bones only through a joint**: with the Motor6Ds gone `Neon`
  lay stiff on the floor; a WeldConstraint `SkinJoint` (Bone to Neon, under Neon) joins them.
- **Made bigger in the place, not re-exported**: `Model:ScaleTo(1.25)`, then Root re-centred. The Animator scales
  every clip's translations by the Model's scale (measured 1.25 exactly).
- **Every clip keys Root, at rest** (the exporter writes an identity Pose for it in every keyframe). The renderer's
  own Root write lands after it, but anything else that owns Root while a clip plays (a corpse) must write it every
  frame, or the body is drawn at the origin.
- **`Bone.WorldPosition` leaves out the bone's own Transform translation**: FK by hand (`parent * CFrame *
  Transform`) to read a clip back (matched Blender to 0.01 studs).

### The executions (2026-11-27: ExecuteKill, ExecuteEscape, ExecuteStalk)

The scenes are PlanBosses.md's; the recipe is the Spider Queen's (section 19, "A clip with a second body in it").
What was his own:

| File | What it is |
| --- | --- |
| `anim/victim.py` | the body as six boxes at 0.8 (the rig is 0.8 of its played size): its torso's track, limp or awake limbs, `r6` for the avatar's clips, pose sheets, `bomb` for the dynamite's track |
| `anim/preview.sh <Clip> <dir>` | a copy of `TRex.blend` with a clip and its body baked in, for `render.py` (`TREX_WIDE`, `TREX_FOLLOW`, `TREX_CAM`) |
| `anim/camera_shots.py`, `execution_cam.py` | the victim's shots (`json` for the film, `luau` for `BossesCore`), and the scene filmed through them on the game's path |
| `anim/r6_rbxm.luau`, `stalk_rbxm.luau` | the avatar's two clips as KeyframeSequences; ExecuteStalk with every bone but the neck, head and jaw at weight 0 |
| `anim/stalk_floor.py` | a layered clip's head and jaw against the floor at every phase of the Walk under it |
| `anim/dynamite.py`, `dynamite_export.py`, `dynamite_rbxm.luau` | the escape's explosives (Models.md section 17) |

- **What the user corrected**: the player belongs at the tip of the mouth, arms at the side or in front ("most of the
  movies makes the character be at the tip of the mouth"), not braced deep in it with arms behind; a landing is not
  eased onto the jaw ("it slows the fall, looks scripted and robotic"): a fall keeps its arc and is still gaining speed
  as it lands, and what gives is what it lands on. Legs are pointed hip to foot and the twist kept small (a leg went
  through the torso when the shoulders turned over planted feet). Later camera rounds changed both clips: section 21.
- **A bone added by hand in the place is driven**: `Victim`, a plain Bone under `Root` in `Models.Enemies.TRex` (at
  the rest spot times the played 1.25), is written by the Animator from the clips although no skin uses it (read back
  0.00 studs off the track). No rig rebuild needed.
- **A clip played over the walk on a rig with no leg IK**: the exporter keys every bone, so upload it whole, download
  the KeyframeSequence the importer made (`tools/uimatt/strip.py <in> <out> Tags` first, or lune cannot read it), set
  `Weight = 0` on the poses to leave alone and upload that `.rbxm` as the Animation. Author such a clip off the stance
  only: nothing in it may lean on the hips.
- **Check a layered clip against the hips it plays over, at every phase of both** (`stalk_floor.py`): fine on the
  stance, the stalk's head was 1.9 studs under the floor over the Walk ("makes the maw go inside the floor"), and the
  preview's floor guard hid it. Now the neck is held up and the jaw clears by 1.6.
- **A waiting loop is subtle; the effect carries the idea** ("looks like it's having a seizure rather than being
  hungry... the 'hungry' will come from the saliva effect"): the jaw hanging open on a slow breath, the head drifting
  once a loop, one swallow, moving less than the Idle (0.14 studs a frame at most against 0.30), neck, head and jaw
  only.
- **Read a second body against its bone from the frame's last step**: a probe on `PreRender` before BossController saw
  the body 1.8 studs behind the bone; after it, 0.00.
- **A walk the server paces needs its pace sent** (PlanBosses.md, "He waits, then walks in").

**A prop the player uses in a scene (the escape's dynamite, 2026-11-27).** Its track is `victim.py`'s `BOMB_` numbers
(`python3 victim.py bomb` prints them as the game holds them, `DYNAMITE` in `BossController/Execution`): change them
there, film, then copy.

- **It is on the body before it is used, where the hand can reach it** (grown in over 0.2 s with the revive's spark,
  seen 1.6 s before the hand goes for it). An R6 hand reaches no further in than beside the spine: read the hand's
  place off the clip before choosing the spot.
- **It changes hands with no jump**: taken where it hangs (worked out from the body's parts: a Weld made that frame
  has not moved the prop yet), settled into the grip over 0.16 s.
- **A thrown thing leaves at the hand's speed** (start at 1.7 of the even speed, end at 0.3). A Catmull-Rom whose end
  point is counted twice starts at half speed: carry the line straight on past each end. Print the speed across the
  release.
- **Down a skeleton's throat is under its neck.**
- **In the game a Weld under the body's part carries it** (outside the prop, so its `ScaleTo` leaves the hold alone),
  C0 written only while it settles, the flight anchored; parented to the Workspace, not the body (a body cut into
  bricks would take it along).
- Open: sparks on the fuse (the model's `Spark` attachment), the blast, its sounds.

### Turns on the spot and mirrored clips (2026-11-28: TurnL/R 45, 90, 180, ChargeTurnR)

- **A turning clip carries its own yaw curve** (`CLIPS[name]["yaw"]`, degrees + to its left), which the game turns
  Root by. `measure` turns the frames by it before reading the feet (so "slide 0.0000" is still in the world);
  `python3 trex_clips.py turns` writes `turns.json` and prints `BossesCore.TURNS`: re-run and paste after changing one.
- **Planted feet are placed in the world and carried into the turning frame**: each landing is the foot's home turned
  to the yaw at the middle of its stance, so it stands as far ahead of home as behind through the pivot. A swinging
  foot goes round the body in angle and reach, never straight under it. A foot lifts only once the other is down.
- **The yaw never stops between steps**: its speed is a sine over the turn times 0.7 + 0.3 of the swing in progress,
  integrated. Keys eased onto each plant stop it every footfall; a stronger pulse rocked the lean.
- **A slow turn is smooth: nothing in it judders** ("you made the turns shake a lot too but they are slower so they
  should be smoother"): every curve eases in and out, dips onto the feet are soft bumps, the lean reads the speed
  smoothed over 0.12 s, head and tail limited softly (tanh), feet lift and land on eased curves. Measured with
  `anim/shake.py` (SIGMA=2): body 0.30 -> 0.06-0.08, tail 0.46-0.59 -> 0.09-0.13, the Walk's level. More, shorter steps
  shook the legs more.
- **The game's yaw is invisible to the overlap springs** (they act in the rig's frame), so the lag is authored: the
  tail follows the world yaw on a spring (1.1 Hz, damping 0.3), the head leads on its own curve, hips and chest lead by
  the turn's speed, all easing home over the last 0.3 s.
- **A right-hand clip is the left one mirrored in the controls** (`mirror`): sides swap, yaw and roll change sign.
  Joints mirror exactly, a delivered mesh may not (a mirrored heel spur sank 0.21 for 41 frames): read the lowest
  point of every mirror.
- **Bake into the open file with `bake.bake`, not `build`** (`build` adds the `Victim` bone to a rig without one).

### Lessons

- **A delivered place's KeyframeSequence plays its translations times the Model's scale**: bake a rebuilt rig at its
  final size and upload it unscaled.
- **Version 7 meshes are Draco**; `ror-mesh` decodes them with their skin. Roblox's winding is counter-clockwise and
  survives a pure rotation into Blender.
- **A bone's head is only its pivot**: skinning reads its rest matrix, so a rig can be re-rooted and a pivot moved
  without touching a weight, and a delivered clip carries over by its deform matrices (posed world times rest
  inverse). The delivered bone names lie (`upper_leg_l` was an arm): read the mesh each bone owns.
- **A digitigrade leg is solved from the toe slab up** (slab, ball, metatarsus at its angle to the slab, thigh and
  shin to the ankle). **The knee's pole is the foot's heading leaned DOWN**, never the slab's forward (at toe-off it
  flipped the knee over the hip).
- **As the heel lifts, the metatarsus turns WITH the toe roll** (0.3 of it walking, 0.9 running): settled by sweeping
  the factor after reasoning got the sign wrong twice. Sweep, do not reason.
- **A foot in the air gives way to the joints' limits** (eased in with its height); a planted foot is never moved: a
  stance past the limits is the clip's to fix.
- **A gait is searched, not hand-tuned** (`gait_search.py`, scored on folds, thigh range and frames where a limit
  binds). The walk: 1.0 s, duty 0.6, lift 1.2. The charge: 0.6 s, duty 0.26, lift 1.4, the body levelled to 9 degrees
  nose-down. A loop's period is a whole number of frames, or it does not seam.
- **A swing foot leaves and lands moving with the ground** (at a run, half of it), or it skates. **The heel roll needs
  frames**: over a fifth of a 9-frame stance it snapped 24 degrees in a frame; half the stance is right.
- **Legs off the ground are still solved**, carried in the hips' frame and blended from where they pushed off, never
  posed by joint angles (a hand-picked tuck folded every segment flat).
- **Nothing but a foot goes into the floor, and a guard enforces it**: where the head, tail or arms would dip under,
  their root is raised by the least that clears, eased over neighbouring frames; a loop's guard smooths round the
  circle.
- **A little arm against the ribs goes into them with almost any swing** (on the left arm, roll + swings the claw
  IN). `arm_guard` swings it out just enough wherever `clipcheck` finds it inside; run the floor guard after it.
- **A bite reaches by straightening the neck, not ducking it** (ducking swung the snout down and BACK); a searched
  impact pose reached 21.5 against 18.8. Search a pose numerically whenever a number decides it.
- **A whip's tip lags its root** (the tail peaked 0.15 s after the hips): wind up that much faster so the tip is
  fastest on the impact frame, and check where the weapon is at impact (the first sweep passed over a player's head).
- **Strikes keep their peak**: leave a bite's head and jaw off the overlap springs.
- **A body coming apart is a small rigid-body sim**: each bone a piece (blended bones one piece), thrown apart; on the
  floor an impulse at the deepest corner with friction, which topples a piece flat. Keep the fall before it clear of
  the floor and the body, or pieces start inside and pop.
- **Show a clip the way the game plays it** (a turn's render yaws the rig as the game yaws Root).
- **A boss's clips play at 1 / its tempo, and the tempo has a floor**: every attack clip is sped to land its blow on
  its warning (`BossController.onAttack`), so a clip's speed IS the dodge window. `TEnemyBoss.WindupTempoMin` (0.9)
  caps them at 1.11x (at 1 / 0.7 a 0.9 s bite became 0.63 s, faster than a reaction). Author a boss's clips and judge
  their tells at that speed (PlanBosses.md, "Every warning is a dodge").

### The Rebuild: a heap pulling itself together (2026-12-18, three rounds)

`anim/rebuild.py`, registered by `trex_clips.py` like the Intro (`python3 rebuild.py`: frame 0 against Death's end, the
hand-over's seam, each clack worked out against met, how far each piece is carried past). Frame 0 is the fossil heap
the Fossil Dig's pit holds (Models.md 121); its end is the Intro from its stillest frame (6.65 s) on: the roar, the
chomp, the settle into the Idle. The films: `preview/rebuild/` (grey, side and player) and `preview/fossil/Rebuild/`
(painted, in the pit stand-in: `pixel/rebuild_film.py`); round 1 in each `round1/`.

- **Every bone is placed outright** (`c["world"]`): a piece still lying trembles where it lies; one on its way follows
  its guide; one on is the body's, carried by whatever its parent's piece is doing (`vis[parent] @ inv(Wb[parent])`), so a
  leg clacked onto a ribcage still rising rises with it, and pieces may overlap in time. The body underneath is an
  ordinary clip's controls (the hang, the drop, a jolt as each piece comes on, a dog shake, a blend into the Intro's
  pose), run through the overlap springs and guards.
- **"Why does it float?" needs an answer in the story** (the user, round 1: "you started from the head so I expect you
  have a proper explanation of why it floats"). It had none: a skull hovering 2.3 s with nothing pulling it. Now the
  crystal does it all, outward through the body by distance: the ribcage it sits in first, then the legs, the tail, the
  neck, the arms, the skull last, dragged along the ground by the forming neck and hauled onto it. Nothing floats that
  the force in the story is not holding.
- **A weak, heavy thing overshoots** ("the crystal was just born and got fuel to move so it's a little bad"): follow the
  path EXACTLY, arriving at a set speed, then hand over to a spring's swing (`swing`, `exp(-zeta w t) sin(wd t) / wd`
  times that speed), which carries it past by a chosen amount and rocks it back: 0.35 studs a bone, 0.5 the ribcage,
  0.6 the skull, measured to the hundredth. A spring CHASING the path overshot by how hard the path braked (3.8 studs on
  a fast vertebra), not by its arrival speed.
- **A turn is worked out in the world** (from how it lay to its socket, kept on one side of a half turn), never in the
  socket's frame: there a piece leaving took its parent piece's motion on its first frame, a one-frame jolt.
- **A failure is never the same keys backwards** ("something 'backwards' is very telling"): the crystal's failed lift
  goes up slow and strained (the far side peeled up in two pushes, trembling), holds, sinks, then gives all at once (a
  tenth of the time, under gravity), tips past where it lay, rolls further onto its side, bounces twice and rests
  somewhere new. The next move starts from there.
- **Smoother is measured**: the biggest change of speed a frame (`V[i+1] - 2V[i] + V[i-1]`), 1.68 to 0.77 (round 1 to
  2), the 90th percentile 0.94 to 0.42; what is left is the landing's thud, meant to be sharp.
- **Its sounds are picked** (Sounds.md, "The T-Rex's Rebuild"); its markers (`rebuild.MARKERS`: `Pulse`, `Strain`,
  `Falter`, `Heave`, `Hang`, each `Clack(<bone>)`, `Land`, `Drag`, `Jaw`, `Crack`, `Shake`, then the Intro's) are where
  the game plays them (`BossIntroController`'s `REBUILD`).
- **In the game** (2026-12-18): the cut Rebuild (`pixel/film/Rebuilt.blend`, made by `rebuild_film.py prep`, the same
  `cut_bones.cut` the painted rig went through) was copied into `TRexPixel.blend` (the file before:
  `pixel/versions/TRexPixel_before_rebuild.blend`), exported with `export_game.py -- fbx Rebuild` (`fbx_check.py`: 0.0000
  studs off its action) and uploaded (`fbx/ids.json`, 103168448161663) as `Animations.Enemies.TRex.Rebuild`. Its data is
  `TRex.Boss.Rebuild`: the Intro's beats 1.75 s earlier (Roar 5.5833, Chomp 7.7917, End 11.15) and `Still` 0.9, the
  scene held on the heap's pose that long first (`BossesCore.IntroClock`: the clock runs negative). Played on his stage
  at the heap (Models.md 121; Architecture.md, "The T-Rex rises out of the Fossil Dig's heap").

### A reaction laid over any clip, in code (the hurt, 2026-11-25)

Each quarter of a boss's health rears it whatever move it is in (`BossController.poseHurts`, VFX.md 41): no clip, a
turn per bone over the Animator's pose.

- **Upper body and tail only**: turning `Belly` (the hips' child carrying chest, neck and arms) rears the body on
  planted legs, so no foot slides. Rest rotations identity: pitch - lifts a front, pitch + drops one (and lifts the
  tail, which points back).
- **Written from PreSimulation** as `base * CFrame.Angles(...)` from this frame's pose. A bone no clip keys keeps the
  last write, so start from the pose kept under it, or it adds up frame on frame.
- **One envelope, lagged down the chain**: `exp(-4.2 t) sin(7 t) * 2.164` (peak 1 at 0.15 s, over by 1.1 s), each bone
  a few hundredths after its parent (neck 0.03-0.07, head 0.09, tail tip 0.13).
- **Away from the shots**: the yaw's sign from which side of its frame the player stands on.

---

## 17. Clip switches and endings: blended, never crossfaded or left to run out (2026-11-25)

The user, twice, on the T-Rex intro's hand-over: "too robotic". The cause was how the engine switches clips, for every
enemy, boss and lobby avatar alike.

### Engine facts (measured in playtests)

- **A one-shot track that runs out drops its pose in one frame**: whatever is under it snaps in.
- **The engine's fade is a linear crossfade and its curve cannot be changed**: every joint slides at one rate and
  stops dead (a 0.12 s fade across 1.8-3.6 studs was feet jumping from mid-stride).
- **A track keeps advancing while it fades out** (`Stop(0.1)` on a track on its last frame took 0.28 s).
- **The Animator poses rigs between `PreAnimation` and `PreSimulation`**: a Transform written from PreSimulation lands
  over it, and a switch asked INSIDE a PreSimulation handler is not posed until the next frame's Animator pass.
- **A clip under an Action clip keeps playing**: in a held match its clock is 0, so a walk sat frozen mid-stride under
  the intro and showed through as it faded. A boss arrives standing.

### The rule: inertialization (`GlobalClient.Utils.inertialBlend`)

Bollo, "Inertialization: High-Performance Animation Transitions in Gears of War" (GDC 2018). A switch is CUT; what the
joints showed before becomes an offset over the new pose that dies away on a quintic leaving with the old motion's
speed. A motion heading away from the new pose is not carried (it would overshoot); one heading toward it fast
shortens the span (`-5 x0 / v0`).

- **Every switch asked with a fade is blended**: `EnemiesController`'s `play` and `stop` turn a fade into a cut plus a
  blend. `Fade = 0` only for a deliberate cut (up out of the floor, an intro's first frame); it cancels any blend.
- **A one-shot is never left to run out**: `blend:Watch(track, seconds)` cuts it a frame and a half before its end and
  blends into what is under it (`EnemiesController.PlayClip` for every one-shot). Elsewhere
  `blend:PlayOneShot(track, seconds)` does in, out and the stepping.
- **Step after the Animator, on the clips' clock** (`clipScale`, so slow motion slows the blend), or at real time for
  a blend an unscaled clip started.
- **A blend asked inside PreSimulation waits one Animator pass** before it measures (the T-Rex's walk starts jumped
  3.7-5.9 studs until it did).
- **A boss's blend keeps the last two poses shown every frame**, so a switch carries its speed; a crowd body's leaves
  from rest and costs nothing between switches.
- **A joint no clip keys keeps the last write**: the blend puts the fresh pose back when it ends or is cancelled.
- Lengths in use: crowd 0.2, boss 0.35, lobby avatars' cheer 0.3, the index picture's attack 0.2.

### A held moment the camera watches gets an authored transition

A blend hides a switch in play. A hand-over the camera frames for seconds (an intro's end) is authored, as the T-Rex's
Intro settles into its Idle (`Assets/models/Bosses/TRex/anim/settle.py`):

1. **Read the held pose back into the clip tool's controls** (`from_pose`), checked by worst vertex; a delivered bone
   that also translates is carried separately and eased out.
2. **Dead-blend the join**: each bone's motion at the end of the delivered moves carried on and dying away (0.15 s),
   or parts still moving stop dead.
3. **Feet step, never slide**: each heel peels up rolling on its toe tip (8 degrees over half the step), arcs over and
   lands flat, one after the other; the leg re-angles only in the air; the hips lean over the planted foot (0.2) and
   dip as each lands.
4. **Ease the body staggered down the chain** (hips first, head last and longest), with the overlap springs.
5. **Target the next clip PLAYING**, ending exactly on its baked frame at a known time (`IdleAt`); the game starts it
   that far back a little early (`SETTLE_FADE`).
6. **Sweep the numbers**: fastest vertex a frame (legs near the walk's 0.2), jerk, lowest vertex, planted slide
   (0.0000). Render before and after side by side.

### Measuring a transition

- **Offline**: the worst vertex between a clip's first and last frames and what it blends with, over the neighbour's
  phases. A stud or more in under 0.2 s is a snap.
- **Live**: a probe on PostSimulation logging each frame the biggest bone step in the body's Root frame and the clips
  playing. A snap is a one-frame spike; values alternating x and 2x are frame pacing. Bring the boss with
  `BossIntroService.Arrive(101, health)` and play moves with `BossService.ForceNext(name)` (`execute_luau` on the
  Server).
- **Not yet seen live**: whether a blend's writes land on a body in a ViewportFrame's WorldModel (the turntable avatar,
  the index picture).

### A body let go by a driver keeps its facing

`EnemiesController.Drive(id, nil)` keeps the yaw the driver left it at until a packet turns it. A held match and a
dive stream no packets, so a stale yaw on record swung the T-Rex 50 degrees as the intro handed back.

### A move cut half way through

**A move cut while the body is off balance ends in its own ending, not in a blend** (2026-12-27, the user on both Queens giving up their
Web Storm: "it cutted too much in a snap, make it smoother"). Reared up at 63 degrees with the abdomen swung under, there is nothing to blend
to: 0.55 s to the next move's first pose drops 15 studs of body with no fall, no weight and no landing. The clip already had all of it, so the cut
**goes on from the clip's own last heave** (`STORM_OVER`), blended in over 0.6 s from wherever the sweep was: what she was doing dies out (the
spray thins over 0.4 s, it does not stop), she falls, takes the weight, and the next move starts out of that crouch. A cut among moves made
standing on all legs is fine as a blend of 0.55 s. Check one with numbers, joint by joint against its parent: how far each turns, which way, and its
points' peak speed against the peak of the two moves themselves. A film stage must blend as the game does (`inertialBlend`, each joint against its
parent): easing whole pieces in the body's space sent her abdomen round through her front, in the film only.

---

## 18. A boss of rigid pieces and its Death (the Spider Queen, 2026-11-26)

Section 16's recipe on a rig of rigid pieces (Models.md section 16). The Death took five rounds; what the user
corrected is the checklist for every death and every fall.

### Files and commands

Under `Assets/models/Bosses/Spider/anim/` (gitignored):

| File | What it is |
| --- | --- |
| `rerig.py` | the one-off re-rig into 70 bones (Models.md section 16); never run on the result |
| `dump_rest.py`, `rest.json` | the rig dumped from the open Blender: rest matrices, the mirrored mesh with each vertex's one bone (refuses a vertex on two). Redo after any rig or mesh change |
| `spider_death.py` | numpy: deforms, the leg solver, the Death as a function of time, the piece sim, `measure`, `bake_into_blender` |
| `bake.py`, `render.py` | the T-Rex's, for the spider; `SPIDER_TOP=1` adds a top view, `SPIDER_LOW=1` a floor-level one |

```sh
cd Assets/models/Bosses/Spider/anim
python3 spider_death.py measure
# in the live Blender: sys.path.insert(0, <anim>); sys.modules.pop("spider_death", None); import spider_death as S
#   S.bake_into_blender(); bpy.ops.wm.save_mainfile(); save_as_mainfile(copy=True) to <scratch>/c/Spider.blend, then
#   SPIDER_LOW=1 SPIDER_TOP=1 blender -b <scratch>/c/Spider.blend --python render.py -- ../preview/death Death
```

Each round's take is kept beside the new one (`preview/death_v1` ... `death_v5`): the user compares them.

### Work in world deforms, never in bone channels

A bone here rests with its y up, so a turn written in pose channels reads wrong. Every pose is a DEFORM per bone (a
world rigid transform on its rest piece, `about(R, pivot, move)`), composed down the chain; only `basis()` turns them
into channels at the end (`basis = local_rest^-1 @ parent_posed^-1 @ posed`). Blender matched the numpy skin to
0.00001 studs. World turns: pitch + raises the front (+Y), roll + tips the top to the spider's right (+X), yaw + turns
the front to its left.

### The leg

- **Planted legs are solved, not posed**: coxa yaws toward the target, law of cosines on the femur and the rigid
  lower leg, the femur aims the chain (planted tip 0.000000 a frame).
- **A curl is joint turns laid on top of the solve**, never a target (an out-of-reach target made the femur chase it
  and flip at 230 studs/s).
- **Read a turn's sign once, off the rest leg**: read per frame it flipped where the knee passed the top of its arc.
- **A lifted blade is held off the floor by giving way**: first it curls less (to a quarter), then the knee lifts a
  little (0.4 rad at most); lifting by the whole clearance swung rear femurs into the thorax. **Once a leg gives it
  stays given**: clearance is not monotonic in the give, so easing between frames buried a blade and popped it out at
  80 studs/s. Accumulate, smooth, re-check every frame, only ever give more.

### The fall, and what the user corrected

1. **The body never holds still while something else moves** (legs curling alone: "looks really robotic"). Every
   phase overlaps the next.
2. **A dying body is slow** (2-3 Hz rocking and an 11-15 Hz shudder read "too fast"). After the blow every move is one
   gesture that runs down, keyed curves, not rates; fastest point before the break 14-20 studs/s (it was 85), only
   the blow quick.
3. **A landing eases into the floor** (speeding into it and stopping in a frame, a bounce on top: "too abrupt"). The
   slide-out still eases as the curl starts, so leg speed never drops under 1.6 studs/s.
4. **Nothing floats** ("it starts floating", twice): the legs hold the body until it is down, then let go one by one
   (`REST_AT`); from then the BELLY (thorax and abdomen groups) is held AT the floor, the abdomen's tilt solved each
   frame so both lie down. Counting the head and fangs as body left it propped on its fangs, then see-sawing.
5. **Then the skeleton lets go**: each bone a piece on section 16's sim, thrown gently so it crumbles (about 50
   studs/s). Add **static friction** (a slow piece on the floor damped hard) and judge **sleep by how far a piece's
   points moved**, not its spin (contact impulses on two corners jitter the spin past any threshold).

### Before showing: what `measure` and the per-frame tables must read

- No stretched skin (0.00000 against rest); planted tips 0.000000 a frame.
- Before the break nothing under the floor but a PLANTED blade; after it, nothing at all. No leg segment inside a body
  piece's rest box.
- Per frame through the fall: **feet on the floor and the lowest point of each body group** (thorax, abdomen, head,
  fangs): "the lowest body point" alone hid a body propped on its fangs. Then the floor-level render before saying it
  touches.
- The fastest point a frame and its owner (a lone spike is a sign flip or a pop); mean speed of body and legs a frame
  (a stall or a cut).
- Nothing moves into the held last frame (trim the length to the last motion).

As built: 5.3 s, the break and its `Down` marker at 3.5 s.

---

## 19. The Spider Queen's clips (2026-11-26)

Section 18's tools for the rest of her set (PlanBosses.md, "The Spider Queen's set"). Her walking is the game's IK, so
no clip walks: every clip starts and ends in the IK's stance (rest pose, every foot on its rest spot at floor height)
or in the pose of the clip it hands over to.

### Files and commands

Under `Assets/models/Bosses/Spider/anim/`:

- `spider_clips.py`: every clip but the Death on `spider_death.py`'s deforms and leg solver (`measure`, `json`,
  `run_name="bake"`); `clips.json` its lengths, loops, beats and the points the data uses (Blender studs);
  `intro_src.json` the delivered Intro.
- Checks: `blade_contact.py` (the front blades against each other), `head_clear.py` (leg surfaces in the head, jaws or
  fangs), both sampled densely.
- `render.py`: section 18's plus `SPIDER_WIDE`, `SPIDER_FACE`, `SPIDER_TALL`, `SPIDER_CLOSE`, `SPIDER_FROM=<s>`.
  `intro_cam.py` and `execution_cam.py` film through the game's own shots (read out of `BossesCore`), with
  `camera_curves.py` (the game's `cameraPath`) and `camera_variants.py` (shot variants as json).
- Previews of what the game stages: `pounce_preview.py` (the rig on `BossesCore.LeapPoint`), `snare_preview.py` (the
  snare from the kill to the scene's end as ONE baked action; plain python prints the timeline, `draw` the body's
  blocks), `brood_web_preview.py`.
- The executions' body: `victim.py` (six boxes, `r6 <json>` as R6 joint transforms), `r6_rbxm.luau` (those as
  KeyframeSequences), `body_loops.py` (its loops before the scene). `place_build.py clips` points every execution clip
  at its id in the place; `spiderling_clips.py` is the young's set.

```sh
cd Assets/models/Bosses/Spider/anim
python3 spider_clips.py measure [Clip ...]   # feet, floor, legs in the body, legs on legs, speeds, seams, hand-overs
python3 spider_clips.py json                 # clips.json
# in the live Blender: pop spider_clips, spider_death, blade_contact, head_clear from sys.modules, then
#   runpy.run_path(".../spider_clips.py", run_name="bake")["build"](["Intro", ...]); save; save a copy and render it
```

Renders are in `preview/clips/`, each earlier take kept beside the new one (`Intro_v1` ...): the user compares them.

### The set as built

The beats live in `clips.json` and the game's data (`Data/Enemies/SpiderQueen.luau`, `BossIntroController`'s
`SPIDER`). What each clip is and what it must keep:

| Clip | Length | What it is |
| --- | --- | --- |
| Idle (loop) | 2.4 s | breathing, one leg tap a side, fang twitches |
| ScytheCross | 1.9 s | cocked over the front, chopped down side by side, raked apart (a chevron, not an X) |
| ScytheFlurry | 3.6 s | left, right, left (each chops on its own side), then the cross; in place |
| Impale / Impale2 | 3.05 / 4.3 s | rises tall, stabs each foot round the body |
| PounceCrouch, PounceAir, PounceLand | 0.9 / 1.2 / 1.7 s | the game carries Root on the arc; the flight is 1.0 s plus 0.2 held, played over the leap's seconds |
| WebVolley / WebVolley5 | 2.75 / 3.55 s | abdomen raised, a spit from the tail every 0.5 / 0.45 s |
| BroodRise, BroodHang (loop), BroodDrop | 2.4 / 4.0 / 2.8 s | hangs nose-down 20-33 studs up (Root stays); lands on its belly |
| BroodWeb | 2.5 s | the web wound between the front blades (the ball 0.3 -> 2.4 studs at the middle of the two `Tip1` bones) and thrown from its line, as a net-casting spider does. The floor warning shows at `Throw` (1.6), as it leaves: "the warning on the floor should be there when the spider launches it, not when is starting to tethering it". Ends on the hang's first frame. Uploaded 2026-11-28 (89509361574488), played on `EBossMoves.WebWind` |
| WebStorm | 7.3 s | coil, reared, the abdomen under, two 2 s spray sweeps, fall, spent |
| ExecuteKill | 9 s | poke, grip, lifted, her head back as she charges silk in her mouth, `Trigger` 2.75 (the last frame the endings share), shot at 2.86, wound shut on her blades by 3.82, drunk through its thread (4.03 to 4.7), swung round her and over her back, on the floor at 6.52, her blades wiped, each put home (2026-12-27; `Assets/effects/noblood/queen/anim/kill_A.py`) |
| ExecuteEscape | 8.3 s | the kill to `Trigger` (0 apart every frame), three shots (the first bursts the silk in her mouth), freed, the player lands, her front blades down one after the other |
| ExecuteWeb | 2.7 s | one web from the tail at a crawling body: abdomen raised behind, the ball swelling on the spinnerets, blades braced in the floor, the tail whipped forward over the head, `Spit` 1.74 at 38 degrees up |
| ExecuteLine | 1.3 s | the line spat, snapped taut, taken onto the left blade; ends on the reel's first frame at its speed |
| ExecuteReel (loop) | 1.6 s | hauling the bound body in hand over hand (below), six feet planted |
| ExecuteStalk (loop) | 4.8 s | leaning in over a body, jaws parting slowly, fangs worked in turn; upper body only (`LeavesLegs`). Hungry but composed (drool is the T-Rex's). Not yet judged by the user |
| Intro | 12.0 s | the descent on its silk, the study, the sharpening, the coil, reared and screeching (the game slows at 8.2), four blades into the floor, the jaws' snap; ends on the Idle at `IdleAt` 0.42 |

### Leg techniques (all in `spider_clips.py`)

- **A raised leg is turned up at the femur (`lift`), never aimed at a point in the air** (aimed high, the knee hung
  into the body and flipped at 370 studs/s). A raised blade's `lift` stays near 1.15 (at 1.6 the front femurs meet over
  the head).
- **A leg thrown at the sky is opened at the knee** (`RAISED_OPEN`), or the pose is wide, not tall.
- **Planted blades are kept on the floor** (`keep_blades`, lower joints turned just enough, smoothed in time).
- **A leg can be twisted about its hip-to-tip line** (`twist`: the tip stays, the knee swings round it).
- **The front coxae's swing can be held back** (`hold`, `solve_leg_held`), or a leg reaching the middle carries its
  femur into the skull.
- **Blades touching are solved, not guessed** (`sharpen_offsets`: the least offset keeping the surfaces 0.06 apart,
  searched from outside in, smoothed, never closer).
- **Feet off a body that turns** uncurl in the body's frame, then reach their rest spots in an arc, front pair first.
- **Legs are gathered by curling the lower joints, not by pulling the tips in** (tips under the body sent knees over
  the spine).
- **Legs already curled cannot clench**: a coil over curled legs is the body's; the legs' part is the contrast after,
  thrown open past rest.
- **The hind legs brace before a rear-up** (left on their spots, knees met as the body pitched 50 degrees); reared and
  turned, brace wider and twist the last pair's knees apart.
- **Up in the air a blade still has a floor under it**: `spiderLegs` takes any blade under 10 studs in the clip's
  frame toward the real floor (`GROUND_REACH`), so a clip in the air keeps its blades above that.

**Motion and beats**

- **A body's tracks never stop between beats** (`flow`): keys joined by a monotone cubic; an ease on a key is a beat
  reached at rest (`in2` a blow, `out` a burst). Easing every key in and out stopped the body dead on each one.
- **No beat waits for the one before** ("it feels robotic: first one movement, then another, like in phases", said of
  a clip whose every track already flowed: the stops were BETWEEN tracks). Each phase starts on the last one's
  overshoot. Check: the speed of thorax, abdomen and a raised blade every 0.1 s, and no row with all near still.
- **A blow starts from where the limb WAS, not where the body carries it now** (aimed from carried spots, the slam's
  blades dipped under the floor).
- **A pose between two clips is worked out, not typed twice** (the flight's first key is the Crouch's pose at `Leave`,
  its last each tip over its landing spot).
- **A hanging mass needs room to swing through** (the body hops as the abdomen passes under).
- **A part turned level with the floor on a pitched parent** is turned in the world's frame taken into the parent's
  (`Rt.T @ turn @ Rt @ pitch`).
- **A body hung from a point is posed first and moved onto the point after** (`tail_tip`), so it swings off the waist
  as a whip from the line down.
- **A throw lets go where the hand is GOING at the target, not where the limb points** (`web_blade`): one bent stroke,
  `Throw` the frame the tips' velocity is level ahead. Print the tips' speed and bearing round the release before
  rendering. From the tail the same (`SNARE_SPIT`: 38 degrees up against the arc's 39).
- **What a thing is thrown is made first, where it can be seen** ("it should tether it first, not just spawn it from
  nothing ... going from a little ball to a bigger one and then launching it"): a second of winding, the tips circling
  the ball half a turn apart so their middle IS the ball, wide enough to read from the floor (1.2-1.9 studs), the
  squeeze the same on both sides.
- **A word in a request is read back before it is built on** ("tethering" was taken for a line tied to the target; it
  meant winding the silk). One sentence of "I read this as ..." is cheaper than a take.
- **The same thing thrown from another place is the same code** ("you should reuse the same code from it"): the
  execution's net flies on `spiderFx`'s `netCenter` and `BossesCore.WebDelay`, number for number.
- **Tidying a clip's code moves nothing, and that is proved**: every frame's skin saved before and compared after (0).

**Holding, biting and hauling**

- **Holding something**: the held body's track is authored first, the blades' tips are grip points in ITS frame, and
  the legs are solved onto them (with `twist` and `hold`, closing like tongs): exact by construction.
- **A bite is the mouth going to the thing, then the thing going with the mouth**: from the lunge's end its place
  is solved from a point between the fangs, so it cannot miss the jaws.
- **What is swung on a thread is one act, never the way up played back** (the user, of the first slam: "it seems like a reverse movement
  instead of something made for that thing"): hips first, the cocoon last, round her side and over her back, and she comes out of it
  slowly, one blade home after the other ("too fast, not smooth at all").
- **Two endings off one opening**: the second returns the first's pose up to the trigger, then its own (the trigger
  pose let go, with its own motion on top), blended over 0.15 s; prove every frame to the trigger 0 apart.
- **A hand-over-hand haul: the blade goes to the line, never the line to the blade** ("it snaps onto it instead of the
  leg grabbing it smoothly"):
  - **The line is one function of time** (`reel_travel`); a blade arrives already moving at the line's pace (a Hermite
    ending on the take point with that speed), as a hand matches a rope.
  - **Where the blades work it the line is level** at the body's ankle height (0.85), so the take point is on the line
    whatever the body's distance.
  - **A blade lets go on the line it leaves** (lifting its part toward the jaws on the straight line to the other
    blade's tip). Each blade has the line for 0.64 of the loop.
  - **The first take goes to where the line is then**, at rest, and presses it down: the line bends from zero.
  - **Prove it**: `snare_preview.py` prints each tip's distance from the drawn line the frame before it takes it (0.02-
    0.06). A tip reaching x = 0 swings its coxa round: hold it back (`hold` 0.7+) or check `head_clear`.
  - **The body is where its ankles are**, on the line; its torso swings about them.
- **A clip that hands over to a loop is blended into the loop read at negative time** (`reel_pose(t - LINE_LEN)`).
- **A whole staging is one baked action** (`snare_preview.py`), with `blend` over each seam: switching actions frame by
  frame pops where the game blends.

### What the user corrected

1. **An Intro's descent is a spider on a thread**: nose-down under the spinnerets, legs drawn in, levelling only as it
   reaches the floor (lowered level it read as floating).
2. **Its show is its own, clever where the T-Rex is brute**: it studies the players (the whole body turns: a spider has
   no neck, and a turned head opened a gap onto the dark core), sharpens its blades, salutes and clicks its fangs.
3. **A touch of the blades is a knife sharpening**: one drawn down the other, heel to tip, in turns.
4. **Coming together is never a snap**: blades rise and cross over about half a second each.
5. **A death threat is aggressive, not fast**: the threat is the pose (looming, head down, jaws bared); slow heavy
   draws the body follows through (0.13 s jolts read "too robotic").
6. **Legs never sit on top of the head, or in it**: a vertex count passed a femur through the skull; check surfaces
   with `head_clear.py` every frame.
7. **A flight is not a loop** ("the fly loop looks really strange": a house-sized body hanging level, pedalling): a
   leap has a start, a top and an end, each its own pose (hind legs trailing off the push, nose up; everything
   gathered at the top; legs fanned wide and blades cocked coming down, blades reaching the floor first). The clip is
   the whole flight in 1 s played at `1 / seconds`, so the beats sit on the arc at any distance. Abdomen and tail trail
   every turn: the late weight reads as big.
8. **An intro needs its roar, and a bow is not one** ("doesn't have the epic factor like the T-Rex's roar to the sky",
   "a little rough"): the silhouette has to change. Her threat: coiled low, blades planted wide, then up on four hind
   legs at 50 degrees, four blades straight at the sky (24 studs), jaws open, a trembling screech swept across the
   players, then all four blades into the floor and the jaws snapped. A dead hang in the delivered descent became the
   silk taking her weight (`silk_bob`).
9. **A fold can go too far** ("it maybe tilts too much the back part of its body"): 114 degrees at the waist read as
   broken; 92.
10. **"Like in phases"**: see "No beat waits for the one before".
11. **Each boss has its own gestures** ("it should not do the little upwards movement with its head after tearing it
    off, that's something the T-Rex does"): before giving a boss a beat, check it is not another's.
12. **The player's body is R6, and R6 moves its own way** ("in a snap", "too realistic", "still looks strange"):
    section 20. A physics dangle chatters, a limb turned straight to its opposite flips in a few frames, and a crouch
    with the legs hung from the hips is wrong for this body.

### Before showing: what `measure` must read

- Planted tips slide 0.000000 a frame; nothing under the floor but a blade on it or stuck in it (to -0.3).
- `head_clear.hits` empty on every frame of every clip; leg gaps (front pair, neighbours) not far under rest.
- Fastest point per 0.25 s with its owner: no lone spike; loops seam 0.
- Hand-overs: first and last frames against the stance or the clip they meet.
- Look at the poses (a matplotlib three-view of the skinned triangles is quick), then the renders, close where blades
  meet.
- A clip the game carries through the air has no floor in its own frame: check its lowest point against the arc's
  height at each share of the SHORTEST leap (14 studs).

### A clip with a second body in it (2026-11-27: the executions)

How games pair two bodies: two clips started by one trigger is enough while each carries its own weight; when one
CARRIES the other, the carried one's root is attached to a sync bone on the carrier and still plays its own clip for
its limbs (welding the victim's root to the attacker's hand breaks when one dies). Ours: a `Victim` bone on the boss,
animated with her clips, and the avatar, a client puppet with no physics, placed on it each frame and playing its own
R6 clip. The previews bake the body as boxes beside the rig: build the clip and `victim.py`'s boxes into a COPY of
`Spider.blend` (both `run_name="bake"` builds), save, then `SPIDER_CLOSE=1 render.py`.

Checks on top of `measure`: the tips against their grip points while they hold (0), the two endings' skins up to the
trigger (0), each limb's fastest turn in the torso's frame, the feet's lowest corners and planted slide.

**The body awake (2026-11-28).** The body crawls, is bound and hauled in, and fights until the silk is on it.

- **Acted where it is awake, simulated where it is not** (`victim.py`'s `acting`): bound to the trigger, limp
  pendulums from there (each starting from the acted pose), awake from the trigger in the escape. An acted limb is
  kept off the floor by turning it up the least that clears its far end (`floored`).
- **The head turns about its own length too** (`spin`); previews draw a dark strip on its front so a box's gaze reads.
- **The burst** (curled in to thrown wide) is a pose change in 0.1 s, inside what the R6 reference does for a few
  frames (section 20). The gun comes out as the hand comes in off the burst (0.34 s after), the first shot 0.78 s
  after it: at half a second the draw was a snap.
- **An arm is kept out of the head by where it hangs from, never by how it is turned** ("the arms of the player are
  going inside the character head", then of a fix: "twisting a lot, doing an axial rotation that is not really
  possible ... it doesn't even have movements to move forward with the arms like before"):
  - An R6 arm hangs from its INNER edge half a stud under its top; raised overhead by its side it is turned half round,
    laying its box over the head; straight out its top corner swings under the head.
  - Wrong fix: turning it "through the front first" (a bad direction straight out sideways, so the box spun about its
    own length).
  - What holds: the least turn (it never spins a limb about its own length), taken from straight out to the arm's side
    for arms working over the floor (`reach_R`), and the arm leaves its shoulder instead (`arm_slide`: a stud when its
    outer face turns to the body overhead, 0.55 straight out), as a leg leaves its hip.
  - **Measure the thing a fix could break as well as the thing it fixes**: arm in the head (0.10 at most, 6 frames)
    AND each arm's turn about its own length (150 degrees a second at most).
- **The crawl is one clip for every boss** (`Assets/animations/Executions/crawl.py`, `Crawl.rbxm`). The clips from
  before the scene pose the Torso too (`body_loops.py`): the game moves a root flat over the floor and the clip heaves,
  rolls and winds the torso on it. Crawling, an arm goes out round its side and is planted far ahead, never over the
  top or through the floor (here the front IS the floor); one leg drawn up and pushing, the other dragged; the torso
  heaves on each pull, rolls 14 degrees toward the reaching arm, winds 11. Hauled, each hand is set down by its
  shoulder and held while the body is drawn away, until it tears loose. From above is the view that shows a body on
  its front, and a sheet of stills does not show an arm spinning about itself: that takes the number or the video.
- Checked before rendering: every box's lowest corner, each limb's fastest turn in the torso's frame. Fixes it found:
  a fall tips over its feet (pivoting about the middle put the legs under the floor), a rolled body rides up by the
  sine of the roll.
- **Render frames fill the temp volume** (four passes of ~3,200 frames, the fifth hung with no error): copy each run's
  videos out and delete its frames before the next.

**The crawl and the snare in the game (2026-11-28; played through a probe as numbers, not seen).**

- **A body's place before the scene is a function of the clock, never a sum of frames**: `BossesCore.CrawlDistance`
  on both sides, the haul's travel as running sums built once (`Execution`'s `haulOf`). The server stands the boss and
  aims the net from it with no message a frame, and a pause or slow motion holds both.
- **The clips from before the scene are driven, not played**: speed 0, `TimePosition` written a frame (the crawl's
  clock less its cut's start, wrapped; the haul on the reel's clock, so a hand lands every 0.8 s as her blades take
  the line).
- **Their root is flat on the floor, moved by the game** (an R6 root's up is the head's way and its look is down:
  `CFrame.fromMatrix(at, heading:Cross(UP), heading, UP)`), following the floor under it. Hauled, the root is 2.85
  ahead of the ankles the line holds, so nothing jumps as the line takes it.
- **Her clips are staged off one word** (`EExecutionStages.Snare`), each played over the last with a 0.3 s blend, the
  net's flight by her Brood's own rule (`BossesCore.NetFlight`).
- **The scene takes a body that is still moving**: its root eased from where it is onto the `Victim` bone.
- **A staged run of clips keeps its moments in one record** (`Execution`'s `TSnared`), worked out once (the first
  build had four copies of one sum).
- **A beat that repeats while something moves stops when it stops** (hands still set down after the body lay still: a
  Drag heard on nothing).
- **Clips set in the place are gone if Studio is closed unsaved**, and the old ids play with no error:
  `place_build.py clips` points every execution clip at its id again (its table beside `fbx/ids.json`).
- Read back over five runs: the crawl wrapping every 2.2 s, the body's root within 0.1 of the scene's spot as the kill
  starts, the escape's limbs taking over on time.

**As built (2026-11-27; played in Studio through a probe, not seen).**

- **The bone**: `Victim` under `Root`, made by the bake's `build` when the file has none and given a sliver of skin by
  `export.py` (as the `Tip` bones are) so it survives the upload. Its deform turns from the WORLD's axes
  (`victim_basis`), so in game its `TransformedWorldCFrame` IS an R6 Torso's CFrame (read back 0.0 apart).
- **Left is right**: a body facing the boss has its +X on its LEFT, and Roblox holds a tool in the right. `victim.py`
  authors the limbs in a mirror. Check a body's handedness against its facing before posing it.
- **The R6 clip**: each joint's `Transform` is `C0^-1 * (the part against the Torso) * C1`, Blender's (x, y, z) as
  Roblox's (-x, z, y), 30 keys a second, leg slides off the hips kept as translation. A KeyframeSequence built in lune
  (`r6_rbxm.luau`: Keyframe > `HumanoidRootPart` > `Torso`, both weight 0, > the limbs) uploads as an Animation and
  loads at full length. No Torso pose: the bone is the Torso.
- **Two whole clips, not an opening and two endings**: the client plays the kill and, told the ending 0.3 s before the
  trigger, starts the escape at the kill's `TimePosition` with no fade. The same for the body's limbs.
- **The limbs never drift**: the body's track is held at speed 0 and its `TimePosition` written from the boss's track
  every frame.
- **The rig's blend moves the bone too** (`inertialBlend` blends every bone): the body is taken onto the bone only
  after the blend (0.35-0.75 s).

**The scene's camera, after two rounds with the user (2026-11-27).** "The change of the camera is done the moment it
explodes, it's too fast", "less fast changes, more focused on smooth movements", "still feel rough", "robotic", and of a
shot following the thrown body, "too much importance to the throw".

- **A cut never lands on the beat it is for.** Be on the subject before it happens and hold after; better, no cut.
- **Keep the subject in the middle and let the lesser thing leave the frame.**
- **Eased key to key is rough however few the cuts** (an eased key stops the camera; a uniform Catmull-Rom ignores how
  long each stretch lasts). The executions follow `Client/Utils/cameraPath`: a cubic spline in time through each
  shot's keys, followed through a critically damped spring read a little ahead; a cut puts the spring on the new shot
  at its own speed. `camera_curves.py` is the same path for renders. The Intro stays on the game's own curve (the user
  preferred it unsmoothed).
- **Shots are chosen from rendered variants, not changed in the game first** (`camera_variants.py`; now section 21's).
- **A scripted camera takes a blow's kick as well as its shake**, and the player being finished feels each beat in
  full: their shake is thrown at where their body lies.
- **Two endings, one opening, one curve**: both endings' shots open on the same keys, and the spring carries the view
  from one to the other when the server says.
- **When the view goes back**: on an escape at `StandAt`; on a kill at the last shot's last key, and from the moment
  the scene's body is gone a revive is an ordinary one (before that, a late revive was taken for an escape).
- **A body copied from an avatar pivots on its Head** (a description body's PrimaryPart): set the copy's PrimaryPart
  to its root before crumbling it, or the pile and the revive's camera go where the jaws held the head. When a fix
  changes nothing, the value it reads is the suspect.
- **Copy each render into `preview/` as it finishes**: a restart wiped `/tmp` with five renders under way.

### Changing a clip on the same rig (2026-11-27: the Pounce, the Intro)

1. Write it in `spider_clips.py`, `measure` it, look at the poses, bake into a COPY of `Spider.blend` and render from
   the copy: nothing reaches the user's open file while it is wrong.
2. Render what the game will show, not the clip at the origin (`pounce_preview.py` carries the rig on the leap's arc,
   `intro_cam.py` films through the game's shots); the clip alone hid a level body riding a 15-stud arc.
3. Keep the take being replaced: rename its renders `<Clip>_vN` first.
4. When it is right, bake into the user's open Blender (pop the modules, `runpy` the build), put the Rig's shown action
   back, save a copy for the export (`save_as_mainfile(copy=True)`), and leave the open file unsaved: it holds their
   work.
5. `export.py -- <out> <Clip> ...` writes only the named clips. Check the rig did not move since the last upload (bone
   heads against the last backup: all 0), or every clip goes again.
6. Upload each as an Animation, set its `AnimationId` with the playtest stopped, write the ids to `fbx/ids.json` and
   `Assets/README.md`, copy the FBXs to `fbx/`, run `spider_clips.py json`, and change whatever names the clip's length
   or beats: `Data/Enemies/SpiderQueen.luau`, `BossIntroController`'s `SPIDER`, `BossesCore.INTRO_SHOTS`, and the
   effects preview (`Assets/effects/spider/preview_spider.luau`, its README table).
7. Tidying the script afterwards: prove every frame's skin unchanged (0) instead of uploading again.

The renders hide every object but the spider's mesh (the `.blend` also holds its young and its sacs).

### Reading a clip back in a playtest

A throwaway probe prints what plays (Architecture.md, "Studio, playtests and probes", for where a probe goes); server calls go
through `execute_luau` on the Server.

- **Its tracks**: every Animator under the boss's Model, `GetPlayingAnimationTracks()` each `PreRender`, by
  `track.Animation.Name`: `Length` (proves the new upload is loaded), `Speed`, start and stop `TimePosition`, how long
  it played. A track seen one frame and gone is a clip something stopped.
- **Its body**: the `Root` bone's `TransformedWorldCFrame` (a Y of 16777216 is the parking spot), the `Thorax` in
  Root's frame for a pitch.
- **Its cues**: wrap `spiderSounds.Play` on the module table (by the `PlayerScripts` path) and print each with the
  clip's `TimePosition`.
- **What the server sent, in order**: wrap `Network.Server.Bosses.Move.FireAll` (and `.Execution.FireAll`), guarded by
  a `_G` flag against double wrapping, printing each move by its `EBossMoves` name with `time()`.
- **Bringing the boss**: `boss SpiderQueen` in the console soon after joining can do nothing with no error (the run is
  not ready). From the server: `BossIntroService.Arrive(id, scale)` (it yields: `task.spawn` it) then
  `RoundService.HoldForBoss(entity)`, and `BossService.ForceNext("pounce")` for a move. Move the character with
  `PivotTo` from the server for the longest leap (70 studs) or to put the boss's turns in play (100-120 degrees off
  its face at 30 studs, every few seconds).
- **An execution, end to end** (the order that worked three times): wait about 55 s (a boss brought at 31 s came up on
  the server and never on the client, and a lone idle player is downed by then, so `Arrive` answers nil "nobody
  standing"); `RoundService.Stop()`, `UpgradesService.ResetRun()`, `EnemiesService.ClearAll()`,
  `CharacterService.Revive(player)` if down; `BossIntroService.Arrive(101, 1)`; 15 s for the intro; then
  `BossService.Execute(player)` in a loop until `CharacterService.IsAlive` is false (it answers true whether or not the
  kill landed, and nothing is hurt while `TimeCore.IsCutscene`); `Revive` 4 s after the down for the escape. Read the
  `Execute*`, `Walk` and `Idle` tracks and speeds, the body's root against the `Victim` bone, Root's speed over the
  floor (a walk at the wrong clip speed slides), a point on the jaw against the floor, `Workspace.ReviveBricks`.
- **Keep every server call's wait at 15 s or less** and none in a playtest's first seconds: one that times out may not
  have run, and later playtests after one never brought the boss on (cause not found): stop and start again.
- **A lone player's execution can end the run before the scene** (2026-11-28, cause not found: the kill restarted the
  run and the boss went with it). Use a second player standing, or the first kill of a fresh playtest; one ending a
  playtest.

### In the game (2026-11-26)

- **Exported and uploaded** by `anim/export.py` (headless on a COPY: the Mirror applied, the mesh split by material
  into `Bone`, `Neon`, `Steel` and `Dark`, a 0.03-stud sliver at each `Tip` weighted to it so the importer keeps the
  bone), through the T-Rex's exporter. Ids in `fbx/ids.json` and `Assets/README.md`; the place's rig: Models.md
  section 16.
- **Since 2026-12-12 the game plays the 49-bone rig's clips** (`pixel/fbx/ids.json`, all 23 uploaded again; Models.md
  section 16, Textures.md's Spider Queen sub-heading): where a clip bent a `Metatarsus` the blade takes its turn
  (`pixel/cut_bones.py`), and the Death was settled again for the pieces that grew. The ids below and in
  `fbx/ids.json` are the 70-bone rig's, kept as the record.
- **Coordinates**: the game's body frame is +X its left, +Z ahead; a `.blend` spot (x, y) is (-x, y) there, converted
  once in `Data/Enemies/SpiderQueen.luau`. Played at the `.blend`'s size.
- **The IK plants every foot the frame it takes the legs back from a clip**, under the body as it stands then. A
  clip's first and last frames are the IK's stance, so planting there moves nothing; legs shuffling at a clip's end
  mean its last pose is off the stance.
- **The walk is `Client/Utils/spiderLegs`**: each blade planted, two groups of four stepping in turn, a step half a
  stride at the body's speed, the floor raycast under each new spot, the thorax riding the feet. The leg is solved as
  `solve_leg` does (checked headless to 0.000002 studs). Standing still, any foot off its rest spot steps home.
- **The hand-over**: `EnemiesController.stepLegs` runs after the Animator and the blends; the legs are the IK's while
  the Idle alone plays and the clips' otherwise, eased 0.25 s each way. A one-shot a blend cut is still in
  `playingTracks`: ask the track `IsPlaying`.
- **A clip stands on the floor the body is on** ("on a pyramid with all its legs in perfect position, the moment it
  starts attacking it loses that"): under a clip the thorax rides the floor under the legs, and a blade near the clip's
  flat floor is kept that far over the real one, fading out by 10 studs up. The leg is not solved again from rest (the
  knee opened or closed in the clip's plane, `settle`). A body carried through the air says so (`spiderLegs.Fly`), or
  its legs reach for the floor it left. The Death is still flat. Checked headless, not yet played. A remembered pose
  is trusted as "ours" only on the frame after it was written (a stale one caused the bug).
- **The Pounce**: the server moves Root on `BossesCore.LeapPoint`, the client drives the same; `PounceAir` at
  `PounceFlightLength / seconds`, `PounceLand` cut in on the landing. The driver holds the body on its landing spot
  0.5 s more (`LAND_HOLD`): no position streams during the flight, and a leap of a second or more was parked with its
  landing clip stopped on its first frame. Only the probe showed it.
- **A clip for a move of no fixed length is authored at one length and played at `length / seconds`**, its last pose
  held 0.2 s past the end. A loop is for a motion that repeats; a leap, fall or throw is one motion however long.
- **The Brood**: BroodRise, BroodHang looping, BroodDrop timed to the landing the server sends; the silk drawn from
  `BroodThread` to the spinnerets.
- **Her young** (`Spiderling`) are their own rig with their own clips and no IK (Models.md section 16,
  `spiderling_clips.py`): a Walk whose feet are solved to the body's speed, a Bite landing at `ATTACK_CLIP_IMPACT`.
  The game's rig has 16 of its 23 bones since 2026-12-13 (the lean painted one: no clip keys a `Tarsus`, and the
  shell's 0.13 studs on the belly went with `Shell`; its four clips went up again without those tracks). The egg's
  has 16 of 18: `Sac` held no skin, so the whole egg's sway is in each plate's own curves under `Root`, and the yolk
  is still. **Its Idle was made again from a law of time, never edited**: `build_egg.moves(t, at)` gives each bone's
  rigid move, the flat rig's `idle` keys from it, and `pixel/young/young.py` keys the cut rig from the same law
  (Textures.md, "The young leaned for their paint").
- **The Intro**: its shots (`BossesCore.INTRO_SHOTS.Spider`, framed with `intro_cam.py`) and beats
  (`BossIntroController`'s `SPIDER`): thread, touchdowns, sharpening sparks where the blades meet each frame, the
  coil, the screech (jolt, flash, the core flushed, a glint on each raised blade), the slam, the snap. Open: its
  screech is the T-Rex's roar standing in until its own voice has had a listening round.
- **The executions** (`BossService`'s Execution section, `BossController/Execution`, `TEnemyExecution`): every client
  copies the body (`copyCharacter`) and from the scene's start stands its root on the `Victim` bone with its limbs on
  `Animations.Executions.Spider.Kill` / `.Escape`. The server walks her to 13.4 studs from the body (a pounce when
  that is not a short clear line), starts the clip and settles the ending 0.3 s before the trigger. Kill: the body
  is wound in a cocoon (unseen in it), which bursts into the pile where she slams it, and she heals 10%. Escape: the held gun
  fires three times into her mouth, the scene's body lands and is blended onto the new one over 0.3 s, then swapped.
  Console: `execute`, then `revive` before she lets the web go.
- **Two bugs only a playtest showed**: the match's death listener ran before the boss's and ended the run (now
  deferred; a claimed body is not down for good), and an escaping player's new body arrived before the word that the
  ending was the escape (a new body of a player whose body a scene holds is now taken without waiting).

As built: 14 clips plus the Death; exported, uploaded and played in Studio on 2026-11-26 (every move forced once,
one player).

---

## 20. How R6 movement clips move (studied 2026-11-27, for the execution's player)

Six clips of an R6 movement kit (run, land, fall, jump, crouch walk, idle) read out as body measures with a lune
script, kept with the tools in `Assets/animations/R6Reference/` (its README has the commands). **Studied, not copied:
no pose or timing of theirs is in our clips.**

| Clip | Torso | Legs | Arms | Head |
| --- | --- | --- | --- | --- |
| Run (0.67 s loop) | leans 34 to 39 degrees, bobs 0.35 to 0.74 studs low twice a cycle, twists 11 each way | swing 95 to -84, slid up to 1.6 studs | 138 to -60 | -12 to -18: held back against the lean, eyes ahead |
| Land (0.47 s) | drops 1.18 studs in 0.1 s and comes 0.4 ahead; the lean after (0 at the hit, 42 at 0.2 s), held to 0.32 s, then up slowly | stay standing full length where they stood, one upright, one leaning 26; the torso sinks over them | from up behind and wide down to hang beside the legs, hands on the floor ahead at 0.22 s | thrown down a beat after (80 degrees at 0.22 s), up before the torso |
| Fall (0.78 s loop) | leans 7 to 15, breathing | one back 15 and slid up 1.1, one ahead 15 to 25 | out sideways (about 80) and up (150 to 180), flapping, each on its own beat | 1 to 9 |
| Jump (0.3 s) | back 5 first, then forward 7 | one slid up 1.0 then the other | back 16, then swept out to 78 | back 14, then forward 9 |
| Crouch walk (1.15 s loop) | 0.67 low, leans 21, rolls 5 each way | 32 to -55, slid 0.4 to 1.3 | one level across the front, one hanging out 26 | -7 |
| Idle (5 s loop) | sinks 0.08 and back | 3 back, 5 out | 7 back, 5 out | 3 to 5 |

What that says about posing an R6 body:

- **The torso does the acting**: it leans 20 to 40 degrees, drops over a stud, bobs and twists. Limbs follow it.
- **Legs leave their hips** (up to 1.6 studs): that is the knee. In the air a leg is drawn up along its own length. On
  the floor the legs stay standing full length where they stood and the torso sinks down over them.
- **Arms go out to the sides**, not only front and back, and far (80 degrees out in the fall).
- **The two sides never mirror**: one leg slid up and back, the other ahead; arms on different beats.
- **A blow is taken in order**: the drop, then the lean, then the limbs thrown, then the head, peaks a tenth of a
  second apart.
- **It is fast and dense**: 60 keys a second, arms at 1,400 to 2,400 degrees a second for a few frames, the drop at 21
  studs a second. What reads as smooth is the order and the follow-through, not slowness.
- **The head works against the torso** to keep looking where the body is going.

**Read a reference clip as drawings and in world space, not as joint angles.** A table of angles in each joint's own
frame took the legs for hanging from the hips, so our first landing had them sticking out behind the torso (sent back
twice). Every part's box drawn from the side and the front for each key, ours beside theirs, showed it at once.

The execution's escape (`anim/victim.py`, `awake`) is built on this: the torso dropped 1.1 studs in an eighth of a
second with its lean after, the legs `planted` where they land, the free hand on the floor ahead, the gun arm thrown
back and out, the head down and then up at the boss before the body.

## 21. Execution cameras, first person and the slow motion (both bosses, 2026-11-28/29)

The camera of the scene a player being finished watches. The picks are in the game (`BossesCore.EXECUTION_SHOTS`,
`EXECUTION_SLOW`); first person and the daze are previews only.

### Films of the real scene, not Blender boxes

The effects previews record each execution in ror (`Assets/effects/trex/preview/<kill|escape>`, the Spider's in
`Assets/sounds/Review/SpiderQueen/film/<kill|escape>`). `ror video <record>/scene.rbxm --playback <fixed playback>
--camera-track <file> --times <file>` plays one back through ANY camera in seconds with every effect, the sounds mixed
from the same record (`Assets/effects/trex/mix_sounds.py`). In `Assets/models/Bosses/`: `execution_variants.py` (the
library: `Recording` for any bone at any scene second, the game's camera path, shakes and kicks (`Juice`), `Slow`,
`report` for where mouth, head and body sit on screen, `luau` for a variant's keys as BossesCore lines),
`execution_first_person.py` (`Pick`, `Squad`, `FirstPerson`), `compare_variants.sh` (labelled grids), and
`../../effects/trex/bake_clip_rbxmx.py` (a changed T-Rex clip as a KeyframeSequence ror plays: bake into a folder of
its own mounted as `Anims`, since two sequences of one name cannot be told apart; `TREX_RECORDS=<folder>`). Env:
`ROR_ROBLOX_CONTENT`, `VARIANTS_SCRATCH`, `ROR_REE`.

### ror facts this cost

- `--times <json>` draws exactly those moments, one frame each: slow motion and hit-stops are a list of times, the
  camera track keyed by the same times (strictly rising: a frozen clock steps by 1e-5).
- A recording's `motion` keys can be edited (a part moved 500 under the world hides it); an `actions` `set`
  `{"Transparency": 0.75}` shows it see-through. `--background transparent --format png` gives RGBA frames for an
  overlay.
- `ffmpeg -vf "select=...,fps=N"` repeats the last frame across a gap: `fps` FIRST, then `select`.

### The user's picks and corrections

- **Third person: the Spider Queen's A (profile), the T-Rex's B (ride the throw), each for both endings.** B was sent
  back once: "the camera went below the floor" (two keys 0.3 s apart from y 3 to 11 made the spline dip: add a key
  between) and "a little more distance from the player". Every view keeps its eye above the floor.
- **Lay the game's shakes and kicks on every render.** **An escape ends on the player's own camera**
  (`CameraController.ReturnPose`).
- **A letter is one idea for both endings**: kill and escape share keys up to the Trigger (the client learns the
  ending 0.3 s before it), so they are picked as pairs.
- **What blocks a shot** (the body held before her face, her blade across it, a skull close up): read the
  recording's bone tracks (`Recording.at`) before keying, then `report`.

### Slow motion for everybody (in the game)

- Slowing only the scene and running it fast after to catch up was sent back ("it also speeds up"). The slow motion is
  the MATCH's time scale (`TimeService.SlowMotion`, mirrored to every client): nothing catches up, everybody slows on
  the same beats. `BossesCore.EXECUTION_SLOW[set]` holds `Open`, `Kill`, `Escape` beats; one already holding keeps the
  slower scale and the later end.
- What follows the scale: the enemies' clock and clips (`rescaleClips`), the scene's clock and camera, bosses' and
  abilities' effects, the local body's walk, jump and gravity, the brick pile, and the mix, dulled while slowed
  (`SoundsCore.SetDulled`, never while stopped). **Not yet**: sounds' pitch, shot effects, impact sparks, damage
  numbers.

### First person (previews only)

Asked: a player who died in first person stays in it, "like the fnaf death screens", black when the head is burst or
the body eaten; escapes stay in first person.

- **The eye** is the scene body's Head on a stiff spring; **the aim** glides to a target per beat and never turns faster
  than 170 degrees a second (faster read as a snap). Where the head is inside a mouth the eye is kept out of it along
  the line from the mouth (`eye_out`), eased in over 0.4 s.
- **Before the stamp, look back level at his feet**: looking up at his head "makes it feel like he is already flying".
- **The body** is out of its own view but **seen through (0.75)** while her blades hold it (or they seem to grab
  something in front of the head).
- **The arms only while crawling or holding the gun or the bomb** ("not needed when the character is grabbed"), low and
  out, on a critically damped spring lagging the view's turns; no blends on a timer, no noise wobble ("too robotic").
- **Dazed** (the user's idea): climbs with each blow and fades; blur, double vision, a darker greyer picture, an edge
  tunnel that also closes with turning speed (the measured cure for motion sickness), heard under water; a big blow
  rings, the blast whites out. Capped at 0.8: at 1 nothing reads. **The death**: two frames of dark red, then black,
  the sounds going on.

### The T-Rex's clips fixed (uploaded 2026-11-29)

- **Kill: the body came down through his upper jaw.** Pushing the body out round the snout was rejected ("pretty
  obvious that you're moving it roughly"): **a fall keeps its arc; what gives is what it lands on** (section 16). He
  tips his head back and opens less (`X_MEET`). Measure the body's angle off the maw against the palate and jaw lines
  frame by frame before rendering. Escape: the jaws opened more for the hold (`E_ROOM`), `victim.py`'s `brace` under the
  upper teeth.
- **Read which video a screenshot is from** (its label): the "escape" complaint was the kill.
- Ids in `fbx/ids.json` and `Assets/README.md`, set on the Game place's `Animations.Enemies.TRex` and
  `Animations.Executions.TRex`. Recipe: bake into a COPY of `TRex.blend` (`trex_clips.py` as `bake`), `export.py`,
  `victim.py r6` then `r6_rbxm.luau`, `victim.py bomb`, upload. Open: fetch the new uploads into
  `Assets/effects/trex/preview/rig/anims`.

## 22. A swing in code: keys and a spring (the Spatula, 2026-12-02)

`src/Global/Client/Utils/spatulaMotion.luau` swings with no clip: pure code the body, first person and the ror
preview pose from the same numbers. This is the pattern every code-posed weapon after it follows.

- **A swing is keys** (the palm's place, the blade's tip and face, at shares of the swing's time) **and the hand rides
  a stiff spring after them** (rate 42, damping 0.72: a little under critical, so it carries through). A swing begins
  from wherever the hand is, so one caught by the next turns into it.
- **The keys**: a quick draw back (a tenth of the swing), a fast strike through the front, a slower way home.
  Forehand and backhand take turns; the big move is its own keys.
- **A faster gun plays the same keys faster** (the interval), never other keys.
- **What times off the swing is the motion's**: `ImpactAfter` (the smack's effects) and `IsCutting` (when its trail is
  lit, VFX.md 30).
- **Keys pass through each other, never ease to a stop at each**: a smoothstep a segment stops the motion dead on
  every key, a jump a spring cannot hide. A cubic through the keys (each key's speed the mean of its two sides', still
  at the start and at rest) keeps the speed. **A hand is fixed to the thing it holds**: a hand worked out each frame
  (the wall's point nearest the shoulder) slides round it when it turns and the arm snaps after. **Measure the arm's
  turn a frame before tuning** (a lune run of the pure module at 60 frames a second): a smooth move rises and falls a
  few degrees a frame; a snap is one frame of ten.

## 23. A staff held upright, cast and raised in code (the Lightning Staff, 2026-12-02)

`src/Global/Client/Utils/staffMotion.luau`, section 22's method; `StaffController` writes it (the right arm reached at
the palm after the Animator, the grip weld, first person's Poser).

- **Held as a staff, not a gun** (the user: "like a gun instead of an actual staff"): the palm at the right hip, the
  staff upright leaning a little ahead, swaying (the reference pack's hold has no turn).
- **A cast is a jab**: the head tipped at the target and the palm pushed forward in 0.04 s, held, home by 0.35 s
  (shares of 0.5 s, faster with a Fire Rate card).
- **The thunder strike is a raise and a slam on its beat**: raised by 0.12 s, held while the crystals gather, brought
  down by 0.33 s as the bolt lands at the data's 0.3 s. Its keys are its own seconds, never sped up.
- First person draws the same frame off an eye pushed 2 studs further out than the Spatula's (nearer, the raise filled
  a third of the screen).
- Seen in ror only (`Assets/effects/lightning/preview.sh`: `play`, `staff`, `fp`).

## 24. A box carried on the shoulder, its beat in code (the Boombox, 2026-12-03)

`Client/Utils/boomboxMotion`, posed by `BoomboxController` (third person after the Animator, first person through
`Posers.Shoulder`, Viewmodel.md 15).

- **The carry**: the base on the right shoulder and on the forearm held out level under it; the arm turned about its
  shoulder's line only (`ArmPitch`, `ArmFrame`), so its top face lies flat under the base, never rolled onto a corner
  as a reach to a point turns it.
- **A beat**: keyed lift, pitch and roll on a fast spring (34), peaking at BoomboxCore RELEASE when the speakers punch
  and the ring leaves; the head nods on the same keys (the Neck's Transform after the Animator, put back when the tool
  goes). Cones punch on an ease and back over 0.2 s, never behind their rest.
- **The build and the drop**: with a drop due and a beat within 1.4 s the box eases up 0.32 studs over 0.4 s,
  shivering at 9 Hz; the drop slams it down on a spring 1.6 times as stiff, one bounce. Let go, it settles back.
- **The antenna**: an underdamped spring kicked each beat, held to the 9 degrees its sunk foot allows (Models.md 32).
- Seen in ror only (`Assets/effects/boombox/preview.sh`), on a stand-in body of plain parts.

## 25. A cup shaken and slammed, its dice rattling, in code (the Dice Cup, 2026-12-03)

`Client/Utils/diceMotion`, posed by `DiceController` (first person through `Posers.Cup`, Viewmodel.md 16).

- **The shake is added on top of the keys, not keyed**: jerks side to side at 10 a second over 0.17 s under a sine's
  hump (starts and ends at nothing), riding whatever the keys do.
- **The slam** lands on `DiceCore` RELEASE (0.22 s): out and down, the mouth at the aim, a beat held, back mouth up by
  0.7 s as the new dice drop in (falling, then a hop as they land).
- **The dice rattle on their own Welds** (`diceMotion.Rattle`) on sines of their own beats, so the two never move as
  one, and now and then at rest a short clatter: the cup is never quite still.
- **The gold breathes** (EmissiveStrength) and flares at the slam and as the new dice land; the lucky throw ready, it
  throbs (VFX.md 58).

**"It snaps the player arm instead of going smoothly"**, measured first (a lune run at 60 fps: 11.7 degrees in one
frame at the slam). Three causes, three fixes, now rules for any held thing:

- **A hand holds one spot**: the grip is fixed in the cup's frame (`diceMotion.Tune.GRIP`). Worked out each frame as
  the wall's point nearest the shoulder, it ran round the cup and the arm whipped after it.
- **Keys on a cubic through each other** (`hermite`), not a smoothstep a segment.
- **What drives the arm is slowed**: the cup's tip at TURN_RATE 30 turned it 34 degrees in a frame; at 12 (hand spring
  40, shake 10 a second) the worst frame is 4.2 degrees.
- **The arm blends in when the cup comes out** (ARM_IN_SECONDS 0.25 from the Animator's pose).

Seen in ror (`Assets/effects/dice/preview.sh`) on a stand-in; the real R6 arm and blend in not played. First person's
fist is Viewmodel.md 16's; a grip on another side of the cup was sent back.

## 26. A guitar strummed, in code (the Electric Guitar, 2026-12-03)

`Client/Utils/guitarMotion`, posed by `GuitarController` (both shoulders and the neck; first person through
`Posers.Guitar`, Viewmodel.md 17).

- **The carry**: slung across the front, the strum point at the right hip, the neck raised 25 degrees to the left and
  swung 25 forward off the chest, a slow sway.
- **A strum is a stroke of the pick**, down and up in turn, through the strings on `GuitarCore` STRUM_RELEASE (0.07 s,
  when the wave leaves), home by 0.3 s on a stiff spring (55, 0.7). The guitar jolts on its own looser spring (30,
  0.45), the head bangs, the strings shiver (a decaying 27 Hz sine on their Weld) and the outline flashes as the pick
  crosses, not on the press. The fretting hand changes chord every second strum.
- **The pyro due**: the neck rises and trembles at 11 Hz, the strings buzz, the outline strobes. **The pyro** is a
  windmill: the hand thrown high and slammed through on the release, the neck thrust up and out, the head banging
  hardest.
- **First person** is faced ahead, its jolt at 0.6 and the neck's raise at a quarter (faced ahead the raise swung the
  headstock onto the crosshair). The fist stands out in front of the strings (`StrumHandFirstPerson`): a strummer's
  forearm lies along the body's top edge and the hand sweeps in front of the body from the elbow (strumming lessons,
  looked up); at third person's distance the fist sank through the body.
- Seen in ror only (`Assets/effects/guitar/preview.sh`), on a stand-in.

## 27. A whip cracked, in code, its lash on bones (the Whip, 2026-12-03)

`Client/Utils/whipMotion` (the hand and the lash's shape), `Client/Utils/whipLash` (writes it on the lash's bones,
Models.md 34), posed by `WhipController` (first person through `Posers.Whip`, Viewmodel.md 18).

- **The hand**: carried before the right hip, the handle level, the coil hanging. A crack is an overhand throw in keys
  on a stiff spring, timed as shares of the crack's beat: up over the shoulder (0.42 of the beat; a 0.06 s wind-up read
  as a snap), held a little further back while the lash lays out behind, then out toward the target speeding up all the
  way, the wrist pulled down as the cracker breaks. Each crack is thrown about the line from the shoulder to the target,
  so the target stays in the lash's plane; cracks alternate 9 degrees either side and follow the target up or down. The
  arm reaches so a point 0.65 up its fist (`HAND_GRIP`) is on the palm (at its end face the whip read as held at the
  fingertips).
- **An arm raised over the head is pitched first, then turned the least** (`reachArm`, the pitch counted from -90 to
  270 so it never flips overhead): an R6 arm hangs from its inner top edge, and the least turn from hanging to overhead
  goes out by the side and lay over the head ("the arm going through the body"). The hand's keys are blended on an arc
  round the shoulder (`arcLerp`): in a straight line the hand passed close to the shoulder and the arm flipped about its
  length.
- **The lash only bends in its own plane**: one heading for each of its 17 stretches, kept unwrapped, and a length.
  Blending two shapes is blending their headings, so it unrolls the way it is wound.
- **The crack** (WhipCore CRACK_AFTER): the coil unrolls up behind the shoulder through the wind-up (root first); a
  small loop runs out down the line, faster as it goes (p^1.4), the lash stretching to the target (most at its thin
  end); over the last 0.14 it opens to one straight line as it breaks (the frame an animator holds at the snap).
- **The follow-through**: a shiver back up the lash, then it falls as a thing let go, one arc landing flat, never a
  corner (falling as a stiff rod was sent back); pulled back in along the floor and rolled into the coil without a stop
  (a wait before the roll read as stop-go). A crack thrown before that starts from wherever the lash is.
- **No joint goes under the floor**: WhipController casts down from the knot each frame the lash moves (in the lobby
  at its world), and `onFloor`, last in the frame, turns any stretch reaching past it just enough to touch it.
- **The lash is bent in the frame it is drawn in that frame** (`StepHand`, then `StepLash`): in last frame's plane the
  far end swung 4.8 studs under the floor through the throw. First person's copy calls `Benders.Whip` with its exact
  frame (Viewmodel.md 18). Checked: lowest joint 0.12 over the floor over 1,199 frames in a lobby playtest, read as
  drawn.
- **At rest it costs nothing**: coiled (`IsCoiled`), `bendLash` returns at once; the cracker's point is worked out only
  when something uses it; the holder's tool is looked up only when it changes.
- **The target** is where the server deals (WhipCore.Reach) at the aim line's height there (`WhipCore.Tip`: always
  chest height read as unable to aim up). The blow is still dealt on the holder's floor.
- Seen in ror (`Assets/effects/whip/preview.sh`); on a real R6 body only by probe.

## 28. A crossbow's shot, in code, its string one length (the Hand Crossbow, 2026-12-03)

`Client/Utils/crossbowAction`, called by gunAction's `Kick` and `Step`. The cycle fits the gun's half second (0.38 s):
the limbs spring 25 degrees forward and the knot slams after them (0 to 0.035 s), ring 3.5 degrees past the brace to
0.16 s; the lever lifts at 0.13, the string comes back to the latch 0.16 to 0.29, the lever drops at 0.28; the next
bolt rises out of the magazine onto the rail 0.3 to 0.38 (a back-out ease), hidden from the shot until then.

**Every pose comes from the limbs' swing alone**: the string does not stretch, so where the tips are says where the
knot is (`nockOf`) and how each half lies (`turnsOf`). A shot mid-cycle springs from where the limbs are. Checked in
ror (`Assets/effects/crossbow/preview/stills*`) and a lobby playtest.

## 29. Equipment that moves on the body: the Rex Legs' tail and the Rex Skull's jaw, in code (2026-12-04)

`EquipmentWearController/Joints` (one rig a worn piece, stepped on every body within 150 studs of the camera, not the
camera's own in first person) turns the meshes a piece exports with a `Pivot` (Models.md 36, "Moving parts"). Nothing
is a clip: every angle is a spring toward where the body's motion puts it, and a trick jolts the springs
(`EquipmentWearController.Jolt`). Sections 30, 32, 33 and 53 are built the same way.

- **The tail** (`Tail1` to `Tail5`): standing, a sway running down it as a wave and a breath; walking, it swings with
  the gait. A turn is taken back off each bone (a fifth at the root, under half at the tip) so it wags after; going up
  drags it down, a landing slams it by the fall's speed. Springs 12 rad/s at the root to 7 at the tip, damping 0.5.
- **What is shown eases into the limits** (`soft`: limit x tanh(angle / limit)) while the spring runs on past them:
  clamped, a bone hit its stop dead and read as rough. Limits are the model's (`make_rex.py` `JOINT_LIMITS`;
  `check_joints` fails the build on anything posed into the body or another piece).
- **The jaw follows curves, never a kick**: its target is a breath plus the roar's curve plus a chomp's, followed on a
  stiff, nearly damped spring (32 rad/s, 0.8); shutting, it bounces a third off the upper teeth (the clack). A spring
  straight to 26 degrees open read as "a snap ... not smooth at all".
- **The roar is one timeline for the body and the jaw** (`Client/Utils/roarPose`, read by BodyPoseController and the
  jaw): a breath in, the chest back and the head reared as the jaw eases open, the head shaking side to side (the
  user's "a shake or something"), the jaw shutting, a small nod. Every beat starts before the last ends. **The shake
  is a turn of the head on its own neck**, not a roll and not the hood (rolling the skull put the jaw's side bars into
  the torso).
- **Drive a spring well under its own frequency**: a lash at 3.2 Hz against the bones' own 1.1 to 1.9 beat jerky.
- **Guard a term of a timeline that may not have begun**: a roar's clock at minus infinity gave `0 * sin(inf)` = NaN
  and took the whole tail. A rig's first step puts every bone on its sway (from rest it swung ±20 degrees).
- **What comes out of a moving head is placed in the head's own frame**: the roar's breath leaves between the teeth
  (`head.CFrame * (0, -0.1, -1.5)`); placed off the head's level look it came from under the jaw.
- Checked as numbers (`Assets/effects/tyrant/preview_motion.luau`) and filmed (`preview_motion.sh`); read back on a
  real avatar in a lobby playtest, not watched by eye.

## 30. The Brood set moving on the body: six legs, the abdomen and the fangs, in code (2026-12-04)

`EquipmentWearController/Brood.luau`, stepped from `Joints`. Each joint follows a layered target on a spring a little
under critical, eased into make_brood.py's `JOINT_LIMITS` (mirrored in its `LIMITS`).

- **Standing**: each leg breathes on its own phase and now and then twitches open, more as the legs' hunger fills.
  **Walking**: two alternating threes, each lifted as it swings forward (`GAIT`); the abdomen keeps its heading through
  a turn. In the air the legs spread; a landing braces them.
- **A stab is the leg whose hip is nearest the body** (the user: "the legs that are more close to the zombie"; by row
  and bearing, or only the reach map's clear legs (`BroodReach`), far legs reached across). The joints are solved to put
  the blade where it aims (`solveFor`, damped least squares), cocked by 0.05 s, driven by 0.1 (the server lands the
  blow at 0.11), home by 0.4. **The impale**: every leg reared, trembling, slammed at the server's `WINDUP` (0.42).
- **The bite** (2026-12-27; it was a head speared off, VFX.md 142): the leg whose stab is in the body (`Brood.Skewer`)
  swings it up as it is wound in silk, along an arc that slows, to `SHOWN` over the shoulder, strains there trembling, and
  drives it down before the mouth on its own side (`OFFER`), faster and faster; the wearer's head turns toward it within 30 degrees of turn and 15 of tilt (`BodyPoseController.HeadOf`: "don't make it
  do unnatural things"), snaps and chews. Everything eases out from where it is (section 17).
- **Frames**: an armed torso turns up to a right angle off its root and the head turns again on it, so the reach map is
  read in the waist's frame and the held bundle placed in the torso's (off the root the far leg reached across; in the
  head's frame the point moved as the head turned).

## 31. A great axe swung in both hands, its combo in code (the Double Axe, 2026-12-04)

`src/Global/Client/Utils/axeMotion.luau`: section 22's method with both rigid arms on the haft. The combo is the
user's: full sweep left, right, left, right, then an overhead slam forward (`AxeCore.Kind`). A cleave each way was sent
back: "I want the swing to be full left and right".

- **Looked up first**: a clear wind-up, speed peaking mid-arc, the follow-through held, a long way home; both hands on
  the haft, the haft clear of the body.
- **A full sweep is the whole body.** Two rigid arms on one haft hold it only while it points 55 to 85 degrees right
  of the chest (further, its butt runs through the chest or head), so the haft stays and the body turns:
  `BodyPoseController.SwingOf` gives the twist and lean on the RootJoint, the legs pivot with 45% of it (`LEG_SWING`:
  the hips alone twisted 124 read as a broken body), the head held on the aim. The arms turn about their real joints
  (the arm's top inner corner).
- **The slam is down the middle, the body square** (the user: "I don't like how the player tilts on the slam instead
  of getting the axe on the middle, raising it and then slamming"): the twist unwinds as the axe comes to the middle,
  it towers over the head, tips back a beat, comes straight down 6.5 studs ahead (keyed 0.03 s early: the springs land
  it on 0.36 s), and the body sinks onto it after (an R6 landing's order, section 20). The chest never leans past 0.18
  rad. **The fists slide to the end of the haft** (a real chop's grip: `TKey.Left`, `Slide`), or its butt goes through
  the chest.
- **The raise is as high as two rigid arms allow** (the user: "two hands over the player head, like a real hammer
  slam"): both fists truly over the head cannot be had (searched: an arm 0.12 into the head). The fists go up before
  the forehead to the head's top, the arms 0.9 out of their shoulders (`SLIDE_OUT`), the chest arched back at the top.
- **A sweep caught out of the slam goes by a via key** (`VIA`); **the torso's drop** is `SwingDrop`, laid before the
  hips.
- **The blow lands on AxeCore's beat at any pace**: wind-up and blow are fixed seconds; only the way home is faster.
- **Search for a pose before keying it**: `Assets/models/GunSources/DoubleAxe/hold/swing_plan.py`, `slam_plan.py`
  (loop its `check` over a grid) and `swing_check.luau` (the real module at 60 fps; AxeCore's SLAM_AFTER and SLAM_AHEAD
  are read off its floor crossing). Keying first took the raise three tries, and only the search showed two things
  could not be had at all.
- **A hit-stop**: a blow that bites holds the motion at an eighth of its speed (0.06 s, the slam 0.12).
- **First person is a second track on the same clock**, keyed in the view's space, showing what third person does:
  Viewmodel.md 20. **No table a frame**: a swing's start is the only place a table is made.

## 32. The bundles' accessories moving on the body: a floating lantern and a belt of hanging skulls, in code (2026-12-04)

`EquipmentWearController/Phylactery` and `Trophies`, made by `Joints.Rig`, stepped by `Joints.Step`. Filmed in
`Assets/effects/accessories` (`motion.txt`).

- **The lantern floats off the ROOT, never the Torso**, round an arc: where the body is and which way it faces lag on
  two springs, eased, never clamped, so a turn swings it round at its own distance. Hung 3 studs out on the Torso, every
  clip and lean shook it and the lag's hard clamp stuttered on a run (measured: the second difference of its world
  position at the last render step, 0.0068 studs a frame standing against its bob's 0.0002; now 0.0002, a 90 degree
  turn 0.0015 mean). A move over 12 studs (a teleport) puts it straight back. It leans into its drift (held softly to
  22 degrees), bobs, drifts and turns slowly.
- **The fill is shown, eased**: the soul fire scales from its floor (`equipmentPieces.MoveScaled`) with the fill,
  flickering on two sines out of step; the skull rides up on it.
- **The lid is an underdamped spring** toward open or shut, thrown past open and slammed shut, bouncing a third off its
  seat; rays kick it, souls hop it. **No tremble anywhere, and a tell never plays out of play**: a jar drawn full in
  the lobby trembled all the time. The near-full tell is the lid clinking now and then, in play only.
- **The chain and the skulls are pendulums** against the lantern's or the body's acceleration (the body's speed eased
  first: a frame's own difference is physics jitter), loose, eased into make_trophy.py's and make_phylactery.py's
  limits.
- **Skulls shown are the count** (`Trophies.Show`, their handle's Transparency), so a rig made again shows what it was
  last told; one hooked on pops on squashed and swinging; one broken is gone at once, the rest jolted.

## 33. The Minotaur's tail: a heavy whip on the hips, in code (2026-12-04)

`EquipmentWearController/BullTail` (`Joints.Rig` leaves `Tail<n>` names to it when a `Tuft` is there). The class's own
part (Models.md 43): its wearer's kills (`targetHits.Killed`, a match and the range), blows (`HealthController`) and
the Tyrant's tricks (`Jolt`) reach it. Eight joints, each turning in its Pivot's frame (yaw about Y, then pitch about
X, as make_tail.py's `turn_of`), a spring toward a sum of layers, eased into `JOINT_LIMITS`. Springs 14 rad/s at the
root to 8 at the tip, damping 0.42: the tuft trails and overshoots once.

- **Standing**: a sway down it as a wave and a breath; every 2.6 to 7 s **a swish at a fly**, a wave sent down the tail,
  out fast and back slow, now and then a second one back.
- **Moving**: streamed out behind with speed, the gait's sway down it; the body's eased acceleration lifts it setting
  off and throws it aside on a sidestep; stopping swings it in; a turn is taken back off each joint so it swings in
  after. A jump presses it down at take-off, a fall floats it (`AIR`), a landing slams it and it rebounds.
- **A kill lashes it**, sides in turn, at most every 0.32 s, and a run of kills carries it high and faster, fading 45%
  a second. **A blow taken** tucks the root and flicks the tuft, bigger for a harder blow.
- **It hangs behind the hips, not the torso**: the torso's turn off the root (an armed body up to a right angle, an axe
  swing 75) is taken back off the first four joints at once (`COUNTER`, not through the springs), 35% still whipping
  it. **Not cleared, the user's to decide**: past 45 degrees of twist `Tail 1` dips up to 0.1 studs into the top back
  corner of the leg; no joint moves it, only the model (a higher mount) or the body pose can.
- **The floor is guarded by measuring, not capping**: the joints' small tucks add up down the chain, so no cap is safe.
  After the springs, the chain is composed and the tuft's lowest corner read against the floor; under it, every downward
  angle is eased back by the largest share that clears, found by halving six times (quarter steps jumped between
  frames). Only a push UP presses it (a fall's own acceleration read as a push curled it over the back).
- Checked: `Assets/effects/minotaur/preview_motion.sh` films the uploaded model on a stand-in through every move, and
  `check_motion.py` poses the model by every recorded frame against the legs as they were (nothing into the floor, the
  walking legs or itself; the twist above only). In a lobby playtest: swaying and swishing, no errors. A kill's lash and
  a blow's flinch seen only in the film.

## 34. A stance asked of the whole body, and a body that is not an avatar's size (the Minotaur, 2026-12-04, unplayed)

The Minotaur's abilities pose the body with no clip: `BodyPoseController.Stance(model, chest, drop, nod)` (radians
back, studs at an avatar's size, the head's tip), held until the next call and sprung on (17 rad/s, damping 0.55: it
overshoots once, nothing snaps), on top of the lean, the aim, a roar and a held tool's swing. Every client sets it for
every caster from the kinds' events. The arms stay the held weapon's.

| Moment | Chest | Drop | Head |
| --- | --- | --- | --- |
| Bull Rush, charging | 0.62 forward | 0.3 | 0.2 up (the eyes stay ahead) |
| Bull Rush, braking (its last 0.5 s) | 0.16 back | 0.55 | 0.05 up: sat back on the heels |
| The dump and the roar (0.75 s) | 0.34 back, with `BodyPoseController.Roar` | 0 | 0.42 up: the horns throw the heap |
| The slam against a wall or a boss (0.45 s) | 0.5 back | 0.2 | 0.3 up: thrown back off it |
| Ghost Axe growing | 0.14 back, 0.07 more a jump | 0 | 0.22 up, 0.06 more a jump |
| Ghost Axe falling (to 0.3 s after) | 0.38 forward | 0.25 | 0.15 down |
| Frenzy's leap | 0.3 back, with `Roar` for the flight | 0 | 0.25 up |
| Frenzy's landing (0.4 s) | 0.32 forward | 0.6 | 0.12 down |

First picks, not seen in play. A stance set again while the last is settling is the jolt itself (the Ghost Axe's
three jumps).

**A body an ability runs faces its run, never its aim** (the user: the charger "still looks where the crosshair is").
The root follows `AbilityController/Steer.Face` first (eased on at 18 a second, back onto the aim at 11, never
snapped); the torso's twist, the head's turn and the gun's hold go level and straight ahead while
`BodyPoseController.Ahead(model, true)` is set, on every client. `Steer.Run` faces the walk; `Steer.Hold` keeps it
turned once the keys have it back.

**A body bigger than an avatar** (the class's 1.12, set by the server as the body loads, `GlobalServer/Utils/bodySize`;
Frenzy's 2, grown by each client, `GlobalClient/Utils/bodyScale`, since a server's `ScaleTo` pulls a moving body back
to its stale copy): BodyPoseController keeps every joint's rest C0 and its pivots at an avatar's size and grows them by
the root's size (`Size.Y / 2`, `resize` when it moves a thousandth). The size is one function for everybody
(`bodyFit.Of`). Every code-posed weapon follows `GlobalClient/Utils/bodyFit`:

- **Motion stays keyed for an avatar; what is written is grown** (`bodyFit.Sized`: the offset times the size, the turn
  kept; `bodyFit.ReachArm` for a rigid arm pointed at a hand). A target given to a motion in torso space is divided by
  the size.
- **What is measured off the tool is kept at the tool's unit size** (`bodyFit.Unit(tool)`). **A Weld written back at
  the size it was measured at stays that size while the tool grows round it**, so every per-frame write of a rest is
  `bodyFit.Sized(rest, the tool's scale now)`.
- **First person's copy is built at the tool's own size whatever body holds it**
  (`ScaleTo(hold.Scale / bodyFit.Unit(tool))`); effect points in the Handle's space are grown only for the held tool.
- Not changed: blows are dealt from feet 3 studs under the root whatever the size (`FEET_UNDER_EYE`), so on a giant
  that point is above the floor.

## 35. A floating giant of rigid pieces, its blows as functions of time (the Lich's giant skeleton, 2026-12-05, accepted, uploaded)

The Doomsday guard's rig and clips (the model is Models.md section 42): sections 16 and 19's recipe on a body our own
code generates, so the clips read the model straight off the generator. Four takes; the user said "Good" of the
fourth. Uploaded with sections 37 and 38's clips (`LichCore.GUARD_CLIPS`). **Read "Before authoring a creature's blow"
at the end of this section first.**

### Files and commands

Under `Assets/models/Abilities/GiantSkeleton/anim/`: `build_rig.py` (`../GiantSkeleton.blend` from `../skeleton.py`,
55 bones, and `rest.json`), `skel_lib.py` (numpy: the model, the arm solver, loose parts, the measures, pictures through
the generator's own `shots.py`), `skel_clips.py` (every clip as a function of time), `skel_bake.py` (section 18's bake:
one LINEAR key a whole frame into Blender 5's layered action), `render.py` (films from a COPY, three cameras: ahead,
its side, behind where its Lich stands), `export.py` (through `tools/rig/to_fbx.py`, read back), `clips.json`.

```sh
cd Assets/models/Abilities/GiantSkeleton/anim
python3 skel_clips.py measure [Clip ...]          # SKEL_TABLE=1 adds the speeds every tenth of a second
python3 skel_clips.py sheet SwingLeft             # twelve frames, three cameras, no Blender
blender -b --factory-startup --python build_rig.py                     # once, or after the model changes
blender -b ../GiantSkeleton.blend --python skel_clips.py -- bake       # every clip; prints 0.00001 studs apart
cp ../GiantSkeleton.blend <scratch>/c/ && blender -b <scratch>/c/GiantSkeleton.blend --python render.py -- ../preview/clips SwingLeft Slam
blender -b <scratch>/c/GiantSkeleton.blend --python export.py -- ../fbx
```

### The set as built

| Clip | Length | Beats |
| --- | --- | --- |
| Idle (loop) | 3.6 s | a bob, a breath behind it, the hands riding late, the fingers working one after another |
| SwingLeft / SwingRight | 2.0 s | `Impact` 0.9, `Chain` 1.35. An overhand claw: the hand laid back PAST the head on its own side, the other reached at the target; body, elbow, forearm, wrist: over and down in 0.17 s raking the floor, the other arm tucked in; leaves the blow at 0.45 of that speed, home at a walk |
| Slam | 2.55 s | `Clench` 0.667, `Impact` 1.167, `Roar` 1.567, `Chain` 2.0. Both fists shut on the way up, over and back PAST the head, elbows out and level; the body thrown down first and the fists after, landing on the BOTTOM of the fist each under its own shoulder; the weight goes on through them for 0.12 s, a roar over them |

### What it took

- **The clips read the generator, not a dumped rig** (`skel_lib.Model` takes `skeleton.build()`'s blocks): a model
  change is one rebuild away, and the same blocks serve the skin, the pictures and the "is this inside that" test.
  **A hand's joints are read off its pivots** (a finger's hinge is the normal of its own three joints, right on BOTH
  hands): no axis is typed.
- **The arm is solved from where the wrist is** (`Arm.solve`: two bones, a pole, the floating forearm's stretch). A
  swing is a PATH for the wrist walked by distance with one speed curve, leaving the blow on a monotone cubic at 0.45 of
  the arriving speed (`flow(..., start=)`), so the hand never stops between the blow and the stance.
- **Points, turns and poles each carry a space** (`carried`): the way up and the top are the chest's, the blow and the
  way home the world's. Placed in the world while the chest turned and arched, the cocked hand ended in front of the
  ribs, and the user saw exactly that.
- **The pole is kept square to the arm** (lined up with the arm it flipped the elbow 5 studs in a frame); where it
  would break the upper arm's limit the solver walks the elbow round from it.
- **The hand's turn is authored all clip and the forearm takes its roll**: riding the forearm, the hand took 252
  degrees on the way home ("it does a full rotation for some reason").
- **A fist is searched against everything round it** (`SHAPES["fist"]`: claws through the palm, then the bracer).
- **The pauldron budget** (`Arm.CARRY`, `RAISE_MOST`, `settle_pauldrons`). Left still, a raised arm went through it;
  carried 0.85, it went upside down and whirled near straight up ("go inside out ... go crazy and then snap": a swing's
  axis is undefined half a turn from where it is measured); held upright, "the arm goes inside the shoulder armor".
  The user: "move the shoulder armor with the arm too, but not inside out". What holds: the pauldron takes 0.8 of the
  arm's swing and the upper arm never swings more than 85 degrees from hanging, so a hand overhead is an elbow out to
  the side with the forearm standing on it; the pauldron is eased (8 degrees a frame at most). `in_shell` walks the
  arm's middle line through the shell's blocks.
- **Loose parts are springs on a point** (`Loose`): never lagging past 0.75 of the bone (past it the swing flips over
  the pivot); a one-shot tapers them out to end on the stance; a loop is run round four times and seams at 0.
- **A tail over a floor**: each bone's far end is kept over the floor inside the spring step, turned up by the least
  that clears (nothing where it clears, so nothing switches on). A share for the whole tail failed: the way that lifts a
  hanging tail lowers a curled one.
- **Beats sit on whole frames** (a beat at frame 67.2 measured the fist half a stud up "on the blow"); a spin ends on a
  whole turn.
- **Every one-frame jump had one cause**: a DIRECTION OR A SHORTEST TURN WORKED OUT FROM SOMETHING THAT CAN PASS
  THROUGH ZERO OR HALF A TURN. Cures: put the blind spot where the motion never goes, carry the state (last frame's
  side), or author the thing. Each was found by two lines of `measure` (the fastest point a frame with its bone, the
  biggest change of speed in a frame), never by a render.
- **A module-level name used inside a clip is read when the clip RUNS**: one set again further down the file built the
  swing's end on the slam's length. One name a constant.
- **Previews**: poses first with no Blender (`sheet`; a few frames at 430 px judge a pose); films from a copy, then
  frames pulled back out (`ffmpeg -vf "select='eq(n,58)+...',tile=..."`) and LOOKED AT; a file that will be copied packs
  its images (the copy filmed magenta); the axis map to Blender is a mirror ((x, y, z) to (-x, z, y)), so `build_rig.py`
  winds faces the other way; keep the earlier take beside the new (`preview/clips/v1` to `v3`). **The export**: a bone
  with no piece (`Root`, `Body`) gets a sliver inside the chest (Roblox's importer drops a bone with no skin); the
  file's frame is ours plus one (section 7), so the read-back tries both neighbours.

What the user sent back ("The slam should be with the side of the palm that doesn't have the thumb"; "The elbow bends
inwards on raising the hands for the slam, they should raise and go past the head"; "The other hand on the swing does
strange things"; "Look in the web how to animate slams and swings") is answered by the checklist below. Beyond it: **a
piece that only RIDES a limb is checked on its own**; **a fault reported as "known and left" is not accepted by being
reported** (the next message was a screenshot of it); **when a fix trades one visible fault for another, the answer is
a limit on both, not a pick**.

What the sources agreed on: an overhead slam starts with the hands over or behind the head; a hammer fist lands on the
little finger's side; joints break in turn (Art Babbitt's "successive breaking of joints", Williams's Survival Kit), a
thrower's forearm laid back palm up before it comes over; the other arm points at the target, then tucks in; a heavy
blow's wind-up is big and plain and the limb carries on past the blow.

Known and left, asked and not answered: the forearm and bracer 0.5 to 0.7 into the plate under their pauldron for six
frames of the slam; the upper arm 0.5 into the collar bone on the swing's way home. Open: its effects (the floor a fist
breaks, the rake's trail, the crystal's glow).

### Before authoring a creature's blow (the four rounds as a checklist)

1. **Look the real move up first**, and how animators break it down: where the hands start, which part lands, the
   order the joints go in, what the other limb does. Say the reading back in a sentence.
2. **Write the wind-up in the body's frame and the blow in the world's** (`carried`). Then read the wrist and the
   elbow from the shoulder IN THE CHEST'S FRAME at the top: a hand "raised past the head" is over the shoulder and
   behind it there, with the wrist over the elbow, never inside it.
3. **Body first, then elbow, then forearm, then wrist**: the hand turns over only in the last frames, and the working
   end is fastest on the frame it lands.
4. **A limb never spins about its own length.** Author the hand's turn all clip and let the forearm take its roll;
   read the hand's turn about its length from the blow to the end (under 90 degrees) and in a frame (under 10).
5. **The limb that is not striking does one plain job**: points at what is to be hit, then tucks in.
6. **Two blows landing side by side land apart**: each fist under its own shoulder.
7. **Whatever is worn on a limb goes with it, short of turning over, and the limb is kept to what it covers.** Find
   the piece's own numbers first (how far the limb can swing inside it: `in_shell` on a sweep of directions), then set
   the share it follows and the limb's limit as one budget. Read how far it tips, how far in a frame, and how much of
   the limb is inside it.
8. **Read `measure` before any render**, and the fastest point a frame with its bone before any film: a jump of studs
   in one frame is a direction passing through nothing.
9. **Say what is still wrong as a question, not as a note**: a fault named in a hand-over came back as a screenshot.

## 36. Models of rigid pieces posed by code: a giant hand, a skull and a spike (the Lich, 2026-12-05, seen in ror, unplayed)

The Grasp of the Grave's hand, the Doom skull and Corpse Lance's spikes have no clip and no Animator: each piece is a
MeshPart named for its bone, moved by code (`Client/Utils/lichFx`: `NewRig`, `PoseRig`; numbers in
`Client/Utils/lichRigs`, generated by `Assets/models/Abilities/Lich/rigs.py` from the models' generators).

- **The contract** (lichRigs' header): `world(bone) = world(parent) * CFrame.new(pivot - parentPivot) * turn`, and
  `part.CFrame = world(bone) * part.Pivot.CFrame:Inverse()`. A pose is one turn a bone off the rest pose (it may carry
  a shift); the generator proves it against its build (2e-6 studs). Size and pivot offset are written only when the
  scale changes; every piece moves in one `BulkMoveTo`.
- **A rig is put in the world by its first pose**, never before (it showed a frame where its file left it).
- **The hand** (`graspFx`): three stored poses and four numbers a frame; sliding, each finger goes part way to Reach
  and back a beat behind the last, so it claws the air; the lean is laid on the forearm's own turn (the elbow is every
  pose's pivot). **Smash as modelled stops 6.5 studs over the floor**: the code tips the forearm 26 degrees further.
- **The skull** (`doomFx`): looks away from the eye (front +Z), bobs and nods; the jaw opens from 0.12 s before it
  arrives and shuts on a cube after, and chatters every 2.6 to 5 s. No state.
- **A spike** (`corpseLanceFx`): comes up on `backOut`, turns onto its body as it rises (crooked, then true), and flies
  with its POINT as the thing that arrives.

## 37. The giant skeleton's Rise and Collapse (2026-12-05, uploaded)

Section 35's kit. The Collapse (a shudder, every piece falling by itself from the far ends in) is the fallback only:
`LichCore.GuardEnd` plays section 38's Death since its ids are in `GUARD_CLIPS`. The Rise (1.9 s: `HandsOut` 0.067,
`Plant` 0.45, `HeadOut` 0.517, `Roar` 1.367, `Chain` 1.617) starts all under the floor: the hands haul, the crown
creeps up straining, then the floor gives and the body comes up fast, past its stance and back.

- **The body is unseen for the first 0.05 s of its Rise**: parented and played in one frame, a skinned mesh is drawn
  once in its rest pose before its Animator poses it.
- **The floor is broken where and when the clip comes through it**, the spots read off `clips.json` into
  `doomsdayFx`'s Tune: a change to the clip changes them there.
- **A one-shot that runs out lets its pose go** (section 17): the pile is laid at `Down`, the mesh fades and is
  destroyed 0.08 s before the clip ends.
- Upload: `Assets/models/Abilities/Lich/upload_skeleton.py` (ids in `fbx/ids.json` and `LichCore.GUARD_CLIPS`). The
  offline rig for films is `Assets/effects/lich/make_skeleton_rig.py` with `bake_clip_rbxmx.py`.

## 38. The giant skeleton's Death and Hit (2026-12-05: the Hits "good", the Death's third take not judged yet; uploaded)

Asked for after the guards were seen "staying still and then despawning". The bar is the bosses' deaths (sections 16
and 18). Films in `preview/clips/` and, through the game's code, `Assets/effects/lich/preview/abilities/doomsday_*`.

- **DeathLeft / DeathRight** (6.4 s: `Catch` 2.7, `Catch2` 2.95, `Give` 4.25, `Break` 4.433, `Thud` 4.567, `Down`
  5.217): the soul torn out (a jolt in 0.2 s, the one quick thing); then slow: one hand clawed over the cage, the other
  reaching out and shutting on nothing; the float fails and it SINKS onto its claws, holds, pushes up once; the arm
  gives and it comes apart AS IT GOES DOWN in a third of a second, the skull coming off already turning onto its
  cheek; the pieces drift a little apart and lie, face out.
- **Hit / HitLeft / HitRight** (1.0 s, `Chain` 0.567): driven back (or across) in 0.1 s, the head left behind then
  whipped after, arms and tail thrown the other way on their own lag; back past the stance, home.

**What the user sent back.** First: "the death is not smoothly at all, it goes too fast and at the final the skull
makes a flip and lands straight on it's chin and somehow balances". **For a death, "satisfying" is slow and heavy, not
more beats and harder impacts**: the same keys on a slow clock (`DEATH_PACE`, `death_clock`, about 0.4 of their speed,
coming to REST on the ribs' landing), rings starting from nothing (`decay(..., phase=-pi/2)`), nothing thrown, the skull
turned by the neck onto the one rest that both STAYS and shows its face (`DEATH_LAID`, searched), and a piece may only
sleep where its middle is over what it touches (`lies`). Second: "he has all the time in the world to put himself into
the position of rest to just burst after, make him burst into pieces while going in the pose of rest". **A thing about
to fall apart does not first arrange itself** (section 18's fault of legs curling under a frozen body): "slow" is for
what the creature DOES; what it no longer holds falls as fast as things fall.

- **What has not let go yet rides what it hangs from** (`fall_apart`): a bone whose parent has fallen keeps the clip's
  pose AGAINST that parent until its own start.
- **A piece starts with the speed it had as DRAWN** (riding included), and lets go ON the frame of what it hangs from
  or before (an arm let go two frames after its pauldron was flung 17 studs).
- **Falling together is not coming apart**: each piece but the ribs gets a small push out from the ribs' middle
  (`burst`, at most 14 studs a second for a 25-stud creature), the top ones a little up (`pop`): let go of, not blown
  up.
- **Pieces are groups** (a hand keeps its fingers: loose finger bones were litter).
- **The body's height is solved from what must touch the floor** (`DEATH_OVER`); **the face is the creature** (the
  body may go over, the neck and head are keyed back against it).
- **`Arm.reach` may be called once a pose** (it takes the pauldron from where it finds it: `reach_again` resets it).
- **A planted hand is the forearm's own**: the WRIST is solved so the claws sit on their spot (`death_plant`, Newton's
  steps), the elbow's pole up and out in the WORLD (in the chest's frame it tipped over with the body).
- **A clip's pace is one curve over the keys' own clock** (`death_clock`): a retime is a list of numbers, and a slow
  clock shows what a fast one hid.
- **A mirrored pair, staggered**: two guards dying the same death on the same frame is one death twice. Left plays
  DeathLeft, right DeathRight, each once its blow in hand is done, the next at least `END_STAGGER` (1 s) later, the one
  still standing fighting on (the user's, 2026-12-06; `DoomsdayGuardDied`).

**In the game**: `LichCore.GuardEnd()` times both sides; the server lays each pile at its own `Down`
(`LichCore.GuardPile`); `doomsdayFx` draws the soul torn out, the floor broken under the claws, bone chips on `Break`,
dust on `Thud`, the mesh faded from `Down` (cues GuardDeath, GuardCatch, GuardThud, GuardHit silent until their sound
round). **Every clip is fetched as the guard comes in** (`ContentProvider:PreloadAsync`): a clip first loaded as it
plays holds the rest pose until it arrives. **The Hit has no hurt behind it**: it plays when an enemy's warned blow
lands on a guard (`doomsdayFx.Struck`, from TelegraphController's `strike`), not twice in 1.4 s. The ror preview
counts a clip baked for the local rig as uploaded in its own copy of LichCore (`preview_abilities.sh`).

Not checked in the engine: the Death and Hit clips, a real cast, the Hit from a real telegraph. To ask the user:
whether monsters may kill a guard; the left claws 0.5 into the breastbone; the left bracer 0.8 into its pauldron for a
quarter second; the death's 6.4 s against the bosses' 4 and 5.3; pieces passing through each other on the floor.

## 39. The Witch's moves, posed by code on the avatar (2026-12-05, seen in ror on a stand-in only)

No clip: every move is a pose laid on the avatar's own walk by BodyPoseController, so it plays on any avatar at any
size. **The throw** (Potion Toss): `Stance` thrown back for 0.09 s, then forward with a `Kick` up the arms. **The
call** (Cauldron): chest back, head up, a `Kick`, given back after 0.45 s. **Seated astride**:
`BodyPoseController.Seat(model, isSeated)` lifts and splays each thigh about its own hip (the hip's C0, after the lean)
and takes the Animator's walk and fall off the legs in PreSimulation (the hips' `Transform` blended to rest). The arms
stay the aim's: she shoots as she flies.

**Riding all the time** (the user's: "the witch should always fly on its broom and the ultimate raises it"; a broom on
her back fought the guns carried there). The broom's hover is a frame the whole seated body is carried in
(`BodyPoseController.SeatOf` = `rideFx.SeatPose`, set by the MidnightRide kind), about the seat 1.15 studs under the
root:

- **Hands on the stick when holding nothing** (`Aim.Grip`: each arm turned by Aim's `reach` onto its point by the knob,
  eased as a tool comes and goes), the chest leaned over it, the head up. **Her own idle**: a breath, a look round every
  2.5 to 5 s, held, a shift in the seat every 6 to 11; all but the breath fade as she goes.
- **The legs sit, never stride** (the user: "the legs go too much in a walk position"): both swing together, small and
  slow, sweeping back only 0.18; thighs 1.1 rad forward and 0.38 out (0.75 hung them like standing; 0.2 out put the
  hands among the feet), the hands out past the feet.
- **The charm hangs as a pendulum** (it "makes strange movements" when thrown by the broom's change of speed between
  frames, which every jitter of a replicated root fed): sprung toward the world's down less the broom's smoothed push,
  so it hangs straight as the broom tilts.
- **A turn reads exactly as on foot**: the seated legs keep the walk's turn (`LegYaw`) and the broom turns with them;
  locked to the root (turned gradually by AutoRotate) it read as turning slower.
- **One owner of the lean**: seated, the lean from the feet is scaled out and the hover is the only lean.
- **One frame for body and broom**: `SeatPose` is worked out once a frame (keyed on `time()`) by whichever asks first,
  from the root's own motion (which every client has), never the Humanoid's state (only the local body's).
- **Its springs**: tilt 8 rad/s at 0.5, lift 11 at 0.38. A jump is a climb past 20 studs a second (a stair is slower);
  Midnight Ride's take-off crouches, then noses up the climb.
- **The fall off it is the broom's**: the downed body bursts into bricks at once (`reviveFx.Crumble`) while the broom
  tumbles on by its own integration (two bounces off its lower end), skids and lies on its side. Called back, it
  follows a cubic up and onto her seat, twirled once.

Not seen on a real avatar: judge an R6 body on the broom from behind and the side in the first playtest before
changing the seat's angles.

## 40. A body that glides instead of walking, in code (the Lich, 2026-12-05, seen in ror on a stand-in only)

`BodyPoseController/Glide`, numbers in its `Tune`, switched on by the Doom passive's client for every body whose
Movement look is Glide. A pose only: the root, Humanoid, hitbox and speed are anybody's.

- **One frame for the body, like the broom's seat**: `Glide.Frame` (the lift, then a tilt about a point 0.4 over the
  root's middle) goes into `Motion.Pose`'s `lean` after `SeatFrame`; the walk's lean, its legs' turn and their clips are
  scaled out by the glide's share, and Aim undoes the glide's tilt, so the gun stays on the aim line.
- **Limbs hang as pendulums in the world's terms**: each leg's angle is sprung toward a target in the world (hang, drag
  with speed, a drift) and drawn off the body as that less the body's tilt, so a body that tips leaves its legs behind a
  moment and a stop swings them past the hang with no extra rule. The two legs pitch on two springs a little apart (5.2
  and 5.8 rad/s, damping 0.3) so they never move as one block. Empty hands' arms do the same, lighter.
- **Read off the root's own motion** (the same for every body on every client). **A jump's top is not the floor**: the
  floor is "under it" only after a tenth of a second level (before that, a fall was taken as a stair and the body rose
  0.75 over the root all the way down).
- **The lift is a spring off the root, not a follower of its height** (a world follower lagged a jump's climb and popped
  0.7 over it at the top): near the floor it takes up the root's climb under 18 studs a second and none past 30, so a
  stair is floated up and a ledge floated down. A hop is past 35 (a stair's 20 once counted as a hop).
- **Kicks are small**: a landing that swung the legs hard pinned them at their limit and flung them back 36 degrees.
- **Measured** (`lune run tools/lune/glide.luau "$PWD" [beat]`): a start tips 21 degrees with the legs 28 off the body,
  a strafe banks 16, the feet never under 0.47 studs from the floor. **Filmed**: `Assets/effects/lich/preview_glide.sh`
  (the real module, aura and glide effects on a stand-in); `glide_camera.py` turns an earlier run's record into a
  camera that trails the root (`follow_back`, `follow_side`, `follow_armed`).
- **The air is the Humanoid's** (2026-12-16, with the Stampede's, section 62): it was read as rising or falling faster
  than 6 studs a second, so a run down a long flight told a landing every few tenths of a second (`glide.luau`'s
  `down a flight`: five, now none) and switched off the step smoothing (`STEP_MEMORY`) on it. In the air now only with
  its Humanoid Jumping or in Freefall, and rising faster than 6 or off the floor 0.2 s; a push off only on the floor.
  The Gargoyle's flight is this glide, so its wings beat to it too.

## 41. A harpoon's pieces and the bodies it carries, in code (the Harpoon Gun, 2026-12-06, filmed in ror, fired in a Lobby playtest)

- **The gun's pieces follow the shot, not a fixed travel** (`Client/Utils/harpoonAction`): its harpoon is gone until its
  copy is reeled home, then slides in over 0.08 s, knocks past its seat and rocks back; the reel turns 0.17 radians a
  stud of line out (about 25 degrees a frame at the fastest, so its eight sides are seen to turn, not strobe) and winds
  back following the line harpoonFx draws (`lineOut`), so it is at rest as the harpoon seats. Each Weld is written only
  when it changes. harpoonFx hands it each shot's beats (`Fire`, then `Retime` once it knows when the harpoon is home).
- **A carried body is posed by the harpoon on every client** (`EnemiesController.Drive` through AbilityController's
  `Bodies` leaf, as Bull Rush's heap): thrown onto the shaft over 0.07 s, its chest on the line `HarpoonCore.SlotBack`
  behind the tip, leaning back 32 degrees, wobbling, lifted onto its own floor where the line runs low; crushed onto the
  head at the stop, then dropped upright over 0.22 s and given back. One that dies on it is ragdolled, thrown ahead by a
  small blast behind its chest (`blasts`).

## 42. A staff carried planted and its jaw that snaps, in code (the Skull Staff, 2026-12-06, filmed in ror, cast in a Lobby playtest)

`src/Global/Client/Utils/skullStaffMotion.luau` (pure), played by `SkullStaffController` (Hold "Skull") for every
holder, the right arm reached for the palm after the Animator (`bodyFit.ReachArm`), the staff placed through the grip
weld.

- **At rest it stands beside its holder** on its grip, nearly upright, its foot just over the floor
  (`GunSources/SkullStaff/hold/pose.py`'s REST), the skull's back turned at its holder, swaying on a softer spring than
  the Lightning Staff's (a nine-stud staff has weight).
- **A cast**: reared back a beat (0.07 s), lunged at the crowd held upright with the skull tipped so its mouth looks
  ahead (0.15), held, home (0.5); faster with a faster staff. The jaw's keys are the cast's own seconds (a Fire Rate
  card never moves them): wide by the release, snapped shut, a bounce, so the skulls always leave an open mouth.
- **The Death's Head**: raised and reared back (0.2 s) while the giant skull grows in the jaws, trembling, thrust down
  the aim on its release (`SkullStaffCore.HEAD_RELEASE`, 0.55 s), home by 1.4 s.
- **The jaw is a piece on its own Weld** (`Jaw` in `GunsCore.PIECES`), turned about its `Pivot`'s X, written only when
  it moves. **The charge** is the spine's five discs (`Charge1` to `Charge5`), one more lit a cast, pulsing when the
  Death's Head is due.
- Filmed (`Assets/effects/skull/preview.sh`). Open: on a body the game lifts (the Lich's glide) the staff's foot hangs
  1.1 studs off the floor: the hold places it by the palm, not yet by the model's `FOOT_AT`.

## 43. A break-action's shell that rides its barrel, in code (the Flare Gun, 2026-12-06, filmed in ror, fired in a Lobby playtest)

`Client/Utils/flareAction`, handed each shot and frame by `gunAction` (as crossbowAction is): `Tube`, `Shell` and
`Lanyard` posed together, `Hammer` gunAction's. Numbers in its `Tune`; the cycle shuts by 0.42 s, inside the gun's 0.55.

- **The barrel is thrown, not worked**: it drops open (a hit that eases out) 12% past its stop and settles as a spring;
  snapped shut speeding into the frame, it bounces. A shot while it is open throws it from where it is (`From`).
- **The shell rides the barrel**: each piece hangs off the Handle in the game (the generator's nesting does not reach
  it), so the shell's shift is the barrel's drop times its own slide along the bore. It fades in whole behind the
  chamber and slides home faster as it goes (a thumb pushing it).
- **The ring is a pendulum kicked three times** (the shot, the opening, the snap), let go once faded.
- The spent case and the seat are flareFx's (VFX.md 75), on flareAction's beats (`EJECT_AT`, `SEAT_AT`,
  `flareAction.Seated`). First person's copy takes each piece's place off the held tool's (`flareAction.Shift`,
  Viewmodel.md 23).
- Filmed: `Assets/effects/flare/preview.sh` (`cycle`, `cycle_side`, `stills`).

## 44. A statue that wakes: a gargoyle on 18 bones, its clips as functions of time (the Gargoyle's Stone Ward, 2026-12-06, filmed in Blender, uploaded and in the game, not judged by the user)

The rig and clips of the Gargoyle's statue (the model is Models.md section 57): section 35's method on another
generated body, nothing shown before `measure` has been read. New here: legs that stand on something, a plinth it
leaves and comes back to, wings, and a statue that breaks.

### Files and commands

Under `Assets/models/Abilities/Gargoyle/anim/`: `build_rig.py` (`../Gargoyle.blend` from `../gargoyle.py`, 18 bones,
and `rest.json`), `garg_lib.py` (numpy: the limbs solved from where their ends go, `Limb.solve`, `Limb.pin`, `seat`; the
wings from four angles, `put_wing`; `fall_apart` on the floor and plinth; section 35's curves, springs and measures,
copied), `garg_clips.py` (every clip; `measure`, `sheet`, `stills`, `beats`, `film`, `json`, `bake` with the skeleton's
`skel_bake.py`), `render.py` (films from a COPY, three cameras; a clip about the air filmed with the plinth masked, a
swoop moved across the floor), `export.py`, `clips.json` (lengths, beats, places, what each starts and ends on, the
swoop's travel, the hover's heights, the four perched poses as bone turns).

```sh
cd Assets/models/Abilities/Gargoyle/anim
python3 garg_clips.py measure [Clip ...]          # GARG_TABLE=1 adds the speeds every tenth of a second, by part
python3 garg_clips.py sheet Wake                  # frames from three cameras in a few seconds, no Blender
python3 garg_clips.py stills Hover 0 8 16 24      # chosen frames, a row each
python3 garg_clips.py beats                       # each flying clip's flaps and gusts, for GargoyleCore
python3 garg_clips.py json                        # clips.json
blender -b --factory-startup --python build_rig.py                     # once, or after the model changes
blender -b ../Gargoyle.blend --python garg_clips.py -- bake            # every clip; prints 0.000003 studs apart
cp ../Gargoyle.blend <scratch>/c/ && blender -b <scratch>/c/Gargoyle.blend --python render.py -- ../preview/clips Wake SwoopLeft
cp ../Gargoyle.blend <scratch>/x/ && blender -b <scratch>/x/Gargoyle.blend --python export.py -- ../fbx
```

### Two places, and what a clip starts and ends on

The plinth is the `Root` bone's and no clip moves it; everything else hangs from `Body`. A clip is written about one
of two places: **the perch** (`Land`, the `Hit`s, `Shatter`, `Crumble`, each starting or ending on **PERCHED**, the
rest pose) or **the air**, a point on the floor the GAME moves (`Hover`, `Fly`, the `Swoop`s, `CrumbleAir` hold the
heights and never travel across the floor; each starts or ends on **HOVER**, the Hover loop's first frame, the lowest
talon 6.3 studs up, over a crowd's heads). `Wake` goes from the perch to HOVER, `Settle` back. The chain: `Land` >
perched (a pose on the bones, no clip) > `Shatter` / `Hit` > `Wake` > `Hover` / `Fly` > `SwoopLeft` / `SwoopRight`
(HOVER to HOVER) > `Settle`, with `Crumble` from PERCHED and `CrumbleAir` from HOVER. `measure` prints each clip's
first and last frames against what they must meet (0.0000 for all). A swoop's travel is the clip's own curve
(`clips.json` `travel`), so the feet meet the floor where the game aimed them on the landing frame.

### The set as built

| Clip | Length | Beats |
| --- | --- | --- |
| Land | 1.0 s | `Impact` 0.1. The first frame held while it falls (wings and tail dragged up), let go 0.1 s before the floor; every part slams past its rest and rings back at its own rate |
| Hit / HitLeft / HitRight | 0.5 s | stone does not flinch, it is knocked: a small jolt and home (it plays under a crowd) |
| Shatter | 1.33 s | `Fire` 0.483, `Chain` 0.9. Gathers shaking harder, throws itself open in a tenth of a second, hangs shuddering, folds back |
| Wake | 2.3 s | `Crack` 0.067, `Shake` 0.4, `Roar` 1.1, `Leap` 1.667, `Chain` 2.067. Two jerks of the head as the stone lets go, a wet dog's shake, rears up roaring, coils, leaps off on its first downstroke |
| Hover (loop) / Fly (loop) | 3.0 / 2.4 s | four beats, no two the same size; the body rides the wings a little behind, the head nearly still on what is below; Fly laid 40 degrees forward |
| SwoopLeft / SwoopRight | 2.13 s | `Dive` 0.4, `Impact` 0.667, `Claw` 0.75, `Roar` 1.067, `Leap` 1.567, `Chain` 1.933. A hawk's stoop: wings fold, head first; short of the floor the feet swing forward and the wings brake; feet first into a crouch, one hand's claws driven in, a roar, back up |
| Settle | 1.73 s | `Touch` 0.733, `Hand` 1.1, `Hand2` 1.233, `Stone` 1.633. Braking beats, onto the slab, a hand down then the other, the wings fold |
| Crumble | 1.67 s | `Break` 0.083, `Down` 1.333. A knock, and it comes apart from the far ends in while the knock is still in it. The plinth is the game's to break |
| CrumbleAir | 1.4 s | `Stone` 0.133, `Impact` 0.433, `Down` 0.967. The beat dies in eight frames, it falls as ONE thing and bursts on the floor |

### What it took

- **A wing is four numbers, and a beat is a bat's** (`put_wing(sweep, tip, arm, hand)`): the downstroke is the power
  stroke, spread and reaching forward; the hand trails the arm; the wing folds late in the downstroke, most through the
  upstroke, thrown open just before the top. Every flying clip reads one `flap(phase)`.
- **A foot that lies flat fixes its whole leg, so the BODY is put where the legs can hold it** (`seat`): with no
  ankle, a flat foot fixes the knee and the hip can only be on a circle about the knees' line.
- **A hand hooked over an edge may not turn at all** (`Limb.pin`): solved as a free arm it yawed and dragged its claws
  through the slab; what the arm is too long or short by is taken up at the shoulder. A body coming up takes its hands
  off the slab up and forward, never back (`ride_hands`).
- **A clip that lands on a floor arrives at speed** (`track`: "in2" arrives at its fastest, "out3" leaves at it): on
  the cubic the dive stopped dead for a frame and floated down.
- **A limb's end is a point of the body or of the world, key by key** (`B(...)`, `W(...)`, section 35's `carried`).
- **A body that is not its own mirror image is mirrored as a STATE and solved again** (`mirrored`): bone by bone the
  tail came off its joint.
- **A statue breaks; it does not die**: nothing acts, everything is down in 0.6 s; `fall_apart` has the plinth as a box,
  `lies` knows a plate on its edge is not lying, the last frames are rubbed to rest, pieces on the slab are shoved off
  as they let go.

### The wingbeat again, after the player's wings (2026-12-07, uploaded, not judged by the user)

The user, after section 46: "make the gargoyle statue animations better, the flight, the wings slapping, everything you
can make better". `flap(phase)` was rewritten and seven clips changed.

- **Seen from the SIDE the wing was a thin upright line all beat**: an upright body flapping in its own plane is two
  flags waved. Now **a joint a curve** (`beat_curve`, the player's `curveOf` in numpy: `ARM_CURVE`, `FAN_CURVE`,
  `SWEEP_CURVE`, `TIP_CURVE`) and **the plane sweeps 35 back at the top to 5 forward just after the foot** (a wing
  tip's path is a loop: from the side the wing is broad, then edge on, then broad), tipped forward as it comes down.
- **`stroke(phase)` is the arm's curve**, so everything riding the beat late took the new shape with no change.
- **Four beats a loop, no two the same size** (`beat_size`), the right wing 0.018 of a beat behind. The waves' slopes
  are not 0 at phase 0, so a clip ending on HOVER runs the loop's LAST two beats (phase -2 to 0).
- **A leap's and a braking beat's sweep is 0.7 of the hover's** (`LEAP_REACH`): fully swept, the wing went into the
  arm laid back.
- **`garg_clips.py beats`** reads `flaps` (a downstroke's fastest) and `gusts` (its end) off each flying clip into
  `clips.json` and `GargoyleCore.FLAPS` / `GUSTS`. **A flying clip changed is those two tables changed.** In the game
  `statueFx.stepFlaps` plays `StatueFlap` FLAP_LEAD before each flap and draws the downwash on each gust (VFX.md 76).

Through each other, deeper than modelled: a shoulder spike 0.22 in its wing's arm at each upstroke's top, wing skin
0.2 to 0.35 in a thigh for a few frames; a swoop's talons 0.28 under the floor for two frames as it pushes off.

**To ask the user when they see it**: both hands on the plinth through Shatter (they come up with the chest); a swoop
always ending back in the hover or chaining from the landing; the pieces left on the plinth after Crumble; the head
face down after CrumbleAir; the wing skin in the thighs.

### In the game (2026-12-06)

Uploaded by `../upload.py --go` (ids in `../fbx/ids.json` and `GargoyleCore.CLIPS`), built into
`Assets/models/Abilities/gargoyle_models.rbxm` by `../build_model.luau` (one skinned MeshPart `Statue`, 18 unturned
bones, an amber glow of 1, an Animator), mapped to `ReplicatedStorage.Models.Gargoyle` in all three places. **Rojo's
live sync left its MeshPart blank** (Models.md 22): `../put_model.py lobby game afk` puts the built file into each
Studio and saves it. Round 6's wings (Models.md 57) kept the pivots, so only Crumble and CrumbleAir (simulated on the
pieces' shapes) went up again. Played by `src/Global/Client/Utils/statueFx.luau`:

- **The perched poses are laid on the bones' rest frames** (`Bone.CFrame = rest * the pose`, `GargoyleCore.POSES`),
  never on their Transform, so every clip plays on top; eased in while the Land clip still shakes it. Every joint on
  one smoothstep after the clip had stopped read "in such a robotic movement".
- **A ViewportFrame draws a skinned mesh posed by its bones' CFrames with no Animator** (`GargoyleCore.CARDS`).
- **A one-shot is cut 0.1 s before its end** and eased into the perched pose; a clip starts through `inertialBlend`. A
  stopped clip gives the body back whole, so a long frame that let Crumble run out stood the broken statue up again:
  Crumble is held paused on its last frame until the model sinks.
- **Land plays at speed 0 while the statue falls**, let go 0.1 s before the floor, so its Impact is the floor.
- **The air place is laid on the Body bone's CFrame** (the air point in the plinth's space, the facing,
  `BODY_REST`), the clip's Transform on top.
- **The flight is sprung, never lerped** (the user: "it feels robotic"; legs eased rest to rest stopped dead between a
  flight and its swoop): the air place follows a goal moving at an even pace on a critically damped spring (FOLLOW
  4.2), a hover drifts on two slow sines, the facing is a spring (TURN 5), it banks into turns and leans into speed
  (at most 0.42 rad). Only a swoop's dive is exact, so the feet land where and when the blow is dealt. Every move
  starts from where this client draws it, never the server's word.
- Beats are timed on the client's clock from the moment it hears: the server's blow and the client's landing both
  arrive a one-way trip late, so they meet.

### What is left

- The user's word on the motion in the game (the MCP's capture draws a black world during a playtest).
- The bench of the limit (8 statues a player) with 32 awake beside a crowd.

## 45. The leaderboards' champions (`LeaderboardController/Pose`, 2026-12-06, filmed in ror, played in the Lobby)

"A cool animation" for each board's #1 statue. No uploaded clip: a keyed loop a board in code (a 33-channel key: the
torso's place and turn on the root, the head's turn, each limb slid and turned on its joint), eased between keys with
Catmull-Rom and written to the statue's joints by every client (Transform is not replicated). Offsets are laid out at
an avatar's size and grown by the statue's (`Size.Y / 2`).

- **The statue is the player's real R15 avatar** (the user: their own model with its layered clothing, never an R6
  variant). Its joints are `AnimationConstraint`s (`IsA("Motor6D")` is false; C0 reads Attachment0), and the server
  takes its Animator away so nothing writes over the clients' Transform. The keys are still the R6 body's (Root, Neck,
  shoulders, hips through the joint's C0 turn), the waist, elbows, wrists, knees and ankles kept straight, so each R15
  limb moves as the R6 limb it stands for.
- MOST KILLS, 7.2 s: fists on hips, a wind-up low and twisted, a fist punched at the sky and held shaking, lowered.
  HIGHEST WAVE, 8 s: a hand on its hip, a look out, the other arm pointed ahead and swept across. #1 ON BOTH, 9 s (the
  user's "nonchalant aura pose"): leaning back, chest turned a little off, chin up, arms hanging forward; a weight
  shift, a look aside past the watcher, then chest out and arms flung open as its aura bursts (Cue 3.6 s), a shrug.
- Each names its peak (`Cue`), where the aura flares and its sound plays; a statue landing starts its loop a second
  before it, so the first thing it does is the blow. It hovers half a stud over the plinth, bobbing.
- An arm overhead goes up its own column (X, a little Z out), never by way of its side over the head.
- **ror does not play an `AnimationConstraint`'s Transform**: the film turns its joints into Motor6Ds of the same frames
  first (`Assets/ui/leaderboards/film/motors.luau`); the pose code takes either.

## 46. A body that flies on stone wings, in code (the Gargoyle, 2026-12-07, five rounds, played in a Lobby playtest by probe)

Every body whose Movement look is Gargoyle Flight (Models.md 62) flies on its wings, a stud off the floor as the Lich glides
and the Witch hovers. Drawn only: the body walks, jumps and is hit as any other.

- **One clock, two readers.** `BodyPoseController/Wingbeat` is the beat, run inside a winged `Glide`
  (`BodyPoseController.Glide(model, true, true)`, from `Passives/StoneHeart`'s client, steps hushed): its Phase (a
  stroke's top at whole numbers, its foot at DOWN 0.45), its rate (1.2 a second hovering, 1.5 at speed, 1.9 in the
  air) and the stroke's size (a hop, a push off, a stop, a landing each kick it up). The body peaks a tenth of a beat
  after the stroke's foot (as a bird's does once its wings start up), each downstroke nods the chest and swings the
  legs, the feet float 1.4 over the floor. `EquipmentWearController/Wings` reads it (`BodyPoseController.WingbeatOf`).
- **The wings never stop beating** (the user: "they stop when I get a gun, when I jump, when I change directions"):
  a held glide, a held fall and a still flare each read as stopping. A fall beats fastest; a stop or landing is one hard
  stroke with the flare laid part way over it (`FLARE_SHARE`).
- **A flap comes forward round the body and folds, as an upright bat's and a dragon's** (the user: "they should go more
  like the dragon one even if the character body is vertical"; the demon wings "too exaggerated"). The sweep forward
  is limited by the player's arm (past about 10 degrees half open the wing's upper arm meets a shoulder raised for a
  gun), so **the forward reach is the hand's, folding forward on its crease**, the line where the last finger's skin
  meets the arm's (make_wings.py WEB_AT): a turn about a line in that join cannot open it, a bend about another axis
  opened the skin (the floor seen through it, the user's screenshot). It folds forward only, to 60. **The last finger
  never opens past 58**: further, its skin stops short of the arm's.
  **Each finger folds in a layer of its own** (`FOLD_LAYER`, 2026-12-26): they lie up to half a stud off that line, one over
  the other, and all folded about it the leading one's root swung 0.43 of a stud out of the wrist's square on every downstroke
  (the user's screenshot). A piece turned about an axis it does not lie on is checked where it is rooted, at the turn's end.
- **Smooth, alive and never the same beat twice** (the user: "a little robotic and is noted really easily when the
  loop is ... the sounds and effects ... happen when the swing goes up"). Robotic was: whole poses on evenly spread
  times (every joint reaching every key on the same frame), the hand barely behind the arm, a fan that shut and popped
  open (an umbrella), two wings in step, every beat the same. Now:
  - **Each joint has its own curve round the beat** (`Wings`' OPEN, SWEEP, FOLD, FAN), monotone through its keys (slope
    0 where it turns, the harmonic mean of its neighbours' elsewhere: through the neighbours' slopes it swung past flats
    and limits). The arm hangs a moment at the top; the sweep is furthest forward a tenth of a beat AFTER the foot (a
    claw's path is a loop); the hand is pressed flat going down, whips round the body's side as the arm stops, trails
    folded rising, flicks out over the top; the fan is never shut (0.58 of open going up), each finger later and softer
    than the one inside it, so the wave runs out to the tip.
  - **Big wings take about as long down as up** (59-64% down measured on owls and an osprey; "down fast, up slow" is the
    classic mistake); a near-pause at the top while the outer wing straightens; the tips wrap on under the body a few
    frames after the arm stops; effort shows in a stroke's SIZE more than its tempo; left never in step with right.
  - **No beat is the last one**: rate, size, side lag, fan and sweep each wander on slow waves (`Wings`' Tune), never a
    random number a beat (a value stepping at the top of a stroke pops).
  - **The cues are on the way down** (`Wingbeat`): **Flap** is told so a sound that peaks 0.1 s in (FLAP_LEAD: every
    wing take is cut so) is loudest as the DRAWN wings are fastest; **Gust** (the floor's dust, the wings' grit) as the
    DRAWN stroke ends, read off a stand-in for the arm on the arm's own spring passing 0.9 of its way down (told off the
    beat alone, a push off's dust came with the finger 4 studs up); a hop's or push's hard stroke is **Surge** in its
    Flap's place, its ring waiting for that stroke's Gust; none while a cast holds the wings (`Wings.IsHeld`). Read back
    in a playtest: every Flap mid-stroke at the arm's fastest, every Gust at the foot.
- **Each joint on a spring** (arm 30 rad/s at 0.8, fold and fingers 18 to 26 at 0.55), **stepped at most 1/120 s at a
  time** (explicit Euler at 1/20 with 30 rad/s blows up), eased into make_wings.py's JOINT_LIMITS, each finger within
  25.5 degrees of the one behind so a blade never leaves the next slat; extremes run through make_wings.py's `trouble`.
- **What the class does moves them** (`EquipmentWearController.WingsCue`): Stone Ward one hard stroke, Shatter clamps
  then throws them wide, Awakening throws them up over its roar; a blow clamps (`Flinch`), a kill flicks the fan
  (`Lash`). The classes screen's avatar flies too (`EquipmentWearController.Stage`). Not flying, they lie mantled.

**The method, for the next creature that beats, steps or swings on a clock:**

- **Study a reference animation from every side and ABOVE**: `tools/reference/render_motion.py` (Blender with `-Y`: a
  download's scripts never run; `--follow` keeps the camera on the body), the beat's length first (the bat's is 9
  frames: sampling every 4 skipped beats), then one beat read through. **The view from above shows a sweep forward that
  every other view hides.** Measure it as NUMBERS (`tools/reference/measure_bones.py`: each bone's elevation and tip a
  frame), so where the arm stops and the tip does are two frame numbers.
- **Plot our own joints against time with the cues drawn on** (`PROBE_EVERY=0.016`): a kink, two joints peaking
  together, a cue on the wrong slope show at once; a contact sheet shows none. Measure what the rig can do before keying
  (`wings_flight_check.py`), keep the old film beside the new, and after a refactor diff the cue list.
- After changing the stroke: `Assets/effects/gargoyle/preview_flight.sh` (`match`, `side`, `back`, `front`, `armed`,
  `follow`, `follow_side`, the camera carried through `flight_track.py`; `PROBE=1` prints the angles as DRAWN,
  `Wings.Angles`, never the springs' own), then `flight_cues.py` and
  `Assets/models/Equipment/blocky/wings_flight_check.py film <record/events.json>` (every drawn pose against the body,
  arms, legs, the other wing and the floor).

Sources: [Brendan Body's flight tutorial](http://www.brendanbody.co.uk/flight_tutorial/), Whitaker and Halas, Timing
for Animation, [bat wing kinematics](https://journals.biologists.com/jeb/article/209/19/3887/16372), [bat upstroke
clapping](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11837331/), [wing folding](https://arxiv.org/html/2408.15577v1).

## 47. A launcher whose shark leaves and the next comes up biting, in code (the Shark Launcher, 2026-12-07, filmed in ror, fired in a Lobby playtest by probe)

`Client/Utils/sharkAction`: the launcher's `Ram`, `Shark`, `SharkJaw`, `SharkTail` (Models.md 66) posed from each shot
(WeaponController's `Fire`, own and others', with the server's shot count) and alive while held (BodyPoseController's
`Hold`). Numbers in its `Tune`; the next shark is up by SharkCore's `RELOAD`.

- **The ram is a heavy plate**: out fast, held, home eased, knocking past its seat. The shark rides its punch to
  SharkCore's `RELEASE` and is gone (sharkFx flies its copy from where the piece is).
- **The next shark comes up out of the water nose first**, bobbing past its rest, its jaw thrown wide and SNAPPED
  shut at 70% of the rise (`OnRise`: the splash and its sound).
- **At rest it is alive** (the tail wags with a second wave on top, the jaw works, the body breathes), let back in over
  the settle, never cut in. Far away (70 studs times the graphics scale) it is put at rest once and left.
- **The jaw and the tail ride the shark**, each on its own Weld placed after the shark's move, so first person's copy
  reads the composed shift (`sharkAction.Shift`).
- **The windows** (`Charge1` to `Charge5`) light toward the giant (`SharkCore.Charge`, a share, so a Charge passive
  still fills all five) and breathe between 0.08 and 0.5 Transparency when it is due, **never through 0**, which
  rebuilds what draws them.
- **The giant is black** (Models.md 66): each piece's black twin (`<Piece>Black`) lies where its blue piece does, so
  one C0 places either; on a change of colour all the shown set's Welds are written that frame.
- **A launcher grown in the hands** (Frenzy's ScaleTo grows every Weld from wherever its piece is): `Hold` reads the
  Handle's size each frame and on a change puts every piece back at its rest grown as much. A tool seen before its
  model arrives is asked again next frame, never written off.
- Filmed: `Assets/models/GunSources/SharkLauncher/preview_action.sh`.

### On a shop card (`ShopController/Stage/Shark`, 2026-12-08)

The card fires the game's own flight in a ViewportFrame. A short flight at a fifth of real time swung nose down "in a
snap". What holds for any flight shown slowed:

- **The gun's length and easing**: a 16-stud run, the nose never turning faster than sharkFx's `TURN_RATE` on the
  flight's own clock.
- **One steady clock, and the body never eased into place** ("the shark goes slow and then fast"): the flight runs at
  0.22 of real time the whole way; only its turn and size are eased off the launcher (easing its PLACE took a second on
  a slowed card).
- **The lens stays on the gun, the shark flies the gun's line**: a lens chasing it read as "two things are moving", a
  flight turned toward the viewer as "the gun points to a direction but the shark goes to another".
- **Judge a stepped clock at the game's frame rate**: the stage caps a step at 0.1 s, so a 5 fps check film ran at half
  speed. Read timing off a 30 fps film or a playtest.

## 48. A rock held up by an earth-bender's hand, in code (the Boulder, 2026-12-07, filmed in ror, thrown in a Lobby playtest by probe)

`Client/Utils/boulderMotion`, played by `BoulderController` (the right arm reaching for the palm through the Grip),
filmed by `Assets/effects/boulder/preview.sh`. The user: "It should be floating above / forward the hand, not held with
the hand, it is constructed with like psychic powers just like an earth bender, that's why it has little debris
underneath."

- **The rock is never in the hand**: the open hand raised ahead at chest height, palm up, the rock floating over and
  ahead of it (`GAP`, `AHEAD`), its debris in the gap; a bigger rock further out and up, clear of the head.
- **It rides a spring of its own off the hand** (rate 10, damping 0.78; the hand's is 30): it lags, bobs, rocks and
  leans into its motion (`RockTurn`), a weight held at a distance.
- **The throw is a draw back and a push** (the release at `BoulderCore.RELEASE`): the hand pulls toward the shoulder
  and the rock in over it (`Rock`), then the arm pushes straight down the aim, palm forward. A heave over the shoulder
  with the rock on the palm was sent back.
- First person draws the rock off first person's Handle, 0.85 of its size, low on the right.

## 49. A plant that sprouts, spits and bites, on 7 bones, its clips as functions of a pose's numbers (the Mandrake's Spitter Pod and Big Bite, 2026-12-08, uploaded, filmed in ror, not judged by the user)

The Spitter Pod's rig and clips (the model is Models.md 68), in `Assets/models/Abilities/SpitterPod/anim/`:
`pod_clips.py` writes every clip as a function of time over a POSE of a few numbers (the stalk's two stretches, the
head's pitch, yaw, roll, the jaw, each leaf, the stalk's turn), never bones (`chain` makes the bones' frames as `pod.py`
does, checked equal at rest); `build_rig.py` (a blend a level, 7 unturned bones), `export.py`, `build_props.py` (seed
and roots).

```sh
cd Assets/models/Abilities/SpitterPod/anim
python3 pod_clips.py measure [Clip ...]      # speeds, start and end against their poses, pieces through each other
python3 pod_clips.py sheet Sprout4 Spit      # ../preview/clips/<Clip>.png: ten frames from three cameras
for L in 1 2 3 4; do blender -b --factory-startup --python build_rig.py -- $L; done
for L in 1 2 3 4; do blender -b ../SpitterPod$L.blend --python pod_clips.py -- bake $L; done   # 0.000001 studs apart
for L in 1 2 3 4; do cp ../SpitterPod$L.blend <scratch>/ && blender -b <scratch>/SpitterPod$L.blend --python export.py -- ../fbx $L; done
blender -b --factory-startup --python build_props.py -- ../fbx
cd .. && python3 upload.py --go && (strip, then) lune run Assets/models/Abilities/SpitterPod/build_model.luau
python3 Assets/models/Abilities/SpitterPod/put_model.py lobby game afk
```

Turns only, so one clip plays on every level, but Sprout and Wither (their slides are studs: one a level). Every clip
starts and ends 0.0000 from its pose (rings laid on a clip fade by its end, `fade`). The Root (the bulb) is the game's.
The set: Sprout1..4 (1.05 s, `Snap` 0.7), Wither1..4 (1.2 s, `Folded` 1.1), Idle (4 s), Spit (0.45 s, `Fire` 0.15),
Hurt (0.5 s). The giant's clips left for section 50, and the mouth's Bite (the head tipped back by half the jaw, its
jaws a V about the upright, not a mouth facing the front) is section 50's HeadBite.

- **The bud's leaves cup the head at 24 degrees** (at 56 they went into the level 4 head). **A lower tooth is inside
  the head whenever the jaw is under its rest**: hidden, so the measure asks the lower teeth only at rest or wider.
- **In the game**: `Utils/podFx` (pooled rigs a level, clips only on the nearest pods, a one-shot through
  `inertialBlend`; the stalk's aim on Stalk1's rest frame and the bulb's rise on Root's, so every clip plays on top of
  both). The films (`Assets/effects/bog/preview_bog.sh`, VFX.md 82) play the same clips baked locally
  (`make_bog_rig.py`).

**Round 3 (the user's: "I don't like the animations of the spitters, make them again").** The first Spit was "wobbly
for a spit" (three swings, its strike diving at the floor while the thorns went up); its replacement was a jaw flapping
on a head that hardly moved. **A spit is a coil and a blast, and the head travels further than the jaw.**

- **Spit**: the stalk coils down and back into its S, head reared, jaws CLAMPED; the S thrown open drives the head along
  the shot with the jaws flung wide, its net pitch -20 so the mouth's middle looks level (at -8 it dived at the floor);
  the shot kicks the head up as the jaws chomp shut; one soft give. One recoil, never a swing back and forth.
- **Idle**: a hunter watching, not a plant in a breeze: two breaths, the head looking off and HOLDING, tilted as a bird
  listens, across, back; two quick bites of nothing once a loop.
- **Sprout**: the bud swells and trembles harder, bursts; the stretches shoot past their length and settle, the head
  unfurls jaws wide, then drops on the world and snaps (net pitch +20: +46 dived at the floor).
- **Wither**: a last weak gasp, slack, folded into the bud. **Hurt**: knocked back with a squeal, two shakes, a snap.

Uploaded (`SpitterPod/fbx/ids.json`; the old ids under `_replaced_2026_12_08`). Not judged by the user.

**Round 4 (2026-12-16): the painted pods (Models.md 111), a mouth more a level.** `SpitterPod/pixel/anim/`:
`spitter_clips.py` (`measure` / `sheet` / `json` / `bake`, on `pod_clips.py`'s curves; `on2` plays a shared clip on
level 2), `build_rig.py`, `export.py`; the files are `SpitterPodPixel<level>.blend` / `.fbx`. The head and stalk keep round 3's moves; new:

- **A mouth does what a mouth does**: each side mouth (`Side_L`, `Side_R`) coils with the stalk, strikes and is kicked by
  ITS OWN thorn, `GAP` (0.045 s) after the one before it: head, left, right. In Idle it looks where the head looks, late (0.16 s
  and 0.3 s) and gulps on its own count; hurt, it is flung a moment after the head.
- **Sprout ends on the new mouth**: folded hanging in the bulb (-150 degrees), dragged up with the stalk, then whipped up and
  over (`PopL` 0.56, `PopR` 0.64). The game plays a fed pod's Sprout from 0.4, so the whip is what a level-up shows.
- **A big head cannot sag as far as a small one**: the Sprout's Wither put the Devourer's jaw 0.4 studs into its own roots.
  The sag is scaled by level (1, 0.9, 0.55, 0.3), the gasp before it and the fold after it are not.
- A clip that turns a bone a level has not is nothing to that level: Idle, Spit and Hurt are still one each for all four.
- What still crosses is folded inside the bulb (Sprout, Wither), and the jaw into the neck by a pixel as it clamps.

## 50. The Giant Pod: a plant 29 studs tall on 21 bones whose buds fill and throw, and its head alone biting, its clips as functions of a pose's numbers (the Mandrake's ultimate and Big Bite, 2026-12-08, uploaded, filmed in ror, not judged by the user)

The model is Models.md 72 (`Assets/models/Abilities/GiantPod/giant.py`); the clips are `GiantPod/anim/`, section 49's
method: `giant_clips.py` (every clip over a pose `G` with each pincer, third of the hood, leaf and vine its own number,
since a clip needs the sides apart; `measure`, `sheet`, `film`, `json`, `bake`, `transforms` for the cards and local
films), `build_rig.py` (`../GiantPod.blend` the plant, `../GiantPodHead.blend` the head), `export.py` (the head's Root
gets a sliver of a triangle: Roblox drops a bone with no skin), `vine_only.luau`, `cards.py` (`BogCore.CARDS`),
`unseen_clips.py` (`../unseen.py` on the clips' widest poses).

```sh
cd Assets/models/Abilities/GiantPod/anim
python3 giant_clips.py measure [Clip ...]; python3 giant_clips.py sheet; python3 giant_clips.py json
for R in Giant Head; do blender -b --factory-startup --python build_rig.py -- $R; done
blender -b ../GiantPod.blend --python giant_clips.py -- bake Giant; blender -b ../GiantPodHead.blend --python giant_clips.py -- bake Head
cp ../GiantPod*.blend <scratch>/ && blender -b <scratch>/GiantPod.blend --python export.py -- ../fbx Giant   # and Head
cd ../../SpitterPod && python3 upload.py --go     # then vine_only.luau on the lobs, strip, build_model.luau
```

| Clip | Length | Beats | What it is |
| --- | --- | --- | --- |
| GiantErupt | 2.2 s | `Roar` 0.8, `Slam` 1.5 | out of the floor nose up and quivering; vines flung out (right a beat behind left), rearing back with hood, pincers and jaws wide in a roar; slams its head on the floor ahead, everything snapping shut; kicks back up |
| GiantIdle (loop) | 4 s | | a heavy thing breathing and watching: two breaths, looks off and held, a lick and a click a loop |
| GiantSpit | 0.42 s | `Fire` 0.11 | drawn back, thrust along the shot, kicked back as the jaws snap; ends where it starts (a volley every 0.42 s) |
| GiantHurt / GiantCollapse | 0.45 / 1.6 s | | knocked back, hood clapped shut / sagging, the head hanging slack (the game sinks it) |
| GiantLobL, GiantLobR | 1.6 s | `Throw` 1.2 | ONE VINE'S BONES ONLY: an overarm throw, the vine drawn back like a scorpion's tail with the cup turned up, whipped over, the ball let go as the bud passes the top |
| HeadBite | 2.4 s | `Open` 0.8, `Snap` 0.88, `Chew1` 1.1, `Chew2` 1.38, `Spit` 1.66 | the head alone, its jaws a V about the upright; hood and pincers open and snap with the jaws; the tongue works on the chews |

- **A clip that keys some bones only does not survive the upload**: the FBX can leave unmoved bones out
  (`to_fbx.export(..., all_bones=False)`), but Roblox's importer gives the KeyframeSequence a Pose for EVERY bone at
  weight 1 (read back by downloading the asset), so the lob at Action4 would have held the giant at rest. The lobs go up
  as KeyframeSequences (`.rbxm` through Open Cloud's Animation upload) cut by `vine_only.luau` to the vine's poses, Rig
  and Root kept at weight 0 as containers.
- **A vine bone takes forward and up**, and the stem counters most of the vine's turn so the cup stays up (cocked
  straight back, the ball was hidden).
- **What `measure` caught**: a windup to the floor in 0.1 s (a 24-stud frame); a jaw past where it clears the neck;
  petals through leaves as both unfurled at once (leaves first now); the tongue lifted before the jaw opened.
- **Where the game reads the model** (`clips.json`): the mouth in the Head bone's rest frame, a bud's ball in its
  Vine_<side>2's, the slam's beak, the head's hinge at `Open` (Big Bite stands it on the knot's middle).
- **In the game** (`Utils/podFx`): `Models.Bog.Giant` (no scaling), the lobs at Action4 through `inertialBlend`'s
  one-shot. **Its buds fill on the server's timing**: a ball every `GLOB_EVERY` from the eruption (`Pods`'
  `NextGlobAt`); every client starts the next lob `BEATS.LobThrow` early and throws when `PodGlobbed` comes, timing the
  next from that word; a ball with no word in `LOB_HOLD` runs out of its bud, a word with no ball filling throws at
  once. `Utils/biteFx` plays `HeadBite` on `Models.Bog.BiteHead` grown 1.3 times (BogCore.Bite).

### Round 2: the painted giant, its grin acting with the head (2026-12-16, uploaded, filmed in ror, its clips checked in a Lobby playtest)

`GiantPod/pixel/anim/giant_motion.py` (Models.md 116) patches `giant_clips.py` rather than copying it: the same moves on the new shape, plus a
number a pose more, `maw` (the grin's two lips). `build_rig.py`, `export.py`, `lobs.py`, `cards.py` beside it; whoever wants the clips takes
`giant_motion.gc`.

```sh
cd Assets/models/Abilities/GiantPod/pixel/anim
python3 giant_motion.py measure [Clip ...]; python3 giant_motion.py sheet; python3 giant_motion.py json
for R in Giant Head; do blender -b --factory-startup --python build_rig.py -- $R; done   # then bake and export as above, on GiantPodPixel*.blend
python3 lobs.py                                    # the lobs' vines alone, straight from the numbers: no second upload to cut one down
```

- **The grin is a beat behind the head**: it gapes 0.1 s after the roar and shakes with it, clashes shut just after the slam and bounces on its own
  teeth, is jolted open by each shot, smacks its lips once an idle loop, and falls open with the collapse.
- **Bigger flowers, hood and antlers on the old moves**: the vines are hugged in less under the floor, a lob carries its flower higher over the
  leaf, the side petals fold less when hurt, the jaw hangs shorter in the collapse. Nothing of two bones goes through anything now.
- `measure` also says how far each stretch's foot leaves its cup over a clip: within 1.5 pixels, the neck 2.4 in the slam's fastest frame.
- `HeadBite` is unchanged (the same turns on the same joints), so it kept its upload.
- **An upload that times out may still have gone up**: `upload_asset` now names its operation in the error; ask it before sending again.

## 51. A launcher whose toad crouches, leaps and the next climbs in croaking, and a flying toad that kicks, tucks, squashes and hops, in code (the Frog Launcher, 2026-12-09, filmed in ror, not yet seen by the user)

Both by code on the baked pieces (Models.md 74): the launcher (`Client/Utils/frogAction`, `sharkAction` made for a
toad) and the flying copy (`Client/Utils/frogFx`, VFX.md 83). Every number is a named `Tune` field.

**The launcher** (`Ram`, `Frog`, `FrogJaw`, the bullfrog's twins `FrogBull`, `FrogJawBull` shown while it is next; the
five toadstools' `Charge` cells):

- At rest the toad breathes (its throat with it through the jaw) and croaks every `CROAK_SECONDS` with a jitter of its
  own, so launchers side by side croak apart: two quick drops of the jaw, the second bigger (rib-BIT), told as
  `OnCroak`. Past `IDLE_STUDS` it holds still.
- A shot: over `RELEASE` the toad crouches onto its haunches, nose up, mouth open, and rides the toadstool's punch as
  the copy takes over; the toadstool wobbles past its seat (`KNOCK`: a mushroom cap, a full sine, not the shark plate's
  half).
- The next toad climbs out of the dish by `FrogCore.RELOAD`, mouth open, snapped shut at `SNAP_AT`, pops past its seat
  and croaks once `CROAK_AFTER` later. The toadstools light one a shot toward the bullfrog, breathe in a wave when it is
  due, flare out as it goes. `preview_action.sh stills` films one shot.

**The flying toad** (`LeapFrog`: Body, `Jaw`, `Legs` about the hips):

- Every flight is a jump: legs straight out behind kicking off, tucked under coming down, mouth open as it leaves,
  stretched off the head and as it falls; on a head squashed flat and springing back a little over while it sits.
  **Squash keeps its bulk** (length and width by the inverse square root of the height's share), the jaw's hinge and the
  hips scaled with it, its Size written in steps (`PIECE_SIZE_STEP`).
- Its nose follows the arc, no faster than `TURN_RATE`, never past `PITCH_MAX`; a small wobble about its nose (none on
  the heavy bullfrog). The last hop turns its nose into the floor and it sinks out of sight.

## 52. A hero carried by code: flights, the idle while summons work, an ending's breath (the shop's shows, 2026-12-09, measured from the probe's log, filmed in ror)

UI.md's shop shows section has the user's words; the motion rules, which hold for any body a move carries by code:

- **Carried from one spot to another, a body flies or floats, never slides**: `ShopController/Stage/Show/Flight` eases
  with no jerk at either end (a quintic), lifts and bows over an arc, leans into its acceleration and banks into its
  sideways speed, in the body's own frame, held to a most (wings 0.26 rad, a float 0.18). A straight eased slide with
  the turn at its end read as a robot's.
- **A move that ends hands on where it left the body**: its last frame is usually short of its end, so a move whose
  time is past writes its end place and way before letting go.
- **A caster is never still while what it made works**: it directs (turned toward each target, the free arm thrust at
  it) or strains (surges on a pulse, a shiver of two slow waves, the head after what it pours out). Found by the hero's
  limbs against its torso plus its travel and turn, a second at a time.
- **A breath is in the chest, the head held near level against it**; a laugh in the shoulders, never a nod or a jolt on
  a beat. A wing kick restarts the beat and drops the body a tenth of a stud: never one per gesture.
- **R6 arms opened out leave a gap under the shoulder** (they turn about a pivot outside the torso): slide the arm
  along the torso's side axis until its top inner corner meets the torso (`Hero`'s `armIn`).
- **A limb reaches its pose on the beat that puts the body there**, never eased in after the body has stopped: that
  reads as a slide.

## 53. The Gargoyle's tail: stone with a living end, in code (2026-12-09, filmed in ror, played in a Lobby playtest, not judged by the user)

`EquipmentWearController/GargoyleTail` (`Joints.Rig` leaves `Tail<n>` names to it when a `Spade` is there; stepped with
the wingbeat). The Stone Tail (Models.md 75): kills, blows and tricks reach it through `Joints`, the casts through
`EquipmentWearController.WingsCue` (with no wings worn too). Eight joints, each a spring toward a sum of layers in its
Pivot's frame (yaw about Y, then pitch about X), eased into make_gargoyle_tail.py's `JOINT_LIMITS`.

**Its own style, not the Minotaur's** (the user: "these ones should have its own style"). The bull's is a heavy whip
(sway wave, swishes, side lashes); this is stone with a living end, every layer different in kind, not only in numbers:

- **Springs by place**: the root slow and nearly settled (9 rad/s, 0.68: never a wag), the last two quick (15 and 18).
  The root heaves, the blade snaps.
- **Standing**: no sway wave. The curl breathes, the whole J leans slowly with the end leaning against it, and every
  2.5 to 7 s **the blade twitches** aside, fast out and slow back (a cat's tip: the last three joints).
- **Walking**: the hips swing it with the gait. **Flying**: streamed out behind, a beat's wave down it; **turning, it
  bends into the turn as a rudder**.
- **A kill cracks it as a whip, vertically**: the curl draws up and back, the wave snaps out down its length and the
  blade comes round, the amber flaring and the kit's `Chips` and `WingTrail` thrown off the blade's point in its painted
  amber. A run of kills holds it raised, poised. **A blow** clamps it, flicks the blade and **shivers** it (13 Hz); a
  landing is a thud, no bounce. Stone Ward cracks it hard, Shatter coils it shaking until its fire beat, Awakening holds
  it raised.
- **The legs come up under its root** (at the waist, where the user put it): a leg under it lifts the first length,
  eased, read off the legs as drawn. **Legs swung back count only in flight**: the default R6 walk swings each leg 74
  back to 66 forward, so on foot every step crossed the threshold and the root jumped (the user: "the tail snaps
  up-down when I walk"). **Not cleared, no joint can, the user's to decide**: the walk's back leg goes 0.2 studs into
  the first length (as into any tail at the hips), and an axe swing's torso turn 0.25 into the leg; clearing it is the
  model's (a higher root, which the user sent back) or the body pose's.
- **Glow writes** go to the Spade's appearance only, looked up at each write, when they move 0.05; drawn outside the
  character (`wornLooks`), they rebuild nothing.

Checked (`Assets/effects/gargoyle/README.md`, "The class's tail"): `preview_tail.sh` films the real module on foot and
in flight; `check_tail_motion.py` poses the model by every frame against the body, the legs as drawn, the floor, itself
and both wings. In a Lobby playtest: moving on the real body, kills cracking it, no errors. Not seen by eye in the
engine. The horns have no motion.

## 54. A chest that shakes, pops and settles on 6 bones: the ask for its clip, filmed offline (the Wooden Chest, 2026-12-10, no clip yet, not judged by the user)

`Assets/models/Events/WoodenChest/film.py` (Models.md section 77) poses the generator's own bones frame by frame and
draws them with no Blockbench and no Studio: `preview/open.mp4`, `open_sheet.png`. It is what the bones are FOR, written
down before any clip is authored; `rig.json` holds the same four poses the build proves clear (Rest, Ajar, Fling, Open).

- **Three beats, 2.6 s**: a shake that grows over 0.8 s (the lid chattering open to 9 degrees at 7 a second with Gold's
  light in the gap, the whole chest rolling 4.5 degrees and hopping 0.1, the lock and the bails swinging out), the pop
  (a hop of 0.5 studs in 0.3 s, the lid thrown from 0 toward 106 degrees), the settle.
- **Every curve is a spring let go, never eased to a stop** (`spring`): the lid at 3.4 Hz, damping 0.42, overshoots to
  about 130 and comes back; the loot jumps 0.4 and settles at 0.1; the bails swing out 40 degrees and die away.
- **A hung thing is posed by where it would hang, then by what stops it.** The lock hangs plumb, so against the lid it
  turns back as far as the lid has opened; past 88 degrees the lid's own rim stops it, and it comes off the rim at
  half its speed (a knock). On the pop it is left behind 44 degrees first. Hinged from the wrong edge it had no such
  rest and stuck out as a visor (Models.md 77).
- **What a bone may do is proved in the build, not found in the clip**: the end of each bone's travel is a pose of
  `POSES`, and the build fails on pieces of different bones through each other in any of them. A clip stays inside
  those ends (the lock never past -88 against the lid, the loot never over 0.4 up, or its foot leaves the box).
- **A body that cannot be scaled squashes by its parts**: the engine turns bones and does not size them, so the pop's
  squash is the lid overshooting, the loot jumping and the whole chest hopping, not a `Size` write.
- Not done: the clip itself (a KeyframeSequence on the six bones, or the curves in code as the Boulder's are, section
  48), its sounds, and the parachute fall before it.
- **Built as curves in code** (`Client/Utils/huntPieces`' `poseChest` and `rattlePose`, 2026-12-12), and every chest's
  moves are now its rarity's grade (`chestFx`, VFX.md 97): the Wooden Chest's are these numbers; each rarer chest
  builds longer (0.8, 1.05, 1.45, 2 s), its knocks speeding up as it builds (7 a second steady, then 7 to 8.5, 6.5 to
  9.5, 6 to 10: the phase is the speed's integral, so the beat never jumps; past about 10 a knock is four frames and
  reads as jitter), lifting its lid, lock, handles, hop and roll further. The rarer three **hush** before the pop
  (0.12, 0.2, 0.24 s: the lid slammed shut over 35 ms, the body eased still over 80 ms as a 0.7 degree shiver comes
  in, the light dropped to a third), the Epic and the Legendary **lift off the floor** as they build (0.9 and 2.4
  studs, eased in, bobbing on a slow wander) and fall back through the hush, so the pop is the slam. A rarer chest may
  **tease** on the way (30%, 55%, 65%: the lid thrown 30 degrees and slammed in 0.26 s). The pop throws the lid at 3.4,
  3.8, 4.2 and 4.6 Hz (damping kept at 0.42: by the lid's length, a bigger overshoot would swing the Legendary's lid
  down through the floor behind it), hops 0.5 to 0.9, rolls 3 to 6 degrees and twists about its up 0 to 8 (each a
  decaying wobble), its handles swinging 40 to 66. A floating chest reads only with something on the floor under it: a
  pulse of its light and a stir of dust each knock (VFX.md 97).
- **The rattle is never one wave repeated** (the user, round 2: "the chest moves in the exact same pattern over and
  over again ... linear ... very robotic"): the first build's lid, lock, handles, hop and roll were sines of one beat
  at one strength, so every knock was the last one again. Now each knock has its own strength (0.5 to 1.15 of the
  build, by a hash of the knock and the chest's seed, steady through that knock) and side; the lid is a rounded arc
  over 55% of a knock with a smaller second clack, the lock and handles a beat behind it; the body rocks on the last
  four knocks added up (each a damped swing easing in from rest), so the rocks overlap into one motion instead of
  starting again each knock; the beat drifts off even by a slow wander (three waves that never line up), as do a sway,
  a twist and the float's bob. Checked by a plot of the lid, roll and height a frame (`Assets/effects/chest/preview.sh
  trace`, its TRACE lines).

## 55. The mummies' clips: nine sets on the R6 body, as controls, with slides (2026-12-13/14, four takes, the fourth "Good"; uploaded and in the game, Models.md 101)

`Assets/models/Enemies/Mummy/`: asked for as "the animations for the mummies ... r6 and have their own style just as
our references. Make sure its the most satisfying and juicier it can be." Section 20's way of moving, on the enemy rig:
the torso acts (it drops, leans, twists, is carried ahead), a leg slides up into it for a knee, the two sides never
mirror. So **these clips slide bones as well as turn them**: a set is its own body's (a unit is R6's stud times the
body's size, read off the rig), and a heavy's set is the same file baked at 1.5.

**Round 5 (2026-12-14, filmed, in Blockbench; uploaded after round 6 and built into the Game, Lobby and AFK places, not played in Studio): every clip the mummies' code already asked for.** The
Falcon's flight, hover, Dive, Stun and TakeOff and a Spawn that goes up; the Guard's Charge, Run and Skid; the Priest's
Cast with its throw at 0.9; the Colossus's Stomp; the Fossil Guard's own set at its 2x. Films in `preview/anim_<type>.mp4`
and `preview/falcon_flight.mp4`. The Falcon's `Attack` left its set (no data plays it). Only the clips that changed went up again
(the live copies downloaded and compared key by key first: the Falcon's Dive, Idle, Spawn and Walk, the Priest's Cast;
the old ids in `fbx/ids_replaced.json`), each read back identical. Still to do: its rest pose as the flying one (a mesh
rebuilt, its clips baked against the new rest).

**Round 6, the user: "the legs go too much inside the torso ... move them forward, just like the r6 references"; "the
staff just goes through the arm ... he launches it like a javelin, but it's a staff, he should use it like a mage"; "the
dive of the falcon is like horizontally instead of diving full head on".**
- **A raised knee is the leg LIFTED, upright, with its top carried ahead of the hip: never sunk into the torso, never
  swung out ahead.** The Stomp's foot was a planted point lifted 1.5 (the leg slid 1.47 up into the stone); then a hung
  leg swung 64 ahead ("extending the leg forward instead of rising it up"). It is lifted 0.8 up its length with its top
  carried 0.8 ahead and turned only 12 (`pose_still.py` compared three tops from four sides first), so it rises in
  front of the torso with the foot under the knee. A clip's sheet can miss its top: `peek` puts that moment on it. Read it as legs.py's `along` before looking (the reference walk 0.51, run 0.77,
  idle 0.1): the kit's "slid" counts the top carried ahead too and does not tell. The same on the Falcon's tucks.
- **A held type's arm rests already turned** (the Priest's is pitched about 50 ahead round its staff): `ra_p` -100 put
  it straight up with the upright staff running through it. A staff is checked against the arms by points sampled
  ALONG it (its vertices are only at its ends: a pole through an arm hit none). The Cast is a mage's: lifted before it,
  driven ahead crystal first, never swung.
- **The dive's pitch is the code's, along its real path** (`mummyMoves.Tilt`): the server carries it level at one
  pace while its height falls as `1 - s^2`, so the old fixed 72 left the head above level all the way down. It is
  aimed down the line to its mark now (40 to 75 under level), its corkscrew done by 0.8 of the way, its talons swung
  under it from 0.82 (the clip throws the legs ahead and flares the wings there). `falcon_flight.py` mirrors it.

### Before authoring an R6 enemy's clips: the order that would have saved three takes

The user liked "the personality of each one" at the first showing and sent the motion back three times. Every fault
was one of these, and each has a number to read before a film is made:

1. **Read the reference's numbers first, on our body** (`Assets/animations/R6Reference/legs.py`, section 56's table):
   the legs' swing, how far their tops leave the hips, the torso's lean and how far it sits BACK. Write the walk's
   legs with `mummy_clips.stride` from those, never by aiming a leg from its foot at its hip.
2. **Give each type one idea** (the table below) and keep it through every clip; that part was accepted as shown.
3. **A curve passes through its keys** (`K`): no stretch eases from rest to rest unless a stop is meant. An ease of
   its own is for a fall or a throw. A loop's keys are `K(..., True)`.
4. **No two parts of a body on one number.** A blow's chest, each arm and the head read the same curve on their own
   clocks (`together`), arriving as one on the blow; `SMOOTH` gives the rest of the overlap. Name what must stay
   sharp in `raw` (a bird's head), and leave a thing with no joints unsmoothed.
5. **Every rule is continuous**: a floor rule, a clamp, a landing's dip is a `max` or a `kick`, never an `if` on a
   threshold or an `exp` that starts in a frame.
6. **Read `measure` before looking**: the sharpest change of speed a frame (a walk under about 0.2 units, a blow's
   landing under 1), under the floor (0 on a walk), "A LEG OUT OF THE TORSO" on a blow or a fold, the blow's time.
7. **Check what is held against what is behind it** (a lid against the legs: `Body.lid_depth`), and a fist or a staff
   against the floor.
8. **Then film, and film it beside the reference** (`arczi_vs.py`); load it into the open Blockbench (below) and say
   what was judged from sheets only.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=<1..5|embalmer|cat|croc|ushabti|guard|priest|falcon|colossus|fossil> python3 mummy_clips.py [measure] [sheet] [film] [bb] [game] [only=Walk,Attack]
python3 falcon_flight.py [stills [window=a,b]]   # the Falcon as the game draws it: inside mummyMoves.Tilt, at flightLift's height
MUMMY_DESIGN=<type> python3 pose_still.py out.png '{"la_o": 90}' ...   # poses from controls, four sides: which way a control turns
lune run clips_to_rbxm.luau clips/<Set>.json     # clips/<Set>/<Clip>.rbxm: KeyframeSequences, 60 keys a second
# after mummy.py writes a .bbmodel new, run `bb` again: the generator writes the file without its animations
```

| Set (`AnimationSet`) | Clips (blow at) | Its one idea |
| --- | --- | --- |
| `Mummy` (the five looks) | Idle, Walk, Attack (0.6), Spawn | lurches onto its left leg and drags the right; one arm reaching, one dead; an overhand chop out to the side and down |
| `MummyEmbalmer` | Idle, Walk, Attack (0.6), Wrap, Spawn | hands always winding in front; the mask looks about in snaps; a backhand lash; `Wrap` is its loop over a fallen body |
| `MummyCat` | Idle, Walk, Attack (0.6), Spawn | low and bounding, head up against a 42 degree lean; a pounce off the floor, both paws raking across |
| `MummyCroc` | Idle, Walk, Slam (1.0), Spawn | wide and heavy, head locked; both fists out to the sides, over, and down, each under its shoulder; a roar on waking |
| `MummyUshabti` | Idle, Walk, Fuse (1.2), Spawn | a statue has no joints: it walks by rocking edge to edge of its base (`legs_rigid`, `floor`); the Fuse prises its arms and head off the body |
| `MummyGuard` | Idle, Walk, Attack (0.6), Spawn, Charge (0.6), Run, Skid | the lid is authored (`sh_t`, `sh_r`) and the arms solved onto its grips; the bash is the whole body behind it; the charge a bull's: down behind the lid, the back foot pawing at 0.3 (where `mummyMoves` kicks the dirt), its end the Run's first steps; the Skid braces, thumps the lid down, slumps on it heaving and looks back over its shoulder for who it missed |
| `MummyPriest` | Idle, Walk, Cast (0.9), Spawn | the staff stays upright whatever the arm does (`st_r` is in the torso's frame) and its foot on the floor (`st_ground`); the Cast hauls it overhead with the free hand open on the other side, whips it over at 0.9 (the orb let go), points at the mark while the head follows the orb's arc, and closes a fist as it lands (1.8) |
| `MummyFalcon` | Idle (a hover), Walk (its flight), Dive (1.2), Stun (loop), TakeOff, Spawn | its arms are wings that never stop beating (`wing`, `_tw` below); the game tilts and lifts it (`mummyMoves.Tilt`, `flightLift`), so it is judged in `falcon_flight.py`, never on its sheets alone |
| `MummyColossus` | Idle, Walk, Slam (1.2), Spawn, Stomp (0.6), Throw (1.6) | stone moves late and stops hard: each footfall rings through it (`decay`); the Stomp a sumo's, the knee hauled up 1.5 over the standing leg; the Throw a bowler's straight arm (section 61) |
| `MummyFossil` | Idle, Walk, Attack (0.6), Spawn | a raptor of sandstone: hunched, arms held up, the head kept level and still while the body moves under it, turned in snaps (`raw`), the tail swung by the hips; a lunging bite; a screech on rising |

- **`anim_kit.py`**: a clip is a function of time returning CONTROLS (its docstring lists them); `Body.pose` turns
  them into each bone's turn and slide, `bake` runs springs and the floor rules, `measure` prints what to read first.
- **A wing is an arm turned about its own length** (`la_tw`, `ra_tw`, 2026-12-14: applied before the arm's other turns,
  so the feathers lie flat behind it at any height; `la_p` twists only a level arm). The Falcon's beat (`wing`): down
  60% of it, the arm hanging at the top, pressed flat (`_tw` about -78) going down and edge on (about -25) going up,
  swept forward near the foot, the right 0.035 behind, four beats of four sizes a loop, the body up a tenth after each
  foot (Animations.md 46). Its spread display is `_o` 132, `_tw` -20 (a V of fanned gold); `_o` 158 read as hands up.
- **A clip the game tilts is filmed tilted**: the Falcon's Stun and TakeOff first looked right on their sheets and were
  wrong in the air (the server lifts it from the stun's last frame, so the push-off must be done by 0.3 s).
- **Hung legs for a clip that runs into a run** (the Guard's Charge and Skid): `mix` cannot blend a planted foot
  (`lf`) into a hung leg, so those clips hang theirs throughout (`guard_hung`, the tops sat 0.3 back as standing legs
  are, or they stand 0.76 into the lid and push it off the hands).
- **A planted foot is a point on the floor** (`lf`, `rf`, for idles, blows and spawns; a walk's legs are `stride`,
  section 56): the leg stands from it, leaning only half of the way to the hip (`stand`), and on the edge of its sole.
- **A leg slid up into a torso that leans another way comes out of its back.** First sheets had every deep fold (a
  slam, a crawl out of the sand) with a leg standing through the spine. `over` carries the hips ahead until standing
  legs lie along the lean; `measure` prints "A LEG OUT OF THE TORSO" (not for a Walk, whose legs leave the hips on purpose).
- **A held type's turn is applied to the mesh as held** (the game's bones rest at identity): `Body.model` carries the
  rest faces by `turn x held`, never mummy.py's `rig` (`held x turn`), which is right only for arms that hang.
- **Blockbench's keys from a matrix** (`bb_keys`): the turn in Blockbench's axes (x and z flipped) is `Rz Ry Rx`, the
  rotation key is (-x, -y, z) of it in degrees, the position key (-x, y, z) in pixels. Checked in the open Blockbench:
  fifteen points of five clips, Guard's lid and Priest's staff among them, land where `Body.world` puts them to 0.01.
- **Round 2, the user: "some steps read as a snap ... the mummy in a frame goes a little underground in a snap. Most
  of the animations are robotic, they need to be smoother (I'm not talking about the snaps on purpose ...), the
  smoothness of the 'coming back' ... the slam of the mummycroc that it moves the arms like linearly ... the legs of
  the mummy guard are getting through the shield."** Each had a cause in the kit, none in a clip's idea:
  - **Every key was a stop.** `K` eased each stretch from rest to rest, so a move of four keys was four moves. It is
    now one curve through its keys (a stretch with no ease of its own is carried through at its neighbours' speed,
    never past a key; `K(..., True)` joins a loop to itself); an ease is kept for what is meant (a fall, a throw).
  - **A whole body on one number moves as one piece.** The slams drove torso, both arms and head off a single `up`:
    lockstep. Each part now reads the same curve on its own clock (`together`: the chest first, one fist, the other,
    the head last on the way up, as one on the blow), and every control runs through `SMOOTH`, a spring a part with
    part of its lateness given back, so arms and head trail and overshoot a little and a blow still lands on time.
    `raw` names what stays as written (the Falcon's head); the Exploding statue is left whole (`smooth=False`).
  - **`draw` was `x^0.8`**: off at full speed, then a dead top ("linearly"). It starts from rest and slows to its top.
  - **A swung foot left the floor from standing and its lift had no slope limit** (`sin^0.7`): `step` now leaves and
    meets the floor at the floor's speed and rises from nothing. A landing's dip was an `exp` from one frame to the
    next; it is `kick` (there in a few hundredths, never in a frame).
  - **The frame underground**: the rule standing a leaning leg on the edge of its sole was switched off the frame the
    foot left the floor. Rules like it are continuous (a `max`), never an `if`.
  - **The Guard's lid at rest leans its foot in to 0.3 from the shins**: its Walk and Attack carry it top back, the
    strides are shorter, and `bake` moves it ahead of any leg that would pass through it (`Body.lid_depth`).
  - `measure` prints the sharpest change of speed a frame and when: a snap is a spike there (walks now 0.03 to 0.16
    units, a blow's landing about 0.8). A fist that reaches the floor rides up its shoulder instead of going in.
- **Round 3, the user: "the legs are a little back of the body, from the r6 references animations I see the legs
  more like forward on run / walk."** Measured both: the front foot of the reference run reaches 1.24 units ahead of
  the torso's middle (0.99 in its crouched walk); ours reached 0.2 to 0.5, because the lean and the hips' carry put
  the torso ahead of a stride laid evenly round the Root. Every walk's `step` now reaches further ahead than behind
  (front foot 0.6 to 0.9 ahead of the torso's middle). It was still not it: a longer stride of legs aimed at the
  hip is the same wrong leg. Section 56 is what the legs needed, and replaced `step` in every walk.
- **Into the user's open Blockbench:** `loadModelFile({path, content, name})` through the MCP's `risky_eval` for each
  `.bbmodel`, then Animate mode and a clip selected; to load a new take, close each of those tabs that is `saved`
  (`await project.close(true)`) and load it again, skipping any the user has changed. The MCP's tools drop out and
  come back between calls: fetch `risky_eval` again with ToolSearch.
- **In the game** (2026-12-14, Models.md 101): each set under `Animations.Enemies.<Set>`, named by
  `TEnemy.AnimationSet`. A blow not at 0.6 says `ClipImpact` (the Croc's Slam 1.0, the statue's Fuse 1.2, the Priest's
  Cast 0.9, the Falcon's Dive 1.2, the Colossus's Slam 1.2). The Spawn clip is the arrival (section 58; `TEnemy.RiseSeconds`, its
  length: the server holds the body that long and the client plays it in place of the drop and fade). The Embalmer's
  `Wrap` loops for its wind-up. **Still open**: the Colossus's slow walk reads as "stops" to `measure`, left as its
  character; its headcloth's wing touches its shoulder at one key of the Walk (Models.md 99).

## 56. How an R6 walk's LEGS move: hung ahead of the hip, straight, the back one trailing far (the arczi clips, 2026-12-14; the mummies' walks rebuilt on it, "Good")

The user, of section 55's third take: "Still the legs are pretty strange compared to the good animations
(`Assets/animations/R6Reference/arczi/preview/vs_colossus.mp4`). Study them thoroughly." The clips are
`R6Reference/arczi/` (`walk_v1`, `walk_v2`, `run_v1`, `run_v2`, `idle`; `arczi_dump.luau`, `arczi_film.world` puts one
on any of our bodies). Read as section 20 says, in the world, each leg as: its swing, its toe, how far its top is
from the hip along its own length and ahead of the hip in the torso's frame, and where its sole is.

| | walk_v1 (1.1 s) | run_v1 (0.6 s) | idle | ours before |
| --- | --- | --- | --- | --- |
| Leg ahead as it lands / behind as it leaves | 25 / 43, 49 leaving | 35 / 92, 100 kicked up | 4 to 6 | whatever aimed it at the hip |
| Its top ahead of the hip: landing, trailing, carried through | +0.5, -0.4, +0.65 | +0.76, -0.35, +0.85 | +0.2 to +0.35 | 0, always |
| Slid along its length: trailing, in the swing | -0.28 (pulled OUT), +0.5 | -0.38, +0.77 | +0.1 | only ever up |
| Toe out, leg out to the side | 1 to 4, 0 | 2, 0 | 1 to 3, 2 to 3 | toes 6 to 22 out |
| Sole against the floor | -0.16 to +0.17 | lifted 1.0 behind | -0.06 | on it |
| Torso: lean, drop, carried, twist, roll | 6 to 11, 0.09 to 0.16, 0.1 to 0.19 BACK, 7 each way, 1 | 22 to 27, 0.16 to 0.31, 0.2 back, 20, 3 | 4 to 7, 0.1, 0.1 to 0.15 back | leaned and carried AHEAD |

- **A leg is not aimed from its foot at its hip.** It hangs from a point that travels: ahead of the hip as it lands and
  as it is carried through, behind it as it trails. That is why the legs read "forward": the torso sits back over them.
  Aiming the leg at the hip (sections 55's first three takes) puts every leg under or behind the body.
- **The back leg goes much further than the front one**, and is pulled a little out of its hip as it trails; the knee
  is the slide UP in the swing, with the top carried ahead.
- **Legs stay in the body's fore-and-aft plane.** No toe-out, no splay, on a walk (a dragged foot is the one exception
  kept: the Mummy's right).
- **As built:** `mummy_clips.stride` writes a walk's leg from those numbers (`front`, `back`, `kick`, `reach`, `trail`,
  `carry`, `lift`, `pull`), each type its own; `anim_kit`'s hung leg takes `ll_z` / `ll_x` (its top off the hip) and
  never goes into the floor. A PLANTED leg (idles, blows) now `stand`s: it leans only half of the way to the hip, so
  the torso sinks and travels over a leg that stays nearly where it stood (at most 0.7 from the hip, 0.3 pulled out).
  The Colossus's walk measured on the same table: swing -24 to +37, top +0.47 to -0.45, slid -0.26 to +0.42, toe 0.
- **Check:** `MUMMY_DESIGN=<type> python3 legs.py` prints the reference on that body and `legs.py ours [Walk]` ours on
  the same columns; `MUMMY_DESIGN=colossus python3 arczi_vs.py` films the two side by side. Accepted ("Good", 2026-12-14).
- **Still ours to decide per type:** how much of the reference's stride a type gets (a statue's is short), and a blow's
  stepping leg, which now stands while the hips pass it (its top shows 0.7 off the hip in the Mummy's and the Guard's).

## 57. The drop pod's player clips: an R6 body whose root is held on the pod and whose Torso does all the travel (2026-12-14, filmed offline on a stand-in, uploaded; the first take sent back, the second not judged yet)

Asked for as "change the helicopter in-game for the drop pod ... each player can have different random poses ... the
poses should look cool and make the players 'aura farm', just like in samm ... make the new animations of going in,
going out". Fourteen clips for a player's R6 character in the drop pod (Models.md 100), in `Assets/animations/Pod/`.

```sh
cd Assets/animations/Pod
python3 pod_clips.py measure [Clip ...]   # read first: sharpest change of speed a frame, what the body is in, the seams, the joints
python3 film.py poses [stills]            # preview/poses.png (the six, the lobby's view), poses_wide.png, poses_side.png, poses.mp4
python3 film.py moves                     # preview/moves.mp4: GetIn, Seat, Launch, Ride, Impact, Seat, GetOut, front and side
python3 film.py walks                     # preview/getout_getin_sides.mp4: both walks from the side, three quarters and above, then at half speed
python3 film.py look <Clip>[@seconds]     # one moment from the front, three quarters and the side
python3 film.py sheet <Clip> [n]          # n moments of a clip, front over side
python3 pod_clips.py json && lune run clips_to_rbxm.luau   # clips/<Clip>.rbxm: KeyframeSequences, 60 keys a second, Action
python3 upload.py [--go]                  # ids.json (permanent: a changed clip needs its name taken out first)
                                          # and `put_station.py clips` from the root: the station samples its own copies
python3 pod_clips.py luau                 # src/Global/Shared/Utils/podClips.luau (ids, seconds, loops, events, steps, POSES, OUTS)
```

- **The contract**: the HumanoidRootPart never moves. It is held at the pod's seat root, `CFrame.new(0, 3.5, -0.4)` in
  the pod Model's frame (the door toward -Z), facing out of the door; every clip carries the Torso from there (the
  RootJoint's Transform), 6 studs out to the ramp's foot for GetIn and GetOut. So a body is put in a pod by standing
  its root on the pod and playing a clip, and one clip serves the lobby's real characters and the match's copies.
- **The kit** (`pod_kit.py`): a clip is a function of time returning controls in body words (a point is P(x, y, f),
  f studs out toward the door; a limb is a direction (out, up, fwd) and a slide off its joint, R6's elbow and knee; a
  hand or a foot can be PUT at a point and its limb is solved to it). `K` is one curve through its keys. Legs keep to
  the root's frame turned by the torso's yaw only, so a torso that leans back does not lift sat legs. `settle` turns
  put hands and feet into numbers, so clips seam by `mix` (a one-shot's ends are carried into the clip it joins:
  every seam reads 0.0000 off). `ground` slides a leg up by however much its sole's lowest corner is under the floor
  it is over (the cabin 0.8, the ramp's slope, the ground 0): a `max`, never a switch.
- **A sat R6 leg turns about the Torso's foot, as Roblox's own sit** (the user's, 2026-12-21, of a body that "looks a
  little silly seated": B of four heights, `preview/sit_1_cushion_lowered.png`): half its stud of thickness over that
  line, half under, so 1.5 of the Torso's 2 studs show over the thighs. The first clips had the legs slid 0.5 up onto
  the cushion (`SAT_R`, `SAT_L`), which hid half the Torso. **So a seat's cushion is half a stud UNDER the seated
  Torso's foot**: the pod's went from 2.5 to 2.0 and nothing else moved (the root, the head on its rest, the hands,
  the cameras). Every seated clip was made and uploaded again; PoseLounge sits 0.14 lower for its slouch, and PoseEdge
  0.36 higher and 0.33 further out, over the arm rests' deeper sides. The clips and ids before:
  `Assets/models/_before_seat_b`. The kit reads the cushion and the step off the pod's `rig.json` (`drop_pod.py`
  first, then the clips). In a Game playtest: the Torso's foot 0.5 over the cushion through Ride, Impact and Seat.
- **A limb pointing ahead shows its front to the sky** (`limb_turn`): a direction alone leaves the turn about the
  limb's length open, and a sat leg must show its shin up as a hip turned 90 degrees does.
- **`measure` knows the pod**: the seat's pieces, the pack, the step, the walls (they lean in), the ceiling and each
  floor as boxes from `drop_pod.py`'s numbers, and the body's own head and torso. Read at first run: arms through the
  walls in GetIn's turn (flung out a whole stud in a cabin 5.2 wide), folded arms in the arm rests, hands behind the
  head in the pack, a hand put so near its shoulder that the arm flipped (the Impact, 124 degrees in a frame: a hand
  put somewhere needs its shoulder kept over half a stud from it).
- **The joints are the engine's own**: `transforms` writes each Transform as `C0^-1 * Part0^-1 * Part1 * C1` and
  `parts_from` builds the parts back (0.00002 off); and in Studio (Edit, an unparented rig from
  `CreateHumanoidModelFromDescription`, nothing added to the place) the rig's own C0 and C1 with the baked numbers put
  GetIn's first key standing upright at the ramp's foot facing into the pod with its right arm on its right, and
  Seat's on the cushion facing out with its legs ahead.

| Clip | Seconds | Its idea | Events |
| --- | --- | --- | --- |
| `GetIn` | 3.26 | from the ramp's foot facing in: two strolled steps up the ramp at the reference's cadence, round on the spot over the next two (a pivot on the planted foot), the hips back and down into the seat, legs up one after the other, hands to the grips, a breath out | Step1 0.49, Step2 1.04, Step3 1.59, Step4 2.14, Sit 2.86, Grip 2.94 |
| `Seat` | 4 loop | hands on the grips, legs together on the cushion, breathing, a look each way, a shift in the seat | |
| `GetOut` | 2.85 | a breath, the weight ahead over the knees, hands off the grips one after the other, feet down in front of the step, up; three placements (the left on the ramp, the right past its foot, the left beside it) with the reference's legs, twist and arm swing; the hips settle back over the feet | Rise 0.5, Step1 1.45, Step2 2, Land 2.55 |
| `Ride` | 0.8 loop | pressed back and juddering: every part on its own whole number of waves over the loop (5 to 15), so nothing moves as one and it joins itself | |
| `Impact` | 0.7 | from Ride: the hips squashed, the chest thrown at the grips, the head whipping down after it (48 degrees, 0.08 s late), the legs kicked up one after the other, back into Seat | Hit 0 |
| `Launch` | 1 | from Seat: a beat of float (0.45 off the cushion, legs and head drifting up on their own clocks, the hands holding), slammed back, into Ride | Float 0.12, Slam 0.6 |
| `PoseBoss` | 6 loop | sat back, arms folded, a leg thrown over the other, chin down; a slow look up at the lens | |
| `PoseLounge` | 6 loop | slouched across the seat, a leg over an arm rest, an arm along the other, the head rolling back | |
| `PoseLean` | 5.5 loop | on the seat's edge over its knees, feet planted wide on the floor, arms down between them, head up; cracks its neck | |
| `PoseKick` | 6 loop | leaned right back, hands laced on the belly (a hand drums), legs out and crossed | |
| `PoseDoor` | 5.5 loop | up out of the seat, a foot on the step and one at the door, a hand high on the door's post, hanging out and looking round | |
| `PoseEdge` | 6 loop | sat on the cabin floor's edge, legs down the ramp, back on one hand, the other on a thigh | |
| `PoseDoorOut`, `PoseEdgeOut` | 0.5 | those two are out of the seat (1.9 and 3 studs): a hop back into Seat, where an Animator's fade would slide the body | Sit 0.4 |

- **The first take was sent back** (2026-12-14): "PoseKick has the arms too disconnected upwards from where the
  shoulders should be"; "the getout and getin animation are too fast and not cool enough, the player seems in a
  rush, he is extracting peacefully, he should be chill and cool just like the run / walk animations ... the
  animations that you did don't even move the legs / arms or the whole body how it should and how the saved
  animations references do". What it was: GetIn 1.4 s and GetOut 1.2 s of hand-keyed running hops, and two arms
  stood straight up beside the head.
- **A walk in a clip is the reference's walk, solved** (`pod_clips.Walk`): each leg is section 56's table by its
  place in the cycle (swing, its top ahead of the hip, slid along itself: `REF_*`, at the reference's 1.1 s a cycle),
  scaled by a gait that grows from a stand and closes to one; the hips are not keyed but carried over whichever
  foot bears the weight (the two stance weights add to 1 and cross over 0.08 of a cycle), so a planted foot stays
  put and a turn is a pivot on it; the hips' height is the weighted legs' need eased over 0.07 s, so a step up
  the ramp is climbed, and a leg whose sole is under its floor takes it in its knee. `Walk.solve` finds the stride
  that ends the walk where the contract says (GetOut 0.79 of the reference's stride, GetIn 0.52), and `straight`
  starts it as far aside as it takes to end on the middle line. `swagger` is the body over the legs from the same
  clip: 7 degrees of twist toward the landing leg, the head turned back against it, an arm 31 ahead and 11 behind
  with its shoulder carried 0.36 with it, the left arm later and smaller than the right.
- **Count the steps before picking the seconds.** 4.3 studs is two of the reference's strides: four placements made
  them half size (mincing), three made them 0.79. A pivot of 180 degrees on two feet carries the hips about 1.3
  studs back, so the walk in stops at 4.05 out and the turn brings the body to the seat.
- **Every foot that lands is a step** (`Steps`, the footsteps the riders play through `FootstepsController.StepOn`):
  the walk's landings (the left on its whole phases, the right on the halves) and, getting out, each foot set down
  out of the seat, where its sole first reaches the floor. Each says whether it lands on the pod (its metal: no
  dust) or the ground past the ramp's foot (that floor's sound and dust). Worked out from the baked clip, never typed.
- **A clip that starts standing is joined in its stride** (2026-12-27): GetIn stands still at the ramp's foot for 0.2 s, so
  a body walking up stopped dead before it walked in. It is taken from 0.3 s in, where it goes at 5.3 studs a second, and
  the walk before it is one curve that ends there at that speed (Architecture.md, `WalkIn`). A turn is capped by its speed
  (8 radians a second), never by an ease alone: 180 degrees eased exponentially began with 41 in one frame.
- **A raised arm on R6 reads as an arm come off**: its end stands over the shoulder beside the head. `measure`'s
  solids do not see it; the number that does is the arm's top-face middle against the shoulder's top (0 hanging,
  0.71 level, 1 straight up). PoseKick was 1.11 with 0.3 of slide outward, and is 0.36 folded onto the belly. Still
  over 1: PoseBoss's folded arms (1.63, slid across the chest on purpose), Impact (1.45, a frame), GetOut (1.25,
  hands on the grips as the chest comes ahead), PoseLounge (1.03), Launch (1.02); PoseDoor's arm is up on the post.
- **Measured, second take** (the sharpest change of speed a frame): GetIn 0.070 and GetOut 0.063 studs (0.26 and
  0.37 before); planted feet drift 0.02 to 0.09 studs a step walking out, 0.05 to 0.12 walking in and turning; soles
  tip up to 0.36 through the ramp at toe and heel, as the reference's do on the flat (0.17 to 0.3). Cleared:
  PoseLounge's leg in the wall, PoseDoor's foot in the pedestal. Left: an arm 0.2 to 0.4 into an arm rest's end
  for under 0.5 s in the turn and in the first rise.
- **Measured, the rest**: the loops under 0.01 studs but Ride (0.17, meant); Impact 0.12, Launch 0.06.
- **Changed from the ask**: PoseDoor's hand is on the door's post at 5.8 up, not the doorway's head at 7.8 (a body on
  the step cannot reach it: its shoulder is at 4.8 and an arm with its slide is 2.2). The seated poses keep their legs
  together or crossed: the arm rests stand 1.05 from the middle, so sat legs cannot spread.
- **Not done**: the films were read as frames every 0.1 to 0.2 s from the side, three quarters and above
  (`film.py walks`, `preview/getout_getin_sides.mp4`), not watched at speed, and not played in the game; the biggest body (1.12) not drawn (a Transform's slide does not grow with the body, so the game must
  place a bigger body's root itself); no avatar with accessories tried (a hat against the head rest, layered arms
  folded); the squad's draw on leaving the pod is not in GetOut (it ends standing ready, arms down); the left wall
  still holds the lever box, which no pose's arm checks against.

## 58. The mummies climbing out of the ground: every Spawn remade so the body gets itself out (2026-12-14, two rounds: the first "Good, but a lot of snaps", the second filmed, uploaded, in the Game and Lobby places, its handover checked in a Game playtest; not judged by the user yet)

The user, of section 55's Spawns: "all the spawn animations of the mummies are just a rise, it looks like the earth
spits them out instead of the mummies getting themselves out. Remake them while preserving their personalities."
The cause was half the game's: `EnemiesController`'s `Tomb.Sink` lifted the whole body out of the floor over the first
45% of its rise while the clip only straightened it. Now **a body that plays its Spawn is never lifted**: the clip
starts it wholly under the floor (`DEEP`, the torso 5.7 units down) and carries it out itself; `Sink` is kept only for
a body past the animated radius or with its clip still loading. The lobby's shop shows never lifted (the clip carried
it), so they climb out the same way.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=<design> python3 mummy_clips.py measure only=Spawn    # `out`: under the floor counted only after it
python3 rise_film.py [design ...]                                  # preview/rise_<design>.mp4 and _sheet.png over a solid floor
                                                                   # (RISE_SINK=1 films the old lift); preview/rise_all.mp4 all ten
MUMMY_DESIGN=<design> python3 mummy_clips.py game && lune run clips_to_rbxm.luau clips/<Set>.json
cd ../../../.. && python3 Assets/models/Enemies/Mummy/rise_beats.py   # src/Game/Client/Utils/riseBeats.luau
python3 Assets/models/Enemies/Mummy/clip_ids.py [game|lobby|afk]     # point a place's clips at fbx/ids.json, save it
```

**The R6 study it rests on** (`R6Reference/arczi`'s `Climbing`, filmed on the Mummy's body): in a climb the torso
holds still and upright and the LIMBS do the work, hand over hand on their own beats, the head tipped up 32 to 37 at
where it is going, one knee drawn high while the other leg hangs; with section 20's Land and Jump (the torso dropping
over legs that stay standing, a leg slid up along itself for a knee) and section 56 (a raised knee is the leg LIFTED,
its top carried ahead of the hip, never swung out ahead).

**The kit grew** (`anim_kit.py`, its docstring): a hand **planted** on a point (`lh`, `rh`, weights `lh_w`, `rh_w`),
the arm aimed at it from the shoulder (turned from pointing ahead, never from hanging: straight up from hanging has no
one least turn) and slid at most `HAND_SLIDE`; a planted leg **blended in the pose** with its hung controls (`lf_w`),
so a leg is carried out of a hole and set down on the rim where `mix` of the controls would jump; `pit`, the floor the
floor rules keep to (off while in the ground); the Guard's lid **held in the world** (`sh_pin`), its hands letting go
of the grips for the floor; the Priest's staff **turned in the world** (`st_wr`) and its foot **held on a point**
(`st_foot`), so the staff slides through the hand (a pole climbed); `floor_w` for the statue's floor rule.

| Set | How it gets out (its one idea kept) | Seconds |
| --- | --- | --- |
| `Mummy` | the good left hand breaks the floor alone, the body tipped under it to reach, claws, slaps down wide; one-armed heave lurching toward it; the dead right arm flopped over onto the floor; a second heave; left knee lifted onto the rim; stands; the right leg dragged out after; the lolled head jerks up | 1.9 |
| `MummyEmbalmer` | both hands at once, scrabbling hand over hand (right, left, right again further on); up in a rush, springs out with both feet tucked, lands crouched, the mask snaps about, hands back to winding | 1.4 |
| `MummyCat` | both paws hook the rim, hind legs pedalling; springs clear tucked, paws reaching ahead; lands low; the wet-cat shake | 1.1 |
| `MummyCroc` | left fist punches up through the floor, then the right; both slammed down wide; two straining heaves with a stop between; a knee; stands heavily; the roar | 2.0 |
| `MummyUshabti` | no joints: works itself out as it walks, rocking edge to edge of its base, each rock screwing it up a step; a last heave hops it clear; the figurine's wobble | 1.5 |
| `MummyGuard` | the lid first: shoved up flat overhead (a coffin opened from inside), heaved over onto its foot ahead where it stands like a door (a thud); hands on the rim, it climbs out behind it; takes the lid back by its grips, lifts it, knocks it | 1.9 |
| `MummyPriest` | the staff first, thrust up crystal foremost until its foot is stamped on the floor; the free hand on the rim; climbs the staff as a pole, hand low, haul, slide up, haul; stands tall, raps it, opens its hand | 1.75 |
| `MummyFalcon` | wrapped in its wings, beats its own way out: each downstroke a step higher, the feathers slapping the sand; talons scrabble, perches on the rim, the display and the head's snaps, crouch, one stroke up | 1.6 |
| `MummyColossus` | each fist comes up slowly, hangs, thrown down (the ground rings); two hauls late to start and stopping hard; the knee driven onto the rim; up with the grinding of stone; the head up in jerks | 3.0 |
| `MummyFossil` | clawed hands rake up and hook far ahead; one explosive pull and a kick throws it out in a leap; lands hunched, skidding back; the screech; the stare | 1.8 |

- **`RiseSeconds` is each clip's length** (the server holds the body that long less its last 0.6 s, the settle into
  the Idle, over which its walk takes over): Basic, Gold and Gem 2.2, Embalmer
  1.65, Fast 1.3, Slammer 2.5, Exploding 1.7, Guard 2.2, Priest 2.05, Falcon 1.6, Colossus 3.4, Fossil Guard 2.1.
- **Beats**: each clip's `beats` (a hand, foot, lid or staff breaking or landing on the floor) go out with it (`game`
  writes where, from the piece's lowest part or an arm's end); `rise_beats.py` makes `riseBeats.luau` and
  `mummyFx.RiseBeats` throws sand there at each moment on the enemy clock (from Size 1 a flat ring too).
- **Read before looking**: `measure`'s "A LEG OUT OF THE TORSO" while the hips are still under the floor is unseen; at
  a knee it must be the lifted leg's top carried ahead (0.5 to 0.9), and a planted leg's slide where it shows stays
  under about 1.0 (the reference crouch's 0.4 to 1.3). The first takes swung the knee 66 ahead (round 6's fault): every
  knee is now lifted 0.8 up its length, top 0.75 ahead, turned 18.
- **Two takes thrown away**: the Guard's lid levered up on its foot with the body under it (the head came up through
  the lid) and the Priest's staff planted leaning back over the hole (it read as a staff lying on the floor).
- **Checked**: every other clip bakes byte for byte as before the kit changed; the uploads read back in Studio (length,
  first key under the floor); in a Game playtest the new Spawn plays and the root stays on the floor while the torso
  climbs from about 3 studs under it. **Not done**: the AFK place's ids (`clip_ids.py afk` with it open); the sand
  beats not seen in a playtest (the capture draws no world in play), their sides read from the code only.

### Round 2: no snaps, and a climb that ends in its Idle's own motion

The user: "there are a lot of snaps and it should be smoother, for example the croc right leg does some little snaps
and when it finishes the animation it just snaps onto the idle, like goes out of the floor and doesn't have any
reaction and he just goes into a super smooth movement for the idle, the two are too different."

- **Read the snaps as numbers first**: every visible spike in a frame's change of speed, by bone and time, points under
  the floor left out (`Assets/models/Enemies/Mummy/snaps.py <design> [Clip]`, `THR=` the threshold), and each clip's
  speed over its last 0.6 s against its Idle's. Round 1's Croc: spikes at its right leg's set-down (1.60, 1.67), a
  frame's change of speed up to 1.5 elsewhere, and in its last 0.6 s it moved 0.2 to 0.47 units a frame where its
  Idle moves 0.005.
- **Every control goes through a spring, the held ones too.** The planted points (`lh`, `sh_pin`, `st_foot`, ...)
  and the weights that carry a leg or a hand from hung to planted were raw, so a 0.08 s weight ramp was a snap of the
  whole limb: they are SMOOTH's `held` (on time, never past) and `weight` (critically damped) groups now. An arm's
  slide reaches its limits along a `tanh`, never a clamp. A Spawn is `soft` (`SPAWN_SOFT` 0.7: every spring that much
  slower, the follow-through of the whole climb).
- **A leap builds its speed out of its crouch**: an ease that starts fast (`out_quad` off a stop) is a snap at the
  launch; its keys carry no ease, the curve built through them. The Cat's leap was also too tall for its time
  (2.9 units in 0.12 s): it clears the floor with its legs tucked and no more.
- **A shake dies away** (`decay`), never `tremor`'s growth cut off on its last frame: the Croc's roar shook its arms
  to the clip's end.
- **The ending**: each type does its reaction (the Croc roars and breathes out heavily, sagging), and its last 0.45 to
  0.55 s blend into its Idle AS IT MOVES (`into_idle`: the Idle at its own time, reaching its first frame on the
  clip's last; a control the Idle does not set goes to its rest, `RESTS` where that is not 0: `over` left at 0.75
  held the Cat's hips 0.77 ahead of its Idle). The game times the Idle under the Spawn to be at its first frame as
  the Spawn ends, at its own pace (`Tomb.Rise`); seen in a playtest: the Idle at 2.98 of 3.0 with the Spawn 0.02 s
  from its end. Measured offline, every end against its Idle's first frame: under 0.03 units, its speed within its
  Idle's own.
- **The floor rules come back before a landing** from a unit under the floor, never from off (`pit`): with the plant
  weights smoothed, the second foot landed a moment late with its hung half 0.2 under the floor.
- **After**: a frame's sharpest change of speed 0.13 to 0.35 on every type (round 1: 0.4 to 1.5), the Falcon apart
  (its wingbeats spike as its accepted flight clips do); every clip but the Spawns still byte for byte as uploaded.

### Round 3: a body only ever goes forward onto its spot, and nothing passes through the Guard's lid

The user: the Embalmer, the Cat and the Fossil "seem to jump like forward and then get thrown back, in the game they go
forward? if not then its pretty bad"; and the Guard's head went through its lid. **In the game a rising body's root
never moves** (the server holds it for its RiseSeconds), so whatever the clip carries ahead it must bring back: the
Fossil's hips landed 1.05 ahead and were pulled back in 0.2 s, the Embalmer's 0.65, the Cat's 0.77 over half a second
(read as the hips' travel ahead of the root, a frame at a time, before looking).

- **A climb is written by where the hips GO** (`hips_to(c, z)`: `tz` with what `over` and the lean add taken off), on
  a curve that only goes forward: the leapers climb out of a hole behind their spot (0.6 to 1.0 units back, their
  hands planted nearer) and the leap carries them onto it. Pulled back after going ahead now: at most 0.08, the
  landing's settle.
- **The Guard climbs out further behind its standing lid** (hips 0.65 back) leaning less (24 at most where it was 36),
  and stands up forward over its front foot onto its spot, where it takes the lid back. Measured as every point above
  the floor through the lid's back face: the head was 0.82 in (0.65 to 1.3 s), the arms 0.93 as they went from the
  floor to the grips; now nothing but the hands closing on the grips (0.20 for a moment, its Idle's grip 0.13).
- Re-uploaded: the Cat's, Embalmer's, Fossil's and Guard's Spawns; the others are round 2's.


## 59. The market queen's own clips: a shopkeeper who holds her cocoons by their lines (2026-12-15, filmed in Blender; SUPERSEDED the same day: she holds the player while they choose, PlanBlackMarket.md section 12, `held_clips.py`)

The Spider Queen's lobby set (PlanBlackMarket.md section 5), in place of four match clips standing in. Section 19's
deforms and leg solver, on the 49-bone rig; `Animations.Enemies.SpiderMarket` in the Lobby place.

```sh
cd Assets/models/Bosses/Spider/anim
python3 market_clips.py measure [Clip ...]    # section 19's checks, the head clear, each blade on what it was aimed at
python3 market_clips.py stalls [Clip ...]     # body, abdomen and blades' speed every 0.1 s: no row all still
blender -b ../pixel/SpiderPixelMarket.blend --python market_film.py -- <work> player|front|side|high sale2 restock ...
python3 market_film.py <work> ../preview/market/own_clips        # the films, her cocoons moved as Cocoon.luau moves them
python3 market_clips.py json; cd ../pixel
blender -b SpiderPixelMarket.blend --python export_game.py -- market_fbx market [Clip ...]
python3 upload.py market --go                                    # from the repo's root; then anim/place_build.py market lobby
lune run tools/lune/lair.luau "$PWD"                             # which clip Lair plays when, with no engine
```

| Clip | Length | What it is |
| --- | --- | --- |
| Idle (loop) | 4.8 s | breathing, her weight side to side, a foot tapped |
| Drum, Preen | 1.9 / 3.7 s | left alone 6 to 12 s: the feet of one side tapped front to back like fingers on a counter; a blade drawn through her jaws, as spiders clean a leg |
| Greet | 2.75 s | starts up tall, comes down low and near, her head on one side, and calls with a blade twice |
| Offer1..6 | 3.5 s | a foreleg has that cocoon's line by 0.3 s and holds it out; 0.9 to 3.3 is a loop `Lair` goes round |
| Haul1..6 | 1.45 s | the same blade hauls it in and up over the others; runs on 0.3 s into the slice |
| SliceR, SliceL | 3.2 s | by the side it came from: reared, the other blade drawn right back and trembling, through it at 0.85, the weapon shown between two open blades, sent off at 2.1 |
| Restock | 4.3 s | low, then up with both blades flung at the roof (the old ones go up with them, 0.3), threads pulled hand over hand, hauled down (1.74), and a blade passing over each new one as it lands |

What it took:

- **What she does is the reason the cocoon moves.** A cocoon's hang, pull and haul are written again in
  `market_clips.py` (`cocoon`, `hauled`) and a blade that has its line is solved onto it every frame, so a change to
  `LairCore`'s places, `Cocoon.luau`'s `OUT`, `HAUL_TO` or `hauled`, or `Timing` is a change to the clips. The tip holds
  the LINE over the knot, never the silk: a camera near the cocoons lets one out less far, and a blade over it then
  passes a thread and not a body.
- **A show is staged where its buyer stands.** Hauled to before her face, the sale was behind the two middle cocoons;
  hauled to 12.7 up it is over them, and gave her the rear-up. The beckoning was lost the same way and went up too.
- **One side is written, the other mirrored** (`mirrored`: the pose through x, names swapped, twists negated).
- **A blade at the roof is the femur turned up and the knee opened** (`bend`, section 19), with its target left by its
  rest spot: aimed at a point up there the foreleg folded into a W.
- **Pulling on threads at the strike's speed** (170 studs a second) took the strike's place: three pulls at 90.
- **A pose held for as long as the hand stays is one clip with an entry and a loop inside it**, `TimePosition` taken
  back by the loop's length; its first and last poses are one, so nothing is blended.
- **Two clips of one priority both pose the rig**: `Lair`'s `play` stops the one on show before the next.

## 60. The Decoy's poses: one held pose a throw, sprung open, on the R6 doll (2026-12-15, filmed in ror through the real decoyFx, not played)

Asked for as "random positions when it is thrown ... not an animation, only a pose ... the most satisfying and juicier
it can be", with the wave fixed. `src/Global/Shared/Utils/decoyPose.luau` holds them (the champions' key format,
section 45) and how they place the six parts; `decoyFx` stands the thrower's copied avatar (or the block doll) in
them and `Assets/models/Abilities/Decoy/decoy.py` draws the doll's own model in them from the same file.

- **Nine silhouettes that read from the front, where the thrower sees it** (it lands facing them): Hello, Dab, T-Pose,
  Disco, Zombie (mocking the crowd), Victory, Handstand (taller than the doll standing), and Arabesque and Running
  turned side on with the head looking back (`Facing`): seen from the front a stride or a raised back leg is hidden.
- **The Dab is the R6 one** (the user's references, round 3): the bent arm laid LEVEL across the mouth with its elbow
  end out past the body and the head bowed and tipped about 30 over onto it, looking at it. A block arm can only
  cross a bowed face about 1.25 ahead of its shoulder, as Roblox's own R6 dabs float theirs; tucked nearer, it cut
  0.1 to 0.45 into the head. Rounds 1 and 2 (the arm slanting up from the chest, the head turned away) were "too far".
- **Two dances move on their pose** (`MOVES`; round 3, after "the legs don't move anything like in the video": round 2
  was read off the user's `67.mp4` and `GangnamStyle.mp4` at 4 to 10 frames a second, which hid what leads what and
  what stays planted; **a reference video is read every second to fourth frame, whole body**). What the videos do:
  - **67** (the second character, frame 68 on): a hand takes 8 frames to trade places and rests at each end. The
    shoulder end goes up and down too (0.38 studs each way) and the PALM further (0.6) and FIRST: both are written as
    heights, the shoulder 0.75 rad later, and the arm's tilt is what is left between them. Hands rolled outward, more
    when raised; the body sways and rolls on planted feet. 1.3 to 7.5 a second over the doll's life, into the pop.
  - **Gangnam Style**, 27 frames a beat (132 a minute), three moves of four beats: **no hop**. The body sinks 0.4 on
    planted feet every beat, bowing. A step: the hips swing off the standing foot, the chest tips back over it, the
    other leg is lifted WHOLE, its top ahead of the hip and its foot tucked behind; right left right right, left right
    left left. Ride: elbows out at the shoulders, the hands tilted 39 down to the belly on the beat and whipped 21 up
    to the chin, the fists PRESSED INTO EACH OTHER throughout. Lasso: a cone of about 50 from the shoulder (in by the hat, up, out, forward), a turn a beat. Side
    kick: the arms beside the body, shoulders close in, each hand on the MIDDLE of the waist's side (swung 24 back
    was "too much at the back"), one straight leg swept 52 out from its hip, twice a leg.
  - **A touch is worked out, never a fixed slide**: `reach` slides an arm so its hand's inner corner is where it
    should be at the arm's angle that frame; fixed slides left a gap as the arms turned.
  - `plant` lays a leg from where its SOLE is, whatever the torso does (it slides up into the torso by the dip).
- **A dance is checked as the game moves it**: `decoy.py dances [preview]` runs the module's own MOVES in lune
  (`dance_rows.luau`) every 15th of a second of a 6 s life through the build's crossing check (28 s on every core),
  prints how near the head comes to each arm, and draws a strip (`preview/dance_*.png`).
- **The id picks it**: the server's decoy id counts up a throw, and the golden ratio's step lands consecutive ids a
  third of the list apart (`decoyPose.Of`).
- **Joints chosen for blocks**: an arm turns about the middle of its top half a stud down (not R6's inner face, whose
  sideways raise sank the old wave's arm behind the head), a leg about the middle of its top; an overhead arm goes up
  its column. The lowest corner of the six parts is put on the floor after posing, so a lean, a stride or a handstand
  stands on its own.
- **A torso tilt adds to every limb hung on it**: Disco's raised arm read near level until its Z was cut by the lean.
- **The juice is in the change, not a clip**: it flies folded (`TUCK`), opens on landing on a spring a part (a third
  past and back, each part a beat apart at its own rate, the facing too, so the Handstand cartwheels over), flops its
  limbs on every blow, and spreads its arms and legs as it swells to burst. Once settled the pose is laid once.
- **Films**: `Assets/effects/abilities/preview.sh decoy_poses_1|2|3|4` (three at a time; 4 the Dab and the dances
  through a whole life), `decoy_dances` (the two dances close, to the pop), `decoy_67` and `decoy_gangnam` (each alone, from the front; set
  beside its reference in `preview/decoy_*_vs_reference.mp4`), `decoy_poses_open` (the landing a quarter
  speed), `decoy_poses` (all eleven). The harness now mounts client Utils under PlayerScripts and
  `ReplicatedStorage.Data` (copyCharacter's `wornLooks`, decoyFx's DataCore): without them every Decoy scene drew
  nothing.

## 61. The Stone Colossus's Throw: a boulder ripped out of the floor on the fist and bowled overhand (2026-12-16, filmed offline with its rock, uploaded and in the Game place, not played)

Asked for as "a throw rock attack ... It snaps the ground with its hand and grabs a massive boulder that throws to the
player, mostly because he is too slow" (Data/Enemies/StoneColossus's third attack). `mummy_clips.py`'s `col_throw`,
the rock's frame on the fist written out by `throw_track.py` (src/Game/Client/Utils/colossusThrow.luau), filmed with
the rock by `throw_film.py` (`preview/throw_colossus.mp4`, `_sheet.png`).

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=colossus python3 mummy_clips.py measure only=Throw
MUMMY_DESIGN=colossus python3 throw_film.py sheet          # the clip with its rock: clearances printed first
MUMMY_DESIGN=colossus python3 mummy_clips.py bb game        # never `only=` with game or bb: they write the set's file whole
lune run clips_to_rbxm.luau clips/MummyColossus.json
cd ../../../.. && python3 Assets/models/Enemies/Mummy/throw_track.py
```

- **R6's arms raised straight up end level with the top of its head** (the hand 1.55 units down the arm from a
  shoulder 1.5 under the head's top), so no rock held overhead on the palms clears the head: the meteor's 5.8-stud rock
  sank half a stud into the headcloth, and a 4.2-stud one too. Worked out on numbers before any film. **The throw is
  one straight arm** (a cricket bowler's, the one an elbowless arm makes read), the rock at its end past the fist
  (`ROCK_IN`), its plane 0.66 out from the shoulder (`ra_o` 30), where a 5.3-stud rock clears the head.
- The beats: the fist cocked out to the side and hammered through the floor (key 0.48, landed by the springs at 0.52:
  `THROW_HIT`, where the game breaks the floor), the rock hauled up out of the break on the fist, swung back low past the
  hip as the body turns away and the left arm points at the target, a hang, a stride (the left foot down at 1.42),
  the arm wheeled up the back and **let go just short of upright** (1.6: the rock leaves on a line forward and a little
  up, the lob it flies; released past upright it left heading down), over the top and down across the body, the back
  foot brought through as a bowler's is (down at 1.9: planted, the lunge took its leg 0.4 out of the torso's back), and
  both feet home.
- **A fist reaches the floor from a lean only with the shoulder tipped down** (`roll` 15 toward the arm): with the
  torso leaned 38 and dropped a unit the arm's lowest point stayed 0.95 studs up at every pitch; the slam's roll is why
  its fist lands. `ra_p` is the arm's pitch against the TORSO: pointing it straight down in the world is not `+lean`.
- **The arm's pitch climbs the whole way round** (0, back, over, front, down to 357) and is written after `ends`,
  which would mix it with the rest's -3 through half a turn; no spring ever sees a jump.
- Read before looking (`throw_film.py`): the rock's inscribed ball never nearer the body than 0.38 studs, out of the
  floor by 0.85 s. `measure`: a leg 0.37 out of the torso at the smash's crouch (the Slam's 0.44, the Stomp's 0.78).
- **The game's ground frame is the kit's own, never turned** (x its left, z its front: a mummy rig is drawn on
  `buildTarget`'s frame as it is, facing its ZVector, so its LookVector is its back). `throw_track.py` once turned it
  half round, and the user saw the rock hauled up by the left hand, behind the body (2026-12-17); `mummyFx.RiseBeats`
  turned section 58's sand the same way. Checked in Studio by posing a copy of each rig on its clip: the Colossus's
  right fist at the smash 2.87 to its right and 2.43 ahead, as the track says, and the Mummy's Spawn hands and foot on
  `riseBeats`' X and Z, signs as written.

## 62. The Minotaur bundle's run: a bull that hammers the floor, in code (the Stampede, 2026-12-16, filmed in ror, its sounds picked; checked live on a standing body and on a copy running, not yet played)

`BodyPoseController/Stampede` (numbers and keys in it), switched on by the Horns passive's client for every body whose
Movement look is Stampede. A pose only, as the Glide is: the root, hitbox and speed are anybody's.

- **One idea: it hammers the floor.** The knee is carried up and hung a beat, then slammed flat; the torso sinks 0.6 over
  the planted foot fast and comes up slowly, the head nods a beat after, the arms after that. 2.4 steps a second at 22
  studs a second: past it the stride grows more than the rate.
- **Keyed, not sines** (section 20's lesson): curves through keys on the cycle, the legs by section 56's table (a top
  0.81 ahead of the hip as it lands, under it as it leaves, the torso sat 0.4 back), each part on its own beat.
- **A planted foot goes back at the floor's own speed**: its share of the cycle is worked out from the stride and speed
  (0.06 studs of slip a frame at 22, 0.17 at the lobby's 33, where the share is held at 0.27).
- **A step is told by the foot coming down** (off the floor past 0.16, then under 0.03), so a stride, a stop's last stamp
  and a paw's stamp all land on their sound. Two feet down within a tenth of a second are one stamp, and none is told
  just after a landing, which has its own. The clip's own markers are ignored (`FootstepsController.Tread`).
- **Round 2, the user: "separates the legs too much"** (2026-12-16). Read against `run_v1` and `run_v2` in the Stampede's
  own foot terms (sole ahead of the root, its height, swing, the top off the rest hip): the foot left the floor at a
  swing of 36 with the leg's top 0.7 behind the hip and stayed straight back to 2.55 (the splits from the side), and
  each leg was SLID 0.1 to 0.4 out of its hip (a gap at the crotch from the front). Now it leaves at 55 with its top
  under the hip, the heel flicks up behind to 98 while the top comes forward (the reference's kick), then the hung knee
  and the slam as before; the tops range -0.15 to +1.0 off the hip (the reference -0.44 to +1.17, before -0.70 to
  +1.07). A leg goes out by being TURNED from its hip (`legOf`), never slid: running 0, kicked up 0.15 more, standing
  0.16. The tail goes no deeper than before (0.24 at most, `check_tail.py`). The stride's length is the reference's
  and was kept. Played by the user ("pretty good").
- **The air is the Humanoid's, never the climb's** (the user: on slopes and the lobby's stairs "the player doesn't walk
  anymore so the steps stop and the animation too"). The air was read as rising or falling faster than 8 studs a
  second; running the lobby's stairs at 33 the root passed that in 171 of 1,228 frames (up to 19 up, 24 down) while
  its Humanoid stayed Running throughout, so every flight threw the body into the air pose and hushed its steps. It is
  in the air now only with its Humanoid Jumping or in Freefall, and either rising faster than 8 (a jump) or off the
  floor 0.2 s (a run down stairs leaves it for a moment). A stage's copy is never in the air. `stampede.luau` runs
  stairs both ways (air 0, a step every 0.33 s). The Glide reads the air the same way (section 40).
- **Written on the joints' Transforms after the Animator** (`Motion.Stampede`), laid between the lean and the chest's own
  twist, the legs brought back from under it; `Aim.Hold` takes it back off, so a gun stays on its line.
- Standing it heaves, and with empty hands paws the floor every 5 to 10 s; a landing throws the torso, its lean and the
  head down on three springs, each slower. A stage's copy runs on the spot 2.6 s as it is put on.
- **Measure**: `lune run tools/lune/stampede.luau "$PWD"` (legs.py's columns, the sharpest change of speed, slip, cues).
  **Film**: `Assets/effects/stampede/preview_stampede.sh <scene> <seconds> "<views>" [armed]`, the real Motion and
  Stampede on real Motor6Ds.
- **Live**: a copy ran at lean 18 to 28 with its soles at 0.00. A body looked bolt upright on the results screen only
  because the camera stands 707 studs off, past `POSE_RANGE`: read the camera's distance before doubting a pose.

## 63. The Toad Ride: a toad that slaps down, sits and leaps under a body going at an even speed, in code (2026-12-16, filmed in ror, the medium stop picked, played in a Lobby playtest by probe)

`GlobalClient/Utils/toadHop` (the motion alone, requires nothing), filmed by `Assets/effects/toadride` (README.md). Drawn
only: the root runs at its own even 22 studs a second.

- **The stop is made out of lag**: one curve says how far the toad has come since it slapped down (`Go`), and what it is
  off its root by is that less the root's own way. It stops dead in three frames, sits while the root goes on, and the
  leap (32 studs a second against the root's 22) wins it back. A medium stop is off by -1.9 to +2.1 studs.
- **What is down is worked out, what is up is keyed.** A planted toe goes back by exactly what `Go` says, and a foot
  shoving off turns about its toe; in the air ankles and wrists are keyed off the body. The two are blended over 0.07 s.
- **A cycle's clock, not seconds, carries every curve**, so a faster root turns it faster and throws it further with the
  same planted feet. One stop length builds one gait (`NewGait(sit)`).
- **Hands, then feet, then belly**: 0.03, 0.055 and 0.085 s, and one hand 0.02 s before the other, changing sides each hop.
- **Its riders are weights, not keys**: the rider and the toadlet fall by themselves and are met by the seat (a pop over
  the top, dropped a moment after the slap); the lantern, stalk and toadstools hang on springs driven by the body's own push.
- **A change of mode keeps what it was and lets it die away** (start, stop, jump, landing): no switch moves in a frame.
- **Checked as drawn**: the game's frames dumped by `tools/lune/toad_hop.luau` and put through the generator's own
  crossing check (`RideToad/check_hop.py`). It found what the films hid: hind feet through the belly on backward and
  sideways hops (the floor now takes them only part of the way), arms through the open jaw, a throat under the floor.
  numpy's threads times a process a core made that check sit at no progress: one thread a process.
- **In the game** it is `Utils/toadRide` (the model welded under the root, its `Root` bone carrying the hop, so a hidden
  body hides it and no part is written), seated through `BodyPoseController.AddSeat` (a list now: the broom is asked
  first) with each leg laid by `TSeatPose.Legs`, switched by `AbilityController/Movements/ToadRide`. With a tool held the
  torso takes 0.45 of the toad's tilt and sits up. First person hides it with the body. A down loses it in a splash.
  **Film the wired code**: `Assets/effects/toadride/preview_wired.sh run 3 quarter [armed]`.
- **A stair is not a jump** (as the Stampede, section 62): in the air only when rising faster than 8 or off the floor 0.2 s.
  `toad_hop.luau`'s `stairs` beat must print no Jump and no Slam.
- **Cost**: about 16 us a toad a frame on the PC (Studio, the 19 bone writes included), every other frame past 70 studs.
  `--!native` gained nothing: it is CFrame calls.

## 64. The commander at the station: a stride, a hand put on a headset, a seat, in code (2026-12-17, filmed in ree / ror, not yet played by the user)

The user, of round 3's films: the headsets "are not touching the hand on the lift up"; "the normal walk animation of the
r6 is not good for this, study the walk animations of the r6 references and make it look better, cooler"; "the position
used for the r6 on the pod is not good for this situation"; "the throw of the headset is too light after demolishing a
table". Built in `StationController/Commander` (the game's and the films' one body) and `Scene`.

- **The stride is the reference's legs** (section 56's `REF_SWING`, `REF_AHEAD`, `REF_ALONG`, sixteen keys a cycle,
  through a smooth periodic curve), 1.18 times their reach, under a carriage of the commander's own: chest up and 6
  degrees ahead, twisting 7 with the legs, arms swung hard against them and carried out from the body, the head steady.
  The hips ride at the height the legs bearing the weight stand them at (each leg's need weighted by its stance), so no
  sole floats or sinks. **Its pace is worked out from the legs**: the studs a planted sole travels back over its stance
  (`CYCLE_STUDS`, about 7.5 a cycle) turn the body's speed into the cycle's rate, so a foot down stays where it is. A
  turn on the spot steps round (`TURN_STEPS`).
- **A hand put on a point** (`Commander.Reach`): the arm aimed so its end is on the point, slid out of or into its
  shoulder to reach (R6's elbow). **Solve it in the poses' own angles** (`CFrame.Angles(x, 0, z)`): a first solve that
  kept the arm's front ahead disagreed with the poses by half a turn about the arm's length when the arm was overhead,
  and the hand-over from the reach to the next pose swung it 65 degrees in a frame (`bench/snaps.py`). The pose being
  blended from also holds the arm near the reach (`HeadsetGrab`'s), so the two never part the long way round.
- **A held thing is placed from the hand, never sought**: at the grip the offset from the hand (worked out from the
  Transforms written this frame, `HandNow`: a part is a frame late) to the headset is kept, and every frame after it is
  hand times offset, swung a little on the grip as the hand moves (a pendulum pushed by the hand's speed). It cannot
  leave the hand. The grip is on the band over the right side of the head: the one place on a head an R6 hand reaches
  at its own length (the ear is 1.0 from the shoulder, the hand 1.58).
- **A hurl, not a second punch**: the spike down into the desk was sent back as "just like the punch in the table".
  The arm winds across the body (the chest turned away to the left, the eyes staying right), then the chest unwinds
  all the way round and the arm is flung out straight to the right; let go as it passes, at the hand's own speed, it
  strikes the deck's floor out past the desk's end (sparks, the aerial snapped off), goes end over end, skids on
  spinning and rocks still, always resting on its lowest point. The head follows it (`LookPoint`) and so does the
  camera, back to the commander as they straighten.
- **The commander's tread is the Minotaur's** (the user's): `Footsteps/Heavy`, the stone step at 0.72 of its speed and
  1.45 times as loud with a hoof's stomp under it (FootstepsController's bull, `StationController/Cues`; `mix.py`).
- **The walk is three styles to pick from** (`Commander.STYLES`; `FILM=walks film.sh` films them, `WALK=<name>` films
  the scene on one). The first stride was sent back as "a model going through the gangway": the hips swaying, the arms
  swung high and straight, every part on one beat. Each style now lands its weight (the hips sink and the chest nods a
  little after each foot comes down), keeps the hips nearly still, and gives the arms a beat of their own behind the
  legs: Heavy, March, Stalk (picked by the user, 2026-12-17: the scene's walk). A pod clip's steps (podClips) are voiced by
  `Commander.Clip` as the walk's are: the way into the pod was silent.
- **A walk into a clip that holds the root on a seat** (the commander up the pod's ramp): a root moved under a playing
  body shows it one frame at the new place in the old pose (ree drew the body in the seat facing out for a frame, a 177
  degree snap). `Commander.Anchor` holds the root on the seat from the cut and carries the walk in the torso's joint,
  so nothing moves at the hand-over; the walk hands over while still walking (GetIn from 0.35 s, at 1.15 times).
- **The seat** (`PoseCommand`, `Assets/animations/Pod/pod_clips.py`, 8 s loop, sampled, never uploaded): forward on the
  seat's front leaning in over the grips and holding them, legs together, the head down and the eyes up into the lens
  1.75 s in, breathing hard with the shoulders closing on the grips. PoseBoss (arms folded, a leg over the other) read
  as cocky after the squad was lost.

## 65. The trader robot's clips: a hovering butler of rigid parts, its clips as functions of time on its own generator (GOOBER at the stall, 2026-12-18, filmed in ror at the stall, judged good by the user, uploaded and wired the same day)

Fourteen clips for `Assets/models/TraderRobot` (27 bones of rigid MeshParts on Motor6Ds, PlanMonetization.md section 8),
in `Assets/models/TraderRobot/anim/`. Section 35's method (a clip is a function of time, `measure` read before any
picture) on section 57's kind of rig (Poses named by Part1, no skin).

```sh
cd Assets/models/TraderRobot/anim
python3 echo_clips.py measure [Clip ...]         # seams, each arm's reach, elbow, lift and wrist, jumps, what is in what, each pinch on its good
python3 echo_clips.py sheet <Clip> [n] [views]   # preview/sheet_<Clip>.png, the generator's own renderer, 0.2 s a picture
python3 echo_clips.py look <Clip>@<s> [views]    # one moment, large
python3 echo_clips.py json                       # clips/echo.json (Transforms), clips.json (seconds, loop, events), film/<Clip>.json
lune run clips_to_rbxm.luau                      # clips/<Clip>.rbxm: KeyframeSequences, 60 keys a second, a KeyframeMarker an event
cd -; Assets/models/TraderRobot/anim/film.sh arrival|shop|reroll|idle|clip <Clip> [wide|near|side|above]   # preview/*.mp4, 2 s a film
```

- **The contract**: the game stands an anchored `Heart` at the robot's hover place (`StallCore.Layout.ROBOT`) and hangs
  the `Root` part from it on a Motor6D whose C0 and C1 are the waist ring's place in each ((0, 2.05, 0) over the bell's
  mouth); every other joint is the manifest's (`export_robot/manifest.json` `motors`). The Root's Pose is the whole
  body's move, so **Arrive and Leave carry their own 70 studs of sky**: code lifts the robot only
  before Arrive's first pose and past Leave's end (`Robot`'s `place` and `climb`, whose SKY, CLIMB_SPEED and CLIMB_ACCEL
  are read off these clips: change them together). Proved in numbers: the Transforms put through the manifest's C0 and
  C1 stand every part where the film has it (0.0002 studs).
  The top Pose is `Heart`, weight 0.
- **HOVER** is the Idle's first frame. Every clip but Arrive starts on it and every clip but Leave ends on it (`measure`
  prints both, 0.00 to 0.02 studs): the hover's bob is a whole number of beats over each clip (`hover`), and the head's
  ride on it is laid on every clip alike in `bake`. A clip cut into mid-Idle is the game's to blend (section 17).
- **The stance** is asymmetric on purpose: the right forearm laid across the waist, the left arm hanging.

| Clip | Seconds | Its idea | Events |
| --- | --- | --- | --- |
| `Idle` | 7.2 loop | four bobs, no two the same size; a look each way; the hanging hand's fingers drum once, the hand on the waist pats twice | |
| `Arrive` | 4.6 | falls turning with its arms thrown up by the air, the cap lifted off its head and the bow tie spinning as a propeller; brakes past its place and comes back up, arms thrown down then caught; a butler's bow, one hand on the waist and the other carried out, the cap lifting itself and turning once | Brake 0.9, Stop 1.45, Bow 3.0, Cap 3.1, Rise 3.5 |
| `Setup` | 3.7 | conducts its stands up: dips, hauls both palms up straining and flicks them open (the counter), a point to its right (the cards'), one to its left (the abilities'), both palms thrust out ahead (the shredder) | Counter 0.78, Cards 1.57, Abilities 1.97, Shredder 2.67 |
| `Stock` | 6.0 | each good is **drawn out of its jacket**: a hand goes under the lapel on its own side (Take), out the way it went in, and down onto its pad (Set). The right hand deals pads 7, 6, 5 (the counter's end at its right, inward), draws the die and flicks it up off its thumb, the left deals 3, 2, 1 while it flies; then each hand draws a fan of four from the jacket and throws it backhand to its side stand | Take / Set 1 to 7, TakeDice, Dice, TakeCards, Cards, TakeAbilities, Abilities |
| `Reroll` | 6.3 | both hands sweep the counter clear from the die outward, then it is dealt again as Stock deals, each good out of the jacket; "voila" | Sweep 0.5, Take / Set 1 to 3 and 5 to 7, Voila 5.3 |
| `SnapLeft`, `SnapRight` | 1.6 | a snap of the fingers (the middle finger's tip pressed on the thumb's, then struck on the palm on the Snap's frame: `k.gap` 0 for both) and a point at that side: one good set down again after a buy | Snap 0.42, Point 0.65 |
| `Sold` | 1.5 | the cap pops up, turns once and tips; a nod; the bow tie turns once; the free hand flicked open | Tip 0.4 |
| `Thanks` | 1.9 | the hand slid up onto the chest, a deep bow, the other arm out | Bow 0.62 |
| `Shrug` | 1.8 | palms up and out, a rise, the head tilted and shaken (a buy refused) | Shrug 0.42 |
| `Sad` | 2.3 | sinks, the head down, the hand slides off the waist and hangs; a flinch as the shredder bites; a slow shake (a sale) | Bite 0.9 |
| `Wow` | 2.8 | thrown back with both arms up, the cap 2.6 studs off its head turning twice and caught; leans in and claps twice (the Mythic Chest bought) | Jump 0.3, Land 0.97, Clap1 1.42, Clap2 1.67 |
| `Welcome` | 2.6 | the hanging arm swept out over the counter palm up, the fingers opening one after another, a nod | Present 0.72 |
| `Leave` | 3.5 | a wave of the raised hand, fists, a crouch that shakes, up and away turning | Wave 0.5, Crouch 1.95, Launch 2.3 |

What it took:

- **Read the body's limits before designing a gesture.** Its arms are short for its head and chest: a hand cannot reach
  the cap (it lands on the screen), nor the bow tie or its own other forearm without the forearm going through the
  jacket. So the cap tips itself (the model's own `cap` move) and two fidgets were dropped (checking the forearm's
  light, straightening the bow tie). An upper arm lifted past about 80 degrees leaves its shoulder plate (the plate is
  the Root's and does not follow), and the elbow folds 100 at most, so **a wrist is never nearer its shoulder than 4.5
  studs**: asked nearer, the arm pushes it back out (`measure`'s "short", negative).
- **The states are body words, and the kit reads the generator** (`echo_kit.py`): the head, the bow, the thruster and
  the digits go through `robot.rig()` itself (its POSES' numbers), an arm is solved from where its wrist is put (B(...)
  in the body's frame, W(...) in the stall's, key by key: `Path` carries every key into the body's frame as it is now),
  and `through` asks the generator's own blocks whether one bone's pieces are in another's.
- **A hand's turn goes through its keys as a TURN** (`Turns`), never as two directions eased apart: between a palm that
  looks ahead and one that looks back the palm's way passed through nothing and the hand flipped in a frame (section
  35's "every one-frame jump had one cause"; found by `measure`'s sharpest change of speed, 3 to 6 studs in a frame).
- **The counter stands right in front of the hanging hand** (3.35 studs ahead, its top 0.46 over the bell's mouth), and
  every gesture starts from there. `Arm.over_counter` holds a low hand BACK until it has risen over the top (how far
  ahead it is past the counter's back, times how low it still is: both grow from 0, so nothing switches on). Lifting it
  instead failed: the lift put the wrist nearer than 4.5 studs and the arm pushed it down again. Where the hand works
  ON the counter (the deals, the sweep) the guard is let go while the hand is high.
- **A set-down arrives at speed** (`Arm.dab`): one curve through keys comes to rest on every key that is a lowest
  point, so the hand floated onto its pad (0.02 studs a frame). The key stands 0.7 over the good and the dab falls the
  rest in 0.1 s, faster all the way, and springs off (0.3 studs a frame on the pad).
- **Fingers that open, lengthen**: a pinch let go on the pad drove the other fingers 0.4 into the counter. The spare
  fingers are curled in the pinch, the hand lifts as it lets go, and it opens to a cup, not flat.
- **What rides is sprung from the baked motion** (`ride`): the cap hops and tips against the head, the bow tie turns on
  its knot, the thruster swings in its ring; a loop is run round three times, a one-shot's springs taper out so it
  ends on HOVER.
- **The film shows what a clip is for** (`film.luau`): the real counter, stands and shredder rise on Setup's events, a
  block is put in the pinch at each Take and left on its pad at each Set, the throws fly to the side stands, the Sweep
  knocks the counter clear. ror stands every part from `film/<Clip>.json`; a film of 16 s takes 2 s.

Measured (the last run): every pinch 0.00 to 0.10 studs off its good; sharpest change of speed a frame under 1.0 in
every clip but Reroll and the Stock's hops (0.9 to 1.5, the fingers); nothing still for 0.1 s anywhere. Left: a forearm
0.2 to 0.3 into the jacket's front where a hand lies on the chest or the waist (Thanks, Sad, Wow's clap, Stock's wind);
the Reroll's wrist bent to 91 degrees in the sweep.

**Uploaded and wired (2026-12-18)**: `anim/upload_clips.py --go` puts both rigs' clips up (ids in `anim/ids.json`) and
`anim/game_clips.py` writes them, with each clip's seconds, events and faces, into
`src/Game/Client/Controllers/StallController/Clips.luau`; the game plays them on its own clock and fires the events
and faces itself (the `Face` markers were never baked into the files: the faces come from `clips.json`). A changed clip:
its entry out of `ids.json`, upload, `game_clips.py`. What follows was the plan for the wiring, kept for its reasons. It needed: the Heart and the
Motor6Ds built from each part's `Joint` attachment in `StallController/Pieces` (it welds the model whole today), the
stall's own timings read from `clips.json` (Setup's beats for the stands, Take and Set for each good, the throws, the
Sweep) in place of `GOODS_AT`, `GOODS_STAGGER`, `STAND_AT` and the code's lift, a good riding the hand's `PinchL` /
`PinchR` between its Take and its Set, `Face` moods beside the events, and every sound (Sounds.md 8). To ask the user:
whether the side stands' goods are thrown (they are past its reach) or the robot should go to them; whether the cap
tipping itself is right; the dropped fidgets.

**Round 2 (the user's, 2026-12-18, on the first films).** What was wrong and what it taught:

- **The pads were mirrored.** `StallCore.PadOffset` puts pad 1 at the stand's -X, which is the robot's LEFT; the clips
  had it at its right, so a hand set a good down on one end and it stood on the other. Read the game's own numbering
  before authoring a hand to a place (`pad_x`, `hand_of`), and film with the game's layout, not one written from memory.
- **Nothing comes out of the air.** A good that appears in a pinch is a snap with no reason. Every good now comes out
  of the jacket: `lapel()`, a Take event with the pinch 0.75 studs off the lapel's face under the hand, the good grown
  from nothing there over 0.16 s as it is drawn out (the game does the growing, on the marker). The hand comes in from
  the front and leaves the way it came (a key 0.12 s before and 0.08 s after): straight to the lapel, the curled
  fingers went 0.4 to 0.66 through the chest.
- **The face is part of the clip.** Every clip carries `faces` ((seconds, mood), on whole frames), baked as `Face`
  markers whose Value is the mood (GooberFace's names). A one-shot ends on Neutral; Arrive and Setup end Glad, for the
  clip that follows. The film shows them (`face_png.py`: a picture a mood off the face sheet).
- **A touch is measured, never assumed.** `k.gap(pose, a, b)`: how far two bones' pieces are apart. The snap's
  fingers were 1.2 studs apart and the clap's palms 1.2; the shapes were found by search on `gap` (`snap0`, `snap1`).
  Flat palm on flat palm cannot be done: the cuffs are 2.6 wide to the hands' 1.1 and went 0.8 into each other, so
  the hands meet as a shallow steeple leaning 11.5 degrees in (hands 0, cuffs 0.18 clear). `measure` prints both.
- **`SixSeven`** (2.8 s, Weigh 0.45): the easter egg, both palms out and weighed against each other eight times, the
  body rolling after them and the head the other way (the decoy's SixSeven, `decoyPose`); for the Idle now and then,
  never on a player's action. A dab was tried and dropped: its hand cannot come near its head without going
  through it.

### Round 2: every arm on one axle, its shoulder plate turning with it (2026-12-22, films approved by the user, uploaded, in the Game place)

The first clips swung the arms through his shoulder plates (up to 0.4 studs). The plates are bones now (`PauldronL`, `PauldronR`, Motor6Ds on the Root about the arm's own pivot).

- **A robot's shoulder is one axle**: plate and upper arm turn as ONE about the left-right line, no tilt, no slide, no lag. Plates that tilted, slid and followed late were sent back
  ("too much freedom and doesn't look good for a robot"). What goes to a side is the upper arm's spin and the elbow: swing, spin and elbow reach every place the hands need.
- **Way up from behind the counter**: the elbow draws straight back while the forearm folds, then pushes ahead (`drawn_up`); home is the same way round (`let_down`). A free arm is dead still (`hangs`).
- **One set of clips for both GOOBERs** (thruster, and the cave's drill), `anim/axle/` (`NOTES.md` has the maker's rules): `python3 axle_clips.py json`, `lune run clips_to_rbxm.luau`, then `../upload_clips.py --go`
  and `../game_clips.py`. `ids.json`'s `RobotFirst` holds the first clips' ids, `../../versions/round2` their model: both go back together, never one alone.
- **CaveArrive and CaveLeave** are `Clips.RobotCave`, played in the place of Arrive and Leave under a rock roof (`StallController/Cave`); their travel is not in them:
  `anim/cave/travel.py` writes it, for the films and as `StallController/CaveTravel.luau`.
- **A clip changed under a sound cut to it takes the sound with it**: the arm servo is one track a clip off the joints' speed, and Sad's new hand moved at 0.6 s where the old one did at 1.4. `ship.py arms`
  cuts the 14 tracks again from the picked recording, as a new take (`_2`): an upload under a used name changes the asset the live game plays.
- **Proof in the engine**: every uploaded clip played through `Rig` on both models in a playtest, 12 parts at 8 moments each against the approved films' own numbers: 0.004 studs at worst.

### Stock with the potions in it (2026-12-22, five takes, in the game)

`Stock` is 8.1 s now (`echo_clips.stock` the body, `axle_clips.stock` the arms, events `TakePotion<pad>` / `Potion<pad>`), for both GOOBERs.
Its film and checks: `TraderRobot/PotionTable/` (`film_table.sh`, `treat.py measure`, `clear.py`: what each bottle passes).

- **A thing in a flat hand stands on the palm's skin** (a frame of its own: its up out of the palm, its look down the fingers), never on the
  pinch point; one bottle a hand, the palm level from the dip to the let go (under 10 degrees).
- **A new beat goes inside the clip**: cut in after it, it snapped ("it was not being prepared at the final of the old animation"). The free hand
  is on its way in while the other still throws; compare the change's hand speed with a change they like.
- **A toss is a throw** (gravity 62, 2.2 over the hand, one tumble, 0.93 s), caught only over its last 2.2 studs. Braked over a second it "floated
  linearly"; not at all, it "landed too hard".
- **A longer clip bobs differently**: beats fitted to the old length keep the old bob (`hover(t, 6.0)`), blended over after them.

### Round 3: the clips flow (2026-12-22, films approved, uploaded)

The user: "not as smooth as others and they have some snaps". Measured, the one-axle set was rougher than the first one (Stock's change of speed a
frame 0.119 studs against 0.078).

- **Two causes**: every curve stood still on each key it turned round at, and seven clips yanked the hanging arm up from behind the counter in 0.17 s.
- **Keys say where, `anim/axle/flow.py` says how**: one least-jerk line a channel (third difference), exact on the frames a hand touches a thing
  (`pin`), close to the other keys, free between. It looks ahead, so a joint is on its way before its beat. A finger's snap alone keeps its edge
  (`pin="sharp"`). The jolts fell 47% over the set with every touch still at 0.00.
- **A free hand comes up once, early, and waits at the chest**: brought up in the middle of the other's deals it swung wide round the counter.
- **A palm that carries is levelled after the arm has flowed** (`limb.level`), or it tips 16 degrees on the way.
- **A blend out of a cut clip keeps the speed it had** (`Rig`'s blend tracks it); from rest, every reaction stopped him for a frame.
- **His face at rest is `Content`**, never Neutral's flat mouth: out of a laugh only the eyes open, over 0.32 s, and the smile stays.
- The photo of scene 12 plays SnapLeft, SixSeven and `Cheese` (Wow's jump with both hands beside his face: straight up, they left the picture).
  **The print is an uploaded picture of that same moment**: a change to anything in its last frame needs `photo.sh picture`, `picture_upload.py --go`
  and `SquadPrint.PICTURE`, or the photo in the hand is not the one that was taken. `photo.sh` films it with these clips. `ids.json`'s
  `RobotAxleSecond` and `TraderRobot/versions/axle1` hold the clips before.

## 66. The Mythic Chest's clips: a box that flies on a dragon's measured wingbeat, its clips as functions of time on its own generator (2026-12-18, four rounds, filmed in ror over its pit, round 4 judged good by the user, uploaded and wired the same day)

Eleven clips for `Assets/models/Events/MythicChest` (16 rigid MeshParts on Motor6Ds, Models.md 118; PlanMonetization.md
section 8: "flies up out of it on its own wings, beating, like a living thing"), in `anim/`. Section 65's method on the
chest's generator, **its wings on the Gargoyle's wings' own stroke** (section 46) and its box on the chests' rattle and
pop (section 54).

```sh
cd Assets/models/Events/MythicChest/anim
python3 chest_clips.py measure [Clip ...]         # the rig against the generator, seams, speeds and jumps, what is through what, the pit, the events
python3 chest_clips.py plot [Clip ...]            # preview/plot_<Clip>.png: every joint against time with the events drawn on
python3 chest_clips.py sheet <Clip> [n] [views]   # preview/sheet_<Clip>.png, the chest's own renderer
python3 chest_clips.py look <Clip>@<s> [views]    # one moment, large
python3 chest_clips.py json                       # clips/chest.json (Transforms), clips.json (seconds, loop, seams, events), film/<Clip>.json
lune run clips_to_rbxm.luau                       # clips/<Clip>.rbxm: KeyframeSequences, 60 keys a second, a KeyframeMarker an event
cd -; Assets/models/Events/MythicChest/anim/film.sh arrival|idle|bought|leave|clip <Clip> [near|wide|side|buyer|above]
```

- **The contract**: the game stands an anchored `Heart` at the chest's place (its foot's middle: the stall's pivot,
  `StallCore.ChestHang`'s frame) and hangs `Body` from it on a Motor6D whose C0 and C1 are the box's middle in each
  ((0, 2.9, 0) over the foot: a thing in the air turns about its weight, never its foot); every other part on a Motor6D
  at its `Joint` attachment, as `huntPieces`' `jointTo` builds them. The Body's Pose is the whole chest's move in its
  place: its bob, its flip, and in Rise and Dive the pit's 13 studs. **Travel over the map is the game's**, on a spring.
- **Three seams**: HOVER (Hover's first frame), FLY (Fly's), OPEN (OpenHover's). Every one-shot starts and ends on
  one (`measure`: 0.0000 studs at every seam), so the chain is Rise > Hover (Peek) > Take > Fly > Brake > Open >
  OpenHover (Spit a good) > Close > Take > Fly > Brake > Dive, and a rest's end is Hover > Dive.

| Clip | Seconds | Its idea | Events (and a Flap and a Gust a stroke) |
| --- | --- | --- | --- |
| `Rise` | 3.3 | up the pit like a cork with its wings laid back, one turn as the box clears the floor, thrown open at the top of its leap with its lid gaping on the gold (a roar), falls and is caught on one hard stroke as the lid slams, a wet dog's shake | Launch 0.27, Burst 0.62, Roar 0.90, Snap 1.50, Shake 1.97 |
| `Hover` | 5.0 loop | six beats at the Gargoyle's 1.2 a second, no two the same size; every downstroke heaves the box up and tips its nose down (the wings stand behind its middle), and the lid lifts a hair as the heave lets go | |
| `Peek` | 2.5 | leans at the watcher, its lid up 30 degrees on the gold, trembling; snaps shut and recoils, two clacks | Peek 0.30, Snap 1.07, Clack1 1.37, Clack2 1.57 |
| `Take` | 0.97 | bought: a backflip with its wings clamped in, its lid falling open as it goes over, and it comes out of it laid forward on its way | Flip 0.17, Over 0.45, Go 0.67 (Go: the game starts its travel) |
| `Fly` | 2.0 loop | laid 27 degrees forward, the Gargoyle's beat on its way (1.5 a second, a full stroke, swept back 10 and let down 4) | |
| `Brake` | 0.9 | rears back on the Gargoyle's flare (thrown forward and spread over 0.08 s, the wings beating on under it), swings through and settles | Flare 0.13 |
| `Open` | 3.3 | the chests' rattle in the air (fourteen knocks, 6 to 10 a second, each its own strength and side), its wings beating quicker and smaller as it swells upward; a tease; the hush with its wings thrown up wide and shaking as it sinks; the pop on one kicked stroke, the lid past 120 and back, the ember left behind and knocked on the rim | Knock1 to 14, Tease 0.97, Hush 1.75, Pop 2.00 |
| `OpenHover` | 5.0 loop | the hover with its mouth held up, the heap riding the beat | |
| `Spit` | 0.83 | a good thrown out of its mouth: the heap kicks, the lid is thrown wider, the box recoils on a hard stroke | Spit 0.10 |
| `Close` | 1.67 | its lid slammed at speed, a hop, a pleased shimmy | Snap 0.30, Shimmy 0.53 |
| `Dive` | 1.6 | rears with a last clack, tips over its nose and goes down the pit head first, wings laid back | Rear 0.13, Clack 0.30, Tuck 0.70 |

### Round 2: the wings are the Gargoyle's, joint for joint (the user's, 2026-12-18)

Round 1 beat each wing on its hinge (the generator's `flap`, out and down about the line of its back) with a little
fan on top; the user: "right now you're only moving one bone of the wings, not all the bones like in the gargoyle
wings cosmetic and the exact movement is really good, it was made through a lot of studying". It had taken the
Gargoyle's ideas and none of its joints. Now:

- **The stroke is `EquipmentWearController/Wings.luau`'s, copied as it stands**: its four curves (OPEN, SWEEP, FOLD,
  FAN) key for key, each finger's lag, the MIDDLE a stroke's size scales about, the flare, the sweep back and let down
  on its way, the two sides never together (lag, size, the fan's draw-in and the sweep each on a slow wave), its
  springs (the arm 30 rad/s at 0.8, the fold 22 and the fingers 18 to 26 at 0.55), its `soft` limits and `keepFan`,
  and `Wingbeat`'s rates and sizes (1.2 beats a second at 0.85 hovering, 1.5 at 1 on its way, a hard stroke 0.45
  more). The waves turn a whole number of times a loop, so a loop meets itself.
- **Which joint is which**: the Gargoyle's "open" (the wing let out and down IN ITS OWN PLANE) is this rig's `tip`,
  not its hinge; the sweep is the sweep; **the hand's fold on its crease was missing from the rig's words and needs no
  new bone**: every finger turns on the wrist, so the fold is one more turn of all four about the line out of the wrist
  where the last finger's skin meets the arm's (`chest_kit.CREASE`, `mythic.WEB_AT`), before each finger's own fan. The
  fan is carried over as a share of this wing's own (laid back to wide open), since these fingers open 22 to 84
  degrees where the Gargoyle's open 56 to 124. The hinge stays at 0 in flight (the pit's laid-back pose alone uses it).
- **Read the joints of the thing you are told to copy, not its description.** Section 46's words ("comes forward round
  the body and folds") fit a hinge flap with a fan as well as they fit the real stroke; `Wings.luau`'s `stepSide`
  (which axis each angle turns about, and in what order) does not.
- **The limits were searched again for these joints** (`through` on a grid): open -5 (the lid's arch) to 78, sweep -25
  to 38, fold to -60, with the lid shut or thrown past open.

### Round 3: further forward and down than the Gargoyle's (the user's, 2026-12-18)

"It should bend more than the gargoyle wings towards the front and down." The Gargoyle's limits are its wearer's (a
gun's arm stops the sweep forward at 16 degrees, a leg the fold at 60); a box has neither. From the middle of the way
down to the middle of the way up the keys go deeper (the open 62 > 74, the sweep forward 14 > 25, the hand's fold
56 > 78), and the wing's own hinge, which the Gargoyle's wings do not have, lets the whole wing down at the foot
(`HINGE`, 0 at the top to 24), so the claws pass 2 studs under the box's foot and round its front corners. The times,
the top of the stroke, the fan, the lags and the springs are the Gargoyle's still. Limits searched again: open to 88,
sweep 32 forward, fold 88. The lowest any wing comes is 2.7 studs under the chest's place (the floor is 3.0 under it
over the hole, 3.5 at a buyer); the Rise's catch was raised 1.1 studs for it.

**The dragon reference is not on this machine** (`~/Downloads/prowler-dragon-variant-rig.zip`, the Gargoyle's round 5:
gone from Downloads, and no dragon or bat rig anywhere under the home folder), so round 3's depth is by the user's
word and the rig's limits, not measured off it. With the file back: `tools/reference/render_motion.py` and
`measure_bones.py`, each bone's furthest forward and down against these keys.

### Round 4: the stroke is the dragon's, measured (the user's, 2026-12-18, with the reference back)

"You need to also bend the one that starts with forward just like the dragon and study it thoroughly to make it a lot
better." Rounds 2 and 3 let the wing out in its own plane, which on this chest goes BACK and out; only the hand came
forward. The reference (`~/Downloads/prowler-dragon-variant-rig.zip`, `Action.002`, its upright hover at frames 35 to
59) was rendered from five sides (`tools/reference/render_motion.py`; `anim/dragon/ref_*.png`) and then MEASURED
(`anim/dragon/measure_wing.py`: every joint of the left wing from the shoulder in the body's own frame, out, forward
and up, in wing lengths, a frame a line; `dragon_rows.json`). What the numbers say, and no picture had:

- **It is the ARM that goes forward.** Shoulder to wrist starts 43 degrees over level, out and 7 back, and is thrown to
  44 UNDER level and 48 forward of the body's side. Ours at its foot stood level, 22 degrees BACK (`dragon/fit.py`
  prints both).
- **The downstroke is a third of the beat** (8 frames of 25), not the Gargoyle's 0.45: a power hover. (Wrong, measured again on 2026-12-31: **10 frames of 21, 48%**. The third came from joining
  this stroke to the slower recovery of the beat before; `Assets/references/dragon/MOTION.md` 1. The chest's clips were built on the third and passed so.)
- **The hand lags, then whips**: still over the arm while the arm is already level, under and inward as the arm stops,
  so the two wingtips all but meet low in front of the body 3 frames after the arm's foot (0.1 of a wing out, 0.5
  forward, 0.7 down); folded under as the arm rises, opened only near the top.
- **On this rig the arm's way is the HINGE** (round 1's joint, which rounds 2 and 3 left at 0): the line it turns
  about stands 42 degrees forward of the chest's side, where the dragon's arm goes. `dragon/track.py` solved sweep and
  hinge at 13 moments with the wing's roll chosen smooth: the arm 0.00 to 0.02 off the dragon's direction at every
  one, the hinge from 4 to 122. The hand's lag and whip are its fold (40 back to 100 forward). The fan, each finger's
  lag, the springs, the two sides never together and the wander are the Gargoyle's still.
- **A frame-by-frame fit of every joint at once was noise** (three joints give the arm one direction: it jumped between
  answers frame to frame). One joint chosen by hand, the rest solved, gave a track.
- **A harder stroke starts higher and is thrown faster; its foot is the measured beat's**: scaled past it, the hand's
  whip drove the last claws 0.7 studs into the box (the catch, the pop, each spit).
- **The chest flies 2.7 studs over its place** (`LIFT`, in the clips): at a stroke's foot the claws are 5.2 under the
  wing's place and the floor is 3 (3.5 at a buyer). The game's numbers stand.

Left, deeper than modelled: the last claws 0.12 to 0.20 studs into the rail or the box's end for a frame or two of a
hard stroke's whip (Rise's catch, Peek, Brake, Spit, Dive's rear), a ring thrown out 0.10 to 0.14 into the arm passing
it, and the blade's hem at the crease as before.

What round 1 took, still true:

- **Every joint follows its curve on a spring, and what hangs is hung** (`_run`): the ember's cage and the two rings
  swing toward where they would hang under gravity less their own pivot's acceleration, read in the frame each turns
  in, and stop on what stops them (the chest's front, the lid's rim at -88, with a bounce). So a flip flings the rings
  out and the ember rides every heave, with no key written for either. A loop is run round four times; a one-shot
  starts on its seam's own springs and its last 0.3 s ease what is left onto the next seam.
- **A turn that starts at full speed is a one-frame jump**: the Rise's spin on an ease-out began at 3.9 studs a frame
  at the claws (`measure`'s sharpest change). It is keyed through a short first key now.
- **The cues are read off the drawn wings** (`beats`): Flap at the left arm's fastest on its way down, Gust at that
  stroke's end, into each clip's events.

Measured (the last run): the kit's bones 0.000000 studs off the generator's; every seam 0.0000; nothing still for
0.1 s; sharpest change of speed a frame under 0.6 studs everywhere but the Open's pop (1.5 at the claws, 1.6 at the
ember: the pop is the slam), the Rise's catch (1.0) and the Close's slam (1.5). Through each other, deeper than modelled: the last blade's
hem, whose last 3 degrees lie past the crease, 0.13 to 0.15 studs into the arm's own skin through every fold, where the
two skins meet.

**The hole is too narrow for the wings.** Laid back as far as they go, the chest is 15.4 studs across; Fossil Dig's
hole is 12 (`HOLE_CELLS` 3). The Rise and the Dive face the hole square and turn only once the wings are out (the box
alone is 11.4 corner to corner), so 1.7 studs of each wing pass through the floor's edge on the way. Four cells (16)
clears them.

**Uploaded and wired (2026-12-18)** with the robot's (section 65): `Assets/models/TraderRobot/anim/upload_clips.py`
and `game_clips.py` take this folder's clips too (ids under `Chest` in that folder's `ids.json`). The chain plays as
above (`StallController/ChestShow`), its flight and the moment each good comes out timed on both sides by
`StallCore.Chest` (GO is Take's Go, POP Open's Pop, SPIT Spit's event: change them with the clips). It goes home and
dives after giving, and Fossil Dig's hole is now 16 across (`HOLE` here). What follows was the plan, kept for its
reasons. It needed: the Heart and the
Motor6Ds in `StallController/Pieces` (it welds the model whole and beats a stand-in's wings today), `StallCore.Chest`'s
FLY and OPEN and `Pieces`' CHEST and DIVE read from `clips.json` (Take's Go, Open's Pop, each Spit), `chestFx` told
each Knock, the Tease, the Hush and the Pop from the markers, the goods leaving on Spit, and every sound (Sounds.md 8:
Flap and Gust for the wings). To ask the user: whether it goes back down its hole after it has given (Close, the
flight back, Dive: the films' ending) or leaves another way; the backflip on a purchase; the hole's width.

**Its travel, round 2 (the user's, 2026-12-19: "after the flip it does a snap rotation towards me, it should be smooth";
"it should follow where the camera is looking, not where the character is looking")**: the flight laid the chest along
its way from its first frame, and out of the backflip it faces away from its buyer, so it spun half round in one frame.
Now `ChestShow`'s flight turns it from how it stood to its heading over the first half of the way (`FLY_TURN`), the
brake turns it from where the flight left it (`BrakeFrom`, no longer a lerp compounding on itself every frame), and it
banks into every turn (`BANK`, eased, drawn on the rig only: its goods ride it level). Over its buyer it hangs out
along where their camera looks (`StallCore.ChestHang(root, way)`; the server reads the way from CameraSync and relays
the buyer's to everybody, `Stall.ChestFacing`), the way eased round them at `TURN`, so it swings round the body and
never cuts through it. Checked by reasoning and the linters only: the playtest drew no 3D and took no console keys.

## 67. The results stage's walk, idle and cheer: the commander's stride carried home (2026-12-20)

The squad's walk from their pods to their squares in the recovery bay (`LobbyEnteringController/Arrival`), and the stage's
idle and the MVP's cheer, all our own in place of Roblox's R6 clips (the user: "I don't like the roblox default").
`Assets/animations/StageWalk` (README.md) bakes them as KeyframeSequences from lune.

- **The walk is the commander's stride** (section 64: the reference legs of section 56, hips at the height the weighted
  legs stand them at, chest, arms and head each on a beat of its own) with a carriage of its own. Three styles were
  filmed (Stroll, Swagger, Stride); **the user picked Stroll**: easy and loose, arms swinging free, chin level.
- **Shorter strides than the commander's** (Reach 0.8): at the reference's own the legs part 74 degrees and the hips
  sink into what reads from three quarters as a crouch.
- **A sole never goes under the floor**: a leg whose sole would be takes it in its knee (slid up into its hip), as
  `pod_clips.ground` does. The generator prints the lowest sole (0.000).
- **One cycle in place**, a Footstep marker as each foot lands (Left at 0, Right at half): the root carries the body
  and the clip is played at the body's speed over its own (`avatarClips.WALK_SPEED`), over the idle at a weight that
  shrinks the stride as the body slows (`Arrival`'s reach). The pod's GetOut hands to it mid-stride, on its foot.
- **A body that wears a movement walks in it** (a glide, the Stampede, a broom, a toad) over the idle alone, its hover
  lifted as the dressing room's copy is (`classAvatar.HoverOf`). Test with `results 4 mix` (Commands.md).
- **The idle and the cheer**: three takes of each (`stage_clips.luau`); **the user picked At Ease and Fist Pump**, for the classes screen's turntable too (`avatarClips`: no Roblox clip is left in the lobby). An idle is a mood
  loop and stays subtle (the reference idle's size: a breath twice a loop, a slow look, the weight on one leg, every
  part on its own phase, whole cycles so it joins itself). A cheer runs its curves through their keys, each part late
  on the one before, from a dip of anticipation to its blow and back to the stand.


## 68. A live body handed to a copy mid stride, and feet that stay down (the tutorial's one pod, 2026-12-21, filmed in ree / ror, measured in Studio)

The user: "the pod entrance is just too fast and the player slides to it". The live body ran at 22 studs a second to the
ramp's foot and a copy started the clip there: 1.25 studs in a frame and a dead stop. `StationController/Boarding`,
`Assets/cinematics/boarding/film.sh` (films it, `measure.py` prints the slide), before and after in its `preview/`.

- **The live body slows before it is handed over** (the game's own walk under it), a few strides out: a copy taken over
  at a full run has to run too, and the commander's stride at 22 studs a second sinks and skates.
- **`Commander.Match`**: the copy starts where the live body is, in its pose (read off its parts, let go of over 0.28 s),
  at the phase whose legs are nearest both in place and in speed. Its way in is one curve from that speed to a walk's.
- **The copy is on the live body, unseen, before it takes over** (`Commander.Mirror`, `Boarding`'s `shadow`): a joint's
  Transform reaches its part a frame or two late, and an anchored root showed it sat in the pod for two frames.
- **A foot that is down stays on its spot** (`TStyle.IsFirm`, `hold`): the leg is moved over whole by what its sole is off
  the place it came down, let back over the swing; never turned (56). Its strides are shorter (Reach 0.8), or the hips
  sink at each toe-off and the other foot skims the floor. In Studio: 0.000 to 0.007 studs of slide a step.
- **A copy stood in a live body throws it**: a Humanoid turns its parts' collision on as it enters the Workspace, so it
  is turned off once parented, not before (the player went fifteen studs up).
- **A scene on ground nobody chose plans its camera first** (`StationController/Eyes`): every move is tried over the real
  ground before it is flown, on the clearer side, its corrections smoothed over the whole of it, and nothing right
  before the lens over the middle of its frame. **A ray misses what has CanQuery off** (the dig's bones, trees and
  cactus: his skull was once behind them): Eyes reads their boxes once and meets them by hand. With them and the
  crystals' real prisms counted, of 400 places on the dig 118 had a fault in scene 11 or the run, now 31, most a sample
  or two; of 447 falls 52 hid some of his skull in scene 13, now none (`tools/tutorial/pod_sweep.py`).
- **The steps are fitted to the way** (`Commander.StepTo`), so the clip finds the left foot coming down as its own first
  step does.

### Out of a scene: its own copy walks on (2026-12-23, filmed in ror, measured and watched in a Game playtest)

The user, of the cut from the shard to the live body: "a big snap on the movement of the player and the camera", "a lot
faster on the start ... then slows down a lot", and the minigun back in the hands for two seconds. Measured: 22 studs a
second, then 9 within 0.4 s; the lens at 200 degrees and 60 studs a second.

- **Where a scene has a copy on screen, that copy goes on** (`Boarding`'s `THeld`): no body to swap, so nothing to match,
  equip or snap. The copy that climbs in still takes over from it mid stride (its root waits on the seat), pose, phase
  and speed the same.
- **One pace, not a run and then a walk** (`walkFor`): the way is measured first and the top speed worked out from it, so
  gathering, going and easing are one curve that ends at the clip's own walk. Its steps are fitted over the whole of it.
- **The lens goes about the body** (`swung`: bearing, distance and height eased on their own, its look kept off the
  bearing), starting at the speed the last scene's was going; lerping two frames would cut through the body.
- **A held thing is held by its end and does not turn in the hand** (2026-12-23, the user: "the shard goes inside players
  hand ... really noticeable because its rotating"): its foot in the fist, the rest out of the arm's end (`Shard`'s
  `gripOf`), its angle in the fist changing only as the arm goes from up to forward. One in flight has its turns counted
  down to the moment it lands, so it arrives already lying as it is held.
- **A flip from hand to hand** (`Shard.Flip`): dip, throw, one whole turn end over end across the lens, the eyes on it, and
  its weight in the catch (the arm and the chest kicked down). The arc is worked out from both hands each frame, the far
  one wherever it is by then. Played while the lens is still and right behind: under the turn to the pod an arm hid half.
- **One object all the way**: handed from the scene's body to the copy that climbs in and to the seat (`Shard.Give`,
  `Shard.Seat`), one size, never a second one made for the next scene.
- **What moves the lens is read frame by frame in the game**: a jerk 1 s into the walk looked like the ramp's shake and was
  the lens dodging the box round the T-Rex's bones as the body stepped out of it. A box roomier than its thing is
  eased round both ways, never at once.
- Film: `HELD=true FROM=<degrees> Assets/cinematics/boarding/film.sh <label>`; before you call it smooth, print body and lens
  speeds over time.

## 69. A photo drawn from a jacket in one move, and looked at through the commander's eyes (scene 12, 2026-12-21, filmed in ror)

The user: the take-out was "tweaking a little like shaking goes out -> in -> out"; the close-up "not as good as it can
be"; no hand on the photo's corner; "BRAVO + GOOBER + ME" took the feeling out of it (now THE TEAM).

- **Plot a held thing's own path before touching its keys** (`Assets/cinematics/photo/pod_path.sh`: place, speed and turn
  at 60 Hz, and every turn back on its way). The fist was on 26 keys, several of them "beside the way": the print stopped
  dead at the slot's mouth (9.4 studs/s to 0.8), was flung to x 1.14, y 1.15 and came back to 0.37, 0.7: three strokes, four
  turns back across, three ahead. No report on speed changes a frame had shown it.
- **A gesture is a stroke**: one cubic curve between two places and one smootherstep of time (`ACT.Right`, `stroke`), so
  speed rises once and falls once. Grip to pocket, pocket to held, held to low, low to pocket, press: five rows where
  there were 26. Now one peak (4 studs/s) and no turn back on any axis.
- **What is held is placed from the fingers, not from the arm**: a point on the fist times the print's own turn (on its
  own stroke, 0.12 s late). Carried in the arm's frame it took every roll of the arm.
- **A thing leaves a pocket along its own length**, deep past the fingers until they close on it (`PINCH_IN`), or it pops
  into view the frame it is shown.
- **A seat clip's arm has a roll of its own**: let go of it over the whole stroke, or a quarter of a second spins it.
- **An arm slid into its shoulder past its limit kinks the path**: bend the stroke away from the joint.
- **A close-up is a place in the world**: the print is a real card (`UI/SquadPrint`), seen from the commander's
  eyes with the planet behind it, where the last one was a picture on flat dark. The planet is not moved there: the pod
  is seen to come round about its climb, so it is still leaving it. Two versions were mocked up: this, and one
  take from the front with the picture turned to the lens (no cut, but nobody shows a photo away from themself, and it
  loses the planet).
- **A photo with the player in it**: the picture taken once without them, and their own avatar drawn over it in a
  ViewportFrame on the same lens (they stand in front of everybody). Only their body is run to the flash for it, not the
  whole set.
- **Only Studio proves what the engine draws** (0.752, 2026-12-21; ree and ror drew all three): a ViewportFrame in a
  SurfaceGui standing in the Workspace draws nothing (the gui goes in the PlayerGui with an `Adornee`); an EditableImage
  draws nothing on a Humanoid's own Head, though an uploaded picture does (`bravoFace.Wear` puts the face on a clear shell
  over the head); and an image fetched by PreloadAsync still comes in late the first time it is drawn (`SquadPrint` draws it
  unseen under the letterbox first).
- **In and out of a memory**: the swap to the live set is under the light the paper catches; the moment is then alive
  inside the same paper on the same grid, and the paper clears. The way back is under the shutter's flash.

## 70. Five people waiting for a photo who never wait: one cause to the next (scene 12's moment, 2026-12-21, filmed in ror, played in Studio)

The user: "one of bravo team is at the left still for some time ... make her/him be doing something like seeing the phone
and then throwing it ... they need to feel human". `StationController/Photo` (acting) and `PhotoProps`; the film is
`Assets/cinematics/photo/photo.sh lens`, before and after in its `preview/life_before_after.mp4`.

- **List the waiting first**: a row a body, a column every half second, what they are thinking in it. The old six
  seconds had Doc stood 1.4 s at the edge of a wide screen, Reyes 2.8 s, Mira 3.2 s, all of them until their cue.
- **A chain, not five gestures**: each beat is the cause of the next (the head slides in, the phone flies, one ducks, one
  catches it, she swats him), so everybody has something to look at and the eye is carried across the picture. All of
  them looking at one thing that moves says "together" more than any pose.
- **Start in the middle**: on the first frame a fist is already on its way, a cup at a mouth, a foot in the air. The
  paper and the flash cover the first 0.6 s, so what must be read starts after it.
- **A thing in the hand is what makes a person**: absorbed is a chest over a phone (the dig's Inspect poses), late is a mug.
  A prop is always in a hand or in the air: the phone is thrown from where the hand is, falls slower than the world
  (34 studs/s2, 0.9 s over the group), turns over as it goes, and the catching hand is put on the spot it comes down on.
- **A hand on a point is a layer** (`HOLDS`, `Commander.ArmTo`): a share keyed over the pose, so a fist bump, a hand
  before a mouth, a swat and an arm round somebody meet what they touch while both bodies move.
- **R6's arm straight up only comes to the top of the helmet**, beside the face: a raised hand in front of a low lens hides its
  owner. Out to the side, or a thing held up in it.
- **Compose the last frame first, on the widest avatar** (`BODY=dressed`): four abreast and the fifth in the gap, off the
  floor; every face whole. Then walk the beats back from it.
- **Hips move, soles do not** (`plant`): a leg follows the chest over it, and leaning ones slid a stud over the moment; each
  leg is moved over whole to where it stands (0.1 now).
- **A look at somebody who passes behind you goes round the back of the head**: let go of them before they do (a head
  turned 9 degrees in a frame).
- **Key a gesture's peak for the time its spring needs**: beckons 0.25 s apart never got up. One raise, held, one scoop.
- **GOOBER's hands on the flash are "absolute cinema"** (the user, 2026-12-24, with Scorsese's picture: "instead of their arms being diagonal they need to be rect, so people makes memes of it"): upper arms straight out, forearms straight up, palms at the lens, dead still. `cheese` in
  `Assets/models/TraderRobot/anim/axle/axle_clips.py` (`CINEMA`: the upper arm opened 55 degrees out of its plate, for this pose alone); `one_clip.py Cheese` and `film_quick.py film Cheese` make it again without touching the others. The photo after the T-Rex (`Assets/cinematics/bravo_home`) plays the same clip.
  The print's picture is taken again with it (`photo.sh picture`, `picture_upload.py`), and a film's local copy of a repainted model needs its mesh as well as its paint (the trophy head came out scrambled).

## 71. The same four people in the dig, the crystal and the photo (squad Bravo's tells, 2026-12-21, filmed in ror through the game's own Dig and Field)

The user: "you can clearly know that the one that had its weapon thrown to the floor its the one that in the photo
recreation also dropped something". `Bravo.md` says who does what; this is what made it read.

- **One line of the body, one pose, used in every scene** (`Commander.POSES`: `MiraChase`, `DocCover`), never a likeness
  posed again. Judge it first in the scene where it is smallest.
- **A tell is a silhouette, so design it as one**: R6 has short fat limbs and a kit with a pack, and an arm in front of
  the body or beside the helmet is not there. It reads when it leaves the outline: turned so the side with the arm is the
  lens's (Kane and Doc swapped places for it), a gun carried on past the hand, something held clear above the head.
- **Two who mean something together make one picture**: Kane over Doc, his gun a roof, says it at 45 studs; the same
  Kane with his arms wide, side on, was one more block.
- **Spread them for the eye that will look**: the four back to back in a square were one white clump from where the
  player stands. In a row along the way they come from, up off the dark rock, their fill nearly solid, each is made out.
- **An arm over a helmet**: the shoulder on that side is the high one (the chest rolled, the head tipped away and
  down), or the arm goes through the helmet.
- **A gesture must get there**: a pose at rate 5 to 6 takes 0.4 s with the left arm's pace, and beats 0.4 s apart never
  arrived. Talking hands are at 12.
- **Film the game's own scene, never a copy of its beats**: `Assets/cinematics/bravo_dig/dig.sh` runs `Dig` itself on
  stand-in bodies (`before` is the frozen files laid over); `bravo_shut/field.sh` runs `Field`, `bare` for the bodies alone.
- **"Make sure all the animations are smooth" is measured, never looked for on a sheet of stills** (the user, 2026-12-24, on the films of `Assets/cinematics/bravo_home`): stepped 60 times a second, every limb, gun and the lens, what changes speed or turns in ONE frame, and every gun inside a body (`film.sh`, `SMOOTH=1 REPORT=1`).
  It found what 28 stills had hidden: arms put on a point behind their shoulder flipping over in a frame (swing them round the shoulder), a body standing still for the one frame its legs change source and then catching up, a new stance throwing a foot already on its way, a rifle through its own owner's leg. A blow may start in a frame; a gesture never.

## 72. A pocket butler who floats, frets and throws: one act on springs, in code (the Mini GOOBER, 2026-12-21, the film liked, unplayed)

`EquipmentWearController/MiniGoober`, on the lantern's method (section 32) written in the root's own space.

- **A floating thing with a face turns it to who it belongs to**: its wearer's camera is behind them both, so facing ahead it
  showed them its back all match. It looks back at them once a thing has landed, as long as they are hurt, and one
  glance in three.
- **The act only says where each channel should be** (`choose` fills `wanted`), and every channel is a spring toward it (rise,
  pitch, turn, nod, each arm, the tie, the thruster), each at a rate of its own: the overlap, the overshoot and the way
  back to the idle come free, and no two parts move in step. What hits (the pop, the whip, the cap landing) is a kick to
  a spring's speed (`beat`).
- **What is in the air is its own**: the cap was the head's child and was whipped about with the throw, through the thing it
  was thrown over. In the air it stands upright over where the head was, and eases back onto the head as it lands.
- **Notice, make, wind up, throw, settle**: 0.2, 0.22, 0.3, 0.16 s. The cap is at its top as the thing leaves under it.
- The numbers: 0.0002 studs a frame of second difference floating, 0.08 at the whip; about 5 us a step in ree.

## 73. Why the climb off the planet feels like a film, and the other scenes given the same (scenes 1 to 11, 2026-12-22, filmed in ror, seen in Studio)

The user: "the last part ... where the player gets out of the planet feels so cinematic ... how can we improve the other parts having
this one as an example?" Films, brief and patches: `Assets/cinematics/climb_study/` (`BRIEF.md`; `measure.py` prints a film's darks, lights and
colours).

- **Three things do it**: one big subject that can be read, one unbroken lens move that travels with it, and dark, cold round it with
  one warm light. The shots that gained all three gained most (the lift-off, the fall); light alone gave less. **A shot is about what happens in it first**: the Cannon's over the planet's rim was prettier and sent back, for the ray was no longer seen to land on the world.
- **Measured**: the climb goes from 0.02 to 0.83 in brightness, half of it cold and a fifth warm; the outdoor scenes sat at 0.24 to 0.77.
- **A pod filmed from afar with its window turned away is a prop.** Open on the face in it, then show the world.
- **The offline film is not the game's grade.** In Studio the dusk's sun, tint and sky bounce made the T-Rex pink, and its haze a flat red
  wall behind the falling pod; ror showed neither. A light is only done when seen in Studio: override it live from the Client as
  its shot begins, then write the numbers down.
- **Fire born inside a clear cabin fills its window**: from the roof up.
- **Darker is not less fog**: the haze kept at its thickness but coloured nearly black hid the cliffs and took the depth with it (the
  user missed the fog). Keep the fog lighter than what stands before it.
- **What a cut hides goes on the cut's own frame**: the server tells the scene first and takes the bodies away after it in the same
  step, so both reach the client together (88 bodies near on the last frame of play, 3 on the first of the scene).
- **A hit is measured hand to body** (`photo.sh check`, "Meant contacts"): Mira's swat stopped 0.15 studs short and he recoiled first.

## 74. A bottle caught, opened with the teeth, drunk and thrown away over whatever is held, in code (the trader's potions, in the game)

`Game/Client/Utils/potionDrink` (the numbers), `potionDrinkFx`, `StallController/Drink`; film `Assets/effects/potiondrink/preview.sh`, and on the real
controllers `tools/ree/bodypose.sh` / `viewmodel.sh` with `"Drink":1`.

- **Keys say where, springs say how**: the hand, the bottle's tip, the head, the chest and the view each on a spring of their own rate, so nothing stops
  together. What hits is a kick to a spring's speed: the bottle's weight as it is caught, each gulp.
- **What touches is worked out, never keyed**: the bottle's mouth is on the lips of the head as it is tipped now; its flight ends on the hand wherever it is.
- **The left arm is the last word on its shoulder** (`BodyPoseController.DrinkOf`), over a gun's hold or an axe's; the bottle hangs on a Weld from the
  torso, the space the arm is solved in, so the two never part.
- **First person has keys of its own on the same beats**: the mouth under the view's edge, the bottle left of the gun, no flash or rays at the
  burst (they filled the view), and its arm sized for its own depth.

### Its stopper bitten out and spat (2026-12-23, films and sounds approved, in the game)

The user: "make the player take out the cork on drinking the potion". The right hand keeps the gun, so the teeth do it: bitten, worried, the bottle
yanked off it, spat aside, bounced on the floor, then drunk. `StallController/OpenBottle` has the two halves (`Models.PotionsOpen`,
`Assets/models/Potions/round5/OPEN.md`): hung unseen from the closed bottle, they take its place as the teeth close.

- **The mouth is the bottle's own** (`TGrip`: where, which way, how far up the stopper the teeth close): a mosquito's is behind it, a hat's hangs from
  its tip. A turn puts it where the top was (`LEAD`), so one set of keys drinks all 21.
- **In the teeth it hangs from the torso** by the head's own frame (`potionDrink.Head`), so it goes with every shake of the head.
- **The bottle empties by its map**: a vessel wears `Half` at the first gulp and `Empty` at the last (the same map, its liquid's pixels over the level
  painted as glass).
- **Every beat after the catch takes its time** (5.5 s in all; the throw alone stays quick): sent back twice as "too fast" at 3.5 and 3.8 s. Now 0.35 s
  worried, 0.45 in the teeth, 0.7 to the lips, a gulp every 0.42.
- **What it wears later is already drawn** (`OpenBottle.Keep`): `PreloadAsync` fetches a mesh but none of a `SurfaceAppearance`'s maps (tested), so the opened
  and emptied looks are worn by four small pieces under the floor while the stall stands, or the first gulp could show a bare bottle.
- **A thing held along a line is tipped the least from standing, never faced anew each frame** (`framed`): faced, it spun half round as the line crossed the
  way it faces ("it rotates a lot", 2,900 degrees a second at the first gulp; under 150 since). `"Turns":true` in the film's context prints it.
- **First person holds the stopper on the view's bottom edge** (`VIEW_TEETH`), near where the bottle is drunk from: in the middle it was "a little too up".
- **A held tip of the view adds up**: the PlayerModule turns its next view from the camera as drawn, so `CameraController` takes the last tip off first
  (`laidTip`). Without it 7 degrees held swung the view to the sky; no film shows it, only the camera's pitch read in a playtest.

## 75. The Spider Queen's cave: eight creatures on their own bones and five R6 miners, on one clip kit (2026-12-23, filmed offline, the films "Good"; nothing uploaded)

`Assets/models/Enemies/Infested/`: `clipkit.py` (its header is the manual), a module of clips a creature (`<design>_clips.py`; `crawler_clips.py` is the worked example), `miner_set.py` (the five miners,
on the mummies' own `anim_kit.py`), `CLIPS.md` (the brief seven Opus agents worked from, one a creature), `clips/<Set>.json` and `.rbxm`. Films: `preview/clips/<design>_scene.mp4` (as it is met in play:
show this first) and `<design>.mp4` (every clip). STATUS.md there has each set's clips, blows and what the game must do for it.

```sh
cd Assets/models/Enemies/Infested; export MINER_DESIGN=<crawler|eye|bent|tick|crab|worm|walker|spinner | bone|silk|...>
heavy python3 clipkit.py measure|sheet|strip|film|cross|scene|game [only=Clip,...]      # numbers first, then pictures
lune run clips_to_rbxm.luau clips/<Set>.json
python3 clip_verify.py dump && heavy blender -b --factory-startup --python clip_verify.py    # the FBX's own weights moved by the .json's own Poses, against the films: 0.002 px at most
```

- **The body is never on `Root`.** `EnemiesController` writes `Root.Transform` every frame, so a clip's key there is lost: five of the seven models had their body on it and could not have moved at all. An empty `Root`,
  a `Body` under it, the legs' bones under `Root` and their roots weighted to `Body`: the feet stay planted by themselves whatever the body does. It costs one bone and no vertex. Check it before any new rig is called done.
- **A leg bone that carries a diagonal pair can still plant one foot**: turn the bone about the foot that stays. The Nest Walker and the Crystal Eye rear up on two legs of two different bones this way (`pair` in `walker_clips.py`).
- **Every creature has ONE idea, in a sentence, kept through every clip** (the eye never looks away; the crab is a trap; the worm pays for its strike; the walker is an elephant carrying its young). It is what makes them unlike each other,
  and what an agent with a brief needs most. The real animal is looked up first (a bobbit worm, a gibbon, a crane, a jumping spider).
- **A pose is the model module's own functions** (`about`, `turn`, `bent(...)`), its controls are plain numbers, and the kit turns whatever comes out into Poses: no Euler angle, no sign convention, in any clip.
- **Skin that stretches is measured apart from bone**: up to about 1.35 of its length never shows, a short edge inside a bend at 2 does not either; flesh made to stretch (the worm's neck) can go to 4.
- **A loop is a whole number of frames** (the kit asserts it): 0.38 s jumped where it joined.
- **"Known and left" is a fault.** What `cross` still prints is fixed or is somewhere nobody sees; two sets went back for it.
- **A thing that may be gone** (an egg) is keyed only by its own clip (`keys`), so a body's clip never brings it back.
- **Python 3.14 starts pool workers afresh, not by a fork**: each rebuilt the model (four times the RAM and the time) until the pool was given `get_context("fork")`.

## 76. The dig's two dinosaurs: a flier that sticks in the floor by its beak, and a crane made of bone (2026-12-24, in the game; the user judged them good but for the Idle)

`Assets/models/Enemies/Dino/`: section 75's kit copied and widened (`clipkit.py`), `CLIPS.md` (the brief four Opus agents worked from), a pose module a creature (`ptero_pose.py`, `longneck_pose.py`) and its clips; STATUS.md there has every clip's times and what the game must do.

- **One creature by several makers works when one person writes its controls first** (`longneck_pose.py`: names, signs, springs, places) and its Idle comes first: three makers' clips, no seam between them. Each has a module of his own and `PART=` loads it alone, so a half-written one stops nobody.
- **An Idle keeps its eyes on you, and the blow ends on its first frame, in the game too** (the user: "when they finish an attack they look to the right in a snap"): its look to one side was 40 degrees in 0.9 s, and the Idle under a
  blow ran on at a random point, so the blend out of it landed in the middle of that look. A look is slow, small and to both sides, after a second on the player; `blendOut` (EnemiesController) starts the Idle again as any one-shot is cut (InertialBlend.Watch's `under`), never worked out as it starts: a clip still loading has no length. A film stage has to do the same.
- **The plan's move may be replaced by the creature's own idea**: "lies stunned" became "stuck by its pick", the same 1.6 s to shoot it in, and the dive, the stun, the take off and a second death all came out of it.
- **A point that must stay is PINNED** (`pin`: the whole body is carried so that the beak's point is where it is told): every other control then only swings the body about it. The same for a muzzle on the floor (`held`, `stuck`).
- **A long neck strikes as a felled tree**: the chest first, each joint dragged behind the one under it and then thrown, the head last; its way up is a chain lifted, never the way down backwards. What sells it is the wind-up's height (17 studs), the hind feet thrown off the floor by it, the tail cracking up, and the head STUCK after.
- **A body that turns under itself needs its feet's own turn** (`spin` and `fls`, `frs` ...: held while a foot is down, moved while it is up).
- **A heavy thing carried moves its carrier**: the rock swings the body round, a foot is flung out to catch it; once it is gone the empty neck whips on through and nearly takes it off its feet.
- **A long body comes out of the floor a part at a time** ("a snake?", then a jaw hooked on the edge, an arm slammed down, the other, the barrel, the rump) and the shake runs down its whole length once.
- **A dead body's rest is read bone by bone**: each bone's lowest point on the last frame (0 to 1 px for what lies). The first take's wing hung 12 px up with nothing under it and looked right on its own sheet.
- **A flier's dive pitch belongs to the clip when the body is level at rest**: `mummyMoves.Tilt`'s dive is for an upright body (90 more).
- `Body` keeps the built model between runs (35 s to under 1): its stamp must leave out the clip modules, or every save builds it again.

## 77. The crystal T-Rex: a club on the floor, a turn written in the world, and a blow that runs through him (2026-12-24, filmed in ror, "good" but for two notes, fixed; nothing uploaded)

`Assets/models/Bosses/TRex/story/moves/` (that folder's STATUS.md has the clips, their beats and the commands). Section 16's leg solver and curves, with what these five needed on top:

- **A clip that turns is written in the world, his turn part of the pose** (`c["yaw"]`): the feet are places on the floor, the club a direction round him, and the turn is taken out at the end for the game to give Root. **The springs then act in the
  world too**, on the turn itself (`springs`: a rotation error, never a vector from the first pose, which wraps past half a turn), so his own turning drags the loose parts with nothing authored.
- **The legs are still solved in HIS frame** (`_matrices`): `solve_leg` leans the knee out along the world's left and right, so past 90 degrees of turn it flipped the knee 1.8 units in one frame.
- **A foot that goes round a turning body stands at most 60 degrees off the way he faces**, is carried out round him and low: lifted high under a crouch it hits the knee's limit and the knee jumps.
- **A thing that lies on the floor is a goal, not a rule** (`tail_rules`): each frame's tail is the least-squares pose nearest the authored one with the club where it is asked, started from the last frame's. Three things it needed: across held
  firmly and IN AND OUT LOOSELY (pushed shorter than it hangs, a chain buckles to one side or the other in a frame); each bone's roll inside the solve (a lopsided club rolled after it went 0.7 into the floor); leaving the floor by handing over the
  ANGLES, not by letting the goal's weight go (that jumped 2.4 units).
- **A slam's fall takes about 0.22 s even for a tail 14 units long**: over 0.11 its last frame moved 11.7 units, over 0.23 the peak is 5. A swing that crosses the front at 3 units a frame shows five or six frames of its arc.
- **One blow, one wave**: the slam is felt by each part 0.04 s after the one before (hips, belly, chest, neck, head), each thrown up fast and let down slower; that reads as the cause of what flies off his back, with no effect drawn.
- **A tell is judged from in front**: the club raised over his back was hidden by his back's own crystals from where its target stands. Rump up, chest down, the tail straighter: it stands over all of him.
- **Aim is written in the world and the skull makes up the difference** (`aimed`): a stream sweeps at the pace written, whatever the body does under it.
- **What leaves a mouth starts in the throat, not at the snout** (the user: "the crystal goes out from his nose, not his mouth"): the start is read between the palate and the tongue, the way between the two rows of teeth, the gaps measured in the
  skull's and the jaw's own frames; and a head that sweeps carries its mouth off a straight shot, so it is aimed at where the teeth will be.
- **ror films a skinned mesh from matrices**: version 4.00 mesh with every bone bound at the model's origin (`rig.py`), so `Bone.Transform` is the bone's matrix; the MeshPart needs `HasSkinnedMesh = true` in the file or it is drawn stiff. A 4 s clip at 60 fps
  takes about 3 s.
- **The second round (entrance, ambush, staggers, pull, bare heart, turns; filmed, not judged yet)**, what it taught:
  - **Down must change the outline.** A stagger that only bent him lower read as a duck: the fall was made of three different ways to lie (face down with the rump up, belly flat with the legs splayed, over on one side), each from what the blow took away, the jaw shut under his own
    weight. The ribs lie ON the floor by rule (`body_rule`), the claws clear it by swinging forward (`arm_rule`).
  - **A body going head first into a hole has its legs solved in its own tipped frame** (`c["tip"]`), or the knees swing round to point at the ground; its feet let go before the hips pass over them. **The last thing under is the best picture** (the club, like a whale's tail).
  - **What is meant to be under the floor says so** (`c["sunk"]`, and `deep` for a tail still being pulled out): the floor's rules let go by that much and come back over 0.3 s. Switched on in a frame they threw the tail 7 units.
  - **A heartbeat is a kick with a delay a part** (`heart.kick`, `beat`: chest, neck, jaw, claws, tail), so one function gives the idle's pulse, the pull's four and the entrance's, each at its own strength.
  - **Read the plan again as the work starts, not only where it was read before**: "The scenes" had been added to PlanMissions.md the same day, and the first entrance was made without it.
  - **A death is told in parts that let go one after another** (`death.out`: tail, legs, chest, neck, head), with one thing left alight to look at. The trunk is one piece only from the moment it falls, in the shape it is bent in then (snapped to its rest shape it jumped 1.6 units),
    and whatever would touch the floor first lets go first.
  - **A clip the user passed is kept as numbers** (`moves/liked/`): run again after the kit had changed, two of them had moved by up to 1.6 units, found only by comparing with the baked file (`check_bake.py`). Compare before every new bake.

### Into the game (2026-12-24; read back exactly, seen in Studio in Edit, not playtested)
- **One tool, for him or for a scene**: `Assets/models/Bosses/TRex/story/game/clips.py <folder of .npz bone frames> <set> --go --place=game` bakes, exports, uploads, fetches what Roblox made of each FBX, holds every bone of 60 keyframes against the frames (all 26: 0.0000 studs off) and places them. A clip made again takes its line out of `game/ids.json` first.
- **One Animator moves several skinned meshes**: the bones hang under `Bone` alone, every other mesh is skinned to the same names and tied to it by a WeldConstraint `SkinJoint` (as the old Neon was). It works with every part anchored (`Active` reads false), and on a body whose whole travel is in its Hips, 430 studs off. A scene's rig can hold its bones in a Part nobody sees.
- What rides him by its size (the heart beats) is never skinned: a loose part put on the bone each frame, its pivot the point it beats about.
- An imported clip says Loop = true and priority Action: set both on the track.
- **His Death does not end where his Rebuild begins** (0.31 studs lower, the left forearm turned): a prop swapped for him is made in both poses (`WreckFallen`, `WreckHeap`) and changed while nobody sees it.

## 78. Six boss scenes filmed offline on the real map: a stage, a brief, one maker a scene (the T-Rex's story, 2026-12-24, not judged)

`Assets/cinematics/trex_story/` (its README is the manual, the user's likes for scenes in one list, and each scene's beats).

- **A scene file is data**: his clip's frames, meshes shown and when, props on their own ways, lamps, light over the tutorial's Dusk, the game's own effects by name, and the lens as keys it PASSES (the game's `cameraPath`, ported). A rough film takes seconds, so each scene had 6 to 10 rounds.
- **One lens a scene, no cuts, held in all six**: what a cut would have hidden is hidden by a crystal passing, a flash or the dark.
- **The light belongs to the story**: the heart's own lamp lights the death and goes out as it stops; the hollow under the sand is only lit by what glows. Lamps near white and weak: a green lamp turned his bone to lime.
- **The scenes answer each other**: the tutorial's skull, its print in the sand, the same skull lighting up, the chip that turns green, the crystal in his teeth, and the same framing as the eye goes out.
- **What the review caught by looking at 20 to 28 frames of each**: a crystal standing in an open mouth (it must be bitten), a head out of the picture as the roar starts, loose bones lying before the eye in the last shot, a crater hiding the feet, a "fin" too low to read, the snout cut by the bar.

### Round 2: what the user sent back, and why (2026-12-24)

- **A boss's entrance comes AT the player.** Seen from the side and afar, the final form was "a little underwhelming" beside today's normal one. Filming both on one stage showed why: feet by the lens, the face, a stare that finds you, then the roar. Film the one they like through the same stage before remaking the one they do not.
- **Hold his name for about 2.5 s** (`Scene.named`), on a picture where he is seen three-quarter on, his light back on him.
- **What shows of a thing under the ground is a piece of ITS OWN body** (his broken tail), never a stand-in, and where it goes needs a reason the picture shows (the pods landing), or it reads as bumping into things.
- **A long body goes into a hole by being threaded, never dragged**: every joint over the same arc, legs tucked in before the hips are over the edge, the tail last. Feet left up in the air read as a swimmer's; pieces sliding in one by one read as goofy.
- **A colour never snaps**: it runs, pixel by pixel, from what causes it (his bite, his heart), and the glow's tint goes with it, or the last step is still a snap.

### Round 3 (2026-12-24)

- **A big roar is five things, and leaving one out is felt**: a coil (about a second, low, the trunk pitched down), a throw of a few hundredths, the pose (trunk nearly LEVEL, the neck reaching up, the skull at the sky, jaws at their widest), a hard end (bitten shut and whipped down), and a break (1.7 s held low, breathing) before he stands. A roar with the trunk upright and the skull looking ahead reads as standing up. When the user prefers a clip, print both clips' angles bone by bone over time: the difference was in the numbers at once.
- **A break needs its own motion**: two great breaths, the skull looking from one to another, smoke from the nose; then up in parts, hips first and skull last, with one foot brought in, never one blend of the whole pose.
- **A powerful thing's death is a payoff**: strain that grows (each ray knocks him the other way), all of it drawn IN, a breath of dark, the burst, slow time to look at it, and something better than before left behind (the day, a word). The quiet end only works after that.
- **A heap of bones is checked bone against bone.** Falling each by itself on the floor, they settle INTO each other, and the skull through its own jaw is what the eye finds first (sent back). A skull and its jaw fall as one body; the rest are thrown until none lies in another (`story/moves/lay.py`, `overlap.py`).
- **An opening ends on what truly comes next** in the game, never on a threat that is 20 waves away.
- **Threading a body along a way** (serpent.py): the way must never double back on itself, or every bone flips as it passes that place (it looked like "snaps" in the tail). Assert it, and give a body going straight down a fixed side (`keep`).

## 79. The Queen sheds her shell: six scenes in the real cave, by six makers (2026-12-24, filmed in ror, not judged by the user)

`Assets/cinematics/queen_story/` (README: the manual, the beats, what is left before the game); her clips' kit `Assets/models/Bosses/Spider/story/moves/kit.py` (the game's own clip system, `spider_clips.py`, brought into plain python: a new clip is written, measured and seen in seconds).

- **An empty shell is the model itself, cut** (`moves/shell.py`): her mesh split by a zigzag beside her spikes, each side given a lining turned inward and a broken edge, its swing blended from none at a hinge along her belly to all of it at the back, over four stations, so a crack can RUN down her and then gape. Her light goes out as twelve pictures ordered by where each pixel is on her, tail to eyes.
- **Scenes that hand over share numbers, written before anybody starts**: one pose (`dead_hang`), one place, one lens for the last and first frame. Joined, no cut is seen; what showed was only what one side ADDED on its first frames (silk across the crack). Film the join and look at it at 20 frames a second.
- **The stage first, whole, by one hand** (cave, both Queens, shell, silk, holes, pods, her young, light), tested, and a brief with the user's corrections; then one maker a scene. Every scene still came back once or twice. What the review found, again and again: the lens too far (she must take 75 to 95% of the height; a house seems a toy beside a pod nearer the lens), her red lamp painting bone pink and stone magenta
  (a red light reaches only what is right by its source; a near-white key for the bone, cold for the rest), the kit's silk bursts reading as lightning up close (a quarter of them), a white square where a spark's core is seen from 5 studs, green dust off moss (`floorColor`).
- **What made the best moments**: a thing that waits (the blade tapping the skull before it goes through it; the eye alone in the dark for 0.3 s before the light finds the face); the last light being her eyes, on us; a fall followed by her own light on the walls until it is a point, and a count of two before it comes on again far below.
- **A call needs a messenger**: the light her taps send runs down a thread to the floor, and there the first wave climbs out. The bone shaken off the shell does the same. The lens follows the messenger, so one unbroken move crosses the whole cave and what comes is caused by what was seen.

### Round 3: what the user sent back, and why (2026-12-24, sent, not judged)

- **"She seems flying": a creature needs its ground, and it must be in the map.** Her silk was thin lines strung for the film. The cave got her webs first (Maps.md 21), then she could stand: `WEB.frame` for her root, `WEB.snap` for each blade, and the silk bending and ringing under her (18 to 26 bones on one mesh). A film's set is made before the film.
- **"Appears in a snap, moving its entire body": no body is shown as one piece sliding.** One leg lifts, reaches, tests, takes hold; only then does the body come after it, in a haul. The glimpse in a flash of light became an outline climbing for eight seconds, and it is stronger and still not too revealing: never lit whole.
- **"It goes through a lot of things": measured, not looked for.** `Scene.through()` asks every 0.1 s which of her skin is in rock, in the floor, in the scene's blocks or in another body, by bone and depth. Last round's fall had her legs 3.5 studs in the walls for seconds and nobody had said so. It compares boxes: pieces that fly (a shell's bits) are asked on their real meshes.
- **One light picture for all scenes of one place**: rock near black, one soft deep glow behind the web, the boss's own colour the only warm thing. An evenly lit cave was what made round 2 look flat beside the T-Rex's. No lamp's edge on a rock (it reads as a torch).
- **A dead pose must read as an outline, and lie.** A spider on its back, eight legs closed over it like a hand, blades in, its face clear: found in stills and in black first, its lowest skin measured to 0.02 off the floor. The tangle before it hovered (sent back by me; the T-Rex's was sent back by the user for the same).
- **A screech seen from the front is not a starfish**: one foreleg high and the other low, the body thrown forward at the lens, dragged back between the swells, the ribs open with fire between them. The game's square roar rings near a face read as a picture frame: one thin red ring behind her at each break of the voice (`Scene.ring`).

### Round 4: jumps, a leg that spun, eyes and rays (2026-12-24, sent, not judged)

The user: "she didn't take impulse", "like she is floating towards the web", "a strange twist", "goes through her head", "from the top left instead of the whole" (`Assets/cinematics/queen_story/ROUND4.md`).

- **"No impulse" and "floating" are numbers** (`leap_speeds` in `Spider/story/moves/kit.py`). No impulse: a push of 0.10 s over 2.5 studs, right after being drawn BACK. Floating: left at 69 studs a second, slowed to 16 in the air, then snapped to 51 at the web.
  What is right for a body 22 studs long: two sinkings (0.5 to 0.8 s), a tenth of a second of nothing, a push of 0.27 s over 9 studs with the pushing feet nailed and the speed only climbing, the flight begun at exactly that speed, one fall and nothing else in the air, an arrival at speed that the ground or the web takes.
  Jumping spiders do it so (filmed at 5000 frames a second, PMC11883279): the front pairs come off and are held up first, the tail goes down, the fourth legs leave before the third.
- **A push is seen from the side.** Straight from the front it cannot be: the lens swings 30 to 45 degrees off her line for the coil, then goes with the flight.
- **A leg that twists is a knee going round its own leg** (`twist`, the same file): 48 degrees in one frame as it folded. Nothing else measured had shown it (its point and its hip moved smoothly).
- **A roar is one held pose**: thrown once, planted; what moves is the head, the jaws, the ribs, the light. Going at the lens and back between swells read as wrong.
- **A light belongs to what gives it.** An eye's glint stands before the skull, toward the lens, no wider than the head; a line across the picture is cut by the head and "goes through" it. Rays leave an opening from its middle line along its whole length; one whose foot is hidden is a line from nowhere.
- **Nothing leaves on camera but into something**: over the roof's edge she was still in the picture as she was taken away. A dark mouth hides a body, and gives the last picture for nothing: her eyes in it.
- **What lies on the floor moves only when something seen touches it.** A touch as light as a feather has no blow's ring under it.

### Round 5: a roar out of the mouth, light that never snaps, two things at one time (2026-12-24, passed: "Good")

**A scream is ONE** (the user, once it had sound: three swells "overworked and not something that she would do"). Hit at full at once, held as long as the creature's own recorded cry lasts (lay the cry's loudness beside `_push` first), ebbing, one slow sweep of the head, the lens drifting without a step; what flies goes on for as long as she has breath. Not a throw, a rest and a bigger throw.

**What falls, falls straight**: 13 degrees of turn in a quarter-second fall, and a body turning on over feet already planted, read as a slide. A sweep or a lean is finished before the fall begins, the lens does not swing in it, and after a blow the body holds and only the head looks round.


The user: "she just slides", "take out her pose in the webs", "I can see clearly how she rotates super fast", "one thing at a time when it should be the two things at the same time" (`Assets/cinematics/queen_story/ROUND5.md`; the roar and the eyes' star: VFX.md 132).

- **A body goes nowhere its legs do not take it.** Her last way up was body and eight blades rising 17 studs as one piece, 39 studs a second, no leg changing its length. Measured now: a planted blade's slip (0.00) and the frames in which the body moves while no leg folds or opens (0).
- **What comes down on its legs comes down WHILE they are planted.** All eight stood with the body 13 studs up, and then it sank. Now each blade that lands takes weight and lets her a step lower: 19.7 up at the first, 8.5 at the seventh, and the last blade and the belly are one blow.
- **No display on the way to something**: she opened her legs at us on the web before jumping. A stop, a lifted head, an eye that catches, and into the coil.
- **A turn that must not be seen is made with the place out of the frame**, never in the dark: the lens goes away with a cause (the tremor of the last blade let go) and comes back when she is turned. Dark is a setting on a player's screen. Film that part once with the light forced up.
- **A thing that falls is one rigid body to the end** (`Piece` in `Spider/story/moves/m2_entrance.py`): its turning changes at a knock and nowhere else, and it lies on its broad side. A fall blended into a chosen pose stood on its edge and then snapped flat.
- **One thing exists once**: the red Queen wears half of her old skull, so the shell has only the other half (`Torn`, story/moves/shell.py, cut on the same two planes). With both whole it read as a second spider.

### Her own fight: EggBurst, the Haul, an Idle (2026-12-24, filmed in ror on her fight's stage, not judged by the user, not uploaded)

`Assets/models/Bosses/Spider/story/moves/fight_haul.py` (its header has the commands; beats in `story/fight/clips.json`; films `story/preview/fight/clip_*.mp4`).

- **A pull is read off the threads**: judged with plain rods for threads and webs from the first look (`Threads` there), from a player's eye. Each runs web, blade, jaws, always both lengths: a blade goes out for a new grip along a thread that stays taut, and nothing changes hands.
- **Before weight is thrown back it is lost forward for 0.15 s** (the webs win); the second heave is bigger because it tears the pair of legs behind her blades off the floor, not because it is faster.
- **An `out` ease starts at full speed**: thrown weight jumped 58 studs a second in one frame. `throw` (`1 - (1 - u^1.7)^3`) takes three or four frames to get going: 14.
- **A move that ends in another's wind-up runs on into it** (the Haul has ScytheCross in it from its 0.65 s): no clip started in its middle, no return to standing between the heave and the blow.
- **A kick has a side**: each egg throws her away from itself, abdomen, thorax, head 0.04 s apart, and the feet under it leave the floor. That is why each cluster has a clip of its own.
- **The clip that hands over gives a function, not a pose** (`burst_end(t)`, t past the end): the next one blends out of it and has its place and its speed (0.0 apart, the same speed either side).
- **Under the leg IK an Idle is only its body**: the bone Queen's leg taps never show in the game, and what is left moves 0.4 studs a second. `RedIdle`: 2.4, and 1.4 lower.

### Her swing on one thread: ThreadUp, SwingPass, SwingApex, SwingFall, Dazed, GetUp (2026-12-24, filmed in ror without effects, not judged by the user, not uploaded)

`Assets/models/Bosses/Spider/story/moves/fight_swing.py` (`write`, `check`, `seams`, `look`, `beats`); `story/work/swing/`: `show.py test` (every handover and top, Root by BossesCore's own functions), `film.py` (`LENS=with|player|lane|near:<degrees>`), `curves.py` (speeds as a picture).

- **Clips that follow each other round and round are ONE motion cut up**: tracks that repeat every pass and change of thread, sampled once round. Each seam then has one pose and one speed with nothing blended. What enters it blends into the motion read at negative time.
- **The legs are springs in her body's frame, run round until they repeat**: pushed by what her body feels (gravity less her own carrying) and by the air. That gives the streaming, the catching up and the weightless float; only where each leg wants to be is keyed.
- **The body hangs by a rule, not by keys**: posed first, then moved so that the tail's tip is on the thread's line. The game keeps Root square to the thread, so that line is Root's own up axis.
- **What cuts the floor is authored in the world** (a depth, and how far ahead of Root), then taken into her frame; first ask how far the hip can reach at each share. **The blades are not where Root is**: up to 16.6 studs ahead, so the blows are timed by the tips.
- **A swing's pitch is one number whatever the lane's length**: a true pendulum pitches a 50 stud lane 68 degrees, and the same clip put its blades 4.3 studs under the floor.
- **No foot is asked nearer its hip than the leg folds, nor further than it opens** (`within`, eased over 1.5 studs): past either end the solver clamps, and the knee jumped at up to 530 studs a second in one frame.
- **Down is legs gone over**: each leg turned about the line from its hip to its tip until its knee is on the floor (`gone_over`). With only the belly down and the feet wide, she still read as a spider standing low.
- **Round 2 of the fall (main: "too small": 0.32 s from low on the way down).** The thread gives on the way UP, so she is thrown. The throw is her body's own middle, measured (it had 0.75 of Root's speed, still being whipped round), on one pull worked out from where it must lie at the crash: 0.68 s, 156 studs a second a second. Checked so, nothing floats.
  She tumbles by what is inside her (the abdomen that was pulled drops first, and that brings the nose over), lands on one shoulder, and that shoulder is why the skid turns her. **On her side she lies on her hips' roots**: the floor's rule must know them (they went 2.8 under).
- **Still from 25 studs is still**: breath and a trembling leg were not seen. One leg drawn up, pushed on and slipping, and the head lifted and dropped are; her body never moves.
- **Round 3 (the user: "she stops for a lot of time on the air"): a pendulum has no pause.** It is slow (under a quarter of its top speed) for about 0.25 s, at rest for one instant; ours stood 1.2 s, because the change of thread was a clip BETWEEN two passes. Now a pass ends where the next begins, and the turn is laid OVER the top, from share 0.775 of one to 0.225 of the next.
  **A window over motions of different lengths is a share, not seconds**, and its clip runs on a clock with each motion's own pace at its ends (`turn_clock`): one clip then meets a pass of any length in pose and speed. The twist is all in Root and the clip only her answer, in two sizes a side.
  A body still keeps moving where its path stands still: 19 studs a second at the least, from the whip nose up to nose down. **Draw the speeds as curves**: the last corner (a blade torn out of the floor) was plain there and in no film.
- **A passed clip that leaves a remade one**: the old motion's controls are kept as numbers (`fight_takes/swing_round1.npz`) and the new one passes through them at that share, so the passed clip moved 0.0.
- `twist` says 180 degrees in one frame of a leg folded shut, as its knee crosses the line it is measured from: look at the sharpest change of speed beside it.

## 80. A body swapped for another in the middle of its clip (the tutorial's beam breaking the T-Rex, 2026-12-24, filmed in ror, not playtested)

`TutorialController/Wreck`; offline `Assets/cinematics/wreck/cannon.sh` and `skull.sh` (before and after in `Assets/models/Bosses/TRex/story/preview/game/tutorial_scene*`).

- **Two rigs on one skeleton trade places in one frame**: the new one waits parented and far away with its clip loaded, takes every bone's `Transform` off the old one, and the clip starts under an `inertialBlend` from that pose. Its Root goes through each rig's OWN rest and box
  (`GetExtentsSize`): the wreck's box is not the whole one's.
- **The client's own flash is the moment, the server's kill only lets him fall**: the kill comes a ping later, when the white is half gone. Until it does the new body's clip runs at 0.12 of its speed, which reads as the blow holding him (filmed at 0.45 s late).
- **The Death's last frame is not the Rebuild's first** (0.31 studs, one forearm): the heap that takes the body's place is the Death's (`WreckFallen`), changed for the Rebuild's while nobody looks. The whole T-Rex's heap popped there (frame to frame difference 8, against 1.2 round it), the wreck's does not.
- **Pieces off a blow under a white screen go UP** (28 to 58 studs a second): thrown flat they were down before the white let go of the picture. None at the lens: a bone there is a wall of a few pixels.

## 81. A film taken into the game as it is, and what the first look beside it showed (the T-Rex's scenes, 2026-12-24, filmed in ror through the game's own module, not playtested)

How it is built: Architecture.md, "The missions' story scenes". The lens came out exact (0.000 studs off) because the film had been made on the game's own camera path; everything else was found by laying both frames at the same second on one sheet:

- **A white flash lies under the letterbox**, or the bars go grey on every blow.
- **Particles take the low sun with no shadow on them**: sand thrown at dusk came out orange. It takes none of the place's light and the floor's colour in shade.
- **A burst's sparks hang in the air for a second, and a lens that goes in through them meets one**: a square of light covered his face for half a second. They are swept as his heart knocks, a beat that hides it. What a breath pulls in is never pulled past the lens.
- **Studs run along a mesh's own axes**: a print that lies at 40 degrees is written in its own frame and turned as it is placed.
- **What a lamp's shadows need still casts one**: with his heart's shadow off, the lamp beside it burnt his leg white.
- **A long clip's travel is in the bones, the rig stands where the scene ENDS**: then handing him to his Idle is a clip swapped for another in place, under the last black.


## 82. A boxer as an R6 body moves, in code (the HUSS emote, 2026-12-25, nine takes, the ninth filmed in ree / ror, not judged yet)

Five takes were sent back. The first four were a real boxer's poses put on an R6 body: upright, feet together, both arms bunched at
the chin like two boxes. The user: "I don't like the huss animations. Research the references" (`Assets/animations/R6Reference`). What the drawings
say of a punch, `Assets/cinematics/emotes_new/src/.../Dances.luau`:

- **Draw it beside the reference before filming**: `Assets/cinematics/emotes_new/r6/draw.py <Dance> out.png [from to count]` runs the dance in lune and
  draws it with the references' own drawer, from the side and from behind. Four takes looked at only in films hid that the silhouette was one block.
- **The torso does it**: leaning 23 at rest, 28 to 42 in a punch; turned 44 one way and 48 the other; dropped 0.45 to 1.3 studs.
- **A leg does not belong to its hip** (the user, of the sixth take, which aimed each leg from its foot at the hip and dragged the foot after it: "you're forcing too much for the leg to stay on the hip when in
  the r6 references they don't"). Read off every clip of `ref.json`, each leg's top against its joint: ahead of it nearly always (0.4 to 1.3 studs, the trailing leg's too), up into the body by as much as
  1.4 as it passes under, pulled 0.3 to 0.8 OUT as it trails; 1.0 to 1.5 off in all, at some moment of every clip but the Idle. **And the two are never alike**: one stands whole and near upright (-15 to 15 degrees)
  before the chest, which is the knee, the other lies 50 to 80 back. Two legs opened alike from the hips are a pair of compasses. So a leg is written by itself, its sole's place and its own tip
  (`FEET`, a stance's `Legs`, laid by `stand`), the body goes over it, and where its top ends up is only READ: `r6/beside.py Huss out.png <t> ...` draws ours under the references with both legs' numbers.
- **Its legs never rest either**: every punch comes out of the floor, the back foot gathered in under the chest on the left's and shot out behind on the right's; in the flurry, a run on the spot.
- **An arm out leaves its shoulder too**, 0.35 ahead (theirs 0.4 to 0.5).
- **The hand that is not out is drawn straight back along its own line, a stud past the ribs**, its elbow behind the back. That is the silhouette (one fist ahead, one elbow behind), and why it reads as a
  straight: the two arms are pistons, never swings. At rest the back hand is NOT drawn back, or he carries a tube on his shoulder.
- **The two sides are two punches**: the left a quick jab, the right with the whole back leg in it, one low at the body.
- **A punch is three frames** (the user, of the seventh take: "The punches go too slow, look correctly how to animate punches"). Stepped through frame by frame, R6 fighters' own (YouTube `S47-9wwNA8E` and
  `2FwaIG87LYo` at 60 a second, `F0-B9sJYBcY`, `2XNwnPyd110` at 30): **the blow 2 to 4 frames (0.03 to 0.07 s), the chest going round over 100 degrees in them; before it a wind-up the opposite way, 6 to 10
  frames, slowing to a stop; after it the pose stays out and goes on a little the same way, ever slower, 0.1 to 0.3 s; then 6 frames home.** Ours went out and came back on one even curve, 9 to 11 frames each way:
  smooth, and no blow in it. Faster playing would not have mended that; the shares of the time did. As built: `STRIKE` 0.058, a wind-up key that is come to rest in (`Still`), the out pose, and the
  same pose `carried` on (chest 4 degrees further in, 9 further round, the arms still pointing where they did). In a combination the carrying on IS the next one's wind-up.
- **That tutorial's list of a weak pose**: limbs and torso not all the way out, torso not turned enough to the punch, the other hand unclear, the head looking down. A strong one: the arm's reach is clear, the
  torso turned all the way for it, the other hand balances it, the head faces ahead.
- **Read it before filming**: `r6/speed.py Huss 0 7` prints each blow's frames and studs a frame (2 to 2.7 here; section 3's band is 1.8 to 2.6, over 3 a jump cut). The `REPORT` of `film.sh` calls every such blow a
  POP: that is what it is; between blows nothing may be.
- Spaced 0.2 to 0.24 s in a burst, 0.12 in the flurry (ten of them), feet landing with the fist (0.09 s).
- **A punch lands at head height** (the user, of the eighth take: "They go down instead of head height or close to it"). A chest leaning into it takes its forward shoulder down with it: every fist landed 1.4 to 2.4 studs
  over the floor, his own head at 3.7. An arm is written as whoever faces it sees it, off its shoulder, over level, inward, and laid on the chest by the chest's whole turn (`aimed`), so the body can lean as it
  likes; the arm's root comes up to the chin (0.85 to 1 stud, as the references' limbs leave their joints) and it points 14 over level: fists at 3.4 to 4 now, nearly level. Tipping it up from a low
  shoulder instead (30 degrees) got the height and read as an uppercut; standing the chest up got it and lost the body. `r6/speed.py` prints each fist's height and the head's.
- **An ending is part of the move, and is looked at** (the user, of the ninth take: "The arms go like crazy when the animation finishes"). Two faults, in every dance's: its clock ran on while the body was being given back, so the next
  punch was thrown out of a body half way home; and chest and legs went first while an arm waited to be near its rest, so arms aimed off a turned chest swung round on one that had turned back. Now a dance let go of slows to a stop
  in 0.07 s, **every slide and turn of it goes home by its own number** (`Moves.Danced`'s `left`: an arm comes down before the body; the shortest turn took it round behind), kept out of the floor, and the body's own comes in
  under all of it at once (`stepShares`), 0.33 s in all. In the game for 67, Gangnam Style and the Dab too. **Measured**: `Assets/cinematics/emotes_new/r6/ends.sh` lets every emote go at several moments and prints what each part turns over the straight way back
  (HUSS's arms 370 degrees too much, COPY ME's 368, FLOSS's 137, Gangnam Style's 85; now under 40, but for a handstand caught in its flip). Run it after any new dance.
- **The same legs in the other three**: FLOSS's knee gives on the side the hips have swung off, AURA gathers over one leg and goes up off it with the other trailing, COPY ME throws in a lunge. Its poses stay the Decoy's.

## 83. A hand with fingers is acted too: the rock paper scissors, the V, the point (2026-12-28, liked: "I Like it a lot more")

The hands are Models.md 130's. What made the same arm motion satisfying:

- **The fingers have beats of their own, on the body's** (second, shape, rate, twist, bend, damping): clenched INTO each blow a few hundredths before it lands (rate 34), let `Loose` over it (rate 20). A fist held shut is a prop.
- **A sign is thrown**: wound the other way first (twist +0.4), then open past and home (rate 30 to 34, damping 0.5 to 0.55).
- **A sign is used**: scissors snip (shut at 44, open at 34, a tenth apart), an open hand ripples, the winner's rock comes down and the loser's scissors fold under it from where they stand.
- **Which way it is rolled is the lens's**: side on, no roll and a V is seen spread; before it, the palm to the lens (twist -1.55, the arm rolled whole).
- **For a photo work it out from the lens**: the hand leans TOWARD it and the fingers tip back upright. An arm raised past upright hides its own fingers behind the sleeve (the hug: 2.75 to 2.2).
- A fist is seen from its knuckles, never along the arm.


## 84. How an R15 body moves: Ballarc's clips and three free packs on our blocky body (2026-12-29, a study in renders; nothing of it in the game)

For the players' move to one blocky R15 body (`Assets/models/PlayerBody/README.md`). Fifty clips put on that body, drawn and measured: `Assets/animations/R15Reference/README.md` (its commands, licences, and the film
`preview/r15_references.mp4`). Ballarc's are its live player set; C is DevForum's "R15 Animation Pack", D Quaternius, E KayKit. **A clip made for a human is read for its timing and its knees, never copied whole**: D's chest turns
over 50 degrees each way, which a spine shares out and one block does not; E's arms stand off a big head.

| A run | Our test | Ballarc | C sprint | D jog | E run A |
| --- | --- | --- | --- | --- | --- |
| Seconds a cycle | 0.67 | 0.67 | 0.65 | 0.93 | 0.80 |
| Lean: hips, chest | 10, 14 to 18 | 26, 28 | 7 to 11, the same | 6, 37 to 51 | 11 to 17, 9 to 19 |
| Hips up and down | 0.30 | 0 | 0.15 | 0.53 | 0.40 |
| Hips turn, chest turn (each way) | 7, 19 together | 18, 26 AGAINST each other | 8, 18 together | 0, 59 | 0, 0 |
| Knee as the foot lands, most bent | 6, 135 | 68, 111 | 0, 136 | 7, 126 | 13, 137 |
| Toe up as the foot lands | 4 | -12 | 37 | 34 | 44 |
| Elbow | 46 to 98 | 39 to 99 | 28 to 107 | 79 to 104 | 60 to 81 |

- **Two kinds of run.** Ballarc's: low, deep in its lean, the knees never straight, the hips level, all of the life in hips and chest turning against each other. The others': upright, a straight leg reaching out heel first, the hips
  bobbing twice a cycle. Pick one and keep to it; half of each is neither.
- **The heel lands first** (toe 34 to 44 up) in every run whose front leg is straight. Ours put the foot down flat: the plainest thing it lacked.
- **Backwards and sideways are clips of their own on an R15 body**, not the forward walk turned or played in reverse: Ballarc's side runs lean 19 to 23 ahead with the chest rolled into the way they go, the legs passing each other
  with bent knees; its back run sits 13 BACK, takes half the stride and lifts its feet half as high.
- **A stand has bent knees**: 28 to 31 in both R15 idles (ours 10 and 19), elbows 25 to 33, a breath of 5 to 8 s with the chest nodding 5 to 7 degrees and the hips going 0.04 to 0.07. Ours (3 degrees, 0.03) reads stiff.
- **A landing**: deepest 0.08 s after the feet touch when it goes 0.6 studs down, 0.12 to 0.20 s when it goes 1; up again in 0.4 to 0.5 s; the chest is lowest after the hips (0.2 to 0.4 s). Ours went 1 stud down in 0.08: too fast.
- **In the air** one knee is up ahead and the other shin back, held, with the arms up; the fall is the same pose barely moving.
- **A two-handed blow**: the strike is 0.12 to 0.18 s of 1.1 to 2.5, wound up for 0.3 (0.6 a chop), and at least 0.65 s after it. The hips lead the chest by 0 to 0.1 s. The hips fall 0.6 to 0.8 or step 0.5 to 1.1 ahead. Our Double Axe's timing is
  inside all of that; its elbows are not (0 at moments, against 67 to 73 in E's two-handed stand).
- **How Ballarc plays them** (`MovementController`): one clip a direction, a diagonal is two at full weight at once, 0.3 s fades, each clip's speed the body's speed over the one it was made for (26 studs/s running, 14 walking), and the
  next clip taken up at the last one's time, so a change of direction keeps its step. Take that last one as a SHARE of the cycle: its `LIMIT` of 1.32 s belongs to no clip it plays (0.67 and 1 s).
- Its four dashes, `Revived` and `WeaponIdle` are R6 clips: nothing to learn there for elbows and knees.
- **We make no run, walk, idle or jump for the players** (the user, the same day): those come from each player's own animation pack, as on R6. Ours are only the moves that take the body over. This table is for those.

## 85. An R6 move in code carried to R15: the Stampede (2026-12-29, in renders beside today's; the user on round 3: "a pretty good animation", but less of a bull than R6; rounds 4 and 5, the bull back and on the seamless body: "I really like it"; not in the game)

`Assets/models/PlayerBody/r15/stampede.py`, today's side from the game's own `Motion` and `Stampede` run headless (`stampede_dump.luau`), the film `PlayerBody/preview/stampede_r6_r15.mp4`.

- **Kept as it is: the state.** The clock, the cycle, the springs, the paw, the cues. Only the pose is new, so in the game it is `poseLegs` and `poseBody` for another body, and every stamp still lands on its sound.
- **What R6 slid, a joint now bends.** The leg pushed up into the torso is the knee; the torso's one lean is shared, half the hips' and half the waist's (the waist a tenth of a step later); the arm's slide is the elbow.
- **R6's reach is not a leg's.** Its foot landed 1.6 ahead and left 2.1 behind by sliding off the hip; a leg of 1.75 studs under sinking hips has 0.8 and 1.3. Asked for more it locks straight, and snaps as it comes free.
- **A planted foot turns on its toe's edge, and that edge goes back at the floor's speed** (0.007 studs of slip a frame). The ankle is worked out from it, never keyed.
- **In the air the foot hangs off its shin** (a droop of 20 to 38 degrees), never keyed in the world: a world tilt meets the shin the wrong way round and flips.
- **The knee points ahead of the line from hip to ankle** (`cross(right, line)`), never at "ahead": with the foot up behind the hip that line IS ahead, and the knee turns over in a frame.
- **Hips that sink have a floor** (0.8 down here), and a foot never comes nearer its hip than a folded knee is thick (0.62).
- **Round 2, the user: the chest inside the hips, feet that "do something strange", the gun too far in the body.** All three were the pose; Roblox's own blocky R15 put in the same poses stood 0.20 in itself too (`inside.py`
  counts all of it; run it on every R15 move before it is shown):
  - **Hips and chest are never turned or rolled against each other** (ours were, 26 to 34 degrees). They go round as one, the arms and legs carry the opposition; only a forward lean is shared, 21 at most, and
    the chest is slid up until it rolls on its own front edge (`rig.seat_chest`; in the game the waist joint's position). Side on to a gun the lean is across that hinge, so the hips take all of it.
  - **An ankle only hinges.** A foot turned or rolled off its shin (17 degrees) puts its corners out of the boot. The knee's direction turns the foot, and feet stand under the hips (0.09 out, not 0.24), or the sole tilts.
  - **A gun is held off the chest, not into it because elbows can bend.** Found by search (`fit_gun.py`: out of chest and head, near today's grip, elbows 35 to 100, fists apart): the chest 68 off the aim, the grip where R6's is,
    the left hand 0.5 further back on the handguard. 2% of the gun is in the chest (R6 4%, the first take 18%).
- **Round 3, the user, frame by frame in Blender: "the leg snaps straight".** A knee went 65 to 6 degrees in one frame. The cause was inverse kinematics a frame at a time: a foot's point just past the leg's reach was
  chased, and a leg all but straight turns a hair of distance into 50 degrees of knee. `snaps.py` counts it (how much a joint's speed changes from one frame to the next, degrees); the fastest turn a frame, which the first two takes
  were checked by, says nothing of it. The bar is the user's own Ballarc run: 4 at the 95th percentile, 6 at most. Ours was 51, now under 10 in the charge and 12 where he lands.
  - **A leg's move is solved whole, never a frame at a time** (`rig.smooth_path`): the thigh, knee and ankle over the whole stride or paw at once, the foot held while it is on the floor, every change of a joint's speed costing. What
    comes out is three curves by phase, a set for each of five speeds: the game only plays them, no solver in the stride. The knee stays bent 16 at least.
  - **Moves are blended as joint angles**, never as foot points put through a solver after.
  - **The shake of a landing or a stamp is a change on top of the curves** (the solver's answer with it less its answer without), eased by a spring of its own, for a foot near the floor alone. A foot in the air goes with the hips.
  - **The module's own values step** (`air` 1 to 0.67 in the frame of a landing): stiff legs hid it. They are eased, about 3 frames (`eased`). Giving the joints weight instead (each frame held to its last speed) swings past straight: tried, worse.
- **Round 4, the user: "I don't think it gives much the vibes of 'bull' that gave me the r6 version".** Smooth and solid is not the character. `bull.py` measures it: what each part of both bodies ranges over in one stride (fists,
  feet, chest, head). Run it as the FIRST step of a port, before the joints are made good: the R15 had R6's timing and lean, and a runner's everything else.
  - **What had been lost**: the fists. R6's hang low and wide (1.7 to 2.3 high, 1.2 to 2.3 out) and swing from 1.5 behind to 1.8 ahead, as front legs; ours were bent 84 degrees at the chest, up to the chin (3.4), crossing it, never
    behind the body. **An elbow is not a reason to bend it**: bend it as much as the character's arm would (a runner 85, a bull's front leg 14 to 60, lifted on the way and straightened as it hammers down with the other side's foot).
  - Its weight: R6's chest rocks 0.82 from side to side and sinks 0.51 a step, ours 0.49 and 0.38. Now 0.86 and 0.62, the hips sat back over the legs, the chest hunched over them (most of the lean is the waist's) and the head low,
    so the horns lead.
  - Its legs: a knee that always folds reads as crouched and small. Flung long: the body rises between steps so the leg can straighten, the foot flat out behind and thrown flat ahead (3.27 from end to end, was 2.89, R6 4.09).
  - Standing: fists wide at the thighs, hunched deeper; in the paw all of its weight goes over the other leg, and the scrape is longer.
  - It is looked at in one picture: a stride of R6, the last take and this one, a row each, from the front quarter and from the side.
- **Round 5, the user: the boot's corner in the first second, and a seamless body.** The same moves on a skinned body (Models.md 145). The corner was the shin's block coming through the boot, not the pose. An ankle that turns about its middle
  shortens the leg's reach, so the stand's back knee bent 30 degrees more until the body stood 0.1 taller with the feet further apart: after a change of body, lay the joints beside the last take's.

## 86. A rifle held on the R15 body in third person (2026-12-29, in renders; not in the game)

`Assets/models/PlayerBody/r15/hold.py` (the measures and the search), `moves.RIFLE` (the numbers), `fit_gun.py` (the same on the Stampede's leaning chest), (its film's kit is now section 87's). The user: the hold is the weak part, "look in the web and make it better".

- **What shooting guides say** (ufpro.com/blog/shooting-stance-grip, artofmanliness.com "How to shoot a rifle", letsgoshooting.org's seven tips): the stock high on the chest near the neck, the rifle brought up to the eye and never the head down to the
  rifle, the head upright, both elbows down and close, the front hand about halfway along, the left foot a step ahead, the weight forward, the chest nearly square. None gives an angle in degrees.
- **What a blocky body can and cannot take of it**: a fist is a 1-stud block and the SCAR is 3.9 studs long with its grip 1.2 ahead of the butt, and an arm reaches 1.6. A square chest cannot get the left hand to the gun and puts the stock inside the
  chest. So the chest stays turned (66 degrees) and the rest is taken: **the stock on TOP of the right shoulder beside the cheek**, the sights 0.15 to 0.2 under the eyes, the head 4 degrees over, both elbows under the gun.
- **What was wrong before** (the hold carried over from R6's rigid arms): 14% of the gun in the chest and 12% in the head, the stock out through the back, the elbows out like wings, the fists over the gun, and 2% of it to be seen from the player's own
  camera. Now 0%, 0%, and 26 to 32%.
- **A hold is judged by what is SEEN of the gun** from the front, both sides and the player's camera, then by what is inside what. A search on those numbers finds a pose; the eye picks among six. What was not measured went wrong each time and was
  added: the magazine's tip out of the front fist (the fist covers it whole: this arm cannot reach past it), the grip out of the side of the right fist, the stock inside the right arm.
- **An arm that all but reaches snaps straight on every shot and step** (the front elbow went 47 to 16 degrees in two frames). `rig.arm(reach=1.47)`: the shoulder gives softly instead and the elbow stays at 51 to 53. A shot rocks the chest 0.25 of the
  kick, not 0.6: the shoulder was thrown back further than the gun.
- **The same numbers do not fit a chest that leans**: the Stampede has its own, found over its own frames.
- **The user: "Good, but it moves really strange"**: a pose found on a still says nothing of its motion. Section 87.
- Not done: the pistol, the heavy and the launcher holds.

## 87. How a held rifle moves: a layer over any run, made after people measured aiming on the move (2026-12-29, in renders; not in the game)

`PlayerBody/r15/gunlayer.py` (the layer), `carry.py` (the lowered pose), `motion.py` (its numbers beside theirs), `film_motion.sh` and `cut_motion.py`. The player's own pack plays the legs, so this is never a clip: it takes the hips and the legs of
whatever is playing and sets the chest, the head, the arms and the gun on them. Tried on Ballarc's run (ahead, left, right, back) and on a DevForum sprint.

**The people**: `Assets/animations/R15Reference/lafan.py` reads Ubisoft's LAFAN1 motion capture (github.com/ubisoft/ubisoft-laforge-animation-dataset; CC BY-NC-ND: measured only, never a clip of ours or a retarget) and finds where its five takes of aiming are up at the
eyes. In our studs, at a walk (2 to 2.7 a second) and fast (5 to 6): hips, chest, head and gun go up and down the SAME, 0.05 to 0.08 and 0.10 to 0.13; the chest swings 1 to 3 degrees off the aim (7 at most), the hips 4 to 10; the gun wanders 2 to 6 degrees; the
straighter knee is still bent 30 to 60; the hips go round with the chest. A marine firing at a range (Commons, public domain): between shots the rifle hardly leaves its place.
**Games** (devunallocated.com "Procedural Weapon Animations Condensed", mocaponline.com's third-person guide): a shouldered rifle turns about its STOCK, not its grip; recoil is a spring over the pose; a burst's first shot is sharp and the rest steadier; up from
lowered to aimed in 0.15 to 0.25 s, over 0.3 is sluggish; breathing fades out with speed; the split is at the spine.

What was strange, and what mends it:

| Strange | Now |
| --- | --- |
| Each shot threw the gun 0.33 back and 9 degrees up, eight times a second, about its grip, both arms with it | 0.12 back and 2.6 degrees about the butt, which stays in the shoulder; later shots 0.62 of the first; over that a slow lean into the burst (shoulders 3 degrees, hips 0.07) that lets go after it |
| The chest bounced 0.3 a step under a gun held level in the air | The waist takes up the hips' bounce on a spring, and chest, head and gun ride it as one: 0.06 to 0.10 |
| The gun was always up | Lowered across the chest when nothing is shot at (`moves.CARRY`), swinging with the run's own chest; up in a sixth of a second, down in a third |
| The hips were turned 41 degrees off the run | (then 12 lowered and 30 up, the waist the rest: seen from behind that wrung the body; now three quarters of the chest's turn, see the end); the legs run on as the pack plays them, hung from where the hip joints went |
| Nothing had weight | The gun comes after the chest on its own spring, in height and in turn |

- **The chest turns before the gun comes round** (`LATE`), and the grip bows out and down, or the gun goes through the chest and the chin on its way up. The front arm runs out half way: the gun is brought in softly (`within_reach`).
- **A run with level hips gets a small dip on each footfall** (`STEP_DIP`), told by how far its hips are turned; one that bounces has its own.
- From the player's own camera a lowered gun is behind the body (11 to 16% of it seen over a clip that raises and lowers it).

**The hands are the user's to place (2026-12-29).** `Assets/models/PlayerBody/hands/R15_hands.html` poses 8 weapons on the R15 body and plays the moves with them; `hands/README.md` has how the list they paste is read back (`learn.py`) and used. Learned making it: a posed gun gives way only by what a fist is further from its shoulder than in the pose itself (`within_reach`). With no give, a run and a shot pulled the front elbow straight (38 degrees in one frame); with a fixed limit, the gun left the place it was posed at.

**Third person holds a gun as the user's first person does (2026-12-29).** Not only where the hands are: both forearms run ahead under the gun, 12 degrees (right) and 25 (left) off it, level, their tops flat on its underside, only their ends at the grip and under the handguard, clear of the magazine. The arm coming in from the side with a corner up on the gun is what was sent back. **The front fist touches the gun, and the elbows point down and out, never in** (both sent back too). `PlayerBody/r15/like_first.py` does it for any gun with a first person hold.

**The body comes first, then the arms (2026-12-29; "from the back looks so goofy").** The search above was let turn the chest as far as the arms liked: 79 degrees, leaning 13, with the hips taking under half of it. The hands were right and the body was wrung. What others do, measured on our own body (`R15Reference/holds.py`, `drawn/holds/holds.png`):

| Hold | Hips turned | Chest turned | Chest leans | Front shoulder's joint moved |
| --- | --- | --- | --- | --- |
| People aiming (LAFAN1), standing | within 9 of the chest | 1 to 28 | 6 to 7 | |
| DevForum "R15 Gun Animations", rifle | 0 | 0 | 0 | 0.89 studs |
| The same, pistol | 0 | 0 | 0 | 0.51 |
| DevForum Tommy gun, idle | 0 | 23 | 8 | 0.29 |
| Ballarc's ShotgunIdle | 8 | 8 | 2 | 0.52 |
| KayKit, blocky, rifle aimed | 46 | 26 | 6 | 0 |
| Quaternius, pistol | 13 | 39 | 17 | 0 |

- **A Roblox hold reaches a gun by moving the front shoulder's joint across, not by turning the body** (`poses.SLIDE`: 0.8 left, 0.35 right). The joint stays inside the chest's block, or the sleeve floats beside it.
- **Hips and chest turn together** (`HIPS`, `PELVIS`), 50 degrees at most and as near square as the arms allow; upright (5 ahead), no tilt, head level; feet a shoulder apart, the left a little ahead, knees soft.
- **The lean goes the way the body aims, never the way the chest is turned** (`poses.chest_at`): leaned about its own turned axis, a runner tips to one side. Plain from behind, invisible from the right.
- **Both elbows hang below their shoulders**; the front arm may go straighter than the other (`REACH`: 1.54 against 1.47), or the hand slides back onto the magazine.
- **"Touches" is every point of the fist's top under the gun, on the drawn meshes, never the nearest corner of a box** (sent back with a picture: a gap under the handguard while the check said 0.07 in). A fist under a gun sinks 0.05 to 0.28 into it, and an arm that crosses a gun from the side ends PAST it (0.26 beyond the middle), or half the hand is in the air beside it. The magazine stays out of the fist, a foregrip goes whole inside it. `hands/contact.py` measures it standing and moving; `hands/tests/zoom.mjs` shows it as close as the user looks.
- **Of several fits, take the pair (aimed, lowered) whose elbows turn least a frame on the way between** (`like_first.jump`): the AK-47's right elbow went from 12 degrees a frame to 3.
- **Look from behind first, standing AND running** (`hands/tests/moving.mjs`): it is the view a player has of the others and of themselves, and every fault here was seen only there. `tests/sheet.mjs` has all weapons from six sides.

## 88. The giants of the pool: a body that does what its hands do, loose hands, recoil, a grab, a hand that dies (2026-12-29, 32 films in five rounds, all "GOOD"; in the game since 2026-12-31)

The Crystal, Molten and Shattered Giant's attacks, entrances and deaths (PlanDeep.md). Clips in `Assets/models/Bosses/{CoreGiant,MoltenGiant,ShatteredGiant}/moves/v6` and `v7`, the four makers' notes in
`Assets/effects/core/style/{moves,molten,scenes,shattered}/REPORT.md`, the user's words round by round in `style/BRIEF.md`. The Core waits for its paint.

### What was sent back, and the rule it left

| Said | The cause | The rule |
| --- | --- | --- |
| "too still when doing things with its hands", "He has no reaction" | loose hands on clips of their own, the body in its Idle | **The body does what the hands do**: he looks at the hand, winds up the other way, takes the shock as it lands, comes back. Hands that float are still HIS |
| "It doesn't have any type of recoil ... he doesn't seem affected by the incredible force he is taking out of its body" | one pose held while the ray burned | **A force that leaves him pushes him**: brace, shove, strain for as long as it lasts, give way as it stops |
| "Too much movement and it doesn't even read as recoil because he keeps going back and forward, up and down" | the next try: a kick, a return, three beats | **A push goes ONE way.** Set once, shoved back, slid slowly further, one fall forward: no turn back while it burns (`v7/work/oneway.py` counts them) |
| "I Think he leans too much and goes too much down" | every gesture at full size on every move | One idea a move, and small: half the lean and about a quarter of the sink were right. His head never leaves the picture |
| "He did the animation of 'taken the blow' even before the blow has reached" | the reaction began at the server's word, the light was still on its way | **The first frame that moves is the frame of contact**, or two after |
| "when the crystal breaks, he stays completely still" | the wait for that blow was a held pose | A wait is part of the clip: he strains on and looks at what is coming |
| "The hand goes inside the body" | the hand's place chosen without his stones | Measured with the real meshes, every frame: 0 where it is seen, 0.5 studs where a touch is meant to press. Fingers close ROUND a thing |
| "He goes like too still when the camera goes close to its face" | a held pose in the dark | A face in a close-up always moves (breath, jaw, a slow turn), and the eyes light ON a move of the head |
| "too slow, like he cannot even move ... It should charge the roar while pulling the arms up" | arms up, slam, a pause of 2 s, then the roar | The roar is charged by the move before it: 1.2 s from the raise to the open mouth |
| "it moves like too linearly", "the chest does a little pump in the middle that looks goofy", "'charge' is just the arms going up and down" | a charge made of several gestures | **A charge is one slow opening** that begins to shake and grows until everything snaps to the middle. The way into the pose is fast, goes past it and settles. The pump was a hand brushing his chest |
| "The movements of the hands should not be that slow" | his end, hands cupping the core slowly | Hands in a panic are fast. One is slapped on, then the other, each is forced off, beat by beat |
| "His hands slide in" | one even speed, fingers in one pose | **A grab**: thrown wide with the fingers spread, a stop, a whip in on a curve with the wrist first, fastest as it lands, the two hands a few frames apart, fingers shut one after another, a little past and back |
| "it looks like it went up and levitate, also it landed too robotic instead of 'losing control'" | claws 1 stud in the floor, then 1 over it, fingers arched to the end | The last part of this section |
| "It looks a little strange how the crystal slides into the hand because the hand couldn't reach it" | a thing taken from where the arm cannot go | The hand truly reaches: 0.1 studs between grip and thing from the grab to the throw, the body turning and leaning for it |
| "The snap from the 'drink' animation to the 'idle' is too sudden" | a big change of pose left to a blend | A way back that big is a move of its own (he lifts his mouth, straightens, sets his hands). Bar at a hand-over: 12 degrees or 2 studs a frame over what the clip does |

**Both ends of the scale were sent back in turn** (too still, then too much; frozen, then swinging). After a "too little", aim at half of what the first idea asks.

### How a body acts with loose hands (`shatteredBody`, `shatteredGestures`)

- A layer in code over whatever clip he is in, a part for each hand by the clip that hand is in. The big gestures are keyed; where he looks and leans is where the hand truly IS, so it holds for any target.
- **Every stone on a spring of its own** (`springStep`), the chest first and the far ones last; a blow's shock runs outward through him at 190 studs a second and fades with distance. He never moves as one block.
- The weak spot goes half as far as the rest and never over 4 studs off its place: a shot at it is tested where it hangs. Off in a scene, faded out in 0.35 s as he dies.

### Traps

- **Half of the slide was not the clip.** `GiantHands` blended a hand from wherever it was for up to 1.5 s, past the grab at 1.2: a new clip alone would have been smeared the same way. Before a clip is made again, find how long the way INTO it lasts. (Now 0.72 s at most into the Lock: up first, then over, turned last.)
- **A hand drawn away from where the server has it** cannot be shot. The rip's and the collapse's had to be patched on the server too (`ShatteredGiant/patches/3` and `4`); the Lock's way in is still about a second off, left so.
- **In a scene the fight's angle must be let go of** (`giantEnding.Stage()`): his loose hands stood 30 degrees off the body in his end.
- **The wait before a blow and its effect are cleaned up together**: `deepSweep`'s Clear put out the ball in his chest too, and he froze in the dark. A clean-up puts out its own things only.

### A hand that dies on the floor (`ShatteredGiant/moves/v6/lasthand.py`, in film seconds)

- **Contact is solved from the meshes against the floor really under each claw**, never posed by eye, and a table of heights is printed from the FILM's record (`v6/work/heights_film.py`): each claw, each finger stone, palm, wrist. **Tips and palm at 0 were not enough**: with the knuckles up it still read as standing on its claws, which is the "levitates" again. Every finger stone but one bent finger's lies on the floor.
- **What it lies on must not leave**: two platforms under the palm and before the claws sank as it lay there. They break earlier, as his head lands (and the server moves whoever stands on them).
- The order that reads as losing control: the claws bite one by one (10.4 to 10.9) and stay where they bit; two heaves drag the palm up low, the first slips (no leap: nothing threw it); it holds itself up, trembling; the outer finger skids and the whole hand tips to ONE side, away from his head (12.3); half caught; the next goes, it rolls and slaps flat (12.8) with one bounce of 0.3; the rest give one after another; one twitch; still, and only then does his eye go out.
- **Fall sideways in the picture**, never away from the lens: the first try fell behind its own fingers, and the outline did not change.

### How to work

- **A rough before a final**: the new move alone, small, a few seconds, and the body cropped alone with no hands and no effects. "Would I know what his hands are doing from his body only?" Rounds 1 to 3 went to finals at once and cost the most.
- A fault the user names once is looked for in every other film of the family before the next showing.
- Numbers beside the frames: speed of each hand frame by frame (old in grey, new over it), turns back along the push, lean and sink in degrees and studs, depth of hand in body (`moves/inside.py`), the head in the picture (`checks/`), loudness each half second against the film before.

**The last giant (The Core, 2026-12-30, films not yet judged): a body whose core is its face looks at the PLAYER, not at the mark.** Turned to the place a blow lands, he stood edge-on for the whole hunt: whoever is hunted has left it. The drawn wheel turns after them (`overlay_core`, `shatteredBody.stepWheel`), his Root does not. And stones that hang after a burst go on tumbling and drifting: three seconds of them held still was a stopped film.

### Round 7 (2026-12-30): all 42 of the giants' films approved (the last three made again, `style/r6/BRIEF7.md`)

- **Law 6: no part of a body goes through another part of it, nor lies over its face from the lens.** Sent back: head halves that sank into the closing chest and climbed out through it (The Core's end), claws across a face (the
  Molten Giant's end). Measured on the film's record with the real triangles, against the depth of the rest pose: `style/r6/checks/others.py`. A body that builds itself: each stone round the others at its own height, the skull last, from above.
- **A lens that comes in on a face needs a face that does something**: a pushed-in, frozen face was sent back. One idea (the half skull grinds home, he finds us, a breath that is the wind-up of the roar), not a sway.
- **No cut where one move of the lens will do**, above all in the first seconds of an entrance.
- **A boss is filmed from low and close** ("too much sky in the shot ... make the camera be more down ... to magnify the size of the boss"): the eye 2 to 3 studs over the lava, 20 studs before his chest, his top at 2 to 8% down the open
  picture; lower alone, from the old distance, changed almost nothing. `style/r6/rise/face/low.py` works the aim out from where his highest stone is.

### Round 6 (2026-12-30): five laws for heavy things, from what the user said of The Core (33 films made again, `style/r6/BRIEF.md`; judged: Round 7 above)

The tumbling just above was the WRONG answer ("if something is moving and then loses connection then the force should go on in the direction that was going because there is no force to stop it"). What replaced it:

1. **Nothing loses its force by itself.** One push, then gravity alone, one number for a whole scene, and it lands with that speed. A blast that wants to be looked at slows TIME for all of it (full speed for the first 0.17 s, then 0.42 for 0.3 s, back over 0.9 s); under about 0.4 it reads as hanging again. A cut-off hand falls out of the very move it was in.
2. **Falls are simulated, not keyed**: small rigid solvers on the real meshes, lava as a thick liquid, baked into the clip (`ShatteredGiant/moves/v9`). A stone that lands on another tips off at once or stays: nothing perches, waits, then goes.
3. **No even speed on a straight line** (`GiantHands`): wind-up the other way, a curve, own fastest moment, claws first, the two hands some frames apart, past the place and back. A dive went from 0.96 to 1.00 straight to 0.60 to 0.73.
4. **A drawn hand that winds up longer outlives its hitbox** (0.23 to 0.5 s): the server's hand has to leave with it (`patches/7-hitbox-leaves-with-the-hand.patch`, goes in TOGETHER with the new hands).
5. **A scene opens from the player's own lens** (`giantLens` Glide), no cut; what gathers is what then bursts. With the cut gone, the crowd is seen leaving: it goes under during the glide (`style/r6/rise/patches/`).

- **`style/r6/checks/motion.py <film>`** finds even straight ways, dead stops, hangs, jumps, perching and unanswered lava in a film's record. The recorder leaves out keys that lie on a line: read between two keys, never hold the first. A thing half in the floor is told as "hanging": look before mending.
- **The film's lens is part of the work**: from high up, gold stones over bright lava could not be read at all; low, against the dark, the same clip was good at once.

## 89. A melee swing's way home, and the arm that does the swing (the Knight Sword, the Mace, the Spear; 2026-12-29 and 30, seven rounds in films, in the game since)

`Assets/effects/melee/` (`shared/meleeMotion.luau` the engine, `check.sh` its numbers, `BRIEF.md`); the hold itself is Viewmodel.md 29.

- **"From point a to point b, then from point b to c linearly" is every part reaching every key at the same instant.** After the blow a key is only where it is HEADING: each part follows on a spring of its own speed (the arm first, the weapon's turn last) and none is arrived at. Then take keys OUT: one gather and the rest, far apart.
- **The next press takes the pose and the speed it has**, never the rest pose: a held trigger is one figure. A spring that tightens at the press does it over 0.14 s, or the press itself is a jerk.
- **Getting a heavy thing up again is one eased lift, and it ends at the hold's height** (the Mace, sent back twice for this). Slow to start, the arm first and the head trailing. A lift that goes higher than the hold rises and drops back when the trigger is let go: a stop. A drag, then a rise, then a new haul: three moves, a robot.
- **It leaves the floor soon**: the hit-stop is the pause. A lift eased in from nothing after it kept the mace dead for a third of a second.
- **The hands carry the weapon across the whole view, and out of it** (sent back again on 2026-12-30: "rotating too much the actual weapon instead of being the hands that move the actual weapon ... it needs a reason to move like that"). All eight melees of Rivals do it
  (`references/Rivals120FovMelee.mp4`, every frame): press, the fists leave the view on one side in 2 to 4 frames, cross it in 6 to 8 with the arms reached out ahead and the weapon near one angle to the forearm, and leave on the other side, where they stay 0.3 to 0.6 s; the next swing comes
  from there. A one-handed slam goes out of the top and out of the bottom. Made by turning the CHEST, which takes both shoulders and the forearm round (`meleeMotion.Carried`), the wrist only trailing a little; a swing keyed as a palm and a weapon's angle turns the weapon in a still fist.
- **The arm turns, the weapon follows**: measure both (the mace once turned 117 degrees on 26 of arm). **No film is shown while `check.sh` has the weapon turning over twice what the arm does in first person, or, in a swing, the fist going under 3 studs (a stab: 2.5).** A stab is both arms going out into the picture with the shaft on the crosshair; a shaft sliding with no hands in view is a stick moving by itself.
- **The Double Axe by the same method** (2026-12-30, `axeMotion`'s `VIEW_KEYS`): the arms reach out ahead at the blow (the fists 4.2 studs off), so the axe crosses small and far off under the crosshair, and that is what makes the swing long; the chest turns 26 to 52 degrees and takes the shoulders;
  the axe is out of the view for about 0.2 s between two cuts, and the next comes from there. Its slam lifts the fists no higher than an arm of a common length can with its cut end under the view (0.9 studs over the eye), and the AXE goes on over the head by tipping back to 126 degrees.
- **Measure a reference by what it COVERS, frame by frame** (`Assets/effects/axe/cover.py` for ours, a mask on their film): Rivals' heavy axe is 18% of the view held and 4 to 14% in a cut. It says where we differ (ours stood over the middle), never how thick our arms are.
- **A slash lays the blade over and sweeps it round in front, its point at the enemies halfway.** Kept from pointing at them, it stood up in the sky and only went left to right.
- **A check that says 0 stops is not the user's eye**: two rounds passed it and were still "robotic". Real speed first, then slowed, then the numbers.

**Two hands that each swing** (the Dragon Claws, 2026-12-31, in the game, judged on films): each hand is a `meleeMotion` of its own, the left one worked out as a right hand and mirrored (`clawMotion`, `SPEC.LeftSpec`), and a swing says whose it is (`With`).

- **The hand that is not cutting is winding up**: the end of one's rake is the body's turn that draws the other back, so nothing stops between them.
- **A finish with both is one shape read from far**: the arms thrown wide (0.05 to 0.15 s), crossed in one go at 0.20, and home. The body does not turn in it: it opens and shuts.

**A hold that is alive, and a hand that hauls itself out** (the Dragon Claws, round 4, 2026-12-31: "The idle pose with the dragon claws look strange and too still ... the big dragon hand seems to move in a snap when it appears"; the film passed: "It's good, you can add it"; in `src`, not played). `clawStance`, laid over `clawMotion`'s springs and taken off before they are stepped, so no rake changed.

- **Why the old one was strange**: both arms straight out at shoulder height, one the mirror of the other, palms at whoever stands in front, on an upright body with its legs shut: somebody giving in. Now the feet are planted wide, the chest is low, in and turned, one hand is out low ahead and the other drawn back high, talons in and down. Look from the front, the side, behind and above before saying what is wrong.
- **Too still, measured**: in 20 s its hands covered 0.16 studs and its body none. The parts: breath from the chest out to the hands (each later), the weight staying on a foot and going over, each hand's own drift, a cat's kneading (one hand presses as the other lets go, finger after finger), and every 4 to 8 s one act (a hand opened wide, a talon drawn over the other's with small sparks). Two waves that never fall together for each, no two parts on one number: nothing to count. Calmer than the gloves' bounce, for it is heavy.
- **On the move** the hands go with the steps; a start, a stop, a turn, a jump and a landing drag them after the body on a spring each. An ease that starts at full speed is a jolt (0.2 studs in a frame at a jump): the walk's and the air's shares are springs too.
- **A thing that comes out of a hole COMES OUT, it does not grow.** The giant grew 7 times in 0.18 s, 53% in one frame. Now what is seen of it is what has come through (its Hand's mesh as long as is out, held at the knuckles), it is half its size from the first and never grows over 4% a frame, and it goes away from the eye while it does. Fingers through, shut on the rim, the haul, the hang (0.7 studs a frame, never 0), the fall (fastest at the floor), the drag (slower as it digs), and burnt from the wrist down, its talons last.
- **It took 0.54 s without anybody waiting**: the holder's next press comes while it still climbs, so its blow, sounds and kick are its effect's own (`meleeFx/DragonClaw`), not the shot's, which is gone by then (`KindNow` says whose a hit is).
- **Nobody looking, it stands still**: off the screen or past 130 studs only the rakes are stepped (`State.IsUnseen`, `SpecialMeleeController`), and it comes in again over half a second. Seen, eight players' claws cost 1.6 times eight players' gloves (`round4/cost.luau`, in lune; not measured on a phone).
- **On the move a hand is carried, never pumped** (the user, 2027-01-01: "the dragon claws move too much when walking and too fast, not smooth at all, make sure it doesn't happen with other animations"). The swing was counted off the ground alone (0.61 radians a stud, 0.3 studs each way): in the lobby (33 studs a second) a claw's tip
  covered 11.3 studs a second, to and fro 3.2 times, where every other weapon covers under 1.5; on wings too, where there are no steps. Now one slow roll to two of the camera's strides, 0.09 studs. **The rule for every held thing is `stepSwing`**: past a match's 22 studs a second the swing narrows as much as it quickens, and carried (a flight, a mount) there is none. Also mended: a bare `|cos|` kicks at the bottom
  of each step (the Jackhammer); what reads its holder's speed off the root needs the frame's own seconds (`state.FrameDt`), for a blow's stop holds `dt` back and made them eight times as fast; a ramp at 33 studs a second is no jump. Check: `tools/lune/walkshake.luau` (every held weapon, both views, every pace).
- **Running has a pose of its own** (the same day: "Looks too goofy having the hands like that open, look at how its done in the boxing gloves and look the r6 reference animations"). Laid beside them: arms 35 to 40 degrees out to the sides, palms showing, fingers hanging, on an upright chest; the gloves point straight ahead and close on a turned chest, and an R6 run leans, one arm ahead and the other
  behind, close to the body. So `RUN` (`meleeKinds/DragonClaw`): chest 23 degrees in and 24 round, the left claw level ahead, the right one trailing low with its BACK to whoever is behind (its palm there reads as an open hand again), talons curled under (a third as much in first person, or the claw is a fist). The head takes the lean back (`TSwingMore.Nod`) and the legs run straight (`Stance`). A jump keeps it: let go in the air, the trailing hand was flung ahead.
  A is the gloves' own guard (kept in `round4/guards_film.sh`'s film, `preview/round4/claws_guards.mp4`); from behind it hides both claws. **B picked by the user** (2027-01-01, on the film); in `src`, not seen in Studio by us.
- Checked by `Assets/effects/dragonclaw/round4/idle_check.luau` (jolts) and `measure.py` (the giant, frame by frame); worn with the Dragon's wings and tail in `with_wings.png`.

## 90. A dragon as a player's body, and the tail a player wears: a controller of planted feet, and a mind that is calm (2026-12-31, films; the user: "I Like the movement, its very good"; not in `src`, not seen in Studio)

`Assets/models/Abilities/Dragon/anim/`: `steer.py` is the controller, a frame at a time, from what the player gives (stick, look, fire, fly) to a pose; `dragon_clips.py` the clips (`clips/`), `clip_kit.py` the rig, `tail_calm.py` the worn tail,
`touches.py` and `dragon_clips.py measure` the checks. What passed is frozen in `versions/passed/`, films in `preview/steer/` (`match.mp4` is all of it from the player's camera). The living animals behind it: `Assets/references/dragon/MOTION.md`.

### What was sent back, and the rule it left

| Said | The cause | The rule |
| --- | --- | --- |
| "On the walk the feet go through each other" | the hind foot came down in the very place the hand of its side still stood: 0.00 studs, twice a stride. The check had only looked at feet against the body | **Every foot against every other foot, claws included, every frame.** The hind foot lands BEHIND the hand's print; no foot is lifted over another. Now 0.80 at the least, in the check for good |
| "It's good how it is now, but it has some drastic movements. I take the dragon as an intelligent being" | two lashes of the worn tail, 164 and 171 degrees a second, on the Gargoyle's quick springs | **No lash, no twitch, no crack, in any state.** An intelligent creature's tail answers its body and nothing else. The beast's own head and tail lost their trembles the same day |
| "he should turn slowly and it should be animated, not a slide" | a walk clip on a body that is turned | **A turn is steps.** No clip can hold it: the feet are planned, and the body goes over them |

### How it turns

- **Head first, tail last.** The face moves 0.07 to 0.10 s after the mouse and is on the player's line at 0.53 s (90 degrees), then the neck, the shoulders, the feet, the hips; the body is there at 2.07 s, the last foot down at 2.47, the tail after it. The answer is at once though the body is slow.
- **The neck alone looks up to 38 degrees aside; past that the body comes.** It reaches 74, so the breath covers the side long before the body faces it: the neck aims the fire, the body catches up.
- **A planted foot stays where it is in the world** (slip 0.000 studs, swivel 0 degrees), and each has a clock of its own. It is set down where the body WILL be in the middle of its stand. The outer hand crosses 1.2 studs ahead of the inner, which then opens: the bear's way. It turns about its hips (2.3 studs behind its middle), not its middle.
- **Speeds, degrees a second**: 56 on the spot (the bear's 55 to 90, the elephant's 12 to 14), 38 walking, 36 running, 46 flying. For more than 100 degrees from the spot the body throws itself in, up to 84: a 180 took 3.8 s, too long with a crowd behind, now 2.66 s from when the body starts.
- **It brakes before a sharp turn.** It goes only the way it faces, so the stick's angle off its nose takes the pace away: 18 studs a second down to a walk, round, and off again. A stick straight back: it stops and turns on the spot.
- **In flight** (48 studs a second, 10 up) it banks up to 30 degrees, the inner wing working less, the head first. The breath is code over the clip: its aim comes up 36 degrees over 0.55 s, so the fire's road starts under it.
- **Run 18, walk 8.** The run is 13.7 studs a stride in 0.76 s: longer strides before faster legs. On short arms the first run, a bound with the hind feet landing by the hands, put feet through hands; a gallop (hand, hand, gathered in the air, hind, hind) did not.

### The worn tail (`CALM` in `tail_calm.py`)

Springs root to tip 5.2 to 3.4 radians a second with damping 1, a joint held to 14 to 30 degrees a second and 90 a second squared. Standing: one long S of 2.2 to 10 degrees in 7.5 s, each length 0.62 radians after the one before. A turn: 6 to 12.5 degrees the other way.
On the Gargoyle's code the joints went at 60 to 285 degrees a second by state; here at 5 to 15. The same chain can drive it with its kill snap and quick springs off.

### The numbers that passed

Fourteen scripted cases, then a player's input changed at random every 0.3 to 1.5 s, ten times 60 s: 36,010 frames, each one looked at. "Passed" is what the user saw; "now" is after the last touches.

| Worst of all random frames | Passed | Now |
| --- | --- | --- |
| Hand or foot in the body (studs) | 0.56 | 0.27; over 0.10 on 77 frames (were 296) |
| Wing in the body | 0.60 | 0.26; over 0.25 on 1 frame (were 39) |
| Under the floor (an elbow in a deep crouch) | 0.41 | 0.28; over 0.15 on 27 frames (were 56) |
| Two feet | 0.003: they touch, never overlap | the same |
| Planted foot's slip | 0.017, one frame of a landing | the same |

- **The sharpest joints** (change of speed, degrees a frame): turning 6 to 8, running 12 to 13, landing 17 to 28 (the `Crash` clip alone 29.9).
- **A last touch goes on the pose, never in the controller** (`Dragon.tidy`): a push inside the planner moves every footfall after it. On the pose alone, 2,440 of the 36,010 frames differ by over half a degree and every state, pace and footfall is the same number. The hand is led round from its OWN curve 6 frames ahead, on a spring: a push that starts at the touch was a snap of 30 degrees a frame.
- **A small dip is better than a snap**: an elbow turned out quickly enough to miss the floor whole went from 8 to 25 degrees a frame.

### How the game would run it (`GAME`, the end of `steer.py`)

**It runs: `src/Global/Client/Utils/dragonBody`** (its `init.luau` says which piece does what), the served model `Assets/models/Abilities/dragon_models.rbxmx`. Made and held to the python in
`Assets/models/Abilities/Dragon/game/`: `make.py` (the four FBX), `upload.py`, `build.luau` (`IS_ROUGH` is the switch that takes the shine off its flats), `port.py` (the clips and the rig as Luau: run it after a clip changes),
`prove.py` then `prove.luau` (the same input through both, every channel of every frame), `film.sh` (a case through the real module in ror), `ground.sh` (ramp, stairs, wall, the growth). A number changed in `Tune.luau` is changed in `steer.py` too, or
the proof says nothing. What the python never had and the module does: the floor's real height under each foot and the tail, a wall (the feet are planned by the pace it really makes), another player's dragon, any frame rate.

- **Clips**: TakeOff, Fly, Crash, and Roar and Idle for shows. Walking, running and turning are code.
- **Sent** ten times a second: place, facing, stick, look, fire, in the air or not, and when a state began. Never a foot. Each client plans the feet itself and is drawn towards the sent place: 0.03 studs off as a rule, 1.3 at the worst; on the inputs alone it drifts up to 14.
- **Written**: 47 bones a frame, 31 with the wings laid. About 0.02 ms a dragon on this PC by a stand-in in lune that does as much arithmetic, before `tidy`: not a port, not measured in Roblox or on a phone.

### A body that goes back into a smaller one (Dragon Form's end, 2026-12-31; "some things disappear in a snap ... the wings can be placed in the exact same way the others are placed")

`Utils/dragonFormBack.luau`: curves through few keys, then a spring, a part each. 2.25 s in all, theirs to steer again at 1.43, shielded to the end and half a second past it.

- **Each part goes to where it came from**: the big wing takes the worn wing's place, size and pose (nine numbers fitted by `back/fit.py`, the finger bones slid in to its lengths), and the two change places in the frame they lie on each other: 0.2 to 0.4 studs at the wrist, tips under 0.8.
  A piece not worn goes on shrinking into the back or the hips; other people's wings grow out as it goes.
- **The change is hidden by being the same, not by a cloud**: the player's torso rides in the middle of the beast's trunk until it is smaller than they are, then their own height curve takes them up. A piece is cut only once it is inside the body.
- **A Motor6D's Transform is drawn a frame after it is written, a Size at once**: whatever takes over is posed and sized a frame ahead, out of sight.
- **It is a move, not a shrink**: weight back, two hind steps, wings thrown open, in, a crouch, up, one breath out. The wings come last.
- **Cut short it still goes in** (0.5 s, into whatever that body is doing); in first person it is gone at once, the lens is inside it.
- **Snaps are counted** (`back/snaps.py`): every part's place, size and sight a frame, all, none, wings only, tail only, another set's. Each line that says "comes" or "goes" is explained or mended.

### Before the next big creature is shown

1. Feet against feet, feet against body, wings and elbows, floor: every frame (`touches.py see`). **Every fourth frame, as first measured, read 0.41 where it was 0.49.**
2. A minute of random input, several times over, and a table that says WHICH run and second: a wing was 0.04 deep on the ground in every scripted case, and 0.60 in random play.
3. Slip and swivel of a planted foot 0; the head's lag to a sudden 90 and 180 in seconds.
4. Every joint's change of speed beside the approved clips' own.
5. Tail and head: is anything quicker than a thinking animal would do it?
6. A rough of the 90 and the walking S first, from the side, above and the player's camera, an arrow on the floor for the stick and one for the look. Then the whole.
7. After it is passed: freeze it, and lay each later change against it joint by joint (`touches.py against versions/passed`).

## 91. The Dragon's two movements: a young dragon ridden, and a body that lies into its flight (2026-12-31, in `src`, filmed through the real modules in ror, not played)

The user: "the movement of the wings is not enough for the dragon, the gargoyle already has something like that". So the bundle has two, both drawn only, for any class: **Dragon Ride** (id 55) and **Dragon Flight** (id 54). Who moves how is `AbilityController/Movements/DragonMoves`; both are a
seat to `BodyPoseController` (`AddSeat`). Films: `Assets/effects/dragonmoves/film.sh <DragonRide|DragonFlight|ToadRide> <work folder> <view> ...`.

**The ride** (`Utils/dragonRide`, `Utils/dragonBody/Mount`; the model `Assets/models/Abilities/Dragon/ride`, served by `Dragon/game/build.luau`).

- **It has a movement of its own** since round 2 (below; `dragonBody/Young{Tune,Feet,Row}`, only the bones, the tail's springs and the skin are the big one's). It does not steer itself: the rider's root says where, how fast and which way.
- **A jump lasts half a second**: one stroke of the wings, hands folded under the chest and hind legs trailing the push, then all four reaching down, its nose by the climb; it comes down on its wings a little behind the root (at most 1.2 studs), hands first,
  the hind feet 0.18 s after them and on into the gallop, with a dip by the fall.
- **Young by proportions, not by scale alone** (`young.py`): the head 1.48 times, eyes round and lifted out of the brow, a short snout, stubs for horns, big paws, small wings. The big one's eye made larger stayed a glare: a round dome with a slit was needed.
- **A piece taken off a model uncovers what was left out under it.** The big one's back had faces dropped under its tiles; with the tiles gone the young one had holes in its back, seen only from above, after an upload. Look from six sides, above and below too, before an upload.
- **First person**: the ride is as high as a horse, so its back is brought down 1.75 studs under the eye (`ownRide`) and neck and head are laid low by the controller itself (`DUCK`), or the horns stand on the crosshair.
- **Seen without a film**: `Dragon/ride/run.luau <out> <case>` runs the code in lune (film, paces, spins, turns, jumps, slope, stops, stand, play), `see.py` draws it on the real mesh, `measure.py` weighs a stride or (`all`) every frame, `under.py` says what goes through the
  floor, `through.py` which legs go through each other. Seconds each: the first look at every change.

### Round 2: a gait for each pace (2026-12-31; the user of round 1: "The animations of the young dragon look rough compared to the big dragon, its walk its bad"; its beat and reach are round 3's, below)

Films: `Assets/effects/dragonmoves/preview/round2/before_and_now.{mp4,png}` (`film.sh`, `PACES=1` for walk, trot, stop and turns; `compare.py`).

- **What was wrong was the stand, not the scale.** The big one's feet at twice its pace: each still stood 27% of a 0.66 s round, so it had to stand through 6.4 of its studs where a leg reaches 4, and the code that never lets a leg go straight let the BODY down instead: the belly on the floor, legs sprawled.
  **A foot stands through about the same ground at every pace: faster is a shorter stand and more air, never a longer reach.**
- **Measured first**: a cheetah filmed at 1,200 a second with its own clock in the picture (`Assets/references/dragon/living/cheetah_stride.png`; Wikimedia, "Cheetahs on the Edge", CC BY). A round 0.275 s; each foot stands 15 to 17% of it; hind, hind (+0.11), stretched in the air 0.22,
  hand (0.50), hand (0.66), gathered in the air 0.19. Hips highest while the hands stand, shoulders while the hind legs push; the back rounded gathered, hollow stretched; the head level.
- **Under 5.3 studs a second it walks** (hind, hand, hind, hand), under 9.3 it trots (two across), past that it gallops; it never gallops backward or sidelong.
- **A foot that swings is worked out in the body's own space, one that stands in the world.** Its way starts and ends at the speed of the ground going by, so by itself it trails out behind, folds, reaches past its place and is drawn back as it lands. A standing foot slips 0.00.
- **Its middle joint points a quarter round from the way the leg lies.** One fixed way lies along a leg flung out behind, and the elbow flips over (160 degrees in a frame).
- **A paw is lifted by what its claws need or by its stride, whichever is more, not both**: added up, the foot came up to the hip and the leg folded to nothing. The claws went 2 studs through the floor until `under.py` looked at the drawn mesh; the joints alone had said nothing.
- **The slope is how the rider's own floor rises as they go**, not where the feet stand: the feet are of two moments, and the body nodded up and down a hill. A foot looks for its own floor only near the camera and on its way down.
- **Where it is heading is felt 0.09 s ahead** (the speed and how fast it changes): read off the speed alone every start was three gaits in five frames. A start sits back and springs off the hind legs; a stop drops the hips, braces the hands, skids half the way for 0.24 s and opens the wings.
- **Left standing** it looks about, tilts its head (turned after the pose: no joint of the row rolls), leans, settles its wings; the head leads every turn.
- **The rider** is two late springs: sinks into the seat and comes off it (chest and thighs fold with it), the back taking 42% of the dragon's pitch, half of all that with a tool in the hands.
- **In its rider's own eyes** its heaves are a third, its idle looks smaller, and the neck stops evening out the head (the view holds the back still, so there the evening was the movement): the head is never up to the crosshair.
- **The big one is the same to the last joint**: `run.luau <out> <case> big` on the code before and after, byte for byte, with its fire and its flight. A frame of the young one costs 0.12 ms in lune where it was 0.22.

### Round 3: few and long, and no paw through another (2026-12-31; the user of round 2: "look at the walk of the fox to make it better, I think it goes too fast", then of this one, picked: "The front paws and the back paws go one inside another."; in `src`, filmed, not played)

Films: `Assets/effects/dragonmoves/preview/round3/before_fox_now.mp4` (`film.sh` with `PACES=2` and `3`, `compare3.py`) and `paws.mp4` (its `below` view, through the floor; `compare_paws.py`).

- **The Ghost Fox's beat is the measure of a mount's**: 0.8 strides a second and 0.032 for each stud a second more, liked where 2.45 was "too fast for the amount of distance traveled". The dragon, bigger, is at or under it at every pace: 0.93 a second walking at 4.5, 1.03 at 8,
  1.24 at 16, 1.48 at 22 (15 studs each, was 10.6 at 2.08), 1.76 at 33. What a leg reaches is the same, so the longer stride is air: 40% of it off the floor at 22 (was 24%).
- **A longer round needs the body to do more in it**: let down fast onto each pair of feet and up slower (`HEAVE`, `BREAST`), the back opened by the hind legs' drive in a third of the round and gathered in the rest, ribs a moment after the loins (`LOINS`, `RIBS`: loops of keys, as the fox's), no two bounds of a size.
- **A stop can now catch it in the middle of a leap**: a paw's place, its way and the throw of the stop are gone over to in a few frames, never there in one.
- **Its paws are 2 studs wide and 2 long, so two legs of a side cannot pass on one line.** They went through each other in 45% of all frames, up to 0.5 studs, and the joints' distances had not shown it: `ride/through.py <run.json>` tests every triangle of one leg against every one of the other's. What makes room, in order of what it gave:
  hands in under the chest and hind feet out round them (`HAND_OUT`, `HIND_OUT`, `APART`, the nearer they are the more: `Feet.Close`); hands let go sooner and trail less, hinds land further back (`HAND_ON`, `HIND_ON`, `FOLLOW`); the gathered air made longer than the stretched (`GALLOP_ON`); knees out and elbows in as they go by.
  Knees out all the time looked like a frog from behind: only while they pass.
- **Sidelong, backward and turned on the spot** a paw keeps to its own side of a line (`IN`), stands through less ground (`ACROSS`, `BACKWARD`), looks for a place no standing paw has (`room`), and is taken up early when its body has left it in another's way (`isAstray`). Whipped round, it hops.
- **A knee that snapped round** (130 to 170 degrees in a frame) was a foot drawn up level with its own hip: which way the leg lies there turns right round. It is taken to hang; and what turns a knee outward is measured across the leg, never along it.
- **Now**: 0 frames of legs through legs walking, trotting, galloping, setting off, jumping, on a slope and standing (7,300 looked at); in whipped turns, sideways reversals and hard stops ten single frames of 2,300, 0.17 studs at the most; with a random stick for a minute 1%, 0.3 at the most.

**The flight** (`Utils/dragonFlight`; the worn wings read the stroke from `dragonWorn.FlyOf`).

- **Not the Gargoyle's**: that one stands upright on one steady beat. This one lies forward (65 degrees at a run, 48 with a gun in the hands), two or three slow strokes and then a glide of 0.55 to 1 s with the wings held out and trembling, never still.
- **A stroke turns with the body.** An upright wing beats on its open axis; on a body that lies, up and down is the sweep's. `DragonWings` has both and goes from one to the other by how far it lies.
- **It banks into the turn of its WAY**, not of its facing: with a gun held the body faces the aim and the mouse would throw it about.
- **A gun's hold turns the torso, and on a lying body that turn is a roll**: the wings looked banked for good. They turn back about their roots (`SQUARE`).
- **What hangs off the back at an angle that was right upright stands up off a level back** (the tail, a scorpion's): its lifts are taken away as the body lies, and the floor it was held over is not there any more.
- **A flare ends everything**: a landing and a stop throw the wings wide and the body back for half a second.
- Eased off as its body is taken for a pose of its own (`AddSeat(seat, true)`): a mount is just gone, a lying body has to get up.

## 92. Two guns and two drum sticks: springs of its own for each hand (the pairs, 2026-12-31, filmed through the game's own first person and body, silent, not judged by the user, not in `src`)

`Assets/effects/pairs/`: `src/pairMotion.luau` (the guns), `src/drumMotion.luau`, `film.sh`.

- **One state, both views**: a hand's push, turn and roll are springs in a right hand's own space, mirrored for the left; first person lays them on the fist, third on a stiff arm out of its shoulder. A shot shoves its own hand (55% on its own frame), the other comes a little ahead, the chest turns to the side that fired.
- **A shot's kick is still settling as the other hand fires** (pistols: rate 24 and 18.5, a shot each 0.24 s): the two overlap, so left and right read as one rhythm and nothing waits.
- **What a pair does when it stops is half of its character**: the pistols whirl round the finger (below), the SMGs tip up and smoke, the miniguns sag and run down. After a long burst only, and a shot cuts in (the whirl goes on to the nearest whole turn).
- **A gun is spun BY A HAND** (the first one was sent back: "The roll animation of the double barrettes look strange"): the arm stood still while the gun turned alone at one speed, and the two went opposite ways. As it is done: the wrist cocks back (0.08 s), the barrel drops ahead, the hand drives it
  with a small circle a quarter turn ahead of it and gives way beside it, two turns, and the grip slaps back into the palm, which is knocked down by it. Both the same way, 0.03 s apart. **It never leaves the hand** ("Usually the weapons don't go out of your hand when they spin"): the fist comes up flush beside the trigger guard and stays on it all the way round, no gap in any frame.
- **The body holds it as first person does** (the user, 2026-12-31: "With how the weapons are in first person, have it in mind for third person"): measured, not by eye: `python3 Assets/effects/pairs/seat.py` prints where the weapon sits on the arm in both views. The fist's place along the
  weapon is carried over in the WEAPON's studs (the body's arm is a third thicker beside it than first person's), how far it stands out of the hand's top too; gun and arm are rolled as one (12 degrees); arms straight ahead, as level as in the view.
- **A whole turn round the finger in front of an R6 arm always goes through the arm**: it is whirled beside the fist (`WhirlGun`, with the arm giving way: `WhirlArm`) and comes back in.
- **A hit on something unseen is told by three things at once** (the drums round the player, 2026-12-31): the stick stops on it (below), only the part it struck lights up from the tip outward and goes out from the outside in (1.1 s), and the wave leaves from that spot. Each hit goes to
  another place, so the hands travel. How: a soft round alpha baked into each drum's own colour map about its hit spot (`drums/make_lit.py`), one tight and one wide piece faded at their own pace.
- **A stop is never a freeze** (the user: "you can see the frying pan stop to make this better, make sure its smooth while also having the 'stop'"): frozen for 3 frames and then flung at full speed it reads as lag. As the Frying Pan's (`meleeKinds/FryingPan`, `RING`): the motion goes on at a tenth of its speed, pressed a little
  into what it met, the THING shivers from the frame of contact (14 times a second, 3 to 5 degrees, dying in 0.075 s), and the way out gathers over its first frames (`u * u * (1 + e) / (u + e)`). 0.06 s, the big blow 0.12.
- **Two turns are one motion**: a twirl that ran down after one turn, waited and began again "gets stuck for a moment". One that is asked to go on takes its angle AND its speed with it (a cubic from both), and it arrives still turning, at 0.8 of its middle speed, to be caught: a little past, the hand nods, still.
  Measure it: the angle a frame on the real module in lune, let go of at six moments; no frame inside it may stand still.
- **A sound's wave has even edges and is seen through**: with a wobbled white crest it was sea foam (`drums/make_effects.py`, WALL and BAND).
- **A loop of eight needs a breath**: the drums' eighth beat was gone in 0.36 s and nobody would have seen the skull. One beat of rest after it (`RestAfter`) shows the whole kit, and the hands twirl in it. **And the breath is counted**: eight strokes and a rest are nine, which is no bar and cannot be music; it is six, the big one, and the rest (Drum Sticks).
- **Two hands that strike by turns strike a MIRROR** (as far out, as low, as big), each on its own side; a kit laid out as a real one is lopsided and sends a hand across the other.

## 93. A weapon with no hands on it: the whole body throws it (the Giant Hands, 2027-01-01, in the game, unpublished)

Sent back: "some of the animations have the arms shoulder too inside the torso, also the arms movements are ~rough, you can see our boxing gloves animations too".

- **An R6 arm's root is 1.5 studs out, never nearer.** Ours turned about 1.2: every arm was 0.3 in the chest at rest, up to 0.69 in a blow, in 573 of 720 frames. The references stay at 1.5 (0.04 either way) and leave it UP (to 0.46) and along (to 0.64).
  `giantHandsBody.outOfChest` pushes what is left out by the shortest way; the poses are keyed clean first, or that push is a jerk of its own.
- **Rough was the chest swinging stiff arms about, under loose springs.** An arm is aimed in the WORLD and laid on the chest by the chest's whole turn (82's `aimed`), so the chest can go 30 degrees a frame and the arm's path stays one curve; loose pieces on it follow at damping 0.72, never 0.42.
- **The blow is the torso's**: coiled 0.95 low, thrown up on its toes, 48 degrees over and a stud down in 6 frames, carried on, and gathered under the OTHER hand, whose wind-up that is. The idle arm goes the other way, as in a run.
- **A leg's tip is kept as its difference from the line to its hip** (`toHip`): with plain angles a foot still on its way to a new stance left its leg 2.7 studs off the body.
- **Nothing starts ahead of the press**: the chest leads the arms by 0.018 s, and with that from the first frame on the press itself was a jerk of half a stud.
- **Check**: `Assets/effects/gianthands/r6/draw.py` (ours on the references' own drawing, and how deep each arm is in the chest, fastest frames, jolts) and `r6/drawn.py <record>` (the same off what the game's code drew). Any order of shots, one cut short, standing and running.
