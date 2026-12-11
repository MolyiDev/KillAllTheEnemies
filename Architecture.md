# Architecture

Per-system detail behind CLAUDE.md's Architecture section, read when working on that system; the rules that bind every
system stay in CLAUDE.md. Headings match CLAUDE.md's, so "Architecture.md, The run" finds its section.

## Architecture

### The run (Game place)

#### MatchService and RoundService

- **MatchService**: arrival (handshake via `GlobalServer.Utils.JoinData`), run setup and teardown, the wipe, revive
  offers after a clear (`EProducts.Revive`).
- **RoundService** + **RoundCore**: wave sizes, scales, the boss, rewards (Gold, Gems, XP %, records per map and party
  category) paid once per clear; kill Gold on each kill with its coin picture (`Economy.Coins`), a jackpot now and
  then (`RoundCore.JACKPOT_*`: several kills' Gold thrown as a fountain).

#### EventsService (the run's events)

PlanEvents.md section 6. Today the **treasure bodies** (`TEnemy.Treasure`: the Gold Zombie, the Gem Zombie), the
plan's Thief and Golden Monster in one, and the **Cursed Totem** (`EventsService/Totem`, below). One event at a time,
never the same kind twice in a row (`init.luau`'s `startNext`: the totem from its `FIRST_ROUND`, 6).

- **Room at the cap** (PlanEvents.md section 10): every event body asks `RoundService.MakeRoom(count)` before it
  spawns. Past the cap it takes wave bodies out with no death (`EnemiesService.Remove`: no pay, no kill counted) and
  puts each back in its wave's `ToSpawn`, so the wave still owes it. It always takes one (the wave's own bodies, never
  a boss), best first by tier: no client holds it (`AOIService.IsShown`) and 30+ studs from every standing player;
  out of every camera that holds it (`AOIService.IsSeen`, at any distance) and 30+ studs off; any other, farthest
  first; last, one winding up a blow (`AttackWindup > 0`). A meteor with no loot needs no slot.

- **When**: from wave 4, every 2 or 3 waves, 6 to 11 game seconds into the wave; a Gem Zombie one time in four from
  its `IntroRound` (6). One at a time (`StartTreasure` refuses a second). Console: `event gold|gem`
  (`EventsService.StartTreasure`).
- **Never with a boss** (it is drawn on the boss's bar): none starts in a boss's wave or with a boss coming or up; one
  running digs the moment a boss's wave starts (its boss comes only once that wave's bodies are down, long after the
  2.4 s dig), and if a boss comes anyway (`RoundService.IsBossTime`) it is gone that frame.
- **Its body** comes on 30 to 46 studs from a standing player (`RoundService.PickSpawnPosition`), out of the wave's
  budget and counted toward no wave; health is a boss summon's (`RoundCore.GetSummonHealthScale`); it is shown to
  everyone (`ShowBodyToEveryone`) and outlined through walls, solid in its colour, for its whole life
  (`EnemiesController`'s `alwaysMarked`).
- **Its run** (`enemiesUpdate`'s `TTick.Flees`, `EnemyMovementService.SetFlee`): it is sent after a spot, a lure of
  radius 0 (id 3000) nobody else goes for, picked as the floor farthest by path from the nearest player with nobody
  standing nearer it; a new spot on arrival, every 5 s, or as a player gets nearer the spot than it. A player within
  16 studs bends its way straight away from them. It never attacks or goes for a barricade. `tools/lune/sim.luau`
  checks both (17 to 45 studs from the player in 3 s; 35 to 2 studs to its spot).
- **Its loot** (`RoundCore.GetTreasurePot`, for the party in the run as it comes on): 0.7 of the party's wave of Gold
  (its bodies and a clear each), or 10 Gems a player and half a Gem more a wave (Balance.md section 9). 40% of one
  player's part is spilled in up to ten even steps as its health runs down (`GetTreasureSpill`: fewer when a step
  would pay under 1), each to the player whose blow crossed it (`EnemiesService.OnEventHit`, fired for an event's
  body only). Each blow's damage is counted to its player from the health it took (the killing blow's, what was left, to
  the killer); the kill splits the rest of the pot by those shares: nothing to a player who never hit it, at least 1
  to one who did, what rounding leaves to the killer (with no player damage at all, everyone alike). Solo, that is the
  whole pot. Run out its `RunSeconds` and it digs where it stands for `DigSeconds`, still killable, then is gone with
  the rest.
- **Its bar** (`Events.TreasureShares`, to each player at most ten times a second while blows land): its health, the
  two who took the most (share of its max health and cut so far) and the player's own. A cut is the spills paid plus
  the jackpot's part by that share, read before any spill so it only climbs; the kill sends the split as paid.
  `TreasureController.Bar` keeps it, and the HUD draws it on the boss's bar in the boss's place
  (`HudController/BossBar`, UI.md "A treasure body on the boss bar").
- **The client** (`TreasureController`, look in `Client/Utils/treasureFx`): glints and a light on the body, a burst and
  the loot thrown at its taker each spill (`CoinsController.Throw`, the Wooden Chest's coins or Gems, Models.md 77, a
  teammate's flying into them), the dig (its set's Slam looped, a crater of floor chunks, the body driven under), the
  jackpot (VFX.md 84) and the banner's moments under the bar (`Announce`'s `GoldOn`, `GoldDown` counting this player's
  share, `GoldNone` for a player who never hit it, `GoldAway`, and the Gem ones).

