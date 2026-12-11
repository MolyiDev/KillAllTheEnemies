# Events, modifiers and the upgrade pod (plan)

How a run stops feeling the same twice: the run upgrade picked from a pod that lands in the fight instead of a hand
that stops the match, a roulette of modifiers every 5 waves, a wheel for each boss, events with goals on the map,
shrines that trade risk for reward, rare kill drops, and what makes each run different from its start. Planned
2026-12-08 from the user's brief and a study of other games. **Built: the treasure bodies** (section 6, 2026-12-10:
the Gold Zombie and Gem Zombie, `EventsService`, Architecture.md) and **the Cursed Totem** (section 6, item 14, the
same day: `EventsService/Totem`) and **the Treasure Hunt** (section 6, item 17, the same day: `EventsService/Hunt`,
with the Wooden Chest in the game, Models.md 77) and **the Meteor Rain** (section 6, item 7, the same day:
`EventsService/Meteor`, its meteor and its crystal the uploaded models of Models.md 79 and 78, VFX.md 87) and **the
upgrade pod** (section 3, 2026-12-11: `UpgradesService`, Architecture.md, VFX.md 88), which replaced the hand that paused
the match. The rest is not.

## 1. The user's rules

- **The game never stops for an upgrade** (2026-12-06): the hand dealt every wave paused the match, abilities and
  ultimates with it, and cut the flow. Stopping every few waves instead is not wanted either.
- **A HUD strip of cards was tried and dropped** for the controller: a pick took two presses and a borrowed d-pad
  (mock-ups in `Assets/ui/upgradepick/preview/strip/`, story `tools/uimatt/UpgradeStrip.story.luau`).
- **The upgrade comes in a pod that lands on the map**; a pick is one held prompt, the same on every device.
- **One pod for the whole party, each player sees their own cards.** It lands between the players, leaning toward
  where most of them stand.
- **The prompt is ours** (`PromptController` / `UI/WorldPrompt`), never Roblox's.
- **The pod's shape is judged on the model**: a square pod (three cards and a reroll face) may look strange, so it is
  rendered before it is picked.
- **Every run must feel different, and crazy**: a modifier roulette every 5 waves, boss twists (two bosses), chests
  with items, events with objectives now and then.
- **Chests have rarities, and each rarity is a chest of its own** (2026-12-10): told apart by its model before it is
  opened, so opening needs no reveal: it opens, a lot comes out, and the game goes on.

## 2. What other games do (the study)

- **Big rewards come from risks a player chooses**: Risk of Rain 2's shrines (Mountain adds a boss for more items,
  Chance takes Gold for a maybe, Blood trades health for Gold), Path of Exile's Breach and Ritual, Hades' Erebus gates
  (double pay for no damage).
- **Good paired with bad**: Deep Rock Galactic's Warnings and Anomalies, Vermintide 2's boon and curse, Helldivers 2's
  stacked modifiers.
- **Silly rules bring players back**: Killing Floor 2's Weekly Outbreaks (shrink when shot, balloon, explode, big
  heads), Risk of Rain 2's Artifacts (Swarms, Honor, Kin).
- **A thing that runs away is chased** (Diablo's treasure goblin). **Rare kill drops** (Call of Duty Zombies'
  power-ups). **Random swarms** (Vampire Survivors). **Pacing**: Left 4 Dead's director (build-up, peak, relax): an
  event lands in a quiet stretch or is the peak, never on top of another peak.

