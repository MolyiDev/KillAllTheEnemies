# PlanVfx.md: the sweep over every effect in the game

Written 2026-12-05 for the sessions that carry this on. The goal is the user's: go through the whole game's VFX and
change what needs changing so every effect is **better, juicier and more satisfying**, inside the house look
(VFX.md 30). It comes out of a study of 45 open-source VFX packs and 52 creator posts, held against our 28 kits, and
one before / after film the user judged (the Double Axe). VFX.md section 68 has the study, the numbers and every
lesson; this file is the work.

**Read first**: VFX.md 30 (the house look), 68 (this study), and the section of the kit you are about to touch.

## 1. Where things stand

| | |
| --- | --- |
| Filmed and judged by the user | the Double Axe's combo, `Assets/effects/vfxpacks/film/` (section 3) |
| In the game | the Double Axe's After (2026-12-05): its module and kit (VFX.md 68, "Where it stands") |
| Filmed before / after, built, not pasted | every other kit (2026-12-05, VFX.md 69; films in `Assets/effects/vfxpacks/sweep/out/`) |

**The finding the sweep rests on**: our effects are light drawn on bright floors. The packs put a dark tone under or
inside nearly everything bright, stage a burst over a quarter of a second, and leave something behind. Ours are born
white (48% of our emitters, 16% of theirs), have almost no dark layer (1% against 15%), throw every layer on the
landing frame and fade out pale. On sand the Before of the axe's film nearly disappears.

## 2. What the user has said (do not reopen these)

- **Liked, keep as they are**: the Double Axe slam's jagged white-hot crack line (`Fissure` over `FissureGlow`) and
  the blades of light out of it (`Spike`). Swapping them for glowing squares and pixel pillars was "a downgrade"; "I
  liked a lot the spikes coming out in the trail". A verdict on one kit (the Minotaur's Beam shapes, VFX.md 66) is
  not a verdict on another: never restyle a piece the user has not complained about.
- **Accepted** ("it's good how you made it", of the film as it now stands): the axe's round Beam shockwave ring and
  wall replaced by the house's square ring, and with it the rest of the After (my reading: their one complaint was the
  crack and the spikes, and they then asked for this plan).
- **Standing rules that apply to all of it**: ideas from a reference are filmed before and after, side by side, and
  the user picks from the films before anything goes in (VFX.md 50); a restyle changes what was named and keeps the
  rest; uploads need no word unless they cost Robux (2026-12-05), but a look still being picked is not uploaded.

## 3. The improvements, as they were built on the axe

Each is a candidate for every other kit. Sources and every number: `Assets/effects/vfxpacks/film/make_axe_after.py`
(templates) and `patch_after.py` (code, as exact replacements over `axeFx.luau`); `film.sh [name]` renders the pairs
into `out/`.

