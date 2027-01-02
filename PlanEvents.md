# Events, modifiers and the upgrade pod (plan)

How a run stops feeling the same twice: the run upgrade picked from a pod that lands in the fight instead of a hand
that stops the match, a roulette of modifiers every 5 waves, a wheel for each boss, events with goals on the map,
shrines that trade risk for reward, rare kill drops, and what makes each run different from its start. Planned
2026-12-08 from the user's brief and a study of other games. **Built:** the chests on the map bought with Gold and the
bosses' chests by damage share (section 12, 2026-12-12: `ChestsService`, Architecture.md, VFX.md 98), and the treasure bodies** (section 6, 2026-12-10:
the Gold Zombie and Gem Zombie, `EventsService`, Architecture.md) and **the Cursed Totem** (section 6, item 14, the
same day: `EventsService/Kinds/Totem`) and **the Treasure Hunt** (section 6, item 17, the same day:
`EventsService/Kinds/Hunt`, with the Wooden Chest in the game, Models.md 77) and **the Meteor Rain** (section 6, item 7,
the same day: `EventsService/Kinds/Meteor`, its meteor and its crystal the uploaded models of Models.md 79 and 78,
VFX.md 87) and **the upgrade pod** (section 3, 2026-12-11: `UpgradesService`, Architecture.md, VFX.md 88), which
replaced the hand that paused the match, and **the Gem Drill** (section 6, item 18, the same day:
`EventsService/Kinds/Drill`, VFX.md 90), and **the Hot Potato** (section 6, item 19, the same day:
`EventsService/Kinds/Potato`, VFX.md 91), and **the Boulder Run** (section 6, item 20, the same day:
`EventsService/Kinds/Boulder`, VFX.md 92), and **the Crystal Siege** (section 6, item 21, the same day:
`EventsService/Kinds/Siege`, its pieces of Parts, VFX.md "the Crystal Siege"), and **the Crusher** (section 6, item
22, the same day: `EventsService/Kinds/Crusher`, its model uploaded the same day, VFX.md 93). The rest is not.

## 1. The user's rules

- **The game never stops for an upgrade** (2026-12-06): the hand dealt every wave paused the match, abilities and
  ultimates with it, and cut the flow. Stopping every few waves instead is not wanted either.
- **A HUD strip of cards was tried and dropped** for the controller: a pick took two presses and a borrowed d-pad
  (mock-ups in `Assets/ui/upgradepick/preview/strip/`, story `tools/uimatt/UpgradeStrip.story.luau`).
