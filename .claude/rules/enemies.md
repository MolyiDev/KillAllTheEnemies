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

- **The cap is 740 alive** (`EnemiesCore.MAX_ALIVE`, the user's, 2026-12-20) **and the engine draws at most 255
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
- **A kill ragdolls** on the client, its corpse keeping its own Highlight. **Nothing may raycast or overlap-query an
  enemy**: ask `EnemiesCore.EnemiesSpatialHash`.
- **A boss is a giant under fire** (VFX.md 41), **never spins on idle feet** (Animations.md 16), and **every boss
  warning is a dodge for a player who looks and a hit for one who doesn't**, measured, not felt (PlanBosses.md).
- **ArenaCore** bakes `Workspace.Arena` into a LAYERED nav grid once per match; **NavService** floods one flowfield per
  living character plus one for all barricades, "nearest" being path cost.
- **The crowd stays spaced and surrounds** (the user's, 2026-12-14; Architecture.md, "The crowd's spacing" and on):
  only the QUEUE behind the ring round a target keeps `CROWD_GAP` and waits (a stream through a gap pushes as ever),
  a body stuck behind the queue goes round it, and the crowd walks each field's `CrowdDist` (the floor the crowd
  stands stalled on costs more), while bosses, unstoppable and errand bodies and every other reader keep `Dist`. **Every
  prediction of a player is in seconds of their smoothed run along its arc, never studs** (`CharacterRuns`,
  `CharacterTurns`); how clever the crowd is comes from the run's difficulty (`Utils/crowdTactics`, console `tactics`).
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
