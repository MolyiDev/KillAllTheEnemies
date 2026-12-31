# Maps.md

How this game's maps and the lobby's world are built. Sections 1 to 7 are the arena rules (learned on Ballarc's Easy
map, whose generator `tools/arena/` is in neither repo now: the rules carry over, the procedure does not). Maps are
stud-style (LEGO-like bricks at real scale), never pixel art or anime.

Section 18 is the method and the tools for a new arena map. Sections 8 to 17 are this game's lobby: the shooting range, the order of work for anything in the lobby, the AFK
place's map, the leaderboards room, the dressing room, the armoury, the SHOP's theatre, the PLAY hall's drop bays and
the map's audit. Read section 9 before changing anything under `Workspace.Lobby.Map`, section 10 before changing the
AFK place's, and run section 16's audit after any change to either.

## 1. Where a map lives

- **One Game place plays every map** (ids in CLAUDE.md's Places table and `EPlaceIds`). The pad's teleport token
  carries `MapName`, and `arenaMap` (server) moves `ServerStorage.Maps.<Name>` to `Workspace.Arena` once, on the first
  arrival, before any character spawns (`arenaMap.WaitAsync`).
- **A map is built in Studio and saved with the Game place** (`PirateCove`, `GrassLands`). Rojo never maps
  `ServerStorage.Maps`: a sync would replace them.
- **Inside a map's Model**: the playable parts in folders by area, `Blockers` (invisible walls round the play area;
  the nav grid covers only their footprint), `Caps` (section 3), `Backdrop` (section 6), `Posts` (section 5), a
  `SpawnLocation`.
  `Ceiling` is a cave's rock overhead (section 21). `ArenaCore.Bake` skips `Caps`, `Ceiling` and every part players cannot collide with (water sheets, foliage); `arenaMap` moves
  `Backdrop` to `Workspace` first. No enemy spawn parts: enemies drop in on a ring round a player, on a floor that
  leads to them (`RoundService`). The authoring contract is `ArenaCore`'s header.
- **Invisible means Transparency 1, and only bodies meet it.** Blockers, Caps, trunk boxes, emitter holders, invisible
  water and the SpawnLocation stop players, but the crosshair, shots, line of sight and every effect's landing pass
  through them (`GlobalShared.Utils.sightCast` skips any part at Transparency 1, VFX.md section 6). A part meant to
  stop a bullet must be seen; a part meant to be hidden must be fully transparent (at 0.99 it eats shots unseen).
- **Delete Studio's template Baseplate and SpawnLocation** in an arena place, or players spawn there.
- **A new `$path` in a project file may not reach a running `rojo serve`**: restart it and reconnect the plugin.
- `ReplicatedStorage.Effects` is a place instance, not in Rojo: save the place after changing it.

## 2. The pipeline

**Section 18 is the method for an arena map, with the tools that check it: start there.** What carries over from Ballarc: before a map ships, nothing
z-fights, nothing floats, and every spot a player can stand on is reached by the nav grid (section 3). Then read the
routes (section 4) and look at it from where players stand.

**A map a builder sends as a place file** goes in with `python3 tools/maps/import.py <sent.rbxl> <Map>` (Game place in
Edit; save it after), and again for each new version. `tools/maps/build.luau`'s `MAPS` says which folder is the map,
what is `Backdrop`, the point that becomes the origin and where players spawn; it bakes the floor offline, floods it
from the spawn, and closes whatever enemies cannot walk to and back from: `Blockers` of each rock's own shape, and over
the lower beaches and the sea; `Caps` over the ledges left. So never edit those in Studio: they are made again.

- **FossilDig** (2026-12-17, Matt's `MAP1MATT.rbxl`): a desert island round a pit of bones, a wide stair up to each of two decks; what
  Studio plays (`MapsCore.DEFAULT`). No mission is on it yet, so the lobby does not lead there. It is his map **dressed**
  by `tools/maps/dress/FossilDig.luau` (section 18) as it is built. His plain one is `ServerStorage.Maps.FossilDigBackup`
  and `Assets/models/Maps/FossilDig/backup/`.
- **SpiderCave** (2026-12-23, `Map2` of Matt's `Matt_2MAPS_12-23-26.rbxl`): the Spider Queen's, under a rock ceiling. Section 21.

## 3. No player stands where zombies cannot follow

The user's rule, after players were found on a shed roof, a water tank and a tree canopy, all out of reach.

- **Don't trust jump math.** `CharacterJumpHeight` 7.2, yet players got 8 to 15 studs up by climbing stepped geometry
  (canopy tiers, tank legs). Caps solve it whatever the cause.
- **Caps**: every collidable part enemies do not walk on gets an invisible part from its top to about 70 studs, or to
  the bottom of the first walkable part above it (vending machines under a walkway stop at its slab). A cap may pass
  through other non-walk parts. Transparent, so camera occlusion ignores it (Popper skips anything over 25%
  transparent).
- **Know exactly what enemies stand on**: ground, overlays, slabs, decks, roofs they reach, treads, ramps, stages, bench
  seats, flower beds. Everything else collidable is capped.
- **`CanQuery = false` on a collidable part may be ignored by Roblox** (honoured only with `CanCollide` off), so the
  bake skips caps by FOLDER (`Caps`), not by `CanQuery`.
- **The check**: every collidable top a player can stand on (5 studs of headroom free) needs a node enemies reach
  within one cell and 0.75 studs of height.
- The cost: invisible walls rise over rails and hedges, so players cannot jump over them either.

## 4. Writing for the bake

`ArenaCore.Bake` casts one column of rays every 2 studs (`CELL_SIZE`) over the arena's bounding box (the Blockers'
footprint when there are any). With a map centred on the origin those are the EVEN coordinates.

- **No face on a sample line** (odd or .5 coordinates): a ray on a face's edge is a coin toss.
- **Every obstacle covers a sample point** (centre it on an even coordinate), or the nav graph never sees it and
  enemies walk through. A thin rail between samples is harmless only where the drop past it is more than `MAX_DROP`.
- **Stairs are judged as a flight**: 1-stud treads cannot each cover a sample.
- **No roof over stairs.** Under a ceiling the bake tests a floor's headroom from 0.3 above it, and the next tread (0.6
  up) fills that box, so every tread under a roof stops being floor.
- **A stair's cheek wall stands 4.2 over its tread**, not a railing's 3.4: sampled every 2 studs, the tread two risers
  up sits 1.2 nearer the next cell's wall top, which put a 3.4 rail within an enemy's 2.5 step (`MAX_STEP`).
- **Drops**: `MAX_DROP` is 8. Up to 8 high is a ledge enemies step off; a second floor (12) is stairs only. A floor too
  high to step onto below head height (a parapet) is a wall even with ground in drop range under it
  (`ArenaCore.StepTarget`, `enemiesUpdate`'s `floorNode`); without that rule enemies dropped through a parapet.
- **Anything walked under is at least 5 up** (`CLEARANCE`, the enemy's height). The client's floor probe starts 4 above
  an enemy's feet, so a lower canopy or roof would catch it.
- **Read the routes**: a drop shows as a short route (48 studs) against the long way round (103).

## 5. Trees

Ballarc's trees were grown by space colonization (BeACastleLord's `TreeCore`). The lessons:

- **One bark block per growth segment, never merged**, each its own shade between the bark colours: that reads as a
  carved trunk. Straight runs merged into long blocks read as a plain pole and were rejected.
- **Foliage**: `Grass` cubes, 2.6 to 4.4, tumbled at random round each twig tip; a pine as flat level pads.
- **Bark and leaves never collide and are never queried.** The only collision is an invisible trunk box from the
  ground to the first fork or higher, out of a jump's reach (capped like everything else), in the map's top-level
  `Posts` folder: it stops players and the Boulder Run (struck as round, `ArenaCore.Posts`), never a monster (the bake
  skips `Posts` as it does `Caps`: a body caught on a post that thin stood there). A crane's mast is one too. The crown
  is no floor.
- **Budget**: about 190 parts a tree. Bark under 0.8 studs wide casts no shadow (the foliage shades it anyway), which
  halved the map's shadow casters.

## 6. The look

- **Real proportions**: a character is 5 studs, about 1.7 m. Storey 12, window 6 tall over a 3-stud sill, door 7.5,
  railing 3.4, stair riser 0.6 on a 1-stud tread. Doors and windows ending at a player's head read as tiny.
- **Bright and alive, for kids.** Muted ramps and an all-dirt floor read as dead. The reference is a sunny low-poly
  island: saturated sand, lime grass, bright roofs, a ground broken into paths, lawns and tracks. Enemies stay muted
  (Textures.md), so they read against a sand play area; a big green lawn where they fight hides green skin.
- **Materials**: a small textured set (`Slate` for everything built, `Wood` / `WoodPlanks`, `Metal`, `Fabric`, `Sand`,
  `Grass`, `Glass` for panes). `SmoothPlastic` reads as a placeholder: invisible parts only.
- **A facade is counted in parts, not painted flat**: glass set back in a thick wall, sills and heads proud, jambs,
  transoms, floor bands, a cornice, a plinth, end blocks in another colour. Trim only: the collision face never moves.
  Glass in front of its frame read as stickers.
- **The ground gets edges and furniture**: kerbs round every lawn (walkable), shrubs along building feet (walked
  through, no cap), lamps and bins on even coordinates (they cover a sample point and get capped).
- **A sports ground is a stadium, not a coloured rectangle**: a rounded track (corners as polygon arcs), lanes of white
  lines on brick red, grass a step lower and lines a step higher, a concrete apron, framed goals with nets, a
  grandstand of stepped rows with seats, aisles and rails, balls lying in twos and threes. Four colours plus one
  accent.
- **Props are built like the real thing, at real size**: a bench is three seat slats on rails, three backrest planks
  and square legs (its only collision an invisible seat); a lamp a post, a glass lantern and a cap; a fountain a
  brim-full basin of 35%-transparent water, a column and a bowl. Flowers stand in leaf tufts on soil; stones come in
  threes, half sunk; plants in pots with soil showing; a road has a dashed centre line, edge lines and parked cars
  (13 x 5.4 studs). Where paths cross, a round plaza with a fountain gives the crossing a reason.
- **Curves and fine lines are trim on one walkable slab**: one axis-aligned walkable part, the track, lines and stripes
  lying on it a few hundredths thick, never collided or sampled, so turned parts never meet the nav grid. Crossing
  lines each take their own height (a hundredth apart) and sink their bottoms into what they lie on.
- **Ground overlays** (paths, lawns) are 0.1 thick on the base floor and never overlap each other (z-fighting).
- **No void**: walls under a high net, and the `Backdrop` fills every view past them (out to 800 studs). Backdrop parts
  never collide, are never queried and cast no shadow; they are moved out of the arena because the bake's grid is the
  arena's bounding box.

## 7. Tripwire

Retired (Studio is driven through its built-in MCP server, CLAUDE.md). Still true:

- **Several Studios can be connected**: name the one meant (`list_roblox_studios`, the place id) before reading.
- Edit mode does not draw `ServerStorage.Maps`; a tree folder of thousands of parts overflows a children read. Read
  the saved file or a playtest dump instead.
- **Reading a reference model**: have the user export it from Studio as OBJ (`Export Selection`): every part is a `g`
  group whose vertices give its box, `usemtl` its colour (`Kd`) and material. Blender's `wm.obj_import` loads 33k
  parts in seconds; render with Workbench in MATERIAL colour.
- Read a property back to confirm a Rojo sync rather than trusting it.

## 8. The lobby's shooting range

A porch on the plaza's axis (z = -13: the ring's middle, which the SHOP and LEADERBOARDS mirror about), a corridor in
and a hall centred on it. `Workspace.Lobby.Map.Range.Hall` and `.Door` are generated; `Range.Targets` (the dummies) is
placed by hand and by script; `Range.Front` (the SHOP's portico, banners, lamps and planters, with the label) is
inserted from a model (`Assets/models/Lobby/Range/RangeFront.rbxm`).

```
python3 tools/lobby/range.py /tmp/range.json                      # the parts; "z-fights: 0" or it does not ship
python3 tools/lobby/preview.py dump /tmp/lobby.json               # in a Lobby playtest: the live place as JSON
python3 tools/lobby/preview.py render /tmp/lobby.json out/ --range /tmp/range.json    # ror, before Studio is touched
python3 tools/lobby/range_push.py /tmp/range.json                 # no playtest running; then save the place
lune run tools/lobby/range_front.luau /tmp/old.rbxl Assets/models/Lobby/Range/RangeFront.rbxm   # the front, to insert
python3 tools/lobby/range_hordes.py [lobby|afk] | --check         # the back hordes and the tough dummy
```

- **A range is bare: the guns being tried are the point**, and what decorates it is what decorates the PLAY hall:
  lines of neon. Floor, walls, a counter with one hazard band, three pilasters a side under a truss with a cream strip
  up each, a blue line round the walls and three along the ceiling, green floor lines (plain Parts 0.6 wide, 0.1 high)
  along the corridor's edges turning along the counter. No props, emblems, lamps or light sources ("clutter"); bare
  with no lines was "a hole in a wall".
- **A building's front is the plaza's kit, lifted** (Models.md section 11: lift the props, never rebuild them). The
  SHOP's portico (`Building.Base` without its body `Cube`, a closed shell), its `flags`, three ceiling lamps and two
  front planters come out of the old Lobby file through `range_front.luau`, face at x = -23, as far from the ring as
  the SHOP's. Imitating the kit with boxes read as a hole in a wall.
- **Cohesive means the plaza's own vocabulary, measured** (section 9's table): its stud Texture, greys and neon. Never
  lean on a `MaterialVariant` but `LobbyStud`: MaterialService holds no other in these places (the first hall drew as flat plastic).
