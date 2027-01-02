# VFX

> **Carried over from Ballarc (Last Wave) on 2026-11-20.** The method, the engine facts and the measured lessons
> apply here; the old game's look does not. Kill All The Monsters is not pixel art and not anime: maps are stud-style
> (LEGO-like bricks at real scale), UI is sleek and modern (`UIMatt.md`). Sections 3-28 named after a Last Wave
> weapon, boss or screen, or after the earlier game this file started in (the Spitter, the Nest, seals, runes), are
> worked examples kept for their lessons: their code and kits are in `../Ballarc`
> (`src/Survivors/Client/Weapons/*Fx.luau`, `Assets/effects/<kit>/`, `tools/vfx/`), not here. Two of their habits do not
> carry over: **nothing but an enemy body may use a Highlight** (CLAUDE.md, the 255 cap), so a body flash or outline
> layer from those sections is not built here, and **there are no console benches** (section 1).

What building effects has taught, in the order it will cost you. It sits beside [Animations.md](Animations.md),
[Models.md](Models.md), [Textures.md](Textures.md) and [UI.md](UI.md).

---

## 1. Judging an effect: put the variants side by side

**An effect is chosen by eye, and the eye needs them next to each other.** Describing four styles in chat got nowhere;
standing them side by side settled it in one look. So an effect with more than one candidate is **filmed offline, the
variants side by side** (`ror`, section 25), on the real rig with the real clips and numbers, each named in the film.

**There are no in-game benches** (the user, 2026-12-09: "we don't use that anymore"). The console benches
(`vfxbench`, `telebench`, `pistolbench`, `bulletbench`, `itembench`, the guns' bench) and their controllers were
removed; a section below that names one is history. Never add a console command that stands effects in the world.

- **Once the user picks, delete the losers**, and write one line on why each lost (section 3), so nobody builds it
  again.
- **Variants differ in what they DRAW, not only in how they move.** Four motions of one plain sprite were rejected
  outright ("I want the actual vfx variants to look different, not only the animations", section 21). Draw a sprite a
  candidate, each with the motion that suits it. Nothing the user is shown may sit still and vanish in one frame.
- **A change to motion is filmed Before and After** (Animations.md 15), labelled `<piece> Before` / `<piece> After`
  (`Assets/effects/vfxpacks/sweep/pair.sh` films any kit's pair). The old pose lives in the film's files only, never in
  the shipped module.

## 2. Checking an effect you cannot see

When a playtest cannot be looked at, film it offline first (section 25). What a playtest probe can still check (the
probe rules themselves are CLAUDE.md, "Before Calling It Done", and Architecture.md, "Studio, playtests and probes"):

- **That it runs**: a throwaway client probe calls the effect and prints what it finds (live parts, a colour, a size).
  An error in a per-frame loop prints every frame, so a quiet output means the whole path ran.
- **How a value moves over time**: sample it every 0.1 s and print the list once (a light's fade: 2.00, 1.54, 0.79,
  0.15, 0).
- **A clip that plays with nothing coming of it: count each hop, never guess.** Wrap the server's fires and the
  service function through the module table (a call made as `Service.Fn(...)` looks the field up at call time, so the
  wrapper sees it), log each with a time, and on the client hook `Animator.AnimationPlayed` and the folder the bodies
  land in. Two passes settled a "nothing comes out" bug that guessing had not.
- **Keep a probe light.** One that walked `workspace:GetDescendants()` every Heartbeat stalled the playtest until the
  tool timed out. Watch the one folder that matters through `ChildAdded`, or sample every 0.1-2 s.
- **A playtest's server Heartbeat runs at 240 Hz**: time a probe with `os.clock()`, never by counting frames.
- **Count what a pool used through something written per use**, not its instances: a ring that makes all its slots
  on first use says only that a template was reached (the scorch's Rotation showed four burns at three turns).
- **Not how it looks.** Say so in the report and let the user judge a film.

## 3. What makes a spit read as a spit (the Spitter's, shipped)

An enemy projectile from the earlier game (2026-09-26). The lessons:

- **A sphere reads as a cannonball.** What reads as SPAT is not solid: it stretches along its flight (`1 + speed /
  45`, capped at 2.1, thinned by `1 / sqrt(stretch)` to keep its volume), sheds drops that fall away under it, and
  bursts into a splash that stays on the floor.
- **A trail is dots LEFT where the thing has been**, barely falling, drifting, about 10 a second. Shed forward and
  falling at 16-32 a second they read as a stream pouring straight down.
- **A dark core inside a translucent glowing rim read as an EYE** (the rim outlines the middle like an iris). The
  charged one is the same shape bigger, not a different object.
- **Light every piece of one effect the same way**: a blob lit by the scene beside glowing dots read as nearly
  invisible (section 8.6).
- **Colour what lands for the floor it lands on**: bile vanished on grass, acid green did not (section 15 measures it).
- **A puddle is a texture, never a Neon cylinder** (that read as a plastic plate), laid only where the shot met the
  floor.
- **Do not draw danger that does not hurt.** A pool that glows for 4 s has to bite for 4 s, its glow spreading on the
  same curve the server hurts inside, dimming as it stops hurting. Effects exist to warn the player off something real
  (and the reverse, section 9: a real danger is drawn).
- **A decal brightens through `Color3` above 1** (the puddle was the acid times 2.2). That is as bright as a decal
  gets; it never glows like Neon, and that was accepted over the cost of what would (section 5).
- Lost, for the record: a lead glob with smaller ones on its path, L4D2's dark glob with only the pool glowing, a
  see-through wobbling jelly, a sagging goo strand of Beams.

## 4. A charge-up: reuse the Revolver's

Something building at a point is a picture the player has learned: an enemy winding up a big attack speaks it too.

- **Charge streaks are Beams between two attachments on a host part**, not particles or trails: an emitter's shape is
  sized only by its parent part and its particles stop on lifetime, not on arrival; a Trail smears its host's motion
  into world space. They step up in notches, flare on a beat, and the last ones are timed to arrive on the release
  frame (a deadline).
- **Only the streaks step. Anything that GLOWS rises smoothly** on the wind-up's own clock (`smooth(t / delay)`): a
  light set off the notches was seen "just appearing instead of going up slowly".
- **What rises smoothly falls smoothly.** A light cut to 0 the frame the ball left read as switched off; it dies over
  0.4 s, eased, whichever way the charge ends (thrown, fizzled by a hit, burst).
- **The ball IS what is thrown.** The projectile that comes over the wire takes the ball off the thrower's lips and
  eases from where and how big it was onto the server's curve over 0.2 s. A ball popping and a bigger glob appearing
  from a fixed mouth point read as a disconnection. Put the data's mouth point on the clip's release frame so the gap
  left is network jitter, not design.
- **Following a bone**: an invisible anchored host CFramed every frame to `bone.TransformedWorldCFrame * offset`, the
  offset measured ONCE at rest from `WorldCFrame`. `WorldCFrame` is the rest pose, `TransformedWorldCFrame` the
  animated one; mixing them freezes the effect at rest or bakes one frame's pose into the offset.
- **Tie the charge to the clip**: hand it the attack's `AnimationTrack`; if the track stops before the release (a
  stagger), the charge fizzles instead of being thrown.
- **A charged version reads bigger before it leaves**: twice the streaks from further out, a ball twice the size that
  trembles harder as it builds (jitter growing with `t^2`).

## 5. Budget: an effect is drawn hundreds of times at once

Enemy counts reach the cap (255), so an enemy's effect is costed at a full wave of them ("we can have 255 spitters
spitting 255 balls and making a lot of puddles"):

- **Pool everything made per shot** (`GlobalShared/Utils/ObjectPooler`). Build a per-BODY rig once on its first use and
  reuse it.
- **A pool that never grows is the budget**: `ObjectPooler.new(template, n, 0, ...)` hands back nil once empty, so past
  the cap the extra is simply not drawn. A thing that emits every frame for a while OWNS one emitter for that time
  instead of taking a burst slot per emit.
- **One Heartbeat, plain arrays**, swap-remove on retire. No per-effect connections and no `task.delay`.
- **No light and no SurfaceGui on anything there can be hundreds of** (each SurfaceGui is a GUI render target, each
  light a lighting source). Fine on ONE thing (a boss, an ultimate). A light is kept only where there is one per body.
- **Every effect part**: `CastShadow`, `CanQuery`, `CanTouch` and `CanCollide` off.
- **Cost a weapon at four players at its biggest (most projectiles, an ultimate's doubled size)** (2026-11-15). A chain
  of blasts each starting a see-through dome (a MeshPart whose `Size` was written 20 times a second, 24 standing, each
  60+ studs across) took a 240 fps PC to 40: the screen was drawn over ~170 times a frame. Rules since:
  - **A dome (any animated MeshPart `Size`) is for a rare moment only** (the last shell, an ability cast), never per
    shot, hit or chain link. `MeshPart.Size` is a geometry rebuild; a plain Part's Size on hard steps is fine.
    `ScaleTo` on a skinned model in the scene is the same rebuild: scale a template once, unparented, and pool the
    scaled copies.
  - **A run of the same blast is thinned** (a whole blast every third; the rest a flash and sparks under one sound
    run).
  - **Every burst goes through `GlobalClient/Utils/fxBudget`** (`fxBudget.Emit(emitter, count, at?)`, never
    `emitter:Emit`): the count is scaled by the graphics tier (High 1, Medium 0.6, Low 0.35), thinned with distance
    from the camera's focus (past 90 studs half, past 220 or behind the camera none on High; Medium 70 / 170, Low 50 /
    120), and spent from one estimate of the burst particles alive (High 700, Medium 300, Low 180), past which a burst
    is thinned, never dropped. That keeps other players' effects cheap without each call knowing whose it is.
    Emitters with a `Rate` are not in it, and neither are ground warnings (`telegraphFx`): a warning is the hitbox.
    Measured (performance/optimization-2026-11-26): a heavy fight's 3,000 particles a second asked, High draws 1,501,
    Medium 658, Low 368.
  - **A sprite drawn over a whole blast stops growing** past a screen radius; the floor sheets still show the whole
    reach. GPU fill is the screen covered.
  - **Stuck things past a count are data** (past a cap, a stuck shell keeps only a blink).
  - **Per-projectile emitters share one budget**: trail rates divided so 20 projectiles shed what 6 did, another
    player's at a share of that; ground wakes for the local player only.
  - **Pool what a chain repeats**, and cache any `NumberSequence` built per shot.
  - **The tier follows the device and the Roblox graphics level** (`GraphicsQualityController`, no setting of its own:
    CLAUDE.md, "What a client draws"). Its `Scale` multiplies the enemies' animation distance and cap, their render
    distance and the damage numbers' reach. Effects never read the tier directly: `fxBudget` does.

## 6. Engine facts this cost

- **A ray for sight or for where an effect lands is `GlobalShared.Utils.sightCast`, never a raw `Workspace:Raycast` at
  the arena.** The arena holds walls nobody sees (Blockers, Caps, emitter holders: Maps.md section 1); raw rays let the
  crosshair aim at thin air and bricks bounce on it (2026-11-20). `sightCast` passes every part at Transparency 1 and
  returns the visible hit with its distance from the ray's ORIGIN as a second value (the result's own `Distance` is from
  the last pass). Probes for where a BODY stands (footsteps, an enemy's floor, ragdolls) stay raw: bodies do meet those
  parts. In the lobby, cast with params including `Workspace.Lobby` (CLAUDE.md, "The lobby").
- **A `Ball` part is always round**: a non-uniform `Size` does nothing. Stretch a glob with a `SpecialMesh` (`MeshType
  = Sphere`) and its `Scale` on a Block part.
- **A particle brightens like a decal through `ParticleEmitter.Brightness`**, which multiplies its colour the way a
  decal's `Color3` above 1 does. A `ColorSequence` clamps at 1, so a brightened tint on a particle is the base colour
  with `Brightness` set to the multiplier.
- **A Decal is tinted by `Color3`**, which multiplies its texture (above 1 brightens), so a light texture takes any
  colour. Fade it with `Decal.Transparency`, not the part's.
- **A Trail on a part about to go**: disable the Trail first and keep the part a trail's lifetime, or its ribbon
  vanishes on the spot instead of fading where it was.
- **Anything flat on the floor lies on the floor's normal, not on world up.** On a 37-degree slope an 8-stud sheet drawn
  level has one edge 6 studs up and the other 6 buried (2026-11-11). A flat sprite (`Orientation` VelocityPerpendicular,
  thrown along its attachment's +Y) lies on the plane its attachment's up names, so aim the attachment at the normal; a
  strip is `CFrame.lookAt(mid, mid + along, normal)`. Get the normal from a raycast down from 2 studs over the feet to 4
  under (take the hit's Position too: on a slope the feet ride ~0.5 studs over the floor); a miss (a jump) or a wall's
  edge (normal Y under 0.3) stays level at the feet. **Draw nothing flat in mid-air**: no floor found, no sheet (section
  24).
- **A flipbook sheet needs a clear gutter round every frame**: a sheet is mipmapped as one image, so from afar a
  frame's edge row blends into its neighbour's (every spike carried a thin line over its tip: the frame above's foot,
  2026-11-11). Keep 2 texels clear on every side and check it in the sprite script (alpha in the outer 2 rows and
  columns of each frame), not by eye. Ballarc padded its older sheets at build time
  (`../Ballarc/Assets/effects/frame_gutter.py`, multiplying each emitter's Size so nothing changed on screen).
- **ScaleTo sets an ABSOLUTE scale**, and a template can be authored at another one (a model authored at scale 2 is
  halved by `ScaleTo(1)`). Anything read off a template's geometry is divided by `template:GetScale()` first; reading it
  raw lifted the pieces twice too far (2026-11-11).
- **Draw nothing past where a hit reaches.** A ring centred on a line's last point paints half its diameter past the
  line: a 30-stud hit was drawn to about 36 and read as longer. An end piece is the line's width across and centred half
  a width in; a spike stands half a sprite in; anything thrown off the end goes up, not out. (CLAUDE.md: a player's own
  area blow is dealt a little past what is drawn, never short of it.)
- **A particle keeps the `Rotation` it is born with.** Set `ParticleEmitter.Rotation` before `Emit`; with a pooled ring
  of emitters, write it on the slot that will emit next.
- **Turn a pixel sprite only in quarter turns.** A random Rotation range tilts the texel grid off the screen's and the
  pixels go jagged. Pick from 0, 90, 180 and 270 in code.
- **A motion that ends must ease out of its own speed, not jump to rest** ("should stop smoothly and not as a snap").
  A rotation of N identical things rests on any multiple of `2 pi / N`, so it can coast to the next one: constant
  deceleration from speed lands `speed * T / 2` on, so pick that multiple and solve T. Catch the stop in the per-frame
  pose where the flag is read, or a frame can draw the rest pose first.
- **A locked particle's Acceleration is in its emitter's frame** (the part's or the attachment's), a free one's in the
  world's. Not in Roblox's docs (a forum test and a staff reply); ror draws it the same. A locked layer that must rise
  to the world's up writes `Acceleration = frame:VectorToObjectSpace(up) * lift` when its holder turns, only past a
  degree (`eyeBookFx`'s `liftAura`).
- **A locked particle rides its emitter rigidly, so a trail left along a path needs the path's own motion**: the Eye
  Book's orbiting lights turn their attachment with the orbit and leave backwards with a pull inward and a drag fitted
  to it (`Assets/effects/eyebook/fit_wisp_trail.py`: within 0.03 studs of a 1.5-stud circle over 0.48 s). Change the
  orbit and fit again.
- **A Rate emitter's front pulses at its rate**: each new particle is born full size at the emitter, so a dotted trail
  at 20 a second popped a new dot in every 0.05 s, read as a flicker (2026-12-02). A steady head is four glows at once,
  each in and out over its life (Rate 8, Lifetime 0.5, Transparency 1 to 0.4 to 1): their sum stays within 3% at 60 fps
  and 8% at 30. Particles born in one frame share one spot and one age, in the engine and in ror.
- **A welded part's CFrame read in PreRender is where it was drawn last frame while the body's joints change.**
  BodyPoseController writes every body's lean (`RootJoint.C0`) in PreRender and the solve that moves what is welded to
  the torso comes after: effects placed from `back.Handle.CFrame` jumped about while walking ("flicker a lot when I
  walk", 2026-12-02). Hang them on the part instead (`eyeBookFx.Idle`'s `host`), so the engine draws them where it draws
  the part. Copies on a host are its own, never pooled (a body can be destroyed with all it carries); let go, they stay
  until their particles have lived out (`dropHosted`). A Motor6D's `Transform` written in PreRender still draws that
  frame.
- **Every held weapon's effects ride its Handle, through `GlobalClient/Utils/heldRide`** (2026-12-03: the Dice Cup's
  luck "lags a little when I walk"). The body's lean, the aim's turn and first person's copy all move the Handle at
  PreRender after a controller reads it, and **RunService connections fire last-connected-first** (measured: two
  PreRender connections fired B, A), so connecting later never meant running later. A part rides on a Weld
  (`heldRide.Weld` once, then `heldRide.Place(weld, host, host.CFrame:Inverse(), worldFrame)` each frame); an Attachment
  (emitters, a light, a trail's ends) hangs on an invisible carrier welded over the Handle (`Carrier`, `Carry`), let go
  where it is on a drop (`Leave`) so particles already out live on. **Never hang an effect on the tool itself**: first
  person's copy is the tool's clone. The host is `ViewmodelController.GetHandlePart()` in first person (its anchored
  parts move by `BulkMoveTo`, which carries welded parts the same frame: measured), else the held tool's Handle. Parent
  a rider only after its first `Place`, and keep placing it while parented, seen or not.
- **`kitLayers.Aimed(at, up)` picks its own turn round `up` and swaps it when `up` passes about 18 degrees off
  vertical**: a 1.5-degree tilt across that line turns the frame 90 to 180 degrees. Fine for a burst, never for
  something drawn round a moving holder (the Dice Cup's luck ring jumped up to 104 degrees in a frame "every time I
  attack"). A ring round a held thing takes its frame from the thing (`CFrame.fromMatrix(mouth, handle.RightVector,
  handle.LookVector)`).
- **Roblox sorts see-through things by emitter, not by particle** (a staff reply, 2026): a moving emitter whose order
  flips against another see-through object flickers. Additive layers (`LightEmission` 1) blend the same in any order,
  so the flip shows only against alpha-blended ones.

## 7. A Nest bringing a body out (the Retch, shipped)

From the earlier game (2026-09-27): a Nest's body slides out of its mouth in a gush and stands up in a spreading pool.
Lost: a smoke poof, a sac bursting, rising out of the ground. The lessons:

- **A body that pops into the world reads as a bug.** Something has to carry it in.
- **Scale with the body**: particles by the geometric mean of the body's height and width against a reference body's,
  and **a ground mark WIDER than the body** (1.6 times): a pool sized like the particles read as tiny under every body.
- **A rig faces its own +Z, so its forward is `-LookVector`.** The first gush went straight back into the mound and was
  never seen. A spray from a mouth leaves in a tight cone, forward and a little up.
- **A body comes out in its Idle and only then walks**: the server holds it (speed 0) for the emerge, so the Walk never
  starts under it.
- **Never fire an emitter from two places in one frame.** Moving an emitter's attachment and calling `Emit` again in the
  same frame draws only one of the bursts, and **ror and ree draw all of them, so no preview shows it** (section 44). A
  boss kit throws through `GlobalClient/Utils/kitLayers` (`Place`: a fresh copy a burst a frame); anything else counts,
  by reading the code, how many times a frame it can throw one template, and a burst holds its emitter for its
  particles' lifetime.
- **Particles, never parts, for drops**: a part moved from Lua every frame is the cost. A burst takes a pooled emitter;
  each pooled emitter sits on its own attachment so a burst sets its size and speed without resizing what an earlier
  burst left in the air.
- **Use only CRISP textures.** Sprites upscaled soft read as smeared blobs and were rejected on sight. A pixel sprite is
  scaled nearest-neighbour from its source, greyed so an emitter's colour tints it, and minted as an Image. **Tell
  crisp from soft by the pixels**: a nearest-scaled sprite is runs of identical pixels in blocks; a soft one has none.
- **Size a particle by what its sprite DRAWS**, not by the sprite (a drop one texel in 8 drew a dot a thirtieth of a
  stud across), and read what a sprite fills before sizing it.
- **A burst at a body's own feet is hidden by the body**: put it round the feet or where something lands.
- **An emitter's texture must be an IMAGE id**; a Decal id draws nothing on an emitter. Mint one by uploading the PNG
  as a Decal and reading the Decal's `Texture` from `InsertService:LoadAsset(decalId)` in a playtest (an edit-mode read
  does not show it).
- **An effect's look is authored as templates under `ReplicatedStorage.Effects`, not built in code** (a place
  instance, not Rojo: a tweak needs the place saved). Code clones and pools them and sets only what depends on the
  moment (size from the body, direction, position, count, colour). **A value the code must agree with is READ off the
  template** (a hold time is the emitter's `Lifetime.Max`, a wait the `Trail.Lifetime`), never repeated. Templates are
  written as `.rbxmx` by a generator in the kit's folder (`Assets/effects/<kit>/make_*_effects_rbxmx.py`; today most
  kits run a `*_effects.luau` snippet through `tools/studio_mcp.py run ... --save`, Architecture.md, "Studio, playtests and probes"). An `.rbxmx` stores enums
  as numbers (`FlipbookLayout` Grid2x2 = 1, `FlipbookMode` Loop = 0 / Random = 3, `NormalId` Top = 1 / Bottom = 4,
  `PartType` Ball = 0, `Material` Neon = 288, `MeshType` Sphere = 3, `Orientation` VelocityParallel = 2), a Part's size
  as lowercase `size`, a colour as `Color3uint8`, a NumberSequence key's envelope as its third number, a Trail's
  attachments as `Ref`s within the file. Read every value back live after an upload.

## 8. The next effect, in order (what cost a round with the user last time)

Every step was a round of feedback once. Doing them up front is the difference between one look and six.

1. **Read what the reference does and measure it** (counts, sizes, timings, colours) before drawing anything.
   Megabonk (`~/Projects/Megabonk/ExportedProject`, a Unity export whose prefab YAML gives count, life, size, speed,
   cone and colour over life) is the measured reference for crowd effects; `tools/unity/psdump.py` prints a Unity
   export's particle systems (CLAUDE.md).
2. **Film the candidates side by side** (section 1), one per style or one per case the effect scales over (a small
   body's beside a big one's). Once one is picked, delete the losers and the switch.
3. **Textures: crisp or nothing.** Scale a source nearest-neighbour or generate it at full size; given a reference
   texture, measure its shape (a radial alpha profile, a coverage) and rebuild from the numbers. Keep a tintable texture
   white under its faint texels (black there filters into a dark fringe). **Keep every pixel sprite twice: its ORIGINAL
   at one pixel a texel in a `src/` folder beside it, and the upscaled PNG made from it.** The user paints on the small
   one; a generator draws an original only when `src/` has none (`--redraw <name>` to start again from code). Scale by
   a WHOLE number of pixels a texel, the one nearest 256 a frame (a 12-texel frame stretched to exactly 256 got texels
   21 and 22 wide by turns), and mint again only the PNGs that changed. A smooth texture (a glow dot, a ring, a ray) has
   no small original: its script is its source. Before touching a sprite on disk, check whether he painted it (redraw
   into a scratch folder and compare pixel by pixel: on 2026-10-15 five had been repainted, one on a new canvas size).
4. **The look lives in templates under `ReplicatedStorage.Effects`, all of it** (section 7): texture, flipbook,
   lifetime, fall, drag, speed, spread, colour, brightness, lighting. The generator is the source; move in only the
   templates that changed, so the user's tweaks to the others survive, and save the place.
5. **Particles, never parts, for anything small and numerous.** A burst takes a pooled emitter for its particles'
   lifetime; something that emits every frame for a while OWNS one emitter. Never fire one emitter at two places in a
   frame.
6. **Light every piece of one effect the same way** (`LightEmission`, `LightInfluence`, `Brightness`), unless a piece
   is meant to sit in the world (dust lit by the scene, on purpose).
7. **Scale by what it plays on, and make ground marks bigger than the thing standing in them.**
8. **A mark left behind many times gets several drawings** ("make variances for the black png that is leaved on the
   floor", 2026-11-12): a few with different art (not one sprite moved several ways), one picked per mark, plus a
   quarter turn and a size within about 15%.
9. **Aim it where it is seen**: a rig's forward is `-LookVector`; a burst at the feet is hidden by the body; a spray
   from a mouth goes out in a tight cone, not up into what threw it.
10. **Rates and trails start sparse** (a trail about 10 a second, barely falling): the user asks for more before they
    ask for less.
11. **Budget and check**: a cap per template, counts read back over a few seconds (they must stay flat), template values
    read back after an upload, the linters. Say plainly whether the look itself was seen.

## 9. The Bloater's two moments (Burst, and Splat with Shock, shipped)

A boss from the earlier game (2026-09-28): sacs that pop and a body that falls. The lessons:

- **Burst where the thing is DRAWN, not where the server has it**: a sac hung on a swaying bone popped at its server
  position, off the body. Read the bone's `TransformedWorldCFrame` (one frame late, which a burst does not notice) and
  size the burst by the drawn width.
- **A crash that hurts is warned** (section 3 the other way round): a ground ring of the crush radius grows from the
  frame the fall starts and reaches its edge on the frame it lands.
- **What hurts glows, what does not sits in the world**: the landing's dark goo and stain are lit by the scene so they
  are not read as a pool that hurts.
- **Shake by how near the player is**: full where it happened, nothing past the reach, falling off on the square of the
  share left; the Screen Shake setting turns it off. A big landing a blast (5 out to 32 studs), a pop an impact (3 out
  to 24).
- A flash light is allowed because there is one boss (section 5).

## 10. A blow on a Shield's door (reused, not built)

A blow a shield blocks used the world's existing impact language (chips in the surface's colour spraying back along
the blow, sparks only off hard material, the material's hit sound) with the data naming what the shield is made of, so
it knocks on wood like the planks already shot. Lesson: **reach for the game's existing impact before building a new
look**; a bench of variants starts only if the user wants more than a wall gets.

## 11. A thing on the ground: put down, lying, collected (shipped, unjudged)

From the earlier game's dropped items (2026-10-09). **Appearing and vanishing are both a snap, so each is a MOVE**:

- **Put down**: out of the dropper's chest on an arc whose rise is a share of the trip (0.3), turning, in 0.42 s, then
  two small decaying hops (`0.45 * e^(-7t) * |sin|`).
- **Lying**: one turn in 12 s, one rise and fall in 4 s (a 5 s turn and 1.25 s bob read as "spinning in place"); the
  bob only goes UP from rest (`(1 - cos) / 2`), never into the floor.
- **Collected** (UI.md 5j's launch, hang and pull, in the world, 0.62 s): it sinks and shrinks a little (the
  anticipation), is thrown up and AWAY from the taker against drag (`1 - e^(-16t)`), hangs a little bigger, then is
  pulled into the chest on a cubic that carries on the way it was thrown and bows to one side. About 2 studs a second in
  the hang against 37 at the landing: that contrast is the whole effect.

What it cost:

- **The reward lands with the flight, on both sides, off one number**: the server pays a fixed time after the touch (a
  game-clock deadline, never `task.delay`) and every client flies it for the same time.
- **Throw it AWAY from whoever takes it**: straight in from where it lay is a conveyor belt.
- **The pull's far end is the chest THIS frame**, read live, so a taker who walks on is still what it lands in.
- **No spark at the landing**: the arrival is the streak, the cue at the body and, for the taker, a small kick.
- **A model's own scale is not 1**: `ScaleTo(0.88)` on a model authored at 3.38 shrank it to a quarter. Scale as a share
  of `GetScale()`.
- **A Trail outlives the landing by its lifetime** (section 6): hide the parts, switch the Trail off, destroy later.
- **A weapon lying on the ground has its own Trails, emitters and Beams switched off** (a swing trail smeared a ribbon
  behind every turn).
- **Stand it on the floor by its own lowest point**: raycast down, take the tipped box's world half height (`0.5 *
  (|X.Y| * sx + |Y.Y| * sy + |Z.Y| * sz)`) and lift until the bottom clears the floor.
- **Simulate a move in lune first** (the module's formulas pasted in), then trace it in a playtest with a probe sampling
  `GetPivot()` and `GetScale()`: that caught the scale bug no linter could.

### The light it stands in (Breeze, shipped)

A dropped item's glow (2026-10-10, after Terramity's: a thin shaft of the rarity, streams winding up it). What was
picked: a hard bright line in a pastel stroke, two or three streams of the rarity winding up round it, a little ray fan
out of the thing, a few tiny square sparks. The lessons:

- **A soft camera-facing bar reads as a flat card** ("too 2D"); a hard line in a stroke does not.
- **White threads standing up off the floor and curling over read as GRASS**: wind is the rarity's own colour,
  travelling upward, winding round a cylinder.
- **Stand a glow at the middle of the thing's own box**, and move a thing by its box's middle, not its pivot (a
  weapon's pivot is its grip: it swung round its handle).
- **A stroke is paint, not light, and it is PASTEL**: a darker, fuller stroke made the whole glow dim from far off,
  where the thin bright line is lost and the stroke is what stands there.
- **A stream is one Beam riding a helix**: a beam leaves its first attachment along that attachment's RIGHT vector and
  arrives at its second along that one's, so with both ends on the cylinder and both rights on the winding's tangent,
  the bezier IS the piece of helix (handles a third of the arc; 0.04 studs off at 117 degrees). Its transparency is 1
  at both ends and it is clamped at the top and the floor, so nothing is ever seen to start or end.
- **It comes and goes on one smoothstepped number** (in over 0.9 s from the landing, never while in the air; out over
  0.45 s), and a shut glow waits out the longest life of what it threw before it goes.
- **What one costs is what it costs unseen**: seen inside 110 studs and inside the view (plus 12 degrees) or within 18
  studs; unseen, it is its shaft only and writes nothing.
- Refused, do not build again: a soft pool or a flare at the shaft's foot (the shaft simply stands on the floor), a
  ring on the floor, being pinched shut in 0.14 s, a PointLight on each thing.

## 12. Opening seals (Meteor, shipped)

A loot opening from the earlier game (2026-10-10): seals shot up, falling one at a time down shafts of their tier,
breaking open where they hit. Lost: Hatch, Halo, Totem (Meteor won on being new). The lessons for any reveal:

- **A beat with nothing in front of the player reads as a fault**: something stands up in front within a tenth of a
  second, the press is answered on its first frame (a kick and an FOV punch), and the eye and feet are held until the
  payoff is over.
- **Throw it where there is room**: the first of several bearings off the player's facing with no hit out to its reach
  and floor under it. **Look for the floor low** (3.5 over to 3.5 under): from 10 studs up a seal stood on a branch.
- **No words over what comes out**: a name card was refused on sight. **What is in the hands gets out of the way.**
- **A mark is one Beam, not a ground light per thing** (ten full glows on the press frame were ~400 instances). One
  light moved to each impact and left to decay.
- **Blur and desaturation stay off on a reveal**: they smear the things shown and wash out the rarity colours.

## 13. Runes: on a body, and on the thing they are set in (built, unjudged)

Status effects from the earlier game (2026-10-11). Code and kit are gone from this repo;
`GlobalClient/Utils/lightningFx` cites this section for its drawn lightning. The lessons:

- **One element, one colour no other is near**: lightning blue could not be told from frost and shatter, so Tesla went
  yellow.
- **Draw round a weapon's SURFACE, not its line**: arcs a fixed distance off the line went through the gun's parts.
  Measure the outline once per kind of weapon with rays cast in toward the line (20 directions at 13 slices, against
  its own parts with `CanQuery` on for that one measure).
- **A thing drawn in pieces is ONE picture along every piece**: a gradient along each Beam's own length restarted at
  every piece, and flat ribbons notch where they bend. Never put a gradient along a piece of something drawn in pieces.
- **Lightning is drawn into the picture, never built from Beams joined in code**: five tries (straight, fat, thin
  forked, a hundred small bends) all read as sticks or squares; every reference was a drawn bolt swapped picture to
  picture, drawn whole and stretched over a strand, never tiled along it (section 54). **Fade both ends of a drawn
  strip**, in the picture and on the Beam, or its start and stop show.
- **An aura on a blade is wisps LOCKED to it, each layer twice** (small and bright in front, big and faint behind).
  Locked to the line, a wisp climbs ALONG it, which is up a blade but sideways down a level barrel: a look must differ
  in how it MOVES, not only in colour, on every kind of thing it goes on.
- **Size anything on a held weapon for first person**: what looked right from outside must still stand well a hand from
  the eye.
- **A big landing's reference**: a 60-stud flash for 0.05 s, shock rings 19.5 to 26 studs in 0.1 s, stars thrown at 35
  to 65 with Drag 5 so they burst out and stop dead, crescents and a crack flat on the floor.
- **A VelocityParallel sprite is laid with its picture's RIGHT side along the flight** (drawn pointing up, rising
  streaks came out as bars across the blade). Section 25 has the Squash rule.
- **Loud arrival, quiet stay**: every reference spends its particles on the moment a status lands and keeps the
  lasting sign cheap (Megabonk's hit: four layers, 20 to 35 particles, all dead in 0.9 s, no light).
- **Tintable pixel art**: three lightness tones (1.0, 0.84, 0.62) lit from above-left, white under clear texels. A mark
  that must read on a bright day is a stroke inside a rim at low `LightEmission`, not an additive glow.
- **An emitter cloned into a PART emits across the part's box**; `ShapeStyle` Surface puts it on the faces (rime on a
  body with no bone). `LockedToPart` with a Lifetime set per emit stands a particle on a body exactly as long as a state
  lasts; `Emitter:Clear()` takes it off early.
- **A body's Head bone is its neck, not its head**: place head marks from each head's measured box, not off the bone.
- **An emitter has no pull toward a point** ("drawn inward" cannot be authored); a free particle's `Acceleration` is
  world space, so "rises" holds however a blade turns (a locked one's is not: section 6).
- **Two emitters that must be sized apart cannot share one** (a flare resized the flames already in the air).
- **Keep effect parts OUT of a model** other code walks (visibility, copies) and weld them from a folder; a client part
  welded to a replicated thing needs its own exit on the host's `AncestryChanged`. Keep a dress and switch it off; do
  not rebuild it on every draw.
- **A blade's Trail going `Enabled` is a free swing signal** on every client.

## 14. The cauldron and the orrery (built, unjudged)

Crafting stations from the earlier game (2026-10-16). The user's rules from two rounds, for any station or payout:

- **Pay out in the game's own coins and shards**, never a lookalike part.
- **Never resize a thing to throw it or show it**: it leaves the hands at its own size.
- **A station sleeps and wakes with the world's life**, and sleeping plays the wake backward.
- **At a station the player does nothing else**: feet held, hands taken.
- **An offline preview steps its pieces exactly as the game does**: the first preview never stepped the orrery's rings
  and the user saw it without them.
- **Light that leaves is drawn in, never cut**: destroying a model killed its rays mid-air; it pulls them in over 0.5 s
  and goes once the light is home.
- **A tile built once for its key carries what is in it in the key**: a socket keyed by place alone kept drawing open.

## 15. Anime Zombie Survival: the enemy bursts are ANIME, not pixel (built 2026-10-23, colours 2026-10-24, unjudged)

The anime bursts (`AnimeHit`, `AnimeOverkill`, `AnimeVanish`) are gone: enemy bursts are `ReplicatedStorage.Effects.
EnemyFx` (`GlobalClient/Utils/enemyImpacts`, made by `Assets/effects/enemy`, its README). Their sprites are still in
`Assets/effects/anime/` (ids in `images.json`; the kill coins use `flare` and `streak`, section 16). What stays:

- **Colour is chosen against the MAP, by measurement.** The pixel kit's gold blended into sand. `Assets/effects/anime/
  measure_contrast.py` prints the CIELAB difference between a particle drawn over each floor and the bare floor (under
  ~25 blends in). Fully additive gold scored 24 on sand; violet at a quarter additive 80-100 on sand and at least 59
  everywhere; the light mode was half the problem and the hue the other half. **Run it with the map's floors before
  choosing any effect colour for a new map.** The ground warnings' magenta-red and the hits' violet were picked this
  way (section 16; DamageNumbersController's overkill colour follows the overkill burst).
- **Light at a quarter additive** (LightEmission 0.25) on bright floors: fully additive light clamps toward white and
  vanishes (every hue about 15 on concrete at 1). Keep Brightness near 1.2 (a violet pushed past the clamp turns
  pastel); a white-hot centre is its own small layer in front.
- **Two hues out of one tint**: a sprite with a core at lightness 1 and a body at 0.62, at Brightness 1.4, draws a
  pink-white core in a magenta body.
- **Flat white sticker shapes lost** (spiky stars, a crescent, a cel cloud): "too cartoonish". Anime light is a hairline
  ray and a white-hot core in a soft bloom. Do not bring the stars back.
- **A kill's burst bigger than a hit's read as the effects "scaling with how much health the zombie has left"**; the big
  one is the overkill (a blow worth 4x max health, decided on the server, `EnemiesService.OVERKILL_DAMAGE_RATIO`, since
  only it knows the scaled max health).
- **Pool bursts as a ring of copies under `Workspace.Terrain`** (an attachment's Position is its world position there,
  no host part to move), each copy keeping its emitters, counts and authored Sizes in parallel arrays built once, held
  for its template's longest Lifetime; if the next copy is busy every copy is, and the burst is skipped. Cap bursts a
  frame, hits apart from kills, so a volley's hits never starve its kills; rewrite Size sequences only when a body's
  size step changes.

### Checking it in this place: what cost a round

- **Look offline**: film it with ror (section 25), or composite each tinted sprite as its template draws it (colour x
  Brightness, clamped; LightEmission between over and add) onto the map's floor colours. Keep such a script beside the
  art in `Assets/`: the scratchpad is wiped between sessions.
- **A kill event goes only to the body's AOI subscribers**: a server test that hears nothing may have killed bodies
  nobody was shown. Spawn them on the floor (a body under it is removed by `OnFellOut` within a second), wait out the
  spawn immunity (`Components.Immunity`) before `Damage`, and wrap the kill fires inside the same server call.
- **The console can be driven from a probe**: `require(ReplicatedStorage.Packages.conch).execute("nav stats")`.

## 16. Kill coins: thrown, hung, pulled in (built 2026-10-24, unjudged)

`Client/Controllers/CoinsController.luau`, the flight in `Client/Utils/coinFlight.luau`, flown headless by
`tools/lune/coins.luau`. Section 11's launch, hang and pull, for a stream of small things; the numbers are in the code.

- **The pull is a magnet, not a timed curve.** A curve over a fixed time made a coin WAIT when the player walked toward
  it ("it looks strange"). The coin is steered at the chest THIS frame at a speed that only grows (`PULL_ACCEL`), with a
  turn rate that grows so it bends into a lock without orbiting; within `NEAR_STUDS` the hang is cut short.
- **It arcs OVER the crowd** (straight in, the coins were lost in the zombies): the pull aims `ARC_SHARE` of the ground
  left above the player and leaves already rising, so the aim sinks into the chest as it closes. At least 6.7 studs up
  over the crowd (a head is at 5.1).
- **Thrown AWAY from him** over a 200-degree fan, the pull carrying on that way a share of the trip before it turns.
- **The landings are placed** on closing gaps, so a kill pays out as a rattle speeding up; landings closer than 0.45 s
  climb 1% in pitch a step (the user's number), up to 14 steps.
- **The Gold lands with the coins**: the HUD shows Gold minus `CoinsController.PendingGold`, each landing ticking its
  share on. The server fires a kill's Gold and Coins together.
- **Colour is amber at a quarter additive** (39 on sand; the old gold at full additive scored 17). The trail is two
  FaceCamera Trails (a white-hot core in an amber glow) so the tumble cannot twist them. **The landing has NO effect of
  its own**: a ring closing on the chest was cut ("an effect on his head that does not read as the coins"). The trail,
  the sound and the counter's tick are the arrival.
- **A landed coin is hidden and kept `RETIRE_SECONDS`** so its trail fades where it was; Trails are cleared and enabled
  only after the coin is placed, or they draw a ribbon from the parking spot.

## 16. Ground warnings: on the floor that gets hit, every shape one language (built 2026-10-24, unjudged)

`TelegraphController` (client), `TelegraphCore` (both sides), `EnemyAttacksService` (server); the look is
`GlobalClient/Utils/floorWarning` (which player warnings share) and what it throws `Client/Utils/telegraphFx`; textures
in `Assets/effects/telegraphs/` (its README).

**The bug it fixed: a warning was one flat disc at the caster's height**, so a slam on the ground hurt a player on a
5-stud deck while its disc lay hidden under the deck, and a disc reaching a stair cut through the treads. Roblox has no
projected decal, so a warning is flat pieces laid on exactly the floors it covers. WildStar's telegraphs are the
reference for readable ground AoE: a border, a background and a FILL whose growth is the timer, one shape language
everywhere; its players' complaints were edges they could not judge and overlaps.

- **What it covers is a FLOOD, not a height band**: from the nav node under the centre, over links whose step is at most
  `ArenaCore.MAX_STEP` and whose cell touches the shape, capped at `TelegraphCore.HEIGHT`. It runs up a stair, stops at
  a wall, never climbs onto a deck or drops off one. The server hits feet whose node is in it and whose point is in the
  shape; the client draws on the same nodes from its own bake (the arena is Persistent, so a streaming client holds all
  of it). `tools/lune/sim.luau` checks the cases.
- **Pieces, not one part, and as few as the floor allows**: the extent is cut into cells, and from each a rectangle
  grows in all four directions over cells at that height (within 0.3) or outside the shape, so on open ground a warning
  is ONE piece and every seam is a real wall, step or ledge. A first cut that merged only right and down was rejected
  on sight: "torn to pieces". Each piece is a Part with a Top Texture showing its slice by `StudsPerTile` and
  `OffsetStuds`. **A Texture tiles**: no piece is ever wider than the picture it shows.
- **A warning lies on what is SEEN, not on what is walked**: thin flat trim (CanQuery off, laid over the walk slab) is
  invisible to the nav grid, so the client's bake stamps it onto its nodes (`skin`) and the pieces sit on top. Hitting
  still uses the walk floor.
- **The colour is measured** (section 15): magenta-red brightened past 1 through the Texture's `Color3` (red scores 13
  on the red track and vanishes; violet is the hits'). A dark stroke drawn into the rim no tint can wash out; the fill
  is densest at the edge, where the boundary is read; the sweep's wash 0.44 opaque (0.30 was too faint). **A boss's
  warnings are purple** (the user's, so the heavier hit reads apart; a deltaE of 30 from magenta-red on every floor) and
  throb deeper.
- **Two warnings of one class never land on each other** (`enemiesUpdate`'s `isAreaTaken`, `TelegraphCore.IsOnTopOf`):
  an ordinary enemy whose warning would stack on another still winding up waits and tries each tick. Stacked warnings
  read as one and hide the second hit (68 of 89 such starts stacked in the sim before, none after). A boss's are a class
  of their own.
- **The motion**: lands 18% too big and settles in 0.14 s; the glow pulses from 1.5 Hz to 7 Hz as the hit nears; the
  last 0.18 s heats toward white; the sweep fills linearly from the anchor so it is FULL exactly when the hit lands; the
  hit is a white-hot flash; a warning taken back greys out in 0.22 s, so a cancel never reads as a hit. **A fill means
  "this lands when it is full"**: a shockwave shows its outline alone, then its front rolls out as the fill, and the
  front is what hurts (filled, then rolled, it read as a circle that did nothing, then a second that hurt). **A blow that
  runs down a line** (the Red Queen's lane, 2026-12-24) fills it as any, white for 0.14 s as it comes in, then wipes it
  away under it from its near end in its own colour: one shape, never several end to end, and what is drawn still hurts.
- **Shapes are data** (a Slam's `Shape`: `Circle`, `Cone` 60/90/120, `Line` with `Width`; Explode a circle, Shockwave a
  ring); an angle with no texture snaps to the nearest on both sides (`TelegraphCore.ConeAngle`). Explode resolves at
  its warning, not where its body was knocked to: the warning is the hitbox.
- **Cost**: a warning builds once (the worst, an r40 shockwave, 3.3 ms), then writes a few Texture properties a piece a
  frame; pieces are pooled.
- **How a Top-face Texture lays its picture** (undocumented; two guesses from screenshots were both wrong): **anchored
  at the part's +X +Z corner, U runs toward -X, V toward -Z, and OffsetStuds adds**, so the picture's top is the part's
  +Z. `Assets/effects/telegraphs/check_mapping.py` simulates it; run it after touching `floorWarning.MapTexture`. **When
  an engine fact cannot be looked up, build a row of numbered candidates and ask which is right**: one round, where
  guessing took two and was wrong both times.

## 17. Last Wave: the Aura's pulse (built 2026-11-09, pixel style picked 2026-11-09)

A pulse round the player on a ground disc (Ballarc `AuraClient.luau`, kit `Assets/effects/aura/`). The lessons:

- **A particle's `Size` is HALF its drawn width.** A ring of Size 20.6 drew 41 studs across ("the shockwave is outside
  the aura ring"). Author flat sprites at Size 0.5 for a 1-stud diameter and multiply by the diameter drawn.
- **Keep the texel grid one size across a kit**: a sprite drawn over a 64-texel disc uses 64-texel frames at the
  disc's size; sheets that reach past it are bigger so their texel stays within 20%.
- **Pixel motion is drawn, never done by resizing or fading**: a growing particle grows its texels and an alpha fade is
  not pixel art, so a ring rolls out over a one-shot flipbook at a fixed Size and endings break up through a dither.
- **Layers with one job each**: a ring that lands on the rim, a fill flash (the HIT), sparks off the rim a beat later,
  motes rising after so it does not end on the frame it lands.
- **Scale with the stat as drawn**: flat pieces with the diameter, thrown things (size and speed) with its square root,
  counts per stud of diameter.
- **A single sprite that IS the effect is emitted as `Emit(1)` past a settings gate**, never through a helper that
  rounds a scaled 1 (at 50% particles half the pulses drew no ring).
- **Tints are not pure colours**: a pure red has no green or blue for Brightness to push, so its core never burns pale
  (use 255, 64, 46).

## 18. Last Wave: the Aura's four abilities (built 2026-11-09; Slam, Field, Echo, Collapse picked; unseen by an agent)

Ballarc `AuraAbilityFx.luau`. The lessons:

- **An ability is a list of beats** (a layer, when, where, how big, the tint); a variant is another list over the same
  layers, so two per ability cost a few lines each.
- **Match the server's numbers, not the description**: the sweep's front travels at the server's even speed and lands on
  its edge at the frame the hit does; everything the server stretches by a duration stat, the beats stretch too.
- **Where a beat lives follows what the server does there**: on the player for what the server centres on them, fixed
  where cast for what it pins there, fixed where the player stood for what it holds there. "Should everything ride the
  aura?": a world-fixed beat is there because the damage is; moving the visual alone would lie.
- **Rising layers use a Box, never a Disc**: a box emits straight along its `EmissionDirection`; a Disc's plane and
  direction are undocumented.
- **Radial things are drawn into the sheet** (speed lines, field lines), not thrown as particles: one flat particle,
  exact, no question of which way a shape emits.
- **A loop the length of an ability is ONE particle** with a looping flipbook and the ability's lifetime, cleared with
  `ParticleEmitter:Clear()`.
- **A dome is a low-poly shell** (an 80-face icosphere, each face its own normal so it lights in flat facets, 45%
  see-through), stepping in size and fade 12 times a second, out of the world between uses. A `.glb` uploads as a
  Model (`content_type = "model/gltf-binary"`). A scrolling `Texture` dresses it (`OffsetStudsV` a whole texel at a
  time; `Color3` above 1 brightens a Texture as it does a Decal).
- **Game time**: every timer an effect runs from its own Heartbeat multiplies dt by `TimeCore.TimeScale`, so a pause or
  slow motion holds it in step with the server; a sustained emitter takes `ParticleEmitter.TimeScale` from it.
- **A weapon-opacity setting covers its effects too**: `1 - (1 - base) x opacity` on each layer's authored
  Transparency, rebuilt only when the setting changes.

### Resonance's ring (2026-11-16, built, unseen by the user)

An ability that was close to invisible (a chance per hit to share damage, nothing on screen) became a ring out to 1.5
times the aura's damage radius on every pulse. Its art says exactly that: **the echo is drawn to the server's ring, not
the disc**, it is emitted as the pulse's ring lands on the rim so the pulse reads as one wave carrying past, its tines
point back in from the reach (section 6), and its sound (`AuraResonanceRing`, Sounds.md) lands with the echo's front,
not its emit. Server cost, measured with 1,000 enemies: one extra radius query and one batched damage call a pulse.

### Scrolling Textures on many things (the enemy telegraph question)

A `Texture` is one extra textured draw per face, and scrolling it is a Lua write to `OffsetStudsU/V` per Texture per
step: nothing on one shell, and what counts for warnings is how many are on screen at once. Not measured at hundreds.
Where many must animate at once, keep the motion off Lua: a `ParticleEmitter` flipbook, or a `Beam` with
`TextureSpeed`. A Texture that does not scroll costs what a Decal does.

## 19. Last Wave: the Revolver (built 2026-11-09, picked the same day; the gather picked 2026-11-12)

Ballarc `RevolverFx.luau`, kit `Assets/effects/revolver/`; its motion is Animations.md 15. The lessons:

- **Nothing is drawn inside the gun**: the muzzle attachment sits inside the barrel's end, so a sprite centred on it is
  half inside the mesh. Lead every muzzle sprite out along the shot and give muzzle templates a ZOffset (2.5 to 3).
- **Shot kinds are tints**, and two kinds up together get a third colour of their own (the user's idea).
- **Camera: a recoil spring, not shakes** (the shakes were "a little bit insane"): `CameraController.AddRecoil`, a
  spring that moves only the rendered camera, so the aim never moves. A shot's kick (Up 5, Side 2.5 with a rolled sign,
  Freq 27, Damp 0.5) peaks at 0.10 stud 45 ms after the shot, about half a degree at a 12.5-stud zoom. Old Perlin shakes
  up to 9 moved the whole view several studs and read as the aim being thrown.
- **A bullet is a Beam between two attachments**, its texture stretched once tail to head, not a Trail (a Trail smears
  and is off any texel grid).
- **Measure the rig; never assume the Handle looks down the barrel**: the muzzle sat off the Handle with an offset and a
  50-degree roll, and "point the Handle down the aim" left the barrel and the ray beside the line. Solve the pose from
  the rig: `Part1 = Part0 * C0 * Transform * C1^-1`, the attachment rigid on Part1.
- **`AlwaysOnTop` draws through the wielder**: move a sprite out past the mesh and let it depth-test.
- **A charge's gather comes in from a RING square to the aim** (so behind the wielder it faces the camera and every
  streak crosses the screen at full length; a sphere of streaks read as "the same place"), on the golden angle, creeping
  outside and whipping in (`1 - t^2.4`), only enough streaks to draw the circle, **timed to the release**: a streak that
  could not land by then is not launched, so the shot's flash never cuts the last ones in half.
- **A ray holds long enough to read, then tears away**: held for its whole 5.7 s sweep it read as damage still being
  dealt; 0.4 s vanished in a swarm; 1.1 s, then its tail tears down the line to a lance. It ends in a break-up (segments
  going out in a scattered order, each throwing sparks), never a cut.
- **Side bands close, they do not vanish** (unparented, they went "on a snap"): eaten from the outside in, in hard
  steps, every texel keeping its size.
- **An ult's release earns the biggest kit**: the server's blast radius drawn as a wave as wide as the hit, a flash,
  sparks out on bearings, a floor light stepping out (the flash palette allows it), and the sound at the feet.
- **The gun holds still through the ult** (it "still goes to the sides that is shooting, making it lose the epic
  moment"): a shot during the ult fires (sound, muzzle, bullet) with no pose, kick or clip.
- **Budget**: rings of pooled attachments a burst template, a burst skipped when the next slot is busy; hits capped at 8
  a frame and skipped past 160 studs from the camera's focus (about 3 us a hit, measured). **A stepped piece writes only
  on its step** (a dozen properties), and shows and hides through one cached flag.
- **On the body**: body sprites under ~0.45 half-size vanish at the game's distance (section 25); a white birth at
  Brightness 2.2 on a small spark comes out a white streak.
- **A frame with an even number of texels has its centre BETWEEN texels** (15.5 in 32): draw every part on whole texels
  symmetric round it, or rounding shifts some half a texel ("a little at the top left"). Check the mask against its own
  mirror before uploading.

## 20. Last Wave: the Boots (built 2026-11-10, picked 2026-11-10; unseen by an agent)

Ballarc `BootsFx.luau`, kit `Assets/effects/boots/`. The lessons:

- **The user combines picks** ("Gale shows more in the ground... but I also like the little effects of Comet"): offer
  each piece's candidates so two can be layered.
- **An ability that takes over the player's own movement does not fit a weapon about movement**: a teleport between
  enemies was replaced by a tear the player draws by running (the run decides the shape).
- **Both sides draw the same shape from one shared record, with no network event**: a shared module records the path
  (a point every 2.5 studs, a teleport breaking it) and times the eruption; server and client each run it off the
  ability's own edges, so the drawing runs in step with the hits.
- **A danger to enemies is drawn as wide as it hits** and pulses while open (section 3's rule, the other way).
- **Sizes follow the server**; thrown things grow with the square root of the radius.
- **An effect module steps itself** on one Heartbeat on game time, connected only while something runs, so nothing
  steps it twice.
- **Every flat piece lies on the floor under it** (section 6), one raycast a piece; checked on slope parts to four
  decimals of the normal.

## 21. Last Wave: the Shovel (built 2026-11-10, picked 2026-11-11; abilities made lines; footprint Furrow; unseen by an agent)

Ballarc `ShovelFx.luau`, kit `Assets/effects/shovel/`. The lessons:

- **A look is chosen with its art, not its motion** (section 1): a plain sprite flashed and shut lost ("it doesn't have
  any animations and it disappears in a snap"), then the same sprite moved four ways lost ("I want the actual vfx
  variants to look different, not only the animations"); the third round's candidates differed in what they drew.
- **Every hit shows its shape** ("the shovels attack in a rectangle and the effects of the basic attack are a circle"):
  lay the hit's exact footprint and keep the burst inside it.
- **Many hits that overlap at the wielder pile their drawings there**: thin the sprite toward the wielder and draw each
  from where it stops overlapping its neighbours (`width / 2 / tan(pi / count)` out, capped at half its far end). The
  hit is unchanged; the drawing leaves out what every copy shares.
- **Growth with a size stat**: spikes, spacing and sway grow with the square root (they "are too big" grown with the
  width); the line itself takes the real width. A model may grow slower than its hit (the shovel model with the square
  root of the scale).
- **A fade on a colour brightened past white does not read**: two transparency steps looked fully open and it snapped
  off; it shrinks (85% narrower) as it fades, in five steps.
- **Coast to a stop** (section 6): a spin slows at a steady rate to the next formation slot, checked in lune over 1000
  stop times.
- **An ult's colour takes over the kit** ("the ultimate changes to purple"): every other ability draws in its colour
  while it is up, a running one recoloured on the spot; dirt and rock keep theirs.
- **The blow lands on the slam frame, not on the event.**
- **A model whose template is authored at scale 2** sank into the floor as it grew: lift it by the growth, reading the
  depth off the template divided by its own scale (section 6).
- **ror previews before any upload changed**: embers at Brightness 2.2 came out white streaks (1.5 keeps them orange),
  lifted clods over ~1 stud at 8 a second hid the body (half the size, 5 a second).

## 22. Last Wave: the Yo-Yo (built 2026-11-11, liked the same day; sounds picked; unseen by an agent)

Ballarc `YoYoFx.luau` (the rig and the effects), kit `Assets/effects/yoyo/`. Liked ("Good, I like it"); Animations.md
cites it as the bar for motion: every path blends, nothing snaps, every beat has its own move. The lessons:

- **A recall whips home from where the thing is drawn**, accelerating, and a stop edge that also runs the cast's
  function must draw nothing (the hooks fire on both edges, and it snapped them twice).
- **Every change of path blends** (0.2 s ease-out from where it was last drawn): a throw cut short, an ability starting
  mid-throw or ending, a revive.
- **An ult the camera cannot see is invisible**: it floated ~36 studs up, off the top of the follow camera. Place it
  where the camera looks and measure it on screen.
- **Know what a part is**: the yo-yo's Handle is the top of its string, the body a string's length under it, so
  anything placed "at the Handle" was off.
- **One formula for what is hit and what is drawn**, in a shared module both sides read: a width copied five times
  drifts, and the drawing shows a width the server does not hit.
- **Per-frame writes only on change**: in a per-frame step, an Instance write that usually repeats its last value is
  compared first.
- **A pause freezes game-time effects**: a solo playtest's level-up choice paused `TimeCore` and the rig froze. Count
  `Step` calls before suspecting the code.
- **Beat sounds play from the effect on the frame the beat is drawn**, above the particle gates, so they land with
  particles off.

### The Yo-Yo on the body (2026-11-12, unjudged)

- **An ult earns a flash and a light**; it comes back every 80 s. Two kits must not wear the same ring: a ring round the
  waist has the kit's own art.
- **One ending for every way the thing goes** (home, dropped on a down, recast, weapon removed): one function ends the
  body's marks.
- **A cached joint offset is only good at the scale it was read**: `Model:ScaleTo` stretches every weld and Motor6D, so
  an offset cached at scale 1 drew the colossal ~27 studs from its point. Cache per scale unit or re-read after a
  rescale.
- **An optimization pass needs the same in-game check as the feature it touches**: the colossal was measured on screen
  before the cache and never after.
- ror: white for 30% of a spark's life read as white streaks; white for the first 15% at Brightness 1.4 kept the tint.

### Counterweight under Around the World: the orbits swell (2026-11-16, built, unseen, unplayed)

An ability cast inside another used to do nothing until the other ended; it became the same ability inside the other
(the orbits swing out to twice their ring and back over one lap). **A combination is no stronger than the two
abilities on their own**, and its curve is the throw's own (one parabola, `1 + (2 - 1) x 4p(1 - p)`, read by both
sides).

### Tether as a pluck (2026-11-16, built, unseen, unplayed)

**An ability that promises what the weapon already does is redesigned, not redrawn**: a buff that only widened what the
basic throw already hit became one pluck (yanked taut, a wave running down each string at 250 studs a second, everything
on it hit once and stunned). New art is the next step only if the reused pieces read as another ability's.

## 23. Last Wave: the Greatshield (built 2026-11-11, looks picked the same day; the Jaws unseen by an agent)

Ballarc `GreatshieldFx.luau`, kit `Assets/effects/greatshield/`. The lessons:

- **A thing that flies with a held piece is placed in its frame from the joint just written** (`Part0 * C0 *
  Transform`): reading the Handle's CFrame is a frame behind at a lunge. (The maw "in front of the shield flying with
  the same rotation as the shield, like the Q of Warwick".)
- **An effect on a skinned seam is measured from the mesh's skin weights, not guessed from bone pivots**: in a
  playtest, `AssetService:CreateEditableMeshAsync(Content.fromUri(meshId))`, each vertex's heaviest bone
  (`GetVertexBones` / `GetVertexBoneWeights`), positions times `Size / GetSize()` round `GetCenter()`. The maw had sat
  "a little bit up" from where the halves really meet.
- **Sprites on parts can go on the Front face as SurfaceGuis**, a strip's frame by `ImageRectOffset` in pixels:
  no guess about a face's texture axes (section 16 has the Top-face mapping). `LightInfluence 0` and `Brightness` make
  them glow like particles.
- **Every piece is drawn at the server's numbers** (each radius and width named after its constant).
- **A speed read from one frame's movement flickers**: above 60 fps some frames see no physics step, so speed read 0 and
  the light and rates blinked. Ease the measured velocity (0.12 s) before driving a look from it.
- **A purely visual question about where things are needs no network event** when the client already holds the
  positions (rams found against the client's own enemy positions, counted at the server's rehit interval).
- **Steps land on the run loop's feet**: the loop's phase is distance times its cycles per stud, and a foot plants at
  fixed phases read off the clip, so a step's sound and dirt land at any speed.
- **Nothing in the floor, every tilt kept**: lift the posed piece by what its lowest corner would sink ("if you cannot
  fix it without making the shield be straight then leave as it is").

### Review round (2026-11-12): the Charge's forcefield, the Bite's snap, nothing in the floor (unjudged)

The fixes are folded into the list above (eased speed, the forcefield as upright strips on an arc solid in the middle
and see-through at the ends, client-found rams, steps on the feet, the lift). The bite's snap: a long four-point flare
where the fangs meet, holding two frames full then drawing in, sparks out and a ring breaking up, the fangs flashing
white as they meet.

## 24. Last Wave: the Mortar Hat (built 2026-11-11; sounds picked; looks picked 2026-11-12: Fuse, Dome)

Ballarc `MortarHatFx.luau`, kit `Assets/effects/mortarhat/`. The lessons:

- **The big finish must always happen** ("the actual last big bomb never appears, probably because everything is
  already dead"): with no target it falls on screen ahead of the wielder. The client is told which shell is the last
  (a flag on the event), and it falls longer so its warning reads.
- **Draw a fall from a height the camera sees** (90 studs, falling `inQuad`, landing when the server's does), not the
  server's 200.
- **A projectile that can burst early on anything has no mark waiting on the floor** ("anything can happen in between
  and maybe it goes into a bee and explodes there... maybe the expectancy of when it is going to land or explode is
  better"): the shell blinks faster and bigger as it nears its end. A reticle and then a shadow under it were built and
  removed: a floor mark reads as a second thing to watch.
- **Don't point a Beam's texture without a look**: falling arrows on a wrapped Beam came out sideways twice. A
  camera-facing particle draws upright, so a chevron drawn pointing down the image points at the floor from any camera.
- **No two burns alike** (section 8.8): four scorch sheets with different art, a quarter turn written on the slot before
  the emit, a size within 15%.
- **Nothing flat in mid-air**: the floor sheets are drawn only on a floor found; a burst on a flyer is a standing burst.
- **The 2D sheet read as flat on a 3D blast**: a standing fireball and a shockwave shell over the floor sheet.
- **A solo playtest pauses on choices** (game time stops, and a server-side skip did not unpause the client): a probe
  that must watch game-time effects clears the client's pauses each frame (Ballarc's `TimeCore.ResetAllPauses`).

### The Mortar Hat on the body (2026-11-12, unjudged)

- **A contrast layer under a glowing cloud**: the same sheet unlit (LightEmission 0, Brightness 1) in a deep tone, a
  little bigger and behind, keeps a dark rim on bright grass.
- **A buff that comes round every 18-20 s gets a sprite flare at the source, not a body flash** (the user rejected a
  body flash on a buff of that class).

## 25. Seeing an effect offline (ror, ree, rur) and what the reference pack taught (2026-11-12)

### The tools (installed 2026-11-12, upgraded 2026-11-20)

`ror` (models and effects to PNGs and MP4 on the GPU), `ree` (Luau against an emulated engine), `rur-native` (Roblox
UI),
GPL-3.0 Linux releases from Anime-Vanguards. Binaries in `~/.local/bin`; source and docs in
`~/.local/share/roblox-tools/<repo>`, checked out at the installed release tag (read `docs/` there before guessing a
flag; `main` documents flags the binaries may not have). They read files; they never run Studio. Setup (content
folder variables, group-owned images, no cookie) is CLAUDE.md, "Seeing effects and UI offline".

- **Upgrading**: download the release zip, check its sha256 against the release page, replace the binary, `git checkout
  <tag>` the clone. Flags change between releases (rur's output folder is `--dir`). **An unknown flag is not always an
  error**: ree 0.7.0 accepts `--rojo` and mounts nothing, so "GlobalShared is not a valid member" means the mount did
  not happen; use `--roots` or `--mount`.
- **Group-owned images 403**: write the preview with each id swapped for its local PNG path (a kit's `images.json` maps
  names to ids, the PNG beside it), or set `ROBLOX_ASSET_DELIVERY_API_KEY` (an Open Cloud key with
  `legacy-asset:manage`).
- **Previewing a template before it is uploaded**: build a small scene around the kit generator's own emitters and a
  stand-in body, then `ror video scene.rbxmx --playback scene.json --duration 2 --camera
  '{"mode":"lookAt","eye":[14,12,18],"target":[0,3,0],"fov":50}' --out <dir>`; read `<dir>/sheet.png` (12 moments with
  particle counts) and cut a closer strip from `video.mp4` with ffmpeg.
  - A playback must switch emitters on (`{"at": 0, "target": "BuffBox", "enabled": true}`), or the summary warns "no
    frame drew a particle". `motion` moves a part and everything under it.
  - ror draws Highlights, PointLights on the floor, bloom and ColorCorrection; not Terrain.
  - Negative CLI numbers need `=` (`--pitch=-15`). Prefer `--camera` lookAt over `--yaw/--pitch`.
  - The summary's `lint` (linear fades, frozen clouds, duplicate textures) and `frameStats` (near-white pixels a frame)
    are a free second opinion on blown-out effects.
- **Reading a place or model's numbers**: Lune 0.10.4 fails on recent files ("Property Attachment.Tags should be
  SharedString"). `ree run --harness dump.luau --seconds 0.1 --offline --mount "ReplicatedStorage/Fx=<file>.rbxm"`
  mounts a `.rbxm` for a harness to walk; for a `.rbxl`, strip its `Tags` PROP chunks first
  (`../Ballarc/tools/vfx/striptags.luau`, with `dump.luau` and `dump_harness.luau` beside it).

### A clip to show, and where ree and ror are not the engine (2026-11-25, the T-Rex's death and shield)

**The one that cost a playtest (2026-11-27): ree and ror spawn an emitter's particles the moment `Emit` is called, the
engine once a frame where the attachment then is.** One emitter moved and fired at four feet draws four bursts in every
preview and one in the game. Section 44 has the rule and `kitLayers`.

Asked for "a video of X with its effects and sounds", the user wants one clip: **no label, no title card, every sound
the game plays on it**, the moment and nothing round it. Where a player is part of the moment, film from where the
player stands and leave the body out (a stand-in avatar was asked to go): shots come in from off screen, and enemies
that chase the player come toward the camera.

- **The T-Rex's**: `sh Assets/effects/trex/preview.sh <move>` writes `preview/<move>/sound.mp4`;
  `sh Assets/effects/trex/preview_shield.sh` writes `preview/shield/shield.mp4` (the kit's README has the files).
- **The pattern, for any kit**: the scene runs the game's own modules with `GlobalShared/Core` mounted on
  `Assets/effects/trex/preview_stubs` (its SoundsCore logs `SND <flat|3d>|<group>|<name>|<x,y,z>|<scale>` for every
  sound asked for, so hits, kills, casings and landings come out without listing them); `fix_playback.py` fixes the
  pooled parts' jumps; ror films the corrected recording; `mix_sounds.py` lays the sounds from the in-game bank. A
  preview needing several kits mounts one `Effects` built by `merge_effects.py`.
- **Film again without running again**: `ror video <out>/record/scene.rbxm --playback <playback.json> --camera ...
  --start ... --duration ...` takes seconds; a close look at one moment is a still (`ror render ... --time 3.7`). A
  scene's `print`s are in `record/events.json` with their times.
- **Levels come from `tools/sounds/Sounds.txt`** (the bank after the fight mix), never a review's `shipped.json` (1-2
  dB under).
- **ror: a pooled part flashes in the sky for a frame**: a part parked 100,000 studs up is keyed once a frame with times
  rounded to 5 decimals and the video blends between keys, so a frame a hair short of its key draws it ~20 studs over
  its place. `fix_playback.py` moves each jump to the middle of its frame. Not a game bug.
- **ree: `GetExtentsSize` on a skinned enemy rig swaps Y and Z** (5.79, 1.74, 7.39): a lift from it buried guards 2.8
  studs and shot a ragdoll 40 studs up. Read the rig's MeshPart `Size`.
- **ree: the Animator writes every pose a clip has, every frame**, zero-Weight ones included (the R6 clips' `Root`),
  which the engine leaves alone. A `PreRender` write of `Root.Transform` still draws, but a read anywhere else gets the
  clip's pose: keep the placement in a variable. `RunService.PreAnimation` does fire in ree 0.7.0.
- **ree fires PreSimulation after the Animator**, as the engine does: a pose written there over a playing clip draws.
- **ror draws a Brick SpecialMesh's `Scale` in the wrong axes once its part is pitched** (yaw alone is right): judge a
  stretched mesh piece in the engine (`performance/optimization-2026-11-26/ror-mesh-axes.png`).
- **ror does not show VelocityParallel the engine's way** (a head right in ror pointed sideways in game): check a
  VelocityParallel sprite's direction in a playtest.
- **A `ror render` still runs the scene live; `ror video` plays its recording back.** Judge motion and placement on the
  video: a still once looked right while the video did not.
- **A still of a script draws no particles at its default `--time 0`** (no error), and kit templates are `Enabled =
  false` (they are thrown): a copy run on its Rate needs `Enabled = true` and the still `--time 1`.
- **A number out of a ror film**: ror's log keeps only script errors, so a probe gathers its readings into one string
  and raises it on a thread of its own (`task.spawn(error, "MEASURE ...")`), then `grep -o 'MEASURE[^"]*' <out>.log`.
  Raise it before the film ends (`--start` and `--speed` move the scene's clock).
  `Assets/effects/whip/preview_whip.luau`'s `Context.Measure` is the example.
- **What a module costs, out of a film** (2026-12-17): `Context.WorkSeconds()` before and after the modules' calls and Steps,
  summed and `print`ed at the end (it lands in `record/events.json`). The same to 0.1 us run after run, so two versions on one
  recording compare. It is Luau only, none of the engine's drawing. The particles and their area come from the same record:
  `playback.json`'s `emit` actions (a pooled copy is named `Plough~4.Dust`: strip the `~4`, or half the film goes uncounted)
  times each template's life and Size squared.
- **A before and after needs its BEFORE frozen the day the new one goes in** (2026-12-17): the film took its old half from `src`,
  which by then was the new code on the old kit. The film sent and the numbers given were both wrong, and it did not look
  broken: 5% more particles where it was 19%. Copy the old modules out (`git show HEAD:<file>`) beside the recording, and look
  at the old half itself before quoting anything from it.
- **ree and ror do not read a mesh Roblox serves today** (`version 7.00`, 2026-12-17): a scene on freshly uploaded MeshIds hung for
  minutes with no error. Film the local `.mesh` files; uploaded pictures load with the key.
- **ror runs a flipbook at any `FlipbookFramerate`; the engine stops at 30** (section 105).
- **An enemy rig in ror**: its model id is in `Assets/models/Enemies/fbx/asset_ids.json`, its mesh id its MeshPart's
  `MeshContent`, its clips `Assets/animations/MonsterR6/` plus the ZombieR6 Idle; strip the Tags and point the mesh and
  texture at local files (the T-Rex README, "The rig in ror"). Place it as EnemiesController does: `Root.Transform = cf
  * lift`.
- **A ScreenGui in a ror film**: ror draws GUIs through rur only with `ROR_RUR` set to the roblox-ui-renderer checkout
  and `--no-service`. ree's viewport is 1920x1080 whatever ror films and `WorldToViewportPoint` projects into it, so
  film at 1920x1080. rur lays pixel offsets on its own canvas (about 1470 wide), so place by share of the screen
  (`UDim2.fromScale(x / 1920, y / 1080)`) and scale a label by 1 / 1.307.
- **ror's `--camera` only renders: the script's `Workspace.CurrentCamera` is ree's default one** (2026-11-30). Code that
  reads the camera while the scene runs is wrong in the film with no warning (a first-person flash came out ten times
  too big). Set the camera in the script to where `--camera` puts it.
- **An emitter out of view stops ageing what it emitted** (2026-12-05), in Roblox and in ror: a pooled copy moved off
  screen leaves its last particles hanging for good. A scene's ending clears what the fight left
  (`ParticleEmitter:Clear()` once nothing of it is in view); `playback.json` lists each emitter's bursts.
- **ror does not draw a ViewportFrame from a ree recording** (2026-12-05): judge a ViewportFrame's look in a playtest.

### What 27 open-source anime VFX packs do (4,778 emitters measured)

**Studied again, whole and with the videos watched, on 2026-12-05: section 68.** This first, numbers-only read of the
pack (`~/Downloads/VFX`) is kept for what was built from it:

- **The weight is ON the body, at body height, not on the floor**: every move wraps its caster (flames and sparks off a
  box round the body, spirals round the torso, a light at the chest lighting the floor round the feet); the floor gets
  a scorch or ring as a second layer. The user's critique, 2026-11-12: "they are all like in the ground".
- **A buff is a welded aura for its length**: several emitters on a box at the lower torso, 3.5 to 8 a second each,
  lifetime ~0.85 s, Drag ~4, Transparency in and out (1, 0.18 at the middle, 1), plus a light, switched off at the end
  and left to drain.
- **Bursts are many single-particle shots**: 94% of emitters are disabled and fired by EmitCount (mostly 1 or 2) with
  EmitDelay; lifetimes 0.1 to 0.6 s, sizes big, Brightness 10 to 40 with LightEmission 1, LightInfluence 0.
- **Contrast layers**: a dark trail (#26183d, LightEmission 0, Brightness 1) under the bright ones; some emitters use
  LightEmission -1/-2 to darken behind a glow. The bright reads because something dark sits under it.
- **The impact frame**: a ColorCorrection (Contrast 5, Saturation -1, Brightness 1) for one 1/16 s frame, then inverted
  (Contrast -5) for one more, then gone.
- **Hard steps inside a particle's life** (`0@0 0@0.2 1@0.2 0@0.2 ... 1@0.6`) make it flicker on and off.
- **Orientation does the shaping**: VelocityParallel for streaks, flames and slashes, VelocityPerpendicular for rings on
  the floor, FacingCamera only for glows and puffs. **VelocityParallel lays the picture's WIDTH along the flight**: a
  square or round picture streaks squashed wide (negative Squash); squashed tall it stands across the flight. Every kit
  got this wrong once (the Spider Queen's splinters, the Grenade Launcher's shrapnel, the Auto Shotgun's jets), so
  `emitter` in `Assets/effects/pistol/make_pistol_effects_rbxmx.py` refuses a positive Squash on VelocityParallel.
- **Camera**: a shake of `ShakeOnce(2.85, 25, 0, 0.45)` on a thrust; lights tweened down Quad Out in 0.2 to 0.4 s.

### Built from it (2026-11-12; seen in ror previews, not yet by the user in game)

Ballarc's `BodyFx` (a rig a buff kept on the body, flashes, the impact frame). The lessons:

- **A body rig is a hidden box written over the root each frame**, its emitters throwing out of its volume, wider than
  the body (3.6 x 4.6 x 3.6) with a ZOffset so nothing spawns inside the torso; on its end it stops throwing, its light
  steps out, and the part goes after the particles have drained.
- **A column of light that stands upright from any camera** is `FacingCameraWorldUp`.
- **A ring round the torso** is a flat sprite (VelocityPerpendicular off a tiny +Y speed, LockedToPart) on a slim box
  with no lean, its turn drawn into a looping flipbook started at random, never a random Rotation.
- **A kit that recolours its abilities recolours their auras too**; earth and rock keep their own colour.
- **Thrown things on a body stay small and few**: over ~1 stud or past ~5 a second round the torso hides the avatar.
  Under ~0.45 half-size they vanish at the game's distance. Body sprites sit between ~0.45 and ~0.55 half-size; a
  glint that winks can go to 1.
- **A player's outline is shared: an ability recolours it, never adds one**, as named layers that blend (Ballarc's
  `PlayerOutline`). Here a Highlight is the enemies' alone (CLAUDE.md), so a player's body reads its colour from its
  aura, not from an outline or a flash.
- **A probe waits on game time**: a solo playtest starts paused (TimeScale 0) and a pause freezes game-time effects
  mid-probe; count `Heartbeat dt * TimeCore.TimeScale`, or wait on `TimeCore.TimeScale > 0`.
- **Time a rising flash to the wind-up it fills**: its brightest step on the release, its own fade the release. Never
  two flashes on one body at once.
- **A preview's lead reads the server's constant**, so preview and game cannot drift apart.

### The Boots on the body (2026-11-12; previewed in ror, probed in a playtest, unseen by the user)

The user's review ("it feels like a lot", "the floor of the game is already green but the abilities are cyan, blue,
sky blue"):

- **A body flash and a floor light are for the big moments only** (an ult's cast, an eruption, a slam), never on an
  ability that fires every few seconds.
- **Keep a kit to its palette**: an off-palette accent does not belong even where an old tint used it.
- **Check a tint against the floor it lights**: green grass eats green and turns sky and cyan light green; a PointLight
  earns its place only in a warm tint (gold, magma, orange) or a strong blue.
- An afterimage of the body lost its comparison and is not brought back.

### The Aura on the body (2026-11-12; previewed in ror, probed in a playtest, unseen by the user)

- **An ult's aura needs about twice a buff's rates**: at a buff's it read thin for an 80 s cooldown.
- **The contrast layer**: dark unlit motes sinking off the body under the bright streaks make a violet read as a void
  instead of a sparkle.
- **Where a kit already schedules beats, the body rides them**: a second timer drifts on a pause or a stretch.
- **Judge body effects on a body**: a preview needs a stand-in avatar.
- **Ability marks need no death hook when the server stops every ability on a down**; only taking the weapon off can
  leave nothing for a stop to find, so that path ends the marks itself.

## 26. Feedback beside the character: the style meter's lessons (2026-11-12)

Ballarc's style meter (HUD drawn next to the character). The lessons:

- **Clear the character at the camera's closest zoom, not the default one, and measure where it really is** from a
  screenshot at that zoom (the camera holds the body off the screen's centre).
- **Borrow another screen's look, not its voice**: a sound that means "you got a rare item" loses its value if a common
  event plays it.
- **A camera kick on a HUD event stays small** (well under a nuke's), through `CameraController` so the Screen Shake
  setting and haptics apply.

## 27. Last Wave: the Shotgun (built 2026-11-15; looks picked the same day)

Ballarc `ShotgunFx.luau`, kit `Assets/effects/shotgun/`. The lessons:

- **The user adds to a pick** ("Shockwave but add the shockwave part of the aura too", "Inferno but make the fire look
  like actual fire"): reuse the named piece as it is.
- **Real fire is drawn in colour, not tinted**: a crimson-tinted tongue read as a red shape. Fire sheets are heat fields
  (a teardrop plus value noise scrolling up, so licks climb, split and tear off) mapped to five fire colours, white-hot
  core to an ember-dark dithered rim, cooling a band at a time; white template colour so nothing recolours them.
  Layered as fire is: big flames, loose licks off them, embers, smoke over it.
- **A landing sheet is timed to the server's ring**: its Lifetime written per burst as `radius / speed x 2`, so a fast
  ring lands fast.
- **Pellets are Beams on pooled attachments**, the head at the damage front and a tail that closes on it over the last
  30% of the range, so a pellet runs out instead of vanishing.
- **The muzzle is found, not assumed**: the end of the gun mesh's long axis away from the wielder.
- **Where bullets start is not changed unasked**: they never came from the barrel, and the user said to leave it so.
- ror: tongues merged into one blob (thinned and spread), 45-degree frames read as crosses (quarter turns only), a white
  birth hid the tint (white for the first 18% only), a fixed-size plume was a speck beside a 24-stud ring (sized off the
  radius in code).

## 28. Last Wave: the way to the tutorial's altar (built 2026-11-16, unjudged, unplayed)

Ballarc `GuideTrail.luau` (arrows on the floor leading to a goal). The lessons:

- **A shape seen through a see-through shade is ONE closed mesh** (only the faces touching air): a Part per row of
  texels showed every join.
- **A trail stays put while it is walked**: each arrow keeps its distance from the goal; walked past, it is picked up
  (jumps, flashes, shrinks, a tick rising a semitone in a run); new ones are dealt at the far end.
- **Arriving is the payoff**: the arrows left pour into the goal, nearest first, accelerating; it hops, flares and
  chimes, and the spotlight irises onto what to press.
- **A billboard's children have no screen `AbsolutePosition`**: work the box out from the adornee's screen point and the
  billboard's `AbsoluteSize`, re-read every frame.

## 29. Last Wave: the tutorial masks' wall (built 2026-11-16, Picket picked)

A Last Wave fence of light round a stage (`../Ballarc/src/Survivors/Client/Utils/ShowWallFx.luau`, kit
`Assets/effects/showwall/` there). It replaced a dome a zoomed-out camera could not see past. What transfers:

- **A ring seen from outside needs a sprite on both faces** of each segment: the inside face alone left the near side
  invisible.
- **Narrow segments, each standing on the floor under it**: wide panels at the centre's height ran into a slope or hung
  off it. A segment's foot is the lowest floor under its middle and two ends (capped, so one on a cliff edge does not
  sink far); probe from high up to find a slope's top.
- **Steps become a ladder**: where the floor steps up, fill under a raised segment with the art's tiling band rather
  than leaving a gap. Animate only what is drawn moving (hundreds of stair pieces animated were 7,600 writes a second
  for a pulse in a few rows).
- **Sink the frame's bottom gutter into the floor**, or the art floats by the gutter's height.
- **Everything on the floor is put on the floor where it lands**, along that floor's normal (a floor wave at root height
  floated 3 studs up).
- **Every moment is drawn as frames** (section 17); the code only swaps and crops, never stretches or alpha-fades.
- **Dim tones and single-texel dither read as dark noise at camera distance**: tones 0.88 / 0.74, dither in 2x2
  blocks.
- A run that starts paused (`TimeScale` 0) moves nothing for a probe unless it holds game time at 1.

## 30. Kill All The Monsters: the house look, and how to make the next effect in it (the pistol's shot, picked 2026-11-20, unplayed)

The first effect in this game's own look and the recipe for every one after it. It took five rounds; this is what
would have made it one.

Where it lives: `src/Global/Client/Utils/gunFx.luau` (its `LOOKS` says how many each layer of a kit throws; a gun's kit
is worked out from its data, section 46), pooled parts in `motorParts.luau`, thrown bricks and casings in
`thrownPieces.luau` (shared with the enemy bursts, section 31), templates in `ReplicatedStorage.Effects.PistolFx`,
sources and every number in `Assets/effects/pistol/` (its README).

### What the look is

- **A toy's, and the pieces are the point.** Whatever is shot throws real stud Parts of its own colour that bounce and
  sink, and the gun throws a casing. The user: the pieces come out of what is shot, enemies too, "disassembling" them
  (bricks and dry chips, never blood: section 142). Light frames the pieces; it never covers or replaces them. **Never retune the bricks or the
  casing in passing: they were liked first and stayed.**
- **(Since 2026-12-17 each loose one is drawn as a studded voxel: section 105.) The particles are glowing PIXELS**: plain hard-edged squares, never turned, tinted and lit by their emitters,
  moving softly (they swell as they fly out, hang, pop). Rings are square. The game is not pixel ART (models, maps and
  UI are not); its effects' particles are pixels.
- **One hue a thing**: the pistol is gold (255, 214, 20), white-hot at birth; what comes off a surface takes that
  surface's colour, lightened 20%.
- **What lost, in order (do not build these again)**: lens stars, fire and Beam tracers ("too serious"); outlined comic
  pictures, a POW burst and cartoon puffs ("realistic images like a mini explosion"); a candy ball of a new colour a
  shot and a stud plate for a bullet; cross sparkles with spark streaks; toy stars; literal toy plates from above ("not
  literal studs, go with pixels"); round rings with glow balls (liked for their MOTION, asked for in squares); a
  plus-shaped pixel mote.

### The recipe

1. **Reuse the five sprites** (`Assets/effects/pistol`, white, 256 px a frame, drawn at 4x and box-filtered, 3 clear
   texels round each): `soft` (light with no edge), `block` (one glowing pixel: a solid square a third of its quad in a
   soft glow), `frame` (a thin square ring, crisp outside, soft inward), `fatframe` (a fat square ring, narrow glow),
   `puff` (four soft round puffs, the one thing not light). Ids in that folder's `images.json`, owned by 34796361. Draw
   a new sprite only for a shape the user asked for.
2. **Build the burst from these layers** (the pistol's wall hit; `make_pistol_effects_rbxmx.py` has each as a function
   to copy, imported by every generator as `kit`):

   | Layer | Sprite | Life | Size (studs) | Lit | How it moves |
   |---|---|---|---|---|---|
   | `Wash` | soft | 0.14 to 0.18 s | 5 to 6.5, flat on the surface | additive, 50% see-through at birth | lies there and fades: the pool of light |
   | `Core` | block | 0.07 to 0.09 s | 2.2 at birth to 0.26 | additive, Brightness 1.6 | none: the white-hot heart, biggest on its first frame |
   | `Frame` | frame | 0.18 to 0.22 s | 0.57, 2.66 by a quarter of its life, 3.8 | additive, Brightness 1.5 | flat on the surface (VelocityPerpendicular), lined up with the studs |
   | `Pixels` | block | 0.22 to 0.4 s | 0.6, 1.25 by a quarter, 1.0, then 0 (envelope 30%) | LightEmission 0.5, Brightness 1.3 | 7 to 10 thrown at 14 to 32 studs a second in a 72 degree cone, Drag 5, rising at 5 |
   | `Puffs` | puff | 0.4 to 0.6 s | 0.3 to 0.84 | not light | 2 or 3 drifting up at 3 to 7, Drag 5 |

   Off a muzzle the rings are two `fatframe`s puffed down the barrel (2.2 to 3 studs, 0.1 to 0.15 s, 12 and 28 studs a
   second) and the pixels fly in a 36 degree cone. On a body the ring is 2.2 studs and there is no wash. An explosion
   adds the glow layers of section 51.
3. **Throw the pieces as Parts**: stud Parts (`TopSurface` Studs, `BottomSurface` Inlet, 1 x 0.4 x 1 plates and a
   1 x 1.2 x 1 brick) in the hit's colour, 3 a hit, thrown 9 to 16 studs a second off the surface with 10 up, falling
   at 85, bouncing twice (0.42 of the speed kept), then sinking by their size. Every Part is a `motorParts` mover (an
   anchored base, the part on a Motor6D whose Transform is its world CFrame, nothing simulated, parked far away when
   free, stretched through SpecialMesh.Scale: performance/01, 07). What flies is a Neon Part half a stud across or more
   with hard edges: a round-ended streak read as a beam.
4. **Light the world for a blink**: a PointLight for 0.05 s where the blow lands, within 90 studs of the camera only.
5. **Write it as a kit**: templates in `Effects.<Kit>`, a `LOOKS` entry for the counts (a NumberRange a layer, so no
   two bursts match), bursts taken in turn from copies of the template, tinted per hit. Budget it before it is seen: a
   fixed cap on parts (48 pieces), nothing past 120 studs, fewer pieces as the cap fills, at most 8 bursts a frame. The
   pistol at 60 shots a second costs 2.5 ms of engine calls a second in ree.
6. **Make it, look at it, put it in**: `make_pistol_effects_rbxmx.py`, `make_pistol_effects_luau.py`, then
   `python3 tools/studio_mcp.py run game <the .luau> --save` (and `lobby` for what the range draws). Nobody pastes
   into the command bar any more. `preview.sh` renders the real module in ror; read the quarter-speed video frame by
   frame before reporting.

### Rules that each cost a render or a round

- **Punch is the first frame**: a flash is full size and white-hot the frame it is born (HOT for its first eighth,
  then its colour) and shrinks away in 0.1 s. A ring does 70% of its growth in its first quarter. One that grows in
  reads soft.
- **Fast in, slow out**: flash 0.1 s, rings 0.1 to 0.2 s, pixels 0.2 to 0.4 s, puffs 0.5 s, bricks over a second.
- **Additive gold over a bright floor or sky is white.** Glows and thin rings stay `LightEmission` 1; a SOLID shape (a
  pixel, a fat ring) is 0.5 in a deeper gold (255, 165, 0). At 0.3 it read as a dull sticker; at 1 it washed out.
- **A pixel is never turned**: no Rotation, no RotSpeed; a ring's turn comes from its attachment, laid on the surface's
  own axes (`facing` in gunFx).
- **A ring is no wider than the body it is on** (2.2 studs), or it hangs in the air beside it. A fat ring's glow stays
  narrow, or it fills its own middle and reads as a pane of glass.
- **A glow sprite's solid core is a third of its quad**: a pixel half a stud across is `Size` 1.25.
- **Gold round shapes out of a gun read as the kill coins.**
- **A Color3 is no table key**: two equal colours are two keys. Key a cache by the colour's packed bytes.
- **Find a kit's templates once**, into one record a kit.
- **An effect on something that moves is born on it and locked to it**: an emitter in an unseen box Part riding the
  thing (the box's volume is where they are born), `LockedToPart` on. Sparks thrown at points round a blade were left
  behind as a trail (section 52). Hang the holder on the moving part itself (an attachment, a welded part): placed
  each frame from a welded part's CFrame it is a frame behind and locked particles jump (section 6).
- **A swing's trail lights by the swing's own timeline, never by speed**: lit over a speed, walking and turning in
  first person lit it and it flickered (section 52).
- **A soft glow stretched along a Trail or a Beam draws blobs, not a streak** ("particles circles"). A streak is a solid
  ribbon (no texture) fading along its life; a row of light is the pixel sprite repeated along it (`TextureMode` Wrap).
- **A row of dots needs a reason in the weapon.** The Spatula's dotted arc is its blade's holes; on the Boombox's ring
  it was sent back ("there is not really a why they are separated"). A line with no reason to break is one unbroken
  stroke: points joined by solid Beams that share Attachments (section 57).
- **A player's area blow is dealt past its picture, never short of it**: a body is drawn where the server had it a
  moment ago and a line has width ("always give the player a little more than they see": `BoomboxCore.Tune.GRACE`,
  section 57). An enemy's warning is the other way: it is the hitbox (section 33).
- **A blow's mark on the floor takes the shape of what made it** (the Dice Cup's is square, corners cut as a die's,
  its hitbox the same square: section 58). **And it is soft, one colour**: a white core in a solid line in a faint glow
  is three hard steps of brightness ("so sharp... it's the colors and how much they change"); use wide faint layers of
  one hue under narrow brighter ones, all light, faint enough that stacked they stay that hue under bloom, eased in.
- **Readable numbers are paint with a dark outline, never Neon on a plate** (section 58): a glowing digit blooms past
  reading and a dark plate looks cheap. A world number is a BillboardGui of frames with LightInfluence 0, a font wide
  enough that the outline does not close its holes, each pixel overlapping the next a hair.
- **Luck is green, gold is the object's**: deep greens (pale ones bloom cyan); the weapon's own colour stays on what it
  is made of (section 58).
- **A blast has a body, a ramp that ends dark, and something left after.** All small pixels in light golds read as a
  white flash beside the Fireball (the Hand Crossbow, section 61). A blast needs a ball of big slow pixels at its heart
  (1.2 to 2.7 studs at a 4 stud blast), a colour ramp going on to a dark tone (red, bronze) so the ball keeps its shape
  as it cools, dark soot, and something that stays a few seconds (cinders on the scorch, a burning floor).
- **A delayed blow draws its breath**: the last half second, light is pulled into it (emitters in a Part template,
  born on its skin with `ShapeInOut` Inward and a life of its radius over their speed: the Eye Book's `Suck`, the
  crossbow's `Gather`). A stack of things that blow together pops each one where it sits first, so the count reads.
- **A shot faster than about 100 studs a second needs a solid line behind it**: shed pixels at 170 studs a second were
  two studs apart. A camera-facing `Trail`, no texture; on a pooled part, `:Clear()` it before turning it on, or it
  draws a line from where the part was parked.
- **A blow's ring and its marks on the floor are the house's**: square rings (`fatframe` / `frame` lying flat, corners
  on the reach), glowing pixel squares laid along a crack, an edge as pixels rising off it. Solid Beam rings, outlines
  and lines on the floor were sent back on the Minotaur ("they don't use our style", section 66). **No rule against
  every solid Beam, and no licence to restyle a kit nobody complained about**: the Double Axe's jagged crack line and
  blades of light are solid Beams the user likes, and swapping them was "a downgrade" (section 68). Before changing a
  shape, check whether the user has seen it and what they said.
- **A warning on the floor is the enemies' look, whoever casts it**: a player's aim zone is
  `GlobalClient/Utils/floorWarning` in its class's colour (section 66), never a look of its own.

### Working it out with the user (what would have saved the rounds)

- **Bench shapes, not tints**: the round that got a pick stood four looks differing in the SHAPE of the light, bricks
  and casing identical, with Before beside them.
- **A restyle changes what was named and keeps the rest.** The Minotaur's arrow was dropped in a house-look pass and
  asked back the next message: ask before dropping a piece the user has seen and not complained of.
- **"Underwhelming" about a whole kit: first check what the user actually got** (the Minotaur in the lobby had no
  sounds and its charge could carry nothing: section 66).
- **"Underwhelming" about a weapon means its effects** (the Hand Crossbow was rebalanced first; the user meant the
  effects). Film it beside the weapon it is compared to, same cameras, before changing anything; if the user names
  numbers, then the numbers.
- **"Like X but squares" is X with every circle made a square, nothing added**: keep layers, counts, speeds and
  timings and swap the sprite.
- **A pick does not delete the bench**: the losers were asked back the same day. Take them out of the game's module,
  keep them standing until the user says to drop them.
- **Say how an ambiguous ask was read**, in one line, and build it.
- **Glowy, juicy, punchy, playful** meant: additive light and a lit wall; a long tail after a hard first frame; a big
  white first frame; simple shapes and floaty pieces. Not more detail. Exception: an explosion's "more little details"
  meant section 51's layers of light, never more pieces.

### In ror and ree

- Preview a muzzle from 10 studs or more (at 6 a 4-stud flash fills the screen). `ror video --speed 0.25 --fps 60`
  reads a bullet and a flash's few frames.
- **ror draws a pooled part in the sky for one frame when it is taken again** (its video blends from the parked spot);
  the game does not (ree shows the joint never between). `trex/fix_playback.py` takes them out of a film.
- **ror draws a `Trail` in a video, never in a still.**
- **A group-owned texture on a part is drawn from a local PNG** through `--set <path>.Texture.Texture=file://...`, and
  a Top face's picture turned half round first (ror lays a Top-face Texture from the opposite corner: section 33).
  `minotaur/preview/textures/` and `telegraphs/preview_context.py` do it.
- **A preview script falls behind the module it drives** (a missing new argument threw every frame and drew nothing:
  read the log's `script error` lines). For a comparison film patch a scratch copy and say so.
- Mount the kit's file as `ReplicatedStorage/Effects` and the module's folder beside it; gunFx needs
  `ReplicatedStorage/Shared/Utils` too. `--context '{"Storm":true}'` prints the cost at 60 shots a second,
  `'{"Bench":true}'` stands every look.
- **Open**: the gold under the place's own bloom, and the rings puffed down the shot from the player's own camera.

### The enemy's hit

Built the same day from this recipe in one pass: section 31.

## 31. Kill All The Monsters: the enemy bursts (built 2026-11-20 from section 30, unjudged, unplayed)

What a blow does to a body, for every weapon: `src/Global/Client/Utils/enemyImpacts.luau` off the server's damage and
kill events, templates `Effects.EnemyFx`, every number in `Assets/effects/enemy/` (its README). The user's brief: the
pieces come out of what is shot, "disassembling the enemies piece by piece". So the PIECES are the effect and the light
frames them. **A monster breaks as a toy of a dry material** (2026-12-27, section 142): nothing red, no limb, no head.

| Rung | When | Light | Pieces (a 5 stud body) |
|---|---|---|---|
| Hit | every blow in view, 4 a frame | a white-hot pixel (1.9 studs, 0.08 s), 6 to 9 pixels of what it is made of in a 55 degree cone | 2 or 3 of its bricks, 3 to 9 studs a second across the floor and 11 to 17 up |
| Kill | the killing blow, 4 a frame | a hit's | 5 or 6, thrown harder |
| Overkill | a blow worth 4x max health, no corpse | a 4.2 stud pixel in a bloom, a flat square ring to 9 studs in 0.3 s, 18 to 23 pixels of what it is made of and 9 to 12 flecks all round, puffs | 13 to 16, one from each slice of the body in that height's colour, and one big 2x2 brick, all 0.045 s after the flash |
| Vanish | a body that cannot fall, over the kill | 7 to 9 pale puffs, a few pixels | 4 or 5, dropped where it stood |

- **What a body is made of is data** (`TEnemy.Pieces`; nothing can read a texture at run time and a skinned mesh has no
  part colours): `Of` a material (`enemyImpacts`' `MATERIALS`: Bone, Stone, Linen, Metal, Crystal, Silk...), whose
  light, hue, deep and dark its voxels, dust and sparks cool through, no dark of it a red; `Bricks`, its stud bricks'
  colours from the feet up, so an overkill gives each piece its height's: that is what reads as the body coming apart;
  `Hero`, the colour it is known by, for the big brick (section 50).
- **Every brick is a colour a player sees on that body, in about its share, and its red is left out** (the user, of the
  Red Queen's yellow, purple and grey: "it doesn't really have any sense"): she, the Rock Worm, the Burst Tick, the
  Crystal Eye, the Web Spinner and the Spiderling are red and drop bone. `Assets/effects/noblood/hits/`:
  `body_colours.py` counts a body's paint, `data_pieces.py` holds every one.
- **Put the burst where the shooter can see it**: the aim point is inside the mesh, so the burst sits 0.7 of the
  body's half width toward the blow, its cone leaning back that way, its flash drawn 1.5 studs toward the camera
  (`ZOffset`).
- **A kill's light is a hit's; its pieces are not.** A bigger kill flash read as "scaling with the health left"
  (section 15); more bricks is the body coming apart. Unjudged: if it reads as scaling, make `TIERS.Kill.Pieces` the
  hit's.
- **One simulation for every thrown piece** (`thrownPieces`): wall bricks, casings and enemy pieces fall, bounce and
  sink by the same numbers, each owner with its own pool (pistol 48, enemies 96). Do not retune it for one owner.
- **A body stands on its floor**: its pieces take their floor from its feet; nothing is raycast until a piece comes
  down.
- **No slot is held**: 12 copies taken in turn, never refused; a copy rewrites sizes and colours only when the body
  differs from its last one's (Size sequences built once a scale and kept on the pool). What is the same for every copy
  lives on the pool.
- **A spinning piece keeps an angle**: a random axis and start angle are already a random pose, so its joint is one
  `CFrame.fromAxisAngle` a frame, not a CFrame multiplied every frame (a quarter fewer datatype calls, no drift).
- **Budget at a full wave** (ree, 255 bodies hit every frame, 12 killed a frame): about 5.5 ms of engine calls a
  second, 0.09 ms a frame, three fifths `ParticleEmitter:Emit`; the camera read once a frame.
- **Do the cleanup pass before being asked** ("is this the most optimized and readable it can be?" follows every
  effect).
- **zsh does not split an unquoted variable**: keep ree mounts in an array (`M=(--mount a --mount b)`).
- **Previewing a module that loads sounds**: mount a stub over `ReplicatedStorage/GlobalShared/Core`
  (`Assets/effects/enemy/preview_stubs`), and name the floor's Model `Arena` so `sightCast` finds it.
- **Open**: the bursts on the real rigs (previews stand boxes), a kill's pieces beside its ragdoll, the grey Walker's
  pale pixels on a bright map.

## 32. Kill All The Monsters: the other starting guns (built 2026-11-20 from section 30, unjudged, unplayed)

**Superseded by section 46**: a gun's kit, size and flicker are worked out from its data; cyan and `MinigunFx` are
gone. The kits (`RifleFx`, `SniperFx`, `ShotgunFx` beside `PistolFx`; `Assets/effects/guns/`, its README) and these
lessons still hold:

- **A gun is a hue and a shape, not more of the pistol.** Rifle (now red): rings in a row, each smaller and faster.
  Sniper violet: gates left hanging along the line and the widest landing. Shotgun pink: everything at the muzzle,
  small pops where the pellets land.
- **A layer some shots**: a count range starting at 0 (`NumberRange.new(0, 1)`) makes a fast stream flicker instead of
  strobing. Every shot ringing looked like a tube.
- **A ring left in the air** is a ring thrown fast with Drag: it stops `speed / (drag * ln 2)` studs out. Several at
  rising speeds are a row of gates, with no code.
- **A second ring that opens late**: its Size is 0 for its first third (there is no delay property).
- **Orange light over a bright floor is the pistol's gold**: (255, 110, 25) read yellow; (255, 62, 30) reads as its own.
- **Pellets land over a few frames** (`SpeedJitter` 18%): on one frame 18 landings meet the bursts-a-frame cap and ten
  are dropped; jittered they patter, which also looks better.
- **Many landings at once are each small and none has a wash**: 18 pools of light are a white wall.
- **A casing leaves when the action is worked** (`CasingDelay`), and casings have their own pool (a minigun's 17 a
  second filled the one shared with the bricks).

## 33. Kill All The Monsters: the ground warnings in the house look (built 2026-11-20 from section 30, unjudged, unplayed)

Section 16's warnings with section 30's look laid over them: floor textures redrawn as lit square tiles, and
`src/Game/Client/Utils/telegraphFx.luau` throwing pixels, square rings, a light and the floor's own stud bricks.
Templates `Effects.TelegraphFx`, every number in `Assets/effects/telegraphs/` (its README).

- **The warning is the hitbox, so everything it throws is placed by the controller** on the floor pieces it already
  cut (`surfaceAt`), never by an emitter's Shape over a box, which would throw pixels onto a deck the hit does not
  reach and through a wall it stops at.
- **What hits is the floor, so the floor comes apart**: bricks in the colour of what lies there (a trim's colour is
  stamped per nav node with its height, since a ray never meets CanQuery-off trim), dust paler. A shockwave tears them
  up all along its front: the boss's biggest moment sheds the most.
- **The rim stands up**: a fence of pixels rising off the outline says where the edge is over a crowd that hides the
  floor, its rate rising with the square of the wind-up says when. The fill's front throws them too.
- **A pixel cloud, not a line**: pixels thrown at one speed with Drag all stop at about speed / drag and hang as a flat
  line. 7 to 35 studs a second under Drag 3.5 spreads them from 2 to 10 studs up.
- **A flat square ring inside a circle is 0.7 of its radius** (half side) so its corners stay inside, capped at 12
  studs. A square shock under the hit's white flash lives 0.4 s so it outlasts the flash.
- **The warning starts as its outline and FILLS** (asked for: "it doesn't fill itself, it just breathes"): the body is
  the rim and a 7% wash, and the sweep is a solid fill grown from where the attack comes (a round one's centre, a
  cone's apex, a line's start at full width), full as the hit lands. Only the outline pulses. A scaled picture cannot
  carry tiles, so the fill is flat and the tiles stay at the edge.
- **Two colours out of one tint**: a Texture's Color3 above 1 brightens. The fill is drawn at 0.25 lightness under a
  white front and tinted with the warning's colour over 0.25: the fill comes out that colour, the front clamps near
  white (seen in ror; the engine above 4 not yet).
- **A texture's tiles scale with its shape**: 40 tiles across keeps a 40-stud shockwave's tiles near a stud.
- **An explosion is a slam and more**, not another look: 1.6 times the pixels and bricks, a white-hot heart, white
  flecks thrown up (and section 51's glow).
- **ror laid a Top-face Texture from the opposite corner to the engine** (U toward +X, V toward +Z; the engine's is U
  toward -X, V toward -Z): a warning cut in pieces drew torn in ror only. The preview turns the PNGs half round and
  writes each offset as `-(face size) - offset`. **No longer (probed 2026-12-12, section 96)**: ror now lays it as the
  engine does, so the turned copies here and in section 66's previews draw turned.
- **Write a property only when it changes**: at 40 warnings the controller wrote what a property already held 9,400
  times a second; a piece now keeps what it was last given. What remains (ree, `--profile boundary`): the sweep's
  pieces resized every frame (`Size`, about 2 us a write, 2.8 ms a second). Dropping it would mean a Decal's
  `UVScale` / `UVOffset`, untested in the engine.
- **A floor's colour is looked up once a nav node** (`floorColors`): the map never changes.
- **Open**: the tiles and bricks on the real maps' floors; the light under the place's bloom.

## 34. Kill All The Monsters: the bullets (the Comet, picked 2026-11-20, unplayed)

The user did not like darts ("a shiny part on the front and a big trail on the back"). From six shapes the **Comet**
won, asked to "go tiny like train" and stretched: a short Neon bar shedding glowing pixels that taper behind it over 16
studs. Every kit's `Bullet` (`comet` in the pistol generator); `Assets/effects/bullets/` (its README).

- **A style is one shape for every gun**, in the gun's hue and grown to its size, so a gun is still known by its colour.
- **A bullet is a Folder of parts** (`Effects.<Kit>.Bullet`): each placed by its CFrame in the bullet's frame (-Z
  ahead, the head at the origin), a part named Orbit... turned round the flight line, and a `Trail` attachment whose
  emitter drops a pixel every `TrailEvery` studs. A part behind the head waits at the muzzle until the bullet has flown
  that far.
- **A trail left in the air is as long as the bullet's speed times its life**: a pixel's life is the trail's length
  (16 studs) over the gun's speed.
- **A taper is by distance, not age**: a bullet crosses 5 to 12 studs a frame, so pixels dropped in one frame shrink
  together. The emitter is picked by how far behind the head a pixel drops, each starting as small as one dropped that
  much earlier.
- **Render stills with `--fps 60`**: gunFx steps once a rendered frame, and ror's default 30 drops a fast trail twice
  as far apart as the game would.
- **A bench never shares the game's part pool** (`motorParts`): its bullets in flight would starve the game's guns.
- **Measured at four miniguns** (ree): all of gunFx 5.2 ms of engine calls a second, the Comet's trail 0.6 of it.
- **ror shows a bullet only side-on** (from behind, the muzzle flashes cover it): stack the lanes for a side camera,
  stop calling `gunFx.Step` to hold them for a still.

## 35. Kill All The Monsters: the feet (built 2026-11-21 from section 30, unjudged, unplayed)

Footsteps, takeoffs and touchdowns for every character in every place: `src/Global/Client/Utils/stepFx.luau`, called by
`FootstepsController` where it plays a step's sound. Templates `Effects.StepFx` (in BOTH places), every number in
`Assets/effects/steps/` (its README).

- **The floor is what is shown**: dust, pixels, rings and bricks take the colour of the part stood on (dust 35% toward
  white, light 20%).
- **Three sizes of one idea**: a step is a puff and maybe a pixel kicked back under the pushing foot; a takeoff a thin
  ring, dust pushed out, pixels pulled up after the body; a touchdown the big one (a fat shock born white-hot, a late
  wider ring, rolling dust, pixels, 2 or 3 bricks).
- **How hard a landing was is how far it came down** (the root's highest point since leaving the floor, less where it
  lands). Not velocity (already zero at Landed, and a remote player's does not replicate), not air time. Under 1.2
  studs it is a step; a jump always lands as at least a jump.
- **The floor is what the body collides with** (`RespectCanCollide` on the ray): invisible walk-through patches and
  tufts on GrassLands stopped the ray, so nothing was drawn or it was drawn on the tuft (the sound read the wrong
  material too).
- **Which foot is on the clip**: walk clips' `Footstep` markers carry `Left` / `Right`; without one it is the lower foot.
- **"Sometimes does not come out" is the trigger, not the effect.** Soak the module first (450 landings in ree threw
  bricks every time), then suspect the trigger, and put a probe in the user's hands at the first "sometimes" (a
  LocalScript wrapping the module's functions, one line an event). What it found: the Humanoid says Landed while the
  root is still 1.1 studs up (a landing's ray reaches 3 studs further); a body on an edge has its root past it (a ball
  as wide as the body is cast on a miss); an invisible floor (the floor seen within 4 studs under is used); Jumping
  straight to Running is a landing too.
- **A hard turn throws the floor the way the body WAS going** (asked for): more than about 70 degrees off a way it was
  going at over 5 studs a second, dust and pixels fan low along the old way. The old way and speed are kept 0.3 s from
  when it is let go, since A then D leaves a gap or an overlap.
- **Dust along a floor is aimed puff by puff**: an emitter's spread is a cone, never a disc, so each puff's attachment
  is turned to its own direction round the feet, evenly spaced from a random start.
- `motorParts`, `thrownPieces` and `sightCast` are global (the lobby throws bricks too); the lobby's pieces land on
  `Workspace.Lobby`.
- **Budget** (ree, 12 runners and 6 jumpers): 0.83 ms of engine calls a second, pieces 0.43; caps in the module.
- **Open**: the skid, the foot's side and a remote player's landing in play.

## 36. Kill All The Monsters: NUKE ALL and HEAL ALL (built 2026-11-21 from section 30, unjudged, unplayed)

The two bought items: `src/Game/Client/Utils/nukeFx.luau` and `healFx.luau`, fired by `ItemsController`, the squad's
banner in `HudController/Announce.luau`. Templates `Effects.NukeFx` and `.HealFx`, every number in
`Assets/effects/items/` (its README).

- **A paid moment has to last.** Every body dying on one frame is one flash and an empty arena. The server kills along
  a front rolling out from the buyer (`EnemiesCore.NUKE_SPEED`, `NUKE_SECONDS`: 110 studs a second for 1.1 s, then the
  rest) and the client draws that front from the same two numbers, the kills' sounds rolling out with it.
- **The effect is the hitbox again** (section 33): the front's points are put on the floor by a ray each, so nothing
  is drawn over a drop or past the map's edge.
- **A mushroom in pixels is two bursts**: a stalk thrown straight up and held by Drag (it stops
  `speed / (drag * ln 2)` up) and a head set off where it stops a beat later, spilling sideways, with a flat halo ring.
- **Gold held too long over a sky is lemon yellow**: the cloud is gold for its first tenth, then orange, cooling to a
  dark ember (which also reads as fire going out, not a light switched off).
- **A heal is on the body**: rings climbing it and pixels floating off it, riding it (`LockedToPart`). Only a pool of
  light and one ring touch the floor; the buyer alone throws a wide ring out, which says who cast it.
- **Green half-added over blue is aqua**: (51, 217, 128) drew turquoise; (60, 230, 90) with (30, 205, 60) for solid
  shapes reads green.
- **The world is washed, not the screen**: a ColorCorrectionEffect full on its first frame and gone in half a second
  leaves the HUD readable.
- **A banner is never faded in**: its first frame at 20% read as grey fog. Solid on frame one, only its size settles.
- **A piece driven by the HUD's clock holds its own time still when idle** (a `derive` clamped at its length).
- **Measured** (ree): nukeFx 115 us a frame while a front rolls, 327 us on the blast's frame. The front's emitters are
  read once a frame, not once a point.
- **Open**: the rolling kills on real rigs and their sounds stacked over 1.1 s; the wash under the place's bloom; the
  shake's size.

## 37. Kill All The Monsters: the Human's abilities (built 2026-11-21 from section 30, unjudged, unplayed)

Decoy, Foam Cannon and Orbital Cannon: `src/Global/Client/Utils/decoyFx.luau`, `foamFx.luau`, `orbitalFx.luau`, said
when and stepped by each kind (`AbilityController/Kinds/`). Templates `Effects.HumanFx`, every number in
`Assets/effects/abilities/` (its README).

- **Three hues, one a gadget**: the decoy a squeaky toy's pink, the foam cream, the cannon white-hot in red.
- **The beam is square**: two 1 stud Neon cubes under Brick meshes (white core, see-through red round it), stretched
  to 700 studs through `Scale.Y` and widened through X / Z: it lands 2.3 times as wide and settles in a fifth of a
  second, shivers, thins to a line as it ends, with no Size write.
- **A steady layer is counted against the frame's length** (`owed`): rates a second with the remainder carried, the
  same at 30 and 144 fps.
- **What the beam leaves is paint, not light**: an ember at `LightEmission` 1 was invisible on sand; at 0.25, bigger
  and nearly opaque, it shows as a trail, white-hot to orange to soot (2026-12-27: red patches off a red beam read as
  blood, section 142). The beam stays red; what it throws is gold and orange embers ending burnt brown.
- **Foam is blocks that push out of the body** one after another, round it and up it; they follow a shoved body
  (written only when its CFrame changes), are thrown hard when it dies, dropped when the foam lets go.
- **A foamed body's tint is its own Highlight** (`EnemiesController.SetStiff`: fill at the foam's colour resting at
  0.35, a hit still flashes it, clips stop). Nothing adds a Highlight.
- **The doll is the thrower's avatar copied on each client**: scripts, tools and sounds out, parts anchored and out of
  every query, the Humanoid kept only because clothes are drawn through it. Size written part by part only while it
  changes; standing, one `BulkMoveTo` a frame.
- **A copied avatar keeps its own Material and Reflectance**: repainted as an inflatable, its face went black (a
  dynamic head's face is painted through the Humanoid and stops once the part is changed). Reasoned, not seen in play.
- **A blow is drawn as wide as it reaches** (`DecoyBlast`): a 9 stud ring for a 12 stud blow read as nothing; a fat
  square shock runs out to the reach and holds. The rings are baked to `BLAST_RADIUS` in the generator, which must
  follow the Decoy's `BlastRadius`.
- **The caster draws their own spray and beam ahead of the server** (the beam by the same `AbilitiesCore.Chase`,
  pulled toward the server's word).
- **ror**: `ROR_REE` wants a folder holding `target/release/ree` (a link is enough). A preview of an effect with its
  own clock cannot start at a negative time: give the scene a shorter wind-up.
- **Open**: a real avatar's copy, the foam tint on real rigs, anything under the bloom, none of it in play.

## 38. Kill All The Monsters: a bought Gold pack (built 2026-11-21 from sections 30 and 36, unjudged, unplayed)

The Robux Gold packs: `src/Game/Client/Utils/goldFx.luau` on the buyer (`ItemsController`), the coins in
`CoinsController` on `Client/Utils/coinFlight.luau`'s `Shower`, the stamp and strike in `HudController/Hotbar.luau`.
Templates `Effects.GoldFx`, numbers in `Assets/effects/items/`. Console: `goldpack <amount>`.

- **A bought currency is paid in, not set**: the counter is held back (`CoinsController.PendingGold`) while the coins
  fly out of the buyer and come home one at a time, the number climbing in ticks with the coin sound (UI.md 5j).
- **A show with a sound baked to it flies on a clock, not on physics**: each coin is told when it lands before it is
  thrown (`CoinFlight.ThrowShower`, closed form; `tools/lune/coins.luau`), so the last coin, the HUD's strike, the
  burst's second beat and the cue's closing hit are one frame at any frame rate.
- **It rides the buyer** (every place from the chest), so a runner keeps the fountain and the beats.
- **Two beats, the second smaller**: the burst is the purchase, the strike at 1.5 s the last coin in.
- **The squad sees a jackpot, not the payout**: other clients get the burst, pixels and bricks, and the cue.
- **One throw, three callers** (game, ror preview, lune check): a copy of its numbers in a preview goes stale.
- **Open**: the first frame's pool and PointLight white out sand round the buyer in ror (`Wash`, `LIGHT_BRIGHTNESS`
  are the two numbers if so in game).

## 39. Kill All The Monsters: an upgrade taken, on the body (built 2026-11-21 from section 30, unjudged, unplayed)

The user: after an upgrade is picked and the UI goes, the body shows a level-up. `src/Game/Client/Utils/upgradeFx.luau`,
said and stepped by `UpgradePickController`; templates `Effects.UpgradeFx`, numbers in `Assets/effects/upgrade/`.

- **The card's rarity is the colour**: one template Folder a rarity, coloured in the generator, never recoloured in
  code. A rarer card throws 16% more pixels a step.
- **The colours are `Theme.Rarities`**, shades worked out (white-hot 88% to white, light 42%, deep at HSV saturation
  x1.25 and value x0.92), not picked by eye. Common is grey, so its show reads white: plainest on purpose.
- **After the screen, not under it**: the show starts when the curtain has gone. A run of hands shows once, in the
  rarest card. A teammate's starts as their PICKING tag goes (`UpgradesCore.SHOW_SECONDS` after the pick).
- **A level climbs**: three fat square rings up the body through a column of pixels, the halo popping over the head as
  the last ring arrives (0.54 s). Pixels thrown out low then lifted stand as a column only if their sideways speed
  stops near the body (9 studs a second stops 4 out).
- **Its sound is its beats**: `Upgrades/LevelUp` (Sounds.md 8) is baked to `CROWN_AT`: move the halo and rebuild the
  cue.
- **Open**: the hues under the bloom; first person, where only the floor ring, column and spout are in view.

## 40. Kill All The Monsters: the Skeleton T-Rex (built 2026-11-24 from section 30, seen in ror on the real rig, unplayed)

Every effect of the boss: `src/Global/Client/Utils/trexFx.luau`, said by `BossController` and `BossIntroController` off
the body's own bones. Templates `Effects.TRexFx`, the table of what each move draws and every number in
`Assets/effects/trex/` (its README). Watch `Assets/effects/trex/preview/trex_all.mp4`.

- **A boss is previewed on its real rig and clips**: download the model, meshes and clips, point each MeshPart's
  `MeshContent` at its local file, register each KeyframeSequence in the harness. ree plays skinned meshes and their
  clips, and the bones' `TransformedWorldCFrame` is what the game reads. Steps in the kit's README.
- **A boss intro holds the match's time scale at 0**, so anything on `burstLayers` copies hangs frozen. `trexFx` runs
  on its own clock: the fight's (`EnemyClock`), real time while `BossIntroController.IsPlaying()`. **Never
  `TimeCore.IsCutscene` on a client**: only the server sets it; clients get the scale, never the flag. A client asks
  what it plays itself.
- **A big ring facing the camera reads as a door frame** (the floor cuts its bottom off), **one standing across a bite
  as a pane of glass.** Rings lie flat, on the floor or level through the jaws or a body's middle. The roar's small,
  thin, see-through rings in a row are the one exception (sound, not a tunnel).
- **Dust pulled toward white vanishes on sand**: floor dust is pulled toward an earth midtone (150, 135, 115) by 0.35.
- **Additive pools, blooms and a screen tint on one frame white out the view**: pools and blooms start 0.6 see-through
  in the glow green, blooms 22 to 40 studs, the screen tint 0.2 to 0.4 at the biggest moments only.
- **The body's moves carry its weight, not more light**: footfalls throw the floor, the run trails dust, the skid
  throws it ahead. The boss's colour is kept for what it does with its power.
- **A wave rolling out along the floor is the hitbox drawn twice**: thrown with the attack's own `FinisherRadius` and
  `FinisherSpeed`, points put on the floor by a ray each, at most 14 a frame.
- **Open**: the green on real maps under bloom; the shield's ForceField with the new rim (ror draws ForceField
  faintly); a guard's beam motes from a player's distance; the guards' beam snap (below).

### Second round (2026-11-24): "almost all reusing things we already did"

- **A move needs one shape of its own, not only the kit's**: rings, pixels and dust on every move read as one effect
  recoloured. The bite got a maw, the spines a body (a neon pyramid of four CornerWedgeParts, each a quarter turn round
  the axis: a CornerWedge's point stands over its +X +Y -Z corner), the floor a crater.
- **The floor breaking is the weight**: `GlobalClient/Utils/brokenFloor` pushes stud chunks of the floor up, stands
  them, sinks them slowly (a RockLibrary-style Crater on `motorParts`: no bones, no physics, one floor ray each, one
  pool of 320, its own clock). A crack pushes one up either side of each step; a wave lifts one where it passes.
- **A crater's pieces stand nearly upright, the inner ring the biggest, and are clumps, not a fence.** Tilted thin
  plates read "almost full horizontal"; half-buried blocks, one-brick slabs and fixed-proportion chunks read flat or as
  slabs. What works (the numbers in `brokenFloor`): each rock looks at a point a third of the ring's radius over the
  middle (leaning back about 18 degrees), its width, depth and height drawn on their own so many are as deep as wide,
  0 to 4 smaller ones welded on off its middle, picked from a spread of stood chunk templates (a Size write rebuilds the
  scene, performance/07), the back smooth (inlets read as holes), each ring rising as the shock passes; up fast with a
  back-out, standing a few seconds, a slow sine down.
- **A maw is a 3D jaw in the biter's frame, not a sprite**: fangs facing the camera lost where it bites, a flat sprite
  vanishes edge-on. Two jaws, each a U of flat fangs (two thin neon WedgeParts back to back) round its hinge, hinged
  behind where the bite lands, drawn back and snapped shut on a cubic, white-hot 0.07 s; 38 parts taken once and kept,
  colour and see-through written only when they change.
- **A sequence's beats grow to the last** (the Quake's stamps 0.75, 1.05, 1.5 of the Stomp: light by the size, throws
  that much faster and the square root bigger). A grown template is a second copy made once (`placeSized`), since an
  emitter's sequences apply to particles already alive.
- **A shake is felt by the player's body and falls off steeply**: full within 14 studs, then the square of what is
  left of the way to 120. The biggest moments kick the view on a slow heavy spring (frequency 14, damping 0.5), 0.22 to
  0.8 studs at peak against the guns' 0.12 to 0.35.
- **ror draws a `motorParts` piece for one frame where nothing is** ("parts flying around snapping"): `fix_playback.py`
  takes them out of a preview; `preview.sh <move>`'s `sound.mp4` has it applied.
- **The fall breaks no floor** (the user: "remove the debris that come out from the ground", the crater ring only).
- **Open: the beam snap is owed**: a guard's kill reaches the client before the boss's shorter guard list, so
  `setBeams` finds the row gone and skips its burst; taking the burst's place from `entry.From.WorldPosition` would
  fix it. `preview_shield.sh` judges the shield with its guards.

### The dodge pass (2026-11-25): the dive's dart, and previews that judge a hit

- **A warning that appears away from its cause needs a line to it**: the crack DARTS on to the circle 20 studs ahead in
  0.2 s (`EBossMoves.Dart`, `BossController.onDart`, `trexFx.Burrow`), and the floor under the circle heaves only once
  the dart arrives, so the two read as one push.
- **A hit from under the floor throws the player** (up 48, out 26): a blow that leaves them standing reads as a miss.
- **Judge a dodge with the warnings drawn by the real `TelegraphController`** (`Context.Warnings` bakes its own grid
  from the preview's `Arena`) and a stand-in player who goes red and is thrown exactly when the server's rule says so
  (`Assets/effects/trex/preview_dodge.sh`). Read the after side from the data; keep only the before side's old numbers
  as named constants.
- **A nav bake films an empty floor** (about 0.4 s): bake first, print `READY`, cut from its time in
  `record/events.json`.
- **Requiring a Shared Core in a preview pulls its requires in** (`TelegraphCore` needs `ArenaCore` needs `Packages`):
  read `record/events.json` after any change to a preview's requires.
- **A UI sound in a preview is logged at the camera** (`SND flat|UI|Hurt|<eye>`): `mix_sounds.py` would otherwise fade
  it by distance, and the game plays UI sounds at full volume.

## 41. Kill All The Monsters: a boss under fire (built 2026-11-25, seen in ror, played in Studio by script only)

The user, on Survive a Million Monkeys' bosses: no white flash on hit (a faint one at most), no last-few outline, no
body jolt on each shot; only a bright light where the bullets land, so the animations read and the giant feels heavy.
All on a boss only (`EnemiesController.Bosses`):

| Moment | What it shows | Where |
| --- | --- | --- |
| A bullet lands | a soft white bloom in a warm halo, a white-hot pixel, a faint square ring, brass sparks and pixels of what it is made of spat back toward the gun, a chip or two; sized by the bullet's damage, never the body | `EnemyImpacts.EmitBossHit`, called by gunFx and tracers as the bullet arrives; template `EnemyFx.BossHit` |
| The server's word on a blow | a faint tint (fill 0.8), no flinch, no burst on the trunk; its number thrown within 3 studs of where the player's last bullet went in | `EnemiesController.onDamaged`, `WeaponController.BossContact`, `DamageNumbersController` |
| A quarter of its health gone (the bar's segments) | the full white flash, bone bursting off at the hits (`trexFx.Shatter`), its cry, the view shaken, the body rearing: hips, neck and head thrown up and away from the shots, jaws open, the tail lashing, legs untouched | `BossController.hurt`, `poseHurts` |
| Its fall | the full flash, the overkill burst, the bones, the death clip, in slow motion for everybody: 0.25 speed, held 0.5 s, back over 0.6 s | `TimeService.SlowMotion` from `BossService` on `OnEnemyDied` |

- **A giant moved by every bullet reads as weightless.** Its reaction is saved for milestones the players earn (the
  quarters), where it is big: one full flash after a hundred faint ones hits harder than a hundred full ones.
- **The light goes where the bullet went in, not on the body's middle**: a long body is shot far from its trunk. The
  client has the contact point (the tracer's end), so the light needs no round trip.
- **A light sized by the body is wrong on a giant**: the enemy burst scales with height (3x on the T-Rex), which read
  as the boss being chipped apart. A boss's blow is sized by the bullet.
- **A pose written over a clip is written after the Animator, every frame, from what the clip gave**: at
  PreSimulation, base times the turn; a bone no clip keys starts from the pose under the last write, or the turn adds
  up frame on frame.
- **Numbers on a body are thrown across it**, not stacked on one point: within the body's width for an enemy, round the
  hits for a boss.
- **Judge it before and after, side by side**: `Assets/effects/trex/preview_hits.sh` films the same fight both ways
  (damage numbers included; stale, section 50), and a sound review lays each candidate on the After film through
  `mix_sounds.py --extra` (`Assets/sounds/Review/BossHits`). How numbers get into a ror film is section 25.

## 42. Kill All The Monsters: a downed body's pile of bricks (built 2026-11-26, seen in ror, unplayed)

`src/Game/Client/Utils/reviveFx.luau`'s `Crumble` (and `Spill`); kit and renders `Assets/effects/death` (its README).

- **Bricks thrown AT a pile need a spot each** (`Spill`, the T-Rex spitting a body out): thrown at random points they
  stacked in towers up to 7 tall. Each brick is aimed at its own seed of a sunflower disc (2.3 square studs a brick,
  shuffled so no part's bricks ring another's) and thrown short by what its bounces carry it (0.18 s of its speed).
  Measured in ree (`performance/optimization-2026-11-26/harness/spill.luau`): none stacked over 12 runs.
- **What a body wears is not its colour**: Shirt, Pants, T-shirt and face are images over the part, and an
  accessory's texture hides its Color. Each brick carries its own window of every image on its faces: a Decal a face
  and layer, `UVScale` the window's size and `UVOffset` its corner (shares of the image; sampled at face uv * UVScale +
  UVOffset). The classic template's R6 rectangles are in the module; a face inside the part shows the nearest side's
  window. An accessory's texture is a random patch. A Decal over a Studs face hides its studs.
- **A Decal on a Top face is turned half round** from the template's Up rectangle. `check_clothing.sh` renders a
  labelled test shirt cut into bricks to check any change (ror draws no clothes on the reference body).
- **Debris, not a heap of ghosts**: each brick thrown any way across the floor, tumbling about one axis, bouncing twice
  as `thrownPieces` does, then rolling flat onto its studs keeping its yaw and sliding to the nearest free floor
  (separating-axis footprints); with nothing free near, it stacks.
- **A floor looked for once is wrong by the time the brick lands**: a falling brick looks again every half stud it
  moves and right under it as it touches, from 1.2 studs over itself so a deck over it is never its floor; it slides
  only on the same floor with nothing between (`preview_step.sh`).
- **Born white-hot**: Neon white for 0.06 s, cooling over 0.16 s (slower read washed out).
- **A boss's burst has none of the kit's pink** (`Crumble` and `Spark` given the body's colour): white light, pixels in that
  colour; wine out of the Spider Queen's cocoon read as blood. Its bricks are cut ahead, a few a frame, out of sight (`Cut`).
- **Cost** (ree, 68 bricks, 370 decals): the crumble's frame 1.7 ms, then 0.12 ms a frame (worst 0.39) while it
  settles; no table built per test, each resting brick's footprint kept.

## 43. Kill All The Monsters: the Spider Queen (built 2026-11-27 from sections 30 and 40, seen in ror on the real rig, unplayed)

Every effect of the boss: `src/Global/Client/Utils/spiderFx.luau`, said by `BossController/Spider.luau` and
`BossIntroController`. Templates `Effects.SpiderFx`, the table of what each move draws and every number in
`Assets/effects/spider/` (its README). Watch `Assets/effects/spider/preview/spider_all.mp4`. Section 44 is the rule list
these lessons became; here is what each looked like on her.

**Its own light and shapes**

- **A second boss is a second light, not the first one's kit**: a red body landing in the T-Rex's green read as two
  bosses. Shared is only what has no colour: `brokenFloor`, `thrownPieces`, `motorParts`, the generator's floor dust,
  floor pixels, bone flecks, rubble and bones (`make_spider_effects_rbxmx.py` imports them from the T-Rex's).
- **Lights split by what makes them**: her own red for her eyes, her core and her warnings, white silk for the
  spinnerets. **What her blades and her weight do to the floor is the floor's** (2026-12-27, section 142; it was red cubes
  and red patches): cut open it glows white-hot, gold, orange, then cold dark stone, thrown with chips of it and bone-white bits.
- **Its shapes are its own**: the slash and crack (blades), a star of cracks with a crown of chunks (a stab), a crack
  out of every foot (a landing), the orb web (the patch), the wound strand (lines and a sac's strings).
- **A cut in the floor** ("the red lines on the floor look cheap": six jagged Neon strips) is glowing SQUARES lying
  along the rake (biggest where the blade bit, two sizes taking turns, laid over the 0.1 s the blade takes), pixels
  rising off them, chunks pushed up either side 2.1 studs out so the glow shows between (at 1.4 they hid it).
- **A swing is drawn by what the blade swept**: each frame of the chop a neon strip between where the edge was and is
  (its outer 0.6, on `motorParts`), white-hot 0.05 s, red (steel in the execution), gone in 0.24 s, 0.2 see-through so it does not hide the
  head. It follows the clip at any tempo with nothing authored; pixels alone along the edge read as a cloud.
- **"Underwhelming beside the T-Rex" was weight**: both landings and the fall roll a wave lifting chunks (`Front`) and
  leave a crater.
- **A sac is laid along its line**: the line shot down in 0.35 s, the sac unseen until it arrives, a splat, its strings
  shot out one after another. The reveal runs on the game's clock, not the boss's timeline (her death clears it).
  Shot, chips of its shell and a tuft of silk fly back at the shooter and its strings twang; shot open, its shell and silk
  go up in a pillar, dry.
- **Small rings in the air are boxes too** (a glint's frame was two UI buttons in the sky, one round a popped sac a
  picture frame): glints are a heart and a few sparks.
- **The patch is one flat particle with the patch's lifetime** (thrown open in its first three frames, held, faded in
  its last tenth): nothing written a frame. Emitted straight, not through `fxBudget`: it slows whoever stands in it, so
  like a ground warning it is drawn at every tier, and as wide as it slows (`Patch` sizes its copy by the radius given).
- **Until 2026-12-24 it was drawn twice as wide as it slows** (a particle's `Size` is half its drawn width): players stood on the web and nothing happened. The user's yes to shrink it: `PATCH_DRAWN`, the
  studs out its outer thread really lies, filmed with the slowing edge drawn on (`Assets/effects/redqueen/scenes/webwidth.luau`).
- **White silk over a white pool is a sheet of paper**: a thin ring and a wash at 0.78 see-through read as a splash.
- **Additive red on sand is white**: pools 0.7 see-through or more. A light on each of eight stabs strobed the body.
- **Daze cubes in the body's own neon are lost against it**: spark yellow reads on red.
- **Something leaking out of a body starts over it, not in it** (motes from inside the rib cage never showed).
- **A rig after its death has no row to ask** (`GetModel` answers nil): what rides a dying body is placed off the frame
  it died in and the clip's known heights (`Spider.luau`'s `DEATH_*`).
- **A bigger burst throws farther, not that many times more**: counts go up by the square root at most.

**Reading the rig and the clips**

- **A point named on a bone is checked on the rig**: the glob left 2.7 studs short of the clip's own spit point
  (`clips.json` `spitFrom`).
- **Tip heights every 0.05 s out of the open Blender** gave the cock, chop, rake, blades-in-floor time and the belly
  landing, each a `Spider.luau` Tune number; the same read of a re-fetched intro clip found four new beats with nothing
  on them.
- **A foot the IK takes back is put down where the clip left it**: `spiderLegs` plants every foot under the body the
  frame its weight leaves 0 (they had stepped home in turn at the intro's end).
- **A clip that is not uploaded can still be previewed**: `Assets/effects/spider/bake_clip_rbxmx.py` writes a
  KeyframeSequence from the clip's maths (`spider_clips.frames_of`, each Bone's rest frame from the rig's `.rbxmx`, a
  pose is `(parent now * Bone.CFrame)^-1 * (move * rest)`, Blender `(x, y, z)` as Roblox `(-x, z, y)`). Checked by the
  feet staying on the floor.

**Engine and preview facts**

- **One burst an emitter a frame** (section 6): ror and ree draw every burst; the engine drew four feet as one and the
  Cross's two blades as one. Each template is as many copies as one frame asks (up to 24, given back at the end of
  `Update`), shared in `Client/Utils/kitLayers`; the T-Rex's kit got the same fix. **A preview cannot show this**: count
  the `place` calls a frame can make, per template, by reading the code.
- **`fxBudget` needs `GraphicsQualityController`**: a preview mounts the death kit's stand-in
  (`Fx/GlobalClient/Controllers`).
- **Judge a cutscene's effects from its own shots**, one `ror video` a shot (`BossesCore.INTRO_SHOTS`; a shot's
  `(x, y, z)` is `(-x, y, -z)` on the preview's stage): from one camera the screech's rings looked fine, from the shots
  they came at the lens as panes of glass. A voice thrown AT the camera is splinters lying along their flight; dust
  blown at it is small and thin.
- **A splinter along its flight is squashed WIDE** (negative `Squash`): VelocityParallel lays the picture's right side
  along the flight. Squashed tall they stood across it like a picket fence, which only a side view showed.
- **A stream that ends on the floor**: particles fly straight at one speed, each frame's copy given the life
  `reach / speed`, and what lands is queued with the same flight so the splash is under the stream's end.

**The execution** (`BossController/Execution`; the kit README has the table): the victim watches from 6 to 9 studs,
everybody else from 30. **She winds the body in a cocoon and bursts it on the floor** (2026-12-27; PlanBosses.md has the scene): no
head is bitten, nothing is torn off, and all her light round a body she holds is silk white, steel or gold, never her red.

- **What she charges in her mouth is silk** (`spiderFx.WebBall`: threads drawn in off her blade tips and the air, three pumps, a held
  breath, `ShootBall`; the escape's first shot tears it, `PopBall`), her head back and clear of the body: over it, she read as about to bite.
- **A thread is seen to come from somewhere, and never crosses her face**: held out before her fangs, on both blade tips until just after the slam.
- **The cocoon hides the change** (`Cocoon`, `Sip`): the body is unseen from the moment the silk covers it and its bricks are cut
  under it, so the slam's frame only throws them. What she drinks is a gold bead up the thread to her core.

- **Film a scene from its own camera and from beside it**: the preview writes the scene's shots onto the camera
  (`cameraPath` over `BossesCore.EXECUTION_SHOTS`), ree records `record/camera.json`, and `ror video ...
  --camera-track record/camera.json` is the victim's view; the fixed camera is the squad's.
- **At 6 studs a boss-sized burst is the whole frame**: pixels 0.4 to 0.7 studs, hearts 1.5 to 2.8 there. What is
  thrown back at a gun flies into the lens beside it: wide, short and dragged. A solid slash across a close shot is
  half see-through.
- **Nothing red lies on the floor in a scene** (it reads as a warning, or as blood). A heal is a bead of light run to her core and
  motes rising: inward and up, where a hurt bursts outward.
- **Weight goes where the steel lands, checked against who else stands there**: one landing between her blades put its
  crater on the freed player; a stab under each blade keeps the player clear.
- **What comes off a player is the player's colour, pulled to white** (15%, born 60% whiter): bricks, not blood.
- **A second kit's light can say who did it**: the escape's wake is the revive's own flash (`reviveFx.Spark`).
- **A ride outlives its scene unless its point answers nil**: what rides her jaws asks the scene each frame.

**The web, the net and the silk** (watch `preview/web/`, `stalk/`, `silk/strings.mp4`)

- **A thrown web is weights and string, not a shape.** A flat net opened like an umbrella ("looks pretty strange if
  it's a plane"), then a curved cap from a formula ("I don't like the dome aspect"): rigid however it is bent. A net
  gun's weights fly apart and drag the net open; games step a grid of knots joined by strings. Only the eight weights
  are steered (a ring thrown open round the flight, landing on the warning's circle on time) and 17 knots are simulated
  (each keeps its speed and falls, strings pulled back to length four times a step, pull only, a tenth of slack): it
  trails out of the ball, billows, lands rim first. Its side axis is the flight's own, so it never flips.
- **Thrown quick, it must not then fly slow** ("throws it so quick but it goes really slow"): time in the air by
  distance (36 studs a second, 0.5 to 1.1 s: PlanBosses.md), most of the way early (`1 - (1 - t) ^ 1.7`), an arc 0.3
  high a stud. A web's landing draws no ring.
- **What is wound shows its thread**: each blade tip holds a thread and leaves a loop wherever it goes round, bands snap
  on at their own slants, the ball's frame follows the two tips; all read off the tip bones.
- **White on white is not there**: thread on a silk ball shows only in the silk's shade; strings pinned inside a white
  patch did not show until pinned past it.
- **Silk is fine glowing thread**, picked from a bench of four filmed side by side (thick thread to weights, fine
  glowing thread, mummy bands, corner cobwebs); every piece of silk was then owed the same pass, asked for one message
  at a time.
  - **Fine thread is Neon parts** (`Strand`, 0.05 to 0.16 thick on `motorParts`), a little short of white (full white
    blooms into a bar). A Beam beside it is a pale ribbon; an additive one is not there against a bright sky.
  - **Lone strings are "lacking"; a web is not**: a sac has nine threads, each splitting in three near the floor, a lace
    round its shell, chords between threads. A cord to a knot and a bridle round a body is something it hangs from.
  - **A pull is a hump that travels** (`layCord`), the far end answering as it arrives; a whole line bowing read as a
    wobble. A line to something low sags 0.02 of its length (0.05 dipped through the floor). One Beam's sag and ring
    are one axis (its ends' X axes).
  - **A ball of silk is a matte ball under rings of glowing thread** (`layRing`).
  - **Ties that climb to the shoulders all round are a dome again**: keep them low and uneven.
  - **One thread out of the spinnerets** ("she should only have one string... like another thing is grabbing her"); a
    cord from between the fangs' roots (`SPIDER.JAW_HOLD`, found filming from 8 studs), not the air under the head;
    threads off a body's skin, not over it.
  - **A ball of silk is spat onto the body with the cord paid out**, the body tied as it lands, then the jaws take it.
- **A held body is the net's own language**: thread whipped round the legs behind a weight, guy-lines to weights on the
  floor (thread parts through a knot, not Beams), every beat a pull on string (slack, taut and ringing, snapping, flung
  wide). The landing on a caught body draws no heart, no ring, half the pixels.
- **Her hunger is her own** (his is spit, section 45). Her silk-line hold was replaced by the snare on 2026-11-28 and its
  code removed; `stalk/` films her jaws alone. Strings that tie a thing down are one piece of code (`tie`, `cut`,
  `twang`); only a sac's are left.
- **The hold is a boss move** (`EBossMoves.Webbed`) so everybody sees it; templates added later are their own list
  (`CAST_LAYERS`); `ready()` before reading a template (section 44).
- **Show it on the real model**: a stand-in ball hid that a sac's top is a point. A model is fetched for ror as the rig
  is (the download is gzipped).
- **Open**: the winding has no caller (the server gives no word of a web before its warning, PlanBosses.md), so in game
  the net leaves her spinnerets; the coils on a real avatar's legs; the web under bloom; the slash from a player's view;
  a sac on the real egg; the cost (not run in ree).

### The body awake and the snare (2026-11-28, filmed in ror, played as numbers only)

The execution's body crawls away and she nets it and hauls it in (PlanBosses.md, "The crawl and the snare"); the kit's
README has what it draws.

- **A second way to make a thing is a switch on the first, not a copy**: the ball on her spinnerets is `Wind` with
  `isSpun`; the net is `Cast` unchanged ("reuse the same code from it, it just comes from a different place").
- **A line through moving points is drawn from the points, every frame** (`Line`, from the jaws out): the clip puts a
  blade on the line as it takes it, so the line bends at a blade and never travels to one.
- **What is wound round a limb is wound in the limb's frame** (`Lace` on the legs): in the root's frame it stood still
  while the legs beat inside it.
- **A row of small bursts has no ring** (a ring under every hand of a crawl is a strobe).
- **No new template when an old one's layers do**: nothing to run in, so it was in the first playtest, which found what
  no film could (`Line` threw every frame on a missing point): run the wiring before the film when Studio is free.
- **A scrape follows the limb, not a beat** ("I don't like the scrapes": grooves cut while the hand was in the air,
  brown puffs hiding the body). Read the clip's limb as numbers (its lowest corner over the floor every frame); a
  scrape is told every frame where the limb is (`clawFx.Claw`, every boss's), digs in when it comes down, carves under
  the fingers with the floor ploughed beside them, flicks a plate out as it tears loose. Strokes are dark, nearly flat
  stretched spheres in the floor's colour, thinning away: boxes read as rails, a raised dome as a pill. Not Neon.

## 44. A boss's effects kit in one pass (what the Spider Queen's five rounds would have been, 2026-11-27)

The Spider Queen's kit took a first build, a rework after the film, and two fixes after the first playtest; every one
was avoidable. This is the order of work and the checks for the next boss, with section 43 for what each lesson looked
like.

### Before building

1. **Read the clips as numbers, out of the open Blender**: for every clip, the height of each striking tip and of the
   body every 0.05 s. That gives each beat (cocked, strike, how long in the floor, pulled out, belly down) as a number
   for the controller's `Tune`, and where a move changes shape. **Ask again when a clip changes**: another session can
   re-export one mid-task (`fbx/ids.json` and `clips.json` times say so); re-fetch and re-read.
2. **Check every named point on the rig**: put a point given in a bone's frame back into the world in the preview and
   compare it with the clip's own (`clips.json`).
3. **List what each move is made of that is the boss's own**, one shape a move (section 40, second round): the user
   compares a new boss with the last move by move, and "rings and pixels in a new colour" is the last one again.
4. **Check who else is in the files**: a builder script written minutes ago, a `.blend` with objects you did not make,
   a controller whose mtime moves. Read its header first, and edit a shared file in small targeted replacements.

### What the user expects of a boss (each was a round)

- **The last boss is the bar, and its weight is what is measured**: a crater, a wave rolling out lifting chunks, bricks
  thrown, on every landing and on the fall. Light alone read as "underwhelming considering the T-Rex's".
- **Nothing on the floor is a line of Neon.** A cut, a crack, a trail on the floor is glowing squares laid along it
  with the floor pushed up beside them. Neon parts are for what flies or swings.
- **Nothing appears in one frame.** What a boss lays, summons or ties is shot, thrown or lowered there along what makes
  it, and what holds it is shot out after it.
- **Whatever the players shoot answers every bullet** (a squirt back, what holds it ringing) and breaks big.
- **An effect leaves the body where the clip says it does**: the tip of the abdomen, the edge of the blade.
- **No ring facing the camera, of any size, anywhere but lying on a floor or level through a body.**
- **A light and a screen blink are for a move that happens once**, never for one of a row.
- **Additive pools start 0.7 see-through or more** on these floors, and the biggest burst is two thirds of what it
  seems to want.
- **What a boss throws is made in view first, then thrown hard, and flies as the thing it is**: a second or two growing
  between the limbs that make it, its thread showing; flung quick, never then floating (time in the air by distance,
  most of the way early, an arc for the rest); look up how the real thing works first. A net is weights and string:
  steer only what must be somewhere on time and step the rest as points on strings.
- **The same beat on a second boss is a new idea, not the first one's recoloured.**
- **What happens to one player is judged from that player's camera**: a burst sized for the squad at 30 studs is a
  white wall at 10. A landing on a body draws no heart or ring.
- **White on white is not there**: shade one of them, or move it off the other.
- **A material is picked for the whole boss**: bench a disliked look as variants that draw different things, filmed
  side by side from the same cameras with the real models; once picked, every piece of the same stuff gets the same
  pass and a place in one film with each part named.
- **A creature's own string is not embellished, and its ends are on the mesh**: a string that starts beside the model
  reads "not connected", a second anchor "another thing is grabbing her".
- **A line is made, thrown, then held.** A cord simply there between two things reads as spawned.

### Building

- **Start from `Assets/effects/spider/`**: its generator imports the T-Rex's colourless helpers, its preview runs the
  real rig and clips off the data, its README is the table to fill. The module starts from `spiderFx.luau`: `kitLayers`
  for templates, `thrownPieces`, `brokenFloor` and `motorParts` for pieces, one `ride` for anything thrown a second
  from a moving point.
- **Every burst goes through `place`** (`kitLayers.Place`), used on the spot and never kept. Light held on one spot
  over many frames takes `kitLayers.CopyOf`.
- **Anything a frame writes that has come to rest stops being written**: a boss stands for minutes.
- **Templates added to a kit that is already in the place go in a list of their own** (`CAST_LAYERS`, `MEAL_LAYERS`):
  one name missing from the kit's main list switches every effect off until the templates are run in again.
- **Thread, rope and cloth are thin parts on `motorParts` between points** (`layThread`), not Beams (a faint ribbon
  that turns with the camera). Even a 220 stud line is parts. Glowing thread is Neon a little short of white; what it
  lies on is matte.
  **But a straight, taut thread of a common monster is one Beam** (the Web Spinner's, `silkLine.NewStrand`; the user, 2026-12-30): eight spinners' threads
  3.3 ms a frame as lengths, 0.2 as Beams, on the A13. Filmed beside the old first.
- **Shapes of thread are a few small helpers, not a function a shape** (`layCord`, `layRing`, `windRound`, `layToes`).
- **A bench of looks is a switch in the module while it runs, and gone on the pick**: losers' code, numbers, templates
  and switch leave together; their films stay.
- **An effect everybody must see needs the server's word to everybody**, and a Blink event has one listener: the word
  goes out as a boss move (`EBossMoves`).
- **New sprites go up before the first film is shown** (the user's next step after a liked film is the game, and the
  templates need the ids: `decals.json`, `resolve_images.py`). Uploads need no asking (CLAUDE.md, Assets).

### Before showing

- **Read every scene's frames**, then crop in on anything on the floor (at 640 px it can hide under its own chunks).
- **`record/events.json` after every render**: a scene that errors still films an empty floor.
- **Film a move from every distance it is seen from** (`preview.sh`'s `view`: the squad's, up close, beside whoever
  it lands on).
- **Film each end of anything that joins two things, from a few studs**: from the squad's distance a line a stud off
  the mesh looks attached.
- **Play each effect as the first of its scene**: one that reads a template before `ready()` draws nothing then.
- **After tidying an effect's code, render it again** and read the same frames (throws are random, so numbers cannot
  be compared).
- **Say what a film cannot show**: the one-burst-a-frame rule, bloom on Neon, anything the controllers do that the
  scene only mirrors.
- **The first playtest is the first run of the wiring**: ask for it by move ("the walk, the Cross, the brood, the end
  of the intro"), where a frame throws most.

## 45. Kill All The Monsters: the T-Rex's executions (built 2026-11-27 from sections 40, 43 and 44, seen in ror, unplayed)

The hungry wait, the kill and the escape (`BossController/Execution`, PlanBosses.md "Executions"): `trexFx`'s "Its meal"
section, its templates in `MEAL_LAYERS`, the table in `Assets/effects/trex/README.md`. Watch
`Assets/effects/trex/preview/stalk/video.mp4`, `kill/`, `escape/` (`shot/video.mp4` through the scene's camera).

- **A liquid is strings, not particles**: falling pixels alone are rain. Spit is a string that stretches, lets its drop
  go, whips back and starts again, each on its own time; strings between the teeth thin as the jaw opens, part, and
  re-form when it shuts.
- **A string is one unbroken tapering thing, from every side.** A camera-facing Beam ("looks to the camera always") and
  a ball-stick-ball ("clearly two balls on a line") were sent back. Each string is nine long drops laid end to end, each
  1.7 times its stretch long and never rounder than 2.6 to 1, as wide as a profile says: wide where it wells out of the
  jaw (its first point sunk in the bone), thin between, a teardrop at its end, a lump running down. Only mesh Scales and
  joints are written (`drawStrand`, `hangWidth`).
- **Spit starts at the lip**: over the rim beside the teeth, down the jaw's face 0.7 s, then off the edge.
- **Solid, thin, and grown in**: see-through links showed through each other, fat teardrops were "too goofy", a string
  at full width on its first frame "appears in a snap" (it grows over 0.45 s). Reflectance 0.25 mirrored the sky: 0.04.
- **Read a mesh's edges off its faces, not off a bounding box** ("you're not measuring it correctly": the highest
  vertices were the jaw's back upright). List the side faces' corners (`blender -b` on a copy) and hang each string
  from the jaw's real lower edge, not the tooth row it would run through.
- **Sized for the squad, not the close-up**: strings that read from 14 studs were gone from 25.
- **A mood loop takes one effect**: burning eye sockets outshone the drool and were taken out.
- **Fire that is not the boss's is not the boss's colour**: the explosives are the player's, so the blast is the item
  kit's fire and dark smoke.
- **A blast's size is its fire, never its light**: Brightness 9 over 60 studs with a screen blink turned the frame
  yellow-white. Bigger is a fireball's body, more fire, smoke, debris, a floor wave; the light stays 2.6 over 34, no
  blink.
- **An explosion is layers on a timeline**: a tell before it (`Primed`), a two or three frame `Flash`, the core,
  `Sparks` as splinters along their flight, the fireball, smoke from the first frame, debris, the floor's shock, a
  `Scorch` left behind.
- **A skeleton hides nothing**: what is swallowed shrinks into the mouth; only the fuse's sparks run on.
- **What trails off a moving thing is thrown by distance, not time** (`trail`: one a layer every 0.8 studs).
- **Templates not in the place can still be played in it**: write the kit as a binary `.rbxm` (lune), upload it as a
  Model, and in a playtest `InsertService:LoadAsset(id)` on the server and parent it under `ReplicatedStorage.Effects`
  before the first effect. Nothing is saved in the place.
- **Played once by probe (2026-11-27)**: the wait and the escape ran with no error. **Open**: the kill's own four
  (Gulp, Fed, Mend, Hack) never ran in game; how any of it looks under the place's lighting, on real avatars, the cost.

## 46. Kill All The Monsters: every gun's look worked out from its data (built 2026-11-30, seen in ror, unplayed)

The user: "I don't know why a weapon has a blue, purple, red or other color type effects, I don't know why one has more
echoes than other". Each paid gun had been pointed at the nearest starting kit (the UZI's 5 damage and the Machine
Gun's 42 drew the same cyan). The user kept gold, violet, pink and red ("the only one that is like standing too much is
the cyan") and found the effects too big in first person. `gunFx.KitFor(gun)` now works every look out of `TGun`; no
gun names a kit.

| What the data says | What it draws |
|---|---|
| How it fires (`FamilyOf`): `Pellets` over 1, else `Pierce` 3 or more, else a shot every 0.2 s or faster, else | the kit, so the colour: pink a spread (`ShotgunFx`), violet a line through the crowd (`SniperFx`), red a stream (`RifleFx`), gold single shots (`PistolFx`) |
| The damage a bullet does (`Damage / Pellets`) against its kit's own (`LOOKS.Damage`: 12, 24, 11, 160) | every template, the bullet, the casing, the light's reach drawn at the cube root of that ratio, held to 0.55 to 1.45 |
| `FireInterval` under 0.2 s | the layers past the punch (`ALWAYS`: Bloom, Core, Wash) thrown only that share of shots (never under 0.25), pixels and bricks that share of their count (never under 0.4): a hose flickers and puts out about one gun's light a second |
| `Pierce` | a thin ring across the shot and a few pixels out of the far side of every body a bullet goes on through (`Pass`) |
| `Knockback` | two fat rings thrown on along the shot off each body shoved, stopping 2.6 and 5 studs past it (`Shove`) |
| `CycleSound` (a pump, a break-action) | the casing leaves with the cycle (0.32 s); every other gun's at once |
| `FlashOffset`, `CasingPort` | where the flash sits and the casing leaves, when the model's own `Port` does not say |

- **A colour is a way of firing, nothing else.** A new plain gun gets its colour from its numbers. A special weapon
  (PlanWeapons.md) draws its own kit in its element's colour, never one of these four. A special with no element of its
  own that kills the way a plain gun does keeps that way's colour in its own kit (the Auto Shotgun's pink, section 49):
  never a hue picked for a reason the player cannot see.
- **First person draws the same effects at a quarter of their size** (`Tune.CLOSE_SCALE`, the user's number), on top of
  the size by damage; the bullet starts `CLOSE_SKIP` studs out. Rejected on the way: removing rings in first person
  ("the solution should not be remove them"), a share of the screen ("you made them tinier"), full size.
- **The kit's `Damage` is what its templates were made for**, not the cheapest gun of the kit (the violet kit was made
  for 160 damage; measured against 95 the Heavy Sniper's muzzle was 11 studs of white).
- **Additive light over a bright floor washes white**, more as a look grows: watch the biggest guns (Revolver, Machine
  Gun, Heavy Sniper) under the place's bloom first.
- **A look sized by data is a clone per gun**, made once at its size: nothing resized at run time.
- **A stand-in box hides its own muzzle** from first person's camera: the preview's muzzle sits on the box's top front
  edge.
- **A big kit is split across snippets** (`make_gun_effects_luau.py` writes `gun_effects_N.luau`).
- **Seeing it**: `Assets/effects/guns/preview.sh [data files]` (stale: section 50, "Films before ideas").
- **Open**: first person from the real viewmodel; the flicker at a held stream's real rate.

## 47. Kill All The Monsters: the Rocket Launcher, a shot you watch go and a blast (built 2026-12-01, seen in ror, unplayed)

The tier 4 Rare (PlanWeapons.md, Models.md section 23), the first special whose shot is a thing in flight:
`RocketLauncherFx` in `Assets/effects/guns/make_gun_effects_rbxmx.py` (`rocket_launcher`), drawn by `gunFx`.

**The hit lands with the blast** (`TGun.ProjectileSpeed`): the server finds where the shot stops when fired and deals
it when it gets there on `TimeCore.GameClock`; every client flies the shot at the same speed, so the blast and the kills
arrive together, the kills a round trip behind. The stopped-in body takes the full hit if still in the blast, the rest
`SPLASH_SHARE`, survivors shoved straight out (a shove, no hold). `tools/lune/crowd.luau` deals it the same way.

It draws a back blast out of the exhaust (the kit's `Pan` at the gun's `Port`, every layer along +Z with
`EmissionDirection` Back); the model's own `Rocket` mesh in flight (`TLook.BulletPiece`) on a Neon flame with fire
pixels and hanging puffs behind, the one in the launcher hidden until the next is pushed in (gunAction); a blast upright
at the end of the flight with section 51's glow over a fireball of big pixels; on a floor within half the radius a
square ring out to the reach (the hitbox), a scorch and the floor's bricks. What it kills is thrown out of it
(`Utils/blasts`, `EnemiesController.startRagdoll`'s `BLAST_OUT` / `BLAST_UP`), and the view shakes by nearness
(`gunFx.OnBlast`).

- **A blast's look is drawn for its radius** (`TLook.Radius` 17.5; another `SplashRadius` scales Blast and Ground,
  `BlastScale`).
- **Its sounds** (Sounds.md section 8): launch and reload are WeaponController's (`Sound`, `CycleSound` at
  `CycleDelay`), flight and blast `gunFx`'s (`FlightSound`, `BlastSound`, outside the bursts' budget).
- **A third-person camera sits where a back blast goes**: every back layer stops within about three studs (drag), the
  puff lives 0.6-0.9 s.
- **A square ring facing the camera, 17 studs wide, reads as a pane of glass**: only the ring on the floor shows reach.
- **The fireball is sized to the blast, not the bullet**: pixels 3.4 to 7 studs, 16 to 22, thrown 10 to 30 a second.
- **Soot that hangs buries the next target**: 1.0-1.6 s at a rocket every 0.6 s.
- **Seeing it**: `ROR_REE=<dir with target/release/ree> Assets/effects/guns/preview_rocket.sh` from the repo root
  (`rocket_side`, `_blast`, `_reload`, `_shooter`). The model's textures are private: the script lays the downloaded
  meshes and baked `color.png` on by path, so its colours are not the game's.
- **Open**: the blast under bloom; first-person back blast and flight; ragdoll throws on real rigs; a crowd of blasts
  against fxBudget.

## 48. Kill All The Monsters: the Grenade Launcher, a lob, a bounce and a blast (built 2026-12-01, seen in ror, unplayed)

The tier 3 Rare (PlanWeapons.md, Models.md section 24): section 47's flying shot with an arc. `GrenadeLauncherFx` in
`Assets/effects/guns/make_gun_effects_rbxmx.py` (`grenade_launcher`), drawn by `gunFx.Lob`.

**The lob is traced, not simulated.** `TGun.Lob` (Gravity, Hang, Bounce, Slide, Fuse) makes a shot come down on the
aim: over the ground at its `ProjectileSpeed` after a `Hang`, leaving a few degrees over the aim, near the barrel's
line. `GunsCore.Lob` walks the arc in 1/30 s steps from the head with a cast each side hands it (`TLobCast`:
WeaponService and RangeService their bodies, WeaponController its drawn ones, all the arena through sightCast): **a
body stops it and it blows; the arena bounces it once** (what went into the surface comes back at `Bounce`, what ran
along it keeps `Slide`), and it blows on the next thing it meets or `Fuse` seconds after the bounce. The server deals
the blast where the arc ends when it gets there; every client draws the same arc, so the blast and kills land together.
The shooter's shot is the aim itself, not lined up (lined up, the arc would land behind the body aimed at).

| Moment | What it draws |
|---|---|
| The shot | a short gold flash, a fat ring, pixels, a ring of soft grey smoke pushed out of the fat barrel that slows and hangs (a launcher's shot is a push, not a bang); the drum turns a sixth (gunAction's Cylinder); no casing |
| The grenade | plain boxes in the gun's colours, its first leg drawn from the muzzle onto the head's first stop in the same time, nose along its flight, spinning; sparks cooling to red every 0.8 studs and a thin grey line of smoke |
| The bounce | `Bounce`, +Y off the surface: a white-hot tick, a fat ring flat on it twice a bullet landing's size, sparks flung low, the surface's dust and pixels, a few bricks, the surface's impact sound; then it tumbles end over end (`LOB_TUMBLE`) |
| The blast | `Blast`, upright: a white-hot heart, bloom, section 51's glow (its `Shrapnel` is the streaks), a dome of fire pixels thrown up more than out so it stands over the crowd, sparks, a short grey puff |
| On the floor under it | `Ground`: a THIN ring out to the reach (the hitbox), its echo, a faint small pool, a scorch, the floor's pixels, a ring of dust rolling out, bricks |
| What it kills, the view | as the rocket's (`Utils/blasts`, `gunFx.OnBlast`) |

- **A fat ring 24 studs wide is a slab over the crowd**: thin ring, faint smaller pool, or the fire is lost behind
  the bodies.
- **The fire has to stand over the crowd**: thrown up (spread 70, rising), it reads from behind them.
- **A muzzle light at 2.2 times a muzzle's spilt over the floor**: 1.4.
- **The shot leaves the actual tip** (the user: "the grenades don't come from the actual tip of the gun"): the first
  leg is drawn from the muzzle itself onto the head's arc's first stop in the same time, so it still lands where dealt.
- **The arc fits how the gun is held** ("the arc might be too large"): held level, a 0.22 s hang left 30 degrees over
  the aim. Now 0.08 s hang, 60 fall, 150 speed: 5 degrees at 40 studs, 11 at 120. A flat lob meets things fast, so
  bounce 0.2 and fuse 0.3 (more hopped past its fuse and blew in the air): a hop of about 5 studs off the floor.
- **A streak along its flight is squashed WIDE** ("these things should not be rotated?": the shrapnel stood across its
  flight, a ring of dashes from above). Negative `Squash` (section 43). Check from above with the layer alone.
- **Seeing it**: `ROR_REE=<dir with target/release/ree> Assets/effects/guns/preview_grenade.sh [side|shooter|bounce|blast|drum]`
  from the repo root. Numbers: Balance.md section 3. Sounds: Sounds.md, "The Grenade Launcher".
- **Open**: first person from the real viewmodel; the arc on a real map's decks and stairs.

## 49. Kill All The Monsters: the Auto Shotgun, the shotgun's pink at three shots a second (built 2026-12-01, seen in ror, unplayed)

The tier 2 Rare (PlanWeapons.md, Models.md section 25). Its mechanic fits today's data, so the whole of it is the look:
`AutoShotgunFx` (`auto_shotgun` in the guns generator; a special draws `<ModelName>Fx`), counts in
`LOOKS.AutoShotgunFx`.

**Its colour is the shotgun's pink** (section 46): it was first drawn green for a reason a player cannot see, and the
user: "it was saved that the color of the effects could only be some types and don't go outside of them". What makes it
its own is its shapes: the brake's fans, the shell out of the port, a smaller flash at a faster rate.

Its own shapes: the ported brake's fan of flame streaks out of each side (`JetL`, `JetR`), widest along the barrel,
stopping 4 to 7 studs out; the shell kicked out of the port at once (no pump); a smaller flash at a faster rate; pellets
as short pink comets with `SpeedJitter`.

The muzzle's layers are thrown from the `Muzzle` template's frame (`kit.muzzle`: +Y out of the barrel, +Z the gun's
right), so a side jet is `EmissionDirection` Front or Back; `SpreadAngle` X fans it along the barrel (40), Y across (14).

- **A green floor hides green effects**: preview on the baseplate's grey, as the game's map.
- **A flash the Pump Shotgun's size three times a second whites out the view**: everything about two thirds (bloom
  7.5 to 4.6, core 3.6 to 2.6, rings 2.8 / 2.0, light 1.2).
- **The brake's jets read at 0.8 to 1.1 studs**, thrown 24 to 44, six to eight a side (a quarter stud did not).
- **A streak along its flight is squashed WIDE**: `kit.emitter` now refuses a positive Squash on VelocityParallel.
- **A burst thrown along fixed directions is a stamp** ("all of them form a '+' shape"; a plus reads as a health
  pickup): the top jet went, and each side is a fan with its streaks at a different angle every shot. Look at it from
  where the player looks (behind the gun) for the shape the directions draw together.
- **Seeing it**: `ROR_REE=<dir with target/release/ree> Assets/effects/guns/preview_autoshotgun.sh [side|shooter|muzzle|crowd|close]`
  from the repo root (`close` holds the full-size gun, so its shell flies past far bigger than first person's).
- **Open**: the fans and flash under bloom; first person from the real viewmodel.

## 50. What Guns N Goblins' effects taught (studied 2026-12-01; six ideas filmed, liked, in the game, unplayed)

`../Guns N Goblins` is a Unity game ripped by AssetRipper (DOTS crowd of flat sprite goblins, a PS1 look, bought
particle packs). Its look has nothing for us; **what it does at each moment and with what numbers** does. The user asked
for before / after films of every idea before anything went in, liked all six, and they went in the same day.

### Reading a Unity game's effects

- **Where they are** (`AssetRipper_export_*/ExportedProject/Assets`): effect prefabs in `GameObject/*.prefab` (one
  ParticleSystem a layer); the code that fires them in `Scripts/Assembly-CSharp` (`ParticlesManager`,
  `UnitVisualSystem`, `BossFx`, `HudFx`, `ScreenFx`, `SlowMotion`, `CamShake`, `CameraFOVManager`, `Hitmarker`); a
  shader's knobs in its Properties block; tuned numbers in `MonoBehaviour/*.asset` (`GameSettings.asset`, one a
  weapon). Numbers baked into a DOTS subscene (`StreamingAssets/EntityScenes`) cannot be read.
- **Read the prefabs as numbers, not by eye**: `python3 -I tools/unity/psdump.py <Assets> <prefab or folder>` prints
  every system (life, speed, size, colour, bursts, shape, modules on, renderer mode, material, texture, blend), a whole
  folder in seconds. In compiled scripts read the `Execute(ref ...)` bodies and `OnUpdate`, skip the boilerplate.

### What it does that was worth taking (and its numbers)

| Moment | Theirs | Ours now |
| --- | --- | --- |
| A body dies | every corpse fades to a "dying colour" as it drops, so the dead read apart in a crowd | corpse ash (below) |
| An overkill | at 4x max health, as ours; chunks bounce leaving trails, and one piece pops up over the rest, spins, bounces at 0.7 and lies 2-3 s | the big brick (below) |
| A crit | chance a shot, double damage, its own burst and sound, a number 2x the size in orange | the Crit tier and number (below) |
| An overkill and pierce | the bullet keeps the pierce it would have spent, at 75% damage after | the same, in WeaponService |
| Each heavy shot | the view narrows 2 degrees (pistol, rifle) or 4 (shotgun, rocket), 1-2 while aiming, and lerps back | ShotFov (below) |
| A muzzle | flash rings 0.18-0.25 s, a dynamic light, smoke wisps at 6% opacity rising 1-2 s | the wisp, only after a stream (below) |
| A kill's loot | XP crystals bouncing with sparkle trails; a "super loot" geyser | the jackpot (below) |
| The boss dies | a kill blast, then six explosions on the body closing in (1.5 s apart down to 0.46), each narrowing the view 10 degrees and shaking harder, a 2 s build-up sound, the final blast narrowing it 50 | not in the game |
| A barricade hit | its shake grows with how many attack it (0.012 + 0.1 x n / 200) | none (no barricades now) |

Already as good or better here: the overkill rule, damage numbers, the camera shake (their trauma model is ours), muzzle
and impact lights, surface-coloured debris, kill coins with trails. **Not to copy**: their stretched streaks and fire
puffs (our particles are pixels, section 30), a physics push on every enemy from every bullet (we shove only by
`Knockback`), the white screen flash, slow motion on a level up.

### The six in the game, where and how

- **Corpse ash** (`EnemiesController`, `stepCorpseHighlight`, `Tune.CORPSE_ASH_*`): after the killing blow's flash, the
  corpse's own Highlight fills in ash (38, 36, 42) to 0.35 transparency over 0.3 s. **Enemy rigs carry their texture as
  `MeshPart.TextureID`, not a SurfaceAppearance**, so `Color` cannot tint them; the Highlight is the one tint, and the
  first to give way over the 255 cap (under about 215 alive it shows).
- **The overkill's big brick** (`enemyImpacts`, `Tune.HERO_*`; `thrownPieces.ThrowHero`; a head until 2026-12-27, section
  142): one 2x2 brick in the colour the monster is known by, popped off its top 14 to 16.5 studs a second up (9 more far
  from the eye, over the crowd), hanging in 0.62 of the bricks' fall, end over end, bouncing three times at 0.6 with a few
  voxels knocked off its floor, and standing right way up 0.75 s before it sinks. No trail behind it (the user's). A hero
  piece is a `THero` on the piece (nil elsewhere), so other owners' pieces are untouched.
- **The shot's zoom** (`WeaponController.ShotFov`, `Tune.SHOT_FOV_*`, read by `TweensController` and
  `RangeController`): a gun that is no stream (`FireInterval` 0.25 s or more) narrows the view by 0.8 plus its kick in
  degrees, at most 4, half while focused, easing back on a 0.2 s time constant. A bigger punch replaces what is left; a
  view at rest is not written.
- **The barrel smoke** (`gunFx` `stepWisps`, `Tune.WISP_*`): a stream of 0.5 s or longer (shots no more than 0.3 s
  apart) leaves faint grey puffs off the muzzle for 2 s, thinning to none; a new shot stops it. Every kit's Muzzle has
  `Puffs`; first person at half size.
- **Crits** (`GunsCore.Tune.CRIT_*`, `WeaponService.shoot`): one roll a trigger pull at 10%, every pellet doubled, flown
  shots too; the flag rides `Enemies.DamagedMultiple` / `KilledMultiple`; the client draws the `Crit` tier (the
  Overkill template's Bloom, Core, Frame, Flecks at 0.8 of its size, its own pool) and a `Crit` number (52, white to
  orange to red), with `Enemies.Crit` (Sounds.md section 8). The range has none.
- **Overkill keeps the pierce** (`GunsCore.Tune.OVERKILL_PIERCE_KEEP`): a body this shot's damage (times the Damage
  card) brings to 4x its max health costs no pierce, and the pellet goes on at 75%. The client still lines up by the
  gun's own pierce, so its drawn line can stop a body short.
- **The jackpot** (`RoundCore.JACKPOT_*`, `CoinsController`'s `Jackpot`): 2% of non-boss kills pay 5x Gold; up to 22
  coins thrown all round higher and wider under the Overkill layers in gold.

Balance: a crit is +10% to every gun alike, the jackpot about +8% to kill Gold, the pierce refund helps a heavy gun in
a weak crowd. On 2026-12-01 `tools/lune/guns.luau` and `run.luau` modelled none of them.

### Films before ideas (`Assets/effects/gng`, its README)

`preview_gng.luau` films each idea twice through the game's own modules, Before and After (the idea added in the film
alone), and `preview.sh [scenes]` lays them side by side (`preview/<Scene>.mp4`). Mode `Game` films the game's code with
nothing added: run it after an idea goes in.

- **Show a reference's ideas as films before building any**: the user picks from films, not from a list.
- **A film is two passes**: record the scene (the script moves `Workspace.CurrentCamera`; ror keeps `camera.json`),
  hold the pooled parts' jumps (`trex/fix_playback.py`), play back along `--camera-track`. A field of view punch is
  only seen this way.
- **A sound film**: log every cue as `SND ...`, then `trex/mix_sounds.py` with ONE `--gain` for both halves, each its
  own file (a side-by-side carries one soundtrack).
- **Frame it as the game does**: a stand-in player holding the gun, the camera over its shoulder 10 studs or more
  behind the muzzle; bodies spread wider than their arms' span; corpses seen from above. First person: the gun low and
  to the side, its casings left out.
- **Older films have gone stale**: `guns/preview.sh` and `trex/preview_hits.sh` (their stand-in Core lacks `GunsCore`;
  `preview_hits` uses `gun.Fx` and `StarterSmg`). `gng/preview_stubs` has a Core that works: point them at it.
  `gunFx.Shot`'s boss hit needs its `At`.
- **Tool paths in the script**: `gng/preview.sh` defaults `ROR_REE`, `ROR_ROBLOX_CONTENT` and `ROR_RUR` to this
  machine's places (the scratchpad is cleared mid-session).

### The Fireball's (2026-12-03: two filmed, the tail taken)

- **A scene object is read by cutting its subtree out of the scene** (the GameObject, its components, its Transform's
  children) into a file `psdump.py` reads; cut by the `--- !u!` document headers, never parse an 8 million line scene
  whole. Their cast is an arm throw with the ball spawned at release.
- **Taken, the tail**: `FireTrail` lays a flame every third of a unit by distance (life 0.25) and `SmokeTrail` soot
  every 0.43. A Roblox emitter has no rate over distance; ours is emitted from a box stretched over the way the ball
  came each frame (section 56).
- **Not wanted, the flicks** (burning chunks with collision on, landing round the blast). **Read every module a
  reference effect has on (collision, sub-emitters, inheritance) before filming it**: the first film left collision
  out, and the idea with it.

## 51. Kill All The Monsters: an explosion's glow (built 2026-12-01 on the rocket, liked, then on five more; seen in ror, unplayed)

The user: the grenade's explosion "has more little details" than the rocket's; make it better "with glowing vfx, like
the ones of BeACastleLord". The rocket's blast was one yellow blob of big squares under soot. Five layers of light made
the difference; liked, then put on the other explosions, and this is where the next one starts.

### The five layers

Functions in `Assets/effects/pistol/make_pistol_effects_rbxmx.py` (imported as `kit`): `kit.afterglow`, `kit.rays`,
`kit.streaks`, `kit.pops`, `kit.glints`. Numbers are the rocket's, for its 17.5 stud blast (`kit.GLOW_RADIUS`), with a
fireball of pixels 3.4 to 7 studs out to about 9.

| Layer | Sprite | Life | What it does | Why |
|---|---|---|---|---|
| `Afterglow` | soft | 0.4 to 0.5 s | one glow 14 growing to 20 studs, 40% see-through, behind the fire (ZOffset -0.5), pale to the hue to deep | the bloom is gone in 0.13 s; this keeps the fire standing in light instead of going out with the flash |
| `Rays` | block, VelocityParallel, Squash -2.8 | 0.16 to 0.26 s | 12 to 16 bars thrown every way at 34 to 52, Drag 9: they open, hold and die where they stop; 30% see-through, Brightness 2 | light, not things (even width, light falling away, faint ones overlapping) |
| `Streaks` | block, VelocityParallel, Squash -2.4 | 0.3 to 0.5 s | 18 to 24 thrown at 60 to 110 in an 80 degree cone up, falling at 45, white-hot to the hue to ash | shrapnel on arcs: the "little details" |
| `Pops` | block, half light | 0.55 to 0.8 s | 6 to 8 thrown at 45 to 70, Drag 5 (they stop 13 to 20 studs out, past the fireball), nothing for 40% of their life, then 2 to 2.8 studs white-hot cooling through the fire | the blast rolls on round its edge after its heart is gone; a delay with no delay property |
| `Glints` | block | 0.7 to 1.2 s | 14 to 18 points 0.8 studs across drifting out at 16 to 34, their see-through flickering (0, 0.7, 0, 0.8, 0.1, 0.75) | a twinkle left after the fire |

Each takes its kit's colours (a pale, the hue, a deep, what it cools to) and a `size`; `reach` (speeds and fall) follows
`size` unless given. For another radius pass `radius / kit.GLOW_RADIUS`, or the ratio of its heart to the rocket's 9
when its heart says more than its reach:

| Explosion | Scale | Colours | Counts (code) |
|---|---|---|---|
| Rocket Launcher (`RocketLauncherFx.Blast`) | 1 | the rocket's fire | `gunFx` LOOKS |
| Grenade Launcher (`GrenadeLauncherFx.Blast`) | 12 / 17.5; no Streaks (its `Shrapnel` is them) | high explosive | `gunFx` LOOKS |
| Exploding Zombie (`TelegraphFx.Blast`) | size 1.5 / 17.5 a stud of radius, reach 15 / 17.5 | the warning's, recoloured per palette (`RECOLORED`) | `telegraphFx` `BLAST_GLOW` |
| Orbital Cannon's slam (`HumanFx.OrbitalSlam`) | 1.8 | the beam's red | `orbitalFx` `SLAM_GLOW` |
| Decoy's pop (`HumanFx.DecoyPop`) | 12 / 17.5 | the doll's pink | `decoyFx` `POP_GLOW` |
| Nuke (`NukeFx.Blast`) | 2.2 | gold fire | `nukeFx` `GLOW` |

A layer keeps its name in every kit, so a count table is one entry a layer, and every kit's emit skips a layer its
template lacks: the code can ship before the templates are run into the place.

### What the renders sent back

- **Pure light over the sky burns to white boxes**: pops at half light (`kit.SHAPE_EMISSION`) keep the fire's colours.
- **A pop thrown with the fire goes off inside it**, unseen: thrown past its edge, it reads.
- **Glints at 0.45 studs were nothing from 25 studs**: 0.8.
- **A small heart wants its glow bigger than its reach says** (the Exploding Zombie's: 1.5 times its own radius).
- **A kit that already throws its own rays and flecks gains nothing** (the Eye Book's, tried and taken out): the glow
  is for a blast that reads as a blob. Look at what the kit already draws first.
- **Every layer stays inside the blast from over the shoulder**: check each explosion from the shooter's camera too.

### Checking it (what cost time)

- **Render the Before first, before touching any source**: every preview regenerates its templates from the generator,
  so a before rendered after an edit is an after. A lost before is rendered from a copy of the generator with the new
  layers stripped and `HERE` set to the kit's folder.
- **A frame sheet across a whole clip misses a blast of a fifth of a second**: sample its own half second at 10 fps,
  before above after.
- **A preview that draws nothing is broken, not the effect**: read its log's `"status"` (`yielded` is a harness waiting
  forever, with no error) and `script error` lines before judging. Previews rot as modules move (a module moved to
  GlobalClient, `fxBudget` requiring GraphicsQualityController, a requirement by the PlayerScripts path): mount or stub
  them, and copy `StarterPlayerScripts.GlobalClient` into PlayerScripts as the telegraphs' harness does. Find a wait on
  a moved module with prints in a scratch copy of the harness.
- In zsh an ffmpeg filter's `$F:text=...` reads as a path modifier on `$F`: write `${F}`.

Films, before beside after: `Assets/effects/guns/preview/rocket_blast_before_after.mp4`, `rocket_shooter_`,
`grenade_blast_`, `grenade_shooter_`; `telegraphs/preview/explosion_before_after.mp4`;
`abilities/preview/orbital_before_after.mp4`, `decoy_pop_`; `items/preview/nuke_slow_before_after.mp4`.

**Open**: the glow under the place's bloom; a crowd of Exploding Zombies going off together.

## 52. Kill All The Monsters: the Spatula, a swing, its polish and the bodies it bats (built 2026-12-02, seen in ror, unplayed)

Kit `SpatulaFx` (`Assets/effects/spatula`, its README), drawn by `src/Global/Client/Utils/spatulaFx.luau` from
`SpatulaController`; the swing's motion is `spatulaMotion` (pure: the game and the preview pose the same numbers). The
colour is the blade's own polished gold (section 46: a special keeps its own colour), white-hot at every punch.

| What | Template | How |
| --- | --- | --- |
| The polish, at rest | `Sparkle` (Image 97254705028279; `Shine` in a place without it) | the reference model's own spark (`make_spatula_sprites.py`: a dot, a cross, a long-armed four-pointed star breaking apart and cooling to orange, a 4 x 4 flipbook over 0.8 s), born in a box riding the blade and locked to it, every 0.16 to 0.4 s, more often as the flip charges; the mask's breath in the polish's gold, a flash at each strike, shimmering when the flip is due (`spatulaMotion.Glow`) |
| The charge | the model's `Charge` cells | nine Neon cells in the blade's three slots, a row lit for each third of the way to the flip, rising to the tip; all three pulse while the flip is due (first person's copy takes their Transparency) |
| The swing | `Slash` (a Trail) | two attachments on the blade's root and tip each frame, a solid ribbon (no texture) lit only through the cut (`spatulaMotion.IsCutting`: from the draw back's end through the follow-through) |
| The blade crossing the front | `Smack`, `Wave` | a flash and a 2.4 stud square ring facing along the swing at the blade's middle (its tip in first person); light streaks fanned flat across the sector, stopping at its reach (12 studs, the flip's 16) |
| Its reach: the air | `Air`, `AirFloor`, `Dust` | a crescent of upright glowing streaks (the pixel sprite repeated along a curved Beam) sweeping out to exactly the reach over 0.26 s, and a dotted arc on the floor marking where the damage stops (the dots are the blade's holes); dust along it. Each half of the sector is one Beam bent into a circle's arc (CurveSize 4/3 tan(angle / 4) of the radius) |
| A body batted | `Bat`, `Trail` | a ring and pixels where it leaves, sparks off its middle every 0.025 s as it flies |
| The flip | `Flip`, the ghost | a big flash, a flat 8 stud ring, rays, hot streaks up, glints; a copy of the spatula's mesh grown 2.6 times about the grip (0.6 of that in first person) swung with the real one, fading 0.3 s after the strike |
| A flip's body landing | `Land` | a pool and a flat ring as wide as its burst, section 51's glow at that size, pixels and dust; a shake within 40 studs |

- **What a swing meets is the server's, what it throws is worked out on each client.** The server bats a body it kills
  along SpatulaCore's flight; each client keeps the swings it saw (`launches.Swing`) and, when the kill arrives, throws
  the corpse on the same flight from where it stood, so it flies through the bodies the server is hitting. A launched
  body is never burst as an overkill.
- **A swing's trail lights by the swing's own timeline, never by speed**: lit by the blade's speed, walking and turning
  lit it, and a soft glow stretched along it read as "particles circles" (the user, playing it in first person).
- **Sparks on a moving blade are born in a box riding it, locked to it**: thrown at points round the blade they were
  left behind as a trail.
- **The preview takes the game's numbers** (a wave 1 Basic's health, the smack's and bowl's), or every body dies to
  every blow and the whole crowd flies on the first swing.
- **First person**: the wave leaves 2.5 studs out along the swing at 0.7 of its size (from the eye it filled the
  screen); the smack flashes at the tip.
- **Show a melee weapon's reach with a quick effect over the damage area** (looked up: a bright arc in front, a ring
  growing out on the ground, a shake), gone fast; Roblox games draw slashes and wind as curved Beams. A soft glow along
  the arc was bright only at its middle; the pixel sprite repeated along it (Wrap) reads. A Beam's ribbon lies along its
  attachments' Y and its curve leaves along their X (filmed in ror).
- **The reference's sparks were asked for by the user**: four-pointed stars section 30 otherwise keeps out, so only
  the reference's long-armed ones in gold and orange, never a fat plus.
- **The range shows it all**: a dummy the smack kills flies the server's flight, lies where it lands and hops back onto
  its stand (`RangeController`'s `flown`).
- **Played by the user in first person (2026-12-02)**: the sparks and the cells were liked as they were. **Open**: the
  locked sparks and the cut's solid ribbon are seen in ror only.

## 53. Kill All The Monsters: the Poison Flask, a throw, a break and a puddle that melts (built 2026-12-02, seen in ror, played by probe only)

Now the Potion Flask (tier 1 Mythic, below). Kit `FlaskFx` (`Assets/effects/flask`, its README), drawn by
`src/Global/Client/Utils/flaskFx.luau` from `FlaskController`; the throw is `flaskMotion` (pure). Authored in the poison
green of the model's own ramp, its palest made mint (the ramp's lemon burnt yellow under bloom).

**The throw is traced, as the grenade's**: the flask leaves the hand `FlaskCore.Tune.RELEASE` (0.15 s) after the press
on the lob `GunsCore.Lob` traces from the head (`Bounce` 0); the server (`WeaponService/Spells/Flask`, `RangeService`)
breaks it when it gets there, every client draws the same arc (`WeaponController.TraceLob`), its first leg from the
hand, and `FlaskCore.Floor` finds the puddle's floor on both sides. At the release the held flask is hidden and a copy
of its own mesh flies, tumbling. The break throws glass, a crown of liquid and section 51's glow at a splash's size,
the cork landing in the puddle.

- **The puddle is smog**, picked from four variants that draw different things (a see-through pool, jelly domes, smog,
  acid: `variants/`, its README and films); the others stay on the bench. Puffs roll out to the reach (`FogRoll`), a
  low bank churns in a flat box with spores rising (`FogBank`), curls roll back in at the edge so where the damage stops
  reads (`FogCurl`), a dark stain lies under it (one flat particle given its lifetime), and in its last 0.9 s the bank
  stops and its puffs lift off. Sent back before it: pixel rows of a dark rim and Neon middle ("too pixelated and
  doesn't really go with the style that we have", with a square ring), then a smooth splat picture ("I don't like the
  potion flask effect that leaves on the floor").
- **A Rate and a one-particle burst are what fxBudget never thins**: the bank's Rate and the curls are times the
  graphics Scale, read as each puddle is laid (one player throwing nonstop kept 412 particles alive at Scale 1).
- **A body in it**: each tick a faint flash, no flinch, no hit sound; the server's tick staggers nothing
  (`DamageMultiple`'s `isTick`), or a body standing in it would never land a blow. A kill melts (never an overkill
  burst, its ash the puddle's colour).
- **The glowing middle at a light green Neon was a yellow slab** under bloom: a deep green at 40% see-through.
- **Show and hide only the parts that are drawn**: showing the flask again wrote Transparency 0 on the unseen `Frame`
  box `buildGunTool` reads the gun's axes from (a grey box in the hand).
- **First person's flask is kept 3 studs out** (`flaskMotion.Tune.FIRST_PERSON_NEAREST`), the grab forward. **A
  wind-up of 0.05 s read as a push**: 0.08 to the draw back, release at 0.15.
- **A MeshPart's MeshId cannot be set by a script and ror's `--set` reaches only parts there at load**: the preview
  puts a flying copy's mesh on a SpecialMesh.
- **Open**: the smog on real slopes and decks; a melt under the real corpse Highlight.

### The Potion Flask's five potions (2026-12-09, seen in ror, run in a lobby playtest)

Each throw is one of five potions, every 8th the big one (`FlaskCore`, PlanWeapons.md).

- **One kit, painted**: everything is authored in the poison's green and `flaskFx` paints it per throw
  (`kitLayers.Painted` with `fxPaint.Of(GREEN, colour)`, `fxPaint.Apply` for the held fumes, drips and bank): only the
  green family moves, so glass, glare and cork keep their colours. Colours are the model's ramps' middle tones
  (`flaskFx`'s `COLORS`); a body in a puddle sizzles, melts and ashes in that puddle's colour (`flaskFx.PotionAt`).
- **Each potion's own extras over it, in its own colours** (`make_flask_effects_rbxmx.py`): `Break<Potion>` where it
  breaks and `Puddle<Potion>` in the smog's box (Rates for a 9 stud puddle, scaled by area).
- **The big one**: the shatter at 1.5 times (`FlaskCore.Tune.BIG_REACH`) with `BreakBig`, a harder, wider shake; in
  the hand the potion grown 1.45 times about the grip (first person's copy takes the Size through ViewmodelController's
  mirrors), brighter, with `HeldBig`.
- Films: `Assets/effects/flask/preview.sh` (`play`, `close_<Potion>`, `big_<Potion>`, `top`, `fp`).
- **Open (2026-12-09)**: the new templates are in the Lobby and AFK places (the AFK one checked 2026-12-11); the
  Game place needs `flask_effects.luau` run in (`tools/studio_mcp.py run ... --save`); until then a match draws the potions painted with
  no extras. The sound round.

## 54. Kill All The Monsters: the Lightning Staff, the reference pack's lightning, a chain and a thunder strike (built 2026-12-02, redrawn whole 2026-12-03, seen in ror, run in a probe)

Kit `LightningStaffFx` (`Assets/effects/lightning`, its README), drawn by `src/Global/Client/Utils/lightningFx.luau`
from `WeaponController` and `StaffController`. Mechanics (Models.md 28, Balance.md section 3): the bolt chains body to
body (`TGun.Chain`; the server picks the order, `GunsCore.ChainOrder`, and tells every client, `Weapons.Chained`);
every 6th cast calls a thunder strike on the floor where the shot stopped, 0.3 s later (`TGun.Strike`,
`GunsCore.IsStrike`). The staff's five nested violet cubes (`Charge1..5`) count the casts to it.

**The look is the reference pack's** (the user: "look at the effects and animations of Awakened Mage (SamusDev)"; its
`thunder_strike` pictures read pixel by pixel): violet and lilac with a white flash. The violet overrides the crystals'
teal because the user pointed at the reference.

- **A strand** is four Beams on one pair of attachments (`BoltCore`, `BoltGlow`, `BoltShade`, `BoltHalo`) with ONE
  whole drawn bolt stretched over it, in three shapes by length over width (3, 7, 15, the nearest picked), four frames
  each in three stages (whole, broken, dust: `make_lightning_sprites.py`). **A bolt's beats**: white flash (14% of its
  life), dark violet (`BoltShade` alone, to 26%), lilac (to 50%), broken (to 72%), dust fading; each beat another
  shape, held through it, outlined in dark violet (`BoltHalo`). A crackle (forks, arcs) has no dark beat and swaps 30
  times a second. Pooled per host.
- **The strike** is three bolts from 55 studs up, 0.05 s apart, a flat ring out to the reach (the hitbox), section
  51's glow in violet, bricks, a big light, a shake by nearness; called first by a square ring closing in on the floor
  and arcs drawn into the staff's head. The cast has no rings: the bolt leaving the crystal is the flash. First person
  draws no forks off the crystal and the gather at a third.

Engine and ror facts:

- **A Beam lays its picture's HEIGHT along its length** (ror samples `uv.yx`, calibrated against Studio with an arrow):
  save frames standing up.
- **A Beam's Transparency is worked out at each segment's ends**: at `Segments` 1 the two ends' fades blended across
  the whole bolt. 24 segments.
- **ror draws nothing of a Beam whose Transparency starts at 1**: start the fade at 0.95.
- **A strand faded by its Brightness must be additive light**: paint went black as it fell. Paint layers (the dark
  beat, the edge) are switched on and off, never faded.
- **A white bolt over a pale sky is not there**: bright cores edged in a darker violet.
- **A glow's faint tail raised stood as a pane of glass**: cut it off.
- **A strand is never moved to another host**: one that had ridden the staff drew nothing reused for the sky.
- **ror keeps what it read of a path** (a picture redrawn under the same name drew as the old one): the `--local`
  build names copies by contents, and `preview.sh` renders `--no-service`.

### Round 2: the user's recording of the range (2026-12-03)

The user's recording at the range (`~/Videos/lightning.mp4`), read frame by frame: every shot was a straight band with
a sawtooth repeating in it (a strip tiled every 7.5 studs), its first beat a white plank. It showed at the range's
distances (30 to 60 studs, a high camera); round 1's renders stood 16 to 34 studs off. The pack's pictures said what was
missing: **a bolt is drawn whole, end to end**, pointed at both ends and fat in its middle, zigs crossing its whole
width at 40 to 60 degrees, branches that hook back, a white core in a lilac body in a hard dark outline.

- **Never tile a drawn bolt along a Beam**: a tile repeats as a sawtooth and its zigs only wander inside the strip.
  Stretch one whole bolt over each strand (TextureMode Stretch).
- **Bow every strand with the Beam's curve**: both attachments' X axes lean off the line to one side (`CurveSize` a
  third of its length each). A Beam leaves Attachment0 along its X and comes in to Attachment1 along its X.
- **Lightning is a jagged walk at two scales**: legs of 6 to 16 pixels with a long one of 18 to 36 now and then,
  swinging across the strip, kinks of 2 to 5 pixels inside each. Smooth curves read as wire, even legs as a rhythm,
  wide spacing as a worm.
- **One light Beam draws a white core in a lilac body**: core opaque, body 0.3, tinted lilac at Brightness 2, so only
  the middle saturates white. Never add the glow on the body (the whole bolt went white, a slab close up).
- **A bolt holds its shape through a beat and is another at the next**; crackles still swap fast.
- **Measure at the distances the player sees**: `preview.sh high` is the range's camera and distances;
  `preview/round2_vs_recording.mp4` is the recording beside it.
- **A recording that does not match the place's templates is another copy of the kit** (it was cyan, from an older
  saved copy): say so before changing anything for its colour.
- **An Image id read off a Decal too soon can come back a digit short**: `upload_sprites.py` takes an id once two reads
  agree; after an upload, check every id against its Decal.
- **Open**: the 84 pictures are uploaded (`images.json`); the templates were in the Lobby's Studio unsaved on
  2026-12-03, the Game place's still to run in. Run by probe (no errors), never seen in Studio. The bolt and strike
  under bloom; arcs on real rigs at a real crowd's spacing; the sound round.

## 55. Kill All The Monsters: the Laser Cannon, a beam held on (built 2026-12-02, seen in ror, unplayed)

The tier 4 Legendary (PlanWeapons.md, Models.md section 29). `src/Global/Client/Utils/laserFx.luau` on
`Effects.LaserCannonFx` (`Assets/effects/laser`, its README), on the five house sprites only.

**The beam is a stream of ticks** (`TGun.IsBeam`): damage every 0.1 s down the whole line, each body behind the first
taking `TGun.PierceKeep` of the one before (Balance.md section 3). No new network event: each tick is a plain
`Weapons.Fire` / `Weapons.Shot`, and every client joins a shooter's ticks into one beam that lives while they keep
coming (0.16 s for the shooter's own, 0.3 s for others'). The shooter's beam follows the aim every frame (`laserFx.Aim`);
others' ease to each tick's target. It lights in a burst (out over 0.07 s at 1.9 times its width, the view narrowing 3
degrees), throbs and grows over 1.4 s of steady fire, burns where it lands (its first touch a small blast with section
51's glow), and collapses outer light first, the core a hairline to the end.

- **Red added as light over grass is orange, over a bright sky white**: the body is red PAINT (LightEmission 0); only
  the white-hot core and the racing pixel rows are light.
- **A wide ribbon of haze is a hard-edged sheet close up**: the glow is a narrow band.
- **Two ribbons on the same ends draw in no reliable order** (ror drew the body over the core whatever their ZOffsets):
  the core's ends are lifted 0.25 studs toward the camera each frame (`CORE_LIFT`). Check it in the engine.
- **Fat rings off the muzzle are panes of glass from beside the cannon**: smaller than a gun's. A big soft glare at the
  crystal blew the over-the-shoulder view white: 2.0 studs, mostly see-through.
- **A sweep writes a short scorch**: one every 0.9 studs its end moves (up to 6 a frame, so no gaps), paint as the
  Orbital Cannon's ember (`LightEmission` 0.25, big enough to overlap, the white-hot moment a separate square of light),
  cooling through orange to soot in about 1.2 s. Short on purpose: at 4 s players could write with it (the user's call).
- Round 2 ("more juice, take inspiration from the Orbital Cannon's trail; in first person the laser is too tiny"):
  ribbons half as wide again; in first person they leave the crystal at 0.55 of that and end 1.7 times as wide
  (`CLOSE_START`, `CLOSE_FAR`).
- **Flat particles turn with their emitter** in ror: the scorch's copies are kept by the surface's rounded normal and
  never turned (`markCopy`).
- Rising pixels cooling through pale pink read as confetti: held lower, and like all it throws gold to orange to burnt brown
  (2026-12-27, section 142: red sparks off a body read as blood). The beam and its core stay red.
- **An effect that casts must take the lobby's params**: `sightCast` with no params casts at `Workspace.Arena`, so in
  the lobby the beam burned nothing and went through the range's walls. The range hands its hall to
  `laserFx.SightParams`, as to WeaponController and gunFx.
- `preview.sh [play|side|burn|cannon|fp]` mounts the T-Rex kit's stub SoundsCore (`thrownPieces` waits for the Sounds
  folder otherwise: "yielded").
- **Open**: round 2's templates were in the Lobby's Studio unsaved on 2026-12-02 (round 1's draw nothing under round
  2's code), the Game place's still to run in. The beam under bloom, first person from the real viewmodel, the
  ribbons' sorting in the engine, four beams against fxBudget, the firing path through WeaponController.

## 56. Kill All The Monsters: the Fireball, a push, a straight flight and a burst that throws what it kills burning (built 2026-12-03, seen in ror, unplayed)

The tier 1 Epic (PlanWeapons.md, Models.md section 30). Kit `FireballFx` (`Assets/effects/fireball`, its README), drawn
by `src/Global/Client/Utils/fireballFx.luau` from `FireballController`; the cast is `fireballMotion` (pure). Its colour
is the model's own fire ramp (`make_fireball.py`'s `F`).

**The cast is traced, as the flask's**: the ball leaves the palm `FireballCore.Tune.RELEASE` (0.1 s) after the press and
flies straight from the head along the aim; the server (`WeaponService/Spells/Fireball`, `RangeService`) bursts it in
the first body or surface on its line when it gets there; every client traces the same line
(`WeaponController.TraceLine`, padded as the server pads bodies) and draws the flight from the palm in the same time.
The burst is a fireball with section 51's glow, a square ring at the reach (the hitbox), a scorch (amber,
orange, then warm soot, never a red patch: section 142) and a floor that burns 1.1 s; what it kills is thrown out burning (`Utils/blasts` carrying a `TBurn`), its corpse charred ember red in place of
ash (`CHAR_COLOR`).

- **The tail is unbroken**: emitters in a box stretched over the way the ball came each frame, their Rate the ball's
  speed over a spacing times the graphics Scale (fire a third of a stud apart, soot a stud). From Guns N Goblins
  (section 50), picked from `preview/idea_tail.mp4`.
- **A rigid R6 arm has no wrist**: the palm sits on the forearm's top near the fist when up, on the fist's end when it
  pushes along the arm (`fireballMotion.PalmOnArm`); the rest pose holds the forearm nearly level.
- **First person cannot shrink a posed copy** (its parts ride the tool's Welds at full size): keep it small by
  distance, 6 studs out low on the right (`FIRST_PERSON_SHIFT`, the `Cast` hold's Grip and Reach).
- **Fire born at the ball's middle is inside it**: the held box sits on its upper half.
- **A flat ring round the new ball read as a glass plate**: the ignite is a flash and a whoosh up.
- **A ball of fire pixels lingering pale over a bright sky is one washed-out blob**: the ramp leaves white and yellow by
  a fifth of a pixel's life and its pixels live long enough to show orange and red.
- **Read the held thing's own orientation in every film** ("upside down in the hand": every film showed it and none was
  read for it; the cause was the model's front, Models.md 30, Viewmodel.md 13).
- **A thing that comes back grows from its own parts, never snaps in** ("just snaps into existence"): the next ball is a
  copy of the held one's parts scaled about its middle (`Size`, its offsets, a FileMesh's `Scale`, which Size does not
  move), 7% past its size on a back-out ease, ending at size on the frame the real one shows (`fireballFx.Form`). In
  first person `Form` draws at `ViewmodelController.GetHandle()`, as every held effect does.
- **Its preview was stale on 2026-12-03**: `preview_fireball.luau` called `fireballFx.Held` and `Form` without the host
  part now taken after the key; fix before rendering.
- **Open**: the burst under bloom; first person from the real viewmodel; burning corpses on real ragdolls; the sound
  round.

## 57. Kill All The Monsters: the Boombox, a beat, its ring and the bass drop (built 2026-12-03, seen in ror, run in a probe)

The tier 2 Legendary (PlanWeapons.md, Models.md section 32). Kit `BoomboxFx` (`Assets/effects/boombox`, its README),
drawn by `src/Global/Client/Utils/boomboxFx.luau` from `BoomboxController`; carry and beat are `boomboxMotion` (pure,
Animations.md 24). **Sound has no element's colour** (section 46), so its mark is the party's lights on the model: each
beat takes the next lamp round the speakers (once round the colour wheel) and every hued layer is tinted to it; the drop
(a charge built over beats, the box slammed onto the shoulder) is every lamp at once.

**The ring is the hitbox, run out as the server's front is**: each beat's front leaves the holder's feet `RELEASE` after
it and runs out at 60 studs a second to the gun's SplashRadius, each body it reaches on the holder's floor taking the
blow as it passes; the server (`WeaponService/Spells/Beat`, `RangeService`) and every client run the same front from the
same feet on the place's clock. A body hit reels away as a hit does (the crowd "bobs to the beat") and throws a note in
the beat's lamp, off `targetHits`, so the range's dummies do too.

- **Rings out of a speaker are a speaker's size** (1.7 and 1.2 studs round a 1.25 woofer; 2.8 swallowed the box).
  Bigger, the drop was a white-out with the player inside it (its heart 3.2 studs, its glow 0.4 of the rocket's).
- **Lamps on the floor are half light**: at LightEmission 1 they burnt white over grass and the beat's colour was lost.
- **A tinted emitter recolours every particle it has out**: hued templates are copied once a lamp (`placeHued`),
  never retinted in place, and handed out per frame as kitLayers' are (two woofers in one lamp drew one burst in game).
- **First person turns the box end for end** (`boomboxMotion.FIRST_PERSON_YAW`) so the woofers pump in view, low on the
  right 5.6 studs out; speaker bursts at half size there.
- **A held object's light tints everything round it**: held to 1.5 (at 3 the crowd went orange).

**Round 2, the ring (2026-12-03).** Sent back: "in this one there is no why they are separated", "make the actual range
bigger than the visible ring, always give the player a little more than they see", "make the effects feel more
musical".

- **A line with no reason to break is unbroken**: the ring is 32 points round the circle joined by straight solid Beams
  (`RingGlow` faint band, `RingLine` the lamp, `RingCore` white-hot). At 24 points the biggest ring drew its corners.
- **What reads as music** (looked up: rhythm games keep motion, hit and sound on one beat; visualisers draw a circular
  spectrum mirrored so the ring has no seam, bars that jump and fall back as a meter's do): the line leaves as a sound
  wave (5 crests running round) and settles into the true circle at its reach, where a hit is judged by eye; on it
  stands the spectrum (`RingBand` under a hot `RingCap`), every point jumping to its own peak on the beat, the bass side
  tallest, mirrored, dropping through the 0.18 s linger (half in first person). The drop's later rings are echoes:
  line only.
- **The band stands half under the floor** so its hot edge can share its points (`Wall` attachments at the spectrum's
  top): the floor hides that half; under a deck it shows from below.
- **The blow is dealt past what is drawn**: `BoomboxCore.Tune.GRACE` (1.5 studs), the server's front that far ahead of
  the drawn one and that far past its reach (`HitFront`). A body the player sees the ring touch is always hit.
- **Cost**: a ring is 64 Attachments and 160 Beams, pooled. Fired by probe at the range: no error.
- **Open**: templates in the Lobby's Studio unsaved on 2026-12-03, the Game place's still to run in; the lamps' glow
  (films draw the colour map only: the textures are private); the ring under bloom; first person from the real
  viewmodel; notes off struck bodies seen in ror only; the sound round.

## 58. Kill All The Monsters: the Dice Cup, a shake, a slam, two dice that tumble and blow by their faces, and doubles' giant die (built 2026-12-03, seen in ror, unplayed)

The tier 2 Mythic (PlanWeapons.md, Models.md section 31). Kit `DiceFx` (`Assets/effects/dice`, its README), drawn by
`src/Global/Client/Utils/diceFx.luau` from `DiceController`; the cup's motion is `diceMotion` (pure). Its colours are
what it is made of (section 46): the cup's gold, the dice's ivory and ink, the one's red; luck is green.

**The throw is traced from a seed**: `DiceCore.Throw` works out everything from the head, the aim and the seed
(`DiceCore.Seed`: the shot's count and the thrower's character id, which every side knows): the faces, where each die
lands, the floor it rolls over a stud at a time, and its beats (landing, stopping, blowing; doubles' crush). The server
(`WeaponService/Spells/Dice`, `RangeService`) deals it and every client draws it on the same beats; no network event,
and the faces cannot be chosen by firing (each shot moves the count on).

The sequence: a shake (three hard jerks in 0.17 s, the dice rattling each on its own beat), a slam that spills them,
each die growing as it flies; then it tumbles over its edges a quarter turn a die's width, its middle rising and falling
as a cube pivoting on its edge does (`half * (sqrt2 * sin(45 + turn) - 1)`), stopping on the face it rolled (the landing's
turn is worked back from the face); it rocks, its number locks, it charges and blows 0.2 s after the stop
(`DiceCore` SETTLE) by its face. Doubles do not blow: they rise, fuse, and a giant gold die drops onto the spot.

- **Glints laid along a fast thing's way hang where they were born** (they bloomed into white blobs beside the cup):
  start the trail away from the hand, glints small and dim.
- **A thing that grows as it leaves the hand grows by distance, not time** (grown in 0.16 s the dice filled first
  person).
- **The dice stop in the crowd, so their numbers go over its heads** (6.2 studs over the floor).
- **Gold plastic reads beige under the sky**: the giant die is gold foil in a deeper gold.

**Round 2 (2026-12-03).** Sent back: "the dices feel underwhelming compared to something like the boombox... go on
more with the luck path... a throw with more luck every 6 throws", "it snaps the player arm", "the numbers with a black
background look cheap, also the numbers glow too much to be actually readable", "look in the web how to make luck and
dices into vfx".

- **Looked up** (luck and dice in games): a lucky result gets its own settle effect, played on the frame the result
  shows after a pause (a slot machine's reels); layered feedback on each scoring event; luck shown building.
- **The luck is shown building, then paid out**: every sixth throw is lucky (`DiceCore.IsLucky`, the server's count): a
  pip a throw orbits the mouth (`diceFx.Held`), the cup brighter with each, at five the pips spin and pulse and stars
  and clovers rise (`Luck`); the sixth pulls them into the mouth and throws gold dice on wide ribbons out of a burst
  (`LuckySpill`, `LuckyTrail`), each blow adding `LuckyBlow` and a harder shake.
- **A number is a reel, then a lock**: from the landing it shows the face up, ticking; at the stop it locks (a punch, a
  rock, a shine). A 1 gets a sad grey puff, a 6 rays: a 1 must still feel fine (the puff makes it a joke, not a miss).
- **A number is paint in pixels, never Neon or a plate**: each pixel its face's colour, a darker shade below and right,
  an ink outline round both, as a BillboardGui of frames, unlit (LightInfluence 0: parts' shaded sides went olive), so
  colours are exact and a frame of it is one write. **Three pixels across, an outline closes a digit's hole**: the font
  is four across. **Abutting frames leave hairline seams**: each pixel overlaps the next by 0.06.
- **Luck has its own pictures** (`make_dice_sprites.py`: `luck` stars, a twinkle and a four-leaf clover, white, tinted
  per layer; `faces`, little dice faces). **White-hot stars and Neon pips bloom into blobs**: every star is gold from
  birth, pips deep. **Stars dragged to a stop at the mouth bunch into a cloud**: the lucky spill's fly.
- **The reach is a square, as a die is** ("circle effects on the floor are not really the go for this because the
  dices are square"): an unbroken line square to the way the die rolled, corners cut a fifth of the way in, each side a
  Beam on its own two Attachments run on past its corners by tan 22.5 degrees of its width so the cut corners' joins
  close. **Soft, one gold** ("so sharp... it's the colors and how much they change"): four layers of one warm gold,
  wide and faint under narrow and brighter (2.2 to 0.24 studs, 93% to 60% see-through), all light, faint enough that
  together they stay gold under bloom, no pool; eased out from 60% of its reach over 0.2 s while fading in over 0.07,
  faded by 0.6 s (`diceFx` RING_*, RING_LAYERS). The giant's crush and shadow are square too. **The hitbox is the same
  square** (`DiceCore.InBlow`), dealt GRACE (0.75 studs) past its drawn sides; a square reaches further than a circle,
  so the reaches came in (Balance.md section 3).
- **The arm** (Animations.md 25): the fist is fixed to the cup and the keys keep their speed through each other.

**Round 3 (2026-12-03).** Sent back: "each number going up should make the dice bigger and stronger, getting a double 6
should be insane", "each 36 throws the player throws 3 dices instead of 2 with triple the luck", the build-up "should be
green, representing luck".

- **A higher face is a bigger, angrier die**: it grows 6% a face over a 1 while it rolls (the reel and the die move
  together); at its stop it pops (none for a 1, 30% for a 6) and swells 5% to 60% as it trembles; its number is bigger
  by its face; a low face's blow throws less (40% at a 1).
- **Fused sixes are the jackpot** (and three of a kind): the giant half as big again, `Jackpot` on its crush, two more
  squares echoing out (visual only), the screen washed gold half a second within 90 studs (a ColorCorrection, each
  client's own), the hardest shake. Dealt bigger too (`DiceCore` JACKPOT_REACH, JACKPOT_SHARE).
- **Every 36th throw is the mega throw**: three gold dice with triple a lucky die's luck (the third's number stands over
  the other two's). Three of a kind fuse all three; a pair fuses and the third blows alone.
- **Luck is green**: deep green pips, a second ring of green gems counting lucky throws toward the mega one, green
  clovers and stars; gold stays the cup's and the dice's. Deep greens: a pale green bloomed cyan.

**Round 4: the luck in the hand (2026-12-03, played by probe).** Sent back: the luck "lag a little when I walk", it
snaps "in and out every time I throw", "all the little green cubes snap into a position" when one is added.

- **The luck rides the cup** (section 6, `heldRide`): pips, gems, the glints' box, the new dice dropping in.
- **What stays after a change is never hidden through it**: the luck was hidden while the dice were out
  (`IsHolding`), so every throw snapped it out and back. Now what the throw changes pops in or is pulled in, and a ring
  being pulled in keeps its ready look to the mouth (dropped at the payout, its pulse jumped).
- **A ring of orbiting things turns with the cup**, never on a `kitLayers.Aimed` frame (104 degrees a frame before, 4.2
  after).

Films: `Assets/effects/dice/preview.sh` (its README lists the scenes).

**Open**: `dice_effects.luau` still to run into both places (2026-12-03; until then only the templates' particles are
missing); the blows under bloom; first person from the real viewmodel; throws on a real map's stairs and decks; the
sound round.

## 59. Kill All The Monsters: the Electric Guitar, a strum, a wave down the aim and the pyro (built 2026-12-03)

The tier 3 Mythic (PlanWeapons.md, Models.md section 33). Kit `GuitarFx` (`Assets/effects/guitar`, its README), drawn
by `Client/Utils/guitarFx` from `GuitarController`; the carry and strum are `guitarMotion` (pure, so game and preview
pose the same numbers: Animations.md 26). Colour its own (section 46): the volt yellow of its bevels and the white of
its strings; the pyro is fire (the Fireball's ramp).

**The wave is the hitbox, run out as the server's front is** (`GuitarCore`; server `WeaponService/Spells/Strum`,
`RangeService`, every client and the balance tools run the same wave on the place's clock). The front leaves the
feet 0.07 s after the strum and runs out at 90 studs/s to the cone's 28 studs, 40 degrees either way, dealt GRACE
(1.5 studs, 4 degrees) past what is drawn (section 57). Every 8th strum's pyro is an arc of fire over the same cone
(0.1 s behind, 40 studs/s, 5x the strum, thrown 9 studs), its jets bursting up in rows as it passes
(`GuitarCore.Jets`: about thirty, hashed, none past a wall). The jets are the picture; the arc deals.

What each moment draws is the table in `Assets/effects/guitar/README.md`. The lessons:

- The curtain stood in front of the player from 1.5 studs: drawn from 3 (4.5 in first person).
- A jet's lights at 3 turned the crowd orange: 1.5, fading over 0.45 s. The fire's light is one a row (on its middle
  jet), not one a jet.
- A column at the Fireball's cooling pace read as a stack of pale yellow squares: it cools past yellow by a quarter of
  its climb and narrows.
- No explosion rays on the pyro: they stood across the whole player in third person.
- Thirty jets of one jet's white-hot base read as a row of white balls: half-size orange bases, a third of the
  particles (about 1,000 at the pyro's height, through `fxBudget`). The fire's curtain at full light washed to yellow:
  half light, red-orange.
- Scorches narrower than the gap between jets made a grid of dots: each is wider, so they run into one burnt fan. They are soot with the
  fire's heat in it for a moment, never its deep red (section 142).
- First person: your own jets within 10 studs are drawn at half size (`GuitarController`'s CLOSE_JET), or the nearest
  rows bury the view; the neck runs off to the lower left (Viewmodel.md 17).
- **The charge is the guitar catching fire part by part** (the user picked it from five mock-ups,
  `preview/back_idea1.png` to `5`): seven boxes over its parts (`guitarFx`'s `Tune.BLAZE`, in the model box's frame,
  never laid out from the Handle, which sat them beside the guitar) catch on strums 1 to 7, each growing; the pyro
  throws it all off and spends it. Small flames from a white-hot start read as sparkles and a hundred at half light as
  a yellow haze: the guitar's fire starts yellow, is orange by a third of its life and gives a fifth of its light. In
  first person its layers are locked to the copy (in the world they smeared across the view).
- Cost: a wave is 42 Attachments and 100 Beams, pooled; a frame writes 42 CFrames and 20 widths.

Open: the wave and arc under the places' bloom, first person in the real viewmodel, the jets on real stairs and
decks; the arc's line and curtain draw through a wall (only the jets and the blow stop at it).

## 60. Kill All The Monsters: the Whip, a crack down the aim (built 2026-12-03)

The tier 2 Epic (PlanWeapons.md, Models.md section 34). Kit `WhipFx` (`Assets/effects/whip`, its README), drawn by
`Client/Utils/whipFx` from `WhipController`; the throw and lash are `whipMotion` and `whipLash` (Animations.md 27).
Colour: the cracker's white-hot yellow, the one thing on the whip that glows, and the sweet spot.

**The cracker breaks where the blow lands** (`WhipCore`; server `WeaponService/Spells/Crack`): the lash reaches the
aim (5 to 24.7 studs, short of a wall, at the aim's height: `WhipCore.Tip`); 0.28 s later the bodies near its last
stretch take its Power (more with distance) and are shoved on; those it crossed take half. The drawn lash is stretched
to that reach and breaks on that beat. A `Ribbon` Trail lights the lash's sweep; the crack is section 51's glow at a
third of the rocket's size, no ring; `Snap` on each body at the sweet spot, `Welt` on each crossed.

- **No rings at all**: a 9.5-stud `Wake` ring read as a glassy slab, and the user's playtest found two square rings
  overkill and asked for the Rocket Launcher's stretched bars of light instead.
- In first person the ribbon was a white wedge across the view through the wind-up: it lights only from 0.6 of the
  way to the crack (Viewmodel.md 18).
- A mark under a crack in the air is a mark under nothing: the floor's footprint only when the cracker breaks within
  `MARK_HEIGHT` (4 studs) of the floor.
- The caught bodies drawn are the client's guess (`showCaught`); what is hit is the server's.
- In the lobby a lash lying on the floor casts at `Workspace.Lobby` (CLAUDE.md, the lobby).

## 61. Kill All The Monsters: the Hand Crossbow, a bolt that sticks and blows a moment later (built 2026-12-03)

`Client/Utils/boltFx` on the kit `HandCrossbowFx` (`Assets/effects/crossbow`, its README), gold.

- **The snap**: a string, not powder: no casing, no smoke (`muzzleFlash` hands a `Stick` gun to `boltFx.Release`).
- **The flight**: a copy of the bolt a third bigger (`BOLT_SCALE`: at the gun's size it was a sliver), spinning,
  with a short gold `Trail` (`STREAK_LIFE` 0.06 s): at 170 studs/s shed pixels alone were a dotted line.
- **The thunk**: point sunk 0.45 studs, tail shivering; it rides the body's ground frame (`Components.CFrame`), and a
  body gone drops it tumbling to the floor, where it still blows.
- **The fuse is the hitbox, read before it goes**: the stack's beat quickens (0.3 to 0.055 s) and each beat throws a
  thin ring at the blow's reach. Its light at 3 and 7 studs dyed bodies orange: 1.1 and 4.5. `Gather` over the last
  0.45 s draws its breath in.
- **The blow**: every bolt pops first so the count reads, then a blow sized to the stack's radius: section 51's glow,
  a ball of big pixels on a ramp that goes dark (`MOLTEN`, gold to dark bronze), a fountain, flakes, soot, a scorch
  that stays 3 s; kills thrown out charring (`blasts`).
- **"Underwhelming" next to the Fireball** (the user): filmed side by side, every gold was a light one, it had no
  body, nothing stayed, the fuse never built. A burst needs a dense ball on a ramp that ends dark, soot and something
  left on the floor. Its heart over 2 with a bloom over 6 washed the frame white (twice); flakes thrown fast hung as
  white specks (14 to 24 studs/s, brightness 1.3).

## 62. Kill All The Monsters: a boss's effects worn by a player (the Tyrant set's tricks, built 2026-12-03)

The Rex Skull's roar, the Fossil Plate's bone shield and the Rex Legs' stomp throw the T-Rex's own templates at a
player's size (`EquipmentTricksController`, `trexFx.WornStomp` and the `size` its roar, shield, rattle and launch take).
`Assets/effects/tyrant/README.md` has the table and films. The rules:

- **Sizing a boss template down does not size its rings**: `kitLayers` grows only `FLOOR_SIZED` layers by the size,
  the rest by its square root. A ring round a body or thrown ahead is sized whole (`Ring`, `Wave` are `FLOOR_SIZED`)
  and keeps its speed.
- **Count a sized burst by the square root of its size**: its pieces are already smaller and slower.
- **What the boss does once a fight, a player does every few seconds on their own floor**: no pool of light under
  the stomp (it coloured the whole view), a crater half the boss's, no screen blink.
- **Film from the wearer's camera, the squad's and close on the pieces** (`preview.sh`): the crystal's glow shows only
  close, the floor rings only from behind.
- **A kit stepped by a fallback never counts its own step as somebody else's**: `trexFx.IsDriven` read the stamp the
  tricks' own step had just written, so the kit stepped once every `DRIVEN_SECONDS` and the shield played in slow
  motion. The fallback steps through `StepUnlessDriven`, which never stamps; only `Update` (BossController) does. Play
  a fallback path in the place it falls back in.
- **A worn effect round a body is measured round the posed body, never sized by eye** (the user: the shield "a little
  bit too up", feet unprotected while breathing). `Assets/models/Equipment/blocky/study/shield_fit.py` poses the body
  with the whole set every way the game does and finds the smallest ball holding it at the bottom of its breath, 0.3
  off: 8.05 across, 0.1 up the Torso along its axis. Head pitched up and legs swung size it.
- **A worn trick's rings end where it deals, measured from above, never worked out from the template** (the user: "a
  lot of range on the shockwave but I only damage on the little radius"). Filmed from straight above with the reach
  drawn on (`preview/stomp_reach.png`), a template's square ring stands 18 studs out a unit of size where its numbers
  said 13.75, and its Echo ends 1.69x the Shock where `late_ring` says 1.4. A square ring round a round reach puts its
  corners on the reach; a worn Echo is placed at its size over 1.69. A flash of light reads farther than any ring.
- **Test a trick through the path a player sets it off by**: a real jump-stomp dealt nothing (the client's
  `Tricks.Landed` arrived before the server's ray saw the landing and was dropped; the server now takes the client's
  word as the moment, checking only air time and recharge), while a probe on `trick stomp` (`Force`) passed.
- **What leaves a moving head is placed in the head's own frame** (`head.CFrame * offset`, every frame): taken off its
  middle along a level look, the roar's breath came "from below" when the head reared.
- **A trick that comes back says so on the piece, all the time**: the Rex Legs' crystal drops to 0.12 on a stomp,
  fills to 0.6 over the recharge, and back the claws glint, the crystal breathes at 1.5 with motes rising; ready in
  the air it burns at 3.4 and the motes stream. "In the air" holds 0.25 s past the last fast frame, or the charge
  dropped at every apex. A kit template copied to run on its `Rate` needs `Enabled` set (the kit's are bursts, off).

## 63. Kill All The Monsters: a second boss's effects worn by a player (the Brood set's tricks, built 2026-12-04)

The Spider Queen's kit at a player's size: `spiderFx`'s `Worn*` functions, thrown by
`EquipmentTricksController/Tricks/Impale`, `Bite` and `SilkTrail`. `spiderFx` lives in `GlobalClient/Utils` so the
range draws it too, stepped by the tricks through `StepUnlessDriven`. `Assets/effects/brood/README.md` has every beat.
Added to 62's rules:

- **A boss's feed, line and gather are the boss's**: a player's version is the core of each (a bead and its trail, one
  plain thread, a glint on the blade), never the boss template sized down.
- **What a player does every few tenths of a second draws nothing square on the floor**, and its crack is sized: a
  stud-wide row of tiles a stab laid a carpet round the player in two seconds.
- **A template's baked size is measured, never read off its numbers**: her web draws 13 studs a unit (`PATCH_RADIUS`
  says 6), her landing's shock 17.5 a side. `preview_reach.sh` films from above and prints the lit reach per axis.
- **A worn creature's limbs do the attacking, not an effect** (the user: "the legs should be the ones attacking
  enemies, not an effect"; "just webs to represent the full range of its slow"; "take the enemy close ... not eat it
  at a distance"). The reach is what the legs reach (6.5), the blade lands on the body (`WornHit`, nothing on the
  floor), the legs carry the body to the fangs, each web is drawn exactly as wide as it slows and lasts 1.5 s (1.8
  with the boots: 4 s left a trail of 19).
- **What is eaten is a bundle of silk, whole** (2026-12-27; until then a leg speared the head off: section 142). A leg lashes
  into the body, silk climbs it from its feet as it is swung up over the shoulder on that blade, it trembles there in
  sight of the player's own camera, and it is driven down into the fangs on `BITE.SNAP`; out of them fly its own bricks,
  the big one last (`enemyImpacts.Crunch`), kept back from the killing blow so no more fly than off a body not eaten.
- **A line comes from somewhere** (the user: it "comes out of nowhere"): one thread, off the tip of the blade that holds the
  bundle (`Brood.TipPoint`), wound round it as it spins, and the bundle hangs from that tip until the fangs tear it.
- **A client predicting the server's word runs a network trip late**: kills right on the edge of the fangs being free
  threw their bricks before the bite found them. The prediction takes the fangs as free 0.15 s early.

## 64. Kill All The Monsters: the Double Axe, a combo of full sweeps and a slam, its own range, a crater, its heat, its rage and souls of health (built 2026-12-04)

The Minotaur bundle's tier 4 Mythic (PlanEquipment.md section 6, Models.md 38). Kit `AxeFx` (`Assets/effects/axe`, its
README, every moment's table), drawn by `Client/Utils/axeFx` from `AxeController`; the swings are `axeMotion`
(Animations.md 31). Colour its own: polished steel edges white-hot, cooling through the ember its mask glows in to its
rage's deep red. What the blade knocks off a body is dry chips and brass sparks (`Gash`, section 142).

**The combo** (`AxeCore`): sweeps left, right, left, right, then an overhead slam forward every fifth swing. A sweep
cuts the front (70 degrees either side, 34 studs, dealt 1.5 past); its slash flies out at 260 studs/s and each body
is hit when the slash reaches it (`AxeCore.SweepAt`), so light and blow arrive together. The slam lands where the head
really hits the floor, 6.5 studs ahead, swung from the haft's end: a burst 11 studs round and a fissure running on at
90 studs/s to 46 studs, 3.5 wide (`AxeCore.SlamAt`). Every blow is harder the lower its holder's health and every kill
gives health back (a soul arcs home); what is drawn shows both.

**Liked and kept** (section 68): the slam's crack line and its blades of light, solid Beams. Never restyle them.

**Its range is its own**: round 1 used the Spatula's dotted air and was sent back (those dots are the Spatula's).
Looked up before building: a melee slash reads as ONE smooth crescent drawn along the strike, not all at once,
brightest at its leading tip, narrower toward its tail, no stray pixels; a slam is layers (ground breaking, debris and
dust, a shockwave full size fast, held and gone, cracks in stages, rock up out of the floor), sold by a shake and a
hit-stop.

**"Underwhelming for a mythic"** (the user), with a crater asked for "around the player (with the part in front
opened)". Filmed beside the Eye Book, the Dice Cup and the Guitar's pyro: those leave things in the world, build on the
weapon toward the big move and hold colour. What went in:

- **The crater is `brokenFloor`'s**: the floor's own stud chunks 7 studs round the HOLDER, big rock (3 to 6 studs),
  open over the front 140 degrees so the blow leaves by the mouth; both banks of the fissure broken up just outside the
  dealt half width, rising as the front passes, a cap where its damage ends. **Rocks biggest by the holder, smallest
  at the far end** (the user: "the slam loses force"): 5 studs down to 1.6. The floor's bricks thrown out
  (`thrownPieces`, the game's brick sound).
- A geyser, a light (0.3 s), a soft scorch of soot (142); blades of light (`Spike`, solid Beams wide at the floor) up out of the
  fissure as its front passes, 4 to 9 studs tall; the crack licks flame and smoulders.
- **The combo heats the axe**: each sweep leaves it hotter (flames off the head, mask brighter, each slash deeper 0.85
  to 1.4x); the slam spends it. A sweep is white-hot only where just thrown and fire behind; where it lands on its
  reach the floor is scorched.
- The rage beats like a heart, faster the lower the health, embers lifting off the head; the holder's pad buzzes on a
  bite and the slam.

What the films taught:

- **A slash of Beams spaced in time with one radius each stepped its edge like a saw**: each point has its own radius
  and look, a Beam between each two, so width, colour and transparency blend along it.
- **A fire colour on a Beam at full light is cream** over a bright floor: bands give about half their light
  (`solid_beam`'s `emission`) and are fire by a third of their life.
- Flames starting white-hot at half light were confetti: they start amber at a quarter light (section 59), and are
  thrown at a rate over time (one a frame at most lost two thirds at 30 fps).
- A crater sized by its radius (a boss's rule) stood low plates round a player: slabs are sized on their own.
- The slam's light at 5 washed the crowd: 3. Its pops at the rocket's size were big white squares: half.
- First person: the burst and eruptions drawn at 0.35; souls come home to the hands (3 ahead, 1.2 under, 0.4 size),
  not the chest under the eye. Viewmodel.md 20.

**Cost, the finishing pass** (each Beam and Attachment write is an engine call; CLAUDE.md, "written only when it
changes"):

- A row is written only when it changes: the floor's line and heat are laid once at the press; a band point moves only
  while it flies; the crack is laid once and only its front point moves; a stretch is painted as lit and again only
  while it fades; the shockwave is laid only while it grows.
- **`kitLayers.PlaceSized` keeps a copy for every size asked**: a size from a moving number (the rage pool by health)
  made a copy every swing. Sizes come from a small set (`RAGE_STEPS`).
- What rides the Handle is placed once in the Handle's space (written when made or when the Handle changes), not each
  frame from world points worked back through the Handle's inverse.
- Checked by filming before and after: the same picture.

## 65. Kill All The Monsters: the bundles' accessories' tricks, a soul jar and a belt of skulls (the Phylactery and the Trophy Belt, built 2026-12-04)

The Lich bundle's Phylactery and the Minotaur bundle's Trophy Belt (PlanEquipment.md section 5); kits in
`Assets/effects/accessories` (its README). The soul's blue, kept off the Eye Book's violet and off the Lich class's
green; bone and ember eyes.

- **What flies in is the thing itself**: a soul is a small cube of light with a short dotted tail, pulled up out of
  its body first so it reads leaving it; a skull taken is a copy of the very mesh worn.
- **The piece is the meter** (section 62): the soul fire's height and glow are the fill, rattling and leaking near
  full; the bull's eyes heat toward the next skull. No bar, no number.
- **Small and frequent gets no square ring**: twenty catches a fill each drew a box round the lantern. Once a fill
  (the opening) keeps a fat ring and an echo.
- **A blow turned is answered toward it**: the skull leaps off its hook toward where the blow came from (the server
  sends that point) and shatters that way.
- First person draws the jar's bursts at a third, and no leak.
- **The jar's ray is a beam, built as the Laser Cannon's** (section 55; the user: "different than the dotted one, more
  like the orbital cannon ray or the laser cannon ray"): four ribbons (faint glow, blue paint body that stays blue over
  sky and grass, white-hot core, pixels running to the mark) shot in 0.05 s, wide at first, throbbing, collapsed outer
  layers first; thin at the eyes, full at the mark. The lantern swivels to face each mark and is kicked back.
- **A broken skull bursts** (`Quake`, the user: the belt "only takes 50% of the damage and does nothing else"): a fat
  square ring and echo whose corners stop on the 11.5-stud reach, measured from above (`preview_reach.sh`: a ring's
  outer edge stands 0.77 of its size out, not the 0.5 guessed), bone thrown to the reach, kills thrown out.

Open: not seen in a match or under bloom.

## 66. Kill All The Monsters: the Minotaur's abilities, a charge with a heap, a ghost axe that falls on its own rectangle, and a leap into a giant (built 2026-12-04, restyled 2026-12-05)

Bull Rush, the Ghost Axe, Frenzy and the Horns passive (PlanAbilities.md): kit `MinotaurFx`
(`Assets/effects/minotaur`, its README), drawn by `Client/Utils/minotaurFx` (what the three share) under `bullRushFx`,
`ghostAxeFx` and `frenzyFx`, each told when by its kind. Its colours are the Double Axe's (section 64), the class's
own weapon, and its floor blows import the axe's `Slam`, `Erupt` and `Rubble`: abilities and axe are one family.

| Moment | What it draws |
| --- | --- |
| Bull Rush, running | an ember ribbon off each horn's tip (`HornTrail`), the arrow on the floor ahead as wide as the heap (`Wedge` over `WedgeGlow`: the catch is as wide as drawn), `Plough` off the heap's front corners, `RushDust`, embers off the body, `Take` for a volley taken (dry chips and brass sparks) |
| The heap | the caught bodies, piled two deep on the horns, leaning and jostling (`bullRushFx.HeapFrame` through `EnemiesController.Drive`): the charge outruns the stream, so they cannot be left to it |
| Braking (last 0.5 s) | `RushDust` thrown on ahead of the hooves every 1.6 studs: the floor is the brake |
| The roar (a charge that ran out) | the heap thrown into its clump, `minotaurFx.Shock` round the charger out to the 11 dealt studs and a thinner echo, `LeapKick`, a light, `Roar` out of the mouth (square `Wave` rings growing as they slow) |
| The wall slam | the heap crushed in 0.1 s, `minotaurFx.Blow` at 13 studs with its crater open on the wall's side (`TBlow.OpenAt`), `WallHit` up the face, bricks back the way the charge came |
| The Ghost Axe, standing | the Double Axe's mesh as a ghost (Neon, deep red-orange (240, 70, 34) in an ember ForceField shell), rising past its height, leaning over the caster, growing in three jumps; `Fence` pixels off the rectangle's edge |
| A jump | 0.16 s gathering, then a pop past the new size and back (overshoot 2.6), white-hot 0.24 s, rocked back, embers thrown |
| The Ghost Axe, falling | tipped back a beat, then down faster **flat onto the rectangle**; the blow at its head, `Pillar` columns up both long edges in a wave from the caster's end, floor broken outside both edges (bigger toward the head), the warning's flash; the ghost lies white-hot 0.1 s and breaks into light |
| Frenzy | `LeapKick` on leaving the floor, the landing's blow at 16 studs with a full crater, `Aura` on the giant's torso, a `Footfall` (the T-Rex's step) every 3.4 studs times its size, `Vent` at its end |
| Horns | `Shoulder`: a bar of light and a puff toward the shoved body. No ring: it happens all the time |

Rules from the films and the user:

- A horn's ribbon as wide as the horn at full light was a white bar across the screen: it spans only the horn's tip,
  starts ember, gives 0.6 light, see-through from its start.
- The ghost in the kit's ember came out gold against the sky (Neon adds light): gold is the guns' and coins'.
- **A delayed blow is stepped, never `task.delay`ed** (a list the frame step lands: `minotaurFx.Later`, at most 18 a
  frame since a template has 24 copies a frame), so it holds with the match's clock.
- **A growth in steps is drawn from where the last step got to**: each jump eases from the size drawn that frame, so
  nothing jumps backwards; the rectangle takes the same share and its overshoot stays inside the 1.5 studs dealt past.
- **The dealt size is the stepped one on both sides** (`GhostAxeCore.Growth`); a press on a jump's beat can land a
  jump later on the server, and the caster's client takes the server's rectangle when it comes (`ghostAxeFx.Fit`).
- A shockwave against a wall is still drawn all the way round (seen behind the wall from above): left so, the blow is
  dealt round.

### The third round (2026-12-05): back into the house look

The user: "underwhelming compared to other things in the game". A first pass of burnt lines, cracks and smoke in the
kit's own shapes was sent back: "worse than the vfx of other things, they don't use our style". Held against section 30
and the T-Rex's kit (section 40), what is not the house look:

- **Solid Beam shapes as the main read**: round thin rings and standing walls, outlines, blades, burnt lines. The
  house's rings are square and its floor marks glowing pixels; a line on the floor reads as a placeholder (section 44).
- **White held**: rings and outlines held white-hot read as white frames. White is the first frame only, then the hue.
- **A soft cloud turned as it flew**: a pixel is never turned.

| Was | Now (templates in `make_minotaur_effects_rbxmx.py`, the pistol kit's sprites) |
| --- | --- |
| round Beam `Shock` / `ShockWall` | `Ring`: a pool of ember light, a fat square ring out to the reach by a quarter of its life and an echo past it, baked to 11 studs with the corners on the reach, drawn in eighths of that rounded down (`minotaurFx.Shock`) |
| hoof tracks, cracks, gash, footprints as lines | `Print`: a glowing square on the floor (white-hot one frame, ember, red, gone in 1.2 s) with pixels rising, alone (a hoof every 1.5 studs) or in rows (`minotaurFx.Prints`) |
| the Ghost Axe's white outline | `Fence` pixels rising off the edge; the rectangle itself became the enemies' warning (below) |
| standing blades of light | `Pillar`: ember pixels bursting up along both edges with the wave |
| the roar's soft breath | square `Wave` rings out of the mouth, ember pixels, white flecks, steam |
| the giant's footfall | the T-Rex's step: a thin square ring under the dust |

Kept: a crater that smoulders (`Smoulder`), the giant's flames, a heat under its feet (`Ground`), the ghost axe itself,
the horns' ribbons, the shared `Slam`.

**Keep what was liked** (the user: "The arrow in front of the player on the bull rush was good"): Bull Rush's
`Wedge` arrow came back unchanged, the one Beam shape kept. Taking out a piece the user had seen and not complained of
was the mistake.

**A player warning is the enemies' warning** (the user: "the telegraph feels underwhelming compared to the telegraph
of the enemies"; "the ultimate should also have a telegraph on where the player is landing and move with the steer"):

- The Ghost Axe's rectangle is drawn with the enemies' `Line` and `LineSweep` textures, tinted the class's ember above
  1 (1.6, 0.6, 0.14) as the enemies' magenta is, with their numbers: lands 1.18 big and settles in 0.14 s, the outline
  pulses faster as the axe grows (flaring each jump), the fill sweeps from the caster's end as it finishes growing,
  heats through the fall, and flashes white-hot as the axe lands. One flat piece at the caster's floor: a step or deck
  under it is not followed.
- Frenzy's landing is the enemies' round warning, as big as the landing's reach, drawn by the caster's client every
  frame of the leap at the steered landing (`frenzyFx.Aim`), its fill growing as the body comes down, flashing where
  it really came down (`frenzyFx.Aimed`). The leap lands on the first floor past 55% of its flight (`LAND_FROM`), so
  the drawn landing can run ahead of the real one when steered. Only the caster sees it (others get the first aim,
  `FrenzyLeapt`; drawing it for them needs the steering on the wire).
- The warning code is now `Client/Utils/floorWarning` (CLAUDE.md, EnemyAttacksService): a new player warning is a
  `floorWarning.NewFlat`, never a look of its own.
- ror lays a Top face's texture from the opposite corner (section 33): `preview_abilities.sh` points the parts at
  copies turned half round (`preview/textures/`).

Films: `preview/house/` and `preview/before_round3/`, `abilities/*` (`rush_close`, `axe_close`, `frenzy_aim`, ...).

## 67. Kill All The Monsters: the Lich's abilities, a skull that marks, spikes out of the dead, a giant hand and two guards under a storm (built and uploaded 2026-12-05)

The Doom passive and the class's aura, Corpse Lance, the Grasp of the Grave and Doomsday (PlanAbilities.md): kit
`LichFx` (`Assets/effects/lich`, its README and films in `preview/abilities/`), drawn by `Client/Utils/lichFx` (what
they share: bursts, a blow on the floor in the house look, lights, broken floor, bricks and bone, riders, the class's
rigs) under `doomFx`, `corpseLanceFx`, `graspFx`, `doomsdayFx`, `doomRayFx` and `bonePileFx`. Colours are the class's
own: the Doom skull's cold violet (white-violet hot, down to night) for what the Lich does, soul blue for what the bones
do. Bone, rock and dust are not light.

| Moment | What it draws (final state) |
| --- | --- |
| The aura | soul fire: violet tongues and wisps over the hue's dark smoke, fire off both hands, runes and a low mist, a breathing light; every layer LockedToPart, ZOffset negative (-0.3 to -1.4) so the body draws over it. Now the Lich Aura cosmetic |
| Doom | the crystal skull as a rig of five pieces over the marked body: faces the eye, bobs, jaw chattering; moving on it flies 0.42 s on an arc, jaw open, snapped shut on arrival (`DoomLand`). Its body killed: swells 45%, jaw past open, bursts (`DoomPop`), pieces flung out spinning. A Doomsday line is the same skull at 60%, up to ten |
| Corpse Lance's ring | below (2026-12-17) |
| Corpse Lance | `Call` (soul pixels hung toward each source, never a line); the floor cracks open and the spike is driven up to hang 5.5 studs up, then climbs and dives on a curve over the higher end (`corpseLanceFx`'s `flight`) through its body into the floor, the floor broken where it comes out and goes in; it quivers, stands 1.1 s and sinks over 0.5 s shedding bone |
| A pile of bones | one MeshPart (`bonePileFx`): rises with `PileRise`, smaller as spikes are fired from it, sunk when its time is over |
| The Grasp | the forearm claws out of the floor (`HandBurst`), slides on a spring after the server's word leaving a furrow (a chunk of floor stood up either side every 2.4 studs, bricks, dust, a `Print` where its hole was), topples onto its palm as one motion (`lichFx.Blow`: violet glow, `Ring`, a crater with cracks of glowing squares, bricks, a light); what the palm kills sinks into the floor (`sinks`, `Pull`); the hand lies half a second and sinks |
| Doomsday, the sky | `Storm` in a box 46 studs over the Lich; a ColorCorrectionEffect of our own (`LichStorm`) eased over every eye within 90 studs, timed to the ray |
| A guard rising | `Strike` (soul pixels driven down from the clouds), its Rise clip breaking the floor where the clip comes through it (fists, crater as the crown comes through, the roar's soul) |
| The charge (`doomRayFx`) | magic circles turning on the floor (`ChargeFloor`), a ball of soul light swelling smoothly (two Neon spheres), streaks whirling into it (below), the charge stepping three times with a circle opening across the aim each step, every circle turning faster to the shot |
| The ray | no warning on the floor. The ball blown open (`RayMuzzle`), then the Laser Cannon's layers in violet (section 55): faint band, deep violet PAINT body (122, 60, 240), white-violet core, pixel rows racing down it; each ribbon a neck leaving the ball at 0.3 width opening over 16 studs, then its run; throbs, collapses band first, 1.4 s; square rings and circles flown down it (`RayLine`), the floor erupting along its first 130 studs; on a wall the Laser Cannon's burn at its size (below) |
| A guard's blow | a swing's `Rake` bursts with a furrow and bricks, a slam's `lichFx.Blow` at each fist; no warning |
| The end | the Collapse clip, `GuardFall`, bone chips; the mesh fades over the pile the server lays |

**The house look, held against section 66's third round**: a round Beam ring became `Ring` (square, baked to 7
studs, drawn in eighths rounded down; its frame gives 30% of its light, or violet over a pale floor was a white
frame); Beams from Lich to source and cloud to guard became columns of pixels (`Call`, `Strike`); floor marks are
`Print` squares through `lichFx.Later` (at most 18 a frame); the ray's core is white for 0.1 s then violet. Kept: the
ray's Beams (a ray is a beam), the spikes' and skull's ribbons (Trails behind a thing that flies).

General rules:

- **A model of rigid pieces is a rig the code poses** (`lichFx.NewRig`, `PoseRig`, `lichRigs`): each piece a MeshPart
  named for its bone with a `Pivot`, a pose one turn a bone, poses blended bone by bone, every piece moved in one
  `BulkMoveTo`. Animations.md 36. The giant skeleton is the exception: one skinned mesh on clips.
- **What stands far over the play is scenery, not a burst**: `lichFx.Stand` and `Feed`'s scenery argument; `fxBudget`
  would thin or drop it by distance from the camera's focus.
- **The grade is an effect of our own in Lighting**, never the place's (other code owns those).
- **A guard is an ally nothing can hit**: no Highlight, nothing queries it, its Lich sees through it.
- **A delayed thing is stepped, never `task.delay`ed** (volleys, echoes, arrivals are lists the frame step lands).
- **A film must run the game's numbers**: the film's own hand speed (38) outran the data's (30) and looped past a crowd
  the game reaches; films read the data.

The user's rounds, as rules:

- **An ability always does something when pressed**: Corpse Lance fires its ring and five spikes out of the floor round
  the Lich every cast, the piles' on top. **A source that is not drawn is no source**: past the Lich's own, spikes fire
  only from piles of bones (a corpse is each client's own and sinks); the marked body dies into a pile (two for a
  Grasp's kill).
- **A warning is for a blow whose landing its player must judge**: the palm's circle and the guards' bands went; the
  Ghost Axe and Frenzy keep theirs. **An ultimate's ray is charged, not warned**: it runs level to the first wall or a
  great length, like the Laser Cannon's.
- **A thing that hunts must be seen to travel**: the palm lands a forearm ahead of its hole, so a crowd at the
  caster's feet was inside its reach and the hand stood still. Work a mover's reach out against where its targets
  usually stand before filming it on a crowd far off.
- **A mover steers as it goes; it never turns standing** (whipping round at 540 degrees/s read as a turn on the
  attack). `LichCore.GraspSteer` (server and film share it): the circle whose palm passes over the crowd when wide
  enough, else veer at full turn until there is room. Tried and dropped: aiming the HOLE at the crowd orbits it forever;
  switching laws by a distance test chatters and drifts. Checked on a grid of 121 crowd spots at three speeds and two
  sizes: every one reached. The client carries the server's 10 Hz word on at the last two's speed and turn
  (`graspFx.Move`).
- **The hand's attack is one motion** (the user's reference, a hand of liquid, measured at 12 fps): rises, slides from
  35% of its speed to all of it over 0.4 s, and the topple is part of the slide (0.6 s, lean power 1.5: 2.2 stood it
  still then dropped it in two frames). No rearing back. What it ploughs through is hurt, shoved, thrown when killed.
- **A thing that ploughs leaves a furrow**; the rock pool is shared (320 slabs): count what a mover lays a second times
  how long each stands before picking a spacing. Chunks in the floor's colour read on sand by shadow and studs.
- **A projectile that rises among its targets must rise over them**, and **nothing that stands vanishes in a frame**.
- **A crater is no hole, and is two sizes**: `brokenFloor.Crater` picks rock by its radius from 1.6 studs up, so a
  small crater buried its caster in a heap; a spike's crater asks for its own rock size (0.3 of the default) and only
  the first few of a volley get one.
- **A thing that turns in the frame it leaves snaps**: a spike hangs pointed along its flight's first way and eases
  from it over its first quarter.
- **Nothing of a player's own is drawn see-through to them** (the guards at 30% "looks bad"): two guards, one each
  side out of the ray's way (`LichCore.PostWay`).
- **An aura on all match is still an effect** (eight faint wisps a second was "too little"), **locked to the body**,
  and with no floor circle (the user had it removed). **Squash is the other way from what one guesses**: negative on a
  camera-facing particle is wide, positive tall, past 1 needles.
- **The guards are free once their body is up, and mind each other** (`LichCore.GuardGoes`, rise plus `RISE_GO`;
  `GUARD_AT` starts the ultimate's time, so the bar holds until summons act): they gather speed and brake, keep 17
  studs off another guard, weigh crowds another hunts lower, keep 8 studs off the burning ray and leave what it burns
  to it; clients carry them between the server's words.

**The ray, built and steered** (rules that apply to any beam or charge):

- **Violet paint at the kit's violet is lilac**: a deeper body with no light added.
- **A wide ribbon beside its own caster's camera is a pane over half the screen**: necks at 0.3 width opening over 16
  studs (the Laser Cannon's lesson at three times its width).
- **The shot flooded the caster's view white**: everything between camera and aim is held down (heart 3.6, rings and
  bars at a third to half light, circles flare pale violet never white, the ball settles to 0.65 once fired).
- **Rings flung down a ray must not outlive it**: none thrown that would outlast the collapse.
- **A halo sized for the full ball swallows the seed**: one halo a charge step.
- **A NumberRange cannot run backwards** (`NumberRange.new(0.2, 0.035)` throws): a pace that shortens is a Vector2.
- Dealt once down its length, then to whatever walks into it for 0.6 s: a beam drawn 1.4 s that hurt only on its first
  frame would be a lie.
- **The magic circle** is the Eye Book's uploaded `seal` (`Assets/effects/eyebook/images.json`): a Texture on both
  faces of a flat unseen part, one tile a face, turned by its CFrame, Color3 above 1 to glow; also thrown as a particle.
- **A streak into a charge is a curve, not a chord**, and one Beam bends only so far: a chain of `STREAK_PIECES` (4)
  Beams, each joint looking back along the path, each piece's CurveSize0 / CurveSize1 its own ends' speeds times a
  third of the flight it spans (chord / 3 at both ends over-bends the slow tail and flattens the fast head). Segments
  16 (four is a polyline). Each piece painted once a launch; a frame writes only ends and bends
  (`doomRayFx.stepStreaks`).
- **"Orbiting in" is a whirl that speeds up as it closes**: turn `STREAK_TURN` 3.4 rad as `t ^ 1.6`, radius `1 - t ^ 2`
  (a creep then a snap was the fault), 0.7 s, the ring's lower half squashed so none goes under the floor; each streak
  drunk swells the ball 3.5%.
- **A steered ray is one curve through two legs** (`LichCore.RayPoint`, a quadratic a Beam draws exactly with
  CurveSizes at two thirds of each leg; the server tests the same curve in ten pieces), 7 studs a side.
- **A steered thing that turns at a fixed rate is robotic** (the user's): `LichCore.RaySteer` eases its turning speed
  toward what the aim asks (critically damped, at most 40 degrees/s); the far part follows at 3, bending about 13
  degrees at full sweep.
- **A ray's burn on a wall is the Laser Cannon's, at the ray's size** (the user: "doesn't leave anything on the wall"):
  `RayHit` on the wall's own face (`lichFx.Sight`), a flickering light, bricks torn out, the floor at its foot thrown,
  `RayLand` as a blast on each new wall, a `RayMark` scorch every 2.8 studs swept (3 s, smouldering). Two faults the
  films could not show: **each client casts its own drawn ray against the walls** (`doomRayFx`'s `measure`; the
  server's lengths only deal), or a swept end sat studs inside or short of the wall; and **a far end is scenery**
  (`lichFx.Burst`'s `isFar`), or `fxBudget` dropped the burn past 120 to 220 studs.

**The lens and the aim, for every ability** (same day):

- **A move that carries or grows the body holds the lens wider through it and closes it on the blow**
  (`fovPunch.Hold(key, degrees, seconds)`, let go with 0): Bull Rush +10 eased 0.3 s, closed 0.18 s; the Ghost Axe +3
  a jump; Frenzy +14 eased 0.45 s, closed 0.14 s on landing. A view that widens on the blow read as the opposite of the
  user's "decrease it on the land".
- **Every ability aims at what is under the crosshair** (`Local.AimPoint`): Bull Rush steers to the crosshair's point.
- **One warning look for enemies and players** (`GlobalClient/Utils/floorWarning`: pictures, pieces, extents, pop,
  pulse, heat, flash, tints). TelegraphController keeps only what an enemy's needs besides (its colours, cutting to the
  nav floor, the network); a player's is `floorWarning.NewFlat` / `DrawFlat` in the class's colour, moving and growing
  every frame, seen by its caster, in the range too.

Open: none of the Lich's kit seen in play by the user's eye in a match; the caster's own ray steering; the guards
against a real crowd's pathing.

### Corpse Lance's ring (2026-12-17, filmed in ror; not uploaded, not in a place, not played)

The user: the Decoy and Bull Rush "feel safe" (they kill a bunch and get you out from the first wave) where Corpse Lance
had to be built up. Every cast now opens with a ring of bone round the Lich (PlanAbilities.md, Lich), drawn by
`corpseLanceFx.Ring` on the server's clock (`LichCore.RingDelay`: each spike bursts up as it is dealt), studied on the
Minotaur's painted shapes (section 105). Films: `Assets/effects/lich/preview/ring_round1/`, `ring_round2/`, `ring_round3/` (the old cast on the same
crowd left, the new right; `preview_abilities.sh ring_own`, `ring_side`, `ring_slow`, `ring_top`, `ring`).

| Beat | What it draws |
| --- | --- |
| The press | the caster's stance thrown back (its call), forward as the ring bursts at `RING_AT` |
| The burst | under the Lich, the floor's `SpikeImpale` burst at 1.5 (dust, chips, a pool), a violet light, the square shock out to the reach |
| The wave | four rings of small bone spikes rolling out at `RING_SPEED`, each down as the next comes up, leaning out; five cracks of glowing squares laid as it passes |
| A body speared | a bone spike 7 to 9.5 studs up through it leaning out, two smaller beside it, a crater (the first 8), bone and bricks thrown out from the Lich, `SpikeBurst` and `SpikeHit` (bars and a light for the first 3) |

- **The ring's spikes are the Minotaur's meshes painted as the abilities' pictures paint theirs** (`Assets/effects/lich/
  make_shapes.py`: `paint.calm`'s ragged bands of ten close tones from foot to point), in the three of the Corpse Lance
  picture: **bone** lances (cream, as its lances are) up through the bodies speared, **violet** and the soul's **blue**
  (light at the foot, deep at the point, as the Minotaur's embers) in the wave and beside each lance. The same five
  meshes, checked byte for byte, so only the 15 pictures go up. They are the kit's `Shapes` (`<Paint>Spike<n>`;
  `lichFx.Spike` on a `paintedShapes` pool of its own). **Bone is no light**: a shape takes its own rest and birth
  brightness (`TStand.Light`, `Flash`; bone 1.25 and 2.2, the violet and soul the Minotaur's 1.7 and 2.8).
  The rounds: round 1 was bone alone in the calm bands at 4 a stud (a flat cream cone: "the models should have the
  texture"); round 2 painted each face to Textures.md 2's recipe at 8 a stud, panels, blotches and a soul band ("I don't
  like the texture, look at the one of the image of the abilities of the lich and the one of the minotaur"): **an
  effect's shape takes the pictures' paint, never a model's face recipe**.
- **Rock only where none lies** (round 1's craters, one a spear and one a spike's hole, "stack a lot"): a crater or chunks
  are laid 5 studs from any laid in the last 1.6 s (`hasRoom`), the ring's never on the camera's side.
- **A spike between the camera and its Lich stands in the lens** (the player's camera is a dozen studs straight back):
  a spike whose way out faces a camera within the reach is cut by up to 60% (`cameraCut`), and bone and bricks are
  never thrown at it.
- **The palm's slam at the caster's feet was a white sheet over their view**: its rays. The ring's burst is the
  floor's, with no rays. Ten bodies killed in a tenth of a second by the camera are still a white flash: the enemies'
  own kill burst (section 105's open "kill burst covers a big blow in a crowd").
- A Doomsday makes Corpse Lance free every 0.6 s: the cracks are 5 rows (each square a particle), the wave thinned by
  the tier (`SpikeShare`), and the shapes' pool (220) is the cap.
- **In the Game, Lobby and AFK places** (2026-12-17, after round 3 was picked: "Go on"): the 15 pictures uploaded
  (`make_shapes.py --upload`, ids in `shapes.json`) and the kit's `Shapes` folder alone put in
  (`Assets/effects/lich/lich_shapes.luau`, run by `tools/studio_mcp.py run game|lobby ... --save`): the place's kit
  is otherwise left as it is (two of its emitters, the ray's smokes, are flat where the generator now makes voxels).
- The AFK place has them too (the same day, saved).
- Open: a playtest; the phone. Its sounds
  are shipped (`LanceRing`, `LanceSpear`: `Assets/sounds/Review/LanceRing`).

## 68. What 45 VFX packs and 52 creator posts taught, and the Double Axe filmed before and after (studied 2026-12-05; the film accepted and put in the game the same day)

A study of `~/Downloads/VFX` (45 open-source anime kits, 39 recordings) and `github.com/isaiahagi/roblox-ai` (52 VFX
posts by creators on X), then of what our effects could gain while keeping the house look (section 30), then one big
effect filmed before and after with all of it. Section 69 is the sweep over every kit that followed. Files:
`Assets/effects/vfxpacks/` (a note a pack in `notes/`, ranked group notes `_group_*.md`, the tools, the film). Those
notes are raw: where one says to swap a crack or a blade for squares, the user's verdicts below win.

### How it was read (so the next study takes an afternoon)

- **Numbers**: `tools/jdump.luau` (lune reads the files whole) writes one JSON record an emitter, beam, trail, mesh,
  light and post effect with its attributes (`EmitCount`, `EmitDelay`, `EmitDuration` are how these kits stage a
  burst) and saves every script; `tools/agg.py` prints the statistics, `tools/packstat.py <dir> <pack> [path]` one line
  an instance ordered by delay. They read our `.rbxmx` kits the same way, so theirs and ours are one table.
- **Videos**: `tools/frames.sh` (12 fps), `tools/sheets.py` (timestamped contact sheets where something moves),
  `tools/strip.sh <video> <start> <seconds> <fps> <cols> <out>`: a first frame, an impact frame and a gap are only seen
  in a 30 to 60 fps strip. Four groups read in parallel, a note a pack to one template, took about twelve minutes.
- **A pack with no recording** is played by `ror video <file>`: ror fires `EmitCount` after `EmitDelay` by itself.
  Private textures answer 401 and draw nothing.
- **Posts on X**: `tools/xfetch.py` (public embed data, no account). The work is its creators': local study only.

### Theirs and ours, as numbers

| | Packs (6,788 emitters) | Ours (1,600 in 28 kits, before section 69) |
| --- | --- | --- |
| Unlit dark layers, or negative LightEmission | about 15% | about 1% (18 kits had none) |
| Unlit paint (LightEmission 0) | 48% | 11% |
| Fully additive (0.9 or more) | 27% | 43% |
| First colour key white | 16% | 48% |
| Grow over their life / shrink | 53% / 14% | 32% / 63% |
| Drag on sparks | 7 to 16 | 2 to 6 |
| Staged by a delay | 16% of all, half of the blasts' | in code, in a few kits |
| Beams | 506, two thirds curved, 6 to 8 wide | 49, none curved, 0.75 wide |
| Meshes | 722 MeshParts, 316 SpecialMeshes | none (our solids are stud parts) |

Their stage is a dark baseplate under bloom of 1 to 2; ours is daylight on grass and sand under bloom 0.1 / 6 / 1.789,
so nearly nothing of ours blooms and our glow is what is baked into the sprites. **The gap is value, not shape or
count**: light on a bright floor. Most of what the user sent back across sections 30 to 67 (a lilac bar, a white
frame, a cream slash, lemon yellow, "white on white") is this one thing.

### What the packs do, ranked by what it gives us

1. **Dark under and inside the bright**: a twin of each sprite at Brightness 0 behind it, a dark trail under each
   bright one and longer, black bands inside a pillar, a near-black hull round a beam, lightning as a black core in a
   lit rim. A quarter of one gold burst is brown, unlit.
2. **Every ramp ends in the hue's dark while still solid**, then cuts. Nothing fades out pale; what is left is small,
   crisp and darker.
3. **A burst is three to five beats about 0.05 s apart, each another shape**: flash, a gap, the body, the debris, the
   mark. The core stays on the first frame.
4. **High speed into high drag**: out in three frames, then a hang. One speed and one drag stops debris on a shell
   that draws the blast's size for a second.
5. **The mark outlasts the flash eight to ten times** (a ball 0.4 s, its crack 3 s), cooling to dark.
6. **Anticipation is small, then a gap, then the blow is whole on one frame**: a three-frame glint or pieces flying in;
   0.1 to 0.2 s of nothing; the full footprint.
7. **The first frame is its own picture**: layers living 0.03 to 0.07 s, a few very long thin bars, some dark. The
   hottest frame is flat (two tones); detail arrives on frames 2 to 4.
8. **A swept shape has a front and a back that differ**: a hot unbroken leading edge, the hue behind, a dark tail that
   breaks up along its own path instead of fading.
9. **In daylight, solid things read and light does not**: the one daylight pack is all LightEmission 0; flat-shaded
   cubes in fire colours on bright green read better than anything additive; a daylight cut is white with black
   beside it; a daylight slash leaves the floor darker for 0.75 s.
10. **Dust belongs to the floor**: thrown flat and fast into heavy drag, neutral, at most 40% solid, a hollow ring.
11. **Multi-point blows roll as a wave**, nearest first, in a fixed 0.2 to 0.3 s whatever the count; chained hits leave
    markers that add up on a 0.10 to 0.15 s beat.
12. **A ray** has a dark edge, layers at two scroll speeds, a busy contact point with a jet back along the ray, and ends
    by its width collapsing in 0.2 to 0.25 s. **A charge** is flicker and a dark heart, then silence, then one white
    frame. **Lightning** is flicker: three re-strikes, later ones thicker, the path rolled again 12 to 25 times a
    second, two empty frames between strikes.
13. **Hard geometry as an effect's solid body** (the RedCube pack, nearest to our look): boxes with lit edges appear
    whole on one frame and sink into the floor in 0.45 s, leaving a ring.
14. **The scene answers a big moment**: the world dimmed while the effect keeps its colour; the view squeezed in fast
    and let out slow; a shake that ramps through a charge; a light that decays over 0.15 to 0.4 s.
15. **On a body, tiny and few**: a heal is 34 particles a sixth to a third of a stud; an aura about 60 live particles
    behind the body.

The repository's docs add: an effect is "mostly a timing problem, not a texture problem"; build the shape with one
emitter in a flat colour and match the peak frame before the fade; "most effects that look wrong in game are too
small, not too weak": judge at gameplay distance and at a phone's size.

**What does not carry over**: painted flipbooks, spun sprites (our pixels are never turned), textured meshes,
Highlights on casters and "negative highlight" frames (the 255 are the enemies'), full-screen white or inverted frames
for every client, blur, Brightness 5 to 40, 150 to 800 particles a cast, PointLights of 20 to 35 on every cast,
rainbow and hue-crossing ramps.

### Engine facts found on the way

- **Negative LightEmission** (8% of their emitters) is outside the documented 0 to 1 and unchecked in Studio (ror may
  not draw it the engine's way): do not use it until checked; an unlit dark pixel does the job.
- **Alpha Erosion, Detail and Warp on ParticleEmitters** are a Studio beta since 2026-12-04, not in live games (a
  published place draws the particles without them; they double a particle's vertex data). **UI particles**
  (`ParticleEmitter2D`) are a Studio beta since 2026-11-19, not publishable. Do not use either until they ship.
- **ror** plays `EmitCount` / `EmitDelay` / `EmitDuration` by itself, draws a ColorCorrectionEffect a script makes in
  Lighting, draws a locked inward sphere emitter on a welded part; a deep red Beam at 40% over grass comes out brown
  there, as in the engine.

### The improvements, as built on the axe (the house forms; candidates for every kit)

Sources: `Assets/effects/vfxpacks/film/make_axe_after.py` (templates, now in the axe's generator) and `patch_after.py`
(code, exact replacements over `axeFx.luau`); `film.sh [name]` renders the pairs.

| # | Improvement | The house form that worked | What failed first (do not repeat) |
| --- | --- | --- | --- |
| 1 | Deep tones | A third of a burst's pixels in the hue's deep tone, unlit (`shade`: same squares, same flight, LightEmission 0, a little longer lived). Deep is a dark RED of the hue, (150, 40, 22) to (92, 26, 18) for ember, never near black | A dark square behind the white core, bigger than it: a picture frame. Near-black squares: black boxes, dirt |
| 2 | Hero pixels as paint | `paint_pixels`: the full hue at LightEmission 0.35 to 0.5, white only at birth, a ramp ending in the deep tone with Transparency 0 to the end (size brings it to nothing) | Lightened, half-additive pixels: pale on grass, gone on sand |
| 3 | Ramps end dark and solid, then cut | Colour keys to the deep tone, transparency held to about 0.75 of the life, then cut | Fading everything pale together |
| 4 | Staged beats | The slam: core, long bars and rays at 0; ring +0.04; afterglow, streaks, geyser, body +0.05; shell, chips, pops, crater and bricks +0.07; dust +0.08; glints, puffs, scorch +0.1; the ring's crumbs +0.36. A beat that waits is `delay=` in the template or `fxLater`, never `task.delay` (section 69) | Everything on the landing frame: the bricks born under the flash |
| 5 | The first frame is its own picture | `long_bars`: 4 or 5 very long thin bars for 0.045 to 0.07 s (Squash -3.8, speed 90 to 150 into Drag 14), one or two in the deep tone | |
| 6 | Jump and hang | A `Shell` of square pixels: speed so the drag stops them on the burst's edge (`hang_speed`: radius x drag x 0.693), Drag 9 to 12. **Pixels only**: a streak flies (row 16) | Speed 14 to 32 into Drag 5: a soft swell. Streaks into Drag 10: still bars turning to point down |
| 7 | A body | `Molten`: 7 to 9 big slow pixels (1.5 to 2.9 studs) at the heart, cooling to dark | |
| 8 | Anticipation, then a gap | `Gather` (pixels born on a sphere round the head flying into it, locked) for 0.24 s of the raise, a three-frame `Glint` at 0.2 s, then nothing until impact | |
| 9 | The square ring | `Ring` baked to the reach with its corners on it, over a faint deep ring (`Under`, 72% see-through at birth) so the ember keeps its colour, ending as pixels on its edge (`RingCrumbs`) | `Under` at 55%: an orange slab over the crowd |
| 10 | A sweep has a front and a back | White edge and band as before; behind them a deep red tail (`SlashShade`, solid Beam, LightEmission 0, (196, 38, 26), 20% see-through, 0.5 to 1.1 of the band's depth); the band crumbles into pixels where it dies | A brown tail (dark red at 40% over grass is mud), twice the band's depth |
| 11 | The floor darkens | Under the sweep's unbroken line a dark band (`ReachStain`, (64, 26, 18), 3.2 wide, held 0.4 s, gone over 0.55 s); under the slam a `Scorch` 2.6 to 3.2 s, 11 to 12.5 studs | Glowing squares spaced along the arc: a row of dots (section 30). Soft stains every other point: blobs. A 17-stud scorch: mud |
| 12 | Flat dust | `DustFlat`: ten puffs each thrown along the floor its own way (an emitter's spread is a cone, never a disc), 52 to 86 into Drag 8, at most 40% solid | |
| 13 | Edge-lit boxes | Five boxes out of the impact, whole 0.03 s after it, held to 0.16 s, sunk by 0.62 s: a Neon fill (196, 50, 28) with a bar of light on each edge, white as they pop, cooling to ember; in the game on `motorParts` (pool `AxeBoxes`, 195 parts), edge colour written only when it changes | A dark SmoothPlastic fill: a black cube in a wire frame |
| 14 | The view dims | The holder's own screen only (`TBlow.IsOwn`): Brightness -0.14, Saturation -0.3, Contrast +0.12, in over 0.03 s, out over 0.42 s (a ColorCorrectionEffect of our own); about a third in first person | A white wash over additive light is a whiteout (section 40) |
| 15 | A light that spreads as it dies | The PointLight over 0.42 s, its range growing 45% as it goes out | A 0.05 s blink |
| 16 | Streaks fly, thick and glowing, and are gone before they fall | `fly_sparks` (3.4 to 6.3 radii a second into Drag 2.5, 0.3 to 0.55 s, LightEmission 1, brightness 2); `emitter()` cuts any streak before it points down or slows under 0.15, easing its gravity rather than its life (section 69) | Thin streaks into heavy drag cut to 0.1 s: seen only inside the flash |

What making the film taught besides:

- **A rough mock-up from our own templates is a ten-minute check** (`tools/proof.luau`: lune clones a kit's emitters
  into a scene with `EmitCount` / `EmitDelay`, ror plays it). It showed the first idea wrong before any module changed.
- **The same tone is brown or red by how solid it is**: a deep red at 40% over grass was mud, at 80% red.
- **The sand film is the judge**: on a pale floor the Before nearly disappears and each deep tone shows what it buys.
- **Stage through one list the frame steps**, each beat's layers as data (`SLAM_STAGES`): kit copies are one frame's
  own (`kitLayers.Place`), so a delayed beat places its own copy when due.

### What the user said of it

- **Liked, keep as they are**: the slam's jagged white-hot crack line (`Fissure` over `FissureGlow`) and its blades of
  light (`Spike`). The first After swapped them for squares and pixel pillars because the Minotaur's same shapes had
  been sent back (section 66): "a downgrade ... I liked a lot the spikes coming out in the trail". **A verdict on one
  kit is never a verdict on another**: never restyle a piece the user has not complained about.
- **Accepted** ("No, it's good how you made it"): the round Beam shockwave ring and wall replaced by the square ring,
  and the rest of the After. The user then asked for the sweep (section 69).
- **Standing**: ideas from a reference are filmed before and after, side by side, and the user picks (section 50).

### Where it stands

**The Double Axe's After is the game's** (`axeFx.luau`, `Assets/effects/axe/make_axe_effects_rbxmx.py`: its new slam
is `slam_burst`; the old `slam` stays for the Ghost Axe's landing), filmed through the game's module from the film's
cameras (`Assets/effects/axe/preview/ingame_*.mp4`): the same picture frame for frame. `AxeController` tells the raise
at the press (`axeFx.Raise`), nothing in first person.

Shared since (checked 2026-12-10): the helpers (`shade`, `paint_pixels`, `long_bars`, `molten`, `scorch`,
`dust_flat`, `fly_sparks`) are in `Assets/effects/pistol/make_pistol_effects_rbxmx.py`, a kit's later beats are
`Client/Utils/fxLater`, the boxes ride `motorParts`. Still each kit's own: the view's dim (a ColorCorrectionEffect in
axeFx, trexFx, spiderFx, diceFx, doomsdayFx...), never yet one shared helper.

### The checklist a kit is held against

Render the Before first, build the After in a film copy, film both from the same cameras (over the shoulder at real
speed, the big moment at a quarter speed, from above, and once on sand: `"Floor":"sand"`), read every frame, then show
the user; only what they pick goes in. Small and frequent things take 1 to 3 only.

1. A deep tone under or among the bright? 2. Hero pixels paint in the full hue, or pale light? 3. Every ramp ending in
the hue's dark while solid? 4. The big moment staged, or one frame of everything (bricks born under the flash)? 5. A
first frame with a picture of its own? 6. Sparks that jump and hang, or swell softly? 7. A body, and something left
after that outlasts the flash several times? 8. A finisher with an anticipation and a gap? 9. Does it read on sand and
from the player's own camera? 10. What was already liked? List it and leave it alone.

Also from the plan's "do not": a layer added to something thrown hundreds of times a second needs a measurement first
(`fxBudget`, section 5): on plain hits swap what is thrown, never add; count a sized burst by the square root of its
size. Hit-stop by emitter `TimeScale` needs an engine check first.

### Not filmed yet (ideas the study ranked, with no verdict)

- **Rays** (Laser, Doomsday, Orbital): a dark edge wider than the body, a jet back along the ray at the contact, width
  eased on in 3 to 6 frames and collapsed in 0.2 to 0.25 s.
- **Charges**: a dark heart in the ball, pops of 3 to 6 frames, floor rings 2 to 3x the ray's width closing to
  nothing, silence, one white frame.
- **Lightning** flicker as above; **chains and volleys**: markers adding up on a 0.10 to 0.15 s beat, nearest first.
- **Solid cubes for fire** (3D pixels on pooled parts): bench beside the glowing pixels on one weapon; the user
  rejected literal studs and candy balls once (section 30), so it is a look to pick, not to assume.
- **A complement for under 0.1 s on the contact frame**: bends "one hue a thing"; the user's call from a film.
- **Hit-stop by emitter `TimeScale`** (to 0.1 over 0.25 s and back): needs an engine check first.
- **The place's bloom** (0.1 / 6 / 1.789): raising it is the user's call.

Open: the helpers (`shade`, `paint_pixels`, `long_bars`) were moved to the pistol generator by section 69; the cost is
not measured in ree; not seen under Studio's lighting or in a match.

## 69. The sweep over every kit to section 68's lessons (2026-12-05, filmed before and after in ror, in both places)

The user's go: "Change all the vfx to meet the criteria of the new study ... the most satisfying and juicier it can
be." Every kit but the telegraphs (a warning is the hitbox) was held to section 68's table, each filmed before and
after from the same cameras.

**Shared forms, once** (`Assets/effects/pistol/make_pistol_effects_rbxmx.py`, above `kit()`; the pistol's output is
unchanged by them): `deep_of` / `dark_of` (a hue's deep and dark tones: its own hue, saturated, warm hues turned toward
red so gold cools to bronze, never olive; the flame's come out at (146, 42, 24) / (90, 26, 15)), `paint_ramp`,
`hang_speed`, `shade`, `paint_pixels`, `long_bars`, `fly_sparks`, `molten`, `scorch`, `dust_flat`, and
**`emitter(..., delay=s)`: a staged beat with no code** (the particle hidden for `delay`, its look squeezed into the
rest of a life grown by it; it flies while hidden, so a delayed layer is a slow or dragged one: dust, glints, puffs, a
body; sparks stay on the hit frame).

**What every kit got**: ramps that end in the hue's dark while solid; a third of each burst's pixels in the deep tone,
unlit; on frequent things (a bullet hit, a step, a strum, a plain enemy hit) counts swapped, never added; on big
moments long bars on the first frame, sparks or a shell on the burst's edge, a body, later beats by `delay`, a stain
that stays, flat dust, the light spreading as it dies. New layers are looked up nil-safe.

**What failed first inside the sweep (do not repeat)**:

- A dark tone on a dark skin came out near black (it has a brightness floor now, `enemyImpacts`).
- Dark ember bars 8 studs long read as planks (5 now).
- A dark third in a mushroom cap hung off its side from far away; on a rolling front it read as specks.
- Dark sparks over the sky read as flies.
- The Eye Book's first-frame bars came out as a white lens star (sent back before): thin crimson and dark lines.
- Bars longer than the splash crossed the crowd (the flask).
- The guitar's dark column pixels stood above the flames as blocks.
- Gold's computed deep brown read as dirt: the guns' gold cools to amber (`GOLD_DUSK`, `GOLD_DARK`).
- A flat dust ring from one emitter's SpreadAngle is a cone, never a disc.
- Close to the camera a fire's big deep-red squares can read as flat blocks (nuke, rocket): look at it first in Studio.

Kept as asked: silk, warnings, the Boombox's unbroken ring, the axe's crack and blades, the Minotaur's square Ring and
Print, every look a kit's section says was asked for. The Lich's square ring was resized to its reach.

**Cost** (by count, not measured in ree): big bursts +17 to 60% (rocket 33%, fireball 85 to 111, a giant die 105 to
169, T-Rex stomp 85 to 141, overkill 41 to 58), frequent ones the same. The guns' snippet is six files (one had grown
past the command bar's 67 KB).

**A streak is drawn only while it travels** (the user, on the upgrade's and crits' streaks "pointing outwards and then
pointing downwards but all in the same space ... the sweet spot ... is when they are traveling from an explosion").
A sprite along its flight (`VelocityParallel`, squashed long) slowed by Drag stands as a still bar, and pulled by
Acceleration it turns to point down and falls where it stopped. Of the packs' 1,422 moving streaks only 79 are still
drawn after they turn (`Assets/effects/vfxpacks/tools/streaks.py packs|rbxmx`): a streak in heavy drag gets no gravity,
and half shorten as they slow (Squash keyed toward square, a motion blur).

So the pistol generator's `emitter()` fits every `VelocityParallel` emitter with a stretch (`_while_travelling`): its
life ends before it turns 35 degrees or points 50 degrees down its pull, and before it falls under 0.15 of its launch
speed (the packs' median), a delayed layer's hidden flight counted in; where gravity would end it before 0.85 of its
given life, **the gravity is eased instead**; its squash follows its speed, never under 0.4 of the stretch. A drip
thrown at next to nothing is left alone; `keep_life=True` opts out.

**Thick, glowing and seen beats thin and correct** (round two, the user: "you replaced them for lines that are not as
thick, they don't have as much seconds for lifetime so they are not even seen and they are not as glowy ... the glow
made them better for the explosion"; the T-Rex stomp's "only live enough to be inside of other effects"). The sweep
had swapped the explosion glow's thick hot streaks for thin "jump and hang" sparks in drag 9 to 11, which the fit then
cut to 0.1 to 0.17 s. Every swapped streak went back to its pre-sweep definition, `hang_sparks` is gone, and
**`fly_sparks`** is the explosion glow's streaks for any kit (thrown at 3.4 to 6.3 radii a second into drag 2.5, 0.3 to
0.55 s, thick, brightness 2; the T-Rex's 1.4x thicker to read past its body). **What hangs is square pixels, never a
streak.** The Upgrade's Flecks and Sparks are the old glowing pixels (the user's preference); Health-up's keep the
fitted streaks.

**A kit's later beats are one shared list**: `Client/Utils/fxLater` (`Add(calls, at, run)`, `Step(calls, now)`), run
from the kit's own frame step on its own clock, never `task.delay` (which runs outside the step: a burst would miss the
frame's copies and ignore a slowed or held kit clock). A layer that only waits is `delay=` in its template.

**Tools** (`Assets/effects/vfxpacks/`): `sweep/pair.sh` (BEFORE | AFTER of any preview shot, `before/` the tree before
the sweep), `sweep/again.sh`, `sweep/reel.sh`, `tools/streaks.py`; films in `sweep/out/` (`REEL_biggest_changes.mp4`),
a note a kit in `sweep/notes/` (written before the streaks' second round). Several preview harnesses had fallen behind
the code and drew nothing but a `script error` in their log: **read the log of any film before judging it**.

**The glide's effects** (PlanAbilities.md "The Lich's own look", Animations.md 40;
`Assets/effects/lich/preview/glide/`): `GlideToes` at each toe (soul fire locked to the leg, a slow drip let go),
`GlideWake` fed with the speed (wisps and motes left hanging, never locked: the one part of the Lich's look that
trails, since it is the motion), and `GlideLand` for a landing, hop or push-off (mist blown out low). No ring and no
flash: a body settling is no blow. All through `doomFx.GlideCue`, on the frame the pose's cue fires.

### Do not (the whole sweep's list)

- Restyle a liked piece, or carry a "not house look" verdict from one kit to another.
- Use a Highlight (the 255 are the enemies'), full-screen white or inverted frames for every client, blur, spinning
  sprites, painted flipbooks, rainbow ramps, a ring facing the camera, a row of dots with no reason.
- Use negative LightEmission before it is checked in Studio.
- Let a streak (VelocityParallel) settle or turn to point down, or swap a thick glowing streak for a thinner, shorter
  one. Hang square pixels, never streaks.
- Use Alpha Erosion, Detail, Warp or UI particles: Studio betas, not in live games.
- Add a layer to something thrown hundreds of times a second without a measurement (`fxBudget`, section 5): on plain
  hits swap what is thrown, do not add. Count a sized burst by the square root of its size.
- Edit a kit another session is in.

Open: not seen in Studio or under its bloom, not in first person, the cost not measured in ree.

## 70. Kill All The Monsters: the Witch's abilities, a bottle of healing, a cauldron that boils the crowd out and a broom ride over the team (built 2026-12-05)

Potion Toss, the Cauldron, Midnight Ride and the class's look (PlanAbilities.md): kit `WitchFx` (`Assets/effects/witch`,
its README and every moment; films in `preview/`), drawn by `Client/Utils/witchFx` under `potionFx`, `cauldronFx` and
`rideFx`. Colours: the Healing Potion's brew (white-hot through rose and pink to plum, never wine: it bursts over bodies, section 142; gold sparkles), the campfire's orange
and a midnight violet; what heals is rose and gold, the poison's and the weapons' green kept out. Models: the Healing
Potion, the Cauldron, the Broom (Models.md 49 to 52).

In short: Potion Toss lobs the potion (1.25x, tumbling) onto the teammate's chest and smashes it (`PotionSmash`,
`Healed` on them, the splash's reach as the kit's square `Ring`, `Burn` on each monster shoved); the Cauldron appears
in a `Poof` 34 studs up, falls as a thing falls with its own `Shadow` growing under it, lands as `witchFx.Blow` (the
Double Axe's slam as section 68 built it, in rose, with a fountain of brew and a plum shade on the floor), boils (`Fire`, `Steam`,
ladle and bubbles), marks its heal's reach with `RingGlow` and pulses a square ring a second (`Gush`), spits monsters
out (`Boil`) and sinks (`Sink`); Midnight Ride climbs (`Mount`, lens +9 degrees), a `Wave` frame races out at the
heal's 120 studs/s, then `Rain` off the brush and a midnight grade on every eye within 70 studs (`WitchNight`).

- **The potion's heart** (`witchFx.Heart`) is the potion's mark (`make_healingpotion.py`'s `HEART`, 7 x 6) drawn as
  squares in a BillboardGui over a healed head: pops in, rises 2.2 studs, shrinks away in 0.95 s; at most 16, none
  past 160 studs. A heart says "health" from any side (Models.md 49). ror draws no GUI in the world: seen only in
  Studio.
- **A ribbon on a thing that tumbles rides a carrier that does not** (it swept a fan as wide as the bottle).
- **The cauldron's ring is glowing squares on the floor, never a line**, and its beat is the boil's: a teammate sees
  where to stand, a monster sees why it was thrown.
- **A falling thing casts its shadow**; that is not a warning (CLAUDE.md: only where its player cannot tell where it
  lands).
- **The midnight grade is an effect of our own in Lighting**, as the Lich's storm is.
- A Midnight Ride `Wave` is baked to 58 studs: a particle no bigger than the kits' biggest.

### The broom she always rides (2026-12-05, the user's: "the witch should always fly on its broom and the ultimate raises it")

The broom on her back fought the guns carried there, so every Witch rides it all the time, drawn only: her body walks,
jumps and is hit as any other; the broom and seat are a pose over it (`rideFx`, its `Tune`; Animations.md 39). Kit
templates `Hover`, `Hop`, `Buck`, `Sputter`, `Clatter`, `Wake`, in its colours plus the brush's straw.

- Riding: lifted, bobbing, banked and pitched on springs that overshoot once; its own shadow (its parts cast one, the
  kit's other models do not); `Hover` off the brush, more with speed; her steps silent and dustless. The glass heart
  hangs on its cord as a pendulum (toward the world's down less the broom's push).
- A jump: `Hop` thrown down off the brush, the broom bounced on its lift spring by how hard she lands.
- Her body going down: `Buck` at her seat, the broom flung up flipping, `Sputter` spurts for 1.1 s, `Clatter` where it
  lands (twice at most), laid on its side skidding (`rideFx.Throw`). Her next body: `Wake` at the heart, it rises and
  flies to her on an arc; she sits 0.18 s before it arrives (`rideFx.Wear`). Her first body: it swoops in out of a
  `Poof`. Class changed away: `Poof`, gone.
- **No square ring on its small moments** (a hop, a clatter): a small hit's square ring read as a weapon's (section 60).

Open: a real avatar on it in first person (the broom under the camera looking down), under the place's bloom.

## 71. Kill All The Monsters: the AFK world's floating beds, held up by a force (built 2026-12-06)

`src/Lobby/Client/Controllers/AfkController/Levitation.luau`, built in code on the house look's sprites (section 30's
`soft`, `frame`, `block`). Each bed bobs 0.6 studs over 4.6 to 6.4 s with a 1.1 degree sway, on the server's clock so
every player sees one height; under it a field of light the bed's size, a shaft below, pixels pushed down. At the bottom
of each bob the field flashes (its emitters' `Brightness`, which lights the particles already out) and a square wave
and a puff drop away (`fxBudget.Emit`). Films: `Assets/models/Lobby/AfkWorld/preview/`.

- **A flat sprite moving off true vertical turns toward its slant** (ror's particles.rs, which follows Studio): within
  2.5e-7 rad of straight up or down its turn comes from its emitter's axes, past that from the motion. A field that
  swayed with its bed drew every square as a diamond turned a different way each moment. The field rides the bed's rise
  and fall but never its sway, and its flat layers come off an Attachment turned to face down (off a Part's face they
  were turned anyhow).
- **A field is particles, not a SurfaceGui**: an image on a part's underside barely drew and cannot be flashed as a
  light; a flat soft particle can, through `Brightness`.
- **Size a field below the gap between neighbours** (0.7 of a bed): three beds side by side at 0.85 drew one bar.

## 72. Kill All The Monsters: the Lich's floating crown, burning at its points and taking the souls of its kills (built 2026-12-06)

The Lich Crown (a class cosmetic; model Models.md 53), moved by `EquipmentWearController/Crown`, its templates in the
Lich's kit (`Crown*`), drawn through `lichFx`. Its colour is the crown's own violet (its glow mask's ramp), never the
bones' soul blue; it follows the crown's painted glow (Architecture.md, EquipmentService, `TCosmetic.Glow`).

| Moment | What it draws |
| --- | --- |
| Always | a violet tongue of fire locked to each of its six points (violet from the root: born white they read as a white box over every tusk), round the crystal a breathing halo, glints and a drip (`CrownCrystal`), wisps and a deep shade under the band, more with speed (`CrownWake`); mask and light breathing |
| Its body comes in | grows out of nothing over 0.75 s turning once (`CrownForm`) |
| A kill of its Lich's | the soul flies to the crystal on a curve bent up and aside (`CrownSoul`, `CrownSoulTrail`); caught (`CrownCatch`), the crystal flares, the fire surges, the crown bobs |
| A cast | hops and twirls (the other way each cast), blazes, the crystal lifts, grows and spins up, glow 0.7 to about 2.3 (`CrownFlare`) |
| The Doom mark lands / a blow taken | nods toward the new body / knocked aside and down, dimmed |
| Doomsday | climbs 1.3 studs, spins (eased in), blazes; the ray kicks it with the biggest flare; settles facing front |
| Its body down | a hidden crown feeds nothing and its souls are let go |

**A thing floating on a body follows it in the body's space, its motion from the body's velocity, never by chasing its
place through the world; a point on the body is read down its joints** (the user: "it goes too behind of the player
while moving, it looks too goofy ... it kinda lags / snaps"). The first build chased the hat point through the world on
a loose spring and leaned with the lag; the root's place comes in uneven steps, so the lag jumped, and the head read
against the root jumped up to 0.3 studs a frame. Now: the hat point down root, waist and neck on a stiff spring, a
trail of at most 0.15 studs and a lean of at most 8 degrees from the body's eased velocity, a third of the head's pitch
and roll, bobbing at 0.37 Hz. Measured at a run (33 studs/s): the biggest frame-to-frame jump (second difference in the
root's space) 0.012 studs against 0.066 with the head read directly. The crystal's lift and growth stay inside
`make_crown.py`'s `check_crystal` (0.34 clear at the worst). Size and glow written only when they change.

Films: `Assets/effects/lich/preview_crown.sh` into `preview/crown/`. Open: a soul from a real kill in a playtest, many
Liches at once, a phone.

## 73. Kill All The Monsters: the Harpoon Gun, a harpoon that skewers a line of bodies, drags them and slams them (built 2026-12-06)

The tier 4 Epic, the Arsenal Bundle's (PlanWeapons.md, Models.md 55). `Client/Utils/harpoonFx` on the kit `HarpoonFx`
(`Assets/effects/harpoon`, its README; `preview.sh` from the repo root), driven by `HarpoonController`; its sounds are
`harpoonSounds` on its hooks. Colours its own: white-hot steel blades, the housing's sea teal as the air's spray, a deep
teal shade, the line's red. Mechanic and look were built together on `HarpoonCore`'s beats.

Beats: `Launch` at the muzzle (the gun kicks as a rifle: a spell carried in a gun hold kicks as a gun; its own harpoon
gone, the reel spinning); the flight (a copy of the harpoon 1.5x, a `Streak`, spray `Wake`, the red `Line` of 14 Beams
whose first rides the muzzle Attachment so it never trails the gun); `Thunk` at each body, which is thrown onto the
shaft over 0.07 s and rides it (`Bodies.Drive`) at the `DRAG_SPEED` (120 studs/s) with `Drag` under the pile; the head
bites (`Sink`), the pile crushes on, the `Slam` in beats sized to its reach with its square `Ring`, flat dust, a crater
of 3 studs plus 0.8 a body carried, bricks; the line eases slack over 0.12 s; `Rip`, reeled home tail first at 260
studs/s, `Seat`. Only then can the next fire (`HarpoonCore.HomeAfter`, server and trigger).

- **Nothing is made a shot**: the flying copy per harpoon piece and the line's Beams and Attachments are a row taken
  again; the wake and dust are kept emitter copies (`kitLayers.CopyOf`).
- **The shooter's own shot flies ahead of the server's word**, down the line its client works out
  (`HarpoonCore.Line`); the bodies come a round trip later with `Weapons.Harpooned`. Its drawn tip never goes back:
  told late of a body it passed, it stalls until the dealt tip catches up (a hitch that reads as the impact). Everyone
  else's is drawn from the server's word.
- A thin square ring down the shot and across each body read as panes of glass over the shoulder (section 60): gone. A
  pale glint along the taut line made it the Laser Cannon's beam: the line is unlit red.
- At a shot every 0.6 s, hanging pixels and a crater of the whole reach filled the floor and air with confetti and
  rubble: the slam is drawn for 14 studs and grown to its reach, about half the pixels, shorter lives, a small crater.
- The user's round: "a little bit slow" (now 220 studs/s flying, 120 dragging, carried bodies let past the walk cap);
  "the string is curved in a snap and then made straight" (slack eased in, taken taut by the reel); "I can shoot again
  while the other is still flying" (one out at a time).

Open: the real first person (launch at 0.3, the line's near end thins to 0.05), a drag through a real crowd of rigs.

## 74. Kill All The Monsters: the Skull Staff, flaming skulls that hunt and a Death's Head that chomps (built 2026-12-06)

The Lich bundle's tier 4 Mythic (PlanWeapons.md, Models.md 54). Kit `SkullFx` (`Assets/effects/skull`, its README and
`preview.sh`) in the Lich's violet over the house look, drawn by `Client/Utils/skullFx` from `SkullStaffController`;
motion `skullStaffMotion` (Animations.md 42), rules `SkullStaffCore` (a hunt the server plans from its bodies); sounds
`skullSounds` on `skullFx`'s hooks (Sounds.md section 8).

Beats: carried, the mask heats a cast and the spine's five discs light one a cast (pulsing when the Death's Head is
next); a cast lunges and three skulls (the staff's horned skull as a model, Models.md 58) grow out of the jaws over
their fan, then each is steered on a cubic curve onto its body as drawn this frame, landing on the server's bite beat,
jaw opening over the last 45% of each hop (`Bite`); a hunt ends in `BurnOut`. Every sixth cast the Death's Head (the
same model 3.8x) grows in the raised jaws with `Gather` (lens held 6 degrees wider), is let go (`HeadRelease`), chomps
down its line at 16 studs/s swallowing what dies in its jaws (`swallows`, `Gulp`), and bursts (`HeadBurst` over
`lichFx.Blow`) into eight skulls that hunt.

- **A skull whose plan is in when its fan ends never began its first hop** and stood on its body in one frame: the fan
  and the hunt are two states (`IsHunting`), the hop begun as one ends.
- **A blow's light reaches far**: the Lich's (34 to 40 studs) used for every bite washed the crowd violet for a second.
  A bite and a chomp have small lights of their own (9 and 14 studs, 0.22 s).
- **Seen from behind, where its caster's camera sits, a block skull is a pale box**: its fire is born through the
  whole braincase (emitters on the part's volume, not an attachment), and a darker nape, a ridge and temples make the
  back a head.
- **A kill thrown from the middle of a blast has no way to go** (thrown from exactly the body, kills flew back at the
  player): the throw's middle is behind the body along the skull's way.
- **A head let out of a raised staff is 4 studs over its line**: it swoops down over 0.45 s, or it fell past the hand.
- **Skulls born full size at the fangs stood on the staff's skull**: they grow out of the jaws.
- First person (Viewmodel.md 22): the skull out at the right a third of the way to the edge, at the crosshair's height.
- Cost: 3 parts a skull, moved in one `BulkMoveTo` a frame, up to 60 skulls; not measured in ree.

Open: a match (the swallow lives in EnemiesController, which the range does not run), its cost in ree.

## 75. Kill All The Monsters: the Flare Gun, a flare that sticks and a fire that travels (built 2026-12-06)

`Client/Utils/flareFx` on the kit `FlareGunFx` (`Assets/effects/flare`, its generator's docstring lists every template;
`preview.sh`). Signal red for the flare (a pink-white heart, red, crimson, their deep and dark), a fire's gold to ember
for what burns, a pink smoke: apart from the Fireball's orange ball and the burn tint's orange. Picked from the data
(`flareFx.IsFlare`: a shot that flies with no blast, bolt, lob or spell, whose marks burn). Its sounds are
`flareSounds` on flareFx's hooks.

- **The muzzle**: a first frame of a heart and long bars bright and deep red, a thin ring thrown ahead, thick sparks,
  pink smoke rolling out of the bell. Its first sizes filled half a close frame (bloom 2.5, bars 1.0); deep pixels that
  flew slow and big hung by the muzzle as dark squares: they ride the sparks' flight now.
- **The flight**: the gun's own shell 1.6x, its star lit (EmissiveStrength 6), a red streak Trail, sputtered sparks,
  pink smoke left hanging, a red light lighting the floor it passes.
- **The stick**: star first, riding the body's ground frame (boltFx's way); it burns for the burn's seconds, dying down
  over the last 0.7 s, then `Out`. A body killed drops it, and it burns on where it lies.
- **The spent case** is thrown from the gun as drawn, so first person's copy throws its own at its size.
- **What burns** (any Burn, through `flareFx.Burning` from `DebuffsController`): flames thrown round the chest and
  carried up to cover the body (from one point they were a few pixels on a body five studs tall); the 16 nearest the
  camera carry them (times the graphics scale), the 4 nearest a light.
- **The fire travelling** (`Enemies.DebuffBurst` with Burn): a ball of flame leaping on an arc to each body that caught
  it (55 studs/s, at most 0.35 s), bursting up there (`Ignite`; a crowd catching at once takes the smaller `CATCH`
  counts). At most 24 in the air; past that a body just bursts up.

Open: the burning and the leaps under Studio's lighting, a burning crowd's cost.

## 76. Kill All The Monsters: the Gargoyle's statues, dropped as walls, shattering into shards and waking to swoop (built 2026-12-06)

The Gargoyle class (PlanAbilities.md): its statue (Models.md 57, clips Animations.md 44) is drawn by every client
through `Client/Utils/statueFx` over the kit `gargoyleFx` (templates `Effects.GargoyleFx`, `Assets/effects/gargoyle`,
its README; `preview_gargoyle.sh`). Colours are the statue's: stone chalk to slate, and its amber (white-hot, pale
gold, amber, burnt orange, umber) for what glows. Each beat is the clip's own (`GargoyleCore.BEATS`), timed on the
receiver's clock from the moment it hears, as the server times its blow.

- **Stone Ward**: a soft shadow closes in as the statue falls from 46 studs holding its Land clip's first frame, let go
  0.1 s before the floor; the landing is the Double Axe's slam in amber and stone (`Slam`), the amber square ring, the
  floor broken, dust squeezed out from under the plinth.
- **Stone Heart**: chips fly into each biter's face, the statue knocked by its Hit clip and a sprung knock.
- **Shatter**: amber pixels drawn into its chest through the gather, then shards (slate blocks on a hot amber ribbon)
  arcing into each body (`ShardHit`) or the floor.
- **A Shatter is a barrage, never one frame** (the user, 8 statues: "the things that they throw don't have
  particles"). Every shard left and landed on one beat: 56 to 72 ShardHits in one frame, past kitLayers' 24 copies of a
  template a frame, so two thirds drew nothing (an emitter moved and fired twice in a frame draws once; ror does not
  show it). Now statues fire nearest their Gargoyle first, `GargoyleCore.Shatter.STATUE_GAP` (0.06 s) apart, and each
  statue's shards `SHARD_GAP` (0.03 s) apart, nearest body first; the server deals each as it arrives; hits are heard
  at most every 0.09 s (a rattle); any burst that can still bunch goes through gargoyleFx's laters line (18 a frame).
- **Awakening**: on Crack and Shake its body throws dust, grit, chips and pixels off eight bones; its eyes trail amber;
  a swoop's landing is the same `Slam` at its reach; settling, the glow sinks to stone.
- **Breaking**: a crumble burst and bricks where the pieces land; the plinth breaks on its own as the remains sink.
- **The downwash**: an awake statue's wings blow the floor's dust out under it as each downstroke ENDS
  (`GargoyleCore.GUSTS`, read off the clips' maths; `statueFx` `stepFlaps`, `wingsFx.Downwash` at twice a player's
  size). Its hover's talons are 6.3 studs up: a giant's wings move the floor from there, a player's stop at 5.

### A glow write and the FastCluster (measured 2026-12-07; numbers in `performance/17-fastcluster-rebuilds.md`)

The user's report: Shatter lagged, the MicroProfiler full of `updateInvalidatedFastClusters` >
`FastCluster::updateGeometry`. The statue's glow was the stone's own `EmissiveStrength`, eased every frame through a
gather (about 120 writes a statue). Measured by counting `FastCluster::updateGeometry` a frame through
`require("@rbx/LibMP")` in the MCP's `execute_luau` (`performance/scripts/fastcluster-probe.luau`; ror, ree and rur do
not emulate it):

| Write on a skinned statue in the world | Rebuilds a write | Cost a write |
| --- | --- | --- |
| `SurfaceAppearance.EmissiveStrength` or `EmissiveTint` | 1 a cluster | 1.40 ms (six at once: 2 clusters, 3.19 ms) |
| `MeshPart.Material` | 1 | 1.40 ms |
| `Transparency` crossing 0 | 1 | 1.48 ms |
| a new Bone (a kit's Bone and its emitters) | 1 | 0.15 ms |
| `SurfaceAppearance.Color`, Transparency above 0, an emitter parented to a bone, `Emit`, a plain Part beside it | 0 | free |

A cluster holds about three statues (skinned meshes outside a Humanoid share one per 128 studs), so one statue's
write rebuilds its neighbours too. Eight statues glowing every frame: 3.75 ms a frame.

The rules (CLAUDE.md, "A glow that moves never lives inside a Humanoid's model or on a skinned mesh"):

- **A skinned mesh's glow that never changes is free; one that changes costs a rebuild every frame it changes.** Its
  emissive, Material and the opaque/transparent boundary are set before it is parented and never written again; a heat
  that rises and falls is drawn round it (a light, particles) or by `SurfaceAppearance.Color`, which only darkens or
  tints. The statue's heat is an amber PointLight of its own at its chest (`statueFx` `HEAT_LIGHT`, `HEAT_RANGE` 16)
  in an Attachment in Terrain, outside the rig; the stone's mask stays at its resting 1.
- **Kits that add a Bone are made before the mesh is parented** (`statueFx.Drop`: Gather, the Eyes, Wings, Fall) and
  kept for its life: the eyes are fed only while awake (`IsEyesLit`), never destroyed and remade.
- **A Humanoid's model is one FastCluster too, and the Humanoid is what makes it one**: a non-skinned MeshPart's
  emissive written loose, welded in a Folder, in a plain Model, a Model with a Motor6D, or with an
  AnimationController rebuilt nothing; in any Model holding a Humanoid every write rebuilt the whole model (0.43 ms a
  lone mesh, 0.46 a bare avatar, 1.9 ms an avatar with a worn set). In the character, `SurfaceAppearance.Color` and a
  Weld's `C1` rebuild nothing.
- **Switching the Humanoid off does not take it out** (`EvaluateStateMachine = false` with a ControllerManager still
  rebuilt every write). Without a Humanoid Roblox draws no classic Shirt, Pants or face on an R6 body, so it stays.
- **A part welded to the character but parented outside it is not in its cluster** (a Weld to the Torso, the part in a
  Workspace Folder: 0 rebuilds, stays on its spot). What then stops applying is everything that finds it through the
  character: first-person hiding, `LocalTransparencyModifier` passes, removal with the character, descendant searches.
- **Found that way**: the Rex Legs' ready breath rebuilt each wearer's avatar every frame (1.3 to 1.9 ms, on every
  client drawing them). Fixed by drawing worn pieces and class marks outside the character, glows kept
  (`GlobalClient/Utils/wornLooks`: 0 rebuilds in 60 frames with 174 glow changes); the scene cameras, the execution,
  the revive and the heli squad hide them with the body, `copyCharacter` copies them in.
- **Held weapons the same way** (`wornLooks.Hold`, in `Workspace.HeldLooks`, welded to the Handle as built; the Tool
  and Handle stay in the hand): the Laser Cannon's breath rebuilt the avatar 9 of 10 writes before, 0 after.
  `EquipmentWearController` draws the model out as a Tool comes into a body and puts it back as it leaves. Anything
  that looked into the Tool asks `wornLooks.ModelOf`, `ToolDescendants` or `CloneTool`. **Never put the model back in
  the Tool to clone it**: the PlayerModule shows anything added to a held Tool a frame later
  (`LocalTransparencyModifier = 0`) and first person's hidden gun came back. A body scaled with its tools (Frenzy)
  puts them back for the `ScaleTo` only (`wornLooks.WithToolsIn`).
- **First person's copy**: its Humanoid (for the shirt) holds only the arms (`Arms`), the gun's parts beside it (14
  rebuilds in 60 frames before, 0 after).
- **The back gun** (lobby) is drawn in the worn pieces' folder with its weld beside it, not in the torso (a body's copy
  clones the folder and moves the weld onto its own torso).
- **A ViewportFrame rebuilds on every glow write, inside a Humanoid's model or not** (0.38 ms in it, 0.15 ms beside
  it): stage avatars and the shop's bundle shows pay that while their screen is up.
- **A size write is a rebuild too**: `Size` on an avatar copy's Torso or a worn piece in it, 2.05 ms with the worn set,
  0.28 ms bare: strip a copy's worn pieces first (`equipmentPieces.Strip`). The Decoy, which resizes as it squeaks
  and swells, is its own doll of six MeshParts with no Humanoid (Models.md 106).
- **The sweep for the rest**: enemies and bosses take only event writes (tints and flashes are Highlights); bolts,
  flares, skulls, shields and the Bite's heads are loose parts in folders of their own; `lookPaint` writes a glow only
  on a repaint.
- **An enemy crowd's rig** (60 Walker rigs): destroying one rebuilt the crowd's shared cluster 13 times (~4.6 ms
  each), parenting a new clone 3 to 4 a spawn, parking it (Root far away, clips stopped) and taking it back 0, a
  Highlight's FillTransparency or Enabled 0, **the mesh's Transparency every write** (~3 to 4 ms: an arrival's fade
  rebuilds the crowd every frame it runs). So rigs are parked and reused (CLAUDE.md, enemies; checked: 60 killed then
  60 spawned made no new rig), and the arrival's fade is to be replaced (Plan.md). An Animator whose tracks were all
  stopped with fade 0 leaves a bone set by hand alone.
- **Measuring in the Game place needs the profiler's memory at 300 MB, switched off between windows**: at its default
  it kept 2 of 240 frames, at 1,500 MB the place fell to 7 fps. Reading the capture stalls Studio, server too, so a
  server script driving a test counts frames (`Heartbeat`), never seconds. The milliseconds read while capturing are
  not the game's (18 to 20 fps against 150 to 240). A Studio window behind another draws nothing to measure.

## 77. The leaderboards' champions' auras (2026-12-06; round 2 2026-12-08)

Asked for: "an aura, like the one of the lich, but made for each leaderboard in a style that it's of them". Built as
the Lich's is (`Assets/effects/leaderboards/make_leaderboard_effects_rbxmx.py` on `../lich`'s helpers, the kit
`LeaderboardFx`, worn by `Client/Utils/championAura` in boxes welded to the body, fed near a statue and on every
crowned player).

**Any aura can be repainted, so two auras that differ only in colour are the same aura** (the user, round 2: "the
kills leaderboard aura is the same as the lich but in different colors and the player can already change the colors").
Each has its own shapes, its own motion and its own beat (`championAura.BEATS`), and a chest light pulsing with it
(`LIGHTS`). The Lich's alone rises as fire.

- **MOST KILLS, rage: a heart that beats** (a thump and a lighter one 0.2 s after, every 1.15 s; made again 2026-12-27, section
  142: it dripped, over a pool). Each thump: spikes of white-hot light stabbed out all round (`Lash`, born on a Sphere's
  shell, leaving along its radius), the heart's flash behind the body, a thin red square opening across the floor with embers kicked up at
  its corners (`KillsFeet`, only where there is a floor), and up to 15 voxels thrown out to a crown round the head and
  shoulders (`KillsBurst`, `championAura`'s `SITES`), cooling white-hot, orange, dark while solid. Between beats rage crackles
  as static (lines 2 to 3 frames long). Nothing drips, pools or rises, and no red stroke lies over the body.
- **What is snapped in is wound up first** (the user: they should "go out a little bit and then go in again"): the voxels are drawn a
  fifth of their way further out, slowing to a stop over 0.15 s, then into the heart faster and faster over 0.24 s, up to
  0.05 s apart, so the ring breathes and never moves as one plate.
- **HIGHEST WAVE, the tide: waves come in sets** (three swells 0.32 s apart every 2.6 s): a square ring over a faint
  sheet of sea rising level round the body (`WaveRings`, VelocityPerpendicular), a crown of water up out of a ring round
  the feet that rains back (`Crown`, `CrownDrops`), a ripple. Between sets: hollow squares wobbling up as bubbles, spray
  on arcs, an undertow behind it, foam on a pool.
- **#1 ON BOTH, ascension: light drawn in, then let go** (every 3.2 s): lines of light pulled in from a shell (`Gather`,
  faint setting off, bright arriving, faster as the beat nears), twinkling stars, a halo over the head (`BothHalo`), a
  magic circle under the feet, runes lifting off the shell; on the beat everything goes up (a column of streaks, a flash
  with rays and stars, `BothCore`, the halo flaring, a circle flung open). No fire anywhere.
- **A beat's centre-piece is thrown from a point** (a 0.2-stud box at the chest): born anywhere in the torso's 4-stud
  box a flash stood off to one side of the body.
- An emitter's shape is the generator's `shaped` (Sphere's shell, Disc's rim with ShapePartial), which ror draws as
  Studio does. **A Cylinder's axis is the box's X or Z, never its Y**, whatever the EmissionDirection, so a ring round
  a standing body is a Disc on a flat box.
- Runes born in a box sat on the shirt as letters: born on a shell, clear of the body.
- An aura is about 150 particles a second plus its beat's bursts; half that read thin.
- **The statues' flares** (`Pose.Cue`): each crown flares with its aura, hopping, turning, its stones blazing
  (`make_champion.WAYS`' gem ramps, `LeaderboardController/Crown`).
- Films: `Assets/effects/leaderboards/preview_aura.sh` (`own`: all four with the Lich's; `same`: all four painted Red
  and Gold, which must still read as four auras; `statue`; `kills`, `wave`, `both`, `lich`) and
  `Assets/ui/leaderboards/preview_statues.sh`. A new aura is filmed beside the rest in one paint.
- A place missing round 2's kit draws none of its new templates: `tools/studio_mcp.py run game|afk
  Assets/effects/leaderboards/leaderboard_effects.luau --save`.
- **The money aura, remade 2026-12-20** ("not really on our style"): gold is the aura and green only the notes' ink. The
  vault's deep green haze behind the body read as a muddy shadow: it is a gold haze now (`Haze`, ending in a deep brown),
  with studded gold motes rising off the body's shell and hanging (`Motes`). The notes are the game's own bill model
  tumbling (`note_sheet.py` from `Assets/models/Money/bill.py`, Models.md 124), drawn bigger (0.95 a note in the rain):
  the old sheet's note with a `$` was a generic one. Before and after: `preview/aura/money_before_after.mp4`, the old kit
  in `before_money/`. In the Lobby, Game and AFK places (saved 2026-12-20).

## 78. The Gargoyle's flight: dust blown out under every beat, grit off the wings, an amber pulse (2026-12-07)

The body and wings are Animations.md 46; what is drawn round them is `Client/Utils/wingsFx` (called by
`Passives/StoneHeart`'s client on each `BodyPoseController.GlideCued` cue) and the wings' own module, on the Gargoyle's
kit. The floor is the arena in a match and `Workspace.Lobby` in the lobby and AFK world.

- **Every downstroke blows the floor's dust out** in a ring of `DustFlat` (4 puffs at random angles, never a fixed set
  of directions), thinner the higher the body (none at 5 studs up), and shakes grit off the wings. A hop is a bigger
  ring, a push off throws it back along the way, a stop on ahead, a landing adds `Settle`.
- **An effect a stroke makes is drawn as the stroke ENDS, never as it is told to begin** (the user: "the sounds and
  effects don't happen when the swing goes down, happens when the swing goes up"). The dust was on the Flap cue, told
  0.1 s before the stroke's top for its sound, with the drawn wings 0.05 s behind again: a quarter second early. It has
  its own cue (Gust: the drawn arm 0.9 of its way down, read off a stand-in on the arm's own spring, `Wingbeat`; a
  downwash takes 0.1 to 0.25 s to reach the floor), and none while a cast holds the wings. A hop's bigger ring waits for
  the hard stroke's Gust (`wingsFx.Cue` keeps it up to 0.6 s); a landing and a stop draw at once. **One cue for a sound
  and another for what is seen: a sound leads its moment by its own attack, a picture does not.** Checks after changing
  the stroke: Architecture.md, the Gargoyle's.
- The amber stone in each wrist pulses on the downstroke (emissive 1.8x, fading; 3x on a cast), written only when it
  moves 0.05. It lives outside the character (section 76).
- **A thin pale streak off each leading claw** (`WingTrail`) on a hard stroke, a flare and a cast: at 0.16 s, half
  opaque and a claw wide it drew two white sheets on a jump; now 0.12 s, 0.72 clear, 0.45 wide tapering to nothing.

## 79. Kill All The Monsters: the Freeze Ray, a charged ray of frost, a chill that builds, a freeze and a shatter (built 2026-12-07)

`Client/Utils/freezeFx` on the kit `FreezeRayFx` (`Assets/effects/freeze`, its generator's docstring lists every
template; `preview.sh`). Ice, the weapon's element (never one of the four firing colours, section 46): a blue-white
heart, pale ice, ice, azure, their deep and dark blues; a cold mist that SINKS where smoke rises. Picked from the data
(`freezeFx.IsFreeze`: a hitscan shot whose marks chill). Sounds `freezeSounds` on its hooks.

- **The charge** (0.7 s, `TGun.Charge`; built after the Doomsday ray's, section 67): a crystal of ice light grows at
  the emitter, spinning faster, streaks of frost spiralling in (none launched that could not land by the boom), two
  steps (a frost ring across the aim, the crystal jumping), a held breath over the last 0.09 s, then the boom. Let go
  early it crumbles (`Fizzle`). Others see it through `Weapons.Charging`. The crystal is drawn at the muzzle each frame
  from a getter, so first person's copy and a third-person gun both carry it.
- **The boom**: first-frame heart and long bars bright and deep blue, a fat and a thin frost ring thrown ahead, cold air
  out of the sides, mist that sinks; `RecoilDeg` 4, `Shake` 1.8; the emitter kicks (gunAction's `Barrel`).
- **The ray**: the Laser Cannon's and Doomsday ray's ribbons in ice (white core, pale ice body as paint, deep blue rim,
  faint azure band, frost pixels at two speeds); 1.55 studs of body; a neck at 0.3 of its width opening over 9 studs;
  out in 0.06 s 1.5x wide, settles, collapses over 0.36 s band first, core a hairline last; frost rings down it, snow
  left hanging, frost thrown up off the floor.
- **A crack** on each body it goes through and where it ends; frost left lying on the wall or floor.
- **A chilled body** (`freezeFx.Chilled`, from DebuffsController and RangeController): its own Highlight tinted deeper
  the further chilled (`DebuffsCore.ChillTint`; the level rides `Enemies.Debuffed` / `Range.Debuffed`, in 254ths, 255
  frozen through), mist falling and snow drifting; the 16 nearest carry them.
- **Frozen through**: a frost ring out under it, shards up round it, cased in ice to the knees (six translucent
  SmoothPlastic pieces on its ground frame, the 10 nearest; `Ice` material drew as grey slabs); a thaw cracks it off.
- **The shatter** (a body killed frozen through bursts as an overkill: EnemiesController and RangeController ask
  `IsFrozen`): heart, bloom, rays, frost rings, ice chunks, rime stain, the case flung off; then shards fly into each
  body its shatter hits (`Enemies.DebuffBurst` with Chill: `freezeFx.Shards`). Drawn once, whichever reaches the
  client first.

**For any weapon named for its shot** (the user: "It doesn't appear to be a 'ray' ... it's more like freeze
projectiles"; then "too much firerate to be a ray ... each shot takes a little to load ... then BOOM and it's more
thicker"):

- **The name is the shape and the rhythm.** A ray is an event: a charge seen to load, a held breath, a boom, a thick
  beam. When the rate contradicts the name, change the look and the rate with it; rebalance in the band after
  (Balance.md section 3).
- **A charge is the Doomsday ray's at a gun's size**: something growing at the muzzle, things flying in, steps to
  count, a gap before the shot.
- **A thick ray beside its own camera needs a neck and a narrow glow**: a glow band 3x the body read as a slab of glass
  with blue rails; the glow is 1.5x the body, more see-through, the rim a fifth wider, and a second set of ribbons gives
  the neck (a Beam's width runs linearly between its two ends only).
- **Each ribbon collapses on its own beat** (the Doomsday ray's `GOES`): together they blinked out.
- **A ray's near end lives in Terrain and follows the muzzle each frame**: on the held tool's Handle it put our
  attachment in the holder's character every shot.
- Mists first buried the crowd: every mist about half and more see-through. Square rings at 2 to 2.4 studs read as
  panes beside the camera: 1.5 at the muzzle, 1.7 a crack, 1.0 down the ray. The shatter's heart washed the frame
  white with a crowd shattering: smaller, ice-coloured.
- **A test's other bodies stand beside and behind its subject, never in front**: a film of one frozen body showed no
  case, the knot round it in the way.
- The range's dummies die to one shot, so the chill, freeze and shatter show only in a film or a match.

Open: the chill, freeze and shatter in a match under Studio's lighting, a frozen crowd's cost, others' view of a charge.

## 80. Kill All The Monsters: the Shark Launcher, a whole shark flung at the crowd, biting its way through and diving into the ground (built 2026-12-07)

`Client/Utils/sharkFx` on `SharkCore`'s beats, templates in `Assets/effects/shark` (README.md, `preview.sh`), its
controller `SharkController` (the view's answer, the sounds' hooks, bodies near a point; sounds `sharkSounds`). The
shooter's shark is traced as they fire, everyone else's from `Weapons.Sharked`; every side traces the same flight over
its own arena (`SharkCore.Run`), so only head, aim and count cross the wire. Every GiantEvery-th shot is the giant,
black: `SwimSharkBlack`, the same meshes with its own colour map (a script cannot repaint those MeshParts).

**The user's takes, as rules**: under the floor with only its fin "loses the shark element ... it should do an arc to
its target ... it looks pretty strange if it goes up or down in a snap"; floating after its last bite "looks strange
... it would be good that dives in the ground ... a smooth arc (without being a snap) ... and that also does damage and
a shockwave"; "all the sharks come a little below from where the shark in the gun is ... when it grows up it goes inside
the player ... it should grow as it is moving forward ... if the player lets the shark build up the size it does more
damage". So: it leaves tipped up exactly on the launcher's shark, slows, grows as it flies and bites harder the bigger
it is, then bends down in one smooth arc and dives nose first, the dive its bite.

### The beats

- **Out of the launcher**: `Launch`, a crescent `Sheet`, and a copy of the swimming shark **exactly on the launcher's
  own shark as drawn** (`TShot.Lying`: third person `sharkAction.Shark(tool)`, first person
  `ViewmodelController.GetPiece`), read every frame until it leaves: the copy's frame is that body's CFrame times the
  inverse of the copy's body piece, its size theirs over the piece's; it eases onto its flight over `BLEND` studs
  (CFrame:Lerp). Measured: 0.07 to 0.12 studs and 0.03 degrees off on its first frame (a first round drew 3.7 studs
  where the gun's was 5.0: a copy's parts were cloned at the model's own size).
- **It grows as it flies** (`SharkCore.SizeAt`), its nose on the curve, so its tail only moves forward and nothing of it
  passes through its holder (`preview.sh behind`). The build-up shows: tail beat faster and wider, jaw working, water
  streaming harder, a glow of water (`Aura`). Nothing streams off it within `CAMERA_CLEAR` of the camera (in first
  person its water filled the view).
- **The flight**: nose on `SharkCore.At`, never turned faster than `TURN_RATE` (a wall met on its way gave a 23-degree
  step in one frame before the cap); `Drip`, `Wake`, a `Streak` ribbon off the tail.
- **A body on its way** (`SharkCore.Passes`): jaws snap, a chomp, `Slash` through the chest, at most `PASSES` drawn.
- **The dive** (`BiteAt`), as big as it has built up (`SharkCore.Growth`: bursts, counts, crown fingers, sheets, light,
  shake from their `*_LOW` up; past `PUNCH_GROWTH` the lens punches); the ring stays at the dealt reach. The floor
  breaks open round the hole (`HOLE`), then in beats (`DIVE_STAGES`) the flash, a column of spray, the crown of water
  (`Jet`), crescents (`Sheet`), foam ripples (`Ripple`), the `Ring`, the crater, bricks, flat dust. Survivors are tossed
  (`Bodies.Drive`); kills thrown high (`blasts`); the giant's swallowed (`swallows`).
- **Under the ground** (`SINK`): on along the way it dived at its last speed, each piece wholly under the floor's top
  hidden. Under a deck a stud thick its nose shows while its body crosses the deck, and `brokenFloor`'s chunks poke
  through a deck that thin (every kit's do).

**Water references** (`~/Downloads/VFX` WaterVFX, WaterSpell, WaterWheel), made in the house look and filmed before and
after (`PLAIN=1 preview.sh divestills`): the crown is `Jet` (a thick streak gone before it turns, square droplets off
its tip), the swirls `Ripple` (two square foam rings), the crescents `Sheet` (a solid Beam bent by code, foam at its
crest, thinning evenly over 0.6 s, reaching most of the bite: a third of the reach was lost in the flash), the ribbon
`Streak` (0.08 s and half the tail's height: 0.16 s and its whole height read as a white wedge 18 studs long). Without
them the dive read as a blast with blue pixels.

**Measured**: pitch at most 3.5 to 4.4 degrees a frame (8.6 on a 10-stud point-blank shot, a step every frame, never a
jump), every launch within 2 degrees of level; no piece shown wholly under the floor it dove into; the ring's sides at
7.8 studs with corners on the drawn 11, the dealt reach 12.5. Cost: about 470 particles at a giant's dive peak, 3 parts
a shark, a Trail, 2 rated emitters, up to 4 Beams for 0.6 s (pool of 24).

**Its clock and its writes**: every beat runs on the module's own clock at the time scale `Step` is given (the match's,
`SharkController.GetDeltaTime`), so a slowed match slows its flight with the server's dealing (on `os.clock` a dive in
slow motion landed before the dealt one). Size is written in steps of `PIECE_SIZE_STEP` (a growing shark was a Size
write a piece a frame); hidden pieces are found from the frames just posed, not by reading parts; the camera read once a
Step.

**For sound**: `sharkFx.OnPass(shark, at, power)` and `OnDive(shark, at, radius, power)` carry `SharkCore.Power` (0.6
point blank to 1.3 full grown); films print `SHARKBEAT <Pass|Dive> t=... power=...`.

Open: a match (the range has no Drive, so its dummies are not tossed).

## 81. Kill All The Monsters: the Boulder, a rock formed out of the floor by an earth-bender's power, thrown through a lane and burst back into its pieces (built 2026-12-07)

Tier 3's Mythic, the Gargoyle bundle's (PlanWeapons.md, "The Boulder"): `Client/Utils/boulderFx` on
`BoulderController`, motion `boulderMotion` (Animations.md 48), numbers `BoulderCore`. Films:
`Assets/effects/boulder/preview.sh` (README beside it; `play`, `timed`, `form`, `boulder`, `hand`, `hold`,
`burst_slow`, `side`, `top`, `fp`), drawing the real SurfaceAppearances by path (`local_rock.luau`: ror draws colour
map, mask and tint; a bare `TextureID` copy hid the glow and burn for four rounds).

**The rock is its model's pieces** (Models.md 67): a rig of copies of `Boulder`'s or `BoulderSmall`'s pieces (stones,
heart, crystals, debris), pooled by model. Every throw's look is `BoulderCore.STAGES` (model, size, seams opening,
crystals grown, debris hanging, glow). **Its effects are the Gargoyle's kit** (`gargoyleFx`, `GargoyleFx`'s templates),
its class's look: no template is new.

- **Forming**, over the wait between throws: the heart swells; the stones are torn out of the floor on the rock's side
  of its holder (within 70 degrees: from all round they flew up through the body), one after another, each swinging
  in **the short way round** and 0.1 to 0.3 of a turn more, tumbling 0.6 of a turn, flight 0.28 of the wait, settling
  with a small overshoot (1.1); each snap a blink, grit out of its seam, a pulse of the rock; the crystals grow out of
  the heart; whole at the window's close with a flash. Gather, Fall and the trickle at about a third of their first
  rates; the floor broken under every 9th stone torn (never in first person: its slabs filled the view). Past 90 studs
  the stones swell in where they sit.
- **The timed press** (Architecture.md, WeaponService, the Boulder): on its holder's screen the circling stones (1 to 4) close as the
  window's ring and are lit while a press is good; a glint thrown **on the camera's side of the rock, past its surface**
  (0.9 of its half width), again smaller each beat (four a second) with the rock's light flaring white. Done right
  (`Perfect`): the Slam's first frame, a big light, the stones rush in over `SNAP_SECONDS` and it flies as it is whole;
  others play `Snap` as its timed throw arrives. Its size swells in over 0.32 s on a back-out ease on every client.
  Too early: glow to a third, `Wake` dust off it, its ring falls, and it **shakes its head: no** (the user: its sound
  "sounds like an actual refuse ... it should shake the boulder"): three swings over 0.5 s, still swinging as the
  sound's deny peaks (`boulderFx` Tune `CRACK_*`).
- **Thrown**: ShardHit's chips off its way, a tumble, grown from first person's size to the world's over 0.12 s, a thin
  ribbon (as wide as the rock it read as a beam), debris strung behind; at each body chips on through it and, three
  times at most, a stone knocked off (one a body, through a lane of 14, left only its heart).
- **The burst**: every piece flung out, bouncing once, sliding, shrinking away; Crumble and Burst at its reach; the
  Gargoyle's blow on the floor (`gargoyleFx.Blow`) with a second ring from the 4th throw on; kills thrown out.
- **Bigger burns brighter and darker**: the mask's glow a throw's own (`GLOWS`, 1.2 to 6.2), the light following it,
  the colour map tinted darker and warmer by throw (`BURNT`, 1 to 0.58, the blue going first). At 0.45 the boulder was
  a black blot with no faces.
- **Every piece rides the rock's heart** (`holdRig`, `setOffset`; CLAUDE.md, "a thing of many parts rides one part"):
  a whole rock waiting costs one Weld write a frame (37 before); in flight about 12 moves a frame (38 before); a piece
  let go is anchored where heart and offset put it (`looseFrom`). Loose pieces are dropped by a swap, not
  `table.remove`.
- First person (Viewmodel.md 26): hand and rock lower and further right, the rock at 0.85 of its size (0.55 was "too
  tiny").

What it taught:

- **A conjured thing floats off the hand on a spring of its own**, with the debris that shows the gap. Slower and more
  spectacular is paid back in the blow, never in a faster rhythm.
- **A forming that swirls has to be calm to be read** (the user: "too much things swirling around and they are too
  fast"): the long way round in a third of a second was too fast.
- **The kits are the thing's size**: Gather's and Fall's particles at the rock's half width over the boulder's (never
  under 0.3), fed as many fewer ("the smoke is big even in the small rock"). **A big thing's forming hides in its own
  smoke**: at 14 puffs a second and Gather's glow at 4 it was a pale ball; at 5 and 1.2 the stones read.
- **A cue the player must catch is thrown on the camera's side of the thing and sized past it**, and repeats while
  live: from the middle of a big rock the glint was hidden by the rock.
- **A size change on a reward swells over a third of a second**, never in one frame, on every client.
- **Power is shown by burning**: glow up and stone down together; darker than about 0.58 of the stone's own colour its
  faces are lost.
- **A rig's pieces held on Welds must be unanchored**: a copy is made anchored, and a Weld moves nothing anchored (every
  held rock drew at the world's origin).
- The release's white square was the kit's ShardHit core at the hand: dropped.

## 82. Kill All The Monsters: the Mandrake's abilities, pods that sprout and spit, a giant mouth out of the floor and a jungle (built 2026-12-08)

PlanAbilities.md, "Mandrake". Drawn by `Client/Utils/podFx` (the pods), `biteFx` (Big Bite) and the Overgrowth kind,
over `bogFx` (the kit's bursts, rings, broken floor, lights, thorns and seeds in flight). Kit:
`Assets/effects/bog/make_bog_effects_rbxmx.py` (`Effects.BogFx`, into all three places by `python3 tools/studio_mcp.py
run <place> Assets/effects/bog/bog_effects.luau --save`). Films: `Assets/effects/bog/preview_bog.sh [pods pods_close
bite bite_close bite_slow roots_slow overgrowth giant giant_close lob_slow cards cards_close card]` on the local rig
(`make_bog_rig.py`). Colours are the pod's: the sap (the one glow, white-hot lime down to swamp black), the leaves'
greens, the head's plum, bark and dirt; what is a plant or dirt is never light. Each beat calls its named cue under
`Sounds.Abilities` (`PodSpit`, `BiteSnap`, `GiantRoar`, ...).

- **A seed** flies point first, turning about its length; it goes in with clods and leaves, a small crater; the bud
  pushes up out of the broken floor (the Root raised, no Size write) and bursts open.
- **A spit**: the pod turns to its body on a spring before it spits; on the clip's `Fire` a gob of spray leaves along
  the thorns' way out of the mouth, a pale thorn on a ribbon per body of the volley leaving from behind the teeth, each
  homing on its body and splashing where it goes in, as the server deals it.
- **A bite on a pod**: chips and sap, the Hurt clip; the pod browns with its health (`SurfaceAppearance.Color`, the one
  free write: section 76). **Fed**: the next size bursts up where it stood. **Withered**: leaves fall, the bulb sinks.
- **Big Bite**: the floor cracks, a Crook root screws up beside each body hooked and curls over its back, the body
  dragged in (`Bodies.Drive`) with a furrow; Claws stand up round the knot as the jaws (Big Bite's head,
  `Models.Bog.BiteHead`, plum and lime) burst up and SNAP; what the snap kills is pulled under (`sinks`); two chews; the
  living spat out flying; a swamp pool for the ability's Duration. **Roots grow, never snap up** (the user: "the vines
  come out in a snap"): a root rising 6.8 studs in 0.2 s on an ease-out moved 1.7 studs in its first frame; now 0.45 s
  eased in and out (0.38 studs a frame at most), sinking over 0.3 s and put away only once under the floor (`biteFx`'s
  `ROOT_*`).
- **Overgrowth is the Giant Pod** (round 4; Models.md 72, `Models.Bog.Giant`, overgrown painting: red-orange head,
  gold sap), so its effects are drawn in its gold, never the pods' lime: `RingGold`, `SpitGold`, `GlobHit`,
  `AmberPool`, `SlamGold` (built by `golden()`). It erupts and roars (`Roar`), slams its head ahead (`SlamGold`, two
  gold shockwaves, crater, bricks, the hardest shake), spits, and overgrown pods burst up as their fiery copies (a
  parked rig a level, never a write on a standing one).
- **The buds fill and throw** (round 4, the user: "use the flowers that have below ... make them charge the balls and
  throw them, like the freeze ray charges the ray"; `bogFx.Charge` / `Release` / `Fizzle`): a gold core in an amber
  shell swells on the open bud over the lob's 1.2 s, spinning, two steps, drawing in over its last 0.08 s, streaks of
  sap whirling in; full and not thrown it throbs; `Launch`, the ball flies on `GlobTrail` and lands as `GlobHit`, an
  amber pool, two gold shockwaves, a crater. Every client fills the next bud on the server's own timing
  (`BogCore.Giant`), so the ball is full as the word comes; a ball with no word runs out (`Fizzle`).
- **Cards** (the user: "the head should be bigger, like occupying almost the entire card"): Big Bite's is the head alone
  looking straight out, jaws wide, framed on a thin box across its front (96% of the card's width); nose up from the
  side it did not read. The ultimate's is the Giant Pod roaring. Checked as the card frames them (`preview_bog.sh card`,
  `card_camera.py`).
- **Every mouth throws its own thorn** (2026-12-16, the painted pods: Models.md 111, Animations.md 49 round 4). All of a
  volley's thorns had left one mouth 0.03 s apart. `podFx.shareOut`: the first body is the head's, the one furthest to the pod's
  left its left mouth's, to its right its right one's (no two thorns cross), the Devourer's fourth a twin out of the head's other
  corner; each side mouth turns on its neck to its own body and throws with a small burst of its own (`SIDE_SPIT`),
  `BEATS.SpitGap` after the last. A late thorn flies quicker, so all land within a frame of when the server deals them.
- **Fed, the new mouth is the moment**: it whips up with leaves, a cough of sap and a flash (`stepPops`); the last level's
  snap also sends a ring through the floor. The snap's own burst had never shown on a fed pod: it was timed by the clock of a pod
  coming up from a seed, and the clip had ended first. **A beat of a clip started partway in is read off the clip**
  (`TimePosition`), never off the time since.
- **A withering pod sinks by its folded height** (`BUD_TOP`): by its standing one it was gone 0.25 s before the dirt closed.
- The overgrown glow is 1.4 on white (it was 2.6 on gold): the sap now runs through the whole hood. Films:
  `preview_bog.sh volley volley_slow volley_owner overgrown grow grow_slow`, under the game's own Lighting.
- From the first films: the jaws at 3.2x read as a plum cone beside the knot (5x, hinge at the floor); spray and bars
  born white-hot read as white spikes (pale lime, fewer bars); a held body sinks 3.2 studs into the shut head.

## 83. Kill All The Monsters: the Frog Launcher, a toad that leaps onto a head and hops on through the crowd, a splash of bog water every landing (built 2026-12-09)

`Client/Utils/frogFx` on `FrogCore`'s beats, templates `Assets/effects/frog` (README.md), controller `FrogController`
(the view's answer, sounds' hooks, bodies near a point; sounds `frogSounds`, no flight loop). The server plans every
shot's hops (`FrogCore.Plan`, Architecture.md, WeaponService) and tells every client (`Weapons.Frogged`: each landing's body id, planned
spot and beat); each client draws the toad onto the body as that client draws it, so a landing is drawn on the beat it
is dealt. The shooter's toad leaves on a plan of its own and takes the server's a round trip into its leap. Every
BullEvery-th shot is the giant bullfrog, purple (`LeapFrogBull`, its own colour map).

### The beats

- **Out of the launcher** (`RELEASE` 0.06 s): `Launch` and a copy of the toad starting on the launcher's own toad as
  drawn (`TShot.Lying`, as the shark's), growing to its flying size (`FrogCore.Size`: 5 studs, the bullfrog 10).
- **Each flight** is an arc (`FrogCore.Arc`) onto the body's head as drawn now. Nose on the arc's way, never more than
  `PITCH_MAX` (45) off level (55 read as a rocket); legs kicked out behind, then tucked `TUCK_SHARE` (half: the model's
  whole tuck hung them down like stilts); mouth open as it leaves and before a landing; `Drip`, a short `Streak`.
- **A landing**: the toad squashed flat and sat `SQUAT` on the head (`Squish`); the splash in beats (`SPLAT_STAGES`)
  with one bright square ring at the dealt reach and a stain; what it kills thrown out low; the body under it **slammed
  flat** (a tight blast with a negative lift, `SQUASH_LIFT`, driving its ragdoll into the floor).
- **The plop**: the last hop dives into the floor (`Plop`) and sinks out of sight.
- **The bullfrog's landing** is a slam (`SLAM_STAGES`): its ring with the dark under-ring and echo (its weight), a
  crater (`brokenFloor.Crater`), bricks, survivors tossed (`Bodies.Drive`), kills thrown high.
- **In the launcher** (frogAction's hooks): the next toad climbing out of the dish (`Rise`), each croak two thin square
  rings out of the Muzzle down its LookVector (`Croak`, `CroakBull`; `preview_croak.sh`: they had come out of the toad's
  flank down the Handle's -X).

### What the films said (`Assets/effects/frog/preview/`)

- **On the game's green floor the splash's greens vanished** and a 4-stud toad was a speck beside a zombie: films are on
  a grey floor, and the toad is 5 studs.
- First-frame bars at 2.6 stood up as white blades and read as a sword clash: 1.6. Frame-sprite bubbles hung as hollow
  squares, and still read as wireframe boxes: small pixels. The plop's column was a single blade: slower, smaller.
- First person (the script's camera put at the film's eye: ror's own camera is not `CurrentCamera`): the launch was a
  white slab two studs from the eye and the drip filled the view: within `CLOSE_STUDS` the launch throws its water alone
  at `CLOSE_SCALE`, nothing drips within `CAMERA_CLEAR`.
- **"Each jump has too much effects echoes in the floor"** (the user): a landing laid six things on the floor, four
  times a shot. A landing now lays the bright ring and the stain; only the bullfrog keeps its under-ring and echo; no
  landing or plop throws a ripple (`Ripple` and the ring's `Wash` were taken out of the kit).
  `preview/floor_compare/before.png` and `after.png`.
- The splash's ring has its corners just inside the dealt reach (dealt `GRACE` past).

Open: a match playtest; the Game place's `frog_effects.luau` if its Studio still lacks it.

## 84. Kill All The Monsters: the treasure bodies, a Gold or Gem Zombie running in its light, spilling, digging out and paying a jackpot (built 2026-12-10)

The user: enemies with "gems / coins inside" that pay if killed "before escaping", after Megabonk's golden enemies, "the
most satisfying and juicier it can be". `Client/Utils/treasureFx` (built in code from the house sprites, no place
instance), driven by `EventsController.Treasure`; the loot's flight is `CoinsController.Throw`; films in
`Assets/effects/treasure/preview/` (`preview.sh`, through the real module and `coinFlight`).

- **Its body is a shipped rig recoloured, never a new mesh** (`Assets/models/Enemies/treasure/make_textures.py`): the
  Runner's paint through a gold ramp by brightness, the Stalker's through a blue one (its knit chevrons read as cut
  facets), each with a sprinkle of bright flecks. A ramp's pivot is set by what the paint is mostly: the Runner's dark
  cloth needs a pivot under the middle or the gold comes out brown and cream. Blender's renders wash colour out: judge
  saturation in the place, not `render.py`. Its own Highlight glows in the hue (`TEnemy.Glow`) and outlines it through
  walls in the same colour for its whole life, solid (the party's marker; at the last few's half it was lost on its own
  gold glow).
- **Running**: glints born inside a box riding the body (Volume, swell, hang, flicker), gold flecks shed off it falling,
  and one PointLight (one body at a time, so a light is allowed: section 5), **just a hint** (brightness 0.35 over 13
  studs: at 1.6 it burned a hot pool round its feet, "it should just be a little"; 0.45 was still a little much). At 0.6 studs the glints were nothing from
  30 studs; 0.9.
- **A spill** (each tenth of its health): a small white-hot heart, six bars of light and a twinkle, and a handful of its
  loot thrown away from the taker and pulled into them; another player sees it fly into its taker.
- **The jackpot**: section 51's layers in the loot's ramp (heart, afterglow, rays, pops, glints), a geyser of pixels
  shooting up out of it and cooling as it falls, one fat square ring on the floor, a punch of the view within 80 studs,
  and 36 coins (or one gem a Gem) thrown wide all round, hanging and raining in over a second, the HUD's Gold ticking
  with them, the banner and the boss bar's YOUR LOOT counting the same loot (this player's share of the damage's split,
  UI.md "A treasure body on the boss bar"; a player who never hit it sees `NO HITS, NO LOOT` and no fountain). **A coin fountain thrown mostly up hangs as a blob**: thrown wide
  (side 4.2 times a kill's, up 2.6) it hangs as a ring and reads as a burst.
- **A fat ring is a solid shape**: at full light in the pale gold it burned white on sand; half light, hue to deep.
- **The dig**: its set's Slam looped fast as clawing, the body shaken and sinking a little for 55% of the dig, then
  driven under spinning (`treasureFx.DigFrame`), a crater of stud chunks of its own floor's colour round it
  (`brokenFloor`), puffs of that floor 28% darker thrown over the crater's rim (under it, the chunks hide them, and sand
  on sand is not seen), its outline and glints off once it is 3.2 studs under.

Open: not seen in a match's lighting (Studio's capture drew the HUD only; the banners and the loot were checked there
by probe), and **every moment is silent but the coins' own landing**: the run's jingle, a spill, the jackpot, the dig
and the escape want a sound round, and so do its bar's (arrival, a segment emptied, YOUR LOOT rising, the last seconds'
ticks, JACKPOT! and GOT AWAY).

## 85. Kill All The Monsters: the Cursed Totem, falling into a crater, raising its monsters and breaking (built 2026-12-10)

The user: "it can come up from the sky and land on the floor, make a crater and then it spawns enemies ... the most
satisfying and juicier it can be". `Client/Utils/totemFx` (built in code from the house sprites, no place instance, in
the curse's ramp: the model's crimson (255, 47, 98, the user's pick over violet: violet beside bone was the Lich's),
its pale and deep, what it cools to, and soot), driven by `EventsController.Totem`; films in
`Assets/effects/totem/preview/` (`preview.sh`, through the real module and the Gargoyle kit's local rbxmx).

- **Its fall is warned as a monster's blow**: the enemies' floor warning in their pink-red (the landing hurts), filling
  and heating over 2.4 s; the totem is seen only for its last 0.75 s, out of the sky on a slant from 120 studs,
  accelerating and straightening, on a thick glowing ribbon (a streak only while it travels).
- **Its landing is the Gargoyle statue's slam painted the curse's colour** (`gargoyleFx.Blow` inside
  `gargoyleFx.Painted`: the staged burst, square ring, light, crater and bricks), with its own white-hot heart,
  first-frame bars, deep unlit pixels and soot, the totem driven 0.9 studs into its crater and springing back, a punch
  of the view and a shake. `gargoyleFx`'s delayed beats now keep the paint they were thrown with (they went off amber),
  and `Blow` takes a light colour.
- **Standing**: dark wisps and flickering motes round it, one PointLight (one totem at a time) brightening toward each
  raise; its glow holds a steady crimson and rises smoothly toward pale as a raise nears (round 2: a beat read as
  blinking runes, so it never beats), and it draws its breath (pixels pulled into its top) over the last 0.8 s.
- **A raise**: a pulse at its top and a square ring across the floor, a bolt thrown on an arc at each spot, and each
  body comes up in a burst (a small square ring, a column of pixels, soot), glowing and outlined in the curse on its own
  Highlight.
- **Hit**: jolted away from the camera, its glow heated a little toward white and cooling (a white blink a bullet
  strobed under a gun's stream), chips of it (`enemyImpacts`, its data's colours);
  at each quarter of its health a crack (a burst and four chunks of it thrown off).
- **Broken**: section 51's layers in the curse's ramp (heart, afterglow, bars, rays, a body of big pixels, deep pixels,
  a column shooting up, pops, glints, soot), the statue's slam bigger at its foot, sixteen chunks of it thrown out, its
  monsters crumbling nearest first, each letting a puff of the curse out.
- **Sunk**: shaken and driven under over 1.6 s, its floor broken round it, puffs of its floor over the rim.

**Round 2 (2026-12-10), the user: "it should be bigger and should have better vfx, like having a magic circle in the
bottom ... right now it just exists. The blinking of the runes is still too much."**

- **Bigger**: 18 studs tall (its data's `CollisionSize`, 12 before); `EventsController.Totem` grows whatever model it
  has to that height, and the kit's heights, crater, chunks and light grew with it, its landing's warning (11 studs) and
  its raises (7 to 13 studs out) on the server.
- **It stands in a magic circle**: the Eye Book's seal (the Lich's, nothing uploaded) 30 studs across on the floor,
  crimson above 1 so it glows, a smaller one inside turning the other way, over a soft pool of its light (the circle's
  lines are seen edge on from a player's height; the pool reads from there). It opens after the slam too big and
  white-hot and settles, turns faster and brightens (never blinks) toward a raise, swells at one, flares out as it
  breaks and fades as it sinks. Runes (the Eye Book's) lift off its rim, more before a raise and a burst at each raise
  and at the break. Its monsters come up inside it.
- **The runes on it hold steady** (above), and a hit warms them instead of flashing them white.

Its model (Models.md 76) is filmed from its local file (`preview.sh` mounts it when built). Open: not seen in a match's
lighting (Studio's capture draws nothing on this machine; a playtest probe checked the server side). Its sounds are
shipped (`Assets/sounds/Review/Totem`, Sounds.md "The Cursed Totem").

## 86. Kill All The Monsters: a light is a soft glow, never a full disc (2026-12-10)

The user: "most of the lights in the game have a lot of brightness and tiny range so it looks like the circle of light
is full instead of being smooth". A Roblox PointLight is at **full strength out to 0.71 of its Range** and fades only
over the rest (ror's `lights.wgsl`, measured in the engine), so a Brightness over about 1 clamps that whole plateau into
a flat disc, and a small Range makes its fade a hard rim. The look comes only from the light falling off with the angle
to the floor, which a low Brightness leaves visible. Films: `Assets/effects/lights/preview/before` and `after`
(`pools.luau`: lights side by side on sand, grass and stone in the Game place's Lighting).

- **A glow that stays** (held, worn, running, standing, an aura, a charge): at most **0.35** at its peak, pulse and
  flare included (the treasure body's 0.35 over 13 studs is the measure).
- **A flash** (gone within a second): `0.28 x sqrt(old)`, never over **0.8** (a T-Rex's biggest slam). That keeps their
  order: 3 -> 0.48, 4 -> 0.56, 5 -> 0.63, 8 -> 0.79. A shared flash taking a strength (`lichFx.Flash`,
  `gargoyleFx.Flash`, ...) keeps its callers' strengths: only its base changed.
- **Range at least 12**, and one under 24 grown by up to 1.5x, so the fade is wide. Where a light was kept small "or it
  dyed the crowd", Brightness was the dye: the wider ranges hold the dye down because they are four to eight times
  dimmer.
- **The lobby's results-elevator beacons** (0.7; at 6 they washed the shaft's walls flat red, at 0.35 they tinted
  nothing in the dark shaft): the elevator was removed on 2026-12-20 for the recovery bay (Maps.md section 20).
- **Every new kit's lights are checked against this section before it is called done**, above all a light driven by a
  glow value (its peak with every pulse, flash and climb added in, never its resting value). The Crystal Siege, built
  after this section, ran its gem's light at `0.6 + 1.6 x glow` over 25 to 50 studs: 1 falling, 2.7 full, 6.2 on a
  bite. The user: "a lot of brightness in its pointlights that I cannot see anything, the models lose all their
  details". A light on a painted model washes its own paint flat before it tints the floor. The events built the same
  day broke it too and were brought under it (2026-12-12), each keeping its order: the Hot Potato's belt (`2.4 x beep
  + 1.6 x heat`, up to 5.6 -> `0.15 x beep + 0.1 x heat`, range 14 -> 21) and spark (1.2 x crackle -> 0.13, range 6 ->
  12); the Crusher's sole heat 4, button 3 and thrust 2.2 -> 0.23, 0.23, 0.22 (each peaking at 0.35, the button's
  range 14 -> 17.5 x its scale); the Gem Drill's beacon 1.4 -> 0.35 (range 16 -> 17.5 x its scale); the Boulder Run's
  boulder 3 -> 0.35 (5 -> 6.5 radii) and its mark 2.2 -> 0.28 (peaking at 0.35 at heat 1.25, range 11 -> 16).
  Every chest's own light (`huntPieces`: the hunt's, the siege's, those for sale and a boss's) was missed that day
  and brought under it after: buried 0.6 -> 0.14, risen 1.1 -> 0.25 (a knock's pulse at its strongest, x1.4, peaked
  at 1.54, now 0.35), its opening flash 3.2 -> 0.5, its ranges (22 to 36) kept; it had laid a flat gold disc on the
  floor before the chest (`Assets/effects/chest/preview/light_before` and `light_after`); a chest for sale's stream
  of light (`chestBeam`) adds to it in the same place, so it came down to 0.1 at rest and a 0.3 flash (0.8 -> 0.3:
  the chest's 0.5 pop lands on the same frame).
- **The sweep of every light in the code (2026-12-12)**, each peak worked out with its pulses, flares, stages and
  callers' strengths, each kit keeping its order. A thing lit over a second, flying included, counts as one that
  stays. Brought under: the totem's charge 0.45 -> 0.35; the relic drop (rest 0.7 -> 0.35, flash 2.6 -> 0.45, range 9
  -> 13.5); the Laser Cannon's muzzle and impact (0.3 and 0.45 at a flicker of 1.35 -> 0.17 and 0.26, muzzle range 12
  -> 18); the potato's spark 0.13 -> 0.12 (its crackle reaches 2.9 at the noise's top); the flask's puddle (1.2 at a
  1.35 breath -> 0.25, range 1.4 -> 2.4 radii, at least 12); the fireball held and flying (0.35 and 0.42 at a 1.35
  flicker -> 0.25 each); the Lich's aura 0.3 -> 0.28; the bolt stack's fuse (0.08 to 0.3 plus a 0.15 beat -> 0.06,
  0.23, 0.12; its blow 3 -> 3.5 radii); the Lich Crown (0.25 x 1.25 plus 0.32 a flare up to 1.33 -> 0.12 and 0.15);
  the eye book's charge (0.06 to 0.3 at a 1.4 throb -> 0.05 to 0.25, range 8-14 -> 12-18) and idle (0.15 -> 0.125);
  the Freeze Ray's charge range (7.2 at its start -> 12); the flare in flight 0.43 -> 0.35; the dice (die 0.31, lucky
  doubled, a charge 0.52 to 0.83 -> 0.13 and 0.22; blows 0.5, a jackpot doubled -> 0.4, at least 12 studs); the
  champions' auras (Kills 0.25 + 0.45, Wave 0.3 + 0.35, Both 0.18 + 0.17 + 0.43 -> 0.125 + 0.225, 0.16 + 0.19, 0.1 +
  0.1 + 0.25); the Boulder held (0.3 x up to 1.94 a stage plus a beat of 1 -> 0.1 and 0.15) and flying (0.43 x 1.94
  -> 0.18; both ranges at least 12); the guitar (MOST 0.35 plus fire 0.13 at a 1.35 flicker -> 0.22 and 0.096, its
  share 0.1 -> 0.063); the Doom Ray (charge and ray 0.52, fired 0.8 -> 0.23 and 0.35, its wall hit 0.5 at 1.25 ->
  0.28, its first range 8 -> 12); the Giant Pod's sap ball (0.45 -> 0.35, range from 9.6 -> 12); the statue's heat
  (0.14 a glow, 0.56 on a roar -> 0.0875); the Orbital beam (0.56, 0.8 landing -> 0.245, 0.35); the Crusher's thrust
  0.22 -> 0.218. Capped at 0.8: the T-Rex's flashes (a stomp, shield up and break at x1.5 reached 1.2) and the
  harpoon's slam (0.43 + 15% a body, Pierce uncapped). Gun lights at least 12 studs (the UZI's were 8.3).
- Lights left alone, as the user asked: Pirate Cove's torches (1 over 8 to 25), the lobby's signs and planters, and the SHOP theatre's light (`showRoom` reads its brightness from the place's model).


## 87. Kill All The Monsters: the meteor shower, meteors on fire and smoke, a crater of their rock and crystals that burst (built 2026-12-10)

The user: "Build the crystal rain. The meteorites falling should be something like this:
https://www.youtube.com/watch?v=MPoLAouE7ko from 0:31 to 0:41. But in our style ... Make sure its the most satisfying
and juicier it can be." The reference (a Roblox showcase's "Meteor Strike / Crystal Crater"): a fireball on a shallow
slant trailing fire and puffs of black smoke, a glowing disc on the floor where it will hit, a flat grey shock ring out
along the floor, an orange fireball, white chunks flung, a smoke column, then a ring of dark tilted slabs with orange
embers in it and a cluster of purple, pink and cyan crystals growing out of the middle. `Client/Utils/meteorFx` (built
in code from the house sprites, no place instance, in a fire ramp and a crystal ramp) and `meteorPieces` (the meteor and
the crystal, the uploaded models of Models.md 79 and 78), driven by `EventsController.Meteor`; films in
`Assets/effects/meteor/preview/` (`preview.sh`: `shower`, `land`, `land_slow`, `crystal`, `hum`, `mine`, `burst`,
`burst_slow`, through the real modules and the Gargoyle kit's local rbxmx).

- **Its warning is the enemies'**: their pink-red floor warning (it hurts), filling and heating over 1.8 s. The
  reference's glowing disc is the meteor's own light (0.35 over 40 studs, VFX.md 86) washing the floor as it comes.
- **Its fall**: seen for its last 1.25 s down a straight path at about 38 degrees out of the shower's side of the sky,
  steady (a meteor does not ease), tumbling: the model of Models.md 79, a heart alight in plates of dark rock that
  stand out from it on a beat that quickens (2 to 12 a second) and wider as it comes, a pixel of the map at a time, its
  heart and seams glowing up with them (`meteorPieces.PlaceRock`). A plain one is fire; one that carries a crystal is
  its crystal's colourway (picked from the meteor's id, as the crystal is) with the crystal's prisms in its breaks, and
  its sparks and light are that colour. Its carrier sheds
  fire puffs (a burning tail), sparks, a thick glowing ribbon gone in 0.24 s (VFX.md 69), and **black smoke that hangs
  in the sky along its path**, swelling and fading over 2.6 s: the streak still there after it lands, as in the
  reference.
- **Its landing**: the Gargoyle statue's slam painted in fire (staged burst, square ring, light, bricks; `gargoyleFx.Blow`
  now takes a crater of 0 for none), a white-hot heart, first-frame bars, a fireball of puffs burning pale to dark,
  rays, deep unlit pixels, a ring of dust out along the floor and puffs of it rolling out low, a column of black smoke,
  embers, **its own plates thrown out along their lines** (`meteorPieces.BreakRock` through `meteorFx.ThrowPlate`:
  tumbling, two low bounces, a quarter second lying, then sinking; lying a second, a crystal meteor's glowing pink
  plates read as its crystal's loot), a little stud grit and a few hot Neon chunks, and **a crater of its own dark rock**
  (`brokenFloor`, 0.8 of its warning's radius, small slabs) on a soft scorch. The floor's own crater under the slam was
  dropped: its big floor-coloured slabs buried the crystal in the first film.
- **The crystal** (the model of Models.md 78, since 2026-12-10): a rock with eight cut prisms in one of four layouts and
  three colourways; it shoots up out of the crater a prism at a time on a back-out ease, the rock first, each prism
  stretched a third taller as it rises and squashed as it lands (its volume kept), flashing and throwing a glint as it
  breaks the rock's face, then a small ring. A shine (pale bars on a see-through shell, Models.md 78) climbs its facets a pixel at a time.
- **Its hum, while it stands** (remade 2026-12-11: the user, once the new model went in: the glint "doesn't really go
  with it, it's floating"; one glint born at the tallest tip and drifting up hung in the air over the cluster): every
  piece of it is ON the crystal (section 30: an effect on something is born on it and locked to it).
  `meteorPieces`' `stepHum`, drawn by `meteorFx`:
  - **Twinkles on its faces**: a pixel white-hot and biggest on its first frame, shrinking into its prism's colour where
    it was born, on the face of a standing prism turned to the camera (a quarter to nine tenths up it, the prism's
    width tapering to the tip), drawn over the face (`ZOffset` 1). One every 0.3 s at its fuse's start, 0.07 s at its
    end. Each colour has its own copy of the emitter: an emitter's `Color` repaints the particles it already threw.
  - **A breath on each beat of its shine** (the beat the tick sounds on): a soft light swelling behind the cluster as
    its glow peaks, and two twinkles. Stops with the ticks over its last 2 s.
  - **Light drawn into it**: pixels born on a ball round the cluster (9.5 x 7 x 9.5, its top under the tallest tip),
    flying into its heart and locked to it (it shakes and sinks with them), 7 a second at its fuse's start to 30 at its
    end, 75 a second at 19 studs a second over its last 2 s: its breath before the burst. Solid pixels (`LightEmission`
    0.5), deep as they are born, pale as they arrive. A ball 15 across left them hanging in the sky over it, and
    additive ones burned white there. Rates follow the graphics setting (`fxBudget.Scale`).
  Filmed through its whole fuse in `preview/hum`.
- **Mining**: a blow jolts it along the blow, flashes one prism (never the same twice running; the rest a third as
  bright) and rocks it back on a stiff spring, and throws a spark, glints and one chip (unlit, the crystal's colours:
  glowing chips burned white and a chip a blow at 8 blows a second was a soup, in the first film), at most every
  0.12 s; a step **throws its prisms off** from its edge in, each flashing, tumbling up and away under gravity and
  shrinking to glints over 0.6 s, with a burst and six chips of its colour where it stood; mined out, every prism left
  is thrown half as hard again, the cluster flies apart (heart, light, bars, rays, pops in its three colours, glints, a
  faint ring) and its rock sinks.
- **Its fuse**: its glow (the appearances' `EmissiveStrength`, 0.9 to 2.4, the rock's 1 to 2.2) beats 0.5 to 7 a
  second, faster on the fuse squared, the shine climbing up to three times as fast, the light 0.12 to 0.35; over the
  last 2 s it flashes at 11 a second and shakes harder, its burst
  warned on the floor 15 studs out (the hitbox). **The burst** is the warning's white flash and a cloud of its light
  (soft puffs pale through pink to deep), heart, bars, rays, deep pixels, pops, glints and twenty chips flung far. A
  flat ring out to its reach painted half the floor purple in the first film: its reach is the warning's flash. No
  smoke: it is light, not fire.
- **Fizzle** (a boss came): its crystals sink with a few glints and dust, its meteors still falling burn up where they
  are.

Open: not seen in a match's lighting or played (filmed offline only), and **silent**: its cues are named
(Architecture.md, "The meteor shower") and want a sound round. The meteor's model went in on 2026-12-10 (Models.md 79),
filmed in `preview/land`, `land_slow` and `shower`, and checked in a playtest's client (templates found, plates opened and
thrown); a whole shower not yet played with it.

## 88. Kill All The Monsters: the upgrade pod, dropped from orbit on fire, landing in a crater and opening on the cards (built 2026-12-11)

The user: "Make the pod upgrades to replace the upgrade cards ... It should look like this one:
https://www.youtube.com/watch?v=MPoLAouE7ko from 0:06 to 0:18 adapted to what we want and in our style. The model is
not done right now so make one with parts. Make sure its the most satisfying and juicier it can be. You can look the
vfx of the crystal rain for this one because its first part its like a meteor." The reference ("Drop Pod From Orbit"):
a square pod nose-first behind a burning heat shield, shock rings in the air round it, a long trail of fire turning to
black smoke, the floor glowing before it hits, a dirt blast, a ring along the floor, a spray of blocks and a crater whose
rim tips outward; then steam, its panels lighting cyan one by one, side ramps folding down and its front opening on the
loot. `Client/Utils/upgradePodShow` draws it (driven by `UpgradePickController`), `upgradePodPieces` is the pod of
Parts, `upgradePodFx` its own effects; its fall and landing are the meteor's (section 87, `meteorFx`). Films in
`Assets/effects/upgradepod/preview/` (`preview.sh`: `full`, `land`, `land_slow`, `open`, `pick`, `die`, through the real
modules, the cards drawn by rur: set `ROR_RUR`).

- **The new pod model** (Models.md 81, `ReplicatedStorage.Models.Events.UpgradePod`: 25 MeshParts, 7 bones, pixelated
  colour and emissive maps; plain Parts fallback when absent): `Body` with four tapered corner fins carrying four levels
  of cyan arrows (`Strip1`-`4`), four doors hinged on their inner bottom edge folding out 98.847 degrees into flush
  treaded hazard-striped ramps (`Door1`-`4`, `Window1`-`4`), glowing rarity bays (`Bay1`-`4`), plinth heat vents
  (`Vent1`-`4`), an underside heat shield (`Shield`, hidden on landing) and thrust nozzle (`Nozzle`, blazing on
  lift-off), and a `Beacon` + `Lamp` that springs up 0.85 studs when power comes on. The reroll's bay holds the Dice
  Cup's own die (`Die1`, squared and grown to 2.3 studs). Every piece rides one anchored `Heart` on a Weld; doors,
  beacon and bay items move on Motor6D `Transform`.
- **Its zone**: a gold flat warning (the players' look: it is a gift, not a blow) filling over its 2.6 s.
- **Its fall**: seen for its last 2.4 s down 340 studs at 48 degrees from behind its reroll face, shield first, turning
  0.6 of a turn square to its yaw, steady; the meteor's carrier (fire, black smoke left hanging, sparks, ribbon) at its
  shield, its own blaze of orange puffs round the shield (pale only at their birth: white puffs stacked additively
  burned the whole shield white in the first film) and a faint fire-coloured square shock ring across its path every
  0.15 s (the first take's big white frames read as signs).
- **Its landing**: `meteorFx.Land` at 11 studs (the statue's slam in fire, fireball, rays, dust ring, smoke column,
  thrown rock and a crater of dark slabs standing 14 s), a steam burst out of its vents, a 2.4 shake and a 5 degree lens
  punch near; it drives 1.6 studs in and springs back, rocking. Its shield goes under the floor.
- **Down**: hot (shield and vents orange, never past a touch of pale: brighter Neon blooms white), embers and steam
  while hot, cooling over its 15 hot seconds to a hiss of steam; its strips light a level every 0.17 s with sparks at
  each pillar and a rising tick, then a cyan flash at the beacon, bars and a cyan floor ring (kept to 19 studs: 32
  painted a blue square over the floor); the doors slam down 0.1 s apart with dust and grit; each card sweeps up out of
  its bay on a spring face down, turning over onto its face, with glints in its rarity.
- **A pick**: the card itself flies into its taker on an arc, shrinking and turning, a streak in its rarity behind it
  (kept thin and its own colour: a white head burned a swoosh across the screen near the camera), and the level-up on
  the body (section 39); a teammate's pick is an orb. The next hand's cards sink and come up again; a redeal spins them
  three turns like reels (the new card swapped in behind its back on the last) and tumbles the die; cooled, the hot cards flash and drop a rarity. Shut, it lifts off on the
  meteor's fire with steam and a dust ring, leaving its smoke.
- **Sounds**: the shower's, the hunt's chest and the spitter's hiss for now (`MeteorWarn`, `MeteorFall`, `MeteorLand`,
  `CrystalTick`, `CrystalGrow`, `HuntChestOpen`, `SpitterHiss`) with the cards' own UI cues; its own set is a sound
  round still to do.
- **Its cards face their player** (2026-12-11, the user: "The cards of the upgrades pod should tilt a little to where
  the player is, so if the player is in the center card he should be able to also see the other ones at the sides"):
  each card out turns on a spring (1.4 Hz, damping 0.55) toward this player's root, at most 58 degrees (side cards sat
  edge-on at 90), less as the player goes round behind it (none past 170 off its face), sliding 0.9 studs toward them
  and 1 out as it turns, clear of the corner fins (the card's drawn edge stays 1.5 studs off them). Its prompt up, it
  pops 0.75 studs toward them on a springier spring. Filmed in `preview/tilt` (the player walking round its front).
- **Hot is the pod's, not a label's** (same day: "the 'hot' should be represented with more than just a ui label on top
  of the pod"): while hot, the house fire out of its four roof vents with soot over it, its hull's seams glowing, an
  orange glow on the floor (0.32, flickering 11 times a second); each card wears a HOT +1 tag (the rendered `Hot`
  flame), a fuse along its foot burning down with the heat, its glow in the heat's orange flickering, and embers and
  small fire pixels off its top edge. Its last 3 seconds each tick (`PodCharge`, rising) and flare the vents, the
  cards' tag and fuse and the marker's HOT tag punching white. Cooling, the vents snuff in soot and each card is doused
  0.09 s after the last (a wave, section 68): its rarity drops on a flash, steam and ash off it, a falling tick, and it
  dips, droops and shudders. Filmed in `preview/hot` (its last 3.6 hot seconds and the douse) and `preview/open`.
- **Round 2** (the user: "the fire only looks like the smoke changed of color, look if other weapons do fire
  differently, like the electric guitar or the fireball. Also the fire is in the corners, just the place where the
  cards tilt ... you could also use emissivemaps for the 'hot' effect just like we do for the weapons?"):
  - **Fire is the house fire, never a coloured puff**: the Fireball's and the Guitar's (`make_fireball_effects_rbxmx.py`
    `flames`): opaque BLOCK pixels sized with an envelope, white-hot to deep red while still solid, half light
    (`SHAPE_EMISSION` 0.5), an unlit burnt brown twin on the same flight (142), and warm grey soot over it
    (`upgradePodFx.fireOf`, `sootOf`). Puffs tinted fire read as smoke that changed colour.
  - **The `puff` sprite is a 2x2 sheet of four puffs**: an emitter that does not set `FlipbookLayout = Grid2x2` (and a
    random start) draws all four on every particle, a clump of balls. `upgradePodFx`'s `newEmitter` sets it on every
    puff (every code-built kit since 2026-12-14, through `houseFire.Sheet`: section 101).
  - **Nothing burns where the cards turn**: the fire is out of its roof vents (pod.py's scoops, 10.7 up, 2.9 out over
    each door), over the cards' tops (9.5), never at the corners they swing toward.
  - **The hull heats through its glow map, as a gun's barrel does** (`gunSpin`): pod.py's `HULL_HEAT` paints the
    Body's glow only (its colour map unchanged), the seams of its navy frame (each face's outline, two pixels: a whole
    face alight washed the navy out pale, one pixel was lost at play distance) from the floor up, full to 2 studs and
    gone by 8.5 in four steps with a ragged top, and the roof vents' mouths; `upgradePodPieces.Heat` drives the Body's
    `EmissiveStrength` (3.5 at full heat) and `EmissiveTint` (`HullHeat`, redder than the shield's: the engine
    multiplies by the navy, which heats salmon to orange as blued steel does on the guns).
- **Its upgrades in the trader's vases** (2026-12-23, the user: "I need to be zoomed in a lot to read what the card says"; filmed in ror, approved, played in
  Studio with its real key the same day): the three cards are the stall's own vase models (`Client/Utils/upgradeVase`, 1.35 of the stall's size) and what
  one does is in the stall's tip (`nearTip`) with a TAKE plate, so it reads at any zoom. The film: `preview.sh show`, then `show.py`, which lays the
  tips the log says were up and the bank's sounds over it (`preview/show.mp4`). The cards' code is frozen in `Assets/effects/upgradepod/before/`.
  - **They come out dark, then light up one after another, the rarest last** (0.11 s apart): what is in each is a silhouette in smoked glass until its
    lamps, jewel and name come on in its rarity. The white heart and the ring are Legendary's and Mythic's alone: on a Common they burned the vase out.
  - **A press is answered on the vase** (it crouches, shakes, its upgrade winds up), and a pick **opens it as the stall's opens** (`Client/Utils/vaseOpen`,
    the stall's own module and its sounds, at 1.35 of its size and carried by `vaseOpen.Move`). The vase taken from stays out: the next hand's upgrade grows
    in the open jar and its rarity lights as the cap shuts on it. The last one does not stand open as the stall's sold out does (the user: "it looks strange"): its
    cap is back in 0.32 s (`ShutsEmpty`) and it sinks as the others of its hand did, the door shutting while the upgrade still hangs. A first take burst the glass instead
    (`Assets/effects/upgradepod/burst/`): the user pointed at the shop's. **One thing opens one way wherever it stands**: look at how it is done where it
    already is before drawing it a way of its own.
  - **A redeal is a reel**: another upgrade each half turn in gold glass, stopping with a squash.
  - **What is in a vase sways 34 degrees about its front, never a whole turn**: a shield or a tag edge-on is a line. Its bay behind it is 0.45 of its
    rarity's colour: as bright as the glass, it swallowed the vase. The vase leans back 15 degrees, so its lid hides less from a camera above.
  - **Its name is drawn on top** (its own light stands in it, the pod's fins cut it) and is gone when the way to it from the camera passes the pod's
    middle within 3.4 studs (by the face's own direction it was gone from vases in plain view). Studio's `screen_capture` draws no BillboardGui at all.
  - **A light standing on a thing starts as a point inside it** (the user: the shine on the lid "looks cutted on the bottom"): begun wider than the jewel
    it stood on it cut off flat. And **a Beam scrolls its texture unless `TextureSpeed` is 0**: the round soft sprite ran up it as a blob, chopped at both
    ends. Soft sides and even along is the chests' `halo.png` (98); the rays' own sprite fades along a beam and leaves its sides hard.
  - **Its sounds** (2026-12-23): each move of a vase has its own, `Events/PodVase*` (Sounds.md, "The upgrade pod's vases"). `preview.luau` logs each move (`BEAT`), so a film says when each is due.
  - A film's camera inside the dome: one 28 studs out sat in its wall, and the sweep's squares filled the frame.

## 89. Kill All The Monsters: the scalable energy dome, pixel-snapped UV scroll, impact ripples and burst (built 2026-12-11)

The upgrade pod's protective shelter (`UpgradesCore.POD_DOME_RADIUS` = 28, in the pod's telegraph gold
`Color3.fromRGB(255, 190, 60)`, raised at `POD_DOME_SECONDS` = 1.35 as its power comes on) and a reusable dome kit for
future chests, events and abilities: `GlobalClient/Utils/domeFx` backed by `GlobalShared/Utils/domes` and the uploaded
meshes and pictures at `ReplicatedStorage.Models.Events.Dome` (`Assets/effects/dome/`: `seamless/seamless.py`, `dome.py`,
`upload_dome.py`, `tools/uimatt/strip.py` on the upload, `seamless/packs.py`, `build_dome.luau`, `put_dome.py`, in that order). Filmed in `Assets/effects/upgradepod/preview/` (`preview.sh`: `dome`, `open`, `full`, through the real
modules and local `.rbxmx` models).

- **A pattern round a ball is painted on the ball's own UVs, never laid as a `Texture`** (2026-12-24, the user: "make the
  dome textures actually connect", with a frame of RIVALS' dome). A `Texture` on a MeshPart ignores its UVs: each facet
  takes the tile from the box side it faces, so the honeycomb began again wherever two sides met, and no tile cures it.
  A `SurfaceAppearance` (`AlphaMode` Transparency, Pixelated) is drawn by the UVs. `Assets/effects/dome/seamless/`:
  - **The shell is a box folded round the ball** (top and four half sides, split at equal angles; 216 triangles a side,
    both ways): one pixel grid, near one size everywhere, each pixel on a fold with one neighbour over it. The sides
    lie round the top in the picture; only the four upright folds are cut, with the neighbour's own pixels past the cut.
  - **The cells are a ball's own honeycomb** (a geodesic's points; twelve pentagons in all, turned off the axes so none
    crowns it), **each wall walked pixel by pixel from corner to corner over the folds**, asserted whole, two pixels
    wide. Any other pattern goes through the same grid: colour a pixel by its place on the ball.
  - **Three pictures on one mesh**, `Honey14`, `Honey28` and `Honey56` by the radius each is painted for (the tutorial's
    pod, the upgrade pod, the siege); `domeFx.NewShell(radius)` wears the nearest by ratio, so cells stay 3 to 6 studs
    and pixels 8 a stud (the siege's 5.5: a 1024 picture's most).
  - **It moves by turning** (`TURN_SPEED`, one CFrame a frame): nothing can scroll a SurfaceAppearance, and a ball turned
    has no edge. The glass is in the same picture's alpha, so the shell and six tiles became one draw.
  - **The glass is judged in the game, in the sun, beside the old one**: at alpha 42 of 255 it stood as a solid orange
    bowl and no offline render said so; 16 now.
  - Fresh texture packs (`seamless/packs.py`, made see-through as the appearance is) are refused by Studio for the first
    minutes ("No asset content representation"): wait, then look.
- **A SurfaceAppearance streams in only once it is drawn, and only as sharp as it is drawn** (the user, 2026-12-25: "the dome
  doesn't seem to load its texture before being used"). `PreloadAsync` skips it, and a hair of it parked under the world
  gets its smallest copy. `GlobalClient/Utils/ghostPictures` draws a copy before the lens at 0.995 see-through for the
  seconds before it is wanted: `domeFx.Ready(radius, seconds)`, `bossShield.Ready(kind, seconds)`. Whatever puts up
  something big and textured in code calls its like.
- **The scanline** `Sweep` (a 16x96 bar with a dithered dot trail) runs down the ball from its crown to the floor, stepped a
  whole pixel of its arc at a time and faster on rise and warning (2026-12-26). Laid as flat tiles on the shell's four side faces
  it only ever showed from the middle down: those sides end 0.57 of the way up, and **a `Texture` on a MeshPart starts at the
  part's MIDDLE, not its top**. It is four copies of the `Rim` mesh now, each keeping its own rows of the tile and sized to the
  ball where it stands (`SWEEP_RINGS`). The tutorial's scan still wears the flat ones (`NewShell`, `SweepFade`).
- **The glowing ring on the floor is two, one each side of the shell's foot** (`RIM_OUT`, `RIM_IN`; the user, 2026-12-26: "the dome
  texture is seen in that bottom part"). With one outside, whoever stood in the dome saw the honeycomb end in front of the light.
- **The bosses' shields have patterns of their own** (2026-12-25, the user's picks), so the honeycomb stays the word for a
  dome that keeps players safe: the T-Rex's a rib cage (`Ribs`), the Spider Queen's a web (`Web`), the Red Queen's a web
  whose threads end in blades (`Blades`). `Client/Utils/bossShield` (`Ready`, `New`, `Step`, `Drop`), placed by
  `BossController.stepShield`; the pieces are `ReplicatedStorage.Models.BossShields` (`Assets/effects/dome/bosses/`:
  `shields.py` paints them on the same unbroken grid round a whole ball, `ship.py`'s head has the order to ship one).
  - **A pattern is looked through, so it is one thing known at a glance, in few bold lines of one flat colour with a faint
    step beside them.** Hair cracks, dew, pale cores and dark lips were "too detailed, like the pixels too sharp"; random
    shapes (cracked ground, a torn nest) were refused; what passed is woven of lines that repeat.
  - **The far side of the ball is a part of its own at 0.3** (the web's at 1, as it was picked): both sides alike piled
    into a tangle.
  - **Never in the boss's own colour**: red webbing over the Red Queen lost her twice; hers is coral.
  - **A dive takes it down with the body**: the body is moved far under the floor in one frame as its sink ends, and the
    shield tied to it snapped away and popped up elsewhere (the user, 2026-12-25). It sinks, shrinks and fades over the
    dive's last 0.5 s, waits where it went in, and comes up as the floor breaks (`BossController`, `ShieldUnder`).
  - Judged on the boss in his own light (`film.sh`, `trex.sh KIND=`), never on the bare ball: the T-Rex's green was
    washed out by a noon sky.
- **Juicy beats and sounds** (using the bosses' shared dome effects in `trexFx` and cues in `Sounds.Bosses.TRex`,
  preloaded in `LoadingScreen.client.luau` and GPU-warmed via `domeFx.Warm()` so the tiles never pop in late):
  - **Rise**: springs up from the floor (`backOut` overshoot + vertical stretch) with a bright flash, `trexFx.ShieldUp`
    tinted to the dome's colour and scaled to its radius, an expanding circular `Rim` shockwave along the floor, a
    single-call Cylinder-surface perimeter spark burst, and `Bosses.TRex/ShieldUp` (skipped on late join via
    `IsQuietStart`).
  - **Impact ripples**: shots (`WeaponController`) and abilities (`AbilityController`) colliding with the inner wall
    call `domeFx.StrikePart` / `StrikeDome`, spawning `trexFx.ShieldHit` facing inward plus a pooled pixelated
    hexagonal `Ripple` texture tangent to the hit point (expanding and fading), inward sparks, a brief shield shimmer,
    and `Bosses.TRex/ShieldHit` (0.15 s gap).
  - **Warning blink**: `domeFx.SetWarning` blinks faster over the last 3 seconds (0.3 s -> 0.2 s -> 0.1 s cadence) and
    speeds up the climbing scanline.
  - **Burst**: `domeFx.Burst` unregisters from `domes` at once so combat resumes, fires `trexFx.ShieldBreak` (shatter
    rays, pixels, flecks, flying neon shard bricks, flash light and subtle screen flash, all tinted to the dome's
    colour), expands the dome outward to 1.36x while flashing and dissolving, throws an expanding circular floor
    shockwave and outward perimeter sparks to match the server's shove (`Pod.BurstDome`), and plays
    `Bosses.TRex/ShieldBreak`.

## 90. Kill All The Monsters: the Gem Drill, dropped from orbit, braced, digging, bitten and spouting gems (built 2026-12-11)

The user: "I Like the gem drill, build it with prototype models, I will make them later. Make sure its the most
satisfying and juicier it can be." `Client/Utils/gemDrillShow` draws it (driven by `EventsController.Drill`),
`gemDrillPieces` is the drill (the uploaded model since the same day, Models.md 84), `gemDrillFx` its own effects; its zone, fall, landing, crater and lift-off are the
pod's and the meteor's (sections 87, 88). Films in `Assets/effects/gemdrill/preview/` (`preview.sh`: `full` behind the
player, `land`, `dig`, `jackpot`, `wreck` close; the panel's rur renders in `preview/panel/`).

- **The drill**: the model (Models.md 84), a copy of `ReplicatedStorage.Models.Events.GemDrill` on one anchored
  heart, its legs, head, string and flywheels on Motor6D `Transform`; a collider over its skid and housing keeps
  players out (its legs stay walkable); shots pass it. The prototype of Parts it replaced (a derrick with a pulley, a
  swivel collar sliding down a square string, vein lamps on its front) is gone.
- **What the model gave the show** (2026-12-11, the user: "Upload the new gem drill model ... remove the prototype
  ... Make sure its the most satisfying and juicier it can be"; `Assets/models/Events/GemDrill/film.py` was the ask):
  its legs let go corner to opposite corner (1, 3, 2, 4: braced evenly as each stomps), driven in 0.035 of their swing
  (the legs are 4.7 studs to the ankle: the Parts' 0.06 put a foot 0.7 into the floor); **the head rides down its
  columns as deep as it has dug** (4 studs at the last vein: read from across the map over the crowd), kicked 0.06 of
  its ride back up by a vein (a spring, 9 a second, 22 rad) and shuddered 0.025 on each chug; **the bit's flutes
  glow**: white hot from its fall, cooling at 0.7 a second, heating toward 0.6 of full as it grinds and full while
  jammed (1.4 a second), flashed full by a vein (strength 9 x heat squared, so a low heat stays dim); **the next
  vein's cells fill on all four tanks** as it digs toward it (the glass clearing toward the gems' light, up to 0.45,
  breathing a quarter at 7 rad a second), lit at 0.8 with a flash to 3.2 as it is struck, glints out of every tank's
  cell; a bite's white flash is the yellow paint's half glow at 3 (`Body`, `Head`, the legs); the beacon is the lamp's
  glass tinted by its state with its light; **leaving, its head winds back up its columns** (from 0.35 of its hold, a
  smoothstep to the top as the legs fold); **broken, a husk is left**: its legs, head, string, flywheels and beacon
  thrown as loose copies, the body charred (its appearance's `Color` 92, 84, 84), knocked over 0.2 rad on a spring
  about a random level axis, smoking 2.4 s, then sinking 15 studs into its crater over 1.4 s, the smoke dying with it.
  Every glow is a loose MeshPart's `SurfaceAppearance` (a write rebuilds nothing), stepped and written on a change.
  Filmed again in `preview/` (`land`, `dig`, `jackpot`, `wreck`, `full`; the wreck's film is 14 s now).
- **Its beats**: the pod's gold zone, fall and shock rings; the meteor's blast and crater (10 studs), a 1.4-stud sink and
  spring; legs swinging down 0.13 s apart, falling faster, driving in and back, each a stomp of dust and grit, a jolt and a
  slam; the beacon and sparks at 0.95 s, a puff out of both stacks; the motor spinning up from 1.1 s; breaking the
  ground at 2.4 s (a ring of dirt, chunks, a shake and lens punch). Digging: a judder (harder jammed), a kick and a
  dark puff out of a stack on each chug (0.36 s at full spin), dirt fanned out round the skid (out of its middle it flew
  up inside the housing, unseen), glints out of the hole, the swivel sliding down with its depth. Its spoil off its
  sides (the user's ask: it must read as excavating): stud bricks of dirt (`thrownPieces`, `gemDrillFx.Spoil`) thrown
  off the skid's edge a random way round every 0.16-0.48 s at full spin, 1-3 at a time, one throw in six a heave of
  5-8 with grit; up at 22-34 studs a second so they arc over the crowd round it and land 8-15 studs off; light dirt
  more than dark (the first take's small deep bricks were lost on the crater and the floor), 1.2 to 2.4 studs; gem
  bricks among them past half a vein (up to 30%); a heave of 12 as it breaks the ground and 10 (half gems) on a vein.
  A jam slows the throws with the spin. A landing is heard at most every 0.3 s.
- **Bitten**: a white flash of its body (the loose parts' colour, stepped), sparks with a hot flash at a random spot on
  its skirt, a clank, the health bar struck white; JAMMED! over it as a jam starts. Black smoke from 60% of its health;
  under 35% the beacon blinks red with a tick.
- **A vein**: a flash out of the hole, a geyser of gem blocks spouting high and falling back (pale, cyan, ending deep
  blue), glints, rays, chunks, a ring in the gem's own colours (a white ring that wide read as a sign in the first film;
  the pod's cyan power ring was dropped for the same reason), its cells lit with a pale flash, a kick of its body and its
  spin, and every player's Gold and Gems thrown out of it. Its jackpot adds a gold spout and the beacon goes gold. Done
  or recalled it holds 1.6 s (0.35 recalled), folds its legs and lifts off on the meteor's fire; broken it blows apart in
  the meteor's blast with sparks and smoke, its big parts thrown as loose copies (a copy of a welded part comes welded to
  its heart).
- **Open**: its own sounds (the pod's, the shower's, the hunt's and the treasure bodies' for now), judging the geyser,
  the bit's heat and the bite sparks in a playtest at gameplay distance (ror draws no bloom: the flutes read cream in
  its films).

## 91. Kill All The Monsters: the Hot Potato, a ticking bomb riding a head, passed, beeping faster and going off (built 2026-12-11)

The run's Hot Potato event (Architecture.md, EventsService; PlanEvents.md section 6 item 19). `Client/Utils/potatoShow`
draws it, `potatoPieces` is the bomb (its uploaded model since 2026-12-11, Models.md 89; Parts before), `potatoFx` its
own effects; its blast borrows the meteor's landing (`meteorFx.Land`: fire, smoke, flung rock, a crater and scorch, at
11 studs) and the slam's square shockwave (`gargoyleFx.Shock`) out to its 18-stud reach. Filmed by
`Assets/effects/hotpotato/preview.sh` through the real show (`full`, `pass`, `near` (close on the teammate's head),
`blast`, `fizzle` in `preview/`; the HUD panel's `Potato` and `PotatoBoom` moments in `preview/panel/`, its new icon in
`preview/panel/Icon/`).

- **The model** (2026-12-11, the user's "Upload the new hot potato and model ... and add everything with it. Make sure
  its the most satisfying and juicier it can be"): 6 MeshParts on one Heart, every light its mesh's appearance written
  on a stepped change. What it adds over the Parts:
  - **The fuse whips** (a ball in the cap's socket, leaned on `Motor6D.Transform` up to the 22 degrees the socket
    hides): a spring (160, 7: it wobbles twice before it stands) toward the lean the bomb's own eased acceleration
    gives it (its top left behind, 0.0028 rad a stud a second squared, the push held to 118, a jump a reset) and its
    spin flinging it out the way it curls (0.006 rad a rad a second squared: 12 degrees at its hottest spin), kicked a
    random way by a catch (6 rad a second), a pass leaving (4) and each beep (0.8, 2.4 at its hottest). Worked out at
    60 a second: a run's start or stop 21 degrees, a catch 17, a hop to the stop at 22 and bouncing back; at most 2.8
    degrees a frame running, 5.8 in a pass's 0.3 s flight.
  - **The spark twirls and crackles**: 9 rad a second about the rope's line (23 at its hottest), its glow, the ember's
    and its light 1 +- 0.35 on noise at 19, and 1.2 more at a beep's flash.
  - **Two belts of lamps**: a beep lights both, and hot, the lamps on its diagonals 0.05 s after those on its axes (a
    flash that runs round it); over its last 1.5 s they run by turns, from 40 to 75 rad a second.
  - **The shell heats through its vents and seams** (`Color` to red-hot then white-hot, the glow 5 then 7 more: the
    states sheet's numbers), and while still cold each beep breathes red through the vents (0.45).
  - **A catch flashes both belts** with its bonk.
  - **Defused, it drops**: its spark snuffed in the old puff, the bomb hops off the head (16 up, 5 out), tumbles,
    falls at 110, bounces off the floor under its holder (0.4 kept, a bonk higher and a squash and a whip each), its
    heat cooling, its smoke thinning, sliding to a stop and rocking back onto its foot (one tumble axis all
    through: an axis from its speed turned it once it stopped), and is gone in a puff at 1.6 s. Its mark goes as it
    is let go.
  - **The squash is the ball's `Size`** (stepped by 0.03, about a pixel), the fuse carried on the cap's top unscaled,
    so a swell or a catch whips the fuse rather than stretching it.

- **The bomb of Parts** (the prototype, as it was; 2.2 studs): a near-black ball, a red Neon belt round its middle
  between two steel bands, a steel cap, a rope fuse leaning out of it and a Neon spark at its end with a light; the belt
  carries a red light that flashes on a beep. Every piece on a Motor6D off one Heart; its squash and swell are the
  pieces' `SpecialMesh.Scale` and their joints' `Transform` (a standing cylinder's mesh has its height along its own X;
  a `Transform` moves in the joint's turned frame, so the Heart's shift is turned into it), stepped by 0.01 and written
  on a change.
- **Riding a head**: on a Motor6D off its holder's root, posed by the joint's `Transform` in the root's own space (the
  floating-pieces rule: a world-space chase of a remote root jitters), 3.85 times the body's size over the root's middle
  (half a stud of air over an R6 head), bobbing 0.14 studs, trailing the eased run by 0.022 s of its speed (at most 0.4
  studs), its top leaning back 0.012 rad a stud a second (at most 0.22), turning 0.9 rad a second (6 at its hottest).
- **Its beeps** come every 0.11 of the seconds it has left (0.075 to 0.9 s apart): its belt lit and fading over 0.16 s,
  a swell kicked into its spring (340, 13), a square ring in its own red, see-through from its first frame (a white
  square that size round a head read as a sign in the first film), red pixels, the cue up to 0.4 higher over its last
  12 s. Over its last 6 s it heats red and shakes (0.16 studs at 37), over its last 1.5 s it burns on to white-hot,
  swells 0.35 more, its belt blinks at 40 rad a second and its blast's reach is warned under its holder in its own hot
  orange (the enemies' warning, one flat piece, moving with them; its fill grows to full as it goes off).
- **Its fall and passes**: it falls the last 90 studs of its 1.6 s onto its first holder, faster and faster, tumbling
  2.5 turns, smoking; passed, it leaves the head in a puff and pixels and arcs 0.3 s to the next (2.5 studs up and 0.18
  a stud of its way more), one turn about its way, streaking glowing pixels; each landing a squash (5, 8 from the sky,
  0.6 as much wider as flatter), a pale square ring and pixels and a bonk, and for this player's own head a lens punch
  and YOU HAVE IT!.
- **Its blast**: the warning flashed white-hot, the meteor's landing, a white flash 16-22 studs across, rays, flung
  pixels and embers hanging, its light, the slam's shockwave to its reach, a shake within 160 studs and a punch within
  45; the bodies it kills come in after its `blasts.Add`, so they are thrown away from it. Defused, a puff of smoke and
  grey sparks where it was.
- **Its panel** (UI): the glyph thumps and the face flashes red on each beep, harder as it heats; a fuse strip of 14
  cells under its holder's name lit out from its middle on each beep and warming with its heat; YOU HAVE IT! PASS IT!
  for its holder in red, swelling a little on each beep (22 px: at 24 its swell touched the column's divider). Its mark
  over the bomb for the others: the bomb's picture thumping with its beeps over its holder's name, through walls.
- **Open**: its sounds (every cue wired, silent), and a playtest of its pass reach, beeps and the fuse's whip with a
  real squad (the whip's numbers are worked out and filmed with stand-in bodies, not seen on a replicated root).

## 92. Kill All The Monsters: the Boulder Run, a living boulder heaving out of the floor, rolling, flattening, growing and bursting (built 2026-12-11)

The user: "Make the Boulder event. Use prototype models made with parts for it. Make sure its the most satisfying and
juicier it can be." `Client/Utils/boulderRunShow` draws it (driven by `EventsController.Boulder`),
`boulderRunPieces` is the boulder (its model, Models.md 87), `boulderRunFx` its own effects; the stones thrown as it bursts are
`meteorFx.ThrowPlate`'s and its burst's geyser the Gem Drill's jackpot (`gemDrillFx.Vein`). Films in
`Assets/effects/boulderrun/preview/` (`preview.sh`: `chase` carried behind it, `face` carried ahead of it looking back,
`end` its crack and burst, `rise` close, `full` from high over the field; a carried camera is filmed twice, once for
its track, `track.py`, then on it). The HUD panel's rur renders are in `preview/panel/`.

- **The boulder** (its model since 2026-12-11; a ball of Parts before): 19 stones round a molten heart, three pools of
  it showing, under a mask of darker rock. **Its face is not part of the rock**: it rides a second hub slid over the
  front of the rock the way it rolls (pitched 0.12 rad down), so the rock rolls under a face that always looks where
  it goes. The eyes slide toward who it hunts and flicker on over 0.35 s as it wakes, reddening with speed and a blow;
  the brows tip furious with rage and a skid and lift startled on a new target; the jaw drops on a roar, a squash and
  its crack; posed in sixteenths, each joint written only when its step moves. Grown with `Model:ScaleTo` (its joints'
  Transforms written again at the new scale).
- **Its stones move** (the model's point, the user's "the most satisfying and juicier it can be", 2026-12-11), each
  along its own line a pixel at a time, the face riding forward clear of them: loose (0.42 studs as built, rattling)
  as it comes up out of the floor, shutting over the last 0.12 of the rise and flaring out (0.3) with its roar;
  rattling with its speed (0.1 at full, by its speed squared); a gulp on every squash (0.1, more for more at once, to
  0.28) with its heart flaring; bulging 0.6 as it grows, with the size's pop and a flare of heat; the stones facing a
  wall (0.7 by how hard) or a player run over (0.55) knocked loose and settling; cracking, opened to all of their reach
  on a beat quickening from 3 to 14 a second, so the thrown stones leave from where they stood, white-hot.
- **Its heat** (the heart, the maw, the seams and its light, in 24 steps): cold rock 0.18 still, up to 0.8 at full
  speed, white hot over its crack.
- **Its rise** (2.4 s): the floor trembling (dust and grit round it every 0.11 s, a light shake), breaking open at
  0.15 of it (`brokenFloor.Crater` of stud bricks out to 2.2 of its radius, standing 6 s), it coming up out of it from
  0.45 (a dirt ring, chunks, dust and 14 bricks thrown; a spring overshooting its radius), awake at 0.8 (eyes lit, a
  roar, a lens punch).
- **Its smoke** (2026-12-15, the user's: Bull Rush's smoke, "really close to the boulder"; `boulderRunFx.Skirt`): what
  it flattens past the rock, drawn as thick as it deals (`BoulderRunCore.Smoke`: none at 13 studs a second, 2 studs at
  44). Ten spots round its front and sides, at two heights, send puffs of the floor's dust back along its skin, slow at
  the front and a fast stream at the sides. **The puffs ride with it (`LockedToPart`)**: left in the world, the rock
  runs through a puff before it opens. The first take sent them slowly off fixed spots and read as balls stuck to its
  sides. Filmed from straight above with the rock's edge, the smoke's and the reach drawn on (`preview.sh smoke`).
- **Rolling**: the server's word (20 a second) carried on at most 0.25 s, moved at its own speed with only what is left
  eased in at 14 a second (eased alone it trailed its blow by 3 studs at full speed: **anything fast that is eased
  toward a moving place lags it by its speed over the rate**); its rock turned
  about the axis across its way by what it rolled over its radius; a bob over its stones; dust off the floor behind
  it and chips kicked up (by its speed), a stud brick of stone kicked up behind it every radius it rolls past 0.45 of
  its top speed, embers at speed; within 28 studs the view shakes with it.
- **A skid** (turning faster than 1.1 rad a second past 0.35 of its top speed): dust and grit off its outer side, at
  most every 0.07 s, a squint.
- **Flattening**: the bodies thrown away from it whole (`launches.Landed`, as a flip's landing throws them); a puff,
  grit, dry crumbs and a hot pop at its front; SQUASH xN over it for three or more at once.
- **Growing a step**: rock pulled in to its skin from 2.4 of its radius (a ball shell emitting inward), glints, dust,
  a pop of 2.2 steps' radius springing back, BIGGER! (MAX SIZE! at its last), its cue a little lower each step. The
  first take's square dust ring on the floor read as a warning (a square that wide) and was dropped.
- **A player run over**: a flash, grit, sparks, dust and chunks, SQUASHED!, the victim's screen shaken hard with a lens
  punch, its mouth wide and its eyes red-hot. **A wall**: grit, sparks, chunks and a shake by how hard it struck.
- **A slam and its stun** (round 2, 2026-12-12, the user's "make it slam into walls or props ... the most satisfying
  and juicier it can be"; filmed `preview.sh slam`: `slam` wide from the side, `slam_near` close from the field): held
  0.09 s on the blow (a hit-stop, the server already throwing it back); a crash off the wall's face (flash, grit,
  sparks, chunks, embers, 0.6 to 1 of it by how hard), a dust ring on the floor, 16 of the wall's stone bricks thrown
  back and the floor at its foot broken open out to 1.4 of its radius (never into the wall: the crater's open circle
  far into it stands for its face); its stones knocked loose toward the wall, a swell, its heart flaring and then
  sinking cold; the view shaken 2.6 with a lens punch near; CRASH! where it struck and STUNNED! over it 0.3 s later.
  Stunned, its face swings round the rock to look out from the wall (a turn about the up axis: a lerp between ways half
  a turn apart never came round, and the face stayed on the wall), it sways about its way like a boxer on his heels
  (0.22 rad easing to 0.07, 1.5 a second), its eyes roll round (1.3 a second, dimmed), its brows tip askew, its jaw
  hangs working, its stones hang loose, and five golden pixels (its eyes' gold, Neon cubes sized through their meshes,
  on Welds round one hub: one write a frame) circle over it, tipped and wobbling, popping in over 0.3 s, dropping
  small hot blocks. Waking 0.75 s before its end: the pixels scatter, it roars, turns on its prey and spins its rock in
  place (24 rad a second) white-hot and rattling, dust and grit off its heel every 0.05 s and the roll's loop at full;
  launching with a kick of dust, grit, a ring and bricks off its heel and a small lens punch; enraged 4 s after, red-eyed
  and hot. The first take's dark smoke over the crash read as a black cloud and was dropped; the glints off the pixels
  were too big and became the mark's small hot blocks.
- **The mark over its target** (`Client/Utils/boulderRunMark`, its model Models.md 91; round 2, 2026-12-12, the user's
  "make it an actual model with our style ... the most satisfying and juicier it can be"): spat from its mouth as it
  wakes (0.15 s into the roar) and on every new target, flown on an arc point first (0.35 to 0.7 s, spinning about its
  own line, white-hot, its stones apart, sparks left hanging), slammed down over the head (dropping into its spring,
  its stones thrown apart and clamped shut, a flash, sparks, glints, two whole turns of whirl settling). Over its
  prey it faces the camera (it is alike front and back) and sways, hangs from them (right over them at a steady run, swung
  0.17 studs by a start or a stop and 0.47 by a dash, at most 0.8, its point kept on their head: chasing their place on
  a spring left it 2 studs behind a runner, "too far from the player"),
  and beats like a heart: 1.1 times a second with the boulder far to 4.2 beside them, each beat a jab at the head, its
  stones breathing open on the heart, a molten drop off its point, its glow flaring; hotter the nearer the boulder.
  A hit knocks it up, whirls it and opens its stones; losing its prey or the boulder cracking breaks it (its stones
  thrown as the meteor's plates, a flash and embers). Its stones open at most 0.2 studs (past 0.22 the seam shows
  daylight where the heart narrows: Models.md 91); the first take opened them to 0.66. It throws a warm light on its prey and grows from 1 at 25 studs
  from the camera to 1.9 at 75, in tenths. RUN! over this player. **In a tracked film `CurrentCamera` stays at its
  default**: the film script sets it to the camera it tracks, or what faces the camera faces a fixed point. Filmed:
  `preview.sh mark` (carried beside whoever it hunts).
- **Its end**: white-hot, shaking 0.35 studs by its end, smoking, its mouth wide; bursting in a flash, embers, sparks,
  smoke and stud bricks, its stones thrown as loose copies, the drill's jackpot geyser of gems and gold out of its
  heart and every player's Gold and Gems thrown to them. Crumbled (a boss came), its stones dropped low.
- **Open**: its sounds (fourteen cues wired, silent until shipped), its icon (the warning's now), and a playtest of its speeds, turning and the hit against real players on real maps (the
  numbers are the sim's).

## 93. Kill All The Monsters: the Crusher, a press from space that hovers, charges, is shot and slams (built 2026-12-11)

The user: "Make the Crusher event. Use prototype models made with parts for it. Make sure its the most satisfying and
juicier it can be." `Client/Utils/crusherShow` draws it (driven by `EventsController.Crusher`), `crusherPieces` is the
press (the uploaded model since the same day, Models.md 86; Parts before), `crusherFx` its own effects; its fall's fire and shock rings and its landing's blast are `meteorFx`'s
and `upgradePodFx`'s. Films in `Assets/effects/crusher/preview/` (`preview.sh`: `full` behind a player, `land`,
`slam` and `auto` close, `look` from the floor 24 studs off, as a player looks up to shoot). The HUD panel's rur
renders are in `Assets/ui/crusher/`.

- **The model** (2026-12-11, the user's "Upload the new crusher model ... and add everything with it"): 13 MeshParts on
  one anchored Heart, the plate, the sleeve and the button on `Motor6D.Transform`, every light its mesh's appearance
  written on a stepped change. What it adds over the Parts: **the sole's seams burn** as it falls plate first (hotter
  toward the floor), go white-hot over a wind-up, land at their hottest and **cool on the floor** (the heat's rate
  1.8), still cooling as the plate rises and heating again with the charge; **a light under the plate** (a SpotLight
  down from the sole, so the sole shows no hot spot: a PointLight under it did) reddens the floor and the crowd it is
  about to crush; **each gauge cell flashes white as it lights** (0.35 s, with the tick); the button's light comes on
  armed and **flashes white-hot as it is struck**, fading; the four lamps on the plate's corners blink apart armed and
  all light through the wind-up; a cyan light under the thrusters; **steam jets out of the barrel's mouth** as each
  stroke lands and as the plate is pulled in to leave (`crusherFx.Vent`). The flames ride an attachment in each
  thruster's mouth on the Heart. Films: `preview.sh` builds the model's local copy and mounts it.
- **The press** (the Parts prototype, as it was): a navy hull 11 across hovering 21 to 26 over the floor on four cyan thrusters (a flame
  out of each mouth, white core to deep blue; an emitter on an attachment in the glow part, so it rides the hull for
  free), a charge gauge of six Neon segments on each face, two amber beacons, and its big red button (a Neon drum and
  dome) on a banded mast. Under it a telescoping chrome piston (a fixed sleeve, a middle sleeve sliding half the drop,
  the rod on the plate) and the 20 x 20 plate: dark steel, a rim of yellow and black blocks, ribs and a gold collar on
  top, a frame of Neon strips under it that heats as it charges. One anchored heart; the plate, the middle sleeve and
  the button move on `Motor6D.Transform`; every colour written only on a step's change.
- **The button on a mast**: on the hull's top it hid behind the hull from the floor until 56 studs off; on a 6.4-stud
  mast it shows over the hull's edge from about 17 (the `look` film). Its aim piece (`CrusherButton.AimPieces`) is the
  mast's top, so the crowd under the plate is shot through as if it were not there.
- **Its warning is the hitbox**: the plate's square on the floor in the enemies' colour (a `Line` flat 21 by 21, the
  server's square with its pad), its fill sweeping across as it charges, full and pulsing with its beat once armed,
  heating to white-hot through the wind-up and flashing as it lands.
- **Its fall**: plate down, out of the sky at 70 degrees on the meteor's fire with a shock ring every 0.14 s,
  thrusters braking white-hot over the last 0.7 s; landing in the meteor's blast and crater with the slam's beats.
- **Hovering**: a bob of 0.35 studs and a sway; the plate rising off the floor slowly, fast, past raised by 0.9 and
  bouncing to rest, steam out of the piston every 0.07 s; charging, a gauge segment a tick, its pitch rising, the
  plate shuddering more; armed, the gauges flash red and white, the button glows and beats, the beacons blink apart,
  sparks crackle round the rim, the plate cocks up 0.8, SHOOT! over the button, all faster (2 to 9 beats a second) as
  its own slam nears. Over it the bodies under its plate (`×N`, white for a few, gold toward a full slam, red past it,
  punched as it climbs).
- **A slam**: the button driven down with a flash and a red square thrown open round it; the plate jerked up 1.4 over
  60% of the 0.3 s wind-up, then dropped faster and faster onto the floor exactly at the server's landing. The hit: a
  white-hot square of the plate's own shape thrown out along the floor and a wider dust one after it, dust, grit,
  sparks and flashes off the whole of each edge, stud bricks of the floor flung out (more the more it crushed), and
  slabs of floor cracked up along its edges leaning away (`brokenFloor.Push`); the hull yanked down 1.1 and springing
  back, the thrusters flaring, the view shaken (a lens punch near). Then its word over it (SQUISH, CRUSH!, BIG CRUSH!,
  MEGA CRUSH! with `×N`, or MISS!), its pay squeezed out of all four sides (gold glints and a gold spout each, the
  coins thrown to every player from each side), a MEGA CRUSH! shaking the view again. A player under it lies flat
  (`BodyPoseController.Flatten`) in a puff of dust and spinning gold squares; SQUASH! and a shake for this player.
- **Leaving**: the plate pulled in, then lifting off on its flames (roaring dust out along the floor) and gone.
- **Lessons**: **every directional burst needs an emitter of its own, never one anchor turned between them**: the first
  take aimed one attachment at each edge in turn and its rings, emitted the same frame, stood up on end (and the engine
  draws one burst of an emitter fired twice in a frame). Each edge has its own strip part (its +Y out), emitting off its
  whole length at once; the point's attachment is never turned, so its rings lie flat.
- **Open**: its sounds (twenty cues wired, silent until shipped), its icon (the Gold coin's now), and a playtest of its
  pay curve and the button's reach on real maps. Played once with the model (2026-12-11, Ground, waves 1 to 7): every
  beat drew and moved as sampled, no errors.

## 94. Kill All The Monsters: the Crystal Siege, a crystal and its turrets from orbit, souls pouring in, bursting open into prizes (built 2026-12-11)

The Crystal Siege (Architecture.md, "The Crystal Siege"), on its uploaded models since 2026-12-11 (Models.md 88; the
user's ask: "Upload the new turret and crystal models ... add everything with it ... the most satisfying and juicier it
can be"). `Client/Utils/siegeShow` draws it, `siegePieces` copies the models (each on one anchored heart, every bone a
Motor6D whose `Transform` moves it, every light a mesh of its own), `siegeFx` its own effects (pooled loose Parts: the
house look's squares); the zone, fall blaze, shock rings and crater are the upgrade pod's and the meteor's. Filmed by
`Assets/effects/siege/preview.sh` (`full`, `gunner`, `land`, `dome`, `beside`, `open`, and close inside the dome
`crystal`, `crystalfill`, `turret`; `preview/`), on the models' local copy (`build_siege.luau local`).

- **Its colour** is a sea-glass teal (`SiegeCore.COLOR`, 60 255 205), apart from the Gems' blue and the shower's
  violet; the meteor's own glints and chips are violet, so it throws its own (`siegeFx.Glints`, `Chips`).
- **Its size** (round 2, the user's: "I want the player to feel tiny at the side of them"): the crystal 14.7 across
  and 18.3 tall with its gem hovering; each turret a twin gun on a yoke over a pedestal, the handlebar on the yoke (its
  pitch never moves the hands), solo a fork back to the crystal's collar (Models.md 88).
- **What moves on the models** (siegeShow's Tune): the claws shut on the gem as it falls, let go 0.38 s after the
  landing with a swing past open and a catch back (`backOut`), then breathe 1.2 degrees with the gem's bob, flex 2.5
  open as each soul goes in and one jolts 4 in at a bite; the gem bobs only once it hovers (held, it would bob into
  shut claws); the shards orbit 7.25 out of its line (never under 6.9: an open claw reaches 6.3), leaning out and
  turning on themselves; the collar ratchets 7.5 degrees a soul (solo it turns with the turret, whose fork holds it).
  A turret falls clamped 10.2 out and 0.8 up (its pad clear of the plinth; solo at its own place, its fork on the
  collar), folded as far as the gun goes (-26 degrees: lower, its muzzles were in the floor), unfolds past level and
  back; each shot kicks its own barrel back its whole slide, climbs the gun 1.1 degrees and turns the drums 24 as they
  feed; the casings fly from each receiver's port (a `Port` beside each barrel's `Muzzle`, the left one rolled over so
  its brass leaves its own side).
- **What lights on the models** (siege_views.py's states, each written stepped and only on a change): as it falls the
  gem at 0.25, all else dark; its power comes on 0.9 s after the landing up the conduits to a surge of 1.9 and settles
  to 1 (1.25 full), a ring of squares and white glints out of the well; the claws' arrows light a level at a time with
  the fill (every level at 80% of it), each new level flashing up all four claws with glints and a tick; the gem from
  0.35 empty to 1.3 full, a soul's pulse 0.9 over it, a bite's 2.2; a turret's stripes come on as it unfolds and
  brighten firing, its brakes heat (0.075 a shot, cooling 0.45 a second: about two seconds of fire glows, 9 white hot
  through the vents), its lamps teal manned and amber blinking alone. **Its colourways are whole maps**: under 40%
  health every piece swaps to the Hurt map and the gem pulses; as it pays everything turns Gold (a flare of gold
  glints with the crack) and its gem climbs to 3.2 as it shudders; broken it is Dead (the teal darkened, unlit). **The
  gem's PointLight** follows its glow at `0.08 + 0.1 x glow`, never over 0.35 (section 86; `siegePieces`'
  `LightGlow`): 0.1 falling, 0.21 full, 0.35 on a bite and at the prize, over 25 to 50 studs. It was 1 to 6.2 and
  washed the crystal and turrets flat.
- **The fall**: the gold zone, the crystal from orbit on a teal fire carrier with its turrets clamped round it, guns
  folded, shock rings off it. **The landing**: the meteor's blast and crater, a tight white ring and a teal shockwave of
  squares running out 170 studs (the pull the server lays at the same moment), the view shaken; the turrets hop out to
  their places one by one and stomp, then unfold their guns; the gem lifts off its plinth into its claws, its power
  comes on (hum, glints), the world tints teal over a second (a `ColorCorrectionEffect`, 14% at most), and each slice's
  edges light out along the floor (a gunner's own clear, the others' faint). Its dome (the upgrade pod's `domeFx`, in
  its teal, 46 studs: twice the barrels' reach) rises over it all 0.35 s after the landing, its warning counting down, while the crowd the
  shockwave drew piles up on it; it bursts as the rush begins, with a white ring and a shake.
- **The siege**: the gem hovers and turns faster as souls fill it, six shards orbit it, its glow and light fill with
  the souls (eased toward full at 30 a turret) and flash as each goes in. Turrets turn after their aim (another's
  eased; an empty one scans its slice), fire from alternate barrels, a lamp teal while manned and amber blinking while
  firing on its own, a burst ringing out at its end. The rush rises out of
  a portal of squares with a column of light; each turret kill's soul flies on a trail in an arc into the gem (a
  gunner's own bigger and paler, ticking higher with each). A bite flashes it white, glints and chips it; under 40%
  health it pulses red.
- **A gunner's view**: the camera over the shoulder sits over the crystal, so the crystal and any other turret the
  camera stands in are faded (`LocalTransparencyModifier` 0.93: at its size the shoulder camera sits inside the gem; ror does not draw it, judge it
  in Studio).
- **Over**: the gem turns gold, shudders and climbs (glints faster), its claws opening and trembling at 11 Hz, then
  bursts: its pieces (the great prism, its eight spurs, the six shards and eight more) thrown as the meteor's plates,
  chips and glints, a white ring and a gold one, its claws swinging out wide and ringing on their stops, its power
  flaring and going out; each player's prize stands up in a pillar of its step's colour in front of their turret,
  lowest first (its word, glints, this player's Gold and Gems thrown to them), then turrets, plinth and edges sink away
  and the tint fades. Broken by the crowd it bursts grey at once.
- **Round after** (2026-12-12, the user's "make sure it's the most satisfying and juicier it can be"): the burst's
  rings go out with the crowd itself, every monster within 57 studs tossed up and carried out past 63 by the server at
  that moment, dazed for 3 s, so the prizes come up round empty turrets; each prize stands beside its turret (9.5 studs
  to the gunner's right, facing the seat: in front, the barrels stood over it); every gun droops straight out as its
  power goes (eased at 3, never swinging over the chest). A treasure hunt's chest coming up throws its own crowd out the
  same way (16 studs out past 20), drawn by `huntFx.Shock`: a square ring of dust 40 across and a skirt of puffs racing
  out low under it, with the gold ring.
- **Its swarm rises bare** (the user, the same day: "spawned zombies don't need an effect"): no portal, column, glints
  or rise cue (`siegeFx.Rise` and `SiegeRise` are gone), only the bodies. A gunner firing under the dome sees each shot
  stop on its wall and strike it (`domeFx.StrikeDome`, its ripple and sparks on its own cooldown).

## 95. Kill All The Monsters: a relic found, its own model rising out of the chest in a shaft of its rarity (built 2026-12-12)

The user: "The relics that come out of chests or other places should not be inside a ui ... it should be an actual
object in the 3d space without viewportframe ... When the chest opens the item goes up and floats for some time, rays
of light go around it and the stream of light comes from it that declares which rarity it is, then it goes to the
player and then the player gets the ui". `Client/Utils/relicShow` draws it (played by `RelicsController` for every
player's find from a place, the console's `relic give` included), the HUD's card and toast land only as it reaches its
taker. Films: `Assets/effects/relic/preview.sh` (`common`, `rare`, `legendary`, `close`, `slow`: the reveal at a
quarter, `pull`: the throw at a quarter), through the real module on the chest's and the relics' local files.

- **After BeACastleLord's dropped-item light** (`../BeACastleLord/src/FeedTheCore/Client/Utils/GroundGlow.luau`,
  `Rays.luau`, its VFX.md "Breeze"), in the house look: a **shaft** out of the chest's mouth (three FaceCamera Beams, no
  texture: a 0.2 bright core, a 0.75 stroke of the hue as **paint** (`LightEmission` 0) and a faint 2.2 halo; it opens
  over 0.8 s, its top rising fast, and breathes 14%), **streams** of light climbing it on helixes (Segments 16, the
  bezier's handles a third of the arc), a **fan of rays** behind the relic (even bars, no texture, on a holder turned
  to the eye each frame and spun 30 degrees a second, each ray growing, holding and closing on its own life on golden-
  angle bearings), its **pixels orbiting** it on tilted circles with short streaks, pixels rising up the shaft and
  winking off the relic.
- **Its rarity is everything's colour** (`Theme.Rarities`' accent, the HUD card's edge) and its size: a rarer relic's
  shaft is taller (Common 14 studs, Rare 24, Legendary 42), its streams, rays and orbits more, its hang longer (1.6 s to
  2.7) and its bursts bigger (`GRADES`).
- **The beats**: thrown 4.6 up out of the mouth past its spot and back (0.55 s), popping from 15% of its size and
  spinning fast to a slow turn; at the top the reveal (a white-hot core, first-frame bars, pixels, a light flash of 0.8
  settling to 0.35, its painted glow flaring, `HuntReveal`); a bob and sway as it hangs; taken (BCL's collect) it dips,
  is thrown 1.4 up, holds a blink and is pulled in on a bowed curve faster as it goes, shrinking and spinning, its
  streak behind it (`PodCardFly`), the rays pulled into it, the orbits drawn in, the shaft thinned away; on the body
  upgradeFx's rings and halo in its rarity (`LevelUp`), a small lens punch for its own taker. Its model stays at its
  real size (8 pixels a stud).
- **What the films sent back**: additive light over the sky turned the whole shaft white, so its rarity was lost: the
  stroke went to paint and the rays to `LightEmission` 0.5 (VFX.md 30's rule, BCL's stroke). Streams left climbing
  after the relic had gone read as stray lines: they go out as the shaft has half thinned. At 3.4 up the relic hung
  inside its own burst: 4.6.
- **The fan's heart off the relic** (the user, round 2: "the streams of light are not in the center of it"): the rays
  were set 1.2 behind the relic along the line to `CurrentCamera`, and **ror films from `--camera` while
  `workspace.CurrentCamera` stays at (0, 20, 20)**, so their heart drew beside it (in the game a camera moved later in
  the frame would do the same, less). The rays now start in the relic's own middle and `Beam.ZOffset` -1.2 sets them
  back along the true view; the harness also sets `CurrentCamera` to the film's camera (`Context.Camera`). A film of
  anything turned to the eye must do the same.
- **Megabonk's chest rays were tried and dropped** (round 3, 2026-12-12; `../Megabonk/.../OpenChest.prefab`'s
  `RayMoving`: batches of bars born in the middle on one line, each turning 45 degrees a second, sweeping a fan over the
  chest). The user: "the rays of megabonk come out of the chest, not the item ... they don't really go with ours": the
  fan round the relic stays as it was.
- **Open**: unseen in Studio and by the user; its sounds are the hunt's and the pod's for now (`HuntReveal`,
  `PodCardFly`, `LevelUp`), a sound round still to do.
- **A relic lying on the floor** (`Client/Utils/relicDrops`, 2026-12-12) has **no wide halo** round its line: that
  plane of light cut hard against the floor (the user: "good for chests but not when the item is dropped"). It stands in
  BCL's dropped-item light, with its numbers (`GroundGlow`'s thin line in its stroke, 0.2 in 0.52, and its streams
  winding up round it, 9 studs plus 3.5 a rarity; `Rays`' fan out of its middle, its soft sprite re-uploaded as `Assets/effects/relic/light_ray.png`), and
  keeps its own pixels rising off the floor, with BCL's few tiny square sparks drifting up off a 2.3-stud patch under it
  (the house pixel; the find gets them off the chest's mouth too). Both go quiet unseen (`Client/Utils/glowView`, BCL's
  test: within 18 studs, or within 110 by the graphics scale and the view plus 12 degrees): nothing born, nothing
  written but a find's own flight. The find's fan now starts in the relic's middle, whole at its heart, on the soft
  sprite: started 0.9 off it, its hard-ended bars stood on a ring round the relic. Films side by side with BCL's own modules:
  `Assets/effects/relic/ground/preview.sh` (`compare_row`, `compare_close`, `compare_field`).

- **The same shine round a thing something else holds** (`relicShow.NewShine`, `StepShine`, `BurstShine`; the tutorial's shard,
  2026-12-23, the user: "a shine around it like 'item obtained' ... the items that come out of the chests"): the find's rays,
  orbits and bursts at a share of their size (`Fit` 0.62 for a lens 5 studs off). Over an orange dusk green rays at
  `LightEmission` 0.5 and Brightness 3 went yellow: they are paint (0) at 1.3 there. A burst made for a fight's distance
  threw pixels past a close lens as big as the frame: one seen close is sized for it. Film:
  `Assets/cinematics/boarding/preview/shard_flip.mp4` (`Assets/cinematics/climb_study/cannon/film.sh <label> src`).

## 96. Kill All The Monsters: a blow from too far, a dud on the body and the edge of its reach (built 2026-12-12)

The user, of the gold or cyan square flashed round a mound or a crystal shot from outside its `HitReach`: "I don't like
the big effect that is placed on the floor". Of four offered (nothing, a dud, a small "stand here" mark, arrows at the
feet) they took the dud and the mark, the mark "needed to see the range where the player can stand from the prop".
`Client/Utils/reachFx` (one kit an event, made by `huntFx` and `meteorFx` in their colours, picture and match-clock
sets), called from `EventsController.Hunt` and `.Meteor`'s `TooFar` listeners; films `toofar`, `toofar_above` and
`toofar_slow` (the dud close) in `Assets/effects/hunt/preview/` and `Assets/effects/meteor/preview/`.

- **The dud** (every refusal the server tells, 0.4 s apart): a grey square flash, two short grey bars glancing back at the
  shooter, five chips dropping with no force and three grey puffs, nothing lit. Where the crosshair was on the body
  (`WeaponController.AimOnBody`), else its face toward the player halfway up (an ability's blow). **Chips in the body's
  own colour vanish on it**: they are a lighter grey than the dirt or the rock.
- **The edge is one picture** (0.9 s apart): the stretch of the circle the server measures (flat distance, so a circle,
  never the old square whose corners lied) nearest the player, 23 studs of it drawn 1.5 studs inside the reach
  (standing on it counts), as one Texture on one flat part. `Assets/effects/reach/reach_arc.py` draws it a reach
  (`hunt` 24, `crystal` 15; a new reach is a new picture) **in the ground warnings' language** (section 16's
  textures): a crisp white-hot rim, a dark stroke just outside it, a glow and a faint wash inward and lit square tiles
  growing toward the edge, at the large warning circle's sizes in studs (rim 0.6, stroke 0.3, tiles 0.72 on a 1.2
  grid), its ends fading along the circle; it prints the numbers `reachFx`'s picture record takes. Light skims in
  along the floor from the player's feet for 0.16 s; the arc lands as a warning does (18% too big, settling in 0.14 s)
  white, settles pale then into its hue (its Texture colour 1.3 past 1, so it glows), breathes once and fades into its
  deep tone over 1.35 s. Two arcs a kit, taken in turn, so a new edge never cuts the last one's fade; written only when
  a value moves a step.
- **The first build was a particle a pixel** (23 flat pixels, two rising off each, three soft washes) and the user sent
  it back: "a lot of decals appear in the floor instead of making one arc decal for it in our style". A mark on the
  floor with a fixed shape is one picture, not a crowd of particles.
- **The second build was a stepped pixel line** (half-stud cells, steps of light inside): "not really our style, look at
  our telegraphs". A mark on the floor is drawn as the warnings are, in their colours' place its own hue.
- **ror now lays a Top-face Texture as the engine does** (top row at the part's +Z, left edge at its +X: probed
  2026-12-12 with a marked picture), so section 33's half-round copies draw turned: the arc's films use the uploaded
  files as they are. The part is built from its axes (`CFrame.fromMatrix`), +Z toward the player.
- Open: unseen by the user and unplayed; its sounds are the events' `HuntTooFar` and `CrystalTooFar`.

## 97. Kill All The Monsters: each chest opening bigger than the rarity under it, never twice the same (built 2026-12-12)

The user: "every chest opening of each rarity to be even greater and better than the former rarity. Make some
variances ... the most satisfying and juicier it can be". `Client/Utils/chestFx` holds a grade a chest (`GRADES`:
Wooden, Rare, Epic, Legendary), read by `huntPieces` for the moves (Animations.md 54) and the light, and by the
hunt and the siege for the camera (`Shake` times their own, `Punch` degrees: 0, 1.5, 2.5, 4). Every emitter rides the
chest's own root (its mouth) or sits on the floor under it (`ChestFeet`, under Terrain: a chest hangs off the floor),
so chests opening together never share one (section 5's one-burst rule), all run at the match's clock and let go
with the chest's model. Films: `Assets/effects/chest/preview.sh` (`wooden`, `rare`, `epic`, `legendary`, `row`: the four
opening one after another, `slow`: the Legendary's hush and pop at a quarter).

- **What grows a step, beat by beat**: the build (longer, faster knocks, light pulsing 35% brighter on each and
  leaking out of the seam in short flat bars: 0, 3, 4, 6 a knock); the Epic's and the Legendary's pixels drawn in from a
  sphere round the mouth (an emitter's inward sphere shape: ror draws it too), their lift off the floor with a pulse of
  light and a stir of dust under them; the hush (light dropped, nothing leaking, the rays still pouring in, the last landing as it pops); the pop (the gold heart every
  chest's, as the hunt's was, its rays, pops and twinkles 1, 1.45, 2, 2.7 times as many and its sizes 1, 1.2, 1.45,
  1.8, in the rarity's colours: gold, violet, pink, gold and royal blue); rings (1, 2, 2, 3, each later one bigger by
  28% and fainter); a shockwave and a wash over the floor and dust thrown (Epic one, Legendary two); shards of its
  colour bouncing away (10, 18: `thrownPieces`, Neon); the Legendary's confetti (three colours, fluttering by its squash,
  thrown twice); pixels rising off the heap while it stands (3 to 16 a second); its light's
  colour and reach (22 to 36 studs); how long it stands (3.4 to 4.4 s).
- **Variance** (`TVary`, rolled as each chest is made): its beat's speed (±10%) and phase, the side it rolls, its
  twist's way and size, its hop (±15%), its counts (0.85 to 1.2), whether and when its lid teases, and one flourish of
  two for the Rare and the Epic (a fountain of its colour straight up, or its rings one after another; the Legendary
  throws both).
- **What the films sent back**: a ring turned to the eye round the mouth, at the Legendary's size, was a white block
  stamped behind the chest (section 68's rule): the fountain took its place. Rings, the wave and the wash grown by the
  chest's size covered the whole floor in front of the camera: they grow by its square root. A chest 1.5 studs off a
  dark floor did not read as off it at all: the lift is 2.4 and lights the floor under it on each knock.
- **A stream is thrown a few a frame, never by an emitter's `Rate`** (the user, round 2: the rays drawn in "just
  disappear instantly when it stops moving"): in ror, writing `Rate` wipes the particles still flying (to 0: all of
  them; lower: about half, measured on a plain emitter), so the rays all went the frame the hush stopped the stream.
  The rays and the risen pixels are owed per second and thrown with `fxBudget.Emit` each frame from the chest's own
  emitters (`stream`). Each ray lives one fixed life at one speed, so it fades out into the mouth, never short of it nor
  through it; the stream thins over 0.25 s and stops one ray's life before the pop, so the last ones are still flying
  in through the hush and land as it opens.
- **The siege's chests open later by rarity** (`SiegeCore.CHEST_OPENS`: 1.3, 1.6, 2.1, 2.7 s, both sides), so the
  longer build fits; the hunt's is the Wooden Chest's 1.3 as before.
- **Open**: unseen in Studio and by the user. Each chest's sounds are its own (`GRADES[*].BuildCue`, `KnockCue`, `TeaseCue`,
  `OpenCue`; Sounds.md, `Assets/sounds/Review/Chests`): the knock on each lid landing and the tease played by chestFx,
  the build and the opening by the hunt and the siege; the sink is still the hunt's `HuntChestSink`.

## 98. Kill All The Monsters: a chest's stream of light, found from across the map (built 2026-12-12)

The user, of SAMM's chests: "the chests in samm have a big stream of light mostly to find them across the map. Make
sure its the most satisfying and juicier it can be". `Client/Utils/chestBeam` (ChestsController; Architecture.md,
ChestsService). Films: `Assets/effects/chestbeam/preview.sh` (`land` and `legendary`: strike, rise, nudge, bought,
pop; `row`: the four; `far`: the four from 230 studs; `gone`: warned and sunk; `tag` and `taglow`: the price over the
chests from a high camera and a level one).

- **The column**, TALL 110, 140, 170, 210 studs by grade, every width 20% more a grade: a soft **halo** (9 studs, its own
  picture `Assets/effects/chestbeam/halo.png`, `images.json`), a **stroke** of the hue as paint (`LightEmission` 0, so a
  bright sky never whitens it), a pale **core**, and two **flows** of the block sprite wrapped along it and scrolling
  up (pixels streaming up the light), the second wider, fainter, slower. Colours by grade (the user's, round 2): grey, violet, pink and
  yellow (grey light reads near white beside a chest and grey across the map: its halo is darker than its hue). **Seen from far it widens**: its halo, stroke and wide flow
  grow up to 3.2 times from 50 to 260 studs off the camera (stepped by 0.1), so a chest is found by eye across a map;
  its core stays a line. The column is drawn at any distance; its streams, motes, sparks and pings are born only where
  it is seen (glowView).
- **The beats**: it **strikes down** out of the sky in 0.24 s (its foot falling from its top, accelerating) 2.1 times
  as wide, landing in a flash at the mouth, 26 pixels, one square ping on the floor and a 0.8 light, then settles; the
  chest comes up out of the floor as it lands. Waiting, it breathes 8%, pixels climb it (5 a second plus 2.5 a grade),
  streams wind up round its foot, sparks drift off the floor and a square ping (the house fat frame, flat on the floor,
  squared to the chest) goes out every 1.9 s; the chest **nudges** every 3 to 6 s (two knocks of its lid and a hop,
  `huntPieces.Nudge`). Its last 10 s it **flickers**, faster toward the end. **Bought**, it surges (2.1 times, easing
  to 1.35 while it rattles) and its flows race 2.6 times, pinging no more; **popped**, its top falls into the chest's
  mouth in 0.32 s, swelling then thinning, with a flash and a burst (no ping: the chest's own rings and wave are the
  opening's echo): the relic's own shaft (relicShow, section 95) takes over out of the same mouth. **Unbought**, it
  thins to nothing in 0.45 s where it stands as the chest sinks.
- **What the films sent back**: **a beam runs an image's Y along itself and its X across** (ror's `render/beams.rs`,
  checked on a lit beam): the rays' sprite (`light_ray.png`, falloff in its Y) fades along a beam, so as a halo it drew
  a lit panel with hard edges; the soft sprite wrapped along it drew rows. The halo is its own picture, a soft bell in
  its X and nothing in its Y (`halo.png`, 256 x 16). The ping at the column's growth covered the floor: it grows by
  the growth's root. **Round 2** (the user): "why that many echoes on the floor when appears and opens? Why not just one
  centered", and they were "rotated wrong compared to the ones more to the middle of the chest": two pings on landing,
  one on the purchase, one every 0.45 s through the rattle and one on the pop, each born anywhere in a 4-stud flat part
  (an emitter sends from anywhere in its part's box) and turned to the chest while chestFx's rings stand square to the
  world. Now one on landing and one every 1.9 s while it waits, all out of one Attachment at its foot, unturned as the
  chest's rings are. Its foot pulled up into the sky as it went read wrong: it thins away whole. ror draws a BillboardGui only with `ROR_RUR` at the rur checkout
  (`~/.local/share/roblox-tools/roblox-ui-renderer`) and `RUR_ROBLOX_CONTENT` set.
- **Its tag** (ChestsController): plain words with a dark outline, no plate, over the chest on the screen at any tilt
  (`StudsOffset` is along the camera's up: the chest's round reach from its middle, `SizeOffset` 0.5 putting the tag's
  foot there), shown within 34 studs of the player. Never the chest's rarity (the user, round 2).
- **Open**: unseen by the user in a match; its sounds are borrowed (`SiegePrize` and `HuntChestRise` as it lands,
  its grade's `KnockCue` (`ChestKnock`) as each of a nudge's two knocks lands (0.165 and 0.465 s in, 0.08 s apart at least
  across chests, as chestFx's rattle), `GoldPack` and the coins' clinks as it is bought, its grade's build, `HuntChestOpen`,
  `HuntChestSink`) until a sound round.

## 99. Kill All The Monsters: the mummies' moves, a falcon's dive, a guard's charge, a cursed orb and a stamp (built 2026-12-14, seen in ror on stand-ins, unplayed)

The mummies' reworked uniques (PlanEnemies.md 4), in `Client/Utils/mummyFx` (the house sprites, built in code) timed
by `Client/Utils/mummyMoves` off each body's warning, which now names its caster. Filmed through the real modules on
stand-in bodies: `Assets/effects/mummy/preview.sh [dive|dive_slow|charge|charge_slow|cast|stomp]`.

- **The dive**: the body itself carries most of it (reared nose up, then head first in a corkscrew, crumpled on the
  floor, wobbling dazed, leaned into its climb). The slam: gold bars and sparks on the first frame, the floor thrown
  flat round it (`ring`: eight throws on one holder, since one emitter's spread is a cone), sand heaved, grains, and
  feathers shaken loose a beat later; three gold stars turning round the head through the stun; sand and feathers
  blown out as it climbs. The ground warning's own strike lands on top in the game.
- **The charge**: sand and grit kicked back each 0.06 s of the run with sparks off the lid's foot and wind streaking
  back, then a plume thrown on ahead, a fan of sparks and a flat ring at the skid.
- **The cast**: the curse gathered on the staff's crystal through the wind-up (the user: "the cast has no buildup"):
  the house's gather (the crossbow's numbers: unturned motes and thin streaks squashed -3, both born on a sphere's
  surface flying in, `LockedToPart`, a life of its radius over their speed), crackles
  and a glow growing with t^2 and trembling harder as it fills, its size written in steps; its host follows the
  Staff bone (at the grip, upright; the crystals 2.2 over it, read off the real rig in Studio). **An emitter on a part
  fills its volume**: the glow on the charge's sphere floated anywhere in it until it moved onto an attachment at its
  middle. Then a flash at the staff, an orb flown in an arc (a blue core and halo riding it, blue and indigo pixels
  falling off behind), then curse fire: bars and pixels on the first frame, blue flames, a flat ring in the curse's
  colour, dark smoke after, and flames left burning over the circle for 1.3 s. **Fully additive, the core summed to
  white over the sky**: half lit keeps its blue.
- **The stamp**: granite chips knocked up and falling hard, a granite ring and a sand ring thrown flat. **Grey dust on
  sand only reads near solid** (0.7 here, the sand ring's 0.45).
- **Sent back once: every pixel was turned** (the user: "the squashed lines are not correctly oriented"). The kit's
  emitter helper gave every emitter a random `Rotation`, so its streaks (`VelocityParallel`) stood crooked off their
  flight and its pixels spun, against section 30 ("a pixel is never turned") and section 25 (a streak's picture lies
  along its flight). Now only the soft puffs turn. ror cannot show this (section 25): copy a shipped kit's numbers.
- What it costs: bursts through `fxBudget`; the orb's and the curse fire's emitters have a `Rate` and are pooled (8
  each), so a crowd of priests draws at most 8 orbs at once.
- **The Colossus's throw** (2026-12-16, filmed in ror through the real modules on a 2x stand-in whose right arm follows
  the clip: `preview.sh throw|throw_slow`, the rock its local build, Models.md 108): at the clip's smash its fist breaks
  the floor (granite chips, the flat rings, sand, teal pixels out of the break and the floor broken up round it in its
  own colour by `brokenFloor`); the rock rides the fist on the clip's own arm (`colossusThrow.TRACK`, drawn only where
  the body is animated), sand poured off it as it comes out, its seams beating open on a quickening beat and its
  light growing (the squared share of the way to the release); each foot of the stride stamps dust; at the release a
  teal flash and pixels, and a trail on the rock's heart (grit falling, sand, teal pixels); it tumbles forward on its
  arc and lands on its foot as the wind-up ends: its plates thrown off their lines (the meteor's way, two low bounces),
  teal bars and pixels, chips, the rings, sand, and the floor broken up 0.75 of the warning out. A Colossus killed
  holding it drops it apart where it is; one already thrown flies on. At most 4 rocks out. **Silent until its sound
  round**: the body's own Attack voice still plays on the wind-up.
- **The whole throw on film** (`Assets/effects/mummy/throw_film.sh`, 2026-12-16, after the user asked for "a complete
  video with the animation, model, effects"): the uploaded Colossus rig and its clips (`fetch_rig.py`, the shop shows'
  fetcher), mummies round the player on their own rigs in their Idle, the ground warning by the real
  TelegraphController, the rock and its effects by the real `mummyMoves` and `mummyFx`, and the player thrown up as
  the attack's `KnockUp` throws them; over the shoulder and from the side, into `preview/throw_full.mp4`. Two traps:
  - **A rig stands only when its Root bone carries the world frame** (`Root.Transform = (part.CFrame * Root.CFrame):
    Inverse() * world`, rewritten every frame after the Animator, as `RangeController/Rigs` does): moving the model by
    its pivot laid every mummy on its side.
  - **ror now lays a Top-face Texture with only its V the other way to the engine** (its U as the engine's): the
    telegraph preview's half turn (made for an older ror, `Assets/effects/telegraphs/README.md`) mirrors each piece's
    slice side to side, so a circle cut in strips drew as a disc between two crescents (the "square" or torn warning).
    The film flips the pictures top to bottom and rewrites only V (`-(depth) - offset`), again whenever a piece
    grows. The telegraph preview still turns both and tears today's warnings the same way.

## 100. Kill All The Monsters: the way to a rest's pod, arrows on the floor (built 2026-12-14, played in the Game place)

The user: players who do not find the pod's prompts wait out the rest thinking the game is stuck; "arrows on the
floor from the player to the pod ... and an arrow on top of the refuse and the entrance", "the most satisfying and
juicier it can be". The marks over the door and the lever are edge marks (UI.md, "Edge marks"); the floor is
`Client/Utils/podGuide`, after Last Wave's trail (section 28), made by `PodController` for this player's own pod and
shown while the choice is open and they stand free.

- **One picture an arrow** (the floor-mark rule): `Assets/effects/podguide/guide_arrow.py`, a chevron 3.2 studs
  across in the warnings' language (white-hot rim, dark stroke outside, glow over a wash; its arms are too thin for
  a whole tile, so none), on one Texture tinted the EXTRACT card's green past 1 (1.35 at rest).
- **The way**: straight from the player to the ramp's foot (7 studs out from the pod's middle) when that line clears
  the pod by 5.4, else round it on a circle of 7 on the player's side from where their line leaves it (its tangent).
  An arrow every 3.4 studs, at most 10, each at its own distance from the ramp, so the trail stays put while it is
  walked; the one at the ramp faces the door, the ones within 5 studs of it turn part way. Spots ease (0.08 s) as
  the way swings, each cast onto the floor again once it has moved 0.3.
- **Juice**: dealt out from the player's end 0.05 s apart, each landing as a warning lands (30% too big and white-hot,
  settling into its green by 0.26 s) on a `Deal` climbing a step each; a light runs down it toward the pod every
  1.15 s, each arrow in turn hopping 0.45 up, swelling 16% and whitening; an arrow walked past is picked up (rising
  2.2, swelling, white, gone in 0.32 s, six glowing pixels) on a `Tick` a whole tone higher each in a run; sitting in
  the pod pours what is left in at its door, nearest first, a tick a whole tone up each and pixels on the last; let
  go (sent back, the rest over), it shrinks and fades where it lies.
- What it costs: at most 10 flat parts pooled across rests, written only when a value moves a step (`BulkMoveTo` for
  the moves; an arrow eased onto its spot stands on it, so one at rest is not written: the light's hops are what
  move, 135 CFrame writes a second for 9 arrows at 240 fps in Studio), one PreRender (`podGuide`) only while a trail or a leaving arrow is out, bursts through `fxBudget`.
- Seen: in a Game place playtest from above (round the pod from behind, picked up step by step as the player walked
  in). Not yet heard or judged by the user; the pour is rarely seen (the player is at the door when they sit).

## 101. Kill All The Monsters: the drop pod's launch out of the lobby, and every fire in the house fire (built 2026-12-14, seen in ror, unplayed)

The user: "The vfx of the pod going out of the lobby to the planet (the little fire) doesn't really seems to be in our
style, check if other vfx have these problems and fix them. Make sure its the most satisfying and juicier it can be."
The launch's fire was one emitter of the `soft` glow, turned at random, tinted orange: a smear of round blobs, the
"coloured puff" section 88 had already sent back. Films, before beside after: `Assets/effects/dropbay/preview/`
(`preview.sh`: `bay` from the hall, `ride` as its rider sees it, `slow` and `ride_slow` its ignition at a quarter
speed, each `_before` as it was; the rider's camera is `ride_camera.py`'s track: **ror films the camera it is given,
never one a script moves**), `upgradepod/preview/before_land` and `land`, `meteor/preview/before_land` and `land`.

- **One fire for every kit**: `GlobalClient/Utils/houseFire` (moved out of `upgradePodFx`, so the lobby has it too)
  dresses an emitter a kit made: `Tongue` (fire pixels growing, then cooling as they shrink away), `Shade` (its unlit
  deep twin, run at about half), `Body` (a blast's ball of big pixels cooling to the ember while solid), `Soot`, and
  `LATE_RAMP` for fire shed away from its source (yellow first: a dense pour of fresh pixels all white-hot on one frame
  bloomed into one white ball, the belch's first take). `Colors` / `Shades` repaint it (the Mummy's blue curse).
- **The launch** (`DropBayController/Launch`, made for a place the first time it leaves): steam hissing out round its
  foot and sparks dripping off its bells as it charges; steam rolled out along the floor as the leaves let go; on the
  bells' ignition a white-hot heart, long bars, a square ring of fire, fire flung out and down, thick streaks, its light
  flashing (0.55, settling to 0.3: 0.8 with the hatch's washed its own hull pale) and the hatch lit from under; the jet
  (house fire locked to the pod, a small half-light heart in its mouth: bigger and wholly light it was a glowing ball);
  a tail of fire, its twin, soot and embers laid along the way it came from a box stretched over each frame's fall,
  a piece every so many studs (the Fireball's tail, so it is unbroken at any speed), and its ribbon; once its top is
  through the hatch, fire pouring up out of the hole for 0.35 s, then one cloud of soot rolling up out of it with its
  last embers. The user, on the first take: smoke "going out again and again even though the pods are already left"
  (soot a second through 2.4 s): a hole smokes once.
- **Cut from it**: shock rings as it falls (the rider looks straight down the fall, and rings left behind crossed the
  screen edge-on as bars), and a square ring of steam on the floor (it painted a pale square round the pod).
- **The same fault elsewhere, fixed**: the upgrade pod's shield blaze (worn by the match's drop pod, the Gem Drill and
  the Crystal Siege as they fall; the drop pod's lift-off blaze is turned over to pour down out of its bells), the
  meteor's fire tail (the carrier every thing from orbit falls on: meteors, both pods, the Gem Drill, the Crusher, the
  Siege; denser now, 130 a second scattered at 2 to 7, so the pixels close up at 270 studs a second), the meteor's
  landing fireball (`Body`, which the pods' landings use too; the user, on the first take: "less effects ... the
  explosion before was bigger": the puff cloud had filled more of the sky, so the ball grew to a 12-stud reach with 24
  pixels and 11 deep ones and took section 51's afterglow and pops, `FireGlow` and `FirePops`), and the Mummy's curse flames (`CurseFlame`, `Linger`)
  were coloured puffs: now the house fire. The Crusher's cyan thrust pixels spun: no longer (a pixel is never turned).
- **The puff's sheet**: every code-built kit drew the `puff` sprite without its 2x2 sheet (four balls a particle: the
  meteor's and the pods' smoke trails were chains of beads). Each kit's emitter maker now calls `houseFire.Sheet` for
  it (hunt, boulder run, potato, crusher, mummy, chest, gem drill, treasure, reach, totem, meteor, upgrade pod). Of the
  generated kits only the Lich's two smokes lacked it (`ray_hit`, `ray_mark`); `lich_effects.luau` is regenerated and
  still to be run into both places.
- **Smoke draws behind what shares its place** (2026-12-20, the tutorial's meteor: its trail and fire went on and off
  frame to frame under its smoke): two emitters at one point with the same `ZOffset` are sorted in no fixed order, so
  `houseFire.Sheet` sets every puff to `houseFire.SMOKE_BEHIND` (-0.6), and a kit that wants one in front sets its own
  after it. Big puffs need more (the meteor's trailing smoke is -2, its giant in the tutorial that times its size).
- **Left as they were**: tumbling pieces that are objects, not light (the chest's fountain and confetti, the hunt's
  clods, the Crusher's dizzy stars), and the bay's blue light shaft.

Open: not played in Studio (a playtest of another session's held the Lobby's Studio), not under the lobby's own sky,
not seen by the user.

## 102. Kill All The Monsters: the weapon pads (built 2026-12-15)

After SAMM's pad (`ui/SAMM/WeaponPad.png`), in our look: `Client/Utils/weaponPadShow`, filmed by
`Assets/effects/weaponpad/preview.sh` (`buy`: it comes up, is walked onto, fills, is bought, climbs and sinks; `row`:
every weapon on sale, with its sign).

- **The plate is its own model in the pods' make** (Models.md section 107), its lights tinted with the weapon's rarity.
  The first take was a plate of Parts with Neon edges, sent back ("make the vfx, ui, pod model and everything else in
  our style").
- **The weapon is the size it is held at** (round 3; at one length for all, the Eye Book was three times its own), its
  lowest point 1.5 studs up, in a small house fire, **its side always to the camera** (it sways 16 degrees: a gun turning
  all the way round is seen end on half the time), pixels of its rarity streaming into it off the four claws (what holds
  it up is seen to), a soft glow behind it in place of an outline (no Highlight).
- **Left alone it beckons** every 7 s: the rim's levels run in from the corners and as they meet the weapon jumps a
  little on a spring.
- Its prompt held, the three levels light one by one (each a flash easing back, the weapon hopping, the pods' strip cue a
  whole tone higher), then the deck drops with a kick of pixels. Bought, the weapon bursts and streaks into its buyer,
  its place empty 1.1 s; climbing, the old one spins and shrinks and the next pops out.
- **It comes up, moves and climbs in silence** (the user, 2026-12-16): it follows its player all match, so a cue on it
  coming up played as they walked. Only the hold, the purchase opening and the buy sound.
- **The sign is one word** (the user: "there is too much text"): OP! in the display face standing on a block of the
  rarity's deep tone, its face split white over the rarity's pale, leaning 4 degrees, with the house arrow under it.
- **A sign over a thing in the world is sized in studs, never in pixels of the screen** (round 3, the user: "its
  bothersome that the 'op' and the arrow scale with the camera distance ... they should feel optional"): a BillboardGui
  with an offset Size keeps its pixels as the camera goes back and so grows beside the thing. It is a SurfaceGui on an
  unseen board turned to the camera (a stud-sized BillboardGui keeps its strokes in pixels), over the weapon's measured
  top, hidden by what stands before it, gone past 36 studs.
- **A move is drawn in steps but kept whole** (the deck's drop): rounded to tenths as it was kept, a step of a fast
  frame (240 a second) rounded to nothing and the deck never moved, while 60 a second hid it.
- **A burst's ring is the rarity's colour, flat on the floor and half clear**: wide and white it read as a blow's warning.
- **An attachment moved between two bursts of one frame throws both from where it ended**: the ring meant for the
  plate burst at the weapon's height. What bursts in another place has an attachment of its own.
- A film draws a gui in the world only with `RUR_HOME` (or `ROR_RUR`) set, and only one enabled on its first frame.

## 103. Kill All The Monsters: the Web of Fortune's camera and its sale (built 2026-12-15)

The user: the camera "should slightly turn towards the selected weapon ... and do some effects (with the camera, and
with other things if needed) with it while is being opened". `BlackMarketController/Lens` (Architecture.md, The black
market) and `Cocoon`'s build and bursts.

- **The pick**: the look turns 20% of the way to the cocoon, the eye steps 8% of its way aside and 1.2 studs in, the
  lens shuts 2 degrees, on a spring (5.2 radians a second, damping 0.85: 95% in 0.72 s, past by under 1%). Hovered on
  and off at any rate it never goes past the turn. Measured in a Lobby playtest: 4.2 degrees on cocoon 1, at most
  17.5 degrees a second.
- **The sale** (`Timing`'s beats): up with the hauled cocoon (42% of the way, 3 studs in, 5 degrees shut), creeping
  1.2 studs and 1.5 degrees further toward the cut; a shake at her rear; **the cut** a shake (0.5), the lens knocked
  out (95 degrees a second into a fast spring: 3 degrees at Epic, 4.7 at Mythic) and the eye knocked back; the look
  down with the weapon into the hands; **the catch** a small shake and a knock in and down; back by `Timing.SOLD`. Every
  knock and shake by the weapon's grade (`Cocoon.Grade`: Uncommon 0.7, Epic 1, Mythic 1.6). Measured on an Uncommon:
  7.5 degrees and 54 at the most, the cut's knock 2.2 degrees.
- **The cocoon**: hauled, its light builds toward the cut in a fast pulse (to 55% of a flash) and its pixels leak out
  of it, more as the cut comes; cut, they burst out of it (30 by its grade), twice for a Legendary or a Mythic.
- **The restock**: the look goes 7 studs up into the roof and 4 degrees wider as she flings the old cocoons up (shakes
  at her fling and heave), and down again as the new drop. Played 2026-12-16: 13 degrees up and 64 at the most, 21
  degrees a second at the fastest. Its cards leave with their cocoons (Screen's `LEAVE`, one after another,
  `Timing.REEL_GAP` apart, shrinking and fading, out of the renderer under 6%) and the new six are dealt as hers come
  down (`Timing.SPIN - 0.9`); before, the new six replaced the old the moment she started, and waited at a speck.
- **A cocoon shows its weapon as its icon does** (the user, 2026-12-16: the Eye Book showed its back): turned by its
  picture frame (`GunPicture.OfGun`, which the icon was rendered from), centred on its visible parts, never by its
  Handle (a book's is its hinge, its cover on -Z). Measured over every gun: the book, the Fireball, Dice Cup, Potion
  Flask, Skull Staff and Boulder had been shown from behind (142 to 176 degrees off), the Minigun and Machine Gun 18
  off, the Spatula, Lightning Staff, Electric Guitar, Whip and Double Axe 25 to 35 off in their roll. One posed for
  its picture (`PictureView`) climbs as on its card (18 degrees), the rest 52.
- **Open**: nothing of it seen by eye: Studio's captures on this machine draw the UI over a blank world, so the camera
  and the cocoons were read as numbers.

## 104. Kill All The Monsters: the mission's giant drill, fed, broken down, welded back and bursting (built 2026-12-16, seen in ror, unplayed)

`Client/Utils/megaDrillShow` on section 90's rig as a giant (Models.md 112) and a `drillFx` kit of its own; filmed by
`Assets/effects/megadrill/preview.sh land|feed|down|join|burst|leave`. The first pass was handed over as done; the user asked "it doesn't need
more vfx / sounds?", and held to this file it did:

- **A burst at the middle of a big thing is inside it.** The breakdown threw the Gem Drill's wreck at the housing's middle: on a
  hull 18 studs wide nothing came out, and the worst moment of the mission was a colour change. A blow on a giant is thrown from its
  OUTSIDE, at several places one after another (three, 0.16 s apart), each left burning; its repair puts them out one by one.
- **A thing as wide as a house blasts at its corners**: the landing's one blast was lost under it. Four more round its skid, 0.05 s apart.
- **A plain Neon box is not an eruption**: the burst was `siegeFx.Pillar` ten studs wide. It is a thin core now in a geyser of fuel (bright and deep
  blocks on one flight, falling back as rain) with five blasts round the hole (`kit.Blast`: the house fire's ball and section 51's glow).
- **One emitter, several places in one frame** (CLAUDE.md): `drillFx` moved one copy, so of the landing's five places, the two stacks
  and the four hoppers the game would have drawn one, while ror drew all. `kitAt` gives each place of a frame a copy of its own, up to
  nine; the Gem Drill's power-on gains its second stack by it.
- Dust is never `siegeFx.Wave`: its squares are Neon, and grey Neon is a white ring.
- **A shake that lasts is one every 0.1 s, never one a frame**: the camera adds them up, so the wind-up shook with 7 at once at 60 fps and
  28 at 240. A film does not show it (its stand-in keeps the biggest).
- **A kit's bursts are built as each is first thrown** (`drillFx`'s `build`): five copies of the whole kit in a landing's frame were 140
  emitters, many of them another drill's. What is out on a thing that judders (a fire, its smoke) is not moved with it.
- **A player who joins is filmed too** (`preview.sh join`): where the hull burned was picked as it broke, so one who came in on it
  heard the fires and saw none.
- **It leaves by `skyExit`**, as the pods, the Gem Drill and the Crusher do: its fires go out, it shrinks to a speck over 0.45 s and
  twinkles, its smoke left behind. Each one's film is `preview.sh leave`, which must aim `Workspace.CurrentCamera` too: what is off that
  camera's screen is gone at once.
- **What counts pieces on a map counts the ones that found room**: a wall left the ring eight posts of twelve, and its repair, counted in
  twelfths, had them all green two thirds of the way. Films on the Baseplate have all twelve.

## 105. Kill All The Monsters: the studded voxel in place of the flat pixel, and the Minotaur in painted shapes (picked over six rounds of films, in the game 2026-12-17)

The user, on the film of a real run: "upload the entire new vfx of the minotaur and you can replace all the pixel vfx with the 2d
voxels". The rounds and their words: `Assets/effects/shaped/minotaur/README.md`.

### The voxel

- **Every loose `block` particle is a turning cube with a stud on each face**: a 64 frame sheet of one real cube, lit from one side in
  every frame. One rule says which, in two files that must stay the same: `GlobalClient/Utils/voxels.luau` (emitters built in code)
  and `Assets/effects/pistol/voxel.py` (the generator every kit draws through). Checked against each other over all 2,818 emitters
  of the place: the same but for rounding.
- **What stays a flat square**: what lies on the floor, a streak, a beam, a flash's heart (it stands still and is gone in a quarter of
  a second), a black one (the T-Rex's pupil), a thing that leaves by `skyExit`'s twinkle.
- **Four cubes, by the LightEmission the square was given**: a light, a tiny light (nearly all glow), fire, paint. One for all put
  the lights out (the Cauldron's circle). A ghost's wisp keeps its clearness; a solid one shrinks away at its end.
- **An emitter built in code**: `voxels.Dress(emitter)` on the line after its `Texture = BLOCK`. It dresses at the end of the
  frame's code, when the size and the light that decide are written. One CLONED in the frame its kit was built is dressed itself. A
  Size written later is multiplied by `voxels.Grown(emitter)`.
- **The engine plays a flipbook at 30 frames a second at most** (the docs say so; ror does not stop there). The films ran it at 34 to
  70, so the game would have turned the cubes at under half the pace that was liked: the sheet takes 18 degrees a frame now and
  runs at 18 to 30. `FlipbookBlendFrames` is off, or two turns are drawn through each other.
- **Section 30's "a pixel is never turned" is about the flat square.** A voxel's `Rotation` stays 0: turned on the screen, each
  would be lit from a side of its own. It turns in its sheet.
- Kits already in a place: `python3 tools/studio_mcp.py run game|lobby|afk Assets/effects/pistol/voxelize_place.luau --save` (run
  again, it finds nothing). The places' kits of before: `Assets/effects/shaped/before_voxels/`. **A model Rojo serves from a
  file is converted in its file** (`lune run Assets/effects/pistol/voxelize_files.luau "$PWD" <files>`): converted in the place
  only, Rojo put the show rooms' flat squares back (`Assets/models/Lobby/DressingRoom`, `Armoury`; found 2026-12-19).
- **A preview that swaps ids for local pictures** does it in a `task.defer`, after `voxels.Dress`, or it films flat squares.

### What the rounds taught (the user's words in the README)

- **Simple wins**: spikes with veins, cracks and lit edges were "too messy", "overworked"; ten close tones and a few soft dabs stayed.
- **A rework never throws less than what it replaces** ("the particles in general before seemed to be more"), and a new solid
  piece never stands in front of the smoke that was there ("almost non-existant"): the smoke is moved out past it.
- **What was liked is not redrawn in passing**: craters, slabs and bricks came back exactly as they were.
- **A floor mark is IN the floor**: dark char, embers only in the cut. Filled bright with an outline, it was a sticker.
- **A spike is widest above its foot**: a fifth of it goes under, or it looks set down on the floor (and on a wall).
- **A thing swapped for its hot twin snaps**: the twin is jointed over it and faded in.
- **Judge it from the player's own camera in a recorded run** (`ingame/README.md`): side films hid spikes in the lens, then smoke behind
  slabs. And then play it: only a playtest showed the horns lost as the body grew.

### The Minotaur

- `paintedShapes` (spikes, shards, arcs, the axe and its pieces): little painted models on `motorParts` joints, grown by their
  `SpecialMesh.Scale`. The kit is `Assets/effects/shaped/minotaur/make_kit.py --game`, its ids `assets.json` (`upload.py`).
- **A mesh that grows from its foot is uploaded as an EditableMesh** (`AssetService:CreateAssetAsync` from Studio, no FBX: an FBX is
  moved to its middle: Models.md 3). Read back, all 29 had every corner where the file has it.
- **New shapes come between the game's broken floor, never in its place**, and a thing that breaks on a blow breaks ON it (0.1 s).
- **The red hot horns are jointed to the worn ones** (`wornLooks`), so another hat grows none. A body that changes size has its
  pieces put on it again every few frames: looked for once, the hot pair was lost for the whole frenzy (a playtest showed it, no
  film could). They are looked for again on the frame they are lost.
- **Who lays many pieces asks `minotaurFx.IsNear` once, before it looks for the floor under each**: a Minotaur across the map cost
  some forty raycasts a blow for spikes nobody saw. Below High, `SpikeShare` of the spikes stand, never under half.
- The outline of a line warning has its corners mended (`floorWarning.IMAGES.Line`): every enemy's line shows it too.
- **Cost** (the recorded run, High, no monsters; the table is in the README): 19% more particles, 21% more drawn area, the modules'
  Luau 64 -> 87 us a frame, the worst frame the same. Other kits throw what they threw: a light's voxel is drawn 1.8 to 2.3 times
  the area, rock's about half. **Not measured on the phone.**

## 106. Kill All The Monsters: the disco, a mirror ball whose lamps throw the beams and whose mirrors light the floor (built 2026-12-17; seen in ror, its numbers read in an AFK playtest, not seen by an agent in Studio)

`AbuseController/Disco` (the beats) and `Disco/Ball` (the model's rig), films by `Assets/effects/disco/preview.sh`. All of it hangs on the
place holding `Models.Events.DiscoBall`: the Game place does not, and keeps the ball of Parts on the Boombox's beats.

- **Hung over the player it was never seen** (the camera looks down): it hangs 24 studs ahead in the view, 12.5 up, nearer where a wall is in
  the way. **Read where a thing lands on the screen with the HUD's panels in mind** (`WorldToViewportPoint` in a playtest): at 19 ahead and
  14.5 up it was exactly behind the AFK panel.
- **The mirrors' light is one picture** (`make_disco_lights.py`, squares in rings, bigger further out) on two sheets turning against each other:
  two writes a frame for some 300 lights. Each beam lands as a square pane of light on a floor found by one ray a frame, the feet in turn.
- **One beat drives everything** (`AbuseCore.DISCO_BEAT`): most of a turn on the beat and a little between, a dip, one gem colour flaring, the beat
  before the drop gathering. It arrives on a beat and lands ON the first drop.
- **What the first drop borrows is built during the fall** (`boomboxFx.WarmDrop`, one ring of 160 Beams a frame): all three in the landing's own
  frame were 4 ms on a PC. A frame of the disco is about 0.1 ms, a third of it its three rays (read in an AFK playtest; not on the phone).
- **What lies on the floor takes its height from a ray to the floor, never from the player's root**: off the root's height it rose with every
  jump (the user's, round 1). It is put on a new floor at once; only the ball eases there. `preview.sh jump` films it.
- A big square ring thrown level round the ball was a pane of glass in the air from the player's camera: taken out.
- A burst all round is a `Cylinder` emitter's surface, `Outward`; a wide `SpreadAngle` about one face went off to one side.


## 107. Kill All The Monsters: the tutorial's scan, a wave out over the field (built 2026-12-18; filmed in ror; run in a Studio playtest, its size and sound read, not seen there)

The user: "The scan should be a big shockwave, mostly like the scan for materials of Satisfactory." `TutorialController/
Scan` throws the dome kit's shell (section 89: `Models.Events.Dome`'s double-sided facets, its honeycomb, whole all
round and growing with the wave, and its climbing scanline) out from the caller as the commander raises it, with the Field's two floor
rings of house squares running with it and each crystal flickering as its front passes. Films in
`Assets/effects/tutorialscan/preview/` (`preview.sh moment|low`, stand-in crystals under the dusk light).

- **One speed, not eased**: eased out, it passed the lens at once and then crept far off for two seconds, reading as a
  wall standing still. At 100 studs a second the front travels, and the crystals light one after another as it reaches
  them (the floor rings `isSteady` on the same curve, `Scan.ReachAt`).
- **Light inside**: the shell darkened the whole sky from within at 0.55; at 0.74 the honeycomb carries it. Its foot is
  a Neon band burning white for the first fifth, then the crystals' violet, and it holds longest as the rest fades.
- **A rare moment**: the shell's `Size` is written as it grows (section 5's rule), on steps of 0.6 studs, its look in
  twentieths of its run.
- Its sound stands in from the Crystal Siege's wave (`Events/SiegeWave`) until the scan's own is made (Sounds.md 8).

## 108. Kill All The Monsters: the Mythic Chest's hell, its hole bursting and the fire it carries (built 2026-12-18; the hole filmed in ror, wired the same day)

The user, after playing the stall: "The mythic chest doesn't have its vfx when coming out? Also the mythic chest might
need special vfx just for it to go with its theme". The hole's kit (`Client/Utils/chestHoleFx`, in section 105's painted
shapes: the Minotaur's spike and tongue meshes in the hole's own pictures, `Assets/effects/chesthole`, its films and
`upload.py`) had been filmed and shown, then left with its pictures not uploaded and nothing calling it.

- **The hole** (`StallController/Pieces`: `RumbleHole`, `OpenHole`, `WhooshHole`, `CloseHole`): the floor rumbles for
  the stall's `CHEST_AFTER` (0.9 s: embers seeping up the lid's seams, its dust hopping) before every rise, the first
  after the stock and each one after a chest dived home; it bursts as the Rise starts (spikes up through the cracks
  between the slabs, tongues out of the pit, the floor's bricks thrown); fire licks up while it is open; the chest
  clearing the mouth is chased by a rush of flame (its Rise's `Launch`, its Dive's `Tuck`); it closes with dust and
  soot. A rumble with no burst a second after it was due (the stall packed up first) is let go, as everything is
  when the stall goes (`chestHoleFx.Stop`). Its shapes are fetched with the stall (`chestHoleFx.Assets`, in
  `warmStall`): one not fetched draws nothing on its first burst.
- **The chest carries its hell** (`ChestShow`): the hole's tongues breathed out of its mouth as it roars (5, 6 to 9
  studs), as it pops (7, 9 to 13) and a small breath with each good spat (2); soot and embers out of its seam at each
  lid's slam; cinders shed off each wing's fire stone (the wrist the fingers turn on) on every `Flap` of every clip, a
  wing an emitter of its own (section 5's one burst a frame); its ember lock smouldering studded embers the whole time
  it is up (`chestHoleFx.Smoulder`, 9 a second, left where they were shed, so it trails them as it flies: the user,
  "the chest should have the voxels particles"); its ember's light breathing (0.27, 0.07 at 0.8 Hz) and
  flared to 0.8 as it roars or pops, 0.5 as it slams (section 86).
- **Its opening is a grade of its own** (`chestFx`'s `MythicChest`, a step past the Legendary): gold, an ember's orange
  and its scales' crimson where the Legendary has gold and royal blue, its confetti its three accents. Its sound fields
  are empty: the Legendary's knock and tease were playing over the stall's own reviewed cues (Sounds.md, the stall).
- **The hole's film drew every ember as a round dot**: its preview swapped textures for local files in the frame an
  emitter was built, before `voxels.Dress` had turned it to its voxel sheet, so nothing was painted. It swaps in a
  `task.defer` now, after the dress, as section 105 says.
- **Round 2 (the user, 2026-12-19: "the most satisfying and juicier it can be")**: as it pops it throws its Gold (4
  waves of the rest's, `StallCore.ChestGold`) and 250 Gems (granted with the receipt) up out of its mouth in two
  fountains (`CoinsController.Throw`), their numbers over it for the buyer; the server tells the Gold first
  (`Stall.ChestPaid`) so the counter holds it back and counts it in coin by coin. A one-use ability comes out as its
  scene alone, 2.6 studs long (`Goods.Bare`; in the stand's vase until 2026-12-23), riding the chest in a relic's light and taken into the
  body as a relic is (`relicShow.PlayBody`), and only then does its copy fly to the hotbar (`AbilityController.Arrival`
  holds it off its slot). The goods' shafts were cut off in the air (a shaft stood `HOVER_UP` under its good): a riding
  good's shaft now stands on its ride's `Base`, the floor under the buyer for the two at the sides and the open box for
  the one over the middle, so none runs through the chest. Not seen in a playtest yet.
- **Round 3 (2026-12-23): its ten slabs are the drills' heaved floor** (122, `brokenRim`), hotter: the seams of its torn rock are alight in their own colour, down to the lava. The ground round its mouth, its plates
  and its bricks wear the lid's own material, read off the map: its painted studs matched no floor. `chestHoleFx`'s spikes come up in the plates' real gaps (`brokenRim.Gaps`), and its numbers are the hole's again (its seams
  were at 6 studs, the lid's edge is at 8: they had stayed at the first shaft's). It closes whole: the plates fall level and are the floor, the rest sinks. The ground steps behind it on both maps, so no crack is laid past the
  shaft on that side, and each loose piece looks for its own floor.

## 109. Kill All The Monsters: a chest's ward, the push off it, the circle no monster crosses and its low wall (built 2026-12-19; filmed in ror, played in Studio by probe)

The user: the crowd is thrown "the moment it is bought / found, not when it opens", and "see what I got in real time
without letting the enemies hit me ... I don't like a dome ... I don't want the player to feel disconnected from the
world", still damaging the enemies. `ChestsService.Ward` (an open dome, `domes.Set(..., isOpen)`: no monster walks in,
its floor walled; nothing hurts a player inside, `domes.Shelter`; shots and blows cross it, `domes.Around` skips it),
raised by every chest's opening: a bought or prompted map or boss chest (with the throw, moved from its pop), a hunt's
dug chest, the Crystal Siege's prizes (its dome's circle, from its burst). It stands until the last find has landed
(`RelicsCore.FOUND_HANG` and `FOUND_AROUND`, shared with relicShow) and falls with a soft shove. Drawn by
`Client/Utils/chestWard`; films `Assets/effects/chestward/preview.sh` (`wooden`, `slow`, `legendary`, `fall`, `above`,
`sand`, `siege`).

- **The circle is the warnings' circle with a shine of its own** (`Assets/effects/chestward/ward_pictures.py`, built on
  `make_telegraph_textures.py`: their rim and squares, a glow inward 2.1 times as wide; WardSmall under `LARGE_RADIUS`,
  WardLarge from it, sized by `IMAGE_FILL`, landing at their `POP_SCALE`, white-hot as `WHITE_HOT`), tinted 1.35 past
  its colour and breathing 18% more where a warning's outline pulses 1 to 1.35, in the chest's light (chestBeam's
  colours; the siege's own). How it got there (2026-12-19): a picture of its own in the warnings' language was "not the
  same as the telegraphs one"; the warnings' own was right but the user liked the first "more, it's shinier and the
  littler squares seem good". Filmed on the warnings, the shine did not show: **a warning's glow inward is covered by
  its fill within its first second, and its outline rests dimmer**; only the squares read. So the warnings took the
  squares (23 across the small shapes, 14 before; a second band a quarter in: `before_tiles/` keeps the old) and the
  ward kept the shine.
- **The push is the circle bursting out of the chest's feet**, white-hot, from a tenth of its size to 1.16 over 0.12 s
  (eased out) as the crowd is thrown, then settling as a warning lands; with it a white heart, long bars, thick
  streaks, flat dust and pixels thrown to hang on the edge, a light spreading as it dies. **A square ring racing out
  to it was a white plate**: the fat ring at 28 studs is a slab, the thin one a wide sheet over a round ward.
- **Standing**: its glow breathes, pixels rise off its rim, its last 0.8 s blink faster; a punch on it lights only
  where it lands (a flat flash, short streaks up over the puncher's legs, chips out): a whole-circle flare a punch
  never went out under a crowd.
- **A Cylinder emitter's axis follows its EmissionDirection** (ror's `SHAPE_FRAMES`, measured on the client): Top runs
  it along the part's X, Right and Left along its Z. A ring of particles round a part turned up takes Top; a Right one
  throws a ring standing on its edge (domeFx's `RimSparks` uses Right: unchecked).
- **In the game** (2026-12-19): ChestsController raises it on `ChestWarded` and steps it every frame (a hunt's or a
  siege's stands with no chest of its own); EnemiesController (`Tomb.Ward`, for its 200 locals) lights it where a melee
  punch lands, on the punch's own delay. Played in Studio by probe: a bought Legendary threw the 23 bodies within 13
  studs out at once, none came back in for its 7.9 s while 40 to 60 stood at its edge, and with god off the body took
  no damage until it fell. The press was sent as the prompt's request (`Chests.OpenChest`): a simulated F does not
  reach a Custom prompt. Its look was not seen in Studio (the capture drew the HUD alone).
- **A low wall stands up off its rim** (the user, 2026-12-19: "a lower thing barrier that comes out from the circle
  edges", after Ballarc's tutorial fence, section 29). Picked of three (`wall_pictures.py`; `preview/walls_compare.mp4`:
  a glass band of two square rows under a rail, a picket fence of posts with square caps, and **Rising**: the warnings'
  squares climbing off a white-hot foot, smaller and fainter the higher, every other column half a step up, no top
  edge), 3.3 studs of art. **It is four Beams**, each a quarter circle (a cubic Bezier, handles 0.5523 of the radius,
  along each corner attachment's X; the width runs along their Y, up), riding one part: a true circle for 8 writes,
  where Ballarc's segments were a part and two SurfaceGuis every 2 studs. It slides up out of the floor in 5 steps over
  0.1 s as the circle lands (never stretched: its art keeps its size), takes the circle's colour, see-through and
  blink (its glow is the Beam's Brightness: a ColorSequence holds nothing past 1), grows with the circle as it falls
  and sinks back. A punch flashes it facing the puncher and throws a square ring over it, both kept to its height (at
  1.5 times it the flash stood over the wall as a white column).
  - **A Beam lays its picture's y axis along itself and its x across**, top at x = 0 (ror's `beams.rs`, checked on a
    render): the picture is drawn upright and saved turned.
  - **A Beam's picture wraps across its width**: the white foot bled onto the top edge as a thin line ("it should not
    have a line on the top"). Six clear texels over and under the art; the lower gutter sinks into the floor.
  - **A floor picture behind a see-through wall is drawn over its foot**: the circle's dark stroke, outside its rim,
    lay on the floor just behind the wall and painted a grey seam over the foot's white ("the little disconnection on
    the circle edge with the wall"). Standing the wall further in only darkened it (more of the circle behind it). The
    ward's circle lost the warnings' stroke (the wall is its edge; `ward_pictures.py`, the old ones kept as
    `...Stroked` in `ward_ids.json`), the wall stands 0.1 in on the white rim, and its foot's white runs 0.15 on down
    into the floor, so no soft edge is left at the circle's top. Close films: `preview.sh foot` and `footout`
    (`WALL=None` draws no wall, to tell whose a seam is).
  - Played in Studio by probe (`ChestsService.Ward` from the server): hidden under the floor (its top 0.4 under it),
    up with its art's foot on the circle's top, its corners on the 14-stud rim, the picture 8 times a quarter, in the
    Legendary's gold, sinking, grown 1.06 and 0.31 see-through a step into its fall. Not seen there (captures draw the
    HUD alone).
- Open: sounds (none yet).

## 110. Kill All The Monsters: what a thing out in the world is, a relic, an upgrade or a one-use ability (built 2026-12-19; filmed in ror, Word picked, unseen in Studio)

The user: "we need something so it can be told apart on the floor what they are when they are dropped or given from a
chest, an upgrade, relic or ability. Make some variances so I can choose from." `Client/Utils/kindMark` hangs the kind's
mark over a find (relicShow, from its reveal until it is taken: the Mythic Chest's relics and its abilities in their
vases) and over a relic lying on the floor (relicDrops, from its landing), with the lettered mark the squad screen's
cards wear (a gem, chevrons, a bolt: `itemKinds.LOOKS`' `Mark`, UI.md "the squad cards' kind marks and counts") in each
kind's colour (sand, cyan, orange: clear of the rarities, which still colour the thing and its shaft). Its looks
(`kindMark.Variant`), filmed by `Assets/effects/kinds/preview.sh [Word|Badge|BadgeWord|Orbit]`: **Word, the pick** (the
kind's word in the world's letters led by its mark: WorldWords, slams in, rides a wave, drops out); a chip that pops
with a ring and a flash and bobs; the chip over the word; three small marks circling. The rounds before in
`preview/Word_before` (with the shaft's halo) and `preview/Word_round1` (the first marks).

- **A chest's finds had a halo round their shaft the floor's relics had not**: a band of the colour 2.2 studs wide,
  which the user read as "a plane" and sent back. Their shaft is the core in its stroke now, as the floor's.
- **A label off the middle of the screen drifts sideways off its thing when raised in world space**
  (`StudsOffsetWorldSpace`, measured: 20 to 50 px at a camera looking 30 to 45 degrees down) **and more when pushed
  toward the camera along its axis** (`StudsOffset` Z: 2.5 studs, 35 to 100 px). Raised along the camera's up
  (`StudsOffset` Y) it stays over its thing. The marks are raised so and drawn `AlwaysOnTop`, so the thing's own shaft
  never cuts their letters; Orbit's marks circle in the world and stay depth-tested.
- **A picture that is lettered already leads the words as it is** (`WorldWords`' `LeadLettered`): the words' own ink
  copies and block round it would draw a second outline.
- **ror draws a BillboardGui only through rur**: without `ROR_RUR` (a roblox-ui-renderer checkout) every mark is left
  out and its log says "N GUIs not drawn". The atlas pages' ids are swapped for `Assets/ui/rendered/Pictures*.png`
  (a page uploaded again needs its new id there).
- **Every label over a thing is raised so** (the user's, 2026-12-19): the stall's chest tag, the upgrade pod's marker,
  the squadmates' health bars (`Overhead`, and the HUD's own bar's point, `healthBarPoint`, along the camera's up the
  same), the lobby's pad boards, head tags and the locker's title. A label may stand on a real point of its thing in
  world space (a chest's middle, a pad's top, a head's top) and only its rise over it is the camera's. The Crusher's
  count stays in world space: it is on the machine, in the gap under its hull, not over it.
- **A beam's ZOffset moves it along the camera's view axis too**: the finds' fan of rays, set back 1.2 studs to stand
  behind the relic, slid off it toward the screen's middle. It is not set back now; the relic's body hides it.
- Open: sounds (none yet); unseen in Studio.


## 111. Kill All The Monsters: the squad revived on the results, its bodies' breath and the blast that throws the crowd away (built 2026-12-19; filmed in ror on a recorded crowd, not yet picked, not in a place)

The user: the results' REVIVE "should kill all enemies" as Survive a Million Monkeys' does (its monkeys fly off the
map as the player comes back), "the most satisfying and juicier it can be", the whole squad up where each fell. The
server (MatchService's `ReviveSquad`, EnemiesService's `ReviveBlast`) holds the match still while every body is built
from its pile, and as each stands it goes off: a front out of it at `EnemiesCore.REVIVE_BLAST_SPEED` kills the crowd
(a boss, a prop and a treasure body spared), paid to that body's player, and the first blast lets the match go into a
beat of slow motion (`REVIVE_SLOW`). `Client/Utils/reviveBlastFx` draws it from the revive kit's templates (`Gather`,
`Charge`, `Blast`, `Burst`, `Front`, `Debris`: `Assets/effects/death/make_revive_effects_rbxmx.py`); reviveFx stands a
charged body with its breath instead of its usual burst; DownedController frames the held rebuild from high over the
crowd, keeps the world drained until the blast and floods the colour back on it. The film is
`Assets/effects/death/squad/` (its README): the take's real mummies posed round a pile, the game's modules on them.

- **The beats**: held and grey, the bricks rebuild the body (1.62 s); the breath (0.22 s: light pulled into the chest
  from all round, a thin square closing on the body to nothing, a three-frame glint, then dark); the blast (long bars,
  a white-hot heart in a bloom, a fat ring out to the crowd round it and a thin wave past it, rays, a fountain of pink
  voxels that rains back round the body, two rings climbing it); the crowd thrown away on the ragdoll as the front
  reaches it (`blasts.Add` laid wider as it rolls), in slow motion catching up; the camera glides back down behind the
  body only once they are in the air (`HELD_RETURN_AFTER`).
- **A camera inside the crowd sees nothing of it**: the down's usual rebuild framing (8.5 back, 8 up) had a mummy in the
  lens and the bodies thrown through it. From 15 back and 17 up the whole ring is seen go.
- **What the film sent back**: a fat ring 46 studs wide lies as a magenta slab (the wide one is a thin `frame`, the fat
  one stops at 17); a pink pool at every point of the front is a pink carpet (each a faint light pool now); a fountain
  thrown at 38 to 64 studs a second rises 48 studs and rains through the lens (20 to 30, under 11 studs); the blast's
  light at 0.8 turned every body and the floor round it pink (0.5).
- **A round head is built as a cube the size of the head seen** (the user's, on the first film: the bricks stood twice
  its width): an R6 Head part is 2 wide, so reviveFx cuts bricks from the box the head is drawn in (`boxOf`: a Head
  SpecialMesh at its Scale of the part's smallest side, an avatar's FileMesh head at `HEAD_DRAWN`, 1.2 of it), every
  rebuild and every pile, not the revive's alone. **Its plates are as thick as the torso's** (`plateOf`; the head's
  box rounded to whole plates of it): a scaled body's torso runs into MAX_CELLS and is cut in plates thicker than BRICK,
  and the head's looked thinner (the user's, on the next film). Every other part keeps its bricks: cutting the whole
  body from bigger bricks to match was sent back ("less parts in general... not what I asked"). **And they are its skin,
  studded**: dressed in the face and the head mesh's picture, they hid their studs (reviveFx's `wearOf` dresses no Head).
- **The body shows at reviveFx's MORPH_AT** (1.62 s into its build), not MORPH_AT + MORPH: the blast's
  `REVIVE_BLAST_AFTER` is that plus the breath.
- **In the Game place** (2026-12-19, picked): the six new templates added beside the six already there
  (`make_revive_effects_luau.py --only Gather,Charge,Blast,Burst,Front,Debris`, then `studio_mcp.py run game
  revive_effects_only.luau --save`). Played once solo (a crowd, the wipe, the console's `revive` under the results): the
  rebuild, the kills paid in coins, the treasure body spared and the match going on, read from the log; not seen
  (Studio drew no 3D out of sight).
- Open: its sounds (`Revive/Charge` and `Revive/Blast` are called and silent until made, Sounds.md 8); seen in a
  playtest, and with a squad of two or more.

## 112. Kill All The Monsters: a kill's shard, its type's model popped out of the body, hung and pulled in (built 2026-12-20; filmed in ror through the real code, not yet played)

`Client/Utils/shardDrops` (the flight), `Client/Utils/shardPieces` (each type's template and its pop), thrown by the
match's `MutationController` on `Mutation.EnergyDropped`, its chip counting each landing. It replaced a picture flown on
the screen from the kill into the chip: the shard is now the model the pictures are rendered from (Models.md 123), so
what flies is what the HUD shows.

- **As a kill's coins, a prize's beats** (section 16, UI.md 5j): born 2 studs over the body, thrown up 2.8 and out 2.6
  studs away from the player against drag (half in 0.1 s), then it HANGS near eye height, bobbing, spinning on its own
  upright axis (thrown fast, slowing), **winds up** over its last 0.16 s and **twinkles** (a flare riding it) as it is let
  go into `coinFlight`'s magnet, tumbling in. Shards dropped together hang on closing gaps (0.55 s, the last 0.5 s
  later), sorted a kind at a time, so a blast's land as a rattle and the chip counts each kind up. A boss's is thrown
  1.3x higher, hangs 0.35 s longer and pops 1.8x as hard. 4.2 studs up was out of the top of the view close to a kill.
- **The pop is the type's colour**: a flash, studded voxels (`voxels.Dress`) and streaks, three emitters a type on one
  anchor, through `fxBudget`. The trails are the Gem's two (a white core in a glow of the type's colour), the wake its
  glints. **The landing has nothing of its own** (section 16's rule): the trail, the chip's tick and its sound.
- **Pooled a type** (`ObjectPooler`, two to start), at most 24 in the air (past it, it lands at once), moved with one
  `BulkMoveTo`, a landed one hidden `RETIRE` 0.25 s so its trail fades where it was. It runs at the match's
  `TimeScale` whatever the HUD does; a drop while the HUD is hidden, with REWARD FLIGHTS off or with no body lands at once.
- **Filmed**: `sh Assets/effects/shards/preview.sh [shoulder|close]` drives the real `shardDrops`, `shardPieces` and
  `coinFlight` (the boss Gems' stubs, a `DataCore` of the shard types alone) over a crowd of stand-ins: one kill a type,
  a blast of five, a boss's; `preview/shards_*.mp4`. Not played in Studio yet (2026-12-20: the Game Studio was in
  another session's tutorial playtest).

## 113. Kill All The Monsters: a pulse running out over the floor, one Part and two pictures (built 2026-12-21; filmed in ror, run in a Studio playtest, its look not seen there)

The user, on the tutorial's crystals: "The pulses that come out of the crystals and zombies on spawns are parts? We don't
really use that kind of effect for things, we use decals because a lot of parts can lag a lot." They were:
`siegeFx.Wave` stood 48 neon Parts a pulse and wrote the Size, CFrame and Transparency of each every frame, one pulse a
body coming up. Now each is **one flat Part with two Decals on its top** (`Assets/effects/pulses/`): the Crystal Siege's,
both missions' and the tutorial's all go through it, the call the same.

- **Two pictures in the warnings' language** (`pulse_pictures.py`, on `make_telegraph_textures.py`): the front, a white
  rim with its light trailing in, and the squares torn off behind it, fewer and smaller the further back, a third of
  them deep. The rim goes out first and the squares are left lying a moment, so it breaks up instead of fading as a hoop.
- **One tint past 1 makes both tones**: behind the rim the pictures are drawn at half light, so the tint leaves the rim
  white-hot and the rest the pulse's colour, cooling as it runs (`HOT` to `COOL`).
- **Three widths (Fat, Mid, Thin), picked by thickness over radius**: a picture's rim grows with it, so a wide pulse
  takes a thin one. A fat one at 38 studs lay as a white slab, as section 111's did.
- **Written as little as it can be**: its Size a frame, its tint and its two see-throughs in 20 steps, its CFrame once.
- **Glints and chips are particles** (studded voxels, `fxBudget.Emit`, a set of emitters a colour, copies in turn), no
  more a Part each.
- **The beats**: a crystal letting go throws a tight white pulse and its own past it, with chips; a body's shard into
  the sand a small one with three chips off it; the field's anger a white one, then the violet front, and **every
  crystal it reaches answers with a pulse of its own**.
- **Cost** (`cost.sh`, ree, the stand's 240 bodies over 18 s, script alone): 0.90 ms a frame to 0.05, at most 290 Parts
  out to 8. In a Studio playtest at most 12 were seen out at once.
- The pictures are fetched as the client starts: a pulse is over sooner than they come in.

## 114. Kill All The Monsters: the way to a thing that changes, the crystal the tutorial asks for (built 2026-12-21; played in Studio)

The user: arrows on the player's feet toward the crystal GOOBER asks for, and "the crystal selected to shoot should
change depending on the player distance ... towards the camera". `TutorialController/Shoot` points, `Pick` chooses,
`Client/Utils/podGuide` (section 100) lays the arrows: `NewRound` for a thing with no door (the trail ends short of it
on the player's side), `Aim` to turn it onto another.

- **Nearest, by what the lens sees, with memory**: a crystal is picked well on the screen (0.8 of the lens's half
  width) and let go of only at its edge (0.97), 0.3 s after; another takes its place only when it is 6 studs or 18%
  nearer, and after 0.6 s. Every test wants its own band: the one with none (abreast of the body) flickered.
  `tools/lune/crystal_pick.luau` counts it over the dig's own field.
- **A trail that changes its end swings about the feet**: each arrow keeps its place in the row from the player and goes
  round by angle, the further ones later (55 ms to close two thirds, 9 ms more an arrow), so it whips. Eased straight
  from the old line to the new, it slides across the floor.
- **A mark over one of a field must stand over it**: a pinned edge mark slides along the band under the top bar toward the
  middle of the screen, and a tall crystal's top is in that band: it stood over its neighbour. `TSpec.IsUpright` holds
  it straight over the thing, under the band.
- **A shot's pellets are one blow only once they have all landed**: counted on the first, a blast over two crystals was
  the wrong one's. The blow is taken on the next step, the asked one's if any pellet found it.
- **Beats that call are 0.5 s apart**: a big crystal going white fills a third of the screen, and three at 0.36 s
  were close to a strobe.
- Films: `Assets/effects/crystalguide/preview.sh behind|above` (the real Field, Shoot, Pick and podGuide, the mark a gold
  block), and stills of the playtest beside them. It costs 0.008 ms a frame, 1.0 at its worst (the first trail made).
- **The arrows' floor leaves out what they lead to** (`Field.FloorParams`): crystals are in the arena, and an arrow by
  one climbed its rock.

## 115. Kill All The Monsters: the pod leaving the planet, a flight told with a pod that stands still (built 2026-12-21; filmed in ror through the real Escape, run in a Studio playtest)

The user, on the tutorial's scene 12: "It was supposed to see the player flying out of the earth, not the pod looking at
the earth, the pod should be shaking a little while the player is inside". It was a parked pod turning until the planet
stood in its window. Now `StationController/Climb`; films: `Assets/cinematics/space/film.sh [from] [to] [label]` (10 s
for 5 s of film; `preview/before.mp4`, `after.mp4`).

- **The pod stands still and the world goes by**: it must end where the next shot's camera, rider and light are, so the
  planet is what moves (its height 100 to 860 studs in 3.4 s, a planet of radius 984; its angle under the pod 76 to 36
  degrees, so it swings from under the floor to behind the hull) and everything shed is thrown down at the climb's own
  speed. It read as flight from the first film.
- **What says "leaving"**, in order of what it gave: the horizon coming into the frame as a curve; the pod coming up into
  the frame from under it (the last shot sent it out of the top of its own); shreds torn down past it; the fire under it.
- **Whose shot it is**: the door is turned to the lens (35 degrees, square again by the window), the visor shut and its
  glass cleared to 0.85. An open canopy hid them from above, and in space it is wrong.
- **Clouds over a pixel planet are flat white squares drawn out down their way** (`VelocityParallel`, Squash -1.6): the
  kits' round puffs were balloons over it, studded cubes were bricks. ZOffset -8 keeps them off the pod.
- **A burst on the frame of a cut is thinned to nothing**: `fxBudget` measures from the camera's Focus, still in the last
  place. Throw it on the second frame, under the cut's flash.
- **A picture that fills the frame on a cut must have been drawn before it**: fetched is not enough, the engine streams
  its full size only once it is on screen, and the planet opened as a purple blur for 2 s. `Planet.Ghost` draws it a
  thousandth of its size before the lens at 0.995 see-through under the scene before. Not yet seen sharp on the cut
  in Studio (its window was hidden by then: 2026-12-21).
- **A shake that is not a tremor**: smooth noise at 6 cycles a second (small) over a heave at 1.7 (twice as big) and a bump
  that rings down at uneven moments, about the pod's middle. The lens rides 0.45 of the heave and none of the rattle; the
  torso takes the heave 0.07 s late, the head 0.13, what is held 0.1. At the window it is about 0.1 studs in all, 2 px
  of 1080 a frame at the most.

## 116. Kill All The Monsters: the tutorial's beats answered, for a player with no patience (built 2026-12-21; played in Studio)

The user: "maintain the attention of any player, even tiktok players". Read off a run's log second by second: what is new
on the screen, what is won and not answered, what asks for attention twice at once. What was wrong was mostly silence:

- **A success written over in the frame it is won is not a success.** The server says WAVE CLEARED and BUY THE DOUBLE
  BARREL together, so the first wave's end was never seen. The goal is held done (green, ticked, its bar run full,
  0.55 s; a wave 0.95) and what comes next waits its turn (`Screens.Goal`'s `Done`), the lit card and GOOBER's line with it.
- **A scripted run starts no round, so nothing a round answers with happened**: no green edge and cue on a clear
  (`MatchController.GreetClear`), no music at all. Look for what hangs on the thing a script skips before making anything.
  The run's own track climbs by beat: 0.35, 0.55, 0.25 to shoot the crystal, 0.95 for the stand.
- **A wave's last kill is a boss's slow beat, shorter** (0.25 for 0.28 s; none for a wave GOOBER ended for them).
- **The same slam on every kill is noise, a bar filling is progress**: the count is written with a small swell, a part of
  the bar struck (`UI/SegmentBar`), the tick climbing. The stand's 18 s had nothing new between GOOBER's lines: the
  same bar is the Cannon's charge, struck every 3.6 s, and the crystals' anger runs out again at 9 s as the pours grow.
- **One thing owns each second**: a countdown's last three are struck, and tick, but not under the T-Rex's steps.
- **A stopped match never reaches the end of its own countdown** (the boss's intro pauses the clock a hair before): what
  ends with it was shown 14 s late, after the intro.
- **A gift that shows its price reads as a purchase**: the minigun's -9,000 flew off the Gold counter.

## 117. Kill All The Monsters: the Mini GOOBER's throws, a thing made in his head and three ways of landing (built 2026-12-21; the film liked, filmed again through the game's own code, unplayed)

Kit `GooberFx` (`Assets/effects/minigoober`, `preview.sh`: `front`, `close`, `self`), drawn by `GlobalClient/Utils/gooberFx`
under `EquipmentTricksController/Tricks/Service`; his act is Animations.md 72.

- **A thing thrown every few seconds is made where it is seen made**: the cap pops off in his own cyan and the thing comes up
  out of his head, held over it through the wind-up. It never appears in the air.
- **Each thing has one hue from its trail to its landing** (green, fire, gold), and his cyan is only the pop: from behind, the
  trail says which it is before it lands. The flat med kit is turned side on to its wearer's camera, or its cross is
  never seen.
- **A bought effect is not a small one's**: the med kit first landed as HEAL ALL's, whose rings and pool covered the floor every
  few seconds. `Mend` is that look at a body's size.
- **The bomb's shove is from its wearer, its damage from the bomb**: what stands between the two would be thrown at them.
- **The part is kept unseen while what it shed fades** (`LINGER`): destroyed as it lands, its trail went with it.
- Its lights fill with the kills and beat when due (`Local.Hold`), as the Phylactery's do: no bar, no number.

Open: silent until its sound round; the blast under the place's bloom; a wearer in first person (the thing comes in from the left).

## 118. Kill All The Monsters: the Collector Aura, a parade of toys that rides its player through a fight (built 2026-12-22; picked over three rounds of films, filmed again through the game's own code, unplayed)

The prize for the whole index: one of every page as a toy (T-Rex, zombie, Hot Potato, potion, Red Moon Idol, doom skull)
hopping round its wearer. `Assets/effects/index_aura` (`parade_films.sh` the films, `parade_game.sh` the game's own files),
drawn by `GlobalClient/Utils/toyParade`; Architecture.md has the wiring.

- **What lives on the floor leaves it for a fight.** The toys at the feet covered the ground warnings, the coins and the
  bodies; with a monster left they climb onto the player and throw nothing: no square, no light, no particle. Four ways were
  filmed (all riding, the T-Rex eating the rest and riding, him alone at the heels, a file behind): anything still on the floor stood
  in the warnings.
- **A thing ridden with sits at the body's edges** (a shoulder, the crown, the edges of the upper back, the belt), never the
  middle of the back nor the aim's side, and is turned outward or its own player sees only its tail.
- **A worn piece moves a seat, it never takes it** (the owner's Bravo set and Mini GOOBER left five of the six inside the T-Rex): each toy
  tries its places in order and sits ON what is worn there. `Seats` reads the worn boxes at the limb's rest pose; a piece whose one
  box is mostly air (a headset's aerial, a crown, wings) has finer ones in `Shapes`, made by `worn_shapes.py`: run it after a worn piece is
  made or remade, then `tools/lune/toyseats.luau` (every set and cosmetic; about 6 min).
- **A small one is cut again at the game's pixel, never the big one drawn smaller** (`voxel_toys.py`: a model's skin sampled into cubes of
  one pixel, its commonest tone a face): 8 a stud at both sizes, and a boss two studs tall still reads.
- **A model that looks like an enemy says TOY at a glance**: the zombie has a brass key in its back and stands on a round base.
- **A hop is asked its floor once, as it leaves** (one to four rays), never every frame; behind a runner the way walked is floor
  already. A toy in the way is pushed to one side, always the same one, or it flips across the runner.
- **An emitter moved to another part mid-film loses in ror's replay all it threw before** (the playback finds it by path): it stays
  on one part.

Open: silent until its sound round; its look under the places' light and bloom; its cost on the phone.

## 119. Kill All The Monsters: a vase that opens for what was bought in it (built 2026-12-23; the film approved, played in Studio at full speed and slowed)

The user: "the vase should open itself and give the player whats inside instead of giving the entire vase", then "the most satisfying and juicier it can
be". `Client/Utils/vaseOpen` (its `Tune` has every number), filmed by `Assets/effects/vaseopen` on the game's own file.

- **What was bought is the show, the vase is its stage**: it stays on its pad. Squeezed (0.12 s), the cap blown off end over end, the good up out of the
  mouth and grown to 2.2, stopped facing its buyer in a fan of light, a breath back, then pulled in. The cap lands on the next good, or ajar on a dark jar.
- **Nothing may cross the good while it hangs**: the cap flies over and behind it, its cubes are thrown wide and drawn behind it (`ZOffset`), the rings lie on
  the mouth. First cuts had all three in front of it.
- **Two landings within 0.15 s are heard as one**: the cap's time in the air (0.74) is set so it lands well before the good does.
- **A model handed to the UI is handed at its own size**: a picture that starts at a fixed scale jumps. Its size on the screen goes with it, and the model stays
  until the HUD has drawn, or a phone shows a gap of 0.04 s.
- **A thing refilled by a character's gesture is filled on its own clock**, set to that gesture: GOOBER may be busy, and the jar would stay empty under its cap.
- **What an opening throws is lent, never built at the buy** (`lendKit`, `returnKit`): 17 emitters and 13 beams are 1 ms on a PC, and cloning them costs the same as
  building them (1.15 against 1.12 ms), so a kit a colour is made as the stall is (`vaseOpen.Warm`) and goes back once drained. The buy's frame fell from 1 ms to
  0.22, most of it its sound; an opening is about 21 us a frame, a vase at rest 2 (it writes only its good's turn).

Open: its cost on the phone; nobody but the user has heard its sounds in the game.

## 120. Kill All The Monsters: a map's own crystals, shot down off the roof onto the crowd (built 2026-12-23; filmed in ror, played in Studio)

The user, of the Spider Cave: "replace the crystals on the map with ours ... have the effects and everything of the crystals ... make them be
destroyable", then "if the ones of the floor break then the ones of the ceiling should too". `Client/Utils/mapCrystalsShow` (drawing),
`MapCrystalsController` (cues, hum, shake), `MapCrystalsService` (what they do), `MapCrystalsCore` (a hung one's fall, timed alike on both
sides); films `Assets/effects/mapcrystals/preview.sh <built map.rbxm> <floor|hung|grow|chain>`, in the cave itself.

- **Nothing new was drawn**: the meteor shower's crystal and kit (87), in blue. Violet is the living crystal's alone (PlanMissions.md, "The
  roots"), so scenery is never taken for the mission. `meteorFx.Dress(true)` throws the crystal's layers from copies in `BLUE` until
  `Dress(false)`; what a crystal throws in its own `Step` is inside it too (a few pink glints were left in the first film).
- **`meteorPieces` grows a crystal out of any face** (`TCrystal.Up`, its turn's): a wall, a ledge, a roof. `Loosen` drops its prisms together, its
  rock holds; `Spend` leaves that rock dull; `DropShine` takes the climbing shine off (below High).
- **A hung one's end is its fall**: 0.28 s of the fuse's last moment (flicker, shake, chips raining), then the whole cluster down with its
  light in it, so the floor lights as it comes, a soft ribbon and glints left hanging, and a smash with the floor broken. In the first
  film its stages had thrown off all but one prism, and a sliver fell: a stage takes one of its five steps, no more.
- **Its light is the reward and the loss**: each is the light of its own corner (a lamp at its middle, 0.5 at rest: one on its rock lit only the
  rock), it gutters out over half a second and the corner stays dark until it grows back, in a wave out from the squad as the rest opens.
- Measured on a PC (2026-12-23): 39 standing or 39 broken, 9 to 12 ms a frame either way. Not measured on a phone.
- **Growing back, it pushes out of its rock** (`meteorPieces.Push`; the shower's own `Grow` shoots up on a bounce). The first one was sent back: "overshoot too
  much, they look cartoonish and don't really go out of their holes of the rock". Two faults, both read off the code: every prism slid straight up while it leans, so
  it never lined up with its socket, and the overshoot of a prism 18 studs tall lifted its foot out of the rock. Now the dull rock trembles and its light comes back up through it, then each
  prism, the shortest first and the tallest last, slides out **along its own lean** in two shoves (held by the rock, then through) and stops dead where it stands, crumbs of the
  rock falling at each shove, a flash and the ring for the last one alone. **What comes out of a hole never passes where it ends.**

## 121. Kill All The Monsters: drilling in through a cave's roof and away through its floor (built 2026-12-23; filmed in ror, played in Studio)

The user, for the Spider Queen's cave: a drill under each pod and GOOBER, "no holes", and **they leave down** (one drill, always moving the way it
points). `Client/Utils/bore` (the way: the roof's height over a point, the height by the time left, the dive), `boreFx` (what the rock throws),
`dropPodShow` and `upgradePodShow` (`Bore`, nil under a sky), `StallController/Cave` (GOOBER, on his own clips' travel). Films: `Assets/effects/bore/preview.sh <built map.rbxm> <pod|squad|upgrade>` and `scene.sh <map> <arrive|extract> <count>`
(the two scenes through the game's own shots).

- **Its weight is where it is held.** The way out of the rock is one curve with two holds in it (it bursts through, is held, gives, is held, tears free), then a plain
  fall, then the floor catches it: 110 studs a second to 11 in 0.05 s, chewed through for 0.3 s, and only then the slam of its foot. A pod that slid
  in at one speed was a lift. The dive has the same holds. No speed jumps, no step ever goes back up (checked in lune on roofs of 20 to 62).
- **Everything is thrown from the seam**: a collar of emitters lies on the face of the rock, as wide as the cutter, and runs only while a body is through it
  (its point past the face, its top not yet), so sparks, embers, grit, dust and stud chunks always come from where steel meets stone. The roof trickles
  and warms before it breaks. A crust of blocks is pushed out round the breach, hangs while the body passes, and drops as it is through: that hides the seam. Where the map keeps a hole (122) the hole's own slabs do it.
- **The rock is the map's**: chunks and slabs take the colour of the part that was drilled (a ray to it), never the meteor's brown.
- **No fire on what drilled**: the pod from orbit burns out of its roof as it cools; this one steams. The upgrade pod keeps its flames, as they say its cards are hot.
- **Leaving, the crater rises as it bites and falls back in once its roof is under**, on the frame it goes: with 1.5 studs more to sink, an empty ring stood there for a beat.
- **A pod's crater is left open before its door** (`OpenAt`): players walk out of it.
- **What pours is hot studded cubes, what a blow throws is streaks.** First all of it was streaks, thinned to needles so as not to be planks up close, 170 a second and pulled down hard:
  "the little sparks don't go with our style" (44 at once from below drew a lens star; embers so small they were round dots). Then all of it was cubes: "but we use squashed lines too, no? Why
  you removed them entirely?" **A streak that looks wrong is put right (thick, few, gone in flight: 69), never taken out.**
  - Cubes: voxels (105), 2.6 and 1.9 at birth, each its own size by a third. `LightEmission` 0.5, under `voxels`' LIT: the crisp fire cube, as a light's wide halo rounds a cube into a ball
    from afar. Off the floor 0.58 the size (`FLOOR_SIZE`): the roof is seen from 40 studs, the floor from 10, where one was as big as a head.
  - Streaks: 14 as the point breaks through or bites, 9 each time the rock gives, which `Grind` reads off the body's own speed (`gave`: held, then lurching on), the same for the pods and GOOBER
    at 24 to 144 frames a second. Off the floor 0.38 the size, shorter and golder: a long white one past the lens is a plank.
- **The collar is a Disc's rim (77).** It was a Cylinder's surface: on the client that threw everything from two ends of one line, half of it into the rock. It passed for a ring in ror's films and
  in play; a burst stopped in Studio (`boreFx.Step(0.03)` after a tenth of a second) showed it at once. **A new shaped emitter is looked at stopped, from under it.**
- **A pod's first showing can be blank white**: every piece's glow is on in the file (EmissiveStrength 1 under its map), so until the map is in, all of it glows. The cave's
  models are fetched as the map comes in (`warmAssets`' `Cave`).
- **Its sounds** (Sounds.md 8, "The cave's drills and crystals"): `BoreIn` breaks the roof 0.65 s in, `BoreLand` bites as it starts and slams 0.34 s in, `BoreOut` runs the
  whole dive: change a time in `bore` and its cue is made again. `BoreRide` (the old window shot's) is in the bank and played by nothing.

## 122. Kill All The Monsters: the holes the drills leave, as the Mythic Chest's (built 2026-12-23; filmed in ror, played in Studio)

After "they need to leave something in the floor and roof" the first answer was a mark on the rock (a picture of the cut, 121 as it was), sent back with the lift-off's
tunnel: "the thing on the floor and roof is not really in our style, I would want something like what the mythic chest does ... we need to make the pods go into a scripted
place ... they should be in front of the shop. For the tunnel ... you cannot just don't have it?" So: real holes, kept places, no tunnel.

- **The map keeps the places** (`<Map>.stall.json`'s `places`; `tools/maps/places.luau`, `bores.luau`): the pods before the shop, GOOBER under his hover place, five for the upgrade pod (`Pod.Spot` draws
  one of the three nearest the players, never the last again). **The pods have an arrangement for each size of squad** (`Pod3_1`: the first of three), evenly about the shop's middle line: with one arc of four, one player's pod
  stood at its side ("the one that I got is too much at the side"). Those places overlap, so their shafts are one under many Lids (`Arena.Bores`, the roof's in `Ceiling.Bores`), cut along every hole's edge: a hole
  hides the Lids over its square, and one of another size of squad under it is rock again in that frame (`shutOverlapping`). The bake, the server and every ray see plain rock. `arenaMap.PlaceOf(name)` hands
  them out and their floor, and the shop's, is held for the whole run. Fossil Dig keeps pods' places too (no roof, no holes; a rest's only: its arrival stays where its camera was made for).
- **The hole** (`Client/Utils/boreHoles`; `Assets/models/Events/BoreHole`, `make.sh` then `ship.sh`): one mesh, turned over for the roof. No lava: a bore wound with the drill's cuts going to a black floor
  (black Neon: anything lit came out grey). Its machine stands plugged in it: what lies on its legs', its ramp's or its four ways' ground stays down (`STANDING`), and as it goes the rest bursts.
- **Hot, then cold**: the glow map is where steel rubbed, over a colour map of the rock COLD, so `EmissiveTint` and `EmissiveStrength` cool it from amber to red to plain rock in 13 s. The rock is dark, so its strength is 14, not 1.
- **It is left**: the roof's for the run; the floor's stands open 6.5 s, then the broken floor falls back in (`Plug`) and the debris settles (0.4 studs at most): a wave is fought over it. Beside the
  horde (the upgrade pod) it fills in 0.35 s. Drilled again, it opens again.
- **Nobody stands on an open one** (the user, 2026-12-23: "it looks bad how they float"; its Lids stay solid, so a body over it stood on air): `Client/Utils/holeWalls` stands walls 9 studs high from
  the drill's bite as it leaves until the floor is back up, and first slides out this player's body if it is over it (it opened under them, or they flew in), to the nearest side that is not over another open hole. A machine
  standing in its hole has none. The Mythic Chest's hole has the same, from its burst until it is shut. `TimeController` hands it the body.
- **WHAT WAS THE MAP'S SURFACE KEEPS THE MAP'S OWN MATERIAL.** The first one had the floor's studs painted on it, as the chest's: "it doesn't go with the studs style of the surrounding parts, from the color
  to the studs". A painting never matches a `MaterialVariant` (its normal map, its light, its tile). The ground round the mouth, the slabs and the plug are MeshParts with no SurfaceAppearance, given the
  Lid's `Material`, `MaterialVariant` and `Color`: the studs run on with no seam (the variant lies along the part's own axes, so a slab's mesh is in its own frame, and the ring's part is a whole number of studs
  across about the grid). Only what was cut or torn is painted. The thrown chunks wear it too.
- **The lift-off is one move**: before the pods, down with them, then up over the hole this player's pod left, looking down into the black as it cools (`Shots`, `Timeline`'s `OVER`).
- **THE DEBRIS IS THE FLOOR HEAVED UP, NOT PIECES LAID ROUND A HOLE** (2026-12-23; the twelve even slabs sent back, with the chest's ten: "the debris around it looks bad"). They read as petals: one size, one tilt, even
  gaps, bevelled, lying ON the floor. One generator for both holes, `Assets/models/Events/BrokenRim/broken_rim.py` (a layout a hole: `pod`, `upgrade`, `robot`, `chest`), one behaviour, `Client/Utils/brokenRim`:
  - **Plates are cut along the stud lines and hinged at the floor on their far side**, so the studs run on up them, their edges step like broken bricks, and 2 to 3 studs of layered rock under the skin make a solid wedge down
    to the floor. **A plate is an EVEN number of studs each way**: a material's tile starts at its part's middle, so an odd one's are cut.
  - **WHAT GLOWS IS A THING WITH A SHAPE, NEVER A LINE** (2026-12-23). The one-pixel zigzags in the walls and the torn sides were sent back ("I don't feel that they go with our style"), and taking them out was wrong too ("I wanted
    them reworked"). Of four versions (seams between stones, crystals and hot chunks, one thick layer, stepped cracks; `BurstHole/versions/lines_2026-12-23`, sheet `Assets/effects/bore/preview/lines_sheet.png`) the user picked the second: at a drill's
    hole, and the chest's, **square chunks of rock still hot**, set in the plates' torn sides (`chunk`) and thrown out with the stones (`ember`, `StoneNN`); at a crystal's, **crystals** set in the wall and the torn sides (`lump`) and shot up out of the floor,
    the nearest first (`shard`, `ShardNN`). Each has a light side and a dark one, its glow falling fast by tone (`GLOW`) or the planes melt into one. A chunk all alight with a bright frame read as a cardboard box: half of it is cold crust, in square
    steps. The drill's level cuts stay: they are what the drill did. Under a roof the loose ones are not shown; as the hole fills all of them sink with the rest.
  - Three sizes: plates, mid bricks tipped against their feet, stones and grit sunk a little. **Nothing drawn along the floor**: cracks ran on from the mouth and round each plate's foot, and were sent back ("I don't like these lines"). Laid out by the machine: a pod's big ones on its three free sides, the upgrade pod's at its corners.
  - **A machine's ground is asked of every piece** (`TGround`: legs, door, ways up), its neighbours' too: a pod 16 studs off makes what lies on its ground give way as it lands. One standing askew turns its debris with it.
  - **Weight is a slump, not a spring**: a plate goes up over its throw, hangs, falls back onto its rubble and knocks twice, dust at the slam; loose ones fly on real arcs, two bounces; under a roof plates swing and hang, and nothing loose is shown.
    Every motion is worked out from the clock, so a slow frame lands where a fast one does.
  - Torn faces share ONE small strip (along and down, 8 pixels a stud) in the hole's own map, no picture a face. A perfectly flat mesh drew white offline (no height to be scaled by): a skin has a sliver inside its rock.
  - **A roof's dark tint is grey**: `SurfaceAppearance.Color` is over the glow too, and the old blue one turned the heat olive.
  - 45 parts and 1,806 triangles a pod's hole, 40 / 1,776 the upgrade pod's, 29 / 1,282 GOOBER's, 40 / 1,443 the chest's. Debris at rest is not worked out again (`brokenRim`'s `IsStill`), and `boreFx.Step` does its work once a frame however many of the machines call it. Not measured on a phone. Films: `scene.sh` and `chesthole/preview.sh`, `BEFORE=1` for the petals.

## 123. Kill All The Monsters: a hole anywhere in the cave, the giant drill's, a crystal's in the roof and one in the floor (built 2026-12-23; filmed in ror, played in Studio)

The user, moving the first two missions to the cave: "make sure the drill leaves a hole in the ceiling just like everything else and the meteor rain too (they should be mostly random)". The kept places (122) are cut
into the map as it is built; these are cut on each client as they open. Films: `Assets/effects/bore/holes.sh <built map.rbxm> <mega|socket|root>`; models `Assets/models/Events/BurstHole` (`burst_hole.py`, `ship.sh`, `put_burst.py`).

- **The rock is cut at run time** (`Client/Utils/rockCut`): the cave's slabs and ground cells all lie square to the world, so a hole is each box over its square hidden (`LocalTransparencyModifier`) and laid again as up to four strips in
  its own material. The server, every ray and every body still meet plain rock. A leaning part is never cut: keep the roof and the ground square. `lune run tools/lune/rockcut.luau "$PWD" <built map.rbxm>` sweeps it over a map
  (no rock left in the shaft, none missing round it, whole again once shut): run it after changing the map's roof or `rockCut`.
- **`boreHoles.Make(kind, at, isRoof, isFloor)` as the thing is warned, `BreakRoof` / `BreakFloor` as it comes**: between them its models are cloned and its strips made, a hole's share a frame, so the break only swaps them in.
  A floor's hole is moved to the nearest stud that puts its edges on the ground's cells (under 1.5 studs), or its studs would not run on. A smaller hole never takes a bigger one's place; one overlapped stays until the new one breaks, and
  goes under its burst. 36 are kept, the oldest closing first.
  **None stays for the run** (the user, 2026-12-25: a map full of holes looks bad, and a pod's is 1,806 triangles): 10 s after the floor is back, or after a roof's is cold, the hole, its rubble and its marks go at once, the first time they are off
  that player's screen (`viewEdges`; `boreHoles`' `clearOne`, one a frame, stepped by `TimeController` when what drilled is gone), and the rock is as it was. Never faded out: that would cost frames. The pods' places keep their model for the next rest. The T-Rex's dens stay, his scenes' own. Where it answers false (about one spot in forty) the burst is thrown on plain rock.
- **A roof of slabs is all steps, so the cut goes through them** (`rockCut`, 2026-12-23, after the first playtest): rock up to 9 studs lower is cut with it, a thin thing (a vine, a stalactite) however low, and where the rock beside the square is higher a `CutWall` shuts the gap.
  Only a big slab hanging lower still over its middle refuses it. **The cave has invisible slabs under its roof** (Matt's, 64.65 up): a raw ray stops on them, so the server took six studs of steps for a flat roof and sent the drill where the client could cut nothing. Every ray at a roof is `sightCast`.
- **The kinds**: `Mega` (12.2 studs each way, eight-sided: a square body in a round hole needs one 16 wide), `Gem` (the pods' hole under the Gem Drill), `Socket` (a crystal's, in the roof), `Root` (a giant crystal's, in the floor). **The two
  drills stand bare**: the crowd bites them from 7 to 12 studs, so nothing of the floor is up until they leave, only a hot seam round the skid. `Root` is shut to everybody from the moment it opens: under the crystal the floor is still solid.
- **What a crystal leaves is not what a drill leaves**: no cuts going round, but broken rock with more of the crystal set in it (122, what glows), and **its snapped roots left standing in it**. From 60 studs under it those are what is
  read, not the hole. Violet heat (`KINDS`' `Heat`), then dull: the colour map has the crystal gone out, and all of its violet is the glow map's.
- **Read from the floor, a roof's hole is made half again as big as what came out of it**: the first Socket, cut to its crystal, was a purple dot at 60 studs.
- **The wall is ONE picture round the hole** (twice round the giant's), a whole number of its pixels to a side and level: every groove and stone runs on round every corner (Models.md 135; `connected.py`: 0% ragged).
- `boreFx.Tear` (a crystal lets go of the roof), `Erupt` (one bursts out of the floor), `Swallow` (its root goes back down) open them with what they throw, in the crystal's look (`LOOKS`; `NewRunner(radius, "Crystal")` for a trickle). A
  runner throws by its radius: from 7 studs up, more, off the whole of the body's round, up to 2.2 times a pod's.
- **No square frame wider than a pod's** (27 studs): the same ring at 60, or lying under a crystal, read as a pane of glass. The big ones and the crystals throw none.
- Triangles and parts: Mega 1,862 / 54, Root 1,579 / 41, Socket 446 / 13. Under a roof the loose pieces are thrown away as the hole is made, not kept hidden. Not measured on a phone.

## 124. Kill All The Monsters: the giant drill in the cave, in through the roof and down to its next site (built 2026-12-23; filmed in ror, played in Studio)

"Guard the Drill" moved to the Spider Cave, and "make sure the drill leaves a hole in the ceiling just like everything else". `Client/Utils/drillBore` is the way of both drills that dig (the mission's giant,
`megaDrillShow`; the event's Gem Drill, `gemDrillShow`), nil under a sky, where they fall and lift off as before (90, 104). Numbers: `megaDrillTune.Bore`, `drillTune.Bore`, read by both sides. Films:
`Assets/effects/megadrill/cave.sh <built map.rbxm> <arrive|leave|gem|gemleave>`; curves checked by `tools/lune/drillbore.luau`.

- **It comes through twice.** Its string hangs out 13 studs under its skid, so the bit bursts out first, a small hole in a roof still whole, and a beat later the skid opens the roof (123, `Mega`). One break for
  50 studs of machine was a big pod; two say how big it is before it is seen.
- **The rock holds it by its hull alone.** It is taller than the room it falls in (50 studs under a roof of 55), so its mast is still in the hole as its bit meets the floor: once the hull is out nothing holds it and
  it drops. The hull takes 1.75 s in three shoves, each longer than the last and held between them; a pod's takes 1.05 with two.
- **Its weight is what the cave does**: the roof lets its dust go all over (`RoofDust`, round it and in front of the view), three times as thick for 0.4 s after each blow; the view shakes for as long as it
  grinds and never under 0.45 of a blow however far (`FAR`); at the slam the floor's dust rolls out from under it (`Slam`).
- **The string is the reason for each move**: it lands on it, winds it back up out of the floor before it digs, and full (its head is at the bottom by then) follows it down. Its legs let go on the bite.
- **What it digs is the floor it stands on** (`drillFx.SetRock`): brown earth thrown out of a blue cave was another map's. No meteor's crater or fire where its hole is.
- **Under a roof it comes only where it fits** (server, `Utils/roofSites`: roof with no step over 8 studs across its mouth, 45 studs of it, hull and four feet clear), worked out once a map, 160 nodes a frame. It may stand on one of the upgrade
  pod's places: that pod then comes to another. Never twice at one spot in a run; the next as far from its earlier holes as there is. Counted on the map itself (`tools/ree/roofsites.sh <built map>`): 189 spots for the giant
  in 14 areas of the cave, 2,204 for the Gem Drill. The hole it goes down is walled for the crowd until it has filled.
- Warned 5.2 s (3 under a sky) and gone 6.6 s after its burst (4.5): the Gem Drill 3.9 and 5.4.
- Sounds: `MegaBoreIn`, `MegaBoreLand`, `MegaBoreOut`, `DrillBoreIn`, `DrillBoreLand`, `DrillBoreOut` (`Assets/sounds/Review/CaveDrills/giant/`): in the game as my suggestion, not picked by the user yet. Change a time in
  `Bore` and its cue is made again.

## 125. Kill All The Monsters: the mission's giant crystals, bursting out of the cave's floor (built 2026-12-23; filmed in ror, played in Studio)

Break the Crystals moved to the Spider Cave, where nothing can fall: its six are rooted under the dig (PlanMissions.md, "The roots"), so they come up. `Client/Utils/rootCrystalShow` is all that is round one (its floor, its light, the last one's end), the
crystal is still `meteorPieces` and its hole `boreHoles`' `Root` (123). A map with a sky keeps the meteor (87). Films: `Assets/effects/missioncrystals/cave.sh <built map.rbxm> <rise|break|last>`, through the real `MissionsController/Kinds/Crystals`.

- **The warning is told by the floor itself, never by lines on it** (the user's, of the holes: "I don't like these lines"). The ground over it is cut (`rockCut`) into 49 blocks of 2 studs in its own material, lying where they were. Seven knocks from under lift them
  into a dome 4.4 studs high, each sooner and harder (2.35 s to 0.22 s before), each block its own height and turned out from the middle; between knocks they tremble. The light under them is seen in the gaps their turning opens. Pebbles jump round it at each knock. The enemies' circle stays as it is: it is the hitbox.
- **It draws breath**: over the last 0.16 s the dome sinks by half, then goes. Without it the burst was only the next knock.
- **The blocks that lifted are the blocks that fly**: thrown out from where each stood, the middle ones highest, so the floor is what was blown off. The first dome (2.7 studs) was lost behind the crowd's legs.
- **The crystal is DRIVEN, not grown** (`meteorPieces.Drive`: 120's push 2.3 times as fast, its rock coming up with it): the shortest prism first, the tallest last and hardest 0.6 s in, with a second wave and shake of its own. Each stops dead where it stands: what comes out of a hole never passes where it ends.
- **Rooted, it is fed**: for 1.1 s before each raise a light climbs out of the hole and up it, prism after prism (`meteorPieces.Surge`), and the hole glows again (`Rub`). One lamp does it all: under the dome, in the crystal, up it, and back down.
- **Broken, what is left goes down the hole, not away**: the light is held 0.18 s in the burst, then everything hanging there is drawn in (pixels off a ball, inward, gathering speed: negative `Drag`) after the rock dropping down the pit. A gush, the dark, and 1.8 s later the floor falls in.
  The server keeps its foot walled 3.4 s more (`PIT_SECONDS`), so nobody walks over the pit.
- **The last one ends all six**: as its burst passes each place one stood, a pillar of its light goes out there, and the roof sheds dust, grit and stones over the whole map, each spot as the burst is under it (its budget is asked at the floor's height: what falls is seen from below).
- **A kit whose owner goes away still has to be stepped**: the pit never filled in the first film, `boreFx` having been stepped only while a crystal stood. It is stepped 20 s past the last.
- In ror's two-pass films the last puffs under the roof hang there for good; the same emitter filmed alone lets them go. Look for it in Studio.
- **Where one may come** (`MissionsService/Kinds/Crystals`' `rootSpot`): on an even stud (the hole's edges on the ground's cells), level 8 studs each way, 17 from any place the map keeps. `lune run tools/lune/rootcrystals.luau "$PWD" <map.rbxm>` runs whole missions on the cave's own floor.
- Sounds: Sounds.md, "The giant crystals out of the floor".

## 126. Kill All The Monsters: the crystal rain, a roof that grows crystals and drops them (built 2026-12-23; filmed in ror, played in Studio)

The user: "the meteor rain can be changed by making crystals grow on the roof and making them fall, but these damage the player too, not like the others that you shoot." The meteor shower under a rock
roof (`bore.HasRoof`): the same event on the server (its blow, pay, fuse and counts), `Client/Utils/crystalRain` in place of the meteors, CRYSTAL RAIN on the HUD. Under a sky nothing changed. Films:
`Assets/effects/crystalrain/preview.sh <built map.rbxm> <one|onelow|mined|shower|up>`, `frames.sh` for a sheet of one.

- **Two clocks, one dodge.** `crystalRainTune`: a crystal is seen for `LEAD_SECONDS` (3.25: out of the rock 2.16, trembling 0.3 to 0.6, down 0.5 to 0.8 by the roof's height), the floor warns for the last `WARN_SECONDS` (1.8), as a
  meteor's does. Warned from its first tremble the dodge would have been free. `tools/lune/rain.luau` counts hits a shower on the real server file, meteors against rain on one map: standing still 6.6 -> 4.3, running 0.4 -> 0.2,
  circling 0.2 -> 1.0, dodging 0.3 or 0.9 s after the warning under 0.05 either way.
- **It comes in groups with a breath**: 2 to 4, a quarter of a second apart, 15 studs on from each other in a line or a ring, then a rest that gives back the time (a shower lasts as long, 11 s against 10.5). Four in a line, each a stage behind the last, are what
  makes the roof look alive; one every 0.8 s was a drip.
- **What the floor says before the warning**: sparks sift down off the whole of its rock (`DUST_FROM` to `DUST_TO` a second), with crumbs at the prisms' shoves. From eye height the roof is out of the picture: without them the first thing seen was the ring.
- **The growth is the map crystals' `Push`** (120), at its own pace, so their cue (`MapCrystalGrow`) fits to the frame. Its rock comes out of the roof first, over the wake.
- **It tears out whole, its rock with it**, and leaves `boreHoles`' Socket (123), hot violet, until it is cold and unseen (123). A plain one (1.2 times the size) comes point first and flies apart. **One to be mined turns over as it falls, its rock being the heavy end, and strikes standing**: the very
  `TCrystal` is handed to the event (`Take`), so nothing is swapped at the blow. With no body from the server it falls apart on its own.
- **Violet alone** (`Amethyst`): the shower's Frost is cyan and would be taken for the cave's own. A meteor's fire, scorch and black rock are out of its landing (`meteorFx.Smash`), and so are both square rings: at 16 studs a pale frame on the floor read as a pane.
- Cost: a plain one is kept and used again (`meteorPieces.Again`), its shine dropped below High; one BulkMoveTo with the standing ones; its light and dust are written on steps. Not measured on a phone.
- Sounds (Sounds.md 8, "The crystal rain"): `RainTear`, `RainSmash`, `RainStab` are new; growing and falling are the cave crystals'. The meteor's warning call is not played here: it is heard growing.

## 127. Kill All The Monsters: what has no drill smashing down through the cave's roof (built 2026-12-23; filmed in ror, played in Studio)

The Cursed Totem and the Hot Potato came out of a sky, 90 studs up and more: in the cave they slid through the rock with nothing where they passed it. `Client/Utils/roofBreak` is their way down
under a roof (nil under a sky: their old fall is untouched). Films: `Assets/effects/bore/falls.sh <built map.rbxm> <totem|potato>`. The Crystal Siege had one too, until
2026-12-24: it never comes to the cave (Architecture.md, "The Crystal Siege").

- **It is heavy, so it breaks through all at once**: no holds, no sparks pouring round it (that is a drill, 121). The rock over its place trickles and warms for 1.3 s, cracks aloud 1.1 s before, then in one frame the roof bursts, the thing is
  out at 34 studs a second and falls at 190, straight down. Down by the server's clock, so its landing, its warning and its damage are what they were.
- **Straight down, whatever its fall was before.** A slant through a hole is a body cutting its edge.
- **No fire from orbit on it**: the totem keeps its own trail, let out as it clears the rock.
- **The hole is by its width** (`boreHoles.Make`, 123): the totem a pod's (`Pod`), the potato GOOBER's (`Robot`).
  A smaller one is cut where a low slab hangs beside the place, and at worst GOOBER's: `Make` refuses a square with one in it, and a wide one asked for alone left no hole at all. So the server takes a place
  whose rock is of one height right across its hole first (`roofSites.IsEvenOver`), any other only when there is none.
- **The potato falls onto a head that runs**: the roof breaks over where its holder was as it began to crumble, and it leans in from there to wherever they are.
- Sounds are stand-ins from the Boulder Run (`BoulderCrack` as the rock cracks, `BoulderBurst` as it gives), over each one's own fall: not reviewed.


## 128. Kill All The Monsters: the Spider Queen's cave family's moves (built 2026-12-24; filmed in ror through the real client code, played in Studio)

Nine monsters, five makers (four for the moves, one for the sounds), one brief (`Assets/models/Enemies/Infested/INGAME.md`: how a creature is
built, what juice means here, the rules of performance). The shared kit is `Client/Utils/creatureFx` (the family's colours, its rock, its
lights, the shake, calls owed later); each kind's own is `crystalEyeFx`, `skullCrawlerFx`, `tickFx`, `crabFx`, `wormFx`, `walkerFx`, `silkLine`.

- **A creature's lit bursts are in its own light** (`creatureFx.LIGHTS`, the last argument of `Burst`; 2026-12-27, section 142): red cubes out of a
  body read as blood whatever threw them. The Burst Tick burns as the house fire, the Nest Walker is an egg's lantern light, the Cave Scorpion its violet
  shell, the Rock Worm the cave's stone, the Cart Crab gold off its iron, the Web Spinner silk. `Queen`, the red one, is the eye's ray and the Red Queen's light, never what comes off a body.
- **The film stage** (`Assets/effects/infested/README.md`): the REAL kind, warnings, rigs and clips, 3 seconds filmed in 3. Built once, before the
  makers needed it: it is why four of them could judge about fifteen moves in one evening. Its one fault cost the most: it gave a body's facing
  turned round to the game's (a body faces its CFrame's **ZVector**).
- **Beam** (Crystal Eye): light drawn into the eye, a breath of 0.1 s with nothing, then the beam strikes 7 studs out and rakes to its end in 0.17 s,
  fire thrown as it passes; the scorch cools to soot. Two ribbons, one charge, no slabs since 2026-12-31 (five firing were 80 draws); its scorch costs nothing to measure. Killed charging, its light blows up in its face.
- **A mine** (Burst Tick): a trap, its shell alone, dead still, with no light, ring or sound (the user, 2026-12-31; its ring and wave were most of what it cost a
  phone). Its warning comes up as somebody nears it.
- **What waits stands still until the player is in its prompt's reach** (the user, 2026-12-31, every graphics level): a weapon pad with no fire, a chest under a
  steady column, a map's crystals with no beat (`weaponPadShow`, `chestBeam`, `meteorPieces`' `IsSteady`). A new thing that waits for a player is built so.
- **Steel or flesh** (Cart Crab): shut, a hit is sparks, a ping and a faint flash; open, it glows from inside as a forge does and gushes gold light. A full white
  flash on a shrugged-off blow says it hurt: the kind's `Hurt` returning true makes the flash faint (`EnemiesController.onDamaged`).
- **The worm**: a ridge of cracking floor (one zigzag of single bars, 13 where there were 39: `wormFx.Ridge`), the rock boiling, the burst, then a collar of slabs. **Broken floor may not lie on the next warning**: the
  collar was 5 studs of big slabs held 2.4 s, and it hid the lunge's cone from whoever stood in it; now 4 studs, small, gone in 0.7 s. Seen only in
  Studio, never in a film from the side.
- **A throw needs a way out**: somebody standing still is the exact middle of a blow aimed at them, so it threw them straight up and back down inside the
  worm. Under a stud from the middle they go back the way they face (`EnemyAttacksService`'s `DEAD_ON`).
- **Silk** (`silkLine`): one line kit for the drag and the puppets, laid each frame between bones as posed, that whips out, tautens, sags and snaps.
  Who holds you is lit red through walls by its own Highlight (`SetGlow`), never a new one.
- **The player's right answer is louder than the monster's success**: a leaping skull shot in the air spins back the way the shot came; an egg popped
  rains shell; the Spinner cut down drops both puppets on their faces.
- **What a crowd of it costs** (PC, Studio, 740 of a wave's mix, all fighting): level with the mummies' (8 to 15 ms a frame for both by turns, the PC
  busy: run them back to back, twice, before believing a difference). Its own scripts 0.57 ms, most of it the Spinners' threads and the worms'
  trails, so `TEnemy.MostAlive` keeps the big ones few. The phone is not measured.

## 129. Kill All The Monsters: the dig's dinosaurs, a beak that sticks in the floor and a neck dropped on a line (built 2026-12-24; filmed in ror through the real kinds, played in Studio alone, not judged by the user)

`CreaturesController/Kinds/Pterodactyl` and `LongNeck` time them; `Client/Utils/pteroFx`, `longNeckFx` (its boulder too) draw them on the family's `dinoFx` (sand, bone, linen, the T-Rex's green)
and `creatureFx`'s parts. Films: `Assets/effects/dinos/film.sh <scene> <Kind> <seconds> '<camera>'` (its README), the best at `preview/<scene>/cut.mp4`; in Studio: `preview/studio/`.

- **What falls draws its own line**: a ribbon off the pick that outlives the fall stands from the sky to the floor as it lands, and shows where it came from to who was not looking up.
- **A thing stuck is told by the floor**: the cracks run on by a piece at each tug and shut only once it is loose, so how long is left to shoot it is read off the ground.
- **The right answer is the loudest**: killed stuck, 18 bars and 34 pixels against the landing's 14 and 14; a hit on the stuck skull throws green toward the shooter. **The floor does nothing new there** (the user: "there is not really a why the floor does this"): no crack, rock or sand, in picture or sound; its pick is still in it.
- **A blow on a line breaks the line in its first two frames** (the crack first, whole, then slabs up both sides, then sand thrown off both sides), never a circle at its end.
- **A swing's arc is drawn from a path baked off its clip** (`longneck_paths.py` -> `longNeckPaths`), not from the bone frame by frame: whole at any frame rate. Run it again after a change to TailSpin or NeckSlam.
- **A broken slab wears its floor's MaterialVariant** (`brokenFloor`'s `dress`, every crater in the game): in the floor's Color alone it came out as grey plastic on the Fossil Dig. Only Studio shows it.
- **A flash's light is the pale end of its ramp at 0.45**, not the green at 0.8: the arena's saturation (0.85) turned the whole floor green for its 0.09 s.
- **A kind is told when its warning is taken back** (`Cancelled`, from `TelegraphController.OnTakenBack`): thrown off its dive, the bird goes back to its flight.

## 130. Kill All The Monsters: the Crystal T-Rex's fight, crystals thrown off him, standing in the floor and dragged home (built 2026-12-24; filmed in ror through the real client code, not played in Studio, not judged by the user)

Code: `BossController/Crystal` (when and where, off his bones), `Client/Utils/crystalRexFx` (his effects), `crystalRexStones` (his loose crystals), `crystalRexLook` (armor, shine, heart), `crystalRexSounds` (one line a moment, a stand-in until his own cue is in the bank). What each move draws and
the film stage: `Assets/effects/crystalrex/README.md`.

- **He weighs what the T-Rex weighs**: his blows on the floor are `trexFx`'s (Stomp, Rise, Roar, footfalls, craters). What is his alone is crystal: it leaves him, lands, stands and comes back. No templates in the place: his kit is built in code (`dinoFx.NewThrower`), its emitters made as he first appears.
- **A beat's size is a copy, never a `Size` write** (performance/07: a MeshPart's Size write rebuilds the scene): the heart is up to 11 copies of one mesh 0.025 apart, one of them on the Chest bone and the rest parked. Its light is an `EmissiveStrength` on that loose part, in steps of 0.1.
- **Armor is one `Transparency` write a mesh, at the blow** (0 or 1; his cluster is rebuilt once), and by the server's state number for whoever is shown him late. The state waits 0.12 s, so the move that shows a break always comes before the silent change.
- **A thrown crystal's arc is its two ends, its seconds and what it falls at**, never a speed: it is on its spot when the server says so. It flies point first and stops with a third of it in the floor (its middle a sixth of its length out).
- **What hurts is unbroken on every device**: the rows stand whole at Low too (24 pieces of 165 triangles for a breath or a charge); only their dress is thinned.
- **A stream out of a mouth that sweeps is aimed at where the teeth will be as it gets there** (0.1 s on, by how the throat and its line moved since the last frame), and never led more than about 20 degrees: a jaw thrown open is no sweep, and the first film's stones flew off to the side.
- **A ring's sand goes at the ring's own speed as far as its reach**: 12 flat throws with no drag, so it is the telegraph's front for its whole life with nothing written a frame. `trexFx.Wave` under it (a point here and there, each with its pool of light) read as yellow spots.
- **Over the dusk's orange, a green light is yellow**: his lamp and flashes are (56, 222, 132), bluer than his crystal, at 0.45 at most. An ambush's heaves have no ring of their own: its warning is the only one on the floor.
- **On a floor of warnings only the warnings draw a shape**: his boss calls run `trexFx` bare (`SetBare`): no ring, wash, wave, no square front of a roar, no closing ring of a breath in, and its flash at most 0.4 over 28 studs (a pool as wide as a warning reads as one). What a kit draws later than its call (`Inhale`, `Roar`) takes "bare" as it is asked, not as it draws.
- **What is dragged crosses its line as the line lands**: the pull's crystals get to him within 0.65 s of the word (the server's own spread closed up by `TAKEN_CLOSER`), half way in 0.3 s, for lines that land at 0.25 s; at first the last ones crossed 0.4 s after their warning was gone.
- **ror lays a Top-face Texture as the engine does now** (seen on a calibration picture, 2026-12-24): a film that still flips the warnings' pictures or their offsets draws a cone cut in pieces torn and facing backwards (`dinos/film.sh`, `infested/film.sh` and `telegraphs/preview_telegraphs.luau` still do).

## 131. Kill All The Monsters: the breaker's ray, a struck tuning fork's note held on a crystal (built 2026-12-24; filmed in ror on the real dig, played in Studio alone)

Code: `Client/Utils/breakerRay` (the ray, the cracks), `breakerFrames` (its square frames), `breakerShow` (the beats round it). Films: `Assets/effects/breaker/preview.sh <land|open|last> <view>`, on the dig with `MAP=` (`place.luau`).

- **A ray is paint with a dark edge round a thin white heart.** The first one was pale, white and glowing in every layer, and read as a tangle of white squares. Now: a soft glow (`glowstrip`, uploaded), a dark blue
  band 1.24 times as wide with no light of its own, strong blue paint with none either, the heart 0.3 of it; only the strike's first frames are white from edge to edge (`Flash`).
- **It is long enough to be a ray**: with the fork's own 17 studs and the crystals' foot, 50 studs apart left 22 of ray; 64 leave 36.
- **Three strikes, each a step**: width 1.5, 2.8 and 4.8 studs, each jumping 80% over as it is struck, and after the last swelling to 7 while the crystal goes white. A hairline shows where the first will land.
- **Its reach is seen on the ground**: sand kicked up along its line at 130 studs a second, a strip of light under it, a ring at each end.
- **Sizes are written on a change, in steps** (its pixels, its rows' tiles, its frames); everything else is one `BulkMoveTo` a frame.
- **A walking body with an Animator has its joints put back every frame**: legs swung at PreRender never showed; they are written at PreSimulation (`bravoAllies.swingLegs`).

### Round 2: the charge (the user, 2026-12-24: "it needs more buildup and be more juicier", pointing at the tutorial's Orbital Cannon, the Freeze Ray and the Laser Cannon)

Round 1 was a hairline for three seconds and then a ray. What those rays have and it had not, now in `breakerCharge` (before a strike) and `breakerBlast` (what a strike throws):

- **Every strike is charged, and the last charge is the long one** (2, 1.8 and 3.1 s: `breakerTune.CHARGES`). A ball swells between the fork's tips on comets of light that spiral into it (parts with a Trail, lit from their second frame);
  lightning climbs the two prongs as up a lab's rods; a square frame opens across the aim at each click of the hammer (2, 3 and 5 clicks, closer and closer); the last one lifts pebbles off the floor, throws lightning into the sand and dims the view.
- **Between strikes the ray goes into the ball**: drawn down to a tenth in the first 40% of the next charge, so each strike is a jump from almost nothing. Held at full width, the second and third read as the same ray a little fatter.
- **A breath, then one white frame**: 0.13 s (0.26 s before the last) with the ray cut, the ball shrunk and dark blue, the frames dark, the fork's lamps out, its shiver stopped and the hum silent. Then the ray goes through the frames, which fly open.
- **Where it lands is as busy as where it leaves**: a stream thrown back (its own blue, the crystal's violet unlit among it, streaks, a jet along the ray), light out of the cracks, and the crystal losing prisms at each strike
  (`meteorPieces.MineTo`) and chunks that are small copies of its own prisms. Neon boxes for chunks read as bricks.
- **An emitter on a surface throws half of itself inside it**: the stream was unseen until it stood 1.5 studs off the face.
- **Lightning between two bars is hidden by the nearer one from the side**: its ends look out over the prongs, so it bows clear of them.
- **A texture code swaps as it runs is given to a film before it starts** (`breakerRay.BOLTS`): ror drew no lightning, the film's own swap being done once an instance.
- Measured in Studio on the user's PC with films rendering beside it: 6.6 ms a frame on average through an opening, 28 ms at the 99th percentile, screenshots included. Not measured on a phone.

### The crystal's answer (the user, 2026-12-24: "Make sure its the most satisfying and juicier it can be", of the openings made harder)

`Client/Utils/breakerAnswer` (the crack and the crown), `breakerShow` (its anger), `breakerTune.ANGER`. Films: `preview.sh third|last <view>` with `SIDE1`, `SIDE2`.

- **Anger is the crystal's own**: light climbs it prism by prism over the 0.5 s before each raise, then it jolts, loses chips and shakes the ground, each times which of the four it is. No new shapes on the floor.
- **An answer is a line of things, no line**: over 0.5 s blocks of the floor lean off both banks and violet spikes break out between them, 2.6 to 8.5 studs, quicker as it goes, from clear of the crystal's rock on (begun nearer, its first ones came up inside it); the floor is blown out at its end and a crown of ten, 6 to 13 studs, stands round the hole while the giant climbs, then bursts as he is on his feet.
- **What stands in a crowd is sized over the crowd**: the first one (spikes to 5, crown to 8) was lost among bodies 5 studs tall, and one of the two came up behind the crystal. Its place is now picked on the squad's side, 10 studs or more off the ray.
- **A spike is a slender prism drawn tall**: a stub scaled to the same height is a fat gem (`SLIM`).

## 132. Kill All The Monsters: a roar out of a mouth turned to the lens, and an eye catching the light (built 2026-12-24 for the Spider Queen's scenes; filmed in ror, sent to the user, not judged, not in the game)

`Scene.scream` and `Scene.gleam` in `Assets/cinematics/queen_story/kit.py`, `PLAY.Voice` and `PLAY.Gleam` in its `stage.luau`. Her roar's effects had been sent back three times: streams at the lens (they hid her), then rays and rings out of her body ("he doesn't have any vfx going out of her mouth, I don't think the rays are good").

- **A hollow cone.** Blown straight at a lens, a roar's own cubes and steam cover the face. Twelve small jets stand round the mouth's way and lean 24 and 46 degrees out of it: everything leaves the MOUTH, passes the lens on every side, and the middle is clear. Over the brow only a quarter as much.
- **What it is made of**: her screech's own layers (splinters of light, embers, spit, shreds of silk) at about half their size and speed, each smaller as it nears the lens; thin round waves of air growing out of the jaws every 0.13 s and gone early (a wave held at full size is a frame round the picture); her throat alight, a lamp on her face.
- **How hard is one number a frame** (her voice), so its swells, its break and its cut are the clip's: emission, waves and throat all follow it. Each swell bigger than the last.
- **No rays off a body that roars.** Rays are for a thing that bursts.
- **In the game** (2026-12-24, filmed in ror beside the six films, not played in Studio): `storyScene/Voice` (the voice, the gleams), `Air` (the waves, soft fields and soft rays of light), `Silk`, `Crew`, and the Queen's kinds in `Effects`. What that took:
  - **A thin wave is four curves, not a row of lengths**: a Beam a quarter of it, its `CurveSize` 0.64 of its reach (`(8 * 2 ^ (-1 / n) - 4) / 3`: n 2 a circle, 4 a rounded square) on attachments whose X runs along the ring. 8 Beams with its two colours where the film had 96, and the same picture.
  - **The jets hang on one part**: twelve attachments laid once round its -Z, the part turned with the mouth: one write a frame. One particle at a time goes under `fxBudget`'s thinning (a burst of one or two is always drawn), so a stream's rate is cut by the tier itself.
  - **A kit held back for a close lens is a switch on the kit, given back at the end**: `burstLayers.SetThin`, `brokenFloor.KeepWhole`, `trexFx.SetFloorColor`, `thrownPieces.Hush`; `trexFx.RoarFloor` is a roar's floor with nothing out of the jaws. A breath in now keeps the paint it was asked in.
  - **An emitter on the match's clock hangs under a scene**, which plays while the match is held: `creatureFx.NewEmitter(.., isReal)`, `silkLine.Burst(.., isReal)`, and `silkLine.Step(dt, now)` with the scene's own clock.
  - **Silk of another colour is another template of the pool** (`silkLine.New(.., look)`), so no length goes back to the fight in the wrong paint.
- **An eye that lights**: an ember that swells for 0.35 to 0.5 s, and at its top a star of pixels (`gleam.png`, a 4 x 4 flipbook of 32 pixel cells: the arms shoot out and draw in) on the eye itself, drawn 3 studs before the skull so that nothing cuts it, no wider than the head. An eye that goes out dies down over about a second. The mesh changes for its dark twin only at zero.

### Round 3: its circles (the user, 2026-12-24: "The circles look strange, as I said, do them like the orbital cannon or others examples, you can see our style")

Rounds 1 and 2 had shapes of their own where the house has its own: solid eight-sided Neon hoops across the aim and down the ray, a ball of two flat discs, two outlined strands coiled round the ray (from behind the breaker, a spring), a solid white block at its mouth, round pulses on the floor (`siegeFx.Wave`). All gone:

- **A ring of an effect is the house's square** (`fatframe`, `frame`), see-through and lit past white, spun and settling: `breakerFrames`, which is Doomsday's seal (a flat part, the picture on both faces, one tile a face) as a small pool. By hand for the three
  across the aim, thrown for a strike's and for a blow's along the floor. **Along the floor the thin one always**: the fat one at a blow's size is a slab over the crowd.
- **Down the ray they are particles that hug it** (`VelocityPerpendicular`, 15 thin ones a second at 150 studs a second and a few fat, each dying where the ray lands), 1.45 times its width. At twice its width and 24 a second they were panes of glass in front of it.
- **A ball of light is what comes off it**: a small heart under a halo, bars of light cracking off it (12 to 70 a second) and pixels spat, `breakerBlast.Ball`; some of it burns on at the mouth while the ray runs. A big bare Neon ball in a clear shell is two flat discs.
- **What runs down a ray is rows of pixels** (two Beams of the `block` sprite at two speeds, tiles cut as long as the row is wide so the pixels stay square), never coils.
- **"Look at the Cannon" means its shapes, not only its beats**: round 2 took the charge's timing and kept its own hoops, and was sent back for it. Take a named example's parts one by one first.

### Round 4 of the breaker's ray (131): its start (the user, 2026-12-24: "the ray on the start is too thick... Look in the web how to do good laser / rays vfx", and "the whole breaker model moves when it shoots, but its literally anchored onto the ground")

- **A ray leaves thin and opens.** Out of the fork at full width it covered the prongs it comes from. Now it leaves at 0.26 of its width (its heart at 0.2) and opens over 16 studs, as Doomsday's does (67: 0.3 over 16). **A ray is one Beam a layer, its outline painted in its
  picture** (`Assets/effects/breaker/sprites/make_sprites.py`: the thin start, the curve, the rounded end). First it was a neck of three Beams and a run: every joint showed as a line and a step from some sides, since each Beam turns to the
  camera by itself (the user: "some connections of the trails are really noticeable"). `TextureMode` Stretch and **`TextureSpeed = 0`**: a Beam runs its picture along itself unless told not to, which also cut the light on the floor in two.
- **White is for the peak**: on the way out it is deep blue, white from edge to edge only as it is struck, and the brightest place is where it LANDS. What burns on at the mouth is a small light between the prongs (`breakerBlast.HELD`), the mouth's burst two thirds
  of what it was, the landing's a little more.
- **What the breakdowns read on the web agree on** (80.lv's giant laser and Kamehameha, Jettelly's stylized beam, realtimevfx's): the origin is a thing of its own (a cap, an orb, a swirl), never the beam made fatter; colour climbs with strength and only the strongest is white; a
  moment of calm before the shot; quick to come, slower to go; sparks at both ends. None gives widths: those are ours.
- **It goes from the outside in**: let go of, its bands close first and its heart is a hairline to the end (`breakerRay.LetGo`, 0.45 s).
- **A thing rooted in the ground does not recoil.** The head's kick and the body's push back are gone; the blow is shown by what can move: the hammer, the prongs ringing, the sand, the crystal.
- **The comets into the ball were hoops again** from close by (0.62 of a turn, thick trails): 0.3 of a turn and two thirds as thick, they are streaks drawn in.

## 133. Kill All The Monsters: every ray one strip, and an Orbital Cannon turned down (the user, 2026-12-24: "other rays have some of these problems too, fix them"; of the Cannon: "No, I don't like it, leave how it was before")

**The Orbital Cannon is as it was before that day** (`orbitalFx`, `StationController/Cannon` and `Satellite`): the painted beam, the pixels down the line, the bigger blow and the lens were all sent back, first for their squares, then whole. What was turned down is in
`Assets/effects/rays/round2/turned_down/` (`orbitalRay` with it, out of `src`), so what is said of its beats and its painting below is what that version did, not the game. In the game: `rayShape` and `keptPictures`. Do not remake the Cannon unasked.

Code: `GlobalClient/Utils/orbitalRay` (the beam), `orbitalFx` (its beats), `rayShape` (the start of a ray), `StationController/Cannon` and `Satellite` (the scene). Films: `Assets/effects/rays/round2/film.sh` (each ray before and after), `Assets/cinematics/wreck/cannon.sh` (the scene). Pictures: `Assets/effects/rays/make_sprites_round2.py`, `make_orbital_sprites.py`, `upload_round2.py`.

- **Every ray here is one Beam a layer.** The Freeze Ray, Doomsday and the satellite's ray were a neck and a run end to end, with a hard step where they met. `rayShape` draws the opening from a long picture: **a Beam on Stretch draws `TextureLength` of its picture**, so
  as much is shown as the ray is long, and the opening keeps its studs. The Laser Cannon, which left its crystal at full width, has it too. The picture's foot is empty, or it bleeds into the ray's start as a sliver (a Beam's picture wraps).
- **A big beam is a painting, not bands of flat colour.** Red paint each side of a white core read as two posts with a gap; rows of one pixel read as the holes of a film strip. Now one picture runs down it: a ragged dark rim, deep red, red, orange, pale, white-hot,
  each tone's line wandering by whole pixels, and over it loose pixels, no two alike.
- **The Cannon's beats**: the line falls out of the sky; loose pixels stream down it thicker and thicker; pebbles lift; the view dims; a breath, all of it dark but a thread; the front comes down in 0.075 s; white, a crater of the floor's slabs; then the beam, lightning off its foot,
  a furrow where it is dragged; its bands close first, its heart a line to the last.
- **Nothing stands before what it is about to hit** (the user, 2026-12-24: "there is no sense a magic circle here... the squares are taking too much protagonism, I want to be able to see the ray and the t-rex, not a big square"). The first version stacked four great square frames up the line, dropped
  more down the beam and opened more on the floor and on the planet: all out. The breaker's frames across its aim were liked because nothing is behind them; over the subject of a shot the same frame is a seal in front of it. The buildup is the line's own, the light's and the lens's.
- **The tutorial's is 1.4 times the ability's** (`orbitalFx.Might`, set by the scene and read when it is called). In the scene the lens closes in and trembles as the mark fills, is still in the breath, and is kicked at the landing. The satellite fires the same painting, and it is seen to strike the world.
- **Keep what a first shot wears** (`GlobalClient/Utils/keptPictures`): a Beam whose picture is not on the graphics card is a plain pane of its colour for a second, and one that was only fetched is dropped again (seen in Studio after `PreloadAsync` alone). A hair of a Beam wears each, parked under the world, and the Cannon's painting is
  on screen a hair wide inside the falling line before it lands.
- **Red as light over a blue sky is pink**: what crosses the sky is mostly paint.


## 134. Kill All The Monsters: the Red Queen's eggs and her Haul (built 2026-12-24; filmed in ror through the real client code, not played in Studio, not judged by the user)

Code: `Client/Utils/redQueenEggs`, `Client/Utils/redQueenHaul`, called by `BossController/RedQueen`. Scenes: `Assets/effects/redqueen/scenes/` (`eggs`, `haul`, `haul_self`; `film.sh` there mounts what they need, `view.sh` sees a finished film through another camera, `follow.py` is the camera of the player who is caught). Films: `Assets/models/Bosses/Spider/story/preview/fight/`.

- **A thing that swells is bones, never a size.** A MeshPart's `Size` rebuilds the scene and copies at eleven sizes is what the T-Rex's heart cost. A mesh of its own on 15 bones (three petals: rim, left, middle, right, tip) swells, is pushed at from inside, cracks along its seams, peels, throws its shell off and grows back, and is one draw. **A petal whose corners hang on its own bones alone can fly**: move its joint to where a stone would be and it is a loose piece, with no part made.
- **Two petals that meet share the way their seam moves**, or every swell opens it. Opening it is then a move of its own (the light before the burst).
- **What stands in for a skinned mesh stands exactly where it was**: each egg sat on one bone, so a loose copy on that bone cannot be told from it, and the change of one for the other needs no cover. It is cut from the very mesh, never remade.
- **What bursts out of a thing is thrown by the server from the first instant** (the Nest Walker's way): the real body, driven along the arc, so there is nobody to hand over to. It comes out from two studs deep, head first along the egg's own way: at full size on the first frame it appeared beside its egg.
- **What flies out of an egg is dry** (2026-12-27, section 142): its shell in bits, its silk torn open, dust over the cup, never what was in it. The bits
  torn off a hauled web stay white to the end (they died in her red, and fell round whoever stood on it).
- **Growing back is five pushes, each a little too far, out of the cup**: folded, the shell is a skin bunched in the bottom of it.
- **A web pulled off a floor is strings on its own picture's lines**: eleven spokes and three rings of thread laid where the picture has them, the picture gone in 0.2 s as the middle lifts. Only the middle is steered. It tents while the rim is stuck, tears from her side to the far one in 0.16 s, and then **its rings are drawn in to a third**: at their full length the net slid along open, a flat plate. Each knot catches on the floor by its own amount.
- **A net closes on a body by leaning on it**: each ring is drawn a third of its way a step to a height round the body, in the body's own frame and at an R6 body's own width (2.08 by 0.72), and pushed out of it. Weaker, it trailed behind them; a round body left a gap.
- **What a drag does to the floor is the heels'** (`clawFx`'s new `Heel`): a broad mark ploughed under each foot, dug again in the new colour where the floor changes.
- **A thread across the lens is a pole**: 0.13 thick read as a beam from the caught player's own camera; 0.1.
- The Luau of it (ree, five webs with a body in one): 0.33 ms a frame over the whole move, 1 ms at most; the eggs 0.09 and 0.8. The engine's part (390 lengths of thread, each with its glow) is not measured.

## 135. Kill All The Monsters: the Red Queen's silk and her swings on it (built 2026-12-24; filmed in ror through the real client code, not played in Studio; the silk's strength passed by the user; the swing's motion made again the same day on his word)

Code: `spiderFx` (`SetSilk`, `Patch`, `TakeWeb`, `TakeThreads`, `Furrow`), `Client/Utils/redQueenFx`, `BossController/RedQueen`. Stage, scenes and cameras: `Assets/effects/redqueen/README.md`; the sheet: `sheet.py`.

- **A thread in another colour is a pale core in a soft Beam, not a see-through shell.** A neon box round each length hid the core and read as a red rod. The Beam's picture is the chests' `halo.png` (even along it, soft across): a Beam lays its picture's HEIGHT along itself, so a gradient drawn the other way is a row of blobs.
- **White to red goes through pink**, which is the common warnings' colour: a particle that fades from one to the other over its life is pink for most of it. It turns within a sixth of its life, then darkens. The glow is paint (`LightEmission` 0.25): added to the cave's blue it was magenta. Squares of light in the air and on the floor went (Spit's, a splat's): pink on blue, a yellow warning on the green.
- **A web's colour is under it, not in it**: a deep red picture of the knots and rim (`web_red.png`, drawn at 0.42 of its colour) under the threads with next to no glow of their own (`web_thread.png`). The old web's own white glow over the red came out peach at every strength. `webhue.py` measures it on the stone and on the green.
- **A stream that sweeps is a rope bent by where it was thrown from** (`ropeAt`): each length is where the silk thrown that long ago has got to. A straight one swings like a stick.
- **Someone else's kit changes for one boss alone when every new thing asks one local** (`look`): nil, and the code is the old code. Proof: `scenes/bone.luau` with `BEFORE=1` and without, every picture the same to the pixel.
- **A thread let go of is a rope of knots flung in one curl**: a random kick a knot is a zigzag. Under full load its end is flung at 150 studs a second and is out of sight in a blink; let go of slack, 26 and it hangs, curls and thins.
- **A rake is laid off the blades' own tips, a stretch at a time**, and a stretch starts past the last one's end: two glowing squares on one spot burn white, and the red line was a yellow one.
- **The biggest blow has no ring.** At a landing's full size the kit's square of light was a red wall across a near lens and a pink floor. What rolls out is the floor: two rings of slabs round where she lies (never under her: she lay on a heap), a wall of dust, big bricks, cracks, and the roof's dust coming down for a second after.
- **Nothing on the screen between the snap and the crash** but her and the shield's shards: 0.68 s, and the crash is bigger for it.
- **At the dark ends of a cave a boss needs her own light**: 0.35 at her heart, while she is in the air and until she is up again: in the cave's dark light she lay dazed black on black.
- **Round 2, "she stops for a lot of time on the air": a pendulum has no pause, so there is no clip for one.** She goes from one pass into the next at the very top; the turn is one clip laid over the end of the one and the start of the other. Measured on the film's own frames: 85 studs a second at the bottom, under a quarter of that for 0.22 to 0.32 s at each top.
- **A clip laid over a motion is put at its time each frame and never runs by itself** (`lay`, `ClipAt`: speed 0, `TimePosition` for the NEXT frame). Left at speed 1 it ran past its last frame round to its first, one frame before the next clip had her: all eight legs thrown open for a sixtieth. And at exactly its length a looped track is back at 0. Clips made to meet take over with no fade.
- **She does not wait at the top for the server's word.** Two frames late (a tick, or the wire), her clip stood still and then jumped four frames. She goes over by her own count, and what the word was off by is made up over 0.35 s as she drops (`Slip`), while she is slowest. The same at the fall: taken from the last drawn place she hung for one frame, from where her thread has her now she does not.
- **A blade is not out of the floor until it has touched nothing for 0.07 s**: on a cave's steps each edge was a bite, a tear and a bite again.
- **The thread she climbs is not the one she swings on**: her first lane is settled only as her feet leave the floor, so she goes up one held straight over the high end, shoots the lane's own at once and lets the first go at the top, as at every other top. Gliding the anchor across the roof would have been a thread held by nothing.
- **A thread let go of is laid on threads of its own, the taut one kept two frames more** (`spent`): laid anew on the same ones, a length was already short where it still stood far apart, and the thread was a row of dashes for a frame (seen in ror; the engine not checked).
- Filmed from a real fight written out by the server's headless run (`show.py`): lanes at players who run show what no staged lane did.
- Not measured: a phone. Burst particles alive in ror (fxBudget's estimate): about 580 at the worst from the side at High, 310 at Low.


## 136. Kill All The Monsters: the Crystal Heart's pull and the Egg Sac's young (built 2026-12-24; filmed in ror through the real code of both sides)

Code: `GlobalClient/Utils/heartCrystalFx`, `hatchlingFx`, under `EquipmentTricksController/Tricks/CrystalPull` and `Hatch`. Film: `Assets/effects/versiontricks/preview.sh <CrystalHeart|EggSac>`, where
the server's own trick modules decide on a stand-in crowd and the client's draw it, so what is filmed passing through a body is what strikes it.

- **A kit in code is a kitLayers kit** (`GlobalClient/Utils/codeKit`): templates described in a table, thrown, sized and painted as any kit's, with nothing to put in the places.
- **What lasts seconds runs on the match's time** (`TimeCore.TimeScale`, a clock of the kit's own, its emitters too): the young go on for ten, and on real
  time they gnawed on through a pause the server did not count. One that stands still is not stepped at all. **A probe pauses with
  `TimeService.SetManualPause`**: `TimeCore`'s own stops the server alone, and the young go on on the client as if nothing were tested.
- **Loose copies of a model are `GlobalClient/Utils/looseParts`**: cloned by their own attachment, moved in one call a frame.
- **Both sides fly it on one curve** (`TricksCore.PullEase`, `PullSeconds`): the blow is dealt along each step of the way, once a body a pull. Slow out of the floor, then all at once.
- **The breath before is what makes the pull**: they crack loose, rise and turn their points on their wearer for 0.6 s, the heart holding still. Without it ten things only move.
- **Home has no ring.** A square frame round a player facing the camera is a box on the screen; bars, voxels and a glow are the whole of it, and it promises no damage.
- **Arrivals climb**: each a knock on the heart, a flare and a step up in pitch, the last with everything.
- **A helper that fights is drawn on what it fights**: told only the body and where on it, a client runs it there and keeps it on that body's own frame. Its bites run on the server's beat with no word each.
- **Its last blow is told by its body**: it swells, shakes and lights for as long as the sound that ends in the burst.
- **A film records no `EmissiveStrength`**: a glow that moves is judged in Studio.
- **What a kit throws all round the player keeps its copies apart** (`kitLayers.KeepApart`, on for every `codeKit`; the kits in the places do not
  have it; the T-Rex's wave, up to 100 bursts a second, never moves its emitter where the camera does not see and clears it after 0.9 s, 2026-12-26): four young shared one emitter, and as it went to one behind the camera the pixels of the one in view hung in the air (an emitter out of
  view stops ageing its particles). A copy is thrown again only once all it threw has died. **Dead by the clock is not dead**: thrown out of view, or held by a pause
  or a slow motion, they have not aged, and a player who turned round found green cubes hanging where the copy had been (2026-12-24). So their life is
  counted on the kit's own time, and a copy is cleared (`emitter:Clear()`) as it is taken again.
- **A small helper is filmed close on its own too** (`preview.sh Young`: `preview/Spiderling.mp4`): among a crowd nobody saw its legs pass through each
  other. Its step (`hatchlingFx.legs`): half of it swung forward in the air, half left behind as evenly as the body goes on, `STRIDE` studs each way, so
  the feet stay where they are set down; never over 11 steps a second (a run's flickered).
- **A skinned thing of the client's own is anchored at a home of its own** (`HOME`, over 1,024 studs from the enemies'), its bones carrying it. A headless
  Studio draws no 3D, not even in a ViewportFrame: there only its numbers can be checked.

## 137. Kill All The Monsters: the players' emotes, the house look (built 2026-12-24, the user's picks between its rounds 2026-12-25; filmed in ror through the real client code, not seen in Studio)

`GlobalClient/Utils/emoteFx.luau` (67, Gangnam Style, the Dab, rock paper scissors), called by `EmotesController/Show`; films
`Assets/cinematics/emotes_fx/bodies.sh <case>`, pictures `Assets/effects/dance/`.

- **The dap's drawn star, its shell and its flash of light bars are the dap's alone** (the user: "we don't use the explosion effect
  anywhere, it was a one time only for the dap"). Round 1 had lent them to the 67, the Dab and rock paper scissors: a yellow star behind
  the number was section 30's rejected POW burst, the white bars its rejected lens star. **A liked scene's own effect is no part of the kit.** Only the painted spikes that took its place are the 67's too.
- **What they are now is section 39's upgrade**: a square `frame` out over the floor with a pool of light, a `fatframe` up the body in a
  third of a second, a white-hot heart of 0.1 s, studded cubes that hang and pop, dust. Rings on the floor at half light, or sand turns them white.
- **The user's picks, both rounds seen side by side (2026-12-25)**: round 1's dance floor under Gangnam Style (one 3x3 picture, 19 studs wide, a new colour each beat, no ring round it) and round 1's comic
  numbers in ink with their tilt; everything else round 2's. The studded numbers are in `Assets/effects/dance/round2/`.
- **The 67 ends in the daps' painted spikes** (138), the user's ask: white, gold, blue on the 6's side, pink on the 7's. They stand 5 studs and more behind the number: at 1 to 2.6 the
  engine faded the number over them (a particle near what is solid behind it goes see-through). Two bursts at most of a crowd on one beat, and the lens's own.
- At the blur of the 67 a number flies faster and is gone sooner (17 studs a second for 0.28 s, from 9 for 0.6): slow ones stood on each other as a column nobody could read.
- **What is over a head starts clear of what the hands throw** (9.2 studs up), and the rings climb to it before it: 0.36 and 0.22 s.
- A fat ring 11 studs wide was a slab on the floor; the thin one at 8 is a pulse. A heart over 2 studs hid the hand it was for.

## 138. Kill All The Monsters: the dap's burst, the icons' painted spikes stood round the hit (built 2026-12-24; filmed in ror, run in the Game place, its look not seen there)

The user, on the emotes' icons: "I like the explosions on the style of the models behind the icons, you can go with that style for the explosions vfx of the
dap". `GlobalClient/Utils/dapRays.luau` (all three daps, the grip's wink, the far star), the spike and its paints `Assets/effects/dap/make_rays.py`.

- **It is the icon's own spike** (`abilities/kit.py`'s `shard`) as a mesh on `paintedShapes`' joints, one mesh in eight paints: white before gold before deeper rings,
  each a little further back, long and short points in turn. Plain: white, gold, then each player's own colour on their side. Super: gold over orange. Mega: gold, fire, deep red.
- **Each client lays it square to its own lens** as it is born, leaning off by up to 0.3: it is the icon's burst from everywhere, and never a spike into the camera.
- **Painted shapes and additive light do not mix**: at `VertexColor` 1.9 (3.4 at birth) the bands burnt to flat yellow, and the light bars and rays of section 51 crossed
  the spikes as brown and white planks. 1.3 (2.2), a smaller glow behind, no bars, no rays, no square shell.
- **Lit by the place, so a dark one is answered** (`tintOf`: up to 4.5 times, a channel each): under the cave's roof it was a blue shadow. The mega's second clap throws a light of its own.
- Rises in 0.07 s with an overshoot, held 0.2, drawn back in 0.17. At most 150 spikes, all three daps' colours at once: at 96 a mega one after the others rebuilt parked
  spikes in the blast's own frame (114 ms in Studio; no frame over 25 ms after). Built 3 a frame from the answer to a hand on; under half the budget every ring is thinned to its long points.
- **All of it or none** (the user, 2026-12-25: "when I said to you to replace the explosion pixel art with the models you should not leave the pixel art"): the first pass left the
  drawn star of the two ink frames, a drawn burst on the floor, and Rescue Bravo's own. Now the ink frames are the same spikes with no light in them, or nothing but
  (`dapRays.Ink`: `VertexColor` 0 is a black silhouette, 3 a white one, and the view's grade does the rest), the floor has the house's square ring alone, and Kane and Doc's
  dap is `dapRays` in their orange and green. **A style replaced is searched for in every beat of the thing, and in every copy of it.**

## 139. Kill All The Monsters: AURA, HUSS, FLOSS and COPY ME (built 2026-12-25; filmed in ree / ror through the game's own controller; approved from the films)

`Client/Utils/danceFx`, on `emoteLayers` (what it shares with `emoteFx`: cubes, ring, heart, dust, a limb's trail, a colour's ramps worked out once as a `THue`).

- **AURA**: four shaped emitters with a Rate (a Box throws straight up, a Cylinder fans out), the Rate set only on a pulse; twelve slabs of the floor's own colour on springs round him; a square blow and an inked +1000.
- **HUSS**: a breath, a word and a square ring off each fist; the air of what he ducks; a loud one over the last.
- **FLOSS**: seven studded bars at his back (the user: "It should be at the back"), **low behind the dancer and high at the ends**, or they hide him from his own player's camera, which is behind them.
- **COPY ME**: the Decoy's own model, six parts moved one by one (BulkMoveTo cost three times it), its Size only in steps.
- **A ring on bright sand is dull** (LightEmission 0.12, Brightness 1.15): as bright as the first emotes' it was a slab of light.
- **A pool holds what ONE frame can throw**, no more: what is in the air does not mind its copy being moved on. Objects built 480 -> 175, 396 -> 229, 431 -> 264; engine calls 2.27 -> 1.37 ms a second for AURA (`ree --profile boundary`).
- A word stands clear of the head from the side too: 2.3 studs over it at the least.

## 140. Kill All The Monsters: the way to what a run asks for, round the rock (built 2026-12-26; filmed in ror in the real cave)

A tester stood at wave 6 with 0 of 6 crystals broken: the goal was said once, under a fight. The user: the mission's crystal should
pulse and have arrows to it as the tutorial's does, and so should whatever else in the game needs it. `Client/Utils/goalGuide` is
that for every mission and event: `New` a goal, `Expect` its thing while it falls, `Stand` it, `Struck` / `Drop` it.

- **An arrow through a wall is worse than none.** A straight trail left the floor on 7 of 10 ways in the cave and 3 of 10 on the
  dig, so `navRoute` floods the client's nav grid once from each thing (a slice of 1 ms a frame, started as it falls) and pulls the
  way straight into corners. A corner is dropped only once the next is walked straight to: the rest of the trail stays put.
- **Its arrows stay until the thing is over; only the beat lets be** (the user's, the same day: hitting one crystal put the arrows
  out, "they should always be there until I break the crystals", and both crystals want theirs). A thing to shoot beats until this player hits
  one, again after 12 s without a hit; a place to be until they are in it, again 12 studs out of it. A place reached has no arrows left to lay.
- **Several trails are one fork, never a heap** (`podGuide.Row`): where two ways run together only the first's arrows lie, the other's begin
  where they part, 5.5 studs from each other, and each is shorter with more out (10, 8, 6 arrows). The first is the higher
  priority's, then the nearest to walk to. `tools/lune/goaltrails.luau`: none missing, none over another, none blinking.
- **It calls less and less**: three beats 0.5 s apart with the tutorial's cue, white run out along the arrows where they lie, then a ring every 1.8 s, silent; again after 10, 20
  and 30 s, never while the player is on their way.
- **Never under a boss, in a rest or in a scene**, but for a boss's chest, which is the rest's own (`InRest`).
- **What stands on the floor without the nav grid knowing is gone round** (`navRoute.Block(key, boxes)`): the trader's stands, table and
  hole, told by the stall's `Pieces` while they stand, a rest's pods (`PodController`) and the squad's other chests (`ChestsController`). Without it the arrows to a chest behind the shop ran through its potion table.
- Who has one, and what never does: UI.md, "Edge marks". Film: `Assets/effects/missioncrystals/cave.sh <map> goal`; the ways:
  `tools/lune/navroute.luau`.

## 141. Kill All The Monsters: what comes between the eye and the fight is see-through (built 2026-12-26; filmed in ror; coins, bricks, crystals and slabs run in the Game place, the admin rains not yet)

A tester "couldn't even see the T-Rex": coins, shells, bricks off bodies and crystals stood in front of the camera, one of them
filling the whole screen. `GlobalClient/Utils/nearView` fades them, writing `LocalTransparencyModifier` alone.

- **A loose piece fades by how much of the view it fills, not by studs**: solid from 3.5 times its own length away, gone at 1. A coin
  starts at 7 studs and is gone at 2; a shell only within 3, so first person keeps its brass. `thrownPieces` does it for every
  pool of its own, the coins, the shards and the admin rains for theirs (their trails and glints with them).
- **A slab of broken floor** (`brokenFloor`) fades the same way, measured to its face: a boss's blow leaves them standing for seconds, up to
  9 studs long, and one by the lens is a wall of plain floor. A scene's camera fades slabs too (`clearView`): it takes each from `Standing`, handed over solid.
- **A crystal fades by where it stands, not how near it is**: nearer along the view than the player's own body, 80% at most, so its
  outline still says it is there; its motes and twinkles go out whole (one by the lens is a white square). One the player faces, to
  break it, is past their body and stays solid.
- **Never a monster**: every write on a skinned mesh rebuilds its cluster (performance/17), and a threat is not hidden.
- **What it costs**: nothing measurable (six pieces crossing solid and see-through in a pool of 154: 4.11 ms after a write, 4.09 without; Studio on
  the PC, not a phone).
- **Not under a scene's camera** (Scriptable), and a piece goes back to its pool solid.
- Film: `Assets/effects/nearview/preview.sh <map> <near|beside|slab><before|after>`. In ror a script's `CurrentCamera` is not the film's: set it.

## 142. No blood and no gore, anywhere (the user, 2026-12-27; what changed was filmed beside the old one in ror and passed by him from the films)

The game answers "None" for blood and gore in Roblox's content questionnaire (Europe 16 -> 7, most of the world 16+ -> 7+), and **the answer must be
true of everything drawn**, so one careless burst can cost the rating. Roblox counts any liquid off a body, whatever its colour: green or glowing blood is still blood, and
a splatter painted another colour is not a fix. The user's bar for what replaced it: "the most satisfying and juicier it can be", never a censored version.

| Never | In its place |
| --- | --- |
| Red drops, cubes or sparks off a body | dry pieces of what it is made of: its bricks, bone, shell, stone, linen, silk; brass sparks off steel (31) |
| A red patch, stain or pool on a floor | soot with the fire's heat in it for a moment (`burn_mark` in the pistol's generator, `SOOT`), or the cut stone glowing (43) |
| A head, a limb or a jaw coming off; a wound; raw flesh; a severed part as a prop, a relic or an icon | the body whole: a cocoon, a bundle, a burst into bricks; a clean cut end, a hollow with crystals in it, a mask |
| Blood, gore, wounds, bleeding in a player's words | Red Moon, Dark Magic, SQUASH!, "you heal" |

- **Red stays where it is a colour**: warnings on the floor, eyes, cloth, stone, wax, crystals, eggs, a beam, light, the red family's bodies. The test is what it reads as:
  something that left a body, or that a body left behind.
- **Fire cools gold, orange, dark, and the dark is chosen by hand**: `deep_of` an orange is a dried red. So is any red ramp's end: a spark that dies in red
  falls off a body as a red drop.
- **A light of her own does not go round a body a boss holds** (43): the same red that is a mood on her is a wound on a player.
- **The new one costs no more** (the user, on each: "the same count so its performant"): the same layers and counts in other colours wherever that was enough,
  counted old against new (`Assets/effects/noblood/hits/cost.txt`, `queen/creatures/cost.txt`).
- **A solid cube with no light of its own is burnt brown (`kit.BURNT`, `houseFire.Flame.Burnt`), never dark red, whichever way it flies**: a burst's unlit third (68)
  read as drops, also the ones that drift up. `Assets/effects/noblood/audit/scorch/scan.py` finds them in the kits, and the red marks and lines left on a floor.
- The rules it was made by, each part's films and generators: `Assets/effects/noblood/` (`BRIEF.md`; the models' and icons' in `audit/REPORT.md`).

## 143. GOOBER's loaner: the capsule, the power in the hands, and running dry (built 2026-12-28; filmed in ree / ror through the real LoanerController in both maps; not played in Studio)

What it is and its beats: `PlanLoaner.md`, `LoanerCore`. `loanerShow` moves things (one `TShow` a player, reading LoanerController's own `TLoan`), `loanerFx`
throws them (a kit a loan, handed back), `loanerColors` has each weapon's four main paints (made by `Assets/effects/loaner/gun_colours.py`: run it after a gun is repainted).

- **One fire for all of it, whatever the weapon: the Guitar's own (59), in GOOBER's blue**, from the opening on. The user asked for it twice ("like the electric guitar has flames"), then picked the colour
  ("Blue is better."). `loanerFlames` clones the Guitar's kit (`Effects.GuitarFx.Ablaze`) and reads its rates, sizes, stoke, eruption, light and flicker from `guitarFx.Blaze`: no second copy of the
  numbers, so a change to the Guitar's fire is a change to this one. Only the colours are its own (`FIRES`, read by `Tune.FIRE`: "Goober", or "House", the Guitar's orange); the smoke keeps its soot.
- **A blue fire under the dig's cyan sky** is white-hot at the root and deeper than the sky from its second key on. A lighter blue was lost against it.
- **Added light is white under the dig's sky.** Rays, streaks and pixels at `LightEmission` 1 were one white blot by day and by the lens; at 0.35 (`GLOW`) they are cyan in
  the day and still glow in the cave. Judge a burst's colour in the dig first, and any burst near the eye in first person.
- **By the lens a burst is thrown thinner and further out**: no white heart and no bars (`POWER_FIRST`, `BREAK_NEAR`), its middle three studs ahead of the hands.
- **In first person the crowd hides the mark**, so a column of light stands on it (`BEAMS`, section 98's three layers): its stroke is paint a tone deeper than the sky, which is the charge's own
  colour, and it thins away as the capsule comes down behind it. The soft sprite stretched along one was seen by nobody.
- **The capsule falls 44 degrees off straight, from beyond its place toward the eye** (straight down it was out of the picture until its last 0.2 s). Under a
  rock roof it comes straight down through `roofBreak`, with no hole kinds (the crust only), and leaves up through it.
- **The copy is as big as what it takes the place of, whenever they change places** (`handShare`), and grows or shrinks on its way: the first-person weapon is drawn small and near, and at its
  own size there the copy jumped to fill half the picture. Dry, in first person, it is thrown to one point ahead of the eyes (`THROW_TO`) wherever it was held: from each hold's own place a flask
  left past the ear and an axe over the shoulder. All 36 were looked at (`sheet.sh`).
- **Out of the cradle it is no bigger than fits between the claws, and grows only as fast as it climbs** (`CRADLE_TALL`, `CLEARS`): an axe ten studs long came through the nose and the floor.
- **"Stronger than usual" is said by the weapon burning, by its shots and by what falls** (`loanerFlames`, `Shot`, `Hit`, `Kill`). It catches from its back to its front in `CATCH` seconds, each shot
  stokes it, it burns higher the more it has just killed (`Heat`), a swing's edge leaves fire behind it, and each cough puts it out for a moment, with smoke.
- **Four boxes lie along the weapon** (`loanerShapes`, on its real mesh, made by `Assets/effects/loaner/gun_shapes.py`: run it after a weapon's shape changes or a new one is added) as the Guitar's lie on its
  parts, each with the kit's five layers, burning by its area. All of them together never burn more than the Guitar's area (`AREA`), so a big weapon costs no more than the Guitar.
- **By the lens its size is the Guitar's at the Guitar's distance**: smaller as the weapon is held nearer (`FAR`, `NEAR`), its area the face the eye sees. No Smoke nor Heat there, as the Guitar.
- **A gun looked along burns all round it** (`LOOKED` in `loanerShow`, by its hold; `ALSO_ALONG`): three boxes a length, one down each flank and one over its top, so its whole outline is lit. With its fire
  all on the far side the aim was clear, and "it looks like the particles come mostly from the right". Its flames lean out off the side and back to the player (`LEAN`, `BACK`). Part of it is hidden behind
  the gun, so it burns more than the Guitar (`ALONG`) and what is SEEN of it is the Guitar's: 6 to 9% of the view. How it falls on the two sides is a number (`cover.py`: "of it left"), between 40 and 60%
  on nearly all; `LEFTS` moves it for the few guns that hide more or less of their right flank. The right flank has tongues only where the left has: alone they were the big cubes on one side.
- **Running, it is left behind in the world, as the Guitar's is**: the same length and the same cubes, filmed at 18 studs a second (`preview/running_guitar_against_ours.png`; `"Runs":18`).
- **It keeps out of the aim by being low there, never by leaving a side bare** (`roomOf`): a flank slides down the weapon until its flames have their height under the middle of the view, near the crosshair they
  leave slower and fewer, with no tongues or embers, and the top has none; what is lost there burns on the rest of the gun (`FILL`). A weapon that is no gun does the same with whatever
  part of it passes under the aim (the lent Guitar's neck was bare). With the sights up none burns. Measured by
  `Assets/effects/loaner/cover.py <a preview's folder> <seconds,...>`, which draws an instant with the fire, without it, and without the weapon. The yardstick is the Guitar at full charge: 49 to 58% of
  itself covered, 0 to 5% of the view's middle. Held still, no weapon of the 36 is covered more than 56% on average (`AMOUNTS`, and `AMOUNTS_FIRST` by the lens alone), and the middle is at 6% or less on
  average, up to 19% for an instant (Uzi, SCAR, Hand Crossbow). The Boulder is out of view.
- **What is set for first person never reaches the outside look**: `AMOUNTS_FIRST` once held for both, and a teammate's Double Axe burned 60% more.
- **A particle locked to its part is pulled in the part's own space** (`Acceleration` with `LockedToPart`), and the fire by the lens is locked, or it smears as the view turns: "up" is turned into the
  weapon's space each time that has moved by `TURNED`. Written as the world's up, an axe's fire ran along its handle.
- **Its own shots, whatever it is**: `WeaponController.FiredAt` for the front of the weapon (a swing leaves fire off its edge instead: `SWINGS`), `targetHits.Damaged` / `Killed` for where it lands. A
  blow is this player's weapon's only within `HIT_WINDOW` of their last shot: abilities have looks of their own. The gun's own effects are untouched under it. Landings are capped by the frame and by
  the second (`LANDINGS_FRAME`, `HITS_SECOND`, `KILLS_SECOND`), or a beam in a crowd is one white blot, and a kill near the eyes has no white heart.
- **The fire costs no rebuild**: it is welded carriers (`heldRide`) in a folder of its own, never on the Tool or in the body's model. Rates are written when they change.
- **What it costs**: 20 emitters a weapon's fire and one for a swing's edge, and 24 more for the flanks, which burn in first person alone. Four of them on screen on High: about 1,640 particles for the 0.2 s in which all four catch at once, 1,100 in the fight; on Low 480
  and 335. `"Count":true` prints what stands by its rates (right) and what was asked of the bursts, before `fxBudget` thins them: read those off the recording.
- **What is heard**: one thing at a time on its holder's body (`hear`): the `Held` loop from `HeldAt`, `Low` in its place over the last `LOW_SECONDS` (one file baked on `COUGHS` and on how long the fire is out at each:
  another needs a new bake; who comes late takes it up part way), and whatever ends it lets it down in `LOOP_FADE`. A cue the bank does not hold is silence.
- **Running out is a list of coughs** (`COUGHS`), closer and closer, each putting the fire out a little longer: the pauses say it, not only the smoke. By
  the lens the smoke is two puffs at most (`SOOT_NEAR`): off a gun looked along nine were a ball that hid the throw.
- **Cut short**: every state is met where it stands. Before it opens: it lands, waits, leaves shut. In the air or in hand: the weapon bursts where it is. Dry alone is thrown.
- **Films**: `WORK=<folder> GUNS=<folder of local_guns.luau> MAP=<built map> Assets/effects/loaner/preview.sh <FossilDig|SpiderCave> <first|third> <out> <seconds> '"Ends":"Down","EndsAt":5.5'`
  (`preview.luau` has the other fields: a late Tool, teammates, the Low tier, `FPS=20`). `"Use":true` fires it into a crowd that dies, with the shipped effects of the laser, the axe, the spatula and
  the bodies. It records twice: a recording keeps no Attachment moved under a welded part, so the second run lays the fire where the first said it is. `"Fire":"House"` films the other colour,
  `"Quiet":true` only holds it, `"Front":true` is the camera of the Guitar's blaze films, `"Gun":"Electric Guitar","Holds":[7,3]` films the real Guitar at full charge.

## 144. Kill All The Monsters: the giants of the pool, brought back to the game's own look (2026-12-29, 32 films in five rounds, all "GOOD"; in the game since 2026-12-31)

The user, after 18 of the giants' 42 first films: "the more I see, the more I know some things are not in the new art direction that we are aiming for and we have in the game right now". Each kit had been drawn with shapes of its own.
**So: name the shipped effect a new one is copied from, and film the two side by side, before anybody else sees it.** The code waits in `~/Documents/Headless/overlay_style`; the motion is Animations.md 88, the words are in `Assets/effects/core/style/BRIEF.md`.

| Sent back | Now, and where it comes from |
| --- | --- |
| Walls of fire that were one flat pixel picture ("I Don't like the sprites") | studded voxels and the house fire (101, 105), the floor's own bricks heaved up. A thing with volume and weight, never a picture stood on edge |
| The Molten Giant's ray: a wide band of violet noise with torn edges | the breaker's ray and the Orbital Cannon (131, 133), shape by shape: comets feed a ball, a dark breath, one white frame, one Beam a layer opening from a thin start, brightest where it LANDS (`moltenRay`, `deepCharge`, `deepRay`, `deepBurn`) |
| Bars, fans and needles of white | the bosses' shines (`storyScene/Props`, 51, 132): few, all round the picture, white core and halo of his colour |
| Gold zigzags on a crystal alight ("those lines on the crystal like 'broken'") | the whole crystal brighter from inside, clean facets (Textures.md, "A crystal alight has no lines") |
| A honeycomb for safe ground ("looks like something futuristic and all around there is just lava and a big rock guy") | the game's own telegraph, below |
| A hammer's circle beside the hammer, smaller than it | **the mark is where the thing truly lands, and as big as it** |
| Three crystals leave his back, another count lands | the count that leaves is the count that lands, each followed from his back to the floor, shaken loose by force as the Crystal T-Rex's (130) |
| A limb of his going see-through before the lens | **never on a boss's body**: it hides the very move. What stands loose on the map may fade (141) |

- **Safe ground is a telegraph too** (the user's design; `coreSafe`, `floorSign`): yellow green like the pods' landing zones (`floorWarning`), unlit, a rim whole round it, a fill that is full as the blow lands, and the lobby pads' arrow over it, pointing down. On platforms only while the tide is up: light over lava sends them into it. **A green spot is safe at every moment it shows**, tested by points against the server's shapes (`molten/safe/struck.py`), never by eye; the next gap lies there as a dim rim ahead, 0.6 s to spare for the slowest player.
- **An eye's shine sits in the middle of the eye, both ways** ("make it the center of the y axis of the eye and in the center of the x axis too"). It hung on the outer upper corner, and it was laid out with the lens of the frame before: read the lens of THIS frame. Under 5% of the eye off centre on all four.
- **Light that leaks between fingers** (`shatteredSlits`): each leak out of its own gap, thin at the hand and opening, soft end, all of different lengths, none within 20 degrees of opposite another. The first try paired them into one long white line through the core and then an X: the needle look again. They flicker each alone, thinner and brighter as he closes; the side whose hand breaks pours broad light for 0.42 s. Written as each flickers (5.7 writes a frame), three below High.
- **What circles a weak spot goes under it**: the floor's pieces going round his core hid the hands that players must shoot. In that move they go round lower.
- **A rising core is told by what cannot hold it** (the Shattered Giant's end, the user's own story): rays pump out, one hand is slapped on it, light still comes; the other; both are forced off; dark; it bursts.
- **A scene keeps its lens clean**: while one is up the tide throws no splash within 14 studs of the lens, and a platform that sinks within 16 smokes 3 puffs for 12 (a lava cube crossed the picture, and a grey veil hung over his face as his eye went out). A giant's warnings throw no pixel within 14 studs of the player's camera.
- **A lamp may be moved to show a contact, never at the face's cost**: the floor under the last hand was black, so nothing was seen to touch it. The lamp that was there was moved nearer, chips and dust thrown at each claw, and his head's brightness measured before and after (80.9 against 81.1).

Not checked: a phone, the cost of a frame, Low, two players, a skip half way.

**Lava answers whatever touches it (2026-12-30, `overlay_r6`: `lavaTouch`, wired in `Giant.luau`; filmed, not judged yet).** The user: "when I see the giants go into the lava there is no effect, and when they move there is no effect too". One module reads the drawn bones and finds the crossings itself, so no clip is keyed for it.

- In fast: a crown of sheets (white hot root, orange, dark tips), a ring running out, few clots. Out: strands that stretch and tear, drips. Slow in it: a bow wave and a seam. On a platform: bricks and dust, never lava. By size and speed, the largest few at once.
- **On a floor of bright lava, balls of yellow are not seen**: height, shape and dark tips are. The first version was a low heap of cubes.
- **Near the lens a sheet is a flat orange flag**: over 0.87% of the picture it is split into 3 to 5 tongues (`SHEET_SEEN`).
- The old splashes ran only in the entrances and deaths; an effect wired by hand to a clip is missing in every clip nobody wired.

**Lava that leaves the lava is cubes (2027-01-01, in `src`; the user passed the four films).** "Most of the lava going out animations should be changed, like what we did to the vfx of the new dragon class": the painted sheets, ribbons and drawn drops above are gone, as the Dragon's fire went (149). Films, NOW beside NEW: `Assets/effects/core/style/r6/cubes/films`.

- The crown is a wall of studded cubes in three layers, big and slow at the foot, small and fast at the tips, with a dark skin and a soft glow behind (`lavaTouch`); what runs off him oozes down his own runs and pours off his edges (`coreGiantLava`); gouts and tongues are bursts (`coreGiantFx`); the eruption and the bursts of the floor are one pumping fountain (`coreLava/Engine/Air`'s `NewFountain` and `Pump`).
- **A mass of it starts past white** (`THROWN`): all white hot is one pale ball.
- **`fxBudget.Emit` never thins a burst of one or two**: an effect made of many small bursts thins itself below High (every second way, one beat, cubes 1.35 times bigger).
- Crowns near The Core stay low: what is to be shot is never hidden.
- Kept on purpose: lava that lies on the ground, the falls on the walls, the rays, the warnings.
- The dive's splash, most particles at once: 598 -> 1,235 on High, 206 -> 288 on Low; The Core falling apart 1,281 -> 1,174; the eruption 1,022 -> 1,284, on Low 354 -> 406 (pumped half as often there). Played in headless Studio on a copy of the dig (2027-01-01, High, alone): all four giants' entrances, two to four moves each and deaths, no errors. Not checked: a phone, two players, the Spider Cave and lower graphics in Studio.

## 145. Kill All The Monsters: the War Horn's front, the horn's own mouth in studs (built 2026-12-30; filmed in ree / ror, played on the Lobby's range by probe, its look not seen in Studio)

`Client/Utils/warHornFx` (kit `Effects.WarHornFx`, `Assets/effects/warhorn`): the eight-sided bell leaves the horn, lies down round the wearer and runs out to its reach, 32 Beams on one part, kept and used again.

- **Sent back once for its texture alone** ("I need to see the texture of the horn shockwave, I don't think its on our style"): thin vertical grain, a bottom that dripped, a hard white line along the top. It was painted after the horn's
  model, and nothing else in the game is drawn so. **A wall of light is painted in a language the game has**: the warnings' climbing squares (109), the Minotaur's calm bands (105) or the studs. All three were filmed on the same shape at the
  same moment beside the old one (`make_wall_looks.py`, `looks/compare.sh`); the user picked **studs**: courses of studded plates, white-hot where the wall meets the floor, cooling as it climbs, its top courses broken.
- **The white line goes where a front meets the floor**, never along its top edge.
- **One tint past 1 makes the ramp** (113): greys from 0.26 to 0.86 under a Brightness of 1.75 come out pale gold, orange and deep, and a painted horn's follow its colour. Under the place's own colours a narrow range (0.5 to 0.84) came out one flat
  orange: give it twice the range the flat sheet needs.
- A Beam's picture wraps across its width: the foot's light came out as a seam on the strip above it. Clear rows under the foot.
- Broad painted tongues with square shoulders are a city's skyline; a tongue leans and has one tip.
- A picture just uploaded logs "No asset content representation" at each start for its first hour or so, then draws.

## 146. Kill All The Monsters: what the eight melee weapons' first play in the game sent back (the user, 2026-12-31)

- **Speed lines are air: thin, white, nothing at either end, clear of the thing.** The Boxing Gloves' were fat, on the glove's face and in its own cream and cherry: "they look like the model is tearing apart". **None in first person**: the
  eye looks down along them, and even thin ones are chips beside the glove. What stretches (the coil) tells the speed there. Before and now: `Assets/effects/melee/specials/BoxingGloves/preview/lines_before_now_2026-12-31.jpg`.
- **A Beam that fades at both ends needs `Segments`** (10): on one segment only its two ends are read, both clear, and nothing is drawn, with no error.
- **The lobby has no `Workspace.Arena`: an effect that looks for its floor is told the lobby's** (`FloorParams`, what a weapon's effects are made with: `SpecialMeleeController`, `MeleeController`). Without it `brokenPatch` and `brokenFloor`
  found no floor and drew nothing, with no error (the Jackhammer on the range), and thrown bricks fell through it. A new kit with a pool of slabs or bricks sets `Params` / `FloorParams` in its `New`, and is tried on the range too. What the floor is comes from `GlobalClient/Utils/worldParams`: never a copy of it.
- **A blade's stroke is ONE Beam a layer, as a ray is (131, round 4; 133)**: "I can see the sword trails connections, we've fixed this on the lasers vfx". The Katana's slash was 8 Beams end to end and 8 of light, the Knight Sword's stroke and the
  Frying Pan's 11, the Spear's lance 2. A Beam that turns to the camera turns by itself, so at a joint two edges do not meet: a line of what is behind shows through, from some places and not from others. Now `GlobalClient/Utils/meleeStroke`:
  - The outline (thin tail, thickest a little behind the front, a point) is painted in the picture (`Assets/effects/melee/strokes/make_sprites.py`, `images.json`); both ends of a picture are empty rows, for it wraps. The code dresses the kit's own Beam with it, so no template changes.
  - `Fit` lays one cubic through the row of places by least squares (closed form, then each place's share of the curve looked for again, three passes: without that an arc of 168 degrees missed by 0.42 studs at a radius of 17, with it 0.05). In play: the swords and the pan under 0.1 studs,
    the Katana's finish 0.46, of which 0.12 across the eye's line. An arc to about 210 degrees is one Beam (0.19); a whole ring is not.
  - It cools along itself: a ColorSequence from the ages of its tail, middle and front (`Cooling`), each made once. As its tail goes out the strip begins where a place is just gone, never a place at a time. While it is being laid the whole picture is on the part there is.
  - **Beams that do not turn to the camera may stand end to end** (`FaceCamera` off: the Scythe's crescent, the Mace's smear, the YoYo's strokes, the Double Axe's slash): they share the frame at each joint, so their edges are the same edge. Left as they are; seen whole in ror, not yet looked at in Studio.
  - ror shows the joint only as a hair, on a dark colour over a glow. `strokes/studio_probe.luau` stands old and new together in Edit mode; `strokes/pair.sh` films both by the real code (`BEFORE=1`: `before/`). Pictures: `strokes/preview/`.

## 147. Kill All The Monsters: the Giant Slime, a see-through body with a crowd in it (built 2026-12-31; filmed in ree / ror through the real server and client kinds on the real dig; not seen in Studio, not played)

The Slime class's ultimate: `AbilityController/Kinds/GiantSlime` runs the body and the view, `GlobalClient/Utils/giantSlimeFx` (kit `Effects.GiantSlimeFx`, `Assets/effects/giantslime`) draws it, `giantSlimeMotion` moves its 30 bones on springs (no
clip), `slimelings` are what hops out of it. Films: `film.sh` (`DIG=1` the real map, `BEFORE=1` its first showing), `preview/player_before_and_now.mp4`.

- **What it draws**: it falls face first on its caster (a crown of jelly, the floor broken), goes by hops that each leave a wet print, swallows by the mouth or through the skin (four float in it, the rest are gone once in), turns to whoever watches,
  throbs, trembles and bursts from all over its skin (`Shell`, 16 spots), the player out of the top. No square wave: on the floor it lay like two roads.
- **A thing that grows must grow in the picture.** The lens backed off as fast as it grew: its reach over the lens's distance went 0.34 -> 0.32 through the ride. The lens was one cause, the curve the other: the landing alone swallows 20 and spent the
  growth in the first second. Now 0.33 -> 0.45 (1.37 times): reach 9 x (1 + 1.6 x (1 - 0.5 ^ (swallowed / 50))), 1.9 times at the most. **Measure the share of the picture, not the size.**
- **The view's numbers** (`CameraController.Seat`, the player's own yaw and pitch): distance 15 + 1.75 x its first reach + 0.3 a stud grown (+5 as it swells), its point 0.86 of its reach over the floor and 0.6 to the right, on critically damped springs
  (3.2 to 3.6 a second; the floor's height 5, so its hops are not the lens's). Under a roof the point is at most half way up: looking down from behind needs the rest. In the ride no frame changes its speed by 3 studs a second.
- **A gulp is seen to go up it**: a bulge from hem to tip in 0.55 s, and what it grew by waits for that gulp, then kicks its size past and back. Each size told by the server at once was growth nobody saw a cause for.
- **It looks back**: three times in the filmed ride (a stop, a turn of 48 degrees, a clump of 4, or the next gulp after a while) its face comes round to 58 degrees off the lens for 0.95 s, over the nearer shoulder. A round body can turn whole: where it goes and
  what floats in it keep a way of their own (`Keel`). A Slime Ball thrown ends the look.
- **Seen through blue, a warm body is grey** (0.38 of the skin over it). Each one inside wears its own `TEnemy.Pieces.Hero`, full bright, at 0.5 on the Highlight it already has (`Bodies.SetTint`, `HueOf`): no new Highlight, nothing written on a mesh. Its
  rider has a soft light behind (one Beam) and a near white lamp: a warm lamp turned the mint crown green.
- **Under a roof** the tip ducks by what its own bone measures (9.8 at the most under 10 studs).
- **Its face is laid last, on the skin the other bones made** (`giantSlimeFace`, called at the end of `giantSlimeMotion.Step`): a new move of the body needs nothing for the eyes. A new bone the skin hangs on is in `slimePoses.Skin` by itself (Models.md 147).
- **A Decal's `Color3` is a `Color3` of floats in an rbxmx.** A `Color3uint8` loads in lune and ror, and `rojo build` refuses the whole place. `check_served.sh` builds all three after every change of the kit.
- **Unseen in Studio**: whether a Highlight's fill is drawn over a see-through skin as ror draws it (else they are grey again), the order of the two skins, `ScaleTo` on the skinned body at each gulp, the root held up by its own speed, a phone.
  Below High a body far from the camera wears no Highlight, so no tint. The range's dummies take none.

## 148. Kill All The Monsters: Dragon Form, one leap from player to dragon (built 2026-12-31 from the film the user passed, `transform/preview/final4.mp4`; the real kinds of both sides filmed in ree / ror beside it, played by probe in the range and in a match)

`Client/Utils/dragonFormShow` (the picture of one), `dragonFormFx` (what it throws, kit `Effects.DragonFormFx`), `dragonFormClip` (the film's poses, packed), `bodyView` (the lens), `dragonBody` (the dragon). `Assets/effects/dragonform/film.sh` films it on the dig; `replay.py` films what another player's client sees of the same run.

- **The film's own numbers went in, not a description of it**: the player's limbs and the worn pieces' growth are the film's frames written out (`game_clip.py`), the flight is the dragon's live one with the change laid over it. Lens and dragon came out where the film has them on the first run.
- **A new body comes out of the old one's fire**: each piece arrives glowing in its own painting carried onto orange, gold and white (`make_hot.py`) and cools in a third of a second. The scales' own picture as the glow stayed red: the glow is the painting times the tint, so a red one never turns orange.
- **A strip that strikes throws to the side, not ahead**: pushed on along the way, the struck stood in front of the lens as a wall. Off to their own side at 2.2 to 1, and the dead by a blast under the dragon as it goes (`blasts`).
- **Its fire is the Dragon's, the house fire** (149): `dragonFireFx.Cubes` and the bigger `dragonFireFx.Flame` dress a host's emitters. Its lights go down over half a second when it is freed (`dragonFireFx.Dim`), and the pass's front burns down where it last stood.
- **A road of fire is a front, a carpet and what is left**: the front that stands up where the flame lands, lengths of road alight for 2.7 s, each few of them thrown from a place that stands still (149), and the server's burning floors under them. The floors alone read as a few sparks beside the film.
- What the fire leaves on the floor cools through brown. The kits' own scorch passes a dark red on its way: written over in the kit.
- A body that walks for 14 seconds lifts two or three small puffs a step. A blow's ring at each step was a cloud that never left.
- **A shake's direction is by chance, and a film shows one throw of it**: the flame's 3.8 went sideways in the film and four studs up in play. Every shake here stays under a stud; the weight of the flame and of the landing is one push on the view's recoil spring.
- **What the engine adds to a body cannot be seen offline**: the Jumping state's own push threw the root up, dropped it and started the leap again. A flight tells the Humanoid it falls and owns the root's speed from the first frame; in the air the dragon is drawn on its path, not on the root.
- A blow does not throw a dragon (`Steer.IsUnmoved`, asked by the one place that lays a knock on the player's body).
- A hidden body still throws its shadow: `CastShadow` goes off with it.
- **A wall is found by what coming down costs, not by a fixed reach** (2027-01-01; the user: "you need to make sure the player will impact to a wall before so you can end it smoothly"): its fire dies for 1 s, it waits up to 1.07 s for a beat and slides 32 studs on, so up to 130
  studs went by while it looked 65 ahead, braked in half a second and hung in the air. `dragonFormShow.ComesDown` says seconds and studs; the kind looks that far along the curve it is turning on (`openAhead`), lets go at the last beat that fits, and with less room than that flies
  slower the whole way (`easeOf`), never at the wall. The curve is looked along in short legs, two rays each, only until it has turned to its way (`STRAIGHT`): the rest is one leg (22 rays a look at most -> 8, 12 in a hard turn). Its body is told its pace in the air (`bodyInput.Pace`): read back off the slowed root, each frame slowed it again. Films and cases: `film.sh` with `"Walls":[[ahead, aside, wide, high, turned]]`, `preview/wall/`.
- **The way back** (`dragonFormBack`, its curves; `dragonBackFx`, its fire; Animations.md 90, "A body that goes back into a smaller one"; `Assets/models/Abilities/Dragon/transform/back/film.sh` films it): two pieces that change places do it at one heat. The big wings are gold by then,
  so the worn ones start gold too (`HotDragonWings`, `HotDragonTail`: their own painting as fire) and cool on the player. Neon copies laid over them were flat yellow over dark sails.
- **A lens on its way into a head wants no flame before it**: one big cube is a whole orange screen. In first person the way back throws cubes alone, and the body fades from 9.5 studs to 3.6.

## 149. Kill All The Monsters: the Dragon's fire, a jet from the mouth, a tornado of light and a fire that leaps (built 2026-12-31, its fire the house's since the third round the same day; filmed in ree / ror through the real server and client kinds; not seen in Studio, not played)

Fire Breath, Fire Tornado and Wildfire: the server's `AbilityService/Fires` (what burns, dealt in batches), the client's `GlobalClient/Utils/dragonFireFx` and `fireTornadoFx` (kit `Effects.DragonFireFx`, `Assets/effects/dragonfire`), the numbers both
sides read in `DragonFireCore`. Films: `film.sh` (`SRC`, `KIT`: another tree, another kit), several at once `try.sh`; `preview/round3`; the pixel round and the painted one whole in `versions/`.

- **Any fire is the house fire** (the user, on the pixel flame: "too much pixel art"; on the painted one: "wouldn't it be better do the fire like the fire debuff and the fire of the electric guitar"): the Guitar's `Blaze` and the burn's cubes at a dragon's size (`dragonFireFx.Look`): studded cubes no two alike, their
  burnt twin, points of light, a soft glow behind. No flame is drawn. What gives it mass is a few big cubes and wide edgeless glows, not more cubes.
- **A glow over the bright sky keeps `LightEmission` at 0.1 to 0.3**: added to the sky, orange is white.
- **A breath leaves the mouth and goes straight** (the user: "too much of an arc", "doesn't really comes out of the player head mouth"): from the drawn Head's lower half to a point 5.3 over the floor at its reach, level, sagging 0.4; first person: 1 stud under the eye, thin until it is well away. An arc of 8 studs
  had been there to show it over the front row from behind. What does it now: it starts as a tight jet and **grows along its way** (0.2 of its size at the mouth, 1.4 at three quarters), stays gold and orange through its far half (that half is what is seen from behind), throws big cubes up off the bodies it hits, and
  stands up as a wall where it lands. The strip on the floor (`Road`) is as wide as the blow. **Film a thing from its owner's camera, in a packed crowd, before any other.**
- **A fire ends as a fire ends** (the user: "the particles disappear almost in a snap"): cut off, the mouth thins over 0.26 s, what flies still lands, the wall burns down over 0.5 s after it, the light over 0.55 s, embers and a little smoke hang along the way, one last cough. Nothing is cleared, switched off or
  destroyed while it is seen (`stepEnding`; the tornado's `stepGoing`: its light opens and thins, its cubes fly out their time; a floor put out dies down from as strong as it burned; `dragonFireFx.Dim` for a light left behind). A mouth goes on being told where it is while it dies (`BreathEnd(key, true)`), or goes on as it last went.
- **The tornado's body is light: Beams that face the eye, each round the half of the funnel the eye sees** (`Wind`, `drawBands`), climbing and running the way it turns, gold at the foot, deep red at a lip that stands still. Fixed ribbons seen end-on were torn cloth. **A band ends `SHORT` (13 degrees) of the outline
  as seen from where the eye is**: right on it, it is end-on and splinters. The cubes ride outside it on a part that turns (`LockedToPart`), bigger toward the lip.
- **A Highlight is drawn over every particle and Beam**: what the tornado lifts and kills wears none, or a crowd of them is a brown wall before the fire. The lifted are drawn at half the orbit the server has them on (`INSIDE`), so they are seen through the light; one within 14 studs of the lens is held under the floor.
- **A Beam's picture runs from Attachment0 to Attachment1 with a positive `TextureSpeed`.**
- **A fast stream is thrown nearly pixel by pixel** (`HOSE_GATHER`), its three lanes out of step: in bursts of three at 90 studs a second it was a string of balls.
- `voxels.Paint` picks its sheet by an emitter's LightEmission, then writes its own LightEmission and Brightness: what is set before it is lost, what is set after it stays.
- **Beats**: the chest fills for 0.1 s (a light, motes drawn in, the worn chest's `dragonWorn.Glow`), it breaks out with the kick, its way follows the sweep on a spring, its head rolls on over the floor (two wheels of fire going out), it splashes up off bodies and walls, and it coughs once 0.36 s after it is cut.
- **A crowd dies down the line, not in one frame**: each blow is dealt in six bands over 0.17 s, 1.25 times as hard at the mouth and 0.8 at its end, and the near ones are shoved back.
- **A burning body wears one flame**: an emitter stays with one body while it burns (2, 3 or 4 of them by tier), one more goes round the rest. The same cubes spread over everybody were loose squares.
- **Bodies it throws are turned off the way to the caster and the view.**
- **Fire leaping from body to body goes just over the heads** (1.5 studs and 0.3 of the way): at chest height the crowd hides it, and at nearly twice that many leaps are a second cloud in the sky.
- **A host stands still until the last it threw is dead** (`dragonFireFx.Rested`, 2026-12-31; the user: "the particles coming out of the fire of the ground flicker too much"): the engine draws a whole emitter by where its part stands now (6), so hosts that went round all the fires in turns
  took the cubes over the last one with them. Ten fires before a camera at rest changed order 1,978 times a second, a Dragon Form's road 16,800; now 0 and 32. Fires past the first six share a bed, a box over those side by side; a burst's copies are kept apart (`kitLayers.KeepApart`); a wandering stream saves up a
  handful and throws it from a host at rest. No two emitters of one place share a ZOffset (`setApart`). `Assets/effects/dragonfire/flicker/lab.sh <scene>` counts the changes, `counts.sh` for every scene and tier; ror sorts as the engine does (its docs/particles.md), so a film shows it.
- **A cube is born small and opens over its first frames**: born at half its size and at its brightest, each was a flash.
- **Dust is Bull Rush's, whole** (`MinotaurFx.Plough`; the user, of the Dragon Form's: "not on the style of all the other smoke of the game"): one pale tone (196, 186, 170) that no light touches, clumps of three or more overlapping puffs, near solid as they open, twice as wide by a third of their life, turning,
  gone thin in 0.45 to 0.75 s. Two tones of the floor, one puff a place, all the same size and as far apart, were a ring of brown balls with a yellow edge.
- **Count a kit's own particles by their real lives**, not by `fxBudget.Alive`, which holds the guns and the deaths too. In a crowd of 90, the most at once (the Dragon's own, and the screen's estimate): High 569 and 791 for a breath, 533 and 599 for the tornado; Low 128 and 185, 141 and 149.
- In ror an emitter that leaves the view keeps its last particles hanging in the air for good.
- **Unseen in Studio**: the worn chest's light and the wings' beats at the right moment (ror records no EmissiveStrength), the bands' order, the range, what the tornado's 11 Beams (7 on Low) cost a phone.

## 150. Kill All The Monsters: the Slime Blaster, blobs that swell on a body and pop down a crowd (built 2026-12-31; filmed in ree / ror through the real controller, viewmodel, body pose and rule; not seen in Studio, not played)

`TGun.Spell` "Blob". One rule, `SlimeBlasterCore`, dealt by the match (`WeaponService/Spells/Blob`), the range (`rangeBlaster`) and the balance tools (`crowd.luau`); told over `NetworkClasses.SlimeBlaster` (`Spat`, `Stuck`, `Popped`, `Dried`);
drawn by `SlimeBlasterController` over `slimeBlasterFx` (blobs and pops), `slimeBlasterAction` (the slime in the gun) and `slimeBlasterSounds` (silent until its takes are made). Films and how to make them: `Assets/effects/slimeblaster/README.md`; the server's half is
checked by `lune run tools/lune/slimeblaster.luau "$PWD"`.

- **The swelling is three models riding the body**, one size a blob, each coming in small on a spring that goes over, and never a write to the monster (no Size, no Highlight). 14, 26 or 44 bodies wear them by tier; the least fed gives its place up.
- Its puddle, its fat drops and the splat of each pop are the class's smooth ones since the same day (152, rounds 2 and 3).
- **A blob goes over the crowd onto the body it is for**, so the one in the middle can be fed; only a wall stops it. The aim is on the body being fed and goes on from a full one (`WeaponController.SpellAims`, `SlimeBlasterCore.Pick`): with no such rule a hold on the trigger put one blob on each body that
  walked across the crosshair, and nothing popped.
- **The shooter's own blob leaves on the press** and takes the server's word as it comes; it adds its load as it lands, and a body no word ever comes for lets go of it by itself.
- **A chain is heard and seen pop by pop, so only its first is whole**: crown, fat drops, glow and light are one in 0.55 s at the most; the rest are a burst and their puddle. All of them whole were one white cloud with no pop in it. The full ones waiting their turn (0.09 s apart) are half the fun: screwed-up faces all over the crowd.
- **No square and no ring of its own** (sent back 2026-12-31: its reach lay on the floor as a white outline): what lands is wet drops and one soft glint in the jelly's blue, and the floor's mark is the puddle, its ragged points out as far as it hurts, jelly running out low onto it. The white squares left on
  the bodies are the game's own hit (`EnemyFx.Hit`'s `Core`, thrown by `enemyImpacts` for every weapon's hit, its picture loaded: painted magenta in a film, they came out magenta); a pop that reaches six throws six at once.
- **The pale jelly came out white in the game's own sun**: its maps are tinted a little deeper (`TINT`).
- **First person**: within 13 studs a pop has no glint, no glow, no crown and a third of its drops; a stuck blob within 11 is drawn down to 0.55 of its size. No ring at the mouth there: it stood on the crosshair.
- **The slime in the gun turns round to look at its holder** 3.5 s after the last shot: in first person its face, which looks away all fight, fills the hand. A chain of four or more has it hopping with its eyes shut.
- **A part that is resized about a pivot is placed again with every Size it takes**, even on a body that stands still: the blobs on a boss sank as they grew.
- Particles alive at the most, 60 monsters and a chain of 30 pops: 550 in all on High, 186 on Low, the deaths' bricks counted in.
- **Not there yet**: its sounds (`Assets/sounds/Abilities/SlimeDragon/cues_slimeblaster.md`), gold and paint.

## 151. Kill All The Monsters: the Dragon Claws, a swing that flies on by itself and a hand ten times the size (2026-12-31, four rounds; the flying claw, the stance and the giant's way out the user's yes on their films; not seen in Studio, not played)

`MeleeRules/DragonClaw` (who is hit), `clawMotion` over `meleeMotion` (the body, the arm, twelve joints of the hand), `meleeKinds/DragonClaw` (keys and sounds), `meleeFx/DragonClaw` on `Effects.DragonClawFx` (`Assets/effects/dragonclaw`). The cuts are the Knight
Sword's strokes (`meleeStroke`, one Beam an edge) that fly on as the Scythe's crescent does, the giant's slabs and bricks the Lawn Mower's. `film.sh <name> <seconds> '<context>'` films it with 80 bodies, a boss, on Low, walking or from above with the dealt hits drawn on; `live.py` counts its particles.

- **The swing itself flies, and nothing marks the floor** (round 3). The talons go round their holder's chest on one arc (4.6 studs in third person, 3.1 in first, about 150 degrees), so three edges are drawn behind three of them along that real way (`trace`, `meleeStroke.Follow`); as the
  blow lands the same claw leaves the hand and flies on bent as it was, 100 studs a second, a little wider, and crumbles into cubes at its reach. Two looks before it were sent back: three flat crescents standing apart in three lanes ("It doesn't look good if you see the claws vfx sideways":
  loose blades no hand had made), then gouges in the floor under the new cuts ("the marks go straight but the marks go in a swing motion horizontally").
- **What is drawn is what is dealt, from one place**: `Rule.ArcAt` says where the claw is, the server cuts by it and the effects lay their Beams on it. Every body once, the middle of the bow first; a boss by the three edges, one after another. The X is two of them and cuts too.
- **An edge is right from every side when it is a thin line bent in the air** that turns to the eye (`Scratch`: white heart, gold, amber rim, flat tones), three of them a stud or two apart. A picture of a whole claw on one sheet is right from the front alone. **Filmed from beside first.**
- **The three fly as one, by the middle one's way**: each by its own they drew apart and crossed, seen from beside.
- **The order never leaves the hand on the wrong side**: left, right, down, right, left, giant. Each rake begins where the last one ended.
- **The weapon is its own giant**: the held model's meshes copied once, 10.4 times the size, posed by the same joints. No second model, no second paint. Its points are what stands where the rule says: `clawMotion.TalonAt` takes the point's true place on the mesh
  (the bottom of its far end). Guessed at a third of its height it hung 5 studs over the floor it was to dig in.
- **It comes down wrist over talons** (84 degrees, leaning to 38 as it digs in). Tipped the other way up, its cut wrist came down first and stood in the player's face.
- **Something big that crosses in front of everybody is not drawn for a camera inside it** (`LENS`): a teammate stood in its way had a screen of dark red for a fifth of a second.
- **First person's claw is laid nearer the eye and as much smaller** (half its way as it leaves the hand, 0.62 within 14 studs: `CLOSE_FROM`, `CLOSE_FAR`): the same picture, in front of the bodies that stand between. A Beam's `ZOffset` is no way to it: it moves a mark outward on the screen, off its own glow.
- **The palm turns up in first person** as it blazes (the forearm rolled 108 degrees): the back of a hand hides its own fire. Its burst is few there (`PALM_CLOSE`): twelve embers by the eye hung for 0.3 s exactly where the giant lands.
- **The fire climbs in two ways**: the `Fire` part's glow (0.5 to 2.1, beating at five; ror draws none of it) and flames out of the same part, 9 a second for each rake held. From the palm's middle they were all inside the hand: a flame on a thick thing comes from
  its surface, and is drawn a little toward the camera (`ZOffset`).
- **A talon's trail lives 0.065 s.** The hand goes 40 degrees in a frame and the talons hook as it goes: at 0.11 s the trail showed every corner of that.
- **On Low** a crowd's bites are thinned by the tier twice over (each burst, and how many bodies get one). By their real lives, through 80 bodies: 293 of its own from bursts at the most on High, 146 on Low.
- With the hand hidden (the Dragon Form, a scene) the flames go out: an emitter on a part nobody sees still burns.
- A lamp's colour is a `Color3` of floats too (147), or `rojo build` refuses the place.

**Round 2, a claw on each hand** (2026-12-31, the user: the marks were "too much pixel art"; films only, not seen in Studio): `make_pictures.py`, before and now in `Assets/effects/dragonclaw/preview/round2/before_now.mp4`. Its marks and the X were drawn again in round 3 (above); what holds of it:

- **A gouge (the giant's furrows, the only ones left) is a picture a whole cut, stretched, never a strip repeated**: two of them by turns (`GougeHot1/2` over `GougeChar1/2`), dark torn lips with the hot line inside. It cools through 14 kept colours: six were seen as steps.
- **A stroke half laid is thin too** (its width follows how much of it there is), or the first frame of it is a slab.
- **First person lays the tear at 0.44 of its way and as much smaller**, and the giant with it until it is clear of it, or it comes out of a place behind it. The tear stays where the X was cut while the X flies on, and it is small (7.5): at 11 it hid the X.
- **Few cubes on the one big shape**: the burst that was right for a blow hid the X for a quarter of a second.

**Round 4, the giant hauls itself out** (2026-12-31; the motion of it: Animations.md 89, "A hold that is alive"): out of the tear at 0.225 s, down at 0.76, across by 1.06, burnt by about 1.5 (`Rule.Tune.GIANT`; `EXPOSED`, `SIZES`, `TURNS`, `LEANS` in `meleeFx/DragonClaw`).

- **It comes down where the X was cut**, wherever its holder has gone since: rule and picture take the X's place and way. Following them for half a second, a turn of the view swung a hand of 30 studs about the sky.
- **The tear answers it**: dragged wider while the fingers hold its rim, shut once the cuff is through.
- **By the eye no flames until it hangs, and it is smaller in the tear** (`CLOSE_SIZE`): first person had only cubes to show for it.
- **The two sounds were not cut again**: GiantFall is loud from 0.1 to 0.5 s, which is the haul and the fall. The talon's scrape is silent, decided.
- Its own burst particles at the most 258 on High and 109 on Low (306 and 152 before).

## 152. Kill All The Monsters: the Slime Ball and the Bounce Pad, jelly seen over a crowd (built 2026-12-31; filmed in ree / ror through the real server and client kinds)

The Slime class's two abilities: `AbilityController/Kinds/SlimeBall` and `BouncePad` over `GlobalClient/Utils/slimeFx` (kit `Effects.SlimeFx`), `slimeBallFx`, `bouncePadFx` and `flungBodies`. Sources, films,
the particles counted on High and Low: `Assets/effects/slime/README.md`. Checked by `lune run tools/lune/slime.luau "$PWD"` and `fling.luau "$PWD"`.

- **A move in a crowd is judged from its player's camera, and told over the heads.** The first round was right from the side and a blue dot from behind the player. So a ball is drawn 5, 3.65, 2.65 and 1.75 studs
  tall, and splits at a top 8 studs up: slapped on a head, thrown up as one, drawn out and pinched, the two hanging face to face, then down onto their own (`SlimeBallCore`'s RISES, PARTS, LEAVES).
- **A payoff of eight is a chain, not a puff**: the server gives each of the last ones a turn of its own, 0.05 s apart, all within 0.35 s (`CHAIN`), however far apart their parents landed.
- **A splash is few big painted shapes, not more particles**: a crown of blunt tongues round the pad, a small one under a body come down, a cap of jelly on a hit head that slides off (`slimeFx.Crown`, `Cap`;
  meshes from `make_slime_shapes.py`, grown by their SpecialMesh's Scale). A tongue with a round drop at its tip, one pointed, or one stretched thin all read as something else (thin and tall with a cut head: ice crystals).
- **The bodies carry the blow** (`flungBodies.Nudge`): pressed into the floor and back under a ball, hopping as the pad's ring passes, bowled over by one that lands on them. By how they are placed alone:
  an enemy mesh's Size is never written.
- **A floor of marks is four puddles, no two alike, merged and capped** (`slimeFx.Puddle`): never the same one twice running, none beside a fresh one, 30 at once on High, 10 on Low.
- **A particle is drawn twice its Size across**: the first wet print lay twice as wide as its pad. The kit's makers take the width wanted; a film from straight above with the dealt reach drawn on shows it.
- **Round the eye itself a burst is thinned to a tenth** (`slimeFx`'s EYE): a pad at one's own feet in first person was a white screen.

### Rounds 2 and 3: smooth and flat (the user, 2026-12-31: "too much pixel art ... the marks on the floor of the slime"; then of the glossy ones: "the slime decal looks strange honestly, not fitting the game")

For all four: Slime Ball, Bounce Pad, Giant Slime, Slime Blaster. Round 2's gloss, bevel, dark edge and long thin fingers were an illustration lying on toys; of round 3's three flat puddles the user picked A, in the game since. `Assets/effects/slime/preview/round3/puddles.mp4` (the three),
`tint.jpg` (A's blue before and after); filmed in ree / ror, not seen in Studio. The slimes and the flying cubes are as they were.

- **Wet things are flat** (`flat.py`): a field filled in two close tones of one blue, a lighter middle inside a deeper rim, each a clean smooth shape, the floor's studs seen through; broad short lobes and a drop or two thrown clear. No light, glint, bevel or outline drawn.
  The shape is a distance field (`jelly.py`): round things run together, so an edge is a curve and a neck a liquid's.
- **A puddle's whole life is in its flipbook** (4 x 4, `FlipbookMode` OneShot, frames blended): it lands, runs out past its size, draws back, heaves, dries inward to beads. The emitter only grows it for its first tenth and fades nothing.
  The field is blurred as it is eaten, or a drying puddle has corners.
- **It takes the place's light (`LightInfluence` 1), and its tones are chosen on two floors**: unlit it was a lamp in the Lobby's grey; lit, with the slimes' own sky blue, the arenas' sun and grade lifted it to pale cyan on the dig's sand.
  The cure was the hue, not less light: green and red taken out of the tones (`#2270df` rim, `#2f84ea` middle). Brightness is no lever here: it scales only what is unlit (0.7 and 0.88 were the same picture, pixel for pixel, on both floors).
- **No square on anything wet**: the white panes were the square ring, the square print and its frame, more than the splat itself. A wave of jelly (`lip`) runs out in their place, a blow's heart is a soft glow, a ball that bursts in the air is a splat looking at the eye (`Splat`).
  A ring with beads on it, looking at the eye, was a cog, and so was a splat with a hole in it.
- The stud bricks that slapped flat were cyan tiles: they are round drops now (`Drop`), drawn out along their fall.

## 153. Kill All The Monsters: Dragon's Hoard, a flying chest that rains its own coins (built 2026-12-31 from the film the user passed, `Assets/effects/dragonhoard/preview/dragonhoard_2.mp4`; filmed in ree / ror, not seen in Studio, not played)

The Dragon bundle's accessory: `EquipmentWearController/DragonHoard` (how it flies), `EquipmentTricksController/Tricks/Hoard` (when) and `Client/Utils/dragonHoardFx` (coins and fire; its kit is made in code, in the house fire of 149; the
coins are `Models.Coin`). Sources and films: `Assets/effects/dragonhoard` (its README).

- **The wings carry it**: all its lift is in the downstroke and it sinks between two, so it is never on a line; behind its wearer it beats quicker, at their run it beats twice and dives with its wings folded.
- **How full it is is the piece itself**: three heaps, the lid lying on them, gold to orange to white-hot, and past half the lid rattles. Out of play it is full, still and no hotter than gold: a tell never runs in the lobby.
- **A coin is seen, its flame is not a comet**: the trail is under half the coin's width and a tenth of a second long. Round 1's were longer than the coins and read as fireballs.
- **The burst is a spout**: small gold coins thrown wide on every side with the first, the white-hot ones that count each on an arc of its own out of its way. One column hid what came down.
- **It lands on the heads**: over a packed crowd what hits a chest or the floor is not seen. Then one bounce off, and it lies and cools. The dead near it are thrown burning (`blasts.Add`).
- **The chest keeps over the heads round it** (`HeadsNear`, looked at eight times a second, at most 3 studs up): among 80 bodies it was lost behind them.
- **In first person the chest is out of the view**, so one coin in three is aimed by the server where its wearer looks, off the middle: seen, never in the sights nor the face.
- Its coins, its streams and its clock stop with the match (`heldFx`).

## 154. Kill All The Monsters: the Giant Hands, a giant's hand out of the floor (2027-01-01, in the game)

`Assets/effects/gianthands/NOTES.md` has what was sent back and why. The rules that carry over:
- **Each beat has a shape of its own** (up and narrow, wide and low, out between the fingers, a wall along the seam): two alike read as one.
- **Nothing runs over the floor from the holder to the hand** (the user, 2027-01-01: "remove the trail of debris going from the player towards where the hand goes out"; drawn branches, then floor blocks heaved up along the way, both went): the arm's move says whose hand it is. Round the hole: blocks that fall outward from the hand, and the Double Axe's unforked cracks.
- All that flies is thrown away from the holder, or it reaches the lens; a crown of slabs never stands higher than the hand in it.