**The Cursed Totem** (`EventsService/Totem.luau`, the user's 2026-12-10: "it can come up from the sky and land on the
floor, make a crater and then it spawns enemies that are stronger, those enemies should not give gold nor any reward
... so the player cannot abuse it in any shape or form"):

- **Nothing it brings pays** (`Tags.Cursed`, on the totem and every body it raises): `EnemiesService.Kill` and
  `KillMultiple` leave a cursed body out of `OnEnemyDied` (Gold and its jackpot, quests, the index, lifesteal, brew
  energy, equipment tricks) and `OnEnemyKilled` (kills counted, leaderboards, the ultimate's charge), and a volley's
  kill count (`DamageMultiple`'s return, the Double Axe's heal) counts only kills that pay. The client lists them in
  `targetHits.Barren`, so nothing pictures a reward for one (the axe's soul). A new kill reward goes through those
  two signals or that count, or it must check `Tags.Cursed` itself.
- **Its prize** (the user's, 2026-12-10: "break the totem to receive a chest ... we will add the chests later"): the
  Gold Zombie's jackpot for its wave and party (`RoundCore.GetTreasurePot`, set as it lands), paid once when it breaks,
  split by the damage each player dealt it (`EventsService/Split`, the treasure's own split; the breaking blow's
  player, from `OnEventHit`'s `isKilled`, takes what health it had left and the rounding). Paid by the event, never by
  its kill (`EconomyService.AddGold`, `Events.TotemEnded`'s amount to each player), so `Tags.Cursed` still holds. To be
  swapped for a chest (PlanEvents.md section 12).
- **Its body** is an enemy with no rig (`TEnemy.IsProp`: CursedTotem's data, 900 health on a boss summon's scale, a
  5.25 x 18 hitbox from its `CollisionSize`, the height its model is grown to), so every gun and ability hits it; `Tags.Rooted` keeps Push, Carry, Toss
  and Slow off it, and its step pins it where it fell. Its foot (a 3-stud circle) is a wall on the nav grid while it
  stands (`NavService.SetBlocked`, nodes a ward already walls left to the ward), so every field routes round it. Kept out of the lobby's index (its kill is never counted).
- **Its life**: it lands 22 to 34 studs from a standing player and 15 from every one, warned on the floor for 2.4 s
  (`Events.TotemFalling`); the landing hurts a standing player within 11 studs (24 times the wave's damage scale, no
  enemy as its source) and throws the monsters within 18 out and up. Then a raise 2.2 s after landing and every 4.5 s:
  2 of the wave's draw (+1 a player) on its own floor 7 to 13 studs round it (inside its magic circle), at 1.6 times the wave's health, 1.4 its
  damage and 1.15 its speed, while fewer than 6 (+2 a player) stand. Full, it holds uncharged (`TotemRaised` with no
  bodies and a negative time, so no client draws a charge, breath or cue toward a raise that will not come) until one of
  them goes, then charges a whole 4.5 s; each shown to everyone (`ShowBodyToEveryone`) and
  out of the cap. Broken, sunk after 60 s, or sunk as a boss's wave starts or a boss comes: its monsters crumble
  nearest first over 0.3 s (killed by nobody, overkill). Console: `event totem`.
- **The client** (`TotemController`, look in `Client/Utils/totemFx`, VFX.md 85): its model from
  `ReplicatedStorage.Models.Events.CursedTotem` (Studio-owned, Models.md 76; stood on the bottom of its bounds and
  grown to its data's height, facing -Z; a plain block when missing), welded to one root, its Neon parts a steady
  crimson brightening toward a raise, its crystal and shards floating, turned to face this client's player as it
  falls, standing in a magic circle (VFX.md 85); a raised body glows and is outlined in the curse (`EnemiesController.SetGlow`, per body, on
  its own Highlight); its bar (`Events.TotemShares`, `TotemController.Bar`) on the boss's bar in the boss's place with
  the tag CURSE, then BROKEN! or SANK (`Types.TEventLook`), drawn with a treasure's seconds (before it sinks), cuts and
  YOUR LOOT for its prize; its Gold thrown out of it as a treasure's jackpot is (`CoinsController.Throw`); and the
  banners `TotemOn`, `TotemDown` (its Gold counted), `TotemNone`, `TotemGone`. Its
  cues under `Sounds.Events` (`TotemWarn`, `TotemFall`, `TotemLand`, `TotemHum` (looped, swelling and rising toward a
  raise), `TotemGather`, `TotemRaise`, `TotemCrack`, `TotemBreak`, `TotemSink`, `TotemCursePop`, and its data's own
  `TotemHit` in place of the zombies' hit) shipped (`Assets/sounds/Review/Totem`, every d).

**The treasure hunt** (`EventsService/Hunt.luau`, the user's 2026-12-10: "dirt piles are stacked in the ground and the
player needs to find the ones with chests ... 1 chest per player ... shooting a dirt pile makes its health go down and
make it tinier until its cleared and reveals the chest ... The player needs to be at a certain distance"):

- **When**: one of the three kinds `startNext` draws (never the last one's), from its `FIRST_ROUND` (5). Console:
  `event hunt` (`EventsService.StartHunt`).
- **Its mounds**: 3 and 3 a player (at most 21), a Wooden Chest under one a player (shuffled), **scattered over the
  whole map** (the user, 2026-12-10: "it should feel like a treasure hunt, right now I don't need to find anything"):
  each spot the farthest from those already picked of 12 nav nodes drawn at random (best-candidate sampling), on a
  floor some player's field reaches, level 5.5 studs every way, with nothing of the map in a 13 x 5 x 13 box over it
  (a wall thinner than a nav cell falls between the grid's rays: a mound rose inside one), 16 from each other and from
  every player; off a nav
  grid, on a ring 16 to 60 studs round a player. They rise **one every 0.4 s** (a hunt builds up instead of landing at
  once). Each is an enemy with no rig (`TEnemy.IsProp`: DirtMound's data, 170
  health on a boss summon's scale, a 9 x 6.5 hitbox), `Tags.Cursed` (its kill pays nothing) and `Tags.Rooted`, shown
  to everyone, out of the wave's budget. Its foot (a 4.5-stud circle, `Server/Utils/navFoot`) is a wall on the nav grid
  while it stands, as the totem's is: with only the crowd's gap keeping monsters off it, every field ran through it
  and the crowd jammed against it (the user, 2026-12-10). Nothing throws monsters off a mound's spot as it rises, so
  one stood on waits and the next clear spot rises first (walled in, a monster would be seen walking out through it). Players walk
  through it (a mound to stand on would be a perch, Maps.md).
- **Dug only from near** (`TEnemy.HitReach`, 24 flat studs): `EnemiesService.Damage` and its volleys refuse a blow
  whose player stands farther (or nobody's) and fire `OnOutOfReach`; the hunt tells that player (`Events.HuntTooFar`,
  at most every 0.4 s a mound). A direct `Kill` (the Nuke All, an execute) is not checked: it digs the mound for its
  killer.
- **Steps**: a quarter of its health each (`Events.HuntStep`, telling from the first whether a chest is under it);
  dug out (its kill, `Events.HuntDug`), its chest opens 1.3 s later and pays (`Events.HuntOpened`, already credited):
  one player's part of the Gold Zombie's jackpot for the wave and party (`RoundCore.GetTreasurePot` over the chests)
  and half a Gem Zombie's in Gems (`AddGameplayGems`), each split by the damage dealt that mound (`Split.ByDamage`).
- **Its end** (`Events.HuntEnded`, each player's Gold and Gems from it): every chest found and opened, 90 s from its
  start, a boss's wave or a boss coming (the mounds left sink), or the run ending (gone; a chest already dug still
  pays).
- **Coins while digging** (the user, 2026-12-10: "so the players still feel rewarded for clearing a full pile and they
  don't leave it mid-way"): each step and the digging out throw 1 to 3 coins (at random) to the player whose blow made
  it, each a basic zombie's kill Gold at the wave (`RoundCore.GetKillGold`), credited at once (`Events.HuntCoins`,
  drawn as a handful off the mound's top, `CoinsController.Throw`'s count): about 8 coins a mound.
- **Multiplayer**: every player digs every mound the whole hunt, one who already has a chest too; each chest's loot is
  split by the damage dealt its own mound, so a fast player can take more than one and a player who dug none gets
  nothing (`HuntNone`).
- **The client** (`TreasureHuntController`; the mounds, patches and chests are `Client/Utils/huntPieces`, the effects
  `huntFx`, filmed by `Assets/effects/hunt/preview.sh`): each mound stud Parts (the plaza's stud Texture, greyed
  browns: the arena's ColorCorrection saturates) in a low, wide heap of lumps off each other's middles and tipped every
  way, clods and two stones round its foot (five centred tiers read as dung, the user), standing on a patch of dug earth
  (a Decal, `Assets/effects/hunt/dirt_patch.py`, grown in with it and left lying 5 s where it was dug), built a layer
  at a time out of the floor, squashed and tipped by each
  blow and shrinking with the health it has, a layer blown off at each step in stud bricks (`thrownPieces`), a glint
  off one still to dig every 0.18 s; the chest (`ReplicatedStorage.Models.Events.WoodenChest`, Models.md 77, a Motor6D
  a bone turned by `Transform`) buried under it, its gold light leaking out at the first step it is told, up a notch at
  each, whole once dug, rattling, then popping open on the chest film's springs with its Gold and Gems fountaining to
  each taker (`CoinsController.Throw`) and their figures over it, standing 3.4 s and sinking. A blow from too far shows
  `DamageNumbersController.ShowWord` (TOO FAR! / GET CLOSER! / MOVE IN!) and flashes its reach as a gold square on the
  floor (never the warnings' pink); an empty mound says EMPTY!. **No bar** (the user: "no need to have a healthbar on
  this one, just a custom announcement with the piles of dirt that are left and the timer"): its own panel
  (`HudController/HuntPanel`, from `TreasureHuntController.Bar`) stands in the banners' place the whole hunt, a chest
  each lit as found, PILES LEFT and TIME LEFT (red and ticking over the last 10 s); at the end it stamps ALL FOUND! or
  TIME UP and leaves, and the closing banner (`HuntDone` with its Gold counted, `HuntNone`, `HuntGone`) lands where it
  stood. Its cues under `Sounds.Events` (`HuntRise`,
  `MoundHit` (its data's), `HuntStep`, `HuntReveal`, `HuntChestRise`, `HuntDig`, `HuntEmpty`, `HuntChestOpen`,
  `HuntTooFar`, `HuntSink`) are silent until a sound round ships them.

**The meteor shower** (`EventsService/Meteor.luau`, PlanEvents.md section 6 item 7, the user's 2026-12-10: "a meteorite
rain that leave crystals on the floor and on shooted they give gems and coins ... the crystals also start shining a lot
and then they explode and damage"; its fall after a reference clip's meteor strike, in the house look):

- **When**: one of the kinds `startNext` draws, from its `FIRST_ROUND` (5); **it and the hunt count as one kind** for
  "never twice in a row" (both a walk out to dig at something). Console: `event meteor` (`EventsService.StartMeteor`).
- **Its meteors**: 9 and 3 a player (at most 22), one every 0.5 to 1.05 s, all out of one side of the sky
  (`Events.MeteorStarted`'s yaw; each client draws each meteor's path from its id, so all draw it alike). Each is warned
  on the floor 1.8 s (`Events.MeteorFalling`: the enemies' warning, the hitbox); 55% land within 6 studs of a standing
  player (a dodge), the rest 12 to 46 round one. A landing hurts a standing player within 8 studs (9 a crystal's; 7 up
  or down) for 18 times the wave's damage scale with no enemy as its source, and deals 50 times the wave's health scale
  to every monster within 5 more (by nobody: never an event's body or a boss), throwing the ones left out and up. A
  meteor with no crystal needs no slot.
- **Its crystals**: 2 and 1 a player (at most 6), spread through the shower (never the first), each on a spot 14 to 40
  studs from a standing player, 11 from every one and 18 from the other crystals, on floor some player's field reaches
  and level 4 studs round; no spot found, it lands plain. Each is an enemy with no rig (`TEnemy.IsProp`: MeteorCrystal's
  data, 210 health on a boss summon's scale, a 6 x 8 hitbox), `Tags.Cursed` (its kill pays nothing) and `Tags.Rooted`,
  shown to everyone, its slot taken by `RoundService.MakeRoom(1)` (PlanEvents.md section 10), pinned where it came
  down (`Events.MeteorCrystal`). Its foot (a 3-stud circle, `Server/Utils/navFoot`) is a wall on the nav grid while it
  stands, after its landing has thrown out who stood there.
- **Mined only from within its burst** (`TEnemy.HitReach` 15, the burst's radius: mining it is standing where it will
  burst), told when too far (`Events.MeteorTooFar`). A crystal is worth the Gold Zombie's jackpot for the wave and party
  over the crystals (`RoundCore.GetTreasurePot`) and half a Gem Zombie's in Gems (the hunt's measure). It is mined in
  five steps of its health: 60% of its Gold is paid over the first four to whoever's blow crossed each
  (`Events.MeteorStep`, credited; a blow from nobody pays nothing and the next player's takes the steps), its Gems
  spread over the steps and the end; mined out (its kill), the rest is its bonus, split by the damage each player dealt
  it (`Split.ByDamage`, `Events.MeteorMined`).
- **Its fuse**: 13 s from its landing it bursts (`Events.MeteorBurst`): a standing player within 15 studs is hurt for 28
  times the wave's damage scale, the monsters there take 110 times its health scale, and what was not mined is lost.
- **Its end** (`Events.MeteorEnded`, each player's Gold and Gems from it): every meteor down and every crystal mined or
  burst; a boss's wave or a boss coming (its crystals fizzle, its meteors still falling burn up, unharmed); or the run
  ending (gone).
- **The client** (`MeteorController`; the meteors and the crystals (the uploaded models, Models.md 79 and 78) are
  `Client/Utils/meteorPieces`, the effects `meteorFx`, VFX.md 87, filmed by `Assets/effects/meteor/preview.sh`): each meteor's
  warning; the meteor (a heart alight in plates of dark rock that open on a quickening beat; a plain one fire, one
  carrying a crystal that crystal's colourway with its prisms in its breaks, both picked from the meteor's id) seen for its last 1.25 s tumbling down a straight path at about 38 degrees on its fire, sparks, ribbon and black smoke
  left hanging in the sky; its landing (its plates thrown out along their lines, below) and the view's shake and punch by distance; its crater of its own dark
  rock with embers, on a scorch. A crystal (one of four clusters of cut prisms on a rock in one of three colourways, by the id of the meteor it came on,
  so every player sees the same and the meteor wore its colour: `meteorLayouts`) shoots up out of the crater a prism at a time, stretched as it rises, sparkles, a shine
  climbing its facets, is jolted by blows, the struck prism flashing and rocking back, throws prisms off tumbling from
  its edge in at each step with its
  coins and Gems spilling to the miner (`CoinsController.Throw`), shatters mined out with its bonus fountaining; over its
  fuse it shines brighter on a faster beat, then over its last 2 s flashes white and shakes with its burst warned on the
  floor (the hitbox). **No opening banner**: its own panel (`HudController/MeteorPanel`, from `MeteorController.Bar`,
  built by `EventPanel` as the hunt's is) stands in the banners' place the whole shower: the meteor streaking in, a
  crystal for each the shower brings (a silhouette in the sky, punched in lit as it comes up, beating faster over its
  fuse drawn under it, a gold check when mined out, burnt red when it bursts), INCOMING (punched, and the panel dropped,
  at every landing) and GOLD MINED (this player's, rolled up at each pay). At the end it stamps ALL MINED! or SHOWER
  OVER and leaves, and the closing banner (`MeteorDone` with its Gold counted, `MeteorNone`) lands where it stood.
  `MeteorStarted` carries how far it has gone (meteors down, crystals mined and burst) for a player who comes in, and a
  crystal that finds no room to come down is taken off the count. Its cues under `Sounds.Events` (`MeteorWarn`, `MeteorFall`, `MeteorLand`, `CrystalGrow`, `CrystalHit` (its
  data's), `CrystalStep`, `CrystalMined`, `CrystalFuse`, `CrystalBurst`, `CrystalFizzle`, `CrystalTooFar`) are silent
  until a sound round ships them.

#### UpgradesService (the run upgrades and the upgrade pod)

PlanEvents.md section 3, built 2026-12-11. **The game never stops for an upgrade**: no pause, no held countdown, no
untouchable picker (the old `Tags.Picking`, `TimeService.SetHeld` and `RoundService.HoldNextPrepare` are gone).

- **Owed and called**: every wave's kills owe each player a hand of three cards (`RoundService.OnRoundKilled`); every
  `UpgradesCore.WAVES_PER_POD` (3) waves a pod is called with every hand owed, picked one after another at it (the HUD
  marker says x3). Never while a boss is coming or up: one out takes off with its hands still owed (a dealt hand stays
  as it was), and a pod brings them `AFTER_BOSS_SECONDS` after the fall. The console's `upgrade` owes a hand and calls
  a pod at once (or adds it to the one open). A pod with no floor found (a party still on the helipad) is looked for
  again every 0.5 s.
- **Where** (`UpgradesService/Pod`): the plain average of the standing players' feet, then rings 4 studs apart out to
  48 for the nearest nav floor some player's field reaches, unwalled, level within 1 stud under its 5-stud foot and 8
  studs clear of every player. The middle card's face (the second) looks at the nearest player.
- **Its times** (`UpgradesCore`, on the game clock, so both sides agree without being told): called 2.6 s before it
  lands (its gold zone on the floor), the doors open 2.2 s after (hands dealt), the rest picked for whoever has not by
  40 s, hot for its first 12 s (every card shown and given one rarity higher, `UpgradesCore.RarityAt`; the server
  allows 0.3 s past it for a press in flight), off 1.6 s after the last hand is picked. Its landing throws the
  monsters within 11 studs (a Basic's health by nobody, then tossed and pushed) and walls its foot on the nav grid
  (`Server/Utils/navFoot`) while it stands; it hurts no player.
- **A pick** (`Upgrades.Pick`): the face's place in the hand, taken only standing within `POD_REACH` (14 flat, 10 up or
  down); `Picked` goes to everybody (who, the face, the rarity taken at, auto), so each client flies the card to its
  taker. `Upgrades.Reroll` at the die's face, same guards, priced as before.
- **The client** (`UpgradePickController`: network, stats, the cards' SurfaceGuis and the marker;
  `Client/Utils/upgradePodShow` draws it all, `upgradePodPieces` is the pod built from Parts until its model is made,
  `upgradePodFx` its own effects over meteorFx's fall and landing, `upgradeCard` the designer's card on each face).
  Each player sees their own cards; a player with nothing on it sees its doors shut. Prompts are made on the client
  (`UpgradePod1`-`4`, house look through `PromptController.Draw`): F, a pad's L3 (X and the face buttons are abilities
  and the jump), held 0.25 s, 6.5 studs, line of sight on (the pod's parts take no ray). The reroll face's die is the
  Dice Cup's own (`Die1` of its model, squared by `diceFx.CUBES`, grown to 2.3 studs). Filmed offline by `Assets/effects/upgradepod/preview.sh`; VFX.md 88.

#### BossService (executions)

PlanBosses.md has the design. A player any enemy's blow kills while a boss is up is not burst: the boss claims the body
(`CharacterService.Claim`: a revive of them meanwhile is the scene's to answer, and the wipe waits), goes to it, plays
its scene, and settles the ending a little before the clips' trigger; a revive asked for by then is the escape.

- **The body is awake meanwhile.** Killed by the boss's own blow at arm's length, it is first thrown clear (onto floor
  the boss can walk a straight line to); it goes down on its front and crawls away, where `BossesCore.CrawlDistance`
  says it is on both sides. A boss with a snare (`TEnemyExecution.Snare`, the Spider Queen) nets it from where it
  stands and hauls it in on a line instead of going to it.
- Every client plays the scene in `BossController/Execution` on a copy of the body, carried by the rig's `Victim` bone
  from the scene's start. The player being finished watches from before their body, looking back at the boss, then
  through `BossesCore.EXECUTION_SHOTS` on `Client/Utils/cameraPath`; the whole match slows on the scene's beats
  (`BossesCore.EXECUTION_SLOW`, the match's TimeScale through `TimeService.SlowMotion`, so every player sees it).
- Scene cameras are picked from rendered variants first: `Assets/models/Bosses/execution_variants.py` replays the ror
  recording through any camera with the game's shakes (Animations.md section 21).
- `CharacterService.OnCharacterDied` carries the enemy whose blow it was and fires BEFORE the health that downs the body
  is sent, so a listener's word reaches clients first; anything that must run after every listener (the wipe check) is
  deferred. Console: `execute`, then `revive` before the bite.

**A scene's camera sees past what stands in it** (`Client/Utils/clearView`, stepped by the intro and the execution): for
that client only, enemies, other avatars, the arena's smaller pieces and the crater a body was killed in are faded out
of the shot, and the eye comes in front of a wall (`BossesCore.IsViewWall`) or the scene's floor. It writes
`LocalTransparencyModifier`, never `Transparency`, which other code owns. The server picks the place first
(`BossesCore.ShotsBlocked`: an intro's stage, the side a boss stands on for an execution). Effect pieces live outside
`Workspace.Arena` and no query finds them: one big enough to stand in a shot is listed to it the way
`brokenFloor.Standing` lists its slabs. A new scene camera steps a view of its own.

#### CharacterService

ECS health (the Humanoid only mirrors it), regeneration, no auto-respawn, and the InstanceId handshake (announced,
acknowledged by every client, then registered).

- **The hurt window**: after a blow, 0.35 s in which only a harder one lands, for what it is over the hardest so far. A
  crowd costs its hardest blow a window, and a scratch never shields a body from a boss's.
- **Avatars** are loaded by `GlobalServer.Utils.loadCharacter`: R6 from the place's avatar type, on the body equipment
  is cut to. `fitBodyAsync` sets the description's torso and limbs to 0 and keeps the player's own head, **which is
  their face**, on its own round shape, replacing only one that measures bigger than the round head. Never set `Head`
  to 0 for everybody or strip the rest of the description.

#### EnemiesService, AOIService, EnemyAttacksService

- **EnemiesService**: spawn / damage / kill / remove, `DamageMultiple` / `KillMultiple` (one event per volley per
  player), immunity, the stagger, the boss bar. Events go only to the body's AOI subscribers.
- **AOIService**: per-player area-of-interest subscriptions and camera state. A client only ever holds rows and rigs for
  enemies it has been shown.
- **EnemyAttacksService** + **TelegraphCore**: every non-melee enemy attack. The ground warning is the hitbox (a Circle,
  Ring, Cone or Line over its FOOTPRINT: the nav nodes flooded from the floor under its centre through step-sized links,
  so it runs up a stair but never onto a deck over it, off a ledge or through a wall). Both sides flood the same grid,
  so `TelegraphController` draws exactly what hits. The look is `GlobalClient/Utils/floorWarning` (CLAUDE.md: player
  warnings use it too).

#### WeaponService

**WeaponService** + **GunsCore**: guns (`Data/Weapons`; models in `ReplicatedStorage.Models.Guns` from
`Assets/models/Guns`). A gun is a Tool built from its model (`GlobalServer.Utils.buildGunTool`). A second gun in a
loadout tier needs a `Price` above 0 (the free one is the tier's starter). Console: `weapon hold <name>` swaps the
weapon.

- **The shot.** The client sends only its aim point and whether the aim is held (`Weapons.Fire`; held, the cone is
  `GunsCore.SpreadDeg`'s focused one). The server shoots from the character's head with its own seed and spread, tests
  the arena and the enemies' aim shapes (`GunsCore.RayCylinder` over the spatial hash; no rewind yet,
  `GunsCore.Tune.LAG_PAD` instead) and pays one `DamageMultiple` per damage figure. Bullets can go on through bodies
  (`TGun.Pierce`; a body a pellet pulverizes costs it no pierce, `GunsCore.Tune.OVERKILL_PIERCE_KEEP`) and a shot can
  shove survivors (`TGun.Knockback`, `EnemyMovementService.Push`). A trigger pull is a crit now and then
  (`GunsCore.Tune.CRIT_*`: double damage, its flag on `Enemies.DamagedMultiple` / `KilledMultiple`, drawn as
  `enemyImpacts`' Crit and a Crit number).
- **A shot is a line from the head, not the camera's**: the point under the crosshair, shot from the head, climbs over
  the bodies behind or digs into the floor, so every gun's shot is lined up on the client (`GunsCore.LineUp`: still
  into the aimed body, through as many as its pierce allows, past floors and ledges, judged with the server's pad), and
  tracers are the head's line drawn from the muzzle.
- **Client**: `WeaponController` (trigger, tracers, flash, sound, kick; holding a gun, the body faces the aim with the
  cursor free too; the focus while the right mouse button or L2 is held, which everything else reads: Viewmodel.md
  section 9), `BodyPoseController` (every R6 body's sprung lean, legs turned toward the walk, a backwards walk clip when
  backpedalling, an armed body's arms and torso on its aim; others' aim relayed by `Weapons.Aims` from the camera
  sync), `ViewmodelController` (first person; Viewmodel.md is how to add or fix a gun's hold and measure it for the
  back).
- **Moving pieces.** A model's child Models named in `GunsCore.PIECES` each move on a Weld of their own: `Spin` turns
  while the gun fires (and, cold, while its holder focuses: `Client/Utils/gunSpin`, the Starter Minigun), the others
  work on each shot (`Client/Utils/gunAction`: a slide, a bolt, a hammer, a revolver's cylinder, a pump, a
  break-action's barrels, a recoiling barrel), going where the piece's own `Pivot` and `Peak` attachments say, the left
  hand with a piece it holds (`TGun.LeftHandOn`). **Every gun heats**: `gunSpin` raises the emissive mask on the front
  of its barrel the longer it fires.
- A gun whose texture is pixel art at its own size has `ResampleMode = Pixelated` in its model file (its builder
  writes it; every copy is a clone of the model). A model says where its shot leaves and its casing
  with `Muzzle` and `Port` attachments. A new gun model: Models.md section 20 (a pack gun: one entry in
  `GunSources/BlockyPack/guns.py`), 18 and 21 (a new gun in the pack's style), 19 (the hand-painted pack).
- **A skin** is the gun's own record with another model's look (`TGun.Skins`, `GunsCore.Look`; owned and picked per
  player in `TProfile.Loadout.SkinsOwned` and `Skins`, on the weapons screen's skin strip): the Heavy Minigun is the
  Starter Minigun's "Stylized". Its Tool is named `<gun> (<skin>)` so clients find its grips and kit
  (`GunsCore.FromToolName`), and its own `FlashOffset` and `CasingPort` say where its flash sits and its casing leaves.
- **Effects and sounds from data**: `gunFx.KitFor` (VFX.md 46) works a gun's effects out of its data. Every gun's shot
  is its `TGun.Sound` bag under `Sounds.Guns`; a spell plays none of it: its own controller plays its sounds
  (`EyeBookController` and `eyeBookFx`, `Sounds.Guns.EyeBook`). A player's area blow is dealt a little past and ahead of
  what is drawn (the Boombox's `BoomboxCore.Tune.GRACE`, VFX.md 30).
- **Spells and posed tools.** A gun that fires no bullet names its spell (`TGun.Spell`): its shots are dealt by
  `WeaponService/Spells/<name>` (one module a `TGunSpell`, the Eye Book's `Eye`, the Spatula's swing `Smack`), drawn by
  the caster its controller puts in `WeaponController.SpellCasters`; every other gun is data alone. A spell's aim passes
  over a body an eye already up will burst on (`WeaponController`'s `spellPoint`; the balance tool aims the same,
  Balance.md section 3). A tool that poses itself (the book, the Spatula) is drawn in first person by
  `ViewmodelController` through its hold's Poser (`Posers`), never a view of its own (Viewmodel.md sections 4 and 11).
- **Melee.** A melee weapon (Hold "Melee", the Spatula) has a `Tip`, not a Muzzle, and poses itself
  (`SpatulaController`, `ViewmodelController.Posers`); the bodies it kills fly the server's flights through
  `Client/Utils/launches` (Models.md 26, VFX.md 52). Its first person is keyed on the screen on the swing's own clock,
  never the body's pose seen from the eye (the Double Axe's `axeMotion` `VIEW_KEYS`: Viewmodel.md section 20). A pose
  for rigid R6 arms is searched for numerically before it is keyed (`GunSources/DoubleAxe/hold/slam_plan.py`,
  Animations.md 31).
- **Smart area aim** (`AreaAimCore`, the user's, 2026-12-05: "the most smart aim it can be"): every gun with a
  `SplashRadius` but the Boombox and the Eye Book, and Potion Toss, is sent at the body near the crosshair whose burst
  reaches the most bodies, counted where the shot really bursts: a straight one on the first body in its way, a lobbed
  gun's along its own flight (`GunsCore.Lob`: the grenade's and the flask's are all but straight, so one sent over the
  front row burst on it and reached 6 of the 9 it was counted for). The body under the crosshair stays in the burst and
  a spot nearer the aim wins a tie (`tools/lune/areaaim.luau`). A heal never moves off a teammate the crosshair is on.
- **A shot that flies** (`TGun.ProjectileSpeed`, the Rocket Launcher) is dealt where it stops when it gets there, on the
  beat its clients' `gunFx` lands it; a kit with a `Blast` throws what it kills out of it (`Client/Utils/blasts`).
- **A lobbed one** (`TGun.Lob`, the Grenade Launcher) comes down on the aim on an arc `GunsCore.Lob` traces on every
  side with that side's own cast: a body stops it, the arena bounces it once, then it blows (VFX.md 48). Its sounds are
  data: `TGun.FlightSound` rides the shot until it lands and `BlastSound` plays where it lands (`gunFx`), and
  `CycleDelay` times a `CycleSound` whose piece lands at another moment than the pump's.
- **A bolt that sticks** (`TGun.Stick`, the Hand Crossbow) is a shot that flies and joins its shooter's stack in the
  body it stops in; the stack blows a fuse after its first bolt (`CrossbowCore`), every client counting the same bolts
  (`Client/Utils/boltFx`); its seven pieces are posed together by `Client/Utils/crossbowAction` (Animations.md 28).
- **The Flare Gun**: a flying shot with no blast sticks in the body it stops in and is dealt to it. Its Burn mark's
  `Catch` and `Spread` make the fire travel (DebuffsService: lit before the blow, so a body the blow kills passes it
  on, caught by bodies pressed against a burning one each tick, always the same fire with the time it has left), each
  catch and pass told as a `DebuffBurst` of Burn and drawn by `Client/Utils/flareFx`. Its barrel, shell and ring are
  posed by `Client/Utils/flareAction` (Animations.md 43); its sounds are `Client/Utils/flareSounds` on flareFx's hooks
  (flareFx plays none), the shot and its cycle the data's `Sound` and `CycleSound`.
- **A shot that charges** (`TGun.Charge`, the Freeze Ray) fires as its charge ends: WeaponController begins it while the
  trigger is held and the shot is that close to allowed, fizzles it if let go, and tells the server (`Weapons.Charge`, a
  cosmetic relay to `Weapons.Charging`) so everybody draws it; its rate is still `FireInterval`.
- **The Freeze Ray's chill**: drawn as a ray by `Client/Utils/freezeFx` (VFX.md 79), which also draws every chilled body
  as far frozen as it is (the level rides `Debuffed`), its ice case once frozen through, and its shatter: a body killed
  frozen through comes apart (EnemiesController and RangeController ask `freezeFx.IsFrozen`). Its sounds are
  `Client/Utils/freezeSounds` on freezeFx's hooks: the charge rides the gun and is cut where freezeFx ends the charge
  (`OnChargeEnd`: the shot, the fizzle), the shot is the data's `Sound`.
- **The Harpoon Gun** (`TGun.Spell` "Harpoon", the one spell carried in a gun hold; it kicks as a rifle): every body on
  its line takes the shot as the tip reaches it and the first few that live are carried on the shaft
  (`EnemyMovementService.Carry`; every client draws them on it through `Bodies.Drive`) to where it stops, where it
  slams. Every client is told the line's bodies (`Weapons.Harpooned`) and times the flight from `HarpoonCore`
  (`HarpoonController`, `harpoonFx`, the gun's pieces `harpoonAction`, its sounds `harpoonSounds` on harpoonFx's hooks).
  One is out at a time: the trigger (`WeaponController.SpellReady`) and the server both wait for it to be home
  (`HarpoonCore.HomeAfter`). A carried body moves up to `enemiesUpdate`'s `CARRIED_SPEED_CAP` (150), not a walk's 50.
- **The Shark Launcher** (`TGun.Spell` "Shark"): a flight every side traces itself from the shot (`SharkCore.Run` over
  its own arena, from `Weapons.Sharked`'s head and aim): a little up out of the muzzle, slowing, growing as it flies and
  biting harder the bigger it is (`SharkCore.Growth`, `Power`), then one smooth arc down nose first into the ground,
  its nose on the curve's eased heading (`SharkCore.At`: never a pitch in a step), timed by `SharkCore.Flown`. Stopped
  by a wall, its nose goes on into the wall's face (`TRun.WallAt`) and its water bursts off the wall too; its bite is
  still dealt on the floor under it. It bites what it flies through as it gets there, its dive bites and throws a
  shockwave on `SharkCore`'s beat, then it is gone under the ground; its smart aim weighs spots as one that comes down
  on its spot.
- **The Frog Launcher** (`TGun.Spell` "Frog"): the toad hops. The server plans every shot's landings from its bodies
  (`FrogCore.Plan`: four, each on a body it has not landed on, further from its shooter, where the splash reaches the
  most) and tells every client (`Weapons.Frogged`), which draws it onto each body as it draws that body
  (`FrogController`, `frogFx`); the shooter's own leaves on a plan of its own and takes the server's when it comes. The
  launcher's toad, toadstool ram and charge are `Client/Utils/frogAction`; its sounds `frogSounds`, silent until its
  bank ships.
- **The Boulder** (`TGun.Spell` "Boulder"): each throw bigger than the last up to the 8th (`BoulderCore.STAGES`), going
  through its stage's first bodies and bursting in the next. The rock is drawn by `Client/Utils/boulderFx` from the
  model's own pieces (formed out of stones torn from the floor, thrown, burst back into them) with the Gargoyle's kit,
  floating over the open hand on a spring of its own (`boulderMotion`). **A timed press**: the first press that goes
  down while the rock forms is judged by the client (`BoulderCore.Judge`; `WeaponController.Press`, `OnPress`); inside
  the window the rock rushes whole and is thrown `SNAP_SECONDS` later, bigger, its `Weapons.Fire` flag saying so (a
  held trigger never does), and the server judges that throw again from when it took the last (the ping falls out). A
  spell's `Weapons.Shot` flag carries the server's word on it.

#### AbilityService (classes)

**AbilityService** + **AbilitiesCore**: classes (`Data/Classes`, two abilities and an ultimate each, listed from
`Data/Abilities`; everybody is Human until a class is picked, `TProfile.SelectedClass`). The client sends a slot and its
aim (`Abilities.Cast`); cooldowns, the ultimate's meter (kills, never time) and every effect are the server's. Console:
`ult` fills the meter. PlanAbilities.md has each class's design.

- **Kinds**: one module a `TAbilityKind` in `AbilityService/Kinds` and one in `AbilityController/Kinds` (the contracts
  are each folder's `Types.luau`), so any class or a mode dealing abilities at random plays any ability from its data. A
  new behaviour is a new kind, a module on each side, its line in both `KINDS` tables, and its family in
  `GlobalClient/Utils/warmAssets`, which fetches a class's models, clips, kits and sounds as it becomes someone's, and
  every player's guns (a clip played before it is fetched stands still for about a second; PreloadAsync skips a
  SurfaceAppearance and may drop what is not in the scene, so each model also gets a copy put in the scene, parked).
  One that only changes numbers is a data file. A class passive that does something is a kind too
  (`TClassPassive.Kind`, `Passives/` on both sides).
- **The Human's**: a Decoy is a lure (`EnemyMovementService.SetLure`: a target with its own flowfield that bodies in its
  reach prefer to any player); foam holds a body and makes it `Components.Brittle`; the Orbital Cannon lands where
  aimed, then goes after the nearest boss in its reach or the thickest crowd at a capped speed, and overkills what it
  touches. Client: `AbilityController` and its kinds over `Utils/decoyFx`, `foamFx`, `orbitalFx`.
- **A kind that picks a body aimed at** sends the point on the body the crosshair is on (`WeaponController.AimOnBody`,
  through the kind's `AimAt`), never the first body along the head's line (a camera above sees past the one in front:
  Potion Toss).
- **The Minotaur's** (VFX.md 66; numbers in `Shared/Core/BullRushCore`, `GhostAxeCore`, `FrenzyCore`):
  - Bull Rush carries a heap ahead of the charger (`EnemyMovementService.Carry`; every client draws it on the horns
    through `EnemiesController.Drive`) and dumps it with a roar's shockwave (at once, skidding, when pressed again: a
    kind's `Recast`), or slams it against a wall found ahead along its real heading as it closes, a step over the floor
    (`BullRushCore.WallAhead`: a counter is a wall, a stair is not), never once it has stuck. The caster's client
    claims the wall a round trip plus the slam's flight ahead (`BullRushWall`, with its seconds to contact), the server
    grants it when it finds the wall too and says when it lands (`BullRushEnded`'s last value), and the caster's client
    throws the slam so it lands just before its body meets the wall (0.03 s at 0 and 200 ms of ping, measured).
  - The Ghost Axe grows in three jumps and comes down on a second press (a kind's `Recast`; its client asks for the
    press itself after the last jump, `Wants`).
  - Frenzy's body is grown by every client itself (`GlobalClient/Utils/bodyScale`) and it boosts the other abilities
    through the leaf `AbilityService/Empower`, which no kind reads another for; its weapon boost is `TEmpower.Passives`
    (Damage and Area).
- **The Lich's** (VFX.md 67; numbers in `Shared/Core/LichCore`):
  - Every Lich glides instead of walking (`BodyPoseController/Glide`, switched on by the Doom passive's client for every
    body whose Movement look is Glide, the Lich bundle's: a pose only, read off the root's motion; Animations.md 40).
    Its soul fire is the Lich Aura, an aura cosmetic the Lich bundle gives.
  - The Lich Crown floats over the head (a head look the class comes with, `EquipmentWearController/Crown`): it rides
    the root, all in the root's space (the hat point read down the joints, a small trail and lean from the body's eased
    velocity), never a chase through the world, which lagged and snapped. The Lich's kinds and passive call
    `EquipmentWearController.CrownCue`, and every kill's soul flies into it (VFX.md 72).
  - The Doom passive holds a curse on the toughest body near its Lich (`DebuffsService.HoldCurse`: set, never stacked);
    the Doomed are a leaf (`AbilityService/Doomed`). The marked body dies into a pile of bones (two for a Grasp's kill).
  - Corpse Lance's spikes come up out of a crater in the floor over the crowd's heads and dive through their bodies into
    the floor (another crater). It fires from piles of bones only (`AbilityService/Corpses`; where a body merely died is
    not kept: nothing is drawn there) and fills a cast to its least out of the floor round its Lich; each spike is dealt
    as it lands.
  - The Grasp of the Grave's hand is moved by the server and steered as it slides, never turned standing
    (`LichCore.GraspSteer`, shared with its film: a crowd nearer than its palm lands is ploughed past and come back
    round onto in an arc). It hurts and shoves what its forearm ploughs through, topples onto its crowd as it slides on,
    one motion that never stops (`LichCore.GraspSlid`), and pulls what its palm kills under on each client
    (`Client/Utils/sinks`, read by EnemiesController as `blasts` is).
  - Doomsday's two guards rise either side of their Lich, out of the ray's way, then hunt on their own once each is up
    (`LichCore.GuardGoes`; the server moves them: `DoomsdayGuardsMoved`), never into another guard or the burning ray
    nor onto another's crowd while there is another, and strike for it (`LichCore.BLOWS`). They cannot be hurt, flinch
    when an enemy's warned blow lands on them (`doomsdayFx.Struck`) and die one after another at the end
    (`LichCore.GuardEnd`, Animations.md 38).
  - Its ray is aimed by its caster's client (`Wants`, which asks again while it burns): steered as a heavy thing
    (`LichCore.RaySteer`), its far part bending after its near part (`LichCore.RayPoint`); it burns a wall as the Laser
    Cannon's beam does, runs level to the first wall and has no warning on the floor: its charge is its warning
    (`Client/Utils/doomRayFx`: magic circles, a ball filling with streaks, then the Laser Cannon's ribbons). It empowers
    one kind only (`TEmpower.Kinds`).
  - Drawn by `Client/Utils/lichFx` and the modules over it. Its models are rigs of rigid pieces posed by code
    (`lichFx.NewRig`, `lichRigs`: Animations.md 36) but the giant skeleton, one skinned mesh on clips
    (`LichCore.GUARD_CLIPS`); all of them are `Models.Lich` (`Assets/models/Abilities/Lich/build.sh`).
- **The Witch's** (VFX.md 70; numbers in `Shared/Core/WitchCore`):
  - Potion Toss lobs the Healing Potion onto a teammate's chest (or the Witch's own when she aims at her feet, a hurt
    structure under the crosshair, or with none of those a monster near it: players first), following them. Its splash
    heals every player and structure round where it smashes by how near (`WitchCore.SplashHeal`) and burns the monsters
    there; its ribbon rides a carrier that does not tumble.
  - The Cauldron falls, boils, heals its ring (players and structures) and spits monsters out past it.
  - **A body whose Movement look is Broom Ride rides the Broom all the time, drawn only** (the Witch bundle's; a broom
    on the back fought the guns carried there). Her body walks, jumps and is hit as any other, and every client seats it
    astride (`BodyPoseController.Seat`: the thighs lifted on the hips' C0, the walk taken off the legs' Transform) and
    carries it in the broom's hover (`BodyPoseController.SeatOf` = `rideFx.SeatPose`: a lift, a bob, a bank into turns
    and a pitch into climbs about the seat, worked out once a frame for the body and the broom alike, the seated body's
    only lean; an idle of its own and, holding nothing, both hands on the stick through `Aim.Grip`). Its legs and the
    broom still turn toward the walk as legs on foot do; a jump is a hop of the broom.
  - Her steps are hushed (`FootstepsController.Hush`) and **replaced by the broom's own sound**: a hover loop whose
    Volume and PlaybackSpeed follow her speed (silent standing), no cue on a turn (its swoosh was taken out,
    2026-12-09), played by `Kinds/MidnightRide` off `rideFx.Motion` ("the broom has no steps": never a footstep cue).
    A kind's loop (the Cauldron's bubbling, the ride's flight) is `AbilityController/Cues.Loop`, stopped by
    `Cues.FadeOut`, never cut (Sounds.md, the Witch class).
  - Her body going down throws the broom (`rideFx.Throw`: it tumbles, clatters and lies there) and her next body, once
    shown, calls it back (`rideFx.Wear` with the player as its owner, from her class's ultimate kind).
  - Midnight Ride is that broom climbing, flown by its caster's client (`Steer` and the root's climb, steered toward the
    camera's look by `WitchCore.Steer`), and empowers Potion Toss alone. A heal pops the potion's heart over the head
    (`witchFx.Heart`, a BillboardGui of squares).
  - Drawn by `Client/Utils/witchFx` and `potionFx`, `cauldronFx`, `rideFx`; models are `Models.Witch`
    (`Assets/models/Abilities/Witch`, its README).
- **The Gargoyle's** (numbers in `Shared/Core/GargoyleCore`): its statues are a leaf (`AbilityService/Statues`), drawn
  by `Client/Utils/statueFx` over `gargoyleFx`.
  - **Every Gargoyle flies on its worn wings**, drawn only (a stud over the floor, as the Lich glides): a winged `Glide`
    runs one clock for the body and the wings (`BodyPoseController/Wingbeat`, read by `EquipmentWearController/Wings`
    through `WingbeatOf`), switched on by `Passives/StoneHeart`'s client for every body whose Movement look is Wing
    Flight (the Gargoyle bundle's).
  - The wings never stop: the stroke comes forward round the body with the hand folded on its crease, as an upright
    bat's; each joint is on a curve of its own round the beat, the hand and each finger later than the one before, the
    two wings never quite in step and no beat the same as the last.
  - Each beat and change of motion is a `BodyPoseController.GlideCued` cue voiced with the statue's own wing sounds and
    drawn by `Client/Utils/wingsFx`. **A stroke's sound and dust are on its way down**: a cue for the sound, told by its
    attack before the DRAWN wings are fastest (Flap, a hard stroke's Surge), another for what is seen as the stroke ends
    (Gust, read off a stand-in on the arm's own spring: what is drawn lags the clock that drives it by an amount that
    changes), never one cue as the stroke is told to begin, and none while a cast holds the wings (Animations.md 46,
    VFX.md 78).
  - After changing the stroke: `PROBE=1 PROBE_EVERY=0.016 preview_flight.sh back`, then
    `Assets/effects/gargoyle/flight_cues.py` (each cue against the drawn arm) and
    `Assets/models/Equipment/blocky/wings_flight_check.py film` (every drawn pose against the body, arms, legs, floor).
- **The Mandrake's** (numbers in `Shared/Core/BogCore`; VFX.md 82):
  - Its pods are a leaf (`AbilityService/Pods`): each a ward of the field's, so monsters route round and bite it and a
    Witch heals it (`Structures`), spitting thorns dealt where they land, every thorn of a frame one Field.Damage an
    owner and damage, every spit one unreliable `PodsSpat`. Spitter Pod aimed at one of your own feeds it a level (a
    kind's `Price`, the Gold the server charges instead of the slot's own, on both sides).
  - **A pod spits only the way its stalk faces**: the server waits for its turn to a new body (`BogCore.TurnSeconds`)
    and every client turns it on the same timing.
  - **A pod is never destroyed while its level's pool has room**: parked and reused, as enemy rigs are; an overgrown
    look or the ultimate's giant is another parked rig (`Pod<level>Overgrown`, grown once), never a Size, map or glow
    write on a standing one.
  - Drawn by `Client/Utils/podFx` (pooled rigs a level, clips only on the nearest, the stalk's aim and the bulb's rise
    on the bones' rest frames: Animations.md 49); Big Bite by `biteFx` (roots dragging bodies through `Bodies.Drive`,
    the Giant Pod's head as the jaws), both over `bogFx`.
  - The ultimate is the Giant Pod, a model of its own (Animations.md 50): its buds fill balls of sap on the server's
    glob timing (every client works it out, so a ball is full as the word comes) and throw them; the mouth only spits.

#### DefenseService

The wards abilities stand (`TField.PlaceWard`: the Gargoyle's statues, the Mandrake's pods), held and placed on the nav
grid; a ward blocks its nodes and is the barricade field's target, bitten and blasted as a barricade. There are no
placed defenses of their own (no data kind: removed 2026-12-09).

#### EquipmentService (equipment, cosmetics, paint)

**EquipmentService** (global) + **EquipmentCore**: pieces kept for good (`Data/Equipment`, `TProfile.Equipment` by
Name; an `EarlyUnlock` piece is everybody's), one per slot. A match reads what the worn ones add (`StatOf`: max health
in CharacterService, armor on each blow, kill Gold in RoundService, damage in EnemiesService, ability haste in
AbilityService and, for the client's own count, `GlobalClient.Utils.wornEquipment`). **EquipmentDropsService** rolls a
boss's pieces for every player as it dies. **A set** (`TEquipment.Set`, `EquipmentCore.SETS`: the bosses' Tyrant and
Brood) adds its own stats, or ties its pieces' tricks together, once one of its pieces is in every slot. Console:
`gear give <piece|all>` / `gear clear` / `gear cosmetic <cosmetic|all>`.

**Looks** (PlanCosmetics.md). What is drawn is apart from what counts.

- Ten look slots by body place (`EquipmentCore.LOOK_SLOTS`: HEAD and EXTRAS three each, TORSO, LEGS, AURA, MOVEMENT),
  each drawing an owned look of its place (`TLook`: a piece's own look, the Accessory's in an Extra, or a **cosmetic**,
  `Data/Cosmetics`, `TCosmetic.Place`), saved by Name in `TEquipmentSave.Looks`. A slot never set draws the piece it
  follows (`EquipmentCore.FOLLOWS`), so a new player sees what they wear, and equipping a piece puts its look where the
  old piece's was drawn or into an empty slot.
- **A class's own parts are cosmetics owned with the class** (`TCosmetic.Class`: the Minotaur's Horns and Bull Tail, the
  Lich Crown, the Witch Hat, the Spitter Shoulders, given by EquipmentService as a class is owned); **its movement is
  its bundle's** (Glide, Wing Flight with the Stone Wings, Broom Ride: PlanCosmetics.md section 8). Whether a look hides
  the avatar's own accessories is `TCosmetic.OverAccessories`; a class's own part hides none of them
  (`EquipmentCore.Covers`). What a class comes with (`TClass.Looks`, an aura too) goes into empty slots as it is picked
  and leaves as another is, while still on (`EquipmentCore.ChangeClass`).
- **How a body moves is its Movement look** (`EquipmentWearController.MovementOf`, read by the Doom and Stone Heart
  passives' clients and the Midnight Ride kind), and an ability borrows its part for the cast (a Gargoyle with no wings
  is lent them by `WingsCue`, a Witch riding no broom one for the ride; the Lich's crown cues need a crown worn).
- A whole look travels as one `EquipmentCore.TDress` (`PackDress`: a look Id a slot, then each look's paint and ADJUST),
  the locker's every change sent as `Equipment.Dress` and checked by `CanWear`; `Equipment.Looks` answers with what is
  owned, worn, painted and saved as outfits.
- **ADJUST** moves a Head or Extra look (`EquipmentCore.ADJUSTS`, the weld's C0 past its attachment and its size;
  `equipmentPieces.Attach`), saved by look. Up to nine **outfits** (`TEquipmentSave.Outfits`, never the class): one slot
  free, the rest bought one at a time with one developer product (`EProducts.OutfitSlot`,
  `TEquipmentSave.OutfitSlots`, granted by EquipmentService after the dialog closes).
- **An aura is a cosmetic of its own slot** (`TCosmetic.Aura`: the Lich's through `doomFx`, a champion's through
  `championAura`, both put on by `EquipmentWearController`), `TCosmetic.Picture` its card's picture, as it has no model
  (the screen's avatar wears it in the dressing room, `EquipmentWearController.StageAura`; a story's viewport draws no
  particles). A bundle's cosmetic goes on into an empty slot of its place as it is given
  (`EquipmentService.GiveCosmetic`), and a cosmetic added to a bundle reaches those who got it before as they load
  (`ShopService`).

**Paint (the COLORS pass**, `ColorsCore`; Models.md section 63 has each model's slots and calls).

- `TCosmetic.Colors` or a piece's `TEquipment.Colors` names its colour slots, each painted its own colour, any colour or
  **a two-stop gradient** (`ColorsCore.TPaint`: Top, Bottom, Middle, Blend; saved as a code a slot,
  `ColorsCore.Encode`, 9 bytes on the wire), the gradient mixed in OKLab by each pixel's height over its slot's own
  height range.
- **An aura has no texture: each of its slots is one colour family of its kit**, keyed on the family's own colour and
  moved by `fxPaint` (`GlobalClient/Utils/auraPaint`; a colour goes with the family whose hue is nearest; a gradient
  fades the family's particles over their life). A card whose picture is the aura's own colour shows a white copy
  tinted by the first slot (`TCosmetic.PaintPicture`, `Assets/ui/rendered/white_copy.py`: the Lich Aura; the champions'
  emblems stay as they are). **No two auras may differ only in colour** (a player repaints any of them): each has its
  own shapes, motion and beat (`championAura.BEATS`, VFX.md 77), and a new one is filmed beside the rest in one paint.
- A glow keeps its colour (its ramp in the generator's `PAINT_FIXED`) unless the generator says `PAINT_GLOWS` for the
  model (the Rex crystals, the Brood neon and fangs, the soul fire glow in the picked colour); paint_map.py fails on a
  glowing pixel in a slot otherwise.
- **A trick's effects follow its piece's painted glow** (`TEquipment.Glow`, `EquipmentWearController.GlowOf`): the trick
  calls its kit inside the kit's `Painted(color, run)`, which hands out separately pooled copies recoloured by `fxPaint`
  (`ColorsCore.Shift`: only the kit's own colour family moves), so a boss's own effects are never painted; anything a
  kit runs on after a call (rides, waves, delayed beats) keeps the paint it started with. A cosmetic's glow does the
  same through `TCosmetic.Glow` (`EquipmentCore.GlowOf`: the Lich Crown's fire, the Stone Wings' motes). A glow written
  by code (a trick's, the crown's breath, the wings' pulse) looks the handle's appearance up at each write, so a repaint
  carries it on.
- Every client repaints the texture itself (`GlobalClient/Utils/lookPaint`, a SurfaceAppearance on an EditableImage:
  Roblox builds one from nothing else) from the model's paint map (`Utils/paintMaps/<Model>`, every pixel a tone of one
  slot's ramp, written by `Assets/models/Equipment/paint_map.py` from the uploaded texture: run it after every upload of
  a paintable model's texture), so its own colours are exact and a colour is a whole ramp worked out in OKLab
  (`ColorsCore.Ramp`). A new paintable model names its slots in its generator (`PAINT`: a ramp a slot, keyed on the tone
  the slot reads as, never its commonest) with no tone shared between slots.
- A runtime SurfaceAppearance takes only EditableImage content for every map (an asset id or a read-only DataModel copy
  is refused), so a glowing model's emissive mask is loaded once as an editable image (`paint_map.py` records its id)
  and every painting of it shares it; it stays a SurfaceAppearance, the only thing that glows.
- `EquipmentWearController`'s paint pass paints only the nearest looks (16 x the graphics scale, the local player's
  first) at 4x within 40 studs and 2x past it, the rest in their own colours; an outfit card's picture is painted at 1x
  (`lookPaint.THUMB_SCALE`). Needs "Allow Mesh / Image APIs" on in the experience's settings; filmed offline by
  `tools/ree/lookpaint.sh`.

**Drawing worn pieces.** Every client draws everybody's looks (`EquipmentWearController`: accessories in
`Models.Equipment`, a Folder a model, each Handle a MeshPart welded by the attachment it names, which R6 bodies carry;
a piece can be several, one a limb; their model file draws them Pixelated).

- A mesh with a `Pivot` moves on the body (`EquipmentWearController/Joints`: the Rex Legs' tail bones and the Rex
  Skull's jaw, springs the body's motion and the tricks drive, Animations.md 29; its `Brood`: the Spider Legs' six
  two-piece legs, the abdomen and the fangs, each Pivot in its joint's own frame, Animations.md 30; its `Phylactery` and
  `Trophies`: the floating lantern, its lid, skull, fire and chain, and the belt's six skulls, Animations.md 32).
- **A piece that floats off the body rides the root, never the Torso**, and trails it round an arc (where the body is
  and which way it faces on two springs, its lag eased, never clamped): 3 studs out, every clip and lean of the Torso
  and a hard clamp on a run shook it (measured: the second difference of its world position read at the last render
  step). It carries ADJUST's move (`TPiece.Adjust`).
- A tell for "about to fire" never runs on a state shown out of play (a jar drawn full in the lobby trembled all the
  time).

**The lobby's screens for it**: the classes screen's EQUIPMENT tab (pieces, WEARING) and COSMETICS tab, **the locker**
(`EquipmentController/Locker`, PlanCosmetics.md section 4: a rail by body place, one panel with the place's slots,
ITEMS | COLORS | ADJUST, a foot slab, OUTFITS, UNDO | REDO | RANDOM | RESET | FRONT under the avatar, which stays
turned as the hand leaves it there until FRONT), over one stage.

- Every change in the locker is worn on the avatar at once and sent whole; a paint past a look's own colours without
  the pass is tried on, never sent, and the foot sells the pass.
- The stage and the classes page each dress a bare copy of the avatar through `Lobby/Client/Utils/classAvatar` (a
  class's size, then `PutOn` a dress, `Move` its movement), so a change on one page shows on the other: a stage never
  copies the live body's worn pieces, which a screen opened before the change kept. Another class shown on CLASSES
  wears the look with what it comes with put on.
- **The copy stands in the dressing room** (`Lobby/Client/Utils/dressingRoom`, Maps.md section 12): while the classes
  screen is up the camera is taken behind a cut into a room only that client has, far from the plaza, and the page on
  show stands its copy on the pedestal (`avatarTurntable.BuildInRoom`); the player's body stays where it stood. On
  COSMETICS the camera eases over so the avatar stands between the rail and the panel (`dressingRoom.SetCenter`). The
  room is lit in the shown thing's rarity; the avatar drops in as it comes up and hops on in a puff when another class
  replaces it or a whole look changes (UNDO, RANDOM, an outfit). A place without the room (a story) draws the copy in a
  ViewportFrame.
- Every tab stands one rig, the equipment page's copy of the class worn, kept for the whole visit
  (`EquipmentController.StageCopy`), so a tab change moves nothing; only another class shown on CLASSES gets a copy of
  its own, stepping on in a puff (`dressingRoom.Stand`), the one off the disc waiting on it hidden (`hiddenBodies`).

### Enemies and navigation

The rules are in CLAUDE.md; this is the detail behind them.

- **The rig** (`TData.TEnemyModel`, Models.md section 7): bones `Root` > `Torso` > `Head` > `Hair` / arms / legs; clips
  are a shared set named by `TEnemy.AnimationSet`. A fade asked of `EnemiesController` becomes an inertial blend, and
  every one-shot is watched to its end. The rig scripts (`tools/rig/`) still paint the anime zombie: the stud look is a
  new paint pass.
- **Parking rigs** (`EnemiesController`'s `retireRig`): in the scene the crowd's skinned meshes are drawn as shared
  FastClusters, and destroying one rig or parenting a new one rebuilds its cluster (measured 2026-12-07, 60 rigs:
  ~4.6 ms a destroy, 3-4 rebuilds a new rig), where parking it (Root far away, clips stopped at once, bones at rest,
  Highlight resting) and taking it back for the next body of its type rebuilt nothing. A parked rig keeps its
  Highlight, so it holds one of the 255 slots and is the first to give way (`evictParked`). Bosses, bodies on leg IK and
  egg sacs are destroyed as before. A mesh write's rebuild stays above 0 too: the arrival's fade paid it every frame
  (Plan.md has the climb out of the ground that replaces it).
- **Corpses**: a kill ragdolls (`GlobalClient/Utils/ragdoll`, which the lobby range's dummies use too), colliding with
  the floor only (raycasts at `Workspace.Arena`), then sinks and is destroyed; `MAX_CORPSES` caps them. A corpse keeps
  its own Highlight, the kill's flash fading into ash (`stepCorpseHighlight`), the first to give way at the cap: a rig's
  texture is a `TextureID`, so nothing else can tint it. An **overkill** (a blow worth 4x max health, decided by
  `EnemiesService`) bursts instead, its head thrown highest (`enemyImpacts`' `throwHead`).
- **A boss under fire** (VFX.md 41): no flinch, no last-few outline and only a faint tint a blow; each bullet's light
  and sound land where it goes in (`EnemyImpacts.EmitBossHit`, from the client's own bullets), and the body reacts at
  each quarter of its health (`BossController.hurt`) and falls in slow motion (`TimeService.SlowMotion`).
- **Boss turns** (2026-11-28, spinning "looks pretty cheap"): it goes the way it faces (`enemiesUpdate`, never crabbing
  down the field's way with its face lagging), and a turn of 50 degrees or more where it stands is stepped on its turn
  clips (`BossesCore.TURNS`, `BossService.beginSpotTurn`, `EBossMoves.Turn`), Root yawed along the clip's own curve on
  both sides; the side is picked by room for its head and tail (`turnWay`). A turn on the spot is smooth: a skid's
  judder (ChargeTurn) is not a model for it. Animations.md section 16.
- **Boss warnings, measured**: a 22 stud/s player reacting in 0.3 s with 0.1 s of ping clears the worst spot near death,
  and one standing or strafing on is hit (a move that cannot catch either leads its target: `TEnemyAttack.Lead`).
  Wind-ups never go faster than `TEnemyBoss.WindupTempoMin`; the late fight grows by cooldowns. A run's warning is drawn
  as far and wide as it hits. One exception, the user's: the web the Spider Queen throws from her line is in the air by
  its distance (`BossesCore.WebDelay`), so a player standing near her has next to no warning; still measured, per
  distance (`tools/lune/boss.luau`). PlanBosses.md, "Every warning is a dodge", has the method and the T-Rex's numbers.
- **The nav grid** (`ArenaCore`): bakes `Workspace.Arena` by raycasting once per match into up to 4 floors per 2-stud
  cell (decks, bridges and the ground under them), then links floors (step up 2.5, drop 8, no corner cutting). A floor
  too high to step onto below head height is a wall. `Blockers`, `Caps` and any part players cannot collide with are
  not floor.
- **NavService** floods one flowfield per living character plus one for all barricades (Dial's algorithm, at most one
  flood a frame). "Nearest" is path cost, so a player on a deck reached by stairs is as far as the stairs make them.
  `enemiesUpdate` steers down the field, refuses any step onto no standable floor, and goes straight when point-blank on
  the same level.
- **The stream**: `Enemies.Positions` carries an `EnemyPacker` buffer, reliable and whole (an unreliable event's
  ~1,000-byte payload limit would force chunking): a 9-byte absolute record or a 6-byte delta from the last position
  sent, at most 2,299 bytes at 255. Both ends keep that last position per id (the server's per-player `sentQ` in
  `AOIService`, the client's `netBase`), written only by the stream; a body with no send time (`sentAt`) goes absolute.
  Bodies far from a player's camera are sent less often (every tick within 160 studs, the farthest a client animates,
  0.15 s to 240, 0.35 s past it), bosses always every tick (`OutEveryTick`).
- **Animating**: within an animation distance and the nearest `maxAnimated` of those (the radius shrinks past the cap);
  the rest hold their mesh's rest pose (`holdStill` blends them out) and play no attack clip; one past the distance is
  drawn on each packet's spot and skipped between packets. Bosses and driven bodies always animate and are seen to 400
  studs. Every playing track is Animator work each frame (218 bodies, 420 tracks: 0.34 ms on a PC, ~20x on a phone).
- **A body with no packet for a second is parked and every clip on it stopped**, unless the client is driving it
  (`EnemiesController.Drive`). A boss the server takes out of the stream for a move (`Tags.Submerged`: under the floor,
  in the air) gets no packet meanwhile, so its driver holds it where the move ends until the stream is back (the
  Spider's `LAND_HOLD`): let go on the landing, a leap of a second or more lost its landing clip.

### What a client draws (graphics quality)

- **Worn pieces, class marks and the lobby's back gun are drawn outside the character** (`GlobalClient/Utils/wornLooks`:
  welded to the body, in `Workspace.WornLooks`), and so is a held Tool's model (`wornLooks.Hold`, in
  `Workspace.HeldLooks`, on the Handle's Welds; the Tool and Handle stay in the hand).
  - Anything that hides, fades or copies a body covers `wornLooks.Parts` too. A scene keeping a body out of view while a
    copy stands in for it calls `GlobalClient/Utils/hiddenBodies` (everything welded to it, its emitters and lights
    switched off, `fxBudget` throwing nothing off it, no glide cues), and `copyCharacter` puts the worn ones back in a
    copy as its "Equipment" folder.
  - Anything that looks into a held Tool asks `wornLooks.ModelOf`, `ToolDescendants` or `CloneTool`, never `tool.Model`
    or `tool:Clone()`, and never puts the model back in the Tool to do it (the PlayerModule then shows it, undoing first
    person's hiding; `WithToolsIn` is the one way, for a `ScaleTo`).
  - First person's Humanoid holds only its arms (`Arms`), beside the gun. A ViewportFrame rebuilds on any glow write, in
    a Humanoid's model or not (cheaper outside). Models.md section 64 is where each kind of model lives and why;
    performance/17 the numbers.
- **A thing of many parts rides one part of it** (a rock of 38 pieces): every piece on a Weld to its heart, its C0
  written only when its place in the thing changes, and only the heart placed each frame (on a held tool's Handle, or
  anchored and moved in flight). A whole Boulder costs one write a frame where it cost 38 (`boulderFx`'s `setOffset`); a
  piece let go is anchored where its heart and offset put it. A piece made anchored never follows its Weld: unanchor it
  when it is taken for a hold.
- **Bursts**: VFX.md section 5 has `fxBudget`'s numbers. A boss kit throws its templates through
  `Client/Utils/kitLayers` (`Place`: a fresh copy a burst a frame; never keep what it returns); anything else that can
  throw one template from two places in a frame takes its copies in turn (`gunFx`, `enemyImpacts`). Four feet landing
  together ticked under one burst (2026-11-27).

### The lobby

- **LobbyService**: pads under `Workspace.Lobby.Pads`, numbered by name order. The first player on an empty pad (walked
  on, or put there by PLAY) is its host and picks size, map and access in the party menu; the rest join until it is
  full, when the countdown drops to `PadsCore.FULL_COUNTDOWN_SECONDS`. A player on a pad is anchored there until EXIT.
  The pads' rim and glow are built on each client (`LobbyController/PadArt`).

#### The leaderboards

`LeaderboardService` (global), `LeaderboardController`, `LeaderboardsCore`. MOST KILLS and HIGHEST WAVE, each ALL TIME,
WEEKLY and DAILY, one OrderedDataStore a board and period (Studio writes its own); MOST KILLS is the most own kills in
one run, never a total.

- The Game place posts a run's kills as they land and the wave a player who started the run reached as it is saved
  (`MatchService`), written every minute, on leaving and on close; the lobby posts the all-time figures from the profile
  (the best run's kills and the best wave of its records) as it loads. The lobby reads one board every 15 s in turn
  (GetSortedAsync is 5 a minute and 2 a player) and sends it only when it changed.
- Drawn in the LEADERBOARDS room on its boards, title bands and plinths (Maps.md section 11, UI.md "the leaderboards").
- Each board's #1 of all time is a statue of their own avatar the server builds (`LeaderboardService/Statues`: R15 with
  its layered clothing, never the match's R6 body; built on a client it lost its clothes), posed by every client on its
  board's keyed loop in its board's aura (`LeaderboardController/Pose` and `Aura`, Animations.md 45, VFX.md 77) under
  its board's crown (`LeaderboardController/Crown`: `make_champion.py`'s crowns, uploaded as equipment,
  `Models.Equipment.ChampionCrown<Kills|Wave|Both>`). A player #1 of all time on both boards also stands in the room's
  middle (`Boards.Both`: the server stands it, every client reads its plaque off both boards) in the purple crown and
  aura, on its own nonchalant loop.
- **A board's #1 wears its crown and its aura** (a head cosmetic and an aura cosmetic with `TCosmetic.Leaderboard`: the
  red Kills Crown and Kills Aura for any MOST KILLS board, the blue Wave ones for any HIGHEST WAVE one, the purple Grand
  ones for one of each at once). The lobby gives both as it reads them #1 (`EquipmentService.HoldCosmetic`, each worn as
  it is new, the crown's receipt played by `ShopController` off `Leaderboards.Crowned`) and takes both back, the slot's
  look left empty, once its boards say otherwise and `LeaderboardsCore.CROWN_HOLD_SECONDS` (a day) have passed since a
  lobby last saw them #1 (`TEquipmentSave.CosmeticsHeldUntil`). A champion's aura is drawn by
  `GlobalClient/Utils/championAura` in both places (fed by `EquipmentWearController`; the kit `Effects.LeaderboardFx` is
  in every place). Console: `crown kills|wave|clear`.

#### The range

**The range's dummies are the match's zombies** (2026-12-04, the user: a grab "works bad, probably because those
zombies are not really skinned meshes"): each is drawn as the stand-in monster's skinned rig (`RangeController/Rigs`:
`RangeCore.STAND_IN`'s model and clips, Idle while the range is drawn, its Attack for a biter's swing), each on the
place's `Stand` (all a `Range.Targets` model holds: the old part zombies were taken out on 2026-12-07, as raycasts at
the lobby took their green for debris), shot by the stand-in's own shape. A kill ragdolls with a match corpse's numbers
(`GlobalClient/Utils/ragdoll`), the dummy dropping back onto its stand as a match zombie arrives.

- A trick that works on bodies is tried there as it plays in a match.
- The dummies have the stand-in's health (`RangeCore.HEALTH`, 33): every gun past tier 1 kills one a shot, so anything
  that builds over several hits (a chill to frozen through, a shock to its strike) never shows there; judge those in a
  film on the data's numbers or in a match.
- The rigs face their own +Z (as `EnemiesController`'s `buildTarget` has it) and their Idle keys Root: placed by their
  feet's frame, turned half round, and a fall starts from the frame last placed, never Root's Transform.

#### The SHOP's theatre

`TheatreController`, Maps.md section 14. The SHOP room is a glass case where a featured offer this player does not own
plays its scene in the world, with the game's own effects, sounds and zombies, all coming in through hatches in its
ceiling (a class bundle's through the shop card's own scene code, `Show.InWorld` on a scene of its own for the case
that ends as the card's does; the Shark Launcher's `TheatreController/SharkShow`).

- Its three surfaces (`TheatreController/Screens`: the marquee and the back wall's niche on the offer's own card face,
  and the hologram on the glass) switch, buy and turn the sound on, which is off until asked: every theatre sound goes
  through its `isHeard`, the shark's through `SharkShow.SetHeard`.
- The glass frosts between shows; a show runs only while the camera is near (nothing of it runs while a screen's show
  room has the camera), and what it throws (bricks, corpses) stays behind the glass (`thrownPieces.Rooms`, `Zombies`'
  `TKit.Room`), its bricks landing silent while the sound is off (`thrownPieces.TRoom.IsHushed`).
- A beat's effects-module callback is routed by its negative caster id (`Show/Routes`) and never reaches the lobby
  kinds' own handlers (their sounds and shakes).

#### The offer card

**A gun or class Gems do not buy opens its offer card** (`ShopController.ShowOffer` / `ShowPlus`,
`ShopController/Popup`: the shop's own card for its bundle, or the Plus card of a gun Roblox Plus members claim free,
`TGun.IsPlus`), over the screen up, with its price under it and EXIT going back one step: UI.md, "The offer card". Plus
membership is `Player.HasRobloxSubscription` (ShopService, `Shop.Plus`), never `MembershipType`.

#### MISSIONS

The quests on screen (`QuestsCore`; UI.md, "Kill All The Monsters: MISSIONS") are paid, never claimed: a mission pays its `Prizes`
(`PrizesCore`, through `GlobalServer/Utils/prizes`, which every payer uses) the moment it finishes in a match
(`QuestProgressService`), and the match's notice stamps it (`HudController/QuestToast`). The lobby's screen
(`QuestsController`) replays each board from what its player last saw (`TQuestBoard.Seen`, written by `Quests.Seen` once
the replay has played): bars fill, missions finished since are stamped (`UI/Stamp`, the daily rewards' CLAIMED too)
and their Gems and XP fly into the counter and the level plate, both held back from the HUD from the moment the lobby
learns of them until they land. A list of prizes on screen is `UI/PrizeParts`, a count toward a goal `UI/SegmentBar`.

#### The free rewards

`FreeRewardsCore`, `FreeRewardsService`, `FreeRewardsController`. Like, favorite, notifications and the group each pay
Gems once, and all four the SCAR, which no other way gives (`TGun.IsFreeReward`: its weapons slab reads FREE REWARD
and opens the screen).

- Roblox lets a game check only the group (on the server, from a fresh list of groups: `IsInGroupAsync` keeps its first
  answer). The like is done as other games do it: its first press is written down (`FreeRewardsCore.LIKE_ASKED_KEY`)
  and its claim opens only in a later visit (leave, like, come back); the favorite and notifications are Roblox's own
  prompts answering on the client.
- Opened by the plaza's gift (`Workspace.Lobby.Map.Extra.FreeRewards`, a pressed prompt, built by
  `tools/lobby/free_rewards_pad.luau` in the lobby and the AFK place) through `swapTo`. The gift is
  `Assets/models/Lobby/FreeRewards/Gift.bbmodel` (`make_gift.py`; `export.py`, `to_fbx.py`, `upload.py` beside it, the
  Witch's chain), a MeshPart a piece: the controller turns and bobs it and, while the screen is up, opens it in the
  generator's `OPEN` pose (a Blockbench turn is about X first). Story: `tools/uimatt/FreeRewards.story.luau`, renders
  `Assets/ui/freerewards/preview/`.

### The AFK world (AFK place)

The lobby's code in a place of its own (`AfkCore.IsAfkWorld`), so everything the lobby has works there: the range's
guns, abilities and dummies, every screen, the pads, the player list and head tags.

- Only there: `AfkService` pays every player with a loaded profile Gems and XP each interval (`AfkCore.DEFAULTS`, the
  live `Afk` config key; Premium doubles the Gems), and `AfkController` draws the AFK panel under the HUD's top row
  (`Panel`: the session's clock and totals, a bar to the next payout, LOBBY) and flies each payout into the HUD's Gems
  counter and level plate as a code's do (held back by `HeldGems` / `HeldXp`, which `LobbyController` adds in).
- A client with no input for `AfkCore.REJOIN_IDLE_SECONDS` (19 minutes: Roblox kicks at 20) asks `Afk.Rejoin`, and the
  server moves it to another server of the AFK world with the session's time and totals in its teleport data (display
  only, capped).
- The plaza's AFK keeper (`Workspace.Lobby.Map.Extra.AFKWorld`, its Custom-style prompt `Travel`, its words set in each
  place) takes a player there from the lobby and back; its prompt is drawn in the house look by `PromptController`.
- Results are never shown there (no elevator: `ResultsService` leaves the run for the lobby).
- Its map is its own (Maps.md section 10): made by `tools/afk/layout.py` from a copy of the lobby's kept in
  `ServerStorage.AfkWorldSource`, the pads standing round the plaza with their ships, invisible walls round it all; lit
  as the lobby is. The beds left in the air float on a force (`AfkController/Levitation`: a client-only bob on the
  server's clock over a field of light).
- The panel's story is `tools/uimatt/Afk.story.luau`, its renders `Assets/ui/afk/preview/`.

### UI and the top bar

- **The shared screen parts** (UI.md, "One look, one gesture"): `UI/ScreenMotion` opens and shuts every screen (panels
  drop in top to bottom, titles slide in from the left, a panel's content one short wave of rows, grids a diagonal
  wave, EXIT with the first panel, everything lifting out together); `UI/TabBar` is every tab bar (the daily screen's
  header is the model); `UI/Heading` the rules, window / panel / section titles and gold info words; `UI/DetailParts` a
  details panel's ?, cost block, SHOW / HIDE and slab words; `UI/StatParts` every stat (a row over a level bar, a bonus
  on its band, a stat that levels through `LevelRow`).
- **Phones**: a touch reaches `UserInputService` unprocessed even over a button (`TouchPassController` passes it
  through), so a world listener checks for a button at the point first. Below 1080 a frame edge snapped on its own
  (rules gone under the party screen's titles, a Gems tile's edge 2 px on one side and 0 on another, 2026-11-30): hence
  `Components.Border` and `Hairline`.
- **A class bundle's show on the shop's hero card** (`ShopController/Stage/Show`) is one scene run live in a
  ViewportFrame (the game's look, free: of the effects only their parts, laid by each kind's own exported code into the
  viewport's world, or for a class whose look is mostly parts by fresh copies of its own effects modules pointed at the
  viewport, `LichCard`, `GargoyleCard`, `BogCard`, `WitchCard`), filmed offline with the effects for a video (2,000
  Robux an upload: not the default); the same beats play in the SHOP theatre's case (`<Class>Case.luau`). UI.md, "the
  shop's bundle shows", has the order of work, the user's rules (the game's own pieces, measured frame by frame before
  showing, subjects on the picture's side, an animated ending, **no zombie ever standing waiting**, crowds staged by
  when their blow lands, one hit-stop a blow, smoothness measured with `smooth.py`, staging faults with `staging.py`: a
  hero never idle while its summons work, every summon with its own crowd, no crowd walking off) and the engine facts;
  `Assets/ui/shop/show/README.md` the tools.
- **TopbarPlus** (`GlobalShared.TopbarPlus`) is vendored v3 with local changes (Butler instead of Janitor, a `PixelSkin`
  feature, its own pad feature off): update it by hand, never from Wally.
- **The controller** (UI.md, "Kill All The Monsters: controller support"): `GamepadController` owns the pad's selection,
  B / LB-RB stacks, menus, rumble and the key stickers; `UI/PadMarker` draws the selection as the UI's own brackets made
  thick, replacing the button's set. A new window is one `GamepadController.Screen` call (where the selection lands, B,
  its tabs, its own pad keys); a new button a pad should reach needs nothing if it uses `Hand.Track`. A window whose
  every other button has a key is walked in its list alone (`List`), and key pictures stay inside their panel.
  `CanvasPosition` is screen px under a UIScale: read and write it through `Scrollbar.Units`.

## Before Calling It Done

### Studio, playtests and probes

CLAUDE.md keeps the short rules; this is the lore behind them.

- **Driving Studio**: through its built-in MCP server (`Roblox_Studio`: `studio-mcp` in `~/.local/bin` runs Studio's own
  `StudioMCP.exe` under system Wine). Scripts use `tools/studio_mcp.py` (`Studio(place_id)`,
  `.luau(code, "Edit" | "Server" | "Client")`) and, for asset downloads and uploads, its Open Cloud calls with
  `ROBLOX_OPEN_CLOUD_KEY` from `.env`. Several Studios can be connected at once (this game's Lobby and Game, the old
  places), all possibly titled "Place1": `list_roblox_studios` names each with its `(placeId: N)`, and every call takes
  that Studio's `studio_id`. **An effects snippet** (`Assets/effects/*/*_effects.luau`, which builds templates under
  `ReplicatedStorage.Effects`) goes in through it, never pasted into the command bar by the user:
  `python3 tools/studio_mcp.py run game|lobby <snippet> ... --save` runs each in that place's Edit DataModel and saves.
- **Playtests** start and stop with `start_stop_play`; check `get_studio_state` after a start before trusting it. A stop
  can run past the tool's two minutes and answer "Request timeout" having stopped (2026-12-07): read `get_studio_state`
  before stopping again. A console command a probe runs in the first seconds can do nothing without an error (`boss`
  before the run is ready): do it from the server with `execute_luau` on the `Server` (Animations.md section 19), read
  its result and retry. Seen under the old daemon and not yet rechecked with the built-in server: no playtest started
  while Studio was minimized, and on a hidden desktop pictures failed (`studio-shot` says "not on screen"): ask the user
  to bring Studio up. The windows are titled "Kill All The Monsters - Roblox Studio" (the lobby) and "Game - Roblox
  Studio".
- **Rojo** can stop syncing without a word, and each place has its own `rojo serve` (`pgrep -a rojo`: on 2026-11-29 only
  the lobby's ran, and the Game place's Studio was a day stale): before a playtest that checks a change, look for a line
  of it in Studio (`script_grep`), and push the files with
  `performance/optimization-2026-11-26/harness/studio_sync.py <repo files>` (compares with disk; edit mode only).
- **A pad that reaches the scripts but never moves or jumps the body** = `StarterPlayer.CreateDefaultPlayerModule` left
  on in the saved place (Roblox injects its own PlayerModule beside ours; Rojo did not apply the project's false). Only
  a client probe can read it; the user turns it off and saves.
- **Playing input** (`user_keyboard_input`, `user_mouse_input`; recheck this list): press and release by KeyCode name,
  pad keys included (`ButtonR2` is the trigger, `ButtonL2` the aim, `Four` the range's fourth gun), except the ones
  Roblox keeps for its menus: `ButtonA`, `ButtonB` and the d-pad answer "permanently bound to a CoreGUI core action"
  (`ButtonL1` / `ButtonR1` open the lobby's screens). A simulated click is pressed and let go inside one frame, too
  short to fire a shot but enough for a button's `Activated`. A touch cannot be played: touch is judged on a phone. A
  `keyDown` with no `keyUp` in the same call holds a key across later calls (the trigger held while a probe reads).
- **To hold a gun in the lobby**: from the server, put the root at a booth (`RangeCore.BOOTHS[1]`,
  `CFrame.lookAlong(Vector3.new(48.5, 3, -20.5), Vector3.xAxis)`), wait two seconds for the range to hand the loadout
  over, then tap a slot key. Read the client with a probe that prints on change (Viewmodel.md section 9).
- **When simulated input does not arrive** (2026-11-29: nothing reached the game all evening, no error), have the probe
  do what the input does: `RangeController.Try(gunId, look)` takes a gun at the range,
  `WeaponController.IsTouchTriggerDown = true` holds the trigger, `GuiService.SelectedObject = <a card>` picks a card as
  the pad's selection does, and a button's request is sent through the network module required by its `StarterPlayer`
  path. From `execute_luau` the controllers are a copy, so the request is what works:
  `Network.Client.Range.Try.Fire(gunId, 0)` stood the body at a booth with that gun (2026-12-03). Say that the press
  itself was not made.
- **Probe placement**: a throwaway probe goes in `StarterPlayer.StarterPlayerScripts` and is deleted once its output has
  appeared (deleted straight after the playtest starts, it is gone before the playtest copies the place and never
  runs). One needing `Network` requires it by the `StarterPlayer` path the game uses, and a controller by the
  `PlayerScripts` path, or it gets a second copy. One requiring a client module waits for
  `PlayerScripts:WaitForChild("GlobalClient")` first: a module loaded early can fail to find `GlobalClient`, the failed
  load is cached, and the controllers requiring it fail too.
- **`execute_luau` gets its own copy of every module it requires**, whatever the path: the game's own step never reaches
  it (lightningFx's strands drew and never aged, 2026-12-03), so such a probe drives that copy itself. Its `_G` is not
  the game's either. A server probe that must read or wrap the game's own modules (a profile, a service's function) is a
  `Script` parented into `ServerScriptService` of the running playtest with its `Source` set (it requires the same
  copies), triggered from `execute_luau` through a BindableEvent in `ServerStorage`, printing tagged lines; it lives
  only in the playtest. Instance reads and network fires work from `execute_luau` as they are. `execute_luau` runs on
  Studio's main thread and freezes it until it yields: keep waits short and yield (`task.wait()`) in long work.
- **A probe reads the world mid-frame**: a body's parts are moved in the simulation step (an arm posed at
  PreSimulation), bones and effects in PreRender, and a probe's `task.wait` resumes after both, so it pairs this frame's
  parts with last frame's bones, a pair never drawn (2026-12-03: it put a whip's lash 4.8 studs under a floor it never
  went through). Read what is drawn: a part's CFrame recorded at PreRender, composed with the bones' `CFrame *
  Transform` read at Heartbeat (Animations.md 27).
- **A probe that keeps a maximum counts what came before it**: one that tracked the hottest glow across a gun swap read
  18 where the heat rule gave 12 (2026-11-29). Count the cause too (shots, off `WeaponController.FiredAt`) and read the
  value at named moments, before trusting or doubting the game.
- **Printing**: a probe prints on change, with a cap, never every frame (one line every 0.2 s filled a whole output
  read). A cap is spent by whatever prints first (60 lines ran out on the hover's own beats as the keys it watched
  arrived, 2026-12-07): cap high and filter in the reader, or count only the events asked about. `get_console_output`
  has no cursor, so tag a probe's lines and keep only the new ones; read them back whole, filtered and counted, with
  `execute_luau` on the `Client`: `LogService:GetLogHistory()` (each entry's `message` and `messageType`: count the
  errors in the same call). An error thrown every frame fills the output: stop the playtest at the first one. A probe
  wraps its read in `pcall` and stops at its first failure (one that read `SurfaceAppearance.ColorMap`, "lacking
  capability Plugin", threw 543 times in a few seconds).
- **Pictures**: `studio-shot` needs the Studio window on a visible desktop; when it is not, render the clip and the
  camera offline and say it was not seen. The MCP's `screen_capture` of a running playtest has drawn the UI over a black
  world (2026-12-03): judge the look offline then.
- **A probe script that reads or kills bodies builds its jecs query each time** (or `:cached()`): an uncached query
  object is spent after its first loop, and a fight test's kill loop killed 6 bodies in 2,400 frames (2026-12-07).
- **A server probe of the fight** (2026-11-27): a hand of cards owed holds the match's time (`TimeCore.IsPaused`), and
  `EnemiesService.ClearAll` clears the open waves, so the rounds run on and deal more hands: `RoundService.Stop()`,
  `UpgradesService.ResetRun()`, then spawn. Log blows by wrapping `CharacterService.Damage` (health before and after: a
  blow the hurt window took reads 0). A blow dealt before the run begins leaves its window on the old clock
  (`TimeCore.Reset` starts it again at 0): test once `RoundService.Round` is 1 or more.
- **Tricks**: in the lobby they play only inside the range (`RangeCore.IsInside`), the console's too: stand the body at
  a booth first; the range's lane dummies all stand 27 studs or more from a booth. A piece put on through the client's
  `Equipment.Equip` can still be drawn as something else: what is drawn is the look slots' (`TEquipmentSave.Looks`), and
  other sessions' playtests save their own looks to the same Studio profile. Read them from the profile first and dress
  the slot through `Equipment.Dress` (2026-12-04: the Phylactery "worn" and nothing drawn, twice).
- **The test profile is shared**: another session's playtest can leave its class picked (`SelectedClass` is saved as
  the playtest closes). Before measuring a class's look, read `EquipmentWearController.ClassOf` in the probe
  (2026-12-05: a Witch's legs measured as the Lich's glide); to switch it, a server Script in the playtest sets it
  through `DatabaseService.Update` and `ClassesService.SyncEquipped`, and the sessions are told.
- **Other sessions use the same Studio** (2026-11-27: a balance session's probe had stubbed `CharacterService.Kill` in
  the playtest this one was reading, and two runs did nothing with no error). Before a playtest or a live probe,
  `get_studio_state`: one already running is somebody else's, so wait. A `_G` value gone or a small `time()` between two
  calls means the server was restarted under you: stop, do not install the probe again over their run. A playtest that
  behaves as the code cannot: `ListAgents`, ask, and start a fresh one. Tell the busy sessions on this repo
  (`ListAgents`, `SendMessage`) what you patch, wrap a function and call through instead of stubbing it, and stop the
  playtest you started. Never rewrite a whole file another session is in, and never push files it is editing.
- **Saving**: what the Studio MCP creates or sets in a place (an Animation and its id, a model, effect templates) is
  saved without asking (`save_place`: a new place version, never a publish) once the change is in; Studio refuses
  during a playtest (`Busy`), so stop the one you started first. Keep it re-creatable by a script (the Spider's
  `Assets/models/Bosses/Spider/anim/place_build.py clips` for the executions' clips) and say which places were saved.
  The Studio connected at the end of a task may not be the one it started on: `list_roblox_studios` again before a last
  playtest.
