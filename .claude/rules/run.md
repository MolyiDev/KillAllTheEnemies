---
paths:
  - "src/Game/**"
  - "PlanEvents.md"
  - "PlanMissions.md"
  - "PlanRelics.md"
  - "PlanTutorial.md"
---

# The run (Game place): who owns what

Who owns what (Architecture.md, The run, has each one's detail):

- **PodService** + **PodCore** (the drop pods: everybody comes down in a pod of their own as a run starts, and at
  the rest after a boss a pod falls for each player, before the stall where the map keeps places (`arenaMap.PlaceOf`), else by them; **sitting in it is extracting, leaving it is the run going on**,
  never a button: `RestService` asks, `PodController` draws; PlanTutorial.md 4b). **Somebody in a pod runs the rest's clock even through the host's PAUSE**, which holds it again once every
  pod is empty (`tools/lune/restclock.luau`). **Nobody is ever put in a seat**: EXTRACT's body walks to the ramp by its own client
  (`PodController/WalkIn`; GET OUT is up from its first step and only stops it there), the server holds it once it is there, and its copy goes on from its place, pose and stride
  (`tools/ree/podwalk.sh`). Every body in a pod is a copy
  playing a `podClips` clip with its root held in the seat (`PodController/Riders`); the pod is `dropPodRig`
  (global, the lobby's too) moved by `dropPodShow`.
- **MatchService** (arrival, setup, the wipe, revives; **the opening plays for whoever is in, with everybody's body in it, and the first wave waits for all**: Architecture.md), **RoundService** + **RoundCore** (waves, the boss, rewards paid
  once per clear, kill Gold: **shared out in a squad, never made**, `Utils/squadShare`), **BossService** (executions: a player killed while a boss is up is finished in a scene
  every client plays; PlanBosses.md). A scene camera sees past what stands in it (`Client/Utils/clearView`, which
  writes `LocalTransparencyModifier`, never `Transparency`); a new scene camera steps a view of its own.
- **newcomers** (`Server/Utils`) + **NewcomerCore**: a player's first 3 real runs have softer waves 3 to 9 paying the same Gold and one free revive a run, of the whole squad, once nobody stands (Balance.md 9). A new blow on a player goes through
  `CharacterService.Damage`, where it is softened, and what ends a run asks `checkWiped`, never `endMatch`.
- **DeepService** + **DeepCore** (Architecture.md, DeepService): the map after wave 20 for who stays, on the Spider Cave and the Fossil Dig, off in the live game (`MapsCore.DEEP.IsLive`). Lava burns
  players alone and is floor to the crowd; **a thing set down on the map asks `mapRoom`, which knows the lava, and anything that keeps a nav node takes it again on `ArenaCore.OnBaked`** (the
  grid is baked again at each stay). A body on moving ground is moved by its own client. Its one network event is the game's last id: a new word is an act in `EDeepActs`.
- **PauseService**: the host's Roblox menu holds the match (`TimeCore.IsMenuPaused`, apart from the console's pause);
  `PauseController` greys the world and shows PAUSED. Anybody else's menu holds nothing.
- **UpgradesService**: two hands of three cards owed every 5 waves' kills or 2 minutes of waves, whichever first, brought
  by the upgrade pod (`UpgradesCore.WAVES_PER_POD`, `POD_EVERY_SECONDS`, `HANDS_PER_POD`) and picked at its faces with a held prompt; **the game never stops for a pick** (no
  pause, no held countdown, no untouchable picker). `Client/Utils/upgradePodShow` draws the pod (VFX.md 88).
- **EventsService**: the run's events (PlanEvents.md), one at a time: the treasure bodies (`TEnemy.Treasure`, the Gold
  and Gem Zombies: they flee through `TTick.Flees`, spill their loot as hurt, split a jackpot by damage or dig out) and
  the Cursed Totem (`EventsService/Kinds/Totem`: falls into a crater and raises stronger monsters; breaking it pays a
  prize split by damage, by the event, never by its kill), the treasure hunt (`EventsService/Kinds/Hunt`: dirt mounds
  scattered over the map, dug only from near, `TEnemy.HitReach`, a Wooden Chest under one a player), the meteor
  shower (`EventsService/Kinds/Meteor`: warned meteors, a few leaving a crystal mined from near for Gold and Gems before
  its fuse bursts it; under a rock roof a rain of crystals grown out of it, `Client/Utils/crystalRain`), the Gem Drill (`EventsService/Kinds/Drill`: a ward the crowd is drawn to bite, paying every
  player at each vein it digs to) and the Hot Potato (`EventsService/Kinds/Potato`: a bomb over a head, passed by
  walking into a teammate, killing its holder, never the last one up, and the monsters round them); each one a kind (`EventsService/Kinds`, drawn by `EventsController/Kinds`) and on the
  boss's bar in its place (the hunt and the shower each on a panel of its own kept up the whole event,
  `HudController/HuntPanel`, `MeteorPanel` and `DrillPanel`, all built by `EventPanel`), so **an event never runs with a boss** (none starts in
  a boss's wave, and a boss whose way fills while one runs waits for it to end, its prize or failure's show included: `Settles`, `RoundService.HoldBossArrival`) **nor with the upgrade pod** (one thing at a time: none starts with one out or due, a pod waits for one, and
  neither comes for 12 s after the other ends). **Nobody waits out an event**: with every monster dead, none to come and the boss held by it
  alone (`RoundService.IsWaitingForEvent`), a kind that only takes time finishes at once and pays in full (its `Hurry`: the drill races to the bottom); one that
  asks something of the player has none (`EventsService/Types`; `tools/lune/eventwait.luau`). The Crusher and the Crystal Siege never come on a map with a rock roof (`NeedsSky`). The Crusher (`EventsService/Kinds/Crusher`) is shot through a prop body whose only aim piece is high on it
  (`TEnemy.AimPieces`), immune until armed. **HudController's main chunk is at Luau's 200-local limit**: it reaches
  every event panel through `HudController/EventPanels`; a new panel goes there and keeps its sync in its own module. **A `Tags.Cursed` body pays nothing**: `EnemiesService` leaves it out of
  `OnEnemyDied`, `OnEnemyKilled` and a volley's kill count, as it does a kill taken (`EnemiesService.AddKillTaker`: the
  Crystal Siege takes every kill while it stands and pays it at its end), so a new kill reward hangs on those or checks
  the tag.
