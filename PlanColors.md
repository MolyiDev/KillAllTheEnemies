# COLORS: making every cosmetic and piece of equipment paintable

The COLORS pass (game pass 2108415804, 199 Robux, `ColorsCore.PASS`) lets a player repaint a look's colour slots in any
of 32 swatches. The Witch Hat was the first paintable look; on 2026-12-07 every piece of equipment followed (section 4).
The champions' crowns followed the same day (the user's: "just like all the others accessories"), and on 2026-12-08 the
Minotaur's Horns and Bull Tail (the user's: "the horns and tail should be able to be changed colors"), then the Lich
Crown and the Stone Wings ("should also be color changable"): the classes' own parts, cosmetics since the cosmetics
rework, so they needed no save or wire of their own. This plan is what was done, model by model, and what is still open (section 2's items marked
**open**).

## 1. How it works today (read this before touching it)

| Piece | Where | What it does |
| --- | --- | --- |
| Swatches, ramps, the pass | `src/Global/Shared/Core/ColorsCore.luau` | 32 swatches (the wire's id is the place in the list: append only; `SHOWN` is the grid's order, by hue), `Ramp` (a slot's ramp laid round a swatch in OKLab, keyed on one tone), `Harmony` (RANDOM's sets), `IsPlain`, `IsValid`, save names |
| A look's slots and paints | `EquipmentCore.ColorSlotsOf`, `PaintOf` | slots from `TCosmetic.Colors` or, for a piece's own look, `TEquipment.Colors` (names, in the paint map's order, main first); the save is `TEquipmentSave.Colors[lookName]`, a swatch Name a slot, "" for the slot's own colour |
| Server | `EquipmentService` | `Equipment.Paint` (any swatch but a slot's own needs the pass), paints in `Equipment.Sync` (every repaintable look, `EquipmentCore.Looks` order) and `Equipment.Worn` (each drawn look's, in drawn order) |
| The paint map | `Assets/models/Equipment/paint_map.py` -> `src/Global/Client/Utils/paintMaps/<Model>.luau` | from the UPLOADED texture: every pixel's slot and tone (or slot 0, kept: `PAINT_FIXED`), its height on the model (the paint wave), the uploaded emissive mask's id |
| Drawing | `src/Global/Client/Utils/lookPaint.luau` | `Paint` (shared paintings for worn copies), `Live` (the classes screen's stage, the paint wave) |
| Who is painted | `EquipmentWearController`'s paint pass | the nearest 16 x the graphics scale looks, 4x within 40 studs, 2x past, the rest in their own colours |
| The screen | `src/Lobby/Client/Controllers/EquipmentController` (UI.md, "COLORS: painting a cosmetic on the same page"; since 2026-12-08 the locker's COLORS tab, `Locker/Colors`) | COLORS / DONE across its row (OVERLAP, beside it until 2026-12-08, was taken out), the swatch grid, the slot rows, RANDOM, RESET, the try-on without the pass; in the locker the picker, the gradient's MIDDLE and BLEND as fields with a reset each, and RECENT, the last colours picked, so one colour goes on every bone exactly (2026-12-09) |

Engine facts that decide the design (measured 2026-12-07; CLAUDE.md has them too):

- A SurfaceAppearance made at runtime takes **only EditableImage content, for every map**: an asset id or a read-only
  DataModel copy is refused, the emissive mask's too. So each painting is a live editable image, and each glowing
  model's mask is one more, loaded once.
- **Never Pixelated** on such an appearance: the engine samples a tiny copy (the whole hat came out one colour).
  Paintings are drawn 4x or 2x, a texel a block, sampled smoothly. ree / ror / rur never show this fault.
- A client's editable images share about **78 MiB** (measured in another session; the device is unrecorded). The paint
  pass keeps a full lobby of 24 under about 21 MB at the highest graphics setting.
- A cosmetic needs a SurfaceAppearance, not the MeshPart's own texture: only a SurfaceAppearance glows.

## 2. System work (done 2026-12-07 unless marked open)

1. **Fixed colours in a paint map** (done). A generator's `PAINT_FIXED` (single colours or whole ramps) keeps those
   pixels as they are: written as slot 0, which `lookPaint` draws in its own colour. `paint_map.py` fails on a tone in a
   slot and fixed, and on a glowing pixel (the uploaded emissive mask lit) in a slot unless the generator says
   `PAINT_GLOWS` for the model. A generator of several models keys `PAINT` / `PAINT_FIXED` by model name.
2. **Equipment pieces** (done). `TEquipment.Colors`, read by `EquipmentCore.ColorSlotsOf` for a piece's own look. The
   save is keyed by the piece's Name (its look's), so the wire, the server's `Equipment.Paint` and the save took no
   change; `Equipment.Sync` grew by a byte a slot (26).
3. **Glow** (done): the Rex crystals, the Brood neon, the Queen's Fangs and the Phylactery's soul fire are slots and
   glow in the picked colour (the user's, 2026-12-07; `PAINT_GLOWS`): the mask multiplies the colour map, so a dark
   pick (Navy, Black) glows dim. **Each trick's effects follow its piece's glow** (`TEquipment.Glow` names the slot):
   `EquipmentWearController.GlowOf` reads the drawn look's paint, and the trick runs its kit calls inside
   `trexFx.Painted` / `spiderFx.Painted` / `soulJarFx.Painted`. A painted kit hands out copies of its own
   (`kitLayers`, keyed by the paint), recoloured once by `fxPaint` through `ColorsCore.Shift`, so the boss's copies
   are never touched; what runs on after the call (the roar's breath, a floor wave, a crack's embers, a feed, a soul's
   catch, a ray's strike, a delayed beat) carries the paint it was started with, and the kit's flash light and screen
   wash take it too. `Shift` moves only the kit's own colour family (within 15-30 degrees of its key, bright or clearly
   coloured; measured on the three kits' templates): bone, dust, the floor's own chunks, hot sparks' yellow heads and
   the lid's iron puff keep theirs, and the kit's key lands on the swatch exactly. Filmed offline with the real tricks
   (`PAINT=<hex>` on `Assets/effects/tyrant/preview.sh`, `brood/preview_motion.sh` with an `OUT`,
   `accessories/preview_motion.sh`; their stubs' `GlowOf`): `tyrant/preview/painted_e8323c/`,
   `brood/preview/motion_59bfff/`, `accessories/preview/motion_e8323c/`. Not seen in Studio. The trophies' eyes stay
   fixed.
4. **The mask path** (done, data only): in a Lobby playtest the game's own wear controller painted all 32 handles of
   the Rex Skull, Spider Legs, Rex Legs and Phylactery, each on an EditableImage colour map with the model's mask at
   4x (512 x 400 for the skull), the mask lit where the upload is and the fixed greens and blue read back unchanged.
   **Open**: the glow was not seen beside its own (the MCP's capture draws no 3D inside a ViewportFrame, not even a
   plain part): look at a painted crystal in a playtest by eye.
5. **Tricks that write glow** (done). `EquipmentTricksController/Local` keys a glow by handle and writes it to whatever
   appearance the handle wears each frame, and `lookPaint` hands the glow on at every swap (wear and restore: a flare
   at 3 carried onto the painting and 5 back onto the own one, measured). The Lich Crown's and the Stone Wings' own
   glows (`Crown.luau`, `Wings.luau`: a breath, a flare, a pulse on every downstroke) are written the same way since
   2026-12-08, the handle's appearance looked up at each write: they cached the surfaces they were built with, which a
   painting takes off.
6. **Budget** (done): the worst case at the top graphics level is 26 looks all the Spider Legs' 256 x 80 at 4x (32.5
   MiB) plus every glowing mask (4.8 MiB) and the classes screen's own (1.25 MiB): 38.6 MiB of the 78 MiB. No piece
   needs 2x up close. Recount for a texture past 256 x 80 (`EquipmentWearController`'s Tune). Recounted for the Stone
   Wings' 256 x 112 (2026-12-08): 26 of them at 4x are 45.5 MiB, 51.7 MiB with the masks and the stage's.
7. **Slots on the screen** (done): the Spider Legs, Silk Boots, Hip Pack and Phylactery have four; four rows fit above DONE at the phone's
   density (`PaintPiece-phone-density.png`). A look with fewer than the most no longer asks its
   hidden rows for a colour (it threw on the Rex Skull's one slot). A piece's own look has OVERLAP too (2026-12-07), so
   COLORS is OVERLAP's other half on every look; the EQUIPMENT tab's cards are painted as saved too. Renders:
   `Assets/ui/equipment/preview/colors/renders/PieceColors-*`, `PaintPiece-*`.
8. **Icons** (**open**: the image tool on the user's account was down, 2026-12-07): `PaintPalette` (COLORS on the
   screen and on the pass; the Pencil stands in, `ShopController/Parts.luau`'s `LOOKS.Colors` and the grid's title)
   and `PaintBlob` (not used yet). Subjects are written in `Assets/ui/rendered/STYLE.md`: `python3 generate.py
   paint_blob paint_palette --takes 3`. Then upload the pass's own icon (game pass and the gift product: both carry
   Roblox's placeholder).
9. **Sounds** (**open**): today only existing UI cues (the rarity's pick, RANDOM's reroll and ticks, Denied, Unlock).
   A paint splat on a pick and a shimmer on the wave need a listening round (Sounds.md).
10. **The experience setting** (**open**, the user's): "Allow Mesh / Image APIs" must be on, or every painting fails on
    live servers (looks keep their own colours).
11. **The revive effect** (**open**, small): `reviveFx` copies a body's textures from `SurfaceAppearance.ColorMap`,
    which a painting leaves empty, so a painted piece is drawn untextured in it.

## 3. Making one look paintable: the steps

1. **Its generator names its slots**: `PAINT = ((name, ramp, key), ...)` in its `make_*.py`, the names its data's
   `Colors` in order (a slot's place is its saved key: never reorder). Key each slot on the tone it reads as from the
   front, never its commonest (the ribbon's commonest was its shaded underside: an orange ribbon came out peach). No
   tone in two slots (`paint_map.py` fails on it): two ramps that share a tone are one slot (`kit.paint_slot(name, key
   tone, *ramps)`, the Hip Pack's LEATHER). Colours that must not change, every glow among them, go in `PAINT_FIXED`
   (step 2.1). List the slots main first: RANDOM's first pick is the main colour. A glow is a slot of its own
   (`PAINT_GLOWS`, `TEquipment.Glow`), and a trick's effects follow it through its kit's `Painted` (step 2.3, Models.md
   section 63 for a new kit).
2. **Pick the slots by what a player calls them**: plain words, at most about four (HAT, RIBBON, TRIM). A slot is a
   material a player sees as one thing (felt, metal, cloth, bone), not a ramp the generator happened to use.
3. **Render the look in a dozen colour sets offline before anything else**: `python3 paint_preview.py <generator>
   <out.png> '<sets JSON>' [model]` from `Assets/models/Equipment` (the model for a generator of several) repaints the generator's texture through the game's own
   `ColorsCore.Ramp` (`paint_ramps.luau`, in lune) and renders it with `bbrender` (the Witch Hat's:
   `blocky/preview/witch_hat/colors/combos.png`). Check the dark slots against a light swatch and the light ones
   against a dark one.
4. **Data**: `Colors = { ... }` on the cosmetic or piece.
5. **Upload as usual** (Models.md section 22; a texture change alone is `upload.py --maps`), then **run
   `python3 paint_map.py <export folder> <generator>`** from `Assets/models/Equipment`: it reads the uploaded texture,
   so it is run after every upload of that texture, and it writes the mask's id from `asset_ids.json`.
6. **Film it offline on its real meshes**: `tools/ree/lookpaint.sh <Model> '<sets JSON>' <out dir>` (the wave, a few
   sets; ree draws the paint right but not the Pixelated fault).
7. **Look in a playtest**: a client probe with the hat's copies in a ViewportFrame in a ScreenGui (`screen_capture`
   draws the UI but a black world, and on 2026-12-07 no 3D in a viewport either: read the painting's pixels back from
   `SurfaceAppearance.ColorMapContent.Object` then, and look by eye), the WorldModel re-parented after any appearance change (a viewport keeps its old
   picture otherwise): own colours, `lookPaint.Live` and `lookPaint.Paint` side by side, and for a glowing piece its
   glow beside its own.
8. **The screen**: the COLORS button and rows come for free from the data; render the Equipment story's painting
   moments with the look in place of the Witch Hat, and run `sweep.py Equipment`.

## 4. Model by model

Every texture below was downloaded from its upload and matched its export pixel for pixel, so no model was uploaded
again: only `paint_map.py` was run. Slots are named in each generator's `PAINT` (`paint_slot` in `make_equipment.py`
makes one slot of several ramps that share tones). Offline sets: each kit's `preview/<kit>/colors/<Model>.png` under
`Assets/models/Equipment/blocky` (`knight`, `rex`, `brood`, `phylactery`, `trophy`, `horns`, `tail`, `crown`,
`wings`), the Spider Legs' wave filmed on its meshes in `preview/brood/colors/wave/`, the horns', tail's, crown's and
wings' in `preview/<kit>/colors/wave/`.

| Model | Look | Slots (key tone) | Fixed | Notes |
| --- | --- | --- | --- | --- |
| WitchHat | cosmetic | HAT, RIBBON, TRIM | none | the first |
| KnightHelmet | piece | METAL (STEEL 2), PLUME (RED 1), TRIM (GOLD 1) | the visor's pit | the eye slit is METAL's darkest |
| KnightShoulders | piece | METAL (STEEL 2, its shine its lightest), CLOTH (CLOTH 2), TRIM (GOLD 1) | none | |
| HipPack | piece | LEATHER (HIDE 1: the belt, satchel and sack), METAL (STEEL 1), GOLD (GOLD 1), PENNANT (GREEN 1) | the pit | the cloth, the leather and the sack share tones, so they are one slot |
| RexSkull | piece | BONE (BONE 2), CRYSTALS (CRYSTAL 3) | none | the crystals glow in the picked colour, the teeth row too, and the Roar's effects with them |
| FossilPlate, RexLegs | piece | BONE (BONE 2), WRAPS (HIDE 2), CRYSTALS (CRYSTAL 3) | none | as the skull |
| SpiderLegs | piece | BONE (BONE 1), BLADES (STEEL 3), STRAPS (DARK 3), NEON (RED 3) | none | the neon glows in the picked colour |
| QueensFangs | piece | BONE (BONE 1), STRAP (DARK 3), FANGS (STEEL 3) | none | the fangs glow whole, in the picked colour, and the Bite's effects with them |
| SilkBoots | piece | SILK (SILK 1), BONE (BONE 1), STRAPS (DARK 3), NEON (RED 3) | none | as the legs |
| Phylactery | piece | FRAME (GOLD 2), BARS (IRON 2), SKULL (BONE 1), SOUL (SOUL 4) | the sockets | the frame is what the lantern reads as; the soul fire glows in the picked colour, the Soul Jar's souls and rays with it |
| TrophyBelt | piece | BELT (LEATHER 3), SKULLS (BONE 2), METAL (BRONZE 2, with the gold and the chains' steel) | horns and teeth, the forelock, the beak, the eyes' glow | |
| ChampionCrownKills / Wave / Both | cosmetic (leaderboard) | METAL (METAL 3, the board's own), STONES (GEM 4), INLAY (ENAMEL 3), BEADS (ENAMEL 1) | none | each way's own ramps (`make_champion.py`'s WAYS), so the three maps differ only in tones; the beads are the enamel's pale pair, a slot of their own (in the inlay's, a light pick squeezed them into it); the stones glow in the picked colour. Each crown still comes in its board's colour |
| LichAura | cosmetic (aura, no model) | FIRE (`VIOLET`: fire, wisps, smoke, mist, light, glide bursts), SOULS (`SOUL`: the soul fire's tips, motes) | none | `auraPaint`: no texture, so a slot is a colour family of its kit moved by `fxPaint` (each colour with the family of nearest hue); the card shows `passive_doom_white` tinted by FIRE (`TCosmetic.PaintPicture`). Filmed: `Assets/effects/lich/preview_glide.sh painted_*` |
| KillsAura / WaveAura / GrandAura | cosmetic (aura, leaderboard) | Kills: FIRE (`R_RED`), EMBERS (orange); Wave: SPRAY (`B_CYAN`), SEA (`B_DEEP`: one key left the sea and its smoke blue); Grand: FIRE (`P_VIOLET`), RUNES (`P_PINK`, the motes too) | none | as the Lich's; the cards keep their emblems (a tinted trophy or flag says nothing). Filmed: `Assets/effects/leaderboards/preview_aura.sh`. The leaderboard statues' auras are never painted |
| Horns | cosmetic (the Minotaur's own) | HORN (HORN 1: the front by the root), BAND (GOLD 1) | none | one slot from the burr to the black point; keyed on HORN 2 a red came out salmon. A light pick (White) squeezes the whole ramp, so the point's dark goes with it, as on every slot (fixing the dark tones would leave brown shade on a painted horn) |
| BullTail | cosmetic (the Minotaur's own) | TAIL (HIDE 1: the side that looks back, what a player sees), TUFT (HAIR 1), METAL (BRONZE 2, with the tuft's gold band) | none | keyed on the side's HIDE 2 a red was coral from behind; previews from behind (`PAINT_ANGLES`) |
| LichCrown | cosmetic (the Lich's own) | BONE (BONE 2: the tusks), IRON (IRON 2: the band, crests, blades), GOLD (GOLD 1), SOUL (VIOLET 2: the crystal's belly, the stones, the tusks' points) | none | the soul glows in the picked colour (`PAINT_GLOWS`), and **its fire follows it** (`TCosmetic.Glow`, `EquipmentCore.GlowOf`): `Crown.Paint` moves the points' flames, the halo, the wake, the flares, the souls flying in and its light through `fxPaint` (`lichFx.VIOLET` the key), on players and on the classes screen's stage (`EquipmentWearController.Stage` / `StageGlow`). Filmed: `Assets/effects/lich/preview_crown.sh` with `PAINT=<hex>` (`preview/crown/painted_e8323c/`; the texture stays its own there). The Lich Aura round the body is its own cosmetic, painted on its own |
| GargoyleWings (Stone Wings) | cosmetic (the Gargoyle's own) | SKIN (SLATE 3), BONES (STONE 3: arm, fingers, roots), CLAWS (HORN 1), GEM (AMBER 2: the stone in each wrist) | none | the gem glows in the picked colour, and the amber motes its strokes beat off with it (`wingsFx.Cue`'s glow, from `EquipmentWearController.LookGlowOf` in the Stone Heart passive; `gargoyleFx.Painted`); the claws' pale trails and the dust are stone and stay. Lent for a cast, the wings are in their own colours. Previews from behind (`PAINT_ANGLES`) |

## 5. What a new paintable model must never do

- Share a tone between two slots, or carry a colour that is in no slot and not in `PAINT_FIXED`.
- Be uploaded without `paint_map.py` run after it (the map would be the old texture's: every pixel wrong).
- Be Pixelated where it is painted, or be judged only offline (the flat-colour fault shows only in the engine).
- Rename or reorder a slot or a swatch once the game is live without a profile migration (both are saved by name and
  by place).
