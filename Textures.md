# Textures.md

How a blocky body is painted in the texel-mottle style: the method and palettes measured off BeACastleLord's
ZombieNormal, ZombieRunner and ZombieBrute, then the lessons later models here added (section 4's sub-headings). This
game's enemies are not painted this way (`tools/rig/paint.py` is cel painting, keeping only this file's pipeline facts,
section 6); the method is the reference for any blocky model painted texel by texel. The shapes are Models.md section 7.

The enemy painters, models and briefs named below live in `../BeACastleLord/Assets/models/Enemies/`
(`zombie_spitter.py`, `upscale_texture.py`, `cull_hidden.py`, `refs/BRIEF.md`, `refs/BRIEF2.md`); the rune stones in
`../BeACastleLord/Assets/models/Drops/Runes/`.

**Every model is pixelated** (the user's rule, 2026-12-10; Models.md's header): painted in sharp pixels, uploaded at its
own size, sampled `Pixelated` in the game. Section 4's last seven sub-headings (the Wooden Chest's and the Cursed Totem's
variants, the meteor's crystal, the meteor, the Rare Chest, the upgrade pod, the Epic Chest) are the method for a model
not built on the pixel grid.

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
- **A face is painted where it is flat and modelled where it stands out**: the skull's sockets are pixels on the brain
  case (dark, darkest in the row under the brow, lit in three steps out from the crystal: the totem's `paint_dark`
  by hand), its nose a mark of three rows on the muzzle; its brow, its crystals, its teeth and its horns are blocks.
  A socket as a dark slab a hair proud of the face would have been eight sliver faces a socket.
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
