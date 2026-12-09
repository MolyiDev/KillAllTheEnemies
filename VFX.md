# VFX

> **Carried over from Ballarc (Last Wave) on 2026-11-20.** The method, the engine facts and the measured lessons
> apply here; the old game's look does not. Kill All The Monsters is not pixel art and not anime: maps are stud-style
> (LEGO-like bricks at real scale), UI is sleek and modern (`UIMatt.md` is the designer's spec). Sections named after
> a Last Wave weapon, boss or screen are worked examples. A path that does not exist in this repo (`Assets/...`,
> `tools/vfx/...`, a `src/Survivors/...` module) is in `../Ballarc`; `../Anime Zombie Survival` holds the enemy rig,
> map and burst pipelines this repo's `tools/` came from.

What building effects in this project has taught, in the order it will cost you. It sits beside
[Animations.md](Animations.md), [Models.md](Models.md), [Textures.md](Textures.md) and [UI.md](UI.md). The first
entry is the Spitter's spit (`src/FeedTheCore/Client/Utils/SpitVfx.luau`), which is also the worked example for
everything below.

**Do not use the stock sprites in `ReplicatedStorage.Effects.VFX`** (`SlimeSmall`, `SlimeMedium`, `SlimeBig`, and the
other Visuality sprites the uploader made): they were upscaled SOFT and read as smeared, pixelated blobs in play, and
the user has rejected them on sight. For goo and drops use the crisp blood blob through `Client/Utils/BlobBurst`,
tinted by the emitter (section 7). For anything else, make a crisp sprite the same way (section 7, "Use only CRISP
textures") rather than reaching for what is in the folder. The weather's own sprites (`Droplet`, the rain splashes,
the ripple, the puddles) were scaled nearest-neighbour and are fine. Still on the old ones, to replace: the spit's
landing burst (`SlimeMedium`, `SlimeBig` charged) and the burst where a parried spit ends (`SlimeMedium`).

---

## 1. Judging an effect: put the variants side by side

**An effect is chosen by eye, and the eye needs them next to each other.** Describing four spit styles in chat
got nowhere; standing them side by side settled it in one look. So an effect with more than one candidate is
**filmed offline, the variants side by side** (`ror`, section 25), on the real rig with the real clips and numbers,
each named in the film.

**There are no in-game benches in Kill All The Monsters** (the user, 2026-12-09: "we don't use that anymore"). The
console benches this section once described (`vfxbench`, `telebench`, `pistolbench`, `bulletbench`, `itembench`,
the guns' bench) and their controllers were removed; the sections below that name one are history. Never add a
console command that stands effects in the world: film them.

- **Once the user picks, delete the losers**: a styles table nobody will change again is code to read and a cost to
  carry.
- **Variants differ in what they DRAW, not only in how it moves.** Four motions of one plain sprite were rejected
  outright ("I want the actual vfx variants to look different, not only the animations", the Shovel's footprint,
  section 21). Draw a sprite a candidate, each with the motion that suits it. And nothing the user is shown may sit
  still and vanish in one frame.

- **A change to motion is filmed Before and After.** When an existing piece's motion is reworked (Animations.md 15),
  the film shows the old motion beside the new, labelled `<piece> Before` / `<piece> After` (`vfxpacks/sweep/pair.sh`
  films any kit's pair). The old pose lives in the film's own files only, never in the shipped module.

**Keep what the user picks, and write down why the others lost** (section 3). A style that lost is still worth
its line in the notes, so nobody builds it again.

## 2. Checking an effect you cannot see

`capture_screenshot` is edit-mode only, so nothing drawn in a playtest can be looked at by an agent. What can
be checked:

- **That it runs**: a throwaway `LocalScript` under `StarterPlayer.StarterPlayerScripts` (created in edit mode,
  deleted after) that waits for the client to boot, calls the effect, and prints what it finds: how many parts
  are live, a decal's `Color3`, a size. `get_playtest_output` shows the prints and any error. An error in a
  per-frame loop prints every frame, so a quiet output means the whole path ran.
- **That the server side behaves**: `run_luau_live`, and wrapping a `Network.Server.<Ns>.<Event>.FireAll` to log
  what goes on the wire (see memory `reference_tripwire_ftc_playtest`).
- **How a value moves over time**: have the probe sample it every 0.1 s and print the list once (a light's
  `Brightness` over a throw is how its fade was checked: 2.00, 1.54, 0.79, 0.15, 0).
- **A moment you cannot time by hand, driven from the server**: a parry is `ParryService.Open(character, sword, aim,
  melee.Parry, melee.Range * melee.Parry.RangeMultiplier)` opened when an analytic spit (its `SpitSpawned`
  origin, velocity and gravity) is 10 studs out; a lightning strike is `WeatherService.StrikeAt(pos)`. The Sword's
  own `Parry` has gates a server call does not pass.
- **Keep the test lord alive**: three spits down a 20 HP lord, a downed lord drops out of every enemy's targets, and
  the Core going out resets the world under the test. Swap `CharacterService.Damage` for a no-op in
  `run_luau_live` for the test and put it back after.
- **A clip that plays with nothing coming of it: count each hop, never guess.** "The Nest plays its Spawn and nothing
  comes out" was settled in two passes: on the server, wrap `Network.Server.Enemies.AttackStarted.FireList`,
  `Brooded.FireList` and `EnemiesService.SpawnBrood` and log each with a time (5 starts, 5 releases 1.03 s after, 5
  bodies announced); on the client, hook the model's `Animator.AnimationPlayed` and `Workspace.Enemies.ChildAdded`
  (every Spawn followed by a body 1.02 s later). Wrap a service function through the module table: a call made as
  `EnemiesService.SpawnBrood(...)` looks the field up at call time, so the wrapper sees it.
- **Keep a probe light.** A probe that walked `workspace:GetDescendants()` every Heartbeat stalled the playtest so
  badly that `run_luau_live` timed out at its 30 s limit. Watch the one folder that matters (`Workspace.Enemies`,
  where EnemiesController parents every body, and `Workspace.<Effect>` for an effect's own parts) through
  `ChildAdded`, or sample it every 0.1-2 s.
- **Before any of it, check Studio has the new code** (`grep_scripts` for something the change added): without
  `rojo serve` running the playtest runs the old scripts. And a playtest's server Heartbeat runs at 240 Hz, so time a
  probe with `os.clock()`, never by counting frames (Models.md §5).
- **Delete the probe as soon as `start_playtest` returns.** The play session runs its own copy, so the edit-mode
  script can go at once and is never saved into the place by accident. **In Last Wave's Survivors place that did not
  hold (2026-11-09)**: deleted straight after `start_playtest`, the probe never ran on the client (the player joins
  late, after the delete). There, keep the probe until `stop_playtest`, delete it then, and say it was in the place.
- **Count the slots a pool actually used, not its instances.** MortarHatFx's rings make every slot (32 Attachments)
  on first use, so counting Terrain attachments by name says only that a template was reached. Read something the
  code writes per use instead (the scorch's Rotation: 12 shells showed all four burns at three turns, 2026-11-12).
- **Not how it looks.** Say so in the report and let the user judge it on a film.

If `start_playtest` keeps failing with "a previous one is still in progress" in `get_output_log`, Studio is
stuck; ask the user to press Stop.

## 3. What makes a spit read as a spit (the Spitter's, shipped)

Measured against the user's eye on the bench, 2026-09-26. The code is `Client/Utils/SpitVfx.luau`; the bench is
`spitbench` (the spit and the charged spit side by side).

- **A sphere reads as a cannonball.** What makes a thing read as SPAT is that it is not solid: it stretches
  along its flight, it sheds drops that fall away under it, and it bursts into a splash that stays on the floor.
- **The glob**: one blob stretched along its flight by its speed (`1 + speed / 45`, capped at 2.1, thinned by
  `1 / sqrt(stretch)` so it keeps its volume), Neon bile green `(150, 196, 40)`, a short goo trail, and drops shed
  behind it. The drops are PARTICLES, a round glowing dot: the glob owns one emitter for its flight and leaves a
  TRAIL of dots where it has been (`Effects.SpitTrail`: barely falling, drifting, 10 a second, 12 charged; shed
  forward and falling at 16-32 a second they read as a stream pouring straight down, not a trail), the charge owns one
  for its drool, and the splat throws `Effects.SpitDrop` through `BlobBurst` in acid, sizes varying drop to drop
  through the Size sequence's envelope. They were pooled Neon Ball parts moved from Lua every frame.
- **The dot is the reference dot (`Assets/effects/Dot.png`) with a round core** (`Assets/effects/make_circle_dot.py`,
  `rbxassetid://95624436217204`, on `SpitDrop`, `SpitTrail` and `SpitDrool`). The reference's core is a solid 80-texel
  SQUARE in 346; the circle is that width, its edge supersampled, and its glow is the reference's measured along the
  axes (straight out from the square's flat edge) laid back down by distance from the centre. Before it the dot was
  the reference's alpha averaged over rings (`make_glow_dot.py`), which blurred the square's corners into the glow;
  before that, a solid core to half the radius with a short glow, whose hard edge read as pixelated at particle size.
  Keep the texture white under its faint texels: the reference is black there, which filters into a dark fringe.
- **Everything the Spitter throws is lit the same**: its acid blobs are `Effects.SpitBlob`, the blob with
  `LightEmission` 0.6 and `LightInfluence` 0 like the dots. Through the plain `Blob` (lit by the scene, as the Nest's
  blood rightly is) they read dark and nearly invisible beside the glowing dots.
- **The charged one is the same glob, only bigger** (its data `Size` 1.1 against 0.6), with twice the drops and a
  bigger landing. A dark core inside a translucent glowing rim was tried and **read as an EYE** (the rim outlines the
  dark middle like an iris). The user wanted the same shape bigger, not a different object.
- **Everything that lands is acid green `(160, 255, 50)`, not bile**, because bile vanishes on grass and acid green
  does not: the flung drops, the goo burst (`SlimeMedium` / `SlimeBig`), the ground rings, the puddle.
- **Goo thrown off the glob is the Nest's crisp blob (`Client/Utils/BlobBurst`), in the PUDDLE's green**: the acid
  through the emitter's `Brightness` 2.2, the same push the puddle decal gets. Off the lips as the glob leaves, off
  them as a hit cuts the charge, and off the glob where a parry catches it. It replaced `SlimeSmall`, which was soft
  and in a bile the user found too dark to read. A parried glob then flies back at twice the speed it was caught at,
  so it is seen crossing the field before the damage lands (at the Pistol's 260 it arrived on the same frame).
- **The puddle is a TEXTURE**: the rain's own template (`Effects.VFX.Puddle1` / `Puddle2`, a flat part carrying a
  water decal, the ones `Client/Decorations/Variants` stamps in the swamp), its decal tinted. A Neon cylinder was the
  first version and read as a plastic plate. It is laid only where a spit met the FLOOR (`SpitLanded`'s last field is
  how long it lies, 0 for none): one that struck a lord, the Core or a building splashes and leaves nothing. The rain
  lays no ripple ring in any puddle, this one, the Nest's blood or the swamp's water (`Client/Utils/Puddles`).
- **The pool is an ACID POOL, and it hurts** (L4D2's Spitter's, 2026-09-27): the server keeps it and deals
  `PoolDamage` of the spit's hit every second, on a 0.5 s tick, to every lord standing in it, for `PoolSeconds` (4, the
  charged 7) until it fades (`ProjectileService` pools). Everything drawn on it says so: it spreads over 0.8 s on the
  same curve the server hurts inside (`EnemiesCore.SpitPoolRadius`, so the glow IS the ground that hurts), glows
  brighter than a decal otherwise does (2.8x) with a slow pulse, bubbles with the crisp blob (an emitter under the
  pool part, which emits across the part's box), then dims to a plain wet green and fades as it stops hurting. **Do not
  draw danger that does not hurt**: the living pool was first built as decoration, and the user's rule was that
  effects exist to warn the player off something real, so a pool that glows for 4 s has to bite for 4 s.
- **Two L4D2 pieces lost on the bench and were taken out**: a DARK olive glob with the pool as the only glowing thing
  (the user wants the radioactive bright glob: keep the Neon bile), and a sagging goo strand of Beams behind the glob
  (the plain trail stays).
- **Brightening a decal**: its `Color3` multiplies the texture and takes values ABOVE 1, which over-brightens it.
  The puddle is the acid green times 2.2. That is as bright as a decal gets; it still does not glow in a dark scene
  the way Neon does, and the user accepted that over the cost of anything that would (section 5).
- **Three styles lost on the bench and were deleted**: Mouthful (a lead glob with smaller ones on its path), Acid
  (L4D2's: dark core, glowing trail, smoke, a pool that bubbles and lights the ground) and Jelly (a see-through glob
  that wobbles). The user picked the glob.

What other games do, for the next enemy projectile: L4D2's Spitter throws a glob that trails green and bursts into
a spreading acid pool that glows in the dark and stays for a while (its trail was toned down in a 2022 patch, and a
heat haze was added over the pool); stylised goo is a stretched glob, droplets flung in arcs on impact, and a splat
decal on the ground that fades.

## 4. A charge-up: reuse the Revolver's

The Revolver's charge is the picture the player has already learned as "something is building at that point", so
an enemy winding up a big attack speaks it too.

- **The streaks are `Client/Utils/Gather`**, built for exactly this ("an enemy winding up a blow" is in its header).
  They are Beams between two attachments on a host part, not particles or trails; the header says why (an emitter's
  shape is sized only by its parent part and its particles stop on lifetime, not on arrival; a Trail smears its
  host's movement into world space). `SetLevel` steps it up in notches, `Pulse` flares it on a beat, and
  `SetDeadline` makes the last streaks arrive on the release frame.
- **Only the streaks step. Anything that GLOWS rises smoothly** on the wind-up's own clock (`smooth(t / delay)`).
  The first charge sized its ball and set its light off the notches, and the user saw the light "just appearing
  instead of going up slowly": each notch was a snap. Notches belong to the streaks, where a pulse marks them.
- **The ball is NOT `Kindle` on an enemy.** `Kindle.new` refuses a mount without authored `Core` and `Shell` parts
  and a `PointLight`, on a BasePart host, by design. The Spitter builds its own two Neon spheres and a light.
- **Following a bone**: a Beam or a sphere has to hang off a BasePart, and a mouth moves with the Head bone. The host
  is an invisible anchored Part CFramed every frame to `head.TransformedWorldCFrame * offset`, the offset measured
  ONCE from the bones at rest: `head.WorldCFrame:ToObjectSpace(root.WorldCFrame * MOUTH_REST)`. `WorldCFrame` is the
  rest pose, `TransformedWorldCFrame` the animated one; mixing them up freezes the effect at rest or bakes one frame's
  pose into the offset.
- **The ball IS what is thrown.** The glob that comes over the wire (`SpitVfx.Shot(size, isCharged, from)`) takes the
  ball off the nearest Spitter's lips (its kind, within 5 studs, at or 0.15 s short of its release): the ball goes, and
  the glob starts where it was and at its size, easing onto the server's curve and out to its own size over 0.2 s.
  Past the release the ball rides the lips up to 0.25 s waiting for it, and only bursts there if none comes. Before
  this the ball popped on the lips and a bigger glob appeared from the server's fixed mouth point, and the user saw a
  disconnection between the charge and the throw. The data's `Mouth` is the clip's lips on the release frame (the
  ball's point) so the gap left to ease is a network jitter, not a design one: 0.00-0.12 studs on the bench.
- **What rises smoothly falls smoothly.** The charge's light rose over the whole wind-up and was cut to 0 in one frame
  when the ball went, and the user caught it: it read as a light switched off. It now dies away over 0.4 s, eased and
  riding the mouth, whichever way the ball goes (thrown, fizzled by a hit, burst with no glob).
- **Tie it to the clip**: hand the charge the attack's `AnimationTrack`. If the track stops or fades before the
  release (a hit staggered the body), it fizzles instead of being thrown.
- **What makes the charged one read as bigger** before it leaves: twice the streaks from further out, a ball twice
  the size that trembles harder as it builds (jitter growing with `t^2`), and heavier drool.

## 5. Budget: an effect is drawn hundreds of times at once

Enemy counts reach the hundreds, so an enemy's effect is costed at a full wave of them (the user: "we can have
255 spitters spitting 255 balls and making a lot of puddles"). The rules the spit was rewritten to:

- **Pool everything that is made per shot** (`ObjectPooler`): the glob, every drop, every puddle. Build a per-BODY
  rig (the Spitter's charge: host part, ball, shell, light, both gathers) once on its first use and reuse it; a
  `Gather`'s streaks are built with it, so a gather per throw is dozens of Beams a throw.
- **A pool that never grows is the budget.** `ObjectPooler.new(template, n, 0, ...)` hands back nil once empty, and
  `BlobBurst` holds each template's emitters to 64: past either cap, the extra is simply not drawn, with no counting
  code. A thing that emits every frame for a while (a glob shedding, a charge drooling) OWNS one emitter for that
  time instead of taking a burst slot per emit, which would hold ~11 slots per glob in flight.
- **One Heartbeat, plain arrays**, swap-remove on retire. No per-effect connections and no `task.delay` (a retiring
  glob waits out its trail in a list the same Heartbeat walks).
- **No light, no SurfaceGui on anything there can be hundreds of.** A `PointLight` per puddle and a `SurfaceGui`
  (`LightInfluence = 0`, `Brightness` above 1: the one way to make a decal's texture glow) were built and taken out
  again on cost: each SurfaceGui is a GUI render target, each light a lighting source. They are fine on ONE thing
  (a boss, the Core); a spit's puddle is a plain decal, brightened through its `Color3` (section 3). A light is kept
  only where there is one per body (the charge's ball).
- **Cheap wins that are free**: set `CastShadow`, `CanQuery`, `CanTouch` and `CanCollide` off on every effect part.
- **Cost a weapon at four players with +20 projectiles, at the ultimate's doubled Size** (2026-11-15). The Mortar
  Hat's Detonator chain under Mortar Strike took a 240 fps PC to 40: every blast started a dome (the Aura's shell, a
  MeshPart with five textured layers, its `Size` written 20 times a second), 24 stood at once, each 60+ studs across
  and see-through, so the screen was drawn over ~170 times a frame. Rules since:
  - **A dome (any animated MeshPart `Size`) is for a rare moment only**: the last shell, an ability cast. Never per
    shot, per hit or per chain link. `MeshPart.Size` is a geometry rebuild (BeACastleLord performance/07); a plain
    Part's Size on hard steps (the ground strips) is fine. `ScaleTo` on a skinned model in the scene is the same
    rebuild: scale a template once, unparented, and pool the scaled copies (`MortarHatFx` `FinalBallPool`).
  - **A run of the same blast is thinned**: Detonator's 50 pops a second draw a whole blast every third
    (`Tune.ChainFullEvery`); the rest are a flash and sparks under the same sound run.
  - **Every burst goes through `GlobalClient/Utils/fxBudget`** (`fxBudget.Emit(emitter, count, at?)`, never
    `emitter:Emit`): the count is scaled by the graphics tier (High 1, Medium 0.6, Low 0.35), thinned with distance
    from the camera's focus (past 90 studs half, past 220 or behind the camera none on High; Medium 70 / 170, Low 50 /
    120 at 0.35), and spent from one estimate of the burst particles alive (High 700, Medium 300, Low 180), past
    which a burst is thinned, never dropped. That is what keeps other players' effects cheap without each call knowing
    whose it is. Emitters with a `Rate` are not in it, and neither are ground warnings (`telegraphFx`): a warning is
    the hitbox. Measured: performance/optimization-2026-11-26 (a heavy fight's 3,000 particles a second asked: High
    draws 1,501, Medium 658, Low 368).
  - **A sprite drawn over a whole blast stops growing**: a Mortar Hat shell's Flash and Fireball are drawn for a radius
    of at most `Tune.ScreenRadiusMax`; the floor sheets still show the whole reach. GPU fill is the screen covered.
  - **Stuck things past a count are data**: past `StuckModelMax` Detonator shells keep no ball, only a blink.
  - **Per-projectile emitters share one budget**: a Yo-Yo rig's trail rates are divided so 20 yo-yos shed what 6 did
    (`Tune.TrailFullCount`), another player's at `RemoteShare` of that; their ground wakes are the local player's only,
    and at most `SweepMax` of the identical Around the World discs are drawn. Another player's strings are straight
    and move every other frame (`RemoteStringEvery`).
  - **Pool what a chain repeats** (Detonator's link Beams), and cache any `NumberSequence` built per shot.
  - **The tier follows the device and the Roblox graphics level** (`GraphicsQualityController`, no setting of its
    own): levels 1-3 Low, 4-6 Medium, 7-10 High; Automatic is High on a PC and Medium on a phone, and drops a tier if
    the place cannot hold 45 fps over its first 20 seconds after a 10-second warmup (only ever down). Its `Scale` (0.4
    at level 1 to 1.6 at 10; on Automatic 1, then 0.7 and 0.4 after a drop) multiplies the enemies' animation distance and cap, their render distance
    and the damage numbers' reach. Effects never read the tier directly: `fxBudget` does.

## 6. Engine facts this cost

- **A ray for sight or for where an effect lands is `GlobalShared.Utils.sightCast`, never a raw `Workspace:Raycast` at
  the arena.** The arena holds walls nobody sees (Blockers, Caps, emitter holders: Maps.md §1), and raw rays let the
  crosshair aim at thin air, bullets burst on it and their bricks bounce on it (2026-11-20). `sightCast` passes every
  part at Transparency 1 by casting again from just inside it, and returns the visible hit with its distance from the
  ray's ORIGIN as a second value (the result's own `Distance` is from the last pass, so read the second value).
  Aim, aim assist, the server's shot, thrown bricks and casings, defense placement and the pistol bench use it.
  Probes for where a BODY stands (footsteps, an enemy's floor, ragdolls) stay raw: bodies do meet those parts.
- **A `Ball` part is always round.** A non-uniform `Size` does nothing to its shape. Stretch a glob with a
  `SpecialMesh` (`MeshType = Sphere`) and its `Scale`, on a Block part.
- **A `VFX.Burst` name has to exist** under `ReplicatedStorage.Effects.VFX`, or it warns once and draws nothing.
  `EVfxNames` lists names that have no template in this place (`Splash`, for one). What exists: `SlimeSmall`,
  `SlimeMedium`, `SlimeBig` (soft: do not use, see the top of this file), `Droplet`, `Steam`, `Smoke`, `Spark`,
  `Charge` (an aura for `VFX.Aura`), `Puddle1`, `Puddle2`, `WaterRing`. List the folder before choosing one.
- **A particle brightens like a decal through `ParticleEmitter.Brightness`**, which multiplies its colour the way a
  decal's `Color3` above 1 does. A `ColorSequence` clamps at 1, so "the puddle's tint" on a particle is the puddle's
  base colour with `Brightness` set to the puddle's multiplier (2.2), not the multiplied colour.
- **A Decal is tinted by `Color3`**, which multiplies its texture (values above 1 brighten it), so a light texture
  takes any colour. Fade it with `Decal.Transparency`, not the part's.
- **A Trail on a part that is about to go** should be disabled first and the part kept a trail's lifetime, or its
  ribbon vanishes on the spot instead of fading where it was.
- **Anything flat on the floor lies on the floor's normal, not on world up.** Last Wave's slopes are 30 up over 40
  across (37 degrees, normal Y 0.8): an 8-stud sheet drawn level there has one edge 6 studs in the air and the other
  6 buried. The Neon cylinder it replaced followed the slope (it copied the VisualRoot's tilt), so a level pixel sheet
  read as a regression (2026-11-11). A flat sprite (`Orientation` VelocityPerpendicular, thrown along its
  attachment's +Y) lies on whatever plane its attachment's up names, so aim the attachment at the normal; a strip is
  `CFrame.lookAt(mid, mid + along, normal)`; a dome stands on it the same way. Two ways to get the normal:
  - A raycast down into `Workspace.Map` (Include filter) from 2 studs over the feet to 4 under, as BootsFx's
    `groundAt` does. Take the hit's Position too: on a slope the feet ride ~0.5 studs over the floor
    (CharacterController holds the root at hipHeight / normal.Y). It works for every player and for points the
    wielder has already left (a dash's gusts, an echo, a tear). A miss (a jump) or a wall's edge (normal Y under
    0.3) stays level at the feet.
  - The disc's own tilt, as AuraAbilityFx's `discSpot` does, for an effect that must match layers riding a part
    welded to the VisualRoot. CharacterController tilts only the LOCAL player's VisualJoint (a client write, never
    replicated), so another player's disc and its effects stay level on your screen.
- **A flipbook sheet needs a clear gutter round every frame.** A sheet is one image mipmapped as one, so seen from
  afar a frame's edge row blends into its neighbour's. The Shovel's spike stood its foot (and the dust kicked out
  along it, 18 texels wide) on its frame's last row, and every spike carried a thin line floating over its tip: the
  frame above's foot (2026-11-11, spotted by the user). Keep 2 texels clear on every side of a frame, and check it in
  the sprite script (alpha in the outer 2 rows and columns of each frame, 0 frames allowed), not by eye: a crumb
  falling to the foot touched it in one frame of sixteen. A sprite stood on its foot is then dropped by the gutter.
  The sheets drawn before this rule (35 of them, across every kit, 2026-11-15) are padded at build time by
  `Assets/effects/frame_gutter.py` rather than redrawn: each frame gets clear texels round it, and every emitter showing
  one gets its Size multiplied by `frame_gutter.size_factor`, so nothing changes size on screen. The generator also
  writes the drawing's share of the frame on the template as the `DrawnShare` attribute (absent means 1): code that
  reads a template's Size as the drawing's half multiplies by it (`FLAT_HALF` in BootsFx, ShovelFx and YoYoFx), and
  the Revolver's orb reads its frame rect from `FramePixels`. Never copy those numbers into code. A sheet whose PNG
  changes loses its ids from images.json, so the generators fail on it until it is minted again. A padded sheet past 1024 pixels drops to fewer pixels a texel; the Aura's three 128-texel sheets
  are drawn 4 texels smaller instead, to stay at 2.
- **ScaleTo sets an ABSOLUTE scale**, and a template can be authored at another one: the Shovel's model is at scale 2,
  so a game `ScaleTo(1)` halves it. Anything read off a template's geometry (how far a blade hangs under its pivot)
  is divided by `template:GetScale()` before it is used per game scale; reading it raw lifted the shovels twice too
  far (2026-11-11).
- **A texture's way round on a Top face was never seen** (Studio was minimized, so `capture_screenshot` timed out). A
  sprite with a near and a far end is laid by one named flag (`ShovelFx` `Tune.IsSpriteTopAtBack`, reasoned true: the
  Front face tipped back puts the image's top at +Z) instead of being drawn symmetric, and the flag is the first
  thing to check on screen. `capture_screenshot` works in edit mode only and needs Studio on a monitor; laying the
  parts out by hand under a top-down camera is the quick check.
- **Draw nothing past where a hit reaches.** A ring centred on a line's last point paints half its diameter past the
  line: Groundbreaker's end smack (13.5 studs across on its last spike) painted to about 36 studs over a 30-stud hit,
  and the user read the hit as longer than it is. An end piece is the line's width across and centred half a width in;
  a spike stands half a sprite in; anything thrown off the end goes up, not out.
- **A particle keeps the `Rotation` it is born with.** Set `ParticleEmitter.Rotation` before `Emit`; setting it
  after only turns the next emission. With a pooled ring of emitters, write it on the slot that will emit next
  (`ring.Emitters[ring.Next]`), as MortarHatFx `scorch` does (2026-11-12).
- **Turn a pixel sprite only in quarter turns.** A random Rotation range tilts the texel grid off the screen's and the
  pixels go jagged and uneven. Pick from 0, 90, 180 and 270 in code (a `NumberRange` each) instead of authoring a
  0-360 range on the template.
- **A motion that ends must ease out of its own speed, not jump to rest.** Whirlwind posed its shovels at
  `now * SPIN_SPEED` while up and at 0 the frame it ended, so they snapped back (the user: "should stop smoothly and
  not as a snap"). A rotation of N identical things rests on any multiple of `2 pi / N`, so it can coast forward to the
  next one: constant deceleration from the spin's speed lands `speed * T / 2` on, so pick that multiple and solve T
  (`ShovelClient.SpinDown`). Catch the stop in the per-frame pose where the flag is read, not in the ability's
  handler, or a frame can draw the rest pose first. Same family as section 6's fade on an over-bright colour: an
  ending has to be seen.
- **A locked particle's Acceleration is in its emitter's frame** (the part's, or the attachment's), a free one's in the
  world's. Not in Roblox's docs: a forum test and a staff reply say so, and ror draws it the same way
  (`render/particles.rs`, "particle-locked-accel"). A locked layer that must rise to the world's up writes
  `Acceleration = frame:VectorToObjectSpace(up) * lift` when its holder turns (`eyeBookFx`'s `liftAura`, written only
  past a degree, so a walking body's lean does not write it every frame).
- **A locked particle rides its emitter rigidly, so a trail left along a path needs the path's own motion.** The Eye
  Book's resting lights circle the cover; locked, each dot sat on its light. Their attachment turns with the orbit
  (+X to its middle, +Z back along it) and the dots leave backwards with a pull inward and a drag fitted to the orbit
  (`Assets/effects/eyebook/fit_wisp_trail.py`: within 0.03 studs of a 1.5 stud circle over 0.48 s). Change the orbit's
  size or speed and fit again.
- **A Rate emitter's front pulses at its rate**: each new particle is born full size at the emitter, so the head of a
  dotted trail at 20 a second was a new dot popping in every 0.05 s, read as a flicker (2026-12-02). A steady head is
  four glows at once, each in and out over its life (Rate 8, Lifetime 0.5, Transparency 1 to 0.4 to 1): their sum
  stays within 3% at 60 fps and 8% at 30. The dots fade in under it. Particles born in one frame also share one spot
  and one age, in the engine and in ror.
- **A welded part's CFrame read in PreRender is where it was drawn last frame while the body's joints change.**
  BodyPoseController writes every body's lean and twist (`RootJoint.C0`) in PreRender, and the solve that moves what
  is welded to the torso comes after. Effects placed each frame from `back.Handle.CFrame` stood off the drawn back book
  by a different amount every frame while walking, and the locked runes on its cover jumped about ("flicker a lot when
  I walk", 2026-12-02); standing still, nothing showed. Hang them on the part instead (`eyeBookFx.Idle`'s `host`:
  attachments on it, the aura's slab welded to it), so the engine draws them where it draws the part. Copies on a host
  are its own, never pooled: a body can be destroyed with all it carries. Let go, they stay in the world until their
  particles have lived out (`dropHosted`). A Motor6D's `Transform` written in PreRender still draws that frame.
- **Every held weapon's effects ride its Handle, through `Client/Utils/heldRide`** (2026-12-03: the Dice Cup's green
  luck "lags a little when I walk, they don't follow the cup smoothly"). The same trail showed on every tool that
  placed its effects in the world from the Handle read in its controller's PreRender: the body's lean (BodyPoseController),
  the aim's turn (WeaponController) and first person's copy (ViewmodelController) all move the Handle at PreRender
  afterwards. Connecting later does not run later: **RunService connections fire last-connected-first** (measured: two
  PreRender connections in one script fired B, A), so a controller that starts after the ones it requires runs before
  them, and the "after WeaponController's PreRender" comments on the self-posed tools describe an order nobody
  guarantees. A part rides on a Weld (`heldRide.Weld` once, then `heldRide.Place(weld, host, host.CFrame:Inverse(),
  worldFrame)` each frame: the world frame worked out from the same read is turned into the host's space, so the
  engine draws it wherever the Handle ends up); an Attachment (emitters, a light, a trail's two ends) hangs on an
  invisible carrier welded over the Handle (`Carrier`, `Carry`, then `attachment.CFrame` in the host's space), let go
  where it is on a drop (`Leave`) so the particles already out live on. **Never hang an effect on the tool itself**:
  first person's copy is the tool's clone, so it would be copied into the view. The host is
  `ViewmodelController.GetHandlePart()` in first person (the copy's anchored parts move by `BulkMoveTo`, which carries
  welded parts in the same frame: measured), else the held tool's Handle. Parent a rider only after its first `Place`
  and keep placing it while it is parented, seen or not, or it falls out of the place. The Dice Cup (luck, glints,
  refill), Fireball (fire box, seed, forming ball), Flask, Spatula (slash, sparks, flip ghost), Whip, Guitar and Boombox
  ride; the Staff's effects hang on the tool's own `Tip` and the Eye Book has its own `host`.
- **`kitLayers.Aimed(at, up)` picks its own turn round `up` and swaps it when `up` passes about 18 degrees off
  vertical** (its side axis goes from world up to world X): a 1.5 degree tilt across that line turns the frame 90 to
  180 degrees. Fine for a burst; never for something drawn round a moving holder over many frames. The Dice Cup rests
  13 degrees off upright and its throw tips it to 29, so every throw crossed the line twice and the whole luck ring
  jumped up to 104 degrees in a frame (179 in first person) "every time I attack". A ring round a held thing takes
  its frame from the thing (`CFrame.fromMatrix(mouth, handle.RightVector, handle.LookVector)`: at most 4.2 degrees a
  frame after, its own spin).
- **Roblox sorts see-through things by emitter, not by particle** (a staff reply, 2026): a moving emitter whose order
  flips against another see-through object flickers. Additive layers (`LightEmission` 1) blend the same in any order,
  so the flip shows only against alpha-blended ones.

## 7. A Nest bringing a body out (the Retch, shipped)

Picked on the bench, 2026-09-27. The code is `Client/Utils/NestVfx.luau`; the bench is `nestbench` (one Nest per species
it brings out, so the scaling is judged side by side).

- **A body that pops into the world reads as a bug.** Valheim's nests do nothing else (a dark smoke poof with sparks
  and a one-second light hides the pop, `vfx_spawn_small`), and that was one of four styles on the bench. The user
  picked **Retch**: blood drools off the jaw through the wind-up, a gush comes out of the mouth with the body, and the
  body slides out of the mouth on its belly and stands up in a spreading pool. The motion is a rig-only offset laid
  like the flinch's give-ground (`EmergeOffset`), started by `Enemies.Brooded`.
- **Three styles lost and were deleted**: Poof (Valheim's), Sac (a brood sac swelling in the mouth and bursting) and
  Rise (clawing up out of the ground).
- **It scales with the body, like Valheim's effect prefabs scale with the creature**: the gush by the
  geometric mean of the body's height and width against the Zombie's (5.43 x 3.96), and **the pool WIDER than the
  body**, 1.6 times its width across. A pool sized like the particles read as tiny under every body, worst under the
  Brute. The puddle texture fills its part (73-81% of it is puddle), so the part's size is the pool's.
- **A rig faces its own +Z, so its forward is `-LookVector`.** The first gush was thrown along `LookVector`, straight
  back into the mound, and was never seen. It now leaves the lips in a tight cone, forward and only a little up, the
  way `SparkDirectional` leaves a struck face: the Nest spits the body out.
- **The body rises in its Idle and only then walks.** The server holds it still for `TEnemyBrood.Hold` (speed 0 and
  a negative wind-up, given back by EnemiesService's Heartbeat), so the client's Walk never starts under the emerge.
  It stands its own half-width out past the lips, so a Brute does not come out with its back inside the mound.
- **Never fire an emitter from two places in one frame.** Moving an emitter's attachment and calling `Emit` again in
  the same frame draws only one of the bursts. **ror and ree draw all of them, so no preview shows it** (section 44):
  a boss kit throws through `Client/Utils/kitLayers` (`Place` hands out a fresh copy a burst a frame), and anything
  else counts, by reading the code, how many times a frame can throw one template. A ring of six blob emitters lost the gush of the first and last Nest on
  the bench (four Nests releasing together fire eight bursts, and the ring handed out the first two twice), and one
  drool emitter shared by every Nest drooled at only some mouths. Now a burst holds its emitter for its particles'
  lifetime and a Nest holds its drool emitter for its wind-up; the pool grows when all are busy, to a cap.
- **Particles, never parts, for drops.** The first version flung pooled Ball parts; each is a part moved from Lua
  every frame. Now every drop is a particle: a ring of pooled attachments per kind on one host part, each with its
  own emitter, so a burst sets its size and speed without resizing what an earlier burst left in the air. The one
  part per birth is the pool (the rain's puddle decal, tinted). That pool of emitters is `Client/Utils/BlobBurst`
  now, shared with the spit; a burst is a frozen `BlobBurst.Layer` thrown with `BlobBurst.Emit`, and its cap (64
  emitters, each held under a second) is the budget for both.
- **Use only CRISP textures.** The Visuality sprites under `Effects.VFX` (`SlimeSmall/Medium/Big` and the rest the
  uploader made) were upscaled SOFT and read as smeared pixel art. The weather's (`Droplet`, the four rain splashes,
  the ripple, the puddles) were scaled NEAREST-neighbour and are fine. So a sprite is taken from its source PNG
  (`~/Projects/Mods/Old/visuality`, `.../SubtleEffects`), scaled nearest to ~256 a frame, greyed so an emitter's
  Color tints it, and minted as a new Image: `Assets/effects/make_blood_blob.py` is the worked example.
- **Minting an Image without the command bar**: Open Cloud makes Decals, and a Decal id does not draw on an emitter
  at runtime. Wrap the PNG in a one-quad FBX (`Assets/effects/texture_to_fbx.py`), upload it as a Model, insert it,
  and the MeshPart's `TextureID` is the Image id (read it with `run_luau_live`; the edit-mode property read does not
  show it). The blood blob is `rbxassetid://127237296613837`.
- **The weather's splash and droplet were tried on it and taken off**: the gush is the blood blob alone, and the pool.
  What they taught, for the next effect: **size a particle by what its sprite DRAWS, not by the sprite** (the rain drop
  is one texel of an 8-texel sprite, so a drop given a blob's size drew a dot a thirtieth of a stud across), and **a
  burst at a body's own feet is hidden by the body** (put it round the feet or where something lands).
- **An effect's look is authored under `ReplicatedStorage.Effects`, not built in code**, beside the hand-authored
  `EnemyHit`, `EnemyCrit`, `Overkill`: `Blob`, `NestDrool`, `SpitBlob`, `SpitDrop`, `SpitTrail` and `SpitDrool`
  (Attachments carrying one emitter; `BlobBurst` keeps one pool per template), `SpitGlob` (with its mesh and trail),
  `SpitChargeBall` (with its light), `SpitChargeShell`, `SpitPoolBubbles`. The code
  clones and pools them (`BlobBurst.NewEmitter(template)`, `ObjectPooler.new(Effects.SpitGlob, ...)`) and sets only
  what depends on the moment: a burst's size and speed for the body, its cone, colour and position. Reading a value
  off the template instead of repeating it (`SLOT_HOLD_SECONDS` is `Effects.Blob.Emitter.Lifetime.Max`, the glob's
  trail wait its `Trail.Lifetime`) keeps a Studio tweak from going out of step with the code. It is not faster: an
  emitter is built once either way and a burst costs the same; it is so the look is tuned by eye in Studio. The cost
  is that `Effects` lives in the place, not in Rojo, so a tweak needs the place saved and never shows in git.
- **Making those templates when Tripwire cannot**: its property writer takes no `NumberRange`, `NumberSequence` or
  `ColorSequence`, which every emitter needs. Write them as an `.rbxmx` instead (`Assets/effects/make_effects_rbxmx.py`
  holds all seven, with the values the code used to build), upload it as a Model (`content_type = "model/x-rbxm"`),
  insert it into `ServerStorage`, move its children into `Effects` by `Parent`, and delete the import. Read every
  value back live after: the file stores enums as numbers (`FlipbookLayout` Grid2x2 = 1, `FlipbookMode` Random = 3,
  `NormalId` Top = 1, `PartType` Ball = 0, `Material` Neon = 288, `MeshType` Sphere = 3), a Part's size as lowercase
  `size`, its colour as `Color3uint8`, and a Trail's attachments as `Ref`s to referents in the same file.
- **Tripwire cannot download an asset** (403 on both its tool and asset delivery). To see a texture in the place, read
  it in a playtest: `AssetService:CreateEditableImageAsync` gives its size and `ReadPixelsBuffer` its pixels.
- **Telling a crisp sprite from a soft one by its pixels**: a nearest-scaled sprite is runs of identical pixels in
  blocks (`Splash1` is 96 square, a 48-texel splash at 2x; `Droplet` 96, an 8-texel dot at 12x); a soft one has no
  runs (`SlimeMedium` is 128 square for four 8-texel frames, LANCZOS). And read what the sprite fills before sizing
  it: the puddles fill their whole texture (`Puddle1` 73% of it is puddle, `Puddle2` 81%), the drop one texel in 8.
- **An emitter's texture must be an IMAGE id.** Read a template's with a live `run_luau_live` over
  `Effects.VFX:GetDescendants()` (`Texture`, `FlipbookLayout`, `Lifetime`, `Size`); the edit-mode property read
  leaves `Texture` out.
- **The bench stands the effect beside every case it scales over**, not beside its rivals only: `nestbench` puts up one
  Nest per species it brings out, so a Brute's gush and pool are judged next to a Runner's. Bench bodies are local
  models placed by their part's `CFrame` (`feet * EmergeOffset * rootOffset`, the Root bone's rest cancelled), since
  no renderer is writing their bone, and they switch Idle to Walk off their own age in the bench's Heartbeat.

What other games do, for a nest's next effects (Valheim, decompiled off `assembly_valheim.dll` in
`~/Projects/Valheim`): every nest and pile (`Spawner_GreydwarfNest`, `Spawner_DraugrPile`, `BonePileSpawner`) spawns
through one shared, cheap effect, `vfx_spawn_small`, fired at the NEW creature's chest, never at the nest: 300 dark
alpha smoke puffs that swell in the first 8% of life and dissolve over ~3 s, 30 stretched sparks white to orange, two
layers of drifting embers, and a magenta light fading from full to 0 over 1 s. The creature itself does nothing (no
rise, no fade). The drama is in the nest being HIT and DESTROYED: a hit throws sap blobs, gravity droplets, a few
splats that stick, ground decals that last 5 s and tumbling twig meshes at the impact point; destruction breaks the
nest into ~55 pre-fractured chunks with physics, with 50 growing splats, 200 droplets, soft dust clouds over a 4 m
hemisphere and 60 thrown twigs. Nests also idle with an ambience: a coloured point light (4 m range) and a slow
smoke or fly bed. The Nest's own hit and death effects are not built yet; that is the reference for them.

## 8. The next effect, in order (what cost a round with the user last time)

Every step here was a round of feedback on the Nest and the spit. Doing them up front is the difference between one
look and six.

1. **Read what the reference does and measure it.** Valheim, L4D2 or whatever the user names: find the files
   (`~/Projects/Valheim` decompiles with `ilspycmd`), and put numbers on it (counts, sizes, timings, colours) before
   drawing anything.
2. **Bench the candidates side by side in the running game** (section 1), one per style or one per case the effect
   scales over, and put it up in a playtest for the user (a probe LocalScript calling the bench's `PutUp`, deleted as
   soon as `start_playtest` returns). Describing styles in chat does not settle anything. Once one is picked, delete
   the losers and the switch.
3. **Textures: crisp or nothing.** Never a sprite from `Effects.VFX` unless it is one of the weather's (section 7).
   Take the source PNG and scale it nearest-neighbour, or generate it at full size; if the user gives a reference
   texture, measure its shape (a radial alpha profile, a coverage) and rebuild from the numbers rather than by eye.
   Keep a tintable texture white under its faint texels. Mint it (section 13: a Decal, then its Image) and read the
   Image id.
   **Keep every pixel sprite twice: its ORIGINAL at one pixel a texel in a `src/` folder beside it, and the
   upscaled PNG made FROM that original.** The user paints on the small one. The generator draws an original only
   when `src/` has none; once it is there it is the sprite, whoever painted it, and no run draws over it
   (`--redraw <name>` to start one again from code). Scale by a WHOLE number of pixels a texel, the one that brings
   a frame closest to 256: a 12-texel frame stretched to exactly 256 got texels 21 and 22 pixels wide by turns.
   The script prints which upscaled PNGs changed, and only those are minted again. `Assets/effects/runes/
   make_rune_sprites.py` and `Assets/effects/make_blood_blob.py` work this way. A smooth texture (a glow dot, a
   ring, a ray) has no texel grid and no small original: its script is its source.
   Before touching a sprite on disk, check whether he painted it: redraw into a scratch folder and compare pixel by
   pixel. On 2026-10-15 five rune sprites had been repainted by hand, one of them on a new canvas size (17 x 15).
4. **The look lives in templates under `ReplicatedStorage.Effects`, all of it**: texture, flipbook, lifetime, fall,
   drag, speed, spread, colour, brightness, lighting. Build them with `Assets/effects/make_effects_rbxmx.py` (add to it;
   it is the source), upload, and move in only the templates that changed, so the user's tweaks to the others survive.
   Code sets only what depends on the moment: size from the body, direction, position, the count. A value the code
   needs to agree with (a hold time, a trail's wait) is READ off the template, never repeated. Remind the user to save
   the place.
5. **Particles, never parts, for anything small and numerous.** A burst takes a pooled emitter for its particles'
   lifetime (`BlobBurst.Emit` with a `BlobBurst.Layer`); something that emits every frame for a while (a trail, a
   drool) OWNS one emitter for that time. Never move and fire one emitter at two places in one frame.
6. **Light every piece of one effect the same way.** A blob lit by the scene beside glowing dots read as nearly
   invisible. Pick `LightEmission` / `LightInfluence` / `Brightness` for the effect as a whole and give every template
   in it the same, unless a piece is meant to sit in the world (the Nest's blood is lit by the scene on purpose).
7. **Scale by what it plays on, and make ground marks bigger than the thing standing in them** (the pool is 1.6
   times the body's width). Particles by the geometric mean of height and width against the Zombie's.
8. **A mark left behind many times gets several drawings.** The Mortar Hat's one scorch, under every blast, read
   as the same stamp over and over ("make variances for the black png that is leaved on the floor", 2026-11-12).
   Draw a few with different art (not one sprite moved several ways), pick one per mark, and
   add a quarter turn and a size within about 15% on top. MortarHatFx `scorch` is the pattern.
9. **Aim it where it is seen.** A rig's forward is `-LookVector`; a burst at a body's own feet is hidden by the body;
   a spray from a mouth goes out in a tight cone (`SparkDirectional`-like), not up into the thing that threw it.
10. **Rates and trails**: a trail is dots LEFT where the thing has been, barely falling (low `Acceleration`, some
   `Drag`), at around 10 a second; thrown forward and falling hard at 16-32 a second, the spit's "trail" read as a
   stream pouring down, and the charged one's doubled rate was too much. Start sparse; the user asks for more before
   they ask for less.
11. **Budget and check**: a cap per template, counts read back in a playtest over a few seconds (they must stay flat),
    every template's values read back live after an upload, StyLua and Selene. Say plainly that the look itself was
    not seen.

## 9. The Bloater's two moments (Burst, and Splat with Shock, shipped)

Picked on a bench, 2026-09-28. The code is `Client/Utils/BossVfx.luau`; the bench (`bossbench`, and `bossstyle` to set
what the game drew) was deleted with the losers once the pick was made. BossRender hands it the moments, so
EnemiesController (near its 200-local ceiling) gained no local for it.

- **What it was before**: a sac died through the ordinary vanish puff at its SERVER position, which is not where it is
  drawn (the mount pass hangs it on the body's swaying bone), and the fall landed on nothing. Both are what the fight
  is about (a sac takes 10% of the body with it; the landing crushes whoever is under it), so both got their own.
- **The pop is `Burst`, where the sac is DRAWN**: its Root bone's `TransformedWorldCFrame` (the anchor, one frame late,
  which a burst does not notice) out along its own +Y by half its height, sized by the sac's drawn width, so the small
  fourth sac bursts smaller. Glowing drops in a ball, goo thrown out and falling, a flash.
- **The crash is WARNED because it hurts** (section 3's rule, the other way round: a real danger has to be drawn). A
  `VFX.GroundRing` of the crush radius grows from the frame the fall starts and reaches its edge on the frame it lands
  (`Boss.CrashImpact`, 0.5 s).
- **The landing is `Splat` and `Shock` TOGETHER, which was the pick**: a shockwave out past the ring, glowing goo and
  drops thrown up out of the ground (Shock), and a sheet of dark scene-lit goo thrown low with a stain the width of the
  crush left under it (Splat, lit by the scene like the Nest's blood so it is not read as an acid pool that hurts).
- **Both shake the camera, by how near the lord is**: full where it happened and nothing past the reach, falling off
  on the square of the share left. The landing is a blast (5, out to 32 studs), a pop an impact (3, out to 24), both
  inside CameraController's band. Not gated on the particle multiplier; the Screen Shake setting turns it off.
- **Three lost and were deleted**: `Rain` (a sac tearing and pouring goo straight down), `Cloud` (a puff of gas as big
  faint `SpitTrail` dots, the one template that barely falls) and `Quake` (two rings, a flash and a hard shake; its
  shake survived, moved onto both moments and scaled by distance).
- **All crisp**: the drops and goo are the spit's own templates (`SpitDrop`, `SpitBlob`) and the Nest's `Blob` through
  BlobBurst; the rings are the 1024 ground ring; the stain is the rain's `Puddle1`, tinted. The flashes are one pooled
  PointLight each, allowed because there is one boss (section 5).

## 10. A blow on a Shield's door (reused, not built)

A blow the door blocks (TEnemy.Shield) had the Block clip and nothing else, and the user asked for effects and a sound.
It uses the WORLD's impact language rather than a new effect: `Client/Utils/SurfaceImpact` (chips in the surface's
colour spraying back along the blow's line, sparks only off hard material, the material's `Hit` clip from
`Sounds.Materials`), through `SurfaceImpact.PlayMaterial`, since the door is a skinned body that the casts filter out.
The data names what the door is (`ImpactMaterial` WoodPlanks, `ImpactColor` the planks' mid tone), so it knocks on wood
and splinters like the planks a lord has already shot. `EnemyImpacts.BlockImpact` puts it on the door's face off the
`Shield` bone (0.35 ahead of it and 0.35 up), at the attacker's height and side clamped to the slab, and `Enemies.Blocked`
carries the attacker for it. Measured: three blows from a lord 6 studs in front landed on the face toward him at his
chest height, normal his way. No bench was put up: it is the game's existing impact, not a new look; if the user wants
more than a wall gets (it throws six chips against a wall's four), that is where a bench of variants starts.

## 11. A thing on the ground: put down, lying, collected (shipped, unjudged)

Built 2026-10-09 for things dropped out of the pack, and it is the floor seals will lie on. The code is
`Client/Controllers/GroundItemsController.luau`; the authority is `PackService`'s ground. **Nobody has looked
at it yet**: it was traced in numbers through a playtest, never seen. Every number is in that file's `Tune`.

**Appearing and vanishing are both a snap, so each is a MOVE.** A dropped thing was first a model that popped
into the world and was deleted when taken, and the user called the take "a snap". Three moves replaced it:

- **Put down**: out of the dropper's chest on an arc whose rise is a SHARE of the trip (0.3), turning, in
  0.42 s, then two small hops that decay (`0.45 * e^(-7t) * |sin|`).
- **Lying**: one turn in 12 s and one rise and fall in 4 s. The first cut turned in 5 s and bobbed every
  1.25 s and read as "spinning in place"; the user asked for both slower. The bob only goes UP from rest
  (`(1 - cos) / 2`), so it never dips into the floor.
- **Collected**: UI.md 5j's launch, hang and pull, in the world, in 0.62 s. It sinks 0.22 studs and shrinks
  (the anticipation), is thrown 2.4 up and 1.1 AWAY from the taker against drag (`1 - e^(-16t)`, 93% spent
  by the end of the throw), hangs at 1.22 times its size, then is pulled into his chest on a cubic that
  carries on the way it was thrown for 22% of the distance and bows to one side by 22 to 40% of it, on
  `u^2`. Measured: about 2 studs a second in the hang against 37 at the landing. That contrast is the whole
  effect.

What it cost:

- **The reward lands with the flight, on both sides, off one number.** The server takes the thing off the
  floor when he touches it and puts it in his pack `PackCore.Tune.CollectSeconds` later (a `TimeCore.GameClock`
  deadline checked in its own Heartbeat, never `task.delay`); every client flies it for the same number. His
  pack room is held from the touch, so two things reached on one step cannot both be promised the last cell.
- **Throw it AWAY from whoever is taking it.** A pull needs somewhere to come home from. Straight in from
  where it lay is a conveyor belt.
- **The far end of the pull is his chest THIS frame**, read live, so a lord who keeps walking is still what
  it lands in.
- **No spark at the landing** (5j). The arrival is the streak, the collect cue at his body, and for the one
  it went into a small camera kick and FOV punch (`AddRecoil(1.1, 0)`, `PunchFov(1.4, 0.22)`).
- **A model's own scale is not 1.** The Sword's model is authored at 3.38, and `ScaleTo(0.88)` on the first
  frame of the collect shrank it to a quarter. Read `Model:GetScale()` once and scale as a share of it. The
  playtest trace caught this; a linter cannot.
- **The streak is a Trail, so the model outlives the landing by the Trail's lifetime** (section 6): hide the
  parts, switch the Trail off, and destroy the model once the ribbon has run out. Destroying on arrival cuts
  the ribbon off in the air.
- **A weapon lying on the ground has its own Trails, emitters and Beams switched off.** A Sword's swing trail
  is authored Enabled and smeared a ribbon behind every turn.
- **Stand it on the floor by its own lowest point.** The server's spot is a point in the air ahead of him; a
  thing hung by its pivot from there goes into the ground by however far it reaches below the pivot. Raycast
  down, take the world-space half height of the tipped bounding box
  (`0.5 * (|X.Y| * sx + |Y.Y| * sy + |Z.Y| * sz)`), and lift until the bottom clears the floor by 0.35.
- **Trace a move you cannot see.** A probe that samples `GetPivot()` and `GetScale()` every 0.06 s and prints
  one line is how the arc, the hang and the scale bug were all read. The path was simulated in `lune` first
  (the module's own formulas pasted in), which is where the speeds above come from.

Owed: a cue on the throw and on the put-down (only the landing speaks), and pooled bodies before seals put
dozens down.

### The light it stands in (Breeze, shipped)

Picked on a bench, 2026-10-10, off the user's reference: Terramity's dropped item (a thin shaft of the rarity,
thin streams winding up it). The code is `Client/Utils/GroundGlow.luau`. The bench (`groundbench`, and
`groundstyle` to set what the game drew) was deleted with the losers once the pick was made.

**Breeze** is four pieces, each kept quiet: a hard bright line in a pastel stroke of the rarity, two or three streams of the
rarity winding up round it, a little of Megabonk's ray fan (`Utils/Rays`) out of the thing itself, and a few tiny
square sparks (`Effects.VFX.Spark`, 0.16 studs, about one a second) drifting up off the ground under it.

What lost, so nobody builds it again:

- **Lootbeam** (the Loot Beams mod's soft shaft in a wide faint one, with a ring over the floor): "too 2D". A soft
  camera-facing bar reads as a flat card; the hard line in a stroke does not.
- **The first streams**: white threads that stood up off the floor, curled over and stopped. They read as GRASS.
  The reference's are wind: the rarity's own colour, travelling upward, winding round a cylinder about the shaft.
  Swirl was the same threads born in order and went with them.
- **The fan at one height for every thing** (0.9 over the floor): the light came out under a Shotgun. It and the
  motes now stand at the middle of the thing's own box.
- **Terramity alone** (no fan, no motes) and **Fan alone** (short shaft, no streams, no frame): each was half of
  what was picked.
- **Gale**: Breeze before it was turned down (three streams, the whole fan, round glowing motes out of the thing,
  a square frame on the floor). The user asked for less of each, the square sparks in place of the motes, and the
  frame off.
- **Standing up at once, with a swell and a ground ring, and being pinched shut in 0.14 s**: the user wanted it to
  come and go smoothly. It eases in over 0.9 s from the frame the thing LANDS (never while it is in the air) and
  out over 0.45 s as it is taken, on a smoothstep, with no ring.
- **Nothing joins the shaft to the ground, and two tries at it were taken off.** A soft pale pool under it (the
  spit's dot as a decal) read as a second thing beside the shaft; a flare at its foot over two hard discs in its
  own colours was refused on sight. The shaft simply stands on the floor. Do not build a third.
- **A PointLight on each thing**: taken off. A wave can leave dozens lying, and section 5 already said so.

What is in it, for whoever tunes it:

- **A stroke is paint, not light, and it is PASTEL.** The stroke beam has `LightEmission` 0 and the rarity's own
  colour as the pack draws it; the bright line sits in front on `ZOffset`. It was the hue made fuller and darker
  first (`deepOf`), and the user called the whole glow too dim: from any distance the 0.2-stud bright line is
  lost and the dark 0.52-stud stroke is what stands there. Do not darken a stroke on something seen from far off.
- **A stream is one Beam riding a helix.** A beam leaves its first attachment along that attachment's RIGHT vector
  and arrives at its second along that one's, so with both ends stood on the cylinder and both rights on the
  winding's tangent, the bezier between them IS the piece of helix (handles a third of the arc; 0.04 studs off
  the cylinder at its longest and tightest, 117 degrees, measured in `lune`). Every frame its head and tail are
  moved up the helix.
- **It has no tip to stop.** Its transparency is 1 at both ends, its head is clamped at the top and its tail at
  the floor, so it grows out of the ground, travels, and is eaten from below against the top. Nothing is ever
  seen to start or end.
- **A thing is moved by the middle of its box, not its pivot** (`placed`): a weapon's pivot is its grip, so turned
  about that it swung round its handle and stood beside the shaft instead of in it.
- **The tier climbs in height and count**, not only in colour: 3.5 studs of shaft a tier, a third stream from the
  fourth tier, and a few more rays and sparks a second. A seal's shaft is 10 studs taller than a dropped thing's.
- **It comes and goes on one number.** `Open` runs 0 to 1 over 0.9 s and back over 0.45 s; the shaft's width, the
  streams' width and the fan's level all ride its smoothstep, and the shaft's top rises with it on the way in.
  Measured in a playtest: the shaft's width went 0, 0.05, 0.12, 0.19, 0.21 at quarter seconds from the landing.
- **A shut glow removes itself.** Taken, it eases out and then waits 2 s (the longest life of anything it put in
  the air) before it goes, so no spark or ray is cut off mid-flight. `GroundItemsController` lets it go and does
  not destroy it; `Destroy` is only for a thing taken away with nobody watching.
- **What one costs is what it costs when nobody is looking at it.** A glow is SEEN inside 110 studs of the camera
  AND inside its view (the diagonal field of view plus 12 degrees), or inside 18 studs whichever way the camera
  faces. Unseen, it is its shaft only: no stream is born, the fan and sparks are off, the shaft does not breathe
  and its step writes nothing. The thing under it is not turned or bobbed either (a `PivotTo` of every part,
  every frame).
- **Still owed**: nothing is pooled (a glow is about 30 instances at the first tier and 45 at the last, built when
  a thing lands and destroyed after it is taken), and the sparks are `Effects.VFX.Spark` recoloured in code where section 8.4 wants the look in its own
  template under `Effects`.

## 12. Opening seals (Meteor, shipped)

Picked on a bench, 2026-10-10. The code is `Client/Utils/SealOpening.luau`; the bench (`sealbench`, `sealstyle`,
`sealopen`) was deleted with the losers once the pick was made. PlanRunes.md 9 keeps what the deleted PlanLoot.md said of it.

- **Meteor**: the seals are shot up out of the pack, a shaft of each one's tier stands up where it will come
  down, and they fall one at a time down their own shafts and break open where they hit. The thing inside is
  knocked up out of the hole into the ground's own light (section 11) in its rarity.
- **Three lost and were deleted**: Hatch (thrown out in a row, hopping, jumping open from the ends inward),
  Halo (circling him, the ring of seals turning into a ring of things) and Totem (a tower that goes from the top,
  each thing thrown to a ring round its foot). Meteor won on being the one nobody had seen before.
- **A beat with nothing in front of him reads as a fault.** Meteor's first cut sent the seals up and left the
  ground empty for a second, and with his eye and feet free the user looked away from his own opening. Three
  things fixed it, and any opening wants all three: something stands up IN FRONT of him inside a tenth of a
  second (the shafts), the press is answered in his own view on its first frame (a kick and an FOV punch), and
  his eye and feet are held until the payoff is over (`CameraController.HoldLookAt`, `SetImmobile`).
- **Throw it where there is room.** A row laid along his facing lands inside the wall he is looking at. The way
  it goes is the first of ten bearings off his own with no hit out to the row's reach and floor under its middle
  and far end. In the playtest a lord facing the Core had it turned 35 degrees.
- **Look for the floor low.** A ray dropped from ten studs over his feet stood a seal on a tree branch; from 3.5
  over and 3.5 under, it finds the ground or nothing.
- **No words over what comes out.** A name and rarity card over each thing was built and refused on sight: the
  thing and its light say it.
- **What is in his hands gets out of the way.** The pack at rest stood across the bottom half of the row, so it
  and both hands sink 1.25 studs down his view for the length of the opening (`PackController`'s `sunk`).
- **A mark is one beam, not a ground light.** Ten `GroundGlow`s built on the press frame is some four hundred
  instances; the shaft a seal comes down is one Beam on one part, and the ground's light is built per thing as
  each lands.
- **One light for all of it**: a single PointLight moved to each impact and left to decay (section 5).
- **Blur and saturation were left off on purpose**: blur smears the things being shown and less saturation washes
  out the rarity colours that are the whole reveal.
- **Checked by probe, not seen**: camera type, walk speed, the aim's dot onto the row, beam and model counts
  sampled every half second through a ten-seal opening.


## 13. Runes: on a body, and on the thing they are set in (built, unjudged)

Built 2026-10-11 by four sessions from one brief (`Assets/effects/runes/BRIEF.md`), every check a count read
back in a playtest. On the weapon the user has since picked Frost Sink, Tesla Crawl, Burn Licks, Venom as Fume and
Drip in one (Brew), Curse Orbit, Rupture Chips, Shatter Shards with Crack's rime dust, and Layers for several runes in
one thing; the losers are deleted (`RuneDress.luau`'s header names them). On a body (`runebench`, 2026-10-15): Chill
is Breath with Flurry's snowflakes, Frozen is Spikes with Cased's small crystals and glint (the big spikes only on
the trunk, where they were too big on the head) and breaks as Chunks thrown from the shoulders, Burn Blaze, Venom
Ooze, Curse Marked with its eye 0.2 higher, Tesla Storm with Flicker (picked for the user, who saw little between
the two), Rupture Gore with Pop's sparks. Still to pick: how a Shatter shard flies (Darts or Lances), and the
shapers on the weapon.

- **Tesla is yellow** (`255,255,196` to `255,226,0`), not lightning blue: beside Frost and Shatter the user could not
  tell it apart. One element, one colour no other rune is near; it is set in RuneLooks, RuneDress, the kit's `TESLA`
  ramp, the skin flash and `UIColors.Shock` (the gun's tracer).
- **Draw round a weapon's SURFACE, not its line.** A weapon is one mesh, so neither its line nor its box is its
  shape: arcs and an orbit a fixed distance off the line went through the Revolver's rib, hammer and cylinder. The
  outline is measured once a kind of weapon when its dress is built (`RuneDress.rimOf`): rays cast in toward the
  line from 20 directions at 13 slices, against the weapon's own parts with `CanQuery` let on for that one
  synchronous measure (held weapons ignore rays). Read back: 99 to 100% of arc and orbit points outside the gun on
  all three weapons, where 9 slices and 12 directions left 14 of 548 inside the RevolverNew's hammer.
- **A bolt made of several Beams is ONE picture along every piece.** Each piece wore the gradient core -> edge
  along its own length, so the user saw every piece run white to yellow and snap back to white at the next, and the
  flat ribbons notch where they bend (2026-10-15). The `Bolt` template's texture (`make_bolt.py`: a white core in a
  soft yellow edge, the same all along) drawn white fixes both, on the weapon and on the arcs between bodies. Never
  put a gradient along a piece of something drawn in pieces.
- **An aura is wisps LOCKED to the blade, each layer twice**: the Astral Sword (a place the user sent) emits every
  texture on its blade twice, small at Brightness 6 in front of big at 0.1 to 0.3 behind, from an invisible box along
  the blade with `LockedToPart`, plus three Beams with scrolling textures. Picked on the blade: Blaze, Bloodlust and
  Shroud (`AuraTongue`, both layers); a scrolling ribbon (Mantle) lost. **Locked to the line, a wisp climbs ALONG
  it**, which is up a blade and sideways down a level barrel, and the three auras on the guns were one look in three
  colours: a gun has looks of its own (RuneDress `GUN_STYLES`), and a rune's look must differ in how it MOVES, not
  only in colour, on every kind of thing it goes in. **Lightning is drawn into the picture, never built from Beams
  joined in code**: five tries at that (straight pieces, fat pieces, thin forked pieces, a hundred small bends with a
  fade) all read as sticks or squares to the user, while every reference they sent was a drawn bolt swapped picture
  to picture (drawn whole and stretched over a strand, never tiled along it: section 54, round 2). Tesla on a weapon
  is Strands (picked): `make_lightning.py`'s jagged strands on Beams up the blade, swapped many times a second, with
  its crackle flipbook on particles between them. **Size anything on a held weapon
  for first person**: strands 0.65 studs wide bowing 0.35 looked right from outside and stood well beside the blade a
  hand from the eye; and **fade both ends of a drawn strip** in the picture and on the Beam, or its start and stop
  show. Its floor impact is
  the reference for a big landing: a 60-stud flash for 0.05 s, shock rings growing 19.5 to 26 studs in 0.1 s, stars
  thrown at 35 to 65 with Drag 5 so they burst out and stop dead, crescents and a crack decal flat on the floor.
- **A sprite that lies along its flight** (`Orientation` VelocityParallel) is laid with its picture's RIGHT side
  along the flight. The kit drew them pointing up, and Frost's rising streaks came out as bars across the blade; the
  templates carry `Rotation` 90 for it.

- **The kit** is `Assets/effects/runes/` (`make_rune_sprites.py`, `make_rune_effects_rbxmx.py`, `README.md`
  with every id and number, `sheet.png` to look at): 21 crisp sprites and 22 templates under
  `ReplicatedStorage.Effects.Runes`, one lighting an element.
- **On a body**: `Client/Utils/RuneBodies.luau` is what STAYS (a pooled rig a marked body, 48 at most, the
  nearest first, only near the camera and in view), `Client/Utils/RuneLooks.luau` what happens once. Bench:
  `runebench`, switch `runestyle <kind> <name>`.
- **On a weapon or a worn piece**: `Client/Utils/RuneDress.luau`. A thing is a line with two ends and a look is
  written against the line, so one look serves the Sword, both revolvers and armour. Bench: `dressbench`,
  `dresshold`, `dressstyle`, `dressmix`.
- **The references** are `Assets/effects/runes/REFERENCES.md`. Only Megabonk is measured
  (`~/Projects/Megabonk/ExportedProject`, a Unity export whose prefab YAML gives count, life, size, speed,
  cone and colour over life a particle system): it is the reference on this machine for any crowd effect, the
  way Valheim is for nests. The rest of that file is from memory and says so.

What it taught:

- **Loud arrival, quiet stay.** Every reference spends its particles on the moment a status lands and keeps
  the lasting sign cheap. That is the look and the budget at once. Megabonk's hit is four layers, 20 to 35
  particles, all dead inside 0.9 s, no light.
- **Minting an Image needs no FBX** (section 7 said it did): upload the PNG as a Decal, and in a playtest
  `InsertService:LoadAsset(decalId)` gives the Decal whose `Texture` is the Image id. One `run_luau_live`
  resolved 21 at once.
- **An `.rbxmx` takes more than section 7 lists**: a ColorSequence of several keys, a NumberSequence with an
  envelope (the third number of a key), `Orientation` as a token (VelocityParallel = 2), FlipbookMode Loop = 0,
  NormalId Bottom = 4.
- **Tintable pixel art**: three lightness tones (1.0, 0.84, 0.62) lit from above-left, white under the clear
  texels. A mark that must read on a bright day is its stroke inside a rim a quarter as light at low
  `LightEmission`, not an additive glow.
- **An emitter cloned into a PART emits across the part's box**, and `ShapeStyle` Surface puts it on the faces:
  that is how rime and crystals sit on a body with no bone. A body is moved by its Root bone's Transform, so
  nothing parented to its part follows it; the rig is moved from `Components.CFrame`, and only when it changed.
- **`LockedToPart` with a Lifetime set a emit** stands a particle on a body for exactly as long as a state
  lasts; `Emitter:Clear()` takes it off early. A VelocityParallel sprite cannot stand still that way.
- **A body's Head bone is its neck, not its head.** A rig stood straight up off the feet put the curse's sign,
  the cold breath and the top of the ice behind and over a hunched Zombie's head (2026-10-15). RuneBodies now
  rides the Head bone through its clip, places the head and face from each head's real box measured off the
  `.bbmodel` (its `HEADS` table: the Zombie's head is 0.65 in front of the bone, the Charger's top 1.6 under the
  body's own top), and leans the body's box from the feet to the top of the head, turned with the body.
- **An emitter has no pull toward a point**, so "drawn inward" cannot be authored in a template.
- **`Acceleration` is world space**, so "rises" and "drips" hold however a blade is turned: emit near zero
  speed and let it pull.
- **`BlobBurst` overwrites a template's Color, Brightness and Size**, so a burst of a kit part needs the kit's
  tint passed in.
- **Two emitters that must be sized apart cannot share one emitter**: a flare that reused the steady flame's
  emitter resized the flames already in the air.
- **The held weapon is one model in both views**, so one dress is both. Keep effect parts OUT of the model
  (the visibility pass, the pack doll and the ground copy all walk it) and weld them from a Workspace folder.
- **A client part welded to a replicated thing needs its own exit** (the host's `AncestryChanged`): nothing
  else catches it before it falls when the host is taken away first.
- **A blade's Trail going `Enabled` is a free swing signal** on every client.
- **Keep a dress, switch it off; do not rebuild it** on every draw and stow (section 5).
- **Client weapon entities get their InstanceId after the equip hooks run**: a lookup by id in `HotbarEquip`
  needs a `task.defer`.
- **Probes**: one deleted about a second after `start_playtest` returned did not reach the play session.
  Have it print a first line and delete it once that line shows. A server Script's prints did not show in
  `get_playtest_output`; `run_luau_live` returning a string did. Zombies spawned beside the lord put the Core
  out in about 15 s and the world resets under the test.
- **One Studio, several sessions**: a `ServerStorage.StudioBusy` StringValue holding the session's name, made
  before a playtest or a write to the place and deleted after, kept four sessions off each other. Ending a turn
  does not wait for it; a `sleep` inside the turn does.

## 14. The cauldron and the orrery (built, unjudged)

Built 2026-10-16. The code is `Client/Utils/CauldronBody.luau`, `Client/Utils/RuneAltars.luau` and
`Client/Controllers/StationsController.luau`; the rules are `Shared/Core/StationsCore`. **Nobody has looked at any
of it yet**: a probe read counts and numbers in a playtest, never the picture.

- **The cauldron** is blocky cast iron over a coal fire, full of lava that heaves, drifts crust and pops bubbles,
  with the rune kit's `Flame`, `Ember`, `Smoke` and `Glint` cloned onto it (no new sprites). A melt is throw (0.62 s,
  rising then dropping in), splash (molten drops, embers, sparks, a ring, the light flashing), boil (sinks, goes to
  lava colour and then to light) and payout (a column of the thing's rarity, coins and XP shards thrown out, hung and
  pulled into him on UI.md 5j's closing gaps, the coin readout withheld and paid per landing).
- **The orrery is three forms on a bench** (`stationbench`, and `runestation <form>` sets the courtyard's): the
  Orrery (brass rings turning round the weapon over a stepped plinth), the Moonwell (a basin of starlight with six
  rim stones) and the Standing Stones (six runestones beaming into a floating slab). All three share the set:
  the rune's slate flies out of the tile into its socket, the form charges for 0.6 s while the coins leave him,
  and the strike lights the weapon in the rune's colour with a flash, sparks, a ring and a shake. Delete the two
  that lose and both commands once one is picked.
- **A rune is a stone** (`Models.Drops.Runes.<Name>`, cloned by `Client/Utils/RuneGlyphs.Stone`): a Blockbench
  model in the zombies' painting with its Elder Futhark mark standing out of both faces, its strokes glowing through
  an emissive mask (Models.md §12). It was Neon Parts built in code until 2026-10-19; `RuneGlyphs.Cut` still carves
  a mark into the altars that way. Its colours moved out of RuneDress into `Client/Utils/RuneColors`, one table for
  the weapon dress, the stone and the socket.
- **The user's second round (2026-10-17)**, each a rule for the next station:
  - **Pay out in the game's own coins and shards** (`Models.Drops.Coin` / `Shard`, moved by their `MoveJoint`
    and tinted copper, silver or gold off `CoinsCore`), never a lookalike part.
  - **Show a thing the way the gift and the forge do** (`Utils/Reveal`: the hotbar's picture turned to the eye,
    slammed onto its mark, a fan of its rarity), and **never resize a thing** to throw it or show it. A thing
    thrown into the pot leaves his hands under the view at its own size.
  - **A station sleeps with the Core and wakes when the ring of life reaches it** (LIFE_DELAY + distance /
    LIFE_SPEED): the cauldron's coals catch and the lava rises up the pot and brims; the Orrery's lines catch
    course by course and its rings are flung up off the plinth; the Moonwell fills with starlight; the Stones open
    their eyes and lift the slab. Sleeping plays it backward.
  - **At a station he does nothing else**: feet held (`SetImmobile`) and hands taken (`Snatch.TakeHands`), which
    stops weapons, specials, parry, slot changes and the pack.
  - **A bench steps its forms exactly as the world does.** The first `stationbench` never stepped them, so the
    Orrery's rings were never placed and the user saw an Orrery without its rings.
- **The third round (2026-10-17)**:
  - **Light that leaves is drawn in, never cut.** Destroying the weapon's model killed its fan of rays in the
    air. A weapon leaving now `PullIn`s its fans over 0.5 s, fades, and is taken down only once the light is home
    (measured: 7, 5, 4, then 0 beams over 0.48 s).
  - **The fans are the runes' colours**, one fan a rune, the light shared between them, crossfading when a rune
    goes in or out; the rarity's own with none. And **the copy in the orrery wears the runes' dress**
    (`RuneDress.OnModel`), flaring on the strike, while the dress on the weapon in his own hands is hidden for as
    long as his hands are taken (`RuneDress.SetHandsParked`, called by `Snatch.TakeHands`, so a gift does it too).
  - **A tile is built once for its key**, so a socket's key carries what is in it; a socket keyed by its place
    alone kept drawing OPEN after a rune went in.
  - **He steps up to it** on the sword pull's curve (wind back, drive past, settle), turned to face it.
- **Owed**: no sound of their own (material, coin, XP and charge cues are borrowed), parts rather than authored
  models, and the screen's own entrance and card have not been seen.

## 15. Anime Zombie Survival: the enemy bursts are ANIME, not pixel (built 2026-10-23, colours 2026-10-24, unjudged)

This game's look is anime (GDD 9). The enemy bursts KEEP BeACastleLord's layers, roles, numbers and LADDER (its port
of Guns N Goblins, `~/Projects/Guns N Goblins/audio/manifest-overkill-vfx.md`) and redraw every sprite the anime way: a
crisp shape, a white-hot core, a soft glow.

**How every piece was made, and how to remake it, is `Assets/effects/anime/README.md`** (the files, every image id in
`images.json`, the step-by-step mint and swap). The scripts are deterministic: run unchanged they reproduce the
minted PNGs and the uploaded `.rbxmx` byte for byte.

| ours | when | layers | was (BeACastleLord) |
|---|---|---|---|
| `AnimeHit` | every hit in view, AND every killing blow | `Flash` (1 violet flare, 5.5 shrinking to 31%), `FlashCore` (1 white), `Streaks` (12), `Embers` (10) | `EnemyHit`: Glow, Flicks, Puff |
| `AnimeVanish` | a killed body that cannot fall (blast kill with killer 0, past `MAX_CORPSES`), over the hit | `Smoke` (12) | `EnemyVanish`'s grey puff |
| `AnimeOverkill` | a killing blow worth 4x the body's max health: it comes apart, no corpse, no hit burst | `Flash`, `FlashCore`, `Ring` (the shockwave), `Embers` (15), `Blood` (20), `BloodSpray` (25) | `Overkill`: Puff, Burst, Drops, Spray |

- **A kill is NOT bigger than a hit** (2026-10-24). The first ladder gave every kill its own big burst with the
  shockwave and blood, and the user read it as the effects "scaling with how much health the zombie has left". In
  BeACastleLord the killing blow shows the same burst as any hit and the body falls; only an overkill is big. The
  server decides it (`EnemiesService`, `OVERKILL_DAMAGE_RATIO` 4, a volley against its toughest body) and the kill
  events carry it, since only the server knows the max health a round's scale gave the body.
- **The sound does not change on an overkill**: BeACastleLord plays the same blow, gore and bass as any kill
  (`playKillSounds`); the wipe layers still count it.
- **The first cut lost (2026-10-23): flat white sticker shapes** (spiky stars, a crescent slash, a cutout cel cloud,
  sparkles). The user: "too cartoonish instead of anime". A flat solid polygon reads as a cartoon sticker; anime light
  is a hairline ray and a white-hot core in a soft bloom. Do not bring the stars back.
- **Sprites** (`Assets/effects/anime/make_anime_sprites.py`, supersampled shapes, smooth glows, white so they tint): `flare` (2x2, a hot core
  in a bloom crossed by four long hairline rays and a few short ones), `streak` (a hairline core in a soft glow, laid
  along the picture's RIGHT for VelocityParallel), `ember` (4x4 one-shot: a flame tongue with a white core, torn into
  glowing squares that scatter and shrink: the pixel kit's chunk-into-squares, smooth), `blood` (2x2 held: a spiky
  splash, a drop stretched to the right, flecks, a smear; flat crimson in two tones, never a glossy ball), `smoke`
  (4x4 one-shot: soft-rimmed billows banded from a lit top left, wisping into noise), `ring` (a sharp outer edge
  fading inward, thinning). Images: flare `128750342796317`, streak `75972998756629`, ember `74657911562135`, blood
  `115771781077239`, smoke `77140723392641`, ring `83931351819889`.
- **Two hues out of one tint**: the ember's core is lightness 1 and its body 0.62, and `Brightness` 1.4 pushes the core
  past the clamp, so a magenta tint draws a pink-white core in a magenta body.
- **Colour is chosen against the MAP, by measurement, and it is violet** (2026-10-24). The first palette was the pixel
  kit's gold and orange, and on the schoolyard's sand floor (246, 216, 150) the user saw it blend in.
  `Assets/effects/anime/measure_contrast.py` prints the CIELAB difference between a particle drawn over each floor and the bare floor
  (under ~25 blends in): the gold as shipped (fully additive) scored 24 on sand and 26 on concrete; violet and magenta
  at a quarter additive score 80-100 on sand and at least 59 on every floor. Even gold at a quarter additive only
  reaches 54 on sand: the light mode was half the problem and the hue the other half. Violet is the sand's complement
  and nothing on the map is near it. Blood is a deeper wine (140, 0, 42) so it holds on the red track (24 -> ~41).
  The bench's other colourways are Magenta and Cyan (cyan is the weakest, 36 on concrete). **Run it before choosing
  any effect colour for a new map**, with that map's floors.
- **Light is a QUARTER additive** (LightEmission 0.25) on the flash, streaks, ring and embers. Fully additive light on
  a bright floor clamps toward white and vanishes: every hue scored about 15 against concrete at LightEmission 1.
  Brightness stays near 1.2, since a violet pushed past the clamp turns pastel pink-white. The white-hot centre is its
  own layer, `FlashCore` (a small white flare at LightEmission 0.6 in front of the violet one). Blood and smoke are 0
  with a little LightInfluence, so they sit in the world.
- **Templates** are `Assets/effects/anime/make_anime_effects_rbxmx.py` (an `.rbxmx`, section 7's route), under `ReplicatedStorage.Effects` in the
  arena place. Counts per layer are `enemyImpacts.BURST_COUNTS`; everything else is on the templates.
- **Pooled as a ring of copies under `Workspace.Terrain`** (16 hit, 12 overkill, 12 vanish), where an attachment's
  Position is its world position, so there is no host part to move. A copy (`enemyImpacts.NewBurst`, a `TBurst`)
  keeps its emitters, their counts and their authored Sizes in parallel arrays, built once: a burst is a loop of `Emit`
  calls with no `FindFirstChild` and no lookup by name. Each copy is held for its template's longest Lifetime (read off
  the template); the ring is taken in order, so if the next copy is busy every copy is, and the burst is skipped. At
  most 4 hit bursts and 6 overkill/vanish bursts a frame, so a volley's hits never starve its kills. Sizes scale by
  the body's height against 5 studs in 0.25 steps, and a copy rewrites its Size sequences only when its step changes.
- **The hit path is one lookup**: `EnemiesController.hitPosition` returns the chest and the aim shape together, and a
  body parked out of view gets no shape and so no burst.
- **Picking**: the three zombie colourways (Violet, Magenta, Cyan) were judged looping three hits, a kill, a vanish
  and an overkill. Delete the losers and the colourway table once one is picked.
- **Checked**: an offline 2D simulation of the templates (shape and timing, not the engine), a composite of each tinted
  sprite over sand, concrete, lawn and track, the bench run through the console, and a server hit / kill / overkill /
  blast / volley run in a playtest with no errors. Nobody has seen it in the engine yet.

### Checking it in this place: what cost a round

- **`capture_screenshot` times out when Studio's window is off screen**, so nothing could be looked at in the engine.
  Look offline instead: composite each sprite tinted and blended as its template draws it (colour x Brightness,
  clamped; LightEmission between "over" and "add") onto the map's floor colours, and simulate a burst's particles
  from the `.rbxmx` for shape and timing. Keep such a script beside the art in `Assets/effects/anime/`: the
  scratchpad is wiped between sessions, and the first simulation was lost with it.
- **A kill event goes only to the body's AOI subscribers**, so a server test that hears nothing may have killed bodies
  nobody was shown. Spawn them on the floor (raycast down at `Workspace.Arena`): a body spawned under it is removed
  by `EnemyMovementService`'s `OnFellOut` within a second. Wait out the spawn immunity (`Components.Immunity`)
  before `Damage`, or the blow does nothing. Then wrap `Network.Server.Enemies.Killed.FireList` and
  `KilledMultiple.Fire` INSIDE the same `run_luau_live` call and put them back at its end, and log the overkill flag.
- **The console can be driven from a probe**: `require(ReplicatedStorage.Packages.conch).execute("nav stats")` runs a
  command as if typed; the console's ScreenGui is `PlayerGui["Command Executor"]` once the server granted a role.
- **An image is minted by uploading the PNG as a Decal** and reading `InsertService:LoadAsset(decalId)`'s Decal
  `Texture` in a playtest (section 13); an edit-mode `insert_model` of the decal does not show its `Texture`. A
  template `.rbxmx` uploads as a Model with `content_type = "model/x-rbxm"`.
- **Studio may have been reopened** between turns: `list_studios` again, and check the place still holds the templates
  (it was saved) before replacing them. Replace only the templates that changed.

## 16. Kill coins: thrown, hung, pulled in (built 2026-10-24, unjudged)

`Client/Controllers/CoinsController.luau`, the flight in `Client/Utils/coinFlight.luau`, flown headless by
`tools/lune/coins.luau`. Section 11's launch, hang and pull, for a stream of small things.

- **The pull is a magnet, not a timed curve.** A curve laid over a fixed time from the kill to him made a coin WAIT
  when he walked toward it (the user: "it looks strange"). The coin is steered at his chest THIS frame, at a speed
  that only grows (`PULL_ACCEL`, harder for a longer trip), with a turn rate that grows so the carry bends into a
  lock without orbiting. Within `NEAR_STUDS` the hang is cut to 30%. Walking in from 12 studs lands a kill's coins
  at 0.50-0.57 s against 0.80-1.03 standing; 4 to 90 studs takes 0.45 to 1.45 s. Hang about 1.5 studs a second,
  peak 35 to 200.
- **It arcs OVER the crowd** (2026-10-24: straight in, the coins went through the zombies and were lost in them).
  The pull aims `ARC_SHARE` of the remaining ground distance above him (up to `ARC_MAX_STUDS`) and leaves already
  rising (`LIFT_SPEED`), so the aim point sinks into his chest as it closes and the coin drops into him. Measured:
  at least 6.7 studs up wherever it is over the crowd (a head is at 5.1), the top 8 studs on a 12-stud trip and 14
  on a 90-stud one; the landing times barely moved.
- **Thrown AWAY from him**, over a 200-degree fan, and the pull carries on that way by a share of the trip before
  it turns: a coin at his feet does not swing out wide.
- **The landings are placed**: hang ends on closing gaps (`HANG_FIRST`, `HANG_SPREAD`, `order^0.8`), shuffled
  apart from the throw angle, so a kill pays out as a rattle speeding up.
- **The Gold lands with the coins.** The HUD shows Gold minus `CoinsController.PendingGold`, and each landing puts
  its coin's share on in one tick with the counter's pulse. The server fires a kill's Gold and Coins together, so
  one never arrives without the other.
- **A rising pitch**: landings closer than 0.45 s apart climb 1% a step (the user's number), up to 14 steps (`SoundsCore.PlayPooled`'s
  `playbackSpeed`).
- **Colour is amber at a quarter additive** (39 on sand, at least that on every floor); the old gold at full
  additive scored 17 on sand. The trail is two FaceCamera Trails, a white-hot core inside an amber glow, so the
  tumble cannot twist them; the wake is `flare` glints; the kill pops `streak`s and a `flare`. The landing has NO effect
  of its own: a ring closing in on his chest was cut (the user: an effect on his head that does not read as the
  coins). The trail, the sound and the counter's tick are the arrival.
- **A landed coin is hidden and kept `RETIRE_SECONDS`** before it returns to the pool, so its trail fades where it
  was (section 6). Trails are cleared and enabled only after the coin is placed, or they draw a ribbon from the
  parking spot.
- **Checked**: the flight in `lune`, and coins fired at the player in a playtest with no errors. Nobody has SEEN it
  yet: the trail width under FaceCamera while tumbling is the first thing to look at.

## 16. Ground warnings: on the floor that gets hit, every shape one language (built 2026-10-24, unjudged)

`TelegraphController` (client), `TelegraphCore` (both sides), `EnemyAttacksService` (server), textures in
`Assets/effects/telegraphs/` (its README).

**The bug it fixes: a warning was one flat disc at the caster's height.** The Easy map has floors at 4, 5 and 6 studs,
inside the ±6 a ground AoE reached, so a slam on the ground hurt a player on a 5-stud deck while its disc lay under
the deck, out of sight; and a disc reaching a stair cut through the treads.

**How other games do it, and what was taken.** Engines with projected decals (Unreal, Unigine) project a box onto
everything in it, and the forums are full of the same bleed onto stairs and floors below; the fixes are excluding
meshes from decals or a mesh decal that hugs the one surface. Roblox has no projected decal, so a warning here IS the
mesh-decal fix: flat pieces laid on exactly the floors it covers. WildStar's telegraphs (the reference for readable
ground AoE) are three layers, a border, a background and a FILL whose growth is the timer, red for hostile, one shape
language held everywhere; its players' complaints were edges they could not judge and overlaps. FFXIV's orange
markers snapshot when the marker goes, and orange on an orange floor was a standing complaint, which is this map's red
track. Sources: greenyneko.com "WildStar's Legacy: The Telegraph-based Combat System", the WildStar wiki's Combat
page, Unreal forum threads on limiting a decal to the ground.

- **What it covers is a FLOOD, not a height band.** From the nav node under the centre, out over links whose step is
  at most `ArenaCore.MAX_STEP` and whose cell touches the shape, capped at ±`TelegraphCore.HEIGHT`. It runs up a stair,
  stops at a wall (no link), never climbs onto a deck or drops off one. The server hits feet whose node is in it and
  whose point is in the shape; the client draws its pieces on the same nodes from its OWN bake of the map (the arena is
  a Persistent model so a streaming client holds all of it). `tools/lune/sim.luau` checks the cases: ground under a
  deck yes and the deck no, treads within ±6 yes, past a wall no, a line stopped by the wall.
- **Pieces, not one part.** The picture's extent is cut into cells (the nav grid's own when the shape is not turned,
  1-stud cells when it is), each kept at every covered floor under it, and from each unused floor a rectangle grows
  in all four directions over cells at that height (within 0.3: the map's slabs differ by tenths) OR outside the shape,
  where the picture is clear anyway. So on open ground a warning is ONE piece and every seam is a real wall, step or
  ledge. The user saw the first cut (rows merged only to the right and down, so a circle was a stack of strips) and
  rejected it on sight: "torn to pieces", the joins visible even with the slices right. Each piece is a Part with a Top Texture showing its slice of the
  picture by `StudsPerTile` and `OffsetStuds`. **A Texture tiles**: a piece must never be wider than the picture it
  shows, so the body's pieces stay inside the picture's extent, and the growing fill (the sweep) sits on its own
  pieces, each cut to the sweep's current extent every frame. A 0.05 merge tolerance cost ~40 pieces a warning.
- **A warning lies on what is SEEN, not on what is walked.** The nav grid only sees parts it can query, and the map's
  trim (the stadium's track, grass, mown stripes and lines: thin flat parts with CanQuery off, laid 0.1-0.4 above the
  slab enemies walk on) is invisible to it, so a warning on the walk floor was drawn under the pitch and could not be
  seen (2026-10-24). The client's bake stamps every thin flat trim part onto the nodes it lies on (`skin`), and the
  pieces sit on that top. Hitting still uses the walk floor: trim is never floor.
- **The look** (measured, not picked): the colour is a magenta-red (255, 30, 110), brightened past 1 through the
  Texture's `Color3`. Red scores 13 on the track (it vanishes), violet is the hits' colour, magenta-red scores 22 on
  the track as a fill and much more as a rim; the rim also carries a dark stroke drawn into the texture, which no tint
  can wash out. The fill is densest at the edge, where a player reads the boundary. The sweep's wash is 0.44 opaque
  (`SWEEP_OPACITY` takes 20% off its transparency: the user found 0.30 too faint).
- **A boss's warnings are purple** (`BOSS_COLOR`, 0.6, 0.15, 1.5; the user asked for purple so the heavier hit reads
  as different), and they throb deeper (`BOSS_GLOW_PULSE`). Measured like the rest: 60 on the track as a fill against
  magenta-red's 30, and a deltaE of 30 from magenta-red on every floor, so the two never read as one colour.
- **Two warnings of one class never land on each other** (`enemiesUpdate`'s `isAreaTaken`, `TelegraphCore.IsOnTopOf`):
  an ordinary enemy whose warning would have its centre or its target inside another ordinary one still winding up,
  or would cover that one's centre, does not start it; it tries again each tick, so it goes once the player steps out
  or the first lands. A boss's warnings are a class of their own, so a zombie may still strike inside one. Stacked
  warnings read as one and hide the second hit (the user, 2026-10-24); in the sim 68 of 89 such starts stacked
  before this, none after.
- **The motion** (`Tune`): lands 18% too big and settles in 0.14 s (the eye catches what moves as it appears); the
  glow pulses from 1.5 Hz to 7 Hz as the hit nears; the last 0.18 s heats toward white; the sweep fills from the anchor
  (centre, apex, or a line's start) linearly, so it is FULL exactly when the hit lands; the hit is a white-hot flash
  that swells 7% and fades in 0.32 s; a warning taken back (a killed exploder) greys out in 0.22 s instead, so a cancel
  never reads as a hit. **A fill means "this lands when it is full"**, so a shockwave, which does not land then, never
  fills during its wind-up: it shows its outline alone, then the Ring front rolls out as the fill, and the front is
  what hurts. (It used to fill, then roll: the user read a full circle that did nothing, then a second that hurt.)
- **Shapes are data**: a Slam's `Shape` (`Circle`, `Cone` with `Angle` 60/90/120, `Line` with `Width`), Explode is a
  circle, Shockwave a ring. A cone or a line starts at the body and points where it faces. An angle with no texture
  snaps to the nearest on both sides (`TelegraphCore.ConeAngle`), so a typo still draws what hits.
- **Cost**: a warning builds once (the r40 shockwave, the worst, in 3.3 ms on the Easy map), then writes a few Texture
  properties a piece a frame. Pieces are pooled (256 kept).
- **Explode now resolves at its warning**, not where its body was knocked to during the fuse: the warning is the
  hitbox.
- **Checked**: the footprint cases headless, a playtest with the bench up (client and server bakes agree, 17,416
  nodes; piece counts rise and fall with the cycle; no errors), and a server Slam / Cone / Line through
  `EnemyAttacksService.Start`.
- **How a Top-face Texture lays its picture is not documented** (where it is anchored, which way U and V run, which
  way an offset moves it), and two guesses from screenshots were both wrong: each drew every piece's slice flipped, a
  circle as stacked strips with the rim bent outward, a cone as a sawtooth. It was read off a calibration row in play
  (16 numbered circles cut 3 x 3, one per convention; the user named the one that was whole): **a Top-face Texture is
  anchored at the part's +X +Z corner, U runs toward -X, V toward -Z, and OffsetStuds adds**, so the picture's top is
  the part's +Z. `Assets/effects/telegraphs/check_mapping.py` simulates exactly that; run it after touching
  `mapTexture`. When an engine fact cannot be looked up or screenshotted, build the row of candidates and ask for the
  number: it took one round, where guessing from screenshots took two and was wrong both times.

## 17. Last Wave: the Aura's pulse (built 2026-11-09, pixel style picked 2026-11-09)

`src/Survivors/Client/Weapons/AuraClient.luau` (`getPulseRig`, `PlayPulse`); the kit is `Assets/effects/aura/` (its
README). Before it, every pulse emitted 50 of Roblox's default `sparkles_main` from the disc's box at speed 32, under
the disc decals' red flash.

- **Pixel, not smooth.** A smooth version (soft glow ring, hairline sparks) was benched beside the pixel one; the user
  picked pixel because the game and its UI are retro. The smooth sprites, template and switch are deleted.
- **A particle's `Size` is HALF its drawn width.** Measured on the aura: a ring of Size 20.6 drew 41 studs across,
  twice the disc. The user caught it as "the shockwave is outside the aura ring". Every flat sprite here is authored
  at Size 0.5 for a 1-stud diameter, and the code multiplies that by the diameter it draws at.
- **The texel grid is the disc decal's.** The decal is a 64-texel circle, the pulse's ring and fill are 64-texel
  frames at the disc's size, so their texels lie on the decal's. Sheets for things that reach past the disc (1.6-2.1
  times it) are 128 texels, which keeps their texel within 20% of the disc's.
- **Motion is drawn, never done by resizing or fading.** A growing particle grows its texels and an alpha fade is not
  pixel art, so the ring rolls out over a 16-frame one-shot flipbook at a fixed Size, and the fill and every ending
  break up through a 4x4 Bayer dither. Originals sit at one pixel a texel in `src/` (section 8.3).
- **Four layers, each with one job.** `Ring` rolls out and lands on the rim; `Fill` flashes over the disc (the HIT);
  `RimSparks` leave the rim 0.07 s in; `Motes` rise after so it does not end on the frame it lands.
- **Everything scales with the Size stat**, read off the disc as drawn (a Size upgrade tweens it): Ring and Fill
  with the diameter, sparks and motes (size and speed) with its square root, counts per stud of diameter.
- **A single sprite that IS the effect (a ring, a flash) is emitted with `:Emit(1)` when the Particles setting is
  above 0, not through `ParticleHelper.Emit`**: that rounds a scaled 1 up only some of the time, so at 50% half the
  pulses would draw no ring.
- **Tints are not the disc's pure colours.** A pure red has no green or blue for Brightness to push, so its core can
  never burn pale; the pulse uses (255, 64, 46), resonance (255, 140, 20), Singularity (128, 46, 255).
- **Not seen yet**: whether `Disc` + `Surface` + `Outward` puts the rim sparks on the rim flying out in the ground's
  plane. The docs do not say which plane a Disc lies in or which way it emits. The abilities avoid the question
  (section 18).

## 18. Last Wave: the Aura's four abilities (built 2026-11-09; Slam, Field, Echo, Collapse picked; unseen by an agent)

`src/Survivors/Client/Weapons/AuraAbilityFx.luau`, called from AuraClient's ability hooks; templates in
`ReplicatedStorage.Effects.AuraAbilities` (`Flat` lying on the ground, `Volume` rising out of a box, `ShellMesh` and
`ShellSkin`); the kit is `Assets/effects/aura/` (its README). Before it, each ability emitted 75-200 default sparkles,
and Shockwave and Singularity's end grew a smooth sphere (`VisualEffects.ShowExplosionEffect`).

- **An ability is a list of beats**: a layer, when (seconds in, or seconds before the end), where, how big (times
  the Size stat) and the tint. A variant was another list over the same layers, so benching two per ability cost a
  few lines each, not a new effect. Picked on the bench (2026-11-09): **Shockwave Slam** (flash, shell, wave, dust,
  shards) over Quake (glowing ground cracks and an aftershock wave); **Magnetism Field** (a ring closing with field
  lines sliding in) over Vortex (four arms twisting inward); **Resonance Echo** (every pulse rolls a second ring out
  behind it) over Hum (embers rising off the aura); **Singularity Collapse** (the vortex falls in 0.35 s before the
  end and the blast throws a second wave past it) over Vortex (the same without the collapse). The losers' sheets
  (cracks, swirl), templates and the `aurafx` switch are deleted; the bench stays, one disc per ability.
- **Match the server's numbers, not the description.** Damage reaches Size / 1.9 as a radius, so the aura's own
  damage diameter is 1.05 x Size. Shockwave sweeps out to 1.5 times that over 0.5 s, LINEARLY, so its sheet's front
  travels at an even speed and lands on its edge at frame 11 of 16, and its lifetime is 0.5 x 16 / 11 (x Duration).
  Magnetism captures at twice the reach, pulls for 1 s, freezes, and releases at 3.5 s. Singularity's blast is the
  doubled Size's reach. Everything the server stretches by the Duration passive, the beats stretch too.
- **Where a beat lives follows what the server does there.** `Aura`: rides the disc (a `LockedToPart` copy of the
  layer on an attachment on it), for everything the server centres on the player (flashes, the chord, the
  Singularity's gather, vortex and blast, the release burst). `Cast`: stays where it was cast, for what the server pins
  there: the Shockwave's sweep (its centre is fixed at the cast) and the Magnetism pull (its target is fixed). `Here`:
  stays where the aura is when the beat fires: the freeze, which holds enemies where they stand. Each flat layer is
  cloned twice per rig, once world-fixed on an invisible anchored part in `Temporal` (moved to the spot first),
  once locked to the disc. Rising layers always stay where they rose from. The user asked whether everything should
  ride the aura: a world-fixed beat is there because the damage is; moving the visual alone would lie.
- **Rising layers use a Box, never a Disc.** A box emits straight along its `EmissionDirection`; a Disc's plane and
  direction are undocumented and unseen. The box is the square inside the beat's circle (0.7 of the diameter).
- **Radial things are drawn into the sheet**, not thrown as particles: the shockwave's speed lines and debris, the
  magnet's field lines, the frost's crystals. One flat particle each, exact, and no question of which way a shape
  emits.
- **A loop the length of an ability** (Singularity's vortex) is ONE particle with a looping flipbook and the
  ability's lifetime, cleared with `ParticleEmitter:Clear()` when it stops.
- **The shell: a low-poly sphere, not a smooth one.** The user wanted the old sphere kept, in the retro style. It is
  an 80-face icosphere (`make_aura_shell_mesh.py`, each face its own normal, so the scene lights it in flat facets),
  tinted and 45% see-through, centred on the ground so only its dome shows. It moves the way a sprite animates: size
  and fade change in hard steps, 12 a second, never smoothly. Shockwave's swells at the server's even speed to the
  wave's reach (5 to 32 studs over 0.5 s at Size 20, read back in a playtest). One shell per aura, out of the world
  (Parent nil) between swells, so it costs nothing at rest. A `.glb` uploads as a Model with `content_type =
  "model/gltf-binary"` and inserts as Model > Model > MeshPart at its authored size.
- **A scrolling `Texture` dresses it** (the user's idea): five Textures (no bottom), a 16-texel tile of dithered bands
  at 5 studs a tile, so the texel stays the disc's however big the shell gets. `OffsetStudsV` moves a whole texel at
  a time, so the bands climb in steps. `Color3` above 1 brightens a Texture the way it does a Decal (1.8 x the tint).
  Not seen: which way a negative `OffsetStudsV` moves on each face (the code assumes up).
- **Game time.** Every timer or step an effect runs from its own Heartbeat (pending beats, the shell's steps, the
  pulse's rim delay, the bench) multiplies dt by `TimeCore.TimeScale`, so a pause or slow motion holds them in step
  with the server's timers. A weapon's `Update` already gets a scaled dt from `WeaponsController`. A sustained
  emitter (Singularity's embers) takes `ParticleEmitter.TimeScale` from it each frame it runs; one-shot particles
  already in flight are not slowed.
- **Weapon Opacity covers the effects.** `applyWeaponOpacity` only reaches the BaseParts and Decals in the weapon's
  model, so the pulse and every ability layer apply the same rule themselves: `1 - (1 - base) x opacity` on each
  layer's authored Transparency (the shell, its Textures, every particle's sequence), read from
  `SettingsController` and kept current by `OnNumberChanged` (which also fires when saved settings load). At 0 they
  emit nothing. The pulse rebuilds its sequences only when the setting changes.
- **Cost**: abilities are seconds apart, so sequences are rebuilt per beat and a pending beat is a small record. One
  flat particle per beat, 10-24 rising ones scaled by sqrt(Size / 20) through `ParticleHelper`. Per aura that has
  used an ability: three parts (two invisible anchors and the shell, out of the world at rest) and about 20 emitters.
  One Heartbeat while anything is pending, disconnected when nothing is.
- **Testing on a clean map**: `flat` regenerates the map with no hills (again for hills), through the same path a
  restart uses, so the enemy actors, props, terrain and minimap all follow; `props clear` takes every prop off. The
  client hears of a mass clear through the `PropsCleared` attribute on `Workspace.Map`. Both read back in a
  playtest: 400 cells at one height on server and client; 0 props, 0 interactables, 0 entities after a clear.
- **Not seen by an agent**: Studio's window was off screen all session, so `capture_screenshot` timed out; the user
  judged it on the bench.

### Resonance's ring (2026-11-16, built, unseen by the user)

Resonance was close to a non-ability (a 25% chance per hit to share 40% of the pulse with the nearest enemy, which the aura
was usually already hitting, and nothing on screen said so). It now strikes a ring out to 1.5 times the aura's damage
radius on every pulse for 50% damage (`AuraShared.RESONANCE_*`), and the art says exactly that:

- **The echo is drawn to the server's ring, not the disc.** Its sheet (`echo`, 96 texels for the reach plus a drawn
  2-texel gutter) starts at the aura's rim and lands on the reach; AuraClient sizes it at `2 / 1.9 x 1.5` times the disc,
  the same sum AuraAbilityFx's `RESONANCE_RING` uses for the cast. The old echo re-rolled the pulse's ring at the disc's
  size, which told the player nothing.
- **It runs on from the pulse.** It is emitted when the pulse's ring lands on the rim (the Ring's lifetime x 8 / 16, read
  off the template), so the pulse reads as one wave carrying past the aura.
- **Tines point back in from the reach**: section 6's "draw nothing past where a hit reaches".
- **The cast shows the reach at once**: a cast `Echo` at the ring's diameter as the chord's first ring lands (0.22 s).
- **Cost on the server, measured** (a live probe, 1,000 Slimes around the player): one extra QueryRadius and one batched
  DamageMultiple per pulse, never a search per enemy. The pulse hit 649 and the ring 286 others, none twice, at
  exactly half the damage; a pulse took 0.22-0.48 ms without Resonance and 0.37-0.75 ms with it, only while it is up.
  The client draws one sprite per pulse.
- **Not seen**: the echo in game. Its sheet was previewed offline (orange on grass green). The ring's landing sound
  (`AuraResonanceRing`, round 4 D) lands with the echo's front, not with its emit, since the pick was heard on that
  beat (Sounds.md).

### Scrolling Textures on many things (the enemy telegraph question)

A `Texture` is a decal-like surface: one extra textured draw per face it is on, and scrolling it means a Lua write to
`OffsetStudsU/V` per Texture per step. On one shell per aura that is nothing. For telegraphs, what counts is how many
are ON SCREEN AT ONCE, not how many enemies exist: a few dozen scrolling Textures stepped 12 times a second is a few
hundred writes a second. Hundreds at once is where it starts to cost, and the price was not measured (a benchmark
probe was written, 100 and 1000 Textures scrolled every frame, but the playtest would not start; run it before
deciding). Where many must animate at once, keep the motion off Lua: a `ParticleEmitter` flipbook (the engine plays
the frames; this is what every aura layer does), or a `Beam` with `TextureSpeed` (the engine scrolls its texture). A
Texture that does not scroll costs what a Decal does.

## 19. Last Wave: the Revolver (built 2026-11-09, picked the same day; the gather picked 2026-11-12)

`src/Survivors/Client/Weapons/RevolverFx.luau`, called from RevolverClient (muzzle, reload, abilities, the Death Line)
and ProjectileController (every bullet, its hits, bounces and splits); templates in `ReplicatedStorage.Effects.RevolverFx`;
the kit is `Assets/effects/revolver/` (its README). Before it, a shot emitted six stock "firewings" emitters off the
model's `Revolver.Fire`, the bullet was a smooth white-to-red Trail, Dead Eye and Fragmentation were a sound each,
and the Death Line was two Neon boxes and a third for the sweep.

- **Picked on the bench** (three styles a piece): Shot **Slug** (a big star, a flame tongue, sparks, smoke, a small
  kick; a pop, sparks and smoke on the hit), Reload **Smoke** (the casings, a puff and a ring), Rapid Fire **Heat**
  (embers and smoke at the start and on every shot), Dead Eye **Reticle** (brackets lock on over the wielder; a glare
  at the muzzle and on every crit), Fragmentation **Prism** (a crystal hexagon that shatters, at the start, small at
  every muzzle, on every split), Death Line **Rings** (shock rings running down the ray). They lost, and were deleted
  with their sprites: Bang and Comet (lighter shots), Casings and Cylinder, Fan and Gatling, Glare and Mark, Shrapnel
  and Spark, Ray (no rings) and Storm (lightning arcs).
- **The gather is the Spiral** (picked 2026-11-12, over Ring, which came straight in). With it the last style went,
  and with it `RevolverFx.Styles`, `WithStyle` and `revolverstyle`: the bench rows are now Before | After only.
  Swirl and Whip (streaks from a whole sphere on the barrel's side, curving round the vertical) were replaced before
  that: the user wanted BeACastleLord's circle.
- **Nothing is drawn inside the gun.** The Fire attachment sits inside the barrel's end and the mesh is 3 studs long:
  a sprite centred on it is half inside the mesh. Every muzzle sprite is LED out along the shot (`FlashLead`,
  `ConeLead`, ...) and the muzzle templates carry a ZOffset of 2.5 to 3 so they draw over the gun. Ability moments are
  drawn at the Fire attachment or over it, never at the gun part's centre.
- **Shot kinds are tints**: gold the plain shot, crimson Dead Eye, cyan Fragmentation (`RevolverFx.ShotKind`), and
  **purple Blend when Dead Eye and Fragmentation are up together** (the user's idea): the round is the jagged splitter,
  its muzzle carries both the glare and the prism, its hits glare like a crit, its split and fragments are purple. A
  fragment's own event does not name its gun, so it takes the kind of the last splitting round fired.
- **Camera: BeACastleLord's recoil, not shakes.** The user found the shakes "a little bit insane" and liked that
  BeACastleLord's aim never moved and its recoil was neat. Its Revolver has no shake at all, only `CameraRecoil` (Up 5,
  Side 2.5 with a rolled sign, Freq 27, Damp 0.5, Roll 0.12), now a spring in CameraController (`AddRecoil`,
  `SetRecoilSpring`) that translates and rolls the rendered camera only, so the aim and the replicated camera never
  move. Rapid Fire's rounds are its fan (0.55 a round, the side rocking left and right), the Death Line's release its
  charged shot (2.4) plus one shake, BeACastleLord's boss pop (3, 0.1, 0.3 s), and each orb level a 0.35 notch.
- **The bullet is a Beam between two Terrain attachments**, its texture stretched once from tail to head, not a
  Trail: a Trail's ribbon smears and is not on a texel grid. A hit is drawn where the bullet is when the server ends it,
  if it is within 4 studs of its target; a bounce is a hit; a split is drawn once.
- **THE DEATH LINE IS A RAY, after the charge in BeACastleLord's Revolver** (its `Gather` and `Kindle`):
  - The floor keeps the telegraph (the kill and pull bands with chevrons, VFX.md 16's mapping), because the bands ARE
    the hit area; after the shot it keeps the scorch and its cinders.
  - **The gun is held out in front, on the line** (RevolverClient's Update, frozen once it fires). The Fire
    attachment sits off the Handle and turned on it, so a Handle looking down the aim left the barrel, and the ray,
    to one side ("a little to the side"). The pose is solved from the rig each frame (`onAimLine`): where the barrel
    would be, turned about its end onto the aim and slid sideways onto the line through the root. The ray also starts
    on the line's centre at the orb's height.
  - **The gather is BeACastleLord's charged shot.** The first version (a sphere of streaks 1.4 to 7 studs out) was
    rejected for coming "from the same place", the second (Swirl / Whip, curving round the vertical) for not circling
    into the gun like BeACastleLord's. Now: streaks start on a RING square to the aim (depth within 0.15 of the
    reach either way), so behind the wielder the circle faces the camera and every streak crosses the screen at full
    length; bearings go round it by the golden angle; 2 to 3 studs out, 2.2 times further at a full charge; 0.3 s of
    flight, creeping at the outside and whipping in (1 - t^2.4). **Only enough to draw the circle**: the rate is
    12 / flight (about 12 in the air at a full charge, a third of that at the start). **Paced to the shot**: a streak
    that could not land by the release even at 2.2x speed is not launched, so the ring closes as it fires. Each turns
    1.4 rad round the aim as it closes, all the same way (a curved Beam, the bezier on the path's tangents,
    BeACastleLord's GroundGlow convention). All on attachments on the gun part, so it rides the gun.
  - **The orb sits in front of the barrel and behind the body.** It was a 5-stud AlwaysOnTop billboard 1.2 studs out:
    over the gun and seen through the wielder. Now its centre is 1.9 studs past the barrel's end, the core sprite is
    2.6 studs and depth-tested, and round it is **the Aura's shell** (the user's idea: `AuraAbilities.ShellMesh` and
    its band skin, plus a bottom face since this one floats), 1.4 / 2 / 2.6 / 3.2 studs across at the four levels,
    swelling a step on each new level, its bands climbing a texel at a time 12 times a second. On the shot it bursts
    out over four frames with the orb's throw row.
  - **The shot**: the orb blows open, a big blast, the recoil and the pop shake, and the ray leaves along the line: two
    camera-facing Beams wrapped along it, a white core and a gold flow (four textures a quarter tile apart swapped 30
    times a second: a Beam has no texture offset to step). The wide dithered halo was cut: it read as a flat plane down
    the whole ray. It opens at twice its width and falls back in hard steps, then beats.
  - **It does not stand there, but it holds long enough to read.** The whole ray held for the 5.7 s sweep read as damage
    still being dealt behind the front; a 0.4 s hold then disappeared inside a swarm. It holds whole for 1.1 s, then its
    tail tears away down the line (sparks and smoke where it leaves) until it rides 160 studs behind the front as a
    lance. The server still hits the whole rectangle behind the front for the sweep (once an enemy).
  - **The pull bands close, they do not vanish.** They were unparented on the shot, and the user saw the side arrows
    go "on a snap". Now they close onto the kill band in five hard steps over 0.3 s, eaten from the outside in so
    every texel keeps its size (the width snapped to the picture's 64 columns, the right band's offset holding its
    picture against its moving +X anchor), their chevrons racing in at ten times the charge's speed, white-hot on
    the shot and cooling a step at a time, then slamming into the band's edges with a pop, sparks and dust 6, 18 and
    30 studs down the line. **Not seen**: whether the right band's offset holds (if its chevrons jump outward each
    step, flip the sign of `fullWidth - width` in `closePull`).
  - **The end is a break-up, not a cut**: the lance breaks into six segments, one going out every 0.09 s in a scattered
    order (a hard-edged Transparency sequence), each throwing sparks, a pop and smoke where it was, the rest thinning.
  - The ray is fixed in the world from where it was fired, like the server's hit rectangle, and level, so it passes
    through hills. **Not seen**: which way OffsetStuds moves the floor's chevrons.
  - **The release blasts round the wielder (2026-11-16, the user: damage "8 studs from the player", "a shockwave" on
    the shot, as juicy as it can be; then "24 studs instead of 8").** Server: everything within
    `DEATH_LINE_BLAST_RADIUS` (24, flat) takes the ray's
    damage once, loses the charge's Magnetized (it shares MagnetTarget with Repulsed and would drag the thrown enemy
    back) and is Repulsed away from the wielder (20 stacks x Knockback, 0.4 s, the Stomp's class). Its hits are marked
    in the sweep's hit set, so the ray does not hit them again or Stun them in place instead of flying. Client, all in
    `FireLine`, no new templates: **the Aura's Slam twice** (`AuraAbilityFx.Start` on two hidden discs in the line's
    folder, as the tutorial borrows it), a gold wave as wide as the hit and
    a white-hot core 0.3 as wide inside it, run at 0.45 / 0.25 of the Slam's time so the wave lands on the rim at
    0.225 s (at 8 studs it was 0.3 / 0.2 and 0.15 s; a 24-stud wave that fast reads as a pop); a big flash and ring,
    embers up and sparks out along the floor on eight bearings; on the rim when the wave lands, pops, sparks and dust
    on sixteen bearings (about 9 studs apart); a gold light on the floor, range 48, stepping out over 0.45 s (the ult:
    the flash palette allows it). **Sound**: `RevolverDeathLineBlast` (Sounds.md, Review/DeathRay round 2), a world
    cue at the feet under the release. `RingSizes` gives Sparks and Smoke 32 slots and Pop 24: at 12 the sweep's front and tail already kept them busy
    and the blast's would have been skipped. **Probed in a playtest (server only)**: an enemy 4 studs behind the aim,
    out of the ray, took the blast's damage, lost Magnetized, was Repulsed, not stunned, and was 7.7 studs off 0.4 s
    later (at the 8-stud radius). **Not seen by anyone**: the client side (the Slams, the rim, the light).
- **Budget**: a ring of 12 pooled attachments a burst template, a burst skipped when its next slot is busy, and only
  the properties that changed written. **Hits are capped at 8 a frame and skipped past 160 studs from the camera's
  focus.** Measured in Studio (server peer, 2000 runs): a hit costs about 3 us. Bullet rigs pooled. One Death Line per
  cast, built and destroyed with its streaks, orb and ray. **A stepped piece writes only on its step**: the orb's
  shell is about a dozen property writes (size, transparency, six textures' offset and transparency), so between its
  12-a-second steps only its CFrame follows the gun; the orb, its light and its shell show and hide through one cached
  flag rather than three writes a frame. Up to 16 streaks a frame cost 4 Rodrigues turns each, nothing next to that.
- **Lessons from this weapon, for the next one:**
  - **Measure the rig; never assume the Handle looks down the barrel.** The Revolver's `Fire` attachment sits at
    x = -1.3 on a 3-stud mesh (the barrel's end) and looks along the part's -X, while the gun hangs off the Handle with
    an offset and a 50-degree roll. "Point the Handle down the aim" left the barrel and the ray beside the line. Solve
    the pose from the rig: Part1 = Part0 * C0 * Transform * C1^-1, the attachment rigid on Part1.
  - **`AlwaysOnTop` draws through the wielder.** It was used to lift the orb over the gun's mesh; the user saw it
    through their own body. Move a sprite out past the mesh instead, and let it depth-test.
  - **A camera kick reads at Ballarc's distance with BeACastleLord's numbers.** A shot's kick (Up 5, Freq 27, Damp
    0.5) peaks at 0.10 stud, 45 ms after the shot: about half a degree at the 12.5-stud zoom, a small punch. The
    old Perlin shakes (up to magnitude 9) moved the whole view several studs and read as the aim being thrown.
  - **A charge's streaks are timed to the release** (a deadline), not only to a rate: otherwise the shot's flash cuts
    the last ones in half mid-air.
  - **Round 4 (2026-11-09) has not been played**: the recoil, the ring gather, the shell orb, the centred pose and the
    purple Blend were linted and compiled only; the playtest would not start (Studio minimized).

- **On the body (2026-11-12; previewed in ror, probed in a playtest, unseen by the user)**: templates
  `RevolverFx.Body`, specs `BODY` in RevolverFx, preview `tools/vfx/preview_revolver.py`. No new sprites: the kit's
  spark, smoke, glare and shard, the Aura's mote and the Greatshield's chevron.
  - **Rapid Fire**: heat embers, a little gun smoke and orange buff chevrons rise off the body while it fires.
  - **Dead Eye**: crimson glints wink on the body (flicker steps) over crimson heat, and the player's own outline
    blends to crimson while it lasts (`PlayerOutline`, below). The first build laid a second, Occluded Highlight over
    the body; the user pointed out every character already has an outline, so the ability recolours that one instead.
  - **Fragmentation**: cyan shards tumble up off the body and drop back.
  - **Blend**: while both are up, the Dead Eye and Fragmentation auras and the outline turn purple together
    (`tintBuffs`, on every start and stop), and go back to their own tints when one ends.
  - **Death Line**: gold heat rises off the body through the charge, its rate and a gold light stepping up with the
    orb's level (the only light of the kit's body pass: it is the ult). On the release the body flashes gold (Hit
    steps), the shooter's own screen takes the impact frame, and sparks and smoke blow back off the chest while the
    ray still leaves the gun (the muzzle flare already held there).
  - **The gun holds still through the ult** (2026-11-12, the user: the revolver "still goes to the sides that is
    shooting, making it lose the epic moment"). The auto-attack kept firing during the Death Line, and each shot ran
    the normal shot pose: it snapped the Handle's Transform toward its target, Update lerped it back onto the line,
    and with Rapid Fire up the shot welded the gun into the hand and Update stopped writing the pose. Now a shot
    while the Death Line is up (`deathLineVisuals[weapon]`) only fires: sound, muzzle, bullet, no pose, no kick, no
    clip; Rapid Fire's start leaves the pose alone, and Update keeps holding the gun out even while Rapid's shots are
    recent. **Not played**: linted and compiled only.
  - **Dead Eye's reticle was off-centre** (the user: the circle sits "a little at the top left" of the corners). A 32
    frame's centre is between texels (15.5), where `radial` centres the ring and the 2x2 dot; the brackets' corners
    were at 15.5 +- 6 = 9.5 and 21.5, and `plot` rounds a half up, so they landed on 10 and 22, a frame centred on 16.
    Redrawn with every piece on whole texels symmetric round 15.5 (corner offsets on half-texels, the lock's lines two
    texels wide like the dot); a check confirms frames 0 to 11 mirror exactly. Image 118385809378743.
  - Every aura ends on the ability's stop (AbilitiesController calls the handler again with the flag off), on death
    and when the gun is removed (`RevolverFx.EndBuffs`).
  - **In ror the first sizes were specks** (embers 0.35, glints 0.7, shards and motes 0.3): at the game's distance a
    body sprite under ~0.45 half-size disappears. Raised to embers 0.55, glints 1, shards and motes 0.45, still under
    the Shovel's ~1-stud cap.

- **The gun's own motion** (recoil spring, reload toss, cast flourish, orbit drift, the Death Line's strain) is
  `RevolverMotion.luau`, written up in Animations.md 15. It never touches the Handle joint while Rapid Fire's clips
  hold the gun.

## 20. Last Wave: the Boots (built 2026-11-10, picked 2026-11-10; unseen by an agent)

`src/Survivors/Client/Weapons/BootsFx.luau`, called from BootsClient (every step's shockwave and Momentum's echoes,
Shockdash, Momentum, Fault Line, Stampede); templates in `ReplicatedStorage.Effects.BootsFx` (`Burst`, `Ride`,
`Ground`); the kit is `Assets/effects/boots/` (its README). Before it, a step was a pooled Neon cylinder fading by
alpha, and every ability was `VisualEffects.ShowExplosionEffect` (a smooth sphere) in its own colour.

- **Each piece had three styles on a bench; the user picked one each** and the losers, their sprites (stomp, pillar,
  swath) and the style switch are gone. `bootsbench [piece]` now stands one runner a piece (a copy of your avatar,
  anchored, lapping a 9-stud circle at 20 studs a second), every piece side by side or only the one named, looping it
  at its real numbers with its sounds.
  - **Step: Gust** (wind arcs turning outward with speed lines). Its runner cycles the plain, Momentum and Stampede
    tints a lap at a time.
  - **Shockdash: Gale and Comet together**, as the user asked ("Gale shows more in the ground that covers the dash but
    I also like the little effects of Comet"): a gust laid on the floor every 4 studs of the dash at the hit's width,
    with Comet's speed lines and sparks shed off the feet; where it stops, a wide gust and sparks and speed lines
    thrown on ahead.
  - **Momentum: Streaks** (speed lines shed behind for the whole buff).
  - **Fault Line: Magma** (an orange tear, geysers out of it).
  - **Stampede: Dome** (the Aura's low-poly shell swelling gold over the wielder, cracks and rocks), dust and sparks
    kicked off the feet for the buff.
  - Rejected, for the record: Step Ring and Quake, Shockdash Comet alone, Swath and Gale alone, Momentum Wisps and
    Afterimage (Neon ghosts of the body), Fault Line Rift and Seismic, Stampede Herd and Pillar.
- **THE THIRD ABILITY IS NEW: Fault Line, replacing Chainstep.** Chainstep teleported between the five nearest
  enemies, which stopped the player's own running on the one weapon that is about running (the user: "it is bad and
  doesn't fit the boots because it stops movement by teleportation"). Fault Line tears the ground wherever the wielder
  runs for 3 s (x Duration), then the whole tear erupts from its first point to its last, hitting (3x Damage x
  AbilityDamage x the speed multiplier, read when it erupts) and slowing (4 stacks, 3 s) everything within
  `FAULT_HALF_WIDTH_MULT` x Size of it, once each. The run decides the shape: circling a pack draws a ring round it.
  - **Both sides draw the same tear.** `BootsShared.RecordFault` keeps a point every 2.5 studs (120 at most; a teleport
    breaks the tear instead of joining across it), and `FaultEruptSpeed` runs the eruption at 140 studs a second, or
    faster so a long tear still finishes in 0.6 s. The server records it in `BootsServer.Update` and erupts it the
    moment `IsAbilityThreeActive` goes false (on time, or cut by a stun or a down); the client does the same off the
    StopAbility hook, so the geysers run down the tear in step with the hits, with no Blink event.
  - The name is a new `EAbilitiesNames.BootsFaultLine = "Fault Line"`; `BootsChainstep` is gone. "Chainstep" stays in
    old saves' SeenNames, unused. Its sounds are `BootsFaultLine` (the tear opening) and `BootsFaultErupt` (three
    takes); Sounds.md has them.
- **The tear is drawn as wide as it will hit** (a strip per point, a `Texture` 16-texel tile at the strip's width), and
  pulses between two glows while it is open: a warning of real danger (section 3), the danger being to the enemies.
  Where the eruption passes, its strip goes white-hot and closes in hard steps. **Not seen**: whether the tile's
  zigzag carries on across strip joints (`OffsetStudsV`; if it jumps at every joint, flip its sign in `layTear`).
- **Sizes follow the server.** A stomp's sheet is drawn at the server's radius (Stampede's already x1.3); Shockdash's
  pieces at `DASH_RADIUS` x the Size ratio, its hit's half-width; Fault Line's at its half-width. Thrown things grow
  with sqrt(radius / 8), the base Size.
- **It steps itself**, on one Heartbeat on game time (`TimeCore.TimeScale`) that connects when something starts and
  disconnects when nothing runs, the way AuraAbilityFx does: BootsClient.Update and the bench never step it twice.
- **Budget**: rings of 24 pooled emitters a burst template (the eruption fires up to ~30 geysers a second); one Ride
  attachment per running sustain, destroyed 0.9 s after it stops. Measured on the bench (2026-11-10, a playtest
  probe counting every 3 s): attachments under Terrain grew as templates were first used and held flat (216-219, 288-291
  once the geysers and pillars were in), 69 tear strips for three 3-s tears all closed after the eruption, one shell per
  Dome (these counts were taken with every style still in). On the server, a 30-stud tear through a pack ran 14
  segment queries and hit three enemies once each, 0.05 s apart as the eruption travelled.

- **Every flat piece lies on the floor under it** (section 6): the stomp's sheets, the dash's gusts, the buffs'
  sheets, the Dome and every tear strip follow the slope or rock they are on (`groundAt`, one raycast per piece;
  Fault Line probes each point once, when it is recorded). Thrown things go along the normal too. Checked in a
  playtest on the map's slope parts (2026-11-11): a stomp's gust attachment came out facing the slope's normal to
  four decimals, 0.12 studs over it. The Aura's world-left layers, rising layers and shell now take the disc's tilt.

## 21. Last Wave: the Shovel (built 2026-11-10, picked 2026-11-11; abilities made lines; footprint Furrow; unseen by an agent)

`src/Survivors/Client/Weapons/ShovelFx.luau`, called from ShovelClient (every strike pass, its Earthshaker spikes and
Excavator lobs, the four abilities); templates in `ReplicatedStorage.Effects.ShovelFx` (`Burst`, `Ride`, `Ground`);
the kit is `Assets/effects/shovel/` (its README). Before it, a strike drew nothing but its sound and every ability was
`VisualEffects.ShowExplosionEffect` (a smooth sphere) in its own colour.

- **Each piece had three styles on a bench; the user picked** and the losers, the divot sprite, the unused templates
  (Divot, Quake, Geyser, Chunk) and the style switch are gone. `shovelbench [piece]` stands one cell a piece (a copy of
  your avatar with four shovels, the game's own pose) looping it at its real numbers with its sounds.
  - **Strike: Shock** (a wind ring and speed lines driven out of every shovel).
  - **Groundbreaker: Eruption** (spikes thrown up down every shovel's line, 0.03 s a step), now over a gold crack that
    glows until the last spike is up and closes in hard steps, a smack at each line's root and end.
  - **Earthshaker: Spikes** (spikes thrust up one after another down each strike's 25-stud line, rocking side to side),
    a smack and sparks where each line ends. Its cast throws a spike line out of every shovel at once.
  - **Whirlwind: all three together**, as the user asked: the Cyclone sheet turning under the wielder, and off every
    spinning shovel Gale's speed lines, Debris's clods and Cyclone's grit, each on its own attachment (each throws its
    own way). Each whirl strike draws a gust halfway down every shovel's line and another at its end.
  - **Excavator: Heap, thrown like Barrage** ("they are smoother"): the purple dome over a crater, and every shovel lobs
    an arc of earth down its line on the cast; every strike lobs clods 28 studs down every line, landing together with a
    thump. Heap's straight flying chunk is gone.
  - Rejected, for the record: Strike Clod and Crack, Groundbreaker Quake and Crater (round, the Aura's shape),
    Earthshaker Ripple and Fissure, Excavator Barrage's ring and Drill.
- **THE ABILITIES ARE LINES NOW** (the user: "differentiate the shovel more from the aura... in the early game each
  shovel counts only to the direction it is looking, like the basic attack but powerful"). `ShovelShared.LineOf(size,
  reachMult, widthMult)` gives a line from the wielder out along a shovel's facing; server and client both read it.
  - Groundbreaker: every shovel's line out to `FORMATION_RADIUS + REACH_MULT 5` x half a strike's length (30 studs at
    base Size), 1.5x a strike's width, 4x Damage x AbilityDamage, each enemy once per cast. It was one 3x-Size rectangle
    centred on each shovel (30 x 15 at base, reaching behind the wielder): a blob, not a line.
  - Whirlwind: every strike hits each spinning shovel's line where it points, out to 15 studs at base (`REACH_MULT 2`),
    a strike's width, each enemy once per strike. It was a full circle of radius 10 every strike. One shovel now sweeps
    instead of covering everything: a real loss early, by the user's design; many shovels close the ring.
  - Earthshaker's and Excavator's lines were already lines and are unchanged; Groundbreaker still runs them when their
    buff is up. The plain strike's hit is unchanged (a `length` x `width` rectangle centred on each shovel).
- **Sounds picked 2026-11-11** (`Assets/Sounds/Review/Shovel/README.md`): two new cues (`ShovelWhirlHit` on every
  whirl strike, `ShovelExcavatorLand`, which ShovelFx plays when the lobs land: Excavator strike A's heavy stone slam,
  four takes, after the user moved off C's Bass Hit) and two layers played with a kept cue
  (`ShovelGroundbreakerSpikes`, `ShovelExcavatorQuake`).
- **Every piece lies on the floor under it**, as the Boots' do (section 20): one raycast into `Workspace.Map` a piece
  (the feet from 2 over to 4 under them; a line's points round the last point's height, 6 over to 10 under, so a line
  climbs and drops with the ground). Flat sheets, crack strips, the cyclone sheet, the dome and the sustains face the
  normal; thrown things go along it. Spikes face the camera, so they stand straight up on any slope.
- **Every hit shows its rectangle** (the user: "the shovels attack in a rectangle and the effects of the basic attack
  are a circle... will it give a readable way on where is attacking and where does damage?"). Shock's ring was drawn
  `length` across over a `length` x `width` hit: twice the hit's width, and no edges. Now each strike lays its
  footprint (a Ground texture on a part the hit's exact size, both ends on the floor), and the ring is drawn `width`
  across so it stays inside. Each Whirlwind hit lays the footprint from the wielder out to `reach` on every blade's
  line, and its gusts are a width across, the tip's half a width in from the end. Footprints are pooled (a strike lays
  one per shovel every second).
- **The footprint is Furrow** (picked 2026-11-11, round 3): a trench ploughed out along the hit, lumpy soil ridges down
  both sides, clods, a heaped lip at the far end; it ploughs out from the wielder in four steps (0.1 s, flashing),
  holds to 0.2 s, then its tail chases it off the far end by 0.42 s, redrawn every 0.05 s and writing only what
  changed. Round 1 (a plain swipe sprite flashed 0.06 s then shut in three steps) lost: "it doesn't have any animations
  and it disappears in a snap". Round 2 (the same plain sprite moved four ways: Sweep, Stamp, Surge, Shut) lost: "I
  want the actual vfx variants to look different, not only the animations, I don't like how simple the current one
  looks". Round 3 lost, for the record: Slash (a blade's crescent at the far end, speed lines swept back, dashed side
  rails; slammed down from a third too big), Shatter (plates and glowing seams; cracked at once and settled), Arrows
  (chevrons and rails in a seamless tile run outward). **A look is chosen with its art, not its motion**: bench
  candidates that differ in what they draw, each with the motion that suits it. Their sprites, textures, the
  `ShovelFx.Styles` switch, `shovelstyle` and the bench's styled row are deleted.
- **Many shovels pile their footprints up at the feet** (the user: "they start from the character position... they all
  overlap when there are like 8 shovels"). That is where the hits really overlap: at 8 shovels the rectangles share
  the floor out to about 6.4 studs (8 x 5 studs of width round a 2 pi r ring). So the sprite thins out toward the
  wielder (`near_keep` in the sprite script: solid over the far half, a dither falling to 12% at the feet), and the
  far edge, the reach, is what reads.
- **Past base Size they pile up at the feet again** (the user: "when I have a lot of size passive the effects of the
  shovel basic attack start to overlap again on where the character is"). Each rectangle is centred on its shovel, 5
  studs out, so at 3x Size it reaches 10 studs back past the wielder and every shovel's sheet crosses the feet; the
  wind ring sat on the shovel at the full width (15 studs at 3x), so eight of them stacked there too. Now a strike is
  drawn from where it stops overlapping its neighbours (`width / 2 / tan(pi / count)` out, 0 for two shovels, the
  whole rectangle for one), but never from further out than half its far end (`Tune.StrikeClearShare`), and its ring
  sits in the middle of what is drawn, no wider than the spacing to its neighbours' rings there. 8 shovels at 3x Size:
  drawn 10 to 20 studs out, rings 10 across (were 15, at 5). **The hit itself is unchanged**: the drawing leaves out
  the part every shovel shares, where the wielder already stands.
- **Unseen: which way the Furrow lies.** `Tune.IsSpriteTopAtBack` (section 6) turns its part so the sprite's top row
  (the lip) is the far end; if the lip shows at the wielder's feet, set it false.
- **Groundbreaker's spikes**: 0.7 of the base line's spike (its width / 2.8), rocking 0.92 / 1.08 down the row, and
  growing only with the square root of the width, as thrown things do (`Tune.EruptSpike`). They grew with the width
  itself from 1.1x at the root, and were too big at the start of the line and towered at a big Size (the user: "when I
  have a lot of size the first ability spikes are too big", then "the groundbreaker spikes starting size is too
  big"). The crack and the line still take the real width.
- **Groundbreaker's crack narrows shut as it fades** (the user: "the lines that leave the first ability disappear
  instantly instead of smoothly", but smoothly under the ult). It closed in two transparency steps (30%, 60%) over
  0.18 s; Gold is brightened 2.2x, far past white, so both steps looked fully open and it snapped off, while the purple,
  less clamped, showed them. Now five steps of 0.06 s, each fading and narrowing it (`Tune.StripNarrow`, 85% narrower
  at the last). **A fade on a colour brightened past white does not read: shrink or move it too.**
- **Whirlwind's shovels coast to a stop** (`ShovelClient.SpinDown` / `SpinDownAngle`, also on the bench): when it ends
  they slow at a steady rate from the spin's own 5 rad/s to the next formation slot ahead, at least
  `SPIN_DOWN_MIN_SECONDS` 0.35 s. Checked in lune over 1000 stop times: they start at the spin's speed, end at 0 and
  land on a slot to 1e-14 rad; 0.35-0.66 s at 8 shovels, 0.35-0.98 s at 4, up to 2.9 s for one shovel (the next slot
  can be nearly a full turn on). Strikes during the coast are drawn on the formation, where the server hits, so a hit
  can show a little off its still-turning shovel for that half second.
- **Earthshaker's line grows with Size** (the user: "the spikes of the second ability of the shovel doesn't scale their
  size with the size passive"). It was a fixed 25 x 3.5 studs on the server and the client, so at a big Size the strike
  out-reached it and its spikes looked tiny. `ShovelShared.ShockwaveOf(size)` scales both with Size the way the strike
  does, on the server (`damageBuffLines`) and in `spikeLine`; the spikes, their spacing and their sway grow with the
  square root of Size, like Groundbreaker's. This is a gameplay change: the shockwave hits further and wider past base
  Size. Excavator's dirt chunk (28 x 3) is still fixed.
- **Groundbreaker reaches 30 studs at base Size, and that is the damage** (the user asked "they go too far, it's really
  how far the damage reaches?"): `LineOf` out to `FORMATION_RADIUS + REACH_MULT 5 x` half a strike's length, measured
  from the wielder; the server takes an enemy whose centre is in the rectangle. The drawing overshot it: the end smack,
  13.5 studs across, sat on the last spike and painted to ~36 studs. Every line's end piece now fits inside it
  (section 6): Groundbreaker's and Earthshaker's end smacks are the line's width, half a width in, their last spikes
  half a sprite in; Excavator's lobs land half a width in from the 28-stud end, and its thump plays when they do.
- **While Excavator is up every ability draws in its purple** (the user: "when I'm with the ultimate the color of the
  other abilities should also change colors because the ultimate changes to purple"). `ShovelFx` keeps the keys whose
  Excavator is up (`excavating`) and `abilityTint` swaps an ability's own tint (Gold, Shake, Wind) for `Tints.Ult`:
  Groundbreaker, Earthshaker's cast and every spike line's smack, Whirlwind's cast, hits, blades' wind and the
  Cyclone sheet. A Whirlwind already spinning is recoloured on the spot when Excavator goes up and back when it ends.
  Dirt, rocks and dust stay earth-coloured. Strikes already were purple under it.
- **The spike sheet has a 2-texel gutter** (section 6): the line over every spike was its neighbour's foot.
- **Optimized in the same pass**: Whirlwind's step reuses one `seenBlades` table instead of making one a frame, and a
  footprint writes its colour and transparency only when they change (twice in its life), its size and CFrame only on
  its 0.05 s frames.
- **The shovels rise as they grow** (`ShovelClient.RestY`). ScaleTo grows a shovel round its pose origin, and the blade
  hangs 1.6 studs under it a scale, so at Size 20 the blade sank 1.6 studs into the floor (the user: "when the shovels
  increase in their size they go underground"). They are lifted by that growth, keeping the blade's tip where it rests
  at base Size. The depth is read off the template's weld and box, divided by the template's own scale: **the
  template is authored at scale 2** and ScaleTo sets an absolute scale (reading it without the division lifted them
  twice too far).
- **The shovel model grows with the square root of Size's scale** (`ShovelClient.ModelScale`, `MODEL_SCALE_POWER
  0.5`; the user: "the size scale of the shovels model is too much"): 2x at 4x Size, where it was 4x. Only the model:
  the hit still grows with Size itself. `RestY` takes the model scale, so the lift still matches the blade.
- **The bench steps on game time, and game time is 0 until a run starts**: `shovelbench` in Studio before a run draws
  nothing. Drive `ShovelFx.Update` by hand in a probe, or start a run first.
- **The blow lands on the slam, not on the event**: the bonk slams down in 0.07 s (t^2) and lifts back eased; every
  strike is drawn on that frame (`Tune.SlamSeconds`).
- **Budget**: rings of 40 pooled emitters a template, 96 for Spike (Groundbreaker and Earthshaker's cast stand ~7 down
  every line at once); three blade attachments a spinning shovel, only while Whirlwind is up. Measured on the bench
  (2026-11-11, all five cells, a playtest probe every 2.5 s): about 538 attachments under Terrain, flat; 24 crack
  strips open after a Groundbreaker (4 shovels x 6 segments), all closed after; 12 blade rigs while spinning, 0 after.
  No ShovelFx errors.
- **Not seen, to check on the bench**: which way the Cyclone sheet turns against the shovels (if it spins against
  them, flip the frame order in `cyclone()`); whether the crack strip's zigzag carries across joints.
- **Not run in the game itself**: the bench ran in a playtest; a probe gave the character a Shovel on the server only
  (the client never got it), so ShovelClient's hooks on a real weapon are linted and compiled, not played.

- **The shovels' own motion** (the blows, rising and sinking, Whirlwind's lean) is `ShovelClient.Pose`, written up
  in Animations.md 15.
- **On the body (2026-11-12, section 25; previewed in ror, probed in a playtest, unseen by the user)**: each lasting
  ability keeps a BodyFx aura on the wielder, started and stopped with its feet sustain (`ShovelFx.BODY`, keyed by
  the sustain slot). Earthshaker: pebbles hopping up off the body and orange embers rising. Whirlwind: bands of wind
  (`windband`) lying flat round the torso from hips to chest, a slim box keeping them centred, flickering in and out
  in hard Transparency steps. Excavator: purple power licking up (the Greatshield's `wisp`), clods of earth lifted off
  the body that hang and drop back, a purple light; its cast flashes the body, throws rocks and clods up off the chest
  and gives the wielder's own screen the impact frame. Earthshaker's cast throws the same chest burst, without a
  flash. Only the ult flashes or lights. Under Excavator the other auras turn purple and back (`BodyFx.AuraTint`), as
  the rest of the kit does; the dirt rides keep their own colour (`TRide.Tint`).
  - **What the ror previews changed** before anything was uploaded: the embers came out white streaks (a white-hot
    birth at Brightness 2.2 on a small spark): Brightness 1.5 keeps them orange. The lifted clods at 0.8 of a strike
    clod and 8 a second piled over the body and hid it: half the size and 5 a second. Excavator's wisps at Brightness
    1.7 showed white tips: 1.5.

## 22. Last Wave: the Yo-Yo (built 2026-11-11, liked the same day; sounds picked; unseen by an agent)

`src/Survivors/Client/Weapons/YoYoFx.luau` is the rig AND the effects: the yo-yo models, their formation, every path
(throw, Counterweight's recall, Around the World's orbits, the colossal) and everything drawn with them. YoYoClient
only reads the server's moments and stats, plays the cues and jolts, and calls it; `yoyobench [piece]`
(`Debug/DebugYoYoController`) drives the same calls on a copy of the avatar. Templates in
`ReplicatedStorage.Effects.YoYoFx`; the kit is `Assets/effects/yoyo/` (its README). Before it, every ability was
`VisualEffects.ShowExplosionEffect` (a smooth sphere) in its own colour, and a throw drew nothing but the model.

- **What was asked, and the causes found:**
  - **Counterweight snapped the yo-yos home.** The client cleared every throw (`throwStartClock = math.huge`), so each
    yo-yo jumped to its slot on the cast frame, and the heavy throw left from there. The ability's STOP also ran the
    same function (the hooks fire on both edges) and snapped them again. Now the cast whips each yo-yo home from where
    it is drawn in 0.15 s, accelerating (`Tune.RecallSeconds`), the heavy throw waits out that recall and still reaches
    its apex on the server's beat, and the stop edge draws nothing.
  - **Every other change of path blends** (`Tune.BlendSeconds` 0.2, ease-out from where the yo-yo was last drawn): a
    throw cut short, Around the World starting mid-throw or ending, a revive.
  - **The ultimate was invisible.** The colossal was lifted 25 studs ABOVE its point (`COLOSSAL_VISUAL_LIFT`), 55
    studs ahead, so its body floated about 36 studs up, off the top of the follow camera. And **the yo-yo's Handle is
    the top of its string**: the body hangs off it on a weld, 3 studs under at scale 1 (30 at the colossal's 10), so
    anything placed "at the Handle" is a string's length off. The colossal's body is now placed centred on the
    server's point (its weld worked back to the Handle each frame), with its face turned 55 degrees toward where it
    was thrown from. Measured in a playtest: the body 4-7 studs over the player's root, on screen (y 160-440 of 1080)
    for all 8 s.
- **One look a piece, no variants yet.** Section 1's bench of three a piece was not built this round; if a piece reads
  wrong, bench rivals that differ in their art (memory: VFX variants differ in art).
  - **Throw**: the string (a Beam from the chest to the body, taut out, slacker back, a twang through it at the apex),
    speed lines and glints left behind, the yo-yo leaning into its flight and spinning faster, a wake on the floor at
    the hit's width under the string, a "ting" snap at the apex, a pop as it comes home. Cyan; violet while Infinity
    Loop is up.
  - **Counterweight**: a gold slash along each line the server cuts (apex to wielder), its far end running home with
    the yo-yos; a clack, sparks and a ring as they land in their slots and swell; a gust as the heavy throw leaves;
    a bigger snap and a slam under each heavy apex.
  - **Tether**: the strings go razor (a jagged pink thread scrolling), the wake is drawn from the wielder at Tether's
    width, sparks crackle off the yo-yos and round the feet.
  - **Around the World**: a gust and streaks on the cast; under each orbiting yo-yo a radar sweep out to its ring,
    turned every frame so its arm points at it; the wake from the wielder to the yo-yo is the sweeping bar the server
    hits.
  - **Infinity Loop**: the colossal thrown out of the wielder's hands on an arc, growing; a slam and a ring where it
    arrives; a violet vortex sheet at the damage radius, a ring pulsed on every damage tick, streaks pulled in from
    past the edge, motes rising, a light, and a thick razor string back to the wielder; on the end it is pulled home
    down a violet slash, shrinking, and bursts at the feet.
- **Not seen**: which way the sweep's trail lies (`Tune.IsSweepFlipped`, reasoned from section 16's mapping, if the
  trail shows ahead of the yo-yo set it true), and which way the wake's chevrons point (row 0 is the far end, laid
  as the Shovel's Furrow is).
- **Checked**: StyLua, Selene, compiled; in a playtest the real path (the Yo-Yo given on the server, all four abilities
  fired through their hooks) and `yoyobench` ran with no errors, pooled attachments growing as templates were first
  used and then holding.
- **Liked ("Good, I like it"), then sounds** (`Assets/Sounds/Review/YoYo/README.md`, Sounds.md "Yo-Yo"). The beat
  sounds (apex ting or heavy slam, Counterweight's clack, the colossal's landing, the vortex pulse, the burst home)
  play from YoYoFx on the frame the beat is drawn, above the Particles and opacity gates, so they still land with
  particles off; the bench plays them too, so it adds none of its own for those beats.
- **One formula for what is hit and what is drawn.** The corridor's half width and a throw's legs were copied five
  and four times (YoYoServer three times, YoYoClient, the bench). They are now `YoYoShared.GetHalfWidth(sizeScale,
  isTether)` and `YoYoShared.GetThrowLegs(projectileSpeed, attackSpeed, isInfinity)` (flight out, hold, flight back,
  rest), read by all three; a copy that drifts draws the wake at a width the server does not hit. Checked in lune
  against the old formulas over a grid of speeds and sizes: equal to rounding. The one change: the server's fire rate
  now floors Attack Speed at 0.01 like every other caller, which only matters between 0 and 0.01.
- **Per-frame writes only on change.** The review after the build found the string's width, the sweep's size and the
  colossal's light, string width and Enabled written every frame though they hold for seconds; each is now compared
  with the last value written (kept on the visual or colossal table) and skipped when equal. The colossal's handle
  offset (`weld.C1 * weld.C0:Inverse()`) is worked out once at its creation (at scale 1, so it is multiplied by the
  colossal's Scale when used: see "The Yo-Yo on the body"), and
  YoYoClient's rig lookup checks one property (`rig.Wielder.Visual.Parent == model`) instead of `FindFirstChild`
  every frame. Do the same in the next effect: in a per-frame step, an Instance write that usually repeats its last
  value is compared first.
- **Testing it: a level-up pauses the client.** In a solo playtest every level-up choice pauses `TimeCore` on both
  sides, and YoYoFx runs on game time, so the rig, its beats and their sounds freeze until the choice closes (a probe
  counted 0 `YoYoFx.Step` calls for 13 s). Stubbing the server's `TimeCore.Pause` does not reach the client. A
  missing beat in such a run is the pause first: count `Step` calls before suspecting the code.

### The Yo-Yo on the body (2026-11-12, unjudged)

Only the ult (the rest were liked as they are). While the colossal is out the wielder's body shows they are the one
spinning it; all of it lives in `YoYoFx` (`BODY` specs, `endBody`), so the bench draws it too. Templates
`YoYoFx.Body` (`Orbit`, `Surge`, `Glint`, `Umbra`, `Flare`, `Mote`); one new sprite, `orbit`; preview scenes
`tools/vfx/preview_yoyo.py`.

- **The cast**: a violet Hit flash over the body, the outline violet (`PlayerOutline` layer `InfinityLoop`), and two
  auras for the ult's length: the yo-yo's loop round the waist (`Loops`, the Shovel's band technique: a slim box,
  no lean, a looping flipbook started at random) and violet power surging up with the apex's glint winking on it over
  dark Umbra motes, with a light (1.5, flashing 5). The ult comes back every 80 s, so it earns the flash and light.
- **The orbit sprite** is the kit's own: two yo-yo beads with hot tails chasing round a dim dashed track, the track
  drifting back the other way. Two-fold, 16 frames a half turn, 32 texels over 5.5 studs. Different art from the
  Shovel's wind band (no track, no beads), so the two kits do not wear the same ring.
- **The landing**: the aura is "recast", which flares its light again (BodyFx restarts a running aura's flash).
- **Every damage tick**: two streaks thrown from the chest up the string toward the colossal, so the power reads as
  coming from the body.
- **Home**: when the colossal bursts at the feet, a flare of sparks and flickering motes off the chest
  (`BodyFx.Burst`), a pale violet Hit flash, and the impact frame on the wielder's screen: the recall is the kit's
  hardest blow (4x damage along the line), and it lands on the body.
- **One ending for every way the colossal goes**: home, dropped when the wielder is downed, recast, or the rig
  destroyed (weapon removed). `destroyColossal` calls `endBody`, so no path leaves an aura or an outline layer on.
- **In ror**: the rising sparks first came out white streaks at Brightness 1.5 with white for 30% of their life;
  white only for the first 15% and Brightness 1.4 kept them violet. The orbit bands read level round the torso.
- The Yo-Yo bench now stands its cells on `benchStandIn` (its own copy is gone), so the outline shows there.
- **Probed in a playtest** (game time, `yoyobench InfinityLoop`): no script errors; both auras up from the cast, the
  stand's outline violet (0.65, 0.35, 1) for the whole ult; at the colossal's return the home burst and its Highlight
  appeared, the outline blended back to white, and every body piece was gone 0.9 s later. Not seen by an agent in
  game: the look at the camera's distance, the orbit's turn direction against the yo-yos' spin.
- Uploads: `orbit` decal 112170472824305 (image 140733291521871), model 73838323228745; only `Body` was moved into
  the place.
- **The user's review (2026-11-12): the colossal hung outside its circle and the string pointed at nothing.** The
  cause was section 22's "per-frame writes only on change" pass: the handle's offset from the body
  (`HandleFromBody`, the weld's `C1 * C0:Inverse()`) was cached once at creation, at the model's own scale, but
  `Model:ScaleTo` stretches the weld with the model, so at the colossal's 10 the body was drawn about 9 offsets (~27
  studs) from its point, while the string, the vortex and the damage stayed on the point. Fixed by scaling the cached
  offset's translation by the colossal's Scale each frame (`fromBody.Rotation + fromBody.Position * Scale`). Lessons:
  - **A cached joint offset is only good at the scale it was read.** Anything that rescales a model (ScaleTo, a
    Size upgrade) stretches every weld and Motor6D in it: cache the offset per scale unit (the throw rig's
    `BodyOffset` already divides by `GetScale()`), or re-read it after a rescale.
  - **An optimization pass needs the same in-game check as the feature it touches.** The colossal was measured on
    screen before the cache and never after; a probe of the body part against the server's point would have caught
    it.

### Counterweight under Around the World: the orbits swell (2026-11-16, built, unseen, unplayed)

Counterweight cast during Around the World used to do nothing until the orbit ended: its recall cut lines along the
facing (not where the orbits were), and the heavy throw it left waited for the next throw, after the orbit. Now it is
the same ability inside the other one (`YoYoShared.COUNTERWEIGHT_SWELL_SECONDS`, `GetSwellWindow`, `GetSwellRadiusMult`):

- **The heavy throw becomes a heavy lap.** Over one lap every orbit swings out to twice its ring and back, hitting at twice
  the orbit's damage, once per enemy per yo-yo (its own dedup, like a lap's). The heavy throw is twice a throw's size and
  damage; the swell is twice a lap's. No recall hit: the yo-yos never come home, so nothing stands in for it. That keeps
  the pair no stronger than the two abilities on their own.
- **The radius is one parabola**, `1 + (2 - 1) x 4p(1 - p)`: exactly the throw's ease out followed by its ease in home,
  so the swell moves the way a throw does. Server and client both read it from YoYoShared.
- **It fits the orbit.** It waits for the deploy and is cut short to end with the orbit; once the yo-yos are on their way
  home it is a plain Counterweight again (the server's `swellOrbit` and `YoYoFx.Swell` both return false).
- **Art, all from the kit**: the yo-yos grow to the heavy scale and back; each sweep disc is resized only while it swells
  (written only on a change) and turns gold until it is home; Counterweight's clack, ring and gust plus gold streaks
  as it leaves; at the peak, the heavy slam's sound, a snap and a slam on every yo-yo, and a gold ring at the widest reach.
- **Not seen or played**: whether the gold sweep reads over the orbit's green, and whether one lap is long enough.

### Tether as a pluck (2026-11-16, built, unseen, unplayed)

The old Tether (5 s of pink razor strings) only moved the corridor's start from the slot to the wielder and widened it
2.2x: the basic throw already hits the whole string out and back, so the ability promised what the weapon does. It is now
one pluck (YoYoShared "Tether", YoYoServer `abilityTether`, YoYoFx `Pluck`), 10 s cooldown, Ability Damage, Stun:

- **The beats**: the cast yanks every yo-yo from where it is drawn to its apex in 0.08 s (a throw whose flight out is
  the snap: `OutFrom` is where it leaves from, the hold is the wave and the ring), the apex ting plays as the strings go
  taut, then the wave runs down each string at 250 studs a second (0.15 s at base Size) and lands: everything on the
  strings is hit once (one dedup for the cast) and Stunned, then the yo-yos come home on a throw's return.
- **Drawn**: four knots (the `Pop` sprite) step down each string with the wave, a line grows out under each string on
  the floor in four steps (the recall slash's art, `startSlash` with `Grow`), and where it lands a burst (`Snap` at 9
  studs), sparks and a slam under each yo-yo, while the string swells 2.5x and shakes at 12 Hz, both stepping back down
  (`pluckOf`). The line holds while the strings ring, then fades narrower in three steps. A small flare off the chest
  (`BODY.Pluck`), no flash and no light: it comes back every 10 s.
- **Combos**: under Around the World the yo-yos keep orbiting and the whole disc rings (the server hits a growing disc
  out to the outer ring): a ring flashes out at each orbit's radius as the wave passes it and every orbiting string goes
  razor and shakes. With the colossal out its string is plucked too, and the wave bursts round it at its damage radius.
  Those two earn the impact frame; the plain pluck does not.
- **The camera**: a small yank on the cast, the bigger jolt when the wave lands (`TPluck.OnPlucked`, on game time).
- **No new art**: knots, line, burst and rings reuse the kit's sprites. If the line reads as Counterweight's recall, a
  pluck sprite of its own is the next thing to draw (and bench against the slash, section 1).
- **The wide string is the pluck's alone**: `GetHalfWidth(.., true)` is passed only by Tether. Throws, Counterweight and
  Around the World no longer read `IsAbilityTwoActive` (a leftover of the buff: inside the pluck's ~1.4 s it would have
  widened them). The flag now only holds the ability active while the plucked yo-yos come home.
- **Bench**: `yoyobench Tether` (every 4 s), `TetherRing` and `TetherColossal` (a pluck 2 s into the buff).
- Sounds: the landing plays the heavy throw's thud until round 2 (`Assets/Sounds/Review/YoYo/round2`) is picked.

## 23. Last Wave: the Greatshield (built 2026-11-11, looks picked the same day; the Jaws unseen by an agent)

`src/Survivors/Client/Weapons/GreatshieldFx.luau` draws every piece; `GreatshieldMotion.luau` is the bite's motion
(Animations.md 15); GreatshieldClient is glue. Particle templates in `ReplicatedStorage.Effects.GreatshieldFx`
(`Burst`, `Ride`, `Ground`, `HexSkin`, `CrackSkin`); the kit is `Assets/effects/greatshield/` (its README). Before it
the chomp drew nothing, Rally was `VisualEffects.SpawnGroundCircle`, the Charge's slams and Bastion's cast were
`ShowExplosionEffect` (a smooth sphere) and the dome a ForceField ball tweened bigger as it went.

- **Picked** from three looks a piece (the losers' sprites and templates are deleted): **Rally** Aegis (a wall of
  hexagons locks in ring by ring, a heal cross off every ally), **Charge** Comet (the corridor scorched behind at the
  hit's width, embers, the Nova slam) with a rounded head added, **Bastion** Hex (honeycomb skin, Hexwave cast) with
  runes written into the floor under it. **Chomp** is still a choice of two on `greatshieldbench Chomp`
  (`greatshieldstyle Chomp <look>`): **Jaws**, the user's idea (a maw flying in front of the shield, turning with it) over
  the Fangs marks, or **Fangs** alone on the floor. Once picked, delete `Styles` / `StyleNames` and `greatshieldstyle`.
- **The Jaws fly in front of the shield, in its frame** (the user, after the first version lay on the floor: "in front
  of the shield flying with the same rotation as the shield, like the Q of Warwick"). GreatshieldClient calls
  `GreatshieldFx.Jaws` every frame with the motion it just sampled and the shield's frame worked out from the joint it
  just wrote (`Part0 * C0 * Transform`; reading the Handle's CFrame is a frame behind at the lunge), so the maw rolls,
  leans, bobs and lunges with the shield and its jaws open by the shield's `Open`. Eight thin parts: an upper and a
  lower jaw plate hinged `JawLeadStuds` past the shield (clear of its 0.86-stud depth and its own jaw halves), each with
  three curtains of tiled fangs pointing in at the other jaw (the upper ones shifted half a tooth so shut jaws
  interlock). As wide as the bite; its length is set at the contact pose so the tips land on the bite's far edge then.
  The lower jaw drops only as far as the floor lets its rolled corner, and the upper one opens wider to keep the gape.
  In: three steps as the jaw opens, the teeth growing. Out: after the chew, four steps over the pry and settle, teeth
  shrinking and the jaw letting go a little. A probe over 980 bench frames: every corner 1.05+ studs ahead of the
  shield's centre and above the floor.
- **The Jaws hinge at the shield's mouth, not its Handle** (the user: the maw sat "a little bit up from the actual two
  parts of the greatshield that opens and closes"). The Handle is the Up bone's pivot, near the top of the panel; the
  halves meet 1.41 studs under it (`GreatshieldFx.MouthOf`, scaled with the Bite's swell). Measured from the mesh's
  skin weights in a playtest: `AssetService:CreateEditableMeshAsync(Content.fromUri(meshId))`, each vertex's heaviest
  bone (`GetVertexBones` / `GetVertexBoneWeights`), positions times `Size / GetSize()` round `GetCenter()`. The Up
  half's lowest vertex and the Down half's highest overlap (the interlocking teeth); the mouth is their middle. Any
  rig whose effect must sit on a skinned seam is measured this way, not guessed from bone pivots.
- **Every Charge slam ends in the Aura Shockwave's shell** (the user: "a shockwave with the sphere part, just like the
  aura first ability but adapted to the greatshield"): the wall slam and the end burst alike, since both finish the
  run. The Aura's `ShellMesh` and band `ShellSkin`, tinted the Charge's blue, swell out of the floor to the slam's
  radius in hard steps, easing out (a slam lands at once, where the Aura's sweep is even), then fade in steps; a
  Blast flash at its heart, the Nova wave on the floor under it, shards thrown and dust after 0.05 s. The comet's head
  is still flung on ahead.
- **Sprites on parts go on the Front face**, as SurfaceGuis (`faceUp`): a part whose Front face looks up and whose +Y
  runs along the piece puts the sprite's top row at the far end, with no guess about how a Top face orients a
  texture. A strip's frame is `ImageRectOffset` in the image's pixels, not an `OffsetStudsU` whose sign was never seen.
  `LightInfluence 0` and `Brightness` make them glow like the particles (a Texture is lit by the scene). Used by the
  Jaws, the Fangs footprint, the Comet's head and the runes; the skid corridor stays a seamless Texture.
- **No ending in one frame** (memory: endings never snap). The Fangs footprint holds each frame its own time
  (`FootFrameSeconds`): the jaws close in 0.17 s, the marks hold 0.3 s, then break up over 0.4 s while fading
  (`FootFade`). The Comet's head steps in and out a third at a time; at a slam it is flung ahead to 0.8 of the slam's
  radius, widening and fading (`fadeAway`). The runes burst outward with a broken dome, shrink in with a cleared one.
- **Every piece is drawn at the server's numbers**: the chomp's rectangle (`Size x 0.75` long, `x 0.5` wide, pulled
  back `BITE_BACK_OFFSET_STUDS`; doubled for the Bite), Rally to `RALLY_RADIUS_PER_SIZE`, the corridor and the head at
  `CHARGE_HALF_WIDTH`, the wall slam at `CHARGE_SHOCKWAVE_RADIUS_PER_SIZE` and the end burst at
  `CHARGE_END_RADIUS_PER_SIZE` (the `GreatshieldImpact` event says which, a boolean), the cast slam at
  `ULT_SHOCKWAVE_RADIUS_PER_SIZE`, the dome and its rune ring at `ULT_DOME_RADIUS`, its break at
  `ULT_DOME_END_RADIUS_MULT` of it.
- **The dome moves like a sprite**: 12 steps a second, raised in four overshooting steps (the runes with it, the star
  a beat later, ring and star turning opposite ways on those steps), every health drop flashing dome and runes for two
  steps with sparks off the wall, a crack skin showing more at two thirds and one third (shards thrown as it crosses),
  a flicker under a quarter, and on its end a swell in three steps, then shards from 18 points round the wall and the
  break sheet out to the end burst's reach. Cleared (not broken) it shrinks away in four.
- **Budget**: rings of 32 pooled emitters a template (64 for shards, 48 for sparks, plus and streaks), held at ~660
  attachments with every bench cell running. Footprints and strips are pooled; one maw a shield (8 parts, 15
  SurfaceGuis) is kept and only re-parented, its colour, fade and glow written only when they change. One dome is one
  MeshPart, 10 Textures and two rune parts, written only on its steps. A charge writes its rates in tenths of its
  speed.

### Review round (2026-11-12): the Charge's forcefield, the Bite's snap, nothing in the floor (unjudged)

The user's review of the whole kit: the Charge's light and front effect flicker, a forcefield in front of the runner
"more visible on the front and going transparent on the edges, not being a full circle" (two dome references), the
bite "can be improved" (four anime bite references: fangs closing on a long four-point flare, sparks flying out, a
ring), and the shield and the Jaws sinking into the floor (more with Size).

- **A speed read from one frame's movement flickers.** The Charge took its speed from how far the root moved since the
  last frame. Above 60 fps some frames see no physics step, so the speed read 0 there and the light, the rates and the
  head blinked off and on. The run now eases the measured velocity over 0.12 s (`SpeedSmoothSeconds`), which also
  works for the bench's anchored runners where `AssemblyLinearVelocity` is zero. Anything that drives a look from a
  body's speed eases it first.
- **The forcefield** (`aegisfront`, 64 x 32, two frames): the shield unrolled round its arc, a hot rim on the dome's
  crown over a glow band, a honeycomb under it fading out through the dither toward the floor and both ends, a lit band
  of cells moving along it between the frames. In game it is 8 upright SurfaceGui strips on a 150 degree arc
  (`FieldStrips`, `FieldArcRad`) of 0.85 times the charge's half width, each showing its slice by `ImageRectOffset`, the
  middle strips the most solid (0.1) and the ends see-through (0.5). Its height keeps the texels square round the arc.
  The inside face (the camera's side) shows the slices left to right; the outside face shows the mirrored slice, so
  someone watching from the front sees it whole too. It comes and goes with the head (thirds).
- **Rams are found on each client, not sent.** Every 0.05 s a charge looks through the client's own enemy positions
  (`EnemyWorld` `Components.CFrame`, the AOI's enemies) for any inside the field's arc; each one counts once per the
  server's `CHARGE_REHIT_INTERVAL`, lights its strip and the two beside it, throws sparks off where it hit, and plays
  the dome's own hit sound (one shield voice for both), at most every 0.12 s. A purely visual question about where
  things are needs no network event when the client already holds the positions.
- **The steps are on the run loop's feet.** The Running loop plays at the charge speed times `RunCyclesPerStud`
  (now owned by GreatshieldFx, the client reads it), so its phase is the distance run times that; a foot plants at
  phases 0.07 and 0.57 (read off the animation in a playtest, Animations.md 15), so a step sound and a puff of dirt land
  on each plant at any speed. Probed: a step every 0.52 s at 40 studs a second, the first at 0.08 s.
- **The Bite's snap** (`snapflare`, 64, 4x4): where the Jaws' fangs meet, a long four-point flare (the horizontal
  rays to the frame's edge, the vertical ones shorter) holding two frames at full length round a hot core, then drawing
  in; ten sparks flying out and a ring breaking up behind them. A ring of speed lines is thrown round the bite in the
  plane across it, and the fangs flash white as they meet (`JawFlashSeconds`). The Fangs look keeps the clack.
- **Nothing in the floor, every tilt kept.** The shield's bob, its lean into turns (up to 22 degrees) and the bite's
  45 degree roll all turn it about its middle, which drops a corner; GreatshieldClient lifts the posed shield by what its
  lowest corner (its model's box in the Handle's frame, plus the lower jaw hanging open) would sink under the floor
  (Animations.md 15). The Jaws' teeth grow with the bite's width, which spreads their hinges apart, so the whole maw
  rises by what its lower hinge would sink. The user: "if you cannot fix it without making the shield be straight then
  leave as it is": a lift by the sink is the fix that keeps the tilt.
- Uploads: decals 74509388930838 (`snapflare`, image 113461151281700) and 133947442455653 (`aegisfront`, image
  101147372814946); Model 82894115388057, of which only `Burst.SnapFlare` was moved into the place. **The place is
  unsaved.**
- Probe (a playtest, the live character driven at 40 studs a second): no errors, every new cue loaded, 8 strips up,
  steps on the beat, the light changing only as the speed ramped (15 changes over 2.6 s, where a flicker is hundreds),
  Bastion's grab played, both bites drew. **Not seen in game**: the rams (no enemy was near; a second probe could not
  start, Studio stopped answering) and the shield's lift on a real Greatshield.

## 24. Last Wave: the Mortar Hat (built 2026-11-11; sounds picked; looks picked 2026-11-12: Fuse, Dome)

`src/Survivors/Client/Weapons/MortarHatFx.luau` is the shells AND the effects: every shell's flight (the pooled Ball
on its bone), what it sheds, its landing reticle, its blast, Detonator's stuck shells and their chain, the casts round
the hat and Mortar Strike's last shell. MortarHatClient only turns the server's events and ability edges into those
calls and drives the hat's motion (Animations.md 15); `mortarbench [piece]` (`DebugMortarHatController`) makes the same
calls on copies of the avatar. Templates in `ReplicatedStorage.Effects.MortarHatFx` (`Burst`, `Ride`, `Beam`); the kit
is `Assets/effects/mortarhat/` (its README). Before it, every landing was `VisualEffects.ShowExplosionEffect` (a
smooth sphere), the launch and every ability drew nothing, and the shell was a bare Ball.

- **THE LAST SHELL NEVER APPEARED** (the user: "the actual last big bomb never appears, probably because everything is
  already dead"). Right: `fireMortarStrikeFinal` returned when no enemy was inside 250 studs, before its own fallback,
  so after eight seconds of rain had cleared the field nothing dropped. It now always drops: on the densest cluster, or
  `MORTAR_STRIKE_FINAL_FALLBACK_AHEAD` (18) studs in front of the wielder, on screen. Checked in a playtest: the ult
  fired, every enemy cleared mid-rain, the server still sent the final shell (radius 75 at base Size).
  - **The client is told which shell is the last one**: `ShellSpawn` carries a second boolean, `isFinal` (blink
    regenerated; the diff was that event only). Before, the client could not tell it from the rain.
  - **It falls for 1.6 s** (`MORTAR_STRIKE_FINAL_FALL_TIME`, the rain's 1.2) so its arrows read before
    it lands. Damage and radius are unchanged.
  - **It is drawn from 90 studs, not 200**, falling `inQuad` (a weight), landing when the server's does: the server's
    200-stud straight fall is above the follow camera for nearly all of it. 3.2x a shell's size.
- **Every shell, one language**:
  - *Launch*: a muzzle sprite at the hat's top (a star, a flame tongue, a flat smoke ring), a star led out the way it
    goes, sparks and a puff. The mouth is the hat part's top (`Part.CFrame * (0, Size.Y / 2, 0)`): the model has no
    Muzzle attachment.
  - *Flight*: a smoke trail and fuse sparks off the shell's Root bone (EmissionDirection Back: the bone looks down the
    flight), speed lines for shells out of the sky.
  - *Landing reticle* on the floor at the server's radius for the whole flight: a dashed ring turning, a crosshair and
    a fill growing to the edge, burning hot on its last two frames, so the fill reaching the edge IS the landing. Its
    Lifetime is set per emit to the flight (`burst(..., lifetime)`); a shell that bursts early on a flyer clears it.
  - *Blast*: the shockwave sheet at the radius (lands on its edge at frame 4: the server hits on landing), a standing
    fireball (grows with radius^0.75), rocks, sparks, smoke, dust, and a scorch that breaks up over 2.6 s.
- **Tints are the moment**: orange the cannon, gold Salvo, crimson Heavy Shell (plus a second cloud, shards and stun
  stars hanging over the blast), lime Detonator's chain, violet Mortar Strike. Heavy is snapshotted at fire, as the
  server's payload is.
- **Detonator**: a stuck shell lies on its spot with a blinking armed light (one `LockedToPart` looping particle on its
  bone, cleared when it goes), a dust puff and the stick sound. The chain goes off oldest first at the server's 0.02 s
  interval, a lime jagged bolt (the Revolver's) running from each shell to the next. Under Detonator the server sticks
  every shell, the last one too, so the client does the same and the final goes off with the chain.
- **Casts round the hat** (`MortarHatFx.Cast`): Salvo a big muzzle blast and a ring at the feet; Heavy Shell shards,
  sparks and a crimson ring; Detonator's arm motes and cracks, its detonation streaks; Mortar Strike a violet flare
  burst and cracks, and every sky shell sends a small flare up out of the hat.
- **The last shell's landing** (`finalImpact`): falling arrows over its landing from the moment it is fired (below);
  on landing a big flash and a PointLight stepped down 12 times a second, the blast and cracks at the radius, the
  Aura's low-poly dome swelling to the diameter in hard steps and fading, a mushroom cloud 1.6 radii tall, a second
  shockwave 1.35 radii out 0.12 s later, nine blasts rippling out inside it on the golden angle over 0.55 s, then
  embers and motes. Camera: one big jolt (Kick -14, Shake 7, 0.9 s, felt 220 studs out). Sound: MortarFinal, baked to
  hit in its first milliseconds, and the ripple heard as a run of pops (Sounds.md "Mortar Hat").
- **Budget**: rings of 32 pooled emitters a template (96 for Fireball: Rim spends nine a blast), a burst skipped when
  its next slot is busy; ride emitters cloned once per pooled Ball and only re-rated; domes and shadows pooled; blasts
  past 220 studs from the camera's focus draw nothing (sounds and jolts still play). Measured in a playtest with every
  ability and the bench running: Terrain attachments grew as templates were first used and held (384, then 544 with
  the bench; 725 with the round 2 bench of eight stands). One Heartbeat while anything runs.
- **Testing it in a solo playtest**: the client pauses on every level-up (CLAUDE.md), and a server-side skip does not
  unpause it, so neither the shells (game time) nor the hat's motion (WeaponsController skips paused frames) move. A
  probe calling `TimeCore.ResetAllPauses()` on the client each PreAnimation un-sticks it.
- **Round 2 (2026-11-11), the user's notes**: the beacon's arrows "still at the side, not down", "they appear
  instantly, it should appear and disappear smoothly"; the reticle "can be in the middle of the air ... a lot of pixel
  art effects in the middle of the air"; "the explosion looks 2d on the floor but it's 3d, maybe adding the shockwave
  just like it was before but in the new style"; "the telegraph is not really good for this weapon because anything
  can happen in between and maybe it goes into a bee and explodes there ... maybe the expectancy of when it is going
  to land or explode is better"; "make some variances".
  - **Don't point a Beam's texture without a look.** The beacon was a wrapped Beam tile with chevrons along +U, then
    a square tile; both came out sideways on screen, and Studio was minimized, so no screenshot could settle the
    axes. The column is now particles (`Mark.Arrow`): a sprite facing the camera draws upright, so a chevron drawn
    pointing down the image points at the floor from any camera. The emitter sits ArrowStuds over the landing,
    throws arrows down (EmissionDirection Bottom) at the speed that lands each on the floor as its lifetime ends, and
    their Transparency fades in at the top and out at the floor. Stopping it at the landing leaves the arrows in the
    air to drain, then the attachment goes (measured in a playtest: emitting down from 70 studs, off at the landing,
    gone after the drain).
  - **No two burns alike (2026-11-12).** "Make variances for the black png that is leaved on the floor when it
    explodes": four burn sheets with different art (`scorch` blotches and streaks, `scorch_rays` a starburst whose
    rays burn back, `scorch_ring` a crater whose rim crumbles last, `scorch_splat` a lopsided splash thrown one way,
    drying from its droplets in). Every blast picks one, turns it a quarter turn (90-degree steps keep the texels on
    the grid; the Rotation is written on the slot before the emit, since a particle keeps the one it is born with)
    and sizes it within 15%. Measured in a playtest: 12 shells drew all four at three different turns.
  - **Nothing flat in mid-air.** `groundAt` now says whether it found a floor; the reticle, the blast sheet, the
    scorch and the dust are drawn only on one. A shell bursting on a flyer is a standing burst (and a Dome).
  - **Picked (2026-11-12)**: "I like Fuse but also add a shadow on the floor under it" and Dome. Every flying shell
    now blinks faster and bigger as it nears the end (`Ride.Tick`, every Remaining x 0.28 s, its fuse sparks
    thickening 2.5x), so a shell that bursts on a bee leaves nothing waiting on the floor. Every blast drew the Aura's pixel shell swelling to the damage radius (at most 24 standing);
    taken off every shell but the last one on cost, 2026-11-15 (section 5). Lost: the Reticle (a mark waiting on the floor is wrong when
    anything can burst the shell first), the Shadow alone (no beat to say WHEN), Rim (eight puffs round the edge read
    as a ring of separate blasts) and Flat (the 2D sheet the user called flat in the first place). Their code, the
    `target` sprite, the bench's Looks stands and `mortarstyle` are gone; the per-emit Lifetime `burst` carried only
    for the reticle went with them.
  - **The shadow came off after a look (2026-11-12)**: built under every shell on the user's pick, then "remove the
    shadow" on the review. Its code, the `shadow` sprite and `Mark.Shadow` are deleted. The blink alone is the
    telegraph; the only thing drawn ahead of a landing is the last shell's arrows. Lesson: a mark on the floor under a
    shell reads as a second thing to watch; the blink on the shell says the same and goes wherever the shell goes.

### The Mortar Hat on the body (2026-11-12, unjudged)

- **The last shell is the kit's hardest blow**: `BodyFx.ImpactFrame` on the wielder's screen as it lands (`TLaunch.Root`
  carries the wielder's root to the shell). The bench passes your own root, so its last shell flashes your screen too.
- **The mushroom's contrast layer** (`Burst.MushroomUmbra`): the same cloud sheet, unlit (LightEmission 0,
  Brightness 1) in a deep violet (40, 16, 72), 1.08x the size and ZOffset 0.9 against the cloud's 1, so the glowing
  violet cloud keeps a dark rim on bright grass.
- **Heavy Shell and Detonator flare at the hat**, not only ring the feet: a Flash 1.3 to 1.5x and the muzzle's star at
  the hat's mouth (`HAT_FLARE`). A sprite, not a Highlight: they come round every 18 to 20 s, the same class as
  Momentum, whose body flash the user rejected.
- **The buff's colour on the body**: Heavy Shell's crimson and an armed Detonator's lime lie on the wielder's outline
  for as long as they last (`PlayerOutline` layers `HeavyShell`, `Detonator`, taken off on the stop edge and in
  `MortarHatClient.Destroy`). The lime is the first to cut if it reads badly on the grass.
- **Bench bodies are one util now**: `src/Survivors/Client/Utils/benchStandIn.luau` copies the local avatar (weapons
  cleared, scripts and sounds stripped, root anchored, no name tag, its Highlight registered with PlayerOutline). The
  Aura, Mortar Hat and Yo-Yo benches use it; the Shovel bench's `newRunner` still has its own copy (it keeps the Weapons
  folder), so fold it in when that file is next touched.
- **Probed in a playtest** (game time, pauses reset each frame, every bench piece up): no errors; the last shell's
  `MushroomUmbra` drawn; the Heavy Shell stand's outline went crimson (1, 0.26, 0.20) and the Detonator stand's lime (0.59, 1,
  0.27), both blending back to white after.
- **Not seen by an agent** (Studio was minimized, no screenshot): the arrows on screen, any of the new looks, the
  mushroom's size against the camera, and the final's 90-stud drop height.

## 25. Seeing an effect offline (ror, ree, rur) and what the reference pack taught (2026-11-12)

### The tools (installed 2026-11-12, upgraded 2026-11-20)

Three offline Roblox tools from Anime-Vanguards (GPL-3.0, Linux x86_64 releases ror 0.6.0, ree 0.7.0, rur-native
0.8.0, checksums verified): `ror` (renders models and effects to PNGs and MP4 on the GPU), `ree` (runs Luau against an
emulated engine) and `rur-native` (renders Roblox UI). Binaries are in `~/.local/bin`; their source and docs are in
`~/.local/share/roblox-tools/<repo>`, checked out at the installed release tag (read `docs/` there before guessing a
flag; `main` documents flags the binaries do not have yet). **This is the first way an agent can SEE an effect**:
before them, section 2 was all there was. They read files; they never run Studio or touch the place.

- **Upgrading**: download the release zip, check its sha256 against the release page, replace the binary, then
  `git checkout <tag>` the clone so the docs match. Flags change between releases (rur's output folder is `--dir`).
  An unknown flag is not always an error: ree 0.7.0 accepts `--rojo` and mounts nothing (it is on `main` only), so a
  harness that fails with "GlobalShared is not a valid member" means the mount did not happen. Use `--roots` or
  `--mount` with ree until `--rojo` ships.
- **Built-in content**: there is no Roblox install on Linux for them to find, so point them at Vinegar's Studio:
  `export ROR_ROBLOX_CONTENT=~/.var/app/org.vinegarhq.Vinegar/data/vinegar/versions/<version>/content` (the
  `RUR_ROBLOX_CONTENT` variable for rur). Without it there is no sky, studs or default particle texture.
- **Our images are group-owned**: ror downloads `rbxassetid://` content anonymously and gets `HTTP 403, not
  authorized` for every image this game uploaded. Do not hand it a cookie: write the preview file with each id
  swapped for its local PNG path (an absolute path is valid content to ror). Every kit's `images.json` maps
  `<name>_px` to its id, and the PNG sits beside it. ror 0.6.0 and rur 0.8.0 can instead download them with
  `ROBLOX_ASSET_DELIVERY_API_KEY`, an Open Cloud key with the `legacy-asset:manage` scope. That key has not been made
  for this project yet.
- **Previewing a template before it is uploaded**: build a small `.rbxmx` around the kit generator's own emitter
  XML (import `make_<weapon>_effects_rbxmx.py` by path and reuse its `emitter(...)` strings), add a stand-in body of
  blocks, then
  `ror video scene.rbxmx --playback scene.json --duration 2 --camera '{"mode":"lookAt","eye":[14,12,18],"target":[0,3,0],"fov":50}' --out <dir>`.
  Read `<dir>/sheet.png` (12 moments with particle counts); cut a closer strip from `video.mp4` with ffmpeg.
  - A playback must switch emitters on (`{"at": 0, "target": "BuffBox", "enabled": true}`). Without that the
    summary warns "no frame drew a particle".
  - `motion` moves a part and everything under it, so a runner (and the trail it leaves) is one key pair.
  - `ror` draws Highlights, PointLights on the floor, bloom and ColorCorrection, so a body flash or an impact frame
    can be previewed too. Terrain is not drawn.
  - Negative CLI numbers need `=`: `--pitch=-15`, not `--pitch -15`.
  - Prefer `--camera` lookAt over `--yaw/--pitch`: the auto framing fits the whole floor part, and a negative pitch
    put the camera under it.
  - The summary's `lint` (linear fades, frozen clouds, duplicate textures) and `frameStats` (near-white pixels
    per frame) are a free second opinion on blown-out effects.
- **Reading a place or model's numbers**: Lune 0.10.4 fails on recent files ("Property Attachment.Tags should be
  SharedString"). Two ways round it: `ree run --harness dump.luau --seconds 0.1 --offline --mount
  "ReplicatedStorage/Fx=<file>.rbxm"` mounts a `.rbxm` (not a `.rbxl`) for a harness to walk; for a `.rbxl`, copy it
  without its `Tags` PROP chunks (they are LZ4 or ZSTD blocks: decode, drop, write uncompressed) and Lune reads the
  copy. The scripts are in `tools/vfx/`: `dump_harness.luau` (ree), `striptags.luau` + `dump.luau` (Lune),
  `ror_scene.py` (what every preview scene shares: a kit's templates by name, the stand-in avatar, parts, lights,
  Highlights, and the writer that swaps group image ids for local PNGs), one short `preview_<weapon>.py` a kit
  (greatshield, boots, shovel, revolver) that only lays out its scenes, `compile.luau` (the 200-local
  check). `planvfx.md` holds the next VFX passes.

### A clip to show, and where ree and ror are not the engine (2026-11-25, the T-Rex's death and shield)

**The one that cost a playtest (2026-11-27): ree and ror spawn an emitter's particles the moment `Emit` is called,
the engine once a frame where the attachment then is.** One emitter moved and fired at four feet draws four bursts
in every preview and one in the game. Section 44 has the rule and the module that keeps it.

Asked for "a video of X with its effects and sounds", the user wants one clip: **no label, no title card, every sound
the game plays on it**, the moment and nothing round it. Where a player is part of the moment, film from where the
player stands and leave the body out (a stand-in avatar was asked to go): shots come in from off screen, and enemies
that chase the player come toward the camera.

- **One command each for the T-Rex**: `sh Assets/effects/trex/preview.sh <move>` writes `preview/<move>/sound.mp4`;
  `sh Assets/effects/trex/preview_shield.sh` writes `preview/shield/shield.mp4`. The kit's README has the files.
- **The pattern, for any kit**: the scene runs the game's own modules with `GlobalShared/Core` mounted on
  `Assets/effects/trex/preview_stubs` (its SoundsCore logs `SND <flat|3d>|<group>|<name>|<x,y,z>|<scale>` for every
  sound asked for, so hits, kills, casings and debris landings come out without listing them); `fix_playback.py` holds
  the pooled parts' jumps; ror films the corrected recording again; `mix_sounds.py` lays the sounds from the in-game
  bank. A preview that needs several kits mounts one `Effects` built by `merge_effects.py`.
- **Film again without running again**: `ror video <out>/record/scene.rbxm --playback <playback.json> --camera ...
  --start ... --duration ...` takes seconds; trying cameras or a close look at one moment is a still from that
  (`ror render ... --time 3.7`). A scene's `print`s are in `record/events.json` with their times: a script's debug
  output, no Studio needed.
- **Levels come from `tools/sounds/Sounds.txt`**, the bank as the game has it after the fight mix, never from a
  review's `shipped.json` (1-2 dB under on the T-Rex's one-offs).
- **ror: a pooled part flashes in the sky for a frame.** A motorParts piece waits 100,000 studs up; the recording keys
  it once a frame with times rounded to 5 decimals, and the video blends between keys, so a frame a few microseconds
  short of its key draws it ~20 studs over its place (a whole crater ring hung over the T-Rex). `fix_playback.py`
  moves each such jump to the middle of its frame. In the engine nothing blends: not a game bug.
- **ree: `GetExtentsSize` on a skinned enemy rig swaps Y and Z** (the Revenant: 5.79, 1.74, 7.39). EnemiesController's
  lift (half the height) came out at 0.87, every guard stood 2.8 studs in the floor, and the ragdoll shot the
  half-buried body 40 studs up. Read the rig's MeshPart `Size` in a preview.
- **ree: the Animator writes every pose a clip has, every frame**, zero-Weight containers included (the R6 clips'
  `Root`), which the engine leaves alone. A `PreRender` write of `Root.Transform` still draws, but a read anywhere else
  (a kill handler starting a ragdoll) gets the clip's pose, near the origin: keep the placement in a variable.
  `RunService.PreAnimation` does fire in ree 0.7.0 (30 times in 30 frames, checked 2026-11-26), though an earlier note
  here said it never did.
- **ror draws a Brick SpecialMesh's `Scale` in the wrong axes once its part is pitched** (yaw alone is right): judge
  a stretched mesh piece (sparks, streaks, `motorParts`) in the engine, not in ror.
  `performance/optimization-2026-11-26/ror-mesh-axes.png` has the comparison.
- **A `ror render` still runs the scene live; `ror video` plays its recording back.** Judge motion and placement on the
  video: a still once looked right while the video did not.
- **A still of a script draws no particles at its default `--time 0`** (2026-12-03, the guitar's fire mock-ups: 0
  particles and no error), and a kit's templates are authored `Enabled = false` (they are thrown): an emitter copied to
  run on its Rate needs `Enabled = true`, and the still `--time 1`, where ror draws an enabled emitter's steady state.
- **A number out of a ror film** (2026-12-03, the Whip's arm against the body): ror keeps no `print`, only script
  errors, in the log's `"script": {"errors": [...]}`. A probe gathers its readings into one string and raises it on a
  thread of its own once (`task.spawn(error, "MEASURE ...")`), so the scene runs on, then
  `grep -o 'MEASURE[^"]*' <out>.log`. Raise it before the film ends (`--start` and `--speed` move the scene's clock):
  one set to report at 2.4 s in a film that stopped at 2.15 said nothing. `preview_whip.luau`'s `Context.Measure`
  (how deep the arm is in the head and the torso, how fast it spins about its own length) is the example.
- **An enemy rig in ror**: its model id is in `Assets/models/Enemies/fbx/asset_ids.json`, its mesh id is its
  MeshPart's `MeshContent`, its clips are `Assets/animations/MonsterR6/` plus the ZombieR6 Idle; fetch with Tripwire's
  `download_asset`, strip the Tags (`../Ballarc/tools/vfx/striptags.luau`), point the mesh and texture at local files
  (the T-Rex README, "The rig in ror"). It is placed as EnemiesController places it: `Root.Transform = cf * lift`.
- **A ScreenGui in a ror film** (damage numbers, 2026-11-25): ror draws GUIs through rur only with `ROR_RUR` set to
  the roblox-ui-renderer checkout and `--no-service` (the warm service started without it and skips every GUI with a
  warning in summary.json). ree's viewport is 1920x1080 whatever ror films, and `WorldToViewportPoint` projects into
  it, so film at 1920x1080. rur lays pixel offsets out on its own canvas (about 1470 wide: a label placed by offset
  landed 30% off its point), so place by share of the screen, `UDim2.fromScale(x / 1920, y / 1080)`, which lands
  exactly, and scale a label by 1 / 1.307 to stand as big as at 1080p.
- **ree fires PreSimulation after the Animator**, as the engine does: a pose written there over a playing clip draws.
- **ror's `--camera` only renders: the script's `Workspace.CurrentCamera` is ree's default one** (2026-11-30). Code
  that reads the camera while the scene runs (a size from the distance to the eye, a cull behind it) sees that one
  and is wrong in the film with no warning: a first-person flash sized by its distance came out ten times too big.
  Set the camera in the script to where `--camera` puts it.
- **An emitter out of view stops ageing what it emitted** (2026-12-05, the shop's Minotaur show), in Roblox and in
  ror, which masks each emitter's clock by its view: a pooled copy moved off-screen to lay its next burst leaves its
  last particles hanging where they were, for good. The Frenzy landing's glowing prints hung by the lens through a
  film's whole closing loop. A scene's ending clears what the fight left (`ParticleEmitter:Clear()` once nothing of the
  fight is in view); `playback.json` lists each emitter's bursts and TimeScale changes, the way to find which.
- **ror does not draw a ViewportFrame from a ree recording** (2026-12-05): the recording keeps neither the frame's
  Camera nor its `CurrentCamera`, and with both put back by lune (and `CameraCFrame`) ror still drew nothing, where a
  plain Frame in the same ScreenGui drew. A ViewportFrame's look (its flat `Ambient` and one `LightColor`, no sky, no
  shadows, no tone mapping) is judged in a playtest, not filmed.

### What 27 open-source anime VFX packs do (4,778 emitters measured)

**Studied again, whole and with the videos watched, on 2026-12-05: section 68.** What follows is the first, numbers-only
read, kept for what was built from it.

The pack the user sent (`~/Downloads/VFX`: Marcid's, Jaxelos', KILOFUNCTIONS-style kits) is smooth anime VFX, not
pixel art, so the textures do not carry over. The craft does:

- **The weight is ON the body, at body height, not on the floor.** Every move wraps its caster: flames and
  sparks off a box round the body, spirals and trails round the torso, a light at the chest that lights the floor
  round the feet. The floor gets a scorch or a ring as a secondary layer. This is the user's critique of this game
  (2026-11-12: "they are all like in the ground"), and the reason section 23's Rally and Comet got bodies.
- **A buff is a welded aura for the buff's length** (goldvowflame `halfbakedvowaura`): six emitters on a box at
  the lower torso, 3.5 to 8 a second each, lifetime ~0.85 s, Drag ~4, Transparency in and out (1, 0.18 at the
  middle, 1), sparks and flame tongues as VelocityParallel streaks, plus a PointLight, all switched off after 3 s
  and left to drain.
- **Bursts are many single-particle shots**: 94% of emitters are disabled and fired by EmitCount (mostly 1 or 2)
  with EmitDelay. Lifetimes are short (0.1 to 0.6 s), sizes big, Brightness high (10 to 40 with LightEmission 1),
  LightInfluence 0.
- **Contrast layers**: a dark trail (#26183d, LightEmission 0, Brightness 1) runs under the bright ones, and some
  emitters use LightEmission -1/-2 to darken behind a glow. The bright reads because something dark sits under it.
- **The impact frame**: at the hit, a white-outlined Highlight on the caster plus a ColorCorrection (Contrast 5,
  Saturation -1, Brightness 1) for one 1/16 s frame, then inverted (Contrast -5) for one more, then gone.
- **Hard steps inside a particle's life**: Transparency sequences like `0@0 0@0.2 1@0.2 0@0.2 ... 1@0.6` make a
  particle flicker on and off. That fits pixel art (no smooth fade) better than anything else in the pack.
- **Orientation does the shaping**: VelocityParallel for streaks, flames and slashes (with Squash 0.3 to 3),
  VelocityPerpendicular for rings on the floor, FacingCamera only for glows and puffs. VelocityParallel lays the
  picture's WIDTH (its right side) along the flight: a square or round picture streaks along its flight squashed
  wide (negative Squash), and squashed tall it stands across it. Every kit of ours got this wrong once (the Spider
  Queen's splinters, the Grenade Launcher's shrapnel, the Auto Shotgun's jets), so `emitter` in
  `../pistol/make_pistol_effects_rbxmx.py` refuses a positive Squash on VelocityParallel.
- **Camera**: CameraShaker `ShakeOnce(2.85, 25, 0, 0.45)` on a thrust, and lights tweened down Quad Out in 0.2 to
  0.4 s.

### Built from it (2026-11-12; seen in ror previews, not yet by the user in game)

`GreatshieldFx` (section 23) got a body layer, templates in `GreatshieldFx.Body`, sprites `pillar`, `chevron`,
`wisp`, `bowshock`, `tailpuff` (`Assets/effects/greatshield`). The body pieces now live in one shared module,
`src/Survivors/Client/Weapons/BodyFx.luau`, which every weapon's Fx calls with its own `Body` templates and tint:
`NewRig(spec)` / `Show` / `SetShare` / `SetLight` / `EndRig`, `AuraStart(spec, root, seconds?)` / `AuraStop` (a rig
kept on a body for a buff, flashing its light at the cast, leaning back off the body while it runs), `Flash(model,
fill, outline, BodyFx.Flashes.Buff|Hit)` and `ImpactFrame(root, tint)`. A ride may carry its own `Tint` (dirt off a purple
aura); `NewRig(spec, tint?)` / `AuraStart(..., tint?)` take a tint over the spec's, and `SetTint` / `AuraTint`
recolour a running one. A rig's look is one frozen `TBodySpec` at the
top of the weapon's Fx (name, templates, box size, rides, tint, and only if it earns one a `Light`); it steps itself
on game time.

- **Body rigs**: a hidden anchored box written over the root every frame, its emitters throwing out of its volume
  along +Y, and a PointLight (range 14) that lights the floor round the player. Rates follow the Particles and
  Weapon Opacity settings; on its end the rig stops throwing, the light steps out in three, and the part goes after
  0.9 s so nothing vanishes.
- **Rally on every ally**: a 12-stud column of light up through the body (FacingCameraWorldUp so it stands
  upright from any camera), five buff arrows, the body flashing gold through a Highlight in four steps, then flames,
  arrows and motes licking off the body for the speed buff's length (5 s times the wielder's Duration, as the
  server grants it). A recast tops the time up.
- **The Comet on the runner**: a meteor head (VelocityParallel, locked, so it points the way they run; the sprite is
  drawn pointing RIGHT, section 13: drawn pointing up it came out sideways in game) standing at
  the chest, a tail of puffs and speed lines thrown back off the chest, a blue light, the body flashing white at the
  start and at every slam, and two hard frames of ColorCorrection on the runner's own screen at a wall slam. The
  floor corridor and the flat head stay underneath.
- **The chomp's Jaws leave no footprint** ("the actual jaw already does the job"); the Fangs look keeps it.
- In ror: the first buff flames came out white blobs spawning inside the torso. The box is now wider than the body
  (3.6 x 4.6 x 3.6), ZOffset 2 pulls them in front, and Brightness 1.7 keeps them gold. The comet's first tail was
  small rings that read as bubbles: puffs are now 2.2 (4.4 studs) and open into a ring only in their last half.
- **A ring round the torso** (the Shovel's Whirlwind, 2026-11-12): a flat sprite (VelocityPerpendicular off a tiny
  +Y speed, LockedToPart) on a slim box (0.4 x 2.4 x 0.4) with no lean, so every band is centred on the body at
  some height between the hips and the chest and lies level. The turn is drawn into a looping flipbook
  (FlipbookStartRandom, so the bands are out of step), never done with a random Rotation, which would turn the
  texels off the grid. Each band's life is hard Transparency steps (the flicker steps below), not a fade. Drawn at
  32 texels for a ~5.5-stud ring: 0.16 studs a texel, the kit's own texel; a 64-texel ring would have been twice as
  fine as everything round it.
- **A kit that recolours its abilities recolours their auras too**: the Shovel's ult turns the kit purple, so a
  running aura is retinted with `BodyFx.AuraTint` (and back), and dirt or rock rides carry their own `Tint` so they
  stay earth-coloured on a purple body.
- **Thrown things on a body must stay small and few**: anything over ~1 stud or past ~5 a second round the torso
  hides the avatar it is meant to dress (the Shovel's lifted clods).
- **The player's outline is shared: an ability recolours it, never adds one.** Every player has an AlwaysOnTop
  outline in their player colour (CharacterController). `src/Survivors/Client/Utils/PlayerOutline.luau` owns its
  colour as named layers: `PlayerOutline.Tint(character, key, color?, tweenInfo?)` puts a layer on (or recolours it in
  place), nil takes it off, the newest layer shows, and every change blends (0.35 s ease by default) instead of
  snapping. Downed stone is a layer too (HealthController, on its own 2 s), so a buff ending under it never shows
  through, and revive never "restores" a buff's tint that was up when the player went down. Any ability that wants
  the body to read as its colour uses a layer named after itself. Probed 2026-11-12: blends in (half-way at 0.1 s),
  purple on Blend, stone on top when downed, back to the player colour on revive.
- **A sprite whose frame is an even number of texels has its centre BETWEEN texels.** Draw every part on whole texels
  the same distance either side of it (offsets of k + 0.5), or rounding shifts some parts half a texel and the user
  sees them off-centre. Check a frame's mask against its own mirror in numpy before uploading.
- **Both ends of the size range bite**: the Shovel's clods (over ~1 stud) hid the body, the Revolver's first embers and
  shards (0.3 to 0.35 half-size, about 0.6 stud) vanished at the game's distance. Body sprites sit between ~0.45 and
  ~0.55 half-size; a glint that winks can go to 1.
- **A probe waits on game time, not only at its start**: the Revolver probe's first run saw every ended rig still
  there 3 s later; a level-up pause had frozen game time mid-probe. Counting `Heartbeat dt * TimeCore.TimeScale`
  showed all of it gone 3 game seconds after the end.
- **ror does not show VelocityParallel the engine's way**: the comet head looked right in ror and pointed sideways in
  game. Check a VelocityParallel sprite's direction in a playtest.
- **Bastion's cast** (2026-11-12, probed in a playtest, unseen by the user): `GreatshieldFx.BastionCast(wielder)`, on
  every client as the ult goes active: Rally's 12-stud pillar in the dome's blue up through the caster, a few motes,
  and a `Flashes.Gather` Highlight. No new sprite or template. The slam half a second later (`DomeStart`, now given the
  caster's root) adds the impact frame on the caster's own screen; the dome, runes and floor slam are unchanged.
  - **Time a rising flash to the wind-up it fills**: the Gather's brightest step is its 7th, at 6/12 = 0.5 s, which
    is `ULT_DOME_RAISE_DELAY`, so the body peaks as the dome lets go and the Gather's own fade is the release. No
    second Hit flash at the slam: two Highlights on one body at once.
  - **A bench's lead reads the server's constant** (`DomeLead = GreatshieldShared.ULT_DOME_RAISE_DELAY`), so the
    bench and the game cannot drift apart.
  - Probe: Highlight up at the cast, the ColorCorrection there at the slam and gone after, no errors. The fill held at
    its first step for 0.7 s and then stepped at 12 a second: the solo run's start pause (game time), the same trap as
    the Revolver probe. The probe's slam was on wall time, so it fired early there; in game both wait on game time.

### The Boots on the body (2026-11-12; previewed in ror, probed in a playtest, unseen by the user)

Templates `BootsFx.Body` (and `Burst.Ribbons`), sprites `ribbon` (a wind ribbon pointing RIGHT) and `updraft` (a wisp
of wind rising, row 0 up) in `Assets/effects/boots`; preview scenes `tools/vfx/preview_boots.py`.

- **Shockdash**: wind ribbons and long speed lines tear back off the chest for the whole dash, and where it stops a
  fan of ribbons is flung on ahead at chest height. The floor gusts stay. No flash and no light (below).
- **Momentum**: sky-blue wind rises off the body (updrafts, ribbons, motes) for the buff, leaning back off the runner
  while they move. No flash and no light.
- **The user's review (2026-11-12): Stampede and Fault Line good; the flash on Shockdash and Momentum rejected** ("it
  feels like a lot", "the floor of the game is already green but the abilities are cyan, blue, sky blue"). The first
  build flashed a white/sky Highlight on the dash and a green one on Momentum, each with a PointLight. On the map's
  green grass a sky or green light turns the floor round the player green, and a green Highlight on top reads as a
  loud green flash off-palette for the kit. Lessons, for every weapon:
  - **A body flash and a floor light are for the big moments only** (an ult's cast, an eruption, a slam), never on an
    ability that fires every few seconds.
  - **Keep a kit to its palette.** Boots are sky, cyan and blue (plus the ult's gold and Fault Line's magma); a green
    accent does not belong even where an old floor tint used it.
  - **Check a tint against the floor it lights.** Green grass eats green, and turns sky and cyan light green; a
    PointLight earns its place only in a warm tint (gold, magma, orange) or a strong blue.
- **Stampede**: the body flashes gold and the wielder's own screen takes the impact frame (the kit's hardest blow),
  then a dense gold aura (updrafts, rising sparks, motes, a bright light) sits low on the body for the ult. Every
  Stampede step now kicks its rocks from shin height, so steps read from far.
- **Fault Line**: embers rise off the runner while the ground tears behind them; the body flashes magma as it erupts.
- Rejected before and not brought back: an afterimage of the body (Momentum's "Afterimage" lost its bench, section 20).
- Probe (2026-11-12): every rig, aura and Highlight appeared and all were gone 3 s after the stop. A solo playtest
  starts paused (TimeScale 0), so game-time effects hold until it runs: wait on `TimeCore.TimeScale > 0` in a probe.

### The Aura on the body (2026-11-12; previewed in ror, probed in a playtest, unseen by the user)

Templates `AuraAbilities.Body` (`Rise`, `AuraMote`, `Umbra`, `Nova`, all on the kit's existing `spark` and `mote`
sprites, no new images); preview scenes `tools/vfx/preview_aura.py`. The disc stays the floor's; the body now shows
whose power it is. Body moments are beats like the floor's (`BodyAura`, `BodyBurst`, `BodyFlash`, `ImpactFrame`), so
they keep the ability's timing, stretch with Duration and are cancelled with it. A body beat has no `Where` (it lands on
the wielder), and its look comes from the effect (`Body`, `Burst`, `Outline`), so a beat line says only when and in
what tint. `AuraAbilityFx.Start` takes the wielder's root; the bench stands a copy of the local avatar in each disc and registers its copied outline, so the
body and the outline show there too.

- **Resonance**: orange streaks and motes rising off the body for its length, and the outline orange. No light and no
  flash (it comes back every 24 s).
- **Singularity**: the outline goes violet at the cast; the body fills with violet as the gather closes (a Highlight
  whose fill RISES over half a second, `BodyFx.Flashes.Gather`, then lets go); when the vortex lands a violet aura
  with a light (2, flashing 6) burns on the body; the light flares again as the vortex collapses; at the blast the
  body flashes pale violet, the wielder's screen takes the impact frame, and a starburst of streaks is thrown off the
  chest (`BodyFx.Burst`: a spec's Rates read as counts, emitted once).
- **The contrast layer, first use**: `Umbra`, dark violet motes (unlit, LightEmission 0) sinking slowly off the body
  under the bright streaks. In ror they are what makes the violet read as a void instead of a sparkle.
- **An ult's aura needs about twice a buff's rates**: at a buff's (Rise 18) the Singularity read thin in ror for an
  80 s cooldown; it is Rise 26, Umbra 9, motes 8.
- **No death hook needed for ability marks**: the server stops every ability when its wielder is downed or stunned
  (`AbilitiesService.StopAllAbilities`), so the client's stop handlers run. Only taking the weapon off can leave no
  disc for a stop to find: `AuraAbilityFx.EndBody` on `WeaponsCore.OnWeaponRemoving` takes the auras and outline
  layers off.
- **Where a kit already schedules beats, the body rides them.** A second timer for the body would drift from the
  floor's on a pause or a Duration stretch; one list keeps the flash on the frame the vortex lands.
- **A bench needs a body to judge body effects.** A disc alone showed nothing of this pass; each bench cell now
  stands a copy of the local avatar (scripts, sounds and weapons stripped, root anchored), and registers the copy's
  Highlight with `PlayerOutline` so outline colours show. The copy now lives in `Utils/benchStandIn.luau`, shared
  with the Mortar Hat bench (section 24); only the Shovel bench's `newRunner` is still its own.
- Probe (2026-11-12, on game time): Resonance's and the Singularity's auras appeared, the outline went violet at the
  cast and pale violet at the blast, the burst rig appeared, and everything was gone and the outline back to the
  player colour 3 s after each stop and after `EndBody`. Resonance's orange outline was not seen: the probe cast it
  before the character's outline was made. A probe that tints the outline must wait for the character's Highlight
  (PlayerOutline ignores a body it has not registered).

## 26. Feedback beside the character: the style meter's lessons (2026-11-12)

The style meter (UI.md, "the style meter") is HUD drawn next to the character, so it shares the character's space
with the effects in this file. What the user's first round taught:

- **Clear the character at the camera's closest zoom, not the default one, and measure where it really is.** The
  camera holds the character left of the screen's centre (its body about 87 units out at the closest zoom), so 38 and
  then 70 units off the centre both touched it. The meter now aims for 120 units and keeps out of each side's HUD
  strip (100 units left for the teammate column, 118 right for the objective panel). Measure from a playtest
  screenshot at the closest zoom before picking an offset.
- **Borrow another screen's look, not its voice.** The rank-up screen hit reuses the box reveal's `rarityImpact`
  (edge bands in the rank's colour, SSS's light columns, confetti) and that was wanted. Playing the chest landings
  with it was not: a sound that means "you got a rare item" loses its value if a rank up plays it every minute.
- **A camera kick on a HUD event stays small.** Rank ups jolt with Kick 4 and Shake 1.5 at most (a quarter of that at
  D), well under a Nuke (Kick -10, Shake 5); it goes through `CameraController.Jolt`, so the Screen Shake setting and
  haptics apply.

## 27. Last Wave: the Shotgun (built 2026-11-15; looks picked the same day)

`src/Survivors/Client/Weapons/ShotgunFx.luau`, called from ShotgunClient (every Blast event, the Stomp's rise, dive and
landing, Buckshot and Overdrive's edges); templates in `ReplicatedStorage.Effects.ShotgunFx` (`Burst`, `Pellet`,
`Body`); the kit is `Assets/effects/shotgun/` (its README); preview scenes `tools/vfx/preview_shotgun.py`. Before it,
the pellets were the Revolver's old bullet with a smooth Trail, the landing was `VisualEffects.ShowExplosionEffect` (a
ForceField sphere), and the muzzle, Buckshot, the Stomp's flight and Overdrive drew nothing.

- **The user's picks (2026-11-15)**: Muzzle **Star**, landing **Shockwave** "but add the shockwave part of the aura
  too", Overdrive **Inferno** "but make the fire look like actual fire". The losers (Breath, Powder, Eruption, Fissure,
  Furnace), their sprites and templates, `ShotgunFx.Styles` and `shotgunstyle` are gone; the bench is one piece a
  pair: since the gun got its motion (Animations.md 15, `ShotgunMotion`), a Before stand with the old bump beside an
  After one.
  - **The landing borrows the Aura Shockwave's dome** (section 18's shell: `ReplicatedStorage.Effects.AuraAbilities`
    `ShellMesh` and `ShellSkin`), pooled in ShotgunFx, tinted the shot's colour, swelling in hard steps with the
    server's ring (its grow time is the ring's `radius / speed`) and stepping out over 0.25 s. Fire embers are thrown
    up off the impact too.
  - **Real fire is drawn in colour, not tinted.** A crimson-tinted tongue read as a red shape. `flame` (32 texels, 4x4
    one-shot) and `lick` (16, 2x2) are heat fields (a teardrop plus value noise scrolling up three texels a frame, so
    licks climb, split and tear off the tip) mapped to five fire colours, white-hot core to an ember-dark dithered
    rim, and cooling a band at a time to smoulder out; there is no Transparency step, each flame's life is its
    flipbook. Their template Color is white and the rides carry a white tint, so BodyFx never recolours them; the
    embers ride orange, the soot keeps the crimson's dark shade, and the outline, light and flash keep Overdrive's
    crimson. Layered as real fire is: big flames on the body, loose licks climbing off them, embers, smoke over it.
  - **"The bullets don't come out of the shotgun"**: they never did. Before this pass (git HEAD) the pellets started at
    the root plus `MUZZLE_Y_OFFSET`, as they still do; the user said to leave it so if it was like that before. Only the
    muzzle star leaves from the barrel (`MuzzleOf`).
- **Shots are tints**: orange the plain Blast, brass under Buckshot, crimson under Overdrive (which wins when both are
  up). Every muzzle, pellet, kick and jet takes the shot's tint; the hull stays shell red, the smoke grey.
- **On the body (VFX.md 25)**: every Blast throws speed lines and a puff down the shot off the chest as the recoil throws
  the body back (no light, no flash: four charges); Buckshot flings hulls off the chest, then hulls, brass glints and
  motes rise for its length with the outline brass; the Stomp's rise has a flame jet off the feet (a rig aimed down, so
  ShotgunFx keeps its own trails beside BodyFx's up-only auras), the dive a tail of flame and lines streaming up
  behind; Overdrive (the ult) flashes the body crimson, throws a starburst off the chest and keeps an aura with a warm
  light (crimson holds on the green floor) and a dark soot contrast layer, the outline crimson.
- **The landing is the kit's hardest blow**: the slammer's own screen takes the impact frame and a warm light flashes
  over the floor. No Highlight: the Stomp comes back every 20 s (the Boots review's rule).
- **The landing sheets are timed to the server's ring**: their front reaches the edge on frame 8 of 16, so the sheet's
  Lifetime is written per burst as `radius / speed x 2` (at least 0.45 s): a high slam's fast ring lands fast.
- **Pellets are Beams on pooled Terrain attachments**, head at the damage front (PELLET_SPEED), a 7-stud tail that
  closes on the head over the last 30% of the range, so a pellet runs out instead of vanishing. Capped at 160 in flight.
- **The muzzle is found, not assumed** (section 19's lesson): `ShotgunFx.MuzzleOf` takes the end of the gun mesh's
  long axis away from the wielder, so it holds whichever way the mesh was authored.
- **In ror** (2026-11-15): the breath's first tongues merged into one blob (thinned and spread to 17-degree steps),
  the hull's 45-degree frames read as crosses (quarter turns only), the plume's cap read as a falling T (lumps spread
  and lifted), the white birth hid the shot's tint (muzzles white for their first 18% only), and the plume came out a
  speck next to a 24-stud ring (now sized off the radius in code).
- **Probe (2026-11-15, playtest)**: the bench put up 9 stands with no errors; pooled attachments grew as templates were
  first used and held at 584. The Blast, Stomp and Nuke events fired from the server at the client raised no errors,
  but the run was held on its opening reward pick (character immobile), so the launch and the gun's muzzle position
  were not seen. **Not seen by anyone in game yet**: VelocityParallel directions (the breath, the jet, the kick lines;
  section 13 says ror can be wrong there) and whether `MuzzleOf` lands on the barrel.
- The place held an orphaned `ShotgunFx` folder from an earlier attempt (Muzzle, Ride, Burst, Body; no code anywhere
  used it). Parked in `ServerStorage.ShotgunFxOrphan`, then deleted at the user's word (2026-11-15).
- **Templates in the place (2026-11-15)**: Model 133816192676359 (`ShotgunEffects.rbxmx` with the picked looks, the
  fire's `flame_px` / `lick_px` images 90592480621077 / 140023521626905), swapped into `ReplicatedStorage.Effects`.
- **Sounds**: `Assets/Sounds/Review/Shotgun/` (rounds and picks in its README; Sounds.md "Shotgun"). Save the place after the template swap.

## 28. Last Wave: the way to the tutorial's altar (built 2026-11-16, unjudged, unplayed)

`Client/Utils/GuideTrail.luau` (the arrows) and `guideToAltar` in `InGameTutorialController` (the arrows plus the
spotlight on what to press). Every number is in their `Tune`s.

- **The arrows are the UI kit's chevron laid on the floor**, the fill floating 0.3 studs over a dark see-through shade
  a texel down and right, as the glyphs cast theirs. Each is ONE closed voxel mesh (`Effects.GuideArrow`, from
  `Assets/effects/guide/make_guide_arrow.py`, only the faces touching air): the first cut built it from a Part per
  row of texels, and the user saw every join through the see-through shade. The bake is pre-turned half a turn for the
  importer (Models.md 3). They lie on the floor's normal (section 6), drawn at 12 Hz on the show clock.
- **The trail stays put while it is walked**: each arrow keeps its distance from the altar (every 5 studs out from its
  edge), at most 9, the nearest at least 3 studs ahead of the character. Walked past, an arrow is picked up (it jumps,
  flashes white and shrinks, with a tick a semitone over the last while they come in a run); walking off deals new ones
  in at the far end. A light runs down it toward the altar, each arrow hopping off its shade as it passes.
- **Arriving is the payoff**: the arrows left pour into the altar, nearest first, accelerating; as they land it hops,
  its light flares and a chime plays (the first time also a small Aura ring off its foot), and the spotlight irises onto
  what to press. Walking out of reach clears the spotlight and deals the trail out again.
- **The hint follows a billboard**: a billboard's children have no screen AbsolutePosition, so `spotlight` takes a
  `TScreenBox` (a `GetBox` read every frame); `InteractableUI.GetHintBox` works the prompt's key and Slab out from the
  adornee's screen point and the billboard's AbsoluteSize. On touch it lights the interact button instead. The word
  ("HOLD E", "HOLD IT") and the target are re-read when the input or a binding changes.
- **Sounds are stand-ins, owed a listening round**: deal `TicketTick`, pickup `ScoreTick`, pour `MagnetCollect`,
  arrival `RaceCheckpoint`.

## 29. Last Wave: the tutorial masks' wall (built 2026-11-16, Picket picked)

`Client/Utils/ShowWallFx.luau`, raised by `raiseFence` in `InGameTutorialController` round the altar and the masks'
fight; the kit is `Assets/effects/showwall/` (its README). It replaced the Bastion dome there: a camera zoomed out past
the dome saw nothing, and the dome's radius had been pushed past the camera's reach to stop that, which made the
stage huge. The wall is open on top, so the ring is the stage's own size again.

- **Picket, a fence of light** (bars with diamond tips, a pulse up each, a lattice between), picked over a glow,
  flames and scan bands. The user read it as bars, which is what a wall the masks shut you in with should be.
- **A ring of narrow upright segments, a sprite on each face.** The inside face alone left the near side invisible
  whenever the camera stood outside the ring (seen in ror). A segment is an eighth of a frame (8 texels, 2 studs), the
  next segment the next slice, so the art runs on round the ring. Narrow because each stands on the floor under it:
  16-stud panels all at the centre's height ran into a slope or hung off it (user, 2026-11-16). A segment's foot is the
  lowest of the floor under its middle and two ends (at most 1.5 studs under the middle, or one on a cliff's edge sank 28), so on a slope it sinks a little rather than float; the probe
  starts 40 studs up to find a slope's top.
- **Steps become a ladder.** Where the floor steps up (a cliff, a steep bank) the wall broke off at the step, the
  higher run standing back on top with bare cliff between (user, 2026-11-16). The segments before a step now climb
  toward its top at most 1.5 studs a segment, and the space under a raised segment is filled with fence: the frame's
  floor line on the ground, then its bars-and-lattice band (rows 36-43, which tile upward) stacked to the segment's
  foot. Its floor line in the air reads as the stair's tread. The stair holds the loop's first frame and follows only
  the drawn moments (surge, breakup): by a 28-stud cliff a 62-stud ring built 400-700 stair pieces (playtest
  2026-11-16), and animating them was 7,600 writes a second for a pulse in a few rows.
- **The frame's bottom gutter is sunk into the floor.** Standing the part's bottom edge on the floor left the art 2
  texels (half a stud) up in the air (user, 2026-11-16).
- **Everything on the floor is put on the floor where it lands.** The light the wall throws is a strip per segment on
  the floor under its own middle, along that floor's normal (section 6). A push's floor wave sat at the character's
  height (the root, 3 studs up) until it raycast the floor at the wall's foot.
- **Sheets stacked DOWN, not across.** A segment tiles into the next one, so a frame's left and right columns run to
  the image's edge; the gutter (section 6) is kept top and bottom only.
- **Every moment is drawn** (section 17): the surge on a push, the raise's overshoot and the break's flare are frames
  where the light climbs into clear rows over the rest pose, burning hotter; both endings are dither breakup frames.
  The code only swaps frames and crops a frame from the bottom (coming up out of the floor, shrinking back), so a
  texel stays a quarter stud. A first cut stretched the panels for the surges and alpha-faded the ends.
- **Dim tones and single-texel dither read as dark noise at the camera's distance** (ror, 2026-11-16): the masks'
  purple times the kits' 0.55 / 0.35 tones looked like shade on the grass. The wall uses 0.88 / 0.74 and dithers in
  2x2 blocks.
- **The juice:** it comes up in three steps in a sweep from the character's side round to the far side, flashing, then
  overshoots; a push surges the panels round it in a ripple both ways (70 degrees out) with sparks, shards, streaks and
  a small hex wave off the spot; the break flares, bursts (floor wave, shards and motes all round) and breaks up.
- **Probed in a playtest** (2026-11-16, before the segments): it builds and runs without errors in all four looks. The solo run starts
  paused on its first choice (`TimeScale` 0), so a probe must hold game time at 1 or nothing moves. The motion itself
  was not traced: Studio stopped answering mid-probe.

## 30. Kill All The Monsters: the house look, and how to make the next effect in it (the pistol's shot, picked 2026-11-20, unplayed)

This is the first effect in this game's own look and the recipe for the next ones (enemy hits come next). It took
five rounds to find; everything below is what would have made it one.

Where it lives: `src/Global/Client/Utils/gunFx.luau` (called from WeaponController for a gun whose data names a kit,
`TGun.Fx`; its `LOOKS` says how many each layer of a kit throws), the pooled parts in `src/Global/Client/Utils/motorParts.luau`,
the thrown bricks and casings in `src/Global/Client/Utils/thrownPieces.luau` (shared with the enemy bursts, section 31),
templates in `ReplicatedStorage.Effects.PistolFx`, sources and every number in `Assets/effects/pistol/` (its README).

### What the look is

- **A toy's, and the pieces are the point.** The maps are stud bricks, so whatever is shot throws real stud Parts of
  its own colour that bounce and sink, and the gun throws a casing. The user: it should feel like the pieces come out
  of what is shot, enemies too, like blood, "disassembling" them piece by piece. Light frames the pieces; it never
  covers or replaces them. **Never retune the bricks or the casing in passing: they were liked first and stayed.**
- **The particles are glowing PIXELS, like Last Wave's**: plain hard-edged squares, never turned, tinted and lit by
  their emitters, moving softly (they swell as they fly out, hang, pop). Rings are square. The game is not pixel ART
  (models, maps and UI are not); its effects' particles are pixels.
- **One hue a thing**: the pistol is gold (255, 214, 20), white-hot at birth; what comes off a surface takes that
  surface's colour, lightened 20%.
- **What lost, in order** (do not build these again): lens stars, fire and Beam tracers ("too serious"); outlined
  comic pictures, a POW burst and cartoon puffs ("realistic images like a mini explosion"); a candy ball of a new
  colour a shot and a stud plate for a bullet; cross sparkles with spark streaks; toy stars; literal toy plates drawn
  from above ("not literal studs, go with pixels"); round rings with glow balls were liked for their MOTION and
  asked for in squares; a plus-shaped pixel mote ("was not in the bubbles variant").

### The recipe

1. **Reuse the five sprites** (`Assets/effects/pistol`, white, 256 px a frame, drawn at 4x and box-filtered, 3 clear
   texels round each): `soft` (light with no edge), `block` (one glowing pixel: a solid square a third of its quad
   in a soft glow), `frame` (a thin square ring, crisp outside, soft inward), `fatframe` (a fat square ring with a
   narrow glow), `puff` (four soft round puffs, the one thing not light). Their Image ids are in that folder's
   `images.json`, uploaded by 34796361: a new effect points at them, nothing is drawn or uploaded. Draw a new sprite
   only for a shape the user asked for.
2. **Build the burst from these layers** (numbers are the pistol's wall hit; `make_pistol_effects_rbxmx.py` has each
   as a function to copy):

   | Layer | Sprite | Life | Size (studs) | Lit | How it moves |
   |---|---|---|---|---|---|
   | `Wash` | soft | 0.14 to 0.18 s | 5 to 6.5, flat on the surface | additive, 50% see-through at birth | lies there and fades: the pool of light |
   | `Core` | block | 0.07 to 0.09 s | 2.2 at birth to 0.26 | additive, Brightness 1.6 | none: the white-hot heart, biggest on its first frame |
   | `Frame` | frame | 0.18 to 0.22 s | 0.57, 2.66 by a quarter of its life, 3.8 | additive, Brightness 1.5 | flat on the surface (VelocityPerpendicular), lined up with the studs |
   | `Pixels` | block | 0.22 to 0.4 s | 0.6, 1.25 by a quarter, 1.0, then 0 (envelope 30%) | LightEmission 0.5, Brightness 1.3 | 7 to 10 thrown at 14 to 32 studs a second in a 72 degree cone, Drag 5, rising at 5 |
   | `Puffs` | puff | 0.4 to 0.6 s | 0.3 to 0.84 | not light | 2 or 3 drifting up at 3 to 7, Drag 5 |

   Off a muzzle, the rings are two `fatframe`s puffed down the barrel (2.2 to 3 studs, 0.1 to 0.15 s, 12 and 28
   studs a second) and the pixels fly in a 36 degree cone. On a body the ring is 2.2 studs and there is no wash.
   An explosion adds its glow on top: an afterglow, rays, hot streaks, secondary pops and glints (`kit.afterglow` and
   the rest, section 51).
3. **Throw the pieces as Parts**: stud Parts (`TopSurface` Studs, `BottomSurface` Inlet, 1 x 0.4 x 1 plates and a
   1 x 1.2 x 1 brick) in the colour of what was hit, 3 a hit, thrown 9 to 16 studs a second off the surface with 10
   up, falling at 85, bouncing twice (0.42 of the speed kept), then sinking by their whole size. Every Part is a
   `motorParts` mover (an anchored base at the origin, the part on a Motor6D, so Transform is its world CFrame and
   the engine simulates nothing; parked far away when free; stretched through SpecialMesh.Scale: performance/01, 07).
   What flies is a Neon Part half a stud across or more with hard edges: a round-ended streak read as a beam.
4. **Light the world for a blink**: a PointLight for 0.05 s where the blow lands, within 90 studs of the camera only.
5. **Write it as a kit**: templates in `Effects.<Kit>` (the look, all of it), a `LOOKS` entry for the counts (a
   NumberRange a layer, so no two bursts match), bursts taken in turn from 6 copies of the template, tinted per hit.
   Budget it before it is seen: a cap on parts that never grows (48 pieces), nothing past 120 studs, fewer pieces as
   the cap fills, at most 8 bursts a frame. The pistol at 60 shots a second costs 2.5 ms of engine calls a second
   in ree.
6. **Make it, look at it, put it in**: `make_pistol_effects_rbxmx.py`, `make_pistol_effects_luau.py`, then
   `python3 tools/studio_mcp.py run game <the .luau> --save` runs it in the Game place's Edit DataModel through
   Studio's MCP server and saves the place (and `lobby` for what the range draws). Nobody pastes it into the command
   bar any more: that was the Tripwire days, whose `run_luau` ran in the cloud's copy of the place; Open Cloud still
   takes no `.rbxmx` as a Model. `preview.sh` renders the real
   module in ror; read the quarter-speed video frame by frame before reporting.

### Rules that each cost a render or a round

- **Punch is the first frame**: a flash is full size and white-hot the frame it is born (HOT for its first eighth,
  then its colour) and shrinks away in 0.1 s. A ring does 70% of its growth in its first quarter. One that grows in
  reads soft.
- **Fast in, slow out**: flash 0.1 s, rings 0.1 to 0.2 s, pixels 0.2 to 0.4 s, puffs 0.5 s, bricks over a second.
- **Additive gold over a bright floor or sky is white.** Glows and thin rings stay `LightEmission` 1; a SOLID shape
  (a pixel, a fat ring) is 0.5 in a deeper gold (255, 165, 0). At 0.3 it read as a dull sticker; at 1 it washed out.
- **A pixel is never turned**: no Rotation, no RotSpeed; a ring's turn comes from its attachment, laid on the
  surface's own axes (`facing` in gunFx).
- **A ring is no wider than the body it is on** (2.2 studs), or it hangs in the air beside it. A fat ring's glow
  stays narrow, or it fills its own middle and reads as a pane of glass.
- **A glow sprite's solid core is a third of its quad**: a pixel half a stud across is `Size` 1.25.
- **Gold round shapes out of a gun read as the kill coins.**
- **A Color3 is no table key**: it is a userdata, so two equal colours are two keys. gunFx's per-surface tint cache
  never hit and grew a hit at a time until it was keyed by the colour's packed bytes.
- **Find a kit's templates once.** A shot looked eight of them up by name; they are one record a kit now.
- **An effect on something that moves is born on it and locked to it.** The Spatula's idle sparks, thrown at points
  round the blade, were left behind as it moved and read as a trail; an emitter in an unseen box Part riding the
  blade (the box's volume is where they are born), `LockedToPart` on, keeps them on it (section 52). Hang the holder
  on the moving part itself (an attachment on it, a part welded to it): placed each frame from a welded part's CFrame,
  it is a frame behind while the body's joints move, and locked particles jump about it (section 6).
- **A swing's trail lights by the swing's own timeline, never by speed**: lit over a speed, walking and turning in
  first person (the view's bob and sway move the held thing) lit it, and it flickered on and off. BeACastleLord's
  sword lights its trail for the cut alone (section 52).
- **A soft glow stretched along a Trail or a Beam draws blobs, not a streak**: the sprite is round, so a short ribbon
  of it is one glowing oval ("particles circles"). A streak is a solid ribbon (no texture) fading along its life; a
  row of light is the pixel sprite repeated along it (`TextureMode` Wrap).
- **A row of dots needs a reason in the weapon.** The Spatula's dotted arc is its blade's holes; copied onto the
  Boombox's ring it was sent back ("there is not really a why they are separated"). A line with no reason to break is
  one unbroken stroke: points round it joined by solid Beams that share their Attachments (section 57).
- **A player's area blow is dealt past its picture, never short of it**: a body is drawn where the server had it a
  moment ago and a line has width, so the server's reach is padded beyond the drawn edge ("always give the player a
  little more than they see": `BoomboxCore.Tune.GRACE`, section 57). An enemy's warning is the other way: it is the
  hitbox (section 33).
- **A blow's mark on the floor takes the shape of what made it**: under square dice a round line read as another
  weapon's, so the Dice Cup's is a square square to its die, its corners cut as the die's are rounded, and its hitbox
  the same square (section 58). **And it is soft, one colour**: a white core in a solid line in a faint glow is three
  hard steps of brightness ("so sharp... it's the colors and how much they change"); wide faint layers of one hue under
  narrow brighter ones, all light, faint enough that stacked they stay that hue under bloom, eased in, not popped on.
- **Readable numbers are paint with a dark outline, never Neon on a plate** (the Dice Cup's, section 58): a glowing
  digit blooms past reading and a dark plate looks cheap. A world number that must read in sun and shade is a
  BillboardGui of frames with LightInfluence 0 (parts' shaded sides went olive), a font wide enough that the outline
  does not close its holes, each pixel overlapping the next a hair (abutting frames leave seams).
- **Luck is green, gold is the object's**: a build-up meant to read as luck is drawn in deep greens (pale ones bloom
  cyan), while the weapon's own colour stays on what it is made of (section 58).
- **A blast has a body, a ramp that ends dark, and something left after.** The Hand Crossbow's blow, all small pixels
  in light golds (pale, gold, brass), read as a white flash and a few washed-out squares beside the Fireball's (section
  61). What a blast needs: a ball of big slow pixels at its heart (the Fireball's `Fireball`, the crossbow's `Molten`,
  1.2 to 2.7 studs at a 4 stud blast), a colour ramp going on to a dark tone (red, bronze) so the ball keeps its shape
  as it cools, dark soot, and something that stays a few seconds (cinders on the scorch, a burning floor).
- **A delayed blow draws its breath**: the last half second before it goes, light is pulled into it (an inward
  sphere: the emitters in a Part template, born on its skin with `ShapeInOut` Inward and a life of its radius over
  their speed; the Eye Book's `Suck`, the crossbow's `Gather`). A stack of things that blow together pops each one
  where it sits first, so the count reads (the crossbow's `Pop`).
- **A shot faster than about 100 studs a second needs a solid line behind it**: shed pixels at 170 studs a second
  were two studs apart. A `Trail` across the shot, facing the camera, no texture (the crossbow's `Streak`); on a pooled
  part, `:Clear()` it before turning it on, or it draws a line from where the part was parked.

- **A blow's ring and its marks on the floor are the house's**: rings are square (`fatframe` and `frame` lying flat,
  their corners on the reach), marks on the floor are glowing pixel squares (the T-Rex's crack: squares laid along it),
  an edge is pixels rising off it. Solid Beam rings, outlines and lines on the floor were the Minotaur's first look and
  were sent back as "worse than the vfx of other things, they don't use our style" (section 66). **This is no rule
  against every solid Beam, and no licence to restyle a kit nobody complained about**: the Double Axe's jagged crack
  line and the blades of light out of it are solid Beams the user likes, and swapping them for squares and pixel
  pillars was called a downgrade (2026-12-05, section 68). A verdict on one kit is not a verdict on another: before
  changing a shape in a kit, check whether the user has seen it and what they said of it.
- **A warning on the floor is the enemies' look, whoever casts it**: a player's aim zone (where a leap lands, where an
  axe falls) is `GlobalClient/Utils/floorWarning` in its class's colour (section 66), never a look of its own.

### Working it out with the user (what would have saved the rounds)

- **Bench shapes, not tints**: the round that got a pick stood four looks that differed in the SHAPE of the light on
  one gun, bricks and casing identical. Stand Before beside them.
- **A restyle changes what was named as off and keeps the rest.** The Minotaur's arrow ahead of the charge was taken
  out in a house-look pass and asked back the next message ("the arrow in front of the player on the bull rush was
  good"): ask before dropping a piece the user has seen and not complained of.
- **"Underwhelming" about a whole kit: first check what the user actually got.** The Minotaur tried in the lobby had no
  sounds at all and its charge could carry nothing there (the range holds dummies to their stands): both read as
  weak before any look did (section 66).
- **"Like X but squares" is X with every circle made a square, and nothing added.** Keep the picked look's layers,
  counts, speeds and timings and swap the sprite. The plus mote and the second drawing were sent back.
- **A pick does not delete the bench.** The losers were deleted on the pick and asked back the same day ("I still
  want to see the bubbles, or others"). Take them out of the game's module (they are kits of their own, their counts
  in the bench's file) and leave them standing until the user says to drop them.
- **Say how an ambiguous ask was read**, in one line, and build it: "the studs coming out of the gun" was read as
  every stud particle, and said so.
- **"Underwhelming" about a weapon means its effects** (the Hand Crossbow, 2026-12-03): read as its numbers, it was
  rebalanced first and the user said the effects were what they meant. Film it beside the weapon it is compared to
  (the cheaper one of its tier the user named) from the same cameras before changing anything; if the user names
  numbers, then the numbers.
- **Glowy, juicy, punchy, playful** meant: additive light and a lit wall; a long tail after a hard first frame; a
  big white first frame; simple shapes and floaty pieces. Not more detail. An explosion is the exception: there
  "more little details" meant section 51's layers of light (streaks, rays, pops, glints), never more pieces.

### In ror and ree

- A camera 6 studs from the muzzle made a 4-stud flash fill the screen: preview from 10 studs or more.
  `ror video --speed 0.25 --fps 60` is how a bullet and a flash's few frames are read.
- **ror draws a pooled part in the sky for one frame when it is taken again**: its video blends from the parked spot
  to the new one. ree shows the joint never between the two (a probe printing every mover's Transform a frame), so
  it is the renderer, not the game.
- **ror draws a `Trail` in a video** (it records the attachment's path frame by frame), never in a still.
- **A group-owned texture on a part is drawn from a local PNG through `--set <path>.Texture.Texture=file://...`**
  (the part named by where it stands, as `MinotaurFx.GhostRectBody`), and a Top face's picture turned half round
  first: ror lays a Top-face Texture from the opposite corner to the engine (section 33).
  `minotaur/preview/textures/` and `telegraphs/preview_context.py` do it.
- **A preview script falls behind the module it drives.** On 2026-12-03 `preview_fireball.luau` called
  `fireballFx.Held` and `Form` without the `host` argument added since, threw every frame and drew no flight or burst
  (the log's `script error` lines). For a comparison film, patch a scratch copy (point its `K` and the generator's
  pistol path at the repo) and say so; fix the real one with the module's owner.
- Mount the kit's file as `ReplicatedStorage/Effects` and the module's folder beside it; gunFx needs
  `ReplicatedStorage/Shared/Utils` too (sightCast). `--context '{"Storm":true}'` prints the cost at 60 shots a
  second, `'{"Bench":true}'` stands every look.
- **Not seen in game yet**: how the gold holds under the place's own bloom, and the rings puffed down the shot from
  the player's own camera.

### The enemy's hit

Built the same day from this recipe in one pass: section 31.

## 31. Kill All The Monsters: the enemy bursts (built 2026-11-20 from section 30, unjudged, unplayed)

What a blow does to a body, for every weapon: `src/Global/Client/Utils/enemyImpacts.luau` off the server's damage and
kill events, templates in `ReplicatedStorage.Effects.EnemyFx`, sources and every number in `Assets/effects/enemy/`
(its README). It replaced the anime kit (section 15), whose templates were never in this
place.

The user's brief was one sentence said before it was built: the pieces should come out of what is shot, enemies too,
"like blood", so the player feels they are "disassembling the enemies piece by piece". So the PIECES are the effect
and the light frames them.

| Rung | When | Light | Pieces (a 5 stud body) |
|---|---|---|---|
| Hit | every blow in view, 4 a frame | a white-hot pixel (1.9 studs, 0.08 s), 6 to 9 skin pixels in a 55 degree cone | 2 or 3, skin or top, 3 to 9 studs a second across the floor and 11 to 17 up |
| Kill | the killing blow, 4 a frame | a hit's | 5 or 6, thrown harder |
| Overkill | a blow worth 4x max health, no corpse | a 4.2 stud pixel in a bloom, a flat square ring to 9 studs in 0.3 s, 16 to 22 skin pixels and 6 to 9 white flecks all round, puffs | 13 to 16, one from each slice of the body in what it wears |
| Vanish | a body that cannot fall, over the kill | 7 to 9 pale puffs, a few pixels | 4 or 5, dropped where it stood |

What section 30 did not already say:

- **A body's colours are data** (`TEnemy.Colors`: `Skin`, `Top`, `Legs`), read once off the model's texture (its
  largest flat areas). Nothing can read a texture at run time, and a skinned mesh has no part colours. Pixels and
  puffs take the skin (the colour that tells the types apart); pieces take all three. An overkill gives each piece
  the colour of the slice of the body it comes from (legs under 40% of the height, head over 80%, top between with
  an arm's skin three times in ten), which is what makes it read as that body coming apart.
- **Put the burst where the shooter can see it.** The aim point is the chest's middle, inside the mesh. The burst sits
  0.7 of the body's half width toward where the blow came from, its cone leaning back that way, and its flash is
  drawn 1.5 studs toward the camera (`ZOffset`). Both reference games burst from the centre in every direction
  because they did not pass the attacker's position; here `onDamaged` and `removeEnemy` already had it.
- **A kill's light is a hit's; its pieces are not.** Section 15's lesson (a kill bigger than a hit read as "scaling
  with the health left") was about light. More bricks off the killing blow is the body coming apart, not a bigger
  flash. Unjudged: if it reads as scaling again, make `TIERS.Kill.Pieces` the hit's.
- **One simulation for every thrown piece** (`thrownPieces`): the wall's bricks, the casing and the enemy's pieces
  fall, bounce and sink by the same numbers, each owner with a pool of its own (the pistol 48, the enemies 96) so a
  dying wave never takes a wall's bricks. Do not retune it for one owner.
- **A body stands on its floor**: its pieces take their floor from its feet, so a burst raycasts nothing until a
  piece comes down.
- **No slot is held.** The anime kit skipped a burst when its ring of copies was busy (16 copies held 0.6 s: 27
  bursts a second). Here 12 copies are taken in turn and never refused; a copy rewrites its sizes and colours only
  when the body differs from its last one's, and what still flies from that one is recoloured with it, which in a
  crowd of mixed types is a few pixels for a tenth of a second.
- **The bench calls the game's functions**, staggered 0.12 s a body: the game's own cap (4 hits a frame) would
  drop two of six bodies struck on one frame, and a row reads better as a ripple.
- **Budget at a full wave** (ree, 255 bodies all hit every frame and 12 killed a frame): about 5.5 ms of engine
  calls a second, 0.09 ms a frame, three fifths of it `ParticleEmitter:Emit`; the camera is read once a frame, not
  once a burst.
- **What the cleanup pass found** (the user asks "is this the most optimized and readable it can be?" after every
  effect: do it before being asked):
  - A copy resized for a body rebuilt its Size sequences every time (600 a second in a mixed crowd). They are
    built once a scale and kept on the pool; a type's scale is worked out once with its colours, not every burst.
  - A piece's spin was a CFrame multiplied every frame. A random axis and a random start angle are already a
    random pose, so a piece keeps an angle and its joint is one `CFrame.fromAxisAngle` a frame. Datatype calls
    fell a quarter (0.84 to 0.63 ms a second for the enemies, 0.32 to 0.26 for the pistol), and nothing drifts.
  - What is the same for every copy of a template (layer names, counts, sizes) lives on the pool, not on each
    copy; a copy holds only its instances and what it was last sized and coloured for.
  - Left alone: in the worst mix (six types sharing twelve copies at fourteen bursts a frame) a copy is resized or
    recoloured 1,000 times a second, 0.46 ms a second. Copies kept apart by type would remove it for 216
    attachments; not worth it.
- **zsh does not split an unquoted variable**: `ree run $M` with the mounts in one string mounted nothing and the
  harness sat on `WaitForChild`. Keep the mounts in an array (`M=(--mount a --mount b)`).
- **Previewing a module that loads sounds**: mount a stub over `ReplicatedStorage/GlobalShared/Core`
  (`Assets/effects/enemy/preview_stubs`), and name the floor's Model `Arena` so `sightCast` finds it.
- **Not seen in game yet**: the bursts on the real rigs (the previews stand boxes in each type's colours), a kill's
  pieces beside its ragdoll, and how the grey Walker's pale pixels hold against a bright map.

## 32. Kill All The Monsters: the other starting guns (built 2026-11-20 from section 30, unjudged, unplayed)

**Superseded by section 46** (2026-11-30): the hues below were the agent's pick and every paid gun took the nearest
kit; a gun's kit, size and flicker are now worked out from its data, cyan is gone (the rifles are red) and
`MinigunFx` with it. The shapes and the lessons below still hold.

`RifleFx`, `SniperFx`, `MinigunFx` and `ShotgunFx` (the ladder's shotgun is the Terminator Gun), through the same
`gunFx` as the pistol; sources, the table of what each draws and every number in `Assets/effects/guns/` (its README).
No sprite was drawn: the five of section 30 and the pistol generator's helpers.

- **A gun is a hue and a shape, not more of the pistol.** Rifle cyan: three rings in a row, each smaller and faster,
  and a ring with an echo on the wall. Sniper violet: gates left hanging along the line and the widest landing.
  Minigun red: small layers, most thrown only some shots. Shotgun pink: everything at the muzzle, small pops where
  the pellets land. The hues are the agent's pick (pink and violet are on neither map); they are one `Hue` a kit.
- **A layer some shots**: a count range that starts at 0 (`NumberRange.new(0, 1)`) is how a 17 shots a second
  stream flickers instead of strobing. Every shot ringing looked like a tube.
- **A ring left in the air** is a ring thrown fast with Drag: it stops `speed / (drag * ln 2)` studs out. Four of
  them at rising speeds are a row of gates, with no code.
- **A second ring that opens late** has no delay to use: its Size is 0 for its first third.
- **Orange light over a bright floor is the pistol's gold.** The minigun at (255, 110, 25) read yellow; (255, 62, 30)
  reads as its own.
- **Pellets land over a few frames** (`SpeedJitter`): on one frame, 18 landings meet the 8 bursts a frame cap and
  ten are dropped; with 18% jitter they patter, which also looks better.
- **Many landings at once are each small and none has a wash**: 18 pools of light are a white wall.
- **A casing leaves when the action is worked** (`CasingDelay`: the sniper's bolt, the shotgun's pump), and casings
  have a pool of their own: a minigun throws 17 a second and filled the one it shared with the wall's bricks.
- **First person scales by gun** (`CloseScale`): a flash twice the pistol's at the pistol's 0.45 covered the target.
- **Not seen in game**: every kit (the templates are not in the place until `gun_effects.luau` is pasted), the hues
  under the place's bloom, the gates from the shooter's own camera, the casing ports on the real models.

## 33. Kill All The Monsters: the ground warnings in the house look (built 2026-11-20 from section 30, unjudged, unplayed)

Section 16's warnings (the footprint, the pieces, the sweep, the colours) with section 30's look laid over them: the
floor textures redrawn as lit square tiles, and `src/Game/Client/Utils/telegraphFx.luau` throwing pixels, square
rings, a light and the floor's own stud bricks. Templates `ReplicatedStorage.Effects.TelegraphFx`, sources, the table
of what each moment draws and every number in `Assets/effects/telegraphs/` (its README). No sprite was drawn: the
pistol kit's five.

- **The warning is the hitbox, so everything it throws is placed by the controller** on the floor pieces it already
  cut (`surfaceAt`: a point is used only where a piece lies), never by an emitter's Shape over a box. A rate emitter
  on a disc would throw pixels onto the deck the hit does not reach and through the wall it stops at.
- **What hits is the floor, so the floor comes apart**: bricks in the colour of what lies there (a trim's colour is
  stamped per nav node with its height, since a ray never meets CanQuery-off trim), the dust paler. A shockwave tears
  them up all along its front as it rolls: the boss's biggest moment is the one that sheds the most.
- **The rim stands up**: a fence of pixels rising off the outline says where the edge is over a crowd that hides the
  floor, and its rate rising with the square of the wind-up says when. The fill's front throws them too: the timer in
  the air.
- **A pixel cloud, not a line**: thrown at one speed range with Drag, every pixel stops at about speed / drag and they
  hang as a flat line. 7 to 35 studs a second under Drag 3.5 spreads them from 2 to 10 studs up.
- **A flat square ring inside a circle is 0.7 of its radius** (half side), so its corners stay inside; and it is
  capped (12 studs), or the boss's 40-stud shockwave opens one as wide as the arena. A square shock under the hit's
  white flash is not seen: it lives 0.4 s so it outlasts the flash.
- **The warning starts as its outline and FILLS** (2026-11-21, asked for: "it doesn't fill itself, it just
  breathes"). A body drawn full of tiles under a 30% sweep read as already full, pulsing. Now the body is the rim and
  a 7% wash, and the sweep is a solid fill grown from where the attack comes (a round one's centre, a cone's apex, a
  line's start at full width, its length only), full as the hit lands. The fill does not pulse: only the outline
  does. A scaled picture cannot carry tiles (they would swell as it grows), so the fill is flat and the tiles stay at
  the body's edge.
- **Two colours out of one tint**: a Texture takes one Color3, but above 1 it brightens. The fill is drawn at 0.25
  lightness under a white front and tinted with the warning's colour over 0.25: the fill comes out that colour, the
  front clamps to near white. It draws so in ror; the engine above 4 is not seen yet. The fill's tint holds until
  the last moments' heat, so a piece keeps its colour too and skips the write (unchanged writes at 40 warnings had
  risen to 6,600 a second with the steady fill; 2,700 again, the controller 7.3 ms a second).
- **A texture's tiles scale with its shape**: 26 across made the 40-stud shockwave a floor of 3-stud planks as it
  heated white; 40 across keeps them near the stud's scale.
- **An explosion is a slam and more**, not another look: 1.6 times the pixels and bricks, a white-hot heart over the
  floor, white flecks thrown up.
- **ror lays a Top-face Texture from the opposite corner to the engine** (U toward +X, V toward +Z in its shaders;
  section 16's calibration in play is U toward -X, V toward -Z): any warning cut in more than one piece draws torn in
  ror only. The preview turns the PNGs half round and writes each offset as `-(face size) - offset`, after the
  controller (a signal calls its last connection first, so the preview's handler is connected before it).
- **Budget at 40 warnings** (ree, `--profile boundary`): telegraphFx and the bricks about 1 ms of engine calls a
  second. The controller's piece writes are 7.7 ms. They wrote what a property already held 9,400 times a second
  (`paint`'s Transparency, a sweep growing round its centre rewriting the same CFrame); a piece now keeps what it was
  last given and skips those (2,700 left, all cheap). What is left is real: the sweep's pieces are resized every
  frame (`Size`, 2.8 ms, about 2 us a write) and the pulse recolours every piece. Dropping the resize would mean a
  Decal's clamped `UVScale` / `UVOffset` instead of a tiling Texture, an untested mapping in the engine.
- **A floor's colour is looked up once a nav node** (`floorColors`): the map never changes, so the ray and the
  `Color` read a brick needs are paid on a node's first brick only.
- **Not seen in game yet**: the templates are not in the place until `telegraph_effects.luau` is pasted; the tiles
  and the bricks on the real maps' floors; the light under the place's bloom.

## 34. Kill All The Monsters: the bullets (the Comet, picked 2026-11-20, unplayed)

The user did not like the bullets: "they look like darts, a shiny part on the front and a big trail on the back". Six
shapes stood beside the dart: Bolt, Pixel, Train, Spiral, Gate, Comet. **The Comet won** ("really good"), asked to
"go tiny like train and not be too large" and its bullet "more stretched just like in train": a short Neon bar shedding
glowing pixels that taper behind it over 16 studs. It is every kit's own `Bullet` now (`comet` in the pistol
generator). Sources, the tables and every number
in `Assets/effects/bullets/` (its README).

- **A style is one shape for every gun**, drawn in the gun's hue and grown to its size (`thick` across, `long` along
  the shot), so a gun is still known by its colour and the user picks a shape once.
- **A bullet is a Folder of parts** (`Effects.<Kit>.Bullet`, or a style's `<Style>.<Kit>`): each placed by its CFrame
  in the bullet's frame (-Z ahead, the head at the origin), a part named Orbit... turned round the flight line, and a
  `Trail` attachment whose emitter drops a pixel every `TrailEvery` studs. A single Part (the old kits) still works.
- **A part behind the head waits at the muzzle** until the bullet has flown that far, or a train's tail starts
  inside the gun.
- **A trail left in the air is as long as the bullet's speed times its life**: Comet pixels that lived a third of a
  second drew 100 studs of dots behind a pistol shot, the big trail again. A pixel's life is now the trail's length
  (16 studs) over the gun's speed.
- **A taper by age is stepped**: a bullet crosses 5 to 12 studs a frame, so the pixels one frame drops are born
  together and shrink together (it came out two big, four small). The Comet asked to "go tiny like train" picks an
  emitter by how far behind the head a pixel drops, each starting it as small and living as little as one dropped
  that much earlier: the taper is by distance.
- **A still at 30 frames a second is not the game**: gunFx steps once a rendered frame, so ror's default 30 drops a
  fast gun's trail twice as far apart as the game would. Render stills with `--fps 60`.
- **A bench never shares the game's part pool**: `motorParts` gives another template only parts that are parked, so
  a shotgun bench's five-part bullets in flight would hold the 256 and leave the game's guns nothing to draw.
- **Measured at four miniguns** (ree `--profile boundary`): all of gunFx is 5.2 ms of engine calls a second, the
  Comet's trail 0.6 of it (the attachment's move and `Emit(1)` a pixel); a bullet is one part, half the dart's.
- **ror shows a bullet only side-on**: from behind the row (the shooter's view) the muzzle flashes cover it. The
  preview stacks the lanes one over another for a side camera, and holds every lane 22 studs out for a still (stop
  calling `gunFx.Step` and the bullets stay where they are).

## 35. Kill All The Monsters: the feet (built 2026-11-21 from section 30, unjudged, unplayed)

Footsteps, takeoffs and touchdowns for every character, in the lobby and the arena:
`src/Global/Client/Utils/stepFx.luau`, called by `FootstepsController` at the moments it already plays a step's sound.
Templates `ReplicatedStorage.Effects.StepFx` (pasted into BOTH places), sources, the table of what each moment draws
and every number in `Assets/effects/steps/` (its README). No sprite was drawn: the pistol kit's five. No bench.

- **The floor is what is shown**: dust, pixels, rings and bricks all take the colour of the part stood on (dust 35%
  toward white, light 20%), so a step on sand and one on grass differ with no data.
- **Three sizes of one idea**: a step is a puff and maybe a pixel, kicked back under the foot that pushed (it is seen
  a few times a second on every body, so it only says the foot pushed off); a takeoff is a thin ring, dust pushed
  out, pixels pulled up after the body; a touchdown is the one that is big (a fat shock born white-hot, a late wider
  ring, rolling dust, pixels, 2 or 3 bricks).
- **How hard a landing was is how far it came down**: the root's highest point since it left the floor, less where
  it lands. Velocity was tried first and dropped: its own is already zero by the time the state says Landed, and
  another player's is not what replicates. Time in the air does not say it either: a jump on the flat is in the air
  longer than a 20 stud drop and lands at half the speed. Under 1.2 studs (a stair, a state flicker) it is a step.
- **The floor is what the body collides with** (`RespectCanCollide` on the footstep ray). The user: "the bricks
  don't come out on landing sometimes". GrassLands lays invisible walk-through `SurfPatch` textures, grass tufts
  and flowers on its floor; the ray stopped on them, so over a patch nothing was drawn (an invisible floor draws
  nothing) and over a tuft it was drawn on the tuft. The step's sound read its material off the same wrong part.
- **Which foot is on the clip**: the game's walk clips' `Footstep` markers carry `Left` / `Right`, and the marker
  signal hands the value over. Without one (a backpedal steps on learned times, another clip) it is the lower foot.
- **A landing or a skid that "sometimes" does not come out is the trigger, not the effect** (two rounds lost to
  it). A soak in ree (450 landings through `stepFx.Land`) threw bricks every time, so the misses were upstream:
  **the one the user was hitting, found by a probe printing each landing in their own play: the Humanoid says
  Landed while the root is still 1.1 studs over where it rests, a tenth of a stud past the floor ray, so neither
  the sound nor the effect had a floor (a landing's ray reaches 3 studs further)**; also a jump onto a ledge as
  high as it went measured no drop and was drawn as a step (a jump now always lands as one); a body on an edge has its root's centre past it, so the ray under it found nothing (a ball as wide as the
  body is cast on a miss); an invisible floor drew nothing (the floor seen within 4 studs under it is used); and
  Jumping straight to Running was not a landing. For the skid: A then D overlap or leave a gap, so the direction
  passes through nothing and the body has slowed by the time the new way arrives; the old way and its speed are
  kept from the moment it is let go, for 0.3 s. Soak the effect module first, then suspect the trigger, and put
  a probe in the user's hands at the first "sometimes": a throwaway LocalScript wrapping the module's functions and
  printing one line an event, which they play and paste back (Tripwire could not start a playtest of its own).
- **A hard turn throws the floor the way the body WAS going** (asked for: "I do so much force by changing
  directions this fast"): told to go more than about 70 degrees off a way it was going at over 5 studs a second,
  dust and pixels leave low in a fan along the old way, more of them the nearer the turn is to straight back.
- **Dust along a floor is aimed puff by puff**: an emitter's spread is a cone, never a disc, so each puff's
  attachment is turned to its own direction round the feet, evenly spaced from a random start (also why they never
  clump on one side).
- **The pieces' modules moved for it**: `motorParts`, `thrownPieces` (`src/Global/Client/Utils`) and `sightCast`
  (`GlobalShared.Utils`) are global now, since the lobby throws bricks too. The lobby has no `Workspace.Arena`: its
  pieces land on `Workspace.Lobby`.
- **Budget** (ree, 12 runners and 6 bodies jumping without rest): stepFx 0.83 ms of engine calls a second, its
  pieces 0.43. 6 steps and 4 bursts a frame, steps within 80 studs, 24 pieces.
- **Not seen in game yet**: any of it (the templates are not in either place until `step_effects.luau` is pasted);
  the skid, the foot's side and a remote player's landing in play (a Studio probe ran but its output was lost
  under the asset-permission flood in the log).

## 36. Kill All The Monsters: NUKE ALL and HEAL ALL (built 2026-11-21 from section 30, unjudged, unplayed)

The two bought items: `src/Game/Client/Utils/nukeFx.luau` and `healFx.luau`, fired by `ItemsController` off
`Game.NukedAll` / `Game.HealedAll`, with the squad's banner in `HudController/Announce.luau`. Templates
`ReplicatedStorage.Effects.NukeFx` and `.HealFx`, sources, the tables of what each moment draws and every number in
`Assets/effects/items/` (its README). No sprite was drawn: the pistol kit's five.

- **A paid moment has to last.** Every body dying on one frame is one flash and an empty arena, and the bursts' cap a
  frame (6) would draw six of 255. The server kills along a front rolling out from the buyer
  (`EnemiesCore.NUKE_SPEED`, `NUKE_SECONDS`: 110 studs a second for 1.1 s, then whatever is left), and the client
  draws that front from the same two numbers, so the crowd comes apart outward over a second, each body as the ring
  reaches it, with the kills' own sounds rolling out with it. The bodies next to the buyer still die on the next step.
- **The effect is the hitbox again** (section 33): the front's points are put on the floor that is there by a ray
  each, so nothing is drawn over a drop or past the map's edge. A dozen rays a frame for a second.
- **A mushroom in pixels is two bursts**: a stalk thrown straight up and held by Drag (its fastest pixels stop
  `speed / (drag * ln 2)` up), and a head set off where they stop, a beat later, spilling sideways and sinking, with a
  flat halo ring. From 70 studs it is what says "nuke"; from under it, it is a column.
- **Gold held too long over a sky is lemon yellow.** The cloud is gold for its first tenth, then orange, cooling to a
  dark ember: the cooling is also what makes it read as fire going out rather than a light switched off.
- **A heal is on the body** (the rule from Last Wave): rings climbing it and pixels floating off it, all riding the
  body (`LockedToPart`), so a runner keeps them. Only a pool of light and one ring touch the floor. The buyer alone
  throws a wide ring out, which says who cast it.
- **Green half-added over blue is aqua.** The HUD's green (51, 217, 128) drew turquoise on a blue shirt and sky;
  (60, 230, 90) with a deeper (30, 205, 60) for solid shapes reads green.
- **The world is washed, not the screen**: a ColorCorrectionEffect (white-gold for the blast, pale green for the heal),
  full on its first frame and gone in half a second, leaves the HUD and the banner readable through the flash.
- **A banner that fades in has a grey first frame**: its white flash was drawn at the group's 20% and read as fog,
  and still did with a 0.05 s fade (a frame is a third of that). It is never faded in: solid on its first frame, only
  its size settles.
- **A piece driven by the HUD's clock holds its own time still when it is idle**: the clock also runs for other
  pieces (a prompted item breathes every frame), so the banner's elapsed time is a `derive` clamped at its length,
  and nothing under it is worked out again while no banner is up.
- **Measured** (`preview_items.luau` with `Storm`, a nuke set off again the moment its front stops, timed in the
  emulator): nukeFx 115 us a frame on average while a front rolls, 327 us on the frame of the blast, 64 bricks. It
  runs for 1.1 s a purchase. The front's three emitters and the brick ranges are read once a frame, not once a point.
- **Not seen in game yet**: any of it (the templates are not in the place until `item_effects.luau` is pasted); the
  rolling kills on the real rigs and how their sounds stack over 1.1 s; the wash under the place's own bloom; the
  shake's size; the sounds, which wait for a listening round (`Assets/sounds/Review/Items`).

## 37. Kill All The Monsters: the Human's abilities (built 2026-11-21 from section 30, unjudged, unplayed)

Decoy, Foam Cannon and Orbital Cannon: `src/Game/Client/Utils/decoyFx.luau`, `foamFx.luau`, `orbitalFx.luau`, said
when and stepped by each ability's kind (`AbilityController/Kinds/`). Templates `ReplicatedStorage.Effects.HumanFx`, sources, what each template is
for and every number in `Assets/effects/abilities/` (its README). No sprite was drawn: the pistol kit's five. No bench.

- **Three hues, one a gadget**: the decoy a squeaky toy's pink, the foam cream (pale light, so the blocks and the
  blobs carry it), the cannon white-hot in the mark's red. Agent's picks, each one `kit` constant.
- **The beam is square**, as every ring here is: two 1 stud Neon cubes under Brick meshes (white core, see-through
  red round it), stretched to 700 studs through `Scale.Y` and widened through `Scale.X` / `Scale.Z`, so it lands 2.3
  times as wide and is down to size in a fifth of a second, shivers while it burns and thins to a line as it ends,
  with no Size write. From 150 studs it still reads as a column to the sky.
- **A steady layer is counted against the frame's length** (`owed`): sparks, pixels up the beam and bricks are rates
  a second with the remainder carried, so the burn is the same at 30 and 144 frames a second.
- **What the beam leaves is paint, not light**: an ember lying flat at `LightEmission` 1 was invisible on sand
  (additive over a bright floor is white). At 0.25, bigger and nearly opaque, it shows as a red trail.
- **Foam is blocks that push out of the body**: each starts on the body's middle and goes out to its place past it
  and back, one after another, round the body and up it. They follow it when it is shoved (written only when its
  ground CFrame changes), are thrown hard when it dies and dropped when the foam lets go.
- **A foamed body's tint is its own Highlight** (`EnemiesController.SetStiff`): the fill takes the foam's colour and
  rests at 0.35 instead of 1, a hit still flashes it to solid, its clips stop and it keeps the way it faced. Nothing
  adds a Highlight.
- **The doll is the thrower's avatar, copied on each client**: every script, tool and sound taken out, every part
  anchored and out of every query, the Humanoid kept only because clothes are drawn through it. Its size is written
  part by part (Size, and a hat's mesh Scale) only while it changes; standing still it is one `BulkMoveTo` a frame.
  `Model:ScaleTo` is not in ror's docs, so it is not used.
- **A copied avatar keeps its own Material and Reflectance**: the doll was repainted as an inflatable (SmoothPlastic,
  a little Reflectance) and its face came out black. A dynamic head's face is a texture the engine paints onto the
  skin through the Humanoid, and it stops once the part is not as the avatar loaded it. Only the block doll wears the
  inflatable's skin now. Reasoned from the avatar's parts (read through Open Cloud), not yet seen in play.
- **A blow is drawn as wide as it reaches** (`DecoyBlast`): the doll's pop struck 12 studs round it and drew a 9 stud
  ring at its chest, so it read as doing nothing. Now a fat square shock runs out across the floor to the reach in a
  quarter of its life and holds there, with a pool of light, a late echo, a short pillar and dust; the doll swells and
  shakes for its last half second (its time is known on the client, its blows are not), and the views near it shake.
  The rings are baked to `BLAST_RADIUS` in the generator, which must follow the Decoy's `BlastRadius` in the data.
- **The caster draws their own spray and beam ahead of the server**, from their own aim: the beam by the same
  `AbilitiesCore.Chase` the server steps, pulled toward the server's word 1.5 times a second.
- **ror**: `ROR_REE` wants a folder holding `target/release/ree`; a link to the installed binary there is enough.
  A preview that calls an effect with its own clock cannot be shifted with a negative start time: give the scene a
  shorter wind-up instead (`Target`, `Burn`, `Pop`).
- **Seen in ror only**: the beam's four beats, the foam setting, shattering and crumbling, the doll thrown, struck
  and popped, all on stand-in bodies and the block doll. **Not seen**: a real avatar's copy (clothes, hats, layered
  pieces), the foam tint on the real rigs, anything under the place's bloom, and none of it in play.
- **Budget** (ree `--profile boundary`, engine calls a second): Orbital 2.1 ms through 110 bodies, Foam 0.8 ms on 18,
  Decoy 2.1 ms a doll (its README has the split). What the cleanup pass found: the beam cast a ray at the floor
  every frame, standing still or not (now once it has moved half a stud), and wrote its light's Brightness every
  frame (now only while it changes); the three modules each carried a copy of the same clone-and-emit helpers (now
  `Utils/burstLayers`); the controller polled for its own character id (now read off the server's State event).
  Left alone: the doll's `BulkMoveTo` a frame while it sways (0.02 ms a frame a doll). The sounds are named (`Sounds.Abilities.*`) and silent until takes are picked.

## 38. Kill All The Monsters: a bought Gold pack (built 2026-11-21 from sections 30 and 36, unjudged, unplayed)

The two Robux Gold packs: `src/Game/Client/Utils/goldFx.luau` on the buyer (fired by `ItemsController` off
`Game.GoldBought`), the pack's coins in `CoinsController` on `Client/Utils/coinFlight.luau`'s `Shower`, the stamp and
the strike in `HudController/Hotbar.luau`. Templates `ReplicatedStorage.Effects.GoldFx`, sources, the table of what
each moment draws and every number in `Assets/effects/items/` (its README). No sprite was drawn. No bench: the
console's `goldpack <amount>` runs the server's grant.

- **A bought currency is paid in, not set.** The Gold is on the server at once, and the counter is held back
  (`CoinsController.PendingGold`, the kill coins' own mechanism) while the pack's coins fly out of the buyer and come
  home one at a time, so the number climbs in ticks with the coin sound's chain. UI.md 5j's five rules, in the world.
- **A show with a sound baked to it flies on a clock, not on physics.** The kill coin's flight (drag, a magnet,
  wherever the taker is this frame) lands when it lands. The pack's coins are closed form: each is told when it lands
  before it is thrown (`CoinFlight.ThrowShower`: 0.62 s to 1.5 s, the gaps closing), is thrown `1 - e^(-7t)` of its
  reach, sinks slowly while it hangs and is pulled home down a cubic over its last 0.26 to 0.36 s (hang 0.4 studs a
  second, pull up to 84 for the small pack and 141 for the big one: `tools/lune/coins.luau`). So the last coin, the HUD's strike, the burst's second beat and the
  cue's closing hit are one frame at any frame rate.
- **It rides the buyer.** Every place is from the chest, so a buyer who runs keeps their fountain and the landings
  keep their beats (`gold_walk`). In the world's frame a runner would leave the coins behind and the last ones would
  be late.
- **Two beats, the second smaller.** The burst is the purchase; the strike at 1.5 s is the last coin going in. Between
  them only the coins move.
- **The squad sees a jackpot, not the payout.** Coins are the earner's own, so other clients get the burst, the
  fountain of pixels and the gold bricks bouncing out, and hear the cue from where the buyer stands.
- **One throw, three callers.** The whole throw (how many, how far, who lands when) is `CoinFlight.ThrowShower`,
  pure, so the game, the ror preview and the lune check fly the same coins; a copy of its numbers in a preview goes
  stale the first time one is tuned.
- **Not seen in game yet**: any of it. In ror the first frame's pool of light and blink of a PointLight white out the
  sand round the buyer for one frame; if that is too much under the place's bloom, `Wash` and `LIGHT_BRIGHTNESS` are
  the two numbers. The game's coins (the mesh, their trails) were stood in for by plain discs.

## 39. Kill All The Monsters: an upgrade taken, on the body (built 2026-11-21 from section 30, unjudged, unplayed)

The user: on every upgrade picked, after the UI disappears, the player's body should show a buff, a level-up.
`src/Game/Client/Utils/upgradeFx.luau`, said and stepped by `UpgradePickController`. Templates
`ReplicatedStorage.Effects.UpgradeFx`, sources, the table of what each beat draws and every number in
`Assets/effects/upgrade/` (its README). No sprite was drawn: the pistol kit's five. No bench: the `row` preview stands
the six rarities.

- **The card's rarity is the colour**: one template Folder a rarity, coloured in the generator (white-hot, a light, the
  card's colour, a deeper one for the half-lit solid shapes), never recoloured in code. A rarer card also throws more
  pixels, 16% more a step (a Mythic 1.8 times a Common's).
- **The colours are `Theme.Rarities`** (2026-11-23, when every rarity moved to one ladder and Uncommon was added): a
  new colour's shades are worked out (white-hot 88% to white, light 42%, deep at HSV saturation x1.25 and value x0.92,
  which gives Rare's hand-picked deep back within 5), not picked by eye. Common is the designer's grey, so its show
  reads white: it is the plainest on purpose.
- **After the screen, not under it**: the taker's own show starts when the curtain has gone (`Closing` to `Closed`), so
  its first frame is not dimmed. A run of hands shows once, in the rarest card taken. A teammate's starts as their
  PICKING tag goes, which the server sends at the same moment (`UpgradesCore.SHOW_SECONDS` after the pick).
- **A level climbs**: three fat square rings run up the body one after another through a column of pixels pulled up
  round it, and the halo pops over the head as the last ring gets there (0.54 s). The HEALTH level is one ring and a
  fountain: the two read as one family with different shapes.
- **Pulled up, held close**: pixels thrown out low then lifted (Lift 20 over Drag 3) stand as a column only if their
  sideways speed stops near the body. 9 studs a second stops 4 studs out (`speed / (drag ln 2)`); the first draft's 17
  would have stopped 8 out.
- **Its sound is its beats**: `Upgrades/LevelUp` (Sounds.md 8) is a zap a ring and a hit on the halo, baked to
  `CROWN_AT`: move the halo and the cue is rebuilt (`Assets/sounds/Review/UpgradeBody`, `CROWN_MS`).
- **What the cleanup pass found**: the generator carried its own copy of the item kit's glowing pixels to ride the
  body; `glow_pixels` takes `locked` now, and every kit built from it comes out byte-identical. A burst kept its end
  time beside its start; it is worked out from the start. Not worth changing: a cast finds its layers by name (13
  lookups at most four times a wave), and `Step` is one length check a frame while nothing is up.
- **Not seen in game yet**: any of it (the templates are not in the place until `upgrade_effects.luau` is pasted);
  the hues under the place's bloom; first person, where only the floor ring, the column and the spout are in view.

## 40. Kill All The Monsters: the Skeleton T-Rex (built 2026-11-24 from section 30, seen in ror on the real rig, unplayed)

Every effect of the boss: `src/Game/Client/Utils/trexFx.luau`, said when and where by `BossController` (the fight)
and `BossIntroController` (its intro), off the body's own bones. Templates `ReplicatedStorage.Effects.TRexFx`, sources,
the table of what each move draws and every number in `Assets/effects/trex/` (its README). No sprite was drawn: the
pistol kit's five. It replaced ForceField shells (the roar, the rise, the shield breaking, the fall), Neon slabs for the
crack, plain Neon spines, and footsteps borrowed from `stepFx` and `telegraphFx`. **Watch:**
`Assets/effects/trex/preview/trex_all.mp4`.

- **A boss can be previewed on its real rig and clips.** Fetch the uploaded model, its meshes and its clips with
  Tripwire's `download_asset`, point each MeshPart's `MeshContent` at its local file (a script cannot write `MeshId`,
  so the file is rewritten), and register each KeyframeSequence in the harness. ree plays skinned meshes and their
  clips, and `TransformedWorldCFrame` on the bones is what the game reads, so effects land on the jaw, the toes and the
  tail tip where they will in play. The kit's README has the steps.
- **`burstLayers` copies all run at the match's time scale, which the boss intro holds at 0**: an effect thrown through
  `burstLayers.Clone` in the intro hangs frozen in the air. `trexFx` clones its own and runs on a clock BossController
  keeps: the fight's (`EnemyClock`, so a freeze holds it), real time while `BossIntroController.IsPlaying()`. **Not
  `TimeCore.IsCutscene`: only the server sets it.** Clients are sent the time scale (0), never the flag, so on a client
  it is always false; the first build read it and the user saw every intro effect hang paused. A client asks what it
  plays itself.
- **A big ring facing the camera reads as a door frame**: the floor cuts its bottom off and what is left stands on
  the ground like a gate (the shield's first halo and burst). **A ring standing across a bite reads as a pane of glass
  in front of the face.** Rings lie flat: on the floor, or level at the jaws or the bubble's middle. The one standing
  ring kept is the roar's, small, thin and see-through, so many of them in a row read as sound and not as a tunnel.
- **Dust pulled toward white vanishes on sand.** The floor's dust is pulled toward an earth midtone instead (150, 135,
  115) by 0.35: darker than sand, paler than grass, readable on both. Pixels and bricks keep the floor's own colour.
- **Additive pools, blooms and a screen tint on one frame white out the view.** At the rise and the fall each was
  right alone and together the frame went white. Pools and blooms start at 0.6 see-through in the glow green (not the
  white-hot), blooms are 22 to 40 studs, and the screen tint is 0.2 to 0.4 at the biggest moments only.
- **The body's moves carry its weight, not more light**: footfalls throw the floor (a ring of its light, dust rolled out
  low, bricks), the run trails dust, the skid throws it ahead. Green light is kept for what the T-Rex does with its
  power (the bite, the stamps, the spines, the dive, the roar, the shield, its soul).
- **A wave rolling out along the floor is the hitbox drawn twice**: the Quake's finisher wave is thrown with the
  attack's own `FinisherRadius` and `FinisherSpeed`, so it runs with the warning's ring. Its points are put on the floor
  that is there by a ray each, at most 14 a frame.
- **Not seen in game yet**: any of it (the templates are not in the place until `trex_effects.luau` is pasted); the
  green on the real maps under the place's bloom; the shield's ForceField bubble with the new rim and hits (ror draws
  ForceField faintly); the shake with the effects; a guard's beam motes from a player's distance.

### Second round (2026-11-24): "almost all reusing things we already did"

The user's asks: spines shaped like the ones on its back, debris like a crater of stud plates (Ballarc's
`RockLibrary`, on Motor6D parts instead of bones), a shake by how near the player is, a 2D maw on the bite like
Warwick's in League, Quake shocks that grow to the last, the intro's effects not paused.

- **A move needs one shape of its own, not only the kit's.** Rings, pixels and dust on every move read as the same
  effect recoloured. The bite got a maw, the spines a body (a neon pyramid on a bone root: four CornerWedgeParts, each
  a quarter turn round the axis, since a CornerWedge's point stands over its +X +Y -Z corner), the floor a crater.
- **The floor breaking is the weight.** `GlobalClient/Utils/brokenFloor` pushes stud plates of the floor up out of it,
  stands them, then sinks them slowly. It is Ballarc's and Aeternum's RockLibrary Crater on `motorParts`: no bones, no
  physics, nothing cloned per plate, one floor ray each, one pool (320), its own clock like `thrownPieces`. A crack
  pushes one up either side of each step; a wave lifts one where it passes.
- **A crater's pieces stand nearly upright, the inner ring the biggest** (Aeternum's `Crater`: each rock looks at a
  point a third of the ring's radius over the middle, so it leans back about 18 degrees; three rings at 7, 14 and 21
  studs for its biggest smash, 12, 18 and 21 rocks, each ring a little smaller; up in 0.25 s with a back-out, standing
  2.5 to 4.5 s, a slow sine down). The first build tilted thin plates 12 to 57 degrees with their outer edge up: the
  user saw them "almost full horizontal, their tilt too much inwards". Then chunky blocks half buried read flat again (a
  brick and a half tall, most of it under the floor). Then one-brick-thick stud plates stood tall but read as slabs
  beside Aeternum's rocks, and so did fixed chunks three quarters as deep as wide (the user, 2026-11-25): Aeternum's
  thickness is not one proportion. Each of its rocks draws width, depth and height on their own (4-8, 3-6, 3-6 times its
  size), so many come out as deep as wide, and 0 to 4 smaller ones (3-5, 2-3 tall, 2-4 deep) are welded on, off its
  middle by -1, 0 or 1 plus 0.2 along each world axis, turned with it: a ring of fat clumps, not a fence. What works
  here: the same draws, the nearest of a spread of stud chunk templates stood (six widths in four shapes: a Size write
  rebuilds the scene, performance/07), the clump's pieces on the main one's rest and sinking with it, their studs turned
  to that point (`lookAt` then a quarter turn about X, so +Y faces it), their middle 0.3 of their height over the floor
  less 0.2 of their depth (leaning back lifts the front foot), the back smooth (inlets read as holes from outside the
  ring), 6 + 0.85 a stud of radius a ring, one ring every 7 studs, each ring rising as the shock passes it (70 studs a
  second).
- **A maw is a 3D jaw in the biter's frame, not a sprite.** Two rows of fangs facing the camera lost where it bites
  (the user); laid flat in the world a sprite vanishes edge-on. Ballarc's Greatshield Jaws are the model, made thinner
  and in this kit's look: an upper and a lower jaw, each a U of flat fangs (two thin neon WedgeParts back to back, a
  triangle given a little depth) round its hinge, pointing at the other jaw and interlocked shut, the canines biggest a
  little back from the front. Hinged behind where the bite lands, turned the way the body faces, swung about the hinge
  (the lower jaw 0.6 of the upper's 44 degrees): opening wider, drawn back 2.5 studs, thrown forward with a cubic snap
  shut on the bite, white-hot for 0.07 s, bitten 5 degrees through and chewed back, then letting go as it fades. Held
  still while the head swings down onto it, its front teeth at the snout's reach (19 studs out and 5 up in the fight,
  12 and 7 in the intro, where the head is still raised when it opens). 38 parts taken once and kept; colour and
  see-through written only when they change.
- **A sequence's beats grow to the last.** The Quake's three stamps are 0.75, 1.05 and 1.5 of the Stomp: rings and
  light grow by the size, everything thrown goes that much faster and the square root of it bigger, counts and craters
  with it. A grown template is a second copy made once (`placeSized`), since an emitter's sequences apply to particles
  already alive.
- **A shake is felt by the player's body, not the camera, and falls off steeply**: in full within 14 studs, then the
  square of what is left of the way to 120. The biggest moments also kick the view down and aside on a slow, heavy
  recoil spring (frequency 14, damping 0.5), 0.22 to 0.8 studs at peak against the guns' 0.12 to 0.35; a spine sticking
  near the player and a wave rolling under its feet each land one of their own.
- **ror draws a `motorParts` piece for one frame where nothing is**, about 20 studs over its place: the video blends
  between the recording's rounded keys, park to place (section 25). The user saw them as "parts flying around snapping
  in a lot of places". The game has none; `fix_playback.py` takes them out of a preview, and `preview.sh <move>`'s
  `sound.mp4` comes out with it applied.
- **The fall breaks no floor** (the user, 2026-11-25: "remove the debris that come out from the ground", asked which:
  the crater ring only). The pile lands with its bricks, bones, flash and wave on a flat floor.
- **The shield is judged with its guards** (`preview_shield.sh`): the real Fossil Guard rig dropping in, beams to the
  T-Rex's chest, the pistol ringing off the bubble, each guard shot dead and ragdolled, the shatter. **The beam snap
  is owed**: a guard's kill reaches the client before the boss's shorter guard list, so `setBeams` finds the guard's
  row already gone and skips its burst and `BeamSnap`; every beam just goes dark. Taking the burst's place from the
  beam's own start (`entry.From.WorldPosition`) would fix it.

### The dodge pass (2026-11-25): the dive's dart, and previews that judge a hit

The dive came up on its head, behind a strafing player, who ran out of it without looking; now it surfaces ahead of
them (PlanBosses.md, "Every warning is a dodge"). That made a new moment, built from the kit's own pieces:

- **A warning that appears away from its cause needs a line to it.** The circle now shows 20 studs ahead of where the
  crack caught up. Shown alone it reads as random; the crack DARTS on to it in 0.2 s (`EBossMoves.Dart`,
  `BossController.onDart`), heaving the floor every second step (`trexFx.Burrow`, against every third in the chase),
  with a jolt where it lands. The floor under the circle only starts heaving (`onSurface`) once the dart arrives, so
  the two read as one push, not two effects at once.
- **A hit from under the floor throws the player** (up 48, out 26, `EnemyAttacksService`'s dive knock, through the
  charge's `Bosses.Knocked`): a blow that leaves them standing reads as a miss.

Previews that show whether a move hits (`Assets/effects/trex/preview_dodge.sh`, README):

- **Judge a dodge with the warnings drawn by the real `TelegraphController`** (`Context.Warnings`: it bakes its own nav
  grid from the preview's `Arena`, and the telegraph kit's stubs and turned PNGs carry over), and a stand-in player who
  goes red and is thrown exactly when the server's rule says so: `TelegraphCore.Distance` for a slam, BossService's
  ram mirrored for a charge. A before and after then shows the change itself, not a description of it.
- **Read the after side from the data** (`Data/Enemies/TRex`, `BossesCore.WindupTempo`), and keep only the before
  side's old numbers as named constants: a preview with its numbers typed in goes stale on the next tuning.
- **A nav bake films an empty floor**: the bake takes about 0.4 s of the recording. Bake before anything is put up,
  print a marker (`READY`) and cut the clip from its time in `record/events.json`.
- **Requiring a Shared Core in a preview pulls its requires in**: `TelegraphCore` needs `ArenaCore`, which needs
  `Packages`; every scene of `preview.sh` failed on it until the mount was added. Read `record/events.json` for an
  error after any change to a preview's requires: a scene that fails still renders a video of an empty floor.
- **A UI sound in a preview is logged at the camera** (`SND flat|UI|Hurt|<eye>`): `mix_sounds.py` fades a flat sound
  by its distance to the camera, and the game plays UI sounds at full volume.

## 41. Kill All The Monsters: a boss under fire (built 2026-11-25, seen in ror, played in Studio by script only)

The user, on Survive a Million Monkeys' bosses: no white flash on hit (a faint one at most), no last-few outline, no
body jolt on each shot; only a bright light where the bullets land, so the animations read and the giant feels
heavy. What was built, all on a boss only (`EnemiesController.Bosses`):

| Moment | What it shows | Where |
| --- | --- | --- |
| A bullet lands | a soft white bloom in a warm halo, a white-hot pixel, a faint square ring, sparks and skin pixels spat back toward the gun, a chip or two; sized by the bullet's damage, never the body | `EnemyImpacts.EmitBossHit`, called by gunFx and tracers as the bullet arrives; template `EnemyFx.BossHit` |
| The server's word on a blow | a faint tint (fill 0.8), no flinch, no burst on the trunk; its number thrown within 3 studs of where the player's last bullet went in | `EnemiesController.onDamaged`, `WeaponController.BossContact`, `DamageNumbersController` |
| A quarter of its health gone (the bar's segments) | the full white flash, bone bursting off at the hits (`trexFx.Shatter`), its cry, the view shaken, and the body rearing: hips, neck and head thrown up and away from the shots, jaws open, the tail lashing, legs untouched | `BossController.hurt`, `poseHurts` |
| Its fall | everything it had (the full flash, the overkill burst, the bones, the death clip), now in slow motion for everybody: 0.25 speed, held 0.5 s, back over 0.6 s | `TimeService.SlowMotion` from `BossService` on `OnEnemyDied` |

What it rests on:

- **A giant moved by every bullet reads as weightless.** Its reaction is saved for milestones the players earn (the
  quarters), where it is big: one full flash after a hundred faint ones hits harder than a hundred full ones.
- **The light goes where the bullet went in, not on the body's middle.** A long body is shot far from its trunk (the
  head, the neck): the old burst came off the trunk's chest whatever was hit. The client already has the contact
  point (the tracer's end), so the light is on the bullet with no round trip.
- **A light sized by the body is wrong on a giant**: the enemy burst scales with height (3x on the T-Rex, 6 to 9
  bricks a bullet), which read as the boss being chipped apart. A boss's blow is sized by the bullet.
- **A pose written over a clip is written after the Animator, every frame, from what the clip gave**: PreSimulation
  (the Animator has posed the rig), base times the turn, and a bone no clip keys starts from the pose under the last
  write, or the turn adds up frame on frame.
- **Numbers on a body thrown across it**, not stacked on one point: within the body's width for an enemy, round the
  hits for a boss (SAMM's look).

- **Judge it before and after, side by side**: `Assets/effects/trex/preview_hits.sh` films the same fight both ways
  (the controllers' numbers copied into the scene per mode), damage numbers included, and a sound review lays each
  candidate on the After film through `mix_sounds.py --extra` without filming again (`Assets/sounds/Review/BossHits`).
  How the numbers get into a ror film is section 25.

## 42. Kill All The Monsters: a downed body's pile of bricks (built 2026-11-26, seen in ror, unplayed)

`src/Game/Client/Utils/reviveFx.luau`'s `Crumble`; the kit and its renders are `Assets/effects/death` (its README).

- **Bricks thrown AT a pile need a spot each** (`Spill`, the T-Rex spitting an eaten body back out, 2026-11-27).
  `Crumble`'s bricks start spread over a body and fly apart, so few come down on each other. Thrown from one mouth
  at random points within 1.8 studs, a quarter settled stacked, in towers up to 7 bricks tall ("one stacked on top
  of another making a tower"): a brick with no free floor within `SPACE_SEARCH` goes on top of what is there, and
  the next one on top of that. Now each brick is aimed at its own seed of a sunflower disc (2.3 square studs of
  floor a brick, shuffled so no part's bricks ring another's) and thrown short by what its two bounces carry it
  (0.18 s of its speed across the floor; without, the pile lay 2.4 studs past its middle). Measured with the
  module itself in ree, the bricks' rest heights read after 2.5 s
  (`performance/optimization-2026-11-26/harness/spill.luau`, `runfx.sh` with the Controllers folder mounted too):
  none stacked over 12 runs, with 34 bricks and with 91.

- **What a body wears is not its colour.** A Shirt, Pants, T-shirt or face is an image drawn over the part, and an
  accessory's mesh texture hides its part's Color. Bricks coloured by `Part.Color` alone came out skin and grey under a
  blue shirt. Each brick now carries its own window of every image on its faces: one Decal a face and layer, with
  `UVScale` the window's size and `UVOffset` its corner, both as shares of the whole image (the image is sampled at
  face uv * UVScale + UVOffset). The classic template's rectangles for each R6 face are in the module; a face inside the
  part shows the nearest side's window, so a brick from inside a sleeve is the sleeve's colour. An accessory's texture
  has no layout to cut by: a random patch of it. A Decal over a Studs face hides its studs.
- **A Decal on a Top face is turned half round** from the template's Up rectangle (front edge at the bottom). The window
  lands in the right place and only the print within it turns. `check_clothing.sh` renders a labelled test shirt cut
  into bricks from each side to check any change to the windows. ror drew no clothes on the reference body there, so
  the labels are the check.
- **Debris, not a heap of ghosts.** Thrown straight off the body's middle, the torso's bricks only went left and right,
  and bricks resting where they landed sat inside each other. Each brick is now thrown any way across the floor
  (leaning out), tumbles about one axis, bounces twice as `thrownPieces` does, then rolls flat onto its studs keeping
  its yaw and slides to the nearest free floor (rings round where it came down, the first spot facing out of the pile;
  footprints tested by separating axes). With nothing free near, it stacks: small heaps where the pile is dense.
- **A floor looked for once is wrong by the time the brick lands.** Looked for at the top of its throw, a brick that
  then flew off a ledge lay at the ledge's height in the air, and the slide to a free spot never asked. A falling brick
  now looks again every half stud it moves across and right under it as it touches (off an edge it falls on, onto a
  step it stands on), from 1.2 studs over itself so a deck over it is never taken for its floor; it slides only to a
  spot on the same floor with nothing between (`preview_step.sh`).
- **Born white-hot**: Neon white for 0.06 s, then cooling over 0.16 s. A slower cool read as washed out, not hot.
- **Cost** (ree, a body with two big accessories: 68 bricks, 370 decals): the crumble's frame 1.7 ms, then 0.12 ms a
  frame (worst 0.39 ms) while it lands and settles. The free-spot search is the worst frame: no table built per test,
  each resting brick's footprint kept from when it settled.

## 43. Kill All The Monsters: the Spider Queen (built 2026-11-27 from sections 30 and 40, seen in ror on the real rig, unplayed)

Every effect of the boss: `src/Global/Client/Utils/spiderFx.luau`, said when and where by `BossController/Spider.luau`
and `BossIntroController`. Templates `ReplicatedStorage.Effects.SpiderFx`, sources, the table of what each move draws
and every number in `Assets/effects/spider/` (its README). It replaced placeholders built in code (stock sparkle and
smoke textures, plain Neon slabs, a bare Beam) and the T-Rex's green stamps, waves and bursts under a red spider.
**Watch:** `Assets/effects/spider/preview/spider_all.mp4`.

- **A second boss is a second light, not the first one's kit.** The T-Rex's floor templates carry its green (pool,
  heart, shock, pillar), so a red body landing in green read as two bosses. What is shared is what has no colour of
  its own: `brokenFloor`, `thrownPieces`, `motorParts`, the generator's floor dust, floor pixels, bone flecks, rubble
  and bone pieces (`make_spider_effects_rbxmx.py` imports them from the T-Rex's).
- **Two lights in one kit, split by what makes them**: red for blades and weight, white silk for the spinnerets. A
  layer is one or the other; the only place both show is a sac (red inside, silk round it).
- **Its shapes are its own**: the slash and the crack (blades), a star of cracks with a crown of chunks (a stab), a
  crack out of every foot (a landing), the orb web (the patch), the wound strand (the line and a sac's strings). Rings
  and pixels alone would have been the T-Rex recoloured (section 40, second round).
- **A line of Neon on the floor is a placeholder, however it is cut up.** The first crack was six jagged neon strips
  cooling from white to an ember: the user, of the render: "the red lines on the floor look cheap", "you still have
  the placeholder effects". A cut in the floor is the T-Rex's crack in this kit's light: glowing SQUARES lying on the
  floor along the rake (the biggest where the blade bit, two sizes taking turns, laid over the 0.1 s the blade takes),
  pixels rising off them, and the floor's chunks pushed up either side, 2.1 studs out so the glow shows between the
  two rows (at 1.4 the chunks stood on it and hid it).
- **A swing is drawn by what the blade swept**: each frame of the chop a neon strip is laid between where the blade's
  edge was and where it is (its outer 0.6, on `motorParts`, the mesh's Scale), white-hot 0.05 s, red, gone in 0.24 s.
  It follows the clip exactly, at any tempo, with nothing authored; pixels alone along the edge read as a cloud left
  where the blade had been. Solid, it hid the head behind it: it starts 0.2 see-through.
- **"Underwhelming beside the T-Rex" was weight, not light**: what the first build lacked was what the T-Rex's
  landings have after the flash: a wave rolling out along the floor lifting chunks, and a crater. Both landings and
  the fall roll one now (`Front`, this kit's red).
- **Something laid appears along the thing that lays it.** The sacs and their lines were there in one frame. Now silk
  is spat at the body, each line is shot down to its sac's spot in 0.35 s (its far end eased from the body to the
  sac), the sac is kept unseen until the line reaches it and is there with a splat, and its strings are shot out to
  the floor one after another. The reveal runs on the game's clock, not the boss's timeline: its death clears the
  timeline, and a sac must not stay unseen.
- **A target has to answer every bullet**: a sac shot squirts back at the shooter and its strings twang (their width
  ringing down); shot open, its yolk goes up in a pillar and is splashed on the floor, and the strings whip back.
- **A point named on a bone is checked on the rig.** The glob left `Spinnerets`, 1.3 studs from the Tail bone; the
  clip's own spit point (`clips.json`, `spitFrom`) is the abdomen's tip, 3.9 along it. Read back in the preview
  (the clip's point put into the bone's frame), it is the data's now.
- **A ring facing the camera in the air is a box.** A 5 stud frame round a blade's glint hung in the sky like two UI
  buttons, a 17 stud one on the salute was a pane of glass in front of the body, a fat one round a popped sac a
  picture frame, a 4 stud one on the fangs a square round the mouth. Glints are a heart and a few sparks; rings lie
  on the floor or level through a body's middle (section 40 said this of big rings: it holds for small ones).
- **The patch is one flat particle with the patch's lifetime**: the web sprite thrown open in its first three frames
  (0.2, 1.08, 0.97, 1 of its size), held, faded in its last tenth. No instance a patch, nothing written a frame. It is
  emitted straight (`emitter:Emit`), not through `fxBudget`: it slows whoever stands in it, so like a ground warning
  it is drawn whatever the tier and wherever the camera looks.
- **White silk over a white pool is a sheet of paper.** The splat's fat white ring over its wash lay on the grass as a
  white rectangle; a thin ring and a wash at 0.78 see-through read as a splash.
- **Additive red on sand is white.** A stab's pool, a landing's eight foot glows and the fall's 52 stud pool each
  whited the floor out. Pools start 0.7 see-through or more, a glow under a gash is red from its first frame, and the
  fall's pool, bloom, heart and fat shock are two thirds of the T-Rex's (a fat ring 50 studs across is a band 5 thick).
- **A light is for a move that happens once.** One on every stab of eight strobed the body pink five times a second,
  and one a glob the same. It is kept for a cut, a landing and the fall.
- **Daze cubes in the body's own neon are lost against it**: red cubes round a head of red neon; spark yellow reads.
- **Something leaking out of a body starts over it, not in it**: the death's motes were thrown from the core, inside
  the rib cage, and nothing showed until they were started over the spine.
- **A rig after its death has no row to ask**: the body becomes a clip corpse and `GetModel` answers nil, so what
  rides a dying body is placed off the frame it died in and the clip's known heights (`Spider.luau`'s `DEATH_*`).
- **Read the clip's beats as numbers before placing an effect**: tip heights every 0.05 s out of the open Blender gave
  the cock's top (0.6 s), the chop (0.7 to 0.85), the rake (0.85 to 0.95), how long the blades stay in the floor
  (0.55 s) and when the belly lands in the death (2.4 s); each is one of `Spider.luau`'s Tune numbers.
- **ror and ree do not have the engine's one burst an emitter a frame** (section 6, "Never fire an emitter from two
  places in one frame"). The kit held one copy of each template, moved and fired for every foot, strip and point: in
  every preview all of them drew, and in the first playtest (the user, 2026-11-27) a group of four feet ticked under
  one, and the Cross's two blades cut the floor under one. Each template is now as many copies as one frame asks of
  it (the next copy not yet thrown from this frame, at most 24, all given back at the end of `Update`), and both kits
  share that in `Client/Utils/kitLayers`. **A preview cannot show this**: count the `place` calls a frame can make,
  per template, by reading the code.
  The T-Rex's kit had the same single copy and got the same fix (2026-11-27): a wave's points (up to 14 a frame),
  the crack's spokes, a volley's spine trails and landings, a skid's two feet, each guard's beam motes, the bubble's
  rim, the glint on both sockets, the neck's shake points, the eye streaks and everything breathed in were each thrown
  from one attachment moved several times a frame; and the bite re-aimed one attachment three times for its spray, its
  rings and its bar. The glare's two sockets keep copies of their own (their light is held on them).
- **A foot the IK takes back is put down where the clip left it.** At the intro's end every leg stepped: the feet had
  been planted before the body was put on its stage, and stepped home in turn as the clip handed over. `spiderLegs`
  now plants every foot under the body the frame its weight leaves 0.
- **`fxBudget` now needs `GraphicsQualityController`**: a preview mounts the death kit's stand-in
  (`Fx/GlobalClient/Controllers`); the T-Rex's `preview.sh` mounts it too now.
- **The intro's clip changed after its effects were made (2026-11-27), and the new beats had nothing**: the line
  running out and taking the weight, four blades flung at the sky, the screech itself, the blades stuck in the floor
  and wrenched out. Found by printing every tip's height a frame off the re-fetched clip (a `Context.Probe` stepper
  in the preview scene, removed after) and reading where feet leave and meet the floor, not by watching it.
- **Judge a cutscene's effects from its own shots**, one `ror video` a shot (`BossesCore.INTRO_SHOTS`, a shot's
  `(x, y, z)` is the world's `(-x, y, -z)` on the preview's stage). From the preview's one camera the screech's rings
  looked fine; from the shots they flew over the camera (aimed up the reared head) and, aimed down at the players,
  came at the lens as panes of glass. A voice thrown AT the camera is splinters lying along their flight
  (`VelocityParallel`, a block squashed long), not rings across it; the T-Rex's rings work because its shot is from
  the side. Dust blown at the camera is small and thin, or it hides the body. White silk shed down a white body was
  invisible: it is thrown out off it.
- **A clip that is not uploaded can still be previewed** (the Web Storm, 2026-11-27: authored by another session,
  no FBX, not in the open Blender). `Assets/effects/spider/bake_clip_rbxmx.py` writes a KeyframeSequence from the
  clip's own maths: `spider_clips.frames_of` gives each bone's world move a frame, the rig's `.rbxmx` each Bone's rest
  frame, and a pose is `(parent now * Bone.CFrame)^-1 * (move * rest)`, with Blender `(x, y, z)` as Roblox
  `(-x, z, y)`. Six seconds, no upload, no Blender. Checked by the feet staying on the floor and against the clip's
  own review sheet.
- **A splinter along its flight is squashed WIDE** (negative `Squash`): VelocityParallel lays the picture's right
  side along the flight (section on sprites that lie along their flight). Squashed tall, the screech's and the
  storm's splinters stood across their flight like a picket fence; from the front, in a cone at the camera, that
  looked right, and only a side view showed it. Look at a stream from the side.
- **A stream that ends on the floor**: its particles fly straight at one speed and each frame's copy is given the
  life `reach / speed` (a `kitLayers` copy is that frame's alone, so its Lifetime can be), and what lands is queued
  with the same flight, so the splash is under the stream's end and not ahead of the sweep.
- **The execution (2026-11-27, `BossController/Execution`; the kit README has the table)**: a scene the player it
  happens to watches from 6 to 9 studs, and everybody else from 30.
  - **Build a scene's effects from its own camera, and from beside it too.** The preview writes the scene's shots onto
    the camera (`cameraPath` over `BossesCore.EXECUTION_SHOTS`), ree records that as `record/camera.json`, and
    `ror video record/scene.rbxm --playback ... --camera-track record/camera.json` is the victim's view; the first
    render's fixed camera is the squad's. One run, both films. Each caught things the other could not.
  - **At 6 studs a boss-sized burst is the whole frame.** A blade's 2.8 stud glint on each of two tips was a white bar
    across the body; pixels are 0.4 to 0.7 studs here and hearts 1.5 to 2.8, against 1.5 and 8 for a landing.
  - **What is thrown back at a gun is thrown at the camera beside it**: red pixels at 54 studs a second flew past the
    muzzle into the lens as squares a sixth of the frame. Wide, short and dragged, they are a splash round the mouth.
  - **A solid slash across a close shot hides what happens next**: the throw's slash, 0.14 s before the fangs shut,
    covered her head. It is half see-through there.
  - **Nothing red lies on the floor in a scene**: the pounce's closing ring under her as she healed read as an
    attack's warning. A heal is a bead of light run to her core and motes rising off her body: inward and up, where a
    hurt bursts outward.
  - **Weight goes where the steel lands, checked against who else stands there.** Her front blades come down either
    side of the freed player (tip heights a frame: 5.38 and 5.44 s, 11 studs out each side). One landing between them
    put its crater, its wave and its red pool on the player, and its chunks over the lower third of the last shot. A
    stab under each blade keeps the weight and leaves the player standing clear.
  - **What comes off a player is the player's colour, pulled to white**: pixels and stud bricks tinted per throw from
    the avatar's Torso and Head (15% to white, so a black shirt still shows; born 60% whiter). Bricks, not blood.
  - **A second kit's light can say who did it**: the escape's wake is the revive's own flash (`reviveFx.Spark`), so
    the squad reads "they bought their way out" in the colour they already know. The preview mounts that kit beside
    this one.
  - **A ride outlives its scene unless its point answers nil**: what rides her jaws asks the scene each frame (a
    scene cut short stops it), and the ending is not known when the jaws open, so that one ends on whichever beat
    turns out to be next.
- **The Brood's cast, the hold and the stalk (2026-11-27; `spiderFx`'s "Its cast" and "Its meal, tied down", the kit
  README's rows; watch `preview/web/`, `web/wind/`, `web/catch/`, `web/hold/`, `stalk/`, `stalk_far/`)**: the user's asks were a
  web made in view before it is thrown, and a hunger for her that is not the T-Rex's drool.
  - **A thrown web is a net of parts, peeled off the ball it was wound as.** A web sprite facing the camera is a
    sticker in the sky, and lying flat it is gone edge-on (the maw's lesson, section 40). The first net was flat:
    eight spokes and two rings in one plane, opened like an umbrella. The user, of the film: "looks pretty strange
    if it's a plane... it should be curved", and it must "merge from the sphere into it". Now it is one shape with
    one number: a cap of a sphere, eight meridians of four lengths and three rings of chords (56 threads on
    `motorParts`), bent by an angle that runs from pi (shut round the ball: the cage IS the ball's skin, so nothing
    is swapped) through 0 (flat) to minus 1 (a dome with its rim ahead of it). The ball in it shrinks to a knot as
    the cage peels open, the rim flutters as it settles, and the dome comes down over its target rim first and
    falls flat on landing. Its side axis is the flight's own (its flat way crossed with up), so it never flips as
    its face passes straight down.
  - **A net is weights and string, not a shape** (the third take; the user, of the dome over a body: "I don't like
    the dome aspect", and to look up how a game throws a net out of a gun). A shape worked out by a formula is
    rigid however it is bent: the dome read as a climbing frame. A net gun fires weights out of barrels set apart,
    and they fly apart and drag the net open between them; games that draw one step a small grid of knots joined by
    strings (each knot keeps its speed, falls, and every string is pulled back to its length a few times a step).
    So only the eight weights are steered now (a ring thrown open round the flight's middle, a little uneven until
    it lands, facing along the flight and turned down at the end, on the floor's circle as the warning resolves),
    and the other 17 knots are simulated: the web trails out of the ball as the weights leave it, pulls taut,
    billows, and on landing its middle comes down after its rim, so over a body it hangs for a blink as if it had
    caught on them. Strings only pull (a string pushes nothing apart), with a tenth of slack; the cost is 17 knots
    and 40 strings four times a step, nothing beside the 57 parts it writes. It still lands where and when the
    server says, because what is steered is what must be there.
  - **Thrown quick, it must not then fly slow** (the user: "the spider throws it so quick but it goes really
    slow"). Three things together: the web's time in the air is now its distance at 36 studs a second (0.5 s at
    least, the old 1.1 s at most: PlanBosses.md), it goes most of its way early (`1 - (1 - t) ^ 1.7`: thrown hard
    as a ball, slowed by its own opening, like a parachute), and it flies an arc 0.3 high a stud of floor, so what
    time is left is spent on a longer way. A square ring 18 studs wide round a round net come down was a frame laid
    over it: a web's landing draws no ring.
  - **What is wound shows its thread.** A white ball growing is a bubble, and with thin loops round it still
    "looks cheap" (the user). Each blade tip holds a thread to it and leaves a loop behind wherever it goes round
    (drawn in toward the ball, kept on it as the body sways, thinning away); six bands snap onto it one after
    another as it grows, each at its own slant (a squashed ball a little wider than the ball, in the silk's shade),
    and the ball's frame follows the two tips, so it turns over with the blades and the bands are seen going round;
    it gives with how far the tips stand off its skin. All read off the two tip bones, nothing authored, as a slash
    is. No mesh was needed: a made mesh could not have grown band by band or opened into the net.
  - **White on white is not there.** Loops of silk on a silk ball did not show until the thread took the silk's
    shade; a held body's strings pinned inside the white web patch it stands on did not show until they left its
    hips and were pinned past the patch.
  - **What holds a body is the net that caught it** (the user, of three squashed balls on the legs: make it "better
    with what you learned"). The bands were a blob. Now it is the net's own language: thread whipped round the legs
    behind a weight on its end (a helix of lengths on an oval, wound from the ankles up, the legs showing between
    the coils), guy-lines flung out to weights on the floor past the web (thread parts through a knot at their
    middle, not Beams: those were faint ribbons over a white web), the landed net dragged in round the body as it
    thins. Every beat is a pull on string: slack between tugs, taut and ringing on one with the weights jerked in,
    snapping at the knot with both halves whipping back, the coils flung wide as it tears free. And the landing
    over a caught body draws no heart, no ring and half the pixels: at the size of a web's circle they were a
    white wall in front of the one player who most needs to see what happened to them.
  - **A bigger burst throws farther, not that many times more.** The splat at 1.8 times a glob's with 1.8 times the
    pixels hid the body it landed on; its counts go up by the square root at most.
  - **A patch is drawn as wide as it slows.** The web's template is baked to the volley's 6 studs and the Brood's
    patch is 4.5: it was drawn a third too wide. `Patch` sizes its copy by the radius it is given.
  - **A second boss's hunger is its own thing, and hers is a line.** His is spit (section 45). She has the body on a
    silk line from her jaws, tied to the floor by strings, and pulls at it as her fangs work: a bead runs down the
    line and the body's strings ring. Over the body the line is 5 studs and hardly reads; what reads there is the
    strings and each pull, and the line is for the walk in. A line to something low sags little (0.02 of its
    length): at 0.05 it dipped through the floor and came back up as a hump. **Gone since 2026-11-28**: her snare
    (she brings the body to her on a line through her blades) replaced the wait, and the code was removed
    (`spiderFx.Snare`, `Pluck`, `SnareLoose`, `SnareSnap`, the strings riding a body); `stalk/` films her jaws alone.
  - **One Beam's sag and ring are one axis**: the curve runs along its ends' X axes, so they are stood up
    (`SNARE_AXES`) and the line both sags and rings up and down.
  - **Strings that tie a thing down are one piece of code** (`tie`, `cut`, `twang`), cut all at once under a pop or
    one after another with a puff each when the going is the show. Only a sac's are left.
  - **Templates added later are asked for apart** (`CAST_LAYERS`, as the T-Rex's `MEAL_LAYERS`): one missing name in
    the kit's own list switches every effect off until the next paste.
  - **An effect everybody must see needs the server's word to everybody.** The hold was told only to the held
    player (their own body's speed). It is now also a boss move (`EBossMoves.Webbed`, the character's id in the
    move's last number): a Blink event has one listener, so a second controller could not hear the first one's.
  - **One recording, several cameras**: `preview.sh`'s `view` films a scene's recording again from another camera
    (up close on the ball, beside the catch), so a move judged from a squad's distance is also judged from 10 studs.
  - **The silk's look was picked from a bench, and then every string had to be in it** (2026-11-27 and 28; the kit
    README has what each is now, `preview/silk/strings.mp4` the film). The user, of the thread and weights above: "I
    don't really like how the web looks... the one of the catch or other things like the strings". Four looks filmed
    side by side from the same cameras (the squad's, close, the caught player's own, close on a sac), each a
    different thing drawn: thick thread to weights, fine glowing thread, mummy bands, corner cobwebs. The pick was
    the fine glowing thread, and the asks that followed were each "that one too": the cocoon in that thread to
    compare, the ties ("all of them seems lacking, maybe they are too few"), the real egg in the film, then the line
    it hangs from, the ball it winds, the line from its jaws, the lines to its sacs and the balls off its back.
    What that taught:
    - **A material is picked for the whole boss.** Change one piece's look and every piece made of the same stuff is
      owed the same pass; list them before showing, and say which were left.
    - **Fine thread is Neon parts** (`Strand`, 0.05 to 0.16 thick on `motorParts`): lit by nothing, so white in
      shade, where a matte white part under the sky is pale blue. Full white Neon blooms into a fat bar: it is a
      little short of white. A Beam beside them is a pale ribbon, and an additive one (LightEmission 1) is not there
      against a bright sky.
    - **Five lone strings are "lacking"; a web is not.** A sac now has nine threads, each splitting in three for the
      last of its way to the floor (a real thread's foot), a lace wound round its shell, and a chord hung between
      each two threads: the same thread, joined up. A single line into a body is a bar; a cord to a knot and a
      bridle of threads round the body is something it hangs from.
    - **A pull is a hump that travels, not a line that bows.** The jaws' line and a sac's line are cords of ten or so
      lengths (`layCord`): a hump runs down them (the fangs' pull, a beat from the body), drawn thicker where it is,
      and the far end answers as it arrives. A whole line bowing at once read as a wobble.
    - **A ball of silk is a matte ball under rings of glowing thread** (`layRing`): glowing rings on a glowing ball
      are white on white. The ball it winds takes a ring as each eighth of the winding passes; a glob flies with
      three whirling round it and threads streaming back.
    - **A shape that climbs to the shoulders all round is a dome again.** Threads strung from the shoulders made a
      tent, and corner webs up the body with a rim across them an umbrella; both went low (waist and legs) and
      uneven.
    - **Ask the kit before reading its templates.** A function that read `strandTemplate` into a local and then
      called `ready()` drew nothing when it was the first call of a scene (the stalk's cord): no error, an empty
      film. `ready()` first.
    - **Show it on the real model.** The stand-in ball hid that a sac's top is a point: the lace floated off it until
      the shell was given the egg's outline. A model is fetched for ror as the rig is (the download is gzipped).
    - **A bench's losers leave the module on the pick**, with their films kept beside the kit.
    - **A string starts on the model, where the creature would make or hold it** (the user, of that film). The line
      it hangs from had a knot over it and a bridle of five threads round its abdomen: "she should only have one
      string... like another thing is grabbing her instead of her being the one that made that string from her
      back". It is one thread out of its spinnerets now. The cord from its jaws started at the point "between its
      fangs", which is air a stud under its head: it starts up between their roots (`SPIDER.JAW_HOLD`, found by
      filming its head from 8 studs). The threads on the lying body started 0.9 over its middle, floating: they
      leave its edges, at its skin. Film every end of a string from close before showing it.
    - **A line is thrown before it is held.** The cord appeared from its jaws to the body. Now a ball of silk is
      spat off its back onto the body with the cord paid out behind it (the user's idea), the body is tied as it
      lands, and its jaws then take the cord and pull: made, thrown, grabbed.
  - **Not seen in game**: any of it. The winding has no caller yet (the server gives no word of a web before its
    warning, PlanBosses.md), so in the game the net leaves her spinnerets; the coils on a real avatar's legs (accessories,
    a body that turns as it aims); the line while she walks in on her IK; the cost.
- **Not seen in game yet**: any of it (the templates go in by `spider_effects.luau`, pasted in the Game place); the
  web's brightness under the place's bloom; the slash's Neon from a player's own view; the line's strand close up;
  a sac hidden and shown as it is laid, and its strings round the real egg (the previews stand a ball in for it);
  the cost (not run in ree).

### The body awake and the snare (2026-11-28, filmed in ror, played as numbers only)

The execution's body crawls away and she nets it and hauls it in (PlanBosses.md, "The crawl and the snare"). What it
draws is in the kit's README; what building it taught:

- **A second way to make a thing is a switch on the first, not a copy.** The ball on her spinnerets is `Wind` with
  `isSpun` (one feed thread, never squeezed, hanging out of the tail's tip); the net is `Cast` unchanged. The user had
  asked for exactly that ("reuse the same code from it, it just comes from a different place").
- **A line through moving points is drawn from the points, every frame** (`Line`: what its callback answers, from the
  jaws out). The blades are where the clip puts them and the clip was made so a blade is on the line as it takes
  it, so the line bends at a blade and never travels to one.
- **What is wound round a limb is wound in the limb's frame** (`Lace` on the legs, an R6 root's frame offset onto
  the Left Leg): on the root's own it stood still while the bound legs beat inside it.
- **A row of small bursts has no ring** (`Claw`): a ring under every hand of a crawl is a strobe on the floor.
- **No new template when an old one's layers do**: nothing to paste, so the effect was in the first playtest.
- **The first playtest found what no film could**: `Line` drew a stretch from a point that was not there (two points,
  three lengths) and threw every frame; the film's scene was written after the fix. Run the wiring before the film
  when Studio is free.
- **Marks on the floor are parts that are cut and then thin away** (the grooves a clawing hand leaves: matte, the
  floor's colour darkened, shrunk to nothing over their last second). Not Neon.
- **A scrape follows the limb, not a beat** (sent back 2026-11-28: "I don't like the scrapes"). The grooves were cut
  on the Hauled loop's "torn" beat, when the hand was at the top of its swing in the air, and the brown puffs under
  every hand hid the body. Read the clip's limb as numbers first (its lowest corner over the floor every frame): the
  hauled hands are down from about 0.9 to 0.3 round the loop and slide about 1.9 studs with the body. So a scrape is
  told every frame where the limb is (`clawFx.Claw`, every boss's: the T-Rex's crawl is the same clip), digs in
  when it comes down, carves its strokes live under the fingers with the floor ploughed up beside them and the cut
  glowing behind, sprays the floor ahead like a plough, and flicks a stud plate out as it tears loose. The strokes
  are spheres stretched along them, dark and nearly flat: boxes of one length read as rails, and a raised dome
  catches the light and reads as a pill lying on the floor, not a cut in it.

## 44. A boss's effects kit in one pass (what the Spider Queen's five rounds would have been, 2026-11-27)

The Spider Queen's kit took a first build, a rework after the user saw the film, and two fixes after the first
playtest. Every one of them was avoidable. This is the order of work and the checks for the next boss (the Pumpkin
Head), with section 43 for what each lesson looked like.

### Before building

1. **Read the clips as numbers, out of the open Blender**: for every clip, the height of each striking tip and of the
   body every 0.05 s. That gives each beat (cocked, strike, how long it stays in the floor, pulled out, belly down)
   as a number for the controller's `Tune`, and where a move changes shape (the pounce's blades chopping down over the
   last fifth of the flight). **Ask again when a clip changes**: another session can re-export one mid-task
   (`fbx/ids.json` and `clips.json` say so by their times); fetch the new clip for the preview and re-read it.
2. **Check every named point on the rig**: a point given in a bone's frame (a spit point, a line's anchor) is put
   back into the world in the preview and compared with the clip's own (`clips.json`). The spider's glob left 2.7
   studs short of the abdomen's tip.
3. **List what each move is made of that is the boss's own**, one shape a move (section 40, second round): the user
   compares a new boss with the last one move by move, and "rings and pixels in a new colour" is the last one again.
4. **Check who else is in the files**: a builder script written minutes ago (`anim/build_*.py`), a `.blend` with
   objects you did not make, a controller whose mtime moves. Read its header before touching what it built, and edit
   a shared file in small targeted replacements, never a rewrite.

### What the user expects of a boss (each was a round)

- **The last boss is the bar, and its weight is what is measured**: a crater, a wave rolling out lifting chunks,
  bricks thrown, on every landing and on the fall. Light alone read as "underwhelming considering the T-Rex's".
- **Nothing on the floor is a line of Neon.** A cut, a crack, a trail on the floor is glowing squares laid along it
  with the floor pushed up beside them. Neon parts are for what flies or swings (a slash, a spine, a glob).
- **Nothing appears in one frame.** What a boss lays, summons or ties is shot, thrown or lowered there along the thing
  that makes it, and what holds it (strings, beams) is shot out after it.
- **Whatever the players shoot answers every bullet** (a squirt back at the shooter, what holds it ringing) and
  breaks big (what is in it thrown up and splashed on the floor, its shell in pieces, what held it whipping away).
- **An effect leaves the body where the clip says it does**: the tip of the abdomen, the edge of the blade.
- **No ring facing the camera, of any size, anywhere but lying on a floor or level through a body.**
- **A light and a screen blink are for a move that happens once**, never for one of a row.
- **Additive pools start 0.7 see-through or more** on these floors, and the biggest burst is two thirds of what it
  seems to want.
- **What a boss throws is made in view first, then thrown hard, and flies as the thing it is** (the Spider Queen's
  web, three rounds; section 43). Made: a second or two of it growing between the limbs that make it, with its
  thread showing. Thrown: something flung quick must not then float (its time in the air by its distance, most of the
  way early, an arc for what time is left). Flies as what it is: look up how the real thing works before shaping it.
  A net is weights and string, so steer only what must be somewhere on time (the weights) and step the rest as
  points on strings; a shape from a formula stays rigid however it is bent.
- **The same beat on a second boss is a new idea, not the first one's recoloured** (his hunger is spit, hers is a
  line she has the body on).
- **What happens to one player is judged from that player's camera**: a burst sized for the squad at 30 studs is a
  white wall at the 10 studs of whoever it lands on. A landing on a body draws no heart or ring.
- **White on white is not there**: silk on a silk ball, strings over a white patch. Shade one of them, or move it
  off the other.
- **A material is picked for the whole boss** (the Spider Queen's silk, section 43). When the user dislikes how one
  piece of it looks, bench the look as variants that draw different things, filmed side by side from the same
  cameras with the real models in shot; and once one is picked, every piece made of the same stuff is owed the same
  pass and a place in one film with each part named. They were asked for one message at a time.
- **A creature's own string is not embellished, and its ends are on the mesh.** One thread out of the spinnerets, not
  a bridle; a cord from between the roots of the fangs, not from the air under the head; threads off a body's skin,
  not from over it. A string that starts beside the model reads as "not connected", and a second anchor as
  "another thing is grabbing her".
- **A line is made, thrown, then held**: a ball spat onto what it ties, the cord paid out behind it, and only then
  taken in the jaws. A cord that is simply there between two things reads as spawned.

### Building

- **Start from `Assets/effects/spider/`**: its generator imports the T-Rex's colourless helpers (floor dust, floor
  pixels, bone flecks, rubble, bones), its preview runs the real rig and clips off the data, its README is the table
  to fill. The module starts from `spiderFx.luau`: `kitLayers` for the templates, `thrownPieces`, `brokenFloor` and
  `motorParts` for the pieces, one `ride` for anything thrown a second from a moving point.
- **Every burst goes through `place`** (`kitLayers.Place`), and what it returns is used on the spot and never kept: a
  kept copy is the bug of 2026-11-27 again. Light held on one spot over many frames takes `kitLayers.CopyOf`.
- **Anything a frame writes that has come to rest stops being written** (strings pinned and rung out, a strip
  cooled): a boss stands for minutes.
- **Templates added to a kit that is already in the place go in a list of their own** (`CAST_LAYERS`,
  `MEAL_LAYERS`): one name missing from the kit's main list switches every effect off until the next paste.
- **Thread, rope and cloth are thin parts on `motorParts` between points** (`spiderFx`'s `layThread`), not Beams: a
  Beam is a faint ribbon that turns with the camera, and beside Neon thread it is pale. Even a line 220 studs long is
  parts (eight lengths, shorter near the body): its mesh's Scale takes any length. Glowing thread is Neon a little
  short of white (full white blooms into a bar); what it lies on is matte, or it is white on white.
- **Shapes of thread are a few small helpers, not a function a shape** (`layCord`: a sagging line with a hump that
  travels it; `layRing`: a ring round a ball; `windRound`: a winding round an outline; `layToes`: a thread's split
  foot). The same four draw the net's ball, a glob, a held body, a sac's web and every line.
- **A bench of looks is a switch in the module while it runs, and gone on the pick**: the losers' code, numbers,
  templates and the switch leave together, and their films stay beside the kit.
- **An effect everybody must see needs the server's word to everybody**, and a Blink event has one listener: a
  second controller cannot hear the first one's event, so the word goes out as a boss move (`EBossMoves`).
- **New sprites go up before the first film is shown**, not after: the user's next step after a film they like is
  the game, and the paste script needs the image ids (`decals.json`, `resolve_images.py`). Uploading is asked for
  once, at the start, with the list of files.

### Before showing

- **Read every scene's frames**, then crop in on anything on the floor: what looks right at 640 px wide can be hidden
  under its own chunks.
- **`record/events.json` after every render**: a scene that errors still films an empty floor.
- **Film a move from every distance it is seen from**: `preview.sh`'s `view` films one recording again from another
  camera (the squad's, up close on what is made, beside whoever it lands on). Each showed what the others hid.
- **Film each end of anything that joins two things, from a few studs**: where a line leaves the body and where it
  meets what it holds. From the squad's distance a line that starts a stud off the mesh looks attached.
- **Play each effect as the first of its scene**: an effect that reads a template into a local before asking the kit
  for its templates (`ready()`) draws nothing when nothing ran before it, with no error. The stalk's cord was the
  first call of its scene and its film was empty.
- **After tidying an effect's code, render it again**: its throws are random, so two recordings cannot be compared
  number for number; read the same frames as before.
- **Say what a film cannot show**: the one-burst-a-frame rule, bloom on Neon, anything the controllers do that the
  scene only mirrors (hiding a rig, a hand-over between a clip and the IK).
- **After the paste, the first playtest is the first run of the wiring**: ask for it by move ("the walk, the Cross,
  the brood, the end of the intro"), since those are where a frame throws most.

## 45. Kill All The Monsters: the T-Rex's executions (built 2026-11-27 from sections 40, 43 and 44, seen in ror, unplayed)

The hungry wait, the kill and the escape (`BossController/Execution`, PlanBosses.md "Executions"): `trexFx`'s
"Its meal" section, twenty-one templates in the T-Rex's kit (`MEAL_LAYERS`: a place pasted before them still draws the
fight), the table in `Assets/effects/trex/README.md`. **The templates are not in the Game place until `trex_effects.luau` is pasted again.** **Watch:** `Assets/effects/trex/preview/stalk/video.mp4`,
`kill/` and `escape/` (`video.mp4` from beside it, `shot/video.mp4` through the scene's own camera).

- **A liquid is strings, not particles.** Drool as falling pixels alone is rain under a jaw. What reads as spit is a
  string that stretches, lets its drop go, whips back and starts again, each on its own time; strings between the
  teeth thin as the jaw opens, part, and form again when it shuts, so the clip's one swallow re-strings the mouth
  with nothing authored.
- **A string is one unbroken tapering thing, from every side.** Round one was a Beam facing the camera, fat at the
  bottom ("looks a little strange because it looks to the camera always"). Round two was three pieces, a ball on
  the jaw, a stick and a ball at its end ("so clear where it starts and where it finishes and how it clearly is two
  balls on a line"). What slime tools do (read on the web, 2026-11-27: thickness varying along the strand, sag,
  lumps, drips sliding down it; and metaballs as spheres laid along a path): each string is nine long drops laid
  end to end, each 1.7 times its stretch long so it runs into its neighbours and never rounder than 2.6 to 1 (a
  short string of round links is a string of beads), as wide as a profile says there: wide where it wells out of
  the jaw (its first point is sunk in the bone, so no start is seen), drawn thin between, swelling into a teardrop
  at its end, a lump running down it. It leaves the jaw straight down and bends over to its lagging end. Only mesh
  Scales and joints are written (`drawStrand`, `hangWidth`).
- **Spit starts at the lip.** Hung from the jaw's lower edge it "comes from the middle" (the user): it spills over
  the top rim beside the teeth, runs down the jaw's face for 0.7 s and only then hangs off the edge. Each string's
  way is rim, edge, head, its links spread evenly along it.
- **Solid, thin, and grown in.** See-through, every link showed through the next ("they all overlap and it's
  really noticeable") and fat teardrops read "too goofy": Transparency 0, widths about two thirds. It "appears in a
  snap" when its links are there at full width on its first frame: its width grows from nothing over 0.45 s and
  thins away to nothing after the drop goes. Reflectance 0.25 mirrored the sky and made it blue: 0.04.
- **Read a mesh's edges off its faces, not off a bounding box.** The rim was first taken as a straight line from
  the jaw's highest back vertex to its chin, so the back strings started up to a stud over the jaw (the user:
  "you're not measuring it correctly"): the highest vertices belong to the upright at the jaw's back, not to the
  long slab under the teeth. Listing the side faces with their corners (`blender -b` on a copy: every polygon whose
  normal is across the jaw) gave the slab's real top and bottom edges, and each string's rim and edge are points
  along those two lines.
- **Hang it from where the mesh ends.** The anchors were on the tooth row, so every string ran down through the
  jaw bone under it (the user's screenshot). They are on the lower edge of the jaw's sides and its chin, read off
  the mesh per slice of its length (`blender -b` on a copy).
- **Sized for the squad, not the close-up.** The first strings (0.12 studs wide, 1.6 to 3.6 long) read from 14 studs
  and were gone from 25, where everybody but the victim stands. Twice as wide, half as long again, a bigger drop and
  a 3 stud wet spot read from both.
- **A mood loop takes one effect.** Its eye sockets burning at 0.45 of the intro's glare were a white square on its
  skull that outshone the drool. Taken out: the user asked for the saliva to carry the hunger.
- **A second boss's lesson held**: what comes off the player is the player's colour (`BodyPixels`, tinted per throw)
  and bricks; the heal is his own shape, not hers (a lump down the neck vertebrae, then every back spike lit in turn
  to the tail, where hers is a bead to her core and motes rising).
- **Fire that is not the boss's is not the boss's colour**: the explosives are the player's, so the blast is the item
  kit's fire and dark smoke that is paint, with his green only as what is knocked out of him. `flashLight` takes a
  colour for it.
- **A blast's size is its fire, never its light.** Brightness 9 over 60 studs with a 0.3 screen blink turned the
  whole frame yellow-white from both cameras (section 40's whiteout), and so did 4.5 over 42 with 0.15 when the
  user asked for a bigger explosion. Bigger is a fireball's body (a few 5 stud pixels that swell and burn out),
  twice the fire and embers, more smoke, bone and bricks, a wave rolled out along the floor, and fire roaring out
  of the jaws for a second after: the light stays 2.6 over 34 with no blink.
- **An explosion is layers on a timeline** (read on the web, 2026-11-27: breakdowns on realtimevfx.com and PC
  Gamer's piece on game explosions): a tell before it, a flash of two or three frames, the burst core, sparks out
  fast, the fireball, smoke from the first frame that lingers quietly, debris, the shock along the floor, a mark
  left behind. The blast got the ones it lacked: a light swelling in the ribs 0.14 s before (`Primed`), a three
  frame white `Flash`, `Sparks` as splinters lying along their flight, a `Scorch` on the floor.
- **A skeleton hides nothing.** The explosives flew on under the neck to the chest in plain view (the user). They
  shrink into the mouth and are unseen from there; only the fuse's sparks run on down to where they go off.
- **A drop that ends on the floor** is one particle given the life of its fall (the copy is that frame's alone), with
  its splash queued for then: the same trick as the Web Storm's stream.
- **What trails off a moving thing is thrown by distance, not time** (`trail`): one of each layer every 0.8 studs,
  along the way for a body shaken in the jaws (so each swing flings its own crumbs, with no swing times in the
  code) or back down it for one in flight.
- **A width a link is filled into a module array, not handed over as a closure**: eleven strings a frame each made
  one (`strandWidths`, beside `strandPoints`).
- **Templates that are not in the place can still be played in it**: write the kit's `.rbxmx` as a binary `.rbxm`
  (lune: `deserializeModel`, `serializeModel`), upload that as a Model (Tripwire `upload_asset`), and in a playtest
  `InsertService:LoadAsset(id)` on the server and parent the kit under `ReplicatedStorage.Effects` before the
  boss's first effect (the kit module looks for its templates on first use and keeps what it found). Nothing is
  saved in the place. The check asset for this kit is Model 109348053614967 (archive it once the paste is in).
- **In game (2026-11-27, one playtest, read by a probe, not seen: Studio was not on screen)**: the wait and the
  escape ran end to end with no error. A probe listing the kit's copies under `Workspace.Terrain` by template name
  saw each appear in order (Thud; Drool and DroolSplat; Heave, Crumbs, Chomp; Brace, Strain; Fuse; Blast,
  BlastFloor, Jet, Smoulder, Flame, Singe; Cough), up to 64 drool pieces out while he waited and none left 0.3 s
  after he went to work, the explosives there from the wake and gone at the blast. **The kill's own four (Gulp,
  Fed, Mend, Hack) were not run in game**: three more playtests never brought the boss on (`Arrive` did not
  return and `Execute` answered false; cause not found).
- **Not seen in game**: how any of it looks. The strings' colour and shine under the place's lighting (ror tints
  them blue), the drool over the Walk (the preview stands him on the whole clip), the real avatar's colours, the
  real explosives (a red box in the preview), the scorch under the smoke, the cost.

## 46. Kill All The Monsters: every gun's look worked out from its data (built 2026-11-30, seen in ror, unplayed)

The user (2026-11-30): "I don't know why a weapon has a blue, purple, red or other color type effects, I don't know
why one has more echoes than other". The five kits had been made for the five starting guns, their hues picked by
the agent (section 32), and each paid gun was then pointed at the nearest kit: the UZI (5 damage) and the Machine Gun
(42) drew the same cyan, the Revolver the Pistol's gold at 2.5 times its damage, and the rifles' and snipers' wall
echo meant nothing. The user kept the gold, violet, pink and red ("the only one that is like standing too much is
the cyan") and said the effects took too much of the screen in first person. `gunFx.KitFor(gun)` now works every
look out of `TGun`; no gun names one (`TGun.Fx` is gone).

| What the data says | What it draws |
|---|---|
| How it fires (`FamilyOf`): `Pellets` over 1, else `Pierce` 3 or more, else a shot every 0.2 s or faster, else | the kit, so the colour: pink a spread (`ShotgunFx`), violet a line through the crowd (`SniperFx`), red a stream (`RifleFx`), gold single shots (`PistolFx`) |
| The damage a bullet does (`Damage / Pellets`) against its kit's own (`LOOKS.Damage`: 12, 24, 11, 160) | every template, the bullet, the casing, the light's reach drawn at the cube root of that ratio, held to 0.55 to 1.45 (the volume follows the damage) |
| `FireInterval` under 0.2 s | the layers past the punch and the pool of light (`ALWAYS`: Bloom, Core, Wash) thrown only that share of shots (never under 0.25), pixels and bricks that share of their count (never under 0.4): a hose flickers instead of strobing and puts out about one gun's light a second |
| `Pierce` | a thin ring across the shot and a few pixels out of the far side of every body a bullet goes on through (`Pass`): the rings count the pierces, thrown every time |
| `Knockback` | two fat rings thrown on along the shot off each body a shot shoves, stopping 2.6 and 5 studs past it (`Shove`), once a body a shot |
| `CycleSound` (a pump, a break-action) | the casing leaves with the cycle (0.32 s, WeaponController's CYCLE_DELAY); every other gun's at once |
| `FlashOffset`, `CasingPort` | where the model's flash sits and its casing leaves, when its own `Port` does not say (the miniguns' barrel clusters) |

Each gun today: the Pistol gold 1.00; the Revolver gold 1.36; the UZI red 0.59, flickering 0.45; the SMG red 0.79,
0.50; the Assault Rifle red 1.00, 0.75; the AK-47 red 1.12, 0.80; the SCAR red 1.08, 0.60; the Machine Gun red 1.21,
0.50; the Minigun red 0.84, 0.25; the Double Barrel pink 1.00 with a shove; the Pump Shotgun pink 1.03 with a shove
and two pierce rings; the Sniper violet 0.84 and three; the Heavy Sniper violet 1.14 and six.

- **A colour is a way of firing, nothing else.** A new plain gun gets its colour from its numbers. A special weapon
  (PlanWeapons.md) draws its own kit in its element's colour, never one of these four: gold, red, pink and violet
  already say how a gun fires. A special with no element of its own, that kills the way a plain gun does, keeps that
  way's colour in its own kit (the Auto Shotgun's pink, section 49): never a hue picked for a reason the player cannot
  see. MinigunFx went; the Minigun draws the stream's kit at its own size.
- **First person draws the same effects at a quarter of their size** (`Tune.CLOSE_SCALE`, the user's number,
  2026-11-30), on top of the size by damage; the bullet starts `CLOSE_SKIP` studs out. The rounds that got there the
  same day: taking the rings, gates and puffs out of first person ("the solution should not be remove them"), a
  share of the screen ("you made them tinier"), the full size (the Revolver's, the snipers' and the shotguns' rings
  filled the screen), then a quarter. Before today it was a fixed 0.45 (0.28 for the sniper and the shotgun), which
  the user found too big.
- **The kit's `Damage` is what its templates were made for**, not the cheapest gun of the kit: the violet kit was
  made for the 160 damage starting sniper, and measured against the Sniper's 95 the Heavy Sniper's muzzle was 11
  studs of white.
- **Additive light over a bright floor washes white**, more so as a look grows: watch the biggest guns (the
  Revolver, the Machine Gun, the Heavy Sniper) under the place's bloom first.
- **A look sized by data is a clone per gun**: each gun's kit clones its family's templates once at its own size
  (bursts, bullet parts, trail, casing), so the scaling costs nothing a shot. Nothing about a kit is resized at run
  time beyond that.
- **A stand-in box hides its own muzzle**: from first person's camera, just over and behind the gun, a muzzle on the
  box's front face is behind its top. The preview's muzzle sits on the box's top front edge.
- **The command bar and a big kit**: the four kits are 95 KB in one snippet; the pistol's README records the bar
  taking 67 KB, so `make_gun_effects_luau.py` writes two of two kits each rather than finding the limit in Studio.
- **Seeing it**: `Assets/effects/guns/preview.sh [data files]` renders each gun from the side, its two bodies at a
  quarter speed (`_bodies`: the hit, a pierce's ring, a shove), first person (`_close`), and the ladder in two rows.
- **Not seen in game yet**: the kits need `gun_effects_1.luau` and `gun_effects_2.luau` pasted (they build `PistolFx`
  too and take out `MinigunFx`); the first person from the real viewmodel (the preview's gun is a box at full size, so its
  casings look far bigger than the game's); the flicker at a held stream's real rate.

## 47. Kill All The Monsters: the Rocket Launcher, a shot you watch go and a blast (built 2026-12-01, seen in ror, unplayed)

The tier 4 Rare (PlanWeapons.md, Models.md section 23). Asked for "the most satisfying and juicier it can be". It is
the first special weapon whose shot is a thing in flight, so the mechanic and the look were built together:
`RocketLauncherFx` in `Assets/effects/guns/make_gun_effects_rbxmx.py` (`rocket_launcher`), drawn by `gunFx`.

**The hit lands with the blast.** A plain gun's damage is dealt the moment it fires and its bullet is drawn after;
at 140 studs a second a rocket's bodies would have fallen before it got there. So `TGun.ProjectileSpeed`: the server
(`WeaponService`'s projectiles, `RangeService`'s for the range) finds where the shot stops (the first body, the arena,
or its range) when it is fired and deals it when it gets there, on `TimeCore.GameClock`; every client flies the
shot at the same speed (`gunFx.KitFor` hands the kit the gun's own), so the blast it draws and the kills arrive
together, the kills a round trip behind. The body it stopped in takes the full 300 if still in the blast, the rest
`SPLASH_SHARE`, and each survivor is shoved straight out of it, harder near its middle (`Knockback` 4, a shove: no
hold, PlanWeapons section 2). `tools/lune/crowd.luau` deals it the same way.

| Moment | What it draws |
|---|---|
| The shot | the muzzle's flash, a fat ring and a puff of soot; the **back blast** out of the exhaust (the kit's `Pan` at the gun's `Port`, every layer thrown along +Z with `EmissionDirection` Back: a white-hot flash, a ring, a cone of fire, a grey puff); the camera's kick (`RecoilDeg` 3.2, `Shake` 1.6) |
| The rocket | the model's own `Rocket` mesh (`TLook.BulletPiece`, read off `GunsCore.GetModel` at the gun's Length), spinning about its line at 9 rad/s, a Neon flame on its tail, fire pixels that cool to red tapering behind it (`Pixels1..4`) and a grey puff at every drop that hangs (`Smoke`, the trail's extra emitter); the one in the launcher is gone (gunAction's `Rocket`, Models.md 23) until the next is pushed in |
| The blast | upright at the end of the flight, on a body, a wall (0.8 off it) or in the air: a white-hot heart, a bloom and an orange afterglow behind the fire, faint glowing rays shot out of the heart, hot streaks flung out on arcs, a fireball of big glowing pixels cooling yellow to orange to dark, small secondary pops round its edge a quarter second later, flickering glints, sparks thrown high that fall, slow embers, a column of soot; a light four times a muzzle's |
| On the floor under it | `Ground`, when a floor is within half the blast's radius: a fat square ring out to the blast's reach (35 studs: the ring is the hitbox), its echo, a pool of light, a scorch that stays 4-5 s, and the floor's own pixels, dust and stud bricks thrown up |
| What it kills | thrown out of it and up (`Utils/blasts` remembers the blast 0.8 s; `EnemiesController.startRagdoll` throws a body near one at `BLAST_OUT` 26 / `BLAST_UP` 38 studs/s with a tumble, less toward the edge) |
| The view | `gunFx.OnBlast`: `WeaponController` shakes it by how near the blast is (2.6 at its middle, falling off with the square of the distance to nothing at six radii, half in first person) |

- **A blast's look is drawn for its radius**: `TLook.Radius` 17.5, and a gun of the kit with another `SplashRadius`
  draws its Blast and Ground that much bigger (`BlastScale`), on top of the size by damage.
- **Its sounds** (2026-12-01, Sounds.md section 8, "The Rocket Launcher"): the launch and the next rocket seated
  are WeaponController's (`Sound`, `CycleSound` at `CycleDelay` 0.22), the flight and the blast `gunFx`'s
  (`FlightSound` riding the rocket, `BlastSound` in `landBlast`, outside the bursts' budget and range).

What the renders sent back (`Assets/effects/guns/preview_rocket.sh`, four videos in `preview/rocket_*`):

- **A third-person camera sits where a back blast goes.** Thrown 20 studs with a 3-stud cloud that hung 1.7 s, the
  back blast filled the over-the-shoulder view for a second. Every back layer stops within about three studs now
  (drag), the puff lives 0.6-0.9 s and starts a third see-through.
- **A square ring facing the camera, 17 studs wide, reads as a pane of glass** (section 30's rule for fat rings,
  again for a thin one this big). The air's `Flash` went; the ring on the floor shows the reach.
- **The fireball is sized to the blast, not the bullet**: at a pistol hit's proportions it was a small ball in a
  35-stud ring. Pixels 3.4 to 7 studs, 16 to 22 of them, thrown 10 to 30 studs a second.
- **Soot that hangs buries the next target**: 2.6 s of cloud at a rocket every 0.6 s stacked over the crowd being
  aimed at. 1.0-1.6 s.

- **Its glow** (2026-12-01, after the user found the grenade's blast richer): an afterglow, rays, hot streaks, secondary
  pops and glints, section 51, which every explosion now shares.

Seeing it: `ROR_REE=<dir with target/release/ree> Assets/effects/guns/preview_rocket.sh` (from the repo root) renders
`rocket_side`, `rocket_blast` (quarter speed), `rocket_reload` (the gun, quarter speed) and `rocket_shooter` (over
the shoulder). The model's meshes and colour map are private: the script lays the downloaded meshes
(`Assets/models/Guns/meshes`) and the baked `color.png` on by path, as a plain texture, so the launcher's colours
there are not the game's. The bodies are boxes the harness throws with EnemiesController's numbers.

**Not seen in game yet**: the templates need `gun_effects_3.luau` pasted into the Game place (and the Lobby's for the
range); the blast under the place's bloom; the first-person back blast and flight from the real viewmodel; the
ragdolls' throw on real rigs; a crowd of blasts against fxBudget.

## 48. Kill All The Monsters: the Grenade Launcher, a lob, a bounce and a blast (built 2026-12-01, seen in ror, unplayed)

The tier 3 Rare (PlanWeapons.md, Models.md section 24), asked for as "the most satisfying and juicier it can be".
Section 47's flying shot with an arc on it: `GrenadeLauncherFx` in `Assets/effects/guns/make_gun_effects_rbxmx.py`
(`grenade_launcher`), drawn by `gunFx.Lob`.

**The lob is traced, not simulated.** `TGun.Lob` (Gravity, Hang, Bounce, Slide, Fuse) makes a shot come down on the
aim: over the ground at its `ProjectileSpeed` after a `Hang` in the air, leaving 5 degrees over the aim to a crowd 40
studs off and 11 to one 120 off, near the barrel's line. `GunsCore.Lob` walks that arc in 1/30 s steps from the head with a cast
each side hands it (`TLobCast`: WeaponService and RangeService their bodies, WeaponController its drawn ones, all the
arena through sightCast): **a body stops it and it blows; the arena bounces it once** (what went into the surface
comes back at `Bounce`, what ran along it keeps `Slide`), and it blows on the next thing it meets or `Fuse` seconds
after the bounce. The server deals the blast where the arc ends when it gets there (section 47's projectiles), every
client draws the same arc from the same seed, so the blast and the kills land together. The shooter's shot is the
aim itself, not lined up (`WeaponController`): lined up, the arc would land behind the body aimed at.

| Moment | What it draws |
|---|---|
| The shot | a short gold flash, a fat ring, pixels, and a ring of soft grey smoke pushed out of the fat barrel that slows and hangs (a launcher's shot is a push, not a bang); the drum turns a sixth (gunAction's Cylinder); no casing |
| The grenade | plain boxes in the gun's colours (a gold nose, an olive body and its yellow band, a copper driving band, a glowing tail), its first leg drawn from the muzzle onto the head's first stop in the same time (`gunFx.Lob`), nose along its flight, spinning on its line; yellow sparks cooling to red dropped every 0.8 studs and a thin grey line of smoke |
| The bounce | `Bounce`, +Y off the surface: a white-hot tick, a fat ring flat on it, yellow sparks flung low along it, the surface's own dust and pixels, half a hit's bricks chipped off, the surface's impact sound (`Sounds.Impacts`, as any shot that lands on the arena); then it tumbles end over end (`LOB_TUMBLE`) |
| The blast | `Blast`, upright: a white-hot heart, a bloom and an afterglow, faint rays of light, a dome of fire pixels thrown up more than out (so it stands over the crowd it went off in), secondary pops round its edge, flickering glints, shrapnel streaks flung flat and far, sparks thrown high that fall, a short grey puff |
| On the floor under it | `Ground`: a thin ring out to the blast's reach (24 studs: the hitbox), its echo, a faint pool of light, a scorch, the floor's pixels and a ring of its dust rolling out along it, its bricks thrown up |
| What it kills, the view | as the rocket's: thrown out of the blast (`Utils/blasts`), the view shaken by how near it is (`gunFx.OnBlast`) |

What the renders sent back (`Assets/effects/guns/preview_grenade.sh`, five videos in `preview/grenade_*`):

- **A fat ring 24 studs wide is a yellow slab over the crowd**, and with the rocket's pool of light under it the
  blast's fire was lost behind the bodies. The ring is thin and the pool faint and smaller.
- **The fire has to stand over the crowd**: thrown evenly it stayed among the bodies; thrown up (spread 70, rising)
  it reads from behind them.
- **A muzzle light at 2.2 times a muzzle's spilt yellow over the floor round the shooter**: 1.4.
What the user sent back, tested at the range:

- **"The grenades don't come from the actual tip of the gun."** The arc is traced from the head (where the server
  shoots from) and the grenade was blended from the muzzle onto it over 0.2 s, so it slid off the barrel's line. Its
  first leg is now drawn from the muzzle itself, the same fall onto the same first stop in the same time: it leaves
  the tip and still lands where the server deals it.
- **"The arc might be too large considering how the player holds the weapon."** The gun is held level at the aim,
  and the grenade left up to 30 degrees over it (a 0.22 s hang, 120 studs/s² of fall, 100 studs/s over the ground).
  Now 0.08 s, 60 and 150: 5 degrees at 40 studs, 8 at 80, 11 at 120. A flat lob meets things fast (26 studs/s down
  onto the floor from head height, 110 into a wall), so the bounce went down (0.38 to 0.2) and the fuse (0.4 to
  0.3): at 0.5 it hopped past its fuse and blew in the air 11 studs on, and came 23 studs back off a wall. Now a hop
  of about 5 studs off the floor, 7 back off a wall.
- **"These things should not be rotated?"**: the shrapnel streaks stood across their flight, a ring round the blast
  seen from above. VelocityParallel lays the picture's width along the flight, so a streak is squashed WIDE (negative
  `Squash`, the splinters' rule in section 43); it was squashed tall. Seen from above before and after
  (`ror video` of the Blast's `Shrapnel` alone): a ring of dashes, then rays out of the middle.
- **A bounce the size of a bullet's landing is not seen**: the ring is fat and twice the size, the sparks half as many
  again.

The numbers (Balance.md section 3): 150 every 0.7 s, a 12 stud blast with a shove of 3, 4.49 between the Sniper and
the Minigun. Seeing it: `ROR_REE=<dir with target/release/ree> Assets/effects/guns/preview_grenade.sh [side|shooter|bounce|blast|drum]`
from the repo root; the bodies stand back up 1.6 s after a blast so every lob lands on a crowd.

**Not seen in game yet**: the templates need `gun_effects_4.luau` pasted into the Game place (and the Lobby's for the
range) and the place saved; first person from the real viewmodel; the arc against a real map's decks and stairs;
the drum's turn (it looks the same after each sixth, so only the paint's grenades show it). Its sounds (launch, drum,
flight, bounce, blast) are Sounds.md, "The Grenade Launcher".

## 49. Kill All The Monsters: the Auto Shotgun, the shotgun's pink at three shots a second (built 2026-12-01, seen in ror, unplayed)

The tier 2 Rare (PlanWeapons.md, Models.md section 25), asked for as "the most satisfying and juicier it can be". Its
mechanic fits today's data (eight pellets, pierce 2, a shove of 3, a shot every 0.3 s: Balance.md section 3), so the
whole of it is the look: `AutoShotgunFx` in `Assets/effects/guns/make_gun_effects_rbxmx.py` (`auto_shotgun`), drawn by
`gunFx` like any kit (a special draws `<ModelName>Fx`), its counts in `LOOKS.AutoShotgunFx`.

**Its colour is the shotgun's pink** (`PINK`). A special takes its own colour only from an element of its own (the
rocket's fire, the grenade's explosive, the Multi Pistol's black powder); one that kills the way a plain gun does
keeps that way's colour (section 46), and this one fires a spread. What makes it its own is the kit's shapes: the
brake's fans, the shell out of the port, a smaller flash at a faster rate. It was first drawn green, for a reason a
player cannot see ("an AK-pattern gun, and the AK's tracers burn green"); the user: "it was saved that the color of
the effects could only be some types and don't go outside of them".

| Moment | What it draws |
|---|---|
| The shot | a white-hot flash cooling to pink, a fat ring and a thin one, a cone of pink pixels, a few slow sparks falling, grey smoke that clears before the next shot; and the ported brake's **blast**: a fan of flame streaks out of each side (`JetL`, `JetR`), widest along the barrel, stopping 4 to 7 studs out |
| The port | `Pan` at the gun's `Port` (over the magazine, the shooter's right): the red shell kicked out at once (no pump: the casing leaves with the shot), sized to the shells in the magazine, with a grey puff and two sparks thrown right |
| Each pellet | a short pink comet, a little faster or slower than the next (`SpeedJitter`), so the eight land over a few frames |
| On the arena | a small pop: a flash, a thin ring, one or two sparks that drop, the wall's own pixels and bricks |
| On a body | a flash and pixels (eight land together, so each is small); a pierce's ring out of the far side and the shove's rings, as every kit |

The muzzle's layers are thrown from the `Muzzle` template's frame (`kit.muzzle`: +Y out of the barrel, +Z the gun's
right), so a side jet is `EmissionDirection` Front or Back (`NORMAL_FRONT`, `kit.NORMAL_BACK`). Its `SpreadAngle` X
fans it along the barrel (40) and Y across it (14): the Multi Pistol's `Fan` is spread the same way.

What the renders and the user sent back (`Assets/effects/guns/preview_autoshotgun.sh`, five videos in
`preview/autoshotgun_*`):

- **A green floor hides green effects**: the first renders stood on the gun previews' grass. The preview's floor is
  the baseplate's grey, as the game's map.
- **A flash the Pump Shotgun's size three times a second whites out the view**, and its fat ring stood a pane of
  colour in front of the crowd every 0.3 s from over the shoulder. Bloom 7.5 -> 4.6, core 3.6 -> 2.6, rings 4.0 / 2.6
  -> 2.8 / 2.0, the light's reach 1.5 -> 1.2.
- **The brake's jets did not read at a quarter of a stud**: 0.8 to 1.1 studs, thrown 24 to 44 studs a second, six to
  eight a side.
- **The jets stood across their own flight** (another session's catch, the user's on the grenade's shrapnel): squashed
  tall (`Squash` 1.8), each was a bar lying across its path. A streak along its flight is squashed WIDE (negative
  `Squash`, section 43's rule): -1.8 to -1.2. `kit.emitter` now refuses a positive Squash on VelocityParallel.
- **Thin rays out of both sides and the top stamped a plus sign on every shot** (the user: "all of them form a '+'
  shape because of the emit direction they have"). A plus reads as a health pickup (Textures.md, the Boomer's
  pustules). The top jet went, and each side is a fan (spread 40 along the barrel, 14 across) with its streaks at a
  different angle every shot: from behind, a flat flash out to both sides; from above, a wing each side. A burst
  thrown along fixed directions is a stamp: look at it from where the player looks (behind the gun) for the shape
  the directions draw together. Before (green, the cross) and after (pink, the fans) from over the shoulder:
  `preview/autoshotgun_pink_before_after.png`.
- The `close` render holds the full-size gun at the camera, so its shell flies past the eye far bigger than first
  person's (which throws it at the copy's scale, `casingAt`); the effects themselves are at `CLOSE_SCALE` there.

Seeing it: `ROR_REE=<dir with target/release/ree> Assets/effects/guns/preview_autoshotgun.sh [side|shooter|muzzle|crowd|close]`
from the repo root: the trigger held on a crowd of boxes (a pellet goes on through two, the first body a shot meets is
shoved back and walks home), then on a wall, through the real `gunFx`, `gunAction` (the bolt) and the built model.

**Not seen in game yet**: the templates need `gun_effects_5.luau` pasted into the Game place's command bar and the
Lobby's (for the range), and both saved; the fans and flash under the place's bloom; first person from the real
viewmodel. Silent until its sound round.

## 50. What Guns N Goblins' effects taught (studied 2026-12-01; six ideas filmed, liked, in the game, unplayed)

`../Guns N Goblins` is a Unity game ripped by AssetRipper: a DOTS crowd of flat sprite goblins turned to the camera,
drawn small and scaled up for a PS1 look, its particles from bought packs (a pixel fire set, a retro effects atlas).
Its look has nothing for us. What it has is **what it does at each moment and with what numbers**, and they are worth
reading for any wave shooter. The user asked for before / after films of every idea before anything went in, liked all
of them, and they went in the same day.

### Reading a Unity game's effects

- **Where they are** in an export (`AssetRipper_export_*/ExportedProject/Assets`): the effect prefabs in
  `GameObject/*.prefab` (one ParticleSystem a layer, its renderer and material beside it), the code that fires them in
  `Scripts/Assembly-CSharp` (here `ParticlesManager`, `UnitVisualSystem`, `BossFx`, `HudFx`, `ScreenFx`,
  `SlowMotion`, the `cowsins` template's `CamShake`, `CameraFOVManager`, `Hitmarker`), a shader's knobs in the
  Properties block of `Shader/*.shader` (the code itself is not exported), and the tuned numbers in
  `MonoBehaviour/*.asset` (`GameSettings.asset`, one asset a weapon). Numbers baked into a DOTS subscene
  (`StreamingAssets/EntityScenes`, binary) cannot be read: their hit-flash timings were not found.
- **Read the prefabs as numbers, not by eye**: `python3 -I tools/unity/psdump.py <Assets> <prefab or folder>` prints
  every system (life, speed, size, colour, bursts, shape, the modules that are on, the renderer's mode, material,
  texture and blend). 692 systems in this game, the whole folder in seconds. Compiled scripts are mostly generated
  boilerplate: read the `Execute(ref ...)` bodies and the `OnUpdate`, skip the rest.

### What it does that was worth taking (and its numbers)

| Moment | Theirs | Ours now |
| --- | --- | --- |
| A body dies | every corpse fades to a "dying colour" (red) as it drops, so the dead read apart in a crowd | a corpse's own Highlight goes from the white flash to ash (below) |
| An overkill | at 4x max health, as ours; blood chunks bounce (0.3) leaving trails, and one SKULL pops up, spins, bounces at 0.7 and lies 2-3 s | the head (below) |
| A crit | a third rung: chance a shot, double damage, its own burst (8 slash streaks, 20 red sparks), its own sound, a number 2x the size in orange | the Crit tier and number (below), no sound yet |
| An overkill and pierce | the bullet keeps the pierce it would have spent, at 75% damage after (GameSettings `overkillDamageReduction` 0.25) | the same, in WeaponService |
| Each heavy shot | the field of view narrows 2 degrees (pistol, rifle) or 4 (shotgun, rocket), 1-2 while aiming, and lerps back | ShotFov (below) |
| A muzzle | flash rings 0.18-0.25 s, stretched sparks, a dynamic light (Lights module, 0.4 of the particles), and smoke wisps at 6% opacity rising slowly for 1-2 s | the wisp, only after a stream (below) |
| A kill's loot | XP crystals thrown up, bouncing (0.8) with sparkle trails; a "super loot" chance throws a geyser (40 a second, 50 sparks, a stream up) with its own sound | the jackpot (below) |
| The boss dies | a kill blast, then six explosions on the body closing in (1.5 s apart down to 0.46 s), each narrowing the view 10 degrees and shaking the body harder, a 2 s build-up sound, the final blast narrowing it 50 | not in the game |
| A barricade hit | its shake grows with how many attack it (0.012 + 0.1 x n / 200), its alert sounds faster | nothing yet: barricades left the shop |

Already as good or better here: the overkill rule (the same 4x), the damage numbers (theirs are thrown in 3D and
fall for 1 s; ours stamp, drift and add up a kill's Gold), the camera shake (their trauma model is ours: noise,
decay, a cap), the muzzle and impact lights, surface-coloured debris (they keep one impact prefab a surface; our
bricks take the surface's colour), kill coins with trails. **Not to copy**: their stretched streaks and fire puffs
(our particles are pixels, never turned: section 30), a physics push on every enemy from every bullet (we shove only
by `Knockback`, the flinch covers the rest), the white screen flash (theirs is for a repair), slow motion on a level
up (our card pick already holds the match).

### The six in the game, where and how

- **Corpse ash** (`EnemiesController`, `stepCorpseHighlight`, `Tune.CORPSE_ASH_*`): after the killing blow's white
  flash, the corpse's own Highlight fills in ash (38, 36, 42) to 0.35 transparency over 0.3 s, ragdolls and death-clip
  corpses alike. **Our enemy rigs carry their texture as `MeshPart.TextureID`, not a SurfaceAppearance**, so
  `Color` cannot tint them and performance/13's cheap SurfaceAppearance tint does not apply; the body's own Highlight
  is the one tint left, already counted and already the first to give way over the 255 cap. So in a full crowd the
  ash gives way when it would matter most; under 215 alive it shows.
- **The overkill head** (`enemyImpacts`, `throwHead`, `Tune.HEAD_*`; `thrownPieces.ThrowHero`): the kit's `Brick` in
  the skin's colour from the top of the body, thrown 34-40 studs a second up and 6-10 away, the highest thing in the
  burst, bouncing three times at 0.62 (rebound capped at 30, not the 16 every other piece has), lying 1.2 s, then
  sinking, with pixels dropped every 0.7 studs through its first two bounces. A hero piece is a `THero` on the piece
  (nil on every other piece, which keeps Tune's numbers), so the other owners' pieces are untouched (section 31's
  rule). Each trail is its own emitter on its own attachment, four taken in turn: one emitter fired from two heads in a
  frame would draw once (section 6, "One burst per emitter per frame").
- **The shot's zoom** (`WeaponController.ShotFov`, `Tune.SHOT_FOV_*`, read by `TweensController` and the lobby's
  `RangeController`): a gun that is no stream (`FireInterval` 0.25 s or more) narrows the view by 0.8 plus its kick in
  degrees, at most 4 (the Revolver about 2, the Heavy Sniper 4), half while focused, easing back with a 0.2 s time
  constant. A bigger punch replaces what is left; a view at rest is not written.
- **The barrel smoke** (`gunFx`, `stepWisps`, `Tune.WISP_*`): shots no more than 0.3 s apart are one stream; one that
  ran 0.5 s or longer leaves faint grey puffs (the kit's own `Puffs` sprite, 0.78 transparency at best, 0.25 to 1.5
  studs, rising at 1.4 under drag 1) off the muzzle for 2 s, up to 9 a second for a 1.5 s stream, thinning to none; a
  new shot stops it. Every kit's Muzzle has `Puffs`, so every gun smokes. First person draws it at half size.
- **Crits** (`GunsCore.Tune.CRIT_*`, `WeaponService.shoot`): one roll a trigger pull at 10%, every pellet doubled,
  flown shots too. `Enemies.DamagedMultiple` / `KilledMultiple` carry the flag (EnemiesService's `DamageMultiple` and
  `KillMultiple` take it); the client draws the `Crit` tier (`enemyImpacts`: the Overkill template's Bloom, Core,
  Frame and Flecks at 0.8 of its size through `TTier.Template` / `SizeShare`, a pool of its own) and the `Crit` number
  (52, white to orange to red), and `Enemies.Crit` over the hit (Sounds.md section 8, "The crit"). The lobby
  range has none.
- **Overkill keeps the pierce** (`GunsCore.Tune.OVERKILL_PIERCE_KEEP`, WeaponService's pierce loop): a body whose
  damage this shot, times the Damage card (`EnemiesService.LandedDamage`), reaches 4x its max health costs the pellet
  no pierce, and the pellet goes on at 75%. The client still lines the bullet up by the gun's own pierce
  (`GunsCore.LineUp`), so its drawn line can stop a body short of the last one the server burst.
- **The jackpot** (`RoundCore.JACKPOT_*`, `RoundService`'s kill Gold; `CoinsController`'s `Jackpot`): 2% of kills that
  are no boss's pay 5x their Gold; `Economy.Coins` says so, and up to 22 coins are thrown all round 1.7x as high and
  1.3x as wide, hanging over 0.7 s, under the Overkill template's layers in gold. Silent but for the coins.

Balance: a crit is +10% to every gun alike, the jackpot about +8% to kill Gold, the pierce refund helps a heavy gun
in a weak crowd. `tools/lune/guns.luau` and `run.luau` model none of them yet.

### Films before ideas (`Assets/effects/gng`, its README)

`preview_gng.luau` films each idea twice through the game's own effect modules, Before as the game drew it and After
with the idea added in the film alone, and `preview.sh [scenes]` lays the pair side by side (`preview/<Scene>.mp4`).
Mode `Game` films a scene through the game's code with nothing added: run it after an idea goes in. What making them
taught:

- **Show a reference's ideas as films before building any**: the user picks from films, not from a list.
- **A film is two passes**: record the scene (the script moves `Workspace.CurrentCamera`; ror keeps `camera.json`),
  hold the pooled parts' jumps (`trex/fix_playback.py`), play it back along `--camera-track`. A field of view punch is
  only seen this way.
- **A sound film**: log every cue as `SND ...` (the stand-in SoundsCore does it for the modules; a scene's own cues
  with `trexSounds.Lead`), then `trex/mix_sounds.py` with ONE `--gain` for both halves, each its own file: a
  side-by-side carries one soundtrack.
- **Frame it as the game does**: a stand-in player holding the gun, the camera over its shoulder, 10 studs or more
  behind the muzzle (closer, the muzzle's rings fill the frame and coins fly into the lens); bodies spread wider than
  their arms' span; corpses seen from above (from a player's height they fall behind the standing ones). First person:
  the gun low and to the side, its back past the eye, its casings left out (at the box's size they fly huge through
  the lens).
- **The older films have gone stale**: `guns/preview.sh` and `trex/preview_hits.sh` no longer run (their stand-in
  Core lacks `GunsCore`, which gunFx requires now; `preview_hits` still uses `gun.Fx` and `StarterSmg`).
  `gng/preview_stubs` has a Core that works: point them at it when they are next needed. `gunFx.Shot`'s boss hit now
  needs its `At`.
- **Tool paths in the script**: the scratchpad is cleared mid-session; `gng/preview.sh` defaults `ROR_REE`,
  `ROR_ROBLOX_CONTENT` and `ROR_RUR` to this machine's places when the environment names none.

### The Fireball's (2026-12-03: two filmed, the tail taken)

- **Where it is**: the flight and the burst are prefabs (`GameObject/fireball.prefab`, `FireballExplosion.prefab`); the
  cast is not. `TriggerFireballFx` switches on an object in `Scenes/MainScene.unity` (an arms rig with its
  `GrenadeModel` off), so the ball is never in the hand: an arm throw, the ball spawned at release. A scene object is
  read by cutting its subtree out of the scene (the GameObject, its components, its Transform's children, down) into a
  file `psdump.py` reads; the scene is 8 million lines, so cut it by the `--- !u!` document headers, never parse it whole.
- **Taken, the tail**: `FireTrail` lays a flame every third of a unit by distance (rate over distance, life 0.25,
  yellow to orange to red) and `SmokeTrail` soot every 0.43 (life 0.6 to 0.7). A Roblox emitter has no rate over
  distance; ours is emitted from a box's volume stretched over the way the ball came each frame (section 56).
- **Not wanted, the flicks**: `Flicks` throws 30 to 35 burning chunks every way, life 1.2 to 3 s, its size held to 0.76
  of it, and **collision on (bounce 0.5)**: they land and lie burning round the blast. The first film threw ten
  particles that fell through the floor among the burst's own pixels, and the user could not see a difference; refilmed
  as cubes stepped in code with a floor bounce, it showed, and was not wanted. **Read every module a reference effect
  has on (collision, sub-emitters, inheritance) before filming it**: the one left out was the idea.

## 51. Kill All The Monsters: an explosion's glow (built 2026-12-01 on the rocket, liked, then on five more; seen in ror, unplayed)

The user: "The explosion of the grenade launcher looks ~better (has more little details) than the explosion of the
rocket launcher. Make the one of the rocket launcher better, with glowing vfx, like the ones of BeACastleLord." The
rocket's blast was one yellow blob of big squares under soot; the grenade's read richer only for its thin glowing
shrapnel. Five layers of light made the difference. The user liked the rocket's and asked for them on the other
explosions, and for this section so the next effect starts from them.

### The five layers

Functions in `Assets/effects/pistol/make_pistol_effects_rbxmx.py`, which every generator imports as `kit`:
`kit.afterglow`, `kit.rays`, `kit.streaks`, `kit.pops`, `kit.glints`. The numbers are the rocket's, for its 17.5 stud
blast (`kit.GLOW_RADIUS`), with a fireball of pixels 3.4 to 7 studs out to about 9.

| Layer | Sprite | Life | What it does | Why |
|---|---|---|---|---|
| `Afterglow` | soft | 0.4 to 0.5 s | one glow 14 growing to 20 studs, 40% see-through, behind the fire (ZOffset -0.5), pale to the hue to deep | the bloom is gone in 0.13 s; this keeps the fire standing in light instead of going out with the flash |
| `Rays` | block, VelocityParallel, Squash -2.8 | 0.16 to 0.26 s | 12 to 16 bars thrown every way at 34 to 52, Drag 9: they open, hold and die where they stop; 30% see-through, Brightness 2 | light, not things (BeACastleLord's ray rule: even width, light falling away, faint ones overlapping) |
| `Streaks` | block, VelocityParallel, Squash -2.4 | 0.3 to 0.5 s | 18 to 24 thrown at 60 to 110 in an 80 degree cone up, falling at 45, white-hot to the hue to ash | the grenade's shrapnel on arcs: the "little details" |
| `Pops` | block, half light | 0.55 to 0.8 s | 6 to 8 thrown at 45 to 70, Drag 5 (they stop 13 to 20 studs out, past the fireball), nothing for 40% of their life, then 2 to 2.8 studs white-hot cooling through the fire | the blast rolls on round its edge after its heart is gone; a delay with no delay property (the echo ring's trick, section 30) |
| `Glints` | block | 0.7 to 1.2 s | 14 to 18 points 0.8 studs across drifting out at 16 to 34, their see-through flickering (0, 0.7, 0, 0.8, 0.1, 0.75) | a twinkle left after the fire, BeACastleLord's sparkle |

Each takes its kit's colours (a pale, the hue, a deep, what it cools to) and a `size`; `reach` (speeds and fall)
follows `size` unless given. For a blast of another radius pass `radius / kit.GLOW_RADIUS`, or the ratio of its heart
to the rocket's 9 when its heart says more than its reach:

| Explosion | Scale | Colours | Counts (code) |
|---|---|---|---|
| Rocket Launcher (`RocketLauncherFx.Blast`) | 1 | the rocket's fire | `gunFx` LOOKS |
| Grenade Launcher (`GrenadeLauncherFx.Blast`) | 12 / 17.5; no Streaks (its `Shrapnel` is them) | high explosive | `gunFx` LOOKS |
| Exploding Zombie (`TelegraphFx.Blast`) | size 1.5 / 17.5 a stud of radius, reach 15 / 17.5 | the warning's, recoloured per palette (`RECOLORED`) | `telegraphFx` `BLAST_GLOW` |
| Orbital Cannon's slam (`HumanFx.OrbitalSlam`) | 1.8 | the beam's red | `orbitalFx` `SLAM_GLOW` |
| Decoy's pop (`HumanFx.DecoyPop`) | 12 / 17.5 | the doll's pink | `decoyFx` `POP_GLOW` |
| Nuke (`NukeFx.Blast`) | 2.2 | gold fire | `nukeFx` `GLOW` |

A layer keeps its name in every kit, so a count table is one entry a layer, and every kit's emit skips a layer its
template lacks: the code ships before the user pastes the new templates.

### What the renders sent back

- **Pure light over the sky burns to white boxes.** The pops at LightEmission 1 hung round the blast as white squares;
  at half light (`kit.SHAPE_EMISSION`, as the fireball) they keep the fire's colours.
- **A pop thrown with the fire goes off inside it**, unseen (20 to 40 studs a second stopped within the fireball).
  Thrown past its edge, it reads.
- **Glints at 0.45 studs were nothing from 25 studs away**: 0.8.
- **A small heart wants its glow bigger than its reach says.** The Exploding Zombie's heart is 0.8 studs a stud of
  radius against the rocket's 1.5 (26 at 17.5): drawn at its own radius the glow did not read, at 1.5 times it does.
- **A kit that already throws its own rays and flecks gains nothing.** The Eye Book's burst was tried, filmed the same
  as before and taken back out: the glow is for a blast that reads as a blob. Look at what the kit already draws first.
- **Every layer stays inside the blast from over the shoulder** (`rocket_shooter`, `grenade_shooter`): check each
  explosion from the shooter's camera too.

### Checking it (what cost time)

- **Render the Before first, before touching any source.** Every preview script regenerates its templates from the
  generator, so a before rendered after an edit is an after. A lost before is rendered from a copy of the generator
  with the new layers stripped and `HERE` set to the kit's folder.
- **A frame sheet across a whole clip misses a blast of a fifth of a second**: sample its own half second at 10 fps,
  before above after.
- **A preview that draws nothing is broken, not the effect.** Read its log's `"status"` (`yielded` is a harness
  waiting forever, with no error) and `script error` lines before judging a render. The abilities and items previews
  had rotted as the game moved on (`enemyImpacts` moved to GlobalClient, `fxBudget` began requiring
  GraphicsQualityController, `orbitalFx` TimeCore, the decoy's doll copyCharacter, which requires BodyPoseController
  by the PlayerScripts path): they are mounted or stubbed now, and the harness copies `StarterPlayerScripts.GlobalClient`
  into PlayerScripts as the telegraphs' does. A wait on a moved module is found with prints in a scratch copy of the
  harness.
- In zsh an ffmpeg filter's `$F:text=...` reads as a path modifier on `$F`: write `${F}`.

Films, before beside after: `Assets/effects/guns/preview/rocket_blast_before_after.mp4`, `rocket_shooter_`,
`grenade_blast_`, `grenade_shooter_`; `telegraphs/preview/explosion_before_after.mp4`;
`abilities/preview/orbital_before_after.mp4`, `decoy_pop_`; `items/preview/nuke_slow_before_after.mp4`.

**Not seen in game yet**: the templates need `gun_effects_3.luau` and `gun_effects_4.luau` (the Game place and the
Lobby's, for the range), `telegraph_effects.luau`, `ability_effects.luau` and `item_effects.luau` pasted and the
places saved; the glow under the place's bloom; a crowd of Exploding Zombies going off together.

## 52. Kill All The Monsters: the Spatula, a swing, its polish and the bodies it bats (built 2026-12-02, seen in ror, unplayed)

Kit `SpatulaFx` (`Assets/effects/spatula`, its README), drawn by `src/Global/Client/Utils/spatulaFx.luau` from
`SpatulaController`; the swing's motion is `spatulaMotion` (pure, the game and the preview pose the same numbers). The
colour is the blade's own polished gold (section 46: a special keeps its own colour), white-hot at every punch.

| What | Template | How |
| --- | --- | --- |
| The polish, at rest | `Sparkle` (Image 97254705028279; `Shine` in a place without it) | the reference model's own spark (`make_spatula_sprites.py`, read off `the_spatula_anim.png`: a dot, a cross, a four-pointed star seven pixels tall breaking apart and cooling to orange, a 4 x 4 flipbook played once over 0.8 s), born in a box riding the blade and locked to it (a spark thrown at a point was left behind as the blade moved, a trail of them), every 0.16 to 0.4 s, up to three times as often as the flip charges; the mask's breath in the polish's own gold tint, a flash at each strike, brighter with the charge, shimmering when the flip is due (`spatulaMotion.Glow`) |
| The charge | the model's `Charge` cells | nine Neon cells in the blade's three slots (BlockyPack's `cells`), a row lit for each third of the way to the flip, rising from the shoulders to the tip; all three pulse while the flip is due, as the Eye Book's cube fills (first person's copy takes their Transparency) |
| The swing | `Slash` (a Trail) | two attachments moved onto the blade's root and tip each frame, a solid ribbon (no texture) lit only through the swing's cut (`spatulaMotion.IsCutting`: from the draw back's end through the follow-through), as BeACastleLord's sword trail is. Lit by the blade's speed, walking and turning lit it and the spatula trailed, and the soft glow stretched along it read as blobs, "particles circles" (the user, 2026-12-02) |
| The blade crossing the front | `Smack`, `Wave` | a flash and a 2.4 stud square ring facing along the swing at the blade's middle (its tip in first person); light streaks fanned flat across the sector, stopping at its reach (12 studs, grown to the flip's 16) |
| Its reach: the air | `Air`, `AirFloor`, `Dust` | a crescent of upright glowing streaks (the pixel sprite repeated along a curved Beam, 2.6 tall every 1 stud) sweeping out from 2 studs to exactly the reach over 0.26 s, and a dotted arc on the floor that stays a moment longer, marking where the damage stops; dust kicked up along it as it arrives. Each half of the sector is one Beam bent into a circle's arc (CurveSize 4/3 tan(angle / 4) of the radius) |
| A body batted | `Bat`, `Trail` | a ring and pixels where it leaves, then sparks off its middle every 0.025 s as it flies (the corpse's own ragdoll, thrown on SpatulaCore's flight by EnemiesController through `launches`) |
| The flip | `Flip`, the ghost | a big flash, a flat 8 stud ring, rays, hot streaks up, glints; a copy of the spatula's mesh grown 2.6 times about the grip (0.6 of that in first person) swung with the real one and fading 0.3 s after the strike |
| A flip's body landing | `Land` | a pool and a flat ring as wide as its burst (7 studs), the explosion's glow at that size (section 51), pixels and dust; a shake within 40 studs |

- **What a swing meets is the server's, what it throws is worked out on each client.** The server bats a body it
  kills along SpatulaCore's flight and bowls along that line; each client keeps the swings it saw (`launches.Swing`)
  and the bodies flying, and when the kill arrives (a round trip later) it throws the corpse on the same flight from
  where it stood, so the body flies through the bodies the server is hitting. A launched body is never burst as an
  overkill: it flies whole.
- **The preview's first crowd died to every blow** and the whole crowd flew on the first swing: it now takes the game's
  numbers (a wave 1 Basic's 33 health, the smack's 34, the bowl's 35%), where a bowl knocks a body back and only kills
  one already hurt.
- **First person**: the wave started at the eye and filled the screen with pixels, so it leaves 2.5 studs out along the
  swing and at 0.7 of its size there; the smack flashes at the tip, further from the eye than the blade's middle.
- **The air, from research the user asked for** ("an effect to show its range ... like air of the force"): melee reads
  when a quick effect shows the damage area (a bright arc in front, a ring on the ground growing out, a shake), gone
  fast; Roblox games draw slashes and wind as curved Beams. A soft glow stretched along the whole arc was bright only
  at its middle in ror and read as nothing; the pixel sprite repeated along it (Wrap) is the house look and reads.
  A Beam's ribbon lies along its attachments' Y and its curve leaves along their X (filmed in ror).
- **The reference's sparks were asked for by the user**, four-pointed stars that VFX.md 30 otherwise keeps out (a plus
  reads as a health pickup): they are the reference's own long-armed stars, gold and orange, never a fat plus.
- **The range shows it all**: a dummy the smack kills flies the server's flight (RangeService bowls the dummies on its
  line, as the match does), lies where it lands and hops back onto its stand to get up (RangeController's `flown`).
- **Played by the user in the Lobby's Studio (2026-12-02)**, in first person: the sparks and the meter's cells were
  liked as they were; the ribbon trailed as they walked and read as round blobs, and was rebuilt (the rules in
  section 30). Since then: the sparks locked to the blade and the cut's solid ribbon, seen in ror only, and the
  templates must be pasted again (`spatula_effects.luau`, both places). Silent until its sound round.

## 53. Kill All The Monsters: the Poison Flask, a throw, a break and a puddle that melts (built 2026-12-02, seen in ror, played by probe only)

The tier 3 Epic (PlanWeapons.md, Models.md section 27), asked for as "the most satisfying and juicier it can be". Kit
`FlaskFx` (`Assets/effects/flask`, its README), drawn by `src/Global/Client/Utils/flaskFx.luau` from `FlaskController`;
the throw is `flaskMotion` (pure: the game and the preview pose the same numbers). Its colour is its element's, the
poison green of the model's own ramp (section 46), its palest made mint: the ramp's lemon burnt to yellow under bloom.

**The throw is traced, as the grenade's.** The flask leaves the hand `FlaskCore.Tune.RELEASE` (0.15 s) after the
press, on the lob `GunsCore.Lob` traces from the head onto the aim (a `Lob` with `Bounce` 0 stops on the first surface
it meets); the server (`WeaponService/Spells/Flask`, `RangeService`) breaks it when it gets there, every client draws
the same arc from the same aim (`WeaponController.TraceLob`), its first leg drawn from the hand. Where it breaks,
`FlaskCore.Floor` finds the floor its puddle lies on (under a body or off a wall), on both sides.

| Moment | What it draws |
|---|---|
| In the hand | the poison breathing light (the mask, `flaskMotion.Glow`); `Held`: fumes curling off the stopper and pixel bubbles out of the wax, in a box riding the stopper and locked to it (section 52's rule) |
| The throw | the arm draws the flask back by the shoulder and over (`flaskMotion`'s keys and spring); at the release the held flask is hidden and a copy of its own mesh flies, tumbling end over end, shedding `Drips` (a dotted line of poison); `Release`: a puff and a ring at the hand; the hand follows through low and the next flask comes up from the hip, flaring (first person: under the screen) |
| The break | `Shatter`, +Y off what it hit: a white-green heart and ring, pale glass shards flying apart and falling, a crown of poison thrown up and a spray out that fall back, streaks, a green mist, the explosion's glow (section 51) at a splash's size: afterglow, pops, glints; the cork (a pink wax part) pops up spinning and lands on its side in the puddle |
| The puddle | smog, picked 2026-12-03 from four variants filmed against the old one (`variants/`, its README): `FogRoll` thrown 10 ways along the floor, puffs rolling out to the reach and slowing there; `FogBank` on for its life in a flat box over it, the smog churning low with glowing spores rising out of it (few big puffs: 6 and 7 a second); `FogCurl` at random spots on the edge, 6 a second, curls rolling back in, so where the damage stops reads; the bank's Rate and the curls are times the graphics Scale, read as each puddle is laid (a Rate and a one-particle burst are what fxBudget never thins: one player throwing nonstop into a crowd kept 412 particles alive at Scale 1, 187 at the lowest setting); `FogStain` a dark soft stain under it (one flat particle given its lifetime), the reach read from above; a green PointLight breathing. Its last 0.9 s the bank stops and its Acceleration goes up, so every puff still in it lifts off (still in sight about a second after the damage, rising) |
| A body in it | each tick a faint flash (`EnemiesController`'s `POISON_FLASH_TRANSPARENCY`), no flinch, no hit sound, `FogStir` (a puff and spores stirred up round its feet); the server's tick staggers nothing (`DamageMultiple`'s `isTick`), or a body standing in it would never land a blow |
| A body it kills | melts: never an overkill burst, its corpse's ash the poison's green (`MELT_COLOR`), `Melt` (a gush of bubbles, a column of fumes, drops, glints) |
| The view | a shake on any break near it (`FlaskController`'s `BREAK_SHAKE`, fading to nothing 45 studs off) |

What the renders sent back (`Assets/effects/flask/preview.sh`):

- **The glowing middle at a light green Neon was a yellow slab** under the place's bloom: a deep green at 40% see-through.
- **The puddle as parts, pixel rows of a dark rim and a Neon middle, was sent back by the user** (2026-12-02: "too
  pixelated and doesn't really go with the style that we have"), and the square ring at its reach with it. The floor
  effect the game has kept is the web patch, a smooth picture lying flat: the puddle is that now. The picture's
  first blob (metaballs, r squared over d squared) melted its lobes into one round disc and then a polygon; a smooth
  union of the circles' distances keeps them. A light tint over a grey fill read pale lime under bloom: the goo is a
  saturated green with little light of its own, its glow underneath faint.
- **The splat picture lying flat was sent back too** (the user, 2026-12-03: "I don't like the potion flask effect that
  leaves on the floor"). Four variants that differ in what they draw were filmed beside it (a see-through pool of
  goo, jelly domes as parts, smog, acid eating the floor: `variants/preview/solo_grid.mp4`, `play_grid.mp4`); the
  pick was the smog. The others stay on the bench.
- **The held flask's grey box** (the user, 2026-12-02): showing the flask again after a throw wrote Transparency 0 on
  every part of the tool, the unseen `Frame` (the box `buildGunTool` finds the gun's axes by) too. Only the parts that
  are drawn are hidden and shown now.
- **First person's wind-up and the way back from the hip came within 1.5 studs of the eye** and filled the right of the
  screen: first person's flask is kept 3 studs out (`flaskMotion.Tune.FIRST_PERSON_NEAREST`) and the grab is forward.
- **A wind-up of 0.05 s read as a push**: 0.08 to the draw back, the release at 0.15.
- **A MeshPart's MeshId cannot be set by a script and ror's `--set` only reaches parts there at load**, so a flying
  copy of the gun drew nothing: the preview puts the mesh on a SpecialMesh (scriptable), which a copy keeps.

**Not seen in game yet**: `flask_effects.luau` (the smog in it, no picture of its own) needs pasting into both places
and saving; the smog on a real map's slopes and decks; a melt under the real corpse Highlight. Silent until its sound
round (the throw, the flight, the shatter, the smog, a body in it and melting).

### The Potion Flask's five potions (2026-12-09, seen in ror, run in a lobby playtest)

The flask became the Potion Flask (PlanWeapons.md, tier 1's Mythic): each throw is one of five potions and every 8th
the big one (FlaskCore). How the kit follows:

- **One kit, painted.** Everything above is authored in the poison's green and `flaskFx` paints it per throw
  (`kitLayers.Painted` with `fxPaint.Of(GREEN, colour)`, the held fumes, the drips and the smog's bank through
  `fxPaint.Apply`): only the green family moves, so glass, glare and the wax cork keep their own colours. The colours
  are the middle tones of the model's ramps (`flaskFx`'s `COLORS`): frost (120, 196, 246), fire (236, 84, 30), shock
  (244, 222, 40), curse (160, 70, 220). The puddle's light, a body's sizzle and its melt (and its ash,
  EnemiesController) take the colour of the puddle it stands in (`flaskFx.PotionAt`).
- **Each potion's own extras over it**, in their own colours (`make_flask_effects_rbxmx.py`, the potions' section):
  `Break<Potion>` where it breaks (frost: shards that glint and fall, a pale ring, a cold breath, hanging glints;
  fire: flames rolling up, thick sparks, embers that hang, smoke after; shock: long bolts in its first frame, sparks
  flung past, a crackle that hangs; curse: a violet ring, shadow wisps, motes pulled up; poison: a boil of bubbles), and
  `Puddle<Potion>` running in the smog's box for its life (frost glints and a low breath, flames and embers, sparks
  and short arcs, wisps and motes, bubbles), their Rate written for a 9 stud puddle and scaled by the area.
- **The big one** throws the shatter at 1.5 times (`FlaskCore.Tune.BIG_REACH`, its splash's growth) with `BreakBig`
  over it (painted: a second ring, the explosion glow's rays and streaks, pops and a taller crown), the view shaken 2.2
  times as hard from 1.6 times as far (FlaskController). In the hand it is the potion's look grown 1.45 times about the
  grip (FlaskController's `palmOf`; first person's copy takes the Size through ViewmodelController's mirrors), glowing
  1.8 times as bright, with `HeldBig`'s glints and halo round it.
- The films: `Assets/effects/flask/preview.sh` (`play`, `close_<Potion>`, `big_<Potion>`, `top`, `fp`), sheets in
  `preview/`. The new templates are in the Lobby place (saved 2026-12-09); the Game and AFK places still need
  `flask_effects.luau` run into them (`tools/studio_mcp.py run game|<afk> ... --save`): until then a match draws the
  potions painted with no extras.

## 54. Kill All The Monsters: the Lightning Staff, the reference pack's lightning, a chain and a thunder strike (built 2026-12-02, redrawn whole 2026-12-03, seen in ror, run in a probe)

Kit `LightningStaffFx` (`Assets/effects/lightning`, its README), drawn by `src/Global/Client/Utils/lightningFx.luau`
from `WeaponController` and `StaffController`. The mechanics (Models.md 28, Balance.md section 3): the bolt is a plain
shot that jumps on from the body it stops in to the nearest body not yet struck within 13 studs, four times, 0.05 s
apart (`TGun.Chain`: the server picks the order with `GunsCore.ChainOrder` and tells every client, `Weapons.Chained`);
every 6th cast calls a thunder strike down on the floor where the shot stopped, 0.3 s later, on everything within 10
studs (`TGun.Strike`: every side knows which cast from its count, `GunsCore.IsStrike`).

**The look is the reference pack's**, asked for by the user after the first round ("look at the effects and animations
of Awakened Mage (SamusDev)"): its `thunder_strike` and `thunder_teleport` pictures read pixel by pixel. Its lightning
is violet and lilac with a white flash, and each bolt plays a beat: white flash, dark violet, lilac again, broken into
runs, a dust of pixels. Its staff skill calls a strike from above on the 4th hit of a combo (three bolts a tick apart,
a crack in the floor, rubble, smoke, the 7 nearest within 5 blocks hit). Both are reproduced: the colour overrides the
crystals' teal of the first round (a special keeps its own colour, but the user pointed at the reference: the rule in
`held-weapon-effects`).

| What | Template | How |
| --- | --- | --- |
| Every line of lightning | `BoltCore`, `BoltGlow`, `BoltShade`, `BoltHalo` (Beams), the `<Shape>Core*` / `Glow*` / `Edge` frame folders | a strand: four Beams on one pair of attachments, ONE whole drawn bolt stretched over it (`make_lightning_sprites.py`: three shapes by length over width, short 3, mid 7, long 15, the nearest picked; four frames each in three stages: whole, broken, dust), bowed by the Beams' curve (each end leaning 0.12 to 0.32 to one side: a bow or an S); pooled per host (72) |
| A bolt's beats | | white flash (14% of its life), the dark violet beat (`BoltShade` alone, to 26%), lilac (to 50%), the broken frames (to 72%), the dust fading; each of the three beats another bolt (the pack's strike: a new shape a flash), held through it; a dark violet outline (`BoltHalo`, the `edge` picture as paint) round its whole frames. A crackle (forks, arcs) has no dark beat and swaps its picture 30 times a second |
| The cast | `Cast` (riding the staff), forks | a white-hot pixel in a small pool, pixels and sparks off the crystal's tip, two or three forks off it (none in first person), a blink of light |
| The bolt | a strand and a braid | 3 studs wide over 0.36 s, a thinner braid over 0.24 s; in first person it leaves the crystal 0.1 wide |
| Where a line lands | `Strike`, forks | a white-hot pixel, a 2.2 stud square ring, a pool, pixels and sparks flung out and stopping dead, forks, a light |
| Each jump | an arc | body to body, 2.4 wide, its ends following the bodies; a strike where it lands |
| A struck body | `Buzz`, small arcs | crackles 0.45 s, an arc across its chest every 0.06 s |
| The strike called | `Mark`, `Gather`, arcs | on the floor at once: a square ring as wide as its reach closing in, a violet pool, pixels rising; at the staff's head pixels and five arcs drawn in |
| The strike landing | three sky strands, `Thunder`, `Debris` | 0.3 s later three bolts from 55 studs up, 0, 0.05 and 0.1 s apart, 7, 4.5 and 4 wide; a white flash, a flat ring out to the reach (the ring is the hitbox), a pool, the explosion's glow (section 51) in violet, pixels and dust up, forks along the floor, the floor's stud bricks thrown up, a big light, the view's shake by nearness (`OnStrike`, as a blast's) |
| The charge | the model's `Charge1..5` (`StaffController`) | five nested violet cubes among the crystals, one more lit a cast: the cube grows to the strike, pulses while it is due, flares and goes out as it is spent (first person's copy mirrors their Transparency) |
| The staff at rest | `Crackle`, arcs | an arc among the crystals every 0.15 to 0.4 s, quicker with the charge, every 0.04 to 0.09 s once due and just after a cast; two or three pixels drifting off with each |

What the renders sent back, each a round of ror (`preview.sh`):

- **A Beam lays its picture's HEIGHT along its length.** ror samples a Beam's picture with its axes swapped
  (`beam.wgsl`'s `uv.yx`), calibrated against Studio with an arrow picture. A bolt drawn lying down came out smeared
  across the beam; the frames are saved standing up.
- **A Beam's Transparency is worked out at each segment's ends.** At `Segments` 1 the fade-in at one end and the
  fade-out at the other were blended across the whole bolt, and it was nearly clear. 24 segments.
- **ror draws nothing of a Beam whose Transparency starts at 1.** The fade starts at 0.95.
- **A strand faded by its Brightness must be additive light.** A core laid on as paint (LightEmission 0.35) went black
  as its Brightness fell. The paint layers (the dark beat, the edge) are switched on and off, never faded.
- **A white bolt over a pale sky is not there**: the thunder strike's flash vanished seen from behind the player. The
  pack's bolts are bright cores edged in a darker violet; `BoltHalo` is that edge.
- **A glow's faint tail raised (a square root) stood as a pane of glass** the width of the ribbon. The tail is cut off.
- **Lightning is a jagged walk, not a smooth curve.** Midpoint displacement read as a wavy wire; short straight runs at
  sharp angles (up to 70 degrees off the way) read as lightning. Its pixels were drawn half as long as tall along a
  tiled strand (`TILE_RATIO` 2.5), three thick; round 2 (below) draws whole bolts instead, the core one to three
  pixels in a body up to five.
- **The cast is small and has no rings**: the bolt leaving the crystal is the flash.
- **First person**: forks off the crystal and the gather's arcs at third person's size ran up out of the head to the top
  of the screen; there are no forks, and the gather is a third.
- **A strand is never moved to another host.** Strands were pooled across the world and the staff (its crackle rides
  it); a bolt whose attachments had ridden the staff was not drawn at all in ror once reused for the sky. Pools are per
  host now.
- **ror keeps what it read of a path**: a picture drawn again under the same name drew as the old one. The `--local`
  build names copies by their contents, and `preview.sh` renders `--no-service`.
- Seen from almost down a bolt's length (a camera beside the staff) ror picks a coarse level of its picture and the
  glow shows as a pale panel; not judged in Studio.

### Round 2: the user's recording of the range (2026-12-03)

The user recorded the staff at the lobby's range (`~/Videos/lightning.mp4`) and asked for better lightning. Read frame
by frame at 60 fps (`ffmpeg ... tile`), every shot was **a straight band with a sawtooth repeating in it**: a 26 pixel
strip tiled along the Beam every 7.5 studs, so a 40 stud bolt was five copies of one zigzag inside a ribbon its width,
holding one shape for many frames; its first beat a white plank 3 studs wide. Seen at the range's distances (30 to 60
studs, a high camera) none of that showed in round 1's renders, whose crowd stood 16 to 34 studs off.

The pack's own pictures (`samus2002_AWAKENED_MAGE/.../thunder_strike/thunder_strike_1..8.png`, a sheet at 6x) said
what was missing: **a bolt is drawn whole, end to end**, pointed at both ends and fat in its middle, its zigs crossing
its whole width at 40 to 60 degrees, branches that hook back, a white core in a lilac body in a hard dark outline.

- **Never tile a drawn bolt along a Beam.** A tile repeats as a sawtooth, and its zigs can only wander inside the
  strip, which reads as a band however jagged the tile. Stretch one whole bolt over each strand (TextureMode
  Stretch) and draw it in a few shapes by length over width, the strand taking the nearest: three (3, 7, 15) keep a
  pixel within about 1.5 times its drawn length. Its ends are then the picture's own points.
- **Bow every strand with the Beam's curve**: both attachments' X axes lean off the line toward one side
  (`CurveSize` a third of its length each), so a long bolt is never straight. A Beam leaves Attachment0 along its X
  axis and comes in to Attachment1 along its X axis. Checked on the engine (every strand curved), and in ror.
- **Two scales of jag**: legs of 6 to 16 pixels with a long one of 18 to 36 now and then, swinging across the strip,
  their middle drifting slowly off the strip's (legs of one length zigzagged in an even rhythm; legs 20 to 55 apart
  were a worm's gentle waves), and kinks of 2 to 5 pixels inside each leg.
- **One light Beam draws a white core in a lilac body**: the core opaque, the body at 0.3, tinted lilac at
  Brightness 2, so light past 1 saturates white in the middle only. The glow round it is never on the body: added
  there, the whole body went white and close up the bolt was a slab.
- **A bolt holds its shape through a beat and is another at the next.** Round 1 swapped tiles 30 times a second, which
  read as one frozen shape; whole bolts swapped that fast would jitter. Crackles still swap fast.
- **Measure at the distances the player sees.** `preview.sh high` is the range's camera with the crowd as far off as
  its targets (`Depth`) on its tan floor (`Floor`); `preview/round2_vs_recording.mp4` is the recording beside it.
- **The recording was cyan, the kit violet**: the Lobby's Studio held the violet kit, unsaved, so the client recorded
  played an older saved copy (round 1's teal, its wide glow a pane of glass). A recording that does not match the
  place's templates is another copy of the kit: say so before changing anything for its colour.
- **An Image id read off a Decal too soon can come back a digit short** (`long4_edge`: `7173459668679` for
  `71734596686795`, which draws nothing). `upload_sprites.py` now takes an id only once two reads agree; after an
  upload, check every id against its Decal.
- **A probe through the Studio MCP requires its own copy of a module**: `lightningFx` required in `execute_luau`
  drew strands nothing stepped (WeaponController steps the game's copy). The probe steps its copy itself.

**Not seen in game yet**: round 2's 84 pictures are uploaded (2026-12-03, `images.json`) and its templates
(`lightning_effects.luau`) are in the Lobby's Studio, unsaved; the Game place's still to paste. Run in a Lobby playtest
through a probe (a bolt, a jump, a strike: drawn, bowed, beats and stages in turn, no errors), never seen there: the
viewport took no pictures. Still to judge: the bolt and the strike under the place's bloom; the arcs on real rigs at a
real crowd's spacing. Silent until its sound round (the cast, the crack, each jump's zap, the strike's call and its
thunder, the crackle at rest).

## 55. Kill All The Monsters: the Laser Cannon, a beam held on (built 2026-12-02, seen in ror, unplayed)

The tier 4 Legendary (PlanWeapons.md, Models.md section 29), asked for as "the most satisfying and juicier it can
be". `src/Global/Client/Utils/laserFx.luau` on `Effects.LaserCannonFx` (`Assets/effects/laser`, its README), on the
five house sprites only: nothing new uploaded.

**The beam is a stream of ticks** (`TGun.IsBeam`): 54 damage every 0.1 s down the whole line (`Pierce` 99), each
body behind the first taking 40% of the one before (`TGun.PierceKeep`, in WeaponService, RangeService and
crowd.luau: Balance.md section 3). No new network event: each tick is a plain `Weapons.Fire` / `Weapons.Shot`, and
every client joins a shooter's ticks into one beam that lives while they keep coming (0.16 s for the shooter's own,
0.3 s for anybody else's). The shooter's own beam follows the aim every frame (`laserFx.Aim` from WeaponController's
step); anybody else's eases to each tick's target. Its line is the server's (from the eye, `sightCast` to the arena
or the range), drawn from the crystal.

| Moment | What it draws |
|---|---|
| It lights | the beam shoots out of the crystal over 0.07 s at 1.9 times its width, settling over 0.16 s; a white flash and two fat rings puffed down the shot; the view narrows 3 degrees and (third person) shakes once (`BEAM_FOV_PUNCH`, `BEAM_LIGHT_SHAKE`) |
| On | three ribbons: a white-hot core in a solid red body in a faint band of red light, throbbing at 13 and 29 Hz with a jitter, widening and brightening over 1.4 s of steady fire; two rows of glowing pixels racing down it (`block` wrapped, 95 and 140 studs a second); square rings flying down it that die where it stops; pixels shed off its side; at the crystal a flickering glare, a white heart and pixels spat off the claws, a red light |
| Where it burns | a pool of light on the surface, a white heart, molten pixels sprayed that fall, hot sparks, a column of orange pixels rising, embers, dark smoke, a square ring pulsed out every 0.16 s, the surface's own stud bricks torn out in its colour (9 a second), a red light |
| Its first touch on a surface (at most every 0.35 s) | a small blast: a fat square shock, a big heart, pixels thrown out and the explosion glow (VFX.md 51) at about 0.6 |
| What a sweep writes | a **scorch** every 0.9 studs its end moves (laid along the way it moved, up to 6 a frame, so a fast sweep leaves no gaps), 3 studs, paint as the Orbital Cannon's ember, cooling white to orange to red to black in 1.1 to 1.35 s under a white-hot melt that fades in a third of a second; while it cools (0.9 s) the line gives off embers, licks of flame and wisps of smoke (`stepTrail`). Short on purpose: at 4 s players could write with it (the user's call) |
| In the air | at its range a soft fading glow, nothing thrown |
| Each body a tick goes through | a white pixel, a ring round the beam no wider than a body, pixels out of the far side, a puff of smoke |
| Let go | the ribbons collapse over 0.16 s, the outer light first and the core a hairline to the end; the crystal puffs; where it was burning goes out (a ring, a heart, embers, smoke); the cannon's back vents steam and red pixels (not in first person, where it is behind the eye) |
| The cannon | its head spins with the beam, its crystal counter-turns a beam late and runs on (Models.md 29), its reds glow hotter the longer it fires |

What the renders sent back (`Assets/effects/laser/preview.sh`, five films in `preview/`):

- **Red added as light over grass is orange, over a bright sky white.** The first beam was four additive ribbons and
  read as a white rod with a pink haze; rendered side by side, the additive body was salmon. The body is red PAINT
  (LightEmission 0) and only the core and the pixel rows are light.
- **A wide ribbon of haze is a hard-edged sheet close up**, brown as paint over grass: the outer haze went, and the
  glow is a narrow band.
- **Two ribbons on the same ends draw in no reliable order**: looking along the beam, ror drew the paint body over the
  core whatever their ZOffsets. The core has its own ends lifted 0.25 studs toward the camera each frame
  (`CORE_LIFT`); 0.08 was not enough. Over the shoulder, from the side and in first person it shows; a camera a few
  studs beside the crystal still loses it in some frames in ror. Check it in the engine first.
- **Fat rings off the muzzle are panes of glass from beside the cannon**: 2.0 and 1.3 studs, under a gun's.
- **A big soft glare at the crystal blew the over-the-shoulder view white**: 2.0 studs, mostly see-through, cooling to
  red.

Round 2 (2026-12-02, "more juice, take inspiration from the Orbital Cannon's trail; in first person the laser is too
tiny"): the ribbons half as wide again (core 0.55, body 1.5, glow 2.6); in first person they leave the crystal at 0.55
of that and end 1.7 times as wide (`CLOSE_START`, `CLOSE_FAR`), the crystal's layers at 0.45; the trail, the bricks,
the pulse, the landing and the going out above.

- **ror turns every flat particle an emitter has thrown when the emitter turns**: the scorch line on the floor went
  edge-on and vanished the frame its copy was turned onto a wall. Not checked in the engine; the scorch's copies are
  kept by the surface's rounded normal and never turned (`markCopy`), which is right either way.
- **The scorch at full light and 1.9 studs did not show**: it had to be the Orbital Cannon's ember, paint at
  `LightEmission` 0.25, big enough to overlap into a line, with the white-hot moment a separate square of light.
- The rising pixels cooled through pale pink over the sky and read as confetti: orange to red, held lower.
- **In the lobby it burned nothing** (sent back the same day): `sightCast` with no params casts at
  `Workspace.Arena`, which the lobby has none of, so the beam found no surface and went through the range's walls.
  The range hands its hall to `laserFx.SightParams` as it does to WeaponController and gunFx (RangeController); a
  new effect that casts must take it too.
- `preview.sh` mounts the T-Rex kit's stub SoundsCore: `thrownPieces` waits for the place's Sounds folder otherwise
  and the script draws nothing ("yielded").

Seeing it: `Assets/effects/laser/preview.sh [play|side|burn|cannon|fp]` from the repo root, on a stand-in of the
cannon's boxes (ror draws no Pixelated texture). In Studio the Lobby place has round 2's templates (pasted
2026-12-02 by script, **unsaved**); the Game place needs `laser_effects.luau` pasted and saved. Round 1's templates
draw nothing under round 2's code (no `Mark`, `Trail`, `Land`, `Quench`). Silent until its sound round.

**Not seen in game yet**: the beam under the places' own bloom and lighting (ror's additive blend is close, not the
engine's), first person from the real viewmodel (the film's is a stand-in at the hold's place), the ribbons' sorting in
the engine (the core's lift is for any renderer), a squad of four beams against fxBudget, and the firing path through
WeaponController (the Lobby playtest that day never loaded a profile, so no gun could fire).

## 56. Kill All The Monsters: the Fireball, a push, a straight flight and a burst that throws what it kills burning (built 2026-12-03, seen in ror, unplayed)

The tier 1 Epic (PlanWeapons.md, Models.md section 30), asked for as "the most satisfying and juicier it can be". Kit
`FireballFx` (`Assets/effects/fireball`, its README), drawn by `src/Global/Client/Utils/fireballFx.luau` from
`FireballController`; the cast is `fireballMotion` (pure: the game and the preview pose the same numbers). Its colour is
its element's, the model's own fire ramp (`make_fireball.py`'s `F`, white-hot to ember: section 46).

**The cast is traced, as the flask's.** The ball leaves the palm `FireballCore.Tune.RELEASE` (0.1 s) after the press
and flies straight from the head along the aim at `ProjectileSpeed` (120); the server (`WeaponService/Spells/Fireball`,
`RangeService`) bursts it in the first body or surface on its line when it gets there; every client traces the same
line from the same aim (`WeaponController.TraceLine`, padded as the server pads bodies) and draws the flight from the
palm to that stop in the same time.

| Moment | What it draws |
| --- | --- |
| Over the palm | the model's two pieces: the ball still, its flames (`Spin`) twirling round it, whipped up by each push; the mask flickering as fire does (`fireballMotion.Glow`: two waves and a shiver), stoked through the draw back; `Held` (a box on the ball's upper half, locked to it): tongues of fire licking up off its top and cooling, embers, a hot glow; a flickering orange light on the hand |
| The push | a short draw back by the shoulder (0.05 s) and a push straight out at shoulder height (the release at 0.1 s), the open hand held out a moment; `Release` at the palm: a flash, a fat ring thrown ahead, fire sprayed forward, a puff of soot |
| The flight | a copy of the held ball's two meshes turning over 0.07 s so its flames stream back, spinning about its way; `Trail` (riding it, on once it is 1.5 studs out, 7 in first person): fire pixels shed behind it cooling yellow to deep red, embers, wisps of soot, a hot glow; `Tail` (from the same moment, in a box `fireballFx` stretches over the way it came each frame, born anywhere in its volume, their Rate the ball's speed over a spacing, times the graphics Scale): fire a third of a stud apart and soot a stud apart, one unbroken tail; a flickering light that lights what it passes |
| The new ball | from 0.22 to 0.5 s after the cast a seed of fire (a Neon cube) swells in the palm turning, `Kindle` sparks spitting off it, its light coming up with it; the ball forms round it (`fireballFx.Form`: a copy of the held ball's own parts, grown about its middle, the ball from a tenth of the way, its flames from two fifths, each 7% past its size at three fifths of its grow on a back-out ease and settling to it), the seed fading into it; whole, the held ball shows where the copy was, with a flare of the mask and `Ignite` (a flash and a whoosh of fire up off it) |
| The burst | `Burst`, upright (off a wall by 0.8): a white-hot heart, a bloom, the explosion's glow (section 51) at a 6 stud blast's size, a ball of big fire pixels cooling through orange, sparks thrown up that fall, embers, a short column of soot; a light fading over 0.55 s |
| On the floor under it | `Ground`: a fat square ring out to the reach (the ring is the hitbox), its echo, a pool of light, a scorch that stays 3-4 s, cinders glowing on it, soot thrown out; `Burning` for 1.1 s in a flat box over it (its Rate times the graphics Scale): flames licking up off the floor, embers, a little smoke |
| What it kills | thrown out of it as a rocket's are (`Utils/blasts`, now carrying a `TBurn` for a blast of fire): `Burn` (flames and soot) off its middle every 0.035 s for 1 s as it flies, and its corpse chars to a deep ember red in place of the ash (`fireballFx`'s `CHAR_COLOR`, through `EnemiesController.startRagdoll`) |
| The view | a shake on any burst near it (`FireballController`'s `BURST_SHAKE`, fading to nothing 50 studs off, half in first person) |

What the renders sent back (`Assets/effects/fireball/preview.sh`):

- **A rigid R6 arm has no wrist.** A ball over the palm with the hand below the shoulder was drawn inside the arm: the
  palm sits on the forearm's top near the fist when the palm is up, on the fist's end when it pushes along the arm
  (`fireballMotion.PalmOnArm`), and the rest pose holds the forearm nearly level.
- **First person cannot shrink a posed copy** (its parts ride the held tool's own Welds at full size: a `Scale` under 1
  would split them), so it is kept small by distance: 3.7 studs out the ball and its flames stood half the screen tall
  over the crosshair; 6 studs out, low on the right, a fifth (`FIRST_PERSON_SHIFT`, the `Cast` hold's Grip and Reach).
- **The fire born at the ball's middle was inside it**: the held box sits on its upper half.
- **A flat ring round the new ball read as a glass plate**: the ignite is a flash and a whoosh up.
- **A ball of fire pixels lingering pale over a bright sky was one washed-out yellow blob**: the ramp leaves white and
  yellow by a fifth of a pixel's life and its pixels live long enough to show their orange and red.

What the user sent back (2026-12-03), and what it took:

- **"Upside down in the hand"**: every film had shown it (the main flame hanging, the skull upside down) and none was
  read for it; the effects were. The cause was the model's front (Models.md 30, Viewmodel.md 13), not the motion. **Read
  the held thing's own orientation in every film**, not only what flies off it.
- **"Just snaps into existence"**: the held parts went from Transparency 1 to 0 in one frame once the ball was whole,
  the seed and the flash hiding it only in part. A thing that comes back grows from its own parts: a copy, scaled about
  its middle (`Size`, its offsets off the middle, and a FileMesh's `Scale`, which its part's Size does not move), ending
  exactly at size on the frame the real one shows, so there is no swap to see. In first person the copy follows the
  held tool's transparency, so `Form` draws at `ViewmodelController.GetHandle()`, as every held effect does.
- **The tail, from Guns N Goblins** (section 50, "The Fireball's"): picked from a before / after film
  (`preview/idea_tail.mp4`). In first person it hardly shows: the ball is out of sight in a third of a second.

**Its preview is stale** (2026-12-03): `preview_fireball.luau` calls `fireballFx.Held(player, ball, ...)` and
`Form(player, look, drawn, ...)`, and both now take the host part after the key: fix it before rendering (section 30,
"In ror and ree").

**Not seen in game yet**: `fireball_effects.luau` needs pasting into both places and saving; the burst under the places'
bloom; first person from the real viewmodel (the film's arm is a stand-in at the hold's place); the burning corpses on
real ragdolls. Silent until its sound round (the push, the flight, the burst, the new ball).

## 57. Kill All The Monsters: the Boombox, a beat, its ring and the bass drop (built 2026-12-03, seen in ror, run in a probe)

The tier 2 Legendary (PlanWeapons.md, Models.md section 32), asked for as "the most satisfying and juicier it can be".
Kit `BoomboxFx` (`Assets/effects/boombox`, its README), drawn by `src/Global/Client/Utils/boomboxFx.luau` from
`BoomboxController`; the carry and the beat are `boomboxMotion` (pure: the game and the preview pose the same numbers,
Animations.md 24). Sound has no element's colour (section 46), so its mark is the party's lights on the model: each
beat takes the next lamp round the speakers (once round the colour wheel) and every hued layer is tinted to it; the drop
is every lamp at once.

**The ring is the hitbox, run out as the server's front is.** Every shot is a beat (`BoomboxCore`): its front leaves the
holder's feet RELEASE (0.06 s) after it and runs out at 60 studs a second to the gun's SplashRadius (10; the drop's 16),
each body it reaches on the holder's floor taking the blow as it passes; the server (`WeaponService/Spells/Beat`,
`RangeService`) and every client run the same front from the same feet on the place's clock.

| Moment | What it draws |
| --- | --- |
| At rest | the lamps breathing (the mask); a note of every lamp's colour drifting off the deck now and then (`Idle`); the box's own light (a PointLight in the last beat's lamp colour, its strength the lights') |
| The beat | the box pumps up as the speakers punch (the woofers' cones and the end radiators out of their rings, the antenna whipping), the lamps flash, the head nods; `Thump` under the feet (a pool of the lamp's light, a flat square ring, pixels kicked up); `Speaker` out of each woofer (two square rings puffed out as waves, pixels, a note rising) and `Bass` out of each end radiator; the ring (round 2, below): one unbroken line of light on the floor, a sound wave settling into the circle at its reach, with an equaliser's spectrum standing on it, lingering 0.18 s at its reach as the spectrum drops |
| The build | the drop's charge full (the display's bars and the deck's meter cells, a row a beat, blinking): the box hoisted and trembling, the cones buzzing, the lamps strobing, notes thrown faster |
| The drop | the box slammed onto the shoulder; three rings out, each 0.06 s behind the last in another lamp; `Drop` (a white-hot heart, the explosion's glow at a quarter of the rocket's size: afterglow, rays, hot streaks, glints, section 51) in every lamp's colour, `Disco` pixels whose colour runs round every lamp as they fly and fall, a fountain of notes; `DropFloor`: a wide pool of light, a fat flat ring, dust; each woofer's burst in a lamp of its own |
| What it hits | each body the front reaches flashes and reels away from the holder as a hit does (EnemiesController's flinch): the bodies "bob to the beat" on the ring's own timing; walking slowed after; and each throws a note in the beat's lamp (`Struck`, two and more pixels on a kill, at most 8 a frame), off `targetHits`, so the range's dummies do too |
| The view | a thump each own beat and a shake on the drop (half in first person), and anybody's drop within 40 studs shaking it by how near |

What the renders sent back (`Assets/effects/boombox/preview.sh`: `play`, `top`, `side`, `front`, `close`, `idle`,
`fp`):

- **Rings out of a speaker are a speaker's size.** At 2.8 studs a woofer's rings swallowed the box: 1.7 and 1.2 studs
  sit round the woofer (1.25 across). The notes went 1.1 to 0.75, the drop's heart 7 to 3.2 studs and its glow to 0.4
  of the rocket's: bigger, the drop was a white-out with the player inside it.
- **Lamps on the floor are half light.** At LightEmission 1 the floor's row and the bars burnt to white over the grass
  and every beat's colour was lost.
- **A tinted emitter recolours every particle it has out**, so the hued templates are copied once a lamp
  (`placeHued`), never retinted in place: a beat's notes keep their colour while the next beat's are thrown.
- **First person turns the box end for end** (`boomboxMotion.FIRST_PERSON_YAW`): carried as on the body, the eye sees
  only the face toward the head; turned, the woofers pump in view, the deck and its meter on top, low on the right 5.6
  studs out (a fifth of the screen). Its speaker bursts are drawn at half size there.
- **The box's light tints everything round it**: at a brightness of 3 the crowd near it went orange; it is held to 1.5.

**Round 2, the ring (2026-12-03).** Sent back: "you took out the ones of the spatula but those were separated to
reflect the spatula's holes; in this one there is no why they are separated", "make the actual range bigger than the
visible ring, always give the player a little more than they see", and "make the effects feel more musical".

- **A line with no reason to break is unbroken.** A sprite repeated along a Beam draws a row of dots; the Spatula's
  dots were its holes, the Boombox's were nothing. The ring is now 32 points round the circle joined by straight
  Beams, solid ribbons as the laser's beam is (section 55): `RingGlow` (a faint band of the lamp's light), `RingLine`
  (the lamp), `RingCore` (white-hot toward it). At 24 points the drop's 16-stud ring drew its corners.
- **What reads as music** (looked up: rhythm games keep the effect's motion, the hit and the sound on one beat, and
  music visualisers draw a circular spectrum mirrored so the ring has no seam, bars that jump and fall back as a
  meter's do): the line leaves as a sound wave (5 crests, 0.45 studs, running round) and settles into the true circle
  at its reach, where a hit is judged by eye; on it stands the spectrum (`RingBand` under a hot `RingCap`, its
  widths boomboxFx's), every point jumping to its own peak on the beat, the bass side tallest, mirrored round, each
  bouncing at its own pace and dropping through the linger (2.3 studs at the tallest, the drop 1.5 times and all
  bass, half in first person, where the drop's stood across the screen's bottom). The drop's two later rings are
  echoes: line only. Every body hit throws a note.
- **The band stands half under the floor** so its hot edge can share its points (`Wall` attachments at the
  spectrum's top, the band twice as wide): the floor hides that half; under a deck it shows from below.
- **The blow is dealt past what is drawn**: `BoomboxCore.Tune.GRACE`, 1.5 studs, the server's front that far ahead
  of the drawn one and that far past its reach (`HitFront`: `Spells/Beat`, `RangeService`, the tools). A body is
  drawn where the server had it a moment ago and the line has a width; a body the player sees the ring touch is
  always hit. Balance.md section 3 has what it cost.
- **Two woofers in one lamp drew one burst in game** (an emitter moved and fired twice in a frame, section 6; ror
  draws both): the hued copies are now handed out per frame as kitLayers' are.

Cost: a ring is 64 Attachments and 160 Beams, pooled; a frame of one writes 64 CFrames and 64 widths (the echoes 32
CFrames), and through its linger every layer's see-through. A probe at the range (2026-12-03) fired it: every layer
up through a drop, no error; no dummy stood in reach, so the notes off struck bodies were seen in ror only.

**Not seen in game yet**: the templates are in the Lobby's Studio unsaved, and `boombox_effects.luau` waits to be
pasted into the Game place; the lamps' glow (the films draw the colour map only: the group's images are private); the
ring and the bars under the places' bloom; first person from the real viewmodel. A probe played it at the range
(Models.md 32). Silent until its sound round (the beat, the drop, the build, the idle music).

## 58. Kill All The Monsters: the Dice Cup, a shake, a slam, two dice that tumble and blow by their faces, and doubles' giant die (built 2026-12-03, seen in ror, unplayed)

The tier 2 Mythic (PlanWeapons.md, Models.md section 31), asked for as "the most satisfying and juicier it can be". Kit
`DiceFx` (`Assets/effects/dice`, its README), drawn by `src/Global/Client/Utils/diceFx.luau` from `DiceController`; the
cup's motion is `diceMotion` (pure: the game and the preview pose the same numbers). Its colours are what it is made of
(section 46): the cup's gold, the dice's ivory and ink, the one's red.

**The throw is traced from a seed, as the flask's lob is from its aim.** `DiceCore.Throw` works out everything a throw
does from the head, the aim and the throw's seed (`DiceCore.Seed`: the shot's count and the thrower's character id,
which every side knows): the two faces (the seed's first two draws), where each die lands and the floor it rolls over
a stud at a time (a step up, a drop, stopping at a wall), and its moments (landing, stopping, blowing; doubles' crush).
The server (`WeaponService/Spells/Dice`, `RangeService`) deals it, every client traces the same throw with its own cast
and draws it on the same beats, and no network event was added: the faces cannot be chosen by firing, as each shot
moves the count on.

| Moment | What it draws |
| --- | --- |
| In the hand | the cup mouth up before the chest, its dice showing in the mouth; now and then (2.6 s, give or take 1.1) the dice clatter in it on their own Welds; the gold breathes (the mask's EmissiveStrength, `diceMotion.Glow`), brighter with each throw's luck; `Glints`: a gold glint on the rim now and then; the luck (round 2): a gold pip orbiting the mouth for each throw since the lucky one, popping in with a `Pip`, five closing the circle |
| The shake | three hard jerks side to side in 0.17 s (14 a second), the mouth swinging with them, the dice rattling in it (`diceMotion.Rattle`: each on its own beat, knocked and turned), cocked up and back |
| The slam | thrust forward and down, the mouth at the aim, the dice leaving at `DiceCore` RELEASE (0.22 s); `Spill` at the mouth: a flash, a gold ring thrown ahead, gold pixels and a puff after the dice; the gold flares |
| The toss | each die a copy of the held one's mesh, growing from its size in the cup to 1.8 studs over its first 3 studs out (9 in first person), spinning about a slant axis, on an arc of 1 to 3.2 studs, its spin ending exactly on the turn it lands in; `Trail` from 2 studs out (6 in first person): small ivory pixels and gold glints, over a gold ribbon (a Trail, round 2); a gold light on it |
| The tumble | landing in a `Clack` (dust, ivory chips, a thin square ring); then over its edges along the floor, a quarter turn a die's width, its middle rising and falling as a cube pivoting on its edge does (`half * (sqrt2 * sin(45 + turn) - 1)`), each face slapping down in a smaller `Clack`, slowing to a stop on the face it rolled (the landing's turn is worked back from the face: the rolled face up, square to its way); its number over it from the landing, ticking through the faces that come up (round 2) |
| The stop | rocked back on its edge and settling; its number locks over the crowd's heads (6.2 studs over the floor): a punch past its size and a rock, a white shine across it, `Lock` (stars and pixels round it); `Reveal` at the die by its face (a sad grey puff for a 1, stars, a heart and rays up for a 6); `Charge`: gold rising off it, a glow; it swells 18% and trembles, its light coming up |
| The blow | 0.2 s after the stop (`DiceCore` SETTLE), by its face: `Blow` upright (a white heart, a bloom, the explosion's glow of section 51, little dice faces and gold stars thrown out, ivory chips, gold sparks, dust) and `Floor` (gold glitter left lying, dust thrown out), both grown to the face's reach (2.25 studs a 1 to 6.75 a 6, the middle to a side of its square) and throwing fewer for a low face (55% at a 1); the reach drawn as a soft square gold line square to the die, its corners cut (round 2, Beams); a light; the number rises and shrinks away; what it kills thrown out of it (`Utils/blasts`); the view shaken by the face, a 6 nearly three times a 1 (`DiceController`) |
| Doubles | no blows: once both have stopped (their numbers up) they rise spinning to 7 studs over the spot between them, their numbers shrinking into them, and fuse in `Fuse` (a white flash, a gold ring, gold pixels); the giant gold die (4.6 studs, gold foil, its pips ink and the one's red, the doubled face on top and its number over it) grows in as it drops, its shadow growing under it from the fuse; it lands in `Crush` and `Quake` (the blow's layers bigger, gold chunks, a column of dust, a wave of dust rolling out) at the giant's radius, the view shaken hardest, hops, sits half a second and breaks up in `Shatter` (shrinking away, gold chunks and pixels flung out) |

What the renders sent back (`Assets/effects/dice/preview.sh`):

- **Glints laid along a fast thing's way hang where they were born.** The dice's trail glints, bright and a third of a
  stud, bloomed into white blobs beside the cup after the dice had gone: the trail starts 2 studs out (6 in first
  person) and its glints are small and dim.
- **A thing that grows as it leaves the hand grows by distance, not time.** Grown in 0.16 s, the dice filled the first
  person view leaving the cup.
- **The dice stop in the crowd, so their numbers go over its heads**: drawn just over a die, the bodies hid them.
- **Gold plastic reads beige under the sky**: the giant die is gold foil in a deeper gold.
- The first renders, at 46 damage, showed blows 5 to 11 studs wide; Balance.md section 3 narrowed them (3.5 to 9.5).

**Round 2 (2026-12-03).** Sent back: "the dices feel underwhelming compared to something like the boombox that have
prettier vfx, go on more with the luck path of the dices, having a throw with more luck every 6 throws", "it snaps the
player arm instead of going smoothly", "the numbers with a black background look cheap, also the numbers glow too much
to be actually readable", "look in the web how to make luck and dices into vfx".

- **What was looked up**: crit and lucky-roll effects (a distinct settle effect for a crit, waiting until the dice have
  settled to play it), a slot machine's anticipation (reels slowing before they stop, the pause before the burst, the
  burst on the frame the result shows), Balatro's layered feedback on each scoring event (shake, particles, the number's
  animation, sound) and its multiplier catching fire as luck builds, and floating damage numbers (a dark stroke round a
  bold number reads on any background; glow does not).
- **The luck is shown building, then paid out.** Every sixth throw is lucky (`DiceCore.IsLucky`, the server's count,
  so every client agrees): a gold pip a throw orbits the mouth (`diceFx.Held`), the cup's gold lights brighter with each
  (`DiceController`), and at five the pips spin fast and pulse and gold stars and clovers rise off the cup (`Luck`); the
  sixth pulls them into the mouth and throws gold dice (dice of parts, as the giant is) on wide white-gold ribbons out
  of a burst of rays, stars and clovers (`LuckySpill`, `LuckyTrail`); their numbers are gold and shine again and again,
  and each blow adds `LuckyBlow` (rays, a shower of stars and clovers, gold coins) and a harder shake.
- **A number is a reel, then a lock.** From the landing it shows the face that is up (worked out from the die's turn),
  ticking as each comes up; at the stop it locks (a punch past its size, a rock, a white shine sweeping across), the
  face revealed under it. A 1 gets a sad grey puff, a 6 rays (a 1 must still feel fine: the puff makes it a joke, not a
  miss).
- **A number is paint in pixels, never Neon or a plate**: each pixel its face's colour, a darker shade of it below and
  right, an ink outline round both. Drawn as parts, the pixels' shaded sides went olive and grey under the sky: it is a
  BillboardGui of frames now, unlit (LightInfluence 0), so its colours are exact in sun and shade and a frame of it is
  one write. **Three pixels across, an outline closes a digit's hole** (the 6 read as a block): the font is four
  across. **Abutting frames leave hairline seams** as each edge rounds to a screen pixel alone: each pixel overlaps the
  next by 0.06.
- **Luck has its own pictures** (`make_dice_sprites.py`): `luck`, a four-pointed star, a small one, a twinkle and a
  four-leaf clover (white, each layer tints it gold), and `faces`, little dice faces (a 6, a 5, a 3 and a red 1) a blow
  throws out. **White-hot stars and Neon pips bloom into white blobs**, their shapes gone (the cup film): every star is
  gold from birth, the pips a deep gold. **Stars dragged to a stop at the mouth bunch into a cloud**: the lucky spill's
  fly.
- **The reach is a square, as a die is** ("circle effects on the floor are not really the go for this because the
  dices are square"): an unbroken gold line, square to the way the die rolled (its sides are, `DiceCore.Throw`'s
  landing turn), its corners cut a fifth of the way in as a die's are rounded, each side a Beam on its own two
  Attachments run on past its corners by tan 22.5 degrees of its width so the cut corners' joins close. **Soft, one
  gold** ("I don't like how the square effect looks so sharp... it's the colors and how much they change"): drawn as
  a white core in a solid gold line in a faint glow, with a flat gold pool inside, popped on whole, it was three hard
  steps of brightness. It is four layers of one warm gold now, wide and faint under narrow and brighter (2.2 to 0.24
  studs, 93% to 60% see-through), all light, faint enough that together they stay gold (brighter, they added up to
  white under the bloom), no pool; eased out from 60% of its reach over 0.2 s while it fades in over 0.07, then faded
  on a smooth curve by 0.6 s (`diceFx` RING_*, RING_LAYERS). The giant's crush and its shadow are square too, and it
  lands square to the throw. **The hitbox is the same square** (`DiceCore.InBlow`), dealt GRACE (0.75 studs) past
  its drawn sides: a body seen inside it is always hit. A square reaches further than a circle of the same reach, so
  the reaches came in (2.25 to 6.75 studs, Balance.md section 3).
- **The arm** (Animations.md 25): the fist is fixed to the cup and the keys keep their speed through each other.

Films: `luck` (six throws from a fresh cup, the sixth lucky), `lucky`, `luckyclose`, `numbers`, `cup` (the cup ready,
its luck orbiting), and the earlier ones redrawn.

**Round 3 (2026-12-03).** Sent back: "each number going up should make the dice bigger and stronger, getting a double
6 should be insane", "each 36 throws the player throws 3 dices instead of 2 with triple the luck", "instead of having
red / yellowish squares as the build up they should be green, representing luck".

- **A higher face is a bigger, angrier die.** While it rolls it grows 6% a face over a 1 with the face that is up (the
  reel and the die move together); at its stop it pops by its face (30% for a 6, none for a 1) and swells 5% (a 1) to
  60% (a 6) as it trembles harder and its light comes up harder; its number is drawn bigger by its face (0.31 studs a
  pixel for a 1 to 0.59 for a 6), and a low face's blow throws less (40% at a 1).
- **Fused sixes are the jackpot** (and three of a kind): the giant half as big again (three of a kind a quarter more),
  `Jackpot` on its crush (a pillar of gold light, a crown of rays, a fountain of gold coins, green clovers, stars and
  little dice faces), two more squares echoing out past the crush (visual only), a light, and the screen washed gold
  for half a second for anyone within 90 studs (a ColorCorrection in the camera, each client's own); the view's shake is
  the hardest of all (DiceController JACKPOT_SHAKE). The jackpot is dealt bigger too (`DiceCore` JACKPOT_REACH,
  JACKPOT_SHARE).
- **Every 36th throw is the mega throw**: three gold dice (a third down the middle, the three spread wider; its number
  stands over the other two's, which hid it), each with triple a lucky die's luck; `MegaSpill` out of the mouth (green
  clovers and gold stars) and a harder kick. Three of a kind fuse all three; a pair fuses and the third blows alone.
- **Luck is green**: the pips (a throw toward the lucky one) are deep green squares, a second ring of green gems counts
  the lucky throws toward the mega one, both pulse brighter once ready, and every clover and the cup's rising stars are
  green; gold stays the cup's and the dice's. Deep greens, not pale ones: Neon blooms, and a pale green bloomed cyan.

Films: `mega`, `jackpot`, `megajackpot`, `megacup`, `fpclose` (the hand, Viewmodel.md 16).

**Round 4: the luck in the hand (2026-12-03, played by probe).** Sent back: the green luck "lag a little when I walk",
"I see them snapping in and out every time I throw the dices, they should disappear and appear smoothly... they should
not really disappear when I throw the dices if they will be still there after", and "when a little green cube is
added, all the little green cubes snap into a position".

- **The luck rides the cup** (section 6, `heldRide`): pips, gems, the glints' box and the new dice dropping in.
- **The luck stays out through a throw.** It was hidden while the dice were out of the cup (`IsHolding`), so every
  throw snapped it out and the refill back, and the lucky throw's pull into the mouth (PIP_ZIP) was never seen. Now
  what the throw changes pops in or is pulled in, and the stars keep rising until the throw they were ready for is out.
  A ring being pulled in keeps its ready look (colour, pulse, spin) to the mouth: dropped at the payout, its pulse
  jumped up to 30% in a frame. Measured in both views, the trigger held: one more charge a throw, none hidden, the
  payout in 0.18 s.
- **The ring turns with the cup**, never on a `kitLayers.Aimed` frame (section 6): 104 degrees a frame before, 4.2
  after.

**Not seen in game yet**: `dice_effects.luau` needs pasting into both places and saving (until then the dice still fly on
their ribbons, tumble, show their numbers, the squares and the luck pips draw and the giant still drops; only the
templates' particles are missing; `luck` and `faces` are uploaded and in the kit, 2026-12-03); the blows under the
places' bloom; first person from the real viewmodel (the film's arm is a stand-in at the hold's place); the throws on a
real map's stairs and decks (the films have a flat floor, a step and a wall). Silent until its sound round (the shake,
the slam, each clack, the numbers, each face's blow, the fuse, the giant's drop and crush).

## 59. Kill All The Monsters: the Electric Guitar, a strum, a wave down the aim and the pyro (built 2026-12-03, seen in ror, unplayed)

The tier 3 Mythic (PlanWeapons.md, Models.md section 33), asked for as "the most satisfying and juicier it can be". Kit
`GuitarFx` (`Assets/effects/guitar`, its README), drawn by `src/Global/Client/Utils/guitarFx.luau` from
`GuitarController`; the carry and the strum are `guitarMotion` (pure: the game and the preview pose the same numbers,
Animations.md 26). Its colour is the guitar's own (section 46: a special with no element keeps a colour of its own):
the volt yellow of its bevels and the white of its strings, so a strum reads as the lit outline thrown down the aim;
the pyro is fire (the Fireball's ramp).

**The wave is the hitbox, run out as the server's front is.** Every shot is a strum (`GuitarCore`): its front leaves the
holder's feet STRUM_RELEASE (0.07 s) after it and runs out at 90 studs a second to the cone's 28 studs, 40 degrees
either way of the aim, each body it reaches on the holder's floor and in sight of the head taking the strum as it
passes and shoved back; the blow is dealt GRACE (1.5 studs, 4 degrees) past what is drawn (section 57's rule). Every
8th strum's pyro is an arc of fire rolling out over the same cone behind the wave (0.1 s after the strum, 40 studs a
second): each body it reaches takes 5 times the strum and is thrown 9 studs back, and its jets burst up as it passes,
in rows across the cone (`GuitarCore.Jets`: a row every 4.6 studs from 4.5 out, about 5 studs apart along it, every
other row half a gap over and each jittered by a fixed hash, the floor under each, none past a wall; about thirty in
all). The jets are its picture: the arc deals. The server (`WeaponService/Spells/Strum`, `RangeService`), every client
and the balance tools run the same wave and arc from the same feet and way on the place's clock.

| Moment | What it draws |
| --- | --- |
| At rest | the outline breathing (the mask), a note off the guitar now and then (`Idle`), its light |
| The strum | the pick crossing: the strings flash white, sparks fan off them across the stroke, a thin ring puffs off the face, a note (`Strum`); the outline flashes, the strings shiver, the guitar jolts, the head bangs |
| The wave | one unbroken line of light on the floor across the cone's arc (a band of the yellow's light, the line, a white-hot core), a sound wave whose crests run across it and settle into the true arc at its reach; standing on it a curtain of light under a hot top edge that crackles (a new jag every 0.04 s), tallest down the aim, to nothing at the cone's sides, falling as it runs out; sparks popping off its front as it runs (`Crackle`); an echo of the line 0.05 s behind; lingering 0.16 s at its reach |
| What it hits | each body the front reaches flashes and reels back as a hit does (EnemiesController's flinch) and throws a note and a zap (`Struck`, more on a kill, at most 8 a frame), off `targetHits`, so the range's dummies do too |
| The charge | an inlay lit a strum, and a slot of the meter panel on the body's back (first person sees that side: four yellow, two amber, a red, the unlit ones painted dark); the guitar catches fire a part a strum, from the tail round the star to the headstock (`Ablaze`), each part burning harder every strum after it caught, and each strum stokes it (a flare of flames and embers off every burning part) |
| The pyro due | every inlay and slot lit and blinking, the strings sizzling (`Sizzle`), the outline strobing, the neck raised and trembling, the whole guitar ablaze and roaring (soot and the heat's glow in third person), its light gone to the fire's orange and flickering |
| The pyro | a windmill strum: `Pyro` off the strings (a white-hot flash, an afterglow, fire and sparks thrown off them, a handful of notes), the wave's curtain half again as tall; then the arc of fire rolling out behind it, the wave's line and curtain in the fire's colours (`FireGlow`, `FireLine`, `FireCore` on the floor, `FireBand` red-orange at half light and `FireCap` amber standing on it), taller (3.4 studs), fuller to the sides, its top licking (a new jag every 0.06 s), flames thrown up off its foot as it runs (`Flicker`), lingering 0.3 s at the reach; row by row as it passes, `Jet` (a stage flame projector: a small hot base, a column of fire shot a dozen studs up cooling to red as it climbs, a hot heart up its middle, a tongue at its foot, sparks up that fall, embers, now and then soot; each its own size, 0.85 to 1.2) on `JetFloor` (a pool of light, a scorch wide enough to run into its neighbours' with cinders on it), and a light on each row's middle jet; what the fire kills is thrown out of it burning and chars (`Utils/blasts` with `guitarFx.Burn`, `Burn` off it as it flies) |
| The view | a thump each own strum, a shake on the pyro and on each row of its jets (half in first person), and anybody's row within 45 studs shaking it by how near |

What the renders sent back (`Assets/effects/guitar/preview.sh`: `play`, `top`, `front`, `side`, `close`, `idle`,
`wall`, `fp`):

- **The curtain stood in front of the player** from 1.5 studs out: it is drawn from 3 (4.5 in first person).
- **A jet's lights turned the crowd orange** at a brightness of 3: held to 1.5, fading over 0.45 s.
- **A jet's column read as a stack of pale yellow squares** at the Fireball's pace of cooling and 2.6 studs a pixel at
  the top: it cools past yellow by a quarter of its climb and narrows as it goes.
- **The pyro's rays (the explosion's) stood across the whole player** in third person: the pyro has none, and its
  sparks are shorter.
- **First person: the headstock sat on the crosshair** with the neck along the view: the neck now runs off to the
  lower left (Viewmodel.md 17).

Round 2 (2026-12-03, "make the strong attack stronger, the wave wider and longer, the fire an arc, not a line; first
person is bad, the guitar looks at the player"):

- **The pyro was six jets on one line**: it is an arc of fire over the whole cone, about thirty jets in rows. Thirty of
  one jet's white-hot base and 6-stud bloom read as a row of white balls: each jet's base and bloom are half the size
  and orange, and it throws a third of its particles (about 35 a jet, a pyro about 1,000 at its height, spent through
  `fxBudget`). The fire's curtain at the sound's light washed out to the same yellow: half light, red-orange.
- **A scorch a jet made a grid of dark dots** over the cone (seen from above): each is wider than the gap between jets,
  so they run into one burnt fan.
- **The fire's light is one a row**, on its middle jet (brightness 1.8, 22 studs), not one a jet.
- **In first person the nearest rows buried the view** for half a second (they burst under the eye): your own jets
  within 10 studs of your feet are drawn at half size (`GuitarController`'s CLOSE_JET).
- The wave is 28 studs and 40 degrees (it was 24 and 30); the balance this costs is Balance.md section 3.

Round 5 (2026-12-03, from five mock-ups, `preview/back_idea1.png` to `5`: the user picked the meter panel and the fire,
"in all the guitar, just start being on fire little by little", not round the star's outline):

- **The fire is born in boxes laid over the guitar's parts** (`guitarFx`'s `Tune.BLAZE`, in the generator's units off
  the model box's middle, the `Frame`: the Handle is at the hands, and boxes laid out from it sat beside the guitar).
  Seven: the tail, the wing, the body's middle, the short horn, the long horn, the neck, the headstock, catching on
  strums 1 to 7 in that order, each at 45% of its rate the strum it catches and full three strums later, the whole
  guitar 35% harder with the pyro due. Rates are per square stud of box, times the graphics Scale; sizes grow 0.9 to
  1.5 as it heats, half in first person, where its layers are locked to the copy (left in the world they smeared across
  the view as it turned) and soot and the glow are off. `preview.sh blaze` and `fpblaze` strum every 0.8 s to the pyro.
- **The pyro throws it all off**: tongues, flames and embers out of every part at once, and the charge, so the fire,
  is spent.
- **Small flames from a white-hot start through the Fireball's ramp read as sparkles**, and a hundred overlapping at
  half light as a yellow haze: the guitar's fire starts yellow, is orange by a third of its life, and gives a fifth of
  its light.

Cost: a wave is 42 Attachments and 100 Beams, pooled (two a strum, the echo line only); a frame of one writes 42 CFrames
and 20 widths, and two Crackle bursts. A strum every 0.44 s keeps two or three out at once; the pyro adds one fire wave
(the same, its own pool) with four Flicker bursts a frame for 0.8 s, and its jets.

**Not seen in game yet**: `guitar_effects.luau` needs pasting into both places and saving (until then the wave, the
pose, the strings, the inlays and the lights still play; only the templates' particles and the wave's Beams are
missing); the wave and the arc under the places' bloom; first person from the real viewmodel; the jets on a real
map's stairs and decks (the films have a flat floor and a wall); the arc's line and curtain are drawn through a wall
as the wave's are (only the jets and the blow stop at it). Silent until its sound round (each strum, down and up,
the wave, the pyro's windmill, each jet, the idle and the sizzle).

## 60. Kill All The Monsters: the Whip, a crack down the aim (built 2026-12-03, seen in ror, played by probe only)

The tier 2 Epic (PlanWeapons.md, Models.md section 34), asked for as "the most satisfying and juicier it can be". Kit
`WhipFx` (`Assets/effects/whip`, its README), drawn by `src/Global/Client/Utils/whipFx.luau` from `WhipController`; the
throw and the lash are `whipMotion` and `whipLash` (Animations.md 27), so the game and the preview pose the same
numbers. Its colour is the cracker's white-hot yellow (section 46: a special with no element keeps a colour of its
own): the only thing on the whip that glows, and the sweet spot.

**The cracker breaks where the blow lands.** Every shot is a crack (`WhipCore`): the lash reaches to where the aim is
(5 to 24.7 studs, short of a wall, at the aim's height: `WhipCore.Tip`), and WhipCore CRACK_AFTER (0.28 s) later the bodies within 4 studs of the blow's last 7 take (the blow reaching `STRIKE`, 1.4 / 1.3, times as far as the lash: 26.6 studs at full reach)
its Power (85% of Damage at 5 studs to all of it at 19: it rewards distance) and are shoved on along it, and those the
lash crossed on its way take half. The server (`WeaponService/Spells/Crack`, `RangeService`), every client and the
balance tools work out the same feet, way and reach; the drawn lash is stretched to that reach and breaks on that beat.

| Moment | What it draws |
| --- | --- |
| At rest | a spark off the cracker now and then (`Glint`, every 0.35 to 0.8 s), the cracker's mask breathing |
| The throw | `Ribbon` (a Trail between the cracker and a joint three back) lit from the wind-up's top to just past the crack: the lash's end sweeping a band of light up over the shoulder and out down the line; the cracker lit |
| The crack | `Crack` at the cracker, +Y down the line, a small blast in section 51's glow with no ring: a bloom, a white-hot heart and an afterglow, stretched bars of light shot every way that open and die 2 to 4 studs out (`Rays`, the rocket's at a crack's size), hot streaks flung on down the line on arcs, little pops round its edge a moment later, pixels, glints left flickering; `Flash` (a Beam) along the lash's last third, fat at the cracker, fading in 0.12 s; the cracker's mask flaring; `Mark` on the floor under it when it breaks within 4 studs of it, grown to the sweet spot's width: a pool of light, dust puffs and grit |
| Caught | each body drawn at the sweet spot `Snap` (a flash, a few bars of light thrown on down the line, pixels), each the lash crossed `Welt` (a small flash, a few pixels); the view jolts (0.35, 0.8 when the sweet spot caught one) |

What the films sent back before anyone saw them (`preview.sh slow`, `close`, `hand`, `fp`):

- **The `Wake` ring at 9.5 studs lingering 0.3 s stood as a big glassy slab** over the crowd. Made 6 studs, gone in
  0.19 s; then the user's playtest (2026-12-03) found the two square rings overkill and asked for the Rocket
  Launcher's stretched bars of light rather than its big blast. Every ring is gone (the crack's two, the floor's, the
  snap's): the crack is the rocket's afterglow, rays, streaks, pops and glints at about a third of its size.
- **In first person the ribbon was a white wedge across the view** through the wind-up (the lash's end passes by the
  eye): it lights only from 0.6 of the way to the crack there (Viewmodel.md 18).
- The bodies the crack shows caught are the client's guess from what it draws (`showCaught`); what is hit is the
  server's.
- **A mark under a crack in the air is a mark under nothing**: with the crack at the aim's height, the floor's
  footprint is drawn only when the cracker breaks within `MARK_HEIGHT` (4 studs) of the floor.
- The first round's films are in `Assets/effects/whip/preview/round1`, beside this round's.

Played in a lobby playtest by probe (2026-12-03: the Whip taken at a booth through `Range.Try`, the trigger held):
the lash never under the floor over 1,199 frames, no errors. Not seen there: the effects on screen (the MCP's capture
drew the UI over a black world), the mask's glow (ror cannot load the group's images), first person from the real
viewmodel. The templates (`whip_effects.luau`) are pasted into the Lobby place, unsaved, and wait to be pasted into
the Game place. Silent until its sound round: WhipController plays `Throw`, `Crack` and `Snap` from
`Sounds.Guns.Whip`, which does not exist yet.

## 61. Kill All The Monsters: the Hand Crossbow, a bolt that sticks and blows a moment later (built 2026-12-03, seen in ror, played in a lobby playtest)

`Client/Utils/boltFx` on the kit `HandCrossbowFx` (`Assets/effects/crossbow`, its README), gold: a single aimed shot
(section 46) and the bolt's own accent. What it draws:

- **The snap**: a small gold flash, a thin ring of air thrown ahead, gold pixels in a narrow cone, a pale puff. A
  string, not powder: no casing, no smoke (WeaponController's `muzzleFlash` hands a `Stick` gun to `boltFx.Release`).
- **The flight**: a copy of the bolt on the rail (its own mesh and paint, `crossbowAction.Quarrel`), a third bigger
  (`BOLT_SCALE`: at the gun's size it was a sliver in a body ten studs off), spinning about its line, shedding gold pixels
  that cool and fall, and a gold `Trail` across it facing the camera (`STREAK_LIFE` 0.06 s, about ten studs): at 170
  studs a second the shed pixels alone were two studs apart, a dotted line. In first person it starts 2.5 studs out of the muzzle, one frame of its flight.
- **The thunk**: it stops dead with its point sunk 0.45 studs in, a white-gold flash, a square frame, gold pixels and
  dark splinters knocked back, and its tail shivers about its point for a moment. It rides the body's ground frame
  (`Components.CFrame`, every place's EnemyWorld rows, the range's dummies included); a body gone or down drops it,
  tumbling, to the floor, where it still blows.
- **The fuse**: each shooter's bolts in one body are a stack whose fuse runs from its first bolt (the server's,
  WeaponService's stuck bolts, on the same shots, so the blow lands on the beat it is dealt). The bolts' gold glows
  hotter, their tails spit sparks faster, a light on them beats faster (0.3 s apart to 0.055), and each beat throws a
  thin gold ring on the floor at the blow's reach, wider for each bolt: the hitbox, read before it goes. The stack's
  light was first 3 bright and 7 studs wide and dyed the bodies round it orange: 1.1 and 4.5. Over the fuse's last
  0.45 s it draws its breath (`Gather`, a Part template moved onto the stack: gold motes and thin streaks born on a
  sphere 4.5 studs round it flying into it, the Eye Book's inward emitter).
- **The blow**: every bolt pops where it sits first (`Pop`: a flash, a thin frame, sparks and gold shards along it), so
  the count reads; then sized to the stack's radius (`Blow`, `Ground` and `Mark` are drawn for 4 studs and grown), more
  of its many layers for each bolt: the explosion's glow (section 51), a ball of big gold pixels cooling through amber
  to bronze (`Molten`, the Fireball's ball in gold), smaller pixels on the same ramp, a fountain of gold streaks shot
  up, gold flakes thrown up that tumble and flicker down, the bolts' shards, a column of dark soot, a fat ring and its
  echo, a scorch that stays 3 s with gold glints and molten cinders glowing on it. Its heart was 2.8 with a bloom of 8 and washed the
  frame white at ten studs: 2 and 6. The bodies it kills are thrown out of it (`blasts`) charring brown-gold and
  trailing gold glitter. `boltFx.OnBlow` shakes the view as a rocket's blast does.

**What the user sent back (2026-12-03): "underwhelming" next to the Fireball, an Epic.** Filmed beside it from the same
cameras (`preview/side_before_after.mp4`, `play_before_after.mp4`), the blow was a pale white-yellow flash and a few
small washed-out squares: every gold in it was a light one (pale, gold, brass), it had no body, nothing stayed, and the
fuse never built. The Fireball's burst is a dense ball of big pixels going yellow to red under soot, and its floor
burns after. What it took: the ball (`Molten`, 1.2 to 2.7 studs at the drawn radius) on a ramp that goes dark
(`MOLTEN`: to bronze and a dark bronze), dark soot, cinders, the fountain and flakes, the pops, the gather and the
streak. Rendered close, the heart at 2.4 with a bloom of 7 washed the frame white again: back to 2 and 6, the pops' to
1.1; flakes thrown at 20 to 34 studs a second hung over the crowd as white specks: 14 to 24, brightness 1.3. The
numbers changed the same day (Balance.md section 3): four bolts blow 8 studs wide.

Seen in ror (`Assets/effects/crossbow/preview.sh`: `close`, `side`, `play`; `fp` is a stand-in eye, not the
game's viewmodel) on the game's own model and colour map; in a lobby playtest the bolts drew, stuck and lit, and the
server's hits and blow came through (the capture draws the world black, so the look there is unjudged). The templates
are in both places' Studios, unsaved: put there through Studio's MCP server (`tools/studio_mcp.py`, running
`crossbow_effects.luau` in Edit), so nothing is pasted by hand; saving each place keeps them. Silent until its sound round.

## 62. Kill All The Monsters: a boss's effects worn by a player (the Tyrant set's tricks, built 2026-12-03, seen in ror, unplayed)

The Rex Skull's roar, the Fossil Plate's bone shield and the Rex Legs' stomp throw the T-Rex's own templates at a
player's size (`EquipmentTricksController`, `trexFx.WornStomp` and the `size` its roar, shield, rattle and launch now
take). `Assets/effects/tyrant/README.md` has the table and the film; what it taught:

- **Sizing a boss template down does not size its rings**: `kitLayers` grows only `FLOOR_SIZED` layers by the size, the
  rest by its square root, so a shield ring stayed 20 to 40 studs round a player. A ring round a body or thrown ahead
  is sized whole (`Ring`, `Wave` joined `FLOOR_SIZED`); it keeps its speed, so a small roar still carries its reach.
- **Count a sized burst by the square root of its size**: its pieces are already smaller and slower; counted by the
  size they were a handful of pixels.
- **What the boss does once a fight, a player does every few seconds on their own floor**: no pool of light under the
  stomp (it coloured the whole view from behind the player), a crater half the boss's, no screen blink.
- **Film it from the wearer's own camera, the squad's and close on the pieces** (`preview.sh`'s three views of one
  recording): the glow on the crystal shows only close; the floor rings only from behind.
- **A kit stepped by a fallback must never count its own step as somebody else's** (2026-12-04: the shield's burst
  played in slow motion in the lobby). `trexFx.IsDriven` read the time of the last `Update`, which the tricks'
  own step had just written, so the fallback stepped the kit once every `DRIVEN_SECONDS` and every piece it throws
  crawled. The fallback now steps through `StepUnlessDriven`, which never stamps; only `Update` (BossController)
  does. ror missed it because the preview called `Update` itself every frame: a fallback path is played in the place
  it falls back in, and the probe measures pieces per frame (they ride joints under hidden bases in
  `Workspace.TRexPieces`, so read the moving parts, not the bases).
- **A worn effect round a body is measured round the posed body, never sized by eye** (2026-12-04, the user: "the
  shield is a little bit too up and when it's breathing the feet are not being protected ... measure where to place it
  and which size to have to make it all around the body even when it's breathing"). The bubble was 7 across, 0.3 over
  the Torso's middle: at the bottom of its breath 0.9% of the posed body was outside it, the toe claws by 0.39.
  `Assets/models/Equipment/blocky/study/shield_fit.py` poses the body with the whole set every way the game does
  (the head and skull turned and pitched to the aim's limits with the jaw open, arms anywhere, legs swung 60 degrees,
  the chest's kick, the tail curled to its limits) and finds the smallest ball holding it at the bottom of its breath
  0.3 off: 8.05 across, 0.1 up the Torso (along it, so a lean takes it along). Its foot is under the floor, so the
  feet are inside. Head pitched up and legs swung are what size it, both at 3.58 from its middle; an upright
  ellipsoid would be 0.84 of its volume, not worth a mesh. Seen side by side with the old one in
  `Assets/effects/tyrant/preview/shield_fit.png` (glass for ForceField, which ror draws faintly).
- **A worn trick's rings end where it deals, measured from above, never worked out from the template** (2026-12-04,
  the user: "I see a lot of range on the shockwave but it seems I only damage on the little radius of the crater ...
  at least in the lobby"). Two faults. A real jump-stomp dealt nothing: the client's `Tricks.Landed` reached the
  server about 0.18 s before the server's own floor ray saw the body land, and the handler dropped it (found by
  another session in the user's playtest; the server now takes the client's word as the moment, checking only that it
  saw the body leave the floor long enough ago and that the stomp has recharged, then strikes the floor under the
  root). My probe had missed it: it set the stomp off with `EquipmentTricksService.Force`
  (the console's `trick stomp`), which skips the landing's guards. **Test a trick through the path a player sets it
  off by, not the console's shortcut.** Forced, the stomp dealt its whole 15.5 (both biters 13.7 off booth 1 went
  down); every lane dummy stands 27 studs or more from a booth, so in the range nothing else is ever in reach. And the
  picture was wrong. Filmed from straight above with the
  reach drawn on (`Assets/effects/tyrant/preview/stomp_reach.png`, a frame's lit green pixels along each axis), a
  template's square ring stands 18 studs out per unit of size where its numbers said 13.75, and its Echo ends 1.69 times
  the Shock where `late_ring` says 1.4: at 0.85 the stomp's shock stood 15.3 out (corners 22) and its echo 23. Now
  the stomp is 0.61 (sides 11, corners on the reach) and a worn stomp's or roar's Echo is placed at its size over 1.69,
  so it ends where its Shock stands (`trexFx.WornStomp`, `trexFx.Roar`'s `floorSize`, 0.31 for the roar's floor: its
  corners about 17 of a 21.5 shove; the bone shield's break 0.25 -> 0.16, its ring 13 -> 8.3 of 11.5). A square ring
  round a round reach puts its corners at the reach. The flash of light reads farther than any ring (17 on the roar):
  light, not a ring.
- **What leaves a moving head is placed in the head's own frame** (2026-12-04, the user's picture of the roar's breath
  "coming from below" once the roar reared the head and threw the chest back): taken off the head's middle along a
  level look, it stayed where the jaws had been. `head.CFrame * offset` and the head's look, every frame (`ride`).
- **A trick that comes back says so on the piece, all the time** (the same day: "the legs need some type of thing to
  give the player a way to know that he can do the stomp"). The Rex Legs' crystal drops to 0.12 as it stomps and
  fills to its rest (0.6) over the recharge; back, the claws glint (the boss's stare glint at 0.035) and it is held at
  1.5, breathing, with the kit's green motes rising off the claws and knee spurs (4 a second each); ready in the air it
  burns at 3.4 and the motes stream (20), so the landing reads as charged. Every wearer shows it (another player's
  recharge is counted from their last stomp). A kit template copied to run on its `Rate` needs `Enabled` set: the
  kit's are bursts, kept off, and drew nothing. The top of a jump is slow for a moment: "in the air" holds 0.25 s past
  the last fast frame, or the charge dropped at every apex.

## 63. Kill All The Monsters: a second boss's effects worn by a player (the Brood set's tricks, built 2026-12-04, seen in ror, played in the lobby by probe)

The Spider Queen's kit at a player's size: `spiderFx`'s `Worn*` functions (`WornHit`, `WornImpale`, `WornGlint`,
`WornWeb`, `WornCrunch`, `WornNip`, `WornFeed`), thrown by
`EquipmentTricksController/Tricks/Impale`, `Bite` and `SilkTrail`. `spiderFx` moved to `GlobalClient/Utils` so the range
draws it too, stepped there by the tricks (`StepUnlessDriven`, as trexFx). `Assets/effects/brood/README.md` has every
beat, the films and what the first films sent back. The rules it added to 62's:

- **A boss's feed, line and gather are the boss's**: her Feed throws motes off a body three studs wide, her Line beads
  and fans into toes, her Gather is a big square ring. A player's version is the core of each (a bead and its trail, one
  plain thread, a glint on the blade), never the boss template sized down.
- **What a player does every few tenths of a second draws nothing square on the floor**, and its crack is sized
  (`crack`'s `size`): a stud-wide row of glowing tiles a stab laid a carpet round the player in two seconds.
- **A template's baked size is measured, never read off its numbers**: her web is drawn 13 studs out a unit of size
  (`PATCH_RADIUS` says 6), her landing's square shock 17.5 a side a unit. `preview_reach.sh` films the impale from
  above against its 13.5 ring and prints each frame's lit reach along the axes; everything now stops on it. (The boss's
  own patches pass `PatchRadius` through `PATCH_RADIUS` too: if they are drawn twice as wide as they slow, that is hers
  to measure, not changed here.)
- **What is eaten is seen being eaten**: held upright at the face the body hid the fangs; it hangs by the neck, out
  and down away from the wearer.
- **Round 2, the user's: a worn creature's limbs do the attacking, not an effect.** "The legs should be the ones
  attacking enemies, not an effect" (a crack racing over the floor to a body 12 studs off), "it should be just webs to
  represent the full range of its slow" (a thread from the abdomen along the floor), "the legs are supposed to take the
  enemy close ... not just eat it automatically at a distance" (a line of silk from 10 studs). The reach became what the
  legs reach (4.5), the blade lands on the body (`WornHit`, sparks at the wound, nothing on the floor), the legs carry
  the body to the fangs, and each web is drawn exactly as wide as it slows.
- **Round 3** (2026-12-04): the legs longer, the reach 6.5; each web lasts 1.5 s, 1.8 with the boots' Duration (was 4,
  4.8: "the spider webs on the floor stay there for too long", a run left about 19 behind it); the eaten body is thrown
  away as the Spider Queen throws a player, never let down at the wearer's feet.
- **Heads** (the same day): only the head is eaten. The leg spears it off; the body falls headless, or bursts with no
  head thrown from it (`enemyImpacts.KeepsHead`: an overkill near a wearer whose fangs are free keeps its head for the
  leg). The head is the overkill's own head piece (the kit's Brick in the body's skin), swallowed whole at the fangs.
  **A client predicting the server's word runs a network trip late**: it hears of each bite after the server ate it,
  and stabs every 0.4 s put kills right on the edge of the fangs being free, so the burst threw the head and the bite
  found none, drawn in its fallback colour (a green from the old part dummies: "the head and debris ... is green but the
  zombies are grey"). The prediction takes the fangs as free 0.15 s early, and a head with nothing to say its colour
  wears the skin of the body killed there (`enemyImpacts.SkinNear`, every kill remembered a second).

## 64. Kill All The Monsters: the Double Axe, a combo of full sweeps and a slam, its own range, a crater, its heat, its rage and souls of health (built 2026-12-04, eight rounds the same day, seen in ror, played in the lobby by probe)

The Minotaur bundle's tier 4 Mythic (PlanEquipment.md section 6, Models.md 38), asked for as "the most satisfying and
juicier it can be". Kit `AxeFx` (`Assets/effects/axe`, its README), drawn by `src/Global/Client/Utils/axeFx.luau` from
`AxeController`; the swings are `axeMotion` (Animations.md 31). Its colour is its own (section 46): the polished steel
of its edges white-hot, cooling through the ember its mask glows in to its rage's blood red.

**The combo** (`AxeCore.Kind`): a full sweep to the left, one to the right, left, right, and every fifth swing an
overhead slam forward (the user's, round 2). A sweep cuts the front (70 degrees either side of the aim since the balance change of 2026-12-06, 90 before, out to 34
studs, dealt 1.5 past); its blade crosses from one edge to the other in 0.14 s and throws a slash on out at 260 studs a
second, and each body is hit when the slash reaches it (`AxeCore.SweepAt`), so the light and the blow arrive together.
The slam lands 0.36 s after the press where the head hits the floor 6.5 studs ahead (where the blade really lands,
swung from the end of the haft: round 3): a burst 11 studs round it and a fissure running on forward at 90 studs a
second to 46 studs out, 3.5 wide (`AxeCore.SlamAt`). Every blow is harder the lower its holder's health (twice at a
fifth of it) and every kill gives health back; what is drawn shows both.

**Said of it since (2026-12-05, section 68)**: the slam's crack line and its blades of light are liked as they are and
stay; its round shockwave ring and wall are to become the house's square ring, with the rest of the before / after
film in `Assets/effects/vfxpacks/film` (PlanVfx.md, Step 0). Not in the game yet.

**Its range is its own** (round 1 used the Spatula's dotted air and was sent back: those dots are the Spatula's holes,
they go with nothing else). Read before building (the user asked to look up how): a melee slash reads as ONE smooth
crescent drawn along the strike's direction, not all at once, brightest at its leading tip and narrower toward its
tail, with no stray pixels; a slam is layers (the ground breaking, debris and dust, a shockwave, cracks in stages,
rock coming up out of the floor), its shockwave full size fast, held a moment and gone, and a shake and a hit-stop
sell the weight.

**Round 3: "the effects seem underwhelming for a mythic weapon"**, with the slam's crater asked for by name: "a crater
around the player (with the part in front opened, just like the one of Aeternum's serious punch)". Filmed beside the
Eye Book, the Dice Cup's giant die and the Electric Guitar's pyro first (section 30): they leave things in the world
(bricks, pools of light, a die), build on the weapon itself toward their big move, and hold colour; the axe was a
white crescent, a thin line and one burst. What went in:

- **The crater is `brokenFloor`'s** (the T-Rex's and the Spider Queen's, itself Aeternum's RockLibrary): a ring of the
  floor's own stud chunks 7 studs round the HOLDER, big rock for its width (`TCraterShape.Size` 0.7: chunks 3 to 6
  studs), left open over the front 140 degrees (`OpenAt` 9 ahead, `OpenRadius` 9.5: Aeternum's NoSpawnRadius rule), so
  the holder stands in a horseshoe whose mouth the blow leaves by. From the mouth both banks of the fissure are broken
  up (Aeternum's `Line`: a chunk every 3.4 studs just outside the dealt half width, leaning off the crack, each rising
  as the front passes it) to a cap of three across its end, which is where its damage ends. **The rocks are biggest
  by the holder and smallest at the far end** (the user, round 8: "bigger more close to the player and tinier more
  farther, because the slam loses force"; Aeternum's line grows the other way, and so did round 3's): 5 studs wide
  where the crack starts down to 1.6 at its end, the cap the smallest. The floor's bricks are thrown out of the
  impact (`thrownPieces`, landing on the game's brick sound).
- **The slam's burst** gained a geyser of sparks straight up, a light (a PointLight, 0.3 s), more rock and dust, and a
  scorch of red heat left on the floor (soft, one hue, eased in). **Blades of light** (`Spike`: a solid Beam facing
  the eye, wide at the floor, nothing at its top) burst up out of each of the fissure's points as the front passes, 4
  studs tall at its start to 9 at its end; the crack licks flame where it runs and smoulders 0.9 s after.
- **The combo heats the axe**: each sweep's blow leaves it hotter (a quarter a sweep; `AxeController`'s `Heat`), flames
  off its head (`Blaze`, in the embers' box, 12 to 90 a second) and its mask brighter, and each sweep's slash is deeper
  than the last (0.85 to 1.4 times); the slam spends it. A swing not taken leaves it showing how near the slam is.
- **A sweep** sheds sparks where the blade throws it (seven places along the arc), is white-hot only where it was just
  thrown and fire behind (it was cream from end to end), and where it lands on its reach the floor is scorched: a red
  heat under the line (`ReachGlow`), dust, chips, embers and a lick of flame kicked up along it.
- Its own holder's pad (and phone) buzzes on a bite and on the slam (`GamepadController.Rumble`).

| Moment | What it draws |
| --- | --- |
| At rest | the edges' mask breathing; flames off the head by the combo's heat; in the rage, beating like a heart (two thumps a beat, quicker the lower the health) and embers lifting off the head (`Ember`, in a box riding it), more the deeper the rage |
| A swing | `Edge` (a Trail each blade) lit from the wind-up through the follow-through, white cooling through ember |
| A sweep | `Slash` and `SlashEdge`: solid Beams (no texture) in a row of 18 along the arc, each point thrown as the blade passes its bearing and flying out to the reach on AxeCore's beat, so the band is one unbroken ribbon: 5 studs deep (times the heat's 0.85 to 1.4) and white-hot where it was just thrown, fire by a third of its 0.4 s (red in the rage), its outer edge a thin bright line; `SlashSparks` shed along it. `Reach` over `ReachGlow`: a solid line on the floor along the arc at exactly the reach over a red heat 2.2 wide, lit as the slash arrives there and lingering 0.5 s, `Land` kicked up along it. `Chop` as the blade crosses the aim (a white-hot heart, stretched light bars, sparks), and deep in the rage `Rage` round the feet (a red heat pooled on the floor, embers rising) |
| The slam | `Slam` where the head hits the floor: a white-hot heart, the explosion's glow at the burst's size (section 51: afterglow, rays, hot streaks, pops, glints), a geyser, rock chips and dust, a scorch, a light, bricks; the crater round the holder and the fissure's banks and cap (`Rubble`, in the floor's colour); `Shock` and `ShockWall`: a round solid ring on the floor and a low standing wall out to the burst's edge in 0.11 s, held to 0.22 s, gone by 0.5; `Fissure` over `FissureGlow`: a jagged crack (a hot core over a wide red glow) traced over the real floor (cast down point by point, so it climbs a step) and lit as its front runs, held 0.9 s, faded; `Spike` and `Erupt` at each of its points as the front passes, `Smoulder` while it glows |
| Every body it cuts | `Gash` at its chest: a bar of light across the cut, a hot heart, sparks and red pixels thrown on along the swing |
| Every body it kills | thrown away (`blasts`: from the holder for a sweep, from the impact for the slam); a soul of health (`Mote`) arcs home into its holder, `Mend` popping at their chest and their edges flaring |
| The holder's own view | a hit-stop when a blow bites (an eighth of the swing's speed for 0.06 s, the slam's 0.12), a jolt by the rage (0.55 up to 1.15), the slam's 2.2 felt by everybody within 45 studs, the pad's buzz |

What the films sent back before anyone saw them (`preview.sh slow`, `top`, `slam`, `slamwide`, `fpslow`, `fpslam`,
`heat`, `play`):

- **The slash's points spaced in time stepped its edge** like a saw when each Beam had one radius: each POINT has its
  own radius and its own look, and a Beam runs between each two, so width, colour and transparency blend along it.
- **A fire colour on a Beam at full light is cream** over a bright floor: the slash's band, the floor's heat and the
  fissure's glow give about half their light (`solid_beam`'s `emission`), and the band is fire by a third of its life.
- **The heat's flames started white-hot at near half light**: pale squares hanging round the head, confetti. They
  start amber and give a quarter (the Electric Guitar's lesson, section 59), and are thrown at a rate over time: one a
  frame at most was a third of them at 30 frames a second.
- **A crater sized by its radius** (`brokenFloor`'s rule, for a boss's 20 studs) stood low plates round a player: its
  slabs are sized on their own. The banks stand just outside the dealt half width, never past it by a body.
- **The slam's light at 5** washed the crowd out: 3.
- **The slam's pops were big white squares** beside the holder: drawn at about half the rocket's size for its radius.
- **First person**: the slam's burst and eruptions stood as a wall across the view (drawn at 0.35 there), and the souls
  coming home to the chest under the eye filled it with their trail (in first person they come home to the hands, 3
  studs ahead and 1.2 under, at 0.4 of their size). Viewmodel.md 20 has the carry and the slam's lean into the view.
- Round 1's films (one cleave, the dotted air) are gone with it.

**What it costs a frame, and what was cut** (the finishing pass): a slash is four rows of 18 Beams and a slam's crack
two rows of 13, a ring, a wall and 13 blades, each Beam and Attachment write an engine call.

- **A row is written only when it changes.** The floor's line and its heat never move: `laySlash` lays them once at
  the press (they were laid again every frame of the slash's life, 38 Attachments and 72 curves). A point of the band
  is moved only while it flies (before, it waits where it was laid; after, it lies where it faded). The crack is laid
  once and only the point at its front moves; a stretch is painted once as the front lights it and again only while
  it fades (it was painted every frame of 0.9 s held unchanged). The shockwave is laid again only while it grows and
  left alone once gone.
- **`kitLayers.PlaceSized` keeps a copy of a template for every size it is asked for**: a size worked out from a
  number that moves (the rage's pool by its holder's health) made a new copy of the template every swing and kept
  them all. Sizes come from a small set (`RAGE_STEPS`).
- **What rides the Handle is placed once**: the blades' ribbons and the embers' box sit at fixed places in the Handle's
  space, so their Attachments and Weld are written when they are made or the Handle changes (first person's copy),
  not each frame from world points worked back through the Handle's inverse; and the list of them is the held axe's
  own, not a table built each frame.
- **A body is looked up by its tool's name once**: `AxeController` remembers the tools that are not an axe.
- Checked by filming before and after (`top`, `play`, `rage`, `fp`, `slamtop`): the same picture.

Played in a lobby playtest by probe (2026-12-04, round 3, a playtest shared with another session): the range handed
over the Mythic, the trigger held at a booth swung the combo, and its slam stood 35 chunks of the range's floor, threw
13 bricks and lit 12 blades (73 chunks out with the next slam's, under the pool's 160); the torso swung from 73 degrees
right to 134 left and stood square through the slam; no error from the axe's code. Round 2's probe had the range deal
200 to every standing dummy in a sweep's arc and 600 on the fifth swing. Not seen there: the effects on screen (the
MCP's capture of a playtest), the mask's glow (ror cannot load the group's images), first person from the real
viewmodel, the rage (a lobby body is at full health), a match. The templates (`axe_effects.luau`) are pasted into the
Lobby's Studio, unsaved, and wait to be pasted into the Game place. Its sounds (`Sounds.Guns.DoubleAxe`, shipped
2026-12-04) are Sounds.md's "The Double Axe": AxeController plays them, and its thrown bricks land on the game's brick
sound (`bricks.Landed = thrownPieces.BrickLanded`).

## 65. Kill All The Monsters: the bundles' accessories' tricks, a soul jar and a belt of skulls (the Phylactery and the Trophy Belt, built 2026-12-04, seen in ror, played in the lobby by probe without their models)

The Lich bundle's Phylactery and the Minotaur bundle's Trophy Belt (PlanEquipment.md section 5). Two kits of their own
(`Assets/effects/accessories`, its README has every template and file): the soul's blue, kept off the Eye Book's violet
and off anything green (the Lich class's own); bone and the ember its eyes glow in. What makes them read:

- **What flies in is the thing itself.** A soul is a small cube of light with a short dotted tail (the bullets'
  taste, VFX.md 34), pulled up out of its body first so it is read leaving it, then on an arc into the lantern. A
  skull taken is a copy of the very mesh worn (its handle cloned), so the one that lands is the one that hangs.
- **The piece is the meter** (the Tyrant set's rule, VFX.md 62): the soul fire's height and the glow are the fill,
  rattling and leaking near full; the bull's eyes heat toward the next skull. No bar, no number.
- **Small and frequent gets no square ring.** Twenty catches a fill each drew a box round the lantern; the slammed
  lid's flat ring was a thin box at head height. The opening (once a fill) keeps a fat ring and an echo, the shatter
  (a blow turned) a small one.
- **A blow turned is answered toward it.** The skull leaps off its hook toward where the blow came from (the server
  sends that point, as the Bone Shield's burst) and shatters that way.
- **First person draws the jar's own bursts at a third** (the lantern floats beside the eye) and no leak.

Not seen: in a match or under the place's bloom (the MCP's screenshot of a playtest draws the world black; the films
draw the export's `.obj` files, the same geometry as the upload). Played in the lobby's range on 2026-12-04 through a server probe: kills with the Spatula counted toward
skulls, a blow halved (26 to 13) breaking one, `trick trophy` hanging one, souls caught from dummies, `trick jar`
opening it, 16 rays over its 4 s at the nearest dummies, then shut; no error from these modules.

Round 2, the same day (the user: "the ray effect should be different than the dotted one, make it more like the
orbital cannon ray or the laser cannon ray", and the Trophy Belt "only takes 50% of the damage and does nothing else"):

- **A ray is a beam, built as the Laser Cannon's** (VFX.md 55): four ribbons (`RayGlow` faint light, `RayBody` blue
  paint so it stays blue over sky and grass, `RayCore` white-hot in front, `RayStream` pixels running to the mark) shot
  from the eyes to the mark in 0.05 s, 2.2 times as wide at first, throbbing, held to 0.14 s and collapsed outer layers
  first; thin at the eyes, full at the mark; its mark bursts as it arrives (sparks, a wash, soul fire). Two small fat
  rings puff down it from the eyes. The whole lantern swivels to face each mark and is kicked back by it.
- **A broken skull bursts** (`Quake`, at the feet): a fat square ring and an echo whose corners stop on the 11.5-stud
  reach, measured from above (`preview_reach.sh`: a ring's outer edge stands 0.77 of its size out, not the 0.5 first
  guessed, which drew its corners 17.7 out), bone shards and dust thrown out, ten stud chips of bone flung out all
  round to the reach, what it kills thrown out of it (`blasts`), a harder shake.

## 66. Kill All The Monsters: the Minotaur's abilities, a charge with a heap, a ghost axe that falls on its own rectangle, and a leap into a giant (built 2026-12-04, restyled 2026-12-05, seen in ror, played in the lobby by probe)

Bull Rush, the Ghost Axe, Frenzy and the Horns passive (PlanAbilities.md): kit `MinotaurFx`
(`Assets/effects/minotaur`, its README), drawn by `src/Game/Client/Utils/minotaurFx.luau` (what the three share: bursts,
rows of solid Beams, a blow on the floor, what rides a body) under `bullRushFx`, `ghostAxeFx` and `frenzyFx`, each
said when by its kind. Asked for as "the most satisfying and juicier it can be". Its colours are the Double Axe's
(section 64), the class's own weapon: nothing new was picked, and the blows on the floor are the axe's own `Slam`,
`Erupt` and `Rubble` imported into the kit, so a Minotaur's abilities and its axe are one family.

| Moment | What it draws |
| --- | --- |
| Bull Rush, running | a thin ember ribbon off each horn's tip (`HornTrail`), a bow wave on the floor ahead as wide as the heap (`Wedge` over `WedgeGlow`: the catch is as wide as it is drawn), the floor torn up every 3 studs (`RushDust`), embers and flames streaming off the body, `Gore` on the horns for a volley of bodies taken |
| The heap | the caught bodies themselves, each client drawing them piled two deep on the horns, leaning back and jostling (`bullRushFx.HeapFrame` through `EnemiesController.Drive`): the charge outruns the crowd's packets, so they cannot be left to the stream |
| The dump | the heap thrown in an arc into its clump, then `minotaurFx.Blow` there: the axe's burst at the clump's size, a round shock and wall, a small crater of the floor's own chunks, its bricks, a light; harder against a wall or a boss |
| The Ghost Axe, standing | the Double Axe's own mesh as a ghost (no texture, Neon and see-through in a ForceField shell), up out of the floor past its height and back, towering over the caster as long as its rectangle, leaning back over them, growing; embers and flames off it by how grown it is; the rectangle on the floor (`RectFill` under `RectEdge`) aimed by the caster's crosshair |
| The Ghost Axe, falling | tipped back a beat, then down faster and faster **flat onto the rectangle**; the blow where its head lands, blades of light and a kick of rock up both long edges in a wave from the caster's end, the floor broken up outside both edges and across the far end (bigger toward the head: section 64's rule, the force is the head's), bricks, the rectangle's flash; the ghost lies white-hot a tenth of a second and breaks up into its own light |
| Frenzy | `LeapKick` where the body leaves the floor, ribbons and fire through the air, the landing's blow at 16 studs with a full crater, then `Aura` riding the giant's torso, a `Footfall` every 3.4 studs it walks (times its size), `Vent` as it ends |
| Horns | `Shoulder`: a bar of light and a puff toward the shoved body. No ring: it happens all the time |

What the films sent back before anyone saw them (`preview_abilities.sh`):

- **A horn's ribbon as wide as the horn, at full light, was a white bar across the screen** behind the charge. It
  spans only the last of the horn, starts ember, gives 0.6 of its light and is see-through from its start.
- **The ghost in the kit's ember came out gold against the sky** (Neon adds light): a gun's colour, and the coins'.
  It is a deep red-orange (240, 70, 34) in an ember shell.
- **A delayed blow is stepped, never `task.delay`ed**: the dump's blow is a list the frame step lands, so it holds
  with the match's clock like the rest.
- The rectangle's flash at 1.5 wide read as a white frame drawn on the floor: 0.9, gone in 0.45 s.

Not seen: any of it in play (the Game place's Studio was not connected), the real bodies on the heap, the caster's
stance (BodyPoseController.Stance: head down in the charge, the toss, the leap's arch and roar, the landing's
crouch), the body growing, first person, the place's bloom. The templates (`minotaur_effects.luau`) wait to be pasted
into the Game place. Its sounds are named and silent (PlanAbilities.md lists them).

### The second round (2026-12-05): a brake, a roar, a wall slam, and an axe that grows in jumps

Asked for after the first films, with Ballarc's Greatshield charge as the model for the charge's end:

| Moment | What it draws |
| --- | --- |
| Bull Rush, braking (its last 0.5 s) | the same `RushDust`, thrown on ahead of the hooves every 1.6 studs instead of up behind them: the floor is the brake |
| The roar (a charge that ran out) | as the heap lands: `minotaurFx.Shock` round the charger where they have skidded to, out to the 11 studs the server deals, a second thinner ring 0.09 s later at 62% of it, `LeapKick` under the hooves, a light, and `Roar` out of the mouth (a breath of heat in a 20 degree cone, bars, pixels, sparks), with BodyPoseController's roar on the body |
| The slam (a wall or a boss) | the heap crushed where it rides in 0.1 s, then `minotaurFx.Blow` at the server's 13 studs with its crater left open on the wall's side (`TBlow.OpenAt`: no rock stands in the wall), `WallHit` up the wall's face thrown back off it, and 14 to 18 of the floor's bricks back the way the charge came within 65 degrees |
| A Ghost Axe jump (three of them) | 0.16 s of gathering (7% smaller, 40% of the way to white-hot), then the pop: past its new size and back in 0.2 s (overshoot 2.6), white-hot and solid for 0.24 s, rocked 0.16 rad further back, hopped 0.9 studs, its embers thrown off at once (14, 28, 42), bars and embers at its foot, the rectangle's outline flashed wide, a light. The last jump keeps a third of its heat until the fall, which goes white-hot on the way down |

What to keep:

- **A growth in steps is drawn from where the last step had got to.** Each jump eases from the size drawn that frame
  (mid-gather) to the new one, so nothing jumps backwards when a jump lands on a squeeze; the rectangle takes the same
  share as the axe, and its overshoot (about half a stud) stays inside the 1.5 studs the blow is dealt past it.
- **The dealt size is the stepped one on both sides** (`GhostAxeCore.Growth`), and a press sent on the beat of a jump
  can land a jump later on the server: the caster's client, already drawing the fall, takes the server's rectangle
  when its word comes (`ghostAxeFx.Fit`).
- **A shockwave against a wall is still drawn all the way round**: seen from above (`rush_wall_top`) the ring shows on
  the floor behind the wall too. Left so: the blow is dealt round, and most walls have nothing behind them to see.
- Films: `rush_roar` (the brake, the throw and the roar at a quarter speed), `rush_wall`, `rush_wall_slow`,
  `rush_wall_top`, `axe_jumps` (half speed). Not seen in Studio (its MCP server was not connected that session).

### The third round (2026-12-05): back into the house look

Asked after the user tried the class in the lobby's range: "underwhelming compared to other things in the game". A
first pass added burnt lines, cracks and smoke in the kit's own shapes and was sent back: "they are worse than the vfx
of other things, they don't use our style". Held against section 30 and the T-Rex's kit (section 40), what was not the
house look:

- **Solid Beam shapes as the main read**: round thin shockwave rings and their standing walls, the bow wave's two
  lines, the Ghost Axe's white outline, standing blades of light, and the first pass's burnt lines. The house look's
  rings are square and its marks on the floor are glowing pixels (the T-Rex's crack: squares laid along it); a line
  on the floor reads as a placeholder (section 44, the Spider Queen's "red lines on the floor look cheap").
- **White**: rings, outlines and blades held white-hot read as white frames; the house look is white only on the
  first frame, then the one hue.
- **A soft cloud turned as it flew** (the roar's breath): a pixel is never turned, and the T-Rex's roar is square
  rings thrown ahead.

What replaced each (templates in `make_minotaur_effects_rbxmx.py`, all the pistol kit's sprites):

| Was | Now |
| --- | --- |
| `Shock` / `ShockWall` (round Beam ring and wall) | `Ring`: a pool of ember light, a fat square ring out to the reach by a quarter of its life and an echo past it (the T-Rex's stomp), baked to 11 studs of reach with the square's corners on it, drawn in eighths of that rounded down (`minotaurFx.Shock`) |
| `Wedge` / `WedgeGlow` (the bow wave's lines) | taken out for `Plough`, and put back the same day (below); `Plough` stays: the floor thrown aside off the heap's two front corners every 1.2 studs, dust, floor pixels and embers, low |
| hoof tracks, cracks, the gash, footprints as Beam lines | `Print`: a glowing square on the floor (white-hot the frame it is laid, ember, red, gone in about 1.2 s) with pixels rising off it, laid alone (a hoof, every 1.5 studs from one side then the other) or in rows a square's width apart (`minotaurFx.Prints`: a crater's cracks as the ring passes, the gash with the wave, the giant's feet) |
| `RectEdge` (the Ghost Axe's white outline) | `Fence`: pixels rising off the outline at 14 to 40 a second as it grows, 14 at once on a jump, 22 as it lands; the rectangle itself became the enemies' warning (below) |
| `Spike` (standing blades of light) | `Pillar`: a column of ember pixels bursting up along both edges with the wave, a heart at its foot, dust |
| the roar's soft breath | square `Wave` rings thrown out of the mouth growing as they slow, ember pixels, white flecks, steam |
| the giant's footfall | the T-Rex's step: a thin square ring of its light under the dust |

Kept from the pass before, as house shapes: a crater that smoulders (`Smoulder`: embers, square flames, a breath of
heat), the giant's flames grown with it, a heat pooled under its feet (`Ground`), the light ember instead of pale.
Delayed bursts go through one list (`minotaurFx.Later`) thrown at most 18 a frame, since a template has 24 copies a
frame. Kept as it was, not judged here: the ghost axe itself (the Double Axe's mesh, Neon in a ForceField shell), the
horns' ribbons, the shared `Slam` burst.

Films: `preview/house/` (`rush`, `rush_top`, `axe`, `axe_top`, `frenzy`, `frenzy_side`), the films before this round
beside this one's (`preview/before_round3/`); close ones `abilities/rush_close`, `axe_close`, `frenzy_close`. Played
in the lobby by keys at a booth: Bull Rush, the Ghost Axe and Frenzy threw `Ring`, `Print` (57 copies), `Plough`,
`Fence`, `Pillar`, `Smoulder`, no error; no picture seen there. The templates were run into the open Lobby place
(unsaved) and wait to be pasted into the Game place. Every ability is still silent: its fourteen cues
(PlanAbilities.md) are not in the places.

Then, from the user the same day: "The telegraph feels underwhelming compared to the telegraph of the enemies. The
arrow in front of the player on the bull rush was good."

- **Bull Rush's arrow is back as it was** (`Wedge` over `WedgeGlow`, two solid lines from 6.5 studs ahead of the horns
  back to the heap's edges, every number unchanged): the one Beam shape kept, because the user liked it. Taking out a
  piece the user had seen and not complained of was the mistake: a restyle keeps what worked.
- **The Ghost Axe's rectangle is drawn as an enemy's line warning is**: TelegraphController's own `Line` and
  `LineSweep` textures on two flat parts (`GhostRectOutline`, `GhostRectSweep` in `Workspace.MinotaurFx`), tinted the
  class's ember above 1 (1.6, 0.6, 0.14) as the enemies' magenta is, with their numbers: it lands 1.18 big and settles
  in 0.14 s, its outline pulses from 1.5 to 7 times a second as the axe grows (flaring with each jump), its fill sweeps
  from the caster's end to full as the axe finishes growing (drawn dark under its white front, `FILL_LIGHT`), it heats
  0.55 of the way to white-hot through the fall, and as the axe lands flashes white-hot, swelling 7% and fading over
  0.32 s. The fence of pixels stays on its edge. One flat piece at the caster's floor, not cut to the nav floor as an
  enemy's is: a step or a deck under it is not followed.
- ror lays a Top face's texture from the opposite corner to the engine (section 33), so `preview_abilities.sh` points
  the two parts at copies of the textures turned half round (`preview/textures/`).

Played in the lobby by keys at a booth: the arrow drawn through the charge; the warning popped in at 3.8 by 10 studs,
swept to full by its last jump (13.3 by 35.6), flashed and faded as the axe landed, and was gone 0.5 s after; no
error. Not seen there as a picture.

Then: "The ultimate should also have a telegraph on where the player is landing and move with the steer."

- **Frenzy's landing is the enemies' round warning** (`CircleLarge` from 16 studs, `CircleSmall` under, over
  `CircleSweep`), as big as the landing's reach, drawn by the caster's own client every frame of the leap at the
  steered landing (`frenzyFx.Aim` from the kind's `flyOwn`, on the floor under its target): it pops in, its outline
  pulses faster as the landing nears, its fill grows from the middle to full as the body comes down, it heats over its
  last 0.18 s, and it flashes where the body actually came down (`frenzyFx.Aimed`).
- **One warning code for the class**: the pieces, their textures, the line and the circle and the timings moved into
  `minotaurFx` (`Warn`, `NewWarning`, `DrawLine`, `DrawCircle`, `WarningPulse`), which the Ghost Axe's rectangle uses
  too.
- Only the caster sees it: the other clients get the leap's first aim (`FrenzyLeapt`), not the steering nor the
  caster's levelled reach. Drawing it for them needs both on the wire.
- Played in the lobby holding D through the leap: the circle popped in at 44 studs across and settled at 42.6 (16
  studs of reach), slid 9 studs with the key, its fill grew to 33.5 and it flashed where the body came down, 5.6 studs
  short of the steered point: the leap lands on the first floor it meets past 55% of its flight (`LAND_FROM`), so
  the drawn landing can run ahead of the real one when steered. No error.
- Films: `abilities/frenzy_aim`, `frenzy_aim_slow` (`"Steer"` in the scene's context, 9 studs a second).


## 67. Kill All The Monsters: the Lich's abilities, a skull that marks, spikes out of the dead, a giant hand and two guards under a storm (built and uploaded 2026-12-05, seen in ror, unplayed)

The Doom passive and the class's aura, Corpse Lance, the Grasp of the Grave and Doomsday (PlanAbilities.md): kit
`LichFx` (`Assets/effects/lich`, its README), drawn by `src/Global/Client/Utils/lichFx.luau` (what they share: bursts,
a blow on the floor in the house look, lights, the floor broken up, bricks and bone thrown, what rides a part, a
warning on the floor through `floorWarning`, and the class's models as rigs of rigid pieces posed by code) under `doomFx`,
`corpseLanceFx`, `graspFx`, `doomsdayFx` and `bonePileFx`, each said when by its kind. Asked for as "the most
satisfying and juicier it can be". Its colours are the class's own: the Doom skull's cold violet (white-violet where
it is hot, down to night) for what the Lich does, and the soul blue the bones burn with for what the bones do. Bone,
rock and dust are not light.

| Moment | What it draws |
| --- | --- |
| The aura | `Aura` in a box riding the torso: slow violet wisps and soul motes lifting, and a faint violet PointLight. On every Lich all match, so it is faint and never a flame |
| Doom | the crystal skull's own model as a rig of five pieces over the marked body, 62% of its height: it faces the eye, bobs, nods, its chevron bobbing under it, its jaw chattering three times every few seconds, a pixel dripping off it now and then (`DoomDrip`). Moving on, it flies in 0.42 s on an arc turning over once, its jaw thrown open on the way in and snapped shut as it arrives (`DoomLand`: a snap of light, bars thrown down at the body). A Doomsday's line is the same skull at 60%, up to ten, 0.05 s apart |
| Corpse Lance, called | `Call`: five soul pixels hung between the Lich's chest and each place as its spike bursts out (a row of squares that pop, never a line); each spike bursting up out of the floor one after another over the first half of the wait (`SpikeBurst`: dust, rock, bone, a soul snap, a pool), its four loose shards thrown off, up past where it hangs and back, crooked |
| Corpse Lance, hanging and flying | each spike bobs, turns onto its body, and draws back 1.3 studs over the last 0.09 s; then flies on a low arc that starts slow and ends fast, its marrow's ribbon behind it (`SpikeTrail`), the volley 0.045 s apart |
| Corpse Lance, landing | `SpikeHit` along the flight (a white-violet heart, soul bars and sparks on through the body, bone splinters), a soul light, what it kills thrown on along the flight (`blasts`); the spike stands 0.3 s (0.7 in the floor) and crumbles (`SpikeBreak`, three chips of bone as parts) |
| A pile of bones | one MeshPart of five (`bonePileFx`): up out of the floor past its size and back with `PileRise`, a soul mote off it now and then, smaller as spikes are fired from it, broken up with its last, sunk when its time is over |
| The Grasp, clawing out | the forearm up out of the floor from all of it under, turned and unwinding, fingers flung wide (Reach) and closing to the claw; `HandBurst` (rock, dust, a geyser of soul light, a violet pool), the floor broken round its hole, bricks, a soul light |
| The Grasp, sliding | on a spring after the server's word, leaning into its way, swaying, its fingers clawing the air one after another; every 3.2 studs `HandDust`, a glowing violet square where its hole was (`Print`) and a chunk of floor stood up on each side (the wake); soul motes off its claws |
| The Grasp, coming down | the palm's warning on the floor (below); rocked back 0.42 rad with its fingers spread over 0.3 s, then over in 0.14 s faster and faster onto its palm; `lichFx.Blow`: the explosion's glow in violet at the palm's size, `Ring` (a pool of violet light, a fat square ring out to the reach with its corners on it, an echo past it), a crater of the floor's own chunks with five cracks of glowing squares laid as the ring passes them, 16 bricks, a light; each body it kills goes down into the floor as it stood (`sinks`) with `Pull` (wisps drawn down, a dark pool); the hand jolts, lies half a second and sinks with `Sink` |
| Doomsday, the sky | `Storm` in a box standing 46 studs over the Lich: violet-grey clouds rolling in, a light swelling inside them, soul light falling out of them; a ColorCorrectionEffect of our own (`LichStorm`) darkens and tints every eye within 90 studs (none past 220), eased in over 0.7 s and out once the guards strike |
| Doomsday, a guard rising | `Strike`: a column of soul pixels driven down from the clouds onto its spot, and a soul light; on its Rise clip (Animations.md 37) the floor breaks where the clip comes through it: `HandBurst` and a small crater at each fist as it starts, `GuardRise` (rock thrown high, dust, a column of soul light, a violet pool), the body's crater 7 studs out and 16 bricks as the crown comes through at 0.52 s, dust and bricks again as the shoulders follow, its soul thrown off its chest as it roars at 1.37 s; `GuardWake` streaming off its chest from the start |
| Doomsday, the charge (`doomRayFx`, round 2 below) | from the cast: a magic circle 17 studs across turning on the floor under the Lich, a smaller one turning against it inside, runes and motes lifting off them (`ChargeFloor`); from 0.25 s a ball of soul light 4.5 studs before the Lich and 4 up (two Neon spheres, a pale heart in a deep violet shell) swelling smoothly from a seed to 3.2 studs by the shot, its halo, arcs cracking off it, pixels spat (`Charge`), a light coming up with it; streaks of soul light flying into it from a ring square to the aim, 8 to 12 studs out, creeping at the outside and whipping in, one every 0.1 s at first and every 0.02 s at the end, none launched that could not land by the shot (`Streak`, the only Beams but the ray's); at 0.75, 1.3 and 1.85 s the charge steps: `ChargeNotch` at the ball and a magic circle opens across the aim ahead of it (5, 6.6 and 8.4 studs across, 2.4, 4.7 and 7.4 past the ball, turning against each other), every circle turning up to five times as fast by the shot |
| Doomsday, the ray | no warning on the floor. `RayMuzzle` (the ball blown open: a heart, a fat square ring and a magic circle thrown open across the aim, bars and pixels down it, sparks back off it), the circles flaring and swelling away one after another, the Lich's lens let go; the Laser Cannon's layers in violet (section 55): a faint band of light, a body of deep violet PAINT, a white-violet core, two rows of pixels racing down it at 150 and 230 studs a second, each ribbon two Beams (a neck leaving the ball at 0.3 of its width and opening over 16 studs, then its run); it shoots out over 0.07 s 0.6 too fat, throbs at 13 and 29 Hz, and collapses over its last 0.32 s, the band first and the core a hairline to the end, 1.4 s in all; square rings flying 95 studs down it and magic circles 36 (`RayLine`), pixels shed off its first 110 studs (`RayShed`); the floor under its first 130 studs as its front passes at 650 studs a second: `RayErupt` every 6 studs across its dealt width, a chunk of floor stood up and a glowing square on each edge every 8, a row of squares down its middle; on a wall `RayHit` (a pool, a heart, molten pixels, sparks, smoke, a square ring pulsed out every 0.16 s) and the wall's bricks torn out; what it kills is thrown off its line (`blasts`); `RayEnd` as the last of it goes |
| Doomsday, a blow | the blow's warning from its start to its Impact (a swing's band filled the way the claws rake; a slam's two fists), flashed as it lands. A swing: `Rake` in five bursts across the band over 0.16 s, each with a chunk of floor stood up behind it and a glowing square left under it (the furrow), 12 bricks thrown the way it rakes. A slam: `lichFx.Blow` at each fist |
| Doomsday, the end | the Collapse clip; as the bones land `GuardFall` (dust, bone, the soul let go upward) and 16 chips of bone as parts; the fallen mesh fades out over the pile of bones the server lays there |

What to keep:

- **A player's blow is warned of as an enemy's is** (the user's, of the Ghost Axe, 2026-12-05), through the one
  warning code (`Client/Utils/floorWarning`, which TelegraphController and the Minotaur draw with too):
  `lichFx.NewZone`, `DrawZone` and `FlashZone` are that module in the class's violet (1.05, 0.5, 2), with its own
  numbers (it lands 1.18 big and settles in 0.14 s, its outline pulses from 1.5 to 7 times a second, its fill grows to
  full by the blow, it heats over its last 0.18 s, and the blow flashes it white-hot, swelling 7%, over 0.32 s).
- **A model of rigid pieces is a rig the code poses** (`lichFx.NewRig`, `PoseRig`, `lichRigs`): each piece is a
  MeshPart named for its bone with a `Pivot` attachment, a pose is one turn a bone, two poses blend bone by bone
  (`CFrame:Lerp`), and every piece moves in one `BulkMoveTo`. The hand's whole motion is three stored poses, a lean
  about its elbow and a share a finger; the skull's is a hinge and a slide. Animations.md 36.
- **What stands far over the play is scenery, not a burst**: `lichFx.Stand` and `Feed`'s last argument (README).
- **The grade is an effect of our own in Lighting**, never the place's: other code owns those.
- **A guard is an ally nothing can hit**: no Highlight, nothing queries it, and its Lich sees through it.
- **A delayed thing is stepped, never `task.delay`ed**: a volley, a blow's echo and a pile's arrival are lists the
  frame step lands, on the match's seconds, so they hold with the match's clock.

### Held against the Minotaur's third round (section 66), the same day

The first pass here was drawn before that round was written; read against it, what was not the house look and what
replaced it (the films are after):

| Was | Now |
| --- | --- |
| `Shock` / `ShockWall`: a thin round ring and a standing wall of solid Beam, with a second ring thrown by code | `Ring`: the house look's square ring baked to 7 studs of reach (a pool, a fat square frame, its echo), drawn in eighths of that rounded down (`lichFx.Shock`). Its frame gives 30% of its light: violet as pure light over a pale floor was a white frame |
| `Thread`: a Beam from the Lich to each place a spike bursts out | `Call`: five soul pixels hung along that way |
| `StormBolt`: a Beam from the clouds to a guard's spot | `Strike`: a column of soul pixels driven down from the clouds (the template's +Y aimed down) |
| no mark left on the floor but pools | `Print`: a glowing square (white the frame it is laid, violet, night, gone in about 1.2 s) through `lichFx.Later`, at most 18 a frame: a blow's cracks as its ring passes, the hand's hole as it slides, a rake's furrow, the ray's two edges |
| the ray's core held white | white for 0.1 s, then violet; its light is violet, not pale |
| a warning code of lichFx's own (a copy of the Ghost Axe's) | `floorWarning`, the one warning code: the pop as it lands and the heat over its last moment came with it |

Kept: the ray's Beams (a ray is a beam: the Laser Cannon's and the Orbital Cannon's are), the spikes' and the
skull's ribbons (Trails behind a thing that flies), and every burst, which was already the pistol kit's squares.

### Round 2 (2026-12-05, the user's, after trying it in the lobby)

"The Q should have an attack even when there are no bone piles on the floor. The E stays still on the lobby. The
ultimate ray should not have a telegraph, it should be infinite length until there is a wall or a big length, like the
laser cannon. Make the ultimate ray more like the rays of the laser cannon or the orbital cannon. I want the ray to
have a big buildup with magic circles, a ball forming in front of the player with rays going into it, mostly like the
ultimate of the revolver" (Ballarc's Death Line, its VFX.md 19).

- **An ability always does something when it is pressed.** Corpse Lance with nothing lying near was refused before it
  was paid; now the Lich's own three spikes claw out of the floor round their feet (PlanAbilities.md).
- **A thing that hunts must be seen to travel.** The hand's palm lands a forearm ahead of its hole, so a crowd round
  the caster's feet was inside its reach and it stood still; it now ploughs through and whips round (PlanAbilities.md;
  the films `grasp_near`, `grasp_near_top`). Work a mover's reach out against where its targets usually stand before
  filming it on a crowd 36 studs off, as the first films were.
- **An ultimate's ray is charged, not warned of.** The rectangle on the floor went. The charge is Ballarc's: streaks
  into a ball, stepped, paced to the shot, with only the streaks and the circles stepping and everything that glows
  rising smoothly. The magic circle is the Eye Book's `seal`, already uploaded (`Assets/effects/eyebook/images.json`):
  a Texture on both faces of a flat unseen part, one tile a face whatever its size, turned by its CFrame, its
  Color3 above 1 so it glows; the kit's bursts throw it as a particle too (`seal()`, as the Eye Book's kit does).
- **The ray is the Laser Cannon's recipe, three times as wide.** What the renders sent back:
  - **Violet paint at the kit's violet is lilac.** The body is a deeper one (122, 60, 240) with no light added; the
    first ray, body at a fifth of its light under a band of full light, was a pale lilac bar.
  - **A wide ribbon beside its own Lich's camera is a pane of light over half the screen** (the Laser Cannon's lesson
    at three times its width): each ribbon leaves the ball at 0.3 of its width and opens over 16 studs.
  - **The shot flooded the caster's view white**: a 7 stud heart, sixteen bars and a ring and a circle at full light,
    all between the camera and the aim. The heart is 3.6, the ring and the bars give a third to a half of their
    light, the circles flare to a pale violet (never white), and the ball, which stands between the eye and where
    the ray lands, settles to 0.65 of its size once it has fired.
  - **Rings flung down a ray outlive it**: a ring living the ray's whole length was still flying after the ray had
    gone. They live 95 studs and none is thrown that would outlast the collapse.
  - **A halo sized for the full ball swallows the seed**: three halos, the one fed that the charge's step is at.
  - **A NumberRange cannot run backwards** (`NumberRange.new(0.2, 0.035)` throws): a pace that shortens is a Vector2.
- Dealt once down its whole length, then to whatever walks into it for 0.6 s (a body once): a beam drawn for 1.4 s
  that had hurt only what stood in it on its first frame would be a lie for the rest.

Films: `doomsday_charge` (from where its Lich's camera is), `doomsday_charge_side`, `doomsday_ray` (the shot at a
quarter speed), `doomsday_wall` (into a wall 70 studs off), `lance_own`, `grasp_near`, `grasp_near_top`.

Not seen: any of it in play (Studio's MCP server was not connected), real bodies pulled under or thrown, the caster's
stance (BodyPoseController.Stance), their camera, the place's bloom on the ball's Neon and the circles, the circles'
Textures in the engine (ror lays a Top face's picture from the other corner, which a whole tile does not show), the
uploaded models and clips in the engine. Films: `Assets/effects/lich/preview/abilities/` (README).

### Round 3 (2026-12-05, the user's)

"Add the death and hit animations to the giant skeletons. Also 4 skeletons are not too much? they are also in front of
my spell so we can reduce it to 2 one at the left and other at the right. The hand does too low of a movement forward
and it doesn't leave any effect in the floor, it should make rocks while moving and it should not change rotations on
the attack, it should try to change its rotation while moving, so it should steer where he wants to slam while also
making the most damage to the enemies. The lances just appear and sometimes they appear inside their target so they
fly too little and they disappear in a snap too, they can come out from the floor just like the hand and also impale
in the floor where the enemy is. The aura of the lich is also too little of an effect."

- **Two guards, one each side** (`LichCore.PostWay`), out of the ray's way; each turns 95 degrees off its post so the
  two cover the round but straight behind. The Death and Hit clips (Animations.md 38) are played the moment their ids
  are in `LichCore.GUARD_CLIPS`; the upload is the one step left (below).
- **A mover steers as it goes; it never turns standing.** The hand's first fix (round 2) ploughed through a near crowd
  and whipped round on the spot at 540 degrees a second, which read as a turn on the attack. Now it turns only while
  it slides (`LichCore.GraspSteer`, one law for the server and the film): the circle whose palm passes over the crowd
  when that is wide enough to drive, else veering off at its full turn until there is room, then coming round. Two
  laws were tried and dropped first, and are worth knowing: aiming the HOLE at the crowd orbits it forever (the palm
  is a forearm ahead), and switching between "veer" and "turn" by a distance test chatters between them every frame
  and drifts off. The exact arc needs no state. It is checked on a grid of crowd spots (121, from 60 ahead to 20
  behind and 40 each side) at three speeds and two hand sizes: every one reached, 0.9 s on the mean. Which crowd it
  goes for weighs the bodies against the seconds to be over them, worked out by running the same law ahead
  (`LichCore.GraspReach`). It glides on as it rears, its way held; the client carries the server's 10 a second word
  on at the speed and turn of the last two (`graspFx.Move`), so its turns do not lag a tenth of a second behind.
- **A thing that ploughs leaves a furrow**: every 2.4 studs a chunk of the floor stood up either side of the hole
  (brokenFloor, leaning off the furrow as a crater's chunks lean off its middle), bricks thrown off both sides and
  ahead, and dust over the hue's dark smoke. The chunks are the floor's own colour, so on sand they read by their
  shadows and studs, not their colour. A rock pool is shared (220 slabs): count what a mover lays a second times how
  long each stands before picking a spacing.
- **A projectile that rises among its targets must rise over them.** A spike came up where a body died, inside the
  crowd, and hung 2.4 studs up: in its target. Now the floor cracks open (three of the narrowest chunks round it) and
  the spike is driven up through it to hang 5.5 studs up, then climbs and dives on a curve whose top is over the
  higher end (`corpseLanceFx`'s `flight`), through its body into the floor at its feet, the floor broken round it.
  Its flight is the flat way plus 12 studs at 120 studs a second (0.3 s at the least), which the server deals by.
  **Nothing that stands vanishes in a frame**: it quivers as it goes in, stands 1.1 s and sinks back into the floor
  over 0.5 s shedding bone. **A crater is no hole**: `brokenFloor.Crater` picks its rock by its radius from 1.6 studs
  up, so a 1.7 stud crater a spike buried its caster in a heap; small breaks are a few `PushSlab`s of the narrowest.
- **An aura on all match is still an effect**: the first was eight faint wisps a second. Now violet tongues of soul
  fire and wisps over the hue's dark smoke (its deep tone, unlit, PlanVfx.md's first lesson), fire off both hands, a
  magic circle turning under the feet locked to the Lich (a particle of the Eye Book's seal, a new one fading in as
  the last fades) with runes and a low dark mist, and its light breathing. **Squash stretches the other way from what
  one guesses**: a negative Squash on a camera-facing particle is wide, a positive one tall (the first tongues were
  white streaks across the chest), and past 1 they are needles.

Films: `grasp_near`, `grasp_near_top` (a crowd at the caster's feet: veer, arc, slam), `grasp`, `lance`,
`lance_side`, `lance_slow`, `doom` (the aura), `doomsday_top` (two guards), `doomsday_death`, `doomsday_hit`.
Not seen: any of it in play, the uploaded Death and Hit clips in the engine, the aura on a real avatar (the film's
caster is blocks), the furrow on the arena's own floors.

### Round 4 (2026-12-05, the user's)

"Remove the circles below the lich aura, also by the vfxstudy and its auras, the auras should be locked onto the
playerpart? ... the lances should leave a crater on coming out and on landing. The giant skeletons have transparency
which looks bad, remove it. The lances raise from the positions that I killed, but the ones I killed didn't leave any
piles of bones ... they should always raise near me if there is no piles. There is no need to have telegraphs in things
like the giant skeletons or the skeleton arm ... The arm does not damage while moving, also it goes too fast and then
stops and then lands; it should be more like this video [a hand of blood that rises, slides and topples onto its
target in one motion], the arm goes out moves and lands smoothly, it already starts falling while moving so it never
stops."

- **An aura is locked to the body** (PlanVfx.md 5's note from the packs: behind the body, slow, about sixty alive, a
  second tone over life): every torso and hand layer is LockedToPart, so it goes with the Lich and never trails, and
  its ZOffset is negative (-0.3 to -1.4) so the body draws over it. The floor circle went.
- **A warning is for a blow whose landing its player must judge.** The palm's circle and the guards' bands and fists
  went; the Ghost Axe and Frenzy keep theirs.
- **Nothing of a player's own is drawn see-through to them**: the guards were 30% (72% near the eye) so the caster
  could see past them; with two guards to the sides there is nothing to see past, and see-through "looks bad".
- **A source that is not drawn is no source.** Spikes came out of where bodies had died, and nothing marks that spot
  (a corpse is each client's own and sinks). Only piles of bones fire now; a cast is filled to five out of the floor
  round the Lich.
- **A crater is two sizes.** `brokenFloor.Crater` picks its rock from the radius (1.6 studs up), so a spike's crater
  is asked for with its own rock size (0.3 of the crater default: chunks 1.6 to 2.2 across) at 2.2 studs out of
  the floor and 2.8 where it goes in, for the first 8 and 10 of a volley (the rest a few chunks): a volley of piles is
  two dozen craters. The pool of the kit's rock went from 220 to 320.
- **The hand's attack is one motion** (the reference, measured at 12 frames a second: it rises in about 0.25 s,
  slides slowly and then faster, bends over through the last half second of the slide and slaps down at the end, a
  wide wet trail behind it). Ours now: out of the floor, slide from 35% of its speed up to all of it over 0.4 s, and
  the topple is part of the slide: it starts as soon as the palm, with what it will slide on as it falls, lines up
  with the crowd, lasts 0.6 s at its speed slowing only over the last 40%, and the lean goes over evenly (power 1.5,
  where 2.2 left it standing and then dropping it in two frames). No rearing back. The steering counts the slide of
  the fall into its reach (27 to 29 studs), which made a near crowd's loop wider; the turn went 300 to 250 degrees a
  second so it still reaches every spot of the grid. What it ploughs through is hurt and shoved, and thrown aside
  when it dies (`blasts` at each tear).
- Found filming it: **a film must run the game's numbers**. The film's own speed (38) outlived the data's (30), and
  at 38 the hand looped past a crowd it reaches at 30; the film reads the data's speed's value now.

Films: `grasp`, `grasp_side`, `grasp_slow` (the topple at a quarter speed), `grasp_top`, `grasp_near`,
`grasp_near_top`, `lance`, `lance_side`, `lance_own`, `doom`, `doomsday_own`. Not seen: any of it in play.

### Round 5 (2026-12-05, the user's)

"The particles that go around the sphere ray on doomsday should be more like [Ballarc's] revolver ultimate that they
actually bend their trail and look more like it's charging something. The ray of doomsday should be able to be
steerable while it has already landed, just like the one of Vel'Koz on League of Legends, I would want it to bend a
little while it is steering, also it should be bigger. The lances snap after they go out of the floor ... they should
not snap. The killed one of the mark should leave a bone pile and if it is killed with the ability of the arm it
should leave two bone piles. The giant skeletons slide when the player moves even when they are already coming out of
the floor, the skeletons should move freely and go towards the enemies. The ultimate bar should start going down after
the skeletons can move."

- **A streak into a charge is a curve, not a chord.** Ours set only its two ends' positions, so each was a straight
  stick across the spiral. Ballarc's turns each end's X axis along the path (`CFrame.lookAt(p, p + along) *
  CFrame.Angles(0, pi / 2, 0)`: a Beam leaves its first end along that end's X and arrives at its second along that
  one's) and sets both CurveSizes to a third of the chord, so the Beam is the path's own Hermite span. Ours now does
  the same, head first with both ends looking back down the spiral, with the turn raised from 0.8 to 1.7 radians, the
  tail from 0.34 to 0.5 of the flight and the Beam's Segments from 4 to 16 (a curve on four segments is a polyline).
- **A steered ray is one curve through two legs.** Its near part leaves the ball along the aim, its far part (from
  35% of its length) runs along a way that follows the near one's a little late, and the curve through that corner is
  a quadratic (`LichCore.RayPoint`), which a Beam draws exactly from the neck's end to the far end with CurveSize0 and
  CurveSize1 at two thirds of each leg. The server tests bodies against the same curve in ten pieces. The rest moved
  with it: the rings' box and the shed box ride the ball and the near part, the wall's burn rides the far end, and
  what it sweeps over is marked at random points down it (squares, the floor thrown up, chunks at the edges), which
  the straight ray's one pass of its front could not do. Wider: 7 studs a side (was 5).
- **A thing that turns in the frame it leaves snaps.** A spike hung pointed at its body's chest and left along its
  curve's first way, up toward the top: now it hangs pointed along that way, and its flight eases from the way it hung
  over its first quarter.

Films: `doomsday_charge_side` (the curled streaks), `doomsday`, `doomsday_top` (the guards hunting, the ray swept 40
degrees: the film's `Sweep`), `lance_slow`. Not seen: any of it in play; the caster's own steering (the film steers
another Lich's ray, on the server's word).

### Round 6 (2026-12-05, the user's)

"The ray of the ultimate doesn't have any effect when it impacts on a surface, take the Laser Cannon as the reference.
The particles orbiting around the sphere ... are not smooth, it's like a snap on the position instead of going
smoothly around and then finishing in it, also they don't bend as much as the ones of Ballarc or BeACastleLord, like
if they have a limit. The ray of the ultimate should be steerable smoothly and slowly, not instantly, also changing
directions instantly makes it look robotic. The giant skeletons take too much to start moving, they go out of the floor
and stay still for some seconds, also they should be mindful of where the other is going and where the other is so
they don't go for the same target if not needed and they don't end up inside each other."

- **One Beam bends only so far, and a third of the chord at both ends is wrong for a path that speeds up.** A Hermite
  span's handle at an end is that end's speed times a third of the stretch of path it spans; chord / 3 at both ends
  (round 5, Ballarc's) over-bends the slow tail and flattens the fast head, which is where a streak whipping in turns
  most. A streak is now a chain of `STREAK_PIECES` (4) Beams over its tail, each joint looking back along the path
  and each piece's CurveSize0 / CurveSize1 its own ends' speeds times a third of the flight it spans
  (`doomRayFx.stepStreaks`). Each piece is painted once a launch for its share of the streak (colour, clearness,
  width), so a frame writes only ends and bends.
- **"Orbiting in" is a whirl that speeds up as it closes.** The path turns `STREAK_TURN` 3.4 radians (was 1.7) as
  `t ^ 1.6` while its radius closes as `1 - t ^ 2` (was `t ^ 2.4`, a creep then a snap inward), over 0.7 s (was 0.5),
  so it comes round the ball and ends inside it. The ring's lower half is squashed to a fifth by `sin * (1.2 + 0.8 *
  sin) / 2`, smooth through the ball's level, so a streak may start anywhere round the circle and never goes under
  the floor. Each one the ball drinks swells it 3.5% (at most 16%, gone in 0.12 s).
- **A ray's burn on a wall is the Laser Cannon's, at the ray's size.** The client finds the wall's own face within 6
  studs of where the server stops it (`lichFx.Sight`) and burns it with `RayHit` (a pool of light over a dark smoke of
  the hue, a white heart, molten pixels sprayed and falling, sparks, violet flames and pixels climbing the wall, embers,
  dark smoke, a square ring pulsed every 0.16 s), lights it (a PointLight, 5 bright and 30 studs, flickering a
  quarter), tears bricks out of it every 0.12 s and throws the floor at its foot every 0.14 s. Its first touch, and
  each wall it is swept onto (its end jumping 8 studs in a frame), lands as a blast (`RayLand`: heart, fat square
  shock, bars, pixels, rock, and the explosion glow's layers). As it is swept it writes a scorch along the wall
  (`RayMark`: a nearly solid square of the ray's height at a quarter of its light, white-hot to night over 2 s, with
  a square of light over it that cools in half a second), one every 2.8 studs its end moves. The first touch was
  bricks and a flash; the burn was a pool, a heart, a few pixels and smoke sized for a beam a quarter as wide.
- **A steered thing that turns at a fixed rate is robotic.** The near way now turns as a heavy thing
  (`LichCore.RaySteer`, both sides): its turning speed eases toward what the aim asks at `RAY_STEER_EASE` 6 a second,
  the aim asking for its angle off at a quarter of that (critically damped: no swing past the aim), at most 40 degrees
  a second (was 55, reached in a frame). Measured in lune: a 90 degree sweep reaches 28 degrees a second after 0.2 s,
  holds 40, eases onto the aim from 2.0 s; a reversal turns round over about 0.2 s. The far part follows at 3 (was
  3.5), so a sweep at full speed bends it about 13 degrees.
- **The guards are free once their body is up, and mind each other.** Each hunts from `LichCore.GuardGoes` (its rise
  plus `RISE_GO` 1.5 s: past the Rise's roar, before its Chain), not from 3.1 s for both; `GUARD_AT` (the first's,
  2.0 s) is when the ultimate's time starts, so the bar starts down as the first one moves. They gather speed and brake
  (26 and 34 studs a second a second, to 20) instead of setting off at full speed, never come within 17 studs of
  another guard (any Lich's) and never place a blow nearer, and a crowd within 20 studs of what another hunts or of
  where it floats counts a fifth, one nearer another guard counts 0.6, the one already hunted counts 1.25 (two go for
  one crowd only when there is no other). While the ray burns they keep 8 studs off its sides and leave what it burns
  to it. Between the server's words (10 a second) each client carries a guard on at the speed the last two gave, so it
  glides instead of stepping. The storm's light and clouds, timed to `GUARD_AT` before, are timed to the ray now.

- **Then, the same day: "still doesn't leave anything on the wall like the Laser Cannon."** Two reasons the films could
  not show. Each client drew the ray along its own ways (its own Lich's at once on the aim) but stopped it where the
  server's cast along the server's ways stopped, a beat behind: swept along a wall at an angle, the end was studs inside
  the wall or short of it, and its burn and scorch with it. Each client now casts its own drawn ray against the walls
  (`doomRayFx`'s `measure`, the server's way: from the feet, the near part then the far one), as the Laser Cannon's
  beam is cast on its own client; the server's lengths only deal damage. And `fxBudget` thins a burst far from the
  camera's focus and drops it past 120 to 220 studs by tier, where a 300 stud ray's end often is: the burn, its
  landing, the scorch and the floor at the wall's foot are thrown as scenery now (`lichFx.Burst`'s `isFar`, `Feed`'s
  `isScenery`; the tier still thins them). The scorch lasts 3 s (was 2) and smoulders (embers, a wisp of smoke), as the
  Laser Cannon's `Trail` does. The film's wall stands in its arena now, where the clients' casts find it.

- **Then: "The passive skull should have a pop effect when the enemy is killed."** When its body is killed
  (`Bodies.Killed`, before the server's next look moves the mark) the skull swells 45% over 0.1 s with its jaw thrown
  past open and shivering, then bursts (`DoomPop`: a white-violet flash, bars, crystal shards flung out and falling,
  pixels, the soul let out in wisps and motes, an afterglow and glints, and a light): its five pieces are flung out of
  its middle and up, spinning, falling and fading over 0.5 s. A Doomsday line's small skulls burst the same way.
  Films: `doom` (the line's), `doom_pop` (the marked giant's, at a quarter speed). Silent until the sound round
  (`DoomPop`).

Films: `doomsday_charge`, `doomsday_charge_side` (the streaks), `doomsday_wall` (the burn), `doomsday_wall_close` (the
burn up close, swept away from the camera: the scorch along the wall), `doomsday_wall_own` (from behind the Lich),
`doomsday_top` (the guards). Not seen: any of it in play; the caster's own steering (the film steers another Lich's
ray); the guards against a real crowd's pathing.

Then: FOV through the moves, one aim for every ability, and the enemies' warning made the players' too.

- **The lens held through a move** (`fovPunch.Hold(key, degrees, seconds)`: a widening per holder that eases toward
  its target and adds to the punch, let go with 0): Bull Rush opens 10 degrees through the charge (eased over 0.3 s)
  and closes over 0.18 s as it ends; the Ghost Axe opens 3 degrees a jump (3, 6, 9) and closes over 0.16 s as it
  lands; Frenzy opens 14 degrees through the leap (eased over 0.45 s, so it is still opening as the body comes down)
  and closes over 0.14 s on landing. The punches they replace (out on the start, out again on the end) are gone: a
  view that widens on the blow read as the opposite of the user's "decrease it on the land". Measured in the lobby:
  70 to 80 and back in 0.6 s, 70 to 73, 76, 79 and back, 70 to 82 and back.
- **Every ability aims at what is under the crosshair** (`Local.AimPoint`, the guns' rule too). Bull Rush was the one
  steering its charge by the camera's forward; it steers toward the crosshair's point now (the camera's way only when
  the point is within 3 studs of the body). Frenzy's steering by the keys is untouched.
- **One warning look for enemies and players**: `GlobalClient/Utils/floorWarning` holds the pictures, the pieces and
  how a picture is laid on them, each shape's extent, and the look over its life (pop, pulse, heat, flash, tints);
  TelegraphController keeps only what an enemy's needs besides (its colours, cutting it over the nav floor, the
  network, what the hit throws), and a player's is `floorWarning.NewFlat` and `DrawFlat`: one flat piece for its
  outline and one for its fill, in the class's colour (`minotaurFx.WARNING`). What differs is what an enemy's has to
  be, not how it looks: it is the hitbox cut to the floor the hit covers (walls, decks), fixed once shown, in the Game
  place only (it needs the nav grid); a player's moves and grows every frame, is seen by its caster, and plays in the
  lobby's range too. The enemies' film (`telegraphs/preview/close_shared`) draws the same as before; it had rotted
  (no `TimeCore` among its stand-in Cores) and reads its texture ids from `floorWarning` now.


## 68. What 45 VFX packs and 52 creator posts taught, and the Double Axe filmed before and after (studied 2026-12-05; the film accepted and put in the game the same day)

The user asked for a complete study of `~/Downloads/VFX` (45 open-source anime kits: 26 `.rbxm`, 19 `.rbxl`, 39
recordings) and of `github.com/isaiahagi/roblox-ai` (a reference library: 52 VFX posts by creators on X, a few docs),
then for everything our own effects could gain while keeping the house look (section 30), then for one big effect
filmed before and after with all of it. **PlanVfx.md is the sweep over every kit that follows from this section**;
the study's files are `Assets/effects/vfxpacks/` (a note a pack, close-up strips, the tools, the film).

### How it was read (so the next study takes an afternoon)

- **Numbers**: `tools/jdump.luau` (lune 0.11.2 reads these files whole: no Tags stripping needed any more) writes one
  JSON record an emitter, beam, trail, mesh, light and post effect, with its attributes (`EmitCount`, `EmitDelay`,
  `EmitDuration` are how these kits stage a burst) and saves every script; `tools/agg.py` prints the statistics and
  `tools/packstat.py <dir> <pack> [path]` one compact line an instance, grouped by parent and ordered by delay. They
  read our own `.rbxmx` kits the same way, so theirs and ours are one table.
- **Videos**: `tools/frames.sh` (12 frames a second), `tools/sheets.py` (timestamped contact sheets of the frames
  where something moves), `tools/strip.sh <video> <start> <seconds> <fps> <cols> <out>` for a beat faster than a
  sheet shows. Reading four groups of packs in parallel, each writing a note a pack to one template, took about
  twelve minutes; a first frame, an impact frame and a gap are only seen in a 30 to 60 fps strip.
- **A pack with no recording** is played by `ror video <file>`: ror fires `EmitCount` after `EmitDelay` by default
  (its docs' `playback.md`), so the staged burst plays with no script. Private textures answer 401 and draw nothing.
- **Posts on X** are fetched with no account through the public embed data (`tools/xfetch.py`: the repository's own
  method, read before it was run). The work belongs to its creators: local study only.

### Theirs and ours, as numbers

| | Packs (6,788 emitters) | Ours (1,600 in 28 kits) |
| --- | --- | --- |
| Unlit dark layers, or negative LightEmission | about 15% | about 1% (20 emitters; 18 kits have none) |
| Unlit paint (LightEmission 0) | 48% | 11% |
| Fully additive (0.9 or more) | 27% | 43% |
| First colour key white | 16% | 48% |
| Grow over their life / shrink | 53% / 14% | 32% / 63% |
| Drag on sparks | 7 to 16 | 2 to 6 |
| Staged by a delay | 16% of all, half of the blasts' | in code, in a few kits |
| Beams | 506, two thirds curved, 6 to 8 wide | 49, none curved, 0.75 wide |
| Meshes | 722 MeshParts and 316 SpecialMeshes | none (our solids are stud parts) |

Their stage is a dark baseplate under bloom of 1 to 2 (size 24 to 56, threshold 2); ours is daylight on grass and
sand under bloom 0.1 / 6 / 1.789, so nearly nothing of ours blooms and our glow is what is baked into the sprites.
**The gap is value, not shape or count**: light on a bright floor. Most of what the user has sent back across sections
30 to 67 (a lilac bar, a white frame, a cream slash, lemon yellow, "white on white") is this one thing.

### What the packs do, ranked by what it gives us

1. **Dark under and inside the bright.** Every group of packs does it: a twin of each sprite at Brightness 0 behind
   it, a dark trail under each bright one and longer than it, black bands inside a pillar, a near-black hull round a
   beam, a lightning bolt drawn as a black core in a lit rim. A quarter of one gold burst is brown, unlit.
2. **Every ramp ends in the hue's dark while it is still solid**, then cuts. Nothing fades out pale. What is left at
   the end is small, crisp and darker.
3. **A burst is three to five beats about 0.05 s apart, each another shape**: flash, a gap, the body, the debris,
   the mark. The core stays on the first frame ("punch is the first frame" holds in every pack).
4. **High speed into high drag**: out in three frames, then a hang. With one speed and one drag the debris stops on a
   shell that draws the blast's size for a second.
5. **The mark outlasts the flash eight to ten times** (a ball 0.4 s, its crack 3 s), cooling to dark.
6. **Anticipation is small, then there is a gap, then the blow is whole on one frame**: a three-frame glint, pieces
   flying in, a star shrinking to a dot; 0.1 to 0.2 s of nothing; the full footprint.
7. **The first frame is its own picture**: layers that live 0.03 to 0.07 s, a few very long thin bars, some dark.
   The hottest frame is flat: two tones, no detail; detail arrives on frames 2 to 4.
8. **A swept shape has a front and a back that differ**: a hot unbroken leading edge, the hue behind it, a dark tail
   that breaks up. The sweep breaks along its own path instead of fading.
9. **In daylight, solid things read and light does not**: the one daylight pack is all LightEmission 0; flat-shaded
   cubes in fire colours on bright green read better than anything additive; a daylight cut is white with black
   beside it; a daylight slash leaves the floor darker where it passed for 0.75 s.
10. **Dust belongs to the floor**: thrown flat and fast into heavy drag, neutral, at most 40% solid, a hollow ring.
11. **Multi-point blows roll as a wave**, nearest first, in a fixed 0.2 to 0.3 s whatever the count; chained hits
    leave markers that add up on a 0.10 to 0.15 s beat.
12. **A ray** has a dark edge, layers at two scroll speeds, a busy contact point with a jet back along the ray, and
    ends by its width collapsing in 0.2 to 0.25 s. **A charge** is flicker and a dark heart, then silence, then one
    white frame. **Lightning** is flicker: thickness with three re-strikes, the later ones thicker, the path rolled
    again 12 to 25 times a second, two empty frames between strikes.
13. **Hard geometry as an effect's solid body** (the RedCube pack, the nearest relative of our look): boxes with lit
    edges appear whole on one frame and sink into the floor in 0.45 s, leaving a ring.
14. **The scene answers a big moment**: the world dimmed or drained while the effect keeps its colour; the view
    squeezed in fast and let out slow; a shake that ramps through a charge; a light that decays over 0.15 to 0.4 s.
15. **On a body, tiny and few**: a heal is 34 particles a sixth to a third of a stud across; an aura is about 60 live
    particles behind the body.

The repository's docs add: an effect is "mostly a timing problem, not a texture problem"; build the shape with one
emitter in a flat colour and match the peak frame before the fade; "most effects that look wrong in game are too
small, not too weak": judge at gameplay distance and at a phone's size.

**What does not carry over**: painted flipbooks (48% of their emitters), spun sprites (64% take a random Rotation:
our pixels are never turned), textured meshes, Highlights on casters and "negative highlight" impact frames (our 255
are the enemies'), full-screen white or inverted frames for every client, blur, Brightness 5 to 40, 150 to 800
particles a cast, PointLights of 20 to 35 on every cast, rainbow and hue-crossing ramps.

### Engine facts found on the way

- **Negative LightEmission** is on 8% of their emitters and is outside the documented range (the docs give 0 to 1,
  normal to additive). Not checked in Studio, and ror may not draw it the engine's way: do not use it until it is; an
  unlit dark pixel does the job.
- **Alpha Erosion, Detail and Warp on ParticleEmitters** are a Studio beta since 2026-12-04 (`AlphaErosion`, a
  NumberSequence that dissolves the soft parts of a particle first; a second scrolling `Detail` texture; a `Warp`
  texture). Not in live games: a published place draws the particles without them. Emitters that use them take twice
  the vertex data a particle. No date. **UI particles** (`ParticleEmitter2D` under any GuiObject) are a Studio beta
  since 2026-11-19, not publishable yet. Both read on the DevForum's announcements.
- **ror**: plays `EmitCount` / `EmitDelay` / `EmitDuration` attributes by itself; draws a ColorCorrectionEffect a
  script makes in Lighting while the scene runs (the dim showed); draws a locked inward sphere emitter riding a welded
  part (the gather); a deep red Beam at 40% over grass comes out brown there, as it would in the engine.

### The film: the Double Axe before and after (`Assets/effects/vfxpacks/film`)

The combo was picked because it has a sweep, a finisher, a floor mark, pieces thrown and a wind-up. Before is the
game's `axeFx` and kit; After is a copy with the improvements laid over it (`patch_after.py`: exact replacements over
the game's module, so it can be made again; `make_axe_after.py`: the templates), filmed side by side from the same
cameras by `film.sh` (the combo at real speed, the slam and a sweep at a quarter speed, both from above, and the
combo on sand). PlanVfx.md section 3 has every piece with its numbers and what failed first. What making it taught:

- **A rough mock-up from our own templates is a ten minute check** (`tools/proof.luau`: lune clones a kit's
  emitters into a scene with `EmitCount` / `EmitDelay` attributes, ror plays it). It showed the direction was right
  and that the first idea was wrong before any module was touched.
- **A dark layer is the hue's deep red, never near black, and never a bigger square behind the core.** A dark
  square behind the white heart read as a picture frame; near-black pixels read as black boxes and dirt. A third of
  the pixels in a dark red of the hue, unlit, on the same flight as the bright ones, read as the body of the burst.
- **The same tone is brown or red by how solid it is.** A deep red tail at 40% over grass was mud; at 80% it is red.
- **A dark underlay makes a ring a slab.** Under the square ring at 55% see-through it was an orange carpet over the
  crowd; at 72% the ring only keeps its colour.
- **A row of glowing squares spaced along an arc is the row of dots again** (section 30): the sweep keeps its
  unbroken line and gets an unbroken dark band under it.
- **A box's fill has to glow.** A dark matte block with bright edges was a black cube in a wire frame; a Neon red fill
  with pale edges cooling to ember reads as the hue's own block.
- **The sand film is the judge**: on a pale floor the Before nearly disappears and each deep tone shows what it buys.
- **Stage through one list the frame steps** (`later`), with each beat's layers as data (`SLAM_STAGES`): the kit's
  copies are one frame's own (`kitLayers.Place`), so a delayed beat places its own copy when it is due.

### What the user said of it

- First film: "I actually think that it's a downgrade the trail that leaves the downslam ... I liked more how it
  was before and also I liked a lot the spikes coming out in the trail." The After had swapped the slam's crack
  (`Fissure` over `FissureGlow`) for a row of cooling squares and its blades of light (`Spike`) for pillars of pixels,
  because the Minotaur's same shapes had been sent back (section 66). **That verdict was the Minotaur's, never the
  axe's**: both are back exactly as the game draws them, and section 30's rule is narrowed to say so.
- Asked whether the round shockwave ring and wall should come back too: "No, it's good how you made it." The square
  ring stays, and the user then asked for the sweep over the whole game (PlanVfx.md). Read as the rest of the After
  accepted; not played, not in the game, its cost not measured.

### Where it stands

**The Double Axe's After is the game's** (2026-12-05, the user's word to upload it): `patch_after.py` applied to
`axeFx.luau`, `make_axe_after.py`'s templates moved into `Assets/effects/axe/make_axe_effects_rbxmx.py` (its new slam is
`slam_burst`; the old `slam` stays for the Ghost Axe's landing, which the Minotaur's kit builds from it), the round
`Shock` / `ShockWall` Beams retired. What changed from the film on the way in:

- The boxes ride `motorParts` (pool `AxeBoxes`, 195 parts: three slams' worth): a 1 stud Neon cube a piece under a
  Brick mesh scaled to the box, moved by its joint, the edges' colour written only when it changes. The film made and
  destroyed 65 parts a slam.
- The view's dim is the local player's own slam only (`TBlow.IsOwn`), at CLOSE_SLAM (about a third) in first person.
- `AxeController` tells the raise at the slam's press (`axeFx.Raise(host, head, isClose)`): nothing in first person.
- Filmed through the game's module and kit from the film's cameras (`Assets/effects/axe/preview/ingame_*.mp4`, the
  accepted film on the left): the same picture frame for frame.

Not yet done from PlanVfx.md's Step 0: the helpers (`shade`, `paint_pixels`, `long_bars`, `hang_sparks`) live in the
axe's generator, not the pistol's; `later` is the axe's own list, not a shared staged burst; the cost is not measured
in ree. Not seen: Studio's lighting, the real first person, a match.

## 69. The sweep over every kit to section 68's lessons (2026-12-05, filmed before and after in ror, in both places, unplayed)

The user's go: "Change all the vfx to meet the criteria of the new study of vfx ... Make sure it's the most
satisfying and juicier it can be." Every kit but the telegraphs (a warning is the hitbox) and the bench looks was
held to PlanVfx.md's checklist, eight kits' groups side by side, each filmed before and after from the same cameras.

**Shared forms, once** (in `Assets/effects/pistol/make_pistol_effects_rbxmx.py`, above `kit()`; the pistol's own
output is unchanged by them): `deep_of` / `dark_of` (a hue's deep and dark tones: its own hue, saturated, warm hues
turned toward red so gold cools to bronze and never to olive; the flame's come out at the axe's (146, 42, 24) /
(90, 26, 15)), `paint_ramp`, `hang_speed` (radius x drag x 0.693), `shade`, `paint_pixels`, `long_bars`,
`hang_sparks`, `molten`, `scorch`, `dust_flat`, and **`emitter(..., delay=s)`: a staged beat with no code**, the
particle hidden for `delay` and its look squeezed into the rest of a life grown by it. It flies while hidden, so a
delayed layer is a slow or dragged one (dust, glints, puffs, a body); sparks stay on the hit frame.

**What every kit got**: ramps that end in the hue's dark while solid; a third of each burst's pixels in the deep tone,
unlit; on frequent things (a bullet hit, a step, a strum, a plain enemy hit) counts swapped, never added; on big
moments long bars light and dark on the first frame, sparks or a shell thrown to hang on the burst's edge, a body,
later beats by `delay`, a stain that stays, flat dust, and the light spreading as it dies. Every new layer is looked
up nil-safe, so the code draws the old templates in the places until the snippets are pasted.

**Rounds inside the sweep that failed first** (do not repeat): a dark tone on a dark skin came out near black (it
has a brightness floor now, `enemyImpacts`); dark ember bars 8 studs long read as planks (5 now, the nuke); a dark
third in a mushroom cap hung off its side from far away, and on a rolling front read as specks on the horizon; dark
sparks over the sky read as flies (revive's end in the deep pink); the Eye Book's first-frame bars came out as a white
lens star (a look sent back before): thin crimson and dark lines; bars longer than the splash crossed the crowd (the
flask); the guitar's dark column pixels stood above the flames as blocks; gold's computed deep brown read as dirt
(the guns' gold cools to amber, `GOLD_DUSK`, `GOLD_DARK`); a flat dust ring from one emitter's SpreadAngle is not
usable (a cone, never a disc). Close to the camera, a fire's big deep-red squares can read as flat blocks (the nuke
and rocket films): the thing to look at first in Studio.

**Biggest visible changes** (each kit's note scores them): NUKE ALL, the Spider Queen's and T-Rex's death falls, the
Rocket Launcher's blast, the Ghost Axe's jumps (no longer pure white: 3 white frames a jump), enemy crits and
overkills, the Eye Book's burst, the T-Rex's stomp. Least: footsteps, worn tricks (Tyrant and Brood throw the bosses'
kits), the Boombox's beats. Silk, warnings, the Boombox's unbroken ring, the axe's crack and blades, the Minotaur's
square Ring and Print and every look the kits' sections say was asked for are kept. One look changed that was not
named: the Lich's square ring is now sized to its reach (it was drawn at 0.71 of a half reach past what it hits).

**Cost** (by count, not measured in ree): big bursts +17 to 60% (rocket 33%, fireball 85 to 111, a giant die 105 to
169, T-Rex stomp 85 to 141, overkill 41 to 58), frequent ones the same. The guns' snippet is six files now (one had
grown past the command bar's 67 KB).

**Where it is**: generators, `.rbxmx` and `.luau` snippets regenerated (checked: each snippet is what its generator
writes), 34 client modules changed, stylua / selene / compile clean. Run into both places and saved the same evening
(`tools/studio_mcp.py run`), not seen in Studio
or under its bloom, not in first person, the cost not measured in ree. Preview harnesses that had fallen behind the
code (fireball, dice, eye book, boombox, flask, spatula, abilities, steps, enemy, upgrade, health, Bull Rush, guns)
were fixed without changing a look. Films: `Assets/effects/vfxpacks/sweep/out/` (`REEL_biggest_changes.mp4` joins the
biggest), notes a kit in `sweep/notes/`, `pair.sh` films any shot again, `before/` is the tree before the sweep.

**A streak is drawn only while it travels** (the user, 2026-12-05, on the sweep's upgrade and crits: "pointing
outwards and then pointing downwards but all in the same space ... the sweet spot of the squashed lines are when they
are traveling from an explosion but not when they are falling straight down or settling"). A sprite along its
flight (`VelocityParallel`, squashed long) slowed by Drag stands as a still bar, and pulled by Acceleration it turns
to point straight down and falls where it stopped. Of the 45 packs' 1,422 moving streaks only 79 are still drawn
after they turn (`Assets/effects/vfxpacks/tools/streaks.py packs|rbxmx`): a streak in heavy drag gets no gravity,
and half of them shorten as they slow (Squash keyed toward square over the life, a motion blur). BeACastleLord's
are the same: Drag 1 to 2, lives 0.2 to 0.55 s, shrinking to nothing in flight.

So the pistol generator's `emitter()` fits every `VelocityParallel` emitter with a stretch (`_while_travelling`):
its life ends before it has turned 35 degrees and points 50 degrees down its pull (thrown level, 45 or 80 degrees
up, at its slowest speed; one thrown along its pull never turns) and before it falls under 0.15 of its launch speed
(the packs' heavy-drag streaks end at a median 0.15), a delayed layer's hidden flight counted in; where gravity would
end it before 0.85 of its given life, **the gravity is eased instead** (it arcs less and flies on); its squash follows
its speed, never under 0.4 of the stretch. A drip thrown at next to nothing is left alone; `keep_life=True` opts out.

**Round two, the same day: thick, glowing and seen beats thin and correct.** The first fit cut at 35 degrees of
turn and 0.3 of the speed, and the sweep had already swapped the explosion glow's thick hot shrapnel (`streaks`:
60 to 110 studs a second into drag 2.5, 0.3 to 0.5 s, LightEmission 1) for thin "jump and hang" sparks in drag 9 to
11: together they lived 0.1 to 0.17 s, only inside the flash ("you replaced them for lines that are not as thick,
they don't have as much seconds for lifetime so they are not even seen and they are not as glowy ... the glow made
them better for the explosion"; the T-Rex stomp's "only live enough to be inside of other effects"). Every swapped
streak went back to its pre-sweep definition (rocket and grenade, Decoy, Orbital, the Trophy Belt's quake, crossbow,
dice, fireball, flask, whip, the Lich's and Minotaur's sparks, the T-Rex's escape blast, the grenade's bounce), and
`hang_sparks` is gone: **`fly_sparks`** is the explosion glow's streaks for any kit (thrown at 3.4 to 6.3 radii a
second into drag 2.5, 0.3 to 0.55 s, thick, brightness 2), the T-Rex's drawn 1.4 times thicker to read past its body,
and the Double Axe's slam throws them too. **What hangs is square pixels, never a streak.** The Upgrade's Flecks and
Sparks went back to the old glowing pixels (the user prefers them there even fixed); Health-up's keep the fitted
streaks.

**A kit's later beats are one shared list**: `Client/Utils/fxLater` (`Add(calls, at, run)`, `Step(calls, now)`), run
from the kit's own frame step on the clock it keeps, never `task.delay` (which runs outside the step: a burst it threw
would miss the frame's copies and ignore a slowed or held kit clock). The axe, the T-Rex, the Spider Queen, the Lich,
the Minotaur and `gunFx`'s blast bricks each carried a copy of the same loop; a layer that only waits is `delay=` in
its template instead and needs no code.

**Tools the sweep left** (`Assets/effects/vfxpacks/`): `sweep/pair.sh` (BEFORE | AFTER of any preview shot from the
tree as it was), `sweep/again.sh` (a new render beside a kept half), `sweep/reel.sh` (films behind title cards),
`tools/streaks.py` (every streak's turn and settle, ours or a pack's). Several preview harnesses had fallen behind
the code and drew nothing with no complaint but a `script error` in their log: read the log of any film before
judging it. A kit's notes (`sweep/notes/`) were written before the streaks' second round.

- **The glide's effects** (2026-12-05, PlanAbilities.md "The Lich's own look", Animations.md 40; filmed in ror on a
  stand-in, `Assets/effects/lich/preview/glide/`): `GlideToes` at each toe (soul fire locked to the leg and a slow
  drip let go), `GlideWake` beside it fed with the speed (wisps and soul motes left hanging, never locked: the one part
  of the Lich's look that trails, since it is the motion), the feet's mist thicker with speed, and `GlideLand` for a
  landing, a hop and a push off from a stand: the mist blown out low, wisps, motes. No ring and no flash: a body
  settling is no blow. All through `doomFx.GlideCue`, on the frame the pose's cue fires.

## 70. Kill All The Monsters: the Witch's abilities, a bottle of healing, a cauldron that boils the crowd out and a broom ride over the team (built 2026-12-05, seen in ror, cast in a Lobby playtest by probe)

Potion Toss, the Cauldron, Midnight Ride and the class's look (PlanAbilities.md): kit `WitchFx`
(`Assets/effects/witch`, its README), drawn by `src/Global/Client/Utils/witchFx.luau` under `potionFx`, `cauldronFx`
and `rideFx`. Asked for as "the most satisfying and juicier it can be". Its colours are the Healing Potion's (its
brew from white-hot through rose to wine, gold for sparkles), the campfire's orange and a midnight violet; what heals
is rose and gold, the poison's and the weapons' green kept out. The models are the Healing Potion, the Cauldron and
the Broom (Models.md 49 to 52), cloned with their pixel art drawn crisp.

| Moment | What it draws |
| --- | --- |
| The class's look | every Witch riding her Broom all the time (from the same evening, below), its glass heart hanging on its cord as a pendulum (toward the world's down less the broom's push); `Hands`: a few rose and gold sparkles drifting off each hand, all match |
| Potion Toss, the throw | the chest wound back and thrown forward with a jolt up the arm (the second bottle of an empowered throw from the other hand); the Healing Potion's model 1.25 times its size lobbed on WitchCore's arc onto the teammate's chest, following them, tumbling end over end, a rose ribbon and gold sparkles behind it on a carrier that never turns |
| Potion Toss, the smash | `PotionSmash` on their chest: a white-hot heart, a rose bloom, a square frame snapping open, shards of rose glass thrown out to fall and tumble, the brew splashed in paint with its deep third, gold sparkles that jump, hang and twinkle, a few sparks flung on; the cork popping off the way it flew, spinning; `Healed` riding their body (a square ring opening at the feet, a pool, rose pixels thrown up the body, a bloom, gold glints); the potion's heart over their head (below); a rose light; its splash's reach as the kit's square `Ring` on the floor, and `Burn` on each monster it burns (a white-hot blink, gold sparks sizzling straight up off it, rose pixels, pale smoke) as it is shoved back |
| The Cauldron, called | the arm thrown up and the head back; `Poof` 34 studs over the spot (plum smoke, sparkles, a pale frame, a flash), the pot falling as a thing falls (slow at the top, fastest as it lands), tumbled and spinning and righting itself, pale smoke and sparkles streaming off it (`FallTrail`), its own `Shadow` growing on the floor under it (not a warning: it lands where it is aimed) |
| The Cauldron, landing | the house look's blow at 7 studs in beats (`witchFx.Blow`, the Double Axe's slam as section 68 built it in rose, with a fountain of brew thrown up out of the pot and a wine stain that stays), a square ring, the floor broken 6.5 studs round it and 16 bricks; the pot pops 16% past its size and rocks itself still over 0.9 s; views shake by distance, its caster's pad buzzes |
| The Cauldron, boiling | `Fire` under it (flames licking off the logs, embers, smoke) and a flickering orange light; `Steam` off the brew (pink steam, popping brew pixels, gold sparkles lifting); its ladle stirring once in 2.6 s, its three bubbles swelling and popping out of step, its brew bobbing; a ring of glowing rose squares where its heal reaches (`RingGlow`, one every 3.2 studs, each a square lying on the floor and motes lifting off it); every second `Gush` (the brew spat up out of the pot, steam) and a square ring pulsed out to the ring's reach |
| The Cauldron, spitting and healing | a monster boiled and thrown out past the ring: `Boil` over its chest (brew splashed, pink steam); a teammate healed: `HealSmall` on their body, the heart over them at most every 1.4 s |
| The Cauldron, boiled dry | `Sink`: steam, smoke, its last brew pixels, dust, as it sinks into the floor over 0.7 s |
| Midnight Ride, the take-off | the broom she sits on crouches (its lift spring thrown down) and climbs nose up, she leans into the flight with her head up; `Mount` at her feet (a square ring, sparkles spiralling up, pink smoke, rose pixels); her lens opens 9 degrees |
| Midnight Ride, the first pass | `Wave`: a thin square frame racing out from where she took off at the heal's own 120 studs a second (baked to 58 studs: a particle no bigger than the kits' biggest), a deep frame under it and a pale echo; each teammate it reaches gets `HealBig` (the heal landing at 1.5 times) and the heart at 1.7 |
| Midnight Ride, flying | `Rain` off the brush (gold sparkles falling to the team below and twinkling, rose motes, midnight motes hanging), `RideTrail` (a ribbon rose into midnight), a rose light riding the broom, and a midnight grade on every eye within 70 studs of a rider (none past 160): its own ColorCorrectionEffect (`WitchNight`), never the place's; a teammate under her sparks gets `HealSmall` |
| Midnight Ride, landing | `Dismount` (a small square ring, pink smoke, dust, sparkles), she sits up a moment and the broom bounces under her |

**The potion's heart** (`witchFx.Heart`) is the potion's mark, seven by six (make_healingpotion.py's `HEART`), drawn
as squares in a BillboardGui over a healed head: wine outline, rose body, a white glint. It pops in 35% past its size,
settles, rises 2.2 studs and shrinks away in 0.95 s; at most 16 at once, none past 160 studs. A heart says "health"
from any side and is the class's mark (Models.md 49: what heals carries a heart). Not seen offline: ror draws no GUI
in the world.

What to keep:

- **A ribbon on a thing that tumbles rides a carrier that does not** (README: it swept a fan as wide as the bottle).
- **The cauldron's ring is glowing squares on the floor, never a line**, and its beat (one square ring a second) is
  the boil's: a teammate sees where to stand, a monster sees why it was thrown.
- **A falling thing casts its shadow**; that is not a warning, which a player ability draws only where its player
  cannot tell where it lands (CLAUDE.md).
- **The midnight grade is an effect of our own in Lighting**, as the Lich's storm is.

Seen in ror (`Assets/effects/witch/preview/`, contact sheets beside the films), on stand-in bodies, with the models'
local file. Not seen: in Studio, under the place's bloom, the heart, a real avatar seated, first person, any sound.
The models are uploaded and both they and the snippet are in the Lobby place (saved); the Game place has neither yet.

### The broom she always rides (2026-12-05, the user's: "the witch should always fly on its broom and the ultimate raises it")

The broom on her back fought the guns carried there, so every Witch rides it all the time. It is drawn only: her
body walks, jumps and is hit as any other, the broom and the seat are a pose over it (`rideFx`, its `Tune`; the
pose, Animations.md 39). Asked for as "the most satisfying and juicier it can be". Six templates joined the kit
(`Hover`, `Hop`, `Buck`, `Sputter`, `Clatter`, `Wake`), all in its colours plus the brush's straw (pale gold to
dry brown).

| Moment | What it draws |
| --- | --- |
| Riding | the broom welded under her in the hover's frame: lifted, bobbing, banked into turns and pitched into climbs on springs that overshoot once; its own shadow on the floor (its parts cast one, the kit's other models do not); `Hover` off its brush (gold sparkles and rose motes, more the faster she goes); her steps silent and dustless |
| A jump, a landing | `Hop` (a small blink, a puff of pink smoke, sparkles, dust) thrown down off the brush as its nose throws up; landing, `Hop` on the floor and the broom bounced down on its lift spring by how hard she came down |
| Her first body | `Poof` (at 0.35) beside her, the broom appearing in it and swooping under her on an arc, twirling once; she sits as it arrives, it bounces, a small heart over her head |
| Her body going down | her body bursts into its bricks as any does; `Buck` at her seat (a white-hot heart, a pale frame, straws torn out of the brush and tumbling, sparkles, pink smoke) and a rose flash; the broom flung up and on, flipping end over end and rolling, `Sputter` spat out of its brush in spurts nine times a second for 1.1 s (sparks thick while they fly, a straw now and then, grey smoke) |
| It lands | `Clatter` where its lower end hits (a small blink, straws and sparkles thrown up, dust; the second smaller), its glass heart knocked swinging; twice at most, then laid on its side over 0.24 s with a little hop, skidding on with `DustFlat` off its brush, its heart flopped over its cord; lying, a mote now and then off the heart |
| Her next body shows | `Wake` at the heart (a rose bloom, a white-hot blink, a frame, sparkles and pixels lifting) and a flash; it rises, rights itself and flies to her on an arc, twirling once, sparkles streaming off its brush, she sits 0.18 s before it arrives, it bounces under her, the small heart over her head |
| Class changed away | `Poof` where it is, and it is gone |

No square ring on its small moments (a hop, a clatter): a small hit's square ring read as a weapon's (the Whip,
2026-12-03). Seen in ror on a stand-in (`preview/hover`, `hover_close`, `down`, `down_slow`, `wake_slow`, `ride*`),
the bricks through the real `reviveFx`. Not seen: a real avatar on it, first person (the broom under the camera when
looking down), in Studio, any sound. The six templates are in the Lobby place (put in through `tools/studio_mcp.py`,
not saved by me); the Game place still lacks the whole kit.

## 71. Kill All The Monsters: the AFK world's floating beds, held up by a force (built 2026-12-06, filmed in ror, run in an AFK playtest)

`src/Lobby/Client/Controllers/AfkController/Levitation.luau`, built in code (no templates), on the house look's
sprites (section 30's `soft`, `frame`, `block`). Each bed bobs 0.6 studs over 4.6 to 6.4 s with a 1.1 degree sway, on
the server's clock so every player sees it at one height; under it a field of light (soft light and a square edge,
flat, the bed's size), a shaft of soft light below and pixels pushed down out of it. At the bottom of each bob the
field catches it: the field flashes (its emitters' `Brightness`, which lights the particles already out), and a
square wave and a puff of pixels drop away (`fxBudget.Emit`). Films: `Assets/models/Lobby/AfkWorld/preview/`.

- **A flat sprite moving off true vertical turns toward its slant** (ror's particles.rs, which follows Studio): within
  2.5e-7 rad of straight up or down its turn comes from its emitter's axes, past that from the motion. A field that
  swayed with its bed drew every square as a diamond turned a different way each moment. The field rides the bed's
  rise and fall but never its sway, and its flat layers come off an Attachment turned to face down (off a Part's face
  they were turned anyhow).
- **A field is particles, not a SurfaceGui**: an image on a part's underside barely drew in ror and cannot be flashed
  as a light; a flat soft particle can, through `Brightness`.
- **Size a field below the gap between neighbours** (0.7 of a bed): three beds side by side at 0.85 drew one bar.

## 72. Kill All The Monsters: the Lich's floating crown, burning at its points and taking the souls of its kills (built 2026-12-06, filmed in ror, played in a Lobby playtest by probe)

The crown every Lich has over the head (PlanAbilities.md, "The Lich's own look"; the model is Models.md 53), asked for
as "the most satisfying and juicier it can be". Moved by `EquipmentWearController/Crown` (a class mark,
`TClass.Marks`, as the Minotaur's horns and tail are), its templates in the Lich's kit (`Assets/effects/lich`,
`Crown*`), drawn through `lichFx`. Its colour is the crown's own violet (its glow mask's ramp), never the bones' soul
blue.

| Moment | What it draws |
| --- | --- |
| Always | a tongue of violet fire licking off each of its six points, locked (`CrownPoint` `Flames`, violet from the root: born white they read as a white box over every tusk), a mote now and then; round the crystal a breathing halo, glints and a drip of pixels (`CrownCrystal`); under the band wisps and a deep shade left where it floats, more the faster it goes (`CrownWake`); the emissive mask and a violet light in the crystal breathing |
| Its body comes in | the crown grows out of nothing over 0.75 s, turning once, the crystal a beat after; a flash, a ring of violet fire and hanging pixels (`CrownForm`) |
| A kill of its Lich's | the body's soul flies to the crystal on a curve bent up and to a side, quickening in, a hot head with a ribbon and shed pixels (`CrownSoul`, `CrownSoulTrail`); caught, a blink and pixels (`CrownCatch`), the crystal flares, the fire surges, the crown bobs |
| Corpse Lance, the Grasp | the crown hops and twirls (the other way each cast), its fire blazes (`Blaze`), the crystal lifts, grows and spins up, the glow goes to about 2.3 from 0.7; `CrownFlare` at the crystal, a blink at every point |
| The Doom mark lands | the crown nods toward the new body, the crystal flares, a small `CrownFlare` |
| A blow taken | knocked aside and down, its light dimmed a moment |
| Doomsday | it climbs 1.3 studs, spins (3.2 radians a second, eased in) and blazes while the guards stand; the ray kicks it back with the biggest flare; at the end it settles onto its whole turn, facing front |
| Its body down | nothing burns: a hidden crown (the body's bricks are its look) feeds nothing and its souls are let go |

How it moves: it rides the root, and everything it does is in the root's own space: the hat point worked out down the
body's joints (root, waist, neck) and followed on a stiff spring, a trail of at most 0.15 studs and a lean of at most
8 degrees from the body's eased velocity (a spring that overshoots once as it stops), a third of the head's pitch and
roll, tilted back 6 degrees, bobbing at 0.37 Hz (the glide's is 0.5). The crystal's lift and growth are inside
make_crown.py's check_crystal over every flare and bob (0.34 clear at the worst, the check asks 0.3). A size and a glow
are written only when they change.

**Round 2** (the user: "it goes too behind of the player while moving, it looks too goofy instead of something cool.
Also it kinda lags / snaps"). The first build chased the hat point through the world on a loose spring (its lag
eased toward 0.45 studs) and leaned 0.5 radians a stud of that lag (up to 18 degrees), and the root's place comes in
uneven steps, so the lag jumped. Then the head read against the root jumped up to 0.3 studs a frame at a run (the two
from different moments). Measured in a Lobby playtest at a run (33 studs a second): behind the hat point 0.25 studs at
most, the biggest frame-to-frame jump (second difference in the root's space) 0.012 studs, mean 0.0025, against 0.066
and 0.0084 with the head read directly. **A thing floating on a body follows it in the body's space, its motion from
the body's velocity, never by chasing its place through the world; a point on the body is read down its joints.**

Films: `Assets/effects/lich/preview_crown.sh` (the stand-in of `make_crown_worn.luau`, the uploaded meshes, the real
Joints, Crown, Glide and aura; every cue played in turn) into `preview/crown/match`, `close`, `front`. Played in a
Lobby playtest through the real network: casts hop it (1.56 to 1.84 studs over the head's centre), twirl it 30 to 37
degrees and flare it to 2.3; Doomsday held it 1.35 studs higher, spinning about 185 degrees a second, flared to 4 at
the ray, and set it back facing front. Not seen: a soul from a real kill in a playtest (filmed only), a phone, many
Liches at once, and any sound (no cue is named yet).

## 73. Kill All The Monsters: the Harpoon Gun, a harpoon that skewers a line of bodies, drags them and slams them (built 2026-12-06, filmed in ror, fired in a Lobby playtest by probe)

The tier 4 Epic, the Arsenal Bundle's (PlanWeapons.md, Models.md 55). Asked for "the most satisfying and juicier it can
be". `Client/Utils/harpoonFx` on the kit `HarpoonFx` (`Assets/effects/harpoon`, its README), driven by
`HarpoonController`; its colours are its own (section 46): the blades' white-hot steel, the sea teal of its housing as the
spray of the air that drives it, a deep sea teal for the shade, and the red of its line. The mechanic and the look were
built together on `HarpoonCore`'s beats, so the server's hits and what is drawn land together.

| Moment | What it draws |
|---|---|
| The shot | the air letting go at the muzzle (`Launch`: a white heart, short long bars, a fat ring round the muzzle, sea spray in a narrow cone, a mist that hangs, steel sparks); the gun kicks as a rifle (WeaponController: a spell carried in a gun hold kicks as a gun does); the gun's own harpoon is gone and its reel spins as the line pays out (harpoonAction) |
| The flight | a copy of the gun's own harpoon, 1.5 times its size, rolling a little, a white-teal streak (`Streak`) and spray shed off its head that hangs and falls (`Wake`); the red line from the muzzle to its eye (`Line`, a row of 14 Beams: its first rides the muzzle Attachment itself, so it never trails the gun), whipping out in a wave that dies over 0.35 s |
| A body reached | `Thunk` at its chest: a heart, long bars on along the shot, steel sparks and spray out of the far side, rust gore pixels, the deep shade; the shooter's view jolts. The body is thrown onto the shaft over 0.07 s and rides it (`Bodies.Drive`, every client), its chest on the line, leaning back off it with its feet trailing, its face to the gun, wobbling. From its first body the harpoon drags at 120 studs a second (HarpoonCore `DRAG_SPEED`), the line humming taut, dust, chips and scraping sparks under the pile (`Drag`) |
| The stop | the head bites into the wall or the floor (`Sink`) and shivers; the pile is crushed onto it over 0.06 s; then the slam in beats sized to its reach (`Slam`: its first frame's long bars light and deep, then the glow, rays, sparks flung past it, a crown of sea spray that falls back and a body of big slow pixels, then a shell that jumps and hangs, chips and pops, then glints, dust, mist and a wet deep stain); its square ring on the floor at the reach dealt (`Ring`, `RingCrumbs`), dust thrown flat round it, a crater of the floor's own chunks (more for a bigger pile) and its bricks thrown, a teal-white light; the view shakes by how near it is, harder for a bigger pile; the line runs on and goes slack, easing in over 0.12 s. What it kills is thrown out of it (`blasts`); the survivors drop back onto their feet over 0.22 s and are given back to the crowd |
| Home | 0.08 s later the harpoon tears out (`Rip`), the reel taking the slack taut over 0.1 s, and is reeled home tail first at 260 studs a second, accelerating, the reel winding back; it slides into the muzzle, knocks past its seat and rocks (harpoonAction), with a puff and sparks (`Seat`). Only then can the next be fired (HarpoonCore.HomeAfter, the server's and the trigger's) |

- **Nothing is made a shot**: the flying copy (with its eye and streak) is kept per harpoon piece and the line's 14
  Beams and 15 Attachments as a row, both taken again by the next shot; the wake and the dust under the pile are kept
  emitter copies (kitLayers.CopyOf keeps every copy's emitters for good). The drawn tip, the stop and the drawn way are
  worked out once a frame or once a line, not once a body.
- **The shooter's own shot flies ahead of the server's word.** It is drawn as fired, down the line this client works out
  (HarpoonCore.Line on its own cast); the bodies on it come with `Weapons.Harpooned` a round trip later. Its drawn tip never
  goes back: told late of a body it has passed, it stalls until the dealt tip catches it up, which reads as a hitch on the
  impact. Everyone else's is drawn from the server's word alone.
- **What the first renders sent back** (`preview/`, before and after the same day): a thin square ring puffed down the
  shot and one across each body read as panes of glass from over the shoulder (section 60's rule, again): gone. A pale
  glint along the taut line made it the Laser Cannon's beam: the line is unlit red. At a shot every 0.6 s the slam's
  hanging pixels and a crater of its whole reach filled the floor and the air round the holder with confetti and
  rubble: the slam is drawn for 14 studs and grown to its reach (was 10), with about half the pixels, shorter lives, and
  a crater of 3 studs and 0.8 more for each body carried.
- **The user's first round (2026-12-06)**: "it goes a little bit slow" (it flew 150 studs a second and dragged at 46,
  under a walking body's speed cap: now 220 and 120, the carried bodies let past the cap, and it is home in about half a
  second at 25 studs); "on impact the string is curved in a snap and then made straight again" (the slack was switched
  on at the stop and off at the tear: now eased in and taken taut by the reel); "I can shoot again while the other is
  still flying" (one harpoon out at a time, on the trigger and the server: `WeaponController.SpellReady`, HarpoonCore
  `HomeAfter`). A playtest probe held the trigger 4 s: 8 fired, 8 slammed, none while another was out.
- **Not seen yet**: the real first person (the launch is drawn at 0.3 there, and the copy grows out of the copy's small
  harpoon; the line's near end thins to 0.05), a match (the drag through a real crowd of skinned rigs, and the slam with a
  pile of eight). Its sounds shipped the same day (Sounds.md, the Harpoon Gun: `Client/Utils/harpoonSounds` on this
  module's hooks, which keep it silent itself).

Seeing it: `Assets/effects/harpoon/preview.sh` from the repo root (`play`, `side`, `sideslow`, `wall`, `wallslow`, `top`,
`gun`), the game's own model with its meshes and colour map from local files. The templates are in both places' Studios,
saved (`harpoon_effects.luau`, run through `tools/studio_mcp.py run game|lobby ... --save`). In a Lobby playtest a
probe took the gun at a booth (`Range.Try`) and held the trigger: seven harpoons in four seconds, every one slammed,
dummies thunked and counted onto the shaft, no error. The capture was not looked at (the MCP's draws the world black).

## 74. Kill All The Monsters: the Skull Staff, flaming skulls that hunt and a Death's Head that chomps (built 2026-12-06, filmed in ror, cast in a Lobby playtest by probe)

The Lich bundle's tier 4 Mythic (PlanWeapons.md, Models.md 54), asked for as "the most satisfying and juicier it can
be". Kit `SkullFx` (`Assets/effects/skull`, its README) in the Lich's violet over the house look, drawn by
`src/Global/Client/Utils/skullFx.luau` from `SkullStaffController`; the motion is `skullStaffMotion` (Animations.md
42), the rules `SkullStaffCore` (a hunt planned by the server from its bodies, Balance.md section 3).

| Moment | What it draws |
| --- | --- |
| Carried | the staff's own mask glowing violet, heated by each cast (`gunSpin`), its crystal spun up and coasting; `Held` in a box riding the skull: embers rising, violet wisps out of its mouth, and while the Death's Head is due soul fire licking up off it; the spine's five discs lit one more a cast, pulsing when the next cast is the Death's Head, flaring and going out as it goes |
| A cast | the staff rears and lunges, its jaw snapping open (0.14 s); `Mouth` at the fangs (a white-violet heart, a fat square ring thrown ahead, fire sprayed out with its deep third, embers, a dark puff); three skulls grow out of the jaws from a third of their size over their fan, spread 34 degrees either way and rising |
| A skull | the staff's own horned skull as a model of its own (Models.md 58, since 2026-12-06; 19 block Parts before): 0.9 studs across and 1.4 from chin to crown, its horns swept back, a seam burning over its crown and down its back and a vent of fire under the back of its head (it is seen from behind by its caster), its mask held lit, a jaw that opens 45 degrees over the last 45% of each hop and snaps on the bite; its fire born through the whole braincase (the `Flame` emitters on its unseen core, a box's volume) and left behind it cooling to night, a deep third, embers, its glow, a `Streak` ribbon behind its curve, a small light; it wobbles about its way |
| The hunt | each skull steered on a cubic curve from where it is (and how fast it goes) onto the body it is after as drawn this frame, landing on the bite's beat from the server's plan; a skull with no word yet drifts on and waits, one with no body to hunt flies at the aim and burns out there |
| A bite | `Bite` along its way at the chest: a heart, two short bars as the jaws close, violet paint pixels flung on through with their deep third, bone flecks, a small square ring, embers; a small light (9 studs); the skull jerked by it and turned on its next body; what the bite kills is thrown on along the skull's way (`blasts`, its middle 1.5 studs behind the body) |
| The end of a hunt | it rises a moment and goes up in `BurnOut` (a puff of violet fire, its deep third, embers, a wisp) |
| The Death's Head, growing | the staff raised, its jaw gaping: a giant skull (the same model at 3.8 times, 5.3 studs from chin to crown, `HeadFlame` through its braincase) grows in the jaws from 12% to 55% over 0.55 s, trembling as it fills; `Gather` (a sphere of motes, streaks and souls drawn into it); its light swelling; the holder's own lens held 6 degrees wider (`fovPunch.Hold`) |
| Let go | `HeadRelease` along its way (a heart, a fat ring, long bars light and dark, fire thrown out, a dark puff); the lens shut with a jolt and a buzz for its holder; it swoops down from the raised jaws onto its line over 0.45 s growing to full size |
| Flying | down its line at 16 studs a second, bobbing, chomping every 0.38 s, its jaws snapped on each body it closes on (`Chomp` at the chest: a heart, bars, paint pixels and their deep third, bone flecks, souls; a 14 stud light; a shake by distance); what dies in its jaws is drawn into them and gone (`swallows`, `Gulp`: a flash and souls let out) |
| Bursting | where it stops: `HeadBurst` in beats (a heart, a bloom, long bars light and dark, the explosion's glow in violet, a shell that hangs, a body of big violet paint cooling to night, sparks flung on, souls rising, glints, bone, smoke) over the Lich's blow on the floor (`lichFx.Blow`: its square ring, a crater with cracks of glowing squares, 14 bricks, 10 bones); its skull and its jaw flung apart and tumbling down; its eight skulls let out all round, rising, then hunting; a shake by distance |

What the films sent back (`Assets/effects/skull/preview.sh`, read frame by frame):

- **A skull whose plan is in when its fan ends never began its first hop** and stood on its body in one frame (a white
  streak from the staff to the crowd): the fan and the hunt are two states (`IsHunting`), the hop begun as one ends.
- **The Lich's blow light reaches 34 to 40 studs.** Used for every bite it washed its holder and the whole crowd violet
  for a second after a hunt. A bite and a chomp have a small light of their own (9 and 14 studs, 0.22 s).
- **Seen from behind, where its caster's camera sits, a block skull is a pale box.** The Death's Head's back was a
  plain slab with fire coming off one point over it. Its fire is born through the whole braincase now (emitters on the
  part, not an attachment), and a darker nape, a ridge and temples make the back a head.
- **A kill thrown from the middle of a blast has no way to go**: the bite's throw sat exactly on the body, and its
  kills flew back at the player. The throw's middle is behind the body along the skull's way.
- **A head let out of a raised staff is 4 studs over its chest-high line**: dropped onto it in 0.15 s, it fell past the
  holder's hand. It swoops down over 0.45 s as it goes.
- **Skulls born full size at the fangs stood on the staff's own skull.** They grow out of the jaws.
- **First person** (Viewmodel.md 22): the skull out at the right a third of the way to the edge, at the crosshair's
  height; nearer the middle it stood over the crowd.

**Played** in the Lobby's range by probe (2026-12-06): the Tool handed over (`Range.Try`), the trigger held for 9 s,
up to 285 skull parts drawn at once, the dummies bitten for 112, a Death's Head out, no error in the output; one
picture through Studio's capture. **Not seen**: a match (the swallow lives in EnemiesController, which the range does
not run: its dummies ragdoll), the Game place, its cost in ree (3 parts a skull since the model of 2026-12-06, 19
before, moved in one `BulkMoveTo` a frame; up to 60 skulls). Its sounds (2026-12-06) are `Client/Utils/skullSounds` on `skullFx`'s hooks (`OnCast`, `OnBite`, ... `OnBurst`):
Sounds.md section 8, the Skull Staff.

## 75. Kill All The Monsters: the Flare Gun, a flare that sticks and a fire that travels (built 2026-12-06, filmed in ror, fired in a Lobby playtest, its fire run in a Game playtest by probe)

`Client/Utils/flareFx` on the kit `FlareGunFx` (`Assets/effects/flare`, its generator's docstring lists every template),
asked for as "the most satisfying and juicier it can be". Signal red for the flare (a pink-white heart, red, crimson,
their deep and dark), a fire's gold to ember for what burns, a pink smoke: apart from the Fireball's orange ball and the
burn tint's orange. Picked from the data, as every gun's look is: a shot that flies with no blast, bolt, lob or spell,
whose marks burn (`flareFx.IsFlare`). Silent until its sound round.

- **The muzzle**: a red-white heart and long bars bright and deep red on the first frame, a thin square ring thrown ahead,
  thick sparks flung forward with deep red pixels on their flight, a roll of pink smoke out of the bell and a darker one a
  beat behind, a red light. Its first sizes (a bloom of 3.4, bars 1.7 at 40 to 70 studs a second) filled half a close
  frame: 2.5 and 1.0. Its deep pixels first flew slow and big and hung beside the muzzle as dark squares: now on the
  sparks' flight, gone with them.
- **The flight**: a copy of the gun's own shell, 1.6 times its size, its star lit (the shine mask's EmissiveStrength 6),
  turning slowly about its line, a red streak across it (a Trail facing the camera, 0.11 s), sputtered sparks, embers
  that cool and fall, a thick trail of pink smoke left hanging, and a red light on it that lights the floor it passes.
- **The stick**: star first into the body, a white-red flash, a frame, sparks sprayed back, deep pixels, flame pixels and
  smoke, its tail shivering a moment; it rides the body's ground frame (boltFx's way). It burns for the burn's seconds:
  sparks, flames and smoke out of the wound, a flickering red light, dying down over its last 0.7 s, then a last pop
  and a puff (`Out`). A body killed drops it, tumbling, and it burns on where it lies.
- **The gun's own beats**: as the barrel drops (flareAction), the spent case (a copy of the shell, its star dark) is thrown
  out of the open chamber up, back and to the shooter's right, spinning, onto the floor, gone after 1.1 s, with smoke
  rolling out of the chamber and a wisp left over the gun; the next shell's seat glints. On the gun as it is drawn, so
  first person's copy throws its own, at its size.
- **What burns** (any Burn: `DebuffsController` hands every body told it burns to `flareFx.Burning`): flames and embers
  thrown out round the chest and carried up so they cover the body (from one point they were a few pixels on a body five
  studs tall), a dark third, dark smoke; the 16 nearest the camera carry them (by the graphics scale), the 4 nearest a
  light, their rates falling as the fire runs out.
- **The fire travelling** (`Enemies.DebuffBurst` with the Burn's number, from DebuffsService's catch and pass): a ball of
  flame leaping along an arc from the body it went from onto each that caught it (55 studs a second, at most 0.35 s), a
  streak behind it, bursting up on the body it lands on (`Ignite`; a crowd catching at once takes the smaller `CATCH`
  counts), a light flash. At most 24 in the air; past that a body just bursts up.

Seen in ror on the game's own model and meshes (`Assets/effects/flare/preview.sh`: `cycle`, `cycle_side`, `stills`, `play`,
`close`, `side`, `fp`; the burn and its travel played on the data's numbers as the server deals them; `fp` is a stand-in
eye and arm, not the game's viewmodel). In a Lobby playtest at the range with the trigger held: flares, flashes and
cases made, no error. Its fire in a Game playtest by a server probe (one flare's fire passed on from the body it killed,
caught through a knot of nine and leapt to one 12 studs off: four bursts told, every body burnt). The look of the burning
and the leaps in Studio's lighting, and a burning crowd's cost, are not measured. The templates are in the Game, Lobby
and AFK places, saved (`tools/studio_mcp.py run ... --save`).

## 76. Kill All The Monsters: the Gargoyle's statues, dropped as walls, shattering into shards and waking to swoop (built 2026-12-06, filmed in ror, cast in a Lobby playtest by probe)

The Gargoyle class (PlanAbilities.md, Gargoyle): its statue (Models.md 57, clips Animations.md 44) is drawn by every
client through `src/Global/Client/Utils/statueFx.luau` over the kit `gargoyleFx.luau` (templates
`Effects.GargoyleFx`, `Assets/effects/gargoyle`, its README). The colours are the statue's: stone chalk to slate, and
its amber (white-hot, pale gold, amber, burnt orange, umber) for what glows. Each beat is the clip's own
(`GargoyleCore.BEATS`), timed on the receiver's clock from the moment it hears, as the server times its blow.

- **Stone Ward**: a soft shadow closes in on the floor as the statue falls from 46 studs holding its Land clip's first
  frame, dust, grit and amber sparks streaming off it; it is let go 0.1 s before the floor. The landing is the Double
  Axe's slam in amber and stone (`Slam`: long bars light and dark, afterglow, rays, flung sparks, a shell of stone
  pixels with its deep third, chips and rocks of stone, pops, rolling dust, an umber scorch), the amber square ring, the
  floor broken and its bricks thrown, dust squeezed out from under the plinth, a light and a shake. Its glow rests at 1.
- **Stone Heart**: chips of the statue (with a blink and grit) fly into each biter's face, the statue is knocked by
  its Hit clip and a sprung knock on its Body, its glow flicks.
- **Shatter**: amber pixels drawn in to its chest and its glow climbing to 4.5 through the gather; on Fire a burst of
  stone chips, pixels and dust, a light and a shake, and the shards fly: blocks of slate on a hot amber ribbon, arcing
  into each body (a ShardHit: a blink, chips, pixels, sparks, dust) or the floor.
- **A Shatter is a barrage, never one frame** (2026-12-07, the user: with 8 statues "the things that they throw don't
  have particles"). Every shard used to leave and land on one beat: 56-72 ShardHits in one frame, past kitLayers' 24
  copies of a template a frame, so two thirds of the hits drew nothing (an emitter moved and fired twice in a frame
  draws once; ror does not show it). Now the statues fire nearest their Gargoyle first, `GargoyleCore.Shatter.
  STATUE_GAP` (0.06 s) apart, a ripple out from the caster, and each statue's shards leave `SHARD_GAP` (0.03 s, about
  two frames) apart, its nearest body's first, each spitting a small ShardHit at the chest along its way; the server
  deals each as it arrives. The statue's glow stays hot until its last shard is out, the hits are heard at most every
  0.09 s (a rattle, not one noise), and any kit burst that can still bunch goes through gargoyleFx's laters line (18 a
  frame). Filmed as `barrage`, `barrage_side`, `barrage_slow` (eight statues at nine shards).
- **Awakening**: on Crack and Shake its whole body throws dust, grit, chips and glowing pixels off eight bones, a blink
  at each; its glow goes to 3.2, 5 on a roar (a breath of warm air out of its jaws); its eyes trail amber and its wings
  beat grit and dust off as it flies. A swoop's landing is the same `Slam` at its reach, its hand's claws break the
  floor, it roars, and its take-off throws dust. Settling, dust squeezed out on its touch and the glow sinking to stone.
- **Breaking**: on its plinth, a crumble burst (dust, chips, rocks, sparks and embers, smoke) and bricks; in the air,
  the same where the pieces land, thrown clear of its plinth when it is over it; the plinth breaks on its own as the
  remains sink away.

Seen in ror on a local rig and the clips' own maths (`preview_gargoyle.sh`: drop, drop_owner, land_slow, shatter,
shatter_slow, bite, awaken, awaken_close, swoop_slow, crumble, crumble_air_slow), round 1's findings in the folder's
README. In a Lobby playtest by probe: drops, landings, the perched pose holding, Shatter's glow and shards, an
Awakening's wake, four swoops on the range's dummies and the settle, no error. Not seen by the user; no sound yet; the
statue in Studio's lighting not looked at (the MCP's capture draws a black world in a playtest). The templates are in
the Game, Lobby and AFK places, saved.


**The statue's downwash (2026-12-07, filmed in ror, not cast in the engine).** An awake statue's wings blow the
floor's dust out under it as each downstroke ENDS (`GargoyleCore.GUSTS`, read off the clips' own maths; `statueFx`
`stepFlaps`): three of the kit's `DustFlat` puffs thrown flat out from its air place at random angles
(`wingsFx.Downwash`, twice a player's size) and a burst of the kit's `Wings` grit at its body. Its hover's talons are
6.3 studs up, over a crowd's heads: a giant's wings move the floor from there, a player's stop at 5. The leap's and
the swoop's landing keep their own bursts.

**The statue's glow is a light, and its bones are all there before it lands (2026-12-07, measured in a Lobby
playtest, filmed in ror).** The user's report: Shatter lagged, the MicroProfiler full of
`updateInvalidatedFastClusters` > `FastCluster::updateGeometry`. The glow was the stone's own `EmissiveStrength`,
eased every frame through a Shatter's gather and back (about 120 writes a statue over 2-3 s) and after every bite.
Measured with Studio's MicroProfiler read through `require("@rbx/LibMP")` in the MCP's `execute_luau` (the count of
`FastCluster::updateGeometry` a frame; the bench ran on its own thread and printed, as a client call that waits loses
its answer), six statues, each write alone:

| Write on a statue in the world | Rebuilds a write | Cost a write |
| --- | --- | --- |
| `SurfaceAppearance.EmissiveStrength` or `EmissiveTint` | 1 a cluster | 1.40 ms (six statues at once: 2 clusters, 3.19 ms) |
| `MeshPart.Material` (doc 13's known rebuild) | 1 | 1.40 ms |
| `Transparency` crossing 0 | 1 | 1.48 ms |
| a new Bone (the Gather kit: a Bone and its emitters) | 1 | 0.15 ms |
| `SurfaceAppearance.Color`, Transparency above 0, an emitter parented to a bone, `Emit`, a plain Part parented in or out beside it | 0 | free |

Eight statues (the cap) with the glow written every frame: 2 rebuilds and 3.75 ms a frame, worst 4.73. A cluster
holds about three statues (ror's model: skinned meshes outside a Humanoid share one per 128 studs, 72 bones each), so
one statue's write rebuilds its neighbours too. ror, ree and rur do not emulate it, and a Studio window behind another
draws nothing to measure (no `SceneUpdater::UpdatePrepare` in the capture).

- **A skinned mesh's glow that never changes is free; one that changes costs a rebuild every frame it changes.** Its
  emissive (strength and tint), Material and the opaque/transparent boundary are set before it is parented and
  never written again; a heat that rises and falls is drawn round it (a light, particles) or by `SurfaceAppearance.
  Color`, which only darkens or tints.
- The statue's glow keeps its levels (`GLOW_*` and their easing) and draws them as an amber PointLight of its own at
  its chest (`statueFx` `HEAT_LIGHT` 0.55 of Brightness a step over stone, `HEAT_RANGE` 16), in an Attachment in
  Terrain, outside the rig: a Shatter's 4.5 is a little over half its Fire's flash, pooling amber on the floor round
  it through the gather. The stone's own mask stays at its resting 1. Films `preview/shatter_glow_before` and
  `shatter_glow_after`, `shatter_glow_compare.png`, `heat_awaken_crumble.png`.
- Its kits that add a Bone (Gather on its chest, its two Eyes) are made in `statueFx.Drop` before it is parented, with
  Wings and Fall, and kept for its life: the eyes are fed only while it is awake (`IsEyesLit`), never destroyed and
  made again for the next wake.
- **It is not only skinned meshes: a Humanoid's model is one FastCluster too** (measured the same day, a Lobby
  playtest, each write lined up with the rebuilds on the frames after it). A non-skinned MeshPart with a
  SurfaceAppearance: its `EmissiveStrength` or `EmissiveTint` written loose in a folder (or a plain Model) rebuilt
  nothing; welded inside the player's character, every write rebuilt the whole avatar, 1.9 ms with the worn set on
  (12 of 12). In the character, `SurfaceAppearance.Color` and a Weld's `C1` (how worn tails, jaws and fingers move)
  rebuilt nothing. What counts is the model the part is in: a character (its Tools, worn pieces, back gun), the
  first-person viewmodel (it has a Humanoid for the shirt) and the leaderboards' statues pay; effect parts in a
  folder (`flareFx`, `boltFx`) do not.
- **The Humanoid is what makes it a cluster**, nothing else (one container changed at a time, 12 tint writes each):
  a loose part, a part welded to another in a Folder, a plain Model, a Model rigged with a Motor6D, and one with an
  AnimationController and Animator all rebuilt 0 times; a Model holding a Humanoid and one anchored MeshPart (no
  joints, no root) rebuilt 12 of 12, and so did every case with a Humanoid: with a root and a Weld or a Motor6D,
  nested in another Model, the mesh one Folder down. The whole Humanoid model is the cluster, so a write costs what
  is in it: 0.43 ms for that lone mesh, 0.46 for a bare avatar, 1.9 with a full worn set.
- **Switching the Humanoid off does not take it out** (each write's rebuild read frame by frame): Ballarc's setup,
  `EvaluateStateMachine = false` with a ControllerManager and its Ground and Air controllers, rebuilt on 12 of 12, and
  so did the player's own character with its state machine off; the same rig moved by the controllers with no
  Humanoid rebuilt 0. Without a Humanoid, Roblox draws no classic Shirt, Pants or face on the R6 body (the player's
  own avatar built twice in Studio, its Humanoid taken out of one: blank grey limbs).
- **A part welded to the character but parented outside it is not in its cluster**: a Weld or WeldConstraint to the
  Torso with the part in a Workspace Folder rebuilt 0 of 12 and stayed on its spot. A worn or held piece whose glow
  must move can live there; what then stops applying to it is everything that finds it through the character (the
  engine's first-person hiding, `LocalTransparencyModifier` passes, a character's removal, searches of its
  descendants).
- **Found that way: an avatar rebuilt every frame by the Rex Legs.** Ready, the Stomp trick holds their crystals at
  1.5 breathing 0.35 on a sine (`Tricks/Stomp` `READY_HOLD`, `READY_PULSE`, written by `Local.StepGlows`): all eight
  pieces' emissive changed on 29 of 30 frames, and the avatar's cluster was rebuilt on 60 of 60 (1.3-1.9 ms a frame
  for each such player, on every client that draws them). Taken off, 4 to 6 rebuilds in 60 frames were left (the
  worn Wings' pulse is the likely rest).
- **Fixed the same day by drawing the worn pieces and class marks outside the character**, glows untouched
  (`GlobalClient/Utils/wornLooks`): with the full set on and the Rex Legs still breathing (174 glow changes in 30
  frames), the avatar was rebuilt 0 times in 60 frames, the tail where it was, and first person hid all 42 of the
  pieces' parts with the head (Lobby playtest). The scene cameras (`clearView`), the execution, the revive crumble
  and rebuild and the heli squad hide them with the body; `copyCharacter` copies them in.
- **Then the held weapons, the same way** (2026-12-07, Lobby playtest, the Laser Cannon held, its crystal breathing):
  each glow write rebuilt the avatar (9 of 10 writes in 60 frames, 0.23 ms each on a bare avatar, more with the worn
  set); with the Tool's model drawn outside the character, welded to its Handle as built (`wornLooks.Hold`, in
  `Workspace.HeldLooks`), 0 in 60 frames, and the Eye Book's 450 glow changes in 90 frames rebuilt nothing either.
  The Tool and its Handle stay in the hand (the grip is the engine's); `EquipmentWearController` draws the model out
  as a Tool comes into a body in the world and puts it back as the Tool leaves or the body leaves the world. What
  looked into the Tool asks `wornLooks` now: `ModelOf` (gunSpin, the Guitar's frame, the HUD), `ToolDescendants`
  (every weapon controller's held parts and surfaces, `gunGrips`, first person's hiding) and `CloneTool` (first
  person's copy, the execution's gun, the debug pistol). **Never put the model back in the Tool to clone it**: the
  PlayerModule shows anything added to a held Tool a frame later (`LocalTransparencyModifier = 0`), and first person's
  hidden gun came back into view; `CloneTool` clones the model apart and points the copy's Welds at its own parts. A
  body scaled with its tools (Frenzy, `bodyScale`) puts them back in for the `ScaleTo` and each part's fade back after
  the PlayerModule's reset (`wornLooks.WithToolsIn`, checked: the fade stayed 1, the gun grew 1.5x with the body).
- **First person's copy**: its Humanoid (for the shirt) now holds only the arms, in a Model `Arms` inside the
  viewmodel, the gun's parts beside it. The same breath (13 writes in 60 frames) rebuilt it 14 times with the gun in
  the Humanoid's model, and not once apart.
- **The back gun** (lobby) is drawn in the worn pieces' folder with its weld to the torso beside it (not in the
  torso: a body's copy clones the folder and moves the weld onto its own torso, where a weld left in the torso would
  have held the real gun). The Eye Book's breathing on the back and every gun's swing-on (`ScaleTo` each frame of its
  0.3 s) had been rebuilding the avatar.
- **A ViewportFrame rebuilds on every glow write, inside a Humanoid's model or not**: an avatar copy with a glowing
  piece in a WorldModel, 12 of 12 at 0.38 ms each with the piece in the model and 12 of 12 at 0.15 ms with it beside
  the model. The stage avatars (classes and equipment pages, `classAvatar`: the Gargoyle's wings pulse there) and the
  shop's bundle shows pay that while their screen is up; drawing the stage's worn folder beside the copy would only
  cut it to the smaller figure.
- **A size write is a rebuild too** (an avatar copy anchored in the Workspace, 12 writes each): `Size` on its Torso
  or on a worn piece inside it, 2.05 ms each with the worn set copied in (copyCharacter's "Equipment"); the copy
  alone, 0.28 ms; the worn piece moved beside it, 0. The Decoy's doll is resized on every squeak, inflate and swell,
  but strips the worn pieces first (`equipmentPieces.Strip`), so it pays the bare avatar's ~0.3 ms on those frames
  (the Humanoid is kept for the clothes). The execution's puppet, the heli squad and the HUD's copies are written
  once, not per frame.
- **The sweep for the rest** (every `EmissiveStrength` / `EmissiveTint`, `Material`, `Transparency`, `Size` and
  `Bone` write on the client, read for what it is written on): the enemies and bosses (one skinned mesh each) take
  only event writes (an arrival's fade, which crosses 0 once at its end; the Spider's sacs hidden until their line
  lands; tints and flashes are Highlights); bolts, flares, skulls, the shield bubble, the Bone Shield and the Bite's
  heads are loose parts in folders of their own; the leaderboards' crowns are in a folder of their own beside their
  statue; the statues' kits are built before parenting (above); `lookPaint` writes a glow only on a repaint.
- **Then a fight, measured** (Game place playtest, 2026-12-07: the T-Rex up and its moves forced in turn, 100 then 60
  monsters spawned round a god-mode Gargoyle with the wave's own, the Gargoyle's abilities cast; a control write
  inside a Humanoid's model read 13 rebuilds for 12 writes first. The test's own kill loop killed almost nothing: an
  uncached jecs query is spent after its first loop, so a script that kills from one must build it again each time). No glow,
  colour or tint write rebuilt anything: every rebuild came with bodies coming or going. 100 bodies arriving rebuilt
  on 20 frames of one window, each body's arrival fade crossing 0 at its end (known and accepted,
  `performance/06`) and its adding; 75 bodies removed (corpses gone, bursts) came with 22 of the 69 rebuild frames
  in 1,848 frames, the rest scattered through the boss's moves; with the crowd standing and nothing dying, 0 in
  windows of 132 frames. A body's coming or going is a hierarchy change, the rig's own cost (`performance/08`):
  bodies are destroyed, never pooled, by design. The milliseconds the profiler read there (3-5 ms a rebuild) are not
  the game's: with the profiler capturing, the place ran at 18-20 fps against 150-240 without.
- **What a crowd's rig costs, one write at a time** (2026-12-07, Game place, 60 Walker rigs walking 40 studs ahead of
  the camera, 12 of each action 10 frames apart): destroying one, 13 rebuilds (~4.6 ms each: the shared cluster of
  the crowd); parenting a new clone, 43 (3-4 a spawn); its Root parked far away with its clips stopped, 1 (the
  window's own stray, a quiet crowd read 1 too), and taken back and played, 0; a Highlight's FillTransparency or
  Enabled, 0; its AnimationController taken out or a new one with an Animator put in, 0; **the mesh's Transparency,
  12 to 15 for 12 writes, 0 -> 1, 1 -> 0.5 and 0.5 -> 0 alike** (~3-4 ms each: so an arrival's fade rebuilds the
  crowd every frame it runs, far past `performance/06`'s 15-19 us). An Animator whose tracks were all stopped with
  fade 0 left a bone set by hand alone. So rigs are now parked and reused as Ballarc's are (CLAUDE.md, enemies), and
  the arrival's fade is to be replaced (Plan.md).
- **Rigs reused, checked in a Game-place playtest the same day**: 60 bodies killed (a third burst), their corpses left
  to sink, then 60 spawned: not one new rig was made (every one came off the parked rigs), none destroyed but those
  the full Highlight budget took (about 230 rigs out), no error, and the bodies drawn whole and upright (a
  screenshot). Windows of 132 frames with bodies dying and none arriving read 0 rebuilds.
- **Measuring in the Game place needs the profiler's memory raised and kept small**: at its default it kept 2 of 240
  frames of a fight (every window read 0 with the window in front); at 1,500 MB it hoarded frames until the place ran
  at 7 fps; 300 MB, switched off between windows, kept every frame (`performance/scripts/fastcluster-probe.luau`).
  Reading the capture stalls Studio, server included, so a server script driving a test counts frames
  (`Heartbeat`), never seconds.

## 77. The leaderboards' champions' auras (2026-12-06; round 2 2026-12-08, filmed in ror, played in the Lobby)

Asked for: "an aura, like the one of the lich, but made for each leaderboard in a style that it's of them". Built as
the Lich's is (`Assets/effects/leaderboards/make_leaderboard_effects_rbxmx.py` on `../lich`'s helpers, the kit
`LeaderboardFx`, worn by `Client/Utils/championAura` in boxes welded to the body, fed while a player is near a statue
and on every crowned player). **Round 2** (the user, 2026-12-08: "the kills leaderboard aura is the same as the lich
but in different colors and the player can already change the colors of the auras... the most satisfying and juicier
it can be"): round 1's MOST KILLS and #1 ON BOTH were the Lich's soul fire, smoke and wisps in other colours. **Any
aura can be repainted, so two auras that differ only in colour are the same aura**: each now has its own shapes, its
own way of moving and its own beat (`championAura.BEATS`), and a light on its chest pulsing with that beat
(`LIGHTS`). The Lich's alone rises as fire.

- **MOST KILLS, bloodlust: a heart that beats** (a thump and a lighter one 0.2 s after, every 1.15 s). Each thump:
  spikes of red light stabbed out of the body all round (`Lash`, born on a Sphere's shell and leaving along its
  radius: a star burst from any side), a crown of thorns stabbing up out of a ring round the feet (`Spikes`, a Disc's
  rim), a shock across the floor, the heart's flash behind the body and a thin square ring off its outline (`KillsCore`,
  a point at the chest), pixels flung and hanging, the haze swelling. Between beats things fall and snap, never rise:
  rage crackling round it as static (`crackle`: lines 2-3 frames long, any way), blood dripping off it and its fists,
  a dark pool of splats under it. The fist punched up throws blood and crackle with its heart, bars and ring.
- **HIGHEST WAVE, the tide: waves come in sets** (three swells 0.32 s apart every 2.6 s). Each swell is a square ring
  over a faint sheet of sea rising level round the body as it opens (`WaveRings`, VelocityPerpendicular); the first
  and last throw a crown of water up out of a ring round the feet that rains back (`Crown` streaks, `CrownDrops` on
  the same launch, gone and falling) and a ripple out across the floor. Between sets: hollow squares wobbling up as
  bubbles, spray flung up off it on arcs, a deep undertow turning behind it, foam on a pool of sea.
- **#1 ON BOTH, ascension: light drawn in, then let go** (every 3.2 s). Lines of light are pulled in to the body
  from a shell round it (`Gather`, a Sphere's surface, Inward, faint as they set off and bright as they arrive), faster
  and faster as the beat nears (its rate grows from a quarter to twice its own through the period, and the light with
  it); stars (squares on their corner, twinkling where they hang), a halo turning over the head (`BothHalo`, riding the
  Head), a magic circle under the feet, runes lifting off the shell (born on it, clear of the body: born in a box they
  sat on the shirt as letters). On the beat everything goes up: a column of streaks off a ring round the feet, a flash
  behind the body with rays and stars thrown out of its middle (`BothCore`), the halo flaring, a circle flung open
  across the floor. No fire anywhere.
- **A beat's centre-piece is thrown from a point** (`KillsCore`, `BothCore`, a 0.2 stud box at the chest): a flash or
  ring born anywhere in the torso's 4-stud box stood off to one side of the body.
- An emitter's shape is the generator's `shaped` (Sphere's shell, Disc's rim with ShapePartial keeping the outer part
  of the radius), which ror draws as Studio does. A Cylinder's axis is the box's X or Z, never its Y, whatever the
  EmissionDirection, so a ring round a standing body is a Disc on a flat box, never a Cylinder.
- An aura is about 150 particles a second with its beat's bursts; the round 1 rates at half that read thin.
- **The statues' flares** (Pose.Cue): Kills' punched fist, Wave's point, #1 ON BOTH round its root; each crown flares
  with its aura, hopping, turning a half turn more, its stones blazing (`make_champion.WAYS`' gem ramps,
  `LeaderboardController/Crown`).
- Films: `Assets/effects/leaderboards/preview_aura.sh` (`own`: all four, the Lich's too; `same`: all four painted Red
  and Gold, which must still read as four auras; `painted`; `statue`: R15 stand-ins flaring; `kills`, `wave`, `both`,
  `lich` alone up close) and `Assets/ui/leaderboards/preview_statues.sh` (the room, from a lobby dump).
- In the Lobby place on 2026-12-08 (version 1783); the Game and AFK places still have round 1's kit until
  `tools/studio_mcp.py run game|afk Assets/effects/leaderboards/leaderboard_effects.luau --save` (a template the place
  lacks is simply not drawn).

## 78. The Gargoyle's flight: dust blown out under every beat, grit off the wings, an amber pulse (2026-12-07, filmed in ror, played in a Lobby playtest by probe)

The body and wings are Animations.md 46; what is drawn round them is `Client/Utils/wingsFx` (called by
`Passives/StoneHeart`'s client on each of the body's cues, `BodyPoseController.GlideCued`) and the wings' own module,
on the Gargoyle's kit (`Assets/effects/gargoyle`).

- **Every downstroke blows the floor's dust out** in a ring of the kit's `DustFlat` (4 puffs, thrown flat at random
  angles, never a fixed set of directions), thinner and smaller the higher the body is (none 5 studs over the floor),
  and shakes a little grit off the wings (the kit's `Wings`). A hop is a bigger ring, a push off throws most of it
  back along its way, a stop throws it on ahead, a landing adds the kit's `Settle` (its weight squeezing dust out).
- **An effect a stroke makes is drawn as the stroke ENDS, never as it is told to begin** (the user's, 2026-12-07:
  "the sounds and effects don't happen when the swing goes down, happens when the swing goes up"). The dust was
  drawn on the Flap cue, told 0.1 s before the top of the stroke for its sound's sake, with the wings drawn 0.05 s
  behind the beat again: a quarter of a second before the air it shows. It is drawn on its own cue now (Gust: the
  drawn arm 0.9 of its way down, read off a stand-in on the arm's own spring, `Wingbeat`; a downwash takes 0.1 to
  0.25 s to reach a floor 1.5 m under it, so the dust starts at the foot of the stroke and spreads while the wings
  rise), and not at all while a cast holds the wings still. A hop's and a push's bigger ring waits for the
  hard stroke's Gust (`wingsFx.Cue` keeps it up to 0.6 s); a landing and a stop are drawn at once. One cue for a
  sound and another for what is seen: a sound leads its moment by its own attack, a picture does not.
- The amber's pulse is on the downstroke too (0.1 of a beat in, as the wings gather speed), and a hard stroke's trail
  streams from where the arm leaves the top to just past the foot.
  The floor is the arena in a match and `Workspace.Lobby` in the lobby and the AFK world.
- **The amber stone in each wrist pulses** with every downstroke (its emissive raised 1.8x and fading), blazes 3x on a
  cast or a flare, and is written only when it moves 0.05.
- **A thin pale streak off each leading claw** (the kit's new `WingTrail`) on a hard stroke, a flare and a cast. Round
  1 was 0.16 s, half opaque and a whole claw wide: on a jump it drew two white sheets; now 0.12 s, 0.72 clear and
  0.45 of the way wide tapering to nothing, from the claw's tip a fifth of the way back.
- The kit's snippet went into the Game place on 2026-12-07 (version 966); the Lobby and AFK places still lack
  `WingTrail` (skipped there until `tools/studio_mcp.py run lobby|afk Assets/effects/gargoyle/gargoyle_effects.luau
  --save`).

## 79. Kill All The Monsters: the Freeze Ray, a charged ray of frost, a chill that builds, a freeze and a shatter (built 2026-12-07, filmed in ror, fired in a Lobby playtest by probe)

`Client/Utils/freezeFx` on the kit `FreezeRayFx` (`Assets/effects/freeze`, its generator's docstring lists every template),
asked for as "the most satisfying and juicier it can be". Ice, the weapon's element (never one of the four firing
colours, VFX.md 46): a blue-white heart, pale ice, ice, azure, and its deep and dark blues; a cold mist that SINKS where
smoke rises. Picked from the data: a hitscan shot whose marks chill (`freezeFx.IsFreeze`). Heard through `freezeSounds`
on its hooks (Sounds.md, the Freeze Ray).

- **The charge** (the user, on the second look: "It seems to have too much firerate to be a ray... each shot takes a
  little to load ... like for 0.6s or more and then BOOM and it's more thicker"; built after the Doomsday ray's charge,
  section 67): every shot charges 0.7 s (`TGun.Charge`). A crystal of ice light grows in front of the emitter (a bright
  core turned on its corner in a paler shell, spinning faster as it fills, shivering by the end), streaks of frost
  spiral into it from a ring round the aim (faster and faster, none launched that could not land by the boom), it glows
  and throws motes, and at a third and two thirds it takes a step: a frost ring across the aim and the crystal jumping.
  Over its last 0.09 s it holds its breath (it draws in and its light dims), then the boom. Let go early, it crumbles
  into frost (`Fizzle`). Everybody else sees it through `Weapons.Charging`, a cosmetic relay, until the shot.
- **The boom**: a blue-white heart and long bars bright and deep blue on the first frame, a fat frost ring and a thin one
  thrown ahead, frost sparks, cold air blasted out of the emitter's sides and back, snow, mist that sinks, a cold light;
  the camera's kick and shake (`RecoilDeg` 4, `Shake` 1.8). The emitter kicks (gunAction's `Barrel`), the lens winds up
  (gunSpin's `Spin`) and the coolant glows hotter (the shine mask).
- **The ray** (the user, on the first look: "It doesn't appear to be a 'ray' like the name of the weapon says, it's more
  like freeze projectiles"; the first take flew a spinning crystal bolt down each shot): the Laser Cannon's and the
  Doomsday ray's ribbons in ice, a white core in a pale ice body (paint) on a deep blue rim in a faint azure band, rows
  of frost pixels racing down it at two speeds. 1.55 studs of body (the first, uncharged ray's was 0.6); it leaves the
  crystal at 0.3 of its width and opens to all of it over 9 studs (two sets of ribbons, the neck and the rest). It
  reaches its end in 0.06 s 1.5 times as wide, settles over 0.14 s and collapses over 0.36 s, the band of light first,
  the core a hairline to the end. Square rings of frost slide down it, snow is left hanging along its line and frost is
  thrown up off the floor under it. Its near end follows the muzzle each frame from Terrain, never parented to the held
  tool. A glow 4.6 studs wide read as a slab of glass with blue rails beside a near camera: 2.3, more see-through.
- **A crack** on each body the ray goes through (fewer) and where it ends: a flash, a square frame, frost streaks, ice
  chips sprayed back and falling, deep blue pixels, snow, a wisp of mist; frost left lying on a wall or the floor.
- **A chilled body** (any Chill: DebuffsController and RangeController hand every body told chilled to
  `freezeFx.Chilled`): its own Highlight tinted deeper the further it is chilled (`DebuffsCore.ChillTint`: the level now
  rides `Enemies.Debuffed` / `Range.Debuffed`, a chill's build in 254ths, 255 frozen through), mist falling off it and snow
  drifting down round it, its rates by its build; the 16 nearest the camera carry them (by the graphics scale).
- **Frozen through** (brittle): a frost ring and its echo out over the floor under it, ice shards up round it, chips,
  glints, mist along the floor; it is cased in ice to the knees (six translucent pieces riding its ground frame, grown in
  over 0.12 s; the 10 nearest), glinting and steaming, near white. A thaw cracks the case off where it stands.
- **The shatter** (a body killed frozen through: EnemiesController and RangeController ask `IsFrozen` and burst it as an
  overkill, its bricks flying): a heart, a bloom and an afterglow, rays, long bars, a fat frost ring and its echo, ice
  chunks flung out on arcs and falling, thick frost streaks, glints, snow, mist out over the floor, a stain of rime left
  on it, and the case flung off in pieces that bounce once and shrink away. Then shards of ice fly from it into each
  body its shatter hits (`Enemies.DebuffBurst` with the Chill's number: `freezeFx.Shards`), each cracking on its body.
  Drawn once, whichever reaches the client first, the kill or the shards.

What the user's two rounds taught, for any weapon named for its shot:

- **The name is the shape and the rhythm.** "Ray" promised a beam: a crystal bolt flying down each shot read as
  "freeze projectiles", and then a ray every 0.25 s read as "too much firerate to be a ray". A ray is an event: a charge
  that is seen to load, a held breath, a boom, a thick beam. Change the look first and the rate with it when the rate
  contradicts the name; rebalance in the band after (Balance.md section 3).
- **A charge is the Doomsday ray's at a gun's size**: something that grows at the muzzle, things that fly into it,
  steps you can count, a gap before the shot. Its crystal is drawn at the muzzle each frame from a getter, so first
  person's copy and a third-person gun both carry it.
- **A thick ray beside its own camera needs a neck and a narrow glow.** The ray's ribbons face the camera: a glow band
  three times the body read as a slab of glass with blue rails along it. The glow is 1.5 times the body, more
  see-through, the rim a fifth wider than the body, and two sets of ribbons give it a neck at the muzzle opening over 9
  studs (a Beam's width runs linearly between its two ends only).
- **Each ribbon collapses on its own beat** (the band of light first, the core a hairline last, the Doomsday ray's
  `GOES`): collapsing together they blinked out.
- **A ray's near end lives in Terrain and follows the muzzle each frame.** Parented to the held tool's Handle it rode
  the gun for free, but it put our attachment in the holder's character every shot.

What its own rounds changed before it was shown: the cold mist first buried the crowd (a muzzle puff 1.6 studs, a chill
1.3, the freeze 2.4, the shatter 3.2, all long-lived): every mist is about half that and more see-through. Square rings
at 2 to 2.4 studs read as panes of glass beside the camera: 1.5 at the muzzle, 1.7 a crack, rings down the ray 1.0. The
case in `Ice` material drew as grey slabs in ror: SmoothPlastic, pale, 0.3 see-through. The shatter's heart washed the
frame white, more so with a crowd shattering at once: a smaller heart and bloom, ice-coloured. A film of one body
frozen showed no case at all: the knot round it stood between it and the camera. A test's other bodies stand beside and
behind its subject, never in front.

Seen in ror on the game's own model and meshes (`Assets/effects/freeze/preview.sh`: `stills`, `close`, `side`, `play`,
`fp`, `frozen`; the server's chill, freeze and shatter played on the data's numbers as DebuffsService deals them; `fp` is a
stand-in eye and arm, not the game's viewmodel). In a Lobby playtest at the range with the trigger held (simulated
input): the crystal shown 0.7 s, then the ray, a shot every 1.03 s over 3.4 s, up to 6 streaks at once; a 0.3 s press let
go drew no ray and left nothing; no error. Others' picture of a charge (`Weapons.Charging`) needs a second player: not
seen. The range's dummies die to one shot (33 health), so the chill, the freeze and the shatter were not seen in a
playtest; nor the look under Studio's lighting, nor a frozen crowd's cost. The templates are in the Lobby place, saved;
the Game and AFK places still need `python3 tools/studio_mcp.py run game|afk Assets/effects/freeze/freeze_effects.luau --save`.

## 80. Kill All The Monsters: the Shark Launcher, a whole shark flung at the crowd, biting its way through and diving into the ground (built 2026-12-07, filmed in ror, fired in a Lobby playtest)

`src/Global/Client/Utils/sharkFx.luau` on `SharkCore`'s beats, its templates `Assets/effects/shark` (README.md there),
its controller `SharkController` (the view's answer, the sounds' hooks, the bodies near a point). The shooter's own shark
is traced and drawn as they fire; everyone else's from `Weapons.Sharked`. Every side traces the same flight over its own
arena (`SharkCore.Run`), so nothing but the shot's head, aim and count crosses the wire. Every GiantEvery-th shot is the
giant, black: `SwimSharkBlack`, the blue one's meshes with its own colour map (a script cannot repaint those MeshParts).

**Three takes, the user's words on each.** The first swam under the floor, only its fin showing, and burst up: "it
loses the shark element for the most part of the gun, it should do an arc to its target ... it goes out of the gun mostly
in a horizontal push, and it looks pretty strange if it goes up or down in a snap". The second flew and landed, thrashed
and burst into water: "it looks strange how when it finishes it just floats there, it would be good that dives in the
ground in the final part ... when it has no more 'power' it does a smoothly arc (without being a snap) to the ground and
goes under and that also does damage and a shockwave". The third, this one, flies out of the launcher tipped up, slows,
bends down and dives nose first into the ground, the dive its bite. Round 4 of the third: "all the sharks actually come
a little below from where the shark in the gun actually is ... when it grows up it just goes inside the player, it would
be good that it grows up as it is moving forward ... if the player shoots far from the enemy and lets the shark build up
the size it does more damage": it leaves exactly where the launcher's shark is drawn and grows as it flies.

### The beats

- **Out of the launcher** (`RELEASE`): the ram's blow and the channel's water at the muzzle (`Launch`), a crescent of
  that water thrown off to its side (`Sheet`), and a copy of the swimming shark (the giant's black) **exactly on the
  launcher's own shark as it is drawn** (`TShot.Lying`: third person `sharkAction.Shark(tool)`, the shown set's body;
  first person `ViewmodelController.GetPiece` of the same name), read every frame until it is gone with the ram: the
  copy's frame is that body's CFrame times the inverse of the copy's body piece, its size that body's over the piece's.
  It eases from there onto its flight over `BLEND` studs, place, turn and size together (CFrame:Lerp). Measured in
  `preview.sh launch` and `firstperson` (`[start]`): 0.07 to 0.12 studs and 0.03 degrees off on its first frame, the
  same size (a first round drew 3.7 studs where the gun's was 5.0: a copy's parts were cloned at the model's own size).
- **It grows as it flies**: drawn at `SharkCore.SizeAt(isGiant, flown)`, its nose on the curve, so its tail only ever
  moves forward (the Core grows it slower than it flies): nothing of it passes through its holder, the giant included
  (`preview.sh behind`). As it grows its build-up shows: its tail beats faster and wider (`BUILD_BEAT`, `BUILD_WAG`),
  its jaw works (`JAW_WORK`), its water streams harder (`Drip`, `Wake` from `BUILD_LOW` of their rate to twice it) and a
  glow of water builds round it (`Aura`), set by tenths of its growth. Nothing streams off it while it is within
  `CAMERA_CLEAR` (plus half its length) of the camera: in first person its water filled the view.
- **The flight**: its nose on `SharkCore.At` (the curve is the nose's line), slowing as `SharkCore.Flown` says, its nose
  never turned faster than `TURN_RATE` (a wall or floor met on its way leaves a last segment of its own way: a 23 degree
  step in one frame in the range's hall before the cap); jaws open, tail beating, a little roll; water dripping off it
  (`Drip`), spray, foam and mist shed behind its tail (`Wake`), a water ribbon dragged off the tail (`Streak`, a Trail).
- **A body on its way** (`SharkCore.Passes`, as the server deals it): its jaws snap shut and open again, a chomp at the
  mouth, a bite through the body's chest (`Slash`), at most `PASSES` drawn a shark; what it kills is thrown off the line.
- **The dive** (`BiteAt`), as big as it has built up (`SharkCore.Growth` of its whole flight): bursts from `BURST_LOW`
  of their size and `COUNT_LOW` of their counts, the crown from `JETS_LOW` fingers, the sheets from `SHEETS_LOW`, the
  light from `LIGHT_LOW`, the kills' lift and the bricks with it, the shake (SharkController's `BUILD_LOW`; past
  `PUNCH_GROWTH` the lens punched too); the ring stays at the dealt reach (`SharkCore.Bite(gun, isGiant, run.Length)`).
  A point-blank shark (`preview.sh near`) is a small splash, a full-grown one (`far`) the biggest. The jaws slammed shut
  over the last `JAW_CLOSE`; the floor breaking open round the hole (a
  ring of its own chunks, `HOLE`); then in beats (`DIVE_STAGES`) the flash and rays, a column of spray, the crown of
  droplets, the shell; a crown of water fingers round the hole (`Jet`, `JETS` of them leaning out), four crescents
  arching off it (`Sheet`), foam ripples running out (`Ripple`), the bite's ring at its reach (`Ring`), the shockwave's
  crater, bricks thrown high, the light, dust thrown flat, the ring ending as pixels. The survivors are tossed
  (`Bodies.Drive`: a hop of `TOSS_HEIGHT` over `TOSS_SECONDS` onto where the server shoves them); what it kills is thrown
  high (`blasts.Add` with a lift of 2.1); the giant's are swallowed into the hole (`swallows`, open `SINK` + `SWALLOW`).
- **Under the ground** (`SINK`): on along the way it dived in at its last speed, the floor eating it from the nose back,
  its tail flicking (`TAIL_FLICK`); each piece wholly under the floor's top is hidden, so nothing is left showing under a
  thin floor once it is through.

### Ideas taken from the water references (`~/Downloads/VFX`: WaterVFX, WaterSpell, WaterWheel)

Read off their films (contact sheets, the films are Roblox captures): crescent sheets of water swept round the blow,
splash crowns with fingers and droplets off their tips, flat swirls and rings on the floor, mist that hangs, a ribbon
trail. Made in the house look: the crown is `Jet` (a thick streak, gone before it turns, and square droplets off its
tip), the swirls are `Ripple` (two square foam rings, the second later), the crescents `Sheet` (a solid Beam bent by
code, foam at its crest, deep at its ends, thinning to nothing), the ribbon `Streak`. Filmed before and after
(`PLAIN=1 preview.sh divestills` and `divestills`: `preview/divestills_before` against `preview/divestills`): with them
the dive reads as water thrown up and falling back round the hole; without, as a blast with blue pixels. The first
sheets (a third of the reach, two studs wide, thinning with the square of time) were lost in the flash: they reach most
of the bite now, three studs wide, thinning evenly over 0.6 s. The first ribbon (0.16 s, the tail's whole height) read
as a white wedge 18 studs long: 0.08 s and half the height.

### What the films and the playtest showed

- **Pitch, frame by frame** (`[pitch]` in `record/events.json`): `far` 3.5, `behind` (the giant) 2.7, `ledge` 4.0
  degrees a frame at most; `near` (a 10 stud shot, the whole flight a tenth of a second from 9 degrees up to 42 down)
  8.6, still a step every frame and never a jump. In the
  Lobby's range, holding the trigger for 5 s (a giant among them): at most 4.4 degrees a frame on any one shark, every
  launch within 2 degrees of level, no error.
- **Under the floor** (`[under]` of `side`, `ledge`, `under`: any piece still shown wholly under the floor it dove into):
  none. Seen from under a deck a stud thick (`preview.sh under`), its nose shows under the deck while its body crosses
  the deck: a piece is hidden only once it is wholly under the top. And the broken floor's chunks (`brokenFloor`) poke
  through a deck that thin, as every kit's do.
- **The ring** (`preview.sh topstill`): the Shock's sides at 7.8 studs, corners on the drawn 11, ripples and sheets out
  to 8.5 to 10.2, the dealt reach 12.5; the light reads farther (12).
- **Cost**: the dive takes about 470 particles at its peak (the giant's), each shark 3 parts, a Trail, 2 rated emitters
  in flight and up to 4 Beams for 0.6 s (a pool of 24 Beams).

### Its clock and its writes

Every beat is on the module's own clock, run at the time scale `Step` is given (the match's, through
`SharkController.GetDeltaTime`), so a slowed or paused match slows its flight with the server's dealing and its bricks;
it was os.clock until 2026-12-07's review, and a dive drawn in slow motion landed before the dealt one. A long frame
past its whole sink still draws its dive. Its parts' Size is written in steps of `PIECE_SIZE_STEP` of the launcher's
shark (a growing shark was a Size write a piece every frame), parented once as a copy is taken; the pieces hidden under
the floor are found from the frames it has just posed, not by reading the parts; the camera is read once a Step and the
place's world (arena or lobby) once.

### For the sound session

`sharkFx.OnPass(shark, at, power)` and `OnDive(shark, at, radius, power)` carry `SharkCore.Power` of the distance flown
there (0.6 point blank to 1.3 full grown); SharkController hands it on as `sharkSounds.Pass(at, isGiant, power)` and
`sharkSounds.Dive(at, isGiant, power)`. The films print each beat: `SHARKBEAT <Pass|Dive> t=<seconds since the film
began, 3 places> power=<3 places>`.

### Not done

- The Game place's templates: only the Lobby's Studio was connected (pasted and saved there). Run
  `python3 tools/studio_mcp.py run game Assets/effects/shark/shark_effects.luau --save` with the Game place open.
- Not played in a match; the range has no Drive, so its dummies are not tossed. The MCP's screen capture of the playtest
  drew the world black: the look was judged in ror. Its sounds are the user's to make (`sharkSounds` is a silent stub).

## 81. Kill All The Monsters: the Boulder, a rock formed out of the floor by an earth-bender's power, thrown through a lane and burst back into its pieces (built 2026-12-07, filmed in ror, thrown in a Lobby playtest by probe)

Tier 3's Mythic, the Gargoyle bundle's (PlanWeapons.md, "The Boulder"): `Client/Utils/boulderFx` on
`BoulderController`, the motion `boulderMotion` (Animations.md 48), the numbers `BoulderCore`. The user: "the most
satisfying and juicier it can be"; round 2 the same day: floating "like an earth bender", "slower and smoother" to
form, "bigger and stronger" to land, and "more effects on creating the boulder, some smoke, some parts snapping in".

**The rock is its model's pieces** (Models.md 67): every rock is a rig of copies of `Boulder`'s or `BoulderSmall`'s
pieces (stones, heart, crystals, debris), taken from a pool by model and given back once its last piece has settled.
Held, each piece rides its holder's Handle on a Weld (`heldRide`, first person's copy too); thrown or loose, they are
anchored and moved by one `BulkMoveTo` a frame. Every throw's look is `BoulderCore.STAGES`: its model, size, the seams
opening (`SPREAD` times the stage's), its crystals grown, its debris hanging, its glow. **Its effects are the Gargoyle's
kit** (`gargoyleFx` and `GargoyleFx`'s templates: Gather, Fall, Settle, Chips, Wake, Burst, ShardHit, Wings, Crumble,
Slam, Ring, Rubble, Debris, the Shard ribbon), its weapon's class's look: no template is new, nothing to paste.

- **Forming, over the wait between throws** (shares of it): the heart swells (0.18 to 0.36) with a blink of its kit's
  Burst and a small light; the stones are torn out of the floor on the rock's side of its holder one after another in
  their join order (0.26 to 0.62, a flight of 0.24 each), each tear throwing the floor's dust and chips and every third
  breaking the floor round it (`gargoyleFx.Crater`), each stone flying up on a low arc, tumbling, and landing past its
  place with a back-out ease, where it snaps in with a blink, amber pixels and grit out of its seam and a puff of dust;
  then the crystals grow out of the heart from their roots and the debris drops in under the break; whole at the
  window's close (0.88) with a flash out of its heart. All the while amber is drawn into the heart (the kit's Gather,
  fed round it), dust, grit and sparks swirl off it (Fall's), and the floor under it is pressed out in dust (Settle)
  every 0.28 s. Whole and waiting, grit trickles off its break. Too far from the camera (90 studs) its stones swell in
  where they sit instead of flying.
- **The stones circling it** (2 to 6 by stage, the boulder's debris meshes, each trailing the kit's Shard ribbon): on
  its holder's own screen they are the timed press's ring, closing from 2.8 to 1.05 half widths through the window and
  lit (their mask at 6) while a press is good; a timed press snaps them in with the rock's pop (it swells 22% and eases
  back over 0.28 s) and the kit's Burst and a light; a press too early cracks it: its glow drops to a third, the kit's
  Wake throws dust and chips off it and its ring falls, and it shakes its head: no (the user's, 2026-12-08: its sound
  "sounds like an actual refuse ... it should shake the boulder"): three swings side to side over 0.5 s, 0.14 of its
  half width across (about 0.08 studs on the 5th rock), turned 9 and rolled 4 degrees with them, fading as the time left
  to the 1.5, so it still swings (4 degrees) as the sound's deny peaks 0.2-0.3 s in. `boulderFx` Tune CRACK_*.
- **Thrown**: chips and pixels off its way (ShardHit), a tumble about the axis across its flight, its size grown from
  first person's to the world's over 0.12 s, its light, a thin ribbon (a share of 0.16 of its half width either side: as
  wide as the rock it read as a beam), its debris strung out behind it, and grit and motes shed every 3.5 studs. At each
  body it goes through, ShardHit's chips on through it and, three times at most, a stone knocked off sideways (through a
  lane of 14 it arrived as its heart alone).
- **The burst**: every piece still on it flung out of its middle, falling at 90, bouncing once, sliding to a stop, lying
  a second and shrinking away; over it the kit's Crumble and Burst at its reach, and on the floor under it the
  Gargoyle's blow (`gargoyleFx.Blow`: its slam in beats, its square ring, the floor broken 0.7 of its reach round it and a
  brick a stud of reach thrown) with a second ring 1.3 times as wide 0.12 s later from the 4th throw on; its kills are
  thrown out of it (`blasts`, a little higher by its stage). The view shakes by its stage and distance.

**Round 3** (the user: "The smoke is big even in the small rock. The rock build animation is only the rocks coming from
down to up, make it more satisfying and juicier ... Where I need to click? I don't think there is any vfx like a smirk
or a little flash on the boulder as an indicator of 'click now' and a vfx of doing it right, also doing click right
should also fire it when it finishes building it up"):

- **The kits are the rock's size**: Gather's and Fall's particles are drawn at the rock's half width over the boulder's
  (1.8 studs, never under 0.3), and fed as many fewer.
- **The stones swirl in** (`vortex`): each leaves the floor on the rock's side, swings round the rock out at 1.6 of its
  half width and rising over its place, tumbling, a thin ribbon (the kit's Shard) behind it, then snaps in from the
  circle with the back-out landing (round 4 calmed all of it, below); every snap pulses the rock (its glow up
  1.6 and its size 3.5% for 0.14 s). The floor breaks under every 6th stone torn (every 3rd kept the floor broken).
- **Click now**, on its holder's screen: as the window opens, a glint (the kit's Slam's long bars and rays at the
  rock) and a light, then the rock beats 3.5 brighter six times a second until it shuts, the ring of stones closing.
- **Done right** (`Perfect`): the Slam's whole first frame with its pops and streaks, the Burst's pixels and a big
  light out of the rock, its ring snapping into it, the lens punched; the stones still on their way rush in over
  `SNAP_SECONDS` (0.15) and it flies as it is whole (WeaponController throws it then), popping as it goes (`Snap`, which
  every other client plays as its timed throw arrives).

**Round 4** (the user: "too much things swirling around and they are too fast, they should be smoother. The 'shine'
scales with the boulder size? ... harder to see it when the boulder is more big, also the swirlings and all the
effects doesn't let me see it clearly"):

- **A stone swings the short way round** to its place and 0.1 to 0.3 of a turn more (it went the long way, up to 1.5
  turns in a third of a second), tumbles 0.6 of a turn, joins one after another over 0.2 to 0.58 of the wait with a
  flight of 0.28 so fewer are up at once, and settles with a small overshoot (1.1). Every other stone trails a ribbon.
- **Less over the rock**: the circling stones 1 to 4 (from 2 to 6) at half the speed; Gather, Fall and the waiting
  trickle at about a third of their rates; the floor broken under every 9th stone torn.
- **The glint was the kit's Slam thrown from the rock's middle at 0.45 of its half width**, so a big rock hid it: it is
  thrown on the camera's side of the rock, past its surface, at 0.9 of its half width, again smaller on every beat of
  the window (four a second), and the rock's light flares white with each beat.

**Round 5** (the user: "When I click correctly the size change comes in a snap instead of being smoothly, the boulder
should shine more and more the more big it is and change its color to a darker color so it's like more burnt. In first
person the arm is too up / middle of the screen and the boulder is too tiny"):

- **The timed size swells in** over 0.32 s on a back-out ease (a few percent past and back), from the press on its
  holder's screen and from its throw's arrival on everybody else's; the old 22% pop in one frame is gone. The throw
  then grows it on to its world size as before, so nothing jumps.
- **Bigger burns brighter and darker**: the mask's glow is a throw's own (`GLOWS`, 1.2 for the first to 6.2 for the
  boulder), the rock's light follows it, and the colour map is tinted darker and warmer by throw (`BURNT`, 1 to 0.58
  on the stones and debris only, the blue going first, so the grey turns to a scorched brown-black under burning seams).
  At 0.45 the boulder's stone was a black blot with no faces.
- The films draw the real SurfaceAppearances now (`local_rock.luau`: colour map and mask by path), so the glow and the
  tint are seen; ror draws both.
- First person: the rock and the hand are placed lower and further right and the rock drawn at 0.85 of its size (0.55
  was "too tiny", the arm at the view's middle; Viewmodel.md 26), and the floor is never broken under stones torn there
  (its slabs filled the view).

**The final pass** (the user: "this is the most optimized and readable it can be? Fix anything you find"):

- **Every piece rides the rock's heart** (`holdRig`, `setOffset`): the heart is on the holder's Handle and every other
  piece is on the heart, its C0 written only when its place in the rock changes. A whole rock waiting over the palm costs
  one Weld write a frame (37 before, every frame, with a breathing offset that was never seen); a forming one writes
  the stones still flying. In flight the heart is anchored and moved, its pieces ride it (placed again only while the
  rock grows to its world size) and only its debris moves on its own: about 12 moves a frame where there were 38. A
  piece knocked off or burst is anchored where its heart and offset put it (`looseFrom`).
- `Held` is steps of their own (`beginRock`, `tear`, `land`, `placePieces`, `stepWindow`, `stepGlow`, `stepForming`,
  `stepOrbit`) reading the frame's numbers off the holder's record, the controller writes one view table a holder in
  place, and loose pieces are dropped by a swap, not `table.remove`.
- Checked in a Lobby playtest after it: eight timed throws, up to 99 pieces drawn at once, none drifting off its rock or
  falling through the floor, no error on either side.

What this weapon taught, beyond its own numbers:

- **A conjured thing floats off the hand on a spring of its own**, never on the palm, with the debris that shows the gap
  (the user's round 2). Slower and more spectacular is paid back in the blow, never in a faster rhythm.
- **A forming that swirls has to be calm to be read**: the short way round, a fraction of a turn more, little tumble,
  joined one after another, a soft landing. The long way round in a third of a second was "too fast".
- **A cue the player must catch is thrown on the camera's side of the thing and sized past it**, and repeats while it
  is live: from the middle of a big rock the glint was hidden by the rock itself.
- **A size change on a reward swells over a third of a second**, never in one frame, on every client.
- **Power is shown by burning**: the glow up and the stone down (darker and warmer) together; darker than about 0.58 of
  the stone's own colour, its faces are lost.

Films (`Assets/effects/boulder/preview.sh`, README beside it): `play`, `timed`, `form` (a whole forming, its window and
a timed press at half speed), `boulder` (the 8th first, through a lane), `hand` and `hold` (the forming up close),
`burst_slow`, `side`, `top`, `fp`.

What the rounds taught:

- **A rig's pieces held on Welds must be unanchored.** The first film drew every held rock at the world's origin: a
  copy is made anchored, and a Weld moves nothing anchored.
- **A big thing's forming hides in its own smoke.** Fed at 14 puffs a second with Gather's glow at 4, the forming rock was
  a pale ball from behind its holder; at 5 and 1.2 the stones flying in read.
- **Stones torn from all round the holder fly up through the body**: they leave on the rock's side, within 70 degrees.
- **Knock off a few, never one a body.** The boulder through a lane of 14 lost every stone on the way.
- **The release's white square is the kit's ShardHit core at the hand**: dropped from the release; the heart lighting a
  moment later is the next rock's.

Checked: linted, the eight films rendered and read; in the Lobby's Studio (Rojo), the Boulder taken at the range and
held (its rock drawn, 15 pieces of the small rock), then by a probe in the running client holding the real
WeaponController's trigger: nine throws on the plain rhythm, four timed presses ("Timed", thrown at once, the casts flagged
timed), one press too early ("Early"), no error on either side. Not judged: how it looks in the engine (the playtest's
captures draw the world black), and every number above is a first guess for the user's look. Silent until its sound
round.

## 82. Kill All The Monsters: the Mandrake's abilities, pods that sprout and spit, a giant mouth out of the floor and a jungle (built 2026-12-08, filmed in ror, cast in an AFK and a Game playtest by probe)

PlanAbilities.md, "Mandrake". Drawn by `src/Global/Client/Utils/podFx.luau` (the pods), `biteFx.luau` (Big Bite) and the
Overgrowth kind, over `bogFx.luau` (the kit: bursts, a blow's ring, the floor broken, lights, thorns and seeds in
flight). The kit is `Assets/effects/bog/make_bog_effects_rbxmx.py` (`ReplicatedStorage.Effects.BogFx`, put into all
three places by `python3 tools/studio_mcp.py run <place> Assets/effects/bog/bog_effects.luau --save`). Its colours are
the pod's: the sap (the one glow, white-hot lime down to a swamp black), the leaves' greens, the head's plum, bark and
dirt; what is a plant or dirt is never light.

- **A seed** flies point first, turning about its length (a drill's flutes), its sap ribbon behind it; it goes in with a
  blink, clods and torn leaves thrown, a small crater and bricks; the bud pushes up out of the broken floor (the Root
  raised, no Size write) and bursts open in leaves and petals as it snaps at the air.
- **A spit**: the stalk turns to its first body on a spring, the clip rears and lunges, and on its `Fire` a gob of sap's
  spray leaves the mouth with a pale thorn on a ribbon per body of the volley (1 to 4 by level, a few hundredths apart),
  each homing on its body and splashing sap and splinters where it goes in, as the server deals it.
- **A bite on a pod**: leaf chips and sap knocked off, the Hurt clip; the pod browns with its health
  (`SurfaceAppearance.Color`, the one free write). **Fed**: the next size bursts up where it stood (its Sprout from 0.42),
  a sap heart, motes, leaves, a square ring. **Withered**: dry leaves and dark sap falling, the bulb sinking, dirt.
- **Big Bite**: the floor cracks (slabs round the reach, dust), a Crook root screws up beside each body hooked and curls
  over its back, the body dragged in on it (Bodies.Drive) with a furrow of slabs behind it; eight Claws stand up round
  the knot as the giant jaws (the level 4 pod 5 times over) burst up round it and SNAP: long bars, a sap heart and spray,
  leaves, a shell of sap pixels, mist, a square shockwave, a crater, bricks, a white-hot light and a hard shake; what the
  snap kills is pulled under the floor (sinks); two chews squirt sap out; the jaws are thrown open and spit the living
  out flying; a swamp pool (a flat green pool, a dark rim, bubbles, mist) lies where they were for the ability's
  Duration.
- **Overgrowth**: a jungle bursts round its Mandrake (a leaf storm and petals, a ring of bursts and slabs torn up, a
  crater, a shockwave, a big light), every pod of theirs mended (motes rising) and swaying faster, sap motes rising off
  each while it lasts.

**Round 2 (2026-12-08, the user's)**: the spit's burst now goes along the thorns' way out of the mouth (its clip's
strike had dived at the floor while the thorns flew up), the thorns leave from inside the mouth (behind the teeth), a
pod turns to a body before it spits; Overgrowth is a giant pod (Models.md 71's `Pod4Overgrown` grown 3.2 times): the
floor cracks and rumbles under it, it erupts in dirt, roots and bricks, roars (`Roar`: a breath of glowing sap mist,
leaves and fiery petals, gold motes), slams its head down (a jungle burst, a sap blow, a square shockwave of 10, a
crater, bricks, a white-hot light, the hardest shake), spits big gold thorns (`ThornGold`, Neon, 2.4 times a pod's) and
lobs glowing globs of sap (`GlobTrail`) that land as a sap blow, a swamp pool, a shockwave and a crater; overgrown pods
burst up as their fiery copies with gold thorns and motes rising off them, and burst back when it ends.

**Round 3 (2026-12-08, the user's: "the vines come out in a snap instead of smoothly")**: a Crook root rose 6.8 studs
in 0.2 s on a cubic ease-out (1.7 studs in its first frame, all but up by 0.07 s) and was put away part sunk at the
snap. Now it grows out over 0.45 s eased in and out (0.38 studs a frame at most), still growing as the drag takes hold,
sinks over 0.3 s from the drag's end and is put away only once under the floor (`biteFx`'s `ROOT_*`). Filmed before and
after at a quarter speed (`preview_bog.sh roots_slow`). Big Bite's card now shows the head looking out of it, jaws wide
and tipped back by half the jaw so they open about the level, a root either side (`cards.py`'s `BITE_CARD`;
`preview_bog.sh cards_close`): nose up and seen from the side, it did not read.

**Round 4 (2026-12-08, the user's: "there is a new model for the ultimate spitter, you should use that one and also use
its head for the bite ... make them more powerful because it's an ultimate, also for the balls you can use the flowers
that have below (Bud Sap) instead of coming out of the mouth ... make them charge the balls and throw them, like the
freeze ray charges the ray")**: the ultimate is the Giant Pod (Models.md 72, `Models.Bog.Giant`, its overgrown
painting: a red-orange head, gold sap, orange petals, lime leaves) and Big Bite's mouth is its head alone
(`Models.Bog.BiteHead`, the plain painting: plum, lime sap). So the giant's effects are drawn in its gold, never the
pods' lime: `RingGold`, `SpitGold` (an overgrown pod's spit too), `GlobHit`, `AmberPool`, `SlamGold`, built by
`golden()` (the kit's own helpers made with the sap's names reading as gold), and the `Overgrown` motes are gold.
- **The buds fill and throw** (`bogFx.Charge` / `Release` / `Fizzle`, the Freeze Ray's charge in sap: VFX.md 79): a hot
  gold core in an amber shell swells from 0.4 to 3.4 studs on top of the open bud over the lob's 1.2 s, spinning faster,
  shivering, taking two steps (a ring of gold pixels thrown off, the ball jumping a third of its size), drawing in for
  its last 0.08 s; streaks of sap whirl into it from 3.5 to 5.5 studs out; its `Charge` template (a halo, crackles,
  drips, motes) and a light grow with it. Full and not thrown yet it throbs. Let go: `Launch` (a blink, long bars, gold
  spray, petals, a mist) and a gold light at the bud, and the ball (3.4 studs, on `GlobTrail`) flies; it lands as
  `GlobHit` (bars light and dark, a gold heart and afterglow, a crown of sap, petals and leaves, a shell of gold pixels),
  an amber pool, two gold shockwaves (7 and 4), a crater, bricks, a gold light and a shake. The buds take turns, and
  every client fills the next on the server's own timing (BogCore.Giant), so the ball is full as the server's word
  comes; a ball with no word runs out of its bud (`Fizzle`).
- **The erupt** roars (the `Roar` breath and gold motes out of the mouth, a gold light) and slams its head on the floor
  ahead (`SlamGold`: long bars light and dark, a gold heart, a storm of lime leaves and orange petals, sap, a shell of
  gold pixels, warm dust; the jungle round it, two gold shockwaves of 12 and 7, a crater of 7, 20 bricks, the hardest
  shake). Its spit leaves the mouth (`SpitGold` and a short gold light).
- **The cards**: Big Bite's is the head alone looking straight out with its jaws thrown wide, pincers spread, hood up and
  tongue out, framed on a thin box across its front so it fills the card (96% of its width; on the head's whole box
  the neck and hood behind it left it three quarters: the user's, "the head should be bigger, like occupying almost the
  entire card"); the ultimate's is the Giant Pod roaring. Checked as the card frames them: `preview_bog.sh card`
  stands the ror camera where GunPicture's would (`card_camera.py`).
- Films: `preview_bog.sh giant`, `giant_close`, `lob_slow` (a bud filling and throwing at 0.4 speed). Played in a Lobby
  playtest (podFx driven by probe on the uploaded models and clips): the giant stood with its idle and a lob playing at
  once, the ball filled to full and flew, no error. Not seen in Studio's own picture.

What the first films taught (judged by me, not yet by the user): the jaws at 3.2 times read as a plum cone beside the
knot (5 times, its hinge at the floor); the snap's spray and bars born white-hot read as white spikes (pale lime now, and
fewer bars); the knot packed at 1.05 studs was wider than the shut head (0.85, and a held body sinks 3.2 studs into it).

Films: `Assets/effects/bog/preview_bog.sh [pods pods_close bite bite_close bite_slow roots_slow overgrowth giant giant_close lob_slow cards cards_close card]` (the real podFx,
biteFx and bogFx on the local rig and clips, `make_bog_rig.py`), into `Assets/effects/bog/preview/<name>/video.mp4`.
Not seen: Studio's own lighting and bloom, any sound (every beat calls a cue: `PodThrow`, `PodLand`, `PodSprout`,
`PodSpit`, `PodThornHit`, `PodHurt`, `PodGrow`, `PodWither`, `BiteCall`, `BiteCrack`, `BiteRise`, `BiteSnap`,
`BiteChew`, `BiteSpit`, `OvergrowthCall`, `OvergrowthBurst`, `GiantRumble`, `GiantErupt`, `GiantRoar`, `GiantSlam`,
`GiantSpit`, `GiantCharge`, `GiantGlob`, `GiantGlobHit`, `GiantCollapse`: silent until a sound of that name is under
`Sounds.Abilities`).

## 83. Kill All The Monsters: the Frog Launcher, a toad that leaps onto a head and hops on through the crowd, a splash of bog water every landing (built 2026-12-09, filmed in ror, fired in a Lobby playtest, not yet seen by the user)

`src/Global/Client/Utils/frogFx.luau` on `FrogCore`'s beats, its templates `Assets/effects/frog` (README.md there), its
controller `FrogController` (the view's answer, the sounds' hooks, the bodies near a point). The server plans every
shot's hops from its bodies (`FrogCore.Plan`: four landings, each on a body it has not landed on, further from its
shooter, where its splash reaches the most) and tells every client (`Weapons.Frogged`: each landing's body id, where it
was planned and its beat); each client draws the toad onto the body as that client draws it, so a landing is drawn on
the beat it is dealt. The shooter's own toad leaves as they fire on a plan of its own (one landing on the floor under
the aim) and takes the server's when it comes, a round trip into its leap. Every BullEvery-th shot is the giant
bullfrog, purple: `LeapFrogBull`, the green one's meshes in its own colour map.

### The beats

- **Out of the launcher** (`RELEASE`, 0.06 s): the toadstool's punch and the dish's water (`Launch`: a pale heart, short
  bars, bog spray and its deep shade, leaves torn off, mist), and a copy of the flying toad starting on the launcher's
  own toad as drawn (`TShot.Lying`: `frogAction.Frog(tool)`, first person's piece of the same name), at its size, and
  growing to its flying size (`FrogCore.Size`: 5 studs, the bullfrog 10) over `GROW_SECONDS`.
- **Each flight** is an arc (`FrogCore.Arc`, a parabola over the line, its top `ArcHeight` over the higher end) from
  where it took off to the body's head as drawn now (followed every frame, or where it was last seen once it is gone).
  Its nose is on the arc's way (`ArcWay`), never more than `PITCH_MAX` (45) off level (at 55 the bullfrog's takeoff read
  as a rocket); its legs kicked straight out behind as it leaves (`KICK_SHARE_LEGS`) and tucked under it from
  `TUCK_FROM` (the LeapFrog's `Legs` Peak); its mouth thrown open as it leaves, shut by `JAW_SHUT`, open a little before
  a landing; stretched as it kicks off and as it comes down, a little wobble about its nose; bog water dripping off it
  (`Drip`) and its arc drawn behind it (`Streak`, a Trail, sap green, gone in a blink).
- **A landing** on a head: the toad squashed flat (`LAND_SQUASH`, springing back through a little over) and sat
  `SQUAT` there, a squish on the head (`Squish`: short flat bars, rust), and on the floor under it the splash in beats
  (`SPLAT_STAGES`: its first frame's flat bars and heart; the crown of bog water thrown up and out that falls back, fat
  globs, a shell of droplets that hangs on the splash's edge; leaves, mist, bubbles and a wet stain that stays), the
  splash's one bright square ring at the dealt reach (`Ring`'s `Shock` alone), and a green light. What it
  kills is thrown out of the splash low (a blast with `SPLASH_LIFT`), and the body under it **slammed flat**: a tight
  blast round its head with a negative lift (`SQUASH_LIFT`), so its ragdoll is driven down into the floor.
- **The kick** into the next hop: the `Rise` spray thrown back down off its feet.
- **The plop**: the last hop, its nose turned down from `PLOP_DIVE`, into the floor `PLOP_STUDS` on: a short column
  of water, a ring of droplets and bubbles (`Plop`); the toad sinks out of sight over `SINK_SECONDS`.
- **The bullfrog's landing** is a slam (`SLAM_STAGES`: bars of light and plum, the afterglow and rays, streaks and a
  column of bog water, a bigger crown and globs, a shell that hangs, plum flecks, the floor's chips, pops, dust, mist,
  bubbles, a stain), its ring with the dark under-ring and the echo, the floor broken round it (`brokenFloor.Crater`, `CRATER` of its reach) and its bricks thrown, a
  purple light, the survivors tossed up and out of it (`Bodies.Drive`, `TOSS_HEIGHT`) and what it kills thrown high
  (`BULL_LIFT`).
- **In the launcher** (frogAction's hooks): the next toad climbing up out of the dish (`Rise`, small in first person),
  and each croak drawn as two thin square rings of the sap's light out of its mouth (`Croak`), the bullfrog's in its
  purple light (`CroakBull`), from the Muzzle of the launcher drawn (first person's copy's in first person) down its
  LookVector: they were thrown down the Handle's -X, the launcher's left, out of the toad's flank until 2026-12-09
  (`preview_croak.sh` films both).

### What the films said (`Assets/effects/frog/preview/`)

- `frames` on the game's green floor: the splash's greens vanished into the grass, and the toad (then 4 studs) was a
  speck beside a 5 stud zombie. The films are on a grey floor now, and the toad is 5 studs (`SIZE` 2).
- `sideslow`: the landing's first-frame bars (`Slit`, 2.6) stood up as white blades taller than the body and read as a
  sword clash; the bubbles (0.8, a frame sprite) hung over the floor as hollow squares for a second; the plop's column
  shot a single bright blade far over everything. Bars to 1.6 (the squish's to 1.2), bubbles to 0.3-0.55 and shorter
  lived, the column slower, smaller and shorter.
- `bullslow`: purple, twice the size, the floor cracked, bricks and tossed bodies; its takeoff pitched near vertical,
  so `PITCH_MAX` 55 -> 45.
- `firstperson` (the script's camera put at the film's eye: ror's own camera is not `CurrentCamera`): the launch's heart
  and bars were a white slab two studs from the eye and the drip's pixels filled the view. Within `CLOSE_STUDS` of the
  camera the launch throws its water alone (`LAUNCH_CLOSE`) at `CLOSE_SCALE`, and nothing drips within `CAMERA_CLEAR`.
- `play` (six shots into a crowd walking in): the legs at the model's whole tuck hung straight down like stilts, the
  bullfrog's worst: tucked `TUCK_SHARE` (half) now. The bubbles, square frames, still read as wireframe boxes on the
  floor: small pixels now.
- **The user, on the first films: "each jump has too much effects echoes in the floor"**. A landing laid six things on
  the floor, four times a shot: `Ring`'s dark under-ring, its wash, the bright ring and its echo, then two `Ripple`
  rings running out after it, over the stain. A landing now lays the bright ring and the stain; the bullfrog's slam
  keeps its under-ring and echo (its weight); no landing and no plop throws a ripple (the `Ripple` template and
  the ring's `Wash` were taken out of the kit). `preview/floor_compare/before.png` and `after.png` (`sideslow`, the same moments).
- `top`: the splash's square ring has its corners just inside the dealt reach (drawn for the splash, dealt `GRACE` past).

### Not done

- Its sounds shipped 2026-12-09 (Sounds.md, "The Frog Launcher"): `Client/Utils/frogSounds` plays the bags under
  `Sounds.Guns.Frog` on FrogController's hooks; the flight has no sound (its loop was taken out).
- Fired in a Lobby playtest at the range (2026-12-09, the pad trigger held through simulated input, a probe logging
  frogFx's beats): eight shots, every one launched with the server's plan already in, four landings and a plop each,
  the 6th the bullfrog (an 8 stud splash), 0 errors on the client and the server. The playtest's screen capture draws no
  world, so nothing of it was seen there: the look is judged from the films.
- The Game place still needs `frog_effects.luau` (its Studio was not open). A match playtest.
