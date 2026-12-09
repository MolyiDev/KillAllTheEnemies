# Cosmetics: every class's parts on anyone, gradients, and the locker (2026-12-08)

The plan for the cosmetics rework, decided with the user over one session of research and three rounds of mock-ups,
**built end to end on 2026-12-08** (section 5 says how, what was decided while building, and what is left). Read with
`PlanColors.md` (the COLORS pass) and CLAUDE.md's EquipmentService section.

## 1. What the user decided

- **Any class can wear any class's parts** (the Minotaur's horns and tail, the Lich's crown, the Gargoyle's wings, the
  Witch's broom), **but only once the player owns that class**: the Gargoyle's wings unlock with the Gargoyle. Since
  2026-12-09 a class's movement and the Gargoyle's wings are its bundle's instead (section 8).
- **Movement is a cosmetic too**: walk, glide, wing flight, broom ride. A gliding Minotaur is fine.
- **Gradients: two stops per colour slot, inside the existing Colors pass** (no separate purchase).
- **Outfits (saved looks) never hold the class**, for now.
- **The cosmetics screen is remade after Just Volleyball's locker** (`/mnt/HDD/just_volleyball`, decompiled Godot:
  `game/character/locker.gd`), in our gloss look, phone and console friendly, clear of Roblox's top-left buttons. The
  user prefers it to Roblox's own avatar editor (a row of slot squares), though that row's pictures-of-what-is-worn idea
  is kept.
- **Next (the last thing asked before the compaction): the player stands in the world, not in the UI**, so auras,
  movement and effects show at once: a dressing room in the lobby's map the player is put in, as the results elevator
  does, as Survive a Million Monkeys' classes screen does (the avatar on a lit pedestal in a 3D room, panels left and
  right, EXIT at the bottom). See section 6.

## 2. The research behind it

**The combinations are never designed.** Each part is built once, for one slot on the one R6 body every avatar wears,
so N parts cost N, not N x M. Team Fortress 2's equip regions, Guild Wars 2's and Warframe's unlock-once, and
Overwatch's universal charms all work this way. Roblox's animation packs and Warframe's animation sets show that a
movement style shared between characters has to be built against one shared rig (BodyPoseController's `Glide`,
`Seat` and `Wingbeat` already are). Class readability is a PvP rule; in our co-op PvE the head tag's class icon, the
ability effects and the Minotaur's bigger body tell who is who.

**Just Volleyball's locker** (the study, `character/`):
- Accessories are three categories (head, face, extra), three slots each; any item of a category goes in any of its
  slots, so crown + horns + hat stack, and wings + tail + cape. Tails are "extra", worn at the hips.
- There are no exclusion rules: clipping is fixed by the game (hats grow or sit on top of hair, "hide hair") and by
  the player's sliders per slot (move, turn, scale, each within ranges the item sets).
- Gradients: each colour channel has a top colour and an optional bottom colour, a vertical fade over the item's own
  height, with "position" and "softness" sliders. No more stops, no angle.
- Also worth taking: presets (saved looks with thumbnails), look codes, tiles showing your own character wearing each
  option, a poof where the change lands, curated randomize.

**Gradients on Roblox:** our EditableImage repaint (`lookPaint`) is the only way to put several colours and a gradient
on a textured, glowing piece (TintMask is one colour, in beta; vertex colours are ignored under a SurfaceAppearance).
A still gradient costs what a flat repaint costs. An aura's gradient is free: particles take a ColorSequence.

## 3. The system

- **Class parts become cosmetics** in the accessory slots; a class "comes with" them as it comes with its aura today
  (`TClass.Aura`: put on when picked, into empty slots). `TClass.Marks` and `refreshMarks` in EquipmentWearController
  become slots.
- **Movement is one slot** (Walk, Glide, Wing Flight, Broom Ride). Its switch moves from the passives' clients
  (Doom, StoneHeart) and the MidnightRide kind to the look. A movement that needs a prop brings it (Wing Flight the
  wings, Broom Ride the broom). Wings worn with the plain walk need a folded pose and idle of their own (new animation
  work).
