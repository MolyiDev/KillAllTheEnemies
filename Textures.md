# Textures.md

**The style of every new texture is "Small things in the bosses' paint"** (section 4; Models.md, "The house style"), unless the user
asks for another; an R6 horde enemy is painted by "An R6 horde enemy", calmer. The other sub-headings of section 4 are how one material was done: take their
ramps and tricks, in that style.

**Sections 1 to 3, the first list of 4 and 7 are BeACastleLord's zombies, NOT this game's look**: muted (saturation 0.25), an inset panel and blotches on every face, dark
borders. A new model painted so is sent back. They stay for the numbers of that game's bodies (ZombieNormal, ZombieRunner, ZombieBrute) and for how the
pipeline stores texels. Sections 5 and 6 (measuring, the Blockbench MCP) hold for any model.

The enemy painters, models and briefs named below live in `../BeACastleLord/Assets/models/Enemies/`
(`zombie_spitter.py`, `upscale_texture.py`, `cull_hidden.py`, `refs/BRIEF.md`, `refs/BRIEF2.md`); the rune stones in
`../BeACastleLord/Assets/models/Drops/Runes/`.

**Every model is pixelated** (the user's rule, 2026-12-10; Models.md's header): painted in sharp pixels, uploaded at its
own size, sampled `Pixelated` in the game. For a model not built on the pixel grid, how its pixels are laid is in section 4 (the Wooden Chest's and the Cursed
Totem's variants, the meteor's crystal, the meteor, the Rare Chest, the upgrade pod, the Epic Chest, the Legendary Chest,
the Gem Drill, the Crusher, the Boulder Run's boulder, the Crystal Siege, the Hot Potato's bomb, the
Spider Queen's variant). **A horde enemy on the R6 body is
section 4's "An R6 horde enemy"** (the normal zombie: its palette, its painters, what was painted and taken out).

**Rule zero: measure before painting.** Every number here came out of the `.bbmodel` files with a script (section 5).
A palette guessed by eye was rejected ("nowhere near the other models"); the one painted from these numbers passed. A
new family (props, bosses) gets the same measurements first: never carry these numbers to it on trust.

**No blood, no wounds, no raw flesh, on any model or icon** (the user, 2026-12-27; VFX.md 142): the game answers "None" in the content questionnaire. A torn end is a clean cut or
a dark hollow with something in it (crystals, silk, bone), never red. Red cloth, stone, wax, eyes and crystals are fine.

## Bleeding edges: every texture has margins (the user, 2026-12-27: "so it doesn't happen again")

**What it looks like**: thin dashed lines or lone dots of a colour that is not the face's, along the edges of a model, that flicker as the camera moves: green on the
T-Rex's bones, white and black specks along a gun's corners. It is seen best from the distance a thing is played at and on faces seen at a slant, and hardly up close, so
no render of the model alone in Blockbench shows it.

**Why it comes**: each face (or group of joined faces, an island) reads its own patch of the texture, and packers lay the patches edge to edge to save room. The graphics
card colours the last screen pixels of a face from a point a little PAST the patch's end, and from far away it reads smaller copies of the texture, where neighbours are
mixed. What lies there is the next patch: another part of the model, in another colour. `Pixelated` does not stop it, and a glow map does it worst, because a lit pixel beside
a dark one shines.

**The rule, for every new or changed texture, colour and glow alike:**
1. **2 pixels of margin round every island**, in the island's own colours: each margin pixel is a copy of the island's nearest pixel. So two islands lie at least 4 apart. A
   border of one pixel drawn inside a patch's own box, a clear gutter, or a gutter two faces share are not margins.
2. **No pixel is left clear, black or white**: what no face uses is filled with the nearest margin's colour. A transparent pixel still has a colour, and it is read too. `tools/models/clear_fill.py` does it for a picture with clear parts (the Earth's infection and clouds: black under them drew a dashed dark line round every purple pixel).
3. **Only the layout changes**: islands move by whole pixels, the painting is not touched, and the pixels go on connecting round the corners (Models.md 135).
4. **Every map of a model is laid out alike**: colour, glow, dark, gold, skins. A new map for an old model is drawn on the layout it has now in the game, read back from there, never on
   an older source.
5. **A picture stretched round a ball, or one that repeats, joins at its ends** and needs no margin there. **A picture with clear parts** (a decal, a mark on a surface) needs rule 2.

**Measured before EVERY upload** (a new model, a repaint, a skin), from the repo's root:

    python3 tools/models/margins.py <model.fbx> <colour.png> [glow.png]     or   <model.bbmodel> [map.png ...]

It prints how much of the edges lies beside another colour, a line for the picture inside a `.bbmodel` and one for each map named after it (named or it is not checked), and fails over 2%. A packed map without margins is at 8 to 25%; it is seen in the game from about 5%. To mend one,
`--mend <folder>` writes the same FBX and all its maps with margins, with no pixel of the look changed. **A model built again from its kit loses them: this runs last**, on the files that are
uploaded. Keep the FBX and the maps it wrote: they go up together, one without the other shows the wrong pixels. How it works and what is mended already: Models.md 136.

**A gun that can be painted** has two things more (its `paintMaps/Gun<Name>` lies on the same layout, pixel for pixel):
- **The longest side of its texture stays at 256 or less** (`--most 256`). The game draws a painted gun at `1024 // longest side` image pixels a pixel, 4 at most (`lookPaint`): a
  texture 260 long is drawn at 3, and looks softer up close than the gun unpainted.
- **`Seams` are written again for each new layout** (`GunSources/Gold/paint_maps.py`, from the texture and meshes in the game): a painted gun is sampled smoothly, and a pixel that two faces of
  different colours touch is drawn half in each. Margins leave few of them, not none. A list from an older layout names the wrong pixels.

## 1. Resolution (BeACastleLord's zombies; ours: Models.md 90)

- **One texel per unit, as the player sees it.** A 10-unit head has a face about 10 texels across.
- **Stored four times over**: 512 x 512 textures on UVs at 4 pixels per unit (`uv_width` 512), every texel a 4 x 4
  block (`upscale_texture.py` converts an old 1-pixel-per-unit file).
- **Inside each 4 x 4 block a faint grain** of about +-3 per channel (median deviation from the block's median: Runner
  5.5, Brute 3); only about 10% of blocks carry real sub-texel detail. So: paint at 1 texel per unit, repeat each texel
  4 x 4, add +-3 noise.
- **A face with a fractional size keeps the texel size**: `ceil(size)` texels in the atlas, UV mapped to the exact size
  (`x*4 .. (x+w)*4`), so the last texel is cut short rather than every texel stretched.

## 2. How one face is painted (BeACastleLord's zombies, not our look)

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

## 3. Colour (BeACastleLord's zombies, not our look)

Ramps light to dark. Saturation about 0.25 on skin (HLS), and every material stays that muted.

| Material | Ramp | Where it was measured |
|---|---|---|
| Zombie skin | `#9cc47a #8ab466 #789c5a #6c8a54 #5a7242 #4a5e36` | Brute chest and belly, Normal and Runner heads |
| Bone (bare, the "tan" parts) | `#a28a42 #a28442 #9c7e3c #90783c #8a6c36`, dark vertical ridge lines along long faces | Runner's arms, Normal's left forearm and leg, Brute's legs |
| Bone, darker (spine, ribs) | `#9c6a3a #8a5a30 #764a28 #623c20` | Runner's spine and six rib bars |
| Rust trousers | `#906630 #8a542a #7e4224 #723018` | Runner shins |
| Normal's shirt | `#729090 #60847e #545a48` with collar `#48361e` | Normal torso |
| Brute's plaid | `#b48a48 #a87e42 #965a06 #663c06 #2a1800` | Brute shorts |
| Bruise | `#6e5e70 #685868 #604060` | Brute shoulders |
| Eyes | `#c8c070` in a socket of `#303018` | Runner, Normal |

- **Cap the flecks per face, around 6** (inside `flecks()`, so every painter gets it). A per-area rate is right on a
  limb and wrong on a big face: at 1 per 32 texels a 34-wide mound turned to confetti. A 68 x 38 chest carries a
  handful of flecks and ONE streak.
- **Rust and dirt are single-texel flecks**, sparse (one per 30-35 texels), now and then a 1-texel streak down a face that
  wanders a column sideways. That game's were blood; ours has none.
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
- **Bare skin on mid-value cloth only where there is a reason** (a hem, a zip gap, round a tear): one rip a face turned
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
  the long faces, darker at the joint ends.
- **Bone in a hollow goes on near-black** (`MOUTH` 2-4), never on red.
- **A one-block bone hand with long dark finger gaps reads as a brush head**: split only the tips with a shallow
  rust-brown gap and lighten the knuckles. A Brute-style hand: the tip row a tone darker, no nail colour.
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

### Flat colour on a creature in the bosses' style (the giant skeleton, 2026-12-04; replaced by its pixel variant below)

**Not finished today: a new model is never left in flat colour.** What it says of shapes holds. No paint: `Assets/models/Abilities/GiantSkeleton/skeleton.py` (Models.md section 42) colours every face from one 256
map, a column a material, shade down the column, as the Brute zombie does.