- **A building's label is the plaza's neon letter meshes, never a SurfaceGui** (a yellow TextLabel on a black plate was
  rejected). One alphabet pack, 0.6 x 0.6 x 0.05 meshes (LEADERBOARDS draws them 6.75 times that, 0.5 deep, 0.6 apart,
  `#5978ce`) on a studded band with a green line under and a thin blue one over. Ids rise as the alphabet falls
  (T 3265176909, S ..6963, R ..7028, P ..7142, O ..7206, N ..7251, M ..7304, L ..7358, K ..7402, J ..7458, I ..7517,
  H ..7579, G ..7634, F ..7684, D ..7764, B ..7895, A ..7951; E 3265180705): a missing letter is found by downloading
  the ids between two known ones and keeping the mesh of that size. Fourteen characters fit a 52-stud panel at 5.8
  times the mesh. No plugin writes `MeshPart.MeshId`, so meshes go in as an uploaded Model (it lands at its authored
  world position). A Model asset cannot be archived: every upload stays in the group.
- **Dummies stood by script** go under `Range.Targets` as copies of `Target7` (a Model holding only its `Stand`, whose
  -Z the monster faces; never a body of parts, which lobby floor casts would hit), numbered on (RangeCore names a dummy
  by the number in its name): two hordes at the back, left and right, with the tough dummy `Target37` between them
  (`range_hordes.py`, `RangeCore`'s `TOUGH`), and three biters just past the counter between the booths' lanes
  (`range_biters.py`, Target34 to 36, `RangeCore.BITERS`). A booth stays out of every biter's reach (13.7 against 6.5).
- **The way in sits on the plaza's axis** and the hall is centred on it. The corridor is 16 wide (the building south of
  it has its face at z = -21.18), so it is kept short: the hall starts at x = 32, giving 23 studs of standing room
  behind the counter; a pier in each west corner takes in the neighbours' corners.
- **The plaza's arrow strips** are Beams on invisible `Floor.Arrows` parts (four of one name: rename three out of the
  way to reach the fourth by path), each destination's colour. The range's runs straight down z = -13 to the door; the
  porch's floor plate is 0.06 thick so the strip (0.09 over the plaza floor) stays above it.
- **Moving the hall moves `RangeCore`'s `ORIGIN` and `BOOTHS` and every dummy with it.**
- **The z-fights were fillers**: a block under the floor with its top on the floor's plane, one over the ceiling, a
  front 0.02 from the neighbours'. The generator counts two drawn faces on one plane facing the same way with
  overlapping rectangles (unless buried in a third box) and takes in the plaza parts that reach the hall. The front
  stands 0.34 proud of its neighbours on purpose.
- **Light is measured on a body, not judged on walls.** `Lighting.Ambient` is 250, so indoors is already fully lit: fill
  PointLights and SurfaceLights on top clipped a pale block to white at the door (255, 255, 238 in a render, against
  the plaza's 216, 208, 197). Neon carries no light.
- **What collides is what stops a shot**: trim and neon have `CanCollide` and `CanQuery` off, so the range's sight cast
  (`RangeCore.SightParams`: Hall and Door) passes them; floors, walls, counter, pilasters and the berm are on.
- **Read the place through a playtest**: edit mode gives names, not geometry, and Studio's autosave can be days old.
  `tools/lobby/dump.luau` returns every part, texture and light; `place.luau` turns that into a file `ror` draws (a
  MeshPart's `InitialSize` set from its `MeshSize`, or every mesh draws at its own size).
- **When building**: every parent is named uniquely (a path finds the first child of a name); build the new piece
  beside the old one and swap it in at the end.
- **The lobby's Lighting is the old Lobby place's** (`lobby.project.json`): noon, latitude 0, Ambient 250,
  OutdoorAmbient (10, 7, 34), bloom 1 / 24 / 2, SunRays off, Atmosphere density 0 (both 2026-12-16), and one Sky,
  `DeepSpace`. `Assets/models/Lobby/Sky` makes it and everything in front of it (Architecture.md, "The sky"): `sky.py` the six faces,
  `deep.py` the meshes and pictures, `film/film.sh <dump.json>` films the game's own code over the dumped lobby, then `to_fbx.py`,
  `upload.py --go`, `build_place.luau` and `put.py <lobby|afk>`. What its rounds taught: pixels of 4 texels read as too big (1 texel, far is
  small); depth is dust painted in front of light, then real things in front of the sky; straight down stays empty for the planet
  and the map; Roblox's Lf looks along +X, Ft along -Z; a SurfaceAppearance only where something is see-through (Studio uploads a
  texture pack for each, and its rate limit leaves them bare). Both places have it (2026-12-16); a change goes into both, `put.py lobby` and `put.py afk`, each open in Edit. Never
  a second Sky: with two, Studio's editor drew one and a playtest the other (the old `Afternoon Sky`, taken out
  2026-12-14). Rojo's plugin does not write `LightingStyle`: set it in Studio.

## 9. Building anything in the lobby: the order that saves the rounds

Section 8 took four rounds of "no"; every one was answerable before building, from the place itself.

### Before drawing anything

1. **Dump the live place and render it** (`preview.py dump`, then `render`): the thing to change and its neighbours,
   from where a player stands, in the SAME frame (a camera that takes in the SHOP and the range together). Every "it
   does not match" was visible side by side and invisible in a close-up.
2. **Inventory the neighbours as a kit, with numbers** (the table below). If the plaza has the piece, LIFT it out of
   the old place file (Models.md section 15); build from boxes only what the plaza has no piece for.
3. **Find the axes before placing**: the ring's middle is (-68, -13); the SHOP and LEADERBOARDS mirror about z = -13
   and PLAY and the range face each other along it. The user checks "centred" against the floor's arrow strips.
4. **A reference picture is for mood; ask what the lobby's own answer is.** Survive a Million Monkeys' range (dark,
   hanging lamps, crates) copied into the neon plaza was rejected; the idea carried over (a hall, a firing line,
   dummies).

### What the user has said, as rules

- **Cohesive = the same pieces, not the same colours**: same stud Texture, greys, neon, and the same lettering, band,
  banners and planters as the building next door.
- **The feature is the point; decoration is lines of neon.** Props, emblems, floor paint, lamps with cones: "clutter".
  The PLAY hall's vocabulary is the whole allowed set: neon lines on floor (green and blue Parts, 0.6 wide, 0.1 high),
  walls and ceiling, strips up pilasters, banners, planters at doors, flat ceiling lamps. Bare is also wrong.
- **Space where the player stands, not where they walk**: 20 studs or more behind a counter; a corridor as short as
  the neighbours allow.
- **Centre everything on the way in**: door, label, hall, and the arrows, which run all the way to the door.
- **Nothing near a title competes with it** (a neighbour's neon band beside the label was called out).
- **A body near a door must not go white**: measure a pale block in renders against one in the plaza (section 8).
- **Far is not hidden**: the old results elevator, 700 studs off at z -717, was seen through the PLAY hall's window. A
  set only one screen uses is stored out of the world and brought in by the client while it shows: the show rooms and
  the results' recovery bay (`ReplicatedStorage.Models`, Rojo's, cloned and parented only while their screen is up).
- **Removing a thing means the building, the model and its pointers** (the black market: kiosk, zone, its arrow strip).
  Its data elsewhere (a gun rarity of the same name) is not it.

### The plaza's kit (old and new Lobby place, same coordinates)

| Piece | Where (old file: `Workspace.Map`, new: `Workspace.Lobby.Map`) | Numbers |
|---|---|---|
| Stud | the wall's own material: `MaterialVariant` `LobbyStud` ("Studs in one layer", below); a `Texture` named `Stud` on what has them on some faces, shifted, or 1 a tile | the picture `rbxassetid://7447638591`, 2 studs a tile (1 on small Parts) |
| Greys | every building | `#3e4048`, `#4b4c56`, `#5b5d69`, `#63667a`, `#767a93` (floor) |
| Neon | every building | blue `#5978ce`, green `#6db665`, cream `#b0ae92` |
| Portico | `Buildings.SHOP.Building.Base` (not `Cube`, its body: a closed shell) | 65 wide, 3.8 deep, band y 19 to 32.5, one opening 52 by 16; face 22.6 from the ring |
| Body | `Base.Cube` | 70 wide, 34.9 high, 33 deep, a room 47 wide with a ceiling at 17.1 |
| Label | `Building.text` | letter meshes (section 8), middles on the band's panel, 2.13 behind its face, y 25.6 to 25.8 |
| Banners | `Building.flags` | frame 75 wide and 40 high, 10.9 behind the face; banners out to 45.8 each side; chevrons are Beams |
| Ceiling lamps | `Building.Lamps` | flat cream panels at y 17 |
| Planters | `SHOP.extra.plantbed2`, benches `extra.bench` | 2.7 square at the room's corners |
| Floor lines | `Buildings.PLAY.Building.floor` | Parts 0.6 wide, 0.1 high, blue and green neon |
| Arrow strips | `Floor.Arrows` (four) | Beam 10 wide, texture every 6 studs, a colour per destination |
| Terraces | `Floor.Part` at z -76.8..-61.2 and 35.1..49.4 (x -35..20) | the 96-wide slot between them is the range's front |

**Studs in one layer** (2026-12-29, the user's yes on a before and after): a stud `Texture` on each face of a wall is a second drawing of
all of it, lit again. The same pattern as the wall's own material is one: 24.4 -> 20.5 ms a frame on a weak PC (Radeon 610M, 1080p, highest
graphics), 181 -> 142 on the A13 at level 10. `tools/lobby/lighter.luau` turns the Lobby's and the AFK world's (`python3 tools/studio_mcp.py run
lobby tools/lobby/lighter.luau --save`), and is **run again after new pieces come in** (the generators still lay Textures: what has all six at 2
studs a tile, unshifted, is turned). A piece turned has its `Color` 1.1318 times lighter, for its map only darkens: read its look from the
screen, never its Color from the table above. The map and that number come from `Assets/models/Lobby/studs/make.py`, fitted to Studio's own
pictures. Its texture pack is made by Studio some
seconds after its map is set, so the script waits for it before a save (without it a phone reports "Failed to load" at every join).
Look at `preview/studs_one_layer.jpg` there. The market's closed cave keeps its Textures: they cost the plaza nothing.
**No sign light of the plaza casts a shadow** (PLAY, SHOP, LEADERBOARDS: 12 to 15 ms on the A13), and PLAY's lamp ends 36 studs short of its
hall's front, or it lights the walls outside blue through them.

### Tools, and what each one cost to find out

