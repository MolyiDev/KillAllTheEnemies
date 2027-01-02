---
paths:
  - "src/**/Enem*"
  - "src/**/Enem*/**"
  - "src/**/*Boss*"
  - "src/**/*Boss*/**"
  - "src/**/Nav*"
  - "src/**/Arena*"
  - "src/**/Round*"
  - "src/**/AOI*"
  - "src/**/Telegraph*"
  - "src/**/crowd*"
  - "src/**/director*"
  - "PlanEnemies.md"
  - "PlanBosses.md"
---

# Enemies and navigation

### Enemies and navigation

This is the part that makes the game: keep its rules when the enemies change. Architecture.md has the numbers.

- **The cap is 600 alive** (`EnemiesCore.MAX_ALIVE`, the user's, 2026-12-25; 740 before) **and the engine draws at most 255
  Highlights**, every parented one counted (a corpse's, a parked rig's, a disabled one): so only the bodies nearest the
  camera wear a rig with its hit-flash Highlight bound in, the rest a plain rig of their type, and a body crossing the
  line takes the other kind of rig by its Root alone (`EnemiesController`'s `Swap`, never a Highlight re-aimed or
  added: performance/crowd-740-2026-12-18). A far body shows no flash, glow or outline until it comes near.
  **Nothing else may use a Highlight.** Reserves are unparented clones (their Highlights take no slot). **The skip
  waits for a wave to finish spawning**, and a boss's wave goes on pouring in through its fight (`RoundService`).
- **An enemy's model has no emissive map** (the user's, 2026-12-13: a write to `EmissiveStrength` or `EmissiveTint`
  on a skinned mesh in a crowd rebuilds its whole cluster, performance/17, so a glow there can never move, and a
  map nothing may write is an image a variant for nothing). What is "alight" on an enemy (eyes, a stone, a crystal)
  is its bright tones in the colour map; a hit is its Highlight. A generator writes no `_emissive.png` for one.
- **A rig done with its body is parked and reused, never destroyed while it can be** (`EnemiesController`'s
  `retireRig`): destroying or parenting a rig rebuilds its FastCluster. **Never write an enemy mesh's
  `Transparency` or `Size`** in the scene (every write rebuilds it): a look changes through its Highlight.
- **Skinned meshes anchored near each other are one FastCluster**, whatever their bones draw: every rig is anchored at
  a home 1024 studs from the others, 16 a home (`homeRig`), and **every `Root.Transform` written adds the rig's
  `rootShifts` entry, every one read takes it off**. All 255 at the origin rebuilt together, 8-9 ms a change
  (performance/ingame-2026-12-12).
- **The rig** is an R6 shape as ONE skinned MeshPart (Models.md section 7), Root.Transform carrying the world CFrame.
  **Every body is drawn up to the cap at once, so every triangle is paid that many times**; enemies cast no shadow.
  Clips are a shared set, rotations only so they play at any size; each attack clip lands its blow at
  `EnemiesCore.ATTACK_CLIP_IMPACT` and is sped to the attack's Delay.
- **Clip switches are blended, never crossfaded or left to run out** (`GlobalClient.Utils.inertialBlend`, Animations.md
  17): a one-shot that runs out drops its pose in one frame. A hand-over the camera holds on is authored into the clip.