- **Pieces that meet in one plane share one gradient** (`Piece`'s `span`): each block shading over its own height met
  its neighbour in a step that read as a seam.
- **Teeth are their own material, lighter than the bone** (ivory `#f8f1de`, stained toward the root), dark behind
  them. In the jaw's bone they were "plain and boring"; glowing, part of a "dumb" face.
- **An eye is a small light deep in a dark socket**: an ember a third of the socket's width on its dark floor under an
  overhanging brow reads as a stare; a bright rectangle filling it read as a toy. In a slit socket it sits low.
- **A dark piece is a hole only when bone closes round all of it**: dark blocks half a stud behind the face, outlined
  by the neighbours' own corners. A dark brick of its own reads as a black box once the jaw moves.

### Planks, iron and treasure in flat colour (the Wooden Chest, 2026-12-10; replaced by its pixel variant below)

**Not finished today: a new model is never left in flat colour.** What it says of shapes holds. No paint: `Assets/models/Events/WoodenChest/chest.py` (Models.md section 77), the giant skeleton's way (a column a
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

**NOT how pixels are laid any more (2026-12-23; Models.md 135, "Connected pixels"):** a grid a flat, centred on itself, is what the user sent back: edges sliced its pixels and no band met itself round a
corner. The grid is shared first, then painted. The first three points below are kept as history; the tones, edges, grain and ramps under them hold.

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
- **A leaning plate's line down its edge is laid along it** (Models.md 135): on level rows it was a staircase of lit pixels on the corner posts. Here its cut corner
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

- **A picture a flat of a PIECE** (laid on the grid it shares with the flats beside it: Models.md 135): every face of a piece in one plane shares one picture, across its blocks, so a wall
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
- **An inset frame on a face that leans in a trapezoid is laid on strips along its sides** (Models.md 135, `borders.py`): on the
  one grid its sides stepped, a staircase down both edges of the roof. This roof has level lines only: a seam under the collar, a rivet in each lower corner.
- **A column that leans left and then right on one flat side** (the user, 2026-12-27, the SCAR's Cheek Rest and Sight Base) is a side wider at its foot than at its top laid as a
  rectangle: its two triangles pull the pixels two ways and they break along the line between them. A side that narrows keeps square pixels (kit5: `WELD = dict(flat=(narrows,))`,
  `GunSources/Scar/src/Scar.py`); a twisted corner, whose rows cannot run level, is one tone. `python3 tools/models/bent.py <model>` finds every one, 0 before a model is shown.
- **An inside is dark plates and one thing alight** (`paint_inside`, round 2): navy two tones under the walls
  outside, a seam every 24 rows, and the power's cyan as a conduit two pixels wide in a dark channel, held by a steel
  bracket every 24 rows. A ring or a rim round something is laid along each of its sides (Models.md 135); on a square grid it needs two
  pixels, or its slanted sides are pixels touching at corners.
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
  cheekbones, the muzzle's slope), not stamped on one. Before the shared grid (Models.md 135) each face's picture was centred on its own width, so the mark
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
- The Gold Machine's foot that runs to a point is one tone a face (`paint_foot`). Not a rule: a lit row along a slope's top is laid along the slope (Models.md 135), and is then whole.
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

### Twenty-one potions at the Potion Flask's 20 a stud, the recipe in the glass (Models.md 122, 2026-12-20)

**NOT THE STYLE ANY MORE** (all 21 remade in "Small things in the bosses' paint"). What it says of parity and of a liquid's layers holds.

`Assets/models/Potions/potions.py`, the relics' painters at 2.5 times their pixel. What the finer pixel bought and
what it asked:

- **A liquid is the flask's, worked out by height** (`brew`): each liquid steps a tone darker going down (the upper
  once, the lower twice), the two meet in teeth a pixel deep, a light swirl runs round it, a bubble and two small ones
  rise on a wide wall, its surface is the lightest row, and the glass's own corners show as a pale line over it. One
  glint, on a wall facing the light. The shard type's colour is the liquid's `spark_ramp`, alight; its wax the same
  colour unlit.
- **A mark sits in its picture's middle only on a picture of its own parity**: odd on odd, even on even. A 5-wide
  keyhole on a 6-wide plate is half a pixel off, and it shows (`AUDIT=1 python3 potions.py`).
- **A skull's face is holes, not dots**: the Lich's sockets slant down to the nose, an ember low in each, the fangs
  shut like a zip on the mouth's dark. Two black squares on a lump read as a toy.
- **A gem in a setting**: the setting is the metal's `metal` painter, the stone the kit's `gem_paint`; at 64 px the
  setting's ring is what makes the stone read as set.

### Thirty-three small things at 8 pixels a stud, an icon each (the relics, 2026-12-11)

**NOT THE STYLE ANY MORE: never paint a new model so.** "Small things in the bosses' paint" below is how it is done; a tone a facet was sent back as "full
colors". Kept for what each mark taught.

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
- **Round 3**: **a flat whose top edge slopes has its lit row laid along that edge** (Models.md 135; on level rows the boot's side had a staircase of lit pixels each
  cut to a triangle by the edge, read as broken faces), and **a mark by a sloping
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

### A crystal alight has no lines on it (the giants' prisms, 2026-12-29, in the films the user approved, not in the game)

The user, of the crystals the Molten Giant's light goes round: "What with those lines on the crystal like 'broken', those don't really go with our style". They had gold zigzag bands and flat stripes.

- **Clean facets, a tone each, one lit edge**, as "A cut gem" above. Alight = the whole crystal brighter from inside; never cracks, bands or stripes drawn on it.
- What stands beside it in the same scene is the judge: the map's own crystals and the Crystal T-Rex's thrown ones, in one frame with the new one.
- The new prism and its maps: `Assets/effects/core/style/shattered/prism/`; the audit of the four giants' pictures: `style/shattered/audit/`.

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
  trapezoids, and a seam down their edges needs laying of its own (Models.md 135). Two slits four pixels wide on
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

### The same boss as another character: chitin, shards grown where her spikes stood (the Web of Fortune's queen, 2026-12-15)

`SPIDER_VARIANT=market blender -b Spider.blend --python pixel/spider_pixel.py` (`pixel/market.py`): the Spider Queen
as the black market's seller (PlanBlackMarket.md), asked for as "different colors and aesthetic, maybe some shards here
and there in its body", with the meteor's crystal as the shards' model. Writes `tex/SpiderPixelMarket_*.png` and
`SpiderPixelMarket.blend`. **Round 1: rendered offline, not uploaded, not in any place, not judged by the user yet.**
The match's build is untouched (its two maps come out byte for byte the same).

- **Her shape and rig are the boss's**, so every clip plays and her bounds are the same (24.2 x 16.6 x 22): the variant
  only swaps ramps and grows shards on the copy's mesh before the lean pass. 4,744 triangles to 4,978, 49 bones, one
  part, a 256 x 276 map at 7.98 pixels a stud.
- **One colour and one fire, as the boss has** (bone and red there, pearl chitin and gold here): gold is the Boss
  shard's colour (`Data/Shards/Boss`), what she grows herself. The seven shard colours are only in her ribs.
- **Judged where she stands, not on a plain ground** (`lair_views.py`: the cave planned afresh, her at
  `LairCore.QUEEN`, six stand-in cocoons; `preview/market/lair/`). The first body was a slate four tones deeper,
  liked on the grey ground ("I like it") and lost in the cave, whose rock is as dark: only her blades and crown were
  read. The user picked the paler one ("paler and gold"); `SPIDER_CHITIN=slate` still builds the other.
- **Gold where the door sees it**: from the way in a player sees her head on, so the ridge and her ribs are behind
  her skull and her gold was a crown and two eyes. The tall spike over each knee is gold from its point down
  (`paint_knee`, `market.KNEE_GOLD`: paint on the leg's own faces, a lit line over a dark one where it starts), four
  a side framing her.
- **A shard is the meteor crystal's prism and its paint** ("A cut gem", above): a root narrower than its shoulder, a
  tone a facet round its own line, slanted light and dark bands, a lit edge, one glint a shard, its point white for a
  pixel only (2 pixels read as snow caps). Lit sides start at the colour itself: a ramp whose tones 4 to 6 went to
  orange made every shard amber.
- **Where they stand**: one where each of the eight spine spikes stood (same bone, line and foot; the big ones with a
  small one leaning out a side), a crown of five on the back of the skull, one small growth a side on the abdomen's
  shell. A second pair of growths made a ring of eight studs round her back and went.
- **A shard on the middle line is half a six-sided prism with two corners on the line**, so the Mirror closes it and no
  face spans the seam.
- **A root is seated just under the face it grows from, and every corner of it proved inside** (`market.seat`: a look
  from the corner along the shard meets a face from behind). Sunk to the old spike's foot it came out of the plate's
  underside: a plate is half a stud thick.
- **The hoard in her ribs is the old fire's mesh, painted as packed shards** (`paint_hoard`): every pixel belongs to
  the nearest of a jittered grid of seeds in space, 1.3 studs apart, so a cell is an angular shard that carries on
  from face to face; a cell one shard's ramp, a dark line between two, its upper left edge lit. At 0.85 studs with a
  tone a cell it was confetti. What it throws on the ribs is the nearest cell's colour (`heat_of`).
- **`market_check.py` poses every clip** and counts points of a shard inside another bone's piece and the other way
  round, from 0.35 studs out of its own face: clear in all 22 of her clips but her Death (a heap), once the first
  ridge shard stood upright and the growth sat low on the flank. **A shard that goes where its own plate goes is not
  counted**: when she curls her abdomen up to spit (BroodRise, BroodWeb, ExecuteWeb, WebVolley) the shell at its end
  sweeps up through the rear plates, in the match's model too, and their shards sink into it with them
  (`preview/market/clips/`). Her own lobby clips (Animations.md 59) do not curl that far.
- `lean_check.py` with `SPIDER_VARIANT=market`: 900,000 rays, none differ. `export_local.py`: no triangle wound
  against its face. `game_views.py market` draws her beside the match's painted model (`preview/market/game/`); her
  glow is tinted white at 0.3, since one colour of tint would turn her eight into it.
- **In the Lobby place since 2026-12-15** ("Yes, upload her"): `export_game.py -- market_fbx rig` (the rig alone:
  she is the same 49 bones, so she plays `Animations.Enemies.Spider`; read back by `fbx_check.py`: 4,979 triangles,
  50 bones, every vertex on one), `upload.py market --go` (a Model and two Decals: `pixel/market_fbx/ids.json`),
  `anim/place_build.py market lobby` (`Models.Enemies.SpiderQueenMarket`, beside `SpiderQueen`: the same size and
  Root, 50 bones, no blank mesh, glow white at 0.3), the place saved. `Lair.buildQueen` clones her, or the boss
  where a place has no such model. **Not played**: nobody has walked into the cave with her in it yet.
- **Owed**: the AFK place (`place_build.py market afk`, with its cave); the user's eye in the game. In the cave the web's bright hub is right behind her head and the cave's own
  yellow crystals share her gold: the lair's to answer, not her paint's.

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
  sweet. **A lit edge that runs cornerwise is laid along its pixels now (Models.md 135)**; on the old grid it was kept one pixel thin (reach 0.6): at a full pixel it was a staircase two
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

- **The fossil look and the heap** (2026-12-18, Models.md 121): `TREX_LOOK=fossil` paints the green pieces' ramp white to
  grey (`RAMPS["neon"]`: the boss crystal's values, so one grey map lights as his green under the game's `Color`) and
  spills no glow onto the bone; `TREX_HEAP=1` paints the posed heap. **A pose that lies on its side is shaded for where
  its faces look in the pose**, never as painted standing: lit tops and dark undersides came out upside down on the
  first laid fossil (`TREX_LAY=side`, `UP` and `LIGHT` in the painter). **A piece's kind is read at rest** (`fossil.mark`):
  posed, a turned tooth's box is as wide as the core's and the rules call it core.

### A creature that is a generator's blocks, painted the bosses' way (the giant skeleton's variant, 2026-12-12)

`Assets/models/Abilities/GiantSkeleton/pixel/skeleton_pixel.py`, run in Blender for its BVH on no file at all
(`blender -b --factory-startup --python ...`): it imports `../skeleton.py`, builds the model and paints it by the
T-Rex's method and the Spider Queen's picks. It writes `pixel/tex/GiantSkeletonPixel_color.png` and `_emissive.png`,
`GiantSkeletonPixel.bbmodel` (a mesh a piece, a group a bone, as the flat file: loaded in the user's Blockbench as its
own tab), `GiantSkeletonPixel.blend` (one mesh on its rig, UV maps `Pixel` and `Flat`) and `local/` (Roblox meshes
for ror). **Shown 2026-12-12 ("Good"), then cut to 37 bones the same day (below), and uploaded that night: the game
draws the painted one on 37** (the game step, last bullet below). `views.py` draws it close up in
Blender (`preview/pixel/renders/`, `pixel` or `flat`), `game_views.py` before and after in ror under the game's
Lighting with no text (`preview/pixel/game/pair_*.png`). `SKELETON_PAINT=plain` paints edges and depth only;
`SKELETON_DEBUG=Brow,Jaw` prints those pieces' pictures as digits (tone, and what depth took off).

- **No corner of the model moves**: the generator is imported, never run, so the blocks and pieces are the flat
  model's. Only each corner's place on the map is new. 1,415 pictures, 72,700 pixels touched, a 256 x 300 map (94%
  full), 57 colours; `tools/pixel_density.py` reads 8.0 a stud (the game draws a guard at its file's size:
  `LichCore.Doomsday.SIZE` is 1).
- **A generator knows what a mesh must guess**: a piece's kind is its name (`kind_for`: skull, plate, limb, horn,
  tooth, iron, blade, chain, crystal, gem, core, eye, socket, mouth, hole), a spike's line starts at the foot the
  generator gave it, a finger bone's at its `along`. No sizes or thicknesses are read to tell an eye from a tooth.
- **Corners are welded by bone, material and place**, so blocks laid on shared corners (a rib's stretches, the
  face's frame) share edges and a flat runs on from block to block. **Faces of two blocks in one plane that touch
  along a stretch of edge are one flat too** (8 pairs: brow, forehead, cheeks), though they share no whole edge.
- **A crease is a block that rises steeply out of the face, by more than half a pixel**: asked 0.75 of a pixel over
  the face, and only of what stands 0.6 over its plane. At 0.3 and 0.15 every block a hair proud of its neighbour
  drew a line, and the chin's three blocks drew a cross on it. **Only blocks of the same bone crease or shade**: a
  shadow painted under a jaw that drops stays behind.
- **A mirrored face makes every mark a pair, and a pair beside the middle is two eyes**: the breastbone's two wear
  dashes over its join read as a sleepy face, and the crown's two studs under its point as another. No wear within
  9 pixels of the middle on a face that crosses it, none on one that only touches it, no studs on either (the
  T-Rex's rule for cracks, wider).
- **A lit edge that runs cornerwise on its pixels is laid along them** (Models.md 135): the crown's spires are all cornerwise edges, and drawn over
  the old grid each was a staircase (`rims`, reach 0.6, only made it thinner). A light row on one facet and a dark one on the next, both stepping, is a zip.
- **Iron** (the Phylactery's ramp, a wall the flat model's colour): a hard lit edge two tones up, a groove under it
  only on a face 14 pixels tall or more (on every strip of the pauldron's shell the grooves were bricks), studs two
  rows over a plate's foot following its outline (a lit pixel, its shadow down and right), and one scratch in five
  rows (one in three was planks). A spire is dark at its foot with a fuller up its broad face.
- **Ivory is the bone a tone lighter, stained two tones where it leaves the jaw**; a pauldron's bone spike is dark
  at its root with rings every 4 pixels the whole way across (one ring short of the edges on each face was a slot
  cut in it).
- **The soul is the Phylactery's blue** (tone 3 the game's `#6c84ff`): spikes, claws and the crown's crystal cut as
  the T-Rex's crystal; the core and the tail's shard gems with a tone a facet (up 2, a wall 3, under 4) and sparks.
  **What burns is not shaded by the model's depth**, and nothing is "deep under the bone" here: both gems float
  free, and bands by distance to the nearest vertebra were saw teeth on a facet whose rows run cornerwise.
- **The core lights the cage it hangs in, and only that** (`REACH` 30 pixels, three steps): its ribs stand 2 to 3
  studs off it, where the bosses' hug theirs, so at the Spider's 9 pixels nothing was lit, and at 30 with no rule
  the jaw's underside, the neck and an upper arm were (bones that move off it). Pieces on `Chest` only. A spike or
  a claw lights one faint step on the flat it stands on; an eye nothing.
- **An eye four pixels across is one tone with ONE white pixel and a pale one beside it** in the corner nearest
  the light: a pale middle with a white pixel in it was a pupil again.
- **The glow in the game**: `EmissiveTint` 140, 164, 255 at strength 2 (`build_local.luau`; compared at 1.6 and 2.2
  beside today's 2.2 in white on `pair_crown` and `pair_eye`): at 1.6 the crystals are a flat deep blue beside the
  old white-hot ones, at 2 they burn pale toward the point and every tone still reads.
- **Another session's tab was active in Blockbench** (the Gargoyle's): the file was loaded as its own tab with
  `loadModelFile({path, content, name})`, looked at through an offscreen view, and the other tab put back in front.

**Bones: 55 cut to 37, and what was optimized** (2026-12-12: "optimize the giantskeleton model the most you can and
take out all the bones we don't really need that much ... it has even more bones than a boss"; up to four guards
stand at once). All of it in `pixel/`, on the painted copy; the flat model, its rig and `anim/` are not touched.

- **What each bone is worth was measured first** (`bone_cost.py`: plain numpy on the clips' own maths, every clip
  the game plays): how far a bone's piece moves if its parent carries it, then each way of cutting a part with its
  host turned again (`bone_cost.py cuts`). Worst corner on the worst frame, in studs: the neck as two bones 0.18, as
  ONE 0.52, stiff on the ribs 1.2; the tail's nine as five 0.80, as four 1.16; a chain's two links as one 0.59, stiff
  on the bracer 2.9; a finger's last two bones as one 0.79 (its first two as one 0.99 in the fist); the thumb's first
  two as one 0.17, all three 2.3; three fingers moved as one 4.2. **The cut is everything under a stud**: `Body` (no
  skin: free), `Neck2-4`, `Tail2/4/6/8`, `Chain2`, every `Finger*C`, both `ThumbA`. Past it each bone costs a stud or
  more where it shows (a thumb that cannot close, a chain like a stick), so 33 and 29 were measured and not built.
- **A bone that goes RIDES its host, and the host is turned again** (`cut.py`, said on the full rig's 55 bones so
  the clips' maths is not touched): `aim` turns a host about its own joint until the next kept joint (or a chain's
  far end) lies on the line it lay on, the joint staying where it was; `two_link` keeps a finger's knuckle and puts
  its claw's POINT exactly where it was, solving the one middle joint the way it was bent. Claw tips are 0.0000 off in
  every clip (the Rise's and the Death's planted claws stand on their marks); the pieces the cut does not touch are
  0.0000 off; what is fitted is 0.16 (Idle) to 0.80 (Slam) off at its worst corner, 0.02 to 0.16 on average.
- **`Body` goes for nothing**: it holds no skin, so the ribs take its move and hang from `Root`, the tail from the
  ribs, and no deform changes. The exported rig leaves the gone bones out and hands their corners to the host.
- **The Death is let fall again, never carried** (`clips.py`): it comes apart into pieces that fall alone, and the
  neck's four are one piece now, the tail's nine five. The frames before anything lets go are fitted, then
  `skel_clips.fall_apart` drops the pieces as they are now, each with the turn skel_clips' dice gave it (handed over
  as `turn`, in its order), so the eight pieces the cut does not touch (ribs, skull, jaw, pauldrons, upper arms) land
  0.0000 from where they did and `Thud` and `Down`, which the game reads, are the same frames. 24 pieces fell, 17
  fall now; all asleep by frame 364 of 384, nothing under the floor. `clips.py check` drops the full rig's pieces
  the same way first and must get skel_clips' own Death back (1e-7 apart).
- **`Collapse` is not made for the cut rig**: the game plays DeathLeft and DeathRight (`LichCore.GuardEnd`) and
  never it. A clip of the 55-bone rig cannot play on the 37 (its float is on `Body`): at the game step its id goes
  to 0.
- **The mesh, with nothing seen changed** (`lean.py`, 6,205 triangles to 6,169): the generator already leaves out a
  face wholly inside other blocks of its bone, so only 36 triangles are left to find, the ones a face of a merged
  bone's piece covers (a claw bone's foot in its knuckle) and the eye sockets' backs. Asked of each stiff piece (what
  one bone of the cut rig carries): 96 looks out of a face, then 20,000 with half from a strip along its rims; one
  that gets out keeps it. `lean_check.py`: 2.16 million rays at the 36 stiff pieces from outside, before and after,
  none lands anywhere else. **Where the triangles are**: the hands 2,180 (a knuckle knob or a wrist bone is 42 of
  them, 34 knobs), the spine 1,450, the ribs 730, the skull and jaw 1,000, the rest 800.