- **Reading**: edit-mode reads give names and a few properties; the whole place comes from a playtest
  (`preview.py dump`). The old Lobby file has everything (Beams, sequences, meshes): `lune` reads it once stripped.
- **Seeing**: `ror` draws the dump (`preview.py render`) and a model in the place (`ror render model.rbxmx --map
  place.rbxl`). Every asset is private to it: `preview.py` fetches them through Open Cloud into `research/LobbyAssets`,
  and in an `.rbxmx` `rbxassetid://N` is rewritten to `file://<abs>/N` (setting `MeshId` in lune is not enough: the
  file's `MeshContent` wins). Paths handed to `place.luau` must be absolute. Not drawn: Beams without both attachments,
  SurfaceGui text.
- **Writing**: same-named siblings are reached by renaming the ones before them and renaming back. Meshes and Beams go
  in as an uploaded Model. Edits made during a playtest are lost; the pushers refuse to run then.
- **Rojo and Lighting**: `lobby.project.json` owns Lighting's properties except `LightingStyle` (set it in Studio). Sky
  instances live in the place.
- **Save the place yourself** (`save_place`, never a publish) once a change is in, and say so.

## 10. The AFK world's map

The AFK place runs the lobby's code, so its map keeps what that code finds by name (`Lobby.Map.Range` at its
coordinates, `Lobby.Pads`, `Lobby.Map.Extra.AFKWorld`) and changes the rest. An exact copy of the lobby's map was sent
back ("why is it another place"); of three layouts built side by side (`Assets/models/Lobby/AfkWorld/preview/A.png` to
`C.png`) the user picked the hub (C).

```
PREVIEW_PLACE=74888852793140 python3 tools/lobby/preview.py dump research/afk/current.json   # a playtest of the copy
python3 tools/afk/layout.py research/afk/current.json research/afk                          # AfkWorld.json / .luau
python3 tools/lobby/preview.py render research/afk/AfkWorld.json <out> --cameras '[...]'      # offline, before Studio
python3 tools/afk/build.py research/afk                                                      # into the place, in Edit
sh Assets/models/Lobby/AfkWorld/preview_levitation.sh [north|south|close|east]                # the floating beds, filmed
```

### The order of work for the next change

1. **Change `layout.py`, never the place by hand**: the map is rebuilt from `ServerStorage.AfkWorldSource` (the lobby
   copy the dump came from) on every build.
2. **Read the report**: every line empty but "floating: N beds lifted" and the lamps that lost their wall. It checks
   `HOLE` (a point inside the walls with no floor), `LOOSE` (a piece touching nothing, pillars and lifted beds aside),
   `SUNK` (a piece placed inside something solid), `LAMPS TOO CLOSE` (under 12 studs apart); pieces in a pad or a ship
   are dropped before any of it.
3. **Render offline** (emitters off: ror draws a running one as a column) from where a player stands AND close on every
   joint the change made: "they don't connect" was visible only up close.
4. **Build, count, save**: `build.py`, then count `Workspace.Lobby` against the JSON's Lobby subtree, then `save_place`.
5. **Playtest what moves or stops a body**: run and jump a body at each wall from the floor and the terrace tops (from a
   start not inside a block: one put inside drops through the floor); read a lifted bed's height twice and the
   `Levitation` folder's count.

### What the user asked for, as rules

