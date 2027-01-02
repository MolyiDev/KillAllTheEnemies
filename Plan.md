# Plan

Status: what is still to build or decide, what the code still carries from the anime game it started from, and what is
left to take from the old places. Architecture is CLAUDE.md and Architecture.md; the other `Plan*.md` files are the features still mostly
ahead. Started 2026-11-20, brought up to date 2026-12-10.

## The target

*Survive a Million Monkeys* with more enemy types (`../Ballarc/PlanTutorial.md` section 2 studies its first session
second by second; its bounty clips are in `samm/`). Built: counted waves with the designer's HUD (WAVE, NEXT WAVE IN),
run Gold and a hand of upgrade cards each wave (brought by a pod every 3), classes and the weapon ladder bought with Gems, the drop pods bringing
the squad in, results, daily rewards, the free rewards gift (like, favorite, notifications, group). Still to do from it:

- **The tutorial**: a guide portrait with two lines at the bottom centre, one lit button, no menu before the fun
  (`TProfile.Tutorial` is saved, nothing reads it yet; memory: onboarding is action first). Proposed in
  PlanTutorial.md ("The Commander Goes Down": the player as the commander who hears squad Bravo go dark and drops alone; the Decoy out of the pod, the survivor and the minigun hold, the first of four rescues, the T-Rex stopped by the Orbital Cannon and the escape by pod, on the first map, the fossil dig, whose goal is bringing Bravo home).
- **Missions on a planet map** (PlanMissions.md, 2026-12-16): a run's goal and ending, extracting only once it is done;
  the screen is filmed as a mock-up (`Assets/ui/missionmap/`), nothing is built.
- **A wave goal with a count** ("SURVIVE WAVES 0/5") and a final timed wave.
- **A party's bots** (ADD BOT, 2026-12-31): built, Architecture.md; the party screen played with a controller and at a phone's and an iPad's shape. Left: a bot dapped and played on a controller in a match, a run on the real phone, a benchmark case, the recruits' face stills uploaded.
- **The upgrade pod** in place of the hand that pauses the match: PlanEvents.md section 3.

## Carried from the anime game, to replace