- **Offered, not done: knobs with square upright corners** (`SKELETON_KNOBS=square`, 500 triangles fewer, 5,669):
  from a match's 40 studs nothing differs, close up every knuckle is boxier (`preview/pixel/bones/knobs_hand.png`,
  `knobs_match.png`: as it is on the left). The hands are a shape the user picked, so it waits for their word.
- **Two faces of two blocks that lie on each other back to back share triangles a reader may drop**: Blender's FBX
  importer reads 12 triangles fewer than were written, for this rig and for the flat one that is in the game alike
  (each is a triangle of a half-covered face lying on its neighbour's, looking into it). Every built triangle still
  has a read one on its middle, and the skinned corners read back 0.00000 apart.
- **The pipeline**: `skeleton_pixel.py` (paints, writes the rigged file and `rest.json`; `SKELETON_BONES=55` writes
  the full rig's twin, `GiantSkeletonPixelBones55.*`), then `blender -b pixel/GiantSkeletonPixel.blend --python
  pixel/clips.py -- bake` (ten actions; Blender's own deformed mesh and the numpy skin 0.000007 studs apart), then
  `export_game.py -- pixel/fbx` (the rig and ten clips, each read back: 37 bones all with skin, every corner whole
  on one bone, 0.00002 studs apart at the worst). `film_cut.py` lays 55 bones (left) beside 37 (right), no text:
  `preview/pixel/bones/Slam.mp4`, `SlamHand.mp4`, `SlamNeck.mp4`, `SlamTail.mp4`, `Swing.mp4`, `SwingHand.mp4`,
  `SwingChain.mp4`, `RiseHand.mp4`, `Hit.mp4`, `Idle.mp4`, `Death.mp4`, `DeathNear.mp4`.
- **A claw's glow asks for the bone it was MODELLED on**: a claw's line runs on past its own thin last bone into the
  knuckle behind it, which one bone carries with it after the cut, and four lit pixels turned up on one finger's
  knuckle.
- **Blender lists a rig's bones in its own order**: compare a file's bones with a cut's as sets.
- **What a bone costs** is the Spider's note above: tidiness more than frame rate, times four guards here.
- **The game step (done 2026-12-12)**: `Lich/upload_skeleton.py --go` sends `pixel/fbx` (Model 119758131309751, ten
  Animations) and the two maps as Decals (images in `pixel/fbx/ids.json`); `Lich/build.sh` (or just strip.py and
  `Lich/add_skeleton.luau`) puts it in `lich_models.rbxm` with 37 bones and its own maps (`Pixelated`, the tint and
  strength above; the hand, the spikes and the piles keep the flat `Bone` pair); `LichCore.GUARD_CLIPS` holds the ten
  new ids, `Collapse` 0; `AbilityScenes`' `SKELETON_CARD` is `pixel/cards.py` (Slam at 0.4 s on the cut rig's own
  parents). Rojo synced it into the Game, Lobby and AFK places with no blank MeshPart; in the Game place's edit view
  all ten clips load and drive 36 bones (Root stays). Not yet seen in a match. The Doomsday card's picture
  (`Assets/ui/rendered/ability_doomsday.png`) is captured from the game's own model: `pixel/local_game_rig.luau` (the
  uploaded mesh downloaded, the maps local) feeds the cards' harness, then `live/capture.py ability_doomsday` and
  `build.py --upload` (atlas page 7; before and after in `preview/pixel/game/card_before_after.png`).

### A statue on the same kit, in its player's own ramps (the Gargoyle's Stone Ward variant, 2026-12-12)

`Assets/models/Abilities/Gargoyle/pixel/gargoyle_pixel.py`, run in Blender on `../Gargoyle.blend` (never saved): it
imports `../gargoyle.py`, builds the statue and paints it by the T-Rex's method, as the giant skeleton's variant
above does (the two were written the same day by two sessions: read both before a third). It writes
`pixel/tex/GargoylePixel_color.png` and `_emissive.png`, `GargoylePixel.bbmodel` (a mesh a piece, a group a bone:
open in the user's Blockbench as its own tab) and `GargoylePixel.blend` (the rig and its thirteen clips, the mesh
with a second UV map, `Pixel`). **In the game since 2026-12-12, leaned and cut to 17 bones (next sub-heading).** `views.py` draws it close up in Blender (`preview/pixel/renders/`, `pixel` or `flat`), `game_views.py` before
and after in ror under the game's Lighting with no text (`preview/pixel/game/pair_*.png`), `turn.py` films it waking
while the camera walks round it (`preview/pixel/turn.mp4`). `GARG_LOOK=plain` paints edges and depth only;
`GARG_SHEET="Plinth,skin"` writes those pieces' pictures 8 times their size (`sheet.png`), `GARG_PIECES=1` lists
every picture.

- **Nothing of the model changes, and the build proves it**: every face of `Gargoyle.blend`'s mesh is matched to the
  generator's, corner for corner (it stops at 0.0001 studs), and only given a place on the new map. The 18 bones,
  the 2,191 triangles and the thirteen clips are the game's. 625 pictures, 26,500 pixels touched, a 160 x 176 map
  (94% full), 56 colours; `tools/pixel_density.py --units 4` reads 8.0 a stud (`statueFx` never scales a statue).
- **The ramps are the ones its player already wears** (`Equipment/blocky/make_wings.py`'s `STONE`, `SLATE`, `HORN`,
  `AMBER`, a glint added where one had seven tones), each with the flat statue's own colour at tone 3: the statue, the
  Stone Wings, the Stone Horns and the Stone Tail are one stone.
- **The head is mirrored about its OWN middle**: perched, it is turned 9 degrees and tipped 3, so the plinth, the body
  and the limbs share pictures about the statue's middle and the head and the jaw about the head frame's plane. The
  tail curves to one side and is painted whole. 622 of 623 right faces wear a left one's picture.
- **A crease is only what is OUT of the face**: a tooth's root sunk in the jaw is within a pixel of the jaw's wall
  from inside it, and drew a row of dark squares along the chin (and blots on every finger over a claw).
- **No shadow is baked from a tooth, a claw or a spike** (a row of them over a wall is a row of squares), **none on
  a face under six pixels across** (on a hand's finger it takes half the face) **and none on the wings' skin** (a
  finger's shadow on its sheet is a band with a saw's edge). Only pieces of the same bone crease or shade, the
  totem's rule: the statue wakes and leaves its plinth.
- **Two faces in one plane are left plain only when they look the same way**: back to back they never show
  together, and a hand lying on the slab cut the slab's groove in four places.
- **Every edge that runs cornerwise is drawn ONE pixel thin** (`Picture.thin`: one pixel a column or a row, half a
  pixel inside the flat; `edge` picks it for a ridge, a crease, a hem and a fold): "within 0.6 of the edge" still
  left a hem two thick with a saw's edge wherever the line passed between two pixels' middles.
- **The wings' skin is the players' worn wings'** (`paint_skin`, after `make_wings.py`'s `skin`): one field of
  slate, the sheet's hem a dark line, a fold between two sheets a pale one (drawn on one of the two), and a few long
  streaks along the picture's rows or columns, whichever runs nearer the way out from the wing's joint.
- **The amber is painted for the glow the game adds** (the map times its mask times the tint, added): the body is
  the amber itself (tone 3), a facet that looks away tone 4, a lit ridge tone 2, and nothing else. A tone lighter,
  the eyes burned to yellow and the class's amber was gone; a deep tone, which burns little, was a red blot on a
  bright stone. The amber burns whole (`SHINE` 1 down to tone 3): **the statue's glow is never written in a match**
  (`statueFx` draws its heat as a light), so it is the strength of 1 the model is built with, and at the T-Rex's
  0.74 a ward stone was duller than the flat one.
- **A glint on a flat that crosses the middle is painted after the right half is copied from the left, and off the
  line** (`glint`, `Picture.shine`): mirrored, the Stone Heart's was two white pixels side by side on its middle.
  The flat that takes it is the one that looks where the whole gem does (an eye's top face is under its brow).
- **What lights what**: an eye, the heart and a wrist's stone nothing (the heart's one faint step was three brown
  pixels on the breastbone under the game's light); a ward stone ONE faint ring on its niche's dark floor, measured
  ACROSS the floor (the stone stands proud of it: by plain distance the ring was the stone's own shadow, a cross)
  and in the dark's own deep orange (`HOT_DARK`: a near-black lit toward the pale amber is khaki). Two steps filled
  the niche and the stone was lost in an orange window (the totem's lesson again). The throat lights the mouth.
- **Wear is for a face that can hold it**: the statue's faces are 10 to 20 pixels across, so chisel dashes go only
  on one of 80 pixels and 6 across, a row in three; and none within 9 pixels of a mirrored face's middle (the
  skeleton's rule).
- **The plinth's walls are bands two or three pixels tall**, so its light is their lit and dark edges. Courses of
  blocks on the shaft were pinstripes beside the niches (the niches cover its walls' middles). What it carries:
  teeth along the slab's own band counted out from its middle, a groove cut square inside the slab's top (seen when
  the gargoyle leaves it), a niche's frame a tone lighter than the shaft. **Its underside is one pixel of map**.
- **The tail's rings are counted along its own curve** (`along_tail`, every 8 pixels) and laid on each picture's own
  rows or columns, so each is a straight row. Every point (horn, tooth, claw, spike, talon) is stained two tones at
  its root and white at its tip, a tone a facet by how it meets the light. Two nostrils, a pixel each, on the
  muzzle's front.
- **Orange hairlines along the thinnest bands in a ror render are ror's**: it samples smooth, and a band one or two
  pixels tall packed against amber takes a sixteenth of its neighbour. The game samples `Pixelated`.
- **The other session's tab** (`GiantSkeletonPixel`) was open in the same Blockbench: this file was loaded as its own
  tab and reloaded only while its tab's `saved` was true.
- **The game step, when the look is picked**: the next sub-heading's (the variant was leaned and its rig cut the
  same day, so the rig and every clip go up with it).

### The same statue leaned for its paint and cut to 17 bones (2026-12-12)

The user, on the painted statue: "optimize the gargoyle model the most you can and take out all the bones we don't
really need that much. Just like we've done with the spider queen and the trex." Built into the painted variant only
(`pixel/`); the flat statue in the game is untouched, and the variant as it was first painted is kept whole in
`pixel/full/` (its renders in `preview/pixel/full/`). **2,191 to 1,847 triangles (16% off), 18 to 17 bones, the map
160 x 176 to 128 x 212.** Uploaded and in the game (its last bullet).

```
blender -b ../Gargoyle.blend --python gargoyle_pixel.py     # the lean statue on 17 bones (gargoyle.py's PAINTED build),
                                                            # every clip baked again (cut_bones.py), its checks printed
blender -b GargoylePixel.blend --python bone_cost.py        # what each bone is worth, clip by clip
python3 cut_bones.py -- 17                                  # what the cut moves, with no Blender (16: the jaw too)
GARG_BONES=18 blender -b ../Gargoyle.blend --python gargoyle_pixel.py   # GargoylePixelBones18.blend, for film_cut.py
```

- **The bosses' lean pass found 9 triangles here.** `gargoyle.py` already leaves out every face inside another block
  of its bone, so "faces nobody can see" (the T-Rex's 720) were gone before it was painted. **On a generator's
  model the saving is what the paint can now carry**: the statue was built for flat colour, where every dark plate
  and every frame had to be a block.
- **The rule: relief of about a pixel of the map or less (0.125 studs) is paint.** Behind `gargoyle.py`'s `PAINTED`
  switch (off, the flat statue builds to the corner as before: checked face by face against a copy of the file):
  the four niches' frames (a pixel proud) and dark backs (half a pixel): 108 triangles; the wing fingers' knuckle
  rings (0.035 studs) and their claws' waists (0.1): 132; the wrists' drawn-in ends: 36; the notch over the
  plinth's moulding: 16; the eye sockets' and the mouth's dark plates: 38; the ward stones' back facets: 8 (the
  stone's girdle now lies on the shaft's face, so it stands as far out of its floor as it did and its back is
  inside); the faces between the tail's two pieces: 4.
- **Three cuts were put back after one close-up each**, at 64 triangles: a hand's knuckles (0.09 studs, but its
  top facet is what bends a finger over the slab's edge: without it the fingers were planks), the thumb claw's hook
  and the cut of the wrist's stone (a flat amber square on a box). **A measure under a pixel says a cut is worth
  trying, the close-up says whether it is seen**: a facet that catches the light apart is seen at any size.
- **Kept, and why**: the eyes (1.2 pixels proud, and where a player looks), the wings' elbow blocks (three pixels),
  the foot claws' hooks (0.2 studs), the slab's chamfer (the fingers and talons are laid round it), a sheet of
  skin's thin edges (with none, its two faces lie in one plane and Blockbench, which draws both sides, flickers).
- **A left-out block is drawn where it stood** (`DECALS`, `paint_decals`): the generator still makes the block and
  hands it over with the way its host face looks; a pixel of that face is the block's where a point a hair over it
  is inside the block. The dark ones are painted in the dark's own ramp on a stone or slate picture (`Picture.ink`,
  a ramp a pixel), so a ward stone's ring still falls only on its niche's dark.
- **A left-out block that is ALL that shows of its host face is painted on every pixel it touches** (the eye
  sockets: brow, cheek, jaw and snout stand on the rest of the skull's face). Painted by pixels' middles, as the
  others are, the half pixels along a socket's foot and its slanted top stayed the skull's grey inside the dark (the
  user, from a Blockbench close-up: "the eye black pixels don't paint two pixels and it has the grey of the
  statue"). A decal with its host's own stone round it (the mouth's roof inside the jaw's rim) keeps the middles.
- **The kit lists a corner that is inside a face's own outline, and that is a hole** (the user, turning the head
  in Blockbench: "the right side of 'Skull' is opened and the left side has a black pixel out"). A block's face is
  every corner of the block in that face's plane, in order round its middle; the skull's front lists the upper
  jaw's two top corners, which are 0.07 studs INSIDE its sides, so the face has a notch there and the sliver
  between the notch and the side face's edge is open, beside the back of the upper jaw. The Blockbench file is
  written with a face of eleven corners fanned from its first one (`bb_mesh`), which laid a piece across the notch
  on one side (wearing whatever pixels its corners fell on, a dark one here) and left the other open. `gargoyle.py`'s `outline` drops such corners in
  the painted build (2 triangles fewer, and the skull is closed); every face of the statue was scanned and this is
  the only one. **The flat statue in the game has the same hole** (it is left as it was uploaded). Other models on
  this kit were not scanned: a face of five corners or more whose outline is not convex is the thing to look for.
- **A painted frame two pixels wide takes one lit row and no dark one beside its own dark back**: with the dark
  row its block had on the edge away from the light, the inner pixel was the wall's tone and the frame a line one
  pixel wide. **The floor under a ward stone is lit too**: beside the stone's side corners it shows, and unlit it
  was two black pixels, a face with eyes.
- **No bone is free** (`bone_cost.py`: every piece moves 2 to 10 studs against its parent in the flying clips): the
  rig was cut from 73 to 18 when the statue was made. The two cheapest are the tail's second piece and the jaw.
- **17: the tail is one piece**, and `Tail1` is turned each frame ABOUT ITS OWN JOINT to lie as near both old pieces
  as one piece can (least squares over their corners; free to shift as well, it came out of its socket). Carried
  as it rests, the tail's end was up to 3 studs from where the clip has it; fitted, 0.3 to 0.7 in most clips, 1.2
  in Wake and 1.5 to 1.7 in the swoops. It still swings and trails and no longer curls. **A stiff piece fitted to a
  bent one dips**: where a swoop lays the tail along the floor it went 0.15 deeper, so it is turned up about its
  joint until it is no lower than the two pieces were.
- **16 was built and filmed, and not taken: the jaw.** It opens a stud in Wake, Shatter and each swoop's roar, with
  the throat's fire behind the teeth; shut, a roar is a head held still (`preview/pixel/bones/Jaw*_16.mp4`).
- **The clips are made again, never edited** (`cut_bones.py`): the statue's clips are functions of time
  (`anim/garg_clips.py`), so each pose is taken as written for the 18 bones, the cut laid on it and the result
  baked. Crumble and CrumbleAir are simulated again with the cut's pieces on the lean mesh's own shapes (16 pieces
  fall where 17 did). **The clips are loaded on the model with all 18 bones** (`MERGE` cleared while
  `garg_lib` builds its model): loaded on the merged one, the tail's springs ran on one long piece and the "game's"
  poses the cut was measured against were not the game's.
- **Checks printed by the build**: nothing but the tail moves in any clip, the tail is never deeper in another piece
  or the floor than the clip had it, both Crumbles end still on the floor, and Blender's own skinned mesh is
  0.000003 studs from the poses the clips were baked from, and every face looks out of its block (Roblox draws
  one side). Then: the bosses' never-seen probe finds nothing left, `tools/pixel_density.py --units 4` reads 8.0 a
  stud, and `anim/export.py` run on a scratch copy writes the rig and the thirteen clips and reads every file back
  (17 bones, all with skin, PASS); nothing was uploaded.
- **Seen**: `preview/pixel/lean/pair_*.png` (the first painted statue beside the lean one as the game draws them,
  ror; at a match's distance 0.3% of the frame differs, and the one cut seen up close is the niches' frames),
  `preview/pixel/bones/*.mp4` (18 bones on the left, the cut on the right), `preview/pixel/renders` and `game`.
- **The game step (done 2026-12-12)**: `anim/export.py` on a scratch copy of `GargoylePixel.blend` into `pixel/fbx`
  (17 bones all with skin, every clip read back 0.00001 studs apart), `upload.py pixel --go` (Model 123398836265464,
  thirteen Animations, the maps as Decals: ids in `pixel/fbx/ids.json`; `fbx/ids.json` stays the flat one's record),
  `build_model.luau` (now the painted rig's: 17 bones, `Pixelated` set on the SurfaceAppearance, glow as before) and
  `put_model.py lobby game afk` (all three saved). `GargoyleCore.CLIPS` holds the new ids; `POSES` and `CARDS` name no
  `Tail2`, each `Tail1` turned as `Cut.pose` fits the tail to the old two pieces (worked out from the 18-bone numbers
  in the file, so Awakening's card, read from an earlier Hover, keeps its own pose); `statueFx` names no `Tail2`. In
  the Game place's edit view every clip loads at its length and drives 16 bones (Root stays). The four cards'
  pictures (`ability_stone_ward`, `ability_shatter`, `ability_awakening`, `passive_scene_stone_heart`) are drawn from
  `effects/gargoyle/make_statue_rig.py pixel` (the painted mesh read out of the blend by `dump_pixel_rig.py`), which
  the cards harness now mounts. The effects', theatre's and shop's films mounted the flat `GargoyleLocal.rbxmx` until
  2026-12-16 (the user saw it: "the gargoyles don't have their new texture"); they now build from the places' own file
  and clips (`Assets/ui/shop/show/place_models.py`). Not yet seen in a match.

### A hand that is rigid pieces the game moves itself, at a size that changes (the Grasp of the Grave's hand variant, 2026-12-12)

`Assets/models/Abilities/SkeletonHand/pixel/hand_pixel.py`, run in Blender for its BVH on no file
(`blender -b --factory-startup --python ...`): it imports `../hand.py`, builds the right hand at rest and paints it
by the giant skeleton's painter (whose hands are these same shapes: copied, then changed where a hand differs; read
that sub-heading first). It writes `pixel/tex/SkeletonHandPixel_color.png` and `_emissive.png`,
`SkeletonHandPixel.bbmodel` and `SkeletonHandPixelLeft.bbmodel` (a mesh a piece, a group a bone: both open as tabs in
the user's Blockbench), `SkeletonHandPixel.blend` (one mesh on its rig, UV maps `Pixel` and `Flat`) and `local/`.
**A variant, shown 2026-12-12 and cut to 13 pieces the next day (next sub-heading); not uploaded, the game still
draws the flat hand.** `views.py` draws it close up in
Blender (`preview/pixel/renders/`, `pixel` or `flat`), `game_views.py` before and after in ror under the game's
Lighting with no text (`preview/pixel/game/pair_*.png`); both read their cameras from `cameras.py`.
`HAND_PAINT=plain` paints edges and depth only; `HAND_DEBUG=Radius,Shackle` prints those pieces' pictures as digits.

- **No corner moves**: 1,833 triangles, 39 pieces, 21 bones, as `hand.py` builds them. 921 pictures, 38,000 pixels
  touched, a 320 x 124 map (95% full), 40 colours (`HAND_PARTS=20` still builds this hand; the default is the cut).
- **A model the game draws at several sizes is painted for the middle one.** The hand is drawn `TAbility.Radius /
  LichCore.Grasp.HAND_RADIUS` times its file: 1 at the Grave Grasp's first two levels, 1.17 at the next three, 1.36
  at its last. Painted at 9.4 a unit of the file (`GAME_SCALE` 8.2 / 7): 9.4, 8.0 and 6.9 a stud in the game (the
  Boulder Run's rule for a thing that grows). `tools/pixel_density.py --units 4 --scale 1.1714` reads 8.0.
- **No mirrored half**: a hand has no middle line, so every face is painted for itself (the skeleton's twins and
  seam are gone). **The left hand wears the right's pictures mirrored**: `hand.build(left=True)` is the same blocks
  in the same order with each face wound the other way, so a left face takes its right twin's corners on the map in
  reverse (checked corner for corner as it is written).
- **A light that floats over what it lights is stepped by distance to its HEART, not to its surface** (`POOL`: 10.5,
  14.5 and 19 pixels). The shard floats 3 pixels off the two hand bones behind it and is as tall as they are long,
  so by distance to its surface (the ribs' rule) both bones were one flat lavender from end to end, and at the
  skeleton's reach of 30 the whole back of the hand was: a second material, not a light. By its heart it is a pool
  on those two bones that fades up and down them and onto their neighbours. Only pieces on `Hand` are lit (the
  wrist and the hand bones: the game never turns the shard against them).
- **A claw is a sleeve ROUND its bone, so it stands on every flat of that bone**: looked for down its line, as a
  spike's seat is, only the bone's hidden end was found and its faint step lit nothing.
- **The game's own colour over most of a claw** (the Spider Queen's rule for her neon, learnt again): with a facet
  that meets the light a tone up, the outer two thirds of each claw were pale and burned to white under the game's
  glow: ice, not the soul's blue. Tone 3 on every facet but the ones that look away, deep at the root, a tone up past
  0.72 of the way and white past 0.9, a lit ridge. **No vein on a claw**: with the bands and the ridge, a third line
  on a face that small was a scribble (and the picture's middle column walks off a face that leans).
- **No rings up a long bone**: ten of them up a forearm eleven studs long is a cane. The radius and the ulna
  (`paint_arm`) get the line of a growth plate under the wrist, long narrow cracks (`BAR_CRACKS`, two or three
  pixels wide), wear, and **the grave's stain where the arm leaves the floor** (the game stands the hand with its
  elbow's end on the floor): two tones at the elbow, one above it, the upper edge ragged by 0 to 2 pixels, counted
  across the bone so it is the same line on every face. A growth line inside the stain was a third stripe there.
- **Rings on short bones are counted from a place of each piece's own**: started at each bone's foot, the rings of
  four hand bones side by side lay in line across the palm, the rungs of a ladder.
- **The lock has a keyhole** (`KEYHOLE`, on the flat found as the shackle's block farthest to the thumb's side):
  four pixels wide with a round head. Three wide over a stem of one read as the letter T.
- **Every edge that runs cornerwise is one pixel thin** (the Gargoyle's `Picture.thin` and `edge`, used for ridges,
  creases and a gem's facets). The lit row along the shackle's 45 degree corners is still a staircase against the
  straight mesh edge beside it: a diagonal in pixels is one.
- **The glow in the game**: `EmissiveTint` 140, 164, 255 (the skeleton's) at strength 1.4 (`build_local.luau`;
  compared at 2, 1.4 and 0.8 on `claws`): at the guards' 2 a claw's body burns to sky blue, at 1.4 it is the blue
  the hand has today and its point still burns white. The flat hand's is 0.5 tinted 235, 240, 255.
- **The lean pass finds nothing on the full hand** (the skeleton's `lean.lean`, run on every build): `hand.py` already
  leaves out what its own bone covers, and no two of its bones are one stiff piece. What the cut finds is the next
  sub-heading's.
- **Thin pale lines at the joints in a ror render are ror's** (it samples smooth: the Gargoyle's note).
- **The game step** is the next sub-heading's last bullet: the hand goes up as it is cut.

### The same hand cut to 13 pieces, its buried ends taken out (2026-12-13)

The user, on the painted hand: "optimize the skeletonhand model the most you can and take out all the bones we don't
really need that much. Just like we've done with the spider queen, the trex and the giantskeleton." Built into the
painted variant only (`pixel/`); `hand.py` builds the flat hand as before. **20 MeshParts to 13 (21 bones to 14),
1,833 triangles to 1,797, the map 320 x 124 to 256 x 152.** **In the game since the same day** (last bullet).

```
python3 pixel/hand_cut.py                 # what each cut moves, in the frames the game makes (studs)
python3 pixel/hand_cut.py bones           # what each bone turns between the poses
blender -b --factory-startup --python pixel/hand_pixel.py      # the hand on 13 pieces (HAND_PARTS=20, 17, 12, 8: another cut)
python3 pixel/hand_check.py [pieces]      # rays from outside in every pose: nothing seen was taken out
pixel/film_bench.sh 20 13                 # the cuts side by side through the game's blends, in place (from the repo's root)
pixel/film_cut.sh 20 13                   # the game's own graspFx on each, side by side
HAND_PARTS=13 LICH_RIGS_OUT=<file> python3 ../Lich/rigs.py     # the cut's bones and poses as lichRigs.luau holds them
```

- **Here a bone is a MeshPart the game moves itself** (`graspFx` on `lichFx.PoseRig`): no clip, three poses of one
  turn a bone (Claw, which is the rest pose, Reach, Smash), and every frame is one pose turned toward another bone by
  bone, the fingers each by a share of their own while it slides. So a cut is judged on those blends and nothing
  else: `hand_cut.frames` is every one `graspFx` makes (44 of them). What a part costs is a draw call, a `CFrame` in
  the one `BulkMoveTo` a frame, a mesh asset and a line in each pose.
- **What each cut moves** (worst corner on the worst frame; a claw's point):

  | Pieces | What goes | Worst corner | Claw's point | What is seen |
  | --- | --- | --- | --- | --- |
  | 17 | `Chain1`, `Chain2`, `Shard` (never turned: identity in all three poses) | 0 | 0 | nothing |
  | **13** | and each finger's FIRST bone (`IndexA` .. `LittleA`: 1 to 5 degrees between the poses) | 0.22 | 0.05 | nothing, at any distance filmed |
  | 12 | and the thumb's hand bone (`ThumbM`: 17 degrees) | 0.69 (thumb) | 0.09 | the thumb opens from its second joint: its root stays shut |
  | 8 | and each finger's last bone | 0.66 | 0.65 | flung wide, the fingers end in a hook where they were straight |
  | 7 | a finger one stiff piece | 2.6 | 2.6 | no finger opens or closes |

  The last joints in place of the first (the giant skeleton's cut for its guards' fingers) cost 0.61 and 0.56 here:
  **which joint is cheap is read off the poses, never carried over from another rig.** 13 is built; 12 and 8 are
  filmed beside the full hand (`preview/pixel/bones/Bench*_20_12.mp4`, `_20_8.mp4`) and wait for the user's word.
- **A bone that goes rides its host as it rests in Claw**, so Claw is the same corner for corner, and the bones left
  under it are turned again in Reach and Smash: each about its own joint, which now rides its new parent, to lie as
  near as it can to its own piece's corners, the next joint and its claw's point (least squares, the joint and the
  point counted as 24 corners each: `Cut.fit`). The forearm and the hand are never turned again: what rides them is
  carried where they were. The cut's poses are then blended exactly as the game blends them and measured against
  the full hand's blends, frame by frame.
- **The paint still reads every block by the bone the generator gave it** (`bone`, `bone0`; what carries it now is
  `part`): creases, shadows, a claw's seat and the shard's pool are the picked look's, pixel for pixel. Read by the
  merged bone, the shard would have cast a shadow on the hand it lights and every first knuckle taken a crease.
- **The skeleton's lean pass finds 8 triangles** once a first finger bone is one stiff piece with the hand: its
  foot's end, inside the hand bone's knob.
- **A foot's end that stays inside ANOTHER bone's knob goes too, proved frame by frame** (`hand_cut.feet`: 20
  triangles, the ends of the ten bones that still turn in a knob). `lean.py` asks only of a stiff piece ("a face
  covered only by another bone's piece stays: that piece moves off it"), but `hand.py`'s joints are closed at every
  angle, and on a hand the game poses itself "every angle" is a list: a face goes when no look out of it gets past
  the other pieces' blocks in the rest pose and in all 44 frames. The thumb's hand bone keeps its end: a look gets
  out of it.
- **Proved from outside** (`hand_check.py`): 540,000 rays at the whole hand in those 45 poses, before and after;
  none lands anywhere else (the landings are 0.00000 studs apart).
- **A shaft's ring that lies on the line between its neighbours goes** (`hand.py`'s `LEAN`, set by the painter
  and off for the flat hand, which builds face for face as before): the radius's lower ring is 0.3 of a pixel off
  that line (0.034 studs), 8 triangles. Its cracks and its stain are painted where they were (0.3% of a close-up's
  pixels differ): a picture's dice are thrown by its piece and the way it looks, never by its number. The ulna's
  is a whole pixel off (its bend to the wrist's knob) and stays.
- **Where the triangles are, and the one saving left**: 26 knobs (knuckles, bone heads, wrist bones, the lock) at
  about 42 each are 1,080 of the 1,797. Without the cut down their four upright corners (`HAND_KNOBS=square`) the
  hand is 1,389, and close up the wrist is a row of bricks and every knuckle a box: a corner's cut is only 0.8 to
  1.5 pixels deep, but its facet is what catches the light apart (`preview/pixel/knobs/knobs_wrist.png`,
  `knobs_fingers.png`: as it is on the left). `hand.py`'s `bead` was made because knobs with plain corners "read as
  a string of cubes", so it is offered, not built in. The other reliefs of about a pixel are outline, not surface: a
  finger bone's waist (1.2 pixels a side), a claw's flare over its bone (0.9), the shackle's rims (1.8). None was
  taken.
- **What the cut closes off**: the chain can never swing nor the shard bob or turn, and `hand.py`'s `Grab` pose
  (knuckles curled 50 to 58 degrees, unused by the ability) cannot be made. `hand.py` is not changed:
  `HAND_PARTS=17` builds the hand with its knuckles again.
- **Films**: `film_cut.sh` runs the Lich kit's harness (`Assets/effects/lich/preview_abilities.luau`, the real
  `graspFx`) with the painted hand in the flat one's place and each cut's own `lichRigs` (its fixed cameras keep
  the hand small: `Side`, `Slam`, `Near`, `Burst`); `film_bench.sh` stands the cuts in place through the same
  blends, through a long lens so every hand in the row is seen from the same side (`BenchPalm`, `BenchSide`,
  `BenchBack`). The first cut given is on the left; no text. **`ror video` under the game's Lighting draws the bone
  gold** (its colour grading): colour is judged on `game_views.py`'s stills, motion on the films.
- **`Lich/rigs.py` writes a cut** (`HAND_PARTS`, and `LICH_RIGS_OUT` to write somewhere else than the game's file):
  the cut's bones and fitted poses in the hand's place, with the file's formula checked against `hand.build`: what
  is never turned again 2e-6 studs off, the fingers 0.19 (Reach) and 0.22 (Smash). With neither set it writes the
  game's file as before.
- **A module named `cut` is the giant skeleton's** once its folder is on the path (the painter imports its `lean`):
  the hand's is `hand_cut.py`.
- **Blockbench**: both tabs (`SkeletonHandPixel`, `SkeletonHandPixelLeft`) reloaded on 14 groups, 39 meshes; another
  session's tab (`Zombie2`) was in front and was put back.
- **In the game (2026-12-13, the user: "upload the new optimized and pixelated skeletonhand model to the game with
  all its textures and animations")**: `Lich/export.py` now reads the hand from the painter's `local/manifest.json`
  and meshes as they are (corners and UVs equal to the painter's, each triangle's winding checked against its
  face's normal) and its own pair of maps; `build_models.luau` samples that pair `Pixelated` at glow 1.4 in the
  soul's blue (the local file draws the nearest-scaled copies); `rigs.py` writes the 13-piece cut by default. Model
  116982165975048, maps 128127562660000 (colour) and 136784673117603 (glow); every other part of
  `lich_models.rbxm` is as it was. The "animations" are `lichRigs.luau`'s three poses, which `graspFx` blends: no
  clip. `graspFx` needed no change (it finds the bones by name; nothing writes the hand's glow), nor
  `AbilityScenes` (it reads `Forearm`'s `Pivot`). The Grasp's icon is a prompt-made picture, not a render of the
  model: nothing to capture again. Seen in Studio after Rojo's sync: 13 MeshParts, meshes loaded, maps loaded at
  256 x 152 (Studio's viewport drew nothing on this machine; `ContentProvider:PreloadAsync` of a bare image id says
  Failure for the giant skeleton's live maps too, so it proves nothing: `CreateEditableImageAsync` read them).
  Judged on `Lich/preview/hand_*.png` (ror, the game's poses). Not playtested.

### A boss's young at the same pixel: a creature three pixels a thigh, a shell alight in its seams (the Spiderling and the Egg Sac, 2026-12-12)

`Assets/models/Bosses/Spider/pixel/young/young_pixel.py`, run in Blender on `Spider.blend` (never saved) with
`YOUNG=spiderling` or `YOUNG=egg`: the queen's method and picks on her young, asked for as "the pixelated look in our
style ... the most satisfying and juicier it can be". It writes `young/tex/<Name>Pixel_color.png`, `_emissive.png` and
`<Name>Pixel.blend` (the creature alone, at the game's size, ONE material on a UV map `Pixel`). **In the game since
the same day** (last bullets), **leaned further and cut to 16 bones each the next (next sub-heading).** `young.py` takes one creature out of the file and names every rigid piece, `views.py`
draws close-ups in Blender (`preview/pixel/young/renders/`), `game_views.py` before and after in ror under the game's
Lighting with no text (`preview/pixel/young/game/<Name>_pair_*.png`), `turn.py` films one turning with its Idle
(`preview/pixel/young/<Name>_turn.mp4`), `density.py` reads 7.98 a stud on both (the game draws both at scale 1).

- **The Spiderling is modelled at the queen's size and exported at 0.22**: `young.take` brings rig, mesh and every
  clip's translations to the game's size first, so the painter's unit is a stud and the painted file needs no scale.
  **Both live in a collection hidden in the file, and nothing in a hidden collection can be selected**: an export of
  "everything selected" wrote a 4 KB FBX with no error. `take` moves them to the scene's own collection and
  `export_game.py` stops if the rig and its mesh are not both selected.
- **A generator's pieces are named, not guessed** (the skeleton's rule): every piece is a closed island on one bone,
  so its kind is its bone, its material and its corner count (`young.tag`: skull, eye, fang, bar, block, spike,
  blade, core, ring, yolk, shell; plate, cap, puck, brick), written as a number a face (the mesh attribute `piece`),
  which the lean pass's cuts and joins carry through.
- **At 8 a stud a creature 5.9 studs across is small**: a thigh is 3 pixels wide and its cut corner half a pixel, the
  skull 15 x 10 x 10, an eye 4. **Most of its paint is a tone a facet** (a bar's top, cut corner, side and underside
  are four tones, which rounds it). **A rim needs room**: a lit row only on a face 3 pixels across the edge, a dark
  one on 4, a crease or a shadow on 6 and never on what looks down; with the queen's rules every face was all rim.
  **A face under a pixel and a half wide is painted over every pixel it touches**: it covers no pixel's middle.
- **Its marks are few and big.** The eyes: the front the game's red, the facets round it a tone by where they look
  (lit above, deep under), ONE white pixel nearest the light with a pale one beside it, on the front's own rim (the
  facets round it are red, so it is no chip of bone), **rows level with the world** (an octagon's eight edges vote
  for a diamond). The yolk and the thorax's core: a tone a facet, one tone down against the bone over it, a
  two-pixel spark on one facet in two. Blades, thorns and fangs are ivory: the bone a tone lighter, stained where
  they leave the joint, white along the point, bands counted on the picture's own rows (the T-Rex's crystal).
- **What did not carry from the queen at this size**: lit rows along every ridge of the yolk met in fours at each
  corner and drew crosses; her core's two bands by distance to the bone followed the shell's broken teeth and drew
  another; a dark socket ring round each eye came out a stepped blot (the gem is sunk in the skull at a tilt).
- **What looks AWAY from a fire is never lit, however near**: the shell's outer face is a pixel off the yolk under
  it and came out in orange blots. **A wall beside a fire is lit while it is against it** (the side of a seam, the
  shell's broken edge: it looks along the fire, not at it). **A piece that walks off a fire is never lit by it**
  (`LIT_BY`: the yolk lights the shell and the thorax, never a leg).
- **The egg is lit ROUND its axis** (above, a little out, to one hand): it is seen from every side, and under one
  sun half its plates had their dark rims toward the player. Nothing on it is mirrored (each plate leans its own way).
- **Its yolk is hot wherever it shows** (a ray out from its middle that meets no plate: tone 2), hotter where three
  seams meet, the game's red two pixels under the plates' rims and deep beyond, so a seam that opens on a heartbeat
  opens onto a fire with a bright heart. With only a seam's middle hot the seams were duller than the flat egg's
  Neon. The plates' inner sides are one deep tone lit evenly (by distance to the yolk's eight flat sides: a checker).
- **Only ANOTHER piece shades a face**: a ray up from the foot of a plate meets that plate's own faces from behind
  on one pixel and not the next, a checker again; and a plate's foot, which looks down at its brick, is left plain.
- **The nest's bricks carry the maps' stud in pixels** (a square ring with cut corners, a tone down over and on its
  left, two under and on its right): a tone up and a tone down did not show under the game's light. The `Stud` part
  and its Texture (rbxassetid://7447638591) are gone: the bricks are in the one mesh and the one map.
- **Lean** (the T-Rex's `lean.py`, proved by `young/lean_check.py`): the Spiderling 2,268 triangles to 2,084 (124
  never seen: the core under its rings, the gems' and the bars' sunk ends; 60 from flat faces joined), the egg 916
  to 904. 480,000 and 510,000 rays, none lands anywhere else. Where the Spiderling's are: the twelve joint blocks
  720, the bars 264, thorns 216, blades 204. Maps: 64 x 100 (6,069 pixels) and 64 x 308 (17,414), 24 colours each.
- **Bones** (`young/bone_cost.py`: each piece carried by its parent as the Idle's first frame holds it, worst corner
  on the worst frame, studs): the Spiderling's six `Tarsus` 0.00 in Idle, Walk, Bite and Death, and no code names
  them, so they go (`young.CUT`, 23 to 17, the blades riding their shins; the cut stops if any clip moves one).
  Next is `Shell` (0.03 to 0.14 at the game's size: its bob on the yolk; cut the next day), then the belly and the
  head (0.4), then the legs (a stud and more). The egg keeps its 18: its
  cheapest is `Core`, the yolk's throb (0.05 studs; cutting it means baking its Idle again for the two legs that
  hang from it), and every plate parts 0.2 to 0.5.
- **No clip went up again**: every bone that stays rests where it did (`young/fbx_check.py`: rests 0.00000 apart,
  every corner read back on its bone and its place on the map), so the game's five clips play on the new rigs.
- **The game step (done 2026-12-12)**: `young/export_game.py` (ONE mesh `Bone`, cut to triangles, one plain
  material, a sliver for the skinless `Root` and `Sac`), `young/upload.py --go` (two Models and four Decals:
  `young/fbx/ids.json`, Assets/README.md), `anim/place_build.py egg spiderling` in the Game place (white
  SmoothPlastic under a SurfaceAppearance, `Pixelated`, the glow tinted 255, 58, 42 at strength 1, as hers), then
  `tools/studio_copy.py game lobby|afk` for both models; all three places saved. No game code changed.
- **Checked in the Game place**: in Edit every clip loads at its length and drives every bone but `Root` (16 of 17,
  17 of 18); in a playtest, by a probe Script calling `EnemiesService.Spawn` (what `enemy spawn` calls), two eggs
  played Idle and four Spiderlings Idle, Walk and Bite as one painted part each with no blank mesh, their Death ran
  to its end, the eggs popped, and neither side logged an error. **Not seen by eye in the game, and her Brood itself
  (laid, hatched by her) was not played.** Still the flat models': the Index's pictures (`EnemyEggSac`,
  `EnemySpiderling`, rendered by `Assets/ui/rendered/build.py`).

### The young leaned for their paint and cut to 16 bones each (2026-12-13)

The user, on the painted young: "optimize the spiderling and eggsac model the most you can and take out all the bones
we don't really need that much. Just like we've done with the spider queen and the trex." Built into the painted
variants only; the flat models and `Spider.blend` are untouched, and the first painted build is kept whole in
`pixel/young/full/` (files, maps, `fbx/ids.json`; its renders in `preview/pixel/young/full/`). **The Spiderling: 2,084
triangles to 816, 17 bones to 16 (of the file's 23), the map 64 x 100 to 64 x 80. The egg: 904 triangles kept, 18
bones to 16.** Up to twelve Spiderlings and four eggs stand at once. Uploaded and in the game (last bullets).

```
YOUNG=spiderling blender -b Assets/models/Bosses/Spider/Spider.blend --python .../pixel/young/young_pixel.py
YOUNG=egg        blender -b ...                         # the lean builds (YOUNG_FIRST=1: the first painted one's)
blender -b .../young/full/EggSacPixel.blend --python .../young/cut_cost.py     # what a merge of bones costs
python3 .../young/game_views.py lean                    # first painted (left) beside lean (right), in ror
python3 .../young/film_cut.py egg Idle hole             # a clip on the old bones beside the new, no text
blender -b .../young/SpiderlingPixel.blend --python .../young/export_game.py -- .../young/fbx   # rig and clips
blender -b .../young/SpiderlingPixel.blend --python .../young/clips_check.py -- .../young/fbx   # read back
```

- **The bosses' lean pass had already had its turn** (184 triangles the day before). **On a generator's model the
  saving is what the paint can now carry** (the Gargoyle's rule): the Spiderling is modelled at the queen's size and
  drawn at 0.22, so a unit of its generator is 1.76 pixels of its map and most of its relief is under one.
  `anim/build_spiderling.py` has a `PAINTED` switch (off, it builds `Spider.blend`'s mesh corner for corner: `young.py`
  checks that on every run before it builds the painted one in memory). Painted, by what each cut measured:
  a joint block's cut corners (0.46 of a pixel) and chamfered ends (0.5): a plain box, 720 triangles to 144; a
  thorn's bulge (0.1): four sides to a point, 216 to 48; the blade's five stations to its root, its bow's far point
  and its point (0.2 off that line, the 0.8 bow kept), 204 to 72; a bar's cut corners (0.4): four sides, 264 to 120;
  the three rings' chamfers (0.44) and the two gaps between them (0.8 wide, the core 1.2 under): ONE band with the
  gaps drawn, 240 to 28; the crown's last step (0.35): 24.
- **A gap between two rings is a drawn row of fire** (`paint_band`, `young.SEAMS` from the generator): the row of
  pixels nearest the gap's middle, on the neon ramp, in the glow map. **A drawn gap is seen from everywhere, a
  modelled one only from square on**: in the game's red the two lines were the brightest thing on its back from
  behind, where the modelled gaps hardly showed, so they are a tone under it (4, 5 under the body).
- **A fire lights what is beside it from where it is WHOLE** (`BVH_FIRE`, taken before the lean pass): with the yolk's
  faces under the shell gone, the nearest fire to the shell's back was the rim of a face off to one side, which the
  shell does not look away from, and the orange blots were back. And the band is not lit by the yolk (`LIT_BY`): the
  top of its last ring was one pink rectangle.
- **From a match's 12 studs the first build and the lean one are the same picture** (`preview/pixel/young/lean/
  Spiderling_pair_match12.png`). Close up the joints are plain boxes where they were knuckles
  (`Spiderling_pair_hero.png`): that is the trade, said to the user. Cut corners on the twelve blocks alone would be
  192 triangles back.
- **The egg's plates were tried and put back.** A plate's edge ring measured 0.7 of a pixel off a single wall from
  its face's rim to its back's (904 triangles to 700), and from a match's distance the egg was another egg: the wall
  now looks OUT 27 degrees, so every plate wore a dark frame and read as a loose slab, and the cap a collar. **A
  measure under a pixel says a cut is worth trying; a face that turns toward the player is seen at any size.** Its
  maps came out byte for byte the first build's, so its two Decals are the same assets.
- **Bones, the Spiderling** (`cut_cost.py`: a group carried as one stiff piece laid each frame as near all of it as
  one piece can be, worst corner on the worst frame, studs): the shell riding the belly 0.13 in the Bite, 0.05 and
  under in the Idle, the Walk and the Death: it goes (`young.RIDE`), and with it the lean pass finds the shell's
  inner layer and the yolk under it (the shell 144 triangles to 117, the yolk 80 to 59). Kept: a leg stiff from the
  hip 0.33 to 0.71 in the Walk and 1.4 to 1.6 in the Death (its curl), the belly on the thorax 0.49 in the Bite, the
  head 0.37. (The day before's numbers for these, 0.15 to 1.78, were read before the 0.22 was applied.)
- **Bones, the egg**: `Sac` held no skin and only carried the whole egg's sway, so what hung from it hangs from
  `Root` with the sway in each one's own move (`young.GONE`: nothing drawn moves). `Core` goes: the yolk is on
  `Root`, still (0.14 at its top corner: its 0.05 throb and the sway, behind the plates). 18 to 16.
- **10 was built and looked at, and not taken** (`YOUNG_EGG_BONES=10`: each high plate on the low one to its left,
  the pair fitted): 0.13 to 0.17 off on the beat, 0.23 to 0.28 with a leg out. The beat runs from the low ring to the
  high one 0.05 s later, and that lag is what throws the crack between them open; a pair moves as one, so half the
  crack stays shut and the beat reads half as strong (stills at the beat's peak; `preview/pixel/young/bones/
  EggSac_Idle_hole_10.mp4`, 18 bones on the left). **A mean over a clip hides a beat**: the pairs' mean was 0.014
  studs because the egg rests between beats; price a cut on the frames where the thing moves.
- **The egg's Idle is made again, never edited** (`young.egg_moves`): `anim/build_egg.py`'s Idle is now a law of
  time (`moves(t, at)`, each bone's rigid move; its own `idle` keys from it: run on `Spider.blend`, the mesh's 516
  corners and the clip's 102 curves come out 0.0 from the file's), and the cut rig's
  clip is that law's moves in the rig's space, keyed under `Root`. The Spiderling's four clips lose the curves of
  the bones that are gone and nothing else.
- **A mesh holds its vertex groups' names**: `ob.data = new_mesh` leaves the object with none, and
  `ob.vertex_groups.clear()` on a mesh that came with weights drops the weights (every piece read as boneless).
- **A file kept beside its own `tex/` must be shown with those maps** (`views.py`, `export_local.py`): the first
  build's files were saved pointing at `young/tex`, which holds the lean maps now.
- **Blender exits 0 on a Python error**, and a script that `exec`s another shares its globals (`VIEWS` was
  overwritten): `film_cut.py` stops if a render left no frame. **`pkill -f <script>` kills the shell whose command
  line names that script**: stop a render by its task or its pid.
- **Checks**: `lean_check.py` 450,000 rays at the Spiderling's 15 pieces and 480,000 at the egg's 16, none lands
  anywhere else; `density.py` 7.98 a stud on both; `fbx_check.py` (16 bones each, all with skin but the Spiderling's
  `Root` sliver, every corner on its bone and its place on the map) and `clips_check.py` (the five clips read back
  0.00000 studs from the files' actions, the same bones and frames): PASS.
- **The game step (done 2026-12-13)**: `upload.py --go` (two Models, the Spiderling's two maps, five Animations:
  `young/fbx/ids.json`, Assets/README.md), `anim/place_build.py egg spiderling` (each rig with clips of its own now),
  `tools/studio_copy.py game lobby|afk` for both models; Game, Lobby and AFK saved. No game code changed: nothing
  names a bone of either. In Edit every clip loads at its length with poses for all 16 bones and for no bone that is
  gone. In a playtest of the Game place, by the probe Script of the day before (`EnemiesService.Spawn`): two eggs
  playing Idle and four Spiderlings Idle, Walk and Bite as one painted part of 16 bones each, no blank mesh, the
  Death to its end, no error on either side. (Played with the gaps still in the game's red; the maps alone changed
  after.) **Not seen by eye in the game; her Brood itself was not played.** Still the flat models': the Index's
  pictures.

### An R6 horde enemy: sculpted parts, restrained paint, one neon (the normal zombie's five designs, 2026-12-13)

`Assets/models/Enemies/Zombie/zombie.py` (Models.md section 92, whose method comes first). The body is on the pixel
grid by construction (a unit a pixel, 8 a stud) and is painted by the events' kit: `totem_pixel.Picture`, one
picture for every flat of every piece, packed by `pod.pack` into a 64 x 144 colour map and its glow map. A painter
is a function a `kind` of piece (`PAINTERS`); it writes a tone for each pixel of a picture.

- **The paint finishes the shape; it never stands in for it.** Shape: the brow, the jaws, cloth over flesh, a
  hole and what is in it, bone, crystals, hair, a cuff, a collar, a tie, a sewn patch, a shoe. Paint: the eyes (two
  rows in the slot between the brow and the upper jaw), the nose's two holes, the teeth (a pixel a tooth), the
  mouth's dark, the gaps between fingers, a hem's last row, a belt and its buckle, stitches, a pocket, a zip's
  teeth, a crease, a scar, what a crystal tore, a torn end gone dark, what is alight in the skin. Round 2 was
  a face of paint on a bare box and round 3 a face of paint on a cylinder: both were sent back.
- **The palette is one skin, one neon, two cloths, bone** (the bosses' "one colour and a neon"): each ramp eight
  tones light to dark, the hue turning as it darkens so a dark tone is never the light one with grey in it.

  | Ramp | Tones, light to dark | On |
  | --- | --- | --- |
  | `skin` | `#e9f7b4 #c3dd8c #9dc474 #7ba862 #5f8c58 #487250 #335648 #213b3a` | flesh (sage, teal in its shade) |
  | `fire` | `#f6ffd2 #e0ff8a #b2f43a #7ee01e #52b814 #368c14 #226418 #16441c` | crystals, eyes, what is alight |
  | `cloth` | `#a79ad0 #8577b8 #685b9c #514680 #3f3668 #302950 #221d3c #16122a` | trousers, a jacket, a tie, a beanie |
  | `shirt` | `#e4dcee #c6bcd8 #a59abe #867ba2 #6a6086 #51496a #3a344e #262236` | shirt, sleeves, a tee, rags |
  | `bone` | `#fffdf0 #fbf2da #f2e3c0 #e6d0a8 #d6ba92 #c09d7b #9a7462 #69484d` | bones, ribs, the skull (the bosses') |
  | `ivory` | `#ffffff #fffdf4 #f8f1de #ecdfc2 #d9c6a2 #bfa482 #9a7462 #69484d` | teeth |
  | `soot` | `#8d8296 #70657a #574d61 #42394b #322a3a #241e2b #18131d #0e0b12` | hair, a shoe, a boot |
  | `pit` (5) | `#4c7a1c #345818 #223c15 #152712 #0c170d` | inside a hole, round a crystal's foot |
  | `dark` (5) | `#2c2434 #201a28 #16121d #0e0b14 #07050b` | the mouth, a torn end |

  A new enemy on this body changes `skin`, `fire` and the cloths and keeps the rest. Two more colourways are in
  `LOOKS` (`ZOMBIE_LOOK`): `Plague` (the fire a hot pink, rags slate) and `Cadaver` (grey-blue skin, brown rags).
- **A face's tone is where it looks, by the kit** (`Picture.base`, `tone_of`): 1 up, 2 a slope (a cut top edge), 3 a
  wall, 4 a cut corner (an upright bevel), 5 and 6 down, 7 a crease. So every bevel is a lit or a dark line by
  rule and no outline is ever painted. Skin is held to 6 (`min(p.base, 6)`); cloth's top is 3 and its foot 6.
- **The model's depth is painted from the model** (`shade`): a tone down beside another piece's foot, one more for
  each of the two rows under whatever stands over them. A hem, the brow, the jaws, a cuff and a crystal darken
  what is under them without a line of paint for it. Crystals take none (`BRIGHT`).
- **Cloth ends a tone down** (`hem`: each column's last pixel). On a torn slant that is the tear's steps.
- **Where a crystal comes through** (`burst`, for every crystal on the picture's bone): the hole is `pit` 0, one
  pixel round it `pit` 2, and only on the face it stands on. A skull cracks and does not tear (`hole=False`: a rim
  three tones down in its own ramp). The floor of a hollow crystals stand in (`lit_floor`) is `pit` 3, `pit` 1
  within 1.8 pixels of a foot and `pit` 0 within 0.7.
- **A torn end** (`ragged`; dark, never red): its last pixel `dark` 0, the next two tones down, a third at random one down. Where
  crystals grow out of the end it is lit by them instead (`pit` 1, then a tone down): raw dark over crystals read
  as a black bracelet.
- **What glows is the map's twin** (the emissive mask, Models.md 18): `GLOW` by tone for `fire` (1, 1, 1, 0.95, 0.8,
  0.6, 0.4, 0.25) and a little for `pit` (0.5, 0.3, 0.16, 0.06, 0); `EmissiveTint` 128, 230, 30 (a step greener than
  `fire`'s third tone, so it burns lime and not yellow), strength 1. Alight: the crystals, the eyes, a mouth
  (`jaw=glow`), veins up a forearm (single `fire` pixels, dim at the elbow and bright at the hand), a sore on a tee,
  specks in bare skin round crystals (`specks`: `fire` 5 on 12% of the pixels 1 to 2.8 out).
- **A mark is placed in the model's pixels, not the picture's** (`stamp(p, rows, x, y)`: a letter a pixel from the
  cell (x, y) of the piece's own frame, `cell`). Pictures split and merge as the geometry changes; a mark placed
  by the picture's rows moves when they do. `KEY` is the letters: `.` nothing, `+ - =` one lighter, one and two
  darker, and a letter for a tone of another ramp (`B b` bone, `I i` ivory, `W G g F f` fire light to dark, `K k`
  dark, `p q r` pit, `l L C c x` cloth, `U T t u` shirt, `S h s` skin). On the head a mark goes by its column
  round the head and its row down the wall (`strip`, `column`: 0 is the first column right of the front's middle).
- **The face is the wall's five rows** (the head's wall is 5 pixels tall, 32 round): row 0 under the brow, blank;
  rows 1 and 2 the eyes, `FF=..=FF` and `=Fg..gF=` (each eye a slant down toward the nose, its hot pixel the
  corner nearest it), the nose's two holes `...kk...` laid on row 2; row 3 behind the upper jaw; row 4 the mouth,
  `.KKKKKK.` (or the fire). Teeth are on the jaws' own pictures: a pixel a tooth, `ivory` 1 and 3 by turns, one
  gone. **The user kept these eyes of six** ("I like the eyes of the default Zombie go with those"). Sent back
  first: two dark squares with a lime bar and a pale pixel in each ("The eyes look strange").
- **A crystal** (`paint_crystal`): a tone a facet by how it meets the light (2, 3, 4), two deeper at its foot and
  one over that, white at its point.
- **A picture a block where the paint depends on the block** (`ALONE`; the jacket's two halves by `role`): two
  coplanar faces of one piece are one picture, painted as its first block.
- **Painted, seen, and taken out** (each read as something else at 8 pixels a stud):

  | What was painted | What it read as | Now |
  | --- | --- | --- |
  | a collar's V in paint under the chin | a goatee | no painted collar; a collar is two flaps |
  | a patch of scattered pale pixels | a die | a solid paler square, or a piece with a stitch every other edge pixel |
  | the nose as a dark bar | a black bar across the face | two holes between the eyes' feet |
  | two tones in a check inside an eye | teeth | one tone a row |
  | a zip's teeth in bone and black | a ladder | one paler pixel every other row |
  | infection specks on 28% of 3.4 pixels round a crystal | moss | 12% of 2.8 |
  | a parting as a line of skin on a hair cap | green patches | hair is clumps; the scalp shows between them |
  | boot laces as an X | buttons | two short rows |
  | raw dark where an arm ends in crystals | a black bracelet | lit by the crystals |
- **Checklist**: the ramps above or a new skin, fire and cloths in the same eight-tone form; a painter a kind that
  sets the tone by the face's way, then `hem` for cloth, its few marks by `stamp`, then `burst`; nothing that a
  piece could be; every glow on `fire` or `pit`; the map measured (`tools/pixel_density.py --units 8 --scale 1`:
  8.0); seen beside a boss's pixel render and at a match's distances (`preview/match.png`) before it is shown.

- **The mummy on the same body** (`Assets/models/Enemies/Mummy/mummy.py`, Models.md 93): `shirt` and `cloth` are
  two linens (`#fffbea #faefd0 #eedcb4 #dcc69c #c4aa88 #a08674 #74605c #463842` and a dustier one for the legs),
  `skin` is dried flesh, dark so the linen stands off it (`#a98a78` down to `#181120`), `fire` a turquoise
  (`#ecfffb #b4fff0 #62f4dc #22dcc6 #12b4aa #0e888c #0c606e #0a4252`, `EmissiveTint` 40, 235, 205), and two ramps
  for the grave goods, `gold` and `lapis`, neither alight. A wrap's windings are one row in four a tone down,
  stepping a pixel every four across (`windings`); every two read as bricks. The eye slot is `dark` from end to end
  under the brow, so the zombie's eyes burn in it. There is no mouth (it is strapped: a piece). **No glow map is
  written for an enemy** (Models.md 93, step 11: a skinned mesh in a crowd; CLAUDE.md, "Enemies and navigation"), so
  "alight" means painted in `fire`'s bright tones (the eyes are `fire` 1 and 2, a tone up from the zombie's) and the
  `EmissiveTint` above is unused. Painted so: the eyes, the cut stones, a hollow's floor round
  what stands in it; a scarab's seam is gold, not fire (alight it read as a circuit).
  Painted, seen and changed: windings a pixel down every two across (bricks: one every four); linen two tones too
  dark (sacking: the wall's tone is `#dcc69c`); bare skull in `bone` on a linen head (no different: dried scalp in
  `skin`); a rule of dots on the back of the head (polka dots: rows that step); a false beard in `lapis` with gold
  rows standing out of the mouth (a party blower: gold, braided blue, hung under the chin); a gold band on a wall
  tipped down took the gold's dark by rule (given tone 2 by hand). A piece that continues another (`tail`) takes its
  source's `kind`, so one painter paints both and the windings run on across the join.

- **The mummies' other types** (Models.md 94, the same file): one more ramp, `onyx` (`#77708c #575170 #423d58 #322e46
  #262336 #1c1a29 #13121d #0b0a12`: a jackal's mask, a staff's ebony, a jar's lid, the Embalmer's apron); a strap is
  `skin`'s ramp a tone up; the Priest's robe is `lapis` with a fold a tone down every fourth column and a gold hem.
  Painted, seen and changed: a disc six pixels across with a paler heart (a medical cross, then a button: one bright
  tone, a rim, a glint in a corner); the carved face's nose over its mouth (a T) and a paler pixel between its eyes (a
  third eye): two long eyes and a mouth; chevrons of feathers on a panel five rows tall (a checker: rows of dashes).
  Round 2: a pair is painted as a pair (the jackal's ears' gold by each ear's own middle, counted out from the head's,
  not by the picture's middle column; the stole's two ends' blue edge on each one's outer side); the curse's stone
  is cut and painted a tone a facet (its tables tone 2: a table that big in the stones' tone 1 is a pale plate); the
  staff's crystals are the zombie's (`paint_crystal`).

- **The mummies' Fast, a bronze tomb cat** (Models.md 95, the same file; its two ramps are added only when it is
  built, so every other mummy's map is unchanged): `bronze` (`#dcc07c #b09452 #866e3e #645234 #4c3e2e #3a2e29 #2a2125
  #1b151b`: dark and a little olive, so the gold on it stays a second colour) and `verd`, its verdigris (`#b8f0d0
  #8fdcb6 #6cc09c #4fa184 #3c8270 #2e665e #224c4c #18353a`: greener and duller than `fire`, so nothing green on it is
  taken for something alight). **"Gone green at its edges" is three places, by rule** (`patina`): runs two pixels long
  up a cut corner (60% of them, `verd` 4, a third of those `verd` 3), some pixels of a face's last row (30%, `verd`
  5), and half the pixels in the two rows under another piece. Painted, seen and changed: verdigris at random on
  every edge of every face (camouflage: the three places above); a warmer, lighter bronze with gold anklets (a gold
  thing at 30 studs: darker and olive, the anklets out); a gold nose over a dark mouth (a beak: the muzzle's end's top
  row is dark); the inside of an ear as a column by the ear's middle (bands across a leant ear: everything inside a
  rim a pixel wide, two tones down).

### A family of creatures that are not R6: one bone paint in one file (the Spider Queen's cave, 2026-12-23)

The user on seven makers' seven paints: "All of their textures don't go with how the textures of the mummies or the infested miners are." A tone a facet with random darker squares reads as cut tan rock. So **one file paints the family's bone and every maker imports it** (`Enemies/Infested/coat.py`): pale cream (mean tone 2.4 to
3.3, `python3 coat.py <Model>.bbmodel` measures it), thin growth lines that all run ONE way along the thing (across a limb, round a ring, along a plate's worn edge), edges worn pale, roots stained, a crack or two; never a lone square. Big plates: lines two pixels wide, six apart. Every other material is taken from the family's model that has it. `paint_sheet.py`
lays the new one beside two mummies, two miners and the crawler at one scale: did one hand paint them all? Models.md 134.

### A thing 14 pixels tall on a faceted generator's blocks (the Spitter Pod's seed, 2026-12-13)

`Assets/models/Abilities/SpitterSeed/pixel/seed_pixel.py` (plain Python, no Blender): it imports `../seed.py`, builds
the seed and paints every flat with the Cursed Totem's `Picture` and packer (`totem_pixel.py`: the seed is on the same
block kit, so a block only needs to keep its frame, `Kept`). The pod's colours at tone 3 of each ramp. `SEED_LOOK=plain`
paints a tone a flat and nothing else. Models.md section 69 has the files and the game step.

- **At 8 a stud the seed is 14 pixels tall and every flat holds 2 to 8 pixels**, so a mark of one pixel is a third of
  a facet: what a bigger model gets by rule (a lit lip along a crack, the glow on a crack's walls, a glint) is placed
  here pixel by pixel, and most of the look is a tone a flat. The relics' lesson, on a model not made for the grid.
- **A wedge's distance is not an edge's**: the sap is a wedge from the seed's axis out to the crack, so "within a pixel
  of the sap" took most of each lobe. A crack's lip is measured round the husk from the crack's own edge
  (`crack_off`), and only where the crack is widest.
- **A crack is a dark slit with the sap in it**: its walls lit by the sap were one green slab the height of the seed.
  Only the wall pixel against the sap at the waist is lit. **The sap stays its lime**, white only where the crack is
  widest (then its palest, `#f6ffc8`: a whole pixel of white on a seed this size is a sticker); with a white heart a
  crack read pale from a match's distance, where it is the seed's tell.
- **The game's colour grading burns the plum's light tone to white** (ror under the game's Lighting): the husk is a
  tone under the other materials, the lips beside a crack one tone over their facet in a faintly lit copy of the
  plum's ramp (glow 0.22 at most: at 0.5 they burned white), and the one glint goes on a facet of 5 pixels or more
  (on one of 2 it was half the facet).
- **Nothing darker than tone 5**: it spins as it flies, and its far side is what its thrower sees.
- **The bud's heart is one pixel**, on its facet toward the light: one a facet was a white bulb.

### Eight shards 14 to 39 pixels tall in the crystal's paint (the kill's shards, 2026-12-20)

`Assets/models/Shards/shards.py` (Models.md section 123): the meteor crystal's `paint_gem` rules on stones a fifth of its
size, a ramp a type round its `TShard.Color`.

- **Carry the family's paint over whole, then judge it**: calmed for the small size (no bands, no shoulder line) the
  shards read plainer than the crystal beside them; with every rule of the crystal's (bands lighter toward the point and
  darker toward the break, slanted one pixel up every two across, a lit edge, the pale shoulder line, a bar of shine)
  they read as its pieces.
- **A break is the darkest thing on a shard**: tone 6 inside a tone-4 rim, a few tone-2 chips in it, every face round it
  kept off its tone; a table is the lightest.
- **A face under 7 pixels across takes no lit edge** (the burst's spikes were stripes); its shoulder line is a tone up,
  not two.

### Ten passives at 20 a stud, one finish for the set (Models.md 125, 2026-12-20)

**NOT THE STYLE ANY MORE** (all ten remade in "Small things in the bosses' paint"): its polish and flat tones are the plain look. That a set shares one finish holds.

`Assets/models/TraderRobot/goods/passives.py`, on the potions' painters. The user judges a set side by side: "the armor
doesn't look like something as the regeneration or life steal ... make it have coherence".

- **One finish on every piece of a set** (`polish`, wrapped round a painter by `gloss`): the cut hearts' own, a facet's
  edge toward the light a tone up, its far edge a tone down, a slanted bar of shine two pixels wide across a wide lit
  facet. **Never on a hull the kit cut into triangles** (a shoe's side, a magnet's flat, the shield's facets): each
  triangle took its own edge and the face read as noise. Such a face stays one tone, or is rebuilt as real facets first.
- **A cut stone's table takes its body's tone** (`stone(table_tone=)`), its glint a stamp by its upper corner on the
  half toward the light: two tones up the table was a pale patch with a stepped outline.
- **An icon's shines are painted where the icon has them**: the shield's white sliver down the ridge's lit side and
  deep one down its far side, one glint, nothing else (rivets and bands of shine were not the icon's).
- **A lit line along a bent bar is worked out from the bar's own middle line** (`np.hypot` from the arc's centre), never
  from each stretch's picture: `left == 0` drew a tick at every bend of the magnet.
- **A mark near white on a light face goes on another ramp with its shadow a pixel under it** (the tag's percent was
  tone 0 on tone 1 and could not be seen), placed by where it is clear (past the hole, short of the blades), never by
  the picture's middle.

### A face of 16 x 10 on a small screen (the Mini GOOBER, 2026-12-21)

`Assets/models/Equipment/MiniGoober/face/faces.py` (15 cells; `face/preview/before_after.png` is its three rounds side
by side). The screen is 1.0 x 0.625 studs on a model painted at 8 a stud.

- **A face is drawn at 16 a stud whatever its model's pixel is** (the user's rule, memory
  `character-faces-in-pixels`; section 1's one exception). Rounds 1 and 2 drew it at the model's 8 (8 x 5): round 1's
  panic eyes, squares with a hole, read as "9" and "P" and its glad eyes touched the screen's edges; round 2 kept a
  dark margin, which left 6 x 3, and its glad face was a squiggle at the shop's size. No rule of drawing saves 8 x 5:
  two arches, a gap and a margin are 9 columns.
- **A miniature's face is its source's faces drawn again by hand for its grid, never scaled**: GOOBER's own shapes
  (the pill eyes with a glint, the two arches over a smile, the rings round a pupil for alarm) at 4 or 5 pixels an eye.
- **A dark pixel between anything lit and the screen's edge, and between any two features, corners too**: the
  generator asserts both (it counts the groups of lit pixels that touch: two eyes and a mouth are three). Eyes over a
  mouth with no dark row between were one "U".
- **No hole with a tail** (a digit or a letter). A wide-open eye is a ring round a pupil, which reads as an eye; a
  ring alone is an "O".
- **Judge every cell at the size the match camera draws it and on the worn model**, beside its large drawing: the
  sheet draws each cell twice.

### Small things in the bosses' paint (the relics' round 5, 2026-12-22): THE STYLE of a new texture

`Assets/models/Relics/kit5.py` (Models.md 131). How every new model is painted unless the user asks for another style
(Models.md, "The house style"); the first six were called "awesome", after eighteen it was settled, then the passives and the potions were remade in it and passed.

- **The paint runs on round every corner** (Models.md 135): the shared grid first, then the paint. A band, a ring, a liquid's line or an edge line that stops or steps at an edge of the mesh is a fault, however good
  each side looks alone. Chance (a wobble, a dash) is still at the edges. **And nothing is given up for it**: a hem, a vein, a rim, a shadow under a piece, a pattern of cells that comes out as teeth is LAID straight (135's table says how for each), never left
  out, moved onto the next flat or cut to a stripe.

- **Every face of 40 pixels or more has something drawn on it, and nothing is noise**: one tone never over 80% of it, lone pixels
  under about 3% of the model. The build prints both.
- **An order of importance a surface**: a field in three or four clean steps, ONE kind of line, one or two accents. A petal: four steps
  from a dark throat to a pale tip, each step's edge lying ON a side vein so step and vein are one line; a midrib; a pale hem; one
  sore on two petals of ten. First try, with three purples of blotches and a sore on each petal: the veins were lost.
- **Skin on bones** (the bat wing): one field, a tone darker along its own finger and round the wrist, ONE vein with a short branch, one
  broad light patch where it is thinnest, a hem and a hole's rim of one dark pixel. A pale line inside the hem and a pale ring round
  a hole were scribble, and so was the kit's stepped shadow: none on skin.
- **Points** (`point_paint`, the Gargoyle's): a tone a facet by the light, two tones of stain at the root in ragged steps, a tone up past
  0.7, white at the tip, the ridge one pixel thin.
- **Craters are eight-sided**: a dark floor, a darker crescent on the side toward the light, the far rim lit. Ragged patches on a ball
  are continents.
- **Wax**: the body darker than what runs over it, each drip lit down one edge with its shadow on the wall beside it; the top lit through by the
  flame in two ragged steps. **A face in a flame** is dark hollows on the white-hot part, and its halo is kept low (0.6) or it greys.
- **Gold** (the game's coin): a lit rim, a sunk orange field with its groove, the mark raised and pale with its shadow down and right; a cut
  or bite is raw darker gold with one lit line.
- **Fire behind a carving** (the bomb's face): yellow-white deep in, orange to red up the cut walls, a hot chipped rim, ONE step of plum-warm iron, then cold iron; the
  teeth dark against it. **Ember in a split** (the beetle): gold in the middle to deep orange, dark crust seams, its light on the cases' inner walls only.
- **Lines that slant** are drawn along the piece's own run (`loft` sets each block's `chain`, or a frame turned to the line): level rows make a slanted
  crease, ray or barb a staircase of dots.
- **An iris** is one hand-made 20 x 20 stamp: rings, radial fibres brightest low, one shine in the upper corner; the lid's stepped shadow over its top fifth.
- **Moss, fur, a clean cut end (leather, wood, rock; never flesh)** are what make a trophy: each its own short ramp, hanging over an edge.
- **A liquid** (the potions, `Potions/round5/brewkit.py`): each its own colour in three clean steps darker going down, the surface its lightest row, a bubble or two on a wide
  flat; the upper one's dark lip hangs into the lower one's lit line in ONE slow wave round the vessel; the glass is lit down one of its real corners, dark down the other, with one long shine on
  the flat that meets the light. The liquid is the only thing alight.
- **Metal** is hard clean bands along its length, near-white beside dark; blotches make it wood.
- **A picture of a dark model is lit brighter, never repainted** (`Relics/icons.py`: least light 0.8, sun 0.24): at 0.62 the beetle, the bat and the mosquito were mud at 64 px.

### Hide with scales, leather with light in it, and a baby's skin (the Dragon and the Slime, 2026-12-31: Models.md 146 and 147)

- **Scales**: a dark root, one field, a lit foot; rows round the limb, about 11 pixels wide on the body and 8 toward a face, a third of them dropped to plain skin in groups. Never dark marks for their own sake.
- **Leather**: the wall wine, a dark hem beside every finger, light in the middle of a field only (tones 3 to 0), a step stronger from below; each field laid along its own finger.
- **Fire under plates**: a V down both sides of pale plates, white in its middle, orange at its rim. A fire line under every plate was wasp stripes.
- **Jelly**: mint crown, sky, wall, foot, one mint line at the hem, one long white shine with a dot. The ramp's own cyan and mint burn to plain cyan and white in the game's light: `slime_look.TONES` are a step darker.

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

(For BeACastleLord's texel-mottle bodies. This game's R6 horde enemies follow the checklist that ends section 4's
"An R6 horde enemy".)

1. Measure the models it stands beside (section 5).
2. 1 texel per unit, stored 4x with +-3 grain.
3. Every face: mid tone, lighter inset panel, blotches, dark border accents, lit from above (section 2).
4. Muted ramps; a new material at the same saturation, its luminance checked against the skin's to choose its base;
   clothing in a colour no other enemy wears (section 3).
5. Rust and dirt as flecks, sparse, at most about 6 a face; bruises blended; no blood.
6. Anything bursting through a face paints its ring on that face; eyes sit below a brow box (section 4).
7. Render it close beside an original at the same camera before showing it, and iterate at least once: none of six
   enemies passed on its first render.
8. Margins round every island, measured ("Bleeding edges", above section 1).
