# Animating in this project

> **Carried over from Ballarc (Last Wave) on 2026-11-20.** The method, the engine facts and the measured lessons
> apply here; the old game's look does not. Kill All The Monsters is not pixel art and not anime: maps are stud-style
> (LEGO-like bricks at real scale), UI is sleek and modern (`UIMatt.md` is the designer's spec). Sections named after
> a Last Wave weapon, boss or screen are worked examples. A path that does not exist in this repo (`Assets/...`,
> `tools/vfx/...`, a `src/Survivors/...` module) is in `../Ballarc`; `../Anime Zombie Survival` holds the enemy rig,
> map and burst pipelines this repo's `tools/` came from.

What has been paid for, in the order it costs you. The rules are the sword's and the enemies' both:
`animation/` holds the code-driven first-person swings, `tools/bbanim/` the enemy clips, and everything
below applies to either unless it says otherwise.

Two things sit underneath all of it. **A swing is judged on where the working end is and how fast it is
going there**, and neither is visible in a list of Euler angles - so measure, do not squint. And **the
numbers here were all measured in this engine on these rigs**; where one contradicts general advice, the
measurement wins and the note says what it was measured against.

---

## 1. The shape of an attack

Every attack in the game has the same five parts. Nothing else needs inventing.

| | | |
|---|---|---|
| **dip** | ~5-8% | Down and BACK before anything goes up, and the elbows STRAIGHTEN. The anticipation for the anticipation. Cheap, and its absence is why a wind-up can look like it started already in progress |
| **charge** | 30-45% | The haul. Continuous, slightly decelerating, never snapping to the top |
| **strain** | 12-18% | The pose stops travelling and SHAKES. The only near-still stretch a clip is allowed |
| **strike** | 6-10% | Accelerating the whole way, fastest frame ON contact |
| **recover** | 35-45% | follow-through, then a long even haul home to a gather, then a short settle |

The ratio between charge and strike is the character. On the Brute it is measured at **0.30 studs a
frame charging, 0.09 straining, 2.5 dropping** - eight to one from charge to drop and twenty-five to one
from the tremble. That ratio is what "massive" means; it is not the pose and it is not the duration.

### Easing vocabulary, and it is short on purpose

Four curves, all of them the sword's (`ToolSwingAnims`), because everything has to sit beside those.

- **`draw`** (`t^0.8`, the sword's `easeDraw`) for a charge. A cubic spends ~70% of its travel in its
  first third, which over half a second does not read as drawing back - it reads as a snap followed by
  a freeze.
- **`outCubic`** to throw a limb out and settle it at the top of a short reach.
- **`inQuad`** for a fall. Constant acceleration, which is what a mass under gravity does. `inCubic`
  over a tenth of a second puts **43% of the whole travel in the final frame** and lands in two frames,
  which is a teleport, not a fast attack.
- **`linear`** for travel, and for a follow-through - see §3.

### The strain is a tremor, not a hold

**A held key is a stop.** A pose that does not change for a tenth of a second reads as the animation
hanging, whatever was intended by it. The readable beat a hold was supposed to buy is bought instead by
one of two things that keep moving:

- a **COIL** - the chest and head snap back while the arms stay up, so the telegraph is a beat of real
  motion in a different body part; or
- a **TREMOR** - eleven cycles a second, amplitude building across the window and released on the frame
  the strike starts, each bone on its own phase so the body judders rather than rattling in one piece.

Measured on the Brute's strain window: without the tremor the claw creeps at a dead-constant 0.052-0.058
studs a frame; with it, 0.027-0.101. Same average, completely different read.

Author a tremor as a shake, not as keys. At 11 Hz it is a keyframe every 2.5 frames.

---

## 2. Sign conventions and the shoulder, which is where the real bugs are

### THE BRANCH BUG. Read this before aiming any limb.

Aiming a hanging arm overhead has **two** Euler answers: `z = 180`, a rotation about the model's forward
axis, and `x = -180`, one about its sideways axis. They END IN THE SAME POSE. They get there completely
differently - the first sweeps the arm out to the side and up over the shoulder, the second lifts it up
the front of the body - and **nothing in the file distinguishes them**, because they differ only along
the way and the way is what the engine interpolates.

Picked wrong, a two-handed overhead wind-up plays as a T-pose that keeps going: the arms go out before
they go up. It is invisible in every keyframe and obvious the moment it plays.

`bblib.shoulder_for` handles it:

- Pick the branch that keeps **elevation on X** - the smaller `|z|`.
- **Never** pick the branch nearest the previous key. It is the obvious rule and it is wrong: coming out
  of an overhead pose it picks the branch that keeps rotating the same way, which is the arm continuing
  over the shoulder instead of swinging back down the front.
- The previous key resolves FULL TURNS only, which is a different question and the one it is good at.
- Carry the branch forward so a track cannot flip mid-swing where the two nearly tie.
- Which way round a raise goes (+180 and -180 are the same pose, opposite paths) is settled by putting
  an intermediate key with the arm pointing **FORWARD** in the haul. That is also just what a body does.

### A shoulder's actual range

Backward and up are mutually exclusive: about **70 degrees behind with the arm hanging, 33 at shoulder
height, 6 with it overhead**. Anything that has to get behind the head is the ELBOW's job, which is how
a real body cocks a claw anyway. Reaching more than about 0.6 across the body is a shrug - yaw the chest
instead.

**Check the PATH, not just the keys.** Two legal poses can be joined by an illegal sweep: the Brute's
rake went from the arm dropped back to the arm raised out, and the straight line between them took the
shoulder through horizontal-BACKWARD. Sample ~11 points between every pair of keys and check each.

### An elbow inherits its hinge plane from the shoulder's roll

The shoulder rolls thirty degrees across a walk cycle, so a third of every degree of elbow bend goes
sideways, the hands come away from the body, and a heavy shamble reads as a mince. **Cancel the
shoulder's y on the forearm.** Measured: the claw's sideways drift through the Brute's walk fell from
2.3 units to 0.4 when cancelled.

Keep the locomotion elbow SMALL. The reference (`animation.Zombie_mutant.walk`) swings its shoulder 75
degrees and its elbow through a 30-degree band around a 12-degree bend. A body whose whole silhouette is
its arms hanging to its ankles loses that silhouette the moment you fold them.

### Reading a rig's axes off the rig

Never assume which way a rig faces. The Brute's was settled two ways that agreed: the head is a box and
the face carrying the eyes and mouth is the one whose outward normal is `(0, -0.46, +0.89)` (and every
element's signed volume is positive, so that normal is really outward); and the game builds its CFrame
from the NEGATED `(sin, 0, cos)` of a yaw that is itself `atan2(dx, dz)`, two negations that leave the
rig's own +Z pointing at its target. `+Z forward, +Y up`, and the bone named `ArmLeft` sits at +X.

---

## 3. Timing, measured

### Never let an `out` curve own a follow-through

Every `out` curve ends at **zero velocity**. A follow-through given its own beat therefore decelerates
to a standstill in the middle of the clip, and the long haul home has to start again from nothing -
measured at 0.04 studs a frame across the seam, which is exactly what "it stops mid way" looks like.

Run the follow-through **`linear`**. The speed then STEPS down three times - fast out of the strike,
slower through the follow, slower again on the haul - and only the last tenth eases off. Nothing reaches
zero until it is home.

### A recovery has three beats

The sword's `settledRecover`, weights `0.35 / 0.44 / 0.21`:

1. **follow-through** - the working end carries past the impact. A cut that stops where it lands reads
   as a poke.
2. **travel**, linear - the long haul home at an even pace. Any ease here front-loads the distance and
   the limb whips back the way it came (`easeOut` peaks at 22 degrees of screen per frame against 8).
3. **settle**, eased - to a GATHER pose ~85% of the way home, so the last short beat has a fraction of
   the distance and simply bleeds the speed off. Without it the return runs at one constant speed and
   then stops dead, which is what "robotic" looks like.

The gather also stops the return being a rewind: put it off the straight line home (limbs drawn in
toward the body) and the recovery comes back on its own shorter arc.

**A recovery must be slower than the strike**, judged as a ratio of peak speeds. At 62% it still read as
a snap; ~34% reads as a recovery. That is a TIMING fix, not a curve fix.

### Protect peak speed

Smoothing a swing to remove its stall halves the peak and it stops reading as a blow. This was built,
measured and rejected once already: a C1 spline through the same keyposes removed a 173ms stall, three
dead stops and a 90 studs/s lurch, and halved peak tip speed 204 -> 99. "They look really smooth, but it
doesn't look good." Stall and lurch are only worth attacking if peak survives, and that needs POSE
changes - a tighter wind-up so the strike owns more of the travel - not a different interpolator.

### The band a strike frame lives in

Measured on the Brute, whose claw sits ~31 units from the shoulder:

| studs/frame at peak | reads as |
|---|---|
| under ~1.0 | soft; the strike does not separate from the wind-up |
| **1.8 - 2.6** | fast and trackable. Five or six frames of visible arc into contact |
| over ~3.0 | a jump cut. The claw crosses half the body height in one frame |

Judge it per frame, not per second, and check the FRAME DISTRIBUTION as well as the peak - an `inCubic`
peaking at 2.5 can still land 43% of its travel on one frame.

---

## 4. Rigs without the joints you want

Most of these rigs are missing something. Work with it rather than around it.

- **No pelvis.** The legs hang off the TORSO, so every degree the chest turns or folds is a degree the
  feet turn or fold with it - a ground slam folded 40 degrees swings both legs backwards and drives half
  a stud of foot through the floor. Counter it on the legs, a few hundredths of a second BEHIND the
  torso and a little short of 1:1, so the stance drags and catches up. That lag is the difference
  between a pivot and a statue being spun. (`bblib.plant_legs`)
- **No knee.** Every unit of crouch is a unit of foot through the floor. Hold the sink to about a third
  of a stud - which is what the shipped Walk already spends - and buy reach with the fold and the arm
  angle instead.
- **Feet through the floor is normal here.** The shipped Walk goes 0.32 studs under, Death 0.66. Measure
  against those rather than against zero.
- **A head that juts forward is most of the silhouette.** Fifteen units of forward mass on a neck pivot;
  a fold the head goes along with swings the whole skull down over the hands and the attack disappears
  behind its own face. Counter the head against the chest, and let it come up off the floor a beat
  BEFORE the body follows - standing up chest-first and looking down the whole way reads as a thing that
  has forgotten what it was hitting.
- **A stance must not OPEN under a downward blow.** It reads as slipping, not driving. The reference
  smash does not animate its legs at all.

---

## 5. What the engine will and will not let you animate

- **`Root` is off limits on an enemy clip.** `EnemiesController` writes `model.PrimaryPart.Root.Transform`
  every frame for world placement, so anything a clip puts there is overwritten. Weight shift goes on
  `Torso`, which translates freely.
- **`ReceiveAttack` and `Death` are not played as animations at all.** `Client/Utils/HitPoses.luau`
  fetches their KeyframeSequences, resamples them onto a 60 Hz grid and writes bones directly, so it can
  yaw the pose into the real hit direction. They are load-bearing in a way the attacks are not - extend
  them, do not redraw them.
- **Whether that re-aim runs at all depends on the clip carrying a `Root` channel.** `HitPoses` marks
  the poses whose PARENT pose is Root as the ones to turn, so a KeyframeSequence with no Root pose in
  it yields an empty set and replays the clip exactly as authored from every angle. ZombieNormal's
  `ReceiveAttack` is the only clip in its set without one, which is why the directional flinch had
  never run on a shipped body until the Brute - whose clips come out of Blender with every bone baked.
- **A hit react is two things.** The POSE belongs in the clip and reads from every angle; the
  DISPLACEMENT does not, because a clip can only step the way it was authored and a zombie shot in the
  back would step backwards into the shot. Displacement is code, along the real hit direction.
- **A fall is not a lean.** A lean has no front or back so its axis can be yawed; a fall does, and
  yawing a face-down fall by 90 degrees lands the body on its shoulder. Nothing dies sideways.
- **Which way a death clip topples is not a convention here, so do not assume it.** Measured off the
  torso track's last frame: ZombieNormal ends at `-99.2` degrees and goes down BACKWARDS onto its back,
  while ZombieRunner (`+87.7`) and ZombieBrute (`+81.6`) both pitch FORWARD onto their faces. The
  renderer reads it off the clip (`HitPoses.FallsForward`, the aimed bone's `UpVector.Z` on the last
  frame) rather than assuming, because assuming aimed two of the three species a half turn out and they
  fell toward the blow. Author a new one either way; just do not hand-code the sign anywhere.
- **`AttackDelay` is per SPECIES unless the species has `Attacks`.** A one-beat species' clips must all land
  their blow on the same beat. A species whose attacks do not share one (the Spitter's spit releases at 0.9 s,
  its charged spit at 1.833) gives each its own `Delay` and `Cooldown` in `TEnemy.Attacks`, parallel to
  `AttackAnimations`, and throws them in an `AttackPattern` (`{ 1, 1, 2 }`: two spits, then the big one); the server
  sends the index with `Enemies.AttackStarted` so the client plays the clip that matches the beat it is counting.
  Either way the delay is also the window in which a hit CANCELS the attack, so lengthening a wind-up to make it
  readable directly makes it more interruptible - decide which you want.
- **A ranged body holds still for its whole throw**: the wind-up and, after the release, `HoldAfter` (the rest of
  its clip), because the spit clips plant the feet and a body walking under them is a statue sliding along.
- **A ranged body holds the lord it is throwing at** (`Components.RangedTarget`) out to 1.5 times its FireRange,
  walking after him past HoldRange, and a throw it has begun finishes at him whatever the lane rule says. The lane
  rule alone dropped him the moment he stepped out of the corridor, and the Spitter turned on the Core mid-wind-up
  and threw at it from out of range. **No throw ever goes past FireRange**: at the release, a target further than
  that is thrown at the ground at FireRange on the line to it (enemiesUpdateServer's release). A downed lord and a
  wall between still hand it back to the Core, as for every enemy.
- **Blend targets.** A one-shot over locomotion should end at or near the pose the idle starts from. The
  switch is blended either way, never crossfaded and never left to run out (section 17).

---

## 6. Working method

**Author in Python, bake at 60 fps, linear.** What Blockbench draws is then exactly what Roblox plays,
with no dependence on the two agreeing about an easing curve; it buys easing shapes Blockbench has no
name for; and it matches every clip the extractor already wrote. The cost is that the keys are not
hand-draggable - the Python IS the authoring surface.

**Emit a key at every authored time as well as on the frame grid.** A key at 0.62s falls between frames
37 and 38 and is otherwise never sampled: the peak of the whole swing gets quietly rounded off, which is
invisible in the numbers and reads as a blunted hit.

**Measure the fastest point on the WHOLE BODY, per frame, in studs, bucketed into tenth-of-a-second
windows.** A claw parked on the floor while the chest keeps folding is not a stopped animation, and a
claw-only measure calls it one. Anything under **0.05 studs a frame across a whole window is a stop**;
the top of a charge is allowed to sit near 0.07 because that is the anticipation.

**Look at it from where the player is.** A pose can read perfectly from the side and disappear behind
the rig's own head from a survivors camera. Render front, side and a high three-quarter, and render
EVERY FRAME of the strike separately - the flipbook is where a two-frame teleport shows up.

**Verify the file says what you think it says.** Load it back through Blockbench and compare every
keyframe against the file; the last pass checked 22,569 data points at a worst disagreement of exactly
0. Maths being right does not mean serialization is - a data point is a Molang EXPRESSION, and a value
written in scientific notation comes back as something else entirely.

**Steal structure from a reference and measure it, do not eyeball it.** `animation.Zombie_mutant.smash`
was read by posing its glTF and tracing where its hand actually goes, which is how the dip, the drifting
top, the coil and the 40%-of-the-clip tail were found. None of them are visible in its keyframe list.

**Read a published clip's beats in a playtest when its source is not in the repo.** `run_luau_live` can call
`KeyframeSequenceProvider:GetKeyframeSequenceAsync(animation.AnimationId)` and print each keyframe's time and the
Poses of the parts that matter. The Greatshield's Charge Start (1.67 s) was read that way: its Handle swings from
behind the back (Z +0.88) to in front of the chest (Z -2.4) by 0.38 s, which is where its sound's plant was put
(Sounds.md, Greatshield). Its markers come back too (`Keyframe:GetMarkers()`), e.g. the Running loop's Footsteps.

---

## 7. Getting a rig and its clips into Roblox

`tools/bbanim/to_fbx.py` builds the FBX with Blender; `tripwire`'s `upload_asset` takes it (`Model` for
the rig, `Animation` for each clip - the type IS accepted, contrary to what the public asset docs list).
Everything below was measured by uploading and reading it back out of a playtest, because none of it is
visible in the file.

### Four conventions the round trip changes, and every one is silent

1. **Blockbench's own FBX export is rigidly PARENTED, not skinned.** Right bone tree, all the animation
   stacks, no `Deformer` and no `Pose`. Roblox needs skin deformers to give back one MeshPart with
   `Bone` children. Converting is lossless because these rigs are rigid: every mesh binds 100% to one
   bone, so each parent relationship becomes a single full-weight vertex group.
2. **Roblox ignores the FBX's `UnitScaleFactor`.** Blender writes 100 (centimetres), so a rig exported
   at stud scale arrives a hundred times too big - the first upload came in at `550 x 723 x 324`.
   Export at `global_scale=0.01`. `MeshPart.Size` would fix the MESH and only the mesh: an animation's
   Pose translations are absolute studs and do not rescale with it.
3. **The axis mapping that survives is `(x, y, z) -> (-x, z, y)`**, not the obvious `(x, -z, y)`. The
   obvious one is wrong by a half turn about Y, and mesh, bones and animation all come back rotated
   together - so the rig is perfectly self-consistent and simply faces backwards.
4. **The bone frame arrives half-turned about Y, so every pose channel plays with X and Z inverted.**
   Both rotation and translation. It cannot be fixed by rolling the bones, because the exporter
   re-derives bone axes from `primary_bone_axis` and discards the roll - it has to be undone in the
   data (`AXIS_SIGN`).

A throwaway clip that isolates all six channels settles 3 and 4 in one upload, and is worth building
before trusting anything:

```
rot  x=+20 -> -19.8    y=+20 -> +19.6    z=+20 -> -19.3
pos  x=+8  ->  -7.6    y=+8  ->  +7.6    z=+8  ->  -7.4
```

**The REST POSE is correct under every one of these**, which is what makes them so easy to ship: the rig
looks perfect in Studio and is wrong the moment it moves. A symmetrical clip like a two-handed slam
still looks plausible while playing its arms backwards.

### An uploaded clip is a COPY of the exporter, and the two drift apart in silence

This is the one that actually shipped, and no rule above would have caught it, because none of them was
broken: **`to_fbx.py` gained `AXIS_SIGN` on its position channel after ZombieBrute's clips were already
uploaded, and nothing was re-exported.** All seven played rotations exact to 0.007 degrees and
translations mirrored on x and z. Only the hit reaction looked wrong, because the fault scales with how
far a bone travels - 1.36 studs of claw there against half a stud of torso in the attacks and a tenth in
the idle - so six wrong clips sat in the game looking fine and one got reported.

Two things follow.

**Touching the exporter invalidates every clip already uploaded, of every species.** Re-export and
re-upload the whole set, not the clip somebody complained about. Nothing in Studio can tell you an asset
is stale; the only trace is the asset's `revisionCreateTime` (Open Cloud `GET /assets/v1/assets/<id>`)
being older than the last change to `to_fbx.py`. That comparison is how this was found.

**Only the upload can settle `AXIS_SIGN`, so read the upload.** `verify.py` and `verify_fbx.py` both
compare Blender against the `.bbmodel`, and Blender undoes on the way in exactly what it did on the way
out - so a wrong half turn cancels itself and both pass. Fetch the live asset instead and pick a bone
that TRANSLATES a long way, because a clip that only rotates plays perfectly with the translation sign
wrong:

```lua
local seq = game:GetService("KeyframeSequenceProvider"):GetKeyframeSequenceAsync("rbxassetid://<id>")
-- find a Pose and compare CFrame.Position * 8 against the .bbmodel's own numbers
```

Eight, not sixteen: the extractor scales by 16 from the mesh's own units, and the rigs are played at
twice their natural size, so a stud is 8 `.bbmodel` units in game. The Brute stands 57.845 units and
7.2306 studs.

On a rig BUILT by `to_fbx` the bone rest rotations are identity (measured on ZombieBrute), so a Pose's
numbers compare against the source directly. On an originally-imported rig they are not - ZombieNormal's
torso rests pitched 14 degrees and its limbs 151.9 - so there, conjugate by the rest first.

### Animating an enemy in Blender

`tools/bbanim/to_blend.py <bbmodel> <blend>` builds `Assets/models/Enemies/Zombie<Name>.blend` from the same
`to_fbx.build` the exporter uses, so the file animated is the file exported: one armature, one skinned body with a
full-weight vertex group per bone, eight `.bbmodel` units to the stud, pose bones in XYZ Euler, 60 fps, `Root`
locked (the renderer owns it), and any clips in the `.bbmodel` as actions. It takes the generated cube zombies as
well as the extracted meshes (`to_fbx.as_mesh`).

**What Blender shows is what the game plays.** Measured on all seven of ZombieBrute's clips against `bblib`'s
forward kinematics: with `AXIS_SIGN` applied the Blender pose matches the `.bbmodel` to 0.00000 studs, and with the
keys taken verbatim it is off by up to 8.1 studs. So `AXIS_SIGN` is the Blockbench-to-Blender conversion (a bone's
local X and Z point the opposite way from the `.bbmodel`'s under the axis map), not something the exporter adds
later. Two consequences: a Blender X or Z value reads NEGATED against the same Blockbench key (Y is the same), and a
clip authored in Blender goes out with `to_fbx.export`'s settings and no extra flip. In the `.blend`, front is +Y
and the zombie's own left (`ArmLeft`) is -X.

### What the user will ask for anyway: get it right the first time

Every item here cost the Charger a round of back and forth (2026-09-27). Check a new enemy against all of them
BEFORE showing it.

- **A named reference is measured, not remembered.** When the user names a game ("like the charger of l4d2"),
  measure its clips (§12; L4D2 is installed for study) and retarget by direction before authoring. The first charge
  was invented: a raised hand leading. The user wanted the SHOULDER leading, the body bowed behind it.
- **Moves lead with the body.** A charge is a shoulder barge with the whole body thrown behind it. An arm held out in
  front reads as a hand raised, and a small arm motion at speed reads as the arm shaking.
- **Keep the reference's timing.** The cycle length decides walk against run (§12 rule 1). Squeezing L4D2's 0.5 s
  charge cycle into 0.4 s to fit a speed read as scurrying. For a faster body, change the stride, never the cadence.
- **A menacing stance**: straight legs splayed a little OUT, feet wider than the hips, a crouch on bent knees.
  Knock-knees or legs bowed back in under the hips read as goofy. A body that crouches needs knees AND ankles (§7,
  "The Charger's knees").
- **Size by role.** A special heavy stands over the Brute (7.2 studs); the Charger went to 8.8. Scale the model in
  its generator, before painting (Models.md §7), and multiply every stud distance in the clips by the same factor.
- **Chase speeds against the lord's RUN (26 studs/s), and prove the catch in numbers**: (speed - 26) x run time +
  reach against the Range. The charge started at 21.2, below a running lord, and he simply ran away.
- **Every ending carries its momentum.** A run that runs out skids: the server bleeds the speed off, and the clip
  braces, slides and lurches as the feet catch. A stop in place reads as the charge losing all its force. A hit is the
  one ending that stops dead, because that is the impact.
- **Every number in the data that comes from a pose is measured off that pose**, and measured again when the clip or
  the body changes: the charge's `Reach` is the ram's front minus the box's half depth (6, then 3.2, then 4.1 as the
  clip and the size changed), and `AttackReach` is where the fist lands.

### An enemy animated in Blender, start to finish (the Spitter, 2026-09-26)

All six of its clips were accepted in one or two rounds each by working this way. The authoring script is kept in
the session's scratchpad (`spitter_clips.py` for the loops, `spitter_attacks.py` for the one-shots); copy its shape.
The two throws were re-authored on 2026-09-27 by `Assets/models/Enemies/refs/spitter_anim/spitter_lob.py` (its
`spitter_lib.py` is the Charger's library pointed at this rig), which is the one to rebuild them from now.

**Authoring**, over the Blender MCP in the user's open file:

- **Clips are functions of time, baked one key per frame, LINEAR, pose bones only, fake user on.** Key times on
  WHOLE frames: the FBX export bakes on whole frames (`bake_anim_step = 1`), so a key between frames is rounded off
  there however carefully it was emitted in Blender. Author the release on a frame.
- **Blender 5 keeps an action's curves in layers**: `action.fcurves` is empty. Read them through
  `action.layers[0].strips[0].channelbag(action.slots[0]).fcurves`, and when swapping the rig's action set
  `animation_data.action_slot` too. Evaluate a pose off the curves or through `L.FK` rather than `frame_set` on the
  user's scene, and put the rig's action back after.
- **Search a pose numerically when a number decides it.** The throws' release angle came from a grid search over the
  heave's keys (torso lunge, torso pitch, head angle and when it peaks) scored on the mouth's velocity angle, the
  head's aim and the speed, a few hundred poses a second through `L.FK`. Hand-tuning had put the first pass at 108
  degrees straight up.
- **Bone signs, read off the rig**: every bone's rest frame is `x = world X, y = world up, z = world back`. Torso and
  Head: `+x` pitches back, `+y` yaws to its left, `+z` leans to its left. A hanging limb: `+x` swings it forward, `+z`
  swings the hand or foot toward the zombie's right (+X). A pose bone's location is `(x, up, back)` in studs.
- **Solve the stance legs, never key them.** (This is the knee-less rig's solver. A rig with knees and ankles uses
  `refs/charger_anim/legs.py`: see "The Charger's knees" below.) Straight legs with no knee cannot absorb anything,
  so a planted foot is solved every frame: it rolls heel then toe on its foot box's real corners (read the mesh; the heel is not the
  thigh's bounding box) and holds its ground point, which slides back at the walk speed in rig space. Measured slide:
  0.0000 studs a frame. The torso height is the lowest any planted leg allows (the other drags in), and it may only
  sink ahead of a heel strike at a set rate so it never drops in one frame. On a rigid foot a stride set further
  BACK than forward (19 degrees at strike, 26 at toe-off) is the one where heel strike and toe-off want the same hip
  height. Feet cannot skate at `BaseMovementSpeed`, and only at it; the shipped walks slide theirs 3-9x.
- **Secondary motion is damped springs on each child's parent pitch** (head on torso, jaw on head, throat on both,
  arms on torso, 2.4-5 Hz, zeta 0.2-0.7), trailing 2-4 frames and tapered to zero over the last 10-14 frames so a
  one-shot lands exactly on rest.
- **A strain tremor**: 11 Hz plus an off-ratio 1.37x component, each bone its own phase, enveloped `u^grow` and
  released on the strike frame. On the charged spit it built for 0.7 s and read from across the map.
- **A part hung off the head but sitting in the jaw** (the throat sac) stays put when the jaw opens and fills the
  mouth like a ball. Swing it with the jaw about the hinge (85% of the jaw's angle) on top of its own motion.
- **On a body with its hunch baked in, pitching the torso forward past ~10 degrees buries the head** between the
  shoulders and points the mouth at the floor. Drive the chest FORWARD (translate) and whip the head up relative to it.
- **A throw moves the release point ALONG the projectile's launch.** The first Spit and SpitCharged reared up and back
  and snapped forward: the mouth dropped through the release (-19 and -18 degrees) while the glob left it at 40-60 UP,
  and the user felt the throw and the arc as two things. Re-authored 2026-09-27 (`refs/spitter_anim/spitter_lob.py`,
  planted-foot solver from the Charger's): the gather goes LOW (chin tucked, chest curled back over the gut, the sac
  swelling; the charged one drops out of its reared charge into a gulp), and the heave lunges the chest forward while
  the head comes up, so the mouth leaves at +43 and +50 degrees. The server then throws at THAT angle at every
  distance (`TEnemySpit.LaunchAngle`): timed off a flat speed, a far throw climbed far above what the body showed. Two things the search taught:
  **a head still whipping up on the release throws the mouth up and BACK** (perpendicular to the head), so the head
  arrives early and is near its top on the release frame, and the forward-and-up comes from the chest's lunge; and
  **pitching the chest forward drives the mouth forward and DOWN**, so the torso stays near level through the heave.
  Measure the mouth's velocity INTO the release frame (`mouth_report`), and put the data's `Mouth` on that frame's lips.
  The Spit's first wind-up (0.617 s) read as too fast; it is 0.9 s with only the gather longer, two gulps in it so a
  slow gather is a body loading up and not a pose held.
- **A step into a throw, on legs with no knee** (L4D2's Spitter steps a third of its height into a lunge on the
  release): let the stepping leg stop holding the body up while it is in the air (the other leg alone sets the height;
  a foot swinging forward of a hip held at full height clears the ground by itself), and move the foot LATE (`inQuad`)
  so it never leads the hip: a foot ahead of the hip swung the thigh 50 degrees and its culled top came out of the
  pelvis. 1.5 studs is as far as ours steps before that. Swinging the arms back behind the body for the lunge needs
  -60 degrees on a rig whose rest pose already hangs them forward; -30 only brought them to vertical.
- **A charged attack reads at range from its silhouette**: the arms flare into a wide A with the black mouth growing
  for a second before the release.
- **A one-shot that ends in a slump** (a gather past home: sags forward, then stands into the idle) keeps the
  recover moving; a plain settle home went under 0.05 studs a frame for its last 0.2 s.
- **A death that topples about the toes** (the whole body rigid, a floor clamp lifting it wherever it would sink
  more than 0.15) falls clearly forward. The gut holds the hips up, so it drops 7.2 units, not the originals' 13;
  the orchestrator kept it. Face down, "forward" is into the floor: trail the arms BACK along the flanks.

**What the Charger added** (2026-09-27; scripts in `Assets/models/Enemies/refs/charger_anim/`, `charger_lib.py` is
the reusable half: forward kinematics off the rig's rest matrices, which matched the skinned mesh to 4e-7 studs, the
planted-foot solver and the hole check):

- **A rigid sole rolling onto a long toe lifts the hip.** The Charger's toe is 0.94 ahead of the ankle against a
  0.47 heel, so toe-roll wants the torso ~0.14 higher than a far-forward heel strike, and taking the higher of the
  two planted legs dropped the body 0.09 in one frame at every toe-off. Hand the height over across double support
  (a smoothstep from the trailing leg's need to the leading one's), cap how fast the torso may SINK (0.016 a frame,
  swept backwards so it starts down ahead of the strike), and sweep the stride: short in front, long behind (+14 /
  -38 degrees here).
- **Stance targets are relative to where the hips actually are.** A run pitched 16 degrees forward carries the hips
  back 0.2 studs; targets written against a hip at y 0 put every strike that much further forward and dropped the
  body 0.25 on each landing.
- **A run with a flight phase and no knee** buries the swinging toe behind while the body is lowest on the next
  landing. Sweep duty, stride and swing ease together (an `outCubic` swing that leaves the ground fast) and accept
  what is left inside the shipped Walk's 0.3.
- **Face down, a limb's "forward" is the floor.** A death swung the big arm forward to meet the ground and the floor
  clamp propped the whole body up on it. On a fallen body swing the arm OUT (z) to sprawl, and search the final pose
  for arm angles that lie on the floor rather than prop it (`death_arm_search`). A body with its lean baked in
  (28 degrees) only needs ~62 more to lie flat, with the legs folding flat behind at the hip.
- **A one-shot built on the Idle's first frame, not on zero**, or its start is off the idle by the breath (0.29 here).

**The Charger's knees** (2026-09-27, after the user found the straight, knock-kneed legs goofy). The rig grew
`ShinLeft/Right` (knee, at the thigh's bottom) and `FootLeft/Right` (ankle), the legs straightened into one line
splayed 4 degrees out, and the three items above about stiff legs no longer apply to it. `legs.py` solves them:

- **A knee needs an ankle.** With the foot fixed to the shin, every bent knee tips the sole onto its heel or toe, so
  a crouch cannot stand flat. Add both or neither.
- **Solve from where the foot is.** Place the sole (midpoint, height, pitch: toe up at the heel strike, flat, heel up
  onto the toe), which fixes the ankle; thigh and shin reach it from the hip with the knee bent FORWARD, both bones
  in one plane so the knee is a pure hinge. Keep the bend between 8 degrees (a chain at full stretch pops) and 145 (a
  folded block shin buries its top in the thigh).
- **The height is designed now, not found.** A crouch (0.14 standing, 0.26 running) and a bounce twice a cycle; the
  torso only drops further when a planted foot is out of reach. Cancel what the torso's ROTATION does to the hips
  (`hip_rise`), or a run bowed 60 degrees hoists them 0.37 and straightens the legs.
- **Never plant a frame that was planted already**: the crouch goes on twice (the flinch sat 0.28 low). Clips built on
  the Idle start from its unplanted pose.
- **Crossfade legs by ankle position, not joint angles.** Blending the charge's airborne leg into a standing one by
  Euler swung the foot 0.25 through the floor; lerping the ankle target and solving keeps it above.
- **Proportions cap the lift.** This thigh is 0.88 against a 1.57 shin, so the knee barely rises; a charge's foot
  lift comes from the heel kicking up BEHIND. 1.3 studs of lift folded the knee flat; 0.9 clears.
- **The shin must end above the ankle.** A shin box reaching under the ankle pivot drove its back corner through the
  floor as soon as the shin leaned forward over a flat foot.
- **Two dips the stiff legs used to throw away now land**: the Attack's sink had to be cut to a third, or the fist
  buried itself 0.21 in the ground.
- **Hinge the knee about the body's side axis, never "toward forward".** Aiming it at forward flipped the thigh over
  whenever a swinging foot kicked up level behind the hip (forward then lies along the leg), and the wide thigh box
  jumped 2 studs in a frame. Found by the fastest-vertex-per-bone read, not by eye.
- **A retargeted loop shorter than its source has a seam.** Our 0.5 s charge is one of the two cycles in L4D2's 1.0 s
  clip, and the end of their first is not their start: the big arm jumped 1.1 studs at the loop. Crossfade their
  first cycle into the one before our start across the loop so the last frame lands on the first.
- **A clip for a bigger body is the same clip times its size.** When the Charger grew 1.3 times, every stud distance
  in the clips (crouch, bounce, stride targets, lift, sinks) went through `charger_lib.SIZE`, read off the rig; ground,
  soles and pivots are read off the rig and the `.bbmodel`, never typed in. Speeds are the game's and stay.

**A charge that runs out skids** (the user: it "stops too suddenly and without any force remaining"). The server's
`Skid` state carries the run's speed on for `StopSkid` (0.5 s), bled off evenly: 50 to 0, about 12.5 studs, still
plowing and still hitting what it meets. In the clip a planted foot moves with the body, so a planted foot IS the
skid: the front leg locked out ahead on its heel, the back one dragged on its toe, the body thrown back 26 degrees and
sunk, juddering at 13 Hz while the feet scrape, then the lurch when the feet catch and the body does not (pitch
forward, the big arm flung on, the head whipping down) before it stands. A hit still stops dead: that is the impact.

**Check a chase speed against the lord's RUN, not his walk, and work out the catch.** A lord runs by default at
14 x 1.857 = 26 studs/s; the charge was set at 1.5 times his 14-stud walk (21.2) and he outran it. What decides it is
(speed - 26) x run time + reach against the Range: at 40 over 55 studs a lord running straight away escaped from
anywhere past 25.6. It is 50 over 70 now (caught from anywhere inside the 40 Range), which is also L4D2's Charger's
speed for this size (8.2 head heights a second, 12.5-stud strides). A planted foot only covers what a crouched hip
reaches (4.5 studs here), so a fast gait gets a short stance and a long flight, and it needs the walk's sink-rate
limit: a heel landing past the hip's reach pulled the body down 0.44 in one frame.

**Checking**, before the user sees anything:

- **Measure** the fastest vertex on the whole body per frame in 0.1 s windows (§6), the planted foot's slide against
  the ground speed, how far under the floor it goes, and for an attack the release frame's speed, the recover's peak
  as a fraction of it (the Spitter's 0.28-0.34), and the mouth's world position on the release frame.
- **Render from a COPY of the file** (`save_as_mainfile(copy=True)`, then `blender -b copy.blend --python render.py`)
  so the user's scene is never touched: orthographic front, side and high three-quarter contact sheets, every frame of
  the release as a flipbook, and Blockbench's "distance 110" camera (perspective, 30 degree vertical FOV, 13.75 studs
  from the centre, raised 0.15 of that) for the hit and the death. A close three-quarter of the mouth is where the
  sac-in-the-mouth and the buried head showed; the side view hid both.
- **Never re-run `to_blend.py` on a `.blend` that has clips in it**: it rebuilds the file and deletes every action.
- **When the rig changes (new bones, a new size), use `to_blend.rebuild_live` in the user's OPEN session**
  (`runpy.run_path("tools/bbanim/to_blend.py", init_globals={"LIVE": <bbmodel>})`). It swaps the rig and body, keeps
  the file and its actions, and then every clip is rebuilt from its script. Save a copy first
  (`save_as_mainfile(copy=True)`). **Never run the headless path, or `to_fbx.build()` with its default `reset=True`,
  inside the live Blender.** It resets to an empty factory scene and unloads the MCP add-on: the session is gone
  until the user reopens the file and reconnects the add-on.
- **A clip script imports its libraries once per Blender session**: pop `charger_lib`, `legs` and `retarget` from
  `sys.modules` before each `runpy`, or an edit to them is silently not used.

**Exporting** (`tools/bbanim/blend_to_fbx.py`): opens the `.blend` and writes the rig plus one FBX per action through
`to_fbx.export` itself, no copy of the settings and no extra flip.

- **Name the copy exactly like the file** (`<scratch>/c/ZombieNest.blend`, not `nest_copy.blend`): the FBXs are named
  after the `.blend` (`ZombieNest_Crawl.fbx`), and `verify_blend_fbx.py` looks them up by that name, so a renamed copy
  exports fine and then fails to verify.
- **A new clip on an unchanged rig is one upload**: export the lot, verify the lot, upload only the new clip, and make
  its `Animation` under `Animations.Enemies.<Name>` with Tripwire's `create_instance` in EDIT mode, `AnimationId` set.
  The Nest's Crawl went in that way (Models.md §9).
- **A clip built in the live session is kept by saving the live file** (`bpy.ops.wm.save_mainfile()`), after checking
  `bpy.data.is_dirty` was False before starting, so no other unsaved work rides along. A new action with a fake user
  does not mark the file dirty; save anyway.
- A headless render or export prints "BlenderMCP server stopped / addon unregistered" on the way out. That is the
  headless Blender's own copy of the add-on; the live session is untouched.

- **Verify the FBX against the `.blend` by the SKINNED MESH** with `tools/bbanim/verify_blend_fbx.py` (run it on the
  same copy, it must print PASS), frame by frame (FBX frame `f` is source frame `f - 1`), vertices matched by index. Two traps, both of which reported a clean file as broken: Blender's FBX
  importer CONNECTS `Torso` to `Root` and a connected bone ignores its location (disconnect every edit bone after
  importing), and sampling several actions from one open file leaks state from one to the next (reopen per clip).
  Done right, all six Spitter clips came back at 0.00000 studs. The imported FBX is at the export's `global_scale`
  (0.01): multiply it by 100 before comparing, or every vertex reads off by 99%.
- **Read the upload back** (§7 above): the Spitter's Spit keyframes put the Torso 0.34 studs forward and the Jaw at
  42.4 degrees on the release key, frame 37 with the X/Z flip. Roblox spaces an N-frame clip's keys at `length/(N-1)`
  of the FBX's frames, so they arrive 1/71 s apart instead of 1/60 and the release lands ~8 ms late: the "one frame
  later" below.
- `HitPoses.LoadAsync(animation)` runs on the SERVER through `run_luau_live` too, which reads a death clip's
  `FallDirZ` and a hit clip's `AimedNames` on the uploaded asset without a client probe.

### After the import, before it works

- **Cancel the Root bone's x and z in the MeshPart's CFrame.** `EnemiesController` writes a WORLD CFrame
  into `Root.Transform`, so a body lands wherever `part.CFrame * Root.CFrame` puts it. The ground lift
  handles y; anything left on x or z is a permanent gap between where the ECS says a body is and where
  it is drawn. The Runner's Root rests at z `+0.2371` so its part sits at z `-0.2371`. ZombieBrute does
  not do this and is drawn 0.8618 studs behind itself.
- **Clear the MeshPart's `PivotOffset`.** The importer leaves it rotated 90 degrees about X. Nothing
  looks wrong, but `Model:GetExtentsSize()` is taken in the pivot's frame, so it comes back with Y and Z
  SWAPPED - and `EnemiesController.getGroundLift` is `GetExtentsSize().Y / 2`, so every body sinks two
  studs into the floor. Measured against the shipped rig: 1.6189 against the correct 3.6153. Both the
  shipped Brute and ZombieNormal carry an identity `PivotOffset`; that is the house convention.
- **Rebuild the wrapper Model.** The imported one carries its own `WorldPivot`, which cannot be cleared
  through the Studio bridge. A fresh `Model` falls back to the PrimaryPart's frame.
- Set `PrimaryPart`, and match the shipped part flags: `Anchored`, `CanCollide = false`,
  `CanTouch = false`.
- **Verify against the source, not by eye.** That the rig PLAYS the clip right, which is a separate
  question from the asset data being right (above): load every clip and check `AnimationTrack.Length`
  against the `.bbmodel`, then step one with `AdjustSpeed(0)` and `TimePosition` and compare where a
  known vertex lands against the same point through the Python FK. A residual under a frame's worth of
  travel is the probe sampling, not the file.

### An R6 Humanoid clip onto the enemy rig (the old Game place's clips, 2026-11-20)

`tools/lune/retarget_r6.luau` turns a Motor6D KeyframeSequence into one on the rig's bones. A Pose holds its
Motor6D's `Transform` in the joint's frame (C0's rotation), so the bone takes `J * R * J^-1`.

- **The rig is R6 turned half round.** It faces its own +Z with `ArmLeft` at +X; R6 faces -Z with its left arm at
  -X. Without the turn in `J` every clip plays mirrored front to back and side to side, and the first upload swung
  the attack's arm backwards. The rest pose is right either way, so only a moving check shows it.
- **Check it in ree against the original** (`tools/rig/ClipCheck.luau`, the command in its header): a real R6 rig
  plays the original, the shipped bones play the retargeted clip, and every frame prints the largest angle between
  a part and its bone. The fixed clips read 0.0 degrees through Walk, Attack and Spawn; the unturned attack read 179.
  ree simulates no physics, so the harness poses the R6 parts from each Motor6D's `Transform` itself.
- **Rotations only**, because the set plays on every body size, so a clip whose life is a translation (the old
  Spawn climbing out of the ground) loses it. An attack is retimed so its blow lands at `ATTACK_CLIP_IMPACT`.

### The one thing that stays slightly off

Roblox plays the clip about **one frame later** than the source says (16 ms). It is below perception and
well inside the jitter the damage packet already has, so it is left alone - but it is why a claw check
at the fastest frame of a strike reads ~0.9 studs out and nowhere else does.

---

## 8. First-person guns authored in Blockbench (the RevolverNew)

A viewmodel gun whose clips are drawn in Blockbench rather than ported from a mod. Everything below cost a
round trip with the player to learn; most of it is invisible in Blockbench and only shows in game.

### The pipeline, and which file is the source

- **`Assets/models/Weapons/<Gun>/<Gun>.bbmodel` is the source.** Rig, meshes and every clip live there.
- `animation/bbmodel2luau.py <bbmodel> <out>` prints `RIGS.<Gun>`; splice it over the block between
  `-- GENERATED from Assets/models/Weapons/<Gun>/<Gun>.bbmodel` and its closing `})` in `Client/Utils/GunClips.luau`. Never
  hand-edit that block. The converter decodes every bezier key back to a named easing and **fails the build
  on one it cannot name**, which is the check that a key was rewritten without re-encoding its handles.
- `animation/bbmodel2blender.py` (`blender --python bbmodel2blender.py -- <bbmodel>`) rebuilds the file in
  Blender behind the game's own first-person camera, with the game's arms. `Assets/models/Weapons/<Gun>/<Gun>.blend` is its
  output: rebuild it after an edit rather than editing both.
- Which clips the game plays and which use both hands are two dicts in the converter (`CLIPS`, `BOTH_HANDS`)
  and repeated in the Blender importer (`GAME_CLIPS`, `BOTH_HANDS`). A clip the converter does not list
  (the file's `charge`, `charge_tremble`) is a picture of code and never reaches the game.
- After a change: splice, `stylua --check src`, `selene` on the touched files, rebuild the `.blend`.
- **The draw is keyed by script, not by hand**: `animation/holsterdraw.py` writes the `pullout`'s hand keys into the
  `.bbmodel` from keyposes on the BODY (the right hip, lower torso space), taken into the eye's space so the one clip
  lands on the hip in third person and under the lens in first. A 4.5-stud gun cannot swing down through the bottom
  at the hip without going through the floor, so it is pulled forward along its line and flipped up and over, the
  Sword's draw. The rig's `EquipIsTakeOut` keeps the generic raise-in off it in both views.
- **To see what the GAME plays, both views**: `lune run animation/gameclips.luau <Gun> <json>` runs GunClips.Pose,
  equipRaise and the weapon's RigPose as they are, then places them as ViewmodelController and Firearm + HoldRig do;
  `blender -b --python animation/gameclips2blender.py -- <json> Assets/models/Weapons/<Gun>/<Gun>InGame.blend` bakes every frame
  (FP.* and TP.* bones, one action per clip, `FirstPerson` and `ThirdPerson` cameras). Measured against the
  authored `.blend`: the gun agrees to 0.00001 studs except where the game really differs (the equip's raise-in, and
  up to 2 cm on the flying rounds, where GunClips' named sine easings stand in for Blockbench's bezier handles).

### Spaces, measured

- **Blockbench's Generic format flips nothing**: `world = parent . T(origin - parentOrigin + pos) . Rz.Ry.Rx`.
  Blender's `XYZ` euler is the same product, so a bone pointing +Y with zero roll takes every key AS TYPED.
  **Not so in Blockbench 5.0.5's own preview** (2026-12-01, the Rocket Launcher's `shot` clip, Models.md section
  23): a position key of +4.5 on X moved the group 4.5 toward -X on screen. Read a group's `mesh.position` after
  `Timeline.setTime(t); Animator.preview()` before trusting a sign, and say which Blockbench it was read in.
- **Blockbench -> the gun model, in studs**: `M(p) = 0.036 * (-z, y, x)`. On screen the rig sits at
  `camera . ModelMount . T(-HandleOffset) . M`. Camera: 90 degrees VERTICAL field of view (`sensor_fit =
  VERTICAL` in Blender).
- The gun's axes: muzzle is -X, +Y is up, +Z is the gun's left and the SCREEN's left, +X is back toward the
  camera. On the hand bone (`right`): rot X rolls (+ = top leans screen-left), rot Z pitches (- = muzzle up),
  rot Y yaws (+ = muzzle toward screen-left).
- **Measure framing, do not eyeball it**: project the muzzle, hammer, grip and cylinder through the camera
  (`world_to_camera_view`) and keep them roughly inside 0.2-0.85 of the screen. That is how "kinda out of
  camera" became "the hammer sits at -0.29".

### What the player actually sees

- **The `.bbmodel`'s arm cubes are not what the game draws.** The game draws Viewmodel's own arm: a fixed
  0.64 x 1.92 stud box, hand on the marker bone, lying back toward `RigPose.Viewmodel.RightShoulder`. A
  pose that reads in Blockbench because its 4-stud arm runs off screen shows a stub in game.
- **An arm laid from the shoulder ignores the wrist.** Tip the gun and it swivels in a frozen fist. The rig
  flag `GunArmRidesBone` lays the GUN arm at the Idle pose and then carries it with the hand bone. The OFF
  arm stays shoulder-laid: turned with its bone, the short box leaves its cut end floating mid-screen.
- **Put the hand IN FRONT of the grip** (at the trigger guard), so the arm box swallows the grip like a
  fist. On the grip itself the front of the grip sticks out of the arm's end and the gun reads as standing
  on it.
- **To make a new gun feel like an old one, give it the old one's GRIP POINT, hand offset and shoulders**,
  carried through each gun's grip frame. Matching where the MUZZLE lands on screen instead reads as a
  smaller gun held further forward and turned toward the crosshair.
- **A rest-pose cant is undone with a roll on `ModelMount` about the hand, never in the keys.** Editing the
  hand bone's X moves the gun under the off hand and breaks every docking already solved.
- **A hand working at the back of an upright cylinder hides it.** That is geometry; no shoulder position
  fixes it (three were rendered).

### Clips, and the player's taste on them

- **Idle is ONE still frame.** The viewmodel's code already breathes; an idle loop breathes twice.
- **The gun's kick lives in the Fire clip** when there is one (`ViewmodelRecoil`/`WeaponTilt` `Kick = 0`),
  exactly as the ported Revolver does. The camera kick stays code.
- **Keep the gun upright; move the HAND.** A big wrist tilt reads as the gun balanced on the end of the arm.
- **A slam that closes something**: gather one way with the top of the gun leading, then swing back through
  the close and carry straight into the idle hold. Rotating the bottom one way and the top the other is
  robotic.
- **Inspects are motion, not particles** ("effects" meant flair), and they are taken with patience: each
  side held about a second, the roll to the other side limited to about 120 degrees and done TOP FIRST.
- **Author wrist poses as wrist poses**: yaw about the camera's up, pitch across the wrist, roll about the
  FOREARM's own axis (which leaves the square arm box looking unmoved), plus a move of the hand in camera
  studs, then convert to the hand bone's keys. Key a big roll every ~60 degrees, all one way, or the
  interpolation takes the short way round underneath.
- **Copying another gun's clip exactly**: pose it with a copy of `GunClips.Pose`, take its motion ABOUT
  ITS GRIP (`CF0^-1 . CF(t)`), apply that to the new gun's grip, carry hand offsets as camera-space deltas
  and a second hand in the gun's frame, solve the bones, and bake at 60 fps as smooth keys.

### Things that leave the gun

- **They leave along the chamber axis until clear**, then fall. Anything else cuts through the cylinder.
- **They keep their momentum.** A fall that starts from rest reads as the round hitting something; a rise
  after leaving reads as it being punched back up. Key a thrown arc every 1/30 s: exit speed carried on with
  drag, gravity from the same instant (`p = exit + v0 (1 - e^-k.t) / k - 1/2 g t^2`). Measured result: the
  backward speed fades 5 -> 1.3 studs/s while the fall builds 0 -> 23, with no frame that stops.
- **A throw authored for one orientation of the gun breaks when the gun is re-posed**: rounds and a
  speedloader that fell when the gun pointed up flew through the camera once it was upright. Re-aim them in
  CAMERA space after any change to the hand's motion.
- **Anything that docks** (a speedloader into a cylinder) is solved per frame in the frame of what it docks
  INTO (the crane's yoke), not interpolated between hand keys. Seat pose once, slide along the axis.
- **Solving a child's keys needs the parent's FINAL motion loaded.** The first rounds solve ran against the
  old parent flight and the rounds barely fell.

### What the engine does to it

- **A Motor6D that RESTS at exactly 180 degrees jitters in random directions** (float noise flips +180/-180
  and the engine swings through a random axis). The crane's two hinges summed to 180; resting at 178 fixed
  it. Moving through 180 is fine. Blender cannot show this.
- **A part that moves on its own needs its own part and joint.** The six rounds were one mesh; splitting
  meant reading the mesh out with `EditableMesh` in a playtest, exporting one component as FBX, uploading it
  as a Model, inserting it six times, and setting Size, TextureID, CFrame and a Motor6D per round
  (`C0 = Gun^-1 . T(At)`, `C1 = identity`). The upload arrived yawed 180 degrees against the originals;
  compare which end carries which UVs before trusting it. These parts live in the PLACE, not in Rojo.
- **A turn kept between clips is a turn about the CYLINDER'S axis** (`CylinderKeepsTurn`), applied to every
  joint under the cylinder. Applied about each round's own joint, the cylinder moves one chamber while the
  rounds spin in place.
- **A bezier key rewritten keeps its old handles**, measured for the old gap and the old values. Re-encode
  the easing of every segment touched (and of a kept key next to a new stretch) or the converter rejects it.
- Parts are hidden by scaling their bone to 0.001; the converter turns that into a `Show` track.

### Checking it in the running game

Tripwire cannot screenshot a playtest, so the game is read as numbers:

- A throwaway LocalScript in `StarterPlayerScripts` logs each part's CFrame relative to the `Gun` part every
  other Heartbeat. Give the gun with `WeaponsCore.AddWeaponToEntity` and draw it with `EquipService.SetSlot`
  from `run_luau_live`; start a reload with `Network.Server.Weapons.Reloading.FireAll(instanceId, 6)`; press
  F with `simulate_keyboard_input`. Log for the whole clip at fixed steps, since the clip starts a network
  hop after the trigger. Delete the probe afterwards.
- To tell bad data from a runtime problem, replay `GunClips.Pose` offline on the same clip: smooth offline
  and jittering in game is the engine (the 180 case above).
- The playtest sometimes never registers a server peer. Stop after two tries and say so.

---

## 9. A held tool driven by baked clips (the pack)

The pack (`Data/Tools/Backpack`, `Client/Controllers/PackController`) is the first TOOL whose hands are
animation rather than a mount and two fixed grips. Its clips are keys in Python (`animation/packclips.py`),
viewed in `Assets/models/Tools/Backpack/Backpack.blend` and baked to `Client/Utils/PackClips.luau`. It took six rounds with
the player; everything below is what those rounds cost.

### What a clip is, and why it is not a rig

A held tool is one welded model the viewmodel re-frames onto the camera, with two fixed-length box arms laid
from the shoulders to wherever the hands are (`Viewmodel.PlaceArm`). So a clip is five things a frame and
nothing else: **the model in CAMERA space, the moving part's angle (the lid), the camera's pitch, and both hands
in camera space.** `ViewmodelController.SetHeldPose(fn)` hands the viewmodel over to such a clip: every frame it
asks `fn(frame, dt)` for the model and both hands in world space, `frame` being the camera with the sway, bob and
landing on it, and nil gives the frame back to the ordinary hold. **The clip's first and last frames ARE the
tool's resting hold, number for number** (`RigPose.Viewmodel` = the clip's `HOLD_*`), so the viewmodel draws the
idle on its own between clips with no seam.

- **Author in AIM space, bake in camera space.** "It goes down and the view follows it" is two motions in the
  world. The keys are written against the untilted aim; the bake takes the tilt back out, so the game does one
  multiply (`camera * pack`).
- **Hands are weights between holds**: on the side grip, on the lid, or FREE in camera space, the rest of the
  weight going to free. A hand moving between two holds lifts on an arc (`REACH_ARC`), most at an even split.
- **Start the clip's clock inside the pose callback**, so a clip begins on the first frame it is DRAWN. A model
  still replicating in otherwise spends its equip unseen.
- **Left-handed variants are the right ones MIRRORED by the script** (`mirror`: x -> -x, yaw and roll negated,
  the hand channels swapped). Never author a side twice; the two drift apart.
- **Check every seam in numbers**: each open ends exactly on its opened still, each close starts there, each
  equip, inspect and close ends exactly on the idle. The script's own check printed 0.0 for all of them.
- **The tool is usable the moment it comes out**, as a gun fires off its draw (the player asked for it): the use
  button and the inspect key CUT into the equip, and the use button into an inspect. A cut starts the new clip
  from the pose on screen and blends into it on `1 - (1 - u)^2`, **timed by the distance**: a fixed 0.22 s cut
  early, with the pack still over the shoulder, threw it at 0.53 studs a frame against the equip's own 0.31.
  Timed so the blend's peak (twice its average on that ease) is the equip's own, every cut peaks at 0.30 and the
  longest runs 0.39 s. Measure a cut offline off the evaluator at several cut times before shipping one.

### Smoothness: what "snappy" and "robotic" were, measured

- **A snap was a hand going from one hold to another in eight frames.** Measured as the hand's own on-screen
  movement per frame while it is not locked onto a hold: the grab the player saw at frame 31 was **1.15 studs a
  frame**; the fixed one is **0.108**. `--report` prints it for every clip, and flags any weight that changes in
  under `REACH_MIN` (0.28 s). Strikes (a flick, a yank, a swat) may run 0.2-0.27: there the hand is travelling
  with the thing it threw.
- **The default curve is `smooth`: Catmull-Rom in TIME, held MONOTONE (Fritsch-Carlson).** Separate eases per
  segment step the speed at every key. Plain Catmull-Rom overshoots: `InspectTurn` keyed its yaw at 58 and the
  curve ran to **66.6** and swung back, which the player called a shake. With the slopes held monotone the curve
  never passes a key, so every overshoot in a clip is one that was keyed.
- **A hand letting go starts free from EXACTLY where its hold had it** (read off the evaluator at the release
  time, never typed in). A release toward a fixed point was a hand dragged across the screen.
- **A lid resting SHUT can only bounce, never ring**: a ring swings below its rest, and below 0 is the lid going
  into the body. `bounce()` hops above the seat and falls back (outQuad up, inQuad down).
- **The player's taste on the pack, stated once**: the hand that opens the lid HOLDS it the whole time it is open
  and closes it, like a hatch pushed open and held (a hand that let go and dropped to the rim read as robotic);
  no push-back before the close (it lifted the hand and read as a hitch); no press at the end of it.

### The box arms decide a lot

The arm is a fixed 1.92-stud box laid from the hand back toward its shoulder. **A hand about 2.5 studs or more
from its shoulder puts the arm's near end at the camera, and it fills a third of the screen.** Measure where a
hand lands on screen before keying it (`--report`'s "highest hand"): the lid's near lip rode up to +0.55 of the
screen when open; its side, half way back to the hinge, sits at +0.27. Sweep the candidate holds and pitches in
the script's own projection rather than guessing: tipping the pack AWAY was the obvious fix for a high hand and
measured WORSE than tipping it toward the eye.

### The camera's pitch is held, never laid on

A pitch written onto `Camera.CFrame` is read back as aim by the PlayerModule and stays there
(CameraController's cosmetic-motion note). So the pitch plays only while the view is HELD
(`CameraController.HoldLookAt(target, 1e4)`: an ease rate that high lands exactly on the clip every frame), and
only for the open, the opened still and the close. The equip and the inspects keep their few degrees of pitch in
the file and drop them in the game: taking the camera off a walking player for them costs more than they give.

- **Release the hold in Heartbeat, never inside the viewmodel's PreRender.** The close ended inside the pose
  callback, after the camera had been placed for that frame; `ReleaseLook` put the raw camera on it on the
  spot, and that frame drew the arms and the pack against a camera that had moved under them - a one-frame jump.
- **While a hold owns the camera, the aiming mouse delta reads zero** (`GetAimingMouseDelta`). The pointer is
  not turning the view then either, and the viewmodel's look sway went on swinging the arms off it.

### Engine facts this cost

- **A weak-keyed table of Instances can lose its entries while the Instances live.** The lid's rest offset was
  cached in one; the Luau object for the joint was collected mid-open, the next frame read the already-turned
  C0 as the rest, and the lid came home half a stud out of place (C0 jumped from (0, 0.535, -0.724) to
  (0, 0.048, -0.597) at the same 95 degrees). Hold one plain reference to the thing in the hands.
- **EquipService's `Turning` joint pivots at the part's CENTRE** (`C0 = rest position`, `C1 = rest rotation`
  inverse). A lid turns about its HINGE, so the client writes `C0 = T(hinge) * R * T(rest - hinge)` and skips
  the write when the angle has not changed. The write is local, so other players see the lid shut.
- **Driving it from Tripwire**: give the tool with `EquipService.GiveTool(entity, HotbarCore.PackTool)` from
  `run_luau_live`; a click at the screen centre opens; `ButtonR2` closes (`ButtonB` is bound to the core UI and
  refused, and a simulated click did not fire PackUI's CLOSE). Log the lid's C0 and the screen's window size
  from a probe, printing on change only.

### What everyone else sees: the same moves on his body

Every first-person clip has a third-person twin of the same name and length (`packclips.py`'s THIRD PERSON,
baked to `Client/Utils/PackBodyClips`, played by `Client/Tools/PackHoldClient`), started on our own body as
PackController starts the first-person clip and relayed to everyone else (`Equip.PackMove` -> `PackMoved`).

- **It is not a Roblox Animation.** Every lord wears the same R6-shaped body (`blockyBody`), so the clip is that
  body's pose, baked: the torso's lean and the head's turn (laid on the Root's and Neck's rest, so the walk
  still plays on the legs), the pack in upper torso space (the ToolMount's C0), the lid, and each UPPER ARM's
  place and turn, written through the shoulder's Transform with the elbow and wrist straight.
- **It moves like R6** (`packclips.py`'s R6 BODY). Nothing bends inside a block: no Waist, elbow, wrist or knee.
  The torso is one block leaned about the lower torso's centre, each hip turned back so the legs stand where they
  were and the gap opens at the hips. An arm is aimed from its shoulder at its hand target, then shaped by what
  the player asked for, round by round in Blender:
  - an arm held forward had its back end out through his back: it is brought up to 0.5 out in front after it is
    laid (before, the slide back into the shoulder undid it), less the more the target already pulled it off
    the shoulder (added on top of the opened pack's own slide, it stood a stud off his body);
  - aimed all the way in at a grip, its back end flared out past the shoulder: it turns only half the sideways
    offset, so the arms stay near parallel with the hands on the outside of the pack;
  - it sat too high: a forward arm is lowered 0.2;
  - and the PACK goes where the hands took it (the holding hands' shift averaged), or it ends up on the
    forearms.
  The pose the player approved is the `ThirdPersonR6` preview; the bake was checked against its every bone key.
- **Author in body space** (the upper torso's rest frame) and let the bake take the lean back out, so a
  leaning chest brings his shoulders to the pack instead of carrying the pack off.
- **Judge it on the R6 body**: `animation/rigs/R15.blend`'s part meshes (MrXen0's rig; within 0.06 of the R6
  body's blocks) in `Backpack.blend`'s `ThirdPerson` scene, posed by `tp_body` (§10). `--report-body` prints how
  far each arm leaves its shoulder and how deep the pack goes into him.
- **The pack is two studs tall and an R15 arm reaches 1.77**, and that decided most of it. The inspects keep
  about half the first-person turn and hold the pack further out, with the chest turning after it (a turned
  pack in front of the chest either put its corners through him or its far grip out of reach). The lid's hinge
  is its far edge, so an open lid stands a stud past the pack: he leans over it, the pack comes up his front
  tipped toward him, and the hand on the lid still sits at shoulder height, which is simply where a bag that
  size puts it. The lid's run past open is cut to 35% of the first-person one (it pulled the hand off it).
- **Check the head, not just the chest, and put the MOUTH on his gaze.** Held low and close with him leaned
  over it, the open pack's black mouth faced his upper chest while his eyes looked out past it. Raised to his
  face and tipped up at it, the open lid's free edge went into his forehead - which the head check first MISSED,
  because it sampled only the lid's top face: sample a moving part through its whole thickness. What reads sits
  between: held out 1.6 studs, tipped 40 degrees at his face, the torso leaning 8, and it tips up at him only once
  the lid is open (and back before it shuts). Gaze 22 degrees off the mouth, the mouth 24 off his eyes, the lid 0.1
  clear of his head, which is as close as an R15 arm's reach lets a pack this size come. The head's look is aimed
  from his EYES, not his neck (aimed from the neck it missed a near mouth by 40 degrees). `--report-body` prints
  the gaze, the mouth and the head clearance. The over-the-shoulder haul still brushes the head (0.05).
- **He goes down WITH the push.** A head and chest that bowed once the lid was already open read as not quite
  human; the lean and the look now arrive together with the lid, and the pack tips up at him as it lands.
- **The pack is worn on his back whenever it is not in his hands** (an Accessory, Models.md §2), and the
  third-person equip starts exactly there: the hold's first pose is taken off his own `BodyBackAttachment` and
  blends into the clip, so a scaled avatar's hand goes back for the pack where it actually hung.
- **Nothing is scaled to the wearer any more.** It was, while avatars differed (their arm against the stock R15's
  1.77); with every lord on the R6 body the ratio was a constant 0.9 that shrank every clip, and the baked arms
  are the body's own pose.
- **Our own lid is written by the third-person hold too**, for the over-the-shoulder view, where the first-person
  clip never runs and the lid used to stay shut. In first person PackController writes it again in PreRender,
  EVERY frame (a skip-if-unchanged there let the other writer's angle stand), and both read the rest off
  `PackHoldClient.LidRest`, which the first to see the joint stores on it.

### Doing the next one: a third-person twin for a held item's clips

In order, with the step that cost a round with the player named:

1. **Author it beside the first-person clips, one evaluator, same names and lengths** (`packclips.py`'s THIRD
   PERSON). Derive what only turns in the hands off the first-person clip (`turn`, `push`); author the equip and
   anything that changes what the body does (the open) by hand.
2. **Judge it on the R6 body** (`animation/rigs/R15.blend`'s part meshes posed by `tp_body`, the torso one block,
   every limb straight) in a scene of its own, from where another player stands, never through the
   first-person lens.
3. **Check it in numbers before looking** (`--report-body`): how far each arm leaves its shoulder, how deep the
   item goes into the chest and legs, how clear of the
   HEAD it stays (sample a moving part through its whole thickness, not a face of it), and for anything looked
   into, how far the gaze is off it and it is off the eyes.
4. **When the numbers fight each other, sweep, do not nudge.** A throwaway script that imports the evaluator,
   overrides one clip's keys over a grid (height, distance, tip, lean, look) and filters on every check at once
   found in seconds what four rounds of hand-tuning did not, and showed when a thing could not be had at all
   (the pack aimed at the eyes AND in reach AND clear of the face needs a longer arm than an R15's).
5. **Aim looks from the EYES and time them WITH the action.** A head that turns after the thing it looks at has
   arrived reads as not human; one aimed from the neck misses anything near.
6. **In the game**: the baked upper arms through the shoulders' Transform every frame (the Animator rewrites
   them), the lean on the Root's REST (hips turned back against it) and the look on the Neck's, a move relayed as
   its index in the clip list, the item written by every viewer (ours too, for the over-the-shoulder view), and a
   hold that starts from where the item was worn. §10 has the R6 rules and the order to work in.

### Blender facts this cost

- **A second scene does not animate in the background.** `scene.frame_set` on a scene that is not the window's
  evaluates nothing, and `blender -b` has no window: render a scene headless from a copy of the file with the
  other scenes deleted.
- **Objects loaded from another .blend have no matrix_world** until they are linked into a scene with their
  armature and the view layer updated. And they arrive RENAMED where a name is taken (the first-person scene's
  `RightHand` empty made the R15's hand `RightHand.001`): map them by the names asked for, not the names they get.
- **An armature's `matrix_world` set before it is in a view layer does not stick; set `matrix_basis`.**
- **Rebuild in the user's live session over the Blender MCP** with `runpy.run_path(packclips.py)`, then point
  the window at the scene (`window.scene`) and save; a file rebuilt headless is not what an open session shows.
  But `build_blender` DELETES every object, action and the ThirdPerson scene first: never run it (or save) while
  the player is judging a preview in that session (§10).

Models.md covers the model under all this: the bake, the lid cut, the import's half turn, and the worn copy.

---

## 10. Third-person clips on the R6 body

Every lord wears the same R6-shaped body on an R15 rig (`Shared/Utils/blockyBody`, parts from
`ReplicatedStorage.Models.R6Body`), so a third-person clip is posed like R6: **nothing bends inside a block.** The
pack (§9) was the first held item done this way, and it took five rounds with the player, two of them spent
undoing work the player had not asked for. What follows is so the next one takes one or two.

### How to work with the player on it

1. **Preview in Blender first, change nothing else.** Build the new pose as a SEPARATE scene in the player's open Blender session
   (a full copy of the existing one, its own actions under a new prefix, e.g. `ThirdPersonR6` / `R6Body*`), from
   a scratch script that imports the evaluator. Do not touch the repo, the game, or the existing scene, and do
   not save the `.blend`: it is a test the player must be able to walk away from.
2. **Iterate on the preview only**, one ask at a time, and apply each ask to EVERY clip, not only the one in the
   screenshot (the player said "check if this happens in other actions too" and meant it every time). Before changing a
   number, measure the thing the player pointed at over all the clips (a small offline probe on the evaluator) and quote
   those numbers back.
3. **"Add them to the game" means THE PREVIEW, AS IT IS.** Move the preview's maths into the repo (same
   constants, same order of operations), bake, and prove it: read every bone key back out of the preview's
   actions and compare (the pack: 15,792 keys, worst 0.000000 studs, 0.03 degrees, which is float storage).
   Never re-derive the pose from the game's own systems (HoldRig's arm, the R6Body attachment numbers) and never
   rebuild the preview from the game: that was done once, it looked different, and it deleted the scene the player had
   approved.
4. **Leave the player's Blender alone while porting.** If the builder in the repo changed, say so and do not run it.

### The R6 rules the player chose (all measured on the pack, `packclips.py` R6 BODY)

- **The torso is one block**, leaned about the lower torso's centre (`HIP`, y -1 in upper torso space). No Waist
  bend.
- **The legs stay standing**: each hip turned back by the same lean, so the gap opens at the hips, as an R6 one
  does. No knee.
- **An arm is one straight block** (upper arm, lower arm and hand moved as one; elbow and wrist at rest), and it
  may leave its shoulder: the player said so explicitly ("you don't have to be strict on having them exactly unified on
  the shoulders"). Its pivot is half a stud under its top (y 0.25), the hand's centre 1.3 below that.
- **Aimed from the shoulder at the hand's target**, then corrected, each for a complaint:
  - slid along its own line toward the target, at most 0.3 back INTO the shoulder (`MAX_SLIDE_IN`); past that
    the hand goes on into the item;
  - **forward**: an arm held forward had its back end out through his back. It is moved up to 0.5 out in front
    (`ARM_FORWARD`, scaled by how far forward it points, so a hanging arm stays put), AFTER the slide (applied
    before, the slide undid it and the equip looked unchanged), and less the more the target already pulled it
    off the shoulder (on top of the opened pack's own 0.54 slide it stood a stud off his body: "almost
    detached");
  - **not flared**: aimed all the way in at a grip, the back ends swung out past the shoulders (x 2.0-2.26
    against a rest of 1.5). It turns toward only half the sideways offset (`ARM_LATERAL`), so the arms stay near
    parallel with the hands on the outside of the item;
  - **not too high**: a forward arm is lowered 0.2 (`ARM_DOWN`, scaled the same way).
- **The item follows the hands.** Once the arms move, the item must move with them (the holding hands' shift
  averaged, weighted by how much each is on it), or it ends up on the forearms. A one-handed haul off the back
  does not count, so the equip still starts where the item hangs.

### What the game does with it (`PackHoldClient`)

- **Bake the pose, not targets.** Each frame carries the lean, the neck's turn, the item's CFrame, and each UPPER
  ARM's centre and turn, all in upper torso space. Nothing is aimed or solved in game, so it cannot drift from
  Blender. Nothing is scaled to the wearer either: every lord has the same body.
- **Arms through the shoulder's `Transform`**: `Transform = C0^-1 * upperArm * C1` (Motor6D C0/C1, or an
  AnimationConstraint's two attachments, `HoldRig.GetJointFrames`), elbow and wrist `Transform = identity`.
  Written EVERY frame, in PreSimulation: the Animator puts its own pose back on them each frame. Work the
  Transform out only when the pose moves and write the stored one.
- **The lean on the Root's REST** about the lower torso's centre: `rest * T(-rootAt) * lean * T(rootAt)`,
  `rootAt` being the lower torso's `RootRigAttachment` (0, -0.25, 0 on the R6 body, which puts the Root on the
  hip line). Hips: `lean^-1 * hipRest`. Put all three back when the item leaves his hands; the arms need
  nothing put back.
- **Left-handed clips are mirrors** (x -> -x, a turn's y and z negated, the arms swapped). Check the mirror is
  exact before relying on it (the pack's was 0.000000).

### The R6 body's numbers (read off `ReplicatedStorage.Models.R6Body` in edit mode)

Upper torso space, the upper torso 2 x 1.5 x 1, its top at +0.75: shoulders (+-1, 0.25, 0), neck (0, 0.75, 0),
waist (0, -0.75, 0); the lower torso's centre at -1 with its Root and hips 0.25 below it ((0, -1.25, 0),
(+-1, -1.25, 0)). An arm's upper arm centre is half a stud out from its shoulder attachment, and the whole arm runs
0.7375 to -1.2617 (upper arm 0.975 tall, lower arm 0.775, hand 0.25). `rigs/R15.blend`'s meshes are within 0.06
of these, so Blender draws the same blocks.

### Tools this cost

- **Tripwire's `run_luau` is Open Cloud and has no execution scope on this place** (403), and `run_luau_live`
  needs a playtest. To read a model in edit mode use `get_instance_children` and `get_instance_properties` on
  each attachment.
- **Blender 5 actions are layered**: `action.fcurves` does not exist. Read keys with
  `bpy_extras.anim_utils.action_get_channelbag_for_slot(action, action.slots[0]).fcurves`.
- **`bpy.ops.scene.new(type="FULL_COPY")` of the body scene** gives a preview with its own rig to key; its
  objects come back with `.001` names.
- **Render to compare, from where the player looks**: `render.opengl(view_context=True)` through the scene camera, moved
  to his side (x -7), front (y +7) and behind, and tiled with `magick montage`. The player's screenshots are side and back
  views, so check those, not only the watcher camera.
- **A generated table of long rows**: wrap it in `-- stylua: ignore start` / `-- stylua: ignore end`, or StyLua
  puts every number on its own line (PackBodyClips was 12,387 lines without it, 486 with it).

---

## 11. A melee weapon's baked clips (the Sword)

`animation/swordclips.py` authors the Sword in both views (`Assets/models/Weapons/Sword/Sword.blend`) and bakes two files:
`--luau` -> `Client/Utils/SwordClips` (the first-person draw, inspect and parry; the swings stay ToolSwingAnims')
and `--luau-body` -> `Client/Utils/SwordBodyClips` (every clip on the R6 body). `Client/Utils/MeleeClips` plays both;
MeleeWeapon only picks the clip and the time. What either body player does to the joints (the lean on the Root, the hips
turned back, the look, the arms through the shoulders) is `Client/Utils/BodyPose`, shared with the pack's
`PackHoldClient`; a still pose (the idle) is laid once, not every frame, as the pack's carry already was.

- **Third person is derived from first person.** A body clip is the first-person move laid on the body's hold, with only
  the chest, head and a free hand keyed per clip (§10's R6 rules). The player's asks that shaped it: two hands like first
  person; placed like the game's own hold (`WeaponRigPoses.BodyMount`: out on his right, well in front), arms allowed off
  the shoulders for it; a pierce that goes forward point first (the chest must not carry it); and a parry that is a
  simple, fast stroke from the bottom to the top (three variants were tried, and a guard that stopped, got knocked back
  and shoved out was rejected: one rising deflect, named Parry, is what stayed).
- **A swing thrown at another speed is stretched onto its clip a part at a time**: the baked `Strike` marks where the
  strike ends, so the strike maps onto the strike and the recover onto the rest (`MeleeClips.SwingTime`). The heavy's
  draw is sampled at the charge's alpha; other players only ever see its release (the relay carries no draw).
- **The draw starts where the sword hung.** `Data/Weapons/Sword.luau`'s `Worn` is the body draw's first frame in BODY
  space off `WaistCenterAttachment`: the draw opens with the chest turned 56 degrees toward the hilt, so its first frame
  in torso space puts the sword in front of his belly. From a released body the clip blends the turn in
  (`FROM_REST_SECONDS`) rather than snapping it.
- **First person**: the draw and the inspect own the hands (`ViewmodelController.SetWeaponHeldPose`, a slot of its own:
  the pack keeps `SetHeldPose` for the whole session); the parry rides the guard's held-pose channel as moves, so the
  block's ring and freeze still lay over it. Anything the player does cuts a clip, handing its pose to the attack.
- **The inspect has its own relay** (`Weapons.Inspect` / `Inspected`), so every screen plays it; the parry needs
  nothing new on the wire, since a weapon has one.

---

## 12. A structure's clips (the Nest)

`Assets/models/Enemies/ZombieNest.blend` holds Idle (4.0 s loop), Crawl (1.2 s loop, its walk), Spawn (1.7 s, its
attack), ReceiveAttack (0.6 s) and Death (1.2 s). They are functions of time in
`Assets/models/Enemies/refs/nest_anim/nest_clips.py` over `nest_lib.py` (curves, baking, measuring and the hole check),
rendered by `render_nest.py`. In the live session: `runpy.run_path(".../nest_clips.py", run_name="nest_clips_live")`
(any name but `__main__`, so its headless branch stays off), pop `nest_lib` from `sys.modules` first, then call the
returned `build([...])` and `measure([...])`. A structure is not a body, and most of §1-§6
assumes one; what changed:

- **Author in the user's LIVE Blender session**, over the MCP in the open file, as §7 says. The Nest was built headless
  into a new `.blend` because the open session held unsaved work on another file, and the user did not want it that
  way: ask them to save or switch instead.
- **The mesh has holes by design, so check every frame for them.** The generator culls hidden faces (Models.md §7,
  "Triangles"), including every face lying on the ground. `nest_lib.hole_check` samples each culled face on a 0.25
  grid per frame and asserts it stays inside another posed box (or no higher than it rests, for a ground face). Run
  it on every clip before looking: 0 face-frames on all four.
- **What that check makes a rule**: `Body` NEVER RISES above rest (every ground face would open a gap under the
  mound), and a Body lean needs a sink under it, `sink = r * sin(lean)` for the footprint's reach `r` (2.1 studs about
  X, 2.2 about Z), so the lean rocks over the edge that stays down (`nest_clips.body_pose`). The Jaw, Mouth, Arm and
  pods may use their whole joint guard (`JOINT_SWING`) freely.
- **A mouth that is one bone cannot open.** The Nest's lips, teeth, tongue and throat were all `Mouth`, which can only
  lurch or tip; it got a `Jaw` (lower lip, lower teeth, tongue) and the clawing arm an `Arm` before any clip was keyed
  (Models.md §9). Ask before re-rigging: the user decides.
- **A gape tips the maw UP-forward.** Pitching `Mouth` forward on the release brought the upper lip down over the
  opening and drove the dropped lower lip into the skirt: from the survivors camera it read as a slot, not a mouth.
  The wind-up clenches it down a little (-4) and the release throws it up and out (+14) as the Jaw drops 27; the eyes
  in the throat are then what shows.
- **Measure, then trust the stop line less on a mound.** Whole-body speed per 0.1 s window is still the read (§6), but a
  mound's farthest moving point is a 1.6-stud arm and a jaw, so a charge built from the body alone sat at 0.02-0.04
  studs a frame. Give the charge a limb with reach (the Arm hauls up and out, then slams down on the release), and
  keep the strike out of `inCubic` over six frames: that put ~40% of the jaw's travel in one frame (0.59 studs); an
  `inQuad` over eight peaks at 0.28.
- **Its hit leans BACK** like every hit clip (EnemiesController's re-aim assumes it) and carries no displacement:
  `HitReactPush = 0` and `HitReactLean = 0` in its data, or the renderer's give-ground slides and tips the debris.
- **Its death caves in rather than topples.** It screams, shudders and sinks 0.33 studs with a 5-degree slump
  forward. A structure is never turned toward the blow (`TEnemy.Structure` skips the corpse turn, which spins the whole
  model, debris and all). The sink is capped by what stays on Root: a beam buried in the flesh was left floating in the
  air, so it moved onto Body.
- **The release frame is data**: Spawn's is f58 (0.967 s, `Attacks[1].Delay`), the mouth there is 2.04 studs out
  front (`Brood.Mouth`). Read back off the upload it lands on the key at 0.976 s (102 keys spaced over 103 frames,
  §7's one frame late), with the Jaw at +27 degrees: Blender's -27 through the X flip.
- **Crawl (1.2 s loop, 2026-09-28) is stick-slip over a constant slide.** The server moves Root at a flat 4.5 studs/s
  (the data's `BaseMovementSpeed`; authored at 3, raised when the root spot moved a whole tile clear of the fog) from
  the murk to its tile; the clip surges the Body 0.52 studs ahead of Root on the heave (rears back 3.5, lurches to
  -4.5 with the front sinking) and lets it lag back on the drag, so the mass's speed over the ground swings 3.1 to
  8.0 studs/s. The arm can't reach the ground (its hand is 2 studs up), so it claws ahead through the gather and rakes
  back on the heave, and the maw gasps on each lurch. The debris rides Root, so it is dragged along under it. Springs
  run three laps and the last frame is the first: seam 0.00000. `CRAWL_SPEED` in `nest_clips.py` must match the data.
  It plays as the data's `WalkAnimation`: the client runs the walk track whenever a body's position changed between
  packets, so a structure that moves needs nothing else on the client.
- **What the server does around the clips** (enemiesUpdateServer's Structure branch, WaveService's "Where a structure
  roots"), measured in a playtest:
  - **Every Nest crawls, wherever it was put** (a wave's or `enemy spawn Nest`): `WaveService.RootStructure` gives it
    a spot, `Components.RootAt`, and it crawls there in a straight line facing where it goes. Rooted in the murk, where
    it used to stay, no lord could reach it.
  - **The spot is a tile from the fog**: on battlefield inside the wall, with nothing built there, on a tile whose four
    neighbours are walkable (bought land counts, the fog may touch at a corner). Asking for all eight neighbours, or
    for 30 studs to the nearest fog, failed every tile the ROUND wall clips at a corner and sent Nests 80-110 studs
    deep; this roots them 50-70 inside the wall. Work such a rule out in code first: at the closest line the field is
    only two tiles deep, and one tile passed the eight-neighbour rule.
  - **Never inside another**: a tile's middle first, then four spots 9 off it on the diagonals, each at least 12 studs
    from every claimed root, and the straight crawl to it no closer than that to one either. A spot off a middle
    beside another Nest lost to a free middle further off: two 12.7 apart in one tile read as one clump.
  - **It faces the Core, and the arena's middle when the Core is not lit**: `CoreService.GetCorePosition` is nil while
    the Core is dormant or out, and holding the spawn yaw left the Nest facing yaw 0, due north, straight into the fog.
    It turns there at 90 degrees a second after the crawl and broods only within 5 degrees of it.
  - **What it brings out looks where it looks**: the body is born on the Nest's yaw and held there through its
    `TEnemyBrood.Hold` (`Components.HoldYaw`, read only for bodies at speed 0, so walkers pay nothing), and the client
    seeds the newborn's yaw from the Nest's in `Brooded`, since its first yaw would otherwise wait for the next packet.
    Every server tick recomputes a walker's yaw toward its target, so anything that should face some other way for a
    while has to be held there, not just spawned that way.
- **Rig facts, off the rig**: bone frames are `x = world X, y = up, z = back`, as on the Spitter. Body `+x` tips its
  top back, `+z` to its own left; `Jaw` `-x` drops it; `Mouth` `+x` tips the top back and the bottom forward; `Arm`
  `+z` leans it further out. A rig faces its own `+Z`, so in game its forward is `-LookVector`.

---

## 12. Measured against Left 4 Dead 2's infected

Left 4 Dead 2 is installed for STUDYING its infected (never shipping them). Every special and the common infected
were measured bone by bone; the full tables, per-infected numbers and re-run scripts are in
`Assets/models/Enemies/refs/l4d2_study/FINDINGS.md` (local only, Assets is not committed), and the memory note
`reference-l4d2-animation-study` says how the files are read. H below is the body's head height as it walks.

**Locomotion**
- Cadence decides walk against run; speed comes from the stride. Walk: a step every 0.48 s, stride 1.1-1.5 H, feet
  down 0.47-0.58 of the cycle. Run: a step every 0.26 s, stride 2.1-2.5 H, feet down 0.28-0.33 (a flight phase).
  A charge keeps the run's cadence, doubles the stride and leans about 28 degrees further.
- A straight leg swings about ±29 degrees walking and ±30 running. The body bounces 5-8% H twice a cycle, lowest
  about 0.3 of a step after the foot lands (a brute's run 17%). With no knees that bounce is the torso's height.
- Shoulders twist ±13 degrees walking and ±21 running, the right shoulder ahead as the left foot lands; arms swing
  ±19 / ±42 against the legs. A heavy arm is carried still. Heads nod 1.6x the torso, except a brute's, which is
  locked (that is what reads as heavy).

**Attacks**
- The fastest hand comes at about 41% of the clip; the strike lasts about 0.23 s and the recover about three times
  that. The damage frame is one frame after the fastest frame.
- The wind-up is a cocked pose reached fast and held 1-3 frames: shoulders turned 20-90 degrees away, the hand
  behind the pelvis. Whole-body blows wind up for 0.57-0.87 s.
- The chain runs hips, chest, then arm, compressed: hips peak about 67 ms before the hand, chest 50 ms, and the arm
  segments together. The shoulder line turns about 66 degrees into the blow.
- Ranged attacks release on a HEAD move, not a hand (the spit on a head whip riding a torso lunge after a 0.13 s
  rear-back), and the body keeps folding after the release.

**Hit reactions, deaths, idles**
- A flinch: the head snaps back first (24 degrees at 0.17 s), the torso follows (28 at 0.30 s), home by 0.67 s, feet
  never step. A heavy body leads with the torso instead.
- The specials have no death clips (ragdolls); commons play 0.3-1.2 s starts and hand off mid-fall, so we author
  the rest of the fall.
- Fighters breathe every 1.1-1.5 s, heavy bodies every 2.7-4.6 s, with 7-13 degrees of torso pitch on a hunched body.

**What does not carry over to our rigs**
- No knees (every rig but the Charger's, which grew knees and ankles, §7): no foot lift or heel kick. Clearance
  comes from the bounce and, running, the flight phase. With knees, measured on their Charger: 22-49 degrees bent
  standing, 12-70 walking, 0-134 charging, the swinging one folded right up.
- No pelvis: the legs hang off the torso, so torso roll lifts one hip and drops the other. Keep torso yaw within
  about ±8 degrees and roll within ±5 on anything with feet down (the Charger's charge took 15% of their roll), and
  put the rest into the arms and head.
- No elbows: a straight arm's hand speed is its angular speed times its length (8 H/s is about 1100 degrees/s for an
  arm 0.4 H long), so reach comes from starting the arm further back, not from extending it.
- Their lean and twist are offsets from their own hunch; ours is baked, so apply the swings on top of it. Retarget by
  DIRECTION (`Assets/models/Enemies/refs/charger_anim/retarget.py`): the lean absolute, the twist and roll as the change
  from their walk, the arms as absolute segment directions.

---

## 13. A boss's clips (the Bloater)

`Assets/models/Enemies/ZombieBloater.blend` holds twelve clips in two sets, authored in
`Assets/models/Enemies/refs/bloater_anim/bloater_clips.py` over `bloater_lib.py` (forward kinematics, curves, the hole
check, all plain numpy, matched to Blender to 1e-6 studs, so `python3 bloater_clips.py measure` checks every clip
offline). Bake them into the open file with
`runpy.run_path(".../bloater_clips.py", run_name="bloater_live")["build"]([names])` (pop `bloater_lib` and
`bloater_clips` from `sys.modules` first). `rest.json` is the rig's rest pose dumped once and `bloater.json` the
generator's cubes, both copied from the build; redo them if the model changes.

- **Two lives, one rig, and the ground is Root's plane in both.** Hanging (Idle, Drift as its walk, Vomit, Burst,
  SacPop, ReceiveAttack) its toes are at Root and the game lifts Root to the hover height; Crash goes from the hanging
  rest to the crawl rest; crawling (CrawlIdle, Crawl as its walk, CrawlVomit, CrawlReceiveAttack, Death) its gut lies
  on Root's plane. So the game picks the idle, walk, attack and hit clip by phase: the hanging Idle or ReceiveAttack
  played on a crashed body lifts it back into the air (HitPoses writes every bone).
- **It cannot crawl upright.** The arms are 4.2 studs and on its bottom the shoulders stand 6.3 over the ground. Lying
  face down at 88 degrees they stand 3.2 up and a fist plants from 2.5 behind the shoulder to 2.9 ahead, so it crawls
  on its face. Face down its mouth points at the ground; the head turns back up 58 (60 is the most before it goes
  deeper into the gut than at rest), and its withered legs stick out of its back end 4.5 up, hanging limp at 32 (the
  right thigh's culled top opens past 40: the leg joint guard is the default 30).
- **A hanging body turns about the sacs** (`PIVOT_HANG`, 8.5 studs up), so a sway swings the feet, not the head. The
  Vomit and the hit turn about its own middle: pitched about the sacs, the retch swung the feet 5 studs in 8 frames.
- **A crawling torso's height is solved, not keyed**: every frame it is set down so its lowest vertex sits on the
  floor (`lying`), which rolls the gut on the ground whatever the pitch and roll.
- **A planted fist is an IK target** (`solve_arm`: the arm's pitch and roll and the elbow, damped Newton). Under the
  shoulder a folded arm cannot reach down 2.7, so the fists plant 1.2 outside the shoulders' line (0.35 slid 0.8 studs
  a frame). Three angles for one point has more than one answer: an arm arriving from a fling landed on the mirrored
  one, 0.97 off the rest, so a hand in the air is steered by ANGLE onto the rest's own branch before the IK takes it.
  Hands moving between holds go by target along an arc held above the floor; blending angles put a fist 1.1 under it.
- **Planted fists cap the rear, so the crawl throw lets go of the ground.** Past 8 degrees of pitch back the fists
  leave it. Face down its mouth is on the dirt, and the first crawl vomit (rearing 8, the head back) threw UP from
  there while its face looked down: the user caught it. It now rears its front to 45 degrees with the fists torn up and
  reaching forward, and throws on the slam back down.
- **A throw is judged by where the mouth FACES and where it MOVES on the release, and the ball leaves between them**
  (the Spitter's rule). The first hanging vomit faced 76 degrees down and was aimed at a mark under it, so the ball
  went down through its own gut. Both throws now face 24-25 degrees down and move 39-42 down, and leave at -30.
- **Measured**: no holes on any clip (every culled face, every other frame); loops seam 0.00000; every one-shot starts
  and ends on its rest to 0.001; the crawl's fists slide 0.002 studs a frame (the vomit's slam 0.054); the mass swings
  1.8-5.4 studs/s over Root's constant 3.6.
- **Data off the poses** (from Root, studs, x / forward / up): Vomit releases f78 (1.3 s) with the mouth at
  (-0.15, 3.24, 9.35); Burst's doors are open on f66 (1.1 s) with the opening at (-0.03, -0.35, 3.22); Crash lands Root
  on f30 (0.5 s: the game drops Root over the frames before it), the gut hits on f38; CrawlVomit releases f78 with the
  mouth at (-0.15, 5.54, 5.16); the lips rest at (-0.15, 2.64, 9.21), where the charge ball grows (TEnemySpit.MouthRest);
  the crawl's speed must be `CRAWL_SPEED`, 3.6 (TEnemyBoss.CrawlSpeed).
- **The file carries the sacs as previews** (`SacPreview1..4`, bone-parented to the anchors from the printed mount
  data). `blend_to_fbx.py` drops every object but the rig and its skinned body before exporting, and
  `verify_blend_fbx.py` picks the skinned body, so neither takes a sac for the model.
- **Death plays on the ground only**: brought to zero while it hangs, its sacs burst and it falls, and BossService kills
  it when the Crash clip ends. It ends face down, so the corpse turn toward the blow is skipped for a boss as for a
  Structure (§12).
- **In the game** (Server/Services/BossService, Client/Utils/BossRender): the sacs are enemies of their own drawn on the
  body's anchor bones, placed by composing each joint's Transform by hand (TransformedWorldCFrame lacks the Root the
  renderer wrote that frame, so sacs hung off it trailed the body whenever it moved); the throws are the Spitter's
  charged spit through SpitVfx at ChargeScale 2.6 off the Bloater's own lips.

---

## 14. A body carrying something in both hands (the Shield)

`Assets/models/Enemies/ZombieShield.blend` holds Idle (2.8 s loop), Walk (1.0 s loop at 4 studs/s), Attack (1.9 s, the
door slammed down onto what is in front, contact f53 = 0.883 s), Block (0.6 s, a blow taken on the door), ParriedStart
(0.45 s) / Parried (1.3 s loop) / ParriedStop (0.5 s) (the guard knocked open for as long as the stun lasts),
ReceiveAttack (0.667 s) and Death (2.2 s),
authored in `Assets/models/Enemies/refs/shield_anim/shield_clips.py` over `shield_lib.py`, rendered by `render.py`. In
the live session: pop `shield_lib` and `shield_clips` from `sys.modules`, then
`runpy.run_path(".../shield_clips.py", run_name="shield_live")["main"](["build", <names>])` (or `"measure"`).

- **The hands are on the arm bones and the door on its own, so nothing holds them together.** Author the DOOR (in the
  torso's frame) and SOLVE the arms onto its grips every frame (`grip_arms`): each arm takes the door's own turn, so the
  fist turns with the grip, then swings about its shoulder until the fist is on it. Two locked arms can only carry the
  door on a circle about the shoulders' line, so a door is moved by turning it about that line
  (`door_about_shoulders`), with a small tip about its middle for the wrists. Anything else needs a longer arm; the arm
  slides along its own line for the difference. Measured on every clip: fists 0.0000 studs off their grips.
- **A long toe caps the walk's double support.** This boot's toe is 0.81 ahead of the ankle, so rolling onto it lifts
  the hip 0.13 late in stance, higher than the leading heel can reach: at duty 0.6 the striking heel landed 0.10 in the
  air. At 0.52 the trailing toe is back down by the strike (soles -0.011..+0.020, the swinging foot 0.025 clear). Read
  the needs of both legs across a cycle before choosing a duty.
- **A swinging foot's clearance without a knee**: slide the leg up into the pelvis at mid-swing (`HIKE`, 0.13). The
  thigh's culled top goes deeper, so the hole check stays clean.
- **Face down, a hunched head props the body up.** The first death lay a stud in the air because the head, jutting
  forward, pointed into the door under it and the floor clamp lifted everything to clear it. Turn the head UP off the
  ground as the body lands (+34..+46 here), sprawl the arms OUT, and drop the legs toward the floor (+x on a face-down
  body) so the feet reach the ground past the door.
- **Use the held thing as what it is, or the move reads as someone else's.** The first attack rocked back and lunged
  forward behind a door that barely moved against him, and the user saw the Spitter's throw in it, "nothing to do with
  a door". A door is a slab: it is heaved up over the head on straight arms (the wrists standing it up, `tip = -pitch`,
  so it stays upright while the fists rise; past 125 degrees its bottom edge goes through the helmet), cocked back
  behind the head through the strain, chopped down flat onto what is in front (its top edge 2.6 studs up on the contact
  frame, a lord's chest) and driven on into the ground four frames later, where the thud is. The chest leads the door
  by two frames. Peak 1.94 studs a frame, 1.49 into contact. The tips on both frames are solved, not typed.
- **Get a helper's sign from the rig before writing a clip on it.** `door_about_shoulders`' pitch was first documented
  backwards (+ swings the fists FORWARD and up, tipping the top back), and the first gather tipped the door's top into
  his face while meaning to pull it in.
- **Knocked open is a gate, not a shove.** A parry that snapped the door straight back put its planks through his chest
  and face (the clip test, `shield_lib.crossings`, caught 35 frames). It swings out to his right on the fists and rolls,
  then sags with its top tipped AWAY (the wrists, 40 degrees) and the fists kept forward, or its bottom swings into his
  legs. The dazed hold needed a pant and a sway big enough to stay over 0.05 studs a frame.
- **Twist is the one joint the model's guard does not cover.** The generator keeps culled faces hidden through +-30
  degrees of pitch and roll only, so 9 degrees of torso yaw over planted legs opened the thighs' tops. Keep yaw under
  ~4 on a stance, or add Y to the guard.
- **A state that lasts as long as the game says is three clips, not one.** The first Parried was one 1.6 s clip timed
  to the Sword's 1 s stun, and the user asked for a start, a loop and a stop so the stun can grow. Start ends exactly
  on the loop's first frame and Stop starts exactly on it (0.00000), and the loop's sway is on its own clock, faded in
  over Start's tail and out over Stop's head, so both seams carry their motion. The client hands Start on to the loop
  when Start stops playing, so the clips are preloaded (EnemiesController's getTemplate): unfetched, a clip reports
  itself playing while it downloads and Start held for 1.2 s.
- **In the game** (2026-09-28): `Data/Enemies/ZombieShield.luau`, `TEnemy.Shield` (FrontArc 100, TurnRate 70 and the
  four clips). The server blocks a blow whose attacker stands inside the arc (EnemiesService's `isBlocked`, in `Damage`
  and `DamageMultiple`; nothing lands or staggers) unless the body is stunned, and says so on `Enemies.Blocked`, which
  plays Block (not over its own swing, not on a parked body). The walker turns it at TurnRate and walks and swings
  only the way it faces (enemiesUpdateServer), at its full pace, so it walks an arc round toward a lord (at 4 studs/s
  and 70 degrees a second, a circle 3.3 studs in radius); it stands still only through the slam's wind-up, and its swing never
  reaches behind it. A first version slowed it by how far it still had to turn, which stood it still to turn at a
  right angle; the user wanted it turning as it walks, as every other body is always walking. The stun pass plays the parried trio. Generated waves bring one
  from the first and one more every four, up to four, first in and across the middle. `BaseMovementSpeed` = 4
  (`WALK_SPEED`), `AttackDelay` 0.8, `AttackReach` 3.5 (the door lies 1.9-6.3 studs ahead on the contact frame).
  Measured in a playtest: 67 degrees a second of turn against the data's 70; front hits at 0 and 60 degrees did
  nothing and fired Blocked, at 120 and 170 they landed; stunned, a front hit landed; the trio played 0.45 / until the
  stun ended / 0.5.
- **The damage lands after the blow is SEEN to land** (the user: "the sword doesn't do the damage just when it starts
  doing the swing"). The first `AttackDelay` was the clip's contact frame, 0.883 s, and the lord took the hit while
  the door was still coming down. Three things put the picture behind the number: the client starts the clip a
  network hop after the server starts counting; the server lands a blow on its 0.1 s tick (`TimeCore.FIXED_DT`), so a
  delay of 1.0 hits at 1.1-1.12 (measured); and the first slam of a session played its clip unfetched, starting late.
  At 1.0 (landing at 1.12, after the thud on f57) the user found it late; it is 0.8 now, landing at 0.915-0.924
  (measured, three slams), between the door on the chest (0.883) and on the ground (0.95). Every clip a blow is timed
  by (every species' AttackAnimations, a Charge's four, a boss's and a Shield's) is fetched when the species' template
  is built (EnemiesController's getTemplate); measured, the first swing of a Zombie, a Brute and a Shield in a fresh
  session all played loaded. Set a delay so that, with the tick's ~0.12 s added, the blow lands on the frames where it
  is seen to connect: never where it starts to fall, and not after it has finished landing either.
- **A parry that opens a body has to leave time to use the opening.** The Sword's `StunSeconds` was 1 s, and a Shield
  knocked open by it had its door back up before a lord could land anything through the front. It is 2.5 s for every
  enemy now (the parry's own cooldown), which is also how long the Curse lasts.

---

## 15. A floating weapon's motion in code (the Shovel and the Revolver, 2026-11-11, unjudged)

The Yo-Yo's rework (VFX.md 22) set the bar: every path blends, nothing snaps, every beat has its own move. The Shovel
and the Revolver got the same pass. Their motion is code, not clips: `ShovelClient.Pose` / `ShovelClient.Blow` and
`src/Survivors/Client/Weapons/RevolverMotion.luau`. Both benches (`shovelbench`, `revolverbench`) stand the old motion
(Before) beside the new (After). The old pose lives only in the bench files, to be deleted once the user picks.

### A blow the server has already landed

The server hits first, so there is no wind-up to show: §1's dip, charge and strain do not exist. What is left is
the strike and the recovery, and the recovery carries all the weight. A Shovel blow is four beats (`Blows` in
ShovelClient, tilt in degrees with the tip outward, drop in studs at scale 1):

- **Slam**, `inQuad`, ending on the frame the effect draws the blow (ShovelFx's `SlamSeconds`, 0.07). Keep the two
  equal: a slam that lands before or after the dust reads as a miss.
- **Bite**: held in the ground with a 22 Hz tremor fading out. §1's rule, that a held key is a stop, applies here
  too: a stuck blade that does not shake reads as the game hanging.
- **Pry**: `linear` (§3) from the bite to a pose PAST rest: blade swung back, shovel lifted above its float.
- **Settle**: `(1 - u)^2 * cos(1.5 pi u)` of that overshoot. One small counter-swing, then it lands at rest with no
  speed left, so the end never snaps.

The kinds differ in numbers, not in shape: Strike, Heavy (Earthshaker or Excavator up), Whirl (a short chop over the
lean), Plunge (Groundbreaker: driven to the handle, buried 0.28 s while the spikes run out, yanked out high) and Shiver
(the casts: an ease-out lift and lean back, shivering, then a nod forward).

- **A new blow starts from where the last one has the shovel** (`FromTilt` / `FromDrop`, the last drawn values). The
  old bonk restarted from rest, so a strike landing mid-recovery snapped the blade up a frame before it fell.
- **A long blow is locked against short ones.** Strikes keep coming during Groundbreaker; without the lock
  (`PLUNGE_LOCK_SECONDS`, slam plus bite) the next strike pulled the buried shovel out mid-eruption.
- **Things that come and go rise and sink.** Excavator doubling and halving the shovels made them pop in and vanish. New
  ones now rise out of the floor with a twirl (`easeOutBack`); taken ones sink back in from the slot they left
  (`ShovelClient.Leave` keeps the slot and its angle, so the sway does not jump when the list reorders).
- **Give every copy its own phase.** Four shovels floating on one sine read as one rigid piece. A phase per slot (bob
  and sway on different steps) makes them read as four.

### Recoil is a spring, not a curve

The Revolver had no recoil at all: each shot snapped the gun onto the target and held it there. Now every shot kicks
a damped spring (`RevolverMotion.Kick`), and the spring drives the slide back, the muzzle flip and an alternating roll.

- **The numbers, measured in lune:** 30 rad/s at a damping of 0.42 peaks two frames after the kick (0.033 s), then
  dips 23% under the aim before it settles. That dip is the gun coming back past the aim instead of stopping on it.
  At 0.5 damping the dip is 15% and reads stiff; at 0.35 it is 30% and wobbles. 26 rad/s peaks on the third frame
  (0.05 s), which reads soft.
- **Normalise the kick, then tune in shots.** The kick speed for a peak of exactly 1 comes from the closed form
  (`KICK_IMPULSE`: at `t* = atan2(wd, z w) / wd` the peak is `exp(-z w t*) sin(wd t*) / wd` per unit of speed). After
  that, every moment is a number of shots: Crit 1.35, Death Line 3.2. Big kicks are softened (`x / (1 + 0.3|x|)`) so
  3.2 shots of kick do not flip the gun over.
- **Step a stiff spring in substeps.** At 30 rad/s a 30 fps frame is ~1 radian of motion. 240 Hz substeps keep it
  stable on a long frame. Let it sleep once it is too small to see, so an idle gun steps nothing.
- **A charge strains, a release kicks.** The Death Line's charge draws the gun back and up and trembles it at 11 Hz,
  each axis on its own phase (§1), all building with the share squared. It is released on the fire frame and the
  3.2-shot kick lands two frames later. The forward snap between them reads as the release, so it was kept.
- The reload became a toss: up 1.1 studs while it twirls twice backward, slowing into the catch (`outCubic`, so it
  reaches the catch at zero spin), then a dip and a bob that settle. The old reload was one `easeOutBack` turn over
  the whole reload.

### Joints a clip owns

**Never write a joint's Transform while a clip is animating it.** During Rapid Fire the shooting clips animate the
Revolver's Handle joint: that is what puts the gun in the hand. The first recoil pass wrote that Transform every
frame to kick the gun in hand, so the clip's pose was lost and the gun hung at the player's side (the user's report,
2026-11-11). RevolverClient.Update `continue`s before touching the joint while Rapid Fire's shots are recent, and Rapid
shots do not kick. Before adding a code-driven layer to any weapon, find out whether a clip animates that joint
(`Animations/Abilities/<Weapon>`); if one does, the layer goes on a part the clip does not own, or nowhere.

**A held pose outranks every per-shot pose.** The Death Line holds the gun out on its line, but the auto-attack kept
firing under it, and each shot still ran its own pose (snapped toward the target, or welded into the hand for Rapid
Fire), so the gun swung to the side on every round (the user, 2026-11-12). A big moment that owns the weapon's pose
must be checked by every writer: the shot (fire, write nothing), the ability start (no weld) and the per-frame update
(keep holding even while another rule would step aside).

### A bite with a wind-up the server waits out (the Greatshield, 2026-11-11, unjudged)

Unlike the Shovel's blows, the Greatshield's chomp has a real wind-up: the server waits `BITE_WINDUP` (scaled by attack
speed) before it bites, so §1's shape applies whole. `GreatshieldMotion` is a pure function of the wielder's clock,
sampled by GreatshieldClient and the bench alike; the old bite was three `task.spawn` loops on Heartbeat.

- **The jaw meets ON the damage.** The old bite opened over the whole windup and only then clacked shut over 0.08 s,
  so the chomp landed after the hit. Now the snap (`inQuad`, fastest on contact) ends on the windup, and the sound,
  jolt and effects fire on that frame (`TakeHit`). Checked in lune: the jaw is shut on the hit frame at 0.65, 1 and 3
  attack speed.
- **Dip, open, strain, snap, chew, pry, settle.** The shield draws back and cocks the other way (10% of the windup),
  opens on `draw` (`t^0.8`), strains with an 11 Hz tremor building with the share squared, snaps, holds shut with a
  22 Hz chew while it has its prey, is pried loose linearly to a pose past rest, then one counter-swing into rest. The
  swell (the Bite) overshoots in as it opens and sinks a touch under true size on the pry.
- **A new bite starts from the last drawn pose**, the dip blending from it, so a chomp arriving mid-settle never snaps.
  An ability's bite still locks the auto-chomp out until its jaw meets (`IsLocked`). A grip into the hand (Charge,
  Bastion's cast) shuts the jaw from where it is (`Close`).
- **Idle**: a slow bob and sway on the shield's own phase, and a lean into the way the aim turns (eased, so a flick of
  the camera rolls it and it swings back). Remote shields lean too.
- `greatshieldbench Motion` stands the old bite (Before, copied into the bench only) beside the new (After).

- **A pose layered over tracking cannot see the floor; lift it by what it would sink** (2026-11-12, unjudged). The
  user saw the floating Greatshield dip into the ground: its bob, its lean into turns and the bite's roll all turn it
  about its middle, which drops a corner. The shield model's bounding box is read once in its Handle's frame; every frame
  the posed box's lowest point (`|Right.Y| * half.X + |Up.Y| * half.Y + |Look.Y| * half.Z` under its middle, plus the
  lower jaw hanging open, all times the swell's scale) is checked against the feet, and the transform is raised in the
  joint's parent space by the difference (`liftOffFloor`). It costs one CFrame chain a shield, keeps every tilt (the
  user ruled out straightening it), and does nothing while the pose is clear of the floor.
- **Read an animation's beats off its body parts, not its name.** A probe plays the clip on the live character and logs
  the hands' or feet's height and reach in the root's frame every frame: the Greatshield's Ultimate (0.667 s) grabs the
  shield on its first frame, lifts it to 0.26 s and slams it into the floor at about 0.5 s (the server's
  `ULT_DOME_RAISE_DELAY`); the Charge's Running loop (1 s) plants the right foot at phase 0.07 and the left at 0.57.
  A sound or a puff placed on those beats lands on the motion; one placed on the button does not.

### A hat on a head (the Mortar Hat, 2026-11-11, unjudged)

`MortarHatMotion` is pure, sampled by MortarHatClient (every hat it has seen) and the bench. **Its joint is free to
write**: the hat's Motor6D has Part0 the hat and Part1 the head, and its Idle and Equip clips key only the body (read
off the KeyframeSequences: every pose hangs under HumanoidRootPart > Torso). With C1 the identity and C0 (0, -1.35, 0),
the hat sits at `Head * Transform^-1 * C0^-1`, so a pose M in head space is `Transform = M^-1` (checked in a playtest:
writing (0, -1, 0) lifted the hat 1 stud).

- **Recoil**: a spring (22 rad/s, damping 0.36) kicked per shell, peaking 0.058 s after the kick and swinging back 29%
  past rest (lune). The hat sinks 0.32 studs and tips 16 degrees away from where the shell went; kicks are softened so
  a whole Salvo on one frame shows as about 2 shells, not 6.
- **Lean**: eased toward the burst's targets, held 0.35 s after the last shell, eased home.
- **Moments**: Heavy Shell's load (a hop, slammed down `inQuad`, a 22 Hz shudder, one counter-bob), Detonator's twist
  (a full turn with a hop, overshooting), the detonation's plunger (punched down in 0.07 s, settled), Mortar Strike
  raised and trembling at 11 Hz for the whole rain, a flare kick per sky shell and a big kick for the last one.
- **Idle**: a 0.04-stud bob and a 2.5-degree wobble on a random phase per hat. Measured in a playtest: at rest the hat
  sits 1.31 to 1.39 studs over the head centre, tipping up to 3.5 degrees.

### A gun that swings to its shots (the Shotgun, 2026-11-15, unjudged)

The old float had one move: every Blast snapped the gun back along its barrel and flipped it, easing home
exponentially. The Stomp's shots straight down and straight up left the gun pointing ahead, and Buckshot, Overdrive and
the landing never touched it. `ShotgunMotion` is pure (sampled on the wielder's clock by ShotgunClient and the bench), and
its offsets sit in the aim frame between the float and `FACE_OFFSET`: `HANDLE_C0_INV * float * motion * FACE_OFFSET`. The
grip is the aim frame's origin, so every turn pivots on the grip, as a hand would turn it.

- **Two springs, not one.** The recoil (24 rad/s, damping 0.4: peaks at 0.05 s, swings back 24% past the aim, heavier
  than the Revolver's 30 rad/s two-frame kick) and the pump, a stiffer spring (34 rad/s, 0.38) kicked 0.16 s after the
  last shot that nods the gun down and back up. Emptying the charges stacks the recoil and racks once at the end, so a
  burst never pumps between shots.
- **A move is keys, each from the last key's pose.** The first key starts from wherever the gun is drawn (`Play` copies
  the pose, its angles wrapped into one turn so a move ending a whole turn round never unwinds it), the last ends at
  rest with `Settle` (the Shovel's counter-swing above). A key can carry a tremor (fading or building, each axis on its
  own phase), a kick and a rack, fired as it starts. **A move owns its shot's kick**: the Stomp and the Overdrive cast
  call `Play` only, never `Shot`, whose rack 0.16 s later landed in the middle of the next swing. Rise: swung to the
  floor, rattling on the jet, swung back past level with a rack. Dive: swung to the sky, shaking harder as it falls;
  the landing cuts it short, since a dive lasts about a tenth of a second. Land: hammered into the floor `InQuad`, a
  22 Hz shudder, pried out past rest with a rack. Buckshot: a spin-cock, thrown out first, one forward turn about the
  grip racked as it goes. Overdrive: a shot to the sky, two barrel rolls down into the fire, a rack as it levels, and a
  13 Hz shiver for the whole ult.
- **A swing and the recoil's flip add up.** The user saw the Overdrive cast "go a little crazy": the cast's kick flips
  the muzzle about 50 degrees, which stacked on the 55-degree swing to the sky put the gun past vertical over the head,
  and its two twirls about the grip then swept the muzzle 0.5 studs from the body's axis, through the torso. The dive
  went over the head the same way and the rise's kick swung the muzzle into the legs. The fix: the flip and the kick's
  lift scale with the cosine of the move's pitch (a gun swung to the floor or the sky is only shoved along its
  barrel), and nothing turns about the grip toward the body: Overdrive rolls about the barrel, and the spin-cock is
  thrown 1 to 1.4 studs out first. Measured in lune: the muzzle now stays at least 1.26 studs from the body's axis on
  every move (the rise is the closest), and the highest a move takes it is 87 degrees (the dive).
- **The tip's speed decides the swing's length** (measured in lune at 60 fps, the muzzle 2.9 studs from the grip). A
  quarter turn takes 0.09 to 0.11 s `OutQuad`: `OutCubic` put 3.5 studs on its first frame. A spin-cock at 0.085 s
  (to land on the sound's cock at 0.12 s) peaked at 5 studs a frame, a teleport; at 0.3 s it peaks at 2.0, so the rack
  fires as the spin starts instead of at its end. The fastest frame left is the dive's shot (3.0, kick and swing
  adding).
- **A pose that aims vertical does not trail.** The float tips the muzzle against the body's vertical speed (flown up by
  a Blast it tips down), scaled by the same cosine, or the rise's straight-down pose would tip past the floor into the
  body.
- Directions checked with real engine CFrames (`run_luau_live`): pitch -90 points the muzzle straight down, +80 up,
  the kick's +pitch flips it up and its +Z slides the gun toward the body. Not yet played: the lean's roll sign.
- `shotgunbench` stands each piece twice: the old bump (Before, copied into the bench only) beside ShotgunMotion
  (After), on the same beats.

### Making it cheap, and keeping it so

- **Build a layer only while it moves.** Recoil, flourish, reload and strain each return nil (or are skipped) at rest,
  so an idle frame writes the cached Transform with no CFrame work. The same goes for an ease toward zero: Whirlwind's
  share `w += (0 - w) * k dt` never reaches 0, so the lean branch ran on every idle frame. It now snaps to 0 under 1e-3.
- **Fold turns into one rotation.** `CFrame.lookAt(at, at + out, up)` with `out = (sin a, 0, -cos a)` is
  `CFrame.new(at) * CFrame.Angles(0, -a, 0)`; checked in the engine (`run_luau_live`, worst axis error 2e-7). A twirl
  about the same axis goes in the same `Angles`, and a fixed rest rotation is a module constant (`UPRIGHT`), not
  rebuilt every frame. Lune's `CFrame.lookAt` faces backwards (CLAUDE.md), so check the facing against its definition
  (Look = target direction, Right = Look x Up), never against lune's lookAt.
- **Hold the data, not its name.** A shovel's motion holds its blow's table (`motion.Blow`), not a name looked up
  every frame.

## 10. The players' procedural body (Kill All The Monsters, 2026-11-20)

Players here are R6 and walk on Roblox's default Animate (its clips are Roblox's and play in any game).
`BodyPoseController` lays the rest on top in code: `Motion` (lean, legs), `Aim` (aim, hands), numbers in its `Tune`.

- **Holding a gun, the body faces the aim, cursor locked or free.** Left to Roblox, a free cursor turns the body to
  each walk key, so backpedalling spun it round and the torso twisted back to the aim until its 80 degree limit: a
  body sideways to its own gun. Movement never turns an armed body; the legs and the lean show it instead. A free
  cursor turns it eased (16/s, at most 900 degrees/s), so a flick swings rather than snaps.
- **The lean tips from the feet toward the acceleration, plus a little toward the speed**, on a spring that overshoots
  once (13 rad/s, damping 0.5). Simulated in lune: a start peaks at 16 degrees and settles at 7, a stop skids back 9
  and settles, a backpedal holds 7 back. Acceleration alone makes starts, brakes and turns all read right; speed
  alone only says "moving". A third of it in the air, and a dip forward on landing scaled by the fall.
- **The legs turn toward the walk, up to 60 degrees, while the chest stays on the aim.** Past 100 degrees off the
  facing (12 either side so a sideways walk does not flicker) it is a backpedal: the hips face the aim and the walk
  clip runs backwards. The default Animate re-sets the clip's speed (always forward) whenever the walking speed
  changes, so the sign is re-asserted every frame.
- **The head takes back 85 percent of the lean** and the arms' aim frame undoes it exactly (in reverse of the order
  it was applied), so the eyes and the gun stay on the target while the body tips under them.
- **Order:** every C0 before the Animator (PreRender), the arms' Transforms after it (PreSimulation), so the walk
  plays under the pose and the arms are the last word on the shoulders.
- **"In the air" is read off the vertical speed, not `Humanoid.FloorMaterial`**, which is only simulated for the
  local body: on another player's it reads wrong.
- **Per frame:** one gun lookup per body, no tables built. The same pose runs for every body on every client, from
  replicated velocity and the relayed aim (`Weapons.Aims`).

## 16. A skinned boss from a delivered place (the Skeleton T-Rex, 2026-11-24)

The T-Rex's 18 clips were built here in three review rounds; the user liked the walk and the charge built from it.
Use this section as the recipe for the Pumpkin Head and the Spider Queen (`PlanBosses.md`): the tools carry over,
and the checklist below is what the user corrected, so run it before showing anything.

### Files and commands

Everything is under `Assets/models/Bosses/TRex/` (gitignored, like all of `Assets/`):

| File | What it is |
| --- | --- |
| `src/extract.luau`, `src/dump.luau` | lune: the model cut from the place to an rbxmx, then to `trex.json`: parts, bones, the KeyframeSequence |
| `src/meshdump.rs` | a 60-line program on the renderer's `ror-mesh` crate: one mesh (v7 Draco included) to JSON with its skin |
| `anim/build_rig.py` | builds `Rig` + the skinned `Bone` and `Neon` meshes in the OPEN Blender (renames, re-roots, scales) |
| `anim/rest.json` | the built rig dumped once (bone heads, vertices, weights, triangles); redo it after any rebuild |
| `anim/trex_lib.py` | numpy FK and skinning (matches Blender's own deform to 0.000005 studs), the leg solver, `assemble`, springs |
| `anim/intro.py` | the delivered clip carried onto the rebuilt rig by deform matrices |
| `anim/settle.py` | the Intro's settle into the Idle after the bite: the held pose read back into controls, stepped and eased onto the Idle's frame at `IdleAt` (section 17) |
| `anim/trex_clips.py` | every clip as a function of time; `measure` checks them; `run_name="bake"` bakes them into Blender |
| `anim/clipcheck.py` | arms (and claws) inside the chest, belly or neck, every frame |
| `anim/gait_search.py` | grid search of a gait's numbers against the leg's limits |
| `anim/diag_folds.py` | lists every frame a knee or ankle passes its limit, planted or in the air |
| `anim/bake.py` | writes a pose list as one LINEAR key per frame into Blender 5's layered action |
| `anim/render.py` | headless review renders from a COPY (side and three-quarter MP4 + contact sheets, `TREX_TOP=1` adds a top view) |
| `anim/clips.json` | each clip's length, loop, ground speed and beat times, for the game code |
| `TRex.blend`, `preview/` | the rig with all clips; the renders shown to the user |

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
2. FK the delivered clip both ways (translations raw and times the Model's scale): the right one keeps the feet on
   the floor.
3. Build the rig in the open Blender, dump `rest.json`, and check the library against Blender's own deform on a few
   frames of the delivered clip before trusting either.
4. Look at the rest pose closely (a jaw hinge, a wrong pivot) and fix pivots in the builder.
5. Write the stance, then the loops, then the one-shots, measuring each (`measure` + `clipcheck`) before baking.
6. Render, look at the sheets yourself, and show the user the `preview/` folder.

### What the user corrected (check every clip against this first)

- **Runs take long strides.** The charge as a 5-stud bounding gallop read as short steps; built from the liked walk
  (same leg action, same 7.8-stud stroke, a faster 0.6 s cycle with a flight) it was accepted.
- **Legs never fold flat or cross.** A metatarsus folded onto its shin (174 degrees), dive legs tucked flat (178):
  limits are knee 125 and ankle 120 (rest 78 and 76), and a deep crouch tops out near 130.
- **Limbs never sink into the body**, the little arms above all (they rest against the ribs).
- **Skin never stretches between pieces.** Bones that share blended vertices move as one piece when a body comes
  apart.
- **A jump starts with an impulse**: crouch down, then drive up off planted legs before the feet leave.
- **A turn at speed drifts, it does not hop**: braced feet scraping round, a lean into the turn, the tail swinging out.
- **A death has no roar and nothing robotic**: a recoil, a stagger with a catching step, the knees giving, catching
  and giving, the topple, all on the loose-part springs. Its falling-apart ending was liked as it was.
- **The Intro's hand-over to the Idle was robotic** (2026-11-25, twice): a frozen Walk under it showed through as a
  held stride, then a 0.6 s crossfade slid the head 2.2 studs and both feet at one even speed and stopped dead. The
  clip now ends settled into the Idle (`anim/settle.py`, section 17).
- **The rest held up**: Idle, Walk, Chomp, TailSweep, Stomp, Quake, the charge windup and skid, Barrage, Summon,
  Reassemble and the delivered part of the Intro were not corrected.

### Before showing: what `measure` and `clipcheck` must read

- Planted toes slide 0.0000 studs a frame (walk and charge against their ground speed); loops seam 0.00000.
- Nothing but a foot under the floor (a heel spur to -0.1 is fine; the dives are exempt by design).
- Thigh never far behind vertical in the hips' frame; knee 125 and ankle 120 at most in the air, about 130 for a
  deep planted crouch.
- Skin stretch under about 0.45 (the belly's own blended bending); anything over a stud is pieces tearing apart.
- `clipcheck`: `{}` for every clip.
- Fastest vertex per 0.1 s: no lone spike (a 2.8 in a run of 1.0s was a toe-off snapping in one frame; a 7.9 was a
  knee flipping). Find it with the per-frame owner of the fastest vertex.

### Exporting (done 2026-11-24)

`anim/export.py` (headless, on a COPY: `blender -b <copy>/TRex.blend --python export.py -- <out>`) writes the rig and
one FBX per action through `to_fbx.export` itself; `anim/verify.py` imports each back and compares both meshes by
vertex (worst 0.00002 studs). Ids are in `fbx/ids.json` and `Assets/README.md`. What the round trip did, checked in a
playtest:

- **The importer builds its own rig**: a `RootPart` Part holding the bones, each MeshPart welded to it by a Motor6D,
  and an `InitialPoses` folder of CFrameValues. Rebuilt into the contract by hand: `Root` moved under the `Bone`
  MeshPart, RootPart, the Motor6Ds and InitialPoses deleted, an Animator added, both parts' `PivotOffset` cleared,
  both moved down by half the extents so Root rests at the box's bottom centre, a fresh wrapper Model with `Bone` as
  PrimaryPart. Every bone rest rotation came in identity, front +Z, its left +X: no flip.
- **A second skinned MeshPart bends with another part's bones only through a joint.** With the Motor6Ds gone, `Neon`
  drew stiff, lying on the floor away from the body, in the first playtest. A WeldConstraint `SkinJoint` (Bone to
  Neon, under Neon) joins them (not yet seen in a playtest).
- **Made bigger in the place, not re-exported**: `Model:ScaleTo(1.25)` (then Root re-centred at `(0, -8.113, 0)`).
  The Animator scales every clip's translations by the Model's scale (measured: the intro's hips 1 s in moved 13.44
  against 10.75, 1.25 exactly).
- **Every clip keys Root, at rest.** `bake_anim_use_all_bones` writes an identity Pose for Root in every keyframe, and
  the Animator writes it every frame. The renderer's own Root write lands after it, so a live body is right, but
  anything else that owns Root while a clip plays (the Death clip's corpse) must write it every frame, or the body is
  drawn at the origin.
- **`Bone.WorldPosition` leaves out the bone's own Transform translation.** Read back that way the Death clip looked
  wrong (it is the only clip translating bones below the Hips); FK by hand (`parent * CFrame * Transform`) matched
  Blender to 0.01 studs. Track lengths matched `clips.json` exactly, and six clips' bone positions matched Blender to
  0.002 studs.

### The executions (2026-11-27: ExecuteKill, ExecuteEscape, ExecuteStalk)

The scenes are PlanBosses.md's; the recipe is the Spider Queen's (section 19, "A clip with a second body in it").
What was his own:

| File | What it is |
| --- | --- |
| `anim/victim.py` | the body as six boxes at 0.8 (the rig is 0.8 of its played size): its torso's track off the clips' final frames, limp or awake limbs, `r6` for the avatar's clips, pose sheets |
| `anim/preview.sh <Clip> <dir>` | a copy of `TRex.blend` with a clip and its body baked in, for `render.py` (`TREX_WIDE`, `TREX_FOLLOW`, `TREX_CAM`) |
| `anim/camera_shots.py`, `execution_cam.py` | the victim's shots (`json` for the film, `luau` for `BossesCore`), and the scene filmed through them on the game's own path |
| `anim/r6_rbxm.luau`, `stalk_rbxm.luau` | the avatar's two clips as KeyframeSequences; ExecuteStalk with every bone but the neck, head and jaw given no weight |
| `anim/dynamite.py`, `dynamite_export.py`, `dynamite_rbxm.luau` | the escape's explosives: built into the open `.blend`, exported, and made into the place's model (Models.md section 17) |

- **What the user corrected**: the player braced deep in the mouth with the jaws gaping and the arms behind the body
  ("most of the movies makes the character be at the tip of the mouth", arms "at the side or at the front"), and a
  landing eased onto the jaw ("it slows the fall, looks scripted and robotic"): a fall keeps its arc and is still
  gaining speed on the frame it lands; what gives is what it lands on. A leg went through the torso when the
  shoulders turned over planted feet: legs are pointed hip to foot, and the twist kept small.
- **Rounds with the cameras, first person and the slow motion (2026-11-28/29)** changed both clips (the kill's head
  meeting the falling body, the escape's jaws wider) and re-uploaded them: section 21.
- **A bone added by hand in the place is driven.** `Victim` is a plain Bone instance made under `Root` in
  `Models.Enemies.TRex` (at the rest spot times the 1.25 the rig is played at); the Animator writes it from the
  clips although the place's meshes hold no skin for it (read back: the body 0.00 studs off the track). The rig
  did not have to be rebuilt from the new FBX, which is uploaded all the same (`fbx/ids.json`).
- **A clip played over the walk on a rig with no leg IK**: the exporter keys every bone, so upload it whole,
  download the KeyframeSequence the importer made (`tools/uimatt/strip.py <in> <out> Tags` first, or lune cannot read
  it), set `Weight = 0` on the poses to leave alone (for ExecuteStalk, all but the neck, head and jaw) and upload that `.rbxm` as the Animation.
  Read back: the thighs kept swinging under ExecuteStalk. Author such a clip off the stance only: nothing in it may
  lean on the hips.
- **Check a layered clip against the hips it is played over, at every phase of both** (`anim/stalk_floor.py`). The
  first ExecuteStalk hung the head low: fine on the stance, where the floor guard quietly lifted it, and 1.9 studs
  under the floor in the game ("makes the maw go inside the floor"), because the Walk pitches the body nose-down and
  drops the hips. The preview that laid it over the Walk ran the guard too, which hid it. Now the neck is held up
  (`STALK_NECK`) and the open jaw clears by 1.6 studs over the Walk; the guard has nothing to do.
- **A waiting loop is subtle; the effect carries the idea.** The first ExecuteStalk was full of business (sniffs,
  two snaps, a trembling reach, a shiver, panting, the tail lashing, the arms grabbing): "looks like it's having a
  seizure rather than being hungry... the 'hungry' will come from the saliva effect". It is now the jaw hanging
  open on a slow breath, the head drifting from side to side once a loop and one swallow, moving less than his Idle
  (0.14 studs a frame at most against the Idle's 0.30), on the neck, head and jaw alone so the walk keeps its own
  chest, tail and arms.
- **Read a second body against its bone from the frame's last step**: a probe connected to `PreRender` before
  BossController saw the body up to 1.8 studs behind the bone (one frame at the bone's speed); connected after, 0.00.
- **A walk the server paces needs its pace sent** (PlanBosses.md, "He waits, then walks in").

**A prop the player uses in a scene (the escape's dynamite, 2026-11-27).** Its track is `victim.py`'s `BOMB_`
numbers; `python3 victim.py bomb` prints them as the game holds them (`DYNAMITE` in `BossController/Execution`), and
the line it flies along (`through`) is written once in each. Change them in `victim.py`, film, then copy.

- **It is on the body before it is used, where the hand can reach it.** It comes onto the back with the revive's
  spark, grown in over 0.2 s (nothing appears in one frame), and is seen there for 1.6 s before the hand goes for
  it. An R6 arm has no elbow: its hand reaches no further in than beside the spine, 0.85 studs behind the back, so
  the bundle hangs there and not on the middle of the back. Read the hand's place against the torso off the clip
  before choosing the spot.
- **It changes hands with no jump**: taken where it hangs, then settled into the grip over 0.16 s. Where it hangs
  is worked out from the body's parts, never read off the prop: a Weld made that frame has not moved it yet.
- **A thrown thing leaves at the hand's speed.** At an even speed along its line it left a 42 units/s hand at 11:
  braking in the air one frame after the throw. It starts at 1.7 of the even speed and ends at 0.3, lodging in the
  ribs. A Catmull-Rom whose end point is counted twice starts at half speed: carry the line straight on past
  each end instead. Print the speed frame by frame across the release before filming.
- **Down a skeleton's throat is under its neck.** Along the vertebrae the bundle was as thick as they are and its
  ends came out through the top of the spine; under the neck it is seen all the way into the ribs.
- **In the game a Weld carries it and nothing is written**: the Weld lives under the body's part, outside the
  prop's model, so `ScaleTo` on the prop leaves where it is held alone; its C0 is written only while it settles
  (read back: 0 writes in 1.6 s on the back), and only the flight places it each frame, anchored. It is parented
  to the Workspace, not the scene's body: a body cut into its bricks would take the sticks too.
- Not done: sparks on the fuse (the model's `Spark` attachment on its ember is for them), the blast, its sounds.

### Turns on the spot and mirrored clips (2026-11-28: TurnL/R 45, 90, 180, ChargeTurnR)

- **A turning clip carries its own yaw curve** (`CLIPS[name]["yaw"]`, degrees + to its left), which the game
  turns Root by. `measure` turns the skinned frames by it before reading the feet, so "planted slide 0.0000" means
  still in the world; `python3 trex_clips.py turns` writes `turns.json` (render.py turns the rig by it, any turning
  clip, not only ChargeTurn) and prints `BossesCore.TURNS`. Re-run it and paste after changing a turn.
- **Planted feet are placed in the world and carried into the turning frame** (`turn_plan`, `turn_foot`): each
  step's landing is the foot's home turned to the yaw in the middle of the stance it begins, so it stands as far
  ahead of its home as behind through the pivot, and the last one lands on its home at the final yaw. A swinging
  foot is carried round the body in angle and reach, never straight across under it. A foot lifts only once the
  other is down: the first try had both off the floor for 0.04 s each step.
- **The yaw never stops between steps**: its speed is a sine over the turn times 0.7 + 0.3 of the swing in progress,
  integrated. Keys eased onto each plant would stop it on every footfall (stop-go); a stronger pulse (0.4 + 0.6)
  made the lean, which follows the turn's speed, rock with every step.
- **A slow turn is smooth: nothing in it judders** (the user, 2026-11-28: "that one shakes a lot and you made the
  turns shake a lot too but they are slower so they should be smoother"). The first turns took ChargeTurn's skid as
  their model: a 14 Hz rattle on the last stamp, the jaw working at 2.2 Hz, sharp drops onto each foot, a lean on the
  raw turn speed, a hard limit on the head's turn and moves starting at full speed (ease "out"). Now every curve eases
  in and out, the dips onto the feet are soft bumps, the lean reads the speed smoothed over 0.12 s, the head and tail
  are limited softly (tanh), and a foot lifts and lands on an eased curve, crossing only once it is off the floor.
  Measured by `anim/shake.py` (each vertex off its own smoothed path): at SIGMA=2 the body and tail went from 0.30 /
  0.46-0.59 to 0.06-0.08 / 0.09-0.13, the Walk's level. More, shorter steps did not help: 4 and 6 steps at a 0.3 s
  cadence shook the legs more than 2 and 4 slower ones.
- **The game's yaw is invisible to the overlap springs** (they act in the rig's frame), so the lag is authored: the
  tail follows the world yaw on a spring (1.1 Hz, damping 0.3) plus one slow swing past off the last stamp; the head leads on its
  own curve (`look`), the hips and chest lead by the turn's speed. All of it eases home over the last 0.3 s, so the
  clip ends on the stance.
- **A right-hand clip is the left one mirrored in the controls** (`mirror`): the rig is symmetric to 0.000002 studs
  and every bone rests on one frame, so sides swap and yaw and roll change sign. Joints mirror exactly; the delivered
  mesh does not quite: ChargeTurn's left heel spur cleared the floor and the mirrored right one sank 0.21 for 41
  frames (`charge_turn_r` stands that metatarsus up 9 degrees while braced). Read the lowest point of every mirror.
- **Bake into the open file with `bake.bake`, not `build`**: `build` adds the `Victim` bone to a rig without one.

### Lessons

- **A delivered place's KeyframeSequence plays its translations times the Model's scale.** The place had been
  `ScaleTo`'d 2.2859 and its poses were authored unscaled: read that way the feet sit at exactly 0.0 through the whole
  walk, read raw they float. Bake a rebuilt rig at its final size and upload it unscaled.
- **Version 7 meshes are Draco.** `ror-mesh` decodes them with their skin (bones with bind CFrames, four weights a
  vertex); Roblox's winding is counter-clockwise and survives a pure rotation into Blender unchanged.
- **A bone's head is only its pivot.** Skinning reads its rest matrix, so a rig can be re-rooted (the delivered spine
  hung from the chest; it now hangs from the hips, the legs with it) and a pivot moved without touching a weight.
  The delivered `mouth` turned about the middle of the jaw; its hinge is the jaw's back-top corner. A delivered clip
  carries over exactly by its deform matrices (posed world times rest inverse), whatever the new pivots. The
  delivered bone names lie (`upper_leg_l` was an arm): read the mesh each bone owns.
- **A digitigrade leg is solved from the toe slab up**: place the slab (flat, rolling on its tip, rocking on its back
  end), which fixes the ball, then the metatarsus at its angle to the slab, then thigh and shin to the ankle. **The
  knee's pole is the foot's heading leaned DOWN, never the slab's own forward**: at toe-off the toes pitch down and
  the slab's forward flipped the knee up over the hip.
- **As the heel lifts, the metatarsus turns WITH the toe roll** (0.3 of it walking, 0.9 running, so it stands up):
  turning it against the roll folded the ankle and dragged the toes through the floor. Settled by sweeping the
  factor and reading fold, slide and depth, after reasoning about the sign got it wrong twice: sweep, do not reason.
- **A foot in the air gives way to the joints' limits**: the solver moves it, never into the floor, eased in with its
  height so a foot leaving the ground is not shoved. A planted foot is never moved; a stance past the limits is the
  clip's to fix.
- **A gait is searched, not tuned by hand** (`gait_search.py`: stride centre, lift, roll, toe-off, duty, metatarsus
  factor, the hips' height, how early the swing foot recovers), scored on planted and swinging folds, the thigh's
  range and frames where the limit binds. The walk: 1.0 s, duty 0.6, lift 1.2. The charge: 0.6 s, duty 0.26, lift
  1.4, the hips 1.4 above the launch crouch, the body levelled to 9 degrees nose-down so the big thigh blocks do not
  tip into diamonds. A loop's period is a whole number of frames, or it does not seam.
- **A swing foot leaves and lands moving with the ground** (the curve's end speeds), or it skates the last two frames
  before touchdown; at a run, half of it, or the swing overshoots. **The heel roll needs frames**: at 50 studs/s the
  stance is 9 frames and a roll over a fifth of it snapped the foot 24 degrees in one frame; half the stance is right.
- **Legs off the ground are still solved**: carried in the hips' frame (trailing behind for a dive, hanging under
  for a landing) and blended from where they pushed off, never posed by joint angles; a hand-picked tuck folded every
  segment flat.
- **Nothing but a foot goes into the floor, and a guard enforces it**: where the head, tail or arms would dip under,
  the neck (tail root, shoulder) is raised by the least that clears, held and eased over neighbouring frames so it
  reads as riding the ground. A loop's guard smooths round the circle, or it breaks the seam.
- **A little arm hung against the ribs goes into them with almost any swing**, and the sign is easy to get wrong: on
  the left arm, roll + swings the claw IN (every "arms flung out" in the first pass pushed them into the chest, and so
  did the stance). `arm_guard` swings an arm out just enough wherever `clipcheck` finds one inside, eased like the
  floor guard; the delivered intro needed it too. Run the floor guard after it: an arm swung out on the side a body
  falls onto goes into the floor.
- **A bite reaches by straightening the neck, not ducking it.** Pitching the neck down swung the snout down and BACK
  (17.1 against 18.8 standing) and into the floor; a searched impact pose (neck root down, the upper neck up, the head
  level) reaches 21.5 a stud off the floor. Search a pose numerically whenever a number (reach, height) decides it.
- **A whip's tip lags its root**: the sweep's tail, on springs, peaked 0.15 s after the hips. The wind-up runs that
  much faster so the tip is fastest on the impact frame. Check where the weapon is at impact too: the first sweep
  passed 6.7 studs up, over a player's head.
- **Strikes keep their peak**: the overlap springs lag what they touch, so a bite's head and jaw are left off them
  (only tail and arms swing loose there).
- **A body coming apart is a small rigid-body sim**: each bone a piece (bones whose skin is blended, here the pelvis,
  belly and ribs, one), thrown apart, falling, and on the floor an impulse at the deepest corner with friction, which
  topples a piece flat instead of leaving it balanced on an edge. Keep the fall before it off the floor and clear of
  the body, or the pieces start under it and pop up.
- **Show a clip the way the game plays it**: the turn's render yaws the rig as the game yaws Root, or a drift reads
  as a spin back to the start.
- **A boss's clips play at 1 / its tempo, and the tempo has a floor** (2026-11-25): every attack clip is authored at
  its real timing and sped up or slowed to land its blow on the warning (`BossController.onAttack`), so a clip's speed
  IS the player's dodge window. Near death the T-Rex's clips once played at 1 / 0.7 (1.43x): the bite's 0.9 s became
  0.63 s, faster than a reaction and the run out of the cone. `TEnemyBoss.WindupTempoMin` (0.9) caps them at 1.11x;
  cooldowns and rests still speed up. A new boss's clips are authored knowing they play at most that much faster,
  and a wind-up's tell is judged at that speed too (PlanBosses.md, "Every warning is a dodge").

### A reaction laid over any clip, in code (the hurt, 2026-11-25)

A quarter of the T-Rex's health gone rears it whatever move it is in (`BossController.poseHurts`, VFX.md 41): no clip,
a turn per bone written over the Animator's pose.

- **Upper body and tail only.** `Belly` is the hips' child that carries the chest, neck and arms, so turning it rears
  the body on planted legs; the legs hang off `Hips` and never move, so no foot slides. Rest rotations are identity
  (front +Z, left +X): pitch - lifts a front (the belly, neck, head), pitch + drops one (the jaw opens) and lifts the
  tail, which points back.
- **Written from PreSimulation**, after the Animator has posed the rig, as `base * CFrame.Angles(...)` from this
  frame's pose. A bone no playing clip keys keeps the last write, so the turn starts from the pose under that write
  (kept beside it), or it adds up frame on frame.
- **One envelope, lagged down the chain**: `exp(-4.2 t) sin(7 t) * 2.164` (peak 1 at 0.15 s, over by 1.1 s), each bone
  starting a few hundredths after its parent (neck 0.03-0.07, head 0.09, tail tip 0.13) so the head and tail whip.
- **Away from the shots**: the yaw's sign from which side of its frame the player stands on.

---

## 17. Clip switches and endings: blended, never crossfaded or left to run out (2026-11-25)

The user, twice, on the T-Rex intro's hand-over to its idle: "too robotic", with the camera and the letterbox holding
the eye on it. The cause was not the intro: it was how the engine switches clips, and every enemy, boss and lobby
avatar switched the same way. This is the treatment every clip now gets.

### Engine facts (measured in playtests)

- **A one-shot track that runs out drops its pose in one frame**: whatever is under it snaps in. Every attack ending
  did it (the crowd's back into the walk, the T-Rex's into idle or walk), and so did the lobby's cheers and the index
  picture's attack.
- **The engine's fade is a linear crossfade, and its curve cannot be changed**: every joint slides at one even rate
  and stops dead. The T-Rex's attacks start and end in the plain stance, 0.7 to 1.7 studs (worst vertex) from the
  idle's phases and 1.8 to 3.6 from the walk's, crossed in a 0.12 s fade: feet jumping from mid-stride in 7 frames.
  Its charge chain (windup, charge, skid, turn) switched over gaps of 3.5 to 6.4 studs in 0.08 to 0.1 s.
- **A track keeps advancing while it fades out.** `Stop(0.1)` on a track already sitting on its last frame took
  0.28 s to reach weight 0, the frozen frame dragging on what played under it.
- **The Animator poses rigs between `PreAnimation` and `PreSimulation`.** A write to `Bone.Transform` or
  `Motor6D.Transform` from PreSimulation lands over it. A switch asked INSIDE a PreSimulation handler (a renderer
  stepping, like `EnemiesController.update` starting a walk) is not posed until the next frame's Animator pass.
- **A clip under an Action clip keeps playing.** A body the client believes is walking walks under it; in a held match
  its clock is 0, so the walk sat frozen mid-stride under the intro and showed through the moment the intro faded.
  A boss now arrives standing (`addEnemy`), since no packet comes while the match is held.

### The rule: inertialization (`GlobalClient.Utils.inertialBlend`)

Bollo, "Inertialization: High-Performance Animation Transitions in Gears of War" (GDC 2018). A switch is CUT; what
the joints showed before it becomes an offset over the new pose that dies away on a quintic leaving with the old
motion's speed. A motion heading away from the new pose is not carried on (it would overshoot); one heading toward
it fast shortens the span (`-5 x0 / v0`). Checked headless: the switch frame shows the old pose, the speed carries
through, it lands on the new pose with no speed left.

- **Every switch asked with a fade is blended.** `EnemiesController`'s `play` and `stop` turn a fade into a cut plus a
  blend (crowd 0.2 s, boss 0.35 s): attacks, walk and idle, a boss's moves and charge chain, a death. Pass `Fade = 0`
  only for a deliberate cut (up out of the floor, an intro's first frame); it cancels any blend running.
- **A one-shot is never left to run out**: `blend:Watch(track, seconds)` cuts it a frame and a half before its end
  and blends out into what is under it. `EnemiesController.PlayClip` does it for every one-shot, the crowd's attack
  handler for its attacks. Elsewhere (the lobby) `blend:PlayOneShot(track, seconds)` does in, out and the stepping.
- **Step after the Animator, on the clips' clock**: `EnemiesController` steps its blends in PreSimulation after
  `update`, at `clipScale` (a slow motion slows the blend with the clips) or at real time for a blend an unscaled clip
  started (the intro's). `InertialBlend.Run` steps at real time for bodies nothing else steps.
- **A blend asked inside PreSimulation waits one Animator pass** (a counter on PreAnimation) before it measures, or
  it measures against the old pose: the T-Rex's walk starts jumped 3.7 to 5.9 studs at the toes until it did.
- **A boss's blend keeps the last two poses shown every frame**, so a switch carries its speed; a crowd body's leaves
  from rest and costs nothing between switches.
- **A joint no playing clip keys keeps the last write**: the blend remembers what it wrote and the fresh pose under
  it, and puts the fresh one back when it ends or is cancelled, or the offset would stay on or pile up.
- Lengths in use: crowd 0.2, boss 0.35, lobby avatars' cheer 0.3, the index picture's attack 0.2.

### A held moment the camera watches gets an authored transition

A blend hides a switch in play. A hand-over the camera frames for seconds (an intro's end, a cutscene) is authored
instead, the way the T-Rex's Intro settles into its Idle (`Assets/models/Bosses/TRex/anim/settle.py`):

1. **Read the held pose back into the clip tool's controls** (`from_pose`: hips offset and turn, each spine and arm
   bone's turn as a matrix, each foot's slab with the shank angle and knee lean fitted to put knee and ankle back).
   Check the read-back by worst vertex; a delivered bone that also translates (the T-Rex's jaw, 0.24 studs) is carried
   in separately and eased out.
2. **Dead-blend the join**: each bone's turn and the hips' shift at the end of the delivered moves carried on and
   dying away (0.15 s), or the tail and claws, still moving at 2.8 studs/s, stop dead on the first settle frame.
3. **Feet step, never slide**: each foot peels its heel up rolling on its toe tip (8 degrees over half the step: 18
   over a quarter swung the whole leg 0.6 studs a frame), arcs over and lands flat on its new spot, one after the
   other. The leg re-angles only while its foot is in the air. The hips lean over the planted foot (0.2 studs: 0.35
   twisted the planted heel spur 0.14 under the floor) and dip as each lands.
4. **Ease the body staggered down the chain** (hips first, chest, neck, head last and longest: the T-Rex's head turned
   24 degrees from the bite, eased over 0.35 to 1.6 s), with the overlap springs for follow-through.
5. **Target the next clip PLAYING**, and end exactly on its baked frame at a known time (`IdleAt`). The game starts it
   that far back a little early (`SETTLE_FADE`) so both play one motion through the switch.
6. **Sweep the numbers, do not guess them**: peel, step timing, lean and spans against the fastest vertex a frame
   (legs near the walk's 0.2 studs a frame), the biggest change of a vertex's speed (jerk), the lowest vertex and the
   planted slide (0.0000). Render before and after side by side for the user (`preview/IntroSettle_*.mp4`).

### Measuring a transition

- **Offline**: the worst vertex between a clip's first and last frames and what it blends with, the best and the mean
  over the neighbour's phases. A gap of a stud or more in under 0.2 s is a snap.
- **Live**: a throwaway LocalScript on PostSimulation logging, every frame, the biggest bone step in the body's own
  Root frame and the clips playing. A snap is a one-frame spike over its neighbours; values alternating x and 2x are
  frame pacing, not a snap. Bring the T-Rex with `BossIntroService.Arrive(101, health)` and play its moves with
  `BossService.ForceNext(name)` from `run_luau_live`.
- **Not yet seen live**: whether a blend's writes land on a body in a ViewportFrame's WorldModel (the turntable avatar,
  the index picture). The lobby probe's lines were pushed out of the log by asset warnings; check it first.

### A body let go by a driver keeps its facing

`EnemiesController.Drive(id, nil)` keeps the yaw the driver left it at until a packet turns it. A held match (an
intro) and a dive stream no packets, so the yaw on record was stale or missing (0 for a fresh boss), and the T-Rex
swung 50 degrees toward it as the intro handed back.

---

## 18. A boss of rigid pieces and its Death (the Spider Queen, 2026-11-26)

Section 16's recipe on a rig of rigid pieces (Models.md section 16). The Death took five rounds with the user; what
they corrected is the checklist for every death and every fall from here.

### Files and commands

Under `Assets/models/Bosses/Spider/anim/` (gitignored, like all of `Assets/`):

| File | What it is |
| --- | --- |
| `rerig.py` | the one-off re-rig into 70 bones (Models.md section 16); never run on the result |
| `dump_rest.py`, `rest.json` | the rig dumped from the open Blender: each bone's rest matrix, the mirrored mesh with each vertex's one bone (it refuses a vertex on two). Redo it after any change to the rig or mesh |
| `spider_death.py` | numpy: deforms, the leg solver, the Death as a function of time, the piece sim, `measure`, `bake_into_blender` |
| `bake.py` | the T-Rex's, copied: one linear key a frame into Blender 5's layered action |
| `render.py` | the T-Rex's review render, for the spider; `SPIDER_TOP=1` adds a top view, `SPIDER_LOW=1` a floor-level one |

```sh
cd Assets/models/Bosses/Spider/anim
python3 spider_death.py measure
# in the live Blender: sys.path.insert(0, <anim>); sys.modules.pop("spider_death", None); import spider_death as S
#   S.bake_into_blender(); bpy.ops.wm.save_mainfile(); save_as_mainfile(copy=True) to <scratch>/c/Spider.blend, then
#   SPIDER_LOW=1 SPIDER_TOP=1 blender -b <scratch>/c/Spider.blend --python render.py -- ../preview/death Death
```

Each round's take is kept beside the new one (`preview/death_v1` ... `death_v5`): the user compares them.

### Work in world deforms, never in bone channels

A bone here rests with its y up (the exporter's convention), so a pose channel's axes are not the world's and a turn
written in them reads wrong. Every pose is a DEFORM per bone, a world rigid transform applied to its rest piece
(`about(R, pivot, move)`), composed down the chain; only `basis()` turns them into channels at the end
(`posed = D @ rest`, `basis = local_rest^-1 @ parent_posed^-1 @ posed`). Blender's deformed mesh matched the numpy
skin to 0.00001 studs on every check. World turns: pitch + raises the front (+Y), roll + tips the top to the spider's
right (+X), yaw + turns the front to its left.

### The leg

- **Planted legs are solved, not posed**: the coxa yaws the leg toward its target, law of cosines on the femur and
  the rigid lower leg (tibia to tip at rest), the femur aims the chain. A planted tip moved 0.000000 a frame.
- **A curl is joint turns laid on top of the solve** (lift the knee at the femur, fold the knee, curl the metatarsus
  and blade), never a target: a curl target out of reach made the femur chase it and flip at 230 studs/s.
- **Read a turn's sign once, off the rest leg.** Read per frame ("which way raises the knee?"), it flipped where the
  knee passed the top of its arc and the femur jumped twice the lift in one frame.
- **A lifted blade is held off the floor by giving way**: first it curls less (to a quarter), then the knee lifts a
  little more (0.4 rad at most). Lifting the knee by the whole clearance swung the rear femurs up over the back and
  into the thorax. **Once a leg gives it stays given**: clearance is not monotonic in the give (a full curl can clear
  where a half one digs in), so easing between frames buried a blade 0.5 under the floor and popped it out at 80
  studs/s. Accumulate, smooth, check every frame again and only ever give more.

### The fall, and what the user corrected

1. **The body never holds still while something else moves.** With only the legs curling for a quarter second after
   a busy start, it "looks really robotic". Every phase overlaps the next.
2. **A dying body is slow.** Rocking at 2-3 Hz and a 11-15 Hz shudder read as "too fast". After the blow every move
   is one gesture that runs down (a lean, the nose sinking, the head lifting once weakly, the fangs opening once, one
   heave of the abdomen, one ripple down the spine plates), keyed curves, not rates. The whole clip about 1.7x
   slower than the first take; the fastest point before the break 14-20 studs/s (it was 85), only the blow quick (38).
3. **A landing eases into the floor.** A drop that sped up into the floor hit at 5 studs/s and stopped dead in one
   frame, with a bounce on top and the legs' slide-out stopping on the same frame: "too abrupt". The last drop eases
   to rest, no bounce, the slide-out still easing as the curl starts so leg speed never falls under 1.6 studs/s.
4. **Nothing floats.** "It starts floating" (twice): the legs hold the body until it is down, and only then let go
   one by one (`REST_AT`). From then the BELLY (thorax and abdomen groups) is held AT the floor, not only kept off
   it. The first fix counted the head and fangs as body, so it lay on its fangs with the belly 1.5 studs up, then on
   the abdomen's back end like a see-saw with the thorax a stud up. Now the abdomen's tilt at the waist is solved each
   frame so both groups lie down, and as it goes down the body tips 10 degrees nose-up, the head 12 more and the fangs
   splay forward (they hang lower than the belly; folded back they go into the head). Searched numerically.
5. **Then the skeleton lets go**: each skinned bone a rigid piece on section 16's sim (impulse at the deepest corner,
   friction, toppling flat), thrown gently so it crumbles rather than bursts (pieces about 50 studs/s, half the first
   take's). Two additions: **static friction** (resting contact gives tiny impulses and so almost no rub; a slow piece
   on the floor is damped hard) and **sleep judged by how far a piece's points moved**, not its spin: resting on two
   corners, the contact impulses jitter the spin past any threshold while the piece drifts on for seconds into the
   held last frame.

### Before showing: what `measure` and the per-frame tables must read

- No stretched skin (worst edge against rest 0.00000), planted tips 0.000000 a frame.
- Before the break nothing under the floor but a PLANTED blade (a lifted blade counts like the body); after it,
  nothing under at all. No leg segment inside a body piece's rest box.
- Per frame through the fall: **feet on the floor, and the lowest point of each body group** (thorax, abdomen, head,
  fangs). "The lowest body point" alone hid a body propped on its fangs. Then look at the floor-level render
  (`SPIDER_LOW=1`) before saying it touches.
- The fastest point a frame and the owner of it: a lone spike is a sign flip or a pop; the mean speed of the body and
  of the legs per frame shows a stall (a hand-over that stops) or a cut.
- The last motion before the clip ends (trim the length to it): nothing moves into the held last frame.

As built: 5.3 s (frames 1-319), the break and its `Down` marker at 3.5 s (frame 211). Not exported or uploaded.

---

## 19. The Spider Queen's clips (2026-11-26)

Section 18's tools for the rest of the spider's set (PlanBosses.md, "The Spider Queen's set"). Its walking is the
game's IK, so no clip walks: every clip starts and ends in the stance the IK stands it in (the rest pose with every
foot on its rest spot at floor height), or in the pose of the clip it hands over to.

### Files and commands

Under `Assets/models/Bosses/Spider/anim/`:

| File | What it is |
| --- | --- |
| `spider_clips.py` | every clip but the Death as a function of time, on `spider_death.py`'s deforms and leg solver; `measure`, `json`, `run_name="bake"` |
| `clips.json` | each clip's length, loop and beats, the Impale's stab spots, the blades' chop lines, the spit point, the thread point (Blender studs) |
| `intro_src.json` | the delivered Intro read out of Blender (the thorax and head deforms, the tips) |
| `blade_contact.py` | the two front blades' surfaces sampled densely: how close they come (contact, or through) |
| `head_clear.py` | leg surfaces inside the head, jaws or fangs, sampled densely |
| `render.py` | section 18's, plus `SPIDER_WIDE=1` (the Intro's thread and the Brood's hang, 20-45 studs up), `SPIDER_FACE=1` (close on the front blades), `SPIDER_TALL=1` (a body reared 24 studs tall), `SPIDER_CLOSE=1` (close on what the front blades and jaws do to a body before them) and `SPIDER_FROM=<s>` (only a long clip's last beats); objects named `Victim ...` keep their own keyed visibility, and the 5-stud block is left out when they are there |
| `intro_cam.py` | the Intro through the game's own shots: reads `BossesCore.INTRO_SHOTS.Spider` out of the Luau and samples it as `BossIntroController` does (no slow motion, drift, grade or letterbox), so a shot is framed before a playtest |
| `victim.py` | the body in an execution: an R6 avatar as six boxes, its torso carried by the clip (`exe_victim` / `esc_victim`), its limbs limp (a damped pendulum each, eased in time) or the player's own from the trigger (`awake`); `run_name="bake"` puts the boxes in a COPY of the `.blend` for a render; `r6 <json>` writes both clips as R6 joint transforms |
| `r6_rbxm.luau` | `victim.py r6`'s json as one KeyframeSequence a clip (`VictimKill.rbxm`, `VictimEscape.rbxm`), which upload as Animations |
| `execution_cam.py` | an execution through the game's own shots (`BossesCore.EXECUTION_SHOTS.Spider`), as `intro_cam.py` does the Intro: what the player being finished sees |
| `pounce_preview.py` | the whole pounce as the game plays it: the rig carried on `BossesCore.LeapPoint` for a leap of N studs, the flight played over its seconds, from the side and from the target's eye (`loop`: the first take's looped flight) |
| `snare_preview.py` | the execution's snare as the game would stage it, from the kill to the scene's end: the body's fall and crawl, `ExecuteWeb`, `ExecuteLine`, the `ExecuteReel` loop and either ending as ONE baked action (each clip blended into the next in numpy, as the game's blend would), the body's own acting for the crawl, the web and the haul, and stand-ins for the ball, the bands and the line; from the side, close on the body, on her, and from before the body looking back at her (the waiting player's view). Run with plain python it prints the timeline and how far the body is hauled |
| `brood_web_preview.py` | the Brood's web cast as the game would time it: the hang, `BroodWeb`, a second cast 2.5 s after the first, the hang, from the side, the target's eye and close on the body, with stand-ins for what the game draws round it (the line it hangs from, the ball of silk growing between the blades, its flight, the floor warning and the patch) |

```sh
cd Assets/models/Bosses/Spider/anim
python3 spider_clips.py measure [Clip ...]   # feet, floor, legs in the body, legs on legs, speeds, seams, hand-overs
python3 spider_clips.py json                 # clips.json
# in the live Blender: pop spider_clips, spider_death, spider_bake, blade_contact, head_clear from sys.modules, then
#   runpy.run_path(".../spider_clips.py", run_name="bake")["build"](["Intro", ...]); save; save a copy and render it
```

Renders are in `preview/clips/`, each earlier take kept beside the new one (`Intro_v1` ... `Intro_v5`,
`ScytheCross_v1`): the user compares them.

### The set as built

| Clip | Length | Beats |
| --- | --- | --- |
| Idle (loop) | 2.4 s | breathing, one leg tap per side, fang twitches; starts 0.57 off the stance (the blend covers it) |
| ScytheCross | 1.9 s | Impact 0.85: cocked over the front, chopped down side by side, raked apart (a chevron, not an X) |
| ScytheFlurry | 3.6 s | left 0.7, right 1.15, left 1.6 (each chops on its own side), the cross 2.5; in place |
| Impale / Impale2 | 3.05 / 4.3 s | rises tall, stabs each foot round the body (0.2 s apart; the second lap 0.15) |
| PounceCrouch, PounceAir, PounceLand | 0.9 / 1.2 / 1.7 s | `Leave` 0.8 (the game carries Root on the arc); the flight is 1.0 s (`Land`) plus 0.2 held, played over the leap's seconds; `Land` 0.0 |
| WebVolley / WebVolley5 | 2.75 / 3.55 s | abdomen raised, a spit from the tail every 0.5 / 0.45 s |
| BroodRise, BroodHang (loop), BroodDrop | 2.4 / 4.0 / 2.8 s | `Shoot` 0.55; hangs nose-down 20-33 studs up (in the clip, Root stays); `Land` 0.66 on its belly |
| BroodWeb (2026-11-27) | 2.5 s | the web wound and thrown from its line with its front blades, as a net-casting spider does. From the hang's first frame the blades come up before the jaws; `Spin` 0.18 to 1.2 they wind the silk, circling it half a turn apart three times and quickening, the second pair easing out in turn and the abdomen pumping, while the ball's radius grows from 0.3 to 2.4 studs (the game's to draw, at the middle of the two `Tip1` bones; `ball` in `clips.json`); starting back on its line 1.0 with the last turn still going, swung back and curled over the ball hugged under its chin 1.38, whipped forward from the tail down, `Throw` 1.6 (the blades let go at 216 studs/s, level, 0.04 s before their stroke ends; `castFrom`; the floor warning shows HERE and the web is in the air for all of it, the user: "the warning on the floor should be there when the spider launches it, not when is starting to tethering it"), every leg flung open pair after pair to the top of the swing 1.86 (the line stretched 3.2 studs), and home into the hang's first frame (0 apart, at the hang's own speed). As long as the game's wait between webs, so one cast runs into the next. Thrown at what is ahead of Root. For the game: start the clip `Throw` (1.6 s) before a web's warning, turn the body on its line toward the target, and fly the web from `castFrom` for the warning's whole 1.1 s. The first take (`BroodWeb_v1*`, 2.4 s) had no winding and a heave on a trailed line after the landing: the user, "it should tether it first, not just spawn it from nothing ... 1 or 2 seconds doing a tether animation, going from a little ball to a bigger one and then launching it". Previewed as `preview/clips/BroodWeb*.mp4`; exported and uploaded 2026-11-28 (89509361574488), played by the game on `EBossMoves.WebWind` (`Spider.OnWebWind`) |
| WebStorm (2026-11-27) | 7.3 s | coil 0.55, reared 1.2, `Aim` 1.42 (the abdomen under it), `Spray` 1.5 to `SprayEnd` 5.5 (two sweeps of 2 s, the body 24 degrees each way about its hind feet and the abdomen 22 more a beat behind), `Land` 6.05, spent to the end |
| ExecuteKill (2026-11-27) | 4.9 s | `Poke` 0.5, `Grip` 1.3, up to the jaws 2.25, `Trigger` 2.75 (the last frame the two endings share), `Bite` 2.98, `Tear` 3.14, `Throw` 3.84, `Snap` 4.04 (the head bursts between the fangs) |
| ExecuteEscape (2026-11-27) | 6.78 s | the kill to `Trigger` (0 apart, every frame), `Shot1` 3.5, `Shot2` 3.8, `Shot3` 4.1, `Free` 4.14 (the blades open), `PlayerLand` 4.46, `Down` 5.38 (its front feet), reeling to the end |
| ExecuteWeb (2026-11-28, second take) | 2.7 s | one web from the tail, for the body that crawls away from an execution: the abdomen raised behind her (28 degrees, the tail 12: her spinnerets at her back, 7 studs behind Root and 14 up), the ball swelling on them with four heaves that quicken (`Swell` 0.45 to 1.5, radius 0.3 to 1.9, the game's to draw: `spinnerets(c)` is the point and the way out of the tail's end), both front blades driven into the floor ahead and wide to brace (1.3 and 1.4), the tail drawn back 1.6 and whipped forward over the head, `Spit` 1.74 (on the way up the whip: the tip at 100 studs/s, 38 degrees up, which is how the Brood net's arc starts for a body 40 studs off), the body thrown down its length by it, blades pulled out and stepped home. The first take curled the tail over her back from the start (the ball sat over her head) and let go level. A preview only |
| ExecuteLine (2026-11-28, second take) | 1.3 s | drawn back with the jaws shut 0.34, the head darted out and the line spat `Spit` 0.5, rocked back as it snaps tight `Taut` 0.72, the left blade up and over onto the line where the line then runs (`Take` 1.0, at rest as the line is), then down to the floor with it and back, at the reel's pace by the clip's end; the body is blended into `reel_pose(t - length)`, so it ends on the reel's first frame at the reel's own speed. A preview only |
| ExecuteReel (loop, 2026-11-28, second take) | 1.6 s | hauling the bound body in hand over hand (`PullL` 0, `PullR` 0.8): a blade comes down onto the line 14.6 studs ahead already going back at the line's pace, rides it level at 0.85 studs for half a loop (4 studs), then, the other blade having taken it, lifts its part up to the jaws and lets go on the straight line from the jaws to the other blade's tip, and goes off, out round the line and forward again; the body rocks back with each pull and turns after the blade that pulls, the head held on the prey against that, each fang worked as its side's blade brings the line in. Six feet planted throughout. A preview only |
| ExecuteStalk (loop, 2026-11-27) | 4.8 s | coming to a body she is about to eat, or waiting over it: leaning in nose down, the head tipped a side at a time, the jaws parting slowly 0.5-2.3 with the fangs unfolding ahead of them, one soft shut 2.05-2.6, then each fang worked in turn (left 2.95, right 3.4, left 4.05). Upper body only: the game leaves the legs to the IK under it (`PlayClip`'s `LeavesLegs`). Hungry but composed (the user: drool is the T-Rex's). Seen in renders only (`preview/clips/ExecuteStalk*.mp4`), not judged by the user yet |
| Intro | 12.0 s | the delivered descent (the silk's bob added), the study, the sharpening 4.7-7.3, the coil, reared and screeching 7.95-9.9 (the game slows the clip at 8.2), four blades into the floor 10.15, the jaws' snap 10.55; ends on the Idle's frame at `IdleAt` 0.42 |

### Leg techniques (all in `spider_clips.py`)

- **A raised leg is turned up at the femur (`lift`), never aimed at a point in the air.** Aimed high, the law of
  cosines hung the knee down into the body and the knee flipped over in the chop (370 studs/s). Lifted, the knee
  rides over the leg as a spider's does; the chop drops the lift onto the floor spot.
- **Planted blades are kept on the floor** (`keep_blades`): crouched over a planted foot the lower leg tilts and the
  curved blade went 0.6 studs under. The lower joints are turned just enough and the target moved so the tip stays
  on its spot; smoothed in time.
- **A leg can be twisted about its hip-to-tip line** (`twist`): the tip stays, the knee swings round it. Bent in its
  own plane, a leg reaching across the face rode its knee over the head.
- **The front coxae's swing can be held back** (`hold`, `solve_leg_held`): they sit against the head, and swung right
  round to reach the middle they carried the femurs into the skull. Held half way, the femur aims the rest.
- **Blades touching are solved, not guessed** (`sharpen_offsets`): each frame the left blade is stood in front of the
  right by the least that keeps their surfaces 0.06 studs apart, searched from outside in (never through), smoothed
  and never closer. Drawn back, a blade lifts off instead of scraping up the other.
- **Feet off a body that turns** (the Intro's landing): uncurled in the body's own frame, then reaching onto their rest
  spots in an arc, front pair first, smoothed in time. Moved straight from the hang to the floor in the world, the
  back feet swept through the body; held to the floor frame by frame, a front foot skated 10 studs in 0.08 s.

- **A body's tracks never stop between beats** (`flow`): keys joined by a monotone cubic (flat only where the value
  turns round, no overshoot); a key given an ease is a beat reached at rest on both sides (`in2` a blow, `out` a
  burst). `track` eased every key in and out, so the body stopped dead on each one: the first Intro held its salute
  at 4 studs/s and its last second at 2, and read as rough.
- **A leg thrown at the sky is opened at the knee** (`RAISED_OPEN`: fold -1.1, curl -0.25 on the front pair): turned
  up at the femur alone the knee keeps its bend, the blade hangs forward at head height, and the pose is wide, not
  tall (17 studs against 24).
- **A blow starts from where the limb WAS, not from where the body carries it now**: the slam's blades were aimed
  from their carried spots frame by frame, and with the body already falling their way down dipped 0.5 under the
  floor (the guard then lifted the whole body 0.8). The start is the pose at the top (`show_body(SCREECH_END)`).
- **The hind legs brace before a rear-up**: left on their rest spots, the knees of pairs 3 and 4 met (0.06 studs) as
  the body rose and pitched 50 degrees. The third pair steps out and ahead in the coil and home last.
- **A pose between two clips is worked out, not typed twice** (the Pounce): the flight's first key is the Crouch's
  pose at `Leave` read back as offsets the thorax carries, its last is each tip over its landing spot in Root's
  frame, and the Land starts from the flight's last frame. The keys between go through one Catmull-Rom curve: eased
  key to key, every pose stopped on its beat.
- **Legs are gathered by curling the lower joints, not by pulling the tips in**: tips aimed under the body sent every
  knee up and over the spine, legs 2 and 3 through each other. And a raised blade's `lift` stays near 1.15: at 1.6
  and over the two front femurs lean in and meet over the head.

- **No beat waits for the one before** (the Web Storm): done one after another, each reaching rest first (rear up,
  stop, swing the abdomen, stop, spray, stop, swing back, stop, fall), it read as a machine stepping through
  phases. The abdomen starts under while the body is still going up, the spray starts on the abdomen's own
  overshoot, the fall starts as the last sweep comes back to the middle. Check it in numbers: the speed of the
  thorax, the abdomen and a raised blade every tenth of a second, and no row with all of them near still.
- **A hanging mass needs room to swing through**: the abdomen thrown down under a reared body met the floor on
  its way (the guard lifted the body 1.4). The body hops as it passes (9.6 up against 8.4 held), there and back.
- **A part turned level with the floor on a pitched parent**: the abdomen's sweep is `Rt.T @ turn @ Rt @ pitch`
  (the world's turn taken into the thorax's frame), or it sweeps about the thorax's tilted axis.
- **Reared and turned, the hind knees meet** (0.26 studs): both hind pairs brace wider first (`STORM_BRACE`) and the
  last pair's knees are swung apart about their hip-to-tip lines (`twist` 0.4). Planted, so nothing slides.
- **A body hung from a point is posed first and moved onto the point after** (the web cast, `tail_tip`): the thorax
  is the rig's root, but it hangs from its tail, so the swing and the bend at its waist are set as turns, and the
  thorax is then moved so the tail's tip sits on the line. The whole body swings off the waist that way, as a
  whip from the line down (the abdomen 0.05 s ahead of the thorax, the head 0.07 s behind, the blades last).
- **A throw lets go where the hand is GOING at the target, not where the limb points** (`web_blade`): the first
  lash went straight from cocked to arm's length and read as a stab at the floor. It is one bent stroke now
  (drawn back under the chin, out low past the nose, up), and `Throw` is the frame the tips' own velocity is level
  ahead, a little before the stroke ends. Print the tips' speed and bearing round the release before rendering.
- **Legs already curled cannot clench**: the hang's curl is within 0.15 of the legs meeting (pairs 2 and 3 at 0.2
  studs by 1.3 times it, and into the thorax by 1.45). A coil over curled legs is the body's (the swing, the waist,
  the climb up the line); the legs' part is the contrast after it, thrown open past rest.
- **Up in the air a blade still has a floor under it**: `spiderLegs` takes any blade under 10 studs in the clip's
  frame toward the real floor (`GROUND_REACH`). The cast keeps every blade over 10.3: the winding is done just past
  the jaws, and the body draws itself 2 studs up its line over its work.
- **What a thing is thrown is made first, where it can be seen** (the user, of the first cast): a second of winding
  before the coil, the two tips circling the ball half a turn apart so their middle IS the ball's (the game needs no
  bone for it), wide enough to read from the floor (1.2 to 1.9 studs; at 0.7 the blades looked still), with a squeeze
  that is the same on both sides (an in-and-out a half turn apart, like the circles, moves their middle sideways).
- **A word in a request is read back before it is built on**: "the tethering animation" was taken for a line tied
  to the target, and the first take spent a third of its length heaving on a line and snipping it. The user meant
  winding the silk. One sentence of "I read this as ..." before authoring is cheaper than a take.
- **Tidying a clip's code moves nothing, and that is proved**: every frame's skin saved before (`np.save`), compared
  after (0.0000000 studs), as section 19's "Changing a clip on the same rig" asks. Tracks that do not depend on the
  frame are built once (`web_tracks`), and a clip nowhere near the floor leaves the floor guard out (half its build).
- **Holding something** (the execution): the held body's own track is authored first (`exe_held`: where its middle
  is and how it is turned), the blades' tips are grip points in ITS frame (`EXE_GRIP_AT`), and the legs are solved
  onto them, with the sharpening's `twist` and `hold` so they close on it from the sides like tongs. The grip is
  then exact by construction (0 miss), and what the body does next drives the legs, not the other way about.
- **A bite is the mouth going to the head, then the head going with the mouth**: the lunge is authored on the
  thorax; from its end to the tear the body's place is solved from the mouth (`exe_mouth`, a point between the
  fangs in the Head's frame), so the head cannot miss the jaws and the body hangs from them while it is shaken.
- **Two endings off one opening**: the second (`execute_escape`) returns the first's pose up to the trigger, then
  its own, written as the pose at the trigger let go (`slerp` to rest as it rears) with its own motion on top, and
  blended over 0.15 s. Prove it: every frame's skin up to the trigger, 0 apart.

- **A hand-over-hand haul: the blade goes to the line, never the line to the blade** (the reel; the user, of the
  first take: "it snaps onto it instead of the leg grabbing it smoothly, the string should not be the one going to
  the leg"). The first take drew the line through whichever tips were pulling, and a tip took it wherever the clip
  had put it: off the line by up to a stud, and from rest into 3.7 studs a second in a frame. What makes it exact:
  - **The line is one function of time** (`reel_travel`), and a tip that has it moves by it. A blade arrives
    already going back at the line's pace (a Hermite curve ending on the take point with that speed, so it reaches
    a little past and is drawn back onto it), as a hand matches a rope before closing on it.
  - **Where the blades work it, the line is level**, at the height the body's ankles ride at (0.85 studs): then
    the take point is on the line from the other blade to the body however far off the body is. Held up at the
    jaws' height, the line through that point depends on the body's distance, and no clip can know it.
  - **A blade lets go on the line it leaves**: once the other has taken it, it lifts its own part up toward the
    jaws and lets go on the straight line from the jaws to the other blade's tip, so nothing straightens with a
    jump. Each blade has the line for 0.64 of the loop: half of it level, the rest that hand-off.
  - **The first take of all goes to where the line is then** (straight from the jaws to the body), at rest, and
    presses it down to the working height: the line bends from zero.
  - **Prove it**: `snare_preview.py` prints how far each tip is from the drawn line on the frame before it takes
    it (0.06, 0.02, 0.02, 0.02 studs). A tip reaching for x = 0 swings its coxa right round: hold it back
    (`hold` 0.7 or more) or the femur is in the skull on the take frame (`head_clear`).
  - **The body is where its ankles are**, on the line; its torso swings about them. Moved by its middle, its
    wriggle pulled the line's end about and the far take was off again.
- **A clip that hands over to a loop is blended into the loop read at negative time** (`ExecuteLine` into
  `reel_pose(t - LINE_LEN)`): it ends on the loop's first frame at the loop's own speed, with nothing to match by
  hand.
- **The same thing thrown from another place is the same code** (the user, of a ball I had given its own flat
  flight: "be also a net like in the brood attack, so you should reuse the same code from it"): the Brood's net is
  wound between the front blades on her line; this one swells on her spinnerets, behind her. Its flight in the
  previews is `spiderFx`'s `netCenter` and `BossesCore.WebDelay` copied number for number (`snare_preview.NET`).
- **"More at the back" was read back wrong once**: the first take's ball was on the tail's tip, which the pose had
  curled over her back, so it sat over her head. The point was right and the pose was not: through the swell the
  tail stays behind her, and the curl is saved for the throw (a bigger whip for it too).
- **A throw from the tail lets go where the tip is going the way the thing will fly** (`SNARE_SPIT`): print the
  tip's speed and bearing round it against the arc's first direction (38 degrees up against 39; 0.03 s later it is
  21, and level 0.06 s after that).
- **A whole staging is one baked action** (`snare_preview.py`): the clips are functions of time, so the sequence is
  a function too, with `blend` over each seam. Switching actions in Blender frame by frame pops where the game
  blends.

### What the user corrected

1. **The Intro's descent is a spider on a thread**: hanging nose-down under the spinnerets like the Brood, legs drawn
   in, levelling out only as it reaches the floor. Lowered level it read as a body floating down.
2. **Its show is its own, and clever where the T-Rex is brute**: it studies the players (the whole body turns: a
   spider has no neck, and a head turned 22 degrees opened a gap onto the dark core), sharpens its blades, salutes
   with them raised and the plates fanned, bows them apart, sinks and clicks its fangs.
3. **A touch of the blades should be a knife sharpening**: one blade drawn down the other, heel to tip, in turns.
4. **Coming together is never a snap** (crossed in 0.12 s): the blades rise and cross over about half a second each.
5. **A death threat is aggressive, not fast**: the threat is in the pose (looming over its blades, head down, jaws
   bared); the strokes are slow heavy draws the body follows through. 0.13 s jolts read "too robotic".
6. **Legs never sit on top of the head, or in it**: the sharpening works low in front of the jaws, knees out beside
   the head. A vertex count passed a femur going through the skull: check with `head_clear.py` (surfaces), every frame.
7. **A flight is not a loop** (2026-11-27, "the fly loop looks really strange"): the first PounceAir was the standing
   stance lifted 2 studs with the feet pedalling, looped while Root rode the arc, so a body the size of a house hung
   level in the air as if standing on it. A leap has a start, a top and an end, and each has its own pose: off the
   push the hind legs trail straight out behind with the nose up 21 degrees, at the top every leg is gathered in
   (the weight hangs), coming down the legs fan wide with the blades cocked and the nose down 19, and the blades
   reach the floor first. Since the leap lasts 0.55 to 1.4 s, the clip is the whole flight in 1 s and the game plays
   it at `1 / seconds`: the beats sit on the arc at any distance. The abdomen and tail trail every turn (down behind
   the push, floating up over the top, slammed down a beat after the landing): the late weight is what reads as big.

8. **An intro needs its roar, and a bow is not one** (2026-11-27: "it does a reverence but it doesn't read as such",
   "doesn't have the epic factor like the T-Rex's roar to the sky", "a little rough"). The salute raised two blades
   on a level body and the bow lowered them: the silhouette never changed, so neither read. The answer is the threat
   a spider makes: coiled low with its blades planted wide, then up on its four hind legs, the body at 50 degrees
   and four blades straight at the sky (24 studs, from 15), jaws thrown open, shaking with a screech it sweeps
   across the players, every raised leg trembling on its own and still climbing; then all four down into the floor
   and the jaws snapped over them. The game slows the clip as the blades reach the top (`Intro.Roar` 8.2, the
   T-Rex's slow motion). The descent's dead hang (the delivered body stops 3.5 studs up for 0.8 s) became the silk
   taking its weight: it sinks past the end of the line and springs back (`silk_bob`).

9. **A fold can go too far** (the Web Storm, "it maybe tilts too much the back part of its body"): the abdomen laid
   level under a reared body (114 degrees on its joint) read as a broken joint. It hangs at 92, its tip forward and
   down.
10. **"It feels robotic: first one movement, then another, like in phases"**: see "No beat waits for the one
    before". It was said of a clip whose every track already flowed: the stops were between the tracks.
11. **Each boss has its own gestures** (the kill: "it should not do the little upwards movement with its head after
    tearing it off, that's something the T-Rex does with the body. It should just snap it and it explodes with its
    fangs"): the toss and swallow went; the fangs shut through the head and it bursts. Before giving a boss a
    beat, check it is not another's.
12. **The player's body is R6, and R6 moves its own way** ("in a snap", "too realistic", "still looks strange",
    three rounds): section 20. A physics dangle chatters, a limb turned straight from one pose to its opposite
    flips in a few frames, and a crouch with the legs hung from the hips is wrong for this body.

### Before showing: what `measure` must read

- Planted tips slide 0.000000 a frame; nothing under the floor but a blade on it or stuck in it (to -0.3).
- `head_clear.hits` empty on every frame of every clip; leg gaps (front pair, neighbours) not far under rest.
- Fastest point per 0.25 s with its owner: no lone spike (a knee flip, a skate); loops seam 0.
- Hand-overs: first and last frames against the stance or the clip they meet (Crouch to Air to Land, Rise to Hang
  to Drop, the Intro to the Idle at `IdleAt`).
- Look at the poses (a matplotlib three-view of the skinned triangles is quick), then the renders, close-ups where
  blades meet.
- A clip the game carries through the air (the Pounce's flight) has no floor in its own frame: check its lowest
  point against the arc's height at each share of the SHORTEST leap (a chained one, 14 studs), or the trailing legs
  are under the floor for the first frames.

### A clip with a second body in it (2026-11-27: the executions)

How games pair two bodies (read on the web for this): two clips authored together and started by one trigger is
the base and is enough while each body carries its own weight; when one CARRIES the other, the carried one's root
is attached to a sync bone on the carrier and it still plays its own clip for its limbs; Roblox games weld the
victim's root to the attacker's hand, which breaks when one dies. Ours: a `Victim` bone on the spider, animated
with her legs (`exe_victim` / `esc_victim` are its track), and the avatar, a client puppet with no physics, placed
on it each frame and playing its own R6 clip. Built on 2026-11-27 ("As built" below). The previews draw the body as
boxes baked beside the rig:

```sh
cp ../Spider.blend /tmp/x.blend
blender -b /tmp/x.blend --python-expr "import runpy, bpy
runpy.run_path('.../spider_clips.py', run_name='bake')['build'](['ExecuteEscape'])
runpy.run_path('.../victim.py', run_name='bake')['build']('ExecuteEscape')
bpy.ops.wm.save_mainfile()"
SPIDER_CLOSE=1 blender -b /tmp/x.blend --python render.py -- <out> ExecuteEscape
```

Checks on top of `measure`: the blades' tips against their grip points while they hold (0), the two endings'
skins up to the trigger (0), each of the body's limbs' fastest turn in the torso's frame, its feet's lowest
corners against the floor from the landing on and how far a planted foot moves in a frame. Known and left: the
kill's tips sit 0.37 off the grip for the 0.16 s the jaws are shut (the body hangs from them, nearer than the legs
fold), a front knee at 224 studs/s for a few frames at the tear, and the fangs on the floor at the grip (the
guard lifts the body 0.53).

**The body awake (2026-11-28, with the crawl and the snare; in the game the same day, "The crawl and the snare in
the game" below).** The body is no longer limp from the
start: it crawled, was bound and hauled in, so it arrives on its front and fights until the bite.

- **Acted where it is awake, simulated where it is not** (`victim.py`'s `acting`): `bound` up to the trigger, the
  limp pendulums from the bite (each starts from the acted pose the frame the acting lets go), `awake` from the
  trigger in the escape. An acted limb is kept off the floor by turning it up the least that clears its far end's
  lowest edge (`floored`: half a stud under a limb lying flat, nothing under one standing on end; measured from
  the joint as the leg's slide has moved it, or a standing leg is pushed over).
- **Bound legs are one direction for both**, so the bands sit on one leg's frame and cover the two.
- **The head turns about its own length too** (`spin`): a direction alone cannot look back over a shoulder. The
  previews draw a dark strip on the head's front, or nobody can tell where a box is looking.
- **The flip** is the body's turn about its length from -180 to 0 over 0.45 s with a hop, started by the left
  blade's flick; the two endings are still 0 apart to the trigger.
- **The burst** is a pose change in a tenth of a second (curled in with the arms at the bands, to arms and legs
  thrown wide and the head back), 1,100 degrees a second at the arms, which is inside what the R6 reference does
  for a few frames (section 20). The gun comes out as the hand comes in off the burst (0.34 s after it), not during
  it, and the first shot is 0.78 s after the burst: at half a second the draw was a snap.
- **An arm is kept out of the head by where it hangs from, never by how it is turned** (three takes; the user,
  first: "the arms of the player are going inside the character head", then of my fix: "the arms seem to rotate in
  the same place, it's twisting a lot, doing an axial rotation that is not really possible ... it doesn't even have
  movements to move forward with the arms like before").
  - **Why an arm ends in the head**: an R6 arm hangs from its INNER edge, half a stud under its top. Raised
    overhead by way of its side it is turned half round about the body's front-to-back axis, which lays its box
    over the head (0.47 studs deep, on 600 frames of 809); straight out to its side its top corner swings in under
    the head.
  - **The fix that was wrong**: turning the limb "through the front first, then out to its side" instead of by the
    least turn. That has a bad direction straight out sideways, and I had also widened the strokes so the arms
    spent the crawl there: the front angle ran from overhead to hanging while the arm pointed sideways, so its box
    spun about its own length where it was, and nothing reached forward any more.
  - **What holds**: the least turn (it never turns a limb about its own length), taken from straight out to the
    arm's own side for arms that work over the floor (`reach_R`: its one bad direction is in through the body; the
    least turn from hanging has its own straight up, exactly where a crawling arm reaches, and a hand lifted off
    the floor there swung the box round at 570 degrees a second). And the arm leaves its shoulder instead
    (`arm_slide`): by a stud when its outer face has turned to face the body overhead, which puts its box where an
    arm raised through the front would be, and by 0.55 straight out to its side. As a leg leaves its hip.
  - **The strokes are the first take's again**: the arm reaches far ahead (within 14 degrees of straight on), takes
    the floor and the body is drawn up to it and past it.
  - **Measured before showing** (`snare_preview.py`, and each arm's turn about its own length in the torso's
    frame): no more than 0.10 studs of an arm in the head, on 6 frames of the web's thrash; 150 degrees a second
    about its own length at most before the scene. A check that only counts the head would have passed the second
    take: measure the thing the fix could break as well as the thing it fixes.
- **The crawl is one clip for every boss** (`Assets/animations/Executions/crawl.py`, `Crawl.rbxm`): it knows nothing
  of the spider. The clips from before the scene pose the Torso too (`body_loops.py`): the game moves a root flat
  over the floor and the clip heaves, rolls and winds the torso on it; hauled, the root is where the line has the
  ankles. Each is cut out of the staging, so it is what the preview showed (seams 0.004 and 0.0001).
- **The crawl, the web and the haul** are acted in `crawl.py` and `snare_preview.py` (`webbed_limbs`,
  `dragged_limbs`), and drawn as blocks on the R6 reference's drawer before any render (`snare_preview.py draw`):
  from above is the view that shows a body on its front. A sheet of stills does not show an arm spinning about
  itself: that takes the number, or the video. Crawling, an arm goes out round its side and is
  planted far ahead, never over the top and never through the floor (in this frame the front IS the floor); one leg
  is drawn up and pushes, the other is dragged; the torso heaves up on each pull, rolls 14 degrees toward the arm
  that reaches and winds 11 from side to side. Hauled, each hand is set down by its shoulder and held to the floor
  while the body is drawn away from it, until the arm is at full stretch and tears loose.
- Checked in numbers before rendering: every box's lowest corner before the scene, and each limb's fastest turn in
  the torso's frame (arms 830 degrees a second at most before the scene and 1,080 at the burst, the head 470). What
  the corners found: the first fall pivoted about the body's middle and put its legs 0.48 under the floor (it tips
  over its feet now); a blow's nod tipped the chest under (it only flattens the lift now); and a body rolled 17
  degrees about its length sank its low edge 0.26 (it rides up by the sine of the roll). Left: 0.2 to 0.3 on a few
  frames, the hands as it lands and the feet as it starts to fall.
- **Render frames fill the temp volume**: four passes of this staging (about 3,200 frames each) ran it out of
  quota and the fifth hung with no error. Copy each run's videos out and delete its frame folder before the next.

**The crawl and the snare in the game (2026-11-28; played through a probe as numbers, not seen).**

- **A body's place before the scene is a function of the clock, never a sum of frames**: `BossesCore.CrawlDistance`
  (crawl.py's `pace`, added up once into a table) on both sides, and the haul's travel as two running sums built
  once (`Execution`'s `haulOf`, the staging's `line_pace` and `haul_share`). The server reads where the body is to
  stand the T-Rex and aim the net, with no message a frame, and a pause or slow motion holds both.
- **The three clips from before the scene are driven, not played**: each at speed 0 with its `TimePosition`
  written a frame, as the scene's two are. `Crawl` at the crawl's clock less `FROM`, wrapped (its cut starts a
  whole loop in, so a pull of the clip is a surge of the pace); `Webbed` from the net's landing; `Hauled` at the
  reel's clock less the 0.4 s its cut starts at, wrapped, so a hand is set down every 0.8 s as her blades take
  the line.
- **Their root is flat on the floor and moved by the game**: the body's middle at half a stud, its head the way it
  crawls (`CFrame.fromMatrix(at, heading:Cross(UP), heading, UP)`: an R6 root's up is the head's way and its look
  is down), following the floor under it (a 0.4 stud plate in Baseplate lifted nothing until it did). Hauled, the
  root is 2.85 ahead of the ankles the line holds, which is where the body's middle is with its legs straight, so
  nothing jumps as the line takes it.
- **Her clips are staged off one word** (`EExecutionStages.Snare`): `ExecuteWeb` at once, the net's flight by her
  Brood's own rule for the distance (`BossesCore.NetFlight`), `ExecuteLine` 0.15 s after it lands, `ExecuteReel`
  1.3 s on, the scene 3.2 s after that on the server's `Start`. Each is played over the last with a 0.3 s blend
  (0.1 into the reel, which the line's clip ends on).
- **The scene takes a body that is still moving** (the T-Rex's): its root goes from where it is as the take
  starts onto the `Victim` bone, eased out so the stamp's kick is felt at once, and its limbs change clips then. A
  hauled body has the scene's limbs from the start.
- **A staged run of clips keeps its moments in one record** (`Execution`'s `TSnared`: the web's start, the net's
  landing, the line's clip, the reel's, the scene), worked out once as the stage arrives. The first build worked
  each out again wherever it was needed (the body's place, the line's points, the limbs' clip time, the beats), four
  copies of one sum.
- **A beat that repeats while something moves stops when it stops**: the hauled body's hands were still being set
  down and torn off for the scene's first third of a second, after the body lay still (a Drag heard on nothing; found
  by the sound round's log, not by a playtest).
- **Clips set in the place through Tripwire are gone if Studio is closed unsaved**, and the next session finds the
  old ids playing with no error. `place_build.py clips` points every execution clip at its id again; its table of
  ids is kept beside `fbx/ids.json`, and a rebuild of the rig uses the same table (it held the old kill's ids until
  this was checked).
- **Read back** (five runs): the `Crawl` clip wrapping every 2.2 s with the body 9.5 studs on by the net; `Webbed`
  to 0.86 then `Hauled`; the body's root 0.1 studs or less from the scene's spot as `ExecuteKill` starts; the
  escape's limbs taking over at 2.50 with the rig's clip at 2.52; the thrown body's head turning over once in the
  air and its root on the floor 0.8 s after the kill.

**As built (2026-11-27; played in Studio through a probe, not seen: Studio was off screen).**

- **The bone.** `Victim` under `Root`, resting inside the thorax, made by the bake's `build` when the file has none
  (`victim_bone`) and given a sliver of skin by `export.py` as the `Tip` bones are, so it came through the upload.
  Its deform turns from the WORLD's axes (`victim_basis`), so in the game its `TransformedWorldCFrame` IS an R6
  Torso's CFrame (read back in a playtest: 0.0 studs and 0 degrees apart from 0.6 s on). The user's open Blender was
  not touched: the bone and the three new actions exist only in copies, and the next bake makes the bone again.
- **Left is right.** The first takes had the gun arm on the body's +X, which for a body facing the spider is its
  LEFT, and Roblox holds a tool in the right. `victim.py` now authors the limbs in a mirror (`S`): the torso's track
  mirrored going in, every part's matrix mirrored coming out. Same acting, the other hand; the renders before it
  are `ExecuteEscape_v5_close`, `ExecuteKill_v3_close`. Check a body's handedness against its facing before posing it.
- **The R6 clip.** Each joint's `Transform` is `C0^-1 * (the part against the Torso) * C1`, with Blender's
  (x, y, z) as Roblox's (-x, z, y) for spots and for a frame's axes alike (`victim.py`'s `r6`, 30 keys a second, legs'
  slides off their hips kept as translation). A KeyframeSequence built in lune (`r6_rbxm.luau`: Keyframe >
  `HumanoidRootPart` > `Torso`, both weight 0, > the limbs) uploads through Tripwire as an Animation from the
  `.rbxm` and loads at its full length. No Torso pose: the bone is the Torso.
- **Two whole clips, not an opening and two endings.** The kill and the escape are the same frame for frame to the
  trigger, so the client plays the kill and, told the ending 0.3 s before the trigger, starts the escape at the
  kill's `TimePosition` with no fade and stops the kill: no seam to author or blend. The same for the body's limbs.
- **The limbs never drift**: the body's track is held at speed 0 and its `TimePosition` written from the boss's
  track every frame (a pause, slow motion and a late rig all hold).
- **The rig's blend moves the bone too.** `inertialBlend` blends every bone, so for the clip's first 0.35 s the
  `Victim` bone is on its way from inside the thorax. The body is taken from where it lies onto the bone between
  0.35 and 0.75 s; the bone carries it nowhere before the blades close at 1.3 s.
- **Filming it**: `execution_cam.py` renders either ending through `BossesCore.EXECUTION_SHOTS` from a copy with the
  boxes baked in. The first shots at the jaws were too tight (the body filled the frame, the head was cropped):
  seen on the sheet, widened, rendered again (`preview/clips/Execute*_camera_sheet.png`).

**The scene's camera, after two rounds with the user (2026-11-27).** What they said of the first shots: "the
change of the camera is done the moment it explodes, it's too fast", "less fast changes, more focused on smooth
movements", then of one-move variants "still feel rough", "robotic", and of a shot that swung round after the thrown
body "the head of the giant spider lands on the left side... too much importance to the throw".

- **A cut never lands on the beat it is for.** Be on the subject before it happens and hold after; better, no cut.
- **Keep the subject in the middle and let the lesser thing leave the frame** (her head as it bursts the player's,
  not the body flying off).
- **Eased key to key is rough however few the cuts**: an eased key stops the camera on it, and a "Linear" one
  changes its speed there, because a uniform Catmull-Rom ignores how long each stretch lasts. The executions follow
  `Client/Utils/cameraPath` instead: a cubic spline in time through each shot's keys (speed and acceleration carry
  through every key, flat only at the scene's end), followed through a critically damped spring read a little
  ahead; a cut puts the spring on the new shot at its own speed. `anim/camera_curves.py` is the same path for the
  renders (checked equal to 0.001 on the kill's keys). The Intro stays on the game's own curve: the user preferred
  its variant without the smoothing.
- **Shots are chosen from rendered variants, not changed in the game first**: `anim/camera_variants.py` holds them
  as json for `execution_cam.py` / `intro_cam.py` (`SHOTS_JSON`, `SHOTS_SMOOTH=1`), renders in
  `preview/clips/camera_variants/`. Picked: Kill D, Escape B, Intro C. (The executions' since replaced by section 21's.)
- **A scripted camera takes a blow's kick as well as its shake** (`CameraController`'s scripted step now lays the
  recoil on too), and the player being finished feels each beat in full wherever the shot stands ("the player
  should feel the impact"): a shake is scaled by its distance from the player's body, so for them it is thrown at
  where that body lies, not at where the beat happens.
- **Two endings, one opening, one curve.** The client does not know the ending until 0.3 s before the trigger, so
  both endings' shots open on the same keys and are followed on the same path; the kill's is followed until the
  server says otherwise and the spring carries the view over to the escape's. One ending cannot be on the eased
  curve and the other on the smooth one.
- **When the view goes back.** On an escape at `StandAt`, as the clip stands the player up (their body is theirs a
  quarter of a second later, and a scene camera held longer leaves them in control without their own view). On a
  kill at the last shot's last key, which is past the clip's end: the scene's client state outlives the server's
  by that much, so from the moment the scene's body is gone (`Execution.Has`) a revive is an ordinary one. Before
  that was so, a revive in that last second was taken for an escape: the new body hidden twice over and the
  camera sent back before it was built.
- **A body copied from an avatar pivots on its Head** (a description body's PrimaryPart), and this scene tears the
  head off and bursts it before the body lands. `reviveFx.Crumble` centres the pile on the model's pivot, so the
  pile's burst and the revive's camera were where the jaws had held the head while the bricks and the new body
  were 16 studs away ("my camera is where I was killed and my head split"). The copy's PrimaryPart is set to its
  root before it is crumbled. My first fix pointed the camera at the pile's centre, which was the same wrong spot:
  when a fix changes nothing, the value it reads is the suspect.
- **Variant renders live in the scratch folder until copied**: a restart wiped the baked copies (`/tmp`) with five
  renders under way. Copy each video into `preview/` as it finishes, and keep the commands that rebuild the copies
  (bake the two clips into a copy of `Spider.blend`, then `victim.py`'s boxes into a copy of that per ending).

### Changing a clip on the same rig (2026-11-27: the Pounce, the Intro)

1. Write it in `spider_clips.py`, `measure` it, look at the poses, then bake into a COPY of `Spider.blend`
   (`blender -b copy.blend --python-expr` running `build([...])`, then save) and render from the copy: nothing
   reaches the user's open file while it is still wrong.
2. Render what the game will show, not only the clip standing at the origin: `pounce_preview.py` carries the rig
   along the leap's arc, `intro_cam.py` films the Intro through the game's own shots. Both read the game's numbers.
   The clip alone hid the worst of the first flight (a level body riding a 15-stud arc).
3. Keep the take being replaced: rename its renders `<Clip>_vN` before rendering the new one over the name.
4. When it is right, bake into the user's open Blender (pop the modules, `runpy` the `bake` build), put the Rig's
   shown action back to what it was, and save a copy for the export with `save_as_mainfile(copy=True)`. The open
   file is left unsaved for the user: it holds their own work.
5. `export.py -- <out> <Clip> ...` writes only the named clips. Check the rig did not move since the last upload
   first (bone heads against the last `.blend` backup: all 0), or every clip has to go again.
6. Upload each as an Animation, set the `AnimationId` in the place with the playtest stopped, write the ids to
   `fbx/ids.json` and `Assets/README.md` (the old ids kept in the note), copy the FBXs to `fbx/`, run
   `spider_clips.py json`, and change whatever names the clip's length or beats: the kit in
   `Data/Enemies/SpiderQueen.luau`, `BossIntroController`'s `SPIDER`, `BossesCore.INTRO_SHOTS`, and the effects
   preview's copy of the beats (`Assets/effects/spider/preview_spider.luau`, with the kit's README table).
7. Tidying the script afterwards: prove the clips did not move (every frame's skin against the module as it was
   uploaded, 0) instead of uploading again.

`render.py`, `pounce_preview.py` and `intro_cam.py` hide every object but the spider's mesh: the `.blend` also holds
its young and its sacs, and they stood in the first renders made after they were added.

### Reading a clip back in a playtest

Tripwire cannot film a playtest, so a throwaway LocalScript probe prints what plays (CLAUDE.md, "Before Calling It
Done", for where a probe goes and when it is deleted):

- **Its tracks**: every Animator under a Model named for the boss in Workspace, `GetPlayingAnimationTracks()` each
  `PreRender`, by `track.Animation.Name`: `Length` (the new upload is the one loaded), `Speed`, the `TimePosition` it
  starts and stops on, how long it played. A track seen for one frame and gone is a clip something stopped.
- **Its body**: the `Root` bone's `TransformedWorldCFrame` for where the body is (a Y of 16777216 is the parking
  spot: the body was hidden), the `Thorax` in Root's frame for a pitch the clip should carry.
- **Its cues**: wrap `spiderSounds.Play` on the module table (required by the `PlayerScripts` path) and print each
  name with the clip's `TimePosition`: every beat of the Intro in order, against the clip's own seconds.
- **Bringing the boss**: `conch.execute("boss SpiderQueen")` ten seconds after joining sometimes does nothing (the
  run is not ready) and says so nowhere. From the server (`run_luau_live`): `BossIntroService.Arrive(id, scale)` then
  `RoundService.HoldForBoss(entity)`, as the command does, and `BossService.ForceNext("pounce")` for a move. A
  forced Pounce at a standing player is the shortest leap; move the character 70 studs first
  (`character:PivotTo` from the server) for the longest.
- **What the server sent, in order** (2026-11-28, the turns): wrap `Network.Server.Bosses.Move.FireAll` (and
  `.Execution.FireAll`) from `run_luau_live`, guarded by a `_G` flag so a second call does not wrap twice, and print
  each move by its `EBossMoves` name with `time()`. Read beside the client probe's track starts it shows the move,
  the clip it played, its length (the new upload is the one loaded) and the yaw it ended on. A boss put off a
  player's side is the quickest way to its turns: move the character every few seconds (`PivotTo` from the server)
  to 100-120 degrees off its face at 30 studs; its range moves (charge, dive, volley) take some of the turns.
- **A lone player's execution can end the run before the scene** (2026-11-28, cause not found): after
  `RoundService.Stop()` and the boss brought by `Arrive`, the kill restarted the run at once (MatchService
  `returnToLobby` -> `Restart` -> `resetRun` -> `EnemiesService.ClearAll`), the boss went with it and the scene was
  aborted 1.6 s after the claim (Execution stages Claim, Crawl, Abort), twice in one playtest. Read an approach with
  a second player standing, or the first kill of a fresh playtest.
- What it found: the flight's speeds and its landing on 1.00, the landing clip cut on long leaps (below), the
  Intro's 12 s, its slow motion (0.30 from 8.21) and every cue on its beat.
- **An execution, end to end** (the T-Rex's, 2026-11-27): wait about 25 s after `start_playtest` before the first
  `run_luau_live` (requiring a Service sooner ran into modules not there yet); `Arrive` yields, so `task.spawn` it;
  `BossService.Execute(player)` answers true whether or not the kill landed and nothing is hurt while
  `TimeCore.IsCutscene`, so loop on it until `CharacterService.IsAlive` is false; `CharacterService.Revive(player)`
  in a later call, before the lock, for the escape. A lone player's kill ends the run, and Studio restarts it with
  the probe's state stale: one ending a playtest. What the probe reads: the `Execute*`, `Walk` and `Idle` tracks
  with their speeds, the body's root against the `Victim` bone, the Root bone's speed over the floor (a walk whose
  clip speed does not match is feet sliding), a point on the jaw against the floor, and `Workspace.ReviveBricks`
  for the pile. Keep every `run_luau_live` wait at 15 s or less and make no call in a playtest's first seconds:
  one that times out (30 s) may not have run, and three playtests after a timed-out call never brought the boss
  on (2026-11-27, cause not found): stop and start again rather than carry on in one.
  Found 2026-11-28: a boss brought at 31 s came up on the server and never on the client (no intro, no cue), and
  the same call at 55 s played; and a lone idle player is downed by the wave before then, so `Arrive` answers nil
  ("nobody standing"). The order that worked three times: wait 55 s, `RoundService.Stop()`,
  `UpgradesService.ResetRun()`, `EnemiesService.ClearAll()`, `CharacterService.Revive(player)` if they are down,
  `BossIntroService.Arrive(101, 1)` (it answers at once: the intro is the client's), 15 s for the intro, then
  `Execute` in a loop and `Revive` 4 s after the down for the escape.

### In the game (2026-11-26)

- **Exported and uploaded** by `anim/export.py` (headless on a COPY: the Mirror applied, the mesh split by material
  into `Bone`, `Neon`, `Steel` and `Dark`, a 0.03-stud sliver at each `Tip` weighted to it so the importer keeps the
  bone), then the rig and one FBX per action through the T-Rex's exporter. Ids in `fbx/ids.json` and
  `Assets/README.md`. The place's rig and set: Models.md section 16.
- **Coordinates**: the game's body frame is +X its left, +Z ahead; a `.blend` spot (x, y) is (-x, y) there. Every
  spot the data uses (the blades' lines, the stabs, the thread, the spit point) is converted once, in
  `Data/Enemies/SpiderQueen.luau`. Played at the `.blend`'s size (no ScaleTo).
- **The IK plants every foot the frame it takes the legs back from a clip** (its weight leaving 0), under the body
  as it stands then. The body can be moved under a clip (an intro's stage handed back to the server's spot, a turn
  onto an aim), and feet left where they were stepped home in turn as the clip handed over: every leg shuffling at
  the end of the intro (the user, 2026-11-27). A clip's first and last frames are the IK's stance, so planting there
  moves nothing. Fixed by reading the code; if legs still shift, the clip's last pose is off the stance.
- **The walk is `Client/Utils/spiderLegs`**: each blade planted on the floor, two groups of four stepping in turn
  (legs 1 and 3 of one side with 2 and 4 of the other), a step half a stride at the body's speed, the floor raycast
  under each new spot, the thorax riding the feet (height, pitch, roll, a dip as a group lands). The leg is solved as
  `solve_leg` does (coxa yaw, law of cosines, femur aim); checked headless in lune to put the tip on its target to
  0.000002 studs with the knee up, for every leg and target tried. Standing still, any foot off its rest spot steps
  home, so the body is in the clips' stance when a move starts.
- **The hand-over**: `EnemiesController.stepLegs` runs after the Animator and the blends; the legs are the IK's while
  the Idle is all the rig plays and the clips' for every other move, eased over 0.25 s each way. A one-shot a blend
  cut is still in `playingTracks`, so it asks the track `IsPlaying`.
- **A clip stands on the floor the body is on** (2026-11-27; "on a pyramid with all its legs in perfect position, the
  moment it starts attacking it loses that"): the clips are authored on a flat floor, so handed the legs whole, the
  body levelled out and every blade went to its flat spot. Under a clip the thorax goes on riding the floor under the
  legs, and a blade the clip has near its flat floor is kept that far over the real one (`floored`), fading out by 10
  studs up so a raised blade stays the clip's. The leg is NOT solved again from rest: the knee is opened or closed
  in the plane the clip bent it in and the femur turned (`settle`), or a lifted, twisted or held leg loses its pose
  for the walk's. A body carried through the air says so (`spiderLegs.Fly`, the Pounce), or its legs reach down for
  the floor it left (7.7 studs in the check). The Death is still flat. Checked headless on the real rest pose with
  made-up poses (slope, steps, a leap), not yet played. The bug the check found was a remembered pose gone stale (a
  joint's old write taken for this frame's), so a write is only trusted as "ours" on the frame after it was made.
- **The Pounce**: the server moves Root on `BossesCore.LeapPoint` (its arc), the client drives the same; Crouch to
  `Leave`, then `PounceAir` once at `PounceFlightLength / seconds` (read back in a playtest: leaps of 0.75, 0.93 and
  1.40 s played it at 1.33, 1.07 and 0.71 and reached 1.00 as they landed), then `PounceLand` cut in on the landing.
  The driver holds the body on its landing spot 0.5 s more (`LAND_HOLD`): the server streams no position during the
  flight, so let go on the landing a leap of about a second or more was stale, and the body was parked with its
  landing clip stopped on its first frame. Nothing in the clips or the renders could show it: it came out of the
  probe (a PounceLand that played 0.00 s with Root at the parking spot, on the 0.93 and 1.40 s leaps only).
- **A clip for a move of no fixed length is authored at one length and played at `length / seconds`**, with its
  last pose held a little past the end (0.2 s) so a late hand-over never finds it run out. A loop is for a motion
  that repeats (a walk, a hang); a leap, a fall or a throw is one motion however long it lasts.
- **The Brood**: BroodRise plays, BroodHang loops from its end, BroodDrop starts `BroodLand` before the landing the
  server sends. The silk is drawn from `BroodThread` up into the sky to the spinnerets (the Tail bone's tip).
- **Its young** (`Spiderling`) were this rig ScaleTo'd 0.22 on the same IK until 2026-11-27; they are now their own
  rig with their own clips and no IK (Models.md section 16): Idle, a Walk whose feet are solved per frame to a
  stride that matches the body's speed, a Bite landing at `EnemiesCore.ATTACK_CLIP_IMPACT`, and a Death onto the
  shell (`Spider/anim/spiderling_clips.py`).
- **The Intro**: its own shots (`BossesCore.INTRO_SHOTS.Spider`, authored on this rig) and beats
  (`BossIntroController`'s `SPIDER`): thread, touchdowns, landing, sharpening sparks found where the blades meet each
  frame, the coil (blades planted, the third pair braced), the rear-up, the screech (jolt, flash, its core flushed,
  a glint on each raised blade, the shake held to its end), the four blades' slashes and their slam, the jaws' snap.
  The shots from 7.3 (beside it for the coil, under it for the screech, at the floor for the slam, on the jaws and
  back for the title) were framed with `intro_cam.py`. Its screech is the T-Rex's roar standing in
  (`spiderSounds`' `Screech`) until its own voice has had a listening round.

- **The executions** (2026-11-27; `BossService`'s Execution section, `BossController/Execution`, `TEnemyExecution`
  in the kit): a player her own blow kills is not burst. Every client copies the body (`copyCharacter`), drops it
  onto its back where the clip picks it up, and from the scene's start stands its root on the `Victim` bone with
  its limbs on `Animations.Executions.Spider.Kill` / `.Escape`. The server walks her to 13.4 studs before the body
  (a pounce when that is not a short clear line), starts the clip, and settles the ending 0.3 s before the
  trigger: a revive asked for by then (bought, a wave's end, Heal All, the console) is the escape. Kill: the head
  is held in the jaws from the tear and bursts at the snap (`spiderFx.Crunch`), the body bursts into its pile where
  it lands, and she heals 10%. Escape: the gun the player held is drawn, fires three times into her mouth with its
  own flash, sound and bullet, the scene's body lands and is blended onto the player's new one over 0.3 s, then
  swapped for it (0.2 studs apart when read back). The player being finished sees it through
  `BossesCore.EXECUTION_SHOTS`, pulled in off walls, and gets the view back as the escape stands them up or, on a
  kill, as the down's camera. Console: `execute`, then `revive` before the bite for the escape.
- **Two bugs only a playtest showed.** The run ended under the scene alone: the match's own death listener ran
  before the boss's and found nobody alive (now deferred, and a claimed body is not down for good). And an
  escaping player's new body reached the client BEFORE the message that the ending was the escape, so it was never
  hidden or swapped in: a new body of a player whose body a scene has is taken without waiting for that message.

As built: 14 clips plus the Death in `Spider.blend`; Blender's deform matches the numpy clips to 0.00001 studs.
Exported, uploaded and played in Studio on 2026-11-26 (every move forced once through the console, one player).

---

## 20. How R6 movement clips move (studied 2026-11-27, for the execution's player)

Six clips of an R6 movement kit (run, land, fall, jump, crouch walk, idle), kept with the tools that read them in
`Assets/animations/R6Reference/` (its README has the commands), read out as body measures with a lune script: the torso against the root, each limb's swing from hanging
toward the front and out to its side, how far it has slid off its joint, the head against the torso. **Studied, not
copied: no pose or timing of theirs is in our clips.** Roblox's own old R6 clips (run 180426354, fall 180436148, jump
125750702) move differently (the torso within 3 degrees of upright, limbs alone acting): that is not the look to
match.

| Clip | Torso | Legs | Arms | Head |
| --- | --- | --- | --- | --- |
| Run (0.67 s loop) | leans 34 to 39 degrees, bobs 0.35 to 0.74 studs low twice a cycle, twists 11 each way | swing 95 to -84, slid up to 1.6 studs | 138 to -60 | -12 to -18: held back against the lean, eyes ahead |
| Land (0.47 s) | drops 1.18 studs in 0.1 s and comes 0.4 ahead; the lean comes after (0 at the hit, 42 at 0.2 s), held to 0.32 s, then up slowly (still 0.5 low at the end) | stay standing full length where they stood (0.6 ahead of the root), one upright, one leaning 26; the torso sinks down over them | from up behind and wide, down to hang beside the legs with the hands on the floor ahead at 0.22 s | thrown down a beat after (80 degrees from upright at 0.22 s), up before the torso |
| Fall (0.78 s loop) | leans 7 to 15, breathing | one back 15 and slid up 1.1, one ahead 15 to 25 | out sideways (about 80) and up (150 to 180), flapping, each on its own beat | 1 to 9 |
| Jump (0.3 s) | back 5 first, then forward 7 | one slid up 1.0 then the other | back 16, then swept out to 78 | back 14, then forward 9 |
| Crouch walk (1.15 s loop) | 0.67 low, leans 21, rolls 5 each way | 32 to -55, slid 0.4 to 1.3 | one level across the front (96, in 45), one hanging out 26 | -7 |
| Idle (5 s loop) | sinks 0.08 and back | 3 back, 5 out | 7 back, 5 out | 3 to 5 |

What that says about posing an R6 body:

- **The torso does the acting**: it leans 20 to 40 degrees, drops over a stud, bobs and twists. Limbs follow it.
- **Legs leave their hips** (up to 1.6 studs): that is the knee. In the air a leg is drawn up along its own length.
  On the floor it is the other way about: the legs stay standing full length where they stood, and the torso sinks
  down over them. Hung from the hips of a bent torso, their tops stick out behind it.
- **Arms go out to the sides**, not only front and back, and far (80 degrees out in the fall).
- **The two sides never mirror**: one leg slid up and back, the other ahead; arms on different beats.
- **A blow is taken in order**: the drop, then the lean, then the limbs thrown, then the head. Peaks are a tenth of
  a second apart.
- **It is fast and dense**: 60 keys a second, arms at 1,400 to 2,400 degrees a second for a few frames, the drop at 21
  studs a second. What reads as smooth is the order and the follow-through, not slowness.
- **The head works against the torso** to keep looking where the body is going.

**Read a reference clip as drawings and in world space, not as joint angles.** The first reading here was a table
of angles in each joint's own frame, and it was wrong where it mattered: it took the legs for hanging from the
hips and slid along themselves, so our first landing had them sticking out behind the torso, and the user called
it strange twice. Every part's box drawn from the side and the front for each keyframe, ours beside theirs on the
same drawer, showed it at once.

In the escape (`anim/victim.py`, `awake`): the landing is the torso dropped 1.1 studs in an eighth of a second, its
lean arriving after, the legs planted where they land (`planted`: one upright, one leaning 24 degrees, feet on the
floor and not sliding), the free hand down on the floor ahead, the gun arm thrown back and out to keep it off the
floor and brought round onto the spider on the way up, the head thrown down and then up at the spider before the
body is; in the air the arms are out sideways and one leg is drawn up; held, the forward-kicking leg is drawn up and the
free arm waves out to the side.

## 21. Execution cameras, first person and the slow motion (both bosses, 2026-11-28/29)

Three rounds with the user on the T-Rex's and the Spider Queen's executions (the scene the player being finished
watches). What was asked: "the camera needs work... make variances... the most satisfying and juicier it can be",
then first person for a player who died in it, the whole match in slow motion, and the T-Rex's clips fixed where the
body went through his skull. The picks are in the game (`BossesCore.EXECUTION_SHOTS`, `EXECUTION_SLOW`); first
person and the daze are previews only.

### Films of the real scene, not Blender boxes

The effects previews already record each execution in ror (`Assets/effects/trex/preview/<kill|escape>`, the Spider's
in `Assets/sounds/Review/SpiderQueen/film/<kill|escape>`: the clip, the body, every effect, every `SND` line, the
scene's clock 0.6 s in, the boss's frame the world's). `ror video <record>/scene.rbxm --playback <fixed playback>
--camera-track <file> --times <file>` plays one back through ANY camera: a variant costs seconds, with every effect,
and the sounds mixed from the same record (`Assets/effects/trex/mix_sounds.py`, one gain `-8.5` for every video).

| File (`Assets/models/Bosses/`) | What it is |
| --- | --- |
| `execution_variants.py` | the library and round 1: `Recording` (any bone, the mouth, the body at any scene second), the game's camera path (`Spider/anim/camera_curves.py`), the game's shakes, kicks, jolt and drift laid on (`Juice`, numbers from CameraController, BossController and Execution.luau, beat list `BEATS`), the wait's glide, the escape's hand-back pose, `Slow` (the match's slow motion), `report` (where the mouth, head and body sit on screen), `luau` (a variant's keys as BossesCore lines), the variants A-D and `Current` |
| `execution_first_person.py` | rounds 2-3: the picks in slow motion (`Pick`), a teammate's view (`Squad`), first person (`FirstPerson`): the head's eye, the arms filmed apart and laid over, the daze, the black, the audio treatment |
| `compare_variants.sh`, `compare_round2.sh` | labelled side-by-side grids, silent |
| `../../effects/trex/bake_clip_rbxmx.py` | a T-Rex clip changed since its upload, as a KeyframeSequence ror plays (from `trex_clips`, no Blender). Validated: the unchanged opening plays pose for pose like the uploaded clip. Bake into a folder of its own and mount that as `Anims` (two sequences of one name in one folder are two clips the preview cannot tell apart); `TREX_RECORDS=<folder>` points the camera tools at recordings made that way |

Env: `ROR_ROBLOX_CONTENT`, `VARIANTS_SCRATCH` (work folders), `ROR_REE` for a fresh recording. Videos land in
`<Boss>/preview/execution_variants/`.

### ror facts this cost

- `--times <json>` draws exactly those playback moments, one frame each, into a video: slow motion and hit-stops
  are a list of times, and the camera track is keyed by the same times (strictly rising: a frozen clock steps by
  1e-5).
- A recording's `motion` keys can be edited: a part moved 500 under the world for a window hides it (the body out
  of its own first-person view); an `actions` `set` `{"Transparency": 0.75}` at a time shows it see-through.
- `--background transparent --format png` gives RGBA frames: the first-person arms are a model of their own (a
  hand-written rbxmx of Parts), posed by a playback in the camera's frame with the camera at identity, and pasted
  over the scene's frames.
- `ffmpeg -vf "select=...,fps=N"` repeats the last frame across a gap in the selection: sample with `fps` FIRST,
  then `select`, or a sheet shows one frame ten times.

### The user's picks and corrections

- **Third person: the Spider Queen's A (profile) for both endings, the T-Rex's B (ride the throw) for both.** B was
  sent back once: "the camera went below the floor" (two keys 0.3 s apart from y 3 to 11 made the spline dip to
  -0.85: add a key between) "and it should have a little more distance from the player" (about 30% further).
  Every view keeps its eye above the floor, as the game's `clearView` does.
- **Lay the game's shakes and kicks on every render** (they were missing from the first Blender variants).
- **An escape ends on the player's own camera** (`CameraController.ReturnPose` at the default zoom): the old shots
  cut to it at StandAt.
- **A letter is one idea for both endings**: the kill and the escape open on the same keys to the Trigger (the
  client learns the ending 0.3 s before it), so they are designed and picked as pairs.
- **What blocks a shot**: the body held before her face hides the bite from in front; her throwing blade lies across
  her face at the snap (go under or over it); a skull close up fills the frame. Read the recording's bone tracks
  (`Recording.at`) before keying, then `report`.

### Slow motion for everybody (in the game)

- Round 1 slowed only the scene and ran it fast after to catch up: "it seems that it also speeds up because of
  that". The game's slow motion is the MATCH's time scale (`TimeService.SlowMotion`, mirrored to every client):
  nothing catches up, the match just runs behind, and first person, third person and teammates slow on the same
  beats. "Make sure it slows the time with timescale so everything slows down."
- `BossesCore.EXECUTION_SLOW[set]` holds `Open`, `Kill`, `Escape` beats (scene second, scale, real seconds in, held,
  out). `BossService` schedules `Open` as the scene starts and the ending's as it is settled; a beat after the
  settle that both endings have is written in both. `TimeService.SlowMotion(beat)`: one already holding keeps the
  slower scale and the later end.
- What follows the scale: the enemies' clock, enemy clips (`rescaleClips`), the scene's clock and camera path, the
  bosses' and abilities' effects, the local body's walk, jump and gravity, the kill's brick pile (`DownedController`
  passes `TimeCore.GetDeltaTime` to `reviveFx.Step`), and the mix, dulled while slowed (`SoundsCore.SetDulled` from
  `TimeController`, never while stopped: an intro's sounds play over a stopped match). Not yet: sounds' pitch,
  shot effects, impact sparks, damage numbers.

### First person (previews only)

Asked: a player who died in first person never leaves it; "videos with all the variants... like the fnaf death
screens"; the screen black when the Spider bursts the head and when the T-Rex eats the body; escapes stay in first
person (picked over popping out to third person at the payoff).

- **The eye** is the scene body's Head plus a little forward, on a stiff spring; **the aim** glides to a target per
  beat (`look`), and the view never turns faster than 170 degrees a second (it swung 400-770 past his mouth as the
  body flew up: "a snap camera position a little after is lifted"). A third of the head's roll is kept.
- **Where the head is inside a mouth** (held in her fangs, standing in his jaws, shaken in his teeth) the eye is
  kept out of it along the line from the mouth (`eye_out`), eased in over 0.4 s (0.15 snapped).
- **Before the stamp, look back level at his feet**: looking up at his head before he stomps "makes it feel like he
  is already flying".
- **The body**: out of its own view (as first person is now), but **seen through (0.75)** while her blades hold it,
  or the blades seem to grab "something in front of the player head, not the torso"; solid once torn away, so the
  head watches it thrown. Shown solid it filled the screen.
- **The arms are the viewmodel's** (sleeves 0.3 wide from shoulders behind the camera) and **only while crawling
  or holding the gun or the bomb**: "not needed when the character is grabbed". "Too much space of the screen":
  every pose further out and lower. "Too robotic and not smooth": the hands follow their pose on a critically damped
  spring (11 rad/s, on the scene's clock) and lag the view's turns (0.09 studs per rad/s, at most 0.3), the crawl a
  reach-and-drag one hand after the other; no blends on a timer, no noise wobble.
- **Dazed, so the real player sees less** (the user's idea): a daze that climbs with each blow and swing (each of the
  T-Rex's five shakes) and fades (fast once fighting back, or once tossed so the fall reads), drawn as blur, double
  vision, a darker greyer picture and an edge tunnel that also closes with turning speed (field-of-view restriction
  is the measured cure for motion sickness), heard under water; a big blow rings (a 3.7 kHz tone), the blast whites
  out. Capped at 0.8: at 1 nothing reads.
- **Black on the death**: two frames of dark red, then black, the sounds going on (muffled inside the T-Rex).

### The T-Rex's clips fixed (uploaded 2026-11-29)

- **Escape: the player's head went up into his snout** standing in his jaws: they were 25-32 degrees open, less
  than a standing body. `E_ROOM` opens them 1.1 studs more for the hold (40-47 degrees); `victim.py`'s `brace` stands
  the player under the upper teeth by itself.
- **Kill: the body came down through his upper jaw.** Gaping 130 degrees his mouth opened straight ahead while the
  body fell straight down. First fix, rejected: pushing the body out round his snout ("pretty obvious that you're
  moving it roughly"); section 16 already said it: **a fall keeps its arc; what gives is what it lands on.** Second
  fix: from the Trigger he tips his head back and opens a little less (`X_MEET`), so his upper teeth line (88-96
  degrees) is past the body's fall (82-87) for the last 6 studs. Measure it: the angle of the body off the maw
  against the palate line and the lower jaw line, frame by frame, before rendering.
- **Read which video a screenshot is from** (its label): the "escape" complaint was the kill.
- Uploaded: T-Rex ExecuteKill 76246525105613, ExecuteEscape 72780611781370; the player's VictimKill
  130412869254592, VictimEscape 140005044089486 (old ids and `_v1` files kept, `fbx/ids.json`, `Assets/README.md`).
  Recipe: bake the clips into a COPY of `TRex.blend` (`trex_clips.py` run as `bake`), `export.py -- <out> ExecuteKill
  ExecuteEscape`, `victim.py r6` then `r6_rbxm.luau`, `python3 victim.py bomb` against `DYNAMITE` (unchanged this
  time), Tripwire `upload_asset` as Animation. The four ids were set on the Game place's
  `ReplicatedStorage.Animations.Enemies.TRex` (ExecuteKill, ExecuteEscape) and `Animations.Executions.TRex` (Kill,
  Escape) and saved on 2026-12-05 (it had played the `V1` takes until then); still to do: fetch the new uploads into `Assets/effects/trex/preview/rig/anims`.

## 22. A swing in code: keys and a spring (the Spatula, 2026-12-02)

`src/Global/Client/Utils/spatulaMotion.luau` swings the Spatula with no clip: pure code that the game's body, first
person and the ror preview all pose from the same numbers (section 15's rule: every path blends).

- **A swing is keys** (the palm's place, the blade's tip and face directions, at shares of the swing's time) **and
  the hand rides a stiff spring after them** (rate 42, damping 0.72: a little under critical, so it carries through).
  A swing begins from wherever the hand is, so one caught by the next turns into it instead of jumping.
- **The keys follow the first-person rule**: a quick draw back (a tenth of the swing), a fast strike through the front,
  a slower way home. Forehand and backhand take turns, so a held stream rocks back and forth; the big move (the flip)
  is its own keys, a scoop from low that snaps up and over.
- **The faster gun plays the same keys faster** (`Swing`'s interval, from the Fire Rate card), never other keys.
- **What times off the swing is the motion's**: `ImpactAfter` (when the blade crosses the front: the smack's effects)
  and `IsCutting` (from the draw back's end through the follow-through: the only time its trail is lit, VFX.md 30).
- **Keys pass through each other, never ease to a stop at each** (the Dice Cup, section 25): a smoothstep a segment
  stops the motion dead on every key, so a slam stops on its release and sets off again, a jump a spring cannot hide.
  A cubic through the keys (each key's speed the mean of its two sides', still at the start and at rest) keeps the
  speed through them. **A hand fixed to the thing it holds** follows it; a hand worked out each frame (the wall's
  point nearest the shoulder) slides round it when the thing turns, and the arm snaps after it. **Measure the arm's
  turn a frame before tuning** (a lune run of the pure motion module at 60 frames a second): a smooth move rises and
  falls a few degrees a frame; a snap is one frame of ten.


## 23. A staff held upright, cast and raised in code (the Lightning Staff, 2026-12-02)

`src/Global/Client/Utils/staffMotion.luau`, built as section 22's Spatula swing is (keys the hand is sent along, a
stiff spring after them, pure so the body, the viewmodel and a preview pose the same numbers); `StaffController` writes
it (the right arm reached at the palm after the Animator, the tool's grip weld, first person's Poser).

- **Held as the reference pack holds it** (SamusDev's Awakened Mage: its hold transform has no turn, so the staff stands
  in the hand head up): the palm at the right hip, the staff upright leaning a little ahead, swaying. The first round
  was the Rifle hold, shouldered like a gun; the user: "Is strange how the player helds the staff, like a gun instead
  of an actual staff". The pack has no player animations of its own: the motion is ours.
- **A cast is a jab**: the head tipped at the target and the palm pushed forward in 0.04 s, held, home by 0.35 s (shares
  of 0.5 s, played faster with a Fire Rate card).
- **The thunder strike is a raise and a slam on its beat**: raised over the head by 0.12 s, held while the crystals
  gather it, brought down at the target by 0.33 s, as the bolt from the sky lands at the data's 0.3 s. Its keys are its
  own seconds, never sped up, so the slam stays on the strike.
- First person draws the same frame off the eye pushed 2 studs further out than the Spatula's: nearer, the raise filled
  the right third of the screen with the shaft.
- Seen in ror only (`Assets/effects/lightning/preview.sh`: `play`, `staff`, `fp`), not on a real R6 body in a playtest.

## 24. A box carried on the shoulder, its beat in code (the Boombox, 2026-12-03)

`Client/Utils/boomboxMotion` (pure, sampled each frame), posed in both views by `BoomboxController` (third person after
the Animator, first person through `Posers.Shoulder`, Viewmodel.md 15). Keys and springs, nothing snaps (sections 15
and 22).

- **The carry**: the box's base on the right shoulder and on the forearm held out level under it: the right arm turned
  about its shoulder's line only (`ArmPitch`, `ArmFrame`), so its top face lies flat under the base, never rolled onto a
  corner as a reach to a point turns it. The palm (the data's `Hands`) is a unit ahead of the case's middle, so the box
  stands forward of the shoulder beside the head (0.3 studs off a 1.25 head).
- **A beat**: keyed lift, pitch and roll on a fast spring (BOX_RATE 34), peaking at BoomboxCore RELEASE, when the
  speakers punch and the ring leaves; the head nods on the same keys (the Neck's Transform after the Animator, put back
  when the tool goes). Cones and radiators punch on an ease to RELEASE and back over 0.2 s, never behind their rest.
- **The build and the drop**: a drop due (the charge at 3 of 4) and a beat within 1.4 s, the box eases up 0.32 studs
  front up over 0.4 s, shivering at 9 Hz; the drop's keys slam it down from there on a spring 1.6 times as stiff, then
  one bounce. The trigger let go, the build settles back.
- **The antenna**: an underdamped spring kicked by each beat, held to the 9 degrees its sunk foot allows (Models.md 32).
- Seen in ror only (`Assets/effects/boombox/preview.sh`: `side`, `front`, `close` at half speed, `idle`), on a stand-in
  body of plain parts, not on a real R6 body.

## 25. A cup shaken and slammed, its dice rattling, in code (the Dice Cup, 2026-12-03)

`Client/Utils/diceMotion` (pure, sampled each frame), posed in both views by `DiceController` (third person after the
Animator, first person through `Posers.Cup`, Viewmodel.md 16). Keys and a spring, nothing snaps (sections 15 and 22).

- **The shake is added on top of the keys, not keyed**: jerks side to side at 10 a second over 0.17 s, each
  swinging the mouth with it, under a sine's hump so it starts and ends at nothing; the keys meanwhile cock the cup up
  and back, and the shake rides whatever they do (a shot asked mid-slam shakes from there).
- **The slam** lands on `DiceCore` RELEASE (0.22 s): out and down, the mouth at the aim, a beat held, then back mouth up
  by 0.7 s as the new dice drop in (0.4 to 0.6 s: falling, then a hop as they land). A shot asked before they are in
  fills the cup at once.
- **The dice rattle on their own Welds** (`diceMotion.Rattle`): knocked and turned on sines of their own beats, so the
  two never move as one, at the shake's strength, and now and then at rest (2.6 s apart, give or take 1.1) a short
  clatter dying over 0.28 s: the cup is never quite still.
- **The gold breathes** (the mask's EmissiveStrength) and flares at the slam and as the new dice land; luck lights it
  more a throw at a time, and once the lucky throw is ready it throbs (`DiceController`, VFX.md 58 round 2).
- Seen in ror only (`Assets/effects/dice/preview.sh`: `hand` at a quarter speed, `idle`, `fp`, `cup`), on a stand-in
  body of plain parts, not on a real R6 body.

**Round 2: "it snaps the player arm instead of going smoothly" (2026-12-03).** Measured before tuning (a lune run of
`diceMotion` through a shot at 60 frames a second, the arm's turn a frame from the R6 shoulder to the fist): 11.7
degrees in one frame at the slam and 11.6 on the way back up, where nothing should be fast. Three causes, three fixes:

- **The fist slid round the cup.** It was worked out each frame as the wall's point nearest the shoulder; as the mouth
  swung through the arm's line that point ran round the cup and the arm whipped after it. A hand holds one spot: the
  grip is fixed in the cup's frame (`diceMotion.Tune.GRIP`, where the old rule put it at rest). The way back up went to
  under a degree a frame.
- **Every key eased to a stop.** A smoothstep a segment made the slam stop dead on its release key and set off again
  for the follow-through. The keys are a cubic through each other now (`hermite`, each key's speed the mean of its two
  sides'), still at the start and at rest: a thrown arm keeps its speed through the moment the dice leave.
- **The cup's tip drives the arm**, as the fist rides it: at TURN_RATE 30 the tip turned the cup 34 degrees in a frame.
  At 12 (and the hand's spring 52 to 40, the shake 14 to 10 a second, the cock earlier and further out) the worst frame
  is 4.2 degrees and the turn rises and falls over the slam (`1 2 2 2 3 2 4 4 1 3 4 4 3 2 1` a frame).
- **The arm blends in when the cup comes out** (`DiceController` ARM_IN_SECONDS, 0.25 s from the Animator's pose):
  written straight on, it jumped to the cup in a frame.

Still a stand-in in the films: the real R6 arm and the blend in have not been played.

First person's fist is Viewmodel.md 16's: the same grip pushed a little off the cup (its arm is a block as thick as the
cup); a grip on another side of the cup was tried and sent back.

## 26. A guitar strummed, in code (the Electric Guitar, 2026-12-03)

`Client/Utils/guitarMotion` (pure, sampled each frame), posed in both views by `GuitarController` (third person after
the Animator, both shoulders and the neck; first person through `Posers.Guitar`, Viewmodel.md 17). Keys and springs,
nothing snaps (sections 15 and 22).

- **The carry** (hold/pose.py's): slung across the front, the strum point at the right hip, the neck raised 25 degrees
  to the left and swung 25 forward off the chest, the strings' face ahead and tipped a little up; a slow sway.
- **A strum is a stroke of the pick**, down and up in turn (odd counts down): the hand cocked over the strings, through
  them on `GuitarCore` STRUM_RELEASE (0.07 s, when the wave leaves), on past them, home by 0.3 s, on a stiff spring (rate
  55, damping 0.7). The guitar jolts on its own looser spring (rate 30, 0.45: it rocks after), the head bangs, the
  strings shiver (a decaying 27 Hz sine on their Weld) and the outline flashes as the pick crosses, not on the press.
- **The fretting hand changes chord** every second strum (four places up the neck), as the pick crosses.
- **The pyro due** (every inlay lit): the neck rises 0.12 radians and trembles at 11 Hz, the strings buzz, the outline
  strobes, the full meter blinks. **The pyro** is a windmill: the hand thrown high over the strings and slammed through
  them on the release, the neck thrust up half a radian and out as the arc of fire goes, the fretting hand sliding down
  to the body, held to 0.5 s, home by 0.8, the head banging hardest.
- **First person** (2026-12-03): faced ahead as third person carries it (Viewmodel.md 17), its jolt at 0.6 and its
  neck's raise at a quarter: faced ahead the raise swings the neck up the screen, and the pyro's thrust put the
  headstock on the crosshair. The fist stands further out of the strings (`StrumHandFirstPerson`), in front of them:
  a strummer's forearm lies along the body's top front edge and the hand sweeps across the strings in front of the
  body, swinging from the elbow (JustinGuitar's and Fender's strumming lessons, looked up 2026-12-03), and at third
  person's distance the first-person fist, a block an arm's width across, sank through the body.
- Seen in ror only (`Assets/effects/guitar/preview.sh`: `front`, `side`, `close` at half speed, `idle`, `fp`), on a
  stand-in body of plain parts, not on a real R6 body.

## 27. A whip cracked, in code, its lash on bones (the Whip, 2026-12-03)

`Client/Utils/whipMotion` (pure, sampled each frame) for the hand and the lash's shape, `Client/Utils/whipLash` writing
that shape on the lash's bones (Models.md 34), posed in both views by `WhipController` (third person after the Animator,
the right arm reaching for the palm; first person through `Posers.Whip`, Viewmodel.md 18). Keys and springs, nothing
snaps (sections 15 and 22).

- **The hand**: carried in front of the hip on the right, the handle level and the coil hanging off its front. A crack
  is an overhand throw in keys on a stiff spring (rate 46, damping 0.7), timed as shares of the crack's beat so a
  faster gun keeps its shape: up over the shoulder for the wind-up (0.42 of the beat, eased in and out), held there a
  little further back while the lash lays out behind (0.08), then out from the shoulder toward the target for the
  throw, speeding up all the way (eased in), the wrist pulled back, down and dipped as the cracker breaks
  (eased out), home 0.45 s after. The throw follows the target up or down. Each crack is thrown about the line from
  the shoulder to the target, rolled off overhand (the wind-up and the lash's plane on that arc, so the target stays
  in it). Third person 20 degrees to the right: the arm up and a little to the side, the lash laid out behind (0.4
  radians past straight back, `OVER_LIFT`), its loop rolling out over the top of the line, then snapped down (the wrist
  0.55 studs down, dipped 16 degrees). Rolled 65 the arm and the whip swung out to the right side (2026-12-03), and with
  the loop curled under the line the lash laid out behind went by the back. First person 74 degrees to the left, its
  loop curled under: there the wind-up is above the screen and the roll only turns the loop across the view instead of
  edge on along it (rolled right, the handle's butt swung out of the arm). Cracks take turns 9 degrees either side, so
  a stream does not repeat. The right arm reaches so a point 0.65 studs up its fist (`HAND_GRIP`) is on the palm, not
  its end face: there the whip read as held at the fingertips.
- **The arm raised over the head** (2026-12-03, "the arm going through the body"): an R6 arm hangs from its inner top
  edge (section 20), and WhipController's least turn from hanging to overhead goes out by way of the side, so the raised
  arm lay over the head (0.38 studs into it) wherever the hand was put. The arm is pitched first, about the torso's side
  to side, then turned the least the rest of the way (`reachArm`; the pitch counted from -90 to 270 degrees, so it never
  flips overhead): raised forward and up, it stays in its own column beside the head. In third person the hand's keys
  are blended on an arc round the shoulder (`arcLerp`): in a straight line from the hip to overhead it passed a third of
  a stud from the shoulder, where the arm flipped about its own length (2,400 degrees a second for a frame). The wind-up
  hand is at (1.3, 1.5, 0.35), a little out of the arm's column with the throw's roll: at 1.8 the arm leaned out 35
  degrees and twisted 800 to 2,400 degrees a second going up. Measured on the film's R6 body
  (`Assets/effects/whip/preview.sh` with Context.Measure): nothing in the head, at most 0.15 into the torso through the
  throw (0.2 to 0.28 at rest, the arm against the torso's corner), the arm's turn about its own length at most 231
  degrees a second.
- **The lash only bends in its own plane** (the handle's), so its shape is one heading for each of its 17 stretches,
  kept unwrapped down the lash (the coil winds past a full turn twice), and a length for each. A bone turns by what its
  stretch's heading moved past the one before's, and sits out along its rest offset by how much the stretch before it
  is stretched. Blending two shapes is blending their headings: from the coil to a straight line rolls the lash out the
  way it is wound, as a real one unrolls.
- **The crack** (WhipCore CRACK_AFTER, 0.28 s, over the gun's pace): the coil unrolls up behind the shoulder through
  the wind-up and its hold (the root first, its end trailing: STAGGER 0.6, 1.25 times its own length); then the throw:
  straight from the knot to a loop (0.11 of the lash's length across at the start, 0.05 at the end: at 0.9 to 0.32
  studs the throw read as straight) that curls under and runs out down the line, faster as it goes (p^1.4), the part
  past it opening into a V (0.5 radians short of straight back), the rest
  folded back under it, the lash stretching to the target's distance (most at its thin end: a stretch's share grows
  from 0.3 at the knot to 1 at the cracker); over the last 0.14 the end curl opens and the cracker turns over, so the
  lash is one straight line as it breaks (the frame an animator holds at the snap). Early in the throw the part behind
  curls 0.6 radians past straight back: level, it ran through the holder's shoulder.
- **After it, the follow-through**: a shiver runs back up the lash (0.5 radians at the cracker, fading over 0.1 s),
  then it falls as a thing let go does (90 studs a second squared): the part off the hand takes the slack curve as far
  as the line has dropped (out of the handle, bending down, one arc landing flat on the floor, never a corner), and the
  rest tips over level onto the floor; then it is pulled back in along the floor over 1.05 s, at its own length by 0.7
  of it and rolling up into the coil from its end from 0.42 of it, without a stop, and the coil tucks in with a small
  wobble (2026-12-03: hung straight down then flat read as two right angles, and a hang with a 1.3 s wait before the
  roll as stop-go). A crack thrown before that starts from wherever the lash is, so a held stream lashes from
  slack to slack.
- **No joint goes under the floor** (2026-12-03: after a crack the slack lash hung through it). WhipController casts
  down from the knot each frame the lash moves (the arena, or the lobby's world in the lobby) and `whipLash.Plane`
  turns the floor into how far along the plane's down it is (the world's down only partly lies in a tipped plane).
  `whipMotion`'s `onFloor`, last in every frame, walks out from the knot and turns any stretch that would reach past it
  just enough to touch it, and one already on it lies along it on the side it was heading (the hang leans forward so
  that side never flips).
- **The lash is bent in the frame it is drawn in that frame** (`whipMotion.StepHand`, then `StepLash`). Taken in last
  frame's plane, the handle turning about 20 degrees a frame through the throw swung the far end of a 19-stud lash
  under the floor by up to 4.8 studs for the 0.07 s round the crack (found by a playtest probe, reproduced in ree).
  Third person draws the held Handle where it is at PreRender (the arm moves it after the render); first person's copy
  is posed later in ViewmodelController's step, which calls `Benders.Whip` with its exact frame before taking the
  bones (Viewmodel.md 18). Checked: lowest joint 0.11 studs over the floor in ree (a stream, first person, aimed at
  the floor, aimed up) and 0.12 over 1,199 frames of held cracks in a lobby playtest, read as drawn (the part's frame
  at PreRender, the bones' transforms composed by hand).
- **What a whip costs at rest**: nothing of the lash. Once it is back in its coil (`whipMotion.IsCoiled`) and its bones
  written at rest, `bendLash` returns at once (no floor cast, no lash step, no bone writes), and the cracker's point
  (`whipLash.Points`, the ribbon's two attachments) is worked out only on a frame the ribbon is lit, the crack breaks
  or a spark pops. A holder's tool is looked up by name only when it changes (`track`). Through a crack it is one
  floor cast down from the knot a frame and the bones' writes.
- **The target**: where the server deals (WhipCore.Reach from the same feet and way), at the height of the aim's line
  from the head at that reach (`WhipCore.Tip`, 1.2 to 9 studs over the feet: always chest height read as unable to
  aim up), taken into the lash's plane each frame from the knot as it is drawn. The blow is still dealt on the holder's
  floor.
- **What was sent back** (2026-12-03, the first playtest): the lash through the floor after a crack; a wind-up of 0.06
  s read as a snap; nothing of the whip in first person at rest (its palm was under the screen) and the handle pointing
  down at rest in third person; every crack at one height; the falling line looked wrong where it landed (it swung
  down about the knot as a stiff rod). The web had little on animating one beyond the physics (a loop that speeds up
  as it runs out, one straight frame at the snap, the lash following through onto the ground), which is what the
  timing above keeps.
- Seen in ror only (`Assets/effects/whip/preview.sh`: `side`, `slow` at a quarter speed, `close`, `hand`, `idle`,
  `fpidle`, `play`, `fp`; the first round's films kept in `preview/round1`), on the game's own skinned model and a
  stand-in body of plain parts. On a real R6 body only by probe, in a lobby playtest (the floor check above): its look
  there is not seen.

## 28. A crossbow's shot, in code, its string one length (the Hand Crossbow, 2026-12-03)

`Client/Utils/crossbowAction`, called by gunAction's `Kick` and `Step` (so the held gun, everyone else's and the render
harnesses all play it). The generator's `state_at` was a picture of the cycle for Blockbench; the game's is the same
shape, quickened to finish inside the gun's half second (0.38 s):

- **0 to 0.035 s** the limbs spring 25 degrees forward and the knot slams down the rail after them; to 0.16 s they
  ring, 3.5 degrees past the brace, fading.
- **0.13 s** the lever lifts 40 degrees; **0.16 to 0.29 s** the string comes back to the latch; **0.28 s** the lever
  drops.
- **0.3 to 0.38 s** the next bolt rises out of the magazine onto the rail, a little past its seat and back (a back-out
  ease). It is hidden from the shot (it flew, `boltFx`) until then.

Every pose comes from the limbs' swing alone: the string does not stretch, so where the tips are says where the knot
is (`nockOf`) and how each half lies (`turnsOf`). A shot mid-cycle springs from where the limbs are. Checked frame by
frame in ror from above and from the side (`Assets/effects/crossbow/preview/stills*`) and in a lobby playtest.

## 29. Equipment that moves on the body: the Rex Legs' tail and the Rex Skull's jaw, in code (2026-12-04)

`EquipmentWearController/Joints` (one rig a worn piece, stepped each frame on every body within 150 studs of the
camera, not the camera's own body in first person) turns the meshes a piece exports with a `Pivot` (Models.md 36,
"Moving parts"): the tail's five bones (`Tail1` to `Tail5`, each on the one before it) and the lower jaw (`Jaw`, on a
hinge across the cheek bends). Nothing is a clip: every angle is a spring toward where the body's motion puts it, and a
trick jolts the springs (`EquipmentWearController.Jolt`, from `EquipmentTricksController/Local.Jolt`).

- **The tail**: standing it sways 2.6 degrees a bone either way (more toward the tip), one swing in 3.7 s, each bone a
  little behind the one before so the sway runs down it as a wave, and breathes a degree up and down; walking it swings
  with the gait (faster with speed, 4.2 a bone) and is held 4 up. A turn of the body is taken back off each bone (a
  fifth at the root, under half at the tip), so it keeps its heading and wags after; going up drags it down, coming
  down floats it up; a landing slams it down by the fall's speed. Springs: 12 rad/s at the root to 7 at the tip,
  damping 0.5, so each move overshoots once. **What is shown eases into the limits** (`soft`: the limit times the
  tanh of the angle over it) while the spring runs on up to 2.5 times past them: clamped, a bone hit its stop dead,
  and a tail at its stops (the roar's lift, a landing) read as rough.
- **The jaw follows curves, never a kick**: where it should be is the sum of a breath (1.2 degrees, once in 4.5 s), the
  roar's curve and a chomp's, and it follows that on a stiff, nearly damped spring (32 rad/s, 0.8) that rounds the
  corners; shutting, it stops on the upper teeth and a third of the speed bounces it (the clack). The first take drove
  it with a spring of 22 rad/s straight to 26 degrees open: open in a tenth of a second, which the user called "a
  snap ... not smooth at all". A chomp (stomp 10 degrees, shield bursting 7, growing 4) eases open over 0.08 s and
  shuts over 0.14, faster into the teeth.
- **The roar is one timeline for the body and the jaw** (`Client/Utils/roarPose`, read by BodyPoseController and the
  jaw): a breath in (the head dips 3 degrees), the chest thrown back 7 and the head reared 5 as the jaw eases open to 26
  over 0.34 s (a little past on the way), the head shaking side to side 7 degrees at 4.6 Hz through the breath with
  the jaw trembling 1.6 at 13 Hz, the jaw shutting into the teeth over the breath's last 0.24 s, then the chest and
  head easing back over 0.5 s with a small nod. Every beat starts before the last ends. The user asked for "a shake
  or something" on it. **The shake is a turn of the head, not a roll and not the hood**: the hood fits the head too
  closely to move on it, and its jaw's side bars sit 0.1 studs over the shoulders, so rolling or rearing the skull 3
  degrees about the head put them 0.3 into the torso (`check_joints` on a trial `Skull` group); the head turned on its
  own neck takes the hood along, and a turn lowers nothing onto the shoulders.
- **Tricks on the tail**: a stomp slams it down on top of the landing; the roar raises it 5 a bone and lashes it 4 at
  1.5 Hz, eased in and out over 0.35 s; the shield bursting flinches it up and aside (the side alternates); the shield
  growing flicks it. A lash at 3.2, then 2.3 Hz sat near the bones' own (1.1 to 1.9 Hz) and the two beat into a jerky
  lash (the logged yaw jumped -11, +11, +34 in tenths of a second): drive a spring well under its own frequency.
- **Limits are the model's** (`make_rex.py` `JOINT_LIMITS`: 10 a bone either way, 10 up, 8 down; the jaw 30 open):
  `check_joints` poses the set at every limit and fails the build if anything goes into the body or another piece, and
  `blocky/study/shield_fit.py` counts the tail curled and the jaw open in the Bone Shield's size.
- **Checked as numbers**: `preview_motion.luau` prints every tenth of a second the tail's summed yaw and pitch, its root
  bone and the jaw (`preview/motion/motion.txt`). What it showed and what changed: a rig starting at rest swung ±20
  degrees for a second while its springs found the sway (its first step now puts every bone on its sway); the body
  going up at a jump's 40 studs a second drooped every bone to its stop for the whole climb (the air term 6 -> 3.5 a
  bone); a stomp's chomp of 7 rad/s opened the jaw 5 degrees, unseen (10). No roar yet leaves the roar's clock at
  minus infinity: `0 * sin(infinity)` is NaN and took the whole tail with it (the log printed `-nan`); a term of a
  timeline that may not have begun is guarded, not multiplied by 0.
- **What comes out of a moving head is placed in the head's own frame.** The roar's breath was placed off the head's
  middle along its look flattened to level, 0.45 under it: with the chest back and the head reared, the jaws rose and
  the breath stayed, so it came from under the jaw (the user's picture, 2026-12-04). Now it leaves between the teeth
  two thirds along the snout, `head.CFrame * (0, -0.1, -1.5)`, along the head's look tipped 10 degrees down with the
  jaw, and follows the shake (`preview/roar_profile.png`).
- Seen in ror (`Assets/effects/tyrant/preview_motion.sh`: `side`, `front`, `self`, on a stand-in body whose walk,
  turn and jumps the script plays); the split meshes uploaded on 2026-12-04 (Models.md 36). Read back in a lobby
  playtest on a real avatar the same day (the welds' C1 and the Neck and RootJoint C0 every tenth of a second, from
  the client): 65 MeshParts, none blank; the tail's tip swaying about 0.7 studs side to side over 2.4 s standing; a
  roar (forced at a booth: tricks play only in the range) opening the jaw to 20 degrees over 0.25 s, the chest back 7,
  the head shaking, all shut and settled 1.4 s later. Not watched by eye, no picture taken.

## 30. The Brood set moving on the body: six legs, the abdomen and the fangs, in code (2026-12-04)

`src/Global/Client/Controllers/EquipmentWearController/Brood.luau`, stepped from `Joints` on every body near the camera
(not the camera's own in first person). Each joint follows a target built in layers on a spring a little under
critically damped (a strike overshoots a hair and settles), and is shown eased into make_brood.py's `JOINT_LIMITS`
(`soft`, tanh), never stopped at them; the limits are mirrored in its `LIMITS`.

- **Standing**: each leg breathes on its own phase (1.5 degrees), and now and then one twitches open (a share of its
  shin's open, 0.28 s), more often and farther as the legs' hunger fills; past 60% they tremble. The abdomen sways
  slowly and breathes; the fangs flutter.
- **Walking**: the legs in two alternating threes (Upper Right, Middle Left, Lower Right against the rest), each lifted
  as it swings forward (3 degrees each, `GAIT`: check_joints walks neighbours through it against each other); the
  abdomen sways with the gait, bobs a step, and keeps its heading through a turn (9 degrees out as a run turned in the
  film). In the air the legs spread; a landing braces them down.
- **A stab** (round 2: the leg itself strikes): of the free legs the build's reach map holds clear for the body
  (`BroodReach`, Models.md 37 "Round 2"), the one whose hip is nearest it (round 3, the user: "the legs that are more
  close to the zombie are used instead of the ones that are further"; it was by row and bearing, never the last leg,
  which sent far legs across); a leg mid-stab is not free, so the nearest two take turns. Its joints are solved to put the blade where it aims (`solveFor`: the nearest
  of its seed poses refined by damped least squares, the build's own solver), cocked by 0.05 s (the blade 1.1 studs
  over the line and half the way back to rest), driven by 0.1 (0.35 studs past the near side of the body's chest,
  fastest as it lands: the server lands the blow at 0.11), held, home by 0.4, on a stiffer spring while it strikes.
- **The impale**: every leg reared by 0.28 (lifted, shins wide open), trembling at the top, slammed at 0.42 (the
  server's `WINDUP`: the blow lands then), settled by 1.05. The abdomen rises and is slammed down, the fangs spread and
  snap.
- **The bite** (heads, 2026-12-04; the user: "make the legs only grab the head ... the whole body can still explode
  normally", eaten "whole like the spider queen does on the player"): the leg whose stab is in the head (its strike's
  target within 1.5 studs, holding on from its strike pose), else the free one whose hip is nearest, spears it where it
  came off (`Brood.Skewer`), the body falling on headless or bursting; the head is brought along an arc to just before
  the mouth on the carrying leg's side (`OFFER`, in the torso's frame, where the leg reaches without crossing the face)
  by 0.55 s, and the wearer's head turns down and toward it (`BodyPoseController.HeadOf`: at most 30 degrees of turn
  and 15 of tilt on top of the aim, the user: "make the player head move a little but don't make it do unnatural
  things"), rearing 6 degrees as the fangs spread, snapping down 12 on the snap (0.85 s) and chewing up and down at 5 Hz
  as it dies away; the head is pulled off the blade into the jaws over 0.18 s. Everything eases out from where it is
  (section 17): the wearer's head keeps facing where the meal was while its turn fades over 0.35 s (facing the
  swallowed piece, it jumped home), the leg lets go over 0.45 s (in the grab's 0.12 it snapped home). Measured in the
  range (2026-12-04): the nearest leg carried every head, its blade 0.07 to 0.14 from the head's middle once on it, no
  part of it nearer than 1.37 to the wearer's head's middle, the meal 1.0 from the fang tips; after the snap no frame
  turned the head more than 4 degrees (the chew) or moved the blade more than 0.3 studs.
- **Frames, found the hard way**: an armed body's torso turns to its aim, up to a right angle off its root, and its head
  turns on its own again. The legs hang from the torso and the fangs ride the head, so the reach map is read in the
  waist's frame and the held head placed in the torso's, the head turning toward it; read off the root, the far leg
  reached across and the head was held 1.3 to 3.5 studs off the fangs, and placed in the head's frame the point moved
  as the head turned and the leg crossed the face reaching it.
- **Stabs go to the nearest leg**: the free leg whose hip is nearest the body, a leg the map holds clear only when its
  hip is within 0.3 of the nearest (a body straight ahead). The map's holes are mostly a blade brushing another leg at
  rest; taking only clear legs sent the far one across (the user: "it's using the leg that is far from the zombie"). (Round 2 carried the whole body by its shoulders and hip,
  round 3 threw it away after.)
- **Webs**: the abdomen flicks as each is laid.
- **Round 3** (the legs 1.8 times their first length, Models.md 37): each row's everyday limits narrowed where the
  longer legs met (`LIMITS`, mirroring `JOINT_LIMITS`: upper back 3, middle lift 4 and forward 4, lower lift 3 and back
  5, the lower rear 5); the gait (3 and 2) stays inside them.

`preview/motion/motion.txt` (Assets/effects/brood) has the angles a tenth of a second.

## 31. A great axe swung in both hands, its combo in code (the Double Axe, 2026-12-04)

`src/Global/Client/Utils/axeMotion.luau` swings the Double Axe with no clip, the Spatula's method (section 22) with both
rigid arms on it (the Electric Guitar's, section 26): pure code the game's body, first person and the ror preview all
pose from the same numbers. Its combo is the user's (round 2): a full sweep to the left, one to the right, left, right,
and an overhead slam forward (`AxeCore.Kind`). Round 1 (a downward cleave each way) was sent back: "I want the swing to
be full left and right".

- **Read before keying** (the user asked to look up how): a heavy weapon wants a clear wind-up, its speed peaking
  through the middle of the arc, the follow-through held a moment and a long way home; both hands stay on the haft, and
  the haft clears the body.
- **A full sweep is the whole body.** Two rigid R6 arms on one haft 1.38 studs between the fists hold it only while it
  points 55 to 85 degrees off the chest to the right: pointed further round, its butt (1.7 studs past the left fist)
  runs through the chest or the head. So the haft stays there and the body turns: wound 69 degrees right, whipped round
  through the aim to 124 left, and back. BodyPoseController takes the twist and the chest's lean from
  `BodyPoseController.SwingOf` (AxeController's) on the RootJoint, the legs pivot with 45% of it (`LEG_SWING`: the hips
  alone twisted 124 degrees read as a broken body), and the head is held on the aim as for a gun's twist. Checked in a
  lobby playtest: the torso swung from 66 right to 134 left, the legs following the same way.
- **The arms turn about their real joints** (an R6 shoulder's: the arm's top inner corner, its hand end 1.58 from it),
  not round a line from the arm's middle: reaching across or over the body, the line overstated the distance and no
  overhead slam fit.
- **The slam is down the middle, the body square** (round 3; the user, of round 2's: "I don't like how the player
  tilts on the slam instead of getting the axe on the middle, raising it and then slamming". Round 2 turned the torso
  64 degrees and threw the chest 0.45 rad forward so the haft, held off to the right, pointed down the aim: the whole
  body leaning on a diagonal). Now the twist unwinds to nothing as the axe comes to the middle (0.1 s), it goes up
  through both hands until it towers straight over the head (0.2 s: its head 9 studs over the floor), tips back a
  beat (0.265 s), comes straight down onto the floor 6.5 studs ahead (keyed 0.03 s early: the springs land it on
  0.36 s), and the body sinks onto it after (the torso 0.25 studs down over legs that stand where they stood, its lean
  0.18 rad arriving late: an R6 landing's order, section 20), then home. The chest never leans more than 0.18 rad.
- **What makes it possible is the fists sliding to the end of the haft** (a real chop's grip: the hands slide down as
  the axe goes up, `TKey.Left` and a `Slide` under 0). Held at its grips, the haft's butt (1.7 studs past the left
  fist) runs through the chest or the head whenever the haft points down the body's middle; with the left fist 1.15
  down toward the pommel and the right half a stud from it, the butt ends half a stud behind the fists, in front of
  the chest. Further apart, or with more haft behind, it went into the chest on the way down. The axe is that much
  longer ahead, which is why its head lands 6.5 studs out (`AxeCore.SLAM_AHEAD`, the dealt point moved to it).
- **The raise goes as high as two rigid arms can take one haft** (round 7; the user: "the slam should raise more with
  the two hands over the player head, like a real hammer slam"). Both fists truly over the head cannot be had: an R6
  arm turns about its top inner corner a stud from the middle, so two arms meeting on a haft over the head pass
  through its sides, and behind it through its back (searched: every pose with the right fist over 2.0 studs up put
  an arm more than 0.12 into the head). What it does: the fists go up in front of the forehead to the head's top
  (the right 1.9 up, 1.55 ahead; from chin height before), the arms 0.9 out of their shoulders (`SLIDE_OUT`, from
  0.5), and the chest arches 0.2 rad back at the top, which carries the fists over the head's line. In first person
  the fists go up past the eye and out of the top of the view, the arms a V across it, before it all comes down.
- **A sweep caught out of the slam goes by a via key** (`VIA`, when the left fist is still down the haft): the haft is
  turned half way to the right first, the fists still at its end, and only then do they slide back to their grips.
  Let straight to the wind-up, the butt the fists free swung 0.23 studs into the chest as the haft turned; holding
  the fists back instead (a slower slide) put the left fist past its own shoulder.
- **The torso's drop** is a third number from `BodyPoseController.SwingOf` (`SwingDrop`, laid on the RootJoint before
  the hips: the legs keep their place).
- **The blow lands on AxeCore's beat at any pace**: the wind-up and the blow are fixed seconds (a sweep's blade across
  the aim at 0.2 s, the slam's head on the floor at 0.36), only the follow-through and the way home are faster on a
  faster axe, so the server's blow and the drawn one never part. Keys pass through each other on a cubic, the palm and
  the twist on springs after them (46 and 42, under critical).
- **Placed by numbers first**: `Assets/models/GunSources/DoubleAxe/hold/swing_plan.py` (a sweep's keys) and
  `hold/slam_plan.py` (the slam's: the chest's lean and the torso's drop, the fists and each arm's block against the
  head, the blade's depth in the floor) try keys, and `hold/swing_check.luau` plays the real module at 60 frames a
  second through the whole combo. As it stands: the arms slide at most 0.91 out (at the top of the slam's raise, its
  limit 0.9), nothing of the axe in the head, 0.03 in the torso for one frame, each arm turning at most 9.5 degrees a
  frame, an arm's block 0.15 into the head for a frame on the way up (0.13 at a sweep's wind-up, as round 2 left
  it). Round the slam's blow it prints how high the axe's lowest point stands over the floor each frame and how far
  ahead: it crosses the floor at 0.367 s, 6.6 studs out, so AxeCore's SLAM_AFTER and SLAM_AHEAD are read off it.
- **Search for a pose before keying it**: loop `slam_plan.py`'s `check` over a grid of fists and haft angles and keep
  what passes. Keying first and checking after took the slam's raise three tries, and only the search showed that two
  things cannot be had at all (the haft down the middle from its grips; both fists over the head).
- **A hit-stop**: a blow that bites holds the motion at an eighth of its speed (0.06 s, the slam 0.12; AxeController),
  as a blade biting in; what it hits is the server's.
- **First person is a second track on the same clock**, keyed in the view's space, not the body's pose seen from the
  eye: a body that swings by turning its torso gives the eye nothing to draw. It must still show what third person
  does, where each move goes and how far (the slam down the middle, the sweeps out of the view at both ends: both
  were sent back when it did not). Viewmodel.md 20 has its rules and the rounds they took.
- **`axeMotion` in one frame**: `target` writes the body's keys into one table kept for it (no table a frame), the
  springs' constants are worked out before their loop, and first person's pose is written into the state's own
  table. A swing's start is the only place a table is made.

## 32. The bundles' accessories moving on the body: a floating lantern and a belt of hanging skulls, in code (2026-12-04)

`EquipmentWearController/Phylactery` and `Trophies`, made by `Joints.Rig` beside the Tyrant's and the Brood's, stepped
by `Joints.Step` on bodies near the camera, out of first person. Filmed in `Assets/effects/accessories` (`motion.txt`).

- **The lantern floats**: welded to the neck 3 studs out past the left arm, its middle follows that spot on a loose
  spring (7 rad/s, damping 0.55, never more than 1.4 studs behind), so it lags a run and swings in after a stop; it
  leans into its drift (0.3 rad a stud, softly held to 22 degrees), bobs 0.12 studs, drifts and turns slowly. A move
  of more than 12 studs (a teleport) puts it straight back.
- **The fill is shown, eased**: the soul fire scales from its floor (`equipmentPieces.MoveScaled`: the handle shifted
  by about x (1 - scale), checked in lune) from 22% to full height with the fill, flickering on two sines out of step;
  the skull rides up on it from the cage's floor.
- **The lid is a spring under critically damped toward open or shut**: thrown up past open as the jar opens and slammed
  shut after, bouncing a third of its speed off its seat (the Rex jaw's clack); each ray kicks it, each soul hops it,
  and past 75% full it rattles. Open, the skull rises 1.5 pixels under it and turns to each ray's mark, held softly to
  20 degrees (its cranium's corners clear the ring's bore risen into it) and 12 of pitch.
- **The chain and the skulls are pendulums**: each link and skull swings against the lantern's or the body's
  acceleration (the body's speed eased first: a frame's own difference is the physics' jitter), loose (damping 0.18
  for the skulls), the skulls also thrown out by turning and bounced by the stride, all inside make_trophy.py's
  SWING (10 degrees a skull, 20 the nose ring) and make_phylactery.py's 16 a link, eased into, never stopped dead.
- **Skulls shown are the count**: hidden by their handle's Transparency (`Trophies.Show`), so a rig made again (the
  piece put on, the body back) is shown as last told; one hooked on pops on squashed tall to wide over 0.45 s and is
  kicked swinging; one broken is gone at once and the rest are jolted.

Round 2 (the user: "The phylactery shakes normally?"): it did not, and measured in a playtest (the lantern's world
position read at the last render step, its frame-to-frame second difference) it was shaking: standing still 0.0068
studs a frame against its bob's 0.0002, its lid flipping 3.2 degrees a frame. A full jar out of play (drawn full)
switched on a 13 Hz tremble and a 17 Hz lid rattle meant as "about to open", and the lag's hard clamp stuttered on a
run. Now: no tremble anywhere; the near-full tell is the lid clinking now and then, in play only; the lag is eased, never
clamped; and the lantern follows the body's root (the Torso, 3 studs in, moved every clip and lean) **round an arc**:
where the body is and which way it faces lag on two springs, so a turn swings it round at its own distance (a 180
degree turn passed it 3.08 studs from the body's line, never through the head). Measured again: standing 0.0002,
walking 0.0002, a 90 degree turn 0.0015 mean (0.03 before), 0.038 at worst (0.21).

## 33. The Minotaur's tail: a heavy whip on the hips, in code (2026-12-04)

`EquipmentWearController/BullTail` (made by `Joints.Rig`, which leaves the Rex tail's `Tail<n>` names to it when a
`Tuft` is there; stepped by `Joints.Step` on bodies near the camera, out of first person). The class's mark, not a
piece (Models.md 43): kills and blows reach it through `EquipmentWearController` (`targetHits.Killed` for its wearer's
kills, in a match and at the range; `HealthController`'s every-body health for blows), the Tyrant's tricks through
`Jolt`. Eight joints (`Tail1` to `Tail6`, `Tuft`, `TuftTip`), each turning in its Pivot's own frame (yaw about Y, then
pitch about X, as make_tail.py's `turn_of`), each angle a spring toward a sum of layers, shown eased into
make_tail.py's `JOINT_LIMITS` (`soft`). Springs 14 rad/s at the root to 8 at the tip, damping 0.42: the tuft trails
and overshoots once.

- **Standing**: a sway running down it as a wave (0.6 to 3.2 degrees a joint, ±9 summed, one swing in 4 s) and a breath;
  every 2.6 to 7 s **a swish at a fly**: a wave sent down the tail (0.05 s a joint), out fast and back slow, now and then
  a second one back the other way. The film's first: -47 degrees summed, back past to +24, settled in a second; in a
  lobby playtest the tuft's tip swung 0.6 studs out and 0.5 back past its rest.
- **Moving**: streamed out behind with speed (make_tail.py's walk pose), the gait's sway down it; the body's
  acceleration (its speed eased first, as the Trophy Belt's) lifts it setting off and throws it aside on a sidestep;
  stopping swings it in half as far (toward the legs); a turn is taken back off each joint (12% at the root to 40% at
  the tip) so it swings in after. A jump presses it down at take-off (-9 at the tip), a fall floats it (`AIR`), a
  landing slams it down onto the floor and it rebounds, curling up behind (summed down the tail: -20 to -29, then +11).
- **A kill lashes it**, sides in turn, at most every 0.32 s (an S down the tail, the tuft snapped round, from
  make_tail.py's lash pose), and each kill excites it: a run of kills carries it high and sways it farther and faster,
  fading by 45% a second. **A blow taken** tucks the root in and flicks the tuft up and aside, bigger for a harder blow.
  The Rex set's tricks: a stomp slams it as a landing, the roar excites and lashes it, the shield bursting flinches it.
- **It hangs behind the hips, not the torso.** An armed torso turns up to a right angle off the root (and an axe swing
  throws it 75 degrees): followed, `Tail 1` and `Tail 2` went 0.85 units into the leg it turned over. The torso's turn
  off the root is taken back off the first four joints at once (`COUNTER`, not through the springs, which lagged a
  swing), the first ones lifted toward a right angle so the root clears the top of the leg; 35% of the torso's turning
  still whips it, so a swing flings the tuft out to the side. That cleared `Tail 2` (0.71 in before); **not cleared**:
  past 45 degrees of twist `Tail 1`, just under the cuff by its own pivot, still dips up to 0.85 units (0.1 studs) into
  the top back corner of the leg the root turns over. No joint moves it: the root itself sits over that leg. Clearing it
  is the model's (the mount higher or further back) or the body pose's to answer, and the user's to decide.
- **Found in the film and fixed**: a fall's own acceleration read as a push lifted every joint 22 degrees and curled the
  tail over the back as it came down (only a push up presses it now, and no push moves a joint more than 10 degrees
  times its weight). A stop and a landing put the tuft's tip 0.3 to 0.58 units through the floor: the joints' small
  tucks add up down the chain (the landing's -63 summed; make_tail.py's test put the tip under its 0.4 clearance
  past -30 of that shape), so no cap on the angles is safe for every mix. **The floor is guarded by measuring**: after
  the springs, the chain is composed and the lowest corner of the tuft's and the tip's boxes read against the floor
  (2 studs under the waist attachment); under it, every downward angle is eased back by the largest share that clears,
  found by halving six times (in quarter steps the pose jumped between frames). The tuft and tip are also shown with
  less tuck than the model's limits (`TUCK`), braking is halved and the slam softer (3.5 -> 2.6).
- **Checked as poses**: `Assets/effects/minotaur/preview_motion.sh` films the uploaded model on a stand-in moved by
  this module (standing, a walk and a turn at a run, a stop and a turn back, a jump, eight kills, two blows, two axe
  swings), and `check_motion.py` poses the model by every recorded frame (a twentieth of a second) and runs
  make_tail.py's own collision test with the legs as that frame had them, swung and turned under the torso.
  The last film: 361 frames, 10 run into anything, every one the twist above (43 degrees and over, `Tail 1` into the
  leg). Nothing into the floor, the walking legs or another length. Films and `motion.txt` in
  `Assets/effects/minotaur/preview/motion/` (`side`, `tail`, `self`).
- **In the engine** (a lobby playtest, the class set on the profile): the tuft's tip swayed about 0.1 studs standing
  and swished 0.6 studs out and 0.5 back past rest; across two jumps its box stayed 0.11 to 0.67 studs over the feet;
  no errors. A kill's lash and a blow's flinch were played only in the film (the range's dummies need a gun aimed and
  fired; the match's blows a match).

## 34. A stance asked of the whole body, and a body that is not an avatar's size (the Minotaur, 2026-12-04, unplayed)

The Minotaur's abilities pose the body with no clip and no arm work: `BodyPoseController.Stance(model, chest, drop,
nod)` sets what the chest leans (radians back), how far the torso sinks over the legs (studs at an avatar's own size)
and what the head tips, held until the next call and sprung onto the body (17 rad/s, damping 0.55: it overshoots once
in and out, so nothing snaps). It sits on top of the lean, the aim, a roar and a held tool's own swing. Every client
sets it for every caster, from the kinds' events.

| Moment | Chest | Drop | Head |
| --- | --- | --- | --- |
| Bull Rush, charging | 0.62 forward | 0.3 | 0.2 up (the eyes stay ahead) |
| Bull Rush, braking (its last 0.5 s) | 0.16 back | 0.55 | 0.05 up: sat back on the heels |
| The dump and the roar (0.75 s) | 0.34 back, with `BodyPoseController.Roar` | 0 | 0.42 up: the horns throw the heap |
| The slam against a wall or a boss (0.45 s) | 0.5 back | 0.2 | 0.3 up: thrown back off it |
| Ghost Axe growing | 0.14 back, 0.07 more a jump | 0 | 0.22 up, 0.06 more a jump, looking at it |
| Ghost Axe falling (to 0.3 s after) | 0.38 forward | 0.25 | 0.15 down |
| Frenzy's leap | 0.3 back, with `BodyPoseController.Roar` for the flight | 0 | 0.25 up |
| Frenzy's landing (0.4 s) | 0.32 forward | 0.6 | 0.12 down |

The arms stay the held weapon's own (a gun's aim, the axe's swing): only the torso and the head are the stance's.
Not seen in play; the numbers are first picks. A stance set again while the last is still settling is the jolt
itself: the Ghost Axe's three jumps each move the target a little, and the spring's overshoot is the body taking the
weight.

**A body an ability runs faces its run, never its aim** (the user's, 2026-12-05: the charger "still looks where the
crosshair is"). Three things turned a body to the crosshair, and each is told: the root (CameraController wrote it to
the view's look every frame while the mouse is locked, WeaponController eased it to the aim with a gun and a free
cursor) now follows `AbilityController/Steer.Face` first, eased onto it at 18 a second and back onto the aim at 11 once
it is let go, never snapped; the torso's twist, the head's turn and the gun's hold (BodyPoseController's aim) go
level and straight ahead while `BodyPoseController.Ahead(model, true)` is set, which the kind sets for every caster on
every client, since the others see the aim the server relays. `Steer.Run` faces the body the way it walks;
`Steer.Hold` keeps it turned there once the keys have it back (the charger roars facing where it charged, for 0.75 s).

**A body bigger than an avatar** (the class's 1.12, set by the server as the body loads, `GlobalServer/Utils/
bodySize`; Frenzy's 2, grown by each client itself, `GlobalClient/Utils/bodyScale`, since a server's `ScaleTo` pulls
a moving body back to its stale copy of it): BodyPoseController
keeps every joint's rest C0, both shoulders and its three pivots (feet, hips, chest) at an avatar's own size and
grows them by the root's size (`Size.Y / 2`, read each frame, `resize` when it moves a thousandth), since it writes
the neck, the root joint and the hips every frame and would otherwise put a grown body's joints back where an
avatar's are. A gun's hold is grown with it (the grip's place, the hand's inset and drop, the arms' slides, the raise
and the kick), and the gun's grips are measured again without drawing it again. AxeController grows the frames
axeMotion gives (`bodyFit.Sized`) and measures the axe again when the body's size moves. The size itself is one
function for everybody who asks (`bodyFit.Of`: BodyPoseController, EquipmentWearController, equipmentPieces, the Frenzy
kind's camera, every weapon controller).

**The other nine code-posed weapons follow it too** (2026-12-05: Spatula, Whip, Staff, Flask, Fireball, Dice Cup, Eye
Book, Guitar, Boombox), through `GlobalClient/Utils/bodyFit` and one rule each controller keeps:

- **Motion stays keyed for an avatar; what is written is grown.** Each controller reads the body's size once a frame
  (`bodyFit.Of(root)`, the root's height over 2) and grows the positions of the frames its motion gives as it writes
  them (`bodyFit.Sized`: the offset times the size, the turn kept): the held frame in torso space, the arm's hand end
  the shoulder is turned to (`HAND_END`, the Whip's `HAND_GRIP`; the turn itself is `bodyFit.ReachArm`, shared by
  the five weapons that point a rigid arm at a hand), an arm's whole frame (Guitar, Boombox), the palm's
  place on a rigid arm and the ball's float (Fireball), the fist's grip on the cup (Dice Cup), both hands' targets
  (Eye Book). A target given to a motion in torso space is divided by the size (the Whip's aim).
- **What is measured off the tool is kept at the tool's unit size.** The tool is grown with the body
  (`bodyFit.Unit(tool)`, its Model scale), so the palm from `gunGrips`, a Weld's rest C0 (the Fireball's flames, the
  dice, the Guitar's strings, the Boombox's cones, basses and antenna, the book's covers and leaves), an attachment's
  place (the cup's mouth) and the Whip's whole lash (`whipLash.Read(handle, unit)`: bone offsets, lengths, the knot)
  are divided by it as they are read. **A Weld written back at the size it was measured at stays that size while the
  tool grows round it** (`ScaleTo` multiplies what is there; the next frame's write undoes it), so every per-frame
  write of a rest is `bodyFit.Sized(rest, tool's scale now)`.
- **Drawn at the body's size in third person, at 1 in first person.** First person's copy of a tool is now built at
  the tool's own size whatever body holds it (`ViewmodelController`: `ScaleTo(hold.Scale / bodyFit.Unit(tool))`; it
  used to be built at the held tool's size, so a Minotaur's guns were 12% bigger in the view than a Human's and one
  swapped in mid-Frenzy would have been twice the size), its mirrored pieces and bones are brought back to that size,
  and a controller's effect points in the Handle's space (the blade's tip, the flask's top, the strings, the speakers,
  the lash's tip) are multiplied by the body's size only for the held tool.
- Not changed: where a weapon's blow is dealt from. Both sides take the feet as 3 studs under the root whatever the
  body's size (the spells' `FEET_UNDER_EYE`), so on a giant that point is above the floor; effects drawn there
  (a ring round the feet) sit at that height.

Not seen in play (Studio's MCP server was not connected): linted, compiled, and the Whip filmed again at an avatar's
size to check the lash's unit-size path.

## 35. A floating giant of rigid pieces, its blows as functions of time (the Lich's giant skeleton, 2026-12-05, accepted, not uploaded)

The Doomsday guard's rig and its first clips (PlanAbilities.md, Lich; the model is Models.md section 42). Sections
16 and 19's recipe on a body generated by our own code, so the clips read the model straight off the generator and
no rig is dumped from Blender first. **Not uploaded, not in the game.** Four takes in one day: the user sent the arms
back, then the pauldrons twice and the fists' spacing ("What the user sent back", below), and said "Good" of the
fourth (2026-12-05). **Read "Before authoring a creature's blow" at the end of this section first**: it is the four
rounds as a checklist.

### Files and commands

Under `Assets/models/Abilities/GiantSkeleton/anim/`:

| File | What it is |
| --- | --- |
| `build_rig.py` | headless: `../GiantSkeleton.blend` from `../skeleton.py` (one mesh, 55 bones, every vertex whole on one, the two maps packed in the file) and `rest.json` (each bone's rest matrix). Run on the existing file it replaces the rig and mesh and keeps the actions |
| `skel_lib.py` | numpy: the model as arrays, poses as one deform a bone, the hand's joints read off the rig, the arm solved from where the wrist is, loose parts on springs, the measures, pictures through the generator's own renderer (`shots.py`: 0.2 s a picture, no Blender) |
| `skel_clips.py` | every clip as a function of time; `measure`, `sheet`, `film`, `json`, and `bake` (in Blender: it bakes, saves, and compares Blender's deformed mesh with the numpy skin) |
| `skel_bake.py` | section 18's bake: one LINEAR key a whole frame into Blender 5's layered action |
| `render.py` | headless films from a COPY: three cameras side by side (ahead where a squadmate stands, its side, behind it where its Lich stands), a quarter-speed copy, a sheet |
| `export.py` | headless on a COPY: the rig's FBX and one a clip through `tools/rig/to_fbx.py`, each read back and compared by the skinned mesh. Uploads nothing |
| `clips.json` | each clip's length and beats, the rake's line (the lowest claw a frame) and where the fists land, in the model's studs |

```sh
cd Assets/models/Abilities/GiantSkeleton/anim
python3 skel_clips.py measure [Clip ...]          # SKEL_TABLE=1 adds the speeds every tenth of a second
python3 skel_clips.py sheet SwingLeft             # twelve frames, three cameras, in a few seconds, no Blender
blender -b --factory-startup --python build_rig.py                     # once, or after the model changes
blender -b ../GiantSkeleton.blend --python skel_clips.py -- bake       # every clip; prints 0.00001 studs apart
cp ../GiantSkeleton.blend <scratch>/c/ && blender -b <scratch>/c/GiantSkeleton.blend --python skel_clips.py -- bake Combo
blender -b <scratch>/c/GiantSkeleton.blend --python render.py -- ../preview/clips SwingLeft SwingRight Slam Idle Combo
blender -b <scratch>/c/GiantSkeleton.blend --python export.py -- ../fbx
```

### The set as built

| Clip | Length | Beats |
| --- | --- | --- |
| Idle (loop) | 3.6 s | the guard: a bob of half a stud, a breath behind it, the head drifting, the hands riding late, the fingers working one after another, the soul crystal swaying in its cage. Up to 1.5 studs off the stance (the blend's to cover) |
| SwingLeft / SwingRight | 2.0 s | `Impact` 0.9 (frame 54), `Chain` 1.35 (the next blow may start). An overhand claw. Dip 0.13; the open hand taken up the front, the elbow under it, and laid back PAST the head on its own side by 0.62 (4.5 studs behind the head's joint as the chest sees it, the elbow out and level, the palm up, the body turned 30 degrees onto it, the head on what is to be hit, the other hand reached out at it); straining to 0.73; then body first, elbow next, forearm and wrist last: over the top and down across the front in 0.17 s, the hand on the floor at the blow and its claws under 3 studs from x 5 to x -7, 8 to 13 studs ahead, at about 500 studs/s, the other arm tucked in beside the ribs as the body comes round. They leave the blow at 0.45 of that, carry past the far side, hang there 0.44 s still drifting, and go home at a walk. The right is the left mirrored |
| Slam | 2.55 s | `Clench` 0.667, `Impact` 1.167 (frame 70), `Roar` 1.567, `Chain` 2.0. A hammer blow of both fists. The hands thrown open, taken up the front wide of the crown and shut finger by finger as they go (the thumb last), then over and back PAST the head (4.8 studs behind its joint as the chest sees it), the elbows out to the sides and level with the forearms standing on them, the body 2.6 studs taller and arched back 26 degrees with the head kept on what is to be hit; straining to 0.97; the body thrown down first and the fists over the top after it in 0.2 s, landing on the BOTTOM of the fist (the little finger's side down, the thumb on top, the palms facing each other) each under its own shoulder, 5.2 either side of the middle and 11 ahead (5.8 studs of floor between them), at about 380 studs/s. They stop dead; the weight goes on down through them for 0.12 s (the elbows' gaps shut, the fists jolt open a hair and clench), the tail streams out and whips over, the head is thrown up and roars over the planted fists, and they are dragged home late |
| Combo | 5.25 s | SwingLeft, SwingRight and the Slam, each begun at the last one's `Chain` and blended over a third of a second as the game's blend would: a preview, never exported |

Measured (the accepted take; `measure` prints every one of these):

| | SwingLeft | Slam |
| --- | --- | --- |
| a tenth of a second with nothing over 0.05 studs a frame | none | none |
| the working end into the blow, studs a frame | 5.5, 6.1, 6.7, 8.0, then 3.3 (it also reaches 8.4 going over the top six frames earlier: left) | 2.8, 3.5, 4.0, 4.7, 5.5, then 0.7 |
| the way home's fastest against the strike's | 11% | 8% |
| lowest point of the hand | -0.07 on the rake | 6.4 the frame before the blow, -0.10 from it until it lifts |
| top of the wind-up, from the shoulder in the chest's frame (out, up, ahead) | elbow (3.9, 0.3, -1.9), wrist (3.7, 4.4, -3.6) | elbow (3.9, 0.2, -1.8), wrist (3.3, 4.2, -3.6) |
| the wrist behind the head's joint | 4.5 studs | 4.8 studs |
| the upper arm from hanging, at the most | 85 degrees | 85 degrees |
| its pauldron tipped, at the most; in a frame, at the most | 66 degrees; 8.5 | 66 degrees; 8.3 |
| the upper arm inside its pauldron's shell (0.4 as modelled) | 0.8 studs of its length | 0.9 |
| the hand's turn about its own length, blow to end; in a frame | 68 degrees; 7.3 | 62 degrees; 5.8 |
| first and last frames off the stance | 0.000, 0.001 | 0.000, 0.001 |

The Idle seams at 0.000 and its fastest point goes 0.15 studs a frame. The rake's line (the lowest claw a frame, from
five frames before the blow, in `clips.json`): down from (14, 23, 4) to (8, 5, 12), on the floor at (1.4, 1.1, 12.7)
on the blow, then (-1, 1.1, 10), (-3.5, 1.7, 10), (-5, 2.2, 9), (-6.5, 2.6, 9), (-7.8, 3.3, 7.5): under a body's
height (5 studs) from x 8 to x -8.

### What it took

- **The clips read the generator, not a dumped rig.** `skel_lib.Model` takes `skeleton.build()`'s blocks (corners,
  bone, planes) and its pivots, so a change to the model is one rebuild away and the same blocks serve the skin, the
  pictures and the "is this inside that" test. Only `rest.json` comes from Blender (bone rest matrices for the
  channels): Blender's deformed mesh matched the numpy skin to 0.00001 studs on every clip.
- **A hand's joints are read off its pivots.** A finger's hinge is the normal of its own three joints
  (`cross(B - A, C - B)`), which curls it toward the palm for a positive turn on BOTH hands (mirrored points give the
  mirrored axis with its sense kept); the palm's normal is that hinge crossed with wrist-to-knuckle. No axis is typed.
- **The arm is solved from where the wrist is** (`Arm.solve`: two bones, a pole for the elbow, and the floating
  forearm's own stretch, the gap at the elbow opened by what is out of reach and flung open through a blow). A swing is
  then a PATH for the wrist, walked by distance (`Walk`), and its speed is one curve: slow out, creeping in the
  strain, a square and a cube of the strike's time mixed into the blow (0.1 and 0.9 for the swing, 0.5 and 0.5 for the
  slam: more cube starts later and arrives faster), then a monotone cubic that LEAVES at 0.45 of the arriving speed
  (`flow(..., start=)`), so the hand never stops between the blow and the stance.
- **A wind-up is a pose of the BODY, so it is written in the chest's frame.** The first take gave the cocked hand a
  place in the world while the chest turned 42 degrees and arched under it: seen from the chest, the hand was in front
  of the ribs and inside the elbow, and the user saw exactly that. A path's points, a hand's turns and the elbow's pole
  each carry a space now (`carried`: "chest" goes where the chest goes, "world" stays): the way up and the top are the
  chest's, the blow and the way home the world's, and one curve runs through both.
- **The pole is kept square to the arm.** A pole that lined up with shoulder-to-wrist mid-rake flipped the elbow 5
  studs in a frame. Under the hand and out on the way up, out to the side and a little back while the hand is laid back,
  out and up over the blow, ahead as the arm crosses the chest. Where the pole would put the upper arm over its limit
  (the pauldron's, below) the solver walks the elbow round from it, so a pole is a wish, and `measure` prints where the
  elbow really was.
- **The forearm rolls with the hand** (`Arm.solve`: whatever of the wrist's turn is about the forearm's own length is
  given to the forearm, as a forearm does; it floats, so that roll costs nothing at the elbow). The hand's turn is
  then authored all clip long (`hand_turns`), the wrist only bends, and nothing twists in the bracer. The first take
  let the hand ride the forearm outside the blow instead, so the hand took every roll of the elbow's plane: 252
  degrees about its own length on the way home ("it does a full rotation for some reason").
- **The wrist is the last joint to go.** The hand stays laid back until four frames before the blow and turns over in
  those: turned early, the claws were fastest over the top and slowing into the blow.
- **A fist is searched against everything round it.** Curled tight the claws went through the palm; opened at the last
  joint to lie along the palm they went 0.6 studs into the bracer, which the first search had left out. The fist is
  70 / 50 / -30 degrees on the fingers, spread 17, the claws in a row along the inside of the wrist (`SHAPES["fist"]`).
  The wrist's own height on the blow is the shut fist's lowest point measured on the hand alone: measured on an arm
  that could not reach the spot, it was 1.2 studs wrong.
- **A pauldron goes WITH its arm, and never over; so the arm is kept to what the pauldron can cover**
  (`Arm.CARRY`, `RAISE_MOST`, `Arm.pauldron`, `settle_pauldrons`). Four takes, each sent back or caught:
  1. left where it was: a raised arm went up through it;
  2. carried 0.85 of the upper arm's swing, the arm free to go straight up: upside down under a raised arm, and near
     straight up it whirled and snapped ("go inside out ... go crazy and then snap on the slam"). A swing's axis is
     undefined half a turn from where it is measured, which for a hanging arm is straight up, where a slam's arms went;
  3. tipped 0.3 of the swing so it stayed upright: "now the arm goes inside the shoulder armor", the shaft up through
     the shell for 4 studs of its length. Then, from the user: "you should move the shoulder armor with the arm too,
     but not inside out";
  4. what holds: the two are ONE budget. The arm may leave the shell only about 20 degrees from the way it was
     modelled to (the plate under the pauldron's outer edge is what it meets first, on a swing out to the side), and
     the pauldron may tip about 65 before it reads as turning over: so the pauldron takes 0.8 of the arm's swing and
     the UPPER ARM never swings more than 85 degrees from hanging (about level). The solver keeps it there
     (`Arm.solve`: the elbow is walked round the shoulder-to-wrist line, the least way from its pole, and where
     going round is not enough the floating forearm's gap opens), so a hand overhead is an elbow out to the side
     with the forearm standing on it. The pauldron is then eased over the frames round it with the arm left exactly
     as solved (it follows a thrown arm on a bell: 8 degrees a frame at the most, still settling after the blow).
  Read by `measure`: the pauldron tipped 66 degrees at the most, the upper arm 85 from hanging, and inside its shell
  for 0.9 studs of its length at the most (0.4 as modelled; 4.0 in take 3). `in_shell` walks the arm's middle line
  through the shell's own blocks: the "deeper than as modelled" list had read 0.7 for a shaft clean through it,
  because the arm's head sits a stud inside the shell as modelled.
- **Loose parts are springs on a point** (`Loose`, `loosen`): each tail bone, chain link and so on swings to follow
  where its far end would be, so the body's moves as well as its turns throw them. Three rules it needed: the point
  never lags further than 0.75 of the bone's length (past that the swing flips over the pivot: 12 studs in a frame); a
  one-shot tapers the swing out over its last 0.35 to 0.6 s so it ends on the stance; a loop is run round four times
  without its repeated last pose and seams at 0 (two passes left the tip 0.4 off).
- **A tail over a floor.** The plunge dropped the body 5 studs and the tail went 2.8 under. A guard that pitched the
  whole tail by "the least that clears" failed twice: the direction that lifts a hanging tail lowers a curled one, so
  its eased share put the tail under the floor on the frames either side. What holds: each bone's far end is kept
  over the floor inside the spring step, turned up by the least that clears (nothing where it clears already, so
  nothing switches on), lying out on the side its own point is on, and the spring's point is put there. Authored with
  it: the tail streams out behind through the fall (13 to 16.5 degrees a bone) until the body is back up.
- **The soul crystal spins up as a blow is gathered** (a rate keyed in turns a second and summed: `spin`), scaled so
  the clip ends on a whole turn. It is not four-sided (two shards lean out of it), so a quarter turn does not seam.
- **Beats sit on whole frames** (`SW`, `SL` are frames over 60): 1.12 s was frame 67.2 and the fist was measured half a
  stud up "on the blow".
- **The other arm of a swing does a thrower's job** (`follow_arm`: an offset on its wrist in the chest's frame, the
  hand as it rests on the forearm): reached out at what is to be hit while the hand goes up, tucked in beside the ribs
  as the body comes round, let down with the body. The first take threw it out behind with its wrist bent back to
  keep the claws off the floor: "the other hand does strange things". An arm that hangs nearly straight swings its
  elbow a lot for a little lag: the Idle's hands trail by a quarter of a stud.
- **Every one-frame jump here had one cause, and one way of being found.** Five times a part crossed studs in a
  frame: the elbow (a pole lined up with the arm), the pauldron (a swing measured from the direction the arm then
  passed opposite), the hand (the short way between two turns that both move), a spring's bone (its point lagging
  past its own pivot), the tail's tip (a floor rule that switched on, then one that chose its side from a direction
  passing through nothing). Each is a DIRECTION OR A SHORTEST TURN WORKED OUT FROM SOMETHING THAT CAN PASS THROUGH
  ZERO OR HALF A TURN. The cures are three: put the blind spot where the motion never goes (measure from another
  direction, or keep the limb out of it), carry the state (the side it was on last frame), or author the thing
  instead of deriving it. And each was found by the same two lines of `measure`, never by a render: the fastest point
  each frame with its bone, and the biggest change of speed in one frame.
- **A module-level name used inside a clip is read when the clip RUNS.** `_E` (the swing's length) was set again for
  the slam further down the file, and the swing's last frames were built on the slam's length: 1.8 studs off the
  stance, found only by the first-and-last-frame line of `measure`. Constants a clip reads have one name each.

### What the user sent back (round 1, 2026-12-05, their words)

| What they said | What it was | What settled it |
| --- | --- | --- |
| "The slam should be with the side of the palm that doesn't have the thumb." | the fists came down palm first, the knuckles' row on the floor | a hammer fist: `Hand.aim_side` aims the hand by where its little finger's side goes; at the blow that side points down (0, -0.97, -0.24), the thumb is 3 studs over the outer finger |
| "When the hand comes back from the swing it does a full rotation for some reason." | 252 degrees about the hand's own length, taken from the elbow's plane | the forearm rolls with the hand; the hand's turn authored all clip |
| "The other hand on the swing does strange things." | thrown out behind, wrist bent back 55 degrees, half a fist | a thrower's other arm: out at the target, then tucked in |
| "The elbow bends inwards on raising the hands for the slam, they should raise and go past the head, the same with the swings." | at the top the hands were in front of the chest and inside the elbows (placed in the world under a body that had turned and arched away) | wind-ups in the chest's frame: the hands go up the front, over and back past the head. Take 2 had the elbows up and ahead; since round 3 they are out to the sides and level with the forearms standing on them, the wrist over the elbow and never inside it |
| "Look in the web how to animate slams and swings of the hands correctly." | the first take was authored from the section's own rules alone | looked up first (below) |

Round 2, the same day, of the second take:

| What they said | What it was | What settled it |
| --- | --- | --- |
| "The shoulders (the ones with the little spikes) go inside out on the swings and slam, they also go crazy and then snap on the slam." | each pauldron carried 0.85 of its arm's swing: past upside down with the arm overhead, its axis whirling near straight up, 21 degrees in the slam's last frame | take 3 held it nearly still, which round 3 sent back; what holds is the pauldron's bullet in "What it took" |
| "the slam hands are too close to each other when they are on the ground, make them more separated" | the fists landed 2.9 either side of the middle, 1.2 studs apart: one lump | each under its own shoulder, 5.8 studs apart |

Round 3 (the third take): "Now the arm goes inside the shoulder armor", with a frame of it, then, as I started on a
way to keep the pauldron still and move the arm round it, "No, you should move the shoulder armor with the arm too,
but not inside out". The pauldron's four takes are in "What it took". Of the fourth take: "Good".

What the three rounds had in common, beyond the moves themselves:

- **A piece that only RIDES a limb (a pauldron, a bracer's chain) is checked on its own**: how far it tips from where
  it sits, how far in one frame, and how much of the limb is inside it. I had measured where it clipped and never how
  it moved, then how it moved and not what went through it.
- **A fault I report as "known and left" is not accepted by being reported.** I named the arm in the pauldron's plate
  in the hand-over of take 3; the next message was a screenshot of it.
- **When a fix trades one visible fault for another, the answer is a limit on both, not a pick.** Follow the arm or
  stay upright was never the choice: the pauldron follows AND the arm is kept to what it can follow.
- **Two words from the user settle more than a search**: "with the arm too, but not inside out" is a rule with two
  limits in it, and both went in as numbers (`CARRY`, `RAISE_MOST`).

What the sources agreed on, and where each went:

- **A two-handed overhead slam starts with the hands over or behind the head** (a medicine ball slam: arms straight
  overhead, or bent with the ball behind the head), and its force comes from the stretch before it.
- **A hammer fist lands on the bottom of the fist** (the little finger's side), the thumb tucked outside the fingers,
  swung down like a hammer.
- **Joints break in turn** (Art Babbitt's "successive breaking of joints", in Richard Williams's Survival Kit): the
  drive starts in the chest and shoulder and unfolds through the elbow, the wrist and the fingers. A thrower's arm is
  the same: hips, then trunk, and the forearm lags behind the trunk and the upper arm, laid back with the palm up at
  its furthest, before it comes over.
- **The other arm of a throw points at the target while the arm cocks, then tucks into the body.**
- **A heavy blow's wind-up is big and plain** (raised high or drawn far back), and the limb carries on past the blow.

Before a blow is authored for any creature from here: find how the real move is done and how animators break it
down FIRST, and read `measure`'s two arm lines (the wind-up's wrist and elbow in the chest's own frame, the hand's
turn about its own length) before looking at a single render. A render of a turned body hid both.

### Seeing it, and what the previews taught

- **Poses first, in seconds, with no Blender**: `skel_lib.picture` skins the generator's own triangles and hands them
  to `shots.py` (0.2 s a picture). `skel_clips.py sheet` is twelve frames from three cameras; a handful of chosen
  frames at 430 px each is what a pose is judged from (a twelve-wide sheet is too small to see an elbow in).
- **Films from Blender, headless, from a copy** (`render.py`, EEVEE, about 27 s a two-second clip for three cameras):
  ahead where a squadmate stands, from its side, and from behind where its Lich stands, which is the view its owner
  has all match. Then frames are pulled back out of the film (`ffmpeg -vf "select='eq(n,58)+...',tile=..."`) and
  LOOKED AT: the film is what the user sees, the pose sheet is not.
- **A file that will be copied packs its images** (`image.pack()` in `build_rig.py`): the first films were magenta,
  the copy in the scratch folder having lost its way to `../tex`.
- **The axis map to Blender is a mirror** ((x, y, z) to (-x, z, y)), so `build_rig.py` winds every face the other
  way and lays its UVs in that order: built as the generator wound them, every face looked inward.
- **An earlier take is kept beside the new one** (`preview/clips/v1` to `v3`): the user compares them, and so do I
  when a round's fix seems to have undone the last one's.
- **The export** (`export.py`): `Root` and `Body` carry no piece, and Roblox's importer drops a bone with no skin, so
  each gets a sliver inside the chest; the file's frame is ours plus one (section 7), so the read-back tries both
  neighbours and says which matched. Read back, the rig is 55 bones all with skin, every vertex whole on one,
  18.2 x 10.4 x 24.6 studs, and every clip 0.00001 to 0.00002 studs from the copy.

### Checked, and not

- Checked: every number in the table above (`measure`); Blender's mesh against the numpy skin on every clip (0.00001
  studs); the FBX files read back against the copy by the skinned mesh. Frames of each film looked at from the three
  cameras, every take.
- Known and left: for about six frames of the slam's strike the forearm and bracer pass 0.5 to 0.7 studs into the
  plate under their own pauldron's outer edge (the pauldron eased behind a thrown arm; said to the user, not yet
  answered); the Idle moves little; the swing's claws are as fast over the top as into the blow; the upper arm 0.5
  studs into the collar bone and shoulder blade on the swing's way home.
- Not checked: anything in the engine. The read-back counted 6,195 triangles of the 6,207 built (the importer drops
  some of no area): harmless, not looked into.

### What is left

- The Rise out of the floor and the end (each piece falling by itself: section 16's piece sim, or the game's own
  ragdoll on rigid pieces). Both go through "Before authoring a creature's blow" too.
- The upload (the rig as a Model, four Animations, the two maps), the place's model built to the enemy contract
  (section 16, "Exporting"), its size in a match, and the code that plays it. Each waits for the user's word.
- Its effects and sounds: the floor a fist breaks (`brokenFloor`), the rake's trail, the crystal's glow with its spin.

### Before authoring a creature's blow (the four rounds as a checklist)

1. **Look the real move up first**, and how animators break it down: where the hands start, which part of the hand
   or limb lands, the order the joints go in, what the other limb does. Say the reading back in a sentence.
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
   the piece's own numbers first (how far the limb can swing inside it before it meets a wall: `in_shell` on a sweep
   of directions), then set the share it follows and the limb's limit as one budget. Read how far it tips, how far
   in a frame, and how much of the limb is inside it.
8. **Read `measure` before any render**, and the fastest point a frame with its bone before any film: a jump of
   studs in one frame is a direction passing through nothing.
9. **Say what is still wrong as a question, not as a note**: a fault named in a hand-over came back as a screenshot.

## 36. Models of rigid pieces posed by code: a giant hand, a skull and a spike (the Lich, 2026-12-05, seen in ror, unplayed)

The Grasp of the Grave's hand, the Doom skull and Corpse Lance's spikes have no clip and no Animator: each piece is a
MeshPart named for its bone, and the code moves them (`Client/Utils/lichFx`: `NewRig`, `PoseRig`; the numbers are
`Client/Utils/lichRigs`, generated by `Assets/models/Abilities/Lich/rigs.py` from the models' own generators). The
giant skeleton is the other way (one skinned mesh on clips: section 35).

- **The contract** (lichRigs' header): `world(bone) = world(parent) * CFrame.new(pivot - parentPivot) * turn`, and
  `part.CFrame = world(bone) * part.Pivot.CFrame:Inverse()`. A pose is one turn a bone relative to the rest pose;
  the generator proves it against its own build (2e-6 studs at the worst). A turn may carry a shift too (the skull's
  chevron slides down as the jaw opens). Scaled, a piece's size and its pivot's offset grow together, written only
  when the scale changes; every piece moves in one `BulkMoveTo`.
- **A rig is put in the world by its first pose**, never before: it was seen for a frame where its file left it.
- **The hand** (`graspFx`) is three stored poses and four numbers a frame. Reach (fingers flung wide) to Claw as it
  comes up, on `backOut` past its height and back, turned 0.9 rad and unwinding; sliding, each finger goes 34% of the
  way to Reach and back at 11 a second, a beat behind the last, so it claws the air instead of holding a pose; the
  lean is laid on the forearm's own turn (`turns[FOREARM] = CFrame.Angles(lean, 0, 0) * turns[FOREARM]`), because
  the elbow is the pivot every pose leans about and it is what stands in the hole; coming down it is Claw to Reach
  while it rocks back, then Reach to Smash on a cube of the fall's time. **Smash as modelled stops 6.5 studs over
  the floor** with the elbow in it (rigs.py prints it): the code tips the forearm 26 degrees further, which lays the
  palm on the floor and the claws a little into it, under the crater.
- **The skull** (`doomFx`): its root looks away from the eye (the model's front is its +Z), bobs and nods; the jaw is
  `CFrame.fromAxisAngle(JawAxis, open)` and the chevron's turn is a shift down by `ChevronDrop * open` plus its own
  bob. The jaw has two drivers and no state: open from 0.12 s before it arrives and shut on a cube over 0.16 s after,
  and a chatter (three half-sines of 0.11 s) every 2.6 to 5 s.
- **A spike** (`corpseLanceFx`) is one piece: its butt and the way its point looks. It comes up on `backOut`, turns
  onto its body by an exponential that its rise scales (so it comes up crooked and ends true), draws back along its
  own length, and flies with its POINT as the thing that arrives (its butt a spike's length behind, the way read off
  the arc a fiftieth ahead).

Not checked: any of it in the engine (BulkMoveTo with twenty MeshParts on SurfaceAppearance, the look of a lean on a
phone), and no angle between the stored poses was looked at one by one, only in the films.

## 37. The giant skeleton's Rise and Collapse (2026-12-05, seen in ror on the local rig, not judged by the user, uploaded)

**The Collapse is to be replaced by section 38's Death** (asked for the same day): it plays only until the Death's
clips are uploaded.

The two clips Doomsday's guards were missing (section 35's kit and method; `skel_clips.py`, beats in `clips.json`,
FBX in `fbx/`, films in `preview/clips/Rise*` and `Collapse*`). Authored by a delegated session to a brief; the user
has seen neither.

| Clip | Length | Beats |
| --- | --- | --- |
| Rise | 1.9 s | `HandsOut` 0.067 (each fist up through the floor 7.1 to its side and 6.1 ahead), `Plant` 0.45 (the claws stabbed in about 10 ahead), `HeadOut` 0.517 (the crown through 8 ahead), `Roar` 1.367, `Chain` 1.617. All of it starts under the floor; the hands haul, the crown creeps up while it strains, then the floor gives and the body comes up at up to 66 studs a second, 1.35 studs past its stance and back; ends on the stance to 0.000 |
| Collapse | 1.8 s | `Break` 0.3 (the tail's tip lets go), `Thud` 0.867 (the rib cage lands), `Down` 1.1 (the skull lands). A shudder and the head dropping, then every piece falls by itself from the far ends in (tail, claws, hands, forearms, jaw, arms, ribs, neck, the skull last, since the eye is on it), at the ragdoll's gravity (118), into a heap about 6 studs round a middle 2.4 studs ahead |

What the game does with them (`doomsdayFx`, `LichCore.Doomsday`):

- **The body is unseen for the first 0.05 s of its Rise**: parented and played in one frame, a skinned mesh is drawn
  once in its rest pose (standing whole over the floor) before its Animator poses it under it.
- **The floor is broken where the clip comes through it, when it does**: the fists' two holes as it starts, the
  head's burst and the body's crater at `HeadOut`, dust and bricks as the shoulders follow (0.867), the roar's cue
  at `Roar`. The spots are the clip's own, read off `clips.json` into `doomsdayFx`'s Tune: a change to the clip
  changes them there.
- **A one-shot that runs out lets its pose go** (section 17): the heap would stand back up. The pile of bones is laid
  at `Down`, the fallen mesh fades out from there, and the model is destroyed 0.08 s before the clip ends.
- A guard may start a blow from the Rise's `Chain`; the game starts them all at 3.1 s, after the last one's.

Left as they are, and to ask about when the user sees them: the rise is the same on both sides, as the Slam is; the
upper arm is 0.6 studs into its pauldron's plate for a few frames at 1.0 s (the Slam's known 0.9); the heap's pieces
go through each other (no piece collides with another); `GiantSkeleton.blend` does not hold the two actions (they
were baked on a copy: `blender -b ../GiantSkeleton.blend --python skel_clips.py -- bake Rise Collapse` adds them).
**Uploaded the same day on the user's word** (`Assets/models/Abilities/Lich/upload_skeleton.py`: the rig as a Model,
the six clips as Animations, ids in `fbx/ids.json` and `LichCore.GUARD_CLIPS`); the uploaded rig's bones rest where
the offline rig's do (Head, Hand_L, Hand_R, Core compared), its front +Z. Not played in the engine yet.
The offline rig for films is `Assets/effects/lich/make_skeleton_rig.py` (a skinned Roblox mesh written from the
generator, every vertex whole on one bone) and `bake_clip_rbxmx.py`; ror's poses match the numpy ones to 0.002 studs.

## 38. The giant skeleton's Death and Hit (2026-12-05: the Hits "good", the Death's third take not judged yet; uploaded the same day on the user's word)

Asked for after the user saw the guards "staying still and then despawning" at the end of a Doomsday: a death and a
hit, with the T-Rex's and the Spider Queen's as the bar (sections 16 and 18). Section 35's kit, in `skel_clips.py`;
beats and floor spots in `clips.json`, FBX in `fbx/`, films in `preview/clips/` and, through the game's own code,
`Assets/effects/lich/preview/abilities/doomsday_death*` and `doomsday_hit`. Section 37's Collapse (a shudder and a
straight drop in 1.8 s) is what plays until these are uploaded, and goes after.

| Clip | Length | Beats |
| --- | --- | --- |
| DeathLeft / DeathRight | 6.4 s | `Catch` 2.7 (the right hand's claws into the floor), `Catch2` 2.95 (the left's), `Give` 4.25, `Break` 4.433 (the ribs let go), `Thud` 4.567 (they meet the floor), `Down` 5.217 (the skull lies still). The soul is torn out: a jolt back in 0.2 s, the one quick thing. Then slow: the left hand clawed over the cage, each finger working, while the right reaches out ahead and shuts on nothing, the head following it, the body sinking. The float fails and it SINKS onto its claws, one hand set down and then the other, elbows up; it holds there, pushes up and lifts its head once. The left arm gives, the body drops onto that side, and it comes apart AS IT GOES DOWN, in a third of a second: the tail from its tip up and the left pauldron, the ribs, the right arm, the jaw, the skull (off the neck 13 studs up, already turning onto its cheek) and the neck from the top down. The pieces fall as things fall, drift a little apart, and lie: the skull on its cheek, face out. DeathRight is the mirror |
| Hit / HitLeft / HitRight | 1.0 s | `Chain` 0.567. A blow from ahead, or from that side: driven back (or across and rolled away) in 0.1 s, the head left behind and then whipped after the body, the jaw knocked open, the arms and tail thrown the other way on their own lag, the pauldrons jumped, the crystal knocked up in its cage; back past the stance with its claws up and its head on what struck it, and home |

Measured (`measure` prints them), the third take: after the jolt (1.7 studs a frame) nothing whole goes over 0.85
studs a frame and the body is under 0.35 up to `Give`, 0.48 from there to `Break`; the biggest change of speed in one
frame is 0.68; nothing but a planted hand's claws under the floor (0.9 at the deepest), the planted claws 0.04 off
their spot at the worst; 24 pieces let go from frame 256 to 281; the ribs let go 1.1 studs over the floor and meet it
8 frames later at 10 studs a second; the skull lets go 13 studs up, meets the floor at 51 studs a second, is 54
degrees from how it let go as it lies and sleeps with no push; the pieces lie within 11.7 studs of the ribs' middle;
the last is asleep on frame 377 of 384; each FBX read back 0.00002 studs from the copy. The Hit starts and ends on
the stance to 0.001.

### What the user sent back (the second take, their words)

"The last part of the death animation of the giant skeleton is bad, he has all the time in the world to put himself
into the position of rest to just burst after, make him burst into pieces while going in the pose of rest."

The second take answered "too fast, not smooth" by laying the whole body down on its ribs over a second, the head
turned onto its cheek, and only THEN letting the pieces go where they lay. A thing that is about to fall apart does
not first arrange itself: the two were phases, one after the other (the same fault as legs curling under a frozen
body, section 18). Now the keys are the same and the letting go is moved onto the fall: it starts as the left arm
gives, the ribs let go 0.18 s after it, and it never reaches the floor whole. "Slow" is for what the creature DOES;
what it is no longer holding falls as fast as things fall. The clip is 0.6 s shorter for it (7.0 to 6.4).

- **What has not let go yet rides what it hangs from** (`fall_apart`). Before, a piece went from the clip's pose to
  its own fall, so everything hanging from the ribs had to let go no later than they did, or it would have hung in
  the air on the keys. Now a bone whose parent has fallen keeps the clip's own pose AGAINST that parent until its own
  start: the skull goes down with the ribs for 7 frames, the neck still turning it over onto its cheek, and comes
  off already on its way there. That turn is why it lands on the cheek (54 degrees from letting go, no flip, no
  push) where the pieces' sum had always laid it on its mask: the second take's searched rest (`DEATH_LAID`) is
  still where the neck is taking it.
- **A piece starts with the speed it had as it rode**, read off the last two frames as they were DRAWN (riding
  included), never the clip's keys. So what lets go of a spinning piece is flung: an upper arm let go two frames
  after its pauldron (which gets a turn of its own) left at 52 studs a second and rolled 17 studs. A piece lets go
  ON the frame of what it hangs from, or before it.
- **Falling together is not coming apart.** With every piece let go inside a third of a second and nothing but
  gravity, they fell in formation and the heap was the laid pose again. Each piece but the ribs gets a small push
  level out from the ribs' middle (`burst`, at most 14 studs a second for a 25-stud creature) and the top ones a
  little up (`pop`), and the pauldrons, neck and tail bones a turn. It reads as let go of, not blown up.
- The ribs are a piece now too (with the crystal, and the Body bone, which the tail hangs from: the tail is let go
  first, from its tip up, or it would swing through the floor on them).

### What the user sent back (the first take, their words)

"The hits are good, but the death is not smoothly at all, it goes too fast and at the final the skull makes a flip
and lands straight on it's chin and somehow balances in with the chin."

The first take was 3.6 s of ten quick beats: a catch that slapped down at 170 studs a second, a topple that slammed
and threw the skull, which I had authored into a full turn in the air landing upright on its jaw (because the pieces'
sum always laid it face down, and I wanted the face seen). Section 18's rules were known and not applied: I read
"the most satisfying and juiciest" as more beats and harder impacts. For a death it is the opposite.

| What they said | What it was | What settled it |
| --- | --- | --- |
| "not smoothly at all, it goes too fast" | every beat on its own clock at full speed: 1.3 to 2.8 studs a frame through the whole of it; rings and rocks that started at their peak (a jump of degrees in one frame); a 12 Hz shake; hands sped up into the floor and stopped dead | the same keys played on a slow clock (`DEATH_PACE`, `death_clock`: about 0.4 of their speed after the jolt, the clock coming to REST on the ribs' landing); rings start from nothing (`decay(..., phase=-pi/2)`); the shake at less than half; the hands' way to the floor eased at both ends; the tail and chains eased over the frames round them (`eased`: laid out by a floor rule a frame at a time, their tips flicked 0.9 studs between two frames, which only shows at this pace) |
| "the skull makes a flip and lands straight on its chin and somehow balances" | an authored tumble ending on a pose the skull could not hold | nothing is thrown: the body is laid down and the neck turns the head onto the one rest that both STAYS and shows its face (on its left cheek, face out: `DEATH_LAID`, searched), and a piece may only sleep where its middle is over what it touches (`lies`) |

### What it took

- **The body's height is worked out from what must touch the floor.** A track of "how far the lowest point of the ribs
  and pauldrons is over the floor" (`DEATH_OVER`), and the Body's height solved from it each frame whatever the turn
  is (the hold on its claws, the push up, the drop as the arm gives; from `Break` the ribs are a piece of their own).
- **The stance is already hunched, so a little pitch hides the face.** Body 30 with the neck and head 46 more showed a
  player in front the top of the skull for a second. The face is the creature: the body may go over, and the neck and
  head are keyed back against it (the hold is body 28, neck -8, head -5, then the look up at -24 and -17).
- **`Arm.reach` may be called once a pose.** It takes the pauldron with the arm FROM WHERE IT FINDS IT, so a second
  call tips it twice: the shoulders wandered studs across the body under a solve that called it thirty times.
  `reach_again` puts the pauldron back as the trunk left it first.
- **A planted hand is the forearm's own.** The Rise's hand (a world turn from the shoulder's height) bent the wrist 49
  degrees sideways and 92 back here, where the forearm does not stand in a hole. The hand is left as it rests on its
  forearm and the WRIST is solved so the three finger claws' points sit on their spot (`death_plant`: Newton's steps,
  since moving the wrist turns the forearm and the hand with it; a fixed-point walk did not converge; warm-started
  from the last frame asked for, tried again from over the spot). Then the elbow's pole decides everything: out to
  the side the forearm lay flat and the knuckles went 3.9 studs under the floor; up and out in the WORLD (not the
  chest's frame, which tips over with the body) it stands on its claws. Where a knuckle would still go under, the
  spot is let up until it does not.
- **The pieces' sum lays a skull with a flat mask on that mask, every time** (312 throws tried, forward and backward
  spins: all face down), and its rubbing lets a piece "sleep" balanced on an edge. The first take authored a tumble
  round that and was sent back. What holds: `lies` (a piece's middle must be over the patch of floor it touches, or
  it is pushed on over and may not sleep), then the rest found by throwing the skull every way under that rule and
  keeping the one that shows its face (on its cheek), then the least turning of neck and head that reaches it from
  the ribs as they lie. The neck is too short to put it on the floor turned so; it hangs 2 studs over and drops.
- **A clip's pace is one curve over the keys' own clock** (`death_clock`), so a retime is a list of numbers and the
  hands' paths, the planted solve and the clutch stay as tuned. What a slow clock shows that a fast one hid: the
  tail's tip flicking on the floor, a solver walking an elbow round its limit in steps (the reach was lowered out of
  it), anything that starts at its peak.
- **A piece that is thrown lets go ON the frame of the stop** (the first take), so it starts with the speed the clip
  had it at: let go a frame later it only drops. Pieces are groups (`fall_apart`: a hand keeps its fingers, a
  forearm its chains: thirteen loose finger bones were litter), and a piece that starts with its claws in the floor
  is let up out of it and never popped.
- **An arm whose forearm has fallen keeps its shape against the chest.** Still aimed at where its hand had been in the
  world, the upper arm jumped 3.4 studs in a frame as the body toppled past it.
- **Mirrored pair, staggered.** Guards dying the same death on the same frame is one death twice: the game plays
  DeathLeft on the left guard and DeathRight on the right (two since 2026-12-05, one each side), one after another:
  each once its blow in hand is done, the next at least `END_STAGGER` (1 s) later, and the one still standing hunts
  and strikes on until its turn (the user's, 2026-12-06). The server tells each death (`DoomsdayGuardDied`).

### In the game

- `LichCore.GuardEnd()` is the end both sides time by: the Death once both its ids are in `GUARD_CLIPS` (they are,
  since 2026-12-05: `upload_skeleton.py`), the Collapse until then. The server lays each guard's pile at its own `Down`, where its ribs lie (`LichCore.GuardPile`).
- `doomsdayFx`: the soul torn out as it starts, the floor broken a little under each hand's claws, chips of bone
  thrown from the ribs on `Break`, dust where they meet the floor on `Thud` (no crater), the mesh faded out from
  `Down` over 1.1 s and gone 0.08 s before the clip ends (section 17). Cues named
  and silent until their round: GuardDeath, GuardCatch, GuardThud, GuardHit (GuardFall is the bones down).
- **Every clip is loaded as the guard comes into the world, and fetched at start** (`ContentProvider:PreloadAsync`).
  A clip first loaded as it is played is still coming down, and the guard holds its rest pose for as long as that
  takes: my reading of the "staying still and then despawning", though in the probe below the clips were already
  cached and the end played. The body is also not shown before its Rise has a length.
- **The Hit has no hurt behind it**: a guard cannot be hurt. It plays when an enemy's or a boss's warned blow lands
  on a guard (`doomsdayFx.Struck`, told by TelegraphController's `strike`), never out of a blow the guard is
  gathering (that blow is the server's), not twice in 1.4 s. Whether monsters should be able to kill a guard is the
  user's to say.
- The ror preview counts a clip baked for the local rig as uploaded, in its own copy of LichCore
  (`preview_abilities.sh`), so a new clip is filmed through the game's code before it has an id.

Checked: `measure`, Blender's mesh against the numpy skin (0.000006 studs), the FBX files read back, frames of the
Blender films and of the ror films looked at; in a lobby playtest (a client probe on its own copy of `doomsdayFx`)
the uploaded Rise, Idle and Collapse played on the engine's rig, staggered, the head going from 20 studs to 6 and the
mesh fading out. Not checked: the new clips in the engine (not uploaded), a real cast through the server, the Hit
from a real telegraph.

Left, to ask about when the user sees them: the left hand's claws 0.5 studs into the breastbone while it holds the
cage; the left bracer 0.8 into its own pauldron for about a quarter of a second as that hand goes down to the floor
(routes for the wrist were swept: 0.8 was the least); the death is 6.4 s, the bosses' are 4 and 5.3; the right
upper arm 0.5 into the collar bone and shoulder blade during the reach (the swing's known fault); pieces pass through
each other on the floor.

## 39. The Witch's moves, posed by code on the avatar (2026-12-05, seen in ror on a stand-in only, unplayed)

The Witch plays no clip: every move is a pose laid on the avatar's own walk by BodyPoseController, as the Minotaur's
and the Lich's are, so it plays on any avatar at any size with nothing uploaded.

- **The throw** (Potion Toss): `Stance` thrown back (chest 0.22, nod 0.12) for 0.09 s, then forward (-0.2, -0.06) with
  a `Kick` of 1.4 up the arms, given back 0.22 s later. The bottle leaves the right hand, the second of an empowered
  throw the left.
- **The call** (Cauldron): the chest back 0.24 and the head up 0.32 with a `Kick` of 2.2, given back after 0.45 s,
  as the pot appears over its spot.
- **Seated astride** (Midnight Ride): `BodyPoseController.Seat(model, isSeated)`, new for it. Each thigh is lifted
  1.2 rad forward and splayed 0.2 rad out about its own hip (in the torso's frame, on the hip's C0 after the lean), eased
  there at a rate of 9; and the Animator's walk and fall clips are taken off the legs by as much, in PreSimulation after
  the Animator has written them (the hips' `Transform` blended to rest). With it a `Stance` leaning the chest 0.3 into
  the flight and the head up 0.25; landing, the body sunk 0.45 and leaned 0.2 for 0.35 s. The arms stay the aim's: she
  holds her gun and shoots as she flies.
- **The broom** is the Witch's own model welded to her torso on her back and to her root ridden (`rideFx`): the swoop
  between the two is eased out over the mount's 0.55 s (0.45 s back), arcing 1.6 studs out and twirling once about its
  length; its glass heart is a second piece on its own weld, swung about its cord's pivot by a spring (2.6 a second,
  damped 0.25) that the broom's way along its length throws.

Not seen on a real avatar: the seat's angles are judged on the stand-in's rigid legs in the films
(`Assets/effects/witch/preview/ride_*`); look at an R6 avatar on the broom in the first playtest, from behind and the
side, before changing them.

**Riding all the time** (2026-12-05, the user's: "the witch should always fly on its broom and the ultimate raises
it"; seen in ror on a stand-in only). Every Witch is seated whenever her body is up and shown, and the broom's hover
is a frame the whole seated body is carried in (`BodyPoseController.SeatOf`, set to `rideFx.SeatPose` by the
MidnightRide kind), in the root's space, about the seat 1.15 studs under the root:

- **Round 2 (the user's, the same evening).** Holding nothing, an R6 body on a broom left its arms on the walk clip;
  now both hands rest on the stick by its knob (`Aim.Grip`: each arm turned by Aim's own `reach` so its hand sits 0.3
  over its point, the right 2.5 studs ahead along the stick, the left 2.05, sliding out of the shoulder as a gun's
  hold lets it; measured in a Lobby playtest, each hand's end 0.27 studs from its point, a hand's half), the chest
  leaned forward over it and the head 0.34 up to keep the eyes ahead, eased in and out at 8 a second as a tool
  comes and goes. Her body idles on its own: breathing (0.035 rad at 0.27 a second), a look round every 2.5 to 5
  seconds (up to 0.6 rad, held 0.9 to 1.8 s, then back ahead) and a shift in the seat every 6 to 11 (the lift and roll
  thrown); all of it fades as she goes (none at 22 studs a second) but the breath.
- **Round 3 (the user's: "the legs go too much in a walk position").** The idle swung each leg at its own rate, out
  of step, and going swept both back 0.45 until they hung near straight down: from behind, a stride. Now both legs
  swing together, 0.07 rad at 0.45 a second, the left 0.35 rad behind, sweep back only 0.18, and the seat holds them
  sitting: thighs 1.1 rad forward and 0.38 out (0.75 forward hung them like standing; 1.2 and 0.2 out put the hands
  among the feet), the hands moved out to the knob (2.75 and 2.35 studs along the stick, past the feet) and the chest
  leaned 0.5. **The charm hangs as a pendulum** (it "makes strange movements"): it was thrown by the change of the
  broom's speed between two frames, so every start, stop and jitter of a replicated root flung it; now it is sprung
  (2.4 a second, damped 0.22) toward the world's down less the broom's push (smoothed over 0.06 s, counted up to 0.6
  of gravity), along the stick and across it, at most 0.7 rad, so it hangs straight as the broom tilts. Measured in a
  Lobby playtest walking, strafing, jumping and backing: straight down standing, 46 degrees off it at the most, never
  more than 11 degrees in a frame. The seated legs keep the walk's turn (`LegYaw`) and the broom turns with them, handed through `SeatOf`: an
  unarmed body's root turns gradually toward its walk (the Humanoid's AutoRotate) and on foot the legs lead it at
  once; locked to the root, the seated body read as turning slower. The gun's aim frame (`Aim.Hold`) now takes back
  the seat's tilt and none of the walk's lean, which a seated body does not draw.
- **One owner of the lean.** Seated, the body's own lean from the feet (the walk's accel and speed springs) is scaled
  out by the seat and the hover is its only lean: a lean from the feet tipped the body off what it sits on. The legs
  keep none of the walk's turn (LegYaw) or a swing's pivot while seated, so they stay along the broom; the head's
  levelling scales out with them.
- **One frame for body and broom.** `SeatPose` is worked out once a frame (keyed on `time()`) by whichever asks
  first, the body's PreRender pose or the broom's step, so the two never disagree by a frame whatever order
  RunService fires them in. It reads the root's own motion (its position's change, smoothed over 0.05 s; its yaw's),
  which every client has for every body, never the Humanoid's state, which only the local body has.
- **Its springs** (rad/s and damping): tilt 8 and 0.5 (overshoots once, settles), lift 11 and 0.38 (bounces). A jump
  is a climb faster than 20 studs a second (a stair's step is slower); a landing throws the lift down 0.09 a stud a
  second of the fall (1.5 to 6) and the nose with 0.4 of it. The take-off of Midnight Ride throws the lift down 5 and
  the nose up 3.5 as the body climbs: a crouch, then the broom noses up its climb. Catching her, it is thrown down
  4.5.
- **The fall off it** is the broom's, not the body's: a downed body bursts into its bricks at once on every client
  (`reviveFx.Crumble`), so the moment reads as her blown off the broom while the broom is flung on. It tumbles by its
  own integration (gravity 62, an angular velocity about her right and its length, two bounces off its lower end,
  each giving back 0.36 of the fall and 0.6 of the way, the end that hits stopped so the rest goes over it), then is
  laid on its side (its length along the floor, its Z up, so its heart lies flat beside it) over 0.24 s while it skids
  to a stop. Coming back it follows a cubic curve from where it lay, up 3.6 studs, over to 3.5 studs above her seat
  and onto it, its turn eased onto her seat's by 70% of the way and twirled once about its length.

## 40. A body that glides instead of walking, in code (the Lich, 2026-12-05, seen in ror on a stand-in only, unplayed)

Every Lich floats over the floor instead of walking (PlanAbilities.md, "The Lich's own look"): `BodyPoseController/
Glide`, its numbers in its `Tune`, switched on with the aura by the Doom passive's client. A pose only: the root, the
Humanoid, the hitbox and the speed are anybody's.

- **One frame for the body, like the broom's seat.** `Glide.Frame` (the lift, then the tilt about a point 0.4 over the
  root's middle, the chest) goes into `Motion.Pose`'s `lean` after `SeatFrame`; the walk's own lean from the feet,
  its legs' turn and their clips are scaled out by the glide's share (`standing`), and Aim undoes the glide's tilt
  as it undoes the lean, so the gun stays on the aim line while the body tips under it.
- **Limbs hang as pendulums in the world's terms.** Each leg's angle is sprung toward a target in the world (hang, drag
  with speed, more under a push, a drift, a slow wave at speed) and drawn off the body as that less the body's tilt:
  so a body that tips forward leaves its legs behind for a moment, and a stop swings them on past the hang with no
  extra rule. The two legs share their sideways swing (rolled apart, R6's touching legs cross) and pitch on two
  springs a little apart (5.2 and 5.8 rad/s, damping 0.3), so they never move as one block. An empty-handed body's arms
  do the same, lighter, written over the clips in PreSimulation as the seat writes the legs.
- **Read off the root's own motion**, so it plays the same for every body on every client: its position's change
  smoothed over 0.05 s for the tilt, and the engine's vertical velocity for hops and landings. Smoothed, a landing
  was told six frames late; and **a jump's top is not the floor**: the climb is under 6 studs a second for a moment
  there, so the floor is only "under it" after a tenth of a second of being level. Before that rule the fall was taken
  up as a stair's step and the body rose 0.75 over the root all the way down.
- **The lift is a spring off the root, not a follower of its height.** A world-space follower of the root's height
  lagged under it the whole climb of a jump and popped 0.7 studs over it at the top (14 studs a second up while the
  root had turned). Now near the floor (within 0.15 s of it) the spring takes up the root's change of climb, all of it
  under 18 studs a second and none past 30 (a jump launches at 50), so a stair is floated up and a step off a ledge
  floated down; a hop throws it down 2.5 (spring speed), a landing 0.12 a stud a second of the fall (1.5 to 6). A
  stair's climb (20 studs a second) once counted as a hop: a hop is past 35.
- **Kicks are small.** A landing that swung the legs 0.7 of its dip and nodded 0.4 pinned them at their limit for a
  fifth of a second and flung them back 36 degrees: now 0.25 / 0.2 and 0.15.
- **Measured** (`lune run tools/lune/glide.luau "$PWD" [beat]`, a beat's name to trace it frame by frame): a start
  tips 21 degrees with the legs 28 off the body, a stop 11 back with the legs swung 6 past, a strafe banks 16, a jump
  dips the chest back 13 and lands with a 13 nod, stairs give 0.3 to 0.45 studs and catch up, and the feet are never
  under 0.47 studs from the floor. **Filmed**: `Assets/effects/lich/preview_glide.sh` poses a stand-in from the real
  module as Motion.Pose composes it, with the real aura and glide effects; `glide_camera.py` turns an earlier run's
  record into a camera that trails the root (ror's camera does not follow by itself), for `follow_back`,
  `follow_side` and `follow_armed`.

## 41. A harpoon's pieces and the bodies it carries, in code (the Harpoon Gun, 2026-12-06, filmed in ror, fired in a Lobby playtest)

- **The gun's pieces follow the shot, not a fixed travel** (`Client/Utils/harpoonAction`): its harpoon is gone from the
  shot until its copy is reeled home, then slides in from its travel's far end over 0.08 s, knocks 0.12 of it past its
  seat and rocks back over 0.14 s; its reel turns 0.17 radians for each stud of line out (a frame of the fastest flight
  turns it about 25 degrees, so its eight sides are seen to turn rather than strobe) and winds back as it comes home,
  following the line harpoonFx draws out (`lineOut`), so it is at rest as the harpoon seats (it first snapped back there).
  Each Weld is written only when its turn or travel changes.
  harpoonFx hands it each shot's beats (`Fire`, then `Retime` once it knows when the harpoon is home); a shot before the
  last one is home takes the pieces over (`Shot`).
- **A carried body is posed by the harpoon, on every client** (`EnemiesController.Drive` through the AbilityController's
  `Bodies` leaf, as Bull Rush's heap): thrown onto the shaft over 0.07 s from where it stood, its chest on the drawn line
  `HarpoonCore.SlotBack` behind the tip, leaning back 32 degrees off it (its feet trailing, its face to the gun), wobbling
  7 degrees at 13 rad/s, lifted onto its own floor where the line runs low; crushed onto the head at the stop over 0.06
  s, then dropped upright onto its feet over 0.22 s and given back. A body that dies on it is the place's to ragdoll,
  thrown on ahead by a small blast behind its chest (`blasts`).

## 42. A staff carried planted and its jaw that snaps, in code (the Skull Staff, 2026-12-06, filmed in ror, cast in a Lobby playtest)

The Skull Staff's motion (`src/Global/Client/Utils/skullStaffMotion.luau`, pure, so the game, first person and the
films pose the same numbers), played by `SkullStaffController` (Hold "Skull") on every client for every holder, the
right arm reached for the palm after the Animator (`bodyFit.ReachArm`, as the Lightning Staff's), the staff placed
through the grip weld so the palm is the arm's own hand end.

- **At rest it stands beside its holder** on its grip, nearly upright, its foot just over the floor
  (`GunSources/SkullStaff/hold/pose.py`'s REST: the palm at (1.4, -0.55, -0.8) of the torso), the skull's back turned at
  its holder, swaying a little on a softer spring than the Lightning Staff's (a nine stud staff has weight).
- **A cast** (keyed for a cast every 0.5 s, played faster by a faster staff): reared back a beat (0.07 s), then lunged
  at the crowd held upright, the skull tipped forward so its mouth looks ahead (0.15), held, and home (0.5). The jaw has
  keys of its own on the cast's own seconds (a Fire Rate card never moves them): wide by the release (0.12), held, snapped
  shut, a bounce and shut (0.35), so the skulls always leave the open mouth.
- **The Death's Head**: raised high and reared back (0.2 s) while the giant skull grows in the jaws, trembling as it
  fills (two sines on the palm), then thrust down the aim on its release (0.55 s, `SkullStaffCore.HEAD_RELEASE`), held,
  and home by 1.4 s; the jaw gaping to the release and snapped shut on the giant as it goes.
- **The jaw is a piece of the model on its own Weld** (`Jaw` in `GunsCore.PIECES`): turned about its hinge's `Pivot`
  (its X the hinge's axis), 30 degrees at its widest, written only when it moves; first person's copy mirrors it.
- **The charge** is the spine's five discs (the model's `Charge1` at the bottom to `Charge5` under the skull), one more
  lit a cast, all pulsing while the Death's Head is due, flaring out as it goes.

Filmed in ror through the real module (`Assets/effects/skull/preview.sh hand`, `head`, `head_slow`, `fp`), cast in the
Lobby's range by probe. Not seen: a body the game lifts or grows (the Lich's glide lifts the staff's foot 1.1 studs off
the floor: the hold places it by the palm, not yet by the model's `FOOT_AT`).

## 43. A break-action's shell that rides its barrel, in code (the Flare Gun, 2026-12-06, filmed in ror, fired in a Lobby playtest)

`Client/Utils/flareAction`, handed each shot and frame by `gunAction` (as crossbowAction is): the Flare Gun's `Tube`,
`Shell` and `Lanyard` posed together, its `Hammer` gunAction's. Every number is its `Tune`; the cycle is shut by 0.42 s,
inside the gun's 0.55 s between shots.

- **The barrel is thrown, not worked**: it drops open over 0.08 s from 0.05 s (a hit that eases out), 12% past its stop,
  and settles on it as a spring; held open; snapped shut over 0.06 s from 0.36 s, speeding into the frame, and bounces
  off it. A shot while it is still open throws it open from where it is (`From`).
- **The shell rides the barrel**: each piece hangs off the Handle in the game (the generator's nesting does not reach
  it), so the shell's shift is the barrel's drop times its own slide along the bore at rest. Gone from the shot (it
  flew), it fades in a whole shell behind the chamber at 0.17 s and slides home by 0.3 s, faster as it goes (a thumb
  pushing it), and knocks back a little. Seen from the side the barrel's tilt brings it in from above and behind the
  frame.
- **The ring is a pendulum kicked three times** (the shot, the barrel opening, its snap shut), each a damped swing; it is
  let go once faded (`CYCLE`, about 1.2 s, so a held trigger keeps it moving).
- **The spent case and the seat are flareFx's** (VFX.md 75), on flareAction's beats (`EJECT_AT`, `SEAT_AT`), read through
  `flareAction.Seated` (where a shell seated in the barrel lies now).
- First person's copy takes each piece's place off the held tool's (`flareAction.Shift`, scaled to the copy) and the
  shell's fade (Viewmodel.md 23). Third person is the held tool itself.
- Filmed: `Assets/effects/flare/preview.sh cycle`, `cycle_side`, `stills` (the game's own model on its own meshes).

## 44. A statue that wakes: a gargoyle on 18 bones, its clips as functions of time (the Gargoyle's Stone Ward, 2026-12-06, filmed in Blender, uploaded and in the game, not judged by the user)

The rig and every clip of the Gargoyle class's statue (PlanAbilities.md, "Gargoyle"; the model is Models.md section
57). Section 35's method on another generated body: the clips read the model straight off `gargoyle.py`, a pose is one
rigid deform a bone, and nothing is shown before `measure` has been read. What is new here is a body with legs that
stand on something, a plinth it leaves and comes back to, wings, and a statue that breaks. **Nothing is uploaded and
nothing plays in the game**: the user has seen none of it yet.

### Files and commands

Under `Assets/models/Abilities/Gargoyle/anim/`:

| File | What it is |
| --- | --- |
| `build_rig.py` | headless: `../Gargoyle.blend` from `../gargoyle.py` (one mesh, 18 bones, every vertex whole on one, the two maps packed in the file) and `rest.json`. The giant skeleton's, on this model; on the existing file it replaces the rig and mesh and keeps the actions |
| `garg_lib.py` | numpy: the model as arrays, the limbs solved from where their ends go (`Limb.solve`, `Limb.pin`, `seat`), the wings from their four angles (`put_wing`), loose parts on springs, pieces that fall by themselves on the floor and the plinth (`fall_apart`), the measures, pictures through the generator's own renderer. The curves, springs, measures and Blender channels are section 35's, copied (skel_lib builds the skeleton as it loads and its poses read its own model) |
| `garg_clips.py` | every clip as a function of time; `measure`, `sheet`, `film`, `json`, and `bake` (in Blender: it bakes with the skeleton's `skel_bake.py`, saves, and compares Blender's deformed mesh with the numpy skin) |
| `render.py` | headless films from a COPY: three cameras side by side (ahead, its side, behind it where its owner stands), a quarter-speed copy, a sheet. A clip about the air is filmed with the plinth masked out, a swoop with the rig moved across the floor as the game would move it |
| `export.py` | headless on a COPY: the rig's FBX and one a clip through `tools/rig/to_fbx.py`, each read back and compared by the skinned mesh. Uploads nothing |
| `clips.json` | each clip's length, beats, place and what it starts and ends on; the swoop's travel curve and where its feet and claws land; where the broken statue lies; the hover's heights; and the four perched poses as bone turns |

```sh
cd Assets/models/Abilities/Gargoyle/anim
python3 garg_clips.py measure [Clip ...]          # GARG_TABLE=1 adds the speeds every tenth of a second, by part
python3 garg_clips.py sheet Wake                  # frames from three cameras in a few seconds, no Blender
python3 garg_clips.py stills Hover 0 8 16 24      # chosen frames, a row each (a beat frame by frame: 4 s)
python3 garg_clips.py beats                       # each flying clip's flaps and gusts, for GargoyleCore
python3 garg_clips.py json                        # clips.json
blender -b --factory-startup --python build_rig.py                     # once, or after the model changes
blender -b ../Gargoyle.blend --python garg_clips.py -- bake            # every clip; prints 0.000003 studs apart
cp ../Gargoyle.blend <scratch>/c/ && blender -b <scratch>/c/Gargoyle.blend --python render.py -- ../preview/clips Wake SwoopLeft
cp ../Gargoyle.blend <scratch>/x/ && blender -b <scratch>/x/Gargoyle.blend --python export.py -- ../fbx
```

### Two places, and what a clip starts and ends on

The plinth is the `Root` bone's and no clip moves it (Root is the game's, as on every rig here); everything else hangs
from `Body`, which every clip keys. A clip is written about one of two places:

- **The perch**: the plinth's own place. `Land`, the `Hit`s, `Shatter` and `Crumble` stay on it. Each starts or ends
  on **PERCHED**, the model's rest pose.
- **The air**: a point on the floor under the gargoyle, which the GAME moves. `Hover`, `Fly`, the `Swoop`s and
  `CrumbleAir` are written about it and never leave it across the floor: a clip holds the heights (the hover's, the
  dive to the floor, the way back up) and the game the way across. Each starts or ends on **HOVER**, the Hover loop's
  first frame (the Body's pivot 10.2 studs up, the lowest talon 6.3, over a crowd's heads). `Wake` leaves the perch
  and ends on HOVER over the plinth; `Settle` starts there and ends on PERCHED.

So the game's chain is `Land` > standing (no clip: a perched pose set on the bones) > `Shatter` / `Hit` > `Wake` >
`Hover` / `Fly` > `SwoopLeft` or `SwoopRight` (HOVER to HOVER) > ... > `Settle`, with `Crumble` from PERCHED and
`CrumbleAir` from HOVER when it is destroyed. `measure` prints how far each clip's first and last frames are from what
it should start and end on: 0.0000 for all of them.

**How the game moves it is still to build**, and the clips assume the least: no clip keys Root, and the travel across
the floor is laid on the Body bone over the clip (the plinth stays under Root). A swoop's travel is the clip's own
curve (`clips.json`, `travel`: the share of the way done each frame from `Dive` to `Impact`, gathering speed as the
fall does), so the feet meet the floor where the game aimed them on the frame the clip lands.

### The set as built

| Clip | Length | Beats |
| --- | --- | --- |
| Land | 1.0 s | `Impact` 0.1. The game holds the first frame while the statue falls (lifted out of its crouch, head up, jaw dropped, wings and tail dragged up by the air, the wings fluttering) and lets the clip go a tenth of a second before the floor. Then every part slams down past where it rests and rings back at its own rate: the body at 3.4 a second, the head a beat behind it, the jaw clacking shut, the wings rattling longest, the tail slapping the plinth's back and coming off it |
| Hit / HitLeft / HitRight | 0.5 s | bitten or struck from ahead, or on that side. Stone does not flinch, it is knocked: a jolt back (or across) out at once and home, the head behind the body, the wings and tail after. 0.36 studs a frame at the most: small on purpose, it plays under a crowd |
| Shatter | 1.33 s | `Fire` 0.483 (the shards go), `Chain` 0.9. It gathers for 0.4 s (down into itself, head tucked, jaw shut, wings clamped, shaking harder and harder), throws itself open in a tenth of a second (chest out, head back and roaring, wings snapped half open, tail whipped up, the hands off the plinth's edge with the chest), hangs there shuddering, and folds back into the statue |
| Wake | 2.3 s | `Crack` 0.067, `Shake` 0.4, `Roar` 1.1, `Leap` 1.667, `Chain` 2.067. Two jerks of the head as the stone lets go, each a stop, under a tremble; a wet dog's shake (the head leads, the body answers the other way, wings and jaw rattle behind); it rears up on its legs throwing its claws and wings wide and roars with its head swept across what is in front of it; it coils (wings high, head down), and leaps off on its first downstroke, a little past the hover and back onto it |
| Hover (loop) | 3.0 s | four beats of 0.75 s, no two the same size (since 2026-12-07, below: it was two alike in 1.5 s). The wings as a bat's (below); the body rides them, up through the downstroke and a little behind it; the head is held nearly still on what is below; arms, legs and tail each trail the body by a little more, the right side a twentieth of a beat behind the left |
| Fly (loop) | 2.4 s | four beats of 0.6 s. Laid 40 degrees forward on its wings, the head up on where it is going, claws out ahead, legs and tail streaming, a wider and quicker beat |
| SwoopLeft / SwoopRight | 2.13 s | `Dive` 0.4, `Impact` 0.667 (the feet), `Claw` 0.75 (one hand's claws into the floor), `Roar` 1.067, `Leap` 1.567, `Chain` 1.933. A hawk's stoop: a beat to gather with the body rising and the wings thrown up and back, a hang at the top, then the wings fold and it tips over head first with arms and legs laid back; short of the floor the feet swing forward, talons out in front, and the wings are thrown wide to brake; feet first into the floor, down into its crouch with the wings crashing either side and the left hand's claws driven in under its shoulder (the right thrown back), the head whipped down and then up into a roar over what it landed on; it coils and leaps back up. SwoopRight has the other hand down |
| Settle | 1.73 s | `Touch` 0.733 (the feet on the slab), `Hand` 1.1, `Hand2` 1.233, `Stone` 1.633. Two braking beats coming down upright, the legs reaching for the slab; the feet take it and it sinks into its crouch with the wings still out; one hand down onto the edge and then the other; the wings fold with a last shuffle, the tail comes down round the corner, a last look round, and the head goes down to where it always was |
| Crumble | 1.67 s | `Break` 0.083, `Down` 1.333 (every piece lies still). A knock, and it comes apart from its far ends in while the knock is still in it: the wings' fans, the tail's end, the jaw, the wings, the forearms, the head, and the trunk last, over the front of the plinth. Each piece falls as stone falls (the ragdoll's gravity, 118) onto the plinth and the floor. The plinth stays: it is the game's to break |
| CrumbleAir | 1.4 s | `Stone` 0.133, `Impact` 0.433, `Down` 0.967. Destroyed while awake: the beat runs on at its own rate and dies in eight frames with the wings still high, it falls as ONE thing turning over a little, and bursts on the floor, every piece let go on the frame before it would be in it |

The four perched poses (`PerchedB`, `C`, `D` beside the rest pose) are in `clips.json` as each bone's move and turn:
the game sets one on a standing statue's bones with no clip playing, and blends from it into whatever plays next and
back out to one (the same, or another) after. They are Models.md 57's `VARIANTS` solved here, so the feet and hands
lie exactly as they do perched (the generator's own leave them 0.12 in the slab).

### What it took

- **A wing is four numbers, and a beat is a bat's.** `put_wing(sweep, tip, arm, hand)` is the generator's own pose
  (the wing's plane swept back and tipped forward, its arm and its fan's first finger at angles in that plane), with
  the plane carried by the Body. Looked up first: the downstroke is the power stroke, with the wing spread and
  reaching forward; the hand's fan trails the arm; the wing starts to FOLD late in the downstroke (a third of the way
  through the beat), is folded most through the upstroke, and is thrown open again just before the top. `flap(phase)`
  is that: the arm on a skewed cosine (42% of the beat going down), the fan a tenth of a beat behind it and folded 42
  degrees through the upstroke, the plane reaching forward and cupping going down, swept back going up. The body's
  rise is the same curve an eighth of a beat late, and each limb's a little later still.
- **A foot that lies flat fixes its whole leg, so the BODY is put where the legs can hold it** (`seat`). The foot is
  the shin's (no ankle bone), so a flat foot means the shin as it rests, which means the knee where it rests, which
  leaves the hip only a circle about the knees' line to be on (0.97 studs round, and it goes BACK as it goes up: this
  statue stands up over its heels). `seat` moves the Body's pivot the least that puts both hips on it for the turn it
  has; the leg is then solved toward its resting knee and lands on it exactly. Off the plinth's manifold (a leap, a
  landing) the same solver runs free and the foot turns with the shin.
- **A hand hooked over an edge may not turn at all** (`Limb.pin`). Solved as an arm (the wrist held, the elbow free),
  the hand yawed 25 degrees as the chest came down and dragged its claws through the slab's face: 0.2 studs, in every
  clip on the plinth. A pinned hand keeps the turn it rests with wherever the shoulder goes; the upper arm aims at
  the elbow that leaves, and what it is too long or short by is taken up where it goes into the shoulder (`measure`
  prints it: pushed in 0.28 at the most, drawn out 0.16). `flat` takes an arm from solved freely to pinned, so a hand
  is set down and taken up without a jump.
- **Perched, the arms are 0.04 studs short of straight**, so a body that comes UP takes its hands off the slab
  (`ride_hands`): up and forward with it, never back (it rises over its heels, and hands that went back would drag
  their claws through the slab). Shatter and Land's fall do; it reads as the chest thrown out.
- **A clip that lands on a floor arrives at speed** (`track`: keys on whole frames, joined by section 35's monotone
  cubic unless a key names an ease; "in2" into a key arrives at its fastest, "out3" leaves at it). The dive is one
  "in2" from the hang at the top to the feet on the floor, and the crouch after it one "out3": joined by the cubic
  the body stopped dead for a frame at `Dive` and floated onto the floor.
- **A limb's end is a point of the resting body or of the world, key by key** (`B(...)`, `W(...)`): the arms and legs
  of the hover are carried by the Body, a planted foot is the world's, and one track runs through both (each key is
  put in the world under this frame's body before the curve is drawn: section 35's `carried`).
- **An arm taken past its own shoulder whips.** From cocked beside the head to laid back along the body the wrist's
  straight way passes a stud from the shoulder, where the elbow has to swing right round: 3 studs a frame for two
  frames. A key out to the side between the two took it round.
- **The statue is not its own mirror image** (its tail curls to one side, its head rests turned 9 degrees), so a pose
  cannot be mirrored bone by bone as the skeleton's are: the tail came off its joint. `mirrored` mirrors the STATE and
  solves it again; and since HOVER is not symmetric either, SwoopRight eases the mirror in after the start and out
  before the end.
- **A statue breaks; it does not die** (section 38's rule, shorter): nothing acts, the knock is still in it as the
  first pieces go, and everything is down in 0.6 s. `fall_apart` is section 37's with the plinth as a box (a point
  that comes at it from a side is pushed out of that side), a rule that a plate stood on its edge is not lying
  (`lies`: what it touches is a line), and the last 36 frames rubbed to rest so the last frame is still. Left on the
  slab, the shins slid off a second after everything else had stopped: they are shoved off it as they let go.
- **Wing skin behind the thighs.** The knees stand wide of the hips, and the skin behind the wing's arm swings
  through them when the wing's plane is square to the body: the plane is tipped forward 6 to 18 degrees through the
  beat and 10 with the wings spread, which holds its hem behind them (0.4 studs deep before, 0.27 at the worst now).

### The wingbeat again, after the player's wings (2026-12-07, baked, uploaded, loaded in a Lobby playtest, not judged by the user)

The user, once the player's worn wings were reworked (section 46, round 5): "After you studied everything about
wings, make the gargoyle statue animations better, the flight, the wings slapping, everything you can make better",
with the effects and sounds moved to where they belong. Every clip that flies reads one `flap(phase)`, so the beat
was rewritten once and seven clips changed (Hover, Fly, Wake, both Swoops, Settle, CrumbleAir, which starts on HOVER).

- **What was wrong, seen from the SIDE**: the wing stayed a thin upright line through the whole beat. Its arm and
  fan turn in the wing's own plane, and the plane only swung 20 degrees (sweep 2 to 22) on the beat's speed: an
  upright body flapping in its own plane is two flags waved (the web's name for it, section 46). And the arm was a
  skewed cosine, the fan the same curve 0.09 of a beat late, both wings one phase, every beat the same, two to a loop.
- **A joint a curve** (`beat_curve`: the player's `curveOf`, monotone, in numpy; `ARM_CURVE`, `FAN_CURVE`,
  `SWEEP_CURVE`, `TIP_CURVE`): the arm hangs at the top, comes down (the foot at 0.45 of the beat, as the player's),
  settles and goes up; the fan is its own angle OFF the arm's, pressed up 4 degrees on the way down (its tips trail),
  whipped 24 down past the arm as the arm stops, folded 52 as the arm rises and flicked out across the top after
  the arm is there; **the plane sweeps 35 back at the top to 5 forward a tenth of a beat after the foot** (a wing
  tip's path is a loop, and from the side the wing is seen broad, high and back, then edge on, then broad again);
  the plane tips forward 20 as the wing comes down (cupping) and 5 going up.
- **`stroke(phase)` is the arm's curve**, so everything that rides the beat late (the body 0.12 of a beat, the chest,
  head, arms, legs, tail each later) took the new shape with no other change.
- **Four beats a loop, no two the same size** (`beat_size`: 9% and 5% on two slow waves over the loop; the body's
  ride is scaled with it), and **the right wing 0.018 of a beat behind the left**. The waves are 0 at phase 0 and at
  every second beat but their SLOPES are not, so a clip that ends on the hover (Wake, a Swoop) runs the loop's LAST
  two beats (its phase from -2 to 0): run as its first two, its last frame was 0.054 studs off HOVER.
- **A leap's and a braking beat's sweep is 0.7 of the hover's** (`LEAP_REACH`): the arms are laid back or out then,
  and a wing swept past the shoulders went 0.32 into the upper arm. As measured now: Wake 0.22 (upper arm in the wing's
  elbow for a few frames of the leap), the hover's thigh in the wing's skin 0.22, the swoop's and settle's worst
  unchanged; every seam 0.0000; Hover's fastest point 1.17 studs a frame (was 1.04), Fly's 1.74 (1.53).
- **`garg_clips.py beats`** reads each flying clip's wingbeats off its own states (the left wing's arm, a frame at a
  time): `flaps`, where a downstroke is fastest, and `gusts`, where it ends; only strokes at least 0.6 as fast as the
  hover's count. Both go into clips.json and `GargoyleCore.FLAPS` / `GUSTS` (the leap's and the landing's own strokes
  left out by hand: they have cues of their own). **A flying clip changed is those two tables changed.**
- In the game: `statueFx.stepFlaps` plays `StatueFlap` FLAP_LEAD before each flap, as before, and now draws the
  downwash on each gust (three puffs of the floor's dust thrown out under the statue, `wingsFx.Downwash`, and a burst
  of grit off its wings): VFX.md 76. Lengths, `CrumbleAirDown` (1.0) and `HOVER_BODY` (10.18, -0.62) follow clips.json.
- Seen: numpy stills of Hover, Fly and the Wake's leap from three cameras; `preview/clips/compare_Hover.mp4` and
  `compare_Fly.mp4` (round 1 over this); the Awakening filmed in ror on the game's own statueFx
  (`Assets/effects/gargoyle/preview/compare_awaken_close.mp4`, 0 script errors); in a Lobby playtest the seven new
  uploads loaded on the statue's rig at their lengths (3.0, 2.4, 2.3, 2.133, 2.133, 1.733, 1.4 s), 0 errors. Not
  seen: an Awakening cast in the engine.

### Measured (`measure` prints every one of these)

| | fastest point, studs a frame | biggest change of speed in a frame | what it stands on |
| --- | --- | --- | --- |
| Hover / Fly | 1.0 / 1.5 (a wing's fan) | 0.12 / 0.23 | seams at 0.0000 |
| Wake | 3.1 (the leap's first downstroke) | 0.95 | starts on PERCHED, ends on HOVER, 0.0000 each |
| SwoopLeft | 3.8 (a wing, leaping back up); the body 60 studs a second onto the floor | 2.1 on the frame after the feet land | HOVER to HOVER; the talons 0.28 under the floor for two frames as it pushes off, the planted claws 0.30 by intent |
| Settle | 2.1 | 0.61 | HOVER to PERCHED |
| Land | 2.1 (a wing's fan, 5 frames after the floor) | 1.18 | ends on PERCHED |
| Hit | 0.36 | 0.26 | PERCHED to PERCHED |
| Shatter | 1.9 | 0.59 | PERCHED to PERCHED |
| Crumble | 17 pieces let go over frames 5 to 21, the last asleep on 80 of 100 | | the forearms stay on the slab, the rest is on the floor within 11 studs |
| CrumbleAir | all 17 on frame 26, the last asleep on 58 of 84 | | nothing moves in the last six frames |

Pieces of different bones through each other, deeper than as modelled (the list `measure` prints, every second
frame): nothing over 0.15 in the Hits; elsewhere a shoulder's spike 0.22 in its own wing's arm at the top of every
upstroke, wing skin 0.2 to 0.35 in a thigh for a few frames a clip, a forearm 0.32 in its wing's arm as the swoop's
right arm is thrown back, the chest 0.17 onto the forearms as Shatter gathers. Blender's deformed mesh is 0.000003
studs from the numpy skin on every clip; every FBX read back 0.00001 studs from the copy, the rig 18 bones all with
skin, every vertex whole on one, 9.1 x 7.5 x 11.65 studs.

### Seeing it

- `garg_clips.py sheet` and `stills(name, frames, path)` (chosen frames at 400 px, a camera a column) for poses, in
  seconds; in a clip about the air the plinth is drawn 13 studs behind and a swoop is drawn with its travel.
- `render.py` for the films, from a copy (about 30 s a two-second clip for the three cameras): `preview/clips/`
  holds `<Clip>.mp4`, `<Clip>_slow.mp4` and `<Clip>_sheet.png` for all thirteen.

### Checked, and not

- Checked: every number above; Blender against the numpy skin; the FBX files read back; frames of the Blender films
  and numpy stills of each clip looked at from the three cameras.
- Not checked: anything in the engine; the clips blended into each other as the game will blend them; a statue far
  from the camera moved with no clip (PlanAbilities.md: only the nearest awake statues play clips).
- **To ask the user when they see it**: whether the statue should keep both hands on the plinth through Shatter (they
  come up 0.7 studs with the chest); whether a swoop should end back in the hover every time (2.1 s a swoop, about
  three in an Awakening) or chain from the landing; whether the trunk and forearms left lying on and against the
  plinth after Crumble are right for what the game does to the plinth next; the head lying face down after
  CrumbleAir; the 0.2 to 0.35 of wing skin in the thighs.

### In the game (2026-12-06)

Re-baked and exported from the current blend, then **uploaded** (`../upload.py --go`: the rig as Model 100766009163006,
the thirteen clips, the two maps; every id in `../fbx/ids.json` and `GargoyleCore.CLIPS`), built into
`Assets/models/Abilities/gargoyle_models.rbxm` by `../build_model.luau` (one skinned MeshPart `Statue`, 18 unturned
bones, its maps on a SurfaceAppearance with an amber glow of 1, an Animator) and mapped to
`ReplicatedStorage.Models.Gargoyle` in all three places. **Rojo's live sync left its MeshPart blank** (a box with the
whole map on it, as Models.md section 22 found for the equipment): `../put_model.py lobby game afk` deserializes the
built file into each Studio and saves it (checked in a Lobby playtest: 0 blank MeshParts under
`ReplicatedStorage.Models`, the statue and its cards drawn). Played by `src/Global/Client/Utils/statueFx.luau`:

- **The perched poses are laid on the bones' rest frames** (`Bone.CFrame = rest * the pose`, from `GargoyleCore.POSES`:
  clips.json's moves and turns, the bones unturned so the rig's axes are the game's), never on their Transform, so every
  clip plays on top of the pose. It eases in while the Land clip still shakes the statue (0.05 to 0.8 s after the
  floor), out through Wake's first beats and back in from Settle's second hand. First it was eased in on the Transform
  after the Land clip had stopped, every joint on one smoothstep at once: the user, "they go into the position in such
  a robotic movement". Measured in a Lobby playtest after: no joint of the head turns past 0.02 degrees a frame once
  the clip is over, and the poses stand (head rest turns 0, -0.40, -0.13 rad on four statues).
- **Its cards draw it posed** (`AbilityPicture`, `GargoyleCore.CARDS`: Shatter's frame 36 thrown open, with slate shards
  and amber chips added round it; Hover's first frame, its plinth sent out of the picture and an unseen box where its
  wings reach, which the framing measures). A ViewportFrame draws a skinned mesh posed by its bones' CFrames with no
  Animator (seen in a Lobby playtest).
- **A one-shot is cut a frame and a half before its end** and eased into the perched pose (Land, Hit, Shatter,
  Settle); a clip is started through `inertialBlend` from what is on screen (0.15 s on the plinth, 0.25 s in the air);
  Wake and a swoop are left for Hover the same way. Crumble's last frame is held (speed 0) until the model sinks.
- **Land is played at speed 0 as the statue falls** and let go 0.1 s before the floor, so its Impact is the floor
  (measured: TimePosition 0.09 on the frame it lands).
- **The air place is laid on the Body bone's CFrame**: `CFrame.new(the air point in the plinth's space) *
  CFrame.Angles(0, its facing - the plinth's, 0) * CFrame.new(BODY_REST)`, the clip's Transform on top; the facing
  eases to where it goes (7 a second). Fly lerps the place with a smoothstep, a swoop by `GargoyleCore.SwoopTravel`
  (clips.json's travel), Settle brings it back over the plinth by its Touch.
- **The flight is sprung, never lerped** (the user, 2026-12-06: "it feels robotic"; legs that each eased from rest to
  rest stopped dead between a flight and its swoop): the air place follows where it is wanted on a critically damped
  spring (`statueFx` FOLLOW 4.2), a flight's goal moving along it at an even pace, so it eases off, runs on into the next
  move and never stops; a hover drifts 1.3 studs on two slow sines; the facing is a spring too (TURN 5), the body banks
  into its turns and its sideways drift and leans into its speed (at most 0.42 rad, about where it hovers, upright on and
  near the floor); a swoop's dive alone is exact (from wherever the dive starts, on the clip's travel), so the feet meet
  the floor where and when the blow is dealt; every flight and swoop starts from where this client draws it, never from
  the server's word on where it was.
- **A one-shot is cut 0.1 s before its end** (it was a frame and a half): a long frame let Crumble run out, and a
  stopped clip gives the body back whole, so the broken statue stood up again before it sank (the user saw it). Crumble
  is held paused on its last frame from there.
- Beats are timed on the client's own clock from the moment it hears, in game seconds: the server's blow and the
  client's landing both arrive a one-way trip late, so they meet.

- **Round 6's wings (2026-12-07, Models.md 57)**: the rig's pivots and rest frames did not move, so the eleven
  clips that are bone turns alone kept their uploads; Crumble and CrumbleAir, which `fall_apart` simulates on the
  pieces' own shapes, were baked and uploaded again (`GargoyleCore.CLIPS`; CrumbleAir's `Down` is 0.95 now).

### What is left

- The user's word on the motion in the game (nothing has been looked at in the engine: the MCP's capture draws a
  black world during a playtest).
- The bench of the limit (PlanAbilities.md, Gargoyle: 8 a player) with 32 awake beside a crowd, and the worn mark.


## 45. The leaderboards' champions (`LeaderboardController/Pose`, 2026-12-06, filmed in ror, played in the Lobby)

Asked for: "a cool animation" for each board's #1 statue. No uploaded clip: a keyed loop a board in code, in the
aircraft squad's 33-channel key (the torso's place and turn on the root, the head's turn, each limb slid and turned
on its joint), eased between keys with Catmull-Rom and written to the statue's joints (the server's model, its root
anchored and its limbs on their joints; Transform is not replicated, so each client poses it). Offsets are laid out at
an avatar's size and grown by the statue's (the root's `Size.Y / 2`).
- **The statue is the player's real R15 avatar** (2026-12-06, the user: their own model with its layered clothing,
  never an R6 variant). Its joints are `AnimationConstraint`s (the place's avatar joints; `IsA("Motor6D")` is false
  for them, and C0 reads Attachment0), and the server takes its Animator away so nothing writes over the clients'
  Transform. The keys are still the R6 body's: each is a turn about the joint in its parent's axes (Root, Neck, the
  shoulders and hips, written through the joint's C0 turn), and the waist, elbows, wrists, knees and ankles stay
  straight, so each R15 limb moves as the R6 limb it stands for.

- MOST KILLS, 7.2 s: fists on its hips, a wind-up low and twisted, a fist punched at the sky and held shaking, lowered.
- HIGHEST WAVE, 8 s: a hand on its hip, a look out, the other arm pointed ahead and swept across, lowered.
- Each names the moment its blow peaks (`Cue`), where the aura throws its flare and its sound plays; a statue landing
  starts its loop a second before it, so the first thing it does is the blow. It hovers half a stud over the plinth,
  bobbing.
- An arm overhead goes up its own column (X, a little Z out), never by way of its side over the head.
- #1 ON BOTH, 9 s (2026-12-06, after the user's picture of a "nonchalant aura pose"): leaning back with the chest
  turned a little off its facing, chin up, the arms hanging forward and out; a weight shift, a look aside past whoever
  watches, then chin up, chest out and arms flung open and back as its aura bursts (Cue 3.6 s), let go, a shrug.
- **ror does not play an `AnimationConstraint`'s Transform**: the statue filmed as served stood stock still while the
  game posed it. The film turns its joints into Motor6Ds of the same frames first (`Assets/ui/leaderboards/film/
  motors.luau`); the pose code takes either.

## 46. A body that flies on stone wings, in code (the Gargoyle, 2026-12-07, five rounds the same day, played in a Lobby playtest by probe)

Every Gargoyle showing its wings (`TClass.Marks` "GargoyleWings", Models.md 62) flies on them instead of walking, a
stud off the floor as the Lich glides and the Witch hovers (the user's: "the height of the flight should be mostly
like the lich and witch flight"). Drawn only: the body walks, jumps and is hit as any other.

- **One clock, two readers.** `BodyPoseController/Wingbeat` is the beat, run inside a winged `Glide`
  (`BodyPoseController.Glide(model, true, true)`, switched on by `Passives/StoneHeart`'s client for every Gargoyle with
  its marks shown, steps hushed): its Phase (beats; a stroke's top at whole numbers, its foot at DOWN 0.45), its rate
  (1.2 a second hovering, 1.5 at full speed, 1.9 in the air: a little under the statue's clips, `GargoyleCore.FLAPS`, for a far greater arc) and
  the stroke's size (0.85 hovering to 1.12 in the air; a hop, a push off, a stop and a landing each kick it up to 0.45
  more). The body bobs on it (each downstroke hauls it up 0.22 studs at a stroke of 1, highest a tenth of a beat after
  the stroke's foot, as a measured bird's body peaks once its wings have started up; a flare lifts it and leans it
  back), the start of each downstroke nods the chest and swings the hanging legs, and its feet float 1.4 over the
  floor. `EquipmentWearController` reads it (`BodyPoseController.WingbeatOf`) for the worn wings.
- **Round 5: smooth, alive and never the same beat twice** (the user: "a little robotic and is noted really easily
  when the loop is because of how robotic it is ... the sounds and effects don't happen when the swing goes down,
  happens when the swing goes up"; reference `~/Downloads/prowler-dragon-variant-rig.zip`, "the most worked on"). What
  was robotic, measured: one table of seven whole poses on evenly spread times (every joint reached every key on the
  same frame, at near constant speed), the hand only 0.06 of a beat behind the arm, a fan that shut to a third and
  popped open over the top (an umbrella), two wings exact mirrors in step, and every beat the same. And the cues:
  Flap was told 0.1 s BEFORE the top of the stroke, and the springs draw the wings 0.05 s behind the beat, so the
  sound peaked and the dust blew while the wings were still rising. What it is now:
  - **Each joint has its own curve round the beat** (`Wings`' OPEN, SWEEP, FOLD and FAN: a beat's share, then a value),
    drawn through its keys with a slope of 0 where it turns and the harmonic mean of its neighbours' elsewhere
    (monotone: a curve through its neighbours' slopes swung out past a flat, and past the joint's limits). The arm
    hangs 0.04 of a beat at the top, comes down in 0.41 and settles at the foot; the sweep is latest forward a tenth
    of a beat AFTER the foot (a claw's path is a loop, not a line gone down and up); the hand is pressed flat by the
    air on the way down, whips forward round the body's side as the arm stops, trails folded as the arm rises and
    flicks out flat across the top; the fan is pressed 3% past open on the way down, drawn to 0.58 of open on the way
    up (never shut) and snaps out as the stroke starts, each finger 0.012 of a beat later than the one inside it and
    on a softer spring (18 to 26 rad/s, the leading one softest), so the wave runs out to the tip.
  - **From the dragon, frame by frame** (`tools/reference/render_motion.py --follow`, and its wing chain measured in
    the body's frame: the elbow, wrist and tip as lateral, forward and up, each bone's bend): its arm takes 8 frames
    down and 8 up with 3 at the top, where the arm holds while the tips go on rising (the tip arrives a fifth of a
    beat after the arm); at the bottom the tips wrap on under the body for 2-3 frames after the arm has stopped; the
    wing stays spread and arched on the way up, the elbow leading and the hand drooping, and is straight on the way
    down. The demon wings' clip is several clips end to end (a 375-frame take: wind-ups and snaps), no cycle.
  - **From the web** (sources below): big wings take about as long down as up (59-64% down measured on owls and an
    osprey; "down fast, up slow" is the classic mistake), so DOWN went 0.42 to 0.45 and not shorter; spacing is widest
    mid-stroke with a near-pause at the top while the outer wing straightens; the fold is deepest at the end of the
    downstroke and early in the upstroke; the body peaks after the wings have started up; effort shows in a stroke's
    SIZE far more than its tempo; nothing starts or arrives together, and left is never in step with right.
  - **No beat is the last one**: the Wingbeat's rate wanders 3% and its size 9% on two slow waves each, the two wings
    are 0.008 of a beat either side of the beat and 4% apart in size, each wandering, and how far the fan is drawn in
    and the sweep wander too (`Wings`' Tune: SIDE_LAG, SIDE_SIZE, FAN_WANDER, SWEEP_WANDER). Slow waves, never a
    random number a beat: a value that steps at the top of a stroke pops.
  - **The cues are on the way down** (`Wingbeat`): Flap is told so a sound that peaks 0.1 s in (FLAP_LEAD: every wing
    take is cut so) is loudest as the DRAWN wings are fastest (FAST 0.24 of a beat in, plus the springs' 0.05 s);
    Gust, the floor's dust and the wings' grit, as the DRAWN stroke ends (the air reaches the floor as the wings do,
    and spreads while they rise): read off a stand-in for the arm inside the Wingbeat (0 at the top, 1 at the foot,
    on the arm's own spring), told as it passes 0.9 of its way down, because a stroke a kick restarts, a bigger one
    and a faster beat are each drawn later by another amount (told off the beat alone, a push off's dust came with the
    leading finger still 4 studs up); the chest's nod and the legs' swing as the stroke begins (the beat's `Stroke`,
    no cue). A beat's cues are dropped while a cast holds the wings (`Wings.IsHeld`: Shatter's clench and throw,
    Awakening's roar): nothing is seen to beat. A hop's or a push's hard stroke is told as **Surge** in its Flap's place (at once if its
    Flap is already told and the wings are still coming down), and its bigger ring of dust waits for that stroke's
    Gust: played at the hop itself, the sound and the ring came before the stroke they belong to, and a push's
    two-beat sound over one stroke. Read back in a Lobby playtest with real keys (a client probe on `GlideCued`
    with the leading finger's height each frame): hovering, every Flap with the finger at its top (4.4 to 5.0 over
    the root, moving 0 to 3 studs a second), 0 errors through flights, stops and jumps; and on the film's own angles:
    every Flap's and Surge's sound peaks with the arm 30 to 40 degrees open of its 68 (mid-stroke, at 184 to 310
    degrees a second, its fastest) and every Gust with it 46 to 63 open (the foot). The last change (Gust at 0.9 of
    the stand-in, the casts' hold) was filmed, not played.
  - Checked: every pose a 19 s film drew (both wings, the angles as drawn: `Wings.Angles` gives those now, not the
    springs' own; read off the springs, the same film "found" a claw 0.5 into a leg that the limits never draw)
    through `wings_flight_check.py film <the film's record/events.json>`, and every cue against the drawn arm with
    `Assets/effects/gargoyle/flight_cues.py`: nothing in the body, the arms hung or held out, the legs
    or the other wing, the lowest claw 0.64 over the floor, the skin's join at most 1.60 studs (an unfolded wing's
    1.56 to 1.60). Sources: [Brendan Body's flight tutorial](http://www.brendanbody.co.uk/flight_tutorial/) (frame
    counts off footage), Whitaker and Halas, Timing for Animation, [bat wing kinematics](https://journals.biologists.com/jeb/article/209/19/3887/16372),
    [a trailing chain as a damped spring](https://blog.littlepolygon.com/posts/trail/),
    [the 12 principles in games](https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games).
- **The wings never stop beating** (round 2, the user: "they stop when I get a gun, when I jump, when I change
  directions"). Round 1 held them out to glide through one beat after every third at full speed, held them out on a
  jump's fall, and drew a stop's and a landing's flare as a still pose: each read as the wings stopping (a turn back
  passes through a stop). Now a fall beats fastest, a stop or a landing is one hard stroke with the flare laid only
  part of the way over it (`FLARE_SHARE` 0.55), and nothing holds. Measured in a Lobby playtest with real keys, a gun
  in hand: walking back and forth, strafing, a jump on the spot and a running jump, no quarter second under 104
  degrees a second at the shoulder (135 standing, up to 260 jumping).
- **A flap comes forward round the body and folds, as an upright bat's and a dragon's do** (round 4, the user: "the
  motion is mostly vertical but in the dragon shot the wings go like forward the body or really bend ... to make it
  LOOK realistic they should go more like the dragon one even if the character body is vertical", with a bat,
  `~/Downloads/bat.zip`, and demon wings, `~/Downloads/low-poly-demon-wings-animated.zip`, "maybe too exaggerated and go
  too forward the body"; and two screenshots of the skin open, the floor through it). Round 3 swung the spread wing
  up and down through 78 degrees and bent the hand out of its plane about the wing's own side-to-side axis. Filmed
  frame by frame from above in Blender, the bat hovering upright sweeps its wings from straight out to the sides
  forward and down until its hands nearly meet in front of its chest, and the demon wings go from a V behind to
  forward round the sides. What this rig can do:
  - **The sweep forward is held by the player's arm, the fold forward is not.** The wing's root sits on the shoulder
    blade by the spine: swept forward past about 10 degrees with the wing half open its upper arm meets the shoulder of
    an arm half raised for a gun, and 16 is clear only once it is open past 50 (measured on a grid, the arms hung, at
    45 and held out level). So the forward reach is the hand's: **the hand folds forward on its crease**, the line out
    of the wrist where the last finger's skin meets the arm's own (make_wings.py WEB_AT, 147 degrees round from the
    forearm), as a bat's wing folds. A turn about a line in that join cannot open it (the skin's two edges moved 0.06
    studs apart at a 60 degree fold); round 3's bend about another axis lifted the hand's skin off the arm's, the first
    screenshot. Folded back it goes into the arm, so it folds forward only, to 60, eased off by 12 when the arm is low
    and the last finger wide (that claw then meets the leg).
  - **The last finger never opens past 58** (its JOINT_LIMITS said 62.5): further, its skin stops short of the arm's own
    and the floor shows through (the second screenshot, round 3's "hand hanging" fold, which opened it to 61.5).
  - The stroke (round 4's seven whole poses; round 5 keeps its shapes and ends on a curve a joint, above): a high V
    over the head swept 22 back; on its way down; out wide with the hand starting to fold; the foot, the arm down past
    level, swept 14 forward, the hand folded 55 forward round the body's side; the recovery, still folded as the arm
    starts up; rising with the fan drawn in; unfolding over the top.
    Measured in a Lobby playtest: the leading claw goes from 4 studs behind the body's middle to 1.4 ahead of it each
    beat, and from 2.5 to 9.4 studs over the floor; nothing in the body, a gun's arms or the legs
    (`Assets/models/Equipment/blocky/wings_flight_check.py`), the skin whole up close (`preview_flight.sh close`).
  - Round 3, kept: the whole spread wing swings up and down at the shoulder (the dragon's high V to past level), the
    hover at 1.4 studs, the hand 0.06 of a beat behind the arm.
- **What round 5's way of working added** (keep it for the next creature that beats, steps or swings on a clock):
  measure the reference as NUMBERS before looking (`tools/reference/measure_bones.py`: a frame a line, each bone of
  the limb's elevation and where its tip is from the body: where the arm stops and the tip does are then two frame
  numbers); plot
  our own joints against time with the cues drawn on (`PROBE_EVERY=0.016`: a curve that kinks, two joints that peak
  together and a cue on the wrong slope are each seen at once, where a contact sheet shows none of them); keep the
  old film (`preview/flight/before/`) and lay it beside the new one before showing either; and after tidying the
  code, film again and diff the cue list (it came out identical: the proof a refactor moved nothing).
- **How to study a reference animation** (the method of rounds 3 and 4): `tools/reference/render_motion.py` renders
  a downloaded `.blend`, `.fbx` or `.glb` (Blender with `-Y`: a downloaded file's scripts never run) frame by frame
  from behind, the front, both sides and above, with a contact sheet a view. Look for the beat's length first (the
  bat's is 9 frames: sampling every 4 skipped across beats), then read each view through one beat. **The view from
  above shows a sweep forward that every other view hides**: round 3 copied the dragon from behind and the side and
  missed that its wings come forward round its body. Then measure what our rig can do of it before keying
  (`wings_flight_check.py`), and film ours from the same sides to compare (`preview_flight.sh`).
- Round 2's notes, still true: never only wings up and wings down but several shapes on smooth arcs; the fingers
  trail the arm; a bat folds from late in the downstroke and flexes its wrist on the upstroke. Sources:
  [Animation Mentor, birds in flight](https://www.animationmentor.com/blog/tutorial-how-to-animate-birds-in-flight/),
  [bat upstroke wing clapping](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11837331/),
  [wing twist and folding](https://arxiv.org/html/2408.15577v1).
- Scaled about a middle pose by the stroke's size, swept back and let down with speed, the inner wing drawn in on a
  turn. No flight under them (a body not yet flying), they lie mantled and breathe.
- **Each joint on a spring** (the arm 30 rad/s at 0.8, the hand's fold 22 and the fingers 18 to 26 at 0.55: the fan
  trails the arm and overshoots a little at each end of a stroke), stepped at most 1/120 s at a time (explicit Euler at 1/20 with 30 rad/s blows
  up), each angle eased into make_wings.py's JOINT_LIMITS (the sweep back only 6 mantled, the whole 30 from 40 open),
  and each finger held within 25.5 degrees more open than the one behind it, so a blade never leaves the next slat.
  The kicked stroke's extremes, the glide swept fully back, the flare and Shatter's tuck were run through
  make_wings.py's `trouble` before shipping: nothing in the body, the other wing or the floor at the hover's height
  (the kicked foot touches an arm swung 35 degrees by 0.1, a walk's swing a flyer never has).
- **What the class does moves them** (`EquipmentWearController.WingsCue`): Stone Ward's call is one hard stroke,
  Shatter clamps them in until its fire beat (0.48 s) and throws them wide, Awakening throws them up wide over its
  roar; a blow taken clamps them (`Flinch`), a kill flicks the fan open (`Lash`), the equipment tricks' jolts map onto
  those.
- **The classes screen's avatar flies too**: the stage adopts the copy, glides it winged and hands its marks to
  `EquipmentWearController.Stage`, which steps them while the copy lives; drawing the wings off (SHOW / HIDE) takes
  a fresh copy that walks, as the broom does.
- Film: `Assets/effects/gargoyle/preview_flight.sh` (`match`, `side`, `back`, `front`, `armed`, and `follow` /
  `follow_side`, the camera carried with the body as a player's is: filmed once to learn where the body goes, then on
  that track, `flight_track.py`; PROBE=1 prints the beat and both wings' angles as drawn, PROBE_EVERY=0.016 every
  frame; `preview/flight/before/` and `compare_*.mp4` are round 4 beside round 5) runs the real Glide, Wingbeat, Joints, Wings and wingsFx on a stand-in wearing the
  uploaded meshes, through hovering, a flight ahead and back with stops, a jump, a turn, the three casts, a blow and
  kills.

## 47. A launcher whose shark leaves and the next comes up biting, in code (the Shark Launcher, 2026-12-07, filmed in ror, fired in a Lobby playtest by probe)

`Client/Utils/sharkAction`: the launcher's `Ram`, `Shark`, `SharkJaw` and `SharkTail` (Models.md section 66) posed from
each shot (WeaponController's `Fire`, own and others', with the server's shot count) and alive while held
(BodyPoseController's `Hold`, every frame, beside gunSpin's). Every number is its `Tune`; the cycle is done by 0.6 s,
the next shark up by SharkCore's `RELOAD` (0.42 s, inside the launcher's 0.5 s between shots).

- **The ram is a heavy plate**: out in 0.06 s, held 0.05 s, home over 0.2 s eased, knocking 6% past its seat. The shark
  rides its punch to SharkCore's `RELEASE` and is gone (sharkFx flies its copy from where the piece is:
  `sharkAction.Shark(tool)`).
- **The next shark comes up out of the water nose first**: from five eighths of the ram's travel under its rest (so it
  grows with the drawn launcher) and tipped 16 degrees up, over the last 0.2 s of `RELOAD`, bobbing past its rest and settling
  over 0.18 s. Its jaw is thrown open to nearly twice its gape and SNAPPED shut at 70% of the rise: the shark comes up
  biting. `sharkAction.OnRise` is called as it starts up (the splash and its sound).
- **At rest it is alive**: the tail wags 85% of its Peak either way every 1.05 s with a second wave on top (it never
  repeats), the jaw works between 12% and 40% shut every 2.3 s, the body breathes 1.5% of the ram's travel. The rest's
  own life is let through again over the settle, never cut in. Past 70 studs from the camera (times the graphics
  scale) a launcher between shots is put at rest once and left still: only its shots move it.
- **The jaw and the tail ride the shark**: each is its own mesh on its own Weld, placed after the shark's own move each
  time (`place`'s `by`), so first person's copy reads the composed shift for each (`sharkAction.Shift`).
- **The windows** (`Charge1` to `Charge5`): one more lit a shot toward the giant (`SharkCore.Charge`: the share of the
  way, so a Charge passive still fills all five, worked out on the shot); with the giant due all five breathe three
  times a second between 0.08 and 0.5 Transparency (never through 0, which rebuilds what draws them), a step under 0.06
  left unwritten; as it goes they flare and go out over 0.4 s. First person's copy takes each window's Transparency from the held one's
  (ViewmodelController's `Cells`).
- **The giant is black in the channel** (Models.md section 66): from the shark that comes up after the shot that leaves
  the giant next (`SharkCore.Charge`'s second value) until the giant leaves; the one riding the ram out of a shot is
  the last shot's colour. Each shark piece's black twin (`<Piece>Black`) is shown in its place: the pose is written on
  whichever set is shown (the twins lie where the blue pieces do, so one C0 places either), and on a change of colour
  the shown set's Welds are all written again that frame. Each set's Transparency is written when it changes (both on
  the first step); first person's copy takes each twin's fade from `Shift`, the twin's name mapped to its blue piece's
  shift.
- **A launcher grown in the hands** (a body scaled with its tools in it, Frenzy's: Model:ScaleTo grows every Weld from
  wherever its piece is): `Hold` reads the Handle's size each frame, and when it has changed every piece and twin is put
  back at its rest grown as much and measured again. A tool seen before its model arrives (its Welds with no body yet)
  is asked again next frame, never written off.
- Written only when they change: a Weld's C0 when its shift moves, the shark's Transparency once a shot each way (gone,
  back), never faded.
- Filmed: `Assets/models/GunSources/SharkLauncher/preview_action.sh` (`stills`, `cells`, `action`). Played in the
  Lobby's range by a probe holding the trigger through the player's own path (`WeaponController.IsTouchTriggerDown`):
  the ram out 1.08 studs (its 0.8 grown to the 8.4-stud launcher), the shark gone and up again every shot, the jaw
  snapping to 24 degrees, the windows lit 1 to 4, all five breathing before the 6th and flaring out after it, no error.
  Again with the black twins (eight shots): blue up after shots 1 to 4, black up after the 5th, blue again after the
  giant (the 6th), never both at once, no error.

### On a shop card (`ShopController/Stage/Shark`, 2026-12-08)

The card's launcher fires the game's own flight in a ViewportFrame. First built 9 studs long (to dive on the card) at
a fifth of real time, blended off the launcher over 2.5 studs: the curve rose and fell inside a few studs, so the shark
came out and swung nose down "in a snap" (the user). What the user asked and what fixed it:

- **The gun's length and the gun's easing**: a 16-stud run (its arc gentle: out level, slowing, one curve down), the
  blend over sharkFx's 7 studs, and its nose never turned faster than sharkFx's `TURN_RATE` on the flight's own clock.
- **One steady clock, and the body never eased into place** (round 4, "the shark goes slow and then fast"): a clock
  ramped quick out, slow over the top and quick through the card's side read as exactly that, and so did sharkFx's
  blend of the body's PLACE off the launcher's shark (eased over 7 studs, 0.06 s in a match, a second on a slowed
  card: logged frame by frame, the middle moved 2, 4, 6, 10 px while the nose moved 30). Now the flight runs at 0.22 of
  real time the whole way, its only change of speed the gun's own push running out, and only its turn and size are
  eased off the launcher: the middle moves 23 to 30 px a frame from the muzzle to the card's side.
- **The lens stays on the gun, the shark flies the gun's line** (round 3): a lens chasing the shark on a spring read as
  lag ("two things are moving"), and a flight turned toward the viewer off the launcher's line read as "the gun points
  to a direction but the shark goes to another". It now leaves along the launcher's own way, bends a little down and
  rams through the card's right side, its splash thrown back off that side.
- **Judge a stepped clock at the game's frame rate**: the stage caps a frame's step at 0.1 s, so a 5 fps check film
  ran it at half speed and read twice as slow as it plays (the playtest's dive came 0.76 s after the shot). Read timing
  off a 30 fps film or a playtest.

## 48. A rock held up by an earth-bender's hand, in code (the Boulder, 2026-12-07, filmed in ror, thrown in a Lobby playtest by probe)

`Client/Utils/boulderMotion`, played by `BoulderController` (after the Animator, the right arm reaching for the palm
through the Grip, as the Fireball's: section 22) and filmed by `Assets/effects/boulder/preview.sh`. The user, round 2:
"It should be floating above / forward the hand, not held with the hand, it is constructed with like psychic powers
just like an earth bender, that's why it has little debris underneath."

- **The rock is never in the hand.** The open hand is raised ahead at the chest's height, palm up and tipped toward the
  rock; the rock floats over it and ahead (`GAP` 1.05 studs clear over the palm under its own half height, `AHEAD`
  0.55 plus 0.55 of its half width ahead, a little further right), its debris hanging in the gap. A bigger rock is
  held further out and up, clear of the head.
- **It rides a spring of its own off the hand** (rate 10, damping 0.78; the hand's is 30): it lags every move of the
  hand, bobs 0.18 studs at half a beat a second, rocks a little and leans into its own motion (`RockTurn`), so it reads
  as a weight held at a distance, never as a thing welded to the palm.
- **The throw is a draw back and a push** (keys at 0.12 s, the release `BoulderCore.RELEASE` 0.24, 0.42, back by
  0.85): the hand pulls toward the shoulder turning its palm to the rock, the rock pulled in over it and up (its own key,
  `Rock`, added to its rest); then the arm pushes straight out down the aim, palm forward, and the rock leaves where its
  spring has it. The first take was a heave over the shoulder with the rock on the palm: "not held with the hand".
- First person draws the rock where the view draws its place in torso space (`FirstPerson(Rock)`), 0.85 of its size
  and low on the right (round 5), off first person's Handle, so it sways with the viewmodel.

## 49. A plant that sprouts, spits and bites, on 7 bones, its clips as functions of a pose's numbers (the Mandrake's Spitter Pod and Big Bite, 2026-12-08, uploaded, filmed in ror, cast in an AFK and a Game playtest by probe, not judged by the user)

The rig and every clip of the Spitter Pod (PlanAbilities.md, "Mandrake"; the model is Models.md section 68), and the
level 4 pod drawn 5 times its size as Big Bite's mouth. `Assets/models/Abilities/SpitterPod/anim/`:

| File | What it is |
| --- | --- |
| `pod_clips.py` | every clip as a function of time over a POSE of a few numbers (the stalk's two stretches: lean, slide, lean to the side; the head's pitch, yaw, roll; the jaw; each leaf; the stalk's turn), never bones: `chain` makes the bones' frames from one exactly as `pod.py`'s own does (checked equal at rest), and each bone's pieces move rigidly. `measure`, `sheet`, `film`, `json`, `bake` (in Blender) |
| `build_rig.py` | headless: `../SpitterPod<level>.blend` from `pod.py` (one mesh, 7 unturned bones, every vertex whole on one) |
| `export.py` | the Gargoyle's on this model: a level's rig and its clips to FBX, each read back and compared |
| `build_props.py` | the seed and the two roots as plain meshes to FBX, `props.json` their bounds |

```sh
cd Assets/models/Abilities/SpitterPod/anim
python3 pod_clips.py measure [Clip ...]      # speeds, start and end against their poses, pieces through each other
python3 pod_clips.py sheet Sprout4 Bite      # ../preview/clips/<Clip>.png: ten frames from three cameras
for L in 1 2 3 4; do blender -b --factory-startup --python build_rig.py -- $L; done
for L in 1 2 3 4; do blender -b ../SpitterPod$L.blend --python pod_clips.py -- bake $L; done   # 0.000001 studs apart
for L in 1 2 3 4; do cp ../SpitterPod$L.blend <scratch>/ && blender -b <scratch>/SpitterPod$L.blend --python export.py -- ../fbx $L; done
blender -b --factory-startup --python build_props.py -- ../fbx
cd .. && python3 upload.py --go && (strip, then) lune run Assets/models/Abilities/SpitterPod/build_model.luau
python3 Assets/models/Abilities/SpitterPod/put_model.py lobby game afk
```

### The set

| Clip | Length | Beats | What it is |
| --- | --- | --- | --- |
| Sprout1..4 | 1.05 s | `Snap` 0.7 | the bud quivers, the first stretch shoots up out of the bulb and the second out of it (they SLIDE: studs, so one a level), the head rears nose up with its jaws coming open, lunges and snaps at the air, rings home; the leaves unfurl last, thrown past flat |
| Wither1..4 | 1.2 s | `Folded` 1.1 | a shudder, the stalk sags forward and the head hangs slack-jawed, the leaves drop; still hanging, it folds back down into the bud (the game sinks the bulb after) |
| Idle (loop) | 4 s | | the stalk sways round, the head bobs a beat behind and looks about, the jaws breathe, each leaf stirs on its own; every wave whole in 4 s (the seam 0.022 studs against a frame's 0.015) |
| Spit | 0.42 s | `Fire` 0.12 | one clean thrust (round 2, the user's: the first, three swings through the stalk and a roll, was "wobbly for a spit", and its strike dived nose down at the floor while the thorns went up): drawn back with the jaws parting, a thrust along the shot with the jaws thrown wide and the nose level, a snap shut as it kicks back, home once |
| Erupt | 2.0 s | `Roar` 0.75, `Slam` 1.42 | the ultimate's giant pod (round 2): nose up and shut as the game raises it out of the floor, unfurled rearing back in a roar with the jaws thrown wide and the head swept across what is ahead, then the head slammed down at the floor, the jaws snapping, kicked back up and settled |
| Collapse | 1.4 s | | the giant at the end of its time: a shudder, the stalk sagging forward, the head hanging slack-jawed (the game sinks it) |
| Hurt | 0.4 s | | knocked back, the head thrown up squealing and shaken |
| Bite | 2.4 s | `Open` 0.8, `Snap` 0.88, `Chew1` 1.1, `Chew2` 1.38, `Spit` 1.66 | the giant mouth: nose up, the head tipped back by half the jaw so the jaws open as a V about the upright (round the knot, not a mouth facing the front), thrown wide, snapped shut, bucking with the crunch, two chews with the head rolling, thrown open with the head jerked forward to spit, shut |

Turns only, so one clip plays on every level and on the pod drawn big, but Sprout and Wither (their slides are studs).
Every clip's start and end are 0.0000 from the pose it must meet (the rings laid on a clip are faded out by its end:
`fade`). The Root (the bulb) is the game's, never a clip's: the pod rises out of the floor and sinks back on it.

### What it took

- **The bud's leaves at 56 degrees (pod.py's Bud) were 0.43 studs into the level 4 head**: 24 cups them round it, through
  nothing. The stretches inside the bulb in the bud are inside it, hidden: left.
- **A lower tooth is inside the head whenever the jaw is under its rest (16 degrees)**: hidden there, as pod.py's Shut
  says; the measure asks the lower teeth only with the jaw at its rest or wider, and finds none.
- **The giant jaws first opened as a mouth facing the front** (a pod's head tipped nose up opens its lower jaw forward);
  tipping the head back by half the jaw makes the two jaws close from either side of the upright, which is what a
  mouth out of the floor round a knot is.
- **A mouth 3.2 times the pod stood 5 studs out of the floor beside the knot** (the first film): it is 5 times, its
  hinge stood at the floor so the shut head is about 11 studs high with the knot inside it (BogCore.Bite).

### In the game

`Utils/podFx` plays them (pooled rigs a level, the clips only on the nearest pods, a one-shot through `inertialBlend`;
the stalk's aim on Stalk1's rest frame and the bulb's rise on Root's, so every clip plays on top of both). Until round 3
`Utils/biteFx` played the Bite on the level 4 pod grown 5 times (`Model:ScaleTo` once a copy: its bones grow with it,
checked in Studio 2026-12-08); the mouth is the Giant Pod's head now (section 50). The
films (`Assets/effects/bog/preview_bog.sh`, VFX.md 82) play the same clips baked locally from the same maths
(`make_bog_rig.py`). Not seen in the engine: the MCP's capture draws a playtest's world black.

### Round 3 (2026-12-08, the user's: "I don't like the animations of the spitters, make them again")

Round 2's Spit was one clean thrust after the user called the first "wobbly for a spit"; on the sheet it was a jaw
flapping on a head that hardly moved (its strike 0.04 s long, the head's travel smaller than its jaw's). Sprout, Wither,
Idle, Spit and Hurt were written again on the same poses; Erupt, Collapse and Bite left the set (the giant and the mouth
are the Giant Pod's own now, section 50).

- **Spit (0.45 s, `Fire` 0.15)**: a coil and a blast. The stalk coils down and back into its S with the head reared nose
  up and the jaws CLAMPED (the pressure building, the leaves lifting with the draw), then blasts forward: the S thrown
  open drives the head along the shot with the jaws flung wide (its net pitch -20, so the mouth's middle, half the jaw
  under the upper jaw, looks level along the shot: at -8 it was a dive at the floor again); the shot kicks the head
  back up as the jaws chomp shut, the leaves slapping down; one soft give. One recoil, never a swing back and forth.
- **Idle (4 s)**: a hunter watching, not a plant in a breeze. Two breaths a loop (the stalk rising, the jaws parting);
  the head turns to look off to one side and HOLDS there, tilted as a bird tilts to listen, then across and holds, and
  back; it tastes the air once a loop with two quick bites of nothing.
- **Sprout (1.05 s, `Snap` 0.7)**: the bud swells and trembles harder and harder, then bursts: the stretches shoot up
  past their length and settle (slides), the leaves flung open; the head unfurls nose up with its jaws wide, shaking
  as it rears, then drops on the world and snaps (net pitch +20 at the snap: +46 dived straight at the floor).
- **Wither (1.2 s)**: a last weak gasp (the head lifts with its jaws open), then slack, then folded into the bud.
- **Hurt (0.5 s)**: knocked back and away with a squeal, two quick shakes of the head dying away, back with a snap.

Measured (`pod_clips.py measure`): every start and end 0.0000 from its pose, the Idle's seam 0.006 against a frame's
0.012; what goes through what is only in the bud, inside the bulb, as before. Baked, exported and read back (0.000001
studs), uploaded (`SpitterPod/fbx/ids.json`; the old ids under `_replaced_2026_12_08`). Not judged by the user.

## 50. The Giant Pod: a plant 29 studs tall on 21 bones whose buds fill and throw, and its head alone biting, its clips as functions of a pose's numbers (the Mandrake's ultimate and Big Bite, 2026-12-08, uploaded, filmed in ror, played in a Lobby playtest by probe, not judged by the user)

The model is Models.md section 72 (`Assets/models/Abilities/GiantPod/giant.py`); its clips are
`Assets/models/Abilities/GiantPod/anim/`, the pod's method (section 49) on its rig:

| File | What it is |
| --- | --- |
| `giant_clips.py` | every clip as a function of time over a pose (`G`): the trunk's three stretches and a lean to the side each, its turn, the head, the jaw, the tongue's two bones, EACH pincer, third of the hood, leaf and vine (the generator's own pose has one number a part: a clip needs the sides apart). `chain` is checked equal to `giant.chain` at rest for the plant and for the head alone. `measure`, `sheet`, `film`, `json`, `bake` (in Blender), `transforms` (a bone's Transform, for the cards and the local films) |
| `build_rig.py` | headless: `../GiantPod.blend` (the plant, the overgrown painting) or `../GiantPodHead.blend` (the head, plain) |
| `export.py` | each to FBX and read back; the head's Root, which carries no piece, gets a sliver of a triangle at the joint (Roblox's importer drops a bone with no skin) |
| `vine_only.luau` | an uploaded lob cut down to its vine's poses (below) |
| `cards.py` | `BogCore.CARDS` |
| `unseen_clips.py` | `../unseen.py` with the clips' widest poses: no face left out as unseen shows in any |

```sh
cd Assets/models/Abilities/GiantPod/anim
python3 giant_clips.py measure [Clip ...]; python3 giant_clips.py sheet; python3 giant_clips.py json
for R in Giant Head; do blender -b --factory-startup --python build_rig.py -- $R; done
blender -b ../GiantPod.blend --python giant_clips.py -- bake Giant; blender -b ../GiantPodHead.blend --python giant_clips.py -- bake Head
cp ../GiantPod*.blend <scratch>/ && blender -b <scratch>/GiantPod.blend --python export.py -- ../fbx Giant   # and Head
cd ../../SpitterPod && python3 upload.py --go     # then vine_only.luau on the lobs (below), strip, build_model.luau
```

| Clip | Length | Beats | What it is |
| --- | --- | --- | --- |
| GiantErupt | 2.2 s | `Roar` 0.8, `Slam` 1.5 | nose up and shut out of the floor, quivering; the leaves slapped down, the vines flung out (the right side a beat behind the left), rearing back with the hood thrown open, the pincers spread and the jaws wide in a roar, the head shaken and swept across; rears higher still, then slams its head down on the floor ahead (its beak 2.2 studs up, 4.6 ahead), jaws and pincers snapping shut as the hood flares with the hit; kicks back up and rings home |
| GiantIdle (loop) | 4 s | | a heavy thing breathing and watching: two breaths (the hood opening, the head lifting, the jaws parting), a look off left, held, across, held, back, the trunk swaying a beat behind; a lick of the tongue and a click of the pincers a loop; vines and leaves stirring. Its own tempo (the pods' overgrown 1.7 times is not laid on it) |
| GiantSpit | 0.42 s | `Fire` 0.11 | drawn back and up with the jaws parting and the hood flaring, a thrust along the shot with the jaws thrown wide and the pincers flung out, kicked back as they snap shut. A volley is every 0.42 s, so it ends where it starts |
| GiantHurt | 0.45 s | | knocked back and away, a squeal, the hood clapped shut |
| GiantCollapse | 1.6 s | | a shudder, the hood dropping, the trunk sagging and the head hanging slack-jawed toward the floor, vines and leaves flopping (the game sinks it) |
| GiantLobL, GiantLobR | 1.6 s | `Throw` 1.2 | ONE VINE'S BONES ONLY: an overarm throw. Over the charge the vine is drawn back and up behind the plant like a scorpion's tail, the bud's cup turned up and back, straining harder (a tremor that grows); it whips up and over, the stem lagging the vine and snapping through, the ball let go as the bud passes the top; it follows through forward and down and rings home |
| HeadBite | 2.4 s | `Open` 0.8, `Snap` 0.88, `Chew1` 1.1, `Chew2` 1.38, `Spit` 1.66 | the head alone (the old Bite's timing and its V about the upright), and now four sides: the hood flares and the pincers spread as the jaws open, and the jaws and pincers snap shut together with the hood slammed down; the tongue works on the chews and comes out on the spit |

### What it took

- **A clip that keys some bones only does not survive the upload.** Blender's FBX exporter can leave the unmoved bones'
  curves out (`to_fbx.export(..., all_bones=False)`), and the files read back so, but Roblox's importer gives the
  uploaded KeyframeSequence a Pose for EVERY bone at weight 1 (read back by downloading the asset: 22 poses a keyframe).
  Played at Action4 over the rest, the lob would have held the whole giant at rest for 1.6 s. The lobs went up again as
  KeyframeSequences (`.rbxm` through Open Cloud's Animation upload) cut by `vine_only.luau` to the vine's two poses, the
  Rig and Root above them kept at weight 0 as containers; read back after: `Rig(0) Root(0) Vine_L1(1) Vine_L2(1)`. In a
  Lobby playtest the idle and a lob together: the trunk moved with the idle, the vine 37 degrees back with the lob.
- **A vine bone takes forward and up**: the generator's vine swings only up (about its z); a throw needs forward (x) too,
  and the bud's cup had to stay turned up through the charge (cocked straight back, its underside faced the front and
  the ball in it was hidden: the stem now counters most of the vine's turn).
- **The measure found, and the clips fixed**: the slam's last frame 24 studs (the windup to the floor in 0.1 s on a
  cubic: 0.18 s on a square now, 10); the roar's jaw at 77 with its chatter (the jaw clears the neck to 76: 66 now); the
  buds' petals through the leaves as both unfurled at once (the leaves first now); the collapsed head in the roots (it
  hangs short of them); the tongue lifted into the skull before the jaw opened.
- **Where the game reads the model** (`clips.json`): the mouth in the Head bone's rest frame, a bud's ball in its
  Vine_<side>2's (the bones are unturned at rest, so these turn with them; the ball stands 2.1 of the bud's own units
  out of its cup, on the open bud: at its drop of sap it sat behind the petals), the slam's beak, the head's hinge at
  `Open` (Big Bite stands it on the knot's middle).

### In the game

`Utils/podFx`: the giant is `Models.Bog.Giant` (no scaling), its clips are named `Giant*` (`clipName`), the lobs play at
Action4 through `inertialBlend`'s one-shot. **Its buds fill on the server's timing**: the server throws a ball every
`GLOB_EVERY` from its eruption (`Pods`' `NextGlobAt`, the target picked as it is thrown), so every client begins the
next bud's lob `BEATS.LobThrow` before it is due and throws it when `PodGlobbed` comes, timing the next from that word;
a ball with no word in `LOB_HOLD` runs out of its bud, and a word with no ball filling throws at once from the next bud.
`Utils/biteFx` plays `HeadBite` on `Models.Bog.BiteHead` grown 1.3 times (BogCore.Bite).

## 51. A launcher whose toad crouches, leaps and the next climbs in croaking, and a flying toad that kicks, tucks, squashes and hops, in code (the Frog Launcher, 2026-12-09, filmed in ror, not yet seen by the user)

Two things move, both by code on the baked pieces (Models.md 74): the launcher's own (`Client/Utils/frogAction`, the
shark's `sharkAction` made for a toad) and the flying copy (`Client/Utils/frogFx`, VFX.md 83).

**The launcher** (`Ram`, `Frog`, `FrogJaw`, and the bullfrog's twins `FrogBull`, `FrogJawBull`, shown while it is
next; the five toadstools' `Charge` cells):

- At rest the toad breathes (`BREATH` of the ram's travel, its throat with it through the jaw, `THROAT`) and croaks
  every `CROAK_SECONDS` with a jitter of its own so no two are alike and launchers side by side croak apart: two quick
  drops of the jaw, the second bigger (rib-BIT), the body lifting on each. Each croak is told (`OnCroak`) for its rings
  and its sound. Past `IDLE_STUDS` from the camera it holds still.
- A shot: over `RELEASE` the toad crouches onto its haunches, nose up, mouth thrown open (`CROUCH`, `CROUCH_TILT`,
  `GAPE`), and rides the toadstool's punch (`PUNCH_SECONDS`, an ease-out cubed) as the copy takes over; the toadstool
  holds, eases home and wobbles past its seat (`KNOCK`: a mushroom cap, a full sine, not the shark plate's half).
- The next toad climbs up out of the dish (`RISE_SECONDS`, ending at `FrogCore.RELOAD`): from `SINK` under its seat,
  nose up `TILT`, mouth open, snapped shut at `SNAP_AT`; it pops past its seat (`POP`), its nose dipping as it lands
  back, and croaks once `CROAK_AFTER` later. `preview_action.sh stills` films one shot.
- The toadstools light one a shot toward the bullfrog; with it due they breathe in a wave up the log toward the toad;
  as it goes they flare and go out.

**The flying toad** (`LeapFrog`: Body, `Jaw` on a hinge, `Legs` about the hips, their Peaks gaping and tucked):

- Every flight is a jump: legs straight out behind as it kicks off, tucked under it as it comes down, mouth open as it
  leaves, stretched (`KICK_STRETCH`) off the head and again as it falls (`FALL_STRETCH`); on a head it is squashed flat
  (`LAND_SQUASH`, the bullfrog `BULL_SQUASH`) and springs back through a little over (`SPRING_OVER`) while it sits.
  Squash keeps its bulk (length and width by the inverse square root of the height's share), the jaw's hinge and the hips
  scaled with it, its Size written in steps (`PIECE_SIZE_STEP`).
- Its nose follows the arc, no faster than `TURN_RATE`, never past `PITCH_MAX`; it faces the way it goes, a small
  wobble about its nose (none on the bullfrog: it is heavy). The last hop turns its nose down into the floor and it
  sinks out of sight.

## 52. A hero carried by code: flights, the idle while summons work, an ending's breath (the shop's shows, 2026-12-09, measured from the probe's log, filmed in ror, the client loaded in a Lobby playtest)

UI.md's shop shows section ("Round 3") has the user's words and the rest; the motion rules, which hold for any body a
move carries by code:

- **Carried from one spot to another, a body flies or floats, never slides**: `ShopController/Stage/Show/Flight` eases
  with no jerk at either end (a quintic), lifts and bows over an arc, leans into its acceleration (forward setting off,
  back flaring in) and banks into its speed sideways, in the body's own frame, held to a most (wings 0.26 rad, a float
  0.18); a short hop turns from its start. A straight eased slide with the turn at its end read as a robot's.
- **A move that ends hands on where it left the body**: its last frame is short of its end more often than not, so a
  move whose time is past writes its end place and way before letting go (an ending started from the old way turned
  back and round again).
- **A caster is never still while what it made works**: it directs (turned toward each target, the free arm thrust at
  it, drifting on a quintic out and home by the end) or strains (surges on a pulse, a shiver of two slow waves, a sway,
  the head after the thing it pours out). Found by the hero's limbs against its torso plus its travel and turn, a
  second at a time.
- **A breath is in the chest, the head held near level against it**, on a slow wave that divides the closing loop; a
  laugh in the shoulders, never a nod of the head on a beat and never a jolt on one. A wing kick restarts the beat and
  drops the body a tenth of a stud in a frame: never one per gesture.
- **R6 arms opened out leave a gap under the shoulder** (they turn about a pivot outside the torso): close it by
  sliding the arm along the torso's side axis until its top's inner corner meets the torso, its turn and other axes
  kept (the shop's Lich, `Hero`'s `armIn`).
- **A limb reaches its pose on the beat that puts the body there** (the Lich's free arm flung out and down with the
  staff's drive, open by the bite), never eased in after the body has stopped: that reads as a slide.

## 53. The Gargoyle's tail: stone with a living end, in code (2026-12-09, filmed in ror, checked against the body and the wings, played in a Lobby playtest, not judged by the user)

`EquipmentWearController/GargoyleTail` (made by `Joints.Rig`, which leaves the Rex tail's `Tail<n>` names to it, as
to the bull's, when a `Spade` is there; stepped by `Joints.Step` with the wingbeat). The class's own part, the Stone
Tail (Models.md 75): kills, blows and equipment tricks reach it through `Joints` as they reach the bull's tail, the
class's casts through `EquipmentWearController.WingsCue` (which now cues the tail too, a body wearing no wings
included). Eight joints (`Tail1` to `Tail7`, `Spade`), each a spring toward a sum of layers, turned in its Pivot's frame
as the bull's are (yaw about Y, then pitch about X), shown eased into make_gargoyle_tail.py's `JOINT_LIMITS`.

**Asked for its own style, not the Minotaur's** (the user: "You can see the ones of the minotaur, but these ones
should have its own style"). The bull's is a heavy whip: a sway running down it, swishes at flies, side lashes. This
one is stone with a living end, so every layer is different in kind, not only in numbers:

- **Springs by place, not one ratio**: the root slow and nearly settled (9 rad/s, damping 0.68: one small overshoot,
  never a wag), the last two quick and lively (15 and 18, 0.5 and 0.45). The root heaves, the blade snaps.
- **Standing**: no sway wave. The curl breathes tighter and looser (pitch, up to 4.2 degrees at the blade, 0.16 Hz,
  later down the chain), the whole J leans slowly (0.06 Hz) with the end leaning the other way to balance it, and every
  2.5 to 7 s **the blade twitches** aside, fast out and slow back, now and then a second one back (a cat's tip, only the
  last three joints: up to 14 degrees at the blade). Measured standing: the pitch summed down the tail moves -11 to +11,
  the yaw -3 to 0.
- **Walking** (no wings): the hips swing it at the gait's rate and it is carried a little out behind; stopping and
  setting off push it as the bull's (half its push).
- **Flying** (Wing Flight, read off the wingbeat it is handed): streamed out behind (POSES "flight"), more at full
  speed; it dips as the wings drive the body up and rises as they lift, a beat's wave running down it (each joint 0.06
  of a beat later); **turning, it bends into the turn as a rudder** (summed yaw up to 88 degrees in a 2.2 rad/s turn,
  then -80 back the other way). Hovering, the summed pitch moves -9 to +18 with the beat.
- **A kill cracks it as a whip**, vertically, sides in turn at most every 0.4 s: the curl draws up and back (the summed
  pitch to +70), then the wave snaps out down its length (0.022 s a joint) and the blade comes round; at the snap the
  amber flares (3x) and the kit's `Chips` (grit, a blink, amber sparks, dust) are thrown off the blade's point the way
  it goes, in the tail's painted amber, with the `WingTrail` streaming off the point through the snap. A run of kills
  holds it raised over the hips, poised (POSES "raised"), the curl breathing faster and the amber brighter.
- **A blow** clamps it in and flicks the blade (POSES "flinch") and **it shivers** (13 Hz, dying over 0.45 s, bigger for
  a harder blow). A landing is a thud (slammed down, a small coil after, no bounce). The tricks: a stomp lands it, a
  roar raises it as Awakening does, the shield bursting flinches it, the shield growing twitches the blade.
- **The casts**: Stone Ward cracks it hard (1.4x); Shatter coils it tight, shaking harder until its fire beat, then
  cracks it; Awakening holds it raised over the roar with the blade shaking. The amber blazes through each.
- **The legs come up under its root**: the root is at the waist (the user had it lowered), so a leg turned under it
  (the torso turned off the legs) or swung back past 30 degrees (a flight's legs trail back on a jump: 44) comes up
  into its first length. Read off the leg parts as drawn each frame (two CFrame reads), the first length lifts to its
  limit as they come, eased (16 a second). **The legs swung back count only in flight**: the default R6 walk clip
  swings each leg from 74 degrees back to 66 forward (its keys, read in a playtest; the films had assumed 30), so on
  foot every step crossed the threshold and, added straight onto the shown angle, the root jumped up to 16 degrees in
  a frame and back (the user: "the tail snaps up-down when I walk"; filmed on the real swing: 19 such jumps in 2.6 s
  of walking, none after, the root moving 2 to 5 degrees with the gait). That walk's back leg goes up to 1.65 units
  (0.2 studs) into the first length on most steps, as it goes into any tail hanging at the hips (the bull's too): no
  lift clears it. That cleared the second length and halved the rest (a flying jump 0.72 units in to 0.52, the
  spin 0.19 to 0.09). **Not cleared, and no joint can**: its own pivot is inside the leg's sweep, so the torso turned 55
  to 75 degrees off the legs (an axe swing) still puts the first length 1.7 to 2 units (0.25 studs) into the leg, for
  the swing's half second. The Minotaur's tail has the same fault, smaller (0.85, its root higher); clearing it is the
  model's (a higher root, which the user sent back) or the body pose's to answer, and the user's to decide.
- **Glow writes** go to the Spade's appearance only, looked up at each write (a painting replaces it), when they move
  0.05: the tail is drawn outside the character (`wornLooks`), so they rebuild nothing.

**Checked** (`Assets/effects/gargoyle/README.md`, "The class's tail"): `preview_tail.sh` films the real module on a
stand-in on foot (stand, walk, quarter turn at a run, stop, turn back, jump, eight kills, two blows, two axe swings,
the three casts) and in flight with the wings on the real Glide and Wingbeat (hover, a flight turning left then right,
a stop, a flight back, a jump, a whole spin, the casts, a blow, kills); `check_tail_motion.py` poses the generator's
model by every frame against the body, the legs as drawn, the floor, itself, and both wings posed as drawn. Nothing
into the floor, itself or the wings in either film; into the legs only as above. In a Lobby playtest, the class
picked through `Classes.Equip`: the tail drawn and moving on the real body, the Minotaur's parts swapped off and on, and
at the range a held trigger's kills cracked it through the game's own kill path (the amber to 2.6 from 0.8, the trail
on twice), no errors. Films in `Assets/effects/gargoyle/preview/tail/` (`review.mp4`: on foot beside flying). Not
seen: a twitch or crack in the engine by eye, the horns (still: no motion), many Gargoyles cracking at once.