- **CharacterService**: ECS health (the Humanoid only mirrors it), the hurt window, regeneration, no auto-respawn,
  avatars (`GlobalServer.Utils.loadCharacter`: R6, the player's own avatar whole, packages and head, **which is their
  face**; never set `Head` to 0 for everybody or strip the rest of the description: a client draws a part as R6's own
  only while a worn piece sits on it, `equipmentPieces.CoverAvatar`). `OnCharacterDied` fires before the downing health
  is sent; what must run after every listener is deferred.
- **EnemiesService** (spawn, damage, kill, batched per volley, events only to AOI subscribers), **AOIService** (a client
  only holds enemies it has been shown), **EnemyAttacksService** + **TelegraphCore** (**the ground warning is the
  hitbox**, flooded over the nav grid on both sides, so `TelegraphController` draws exactly what hits).
- **WeaponService** + **GunsCore**: the client sends only its aim point and whether the aim is held; the server shoots
  from the head with its own seed. **A shot is a line from the head, not the camera's** (`GunsCore.LineUp`). A gun that
  fires no bullet names its spell (`TGun.Spell`, `WeaponService/Spells`); every other gun is data alone. **A gun's
  effects are worked out from its data** (`gunFx.KitFor`, VFX.md 46: colour is how it fires, size its bullet's
  damage): never pick a look for one. **A shot that bursts where it lands goes where its burst does most**
  (`AreaAimCore`); a heal never moves off a teammate the crosshair is on. A player's area blow is dealt a little past
  what is drawn, never short (VFX.md 30). **A melee weapon's first person shows what third person does**, keyed on the
  swing's own clock (Viewmodel.md 20); when first person "looks strange", compare it with third person move by move.
