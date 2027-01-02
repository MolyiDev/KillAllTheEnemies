---
name: make-model
description: Make or remake a model for Kill All The Monsters in the house style (Blockbench, painted in pixels, for Roblox) - a weapon, a worn piece or class mark, a horde enemy, a boss or its pixel look, an ability's prop, an event machine, a chest, a relic, an icon's model - and its variants. Use when the user asks to "make the X (model) in our style", to remake or redo a model, to give a model "the pixelated look", or for model variants to choose from. Not for an animation, an effect or a UI on its own, nor for uploading a model already made into the game.
---

# A model in our style

The user's own prompt, sent about 110 times (2026-11-29 to 2026-12-16), is the brief this skill stands for:

> Make the **X** model that is for the **tier / rarity / class / event** in our style. I'll lend you some images as
> references, make it how you think it would best for the style of the game. Make sure it's the most satisfying and
> juicier it can be. You can study the models we already have in-game (like **Y**). I have blockbench opened.
> @Textures.md @Models.md @Animations.md @Viewmodel.md @Plan....md

So with `/make-model <the thing> [what it is for] [notes]` and any images: Blockbench is open (Blender too when the user
says so), the docs are read as below, the nearest models are studied, and the bar is "the most satisfying and juicier
it can be". Ask nothing a Plan file or the models already answer; make the call and say it in the report.

**Every model and texture is in THE HOUSE STYLE (Models.md, "The house style": open its sheets before anything else), unless the user asks for another style**: then
that one, for that model alone. A kind's section gives its numbers, joints, hold and budget; its look is the house style's, whatever an older section shows.

**No blood, wounds, raw flesh or severed parts**, in the shape, the paint, the icon or a concept prompt (`ContentRating.md`): the game's age rating depends on it. A torn end is a clean cut or a dark
hollow with something in it (crystals, silk, bone); a head as a prop is a mask; red stays for cloth, eyes, wax, stone, crystals.

