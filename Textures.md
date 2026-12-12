# Textures.md

How a blocky body is painted in the texel-mottle style: the method and palettes measured off BeACastleLord's
ZombieNormal, ZombieRunner and ZombieBrute, then the lessons later models here added (section 4's sub-headings). This
game's enemies are not painted this way (`tools/rig/paint.py` is cel painting, keeping only this file's pipeline facts,
section 6); the method is the reference for any blocky model painted texel by texel. The shapes are Models.md section 7.

The enemy painters, models and briefs named below live in `../BeACastleLord/Assets/models/Enemies/`
(`zombie_spitter.py`, `upscale_texture.py`, `cull_hidden.py`, `refs/BRIEF.md`, `refs/BRIEF2.md`); the rune stones in
`../BeACastleLord/Assets/models/Drops/Runes/`.

**Every model is pixelated** (the user's rule, 2026-12-10; Models.md's header): painted in sharp pixels, uploaded at its
own size, sampled `Pixelated` in the game. Section 4's last fifteen sub-headings (the Wooden Chest's and the Cursed
Totem's variants, the meteor's crystal, the meteor, the Rare Chest, the upgrade pod, the Epic Chest, the Legendary Chest,
the Gem Drill, the relics, the Crusher, the Boulder Run's boulder, the Crystal Siege, the Hot Potato's bomb, the
Spider Queen's variant) are the method for a model not built on the pixel grid.

**Rule zero: measure before painting.** Every number here came out of the `.bbmodel` files with a script (section 5).
A palette guessed by eye was rejected ("nowhere near the other models"); the one painted from these numbers passed. A
new family (props, bosses) gets the same measurements first: never carry these numbers to it on trust.

## 1. Resolution

- **One texel per unit, as the player sees it.** A 10-unit head has a face about 10 texels across.
- **Stored four times over**: 512 x 512 textures on UVs at 4 pixels per unit (`uv_width` 512), every texel a 4 x 4
  block (`upscale_texture.py` converts an old 1-pixel-per-unit file).
- **Inside each 4 x 4 block a faint grain** of about +-3 per channel (median deviation from the block's median: Runner
  5.5, Brute 3); only about 10% of blocks carry real sub-texel detail. So: paint at 1 texel per unit, repeat each texel
  4 x 4, add +-3 noise.
- **A face with a fractional size keeps the texel size**: `ceil(size)` texels in the atlas, UV mapped to the exact size
  (`x*4 .. (x+w)*4`), so the last texel is cut short rather than every texel stretched.

## 2. How one face is painted

Every face of every box:

1. **One mid tone** of the material's ramp fills the face.
2. **A lighter inset panel**: one texel in from the border, one tone lighter, its edge broken in a few places so it
   reads painted, not stamped.
3. **Blotches**: about one per 9 texels, 1-3 wide and 1-2 tall, one tone off (darker a bit more often).
4. **Dark accents hugging the border**: about one per 5 texels of perimeter, two tones darker, sometimes a one-tone
   texel under it.
5. **Light from above**: top faces one tone lighter, bottom faces one tone darker, side faces darken their bottom row.

Never smooth gradients, per-texel random speckle or saturation: a body with all three read as noise beside the others.
Measured contrast inside one face: channel standard deviation about 20 on skin (Runner arm 10.6, Brute belly 19.8,
Brute chest 26.5); over about 35 comes from painted features, not the base.

## 3. Colour

Ramps light to dark. Saturation about 0.25 on skin (HLS), and every material stays that muted.

| Material | Ramp | Where it was measured |
|---|---|---|
| Zombie skin | `#9cc47a #8ab466 #789c5a #6c8a54 #5a7242 #4a5e36` | Brute chest and belly, Normal and Runner heads |
| Bone (bare, the "tan" parts) | `#a28a42 #a28442 #9c7e3c #90783c #8a6c36`, dark vertical ridge lines along long faces | Runner's arms, Normal's left forearm and leg, Brute's legs |
| Bone, darker (spine, ribs) | `#9c6a3a #8a5a30 #764a28 #623c20` | Runner's spine and six rib bars |
| Rust trousers | `#906630 #8a542a #7e4224 #723018` | Runner shins |
| Normal's shirt | `#729090 #60847e #545a48` with collar `#48361e` | Normal torso |
| Brute's plaid | `#b48a48 #a87e42 #965a06 #663c06 #2a1800` | Brute shorts |
| Blood, flecks | `#a85e36 #905030 #904828 #7a3a22` | Brute, 23% of its texels lean red |
| Blood, streaks | `#983a24` head, `#7e2e1c` tail | Brute chest stripe |
| Bruise | `#6e5e70 #685868 #604060` | Brute shoulders |
| Eyes | `#c8c070` in a socket of `#303018` | Runner, Normal |

- **Cap the flecks per face, around 6** (inside `flecks()`, so every painter gets it). A per-area rate is right on a
  limb and wrong on a big face: at 1 per 32 texels a 34-wide mound turned to confetti. A 68 x 38 chest carries a
  handful of flecks and ONE streak.
- **Blood is rust, not red.** Single-texel flecks, sparse (one per 30-35 texels on skin), now and then a 1-texel streak
  down a face that wanders a column sideways. On forearms it thickens toward the wrist, lower half only, at most ~20%
  of texels on the last rows.
- **Bruises are blended**: about 45% skin plus 55% bruise, a 1-texel core with a few neighbours, one per face at most.
- **A new material gets its own ramp at the same saturation and value spread.** The Spitter's bile `#dde68e -> #525e22`
  (yellower than the skin, separating by hue); a neon `#3ce584` glow was the loudest thing wrong. Wet things get a pale
  highlight texel or two in an upper corner, not a glow.
- **Clothing tells the enemies apart** (Runner red shirt, Normal teal-grey, Brute plaid shorts; the Spitter took a
  cream tank top `#d2caa6 -> #5e5942` and faded jeans `#7a8696 -> #323846`). Pick a colour not already taken.

### Ramps the later enemies added

Every ramp light to dark at the family's muted saturation. Reuse these before inventing a near-duplicate.

| Material | Ramp | Enemy |
|---|---|---|
| Slate overalls | `#8a8e90 #74787a #606466 #4e5254 #3e4244 #2e3234` | Charger |
| Callus hide (a darker skin) | `#727e52 #66704a #5a6242 #4e563a #424a32 #363e2a`, crack `#2c3420`, scab `#6a3420 #562818` | Charger's big arm |
| Grey-white shirt | `#bcb8a6 #a8a492 #928e7e #7c786a #666256 #504c44` | Charger |
| Dirty sneaker | `#b4b2a4 #a09e90 #8a887c #74726a #5e5c56 #484640` | Charger |
| Mustard jacket | `#c8b060 #b09a50 #988442 #7e6c36 #645428 #4a3e1c` | Exploder, hat too |
| Dynamite | `#c26a4e #b0503a #98402e #7e3224 #62261c`, paper ends `#d2c49a #bcae84 #a0926c` | Exploder |
| Ember boils | `#e0a060 #c8804a #a8643a #7e4a2c` | Exploder |
| Work canvas trousers | `#7a6e5e #6a5e50 #5a5044 #4a4238 #3c352e #2e2824` | Exploder |
| Navy jacket | `#5a6a8e #4c5a7c #3e4a68 #323c56 #262e44 #1c2232`, reflective strip `#c8c890 #b0b07c #96966a` | Shield |
| Drab trousers | `#827a68 #706a5a #5e594c #4e4a40 #403c34 #322f29` | Shield |
| Black leather boots | `#5e5852 #4e4944 #403c38 #34302d #282523` | Shield |
| Wood | `#a08058 #8a6a46 #735638 #5c442c #463220` | Shield's door, Nest debris |
| Iron / steel / tape | `#a4a49a #8a8a86 #727270 #5a5a58 #444442 #343432` | Shield bands, Charger buckle, Exploder tape |
| Stone rubble | `#9a968a #86827a #726e66 #605c56 #4c4a44 #3a3834` | Nest |
| Plum robe | `#8a7090 #76607c #624e68 #503e56 #3e2e44 #2e2234` | Summoner |
| Brood (shared) | `#c79aa0 #b08590 #98707e #7e5a6a #644656 #4c3444`, wet texel `#e0c4c4` | Summoner's sac, Summon's skin, Nest's pods |

What the ramps taught:

- **Check a new ramp's luminance against the skin's before choosing its base.** Brood sits one step darker than skin at
  the same index (brood[1] `#b08590` 143, skin[2] `#789c5a` 144), so it takes `mottle(base=1)` where skin takes
  `base=2`, or it comes out a dull grey-mauve.
- **Never blend two near-complementary ramps 50/50** (brood and zombie green make grey khaki `#b1af8d`, near bone). Keep
  each material pure and blend small patches, like a bruise.
- **A skin variant needs about 2 ramp steps of lightness AND about 15 degrees of hue off the skin** to separate at a
  distance (one step darker at the same hue was invisible at 115).
- **A ramp has one base that reads as its colour** (mustard only at base 2, `#988442`; at 3 it turned olive). Two parts
  sharing a ramp (hat and jacket) separate by SHAPE, not a one-tone shift.
- **Bare skin on mid-value cloth only where there is a reason** (a hem, a zip gap, round a wound): one rip a face turned
  a mustard jacket into green camo at distance 110.
- **Pods and sacs need a darker rim** (`BROOD[3]` on their sides and bottom), or they melt into a sac of the same tone;
  a sac that uniform can drop its inset panel.

## 4. Features

- **Faces are drawn with a handful of texels**: a brow row a tone or two darker, a 2 x 3 socket with one yellow eye
  texel, two dark nose texels, a dark mouth or a row of teeth. Asymmetry (one eye lower) is enough character.
- **Seams and hems are one texel**: a ragged hem is its bottom row with about half the texels swapped for what is under.
- **Faces never seen** (buried in the next box) can be flat.
- **Eyes go on the rows BELOW a brow box**: a brow box hides what is painted under it.
- **A structure needs a face to read as an enemy**: eyes over a toothed mouth did more for the Nest than any colour.
- **A detail box that bursts through a face paints its footprint onto that face**: a torn ring of dark cloth and rust,
  a scorch just outside. Without it boils were orange cubes stuck on. `face_point(from, to, face, u, v)` in
  `zombie_exploder.py` maps image coordinates to the 3D point and normal, so the box and its ring share numbers.