- **RelicsService** + **RelicsCore**: the run's relics (PlanRelics.md), copies stacking; their `Stats` reach every
  reader through the one passive sum (`Utils/relicsHeld`, the client's `wornEquipment.SetRelics`), their `Kind`s act
  through hooks called for holders only (`RelicsService.Hit` from weapons and abilities, never a relic's own blow).
- **MissionsService**: what the run is for (PlanMissions.md), a kind a mission, its stages coming on later waves; the first two are played in the Spider Cave (a roof over everything), the tutorial on the dig (`MapsCore.TUTORIAL`). **It is
  apart from the events** (the user's, 2026-12-16): events, the upgrade pod and bosses come on top of a stage as in any
  run, so whatever is set down on the map holds its floor (`mapRoom.Hold`; `IsClear` asks it) and a stage eases off under
  a boss and through a rest. **The pods and the stall come after every boss, done or not, and after nothing else** (the user's, 2026-12-20 and 2027-01-01: a mission done opens no rest), **and never before the first**: the goal done with him still to come brings none (2026-12-24): a
  pod taken home before it is done leaves the mission's prize behind, and the pod's EXTRACT tip says so first
  (`MissionsService.IsUndone`). A stage never ends but by being done. **Its progress comes from kills, and what is not killing brings monsters of its own that keep coming**: one
  monster kept alive must never make a mission safe. **Which boss comes next is asked of `RoundService.NextBoss` / `Client/Utils/nextBoss`**, never
  of the map: a mission may have its own (`TMission.Bosses`), and each has the one, back every time the run goes on. Defeat the T-Rex is done by his first death, not by its stages.
- **What a mission's thing digs up round itself comes from `MissionsService/Raises`**, never a copy of it: the kind says when and
  how many.
- **What a mission or an event asks the player to go to is shown on the floor by `Client/Utils/goalGuide`** (VFX.md 140), **every
  thing that stands with its arrows until it is over** (hit, stood by or not), never by a trail of its own: a new one keeps a goal there, unless its thing comes to the player or finding it is the event.
- **What opens a mission is `MissionsCore.LockOf`, for everybody**: the one before it in the story finished (its goal and its boss: `LeftOf`), then its level or its Robux
  (`PriceFor`). Never a level read alone, and never a mission sold that is off or whose turn has not come.
- **StoryScenesService** (the missions' story scenes): an opening as the squad lands, an entrance in place of the Intro,
  an ending **before** its boss's kill (`EnemiesService.HoldDeath`), so whatever hangs on a boss's death comes once and
  after the scene by itself: hang it on `OnEnemyDied` / `OnEnemyRemoving`, never on his health reaching 0. **Monsters an opening
  shows are up as it ends**: they are its `Stands` (`StoryScenesCore`), wave 1 with no countdown. **Its pods are the squad's**, one a player, where
  they then stand (`Pods`), and what the mission stands on the map stands in it (`TMissionKind.Lay`). **What his scenes leave on
  the ground stays for the run** (`storyRemains`), so nothing else is set down there: the stall moves (`StoryScenesCore.ShopBy`).
- **ChestsService** + **ChestsCore**: the chests that are no event's (PlanEvents.md section 12): one for sale turns up
  on the map every so often under a stream of light (`Client/Utils/chestBeam`), each player's price their own; a boss
  leaves each player a chest by their share of its damage and what they healed, **down by the trader's stall as the rest opens** (`OpenRest`; a squad's in one arc round its opening, `layArc`), with arrows and a mark until
  opened, opening itself as the rest ends or the run does, whichever way (`PayOwed`, before the pay is worked out). **A chest's rarity is never written on a screen**: its
  model, light and sounds tell it. **Every chest's opening throws the crowd at once and stands a ward**
  (`ChestsService.Ward`, an event's chest too): an open dome no monster enters and no blow crosses inward, while the
  opener's shots go out; never a sealed dome round a chest.
- **LoanerService** + **LoanerCore** (PlanLoaner.md): a weapon that is not theirs (Epic and up) in every player's hands for 15 s on waves 3, 8, 13, ..., about three
  times as strong as their own. **Whatever hands a player a weapon goes through `WeaponService`**, which keeps the loan in hand and the ladder
  underneath; what a loan adds is `lentGuns`' on both sides, never a number on one. It comes beside an event or the pod, neither waiting
  for the other (the user, 2026-12-29); only a boss, a rest and a scene hold it, and a boss waits for it (`HoldBossArrival`). **A weapon added or changed needs its row** (`LoanerCore.ROWS`, `tools/lune/loaners.luau`).
- **WeaponPadService** + **WeaponPadCore**: one pad a player, at the nearest of the map's points to them, selling a
  last-tier weapon for the run alone, at its top level, **always dearer and measured stronger than theirs at the level they have it**
  (`WeaponPadCore.POWER`: copy `guns.luau`'s two scores into it after changing a last-tier gun, the waves' health or which monsters come on waves 23 to 45;
  `tools/lune/pads.luau` fails on an old one).
- **StallService** + **StallCore**: the trader robot's stall at every rest (PlanMonetization.md section 8), where the map
  places it (its `Stall` folder, pivots only) or on open floor by the squad: relics, upgrade cards and one-use abilities
  for run Gold, every player buying their own copies; the dice, the shredder and the Mythic Chest (Robux, a paid random
  item), and a table of four **free potions, one a player a stall, good until the next stall comes**
  (`MutationService.DrinkTreat` / `EndTreats`; never a Boss recipe, the four of a table equally strong: `StallCore.POTION_POOLS`).
  A bottle taken is thrown to its drinker's left hand, its stopper bitten out and spat, and drunk on every client (`StallController/Drink`,
  Animations.md 74); a new or changed potion needs its opened pair too (`Models.PotionsOpen`, `Assets/models/Potions/round5/OPEN.md`).
  **An upgrade or an ability comes out of its vase, which stays** (`StallController/Vases`, `Client/Utils/vaseOpen`, VFX.md 119): the main file is near Luau's 200 locals, so what a buy
  gains goes there. A good its player holds the most of stands dimmed under MAX (`Vases.IsFull`, `Goods.SetDimmed`), and a press on it says why: nothing at the stall is refused without a word, **on the BUY plate itself** (`WorldPrompt.Refuse`): a word floating over the good is hidden behind its card and plate.
  **Two counters' goods stand over twice `REACH` apart**, so one BUY never reaches both (out to `LOOK_REACH` only the good
  looked straight at has it): `tools/lune/stall.luau` after moving a piece, a map's `stall.json` or `REACH`. Its one-use abilities go to the row under the Gold, a slot an ability (copies stack in it), three different
  ones at most (`AbilityService.GiveCharge`, `AbilitiesCore.MOST_CHARGES`).
  GOOBER and the chest play their uploaded clips on the stall's clock (`StallController/Rig`, `Clips` written by
  `Assets/models/TraderRobot/anim/game_clips.py`), and **the chest's goods are timed on both sides from
  `StallCore.Chest`**: change those numbers with its clips.
- **BotsService** + **BotsCore**: the bots a host adds to the party (Architecture.md, "A party's bots"). **A bot is worse than a player and never counts as one**: waves, bosses, votes,
  revives, Gold and Gems are for real players only, and three together deal about a fifth of what their player does. It is always labelled BOT, above all when it wears a real friend's avatar.
- **AbilityService** + **AbilitiesCore**: classes; cooldowns, the ultimate's meter (kills, never time) and every effect
  are the server's. **DefenseService**: the wards abilities stand (statues, pods), bitten as barricades (no placed
  defenses of their own since 2026-12-09).
- **EquipmentService** + **EquipmentCore** (global): pieces kept for good, sets, and **looks drawn apart from what
  counts** (look slots, cosmetics, a class's parts and movement as cosmetics, paint, outfits; PlanCosmetics.md).
  **EquipmentDropsService** rolls a boss's pieces.