- **The hub**: SHOP, LEADERBOARDS and the PLAY hall come down. The four pads stand round the plaza where the side
  buildings stood, each with its ship (the PLAY hall's `Queue` rails), fronts 35.5 off the plaza's axis, so parties
  form among players hanging out. The west end is a lawn with AFK in the plaza's letters on a plinth, benches and beds.
  Arrow strips to buildings that are gone go with them.
- **Nothing stands in a pad or a ship**: every lobby piece whose box meets one goes; the rows stand far enough in that
  the ships' backs clear the floating pillars.
- **Nothing floats, nothing is buried**: dressing touching nothing solid but other dressing goes; a bed needs floor
  under all four corners (touching a block's side is not standing on it), and one half over an edge is moved onto its
  block. The vines and waterfalls on the floating pillars are the lobby's own, as designed.
- **What floats can be lifted instead** ("with a force under them, going up and down slowly"): a bed touching nothing
  goes to `AfkWorld.Floating` and `AfkController/Levitation` bobs it over a field of light (VFX.md 71). Those Models
  are `ModelStreamingMode` Persistent: the client moves them (BulkMoveTo, one call a bed a frame) and must hold them
  whole; the server's copies stand still.
- **No two lamps side by side** ("look strange this close").
- **A lawn is edged**: a studded kerb (`kerb()`) with the plaza's green floor line along its top, open where the walk
  comes in, flush with the blocks either side. **Lines meet at the corners**: the long sides' lines run past each
  corner by half a line, the short sides' stop at their edge.
- **Nobody leaves the map**: invisible walls (`AfkWorld.Blockers`, Transparency 1) flush with the floor's own edges,
  from 100 under the floor to 200 over it, with a lid, closing every side but the range's doorway (walls 2 studs past the
  floor's end let a body slide out under them). `walls()` in `layout.py`; section 16 has the check.
- **Lit as the lobby is** (a night look was "too dark"), and **no results** (`ResultsService` shows none here).

### Engine and tool facts found here

- **A dump is numbered by a playtest's walk; Studio's Edit lists some children in another order.** `build.py` finds
  each piece by its path and, between same-named siblings, by its box's middle (refusing one off by half a stud), and
  finds every piece before anything changes.
- **Instances cross between Studios with `tools/studio_copy.py`**: `SerializationService` from `execute_luau` in Edit,
  bytes as base64 in slices under ~60 KB. Serialize only what is parented: an unparented instance hung that Studio
  until the call timed out, and every later serialize waited too. A `BubbleChatConfiguration` cannot be reparented.
- **Rojo not running is no reason to wait**: `tools/studio_push.py` builds the script trees (sources over 190,000
  characters through `ScriptEditorService`).
- **Studio's capture can draw nothing** (black world, GUI only) while the window is off screen, and never draws a
  BillboardGui made by client code. Judge the map in ror; read a playtest with probes.
- **Filming a client module on the map** (`preview_levitation.sh`): `place.luau` makes the place from the layout's
  JSON, `lobby_model.luau` takes its Lobby out as a model mounted as `Workspace/Lobby`, the module is copied with its
  `PlayerScripts` require pointed at a stub and its sprite ids at local PNGs, and the ror script returns
  `function(Context)` (a bare script fails "did not return exactly one value").

## 11. The leaderboards room

The LEADERBOARDS building's room (`Workspace.Lobby.Map.Buildings.LEADERBOARDS`, interior x -91 to -45, z -84 to -62,
floor 0.98, ceiling 17.1): three boards in one row on the back wall (the user's, 2026-12-19): TOP DONATORS flat in the
middle (12.6 wide, its back at z -83.55), MOST KILLS and HIGHEST WAVE (16 wide) hinged 0.35 past its edges and turned
20 degrees in, never tucked behind it ("they look at the back of the middle one"); each side board's #1 of all time
stood beside it as a statue, the #1 donor on the middle plinth. The back corners' plants and ceiling lamps went for the
side boards (the push deletes them), and each title band has one thickness of neon on all four sides. Its pieces are the plaza's: a copy of Survive a Million Monkeys' leaning, scrolling
neon marquee was sent back ("an exact copy of samm"); each title is a studded band with a neon line under and a thin
one over. `Boards` is generated; the rest of the room is the old place's.

```
python3 tools/lobby/leaderboards.py /tmp/boards.json         # "z-fights: 0, out of the room: 0" or it does not ship
python3 tools/lobby/preview.py render lobby.json out/ --leaderboards /tmp/boards.json   # offline, the old boards swapped out
python3 tools/lobby/leaderboards_push.py /tmp/boards.json    # Edit, no playtest; then save the place
Assets/ui/leaderboards/preview_statues.sh room|both|front|side   # BARE=1 for the pose alone
```

- **What the code finds by name**: `Boards.<Kills|Wave|Donations>.Board.Screen` (the SurfaceGui, Front face), `.Sign.Face` (the
  title plate), `.Pedestal.Plate` (the plaque), `.Pedestal.Stand` (the statue's feet and facing, never seen),
  `.Pedestal.Glow` (the pixels rise off it). `Boards` is a Persistent Model; the server reads the boards only in a place
  that has it, which keeps them out of the AFK world.
- **Each board is one assembly in its own frame**, so the z-fight check runs in that frame; a room check keeps every
  corner in front of the wall's pillars (z -83.97), under the ceiling and off the side walls.
- **The statue is the server's** (`LeaderboardService/Statues`): the #1's real R15 avatar, layered clothing and all
  (never the match's R6 body), parented to `Boards.<Stat>` as `Champion`, the one going renamed `ChampionLeaving` for
  1.5 s first. Built on a client it lost its clothes and face.
- **The plinths stand where the benches stood** (the push deletes the benches and five blank panels); each faces a point
  by the door, so the statue greets whoever walks in.
- **Each board's neon is its own colour** (red for kills, cyan for waves: `ACCENT` in the generator and
  `LeaderboardController`'s `ACCENTS`: change both together); frames and plinths are the plaza's studded greys.
- **The #1 donor stands in the room's middle**: the grander plinth (`Boards.Donations.Pedestal`, gold `#ffc93c`, neon
  up its corners) on the circle's middle (x -68, z -73.16), facing the door. #1 ON BOTH has no plinth of its own: the
  two side statues take its look.
- **The circle under it is gold** (the user's: `Building.Base.mid.Cube.001`, the old place's neon mesh, set by the push
  to the donations' gold). The building's outside green neon stays.
- **No head tags at the room** ("the head tag bothers"): `LeaderboardsCore.IsAtBoards`, the part `Floor.GrayLine`
  (z -92 to -51, the user named it), only as wide as the room's side walls (x -92.9 to -43.1). The arrows' lane and the
  room's own floor band are not it (both tried, sent back). HeadTagController hides tags there as in the range, never
  in the AFK world.
- **A statue is taken only once it is all in** ("sometimes the animations don't load, their crowns or their effects
  too"): the client waits for its root, head, chest, hands and six joints with both ends (`isComplete`), and the server
  sends the body Persistent.

## 12. The dressing room

Where the camera goes while the classes screen is up (CLASSES, EQUIPMENT, COSMETICS), so the avatar is seen in the
world, aura, glide, broom and all. The user's rules: **the player stays in the plaza** (only the camera moves; the
avatar on the pedestal is a copy on that client alone), and **it is a place of its own in the map's style**. It is a model Rojo maps to `ReplicatedStorage.Models.DressingRoom` (Lobby and AFK), which
`Lobby/Client/Utils/dressingRoom` clones far from both maps (`Tune.PLACE`, y 250, z 4000) and parents only while the
screen is up: no change to the AFK layout, nothing streams.

```
python3 tools/lobby/dressing_room.py research/afk/current.json Assets/models/Lobby/DressingRoom/room.json   # "z-fights: 0, loose: 0"
python3 Assets/effects/dressingroom/make_dressing_room_effects_rbxmx.py        # the kit (and with --local, for ror)
lune run tools/lobby/dressing_room.luau Assets/models/Lobby/DressingRoom/room.json \
    Assets/models/Lobby/DressingRoom/DressingRoom.rbxm Assets/effects/dressingroom/dressing_room_effects.rbxmx
Assets/models/Lobby/DressingRoom/preview.sh                                    # offline, from the screen's camera
```

- **The camera, the cut and the lights are `Lobby/Client/Utils/showRoom`'s**: one show room up at a time; asked for
  another, the cut goes to black, gives the first back and takes the second. `dressingRoom` keeps what stands on its
  disc, its framing (`SetCenter`, eased) and its drop.
- **What it is**: studded floor and walls in the plaza's greys, pilasters with cream strips, a blue line round the
  walls, green floor lines from the camera to the pedestal, a dark niche framed in blue neon behind the avatar with a
  square ring of the accent, the plaza's planters lifted either side (read from a dump, never rebuilt), a round
  two-tier pedestal with accent rings and a pool of it on the floor, a studded disc that turns with the avatar, a shaft
  of light (two FaceCamera Beams) and a SpotLight from a truss. No roof: lit by the lobby's noon.
- **The code finds pieces by name** (`dressing_room.py`'s header): `Origin`, `Pedestal.Disc`, the `Accent*` parts, the
  `Run*` floor lines, `Rig.Light` (attachments `Top`, `Bottom`, the SpotLight), `Rig.Feet` (where the kit rides).
  **Rojo's copy keeps no PrimaryPart**: the room is placed by its `Origin` (its pivot was its box's middle, 15 off).
- **The accent is the shown thing's rarity**, eased in with a flash; the kit's particles are recoloured through
  `fxPaint`.
- **Nothing bright behind the UI's words** (cream strips behind WEARING's title were taken out). The screen's dim is off
  over the room; the panels are opaque plates.
- **A tab change moves nothing** (the avatar snapped between tabs; no crossfade, one rig): the equipment page's copy
  lives as long as the screen (`EquipmentController.StageCopy`) and CLASSES stands that one while it shows the class
  worn. Only another class on CLASSES gets its own copy, stepping on in a puff; a copy off the disc waits hidden by
  `hiddenBodies` (moved under the floor, a glide's or wings' springs read the jump as motion). Every page lets a flyer
  down alike (`classAvatar.HoverOf`).
- **The framing is the old stage's**: feet at 830 and 380 px tall on the 1080 page (`avatarTurntable.STAND`), worked
  out from the page's scale every frame. A flyer is let down to `FLY_CLEAR` so the Lich's crown clears the class name.

## 13. The armoury

The weapons screen's show room ("the most satisfying and juicier it can be"; PlanCosmetics.md section 7): the gun on
show is a copy of its model floating over a square studded plinth in a column of its rarity's light, in front of a wide
ring of it in the niche. A room of its own built by the same generator from the same kit:
`ReplicatedStorage.Models.Armoury`, which `Lobby/Client/Utils/armoury` clones over `showRoom` (Lobby and AFK).

```
python3 tools/lobby/dressing_room.py research/afk/current.json <room.json> armoury   # "z-fights: 0, loose: 0"
Assets/models/Lobby/Armoury/preview.sh [stills|film|film_flask]    # builds Armoury.rbxm; stills; the code filmed
```

- **The pieces** (`dressing_room.py`'s `armoury` layout and `plinth()`): the dressing room's shell in a narrower room,
  a plinth of two studded square tiers, a band of the accent round the base and a rim round the tier's top edge that
  the corner neon runs into flush, as one frame (corners stopping short "look strange": **neon lines end on another
  line or a part's edge**), a cap with a lens, a pool, a column (`Rig.Column`'s `Accent*` Beams), the white shaft, and
  `Rig.Heart` where the gun floats. Nothing on the plinth turns: the gun floats free.
- **Light stands behind what is shown** ("the light is going through the weapon"): a camera-facing Beam is a sheet drawn
  over everything behind it, so the column and shaft stand `BEHIND` (2.4 studs) back of the gun's middle.
- **Every gun at its own size; the camera moves** (scaled to fit, "a minigun is tiny while a revolver is huge"): the
  camera stands back until the gun's box (at least `MIN_STUDS`, 3.4) fills 540 px round the stage's middle (960 by 530
  of the 1080 page), easing over half a second. A long gun is lifted until its lowest point clears the plinth. The gun
  is turned on the picture's axes (`GunPicture.FromGun`) by the stage's pose each frame; only the purchase's pop and
  the hand's swell change its size.
- **The moments**: the gun drops into the column and is caught on a spring (`Land` on the lens, a flash, the camera
  dipping); another gun or look steps in from a hop (`Swap` at the Heart); a purchase, level or back gun throws `Paid`
  in the moment's colour (pink, gold, green), flashes the room and flares the gun's emissive (loose parts: free
  writes); a click throws `Cheer`. Lit in the gun's rarity.
- **A gun's real size is its held size**: `buildGunTool` scales a Tool to the data's `Length` (the Minigun's 3.6-stud
  model is held at 4.5), and the armoury's copy is scaled the same. **`Model:ScaleTo` sets a scale outright** and a
  model can carry its own (the lobby's Minigun is at 1.5): a swell is `ScaleTo(own * swell)`, never `ScaleTo(swell)`.
- **A ring flat round something the camera is close to is wider in the picture than in the room**: 12-stud rings ran
  across the frame; they ring the gun at 7.
- **A story has no room** (`armoury.IsUsed = false` in `Weapons.story.luau`). With the room the screen's dim and blur
  are off, blurred again behind the offer card.
- **Filming the real code offline** (`film.luau`): copies of `showRoom` and `armoury` with requires pointed at the
  client's own `Motion`, `UiClock` and `fxPaint`, a budget that throws whole bursts, a cut parented to StarterGui; ror
  records the camera the module writes and films it again on `--camera-track`. It found faults no still would (an
  accent asked for before the room was built was dropped).
- **Gun models offline**: `tools/lobby/local_model.luau ids` lists a model's content, `tools/ree/gunmeshes.py` fetches
  it into `Assets/models/Guns/meshes`, and the second form writes a copy reading those files.
- **A gun of several looks shows each in turn** (the Potion Flask): the look it is built showing for `REST_LOOK`, then
  each other for `LOOK_SECONDS`, lit (`LOOK_GLOW`), hopping in the `Swap` burst in that look's glow colour
  (`armoury`'s `cycleLooks`, any model with `Body` twins).

## 14. The SHOP's theatre

The SHOP building's room as a glass show case (the user's: "a theater with a random featured thing of the shop that
the player doesn't have... like inside a cage with glass, like everything is contained"): sealed behind a glass front
in the portico's opening, a featured offer's scene plays in the world with the game's own effects. The keepers first
asked for (WEAPONS and CLASSES figures) were taken out: the HUD's buttons open those screens. `Theatre` is generated;
the room's shell is the old place's. The push takes out the counter and everything inside the glass.

```
python3 tools/lobby/theatre.py /tmp/theatre.json            # "z-fights: 0, against the room: 0"
python3 tools/lobby/preview.py render <dump> <out> --theatre /tmp/theatre.json --cameras '[...]'
python3 tools/lobby/theatre_push.py /tmp/theatre.json       # Edit, no playtest; then save the place
sh Assets/models/Lobby/Theatre/film.sh front|plaza|side [seconds]   # a scene filmed on the real lobby
```

- **Which show comes on** ("the order of the theatre is broken"): never at random. `TheatreController`'s `ALL_SHOWS`
  order (Minotaur, Lich, Gargoyle, Mandrake, the Shark Launcher) from the one just shown, skipping offers the player
  owns unless they own them all; the hologram's arrows put theirs on next and the round goes on from it. A class's show
  moves on 3 s after its ending (`AFTER_ENDING`). The test profile owns the Minotaur, Lich and Shark offers, so a
  playtest never shows those cases.
- **The room, measured with raycasts**: floor top 0.981, ceiling 16.97, side pilaster faces x -91.35 and -45.21, the
  portico's inner frame z 35.2, **the building's shell at z 59.47** (solid behind: a case built past it was drawn over
  by the shell's inner face; render with a piece removed before building into the space behind it). Renders:
  `Assets/models/Lobby/Theatre/preview/`.
- **The case** (deepened twice, "so it has more space to go back"): glass at z 35.25 under the room's lintel, the back
  at the shell faced with a back wall of its own, a stage 22.4 deep. A studded sill (1.2 high) and header wall to wall,
  two posts with cream lines either side of a 22-wide middle pane, three panes of see-through plate (Transparency 0.9,
  **never Glass material: it hides the particles behind it**), two leaning glints on each. The back wall carries a dark
  niche framed in the accent (`Backdrop`, the offer's card face) between cream lines. Its own ceiling, two accent lines
  along it and three hatches (`Hatch1..3`) where every body comes in: nothing walks in from off the stage. A neon line
  round the stage's floor, along the sill and under the header (`Accent*`). The marquee is the header's whole front (a
  band inside it was "underwhelming").
- **The user's rules from round one**: a case has one lighting language, its own (the room's lamps "don't go"); a title
  on a black plate is "underwhelming" (now the offer's card face across the header); switching and buying are done on
  the glass (the hologram, `TheatreController/Screens`), never prompts; the sound is off until the player turns it on.
- **What the code finds by name** (`TheatreController`): `Case.Stage` (a scene's origin on the floor, +Z to the glass),
  `Case.Accent*` and each `HatchN.Rim*` (painted the show's colour), `Case.Glass*` (frosted between shows),
  `Case.Marquee.Face`, `Case.Backdrop`, `Case.Hologram` (the three SurfaceGuis; the hologram's part is invisible and
  queried, so it takes the clicks), `Case.Sill` and the floor lines (the room throws stay in). `Theatre` is Persistent.
- **A show coming on fades in** (a tube stutter on each change was not liked): every surface from dark over 0.45 s
  (`Screens`' `FADE`), the frost clearing under it.
- **The scenes**: a class bundle's is the shop card's own scene code (`ShopController/Stage/Show`) with a scene of its
  own for the case (`MinotaurCase.luau`, the Ghost Axe shorter and Frenzy's hop lower to stand under the ceiling), laid
  by `Show.Placed` and run by `Show.InWorld` with the real effects modules (`IsFxStepped`). **The card and the case end
  alike**: never a walk or turn of the case's own; a turn spans the whole leap (a turn in the crouch's first fifth or a
  late square-up read as a robot's). The Shark Launcher's is `TheatreController/SharkShow`: every body through the
  right hatch and kept in the right third (bodies in the middle took each shark out of the muzzle before it was seen),
  the launcher in the middle at 2.2 times its size firing near level into the right wall (aimed at the wall's foot, the
  nose pitched down in a snap). Measured offline first (`PROBE=1 SCENE=<scene file> sh Assets/ui/shop/show/render.sh
  minotaur`), then filmed on the real lobby.
- **Everything is contained** ("it disconnects me from the thinking that it is sealed"; the glass side matters, the
  wall side does not): the fight stands in the stage's back half. **A giant's blow lands about 13 studs ahead of him**
  and he holds the axe there, so with the case as deep as the room he lands 3.7 off the back wall facing the glass, 18.7
  from it (check from the side: `film.sh side`). Thrown bricks stay in the stage (`thrownPieces.Rooms`), and corpses
  (`Zombies`' `TKit.Room`). Particles are left free.
- **Its sound off means all of it**: bricks land through shared pools (`thrownPieces.BrickLanded`), so the case's room
  says `IsHushed` while the sound is off ("the debris sounds inside the box").
- **A show runs only while the camera is near** (starts within 110 studs, taken down past 130), never the body: a
  screen's show room takes the camera 4,000 studs off while the player stands at the glass, and a show run on unseen
  cost 1.2 ms a frame (profiled 2026-12-08). A show taken down comes back from its start, behind the frost.

## 15. The PLAY hall's drop bays

Behind each queue pad, four drop pods stand on hatches that open onto the planet (the user's, 2026-12-14: "the pods
... already built in studio", "the floor below the pods doesn't open", "the planet CAN be built in studio", "the 4
pods ... too close to the other 4 pods", "too close to the center fountain", no gantry: "only the pods and the door
below"; round 2: holes onto the planet along the walls, the rim's corners not square, the door too small for the
legs). `Workspace.Lobby.DropBays` and the planet are generated; the hall's own pieces are moved, never rebuilt.

```
python3 tools/lobby/preview.py dump <dump.json>                     # a Lobby playtest (PREVIEW_PLACE for the AFK's)
python3 tools/lobby/drop_bays.py plan <dump.json> <out> [--afk]     # the report, <out>/preview.json, <out>/bays.luau
python3 tools/lobby/drop_bays.py redo <dump.json> <out> [--afk] [--from ROUND_n]   # onto a place a round built
python3 tools/lobby/preview.py render <out>/preview.json <renders> --cameras '[...]'   # before Studio is touched
python3 tools/lobby/drop_bays.py push <out> [lobby|afk]             # Edit, no playtest; then save the place
python3 Assets/models/Lobby/Planet/put_planet.py <lobby|afk> <x> <y> <z>   # the planet's centre: 1,684 under the floor
```

- **The hall was made longer by pushing its end wall back** (the user's way to get room: 48 studs, x -314 to -362):
  every piece between the mouth and the end wall is stretched along x by 1.4 (a piece over 30 long and every floor
  overlay resized, a lamp, a planter, the fountain and anything turned moved whole), the end wall and its PLAY screens
  moved whole. The plan is made from the dump taken before any bay (the round-1 dumps are kept for it) and finds every
  piece by its path and place before changing any: on a place in another state it stops at the first piece. Each
  round's numbers are a table in the script's head (`ROUND_1`, `ROUND_2`): `redo` puts back everything the earlier
  round cut and builds the new one.
- **The base slab stops 6 studs short of the side walls**, where plates and neon lines lie with 0.44-stud slits
  between them: with nothing under the station they showed nothing, with the planet under it they showed the planet.
  The slab's edge pieces now reach the walls (`SLAB_EDGES`).
- **A Part cannot have a hole**: each floor Part a hatch passes through (the slab and the overlay plates) is replaced
  by the rectangles round the holes, cloned from it with its own turn, their top and bottom stud Textures offset so
  the studs carry on. A face's studs count from its top-left corner (on Top: u along the part's -X, v along its -Z;
  ror's calibration against a client), so a piece's offset is the part's plus how far the piece's +X and +Z edges sit
  in from the part's. Round 1 counted from the other corner, dropped the turn of the two plates and showed a seam.
- **The numbers** (`drop_bays.py`'s head and `PadsCore.PODS`, changed together): a pod's folded legs reach 5.26 studs
  out along both of its axes (at its corners), so a hatch is 10.7 square (0.09 to spare) and pods stand 11.3 apart
  (a 0.6 strip of floor between hatches), a bay 45.8 long. Lobby: pads 31 from the hall's axis and 55.7 apart, pods in
  a straight row 21 behind the pad's middle, 9.9 between the two bays of a side, each bay 1.84 inside the green floor
  rectangle's lines. The middle ground's blue lines moved out to 37.5 (they ran under the pads' front edges).
- **What the code finds by name** (`DropBayController/Bay`): `DropBays.<Pad>.Hatch<n>.LeafLeft` / `LeafRight`
  (hinged along the edge away from the hole's middle), `Pod<n>` (taken out on the client for its rig), and
  `Workspace.Planet.Clouds`. `PodWall<n>` (invisible, collides) keeps bodies out of a pod and off an open hatch.
- **The AFK world** gets the same bays with `--afk`: no stretch; its pads (and their `AfkWorld.<n>` spot and zone)
  move to 47.8 apart about the middle of the plaza's free run (`AFK_RUN`: the range's wall to the blocker), 2 studs
  between bays and 1.95 to each end. `tools/afk/build.py` replaces `Workspace.Lobby`, so they are built again after it
  (`plan`, not `redo`, on a dump of the fresh map).
- **The stretch keeps what touched**: a short piece is moved by its middle and a long one stretched end to end, so a
  line meeting a short crossing line stopped 0.4 of its width short (the rectangles' corners): a stretched end that
  touched a moved piece is put back on it (`snap`), and a short piece against the mouth's frame or the end wall stays
  on it (round 3's border plate moved 0.2 off the sill and opened a slit). Rounds 3 and 4 also close the hall's floor
  lines' breaks (1 stud by the mouth and the end wall in the place as it came), hairline slits between floor Parts
  (the PLAY porch's two slabs, 0.034 apart under the building's label), and set the arrow strips.
- **The arrow strips are Beams** (`Floor.Arrows`, `PLAY.Building.floor.Arrows`: the far end is `Attachment1`), each
  lying 0.03 over its floor from one edge of it to the other, never on the steep ramps ("they should not be in the
  stairs"), but on the landing between them ("not actually a stair, it has some space": a flat strip and a tilted
  `BeamSlope` on the even slope after it), one strip a floor, never two end to end ("you can just make one large
  trail"). Along the lane (`Map.Floor.stairs`' middle mesh, z -17.6 to -8.4): the
  plaza's to the ramp's rise at -110.95, narrowing from 10 to 8 so its edges stay off the side kerbs; the landing's
  -119 to -123.75 and the slope's to -132; the flat's -137.5 to the porch's step at -157.5; one from the step along
  the lane's floor (`Map.Floor.Part`, -362.15 to -157.5) through a lane cut in the mouth's sill to under the fountain
  (the hall's own from the mouth switched off); the end wall's in under the fountain from the other side.
- **Floors are level with what is round them** (round 6, "no need ... more higher up than the floors around them"):
  the sill's pieces and the porch slab beside the lane stand at 9.1 like the floors either side (they stood 0.1 and
  0.07 proud), and that slab reaches the sill over the 0.8 strip that filled the space between them ("sizing it a
  little bit more to take that space"). The PLAY hall's overlay plates lie 0.1 over its base slab by design. Round 5 (`TOUCH`) also keeps a line meeting another end-on
  at a corner on it (the green rectangles' short sides ran 0.08 past their long sides).
- **An edit made in Studio is kept by the plan** (`kept_edits`, found where the place has it): the end wall's foot
  under the PLAY screens reaches down to 8.5 (a slot under it showed the planet). A build that finds a piece moved
  stops before changing anything: read the piece, keep the edit in the plan, build again.
- **`preview.json` carries a resized piece's size twice** (`s` and `Size`: `place.luau` sets `Size` after `s`): a
  preview that changed only `s` drew every stretched piece at its old size (an open corner, a "seam" that was not in
  the place).
- **After any `plan` or `redo`, `python3 tools/lobby/hall_gaps.py plan <dump of the place> <out>`, then `push <out>`** (2026-12-25, from a player's
  picture of space showing in the hall's corner). The stretch moves a short piece by its middle and keeps its width, so the ceiling's
  slats, which touched before it, stood up to 2.5 studs apart, open to space, and passed for a design. The tool puts both *edges* of each through the
  stretch. It also fills what the map came with: 0.61 between the side walls' ends and the end wall's face, and the 0.04 left between two
  blocks that meet on bevelled edges (`PLAY.Building.Closers`: a hidden strip behind each).
- **The planet** (`Assets/models/Lobby/Planet`): a 1,968-stud globe painted in pixels (6 studs a pixel under the
  station), a cloud shell (`AlphaMode` Transparency) and two inside-out Neon shells as its rim; its poles lie on the
  horizon, so the clouds turn about the part's own X.

## 16. The map's audit

The user found, round after round, what a render from a few cameras missed: slits onto the planet, a glow running past
its plate, a line stopping short of the line it meets, arrows floating on ramps ("check all these errors in the entire
map of the lobby and afk"). `tools/lobby/audit.luau` checks the whole place in its Studio (Edit, every part made
queryable for the run and put back):

```
python3 tools/lobby/audit.py lobby|afk      # counts, then the first 60 of each kind
```

- **SLIT**: a floor's edge with another floor within 2 studs across at its level and nothing under it for 400 studs
  (seen through to the planet), any width: it walks every floor Part's four edges every 0.25. **VOID**: such an edge
  with nothing across, under a roof. An edge with something standing on it (a wall's foot) is hidden and skipped.
- **OVERHANG**: a thin neon piece (meshes and turned parts too, by rays on its own shape) with points where nothing
  holds its underside within 0.05.
- **CUT / SHORT / OVERRUN**: plain neon line Parts of one colour: a break under 3 studs on one axis, an end short of a
  crossing line, an end past its far edge, the crossing line across its band or ending on its edge (an L corner).
- **BEAM**: an enabled arrow strip floating over its floor or sunk under it, sampled along and across.
- **LIP**: a floor block standing 0.02-0.25 over the floor beside it, which goes on at that lower level, its bottom
  below that floor's top (a plate lying on a lower floor is an overlay, meant). **FILLER**: a strip 1.5 or narrower
  along the whole edge of a floor at its level, which that floor could reach over. **JOIN**: two arrow strips end to
  end on one line.
- **What it reports that is meant** (2026-12-14): the plaza floor's back edge at z 68 beside the SHOP's body and the
  outer pillars (their bounding boxes, behind buildings); the floor's edge at x -167 under the PLAY porch; one sample at each of the end wall's corners (behind the wall's foot); the AFK map's rim; the plaza strips starting under the ring's rim and
  the SHOP's ending in its step; the hall's two strips under the fountain; the leaderboards' #1 plinth's glow 0.12
  inside its rings; a statue's torso in the AFK world. Anything else is a fault.
- **It reads floors: a slit up a wall's corner or in a ceiling is `tools/lobby/see_through.py`'s** (`<dump.json> <out>`, offline, ten seconds): ror draws
  which part is in front from 159 standing points, and a thin strip of nothing between two parts that nearly touch is listed with its
  picture. Run it with the audit. The plants, the hologram, the pillars and the big windows' corners are not faults.
- **It sees collision, not the picture**: a mesh's rays meet its collision geometry, and "occupied" reads bounding
  boxes, so a mesh wall's bevelled foot is judged by its box. Look at walls' feet in ror (a level ray at z -13 slips
  through the end wall's alcove mesh where its two halves meet; nothing shows there).

**Nobody leaves the plaza** (2026-12-30; a player's clip: up the bare wall beside the LEADERBOARDS, over its roof and the market's, and off
into space). `Workspace.Lobby.Map.Blockers` is a ring of invisible walls flush with the buildings' own faces, from the floor or from y 18 over
a doorway, with a lid at y 66 that ends against PLAY's arch. `tools/lobby/blockers.luau` makes them again: change its list, never the place.

```
python3 tools/studio_mcp.py run lobby tools/lobby/blockers.luau     # in Edit; then both checks, then save_place
python3 tools/lobby/escape.py lobby                                 # what a jump reaches from the spawns
python3 tools/lobby/escape.py lobby --climb                         # what climbing any height reaches
```

- **Run both after any change to the lobby's buildings**: "0 with nothing overhead, 0 ways off the edge" or it does not ship (before the
  walls: 4,171 by jumps, 25,808 and 331,321 by climbing). Jumps are not enough to judge by: players hop up a flat wall.
- **A blocker is one tall piece**, never two stacked: a seam is what a wall is hopped up by.
- **The AFK world has its own** (`AfkWorld.Blockers`, `walls()` in `tools/afk/layout.py`), with a lid at y 200: `python3 tools/afk/blockers.py`
  puts them alone into the place, and the same two checks take `afk`. Until 2026-12-30 they left the range's front open over its sign (206,460
  ways off the edge by climbing) and its two recesses led round behind the side walls.

## 17. The black market's cave

`Workspace.Lobby.BlackMarket`, made by `tools/lobby/black_market.py` (round 8 on 2026-12-14: rendered in ror, pushed,
audited and saved in the Lobby, walked by a probe; the AFK world's is owed, below):

```
python3 tools/lobby/preview.py dump <dump.json>                        # a playtest of the place, taken before a first push
python3 tools/lobby/black_market.py plan <dump.json> <out> [--afk]     # market.json, preview.json, the z-fight count
python3 tools/lobby/preview.py render <out>/preview.json <renders> --cameras '[...]'
python3 tools/lobby/black_market.py push <out> lobby|afk               # in Edit; then the audit and save_place
```

- **The user's rules, eight rounds in one day**: no teleport ("I don't like the tp"), no stairs ("just a cave ... an
  entrance and there is already the spider", after Survive a Million Monkeys' vault: a big round door with the room
  straight behind it), bigger ("too tiny ... take the entire corner and have a bigger entrance, one that the actual
  spider can get in"), and then, of a cave fitted into the gap the neighbours left: "a big cavern where the entrance
  doesn't get blocked by a wall inside ... the actual cave is bigger than the entrance ... spacious without
  something to bother the player between him and the spider". **A walk-in place is a big room seen whole through a
  big door, with a straight clear line from the door to what lives in it. When the gap is too small, what bounds it
  is moved (scenery first); the room is never shrunk to fit.**
- **What bounds it in the lobby**: LEADERBOARDS' body (x -33) and the range's porch (its corner at x -19.2, z -48)
  either side of the corridor, the range's hall (x 30 north of z -58), a pillar south-west (its corner at x -34.8,
  z -92.5). **Five scenery pillars stood in it and were taken out** (`Scenery.Pillars`, middles (15.5, -76.7),
  (11.6, -39.7), (8.4, -103), (-20.7, -106) and (-20.7, -116), with their caps, kept in `ServerStorage.Retired` as
  `BlackMarketCleared...`); the second one's place by the range's way in is filled with rock.
- **Round 6, the shape** (the user's: "too square, not like an actual cavern that wraps like sorta a dome ... too
  much space on one side ... the spider in the center looking directly at the entrance and the space from the left
  and right is the exact same", with a corridor from the entrance "of the same or more size" to reach the room): **a
  lair is a round dome, the door on its axis, the same either side of that line.**
- **Round 7, where the front stands and how big** (the user's, of a front turned 20 degrees to fit a dome: "it
  should be like it was before that occupied the diagonal space between the leaderboard wall and the shooting range
  wall, now it goes past it and looks like something out of place"; "the entrance, corridor and dome should be
  higher so the player camera has room"; "the actual entrance of the dome is tiny, the cocoons ... are not even seen
  ... the dome should be more larger to the back so you can move the spider more to the back and have a big space
  on the front"). **The front fills the gap between its two neighbours' walls and never turns out of it: the room
  is made to fit the door's line, by taking out what bounds it. A third-person camera needs the roof high
  everywhere a body walks, and what is sold is seen from the door.**
- **The front** (`DOOR_AT`, `WAY_IN` 45, `MOUTH_A` to `MOUTH_B`): across the corner from LEADERBOARDS' pier to the
  range's, an opening 15 wide and 18 high in a front 2 thick and 25 high, a stepped arch and a keystone proud of
  it, web in its corners and spilled over the floor. Everything of it, and the corridor, is drawn in the front's
  own frame.
- **The corridor** is 19.6 wide, 16 studs to the dome's wall, its vault stepping from 21.5 at the haunches to 26.5
  at the crown (`VAULT_STEPS`). **The dome** (`CENTER`, 44 in from the front, radius 28): a round wall in four courses to
  14, then twelve rings stepping in to a cap at 38 (`ring()`: blocks turned round the middle, each its own depth,
  left out where the corridor comes in). She stands on an eight-sided dais 10 behind its middle (`QUEEN_BACK`), her
  orb web behind her, six cocoons in a bowl before her (the shop's shot, PlanBlackMarket.md 12), each thread tied to the dome over it (`LairCore.TIES`);
  crystals, webs and stalagmites are laid the same either side. The lobby is lit indoors as outdoors (Ambient
  250), so its dark is its rock's own colours (`INNER`).
- **Round 8, what the user found by eye** ("a lot of z-fighting", "if the player zooms out he can see how the dome
  is made, it should be covered with the same things that are around the map", "take out or move the flags that
  are going inside it", webs "just like the ones of the game" that "connect with the parts", stalactites and
  crystals "one inside another ... not placed correctly on the dome circles", the range arming players inside):
  - **What is seen from outside is the map's own pillar** (`casing()`): eight studded sides in the scenery
    pillars' grey round the dome (eight so it clears LEADERBOARDS' banner post and the range's corner pier), a rib
    up each corner over where two sides meet, the green line of neon the pillar that stood here had, a lid inside
    the walls' tops, and the same grey over the corridor. The rings of dark rock are inside it and never seen.
  - **Each building's two flags are one mesh pair**, and the flag at the cave's end of LEADERBOARDS' and the
    range's hung inside the corridor: `tools/lobby/black_market_flags.py` cuts the meshes in two, uploads the
    halves and swaps them in (the originals and that end's two `Arrows` are kept in `ServerStorage.Retired`).
    The meshes are the map builder's, so `CreateEditableMeshAsync` refuses them: they are cut from the files in
    `research/LobbyAssets` (Draco). Roblox's glTF import turns a mesh half a turn about Y.
  - **Z-fights are counted for turned blocks too** (`zfights()`: every seen face in its own turn, against the
    place's own Parts, less what is covered, under the map, or in the closed space between rock and casing
    (`sealed`)). What it found: ring blocks overlap their neighbours at the ends, so every other one reaches lower
    and the rest higher (`ring()`), and each ring's depths are in steps a little off the next ring's; the corner
    fills had the piers' top.
  - **Everything is seated on the rock that is there, by a ray** (`cast`, `into_rock`), never by the dome's
    formula: a stalactite hangs from one ring block in that block's own turn, under the strip the ring below
    leaves bare; a crystal is seated down its own axis, leans away from its cluster's middle and is left out
    where rock stands in its way; every thread runs on into rock at both ends (`tie`, `pinned`) and the plan
    prints `loose threads`, which must be 0.
  - **Round 9, webs and crystals as models** (2026-12-15, the user's, of another game's corner webs: "they look
    so smooth and better than ours"; rendered in ror, **not uploaded, not pushed**). Silk is
    `tools/lobby/web_models.py`: a web designed flat on its own sheet as threads (a centre line and a width at
    each point), bulged and stood by three points. A thread is widest where it is tied and thins away, hangs,
    never a straight line; a cross thread bows to the web's heart and widens into the two it ties, never past
    their width; no two gaps are tied at the same heights; a drip hangs plumb in the world with a drop at its
    end; beads of light are a second mesh, Neon. Picked look: "cut" (three faces, a ridge), solid, the sheet's
    own pixels. Points a thread does not need are left out (`LEAN`, a quarter of a pixel): half the triangles
    with no change a camera could tell. `web()` stands an orb on guy lines pinned by rays, a sail in four
    corners, a drape a side and a cobweb in each top corner of the mouth, as three silk meshes and their beads
    (`plan` prints the triangles). Crystals are the meteor crystal's six prisms at their own size, the same
    uploaded meshes, in the seven shards' ramps (`tools/lobby/shard_crystals.py` swaps the violet map's tones).
    `plan` prints `silk inside a crystal`, which must be 0. **The cocoons are the same silk** (`web_models.cocoon`:
    a net bag hung by its mouth: every thread leaves the knot its line is tied to, sweeps onto the egg's shoulder
    along the egg's own slope and is gathered again at the tip into the stalk its bead hangs on; ties hang between
    them, a window over the weapon, drips. **Nothing crosses anything without running into it** (the user's, of a
    cap block with threads standing round it, a bead off its tip and laces laid over the threads: "they should
    connect smoothly just like the other webs"); a tie is widest at the edge of the thread it ties and thins away to that thread's middle, under its ridge).
    Three faults a second look found, each a rule: **points are left out by where the thread is in space, never
    on its sheet** (a straight line on a sheet wrapped round an egg is a curve: left to two points it ran inside
    the egg, short of every tie); **a face of a thread that turns is two triangles, each wound by its own way
    out** (as one face its second half faced in: a dark notch at every bend); **the tip is gathered to a point
    as the top is** (lying flat on the egg's pole the threads were seen edge on, as hairs). `cocoons` prints how
    far every thread's end is from what it is tied to (0.034 studs at most, inside a knot). With a
    faceted body and a cut drop for the bead; `web_models.py cocoons` and `lair` render them with real weapons (`cocoon_scene.luau`). The game still
    **Uploaded and in the Lobby place** (2026-12-15: `web_upload.py --go`, ids in `webs/lair/asset_ids.json` and
    `crystals/asset_ids.json`; `plan` again, then `push`, which makes each MeshPart from its mesh;
    `cocoon_models.luau` writes `Models.Cocoon`, `CocoonShell` and `CocoonBead`, pushed as `cocoon_net.py push`
    does; every mesh read back from Studio vertex for vertex, six cocoons built in a playtest with no blank
    mesh, the place saved). `Cocoon.luau` hangs them by the knot (`TOP`), its line plain silk ("the silk that is
    grabbing the cocoon has neon which reads as thicker" and took the eye off the cocoon). **Not seen in the
    game by anybody yet** (Studio's window was off screen). `cocoon_net.py` is the old net's and is left. Owed: the AFK world's cave and its three
    cocoon models (its Studio was not open).
  - **Her silk is the match's** (VFX.md 43): an orb web whose spokes run past its rings and part in three before
    their pins, rings sagging to the hub, beads on knots; fans with chords in the corners; and the match's own
    web picture (`Assets/effects/spider/web.png`) lying on the floor as one Decal on an unseen part.
  - **The range's box** was as wide as its hall all the way to the plaza and took in the dome's north rim:
    `RangeCore.IsInside` is only the corridor's width up to the hall (`CORRIDOR_END`, `CORRIDOR_HALF`).
- **The audit** reports the cave's floor plates' edges under its wall and between the wall and the casing (SLITs
  and VOIDs at y 1.00, and the wall's courses at z -115), the two steps of her dais (LIPs at 1.44) and the plaza
  floor's edge at z -94 where a pillar stood: none where a body stands or a camera looks.
- **A Part cannot have a hole**: the wall's block is taken to `ServerStorage.Retired.BlackMarketBlock` and the pieces
  round the cave are built in its place (`Block`). The plaza's floor stays whole (a push puts back the slabs round
  2's stairs cut); the cave's floor is a plate on it.
- **What stood in the way is taken out by the push** (`PLACES[...]["clear"]`, kept in `ServerStorage.Retired` as
  `BlackMarketCleared...`): the plant bed and the lamps on the block's top and the five pillars in the lobby. The lobby's green lamp was moved by an earlier push.
- **The AFK world has no cavern yet** (`LairCore.IS_BUILT` is false there, so nothing of the market is drawn): its
  walls bound another shape (a 56 by 52 block with a pillar in its corner, pads east of it), so it needs a layout of
  its own (`PLACES["afk"]` still holds the small cave's numbers), and its place still holds round 2's stairs.
- **Nothing in it moves, and nothing in it is found by code**: the Queen, the cocoons and the mist in the door are
  the client's, at `LairCore`'s numbers. **Change the mouth, the room, `QUEEN`, `DOOR_IN` and the cocoons' places in
  the generator and in `src/Lobby/Shared/Core/LairCore.luau` together** (the generator asserts every cocoon hangs
  clear of the rock).
- **The audit** leaves the market's Neon out of OVERHANG (threads and prisms hang in the air).

## 18. A new arena map, start to finish

Written after Fossil Dig (2026-12-17), which took five rounds with the user; every round was something a check could have
said first. The checks exist now. **Do the steps in order, and show the user nothing `check.py` has not passed.**

### What the user wants of a map

- **The wave is what is looked at, not the map.** Asked for "the most satisfying and juicier it can be", the first try added a
  stream, dunes, a camp, giant skeletons, a wreck: "too overwhelming". Better means the small details, the edges, the colours
  and the routes; add no prop unasked. Survive a Million Monkeys' cove is how calm: one plain floor, a ragged edge, two
  or three landmarks, wide stairs, an empty sea. Never a copy of it.
- **Every solid thing has studs**, the far ones too. Few colours: the floor, two rocks, one dark band at one height.
- **Pieces meet**: no seam, step, gap, overhang or flicker. They look at every joint from a stud away, in Studio.
- **Cheap on a phone**: about 2,800 parts drawn, 1,000 casting a shadow, one or two see-through ones.
- **Keep a backup** of what is replaced (`ServerStorage.Maps.<Map>Backup`, and the files in `Assets/models/Maps/<Map>/backup/`).

### The steps

1. **Read it.** A sent place file goes to `Assets/models/Maps/<Map>/backup/`; one already in Studio comes out with
   `pull.py`. `render.py` draws it. Add its line to `MAPS` in `build.luau`: the folder, the origin (EVEN numbers), the spawn.
2. **`check.py <sent> <Map> <out> --plain` before changing anything**, and look at `routes.png`: alleys, ramps and dead floors are the
   first work, not the look. (It fails; that is the list.)
3. **Dress it in code**, `dress/<Map>.luau` on `kit.luau`, never by hand in Studio: the builder's next version, and every
   fix, is then one command. Copy `dress/FossilDig.luau`'s order: what goes, colours, decks and stairs, the ground, bands, sea.
4. **Colours from `colours.py`**, wanted colour in, source out, 5 seconds. The place's grading turns a plain sand neon yellow;
   never pick one by eye or touch the Lighting.
5. **`check.py` until it passes** (2 minutes; `--fast` leaves the horde out), then LOOK at the views, close on every joint.
6. **`import.py`, `save_place`, a playtest**: `live.py walk` up, down and ACROSS every deck in the run's first seconds, then
   `live.py jump 120`. Then show it, saying what was not tried (frame rate on a phone, bosses, events).

| Tool (`tools/maps/`) | What it is |
|---|---|
| `check.py` | the build and every offline check below, one verdict |
| `build.luau`, `kit.luau`, `dress/` | the map made: walls, caps, spawn; colours, parts, stairs; each map's own |
| `zfight.luau` | pairs of faces on one plane, any turn, any colour, and one of each drawn in |
| `stands.luau`, `reach.luau` | every stud a player can stand on: hit by a blow? walked to? walled across? |
| `routes.luau`, `routes.py` | how much longer a walk is than the straight line; the picture |
| `loners.luau` | every walking type **alone** on the map, from spots all over it to a player all over it: any that stands still for 6 s where it neither reaches the player nor sees them. Counts the types that keep their distance (the Bent Miner), which `crowd.luau` leaves out: until 2026-12-26 nothing tested them, and 1 in 15 bodies in the Spider Cave stood behind a wall for good (since 2026-12-27 none of 14,640 on either map). `SHARD` splits a long run, `CROWD=1` lets them meet, `MOVES` has the player walk off to see who follows; `ONLY`, `FROM`, `AT` and `SEED` for one of them |
| `crowd.luau` | the real enemiesUpdate against a player on each awkward spot; bodies held at one place (a snag for all of them, or for one type) or gone through the floor. Leaves out creatures whose every attack is `Own` (the Rock Worm, the Burst Tick: their kinds are not loaded). `ONLY="<Name>"` sends one type alone: do it with any new body over 4 studs wide, which can wedge in a way two cells wide (the Nest Walker and the Long Neck at 5, 2026-12-24; 4.4 passes on Fossil Dig) |
| `live.py` | on foot and jumping, in the playtest that is running |
| `import.py`, `pull.py`, `render.py`, `colours.py` | into Studio, out of it, drawn offline, the colour to use |

### What went wrong, and what it is now

| Fault | Rule |
|---|---|
| An alley behind the mountains: ten times as far to walk to whoever stood there | shut its ways in with rock, down to the seabed (one that stopped at the floor hung in the air) |
| Ramps of crooked slabs at 35 degrees | `kit.Stairs`: straight, 30 wide, treads one cell deep on ODD studs, solid to the ground |
| A stair met a deck turned 2.5 degrees in a wedge of nothing | the deck's front is a square block of ours, the builder's ends buried in it, the stair flush on that |
| A pit climbed out of on some sides only | steps all the way round, each under `MAX_STEP` |
| A square no enemy entered under a hanging load | over `MAX_LAYERS` (4) solid tops in a column and the floor is none: what hangs out of reach does not collide |
| Seams, 0.06 steps and holes in the floor | the ground is ONE field of 4-stud cells, boxes in multiples of 4 so studs line up; another colour or height is other cells of it, never a piece laid on it |
| A strip of grass past the edge, flickering | the same |
| An invisible wall across open floor at x = 0 or z = 0 | `math.ceil(-0.5)` is -0 and its string is "-0", another key: `build.luau` adds 0. A `Barrier` where nothing stands is the build's fault: print that cell |
| Rock climbed two studs at a time to a ledge | his rock over 0.7 from its own floor is named `terrain`: walled from its top up, never walked |
| A block half under a deck: its wall shut the deck, without one it was a ledge | cut to what is out over the lower floor (`SpiderCave`'s `trim`) |
| A gap one body wide between two rocks, or a rock and a stair's wall | filled with rock: the horde takes it for a short cut |
| Z-fighting | `zfight.luau` on every build; one colour fights too, its studs do |
| Post tops, twigs, ledges out of every blow's reach | the 2-stud grid cannot see them: `stands.luau` asks every stud |
| Borders made of square cells stuck out of turned rocks | a border is the rock's OWN shape and turn, from its top up, in `Blockers` (in `Caps` the bake counts the rock's top as floor) |
| A cap over the hollow under the stairs shut both decks | nothing goes up from under a floor; `Cut` fails the check and the import |
| A trim 0.7 thick buried in a deck put a thin wall across it; a 1-stud slit was walled to the sky | `Crossed` fails the check and the import; a slit is filled to its brim |
| A face on an EVEN stud: a body pressed to it has no floor under its cell, and the horde walks to where it last had one | faces of walls on odd studs, both sides |
| Boulders by cliffs left a neck one body wide, or half a step, and the horde jammed | a boulder stands in the open or goes; a floor under 6 studs wide is shut |
| Bodies caught on cactuses, trees, small bones | plants, small bones and pebbles collide with nothing and stop no shot; a tree's trunk and a crane's mast are a box in `Posts`, stopping players and the boulder alone |
| The Boulder Run had nothing in the open to be lured into | the same posts: it strikes them as round, so a player hides behind a tree |
| The sea: four clear sheets, or four tiles meeting in a dark line | one clear sheet (a BlockMesh of scale 2 on a 2048 part) over an opaque seabed, paler by the beach |
| Running water by script | a Beam's `TextureSpeed`; it runs along its attachments' X and is wide along their Y |

### How the checking itself went wrong

- **A body teleported onto a deck proves nothing about the stairs.** Walk it.
- **A test that passes everything has to fail something first**: each new check was run on the map that had the fault.
- **"Not hit" in a playtest may be the run**: a rest, god mode, the last run's dead. Stand the body on open floor as a control.
- **A copy of the map left in Workspace takes the players** (its SpawnLocation is one more): the user puts one there to look
  at. It is theirs: say so, never delete it from the place, and take it out only inside your own playtest.
- **The instance ids the user quotes (UniqueId) cannot be read** from the MCP: work from the picture and the place described.
- **Studio draws no 3D while its window is hidden**; `render.py` matched a screenshot of theirs closely. Trust it, and say so.
- **Blocks sealed inside the rock come out after every import** (the user, 2026-12-25): `python3 tools/maps/sealed.py <Map> --remove`, then save. It takes only what no air from the spawn reaches (33 in the Spider Cave,
  188 in the Fossil Dig: about 2,650 triangles in all, so tidiness more than speed), never `Earth` nor anything by a hole. `routes.luau` read the same before and after. The maps before it: `Assets/maps/before_sealed_2026-12-25`.

## 19. The station (the tutorial's set)

Where the tutorial's intro has the commander hear Bravo go dark and leave (PlanTutorial.md section 2, shots 3 to 5). The
user's, 2026-12-17: "better if its one thing instead of two (should have coherence)". **One room on one axis**: the big
screen and the desk on a raised deck, three steps down, Bravo's four empty hatches either side of a lane, the last pod at its
end before a window. Only cameras see it: nothing collides, no bake. Its model is stored in the Game place
(`ReplicatedStorage.Models.Station`, with the lobby's `SkyPieces`), played by `StationController` (Architecture.md, "The
tutorial's station"; the console's `station play|look`).

```
lune run tools/tutorial/station.luau Assets/models/Station/Station.rbxm   # "z-fights: 0, loose: 0" or it does not ship
Assets/cinematics/intro/bridge.sh                                          # stills, each state -> Assets/models/Station/preview
python3 tools/tutorial/put_station.py [look|clear]                         # into the Game place; look: a copy over the Lobby
SHEET=16 SIZE=960x540 Assets/cinematics/intro/film.sh 3                    # shot 3 (or 4, 5) in it, with sound
```

- **The lobby's way of building, not only its palette** (the user's, round 2: "study the lobby thoroughly, it has some things like
  the flags, the depth on some lights"). Round 1 had its stud, greys and neon on flat walls, and did not look like it. Measured
  off the PLAY hall's end wall (a grid of rays at its meshes; they are Draco: `uv run --with DracoPy --with numpy`):
  - **A light sits in a pocket**: cut 0.29 deep through a panel, its edges bevelled, half a stud wider than the light all round, the
    light's face 0.08 under the panel's. Never a bar on a wall. A tall blue one in pale grey (`#787a8a`), a short green one beside
    it in the dark (`#4b4c56`); the wall itself is `#5b5d69`.
  - **Flags**: studded cloth `#004890`, its foot on a slant, a thin line of neon set in from the edge, hung from a round grey pole,
    clear of the wall.
  - **The wall's foot and its cornice**: a heavy course with a bevelled top; a 45 degree slope under the ceiling with cream light
    in its face. Screens and windows have thick frames with their light inside them.
  - **Its light**: Ambient all but full, Bloom 1 at size 24 over 2, no contrast or saturation. The Game place's Bloom is 0.1 at
    size 6: neon there has hard edges, so a room like this is judged in the Lobby place, and a scene sets the lobby's values.
- **Lines meet** (both of the user's own edits): a line of light runs to the step, wall or line it heads for, at that line's height.
- **Symmetry** (the user's, round 3: "each pillar should have the same space between each one, I like symmetry"): five pairs
  of pillars every 18 studs (`PILLARS`), four bays between them, and whatever stands in a bay stands in its middle
  (`BAYS`: the side windows, each pair of hatches with its signs and lamps, the last pod between its flags). Two lights side by
  side read as one too many: one blue light up each pillar, nothing else on that wall.
- **The windows are composed** (`StationController/Space`): a world in each, cut by its frame, hung where the scene's cameras
  look through it, rocks near enough to cross in front.
- **Every light is somebody's**: a trooper's hatch, its conduit, their name, their lamp and their stretch of wall are one
  thing (`Racks.Rack<n>`), and go dark with their line. The line that comes back runs in amber over the desk, the steps and the
  lane (`Lane.Step<n>`, `Run<n>`) to the pod. A new piece of light belongs to one of these, or to the room's `Lines`.
- **Who has which hatch is set by the lens** (`Bridge.SQUAD`'s `Rack`): the first two lost are on the side the camera comes up
  by, Reyes's is the one behind the commander.
- **Studs run on across every cut**: `piece` counts each face's studs from the room's axes (or a turned panel's own, `Base`). A
  course or a slant still ends on a stud's edge, or it cuts a row in half.
- **Its sky is drawn at `ClockTime` 12 with `Brightness` 0**: at night the sky's own picture is darkened to black.
- **What the screen throws is paler than the screen** (a cyan light turned every grey cyan), and a key is lit, not Neon.
- The numbers the code shares with the generator (`Bridge.LAST`, `FIST`, `FLOOR`) change in both.
- For the game: 717 parts (174 of them bevels), 424 stud Textures, 20 lights (one casts shadows), not measured on a phone.

## 20. The results' recovery bay

Where the results are shown in the lobby (in place of the elevator, removed 2026-12-20): the squad's pods come back up
through hatches in the station's floor, the MVP's last, and each steps out and walks to their square under the match
stats (`LobbyEnteringController/Stage` and `Arrival`; UIMatt.md, Lobby Entering). The user's, 2026-12-20: four hatches
and no more (no empty fifth for symmetry: the room is centred on the four instead), diagonal back corners with a flag
each (the station's far corners; square ones read as "strange"), nothing of a pod seen before its hatch opens, every body
ending turned where the MVP looks (the lens), only the game's own clips (the pod's Seat and GetOut, the players' walk, the
stage's idle and cheer) and the movement each wears.

```
lune run Assets/models/Lobby/RecoveryBay/bay.luau Assets/models/Lobby/RecoveryBay/RecoveryBay.rbxm   # the game's (Rojo)
Assets/models/Lobby/RecoveryBay/film.sh [WxH]     # the offline film it was designed on (the intro's kit), preview/
```

- **Built in the station's pieces** (section 19's helpers, copied into `bay.luau`): pocketed lights, bevelled window
  frames, a foot and a cornice with cream light, flags clear of the wall, pilasters with a blue light each. A cornice
  runs on into a diagonal corner wall by as far as it stands out, so it meets it instead of crossing the other.
- **Placed high over the station's middle** (`Stage`'s `PLACE`, y 620, above the lobby's ring of drifting rocks) and
  turned 35 degrees, so the lobby's own giant and moon (SkyController, hung from the eye) stand behind its walls; its
  windows hold its own: the planet copied small, low in the back left, and the giant small and far through the right
  window, each inside 470 studs of the eye on every graphics level (the lowest draws 500).
- **The numbers the code shares with the generator** (the hatches' places, their row, the chutes' depth, the squares)
  are in both, `bay.luau` and `Stage.luau`: change them together.
- 415 parts, 424 stud Textures, 14 SpotLights (no shadows) and 6 PointLights, in the world only while the results are up.

## 21. The Spider Cave

`tools/maps/dress/SpiderCave.luau` makes it out of Matt's map (section 18's steps); as he sent it, it is
`ServerStorage.Maps.SpiderCaveBackup` (`import.py <sent> SpiderCave --backup`). To play it in Studio set the StringValue
`ServerStorage.StudioMap` to `SpiderCave` (what is played without one too: `MapsCore.DEFAULT`; `FossilDig` for the tutorial; read only in Studio, `MatchService`).
**Break the Crystals and Guard the Drill are played here** since 2026-12-23 (PlanMissions.md, "The roots").

- **A map with a roof keeps the rock overhead in `Ceiling`**, beside `Island`: whatever hangs over 14 studs above the
  floor under it. Baked, its top was a floor over the whole map: `check.py` PASSED the plain cave with the player stood
  on the roof (591 cells of play area: read that number). It stays solid to shots and cameras. A pod's search for open
  sky takes it for sky (`PodService/Spots`): what falls there drills through.
- **It has a light of its own** (`src/Game/Server/Utils/mapLight.luau`, laid by `arenaMap` from the server; the tools draw with the same file,
  `MAP=SpiderCave render.py`). Nothing in `Ceiling` casts a shadow, so a faint cold sun falls through the roof: tops
  are told from sides, a body has a shadow, and the lowest graphics (no shadows) looks the same. The place's Saturation
  0.85 turned the whole cave pink under one orange lantern: 0.25 here. **Dark since 2026-12-24** (the user: "more dark like the cinematics, not that much"; the darkest of three, `preview/dark/`): the first two tries did not look darker,
  because the LANTERNS light the floor (1.3 to 0.78 with it) and any `Haze` or a lit Atmosphere colour is a pale fog over the dark. The scenes write every value of their own, so none of it reaches them, but their lantern share is of the
  map's brightness: change that and it changes in the dress, in Studio's map, in `queen_story/game/{export.py,stage.luau}`, and her six are exported again. The hung shell's tint (`hungShell`, `TONE`) is judged against it too. His 40 lights are 31: a warm one in each lantern (the cold ones are the
  crystals' own, drawn by the clients).
- **Two ways up to every deck, at opposite ends**, so a squad runs in rings: his four stairs made again and four of ours.
  A stair's wall never stands at another's head, and the ground is level at its foot.
- **Floors**: 2.4, plates 3.2, shelves 4.2; the landing 7.6, the east deck 10, the west one 14.4, the top 20.4. The
  ceiling is 45 to 66 over them.
- **Taken out**: the fences and the crate on the main floor, and where a stair, the stall or a jam needed it 8 of his 31
  boulders, 4 of 23 stalagmites, 4 of 22 lanterns, 4 of 35 crystals; the gate outside the walls; his moss sheets (cells now).
- **Checked here and not by `check.py`** (throwaway scripts of that day): rays from eyes over the floor in every direction
  (no sky seen; `Shell` stands dark behind every crack) and pieces touching nothing.
- **The crystals are ours and break** (VFX.md 120): `tools/maps/crystals.luau` lays each in the map's `Crystals` folder, `Floor<n>` or `Hung<n>`, an
  unseen `Anchor` whose Y is the way it grows and, for whoever opens the map in Studio, its look (`arenaMap` takes it off; every
  client draws its own). The dress puts one on the rock face nearest each of his 31 that holds all of its base, and eight more over
  the open floor (`HUNG_OVER`). Broken, a floor one opens its floor; all grow back at each rest. `crystals break|grow` in the console.
- **Her webs** (2026-12-24, asked for by the user "in the web style of the web of fortune place"; in the dress since the same day): `tools/maps/webs.py <built map>` makes them with the Web of Fortune's own kit (section 17, round 9) into
  `Assets/models/Maps/SpiderCave/webs/`: her GREAT WEB (48 studs across, upright behind the squad's landing: the map's one landmark, and where she sits in her scenes), three small ones between pillars, a drape, ten cobwebs in the steps of the roof. Nothing collides.
  Each rope goes where a ray finds rock. It prints its faults, which must be 0: ends in the air, threads through rock or crystal, silk where a drill comes through, silk lower than 11 over a floor.
  What did not work: long drapes across the play area (nearly straight, laddered: bridges), sails whose feet stand on the floor, a hub in the sheet's middle when one side has no tie (it is the middle of its outline). Silk is near white only with a faint light of its own (emissive 0.3, cold): in the cave's shade it went a dull violet.
  `webs_place.luau` lays them in a built map to be drawn from the files (`far` as its last word: the far look). The dress lays them from their uploads: `dress/SpiderCave.silk.json`, which `webs.py` writes (where each stands; an upload's id is kept only while its mesh is the same) and
  `silk.luau` reads into the map's `Silk` folder. **After a build that moves any rock**: `den.luau`'s cut is in the dress already, so `webs.py <built map>`, `webs_upload.py --go`, `tools/models/make_packs.py` for a new picture (its pack into `packs`), build again.
- **Each web is there twice** (2026-12-25, the user: "optimized, they are like 32k triangles"; `tools/maps/webs_mesh.py`): SOLID, and `<name>Far`, the same threads painted on a bulged sheet of a few dozen triangles, its long ropes still solid.
  `Client/Utils/mapSilk` has one of the two in the world: solid within 25 studs (times `Scale()`) on High graphics alone and for as long as a story scene plays, else the picture (solid until the pictures have loaded). 31,708 triangles before; 8,162 with all of them solid, 1,394 with none. From the landing Studio counts 41,770 -> 19,207 in view.
  Why it was so many: the lobby's kit is made to be stood beside (a closed three-faced rod, a bend kept for a twentieth of a stud), and it was used as it is on webs seen from 20 studs and more; the roof's ten cobwebs, a third of it, were one mesh as wide as the map, never culled.
  A thread is now two faces on a `DoubleSided` part (the third is never needed for its outline), bends kept past 0.1 stud, ends inside what it ties. The cobwebs are pictures alone, two designs hung ten times. **A picture's V runs down it in the glb and up it in the `.mesh` ror reads** (`in_file`);
  **a sheet in a corner of the roof is a mirrored frame**, so its belly is built the other way (the first ones bellied into the rock: seen in Studio, not in the counts). `Throne.npz` keeps the closed threads, so the films do not change. Its overdraw on a phone is not measured. Before and after: `preview/webs_light/`.
- **The webs stand still in the game and move only in the cinematics** (the user, 2026-12-25, after a film of them swinging when shot through or shaken: "we should leave them still"; the cost, and most are pictures by the time they are hit).
  The scenes have a web of their own on bones. The shelved draft and its film: `webs/alive/`, `preview/webs_alive/`.
  What drills or smashes down through the roof keeps out from over a web (`roofSites`, by each mesh's box): 116 spots left for the giant drill in ten areas, 1,853 for the Gem Drill (`tools/ree/roofsites.sh`).
- **Her den** (2026-12-24, round 4 of her films; in the dress since the same day, cut once the crystals are hung): a shaft 20 studs square cut up into the roof right over the top of her great web, black at its end. The user asked whether she "would need to be always there in the map": between scenes she is in it, so nothing of her stands in the map.
  `lune run tools/maps/den.luau <built map> <out>` cuts it (each rock over the square laid again as strips round it, its corners stepped, its walls going dark to black Neon) BEFORE `webs.py`, which then hangs its silk (`Den`, a funnel tied to the roof; `DenRopes`, five ropes to the web's top, on their own so that a scene may move or cut them).
  The great web's ties are written down in `webs.py` (`THRONE_PINS`): a new hole near a web moves what the rays find, and with it every thread her blades stand on. Films: `DEN` in `Assets/cinematics/queen_story/kit.py`. Preview: `preview/den.png`.
- **The stall**: `SpiderCave.stall.json`, Fossil Dig's own layout turned, on the main floor (`tools/maps/stall.luau`
  lays any map's, its chest's hole and Lid).
- **What falls out of a sky elsewhere drills**: the pods, the upgrade pod and GOOBER come in through the roof and leave down through the floor (VFX.md
  121). `Client/Utils/bore` is what says a map has a roof (its `Ceiling`) and how high it is over a point. An event that needs the sky says so
  (`TEvent.NeedsSky`: the Crusher and the Crystal Siege) and never comes here.
- **No wall in the air over a low rock** (the user, 2026-12-23: "it feels wrong that my character cannot go over"). `HasLedges` on the map's line in `build.luau`: each rock up to 5.6 studs over its floor is
  (1) the crowd's floor too, when it is a step up (2.5) and has over 40 bare studs; else (2) a `Ledge`: stood on by players, gone round by the crowd, a blow from beside it reaching across; else (3) walled. The rule is as ever: nowhere out of every blow's reach.
  **The horde snags on small steps** (24 bodies at one stalagmite when it might climb them), so small rocks are never its floor. **A floor it cannot get to, left under a player's feet, loses it**: every such cell is a Ledge, and `ArenaCore.NodeBeside` gives a player over none the
  floor beside them. A shelf that had to be walled is let down to a step (2.4) or raised past a jump, in the dress (`SHELVES`), with what stands on it: `WALLED LOW` in the build's print lists those left. Both maps have it. **A stair's side walls and capped posts stay as they are, walled over**: cut down to curbs for all to walk on, they were sent back ("a bad quality change").
  **A rock by a wall is part of the wall** (the user: "being on top of something close to a wall makes less enemies can target you"): one hit is not enough, it is asked from how many of 16 sides, 9 studs round, the crowd comes (`stands.luau`'s `Sides`: 16 in the open, about 8 by a wall). Under 11 over most of its top it is walled whole, a strip under 8 alone. Measured with 30 and 120 bodies: struck from 1 to 3 ways a player takes a quarter to 40% less than in the open. `exposed.luau` tells it of a whole map. A wide shelf is floor for all, and no better than any floor by a wall.
- **The checks take the map's own horde** (`floors.IsOn`: `TEnemy.Maps`), so a new type or a new `Range` is a reason to run `check.py` again: the arm and the head a map is built for are its shortest.
- **What a rock carries moves with it, and is asked for after** (`floating.luau`, in `check.py`): a shelf let down left its moss in the air, and ten crystals stood with their rock half over an edge (held at four points a third of the way out: ask the whole rim).
- **The Lids over the drills' holes are floor, in a folder of their own (`Bores`)**: `floors.Grounds` says what a map is walked on, for the build and for every check. For an evening
  they asked `Island` alone: each place a pod lands was a pit to all of them, walled off to the roof, the squad stood shut in a box with no floor under it the crowd could find (no enemy came),
  and `check.py` passed, as what is walled off is no part of the play area. `PLACE SHUT` fails that now. **A new folder of solid parts goes in `Grounds`.** Look at `routes.png`: a square hole is a pit.
- **What has no drill smashes straight down through the roof** and leaves a hole wherever it came (`Client/Utils/roofBreak`, `boreHoles.Make`; VFX.md 127): the Cursed Totem, the Hot
  Potato. Nothing of it is in the map: each client cuts its own rock (`rockCut`), so **every roof slab and ground cell must stand square to the world**.
- A chest's stream of light goes up through the rock (seen from anywhere under it), and the Queen's thread comes out of it with no hole.
- **Its rock is a kit for a scene's own set** (the T-Rex's den in mission 4's opening, 2026-12-24, `Assets/cinematics/trex_story/den.py`): three blues of square slabs (4c6f82 most, 567e94, 618ea6), a pillar stepped from a wide foot with needles beside it, roof let down in three steps, boulder piles of
  7 lavender bricks, the azure crystals on ledges and roof. What made it read as this cave and not a box: **depth behind a dark near edge** (a lit hall with pillars past the pocket), light in pools, and no single flat wall. Made for one lens, it is checked by rays from it (none may find nothing) and keeps only the faces it sees (a quarter of them).