- **Paired nail heads in a row read as rows of little eyes**: nails go on the iron bands, not at plank ends.
- **Wood grain**: one broken dark line per plank along its LONGER side (the painter's only orientation cue is `w, h`);
  two lines read as bark. End grain light with a dark ring.
- **Depth reads from an inner rim**: a dark rim inside a hood's front face sinks the head into it; gums go on the faces
  looking INTO a mouth's hole (the lower lip's `up`, upper lip's `down`, +X lip's `west`, -X lip's `east`).
- **A painter that varies per box needs the cube's name**: set a module-level `cur` before painting each cube.
- **Seen from behind (north face), +X is on the image's LEFT**: a left-side panel's inner edge is its last column.
- **Bone**: the bone ramp in the usual mottle (no border accents), broken 1-texel ridge lines a tone or two darker down
  the long faces, blood at the joint ends.
- **Bone over a wound goes on near-black, never on blood** (same hue family: ribs vanished into a red cavity). Over
  `MOUTH` 2-4 with a rust rim and skin round it.
- **A one-block bone hand with long dark finger gaps reads as a brush head**: split only the tips with a shallow
  rust-brown gap and lighten the knuckles. A Brute-style hand: blood thickening toward the bottom, the tip row a tone
  darker, no nail colour, more blood on the fingers than the fist.
- **Pustules: sparse, never a symmetric ring.** One per ~70 texels reads "infected"; one per 22 read as measles. A
  1-texel ring reads as a square frame, and with its corners dropped as a PLUS SIGN (a first-aid cross: a health
  pickup). Rims irregular, heavier on one or two sides, outer texels blended ~50% into skin. Pus heads
  `#e6dcb0 #d4c894 #bcae78 #a09260`, lit in one upper texel.
- **Ribs can be pure paint** where a pec or overhang shades them: two rib bars over a dark gap, silhouette untouched.

### A lit mark on stone (the rune stones, 2026-10-19)

A glowing mark on a non-enemy (`runes.py`, Models.md section 12):

- **Stone that carries colour is a cool, muted slate** (`#8a8c96 #767884 #646672 #545660 #44464f #36383f`, base 2), so
  the mark is the only colour on it.
- **Draw a small glyph by hand** (9 x 11 texels as rows of `#` and `.`): rasterised strokes left stray texels and
  lopsided joints. One-texel strokes; a 45-degree line is a staircase of texels touching at corners.
- **A mark stands half a unit proud as boxes**: its face the rune's colour lit toward its core (55% Edge, 45% Core, top
  row half Core), sides the Edge colour. Pure pale Core read washed out.
- **The cut round it is the four texels beside each stroke**, a tone darker with 22% Edge. A stronger spill on all
  eight neighbours blurred it into a muddy halo.
- **Nothing on or near the mark shares its hue** (olive lichen read as the light leaking: it went).
- **The back's mark is the front's mirror**, so it reads the right way from behind.
- **Glow is a mask, not a material**: stroke face 255, its sides 150, the stone 0.
- The coplanar check fails only two faces looking the SAME way in one plane; touching boxes are internal, and a face
  pushed a hair outward into another box is culled.

### Bone and crystal on equipment made from a boss (the Tyrant set, 2026-12-03)

Painted by `Assets/models/Equipment/blocky/make_rex.py` in the armour packs' way (Models.md sections 22 and 36):

- **The field is the boss's own colour** (the T-Rex's bone (232, 212, 172), one lit tone over it, the shade under). A
  field one tone down read tan beside the boss.
- **A plate is quiet**: the bevel, at most one hairline from its top edge and a pit every 48 pixels, broad faces only.
  Cracks three pixels across read as dirt.
- **A crystal is rows, not speckle**: lighter toward its point, darker where set in the bone, left edge lit, right in
  shade, one white pixel at the point. Paint never glows: use an emissive mask, not a lighter green.
- **A window that is really sunk needs no drawn outline**: one darker row under the top and one column against the back
  post is the whole shadow; the pane is flat.
- **One picture for a side several pieces share**: lit and shaded edges from which neighbouring pixel is open
  (`frame`), so a seam between two coplanar boxes draws no line.
- **Two small marks side by side read as eyes** (a nostril and a window of one size): make them differ, or drop one.

### Neon, steel, dark and silk on equipment made from a boss (the Brood set, 2026-12-04)

Painted by `Assets/models/Equipment/blocky/make_brood.py` (Models.md section 37):

- **A thing that glows is flat and bright from every side** (`neon`): one red, a tone lighter facing up, darker facing
  down. Shaded like a crystal, a spike seen end on read as a dark cup.
- **Steel is one tone its whole length** (`steel`): sides round a blade a tone apart by turns, lighter at its point and
  facing up, darker only where set. Rows of tones read as stripes.
- **Wound silk is level lines**, a thread's shadow every third row (`silk`); slanted lines step into bricks at this
  pixel, so the slant is carried by a few modelled turns. Silk is cooler than bone (`#f6f5f1` to `#8b8ea9`).
- **A holder in the colour of what it holds vanishes into it**: the teeth holding the egg are steel, its collar and nest
  a tone of bone off the shell's.
- **Pits and cracks on a cup or bowl read as holes**: plain bevel (`of(BONE, 0)`).
- **A piece facing down is two tones darker by the light rule**: start a cup under something a tone lighter, or brown.
- **A painter that reads where a pixel is on the body takes `abs(x)`** when its piece is mirrored.
- **A sunk red window is flat red and a frame whose inner faces are in their own light** (lid dark, sill light).

### Flat colour on a creature in the bosses' style (the giant skeleton, 2026-12-04)

No paint: `Assets/models/Abilities/GiantSkeleton/skeleton.py` (Models.md section 42) colours every face from one 256
map, a column a material, shade down the column, as the Brute zombie does.

- **Pieces that meet in one plane share one gradient** (`Piece`'s `span`): each block shading over its own height met
  its neighbour in a step that read as a seam.
- **Teeth are their own material, lighter than the bone** (ivory `#f8f1de`, stained toward the root), dark behind
  them. In the jaw's bone they were "plain and boring"; glowing, part of a "dumb" face.
- **An eye is a small light deep in a dark socket**: an ember a third of the socket's width on its dark floor under an
  overhanging brow reads as a stare; a bright rectangle filling it read as a toy. In a slit socket it sits low.
- **A dark piece is a hole only when bone closes round all of it**: dark blocks half a stud behind the face, outlined
  by the neighbours' own corners. A dark brick of its own reads as a black box once the jaw moves.

### Planks, iron and treasure in flat colour (the Wooden Chest, 2026-12-10)

No paint: `Assets/models/Events/WoodenChest/chest.py` (Models.md section 77), the giant skeleton's way (a column a
material, shade down the column).

- **A plank is its own facets**: each bows out 0.06 at its middle, so its lower half looks down and is darker and its
  upper half lighter, and two planks meet in a groove with no line drawn. A barrel lid's staves are its facets, each
  its own tone (the top one lightest), so the joins read as planks.
