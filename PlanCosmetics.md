# Cosmetics: every class's parts on anyone, gradients, and the locker (2026-12-08)

The plan for the cosmetics rework, decided with the user over one session of research and three rounds of mock-ups.
Nothing here is built yet. Read with `PlanColors.md` (the COLORS pass as it is today) and CLAUDE.md's EquipmentService
section (looks, cosmetics, the Aura slot).

## 1. What the user decided

- **Any class can wear any class's parts** (the Minotaur's horns and tail, the Lich's crown, the Gargoyle's wings, the
  Witch's broom), **but only once the player owns that class**: the Gargoyle's wings unlock with the Gargoyle.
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
- **Outfits**: saved looks (slots, aura, movement, colours, adjustments; never the class), 10 of them, each with a
  thumbnail.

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
- **Middle: the avatar on its stage**, UNDO | REDO | RANDOM | RESET under it, EXIT in its fixed place.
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
    OVER.
- **OUTFITS**: three across, each card the avatar's picture in that look, empty ones "+ SAVE HERE", the worn one with
  the hanger badge, "4 / 10 SAVED".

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

## 5. Order of work (proposed)

1. Data: class parts as cosmetics, owned with their class; the accessory slots (HEAD 3, EXTRAS 3) and MOVEMENT in
   `EquipmentCore.LOOK_SLOTS`; ADJUST offsets and gradients in `TEquipmentSave`; outfits in the profile. Migration
   question first (DB migrations memory: confirm wipe vs migrate).
2. EquipmentWearController: marks become slots; one copy an item; ADJUST offsets on the welds; movement switched by the
   look, abilities borrowing their part for the cast.
3. Gradients in `lookPaint` (two ramps a slot, OKLab mix by height, per-slot range), `paint_map.py`'s second axis where
   a generator asks, auras' ColorSequences; the picker's save and wire.
4. Measure the painting budget and triangles with full slots; fix the slot counts.
5. The dressing room in the world (section 6) and the locker UI over it.
6. Wings' folded walk pose; the controller's keys for the rail (LB/RB already turn the top tabs).

## 6. Next: the player in the world, not in the UI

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
