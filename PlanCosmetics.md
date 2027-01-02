# Cosmetics: every class's parts on anyone, gradients, and the locker

The cosmetics rework, decided with the user over research and three rounds of mock-ups and **built end to end on
2026-12-08**. What is still ahead: the open items of section 5 and the two movements of section 8 (Stampede, Toad
Ride). The system as built is Architecture.md's EquipmentService section; the COLORS pass is Models.md section 63; the
locker's built screen is UI.md, "the cosmetics locker".

## 1. What the user decided

- **Any class can wear any class's own parts** (the Minotaur's horns and tail, the Lich's crown, the Witch's hat...),
  **once the player owns that class**. A class's movement and the Gargoyle's wings are its bundle's (section 8).
- **Movement is a cosmetic too**: walk, glide, wing flight, broom ride. A gliding Minotaur is fine.
- **Gradients: two stops a colour slot, inside the COLORS pass** (no separate purchase).
- **Outfits (saved looks) never hold the class**, for now.
- **The COLORS pass became the STYLE PASS** (the user's, 2026-12-20): it unlocks ADJUST too (height, turn, size of a
  head or extra look), its trial gives both, and without it the locker's ADJUST is a try-on that sells it, as COLORS is.
- **The cosmetics screen follows Just Volleyball's locker** (`/mnt/HDD/just_volleyball`, decompiled Godot:
  `game/character/locker.gd`) in our gloss look, phone and console friendly, clear of Roblox's top-left buttons; the
  user prefers it to Roblox's avatar editor, though that editor's row of pictures of what is worn is kept.
- **The player stands in the world, not in the UI**, so auras, movement and effects show at once (section 6).

## 2. The research behind it

