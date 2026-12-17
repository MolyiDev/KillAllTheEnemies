# The VFX rework: every effect in the ability icons' style

Asked for on 2026-12-15, right after the icons went in: **"I want to see a complete rework of the vfx with the style of
the icons"**. Before it, on the Frenzy film: "what we can do to get this style to the VFX? What can we improve in our
current VFX with this style?". **Nothing of it is built in the game yet.** "I want to see": films first, then what the
user picks goes in (the standing rule: VFX.md 50 and 68).

Read before starting: this file; `Assets/ui/rendered/abilities/README.md` (the style, the user's words on every round);
`Assets/effects/shaped/README.md` (the film already made); VFX.md 5 (budget), 30 (the house recipe), 68 and 69 (the last
sweep: what failed, what the user took back), 76 (what a glow write costs); then the section of the kit in hand.

**2026-12-17: the Minotaur and the voxels of every kit are in the game (VFX.md 105). Pieces 1 and 5 for the other classes are not
asked for yet.**

**Where it stands (2026-12-16): the pilot, the Minotaur, is liked after four rounds of films, with studded voxels for
its loose squares. Nothing is in the game or uploaded: "I just want to keep studying before uploading".** Start at
`Assets/effects/shaped/minotaur/README.md`: the look as decided, what is next (Studio, the other kits, the phone), how to
film. What the rounds changed in this plan (where they disagree, this wins):

- Piece 2 is decided: the square becomes a turning cube (a 64-frame flipbook of a real one) **with a stud on each face**,
  and there are four of them, by what the square was for: a point of light, a light, fire, paint. One for all put the
  lights out. Colour and counts stay.
- Pieces 3 and 4 (trails and flames on a body) are refused where they are modelled on the torso or the horns, twice.
- The glowing mound (piece 1) and round marks are out; the floor keeps the game's glowing squares, and a weapon's mark
  is its own outline, flat. Spikes, slabs and arcs stay.
- Paint is "a little more painted", never more: veins, cracks and crust were "overworked".
- Both questions of section 8 are answered: the Minotaur first; the arrow and the warnings kept.

## 1. The style, as the user built it over six rounds of icons

| Do | Not |
| --- | --- |
| A solid low model: spikes, flames, shards, hearts, cubes, rocks, a glowing mound. "Like the models, they are not all square, they have triangles, cubes, and shapes" | Everything a square |
| Painted in sharp pixels on its faces, hot at its root to deep at its tip, the bands broken. "God, I love the spikes on our style" | A flat-coloured facet; a smooth gradient |
| Faces shaded apart, as a model's | A shape that is one tone (Neon, ForceField) |
| (icons only: in the game it was refused) A round light in a hole, painted, smaller than its crater | Square pools, plain plates of colour |
| Spikes where a thing comes out of the floor or hits it: they say so | A crater where nothing broke the floor |
| Few pieces, the subject clear in front, what burns BEHIND it | Small squares all over ("less readable because they are all over the place") |
| What is behind a thing in another colour than the thing (the gray moon; Frenzy's dark red fire) | A backdrop in the subject's own colour |
| Our floor: thick slabs, Studio's flat square studs, each standing free | Round pegs ("lego"), blocks inside blocks |
| Trails rooted INSIDE the thing, narrower than its mouth | A trail with a square end in the open, or over the body |

Colours stay each kit's own (`pictures.py` holds the icons' ramps by class, hot to deep: AMBER, EMBER, VIOLET, SOUL,
ROSE, SAP, and the pools). **A pixel inside a pixel was refused** as "not like the vfx of the game".

## 2. What the game has today (counted 2026-12-15)

- 40 effect kits: **2,902 ParticleEmitters, 19 Trails, 59 Beams, 19 meshes**. About 34 more modules build emitters in
  code (events, pods, chests, the lobby). Nothing solid but stud bricks and floor slabs.
- **2,786 of those emitters draw one of FIVE shared sprites, 1,863 of them `block`, the square** (`Assets/effects/pistol/images.json`: `soft`, `block`,
  `frame`, `fatframe`, `puff`), made by one generator every kit imports (`make_pistol_effects_rbxmx.py`). So a new
  `block` restyles every small pixel in the game at once, with no kit rewritten and no more particles.
- VFX.md 68 had measured the same gap from 45 packs: "in daylight, solid things read and light does not", "hard geometry
  as an effect's solid body" is "nearest to our look".

## 3. The pieces to build once (each filmed alone first)

1. **Painted shapes out of the floor** (proposed: `Client/Utils/paintedShapes`, beside `brokenFloor`): spikes in four
   lengths driven up in rings with the shock and drawn back down, and the glowing mound in the crater. Only moved, never
   sized: `motorParts` movers, a pool with a cap, as the slabs. About 290 triangles for a whole landing. Filmed
   already on the Frenzy.
2. **A cube for a square**: the `block` sprite as a small shaded cube, three faces told apart, so every pixel in the game
   turns into the icons' cube for the price of a texture. Two takes to film: one still cube, and a flipbook that turns.
   The house rule "a pixel is never turned" is about the flat square: ask with the film, do not assume.
3. **Painted trails**: a pixel picture on the Trail or Beam behind what flies (hot to deep, broken bands). Trails have no
   Pixelated: upload the picture blown up with hard edges.
4. **Flames round a body**: painted tongues standing behind it (Awakening, Frenzy, auras), in place of a cloud of squares.
5. **Thrown shapes**: hearts, shards, thorns, rocks as little models (hearts are a BillboardGui of squares now).
6. **Ghosts in their own paint**: the Ghost Axe's own pixels turned ember, in place of Neon and ForceField.
7. **Rings on the floor**: open. They are soft square frames today, and liked; the icons have none. Film a painted one
   beside today's on one blow and let the user pick.

Colour: a mesh's map is painted per class (a multiply cannot turn a white-to-red ramp violet), so it is ONE mesh and a
small picture per palette (56 x 46 px each), as SurfaceAppearances in the templates.

## 4. Order (proposed)

1. **The pilot: the Minotaur, whole** (Bull Rush, Ghost Axe, Frenzy): pieces 1 to 4 and 6 all show in it, its film
   harness is the best, and half is filmed. One reel, NOW over NEW, real speed and quarter speed. Wait for the verdict.
2. The other classes' abilities: Gargoyle, Lich, Witch, Mandrake, Human.
3. The weapons with a kit of their own, then the guns (`gunFx`: worked out from data, so once).
4. Bosses (T-Rex, Spider Queen) and their worn tricks, enemies, the mummies.
5. Events, pods, chests, relics, the weapon pad, the lobby's.
6. The small and frequent: hits, steps, coins, heals, upgrades. Mostly done by piece 2 already: look, then stop.

| Family | Kits (`Assets/effects/<kit>`), their film script and the shots to start from |
| --- | --- |
| Classes | `minotaur` preview_abilities.sh: frenzy_side frenzy_slow axe axe_slow rush rush_slow rush_wall; `gargoyle` preview_gargoyle.sh: drop land_slow barrage shatter_slow awaken swoop_slow crumble; `lich` preview_abilities.sh: lance lance_slow grasp grasp_slow doom doomsday; `witch` preview_witch.sh: potion cauldron cauldron_slow ride; `bog` preview_bog.sh: pods bite bite_slow overgrowth giant; `abilities` preview.sh: decoy_pop foam orbital |
| Weapons | `axe boulder boombox crossbow dice eyebook fireball flare flask freeze frog guitar harpoon laser lightning shark skull spatula whip` (each `preview.sh`: play, side, blow or slam), `guns` (preview.sh, preview_rocket.sh, preview_grenade.sh) |
| Bosses, enemies | `trex` (stompslow quakeslow), `spider`, `tyrant`, `brood`, `enemy` (bursts types), `mummy` (charge dive stomp cast), `spitters`, `claw`, `death` |
| Events, pods | `meteor totem hunt treasure gemdrill hotpotato boulderrun crusher siege chest chestbeam relic weaponpad upgradepod dropbay dome` |
| Small | `pistol steps items health upgrade leaderboards accessories` |

## 5. Leave alone unless the user says otherwise

Liked or asked for by name, so a rework of the kit keeps the piece: the Double Axe's jagged crack and its blades of light
("a downgrade" when swapped); Bull Rush's arrow on the floor; the Boombox's unbroken ring; the bricks and casings; the
thick glowing streaks of an explosion (thin ones were sent back twice); silk; the Laser Cannon's and Doomsday's ray;
**every ground warning (it is the hitbox)**. "Complete rework" may mean some of these too: show one of them in the new
style in the pilot's reel and ask, never swap it in silence.

## 6. Limits that decide how

- **Never a Highlight.** Nothing solid is written a `Size`, `Transparency` across 0, or an emissive strength per frame in
  the scene: move it. A glow that fades is a thing that sinks, or a `SurfaceAppearance.Color` (free).
- Emitters through `fxBudget.Emit`; a solid pool needs a cap of its own, its count thinned on Low and by distance.
- Dealt hundreds of times a second: swap what is thrown, never add.
- A spike out of the floor near a player must not read as a danger: enemies warn in magenta on the floor, a player's
  spikes are theirs, in their class's colour, and gone in half a second.
- The phone (Galaxy A13) is the judge of cost: count draw calls and triangles per cast before the pilot goes in.
- ror draws neither `Pixelated` (feed it the picture blown up 16 times) nor the place's bloom: the pilot is looked at in
  Studio before any other kit is started.
- Templates go in through each kit's generator and `python3 tools/studio_mcp.py run <place> <kit>_effects.luau --save`,
  in the Game, the Lobby and the AFK place. A new mesh: FBX, `upload.py --go`, a `build_model.luau` (it sets the maps and
  `Pixelated`), `put_model.py` (`Assets/models/Abilities/Gargoyle` is the newest to copy). Uploads need no asking; films
  come first.

## 7. The tools, ready

```sh
Assets/effects/shaped/pair.sh <kit> <script> <shot> [video path under preview/]   # NOW | NEW, side by side, to shaped/out/
#   e.g. pair.sh minotaur preview_abilities.sh frenzy_side abilities/frenzy_side     (lich and minotaur: abilities/<shot>)
#        pair.sh gargoyle preview_gargoyle.sh drop
sh Assets/effects/shaped/preview.sh side|slow      # the Frenzy film: painted shapes laid over the game's own landing
python3 Assets/effects/shaped/make_shaped.py       # the icons' spikes and light as .mesh and .png
Assets/effects/vfxpacks/sweep/reel.sh <out> <film> "<title>" ...   # films joined behind title cards
```

`Assets/effects/shaped/before/` is the whole effects code and every kit as they stood on 2026-12-15 (commit 7fd3b60 and
the working tree over it): NOW is filmed from there whatever changes since. Checked on five kits: both halves came out the
same. The icons' kit (`Assets/ui/rendered/abilities/kit.py`) makes any painted shape: `shard`, `comet`, `round_pool`,
`heart` (pictures.py), `grain`, and `make_shaped.py`'s `save` writes one as a mesh with its picture.

Known from the film: the spikes read at once on sand, through the crowd and the white flash; the mound keeps the crater
hot for two seconds where today's is gone in half of one.

## 8. Ask the user at the start, in one go

1. The pilot is the Minotaur: yes, or another class first?
2. The liked pieces of section 5: keep them, or rework them too?