- **The upgrade comes in a pod that lands on the map**; a pick is one held prompt, the same on every device.
- **One pod for the whole party, each player sees their own cards.** It lands at random anywhere on the map a player
  can walk to (the user's, 2026-12-11: "not always close to a player").
- **The prompt is ours** (`PromptController` / `UI/WorldPrompt`), never Roblox's.
- **The pod's shape is judged on the model**: a square pod (three cards and a reroll face) may look strange, so it is
  rendered before it is picked.
- **Every run must feel different, and crazy**: a modifier roulette every 5 waves, boss twists (two bosses), chests
  with items, events with objectives now and then.
- **Chests have rarities, and each rarity is a chest of its own** (2026-12-10): told apart by its model before it is
  opened, so opening needs no reveal: it opens, a lot comes out, and the game goes on.

## 2. What other games do (the study)

- **Big rewards come from risks a player chooses**: Risk of Rain 2's shrines (Mountain adds a boss for more items,
  Chance takes Gold for a maybe, another trades health for Gold), Path of Exile's Breach and Ritual, Hades' Erebus gates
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
with the average hand move by seconds). **Changed later that day** (the user's): two hands every 5 waves, each card
2.5 times as strong and each upgrade to level 2, and no event while a pod is out or due nor a pod while an event runs
(Architecture.md, UpgradesService). A square pod of Parts, three card faces and a reroll die's face; F or a pad's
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

## 5. The boss wheel, every 20th wave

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
6. **Hold the Zone**: dropped (2026-12-11) for the Crystal Siege (item 21), a ring to stand in with a reason to stay;
   the Gem Drill overlapped it too.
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
   - **As built** (the numbers, Architecture.md "The meteor shower"): 6 meteors and 3 a player, 2 crystals and 1 a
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
11. **Stampede**: became the Boulder Run (item 20, 2026-12-11), a thing that charges the party and helps it too.
12. **Encircle**: a ring of tough monsters closes round the team.
13. **Kill Quota**: 100 kills in 30 s for a chest (section 12).
14. **Cursed Totem** (built 2026-12-10, the user's version: "it can come up from the sky and land on the floor, make a
   crater and then it spawns enemies that are stronger, those enemies should not give gold nor any reward"): warned on
   the floor, it falls near the party into a crater and stands 18 studs tall in a crimson magic circle, then raises a
   few of the wave's monsters round it every 4.5 s, stronger than the wave's, until it is broken (its monsters crumble
   with it), or 45 s pass (it sinks; a boss due waits for it). Nothing it brings pays anything (`Tags.Cursed`), but **breaking it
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
   replaced with 'too far!' ... Don't spawn everything at the same time"): stud dirt mounds (2 and 3 a player) rise one
   by one scattered over the whole map (round 2, the same day: they were round the party, "I don't need to find
   anything"), a Wooden Chest under one a player, its own panel with the piles left and the time in place of a bar;
   dug only from within 24 studs, a step a quarter, the chest coming up through the dirt and opening with the Gold
   Zombie's jackpot split over the chests and a few Gems, split by digging (Architecture.md, EventsService). Its chests are the Wooden one; when the rarer chests come (section 12) it
   may hide a rarer one now and then. Its sounds are shipped, all twelve (`Assets/sounds/Review/Hunt`); the mounds and the chest sink shaking their way down, a dug mound plays no body's hit (`IsBloodless`), and the chest is shown from the second step (`REVEAL_STAGE`).

18. **Gem Drill** (built 2026-12-11, picked by the user from the new events: "I Like the gem drill, build it with
   prototype models, I will make them later. Make sure its the most satisfying and juicier it can be"): the one event
   that asks the party to **defend a thing**. A drill dropped from orbit anywhere on the map (the pod's fall) braces and
   digs 30 s (42 until 2027-01-01), striking four veins on the way down, each paying every player Gold and Gems at once, the last its
   jackpot (40% of its pay; all told the Gold Zombie's jackpot and 60% of a Gem Zombie's). Its noise draws the crowd:
   it is a ward monsters bite (`DefenseService.SetPull`), jammed and slowed while bitten, and broken it pays nothing
   more. Built on the wards the abilities stand, so it takes no slot of the cap. Its own panel (depth with its veins,
   health, JAMMED!). Never with the upgrade pod (the user's pick): none starts while a pod is out or due, a pod due
   while it digs waits for it (a dome over it was a free jackpot, and a squad had to choose between it and its picks).
   **Its own model is uploaded and in the Game place** (2026-12-11: `Assets/models/Events/GemDrill`, Models.md section
   84: the Parts drill's pieces and colours as a pixel-painted rig of 1,184 triangles on 8 bones, its bit hung in an
   open cage, its motor riding down a gantry as it digs, a tank on each wall filling a vein at a time); the drill of
   Parts is gone, `Client/Utils/gemDrillPieces` builds it from the model (VFX.md 90).
   Open: its alarm's tick (the one sound still to pick, `Assets/sounds/Review/Drill`: the other eighteen shipped
   2026-12-11), its icon
   (the Gem's now), and a playtest of its health and pull against a real crowd. Hold the Zone (item 6), which it
   overlapped, is dropped.

**Planned 2026-12-11** (items 19 to 22): picked by the user from a second list of new events, each asking for
something no built event does (chase, break, search, greed against a fuse and defend were taken). None starts during a
boss's wave, with the pod out or due, or right after another of the four.

19. **Hot Potato** (built 2026-12-11, the user's: "Make the Hot Potato event. Use prototype models made with parts for it.
   Make sure its the most satisfying and juicier it can be"; Architecture.md, EventsService; VFX.md 91; the bomb of
   Parts in `potatoPieces`; the user's first ask: "a good viral moment"): **only with two or more players standing**. A ticking bomb
   falls onto a random standing player and floats over their head; walking into a teammate passes it (about 1 s
   before it can come straight back, never to a downed player). It goes off somewhere in a 15 to 25 s window, beeping
   faster toward the end with no seconds shown; in its last 1.5 s its blast is warned on the floor under the holder and
   moves with them, and a pass inside the warning still counts (the last-moment pass is the clip).
   - **The blast kills its holder** (the user's: only hurting "would not be that good"; a down is not serious, as the
     players stand again at the next wave, and no event runs with a boss) and every monster in it, its kills paying the
     party. The holder gets a SACRIFICE prize in Gems, paid while down, so carrying it into the crowd is worth dying
     for.
   - **Never the last one up**: with one player standing when it goes off, it blasts the monsters and spares them (a
     wipe on a joke would end the match).
   - The bomb rides the root, drawn outside the character (its glow blinks: CLAUDE.md, What a client draws).
   - **As built**: a pass within 4.5 studs, never straight back for 1 s; a fuse of 15 to 25 s, beeps every 0.11 of
     the seconds left; an 18-stud blast; its kills' Gold split over the whole party; the SACRIFICE prize half a Gem
     Zombie's pot for one player, up to one and a half with its first 30 kills. Its panel says who holds it and flashes
     with every beep, a mark over the bomb shows where it is through walls, its holder's screen edge throbs red.
   - **Its own model is uploaded and in the Game place** (2026-12-11: `Assets/models/Events/HotPotato`,
     Models.md section 89: the Parts bomb's pieces and colours as a pixel-painted bomb of 340 triangles on 3 bones, eight
     lamps round its belt in two meshes that can flash by turns, its fuse a ball in a socket so it can whip, a star
     for its spark, its shell heating through vents and seams); `potatoPieces` draws it, its fuse whipping, its spark
     twirling, its belts running by turns, a defused bomb dropping off the head (VFX.md 91), and its icon is rendered
     from it (`EIcons.HotPotato`).
   - Its sounds shipped 2026-12-12 (`Assets/sounds/Review/Potato`, eleven cues). Open: a playtest with a real squad
     (the pass reach against latency, the prize, the blast's reach, the sounds heard in a fight).
20. **Boulder Run** (built 2026-12-11, the user's: "Make the Boulder event. Use prototype models made with parts for
   it. Make sure its the most satisfying and juicier it can be"; Architecture.md, VFX.md 92; the Stampede's place; the
   user's: "the player needs to always drift and escape the boulder that
   has a somewhat sentient boulder movement but it also helps the player kill enemies"): a boulder hunts one player at
   a time for about 24 s, along that player's flowfield (`NavService`), so it goes round walls, never through.
   - **Slower than a player at first, it builds speed on a straight until it outruns one, and every turn costs it speed
     by the angle turned** (the user's; replaced 2026-12-12 by round 2 below: turns are free, walls stop it).
     Steered with momentum, never turned standing.
   - **It helps**: every monster in its way is flattened and grows it a step (to a cap), a bigger one reaching wider
     and losing more on each turn. Its kills pay the player it chases, so being the bait is worth it.
   - It changes target every ~8 s, or when its target gets well ahead, with a mark over the new one.
   - A hit takes a big bite of health and throws the player, **never kills**: chased 30 s, a death would feel unfair
     (the Hot Potato's is chosen).
   - At the end it cracks and bursts into Gold and Gems, more the bigger it grew.
   - **As built** (Architecture.md "The Boulder Run" has the numbers): it heaves up out of the floor 34 to 70 studs'
     walk from a random player, rolls 24 s and bursts; 13 to 44 studs a second (36 before round 3; a player walks 22), each rad turned
     past 0.4 rad a second keeping exp(-0.5) of its speed; in `tools/lune/boulder.luau` a player running straight or
     weaving lazily is caught in about 5 s and one zigzagging 45 degrees or circling never is. Played once in Studio
     (2026-12-11, wave 6): it rose, hunted, flattened 132, cracked and burst for 220 Gold and 9 Gems, but crowd
     slowdown and paying for its path's wiggles held it under 18 and it never caught a running player: both dropped.
     A step every 10 flattened, 9 steps (radius 3.5 to 6.65; 8 until 2026-12-12);
     a hit 45% of max health, never the last point; its burst 35% to all of the Gold Zombie's jackpot and 60% of a
     Gem Zombie's, by its size, to every player. Its sentience is a face slid over the rock (eyes on its target,
     squinting on a skid, roaring) and a molten core glowing hotter with its speed.
   - **Its own model is uploaded and in the game** (2026-12-11, the user's: "Upload the new boulder model for the
     boulder event and add everything with it. Make sure its the most satisfying and juicier it can be";
     `Assets/models/Events/BoulderRun`, Models.md section 87: the Parts boulder's pieces as a pixel-painted rock of 19
     stones round a molten heart, three pools of it showing, under a mask of darker rock with brows that tip, eyes of
     gold that slide and a fanged jaw that drops on a maw alight; 717 triangles in 30 meshes, every stone a piece
     that is pushed out as it cracks and thrown as it bursts). Its stones now move in the game (VFX.md 92): loose as
     it comes up, shut with a flare as it roars, rattling with its speed, gulping on a squash, bulging as it grows,
     knocked loose by a wall or a player and split open on a quickening beat as it cracks, the face riding forward
     clear of them; played once in Studio with it (it rose, rolled, cracked and threw its 19 stones, no error).
   - Open: a playtest of its speeds, turning and hit on real maps with a squad (the numbers are the sim's), hearing its
     sounds in a match (thirteen cues shipped 2026-12-12, `Review/BoulderRun`), its icon. Its mark's five cues shipped the same day (`Review/BoulderMark`).
   - **Round 2: escaped by walls, not turns** (2026-12-12, the user's: "The boulder event is too easy, you just go
     around the boulder ... make the boulder don't have the problem of the turns, but instead the player needs to make
     it slam into walls or props to make him stop / slow down", and "the max grow size should be 10 not 9"; "look in
     the web how to make a good big boulder movement"). Researched: Monster Hunter's Diablos (lured into a wall as it
     charges, its horns stuck and open a few seconds; never once enraged), the boulder chase's last-moment dodge, and
     game-feel notes (anticipation before a big move, a short violent shake, momentum kept on purpose). Built: turns
     cost it nothing, but it turns wide at speed and drifts round only past 2 rad, so a late sidestep lets it charge
     past (clear at every size 0.55 to 0.9 s before it arrives, `tools/lune/boulder.luau`); striking a wall hard and
     square on slams it (stunned 1.8 to 3.2 s, the monsters round the point flattened), short of that it grinds along;
     after a stun it is enraged 4 s, when no wall stuns it (the Diablos rule: baiting at one wall had kept it stunned
     20 s of 30). Ten sizes (9 steps, radius 3.5 to 6.65). Filmed (`preview.sh slam`); run once in a Studio playtest from the server on the Baseplate (it chased, ground along walls, slammed twice for 1.9 and 2.2 s and burst, no error), not yet played by a person. Open:
     a cue of its own for the slam and the stun (now `BoulderBump` under `BoulderHit`, the stun silent), props on the
     maps to slam it into (the Baseplate has its edges and a few props), a playtest of the numbers.
   - **Round 3, built 2026-12-15: its reach is smoke it gathers with speed.** The user: "something in front and sides
     like the mist / smoke of the bull rush ability ... it starts at nothing and as it goes faster and faster there is
     more smoke and it has a bigger hitbox until a cap", then "use it only to increase the hitbox a little. So the actual
     smoke is really close to the boulder". `BoulderRunCore.Smoke(speed)`: nothing at 13 studs a second, 2 studs thick
     at its top; a monster is flattened within half a body (1 stud) of the rock or the smoke (`Reach`: 1 to 3 studs past
     the rock, where 3.5 that nothing showed was dealt at any speed). Players are hit by the rock alone, as before. Its
     top speed 36 to 44, building 10 a second (8), turning 0.5 rad a second there (0.7), which keeps the sidestep as it
     was for the same seconds before it arrives. It sweeps 11 to 18% less floor than before, so it may flatten that much
     less (`tools/lune/boulder.luau`'s swept column). The rock keeps its size (the user repainted it for that, 15 pixels a
     stud). The client drew it 3 studs behind where it dealt at full speed; now within 0.7. Filmed (`preview.sh smoke`:
     from behind, ahead, and above with the reaches drawn on). Not played in a match yet.
   - **Its mark is a model of its own** (2026-12-12, the user's "make it an actual model with our style ... the most
     satisfying and juicier it can be"; Models.md 91, VFX.md 92): a stone arrowhead cut from the boulder, scowling
     down with its gold eyes, spat from its mouth at its prey, beating faster the nearer the boulder is, broken as the
     hunt ends. Played once in Studio (it rose, the mark hung over the player and was freed at the end, no error).
21. **Crystal Siege** (the user's design, from a mounted gun; banner DEFEND THE CRYSTAL): turrets round a crystal
   against a rush without end, in Hold the Zone's place. **Built 2026-12-11** (the user's: "Make the Crystal Siege
   event. Use prototype models made with parts for it. Make sure its the most satisfying and juicier it can be"), as
   planned below with these choices (Architecture.md, "The Crystal Siege"): from wave 6; its group is the other three
   picked's ("Picked"), so the "never right after the drill" rule is not held yet (one group a kind); a turret is
   mounted with F or a pad's L3 held 0.25 s and the view is locked over the shoulder (the crystal fades out of a
   gunner's view); solo the turret rides round the crystal on its collar after the aim, its gunner with it; the rush
   is the wave's draw at 1 to 1.6 times its health, scratched at 15% by anything but a turret; round 2 (the user's,
   the same day: "the crystal and the turret to be bigger, I want the player to feel tiny at the side of them", "a big
   dome around it so the player has a little bit of time to go into the turret", and overrun manning a turret): about
   twice the size (the crystal 17 studs tall, the turrets twin guns 14 studs out (24 since 2026-12-12, for a third-person view behind the gunner: "I should see my character"), the gunner riding a handlebar behind
   the gun), the upgrade pod's dome over it for 8 s from its landing (round 3: 46 studs, twice the barrels' reach, and
   its spot an open space: round 4, no wall within 25 studs, measured to a wall's footprint, a wall rising 3 studs and 6
   long, never a thin pillar or a crate, found by a scan of the map in the background and drawn near the squad; the
   monsters under it at its landing flung out past its wall; souls counted only to a turret's gunner). Played in
   Studio on the Baseplate (2026-12-11): it lands in the open, the dome keeps the crowd out, a turret is mounted with
   F and fires, souls and steps count (no monster in, nothing fired out; it bursts as the
   rush begins), and the turret's gun at 40 damage (from 18) with pierce 3 and a small burst; the prize steps are
   Gold and Gems (0.35 to 2 of a player's part of the Gold Zombie's jackpot, 60% of a Gem Zombie's in Gems) at 0, 12,
   28, 50 and 80 souls until the chests come; recalled (`event clear`) it pays by the souls so far. Not playtested: its
   counts, the crystal's health (1,400 times the wave's damage scale), the rush's pace and the damage share are set
   by play. **Its own models are uploaded and in the game** (2026-12-11:
   `Assets/models/Events/CrystalSiege`, Models.md section 88: the Parts' pieces and colours as two pixel-painted
   models from one generator. The crystal, 983 triangles on 8 bones: a great cut gem with smaller ones grown out of
   it, hovering over a stone dais in four steel claws that are shut on it as it falls and open once it is down, a
   collar that turns round the dais, four arrows up each claw that light as the souls come in, and a hurt and a
   prize map beside its teal one. The turret, 934 triangles on 7 bones (822 without its solo fork): a twin gun on a
   mast in the gap between its two receivers, its barrels kicking back by turns in their jackets, a drum turning on
   each side, a low shield with wings, all of its pedestal inside the circle its gunner walks. Solo, a fork from the
   pedestal is clamped on the collar, which turns with it); `siegePieces` draws them, every bone on a Motor6D and
   every light its own mesh, turning gold as it pays (VFX.md 94, Models.md 88's "In the game"). Its own sounds shipped 2026-12-12 (`Assets/sounds/Review/Siege`: seventeen moments and the turret gun's shot and release),
   its mount (fixed in round 4) and its hurt pulse (round 3) the same day. Open: its icon (the prism core's), and chests for its steps.
   - **Where**: an open spot of floor on one layer about 25 studs across, nothing blocking the arcs; a map without one
     never gets it.
   - **The landing**: the crystal falls (the pod's fall) with one turret a player standing at its start round it. On
     landing it tints the world a little in its colour and sends a shockwave pulling every monster on the map to it
     (`DefenseService.SetPull`).
   - **The turrets**: a held prompt mounts one (F, a pad's L3), a jump gets off; the gunner stands with both hands on
     its grips, the camera behind the barrel. A gun from data (`TGun`, its look from `gunFx.KitFor`). A turret left
     empty (its gunner down) fires on its own at half rate.
   - **Each turret owns a slice of the ground round the crystal** (the user's arcs, the shared room made equal): 2
     players face apart with 225° each, 3 in a triangle with 165°, 4 in a plus with 135°, the same 22.5° shared past
     each border (360 / n + 45; five would be 117° in a pentagon). **The slice is measured round the crystal, not the
     turret**: measured from the turret, the seam between two turrets was blind next to the crystal (15 to 20 studs out
     with turrets 6 studs off it) and monsters would walk up it unseen. Round the crystal, a barrel may turn past its
     nominal arc near it, which nobody sees. The slice's edges are drawn on the floor out from the crystal (the house
     look's squares). 2026-12-12: every gun turns all the way round (bodies got behind a turret and nothing could shoot
     them); the slice only places its rush and its own fire, and its edges are gone from the floor. The same day: no kill
     pays while it stands (souls into the crystal, the wave's kill Gold a pot split by souls at its end), its prize
     steps past Gold are the Wooden, Rare, Epic and Legendary Chests each with a relic, and it can be lost (its gun
     one body a shot, the held rush heavier: Balance.md). Round after (the same day): no wave opens or is skipped while
     it stands; its turrets' feet are walls the crowd walks round; its prize chests come up beside each turret, facing
     its seat; its burst throws the crowd off them, dazed, as a chest coming out of a hunt's mound does; the gunner's
     view sits higher (the crosshair was on the gun) and their gun turns after the aim instead of snapping.
     Then: a gunner may fire under the dome (each shot stops on its wall), the rush is a swarm of packs (200 or more
     on the map solo, weak bites; a side nobody holds bites for nothing) and rises with no effect, far off (70 to 95
     studs out), each body taking 2 to 3 shots.
   - **Solo**: one turret with the whole circle, **standing on the crystal**. The turret is two pieces, gun and base;
     alone, its base is the crystal (one more piece, not another model). The rush is smaller, nobody covering its back.
   - **The siege**, about 24 s (45 until 2026-12-17, 30 until 2027-01-01): after the shockwave, extra monsters rise round it without end, faster and stronger the
     longer it goes. **They are not the wave's** (the user's): no Gold, no ultimate meter, not on the wave's or the
     boss strip's bar (`Tags.Cursed`), each from a slot `RoundService.MakeRoom` frees. **The players' own guns barely
     scratch them** (a share of the damage, set by play): the turrets kill them. Every turret kill sends a soul flying
     into the crystal and counts to its gunner; the wave's own bodies a turret kills pay as always and send theirs too.
   - **The pay**: when the time is up the crystal breaks open and reveals each player's prize by their souls: Gold, a
     Wooden, a Rare, an Epic or a Legendary chest (section 12; until the chests, Gold and Gems in steps), landing in
     front of its player's turret. The same breaking sends a second shockwave that kills every extra monster (they
     crumble, paying nothing, as the totem's brood does). The souls a step needs come from counts made in play; each
     gunner's share of the rush is scaled so 135° sees as many as the whole circle alone.
   - **The crystal can be bitten**: broken before the time, the event ends and every player gets the Gold step (a
     proposal, not the user's).
   - **Not the Gem Drill** (the rule on distinct mechanics): the drill is defended on foot and pays as it digs; here
     each player holds a slice from a gun and the pay comes at the end, by souls. Never right after it.
   - Open: the counts, the extra monsters' strength and damage share, the turret's gun, the crystal's health, its
     models (crystal, turret, base) and sounds.
22. **Crusher** (the user's: "a big thing coming from space just to crush the enemies and collect things"): a press
   falls from space, its plate warned on the floor.
   - **Charged by itself, slammed by a shot**: it charges in about 5 s (a gauge on its side), then the button on its
     top lights and shooting it slams. Left unshot about 6 s it slams on its own, so it never stalls.
   - **The more under it at once, the more each pays**: five pay a little, thirty a lot, squeezed out as Gold and Gems
     flying to the party. Luring the crowd onto the plate and picking the moment is the game; no pull of its own.
   - About 4 slams, then it lifts back off.
   - A player under it loses about half their health and is pancaked for a second (a flattened pose drawn on the
     clients only, never the server's scale), **never killed**: a teammate could squash a friend on purpose every slam.
   - **Built 2026-12-11 of Parts** (the user's: "Make the Crusher event. Use prototype models made with parts for it.
     Make sure its the most satisfying and juicier it can be"; `EventsService/Kinds/Crusher`, Architecture.md, VFX.md
     93): a 20 x 20 plate under a hull hovering on four thrusters, landing plate first (a crush that pays nothing),
     then four slams of charge 5 s, armed 6 s, a 0.3 s wind-up. The button is on a mast over the hull, a prop body whose
     only aim piece is up there (from the floor it shows from about 17 studs off). A slam's kills are its shooter's;
     its pay goes to every player alike, a quarter of the Gold Zombie's jackpot and of 60% of a Gem Zombie's at 30 under
     it, by (count / 30) ^ 1.6 up to 1.6 times (`Shared/Utils/crusherTune`). The count under its plate shows over it and
     on its panel. A player under it is hurt half their max health, never the last point, and lies flat 1.1 s.
   - Playtested once (2026-12-11, wave 5, Architecture.md): every beat works; up to 75 bodies stood under its plate as
     the crowd flowed through, so a slam at the right moment pays its most (1.6 times a full one) often.
   - **Its own model is uploaded and in the game** (2026-12-11: `Assets/models/Events/Crusher`,
     Models.md section 86: the Parts press's pieces and colours as a pixel-painted press of 1,138 triangles on 4
     bones, designed from under it: a sole of anvil tiles whose seams heat, the gauge on a chin turned to the floor,
     a ram of three real tubes, four lamps on the plate's corners in place of the hull's two beacons), drawn by
     `crusherPieces` with its glows driven (VFX.md 93).
   - Open: whether FULL (30) should be higher for dense late waves, the button's reach on real maps, an area blow
     that reaches the lit button slamming it (kept: it is a blow on the button), its twenty sounds and its icon (the
     Gold coin's now).

## 7. Shrines (a player chooses the risk)

Chance (Gold for maybe a good item), Sacrifice (health for Gold), Challenge (an elite pack now, this wave pays double),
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
4. ~~The Thief~~, ~~the Cursed Totem~~ and ~~the Treasure Hunt~~ (built), ~~the Meteor~~ (built), ~~the Gem Drill~~ (built, its model uploaded: Models.md 84), the Supply Crate (section 6), and the kill drops
   (section 8).
5. The chests (section 12): the four models rendered offline first (shut and open, side by side), then the items.

Then the four picked on 2026-12-11 (section 6, items 19 to 22: the Hot Potato, the Boulder Run and the Crystal Siege
built), the rest of section 6, the shrines and section 9.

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

**The items are now RELICS (PlanRelics.md, 2026-12-11), and any stat may be one** (the user: a player wants damage
from a relic too); what follows is the first thought, kept for its list. **The items are effects, never a stat**: the
run cards already are the stats (Damage, Fire Rate, Armor and the rest,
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
| Rare | iron-bound, a padlock, violet trim | Rare | events done well (Kill Quota, Nest), the Crystal Siege's steps |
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
- **The Legendary chest's model is in Blockbench, round 2, not uploaded** (2026-12-11:
  `Assets/models/Events/LegendaryChest`, Models.md section 83): the same box at 1.7 on the same six bones and poses,
  every frame in gold on royal blue enamel (the Gems' colour: it is made of what it pays). Its lid is a crown: a blue
  cap quartered by gold, a crown holding a great Gem where the strap and the ridge cross, a fleur of three blades on
  each end arch, small Gems set round its band. Its lock is a sun of gold with the keyhole alight in its middle. Blue
  velvet in its lid with the sun's beams worked on it in gold, nine Gems more than the Wooden Chest's heap. 1,779
  triangles after a pass for faces that showed a strip and did nothing (round 1 was 1,959).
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

**Built 2026-12-12: chests on the map and the bosses'** (the user's: SAMM's chests that turn up round the map, stand
a while and cost money, in a big stream of light to find them by; and "make the bosses spawn a chest for each player
depending on their contribution just like the chests of the crystal siege"; Architecture.md, ChestsService). A chest
for sale (the Wooden, a Rare one in seven) comes every 30 to 50 s from wave 3, stands 75 s and sinks unbought; its
price is 0.75 waves of a player's Gold (1.5, and 12% dearer for every chest they opened, until 2026-12-25), so it competes with
the abilities' climbing casts for the Gold past the gun ladder. A boss leaves each player a chest, round where it fell until
2026-12-26 and by the trader's stall as the rest opens since (the user missed one: Architecture.md),
its grade by their share of its damage against a fair one (solo, the Legendary), only theirs to open, opening itself
as the rest ends. The Epic and Legendary come only from events and bosses. Its rarity is never written on a screen (the
user: the model, light and sounds tell it, and the player learns it). Open: a playtest of the prices, how many stand at
once, the boss grades in a squad, and a sound round. The Merchant (event 15) overlaps the chest for sale: dropped or
folded into it when it comes up.

**Open**: effect items or plain stats (effects recommended); the four chests or a Mythic boss chest as a fifth (the
rarity colours go to red); how many items each chest gives; the models first or the items first.