Sources: Risk of Rain 2 ([shrines](https://riskofrain2.wiki.gg/wiki/Shrines),
[artifacts](https://primagames.com/gaming/risk-of-rain-2-artifacts-guide-locations-codes-and-effects)), Deep Rock
([mutators](https://gamepressure.com/deep-rock-galactic/mutators/z0d4c5),
[machine events](https://deeprockgalactic.wiki.gg/wiki/Machine_Events)),
[CoD power-ups](https://callofduty.fandom.com/wiki/Power-Ups),
[Path of Exile](https://www.poewiki.net/wiki/League_mechanic),
[Helldivers 2](https://helldivers.wiki.gg/wiki/Operation_Modifiers),
[Left 4 Dead's director](https://developer.valvesoftware.com/wiki/Left_4_Dead_2/Scripting/Director_Scripts).

## 3. The upgrade pod

**Built 2026-12-11** (the user's: "Make the pod upgrades to replace the upgrade cards, instead of landing on each
finished wave, make it on each 3 waves finished ... The model is not done right now so make one with parts"; the look
after a reference clip's drop pod, VFX.md 88). As built: every wave still owes a hand; the pod comes every 3 waves with
all of them, picked one after another (x3), so as many cards come as before (`tools/lune/run.luau`: the bosses' fights
with the average hand move by seconds). A square pod of Parts, three card faces and a reroll die's face; F or a pad's
L3, held 0.25 s; hot 12 s (a rarity up), the rest picked for its player at 40 s. **Its own model is made and in
Blockbench, round 2, not uploaded** (2026-12-11: `Assets/models/Events/UpgradePod`, Models.md section 81: the Parts
pod's own pieces and colours as a pixel-painted pod of 1,344 triangles on 7 bones, its doors falling into ramps
flush with the bays' floor, every light a mesh the game lights by itself); the game still draws the pod of Parts.
Open: the model's upload and `upgradePodPieces` built from it, its own sounds (the shower's and the hunt's for now), a
HUD banner as it comes (its marker over it says x3 and the seconds), and its pacing with the events (both can be out
at once).

The plan it was built from:

- **When**: as today's hand is dealt (each wave's kills done), never while a boss is coming or up (held for after its
  fall, as `UpgradesService` holds a hand today).
- **Where**: the plain average of the standing players' positions (which leans toward the bigger group by itself),
  snapped to the nearest floor monsters can reach too (Maps.md's rule), never in a wall or on a player, with a floor
  warning before it lands (`floorWarning`).
- **How it lands**: falls in a second or two and hits hard (`brokenFloor`), shoving the monsters round it back so the
  picker gets room. Not a parachute: about 8 seconds is long in a wave.
- **What it shows**: each player's own three cards, one a face; another player's faces look shut to them. A player
  owed two hands sees x2 and picks twice from the same pod.
- **How it is picked**: walk to a face and hold the prompt. Roblox's default key (E, a pad's X) is an ability on both,
  so F on a keyboard, and on a pad L3 or X held with the ability held back at the pod.
- **The reroll**: a fourth face (a die, REROLL $50; the faces spin as a slot machine) on a square pod, or a small die
  stand beside a three-sided one. Picked from the rendered model.
- **A hot pick**: opened in its first ~10 seconds, every card is one rarity higher; after that a plain pick; when the
  timer runs out it picks for the player. Rushing into the crowd for the hot pick is the gamble; a whole upgrade is
  never lost to a timer.
- **What goes**: the pause, the untouchable picker (`Tags.Picking`), the countdown held for a pick, the 12 s auto pick,
  the pick screen (`UpgradePickController`'s cards kept as the pod's faces where they fit).

## 4. The roulette, every 5 waves

A wheel spins on the HUD after waves 5, 10 and 15; each slot is **one curse and one blessing** for the next 5 waves, a
harder pair paying more Gems.

- **Curses on the monsters**: Speed Demons (30% faster), Splitters (big ones split in two as they die), Elite Parade
  (one in five an elite), Hunters (they go for whoever is alone), One Kind (one type, lots of it), Thick Skin (the first
  blow on each shrugged off).
- **Curses on the map**: Fog (kills in it pay more), Night (eyes glow), Thunderstorm (lightning strikes warned spots,
  hurting both sides), Hot Floor (warned patches burn).
- **Blessings**: Gold Rush (double Gold), Chain Reaction (every kill bursts), Ricochet (bullets bounce once), Low
  Gravity, Vampire (kills heal a little), Cooldown Party (abilities twice as fast), Ult Rain (the meter twice as fast).
- **Just silly**: Balloon Monsters (shot ones swell and pop), Tiny Terror (shrink as shot), Giant Mode (bigger,
  slower).

## 5. The boss wheel, every 15th wave

Twin Bosses (two at once, each about 60% health), Enraged (faster, bigger, pays double), Bodyguards (an elite pack),
Golden Boss (every hit spills Gold), Shielded (shield towers to destroy first), Giant (1.5 times the size and health,
slower).

## 6. Events on the map

One every 2 or 3 waves, never the same twice in a row, each with a banner, a marker and a plain goal.

1. **Supply Crate** (the user's chest): falls on a parachute, a hold opens it: a Wooden chest (section 12).
2. **Thief** (built as the treasure bodies, 2026-12-10, with item 10; the user's ask: "enemies that have gems / coins
   inside... if the player kills them before escaping", after Megabonk's golden enemies): a Gold Zombie (one in four a
   Gem Zombie, from wave 6) runs from the party, spilling its loot to whoever hurts it, splits the rest by damage dealt
   as it falls and digs out with it after 22 s (18 for the Gem one). It takes the boss bar while it runs (the damage
   share with each player's cut, the seconds left, YOUR LOOT), so it never runs with a boss. No sack on its body yet: a
   recoloured Runner and Stalker (`Assets/models/Enemies/treasure`).
3. **Nest**: an egg nest to destroy within 30 s or it hatches a wave (the EggSac enemy).
4. **Rift**: touched, a growing circle pours monsters for 20 s; every kill fills the reward.
5. **Altar**: kills inside its ring charge it; it pays the fuller it is.
6. **Hold the Zone**: stand in a ring 25 s while the crowd presses in.
7. **Meteor Rain** (built 2026-12-10 as the meteor shower, Architecture.md; its fall after a reference clip's meteor
   strike in the house look, VFX.md 87; the user's: "a meteorite rain that leave crystals on the floor and on shooted
   they give gems and coins ... the player needs to be aware to not step on where the meteorites fall and then go
   closer to mine the crystals, but the crystals also start shining a lot and then they explode and damage"):
   meteors fall one after another round the party, each warned on the floor (the warning is the hitbox), each
   landing hurting whoever stood in it and throwing the monsters back (the Cursed Totem's fall, `brokenFloor`). **Some
   leave nothing**: they land, hurt and are gone. The rest leave a crystal in their crater. The loop is dodge, go in,
   back off:
   - **Mined from near, paid as it is mined**: every hit spills Gold and Gems to whoever dealt it (the treasure bodies'
     spill, never a chest at the end); the crystal shrinks in steps as a mound does. Its reach is about its blast's, so
     mining it means standing where it will burst.
   - **A fuse from its landing** (about 10 to 15 s, set by play): it shines brighter and faster, a rising warning sound,
     then bursts in a circle warned on the floor (shards fly for the look; the circle is what hits, the `Explode`
     attack), the last 1.5 to 2 s plainly a dodge. It hurts monsters too. **What was not mined is lost.** Mined out
     before the fuse ends, it never bursts (`Explode`'s kill-cancels rule) and pays a last bonus: finish it or step
     back.
   - **Not a second Treasure Hunt** (item 17, the rule on distinct mechanics): the hunt asks where (which mound hides a
     chest), the rain asks how long (greed against the fuse). The two count as one for "never the same twice in a row".
   - **Held to the rules**: few crystals (about one a player and a few), each an `IsProp` body out of the cap
     (`HasRoom`); landing spots on floor monsters reach, clear of players (the hunt's spot picker); its whole pay about a
     Gold Zombie's jackpot (Balance.md section 9); crystals drawn from loose MeshParts (Models.md 78), their glow through their appearances, the
     Highlight only the hit flash.
   - **As built** (the numbers, Architecture.md "The meteor shower"): 9 meteors and 3 a player, 2 crystals and 1 a
     player; a 13 s fuse and a 15-stud burst, mined from within it; five steps, 60% of a crystal's Gold over its steps
     to the miner, the rest its bonus split by damage. Its sounds shipped 2026-12-10 (fourteen cues, Sounds.md "The
     meteor shower"). Its models are in the game (2026-12-10): the crystal (`Assets/models/Events/MeteorCrystal`,
     Models.md section 78, four layouts in three colourways with a shine that climbs its facets) and the meteor
     (`Assets/models/Events/Meteor`, Models.md section 79, a heart and fourteen plates that open as it falls and are
     thrown where it lands, plain in fire or carrying prisms in its crystal's colour). Open: its banner's icon (the
     Gems' for now), and a playtest of its mining.
8. **Rescue**: a caged survivor walked to the aircraft for Gems.
9. **Bounty**: an elite with a crown; its killer gets a prize.
10. **Golden Monster**: one in the crowd turns gold and runs; killed, a jackpot (built as item 2).
11. **Stampede**: a wall of monsters charges across the map in a line.
12. **Encircle**: a ring of tough monsters closes round the team.
13. **Kill Quota**: 100 kills in 30 s for a chest (section 12).
14. **Cursed Totem** (built 2026-12-10, the user's version: "it can come up from the sky and land on the floor, make a
   crater and then it spawns enemies that are stronger, those enemies should not give gold nor any reward"): warned on
   the floor, it falls near the party into a crater and stands 18 studs tall in a crimson magic circle, then raises a
   few of the wave's monsters round it every 4.5 s, stronger than the wave's, until it is broken (its monsters crumble
   with it), 60 s pass or a boss comes (it sinks). Nothing it brings pays anything (`Tags.Cursed`), but **breaking it
   pays a prize** (the user's, 2026-12-10: "break the totem to receive a chest ... we will add the chests later"): the
   Gold Zombie's jackpot, split by damage, with the seconds before it sinks and YOUR LOOT on its bar as the treasure
   bodies have. **When chests come (section 12), its prize becomes a chest** (an Epic, the treasure bodies' row). It
   takes the boss bar while it stands. Its model is in (`Assets/models/Events/CursedTotem`, Models.md section 76).
   Open: its icon; its sounds are shipped (`Assets/sounds/Review/Totem`).
15. **Merchant**: between waves, one rare thing for Gold.
16. **Mystery Box**: Gold rolls a special weapon for 3 waves (shows the bundles' and paid weapons in a real fight).
17. **Treasure Hunt** (built 2026-12-10, the user's: "dirt piles are stacked in the ground and the player needs to find
   the ones with chests, these piles increase with the player count (there should be 1 chest per player) ... Shooting a
   dirt pile makes its health go down and make it tinier until its cleared and reveals the chest ... the chest is
   underground and comes up and up each time the dirt pile is damaged to a certain point, when the chest comes up
   completely it opens right away and gives the player gems and coins ... if he is not close the damage numbers get
   replaced with 'too far!' ... Don't spawn everything at the same time"): stud dirt mounds (3 and 3 a player) rise one
   by one scattered over the whole map (round 2, the same day: they were round the party, "I don't need to find
   anything"), a Wooden Chest under one a player, its own panel with the piles left and the time in place of a bar;
   dug only from within 24 studs, a step a quarter, the chest coming up through the dirt and opening with the Gold
   Zombie's jackpot split over the chests and a few Gems, split by digging (Architecture.md, EventsService). Its chests are the Wooden one; when the rarer chests come (section 12) it
   may hide a rarer one now and then. Its sounds are shipped, all twelve (`Assets/sounds/Review/Hunt`); the mounds and the chest sink shaking their way down, a dug mound plays no gore (`IsBloodless`), and the chest is shown from the second step (`REVEAL_STAGE`).

## 7. Shrines (a player chooses the risk)

Chance (Gold for maybe a good item), Blood (health for Gold), Challenge (an elite pack now, this wave pays double),
Perfect (no damage this wave for a big prize).

## 8. Kill drops

Rare, blinking on the floor, gone in 10 s: Double Gold, Insta-Kill, Freeze (every monster stops 3 s), Magnet (every
coin flies in), Full Cooldowns, Ult Charge, Half-Price upgrades.

## 9. Each run different from its start

The run's own modifier shown on the lobby pad before the teleport; a random boss order and monster mix; weather and
time of day; a weekly mode through the live configs (an `EConfigKeys` key) with bonus Gems; a daily seeded run ranked
on the lobby's leaderboards.

## 10. Rules that keep it fair and buildable

- **The 255 cap holds**: monsters an event adds come out of the wave's budget; twin bosses fit.
- **An event takes its slots from the crowd, never starts empty** (the user's, 2026-12-10; built the same day:
  `RoundService.MakeRoom`, not playtested). Before it, event bodies competed with the wave's spawner for each freed
  slot, and at the cap the Cursed Totem landed and broke up with nothing raised and the hunt's mounds waited while its
  75 s ran out. Now an event (a treasure's start, the totem's landing and raises, a mound's rise, a meteor's crystal)
  asks for N slots: free ones first, the rest recycled from the wave:
  - **Removed, never killed** (`EnemiesService.Remove`: no Gold, no kill, no meter, no ragdoll), and **put back in its
    wave's queue** (`ToSpawn += 1`, not the plain removal, which counts it gone as a body fallen out of the map), so it
    comes again later at the wave's edge and the wave pays for every body it had.
  - **Always one taken** (the user's: "there should not be a 'Cannot take anyone', it always is one zombie that is far
    from all the players"): at the cap there are always wave bodies, so the best of them goes, never none. Best
    first: one no client holds (`AOIService`'s subscriptions: drawn nowhere) and 30+ studs from every player, then one
    out of every camera and 30+ studs off, then any other, farthest from every player first, and last one winding up
    a blow.
  - **Never** a boss. Only a wave's own bodies are candidates, so a boss's guard and every event body (treasure, totem
    and its brood, mound, crystal) never are. Elites, when they come, are to go in the last tier.
  - To measure first: how many bodies are unshown at the cap, on a few maps (late in a wave most may be within the
    400-stud view, leaving the fallback to do the work).
  - Meteors with no loot need no slot (a warning, a landing, damage).
- **One event at a time**, never during a boss's intro or an execution.
- **Every danger is warned on the floor**, as an enemy's blow is (`TelegraphCore`, `floorWarning`).
- **Everything works on a phone**: events are prompts and walking, never a new button.
- **Pacing**: events and pods go in a wave's quiet stretch or are its peak, never on top of another.

## 11. Order of work

1. ~~The pod (section 3)~~ (built, of Parts: its model is made, Models.md 81, and waits for a pick and its upload).
2. The roulette with about 12 pairs (section 4), its wheel mocked up in rur first.
3. The boss wheel's Twin, Enraged and Golden (section 5).
4. ~~The Thief~~, ~~the Cursed Totem~~ and ~~the Treasure Hunt~~ (built), ~~the Meteor~~ (built), the Supply Crate (section 6), and the kill drops
   (section 8).
5. The chests (section 12): the four models rendered offline first (shut and open, side by side), then the items.

Then the rest of section 6, the shrines and section 9.

## 12. Chests and items

Planned 2026-12-10 from the user's ask (chests that events and others give, items that boost the player in the run,
Gold and Gems bursting out) and a study of Ballarc, Megabonk and GoNext!. Not built.

**What the three games do:**

- **One chest model in each.** Megabonk recolours its one chest four ways (normal, free, crypt, ghost); GoNext!
  recolours its one chest eleven ways by tier, each tier 5% bigger (a boss's 1.6x, the cosmic one 2.1x); Ballarc's is
  the same in every rarity and shows rarity only in its reveal. None makes a model a rarity.
- **One item a chest**, rolled on a rarity table that luck tilts up. Gold and gems bursting out are decoration in
  GoNext!'s reveal and absent in the other two.
- **Bought with the run's currency, dearer each time** (Ballarc about 12% a chest, Megabonk in steps after every 10),
  with free ones beside: Megabonk's free chests and its first elite's, GoNext!'s boss, prism and cursed chests (better
  odds, elites spawned) and its Chest Runner (a chest on legs that runs away).
- **Their items are mostly a stat each** (+% damage, crit, luck), with Megabonk's effect items beside them (poison on
  hit, missiles on kill, thorns, a cheat of death).
- Sources: Ballarc (`src/Survivors/Server/Props/ChestServer.luau`, `src/Global/Client/UI/Components/rarityLook.luau`,
  `chestMotion.luau`, `UI.md` "the chest"); Megabonk and GoNext! are IL2CPP dumps (names, models and constants kept,
  numbers and odds stripped): Megabonk's `ChestOpening.cs`, `EItem.cs`, `MoneyUtility.cs`; GoNext!'s
  `ChestController.cs`, `ChestCinemaUI.cs`, `ChestRunner.cs`, `treasurechest.prefab`.

**What a chest gives**, all at once as it opens:

1. **Items for the run**, each at the chest's own rarity, stacking when got again: more in a higher chest (to be set
   by measure, for example 1, 1, 2 and 3). In a party one chest gives each player their own (the pod's rule, section 3).
2. **A burst of Gold and Gems** flown to the players as coins are (`CoinsController`), bigger in a higher chest, held
   to the treasure bodies' rule (Balance.md section 9): no gun step more than about a wave early.
3. At the top tier only, maybe a special weapon for a few waves (event 16).

**The items are effects, never a stat**: the run cards already are the stats (Damage, Fire Rate, Armor and the rest,
with rarity), and a stat item would be a fourth card (the rule on distinct mechanics). Each adds into the one passive
sum (`TPassive`, the server's `Utils/passives`) where it can, and is measured with `tools/lune/run.luau`. A first list,
each on a system the game has:

- **On hit**, on any gun, through `DebuffsCore`: a chance to Burn, Poison, Chill, Shock or Curse; Execute under 10%
  health at Legendary.
- **On kill**: a chance to burst, a homing missile, extra Gold, a little off the abilities' cooldowns.
- **When hurt**: thorns, a shove ring at low health, a shield eating one blow every 20 s, at Legendary one cheat of
  death a run (checked against the revive rules).
- **On their own**: a small drone that shoots, a saw orbiting the body, a healing pulse.
- **Economy**: more jackpots, interest on Gold held at each wave's end, the next chest a tier up.
- **Never** a double jump or other movement that reaches where monsters cannot follow (Maps.md).

**The chests**: four, each its own model, in the rarity colours (`Theme.Rarities`). What a chest holds is read off it
before it is opened, as GoNext!'s tiers are (colour and size), but further: each its own shape. The shapes below are a
first idea, judged on the renders.

| Chest | Its model (first idea) | Items at | From |
| --- | --- | --- | --- |
| Wooden (free) | a plain wooden box, iron bands | Common | the Supply Crate, rare kill drops |
| Rare | iron-bound, a padlock, violet trim | Rare | events done well (Kill Quota, Hold the Zone, Nest) |
| Epic | bigger, crystals set in it, pink light at the seams | Epic | elites, shrines, the treasure bodies, the Cursed Totem (its Gold prize until then) |
| Legendary | 1.5x, gold, crowned lid, glowing from inside | Legendary | bosses |

- **The Wooden chest's model is in Blockbench, round 3, not uploaded** (2026-12-10: `Assets/models/Events/WoodenChest`,
  Models.md section 77): planks and Common's grey iron, a shield lock, 6 bones (lid, lock, two handles, loot), its
  opening filmed (`preview/open.mp4`; the ask for its clip is Animations.md section 54). The other three take its kit with their own trim and a bigger `SIZE`. **Its
  coin and its Gem are to be the game's own** (the user's): each is written alone beside it (44 and 30 triangles) and
  neither is in the game yet.
- **The Rare chest's model is in Blockbench, round 1, not uploaded** (2026-12-11: `Assets/models/Events/RareChest`,
  Models.md section 80): the Wooden Chest's box at 1.4 on the same six bones and poses, dark walnut in violet enamel
  and polished steel, a horn out of each end arch, and for its lock a winged crystal seal that is alight while it is
  shut (not the padlock first thought of). Violet velvet in its lid.
- **The Epic chest's model is in Blockbench, round 1, not uploaded** (2026-12-11: `Assets/models/Events/EpicChest`,
  Models.md section 82): the same box at 1.55 on the same six bones and poses, ebony in pink enamel with fittings of
  the Cursed Totem's bone, the seam between lid and body alight all the way round, a cluster of three crystals on each
  end arch, bone ribs and spikes over the lid, a claw out of each foot, and for its lock the game's horned skull with
  a crystal alight in each socket. Rose velvet in its lid, six Gems more than the Wooden Chest's heap.
- **Four models, each with a lid that opens** (the stud style, Models.md; a placed prop, so its glow is free of the
  avatar rules). The level road's chests (PlanLevels.md section 5, a lobby system of skins) can use the same four.
- **Opening never stops the game** (section 1) **and has no reveal** (section 1, 2026-12-10): a held prompt
  (`PromptController`), the lid thrown open, a pop of light in the chest's colour, and everything bursts out at once:
  the Gold and Gems fly in as coins do, each item's picture flies to its player with its name in a toast. No rarity
  climb, no slot reel, no take, leave or banish screen. The chest stays open a few seconds, then sinks away.
- **Event chests are free.** A chest bought for Gold, dearer each time (a merchant's, or on the map), can come later as
  a sink for the Gold that outlasts the gun ladder (19,400 by wave 30, Balance.md section 9).
- **No Robux buys a chest or its odds**, so Roblox's paid random items rules do not apply; if Gems ever buy chest luck,
  they do (PlanLevels.md, "Paid random items").

**Open**: effect items or plain stats (effects recommended); the four chests or a Mythic boss chest as a fifth (the
rarity colours go to red); how many items each chest gives; the models first or the items first.