- **Combinations are never designed**: each part is built once, for one slot on the one R6 body every avatar wears,
  so N parts cost N (Team Fortress 2's equip regions, Guild Wars 2 and Warframe's unlock-once, Overwatch's charms). A
  movement shared between characters is built against one shared rig (`BodyPoseController`'s `Glide`, `Seat`,
  `Wingbeat`). Class readability is a PvP rule: in co-op the head tag's class icon, the abilities and the Minotaur's
  bigger body tell who is who.
- **Just Volleyball's locker**: accessory categories of three slots each, any item of a category in any of its slots;
  no exclusion rules (clipping is fixed by the game and the player's move, turn and scale sliders); gradients as a top
  and an optional bottom colour over the item's own height with position and softness; presets with thumbnails, a poof
  where a change lands, curated randomize.
- **Gradients on Roblox**: our EditableImage repaint (`lookPaint`) is the only way to put several colours and a
  gradient on a textured, glowing piece (TintMask is one colour and in beta; vertex colours are ignored under a
  SurfaceAppearance). A still gradient costs what a flat repaint costs; an aura's is free (a ColorSequence).

## 3. The system

What is still a rule for changes (the rest is built and in Architecture.md, EquipmentService):

- **One copy of an item at a time**: the wear code keys a worn part by model name, and the wings, tail and crown each
  run one motion of their own.
- **No region or exclusion rules**: ADJUST (a weld offset a slot) fixes clipping (the horns through the Witch Hat's
  brim are lifted out by it).
- **Slot counts are a budget**: three HEAD and three EXTRAS hold only while a full lobby still paints its nearest
  players (editable images share about 78 MiB) and stays within triangles. Measure before changing them.
- **Stats and looks stay apart**: EQUIPMENT sets stats, COSMETICS what is drawn; equipping a piece puts its look in an
  empty slot, and unequipping it takes its look off (the user, 2026-12-27: a player took one left on for a piece that
  would not come off). In between only COSMETICS decides, and it can wear the look of a piece that is not equipped.
- **A gradient** mixes two `ColorsCore.Ramp`s in OKLab by each pixel's height over its slot's own height range (the
  paint maps' `Heights`, 0-63), worked out once a slot. Proven offline:
  `Assets/ui/equipment/preview/locker/gradient_paint.luau`. A model whose gradient should run along it (wings, a tail)
  needs a second axis baked by `paint_map.py` (root to tip): not built.
- **The colour picker** replaced the 32-swatch grid (the user, round 2: it saves room); the swatches stay as the quick
  colours and RANDOM's curated harmonies.
- **Outfits**: one slot everybody's, up to 8 more (9 in all) bought one at a time, every one the same developer
  product (`EProducts.OutfitSlot`, 49 Robux; the user's, 2026-12-08); a deleted outfit's slot stays open.

## 4. The locker screen (mock-up: `tools/uimatt/Locker.story.luau`)

The approved mock (renders and `render.sh` in `Assets/ui/equipment/preview/locker/`). The layout the user approved
after three rounds:

- **Left: a rail by place on the body, never by system**: HEAD (3 slots: hats, helmets, crowns, horns), BODY (Torso,
  Legs), EXTRAS (3: wings, tail, cape, hip pack, belt, jar), AURA, MOVEMENT, OUTFITS. A new kind of part is a card in
  HEAD or EXTRAS, never a new rail item.
- **Middle: the avatar on its stage**, UNDO | REDO | RANDOM | RESET | FRONT under it, EXIT in its fixed place.
- **Right: one panel** (x 1180, 700 wide at 1080, 30 px right of EXIT's reach): the header ("n / m OWNED"); **the slot
  row centred**, each tile a picture of what it holds, "+" empty (Roblox's row; Just Volleyball's 1 2 3 numbers were
  benched); **no name, rarity or source block beside the slots** (the name is on the card's band, the rarity is its
  colour, a locked thing's source is on the foot); **ITEMS | COLORS | ADJUST** centred under the slots (none for a
  section with nothing to paint or adjust); a rule between what is worn and what to pick; the tab's content; **the
  foot, one slab for what the tab does** (ITEMS WEAR / WORN or how a locked thing is got, "GET THE WITCH" in gold
  opening its offer; COLORS RANDOM | RESET; ADJUST RESET ALL; OUTFITS WEAR | SAVE OVER | DELETE, pressed twice).
- **OUTFITS** (slots 2 and 3 are level 10's and 50's rewards, never sold, pink under a padlock with the level: `EquipmentCore.REWARD_OUTFITS`,
  2026-12-29): three across, each card the avatar's picture in that look, the next slot for sale gold under a padlock
  that calls every few seconds, the rest dim; a slot bought breaks open once Roblox's dialog has closed.

- **EMOTES** (`Locker/Emotes`, 2026-12-24; PlanEmotes.md): the wheel the player holds (`UI/EmoteWheel`, no words) over
  every emote as a card. A press puts one on the wheel (the slot picked, else the first empty one, else it is held and
  the slots ask for it) or takes it off; its picture flies to its slot. The wheel has all 8 of its
  slots, the four diagonals for sale where they stand.
  `Locker/ForSale` is the one design of a slot for sale, OUTFITS' and the wheel's.

What the user sent back, as rules for any change to it:

- Pieces with brackets stand 24 apart where they can: 16 (UI.md's least) read as touching. Colour rows 18 apart (at 8
  their corners were inside each other).
- Space under a rule equals the space over it.
- A tab row is centred or spans the panel, never left-heavy (`TabBar`'s `Fill` centres since the build).
- Nothing stands too close to text it does not belong to (GET IT beside the name was sent back).
- What already shows on a card is not repeated beside it.

## 5. Built (2026-12-08, the user: "Everything, end to end")

Seen working in a Lobby playtest and rendered offline (`Assets/ui/equipment/preview/cosmetics/render.sh`, story
`tools/uimatt/Cosmetics.story.luau`). The save changed with no migration (not live): old saves' `Cosmetics`, `Hidden`
and swatch-name `Colors` keys are left unread (a swatch name still decodes to its colour).

What the build decided, **not yet put to the user** (say so when they review it):

- Look slots and `FOLLOWS` (a slot never set draws its piece's look), equipping swapping a look in where the old
  piece's was drawn; unequipping takes the look off too (2026-12-27; it was left drawn before).
- Wings worn with the plain walk stand in their rest pose.
- Borrowed parts: a Gargoyle with no wings is lent them for a cast's cue (`WingsCue`, 1.2 s past it), a Midnight Ride
  caster riding no broom one for the ride.
- ADJUST is saved by look, six values 0-100 (50 rest): Height +-2.5 studs, Forward and Sideways +-1.5, Turn +-60
  degrees, Size +-60%, Spread +-1 stud (the user, round 2: the height did not lift the hat over the Rex Skull, and
  bigger horns should part). HEAD and EXTRAS only.
- RESET is what the worn class comes with plus the equipped pieces' looks, and every owned look back to its own
  colours, worn or not (the user's, 2026-12-08); outfits keep theirs. UNDO / REDO keep 40 looks.
- Outfits are named OUTFIT 1 to 9 (typed names need the text filter); a card is a viewport painted at 1x, built only
  while OUTFITS is up.

2026-12-09, the user's asks (exact numbers typed or stepped by one, MIDDLE and BLEND resets, RECENT colours, an outfit
pressed twice): built, UI.md's locker section has them; rendered and swept, not yet played.

Left:

1. Measure the painting budget and triangles in a full lobby with every slot worn (the paint pass paints the nearest
   16 looks, now up to ten a player).
2. The wings' folded pose and idle with the plain walk.
3. The rail and the locker's pieces on a pad (LB/RB turn the top tabs; the rest is walked by the pad's list, untried).
4. `paint_map.py`'s second axis for a gradient along a wing or a tail.
5. The user's review of the decisions above.

## 6. The player in the world, not in the UI (built 2026-12-08)

Built as the dressing room (Maps.md section 12, `Lobby/Client/Utils/dressingRoom`) on the user's answers: the body
stays in the plaza and only the camera goes, to a client-only copy on a pedestal in a room of the map's style, the
same in the AFK world (a model the client clones). Every tab stands one rig (round two: the avatar snapped between
tabs and stood higher on one). SHOW / HIDE and OVERLAP were taken out as redundant (`TProfile.HiddenMarks`,
`TEquipmentSave.Overlaid` are left unread in old saves).

## 7. A show room for the weapons (built 2026-12-08)

Built as the armoury (Maps.md section 13, `Lobby/Client/Utils/armoury` over `showRoom`): the gun floating over a plinth
in its rarity's light, with its glow, heat and idle effects as in a match. **To put to the user, not to build
unasked**: the avatar holding the gun, a TRY that fires a burst at a dummy in the room, the room's own sounds.

## 8. A class's movement is its bundle's (2026-12-09)

The user: what is most wanted sells the bundle. A class's movement (and the Gargoyle's wings) is seen the whole match
and in every lobby crowd, so its owner shows the bundle off. A class bought with Gems comes with its own parts and
walks. All of it is drawn only, so a bundle never plays better.

| Class | Its own (free with the class) | Its bundle's |
| --- | --- | --- |
| Minotaur | Horns, Bull Tail | Stampede |
| Lich | Lich Crown | Glide, Lich Aura |
| Gargoyle | Stone Horns, Stone Tail | Stone Wings, Gargoyle Flight |
| Witch | Witch Hat | Broom Ride |
| Mandrake | Spitter Shoulders | Toad Ride |
| Dragon | Dragon Wings, Dragon Tail, Dragon Chest | Dragon Ride, Dragon Flight |

Rules built 2026-12-09 (linted, not playtested): `TCosmetic.Class` is a class's own parts only; whether a look hides
the avatar's own accessories is `TCosmetic.OverAccessories`; `TClass.Looks` still lists the bundle's looks and
`ChangeClass` puts on only what is owned; the CLASSES page's preview of a class not worn shows its own parts, owned or
not, and its bundle's looks only once owned (its Gems price never buys the wings); a free player still tastes a
movement through the borrowed parts (section 5), and the locker's foot on a locked movement reads GET THE <BUNDLE>.
Test profiles that owned a class before keep its movement (nothing takes a look back; not live).

The Stampede and the Toad Ride were built 2026-12-16 (Animations.md 62 and 63). The Dragon's two were built 2026-12-31 (Animations.md 91): not played, no
bundle in `ShopCore` yet, so until then only the console gives them.

- **Mandrake: Toad Ride** (chosen over Swamp Wade, knee deep in a bog puddle that follows, kept as the cheaper
  fallback). A giant toad from the Frog Launcher's kit, ridden in a hop with a splash and ripples on each landing: a
  rhythm no other movement has (the Lich floats, the Gargoyle hovers, the broom glides). Passed by the user: the model
  (Models.md 110), the medium stop of each hop (drawn only) and the sounds (`Review/ToadRide`). In the bundle, on the
  Mandrake's looks, in the places; played in a Lobby playtest by probe. Open: the Mandrake's shop show has no toad in it.
- Later, if wanted: an aura for each bundle beside the Lich's, each with its own shapes and beat (no two auras differ
  in colour only).

## 9. The first cosmetic is a gift (2026-12-27)

GOOBER's Head (Epic, Head), given and put on in his lesson on the first boss piece, so that nobody meets COSMETICS with nothing to wear. Only the lesson gives it; who skips it goes without. How it is worn: Architecture.md,
"GOOBER's Head is a head closed all round".