- **Anime effects**: the coin sprites (`CoinsController`'s `Sprites`) and the white-hot damage numbers
  (`DamageNumbersController`) are still to redo in the house look (VFX.md section 30).
- **Zombie enemies** (`Data/Enemies/*` names, the `ZombieNormal` model, `ZombieR6` clips, `tools/rig`'s painting):
  new monsters with a stud look; the R6 skinned contract (Models.md 7-8) and the clip set stay. The normal zombie's
  new look is R6 made a zombie (the full-size bevelled parts, the round head with a sculpted brow and jaws, clothes
  a step proud, a real hole in the chest with its ribs and crystals, a bone arm, no claws or toes; about 900 triangles of the
  1,000 allowed), generated and in Blockbench for review, round 5: five whole designs in the one style (831 to 971
  triangles each), which the user means to use as variants of the one zombie, so the game will need to give a
  spawned Basic one of five models (`preview/designs.png`, `parts.png`; Models.md 92, 2026-12-13): not uploaded,
  not in the game. The user's decisions (2026-12-13): a variant is a look of its type, never a type of its own; the
  Index keeps one entry per type and its picture changes look with two arrows at its sides and a dot a look under it.
  A special type differs from the Basic in two of size and shape, colour and motion (the Heavy fat, the AoE
  muscled, the Exploder red). The mummies (Models.md 93) are their own type, the T-Rex's.
- **The mummies replaced the zombies in the game** (2026-12-14, Models.md 101): every model and clip uploaded, built
  into the Game, Lobby and AFK places, the range's dummies the Mummy's looks and the Stone Colossus. Since the same
  day no zombie rig is left in any place (and no MonsterR6 clip set): the shop's bundle shows and the theatre cast
  the Mummy's looks, the Tomb Cat, the Croc Brute and the Exploding Statue. **The Pterodactyl and the Long Neck took the
  Falcon Diver's and the Fossil Guard's places** (2026-12-24). Left: the Heavy form (each look at 1.5x; the Heavy record is off and names
  the Mummy until then), the mummies' own voices (they groan with the zombies' and the troll's for now; the statues
  are bloodless), the generated icons that draw zombie heads (the Index's MONSTERS tab, Exterminator, Demolition, Road Block), the Index's arrows
  and dots for the Mummy's looks, and a Curse on the player for the Priest's blow (PlanEnemies.md 4: there is no
  player debuff yet, so its lob is a Slam at a distance).

## More enemy types, same cap

**The families, their types and looks are planned in `PlanEnemies.md`** (2026-12-13): a family a boss (mummies for
the T-Rex, the Infested for the Spider Queen, scarecrows for the Gardener), each with the four base types in its
own look and uniques of its own, any type able to come heavy (its own design built 1.5x, more health and damage), a basic's
designs as looks of the one type, the Index's arrows and dots.

"More enemies" is variety, never count: the cap stays at 255 alive (one hit-flash Highlight a body). Waves escalate by
health, damage and the mix of types. A type is data (`Data/Enemies`, `TData.TEnemy`); a new behaviour is a new attack
kind in `enemiesUpdate` / `EnemyAttacksService`. `Enemies.MaxAlive` in `MainConfig.json` lowers the cap live.

**Bodies climb out of the ground** (the user's, 2026-12-07; done 2026-12-14): every mummy type, the treasure mummies
and the dinosaurs climb out on their own `Spawn` clip over their `TEnemy.RiseSeconds` (the server holds their
walk and attacks that long), with a burst of sand (`mummyFx.Rise`). The drop and fade-in are gone from
`EnemiesController` (`arrivalEndsAt`, `Tune.ARRIVAL_*`, every arrival's Transparency write): a body with no Spawn
clip (a spiderling out of its sac, a sac the Spider Queen spits) comes with what brings it. Every enemy's body is
staged in the scene from the match's start and every clip fetched (`warmAssets`' Game place), and each look's
template is built one a frame ahead, so the first of a type never comes in untextured or stands up straight while its
Spawn clip loads. Still open: a spot under a deck, where a body rising is seen from below.

## Before it plays end to end

- `ReplicatedStorage.Models.Enemies.<ModelName>` rigs and `Animations.Enemies.<Set>` clips for every enemy (Models.md
  8, Animations.md 7): a missing one is a warning, never an error.
- Players are R6 on Roblox's default Animate. The code's own directional walks (`MovementController`,
  `ReplicatedStorage.Animations`) are R15 clips and never apply; own R6 clips later need an empty Animate back in the
  project files.
- `TEST` place ids in `EPlaceIds` (all 0) once a test copy exists.

## Ballarc systems to port when the game needs them

Ported already: Settings, Music, TeleportCover, the loading screen. Still in `../Ballarc/src/Global` only (port the
logic, restyle the view): `AnalyticsEventsService` (funnels, economy events; `../Ballarc/Analytics.md`),
`BadgesService`, `LoginStreakService`, and on the client `InputTypeController`, `GamepadFocusController`,
`HapticsController`, `CameraZoomController` (GamepadController and CameraController cover part of the last three).

## The old places

Game 104435679031452 and the old lobby (`LobbyOld.rbxl`) hold an earlier version of this game, dumped to
`research/OldGame` / `research/OldLobby` and reviewed in `research/Review-Combat.md`, `Review-Horde.md`,
`Review-Lobby.md` (inventory, what is good, what is unsafe, a port plan). Still worth taking:

- **Combat** (Review-Combat 4.6): lag rewind (a fixed pad today, `GunsCore.Tune.LAG_PAD`); its fire flow is the model
  (the client sends intent, the server re-casts every pellet, rewinds enemies to what the client saw, batches damage).
- **Horde** (Review-Horde 3): elites and a mini-boss mix, Hunters (go for the isolated player), Ghosts (blink to the
  target), kill streaks, stuck-body culling with requeue, congestion cost in the flowfields, danger lighting. Run
  modifiers are PlanEvents.md.
- **Lobby** (Review-Lobby): "quest progress = stat now minus stat at roll", settings stored only when not default.
  Dropped: the old Black Market (a new one is PlanBlackMarket.md), crafting, materials, tokens, crystals,
  Workshop, the like pad, the server browser.
- **Game passes** on the old universe (still on it): 2X SPINS 2037986450, 2X XP 2037002480, 2X CASH 2036078508, VIP
  2036606478.

### Decisions for the user before porting

All four are settled by what was built:

1. **Currencies**: decided. Gems are saved, Gold is the run's; the Mutation Lab keeps shards by type (`Data/Shards`). UIMatt's coins,
   tokens and credits are not used.
2. **Class roster**: decided. Neither list: the game's own classes (Human, Minotaur, Lich, Witch, Gargoyle, Mandrake),
   each with its bundle and a Gems price.
3. **In-run upgrades**: decided. Gold buys in the HUD; every wave owes a hand of three cards, brought by the upgrade
   pod every 3 waves and picked at it without stopping the game (PlanEvents.md section 3).
4. **Gun models**: decided. Replaced by the BlockyGunz pack and guns of our own in its kit (Models.md 20, 21).

### Maps

`PirateCove` and `GrassLands` are in the Game place's `ServerStorage.Maps` (spawn parts removed, barriers renamed
`Blockers`, PirateCove's `Sea` in `Backdrop`). Still to do in Studio: decide whether PirateCove's far `Island.Model`
(1,700 studs west, its own water) stays as scenery or goes; run a perch check (Maps.md) on both.

## Performance to measure in Studio

Lune numbers are interpreter numbers. In Studio, on the real map:

- `NavFlood`: about 6.5 ms a flood in lune for 6.8k nodes. PirateCove's grid is about 41k cells (GrassLands 13k): if
  it shows in the frame, flood over several frames or coarsen far cells.
- `EnemiesUpdate`: about 4.6 ms a 10 Hz tick in lune for 255.
- `NavFloodCrowd`: since 2026-12-14 each player's field also floods its crowd cost (`CrowdDist`) twice a second, one a
  frame with the others: on the real map with four players and a full wave.
- `EnemiesRender` on a phone at the cap, and with `MAX_CORPSES` (40) ragdolls falling at once.

## Still open, by feature

One line each; the doc pointer has the rest.

- **Missions for Robux** (PlanMissions.md section 2, the ladder): the three products are made (2026-12-24), nothing published. Still to
  play: a real purchase, and a mission finished in the Game place (its goal saved, the pods only with the boss's fall).
- **COLORS pass** (Models.md 63): look by eye in a playtest at a painted glow (a crystal, the Lich Crown's soul)
  beside its own, and at a painted trick in the range; `PaintBlob` icon (subject in `Assets/ui/rendered/STYLE.md`); the
  pass's own icon uploaded to the game pass and its gift product (both carry Roblox's placeholder); a paint sound round
  (a splat on a pick, a shimmer on the wave: Sounds.md); "Allow Mesh / Image APIs" on in the experience's settings (the
  user's: off, every painting fails on live servers); `reviveFx` copies textures from `SurfaceAppearance.ColorMap`,
  which a painting leaves empty, so a painted piece is drawn untextured in the revive.
- **Cosmetics** (PlanCosmetics.md section 5): the painting budget and triangles in a full lobby with every slot worn;
  the wings' folded pose with the plain walk; the rail and locker on a pad; `paint_map.py`'s second axis (a gradient
  along a wing or tail); the user's review of the build's own decisions; Stampede and Toad Ride (section 8).
- **Titles** (Architecture.md, The lobby, Titles; UI.md, Titles): rendered in rur, not playtested. In Studio: wear one
  from the locker and from the toast and see it on another client's head tag; a run that earns one (the toast back in
  the lobby); buying a bundle in the lobby (its title owned at once); the cost of a few animated head tags on a phone.
  A launch title (DAY ONE's kind, given by date) and titles for the leaderboards' champions are not made.
- **ORDERS** (UI.md, ORDERS): not playtested. In Studio: finish an order in a match (it pays, the notice stamps),
  back in the lobby (the counter holds the Gems back, opening ORDERS replays and lands them), a second open (nothing
  replays), a new day (Deal), a profile saved with an order waiting to be claimed (paid on load). The shared prize
  code (`PrizesCore`, `Server/Utils/prizes`) is not playtested either: claim a daily reward, a level reward and a code.
  Spins and brews have no target on the missions screen (they only flash).
- **VFX sweep** (VFX.md 68, 69): every kit's After is in both places but unseen in Studio, under its bloom and in first
  person, and its cost unmeasured in ree (`performance/optimization-2026-11-26/harness/runfx.sh`, `--profile
  boundary`); close up, a fire's big deep-red squares may read as flat blocks (the nuke, the rocket): look there first.
  The ideas not yet filmed are listed in VFX.md 68.
- **The crowd** (Architecture.md, "The crowd's spacing" to "How cleverly the crowd hunts"): spacing it out cut what an
  area weapon catches (~19 bodies in a 4-stud blast before, ~2 now), and `tools/lune/guns.luau` (crowd SPACING 5)
  flags 17 guns not above the one before them (5 before): the user's call, by moving guns in the ladder, never
  retuning one. Not played: Hell's tactics in Studio (console `tactics hell`), a full wave from one side on a real map
  by eye, a player kiting at Speed's 30.8 studs a second.
- **Bodies stuck behind the crowd go under and come up** (Architecture.md, "The crowd's flow"; PlanEnemies.md section
  6): in the code and measured headless, not played in Studio. Each type's `Burrow` clip is still to make (another
  session, PlanEnemies.md section 6's ask); until then every one sinks straight down.
- **The run's pacing** (Architecture.md, "The run's pacing"): the director, its surges, mercy and the music's tension
  by phase, measured headless and seen moving in a Studio playtest (a peak on blows), not judged by playing. Open:
  a kiter at 22 studs a second outruns the crowd and its surges (the crowd's speed against Speed); tuning
  `director.ByDifficulty` by feel; a surge's own sound (it borrows the Boulder's rumble).
- **The Banner Bearer** (PlanEnemies.md section 4): in the game, standard uploaded; its haste has no look or sound of
  its own yet, and no bounty.
- **The area-weapon ladder after the crowd's spacing** (Architecture.md, "Area weapons, events and abilities"): every
  gun's area 1.25 times bigger, the spell guns' Core reaches too; `guns.luau` cannot score the spell guns' Cores
  (its crowd model takes their numbers as they are) and still flags 17 guns not above the one before them. The
  user's call: moves in the ladder. Not yet grown: the Flare Gun's burn, and the abilities whose area is drawn from
  their own effects (Awakening, Cauldron, Corpse Lance, Doomsday, Ghost Axe, Grave Grasp, Midnight Ride, Overgrowth,
  Stone Ward): each needs its effect grown with it.
- **The Crusher's and the Boulder Run's boulder's new textures** (2026-12-15, Models.md 90, "Painting a model again
  finer"): uploaded and in the Game place, not seen in a match yet. If the boulder's next round puts its size back
  (PlanEvents.md item 20, round 3), its 11 a stud is right again: the `at11` ids in `boulder_ids.json`, and
  `boulderRunPieces`' `PIXELS` back to 11.
- **To play in a match** (built 2026-12-15): the weapon pads (PlanMonetization.md section 6) and the Boulder Run's smoke (PlanEvents.md item 20, round 3).
- **The giants after wave 20** (PlanDeep.md section 10): all four in the game in their final version since 2026-12-31 (saved in the Game place, published nowhere), off in the live game until the user switches them on.
- **The VFX rework in the ability icons' style** (asked 2026-12-15; the Minotaur liked on film with studded voxels
  2026-12-16, nothing in the game, no upload until the user says): PlanVfxRework.md.
- **Offers and spending**: PlanMonetization.md (planned, not built), with the mythic chest, the "get more" and CHARGE
  NOW buttons that wobble on a refusal (its section 6).
- **AFK milestones**: PlanAfk.md. **Events, modifiers and the upgrade pod**: PlanEvents.md. **Level road chests**:
  PlanLevels.md. **Equipment content, bundles and free twins**: PlanEquipment.md section 12. **The black market**
  (the Spider Queen's six cocoons for shards, restocked every 30 minutes): built through its screen and service on
  2026-12-14; her lobby clips, the AFK world's cave and weapons made for her are owed (PlanBlackMarket.md section 11).