- **An ability borrows its part for the cast**, as Midnight Ride already brings a hidden broom: the Gargoyle's casts
  bring the wings; the Lich's crown cues do nothing on someone wearing no crown.
- **One copy of an item at a time** (unlike Just Volleyball): the wear code keys a worn part by model name and the
  wings, tail and crown each run one motion of their own.
- **No region or exclusion rules.** ADJUST's sliders per slot (a weld offset: free to draw, a few bytes a slot to
  send) fix clipping; e.g. the horns go through the Witch Hat's brim at rest, and ADJUST lifts them out.
- **Slot counts are a budget, not a design choice**: three HEAD and three EXTRAS hold only if a full lobby still paints
  its nearest players (editable images share ~78 MiB, the nearest 16 looks are painted today) and stays within
  triangles. Measure before fixing them.
- **Stats and looks stay apart**: EQUIPMENT sets stats, COSMETICS sets what is drawn. Equipping a piece puts its look
  on an empty slot so a new player sees what they wear; after that only COSMETICS decides (equipment's SHOW / HIDE
  becomes redundant).
- **Gradients**: a colour slot gets an optional second swatch (or picked colour) with MIDDLE and BLEND. Each stop gets
  its own `ColorsCore.Ramp`; each pixel mixes the two in OKLab by its height on the model, which the paint maps
  already store (`Heights`, 0-63, the paint wave's). Run over the slot's own height range, so a small slot gets the
  whole gradient. Work out a table a slot (64 heights x tones) once: painting costs what it does now, and the gradient
  stays on the piece through any animation. A model whose gradient should run along it (wings, a tail) gets a second
  axis baked by `paint_map.py` (root to tip), named next to `PAINT`. Auras: two colours a family through `auraPaint`
  as a ColorSequence. Proven offline: `Assets/ui/equipment/preview/locker/gradient_paint.luau` (the game's ColorsCore,
  the Witch Hat's real paint map).
- **A colour picker replaces the 32-swatch grid** (the user, round 2: it saves room). `ColorsCore.Ramp` already takes
  any colour. It changes the save (a colour code a slot instead of a swatch name: a migration unless before launch),
  the wire (`Worn`: 3 bytes a slot instead of 1), the Colors pass (unlocks the picker), and RANDOM (keeps drawing from
  a curated list). A row of curated quick colours stays beside it, the slot's own colour first.
- **Outfits**: saved looks (slots, aura, movement, colours, adjustments; never the class), each with a thumbnail. One
  slot is everybody's; up to 8 more (9 in all) are bought one at a time, every one the same developer product
  (`EProducts.OutfitSlot`, 49 Robux; the user's, 2026-12-08), and an outfit can be deleted (its slot stays open).

## 4. The locker screen (mock-up: `tools/uimatt/Locker.story.luau`)

The mock is a rur story built from the game's own parts, nothing wired. Renders and the script that makes them:
`Assets/ui/equipment/preview/locker/` (`render.sh` repaints the hat's gradient, draws the avatar and outfit thumbnails
with ror, renders every moment at 1080 and framed on the phone into `renders/`). The avatar is the blocky stand-in
drawn by ror on its own (`avatar.luau`): rur's ViewportFrame worker drew nothing for plain box Parts.

The layout the user approved after three rounds:
- **Top**: CLASSES | EQUIPMENT | COSMETICS, as today.
- **Left: a section rail** by place on the body, never by system: HEAD (3 slots: hats, helmets, crowns, horns), BODY
  (Torso, Legs, one each), EXTRAS (3: wings, tail, cape, hip pack, belt, jar), AURA (1), MOVEMENT (1), OUTFITS. Six
  cards from under Roblox's buttons (y 180) down to the panels' bottom (1040), 28 apart. A new kind of part is a card
  in HEAD or EXTRAS, never a new rail item.
- **Middle: the avatar on its stage**, UNDO | REDO | RANDOM | RESET | FRONT under it, EXIT in its fixed place.
- **Right: one panel** from y 165 down to 1040 as the other pages' panels, starting 30 px right of EXIT (EXIT's
  brackets reach 18 at a press): x 1180, 700 wide, four cards across. In it, top to bottom:
  - the header (section, "n / m OWNED");
  - **the slot row, centred**: each tile a picture of what it holds, "+" empty (Roblox's row; Just Volleyball's 1 2 3
    numbers were benched as `HeadNumbers`);
  - **no name / rarity / source block beside the slots** (the user asked if it was needed: no; the name is on the
    card's band, the rarity is the card's colour, the source of a locked thing is on the foot);
  - **ITEMS | COLORS | ADJUST** across the panel, centred, 40 under the slots, no words at their right. A section with
    nothing to paint or adjust (MOVEMENT, OUTFITS) has none;
  - **a rule between what is worn and what to pick** (the tabs' own rule, or one under the slots), the first row
    standing as far under it (24) as the slots stand over it;
  - the tab's content: ITEMS a scrolling grid (NONE first, owned before locked, a locked card's lock badge); COLORS the
    slot rows left (a gradient row's chip shows both colours), GRADIENT switch, TOP | BOTTOM, MIDDLE and BLEND, the
    picker right (square, hue bar, quick colours); ADJUST settings rows (the Settings card plate, slider and its own
    reset button lit gold only when moved), HEIGHT, FORWARD, SIDEWAYS, TURN, SIZE;
  - **the foot: one slab for what the tab does**, across the panel: ITEMS WEAR / WORN, or how a locked thing is got
    ("GET THE WITCH" in gold, opening its offer); COLORS RANDOM | RESET; ADJUST RESET ALL, centred; OUTFITS WEAR | SAVE
    OVER | DELETE (pressed twice: the card goes red and trembles, the button's fuse burns down).
- **OUTFITS**: three across, each card the avatar's picture in that look, empty ones "+ SAVE HERE", the worn one with
  the hanger badge, "2 / 3 SAVED" (of the slots open). After them the next slot for sale, gold under a padlock with
  its price, calling every few seconds (the padlock swings, a light crosses it), then the rest dim under small
  padlocks; any of them asks for the next. A slot bought breaks open once Roblox's dialog has closed (the server grants
  it then): the padlock shakes, clicks and blows away, the card pops gold with a flash, two rings and sparks, reads
  UNLOCKED!, its + grows in, it cools to an empty slot and is picked, and the next slot takes the padlock.

What the user sent back, as rules for the build:
- Pieces with brackets stand 24 apart where they can; 16 (UI.md's least) read as touching (TOP | BOTTOM). Colour rows
  18 apart (8 had their corners inside each other).
- Space under a rule equals the space over it.
- A tab row centred or spanning the panel, never left-heavy. TabBar's `Fill` keeps its 186 px least width, wider than a
  700 px panel's share: fix `Fill` in TabBar itself in the build (the mock centres it).
- Nothing too close to text it does not belong to (GET IT beside the name was sent back).
- What already shows on a card is not repeated beside it.
- The gradient's MIDDLE and BLEND sliders and the picker are drawn by hand in the mock: they become shared parts (a
  compact slider beside Settings' 300 px one).

## 5. Built (2026-12-08, the user: "Everything, end to end")

Steps 1 to 5 of the order of work were built in one round; the game is not live, so the save changed with no migration
(old saves' `Cosmetics`, `Hidden` and swatch-name `Colors` keys are left unread: a swatch name still decodes to its
colour). Seen working in a Lobby playtest (every section, a gradient on the hat and on the body, ADJUST on the copy and
the body, every movement, UNDO / REDO, an outfit saved with its picture, RANDOM, RESET, no errors) and rendered offline
(`Assets/ui/equipment/preview/cosmetics/render.sh`, the story `tools/uimatt/Cosmetics.story.luau`; the approved mock
stays as `Locker.story.luau`).

What the build decided (none of it asked of the user yet: say so when they review it):
- **Look slots**: Head1-3, Torso, Legs, Extra1-3, Aura, Movement (`EquipmentCore.LOOK_SLOTS`). A slot never set
  follows its piece (`FOLLOWS`: Head1, Torso, Legs, Extra1), so nothing needs writing for a new player; the first
  dress sets every slot by hand. Equipping a piece swaps its look in where the old piece's was drawn, else into an empty
  slot; unequipping leaves what is drawn.
- **Class looks** (the movements moved to the bundles on 2026-12-09: section 8): the class parts and movements are cosmetics with `Class`, owned as the class is (EquipmentService
  gives them when a profile's class count changes, so every grant path is covered). `TClass.Marks` and `TClass.Aura`
  became `TClass.Looks` (what it comes with). Walk is the empty Movement slot. Wing Flight brings the Stone Wings
  (`TCosmetic.Brings`); the Witch comes with her hat and Broom Ride; the Gargoyle with Wing Flight only.
- **A class's own part covers none of the avatar's accessories** (as the marks did); every other look does.
- **Wings worn with the plain walk** stand in their rest pose (no folded walk pose yet: step 6).
- **Borrowed parts**: a Gargoyle with no wings is lent them for a cast's cue (`WingsCue`, kept 1.2 s past it); a
  Midnight Ride caster riding no broom is lent one for the ride. Neither was seen in a playtest yet.
- **ADJUST** is saved by look (it follows the item from slot to slot), six values 0-100 (50 rest): Height ±2.5 studs,
  Forward and Sideways ±1.5, Turn ±60 degrees, Size ±60 %, Spread ±1 stud (a look's left and right pieces apart: the
  horns, the wings; the user, round 2: the height did not lift the hat over the Rex Skull, and bigger horns should part).
  HEAD and EXTRAS only (BODY pieces fit the body).
- **Paint**: a free colour or a two-stop gradient a colour slot (`ColorsCore.TPaint`), the picker for each stop, the
  32 swatches kept as the curated quick colours and for RANDOM's harmony.
- **The locker's flow**: a card pressed is worn at once (pressed again, or NONE, takes it off) and the whole look is
  sent (`Equipment.Dress`); the foot is WORN / WEAR / TAKE OFF or the way to a locked look (GET THE WITCH opens its
  bundle's card, a champion's prize and a boss's piece say where they come from). UNDO / REDO keep 40 looks; RANDOM
  rolls the slots for 0.55 s and lands an owned look (painted in harmonies with the pass); RESET is what the class worn
  comes with and the equipped pieces' looks, and every owned look back to its own colours, worn or not (the user's,
  2026-12-08; `Equipment.ClearColors`); outfits keep theirs.
- **Outfits** are named OUTFIT 1 to 9 (no typed names: that needs the text filter); each card is a viewport of the
  avatar in it, painted at 1x and built only while OUTFITS is up.
- **The avatar slides** to x 682 on COSMETICS (the mock's stage middle; `dressingRoom.SetCenter`), 960 elsewhere.
- TabBar's `Fill` centres its tabs (the 186 px least width no longer leaves a 700 px panel left-heavy).

Left:
1. Measure the painting budget and the triangles in a full lobby with every slot worn (step 4): the paint pass still
   paints the nearest 16 looks, now up to ten a player.
2. Wings' folded walk pose; the controller's keys for the rail (LB/RB turn the top tabs; the rail and the locker's
   pieces are walked by the pad's list, not tried on a pad yet).
3. `paint_map.py`'s second axis for a gradient along a wing or a tail.
4. The user's review of the decisions above.

**2026-12-09, the user's asks for COLORS, ADJUST and OUTFITS** (exact numbers, a reset for MIDDLE and BLEND, one
colour on many slots, outfits by a double press, each working on a phone and a pad): every value is a field it can
be typed into and a pad steps by one, MIDDLE and BLEND have ADJUST's reset, COLORS has a RECENT row (the last five
colours picked, starting with those already saved on the looks owned; not saved itself), and an outfit card pressed
twice wears it, or saves into an empty one. UI.md, the cosmetics locker, has the details. Rendered and swept offline,
not yet played.

## 6. The player in the world, not in the UI (built 2026-12-08)

Built as the dressing room (Maps.md section 12, `Lobby/Client/Utils/dressingRoom`), on the user's answers: the player's
body stays in the plaza and only the camera goes, to a client-only copy on a pedestal; the room is a new place in the
map's style (not the elevator), the same in the AFK world (it is a model the client clones, in neither map). The
locker's stage is that room: the locker UI goes over it as the classes and equipment pages do now. Every tab
stands one rig (round two, the user: the avatar snapped between tabs, standing higher on one; no crossfade, the same
rig). Also on 2026-12-08, as
the rework makes them redundant: **SHOW / HIDE (a class's own parts) and OVERLAP (a cosmetic over its piece) were
taken out**, the buttons, their requests, `TProfile.HiddenMarks` and `TEquipmentSave.Overlaid` (old saves still hold
those keys; nothing reads them). Every class's parts are drawn, the Witch always rides. What follows is the brief as it
was.

### The brief

The user: "the player should be in the world rather in the ui, so the player can see the auras right away. Something
like the elevator that the player is teleported when he comes back from a game to the lobby", as Survive a Million
Monkeys' classes screen: the real avatar on a lit pedestal in a 3D room, the camera on it, the panels over the world.

What exists to build it from:
- **The results elevator** (`Lobby/Client/Controllers/LobbyEnteringController/Stage.luau`,
  `Workspace.Lobby.Map.ResultsElevator`, `Lobby/Server/Services/ResultsService.luau`): a room far from the plaza, the
  camera taken while it shows (written after CameraController), dollied in, bodies placed on spots, all put back by
  `End`. The same pattern serves a dressing room.
- The AFK world has no elevator (Maps.md section 10): the dressing room has to exist in both lobby maps, or the AFK
  place opens the UI stage as today.

Questions to settle when implementing:
- Is the player's own character moved (the server teleports it into the room, as the pad anchors it) or is a client
  copy dressed in the room (`copyCharacter`, `hiddenBodies`)? Moving the real body shows the real auras, glide and
  broom with no extra code; other players must not see a body vanish from the plaza unexplained.
- What the room looks like (Maps.md section 9's kit and rules): a pedestal with its own lights, the stud style.
- The camera: framed so the avatar stands between the rail and the panel (the mock's stage centre, x 682 at 1080),
  turned by drag as the turntable is today; the movement styles need room to show (a glide, wing flight's hover, the
  broom's bob).
- The classes and equipment tabs: same room, so switching tabs never moves the player.
- Phone and pad: the stage is world, so the UI's panels stand over it exactly as in the mock.

## 7. A show room for the weapons (built 2026-12-08)

Built as the armoury (Maps.md section 13, `Lobby/Client/Utils/armoury` over `showRoom`): a room of its own from the
dressing room's generator and kit, the gun floating over a plinth in its rarity's light. Not built (to put to the
user): the avatar holding the gun, a TRY at a dummy in the room, the room's own sounds. What follows is the brief as it
was.

The user (2026-12-08): the weapons screen's gun should stand in the world too, as the avatar now does, not in a UI
viewport. Today `WeaponsController/Stage` turns the gun's own model in a ViewportFrame over Showcase art (`turntable`,
`skinStrip`), which draws no particles, lights or glows as the world does.

The same pattern as the dressing room (`Lobby/Client/Utils/dressingRoom`, Maps.md section 12), so it is built from
that, not again:
- **A client-only room, cloned far from the plaza while the screen is up**, in the plaza's style; the camera taken
  behind the cut, dollied in, given back on EXIT. Either the dressing room itself with a second stand, or a room of its
  own (an armoury: a plinth or a rack in a lit niche): decide with the user, with renders of both
  (`tools/lobby/dressing_room.py` grows a second layout).
- **The gun stands on its plinth in the world**: its emissive glow, its heat (`gunSpin`), its idle effects (held
  weapon effects) and a skin's own look as they are in a match. Turned by drag as the `turntable` does now; the room
  lit in its rarity (`dressingRoom.SetAccent`), a new gun or skin stepping on in the puff, a purchase landing with the
  room's burst.
- **Worth trying in the room** (to put to the user, not to build unasked): the avatar holding it on the dressing
  room's disc, or a TRY that fires a burst at a dummy in the room so its tracers, impacts and blasts show.
- The weapons screen's panels and EXIT stay where they are; the gun is framed where its stage stands it now, so the
  layout does not change. Phone and pad as the classes screen.


## 8. A class's movement is its bundle's (2026-12-09)

The user: what is most wanted sells the bundle. A class's movement (and the Gargoyle's wings) is seen the whole match
and in every lobby crowd, so whoever owns it shows the bundle off to everyone else. A class bought with Gems comes with
its own parts and walks. All of it is drawn only, so a bundle never plays better.

| Class | Its own (free with the class) | Its bundle's |
| --- | --- | --- |
| Minotaur | Horns, Bull Tail | Stampede (to build, below) |
| Lich | Lich Crown | Glide, Lich Aura |
| Gargoyle | Stone Horns, Stone Tail (uploaded 2026-12-09) | Stone Wings, Wing Flight |
| Witch | Witch Hat | Broom Ride (the Starter Pack too until 2026-12-09) |
| Mandrake | Spitter Shoulders | Toad Ride (to build, below) |

Built 2026-12-09 (linted; not playtested):
- `TCosmetic.Class` is a class's own parts only. Stone Wings, Wing Flight, Glide and Broom Ride lost theirs and are in
  `ShopCore`'s bundles (the Gargoyle's both wings and flight, the Lich's Glide beside its aura, the Witch's broom in her
  bundle and the Starter Pack); the Witch Hat is the Witch's own now and left both. `TClass.Looks` still lists the
  bundle's looks: `ChangeClass` puts on only what is owned, so a bundle owner picking the class gets them on.
- **Whether a look hides the avatar's own accessories** was "is it a class's part"; it is its own field now,
  `TCosmetic.OverAccessories` (Horns, Bull Tail, Lich Crown, Spitter Shoulders, Stone Wings), so the wings still hide
  nothing and the hat still covers the avatar's hats. The Gargoyle's Stone Horns and Stone Tail set it too.
- **The CLASSES page's preview** of a class not worn shows its own parts, owned or not, and its bundle's looks only
  once owned (`Classes/Stage`'s `wearsFor`): its Gems price never buys the wings. The bundles' shows on the shop's
  cards and in the theatre already wear the movement.
- **A free player still tastes it**: a Gargoyle with no wings is lent them for each cast (`WingsCue`) and a Witch with
  no broom one for Midnight Ride. The locker's foot on a locked movement reads GET THE <BUNDLE> and opens its card.
- Test profiles that owned a class before keep its movement in `CosmeticsOwned` (nothing takes a look back; the game
  is not live). A fresh profile shows the split.

To build:
- **Minotaur: Stampede** (proposed, not yet passed by the user; over a war bull to ride, a four-legged rig and a second "ride" beside the broom). A
  heavy head-down run on the shared rig (`BodyPoseController`): each footfall a hoof stomp, its dust and a small cracked
  print (`brokenFloor`'s look, scaled down), a snort of steam setting off, pawing the ground standing; its own hoof thuds
  replace the footsteps (`FootstepsController.Hush`, as the broom's hover does). Works with a gun held (the arms stay
  on the aim). Needs: a `TMovement` value, its cosmetic in the Minotaur bundle, its pose, effects and sounds.
- **Mandrake: Toad Ride** (proposed, not yet passed by the user; over Swamp Wade, knee deep in a bog puddle that follows, kept as the cheaper
  fallback). A giant toad from the Frog Launcher's kit, ridden in a hop with a splash and ripples each landing; the
  hop is a rhythm no other movement has (the Lich floats, the Gargoyle hovers, the broom glides). Needs: the toad model
  at riding size, a seat (`BodyPoseController.Seat`, as the broom's), its hop and idle, its sounds, a card picture.
- Later, if wanted: an aura for each bundle beside the Lich's, each with its own shapes and beat (no two auras differ
  in colour only).