| # | Improvement | The house form that worked | What failed first (do not repeat) |
| --- | --- | --- | --- |
| 1 | Deep tones | A third of a burst's pixels in the hue's deep tone, unlit (`shade`: the same squares on the same flight, LightEmission 0, a little longer lived). Deep is a dark RED of the hue, (150, 40, 22) to (92, 26, 18) for ember, never near black | A dark square behind the white core, bigger than it: a picture frame. Near-black squares: black boxes, read as dirt |
| 2 | Hero pixels as paint | `paint_pixels`: the full hue at LightEmission 0.35 to 0.5, white only at birth, a ramp that ends in the deep tone with Transparency 0 to the end (size brings it to nothing) | Lightened, half-additive pixels: pale on grass, gone on sand |
| 3 | Ramps end dark and solid, then cut | Colour keys to the deep tone, transparency held to about 0.75 of the life, then cut | Fading everything pale together |
| 4 | Staged beats | The slam: core, long bars and rays at 0; ring at +0.04; afterglow, streaks, geyser, body at +0.05; shell, chips, pops, and the crater and bricks at +0.07; dust at +0.08; glints, puffs, scorch at +0.1; the ring's crumbs at +0.36. One list of delayed calls stepped by the frame (`later`), never `task.delay` | Everything on the landing frame: the bricks are born under the flash |
| 5 | The first frame is its own picture | `long_bars`: 4 or 5 very long thin bars for 0.045 to 0.07 s (Squash -3.8, speed 90 to 150 into Drag 14), one or two of them in the deep tone | |
| 6 | Jump and hang | The `Shell` of square pixels (`paint_pixels` and `shade`): speed chosen so the drag stops them on the burst's edge (`hang_speed`: radius x drag x 0.693), Drag 9 to 12; out in three frames, then they hang. **Pixels only**: a streak flies (`fly_sparks`, row 16) | Speed 14 to 32 into Drag 5: a soft swell. Streaks into Drag 10: they settle into still bars and turn to point down (sent back, VFX.md 69) |
| 7 | A body | `Molten`: 7 to 9 big slow pixels (1.5 to 2.9 studs) at the heart, cooling to dark | |
| 8 | Anticipation, then a gap | `Gather` (pixels born on a sphere round the head flying into it, locked to it) for 0.24 s of the 0.36 s raise, a three-frame `Glint` at 0.2 s, then nothing until the impact | |
| 9 | The square ring | `Ring` baked to the reach with its corners on it (the Minotaur's), over a faint deep ring (`Under`, 72% see-through at birth) so the ember keeps its colour, ending as pixels on its edge (`RingCrumbs`) | `Under` at 55%: an orange slab over the crowd |
| 10 | A sweep has a front and a back | The white edge and the band as they were; behind them a deep red tail (`SlashShade`, a solid Beam, LightEmission 0, (196, 38, 26), 20% see-through at birth, 0.5 to 1.1 of the band's depth, 1.15 of its life); the band crumbles into pixels where it dies (`SlashCrumbs`) | A brown tail (a dark red at 40% over grass is mud), twice the band's depth |
| 11 | The floor darkens | Under the sweep's own unbroken line, a dark band (`ReachStain`, a solid Beam, (64, 26, 18), 3.2 wide, eased in, held 0.4 s, gone over 0.55 s); under the slam a `Scorch` that stays 2.6 to 3.2 s, 11 to 12.5 studs | Glowing squares spaced along the arc: a row of dots with no reason (VFX.md 30). Soft stains every other point: blobs. A 17 stud scorch: a muddy patch |
| 12 | Flat dust | `DustFlat`: ten puffs each thrown along the floor in its own direction (an emitter's spread is a cone, never a disc), speed 52 to 86 into Drag 8, at most 40% solid | |
| 13 | Edge-lit boxes | Five boxes out of the impact, there whole 0.03 s after it (a little past their height and back), held to 0.16 s, sunk by 0.62 s: a Neon fill (196, 50, 28) with a bar of light on each of the twelve edges, white as they pop, pale cooling to ember | A dark SmoothPlastic fill: a black cube in a white wire frame |
| 14 | The view dims | The holder's own screen only: Brightness -0.14, Saturation -0.3, Contrast +0.12, in over 0.03 s, out over 0.42 s (a ColorCorrectionEffect of our own in Lighting) | A white wash on top of additive light is a whiteout (VFX.md 40) |
| 15 | A light that spreads as it dies | The slam's PointLight over 0.42 s, its range growing 45% as it goes out | A 0.05 s blink |
| 16 | Streaks fly, thick and glowing, and are gone before they fall | `fly_sparks` (the explosion glow's `streaks` for any kit: 3.4 to 6.3 radii a second into Drag 2.5, 0.3 to 0.55 s, LightEmission 1, brightness 2); `emitter()` cuts any streak before it points down or slows under 0.15, easing its gravity rather than its life (VFX.md 69) | Thin streaks into heavy drag cut to 0.1 s: seen only inside the flash ("not as thick ... not even seen ... not as glowy") |

In the film the boxes are plain parts written each frame and the dim is in the module; in the game the boxes go on
`motorParts` and the dim through one shared helper (section 4).

## 4. Order of work

### Step 0: the Double Axe into the game (the film is the spec)

1. Move `make_axe_after.py`'s helpers (`shade`, `paint_pixels`, `long_bars`, `hang_sparks`, `dust_flat`) into
   `Assets/effects/pistol/make_pistol_effects_rbxmx.py`, where every kit's generator finds them, and the changed and
   new templates into `Assets/effects/axe/make_axe_effects_rbxmx.py`.
2. Port `patch_after.py`'s changes into `src/Global/Client/Utils/axeFx.luau` by hand (it is a list of exact
   replacements: read it top to bottom). `AxeController` tells the raise (`axeFx.Raise`, at the slam's press).
3. Put what every kit will want in shared modules, once (reuse before adding: `minotaurFx.Later` and `lichFx.Later`
   are already the same list):
   - a staged burst: **done** two ways. A layer that only waits takes `delay=` in its template (no code); a call that
     waits (bricks, a crater, a ring's crumbs) goes on `Client/Utils/fxLater`, stepped by the kit's frame on its clock
     (the axe, the bosses, the classes and `gunFx` use it);
   - the boxes on `motorParts` (one pooled part a box with its edges, or thirteen movers: measure both);
   - the view's dim as one helper that owns one ColorCorrectionEffect, for the local player's own blows only;
   - first person: every new layer at `CLOSE_SCALE` / `CLOSE_SLAM`, no gather and no dim worth more than a third.
4. Measure it in ree before and after (`performance/optimization-2026-11-26/harness/runfx.sh`, `--profile
   boundary`): the After throws more particles and three more rows of Beams a sweep. Rows are written only while
   they change (VFX.md 64).
5. Film it again through the game's code, same cameras (`film.sh` with both sides the game's), then paste the
   templates (`axe_effects.luau`, both places) on the user's word, and play it at the range.

### Step 1: the sweep, kit by kit

For each kit: **render the Before first**, build the After in a film copy, film both from the same cameras (over the
shoulder at real speed, the big moment at a quarter speed, from above, and once on sand: `"Floor":"sand"` in the film
harness), read every frame yourself, then show the user. Only what they pick goes in.

The checklist a kit is held against (skip what the kit has no use for; small and frequent things take 1 to 3 only):

1. Is there a deep tone under or among the bright? Count its unlit layers (table below).
2. Are its hero pixels paint in the full hue, or pale light?
3. Does every ramp end in the hue's dark while solid?
4. Is its big moment staged, or one frame of everything? Are its bricks born under the flash?
5. Does its first frame have a picture of its own?
6. Do its sparks jump and hang, or swell softly?
7. Has it a body, and something left after that outlasts the flash several times?
8. Has its finisher an anticipation and a gap?
9. Does it read on sand, and from the player's own camera?
10. What does it already do that was liked? List it and leave it alone.

### The kits (what the study found; numbers are emitters, unlit dark layers, layers born white)

| Kit | Emitters | Dark | Born white | First things to film |
| --- | ---: | ---: | ---: | --- |
| `gun_effects` (every gun, rocket, grenade, auto shotgun) | 225 | 3 | 142 | hits and muzzles: paint pixels and a deep third; blasts: staging, long and dark bars, shell; a light on the rocket's head |
| `enemy_effects` (every hit and kill) | 16 | 0 | 6 | the most seen effect in the game: skin pixels as paint in the body's own colour with a deep third. Keep it cheap: no new layer on a plain hit beyond swapping what is thrown |
| `trex_effects` | 196 | 8 | 118 | the stomp's pale ring on sand; staging on landings; it is the bar for bosses, so film it beside the spider |
| `spider_effects` | 193 | 1 | 153 | as the T-Rex's; silk is white on purpose: leave silk, look at the red blows |
| `lich_effects` | 119 | 1 | 74 | the ray: a dark edge and a jet thrown back at the contact; the charge: a dark heart, flicker, 3 to 5 empty frames and one white frame before release; spikes rolling nearest first |
| `minotaur_effects` | 77 | 0 | 1 | the Ghost Axe goes pure white on each jump and whites out on sand; landings want boxes and a shell. Its arrow, its warnings and its restyled shapes were asked for: keep |
| `dice_effects` | 85 | 0 | 5 | blasts: staging, deep tones; the giant die is a candidate for edge light |
| `eyebook_effects` | 64 | 2 | 41 | it already gathers; the burst wants a deep third. The explosion glow was tried there and gained nothing (VFX.md 51) |
| `ability_effects` (Human) | 62 | 0 | 41 | Orbital's landing and the Decoy's pop: staging, shell |
| `upgrade_effects`, `health_effects`, `revive_effects` | 92 | 0 | 83 | on the body: small and few; a deep tone only if they vanish on sand |
| `accessory_effects`, tyrant, brood (worn tricks) | 52 | 0 | 19 | small and frequent: 1 to 3 only |
| `crossbow_effects` | 52 | 2 | 0 | already reworked against the Fireball: check staging only |
| `laser_effects` | 43 | 4 | 29 | already has paint, two scroll speeds, a collapse: a dark edge under the body and the back-jet are what is missing |
| `fireball_effects` | 41 | 8 | 0 | the best blast we have: use it as the Before to beat |
| `guitar_effects`, `boombox_effects` | 58 | 4 | 3 | pyro and drop: staging; the Boombox's unbroken ring was asked for: keep |
| `lightning_effects` | 26 | 0 | 18 | thickness with three re-strikes (the later ones thicker), two empty frames between, the chain's path left 0.4 s. Its dark beat and edge are already the pack's lesson |
| `flask_effects`, `spatula_effects`, `whip_effects`, `pistol_effects`, `step_effects`, `telegraph_effects`, `claw_effects`, `item_effects` | 180 | 0 | 21 | the nuke and the flask's shatter: staging; warnings stay as they are (a warning is the hitbox) |

Suggested order: the axe into the game; then `enemy_effects` and `gun_effects` (seen every second); then the two
bosses; then the classes; then the special weapons from the most to the least used.

## 5. Not filmed yet (ideas the study ranked, with no verdict)

- **Rays** (Laser, Doomsday, Orbital): a dark edge wider than the body, a jet back along the ray at the contact,
  width eased on in 3 to 6 frames and collapsed in 0.2 to 0.25 s.
- **Charges**: a dark heart in the ball, pops of 3 to 6 frames at 16 to 25 a second, floor rings 2 to 3 times the
  ray's width closing to nothing, silence, one white frame.
- **Lightning**: flicker as above. **Chains and volleys**: markers that add up on a 0.10 to 0.15 s beat, rolled
  nearest first in a fixed 0.2 to 0.3 s.
- **Bodies and auras**: behind the body, slow, about 60 live particles, a second tone by colour over life.
- **Solid cubes for fire** (3D pixels on pooled parts): one post reads better than anything additive on a bright
  green floor. Bench beside the glowing pixels on one weapon; the user rejected literal studs and candy balls once
  (VFX.md 30), so this is a look to pick, not to assume.
- **A complement for under 0.1 s on the contact frame**: bends "one hue a thing"; the user's call from a film.
- **Hit-stop by emitter `TimeScale`** (to 0.1 over 0.25 s and back): needs an engine check first.
- **The place's bloom** is 0.1 / 6 / 1.789, so almost nothing of ours blooms; raising it is the user's call.

## 6. Do not

- Restyle a liked piece, or carry a "not house look" verdict from one kit to another.
- Use a Highlight (the 255 are the enemies'), full-screen white or inverted frames for every client, blur, spinning
  sprites, painted flipbooks, rainbow ramps, a ring facing the camera, a row of dots with no reason.
- Use negative LightEmission before it is checked in Studio: it is outside the documented 0 to 1.
- Let a streak (VelocityParallel) settle or turn to point down, or swap a thick glowing streak for a thinner, shorter
  one (VFX.md 69). Hang square pixels, never streaks.
- Use Alpha Erosion, Detail, Warp or UI particles in the game: Studio betas, not in live games yet (VFX.md 68).
- Add a layer to something thrown hundreds of times a second without a measurement (`fxBudget`, VFX.md 5): on plain
  hits swap what is thrown, do not add to it. Count a sized burst by the square root of its size.
- Edit a kit another session is in. Claim it below first.

## 7. Who has what

Add a line when you take a kit; change it when you are done (the film's folder, then the commit).

| Kit | Session / date | State |
| --- | --- | --- |
| Double Axe | 2026-12-05 | in the game: `axeFx.luau` and the kit; Step 0's shared helpers and ree measure still open |
| Every other kit | 2026-12-05 | swept (VFX.md 69): generators, snippets and code done; the snippets run into both places and saved (2026-12-05, `studio_mcp.py run`); a look in Studio and a ree measure still open |

## 8. Files

- `Assets/effects/vfxpacks/film/`: the axe's before / after (`film.sh`, `make_axe_after.py`, `patch_after.py`,
  `axeFx_after.luau`, `preview_axe_film.luau`, `out/*.mp4`).
- `Assets/effects/vfxpacks/notes/`: a note a pack (45), four ranked group notes (`_group_*.md`) and `roblox-ai.md`.
  They are the readers' raw notes: where one of them says to swap a crack or a blade for squares, section 2 wins.
- `Assets/effects/vfxpacks/strips/`, `x-refs/`: close-up strips of the packs' videos, the 52 posts' videos.
- `Assets/effects/vfxpacks/sweep/`: the sweep over every kit (VFX.md 69). `before/` is the tree as it was (a copy of
  `Assets/effects` and of `src` at the commit before, the rest linked); `pair.sh <kit> <script> <shot>` films a shot
  BEFORE | AFTER from it, `again.sh` sets a new render beside a kept half (`_after`, `_before`, `_fix1`), `reel.sh`
  joins films behind title cards; `out/` the films, `notes/` a note a kit (written before the streaks' round two:
  where a note says `hang_sparks`, read VFX.md 69).
- `Assets/effects/vfxpacks/tools/`: `jdump.luau` and `packstat.py` (any `.rbxm` / `.rbxl` / `.rbxmx` as numbers, ours
  too), `agg.py` (the statistics), `frames.sh`, `sheets.py`, `strip.sh` (a video as timestamped sheets), `proof.luau`
  (a mock-up scene from our own templates that ror plays by `EmitCount` / `EmitDelay` attributes, with no code).