- **Planks get darker toward the floor** (the body's four stretches run 0.72 to 1.05): one tone the whole wall read as
  a painted box.
- **A chest's metal is its rarity's colour** (Common's grey, cooled a step to stand off warm wood: `#8d97a8`), and
  pieces that are one frame share one gradient (the lid's rim band and the arches standing on it: `span`), or the join
  is a step of tone.
- **Light from inside is a material, not a glow**: the lid's inside is `lining`, the wood as Gold lights it
  (`#dc8a3a`, brightest on the stave over the heap). It faces down while shut, so its ramp starts bright: the look's
  own shade takes a quarter off a face that looks down.
- **A pose is drawn with the rest pose's colours** (`posed`): shading the model again in each pose showed a lit lid
  the baked map does not hold.
- **Gold is two tones**: the heap a deep orange (0.6 to 0.84 down the ramp), the coins on it light, each one of three
  tones by turns so two that touch stay two. A coin's bevel is the rim: it is the one face of it that looks neither up
  nor out, so it takes its own tone with no paint.
- **Only what pays glows** (Gold and Gems in the mask, nothing else), and a preview's bloom is turned down until a
  coin can be counted.
- **A keyhole is a dark piece closed round by its plate** (a six-sided hole over a slot that widens down, the two
  sharing one edge so they never lie over each other).

### Pixels on a model that is not built on the pixel grid (the Wooden Chest's variant, 2026-12-10)

`Assets/models/Events/WoodenChest/chest_pixel.py` (Models.md section 77): a model of flaring, bowed, chamfered blocks
whose colours were a flat map, given the weapons' paint with its shape untouched. Shown, not picked yet.

- **A picture a flat of a block**, not a face: the faces a build cut out of one plane of one block share one picture,
  so no line is drawn where two meet.
- **Its rows run level with its block** (`Picture`: across is the level line of the face in its block's own frame,
  down is down the slope), and the build fails if one does not. Only a face lying dead flat takes the block's x: a lug's
  top tipped 20 degrees took it too and came out slanted.
- **The top row is whole, the last is cut short, and what is cut across is shared by the two ends**, so a face is
  the same left and right (section 1's rule for a fractional size).
- **Every pixel the face touches is painted from the nearest pixel that is in it** (`image`): the mask is "is the
  pixel's middle inside", the rest is filled from it, so a slanted edge has no hole and no neighbour's colour.
- **Edges are counted, not measured** (`over`, `under`, `left`, `right`: how many of its own pixels are beside each
  pixel): "the top row" of a shield or an arch end follows its outline.
- **A tone is where the face looks** (`tone_of`: up, a slope, front and back, the ends, a slope under, down), the top
  row of a face that stands a tone lighter and its bottom row a tone darker. **What looks down out of a lid is never
  the darkest tone**: open, it looks at the player (the lid's rim came out navy).
- **A plate that leans gets no line down its edge** (a staircase of lit pixels on the corner posts): its cut corner
  is the lit edge, one tone up.
- **Grain is few long dashes** (one of 4 to 8 pixels every 19, three rows in four): a dash every 10 read as camouflage,
  and a knot on every plank as dirt (one on some staves, none on the body).
- **A coin's face is sunk inside a lit rim with the mark raised on it**, the mark's shadow a pixel down and right. A
  mark two tones lighter than a light coin is a white blob; the heap under the coins is the deep orange.
- **A Gem is the mid blues with one glint**: the two lightest tones on every facet read as ice.
- **Studs and spikes are lit the same from behind** (`abs` of the normal's front part), or the back's are black.
- Ramps: wood `#f2b876 #dd9a58 #c98048 #b06a3c #955332 #7a402a #5e2f24 #44211d`, iron (Common's grey)
  `#f4f7fc #d5dce8 #b4bece #949fb2 #768096 #5a6279 #42485e #2e3246`, gold
  `#fffbd6 #ffec6e #ffcb2e #f5a218 #d57a12 #a8560f #7a3a10`, the lid's inside lit by the Gold
  `#ffe08c #ffc468 #f0a048 #d47e34 #b05f28 #8a441e #662f18`.

### Depth painted from the model (the Cursed Totem's variant, 2026-12-10)

`Assets/models/Events/CursedTotem/totem_pixel.py` (Models.md section 76): the chest's method on a pole of stacked
rings with pieces carved on it and bone standing out of it. Picked and in the game (2026-12-10).

- **A picture a flat of a PIECE**: every face of a piece in one plane shares one picture, across its blocks, so a wall
  that runs on from one ring of the pole to the next has no lit row across it.
- **Shadows and creases come from the model** (`Picture.shade`): a pixel is a tone down if a point one pixel off its
  face and one or two up the world is inside another piece (the shadow under a lip, a brow, a frame), and a tone down
  if another piece's foot is within a pixel of it (the crease). Only pieces of its own bone: a shadow baked from a
  jaw that drops would stay behind.
- **A wall is a wall on every side** (`tone_of`): walls one tone, cut corners a tone darker, by the piece's own frame;
  only how far a face tips up or down changes its tone. The engine lights the sides; a pole painted darker on two
  sides is wrong from behind.
- **A bar along a path is painted along its own line** (`flanks`): its lit and shaded edges are worked out from the
  bar's width at each pixel. Counted off the picture's outline (`left`, `right`), the diagonal between a tapering
  stretch's two faces and the cut where the next stretch starts were drawn as edges, and a feather came out a
  scribble.
- **Rings across a horn are counted along its whole length**, so they keep their spacing through every bend, and stop
  short of the point.
- **A hollow is lit by what burns in it, in steps, and a small light lights little** (`paint_dark`: the reach is the
  light's own size): flooded evenly, the skull's sockets were red windows and the ember in each was lost.
- **Marks that failed**: a groove cut two pixels round each rune's frame (a maze of stairs), barbs on a feather nine
  pixels wide (camouflage), a glowing crack down the skull's dome (its rows are seen edge on from the front, so a zigzag
  came out as dashes). A mark needs a face that is seen square and is big enough to hold it.
- **A tone up from what looks up is the glint**: wear's light dashes go only on walls, or a dome is flecked white.
- Ramps: stone `#e6d2c8 #bda6a4 #9a838e #7c6878 #665365 #514053 #392b40 #231a2e`, basalt
  `#a898ac #82748c #665972 #50445e #40354e #322840 #231b30 #150f20`, bone
  `#fffdf0 #fbf2da #f2e3c0 #e6d0a8 #d6ba92 #c09d7b #9a7462 #69484d`, the curse
  `#fff3f4 #ffc9d3 #ff8fa8 #ff5580 #f52f66 #cf1356 #9a0a48 #63073a`, a hollow as the curse lights it
  `#b3264f #84183f #5c1135 #3d0d2b #2a0b24`.

### A cut gem in three colours on one mesh (the meteor's crystal, 2026-12-10)

`Assets/models/Events/MeteorCrystal/crystal.py` (Models.md section 78): the totem's method on prisms that are built
once and stood in many clusters. Round 1, not shown in the game yet.

- **A facet is one tone by where it looks, worked out round the prism** (`gem`): the light is over the viewer's left
  shoulder in the prism's own frame, and two sides that touch never share a tone (the darker of a tie goes a tone
  down). A crown's facet is a tone lighter than the side under it; a table is the lightest thing on it.
- **The body is the colour itself, not its light tones**: with the lit sides on tones 1 and 2 the whole cluster
  washed out to white under the halo, and a renderer's own shade turned those pale tones grey. Lit sides start at tone
  3 (the effects' own colour); tones 0 to 2 are for edges, tables, the top of a facet and the glint.
- **Lighter toward its point and darker where it is set, each on a slanted line** (one pixel a row, turned the other
  way on the next facet, so two facets make a chevron): a facet seen through the stone. One bar of shine two pixels
  across on the lit sides; a thin second bar and a bar on every dark side read as stitching.
- **A lit edge down every facet** (its left column two tones up) is what makes a cluster read as cut stone at 60
  studs; its right column a tone down. **One glint a prism**, on the crown facet the light is most on: one on every
  lit facet read as white blobs.
- **A colourway is a ramp, so paint in tones and draw three times** (`pack`): a picture's place on the map is found
  once and its tones drawn there in violet, pink and cyan. The glow map is the same for all three (what glows, by
  tone).
- **Rock is lit by what stands in it** (`paint_rock`): three steps of the crystal's colour out from each foot (1, 2
  and 3 pixels: at 1.5, 3 and 4.6 it was a band round everything). **Under a foot is the stump it leaves**: a dark
  break with a few bright chips and a lit rim, because the game takes prisms off; flooded with the light it was a flat
  violet pool once the prism was mined.
- **A face that is one tone is one pixel of map** (the rock's underside: every corner of it on that pixel).
- **A broken stone's faces fill their pictures only if they are flat walls**: a hull of loose points is all
  triangles, and a triangle's picture is half empty (Models.md 78: 19,000 pixels a rock against 10,000).
- Ramps: violet `#ffffff #dcd0ff #c6a0ff #b06cff #9248f2 #7230d4 #5620aa #3c167e`, pink
  `#ffffff #ffd0f2 #ffa2e6 #ff74da #ea4cc8 #c232b6 #94249c #6a1a7c`, cyan
  `#ffffff #c4f6ff #90e8ff #5cd6ff #36b0f4 #2a88e0 #2a62c4 #2c449c`, the meteor's rock
  `#a59aa0 #857a80 #6a5f66 #544a52 #433a43 #342c35 #272029 #1a151d`.

### Rock cracked round a heart alight, in four colours on one mesh (the meteor, 2026-12-10)

`Assets/models/Events/Meteor/meteor.py` (Models.md section 79): the crystal's method on plates of its rock round a
heart. Uploaded and in the Game place (2026-12-10).

- **A seam glows because its sides do** (the Boulder's rule): one row of dark rock at the skin, then the heart's
  colour a tone hotter every row or two, each line between two tones stepping. Looked into, a seam is alight; the
  skins stay dark.
- **Every side wears ONE picture** (`strip`, `Sheet`): a side is a triangle, rows by depth, and the 72 of them were
  29,818 pixels half empty. One strip of 38 x 44 holds them all, each side's top row its cut's foot. The four maps
  are 256 x 144.
- **What glows is the colour itself** (tone 3), a tone hotter only along the heart's edges: with the pale tones on a
  seam's floor it came out khaki under a renderer's shade (the crystal's lesson again).
- **The heart's light on the rock is two rows of a cut edge by the seam, the upper one broken into dashes**: whole,
  it was a brown frame round every plate.
- **Nothing alight in the middle of a skin**: a small glowing crack on every plate read as a row of lightning
  signs. A skin is quiet: its upper left edge lit, its lower right in shade, a crack, a pit or two (a pit is its
  upper left wall dark and its lower right lit).
- **A cut edge's tone is where it looks in its plate's own frame**, no two that touch the same, the darkest stopped
  at tone 5 (at 6 a plate had a black bar along its lower edge).
- **A map shared by layouts marks nothing a layout owns**: a prism's foot marked on the heart was a dark patch in
  the plain meteor's open pool.
- Ramps: fire `#ffffff #fff2bc #ffd060 #ff9224 #f0641a #d03c10 #962210 #5c1a0e` (tone 3 the effects' own); the
  crystal's three and the meteor's rock are the sub-heading above's.

### Enamel, polished steel, velvet and one crystal alight (the Rare Chest, 2026-12-11)

`Assets/models/Events/RareChest/rare.py` (Models.md section 80): the totem's `Picture` (shadows and creases from the
model) on the Wooden Chest's box, the loot painted by the Wooden Chest's own painters.

- **Two metals, two jobs**: the frame is the rarity's colour as enamel and is quiet (its top row lit, its bottom row
  in shade, steel rivets, nothing else); the fittings are the Wooden Chest's iron worn a tone lighter (polished), and
  carry the marks.
- **A crystal on a frame of its own hue needs the frame deep and a setting of the other metal**: the plate's wall is
  `#5743b4`, the crystal's body `#b06cff` on steel, so the crystal is the light one before any glow.
- **A pattern let into a strap is the frame's colour, two rows**: a lit row and a row in shade (chevrons, each pointing
  up the lid, the two sides meeting in a filled diamond on top). An outline of a diamond read as a letter O.
- **Quilting is one seam a stave**: the seams cross on each stave's middle row and meet the next stave's at its
  edges, a gold pixel where they cross, the swell of each diamond a tone lighter. Brightest on the stave over the heap.
- **No shadow from another bone's piece** (the totem's rule again): the seal's wings lie over the body's band and
  leave with the lid.
- **A crown's facets are toned by their place round it from the light** (`CROWN`: 3 on the one the light is most
  on, then 4, 5, 6 round to the one behind it, 5 there on an eight-sided cut): by how much light each gets, two
  neighbours of an eight-sided cut came out the same tone.
- **A ridge is painted by its two faces, not a line** (`paint_ray`, `paint_feather`, in the looks not picked:
  `RareChest/versions/round2_looks/rare.py`): steel 1 on the face toward the light and 3 on the other, enamel 2 and 5,
  the point itself tone 0. Fanned feathers are then a light stripe on a dark one each, and read as lying over each
  other.
- **A raised rim is one picture round its field** (`paint_rim`, there too: lit where its outline looks up or left, in
  shade where it looks down or right), and the enamel inside it is tone 4, so the crystal on it is the light one.
- **A preview's halo wears the map's own colours** (`views.py`: the colour map times the glow map), so a violet
  crystal and a gold heap each glow their own colour.
- Ramps: walnut `#c9a084 #a88068 #8a6450 #70503f #5a3e33 #46302a #332220 #231718`, the enamel
  `#b9a6ff #8f76f0 #6f58d6 #5743b4 #453592 #352872 #271d55 #1a133a`, velvet as the Gold lights it
  `#ffd9f6 #f0b0f0 #d488e6 #b466d2 #9249b4 #703690 #50266c #36194c`; the steel is the Wooden Chest's iron, the crystal
  the meteor crystal's violet.

### White, navy and hazard on a machine, its lights meshes of their own (the upgrade pod, 2026-12-11)

`Assets/models/Events/UpgradePod/pod.py` (Models.md section 81): the totem's `Picture` on a pod with four sides
alike, its colours the pod of Parts' (`upgradePodPieces.Palette`).

- **A white wall's field is tone 2 of its ramp, not the wall's 3**: at 3 a door was a grey door under any shade. Its
  kick plate is the 3, its top row and left edge a tone up, its foot and right edge a tone down.
- **A big white face is quiet and carries ONE mark**: the upgrade's two arrows in gold (a die's face on the reroll's
  door), a shadow a pixel down and right of it. The rest is what is modelled on it (a window's frame, a bumper) and
  the shadows the model paints under them (`shade`).
- **Hazard is gold with dark bars four pixels across on a slant** (`stripes`), and it goes where a foot or a wheel
  would: a door's bumper, a ramp's two rails and its toe, a fin's foot. Not on the gold band too: one more and it is
  a building site.
- **A light is its own colour in a dark rim with a bright spine, one shape a plate** (`paint_strip`: tone 3 the
  effects' cyan, a spine of tones 2 and 1 up to a white point, a dark notch in its foot so a row of them climbs).
  Rows of two-pixel chevrons across a plate ten pixels wide were a checkerboard.
- **What the game tints is painted in greys** (the `glass` ramp: a door's pane, a bay's screen and pad): the
  appearance's `Color` multiplies the map, so Common's grey is the paint and a rarity is one write. **What the game
  switches is painted lit** (the strips, the lamp): it dims them through `Color` and takes the glow away.
- **What is hot is painted cooled, its heat in the glow map alone** (`tile` and `seam`): dark tiles whose seams
  are the mask's brightest, the tiles themselves a low even glow, so one `EmissiveTint` takes it from white-hot to
  cold and the colour map never changes. The tiles are the meteor's rock (a red-brown ramp read as brick).
- **Tiles are a square grid counted out from the middle**: each course half a tile off the last is a brick wall.
- **A screen behind a card is the light behind the card**: a dark rim, the mark faint on it, a gloss row. A scan
  line every other row, then every fourth, was stripes both times.
- **A ramp's deck is ribs every four rows (a lit row, a dark row), arrows toward the pod, and a clear pixel round
  each arrow** so a rib never touches it.
- **A face that leans in a trapezoid takes no inset frame**: its sides step (this file's rule for a plate that
  leans), so the roof's panel line was a staircase down both edges. It keeps level lines only: a seam under the
  collar, a rivet in each lower corner.
- **An inside is dark plates and one thing alight** (`paint_inside`, round 2): navy two tones under the walls
  outside, a seam every 24 rows, and the power's cyan as a conduit two pixels wide in a dark channel, held by a steel
  bracket every 24 rows. A ring or a rim round something is two pixels on whole-pixel steps: at one, its slanted sides
  are pixels touching at corners.
- Ramps: hull `#ffffff #f8fafd #eef1f7 #dfe4ee #c5ccdb #a6afc4 #858fa9 #666f8c`, navy
  `#9aa6cc #7482ae #56638f #3f4a72 #313a5c #262d49 #1c2138 #131628`, cyan
  `#ffffff #d2fbff #96f2ff #46e2ff #22b4e6 #1c84c0 #1c5c94 #1a3c66`, glass (to be tinted)
  `#ffffff #eef0f4 #d5d9e2 #b4bac8 #8f96a8 #6b7286 #4b5164 #313545`, the lamp
  `#ffffff #fff6c4 #ffe680 #ffcb2e #f5a218 #d57a12 #a8560f #7a3a10`; steel is the Wooden Chest's iron, gold its Gold,
  the tiles the meteor's rock a tone down.

### Ebony, pink enamel, bone and a seam alight (the Epic Chest, 2026-12-11)

`Assets/models/Events/EpicChest/epic.py` (Models.md section 82): the Rare Chest's method on the same box, its fittings
in the Cursed Totem's bone and its crystals the meteor crystal's own prisms and paint (`crystal.py`'s `gem` and
`paint_gem`, the prism's numbers grown to the chest's size and its frame left at 1).

- **A seam alight is a groove whose two cuts are painted, not a strip of light** (`seam_light`; the Boulder's and the
  meteor's rule): each band is cut back to the seam over three rows, the row at the skin the plate a tone DOWN, then
  the crystal's deep tone, then its pale one at the seam. Only one of the two cuts gets the palest row (the body's):
  with both it was a white bar two pixels thick. The band's face along the seam (the body's top round the mouth, the
  lid's underside) carries one lit row on its outer edge, so the open chest keeps its line of light.
- **The lock is a great cut stone in talons of bone** (round 2's pick, `Talons`: `paint_jewel` on the stone,
  the totem's `paint_horn` on the talons, `paint_bone` on the plate). The next four lines are from the bench's skulls
  (`LOCKS`), which the chest does not wear.
- **A hollow of a face is a hollow of the model, and the paint is its dark** (round 2, `hollow`): the skull's sockets
  and its mouth are stretches set back (Models.md 82), painted the socket's dark, darkest in the row under their own
  top edge. Round 1 painted them on a flat face and the lock was sent back.
- **A small crystal lights two pixels of its socket, no more** (`hollow`: a deep tone to 2.1 pixels, a mid one to
  1.1). At the totem's three steps to 3.3 a socket seven pixels across was pink edge to edge: the bright rectangle
  again, and the crystal lost in it.
- **A mark that lies over several faces is painted from the piece's own numbers** (`nose_hole`: the bridge's foot, the
  cheekbones, the muzzle's slope), not stamped on one. Each face's picture is centred on its own width, so the mark
  is an even number of pixels across on one and an odd number on the next: give it widths that step either way. A
  spine in a nose hole five pixels across was two legs.
- **A great stone is never the deep tones** (`paint_jewel`: tones 3 to 5 by where a facet looks, a table of tone 2 with
  the glint): with 6 on its lower facets a stone the size of a mouth went dull, the light of it gone.
- **A brow is lighter than the forehead over it and ends in a dark row**: one tone with the face, it was lost.
- **A second pale material does the Rare Chest's steel's job** (bone on pink and ebony): the frame stays the
  rarity's colour and quiet, the bone carries the shapes. Hinges, lugs and the staple stay steel, a tone apart, so a
  fitting that turns is not mistaken for a bone.
- **A nail beside every band on a dark wood is a sky of stars**: the lid keeps the ones beside its arches only.
- **What looks down out of a claw is never the darkest bone** (`paint_claw`): turned over, its underside read as a
  hole in the foot.
- **A point of crystal is the colour itself with a white tip** (`paint_point`: tones 2 to 5 by where a side looks, tone
  0 on its top pixel), the crystal's lesson on a stud four pixels across.
- Ramps: ebony `#9484a6 #74648a #5a4c70 #453a5a #352c48 #282138 #1c1729 #110e1b`, the enamel (tone 2 is
  `Theme.Palette.Pink`) `#ffa6cf #ff6aae #ff2e8b #d81f76 #b01763 #861250 #5e0d3d #3c0829`, the crystal's rose
  `#ffffff #ffd6ea #ffa3cf #ff6fb5 #f0479c #cc2c84 #9c1c6c #6c1454`, velvet as the Gold lights it
  `#ffe0ec #ffb3cf #f284b0 #d95f96 #b5437c #8c2f62 #651f49 #431433`, a socket as its crystal lights it
  `#c22a70 #8f1c58 #621344 #400e33 #2a0b26`; bone and ivory are the totem's, steel the Wooden Chest's iron.

### Gold, royal enamel, set Gems and a keyhole alight (the Legendary Chest, 2026-12-11)

`Assets/models/Events/LegendaryChest/legend.py` (Models.md section 83): the Rare Chest's method on the same box, every
frame in gold, the walls and the lid in blue enamel, its Gems the heap's own cut and paint.

- **Gold is warm all the way down its ramp, and polished a tone up** (`Picture.gilt`): with a pale second tone
  (`#ffdf70`) and an orange wall (`#e89e22`) a renderer's shade turned the frames khaki. Walls wear tone 2, which is
  `Theme.Palette.Gold` itself.
- **Enamel is a tone a facet and one row of gloss**: a stave's upper edge a tone up, a broken row of light two pixels
  under it, nothing else. Where two panels of a wall meet, a belt of gold three rows tall (lit, plain, in shade).
- **A stone let into a strap is a long pill, four by six**, its upper left pixel the glint. A lozenge five pixels
  across was a first-aid cross (section 4's rule on plus signs again), and the pill with two pixels of shade under it
  was a keyhole.
- **A small Gem set in a band is two pixels a side in the Gem's own ramp** (`jewel`: the steel rivet's stamp), so it
  is alight in the glow map. A row of them every eight pixels reads as a jewelled band at 60 studs.
- **A keyhole alight is painted on its plate in the light's own ramp** (`KEYHOLE`, five by nine: a round hole over a
  slot that widens down): its middle white, its edge the gold of what is inside, round it one pixel of deep light,
  then one of gold a tone down. As blocks a hair proud of the plate it was 22 triangles and no sharper. A well drawn
  round it (a ring a pixel wide on a face fourteen across) was blots.
- **A wall's bow can be paint** (`paint_body`): each panel's upper half a tone lighter than its lower, by the pixel's
  own height. The bow itself was one pixel deep.
- **A sun's rays go only along the axes and the diagonals** (`sunburst`, eight): at sixteen, the ones between were
  scratches. A ray lying along the foot of a rising sun made it a stepped hill, so rays start three pixels up.
- **A picture worked across several faces is drawn from each pixel's own place** (`paint_velvet`: along the lining's
  own corners, so a beam runs on from one stave to the next). The beams start round where the lock lies once the lid
  is up: a second sun in the lining's middle sat half under the lock and was two suns.
- **A beam is a wedge, never a line**: four pixels across at its root, one tone, its last six pixels a tone deeper.
  A lit core inside a darker edge was noise at this size.
- **A foot that runs to a point takes one tone a face** (`paint_foot`): a lit row along a slope's top was a staircase.
- Ramps: gold `#fff3a8 #ffdc4e #ffc13b #f09c14 #cc7410 #a0500e #733610 #4a2210`, enamel
  `#b4d2ff #74a6ff #3f7cf2 #2a5cd6 #2147b0 #1a358c #142666 #0e1944`, velvet as the Gold lights it
  `#dfe8ff #b3c6ff #8aa2f2 #6a80dc #5062be #3c489a #2a3274 #1c2050`, the light in the keyhole
  `#ffffff #fff6c4 #ffe680 #ffcb2e #f5a218 #d57a12 #a8560f #7a3a10`; steel is the Wooden Chest's iron, the Gems and the
  beams' thread its Gem and its Gold.

### Safety yellow, a spiral that turns and tanks that fill (the Gem Drill, 2026-12-11)

`Assets/models/Events/GemDrill/drill.py` (Models.md section 84): the upgrade pod's method on a rig whose parts turn
and slide, its colours the drill of Parts' (`gemDrillPieces.Palette`).

- **Colour says what a part does**: yellow on what works (the housing, the motor, the legs' arms), navy on what
  carries it (the skid, the posts, the gantry, the feet), bright steel on what turns or slides (the string, the bit,
  the rams, the pins, the flywheel), the Gems' cyan in the tanks alone. Hazard goes on navy, never on the yellow (it
  is the same yellow): the skid's walls, the crown, a foot's toe.
- **A spiral on an eight-sided rod is a slant that starts three pixels on at each side** (`paint_string`: `j + i +
  3 * side`, a dark band of 3 in 12 with a lit row under it): the eight sides are 24 pixels round, two turns of 12,
  so the line runs on from side to side and closes. It is what makes a string read as turning, from any side.
- **A cell alight is the light's own colour** (`paint_vein`: tone 3 on its front, 4 and 5 on its sides, one lit
  column for the glass): the game's glow is the map times its mask, so a cell in the pale tones came out white (the
  crystal's lesson a third time). The band between two cells is navy, dark whatever the cell's `Color`.
- **A flash is the paint in the glow map** (`SHINE["yellow"]`, half on every tone): a tint only darkens, so what
  must go white for a frame is lit, its strength 0 the rest of the time.
- **A groove that heats is painted cooled, in a dark warm tone, never near black** (`flute`: `#331a17`): the glow is
  times the map, and a black groove takes a strength of 18 to show (Models.md 18).
- **A mark over a face is drawn after its tones** (`p.mark` writes another ramp's pixels last): a wheel's face marked
  navy all over lost its spokes and hub. Work out each shape's pixels first and mark only what is left.
- **A wheel's own shapes show it turning**: four spokes on the diagonals were an X on a sign; four holes round a hub
  are a flywheel. A yellow weight between two of the holes (so the turn could be read) was sent back as "orange in
  the flywheel": a mark with a job only its maker knows is a paint mistake. A wheel is an odd number of pixels
  across, so its hub has a middle pixel.
- **A band goes round every side of its piece** (the crown's hazard), and **a left and a right piece are one
  painting turned over** (`PAIRED`, `place_mirrors`: the model's shadows fall one way, so two pieces painted each by
  itself are not a mirror pair; the right one's corners go on the left one's place on the map, across reversed).
- **A bolt's head is four pixels across**: a lit ring, a dark middle, its lower and right edge a tone down. At two
  pixels it was a speck with the model's own shadow round it. A pin whose head stands a hair proud is this, painted on
  the lug (`paint_lug`: placed from the pin's own numbers in the lug's frame, not from the picture's middle).
- **A ring's top is painted from the piece's own numbers** (`deck`, `tread`: `p.z` from the hole): counted off the
  picture's outline (`over`), the slanted cuts between a ring's pieces were drawn as edges, a dark line along each.
- **A bit is quiet steel with a few slanted flutes** (2 pixels of 7), its cutting edge the top row of each tier, its
  lips (what looks up) the lightest thing on it: they are the thread from above.
- Ramps: yellow `#fff3b0 #ffdc5e #fbc13a #eca828 #d0861c #aa6418 #7c4514 #522c12` (tone 3 is `Palette.Body`), the
  Gems' light `#ffffff #d2f6ff #96e6ff #50cdff #2aa2ea #2278c8 #1f549c #1b3870` (tone 3 is `Palette.Gem`), a flute
  cooled `#4a2a22 #331a17 #22100f`; navy and glass are the upgrade pod's, steel the Wooden Chest's iron.

### Thirty-three small things at 8 pixels a stud, an icon each (the relics, 2026-12-11)

`Assets/models/Relics/relics.py` on `relickit.py` (Models.md section 85): the totem's `Picture` on props 14 to 23
pixels across, a painter a piece, each relic on a map of its own. Round 3, not shown in the game yet.

- **At this size a face holds ONE mark, drawn by hand** (a grin 7 x 7, the coin's skull, a rune 5 x 8, a cross 3 x 5):
  what was worked out by rule over a face (a zigzag down a horn's side, rings of folds across a wing's skin, chevrons
  over a scale) came out as mould, dither and camouflage, each in turn. A rule is for rows and edges: a lit top row, a
  band at a height, a rim counted off the outline.
- **A flat cut to a shape is lit by its outline** (`sprite`: its upper and left edge a tone up, its lower and right a
  tone down): a boot's side, a fang, a heart's face, a fin. It is a sprite standing in the model.
- **Glass is its own pale ramp with the liquid marked on it by height** (`glass`): the liquid's wall tone under the
  level, a lighter row at its top, one glint column on the walls that face out (`base == 3`), the underside the
  liquid's deep tone. A glint on every facet was stripes.
- **A bullet's shine is one column on the one facet toward the light** (front left: `nl[0] < -0.3 and nl[2] > 0.3`): a
  lit column a facet was a checkerboard round the case.
- **What glows is a ramp of its own with a white heart** (`spark_ramp`: the colour itself on tone 3, white on tone
  0), marked onto a plain material where the glow is paint (a grin, a rune, a bolt in a horn's mouth, eyes), so the
  glow map is alight only there. A faint one (`FAINT`) for what is not the tell: a heart's pulse, sand, a cross.
- **Light on what holds it is marked in the light's deep tones** (a lantern's floor and the inner sides of its posts
  in the wisp's tones 5 and 6, wax under a flame in its tone 1): it is what says the flame is IN the lantern.
- **A fume lies on a rock, never under it** (`p.gap` to the crystals, on faces that do not look down): by distance
  alone the lump's whole underside was alight.
- **A scale is not a gem**: a hexagon with bevels and lit edges all round was an emerald, chevrons of growth over many
  small facets a leaf. It is two flats off a keel (`scute`), a dark rim, one ring of growth inside it, and a keel of
  knobs (a dark pixel every third row down a lit column), matte.
- **A dark animal on a dark slot needs its light parts placed**: the beetle's shell is near black, so the fire is
  where the outline is (a belly wider than the shell all round, the split down its back, its eyes).
- **A thing that is turned over is never darkest underneath** (`tone_for`: what looks down stops at tone 6, a slope
  under at 5): a relic flies and spins.
- Ramps are made round one colour (`tones_of(base, cool, warm)`: the colour is its wall, three tones lighter toward a
  warm hue, four darker toward a cool one) where no kit ramp fits; bone, ivory, wood, steel, gold, the Gems', fire and
  the wisp's cyan are the kits' own.
- **Round 2** (the user's quality pass, Models.md 85): **a mark on a flat that stands is upright on both its sides**
  (`turned`: a coin's skull was on its head on its back, because a flat's rows follow its piece and the way it looks);
  **laces are a lace's row and a dark eyelet at each end of it, every other row**, on the face that looks along the
  foot; **a feather's barbs are one lighter slant in three, a shadow two pixels wide beside the quill, and the frost a
  rim counted off the outer edge only**; **a petal is a dark rib down its middle, light edges, and the heart's own deep
  tone where it is within two pixels of the heart**; **a label or a tag is a pale plate with ONE small mark** (a jar's
  label with a face on it over the liquid's line read as a rabbit: it went); **a bare underside gets a foot ring** (a
  tone down inside a rim a pixel wide), done by the build for any painter that left it one tone.
- **Round 3**: **a flat whose top edge slopes takes no lit row** (the boot's side: a staircase of lit pixels each
  cut to a triangle by the edge read as broken faces; the instep over it is the light), and **a mark by a sloping
  edge keeps only its whole pixels** (`p.over > 0`: a patch's stitches); **a strap laid over a strap is a tone up**
  with its holes the darkest tone; **a name tag is brass with one dark line across its middle**, lit on its upper
  left edge; **stitches are one dashed row a tone down under the top edge** (a row under both edges in a lighter
  tone was battlements on a strap five pixels tall).

### A machine seen from under it: a sole that heats, a gauge in greys, a button in its own red (the Crusher, 2026-12-11)

`Assets/models/Events/Crusher/crusher.py` (Models.md section 86): the Gem Drill's method on a press that hovers 21
studs over the floor, its colours the press of Parts' (`crusherPieces.Palette`). Round 1, not shown in the game yet.

- **What looks down is painted to be looked at** (`paint_hull`'s chin, `paint_plate`'s bevel, `paint_cap`'s underside):
  the kit's tone for a face that looks down is its darkest, and here those faces are the ones a player sees. The chin
  is a wall's tone with its LOWER edge lit; the plate's lower bevel is a tone under its band, not three; the cap's
  underside is the red two tones down, dark only round the stem.
- **A big flat is counted out from the model's middle, in the piece's own numbers** (`grid`): the plate is four
  quarters, each 110 x 110 pixels of its own frame, and a mark is where its two numbers say (a seam at 51 to 54, a
  bolt 4 in from a tile's corner), so four quarters are one picture and the marks meet across the cuts.
- **A sole that heats is tiles and seams** (`sole`; the upgrade pod's shield): sixteen iron tiles, each lit on the two
  edges toward the middle and in shade on the two away from it, a bolt in each corner; the seams four pixels wide in
  the cooled tone, a hotter line down their middle; a steel boss where the seams cross. The seams, the ring round the
  tiles and two rows at the bevel's foot are the glow map, so the plate's `EmissiveStrength` is the whole of its heat.
- **Hazard that runs over a cut is counted from the wall's own middle** (`hazard`): the bars are `(along + row) // 6`
  with `along` the pixel's place from the plate's middle along the picture's row, so they do not break where two
  quarters meet. Six pixels a bar on a band of fourteen: at three they were a grey shimmer at 80 studs.
- **A gauge's cell is glass in greys with its own gaps** (`paint_gauge`): a dark column down each side (two between a
  cell and the next, which no `Color` lights), bars of light every third row, a paler head. One painting for all six.
- **A button is its ramp's own colour all over** (`paint_cap`, the crystal's lesson a fourth time): a drum of tones 3
  and 4, a dome a tone lighter only on its upper course, tone 2 on its top with one glint. With the dome on tones 1
  and 2 the armed button was white and pink. The red ramp's tone 2 is a strong red too (`#ff6456`), not a pink.
- **A stage of a ram is polished and carries a groove every 24 rows** (`paint_sleeve`, `paint_rod`): the grooves go
  into the stage over them one by one, which is how the ram is seen to move. The rod is a tone lighter than the
  sleeve, its glint a column on each wall.
- **A bar on a diagonal of a ring is told so** (`bars`' `diag`, `facet`): each bar is built in its own frame, where
  every bar is a wall, so the kit's cut-corner tone never comes; the painter adds it.
- Ramps: iron `#b0b8ca #8d96ac #6f788f #565e76 #444b61 #353a4e #272b3b #1a1d2a`, red (tone 3 is `Palette.Red`)
  `#ffffff #ffb0a6 #ff6456 #ff3838 #da2032 #aa142a #7a0e24 #4e0a1c`, amber (tone 3 is `Palette.Lamp`)
  `#ffffff #ffeab4 #ffca62 #ffaa28 #e88418 #bc6012 #8a4210 #5c2a0e`, a seam cooled `#4a2a22 #331a17 #22100f`; navy,
  the white, cyan and glass are the upgrade pod's, steel the Wooden Chest's iron, gold its Gold, the bells the meteor's
  rock.

### Stones in three tones round a heart alight, a dark mask and two eyes of gold (the Boulder Run's boulder, 2026-12-11)

`Assets/models/Events/BoulderRun/boulder.py` (Models.md section 87): the meteor's paint on a ball of stones, and the
totem's `Picture` on a mask that rides its front. Round 1, not shown in the game yet.

- **A thing that grows is painted for the size it is seen at most**: 14 pixels a stud as built, because the game
  grows it to 1.8 times that and it is big most of its run. Full grown a pixel is the worn pieces' eighth of a
  stud, half grown the meteor's.
- **A thing that rolls needs marks that go round**: the stones wear three tones of one ramp (`stone_block`'s base,
  2, 3 or 4), and three pools of the heart show where stones are missing. One tone on every stone was a ball with
  lines on it.
- **A face on a rock is another rock**: the mask is the meteor's burnt rock on the Parts boulder's warm greys, apart
  by tone and by hue, so the face reads at 80 studs with no outline. Its brows and its nose are a tone lighter than
  the mask they stand on.
- **What the game heats is painted hot** (the heart, the maw: fire's tone 3, the effects' own): cold is its
  appearance's `Color`, and the glow comes down with it. **What the game reddens is painted gold**: the eyes' rage
  is a `Color` of about (1, 0.36, 0.42), which takes the gold to the Parts boulder's red and cannot be painted in.
- **An eye is the gold itself, hotter toward its middle** (`paint_eye`: tone 4 on its edge, then 3, 2 and 1, one
  glint in its upper left), its sides a tone deeper where they look down or away from the nose.
- **A socket's floor is the mask's own block with its front painted as the dark** (`p.ramp = "pit"`: darkest under
  its top edge, a lighter row along its foot), so the block's back is the mask's back and takes no picture of its
  own.
- **A maw is the heart in the lip's shadow** (`paint_maw`: three stepped lines down from the lip, tones 6, 5 and 4,
  then the fire with long dashes a tone cooler and a tone hotter).
- **The back of a thing held over a fire is dark with the fire on it** (`paint_mask`: tone 5 and dashes of the
  heart's light, `masklit`): it shows from behind and from over it.
- **A left and a right piece are one painting turned over** (`mirrored`, `place_mirrors`, the Gem Drill's): 52 of
  its pictures are a twin's.
- Ramps: stone `#e2d8c9 #c2b7a7 #a2978a #857b72 #6c635d #554d4b #3e383a #2a2529`, a socket
  `#33252a #261b21 #1a1318 #110c11 #0a070a`; the mask is the meteor's rock, the heart its fire, the eyes the upgrade
  pod's lamp, the fangs the totem's ivory.

### A great stone alight, conduits that run on from piece to piece, olive and brass on a gun (the Crystal Siege, 2026-12-11)

`Assets/models/Events/CrystalSiege/siege_paint.py` (Models.md section 88): the Gem
Drill's method on two models from one generator, the gem painted by the meteor crystal's `paint_gem`.

- **A great stone has a ramp of its own, whose dark tones stay bright and turn toward the sea** (`gem`, beside the
  lights' `teal`): with the lights' ramp on it (dark tones `#16a89c`, `#0e7a82`) a stone 13 studs tall was jade in
  Blockbench's shade. Its sides are tones 3 to 5 only, a crown's facet a tone up, a lower point's a tone down.
- **A stone with a point under it is painted from its lower shoulder up** (`pav`): the slanted lines of a side are
  measured over the body alone, and a lower point's facet is lighter toward its tip (the well lights it from under).
- **A line of light is measured in studs from its piece's own middle line** (`conduit`, `off_mid`): three pixels on a
  face an odd number across (a bright one between two deep), two bright ones on an even one. So it runs on from a
  wall over a bevel, across a top and up the next piece with no step, and every bar of a ring carries it upright in
  its own picture: eight conduits round a dais and none of them a staircase on a diagonal.
- **A ring's rim is counted to the picture's own pixels** (`out[p.mask].max()`): counted to the rectangle's corner,
  the brass ring of an eight-sided face was outside the face and nothing was drawn.
- **An eight-sided plate of one bright colour is a road sign** (the drum's face in brass all over): a brass ring two
  pixels wide on the drum's own olive, four dark holes and a brass hub. The holes going round show it turning (the
  Gem Drill's flywheel).
- **A lit arrow is the light's own colour** (`paint_fill`: tone 3, a spine of tone 2, a tip of tone 1): with a spine
  of tones 1 and 0 the claws' arrows were white pills (the lesson a fifth time).
- **Dashes round a ring are counted along the bar, the same on its top and on its wall** (`paint_collar`), so they
  meet over the edge; as the ring turns they are what goes round.
- **A rod's eight sides are toned round it** (`facet`): light on top and on the side the light is on, dark under;
  its bands and slots are placed by the rod's own length in studs, so they close round it.
- **Stone beside steel is courses**: one joint along a wall and upright joints half a block off over and under it.
  A wall's ONE mark is the siege's diamond, eleven pixels tall in a sunk dark panel; the shield's apron wears it too.
- **An underside that is seen is plates and the same conduits** (`paint_foot_bar`, the pad's `under`): the crystal
  falls from the sky, and one dark face under it was a hole in the picture.
- **Three maps, one mesh** (`pack_ways`, the meteor crystal's rule): the crystal's hurt and prize maps are the same
  pictures drawn again where they are in another ramp, so the game changes its colour by changing its appearance
  (a `Color` on a teal map only darkens it).
- Ramps: slate `#c3c6d6 #9ea2b8 #7c8098 #5f637c #4b4e66 #3a3c52 #2a2b3d #1b1c2a`, olive (tone 5 is
  `Palette.Olive`) `#e2efb0 #bcd27e #96b162 #77924f #5d7443 #485a38 #35432e #232c22`, the lights' teal (tone 3 is
  `SiegeCore.COLOR`) `#ffffff #c8fff0 #8cffdc #3cffcd #22d6b4 #16a89c #0e7a82 #0c5266`, the stone
  `#ffffff #c8fff0 #8cffdc #3cffcd #2ae6c8 #1cc4bc #14a0a8 #0e7a8e`, hurt (tone 3 is `Palette.Hurt`)
  `#ffffff #ffd6cf #ff9c8f #ff4646 #e22c40 #b21c40 #7e143c #521034`, rubber
  `#6a6c7c #50525f #3c3e4a #2c2e38 #20212a #17181f #101116 #0a0a0e`; navy and glass are the upgrade pod's, steel
  the Wooden Chest's iron, brass its Gold, the prize's gold the pod's lamp, a brake's vent the drill's flute.

### Dark iron that heats, lamps in their own red, a rope and a spark (the Hot Potato's bomb, 2026-12-11)

`Assets/models/Events/HotPotato/potato.py` (Models.md section 89): the Gem Drill's method on a bomb 24 pixels across
that tumbles and is seen from every side, its colours the bomb of Parts' (`potatoPieces.Palette`). Round 1, not shown
in the game yet.

- **A dark blue iron lit red comes out pink**: the glow is the map times its mask times the tint, ADDED to the map,
  and the map's blue is still under it (the shell's upper plates at 5 times a red tint were `#d4828d`). **Its heat is
  its appearance's `Color` first** (`(1, 0.42, 0.36)`: a `Color` only darkens, and here it takes the blue out), then
  the glow on that: a red ball. White-hot, the `Color` goes back up and the strength with it. So what heats is a mesh
  of its own, or the steel on it turns red too.
- **What heats first is vents and seams, and both are level lines** (`paint_shell`): a dome's plates lean in
  trapezoids, so a seam down their edges would be a staircase (the upgrade pod's rule). Two slits four pixels wide on
  each diagonal plate by the cage, and one row where a dome's two stretches meet, in the cooled tone (`#3c1c18`, the
  glow map's brightest); the iron is in the map at 0.3, low and even.
- **Eight sides read round because the kit's cut-corner tone falls on every other one**: the axes' plates and the
  diagonals' are a tone apart with no paint. A plate carries its upper row lit and nothing else.
- **ONE mark on the whole ball** (a skull 5 x 4 in the steel's pale tone, on the front plate over the belt): it gives
  a thing with eight sides alike a front. Rivets on the cage's posts were left out: two flanking each corner would be
  a row of little eyes between the lamps.
- **A lamp is the alarm's own red on its face AND its upper bevel** (`paint_lamp`: tone 3, its lower row and its
  sides deeper, one glint): with the bevel on tone 2 every lit lamp had a white lid (the crystal's lesson a fifth
  time). The dark rim round it is the model's own crease (`shade`), not paint.
- **A rope's twist is a slant a tone down every third pixel, counted along its whole length** (`paint_rope`: the
  pixel's place along the rope plus its column, so the line runs on over every bend). Two tones down it was a
  checkerboard. Its last five pixels are char in two steps, the very last an ember (the glow map's).
- **A spark is the fire's own yellow all over** (`paint_heart`, `paint_ray`: tone 2, a tone hotter only on the face
  the light is most on; a ray yellow at its root, orange down it, deeper at its point): on the pale tones it was
  khaki under Blockbench's own shade.
- **What looks down out of a thing that tumbles stops two tones short of the darkest** (the lower dome: 4 and 5, its
  foot 6 with a steel ring and its bolt for a filling plug).
- Ramps: iron `#a2a8c4 #767c9c #555a78 #3c405a #2e3148 #232538 #191a2a #10111c` (`Palette.Ball` is its tone 5),
  the alarm (tone 3 is `Palette.BeltLit`) `#ffffff #ffb0a6 #ff6456 #ff3428 #d81e22 #a81224 #780c22 #4c0a1c`, rope
  (tone 3 is `Palette.Fuse`) `#fff0cc #f2d9a4 #e4c48c #d6b078 #b98e5c #96704a #70503a #4c352c`, char
  `#5a4a48 #3e3234 #2a2226 #1a1518`, a vent cooled `#5a2c22 #3c1c18 #281210`; steel is the Wooden Chest's iron, brass
  its Gold, the spark the meteor's fire (tone 2 is `Palette.Spark`).

### A boss that is a Blender mesh, painted where it is (the Spider Queen's variant, 2026-12-12)

`Assets/models/Bosses/Spider/pixel/spider_pixel.py`, run inside Blender on `Spider.blend` (never saved): the totem's
method on a mesh that has no generator, no blocks and no grid. It adds a second UV map (`Pixel`) and writes the maps
and `SpiderPixel.blend`; the surface, bones, weights and material slots are the file's, less the triangles that
show nothing (`lean.py`, below). **The `full` look picked, uploaded and in the game (2026-12-12): Models.md
section 16 has the pipeline.**
`views.py` and `sheet.py` draw it beside the flat one (`preview/pixel/`), `density.py` measures it (7.98 a stud; the
game draws her at the file's size), `turn.py` films her turning.

- **A flat is the faces of one rigid piece that turn under 16 degrees from each other** and share one picture laid on
  their mean plane (under 4% stretch), so a gently bent plate has no line across it: 1,422 faces a side are 771
  pictures (822 once every quad is cut where Blender draws it), 61,000 pixels touched, a 256 x 264 map. The Mirror
  shares every picture, so left and right are mirrored in paint.
- **Only a flat's OUTLINE votes for which way its rows run**: with the edges between its own faces voting (the
  diagonals quads are cut along), plates' rows turned off their rims into saw teeth.
- **The map is packed by the pixels each face touches, not by its box** (`pack`): half the pictures are triangles,
  and a box each left the map 46% full (512 x 208); by touched pixels it is 89% full (256 x 264, 37% smaller). A
  face touches the pixels whose middle it covers AND every pixel an edge of it crosses, walked a tenth of a pixel at
  a time: counted on a sample grid, long thin triangles slipped between the samples and drew their neighbour's
  colours (found by rendering both packings and counting pixels that differ: 32, then 0).
- **Rows follow the flat's OWN edges** (the direction most of its edges' length runs, or square to it; `own_down`).
  Level with the world, a plate tipped in the world had every rim a staircase and its eye a zigzag. A leg bar whose
  edges run within 15 degrees of its bone's line keeps the line, so its growth rings meet from face to face.
- **A flat on the middle line is square to that line and starts on a whole pixel there**, or its mirrored half does
  not carry its rows on.
- **Edges are lit by what they are, not by the picture's outline**: a ridge (the two faces turn over 22 degrees)
  that looks at the light is a lit row, one that looks away a dark one, a crease is dark; an edge between two faces of
  one bent plate is nothing. The light is above, outside and in front, the same on both halves.
- **Depth is read with a BVH of both halves**: a tone down within a pixel of another piece, and under whatever a
  short ray toward the light hits. A ray never counts the flats next door (a ridge is not a roof: blades and every
  down-tipped face were dark until it did not).
- **What burns lights what faces it, by how big the fire is** (`PICKED`, the user's, 2026-12-12, from
  `preview/pixel/glow_on_bone.png`): the core in three steps out to 9 pixels (the ribs' inner faces), a spike one
  faint step on the pixels against it **and only on the flat it stands on** (`STANDS`, found by a ray down the
  spike: on the wall beside it the glow was a strip one or two pixels tall cut at the edge, "their glow go into
  other face instead of only the face where the crystal is"), **an eye nothing, so it stays sharp**. Close up, red
  on the bone beside a small fire read as the red bleeding off its shape ("its on purpose to make the red of the
  eyes go onto the bone?"):
  each face tints on its own grid and is cut at its edge, so a glow comes out as pink squares.
- **The neon keeps the game's red at tone 3 over most of it**: a ramp that ran to yellow made the spikes candy corn
  and the core a lava lamp, and bands by distance to the ribs read as blobs. The core is cut as a gem (a tone a
  facet, ridges lit, deep under the ribs, a spark here and there); an eye is the red with a dark row under its brow,
  a hot line and a shine (a dark rim all round ate a slit four pixels tall). **The shine is one white pixel with a
  pale one beside it, in the corner nearest the light, a pixel in from the rim, on one face of the eye only, and
  the hot line stops short of it**: two white pixels on the middle line "seems like a pupil rather than a little
  shine", and on the rim itself it read as a chip of bone.
- **A blade is near white whichever way it looks** (tone 1 or 2), with a fuller, a white edge and a dark foot: toned
  by where its faces look, as bone is, it was blue-grey and dirty beside the game's.
- **No wear on what looks down**: dashes on a dark belly read as camouflage.
- **A quad bent across its diagonal is cut along it in the copy** (39 of them over 12 degrees; `lean.py` now cuts
  every quad along the diagonal Blender draws it with, read off its loop triangles), so each half has its own
  picture. **Where another piece's face lies in
  the same plane** (her plates are stacked so: 448 pixels) both are left the one plain tone, as the flat model has
  them, or which paint shows would change from screen pixel to screen pixel.
- **Saw teeth on a face seen edge on are a stepped boundary foreshortened**, not a fault of the map: measure the
  stretch of every face (map edge over mesh edge) before hunting one; here only eight faces of no area had any.
- **A preview draws a glowing pixel in its own colour and lets it light nothing** (`views.py`): Neon throws no light
  in Roblox, and an emission added over the lit colour turned the red orange.
- Ramps: bone is the totem's; steel `#ffffff #eef2f8 #d5dce8 #b4bece #949fb2 #768096 #5a6279 #42485e`; neon (tone 3
  is the game's) `#fff0dc #ffb07a #ff6e42 #ff3a2a #dc1f2c #ad132e #7a0c2c #4f0828`; dark
  `#55476a #3f3352 #2e253d #211a2e #171121 #0f0a17 #09060f #050309`.
- **Before and after as the game draws her** (`python3 Assets/models/Bosses/Spider/pixel/game_views.py`, into
  `preview/pixel/game/`, no text on them): `export_local.py` writes `Spider.blend`'s four parts (`-- flat`) and the
  painted one as ONE mesh with the maps scaled up 8 times by nearest, `build_local.luau` the flat model (the place's
  looks) and the painted one, and ror draws both on the Baseplate map's ground under `game.project.json`'s Lighting.
  The project leaves `ClockTime` (14.5) and
  the DepthOfField (off) to the place: a place built from it alone blurs everything past 10 studs.
- **The glow mask is tinted the fire's own red** (`EmissiveTint` 255, 58, 42, strength 1): tinted white, the map's
  light tones burn and clip to yellow under the game's lighting (the spikes' points candy corn again); at strength 4
  the tones run together.
- The looks that were offered (`SPIDER_LOOK`): `plain` (edges and depth only), `full` (picked), `ember` (the fire
  shows through cracks in the plates round it); `preview/pixel/looks_*.png` (from before the glow picks).

**What was optimized, and what could not be** (2026-12-12, "optimize anything you can, bones, model, etc."):

- **The mesh, with nothing seen changed** (`lean.py`, 5,108 triangles to 4,744): faces no pose can show (covered
  from every side by drawn faces of the SAME rigid piece, so in her death too; a face covered by another bone's
  piece stays: 70 a side on the 49-bone rig, whose merged pieces cover more of each other, 20 on the 70), slivers
  of no area (7), and triangles in one plane joined (105; within 0.1 degrees). Her shape
  is already boxes of two triangles a face: a deeper cut changes facets.
- **`lean_check.py` is the proof, and it failed three times first**: 30,000 rays at each bone's piece alone, before
  and after, must land on the same place on a face that looks the same way (900,000 rays at the 49-bone rig's 30
  pieces, none differ, the farthest apart 0.011 studs). What it caught: (1) joining by a QUAD's normal joins bent
  quads, which are then cut along other lines (cut every quad first, join triangles); (2)
  `bmesh.utils.face_split` leaves both halves the quad's normal until `normal_update()`, so every cut quad joined
  again; (3) at 0.25 degrees faces a degree apart
  joined. A looser cover test (9 looks a face) called 200 triangles hidden; the strict one (28 looks a triangle,
  asked again with the hidden ones gone) 20.
- **Two faces lying on each other back to back fool a BVH ray** (it returns either, and stepping past the wrong one
  loses the right one): the check tests every ray against every triangle in numpy instead.
- **One part where there were four**: the game's four parts exist because a part has one material (Neon, Metal);
  painted, colour and glow are in the map, so one skinned MeshPart draws her (three draws and three SkinJoint welds
  fewer). For the real export: cut to triangles in Blender first, so the importer never picks a bent quad's diagonal.
- **Bones: 70 cut to 49** (`cut_bones.py`, the user's pick: "go with 49"; the game's rig has `Victim` too, which
  stays: 71 to 50). The first answer, "no bone can go", only held with no clip or code touched ("are you sure we
  need every one of them? If you take out bones you just need to fix the animations"). What settled it was how far
  her surface moves, clip by clip, if a group is carried by its parent (`preview/pixel/bones/*.png`, each cut at
  its worst frame, now on the left). Gone: the 8 `Tip` (no skin, no clip keys them), `ThoraxRib1-3` and
  `AbdomenRib1-2` (still in every clip but her Death), the 8 `Metatarsus` (still in 13 of 22 clips and in the walk,
  whose lower leg is solved rigid). Kept: `Spine1-8` (each a back plate 3 to 5 studs wide: they fan 0.5 to 0.9
  studs on a landing), the fangs and the tail.
- **The blade takes the metatarsus's turn**: where a clip bent the metatarsus, the tarsus's new turn is the
  metatarsus's then its own, about its own pivot, so the leg curls at one joint by as much as it did at two (the
  blade ends 1.2 to 1.8 studs from where it was in the four Brood clips, the Intro and PounceAir, 0.45 in WebStorm,
  0.12 in ExecuteEscape; no blade near the floor moves).
- **Her Death is settled again for the ten pieces that grew** (`settle_death`): each bone's piece was dropped on the
  floor alone, so a bar or a rib carried by another piece ended through the floor (1.8 and 0.76 studs). The eight
  tibia pieces and the two cores are dropped again as what they are now, from where and how fast the clip has them
  at its `Down` marker, with `anim/spider_death.py`'s own step; every other piece is kept exactly where it was (its
  curves worked out again under its moved parent); a blade is eased over 8 frames from its leg's end to where it
  flew, held off the floor on the way (one dipped 0.16).
- **`cut_check.py` is the measure**: every piece on every other frame of all 22 clips, the 70-bone rig against the
  49: 0.000 studs for every piece that was not cut; in her Death the blades end where they did, nothing is under
  the floor, the last quarter second is still. It also taught: **five of her clips are not actions in
  `Spider.blend`** (`BroodWeb`, `ExecuteEscape`, `ExecuteKill`, `ExecuteStalk`, `WebStorm` are baked by
  `anim/spider_clips.py` when exported), and three of them bend a metatarsus, so the cut bakes them first
  (`bake_missing`); and **a bone an action does not key keeps the last action's pose** when clips are stepped one
  after another (reset every pose bone between them, or one clip's numbers show up under the next one's name).
- **In the game since 2026-12-12** ("Upload"): the rig, all 23 clips (the untouched ones too, so no clip carries
  tracks for bones that are gone) and the two maps are new assets (`pixel/fbx/ids.json`); `Spider.blend` stays the
  70-bone source. `spiderLegs` walks a four-joint leg and `spiderLegs.BladePoint` gives a blade's point as a spot
  on its `Tarsus`; `BossController`'s and `BossIntroController`'s bone lookups ask it first, so the 25 places that
  read `Tip1_L` did not change. Played in Studio by probe: 50 bones, one part, no blank mesh; the Intro, seven forced
  moves, the Brood's four clips, the Death and the execution's five clips each at its length; blades on the floor
  between moves; no script error. **Before the upload, `fbx_check.py` proved the file was the take the game played**
  (the 23 uploaded FBXs against the file's actions: 0.0000 studs), and the new export against the cut file the same.
  Not seen by eye in the game (the MCP's screen capture draws the HUD over a black world): the user's to judge.
- **`fbx_check.py -- pixel/fbx bake cut` on a copy of `Spider.blend` is the regression check for the tools**: the
  uploaded set against what they make today (0.0000 studs over the 23 clips after the tools were tidied). Her
  Death's ten pieces are dropped again as the LEAN mesh's points (their middle and spread), so lean runs before the
  cut there as in `spider_pixel.py`: cut on the full mesh, the Death came out 0.58 studs different.
- **An export scaled a hundredth comes back into Blender a hundred times smaller**, with the same numbers inside:
  compare an FBX's rig with its source in each rig's own space, never the world's, and keep leaf bones on import
  (`ignore_leaf_bones=False`, or the fangs and every chain's last bone are missing).
- **A server call through the MCP that requires a service hangs** (it gets a copy of the module): a probe that
  drives the run is a Script made in Edit mode, which requires the real services. A lone player is down by 45 s and
  the run restarts under a boss brought then: make the player unhurt first (`CharacterService.ToggleGod`).
- **What a bone costs**: about 0.1 us a frame through the Animator on the PC of `performance/12` (all 70: about 8
  us of a 16,667 us frame), and one mesh over 50 to 64 bones may sit on the slower plateau `performance/11` found
  (cause untested). Every vertex is on one bone already. A cut is tidiness, not frame rate.
- `film_cut.py` films the refitted clips, 70 bones on the left and 49 on the right (`preview/pixel/bones/*.mp4`).

### A boss delivered as two meshes with both halves, painted the same way (the Skeleton T-Rex's variant, 2026-12-12)

`Assets/models/Bosses/TRex/pixel/trex_pixel.py`, run in Blender on `TRex.blend` (never saved): the Spider Queen's
method and her picked `full` look, asked for as "the TRex with a pixelated texture just like we've done with the
Spider Queen ... the most satisfying and juicier it can be". It writes `tex/TRexPixel_color.png`, `_emissive.png` and
`TRexPixel.blend`. **Shown 2026-12-12 ("Good"); in the game since the same day ("Go on, do it"), on 26 bones.** `views.py` draws it close up in
Blender (`preview/pixel/renders/`), `game_views.py` before and after in ror under the game's Lighting with no text
(`preview/pixel/game/`), `turn.py` films it turning with its Idle (`preview/pixel/turn.mp4`), `density.py` measures it.

- **8 a stud is counted as the game draws it**: `Models.Enemies.TRex` is `ScaleTo`'d 1.25 (read from the Game place),
  so the file is painted at 10 a unit; `density.py` reads 7.98 a stud in the game. 658 pictures, 94,400 pixels
  touched, a 256 x 408 map (90% full), 40 colours.
- **The delivered meshes' corners are split face by face, so nothing shares an edge until they are welded**
  (`body.py`): `Bone` and `Neon` are joined and corners at the same place WITH THE SAME WEIGHTS become one (6,967 to
  2,168). Only then can a flat, a ridge and a crease be told apart. Pieces are split by material after the weld: a
  tooth welded to the skull was read as bone.
- **A mesh with both halves and no Mirror shares its pictures by looking each right face's twin up**: the left flat
  its mirror image lies on. Looked up from a point ON the face (the middle of its biggest triangle; a joined face's
  own middle can lie outside it) and up to 0.08 off the left's surface (the hand claws' bent quads are cut along
  different diagonals on the two sides). All 807 right faces found one. **The model is mirrored about two planes**:
  the body about x = 0.4623 and the head and jaw about 0.3466 (measured: every corner has its twin within 0.002; the
  rig's middle is 0). A picture that crosses the middle is laid square to it with the line on a pixel's edge and its
  right half copied from its left.
- **No crack on a face that touches the middle**: its mirror makes it a pair, and two on the snout's front read as
  crossed-out eyes.
- **Growth rings only round a narrow bar** (14 pixels or less, rows square to its line): across a thigh they read as
  the seams of planks, and on a shank whose rows do not follow its line they were diagonal stripes.
- **The green is cut as crystal** (`paint_crystal`: 16 teeth, 10 claws, 27 fins): a tone a facet by how it meets the
  light, two tones deeper at its foot, white hot at its point, a vein of light up a fin's broad face. **Its bands
  are counted along the picture's own rows or columns** (`along_crystal`), whichever its line runs nearer: counted
  along the line itself, which lies cornerwise on a claw's side, every band was a staircase and a claw a striped
  sweet. **A lit edge that runs cornerwise is one pixel thin** (reach 0.6): at a full pixel it is a staircase two
  thick.
- **The eye is a socket and a pupil, two pieces of the model**: the socket the game's green, dark under its brow,
  embers at its foot, and a dark ring painted on it round where the pupil floats in front (found with a BVH of the
  pupil), so the pupil reads from a match's distance; the pupil the hottest tone with one white pixel in the corner
  nearest the light (the Spider's rule). The core in the ribs is the Spider's gem; the mouth goes dark down the
  throat.
- **What burns lights the bone by its size, as picked on the Spider**: the core and the mouth in three steps, a
  tooth, claw or fin one faint step on the flat it stands on, the eye nothing. **A crease inside the glow is not
  darkened**: deep tones under the green read as dirt on the ribs.
- **The glow mask falls with the tone** (1 for the three lightest, down to 0.16): burning every tone alike, the core
  came out one flat green under the game's lighting. In the game side by side with today's Neon: `EmissiveTint`
  62, 196, 98 at strength 1.5 (1 is duller than the Neon, 2 starts to flatten; `TREX_GLOW="<strength> <r,g,b>"`).
- Ramps: bone is the Spider's; crystal (tone 3 is the game's 40, 127, 71, lime as it lightens, teal as it darkens)
  `#f4ffd8 #b4f582 #62cf62 #287f47 #1c6645 #144e40 #0d3836 #08252b`.

**What was optimized** (`lean.py`, proved by `lean_check.py`): 3,706 triangles to 2,986 with nothing seen changed
(270 faces no pose can show, 450 from flat faces joined), and one part where there were two (one draw, no SkinJoint).

- **Only what one bone holds whole is tested or joined**: a face with a corner two bones share bends, so it is never
  called covered, never covers, and its edges are never dissolved (24 such faces in the bone, 88 in the crystal).
- **The grid of looks out from a face is not enough**: two faces under the tail's tip passed it and are seen in a
  strip 0.03 wide along their rims. `seen_from_outside` asks again: 4,000 rays at each face that passed, half aimed
  at its rims, and a face one of them reaches first stays.
- **The proof is 5.6 million rays** (200,000 at each of 28 pieces, `TREX_RAYS=200000`): none lands on the T-Rex in
  one and past it in the other, the farthest apart two landings are is 0.018 units, and 4 land on the same spot of an
  edge and are answered by its other face (which face answers a ray along a ridge changes with how a flat face is
  cut; counted apart).
- **A scratch folder holding a file named like a module of Python's breaks every script run from it** (my own
  `inspect.py` there made PIL fail with "cannot identify image file"): run from the repo's root.

**Bones: 30 cut to 26** (2026-12-12, "see if you can reduce the bones just like we made it with the spider queen
model", then, from the films of 28, 26 and 25, "Go with 26"; `cut_bones.py`, built into `TRexPixel.blend`; the
game's rig has `Victim` too, which stays: 31 to 27). His rig was built lean: only two bones come free, where her 70
held 21 that barely moved.

- **What each bone is worth was measured first** (`bone_cost.py`): how far its own piece moves, clip by clip over
  all 28 clips (the three execution clips are baked first: they are not actions in the file), if it is carried by
  its parent or its one child. **Measured against the stance, not the rest**: the wrist and the neck's last joint
  are held a little bent in every clip, so against the rest they read 0.1 to 0.25 studs "moving" in all 28, and
  0.00 in 22 and in 13 once the piece rides as the stance holds it.
- **`FootL/R` go (28).** They hold no skin (a joint between the shank and the toe's slab). **The toe takes
  the foot's turn**: its new curve is the foot's then its own, about its own pivot, so nothing drawn moves (0.000
  studs in all 28 clips, his Death too), and the game reads `ToeL/R` only. Free.
- **`HandL/R` go (26, the pick).** The palm becomes part of the forearm's piece AS THE STANCE HOLDS IT
  (its vertices are moved there). Lost: the wrist's own flex in the Idle (0.39 studs at the palm's end), the Intro
  (0.38) and the Summon (0.79). **The claws stay on the palm's end, turned as they were** (`ATTACHED`; they end
  0.34, 0.33 and 0.69 studs from where they were in those three clips): kept exactly where the 30-bone rig had
  them, they came 0.8 studs off the palm in the Summon, and `cut_check.py` read that as "the claws are exact". A
  piece that hangs from a carried piece goes with it; only the film showed it.
- **25 (filmed, not picked): `Neck3` would go too.** Its vertebra joins `Neck2`'s, which is turned each frame to fit
  both as well as one piece can (half the error of riding as it is); the head stays exactly where it was. Lost: the
  neck's last bend, 0.2 to 0.5 studs on a vertebra 4 studs tall in 14 clips (the Chomp 0.21, the turns up to 0.26,
  ExecuteKill 0.50). The game names `Neck3` in three places (`BossController`'s hurt, `BossIntroController`,
  `Execution`'s `NECK`), which would change with it.
- **Everything else is worth a stud or more in most clips** (the tail's joints 2 to 6, the legs' 2 to 5, the jaw 1
  to 7, the elbow up to 2.4, the claws' clench up to 3.3), and the belly, hips and chest share blended skin.
- **His Death is settled again for a piece that grew** (26 and 25): a forearm with its palm, the two vertebrae as
  one, dropped from where and how fast the clip has them at `Down` with `anim/trex_clips.py`'s own step; a claw is
  eased over 8 frames from the palm's end to its own flight. His sim has no rest: the delivered Death still moves
  0.4 studs in its last quarter second, so the check asks only that the cut one is no worse.
- **Only the bones whose parent or host changed are written again**: every clip is read as world matrices, the cut
  bones' children are worked out under their new parent, and every other curve is left exactly as it is.
  `cut_check.py -- 28|26|25` places every vertex by Blender's own deform on every other frame of all 28 clips,
  before and after: every piece that was not cut 0.000 studs in all three.
- `film_cut.py` lays 30 bones (left) beside a cut (right), no text: `preview/pixel/bones/ArmsIdle_26.mp4`,
  `ArmsSummon_26.mp4`, `Death_26.mp4`, `NeckChomp_25.mp4`, `NeckExecuteKill_25.mp4`, `NeckTurn_25.mp4`,
  `Death_25.mp4`. `TREX_BONES=30|28|25` on the painter writes `TRexPixelBones<n>.blend` (`TRexPixelBones30.blend`
  is kept: `cut_check.py` and the films start from it).
- **The lean pass was not run again on the grown pieces**: with the palm on the forearm 4 more triangles are never
  seen (2 a side), and taking them would need `lean_check.py` taught the merged piece. Left.
- **In the game since 2026-12-12** ("Go on, do it"): `export_game.py` (ONE mesh `Bone`, cut to triangles, one plain
  material, the `Victim` sliver), `upload.py --go` (the rig, all 28 clips and the two maps: `pixel/fbx/ids.json`,
  Assets/README.md; `ExecuteStalk` whole, then cut to its neck, head and jaw by `anim/stalk_rbxm.luau` and uploaded
  again), `place_build.py game lobby afk` (one painted part, white SmoothPlastic under the SurfaceAppearance at
  strength 1.5 tinted 62, 196, 98, `ScaleTo` 1.25, `Root` over the origin, the 28 clips pointed), all three places
  saved. No game code changed: nothing names a foot or a hand bone, a second part or a `SkinJoint`.
- **Before the upload, `fbx_check.py` proved the file was the take the game played**, and it read 0.5 to 37 studs
  off in 25 clips first. **Blender's importer CONNECTS a bone to its parent where the parent has that one child**
  (`Hips` to `Root` in every FBX written before the rig had `Victim`), and a connected bone ignores its location
  curves, so the hips stood at rest through each clip. Un-connect every bone after an import (`loosen`): then all
  27 uploaded FBXs are the file's actions to 0.0000, and the new export is the cut file's to 0.0000 in all 28.
  `ExecuteStalk` differs from today's bake on the chest, arms and tail (which carry no weight in the game); its
  neck, head and jaw are the same.
- **Played in Studio by probe** (three playtests in the Game place, 2026-12-12): 27 bones, one part, no blank
  mesh, no client error; the Intro, every move (Chomp, TailSweep, Stomp, Quake, the charge's three clips, both
  Barrages, the dive's three, Summon), the six turns, the Death to its end, and the execution both ways (the stalk
  over the Walk, the kill to its last frame, the escape to its last frame), each at its clip's length; both toes
  0.00 studs off Root's floor through the Idle (the toe's new curve and the 1.25 scale are right in the engine). All
  28 clips load on the rig at their lengths. `ChargeTurn` and `ChargeTurnR` were not seen played (they loaded).
  **Not seen by eye in the game**: the look there is the user's to judge.
- **A lone player's death ends the run, and the boss with it**: the first playtest's player was down before god
  mode went on at 56 s, the run restarted 8 s later and the Intro's rig vanished 3 s in. God mode goes on in the
  first 20 s, the boss comes after 55 s, and only the FIRST down of a playtest can be the execution (the escape
  and the kill took a playtest each). **A probe that keys its log on a track's speed prints every frame of a slow
  motion**: key on the names.
- Still the flat model's: the boss's picture in the UI (`boss_trex.png`, rendered by `Assets/ui/rendered/build.py`).

## 5. Measuring a model (the scripts that produced this)

The originals are meshes of triangulated boxes:

- **Parts and texel density**: union triangles by shared vertex POSITION (vertices are duplicated per face) into boxes;
  texels per unit = `sqrt(uvArea / area)`.
- **Per-face crops**: group triangles by normal and plane, crop the UV box out of the embedded texture
  (`textures[0].source`, base64 PNG), paste on a contact sheet at 3-6x with `Image.NEAREST`.
- **Ramps**: quantize a face's pixels to steps of 6, read the top 8 plus the mean, HLS lightness and saturation, and
  the standard deviation.
- **Renders**: a throwaway `THREE.WebGLRenderer` on Blockbench's global `scene`, PNG to the scratchpad (the MCP's
  `set_camera_angle` is excluded). Rendering switches the active tab: put the user's back (`prev.select()`).

## 6. Building one through the Blockbench MCP

The generator pattern (`zombie_spitter.py`): the geometry as a list of boxes, one painter per material implementing
sections 2 to 4, a shelf packer, JSON out (`OUT=<dir> python3 zombie_spitter.py`). Copy it for the next model; keep
`mottle()`, the ramps and the coplanar check, and call `cull_hidden.py` (Models.md section 7, "Triangles"). The loader
is `window.buildModel2` in `refs/BRIEF2.md` (run with `risky_eval`, kept on `window` so a rebuild is one call); it
nulls any face missing from `faces`, which drops it from the export.

- **Render in a SEPARATE call from the build**: `fromDataURL` loads asynchronously, and a render in the same call came
  out empty.
- **Save** with `Codecs.project.compile()` written to `<Name>.bbmodel`, then set `Project.save_path` to it.
- **Face orientation** (measured, Blockbench 5 `free` format): paint every side face as seen from outside with +Y up;
  `up` has -Z (the model's back) at the top of the image, `down` has +Z at the top. `tools/rig/to_fbx.py`'s
  `CUBE_FACE_CORNERS` encodes it.
- **`risky_eval` runs its code as an expression**: a bare top-level `return` is a SyntaxError; wrap longer code in
  `(() => { ... })()`.
- **The atlas**: 128 texels (512 px) holds about 40 boxes; past about 75 boxes (a Brute-class body, a big shield) use
  256 texels (1024 px), still 4 px per unit. The packer tries 128 and falls back to 256.
- **Render a small creature closer**: a 20-unit body is about 150 px tall at the reference distance 110; judge it at
  about 55 and keep one render at 110 to compare scale.

### Several sessions in one Blockbench

`Project` is one global any session can switch between two calls, so:

- **Each model has its own tab, named after it, and every `risky_eval` call selects that tab by name** and does all its
  work in that call (one call runs uninterrupted).
- **Never save or close another tab**; render off-screen (the `snap` helper in `refs/BRIEF.md`), never through the
  user's viewport, and put back the tab that was active (`prev.select()`).
- **Shared helpers on `window` are defined with the same code by every session**; a variant gets its own name.
- `refs/BRIEF.md` is the brief that ran six enemies at once: copy it for the next round.

## 7. Checklist for a new enemy's texture

1. Measure the models it stands beside (section 5).
2. 1 texel per unit, stored 4x with +-3 grain.
3. Every face: mid tone, lighter inset panel, blotches, dark border accents, lit from above (section 2).
4. Muted ramps; a new material at the same saturation, its luminance checked against the skin's to choose its base;
   clothing in a colour no other enemy wears (section 3).
5. Blood as rust flecks and streaks, sparse, at most about 6 flecks a face; bruises blended.
6. Anything bursting through a face paints its ring on that face; eyes sit below a brow box (section 4).
7. Render it close beside an original at the same camera before showing it, and iterate at least once: none of six
   enemies passed on its first render.