- **A blow over the whole crowd is a burst, never one frame** (`MissionsService/Bursts` for a mission's, `EnemiesService`'s fronts for the
  nuke and the revive's): its edge kills whom it reaches, a few a step, whole (not overkill), the client draws the same edge with
  `blasts.Roll`, and the boss its kills call waits till the last has fallen. Past the ragdolls and clips a body falls stiff
  (`Tomb.Topple`): none on screen is ever only gone.
- **A kill ragdolls** on the client, its corpse keeping its own Highlight. **Nothing may raycast or overlap-query an
  enemy**: ask `EnemiesCore.EnemiesSpatialHash`.
- **A boss is a giant under fire** (VFX.md 41), **never spins on idle feet** (Animations.md 16), and **every boss
  warning is a dodge for a player who looks and a hit for one who doesn't**, measured, not felt (PlanBosses.md).
  **No stop of his is an empty floor, whatever they shoot him with** (the user's, 2027-01-01): `giant.luau` prints how long there is nothing to dodge, read at three strengths of fire.
  **His mark lies where the blow truly lands and is as big as what lands**, and what he throws is as many as what falls (VFX.md 144).
- **A limb that a shot can hit stands on the server where it is drawn**, through every move (the Shattered Giant's hands: `GiantCore.HandSpot`, Animations.md 88): a clip that moves it far
  changes the server's place in the same work. **Ground told as safe is safe at every moment it shows**, tested by points against the server's shapes, and seen 0.6 s ahead.
- **ArenaCore** bakes `Workspace.Arena` into a LAYERED nav grid once per match; **NavService** floods one flowfield per
  living character plus one for all barricades, "nearest" being path cost.
- **The crowd stays spaced and surrounds** (the user's, 2026-12-14; Architecture.md, "The crowd's spacing" and on):
  only the QUEUE behind the ring round a target keeps `CROWD_GAP` and waits (a stream through a gap pushes as ever),
  a body stuck behind the queue goes round it, and the crowd walks each field's `CrowdDist` (the floor the crowd
  stands stalled on costs more), while bosses, unstoppable and errand bodies and every other reader keep `Dist`. **Every
  prediction of a player is in seconds of their smoothed run along its arc, never studs** (`CharacterRuns`,
  `CharacterTurns`), and a warning is aimed through `EnemyMovementService.AheadOf`, never at `feet + run * seconds`: the smoothed
  run is late, and it lands behind anybody who turns; how clever the crowd is comes from the run's difficulty (`Utils/crowdTactics`, console `tactics`).
  **A body stuck out of the fight goes under and comes up again, the same body** (the user's, 2026-12-14;
  `Utils/crowdFlow`, RoundService): far behind the crowd, no nearer for 4 s, on a side much fuller than another; its
  health and all kept, never a kill or a spawn. A type that climbs out of the floor goes back under with its set's
  `Burrow` clip (`TEnemy.BurrowSeconds`) or a plain sink past the animated radius. **The run is paced a player at a
  time, by how they play, never by what they spend** (`Utils/director`; difficulty or deaths tied to spending deceive
  the player: PlanMonetization.md section 1): build-up, peak and rest change what comes at a player and how cleverly
  the crowd round them hunts, never a body's numbers, and its mercy only thickens the last of the health bar. Offers
  may follow spending (PlanMonetization.md).
- `Enemies.Positions` is an `EnemyPacker` buffer of absolute records or deltas from the last position sent, kept per id
  on both ends: **anything that forgets a body for a player must clear its `sentAt`**.
- **Only the nearest bodies animate** (~20x dearer on a phone): **never start a looping clip on a body outside the
  set**.
- **A body that is part of the map** (`TEnemy.IsScenery`, `Tags.Scenery`: a map's crystals, MapCrystalsService) stands where it is put (no
  gravity: one hangs from the roof), is in no count of the monsters nor the cap, and **nothing that picks a target may pick it**: a new
  homing shot, chain, statue or aim assist skips the tag. An ability's `field.Bodies` leaves it out; a blow that lands passes `isBlow`.
- **A creature with a move of its own** (`TEnemy.IsCreature`, an attack of Kind `Own`) is data, a file in `CreaturesService/Kinds` (decides) and one in
  `CreaturesController/Kinds` (draws), by the contracts in their `Types.luau`: never a branch in `enemiesUpdate` or `EnemiesController`, never a Service of
  its own. Its state goes by `EnemiesService.SetState`, its moments by `EnemiesService.Act` (**the game network has one event id left**). The enemy clock
  everywhere. `lune run tools/lune/creatures_<type>.luau "$PWD"` after changing one; films in `Assets/effects/infested/README.md`; the how in
  `Assets/models/Enemies/Infested/INGAME.md`.
- **A family belongs to its maps** (`TEnemy.Maps`, `Types/Enums/MapFamilies`): the mummies on the Baseplate and the Fossil Dig, the infested in the Spider Cave.
  A new order, mission or event names what a monster does (its shard's type), never one type: it may not come on the map played.
- **A one-shot ends on its Idle's first frame**, and `blendOut` puts the Idle there as it is cut: an Idle with a look to one side is slow and small, or a blow reads as ending in a snap (Animations.md 76).
- **`TEnemy.MostAlive`** keeps a big body's type few at once (a draw past it brings the commonest type): any new body whose move takes the whole eye has one.
- **No body of the Spider Cave's crowd is over 4 studs wide** (`CollisionSize` X and Z): walls hold it off by half of it, and that map's narrowest ways are two
  nav cells, 4 studs: wider, it wedges there for good and holds the wave (`tools/maps/crowd.luau`). What it looks like and where it is hit are `AimPieces`', not this.
- **`getCharacterFeet` is 2 studs over the floor on an R6 body** (its HipHeight is 0): a way traced over the nav grid from there (`traceLine`, `TraceLine`) ends at once, on a "ledge". Trace from `floorAt` under them, as
  `redQueen.targetsNow` does. In the game her Haul dragged nobody and her lanes led nobody, while every headless fight had them on the floor: `HIPS=2` on `tools/lune/bossfight.luau` is the game's height (2026-12-24).
  The T-Rexes' dive (`diveAim`) had it too, and came up where a runner was instead of 15 studs ahead. The helper itself is not changed: everything measured since is tuned on it.