**Its pixels connect round every corner** (Models.md 135, asked for "always"): the grid the faces share is laid first, then painted. A band, ring, liquid or edge line that stops or steps at an edge of the
mesh sends the model back. So does one that is MISSING: a line that comes out as teeth along a slanted edge is laid straight (135's table says how for each kind), never dropped, thinned away, or moved onto the bevel; the shadow under a piece and the
little pattern of cells stay too.

Two things make a model pass here: **it is rich** (step 3: the bosses, the Gargoyle, the Cursed Totem, the chests and round 5's
relics, passives and potions are the bar, in shape and in paint) and **it is whole** (step 5: the dozen faults the user has found again and again). Rich
comes first. A model that passes every check and is plain is sent back whole ("no detail", "underwhelming", "looks really
bad": the relics' round 4, made with this skill as it was until 2026-12-22, whose rules asked only for calm and lean).

## 1. What kind it is, and what to read

Read **Models.md "The house style", 135 (connected pixels), 131 (its list), 1, 3, 64 and 90** for any model, and **Textures.md "Small things in the bosses' paint"** (never its sections 1 to 3 for
a look: another game's muted zombies). Then the kind's row. Models.md's sections are in date order, so read the rows' sections rather than searching it; the newest section of a kind is its
current method and its "Before building the next one" list, where it has one, is a checklist.

| Kind | Models.md | Textures.md 4 | Start from | Budget, pixel |
| --- | --- | --- | --- | --- |
| Gun after a real one | **142** | the pack's own faces (`grid.py`) | **`GunSources/PackRemade/README.md`**, then `Scar` (the style) | 580 to 760 triangles; the photo's proportions, never taller |
| Gun, launcher, held gadget | 18, 20, 21, 23 (grips by the hold code), 29, 32, 35, 55, 56, 65, 66, 74 | the kit's | `GunSources/BlockyPack` (`guns.py`, `check_winding.py`) and the newest gun's folder | 20 a stud held; plain boxes few, a taper a mesh |
| Melee weapon, staff | 26, 28, 34, 38, 50, 54 | | the newest of them | reads vertical; a staff stands on the floor |
| Thrown thing, projectile | 27, 30, 31, 49, 58, 69 | "A thing 14 pixels tall" | the newest of them | budgeted against a zombie's 500 triangles |
| Worn piece, class mark, cosmetic | 22, 39, 40, 41, 43, 53, 61, 62, 63, 73, 75, 105 | | `Equipment/blocky/bbfile.py` (`HEAD_PROFILE`), the newest piece's folder | 0.125 studs a pixel; paintable from its generator (63) |
| A boss's equipment set | 36, 37 (and 41) | "Bone and crystal...", "Neon, steel..." | the boss's own mesh, measured | mirrors the boss's shapes |
| Horde enemy (R6), a carried thing | 7, 92, 93 (its list first), 94 to 99, 102, 104 | "An R6 horde enemy" (and its checklist) | `Enemies/Mummy` (`mummy.py`, `designs.py`, `unseen.py`), `Enemies/Zombie/zombie.py` | up to 1,000 triangles, 6 bones, no glow map |
| Boss, giant, the pixel look on one | 16, 42, 44, 90 | the Spider Queen, T-Rex, giant skeleton, Gargoyle sections | the boss's mesh | bones cut after paint (the T-Rex, the Gargoyle) |
| Ability prop drawn many times | 45, 46, 47, 57, 67, 68, 70, 72, 106 | "A statue on the same kit" | the nearest prop | the most lean it can be: count the copies |
| Event machine, pod | 76, 81, 84, 86, 87, 88, 89, 100, 103, 107 | the upgrade pod, Gem Drill, Crusher | `Events/UpgradePod`, `Events/GemDrill`, `DropPod` | 8 a stud as the game draws it |
| Chest, prize, crown, gift | 59, 60, 77, 80, 82, 83 | the four chests' | `Events/LegendaryChest` | rarity seen at a glance, never written |
| Rock, crystal | 78, 79, 108 | "A cut gem...", "Rock cracked..." | `Events/Meteor`, `Events/MeteorCrystal` | |
| Relic, potion, passive, any small prop seen close | **131** (its list first), 76, 57 | **"Small things in the bosses' paint"**, the Cursed Totem's, the Gargoyle's | `Relics/kit5.py`; the nearest source in `Relics/round5/src/`, `Potions/round5/src/` (glass and liquid: `brewkit.py`), `TraderRobot/goods/round5/src/` | 20 a stud; about 700 triangles, 1,000 for the grandest |
| A model FOR an icon that exists | **131**, then 125's list for WHICH parts | **"Small things in the bosses' paint"** | `TraderRobot/goods/round5/src/` | the icon's parts; its dressing is not the model |

Also read, by what it is:

- **The Plan file's entry**: PlanWeapons (tier, rarity, how it fires and is held), PlanEnemies (the looks
  described), PlanEvents, PlanAbilities, PlanEquipment, PlanColors, PlanRelics, PlanTutorial. A model built against
  the wrong entry was redone ("it should not be in the hand, it is floating around like it says on PlanEquipment").
- **Animations.md** when it moves (bones, a mouth that opens, wings that open), **Viewmodel.md** when it is held.
- **The memories for its kind** (each a file beside MEMORY.md): every model: `one-pixel-size-8-a-stud`,
  `no-crossing-boxes-no-bare-faces`, `model-underside-and-outline-designed`, `model-inside-seen-in-blockbench`,
  `fittings-shaped-and-joined`, `prop-parts-joined-and-chunky`, `extensions-are-the-same-object`,
  `fix-the-join-not-the-placement`, `optimize-even-with-loose-budget`, `pixels-connect-round-corners`,
  `mesh-diagonals-own-pixels`, `mesh-pixels-run-level`, `carved-details-inside-the-face-flat`, `picked-model-is-the-design`,
  `keep-liked-hold-fix-minimally`. Held: `match-pack-style-measure-first`, `new-gun-own-silhouette-and-hold`,
  `melee-weapons-read-vertical`, `held-things-in-hands-own-bone`, `staff-stands-on-floor-giant-fangs`,
  `power-held-things-float`, `weapon-fits-its-tier-big-picture`, `free-twin-plainer-than-paid`,
  `world-weapons-face-like-their-icon`. Worn: `r6-default-body-round-head`, `boss-equipment-mirrors-boss-shapes`,
  `enemy-tails-and-head-pieces-seated`. Enemies: `old-zombies-are-not-examples`, `enemy-paint-calm-as-the-family`,
  `additions-off-the-working-face`, `enemy-add-ons-placed-as-the-players`, `boss-servant-wears-boss-light`,
  `no-emissive-on-enemies`. Bosses: `boss-model-restraint`, `boss-pixel-paint`. Props: `placed-models-lean-and-connected`,
  `projectile-models-budgeted`, `small-bone-props-block-style`, `sliding-parts-visibly-held`, `icon-dressing-not-in-model`,
  `show-things-at-real-size`.

## 2. Study before building, by numbers

- **The nearest models of its kind and its family**: render each (`Assets/models/GunSources/StarterMinigun/bbrender.py`
  draws a `.bbmodel`) and read their generators' sizes, pixel size and palette. The new one stands beside them at the
  same scale in the showing.
- **A model it is taken from** (a boss for its set, an old version, "like the poison flask", the statue for the
  class's horns): measure it from its file, never by eye. The T-Rex set went four rounds on its snout and eye, the
  spider boss two rounds of "nowhere near".
- **Every point is the house's**: a tooth, tusk, claw, nail, thorn or spike has a waist before its tip (a tooth a ridge down
  its front), a root as wide as what it grows from, stained there and white at the tip (`kit5.py`'s `house_tooth`,
  `house_spike`, `house_claw`, `point_paint`, from the Gargoyle and the giant skeleton). A bare pyramid is not our style.
- **House parts are reused, not redrawn**: teeth and skulls from the giant skeleton (asked for six times), a tail's
  seat from the Minotaur's and the Gargoyle's, a skull or heart mark as the class has it (weapons a skull, the Witch a
  heart), a trigger loop gripped at the gun's bottom like every other gun.
- **Only a model FOR an icon that already exists is the icon's parts, measured** (Models.md 125's list): every
  part the icon shows and nothing it does not, its outline's bends counted off the icon's alpha, its proportions off
  the icon side by side, the game's own model for the game's own thing (the pickup coin) turned as the icon turns it,
  and one thing shown twice in a set built once. Show the old icon, the model in the game and the new one in one sheet
  rendered the same way, big and at slot size.
- **Each reference image**: one line on what is taken from it, in the report. "Like these but in our style" takes the
  idea, never the look.

## 3. What "the most satisfying and juicier it can be" means here

From the user's own corrections:

- **One strong idea a model, its own outline**: the laser cannon's crystal floating between claws, not "too much like
  the minigun"; a thing that is not a gun is not drawn as one.
- **Not voxel, not a toy**: "our models are not that voxel"; a rocket "like a christmas hat", a flag that "looks goofy",
  a beard "like a party popper" were all redone. Use meshes for tapers, bends and points (a point is the house's,
  step 2: never a bare pyramid).
- **Rich, in order.** Anything seen close or alone (a relic, a prop, a statue, a boss, a chest, a weapon) carries the
  bosses' paint: true ridges lit and chipped, creases dark, rings, stains at roots, cracks with a lit side, wear, veins
  drawn by hand. No face of 40 pixels or more with one tone over 80% of it (the totem has 10% of its surface so; the
  round sent back up to 77%). A tone a facet with nothing drawn on it is "pixel art but at the same time not".
- **Rich is not busy**: a surface is one field in three or four clean steps, ONE kind of line drawn on it, one or two
  accents. Lone pixels under about 3%. Four tones of blotches is camouflage.
- **The level is settled** (the user, 2026-12-22): the sheets of Models.md, "The house style". They found it
  overworked at first, then liked it more than a version with half the parts gone ("you've taken too much") and more than the same with cleaner paint. No
  less and no more: 500 to 900 triangles alone on screen, two or three main materials, one light, one idea that leads.
- **What is it at first sight?** Ask at 96 and 48 pixels before painting: well-made things were sent back for what they were taken for (a fist = a mouth of
  teeth, a glow between eyes = a beak, a lid = a beanie, a dent = a bullet hole in the thing that blocks, drool = a runny nose).
- **The design is the name, built** ("I really love the creative design", the potions): the vessel IS a boot, a bull, a rifle's magazine, never a plain bottle with a
  thing on it.
- **Calm paint is the horde's rule only** (a hundred R6 enemies at once: "too detailed compared to other mummies").
- **More real shapes, each with a job**: what the last version painted or skipped is built (a brow over sunk eyes, a drip that
  is the rim carried on, a plate with light behind it). Never a prop that hides the one idea.
- Light is bright paint (and a glow map where the kind allows it, never on an enemy); one thing alight, the eye's target.
- **Every part is the thing it is**: a hinge, a lug, a pin modelled as one; a band goes all round; a loose end is its
  source carried on; nothing passes through anything. **What grows out of a body is built into it** (a finger, a horn, a leg: its
  first ring wide and inside, or a collar rising from the body; no cut end seen from any side); a soft thing leaves along its
  body's direction and bends over four or more stretches; what covers stands proud of what it covers and has flesh behind it.
- **It does its job in the game**: held where the hand goes, readable at its size and from below, ready for the bones
  its animation needs, lean for how many are drawn at once (many copies: very lean; one alone on screen: spend them).

## 4. Build

- **One model at a time, with all the attention on it.** A set is never written in one pass: each model gets its own
  session or its own agent (Opus) with the brief `Assets/models/Relics/round5/BRIEF.md` as the pattern (`Potions/round5/BRIEF.md` shows how short a second set's is), then
  the one who asked looks at every one close and sends it back until it is right, about six at a time to the user.
- **The outline first, then paint, then details, and at least six rounds of looking**: render big from its best side,
  all round, close, and at icon size beside the Gargoyle or the totem; name the worst thing; fix it; again.

- **The grid before the paint, and each line's way of being laid** (Models.md 135, its table: horns and vines by rings, sheets by hem and fold, many-sided flats from their middle, borders on strips): kit5 lays the shared grid by itself; a kit that paints each flat's own picture is given `Relics/laid.py`'s `make_class` or `Equipment/connect.py`'s way before its first model.
- A generator in the kit's folder under `Assets/models/` (copy the newest of the kind; never write a property into a
  model file by hand). Name pieces by the thing, one piece for a thing and what grows out of it.
- Load it into the user's open Blockbench in a tab of its own named after the model, selected by name in every call;
  never save or close another tab (Textures.md 6, "Several sessions in one Blockbench"). Blockbench turns a mesh about
  Z first and a cube about X first (Models.md 59).
- **Variants**, when asked or when a choice is the user's: whole designs, each finished as if it ships, named, side by
  side. An earlier round the user saw is kept in the kit's `versions/roundN/` ("Leave the first round").

## 5. Checks before the first showing, every round

1. **`python3 tools/models/check.py <model>.bbmodel -v`** (about 5 to 30 s a model; every variant). It finds what the
   user found by eye, by the rule each line names: float, crack, shallow, through, hidden, open, diagonal, stretch,
   see, flipped, shape and paint (its header lists them, with the correction each came from). Every line is fixed, or
   written in `<model>.allow` beside the model with its reason (`crack fang_* | fang_*  # the teeth stand apart`).
   The allow lines go in the report: they are decisions the user may overrule. It lists a few things on models the user
   passed, so a line is a thing to look at, not proof of a fault.
   **`python3 tools/models/connected.py <model>.bbmodel -v`**: `ragged` and `jumps` by piece; then follow every band, ring, seam and edge line round its corners by eye (`weld_views.py`, zoom 2 or more, six
   sides). The number sorts, the eye decides: 3% ragged was sent back. `bands.py` for every ring, groove and level. `bent.py`: 0 flats whose pixels lean left then right.
   **On a repaint of anything they have seen**: `python3 tools/models/marks.py <original> <now> --top 30 --sheet out.png` against the ORIGINAL, every patch looked at: made straight is fine, gone or moved is not. Then the whole model, original beside now, front, back, over, under.
   **`python3 tools/models/seams.py <model>.bbmodel`**: 0 slivers (a side under half a pixel out of the one it meets reads as a mistake; the SCAR's sight, sent back twice).
   **`python3 tools/models/seethrough.py <model>.bbmodel --sheet out.png`**: 0 seen through (a worn piece on its body; a rig in its poses). Missing triangles round the young dragon's eye passed every other check (2026-12-31).
   **`python3 tools/models/finish.py <model>.bbmodel`** says 0: a big block left square along its length among bevelled ones, two parts flickering in one plane, a part that ends in the middle of a painted hole, a bright tip that ends at two heights or misses a side.
2. **The kind's own checks**: `check_winding.py` (guns; Roblox draws one side of a face), `unseen.py` or the kit's
   survey, the worn kit's fit counts and `Assets/models/Equipment/check_faces.py` (flicker), `tools/pixel_density.py`
   with `--units` and `--scale` (8 a stud as the game draws it, 20 for held things).
3. **The three lean lists** (Models.md 93, step 10), LAST, once the look is right: faces no camera sees, faces buried on
   one bone, stretches under half a pixel. They take off what shows nothing; no shape or detail that shows is cut to
   reach a number, it is offered. Triangles, bones and pieces against the kind's budget. **After them, the margins**: `python3 tools/models/margins.py` on the
   model says ok (Textures.md, "Bleeding edges": 2 pixels of its own colour round every island, glow map too), or its `--mend` lays it out so.
4. **By eye, what the checker cannot see**: a piece sunk too far ("the Strap is inside the Foot"), a piece a little
   out of what it sits in ("strut_c ... go a little out"), a mark turned the wrong way (a skull on a spatula, a whip, a
   guitar and a dice cup was turned 90 degrees each time: its top points along the weapon), the hold (run the hold code
   on a stand-in, Models.md 23; Viewmodel.md), a worn piece's seat on R6.

What the user corrected most, and where each is caught:

| The user's correction | Times | Caught by |
| --- | --- | --- |
| "X doesn't connect to Y", "floating", gaps | ~15 sessions | `check.py` float, crack, shallow |
| "X goes through Y" | ~12 | `check.py` through, hidden; the close-ups |
| "Is this the most optimized it can be?" | ~14 | the three lean lists, in every report |
| "doesn't have a face below", invisible faces | ~8 | `check.py` open; `check_winding.py` |
| broken diagonals, holes in the paint, a flipped texture | ~9 | `check.py` diagonal, stretch, see, flipped |
| "the pixels don't really connect with each other and are cutted out", "still don't connect clearly" | 2 (every model) | the grid before the paint; `connected.py`; bands followed round the corners |
| "it actually loses some detail", "you lost some detail ... the little shadow", "you made it lose its little pattern", "Is that on purpose?" | 4 (dozens of models, 2026-12-24) | nothing is given up for straight pixels: Models.md 135; `marks.py --sheet` against the original |
| "bleeding edges", "a green glow in the edges" | 3 (57 models in the game, 2026-12-26) | `margins.py`, step 5.3 |
| left and right not mirrored | ~8 | `check.py` shape, paint |
| "save what you learned in the md files" | 7 | step 7, unasked |
| not like the model it comes from | ~5 | step 2, measured |
| "look at the giant skeleton's teeth" / the Gargoyle's spikes | 6 | step 2, every point is the house's |
| "no detail", "full colors", "underwhelming", "looks really bad" | a whole set of 33 | step 3, rich; kit5's bare-face count |
| a corner of one piece a sliver out of another's side (the pebble's jaw) | 1 | measured pair by pair, step 5.4 |
| "the fingers are not connected to the hand", a limb through a band, a nerve that turns at a corner, an iris over its lid | 4 | step 3, built in; close looks at every root from three sides (`Relics/review.py joins`) |
| where it is held, which way its mark faces | ~10 | step 5.4 |
| too voxel, too like another; too detailed (horde enemies) | ~7 | step 3 |
| "too simple next to its icon", a part or an outline not the icon's, a fitting the icon has not | 3 rounds (the passives) | step 2, a model for an icon |
| a set that does not look like one set | 1 | the house style on every piece, and the set's shared parts in one file (the potions' `brewkit.py`) |
| "the Wings are inside of the back plates", "not really connected to the Yoke", "doesn't connect that good to the flask" | 3 (the potions) | `Potions/round5/solids.py <Name>`: which pieces are in each other; roots looked at from BEHIND at a span of 8 |
| "doesn't connect", what holds it is not seen (the bullets' links, a bullet through a burst) | 2 (the passives) | what holds is seen front and back; what sinks into a thing ends inside it |
| "I only wanted it moved": a piece rebuilt when it was to be nudged | 1 | step 7, change only what was named |

## 6. Show it the way the user looks at it

Renders in the kit's `preview/` (kept, not scratch), sent inline with SendUserFile, saying they can be clicked:

- all round and from straight under and over (the user turns every model over in Blockbench);
- a close-up of every join;
- beside its family at the same scale;
- in the hand or on the R6 body, as it is held or worn; opened, posed or at each size if it moves or grows;
- variants side by side on one sheet.

The user comments on its parts in Blockbench (`tools/blockbench/README.md`): the tab holds the version shown.

The report, short: the idea in two lines; what each reference gave; triangles, bones and pieces against the budget
with the three lean lists; `check.py`'s counts and the `.allow` lines; what is ready for animation (bones, pivots);
what was not seen (Studio, the game). Name the Blockbench tab.

## 7. After the user's notes

- Fix each piece named, then look through the whole model, and its siblings, for the same fault ("Fix the entire model
  that you find things like these"; "Check if other models of the relics didn't have these problems"). Run step 5
  again.
- Keep what was liked exactly as it was; change only what was named.
- When the user passes it, **write what this round taught into Models.md (the model's section, and the kind's "Before
  building the next one" list), Textures.md and memory, without being asked**. A new rule the checker could find goes
  into `tools/models/check.py` with the model that showed it.
- Uploading it into the game is the user's next request ("Upload the X onto the game and make its VFX"), not part of
  this one. Then: `Assets/models/UPLOAD_ROUND5.md` (the chain, the texture packs), `tools/models/margins.py` on the very files sent, and its picture is the model rendered (`Relics/icons.py`), never a prompt.
