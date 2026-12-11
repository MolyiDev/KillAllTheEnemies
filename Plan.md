# Plan

Status: what is still to build or decide, what the code still carries from the anime game it started from, and what is
left to take from the old places. Architecture is CLAUDE.md and Architecture.md; the other `Plan*.md` files are the features still mostly
ahead. Started 2026-11-20, brought up to date 2026-12-10.

## The target

*Survive a Million Monkeys* with more enemy types (`../Ballarc/PlanTutorial.md` section 2 studies its first session
second by second; its bounty clips are in `samm/`). Built: counted waves with the designer's HUD (WAVE, NEXT WAVE IN),
run Gold and a hand of upgrade cards each wave (brought by a pod every 3), classes and the weapon ladder bought with Gems, the aircraft bringing
the squad in, results, daily rewards, the free rewards gift (like, favorite, notifications, group). Still to do from it:

- **The tutorial**: a guide portrait with two lines at the bottom centre, one lit button, no menu before the fun
  (`TProfile.Tutorial` is saved, nothing reads it yet; memory: onboarding is action first).
- **A wave goal with a count** ("SURVIVE WAVES 0/5") and a final timed wave.
- **The upgrade pod** in place of the hand that pauses the match: PlanEvents.md section 3.

## Carried from the anime game, to replace

- **Anime effects**: the coin sprites (`CoinsController`'s `Sprites`) and the white-hot damage numbers
  (`DamageNumbersController`) are still to redo in the house look (VFX.md section 30).
- **Zombie enemies** (`Data/Enemies/*` names, the `ZombieNormal` model, `ZombieR6` clips, `tools/rig`'s painting):
  new monsters with a stud look; the R6 skinned contract (Models.md 7-8) and the clip set stay.

## More enemy types, same cap

"More enemies" is variety, never count: the cap stays at 255 alive (one hit-flash Highlight a body). Waves escalate by
health, damage and the mix of types. A type is data (`Data/Enemies`, `TData.TEnemy`); a new behaviour is a new attack
kind in `enemiesUpdate` / `EnemyAttacksService`. `Enemies.MaxAlive` in `MainConfig.json` lowers the cap live.

**To make: bodies climb out of the ground instead of fading in** (the user's, 2026-12-07). Today an arriving body
drops 6 studs over `EnemiesController` `Tune.ARRIVAL_TIME` (0.5 s) while its mesh fades from Transparency 1 to 0, and
every write of an enemy mesh's Transparency rebuilds the crowd's FastCluster (measured 2026-12-07 on 60 rigs: 12 of 12
writes of 1 -> 0.5 rebuilt, about 3-4 ms each; VFX.md 76): while any body arrives, the crowd is rebuilt every frame.
Rising through the floor, a body is hidden by the floor itself. What it needs:

- The rise moved by code as the drop is now (`Root.Transform`, a negative `ARRIVAL_HEIGHT`), a climb-out clip on the
  shared set (rotations only; MonsterR6 has a `Spawn` clip, not looked at yet) and a burst of the floor's own colour as
  it breaks through (`brokenFloor`'s chunks or a small kit).
- A spot whose floor is the lowest there (the layered grid knows): a body rising under a deck is seen from below, so
  such a spot keeps the short drop.
- The fade code removed (`arrivalEndsAt`, the `Transparency = 1` before parenting, the kill-mid-arrival reset). Reused
  rigs (`retireRig`) are already in the world, so with the fade gone an arrival rebuilds nothing.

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
  Dropped: Black Market, crafting, materials, tokens, crystals, Workshop, the like pad, the server browser.
- **Game passes** on the old universe (still on it): 2X SPINS 2037986450, 2X XP 2037002480, 2X CASH 2036078508, VIP
  2036606478.

### Decisions for the user before porting

All four are settled by what was built:

1. **Currencies**: decided. Gems are saved, Gold is the run's; the Mutation Lab keeps energy by enemy. UIMatt's coins,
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
- `EnemiesRender` on a phone at the cap, and with `MAX_CORPSES` (40) ragdolls falling at once.

## Still open, by feature

One line each; the doc pointer has the rest.

- **COLORS pass** (Models.md 63): look by eye in a playtest at a painted glow (a crystal, the Lich Crown's soul)
  beside its own, and at a painted trick in the range; `PaintBlob` icon (subject in `Assets/ui/rendered/STYLE.md`); the
  pass's own icon uploaded to the game pass and its gift product (both carry Roblox's placeholder); a paint sound round
  (a splat on a pick, a shimmer on the wave: Sounds.md); "Allow Mesh / Image APIs" on in the experience's settings (the
  user's: off, every painting fails on live servers); `reviveFx` copies textures from `SurfaceAppearance.ColorMap`,
  which a painting leaves empty, so a painted piece is drawn untextured in the revive.
- **Cosmetics** (PlanCosmetics.md section 5): the painting budget and triangles in a full lobby with every slot worn;
  the wings' folded pose with the plain walk; the rail and locker on a pad; `paint_map.py`'s second axis (a gradient
  along a wing or tail); the user's review of the build's own decisions; Stampede and Toad Ride (section 8).
- **MISSIONS** (UI.md, MISSIONS): not playtested. In Studio: finish a mission in a match (it pays, the notice stamps),
  back in the lobby (the counter holds the Gems back, opening MISSIONS replays and lands them), a second open (nothing
  replays), a new day (Deal), a profile saved with a mission waiting to be claimed (paid on load). The shared prize
  code (`PrizesCore`, `Server/Utils/prizes`) is not playtested either: claim a daily reward, a level reward and a code.
  Spins and brews have no target on the missions screen (they only flash).
- **VFX sweep** (VFX.md 68, 69): every kit's After is in both places but unseen in Studio, under its bloom and in first
  person, and its cost unmeasured in ree (`performance/optimization-2026-11-26/harness/runfx.sh`, `--profile
  boundary`); close up, a fire's big deep-red squares may read as flat blocks (the nuke, the rocket): look there first.
  The ideas not yet filmed are listed in VFX.md 68.
- **AFK milestones**: PlanAfk.md. **Events, modifiers and the upgrade pod**: PlanEvents.md. **Level road chests**:
  PlanLevels.md. **Equipment content, bundles and free twins**: PlanEquipment.md section 12.
